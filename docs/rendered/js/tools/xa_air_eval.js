// [Alien pure view (js) | 475 fns, 0 structs | 33 effectful]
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
function al_vec_ref(v, i) { // negative i counts from the end; out of range is an error
  const k = i < 0 ? v.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= v.length) throw new Error("Index out of bounds");
  return (v instanceof Uint8Array || v instanceof Int32Array) ? BigInt(v[k]) : v[k]; // integer-typed arrays hold Numbers: widen to BigInt
}
function al_map_get_or(m, k, d) { // preserves nil values when key is present
  if (!(m instanceof Map)) throw new TypeError("map-get-or: expected map");
  return m.has(k) ? m.get(k) : d;
}
function al_list_head_or(xs, d) { // head of list or default
  if (xs === null || xs === undefined) return d;
  if (!Array.isArray(xs)) throw new TypeError("list-head-or: expected list");
  return xs.length === 0 ? d : xs[0];
}
function al_int(x) { // int: integers unchanged, f64 truncated toward zero, strings parsed leniently (leading space/tab/CR/LF skipped; "12abc" -> 12, "abc" -> 0)
  if (typeof x === "bigint") return x;
  if (typeof x === "number") { if (!Number.isFinite(x)) throw new RangeError("int of a non-finite float"); return BigInt(Math.trunc(x)); }
  if (typeof x === "string") { const m = /^[ \t\n\r]*([+-]?[0-9]+)/.exec(x); return m ? BigInt(m[1]) : 0n; }
  throw new TypeError("int: unsupported operand");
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

/** Homogeneous list of strings (formatted tokens, function order, CLI args). */
/** @typedef {readonly string[]} XaaeStrList */

/** Homogeneous list of fixnum integers (0..255 byte lists, kind metadata, unpacked float parts). */
/** @typedef {readonly bigint[]} XaaeIntList */

/** Set of exited/dead arena generation ids (`gen -> bool`). */
/** @typedef {ReadonlyMap<bigint, boolean>} XaaeGenSet */

/** Map from virtual addresses to fixnum metadata (arena generation ids or allocation byte sizes). */
/** @typedef {ReadonlyMap<bigint, bigint>} XaaeIntMap */

/** Sparse word-addressed virtual memory and Thread Context slot map (`addr/offset -> word/val`). */
/** @typedef {ReadonlyMap<bigint, unknown>} XaaeMemMap */

/** String-keyed metadata table (blocks, functions, data labels, SSA valtypes, CLI config). */
/** @typedef {ReadonlyMap<string, unknown>} XaaeStrMap */

/** Runtime SSA environment mapping string var names and symbol MV-count tags to values. */
/** @typedef {ReadonlyMap<unknown, unknown>} XaaeEnvMap */

/** Stack of active arena frames pairing `(gen-id . owner-frame-id)`. */
/** @typedef {readonly [bigint, bigint][]} XaaeArenaStack */

/** Explicit tail-recursive formatter stack of `(0 . literal-str)` and `(1 . runtime-val)` entries. */
/** @typedef {readonly [bigint, unknown][]} XaaeFmtStk */

/** Parser result pair `(t . value)` on success or `(nil . error-msg)` on failure. */
/** @typedef {[boolean, unknown]} XaaeParseRes */

/** Homogeneous list of key-value or element pairs. */
/** @template A, B @typedef {readonly [A, B][]} XaaePairList */

/** Unary predicate function type. */
/** @template A @typedef {((a0: A) => boolean)} XaaePred */

/** Homogeneous list of arbitrary runtime or AST values. */
/** @typedef {readonly unknown[]} XaaeAnyList */

/** Homogeneous flat vector of arbitrary runtime or AST values. */
/** @typedef {readonly unknown[]} XaaeAnyVec */

/** Self-test case outcome #(name passed-p got-str expected-str). */
/** @typedef {[string, boolean, string, string]} XaaeStResult */

/** List of recorded self-test case outcomes. */
/** @typedef {readonly XaaeStResult[]} XaaeStList */

/** Minimum signed 61-bit Alien fixnum (-2^60), lower bound for unboxed fixnum arithmetic. */
function xaireFxMin() {
  return -1152921504606846976n;
}

/** Maximum signed 61-bit Alien fixnum (2^60 - 1), upper bound before BigInt promotion. */
function xaireFxMax() {
  return 1152921504606846975n;
}

/** Half-modulus (2^60) used for two's-complement sign folding of 61-bit fixnums. */
function xaireFxHalf() {
  return 1152921504606846976n;
}

/** Full 61-bit wraparound modulus (2^61) for h.fx.* wrapping arithmetic. */
function xaireFxMod() {
  return 2305843009213693952n;
}

/** Signed 64-bit minimum (-2^63), also used as the IEEE-754 f64->i64 overflow/NaN sentinel. */
function xaireI64Min() {
  return -9223372036854775808n;
}

/** Signed 64-bit maximum (2^63 - 1) for AIR-L i64 bounds and overflow checks. */
function xaireI64Max() {
  return 9223372036854775807n;
}

/** Unsigned 64-bit sign-bit threshold (2^63) for two's-complement wrapping and f64 sign bits. */
function xaireI64Half() {
  return 9223372036854775808n;
}

/** Full 64-bit modulus (2^64) for AIR-L unsigned wrapping and high-half multiply scaling. */
function xaireU64Mod() {
  return 18446744073709551616n;
}

/** Full 32-bit modulus (2^32) for splitting 64-bit bitwise ops into fixnum-safe halves. */
function xaireU32Mod() {
  return 4294967296n;
}

/** Checks whether a runtime value is a non-float integer within the signed 61-bit fixnum range. */
/** @param {unknown} v @returns {boolean} */
function xaireFixnumP(v) {
  return (numberp(v) && (al_bool((v >= -1152921504606846976n)) && al_bool((v <= 1152921504606846975n))));
}

/** Wraps an arbitrary integer into signed 61-bit two's-complement range for h.fx.* ops. */
function xaireFxWrap(n) {
  const r = al_mod(n, xaireFxMod());
  if ((r >= xaireFxHalf())) {
    return (r - xaireFxMod());
  } else {
    return r;
  }
}

/** Host fixnums fit in signed i64. Keep the original modulo path for boxed integers. */
function xaireI64Wrap(n) {
  if (al_truthy(xaireFixnumP(n))) {
    return n;
  } else {
    const r = al_mod(n, xaireU64Mod());
    if ((r >= xaireI64Half())) {
      return (r - xaireU64Mod());
    } else {
      return r;
    }
  }
}

/** Tail-recursive accumulator for computing 2^k in chunked 16/4/1-bit steps. */
function xairePow2Loop(k, acc) {
  if ((k <= 0n)) {
    return acc;
  } else if ((k >= 16n)) {
    return xairePow2Loop((k - 16n), (acc * 65536n));
  } else if ((k >= 4n)) {
    return xairePow2Loop((k - 4n), (acc * 16n));
  } else {
    return xairePow2Loop((k - 1n), (acc * 2n));
  }
}

/** Computes exact integer 2^k (clamping non-positive exponents to 1) for bit-width masks and shifts. */
function xairePow2(k) {
  if ((k <= 0n)) {
    return 1n;
  } else {
    return xairePow2Loop(k, 1n);
  }
}

/** Maps an AIR scalar type name to its bit width (1..64) for integer wrapping and sign/zero extension. */
/** @param {unknown} ty @returns {bigint} */
function xaireTypeBits(ty) {
  if (al_equal(ty, "i8")) {
    return 8n;
  } else if (al_equal(ty, "i16")) {
    return 16n;
  } else if (al_equal(ty, "i32")) {
    return 32n;
  } else if (al_equal(ty, "i64")) {
    return 64n;
  } else if (al_equal(ty, "f32")) {
    return 32n;
  } else if (al_equal(ty, "f64")) {
    return 64n;
  } else if (al_equal(ty, "ptr")) {
    return 64n;
  } else if (al_equal(ty, "val")) {
    return 64n;
  } else if (al_equal(ty, "b1")) {
    return 1n;
  } else {
    return 64n;
  }
}

/** Computes byte size of an AIR scalar or SIMD vector type for memory alignment and stride calculations. */
/** @param {unknown} ty @returns {bigint} */
function xaireTypeBytes(ty) {
  if (stringp(ty)) {
    if (al_equal(ty, "i8")) {
      return 1n;
    } else if (al_equal(ty, "i16")) {
      return 2n;
    } else if (al_equal(ty, "i32")) {
      return 4n;
    } else if (al_equal(ty, "f32")) {
      return 4n;
    } else if (al_equal(ty, "b1")) {
      return 1n;
    } else if ((al_equal(ty, "i64") || al_equal(ty, "f64") || al_equal(ty, "ptr") || al_equal(ty, "val"))) {
      return 8n;
    } else {
      return 8n;
    }
  } else if ((pairp(ty) && al_equal(head(ty), sym("vec")))) {
    return (xaireTypeBytes(nth(1n, ty)) * nth(2n, ty));
  } else {
    return 8n;
  }
}

/** Wraps an integer into signed two's-complement range for an arbitrary AIR integer bit width. */
function xaireIntWrap(n, w) {
  if ((w === 64n)) {
    return xaireI64Wrap(n);
  } else {
    const m = xairePow2(w);
    const h = xairePow2((w - 1n));
    const r = al_mod(n, m);
    if ((r >= h)) {
      return (r - m);
    } else {
      return r;
    }
  }
}

/** Masks an integer into unsigned [0, 2^w) range for bitwise, shift, and unsigned AIR-L operations. */
function xaireUwrap(n, w) {
  if ((w === 64n)) {
    return al_mod(n, xaireU64Mod());
  } else {
    return al_mod(n, xairePow2(w));
  }
}

/** Splits 64-bit values into 32-bit halves so bitwise AND/OR/XOR stay within 61-bit host fixnums. */
function xaireU64Binop(a, b, kind) {
  const ua = xaireUwrap(a, 64n);
  const ub = xaireUwrap(b, 64n);
  const m = xaireU32Mod();
  const alo = al_mod(ua, m);
  const ahi = al_div(ua, m);
  const blo = al_mod(ub, m);
  const bhi = al_div(ub, m);
  const rlo = (() => {
    switch (kind) {
      case 0n:
      {
        return (alo & blo);
      }
      case 1n:
      {
        return (alo | blo);
      }
      default:
      {
        return (alo ^ blo);
      }
    }
  })();
  const rhi = (() => {
    switch (kind) {
      case 0n:
      {
        return (ahi & bhi);
      }
      case 1n:
      {
        return (ahi | bhi);
      }
      default:
      {
        return (ahi ^ bhi);
      }
    }
  })();
  return ((rhi * m) + rlo);
}

/** Exact 64-bit unsigned bitwise AND implemented via 32-bit fixnum half-words. */
function xaireU64And(a, b) {
  return xaireU64Binop(a, b, 0n);
}

/** Exact 64-bit unsigned bitwise OR implemented via 32-bit fixnum half-words. */
function xaireU64Or(a, b) {
  return xaireU64Binop(a, b, 1n);
}

/** Exact 64-bit unsigned bitwise XOR implemented via 32-bit fixnum half-words. */
function xaireU64Xor(a, b) {
  return xaireU64Binop(a, b, 2n);
}

/** Computes width-masked bitwise complement by subtracting from 2^w - 1. */
function xaireU64Not(a, w) {
  const u = xaireUwrap(a, w);
  const m = ((w === 64n) ? xaireU64Mod() : xairePow2(w));
  return ((m - 1n) - u);
}

/** Tail-recursive bit-counting loop over an unsigned integer for l.popcnt. */
function xairePopcntLoop(u, acc) {
  if ((u <= 0n)) {
    return acc;
  } else {
    return xairePopcntLoop(al_div(u, 2n), (acc + al_mod(u, 2n)));
  }
}

/** Counts set bits in a width-masked integer for the AIR-L l.popcnt instruction. */
function xairePopcnt(a, w) {
  return xairePopcntLoop(xaireUwrap(a, w), 0n);
}

/** Tail-recursive bit-length counter used by l.clz and dyadic float normalization. */
function xaireBitlenLoop(u, acc) {
  if ((u <= 0n)) {
    return acc;
  } else {
    return xaireBitlenLoop(al_div(u, 2n), (acc + 1n));
  }
}

/** Counts leading zeros in a 64-bit unsigned value, returning 64 for zero per AIR-L l.clz. */
function xaireClz64(a) {
  const u = xaireUwrap(a, 64n);
  if ((u === 0n)) {
    return 64n;
  } else {
    return (64n - xaireBitlenLoop(u, 0n));
  }
}

/** Tail-recursive trailing-zero counter that halts at the lowest set bit. */
function xaireCtzLoop(u, acc) {
  if (((u <= 0n) || (al_mod(u, 2n) === 1n))) {
    return acc;
  } else {
    return xaireCtzLoop(al_div(u, 2n), (acc + 1n));
  }
}

/** Counts trailing zeros in a 64-bit unsigned value, returning 64 for zero per AIR-L l.ctz. */
function xaireCtz64(a) {
  const u = xaireUwrap(a, 64n);
  if ((u === 0n)) {
    return 64n;
  } else {
    return xaireCtzLoop(u, 0n);
  }
}

/** Tail-recursive byte-reversal loop shifting one octet per step for l.bswap. */
function xaireBswapLoop(u, nbytes, acc) {
  if ((nbytes <= 0n)) {
    return acc;
  } else {
    return xaireBswapLoop(al_div(u, 256n), (nbytes - 1n), ((acc * 256n) + al_mod(u, 256n)));
  }
}

/** Reverses byte order of a w-bit integer and re-wraps as signed for AIR-L l.bswap. */
function xaireBswap(a, w) {
  const nb = al_div(w, 8n);
  return xaireIntWrap(xaireBswapLoop(xaireUwrap(a, w), nb, 0n), w);
}

/** Performs 32-bit right rotation modulo 32, wrapping signed only when the destination width is i32. */
function xaireRotr32(a, k, w) {
  const u = xaireUwrap(a, 32n);
  const r = al_mod(k, 32n);
  const res = (
    (r === 0n)
      ? u
      : (() => {
        const p = xairePow2(r);
        const p2 = xairePow2((32n - r));
        const lo = al_mod(u, p);
        const hi = al_div(u, p);
        return ((lo * p2) + hi);
      })()
  );
  if ((w === 32n)) {
    return xaireIntWrap(res, 32n);
  } else {
    return res;
  }
}

/** Truncated-toward-zero integer division matching x86-64 IDIV/AIR-L l.sdiv semantics. */
function xaireTruncDiv(a, b) {
  const neg = al_bool((!(al_equal(al_bool((a < 0n)), al_bool((b < 0n))))));
  const aa = ((a < 0n) ? (0n - a) : a);
  const bb = ((b < 0n) ? (0n - b) : b);
  const q = al_div(aa, bb);
  if (al_truthy(neg)) {
    return (0n - q);
  } else {
    return q;
  }
}

/** Truncated-toward-zero integer remainder whose sign matches the dividend for AIR-L l.srem. */
function xaireTruncRem(a, b) {
  return (a - (xaireTruncDiv(a, b) * b));
}

/** Tail-recursive counter for computing proper-list length without host stack growth. */
/** @template A @param {readonly A[]} xs @param {bigint} n @returns {bigint} */
function xaireListLenLoop(xs, n) {
  if ((xs === null)) {
    return n;
  } else {
    return xaireListLenLoop(tail(xs), al_wrap((n + 1n)));
  }
}

/** Computes the length of a proper list in O(n) tail-recursively. */
/** @template A @param {readonly A[]} xs @returns {bigint} */
function xaireListLen(xs) {
  return xaireListLenLoop(xs, 0n);
}

/** Verifies that a host value is a nil-terminated proper list (rejecting dotted pairs). */
/** @param {unknown} xs @returns {boolean} */
function xaireProperListP(xs) {
  if ((xs === null)) {
    return true;
  } else if (pairp(xs)) {
    return xaireProperListP(tail(xs));
  } else {
    return null;
  }
}

/** Tail-recursively reverses a prefix list onto a tail list. */
/** @template A @param {readonly A[]} rxs @param {readonly A[]} tail_2 @returns {readonly A[]} */
function xaireRevAppend(rxs, tail_2) {
  if ((rxs === null)) {
    return tail_2;
  } else {
    return xaireRevAppend(tail(rxs), cons(head(rxs), tail_2));
  }
}

/** Tail-recursive list concatenation built on reverse and xaire-rev-append. */
/** @template A @param {readonly A[]} xs @param {readonly A[]} ys @returns {readonly A[]} */
function xaireAppend(xs, ys) {
  return xaireRevAppend(reverse(xs), ys);
}

/** Tail-recursive loop rebuilding a list with one indexed element replaced. */
/** @template A @param {readonly A[]} xs @param {bigint} idx @param {A} v @param {bigint} i @param {readonly A[]} acc @returns {readonly A[]} */
function xaireListSetLoop(xs, idx, v, i, acc) {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    return xaireListSetLoop(tail(xs), idx, v, (i + 1n), cons(((i === idx) ? v : head(xs)), acc));
  }
}

/** Functional indexed update for struct field lists without mutating host state. */
/** @template A @param {readonly A[]} xs @param {bigint} idx @param {A} v @returns {readonly A[]} */
function xaireListSet(xs, idx, v) {
  return xaireListSetLoop(xs, idx, v, 0n, null);
}

/** Tail-recursively checks whether every element of a list satisfies an effect-polymorphic unary predicate. */
/** @template A @param {((a0: A) => boolean)} pred @param {readonly A[]} xs @caps !e @returns {boolean} */
function xaireListEvery(pred, xs) {
  if ((xs === null)) {
    return true;
  } else if (al_truthy(pred(head(xs)))) {
    return xaireListEvery(pred, tail(xs));
  } else {
    return null;
  }
}

/** Tail-recursively maps an effect-polymorphic unary function over a list, preserving element order. */
/** @template A, B @param {((a0: A) => B)} f @param {readonly A[]} xs @param {readonly B[]} acc @caps !e @returns {readonly B[]} */
function xaireListMapLoop(f, xs, acc) {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    return xaireListMapLoop(f, tail(xs), cons(f(head(xs)), acc));
  }
}

/** Tail-recursive loop interspersing single spaces between string fragments. */
/** @param {XaaeStrList} xs @param {XaaeStrList} acc @returns {string} */
function xaireJoinSpLoop(xs, acc) {
  if ((xs === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const nxt = tail(xs);
    if ((nxt === null)) {
      return bytesConcat(reverse(cons(head(xs), acc)));
    } else {
      return xaireJoinSpLoop(nxt, cons(" ", cons(head(xs), acc)));
    }
  }
}

/** Joins a list of formatted strings with spaces for multi-value and trap output. */
/** @param {XaaeStrList} xs @returns {string} */
function xaireJoinSp(xs) {
  if ((xs === null)) {
    return "";
  } else {
    return xaireJoinSpLoop(xs, null);
  }
}

/** Decodes an ASCII hex digit code point to 0..15, returning -1 on invalid characters. */
/** @param {bigint} cc @returns {bigint} */
function xaireHexVal(cc) {
  if (((cc >= 48n) && (cc <= 57n))) {
    return al_wrap((cc - 48n));
  } else if (((cc >= 97n) && (cc <= 102n))) {
    return al_wrap((cc - 87n));
  } else if (((cc >= 65n) && (cc <= 70n))) {
    return al_wrap((cc - 55n));
  } else {
    return -1n;
  }
}

/** Tail-recursive hex accumulator returning nil if any character is non-hexadecimal. */
/** @param {string} s @param {bigint} i @param {bigint} n @param {unknown} acc */
function xaireParseHexLoop(s, i, n, acc) {
  if ((i >= n)) {
    return acc;
  } else {
    const d = xaireHexVal(al_at(s, i));
    if ((d < 0n)) {
      return null;
    } else {
      return xaireParseHexLoop(s, al_wrap((i + 1n)), n, ((acc * 16n) + d));
    }
  }
}

/** Parses an unsigned hexadecimal string for #x... IEEE-754 bit-pattern float literals. */
/** @param {string} s */
function xaireParseHex(s) {
  const n = al_len(s);
  if ((n === 0n)) {
    return null;
  } else {
    return xaireParseHexLoop(s, 0n, n, 0n);
  }
}

/** Checks that every character in a string slice is an ASCII decimal digit. */
/** @param {string} s @param {bigint} i @param {bigint} n @returns {boolean} */
function xaireAllDigitsP(s, i, n) {
  if ((i >= n)) {
    return true;
  } else {
    const cc = al_at(s, i);
    if (((cc >= 48n) && (cc <= 57n))) {
      return xaireAllDigitsP(s, al_wrap((i + 1n)), n);
    } else {
      return null;
    }
  }
}

/** Safely parses an optional-sign decimal integer string (e.g., --fuel), returning nil on invalid text. */
/** @param {string} s */
function xaireParseIntStr(s) {
  const n = al_len(s);
  if ((n === 0n)) {
    return null;
  } else if (((n > 1n) && (al_at(s, 0n) === 45n) && al_truthy(xaireAllDigitsP(s, 1n, n)))) {
    return al_int(s);
  } else if (al_truthy(xaireAllDigitsP(s, 0n, n))) {
    return al_int(s);
  } else {
    return null;
  }
}

/** Converts a nibble 0..15 to its lowercase ASCII hexadecimal single-byte string. */
/** @param {bigint} d @returns {string} */
function xaireHexDigitCh(d) {
  if ((d < 10n)) {
    return bytesByte(al_wrap((48n + d)));
  } else {
    return bytesByte(al_wrap((87n + d)));
  }
}

/** Tail-recursive unsigned integer to lowercase hex digit accumulator. */
/** @param {unknown} u @param {XaaeStrList} acc @returns {string} */
function xaireToHexLoop(u, acc) {
  if ((u === 0n)) {
    if ((acc === null)) {
      return "0";
    } else {
      return bytesConcat(acc);
    }
  } else {
    return xaireToHexLoop(al_div(u, 16n), cons(xaireHexDigitCh(al_mod(u, 16n)), acc));
  }
}

/** Formats a 64-bit unsigned address or value in lowercase hexadecimal for diagnostics and ptr printing. */
/** @param {unknown} u @returns {string} */
function xaireToHex(u) {
  return xaireToHexLoop(xaireUwrap(u, 64n), null);
}

/** Normalizes an AIR symbol or string token to a non-empty identifier string (lowercasing strings). */
/** @param {unknown} x @returns {(string | null)} */
function xaireIdentStr(x) {
  if (symbolp(x)) {
    const s = symbolToString(x);
    if ((al_len(s) > 0n)) {
      return s;
    } else {
      return null;
    }
  } else if (stringp(x)) {
    if ((al_len(x) > 0n)) {
      return stringDowncase(x);
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Extracts a valid AIR SSA variable or parameter identifier, rejecting the reserved boolean symbol t. */
/** @param {unknown} x @returns {(string | null)} */
function xaireValIdentStr(x) {
  const s = xaireIdentStr(x);
  if (((s === null) || al_equal(s, "t"))) {
    return null;
  } else {
    return s;
  }
}

/** Converts a host list to a host vector, handling the empty-list case cleanly. */
/** @template A @param {readonly A[]} xs @returns {readonly A[]} */
function xaireListToVec(xs) {
  if ((xs === null)) {
    return [];
  } else {
    return vec(...xs);
  }
}

/** Tail-recursive reverse-index traversal converting a host vector into a list. */
/** @template A @param {readonly A[]} v @param {bigint} i @param {readonly A[]} acc @returns {readonly A[]} */
function xaireVecToListLoop(v, i, acc) {
  if ((i < 0n)) {
    return acc;
  } else {
    return xaireVecToListLoop(v, al_wrap((i - 1n)), cons(al_vec_ref(v, i), acc));
  }
}

/** Materializes a host vector's elements as a list for uniform traversal and formatting. */
/** @template A @param {readonly A[]} v @returns {readonly A[]} */
function xaireVecToList(v) {
  return xaireVecToListLoop(v, al_wrap((al_len(v) - 1n)), null);
}

/** Constant f64 value 2^64 used to accelerate large-exponent ldexp scaling. */
/** @returns {number} */
function xaireF64Two64() {
  return (f64(4294967296n) * f64(4294967296n));
}

/** Constructs IEEE-754 negative zero (-0.0) to preserve signed-zero rounding rules. */
/** @returns {number} */
function xaireF64NegZero() {
  return (f64(0n) * f64(-1n));
}

/** Constructs a canonical IEEE-754 quiet NaN via 0.0 / 0.0. */
/** @returns {number} */
function xaireF64Nan() {
  return (f64(0n) / f64(0n));
}

/** Constructs IEEE-754 positive infinity (+inf). */
/** @returns {number} */
function xaireF64Inf() {
  return f64("inf");
}

/** Constructs IEEE-754 negative infinity (-inf). */
/** @returns {number} */
function xaireF64Ninf() {
  return f64("-inf");
}

/** Tests IEEE-754 NaN via reflexivity failure (x != x). */
/** @param {number} x @returns {boolean} */
function xaireF64NanP(x) {
  return al_bool((!(x === x)));
}

/** Distinguishes -0.0 from +0.0 using the sign of 1.0 / x. */
/** @param {number} x @returns {boolean} */
function xaireF64NegZeroP(x) {
  return (al_bool((x === f64(0n))) && al_bool(((f64(1n) / x) < f64(0n))));
}

/** Tail-recursive power-of-two scaling (x * 2^k) in 64-bit and 1-bit steps without libm. */
/** @param {number} x @param {bigint} k @returns {number} */
function xaireF64Ldexp(x, k) {
  if ((k === 0n)) {
    return x;
  } else if ((k >= 64n)) {
    return xaireF64Ldexp((x * xaireF64Two64()), (k - 64n));
  } else if ((k >= 1n)) {
    return xaireF64Ldexp((x * f64(2n)), (k - 1n));
  } else if ((k <= -64n)) {
    return xaireF64Ldexp((x / xaireF64Two64()), (k + 64n));
  } else {
    return xaireF64Ldexp((x / f64(2n)), (k + 1n));
  }
}

/** Decodes a raw 64-bit IEEE-754 bit pattern (normals, subnormals, inf, NaN, -0.0) into an f64. */
/** @param {unknown} u64 @returns {number} */
function xaireBitsToF64(u64) {
  const u = xaireUwrap(u64, 64n);
  const sign = al_div(u, xaireI64Half());
  const rem1 = al_mod(u, xaireI64Half());
  const p52 = 4503599627370496n;
  const exp = al_div(rem1, p52);
  const frac = al_mod(rem1, p52);
  const mag = ((exp === 2047n) ? ((frac === 0n) ? xaireF64Inf() : xaireF64Nan()) : ((exp === 0n) ? ((frac === 0n) ? f64(0n) : xaireF64Ldexp(f64(frac), -1074n)) : xaireF64Ldexp(f64((p52 + frac)), (exp - 1075n))));
  if (al_truthy(xaireF64NanP(mag))) {
    return mag;
  } else if ((sign === 1n)) {
    return (mag * f64(-1n));
  } else {
    return mag;
  }
}

/** Normalizes a positive f64 into [2^52, 2^53) while tracking its biased IEEE-754 exponent. */
/** @param {number} ax @param {bigint} e @param {number} lo @param {number} hi @returns {[number, bigint]} */
function xaireF64ScaleStep(ax, e, lo, hi) {
  if ((ax < lo)) {
    return xaireF64ScaleStep((ax * f64(2n)), (e - 1n), lo, hi);
  } else if ((!(ax < hi))) {
    return xaireF64ScaleStep((ax / f64(2n)), (e + 1n), lo, hi);
  } else {
    return cons(ax, e);
  }
}

/** Encodes an f64 into its exact 64-bit IEEE-754 bit pattern (canonical qNaN for NaN, preserving -0.0). */
/** @param {number} x */
function xaireF64ToBits(x) {
  if (al_truthy(xaireF64NanP(x))) {
    return 9221120237041090560n;
  } else if ((x === xaireF64Inf())) {
    return 9218868437227405312n;
  } else if ((x === xaireF64Ninf())) {
    return 18442240474082181120n;
  } else if ((x === f64(0n))) {
    if (al_truthy(xaireF64NegZeroP(x))) {
      return xaireI64Half();
    } else {
      return 0n;
    }
  } else {
    const sign = ((x < f64(0n)) ? 1n : 0n);
    const ax = ((sign === 1n) ? (x * f64(-1n)) : x);
    const p52 = 4503599627370496n;
    const minNorm = xaireF64Ldexp(f64(1n), -1022n);
    const signBit = (sign * xaireI64Half());
    if ((ax < minNorm)) {
      const frac = f64ToInt(xaireF64Ldexp(ax, 1074n));
      return (signBit + frac);
    } else {
      const lo = f64(p52);
      const hi = f64((p52 * 2n));
      const sc = xaireF64ScaleStep(ax, 1075n, lo, hi);
      const mant = f64ToInt(head(sc));
      const exp = tail(sc);
      const frac = (mant - p52);
      return (signBit + ((exp * p52) + frac));
    }
  }
}

/** Decodes a 32-bit IEEE-754 binary32 bit pattern into an exact f64 representation. */
/** @param {unknown} u32 @returns {number} */
function xaireBits32ToF64(u32) {
  const u = xaireUwrap(u32, 32n);
  const p31 = 2147483648n;
  const p23 = 8388608n;
  const sign = al_div(u, p31);
  const rem1 = al_mod(u, p31);
  const exp = al_div(rem1, p23);
  const frac = al_mod(rem1, p23);
  const mag = ((exp === 255n) ? ((frac === 0n) ? xaireF64Inf() : xaireF64Nan()) : ((exp === 0n) ? ((frac === 0n) ? f64(0n) : xaireF64Ldexp(f64(frac), -149n)) : xaireF64Ldexp(f64((p23 + frac)), (exp - 150n))));
  if (al_truthy(xaireF64NanP(mag))) {
    return mag;
  } else if ((sign === 1n)) {
    return (mag * f64(-1n));
  } else {
    return mag;
  }
}

/** Rounds an f64 to IEEE-754 binary32 bits using exact round-to-nearest-even across normal and subnormal ranges. */
/** @param {number} x @returns {bigint} */
function xaireF64ToBits32(x) {
  if (al_truthy(xaireF64NanP(x))) {
    return 2143289344n;
  } else if ((x === xaireF64Inf())) {
    return 2139095040n;
  } else if ((x === xaireF64Ninf())) {
    return 4286578688n;
  } else if ((x === f64(0n))) {
    if (al_truthy(xaireF64NegZeroP(x))) {
      return 2147483648n;
    } else {
      return 0n;
    }
  } else {
    const u64 = xaireF64ToBits(x);
    const p52 = 4503599627370496n;
    const sign = al_div(u64, xaireI64Half());
    const rem1 = al_mod(u64, xaireI64Half());
    const exp64 = al_div(rem1, p52);
    const frac64 = al_mod(rem1, p52);
    const mant53 = (p52 + frac64);
    const e64 = (exp64 - 1075n);
    const sb32 = (sign * 2147483648n);
    if ((e64 <= -203n)) {
      return sb32;
    } else {
      const shift = (-126n - (e64 + 52n));
      const totalR = ((shift > 0n) ? (29n + shift) : 29n);
      const den = xairePow2(totalR);
      const q = al_div(mant53, den);
      const rem = al_mod(mant53, den);
      const half = al_div(den, 2n);
      const up = (al_bool((rem > half)) || (al_bool((rem === half)) && al_bool((al_mod(q, 2n) === 1n))));
      const q1 = (al_truthy(up) ? (q + 1n) : q);
      if ((shift > 0n)) {
        if ((q1 >= 8388608n)) {
          return (sb32 + 8388608n);
        } else {
          return (sb32 + q1);
        }
      } else {
        const exp32 = ((exp64 - 896n) + ((q1 >= 16777216n) ? 1n : 0n));
        const q2 = ((q1 >= 16777216n) ? al_div(q1, 2n) : q1);
        if ((exp32 >= 255n)) {
          return (sb32 + 2139095040n);
        } else {
          return (sb32 + ((exp32 * 8388608n) + (q2 - 8388608n)));
        }
      }
    }
  }
}

/** Rounds an f64 value to single-precision binary32 semantics via binary32 bit round-trip. */
/** @param {number} x @returns {number} */
function xaireRoundF32(x) {
  return xaireBits32ToF64(xaireF64ToBits32(x));
}

/** Implements AIR-L l.cvt.i64.f64 truncating toward zero and returning INT64_MIN on NaN, inf, or |x| >= 2^63. */
/** @param {number} x */
function xaireCvtF64ToI64(x) {
  const u = xaireF64ToBits(x);
  const p52 = 4503599627370496n;
  const sign = al_div(u, xaireI64Half());
  const rem1 = al_mod(u, xaireI64Half());
  const exp = al_div(rem1, p52);
  const frac = al_mod(rem1, p52);
  if ((exp === 2047n)) {
    return xaireI64Min();
  } else if ((exp < 1023n)) {
    return 0n;
  } else {
    const ub = (exp - 1023n);
    if ((ub >= 63n)) {
      return xaireI64Min();
    } else {
      const m = (p52 + frac);
      const mag = ((ub >= 52n) ? (m * xairePow2((ub - 52n))) : al_div(m, xairePow2((52n - ub))));
      if ((sign === 1n)) {
        return (0n - mag);
      } else {
        return mag;
      }
    }
  }
}

/** Rounds an exact arbitrary-precision dyadic integer (sign, mag * 2^exp) to binary64 round-to-nearest-even. */
/** @param {unknown} mag @param {bigint} exp @param {bigint} sign @returns {number} */
function xaireRoundDyadicF64(mag, exp, sign) {
  if ((mag === 0n)) {
    if ((sign === 1n)) {
      return xaireF64NegZero();
    } else {
      return f64(0n);
    }
  } else {
    const bl = xaireBitlenLoop(mag, 0n);
    const sh = (bl - 53n);
    const eTop = (exp + (bl - 1n));
    if ((eTop > 1023n)) {
      if ((sign === 1n)) {
        return xaireF64Ninf();
      } else {
        return xaireF64Inf();
      }
    } else if ((eTop < -1075n)) {
      if ((sign === 1n)) {
        return xaireF64NegZero();
      } else {
        return f64(0n);
      }
    } else {
      const sh1 = ((eTop < -1022n) ? (-1074n - exp) : sh);
      const mant = (
        (sh1 <= 0n)
          ? (mag * xairePow2((0n - sh1)))
          : (() => {
            const d = xairePow2(sh1);
            const q = al_div(mag, d);
            const rem = al_mod(mag, d);
            const half = al_div(d, 2n);
            const up = (al_bool((rem > half)) || (al_bool((rem === half)) && al_bool((al_mod(q, 2n) === 1n))));
            if (al_truthy(up)) {
              return (q + 1n);
            } else {
              return q;
            }
          })()
      );
      const exp1 = (exp + sh1);
      const p52 = 4503599627370496n;
      const p53 = 9007199254740992n;
      const normMant = ((mant >= p53) ? al_div(mant, 2n) : mant);
      const normExp = ((mant >= p53) ? (exp1 + 1n) : exp1);
      const topE = (normExp + 52n);
      if ((topE > 1023n)) {
        if ((sign === 1n)) {
          return xaireF64Ninf();
        } else {
          return xaireF64Inf();
        }
      } else if ((normMant < p52)) {
        return xaireBitsToF64(((sign * xaireI64Half()) + normMant));
      } else {
        const biased = (topE + 1023n);
        return xaireBitsToF64(((sign * xaireI64Half()) + ((biased * p52) + (normMant - p52))));
      }
    }
  }
}

/** Rounds an exact arbitrary-precision dyadic integer (sign, mag * 2^exp) directly to binary32 without double rounding. */
/** @param {unknown} mag @param {bigint} exp @param {bigint} sign @returns {number} */
function xaireRoundDyadicF32(mag, exp, sign) {
  if ((mag === 0n)) {
    if ((sign === 1n)) {
      return xaireF64NegZero();
    } else {
      return f64(0n);
    }
  } else {
    const bl = xaireBitlenLoop(mag, 0n);
    const sh = (bl - 24n);
    const eTop = (exp + (bl - 1n));
    if ((eTop > 127n)) {
      if ((sign === 1n)) {
        return xaireF64Ninf();
      } else {
        return xaireF64Inf();
      }
    } else if ((eTop < -150n)) {
      if ((sign === 1n)) {
        return xaireF64NegZero();
      } else {
        return f64(0n);
      }
    } else {
      const sh1 = ((eTop < -126n) ? (-149n - exp) : sh);
      const mant = (
        (sh1 <= 0n)
          ? (mag * xairePow2((0n - sh1)))
          : (() => {
            const d = xairePow2(sh1);
            const q = al_div(mag, d);
            const rem = al_mod(mag, d);
            const half = al_div(d, 2n);
            const up = (al_bool((rem > half)) || (al_bool((rem === half)) && al_bool((al_mod(q, 2n) === 1n))));
            if (al_truthy(up)) {
              return (q + 1n);
            } else {
              return q;
            }
          })()
      );
      const exp1 = (exp + sh1);
      const p23 = 8388608n;
      const p24 = 16777216n;
      const normMant = ((mant >= p24) ? al_div(mant, 2n) : mant);
      const normExp = ((mant >= p24) ? (exp1 + 1n) : exp1);
      const topE = (normExp + 23n);
      if ((topE > 127n)) {
        if ((sign === 1n)) {
          return xaireF64Ninf();
        } else {
          return xaireF64Inf();
        }
      } else if ((normMant < p23)) {
        return xaireBits32ToF64(((sign * 2147483648n) + normMant));
      } else {
        const biased = (topE + 127n);
        return xaireBits32ToF64(((sign * 2147483648n) + ((biased * p23) + (normMant - p23))));
      }
    }
  }
}

/** Unpacks a finite f64 into exact integer components (list sign significand exponent) for software FMA. */
/** @param {number} x @returns {XaaeIntList} */
function xaireF64UnpackFin(x) {
  const u = xaireF64ToBits(x);
  const p52 = 4503599627370496n;
  const sign = al_div(u, xaireI64Half());
  const rem1 = al_mod(u, xaireI64Half());
  const exp = al_div(rem1, p52);
  const frac = al_mod(rem1, p52);
  if (((exp === 0n) && (frac === 0n))) {
    return [sign, 0n, 0n];
  } else if ((exp === 0n)) {
    return [sign, frac, -1074n];
  } else {
    return [sign, (p52 + frac), (exp - 1075n)];
  }
}

/** Computes single-rounding IEEE-754 fused multiply-add (a*b + c) for f64/f32 using exact BigInt arithmetic and sticky bits. */
/** @param {number} a @param {number} b @param {number} c @param {boolean} isF32 @returns {number} */
function xaireFmaCore(a, b, c, isF32) {
  if ((al_truthy(xaireF64NanP(a)) || al_truthy(xaireF64NanP(b)) || al_truthy(xaireF64NanP(c)))) {
    return xaireF64Nan();
  } else if (((a === xaireF64Inf()) ||
    (a === xaireF64Ninf()) ||
    (b === xaireF64Inf()) ||
    (b === xaireF64Ninf()))) {
    if (((a === f64(0n)) || (b === f64(0n)))) {
      return xaireF64Nan();
    } else {
      const p = (a * b);
      const pneg = al_bool((p < f64(0n)));
      if (((c === xaireF64Inf()) && al_truthy(pneg))) {
        return xaireF64Nan();
      } else if (((c === xaireF64Ninf()) && (!al_truthy(pneg)))) {
        return xaireF64Nan();
      } else {
        return p;
      }
    }
  } else if (((c === xaireF64Inf()) || (c === xaireF64Ninf()))) {
    return c;
  } else {
    const ua = xaireF64UnpackFin(a);
    const ub = xaireF64UnpackFin(b);
    const uc = xaireF64UnpackFin(c);
    const sa = nth(0n, ua);
    const ma = nth(1n, ua);
    const ea = nth(2n, ua);
    const sb = nth(0n, ub);
    const mb = nth(1n, ub);
    const eb = nth(2n, ub);
    const sc = nth(0n, uc);
    const mc = nth(1n, uc);
    const ec = nth(2n, uc);
    const psign = ((sa === sb) ? 0n : 1n);
    const pmag = (ma * mb);
    const pexp = (ea + eb);
    if (((pmag === 0n) && (mc === 0n))) {
      if (((psign === 1n) && (sc === 1n))) {
        return xaireF64NegZero();
      } else {
        return f64(0n);
      }
    } else if ((pmag === 0n)) {
      if (al_truthy(isF32)) {
        return xaireRoundF32(c);
      } else {
        return c;
      }
    } else if ((mc === 0n)) {
      if (al_truthy(isF32)) {
        return xaireRoundDyadicF32(pmag, pexp, psign);
      } else {
        return xaireRoundDyadicF64(pmag, pexp, psign);
      }
    } else {
      const pSigned = ((psign === 1n) ? (0n - pmag) : pmag);
      const cSigned = ((sc === 1n) ? (0n - mc) : mc);
      const diff = (pexp - ec);
      if ((diff > 120n)) {
        const sh = (diff - 120n);
        const d = xairePow2(sh);
        const cHi = xaireTruncDiv(cSigned, d);
        const cStk = ((al_mod(cSigned, d) === 0n) ? 0n : ((cSigned < 0n) ? -1n : 1n));
        const pSc = (pSigned * xairePow2(120n));
        const tot = (pSc + (cHi + cStk));
        const tsign = ((tot < 0n) ? 1n : 0n);
        const tmag = ((tot < 0n) ? (0n - tot) : tot);
        if ((tot === 0n)) {
          return f64(0n);
        } else if (al_truthy(isF32)) {
          return xaireRoundDyadicF32(tmag, (pexp - 120n), tsign);
        } else {
          return xaireRoundDyadicF64(tmag, (pexp - 120n), tsign);
        }
      } else if ((diff < -120n)) {
        const sh = (-120n - diff);
        const d = xairePow2(sh);
        const pHi = xaireTruncDiv(pSigned, d);
        const pStk = ((al_mod(pSigned, d) === 0n) ? 0n : ((pSigned < 0n) ? -1n : 1n));
        const cSc = (cSigned * xairePow2(120n));
        const tot = (cSc + (pHi + pStk));
        const tsign = ((tot < 0n) ? 1n : 0n);
        const tmag = ((tot < 0n) ? (0n - tot) : tot);
        if ((tot === 0n)) {
          return f64(0n);
        } else if (al_truthy(isF32)) {
          return xaireRoundDyadicF32(tmag, (ec - 120n), tsign);
        } else {
          return xaireRoundDyadicF64(tmag, (ec - 120n), tsign);
        }
      } else {
        const baseE = ((pexp < ec) ? pexp : ec);
        const pSc = (pSigned * xairePow2((pexp - baseE)));
        const cSc = (cSigned * xairePow2((ec - baseE)));
        const tot = (pSc + cSc);
        if ((tot === 0n)) {
          return f64(0n);
        } else {
          const tsign = ((tot < 0n) ? 1n : 0n);
          const tmag = ((tot < 0n) ? (0n - tot) : tot);
          if (al_truthy(isF32)) {
            return xaireRoundDyadicF32(tmag, baseE, tsign);
          } else {
            return xaireRoundDyadicF64(tmag, baseE, tsign);
          }
        }
      }
    }
  }
}

/** Double-precision single-rounding FMA wrapper for AIR-L l.fma and SIMD f64 v.fma. */
/** @param {number} a @param {number} b @param {number} c @returns {number} */
function xaireF64Fma(a, b, c) {
  return xaireFmaCore(a, b, c, null);
}

/** Single-precision single-rounding FMA wrapper avoiding double rounding via direct binary32 rounding. */
/** @param {number} a @param {number} b @param {number} c @returns {number} */
function xaireF32Fma(a, b, c) {
  return xaireFmaCore(a, b, c, true);
}

/** Evaluates ordered and unordered IEEE-754 floating-point comparison predicates for AIR-L l.fcmp. */
/** @param {string} pred @param {number} a @param {number} b @returns {boolean} */
function xaireFcmp(pred, a, b) {
  const ord = (al_bool((a === a)) && al_bool((b === b)));
  if ((al_equal(pred, "eq") || al_equal(pred, "oeq") || al_equal(pred, "=="))) {
    return (al_truthy(ord) ? al_bool((a === b)) : null);
  } else if ((al_equal(pred, "ne") || al_equal(pred, "une") || al_equal(pred, "!="))) {
    return (al_bool((!al_truthy(ord))) || al_bool((!(a === b))));
  } else if (al_equal(pred, "one")) {
    return (al_truthy(ord) ? al_bool((!(a === b))) : null);
  } else if (al_equal(pred, "ueq")) {
    return (al_bool((!al_truthy(ord))) || al_bool((a === b)));
  } else if ((al_equal(pred, "lt") || al_equal(pred, "olt") || al_equal(pred, "<"))) {
    return (al_truthy(ord) ? al_bool((a < b)) : null);
  } else if ((al_equal(pred, "le") || al_equal(pred, "ole") || al_equal(pred, "<="))) {
    return (al_truthy(ord) ? (al_bool((a < b)) || al_bool((a === b))) : null);
  } else if ((al_equal(pred, "gt") || al_equal(pred, "ogt") || al_equal(pred, ">"))) {
    return (al_truthy(ord) ? al_bool((a > b)) : null);
  } else if ((al_equal(pred, "ge") || al_equal(pred, "oge") || al_equal(pred, ">="))) {
    return (al_truthy(ord) ? (al_bool((a > b)) || al_bool((a === b))) : null);
  } else if (al_equal(pred, "ult")) {
    return (al_bool((!al_truthy(ord))) || al_bool((a < b)));
  } else if (al_equal(pred, "ule")) {
    return (al_bool((!al_truthy(ord))) || (al_bool((a < b)) || al_bool((a === b))));
  } else if (al_equal(pred, "ugt")) {
    return (al_bool((!al_truthy(ord))) || al_bool((a > b)));
  } else if (al_equal(pred, "uge")) {
    return (al_bool((!al_truthy(ord))) || (al_bool((a > b)) || al_bool((a === b))));
  } else if (al_equal(pred, "ord")) {
    return ord;
  } else if (al_equal(pred, "uno")) {
    return al_bool((!al_truthy(ord)));
  } else {
    return (al_truthy(ord) ? al_bool((a === b)) : null);
  }
}

/** Wraps a signed 64-bit wrapped integer as a tagged AIR-L raw i64 runtime value. */
function xaireMkI64(n) {
  return [sym("xaire-i64"), xaireI64Wrap(n)];
}

/** Wraps an integer masked to the signed bit width of an AIR integer type as a raw i64 value. */
function xaireMkIntTyped(n, ty) {
  return [sym("xaire-i64"), xaireIntWrap(n, xaireTypeBits(ty))];
}

/** Wraps an unboxed host f64 as a tagged AIR-L raw float value. */
function xaireMkF64(x) {
  return [sym("xaire-f64"), x];
}

/** Wraps an unsigned 64-bit address as a tagged AIR-L raw pointer value. */
function xaireMkPtr(addr) {
  return [sym("xaire-ptr"), xaireUwrap(addr, 64n)];
}

/** Wraps a boolean condition as a tagged AIR b1 value using pre-allocated singleton pairs. */
function xaireMkB1(b) {
  if ((b === null)) {
    return [sym("xaire-b1"), null];
  } else {
    return [sym("xaire-b1"), true];
  }
}

/** Constructs a tagged SIMD vector value pairing its element type name with a list of raw lane values. */
function xaireMkVec(ety, elems) {
  return [sym("xaire-vec"), ety, elems];
}

/** Constructs a tagged AIR-L heap reference pairing a 64-bit aligned base address with a 3-bit Alien value tag. */
function xaireMkHref(addr, tag) {
  return [sym("xaire-href"), xaireUwrap(addr, 64n), tag];
}

/** Constructs a tagged AIR-H closure value holding the target function name and captured environment list. */
function xaireMkClo(fnName, caps) {
  return [sym("xaire-clo"), fnName, caps];
}

/** Constructs a tagged AIR-H struct value pairing its kind name with an ordered field list. */
function xaireMkStruct(kind, fields) {
  return [sym("xaire-struct"), kind, fields];
}

/** Wraps an arena-allocated value with its generation id so use-after-free can be detected after arena exit. */
function xaireMkAobj(gen, payload) {
  return [sym("xaire-aobj"), gen, payload];
}

/** Checks whether a runtime value is an internal tagged record with a specific symbol head. */
/** @param {unknown} v @param {string} tag @returns {boolean} */
function xaireTagHeadP(v, tag) {
  return (pairp(v) && al_eq(head(v), tag));
}

/** Recognizes unboxed AIR-L raw values (i64, f64, ptr, b1, SIMD vec) distinct from boxed val objects. */
/** @param {unknown} v @returns {boolean} */
function xaireRawP(v) {
  return (
    pairp(v) &&
    (
      al_eq(head(v), sym("xaire-i64")) ||
      (
        al_eq(head(v), sym("xaire-f64")) ||
        (
          al_eq(head(v), sym("xaire-ptr")) ||
          (al_eq(head(v), sym("xaire-b1")) || al_eq(head(v), sym("xaire-vec")))
        )
      )
    )
  );
}

/** Wraps a closure thunk as an interpreter future value for `rt_b_future`/`rt_b_force`. */
function xaireMkFut(clo) {
  return [sym("xaire-fut"), clo];
}

/** Recognizes interpreter-internal boxed wrapper records that must not be treated as user cons pairs. */
/** @param {unknown} v @returns {boolean} */
function xaireSpecialValP(v) {
  return (
    pairp(v) &&
    (
      al_eq(head(v), sym("xaire-href")) ||
      (
        al_eq(head(v), sym("xaire-clo")) ||
        (
          al_eq(head(v), sym("xaire-fut")) ||
          (
            al_eq(head(v), sym("xaire-struct")) ||
            (al_eq(head(v), sym("xaire-aobj")) || al_eq(head(v), sym("xaire-hamt-fallback")))
          )
        )
      )
    )
  );
}

/** Extracts an integer from raw i64/ptr/b1 or boxed integer values for permissive AIR-L integer consumers. */
function xaireUnwrapInt(v) {
  if (al_truthy(xaireTagHeadP(v, sym("xaire-i64")))) {
    return nth(1n, v);
  } else if (al_truthy(xaireTagHeadP(v, sym("xaire-ptr")))) {
    return nth(1n, v);
  } else if (al_truthy(xaireTagHeadP(v, sym("xaire-b1")))) {
    if (al_truthy(nth(1n, v))) {
      return 1n;
    } else {
      return 0n;
    }
  } else if (numberp(v)) {
    return v;
  } else {
    return null;
  }
}

/** Extracts an integer only from raw i64 or boxed integer values, rejecting pointers and b1 booleans. */
function xaireUnwrapStrictInt(v) {
  if (al_truthy(xaireTagHeadP(v, sym("xaire-i64")))) {
    return nth(1n, v);
  } else if (numberp(v)) {
    return v;
  } else {
    return null;
  }
}

/** Extracts a host f64 from either a raw xaire-f64 wrapper or a boxed host f64. */
function xaireUnwrapF64(v) {
  if (al_truthy(xaireTagHeadP(v, sym("xaire-f64")))) {
    return nth(1n, v);
  } else if (f64p(v)) {
    return v;
  } else {
    return null;
  }
}

/** Interprets a b1, raw i64 (nonzero), or boxed val (non-nil) as a branch/select truth value. */
/** @param {unknown} v @returns {boolean} */
function xaireB1TrueP(v) {
  if (pairp(v)) {
    const h = head(v);
    if (al_eq(h, sym("xaire-b1"))) {
      return al_bool((!(head(tail(v)) === null)));
    } else if (al_eq(h, sym("xaire-i64"))) {
      return al_bool((!(head(tail(v)) === 0n)));
    } else {
      return true;
    }
  } else {
    return al_bool((!(v === null)));
  }
}

/** Dereference arena wrapper (checking dead_gens). Returns (values ok v-or-trap). */
/** @param {unknown} v @param {XaaeGenSet} deadGens @returns {[boolean, unknown]} */
function xaireDeref(v, deadGens) {
  if ((pairp(v) && al_eq(head(v), sym("xaire-aobj")))) {
    const gen = head(tail(v));
    const payload = head(tail(tail(v)));
    if (deadGens.has(gen)) {
      return [null, [sym("trap"), "arena-use-after-free", ("deref of dead arena generation " + al_str(gen))]];
    } else {
      return xaireDeref(payload, deadGens);
    }
  } else {
    return [true, v];
  }
}

/** Tags a newly allocated value with the innermost active arena generation, or leaves it bare outside arenas. */
/** @param {unknown} v @param {XaaeArenaStack} arenaStack */
function xaireWrapArena(v, arenaStack) {
  if ((arenaStack === null)) {
    return v;
  } else {
    return xaireMkAobj(head(head(arenaStack)), v);
  }
}

/**
 * Tail-recursive deep check ensuring no nested dead arena objects exist
 * Prepends a list of values onto the dead-arena traversal worklist.
 */
/** @template A @param {readonly A[]} xs @param {readonly A[]} wl @returns {readonly A[]} */
function xairePushAllWl(xs, wl) {
  if ((xs === null)) {
    return wl;
  } else {
    return xairePushAllWl(tail(xs), cons(head(xs), wl));
  }
}

/** Pushes all keys and values of a map onto the dead-arena traversal worklist. */
/** @template Kt, Vt @param {readonly Kt[]} ks @param {ReadonlyMap<Kt, Vt>} m @param {XaaeAnyList} wl @returns {XaaeAnyList} */
function xairePushMapWl(ks, m, wl) {
  if ((ks === null)) {
    return wl;
  } else {
    const k = head(ks);
    return xairePushMapWl(tail(ks), m, cons(k, cons(m.get(k), wl)));
  }
}

/** Iteratively walks nested values and hrefs via an explicit worklist, trapping on any dead arena generation. */
/** @param {XaaeAnyList} wl @param {XaaeGenSet} deadGens @param {XaaeIntMap} agen @returns {[boolean, unknown]} */
function xaireCheckNoDeadWl(wl, deadGens, agen) {
  if ((wl === null)) {
    return [true, null];
  } else {
    const cur = head(wl);
    const rem = tail(wl);
    const [ok, dv] = xaireDeref(cur, deadGens);
    if ((ok === null)) {
      return [null, dv];
    } else if (al_truthy(xaireTagHeadP(dv, sym("xaire-href")))) {
      const addr = nth(1n, dv);
      const g = agen.get(addr);
      if ((numberp(g) && deadGens.has(g))) {
        return [null, [sym("trap"), "arena-use-after-free", ("dead arena href 0x" + xaireToHex(addr))]];
      } else {
        return xaireCheckNoDeadWl(rem, deadGens, agen);
      }
    } else if (al_truthy(xaireRawP(dv))) {
      return xaireCheckNoDeadWl(rem, deadGens, agen);
    } else if (al_truthy(xaireTagHeadP(dv, sym("xaire-clo")))) {
      return xaireCheckNoDeadWl(xairePushAllWl(nth(2n, dv), rem), deadGens, agen);
    } else if (al_truthy(xaireTagHeadP(dv, sym("xaire-fut")))) {
      return xaireCheckNoDeadWl(cons(nth(1n, dv), rem), deadGens, agen);
    } else if (al_truthy(xaireTagHeadP(dv, sym("xaire-struct")))) {
      return xaireCheckNoDeadWl(xairePushAllWl(nth(2n, dv), rem), deadGens, agen);
    } else if (pairp(dv)) {
      return xaireCheckNoDeadWl(cons(head(dv), cons(tail(dv), rem)), deadGens, agen);
    } else if (vecp(dv)) {
      return xaireCheckNoDeadWl(xairePushAllWl(xaireVecToList(dv), rem), deadGens, agen);
    } else if (mapp(dv)) {
      return xaireCheckNoDeadWl(xairePushMapWl(mapKeys(dv), dv, rem), deadGens, agen);
    } else {
      return xaireCheckNoDeadWl(rem, deadGens, agen);
    }
  }
}

/**
 * Tail-recursive deep structural equality (checking dead-gens at every level; closures compared by eq)
 * Pushes element-wise pairs from two lists onto the deep structural-equality worklist.
 */
/** @template A, B @param {readonly A[]} xs @param {readonly B[]} ys @param {XaaePairList<A, B>} wl @returns {XaaePairList<A, B>} */
function xairePushZipWl(xs, ys, wl) {
  if (((xs === null) || (ys === null))) {
    return wl;
  } else {
    return xairePushZipWl(tail(xs), tail(ys), cons(cons(head(xs), head(ys)), wl));
  }
}

/** Verifies matching map keys and pushes corresponding value pairs onto the deep equality worklist. */
/** @template Kt, Vt @param {readonly Kt[]} ks @param {ReadonlyMap<Kt, Vt>} m1 @param {ReadonlyMap<Kt, Vt>} m2 @param {XaaePairList<Vt, Vt>} wl @returns {[boolean, XaaePairList<Vt, Vt>]} */
function xairePushMapCmpWl(ks, m1, m2, wl) {
  if ((ks === null)) {
    return [true, wl];
  } else {
    const k = head(ks);
    if ((!m2.has(k))) {
      return [null, null];
    } else {
      return xairePushMapCmpWl(tail(ks), m1, m2, cons(cons(m1.get(k), m2.get(k)), wl));
    }
  }
}

/** Accumulates 32-bit little-endian unsigned limbs of a tag-6 heap BigInt href from highest to lowest limb. */
/** @param {XaaeMemMap} mem @param {unknown} addr @param {bigint} i @param {unknown} acc */
function xaireHrefBigintMag(mem, addr, i, acc) {
  if ((i < 0n)) {
    return acc;
  } else {
    const limb = xaireReadBytesLeLoop(mem, (addr + 24n + (i * 4n)), 0n, 4n, 0n);
    return xaireHrefBigintMag(mem, addr, (i - 1n), ((acc * 4294967296n) + limb));
  }
}

/** Reconstructs the signed host integer value of a tag-6 heap BigInt href (header kind 48, sign at +8, nlimbs at +16, u32 limbs at +24). */
/** @param {unknown} addr @param {XaaeMemMap} mem */
function xaireHrefBigintVal(addr, mem) {
  const hk = xaireHrefHdrKind(addr, mem);
  const sign = xaireUnwrapInt(xaireMemLoad(mem, (addr + 8n), "i64"));
  const nl = xaireUnwrapInt(xaireMemLoad(mem, (addr + 16n), "i64"));
  if ((numberp(hk) && (hk === 48n) && numberp(sign) && numberp(nl) && (nl >= 0n) && (nl <= 16384n))) {
    const mag = xaireHrefBigintMag(mem, addr, (nl - 1n), 0n);
    if ((sign < 0n)) {
      return (0n - mag);
    } else {
      return mag;
    }
  } else {
    return null;
  }
}

/** Reads raw f64 or i64 fields from a kind-120/152 heap struct href (starting at offset 16 up to totb) as host values. */
/** @param {XaaeMemMap} mem @param {unknown} addr @param {bigint} off @param {bigint} totb @param {boolean} isF64 @param {XaaeAnyList} acc @returns {XaaeAnyList} */
function xaireHrefRawStructFields(mem, addr, off, totb, isF64, acc) {
  if ((off >= totb)) {
    return reverse(acc);
  } else {
    const el = (
      al_truthy(isF64)
        ? xaireUnwrapF64(xaireMemLoad(mem, (addr + off), "f64"))
        : xaireUnwrapInt(xaireMemLoad(mem, (addr + off), "i64"))
    );
    return xaireHrefRawStructFields(mem, addr, (off + 8n), totb, isF64, cons(el, acc));
  }
}

/** Dereferences arena wrappers and reifies single-level heap hrefs (pairs, vecs, boxed f64, BigInt) from virtual memory. */
/** @param {unknown} v @param {XaaeGenSet} deadGens @param {XaaeMemMap} mem @returns {[boolean, unknown]} */
function xaireDerefMem(v, deadGens, mem) {
  if ((!pairp(v))) {
    return [true, v];
  } else {
    const [ok, dv] = xaireDeref(v, deadGens);
    if ((ok === null)) {
      return [null, dv];
    } else if ((pairp(dv) && al_eq(head(dv), sym("xaire-href")) && (!(mem === null)))) {
      const addr = head(tail(dv));
      const htag = head(tail(tail(dv)));
      if ((htag === 1n)) {
        return [true, cons(xaireMemLoad(mem, (addr + 8n), "val"), xaireMemLoad(mem, (addr + 16n), "val"))];
      } else if ((htag === 5n)) {
        const hk = xaireHrefHdrKind(addr, mem);
        if ((numberp(hk) && (hk === 104n))) {
          const vlen = xaireUnwrapInt(xaireMemLoad(mem, (addr + 8n), "i64"));
          return [true, xaireListToVec(xaireHrefVecToList(mem, addr, 0n, vlen, null))];
        } else if ((numberp(hk) && (hk === 216n))) {
          return [true, xaireUnwrapF64(xaireMemLoad(mem, (addr + 8n), "f64"))];
        } else {
          return [true, dv];
        }
      } else if ((htag === 6n)) {
        const iv = xaireHrefBigintVal(addr, mem);
        if (numberp(iv)) {
          return [true, iv];
        } else {
          return [true, dv];
        }
      } else {
        return [true, dv];
      }
    } else {
      return [true, dv];
    }
  }
}

/** Walks a cons spine (unwrapping arena wrappers and tag-1 heap hrefs) for top-level result reification. */
/** @param {unknown} cur @param {XaaeMemMap} mem @param {XaaeAnyList} revAcc */
function xaireReifyMemCollectSpine(cur, mem, revAcc) {
  if (al_truthy(xaireTagHeadP(cur, sym("xaire-aobj")))) {
    return xaireReifyMemCollectSpine(nth(2n, cur), mem, revAcc);
  } else if ((cur === null)) {
    return [reverse(revAcc), null];
  } else if ((al_truthy(xaireTagHeadP(cur, sym("xaire-href"))) && (nth(2n, cur) === 1n) && (!(mem === null)))) {
    const addr = nth(1n, cur);
    return xaireReifyMemCollectSpine(xaireMemLoad(mem, (addr + 16n), "val"), mem, cons(xaireMemLoad(mem, (addr + 8n), "val"), revAcc));
  } else if ((pairp(cur) && (!al_truthy(xaireRawP(cur))) && (!al_truthy(xaireSpecialValP(cur))))) {
    return xaireReifyMemCollectSpine(tail(cur), mem, cons(head(cur), revAcc));
  } else {
    return [reverse(revAcc), cur];
  }
}

/** Explicit-stack iterative loop materializing AIR-L heap hrefs and arena wrappers at arbitrary nesting depth. */
/** @param {string} mode @param {unknown} v @param {XaaeAnyList} stk @param {XaaeMemMap} mem */
function xaireReifyMemLoop(mode, v, stk, mem) {
  if (al_eq(mode, sym("enter"))) {
    if (al_truthy(xaireTagHeadP(v, sym("xaire-aobj")))) {
      return xaireReifyMemLoop(sym("enter"), nth(2n, v), stk, mem);
    } else if ((al_truthy(xaireTagHeadP(v, sym("xaire-href"))) && (!(mem === null)))) {
      const addr = nth(1n, v);
      const htag = nth(2n, v);
      if ((htag === 1n)) {
        const [elems, tail_2] = xaireReifyMemCollectSpine(v, mem, null);
        return xaireReifyMemLoop(sym("enter"), head(elems), cons([sym("list-elems"), tail(elems), null, al_bool((!(tail_2 === null))), tail_2], stk), mem);
      } else if ((htag === 5n)) {
        const hk = xaireHrefHdrKind(addr, mem);
        if ((numberp(hk) && (hk === 104n))) {
          const vlen = xaireUnwrapInt(xaireMemLoad(mem, (addr + 8n), "i64"));
          if ((numberp(vlen) && (vlen >= 0n))) {
            const items = xaireHrefVecToList(mem, addr, 0n, vlen, null);
            if ((items === null)) {
              return xaireReifyMemLoop(sym("ret"), [], stk, mem);
            } else {
              return xaireReifyMemLoop(sym("enter"), head(items), cons([sym("vec-items"), tail(items), null], stk), mem);
            }
          } else {
            return xaireReifyMemLoop(sym("ret"), v, stk, mem);
          }
        } else if ((numberp(hk) && ((hk === 120n) || (hk === 152n)))) {
          const totb = xaireHrefTotb(addr, mem);
          if ((totb >= 16n)) {
            const fs = xaireHrefRawStructFields(mem, addr, 16n, totb, al_bool((hk === 120n)), null);
            return xaireReifyMemLoop(sym("enter"), xaireMemLoad(mem, (addr + 8n), "val"), cons([sym("raw-struct"), fs], stk), mem);
          } else {
            return xaireReifyMemLoop(sym("ret"), v, stk, mem);
          }
        } else if ((numberp(hk) && (hk === 216n))) {
          return xaireReifyMemLoop(sym("ret"), xaireUnwrapF64(xaireMemLoad(mem, (addr + 8n), "f64")), stk, mem);
        } else {
          return xaireReifyMemLoop(sym("ret"), v, stk, mem);
        }
      } else if ((htag === 6n)) {
        const iv = xaireHrefBigintVal(addr, mem);
        return xaireReifyMemLoop(sym("ret"), (numberp(iv) ? iv : v), stk, mem);
      } else {
        return xaireReifyMemLoop(sym("ret"), v, stk, mem);
      }
    } else if ((pairp(v) && (!al_truthy(xaireRawP(v))) && (!al_truthy(xaireSpecialValP(v))))) {
      const [elems, tail_2] = xaireReifyMemCollectSpine(v, mem, null);
      return xaireReifyMemLoop(sym("enter"), head(elems), cons([sym("list-elems"), tail(elems), null, al_bool((!(tail_2 === null))), tail_2], stk), mem);
    } else if (vecp(v)) {
      const items = xaireVecToList(v);
      if ((items === null)) {
        return xaireReifyMemLoop(sym("ret"), [], stk, mem);
      } else {
        return xaireReifyMemLoop(sym("enter"), head(items), cons([sym("vec-items"), tail(items), null], stk), mem);
      }
    } else if (mapp(v)) {
      const kvs = xaireMapPlainPairs(v);
      if ((kvs === null)) {
        return xaireReifyMemLoop(sym("ret"), new Map(), stk, mem);
      } else {
        return xaireReifyMemLoop(sym("enter"), head(head(kvs)), cons([sym("map-kvs"), tail(kvs), null, sym("key"), tail(head(kvs)), null], stk), mem);
      }
    } else {
      return xaireReifyMemLoop(sym("ret"), v, stk, mem);
    }
  } else if ((stk === null)) {
    return v;
  } else {
    const fr = head(stk);
    const rest = tail(stk);
    const ftag = head(fr);
    if (al_eq(ftag, sym("vec-items"))) {
      const rem = nth(1n, fr);
      const ndone = cons(v, nth(2n, fr));
      if ((rem === null)) {
        return xaireReifyMemLoop(sym("ret"), xaireListToVec(reverse(ndone)), rest, mem);
      } else {
        return xaireReifyMemLoop(sym("enter"), head(rem), cons([sym("vec-items"), tail(rem), ndone], rest), mem);
      }
    } else if (al_eq(ftag, sym("raw-struct"))) {
      return xaireReifyMemLoop(sym("ret"), xaireListToVec(cons(v, nth(1n, fr))), rest, mem);
    } else if (al_eq(ftag, sym("list-elems"))) {
      const rem = nth(1n, fr);
      const ndone = cons(v, nth(2n, fr));
      const hasTail = nth(3n, fr);
      const rawTail = nth(4n, fr);
      if ((!(rem === null))) {
        return xaireReifyMemLoop(sym("enter"), head(rem), cons([sym("list-elems"), tail(rem), ndone, hasTail, rawTail], rest), mem);
      } else if (al_truthy(hasTail)) {
        return xaireReifyMemLoop(sym("enter"), rawTail, cons([sym("list-tail"), ndone], rest), mem);
      } else {
        return xaireReifyMemLoop(sym("ret"), reverse(ndone), rest, mem);
      }
    } else if (al_eq(ftag, sym("list-tail"))) {
      return xaireReifyMemLoop(sym("ret"), xaireRtAppendPrefix(nth(1n, fr), v), rest, mem);
    } else {
      const remKvs = nth(1n, fr);
      const phase = nth(3n, fr);
      const slot = nth(4n, fr);
      const rpairs = nth(5n, fr);
      if (al_eq(phase, sym("key"))) {
        return xaireReifyMemLoop(sym("enter"), slot, cons([sym("map-kvs"), remKvs, null, sym("val"), v, rpairs], rest), mem);
      } else {
        const np = cons(cons(slot, v), rpairs);
        if ((remKvs === null)) {
          return xaireReifyMemLoop(sym("ret"), xaireMapFromReified(np, new Map()), rest, mem);
        } else {
          return xaireReifyMemLoop(sym("enter"), head(head(remKvs)), cons([sym("map-kvs"), tail(remKvs), null, sym("key"), tail(head(remKvs)), np], rest), mem);
        }
      }
    }
  }
}

/**
 * Host map of reified (key . value) entries; a key containing NaN gets its own entry with its value kept in the map's
 * registry (as xaire-map-put-key does), so displaying the reified map still shows it.
 */
/** @param {XaaePairList<unknown, unknown>} ps @param {XaaeEnvMap} m @returns {XaaeEnvMap} */
function xaireMapFromReified(ps, m) {
  if ((ps === null)) {
    return m;
  } else {
    const k = head(head(ps));
    const v = tail(head(ps));
    return xaireMapFromReified(tail(ps), (
      al_equal(k, k)
        ? mapPut(m, k, v)
        : mapPut(mapPut(m, k, xaireMkvTag), xaireNanregKey(), cons([xaireMkvTag, k, v, k], xaireMapNanreg(m)))
    ));
  }
}

/** Converts AIR-L heap hrefs (pairs, vecs, raw structs, boxed f64, BigInt) and arena wrappers into host values iteratively. */
/** @param {unknown} v @param {XaaeMemMap} mem */
function xaireReifyMemVal(v, mem) {
  return xaireReifyMemLoop(sym("enter"), v, null, mem);
}

/**
 * Worklist walk: true when a (dereferenced) map key is an AIR-L heap href, or reaches an href, arena wrapper, or
 * internal map-entry box (xaire-mkv / nanreg) through pairs, vectors, structs or maps; such keys need a canonical form
 * because host `equal` would compare their addresses, generations, or internal wrapper boxes.
 */
/** @param {XaaeAnyList} wl @param {boolean} top @returns {boolean} */
function xaireKeyCanonLoop(wl, top) {
  if ((wl === null)) {
    return null;
  } else {
    const v = head(wl);
    const rem = tail(wl);
    if (al_truthy(xaireTagHeadP(v, sym("xaire-href")))) {
      return true;
    } else if (al_truthy(xaireTagHeadP(v, sym("xaire-aobj")))) {
      if (al_truthy(top)) {
        return xaireKeyCanonLoop(cons(nth(2n, v), rem), null);
      } else {
        return true;
      }
    } else if (al_truthy(xaireTagHeadP(v, sym("xaire-struct")))) {
      return xaireKeyCanonLoop(append(nth(2n, v), rem), null);
    } else if ((al_truthy(xaireMkvP(v)) || al_truthy(xaireNanregKeyP(v)))) {
      return true;
    } else if ((pairp(v) && (!al_truthy(xaireRawP(v))) && (!al_truthy(xaireSpecialValP(v))))) {
      return xaireKeyCanonLoop(cons(head(v), cons(tail(v), rem)), null);
    } else if (vecp(v)) {
      return xaireKeyCanonLoop(append(xaireVecToList(v), rem), null);
    } else if (mapp(v)) {
      return xaireKeyCanonLoop(xairePushMapWl(mapKeys(v), v, rem), null);
    } else {
      return xaireKeyCanonLoop(rem, null);
    }
  }
}

/**
 * Canonical host map key: a key reaching AIR-L heap hrefs (raw structs, pairs, vecs, boxed f64, BigInt) is reified to a
 * host value, so lookups use the same structural `equal` (and map-keys the same order) as native code and alien-eval
 * instead of the virtual address of one particular copy; other keys are used as-is.
 */
/** @param {XaaeMemMap} mem */
function xaireMapKey(dk, mem) {
  if (((!(mem === null)) && al_truthy(xaireKeyCanonLoop([dk], true)))) {
    return xaireReifyMemVal(dk, mem);
  } else {
    return dk;
  }
}

/**
 * Unforgeable private tag of a map entry stored under a canonical key: #(tag original-key value), or
 * #(tag original-key value canonical-key) for an entry whose key contains NaN (see xaire-map-put-key).
 */
function xaireMkvTag(x) {
  return x;
}

/** True when a stored map value is a canonical-key entry box. */
/** @returns {boolean} */
function xaireMkvP(v) {
  return (
    vecp(v) &&
    (al_bool((al_len(v) >= 3n)) && (al_bool((al_len(v) <= 4n)) && al_eq(al_at(v, 0n), xaireMkvTag)))
  );
}

/** Stored map value -> program value (unboxing a canonical-key entry). */
function xaireMkvVal(v) {
  if (al_truthy(xaireMkvP(v))) {
    return al_at(v, 2n);
  } else {
    return v;
  }
}

/** Stored map key/value -> the key object the program inserted (raw-struct hrefs stay usable by accessors). */
function xaireMkvKey(k, v) {
  if (al_truthy(xaireMkvP(v))) {
    return al_at(v, 1n);
  } else {
    return k;
  }
}

/** Host key of a map's NaN-key registry: it holds a private host closure, so no program key is ever equal to it. */
function xaireNanregKey() {
  return [xaireMkvTag, sym("nanreg")];
}

/** True for the registry key in a host key list. */
/** @returns {boolean} */
function xaireNanregKeyP(k) {
  return (vecp(k) && (al_bool((al_len(k) === 2n)) && al_eq(al_at(k, 0n), xaireMkvTag)));
}

/** The NaN-key entry boxes #(tag original-key value canonical-key) of a host map (nil when it has none). */
/** @param {XaaeEnvMap} m @returns {XaaeAnyList} */
function xaireMapNanreg(m) {
  return al_map_get_or(m, xaireNanregKey(), null);
}

/**
 * Insert KEY -> VAL with structural key semantics. A key needing canonicalization is stored under its reified form with
 * the value boxed together with the original key object, so map-keys returns what the program put. A key containing
 * NaN never equals itself, so (exactly as natively) each such put adds an entry that no get/has/del can find; its host
 * entry only orders it among the keys, and its data lives in the map's registry, matched back by xaire-map-entries.
 */
/** @param {XaaeEnvMap} m @param {XaaeMemMap} mem @returns {XaaeEnvMap} */
function xaireMapPutKey(m, k, v, mem) {
  const ck = xaireMapKey(k, mem);
  if ((!(al_equal(ck, ck)))) {
    return mapPut(mapPut(m, ck, xaireMkvTag), xaireNanregKey(), cons([xaireMkvTag, k, v, ck], xaireMapNanreg(m)));
  } else if (al_eq(ck, k)) {
    return mapPut(m, k, v);
  } else {
    return mapPut(m, ck, [xaireMkvTag, k, v]);
  }
}

/** Look up KEY with structural key semantics, unboxing canonical-key entries (nil when absent). */
/** @param {XaaeEnvMap} m @param {XaaeMemMap} mem */
function xaireMapGetKey(m, k, mem) {
  return xaireMkvVal(m.get(xaireMapKey(k, mem)));
}

/** Number of program entries of a host map (the NaN-key registry is not one). */
/** @param {XaaeEnvMap} m @returns {bigint} */
function xaireMapCount(m) {
  if (m.has(xaireNanregKey())) {
    return (al_len(m) - 1n);
  } else {
    return al_len(m);
  }
}

/** Merge two host maps like map-merge: NaN-key entries never collide, so both registries survive. */
/** @param {XaaeEnvMap} a @param {XaaeEnvMap} b @returns {XaaeEnvMap} */
function xaireMapMerge(a, b) {
  const ra = xaireMapNanreg(a);
  const rb = xaireMapNanreg(b);
  const m = mapMerge(a, b);
  if (((ra === null) || (rb === null))) {
    return m;
  } else {
    return mapPut(m, xaireNanregKey(), append(rb, ra));
  }
}

/** Element-wise equality of two f64-vec or f32-vec values treating two NaNs as equal. */
/** @param {bigint} i @param {bigint} n @param {boolean} isF32 @returns {boolean} */
function xaireFvecNanEqP(a, b, i, n, isF32) {
  if ((i >= n)) {
    return true;
  } else {
    const x = (al_truthy(isF32) ? al_vec_ref(a, i) : al_vec_ref(a, i));
    const y = (al_truthy(isF32) ? al_vec_ref(b, i) : al_vec_ref(b, i));
    if (((al_truthy(xaireF64NanP(x)) && al_truthy(xaireF64NanP(y))) || al_equal(x, y))) {
      return xaireFvecNanEqP(a, b, (i + 1n), n, isF32);
    } else {
      return null;
    }
  }
}

/** Structural equality treating two NaNs as equal (worklist of pairs), used to match a NaN host key to its registry box. */
/** @param {XaaePairList<unknown, unknown>} wl @returns {boolean} */
function xaireNanEqualWl(wl) {
  if ((wl === null)) {
    return true;
  } else {
    const a = head(head(wl));
    const b = tail(head(wl));
    const rem = tail(wl);
    if ((f64p(a) && f64p(b))) {
      if (((al_truthy(xaireF64NanP(a)) && al_truthy(xaireF64NanP(b))) || al_equal(a, b))) {
        return xaireNanEqualWl(rem);
      } else {
        return null;
      }
    } else if ((pairp(a) && pairp(b))) {
      return xaireNanEqualWl(cons(cons(head(a), head(b)), cons(cons(tail(a), tail(b)), rem)));
    } else if ((vecp(a) && vecp(b))) {
      if ((al_len(a) === al_len(b))) {
        return xaireNanEqualWl(xairePushZipWl(xaireVecToList(a), xaireVecToList(b), rem));
      } else {
        return null;
      }
    } else if ((mapp(a) && mapp(b))) {
      if ((xaireMapCount(a) === xaireMapCount(b))) {
        return xaireNanEqualWl(xairePushZipWl(xaireMapPlainPairs(a), xaireMapPlainPairs(b), rem));
      } else {
        return null;
      }
    } else if (((a instanceof Float64Array) && (b instanceof Float64Array))) {
      if (((al_len(a) === al_len(b)) && al_truthy(xaireFvecNanEqP(a, b, 0n, al_len(a), null)))) {
        return xaireNanEqualWl(rem);
      } else {
        return null;
      }
    } else if (((a instanceof Float32Array) && (b instanceof Float32Array))) {
      if (((al_len(a) === al_len(b)) && al_truthy(xaireFvecNanEqP(a, b, 0n, al_len(a), true)))) {
        return xaireNanEqualWl(rem);
      } else {
        return null;
      }
    } else if (al_equal(a, b)) {
      return xaireNanEqualWl(rem);
    } else {
      return null;
    }
  }
}

/** Remove and return the first registry box whose canonical key matches CK up to NaN: (values box rest-of-registry). */
/** @param {XaaeAnyList} reg @param {XaaeAnyList} acc */
function xaireNanregTake(reg, ck, acc) {
  if ((reg === null)) {
    return [null, reverse(acc)];
  } else if (al_truthy(xaireNanEqualWl([cons(al_at(head(reg), 3n), ck)]))) {
    return [head(reg), append(reverse(acc), tail(reg))];
  } else {
    return xaireNanregTake(tail(reg), ck, cons(head(reg), acc));
  }
}

/**
 * (host-key . stored-value) entries of a host map in its (canonical, native-matching) key order, without the registry;
 * each NaN key takes one matching registry box (entries with equal-up-to-NaN keys are indistinguishable natively).
 */
/** @param {XaaeAnyList} ks @param {XaaeEnvMap} m @param {XaaeAnyList} reg @param {XaaePairList<unknown, unknown>} acc @returns {XaaePairList<unknown, unknown>} */
function xaireMapEntriesLoop(ks, m, reg, acc) {
  if ((ks === null)) {
    return reverse(acc);
  } else if (al_truthy(xaireNanregKeyP(head(ks)))) {
    return xaireMapEntriesLoop(tail(ks), m, reg, acc);
  } else if (al_equal(head(ks), head(ks))) {
    return xaireMapEntriesLoop(tail(ks), m, reg, cons(cons(head(ks), m.get(head(ks))), acc));
  } else {
    const [box, reg1] = xaireNanregTake(reg, head(ks), null);
    return xaireMapEntriesLoop(tail(ks), m, reg1, cons(cons(head(ks), box), acc));
  }
}

/** All program entries of a host map as (host-key . stored-value), in key order. */
/** @param {XaaeEnvMap} m @returns {XaaePairList<unknown, unknown>} */
function xaireMapEntries(m) {
  return xaireMapEntriesLoop(mapKeys(m), m, xaireMapNanreg(m), null);
}

/** Original key objects of a host map in its (canonical, native-matching) key order. */
/** @param {XaaeEnvMap} m @returns {XaaeAnyList} */
function xaireMapOrigKeys(m) {
  return xaireEntriesOrigKeys(xaireMapEntries(m), null);
}

/** Original key objects of host-map entries. */
/** @param {XaaePairList<unknown, unknown>} es @param {XaaeAnyList} acc @returns {XaaeAnyList} */
function xaireEntriesOrigKeys(es, acc) {
  if ((es === null)) {
    return reverse(acc);
  } else {
    return xaireEntriesOrigKeys(tail(es), cons(xaireMkvKey(head(head(es)), tail(head(es))), acc));
  }
}

/** True when any stored value of the map is a canonical-key entry box. */
/** @param {XaaeAnyList} ks @param {XaaeEnvMap} m @returns {boolean} */
function xaireMapHasMkvP(ks, m) {
  if ((ks === null)) {
    return null;
  } else if (al_truthy(xaireMkvP(m.get(head(ks))))) {
    return true;
  } else {
    return xaireMapHasMkvP(tail(ks), m);
  }
}

/**
 * Rebuild a host map with canonical-key entry boxes replaced by their values and no registry (for printing, equality
 * and reification, where the canonical key prints and compares exactly like the original object).
 */
/** @param {XaaeEnvMap} m @returns {XaaeEnvMap} */
function xaireMapPlain(m) {
  if (((!m.has(xaireNanregKey())) && (!(al_truthy(xaireMapHasMkvP(mapKeys(m), m)))))) {
    return m;
  } else {
    return xairePlainFromEntries(xaireMapEntries(m), new Map());
  }
}

/** Host map of (host-key -> program-value) from entries (a NaN key is re-added as its own entry, as natively). */
/** @param {XaaePairList<unknown, unknown>} es @param {XaaeEnvMap} acc @returns {XaaeEnvMap} */
function xairePlainFromEntries(es, acc) {
  if ((es === null)) {
    return acc;
  } else {
    return xairePlainFromEntries(tail(es), mapPut(acc, head(head(es)), xaireMkvVal(tail(head(es)))));
  }
}

/** (canonical-key . program-value) pairs of a host map in key order, unboxing canonical-key entries. */
/** @param {XaaeEnvMap} m @returns {XaaePairList<unknown, unknown>} */
function xaireMapPlainPairs(m) {
  return xaireEntriesPlainPairs(xaireMapEntries(m), null);
}

/** (host-key . program-value) pairs of host-map entries. */
/** @param {XaaePairList<unknown, unknown>} es @param {XaaePairList<unknown, unknown>} acc @returns {XaaePairList<unknown, unknown>} */
function xaireEntriesPlainPairs(es, acc) {
  if ((es === null)) {
    return reverse(acc);
  } else {
    return xaireEntriesPlainPairs(tail(es), cons(cons(head(head(es)), xaireMkvVal(tail(head(es)))), acc));
  }
}

/** Reifies a list of return values from virtual memory before finalizing interpreter output. */
/** @param {XaaeAnyList} vals @param {XaaeMemMap} mem @param {XaaeGenSet} dgen @param {XaaeAnyList} acc @returns {XaaeAnyList} */
function xaireReifyMemList(vals, mem, dgen, acc) {
  if ((vals === null)) {
    return reverse(acc);
  } else {
    return xaireReifyMemList(tail(vals), mem, dgen, cons(xaireReifyMemVal(head(vals), mem), acc));
  }
}

/** Compares raw f64 or i64 payload words of two raw-struct heap objects word-by-word. */
/** @param {unknown} a1 @param {unknown} a2 @param {bigint} off @param {bigint} totb @param {boolean} isF64 @param {XaaeMemMap} mem @returns {boolean} */
function xaireHrefRawPayloadEq(a1, a2, off, totb, isF64, mem) {
  if ((off >= totb)) {
    return true;
  } else if (al_truthy(isF64)) {
    const f1 = xaireUnwrapF64(xaireMemLoad(mem, (a1 + off), "f64"));
    const f2 = xaireUnwrapF64(xaireMemLoad(mem, (a2 + off), "f64"));
    if ((f64p(f1) && f64p(f2) && (f1 === f2))) {
      return xaireHrefRawPayloadEq(a1, a2, (off + 8n), totb, isF64, mem);
    } else {
      return null;
    }
  } else {
    const i1 = xaireUnwrapInt(xaireMemLoad(mem, (a1 + off), "i64"));
    const i2 = xaireUnwrapInt(xaireMemLoad(mem, (a2 + off), "i64"));
    if ((numberp(i1) && numberp(i2) && (i1 === i2))) {
      return xaireHrefRawPayloadEq(a1, a2, (off + 8n), totb, isF64, mem);
    } else {
      return null;
    }
  }
}

/** Pushes element pairs of two heap-allocated vec hrefs onto the structural-equality worklist. */
/** @param {unknown} a1 @param {unknown} a2 @param {bigint} i @param {bigint} n @param {XaaePairList<unknown, unknown>} wl @param {XaaeMemMap} mem @returns {XaaePairList<unknown, unknown>} */
function xaireHrefVecPushWl(a1, a2, i, n, wl, mem) {
  if ((i >= n)) {
    return wl;
  } else {
    const e1 = xaireMemLoad(mem, (a1 + 16n + (i * 8n)), "val");
    const e2 = xaireMemLoad(mem, (a2 + 16n + (i * 8n)), "val");
    return xaireHrefVecPushWl(a1, a2, (i + 1n), n, cons(cons(e1, e2), wl), mem);
  }
}

/** Compares raw-f64/raw-i64 heap struct payload fields against a host vector's boxed elements. */
/** @param {unknown} a1 @param {XaaeAnyVec} v2 @param {bigint} i @param {bigint} k @param {boolean} isF64 @param {XaaeGenSet} deadGens @param {XaaeMemMap} mem */
function xaireHrefRawVsVecEq(a1, v2, i, k, isF64, deadGens, mem) {
  if ((i > k)) {
    return [true, true];
  } else {
    const [ok2, el2] = xaireDerefMem(al_vec_ref(v2, i), deadGens, mem);
    if ((ok2 === null)) {
      return [null, el2];
    } else if (al_truthy(isF64)) {
      const f1 = xaireUnwrapF64(xaireMemLoad(mem, (a1 + 8n + (i * 8n)), "f64"));
      const f2 = xaireUnwrapF64(el2);
      if ((f64p(f1) && f64p(f2) && (f1 === f2))) {
        return xaireHrefRawVsVecEq(a1, v2, (i + 1n), k, isF64, deadGens, mem);
      } else {
        return [true, null];
      }
    } else {
      const i1 = xaireUnwrapInt(xaireMemLoad(mem, (a1 + 8n + (i * 8n)), "i64"));
      const i2 = xaireUnwrapStrictInt(el2);
      if ((numberp(i1) && numberp(i2) && (i1 === i2))) {
        return xaireHrefRawVsVecEq(a1, v2, (i + 1n), k, isF64, deadGens, mem);
      } else {
        return [true, null];
      }
    }
  }
}

/** Tail-recursive structural equality across host values and heap hrefs, checking dead arenas and comparing closures by eq. */
/** @param {XaaePairList<unknown, unknown>} wl @param {XaaeGenSet} deadGens @param {XaaeMemMap} mem */
function xaireDeepEqualWl(wl, deadGens, mem) {
  if ((wl === null)) {
    return [true, true];
  } else {
    const pr = head(wl);
    const rem = tail(wl);
    const [ok1, dx] = xaireDerefMem(head(pr), deadGens, mem);
    if ((ok1 === null)) {
      return [null, dx];
    } else {
      const [ok2, dy] = xaireDerefMem(tail(pr), deadGens, mem);
      if ((ok2 === null)) {
        return [null, dy];
      } else if ((al_truthy(xaireTagHeadP(dx, sym("xaire-clo"))) &&
        al_truthy(xaireTagHeadP(dy, sym("xaire-clo"))))) {
        if (al_eq(dx, dy)) {
          return xaireDeepEqualWl(rem, deadGens, mem);
        } else {
          return [true, null];
        }
      } else if ((al_truthy(xaireTagHeadP(dx, sym("xaire-clo"))) ||
        al_truthy(xaireTagHeadP(dy, sym("xaire-clo"))))) {
        return [true, null];
      } else if ((al_truthy(xaireTagHeadP(dx, sym("xaire-fut"))) &&
        al_truthy(xaireTagHeadP(dy, sym("xaire-fut"))))) {
        if (al_eq(dx, dy)) {
          return xaireDeepEqualWl(rem, deadGens, mem);
        } else {
          return [true, null];
        }
      } else if ((al_truthy(xaireTagHeadP(dx, sym("xaire-fut"))) ||
        al_truthy(xaireTagHeadP(dy, sym("xaire-fut"))))) {
        return [true, null];
      } else if ((al_truthy(xaireTagHeadP(dx, sym("xaire-href"))) &&
        al_truthy(xaireTagHeadP(dy, sym("xaire-href"))))) {
        if (((nth(1n, dx) === nth(1n, dy)) &&
          (nth(2n, dx) === nth(2n, dy)) &&
          (!((nth(2n, dx) === 5n) &&
            (!(mem === null)) &&
            al_equal(xaireHrefHdrKind(nth(1n, dx), mem), 120n))))) {
          return xaireDeepEqualWl(rem, deadGens, mem);
        } else if (((nth(2n, dx) === 5n) && (nth(2n, dy) === 5n) && (!(mem === null)))) {
          const a1 = nth(1n, dx);
          const a2 = nth(1n, dy);
          const hk1 = xaireHrefHdrKind(a1, mem);
          const hk2 = xaireHrefHdrKind(a2, mem);
          const tb1 = xaireHrefTotb(a1, mem);
          const tb2 = xaireHrefTotb(a2, mem);
          if ((numberp(hk1) &&
            numberp(hk2) &&
            (hk1 === hk2) &&
            ((hk1 === 120n) || (hk1 === 152n)) &&
            (tb1 === tb2) &&
            (tb1 >= 16n))) {
            if (al_truthy(xaireHrefRawPayloadEq(a1, a2, 16n, tb1, al_bool((hk1 === 120n)), mem))) {
              const t1 = xaireMemLoad(mem, (a1 + 8n), "val");
              const t2 = xaireMemLoad(mem, (a2 + 8n), "val");
              return xaireDeepEqualWl(cons(cons(t1, t2), rem), deadGens, mem);
            } else {
              return [true, null];
            }
          } else if ((numberp(hk1) && numberp(hk2) && (hk1 === 104n) && (hk2 === 104n))) {
            const n1 = xaireUnwrapInt(xaireMemLoad(mem, (a1 + 8n), "i64"));
            const n2 = xaireUnwrapInt(xaireMemLoad(mem, (a2 + 8n), "i64"));
            if ((numberp(n1) && numberp(n2) && (n1 === n2))) {
              return xaireDeepEqualWl(xaireHrefVecPushWl(a1, a2, 0n, n1, rem, mem), deadGens, mem);
            } else {
              return [true, null];
            }
          } else {
            return [true, null];
          }
        } else {
          return [true, null];
        }
      } else if ((((al_truthy(xaireTagHeadP(dx, sym("xaire-href"))) && (nth(2n, dx) === 5n) && vecp(dy)) ||
          (al_truthy(xaireTagHeadP(dy, sym("xaire-href"))) && (nth(2n, dy) === 5n) && vecp(dx))) &&
        (!(mem === null)))) {
        const hv = (al_truthy(xaireTagHeadP(dx, sym("xaire-href"))) ? dx : dy);
        const vv = (al_truthy(xaireTagHeadP(dx, sym("xaire-href"))) ? dy : dx);
        const a1 = nth(1n, hv);
        const hk = xaireHrefHdrKind(a1, mem);
        const tb = xaireHrefTotb(a1, mem);
        if ((numberp(hk) &&
          ((hk === 120n) || (hk === 152n)) &&
          (tb >= 16n) &&
          (al_len(vv) === al_div((tb - 8n), 8n)))) {
          const k = al_div((tb - 16n), 8n);
          const [okc, eqp] = xaireHrefRawVsVecEq(a1, vv, 1n, k, al_bool((hk === 120n)), deadGens, mem);
          if ((okc === null)) {
            return [null, eqp];
          } else if ((eqp === null)) {
            return [true, null];
          } else {
            const t1 = xaireMemLoad(mem, (a1 + 8n), "val");
            return xaireDeepEqualWl(cons(cons(t1, al_vec_ref(vv, 0n)), rem), deadGens, mem);
          }
        } else {
          return [true, null];
        }
      } else if ((al_truthy(xaireTagHeadP(dx, sym("xaire-struct"))) &&
        al_truthy(xaireTagHeadP(dy, sym("xaire-struct"))))) {
        const fx_2 = nth(2n, dx);
        const fy = nth(2n, dy);
        if ((al_equal(nth(1n, dx), nth(1n, dy)) && (xaireListLen(fx_2) === xaireListLen(fy)))) {
          return xaireDeepEqualWl(xairePushZipWl(fx_2, fy, rem), deadGens, mem);
        } else {
          return [true, null];
        }
      } else if ((pairp(dx) &&
        (!al_truthy(xaireRawP(dx))) &&
        (!al_truthy(xaireSpecialValP(dx))) &&
        pairp(dy) &&
        (!al_truthy(xaireRawP(dy))) &&
        (!al_truthy(xaireSpecialValP(dy))))) {
        return xaireDeepEqualWl(cons(cons(head(dx), head(dy)), cons(cons(tail(dx), tail(dy)), rem)), deadGens, mem);
      } else if ((vecp(dx) && vecp(dy))) {
        if ((al_len(dx) === al_len(dy))) {
          return xaireDeepEqualWl(xairePushZipWl(xaireVecToList(dx), xaireVecToList(dy), rem), deadGens, mem);
        } else {
          return [true, null];
        }
      } else if ((mapp(dx) && mapp(dy))) {
        if ((!(xaireMapCount(dx) === xaireMapCount(dy)))) {
          return [true, null];
        } else {
          const [okm, nwl] = xairePushMapCmpWl(mapKeys(xaireMapPlain(dx)), xaireMapPlain(dx), xaireMapPlain(dy), rem);
          if ((okm === null)) {
            return [true, null];
          } else {
            return xaireDeepEqualWl(nwl, deadGens, mem);
          }
        }
      } else if (al_equal(dx, dy)) {
        return xaireDeepEqualWl(rem, deadGens, mem);
      } else {
        return [true, null];
      }
    }
  }
}

/** Computes proper-list length while dereferencing each cons link against dead-arena generations. */
/** @param {unknown} xs @param {XaaeGenSet} deadGens @param {bigint} n */
function xaireListLenDeref(xs, deadGens, n) {
  const [ok, dv] = xaireDeref(xs, deadGens);
  if ((ok === null)) {
    return [null, dv];
  } else if ((dv === null)) {
    return [true, n];
  } else if ((pairp(dv) && (!al_truthy(xaireRawP(dv))) && (!al_truthy(xaireSpecialValP(dv))))) {
    return xaireListLenDeref(tail(dv), deadGens, al_wrap((n + 1n)));
  } else {
    return [true, null];
  }
}

/** Computes runtime list length across both host cons lists and tag-1 heap pair hrefs for rt_b_length. */
/** @param {unknown} xs @param {XaaeGenSet} deadGens @param {XaaeMemMap} mem @param {bigint} n */
function xaireRtListLength(xs, deadGens, mem, n) {
  const [ok, dv] = xaireDeref(xs, deadGens);
  if ((ok === null)) {
    return [null, dv];
  } else if ((al_truthy(xaireTagHeadP(dv, sym("xaire-href"))) && (nth(2n, dv) === 1n))) {
    return xaireRtListLength(xaireMemLoad(mem, (nth(1n, dv) + 16n), "val"), deadGens, mem, al_wrap((n + 1n)));
  } else if ((pairp(dv) && (!al_truthy(xaireRawP(dv))) && (!al_truthy(xaireSpecialValP(dv))))) {
    return xaireRtListLength(tail(dv), deadGens, mem, al_wrap((n + 1n)));
  } else {
    return [true, [n]];
  }
}

/** Reverses a list (host pairs or tag-1 hrefs) onto a tail while checking arena liveness; traps on improper lists. */
/** @param {unknown} xs @param {XaaeAnyList} tail_2 @param {XaaeGenSet} deadGens @param {XaaeMemMap} mem */
function xaireRevAppendDeref(xs, tail_2, deadGens, mem) {
  const [ok, dv] = xaireDerefMem(xs, deadGens, mem);
  if ((ok === null)) {
    return [null, dv];
  } else if ((dv === null)) {
    return [true, tail_2];
  } else if ((pairp(dv) && (!al_truthy(xaireRawP(dv))) && (!al_truthy(xaireSpecialValP(dv))))) {
    return xaireRevAppendDeref(tail(dv), cons(head(dv), tail_2), deadGens, mem);
  } else {
    return [null, [sym("trap"), "type", "h.rev.reuse expects proper list"]];
  }
}

/** Marks every 8-byte aligned word of a heap allocation with its owning arena generation for UAF checks. */
/** @param {XaaeIntMap} agen @param {unknown} base @param {bigint} off @param {bigint} limit @param {bigint} gen @returns {XaaeIntMap} */
function xaireRecordAllocGen(agen, base, off, limit, gen) {
  if ((off >= limit)) {
    return agen;
  } else {
    return xaireRecordAllocGen(mapPut(agen, (base + off), gen), base, (off + 8n), limit, gen);
  }
}

/**
 * Tail-recursive explicit-stack evacuator for h.arena.exit and h.catch-ret.
 * evst = (list mem hp agen asize)
 */
/** @param {unknown} srcAddr @param {unknown} dstBase @param {bigint} off @param {bigint} limit @param {bigint} tag @param {XaaeAnyList} stk @param {XaaeGenSet} deadGens @param {bigint} outerGen @param {XaaeAnyList} evst */
function xaireEvacHrefStep(srcAddr, dstBase, off, limit, tag, stk, deadGens, outerGen, evst) {
  if ((off >= limit)) {
    return xaireEvacFinish(xaireMkHref(dstBase, tag), stk, deadGens, outerGen, evst);
  } else {
    const mem = nth(0n, evst);
    const sw = mem.get((srcAddr + off));
    if (al_truthy(xaireTagHeadP(sw, sym("wval")))) {
      return xaireEvacPush(nth(1n, sw), cons([sym("ev-href-slot"), srcAddr, dstBase, off, limit, tag], stk), deadGens, outerGen, evst);
    } else if ((sw === null)) {
      return xaireEvacHrefStep(srcAddr, dstBase, (off + 8n), limit, tag, stk, deadGens, outerGen, evst);
    } else {
      const nm = mapPut(mem, (dstBase + off), sw);
      return xaireEvacHrefStep(srcAddr, dstBase, (off + 8n), limit, tag, stk, deadGens, outerGen, [nm, nth(1n, evst), nth(2n, evst), nth(3n, evst)]);
    }
  }
}

/** Unwinds explicit evacuation continuation frames, rebuilding copied values in the surviving outer generation. */
/** @param {unknown} val @param {XaaeAnyList} stk @param {XaaeGenSet} deadGens @param {bigint} outerGen @param {XaaeAnyList} evst */
function xaireEvacFinish(val, stk, deadGens, outerGen, evst) {
  if ((stk === null)) {
    return [true, cons(val, evst)];
  } else {
    const fr = head(stk);
    const rem = tail(stk);
    const tag = nth(0n, fr);
    if (al_eq(tag, sym("ev-aobj"))) {
      const og = nth(1n, fr);
      return xaireEvacFinish(((og === 0n) ? val : xaireMkAobj(og, val)), rem, deadGens, outerGen, evst);
    } else if (al_eq(tag, sym("ev-href-slot"))) {
      const srcAddr = nth(1n, fr);
      const dstBase = nth(2n, fr);
      const off = nth(3n, fr);
      const limit = nth(4n, fr);
      const htag = nth(5n, fr);
      const nm = mapPut(nth(0n, evst), (dstBase + off), [sym("wval"), val]);
      const nev = [nm, nth(1n, evst), nth(2n, evst), nth(3n, evst)];
      return xaireEvacHrefStep(srcAddr, dstBase, (off + 8n), limit, htag, rem, deadGens, outerGen, nev);
    } else if (al_eq(tag, sym("ev-cons-l"))) {
      return xaireEvacPush(nth(2n, fr), cons([sym("ev-cons-r"), nth(1n, fr), val], rem), deadGens, outerGen, evst);
    } else if (al_eq(tag, sym("ev-cons-r"))) {
      const p = cons(nth(2n, fr), val);
      return xaireEvacFinish(p, rem, deadGens, outerGen, evst);
    } else if (al_eq(tag, sym("ev-vec"))) {
      const done = cons(val, nth(2n, fr));
      const todo = nth(3n, fr);
      if ((todo === null)) {
        return xaireEvacFinish(xaireListToVec(reverse(done)), rem, deadGens, outerGen, evst);
      } else {
        return xaireEvacPush(head(todo), cons([sym("ev-vec"), nth(1n, fr), done, tail(todo)], rem), deadGens, outerGen, evst);
      }
    } else if (al_eq(tag, sym("ev-struct"))) {
      const done = cons(val, nth(3n, fr));
      const todo = nth(4n, fr);
      if ((todo === null)) {
        return xaireEvacFinish(xaireMkStruct(nth(2n, fr), reverse(done)), rem, deadGens, outerGen, evst);
      } else {
        return xaireEvacPush(head(todo), cons([sym("ev-struct"), nth(1n, fr), nth(2n, fr), done, tail(todo)], rem), deadGens, outerGen, evst);
      }
    } else if (al_eq(tag, sym("ev-clo"))) {
      const done = cons(val, nth(3n, fr));
      const todo = nth(4n, fr);
      if ((todo === null)) {
        return xaireEvacFinish(xaireMkClo(nth(2n, fr), reverse(done)), rem, deadGens, outerGen, evst);
      } else {
        return xaireEvacPush(head(todo), cons([sym("ev-clo"), nth(1n, fr), nth(2n, fr), done, tail(todo)], rem), deadGens, outerGen, evst);
      }
    } else if (al_eq(tag, sym("ev-fut"))) {
      return xaireEvacFinish(xaireMkFut(val), rem, deadGens, outerGen, evst);
    } else if (al_eq(tag, sym("ev-map-k"))) {
      const curPair = nth(1n, fr);
      return xaireEvacPush(tail(curPair), cons([sym("ev-map-v"), val, nth(2n, fr), nth(3n, fr)], rem), deadGens, outerGen, evst);
    } else if (al_eq(tag, sym("ev-map-v"))) {
      const done = cons(cons(nth(1n, fr), val), nth(3n, fr));
      const todo = nth(2n, fr);
      if ((todo === null)) {
        return xaireEvacFinish(mapFromPairs(reverse(done)), rem, deadGens, outerGen, evst);
      } else {
        return xaireEvacPush(head(head(todo)), cons([sym("ev-map-k"), head(todo), tail(todo), done], rem), deadGens, outerGen, evst);
      }
    } else {
      return xaireEvacFinish(val, rem, deadGens, outerGen, evst);
    }
  }
}

/** Extracts a map's entries into an explicit (key . val) list for tail-recursive evacuation and formatting. */
/** @template Kt, Vt @param {readonly Kt[]} ks @param {ReadonlyMap<Kt, Vt>} m @param {XaaePairList<Kt, Vt>} acc @returns {XaaePairList<Kt, Vt>} */
function xaireEvacMapPairs(ks, m, acc) {
  if ((ks === null)) {
    return reverse(acc);
  } else {
    const k = head(ks);
    return xaireEvacMapPairs(tail(ks), m, cons(cons(k, m.get(k)), acc));
  }
}

/** Inspects a value during arena evacuation, deep-copying younger-generation aobj/href allocations into outer-gen. */
/** @param {unknown} v @param {XaaeAnyList} stk @param {XaaeGenSet} deadGens @param {bigint} outerGen @param {XaaeAnyList} evst */
function xaireEvacPush(v, stk, deadGens, outerGen, evst) {
  if (al_truthy(xaireTagHeadP(v, sym("xaire-aobj")))) {
    const gen = nth(1n, v);
    const pl = nth(2n, v);
    if (deadGens.has(gen)) {
      return [null, [sym("trap"), "arena-use-after-free", ("evacuate dead arena generation " + al_str(gen))]];
    } else if ((gen > outerGen)) {
      return xaireEvacPush(pl, cons([sym("ev-aobj"), outerGen], stk), deadGens, outerGen, evst);
    } else {
      return xaireEvacFinish(v, stk, deadGens, outerGen, evst);
    }
  } else if (al_truthy(xaireRawP(v))) {
    return xaireEvacFinish(v, stk, deadGens, outerGen, evst);
  } else if (al_truthy(xaireTagHeadP(v, sym("xaire-href")))) {
    const addr = nth(1n, v);
    const htag = nth(2n, v);
    const agen = nth(2n, evst);
    const g = agen.get(addr);
    if ((numberp(g) && deadGens.has(g))) {
      return [null, [sym("trap"), "arena-use-after-free", ("evacuate dead arena href 0x" + xaireToHex(addr))]];
    } else if ((numberp(g) && (g > outerGen))) {
      const asize = nth(3n, evst);
      const asz = al_map_get_or(asize, addr, 8n);
      const hp = nth(1n, evst);
      const nhp = (hp + asz);
      const agen1 = ((outerGen > 0n) ? xaireRecordAllocGen(agen, hp, 0n, asz, outerGen) : agen);
      const __th_1 = asz;
      const __th_2 = mapPut(asize, hp, __th_1);
      const __th_3 = [nth(0n, evst), nhp, agen1, __th_2];
      return xaireEvacHrefStep(addr, hp, 0n, asz, htag, stk, deadGens, outerGen, __th_3);
    } else {
      return xaireEvacFinish(v, stk, deadGens, outerGen, evst);
    }
  } else if (al_truthy(xaireTagHeadP(v, sym("xaire-clo")))) {
    const caps = nth(2n, v);
    if ((caps === null)) {
      return xaireEvacFinish(v, stk, deadGens, outerGen, evst);
    } else {
      return xaireEvacPush(head(caps), cons([sym("ev-clo"), 0n, nth(1n, v), null, tail(caps)], stk), deadGens, outerGen, evst);
    }
  } else if (al_truthy(xaireTagHeadP(v, sym("xaire-fut")))) {
    return xaireEvacPush(nth(1n, v), cons([sym("ev-fut")], stk), deadGens, outerGen, evst);
  } else if (al_truthy(xaireTagHeadP(v, sym("xaire-struct")))) {
    const fs = nth(2n, v);
    if ((fs === null)) {
      return xaireEvacFinish(v, stk, deadGens, outerGen, evst);
    } else {
      return xaireEvacPush(head(fs), cons([sym("ev-struct"), 0n, nth(1n, v), null, tail(fs)], stk), deadGens, outerGen, evst);
    }
  } else if (pairp(v)) {
    return xaireEvacPush(head(v), cons([sym("ev-cons-l"), 0n, tail(v)], stk), deadGens, outerGen, evst);
  } else if (vecp(v)) {
    const xs = xaireVecToList(v);
    if ((xs === null)) {
      return xaireEvacFinish(v, stk, deadGens, outerGen, evst);
    } else {
      return xaireEvacPush(head(xs), cons([sym("ev-vec"), 0n, null, tail(xs)], stk), deadGens, outerGen, evst);
    }
  } else if (mapp(v)) {
    const ks = mapKeys(v);
    if ((ks === null)) {
      return xaireEvacFinish(v, stk, deadGens, outerGen, evst);
    } else {
      const kvs = xaireEvacMapPairs(ks, v, null);
      return xaireEvacPush(head(head(kvs)), cons([sym("ev-map-k"), head(kvs), tail(kvs), null], stk), deadGens, outerGen, evst);
    }
  } else {
    return xaireEvacFinish(v, stk, deadGens, outerGen, evst);
  }
}

/** Evacuates a list of escaping values (from h.arena.exit or h.catch-ret) out of dying arena generations. */
/** @param {XaaeAnyList} vals @param {XaaeGenSet} deadGens @param {bigint} outerGen @param {XaaeAnyList} evst @param {XaaeAnyList} acc */
function xaireEvacuateList(vals, deadGens, outerGen, evst, acc) {
  if ((vals === null)) {
    return [true, cons(reverse(acc), evst)];
  } else {
    const [ok, res] = xaireEvacPush(head(vals), null, deadGens, outerGen, evst);
    if ((ok === null)) {
      return [null, res];
    } else {
      return xaireEvacuateList(tail(vals), deadGens, outerGen, tail(res), cons(head(res), acc));
    }
  }
}

/**
 * Canonical formatter (tail-recursive explicit stack)
 * Formats a host f64 using canonical lowercase nan, inf, and -inf spellings for non-finite values.
 */
/** @param {number} x @returns {string} */
function xaireFmtF64(x) {
  if (al_truthy(xaireF64NanP(x))) {
    return "nan";
  } else if ((x === xaireF64Inf())) {
    return "inf";
  } else if ((x === xaireF64Ninf())) {
    return "-inf";
  } else {
    return f64ToStr(x);
  }
}

/** Joins a list of strings with a separator string using tail-recursive accumulation. */
/** @param {XaaeStrList} xs @param {string} sep @param {XaaeStrList} acc @returns {string} */
function xaireFmtListJoin(xs, sep, acc) {
  if ((xs === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const nxt = tail(xs);
    if ((nxt === null)) {
      return bytesConcat(reverse(cons(head(xs), acc)));
    } else {
      return xaireFmtListJoin(nxt, sep, cons(sep, cons(head(xs), acc)));
    }
  }
}

/** Schedules reversed map key:value entries onto the explicit formatter stack. */
/** @param {XaaePairList<unknown, unknown>} rkvs @param {XaaeFmtStk} stk @returns {XaaeFmtStk} */
function xairePushMapFmtRev(rkvs, stk) {
  if ((rkvs === null)) {
    return stk;
  } else {
    const kv = head(rkvs);
    const nxt = tail(rkvs);
    const s1 = cons(cons(1n, head(kv)), cons(cons(0n, ":"), cons(cons(1n, tail(kv)), stk)));
    if ((nxt === null)) {
      return s1;
    } else {
      return xairePushMapFmtRev(nxt, cons(cons(0n, " "), s1));
    }
  }
}

/** Decodes raw f64/f32 bit lanes of a SIMD vector into printable floats before formatting. */
/** @param {string} ety @param {XaaeAnyList} elems @param {XaaeAnyList} acc @returns {XaaeAnyList} */
function xaireFmtVecElems(ety, elems, acc) {
  if ((elems === null)) {
    return reverse(acc);
  } else {
    const el = head(elems);
    return xaireFmtVecElems(ety, tail(elems), cons(
      (al_equal(ety, "f64") ? xaireBitsToF64(el) : (al_equal(ety, "f32") ? xaireBits32ToF64(el) : el)),
      acc
    ));
  }
}

/** Tail-recursive explicit-stack value printer handling raw AIR values, hrefs, closures, structs, lists, vecs, and maps. */
/** @param {XaaeFmtStk} stk @param {XaaeStrList} out @returns {string} */
function xaireFmtLoop(stk, out) {
  if ((stk === null)) {
    return bytesConcat(reverse(out));
  } else {
    const top = head(stk);
    const rem = tail(stk);
    const tag = head(top);
    const item = tail(top);
    if ((tag === 0n)) {
      return xaireFmtLoop(rem, cons(item, out));
    } else if (al_truthy(xaireTagHeadP(item, sym("xaire-aobj")))) {
      return xaireFmtLoop(cons(cons(1n, nth(2n, item)), rem), out);
    } else if (al_truthy(xaireTagHeadP(item, sym("xaire-i64")))) {
      return xaireFmtLoop(rem, cons(al_str(nth(1n, item)), out));
    } else if (al_truthy(xaireTagHeadP(item, sym("xaire-f64")))) {
      return xaireFmtLoop(rem, cons(xaireFmtF64(nth(1n, item)), out));
    } else if (al_truthy(xaireTagHeadP(item, sym("xaire-b1")))) {
      return xaireFmtLoop(rem, cons((al_truthy(nth(1n, item)) ? "t" : "nil"), out));
    } else if (al_truthy(xaireTagHeadP(item, sym("xaire-ptr")))) {
      return xaireFmtLoop(rem, cons(("#<ptr 0x" + (xaireToHex(nth(1n, item)) + ">")), out));
    } else if (al_truthy(xaireTagHeadP(item, sym("xaire-href")))) {
      return xaireFmtLoop(rem, cons(("#<href 0x" + (xaireToHex((nth(1n, item) + nth(2n, item))) + ">")), out));
    } else if (al_truthy(xaireTagHeadP(item, sym("xaire-clo")))) {
      return xaireFmtLoop(rem, cons(("#<closure " + (nth(1n, item) + ">")), out));
    } else if (al_truthy(xaireTagHeadP(item, sym("xaire-fut")))) {
      return xaireFmtLoop(rem, cons("#<future>", out));
    } else if (al_truthy(xaireTagHeadP(item, sym("xaire-hamt-fallback")))) {
      return xaireFmtLoop(rem, cons("#<hamt-fallback>", out));
    } else if (al_truthy(xaireTagHeadP(item, sym("xaire-struct")))) {
      const fs = nth(2n, item);
      return xaireFmtLoop(xairePushSepItems(fs, cons(cons(0n, ">"), rem)), cons(("#<struct " + (nth(1n, item) + " ")), out));
    } else if (al_truthy(xaireTagHeadP(item, sym("xaire-vec")))) {
      const es = xaireFmtVecElems(nth(1n, item), nth(2n, item), null);
      return xaireFmtLoop(xairePushSepItems(es, cons(cons(0n, ")"), rem)), cons("#(", out));
    } else if (pairp(item)) {
      const col = xaireCollectPair(item, null);
      if (((tail(col) === null) && al_truthy(xaireQuoteFormRevP(head(col))))) {
        return xaireFmtLoop(cons(cons(1n, head(head(col))), rem), cons("'", out));
      } else {
        return xaireFmtLoop(xairePushSepItems(reverse(head(col)), (
          (tail(col) === null)
            ? cons(cons(0n, ")"), rem)
            : cons(cons(0n, " . "), cons(cons(1n, tail(col)), cons(cons(0n, ")"), rem)))
        )), cons("(", out));
      }
    } else if (vecp(item)) {
      const es = xaireVecToList(item);
      return xaireFmtLoop(xairePushSepItems(es, cons(cons(0n, ")"), rem)), cons("#(", out));
    } else if (mapp(item)) {
      const ks = mapKeys(item);
      if ((ks === null)) {
        return xaireFmtLoop(rem, cons("#{}", out));
      } else {
        const kvs = xaireMapPlainPairs(item);
        return xaireFmtLoop(xairePushMapFmtRev(reverse(kvs), cons(cons(0n, "}"), rem)), cons("#{", out));
      }
    } else if (f64p(item)) {
      return xaireFmtLoop(rem, cons(xaireFmtF64(item), out));
    } else {
      return xaireFmtLoop(rem, cons(formatSexp(item), out));
    }
  }
}

/** True when reversed proper-list elements spell `(quote x)`, which the native printer abbreviates as `'x`. */
/** @param {XaaeAnyList} ritems @returns {boolean} */
function xaireQuoteFormRevP(ritems) {
  return (
    pairp(ritems) &&
    (
      pairp(tail(ritems)) &&
      (al_bool((tail(tail(ritems)) === null)) && al_eq(head(tail(ritems)), sym("quote")))
    )
  );
}

/** Walks a cons spine (unwrapping arena objects) to separate list elements from any non-nil dotted tail. */
/** @param {unknown} p @param {XaaeAnyList} acc @returns {[XaaeAnyList, unknown]} */
function xaireCollectPair(p, acc) {
  if (al_truthy(xaireTagHeadP(p, sym("xaire-aobj")))) {
    return xaireCollectPair(nth(2n, p), acc);
  } else if ((pairp(p) && (!al_truthy(xaireRawP(p))) && (!al_truthy(xaireSpecialValP(p))))) {
    return xaireCollectPair(tail(p), cons(head(p), acc));
  } else {
    return cons(acc, p);
  }
}

/** Pushes reversed items separated by space tokens onto the explicit formatter stack. */
/** @param {XaaeAnyList} ritems @param {XaaeFmtStk} stk @returns {XaaeFmtStk} */
function xairePushSepItemsRev(ritems, stk) {
  if ((ritems === null)) {
    return stk;
  } else {
    const it = head(ritems);
    const nxt = tail(ritems);
    const s1 = cons(cons(1n, it), stk);
    if ((nxt === null)) {
      return s1;
    } else {
      return xairePushSepItemsRev(nxt, cons(cons(0n, " "), s1));
    }
  }
}

/** Schedules a sequence of values onto the formatter stack in forward order with space separators. */
/** @param {XaaeAnyList} items @param {XaaeFmtStk} stk @returns {XaaeFmtStk} */
function xairePushSepItems(items, stk) {
  return xairePushSepItemsRev(reverse(items), stk);
}

/** Formats any interpreter runtime value into its canonical printable string representation. */
/** @param {unknown} v @returns {string} */
function xaireFormatVal(v) {
  return xaireFmtLoop([cons(1n, v)], null);
}

/** Kind info: (list kind-num tag) */
/** @param {string} name @returns {XaaeIntList} */
function xaireKindInfo(name) {
  if (al_equal(name, "pair")) {
    return [8n, 1n];
  } else if (al_equal(name, "string")) {
    return [16n, 2n];
  } else if (al_equal(name, "symbol")) {
    return [24n, 3n];
  } else if (al_equal(name, "closure")) {
    return [32n, 4n];
  } else if (al_equal(name, "cell")) {
    return [40n, 5n];
  } else if (al_equal(name, "bigint")) {
    return [48n, 6n];
  } else if (al_equal(name, "f64-vec")) {
    return [56n, 5n];
  } else if (al_equal(name, "pid")) {
    return [72n, 5n];
  } else if (al_equal(name, "f32-vec")) {
    return [88n, 5n];
  } else if (al_equal(name, "vec")) {
    return [104n, 5n];
  } else if (al_equal(name, "raw-f64-struct")) {
    return [120n, 5n];
  } else if (al_equal(name, "i64-vec")) {
    return [136n, 5n];
  } else if (al_equal(name, "raw-i64-struct")) {
    return [152n, 5n];
  } else if (al_equal(name, "map")) {
    return [168n, 5n];
  } else if (al_equal(name, "future")) {
    return [176n, 5n];
  } else if (al_equal(name, "i32-vec")) {
    return [184n, 5n];
  } else if (al_equal(name, "slice")) {
    return [200n, 5n];
  } else if (al_equal(name, "strbuf")) {
    return [208n, 5n];
  } else if (al_equal(name, "f64")) {
    return [216n, 5n];
  } else if (al_equal(name, "hnode")) {
    return [232n, 5n];
  } else if (al_equal(name, "u8-vec")) {
    return [248n, 5n];
  } else {
    return null;
  }
}

/** Maps a Thread Context (TC) slot name to its byte offset and GC-root boolean flag per the Alien runtime ABI. */
/** @param {string} name @returns {XaaeAnyList} */
function xaireTcSlotInfo(name) {
  if (al_equal(name, "base")) {
    return [0n, null];
  } else if (al_equal(name, "thread-kind")) {
    return [8n, null];
  } else if (al_equal(name, "nursery-start")) {
    return [16n, null];
  } else if (al_equal(name, "nursery-end")) {
    return [24n, null];
  } else if (al_equal(name, "nursery-size")) {
    return [32n, null];
  } else if (al_equal(name, "old-start")) {
    return [40n, null];
  } else if (al_equal(name, "old-end")) {
    return [48n, null];
  } else if (al_equal(name, "old-bump")) {
    return [56n, null];
  } else if (al_equal(name, "old-alt-start")) {
    return [64n, null];
  } else if (al_equal(name, "old-alt-end")) {
    return [72n, null];
  } else if (al_equal(name, "semi-size")) {
    return [80n, null];
  } else if (al_equal(name, "is-major")) {
    return [96n, null];
  } else if (al_equal(name, "weak-sym-head")) {
    return [104n, null];
  } else if (al_equal(name, "weak-sym-dirty")) {
    return [112n, null];
  } else if (al_equal(name, "remset-buf")) {
    return [120n, null];
  } else if (al_equal(name, "remset-count")) {
    return [128n, null];
  } else if (al_equal(name, "remset-cap")) {
    return [136n, null];
  } else if (al_equal(name, "gc-minor-cnt")) {
    return [144n, null];
  } else if (al_equal(name, "gc-major-cnt")) {
    return [152n, null];
  } else if (al_equal(name, "gc-bytes-alloc")) {
    return [160n, null];
  } else if (al_equal(name, "gc-bytes-live")) {
    return [168n, null];
  } else if (al_equal(name, "extra-argc")) {
    return [200n, null];
  } else if (al_equal(name, "catch-top")) {
    return [208n, null];
  } else if (al_equal(name, "mv-count")) {
    return [216n, null];
  } else if (al_equal(name, "mv-marker")) {
    return [224n, null];
  } else if (al_equal(name, "mv-roots")) {
    return [232n, true];
  } else if (al_equal(name, "non-main")) {
    return [272n, null];
  } else if (al_equal(name, "jit-roots")) {
    return [280n, true];
  } else if (al_equal(name, "sandbox")) {
    return [320n, null];
  } else if (al_equal(name, "jit-chain")) {
    return [400n, true];
  } else if (al_equal(name, "equal-depth")) {
    return [440n, null];
  } else if (al_equal(name, "fmt-depth")) {
    return [448n, null];
  } else if (al_equal(name, "caps-mask")) {
    return [496n, null];
  } else if (al_equal(name, "stack-limit")) {
    return [504n, null];
  } else if (al_equal(name, "extra-args")) {
    return [512n, true];
  } else if (al_equal(name, "catch-records")) {
    return [8704n, null];
  } else if (al_equal(name, "arena-stack")) {
    return [63424n, null];
  } else if (al_equal(name, "sb-stack-limit")) {
    return [65472n, null];
  } else if (al_equal(name, "root-stash")) {
    return [65480n, true];
  } else if (al_equal(name, "arena-base")) {
    return [65488n, null];
  } else if (al_equal(name, "arena-depth")) {
    return [65496n, null];
  } else if (al_equal(name, "errbuf")) {
    return [65536n, null];
  } else if (al_equal(name, "efw")) {
    return [66560n, null];
  } else if (al_equal(name, "ffi-saved-hp")) {
    return [70016n, null];
  } else if (al_equal(name, "ffi-saved-hl")) {
    return [70024n, null];
  } else if (al_equal(name, "ffi-host-gs")) {
    return [70032n, null];
  } else if (al_equal(name, "ffi-depth")) {
    return [70040n, null];
  } else if (al_equal(name, "ffi-last-err")) {
    return [70048n, null];
  } else if (al_equal(name, "ffi-saved-fp")) {
    return [70056n, null];
  } else if (al_equal(name, "ffi-cleanup-top")) {
    return [70064n, null];
  } else if (al_equal(name, "ffi-tramp-prev")) {
    return [70072n, null];
  } else {
    return null;
  }
}

/** Returns the qword array capacity of a named TC slot for bounds-checking indexed l.tc.load/l.tc.store. */
/** @param {string} name @returns {bigint} */
function xaireTcSlotQwords(name) {
  if (al_equal(name, "mv-roots")) {
    return 4n;
  } else if (al_equal(name, "extra-args")) {
    return 1024n;
  } else if (al_equal(name, "jit-roots")) {
    return 2n;
  } else if (al_equal(name, "sandbox")) {
    return 10n;
  } else if (al_equal(name, "catch-records")) {
    return 6836n;
  } else if (al_equal(name, "arena-stack")) {
    return 256n;
  } else if (al_equal(name, "errbuf")) {
    return 128n;
  } else if (al_equal(name, "efw")) {
    return 8n;
  } else if ((!(xaireTcSlotInfo(name) === null))) {
    return 1n;
  } else {
    return 0n;
  }
}

/** Computes the 3-bit Alien runtime tag (0..7, or -1 for raw values) of a dereferenced value for (tag N) fact checks. */
/** @param {unknown} v @param {XaaeGenSet} deadGens @param {XaaeMemMap} mem */
function xaireValTag(v, deadGens, mem) {
  const [ok, dv] = xaireDeref(v, deadGens);
  if ((ok === null)) {
    return [null, dv];
  } else {
    return [true, (al_truthy(xaireRawP(dv)) ? -1n : (al_truthy(xaireTagHeadP(dv, sym("xaire-href"))) ? nth(2n, dv) : (al_truthy(xaireFixnumP(dv)) ? 0n : (numberp(dv) ? 6n : ((dv === null) ? 7n : (stringp(dv) ? 2n : (symbolp(dv) ? 3n : (al_truthy(xaireTagHeadP(dv, sym("xaire-clo"))) ? 4n : (al_truthy(xaireTagHeadP(dv, sym("xaire-fut"))) ? 5n : (al_truthy(xaireTagHeadP(dv, sym("xaire-struct"))) ? 5n : (al_truthy(xaireTagHeadP(dv, sym("xaire-hamt-fallback"))) ? 5n : (pairp(dv) ? 1n : ((vecp(dv) ||
      mapp(dv) ||
      f64p(dv) ||
      (dv instanceof Float64Array) ||
      (dv instanceof Float32Array) ||
      Array.isArray(dv) ||
      (dv instanceof Int32Array) ||
      (dv instanceof Uint8Array) ||
      al_truthy(slicep(dv)) ||
      al_truthy(strbufp(dv)) ||
      al_truthy(pidp(dv)) ||
      al_truthy(futurep(dv))) ? 5n : -1n)))))))))))))];
  }
}

/** Reads the masked object-kind subtag (bits 3..7) from an AIR-L heap object's header word at its base address. */
/** @param {unknown} addr @param {XaaeMemMap} mem */
function xaireHrefHdrKind(addr, mem) {
  const w = mem.get(addr);
  if ((w === null)) {
    return null;
  } else if (al_truthy(xaireTagHeadP(w, sym("wraw")))) {
    return (al_mod(nth(1n, w), 256n) & 248n);
  } else if (numberp(w)) {
    return (al_mod(w, 256n) & 248n);
  } else {
    return null;
  }
}

/** Recognizes special guard categories (fix, nil, number, list) alongside heap-header kinds. */
/** @param {unknown} k @returns {boolean} */
function xaireGuardKindP(k) {
  return (
    stringp(k) &&
    (
      al_bool((!(xaireKindInfo(k) === null))) ||
      (al_equal(k, "fix") || (al_equal(k, "nil") || (al_equal(k, "number") || al_equal(k, "list"))))
    )
  );
}

/** Checks whether a dereferenced value or heap href matches an AIR kind name (fix, nil, number, list, pair, vec, etc.). */
/** @param {unknown} v @param {string} kname @param {XaaeGenSet} deadGens @param {XaaeMemMap} mem */
function xaireValIsKindP(v, kname, deadGens, mem) {
  const [ok, dv] = xaireDeref(v, deadGens);
  if ((ok === null)) {
    return [null, dv];
  } else if (al_equal(kname, "fix")) {
    return [true, xaireFixnumP(dv)];
  } else if (al_equal(kname, "nil")) {
    return [true, al_bool((dv === null))];
  } else if (al_equal(kname, "number")) {
    return [true, (al_truthy(xaireTagHeadP(dv, sym("xaire-href"))) ? (() => {
      const tg = nth(2n, dv);
      const hk = xaireHrefHdrKind(nth(1n, dv), mem);
      return (al_bool((tg === 6n)) || (al_bool((tg === 5n)) && (numberp(hk) && al_bool((hk === 216n)))));
    })() : (numberp(dv) || f64p(dv)))];
  } else if (al_equal(kname, "list")) {
    return [true, (al_truthy(xaireTagHeadP(dv, sym("xaire-href"))) ? al_bool((nth(2n, dv) === 1n)) : (
      al_bool((dv === null)) ||
      (
        pairp(dv) &&
        (al_bool((!al_truthy(xaireRawP(dv)))) && al_bool((!al_truthy(xaireSpecialValP(dv)))))
      )
    ))];
  } else if (al_truthy(xaireTagHeadP(dv, sym("xaire-href")))) {
    const ki = xaireKindInfo(kname);
    const addr = nth(1n, dv);
    const tg = nth(2n, dv);
    const hk = xaireHrefHdrKind(addr, mem);
    return [true, (
      al_equal(kname, "vec")
        ? (
          al_bool((tg === 5n)) &&
          (numberp(hk) && (al_bool((hk === 104n)) || (al_bool((hk === 120n)) || al_bool((hk === 152n)))))
        )
        : (
          al_bool((!(ki === null))) &&
          (al_bool((tg === nth(1n, ki))) && (numberp(hk) && al_bool((hk === nth(0n, ki)))))
        )
    )];
  } else {
    return [true, (al_truthy(xaireRawP(dv)) ? null : (al_equal(kname, "pair") ? (pairp(dv) && al_bool((!al_truthy(xaireSpecialValP(dv))))) : (al_equal(kname, "string") ? stringp(dv) : (al_equal(kname, "symbol") ? (al_bool((!(dv === null))) && symbolp(dv)) : (al_equal(kname, "closure") ? xaireTagHeadP(dv, sym("xaire-clo")) : (al_equal(kname, "bigint") ? (numberp(dv) && al_bool((!al_truthy(xaireFixnumP(dv))))) : (al_equal(kname, "f64-vec") ? al_bool((dv instanceof Float64Array)) : (al_equal(kname, "pid") ? pidp(dv) : (al_equal(kname, "f32-vec") ? al_bool((dv instanceof Float32Array)) : (al_equal(kname, "vec") ? (
      vecp(dv)
        ? true
        : (
          al_truthy(xaireTagHeadP(dv, sym("xaire-struct")))
            ? (
              al_equal(nth(1n, dv), "vec") ||
              (al_equal(nth(1n, dv), "raw-f64-struct") || al_equal(nth(1n, dv), "raw-i64-struct"))
            )
            : null
        )
    ) : (al_equal(kname, "raw-f64-struct") ? (
      al_truthy(xaireTagHeadP(dv, sym("xaire-struct")))
        ? al_equal(nth(1n, dv), "raw-f64-struct")
        : null
    ) : (al_equal(kname, "i64-vec") ? al_bool(Array.isArray(dv)) : (al_equal(kname, "raw-i64-struct") ? (
      al_truthy(xaireTagHeadP(dv, sym("xaire-struct")))
        ? al_equal(nth(1n, dv), "raw-i64-struct")
        : null
    ) : (al_equal(kname, "map") ? mapp(dv) : (al_equal(kname, "future") ? al_or(futurep(dv), () => xaireTagHeadP(dv, sym("xaire-fut"))) : (al_equal(kname, "i32-vec") ? al_bool((dv instanceof Int32Array)) : (al_equal(kname, "slice") ? slicep(dv) : (al_equal(kname, "strbuf") ? strbufp(dv) : (al_equal(kname, "f64") ? f64p(dv) : (al_equal(kname, "u8-vec") ? al_bool((dv instanceof Uint8Array)) : (al_equal(kname, "cell") ? (al_truthy(xaireTagHeadP(dv, sym("xaire-struct"))) ? al_equal(nth(1n, dv), "cell") : null) : (al_equal(kname, "hnode") ? (al_truthy(xaireTagHeadP(dv, sym("xaire-struct"))) ? al_equal(nth(1n, dv), "hnode") : null) : null))))))))))))))))))))))];
  }
}

/** Computes logical length of a collection, string, struct, href, or list for dynamic (len-of ...) fact verification. */
/** @param {unknown} v @param {XaaeGenSet} deadGens @param {XaaeMemMap} mem */
function xaireValLen(v, deadGens, mem) {
  const [ok, dv] = xaireDeref(v, deadGens);
  if ((ok === null)) {
    return [null, dv];
  } else if (vecp(dv)) {
    return [true, al_len(dv)];
  } else if (stringp(dv)) {
    return [true, al_len(dv)];
  } else if (mapp(dv)) {
    return [true, xaireMapCount(dv)];
  } else if ((dv instanceof Float64Array)) {
    return [true, al_len(dv)];
  } else if ((dv instanceof Float32Array)) {
    return [true, al_len(dv)];
  } else if (Array.isArray(dv)) {
    return [true, al_len(dv)];
  } else if ((dv instanceof Int32Array)) {
    return [true, al_len(dv)];
  } else if ((dv instanceof Uint8Array)) {
    return [true, al_len(dv)];
  } else if (al_truthy(slicep(dv))) {
    return [true, al_len(dv)];
  } else if (al_truthy(xaireTagHeadP(dv, sym("xaire-struct")))) {
    return [true, xaireListLen(nth(2n, dv))];
  } else if ((al_truthy(xaireTagHeadP(dv, sym("xaire-href"))) && (!(mem === null)))) {
    const addr = nth(1n, dv);
    const htag = nth(2n, dv);
    if ((htag === 1n)) {
      const [okl, rlen] = xaireRtListLength(dv, deadGens, mem, 0n);
      if ((okl === null)) {
        return [null, rlen];
      } else {
        return [true, head(rlen)];
      }
    } else if ((htag === 5n)) {
      const hk = xaireHrefHdrKind(addr, mem);
      if ((al_equal(hk, 104n) ||
        al_equal(hk, 168n) ||
        al_equal(hk, 56n) ||
        al_equal(hk, 88n) ||
        al_equal(hk, 136n) ||
        al_equal(hk, 184n) ||
        al_equal(hk, 248n))) {
        return [true, xaireUnwrapInt(xaireMemLoad(mem, (addr + 8n), "i64"))];
      } else if ((al_equal(hk, 120n) || al_equal(hk, 152n))) {
        return [true, al_div((xaireHrefTotb(addr, mem) - 8n), 8n)];
      } else if (al_equal(hk, 200n)) {
        return [true, xaireUnwrapInt(xaireMemLoad(mem, (addr + 24n), "i64"))];
      } else {
        return [true, null];
      }
    } else {
      return [true, null];
    }
  } else if ((pairp(dv) && (!al_truthy(xaireRawP(dv))) && (!al_truthy(xaireSpecialValP(dv))))) {
    return xaireListLenDeref(dv, deadGens, 0n);
  } else if ((dv === null)) {
    return [true, 0n];
  } else {
    return [true, null];
  }
}

/** Dynamically verifies a single AIR §4.2 fact (fix, nonzero, kind, tag, range, len-of) under --check-facts. */
/** @param {unknown} v @param {unknown} fact @param {XaaeEnvMap} env @param {XaaeGenSet} deadGens @param {XaaeMemMap} mem @param {string} ctx */
function xaireCheckFact(v, fact, env, deadGens, mem, ctx) {
  const [ok0, dv] = xaireDeref(v, deadGens);
  if ((ok0 === null)) {
    return [null, dv];
  } else if (stringp(fact)) {
    if (al_equal(fact, "fix")) {
      if (al_truthy(xaireFixnumP(dv))) {
        return [true, null];
      } else {
        return [null, [sym("fact-fail"), (ctx + ": expected fix, got " + xaireFormatVal(v))]];
      }
    } else if (al_equal(fact, "nonzero")) {
      const nv = xaireUnwrapStrictInt(dv);
      const fv = xaireUnwrapF64(dv);
      if (numberp(nv)) {
        if ((!(nv === 0n))) {
          return [true, null];
        } else {
          return [null, [sym("fact-fail"), (ctx + ": expected nonzero, got 0")]];
        }
      } else if (f64p(fv)) {
        if ((!(fv === f64(0n)))) {
          return [true, null];
        } else {
          return [null, [sym("fact-fail"), (ctx + ": expected nonzero f64, got 0.0")]];
        }
      } else {
        return [null, [sym("fact-fail"), (ctx + ": nonzero on non-numeric " + xaireFormatVal(v))]];
      }
    } else {
      return [true, null];
    }
  } else if (pairp(fact)) {
    const hd = head(fact);
    if (al_equal(hd, "kind")) {
      const k = nth(1n, fact);
      const [ok, res] = xaireValIsKindP(dv, k, deadGens, mem);
      if ((ok === null)) {
        return [null, res];
      } else if (al_truthy(res)) {
        return [true, null];
      } else {
        return [null, [sym("fact-fail"), (ctx + ": expected (kind " + (k + ("), got " + xaireFormatVal(v))))]];
      }
    } else if (al_equal(hd, "tag")) {
      const tg = nth(1n, fact);
      const [ok, actual] = xaireValTag(dv, deadGens, mem);
      if ((ok === null)) {
        return [null, actual];
      } else if ((actual === tg)) {
        return [true, null];
      } else {
        return [null, [sym("fact-fail"), (ctx + ": expected (tag " + (al_str(tg) + ("), got tag " + al_str(actual))))]];
      }
    } else if (al_equal(hd, "range")) {
      const lo = nth(1n, fact);
      const hi = nth(2n, fact);
      const nv = xaireUnwrapStrictInt(dv);
      if ((numberp(nv) && (nv >= lo) && (nv <= hi))) {
        return [true, null];
      } else {
        return [null, [
          sym("fact-fail"),
          (ctx + ": expected (range " + (al_str(lo) + (" " + (al_str(hi) + ("), got " + xaireFormatVal(v))))))
        ]];
      }
    } else if (al_equal(hd, "len-of")) {
      const tname = nth(1n, fact);
      const nv = xaireUnwrapStrictInt(dv);
      const th = al_bool(env.has(tname));
      if ((!al_truthy(th))) {
        return [null, [sym("fact-fail"), (ctx + ": len-of target not in scope: " + tname)]];
      } else {
        const [ok, tlen] = xaireValLen(env.get(tname), deadGens, mem);
        if ((ok === null)) {
          return [null, tlen];
        } else if ((numberp(nv) && numberp(tlen) && (nv === tlen))) {
          return [true, null];
        } else {
          return [null, [
            sym("fact-fail"),
            (ctx + ": expected (len-of " + (tname + (")=" + (al_str(tlen) + (", got " + xaireFormatVal(v))))))
          ]];
        }
      }
    } else {
      return [true, null];
    }
  } else {
    return [true, null];
  }
}

/** Checks a list of AIR facts against a value, halting on the first fact-fail or dead-arena trap. */
/** @param {unknown} v @param {XaaeAnyList} facts @param {XaaeEnvMap} env @param {XaaeGenSet} deadGens @param {XaaeMemMap} mem @param {string} ctx */
function xaireCheckFactsList(v, facts, env, deadGens, mem, ctx) {
  if ((facts === null)) {
    return [true, null];
  } else {
    const [ok, err] = xaireCheckFact(v, head(facts), env, deadGens, mem, ctx);
    if ((ok === null)) {
      return [null, err];
    } else {
      return xaireCheckFactsList(v, tail(facts), env, deadGens, mem, ctx);
    }
  }
}

/** Initial virtual heap bump pointer (0x10000000) above the raw data segment. */
/** @returns {bigint} */
function xaireHpInit() {
  return 268435456n;
}

/** Initializes the simulated Thread Context map with nursery bounds, caps-mask, and virtual stack pointer. */
/** @returns {XaaeMemMap} */
function xaireTcInit() {
  const tc = new Map();
  const tc_2 = mapPut(tc, 0n, 0n);
  const tc_3 = mapPut(tc_2, 16n, 268435456n);
  const tc_4 = mapPut(tc_3, 24n, 268500992n);
  const tc_5 = mapPut(tc_4, 32n, 65536n);
  const tc_6 = mapPut(tc_5, 200n, 0n);
  const tc_7 = mapPut(tc_6, 208n, 0n);
  const tc_8 = mapPut(tc_7, 216n, 0n);
  const tc_9 = mapPut(tc_8, 496n, 1023n);
  const tc_10 = mapPut(tc_9, 65496n, 0n);
  const tc_11 = mapPut(tc_10, -1n, 268500992n);
  const tc_12 = mapPut(tc_11, -2n, 536870912n);
  return tc_12;
}

/** Encodes a runtime value into its 64-bit tagged Alien machine word representation (nil=7, t=19, fixnum<<3, href|tag). */
function xaireValToWord64(v) {
  if (al_truthy(xaireTagHeadP(v, sym("xaire-href")))) {
    return xaireUwrap((nth(1n, v) + nth(2n, v)), 64n);
  } else if (al_truthy(xaireTagHeadP(v, sym("xaire-ptr")))) {
    return nth(1n, v);
  } else if (al_truthy(xaireTagHeadP(v, sym("xaire-i64")))) {
    return xaireUwrap(nth(1n, v), 64n);
  } else if (al_truthy(xaireTagHeadP(v, sym("xaire-f64")))) {
    return xaireF64ToBits(nth(1n, v));
  } else if (al_truthy(xaireTagHeadP(v, sym("xaire-b1")))) {
    if (al_truthy(nth(1n, v))) {
      return 1n;
    } else {
      return 0n;
    }
  } else if ((v === null)) {
    return 7n;
  } else if (al_eq(v, true)) {
    return 19n;
  } else if (al_truthy(xaireFixnumP(v))) {
    return xaireUwrap((v * 8n), 64n);
  } else if (f64p(v)) {
    return xaireF64ToBits(v);
  } else {
    return 0n;
  }
}

/** Decodes a 64-bit tagged Alien machine word back into nil, t, a signed fixnum, or a tagged heap href. */
function xaireWord64ToVal(u64) {
  const tg = al_mod(u64, 8n);
  if ((u64 === 7n)) {
    return null;
  } else if ((u64 === 19n)) {
    return true;
  } else if ((tg === 0n)) {
    return al_div(xaireI64Wrap(u64), 8n);
  } else {
    return xaireMkHref((u64 - tg), tg);
  }
}

/**
 * Decode as a signed word, then arithmetically shift past the three tag bits.
 * This also discards nonzero tag bits on inputs that were not already aligned.
 */
function xaireFixWordToVal(w) {
  const n = xaireI64Wrap(w);
  if (al_truthy(xaireFixnumP(n))) {
    return (n >> 3n);
  } else {
    return al_div(n, 8n);
  }
}

/** Extracts a 64-bit unsigned integer from a virtual-memory word cell (wraw, wval, or bare int). */
function xaireWordAsU64(w) {
  if ((w === null)) {
    return 0n;
  } else if (al_truthy(xaireTagHeadP(w, sym("wraw")))) {
    return nth(1n, w);
  } else if (al_truthy(xaireTagHeadP(w, sym("wval")))) {
    return xaireValToWord64(nth(1n, w));
  } else if (numberp(w)) {
    return xaireUwrap(w, 64n);
  } else {
    return 0n;
  }
}

/** Extracts a boxed runtime value from a virtual-memory word cell, preserving host objects stored as wval. */
function xaireWordAsVal(w) {
  if ((w === null)) {
    return null;
  } else if (al_truthy(xaireTagHeadP(w, sym("wval")))) {
    return nth(1n, w);
  } else if (al_truthy(xaireTagHeadP(w, sym("wraw")))) {
    return xaireWord64ToVal(nth(1n, w));
  } else if (numberp(w)) {
    return xaireWord64ToVal(xaireUwrap(w, 64n));
  } else {
    return w;
  }
}

/** Reads a single byte from an arbitrary byte address inside the 8-byte-aligned word memory map. */
/** @param {XaaeMemMap} mem @param {unknown} addr @returns {bigint} */
function xaireReadByte(mem, addr) {
  const off = al_mod(addr, 8n);
  const waddr = (addr - off);
  const u = xaireWordAsU64(mem.get(waddr));
  return al_mod(al_div(u, xairePow2((off * 8n))), 256n);
}

/** Updates a single byte inside an 8-byte word cell, converting the touched word into raw wraw bits. */
/** @param {XaaeMemMap} mem @param {unknown} addr @param {unknown} b @returns {XaaeMemMap} */
function xaireWriteByte(mem, addr, b) {
  const off = al_mod(addr, 8n);
  const waddr = (addr - off);
  const u = xaireWordAsU64(mem.get(waddr));
  const sh = xairePow2((off * 8n));
  const oldb = al_mod(al_div(u, sh), 256n);
  const nu = ((u - (oldb * sh)) + (al_mod(b, 256n) * sh));
  return mapPut(mem, waddr, [sym("wraw"), nu]);
}

/** Tail-recursively reads n little-endian bytes from virtual memory into an unsigned integer. */
/** @param {XaaeMemMap} mem @param {unknown} addr @param {bigint} i @param {bigint} n @param {unknown} acc */
function xaireReadBytesLeLoop(mem, addr, i, n, acc) {
  if ((i >= n)) {
    return acc;
  } else {
    const b = xaireReadByte(mem, (addr + i));
    return xaireReadBytesLeLoop(mem, addr, al_wrap((i + 1n)), n, (acc + (b * xairePow2((i * 8n)))));
  }
}

/** Tail-recursively writes the low n little-endian bytes of an unsigned integer into virtual memory. */
/** @param {XaaeMemMap} mem @param {unknown} addr @param {unknown} u @param {bigint} i @param {bigint} n @returns {XaaeMemMap} */
function xaireWriteBytesLeLoop(mem, addr, u, i, n) {
  if ((i >= n)) {
    return mem;
  } else {
    return xaireWriteBytesLeLoop(xaireWriteByte(mem, (addr + i), al_mod(u, 256n)), addr, al_div(u, 256n), al_wrap((i + 1n)), n);
  }
}

/** Loads a typed AIR value (val, ptr, f64, f32, b1, i64..i8) from virtual memory, preserving wval on aligned val loads. */
/** @param {XaaeMemMap} mem @param {unknown} addr @param {unknown} ty */
function xaireMemLoad(mem, addr, ty) {
  if ((al_equal(ty, "val") && (al_mod(addr, 8n) === 0n))) {
    return xaireWordAsVal(mem.get(addr));
  } else if (al_equal(ty, "val")) {
    return xaireWord64ToVal(xaireReadBytesLeLoop(mem, addr, 0n, 8n, 0n));
  } else if (al_equal(ty, "ptr")) {
    const u = (
      (al_mod(addr, 8n) === 0n)
        ? xaireWordAsU64(mem.get(addr))
        : xaireReadBytesLeLoop(mem, addr, 0n, 8n, 0n)
    );
    return xaireMkPtr(u);
  } else if (al_equal(ty, "f64")) {
    const u = (
      (al_mod(addr, 8n) === 0n)
        ? xaireWordAsU64(mem.get(addr))
        : xaireReadBytesLeLoop(mem, addr, 0n, 8n, 0n)
    );
    return xaireMkF64(xaireBitsToF64(u));
  } else if (al_equal(ty, "f32")) {
    const u = xaireReadBytesLeLoop(mem, addr, 0n, 4n, 0n);
    return xaireMkF64(xaireBits32ToF64(u));
  } else if (al_equal(ty, "b1")) {
    const b = xaireReadByte(mem, addr);
    return xaireMkB1(al_bool((!(b === 0n))));
  } else if (al_equal(ty, "i64")) {
    const u = (
      (al_mod(addr, 8n) === 0n)
        ? xaireWordAsU64(mem.get(addr))
        : xaireReadBytesLeLoop(mem, addr, 0n, 8n, 0n)
    );
    return xaireMkI64(u);
  } else if ((al_equal(ty, "i32") || al_equal(ty, "i16") || al_equal(ty, "i8"))) {
    const w = xaireTypeBits(ty);
    const nb = al_div(w, 8n);
    const u = xaireReadBytesLeLoop(mem, addr, 0n, nb, 0n);
    return xaireMkIntTyped(u, ty);
  } else {
    return xaireMkI64(xaireReadBytesLeLoop(mem, addr, 0n, 8n, 0n));
  }
}

/** Stores a typed AIR value into virtual memory, using wval for aligned val stores and little-endian bytes otherwise. */
/** @param {XaaeMemMap} mem @param {unknown} addr @param {unknown} ty @param {unknown} v @returns {XaaeMemMap} */
function xaireMemStore(mem, addr, ty, v) {
  if ((al_equal(ty, "val") && (al_mod(addr, 8n) === 0n))) {
    return mapPut(mem, addr, [sym("wval"), v]);
  } else if (al_equal(ty, "val")) {
    return xaireWriteBytesLeLoop(mem, addr, xaireValToWord64(v), 0n, 8n);
  } else if (al_equal(ty, "ptr")) {
    const u = xaireUwrap(xaireUnwrapInt(v), 64n);
    if ((al_mod(addr, 8n) === 0n)) {
      return mapPut(mem, addr, [sym("wraw"), u]);
    } else {
      return xaireWriteBytesLeLoop(mem, addr, u, 0n, 8n);
    }
  } else if (al_equal(ty, "f64")) {
    const u = xaireF64ToBits(xaireUnwrapF64(v));
    if ((al_mod(addr, 8n) === 0n)) {
      return mapPut(mem, addr, [sym("wraw"), u]);
    } else {
      return xaireWriteBytesLeLoop(mem, addr, u, 0n, 8n);
    }
  } else if (al_equal(ty, "f32")) {
    const u = xaireF64ToBits32(xaireUnwrapF64(v));
    return xaireWriteBytesLeLoop(mem, addr, u, 0n, 4n);
  } else if (al_equal(ty, "b1")) {
    return xaireWriteByte(mem, addr, (al_truthy(xaireB1TrueP(v)) ? 1n : 0n));
  } else if (al_equal(ty, "i64")) {
    const u = xaireUwrap(xaireUnwrapInt(v), 64n);
    if ((al_mod(addr, 8n) === 0n)) {
      return mapPut(mem, addr, [sym("wraw"), u]);
    } else {
      return xaireWriteBytesLeLoop(mem, addr, u, 0n, 8n);
    }
  } else if ((al_equal(ty, "i32") || al_equal(ty, "i16") || al_equal(ty, "i8"))) {
    const w = xaireTypeBits(ty);
    const nb = al_div(w, 8n);
    const u = xaireUwrap(xaireUnwrapInt(v), w);
    return xaireWriteBytesLeLoop(mem, addr, u, 0n, nb);
  } else {
    return xaireWriteBytesLeLoop(mem, addr, xaireUwrap(xaireUnwrapInt(v), 64n), 0n, 8n);
  }
}

/** Validates that the stored value matches the float or integer/pointer memory type before calling xaire-mem-store. */
/** @param {XaaeMemMap} mem @param {unknown} addr @param {unknown} ty @param {unknown} v @param {string} op */
function xaireMemStoreSafe(mem, addr, ty, v, op) {
  if ((al_equal(ty, "f64") || al_equal(ty, "f32"))) {
    const fv = xaireUnwrapF64(v);
    if (f64p(fv)) {
      return [true, xaireMemStore(mem, addr, ty, v)];
    } else {
      return [null, [sym("trap"), "type", (op + ": expected f64 for " + (ty + " store"))]];
    }
  } else if ((al_equal(ty, "ptr") ||
    al_equal(ty, "i64") ||
    al_equal(ty, "i32") ||
    al_equal(ty, "i16") ||
    al_equal(ty, "i8"))) {
    const iv = xaireUnwrapInt(v);
    if (numberp(iv)) {
      return [true, xaireMemStore(mem, addr, ty, v)];
    } else {
      return [null, [sym("trap"), "type", (op + ": expected int/ptr for " + (ty + " store"))]];
    }
  } else {
    return [true, xaireMemStore(mem, addr, ty, v)];
  }
}

/** Checks whether the 8-byte word containing an address belongs to a dead arena generation, trapping on UAF. */
/** @param {unknown} addr @param {XaaeGenSet} deadGens @param {XaaeIntMap} allocGens */
function xaireCheckAddrLive(addr, deadGens, allocGens) {
  const aligned = (addr - al_mod(addr, 8n));
  const agen = allocGens.get(aligned);
  if ((numberp(agen) && deadGens.has(agen))) {
    return [null, [sym("trap"), "arena-use-after-free", ("access to dead arena address 0x" + xaireToHex(addr))]];
  } else {
    return [true, addr];
  }
}

/** Extracts an effective base address from a ptr, tag-folded href (base + tag), or int and verifies arena liveness. */
/** @param {unknown} base @param {XaaeGenSet} deadGens @param {XaaeIntMap} allocGens */
function xaireBaseAddr(base, deadGens, allocGens) {
  const [ok, dv] = xaireDeref(base, deadGens);
  if ((ok === null)) {
    return [null, dv];
  } else {
    const addr = (al_truthy(xaireTagHeadP(dv, sym("xaire-ptr"))) ? nth(1n, dv) : (al_truthy(xaireTagHeadP(dv, sym("xaire-href"))) ? (nth(1n, dv) + nth(2n, dv)) : (numberp(dv) ? dv : null)));
    if ((addr === null)) {
      return [null, [sym("trap"), "type", ("expected ptr/val address, got " + xaireFormatVal(base))]];
    } else {
      return xaireCheckAddrLive(addr, deadGens, allocGens);
    }
  }
}

/** Forward word-granularity copy loop preserving wval boxed entries when src, dst, and length are 8-byte aligned. */
/** @param {XaaeMemMap} mem @param {unknown} dst @param {unknown} src @param {unknown} i @param {unknown} n @returns {XaaeMemMap} */
function xaireMemcpyWordsLoop(mem, dst, src, i, n) {
  if ((i >= n)) {
    return mem;
  } else {
    const w = mem.get((src + i));
    const nm = ((w === null) ? mapDel(mem, (dst + i)) : mapPut(mem, (dst + i), w));
    return xaireMemcpyWordsLoop(nm, dst, src, (i + 8n), n);
  }
}

/** Zero-initializes 8-byte words across an allocated stack buffer for l.alloca. */
/** @param {XaaeMemMap} mem @param {unknown} base @param {bigint} off @param {bigint} limit @returns {XaaeMemMap} */
function xaireZeroMemLoop(mem, base, off, limit) {
  if ((off >= limit)) {
    return mem;
  } else {
    return xaireZeroMemLoop(mapPut(mem, (base + off), [sym("wraw"), 0n]), base, (off + 8n), limit);
  }
}

/** Backward word-granularity copy loop preserving wval entries for overlapping aligned regions. */
/** @param {XaaeMemMap} mem @param {unknown} dst @param {unknown} src @param {unknown} i @returns {XaaeMemMap} */
function xaireMemcpyWordsRevLoop(mem, dst, src, i) {
  if ((i < 0n)) {
    return mem;
  } else {
    const w = mem.get((src + i));
    const nm = ((w === null) ? mapDel(mem, (dst + i)) : mapPut(mem, (dst + i), w));
    return xaireMemcpyWordsRevLoop(nm, dst, src, (i - 8n));
  }
}

/** Forward byte-by-byte memory copy loop for unaligned transfers. */
/** @param {XaaeMemMap} mem @param {unknown} dst @param {unknown} src @param {unknown} i @param {unknown} n @returns {XaaeMemMap} */
function xaireMemcpyLoop(mem, dst, src, i, n) {
  if ((i >= n)) {
    return mem;
  } else {
    const b = xaireReadByte(mem, (src + i));
    return xaireMemcpyLoop(xaireWriteByte(mem, (dst + i), b), dst, src, (i + 1n), n);
  }
}

/** Backward byte-by-byte memory copy loop handling overlapping unaligned transfers safely. */
/** @param {XaaeMemMap} mem @param {unknown} dst @param {unknown} src @param {unknown} i @returns {XaaeMemMap} */
function xaireMemcpyRevLoop(mem, dst, src, i) {
  if ((i < 0n)) {
    return mem;
  } else {
    const b = xaireReadByte(mem, (src + i));
    return xaireMemcpyRevLoop(xaireWriteByte(mem, (dst + i), b), dst, src, (i - 1n));
  }
}

/** Copies n bytes in virtual memory, preserving wval objects on aligned copies and handling overlap safely. */
/** @param {XaaeMemMap} mem @param {unknown} dst @param {unknown} src @param {unknown} n @returns {XaaeMemMap} */
function xaireMemcpy(mem, dst, src, n) {
  if ((n <= 0n)) {
    return mem;
  } else if (((al_mod(dst, 8n) === 0n) && (al_mod(src, 8n) === 0n) && (al_mod(n, 8n) === 0n))) {
    if (((dst > src) && (dst < (src + n)))) {
      return xaireMemcpyWordsRevLoop(mem, dst, src, (n - 8n));
    } else {
      return xaireMemcpyWordsLoop(mem, dst, src, 0n, n);
    }
  } else if (((dst > src) && (dst < (src + n)))) {
    return xaireMemcpyRevLoop(mem, dst, src, (n - 1n));
  } else {
    return xaireMemcpyLoop(mem, dst, src, 0n, n);
  }
}

/** Tail-recursive byte fill loop implementing AIR-L l.memset. */
/** @param {XaaeMemMap} mem @param {unknown} dst @param {unknown} bytev @param {unknown} i @param {unknown} n @returns {XaaeMemMap} */
function xaireMemsetLoop(mem, dst, bytev, i, n) {
  if ((i >= n)) {
    return mem;
  } else {
    return xaireMemsetLoop(xaireWriteByte(mem, (dst + i), bytev), dst, bytev, (i + 1n), n);
  }
}

/** Wraps a successful parser result as (t . value). */
/** @param {unknown} v @returns {XaaeParseRes} */
function xaireOk(v) {
  return cons(true, v);
}

/** Wraps a parser failure diagnostic as (nil . message). */
/** @param {string} msg @returns {XaaeParseRes} */
function xaireErr(msg) {
  return cons(null, msg);
}

/** Tests whether a parser result pair represents an error. */
/** @param {XaaeParseRes} r @returns {boolean} */
function xaireErrP(r) {
  return al_bool((head(r) === null));
}

/** Tail-recursively maps an effect-polymorphic fallible parser function over a list, short-circuiting on the first error. */
/** @template A @param {((a0: A) => XaaeParseRes)} parseFn @param {readonly A[]} xs @param {XaaeAnyList} acc @caps !e @returns {XaaeParseRes} */
function xaireParseMapLoop(parseFn, xs, acc) {
  if ((xs === null)) {
    return xaireOk(reverse(acc));
  } else {
    const r = parseFn(head(xs));
    if (al_truthy(xaireErrP(r))) {
      return r;
    } else {
      return xaireParseMapLoop(parseFn, tail(xs), cons(tail(r), acc));
    }
  }
}

/**
 * Parses S-expressions non-trappingly via `try-parse-lisp` (skipping an optional `#!` shebang),
 * returning `(t . forms)` on success or `(nil . msg)` on syntax error.
 */
/** @param {string} src @returns {XaaeParseRes} */
function xaireSafeParseLisp(src) {
  const r = tryParseLisp(src);
  if (al_eq(al_vec_ref(r, 0n), sym("ok"))) {
    return xaireOk(al_vec_ref(r, 1n));
  } else {
    return xaireErr(al_vec_ref(r, 1n));
  }
}

/** Recognizes valid AIR scalar type names (val, i64/i32/i16/i8, f64/f32, ptr, b1). */
/** @param {unknown} ty @returns {boolean} */
function xaireScalarTypeP(ty) {
  return (
    al_equal(ty, "val") ||
    (
      al_equal(ty, "i64") ||
      (
        al_equal(ty, "i32") ||
        (
          al_equal(ty, "i16") ||
          (
            al_equal(ty, "i8") ||
            (al_equal(ty, "f64") || (al_equal(ty, "f32") || (al_equal(ty, "ptr") || al_equal(ty, "b1"))))
          )
        )
      )
    )
  );
}

/** Recognizes valid SIMD vector lane element types (i64..i8, f64, f32). */
/** @param {unknown} ty @returns {boolean} */
function xaireVecElemP(ty) {
  return (
    al_equal(ty, "i64") ||
    (
      al_equal(ty, "i32") ||
      (al_equal(ty, "i16") || (al_equal(ty, "i8") || (al_equal(ty, "f64") || al_equal(ty, "f32"))))
    )
  );
}

/** Parses an AIR scalar type name or SIMD vector type form `(v|vec ELEM LANES)`. */
/** @param {unknown} form @returns {XaaeParseRes} */
function xaireParseType(form) {
  if (symbolp(form)) {
    const s = symbolToString(form);
    if (al_truthy(xaireScalarTypeP(s))) {
      return xaireOk(s);
    } else {
      return xaireErr(("invalid type " + s));
    }
  } else if (stringp(form)) {
    if (al_truthy(xaireScalarTypeP(form))) {
      return xaireOk(form);
    } else {
      return xaireErr(("invalid type " + form));
    }
  } else if ((pairp(form) && al_truthy(xaireProperListP(form)) && (xaireListLen(form) === 3n))) {
    const hd = xaireIdentStr(head(form));
    const el = xaireIdentStr(nth(1n, form));
    const lanes = nth(2n, form);
    if (((al_equal(hd, "v") || al_equal(hd, "vec")) &&
      stringp(el) &&
      al_truthy(xaireVecElemP(el)) &&
      numberp(lanes) &&
      (lanes >= 1n) &&
      (lanes <= 65536n))) {
      return xaireOk([sym("vec"), el, lanes]);
    } else {
      return xaireErr("invalid vector type");
    }
  } else {
    return xaireErr("invalid type form");
  }
}

/** Recognizes valid bare symbolic AIR §4.2 fact names (fix, nonzero, immutable, unique, young, noescape). */
/** @param {unknown} s @returns {boolean} */
function xaireFactValidStrP(s) {
  return (
    al_equal(s, "fix") ||
    (
      al_equal(s, "nonzero") ||
      (
        al_equal(s, "immutable") ||
        (al_equal(s, "unique") || (al_equal(s, "young") || al_equal(s, "noescape")))
      )
    )
  );
}

/** Parses a single AIR fact annotation: bare fact name or structured `(kind K)`, `(tag N)`, `(range LO HI)`, `(len-of V)`. */
/** @param {unknown} form @returns {XaaeParseRes} */
function xaireParseFact(form) {
  if (symbolp(form)) {
    const s = symbolToString(form);
    if (al_truthy(xaireFactValidStrP(s))) {
      return xaireOk(s);
    } else {
      return xaireErr(("invalid fact " + s));
    }
  } else if (stringp(form)) {
    if (al_truthy(xaireFactValidStrP(form))) {
      return xaireOk(form);
    } else {
      return xaireErr(("invalid fact " + form));
    }
  } else if ((pairp(form) && al_truthy(xaireProperListP(form)))) {
    const hd = xaireIdentStr(head(form));
    const n = xaireListLen(form);
    if ((al_equal(hd, "kind") && (n === 2n))) {
      const k = xaireIdentStr(nth(1n, form));
      if ((stringp(k) && (!(xaireKindInfo(k) === null)))) {
        return xaireOk(["kind", k]);
      } else {
        return xaireErr("invalid kind in fact");
      }
    } else if ((al_equal(hd, "tag") && (n === 2n))) {
      const tg = nth(1n, form);
      if ((numberp(tg) && (tg >= 0n) && (tg <= 7n))) {
        return xaireOk(["tag", tg]);
      } else {
        return xaireErr("invalid tag in fact");
      }
    } else if ((al_equal(hd, "range") && (n === 3n))) {
      const lo = nth(1n, form);
      const hi = nth(2n, form);
      if ((numberp(lo) && numberp(hi) && (lo <= hi))) {
        return xaireOk(["range", lo, hi]);
      } else {
        return xaireErr("invalid range in fact");
      }
    } else if ((al_equal(hd, "len-of") && (n === 2n))) {
      const vn = xaireValIdentStr(nth(1n, form));
      if (stringp(vn)) {
        return xaireOk(["len-of", vn]);
      } else {
        return xaireErr("invalid len-of in fact");
      }
    } else {
      return xaireErr("invalid fact form");
    }
  } else {
    return xaireErr("invalid fact form");
  }
}

/** Tail-recursively parses a list of AIR fact annotations, short-circuiting on the first error. */
/** @param {XaaeAnyList} xs @param {XaaeAnyList} acc @returns {XaaeParseRes} */
function xaireParseFactsLoop(xs, acc) {
  return xaireParseMapLoop(xaireParseFact, xs, acc);
}

/** Parses a function or block parameter as bare `name` (default val) or `(name type [facts...])`. */
/** @param {unknown} form @returns {XaaeParseRes} */
function xaireParseParam(form) {
  if (symbolp(form)) {
    const nm = xaireValIdentStr(form);
    if ((nm === null)) {
      return xaireErr("invalid param name");
    } else {
      return xaireOk([nm, "val", null]);
    }
  } else if ((pairp(form) && al_truthy(xaireProperListP(form)) && (xaireListLen(form) >= 2n))) {
    const nm = xaireValIdentStr(head(form));
    if ((nm === null)) {
      return xaireErr("invalid param name");
    } else {
      const tr = xaireParseType(nth(1n, form));
      if (al_truthy(xaireErrP(tr))) {
        return tr;
      } else {
        const rest = tail(tail(form));
        if ((rest === null)) {
          return xaireOk([nm, tail(tr), null]);
        } else if ((tail(rest) === null)) {
          const f1 = head(rest);
          if ((f1 === null)) {
            return xaireOk([nm, tail(tr), null]);
          } else {
            const sfr = xaireParseFact(f1);
            if ((!al_truthy(xaireErrP(sfr)))) {
              return xaireOk([nm, tail(tr), [tail(sfr)]]);
            } else if ((pairp(f1) && al_truthy(xaireProperListP(f1)))) {
              const lfr = xaireParseFactsLoop(f1, null);
              if (al_truthy(xaireErrP(lfr))) {
                return lfr;
              } else {
                return xaireOk([nm, tail(tr), tail(lfr)]);
              }
            } else {
              return sfr;
            }
          }
        } else {
          const fr = xaireParseFactsLoop(rest, null);
          if (al_truthy(xaireErrP(fr))) {
            return fr;
          } else {
            return xaireOk([nm, tail(tr), tail(fr)]);
          }
        }
      }
    }
  } else {
    return xaireErr("malformed parameter");
  }
}

/** Parses a parameter list into `(name type facts)` triples. */
/** @param {XaaeAnyList} xs @param {XaaeAnyList} acc @returns {XaaeParseRes} */
function xaireParseParamsLoop(xs, acc) {
  return xaireParseMapLoop(xaireParseParam, xs, acc);
}

/** Parses the return type list following `->` in a function signature. */
/** @param {XaaeAnyList} xs @param {XaaeAnyList} acc @returns {XaaeParseRes} */
function xaireParseRetsLoop(xs, acc) {
  return xaireParseMapLoop(xaireParseType, xs, acc);
}

/** Checks whether a string uses the `#x...` / `#X...` 64-bit IEEE-754 hex float literal prefix. */
/** @param {string} s @returns {boolean} */
function xaireHexImmP(s) {
  const n = al_len(s);
  if (((n < 3n) || (n > 18n))) {
    return null;
  } else {
    return (
      al_bool((al_at(s, 0n) === 35n)) &&
      (al_bool((al_at(s, 1n) === 120n)) || al_bool((al_at(s, 1n) === 88n)))
    );
  }
}

/** Advances an index past contiguous ASCII decimal digits for float literal validation. */
/** @param {string} s @param {bigint} i @param {bigint} n @returns {bigint} */
function xaireScanDigits(s, i, n) {
  if (((i >= n) || (al_at(s, i) < 48n) || (al_at(s, i) > 57n))) {
    return i;
  } else {
    return xaireScanDigits(s, al_wrap((i + 1n)), n);
  }
}

/** Validates decimal/scientific float literal syntax so invalid text traps cleanly before calling host `f64`. */
/** @param {string} s @returns {boolean} */
function xaireFlLitValidP(s) {
  const n = al_len(s);
  const c0 = ((n > 0n) ? al_at(s, 0n) : 0n);
  const i1 = (((c0 === 45n) || (c0 === 43n)) ? 1n : 0n);
  const e1 = xaireScanDigits(s, i1, n);
  if ((e1 === i1)) {
    return null;
  } else {
    const dot = (al_bool((e1 < n)) && al_bool((al_at(s, e1) === 46n)));
    const e2 = (al_truthy(dot) ? xaireScanDigits(s, al_wrap((e1 + 1n)), n) : e1);
    if ((al_truthy(dot) && (e2 === al_wrap((e1 + 1n))))) {
      return null;
    } else {
      const e3 = (
        ((e2 < n) && ((al_at(s, e2) === 101n) || (al_at(s, e2) === 69n)))
          ? (() => {
            const j = (
              ((al_wrap((e2 + 1n)) < n) &&
                ((al_at(s, al_wrap((e2 + 1n))) === 45n) || (al_at(s, al_wrap((e2 + 1n))) === 43n)))
                ? al_wrap((e2 + 2n))
                : al_wrap((e2 + 1n))
            );
            const k = xaireScanDigits(s, j, n);
            if ((k === j)) {
              return -1n;
            } else {
              return k;
            }
          })()
          : e2
      );
      return al_bool((e3 === n));
    }
  }
}

/** Parses a float token string supporting `#x` IEEE-754 bit patterns, +/-inf, nan, and validated decimal literals. */
/** @param {string} s */
function xaireParseF64Str(s) {
  const low = stringDowncase(s);
  if (al_truthy(xaireHexImmP(s))) {
    const u = xaireParseHex(al_sub(s, 2n, al_len(s)));
    if ((u === null)) {
      return null;
    } else {
      return xaireBitsToF64(u);
    }
  } else if ((al_equal(low, "inf") || al_equal(low, "+inf"))) {
    return xaireF64Inf();
  } else if (al_equal(low, "-inf")) {
    return xaireF64Ninf();
  } else if (al_equal(low, "nan")) {
    return xaireF64Nan();
  } else if (al_truthy(xaireFlLitValidP(s))) {
    return f64(s);
  } else {
    return null;
  }
}

/** Parses the argument of an `(f ...)` immediate float operand into an `imm-f` AST node. */
/** @param {unknown} v @returns {XaaeParseRes} */
function xaireParseFOperand(v) {
  if (f64p(v)) {
    return xaireOk([sym("imm-f"), v]);
  } else if (numberp(v)) {
    return xaireOk([sym("imm-f"), f64(v)]);
  } else if ((symbolp(v) || stringp(v))) {
    const s = (symbolp(v) ? symbolToString(v) : v);
    const fv = xaireParseF64Str(s);
    if (f64p(fv)) {
      return xaireOk([sym("imm-f"), fv]);
    } else {
      return xaireErr(("invalid float literal " + s));
    }
  } else {
    return xaireErr("invalid (f ...) operand");
  }
}

/** Parses a non-block AIR operand: variable, literal, or tagged form (quote, i, f, sym, str, data, type, kind, fact, vec). */
/** @param {unknown} form @returns {XaaeParseRes} */
function xaireParseSimpleOp(form) {
  if ((form === null)) {
    return xaireOk([sym("imm-nil")]);
  } else if (al_equal(form, true)) {
    return xaireOk([sym("imm-t")]);
  } else if (symbolp(form)) {
    const s = symbolToString(form);
    if ((al_len(s) > 0n)) {
      return xaireOk([sym("var"), s]);
    } else {
      return xaireErr("empty var name");
    }
  } else if (numberp(form)) {
    return xaireOk([sym("imm-i"), form]);
  } else if (f64p(form)) {
    return xaireOk([sym("imm-f"), form]);
  } else if (stringp(form)) {
    return xaireOk([sym("imm-str"), form]);
  } else if ((pairp(form) && al_truthy(xaireProperListP(form)))) {
    const hd = xaireIdentStr(head(form));
    const n = xaireListLen(form);
    if ((al_equal(hd, "quote") && (n === 2n))) {
      return xaireOk([sym("imm-quote"), nth(1n, form)]);
    } else if ((al_equal(hd, "i") && (n === 2n) && numberp(nth(1n, form)))) {
      return xaireOk([sym("imm-i"), nth(1n, form)]);
    } else if ((al_equal(hd, "f") && (n === 2n))) {
      return xaireParseFOperand(nth(1n, form));
    } else if ((al_equal(hd, "sym") && (n === 2n))) {
      const v = nth(1n, form);
      if (symbolp(v)) {
        return xaireOk([sym("imm-sym"), symbolToString(v)]);
      } else if (stringp(v)) {
        return xaireOk([sym("imm-sym"), stringDowncase(v)]);
      } else {
        return xaireErr("invalid (sym ...)");
      }
    } else if ((al_equal(hd, "str") && (n === 2n) && stringp(nth(1n, form)))) {
      return xaireOk([sym("imm-str"), nth(1n, form)]);
    } else if ((al_equal(hd, "data") && (n === 2n))) {
      const lbl = xaireIdentStr(nth(1n, form));
      if ((lbl === null)) {
        return xaireErr("invalid (data ...)");
      } else {
        return xaireOk([sym("imm-data"), lbl]);
      }
    } else if ((al_equal(hd, "type") && (n === 2n))) {
      const tr = xaireParseType(nth(1n, form));
      if (al_truthy(xaireErrP(tr))) {
        return tr;
      } else {
        return xaireOk([sym("imm-type"), tail(tr)]);
      }
    } else if ((al_equal(hd, "kind") && (n === 2n))) {
      const k = xaireIdentStr(nth(1n, form));
      if (al_truthy(xaireGuardKindP(k))) {
        return xaireOk([sym("imm-kind"), k]);
      } else {
        return xaireErr("unknown kind");
      }
    } else if ((al_equal(hd, "fact") && (n === 2n))) {
      const fr = xaireParseFact(nth(1n, form));
      if (al_truthy(xaireErrP(fr))) {
        return fr;
      } else {
        return xaireOk([sym("imm-fact"), tail(fr)]);
      }
    } else if ((al_equal(hd, "v") || al_equal(hd, "vec"))) {
      const tr = xaireParseType(form);
      if (al_truthy(xaireErrP(tr))) {
        return tr;
      } else {
        return xaireOk([sym("imm-type"), tail(tr)]);
      }
    } else {
      return xaireErr("malformed operand form");
    }
  } else {
    return xaireErr("malformed operand");
  }
}

/** Parses the edge-argument operand list of a block target reference. */
/** @param {XaaeAnyList} xs @param {XaaeAnyList} acc @returns {XaaeParseRes} */
function xaireParseBlkRefArgs(xs, acc) {
  return xaireParseMapLoop(xaireParseSimpleOp, xs, acc);
}

/** Parses a block target reference `bname` or `(bname arg...)` into a `blk-ref` AST node. */
/** @param {unknown} form @returns {XaaeParseRes} */
function xaireParseBlkRef(form) {
  if ((symbolp(form) || stringp(form))) {
    const bn = xaireIdentStr(form);
    if ((bn === null)) {
      return xaireErr("empty block ref");
    } else {
      return xaireOk([sym("blk-ref"), bn, null]);
    }
  } else if ((pairp(form) && al_truthy(xaireProperListP(form)))) {
    const bn = xaireIdentStr(head(form));
    if ((bn === null)) {
      return xaireErr("empty block ref");
    } else {
      const ar = xaireParseBlkRefArgs(tail(form), null);
      if (al_truthy(xaireErrP(ar))) {
        return ar;
      } else {
        return xaireOk([sym("blk-ref"), bn, tail(ar)]);
      }
    }
  } else {
    return xaireErr("malformed block ref");
  }
}

/** Parse `(blk name ...)` specially; avoid walking other operand lists twice. */
/** @param {unknown} form @returns {XaaeParseRes} */
function xaireParseOperand(form) {
  if ((pairp(form) &&
    pairp(tail(form)) &&
    al_equal(xaireIdentStr(head(form)), "blk") &&
    al_truthy(xaireProperListP(tail(form))))) {
    return xaireParseBlkRef(tail(form));
  } else {
    return xaireParseSimpleOp(form);
  }
}

/** Tail-recursively parses a sequence of general AIR operands. */
/** @param {XaaeAnyList} xs @param {XaaeAnyList} acc @returns {XaaeParseRes} */
function xaireParseOpList(xs, acc) {
  return xaireParseMapLoop(xaireParseOperand, xs, acc);
}

/** Identifies memory, atomic, and SIMD load/store ops that accept an optional leading type operand. */
/** @param {string} op @returns {boolean} */
function xaireOpTakesType0P(op) {
  return (
    al_equal(op, "l.load") ||
    (
      al_equal(op, "l.load.imm") ||
      (
        al_equal(op, "l.load.vol") ||
        (
          al_equal(op, "l.store") ||
          (
            al_equal(op, "l.loadx") ||
            (
              al_equal(op, "l.storex") ||
              (
                al_equal(op, "l.load.acq") ||
                (
                  al_equal(op, "l.load.sc") ||
                  (
                    al_equal(op, "l.store.rel") ||
                    (
                      al_equal(op, "l.store.sc") ||
                      (
                        al_equal(op, "l.cas") ||
                        (
                          al_equal(op, "l.xchg") ||
                          (al_equal(op, "l.xadd") || (al_equal(op, "v.load") || al_equal(op, "v.store")))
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

/** Identifies call, closure, CPU, syscall, symbol-address, and trap ops whose first operand is a bare symbol name. */
/** @param {string} op @returns {boolean} */
function xaireOpTakesSym0P(op) {
  return (
    al_equal(op, "call") ||
    (
      al_equal(op, "call.u") ||
      (
        al_equal(op, "call.rt") ||
        (
          al_equal(op, "call.ext") ||
          (
            al_equal(op, "call.ext.raw") ||
            (
              al_equal(op, "tailcall") ||
              (
                al_equal(op, "tailcall.u") ||
                (
                  al_equal(op, "tailcall.rt") ||
                  (
                    al_equal(op, "h.clo.new") ||
                    (
                      al_equal(op, "l.cpu.has") ||
                      (al_equal(op, "l.sys") || (al_equal(op, "l.sym.addr") || al_equal(op, "trap")))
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

/** Tests whether a raw S-expression form is an explicit `(type ...)` wrapper or valid bare AIR type. */
/** @param {unknown} x @returns {boolean} */
function xaireTypeFormP(x) {
  return al_or(
    (
      pairp(x)
        ? (al_truthy(xaireProperListP(x)) ? al_equal(xaireIdentStr(head(x)), "type") : null)
        : null
    ),
    () => al_bool((!al_truthy(xaireErrP(xaireParseType(x)))))
  );
}

/** Parses a leading type operand (explicit `(type T)` or bare `T`) into an `imm-type` node. */
/** @param {unknown} a0 @returns {XaaeParseRes} */
function xaireParseTypeArg0(a0) {
  if ((pairp(a0) && al_truthy(xaireProperListP(a0)) && al_equal(xaireIdentStr(head(a0)), "type"))) {
    return xaireParseSimpleOp(a0);
  } else {
    const tr = xaireParseType(a0);
    if (al_truthy(xaireErrP(tr))) {
      return tr;
    } else {
      return xaireOk([sym("imm-type"), tail(tr)]);
    }
  }
}

/** Parses a leading bare symbol or string name as an `imm-sym` node, falling back to general operand parsing. */
/** @param {unknown} a0 @returns {XaaeParseRes} */
function xaireParseSymArg0(a0) {
  if ((symbolp(a0) && (!(al_equal(a0, true))))) {
    const s = symbolToString(a0);
    if ((al_len(s) > 0n)) {
      return xaireOk([sym("imm-sym"), s]);
    } else {
      return xaireErr("empty sym arg0");
    }
  } else if (stringp(a0)) {
    if ((al_len(a0) > 0n)) {
      return xaireOk([sym("imm-sym"), a0]);
    } else {
      return xaireErr("empty str arg0");
    }
  } else {
    return xaireParseOperand(a0);
  }
}

/** Parses the kind operand of `h.is` / `h.check` (bare kind or `(kind K)`), including `fix`, `nil`, `number`, and `list`. */
/** @param {unknown} a0 @returns {XaaeParseRes} */
function xaireParseKindArg0(a0) {
  if ((pairp(a0) && al_truthy(xaireProperListP(a0)) && al_equal(xaireIdentStr(head(a0)), "kind"))) {
    return xaireParseSimpleOp(a0);
  } else {
    const k = xaireIdentStr(a0);
    if (al_truthy(xaireGuardKindP(k))) {
      return xaireOk([sym("imm-kind"), k]);
    } else {
      return xaireErr("unknown kind");
    }
  }
}

/** Parses the fact operand of `h.refine` (bare fact or `(fact F)`) into an `imm-fact` node. */
/** @param {unknown} a1 @returns {XaaeParseRes} */
function xaireParseFactArg(a1) {
  if ((pairp(a1) && al_truthy(xaireProperListP(a1)) && al_equal(xaireIdentStr(head(a1)), "fact"))) {
    return xaireParseSimpleOp(a1);
  } else {
    const fr = xaireParseFact(a1);
    if (al_truthy(xaireErrP(fr))) {
      return fr;
    } else {
      return xaireOk([sym("imm-fact"), tail(fr)]);
    }
  }
}

/** Parses a `switch` / `h.case` dispatch key (nil, t, int, symbol, string, or tagged `(i|sym|str ...)`). */
/** @param {unknown} k @returns {XaaeParseRes} */
function xaireParseSwKey(k) {
  if ((k === null)) {
    return xaireOk([sym("k-nil")]);
  } else if (al_eq(k, true)) {
    return xaireOk([sym("k-t")]);
  } else if (numberp(k)) {
    return xaireOk([sym("k-int"), k]);
  } else if (symbolp(k)) {
    return xaireOk([sym("k-sym"), symbolToString(k)]);
  } else if (stringp(k)) {
    return xaireOk([sym("k-str"), k]);
  } else if ((pairp(k) && al_truthy(xaireProperListP(k)) && (xaireListLen(k) === 2n))) {
    const hd = xaireIdentStr(head(k));
    if ((al_equal(hd, "i") && numberp(nth(1n, k)))) {
      return xaireOk([sym("k-int"), nth(1n, k)]);
    } else if (al_equal(hd, "sym")) {
      const s = xaireIdentStr(nth(1n, k));
      if (stringp(s)) {
        return xaireOk([sym("k-sym"), s]);
      } else {
        return xaireErr("invalid switch key");
      }
    } else if ((al_equal(hd, "str") && stringp(nth(1n, k)))) {
      return xaireOk([sym("k-str"), nth(1n, k)]);
    } else {
      return xaireErr("invalid switch key");
    }
  } else {
    return xaireErr("invalid switch key");
  }
}

/** Distinguishes a single tagged switch key `(i|sym|str V)` from a grouped list of multiple keys sharing one arm. */
/** @param {unknown} k @returns {boolean} */
function xaireSwKeyTagListP(k) {
  return (
    pairp(k)
      ? (
        al_truthy(xaireProperListP(k))
          ? (
            (xaireListLen(k) === 2n)
              ? (() => {
                const hd = xaireIdentStr(head(k));
                return (al_equal(hd, "i") || (al_equal(hd, "sym") || al_equal(hd, "str")));
              })()
              : null
          )
          : null
      )
      : null
  );
}

/** Expands a multi-key arm `((k1 k2 ...) target)` into individual `sw-arm` nodes targeting the same block. */
/** @param {XaaeAnyList} ks @param {unknown} bref @param {XaaeAnyList} acc @returns {XaaeParseRes} */
function xaireParseSwKeyGroup(ks, bref, acc) {
  if ((ks === null)) {
    return xaireOk(reverse(acc));
  } else {
    const kr = xaireParseSwKey(head(ks));
    if (al_truthy(xaireErrP(kr))) {
      return kr;
    } else {
      return xaireParseSwKeyGroup(tail(ks), bref, cons([sym("sw-arm"), tail(kr), bref], acc));
    }
  }
}

/** Parses a single `(key-or-keys target)` arm of a `switch` or `h.case` dispatch. */
/** @param {unknown} arm @returns {XaaeParseRes} */
function xaireParseSwArm(arm) {
  if ((!(pairp(arm) && al_truthy(xaireProperListP(arm)) && (xaireListLen(arm) === 2n)))) {
    return xaireErr("malformed switch arm");
  } else {
    const kform = head(arm);
    const br = xaireParseBlkRef(nth(1n, arm));
    if (al_truthy(xaireErrP(br))) {
      return br;
    } else if ((pairp(kform) && al_truthy(xaireProperListP(kform)) && (!al_truthy(xaireSwKeyTagListP(kform))))) {
      return xaireParseSwKeyGroup(kform, tail(br), null);
    } else {
      const kr = xaireParseSwKey(kform);
      if (al_truthy(xaireErrP(kr))) {
        return kr;
      } else {
        return xaireOk([[sym("sw-arm"), tail(kr), tail(br)]]);
      }
    }
  }
}

/** Parses switch arms in order and accumulates their flattened keys in reverse for a single final reversal. */
/** @param {XaaeAnyList} xs @param {XaaeAnyList} revArms @returns {XaaeParseRes} */
function xaireParseSwArms(xs, revArms) {
  if ((xs === null)) {
    return xaireOk(reverse(revArms));
  } else {
    const ar = xaireParseSwArm(head(xs));
    if (al_truthy(xaireErrP(ar))) {
      return ar;
    } else {
      return xaireParseSwArms(tail(xs), xaireRevAppend(tail(ar), revArms));
    }
  }
}

/** Checks whether every element of a list has the 2-element shape of a switch arm. */
/** @param {XaaeAnyList} xs @returns {boolean} */
function xaireAllSwArmsP(xs) {
  return xaireListEvery(((x) => {
    return (pairp(x) ? (al_truthy(xaireProperListP(x)) ? al_bool((xaireListLen(x) === 2n)) : null) : null);
  }), xs);
}

/** Detects grouped `((k1 b1) (k2 b2) ...)` switch-arm syntax without misclassifying a tagged `(i|sym|str ...)` operand. */
/** @param {unknown} r1 @returns {boolean} */
function xaireGroupedSwArmsP(r1) {
  if ((r1 === null)) {
    return true;
  } else if ((pairp(r1) && al_truthy(xaireProperListP(r1)) && al_truthy(xaireAllSwArmsP(r1)))) {
    const a0 = head(r1);
    const hd = xaireIdentStr(head(a0));
    return (
      (
        al_bool((!(al_equal(hd, "i")))) &&
        (al_bool((!(al_equal(hd, "sym")))) && al_bool((!(al_equal(hd, "str")))))
      ) ||
      pairp(nth(1n, a0))
    );
  } else {
    return null;
  }
}

/** Recognizes a `(default target)` clause in `switch` and `h.case`. */
/** @param {unknown} x @returns {boolean} */
function xaireDefaultClauseP(x) {
  return (
    pairp(x)
      ? (
        al_truthy(xaireProperListP(x))
          ? (al_bool((xaireListLen(x) === 2n)) && al_equal(xaireIdentStr(head(x)), "default"))
          : null
      )
      : null
  );
}

/** Recognizes head tags of structured operands (i, f, sym, str, data, type, kind, fact, blk) to disambiguate flat `h.case` arms. */
/** @param {unknown} hd @returns {boolean} */
function xaireOpTagHdP(hd) {
  return (
    al_equal(hd, "i") ||
    (
      al_equal(hd, "f") ||
      (
        al_equal(hd, "sym") ||
        (
          al_equal(hd, "str") ||
          (
            al_equal(hd, "data") ||
            (
              al_equal(hd, "type") ||
              (al_equal(hd, "kind") || (al_equal(hd, "fact") || al_equal(hd, "blk")))
            )
          )
        )
      )
    )
  );
}

/** Parses ungrouped `h.case` tail entries supporting `(default ...)`, `(key target)` arms, and bare trailing default targets. */
/** @param {XaaeAnyList} xs @param {XaaeAnyList} acc @returns {XaaeParseRes} */
function xaireParseHcaseFlat(xs, acc) {
  if ((xs === null)) {
    return xaireOk(acc);
  } else {
    const x = head(xs);
    const rem = tail(xs);
    if ((pairp(x) && al_truthy(xaireProperListP(x)) && (xaireListLen(x) === 2n))) {
      const hd = xaireIdentStr(head(x));
      const x1 = nth(1n, x);
      if (al_equal(hd, "default")) {
        const dr = xaireParseBlkRef(x1);
        if (al_truthy(xaireErrP(dr))) {
          return dr;
        } else {
          return xaireParseHcaseFlat(rem, xaireAppend(acc, [tail(dr)]));
        }
      } else if ((al_truthy(xaireOpTagHdP(hd)) && (!pairp(x1)))) {
        const or1 = xaireParseOperand(x);
        if (al_truthy(xaireErrP(or1))) {
          return or1;
        } else {
          return xaireParseHcaseFlat(rem, xaireAppend(acc, [tail(or1)]));
        }
      } else {
        const ar = xaireParseSwArm(x);
        if (al_truthy(xaireErrP(ar))) {
          return ar;
        } else {
          return xaireParseHcaseFlat(rem, xaireAppend(acc, tail(ar)));
        }
      }
    } else if (((rem === null) && (symbolp(x) || stringp(x)))) {
      const dr = xaireParseBlkRef(x);
      if (al_truthy(xaireErrP(dr))) {
        return dr;
      } else {
        return xaireParseHcaseFlat(rem, xaireAppend(acc, [tail(dr)]));
      }
    } else {
      const or1 = xaireParseOperand(x);
      if (al_truthy(xaireErrP(or1))) {
        return or1;
      } else {
        return xaireParseHcaseFlat(rem, xaireAppend(acc, [tail(or1)]));
      }
    }
  }
}

/** Parses the arm list and optional `(default ...)` clause of an `h.case` instruction or terminator. */
/** @param {XaaeAnyList} rest @returns {XaaeParseRes} */
function xaireParseHcaseTail(rest) {
  if ((rest === null)) {
    return xaireOk(null);
  } else {
    const r1 = head(rest);
    const tail_2 = tail(rest);
    if ((al_truthy(xaireGroupedSwArmsP(r1)) &&
      ((tail_2 === null) || al_truthy(xaireDefaultClauseP(head(tail_2)))))) {
      const ar = xaireParseSwArms(r1, null);
      if (al_truthy(xaireErrP(ar))) {
        return ar;
      } else if ((tail_2 === null)) {
        return xaireOk(tail(ar));
      } else {
        const dr = xaireParseBlkRef(nth(1n, head(tail_2)));
        const rr = xaireParseOpList(tail(tail_2), null);
        if (al_truthy(xaireErrP(dr))) {
          return dr;
        } else if (al_truthy(xaireErrP(rr))) {
          return rr;
        } else {
          return xaireOk(xaireAppend(tail(ar), cons(tail(dr), tail(rr))));
        }
      }
    } else {
      return xaireParseHcaseFlat(rest, null);
    }
  }
}

/** Parses a leading type operand followed by ordinary operands for typed AIR-L instructions. */
/** @param {unknown} a0 @param {XaaeAnyList} rest @returns {XaaeParseRes} */
function xaireParseTyped0Rest(a0, rest) {
  const r0 = xaireParseTypeArg0(a0);
  if (al_truthy(xaireErrP(r0))) {
    return r0;
  } else {
    const rr = xaireParseOpList(rest, null);
    if (al_truthy(xaireErrP(rr))) {
      return rr;
    } else {
      return xaireOk(cons(tail(r0), tail(rr)));
    }
  }
}

/** Parses a leading symbol operand followed by ordinary operands for named-target instructions. */
/** @param {unknown} a0 @param {XaaeAnyList} rest @returns {XaaeParseRes} */
function xaireParseSym0Rest(a0, rest) {
  const r0 = xaireParseSymArg0(a0);
  if (al_truthy(xaireErrP(r0))) {
    return r0;
  } else {
    const rr = xaireParseOpList(rest, null);
    if (al_truthy(xaireErrP(rr))) {
      return rr;
    } else {
      return xaireOk(cons(tail(r0), tail(rr)));
    }
  }
}

/** Dispatches op-specific argument parsing rules (types, symbols, kinds, facts, TC slots, predicates, and `h.case`). */
/** @param {string} op @param {XaaeAnyList} rawArgs @returns {XaaeParseRes} */
function xaireParseOpArgs(op, rawArgs) {
  if ((rawArgs === null)) {
    return xaireOk(null);
  } else {
    const a0 = head(rawArgs);
    const rest = tail(rawArgs);
    const n = xaireListLen(rawArgs);
    if (al_truthy(xaireOpTakesType0P(op))) {
      if (al_truthy(xaireTypeFormP(a0))) {
        return xaireParseTyped0Rest(a0, rest);
      } else {
        return xaireParseOpList(rawArgs, null);
      }
    } else if ((al_equal(op, "l.tc.load") || al_equal(op, "l.tc.store"))) {
      if ((((al_equal(op, "l.tc.load") && (n >= 2n)) || (al_equal(op, "l.tc.store") && (n >= 3n))) &&
        al_truthy(xaireTypeFormP(a0)))) {
        const r0 = xaireParseTypeArg0(a0);
        const r1 = xaireParseSymArg0(head(rest));
        const rr = xaireParseOpList(tail(rest), null);
        if (al_truthy(xaireErrP(r0))) {
          return r0;
        } else if (al_truthy(xaireErrP(r1))) {
          return r1;
        } else if (al_truthy(xaireErrP(rr))) {
          return rr;
        } else {
          return xaireOk(cons(tail(r0), cons(tail(r1), tail(rr))));
        }
      } else {
        return xaireParseSym0Rest(a0, rest);
      }
    } else if ((al_equal(op, "l.store.wb") && (n === 4n) && al_truthy(xaireTypeFormP(a0)))) {
      return xaireParseTyped0Rest(a0, rest);
    } else if (((al_equal(op, "l.zext") ||
        al_equal(op, "l.sext") ||
        al_equal(op, "l.trunc") ||
        al_equal(op, "l.bitcast") ||
        al_equal(op, "v.broadcast") ||
        al_equal(op, "v.movemask") ||
        al_equal(op, "v.widen")) &&
      (n === 2n) &&
      al_truthy(xaireTypeFormP(a0)))) {
      return xaireParseTyped0Rest(a0, rest);
    } else if ((al_equal(op, "v.extract") && (n === 3n) && al_truthy(xaireTypeFormP(a0)))) {
      return xaireParseTyped0Rest(a0, rest);
    } else if (al_truthy(xaireOpTakesSym0P(op))) {
      return xaireParseSym0Rest(a0, rest);
    } else if ((al_equal(op, "h.is") || al_equal(op, "h.check"))) {
      const r0 = xaireParseKindArg0(a0);
      const rr = xaireParseOpList(rest, null);
      if (al_truthy(xaireErrP(r0))) {
        return r0;
      } else if (al_truthy(xaireErrP(rr))) {
        return rr;
      } else {
        return xaireOk(cons(tail(r0), tail(rr)));
      }
    } else if ((al_equal(op, "h.refine") && (n === 2n))) {
      const r0 = xaireParseOperand(a0);
      const r1 = xaireParseFactArg(nth(1n, rawArgs));
      if (al_truthy(xaireErrP(r0))) {
        return r0;
      } else if (al_truthy(xaireErrP(r1))) {
        return r1;
      } else {
        return xaireOk([tail(r0), tail(r1)]);
      }
    } else if ((al_equal(op, "h.catch.enter") && (n === 1n))) {
      const br1 = (
        (pairp(a0) && al_truthy(xaireProperListP(a0)) && al_equal(xaireIdentStr(head(a0)), "blk"))
          ? xaireParseBlkRef(tail(a0))
          : xaireParseBlkRef(a0)
      );
      if (al_truthy(xaireErrP(br1))) {
        return br1;
      } else {
        return xaireOk([tail(br1)]);
      }
    } else if ((al_equal(op, "l.fcmp") &&
      (n === 3n) &&
      (symbolp(a0) ||
        stringp(a0) ||
        (pairp(a0) && al_truthy(xaireProperListP(a0)) && al_equal(xaireIdentStr(head(a0)), "sym"))))) {
      return xaireParseSym0Rest(a0, rest);
    } else if ((al_equal(op, "v.reduce") &&
      ((n === 2n) || (n === 3n)) &&
      (symbolp(a0) ||
        stringp(a0) ||
        (pairp(a0) && al_truthy(xaireProperListP(a0)) && al_equal(xaireIdentStr(head(a0)), "sym"))))) {
      return xaireParseSym0Rest(a0, rest);
    } else if ((al_equal(op, "l.fence") && (n === 1n) && symbolp(a0))) {
      return xaireOk([[sym("imm-sym"), symbolToString(a0)]]);
    } else if ((al_equal(op, "h.struct.new") || (al_equal(op, "h.struct.get") && (n === 3n)))) {
      const k0 = xaireIdentStr(a0);
      if ((stringp(k0) && (!(xaireKindInfo(k0) === null)))) {
        const rr = xaireParseOpList(rest, null);
        if (al_truthy(xaireErrP(rr))) {
          return rr;
        } else {
          return xaireOk(cons([sym("imm-kind"), k0], tail(rr)));
        }
      } else {
        return xaireParseOpList(rawArgs, null);
      }
    } else if (al_equal(op, "h.case")) {
      const r0 = xaireParseOperand(a0);
      const rr = xaireParseHcaseTail(rest);
      if (al_truthy(xaireErrP(r0))) {
        return r0;
      } else if (al_truthy(xaireErrP(rr))) {
        return rr;
      } else {
        return xaireOk(cons(tail(r0), tail(rr)));
      }
    } else {
      return xaireParseOpList(rawArgs, null);
    }
  }
}

/** Identifies trailing instruction metadata clauses: `facts`, `src`, `ord`, `reuse`, `cap`, `eff`, `attr`. */
/** @param {unknown} x @returns {boolean} */
function xaireClauseHeadP(x) {
  if ((pairp(x) && al_truthy(xaireProperListP(x)))) {
    const hd = xaireIdentStr(head(x));
    return (
      al_equal(hd, "facts") ||
      (
        al_equal(hd, "src") ||
        (
          al_equal(hd, "ord") ||
          (
            al_equal(hd, "reuse") ||
            (al_equal(hd, "cap") || (al_equal(hd, "eff") || al_equal(hd, "attr")))
          )
        )
      )
    );
  } else {
    return null;
  }
}

/** Peels recognized trailing metadata clauses off a reversed argument list, preserving operand order. */
/** @param {XaaeAnyList} revXs @param {XaaeAnyList} clauses @returns {[XaaeAnyList, XaaeAnyList]} */
function xaireSplitTailClauses(revXs, clauses) {
  if ((pairp(revXs) && al_truthy(xaireClauseHeadP(head(revXs))))) {
    return xaireSplitTailClauses(tail(revXs), cons(head(revXs), clauses));
  } else {
    return cons(reverse(revXs), clauses);
  }
}

/** Parses trailing metadata clauses into `(facts src attrs)` for instructions and terminators. */
/** @param {XaaeAnyList} xs @param {XaaeAnyList} facts @param {unknown} src @param {XaaeAnyList} attrs @returns {XaaeParseRes} */
function xaireParseClauses(xs, facts, src, attrs) {
  if ((xs === null)) {
    return xaireOk([facts, src, reverse(attrs)]);
  } else {
    const cl = head(xs);
    if ((!(pairp(cl) && al_truthy(xaireProperListP(cl))))) {
      return xaireErr("malformed trailing clause");
    } else {
      const hd = xaireIdentStr(head(cl));
      if (al_equal(hd, "facts")) {
        const fr = xaireParseFactsLoop(tail(cl), null);
        if (al_truthy(xaireErrP(fr))) {
          return fr;
        } else {
          return xaireParseClauses(tail(xs), xaireAppend(facts, tail(fr)), src, attrs);
        }
      } else if (al_equal(hd, "src")) {
        return xaireParseClauses(tail(xs), facts, nth(1n, cl), attrs);
      } else if (al_equal(hd, "ord")) {
        return xaireParseClauses(tail(xs), facts, src, cons(["ord", xaireIdentStr(nth(1n, cl))], attrs));
      } else if (al_equal(hd, "reuse")) {
        const rv = ((xaireListLen(cl) === 2n) ? nth(1n, cl) : true);
        return xaireParseClauses(tail(xs), facts, src, cons(["reuse", al_bool((!(rv === null)))], attrs));
      } else if (al_equal(hd, "attr")) {
        return xaireParseClauses(tail(xs), facts, src, cons([xaireIdentStr(nth(1n, cl)), nth(2n, cl)], attrs));
      } else {
        return xaireParseClauses(tail(xs), facts, src, attrs);
      }
    }
  }
}

/** Parses one SSA destination binding as `name` (default val) or `(name type)`. */
/** @param {unknown} spec @returns {XaaeParseRes} */
function xaireParseDstSpec(spec) {
  if ((symbolp(spec) || stringp(spec))) {
    const nm = xaireValIdentStr(spec);
    if ((nm === null)) {
      return xaireErr("invalid dst name");
    } else {
      return xaireOk([nm, "val"]);
    }
  } else if ((pairp(spec) && al_truthy(xaireProperListP(spec)) && (xaireListLen(spec) === 2n))) {
    const nm = xaireValIdentStr(head(spec));
    const tr = xaireParseType(nth(1n, spec));
    if ((nm === null)) {
      return xaireErr("invalid dst name");
    } else if (al_truthy(xaireErrP(tr))) {
      return tr;
    } else {
      return xaireOk([nm, tail(tr)]);
    }
  } else {
    return xaireErr("malformed dst spec");
  }
}

/** Parses a list of SSA destination specifications for multi-result instructions. */
/** @param {XaaeAnyList} xs @param {XaaeAnyList} acc @returns {XaaeParseRes} */
function xaireParseDstsLoop(xs, acc) {
  return xaireParseMapLoop(xaireParseDstSpec, xs, acc);
}

/** Disambiguates a single typed destination `(x i64)` from a 2-destination list `(x y)` where `y` is not a type. */
/** @param {unknown} dstForm @returns {boolean} */
function xaireSingleTypedDstP(dstForm) {
  return (
    pairp(dstForm)
      ? (
        al_truthy(xaireProperListP(dstForm))
          ? (
            al_bool((xaireListLen(dstForm) === 2n)) &&
            (
              al_bool((!(xaireValIdentStr(head(dstForm)) === null))) &&
              al_bool((!(al_truthy(xaireErrP(xaireParseType(nth(1n, dstForm)))))))
            )
          )
          : null
      )
      : null
  );
}

/** Parses the LHS destination specification of `(= dsts (op ...))` (empty, single bare/typed, or multi-result list). */
/** @param {unknown} dstForm @returns {XaaeParseRes} */
function xaireParseDsts(dstForm) {
  if ((dstForm === null)) {
    return xaireOk(null);
  } else if (symbolp(dstForm)) {
    const nm = xaireValIdentStr(dstForm);
    if ((nm === null)) {
      return xaireErr("invalid dst");
    } else {
      return xaireOk([[nm, "val"]]);
    }
  } else if (al_truthy(xaireSingleTypedDstP(dstForm))) {
    const tr = xaireParseType(nth(1n, dstForm));
    return xaireOk([[xaireValIdentStr(head(dstForm)), tail(tr)]]);
  } else if ((pairp(dstForm) && al_truthy(xaireProperListP(dstForm)))) {
    return xaireParseDstsLoop(dstForm, null);
  } else {
    return xaireErr("malformed dst list");
  }
}

/** Cache the opcode for case dispatch while retaining the spelling for traps and sub-operations. */
// local
/** @param {(string | null)} op */
function xaireInstTag(head_2, op) {
  if (symbolp(head_2)) {
    return head_2;
  } else if ((op === null)) {
    return null;
  } else {
    const tag = stringToSymbol(op);
    if (al_equal(al_str(tag), op)) {
      return tag;
    } else {
      return null;
    }
  }
}

/** Parses a non-terminator AIR instruction (`(= dsts (op ...))` or void `(op ...)`) with trailing clauses. */
/** @param {unknown} form @returns {XaaeParseRes} */
function xaireParseInst(form) {
  if ((!(pairp(form) && al_truthy(xaireProperListP(form))))) {
    return xaireErr("malformed instruction");
  } else {
    const hd = xaireIdentStr(head(form));
    if (al_equal(hd, "=")) {
      if ((xaireListLen(form) < 3n)) {
        return xaireErr("(= dst (op ...)) requires dst and op");
      } else {
        const dr = xaireParseDsts(nth(1n, form));
        const opform = nth(2n, form);
        const clauses = tail(tail(tail(form)));
        if (al_truthy(xaireErrP(dr))) {
          return dr;
        } else if ((!(pairp(opform) && al_truthy(xaireProperListP(opform))))) {
          return xaireErr("expected (op ...) in =");
        } else {
          const op = xaireIdentStr(head(opform));
          const ar = ((op === null) ? xaireErr("empty op") : xaireParseOpArgs(op, tail(opform)));
          const cr = xaireParseClauses(clauses, null, null, null);
          if (al_truthy(xaireErrP(ar))) {
            return ar;
          } else if (al_truthy(xaireErrP(cr))) {
            return cr;
          } else {
            const ci = tail(cr);
            return xaireOk([xaireInstTag(head(opform), op), tail(dr), op, tail(ar), nth(0n, ci), nth(1n, ci), nth(2n, ci)]);
          }
        }
      }
    } else {
      const split = xaireSplitTailClauses(reverse(tail(form)), null);
      const rawArgs = head(split);
      const clauses = tail(split);
      const ar = ((hd === null) ? xaireErr("empty op") : xaireParseOpArgs(hd, rawArgs));
      const cr = xaireParseClauses(clauses, null, null, null);
      if (al_truthy(xaireErrP(ar))) {
        return ar;
      } else if (al_truthy(xaireErrP(cr))) {
        return cr;
      } else {
        const ci = tail(cr);
        return xaireOk([xaireInstTag(head(form), hd), null, hd, tail(ar), nth(0n, ci), nth(1n, ci), nth(2n, ci)]);
      }
    }
  }
}

/** Splits flat ungrouped `switch` arms from the mandatory `(default target)` clause. */
/** @param {XaaeAnyList} xs @param {XaaeAnyList} acc @returns {XaaeParseRes} */
function xaireSplitSwitchFlat(xs, acc) {
  if ((xs === null)) {
    return xaireErr("switch missing (default ...)");
  } else if (al_truthy(xaireDefaultClauseP(head(xs)))) {
    return xaireOk([reverse(acc), head(xs), tail(xs)]);
  } else {
    return xaireSplitSwitchFlat(tail(xs), cons(head(xs), acc));
  }
}

/** Parses a block terminator (`br`, `jump`, `switch`, `ret`, `tailcall*`, `h.catch-ret`, `trap`, `h.case`, `unreachable`). */
/** @param {unknown} form @returns {XaaeParseRes} */
function xaireParseTerm(form) {
  if ((!(pairp(form) && al_truthy(xaireProperListP(form))))) {
    return xaireErr("malformed terminator");
  } else {
    const op = xaireIdentStr(head(form));
    if ((op === null)) {
      return xaireErr("empty terminator op");
    } else if (al_equal(op, "br")) {
      const raw = tail(form);
      if ((xaireListLen(raw) < 3n)) {
        return xaireErr("br requires cond and 2 targets");
      } else {
        const cnd = xaireParseOperand(nth(0n, raw));
        const b1 = xaireParseBlkRef(nth(1n, raw));
        const b2 = xaireParseBlkRef(nth(2n, raw));
        const cr = xaireParseClauses(tail(tail(tail(raw))), null, null, null);
        if (al_truthy(xaireErrP(cnd))) {
          return cnd;
        } else if (al_truthy(xaireErrP(b1))) {
          return b1;
        } else if (al_truthy(xaireErrP(b2))) {
          return b2;
        } else if (al_truthy(xaireErrP(cr))) {
          return cr;
        } else {
          return xaireOk([xaireInstTag(head(form), op), op, [tail(cnd), tail(b1), tail(b2)]]);
        }
      }
    } else if (al_equal(op, "jump")) {
      const raw = tail(form);
      if ((raw === null)) {
        return xaireErr("jump requires target");
      } else {
        const split = xaireSplitTailClauses(reverse(tail(raw)), null);
        const ra = cons(head(raw), head(split));
        const cr = xaireParseClauses(tail(split), null, null, null);
        const br1 = (
          ((xaireListLen(ra) === 1n) && pairp(head(ra)))
            ? xaireParseBlkRef(head(ra))
            : (() => {
              const bn = xaireIdentStr(head(ra));
              const ar = xaireParseBlkRefArgs(tail(ra), null);
              if ((bn === null)) {
                return xaireErr("invalid jump target");
              } else if (al_truthy(xaireErrP(ar))) {
                return ar;
              } else {
                return xaireOk([sym("blk-ref"), bn, tail(ar)]);
              }
            })()
        );
        if (al_truthy(xaireErrP(br1))) {
          return br1;
        } else if (al_truthy(xaireErrP(cr))) {
          return cr;
        } else {
          return xaireOk([xaireInstTag(head(form), op), op, [tail(br1)], nth(2n, tail(cr))]);
        }
      }
    } else if (al_equal(op, "switch")) {
      const raw = tail(form);
      if ((xaireListLen(raw) < 2n)) {
        return xaireErr("switch requires value, arms, default");
      } else {
        const vr = xaireParseOperand(head(raw));
        const rest = tail(raw);
        if (al_truthy(xaireErrP(vr))) {
          return vr;
        } else {
          const r1 = head(rest);
          if ((al_truthy(xaireGroupedSwArmsP(r1)) &&
            (xaireListLen(rest) >= 2n) &&
            al_truthy(xaireDefaultClauseP(nth(1n, rest))))) {
            const ar = xaireParseSwArms(r1, null);
            const dr = xaireParseBlkRef(nth(1n, nth(1n, rest)));
            if (al_truthy(xaireErrP(ar))) {
              return ar;
            } else if (al_truthy(xaireErrP(dr))) {
              return dr;
            } else {
              return xaireOk([xaireInstTag(head(form), op), op, cons(tail(vr), xaireAppend(tail(ar), [tail(dr)]))]);
            }
          } else {
            const sr = xaireSplitSwitchFlat(rest, null);
            if (al_truthy(xaireErrP(sr))) {
              return sr;
            } else {
              const si = tail(sr);
              const ar = xaireParseSwArms(nth(0n, si), null);
              const dr = xaireParseBlkRef(nth(1n, nth(1n, si)));
              if (al_truthy(xaireErrP(ar))) {
                return ar;
              } else if (al_truthy(xaireErrP(dr))) {
                return dr;
              } else {
                return xaireOk([xaireInstTag(head(form), op), op, cons(tail(vr), xaireAppend(tail(ar), [tail(dr)]))]);
              }
            }
          }
        }
      }
    } else {
      const split = xaireSplitTailClauses(reverse(tail(form)), null);
      const ar = xaireParseOpArgs(op, head(split));
      const cr = xaireParseClauses(tail(split), null, null, null);
      if (al_truthy(xaireErrP(ar))) {
        return ar;
      } else if (al_truthy(xaireErrP(cr))) {
        return cr;
      } else {
        return xaireOk([xaireInstTag(head(form), op), op, tail(ar), nth(2n, tail(cr))]);
      }
    }
  }
}

/** Parses a block's instruction sequence and final terminator, rejecting empty blocks without a terminator. */
/** @param {XaaeAnyList} xs @param {XaaeAnyList} acc @returns {XaaeParseRes} */
function xaireParseBlkBody(xs, acc) {
  if ((xs === null)) {
    return xaireErr("block missing terminator");
  } else if ((tail(xs) === null)) {
    const tr = xaireParseTerm(head(xs));
    if (al_truthy(xaireErrP(tr))) {
      return tr;
    } else {
      return xaireOk(cons(reverse(acc), tail(tr)));
    }
  } else {
    const ir = xaireParseInst(head(xs));
    if (al_truthy(xaireErrP(ir))) {
      return ir;
    } else {
      return xaireParseBlkBody(tail(xs), cons(tail(ir), acc));
    }
  }
}

/** Parses `(block name (params...) [(attrs ...)] insts... term)` into a `blk` record with a vector of instructions. */
/** @param {unknown} form @returns {XaaeParseRes} */
function xaireParseBlock(form) {
  if ((!(pairp(form) && al_truthy(xaireProperListP(form)) && (xaireListLen(form) >= 4n)))) {
    return xaireErr("malformed block");
  } else {
    const hd = xaireIdentStr(head(form));
    const bname = xaireIdentStr(nth(1n, form));
    const pforms = nth(2n, form);
    const rest = tail(tail(tail(form)));
    if ((!(al_equal(hd, "block")))) {
      return xaireErr("expected (block ...)");
    } else if ((bname === null)) {
      return xaireErr("invalid block name");
    } else if ((!al_truthy(xaireProperListP(pforms)))) {
      return xaireErr("block params must be list");
    } else {
      const pr = xaireParseParamsLoop(pforms, null);
      if (al_truthy(xaireErrP(pr))) {
        return pr;
      } else {
        const hasAttrs = (
          pairp(rest)
            ? (
              pairp(head(rest))
                ? (
                  al_truthy(xaireProperListP(head(rest)))
                    ? al_equal(xaireIdentStr(head(head(rest))), "attrs")
                    : null
                )
                : null
            )
            : null
        );
        const body = (al_truthy(hasAttrs) ? tail(rest) : rest);
        const br1 = xaireParseBlkBody(body, null);
        if (al_truthy(xaireErrP(br1))) {
          return br1;
        } else {
          return xaireOk([sym("blk"), bname, tail(pr), xaireListToVec(head(tail(br1))), tail(tail(br1))]);
        }
      }
    }
  }
}

/** Records declared parameter types into a function's `valtypes` map for width-sensitive AIR-L ops. */
/** @param {XaaeAnyList} params @param {XaaeStrMap} valtypes @returns {XaaeStrMap} */
function xaireRegParamsTypes(params, valtypes) {
  if ((params === null)) {
    return valtypes;
  } else {
    const p = head(params);
    return xaireRegParamsTypes(tail(params), mapPut(valtypes, nth(0n, p), nth(1n, p)));
  }
}

/** Records declared SSA destination types into a function's `valtypes` map. */
/** @param {XaaeAnyList} dsts @param {string} op @param {XaaeAnyList} args @param {XaaeStrMap} valtypes @returns {XaaeStrMap} */
function xaireRegDstsTypes(dsts, op, args, valtypes) {
  if ((dsts === null)) {
    return valtypes;
  } else {
    const d = head(dsts);
    const dname = nth(0n, d);
    const __th_1 = d;
    const __th_2 = nth(1n, __th_1);
    const __th_3 = mapPut(valtypes, dname, __th_2);
    return xaireRegDstsTypes(tail(dsts), op, args, __th_3);
  }
}

/** Walks a block's instruction vector to register all SSA destination types in `valtypes`. */
/** @param {XaaeAnyVec} insts @param {bigint} i @param {bigint} n @param {XaaeStrMap} valtypes @returns {XaaeStrMap} */
function xaireRegInstsTypes(insts, i, n, valtypes) {
  if ((i >= n)) {
    return valtypes;
  } else {
    const ins = al_vec_ref(insts, i);
    return xaireRegInstsTypes(insts, al_wrap((i + 1n)), n, xaireRegDstsTypes(nth(1n, ins), nth(2n, ins), nth(3n, ins), valtypes));
  }
}

/** Parses all basic blocks of a function into a block map, tracking the entry block name and accumulated `valtypes`. */
/** @param {XaaeAnyList} bforms @param {XaaeStrMap} blkMap @param {unknown} firstBlk @param {XaaeStrMap} valtypes @returns {XaaeParseRes} */
function xaireParseBlocksLoop(bforms, blkMap, firstBlk, valtypes) {
  if ((bforms === null)) {
    return xaireOk([blkMap, firstBlk, valtypes]);
  } else {
    const br1 = xaireParseBlock(head(bforms));
    if (al_truthy(xaireErrP(br1))) {
      return br1;
    } else {
      const blk = tail(br1);
      const bn = nth(1n, blk);
      const fb = ((firstBlk === null) ? bn : firstBlk);
      const vt1 = xaireRegParamsTypes(nth(2n, blk), valtypes);
      const insts = nth(3n, blk);
      const vt2 = xaireRegInstsTypes(insts, 0n, al_len(insts), vt1);
      return xaireParseBlocksLoop(tail(bforms), mapPut(blkMap, bn, blk), fb, vt2);
    }
  }
}

/** Parses `(func name (params...) [-> (rets...)] [(attrs ...)] blocks...)` into an executable `fn` record. */
/** @param {unknown} form @returns {XaaeParseRes} */
function xaireParseFunc(form) {
  if ((!(pairp(form) && al_truthy(xaireProperListP(form)) && (xaireListLen(form) >= 4n)))) {
    return xaireErr("malformed func");
  } else {
    const hd = xaireIdentStr(head(form));
    const fname = xaireIdentStr(nth(1n, form));
    const pforms = nth(2n, form);
    const afterP = tail(tail(tail(form)));
    if ((!(al_equal(hd, "func")))) {
      return xaireErr("expected (func ...)");
    } else if ((fname === null)) {
      return xaireErr("invalid func name");
    } else if ((!al_truthy(xaireProperListP(pforms)))) {
      return xaireErr("func params must be list");
    } else {
      const pr = xaireParseParamsLoop(pforms, null);
      if (al_truthy(xaireErrP(pr))) {
        return pr;
      } else {
        const hasArrow = (pairp(afterP) && al_equal(xaireIdentStr(head(afterP)), "->"));
        const rr = (
          al_truthy(hasArrow)
            ? (
              (pairp(tail(afterP)) && al_truthy(xaireProperListP(nth(1n, afterP))))
                ? xaireParseRetsLoop(nth(1n, afterP), null)
                : xaireErr("-> must be followed by return types")
            )
            : xaireOk(null)
        );
        const body0 = (al_truthy(hasArrow) ? tail(tail(afterP)) : afterP);
        if (al_truthy(xaireErrP(rr))) {
          return rr;
        } else {
          const hasAttrs = (
            pairp(body0)
              ? (
                pairp(head(body0))
                  ? (
                    al_truthy(xaireProperListP(head(body0)))
                      ? al_equal(xaireIdentStr(head(head(body0))), "attrs")
                      : null
                  )
                  : null
              )
              : null
          );
          const bforms = (al_truthy(hasAttrs) ? tail(body0) : body0);
          if ((bforms === null)) {
            return xaireErr("func requires at least one block");
          } else {
            const br1 = xaireParseBlocksLoop(bforms, new Map(), null, xaireRegParamsTypes(tail(pr), new Map()));
            if (al_truthy(xaireErrP(br1))) {
              return br1;
            } else {
              const bi = tail(br1);
              return xaireOk([
                sym("fn"),
                fname,
                tail(pr),
                tail(rr),
                nth(0n, bi),
                nth(1n, bi),
                nth(2n, bi),
                (al_truthy(hasAttrs) ? tail(head(body0)) : null)
              ]);
            }
          }
        }
      }
    }
  }
}

/** Checks that a data payload element is an integer byte in 0..255. */
/** @param {unknown} x @returns {boolean} */
function xaireByteIntP(x) {
  return (numberp(x) && (al_bool((!f64p(x))) && (al_bool((x >= 0n)) && al_bool((x <= 255n)))));
}

/** Validates that a list contains only integer byte values 0..255. */
/** @param {unknown} xs @returns {boolean} */
function xaireByteListOkP(xs) {
  if ((xs === null)) {
    return true;
  } else if (pairp(xs)) {
    if (al_truthy(xaireByteIntP(head(xs)))) {
      return xaireByteListOkP(tail(xs));
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Validates and extracts byte elements 0..255 from a vector data payload. */
/** @param {XaaeAnyVec} v @param {bigint} i @param {bigint} n @param {XaaeIntList} acc */
function xaireByteVecToList(v, i, n, acc) {
  if ((i >= n)) {
    return [true, reverse(acc)];
  } else {
    const b = al_vec_ref(v, i);
    if (al_truthy(xaireByteIntP(b))) {
      return xaireByteVecToList(v, al_wrap((i + 1n)), n, cons(b, acc));
    } else {
      return [null, "invalid byte in vector"];
    }
  }
}

/** Accepts either a list or vector of bytes 0..255 for `bytes` and `raw` data declarations. */
/** @param {unknown} payload */
function xaireExtractByteList(payload) {
  if (al_truthy(xaireByteListOkP(payload))) {
    return [true, payload];
  } else if (vecp(payload)) {
    return xaireByteVecToList(payload, 0n, al_len(payload), null);
  } else {
    return [null, "expected list or vector of bytes 0..255"];
  }
}

/** Converts a list of byte integers into a host byte-string. */
/** @param {XaaeIntList} bs @param {XaaeStrList} acc @returns {string} */
function xaireByteListToStrLoop(bs, acc) {
  if ((bs === null)) {
    return bytesConcat(reverse(acc));
  } else {
    return xaireByteListToStrLoop(tail(bs), cons(bytesByte(head(bs)), acc));
  }
}

/** Encodes a host string as a NUL-terminated list of byte integers for `raw` data materialization. */
/** @param {string} s @param {bigint} i @param {bigint} n @param {XaaeIntList} acc @returns {XaaeIntList} */
function xaireStrToCbytesLoop(s, i, n, acc) {
  if ((i >= n)) {
    return reverse(cons(0n, acc));
  } else {
    return xaireStrToCbytesLoop(s, al_wrap((i + 1n)), n, cons(al_at(s, i), acc));
  }
}

/** Resolves a `(data label kind payload)` declaration into its runtime value or deferred `xaire-raw-bytes` buffer. */
/** @param {string} kind @param {unknown} payload */
function xaireResolveDataVal(kind, payload) {
  if (al_equal(kind, "string")) {
    return [true, (stringp(payload) ? payload : al_str(payload))];
  } else if (al_equal(kind, "bytes")) {
    if (stringp(payload)) {
      return [true, payload];
    } else {
      const [ok, bs] = xaireExtractByteList(payload);
      if ((ok === null)) {
        return [null, ("invalid bytes payload: " + bs)];
      } else {
        return [true, xaireByteListToStrLoop(bs, null)];
      }
    }
  } else if (al_equal(kind, "raw")) {
    if ((numberp(payload) && (!f64p(payload)))) {
      return [true, xaireMkI64(payload)];
    } else if (stringp(payload)) {
      return [true, [sym("xaire-raw-bytes"), xaireStrToCbytesLoop(payload, 0n, al_len(payload), null)]];
    } else {
      const [ok, bs] = xaireExtractByteList(payload);
      if ((ok === null)) {
        return [null, ("invalid raw payload: " + bs)];
      } else {
        return [true, [sym("xaire-raw-bytes"), bs]];
      }
    }
  } else if (al_equal(kind, "symbol")) {
    return [true, (symbolp(payload) ? payload : stringToSymbol(al_str(payload)))];
  } else if (al_equal(kind, "bigint")) {
    return [true, (numberp(payload) ? payload : (stringp(payload) ? al_int(payload) : al_int(al_str(payload))))];
  } else if (al_equal(kind, "f64")) {
    return [true, (f64p(payload) ? payload : (numberp(payload) ? f64(payload) : (stringp(payload) ? (() => {
      const fv = xaireParseF64Str(payload);
      if (f64p(fv)) {
        return fv;
      } else {
        return f64(0n);
      }
    })() : f64(0n))))];
  } else if (al_equal(kind, "vec")) {
    return [true, (vecp(payload) ? payload : ((payload === null) ? [] : (al_truthy(xaireProperListP(payload)) ? xaireListToVec(payload) : [payload])))];
  } else if (al_equal(kind, "pair")) {
    return [true, payload];
  } else {
    return [true, payload];
  }
}

/** Parses top-level `(air-module ...)` items (`attrs`, `data`, `func`) into data/function maps and declaration order. */
/** @param {XaaeAnyList} items @param {XaaeStrMap} dataMap @param {XaaeStrMap} fnMap @param {XaaeStrList} fnOrder @returns {XaaeParseRes} */
function xaireParseModItems(items, dataMap, fnMap, fnOrder) {
  if ((items === null)) {
    return xaireOk([dataMap, fnMap, reverse(fnOrder)]);
  } else {
    const it = head(items);
    if ((!(pairp(it) && al_truthy(xaireProperListP(it))))) {
      return xaireErr("malformed module item");
    } else {
      const hd = xaireIdentStr(head(it));
      if (al_equal(hd, "attrs")) {
        return xaireParseModItems(tail(items), dataMap, fnMap, fnOrder);
      } else if (al_equal(hd, "data")) {
        if ((!(xaireListLen(it) === 4n))) {
          return xaireErr("(data LABEL KIND PAYLOAD) expects 3 args");
        } else {
          const lbl = xaireIdentStr(nth(1n, it));
          const kind = xaireIdentStr(nth(2n, it));
          const pl = nth(3n, it);
          if (((lbl === null) || (kind === null))) {
            return xaireErr("invalid data label/kind");
          } else {
            const [ok, dv] = xaireResolveDataVal(kind, pl);
            if ((ok === null)) {
              return xaireErr(dv);
            } else {
              return xaireParseModItems(tail(items), mapPut(dataMap, lbl, dv), fnMap, fnOrder);
            }
          }
        }
      } else if (al_equal(hd, "func")) {
        const fr = xaireParseFunc(it);
        if (al_truthy(xaireErrP(fr))) {
          return fr;
        } else {
          const fn = tail(fr);
          return xaireParseModItems(tail(items), dataMap, mapPut(fnMap, nth(1n, fn), fn), cons(nth(1n, fn), fnOrder));
        }
      } else {
        return xaireErr(("unknown module item " + (stringp(hd) ? hd : "")));
      }
    }
  }
}

/** Parses a full AIR-H/AIR-L module string into a `mod` record, reporting syntax or schema errors without crashing. */
/** @param {unknown} src @returns {XaaeParseRes} */
function xaireParseModule(src) {
  if ((!stringp(src))) {
    return xaireErr("expected string AIR source");
  } else {
    const pr = xaireSafeParseLisp(src);
    if (al_truthy(xaireErrP(pr))) {
      return pr;
    } else {
      const forms = tail(pr);
      if ((forms === null)) {
        return xaireErr("empty AIR source");
      } else if (pairp(tail(forms))) {
        return xaireErr("expected single (air-module ...) form");
      } else {
        const m = head(forms);
        if ((!(pairp(m) &&
          al_truthy(xaireProperListP(m)) &&
          (xaireListLen(m) >= 2n) &&
          al_equal(xaireIdentStr(head(m)), "air-module")))) {
          return xaireErr("expected (air-module NAME ...)");
        } else {
          const ir = xaireParseModItems(tail(tail(m)), new Map(), new Map(), null);
          if (al_truthy(xaireErrP(ir))) {
            return ir;
          } else {
            const info = tail(ir);
            return xaireOk([sym("mod"), xaireIdentStr(nth(1n, m)), nth(0n, info), nth(1n, info), nth(2n, info)]);
          }
        }
      }
    }
  }
}

/** Engine state is private to the interpreter; AIR values never observe this representation. */
/** @typedef {readonly unknown[]} XaaeState */

/** Reads slot 0 of engine state: the currently executing function record. */
// macro
function xaireStFn(st) {
  return [sym("vec-ref"), st, 0n];
}

/** Reads slot 1 of engine state: the currently executing basic block record. */
// macro
function xaireStBlk(st) {
  return [sym("vec-ref"), st, 1n];
}

/** Reads slot 2 of engine state: the instruction index within the current block. */
// macro
function xaireStPc(st) {
  return [sym("vec-ref"), st, 2n];
}

/** Reads slot 3 of engine state: the SSA variable environment map (plus symbol-keyed MV result-count tables). */
// macro
function xaireStEnv(st) {
  return [sym("vec-ref"), st, 3n];
}

/** Reads slot 4 of engine state: the explicit call-return frame stack. */
// local
/** @param {XaaeState} st @returns {XaaeAnyList} */
function xaireStCstk(st) {
  return al_vec_ref(st, 4n);
}

/** Reads slot 5 of engine state: the dynamic `h.catch.enter` handler stack. */
// local
/** @param {XaaeState} st @returns {XaaeAnyList} */
function xaireStKstk(st) {
  return al_vec_ref(st, 5n);
}

/** Reads slot 6 of engine state: the active arena stack of `(gen-id . owner-fid)` pairs. */
// macro
function xaireStAstk(st) {
  return [sym("vec-ref"), st, 6n];
}

/** Reads slot 7 of engine state: the next monotonic arena generation counter. */
// macro
function xaireStNgen(st) {
  return [sym("vec-ref"), st, 7n];
}

/** Reads slot 8 of engine state: the map of exited/dead arena generations for UAF detection. */
// macro
function xaireStDgen(st) {
  return [sym("vec-ref"), st, 8n];
}

/** Reads slot 9 of engine state: the map from 8-byte aligned heap addresses to owning arena generations. */
// local
/** @param {XaaeState} st @returns {XaaeIntMap} */
function xaireStAgen(st) {
  return al_vec_ref(st, 9n);
}

/** Reads slot 10 of engine state: the virtual memory map of 8-byte aligned addresses to words. */
// macro
function xaireStMem(st) {
  return [sym("vec-ref"), st, 10n];
}

/** Reads slot 11 of engine state: the virtual heap bump pointer. */
// local
/** @param {XaaeState} st */
function xaireStHp(st) {
  return al_vec_ref(st, 11n);
}

/** Reads slot 12 of engine state: the simulated Thread Context slot map. */
// macro
function xaireStTc(st) {
  return [sym("vec-ref"), st, 12n];
}

/** Reads slot 13 of engine state: remaining execution fuel before trapping with `fuel`. */
// macro
function xaireStFuel(st) {
  return [sym("vec-ref"), st, 13n];
}

/** Reads slot 14 of engine state: the monotonic cycle counter returned by `l.cycles`. */
// local
/** @param {XaaeState} st */
function xaireStCyc(st) {
  return al_vec_ref(st, 14n);
}

/** Reads slot 15 of engine state: the module `(data ...)` label-to-value map. */
// macro
function xaireStData(st) {
  return [sym("vec-ref"), st, 15n];
}

/** Reads slot 16 of engine state: the module function-name-to-record map. */
// macro
function xaireStFmap(st) {
  return [sym("vec-ref"), st, 16n];
}

/** Reads slot 17 of engine state: the `--check-facts` dynamic verification toggle. */
// macro
function xaireStChkf(st) {
  return [sym("vec-ref"), st, 17n];
}

/** Reads slot 18 of engine state: the next monotonic call frame id counter. */
// local
/** @param {XaaeState} st @returns {bigint} */
function xaireStNfid(st) {
  return al_vec_ref(st, 18n);
}

/** Reads slot 19 of engine state: the current call frame id used to scope catch/arena frames and O(1) TCO. */
// local
/** @param {XaaeState} st @returns {bigint} */
function xaireStCfid(st) {
  return al_vec_ref(st, 19n);
}

/** Reads slot 20 of engine state: the map from heap allocation base addresses to byte sizes for evacuation. */
// local
/** @param {XaaeState} st @returns {XaaeIntMap} */
function xaireStAsize(st) {
  return al_vec_ref(st, 20n);
}

/** Reads slot 21 of engine state: the active closure value exposed by `l.clo.self`. */
// local
/** @param {XaaeState} st */
function xaireStCurClo(st) {
  return al_vec_ref(st, 21n);
}

/** Advances engine state to the next block/PC/environment while decrementing fuel and incrementing cycles by 1. */
// local
/** @param {XaaeState} st @param {XaaeAnyList} fn @param {XaaeAnyList} blk @param {bigint} pc @param {XaaeEnvMap} env @returns {XaaeState} */
function xaireStWithPc(st, fn, blk, pc, env) {
  return [
    fn,
    blk,
    pc,
    env,
    al_vec_ref(st, 4n),
    al_vec_ref(st, 5n),
    al_vec_ref(st, 6n),
    al_vec_ref(st, 7n),
    al_vec_ref(st, 8n),
    al_vec_ref(st, 9n),
    al_vec_ref(st, 10n),
    al_vec_ref(st, 11n),
    al_vec_ref(st, 12n),
    (al_vec_ref(st, 13n) - 1n),
    (al_vec_ref(st, 14n) + 1n),
    al_vec_ref(st, 15n),
    al_vec_ref(st, 16n),
    al_vec_ref(st, 17n),
    al_vec_ref(st, 18n),
    al_vec_ref(st, 19n),
    al_vec_ref(st, 20n),
    al_vec_ref(st, 21n)
  ];
}

/** Updates engine state after a memory, heap, or TC mutation while charging the operation's fuel cost. */
// local
/** @param {XaaeState} st @param {bigint} pc @param {XaaeEnvMap} env @param {XaaeIntMap} agen @param {XaaeMemMap} mem @param {unknown} hp @param {XaaeMemMap} tc @param {unknown} fuelCost @param {XaaeIntMap} asize @returns {XaaeState} */
function xaireStWithMem(st, pc, env, agen, mem, hp, tc, fuelCost, asize) {
  return [
    al_vec_ref(st, 0n),
    al_vec_ref(st, 1n),
    pc,
    env,
    al_vec_ref(st, 4n),
    al_vec_ref(st, 5n),
    al_vec_ref(st, 6n),
    al_vec_ref(st, 7n),
    al_vec_ref(st, 8n),
    agen,
    mem,
    hp,
    tc,
    (al_vec_ref(st, 13n) - fuelCost),
    (al_vec_ref(st, 14n) + fuelCost),
    al_vec_ref(st, 15n),
    al_vec_ref(st, 16n),
    al_vec_ref(st, 17n),
    al_vec_ref(st, 18n),
    al_vec_ref(st, 19n),
    asize,
    al_vec_ref(st, 21n)
  ];
}

/** Unwraps an integer/pointer operand or returns a `type` trap naming the instruction. */
/** @param {unknown} v @param {string} op */
function xaireReqInt(v, op) {
  const n = xaireUnwrapInt(v);
  if (numberp(n)) {
    return [true, n];
  } else {
    return [null, [sym("trap"), "type", (op + ": expected integer/ptr, got " + xaireFormatVal(v))]];
  }
}

/** Unwraps an f64 operand or returns a `type` trap naming the instruction. */
/** @param {unknown} v @param {string} op */
function xaireReqF64(v, op) {
  const x = xaireUnwrapF64(v);
  if (f64p(x)) {
    return [true, x];
  } else {
    return [null, [sym("trap"), "type", (op + ": expected f64, got " + xaireFormatVal(v))]];
  }
}

/** Marks a failed environment lookup without confusing it with a bound AIR nil value. */
// local
function xaireMissingOperand() {
  return null;
}

/** Evaluates a parsed AIR operand using one environment lookup, preserving bound nil and operand traps. */
// local
/** @param {XaaeAnyList} op @param {XaaeEnvMap} env @param {XaaeStrMap} modData @param {XaaeStrMap} valtypes */
function xaireEvalOp(op, env, modData, valtypes) {
  switch (head(op)) {
    case sym("var"):
    {
      const nm = head(tail(op));
      const v = al_map_get_or(env, nm, xaireMissingOperand);
      if (al_eq(v, xaireMissingOperand)) {
        return [null, [sym("trap"), "user", ("undefined SSA variable: " + nm)]];
      } else {
        return [true, v];
      }
    }
    case sym("imm-i"):
    {
      return [true, xaireMkI64(head(tail(op)))];
    }
    case sym("imm-f"):
    {
      return [true, xaireMkF64(head(tail(op)))];
    }
    case sym("imm-nil"):
    {
      return [true, null];
    }
    case sym("imm-t"):
    {
      return [true, true];
    }
    case sym("imm-sym"):
    {
      return [true, stringToSymbol(head(tail(op)))];
    }
    case sym("imm-str"):
    case sym("imm-quote"):
    {
      return [true, head(tail(op))];
    }
    case sym("imm-data"):
    {
      const lbl = head(tail(op));
      const v = al_map_get_or(modData, lbl, xaireMissingOperand);
      if (al_eq(v, xaireMissingOperand)) {
        return [null, [sym("trap"), "user", ("unknown data label: " + lbl)]];
      } else {
        return [true, v];
      }
    }
    default:
    {
      return [null, [sym("trap"), "user", ("cannot evaluate operand " + formatSexp(op))]];
    }
  }
}

/** Collects long operand lists without growing the host stack, trapping at the first undefined operand. */
// local
/** @param {XaaeAnyList} ops @param {XaaeEnvMap} env @param {XaaeStrMap} modData @param {XaaeStrMap} valtypes @param {XaaeAnyList} acc */
function xaireEvalOpsLoop(ops, env, modData, valtypes, acc) {
  if ((ops === null)) {
    return [true, reverse(acc)];
  } else {
    const [ok, v] = xaireEvalOp(head(ops), env, modData, valtypes);
    if ((ok === null)) {
      return [null, v];
    } else {
      return xaireEvalOpsLoop(tail(ops), env, modData, valtypes, cons(v, acc));
    }
  }
}

/** Build the common zero-, one- and two-operand lists directly, preserving left-to-right traps. */
// local
/** @param {XaaeAnyList} ops @param {XaaeEnvMap} env @param {XaaeStrMap} modData @param {XaaeStrMap} valtypes */
function xaireEvalOps(ops, env, modData, valtypes) {
  if ((ops === null)) {
    return [true, null];
  } else {
    const [ok, a] = xaireEvalOp(head(ops), env, modData, valtypes);
    if ((ok === null)) {
      return [null, a];
    } else {
      const rest = tail(ops);
      if ((rest === null)) {
        return [true, [a]];
      } else {
        const [ok2, b] = xaireEvalOp(head(rest), env, modData, valtypes);
        if ((ok2 === null)) {
          return [null, b];
        } else {
          const tail_2 = tail(rest);
          if ((tail_2 === null)) {
            return [true, [a, b]];
          } else {
            return xaireEvalOpsLoop(tail_2, env, modData, valtypes, [b, a]);
          }
        }
      }
    }
  }
}

/** Determines an operand's static AIR type from `valtypes` (or immediate tag) for width-sensitive ops like `l.sext`/`l.store`. */
/** @param {XaaeAnyList} op @param {XaaeStrMap} valtypes */
function xaireOpValType(op, valtypes) {
  const tag = head(op);
  if (al_eq(tag, sym("var"))) {
    return al_map_get_or(valtypes, nth(1n, op), "val");
  } else if (al_eq(tag, sym("imm-i"))) {
    return "i64";
  } else if (al_eq(tag, sym("imm-f"))) {
    return "f64";
  } else {
    return "val";
  }
}

/** Binds all parameter names to argument values in parallel before fact checks so cross-param `(len-of ...)` sees new bindings. */
// local
/** @param {XaaeAnyList} params @param {XaaeAnyList} vals @param {XaaeEnvMap} env @param {string} ctx */
function xaireBindParamsEnv(params, vals, env, ctx) {
  if (((params === null) && (vals === null))) {
    return [true, env];
  } else if (((params === null) || (vals === null))) {
    return [null, [sym("trap"), "arity", (ctx + ": parameter arity mismatch")]];
  } else {
    return xaireBindParamsEnv(tail(params), tail(vals), mapPut(env, nth(0n, head(params)), head(vals)), ctx);
  }
}

/** Runs `--check-facts` assertions on every parameter after the full parameter environment has been bound. */
/** @param {XaaeAnyList} params @param {XaaeEnvMap} env @param {XaaeGenSet} deadGens @param {XaaeMemMap} mem @param {string} ctx */
function xaireCheckParamsFacts(params, env, deadGens, mem, ctx) {
  if ((params === null)) {
    return [true, null];
  } else {
    const p = head(params);
    const nm = nth(0n, p);
    const facts = nth(2n, p);
    if ((facts === null)) {
      return xaireCheckParamsFacts(tail(params), env, deadGens, mem, ctx);
    } else {
      const [ok, err] = xaireCheckFactsList(env.get(nm), facts, env, deadGens, mem, (ctx + " param " + nm));
      if ((ok === null)) {
        return [null, err];
      } else {
        return xaireCheckParamsFacts(tail(params), env, deadGens, mem, ctx);
      }
    }
  }
}

/** Binds function or block parameters with arity checking and optional `--check-facts` verification. */
/** @param {XaaeAnyList} params @param {XaaeAnyList} vals @param {XaaeEnvMap} env @param {boolean} chkFacts @param {XaaeGenSet} deadGens @param {XaaeMemMap} mem @param {string} ctx */
function xaireBindParamsLoop(params, vals, env, chkFacts, deadGens, mem, ctx) {
  const [ok, nenv] = xaireBindParamsEnv(params, vals, env, ctx);
  if ((ok === null)) {
    return [null, nenv];
  } else if ((chkFacts === null)) {
    return [true, nenv];
  } else {
    const [ok2, err] = xaireCheckParamsFacts(params, nenv, deadGens, mem, ctx);
    if ((ok2 === null)) {
      return [null, err];
    } else {
      return [true, nenv];
    }
  }
}

/** Binds instruction SSA destinations to result values and checks trailing `(facts ...)` on dst0 only. */
// local
/** @param {XaaeAnyList} dsts @param {XaaeAnyList} vals @param {XaaeEnvMap} env @param {XaaeAnyList} facts @param {boolean} chkFacts @param {XaaeGenSet} deadGens @param {XaaeMemMap} mem @param {string} ctx */
function xaireBindDstsLoop(dsts, vals, env, facts, chkFacts, deadGens, mem, ctx) {
  if ((dsts === null)) {
    return [true, env];
  } else if ((vals === null)) {
    return [null, [sym("trap"), "arity", (ctx + ": missing return value")]];
  } else {
    const d = head(dsts);
    const nm = head(d);
    const v = head(vals);
    const env1 = mapPut(env, nm, v);
    const rest = tail(dsts);
    if ((al_truthy(chkFacts) && (!(facts === null)))) {
      const [ok, err] = xaireCheckFactsList(v, facts, env1, deadGens, mem, (ctx + " dst " + nm));
      if ((ok === null)) {
        return [null, err];
      } else if ((rest === null)) {
        return [true, env1];
      } else {
        return xaireBindDstsLoop(rest, tail(vals), env1, null, chkFacts, deadGens, mem, ctx);
      }
    } else if ((rest === null)) {
      return [true, env1];
    } else {
      return xaireBindDstsLoop(rest, tail(vals), env1, null, chkFacts, deadGens, mem, ctx);
    }
  }
}

/** Evaluates edge arguments, binds target block parameters (with parallel swap semantics), and transfers control. */
/** @param {XaaeState} st @param {XaaeAnyList} fn @param {string} bname @param {XaaeAnyList} edgeArgOps */
function xaireJumpToBlk(st, fn, bname, edgeArgOps) {
  const blkMap = nth(4n, fn);
  const tblk = blkMap.get(bname);
  if ((tblk === null)) {
    return [null, [sym("trap"), "user", ("unknown block: " + bname)]];
  } else {
    const env = xaireStEnv(st);
    const vt = nth(6n, fn);
    const mdata = xaireStData(st);
    const [ok, eargs] = xaireEvalOps(edgeArgOps, env, mdata, vt);
    if ((ok === null)) {
      return [null, eargs];
    } else {
      const [ok2, nenv] = xaireBindParamsLoop(nth(2n, tblk), eargs, env, xaireStChkf(st), xaireStDgen(st), xaireStMem(st), (nth(1n, fn) + ":" + bname));
      if ((ok2 === null)) {
        return [null, nenv];
      } else {
        return [true, xaireStWithPc(st, fn, tblk, 0n, nenv)];
      }
    }
  }
}

/** Pops any stale `h.catch.enter` entries owned by frames deeper than the returning frame id. */
/** @param {XaaeAnyList} kstk @param {bigint} rfid @returns {XaaeAnyList} */
function xaireDropCatchesForFrame(kstk, rfid) {
  if ((kstk === null)) {
    return null;
  } else if ((nth(0n, head(kstk)) > rfid)) {
    return xaireDropCatchesForFrame(tail(kstk), rfid);
  } else {
    return kstk;
  }
}

/** Unwinds the arena stack down to a saved catch depth, marking all unwound arena generations dead. */
/** @param {XaaeArenaStack} astk @param {bigint} targetDepth @param {XaaeGenSet} dgen @returns {[XaaeArenaStack, XaaeGenSet]} */
function xaireUnwindArenasTo(astk, targetDepth, dgen) {
  if ((xaireListLen(astk) <= targetDepth)) {
    return cons(astk, dgen);
  } else {
    return xaireUnwindArenasTo(tail(astk), targetDepth, mapPut(dgen, head(head(astk)), true));
  }
}

/** Tail-recursive 56-bit polynomial hash loop used to synthesize non-aliasing pseudo-addresses. */
/** @param {string} s @param {bigint} i @param {bigint} n @param {bigint} h @returns {bigint} */
function xaireStrHash56Loop(s, i, n, h) {
  if ((i >= n)) {
    return (1n + al_mod(h, 72057594037927935n));
  } else {
    return xaireStrHash56Loop(s, al_wrap((i + 1n)), n, al_mod(((h * 131n) + (al_at(s, i) + 1n)), 72057594037927936n));
  }
}

/** Computes a deterministic nonzero 56-bit hash for `l.val.bits` and `l.sym.addr` synthetic pointers. */
/** @param {string} s @returns {bigint} */
function xaireStrHash56(s) {
  return xaireStrHash56Loop(s, 0n, al_len(s), 2166136261n);
}

/** Share boxed f64 arithmetic between AIR-H instructions and AIR-L runtime fallbacks. */
/** @param {string} op @param {number} a @param {number} b @param {XaaeArenaStack} astk */
function xaireBoxedF64Binop(op, a, b, astk) {
  return xaireWrapArena(((al_equal(op, "h.add") || al_equal(op, "rt_add2") || al_equal(op, "rt_b_add")) ? (a + b) : ((al_equal(op, "h.sub") || al_equal(op, "rt_sub2") || al_equal(op, "rt_b_sub")) ? (a - b) : ((al_equal(op, "h.mul") || al_equal(op, "rt_mul2") || al_equal(op, "rt_b_mul")) ? (a * b) : (a / b)))), astk);
}

/** Share the IEEE ordered comparisons admitted by the dynamic numeric operations. */
/** @param {string} op @param {number} a @param {number} b @returns {boolean} */
function xaireBoxedF64Cmp(op, a, b) {
  if ((al_equal(op, "h.lt") || al_equal(op, "rt_b_lt"))) {
    return al_bool((a < b));
  } else if ((al_equal(op, "h.gt") || al_equal(op, "rt_b_gt"))) {
    return al_bool((a > b));
  } else {
    return al_bool((a === b));
  }
}

/**
 * Map a later direct-fold step's slow path (`rt_add2_fold`, `rt_sub2_fold`, `rt_mul2_fold`) to its binary routine:
 * both trap on a mixed f64/non-f64 pair (only the native diagnostic text differs), so they share one implementation.
 */
/** @param {string} rname @returns {string} */
function xaireRtFoldBase(rname) {
  if (al_equal(rname, "rt_add2_fold")) {
    return "rt_add2";
  } else if (al_equal(rname, "rt_sub2_fold")) {
    return "rt_sub2";
  } else if (al_equal(rname, "rt_mul2_fold")) {
    return "rt_mul2";
  } else {
    return rname;
  }
}

/** Implements runtime numeric binary routines (`rt_add2`, `rt_b_add`, etc.) with BigInt arena wrapping and div0 traps. */
/** @param {string} rname @param {XaaeAnyList} vals @param {XaaeGenSet} dgen @param {XaaeArenaStack} astk @param {XaaeMemMap} mem */
function xaireRtNumBinop(rname, vals, dgen, astk, mem) {
  if ((!(xaireListLen(vals) === 2n))) {
    return [null, [sym("trap"), "arity", (rname + " expects 2 args")]];
  } else {
    const [ok1, a] = xaireDerefMem(nth(0n, vals), dgen, mem);
    if ((ok1 === null)) {
      return [null, a];
    } else {
      const [ok2, b] = xaireDerefMem(nth(1n, vals), dgen, mem);
      if ((ok2 === null)) {
        return [null, b];
      } else if ((numberp(a) && numberp(b))) {
        if (((al_equal(rname, "rt_div2") || al_equal(rname, "rt_mod2")) && (b === 0n))) {
          return [null, [sym("trap"), "div0", (rname + ": division by zero")]];
        } else {
          const r = ((al_equal(rname, "rt_add2") || al_equal(rname, "rt_b_add")) ? (a + b) : ((al_equal(rname, "rt_sub2") || al_equal(rname, "rt_b_sub")) ? (a - b) : ((al_equal(rname, "rt_mul2") || al_equal(rname, "rt_b_mul")) ? (a * b) : (al_equal(rname, "rt_div2") ? al_div(a, b) : al_mod(a, b)))));
          return [true, [(al_truthy(xaireFixnumP(r)) ? r : xaireWrapArena(r, astk))]];
        }
      } else if ((f64p(a) && f64p(b) && (!(al_equal(rname, "rt_mod2"))))) {
        return [true, [xaireBoxedF64Binop(rname, a, b, astk)]];
      } else {
        return [null, [sym("trap"), "type", (rname + " expects matching numbers")]];
      }
    }
  }
}

/** Implements runtime numeric comparisons (`rt_b_lt`..`rt_b_num_eq`) over matching integers or f64s. */
/** @param {string} rname @param {XaaeAnyList} vals @param {XaaeGenSet} dgen @param {XaaeMemMap} mem */
function xaireRtNumCmp(rname, vals, dgen, mem) {
  if ((!(xaireListLen(vals) === 2n))) {
    return [null, [sym("trap"), "arity", (rname + " expects 2 args")]];
  } else {
    const [ok1, a] = xaireDerefMem(nth(0n, vals), dgen, mem);
    if ((ok1 === null)) {
      return [null, a];
    } else {
      const [ok2, b] = xaireDerefMem(nth(1n, vals), dgen, mem);
      if ((ok2 === null)) {
        return [null, b];
      } else if ((numberp(a) && numberp(b))) {
        const res = (al_equal(rname, "rt_b_lt") ? al_bool((a < b)) : (al_equal(rname, "rt_b_le") ? al_bool((a <= b)) : (al_equal(rname, "rt_b_gt") ? al_bool((a > b)) : (al_equal(rname, "rt_b_ge") ? al_bool((a >= b)) : al_bool((a === b))))));
        return [true, [(al_truthy(res) ? true : null)]];
      } else if ((f64p(a) && f64p(b) && (!(al_equal(rname, "rt_b_le") || al_equal(rname, "rt_b_ge"))))) {
        return [true, [(al_truthy(xaireBoxedF64Cmp(rname, a, b)) ? true : null)]];
      } else {
        return [null, [sym("trap"), "type", (rname + " expects matching numbers")]];
      }
    }
  }
}

/** Dereferences and bounds-checks `(str/slice, i, j)` arguments for `rt_slice_chk` and `rt_str_range_*` routines. */
/** @param {unknown} sOp @param {unknown} iOp @param {unknown} jOp @param {XaaeGenSet} dgen @param {string} opname */
function xaireCheckStrRange(sOp, iOp, jOp, dgen, opname) {
  const [ok1, ds] = xaireDeref(sOp, dgen);
  if ((ok1 === null)) {
    return [null, ds];
  } else if ((!(stringp(ds) || al_truthy(slicep(ds))))) {
    return [null, [sym("trap"), "type", (opname + ": expected string or slice")]];
  } else {
    const s0 = (al_truthy(slicep(ds)) ? sliceToString(ds) : ds);
    const slen = al_len(s0);
    const [ok2, di] = xaireDeref(iOp, dgen);
    if ((ok2 === null)) {
      return [null, di];
    } else {
      const [ok3, dj] = xaireDeref(jOp, dgen);
      if ((ok3 === null)) {
        return [null, dj];
      } else if (((!al_truthy(xaireFixnumP(di))) ||
        (!al_truthy(xaireFixnumP(dj))) ||
        (di < 0n) ||
        (di > dj) ||
        (dj > slen))) {
        return [null, [sym("trap"), "bounds", (opname + ": range out of bounds")]];
      } else {
        return [true, [s0, di, dj]];
      }
    }
  }
}

/** Extracts total allocation byte size from the upper bits of an AIR-L heap object's header word. */
/** @param {unknown} addr @param {XaaeMemMap} mem */
function xaireHrefTotb(addr, mem) {
  const w = mem.get(addr);
  if (al_truthy(xaireTagHeadP(w, sym("wraw")))) {
    return al_div(nth(1n, w), 256n);
  } else if (numberp(w)) {
    return al_div(w, 256n);
  } else {
    return 0n;
  }
}

/** Reads all boxed `val` elements of a tag-5 heap vector href (header kind 104) into a host list. */
/** @param {XaaeMemMap} mem @param {unknown} addr @param {bigint} i @param {bigint} n @param {XaaeAnyList} acc @returns {XaaeAnyList} */
function xaireHrefVecToList(mem, addr, i, n, acc) {
  if ((i >= n)) {
    return reverse(acc);
  } else {
    return xaireHrefVecToList(mem, addr, al_wrap((i + 1n)), n, cons(xaireMemLoad(mem, (addr + 16n + (i * 8n)), "val"), acc));
  }
}

/** Unboxes an f64 from a host float, integer, tag-5 kind-216 heap f64 href, or tag-6 heap BigInt href. */
/** @param {unknown} v @param {XaaeGenSet} dgen @param {XaaeMemMap} mem */
function xaireRtUnboxF64(v, dgen, mem) {
  const [okd, dv] = xaireDeref(v, dgen);
  if ((okd === null)) {
    return [null, dv];
  } else if (f64p(dv)) {
    return [true, dv];
  } else if (numberp(dv)) {
    return [true, f64(dv)];
  } else if ((al_truthy(xaireTagHeadP(dv, sym("xaire-href"))) && (nth(2n, dv) === 5n))) {
    const hk = xaireHrefHdrKind(nth(1n, dv), mem);
    if ((numberp(hk) && (hk === 216n))) {
      return [true, xaireUnwrapF64(xaireMemLoad(mem, (nth(1n, dv) + 8n), "f64"))];
    } else {
      return [null, [sym("trap"), "type", "expected f64 or number"]];
    }
  } else if ((al_truthy(xaireTagHeadP(dv, sym("xaire-href"))) && (nth(2n, dv) === 6n))) {
    const iv = xaireHrefBigintVal(nth(1n, dv), mem);
    if (numberp(iv)) {
      const sign = xaireUnwrapInt(xaireMemLoad(mem, (nth(1n, dv) + 8n), "i64"));
      return [true, (((iv === 0n) && numberp(sign) && (sign < 0n)) ? xaireF64NegZero() : f64(iv))];
    } else {
      return [null, [sym("trap"), "type", "expected f64 or number"]];
    }
  } else {
    return [null, [sym("trap"), "type", "expected f64 or number"]];
  }
}

/** Dereferences an index argument and requires a 61-bit fixnum (or raw i64), rejecting BigInts and non-integers. */
/** @param {unknown} v @param {XaaeGenSet} dgen @param {string} opname */
function xaireReqFixnum(v, dgen, opname) {
  const [ok, dv] = xaireDeref(v, dgen);
  if ((ok === null)) {
    return [null, dv];
  } else if (al_truthy(xaireTagHeadP(dv, sym("xaire-i64")))) {
    return [true, nth(1n, dv)];
  } else if (al_truthy(xaireFixnumP(dv))) {
    return [true, dv];
  } else {
    return [null, [sym("trap"), "type", (opname + ": index must be fixnum")]];
  }
}

/** Evaluate string-find with the same index boundaries as the native runtime. */
/** @param {XaaeAnyList} vals @param {XaaeGenSet} dgen */
function xaireRtStringFind(vals, dgen) {
  if ((!(xaireListLen(vals) === 3n))) {
    return [null, [sym("trap"), "arity", "rt_b_string_find expects 3 args"]];
  } else {
    const [okh, hay] = xaireDeref(nth(0n, vals), dgen);
    if ((okh === null)) {
      return [null, hay];
    } else {
      const [okn, needle] = xaireDeref(nth(1n, vals), dgen);
      if ((okn === null)) {
        return [null, needle];
      } else if ((!(stringp(hay) && stringp(needle)))) {
        return [null, [sym("trap"), "type", "rt_b_string_find expects strings"]];
      } else {
        const [oki, start] = xaireReqFixnum(nth(2n, vals), dgen, "rt_b_string_find");
        if ((oki === null)) {
          return [null, start];
        } else if ((start > al_len(hay))) {
          return [true, [-1n]];
        } else {
          const from = ((start < 0n) ? 0n : start);
          return [true, [stringFind(hay, needle, from)]];
        }
      }
    }
  }
}

/** Wraps a negative string index by adding length and clamps the result into [0, slen] for `rt_b_substring`. */
/** @param {bigint} idx @param {bigint} slen @returns {bigint} */
function xaireClampStrIdx(idx, slen) {
  const i1 = ((idx < 0n) ? (idx + slen) : idx);
  if ((i1 < 0n)) {
    return 0n;
  } else if ((i1 > slen)) {
    return slen;
  } else {
    return i1;
  }
}

/** Tail-recursively indexes a list (host pairs or tag-1 hrefs) for `rt_b_nth`, returning nil past the end. */
/** @param {bigint} i @param {unknown} xs @param {XaaeGenSet} dgen @param {XaaeMemMap} mem */
function xaireRtNthLoop(i, xs, dgen, mem) {
  const [ok, dv] = xaireDerefMem(xs, dgen, mem);
  if ((ok === null)) {
    return [null, dv];
  } else if ((pairp(dv) && (!al_truthy(xaireRawP(dv))) && (!al_truthy(xaireSpecialValP(dv))))) {
    if ((i === 0n)) {
      return [true, [head(dv)]];
    } else {
      return xaireRtNthLoop((i - 1n), tail(dv), dgen, mem);
    }
  } else {
    return [true, [null]];
  }
}

/** Tail-recursively reverses a list (host pairs or tag-1 hrefs) stopping at any non-pair, matching `rt_b_reverse`. */
/** @param {unknown} xs @param {XaaeAnyList} acc @param {XaaeGenSet} dgen @param {XaaeMemMap} mem */
function xaireRtReverseLoop(xs, acc, dgen, mem) {
  const [ok, dv] = xaireDerefMem(xs, dgen, mem);
  if ((ok === null)) {
    return [null, dv];
  } else if ((pairp(dv) && (!al_truthy(xaireRawP(dv))) && (!al_truthy(xaireSpecialValP(dv))))) {
    return xaireRtReverseLoop(tail(dv), cons(head(dv), acc), dgen, mem);
  } else {
    return [true, acc];
  }
}

/** Converts an f64 to a signed 64-bit integer with exact IEEE-754 range checks matching `rt_b_f64_to_int`. */
/** @param {number} fv @param {XaaeArenaStack} astk */
function xaireRtF64ToInt(fv, astk) {
  const bits = xaireF64ToBits(fv);
  const absBits = al_mod(bits, xaireI64Half());
  if ((absBits >= 4890909195324358656n)) {
    if ((bits === 14114281232179134464n)) {
      return [true, [xaireWrapArena(xaireI64Min(), astk)]];
    } else {
      return [null, [sym("trap"), "overflow", "f64->int: value is NaN, infinite, or outside the 64-bit integer range"]];
    }
  } else {
    const iv = f64ToInt(fv);
    return [true, [(al_truthy(xaireFixnumP(iv)) ? iv : xaireWrapArena(iv, astk))]];
  }
}

/** Resolve packed-vector, slice and builder entries to the trusted host builtins and their arities. */
/** @param {string} rname */
function xairePackedRtSpec(rname) {
  switch (rname) {
    case "rt_b_i64_vec_from_list":
    {
      return cons(1n, i64VecFromList);
    }
    case "rt_b_i64_vec_make":
    {
      return cons(2n, i64VecMake);
    }
    case "rt_b_i64_vecp":
    {
      return cons(1n, i64Vecp);
    }
    case "rt_b_i64_vec_len":
    {
      return cons(1n, i64VecLen);
    }
    case "rt_b_i64_vec_ref":
    {
      return cons(2n, i64VecRef);
    }
    case "rt_b_i64_vec_set":
    case "rt_fbip_i64_vec_set":
    {
      return cons(3n, i64VecSet);
    }
    case "rt_b_i64_vec_sum":
    {
      return cons(1n, i64VecSum);
    }
    case "rt_b_f64_vec_from_list":
    {
      return cons(1n, f64VecFromList);
    }
    case "rt_b_f64_vecp":
    {
      return cons(1n, f64Vecp);
    }
    case "rt_b_f64_vec_len":
    {
      return cons(1n, f64VecLen);
    }
    case "rt_b_f64_vec_ref":
    {
      return cons(2n, f64VecRef);
    }
    case "rt_b_f64_vec_set":
    case "rt_fbip_f64_vec_set":
    {
      return cons(3n, f64VecSet);
    }
    case "rt_b_f64_vec_sum":
    {
      return cons(1n, f64VecSum);
    }
    case "rt_b_f64_vec_dot":
    {
      return cons(2n, f64VecDot);
    }
    case "rt_b_f64_vec_add":
    {
      return cons(2n, f64VecAdd);
    }
    case "rt_b_f64_vec_mul":
    {
      return cons(2n, f64VecMul);
    }
    case "rt_b_f64_vec_scale":
    {
      return cons(2n, f64VecScale);
    }
    case "rt_b_f64_vec_axpy":
    case "rt_fbip_f64_vec_axpy":
    {
      return cons(3n, f64VecAxpy);
    }
    case "rt_b_f32_vec_from_list":
    {
      return cons(1n, f32VecFromList);
    }
    case "rt_b_f32_vec_make":
    {
      return cons(2n, f32VecMake);
    }
    case "rt_b_f32_vecp":
    {
      return cons(1n, f32Vecp);
    }
    case "rt_b_f32_vec_len":
    {
      return cons(1n, f32VecLen);
    }
    case "rt_b_f32_vec_ref":
    {
      return cons(2n, f32VecRef);
    }
    case "rt_b_f32_vec_set":
    case "rt_fbip_f32_vec_set":
    {
      return cons(3n, f32VecSet);
    }
    case "rt_b_f32_vec_sum":
    {
      return cons(1n, f32VecSum);
    }
    case "rt_b_f32_vec_dot":
    {
      return cons(2n, f32VecDot);
    }
    case "rt_b_f32_vec_add":
    {
      return cons(2n, f32VecAdd);
    }
    case "rt_b_f32_vec_scale":
    {
      return cons(2n, f32VecScale);
    }
    case "rt_b_i32_vec_from_list":
    {
      return cons(1n, i32VecFromList);
    }
    case "rt_b_i32_vec_make":
    {
      return cons(2n, i32VecMake);
    }
    case "rt_b_i32_vecp":
    {
      return cons(1n, i32Vecp);
    }
    case "rt_b_i32_vec_len":
    {
      return cons(1n, i32VecLen);
    }
    case "rt_b_i32_vec_ref":
    {
      return cons(2n, i32VecRef);
    }
    case "rt_b_i32_vec_set":
    case "rt_fbip_i32_vec_set":
    {
      return cons(3n, i32VecSet);
    }
    case "rt_b_i32_vec_sum":
    {
      return cons(1n, i32VecSum);
    }
    case "rt_b_i32_vec_dot":
    {
      return cons(2n, i32VecDot);
    }
    case "rt_b_i32_vec_add":
    {
      return cons(2n, i32VecAdd);
    }
    case "rt_b_u8_vec_from_list":
    {
      return cons(1n, u8VecFromList);
    }
    case "rt_b_u8_vec_make":
    {
      return cons(2n, u8VecMake);
    }
    case "rt_b_u8_vecp":
    {
      return cons(1n, u8Vecp);
    }
    case "rt_b_u8_vec_len":
    {
      return cons(1n, u8VecLen);
    }
    case "rt_b_u8_vec_ref":
    {
      return cons(2n, u8VecRef);
    }
    case "rt_b_u8_vec_set":
    case "rt_fbip_u8_vec_set":
    {
      return cons(3n, u8VecSet);
    }
    case "rt_b_u8_vec_sum":
    {
      return cons(1n, u8VecSum);
    }
    case "rt_b_u8_vec_find":
    {
      return cons(3n, u8VecFind);
    }
    case "rt_b_slice":
    {
      return cons(3n, slice);
    }
    case "rt_b_slicep":
    {
      return cons(1n, slicep);
    }
    case "rt_b_slice_len":
    {
      return cons(1n, sliceLen);
    }
    case "rt_b_slice_ref":
    {
      return cons(2n, sliceRef);
    }
    case "rt_b_slice_to_string":
    {
      return cons(1n, sliceToString);
    }
    case "rt_b_slice_to_symbol":
    {
      return cons(1n, sliceToSymbol);
    }
    case "rt_b_slice_eq":
    {
      return cons(2n, sliceEq);
    }
    case "rt_b_strbuf_new":
    {
      return cons(1n, strbufNew);
    }
    case "rt_b_strbuf_len":
    {
      return cons(1n, strbufLen);
    }
    case "rt_b_strbuf_to_str":
    {
      return cons(1n, strbufToStr);
    }
    case "rt_b_strbuf_push_byte":
    case "rt_fbip_strbuf_push_byte":
    {
      return cons(2n, strbufPushByteBang);
    }
    case "rt_b_strbuf_push_str":
    case "rt_fbip_strbuf_push_str":
    {
      return cons(2n, strbufPushStrBang);
    }
    case "rt_b_strbuf_push_slice":
    case "rt_fbip_strbuf_push_slice":
    {
      return cons(4n, strbufPushSliceBang);
    }
    case "rt_b_strbuf_push_i64":
    case "rt_fbip_strbuf_push_i64":
    {
      return cons(2n, strbufPushI64Bang);
    }
    case "rt_b_strbuf_clear":
    case "rt_fbip_strbuf_clear":
    {
      return cons(1n, strbufClearBang);
    }
    default:
    {
      return null;
    }
  }
}

/** Check arena liveness before reifying a tag-1 heap cell or boxed lane from AIR-L memory. */
/** @param {unknown} x @param {XaaeGenSet} dgen @param {XaaeIntMap} agen @param {XaaeMemMap} mem */
function xairePackedDeref(x, dgen, agen, mem) {
  const [ok, dv] = xaireDerefLiveHref(x, dgen, agen);
  if ((ok === null)) {
    return [null, dv];
  } else {
    return xaireDerefMem(dv, dgen, mem);
  }
}

/** Dismantle the VM list spine first (including AIR-L heap pairs); never send VM wrappers to the host builtin. */
/** @param {unknown} xs @param {XaaeGenSet} dgen @param {XaaeIntMap} agen @param {XaaeMemMap} mem @param {XaaeAnyList} acc */
function xairePackedList(xs, dgen, agen, mem, acc) {
  const [ok, dv] = xairePackedDeref(xs, dgen, agen, mem);
  if ((ok === null)) {
    return [null, dv];
  } else if ((dv === null)) {
    return [true, reverse(acc)];
  } else if ((pairp(dv) && (!al_truthy(xaireRawP(dv))) && (!al_truthy(xaireSpecialValP(dv))))) {
    return xairePackedList(tail(dv), dgen, agen, mem, cons(head(dv), acc));
  } else {
    return [null, [sym("trap"), "pair", "Expected pair"]];
  }
}

/** Dereference argument values, reifying boxed f64 and preserving any VM arena-lifetime trap. */
/** @param {XaaeAnyList} xs @param {XaaeGenSet} dgen @param {XaaeIntMap} agen @param {XaaeMemMap} mem @param {XaaeAnyList} acc */
function xairePackedArgs(xs, dgen, agen, mem, acc) {
  if ((xs === null)) {
    return [true, reverse(acc)];
  } else {
    const [ok, dv] = xairePackedDeref(head(xs), dgen, agen, mem);
    if ((ok === null)) {
      return [null, dv];
    } else {
      return xairePackedArgs(tail(xs), dgen, agen, mem, cons(dv, acc));
    }
  }
}

/** Recover the native error type name for a virtual value passed to the host as a wrapper. */
// local
/** @param {unknown} v @param {XaaeMemMap} mem @returns {(string | null)} */
function xaireVirtualTypeName(v, mem) {
  if (al_truthy(xaireTagHeadP(v, sym("xaire-clo")))) {
    return "function";
  } else if (al_truthy(xaireTagHeadP(v, sym("xaire-struct")))) {
    if (al_equal(nth(1n, v), "vec")) {
      return "vec";
    } else {
      return "struct";
    }
  } else if ((al_truthy(xaireTagHeadP(v, sym("xaire-fut"))) ||
    al_truthy(xaireTagHeadP(v, sym("xaire-hamt-fallback"))))) {
    return "object";
  } else if (al_truthy(xaireTagHeadP(v, sym("xaire-href")))) {
    switch (nth(2n, v)) {
      case 1n:
      {
        return "pair";
      }
      case 2n:
      {
        return "string";
      }
      case 3n:
      {
        return "symbol";
      }
      case 4n:
      {
        return "function";
      }
      case 6n:
      {
        return "integer";
      }
      case 5n:
      {
        switch (xaireHrefHdrKind(nth(1n, v), mem)) {
          case 56n:
          {
            return "f64-vec";
          }
          case 72n:
          {
            return "pid";
          }
          case 88n:
          {
            return "f32-vec";
          }
          case 104n:
          {
            return "vec";
          }
          case 120n:
          case 152n:
          {
            return "struct";
          }
          case 136n:
          {
            return "i64-vec";
          }
          case 168n:
          {
            return "map";
          }
          case 184n:
          {
            return "i32-vec";
          }
          case 200n:
          {
            return "slice";
          }
          case 216n:
          {
            return "f64";
          }
          case 248n:
          {
            return "u8-vec";
          }
          default:
          {
            return "object";
          }
        }
      }
      default:
      {
        return "object";
      }
    }
  } else if (al_truthy(else_)) {
    return null;
  } else {
    return null;
  }
}

/** Run a checked host builtin and translate its native error into a catchable interpreter trap. */
/** @param {string} rname @param {XaaeAnyList} args @param {XaaeArenaStack} astk @param {XaaeMemMap} mem @caps !try */
function xairePackedApply(rname, f, args, astk, mem) {
  const r = xaTry(
    (() => {
      return f(...args);
    })
  );
  if (al_eq(al_vec_ref(r, 0n), sym("ok"))) {
    const v = al_vec_ref(r, 1n);
    return [true, [(((v === null) || symbolp(v) || al_truthy(xaireFixnumP(v))) ? v : xaireWrapArena(v, astk))]];
  } else {
    const raw = al_vec_ref(r, 1n);
    const n = (stringp(raw) ? al_len(raw) : 0n);
    const msg = (
      ((n > 0n) && (al_at(raw, al_wrap((n - 1n))) === 10n))
        ? al_sub(raw, 0n, al_wrap((n - 1n)))
        : raw
    );
    const kind = ((al_equal(msg, "Index out of bounds") ||
      (stringp(msg) &&
        (al_len(msg) >= 24n) &&
        al_equal(al_sub(msg, 0n, 24n), "Vector size out of range"))) ? "bounds" : (al_equal(msg, "Expected pair") ? "pair" : "type"));
    const strbufOp = al_or(stringEqAt(rname, 0n, "rt_b_strbuf_"), () => stringEqAt(rname, 0n, "rt_fbip_strbuf_"));
    const prefix = "strbuf: expected builder, got ";
    const virtualType = (
      (al_truthy(strbufOp) && stringp(msg) && al_truthy(stringEqAt(msg, 0n, prefix)))
        ? xaireVirtualTypeName(head(args), mem)
        : null
    );
    return [null, [
      sym("trap"),
      kind,
      (al_truthy(virtualType) ? (prefix + virtualType + "\n") : (al_truthy(strbufOp) ? raw : (al_truthy(else_) ? msg : null)))
    ]];
  }
}

/** Dispatch constructor and accessor calls through the same fallback for AIR-H, AIR-L and builtin closures. */
/** @param {string} rname @param {XaaeAnyList} vals @param {XaaeState} st @caps !try */
function xaireCallPackedRt(rname, spec, vals, st) {
  const argc = head(spec);
  const f = tail(spec);
  const dgen = xaireStDgen(st);
  const agen = xaireStAgen(st);
  const mem = xaireStMem(st);
  const astk = xaireStAstk(st);
  if ((!(xaireListLen(vals) === argc))) {
    return [null, [sym("trap"), "arity", (rname + " expects " + al_str(argc) + " args")]];
  } else if (((al_len(rname) >= 10n) &&
    al_equal(al_sub(rname, al_wrap((al_len(rname) - 10n)), al_len(rname)), "_from_list"))) {
    const [ok, xs] = xairePackedList(head(vals), dgen, agen, mem, null);
    if ((ok === null)) {
      return [null, xs];
    } else {
      const [ok2, elems] = xairePackedArgs(xs, dgen, agen, mem, null);
      if ((ok2 === null)) {
        return [null, elems];
      } else {
        return xairePackedApply(rname, f, [elems], astk, mem);
      }
    }
  } else {
    const [ok, args] = xairePackedArgs(vals, dgen, agen, mem, null);
    if ((ok === null)) {
      return [null, args];
    } else {
      return xairePackedApply(rname, f, args, astk, mem);
    }
  }
}

/** Recognize the same byte primitives from a direct runtime call or a first-class builtin closure. */
/** @param {string} key */
function xaireByteOp(key) {
  switch (key) {
    case "bytes-byte":
    case "rt_b_bytes_byte":
    {
      return ["rt_b_bytes_byte", 1n, sym("byte")];
    }
    case "bytes-u32":
    case "rt_b_bytes_u32":
    {
      return ["rt_b_bytes_u32", 1n, sym("u32")];
    }
    case "bytes-u64":
    case "rt_b_bytes_u64":
    {
      return ["rt_b_bytes_u64", 1n, sym("u64")];
    }
    case "bytes-concat":
    case "rt_b_bytes_concat":
    {
      return ["rt_b_bytes_concat", 1n, sym("concat")];
    }
    case "bytes-u32-at":
    case "rt_b_bytes_u32_at":
    {
      return ["rt_b_bytes_u32_at", 2n, sym("u32-at"), 4n];
    }
    case "bytes-u64-at":
    case "rt_b_bytes_u64_at":
    {
      return ["rt_b_bytes_u64_at", 2n, sym("u64-at"), 8n];
    }
    case "bytes-i64-at":
    case "rt_b_bytes_i64_at":
    {
      return ["rt_b_bytes_i64_at", 2n, sym("i64-at"), 8n];
    }
    case "bytes-patch-u32":
    case "rt_b_bytes_patch_u32":
    {
      return ["rt_b_bytes_patch_u32", 3n, sym("patch"), 4n];
    }
    case "bytes-skip-ws":
    case "rt_b_bytes_skip_ws":
    {
      return ["rt_b_bytes_skip_ws", 2n, sym("ws")];
    }
    case "bytes-scan-atom":
    case "rt_b_bytes_scan_atom":
    {
      return ["rt_b_bytes_scan_atom", 2n, sym("atom")];
    }
    case "bytes-find-byte":
    case "rt_b_bytes_find_byte":
    {
      return ["rt_b_bytes_find_byte", 3n, sym("find")];
    }
    case "bytes-find-byte-in":
    case "rt_b_bytes_find_byte_in":
    {
      return ["rt_b_bytes_find_byte_in", 4n, sym("find-in")];
    }
    case "bytes-find-json-special":
    case "rt_b_bytes_find_json_special":
    {
      return ["rt_b_bytes_find_json_special", 3n, sym("special")];
    }
    case "bytes-skip-json-ws":
    case "rt_b_bytes_skip_json_ws":
    {
      return ["rt_b_bytes_skip_json_ws", 3n, sym("json-ws")];
    }
    case "bytes-write-file":
    case "rt_b_bytes_write_file":
    {
      return ["rt_b_bytes_write_file", 3n, sym("write")];
    }
    default:
    {
      return null;
    }
  }
}

/** Resolve the interpreted cons spine and each arena-wrapped string before concatenating. */
/** @param {unknown} xs @param {XaaeGenSet} dgen @param {XaaeMemMap} mem @param {XaaeStrList} acc */
function xaireByteConcat(xs, dgen, mem, acc) {
  const [ok, rest] = xaireDerefMem(xs, dgen, mem);
  if ((ok === null)) {
    return [null, rest];
  } else if ((rest === null)) {
    return [true, bytesConcat(reverse(acc))];
  } else if (((!pairp(rest)) || al_truthy(xaireRawP(rest)) || al_truthy(xaireSpecialValP(rest)))) {
    return [null, [sym("trap"), "type", "Expected pair"]];
  } else {
    const [okItem, item] = xaireDerefMem(head(rest), dgen, mem);
    if ((okItem === null)) {
      return [null, item];
    } else if ((!stringp(item))) {
      return [null, [sym("trap"), "type", "Expected string"]];
    } else {
      return xaireByteConcat(tail(rest), dgen, mem, cons(item, acc));
    }
  }
}

/** Distinguish reader/patch range checks from scanner offsets (which clamp in the native primitive). */
/** @param {string} op @param {unknown} width @param {string} text @param {XaaeAnyList} args @param {XaaeGenSet} dgen @param {XaaeArenaStack} astk @param {XaaeMemMap} mem */
function xaireByteIndexed(op, width, text, args, dgen, astk, mem) {
  const [ok, i] = xaireDerefMem(head(args), dgen, mem);
  if ((ok === null)) {
    return [null, i];
  } else if (((!al_truthy(xaireFixnumP(i))) ||
    (al_truthy(width) && ((i < 0n) || ((i + width) > al_len(text)))))) {
    return [null, [sym("trap"), "bounds", "Index out of bounds"]];
  } else if (al_eq(op, sym("ws"))) {
    return [true, [bytesSkipWs(text, i)]];
  } else if (al_eq(op, sym("atom"))) {
    return [true, [bytesScanAtom(text, i)]];
  } else if (al_eq(op, sym("patch"))) {
    const [okValue, n] = xaireDerefMem(head(tail(args)), dgen, mem);
    if ((okValue === null)) {
      return [null, n];
    } else if ((!numberp(n))) {
      return [null, [sym("trap"), "type", "Expected integer"]];
    } else {
      return [true, [xaireWrapArena(bytesPatchU32(text, i, al_mod(n, 4294967296n)), astk)]];
    }
  } else if ((al_eq(op, sym("find-in")) || al_eq(op, sym("special")) || al_eq(op, sym("json-ws")))) {
    const [okEnd, end] = xaireDerefMem(head(tail(args)), dgen, mem);
    if ((okEnd === null)) {
      return [null, end];
    } else if ((!al_truthy(xaireFixnumP(end)))) {
      return [null, [sym("trap"), "bounds", "Index out of bounds"]];
    } else if (al_eq(op, sym("special"))) {
      return [true, [bytesFindJsonSpecial(text, i, end)]];
    } else if (al_eq(op, sym("json-ws"))) {
      return [true, [bytesSkipJsonWs(text, i, end)]];
    } else {
      const [okByte, n] = xaireDerefMem(nth(2n, args), dgen, mem);
      if ((okByte === null)) {
        return [null, n];
      } else if ((!al_truthy(xaireFixnumP(n)))) {
        return [null, [sym("trap"), "bounds", "Index out of bounds"]];
      } else {
        return [true, [bytesFindByteIn(text, i, end, n)]];
      }
    }
  } else if (al_eq(op, sym("find"))) {
    const [okByte, n] = xaireDerefMem(head(tail(args)), dgen, mem);
    if ((okByte === null)) {
      return [null, n];
    } else if ((!al_truthy(xaireFixnumP(n)))) {
      return [null, [sym("trap"), "bounds", "Index out of bounds"]];
    } else {
      return [true, [bytesFindByte(text, i, n)]];
    }
  } else {
    const n = (() => {
      switch (op) {
        case sym("u32-at"):
        {
          return bytesU32At(text, i);
        }
        case sym("u64-at"):
        {
          return bytesU64At(text, i);
        }
        default:
        {
          return bytesI64At(text, i);
        }
      }
    })();
    return [true, [(al_truthy(xaireFixnumP(n)) ? n : xaireWrapArena(n, astk))]];
  }
}

/** Interpret pure binary primitives without bypassing the interpreter's ban on host filesystem writes. */
/** @param {XaaeAnyList} spec @param {XaaeAnyList} args @param {XaaeState} st */
function xaireCallByteOp(spec, args, st) {
  const rname = head(spec);
  const arity = nth(1n, spec);
  const op = nth(2n, spec);
  const dgen = xaireStDgen(st);
  const mem = xaireStMem(st);
  const astk = xaireStAstk(st);
  if ((!(xaireListLen(args) === arity))) {
    return [null, [sym("trap"), "arity", (rname + " expects " + al_str(arity) + " args")]];
  } else if (al_eq(op, sym("write"))) {
    return [null, [sym("trap"), "cap", "bytes-write-file not permitted in interpreter"]];
  } else if (al_eq(op, sym("concat"))) {
    const [ok, text] = xaireByteConcat(head(args), dgen, mem, null);
    if ((ok === null)) {
      return [null, text];
    } else {
      return [true, [xaireWrapArena(text, astk)]];
    }
  } else if (al_eq(op, sym("find-in"))) {
    const [okByte, n] = xaireDerefMem(nth(3n, args), dgen, mem);
    if ((okByte === null)) {
      return [null, n];
    } else if ((!al_truthy(xaireFixnumP(n)))) {
      return [null, [sym("trap"), "bounds", "Index out of bounds"]];
    } else {
      const [ok, v] = xaireDerefMem(head(args), dgen, mem);
      if ((ok === null)) {
        return [null, v];
      } else if ((!stringp(v))) {
        return [null, [sym("trap"), "type", "Expected string"]];
      } else {
        return xaireByteIndexed(op, nth(3n, spec), v, tail(args), dgen, astk, mem);
      }
    }
  } else {
    const [ok, v] = xaireDerefMem(head(args), dgen, mem);
    if ((ok === null)) {
      return [null, v];
    } else if ((arity === 1n)) {
      if ((!numberp(v))) {
        return [null, [sym("trap"), "type", "Expected integer"]];
      } else {
        const text = (() => {
          switch (op) {
            case sym("byte"):
            {
              return bytesByte(al_mod(v, 256n));
            }
            case sym("u32"):
            {
              return bytesU32(al_mod(v, 4294967296n));
            }
            default:
            {
              return bytesU64(al_mod(v, 18446744073709551616n));
            }
          }
        })();
        return [true, [(al_eq(op, sym("byte")) ? text : xaireWrapArena(text, astk))]];
      }
    } else if ((!stringp(v))) {
      return [null, [sym("trap"), "type", "Expected string"]];
    } else {
      return xaireByteIndexed(op, nth(3n, spec), v, tail(args), dgen, astk, mem);
    }
  }
}

/** Reads a runtime operand without following references past the lifetime of their arena. */
/** @param {unknown} v @param {XaaeGenSet} dgen @param {XaaeIntMap} agen */
function xaireDerefLiveHref(v, dgen, agen) {
  const [ok, dv] = xaireDeref(v, dgen);
  if ((al_truthy(ok) && al_truthy(xaireTagHeadP(dv, sym("xaire-href"))))) {
    const [okl, res] = xaireCheckAddrLive(nth(1n, dv), dgen, agen);
    if (al_truthy(okl)) {
      return [true, dv];
    } else {
      return [null, res];
    }
  } else {
    return [ok, dv];
  }
}

/** Recognizes a user pair after shallow dereferencing (including AIR-L heap cons cells). */
/** @param {unknown} v @returns {boolean} */
function xaireRtPairP(v) {
  return (
    pairp(v) &&
    (al_bool((!al_truthy(xaireRawP(v)))) && al_bool((!al_truthy(xaireSpecialValP(v)))))
  );
}

/** Checks for a byte match using boxed source arguments and the public runtime errors. */
/** @param {XaaeAnyList} vals @param {XaaeGenSet} dgen @param {XaaeMemMap} mem */
function xaireRtStringEqAt(vals, dgen, mem) {
  if ((!(xaireListLen(vals) === 3n))) {
    return [null, [sym("trap"), "arity", "rt_b_string_eq_at expects 3 args"]];
  } else {
    const [ok1, s] = xaireDerefMem(nth(0n, vals), dgen, mem);
    if ((ok1 === null)) {
      return [null, s];
    } else {
      const [ok2, i] = xaireDerefMem(nth(1n, vals), dgen, mem);
      if ((ok2 === null)) {
        return [null, i];
      } else {
        const [ok3, pat] = xaireDerefMem(nth(2n, vals), dgen, mem);
        if ((ok3 === null)) {
          return [null, pat];
        } else if (((!stringp(s)) || (!stringp(pat)))) {
          return [null, [sym("trap"), "type", "Expected string\n"]];
        } else if ((!numberp(i))) {
          return [null, [sym("trap"), "type", "Expected integer\n"]];
        } else {
          return [true, [(al_truthy(xaireFixnumP(i)) ? ((i >= 0n) ? stringEqAt(s, i, pat) : null) : null)]];
        }
      }
    }
  }
}

/** Validates each cons cell and string independently, retaining the original first element for singleton joins. */
/** @param {string} sep @param {XaaeGenSet} dgen @param {XaaeMemMap} mem @param {XaaeArenaStack} astk @param {XaaeStrList} rev */
function xaireRtJoinLoop(xs, sep, dgen, mem, astk, first, rev) {
  const [ok, v] = xaireDerefMem(xs, dgen, mem);
  if ((ok === null)) {
    return [null, v];
  } else if ((v === null)) {
    return [true, [((rev === null) ? "" : ((tail(rev) === null) ? first : xaireWrapArena(stringJoin(reverse(rev), sep), astk)))]];
  } else if ((!al_truthy(xaireRtPairP(v)))) {
    return [null, [sym("trap"), "type", "Expected pair\n"]];
  } else {
    const [oks, s] = xaireDeref(head(v), dgen);
    if ((oks === null)) {
      return [null, s];
    } else if ((!stringp(s))) {
      return [null, [sym("trap"), "type", "Expected string\n"]];
    } else {
      return xaireRtJoinLoop(tail(v), sep, dgen, mem, astk, ((rev === null) ? head(v) : first), cons(s, rev));
    }
  }
}

/** Validates separator and list elements for `rt_b_string_join` (both direct calls and closures). */
/** @param {XaaeAnyList} vals @param {XaaeGenSet} dgen @param {XaaeMemMap} mem @param {XaaeArenaStack} astk */
function xaireRtStringJoin(vals, dgen, mem, astk) {
  if ((!(xaireListLen(vals) === 2n))) {
    return [null, [sym("trap"), "arity", "rt_b_string_join expects 2 args"]];
  } else {
    const [ok, sep] = xaireDeref(nth(1n, vals), dgen);
    if ((ok === null)) {
      return [null, sep];
    } else if ((!stringp(sep))) {
      return [null, [sym("trap"), "type", "Expected string\n"]];
    } else {
      return xaireRtJoinLoop(head(vals), sep, dgen, mem, astk, null, null);
    }
  }
}

/** Dispatches boxed sequence operations (`len`, `at`, `elt`), delegating packed vectors and slices to `xaire-call-packed-rt`. */
/** @param {string} rname @param {XaaeAnyList} vals @param {XaaeGenSet} dgen @param {XaaeMemMap} mem @param {XaaeState} st @caps !try */
function xaireRtSequence(rname, vals, dgen, mem, st) {
  const lenP = al_equal(rname, "rt_b_len");
  const eltP = al_equal(rname, "rt_b_elt");
  const n = (al_truthy(lenP) ? 1n : 2n);
  if ((!(xaireListLen(vals) === n))) {
    return [null, [sym("trap"), "arity", (rname + " expects " + al_str(n) + " args")]];
  } else {
    const [ok, v] = xaireDerefLiveHref(head(vals), dgen, xaireStAgen(st));
    if ((ok === null)) {
      return [null, v];
    } else {
      const href = xaireTagHeadP(v, sym("xaire-href"));
      const addr = (al_truthy(href) ? nth(1n, v) : 0n);
      const hk = (
        (al_truthy(href) && (nth(2n, v) === 5n) && (!(mem === null)))
          ? xaireHrefHdrKind(addr, mem)
          : null
      );
      const hkm = (numberp(hk) ? hk : -1n);
      const vecLike = (
        vecp(v)
          ? true
          : al_or(
            xaireTagHeadP(v, sym("xaire-struct")),
            () => (al_bool((hkm === 104n)) || (al_bool((hkm === 120n)) || al_bool((hkm === 152n))))
          )
      );
      const listLike = (
        (v === null)
          ? true
          : al_or(xaireRtPairP(v), () => (al_truthy(href) ? al_bool((nth(2n, v) === 1n)) : null))
      );
      if (al_truthy(lenP)) {
        if (stringp(v)) {
          return [true, [al_len(v)]];
        } else if (al_truthy(slicep(v))) {
          return [true, [al_len(v)]];
        } else if (mapp(v)) {
          return [true, [xaireMapCount(v)]];
        } else if ((hkm === 168n)) {
          return xaireCallRt("rt_b_map_len", vals, st);
        } else if (((hkm === 56n) || (hkm === 88n) || (hkm === 136n) || (hkm === 184n) || (hkm === 248n))) {
          return [true, [xaireUnwrapInt(xaireMemLoad(mem, (addr + 8n), "i64"))]];
        } else if ((hkm === 200n)) {
          return [true, [xaireUnwrapInt(xaireMemLoad(mem, (addr + 24n), "i64"))]];
        } else if (Array.isArray(v)) {
          return [true, [al_len(v)]];
        } else if ((v instanceof Int32Array)) {
          return [true, [al_len(v)]];
        } else if ((v instanceof Uint8Array)) {
          return [true, [al_len(v)]];
        } else if ((v instanceof Float64Array)) {
          return [true, [al_len(v)]];
        } else if ((v instanceof Float32Array)) {
          return [true, [al_len(v)]];
        } else if (al_truthy(vecLike)) {
          return xaireCallRt("rt_b_vec_len", vals, st);
        } else if (al_truthy(listLike)) {
          return xaireRtListLength(v, dgen, mem, 0n);
        } else {
          return [null, [
            sym("trap"),
            "type",
            ("len expects str, vec, map, slice, or list, got " + xaireRtTypeName(v, mem) + "\n")
          ]];
        }
      } else if (stringp(v)) {
        return xaireCallRt((al_truthy(eltP) ? "rt_b_string_ref" : "rt_b_char_code_at"), vals, st);
      } else if (al_truthy(vecLike)) {
        return xaireCallRt("rt_b_vec_ref", vals, st);
      } else if (((!al_truthy(eltP)) && al_truthy(slicep(v)))) {
        return xaireCallRt("rt_b_slice_ref", vals, st);
      } else if (((!al_truthy(eltP)) && Array.isArray(v))) {
        return xaireCallRt("rt_b_i64_vec_ref", vals, st);
      } else if (((!al_truthy(eltP)) && (v instanceof Float64Array))) {
        return xaireCallRt("rt_b_f64_vec_ref", vals, st);
      } else if (((!al_truthy(eltP)) && (v instanceof Float32Array))) {
        return xaireCallRt("rt_b_f32_vec_ref", vals, st);
      } else if (((!al_truthy(eltP)) && (v instanceof Int32Array))) {
        return xaireCallRt("rt_b_i32_vec_ref", vals, st);
      } else if (((!al_truthy(eltP)) && (v instanceof Uint8Array))) {
        return xaireCallRt("rt_b_u8_vec_ref", vals, st);
      } else if ((al_truthy(listLike) || al_truthy(eltP))) {
        return xaireCallRt("rt_b_nth", [nth(1n, vals), v], st);
      } else {
        return [null, [
          sym("trap"),
          "type",
          ("at expects str, list, vec, typed vec, or slice, got " + xaireRtTypeName(v, mem) + "\n")
        ]];
      }
    }
  }
}

/** Names boxed values (including AIR-L heap f64, BigInt, and map hrefs) in polymorphic collection diagnostics. */
/** @param {unknown} v @param {XaaeMemMap} mem @returns {string} */
function xaireRtTypeName(v, mem) {
  if (numberp(v)) {
    return "integer";
  } else if (f64p(v)) {
    return "f64";
  } else if (symbolp(v)) {
    return "symbol";
  } else if (mapp(v)) {
    return "map";
  } else if (al_truthy(strbufp(v))) {
    return "strbuf";
  } else if (al_truthy(xaireTagHeadP(v, sym("xaire-clo")))) {
    return "function";
  } else if (al_truthy(xaireTagHeadP(v, sym("xaire-href")))) {
    const tg = nth(2n, v);
    if ((tg === 6n)) {
      return "integer";
    } else if ((tg === 4n)) {
      return "function";
    } else if (((tg === 5n) && (!(mem === null)))) {
      const hk = xaireHrefHdrKind(nth(1n, v), mem);
      if (al_equal(hk, 216n)) {
        return "f64";
      } else if (al_equal(hk, 168n)) {
        return "map";
      } else if (al_equal(hk, 208n)) {
        return "strbuf";
      } else {
        return "object";
      }
    } else {
      return "object";
    }
  } else {
    return "object";
  }
}

/** Reads either field without losing access to virtual heap-backed pairs. */
/** @param {boolean} carP @param {XaaeGenSet} dgen @param {XaaeMemMap} mem */
function xaireRtPairField(v, carP, dgen, mem) {
  const [ok, p] = xaireDerefMem(v, dgen, mem);
  if ((ok === null)) {
    return [null, p];
  } else if ((p === null)) {
    return [true, null];
  } else if ((!al_truthy(xaireRtPairP(p)))) {
    return [null, [sym("trap"), "type", "Expected pair\n"]];
  } else {
    return [true, (al_truthy(carP) ? head(p) : tail(p))];
  }
}

/** Implements pair accessors for both runtime calls and first-class closures. */
/** @param {string} rname @param {XaaeAnyList} vals @param {XaaeGenSet} dgen @param {XaaeMemMap} mem */
function xaireRtAccessor(rname, vals, dgen, mem) {
  if ((!(xaireListLen(vals) === 1n))) {
    return [null, [sym("trap"), "arity", (rname + " expects 1 arg")]];
  } else {
    const [ok, v] = xaireRtPairField(head(vals), (al_equal(rname, "rt_b_car") || (al_equal(rname, "rt_b_caar") || al_equal(rname, "rt_b_cdar"))), dgen, mem);
    if ((ok === null)) {
      return [null, v];
    } else if ((al_equal(rname, "rt_b_car") || al_equal(rname, "rt_b_cdr"))) {
      return [true, [v]];
    } else {
      const [ok2, w] = xaireRtPairField(v, (al_equal(rname, "rt_b_caar") || al_equal(rname, "rt_b_cadr")), dgen, mem);
      if (al_truthy(ok2)) {
        return [true, [w]];
      } else {
        return [null, w];
      }
    }
  }
}

/** Finds a member tail or association entry without copying it, preserving object identity. */
/** @param {boolean} assocP @param {XaaeGenSet} dgen @param {XaaeMemMap} mem */
function xaireRtListSearch(needle, xs, assocP, dgen, mem) {
  const [ok, v] = xaireDerefMem(xs, dgen, mem);
  if ((ok === null)) {
    return [null, v];
  } else if ((!al_truthy(xaireRtPairP(v)))) {
    return [true, [null]];
  } else {
    const [oke, entry] = (al_truthy(assocP) ? xaireDerefMem(head(v), dgen, mem) : [true, null]);
    if ((oke === null)) {
      return [null, entry];
    } else if ((al_truthy(assocP) && (!al_truthy(xaireRtPairP(entry))))) {
      return xaireRtListSearch(needle, tail(v), assocP, dgen, mem);
    } else {
      const [okm, hit] = xaireDeepEqualWl([cons(needle, (al_truthy(assocP) ? head(entry) : head(v)))], dgen, mem);
      if ((okm === null)) {
        return [null, hit];
      } else if (al_truthy(hit)) {
        return [true, [(al_truthy(assocP) ? head(v) : xs)]];
      } else {
        return xaireRtListSearch(needle, tail(v), assocP, dgen, mem);
      }
    }
  }
}

/** Moves a reversed prefix onto an arbitrary (possibly dotted) list tail. */
/** @param {XaaeAnyList} rev */
function xaireRtAppendPrefix(rev, tail_2) {
  if ((rev === null)) {
    return tail_2;
  } else {
    return xaireRtAppendPrefix(tail(rev), cons(head(rev), tail_2));
  }
}

/** Copies the cons prefixes of each argument except the final tail, which may be any value. */
/** @param {XaaeAnyList} rest @param {XaaeAnyList} rev @param {XaaeGenSet} dgen @param {XaaeMemMap} mem @param {XaaeArenaStack} astk */
function xaireRtAppendLoop(cur, rest, rev, dgen, mem, astk) {
  if ((rest === null)) {
    return [true, [((rev === null) ? cur : xaireWrapArena(xaireRtAppendPrefix(rev, cur), astk))]];
  } else {
    const [ok, v] = xaireDerefMem(cur, dgen, mem);
    if ((ok === null)) {
      return [null, v];
    } else if (al_truthy(xaireRtPairP(v))) {
      return xaireRtAppendLoop(tail(v), rest, cons(head(v), rev), dgen, mem, astk);
    } else {
      return xaireRtAppendLoop(head(rest), tail(rest), rev, dgen, mem, astk);
    }
  }
}

/** Applies the pure collection calls whose result can be represented as a host map or list. */
/** @param {string} rname @param {XaaeAnyList} vals @param {XaaeGenSet} dgen @param {XaaeIntMap} agen @param {XaaeMemMap} mem @param {XaaeArenaStack} astk */
function xaireRtMapOp(rname, vals, dgen, agen, mem, astk) {
  const keysP = al_equal(rname, "rt_b_map_keys");
  const pairsP = al_equal(rname, "rt_b_map_from_pairs");
  const mergeP = al_equal(rname, "rt_b_map_merge");
  const n = ((al_truthy(keysP) || al_truthy(pairsP)) ? 1n : 2n);
  if ((!(xaireListLen(vals) === n))) {
    return [null, [sym("trap"), "arity", (rname + " expects " + al_str(n) + " args")]];
  } else if (al_truthy(pairsP)) {
    return xaireRtMapPairs(head(vals), new Map(), dgen, agen, mem, astk);
  } else {
    const [ok, m] = xaireDerefMem(head(vals), dgen, mem);
    if ((ok === null)) {
      return [null, m];
    } else if ((!mapp(m))) {
      return [null, [sym("trap"), "type", "Expected map\n"]];
    } else if (al_truthy(keysP)) {
      return [true, [xaireWrapArena(xaireMapOrigKeys(m), astk)]];
    } else {
      const [ok2, k] = xaireDerefMem(nth(1n, vals), dgen, mem);
      if ((ok2 === null)) {
        return [null, k];
      } else if (al_truthy(mergeP)) {
        if ((!mapp(k))) {
          return [null, [sym("trap"), "type", "Expected map\n"]];
        } else {
          return [true, [xaireWrapArena(xaireMapMerge(m, k), astk)]];
        }
      } else {
        const [ok3, err] = xaireCheckNoDeadWl([nth(1n, vals)], dgen, agen);
        if (al_truthy(ok3)) {
          return [true, [xaireWrapArena(mapDel(m, xaireMapKey(k, mem)), astk)]];
        } else {
          return [null, err];
        }
      }
    }
  }
}

/** Builds the map in source order so the last occurrence of each key wins. */
/** @param {XaaeEnvMap} m @param {XaaeGenSet} dgen @param {XaaeIntMap} agen @param {XaaeMemMap} mem @param {XaaeArenaStack} astk */
function xaireRtMapPairs(xs, m, dgen, agen, mem, astk) {
  const [ok, v] = xaireDerefMem(xs, dgen, mem);
  if ((ok === null)) {
    return [null, v];
  } else if ((!al_truthy(xaireRtPairP(v)))) {
    return [true, [xaireWrapArena(m, astk)]];
  } else {
    const [oke, entry] = xaireDerefMem(head(v), dgen, mem);
    if ((oke === null)) {
      return [null, entry];
    } else if ((!al_truthy(xaireRtPairP(entry)))) {
      return [null, [sym("trap"), "type", "Expected pair\n"]];
    } else {
      const [okc, err] = xaireCheckNoDeadWl([head(entry)], dgen, agen);
      if ((okc === null)) {
        return [null, err];
      } else {
        const [okk, key] = xaireDerefMem(head(entry), dgen, mem);
        if (al_truthy(okk)) {
          return xaireRtMapPairs(tail(v), xaireMapPutKey(m, key, tail(entry), mem), dgen, agen, mem, astk);
        } else {
          return [null, key];
        }
      }
    }
  }
}

/** Host closure sentinel substituted for VM closures during format-sexp/format-program so nested functions print as #<fn>. */
function xaireFmtFnSentinel(x) {
  return x;
}

/** Unforgeable private closure tag marking pre-formatted opaque AIR-L heap values (e.g. kind-168 maps of any length). */
function xaireFmtRawTag(x) {
  return cons(x, null);
}

/** Formats non-structural tag-5 AIR-L heap objects (#<map:N>, packed vecs, pid, future, or #<obj>) in O(1). */
/** @param {unknown} addr @param {bigint} hk @param {XaaeMemMap} mem @returns {string} */
function xaireHrefOpaqueSexp(addr, hk, mem) {
  if ((hk === 168n)) {
    const mlen = xaireUnwrapInt(xaireMemLoad(mem, (addr + 8n), "i64"));
    if ((numberp(mlen) && (mlen >= 0n))) {
      return ("#<map:" + (numberToString(mlen) + ">"));
    } else {
      return "#<obj>";
    }
  } else if (((hk === 136n) || (hk === 56n) || (hk === 88n) || (hk === 184n) || (hk === 248n))) {
    const vlen = xaireUnwrapInt(xaireMemLoad(mem, (addr + 8n), "i64"));
    const pfx = ((hk === 136n) ? "#<i64-vec:" : ((hk === 56n) ? "#<f64-vec:" : ((hk === 88n) ? "#<f32-vec:" : ((hk === 184n) ? "#<i32-vec:" : "#<u8-vec:"))));
    if ((numberp(vlen) && (vlen >= 0n))) {
      return (pfx + (numberToString(vlen) + ">"));
    } else {
      return "#<obj>";
    }
  } else if ((hk === 176n)) {
    return "#<future>";
  } else if ((hk === 72n)) {
    const pv = xaireUnwrapInt(xaireMemLoad(mem, (addr + 8n), "i64"));
    if (numberp(pv)) {
      const u = xaireUwrap(pv, 64n);
      const hi = al_div(u, 4294967296n);
      const lo = al_mod(u, 4294967296n);
      return ("#<pid:" + (numberToString(hi) + ("." + (numberToString(lo) + ">"))));
    } else {
      return "#<obj>";
    }
  } else {
    return "#<obj>";
  }
}

/**
 * Walks a cons spine (host pairs or tag-1 heap hrefs) while checking arena liveness at each link.
 * Returns (values ok elems-in-order dotted-tail), with dotted-tail nil for proper lists.
 */
/** @param {unknown} cur @param {XaaeMemMap} mem @param {XaaeGenSet} dgen @param {XaaeIntMap} agen @param {XaaeAnyList} revAcc */
function xaireReifyCollectSpine(cur, mem, dgen, agen, revAcc) {
  const [ok, dv] = xaireDerefLiveHref(cur, dgen, agen);
  if ((ok === null)) {
    return [null, dv, null];
  } else if ((dv === null)) {
    return [true, reverse(revAcc), null];
  } else if ((al_truthy(xaireTagHeadP(dv, sym("xaire-href"))) && (nth(2n, dv) === 1n) && (!(mem === null)))) {
    const addr = nth(1n, dv);
    return xaireReifyCollectSpine(xaireMemLoad(mem, (addr + 16n), "val"), mem, dgen, agen, cons(xaireMemLoad(mem, (addr + 8n), "val"), revAcc));
  } else if (al_truthy(xaireRtPairP(dv))) {
    return xaireReifyCollectSpine(tail(dv), mem, dgen, agen, cons(head(dv), revAcc));
  } else {
    return [true, reverse(revAcc), dv];
  }
}

/**
 * Explicit-stack iterative state machine reifying VM wrappers, closures, and AIR-L heap values at arbitrary depth.
 * Returns (values ok reified-val has-raw-p) without host-stack recursion.
 */
/** @param {string} mode @param {unknown} v @param {XaaeAnyList} stk @param {boolean} hasRaw @param {XaaeMemMap} mem @param {XaaeGenSet} dgen @param {XaaeIntMap} agen */
function xaireReifySexpLoop(mode, v, stk, hasRaw, mem, dgen, agen) {
  if (al_eq(mode, sym("enter"))) {
    const [ok, dv] = xaireDerefLiveHref(v, dgen, agen);
    if ((ok === null)) {
      return [null, dv, null];
    } else if (al_truthy(xaireTagHeadP(dv, sym("xaire-clo")))) {
      const [okc, err] = xaireCheckNoDeadWl(nth(2n, dv), dgen, agen);
      if ((okc === null)) {
        return [null, err, null];
      } else {
        return xaireReifySexpLoop(sym("ret"), xaireFmtFnSentinel, stk, hasRaw, mem, dgen, agen);
      }
    } else if (al_truthy(xaireTagHeadP(dv, sym("xaire-fut")))) {
      const [okc, err] = xaireCheckNoDeadWl([nth(1n, dv)], dgen, agen);
      if ((okc === null)) {
        return [null, err, null];
      } else {
        return xaireReifySexpLoop(sym("ret"), cons(xaireFmtRawTag, "#<future>"), stk, true, mem, dgen, agen);
      }
    } else if (al_truthy(xaireTagHeadP(dv, sym("xaire-struct")))) {
      const sk = nth(1n, dv);
      if ((al_equal(sk, "vec") || al_equal(sk, "raw-f64-struct") || al_equal(sk, "raw-i64-struct"))) {
        const items = nth(2n, dv);
        if ((items === null)) {
          return xaireReifySexpLoop(sym("ret"), [], stk, hasRaw, mem, dgen, agen);
        } else {
          return xaireReifySexpLoop(sym("enter"), head(items), cons([sym("vec-items"), tail(items), null], stk), hasRaw, mem, dgen, agen);
        }
      } else {
        return xaireReifySexpLoop(sym("ret"), cons(xaireFmtRawTag, "#<obj>"), stk, true, mem, dgen, agen);
      }
    } else if (al_truthy(xaireTagHeadP(dv, sym("xaire-href")))) {
      const addr = nth(1n, dv);
      const htag = nth(2n, dv);
      if (((htag === 1n) && (!(mem === null)))) {
        const [oks, elems, tail_2] = xaireReifyCollectSpine(dv, mem, dgen, agen, null);
        if ((oks === null)) {
          return [null, elems, null];
        } else {
          return xaireReifySexpLoop(sym("enter"), head(elems), cons([sym("list-elems"), tail(elems), null, al_bool((!(tail_2 === null))), tail_2], stk), hasRaw, mem, dgen, agen);
        }
      } else if ((htag === 4n)) {
        return xaireReifySexpLoop(sym("ret"), xaireFmtFnSentinel, stk, hasRaw, mem, dgen, agen);
      } else if (((htag === 5n) && (!(mem === null)))) {
        const hk = xaireHrefHdrKind(addr, mem);
        if ((numberp(hk) && (hk === 104n))) {
          const vlen = xaireUnwrapInt(xaireMemLoad(mem, (addr + 8n), "i64"));
          if ((numberp(vlen) && (vlen >= 0n))) {
            const items = xaireHrefVecToList(mem, addr, 0n, vlen, null);
            if ((items === null)) {
              return xaireReifySexpLoop(sym("ret"), [], stk, hasRaw, mem, dgen, agen);
            } else {
              return xaireReifySexpLoop(sym("enter"), head(items), cons([sym("vec-items"), tail(items), null], stk), hasRaw, mem, dgen, agen);
            }
          } else {
            return xaireReifySexpLoop(sym("ret"), cons(xaireFmtRawTag, "#<obj>"), stk, true, mem, dgen, agen);
          }
        } else if ((numberp(hk) && ((hk === 120n) || (hk === 152n)))) {
          const totb = xaireHrefTotb(addr, mem);
          if ((totb >= 16n)) {
            const fs = xaireHrefRawStructFields(mem, addr, 16n, totb, al_bool((hk === 120n)), null);
            return xaireReifySexpLoop(sym("enter"), xaireMemLoad(mem, (addr + 8n), "val"), cons([sym("raw-struct"), fs], stk), hasRaw, mem, dgen, agen);
          } else {
            return xaireReifySexpLoop(sym("ret"), cons(xaireFmtRawTag, "#<obj>"), stk, true, mem, dgen, agen);
          }
        } else if ((numberp(hk) && (hk === 216n))) {
          return xaireReifySexpLoop(sym("ret"), xaireUnwrapF64(xaireMemLoad(mem, (addr + 8n), "f64")), stk, hasRaw, mem, dgen, agen);
        } else if (numberp(hk)) {
          return xaireReifySexpLoop(sym("ret"), cons(xaireFmtRawTag, xaireHrefOpaqueSexp(addr, hk, mem)), stk, true, mem, dgen, agen);
        } else {
          return xaireReifySexpLoop(sym("ret"), cons(xaireFmtRawTag, "#<obj>"), stk, true, mem, dgen, agen);
        }
      } else if (((htag === 6n) && (!(mem === null)))) {
        const iv = xaireHrefBigintVal(addr, mem);
        if (numberp(iv)) {
          return xaireReifySexpLoop(sym("ret"), iv, stk, hasRaw, mem, dgen, agen);
        } else {
          return xaireReifySexpLoop(sym("ret"), cons(xaireFmtRawTag, "#<obj>"), stk, true, mem, dgen, agen);
        }
      } else {
        return xaireReifySexpLoop(sym("ret"), cons(xaireFmtRawTag, "#<obj>"), stk, true, mem, dgen, agen);
      }
    } else if (al_truthy(xaireRtPairP(dv))) {
      const [oks, elems, tail_2] = xaireReifyCollectSpine(dv, mem, dgen, agen, null);
      if ((oks === null)) {
        return [null, elems, null];
      } else {
        return xaireReifySexpLoop(sym("enter"), head(elems), cons([sym("list-elems"), tail(elems), null, al_bool((!(tail_2 === null))), tail_2], stk), hasRaw, mem, dgen, agen);
      }
    } else if (vecp(dv)) {
      const items = xaireVecToList(dv);
      if ((items === null)) {
        return xaireReifySexpLoop(sym("ret"), [], stk, hasRaw, mem, dgen, agen);
      } else {
        return xaireReifySexpLoop(sym("enter"), head(items), cons([sym("vec-items"), tail(items), null], stk), hasRaw, mem, dgen, agen);
      }
    } else if (mapp(dv)) {
      const [okm, err] = xaireCheckNoDeadWl([dv], dgen, agen);
      if ((okm === null)) {
        return [null, err, null];
      } else {
        return xaireReifySexpLoop(sym("ret"), xaireMapPlain(dv), stk, hasRaw, mem, dgen, agen);
      }
    } else {
      return xaireReifySexpLoop(sym("ret"), dv, stk, hasRaw, mem, dgen, agen);
    }
  } else if ((stk === null)) {
    return [true, v, hasRaw];
  } else {
    const fr = head(stk);
    const rest = tail(stk);
    const ftag = head(fr);
    if (al_eq(ftag, sym("vec-items"))) {
      const rem = nth(1n, fr);
      const ndone = cons(v, nth(2n, fr));
      if ((rem === null)) {
        return xaireReifySexpLoop(sym("ret"), xaireListToVec(reverse(ndone)), rest, hasRaw, mem, dgen, agen);
      } else {
        return xaireReifySexpLoop(sym("enter"), head(rem), cons([sym("vec-items"), tail(rem), ndone], rest), hasRaw, mem, dgen, agen);
      }
    } else if (al_eq(ftag, sym("raw-struct"))) {
      return xaireReifySexpLoop(sym("ret"), xaireListToVec(cons(v, nth(1n, fr))), rest, hasRaw, mem, dgen, agen);
    } else if (al_eq(ftag, sym("list-elems"))) {
      const rem = nth(1n, fr);
      const ndone = cons(v, nth(2n, fr));
      const hasTail = nth(3n, fr);
      const rawTail = nth(4n, fr);
      if ((!(rem === null))) {
        return xaireReifySexpLoop(sym("enter"), head(rem), cons([sym("list-elems"), tail(rem), ndone, hasTail, rawTail], rest), hasRaw, mem, dgen, agen);
      } else if (al_truthy(hasTail)) {
        return xaireReifySexpLoop(sym("enter"), rawTail, cons([sym("list-tail"), ndone], rest), hasRaw, mem, dgen, agen);
      } else {
        return xaireReifySexpLoop(sym("ret"), reverse(ndone), rest, hasRaw, mem, dgen, agen);
      }
    } else {
      return xaireReifySexpLoop(sym("ret"), xaireRtAppendPrefix(nth(1n, fr), v), rest, hasRaw, mem, dgen, agen);
    }
  }
}

/** Reifies VM wrappers, nested closures, and AIR-L heap objects iteratively for S-expression and program formatting. */
/** @param {unknown} v @param {XaaeMemMap} mem @param {XaaeGenSet} dgen @param {XaaeIntMap} agen */
function xaireReifySexpVal(v, mem, dgen, agen) {
  return xaireReifySexpLoop(sym("enter"), v, null, null, mem, dgen, agen);
}

/** Collects elements along a reified cons spine while stopping before any opaque `(xaire-fmt-raw-tag . text)` tail. */
/** @param {unknown} p @param {XaaeAnyList} acc @returns {[XaaeAnyList, unknown]} */
function xaireCollectReifiedPair(p, acc) {
  if ((pairp(p) && (!(al_eq(head(p), xaireFmtRawTag))))) {
    return xaireCollectReifiedPair(tail(p), cons(head(p), acc));
  } else {
    return cons(acc, p);
  }
}

/** Verifies that a reified host value is a nil-terminated proper list without treating raw-tag cells as pairs. */
/** @param {unknown} xs @returns {boolean} */
function xaireReifyProperListP(xs) {
  if ((xs === null)) {
    return true;
  } else if ((pairp(xs) && (!(al_eq(head(xs), xaireFmtRawTag))))) {
    return xaireReifyProperListP(tail(xs));
  } else {
    return null;
  }
}

/** Explicit-stack formatter matching native `format-sexp` at arbitrary nesting depth, including opaque AIR-L heap tags. */
/** @param {XaaeFmtStk} stk @param {XaaeStrList} out @returns {string} */
function xaireFormatSexpLoop(stk, out) {
  if ((stk === null)) {
    return bytesConcat(reverse(out));
  } else {
    const top = head(stk);
    const rem = tail(stk);
    const tag = head(top);
    const item = tail(top);
    if ((tag === 0n)) {
      return xaireFormatSexpLoop(rem, cons(item, out));
    } else if ((pairp(item) && al_eq(head(item), xaireFmtRawTag))) {
      return xaireFormatSexpLoop(rem, cons(tail(item), out));
    } else if (pairp(item)) {
      const col = xaireCollectReifiedPair(item, null);
      return xaireFormatSexpLoop(xairePushSepItems(reverse(head(col)), (
        (tail(col) === null)
          ? cons(cons(0n, ")"), rem)
          : cons(cons(0n, " . "), cons(cons(1n, tail(col)), cons(cons(0n, ")"), rem)))
      )), cons("(", out));
    } else if (vecp(item)) {
      const es = xaireVecToList(item);
      return xaireFormatSexpLoop(xairePushSepItems(es, cons(cons(0n, ")"), rem)), cons("#(", out));
    } else {
      return xaireFormatSexpLoop(rem, cons(formatSexp(item), out));
    }
  }
}

/** Formats a reified value into its canonical native S-expression string representation. */
/** @param {unknown} rv @returns {string} */
function xaireFormatSexpReified(rv) {
  return xaireFormatSexpLoop([cons(1n, rv)], null);
}

/** Picks a lowercase alphanumeric prefix absent from `flat` so placeholder symbols cannot collide with program text. */
/** @param {string} flat @param {string} pfx @returns {string} */
function xaireFreshRawPrefix(flat, pfx) {
  if ((stringFind(flat, pfx, 0n) < 0n)) {
    return pfx;
  } else {
    return xaireFreshRawPrefix(flat, (pfx + "x"));
  }
}

/** Replaces all occurrences of `needle` in `s` with `rep` tail-recursively. */
/** @param {string} s @param {string} needle @param {string} rep @param {bigint} pos @param {XaaeStrList} acc @returns {string} */
function xaireStrReplaceLoop(s, needle, rep, pos, acc) {
  const hit = stringFind(s, needle, pos);
  if ((hit < 0n)) {
    return bytesConcat(reverse(cons(al_sub(s, pos, al_len(s)), acc)));
  } else {
    return xaireStrReplaceLoop(s, needle, rep, (hit + al_len(needle)), cons(rep, cons(al_sub(s, pos, hit), acc)));
  }
}

/** Substitutes recorded `(placeholder . raw-text)` pairs back into formatted program output. */
/** @param {string} text @param {XaaePairList<string, string>} subs @returns {string} */
function xaireApplyRawSubs(text, subs) {
  if ((subs === null)) {
    return text;
  } else {
    const pr = head(subs);
    return xaireApplyRawSubs(xaireStrReplaceLoop(text, head(pr), tail(pr), 0n, null), tail(subs));
  }
}

/** Iteratively replaces `(xaire-fmt-raw-tag . text)` leaves with collision-free lowercase symbols for `format-program`. */
/** @param {string} mode @param {unknown} v @param {XaaeAnyList} stk @param {string} pfx @param {bigint} idx @param {XaaePairList<string, string>} subs */
function xaireSubstRawLoop(mode, v, stk, pfx, idx, subs) {
  if (al_eq(mode, sym("enter"))) {
    if ((pairp(v) && al_eq(head(v), xaireFmtRawTag))) {
      const tok = (pfx + (numberToString(idx) + "z"));
      return xaireSubstRawLoop(sym("ret"), stringToSymbol(tok), stk, pfx, al_wrap((idx + 1n)), cons(cons(tok, tail(v)), subs));
    } else if (pairp(v)) {
      const col = xaireCollectReifiedPair(v, null);
      const elems = reverse(head(col));
      const tail_2 = tail(col);
      return xaireSubstRawLoop(sym("enter"), head(elems), cons([sym("list-elems"), tail(elems), null, al_bool((!(tail_2 === null))), tail_2], stk), pfx, idx, subs);
    } else if (vecp(v)) {
      const items = xaireVecToList(v);
      if ((items === null)) {
        return xaireSubstRawLoop(sym("ret"), [], stk, pfx, idx, subs);
      } else {
        return xaireSubstRawLoop(sym("enter"), head(items), cons([sym("vec-items"), tail(items), null], stk), pfx, idx, subs);
      }
    } else {
      return xaireSubstRawLoop(sym("ret"), v, stk, pfx, idx, subs);
    }
  } else if ((stk === null)) {
    return [v, subs];
  } else {
    const fr = head(stk);
    const rest = tail(stk);
    const ftag = head(fr);
    if (al_eq(ftag, sym("vec-items"))) {
      const rem = nth(1n, fr);
      const ndone = cons(v, nth(2n, fr));
      if ((rem === null)) {
        return xaireSubstRawLoop(sym("ret"), xaireListToVec(reverse(ndone)), rest, pfx, idx, subs);
      } else {
        return xaireSubstRawLoop(sym("enter"), head(rem), cons([sym("vec-items"), tail(rem), ndone], rest), pfx, idx, subs);
      }
    } else if (al_eq(ftag, sym("list-elems"))) {
      const rem = nth(1n, fr);
      const ndone = cons(v, nth(2n, fr));
      const hasTail = nth(3n, fr);
      const rawTail = nth(4n, fr);
      if ((!(rem === null))) {
        return xaireSubstRawLoop(sym("enter"), head(rem), cons([sym("list-elems"), tail(rem), ndone, hasTail, rawTail], rest), pfx, idx, subs);
      } else if (al_truthy(hasTail)) {
        return xaireSubstRawLoop(sym("enter"), rawTail, cons([sym("list-tail"), ndone], rest), pfx, idx, subs);
      } else {
        return xaireSubstRawLoop(sym("ret"), reverse(ndone), rest, pfx, idx, subs);
      }
    } else {
      return xaireSubstRawLoop(sym("ret"), xaireRtAppendPrefix(nth(1n, fr), v), rest, pfx, idx, subs);
    }
  }
}

/** Formats a reified proper list of forms via host `format-program`, preserving any opaque AIR-L heap summaries. */
/** @param {unknown} rv @param {boolean} hasRaw @returns {string} */
function xaireFormatProgramReified(rv, hasRaw) {
  if ((hasRaw === null)) {
    return formatProgram(rv);
  } else {
    const pfx = xaireFreshRawPrefix(xaireFormatSexpReified(rv), "xairerawtok");
    const [clean, subs] = xaireSubstRawLoop(sym("enter"), rv, null, pfx, 0n, null);
    return xaireApplyRawSubs(formatProgram(clean), subs);
  }
}

/** Runs public conversion, reader, and digest builtins on dereferenced arguments with source-style traps. */
/** @param {string} rname @param {XaaeAnyList} vals @param {XaaeGenSet} dgen @param {XaaeIntMap} agen @param {XaaeMemMap} mem @param {XaaeArenaStack} astk */
function xaireRtTextOp(rname, vals, dgen, agen, mem, astk) {
  const hmacP = al_equal(rname, "rt_b_hmac_sha256");
  const n = (al_truthy(hmacP) ? 2n : 1n);
  const op = head(vals);
  if ((!(xaireListLen(vals) === n))) {
    return [null, [sym("trap"), "arity", (rname + " expects " + al_str(n) + " args")]];
  } else {
    const [okl, lv] = xaireDerefLiveHref(op, dgen, agen);
    if ((okl === null)) {
      return [null, lv];
    } else {
      const [ok, v] = xaireDerefMem(lv, dgen, mem);
      if ((ok === null)) {
        return [null, v];
      } else if (al_equal(rname, "rt_b_number_to_string")) {
        if (numberp(v)) {
          return [true, [xaireWrapArena(numberToString(v), astk)]];
        } else {
          return [null, [sym("trap"), "type", "Expected integer\n"]];
        }
      } else if (al_equal(rname, "rt_b_symbol_to_string")) {
        if (((v === null) || symbolp(v))) {
          return [true, [((v === null) ? "nil" : symbolToString(v))]];
        } else {
          return [null, [sym("trap"), "type", "Runtime type error\n"]];
        }
      } else if ((al_equal(rname, "rt_b_str") && stringp(v))) {
        return [true, [op]];
      } else if ((al_equal(rname, "rt_b_str") &&
        (numberp(v) || f64p(v) || al_truthy(slicep(v)) || (v === null) || symbolp(v)))) {
        return [true, [xaireWrapArena(al_str(v), astk)]];
      } else if ((al_equal(rname, "rt_b_format_sexp") ||
        al_equal(rname, "rt_b_str") ||
        al_equal(rname, "rt_b_format_program"))) {
        const [okc, err] = xaireCheckNoDeadWl([op], dgen, agen);
        if ((okc === null)) {
          return [null, err];
        } else {
          const [okr, rv, hasRaw] = xaireReifySexpVal(op, mem, dgen, agen);
          if ((okr === null)) {
            return [null, rv];
          } else if (al_equal(rname, "rt_b_format_program")) {
            if (al_truthy(xaireReifyProperListP(rv))) {
              return [true, [xaireWrapArena(xaireFormatProgramReified(rv, hasRaw), astk)]];
            } else {
              return [null, [sym("trap"), "type", "Expected pair\n"]];
            }
          } else {
            return [true, [xaireWrapArena(xaireFormatSexpReified(rv), astk)]];
          }
        }
      } else if ((!stringp(v))) {
        return [null, [sym("trap"), "type", "Expected string\n"]];
      } else if (al_equal(rname, "rt_b_parse_lisp")) {
        const r = xaireSafeParseLisp(v);
        if (al_truthy(xaireErrP(r))) {
          return [null, [sym("trap"), "user", tail(r)]];
        } else {
          return [true, [xaireWrapArena(tail(r), astk)]];
        }
      } else if (al_truthy(hmacP)) {
        const [ok2, s] = xaireDerefMem(nth(1n, vals), dgen, mem);
        if ((ok2 === null)) {
          return [null, s];
        } else if ((!stringp(s))) {
          return [null, [sym("trap"), "type", "Expected string\n"]];
        } else {
          return [true, [xaireWrapArena(hmacSha256(v, s), astk)]];
        }
      } else {
        return [true, [xaireWrapArena(sha256(v), astk)]];
      }
    }
  }
}

/** Uses the host fixnum operations after checking source-level arity and operand types. */
/** @param {string} op @param {XaaeAnyList} vals @param {XaaeGenSet} dgen */
function xaireRtFx(op, vals, dgen) {
  const n = xaireListLen(vals);
  const unary = (al_bool((n === 1n)) && al_equal(op, "fx-"));
  if ((!(al_truthy(unary) || (n === 2n)))) {
    return [null, [sym("trap"), "arity", "Arity mismatch\n"]];
  } else {
    const [ok, vs] = xaireDerefList(vals, dgen, null);
    if ((ok === null)) {
      return [null, vs];
    } else {
      const a = (al_truthy(unary) ? 0n : head(vs));
      const b = (al_truthy(unary) ? head(vs) : nth(1n, vs));
      if ((!(al_truthy(xaireFixnumP(a)) && al_truthy(xaireFixnumP(b))))) {
        return [null, [sym("trap"), "type", "Expected integer\n"]];
      } else if (((b === 0n) && (al_equal(op, "fx/") || al_equal(op, "fxmod")))) {
        return [null, [sym("trap"), "div0", "Division by zero\n"]];
      } else {
        return [true, [(al_equal(op, "fx+") ? al_wrap((a + b)) : (al_equal(op, "fx-") ? al_wrap((a - b)) : (al_equal(op, "fx*") ? al_wrap((a * b)) : (al_equal(op, "fx/") ? al_wrap(al_div(a, b)) : (al_equal(op, "fxmod") ? al_mod(a, b) : (al_equal(op, "fx<") ? al_bool((a < b)) : (al_equal(op, "fx>") ? al_bool((a > b)) : (al_equal(op, "fx<=") ? al_bool((a <= b)) : (al_equal(op, "fx>=") ? al_bool((a >= b)) : (al_equal(op, "fx=") ? al_bool((a === b)) : (al_equal(op, "fxand") ? (a & b) : (al_equal(op, "fxor") ? (a | b) : (al_equal(op, "fxxor") ? (a ^ b) : (al_equal(op, "fxshl") ? al_wrap((a << (b & 63n))) : (a >> (b & 63n))))))))))))))))]];
      }
    }
  }
}

/** Maps each fixnum runtime entry point to its source-level builtin name. */
/** @param {string} rname */
function xaireRtFxName(rname) {
  if (al_equal(rname, "rt_b_fx_add")) {
    return "fx+";
  } else if ((al_equal(rname, "rt_b_fx_sub") || al_equal(rname, "rt_b_fx_sub_v"))) {
    return "fx-";
  } else if (al_equal(rname, "rt_b_fx_mul")) {
    return "fx*";
  } else if (al_equal(rname, "rt_b_fx_div")) {
    return "fx/";
  } else if (al_equal(rname, "rt_b_fx_mod")) {
    return "fxmod";
  } else if (al_equal(rname, "rt_b_fx_lt")) {
    return "fx<";
  } else if (al_equal(rname, "rt_b_fx_gt")) {
    return "fx>";
  } else if (al_equal(rname, "rt_b_fx_le")) {
    return "fx<=";
  } else if (al_equal(rname, "rt_b_fx_ge")) {
    return "fx>=";
  } else if (al_equal(rname, "rt_b_fx_eq")) {
    return "fx=";
  } else if (al_equal(rname, "rt_b_fxand")) {
    return "fxand";
  } else if (al_equal(rname, "rt_b_fxor")) {
    return "fxor";
  } else if (al_equal(rname, "rt_b_fxxor")) {
    return "fxxor";
  } else if (al_equal(rname, "rt_b_fxshl")) {
    return "fxshl";
  } else if (al_equal(rname, "rt_b_fxshr")) {
    return "fxshr";
  } else {
    return null;
  }
}

/** Runtime routine fallback for call.rt / tailcall.rt */
/** @param {string} rname @param {XaaeAnyList} vals @param {XaaeState} st @caps !try */
function xaireCallRt(rname, vals, st) {
  const astk = xaireStAstk(st);
  const dgen = xaireStDgen(st);
  const agen = xaireStAgen(st);
  const mem = xaireStMem(st);
  if ((al_equal(rname, "rt_b_car") ||
    al_equal(rname, "rt_b_cdr") ||
    al_equal(rname, "rt_b_caar") ||
    al_equal(rname, "rt_b_cadr") ||
    al_equal(rname, "rt_b_cdar") ||
    al_equal(rname, "rt_b_cddr"))) {
    return xaireRtAccessor(rname, vals, dgen, mem);
  } else if ((al_equal(rname, "rt_b_len") || al_equal(rname, "rt_b_at") || al_equal(rname, "rt_b_elt"))) {
    return xaireRtSequence(rname, vals, dgen, mem, st);
  } else if ((al_equal(rname, "rt_b_member") || al_equal(rname, "rt_b_assoc"))) {
    if ((xaireListLen(vals) === 2n)) {
      return xaireRtListSearch(head(vals), nth(1n, vals), al_equal(rname, "rt_b_assoc"), dgen, mem);
    } else {
      return [null, [sym("trap"), "arity", (rname + " expects 2 args")]];
    }
  } else if (al_equal(rname, "rt_b_append")) {
    return xaireRtAppendLoop(head(vals), tail(vals), null, dgen, mem, astk);
  } else if ((al_equal(rname, "rt_b_map_keys") ||
    al_equal(rname, "rt_b_map_del") ||
    al_equal(rname, "rt_b_map_from_pairs") ||
    al_equal(rname, "rt_b_map_merge"))) {
    return xaireRtMapOp(rname, vals, dgen, agen, mem, astk);
  } else if ((al_equal(rname, "rt_b_str") ||
    al_equal(rname, "rt_b_number_to_string") ||
    al_equal(rname, "rt_b_symbol_to_string") ||
    al_equal(rname, "rt_b_format_sexp") ||
    al_equal(rname, "rt_b_format_program") ||
    al_equal(rname, "rt_b_parse_lisp") ||
    al_equal(rname, "rt_b_sha256") ||
    al_equal(rname, "rt_b_hmac_sha256"))) {
    return xaireRtTextOp(rname, vals, dgen, agen, mem, astk);
  } else if (al_equal(rname, "rt_b_future")) {
    if ((xaireListLen(vals) === 1n)) {
      const [okd, dc] = xaireDeref(nth(0n, vals), dgen);
      if ((okd === null)) {
        return [null, dc];
      } else if ((!(al_truthy(xaireTagHeadP(dc, sym("xaire-clo")))))) {
        return [null, [sym("trap"), "type", "rt_b_future expects closure"]];
      } else {
        return [true, [xaireWrapArena(xaireMkFut(nth(0n, vals)), astk)]];
      }
    } else {
      return [null, [sym("trap"), "arity", "rt_b_future expects 1 arg"]];
    }
  } else if ((al_equal(rname, "rt_b_futurep") || al_equal(rname, "rt_b_strbufp"))) {
    if ((xaireListLen(vals) === 1n)) {
      const kind = (al_equal(rname, "rt_b_strbufp") ? "strbuf" : "future");
      const [okk, res] = xaireValIsKindP(head(vals), kind, dgen, mem);
      if ((okk === null)) {
        return [null, res];
      } else {
        return [true, [(al_truthy(res) ? true : null)]];
      }
    } else {
      return [null, [sym("trap"), "arity", (rname + " expects 1 arg")]];
    }
  } else if ((al_equal(rname, "rt_cons_slow") || al_equal(rname, "rt_b_cons"))) {
    if ((xaireListLen(vals) === 2n)) {
      return [true, [xaireWrapArena(cons(nth(0n, vals), nth(1n, vals)), astk)]];
    } else {
      return [null, [sym("trap"), "arity", (rname + " expects 2 args")]];
    }
  } else if (al_equal(rname, "rt_f64_box")) {
    if ((xaireListLen(vals) === 1n)) {
      const fv = xaireUnwrapF64(nth(0n, vals));
      if (f64p(fv)) {
        return [true, [xaireWrapArena(fv, astk)]];
      } else {
        return [null, [sym("trap"), "type", "rt_f64_box expects f64"]];
      }
    } else {
      return [null, [sym("trap"), "arity", "rt_f64_box expects 1 arg"]];
    }
  } else if (al_equal(rname, "rt_f64_unbox")) {
    if ((xaireListLen(vals) === 1n)) {
      const [okf, fv] = xaireRtUnboxF64(nth(0n, vals), dgen, mem);
      if ((okf === null)) {
        return [null, fv];
      } else {
        return [true, [xaireMkF64(fv)]];
      }
    } else {
      return [null, [sym("trap"), "arity", "rt_f64_unbox expects 1 arg"]];
    }
  } else if ((al_equal(rname, "rt_val_to_i64") || al_equal(rname, "rt_val_to_raw_i64"))) {
    if ((xaireListLen(vals) === 1n)) {
      const [okd, dv] = xaireDerefMem(nth(0n, vals), dgen, mem);
      if ((okd === null)) {
        return [null, dv];
      } else if ((!numberp(dv))) {
        return [null, [sym("trap"), "type", (rname + " expects integer")]];
      } else if (((dv < -9223372036854775808n) || (dv > 9223372036854775807n))) {
        return [null, [
          sym("trap"),
          "overflow",
          (
            al_equal(rname, "rt_val_to_raw_i64")
              ? "i64 overflow: value is outside the 64-bit raw i64 range (-9223372036854775808 to 9223372036854775807)"
              : "rt_val_to_i64 integer out of i64 range"
          )
        ]];
      } else {
        return [true, [xaireMkI64(dv)]];
      }
    } else {
      return [null, [sym("trap"), "arity", (rname + " expects 1 arg")]];
    }
  } else if (al_equal(rname, "rt_i64_to_val")) {
    if ((xaireListLen(vals) === 1n)) {
      const iv = xaireUnwrapInt(nth(0n, vals));
      if (numberp(iv)) {
        return [true, [(al_truthy(xaireFixnumP(iv)) ? iv : xaireWrapArena(iv, astk))]];
      } else {
        return [null, [sym("trap"), "type", "rt_i64_to_val expects i64"]];
      }
    } else {
      return [null, [sym("trap"), "arity", "rt_i64_to_val expects 1 arg"]];
    }
  } else if (al_equal(rname, "rt_w1d_in_nursery")) {
    if ((xaireListLen(vals) === 1n)) {
      return [true, [xaireMkI64(0n)]];
    } else {
      return [null, [sym("trap"), "arity", "rt_w1d_in_nursery expects 1 arg"]];
    }
  } else if (al_truthy(stringEqAt(rname, 0n, "rt_b_fx"))) {
    const op = xaireRtFxName(rname);
    if ((op === null)) {
      return [null, [sym("trap"), "user", ("unknown runtime routine: " + rname)]];
    } else {
      return xaireRtFx(op, vals, dgen);
    }
  } else if ((al_equal(rname, "rt_b_f64_add") ||
    al_equal(rname, "rt_b_f64_sub") ||
    al_equal(rname, "rt_b_f64_mul") ||
    al_equal(rname, "rt_b_f64_div"))) {
    if ((xaireListLen(vals) === 2n)) {
      const [ok1, fa] = xaireRtUnboxF64(nth(0n, vals), dgen, mem);
      if ((ok1 === null)) {
        return [null, fa];
      } else {
        const [ok2, fb] = xaireRtUnboxF64(nth(1n, vals), dgen, mem);
        if ((ok2 === null)) {
          return [null, fb];
        } else {
          const r = (al_equal(rname, "rt_b_f64_add") ? (fa + fb) : (al_equal(rname, "rt_b_f64_sub") ? (fa - fb) : (al_equal(rname, "rt_b_f64_mul") ? (fa * fb) : (fa / fb))));
          return [true, [xaireWrapArena(r, astk)]];
        }
      }
    } else {
      return [null, [sym("trap"), "arity", (rname + " expects 2 args")]];
    }
  } else if (al_equal(rname, "rt_b_f64_sqrt")) {
    if ((xaireListLen(vals) === 1n)) {
      const [ok1, fa] = xaireRtUnboxF64(nth(0n, vals), dgen, mem);
      if ((ok1 === null)) {
        return [null, fa];
      } else {
        return [true, [xaireWrapArena(f64sqrt(fa), astk)]];
      }
    } else {
      return [null, [sym("trap"), "arity", "rt_b_f64_sqrt expects 1 arg"]];
    }
  } else if ((al_equal(rname, "rt_b_f64_lt") ||
    al_equal(rname, "rt_b_f64_gt") ||
    al_equal(rname, "rt_b_f64_eq"))) {
    if ((xaireListLen(vals) === 2n)) {
      const [ok1, fa] = xaireRtUnboxF64(nth(0n, vals), dgen, mem);
      if ((ok1 === null)) {
        return [null, fa];
      } else {
        const [ok2, fb] = xaireRtUnboxF64(nth(1n, vals), dgen, mem);
        if ((ok2 === null)) {
          return [null, fb];
        } else {
          const res = (al_equal(rname, "rt_b_f64_lt") ? al_bool((fa < fb)) : (al_equal(rname, "rt_b_f64_gt") ? al_bool((fa > fb)) : al_bool((fa === fb))));
          return [true, [(al_truthy(res) ? true : null)]];
        }
      }
    } else {
      return [null, [sym("trap"), "arity", (rname + " expects 2 args")]];
    }
  } else if ((al_equal(rname, "rt_add2") ||
    al_equal(rname, "rt_sub2") ||
    al_equal(rname, "rt_mul2") ||
    al_equal(rname, "rt_div2") ||
    al_equal(rname, "rt_mod2") ||
    al_equal(rname, "rt_b_add") ||
    al_equal(rname, "rt_b_sub") ||
    al_equal(rname, "rt_b_mul"))) {
    return xaireRtNumBinop(rname, vals, dgen, astk, mem);
  } else if ((al_equal(rname, "rt_add2_fold") ||
    al_equal(rname, "rt_sub2_fold") ||
    al_equal(rname, "rt_mul2_fold"))) {
    return xaireRtNumBinop(xaireRtFoldBase(rname), vals, dgen, astk, mem);
  } else if ((al_equal(rname, "rt_b_lt") ||
    al_equal(rname, "rt_b_le") ||
    al_equal(rname, "rt_b_gt") ||
    al_equal(rname, "rt_b_ge") ||
    al_equal(rname, "rt_b_num_eq"))) {
    return xaireRtNumCmp(rname, vals, dgen, mem);
  } else if (al_equal(rname, "rt_b_equal")) {
    if ((xaireListLen(vals) === 2n)) {
      const [oke, eqr] = xaireDeepEqualWl([cons(nth(0n, vals), nth(1n, vals))], dgen, mem);
      if ((oke === null)) {
        return [null, eqr];
      } else {
        return [true, [(al_truthy(eqr) ? true : null)]];
      }
    } else {
      return [null, [sym("trap"), "arity", "rt_b_equal expects 2 args"]];
    }
  } else if (al_equal(rname, "rt_b_numberp")) {
    if ((xaireListLen(vals) === 1n)) {
      const [okd, dv] = xaireDerefMem(nth(0n, vals), dgen, mem);
      if ((okd === null)) {
        return [null, dv];
      } else if (al_truthy(xaireRawP(dv))) {
        return [true, [null]];
      } else {
        return [true, [(numberp(dv) ? true : null)]];
      }
    } else {
      return [null, [sym("trap"), "arity", "rt_b_numberp expects 1 arg"]];
    }
  } else if (al_equal(rname, "rt_b_vec")) {
    return [true, [xaireWrapArena(xaireListToVec(vals), astk)]];
  } else if ((al_equal(rname, "rt_b_vec_len") || al_equal(rname, "rt_b_length"))) {
    if ((xaireListLen(vals) === 1n)) {
      const [okd, dv] = xaireDerefMem(nth(0n, vals), dgen, mem);
      const isLength = al_equal(rname, "rt_b_length");
      const isHeapVec = (
        al_truthy(okd)
          ? (al_truthy(xaireTagHeadP(dv, sym("xaire-href"))) ? al_bool((nth(2n, dv) === 5n)) : null)
          : null
      );
      const addr = (al_truthy(isHeapVec) ? nth(1n, dv) : 0n);
      const hk = (al_truthy(isHeapVec) ? xaireHrefHdrKind(addr, mem) : null);
      if ((okd === null)) {
        return [null, dv];
      } else if (vecp(dv)) {
        return [true, [al_len(dv)]];
      } else if (al_truthy(xaireTagHeadP(dv, sym("xaire-struct")))) {
        return [true, [xaireListLen(nth(2n, dv))]];
      } else if (al_equal(hk, 104n)) {
        return [true, [xaireUnwrapInt(xaireMemLoad(mem, (addr + 8n), "i64"))]];
      } else if ((al_equal(hk, 120n) || al_equal(hk, 152n))) {
        return [true, [al_div((xaireHrefTotb(addr, mem) - 8n), 8n)]];
      } else if ((al_truthy(isLength) && stringp(dv))) {
        return [true, [al_len(dv)]];
      } else if (al_truthy(isLength)) {
        return xaireRtListLength(dv, dgen, mem, 0n);
      } else {
        return [null, [sym("trap"), "type", "rt_b_vec_len expects vec or struct"]];
      }
    } else {
      return [null, [sym("trap"), "arity", (rname + " expects 1 arg")]];
    }
  } else if (al_equal(rname, "rt_b_vec_ref")) {
    if ((xaireListLen(vals) === 2n)) {
      const [okd, dv] = xaireDerefMem(nth(0n, vals), dgen, mem);
      if ((okd === null)) {
        return [null, dv];
      } else if (vecp(dv)) {
        const [oki, idx] = xaireResolveIdx(nth(1n, vals), al_len(dv), "rt_b_vec_ref");
        if ((oki === null)) {
          return [null, idx];
        } else {
          return [true, [al_vec_ref(dv, idx)]];
        }
      } else if (al_truthy(xaireTagHeadP(dv, sym("xaire-struct")))) {
        const fs = nth(2n, dv);
        const [oki, idx] = xaireResolveIdx(nth(1n, vals), xaireListLen(fs), "rt_b_vec_ref");
        if ((oki === null)) {
          return [null, idx];
        } else {
          return [true, [nth(idx, fs)]];
        }
      } else if ((al_truthy(xaireTagHeadP(dv, sym("xaire-href"))) && (nth(2n, dv) === 5n))) {
        const addr = nth(1n, dv);
        const hk = xaireHrefHdrKind(addr, mem);
        if ((numberp(hk) && (hk === 104n))) {
          const vlen = xaireUnwrapInt(xaireMemLoad(mem, (addr + 8n), "i64"));
          const [oki, idx] = xaireResolveIdx(nth(1n, vals), vlen, "rt_b_vec_ref");
          if ((oki === null)) {
            return [null, idx];
          } else {
            return [true, [xaireMemLoad(mem, (addr + 16n + (idx * 8n)), "val")]];
          }
        } else if ((numberp(hk) && ((hk === 120n) || (hk === 152n)))) {
          const nfields = al_div((xaireHrefTotb(addr, mem) - 8n), 8n);
          const [oki, idx] = xaireResolveIdx(nth(1n, vals), nfields, "rt_b_vec_ref");
          if ((oki === null)) {
            return [null, idx];
          } else if ((idx === 0n)) {
            return [true, [xaireMemLoad(mem, (addr + 8n), "val")]];
          } else if ((hk === 120n)) {
            return [true, [xaireWrapArena(xaireUnwrapF64(xaireMemLoad(mem, (addr + 16n + ((idx - 1n) * 8n)), "f64")), astk)]];
          } else {
            const iv = xaireUnwrapInt(xaireMemLoad(mem, (addr + 16n + ((idx - 1n) * 8n)), "i64"));
            return [true, [(al_truthy(xaireFixnumP(iv)) ? iv : xaireWrapArena(iv, astk))]];
          }
        } else {
          return [null, [sym("trap"), "type", "rt_b_vec_ref expects vec or struct"]];
        }
      } else {
        return [null, [sym("trap"), "type", "rt_b_vec_ref expects vec or struct"]];
      }
    } else {
      return [null, [sym("trap"), "arity", "rt_b_vec_ref expects 2 args"]];
    }
  } else if ((al_equal(rname, "rt_b_vec_set") || al_equal(rname, "rt_fbip_vec_set"))) {
    if ((xaireListLen(vals) === 3n)) {
      const [okd, dv] = xaireDerefMem(nth(0n, vals), dgen, mem);
      if ((okd === null)) {
        return [null, dv];
      } else if (vecp(dv)) {
        const [oki, idx] = xaireResolveIdx(nth(1n, vals), al_len(dv), rname);
        if ((oki === null)) {
          return [null, idx];
        } else {
          return [true, [xaireWrapArena(vecSet(dv, idx, nth(2n, vals)), astk)]];
        }
      } else if (al_truthy(xaireTagHeadP(dv, sym("xaire-struct")))) {
        const fs = nth(2n, dv);
        const [oki, idx] = xaireResolveIdx(nth(1n, vals), xaireListLen(fs), rname);
        if ((oki === null)) {
          return [null, idx];
        } else {
          return [true, [xaireWrapArena(xaireMkStruct(nth(1n, dv), xaireListSet(fs, idx, nth(2n, vals))), astk)]];
        }
      } else if ((al_truthy(xaireTagHeadP(dv, sym("xaire-href"))) && (nth(2n, dv) === 5n))) {
        const addr = nth(1n, dv);
        const hk = xaireHrefHdrKind(addr, mem);
        if ((numberp(hk) && (hk === 104n))) {
          const vlen = xaireUnwrapInt(xaireMemLoad(mem, (addr + 8n), "i64"));
          const [oki, idx] = xaireResolveIdx(nth(1n, vals), vlen, rname);
          if ((oki === null)) {
            return [null, idx];
          } else {
            const nv = xaireListToVec(xaireHrefVecToList(mem, addr, 0n, vlen, null));
            return [true, [xaireWrapArena(vecSet(nv, idx, nth(2n, vals)), astk)]];
          }
        } else {
          return [null, [sym("trap"), "type", (rname + " expects vec or struct")]];
        }
      } else {
        return [null, [sym("trap"), "type", (rname + " expects vec or struct")]];
      }
    } else {
      return [null, [sym("trap"), "arity", (rname + " expects 3 args")]];
    }
  } else if (al_equal(rname, "rt_b_string_eq_at")) {
    return xaireRtStringEqAt(vals, dgen, mem);
  } else if (al_equal(rname, "rt_b_string_join")) {
    return xaireRtStringJoin(vals, dgen, mem, astk);
  } else if (al_equal(rname, "rt_b_string_length")) {
    if ((xaireListLen(vals) === 1n)) {
      const [okd, dv] = xaireDerefMem(nth(0n, vals), dgen, mem);
      if ((okd === null)) {
        return [null, dv];
      } else if (stringp(dv)) {
        return [true, [al_len(dv)]];
      } else {
        return [null, [sym("trap"), "type", "rt_b_string_length expects string"]];
      }
    } else {
      return [null, [sym("trap"), "arity", "rt_b_string_length expects 1 arg"]];
    }
  } else if (al_equal(rname, "rt_b_string_find")) {
    return xaireRtStringFind(vals, dgen);
  } else if (al_equal(rname, "rt_b_char_code_at")) {
    if ((xaireListLen(vals) === 2n)) {
      const [okd, dv] = xaireDerefMem(nth(0n, vals), dgen, mem);
      if ((okd === null)) {
        return [null, dv];
      } else if ((!stringp(dv))) {
        return [null, [sym("trap"), "type", "rt_b_char_code_at expects string"]];
      } else {
        const [oki, idx] = xaireResolveIdx(nth(1n, vals), al_len(dv), "rt_b_char_code_at");
        if ((oki === null)) {
          return [null, idx];
        } else {
          return [true, [al_at(dv, idx)]];
        }
      }
    } else {
      return [null, [sym("trap"), "arity", "rt_b_char_code_at expects 2 args"]];
    }
  } else if (al_equal(rname, "rt_b_string_ref")) {
    if ((xaireListLen(vals) === 2n)) {
      const [okd, dv] = xaireDerefMem(nth(0n, vals), dgen, mem);
      if ((okd === null)) {
        return [null, dv];
      } else if ((!stringp(dv))) {
        return [null, [sym("trap"), "type", "rt_b_string_ref expects string"]];
      } else {
        const [okf, iv] = xaireReqFixnum(nth(1n, vals), dgen, "rt_b_string_ref");
        if ((okf === null)) {
          return [null, iv];
        } else {
          const [oki, idx] = xaireResolveIdx(iv, al_len(dv), "rt_b_string_ref");
          if ((oki === null)) {
            return [null, idx];
          } else {
            return [true, [xaireWrapArena(stringRef(dv, idx), astk)]];
          }
        }
      }
    } else {
      return [null, [sym("trap"), "arity", "rt_b_string_ref expects 2 args"]];
    }
  } else if (al_equal(rname, "rt_b_char_code")) {
    if ((xaireListLen(vals) === 1n)) {
      const [okd, dv] = xaireDerefMem(nth(0n, vals), dgen, mem);
      if ((okd === null)) {
        return [null, dv];
      } else if ((!stringp(dv))) {
        return [null, [sym("trap"), "type", "rt_b_char_code expects string"]];
      } else {
        return [true, [((al_len(dv) === 0n) ? 0n : charCode(dv))]];
      }
    } else {
      return [null, [sym("trap"), "arity", "rt_b_char_code expects 1 arg"]];
    }
  } else if (al_equal(rname, "rt_b_substring")) {
    if ((xaireListLen(vals) === 3n)) {
      const [okd, ds] = xaireDerefMem(nth(0n, vals), dgen, mem);
      if ((okd === null)) {
        return [null, ds];
      } else if ((!stringp(ds))) {
        return [null, [sym("trap"), "type", "rt_b_substring expects string"]];
      } else {
        const [ok1, s0] = xaireReqFixnum(nth(1n, vals), dgen, "rt_b_substring");
        if ((ok1 === null)) {
          return [null, s0];
        } else {
          const [ok2, e0] = xaireReqFixnum(nth(2n, vals), dgen, "rt_b_substring");
          if ((ok2 === null)) {
            return [null, e0];
          } else {
            const slen = al_len(ds);
            const si = xaireClampStrIdx(s0, slen);
            const ei = xaireClampStrIdx(e0, slen);
            return [true, [xaireWrapArena(((ei <= si) ? "" : al_sub(ds, si, ei)), astk)]];
          }
        }
      }
    } else {
      return [null, [sym("trap"), "arity", "rt_b_substring expects 3 args"]];
    }
  } else if (al_equal(rname, "rt_b_string_downcase")) {
    if ((xaireListLen(vals) === 1n)) {
      const [okd, dv] = xaireDerefMem(nth(0n, vals), dgen, mem);
      if ((okd === null)) {
        return [null, dv];
      } else if ((!stringp(dv))) {
        return [null, [sym("trap"), "type", "rt_b_string_downcase expects string"]];
      } else {
        return [true, [xaireWrapArena(stringDowncase(dv), astk)]];
      }
    } else {
      return [null, [sym("trap"), "arity", "rt_b_string_downcase expects 1 arg"]];
    }
  } else if (al_equal(rname, "rt_b_string_to_number")) {
    if ((xaireListLen(vals) === 1n)) {
      const [okd, dv] = xaireDerefMem(nth(0n, vals), dgen, mem);
      if ((okd === null)) {
        return [null, dv];
      } else if ((!stringp(dv))) {
        return [null, [sym("trap"), "type", "rt_b_string_to_number expects string"]];
      } else {
        const iv = stringToNumber(dv);
        return [true, [(al_truthy(xaireFixnumP(iv)) ? iv : xaireWrapArena(iv, astk))]];
      }
    } else {
      return [null, [sym("trap"), "arity", "rt_b_string_to_number expects 1 arg"]];
    }
  } else if (al_equal(rname, "rt_b_string_to_symbol")) {
    if ((xaireListLen(vals) === 1n)) {
      const [okd, dv] = xaireDerefMem(nth(0n, vals), dgen, mem);
      if ((okd === null)) {
        return [null, dv];
      } else if ((!stringp(dv))) {
        return [null, [sym("trap"), "type", "rt_b_string_to_symbol expects string"]];
      } else {
        return [true, [stringToSymbol(dv)]];
      }
    } else {
      return [null, [sym("trap"), "arity", "rt_b_string_to_symbol expects 1 arg"]];
    }
  } else if (al_equal(rname, "rt_b_sym")) {
    if ((xaireListLen(vals) === 1n)) {
      const [okd, dv] = xaireDerefMem(nth(0n, vals), dgen, mem);
      if ((okd === null)) {
        return [null, dv];
      } else if (((!(dv === null)) && symbolp(dv))) {
        return [true, [dv]];
      } else if (stringp(dv)) {
        return [true, [stringToSymbol(dv)]];
      } else if (al_truthy(slicep(dv))) {
        return [true, [stringToSymbol(sliceToString(dv))]];
      } else {
        return [null, [sym("trap"), "type", "rt_b_sym expects symbol, string, or slice"]];
      }
    } else {
      return [null, [sym("trap"), "arity", "rt_b_sym expects 1 arg"]];
    }
  } else if (al_equal(rname, "rt_b_int")) {
    if ((xaireListLen(vals) === 1n)) {
      const [okd, dv] = xaireDerefMem(nth(0n, vals), dgen, mem);
      if ((okd === null)) {
        return [null, dv];
      } else if (al_truthy(xaireRawP(dv))) {
        return [null, [sym("trap"), "type", "rt_b_int expects number, f64, or string"]];
      } else if ((numberp(dv) && (!f64p(dv)))) {
        return [true, [(al_truthy(xaireFixnumP(dv)) ? dv : xaireWrapArena(dv, astk))]];
      } else if (stringp(dv)) {
        const iv = stringToNumber(dv);
        return [true, [(al_truthy(xaireFixnumP(iv)) ? iv : xaireWrapArena(iv, astk))]];
      } else if (f64p(dv)) {
        return xaireRtF64ToInt(dv, astk);
      } else {
        return [null, [sym("trap"), "type", "rt_b_int expects number, f64, or string"]];
      }
    } else {
      return [null, [sym("trap"), "arity", "rt_b_int expects 1 arg"]];
    }
  } else if (al_equal(rname, "rt_b_f64")) {
    if ((xaireListLen(vals) === 1n)) {
      const [okd, dv] = xaireDerefMem(nth(0n, vals), dgen, mem);
      if ((okd === null)) {
        return [null, dv];
      } else if (al_truthy(xaireRawP(dv))) {
        return [null, [sym("trap"), "type", "rt_b_f64 expects number or string"]];
      } else if (f64p(dv)) {
        return [true, [xaireWrapArena(dv, astk)]];
      } else if (numberp(dv)) {
        return [true, [xaireWrapArena(f64(dv), astk)]];
      } else if (stringp(dv)) {
        return [true, [xaireWrapArena(f64(dv), astk)]];
      } else {
        return [null, [sym("trap"), "type", "rt_b_f64 expects number or string"]];
      }
    } else {
      return [null, [sym("trap"), "arity", "rt_b_f64 expects 1 arg"]];
    }
  } else if (al_equal(rname, "rt_b_f64_to_int")) {
    if ((xaireListLen(vals) === 1n)) {
      const [okf, fv] = xaireRtUnboxF64(nth(0n, vals), dgen, mem);
      if ((okf === null)) {
        return [null, fv];
      } else {
        return xaireRtF64ToInt(fv, astk);
      }
    } else {
      return [null, [sym("trap"), "arity", "rt_b_f64_to_int expects 1 arg"]];
    }
  } else if (al_equal(rname, "rt_b_f64_to_str")) {
    if ((xaireListLen(vals) === 1n)) {
      const [okd, dv] = xaireDerefLiveHref(nth(0n, vals), dgen, agen);
      if ((okd === null)) {
        return [null, dv];
      } else {
        const [okf, fv] = xaireRtUnboxF64(dv, dgen, mem);
        if (al_truthy(okf)) {
          return [true, [xaireWrapArena(f64ToStr(fv), astk)]];
        } else if ((al_truthy(xaireTagHeadP(fv, sym("trap"))) && al_equal(nth(1n, fv), "type"))) {
          return [null, [sym("trap"), "type", "Expected integer"]];
        } else {
          return [null, fv];
        }
      }
    } else {
      return [null, [sym("trap"), "arity", "rt_b_f64_to_str expects 1 arg"]];
    }
  } else if (al_equal(rname, "rt_f64_to_str_raw")) {
    if ((xaireListLen(vals) === 1n)) {
      const fv = xaireUnwrapF64(nth(0n, vals));
      if (f64p(fv)) {
        return [true, [xaireWrapArena(f64ToStr(fv), astk)]];
      } else {
        return [null, [sym("trap"), "type", "rt_f64_to_str_raw expects f64"]];
      }
    } else {
      return [null, [sym("trap"), "arity", "rt_f64_to_str_raw expects 1 arg"]];
    }
  } else if (al_equal(rname, "rt_b_nth")) {
    if ((xaireListLen(vals) === 2n)) {
      const [okf, idx] = xaireReqFixnum(nth(0n, vals), dgen, "rt_b_nth");
      if ((okf === null)) {
        return [null, idx];
      } else if ((idx < 0n)) {
        return [true, [null]];
      } else {
        return xaireRtNthLoop(idx, nth(1n, vals), dgen, mem);
      }
    } else {
      return [null, [sym("trap"), "arity", "rt_b_nth expects 2 args"]];
    }
  } else if (al_equal(rname, "rt_b_reverse")) {
    if ((xaireListLen(vals) === 1n)) {
      const [okr, revl] = xaireRtReverseLoop(nth(0n, vals), null, dgen, mem);
      if ((okr === null)) {
        return [null, revl];
      } else {
        return [true, [xaireWrapArena(revl, astk)]];
      }
    } else {
      return [null, [sym("trap"), "arity", "rt_b_reverse expects 1 arg"]];
    }
  } else if ((al_equal(rname, "rt_str_append2") || al_equal(rname, "rt_b_string_append"))) {
    if ((al_equal(rname, "rt_str_append2") && (!(xaireListLen(vals) === 2n)))) {
      return [null, [sym("trap"), "arity", "rt_str_append2 expects 2 args"]];
    } else {
      const [okd, dvals] = xaireDerefList(vals, dgen, null);
      if ((okd === null)) {
        return [null, dvals];
      } else if ((!al_truthy(xaireAllStrsP(dvals)))) {
        return [null, [sym("trap"), "type", (rname + " expects strings")]];
      } else {
        return [true, [xaireWrapArena(bytesConcat(dvals), astk)]];
      }
    }
  } else if (al_equal(rname, "rt_b_make_map")) {
    if ((xaireListLen(vals) === 0n)) {
      return [true, [xaireWrapArena(new Map(), astk)]];
    } else {
      return [null, [sym("trap"), "arity", "rt_b_make_map expects 0 args"]];
    }
  } else if (al_equal(rname, "rt_b_map_len")) {
    if ((xaireListLen(vals) === 1n)) {
      const [okm, dm] = xaireDerefLiveHref(nth(0n, vals), dgen, agen);
      if ((okm === null)) {
        return [null, dm];
      } else if (mapp(dm)) {
        return [true, [xaireMapCount(dm)]];
      } else if ((al_truthy(xaireTagHeadP(dm, sym("xaire-href"))) && (nth(2n, dm) === 5n))) {
        const addr = nth(1n, dm);
        const kind = xaireHrefHdrKind(addr, mem);
        if ((numberp(kind) && (kind === 168n))) {
          return [true, [xaireUnwrapInt(xaireMemLoad(mem, (addr + 8n), "i64"))]];
        } else {
          return [null, [sym("trap"), "type", "Expected map"]];
        }
      } else {
        return [null, [sym("trap"), "type", "Expected map"]];
      }
    } else {
      return [null, [sym("trap"), "arity", "rt_b_map_len expects 1 arg"]];
    }
  } else if ((al_equal(rname, "rt_b_map_get") ||
    al_equal(rname, "rt_b_map_get_sym_raw") ||
    al_equal(rname, "rt_b_map_get_raw"))) {
    if ((xaireListLen(vals) === 2n)) {
      const [okd, dm] = xaireDerefMem(nth(0n, vals), dgen, mem);
      if ((okd === null)) {
        return [null, dm];
      } else {
        const [okc, err] = xaireCheckNoDeadWl([nth(1n, vals)], dgen, agen);
        if ((okc === null)) {
          return [null, err];
        } else {
          const [okd2, dk] = xaireDerefMem(nth(1n, vals), dgen, mem);
          if ((okd2 === null)) {
            return [null, dk];
          } else if ((!mapp(dm))) {
            return [null, [sym("trap"), "type", (rname + " expects map")]];
          } else {
            return [true, [xaireMapGetKey(dm, dk, mem)]];
          }
        }
      }
    } else {
      return [null, [sym("trap"), "arity", (rname + " expects 2 args")]];
    }
  } else if ((al_equal(rname, "rt_b_map_has") ||
    al_equal(rname, "rt_b_map_has_sym_raw") ||
    al_equal(rname, "rt_b_map_has_raw"))) {
    if ((xaireListLen(vals) === 2n)) {
      const [okd, dm] = xaireDerefMem(nth(0n, vals), dgen, mem);
      if ((okd === null)) {
        return [null, dm];
      } else if ((!mapp(dm))) {
        return [null, [sym("trap"), "type", (rname + " expects map")]];
      } else {
        const [okc, err] = xaireCheckNoDeadWl([nth(1n, vals)], dgen, agen);
        if ((okc === null)) {
          return [null, err];
        } else {
          const [okd2, dk] = xaireDerefMem(nth(1n, vals), dgen, mem);
          if ((okd2 === null)) {
            return [null, dk];
          } else {
            return [true, [(dm.has(xaireMapKey(dk, mem)) ? true : null)]];
          }
        }
      }
    } else {
      return [null, [sym("trap"), "arity", (rname + " expects 2 args")]];
    }
  } else if ((al_equal(rname, "rt_b_map_put") || al_equal(rname, "rt_fbip_map_put"))) {
    if ((xaireListLen(vals) === 3n)) {
      const [okd, dm] = xaireDerefMem(nth(0n, vals), dgen, mem);
      if ((okd === null)) {
        return [null, dm];
      } else {
        const [okc, err] = xaireCheckNoDeadWl([nth(1n, vals)], dgen, agen);
        if ((okc === null)) {
          return [null, err];
        } else {
          const [okd2, dk] = xaireDerefMem(nth(1n, vals), dgen, mem);
          if ((okd2 === null)) {
            return [null, dk];
          } else if ((!mapp(dm))) {
            return [null, [sym("trap"), "type", (rname + " expects map")]];
          } else {
            return [true, [xaireWrapArena(xaireMapPutKey(dm, dk, nth(2n, vals), mem), astk)]];
          }
        }
      }
    } else {
      return [null, [sym("trap"), "arity", (rname + " expects 3 args")]];
    }
  } else if (al_equal(rname, "rt_fbip_reverse")) {
    if (((xaireListLen(vals) < 1n) || (xaireListLen(vals) > 2n))) {
      return [null, [sym("trap"), "arity", "rt_fbip_reverse expects 1 or 2 args"]];
    } else {
      const tail_2 = ((xaireListLen(vals) >= 2n) ? nth(1n, vals) : null);
      const [okr, revl] = xaireRevAppendDeref(nth(0n, vals), tail_2, dgen, mem);
      if ((okr === null)) {
        return [null, revl];
      } else {
        return [true, [xaireWrapArena(revl, astk)]];
      }
    }
  } else if (al_equal(rname, "rt_slice_chk")) {
    if ((xaireListLen(vals) === 3n)) {
      const [oks, rinfo] = xaireCheckStrRange(nth(0n, vals), nth(1n, vals), nth(2n, vals), dgen, rname);
      if ((oks === null)) {
        return [null, rinfo];
      } else {
        return [true, [null]];
      }
    } else {
      return [null, [sym("trap"), "arity", "rt_slice_chk expects 3 args"]];
    }
  } else if (al_equal(rname, "rt_str_range_to_str")) {
    if ((xaireListLen(vals) === 3n)) {
      const [oks, rinfo] = xaireCheckStrRange(nth(0n, vals), nth(1n, vals), nth(2n, vals), dgen, rname);
      if ((oks === null)) {
        return [null, rinfo];
      } else {
        return [true, [xaireWrapArena(al_sub((nth(0n, rinfo)), nth(1n, rinfo), nth(2n, rinfo)), astk)]];
      }
    } else {
      return [null, [sym("trap"), "arity", "rt_str_range_to_str expects 3 args"]];
    }
  } else if (al_equal(rname, "rt_str_range_to_sym")) {
    if ((xaireListLen(vals) === 3n)) {
      const [oks, rinfo] = xaireCheckStrRange(nth(0n, vals), nth(1n, vals), nth(2n, vals), dgen, rname);
      if ((oks === null)) {
        return [null, rinfo];
      } else {
        return [true, [stringToSymbol(al_sub((nth(0n, rinfo)), nth(1n, rinfo), nth(2n, rinfo)))]];
      }
    } else {
      return [null, [sym("trap"), "arity", "rt_str_range_to_sym expects 3 args"]];
    }
  } else if (al_equal(rname, "rt_map_get_str_range")) {
    if ((xaireListLen(vals) === 4n)) {
      const [okm, dm] = xaireDerefMem(nth(0n, vals), dgen, mem);
      if ((okm === null)) {
        return [null, dm];
      } else if ((!mapp(dm))) {
        return [null, [sym("trap"), "type", "rt_map_get_str_range expects map"]];
      } else {
        const [oks, rinfo] = xaireCheckStrRange(nth(1n, vals), nth(2n, vals), nth(3n, vals), dgen, rname);
        if ((oks === null)) {
          return [null, rinfo];
        } else {
          return [true, [xaireMkvVal(dm.get(al_sub((nth(0n, rinfo)), nth(1n, rinfo), nth(2n, rinfo))))]];
        }
      }
    } else {
      return [null, [sym("trap"), "arity", "rt_map_get_str_range expects 4 args"]];
    }
  } else if (al_equal(rname, "rt_str_range_eq")) {
    if ((xaireListLen(vals) === 4n)) {
      const [oks, rinfo] = xaireCheckStrRange(nth(0n, vals), nth(1n, vals), nth(2n, vals), dgen, rname);
      if ((oks === null)) {
        return [null, rinfo];
      } else {
        const [ok4, d4] = xaireDeref(nth(3n, vals), dgen);
        if ((ok4 === null)) {
          return [null, d4];
        } else if ((stringp(d4) || al_truthy(slicep(d4)))) {
          const s4 = (al_truthy(slicep(d4)) ? sliceToString(d4) : d4);
          return [true, [(al_equal(al_sub((nth(0n, rinfo)), nth(1n, rinfo), nth(2n, rinfo)), s4) ? true : null)]];
        } else {
          return [true, [null]];
        }
      }
    } else {
      return [null, [sym("trap"), "arity", "rt_str_range_eq expects 4 args"]];
    }
  } else if (al_equal(rname, "rt_b_put")) {
    if ((xaireListLen(vals) === 3n)) {
      const [okd, coll] = xaireDerefMem(nth(0n, vals), dgen, mem);
      if ((okd === null)) {
        return [null, coll];
      } else if (mapp(coll)) {
        const [okc, err] = xaireCheckNoDeadWl([nth(1n, vals)], dgen, agen);
        if ((okc === null)) {
          return [null, err];
        } else {
          const [ok2, dk] = xaireDerefMem(nth(1n, vals), dgen, mem);
          if ((ok2 === null)) {
            return [null, dk];
          } else {
            return [true, [xaireWrapArena(xaireMapPutKey(coll, dk, nth(2n, vals), mem), astk)]];
          }
        }
      } else if (vecp(coll)) {
        const [oki, idx] = xaireResolveIdx(nth(1n, vals), al_len(coll), "rt_b_put");
        if ((oki === null)) {
          return [null, idx];
        } else {
          return [true, [xaireWrapArena(vecSet(coll, idx, nth(2n, vals)), astk)]];
        }
      } else if ((Array.isArray(coll) ||
        (coll instanceof Float64Array) ||
        (coll instanceof Float32Array) ||
        (coll instanceof Int32Array) ||
        (coll instanceof Uint8Array))) {
        return xaireCallPackedRt(rname, cons(3n, put), vals, st);
      } else {
        return [null, [sym("trap"), "type", "rt_b_put expects map or vec"]];
      }
    } else {
      return [null, [sym("trap"), "arity", "rt_b_put expects 3 args"]];
    }
  } else {
    const pspec = xairePackedRtSpec(rname);
    if ((!(pspec === null))) {
      return xaireCallPackedRt(rname, pspec, vals, st);
    } else {
      const bspec = xaireByteOp(rname);
      if ((bspec === null)) {
        return [null, [sym("trap"), "user", ("unknown runtime routine: " + rname)]];
      } else {
        return xaireCallByteOp(bspec, vals, st);
      }
    }
  }
}

/** Checks that every element in a list is a host number. */
/** @param {XaaeAnyList} xs @returns {boolean} */
function xaireAllNumsP(xs) {
  return xaireListEvery(((x) => {
    return numberp(x);
  }), xs);
}

/** Checks that every element in a list is a host string for string concatenation routines. */
/** @param {XaaeAnyList} xs @returns {boolean} */
function xaireAllStrsP(xs) {
  return xaireListEvery(((x) => {
    return stringp(x);
  }), xs);
}

/** Dereferences every element of a list against `dead-gens`, trapping immediately on any dead arena object. */
/** @param {XaaeAnyList} xs @param {XaaeGenSet} deadGens @param {XaaeAnyList} acc @returns {[boolean, unknown]} */
function xaireDerefList(xs, deadGens, acc) {
  if ((xs === null)) {
    return [true, reverse(acc)];
  } else {
    const [ok, dv] = xaireDeref(head(xs), deadGens);
    if ((ok === null)) {
      return [null, dv];
    } else {
      return xaireDerefList(tail(xs), deadGens, cons(dv, acc));
    }
  }
}

/** Check integer index (raw i64 or val int) and support negative indexing */
/** @param {unknown} iv @param {bigint} lenN @param {string} opname */
function xaireResolveIdx(iv, lenN, opname) {
  const idx = xaireUnwrapStrictInt(iv);
  if ((idx === null)) {
    return [null, [sym("trap"), "type", (opname + ": index must be integer")]];
  } else {
    const idx1 = ((idx < 0n) ? (lenN + idx) : idx);
    if (((idx1 < 0n) || (idx1 >= lenN))) {
      return [null, [
        sym("trap"),
        "bounds",
        (opname + ": index " + (al_str(idx) + (" out of bounds [0.." + (al_str(lenN) + ")"))))
      ]];
    } else {
      return [true, idx1];
    }
  }
}

/** Evaluate generic AIR-H arithmetic with the same integer/f64 split as native code. */
/** @param {string} op @param {unknown} a @param {unknown} b @param {XaaeArenaStack} astk */
function xaireEvalHNumOp(op, a, b, astk) {
  if ((f64p(a) && f64p(b) && (!(al_equal(op, "h.mod"))))) {
    return [true, xaireBoxedF64Binop(op, a, b, astk)];
  } else if (((!numberp(a)) || (!numberp(b)))) {
    return [null, [sym("trap"), "type", (op + ": expected integer operands")]];
  } else if (al_equal(op, "h.add")) {
    const r = (a + b);
    return [true, (al_truthy(xaireFixnumP(r)) ? r : xaireWrapArena(r, astk))];
  } else if (al_equal(op, "h.sub")) {
    const r = (a - b);
    return [true, (al_truthy(xaireFixnumP(r)) ? r : xaireWrapArena(r, astk))];
  } else if (al_equal(op, "h.mul")) {
    const r = (a * b);
    return [true, (al_truthy(xaireFixnumP(r)) ? r : xaireWrapArena(r, astk))];
  } else if (al_equal(op, "h.div")) {
    if ((b === 0n)) {
      return [null, [sym("trap"), "div0", "h.div division by zero"]];
    } else {
      const r = al_div(a, b);
      return [true, (al_truthy(xaireFixnumP(r)) ? r : xaireWrapArena(r, astk))];
    }
  } else if (al_equal(op, "h.mod")) {
    if ((b === 0n)) {
      return [null, [sym("trap"), "div0", "h.mod division by zero"]];
    } else {
      const r = al_mod(a, b);
      return [true, (al_truthy(xaireFixnumP(r)) ? r : xaireWrapArena(r, astk))];
    }
  } else {
    return [null, [sym("trap"), "user", ("unknown h num op " + op)]];
  }
}

/** Evaluates 61-bit wrapping fixnum arithmetic and bitwise/shift-mod-64 ops (`h.fx.*`), trapping on non-fixnums or div0. */
/** @param {string} op @param {unknown} a @param {unknown} b */
function xaireEvalHFxOp(op, a, b) {
  if (((!al_truthy(xaireFixnumP(a))) || (!al_truthy(xaireFixnumP(b))))) {
    return [null, [sym("trap"), "type", (op + ": expected fixnum operands")]];
  } else if (al_equal(op, "h.fx.add")) {
    return [true, xaireFxWrap((a + b))];
  } else if (al_equal(op, "h.fx.sub")) {
    return [true, xaireFxWrap((a - b))];
  } else if (al_equal(op, "h.fx.mul")) {
    return [true, xaireFxWrap((a * b))];
  } else if (al_equal(op, "h.fx.div")) {
    if ((b === 0n)) {
      return [null, [sym("trap"), "div0", "h.fx.div division by zero"]];
    } else {
      return [true, xaireFxWrap(al_div(a, b))];
    }
  } else if (al_equal(op, "h.fx.mod")) {
    if ((b === 0n)) {
      return [null, [sym("trap"), "div0", "h.fx.mod division by zero"]];
    } else {
      return [true, xaireFxWrap(al_mod(a, b))];
    }
  } else if (al_equal(op, "h.fx.and")) {
    return [true, (a & b)];
  } else if (al_equal(op, "h.fx.or")) {
    return [true, (a | b)];
  } else if (al_equal(op, "h.fx.xor")) {
    return [true, (a ^ b)];
  } else if (al_equal(op, "h.fx.shl")) {
    return [true, al_wrap((a << ((b & 63n) & 63n)))];
  } else if (al_equal(op, "h.fx.shr")) {
    return [true, (a >> ((b & 63n) & 63n))];
  } else {
    return [null, [sym("trap"), "user", ("unknown h.fx op " + op)]];
  }
}

/** Evaluate AIR-H identity, deep equality, and fixnum or generic numeric comparisons. */
/** @param {string} op @param {unknown} a @param {unknown} b @param {XaaeGenSet} deadGens @param {XaaeMemMap} mem */
function xaireEvalHCmp(op, a, b, deadGens, mem) {
  if (al_equal(op, "h.eq")) {
    const res = ((al_truthy(xaireTagHeadP(a, sym("xaire-href"))) &&
      al_truthy(xaireTagHeadP(b, sym("xaire-href")))) ? (al_bool((nth(1n, a) === nth(1n, b))) && al_bool((nth(2n, a) === nth(2n, b)))) : al_eq(a, b));
    return [true, xaireMkB1(res)];
  } else if (al_equal(op, "h.ne")) {
    const res = ((al_truthy(xaireTagHeadP(a, sym("xaire-href"))) &&
      al_truthy(xaireTagHeadP(b, sym("xaire-href")))) ? (al_bool((nth(1n, a) === nth(1n, b))) && al_bool((nth(2n, a) === nth(2n, b)))) : al_eq(a, b));
    return [true, xaireMkB1(al_bool((!al_truthy(res))))];
  } else if (al_equal(op, "h.equal")) {
    const [oke, eqr] = xaireDeepEqualWl([cons(a, b)], deadGens, mem);
    if ((oke === null)) {
      return [null, eqr];
    } else {
      return [true, xaireMkB1(eqr)];
    }
  } else if ((al_equal(op, "h.fx.eq") ||
    al_equal(op, "h.fx.lt") ||
    al_equal(op, "h.fx.le") ||
    al_equal(op, "h.fx.gt") ||
    al_equal(op, "h.fx.ge"))) {
    if (((!al_truthy(xaireFixnumP(a))) || (!al_truthy(xaireFixnumP(b))))) {
      return [null, [sym("trap"), "type", (op + ": expected fixnum operands")]];
    } else {
      return [true, xaireMkB1((al_equal(op, "h.fx.eq") ? al_bool((a === b)) : (al_equal(op, "h.fx.lt") ? al_bool((a < b)) : (al_equal(op, "h.fx.le") ? al_bool((a <= b)) : (al_equal(op, "h.fx.gt") ? al_bool((a > b)) : (al_equal(op, "h.fx.ge") ? al_bool((a >= b)) : null))))))];
    }
  } else {
    const [oka, aa] = xaireDerefMem(a, deadGens, mem);
    const [okb, bb] = xaireDerefMem(b, deadGens, mem);
    if ((oka === null)) {
      return [null, aa];
    } else if ((okb === null)) {
      return [null, bb];
    } else if ((numberp(aa) && numberp(bb))) {
      return [true, xaireMkB1((al_equal(op, "h.num.eq") ? al_bool((aa === bb)) : (al_equal(op, "h.lt") ? al_bool((aa < bb)) : (al_equal(op, "h.le") ? al_bool((aa <= bb)) : (al_equal(op, "h.gt") ? al_bool((aa > bb)) : (al_equal(op, "h.ge") ? al_bool((aa >= bb)) : null))))))];
    } else if (((al_equal(op, "h.num.eq") || al_equal(op, "h.lt") || al_equal(op, "h.gt")) &&
      f64p(aa) &&
      f64p(bb))) {
      return [true, xaireMkB1(xaireBoxedF64Cmp(op, aa, bb))];
    } else {
      return [null, [sym("trap"), "type", (op + ": expected integer operands")]];
    }
  }
}

/**
 * Evaluates width-masked AIR-L binary integer ops, including `l.sdiv`/`l.srem` INT64_MIN/-1
 * edge cases, 128-bit high-half multiplies (`l.mulh`/`l.umulh`), and `l.rotr32`.
 */
/** @param {string} op @param {unknown} a @param {unknown} b @param {bigint} w */
function xaireEvalLInt2(op, a, b, w) {
  if (al_equal(op, "l.add")) {
    return [true, xaireMkIntTyped((a + b), ((w === 64n) ? "i64" : ("i" + al_str(w))))];
  } else if (al_equal(op, "l.sub")) {
    return [true, xaireMkIntTyped((a - b), ((w === 64n) ? "i64" : ("i" + al_str(w))))];
  } else if (al_equal(op, "l.mul")) {
    return [true, xaireMkIntTyped((a * b), ((w === 64n) ? "i64" : ("i" + al_str(w))))];
  } else if (al_equal(op, "l.and")) {
    return [true, xaireMkIntTyped(xaireU64And(a, b), ((w === 64n) ? "i64" : ("i" + al_str(w))))];
  } else if (al_equal(op, "l.or")) {
    return [true, xaireMkIntTyped(xaireU64Or(a, b), ((w === 64n) ? "i64" : ("i" + al_str(w))))];
  } else if (al_equal(op, "l.xor")) {
    return [true, xaireMkIntTyped(xaireU64Xor(a, b), ((w === 64n) ? "i64" : ("i" + al_str(w))))];
  } else if (al_equal(op, "l.shl")) {
    const k = al_mod(b, 64n);
    const res = xaireIntWrap((xaireUwrap(a, w) * xairePow2(k)), w);
    return [true, xaireMkI64(res)];
  } else if (al_equal(op, "l.shr")) {
    const k = al_mod(b, 64n);
    const res = xaireIntWrap(al_div(xaireUwrap(a, w), xairePow2(k)), w);
    return [true, xaireMkI64(res)];
  } else if (al_equal(op, "l.sar")) {
    const k = al_mod(b, 64n);
    const res = xaireIntWrap(al_div(xaireIntWrap(a, w), xairePow2(k)), w);
    return [true, xaireMkI64(res)];
  } else if (al_equal(op, "l.sdiv")) {
    const sa = xaireIntWrap(a, w);
    const sb = xaireIntWrap(b, w);
    const wmin = (0n - xairePow2((w - 1n)));
    if ((sb === 0n)) {
      return [null, [sym("trap"), "div0", "l.sdiv division by zero"]];
    } else if (((sa === wmin) && (sb === -1n))) {
      return [true, xaireMkI64(wmin)];
    } else {
      return [true, xaireMkI64(xaireIntWrap(xaireTruncDiv(sa, sb), w))];
    }
  } else if (al_equal(op, "l.srem")) {
    const sa = xaireIntWrap(a, w);
    const sb = xaireIntWrap(b, w);
    const wmin = (0n - xairePow2((w - 1n)));
    if ((sb === 0n)) {
      return [null, [sym("trap"), "div0", "l.srem division by zero"]];
    } else if (((sa === wmin) && (sb === -1n))) {
      return [true, xaireMkI64(0n)];
    } else {
      return [true, xaireMkI64(xaireIntWrap(xaireTruncRem(sa, sb), w))];
    }
  } else if (al_equal(op, "l.udiv")) {
    const ua = xaireUwrap(a, w);
    const ub = xaireUwrap(b, w);
    if ((ub === 0n)) {
      return [null, [sym("trap"), "div0", "l.udiv division by zero"]];
    } else {
      return [true, xaireMkI64(xaireIntWrap(al_div(ua, ub), w))];
    }
  } else if (al_equal(op, "l.urem")) {
    const ua = xaireUwrap(a, w);
    const ub = xaireUwrap(b, w);
    if ((ub === 0n)) {
      return [null, [sym("trap"), "div0", "l.urem division by zero"]];
    } else {
      return [true, xaireMkI64(xaireIntWrap(al_mod(ua, ub), w))];
    }
  } else if (al_equal(op, "l.mulh")) {
    const prod = (xaireI64Wrap(a) * xaireI64Wrap(b));
    return [true, xaireMkI64(xaireI64Wrap(al_div(prod, xaireU64Mod())))];
  } else if (al_equal(op, "l.umulh")) {
    const prod = (xaireUwrap(a, 64n) * xaireUwrap(b, 64n));
    return [true, xaireMkI64(xaireI64Wrap(al_div(prod, xaireU64Mod())))];
  } else if (al_equal(op, "l.rotr32")) {
    return [true, xaireMkI64(xaireRotr32(a, b, w))];
  } else {
    return [null, [sym("trap"), "user", ("unknown l int2 op " + op)]];
  }
}

/** Maps a host boxed tag-5 value (vec, struct, map, f64, typed vecs, etc.) to its Alien heap header subtag byte. */
function xaireHostTag5Subtag(dv) {
  if (vecp(dv)) {
    return 104n;
  } else if (al_truthy(xaireTagHeadP(dv, sym("xaire-struct")))) {
    const ki = xaireKindInfo(nth(1n, dv));
    if ((ki === null)) {
      return 104n;
    } else {
      return nth(0n, ki);
    }
  } else if (mapp(dv)) {
    return 168n;
  } else if (f64p(dv)) {
    return 216n;
  } else if (al_truthy(slicep(dv))) {
    return 200n;
  } else if (al_truthy(strbufp(dv))) {
    return 208n;
  } else if ((dv instanceof Float64Array)) {
    return 56n;
  } else if ((dv instanceof Float32Array)) {
    return 88n;
  } else if (Array.isArray(dv)) {
    return 136n;
  } else if ((dv instanceof Int32Array)) {
    return 184n;
  } else if ((dv instanceof Uint8Array)) {
    return 248n;
  } else if (al_truthy(pidp(dv))) {
    return 72n;
  } else if ((al_truthy(futurep(dv)) || al_truthy(xaireTagHeadP(dv, sym("xaire-fut"))))) {
    return 176n;
  } else {
    return null;
  }
}

/** Fast-path `l.load*` over host-represented boxed values (pairs, closures, f64, vecs, strings, maps, headers at -5). */
/** @param {string} op @param {unknown} mty @param {unknown} base @param {unknown} off @param {XaaeGenSet} dgen */
function xaireHostLoadShortcut(op, mty, base, off, dgen) {
  if ((!(al_equal(op, "l.load") || al_equal(op, "l.load.imm") || al_equal(op, "l.load.vol")))) {
    return [null, null];
  } else {
    const [okd, dv] = xaireDeref(base, dgen);
    if ((okd === null)) {
      return [sym("err"), dv];
    } else if ((pairp(dv) && (!al_truthy(xaireRawP(dv))) && (!al_truthy(xaireSpecialValP(dv))))) {
      if ((off === 7n)) {
        return [true, head(dv)];
      } else if ((off === 15n)) {
        return [true, tail(dv)];
      } else {
        return [null, null];
      }
    } else if (al_truthy(xaireTagHeadP(dv, sym("xaire-clo")))) {
      if (((off >= 36n) && (al_mod((off - 36n), 8n) === 0n))) {
        const idx = al_div((off - 36n), 8n);
        const caps = nth(2n, dv);
        if (((idx >= 0n) && (idx < xaireListLen(caps)))) {
          return [true, nth(idx, caps)];
        } else {
          return [null, null];
        }
      } else {
        return [null, null];
      }
    } else if ((f64p(dv) && (off === 3n))) {
      return [true, xaireMkF64(dv)];
    } else if ((vecp(dv) && (off === 3n))) {
      return [true, xaireMkI64(al_len(dv))];
    } else if ((vecp(dv) && (off >= 11n) && (al_mod((off - 11n), 8n) === 0n))) {
      const idx = al_div((off - 11n), 8n);
      if (((idx >= 0n) && (idx < al_len(dv)))) {
        return [true, al_vec_ref(dv, idx)];
      } else {
        return [null, null];
      }
    } else if ((Array.isArray(dv) && (off === 3n))) {
      return [true, xaireMkI64(al_len(dv))];
    } else if ((Array.isArray(dv) && al_equal(mty, "i64") && (off >= 11n) && (al_mod((off - 11n), 8n) === 0n))) {
      const idx = al_div((off - 11n), 8n);
      if (((idx >= 0n) && (idx < al_len(dv)))) {
        return [true, xaireMkI64(al_vec_ref(dv, idx))];
      } else {
        return [null, null];
      }
    } else if (((dv instanceof Float64Array) && (off === 3n))) {
      return [true, xaireMkI64(al_len(dv))];
    } else if (((dv instanceof Float64Array) &&
      al_equal(mty, "f64") &&
      (off >= 11n) &&
      (al_mod((off - 11n), 8n) === 0n))) {
      const idx = al_div((off - 11n), 8n);
      if (((idx >= 0n) && (idx < al_len(dv)))) {
        return [true, xaireMkF64(al_vec_ref(dv, idx))];
      } else {
        return [null, null];
      }
    } else if (((dv instanceof Float32Array) && (off === 3n))) {
      return [true, xaireMkI64(al_len(dv))];
    } else if (((dv instanceof Int32Array) && (off === 3n))) {
      return [true, xaireMkI64(al_len(dv))];
    } else if (((dv instanceof Uint8Array) && (off === 3n))) {
      return [true, xaireMkI64(al_len(dv))];
    } else if ((stringp(dv) && (off === 6n))) {
      return [true, xaireMkI64(al_len(dv))];
    } else if ((stringp(dv) && al_equal(mty, "i8") && (off >= 14n))) {
      const idx = (off - 14n);
      if (((idx >= 0n) && (idx < al_len(dv)))) {
        return [true, xaireMkIntTyped(al_at(dv, idx), "i8")];
      } else if ((idx === al_len(dv))) {
        return [true, xaireMkIntTyped(0n, "i8")];
      } else {
        return [null, null];
      }
    } else if ((stringp(dv) && al_equal(mty, "i64") && (off >= 14n) && ((off - 14n) < al_len(dv)))) {
      return [true, xaireMkI64(xaireStrWord(dv, (off - 14n), 0n, 1n, 0n))];
    } else if ((mapp(dv) && (off === 3n))) {
      return [true, xaireMkI64(xaireMapCount(dv))];
    } else if ((mapp(dv) && (off === 11n))) {
      if ((xaireMapCount(dv) === 0n)) {
        return [true, null];
      } else {
        return [true, [sym("xaire-hamt-fallback")]];
      }
    } else if ((al_truthy(xaireTagHeadP(dv, sym("xaire-hamt-fallback"))) && (off === 3n))) {
      return [true, xaireMkI64(4294967296n)];
    } else if (((al_eq(dv, true) || ((!(dv === null)) && symbolp(dv))) && al_equal(mty, "val") && (off === 5n))) {
      return [true, (al_eq(dv, true) ? "t" : stringDowncase(symbolToString(dv)))];
    } else if (((!(dv === null)) && symbolp(dv) && (off === 13n))) {
      return [true, xaireMkI64(0n)];
    } else if ((off === -5n)) {
      const st5 = xaireHostTag5Subtag(dv);
      if ((st5 === null)) {
        return [null, null];
      } else {
        const totb = (vecp(dv) ? (16n + (al_len(dv) * 8n)) : (al_truthy(xaireTagHeadP(dv, sym("xaire-struct"))) ? (
          al_equal(nth(1n, dv), "vec")
            ? (16n + (xaireListLen(nth(2n, dv)) * 8n))
            : ((1n + xaireListLen(nth(2n, dv))) * 8n)
        ) : 16n));
        return [true, xaireMkI64(((totb * 256n) + st5))];
      }
    } else {
      return [null, null];
    }
  }
}

/** Fast-path indexed `l.loadx` over host vectors (scale 8, disp 11) and strings (i8, scale 1, disp 14). */
/** @param {unknown} base @param {unknown} idx @param {unknown} scale @param {unknown} disp @param {unknown} mty @param {XaaeGenSet} dgen */
function xaireHostLoadxShortcut(base, idx, scale, disp, mty, dgen) {
  const [okd, dv] = xaireDeref(base, dgen);
  if ((okd === null)) {
    return [sym("err"), dv];
  } else if ((vecp(dv) &&
    al_equal(mty, "val") &&
    (scale === 8n) &&
    (disp === 11n) &&
    (idx >= 0n) &&
    (idx < al_len(dv)))) {
    return [true, al_vec_ref(dv, idx)];
  } else if ((Array.isArray(dv) &&
    al_equal(mty, "i64") &&
    (scale === 8n) &&
    (disp === 11n) &&
    (idx >= 0n) &&
    (idx < al_len(dv)))) {
    return [true, xaireMkI64(al_vec_ref(dv, idx))];
  } else if (((dv instanceof Float64Array) &&
    al_equal(mty, "f64") &&
    (scale === 8n) &&
    (disp === 11n) &&
    (idx >= 0n) &&
    (idx < al_len(dv)))) {
    return [true, xaireMkF64(al_vec_ref(dv, idx))];
  } else if ((stringp(dv) &&
    al_equal(mty, "i8") &&
    (scale === 1n) &&
    (disp === 14n) &&
    (idx >= 0n) &&
    (idx <= al_len(dv)))) {
    return [true, xaireMkIntTyped(((idx < al_len(dv)) ? al_at(dv, idx) : 0n), "i8")];
  } else {
    return [null, null];
  }
}

/** Evaluates 64-bit overflow- and carry/borrow-flagging ops (`l.add.ovf`, `l.sub.ovf`, `l.mul.ovf`, `l.add.c`, `l.sub.c`). */
/** @param {string} op @param {unknown} a @param {unknown} b */
function xaireEvalLOvf(op, a, b) {
  const sa = xaireI64Wrap(a);
  const sb = xaireI64Wrap(b);
  if (al_equal(op, "l.add.ovf")) {
    const sum_2 = (sa + sb);
    const res = xaireI64Wrap(sum_2);
    return [true, [xaireMkI64(res), xaireMkB1(al_bool((!(sum_2 === res))))]];
  } else if (al_equal(op, "l.sub.ovf")) {
    const diff = (sa - sb);
    const res = xaireI64Wrap(diff);
    return [true, [xaireMkI64(res), xaireMkB1(al_bool((!(diff === res))))]];
  } else if (al_equal(op, "l.mul.ovf")) {
    const prod = (sa * sb);
    const res = xaireI64Wrap(prod);
    return [true, [xaireMkI64(res), xaireMkB1(al_bool((!(prod === res))))]];
  } else if (al_equal(op, "l.add.c")) {
    const ua = xaireUwrap(a, 64n);
    const ub = xaireUwrap(b, 64n);
    const usum = (ua + ub);
    const carry = al_bool((usum >= xaireU64Mod()));
    return [true, [xaireMkI64(xaireI64Wrap(usum)), xaireMkB1(carry)]];
  } else if (al_equal(op, "l.sub.c")) {
    const ua = xaireUwrap(a, 64n);
    const ub = xaireUwrap(b, 64n);
    const borrow = al_bool((ua < ub));
    return [true, [xaireMkI64(xaireI64Wrap((ua - ub))), xaireMkB1(borrow)]];
  } else {
    return [null, [sym("trap"), "user", ("unknown ovf op " + op)]];
  }
}

/** Evaluates signed and unsigned 64-bit AIR-L integer comparisons (`l.eq`..`l.uge`) returning a `b1`. */
/** @param {string} op @param {unknown} a @param {unknown} b */
function xaireEvalLCmp(op, a, b) {
  const sa = xaireI64Wrap(a);
  const sb = xaireI64Wrap(b);
  const ua = xaireUwrap(a, 64n);
  const ub = xaireUwrap(b, 64n);
  return xaireMkB1((al_equal(op, "l.eq") ? al_bool((ua === ub)) : (al_equal(op, "l.ne") ? al_bool((!(ua === ub))) : (al_equal(op, "l.lt") ? al_bool((sa < sb)) : (al_equal(op, "l.le") ? al_bool((sa <= sb)) : (al_equal(op, "l.gt") ? al_bool((sa > sb)) : (al_equal(op, "l.ge") ? al_bool((sa >= sb)) : (al_equal(op, "l.ult") ? al_bool((ua < ub)) : (al_equal(op, "l.ule") ? al_bool((ua <= ub)) : (al_equal(op, "l.ugt") ? al_bool((ua > ub)) : (al_equal(op, "l.uge") ? al_bool((ua >= ub)) : null)))))))))));
}

/** Evaluates AIR-L scalar IEEE-754 f64/f32 arithmetic, sqrt, exact FMA, and float/int conversions with INT64_MIN sentinel. */
/** @param {string} op @param {XaaeAnyList} args @param {unknown} d0ty */
function xaireEvalLFloat(op, args, d0ty) {
  const isF32 = al_equal(d0ty, "f32");
  if (al_equal(op, "l.fadd")) {
    if ((xaireListLen(args) < 2n)) {
      return [null, [sym("trap"), "arity", "l.fadd expects 2 args"]];
    } else {
      const [ok1, a] = xaireReqF64(nth(0n, args), op);
      if ((ok1 === null)) {
        return [null, a];
      } else {
        const [ok2, b] = xaireReqF64(nth(1n, args), op);
        if ((ok2 === null)) {
          return [null, b];
        } else {
          const r = (a + b);
          return [true, xaireMkF64((al_truthy(isF32) ? xaireRoundF32(r) : r))];
        }
      }
    }
  } else if (al_equal(op, "l.fsub")) {
    if ((xaireListLen(args) < 2n)) {
      return [null, [sym("trap"), "arity", "l.fsub expects 2 args"]];
    } else {
      const [ok1, a] = xaireReqF64(nth(0n, args), op);
      if ((ok1 === null)) {
        return [null, a];
      } else {
        const [ok2, b] = xaireReqF64(nth(1n, args), op);
        if ((ok2 === null)) {
          return [null, b];
        } else {
          const r = (a - b);
          return [true, xaireMkF64((al_truthy(isF32) ? xaireRoundF32(r) : r))];
        }
      }
    }
  } else if (al_equal(op, "l.fmul")) {
    if ((xaireListLen(args) < 2n)) {
      return [null, [sym("trap"), "arity", "l.fmul expects 2 args"]];
    } else {
      const [ok1, a] = xaireReqF64(nth(0n, args), op);
      if ((ok1 === null)) {
        return [null, a];
      } else {
        const [ok2, b] = xaireReqF64(nth(1n, args), op);
        if ((ok2 === null)) {
          return [null, b];
        } else {
          const r = (a * b);
          return [true, xaireMkF64((al_truthy(isF32) ? xaireRoundF32(r) : r))];
        }
      }
    }
  } else if (al_equal(op, "l.fdiv")) {
    if ((xaireListLen(args) < 2n)) {
      return [null, [sym("trap"), "arity", "l.fdiv expects 2 args"]];
    } else {
      const [ok1, a] = xaireReqF64(nth(0n, args), op);
      if ((ok1 === null)) {
        return [null, a];
      } else {
        const [ok2, b] = xaireReqF64(nth(1n, args), op);
        if ((ok2 === null)) {
          return [null, b];
        } else {
          const r = (a / b);
          return [true, xaireMkF64((al_truthy(isF32) ? xaireRoundF32(r) : r))];
        }
      }
    }
  } else if (al_equal(op, "l.fsqrt")) {
    if ((xaireListLen(args) < 1n)) {
      return [null, [sym("trap"), "arity", "l.fsqrt expects 1 arg"]];
    } else {
      const [ok1, a] = xaireReqF64(nth(0n, args), op);
      if ((ok1 === null)) {
        return [null, a];
      } else {
        const r = f64sqrt(a);
        return [true, xaireMkF64((al_truthy(isF32) ? xaireRoundF32(r) : r))];
      }
    }
  } else if (al_equal(op, "l.fma")) {
    if ((xaireListLen(args) < 3n)) {
      return [null, [sym("trap"), "arity", "l.fma expects 3 args"]];
    } else {
      const [ok1, a] = xaireReqF64(nth(0n, args), op);
      if ((ok1 === null)) {
        return [null, a];
      } else {
        const [ok2, b] = xaireReqF64(nth(1n, args), op);
        if ((ok2 === null)) {
          return [null, b];
        } else {
          const [ok3, c] = xaireReqF64(nth(2n, args), op);
          if ((ok3 === null)) {
            return [null, c];
          } else {
            const r = (al_truthy(isF32) ? xaireF32Fma(a, b, c) : xaireF64Fma(a, b, c));
            return [true, xaireMkF64(r)];
          }
        }
      }
    }
  } else if (al_equal(op, "l.cvt.i64.f64")) {
    if ((xaireListLen(args) < 1n)) {
      return [null, [sym("trap"), "arity", "l.cvt.i64.f64 expects 1 arg"]];
    } else {
      const [ok1, a] = xaireReqF64(nth(0n, args), op);
      if ((ok1 === null)) {
        return [null, a];
      } else {
        return [true, xaireMkI64(xaireCvtF64ToI64(a))];
      }
    }
  } else if (al_equal(op, "l.cvt.f64.i64")) {
    if ((xaireListLen(args) < 1n)) {
      return [null, [sym("trap"), "arity", "l.cvt.f64.i64 expects 1 arg"]];
    } else {
      const [ok1, a] = xaireReqInt(nth(0n, args), op);
      if ((ok1 === null)) {
        return [null, a];
      } else {
        return [true, xaireMkF64(f64(xaireI64Wrap(a)))];
      }
    }
  } else if (al_equal(op, "l.cvt.f32.f64")) {
    if ((xaireListLen(args) < 1n)) {
      return [null, [sym("trap"), "arity", "l.cvt.f32.f64 expects 1 arg"]];
    } else {
      const [ok1, a] = xaireReqF64(nth(0n, args), op);
      if ((ok1 === null)) {
        return [null, a];
      } else {
        return [true, xaireMkF64(xaireRoundF32(a))];
      }
    }
  } else if (al_equal(op, "l.cvt.f64.f32")) {
    if ((xaireListLen(args) < 1n)) {
      return [null, [sym("trap"), "arity", "l.cvt.f64.f32 expects 1 arg"]];
    } else {
      const [ok1, a] = xaireReqF64(nth(0n, args), op);
      if ((ok1 === null)) {
        return [null, a];
      } else {
        return [true, xaireMkF64(a)];
      }
    }
  } else {
    return [null, [sym("trap"), "user", ("unknown float op " + op)]];
  }
}

/**
 * SIMD helpers (float lanes stored as raw bits u64/u32)
 * Decodes a raw binary32 or binary64 SIMD lane bit pattern into a host f64.
 */
/** @param {string} ety @param {unknown} bits @returns {number} */
function xaireSimdLaneToF64(ety, bits) {
  if (al_equal(ety, "f32")) {
    return xaireBits32ToF64(bits);
  } else {
    return xaireBitsToF64(bits);
  }
}

/** Encodes a host f64 into a raw binary32 or binary64 SIMD lane bit pattern. */
/** @param {string} ety @param {number} fv */
function xaireSimdF64ToLane(ety, fv) {
  if (al_equal(ety, "f32")) {
    return xaireF64ToBits32(fv);
  } else {
    return xaireF64ToBits(fv);
  }
}

/** Computes single-lane SIMD addition with binary32/binary64 float rounding or width-masked integer wrap. */
/** @param {string} ety @param {unknown} a @param {unknown} b */
function xaireSimdLaneAdd(ety, a, b) {
  if ((al_equal(ety, "f64") || al_equal(ety, "f32"))) {
    const fa = xaireSimdLaneToF64(ety, a);
    const fb = xaireSimdLaneToF64(ety, b);
    return xaireSimdF64ToLane(ety, (() => {
      const r = (fa + fb);
      if (al_equal(ety, "f32")) {
        return xaireRoundF32(r);
      } else {
        return r;
      }
    })());
  } else {
    return xaireIntWrap((a + b), xaireTypeBits(ety));
  }
}

/** Computes single-lane SIMD multiplication with binary32/binary64 float rounding or width-masked integer wrap. */
/** @param {string} ety @param {unknown} a @param {unknown} b */
function xaireSimdLaneMul(ety, a, b) {
  if ((al_equal(ety, "f64") || al_equal(ety, "f32"))) {
    const fa = xaireSimdLaneToF64(ety, a);
    const fb = xaireSimdLaneToF64(ety, b);
    return xaireSimdF64ToLane(ety, (() => {
      const r = (fa * fb);
      if (al_equal(ety, "f32")) {
        return xaireRoundF32(r);
      } else {
        return r;
      }
    })());
  } else {
    return xaireIntWrap((a * b), xaireTypeBits(ety));
  }
}

/** Computes single-lane SIMD fused multiply-add using exact single-rounding FMA for floats or wrapped int math. */
/** @param {string} ety @param {unknown} a @param {unknown} b @param {unknown} c */
function xaireSimdLaneFma(ety, a, b, c) {
  if ((al_equal(ety, "f64") || al_equal(ety, "f32"))) {
    const fa = xaireSimdLaneToF64(ety, a);
    const fb = xaireSimdLaneToF64(ety, b);
    const fc = xaireSimdLaneToF64(ety, c);
    return xaireSimdF64ToLane(ety, (al_equal(ety, "f32") ? xaireF32Fma(fa, fb, fc) : xaireF64Fma(fa, fb, fc)));
  } else {
    return xaireIntWrap(((a * b) + c), xaireTypeBits(ety));
  }
}

/** Computes single-lane SIMD equality mask (all-ones bitmask on equal non-NaN lanes, 0 otherwise). */
/** @param {string} ety @param {unknown} a @param {unknown} b */
function xaireSimdLaneCmpeq(ety, a, b) {
  if ((al_equal(ety, "f64") || al_equal(ety, "f32"))) {
    const fa = xaireSimdLaneToF64(ety, a);
    const fb = xaireSimdLaneToF64(ety, b);
    const eqp = (al_bool((fa === fa)) && (al_bool((fb === fb)) && al_bool((fa === fb))));
    if (al_truthy(eqp)) {
      if (al_equal(ety, "f32")) {
        return 4294967295n;
      } else {
        return 18446744073709551615n;
      }
    } else {
      return 0n;
    }
  } else if ((a === b)) {
    return -1n;
  } else {
    return 0n;
  }
}

/** Applies a binary lane op (`v.add`, `v.mul`, `v.cmpeq`) pairwise across two SIMD lane lists. */
/** @param {string} op @param {string} ety @param {XaaeAnyList} xs @param {XaaeAnyList} ys @param {XaaeAnyList} acc @returns {XaaeAnyList} */
function xaireSimdMap2(op, ety, xs, ys, acc) {
  if (((xs === null) || (ys === null))) {
    return reverse(acc);
  } else {
    const a = head(xs);
    const b = head(ys);
    const r = (al_equal(op, "v.add") ? xaireSimdLaneAdd(ety, a, b) : (al_equal(op, "v.mul") ? xaireSimdLaneMul(ety, a, b) : xaireSimdLaneCmpeq(ety, a, b)));
    return xaireSimdMap2(op, ety, tail(xs), tail(ys), cons(r, acc));
  }
}

/** Applies `v.or` lane-wise: integer lanes OR their width-wrapped bits, float lanes OR their raw bit patterns. */
function xaireSimdOrLoop(ety, xs, ys, acc) {
  if (((xs === null) || (ys === null))) {
    return reverse(acc);
  } else {
    const r = (
      (al_equal(ety, "f64") || al_equal(ety, "f32"))
        ? xaireU64Or(head(xs), head(ys))
        : (() => {
          const w = xaireTypeBits(ety);
          return xaireIntWrap(xaireU64Or(xaireUwrap(head(xs), w), xaireUwrap(head(ys), w)), w);
        })()
    );
    return xaireSimdOrLoop(ety, tail(xs), tail(ys), cons(r, acc));
  }
}

/** Widens the n low lanes for `v.widen`: f32 bit patterns to f64 bit patterns, i32 lanes (already sign-wrapped) to i64. */
function xaireSimdWidenLoop(sety, dety, xs, n, acc) {
  if (((n <= 0n) || (xs === null))) {
    return reverse(acc);
  } else {
    return xaireSimdWidenLoop(sety, dety, tail(xs), (n - 1n), cons(
      (
        al_equal(dety, "f64")
          ? xaireSimdF64ToLane("f64", xaireSimdLaneToF64(sety, head(xs)))
          : head(xs)
      ),
      acc
    ));
  }
}

/** Drops the first k lanes of a lane list. */
function xaireSimdDrop(xs, k) {
  if (((k <= 0n) || (xs === null))) {
    return xs;
  } else {
    return xaireSimdDrop(tail(xs), (k - 1n));
  }
}

/** Takes the first n lanes of a lane list. */
function xaireSimdTake(xs, n, acc) {
  if (((n <= 0n) || (xs === null))) {
    return reverse(acc);
  } else {
    return xaireSimdTake(tail(xs), (n - 1n), cons(head(xs), acc));
  }
}

/** Applies `xaire-simd-lane-fma` element-wise across three SIMD lane lists for `v.fma`. */
/** @param {string} ety @param {XaaeAnyList} xs @param {XaaeAnyList} ys @param {XaaeAnyList} zs @param {XaaeAnyList} acc @returns {XaaeAnyList} */
function xaireSimdMap3(ety, xs, ys, zs, acc) {
  if (((xs === null) || (ys === null) || (zs === null))) {
    return reverse(acc);
  } else {
    return xaireSimdMap3(ety, tail(xs), tail(ys), tail(zs), cons(xaireSimdLaneFma(ety, head(xs), head(ys), head(zs)), acc));
  }
}

/** Builds a lane list of length n filled with a single broadcast scalar value. */
/** @template A @param {bigint} n @param {A} v @param {readonly A[]} acc @returns {readonly A[]} */
function xaireSimdBcastLoop(n, v, acc) {
  if ((n <= 0n)) {
    return acc;
  } else {
    return xaireSimdBcastLoop((n - 1n), v, cons(v, acc));
  }
}

/** Loads n contiguous little-endian SIMD lanes from virtual memory (keeping float lanes as raw bits). */
/** @param {XaaeMemMap} mem @param {unknown} addr @param {string} ety @param {bigint} eb @param {bigint} i @param {bigint} n @param {XaaeAnyList} acc @returns {XaaeAnyList} */
function xaireSimdLoadLoop(mem, addr, ety, eb, i, n, acc) {
  if ((i >= n)) {
    return reverse(acc);
  } else {
    const raw = (al_equal(ety, "f64") ? xaireReadBytesLeLoop(mem, (addr + (i * eb)), 0n, 8n, 0n) : (al_equal(ety, "f32") ? xaireReadBytesLeLoop(mem, (addr + (i * eb)), 0n, 4n, 0n) : xaireUnwrapInt(xaireMemLoad(mem, (addr + (i * eb)), ety))));
    return xaireSimdLoadLoop(mem, addr, ety, eb, al_wrap((i + 1n)), n, cons(raw, acc));
  }
}

/** Stores SIMD lane values contiguously into virtual memory in little-endian element order. */
/** @param {XaaeMemMap} mem @param {unknown} addr @param {string} ety @param {bigint} eb @param {XaaeAnyList} elems @param {bigint} i @returns {XaaeMemMap} */
function xaireSimdStoreLoop(mem, addr, ety, eb, elems, i) {
  if ((elems === null)) {
    return mem;
  } else {
    const nm = (al_equal(ety, "f64") ? xaireWriteBytesLeLoop(mem, (addr + (i * eb)), head(elems), 0n, 8n) : (al_equal(ety, "f32") ? xaireWriteBytesLeLoop(mem, (addr + (i * eb)), head(elems), 0n, 4n) : xaireMemStore(mem, (addr + (i * eb)), ety, xaireMkI64(head(elems)))));
    return xaireSimdStoreLoop(nm, addr, ety, eb, tail(elems), al_wrap((i + 1n)));
  }
}

/** Packs the sign/MSB bit of each SIMD lane into an integer bitmask for `v.movemask`. */
/** @param {string} ety @param {XaaeAnyList} elems @param {unknown} bit @param {unknown} acc */
function xaireSimdMovemaskLoop(ety, elems, bit, acc) {
  if ((elems === null)) {
    return acc;
  } else {
    const el = head(elems);
    const msb = (al_equal(ety, "f64") ? al_bool((xaireUwrap(el, 64n) >= xaireI64Half())) : (al_equal(ety, "f32") ? al_bool((xaireUwrap(el, 32n) >= 2147483648n)) : al_bool((xaireIntWrap(el, xaireTypeBits(ety)) < 0n))));
    return xaireSimdMovemaskLoop(ety, tail(elems), (bit * 2n), (al_truthy(msb) ? (acc + bit) : acc));
  }
}

/** Verifies that a SIMD vector value matches an optional explicit `(vec ETY LANES)` type operand. */
/** @param {XaaeAnyList} v0 @param {unknown} mty @returns {boolean} */
function xaireSimdVecMatchesMtyP(v0, mty) {
  return (
    al_bool((mty === null)) ||
    (
      pairp(mty) &&
      (
        al_eq(head(mty), sym("vec")) &&
        (al_equal(nth(1n, mty), nth(1n, v0)) && al_bool((nth(2n, mty) === xaireListLen(nth(2n, v0)))))
      )
    )
  );
}

/** Checks whether a horizontal `v.reduce` reduction operator is valid for integer or float lanes. */
/** @param {string} rop @param {boolean} isFl @returns {boolean} */
function xaireSimdReduceOpOkP(rop, isFl) {
  if ((al_equal(rop, "add") || al_equal(rop, "mul") || al_equal(rop, "min") || al_equal(rop, "max"))) {
    return true;
  } else if ((al_equal(rop, "and") || al_equal(rop, "or") || al_equal(rop, "xor"))) {
    return al_bool((!al_truthy(isFl)));
  } else {
    return null;
  }
}

/** Horizontally reduces SIMD lanes via add, mul, min, max, and, or, or xor for `v.reduce`. */
/** @param {string} rop @param {string} ety @param {XaaeAnyList} elems @param {unknown} acc */
function xaireSimdReduceLoop(rop, ety, elems, acc) {
  if ((elems === null)) {
    return acc;
  } else {
    const raw = head(elems);
    const isFl = (al_equal(ety, "f64") || al_equal(ety, "f32"));
    const x = (al_truthy(isFl) ? xaireSimdLaneToF64(ety, raw) : raw);
    const nxt = (al_equal(rop, "mul") ? (
      al_truthy(isFl)
        ? (() => {
          const r = (acc * x);
          if (al_equal(ety, "f32")) {
            return xaireRoundF32(r);
          } else {
            return r;
          }
        })()
        : xaireIntWrap((acc * x), xaireTypeBits(ety))
    ) : (al_equal(rop, "min") ? (al_truthy(isFl) ? ((x < acc) ? x : acc) : ((x < acc) ? x : acc)) : (al_equal(rop, "max") ? (al_truthy(isFl) ? ((x > acc) ? x : acc) : ((x > acc) ? x : acc)) : (al_equal(rop, "and") ? xaireIntWrap(xaireU64And(acc, x), xaireTypeBits(ety)) : (al_equal(rop, "or") ? xaireIntWrap(xaireU64Or(acc, x), xaireTypeBits(ety)) : (al_equal(rop, "xor") ? xaireIntWrap(xaireU64Xor(acc, x), xaireTypeBits(ety)) : (
      al_truthy(isFl)
        ? (() => {
          const r = (acc + x);
          if (al_equal(ety, "f32")) {
            return xaireRoundF32(r);
          } else {
            return r;
          }
        })()
        : xaireIntWrap((acc + x), xaireTypeBits(ety))
    )))))));
    return xaireSimdReduceLoop(rop, ety, tail(elems), nxt);
  }
}

/** Models baseline x86-64 ISA capabilities reported by `l.cpu.has` (avx2, fma, sse2, sse4.2, lzcnt, tzcnt, popcnt, bmi1/2). */
/** @param {string} feat @returns {boolean} */
function xaireCpuHasP(feat) {
  const f = stringDowncase(feat);
  return (
    al_equal(f, "avx2") ||
    (
      al_equal(f, "fma") ||
      (
        al_equal(f, "sse2") ||
        (
          al_equal(f, "sse4.2") ||
          (
            al_equal(f, "lzcnt") ||
            (
              al_equal(f, "tzcnt") ||
              (al_equal(f, "popcnt") || (al_equal(f, "bmi1") || al_equal(f, "bmi2")))
            )
          )
        )
      )
    )
  );
}

/** Separates an optional leading `imm-type` operand from the remaining instruction operands. */
/** @param {XaaeAnyList} args @param {unknown} defaultTy @returns {[unknown, XaaeAnyList]} */
function xaireExtractMtyAndRest(args, defaultTy) {
  if ((pairp(args) && al_eq(head(head(args)), sym("imm-type")))) {
    return cons(nth(1n, head(args)), tail(args));
  } else {
    return cons(defaultTy, args);
  }
}

/** Performs width- and representation-exact equality comparison for atomic `l.cas` (bitwise for floats, width-masked for ints). */
/** @param {unknown} mty @param {unknown} cur @param {unknown} expv @returns {boolean} */
function xaireCasEqP(mty, cur, expv) {
  if (al_equal(mty, "val")) {
    if ((al_truthy(xaireTagHeadP(cur, sym("xaire-href"))) &&
      al_truthy(xaireTagHeadP(expv, sym("xaire-href"))))) {
      return (al_bool((nth(1n, cur) === nth(1n, expv))) && al_bool((nth(2n, cur) === nth(2n, expv))));
    } else {
      return al_eq(cur, expv);
    }
  } else if (al_equal(mty, "f64")) {
    const fc = xaireUnwrapF64(cur);
    const fe = xaireUnwrapF64(expv);
    return (f64p(fc) && (f64p(fe) && al_bool((xaireF64ToBits(fc) === xaireF64ToBits(fe)))));
  } else if (al_equal(mty, "f32")) {
    const fc = xaireUnwrapF64(cur);
    const fe = xaireUnwrapF64(expv);
    return (f64p(fc) && (f64p(fe) && al_bool((xaireF64ToBits32(fc) === xaireF64ToBits32(fe)))));
  } else if (al_equal(mty, "b1")) {
    return al_equal(xaireB1TrueP(cur), xaireB1TrueP(expv));
  } else {
    const w = xaireTypeBits(mty);
    const ic = xaireUnwrapInt(cur);
    const ie = xaireUnwrapInt(expv);
    return (numberp(ic) && (numberp(ie) && al_bool((xaireUwrap(ic, w) === xaireUwrap(ie, w)))));
  }
}

/** Executes AIR-L memory, heap allocation, tagging, atomic RMW/alignment, memcpy/memset (fuel-charged), and TC slot ops. */
/** @param {XaaeAnyList} inst @param {XaaeState} st */
function xaireEvalLMem(inst, st) {
  const op = nth(2n, inst);
  const args = nth(3n, inst);
  const dsts = nth(1n, inst);
  const facts = nth(4n, inst);
  const d0ty = (pairp(dsts) ? nth(1n, head(dsts)) : "i64");
  const fn = xaireStFn(st);
  const blk = xaireStBlk(st);
  const pc = xaireStPc(st);
  const env = xaireStEnv(st);
  const vt = nth(6n, fn);
  const dgen = xaireStDgen(st);
  const agen = xaireStAgen(st);
  const asize = xaireStAsize(st);
  const mem = xaireStMem(st);
  const hp = xaireStHp(st);
  const tc = xaireStTc(st);
  const chkf = xaireStChkf(st);
  const mdata = xaireStData(st);
  if ((al_equal(op, "l.alloc") || al_equal(op, "l.alloc.fill"))) {
    const need = (al_equal(op, "l.alloc.fill") ? 3n : 2n);
    if ((xaireListLen(args) < need)) {
      return [null, [sym("trap"), "arity", (op + " missing args")]];
    } else {
      const [ok, vals] = xaireEvalOps(args, env, mdata, vt);
      if ((ok === null)) {
        return [null, vals];
      } else {
        const [ok1, sz] = xaireReqInt(nth(0n, vals), op);
        if ((ok1 === null)) {
          return [null, sz];
        } else {
          const [ok2, hdr] = xaireReqInt(nth(1n, vals), op);
          if ((ok2 === null)) {
            return [null, hdr];
          } else if ((sz < 0n)) {
            return [null, [sym("trap"), "bounds", "l.alloc negative size"]];
          } else {
            const asz = (() => {
              const a = (al_div((sz + 7n), 8n) * 8n);
              if ((a < 8n)) {
                return 8n;
              } else {
                return a;
              }
            })();
            const words = al_div(asz, 8n);
            const fcost = (al_equal(op, "l.alloc.fill") ? (1n + words) : 1n);
            if (((xaireStFuel(st) - fcost) < 0n)) {
              return [null, [sym("trap"), "fuel", (op + " fuel limit exhausted")]];
            } else {
              const base = hp;
              const nhp = (hp + asz);
              const m1 = xaireMemStore(mem, base, "i64", xaireMkI64(hdr));
              const m2 = (al_equal(op, "l.alloc.fill") ? xaireAllocFillLoop(m1, base, 8n, asz, nth(2n, vals)) : m1);
              const agen1 = (
                (xaireStAstk(st) === null)
                  ? agen
                  : xaireRecordAllocGen(agen, base, 0n, asz, head(head(xaireStAstk(st))))
              );
              const asize1 = mapPut(asize, base, asz);
              const res = xaireMkPtr(base);
              const [ok3, nenv] = xaireBindDstsLoop(dsts, [res], env, facts, chkf, dgen, m2, nth(1n, fn));
              if ((ok3 === null)) {
                return [null, nenv];
              } else {
                return [true, xaireStWithMem(st, al_wrap((pc + 1n)), nenv, agen1, m2, nhp, tc, fcost, asize1)];
              }
            }
          }
        }
      }
    }
  } else if (al_equal(op, "l.tag")) {
    if ((xaireListLen(args) < 2n)) {
      return [null, [sym("trap"), "arity", "l.tag expects 2 args"]];
    } else {
      const [ok, vals] = xaireEvalOps(args, env, mdata, vt);
      if ((ok === null)) {
        return [null, vals];
      } else {
        const [okb, addr] = xaireBaseAddr(nth(0n, vals), dgen, agen);
        if ((okb === null)) {
          return [null, addr];
        } else {
          const tg = xaireUnwrapInt(nth(1n, vals));
          if (((tg === null) || (tg < 0n) || (tg > 7n))) {
            return [null, [sym("trap"), "bounds", "l.tag invalid tag"]];
          } else {
            const [ok2, nenv] = xaireBindDstsLoop(dsts, [xaireMkHref(addr, tg)], env, facts, chkf, dgen, mem, nth(1n, fn));
            if ((ok2 === null)) {
              return [null, nenv];
            } else {
              return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
            }
          }
        }
      }
    }
  } else if (al_equal(op, "l.addr")) {
    if ((xaireListLen(args) < 1n)) {
      return [null, [sym("trap"), "arity", "l.addr expects 1 arg"]];
    } else {
      const [ok, vals] = xaireEvalOps(args, env, mdata, vt);
      if ((ok === null)) {
        return [null, vals];
      } else {
        const v0 = nth(0n, vals);
        const [okd, dv] = xaireDeref(v0, dgen);
        if ((okd === null)) {
          return [null, dv];
        } else {
          const addr = (al_truthy(xaireTagHeadP(dv, sym("xaire-href"))) ? nth(1n, dv) : (al_truthy(xaireTagHeadP(dv, sym("xaire-ptr"))) ? (() => {
            const p = nth(1n, dv);
            return (p - al_mod(p, 8n));
          })() : ((dv === null) ? 0n : (al_truthy(xaireFixnumP(dv)) ? xaireUwrap((dv * 8n), 64n) : 0n))));
          const [ok2, nenv] = xaireBindDstsLoop(dsts, [xaireMkPtr(addr)], env, facts, chkf, dgen, mem, nth(1n, fn));
          if ((ok2 === null)) {
            return [null, nenv];
          } else {
            return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
          }
        }
      }
    }
  } else if ((al_equal(op, "l.load") ||
    al_equal(op, "l.load.imm") ||
    al_equal(op, "l.load.vol") ||
    al_equal(op, "l.load.acq") ||
    al_equal(op, "l.load.sc"))) {
    const mr = xaireExtractMtyAndRest(args, d0ty);
    const mty = head(mr);
    const rem = tail(mr);
    if ((xaireListLen(rem) < 2n)) {
      return [null, [sym("trap"), "arity", (op + " expects base and off")]];
    } else {
      const [ok, vals] = xaireEvalOps(rem, env, mdata, vt);
      if ((ok === null)) {
        return [null, vals];
      } else {
        const [oko, off] = xaireReqInt(nth(1n, vals), op);
        if ((oko === null)) {
          return [null, off];
        } else {
          const [okh, hres] = xaireHostLoadShortcut(op, mty, nth(0n, vals), off, dgen);
          if (al_eq(okh, sym("err"))) {
            return [null, hres];
          } else if ((!(okh === null))) {
            const [ok2, nenv] = xaireBindDstsLoop(dsts, [hres], env, facts, chkf, dgen, mem, nth(1n, fn));
            if ((ok2 === null)) {
              return [null, nenv];
            } else {
              return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
            }
          } else {
            const [okb, baddr] = xaireBaseAddr(nth(0n, vals), dgen, agen);
            if ((okb === null)) {
              return [null, baddr];
            } else {
              const eff = (baddr + off);
              const w = xaireTypeBytes(mty);
              const isAtom = (al_equal(op, "l.load.acq") || al_equal(op, "l.load.sc"));
              const [okl, eff1] = xaireCheckAddrLive(eff, dgen, agen);
              if ((okl === null)) {
                return [null, eff1];
              } else if ((al_truthy(isAtom) && (!(al_mod(eff, w) === 0n)))) {
                return [null, [sym("trap"), "bounds", (op + ": unaligned atomic access")]];
              } else {
                const res = xaireMemLoad(mem, eff, mty);
                const [ok2, nenv] = xaireBindDstsLoop(dsts, [res], env, facts, chkf, dgen, mem, nth(1n, fn));
                if ((ok2 === null)) {
                  return [null, nenv];
                } else {
                  return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
                }
              }
            }
          }
        }
      }
    }
  } else if ((al_equal(op, "l.store") ||
    al_equal(op, "l.store.rel") ||
    al_equal(op, "l.store.sc") ||
    al_equal(op, "l.store.wb"))) {
    const mr = xaireExtractMtyAndRest(args, (al_equal(op, "l.store.wb") ? "val" : null));
    const mty0 = head(mr);
    const rem = tail(mr);
    if ((xaireListLen(rem) < 3n)) {
      return [null, [sym("trap"), "arity", (op + " expects base, off, val")]];
    } else {
      const [ok, vals] = xaireEvalOps(rem, env, mdata, vt);
      if ((ok === null)) {
        return [null, vals];
      } else {
        const mty = ((mty0 === null) ? xaireOpValType(nth(2n, rem), vt) : mty0);
        const [okb, baddr] = xaireBaseAddr(nth(0n, vals), dgen, agen);
        if ((okb === null)) {
          return [null, baddr];
        } else {
          const [oko, off] = xaireReqInt(nth(1n, vals), op);
          if ((oko === null)) {
            return [null, off];
          } else {
            const eff = (baddr + off);
            const w = xaireTypeBytes(mty);
            const isAtom = (al_equal(op, "l.store.rel") || al_equal(op, "l.store.sc"));
            const [okl, eff1] = xaireCheckAddrLive(eff, dgen, agen);
            if ((okl === null)) {
              return [null, eff1];
            } else if ((al_truthy(isAtom) && (!(al_mod(eff, w) === 0n)))) {
              return [null, [sym("trap"), "bounds", (op + ": unaligned atomic access")]];
            } else {
              const [oks, nm] = xaireMemStoreSafe(mem, eff, mty, nth(2n, vals), op);
              if ((oks === null)) {
                return [null, nm];
              } else {
                return [true, xaireStWithMem(st, al_wrap((pc + 1n)), env, agen, nm, hp, tc, 1n, asize)];
              }
            }
          }
        }
      }
    }
  } else if (al_equal(op, "l.loadx")) {
    const mr = xaireExtractMtyAndRest(args, d0ty);
    const mty = head(mr);
    const rem = tail(mr);
    if ((xaireListLen(rem) < 2n)) {
      return [null, [sym("trap"), "arity", "l.loadx expects base and idx"]];
    } else {
      const [ok, vals] = xaireEvalOps(rem, env, mdata, vt);
      if ((ok === null)) {
        return [null, vals];
      } else {
        const [oki, idx] = xaireReqInt(nth(1n, vals), op);
        if ((oki === null)) {
          return [null, idx];
        } else {
          const scale = ((xaireListLen(vals) >= 3n) ? xaireUnwrapInt(nth(2n, vals)) : 8n);
          const disp = ((xaireListLen(vals) >= 4n) ? xaireUnwrapInt(nth(3n, vals)) : 0n);
          if (((scale === null) || (disp === null))) {
            return [null, [sym("trap"), "type", "l.loadx scale/disp must be integer"]];
          } else {
            const [okh, hres] = xaireHostLoadxShortcut(nth(0n, vals), idx, scale, disp, mty, dgen);
            if (al_eq(okh, sym("err"))) {
              return [null, hres];
            } else if ((!(okh === null))) {
              const [ok2, nenv] = xaireBindDstsLoop(dsts, [hres], env, facts, chkf, dgen, mem, nth(1n, fn));
              if ((ok2 === null)) {
                return [null, nenv];
              } else {
                return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
              }
            } else {
              const [okb, baddr] = xaireBaseAddr(nth(0n, vals), dgen, agen);
              if ((okb === null)) {
                return [null, baddr];
              } else {
                const eff = (baddr + ((idx * scale) + disp));
                const [okl, eff1] = xaireCheckAddrLive(eff, dgen, agen);
                if ((okl === null)) {
                  return [null, eff1];
                } else {
                  const res = xaireMemLoad(mem, eff, mty);
                  const [ok2, nenv] = xaireBindDstsLoop(dsts, [res], env, facts, chkf, dgen, mem, nth(1n, fn));
                  if ((ok2 === null)) {
                    return [null, nenv];
                  } else {
                    return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
                  }
                }
              }
            }
          }
        }
      }
    }
  } else if (al_equal(op, "l.storex")) {
    const mr = xaireExtractMtyAndRest(args, null);
    const mty0 = head(mr);
    const rem = tail(mr);
    if ((xaireListLen(rem) < 3n)) {
      return [null, [sym("trap"), "arity", "l.storex expects base, idx, val"]];
    } else {
      const [ok, vals] = xaireEvalOps(rem, env, mdata, vt);
      if ((ok === null)) {
        return [null, vals];
      } else {
        const [okb, baddr] = xaireBaseAddr(nth(0n, vals), dgen, agen);
        if ((okb === null)) {
          return [null, baddr];
        } else {
          const [oki, idx] = xaireReqInt(nth(1n, vals), op);
          if ((oki === null)) {
            return [null, idx];
          } else {
            const nvals = xaireListLen(vals);
            const scale = ((nvals >= 4n) ? xaireUnwrapInt(nth(2n, vals)) : 8n);
            const disp = ((nvals >= 5n) ? xaireUnwrapInt(nth(3n, vals)) : 0n);
            const sval = head(reverse(vals));
            const mty = ((mty0 === null) ? xaireOpValType(head(reverse(rem)), vt) : mty0);
            if (((scale === null) || (disp === null))) {
              return [null, [sym("trap"), "type", "l.storex scale/disp must be integer"]];
            } else {
              const eff = (baddr + ((idx * scale) + disp));
              const [okl, eff1] = xaireCheckAddrLive(eff, dgen, agen);
              if ((okl === null)) {
                return [null, eff1];
              } else {
                const [oks, nm] = xaireMemStoreSafe(mem, eff, mty, sval, op);
                if ((oks === null)) {
                  return [null, nm];
                } else {
                  return [true, xaireStWithMem(st, al_wrap((pc + 1n)), env, agen, nm, hp, tc, 1n, asize)];
                }
              }
            }
          }
        }
      }
    }
  } else if (al_equal(op, "l.cas")) {
    const mr = xaireExtractMtyAndRest(args, d0ty);
    const mty = head(mr);
    const rem = tail(mr);
    if ((xaireListLen(rem) < 4n)) {
      return [null, [sym("trap"), "arity", "l.cas expects base, off, old, new"]];
    } else {
      const [ok, vals] = xaireEvalOps(rem, env, mdata, vt);
      if ((ok === null)) {
        return [null, vals];
      } else {
        const [okb, baddr] = xaireBaseAddr(nth(0n, vals), dgen, agen);
        if ((okb === null)) {
          return [null, baddr];
        } else {
          const [oko, off] = xaireReqInt(nth(1n, vals), op);
          if ((oko === null)) {
            return [null, off];
          } else {
            const eff = (baddr + off);
            const w = xaireTypeBytes(mty);
            const [okl, eff1] = xaireCheckAddrLive(eff, dgen, agen);
            if ((okl === null)) {
              return [null, eff1];
            } else if ((!(al_mod(eff, w) === 0n))) {
              return [null, [sym("trap"), "bounds", "l.cas: unaligned atomic access"]];
            } else {
              const cur = xaireMemLoad(mem, eff, mty);
              const expv = nth(2n, vals);
              const newv = nth(3n, vals);
              const eqp = xaireCasEqP(mty, cur, expv);
              const [oks, nm] = (al_truthy(eqp) ? xaireMemStoreSafe(mem, eff, mty, newv, op) : [true, mem]);
              if ((oks === null)) {
                return [null, nm];
              } else {
                const res = ((xaireListLen(dsts) === 2n) ? [cur, xaireMkB1(eqp)] : [cur]);
                const [ok2, nenv] = xaireBindDstsLoop(dsts, res, env, facts, chkf, dgen, nm, nth(1n, fn));
                if ((ok2 === null)) {
                  return [null, nenv];
                } else {
                  return [true, xaireStWithMem(st, al_wrap((pc + 1n)), nenv, agen, nm, hp, tc, 1n, asize)];
                }
              }
            }
          }
        }
      }
    }
  } else if ((al_equal(op, "l.xchg") || al_equal(op, "l.xadd"))) {
    const mr = xaireExtractMtyAndRest(args, d0ty);
    const mty = head(mr);
    const rem = tail(mr);
    if ((xaireListLen(rem) < 3n)) {
      return [null, [sym("trap"), "arity", (op + " expects base, off, val")]];
    } else {
      const [ok, vals] = xaireEvalOps(rem, env, mdata, vt);
      if ((ok === null)) {
        return [null, vals];
      } else {
        const [okb, baddr] = xaireBaseAddr(nth(0n, vals), dgen, agen);
        if ((okb === null)) {
          return [null, baddr];
        } else {
          const [oko, off] = xaireReqInt(nth(1n, vals), op);
          if ((oko === null)) {
            return [null, off];
          } else {
            const eff = (baddr + off);
            const w = xaireTypeBytes(mty);
            const [okl, eff1] = xaireCheckAddrLive(eff, dgen, agen);
            if ((okl === null)) {
              return [null, eff1];
            } else if ((!(al_mod(eff, w) === 0n))) {
              return [null, [sym("trap"), "bounds", (op + ": unaligned atomic access")]];
            } else if (al_equal(op, "l.xchg")) {
              const cur = xaireMemLoad(mem, eff, mty);
              const arg = nth(2n, vals);
              const [oks, nm] = xaireMemStoreSafe(mem, eff, mty, arg, op);
              if ((oks === null)) {
                return [null, nm];
              } else {
                const [ok2, nenv] = xaireBindDstsLoop(dsts, [cur], env, facts, chkf, dgen, nm, nth(1n, fn));
                if ((ok2 === null)) {
                  return [null, nenv];
                } else {
                  return [true, xaireStWithMem(st, al_wrap((pc + 1n)), nenv, agen, nm, hp, tc, 1n, asize)];
                }
              }
            } else {
              const cur = xaireMemLoad(mem, eff, mty);
              const arg = nth(2n, vals);
              const [oka, ia] = xaireReqInt(arg, op);
              if ((oka === null)) {
                return [null, ia];
              } else {
                const ic = xaireUnwrapInt(cur);
                const newv = xaireMkIntTyped(((numberp(ic) ? ic : 0n) + ia), mty);
                const [oks, nm] = xaireMemStoreSafe(mem, eff, mty, newv, op);
                if ((oks === null)) {
                  return [null, nm];
                } else {
                  const [ok2, nenv] = xaireBindDstsLoop(dsts, [cur], env, facts, chkf, dgen, nm, nth(1n, fn));
                  if ((ok2 === null)) {
                    return [null, nenv];
                  } else {
                    return [true, xaireStWithMem(st, al_wrap((pc + 1n)), nenv, agen, nm, hp, tc, 1n, asize)];
                  }
                }
              }
            }
          }
        }
      }
    }
  } else if (al_equal(op, "l.memcpy")) {
    if ((xaireListLen(args) < 3n)) {
      return [null, [sym("trap"), "arity", "l.memcpy expects 3 args"]];
    } else {
      const [ok, vals] = xaireEvalOps(args, env, mdata, vt);
      if ((ok === null)) {
        return [null, vals];
      } else {
        const [ok1, daddr] = xaireBaseAddr(nth(0n, vals), dgen, agen);
        if ((ok1 === null)) {
          return [null, daddr];
        } else {
          const [ok2, saddr] = xaireBaseAddr(nth(1n, vals), dgen, agen);
          if ((ok2 === null)) {
            return [null, saddr];
          } else {
            const [okn, n] = xaireReqInt(nth(2n, vals), op);
            if ((okn === null)) {
              return [null, n];
            } else if ((n < 0n)) {
              return [null, [sym("trap"), "bounds", "l.memcpy negative length"]];
            } else if (((xaireStFuel(st) - (1n + n)) < 0n)) {
              return [null, [sym("trap"), "fuel", "l.memcpy fuel limit exhausted"]];
            } else {
              const nm = xaireMemcpy(mem, daddr, saddr, n);
              return [true, xaireStWithMem(st, al_wrap((pc + 1n)), env, agen, nm, hp, tc, (1n + n), asize)];
            }
          }
        }
      }
    }
  } else if (al_equal(op, "l.memset")) {
    if ((xaireListLen(args) < 3n)) {
      return [null, [sym("trap"), "arity", "l.memset expects 3 args"]];
    } else {
      const [ok, vals] = xaireEvalOps(args, env, mdata, vt);
      if ((ok === null)) {
        return [null, vals];
      } else {
        const [ok1, daddr] = xaireBaseAddr(nth(0n, vals), dgen, agen);
        if ((ok1 === null)) {
          return [null, daddr];
        } else {
          const [okb, bv] = xaireReqInt(nth(1n, vals), op);
          if ((okb === null)) {
            return [null, bv];
          } else {
            const [okn, n] = xaireReqInt(nth(2n, vals), op);
            if ((okn === null)) {
              return [null, n];
            } else if ((n < 0n)) {
              return [null, [sym("trap"), "bounds", "l.memset negative length"]];
            } else if (((xaireStFuel(st) - (1n + n)) < 0n)) {
              return [null, [sym("trap"), "fuel", "l.memset fuel limit exhausted"]];
            } else {
              const nm = xaireMemsetLoop(mem, daddr, bv, 0n, n);
              return [true, xaireStWithMem(st, al_wrap((pc + 1n)), env, agen, nm, hp, tc, (1n + n), asize)];
            }
          }
        }
      }
    }
  } else if (al_equal(op, "l.tc.load")) {
    const mr = xaireExtractMtyAndRest(args, d0ty);
    const mty = head(mr);
    const rem = tail(mr);
    const nrem = xaireListLen(rem);
    const sname = ((pairp(rem) && pairp(head(rem))) ? nth(1n, head(rem)) : "");
    const sinfo = xaireTcSlotInfo(sname);
    const qw = xaireTcSlotQwords(sname);
    if ((sinfo === null)) {
      return [null, [sym("trap"), "user", ("unknown TC slot: " + sname)]];
    } else if (((!(nrem === 1n)) && (!(nrem === 2n)))) {
      return [null, [sym("trap"), "arity", "l.tc.load expects slot [idx]"]];
    } else {
      const [ok, ivals] = xaireEvalOps(tail(rem), env, mdata, vt);
      if ((ok === null)) {
        return [null, ivals];
      } else {
        const [oki, idx] = (pairp(ivals) ? xaireReqInt(head(ivals), op) : [true, 0n]);
        if ((oki === null)) {
          return [null, idx];
        } else if ((pairp(ivals) && ((idx < 0n) || (idx >= qw)))) {
          return [null, [sym("trap"), "bounds", ("l.tc.load index out of bounds for " + sname)]];
        } else {
          const key = (nth(0n, sinfo) + (idx * 8n));
          const rawV = tc.get(key);
          const res = ((!(rawV === null)) ? rawV : (al_truthy(nth(1n, sinfo)) ? null : (al_equal(mty, "val") ? null : (al_equal(mty, "ptr") ? xaireMkPtr(0n) : (al_equal(mty, "f64") ? xaireMkF64(f64(0n)) : xaireMkI64(0n))))));
          const [ok2, nenv] = xaireBindDstsLoop(dsts, [res], env, facts, chkf, dgen, mem, nth(1n, fn));
          if ((ok2 === null)) {
            return [null, nenv];
          } else {
            return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
          }
        }
      }
    }
  } else if (al_equal(op, "l.tc.store")) {
    const mr = xaireExtractMtyAndRest(args, null);
    const rem = tail(mr);
    const sname = ((pairp(rem) && pairp(head(rem))) ? nth(1n, head(rem)) : "");
    const sinfo = xaireTcSlotInfo(sname);
    const qw = xaireTcSlotQwords(sname);
    if ((sinfo === null)) {
      return [null, [sym("trap"), "user", ("unknown TC slot: " + sname)]];
    } else {
      const [ok, vals] = xaireEvalOps(tail(rem), env, mdata, vt);
      if ((ok === null)) {
        return [null, vals];
      } else if (((xaireListLen(vals) < 1n) || (xaireListLen(vals) > 2n))) {
        return [null, [sym("trap"), "arity", "l.tc.store expects slot [idx] val"]];
      } else {
        const [oki, idx] = ((xaireListLen(vals) === 2n) ? xaireReqInt(nth(0n, vals), op) : [true, 0n]);
        if ((oki === null)) {
          return [null, idx];
        } else if (((xaireListLen(vals) === 2n) && ((idx < 0n) || (idx >= qw)))) {
          return [null, [sym("trap"), "bounds", ("l.tc.store index out of bounds for " + sname)]];
        } else {
          const sv = ((xaireListLen(vals) === 2n) ? nth(1n, vals) : nth(0n, vals));
          const key = (nth(0n, sinfo) + (idx * 8n));
          const ntc = mapPut(tc, key, sv);
          return [true, xaireStWithMem(st, al_wrap((pc + 1n)), env, agen, mem, hp, ntc, 1n, asize)];
        }
      }
    }
  } else {
    return [null, [sym("trap"), "user", ("unhandled mem op " + op)]];
  }
}

/** Initializes payload slots (from offset 8 to limit) of an `l.alloc.fill` allocation with a repeated fill value. */
/** @param {XaaeMemMap} mem @param {unknown} base @param {unknown} off @param {unknown} limit @param {unknown} v @returns {XaaeMemMap} */
function xaireAllocFillLoop(mem, base, off, limit, v) {
  if ((off >= limit)) {
    return mem;
  } else {
    return xaireAllocFillLoop(xaireMemStore(mem, (base + off), "val", v), base, (off + 8n), limit, v);
  }
}

/**
 * Executes AIR-L SIMD vector instructions (`v.load`, `v.store`, `v.broadcast`, `v.add`, `v.mul`, `v.fma`,
 * `v.cmpeq`, `v.movemask`, `v.reduce`, `v.or`, `v.widen`, `v.extract`, and the no-op `v.zeroupper`).
 */
/** @param {XaaeAnyList} inst @param {XaaeState} st */
function xaireEvalSimd(inst, st) {
  const op = nth(2n, inst);
  const args = nth(3n, inst);
  const dsts = nth(1n, inst);
  const facts = nth(4n, inst);
  const d0ty = (pairp(dsts) ? nth(1n, head(dsts)) : null);
  const fn = xaireStFn(st);
  const blk = xaireStBlk(st);
  const pc = xaireStPc(st);
  const env = xaireStEnv(st);
  const vt = nth(6n, fn);
  const dgen = xaireStDgen(st);
  const agen = xaireStAgen(st);
  const mem = xaireStMem(st);
  const chkf = xaireStChkf(st);
  const mdata = xaireStData(st);
  if (al_equal(op, "v.load")) {
    const mr = xaireExtractMtyAndRest(args, d0ty);
    const vty = head(mr);
    const rem = tail(mr);
    if (((!(pairp(vty) && al_eq(head(vty), sym("vec")))) || (xaireListLen(rem) < 2n))) {
      return [null, [sym("trap"), "type", "v.load invalid vector type or args"]];
    } else {
      const ety = nth(1n, vty);
      const lanes = nth(2n, vty);
      const eb = xaireTypeBytes(ety);
      const [ok, vals] = xaireEvalOps(rem, env, mdata, vt);
      if ((ok === null)) {
        return [null, vals];
      } else {
        const [okb, baddr] = xaireBaseAddr(nth(0n, vals), dgen, agen);
        if ((okb === null)) {
          return [null, baddr];
        } else {
          const [oko, off] = xaireReqInt(nth(1n, vals), op);
          if ((oko === null)) {
            return [null, off];
          } else {
            const eff = (baddr + off);
            const [okl, eff1] = xaireCheckAddrLive(eff, dgen, agen);
            if ((okl === null)) {
              return [null, eff1];
            } else {
              const elems = xaireSimdLoadLoop(mem, eff, ety, eb, 0n, lanes, null);
              const res = xaireMkVec(ety, elems);
              const [ok2, nenv] = xaireBindDstsLoop(dsts, [res], env, facts, chkf, dgen, mem, nth(1n, fn));
              if ((ok2 === null)) {
                return [null, nenv];
              } else {
                return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
              }
            }
          }
        }
      }
    }
  } else if (al_equal(op, "v.store")) {
    const mr = xaireExtractMtyAndRest(args, null);
    const rem = tail(mr);
    if ((xaireListLen(rem) < 3n)) {
      return [null, [sym("trap"), "arity", "v.store expects base, off, vec"]];
    } else {
      const [ok, vals] = xaireEvalOps(rem, env, mdata, vt);
      if ((ok === null)) {
        return [null, vals];
      } else if ((!(al_truthy(xaireTagHeadP(nth(2n, vals), sym("xaire-vec")))))) {
        return [null, [sym("trap"), "type", "v.store expects vector value"]];
      } else {
        const [okb, baddr] = xaireBaseAddr(nth(0n, vals), dgen, agen);
        if ((okb === null)) {
          return [null, baddr];
        } else {
          const [oko, off] = xaireReqInt(nth(1n, vals), op);
          if ((oko === null)) {
            return [null, off];
          } else {
            const eff = (baddr + off);
            const vv = nth(2n, vals);
            const ety = nth(1n, vv);
            const elems = nth(2n, vv);
            const [okl, eff1] = xaireCheckAddrLive(eff, dgen, agen);
            if ((okl === null)) {
              return [null, eff1];
            } else {
              const nm = xaireSimdStoreLoop(mem, eff, ety, xaireTypeBytes(ety), elems, 0n);
              return [true, xaireStWithMem(st, al_wrap((pc + 1n)), env, agen, nm, al_vec_ref(st, 11n), al_vec_ref(st, 12n), 1n, al_vec_ref(st, 20n))];
            }
          }
        }
      }
    }
  } else if (al_equal(op, "v.broadcast")) {
    const mr = xaireExtractMtyAndRest(args, d0ty);
    const vty = head(mr);
    const rem = tail(mr);
    if (((!(pairp(vty) && al_eq(head(vty), sym("vec")))) || (xaireListLen(rem) < 1n))) {
      return [null, [sym("trap"), "type", "v.broadcast invalid vector type or args"]];
    } else {
      const ety = nth(1n, vty);
      const lanes = nth(2n, vty);
      const [ok, vals] = xaireEvalOps(rem, env, mdata, vt);
      if ((ok === null)) {
        return [null, vals];
      } else if ((al_equal(ety, "f64") || al_equal(ety, "f32"))) {
        const [okf, fv] = xaireReqF64(nth(0n, vals), op);
        if ((okf === null)) {
          return [null, fv];
        } else {
          const sv = xaireSimdF64ToLane(ety, (al_equal(ety, "f32") ? xaireRoundF32(fv) : fv));
          const res = xaireMkVec(ety, xaireSimdBcastLoop(lanes, sv, null));
          const [ok2, nenv] = xaireBindDstsLoop(dsts, [res], env, facts, chkf, dgen, mem, nth(1n, fn));
          if ((ok2 === null)) {
            return [null, nenv];
          } else {
            return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
          }
        }
      } else {
        const [oki, iv] = xaireReqInt(nth(0n, vals), op);
        if ((oki === null)) {
          return [null, iv];
        } else {
          const sv = xaireIntWrap(iv, xaireTypeBits(ety));
          const res = xaireMkVec(ety, xaireSimdBcastLoop(lanes, sv, null));
          const [ok2, nenv] = xaireBindDstsLoop(dsts, [res], env, facts, chkf, dgen, mem, nth(1n, fn));
          if ((ok2 === null)) {
            return [null, nenv];
          } else {
            return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
          }
        }
      }
    }
  } else if ((al_equal(op, "v.add") || al_equal(op, "v.mul") || al_equal(op, "v.cmpeq"))) {
    if ((xaireListLen(args) < 2n)) {
      return [null, [sym("trap"), "arity", (op + " expects 2 vectors")]];
    } else {
      const [ok, vals] = xaireEvalOps(args, env, mdata, vt);
      if ((ok === null)) {
        return [null, vals];
      } else {
        const v0 = nth(0n, vals);
        const v1 = nth(1n, vals);
        if (((!(al_truthy(xaireTagHeadP(v0, sym("xaire-vec"))))) ||
          (!(al_truthy(xaireTagHeadP(v1, sym("xaire-vec"))))) ||
          (!(al_equal(nth(1n, v0), nth(1n, v1)))) ||
          (!(xaireListLen(nth(2n, v0)) === xaireListLen(nth(2n, v1)))))) {
          return [null, [sym("trap"), "type", (op + " expects matching xaire-vec operands")]];
        } else {
          const ety = nth(1n, v0);
          const res = xaireMkVec(ety, xaireSimdMap2(op, ety, nth(2n, v0), nth(2n, v1), null));
          const [ok2, nenv] = xaireBindDstsLoop(dsts, [res], env, facts, chkf, dgen, mem, nth(1n, fn));
          if ((ok2 === null)) {
            return [null, nenv];
          } else {
            return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
          }
        }
      }
    }
  } else if (al_equal(op, "v.fma")) {
    if ((xaireListLen(args) < 3n)) {
      return [null, [sym("trap"), "arity", "v.fma expects 3 vectors"]];
    } else {
      const [ok, vals] = xaireEvalOps(args, env, mdata, vt);
      if ((ok === null)) {
        return [null, vals];
      } else {
        const v0 = nth(0n, vals);
        const v1 = nth(1n, vals);
        const v2 = nth(2n, vals);
        if (((!(al_truthy(xaireTagHeadP(v0, sym("xaire-vec"))))) ||
          (!(al_truthy(xaireTagHeadP(v1, sym("xaire-vec"))))) ||
          (!(al_truthy(xaireTagHeadP(v2, sym("xaire-vec"))))) ||
          (!(al_equal(nth(1n, v0), nth(1n, v1)))) ||
          (!(al_equal(nth(1n, v0), nth(1n, v2)))))) {
          return [null, [sym("trap"), "type", "v.fma expects matching xaire-vec operands"]];
        } else {
          const ety = nth(1n, v0);
          const res = xaireMkVec(ety, xaireSimdMap3(ety, nth(2n, v0), nth(2n, v1), nth(2n, v2), null));
          const [ok2, nenv] = xaireBindDstsLoop(dsts, [res], env, facts, chkf, dgen, mem, nth(1n, fn));
          if ((ok2 === null)) {
            return [null, nenv];
          } else {
            return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
          }
        }
      }
    }
  } else if (al_equal(op, "v.movemask")) {
    const hasTy = (pairp(args) && al_eq(head(head(args)), sym("imm-type")));
    const mty = (al_truthy(hasTy) ? nth(1n, head(args)) : null);
    const rem = (al_truthy(hasTy) ? tail(args) : args);
    if ((!(xaireListLen(rem) === 1n))) {
      return [null, [sym("trap"), "arity", "v.movemask expects exactly 1 vector"]];
    } else {
      const [ok, vals] = xaireEvalOps(rem, env, mdata, vt);
      if ((ok === null)) {
        return [null, vals];
      } else {
        const v0 = nth(0n, vals);
        if ((!(al_truthy(xaireTagHeadP(v0, sym("xaire-vec")))))) {
          return [null, [sym("trap"), "type", "v.movemask expects xaire-vec"]];
        } else if ((!(al_truthy(xaireSimdVecMatchesMtyP(v0, mty))))) {
          return [null, [sym("trap"), "type", "v.movemask operand mismatches imm-type"]];
        } else {
          const mask = xaireSimdMovemaskLoop(nth(1n, v0), nth(2n, v0), 1n, 0n);
          const [ok2, nenv] = xaireBindDstsLoop(dsts, [xaireMkI64(mask)], env, facts, chkf, dgen, mem, nth(1n, fn));
          if ((ok2 === null)) {
            return [null, nenv];
          } else {
            return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
          }
        }
      }
    }
  } else if (al_equal(op, "v.reduce")) {
    const hasRop = (pairp(args) && al_eq(head(head(args)), sym("imm-sym")));
    const rop = (al_truthy(hasRop) ? stringDowncase(nth(1n, head(args))) : "add");
    const rem0 = (al_truthy(hasRop) ? tail(args) : args);
    const hasTy = (pairp(rem0) && al_eq(head(head(rem0)), sym("imm-type")));
    const mty = (al_truthy(hasTy) ? nth(1n, head(rem0)) : null);
    const rem = (al_truthy(hasTy) ? tail(rem0) : rem0);
    if ((!(xaireListLen(rem) === 1n))) {
      return [null, [sym("trap"), "arity", "v.reduce expects exactly 1 vector"]];
    } else {
      const [ok, vals] = xaireEvalOps(rem, env, mdata, vt);
      if ((ok === null)) {
        return [null, vals];
      } else {
        const v0 = nth(0n, vals);
        if (((!(al_truthy(xaireTagHeadP(v0, sym("xaire-vec"))))) || (nth(2n, v0) === null))) {
          return [null, [sym("trap"), "type", "v.reduce expects non-empty xaire-vec"]];
        } else if ((!(al_truthy(xaireSimdVecMatchesMtyP(v0, mty))))) {
          return [null, [sym("trap"), "type", "v.reduce operand mismatches imm-type"]];
        } else {
          const ety = nth(1n, v0);
          const es = nth(2n, v0);
          const isFl = (al_equal(ety, "f64") || al_equal(ety, "f32"));
          if ((!(al_truthy(xaireSimdReduceOpOkP(rop, isFl))))) {
            return [null, [sym("trap"), "type", ("v.reduce invalid reduction op " + rop)]];
          } else {
            const init = (al_truthy(isFl) ? xaireSimdLaneToF64(ety, head(es)) : head(es));
            const red = xaireSimdReduceLoop(rop, ety, tail(es), init);
            const res = (al_truthy(isFl) ? xaireMkF64(red) : xaireMkIntTyped(red, ety));
            const [ok2, nenv] = xaireBindDstsLoop(dsts, [res], env, facts, chkf, dgen, mem, nth(1n, fn));
            if ((ok2 === null)) {
              return [null, nenv];
            } else {
              return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
            }
          }
        }
      }
    }
  } else if (al_equal(op, "v.or")) {
    if ((xaireListLen(args) < 2n)) {
      return [null, [sym("trap"), "arity", "v.or expects 2 vectors"]];
    } else {
      const [ok, vals] = xaireEvalOps(args, env, mdata, vt);
      if ((ok === null)) {
        return [null, vals];
      } else {
        const v0 = nth(0n, vals);
        const v1 = nth(1n, vals);
        if (((!(al_truthy(xaireTagHeadP(v0, sym("xaire-vec"))))) ||
          (!(al_truthy(xaireTagHeadP(v1, sym("xaire-vec"))))) ||
          (!(al_equal(nth(1n, v0), nth(1n, v1)))) ||
          (!(xaireListLen(nth(2n, v0)) === xaireListLen(nth(2n, v1)))))) {
          return [null, [sym("trap"), "type", "v.or expects matching xaire-vec operands"]];
        } else {
          const ety = nth(1n, v0);
          const res = xaireMkVec(ety, xaireSimdOrLoop(ety, nth(2n, v0), nth(2n, v1), null));
          const [ok2, nenv] = xaireBindDstsLoop(dsts, [res], env, facts, chkf, dgen, mem, nth(1n, fn));
          if ((ok2 === null)) {
            return [null, nenv];
          } else {
            return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
          }
        }
      }
    }
  } else if (al_equal(op, "v.widen")) {
    const mr = xaireExtractMtyAndRest(args, d0ty);
    const vty = head(mr);
    const rem = tail(mr);
    if (((!(pairp(vty) && al_eq(head(vty), sym("vec")))) || (!(xaireListLen(rem) === 1n)))) {
      return [null, [sym("trap"), "type", "v.widen invalid vector type or args"]];
    } else {
      const [ok, vals] = xaireEvalOps(rem, env, mdata, vt);
      if ((ok === null)) {
        return [null, vals];
      } else {
        const v0 = nth(0n, vals);
        if (((!(al_truthy(xaireTagHeadP(v0, sym("xaire-vec"))))) ||
          (xaireListLen(nth(2n, v0)) < nth(2n, vty)))) {
          return [null, [sym("trap"), "type", "v.widen expects a xaire-vec with enough lanes"]];
        } else {
          const res = xaireMkVec(nth(1n, vty), xaireSimdWidenLoop(nth(1n, v0), nth(1n, vty), nth(2n, v0), nth(2n, vty), null));
          const [ok2, nenv] = xaireBindDstsLoop(dsts, [res], env, facts, chkf, dgen, mem, nth(1n, fn));
          if ((ok2 === null)) {
            return [null, nenv];
          } else {
            return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
          }
        }
      }
    }
  } else if (al_equal(op, "v.extract")) {
    const mr = xaireExtractMtyAndRest(args, d0ty);
    const rty = head(mr);
    const rem = tail(mr);
    const kOp = ((pairp(rem) && pairp(tail(rem))) ? nth(1n, rem) : null);
    const k = ((pairp(kOp) && al_eq(head(kOp), sym("imm-i"))) ? nth(1n, kOp) : -1n);
    if (((rty === null) || (k < 0n) || (!(xaireListLen(rem) === 2n)))) {
      return [null, [sym("trap"), "type", "v.extract expects a type, a vector and an immediate index"]];
    } else {
      const [ok, vals] = xaireEvalOpsLoop([head(rem)], env, mdata, vt, null);
      if ((ok === null)) {
        return [null, vals];
      } else {
        const v0 = nth(0n, vals);
        const ety = (al_truthy(xaireTagHeadP(v0, sym("xaire-vec"))) ? nth(1n, v0) : null);
        const es = ((ety === null) ? null : nth(2n, v0));
        const vecP = (pairp(rty) && al_eq(head(rty), sym("vec")));
        const m = (al_truthy(vecP) ? nth(2n, rty) : 1n);
        const first = (k * m);
        if (((ety === null) || ((first + m) > xaireListLen(es)))) {
          return [null, [sym("trap"), "type", "v.extract lane or part out of range"]];
        } else {
          const part = xaireSimdTake(xaireSimdDrop(es, first), m, null);
          const lane = head(part);
          const res = (al_truthy(vecP) ? xaireMkVec(ety, part) : ((al_equal(ety, "f64") || al_equal(ety, "f32")) ? xaireMkF64(xaireSimdLaneToF64(ety, lane)) : xaireMkIntTyped(lane, ety)));
          const [ok2, nenv] = xaireBindDstsLoop(dsts, [res], env, facts, chkf, dgen, mem, nth(1n, fn));
          if ((ok2 === null)) {
            return [null, nenv];
          } else {
            return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
          }
        }
      }
    }
  } else if (al_equal(op, "v.zeroupper")) {
    return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), env)];
  } else {
    return [null, [sym("trap"), "user", ("unknown simd op " + op)]];
  }
}

/** Tests whether a dereferenced scrutinee matches a parsed `switch` / `h.case` key descriptor. */
/** @param {unknown} v @param {XaaeAnyList} kdesc @returns {boolean} */
function xaireMatchSwKeyP(v, kdesc) {
  const ktag = head(kdesc);
  if (al_eq(ktag, sym("k-int"))) {
    const nv = xaireUnwrapStrictInt(v);
    return (numberp(nv) && al_bool((nv === nth(1n, kdesc))));
  } else if (al_eq(ktag, sym("k-sym"))) {
    return (
      al_bool((!(v === null))) &&
      (al_bool((!(al_eq(v, true)))) && (symbolp(v) && al_equal(symbolToString(v), nth(1n, kdesc))))
    );
  } else if (al_eq(ktag, sym("k-str"))) {
    return (stringp(v) && al_equal(v, nth(1n, kdesc)));
  } else if (al_eq(ktag, sym("k-nil"))) {
    return al_bool((v === null));
  } else if (al_eq(ktag, sym("k-t"))) {
    return al_eq(v, true);
  } else {
    return null;
  }
}

/** Scans `switch` / `h.case` arms in order, returning the first matching target block or trailing default `blk-ref`. */
/** @param {unknown} v @param {XaaeAnyList} arms @param {XaaeGenSet} deadGens */
function xaireMatchCaseArms(v, arms, deadGens) {
  if ((arms === null)) {
    return null;
  } else {
    const arm = head(arms);
    if (al_eq(head(arm), sym("sw-arm"))) {
      if (al_truthy(xaireMatchSwKeyP(v, nth(1n, arm)))) {
        return nth(2n, arm);
      } else {
        return xaireMatchCaseArms(v, tail(arms), deadGens);
      }
    } else if (al_eq(head(arm), sym("blk-ref"))) {
      return arm;
    } else {
      return xaireMatchCaseArms(v, tail(arms), deadGens);
    }
  }
}

/** Checks a function's attribute list for `var-results`, indicating variable-arity multi-value return padding. */
/** @param {XaaeAnyList} attrs @returns {boolean} */
function xaireVarResultsP(attrs) {
  if ((attrs === null)) {
    return null;
  } else if (al_equal(xaireIdentStr(head(attrs)), "var-results")) {
    return true;
  } else {
    return xaireVarResultsP(tail(attrs));
  }
}

/** Determines whether a call site should pad/truncate multi-value returns (indirect/MV/builtin calls or `var-results` callees). */
/** @param {XaaeAnyList} calleeFn @param {XaaeState} st @returns {boolean} */
function xaireCallFillsResultsP(calleeFn, st) {
  const ins = al_vec_ref(nth(3n, xaireStBlk(st)), xaireStPc(st));
  const op = nth(2n, ins);
  const args = nth(3n, ins);
  const rname = ((al_equal(op, "call.rt") && pairp(args)) ? nth(1n, head(args)) : null);
  return (
    al_equal(op, "call.clo")
      ? true
      : (
        al_equal(op, "h.mv.call")
          ? true
          : (
            al_equal(rname, "rt_b_funcall")
              ? true
              : (
                al_equal(rname, "rt_b_apply")
                  ? true
                  : al_or(
                    xaireVarResultsP(nth(7n, calleeFn)),
                    () => al_bool((xaireListLen(nth(3n, calleeFn)) >= 1n))
                  )
              )
          )
      )
  );
}

/** Removes any existing occurrence of guard kind `k` from a pending ret-guard list before move-to-front insertion. */
function xaireRgRemove(k, rgs, acc) {
  if ((rgs === null)) {
    return reverse(acc);
  } else if (al_equal(k, head(rgs))) {
    return xaireRgRemove(k, tail(rgs), acc);
  } else {
    return xaireRgRemove(k, tail(rgs), cons(head(rgs), acc));
  }
}

/** Inserts guard kind `k` at the front of the active frame's pending ret-guard list (preserving inner-to-outer order). */
function xaireRgAdd(k, rgs) {
  if ((k === null)) {
    return rgs;
  } else {
    return cons(k, xaireRgRemove(k, rgs, null));
  }
}

/** Extracts the string kind from a terminator's `(attr ret-guard <kind>)` attribute, or nil when absent. */
function xaireTermRetguard(attrs) {
  if ((attrs === null)) {
    return null;
  } else if ((pairp(head(attrs)) &&
    al_equal(xaireIdentStr(head(head(attrs))), "ret-guard") &&
    pairp(tail(head(attrs))))) {
    const v = nth(1n, head(attrs));
    if (stringp(v)) {
      return v;
    } else if (symbolp(v)) {
      return symbolToString(v);
    } else {
      return null;
    }
  } else {
    return xaireTermRetguard(tail(attrs));
  }
}

/** Records a tailcall's ret-guard kind in O(1) space on the top call-stack frame (or a single `'root-rg` frame). */
function xairePushTailRg(rg, st) {
  if ((rg === null)) {
    return st;
  } else {
    const cstk = xaireStCstk(st);
    const ncstk = ((cstk === null) ? [[sym("root-rg"), null, null, null, null, -1n, null, null, [rg]]] : (al_eq(head(head(cstk)), sym("root-rg")) ? (() => {
      const fr = head(cstk);
      return cons(
        [sym("root-rg"), null, null, null, null, -1n, null, null, xaireRgAdd(rg, nth(8n, fr))],
        tail(cstk)
      );
    })() : (al_eq(head(head(cstk)), sym("try-frame")) ? (() => {
      const fr = head(cstk);
      return cons(
        [
          sym("try-frame"),
          nth(1n, fr),
          nth(2n, fr),
          nth(3n, fr),
          nth(4n, fr),
          nth(5n, fr),
          nth(6n, fr),
          nth(7n, fr),
          xaireRgAdd(rg, nth(8n, fr)),
          nth(9n, fr),
          nth(10n, fr),
          nth(11n, fr)
        ],
        tail(cstk)
      );
    })() : (() => {
      const fr = head(cstk);
      return cons(
        [
          nth(0n, fr),
          nth(1n, fr),
          nth(2n, fr),
          nth(3n, fr),
          nth(4n, fr),
          nth(5n, fr),
          nth(6n, fr),
          nth(7n, fr),
          xaireRgAdd(rg, nth(8n, fr))
        ],
        tail(cstk)
      );
    })())));
    return [
      al_vec_ref(st, 0n),
      al_vec_ref(st, 1n),
      al_vec_ref(st, 2n),
      al_vec_ref(st, 3n),
      ncstk,
      al_vec_ref(st, 5n),
      al_vec_ref(st, 6n),
      al_vec_ref(st, 7n),
      al_vec_ref(st, 8n),
      al_vec_ref(st, 9n),
      al_vec_ref(st, 10n),
      al_vec_ref(st, 11n),
      al_vec_ref(st, 12n),
      al_vec_ref(st, 13n),
      al_vec_ref(st, 14n),
      al_vec_ref(st, 15n),
      al_vec_ref(st, 16n),
      al_vec_ref(st, 17n),
      al_vec_ref(st, 18n),
      al_vec_ref(st, 19n),
      al_vec_ref(st, 20n),
      al_vec_ref(st, 21n)
    ];
  }
}

/** Checks a single return value against a pending list of ret-guard kinds in inner-to-outer order, trapping on mismatch. */
function xaireCheckRgsLoop(rgs, v, dgen, mem) {
  if ((rgs === null)) {
    return [true, true];
  } else if (al_equal(head(rgs), "any")) {
    return xaireCheckRgsLoop(tail(rgs), v, dgen, mem);
  } else {
    const [okm, hit] = xaireValIsKindP(v, head(rgs), dgen, mem);
    if ((okm === null)) {
      return [null, hit];
    } else if ((hit === null)) {
      return [null, [sym("trap"), "type", ("ret-guard failed: expected " + head(rgs))]];
    } else {
      return xaireCheckRgsLoop(tail(rgs), v, dgen, mem);
    }
  }
}

/** Truncates multi-value results to one value and runs any pending frame ret-guards before resuming the caller. */
function xaireApplyFrameRgs(rgs, rvals, dgen, mem) {
  if ((rgs === null)) {
    return [true, rvals];
  } else {
    const v0 = (pairp(rvals) ? head(rvals) : null);
    const [ok, err] = xaireCheckRgsLoop(rgs, v0, dgen, mem);
    if ((ok === null)) {
      return [null, err];
    } else {
      return [true, [v0]];
    }
  }
}

/**
 * Invokes an AIR function (with optional active closure), performing O(1) TCO frame replacement
 * on tail calls and trapping if a tail call occurs inside an active catch or arena region.
 */
/** @param {XaaeAnyList} calleeFn @param {XaaeAnyList} argVals @param {unknown} cloV @param {XaaeAnyList} dsts @param {boolean} isTail @param {XaaeState} st */
function xaireExecCallClo(calleeFn, argVals, cloV, dsts, isTail, st) {
  const cfid = xaireStCfid(st);
  const kstk = xaireStKstk(st);
  const astk = xaireStAstk(st);
  if ((al_truthy(isTail) &&
    ((pairp(kstk) && (nth(0n, head(kstk)) === cfid)) ||
      (pairp(astk) && (tail(head(astk)) === cfid))))) {
    return [null, [sym("trap"), "user", "tailcall illegal inside active catch or arena region"]];
  } else {
    const fparams = nth(2n, calleeFn);
    const bmap = nth(4n, calleeFn);
    const entryName = nth(5n, calleeFn);
    const eblk = bmap.get(entryName);
    const [ok, env1] = xaireBindParamsLoop(fparams, argVals, new Map(), xaireStChkf(st), xaireStDgen(st), xaireStMem(st), nth(1n, calleeFn));
    if ((ok === null)) {
      return [null, env1];
    } else {
      const [ok2, env2] = xaireBindParamsLoop(nth(2n, eblk), argVals, env1, xaireStChkf(st), xaireStDgen(st), xaireStMem(st), (nth(1n, calleeFn) + ":entry"));
      if ((ok2 === null)) {
        return [null, env2];
      } else if (al_truthy(isTail)) {
        return [true, [
          calleeFn,
          eblk,
          0n,
          env2,
          al_vec_ref(st, 4n),
          kstk,
          astk,
          al_vec_ref(st, 7n),
          al_vec_ref(st, 8n),
          al_vec_ref(st, 9n),
          al_vec_ref(st, 10n),
          al_vec_ref(st, 11n),
          al_vec_ref(st, 12n),
          (al_vec_ref(st, 13n) - 1n),
          (al_vec_ref(st, 14n) + 1n),
          al_vec_ref(st, 15n),
          al_vec_ref(st, 16n),
          al_vec_ref(st, 17n),
          al_vec_ref(st, 18n),
          cfid,
          al_vec_ref(st, 20n),
          cloV
        ]];
      } else {
        const nfid = al_vec_ref(st, 18n);
        const retFrame = [
          xaireStFn(st),
          xaireStBlk(st),
          al_wrap((xaireStPc(st) + 1n)),
          xaireStEnv(st),
          dsts,
          cfid,
          xaireStCurClo(st),
          xaireCallFillsResultsP(calleeFn, st),
          null
        ];
        return [true, [
          calleeFn,
          eblk,
          0n,
          env2,
          cons(retFrame, al_vec_ref(st, 4n)),
          kstk,
          astk,
          al_vec_ref(st, 7n),
          al_vec_ref(st, 8n),
          al_vec_ref(st, 9n),
          al_vec_ref(st, 10n),
          al_vec_ref(st, 11n),
          al_vec_ref(st, 12n),
          (al_vec_ref(st, 13n) - 1n),
          (al_vec_ref(st, 14n) + 1n),
          al_vec_ref(st, 15n),
          al_vec_ref(st, 16n),
          al_vec_ref(st, 17n),
          (nfid + 1n),
          nfid,
          al_vec_ref(st, 20n),
          cloV
        ]];
      }
    }
  }
}

/** Direct non-closure wrapper around `xaire-exec-call-clo` for `call`, `call.u`, `tailcall`, and `tailcall.u`. */
/** @param {XaaeAnyList} calleeFn @param {XaaeAnyList} argVals @param {XaaeAnyList} dsts @param {boolean} isTail @param {XaaeState} st */
function xaireExecCall(calleeFn, argVals, dsts, isTail, st) {
  return xaireExecCallClo(calleeFn, argVals, null, dsts, isTail, st);
}

/** Left-folds variadic builtin arithmetic (`+`, `-`, `*`) through two-argument runtime routines. */
/** @param {string} rname @param {unknown} acc @param {XaaeAnyList} rest @param {XaaeState} st @caps !try */
function xaireFoldRtBinop(rname, acc, rest, st) {
  if ((rest === null)) {
    return [true, [acc]];
  } else {
    const [ok, r] = xaireCallRt(rname, [acc, head(rest)], st);
    if ((ok === null)) {
      return [null, r];
    } else {
      return xaireFoldRtBinop(rname, head(r), tail(rest), st);
    }
  }
}

/** Puts flat alternating key/value closure arguments into acc for the first-class `map` builtin (rt_b_map_new). */
/** @param {unknown} acc @param {XaaeAnyList} kvs @param {XaaeState} st @caps !try */
function xaireMapNewLoop(acc, kvs, st) {
  if ((kvs === null)) {
    return [true, [acc]];
  } else {
    const [ok, r] = xaireCallRt("rt_b_map_put", [acc, head(kvs), head(tail(kvs))], st);
    if ((ok === null)) {
      return [null, r];
    } else {
      return xaireMapNewLoop(head(r), tail(tail(kvs)), st);
    }
  }
}

/** Translate the spelling of a first-class builtin to a packed runtime label, if it is supported. */
/** @param {string} name @param {bigint} i @param {XaaeStrList} acc @returns {string} */
function xairePackedBuiltinLabel(name, i, acc) {
  if ((i >= al_len(name))) {
    return ("rt_b_" + bytesConcat(reverse(acc)));
  } else {
    const ch = al_at(name, i);
    return xairePackedBuiltinLabel(name, al_wrap((i + 1n)), cons(bytesByte(((ch === 45n) ? 95n : ch)), acc));
  }
}

/** Dispatches `__xa_b_*` first-class builtin closures inside `call.clo`. */
/** @param {string} bname @param {XaaeAnyList} vals @param {XaaeState} st @caps !try */
function xaireCallBuiltinVals(bname, vals, st) {
  const dgen = xaireStDgen(st);
  const astk = xaireStAstk(st);
  const mem = xaireStMem(st);
  if (al_equal(bname, "vec")) {
    return xaireCallRt("rt_b_vec", vals, st);
  } else if (al_equal(bname, "map")) {
    if (((xaireListLen(vals) & 1n) === 1n)) {
      return [null, [sym("trap"), "user", "map expects even number of key/value arguments\n"]];
    } else {
      const [ok0, r0] = xaireCallRt("rt_b_make_map", null, st);
      if ((ok0 === null)) {
        return [null, r0];
      } else {
        return xaireMapNewLoop(head(r0), vals, st);
      }
    }
  } else if (al_equal(bname, "error")) {
    if ((vals === null)) {
      return [null, [sym("trap"), "user", "error"]];
    } else {
      const [okf, parts] = xaireFmtTrapVals(vals, dgen, mem, null);
      if ((okf === null)) {
        return [null, parts];
      } else {
        return [null, [sym("trap"), "user", xaireJoinSp(parts)]];
      }
    }
  } else if (al_equal(bname, "+")) {
    if ((vals === null)) {
      return [true, [0n]];
    } else if ((tail(vals) === null)) {
      return xaireCallRt("rt_add2", [head(vals), 0n], st);
    } else {
      return xaireFoldRtBinop("rt_add2", head(vals), tail(vals), st);
    }
  } else if (al_equal(bname, "-")) {
    if ((vals === null)) {
      return [null, [sym("trap"), "arity", "- expects at least 1 arg"]];
    } else if ((tail(vals) === null)) {
      return xaireCallRt("rt_sub2", [0n, head(vals)], st);
    } else {
      return xaireFoldRtBinop("rt_sub2", head(vals), tail(vals), st);
    }
  } else if (al_equal(bname, "*")) {
    if ((vals === null)) {
      return [true, [1n]];
    } else if ((tail(vals) === null)) {
      return xaireCallRt("rt_mul2", [head(vals), 1n], st);
    } else {
      return xaireFoldRtBinop("rt_mul2", head(vals), tail(vals), st);
    }
  } else if (al_equal(bname, "/")) {
    return xaireCallRt("rt_div2", vals, st);
  } else if (al_equal(bname, "mod")) {
    return xaireCallRt("rt_mod2", vals, st);
  } else if (al_equal(bname, "<")) {
    return xaireCallRt("rt_b_lt", vals, st);
  } else if (al_equal(bname, "<=")) {
    return xaireCallRt("rt_b_le", vals, st);
  } else if (al_equal(bname, ">")) {
    return xaireCallRt("rt_b_gt", vals, st);
  } else if (al_equal(bname, ">=")) {
    return xaireCallRt("rt_b_ge", vals, st);
  } else if (al_equal(bname, "=")) {
    return xaireCallRt("rt_b_num_eq", vals, st);
  } else if (al_equal(bname, "equal")) {
    return xaireCallRt("rt_b_equal", vals, st);
  } else if (al_equal(bname, "eq")) {
    if ((xaireListLen(vals) === 2n)) {
      const [ok1, da] = xaireDerefMem(nth(0n, vals), dgen, mem);
      if ((ok1 === null)) {
        return [null, da];
      } else {
        const [ok2, db] = xaireDerefMem(nth(1n, vals), dgen, mem);
        if ((ok2 === null)) {
          return [null, db];
        } else {
          return [true, [
            ((al_truthy(xaireTagHeadP(da, sym("xaire-href"))) &&
              al_truthy(xaireTagHeadP(db, sym("xaire-href")))) ? (((nth(1n, da) === nth(1n, db)) && (nth(2n, da) === nth(2n, db))) ? true : null) : (al_eq(da, db) ? true : null))
          ]];
        }
      }
    } else {
      return [null, [sym("trap"), "arity", "eq expects 2 args"]];
    }
  } else if (al_equal(bname, "cons")) {
    return xaireCallRt("rt_b_cons", vals, st);
  } else if ((al_equal(bname, "car") ||
    al_equal(bname, "cdr") ||
    al_equal(bname, "caar") ||
    al_equal(bname, "cadr") ||
    al_equal(bname, "cdar") ||
    al_equal(bname, "cddr"))) {
    return xaireRtAccessor(("rt_b_" + bname), vals, dgen, mem);
  } else if (al_equal(bname, "list")) {
    return [true, [xaireWrapArena(vals, astk)]];
  } else if ((al_equal(bname, "not") || al_equal(bname, "null"))) {
    if ((xaireListLen(vals) === 1n)) {
      const [okd, dv] = xaireDerefMem(nth(0n, vals), dgen, mem);
      if ((okd === null)) {
        return [null, dv];
      } else {
        return [true, [((dv === null) ? true : null)]];
      }
    } else {
      return [null, [sym("trap"), "arity", (bname + " expects 1 arg")]];
    }
  } else if (al_equal(bname, "numberp")) {
    return xaireCallRt("rt_b_numberp", vals, st);
  } else if (al_equal(bname, "strbufp")) {
    return xaireCallRt("rt_b_strbufp", vals, st);
  } else if (al_equal(bname, "strbuf-push-byte!")) {
    return xaireCallRt("rt_b_strbuf_push_byte", vals, st);
  } else if (al_equal(bname, "strbuf-push-str!")) {
    return xaireCallRt("rt_b_strbuf_push_str", vals, st);
  } else if (al_equal(bname, "strbuf-push-slice!")) {
    return xaireCallRt("rt_b_strbuf_push_slice", vals, st);
  } else if (al_equal(bname, "strbuf-push-i64!")) {
    return xaireCallRt("rt_b_strbuf_push_i64", vals, st);
  } else if (al_equal(bname, "strbuf-clear!")) {
    return xaireCallRt("rt_b_strbuf_clear", vals, st);
  } else if ((al_equal(bname, "pairp") ||
    al_equal(bname, "stringp") ||
    al_equal(bname, "symbolp") ||
    al_equal(bname, "vecp") ||
    al_equal(bname, "mapp") ||
    al_equal(bname, "f64p") ||
    al_equal(bname, "slicep") ||
    al_equal(bname, "functionp") ||
    al_equal(bname, "pidp") ||
    al_equal(bname, "futurep"))) {
    if ((xaireListLen(vals) === 1n)) {
      const k = (al_equal(bname, "functionp") ? "closure" : (al_equal(bname, "stringp") ? "string" : (al_equal(bname, "mapp") ? "map" : al_sub(bname, 0n, al_wrap((al_len(bname) - 1n))))));
      const [okk, res] = xaireValIsKindP(nth(0n, vals), k, dgen, mem);
      if ((okk === null)) {
        return [null, res];
      } else {
        return [true, [(al_truthy(res) ? true : null)]];
      }
    } else {
      return [null, [sym("trap"), "arity", (bname + " expects 1 arg")]];
    }
  } else if (al_equal(bname, "vec-len")) {
    return xaireCallRt("rt_b_vec_len", vals, st);
  } else if (al_equal(bname, "length")) {
    return xaireCallRt("rt_b_length", vals, st);
  } else if (al_equal(bname, "vec-ref")) {
    return xaireCallRt("rt_b_vec_ref", vals, st);
  } else if (al_equal(bname, "vec-set")) {
    return xaireCallRt("rt_b_vec_set", vals, st);
  } else if ((al_equal(bname, "string-eq-at") || al_equal(bname, "bytes-span-eq"))) {
    return xaireCallRt("rt_b_string_eq_at", vals, st);
  } else if (al_equal(bname, "string-join")) {
    return xaireCallRt("rt_b_string_join", vals, st);
  } else if (al_equal(bname, "string-length")) {
    return xaireCallRt("rt_b_string_length", vals, st);
  } else if (al_equal(bname, "string-find")) {
    return xaireCallRt("rt_b_string_find", vals, st);
  } else if (al_equal(bname, "string-ref")) {
    return xaireCallRt("rt_b_string_ref", vals, st);
  } else if (al_equal(bname, "char-code")) {
    return xaireCallRt("rt_b_char_code", vals, st);
  } else if ((al_equal(bname, "sub") || al_equal(bname, "substring"))) {
    return xaireCallRt("rt_b_substring", vals, st);
  } else if (al_equal(bname, "string-downcase")) {
    return xaireCallRt("rt_b_string_downcase", vals, st);
  } else if (al_equal(bname, "string-to-number")) {
    return xaireCallRt("rt_b_string_to_number", vals, st);
  } else if (al_equal(bname, "string-to-symbol")) {
    return xaireCallRt("rt_b_string_to_symbol", vals, st);
  } else if (al_equal(bname, "sym")) {
    return xaireCallRt("rt_b_sym", vals, st);
  } else if (al_equal(bname, "int")) {
    return xaireCallRt("rt_b_int", vals, st);
  } else if (al_equal(bname, "f64")) {
    return xaireCallRt("rt_b_f64", vals, st);
  } else if (al_equal(bname, "f64->int")) {
    return xaireCallRt("rt_b_f64_to_int", vals, st);
  } else if (al_equal(bname, "f64->str")) {
    return xaireCallRt("rt_b_f64_to_str", vals, st);
  } else if (al_equal(bname, "nth")) {
    return xaireCallRt("rt_b_nth", vals, st);
  } else if ((al_equal(bname, "char-code-at") || al_equal(bname, "byte"))) {
    return xaireCallRt("rt_b_char_code_at", vals, st);
  } else if ((al_equal(bname, "cat") || al_equal(bname, "string-append"))) {
    return xaireCallRt("rt_b_string_append", vals, st);
  } else if (al_equal(bname, "make-map")) {
    return xaireCallRt("rt_b_make_map", vals, st);
  } else if (al_equal(bname, "map-len")) {
    return xaireCallRt("rt_b_map_len", vals, st);
  } else if ((al_equal(bname, "get") || al_equal(bname, "map-get"))) {
    return xaireCallRt("rt_b_map_get", vals, st);
  } else if ((al_equal(bname, "has") || al_equal(bname, "map-has"))) {
    return xaireCallRt("rt_b_map_has", vals, st);
  } else if (al_equal(bname, "map-put")) {
    return xaireCallRt("rt_b_map_put", vals, st);
  } else if (al_equal(bname, "put")) {
    return xaireCallRt("rt_b_put", vals, st);
  } else if (al_equal(bname, "len")) {
    return xaireCallRt("rt_b_len", vals, st);
  } else if (al_equal(bname, "at")) {
    return xaireCallRt("rt_b_at", vals, st);
  } else if (al_equal(bname, "elt")) {
    return xaireCallRt("rt_b_elt", vals, st);
  } else if (al_equal(bname, "append")) {
    return xaireCallRt("rt_b_append", vals, st);
  } else if (al_equal(bname, "assoc")) {
    return xaireCallRt("rt_b_assoc", vals, st);
  } else if (al_equal(bname, "member")) {
    return xaireCallRt("rt_b_member", vals, st);
  } else if (al_equal(bname, "map-keys")) {
    return xaireCallRt("rt_b_map_keys", vals, st);
  } else if ((al_equal(bname, "del") || al_equal(bname, "map-del"))) {
    return xaireCallRt("rt_b_map_del", vals, st);
  } else if (al_equal(bname, "map-from-pairs")) {
    return xaireCallRt("rt_b_map_from_pairs", vals, st);
  } else if (al_equal(bname, "map-merge")) {
    return xaireCallRt("rt_b_map_merge", vals, st);
  } else if (al_equal(bname, "str")) {
    return xaireCallRt("rt_b_str", vals, st);
  } else if (al_equal(bname, "format-sexp")) {
    return xaireCallRt("rt_b_format_sexp", vals, st);
  } else if (al_equal(bname, "format-program")) {
    return xaireCallRt("rt_b_format_program", vals, st);
  } else if (al_equal(bname, "parse-lisp")) {
    return xaireCallRt("rt_b_parse_lisp", vals, st);
  } else if (al_equal(bname, "number-to-string")) {
    return xaireCallRt("rt_b_number_to_string", vals, st);
  } else if (al_equal(bname, "symbol-to-string")) {
    return xaireCallRt("rt_b_symbol_to_string", vals, st);
  } else if (al_equal(bname, "sha256")) {
    return xaireCallRt("rt_b_sha256", vals, st);
  } else if (al_equal(bname, "hmac-sha256")) {
    return xaireCallRt("rt_b_hmac_sha256", vals, st);
  } else if ((al_equal(bname, "fx+") ||
    al_equal(bname, "fx-") ||
    al_equal(bname, "fx*") ||
    al_equal(bname, "fx/") ||
    al_equal(bname, "fxmod") ||
    al_equal(bname, "fx<") ||
    al_equal(bname, "fx>") ||
    al_equal(bname, "fx<=") ||
    al_equal(bname, "fx>=") ||
    al_equal(bname, "fx=") ||
    al_equal(bname, "fxand") ||
    al_equal(bname, "fxor") ||
    al_equal(bname, "fxxor") ||
    al_equal(bname, "fxshl") ||
    al_equal(bname, "fxshr"))) {
    return xaireRtFx(bname, vals, dgen);
  } else if (al_equal(bname, "f64+")) {
    return xaireCallRt("rt_b_f64_add", vals, st);
  } else if (al_equal(bname, "f64-")) {
    return xaireCallRt("rt_b_f64_sub", vals, st);
  } else if (al_equal(bname, "f64*")) {
    return xaireCallRt("rt_b_f64_mul", vals, st);
  } else if (al_equal(bname, "f64/")) {
    return xaireCallRt("rt_b_f64_div", vals, st);
  } else if (al_equal(bname, "f64<")) {
    return xaireCallRt("rt_b_f64_lt", vals, st);
  } else if (al_equal(bname, "f64>")) {
    return xaireCallRt("rt_b_f64_gt", vals, st);
  } else if (al_equal(bname, "f64=")) {
    return xaireCallRt("rt_b_f64_eq", vals, st);
  } else if (al_equal(bname, "f64sqrt")) {
    return xaireCallRt("rt_b_f64_sqrt", vals, st);
  } else if (al_equal(bname, "reverse")) {
    return xaireCallRt("rt_b_reverse", vals, st);
  } else {
    const rname = xairePackedBuiltinLabel(bname, 0n, null);
    const pspec = xairePackedRtSpec(rname);
    if ((!(pspec === null))) {
      return xaireCallPackedRt(rname, pspec, vals, st);
    } else {
      const bspec = xaireByteOp(bname);
      if ((bspec === null)) {
        return [sym("unknown"), null];
      } else {
        return xaireCallByteOp(bspec, vals, st);
      }
    }
  }
}

/**
 * AIR SSA identifiers are strings. Symbol keys keep the result-count
 * tables separate from every identifier the parser can introduce.
 */
/** @param {XaaeEnvMap} env @param {string} kind @param {string} name @param {unknown} count @returns {XaaeEnvMap} */
function xaireSaveResultCount(env, kind, name, count) {
  const counts = al_map_get_or(env, kind, new Map());
  return mapPut(env, kind, mapPut(counts, name, count));
}

/** Looks up a recorded dynamic multi-value result count from an environment's symbol-keyed table. */
/** @param {XaaeEnvMap} env @param {string} kind @param {string} name */
function xaireReadResultCount(env, kind, name) {
  const counts = env.get(kind);
  if ((counts === null)) {
    return null;
  } else {
    return counts.get(name);
  }
}

/** Records the actual returned MV count for multi-destination calls so downstream `catch-result-count` attrs preserve arity. */
/** @param {XaaeAnyList} dsts @param {XaaeAnyList} rvals @param {XaaeEnvMap} env @returns {XaaeEnvMap} */
function xaireSaveCallResultCount(dsts, rvals, env) {
  if (((dsts === null) || (tail(dsts) === null))) {
    return env;
  } else {
    return xaireSaveResultCount(env, sym("xaire-call-results"), nth(0n, head(dsts)), xaireListLen(rvals));
  }
}

/** Returns engine state with its Thread Context slot map replaced, preserving all other fields. */
// local
/** @param {XaaeState} st @param {XaaeMemMap} ntc @returns {XaaeState} */
function xaireStWithTc(st, ntc) {
  return [
    al_vec_ref(st, 0n),
    al_vec_ref(st, 1n),
    al_vec_ref(st, 2n),
    al_vec_ref(st, 3n),
    al_vec_ref(st, 4n),
    al_vec_ref(st, 5n),
    al_vec_ref(st, 6n),
    al_vec_ref(st, 7n),
    al_vec_ref(st, 8n),
    al_vec_ref(st, 9n),
    al_vec_ref(st, 10n),
    al_vec_ref(st, 11n),
    ntc,
    al_vec_ref(st, 13n),
    al_vec_ref(st, 14n),
    al_vec_ref(st, 15n),
    al_vec_ref(st, 16n),
    al_vec_ref(st, 17n),
    al_vec_ref(st, 18n),
    al_vec_ref(st, 19n),
    al_vec_ref(st, 20n),
    al_vec_ref(st, 21n)
  ];
}

/** Scans a block's instruction vector for `l.clo.self` so `call.clo` distinguishes capture-loading lambdas from legacy arg-prepended ones. */
/** @param {XaaeAnyVec} insts @param {bigint} i @param {bigint} n @returns {boolean} */
function xaireInstsHasCloSelfP(insts, i, n) {
  if ((i >= n)) {
    return null;
  } else if (al_equal(nth(2n, al_vec_ref(insts, i)), "l.clo.self")) {
    return true;
  } else {
    return xaireInstsHasCloSelfP(insts, al_wrap((i + 1n)), n);
  }
}

/** Checks whether a parsed AIR function's entry block accesses its closure via `l.clo.self`. */
/** @param {XaaeAnyList} fn @returns {boolean} */
function xaireFnUsesCloSelfP(fn) {
  const eblk = (nth(4n, fn)).get(nth(5n, fn));
  if ((eblk === null)) {
    return null;
  } else {
    const insts = nth(3n, eblk);
    return xaireInstsHasCloSelfP(insts, 0n, al_len(insts));
  }
}

/** Extracts the string error payload from a `(trap kind msg)` tuple for `xa-try`'s `#(err msg)` result. */
/** @param {XaaeAnyList} trapRes @returns {string} */
function xaireTrapErrMsg(trapRes) {
  const m = nth(2n, trapRes);
  if (stringp(m)) {
    return m;
  } else {
    return xaireFormatVal(m);
  }
}

/** Walks the call stack to locate the nearest enclosing `'try-frame` and its outer remainder. */
/** @param {XaaeAnyList} cstk */
function xaireFindTryFrame(cstk) {
  if ((cstk === null)) {
    return [null, null];
  } else if (al_eq(head(head(cstk)), sym("try-frame"))) {
    return [head(cstk), tail(cstk)];
  } else {
    return xaireFindTryFrame(tail(cstk));
  }
}

/** Restores saved caller state from a `'try-frame` while preserving live heap, TC, fuel, and cycle updates. */
/** @param {XaaeAnyList} tf @param {XaaeAnyList} outerCstk @param {XaaeArenaStack} nastk @param {XaaeGenSet} ndgen @param {XaaeState} st @returns {XaaeState} */
function xaireRestoreTrySt(tf, outerCstk, nastk, ndgen, st) {
  return [
    nth(1n, tf),
    nth(2n, tf),
    nth(3n, tf),
    nth(4n, tf),
    outerCstk,
    nth(10n, tf),
    nastk,
    xaireStNgen(st),
    ndgen,
    xaireStAgen(st),
    xaireStMem(st),
    xaireStHp(st),
    xaireStTc(st),
    xaireStFuel(st),
    xaireStCyc(st),
    xaireStData(st),
    xaireStFmap(st),
    xaireStChkf(st),
    xaireStNfid(st),
    nth(5n, tf),
    xaireStAsize(st),
    nth(6n, tf)
  ];
}

/** Unwinds arenas to a specific `'try-frame`'s saved depth and delivers `#(err msg)` to its continuation. */
/** @param {XaaeAnyList} trapRes @param {XaaeAnyList} tf @param {XaaeAnyList} outerCstk @param {XaaeState} st */
function xaireUnwindTrapFrame(trapRes, tf, outerCstk, st) {
  const ua = xaireUnwindArenasTo(xaireStAstk(st), nth(11n, tf), xaireStDgen(st));
  const nastk = head(ua);
  const ndgen = tail(ua);
  const stOut = xaireRestoreTrySt(tf, outerCstk, nastk, ndgen, st);
  const errVec = xaireWrapArena([sym("err"), xaireTrapErrMsg(trapRes)], nastk);
  return xaireReturnRvals([errVec], nth(7n, tf), nth(9n, tf), stOut);
}

/** Catches non-fuel `'trap` outcomes into the nearest enclosing `'try-frame`; passes through `'done`, `'fact-fail`, `"fuel"`, and uncaught traps. */
/** @param {XaaeAnyList} res @param {XaaeState} st */
function xaireUnwindTrap(res, st) {
  if ((pairp(res) && al_eq(head(res), sym("trap")) && (!(al_equal(nth(1n, res), "fuel"))))) {
    const [tf, outerCstk] = xaireFindTryFrame(xaireStCstk(st));
    if ((tf === null)) {
      return [null, res];
    } else {
      return xaireUnwindTrapFrame(res, tf, outerCstk, st);
    }
  } else {
    return [null, res];
  }
}

/**
 * Delivers runtime/builtin return values to the current call's destinations, or directly
 * to the caller frame (popping stale catches and unwinding `'try-frame` boundaries) on tail calls.
 */
/** @param {XaaeAnyList} rvals @param {XaaeAnyList} dsts @param {boolean} isTail @param {XaaeState} st */
function xaireReturnRvals(rvals, dsts, isTail, st) {
  const fn = xaireStFn(st);
  const blk = xaireStBlk(st);
  const pc = xaireStPc(st);
  const env = xaireStEnv(st);
  const dgen = xaireStDgen(st);
  const mem = xaireStMem(st);
  const chkf = xaireStChkf(st);
  if ((!al_truthy(isTail))) {
    const ins = al_vec_ref(nth(3n, blk), pc);
    const facts = nth(4n, ins);
    const [ok2, nenv] = xaireBindDstsLoop(dsts, xaireFitMvVals(rvals, xaireListLen(dsts), null), xaireSaveCallResultCount(dsts, rvals, env), facts, chkf, dgen, mem, nth(1n, fn));
    if ((ok2 === null)) {
      return xaireUnwindTrap(nenv, st);
    } else {
      return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
    }
  } else {
    const cstk = xaireStCstk(st);
    if ((cstk === null)) {
      return [null, cons(sym("done"), xaireReifyMemList(rvals, mem, dgen, null))];
    } else {
      const fr = head(cstk);
      const rgs = nth(8n, fr);
      const [okrg, rvals1] = xaireApplyFrameRgs(rgs, rvals, dgen, mem);
      if (al_eq(head(fr), sym("try-frame"))) {
        if ((okrg === null)) {
          return xaireUnwindTrapFrame(rvals1, fr, tail(cstk), st);
        } else {
          const ua = xaireUnwindArenasTo(xaireStAstk(st), nth(11n, fr), dgen);
          const nastk = head(ua);
          const ndgen = tail(ua);
          const stOut = xaireRestoreTrySt(fr, tail(cstk), nastk, ndgen, st);
          const v0 = (pairp(rvals1) ? head(rvals1) : null);
          const okVec = xaireWrapArena([sym("ok"), v0], nastk);
          return xaireReturnRvals([okVec], nth(7n, fr), nth(9n, fr), stOut);
        }
      } else if ((okrg === null)) {
        return xaireUnwindTrap(rvals1, st);
      } else if (al_eq(head(fr), sym("root-rg"))) {
        return [null, cons(sym("done"), xaireReifyMemList(rvals1, mem, dgen, null))];
      } else {
        const rfn = nth(0n, fr);
        const rblk = nth(1n, fr);
        const rpc = nth(2n, fr);
        const renv = nth(3n, fr);
        const rdsts = nth(4n, fr);
        const rfid = nth(5n, fr);
        const rclo = nth(6n, fr);
        const nkstk = xaireDropCatchesForFrame(xaireStKstk(st), rfid);
        const rins = al_vec_ref(nth(3n, rblk), al_wrap((rpc - 1n)));
        const rfacts = nth(4n, rins);
        const [ok2, nenv] = (
  (rdsts === null)
    ? [true, renv]
    : xaireBindDstsLoop(rdsts, (al_truthy(nth(7n, fr)) ? xaireFitMvVals(rvals1, xaireListLen(rdsts), null) : rvals1), xaireSaveCallResultCount(rdsts, rvals1, renv), rfacts, chkf, dgen, mem, nth(1n, rfn))
);
        if ((ok2 === null)) {
          return xaireUnwindTrap(nenv, st);
        } else {
          return [true, [
            rfn,
            rblk,
            rpc,
            nenv,
            tail(cstk),
            nkstk,
            xaireStAstk(st),
            xaireStNgen(st),
            dgen,
            xaireStAgen(st),
            mem,
            xaireStHp(st),
            xaireStTc(st),
            (xaireStFuel(st) - 1n),
            (xaireStCyc(st) + 1n),
            xaireStData(st),
            xaireStFmap(st),
            chkf,
            al_vec_ref(st, 18n),
            rfid,
            xaireStAsize(st),
            rclo
          ]];
        }
      }
    }
  }
}

/**
 * Updates a raw-f64-struct (hk=120) or raw-i64-struct (hk=152) heap href per rt_vec_set_raw: preserves raw storage
 * in a fresh virtual-heap copy for representable field writes (idx > 0), or materializes a boxed vector otherwise.
 */
/** @param {unknown} addr @param {bigint} hk @param {unknown} idxV @param {unknown} repV @param {string} opname @param {XaaeState} st */
function xaireRawStructSet(addr, hk, idxV, repV, opname, st) {
  const mem = xaireStMem(st);
  const dgen = xaireStDgen(st);
  const astk = xaireStAstk(st);
  const totb = xaireHrefTotb(addr, mem);
  const nfields = al_div((totb - 8n), 8n);
  if ((totb < 16n)) {
    return [null, [sym("trap"), "type", (opname + " expects vec or struct")], st];
  } else {
    const [oki, idx] = xaireResolveIdx(idxV, nfields, opname);
    if ((oki === null)) {
      return [null, idx, st];
    } else {
      const [okv, drep] = xaireDerefMem(repV, dgen, mem);
      if ((okv === null)) {
        return [null, drep, st];
      } else {
        const isF64 = al_bool((hk === 120n));
        const rawOk = (
          (idx > 0n)
            ? (
              al_truthy(isF64)
                ? f64p(drep)
                : (
                  numberp(drep) &&
                  (
                    al_bool((!f64p(drep))) &&
                    (al_bool((drep >= xaireI64Min())) && al_bool((drep <= xaireI64Max())))
                  )
                )
            )
            : null
        );
        if (al_truthy(rawOk)) {
          const base = xaireStHp(st);
          const nhp = (base + totb);
          const m1 = xaireMemcpyWordsLoop(mem, base, addr, 0n, totb);
          const m2 = xaireMemStore(m1, (base + 8n + (idx * 8n)), (al_truthy(isF64) ? "f64" : "i64"), (al_truthy(isF64) ? xaireMkF64(drep) : xaireMkI64(drep)));
          const agen0 = xaireStAgen(st);
          const agen1 = ((astk === null) ? agen0 : xaireRecordAllocGen(agen0, base, 0n, totb, head(head(astk))));
          const asize1 = mapPut(xaireStAsize(st), base, totb);
          const st1 = xaireStWithMem(st, xaireStPc(st), xaireStEnv(st), agen1, m2, nhp, xaireStTc(st), 0n, asize1);
          return [true, xaireMkHref(base, 5n), st1];
        } else {
          const tagV = xaireMemLoad(mem, (addr + 8n), "val");
          const fs = cons(tagV, xaireHrefRawStructFields(mem, addr, 16n, totb, isF64, null));
          const nv = xaireListToVec(xaireListSet(fs, idx, repV));
          return [true, xaireWrapArena(nv, astk), st];
        }
      }
    }
  }
}

/**
 * Executes rt_b_vec_set / rt_fbip_vec_set / rt_b_put with virtual-heap state updates for raw-struct hrefs,
 * delegating all other receivers to xaire-call-rt.
 */
/** @param {string} rname @param {XaaeAnyList} vals @param {XaaeAnyList} dsts @param {boolean} isTail @param {XaaeState} st @caps !try */
function xaireExecVecSetOrPut(rname, vals, dsts, isTail, st) {
  if ((xaireListLen(vals) === 3n)) {
    const [okd, dv] = xaireDerefLiveHref(nth(0n, vals), xaireStDgen(st), xaireStAgen(st));
    if ((okd === null)) {
      return [null, dv];
    } else if ((al_truthy(xaireTagHeadP(dv, sym("xaire-href"))) &&
      (nth(2n, dv) === 5n) &&
      (!(xaireStMem(st) === null)))) {
      const addr = nth(1n, dv);
      const hk = xaireHrefHdrKind(addr, xaireStMem(st));
      if ((al_equal(hk, 120n) || al_equal(hk, 152n))) {
        const [oks, res, st1] = xaireRawStructSet(addr, hk, nth(1n, vals), nth(2n, vals), rname, st);
        if ((oks === null)) {
          return [null, res];
        } else {
          return xaireReturnRvals([res], dsts, isTail, st1);
        }
      } else {
        const [okr, rvals] = xaireCallRt(rname, vals, st);
        if ((okr === null)) {
          return [null, rvals];
        } else {
          return xaireReturnRvals(rvals, dsts, isTail, st);
        }
      }
    } else {
      const [okr, rvals] = xaireCallRt(rname, vals, st);
      if ((okr === null)) {
        return [null, rvals];
      } else {
        return xaireReturnRvals(rvals, dsts, isTail, st);
      }
    }
  } else {
    const [okr, rvals] = xaireCallRt(rname, vals, st);
    if ((okr === null)) {
      return [null, rvals];
    } else {
      return xaireReturnRvals(rvals, dsts, isTail, st);
    }
  }
}

/** Executes `rt_b_write_stdout` / `__xa_b_write-stdout`, emitting raw bytes to stdout (or capturing into TC slot -3 in self-tests) and returning `t`. */
/** @param {XaaeAnyList} vals @param {XaaeAnyList} dsts @param {boolean} isTail @param {XaaeState} st @caps !io */
function xaireExecWriteStdout(vals, dsts, isTail, st) {
  if ((!(xaireListLen(vals) === 1n))) {
    return [null, [sym("trap"), "arity", "rt_b_write_stdout expects 1 arg"]];
  } else {
    const [okd, dv] = xaireDeref(nth(0n, vals), xaireStDgen(st));
    if ((okd === null)) {
      return [null, dv];
    } else if ((!stringp(dv))) {
      return [null, [sym("trap"), "type", "rt_b_write_stdout expects string"]];
    } else {
      const tc = xaireStTc(st);
      const cap = tc.get(-3n);
      const st1 = (
        (pairp(cap) && al_eq(head(cap), sym("capture")))
          ? xaireStWithTc(st, mapPut(tc, -3n, cons(sym("capture"), cons(dv, tail(cap)))))
          : (() => {
            writeStdout(dv);
            return st;
          })()
      );
      const [okr, res] = xaireReturnRvals([true], dsts, isTail, st1);
      if ((!(okr === null))) {
        return [true, res];
      } else {
        return [null, [sym("xaire-halt"), res, xaireStTc(st1)]];
      }
    }
  }
}

/** Executes `rt_b_xa_try` / `__xa_b_xa-try`: validates closure before installing a `'try-frame` catch barrier and invokes the 0-arg thunk. */
/** @param {XaaeAnyList} vals @param {XaaeAnyList} dsts @param {boolean} isTail @param {XaaeState} st @caps (!io !try) */
function xaireExecXaTry(vals, dsts, isTail, st) {
  if ((!(xaireListLen(vals) === 1n))) {
    return [null, [sym("trap"), "arity", "rt_b_xa_try expects 1 arg"]];
  } else {
    const cloV = nth(0n, vals);
    const [ok, dc] = xaireDeref(cloV, xaireStDgen(st));
    if ((ok === null)) {
      return [null, dc];
    } else if ((!(al_truthy(xaireTagHeadP(dc, sym("xaire-clo")))))) {
      return [null, [sym("trap"), "type", "xa-try expects a 0-arg function"]];
    } else {
      const nfid = xaireStNfid(st);
      const tryFid = nfid;
      const astk = xaireStAstk(st);
      const tf = [
        sym("try-frame"),
        xaireStFn(st),
        xaireStBlk(st),
        xaireStPc(st),
        xaireStEnv(st),
        xaireStCfid(st),
        xaireStCurClo(st),
        dsts,
        null,
        isTail,
        xaireStKstk(st),
        xaireListLen(astk)
      ];
      const stTry = [
        xaireStFn(st),
        xaireStBlk(st),
        xaireStPc(st),
        xaireStEnv(st),
        cons(tf, xaireStCstk(st)),
        null,
        astk,
        xaireStNgen(st),
        xaireStDgen(st),
        xaireStAgen(st),
        xaireStMem(st),
        xaireStHp(st),
        xaireStTc(st),
        xaireStFuel(st),
        xaireStCyc(st),
        xaireStData(st),
        xaireStFmap(st),
        xaireStChkf(st),
        (nfid + 1n),
        tryFid,
        xaireStAsize(st),
        xaireStCurClo(st)
      ];
      const [okc, res] = xaireExecCloCall(cloV, null, null, true, stTry);
      if ((!(okc === null))) {
        return [true, res];
      } else {
        return xaireUnwindTrap(res, stTry);
      }
    }
  }
}

/** Evaluates `rt_b_force` by invoking the future's wrapped closure thunk in either tail or non-tail position. */
/** @param {XaaeAnyList} vals @param {XaaeAnyList} dsts @param {boolean} isTail @param {XaaeState} st @caps (!io !try) */
function xaireExecForce(vals, dsts, isTail, st) {
  if ((!(xaireListLen(vals) === 1n))) {
    return [null, [sym("trap"), "arity", "rt_b_force expects 1 arg"]];
  } else {
    const [okd, dv] = xaireDeref(nth(0n, vals), xaireStDgen(st));
    if ((okd === null)) {
      return [null, dv];
    } else if ((!(al_truthy(xaireTagHeadP(dv, sym("xaire-fut")))))) {
      return [null, [sym("trap"), "type", ("rt_b_force: expected future, got " + xaireFormatVal(nth(0n, vals)))]];
    } else {
      const cstk0 = xaireStCstk(st);
      const fid0 = (al_truthy(isTail) ? xaireStCfid(st) : xaireStNfid(st));
      const [okc, nst] = xaireExecCloCall(nth(1n, dv), null, dsts, isTail, st);
      if ((okc === null)) {
        return [okc, nst];
      } else if (al_truthy(isTail)) {
        return [true, xairePushTaskRec(nst, (pairp(cstk0) ? head(cstk0) : null), fid0)];
      } else if ((pairp(xaireStCstk(nst)) &&
        (!(al_eq(xaireStCstk(nst), cstk0))) &&
        al_eq(tail(xaireStCstk(nst)), cstk0))) {
        return [true, xairePushTaskRec(nst, head(xaireStCstk(nst)), fid0)];
      } else {
        return [true, nst];
      }
    }
  }
}

/**
 * True when frame record fr is still on the call stack (compared by identity), i.e. the task returning through it
 * has not returned or unwound yet; a nil record (a tail-forced task of the entry frame) stays live.
 */
/** @param {XaaeAnyList} cstk @returns {boolean} */
function xaireFrameLiveP(fr, cstk) {
  if ((fr === null)) {
    return true;
  } else if ((cstk === null)) {
    return null;
  } else if (al_eq(head(cstk), fr)) {
    return true;
  } else {
    return xaireFrameLiveP(fr, tail(cstk));
  }
}

/** Drops task records (innermost first) whose task already returned or unwound. */
/** @param {XaaeAnyList} recs @param {XaaeAnyList} cstk @returns {XaaeAnyList} */
function xaireLiveTaskRecs(recs, cstk) {
  if ((recs === null)) {
    return null;
  } else if (al_truthy(xaireFrameLiveP(head(head(recs)), cstk))) {
    return recs;
  } else {
    return xaireLiveTaskRecs(tail(recs), cstk);
  }
}

/**
 * Records a forced future body as a task in TC slot -4: (return-frame . first-frame-id), so arenas it opens get the
 * compiled runtime's fresh per-task with-arena budget (xaire-task-arena-depth).
 */
/** @param {XaaeState} st @param {bigint} fid @returns {XaaeState} */
function xairePushTaskRec(st, fr, fid) {
  const tc = xaireStTc(st);
  const live = xaireLiveTaskRecs(al_map_get_or(tc, -4n, null), xaireStCstk(st));
  return xaireStWithTc(st, mapPut(tc, -4n, cons(cons(fr, fid), live)));
}

/** Counts arena entries opened by frames with id >= fid (the frames of the innermost live task). */
/** @param {XaaeArenaStack} astk @param {bigint} fid @param {bigint} acc @returns {bigint} */
function xaireCountArenasFrom(astk, fid, acc) {
  if ((astk === null)) {
    return acc;
  } else if ((tail(head(astk)) >= fid)) {
    return xaireCountArenasFrom(tail(astk), fid, al_wrap((acc + 1n)));
  } else {
    return xaireCountArenasFrom(tail(astk), fid, acc);
  }
}

/**
 * Depth that counts toward the 64-level with-arena limit: all open arenas, or inside a forced future body only the
 * ones opened since that task began (the compiled runtime gives every task a fresh budget).
 */
/** @param {XaaeArenaStack} astk @param {XaaeAnyList} cstk @param {XaaeMemMap} tc @returns {bigint} */
function xaireTaskArenaDepth(astk, cstk, tc) {
  const n = xaireListLen(astk);
  if ((n < 64n)) {
    return n;
  } else {
    const recs = xaireLiveTaskRecs(al_map_get_or(tc, -4n, null), cstk);
    if ((recs === null)) {
      return n;
    } else {
      return xaireCountArenasFrom(astk, tail(head(recs)), 0n);
    }
  }
}

/**
 * Dispatches closure calls to AIR module functions (matching explicit, captured, or self-passing
 * arity) or to `__xa_b_*` builtin routines.
 */
/** @param {unknown} cloV @param {XaaeAnyList} callArgs @param {XaaeAnyList} dsts @param {boolean} isTail @param {XaaeState} st @caps (!io !try) */
function xaireExecCloCall(cloV, callArgs, dsts, isTail, st) {
  const [ok, dc] = xaireDeref(cloV, xaireStDgen(st));
  if ((ok === null)) {
    return [null, dc];
  } else if ((!(al_truthy(xaireTagHeadP(dc, sym("xaire-clo")))))) {
    return [null, [sym("trap"), "type", ("call.clo: expected closure, got " + xaireFormatVal(cloV))]];
  } else {
    const cname = nth(1n, dc);
    const caps = nth(2n, dc);
    const isBclo = (pairp(tail(tail(tail(dc)))) && al_eq(nth(3n, dc), sym("builtin")));
    const callee = (al_truthy(isBclo) ? null : xaireStFmap(st).get(cname));
    if ((!(callee === null))) {
      const nparams = xaireListLen(nth(2n, callee));
      const ncaps = xaireListLen(caps);
      const nargs = xaireListLen(callArgs);
      if ((nparams === nargs)) {
        return xaireExecCallClo(callee, callArgs, cloV, dsts, isTail, st);
      } else if (((ncaps > 0n) && (!al_truthy(xaireFnUsesCloSelfP(callee))) && (nparams === (ncaps + nargs)))) {
        return xaireExecCallClo(callee, xaireAppend(caps, callArgs), cloV, dsts, isTail, st);
      } else if (((ncaps > 0n) && (!al_truthy(xaireFnUsesCloSelfP(callee))) && (nparams === (1n + nargs)))) {
        return xaireExecCallClo(callee, cons(dc, callArgs), cloV, dsts, isTail, st);
      } else {
        return [null, [sym("trap"), "arity", ("call.clo arity mismatch to " + cname)]];
      }
    } else {
      const bargs = xaireAppend(caps, callArgs);
      if (al_equal(cname, "write-stdout")) {
        return xaireExecWriteStdout(bargs, dsts, isTail, st);
      } else if (al_equal(cname, "xa-try")) {
        return xaireExecXaTry(bargs, dsts, isTail, st);
      } else if (al_equal(cname, "force")) {
        return xaireExecForce(bargs, dsts, isTail, st);
      } else if (al_equal(cname, "vec-set")) {
        return xaireExecVecSetOrPut("rt_b_vec_set", bargs, dsts, isTail, st);
      } else if (al_equal(cname, "put")) {
        return xaireExecVecSetOrPut("rt_b_put", bargs, dsts, isTail, st);
      } else if (al_equal(cname, "funcall")) {
        if ((bargs === null)) {
          return [null, [sym("trap"), "arity", "rt_b_funcall expects closure"]];
        } else {
          return xaireExecCloCall(head(bargs), tail(bargs), dsts, isTail, st);
        }
      } else if (al_equal(cname, "apply")) {
        if (((bargs === null) || (tail(bargs) === null))) {
          return [null, [sym("trap"), "arity", "rt_b_apply expects closure and args"]];
        } else {
          const [oka, args] = xaireFlattenApplyArgs(tail(bargs), xaireStDgen(st), xaireStMem(st), null);
          if (al_truthy(oka)) {
            return xaireExecCloCall(head(bargs), args, dsts, isTail, st);
          } else {
            return [null, args];
          }
        }
      } else {
        const [okb, rvals] = xaireCallBuiltinVals(cname, bargs, st);
        if (al_eq(okb, sym("unknown"))) {
          return [null, [sym("trap"), "user", ("call.clo: unknown closure target " + cname)]];
        } else if ((okb === null)) {
          return [null, rvals];
        } else {
          return xaireReturnRvals(rvals, dsts, isTail, st);
        }
      }
    }
  }
}

/** Dereferences and flattens the trailing proper-list argument of `rt_b_apply` into individual call arguments. */
/** @param {unknown} xs @param {XaaeGenSet} dgen @param {XaaeMemMap} mem @param {XaaeAnyList} acc */
function xaireFlattenApplyTail(xs, dgen, mem, acc) {
  const [ok, dv] = xaireDerefMem(xs, dgen, mem);
  if ((ok === null)) {
    return [null, dv];
  } else if ((dv === null)) {
    return [true, reverse(acc)];
  } else if ((pairp(dv) && (!al_truthy(xaireRawP(dv))) && (!al_truthy(xaireSpecialValP(dv))))) {
    const [ok1, el] = xaireDeref(head(dv), dgen);
    if ((ok1 === null)) {
      return [null, el];
    } else {
      return xaireFlattenApplyTail(tail(dv), dgen, mem, cons(el, acc));
    }
  } else {
    return [null, [sym("trap"), "type", "rt_b_apply expects proper list"]];
  }
}

/** Collects leading positional arguments and appends the flattened final list argument for `rt_b_apply`. */
/** @param {XaaeAnyList} args @param {XaaeGenSet} dgen @param {XaaeMemMap} mem @param {XaaeAnyList} acc */
function xaireFlattenApplyArgs(args, dgen, mem, acc) {
  if ((args === null)) {
    return [null, [sym("trap"), "arity", "rt_b_apply expects closure and list"]];
  } else if ((tail(args) === null)) {
    return xaireFlattenApplyTail(head(args), dgen, mem, acc);
  } else {
    return xaireFlattenApplyArgs(tail(args), dgen, mem, cons(head(args), acc));
  }
}

/** Main instruction dispatcher executing one AIR-H or AIR-L non-terminator instruction and returning updated state or a trap. */
// local
/** @param {XaaeAnyList} inst @param {XaaeState} st @caps (!io !try) */
function xaireExecInst(inst, st) {
  const dsts = nth(1n, inst);
  const op = nth(2n, inst);
  const args = nth(3n, inst);
  const facts = nth(4n, inst);
  const fn = xaireStFn(st);
  const blk = xaireStBlk(st);
  const pc = xaireStPc(st);
  const env = xaireStEnv(st);
  const vt = nth(6n, fn);
  const astk = xaireStAstk(st);
  const ngen = xaireStNgen(st);
  const dgen = xaireStDgen(st);
  const mem = xaireStMem(st);
  const chkf = xaireStChkf(st);
  const mdata = xaireStData(st);
  const fmap = xaireStFmap(st);
  switch (head(inst)) {
    case sym("h.const"):
    {
      if ((args === null)) {
        return [null, [sym("trap"), "arity", "h.const expects 1 arg"]];
      } else {
        const op0 = nth(0n, args);
        const t0 = head(op0);
        if (al_eq(t0, sym("imm-i"))) {
          const [ok2, nenv] = xaireBindDstsLoop(dsts, [nth(1n, op0)], env, facts, chkf, dgen, mem, nth(1n, fn));
          if ((ok2 === null)) {
            return [null, nenv];
          } else {
            return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
          }
        } else if (al_eq(t0, sym("imm-f"))) {
          const [ok2, nenv] = xaireBindDstsLoop(dsts, [nth(1n, op0)], env, facts, chkf, dgen, mem, nth(1n, fn));
          if ((ok2 === null)) {
            return [null, nenv];
          } else {
            return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
          }
        } else {
          const [ok, vals] = xaireEvalOps(args, env, mdata, vt);
          if ((ok === null)) {
            return [null, vals];
          } else {
            const [ok2, nenv] = xaireBindDstsLoop(dsts, vals, env, facts, chkf, dgen, mem, nth(1n, fn));
            if ((ok2 === null)) {
              return [null, nenv];
            } else {
              return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
            }
          }
        }
      }
    }
    case sym("h.null?"):
    {
      if ((xaireListLen(args) < 1n)) {
        return [null, [sym("trap"), "arity", "h.null? expects 1 arg"]];
      } else {
        const [ok, vals] = xaireEvalOps(args, env, mdata, vt);
        if ((ok === null)) {
          return [null, vals];
        } else {
          const [okd, dv] = xaireDerefMem(nth(0n, vals), dgen, mem);
          if ((okd === null)) {
            return [null, dv];
          } else {
            const [ok2, nenv] = xaireBindDstsLoop(dsts, [xaireMkB1(al_bool((dv === null)))], env, facts, chkf, dgen, mem, nth(1n, fn));
            if ((ok2 === null)) {
              return [null, nenv];
            } else {
              return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
            }
          }
        }
      }
    }
    case sym("h.is"):
    {
      if (((xaireListLen(args) < 2n) || (!(al_eq(head(nth(0n, args)), sym("imm-kind")))))) {
        return [null, [sym("trap"), "arity", "h.is expects kind and val"]];
      } else {
        const kname = nth(1n, nth(0n, args));
        const [ok, vals] = xaireEvalOps(tail(args), env, mdata, vt);
        if ((ok === null)) {
          return [null, vals];
        } else {
          const [okk, res] = xaireValIsKindP(nth(0n, vals), kname, dgen, mem);
          if ((okk === null)) {
            return [null, res];
          } else {
            const [ok2, nenv] = xaireBindDstsLoop(dsts, [xaireMkB1(res)], env, facts, chkf, dgen, mem, nth(1n, fn));
            if ((ok2 === null)) {
              return [null, nenv];
            } else {
              return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
            }
          }
        }
      }
    }
    case sym("h.check"):
    {
      if (((xaireListLen(args) < 2n) || (!(al_eq(head(nth(0n, args)), sym("imm-kind")))))) {
        return [null, [sym("trap"), "arity", "h.check expects kind and val"]];
      } else {
        const kname = nth(1n, nth(0n, args));
        const [ok, vals] = xaireEvalOps(tail(args), env, mdata, vt);
        if ((ok === null)) {
          return [null, vals];
        } else {
          const [okk, res] = xaireValIsKindP(nth(0n, vals), kname, dgen, mem);
          if ((okk === null)) {
            return [null, res];
          } else if ((res === null)) {
            return [null, [sym("trap"), "type", ("h.check failed: expected " + kname)]];
          } else {
            const [ok2, nenv] = xaireBindDstsLoop(dsts, vals, env, facts, chkf, dgen, mem, nth(1n, fn));
            if ((ok2 === null)) {
              return [null, nenv];
            } else {
              return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
            }
          }
        }
      }
    }
    case sym("h.refine"):
    {
      if (((xaireListLen(args) < 2n) || (!(al_eq(head(nth(1n, args)), sym("imm-fact")))))) {
        return [null, [sym("trap"), "arity", "h.refine expects val and fact"]];
      } else {
        const rfact = nth(1n, nth(1n, args));
        const [ok, val0] = xaireEvalOp(nth(0n, args), env, mdata, vt);
        if ((ok === null)) {
          return [null, val0];
        } else {
          const [okc, err] = (
  al_truthy(chkf)
    ? xaireCheckFact(val0, rfact, env, dgen, mem, (nth(1n, fn) + " h.refine"))
    : [true, null]
);
          if ((okc === null)) {
            return [null, err];
          } else {
            const [ok2, nenv] = xaireBindDstsLoop(dsts, [val0], env, facts, chkf, dgen, mem, nth(1n, fn));
            if ((ok2 === null)) {
              return [null, nenv];
            } else {
              return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
            }
          }
        }
      }
    }
    case sym("h.add"):
    case sym("h.sub"):
    case sym("h.mul"):
    case sym("h.div"):
    case sym("h.mod"):
    {
      if ((xaireListLen(args) < 2n)) {
        return [null, [sym("trap"), "arity", (op + " expects 2 args")]];
      } else {
        const [ok, vals] = xaireEvalOps(args, env, mdata, vt);
        if ((ok === null)) {
          return [null, vals];
        } else {
          const [ok1, dv0] = xaireDerefMem(nth(0n, vals), dgen, mem);
          if ((ok1 === null)) {
            return [null, dv0];
          } else {
            const [ok2, dv1] = xaireDerefMem(nth(1n, vals), dgen, mem);
            if ((ok2 === null)) {
              return [null, dv1];
            } else {
              const [ok3, res] = xaireEvalHNumOp(op, dv0, dv1, astk);
              if ((ok3 === null)) {
                return [null, res];
              } else {
                const [ok4, nenv] = xaireBindDstsLoop(dsts, [res], env, facts, chkf, dgen, mem, nth(1n, fn));
                if ((ok4 === null)) {
                  return [null, nenv];
                } else {
                  return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
                }
              }
            }
          }
        }
      }
    }
    case sym("h.fx.add"):
    case sym("h.fx.sub"):
    case sym("h.fx.mul"):
    case sym("h.fx.div"):
    case sym("h.fx.mod"):
    case sym("h.fx.and"):
    case sym("h.fx.or"):
    case sym("h.fx.xor"):
    case sym("h.fx.shl"):
    case sym("h.fx.shr"):
    {
      if ((xaireListLen(args) < 2n)) {
        return [null, [sym("trap"), "arity", (op + " expects 2 args")]];
      } else {
        const [ok, vals] = xaireEvalOps(args, env, mdata, vt);
        if ((ok === null)) {
          return [null, vals];
        } else {
          const [okd, dvals] = xaireDerefList(vals, dgen, null);
          if ((okd === null)) {
            return [null, dvals];
          } else {
            const [ok3, res] = xaireEvalHFxOp(op, nth(0n, dvals), nth(1n, dvals));
            if ((ok3 === null)) {
              return [null, res];
            } else {
              const [ok4, nenv] = xaireBindDstsLoop(dsts, [res], env, facts, chkf, dgen, mem, nth(1n, fn));
              if ((ok4 === null)) {
                return [null, nenv];
              } else {
                return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
              }
            }
          }
        }
      }
    }
    case sym("h.lt"):
    case sym("h.le"):
    case sym("h.gt"):
    case sym("h.ge"):
    case sym("h.num.eq"):
    case sym("h.fx.eq"):
    case sym("h.fx.lt"):
    case sym("h.fx.le"):
    case sym("h.fx.gt"):
    case sym("h.fx.ge"):
    case sym("h.eq"):
    case sym("h.ne"):
    case sym("h.equal"):
    {
      if ((xaireListLen(args) < 2n)) {
        return [null, [sym("trap"), "arity", (op + " expects 2 args")]];
      } else {
        const [ok, vals] = xaireEvalOps(args, env, mdata, vt);
        if ((ok === null)) {
          return [null, vals];
        } else {
          const [okd, dvals] = xaireDerefList(vals, dgen, null);
          if ((okd === null)) {
            return [null, dvals];
          } else {
            const [ok3, res] = xaireEvalHCmp(op, nth(0n, dvals), nth(1n, dvals), dgen, mem);
            if ((ok3 === null)) {
              return [null, res];
            } else {
              const [ok4, nenv] = xaireBindDstsLoop(dsts, [res], env, facts, chkf, dgen, mem, nth(1n, fn));
              if ((ok4 === null)) {
                return [null, nenv];
              } else {
                return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
              }
            }
          }
        }
      }
    }
    case sym("h.f64.box"):
    {
      if ((xaireListLen(args) < 1n)) {
        return [null, [sym("trap"), "arity", "h.f64.box expects 1 arg"]];
      } else {
        const [ok, vals] = xaireEvalOps(args, env, mdata, vt);
        if ((ok === null)) {
          return [null, vals];
        } else {
          const fv = xaireUnwrapF64(nth(0n, vals));
          if ((!f64p(fv))) {
            return [null, [sym("trap"), "type", "h.f64.box expects f64"]];
          } else {
            const res = xaireWrapArena(fv, astk);
            const [ok2, nenv] = xaireBindDstsLoop(dsts, [res], env, facts, chkf, dgen, mem, nth(1n, fn));
            if ((ok2 === null)) {
              return [null, nenv];
            } else {
              return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
            }
          }
        }
      }
    }
    case sym("h.f64.unbox"):
    {
      if ((xaireListLen(args) < 1n)) {
        return [null, [sym("trap"), "arity", "h.f64.unbox expects 1 arg"]];
      } else {
        const [ok, vals] = xaireEvalOps(args, env, mdata, vt);
        if ((ok === null)) {
          return [null, vals];
        } else {
          const [okd, dv] = xaireDerefMem(nth(0n, vals), dgen, mem);
          if ((okd === null)) {
            return [null, dv];
          } else {
            const fv = (f64p(dv) ? dv : (numberp(dv) ? f64(dv) : null));
            if ((!f64p(fv))) {
              return [null, [sym("trap"), "type", "h.f64.unbox expects boxed f64 or int"]];
            } else {
              const [ok2, nenv] = xaireBindDstsLoop(dsts, [xaireMkF64(fv)], env, facts, chkf, dgen, mem, nth(1n, fn));
              if ((ok2 === null)) {
                return [null, nenv];
              } else {
                return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
              }
            }
          }
        }
      }
    }
    case sym("h.cons"):
    {
      if ((xaireListLen(args) < 2n)) {
        return [null, [sym("trap"), "arity", "h.cons expects 2 args"]];
      } else {
        const [ok, vals] = xaireEvalOps(args, env, mdata, vt);
        if ((ok === null)) {
          return [null, vals];
        } else {
          const res = xaireWrapArena(cons(nth(0n, vals), nth(1n, vals)), astk);
          const [ok2, nenv] = xaireBindDstsLoop(dsts, [res], env, facts, chkf, dgen, mem, nth(1n, fn));
          if ((ok2 === null)) {
            return [null, nenv];
          } else {
            return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
          }
        }
      }
    }
    case sym("h.car"):
    case sym("h.cdr"):
    {
      if ((xaireListLen(args) < 1n)) {
        return [null, [sym("trap"), "arity", (op + " expects 1 arg")]];
      } else {
        const [ok, vals] = xaireEvalOps(args, env, mdata, vt);
        if ((ok === null)) {
          return [null, vals];
        } else {
          const [okd, dv] = xaireDerefMem(nth(0n, vals), dgen, mem);
          if ((okd === null)) {
            return [null, dv];
          } else if ((dv === null)) {
            const [ok2, nenv] = xaireBindDstsLoop(dsts, [null], env, facts, chkf, dgen, mem, nth(1n, fn));
            if ((ok2 === null)) {
              return [null, nenv];
            } else {
              return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
            }
          } else if (((!pairp(dv)) || al_truthy(xaireRawP(dv)) || al_truthy(xaireSpecialValP(dv)))) {
            return [null, [sym("trap"), "type", (op + ": expected pair")]];
          } else {
            const res = (al_equal(op, "h.car") ? head(dv) : tail(dv));
            const [ok2, nenv] = xaireBindDstsLoop(dsts, [res], env, facts, chkf, dgen, mem, nth(1n, fn));
            if ((ok2 === null)) {
              return [null, nenv];
            } else {
              return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
            }
          }
        }
      }
    }
    case sym("h.vec.new"):
    {
      const [ok, vals] = xaireEvalOps(args, env, mdata, vt);
      if ((ok === null)) {
        return [null, vals];
      } else {
        const res = xaireWrapArena(xaireListToVec(vals), astk);
        const [ok2, nenv] = xaireBindDstsLoop(dsts, [res], env, facts, chkf, dgen, mem, nth(1n, fn));
        if ((ok2 === null)) {
          return [null, nenv];
        } else {
          return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
        }
      }
    }
    case sym("h.vec.len"):
    {
      if ((xaireListLen(args) < 1n)) {
        return [null, [sym("trap"), "arity", "h.vec.len expects 1 arg"]];
      } else {
        const [ok, vals] = xaireEvalOps(args, env, mdata, vt);
        if ((ok === null)) {
          return [null, vals];
        } else {
          const [okd, dv] = xaireDeref(nth(0n, vals), dgen);
          if ((okd === null)) {
            return [null, dv];
          } else if (vecp(dv)) {
            const [ok2, nenv] = xaireBindDstsLoop(dsts, [al_len(dv)], env, facts, chkf, dgen, mem, nth(1n, fn));
            if ((ok2 === null)) {
              return [null, nenv];
            } else {
              return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
            }
          } else if (al_truthy(xaireTagHeadP(dv, sym("xaire-struct")))) {
            const [ok2, nenv] = xaireBindDstsLoop(dsts, [xaireListLen(nth(2n, dv))], env, facts, chkf, dgen, mem, nth(1n, fn));
            if ((ok2 === null)) {
              return [null, nenv];
            } else {
              return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
            }
          } else if ((al_truthy(xaireTagHeadP(dv, sym("xaire-href"))) && (nth(2n, dv) === 5n))) {
            const addr = nth(1n, dv);
            const hk = xaireHrefHdrKind(addr, mem);
            const vlen = ((numberp(hk) && (hk === 104n)) ? xaireUnwrapInt(xaireMemLoad(mem, (addr + 8n), "i64")) : ((numberp(hk) && ((hk === 120n) || (hk === 152n))) ? al_div((xaireHrefTotb(addr, mem) - 8n), 8n) : null));
            if ((vlen === null)) {
              return [null, [sym("trap"), "type", "h.vec.len expects vec or struct"]];
            } else {
              const [ok2, nenv] = xaireBindDstsLoop(dsts, [vlen], env, facts, chkf, dgen, mem, nth(1n, fn));
              if ((ok2 === null)) {
                return [null, nenv];
              } else {
                return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
              }
            }
          } else {
            return [null, [sym("trap"), "type", "h.vec.len expects vec or struct"]];
          }
        }
      }
    }
    case sym("h.vec.ref"):
    {
      if ((xaireListLen(args) < 2n)) {
        return [null, [sym("trap"), "arity", "h.vec.ref expects 2 args"]];
      } else {
        const [ok, vals] = xaireEvalOps(args, env, mdata, vt);
        if ((ok === null)) {
          return [null, vals];
        } else {
          const [okd, dv] = xaireDeref(nth(0n, vals), dgen);
          if ((okd === null)) {
            return [null, dv];
          } else if (vecp(dv)) {
            const [oki, idx] = xaireResolveIdx(nth(1n, vals), al_len(dv), "h.vec.ref");
            if ((oki === null)) {
              return [null, idx];
            } else {
              const [ok2, nenv] = xaireBindDstsLoop(dsts, [al_vec_ref(dv, idx)], env, facts, chkf, dgen, mem, nth(1n, fn));
              if ((ok2 === null)) {
                return [null, nenv];
              } else {
                return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
              }
            }
          } else if (al_truthy(xaireTagHeadP(dv, sym("xaire-struct")))) {
            const fs = nth(2n, dv);
            const [oki, idx] = xaireResolveIdx(nth(1n, vals), xaireListLen(fs), "h.vec.ref");
            if ((oki === null)) {
              return [null, idx];
            } else {
              const [ok2, nenv] = xaireBindDstsLoop(dsts, [nth(idx, fs)], env, facts, chkf, dgen, mem, nth(1n, fn));
              if ((ok2 === null)) {
                return [null, nenv];
              } else {
                return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
              }
            }
          } else if ((al_truthy(xaireTagHeadP(dv, sym("xaire-href"))) && (nth(2n, dv) === 5n))) {
            const addr = nth(1n, dv);
            const hk = xaireHrefHdrKind(addr, mem);
            if ((numberp(hk) && (hk === 104n))) {
              const vlen = xaireUnwrapInt(xaireMemLoad(mem, (addr + 8n), "i64"));
              const [oki, idx] = xaireResolveIdx(nth(1n, vals), vlen, "h.vec.ref");
              if ((oki === null)) {
                return [null, idx];
              } else {
                const [ok2, nenv] = xaireBindDstsLoop(dsts, [xaireMemLoad(mem, (addr + 16n + (idx * 8n)), "val")], env, facts, chkf, dgen, mem, nth(1n, fn));
                if ((ok2 === null)) {
                  return [null, nenv];
                } else {
                  return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
                }
              }
            } else if ((numberp(hk) && ((hk === 120n) || (hk === 152n)))) {
              const nfields = al_div((xaireHrefTotb(addr, mem) - 8n), 8n);
              const [oki, idx] = xaireResolveIdx(nth(1n, vals), nfields, "h.vec.ref");
              if ((oki === null)) {
                return [null, idx];
              } else {
                const rv = ((idx === 0n) ? xaireMemLoad(mem, (addr + 8n), "val") : ((hk === 120n) ? xaireWrapArena(xaireUnwrapF64(xaireMemLoad(mem, (addr + 16n + ((idx - 1n) * 8n)), "f64")), astk) : (() => {
                  const iv = xaireUnwrapInt(xaireMemLoad(mem, (addr + 16n + ((idx - 1n) * 8n)), "i64"));
                  if (al_truthy(xaireFixnumP(iv))) {
                    return iv;
                  } else {
                    return xaireWrapArena(iv, astk);
                  }
                })()));
                const [ok2, nenv] = xaireBindDstsLoop(dsts, [rv], env, facts, chkf, dgen, mem, nth(1n, fn));
                if ((ok2 === null)) {
                  return [null, nenv];
                } else {
                  return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
                }
              }
            } else {
              return [null, [sym("trap"), "type", "h.vec.ref expects vec or struct"]];
            }
          } else {
            return [null, [sym("trap"), "type", "h.vec.ref expects vec or struct"]];
          }
        }
      }
    }
    case sym("h.vec.set"):
    case sym("h.vec.set.reuse"):
    {
      if ((xaireListLen(args) < 3n)) {
        return [null, [sym("trap"), "arity", (op + " expects 3 args")]];
      } else {
        const [ok, vals] = xaireEvalOps(args, env, mdata, vt);
        if ((ok === null)) {
          return [null, vals];
        } else {
          const [okd, dv] = xaireDerefLiveHref(nth(0n, vals), dgen, xaireStAgen(st));
          if ((okd === null)) {
            return [null, dv];
          } else if (vecp(dv)) {
            const [oki, idx] = xaireResolveIdx(nth(1n, vals), al_len(dv), op);
            if ((oki === null)) {
              return [null, idx];
            } else {
              const res = xaireWrapArena(vecSet(dv, idx, nth(2n, vals)), astk);
              const [ok2, nenv] = xaireBindDstsLoop(dsts, [res], env, facts, chkf, dgen, mem, nth(1n, fn));
              if ((ok2 === null)) {
                return [null, nenv];
              } else {
                return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
              }
            }
          } else if (al_truthy(xaireTagHeadP(dv, sym("xaire-struct")))) {
            const fs = nth(2n, dv);
            const sk = nth(1n, dv);
            const [oki, idx] = xaireResolveIdx(nth(1n, vals), xaireListLen(fs), op);
            if ((oki === null)) {
              return [null, idx];
            } else {
              const [okv, drep] = xaireDerefMem(nth(2n, vals), dgen, mem);
              if ((okv === null)) {
                return [null, drep];
              } else {
                const keepRaw = (al_equal(sk, "raw-f64-struct") ? (al_bool((idx > 0n)) && f64p(drep)) : (al_equal(sk, "raw-i64-struct") ? (
                  al_bool((idx > 0n)) &&
                  (
                    numberp(drep) &&
                    (
                      al_bool((!f64p(drep))) &&
                      (al_bool((drep >= xaireI64Min())) && al_bool((drep <= xaireI64Max())))
                    )
                  )
                ) : true));
                const nfs = xaireListSet(fs, idx, nth(2n, vals));
                const res = xaireWrapArena((al_truthy(keepRaw) ? xaireMkStruct(sk, nfs) : xaireListToVec(nfs)), astk);
                const [ok2, nenv] = xaireBindDstsLoop(dsts, [res], env, facts, chkf, dgen, mem, nth(1n, fn));
                if ((ok2 === null)) {
                  return [null, nenv];
                } else {
                  return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
                }
              }
            }
          } else if ((al_truthy(xaireTagHeadP(dv, sym("xaire-href"))) && (nth(2n, dv) === 5n) && (!(mem === null)))) {
            const addr = nth(1n, dv);
            const hk = xaireHrefHdrKind(addr, mem);
            if ((numberp(hk) && (hk === 104n))) {
              const vlen = xaireUnwrapInt(xaireMemLoad(mem, (addr + 8n), "i64"));
              const [oki, idx] = xaireResolveIdx(nth(1n, vals), vlen, op);
              if ((oki === null)) {
                return [null, idx];
              } else {
                const nv = xaireListToVec(xaireHrefVecToList(mem, addr, 0n, vlen, null));
                const res = xaireWrapArena(vecSet(nv, idx, nth(2n, vals)), astk);
                const [ok2, nenv] = xaireBindDstsLoop(dsts, [res], env, facts, chkf, dgen, mem, nth(1n, fn));
                if ((ok2 === null)) {
                  return [null, nenv];
                } else {
                  return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
                }
              }
            } else if ((numberp(hk) && ((hk === 120n) || (hk === 152n)))) {
              const [oks, res, st1] = xaireRawStructSet(addr, hk, nth(1n, vals), nth(2n, vals), op, st);
              if ((oks === null)) {
                return [null, res];
              } else {
                const [ok2, nenv] = xaireBindDstsLoop(dsts, [res], env, facts, chkf, dgen, xaireStMem(st1), nth(1n, fn));
                if ((ok2 === null)) {
                  return [null, nenv];
                } else {
                  return [true, xaireStWithPc(st1, fn, blk, al_wrap((pc + 1n)), nenv)];
                }
              }
            } else {
              return [null, [sym("trap"), "type", (op + " expects vec or struct")]];
            }
          } else {
            return [null, [sym("trap"), "type", (op + " expects vec or struct")]];
          }
        }
      }
    }
    case sym("h.str.len"):
    {
      if ((xaireListLen(args) < 1n)) {
        return [null, [sym("trap"), "arity", "h.str.len expects 1 arg"]];
      } else {
        const [ok, vals] = xaireEvalOps(args, env, mdata, vt);
        if ((ok === null)) {
          return [null, vals];
        } else {
          const [okd, dv] = xaireDeref(nth(0n, vals), dgen);
          if ((okd === null)) {
            return [null, dv];
          } else if ((!stringp(dv))) {
            return [null, [sym("trap"), "type", "h.str.len expects string"]];
          } else {
            const [ok2, nenv] = xaireBindDstsLoop(dsts, [al_len(dv)], env, facts, chkf, dgen, mem, nth(1n, fn));
            if ((ok2 === null)) {
              return [null, nenv];
            } else {
              return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
            }
          }
        }
      }
    }
    case sym("h.str.byte"):
    {
      if ((xaireListLen(args) < 2n)) {
        return [null, [sym("trap"), "arity", "h.str.byte expects 2 args"]];
      } else {
        const [ok, vals] = xaireEvalOps(args, env, mdata, vt);
        if ((ok === null)) {
          return [null, vals];
        } else {
          const [okd, dv] = xaireDeref(nth(0n, vals), dgen);
          if ((okd === null)) {
            return [null, dv];
          } else if ((!stringp(dv))) {
            return [null, [sym("trap"), "type", "h.str.byte expects string"]];
          } else {
            const [oki, idx] = xaireResolveIdx(nth(1n, vals), al_len(dv), "h.str.byte");
            if ((oki === null)) {
              return [null, idx];
            } else {
              const [ok2, nenv] = xaireBindDstsLoop(dsts, [al_at(dv, idx)], env, facts, chkf, dgen, mem, nth(1n, fn));
              if ((ok2 === null)) {
                return [null, nenv];
              } else {
                return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
              }
            }
          }
        }
      }
    }
    case sym("h.str.cat"):
    {
      const [ok, vals] = xaireEvalOps(args, env, mdata, vt);
      if ((ok === null)) {
        return [null, vals];
      } else {
        const [okd, dvals] = xaireDerefList(vals, dgen, null);
        if ((okd === null)) {
          return [null, dvals];
        } else if ((!al_truthy(xaireAllStrsP(dvals)))) {
          return [null, [sym("trap"), "type", "h.str.cat expects strings"]];
        } else {
          const res = xaireWrapArena(bytesConcat(dvals), astk);
          const [ok2, nenv] = xaireBindDstsLoop(dsts, [res], env, facts, chkf, dgen, mem, nth(1n, fn));
          if ((ok2 === null)) {
            return [null, nenv];
          } else {
            return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
          }
        }
      }
    }
    case sym("h.map.get"):
    {
      if ((xaireListLen(args) < 2n)) {
        return [null, [sym("trap"), "arity", "h.map.get expects 2 args"]];
      } else {
        const [ok, vals] = xaireEvalOps(args, env, mdata, vt);
        if ((ok === null)) {
          return [null, vals];
        } else {
          const [okd, dm] = xaireDeref(nth(0n, vals), dgen);
          if ((okd === null)) {
            return [null, dm];
          } else {
            const [okc, err] = xaireCheckNoDeadWl([nth(1n, vals)], dgen, xaireStAgen(st));
            if ((okc === null)) {
              return [null, err];
            } else {
              const [okd2, dk] = xaireDeref(nth(1n, vals), dgen);
              if ((okd2 === null)) {
                return [null, dk];
              } else if ((!mapp(dm))) {
                return [null, [sym("trap"), "type", "h.map.get expects map"]];
              } else {
                const [ok2, nenv] = xaireBindDstsLoop(dsts, [xaireMapGetKey(dm, dk, mem)], env, facts, chkf, dgen, mem, nth(1n, fn));
                if ((ok2 === null)) {
                  return [null, nenv];
                } else {
                  return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
                }
              }
            }
          }
        }
      }
    }
    case sym("h.map.put"):
    case sym("h.map.put.reuse"):
    {
      if ((xaireListLen(args) < 3n)) {
        return [null, [sym("trap"), "arity", (op + " expects 3 args")]];
      } else {
        const [ok, vals] = xaireEvalOps(args, env, mdata, vt);
        if ((ok === null)) {
          return [null, vals];
        } else {
          const [okd, dm] = xaireDeref(nth(0n, vals), dgen);
          if ((okd === null)) {
            return [null, dm];
          } else {
            const [okc, err] = xaireCheckNoDeadWl([nth(1n, vals)], dgen, xaireStAgen(st));
            if ((okc === null)) {
              return [null, err];
            } else {
              const [okd2, dk] = xaireDeref(nth(1n, vals), dgen);
              if ((okd2 === null)) {
                return [null, dk];
              } else if ((!mapp(dm))) {
                return [null, [sym("trap"), "type", (op + " expects map")]];
              } else {
                const res = xaireWrapArena(xaireMapPutKey(dm, dk, nth(2n, vals), mem), astk);
                const [ok2, nenv] = xaireBindDstsLoop(dsts, [res], env, facts, chkf, dgen, mem, nth(1n, fn));
                if ((ok2 === null)) {
                  return [null, nenv];
                } else {
                  return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
                }
              }
            }
          }
        }
      }
    }
    case sym("h.rev.reuse"):
    {
      if ((xaireListLen(args) < 1n)) {
        return [null, [sym("trap"), "arity", "h.rev.reuse expects 1 or 2 args"]];
      } else {
        const [ok, vals] = xaireEvalOps(args, env, mdata, vt);
        if ((ok === null)) {
          return [null, vals];
        } else {
          const tail_2 = ((xaireListLen(vals) >= 2n) ? nth(1n, vals) : null);
          const [okr, revl] = xaireRevAppendDeref(nth(0n, vals), tail_2, dgen, mem);
          if ((okr === null)) {
            return [null, revl];
          } else {
            const res = xaireWrapArena(revl, astk);
            const [ok2, nenv] = xaireBindDstsLoop(dsts, [res], env, facts, chkf, dgen, mem, nth(1n, fn));
            if ((ok2 === null)) {
              return [null, nenv];
            } else {
              return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
            }
          }
        }
      }
    }
    case sym("h.struct.new"):
    {
      const hasK = (pairp(args) && al_eq(head(nth(0n, args)), sym("imm-kind")));
      const kname = (al_truthy(hasK) ? nth(1n, nth(0n, args)) : "vec");
      const fargs = (al_truthy(hasK) ? tail(args) : args);
      const [ok, vals] = xaireEvalOps(fargs, env, mdata, vt);
      if ((ok === null)) {
        return [null, vals];
      } else {
        const res = xaireWrapArena(xaireMkStruct(kname, vals), astk);
        const [ok2, nenv] = xaireBindDstsLoop(dsts, [res], env, facts, chkf, dgen, mem, nth(1n, fn));
        if ((ok2 === null)) {
          return [null, nenv];
        } else {
          return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
        }
      }
    }
    case sym("h.struct.get"):
    {
      const hasK = (pairp(args) && al_eq(head(nth(0n, args)), sym("imm-kind")));
      const kname = (al_truthy(hasK) ? nth(1n, nth(0n, args)) : null);
      const rem = (al_truthy(hasK) ? tail(args) : args);
      if ((xaireListLen(rem) < 2n)) {
        return [null, [sym("trap"), "arity", "h.struct.get expects struct and index"]];
      } else {
        const [ok, vals] = xaireEvalOps(rem, env, mdata, vt);
        if ((ok === null)) {
          return [null, vals];
        } else {
          const [okd, ds] = xaireDeref(nth(0n, vals), dgen);
          if ((okd === null)) {
            return [null, ds];
          } else {
            const idx = xaireUnwrapStrictInt(nth(1n, vals));
            if ((idx === null)) {
              return [null, [sym("trap"), "type", "h.struct.get expects int index"]];
            } else if (al_truthy(xaireTagHeadP(ds, sym("xaire-struct")))) {
              if (((!(kname === null)) && (!(al_equal(kname, nth(1n, ds)))))) {
                return [null, [sym("trap"), "type", ("h.struct.get kind mismatch: expected " + kname)]];
              } else {
                const fs = nth(2n, ds);
                if (((idx < 0n) || (idx >= xaireListLen(fs)))) {
                  return [null, [sym("trap"), "bounds", "h.struct.get index out of bounds"]];
                } else {
                  const [ok2, nenv] = xaireBindDstsLoop(dsts, [nth(idx, fs)], env, facts, chkf, dgen, mem, nth(1n, fn));
                  if ((ok2 === null)) {
                    return [null, nenv];
                  } else {
                    return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
                  }
                }
              }
            } else if (vecp(ds)) {
              if (((idx < 0n) || (idx >= al_len(ds)))) {
                return [null, [sym("trap"), "bounds", "h.struct.get index out of bounds"]];
              } else {
                const [ok2, nenv] = xaireBindDstsLoop(dsts, [al_vec_ref(ds, idx)], env, facts, chkf, dgen, mem, nth(1n, fn));
                if ((ok2 === null)) {
                  return [null, nenv];
                } else {
                  return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
                }
              }
            } else {
              return [null, [sym("trap"), "type", "h.struct.get expects struct or vec"]];
            }
          }
        }
      }
    }
    case sym("h.clo.new"):
    {
      if (((xaireListLen(args) < 1n) || (nth(1n, nth(0n, args)) === null))) {
        return [null, [sym("trap"), "arity", "h.clo.new expects closure fn name"]];
      } else {
        const cname = nth(1n, nth(0n, args));
        const [ok, caps] = xaireEvalOps(tail(args), env, mdata, vt);
        if ((ok === null)) {
          return [null, caps];
        } else {
          const clo = (
            (stringp(cname) && (al_len(cname) > 7n) && al_equal(al_sub(cname, 0n, 7n), "__xa_b_"))
              ? [sym("xaire-clo"), al_sub(cname, 7n, al_len(cname)), caps, sym("builtin")]
              : xaireMkClo(cname, caps)
          );
          const res = xaireWrapArena(clo, astk);
          const [ok2, nenv] = xaireBindDstsLoop(dsts, [res], env, facts, chkf, dgen, mem, nth(1n, fn));
          if ((ok2 === null)) {
            return [null, nenv];
          } else {
            return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
          }
        }
      }
    }
    case sym("h.catch.enter"):
    {
      if (((xaireListLen(args) < 1n) || (!(al_eq(head(nth(0n, args)), sym("blk-ref")))))) {
        return [null, [sym("trap"), "arity", "h.catch.enter expects handler block"]];
      } else {
        const bref = nth(0n, args);
        const hname = nth(1n, bref);
        const hargOps = nth(2n, bref);
        const [ok, hargs] = xaireEvalOps(hargOps, env, mdata, vt);
        if ((ok === null)) {
          return [null, hargs];
        } else {
          const nenv = xaireSaveResultCount(env, sym("xaire-catch-results"), hname, null);
          const cf = [xaireStCfid(st), fn, hname, nenv, xaireListLen(astk), hargs, xaireStCurClo(st)];
          const nkstk = cons(cf, xaireStKstk(st));
          return [true, [
            fn,
            blk,
            al_wrap((pc + 1n)),
            nenv,
            al_vec_ref(st, 4n),
            nkstk,
            astk,
            ngen,
            dgen,
            al_vec_ref(st, 9n),
            mem,
            al_vec_ref(st, 11n),
            al_vec_ref(st, 12n),
            (al_vec_ref(st, 13n) - 1n),
            (al_vec_ref(st, 14n) + 1n),
            mdata,
            fmap,
            chkf,
            al_vec_ref(st, 18n),
            al_vec_ref(st, 19n),
            al_vec_ref(st, 20n),
            al_vec_ref(st, 21n)
          ]];
        }
      }
    }
    case sym("h.catch.exit"):
    {
      const kstk = xaireStKstk(st);
      if (((kstk === null) || (!(nth(0n, head(kstk)) === xaireStCfid(st))))) {
        return [null, [sym("trap"), "user", "h.catch.exit without active catch frame in current call"]];
      } else {
        const [ok, vals] = xaireEvalOps(args, env, mdata, vt);
        if ((ok === null)) {
          return [null, vals];
        } else {
          const [ok2, nenv] = (
  (dsts === null)
    ? [true, env]
    : xaireBindDstsLoop(dsts, vals, env, facts, chkf, dgen, mem, nth(1n, fn))
);
          if ((ok2 === null)) {
            return [null, nenv];
          } else {
            return [true, [
              fn,
              blk,
              al_wrap((pc + 1n)),
              xaireSaveResultCount(nenv, sym("xaire-catch-results"), nth(2n, head(kstk)), xaireResultCountAttr(nth(6n, inst), args, env)),
              al_vec_ref(st, 4n),
              tail(kstk),
              astk,
              ngen,
              dgen,
              al_vec_ref(st, 9n),
              mem,
              al_vec_ref(st, 11n),
              al_vec_ref(st, 12n),
              (al_vec_ref(st, 13n) - 1n),
              (al_vec_ref(st, 14n) + 1n),
              mdata,
              fmap,
              chkf,
              al_vec_ref(st, 18n),
              al_vec_ref(st, 19n),
              al_vec_ref(st, 20n),
              al_vec_ref(st, 21n)
            ]];
          }
        }
      }
    }
    case sym("h.arena.enter"):
    {
      if ((xaireTaskArenaDepth(astk, al_vec_ref(st, 4n), al_vec_ref(st, 12n)) >= 64n)) {
        return [null, [sym("trap"), "user", "with-arena nesting depth exceeded"]];
      } else {
        const nastk = cons(cons(ngen, xaireStCfid(st)), astk);
        return [true, [
          fn,
          blk,
          al_wrap((pc + 1n)),
          env,
          al_vec_ref(st, 4n),
          al_vec_ref(st, 5n),
          nastk,
          (ngen + 1n),
          dgen,
          al_vec_ref(st, 9n),
          mem,
          al_vec_ref(st, 11n),
          al_vec_ref(st, 12n),
          (al_vec_ref(st, 13n) - 1n),
          (al_vec_ref(st, 14n) + 1n),
          mdata,
          fmap,
          chkf,
          al_vec_ref(st, 18n),
          al_vec_ref(st, 19n),
          al_vec_ref(st, 20n),
          al_vec_ref(st, 21n)
        ]];
      }
    }
    case sym("h.arena.exit"):
    {
      if (((astk === null) || (!(tail(head(astk)) === xaireStCfid(st))))) {
        return [null, [sym("trap"), "user", "h.arena.exit without active arena in current frame"]];
      } else {
        const [ok, vals] = xaireEvalOps(args, env, mdata, vt);
        if ((ok === null)) {
          return [null, vals];
        } else {
          const curGen = head(head(astk));
          const restAstk = tail(astk);
          const outerGen = ((restAstk === null) ? 0n : head(head(restAstk)));
          const evst = [mem, xaireStHp(st), xaireStAgen(st), xaireStAsize(st)];
          const [oke, eres] = xaireEvacuateList(vals, dgen, outerGen, evst, null);
          if ((oke === null)) {
            return [null, eres];
          } else {
            const evacVals = head(eres);
            const nev = tail(eres);
            const nmem = nth(0n, nev);
            const nhp = nth(1n, nev);
            const nagen = nth(2n, nev);
            const nasize = nth(3n, nev);
            const ndgen = mapPut(dgen, curGen, true);
            const count = xaireResultCountAttr(nth(6n, inst), args, env);
            const renv = (
              (pairp(dsts) && pairp(tail(dsts)))
                ? xaireSaveResultCount(env, sym("xaire-call-results"), nth(0n, head(dsts)), count)
                : env
            );
            const [ok2, nenv] = xaireBindDstsLoop(dsts, evacVals, renv, facts, chkf, ndgen, nmem, nth(1n, fn));
            if ((ok2 === null)) {
              return [null, nenv];
            } else {
              return [true, [
                fn,
                blk,
                al_wrap((pc + 1n)),
                nenv,
                al_vec_ref(st, 4n),
                al_vec_ref(st, 5n),
                restAstk,
                ngen,
                ndgen,
                nagen,
                nmem,
                nhp,
                al_vec_ref(st, 12n),
                (al_vec_ref(st, 13n) - 1n),
                (al_vec_ref(st, 14n) + 1n),
                mdata,
                fmap,
                chkf,
                al_vec_ref(st, 18n),
                al_vec_ref(st, 19n),
                nasize,
                al_vec_ref(st, 21n)
              ]];
            }
          }
        }
      }
    }
    case sym("h.fuel"):
    {
      const [ok1, amt] = (
  (args === null)
    ? [true, 1n]
    : (() => {
      const [okv, fv] = xaireEvalOp(nth(0n, args), env, mdata, vt);
      if ((okv === null)) {
        return [null, fv];
      } else {
        const iv = xaireUnwrapStrictInt(fv);
        if (numberp(iv)) {
          return [true, iv];
        } else {
          return [null, [sym("trap"), "type", "h.fuel expects integer amount"]];
        }
      }
    })()
);
      if ((ok1 === null)) {
        return [null, amt];
      } else if ((amt < 0n)) {
        return [null, [sym("trap"), "bounds", "h.fuel negative amount"]];
      } else {
        const cost = ((amt > 0n) ? amt : 1n);
        const nf = (xaireStFuel(st) - cost);
        if ((nf < 0n)) {
          return [null, [sym("trap"), "fuel", "h.fuel exhausted"]];
        } else {
          return [true, [
            fn,
            blk,
            al_wrap((pc + 1n)),
            env,
            al_vec_ref(st, 4n),
            al_vec_ref(st, 5n),
            astk,
            ngen,
            dgen,
            al_vec_ref(st, 9n),
            mem,
            al_vec_ref(st, 11n),
            al_vec_ref(st, 12n),
            nf,
            (al_vec_ref(st, 14n) + cost),
            mdata,
            fmap,
            chkf,
            al_vec_ref(st, 18n),
            al_vec_ref(st, 19n),
            al_vec_ref(st, 20n),
            al_vec_ref(st, 21n)
          ]];
        }
      }
    }
    case sym("h.case"):
    {
      if ((xaireListLen(args) < 1n)) {
        return [null, [sym("trap"), "arity", "h.case expects scrutinee"]];
      } else {
        const [ok, v0] = xaireEvalOp(nth(0n, args), env, mdata, vt);
        if ((ok === null)) {
          return [null, v0];
        } else {
          const [okd, dv] = xaireDeref(v0, dgen);
          if ((okd === null)) {
            return [null, dv];
          } else {
            const bref = xaireMatchCaseArms(dv, tail(args), dgen);
            if ((bref === null)) {
              return [null, [sym("trap"), "bounds", "h.case: no matching arm and no default"]];
            } else {
              return xaireJumpToBlk(st, fn, nth(1n, bref), nth(2n, bref));
            }
          }
        }
      }
    }
    case sym("call"):
    case sym("call.u"):
    {
      if (((xaireListLen(args) < 1n) || (nth(1n, nth(0n, args)) === null))) {
        return [null, [sym("trap"), "arity", (op + " expects callee")]];
      } else {
        const cname = nth(1n, nth(0n, args));
        const callee = fmap.get(cname);
        if ((callee === null)) {
          return [null, [sym("trap"), "user", ("unknown function: " + cname)]];
        } else {
          const [ok, vals] = xaireEvalOps(tail(args), env, mdata, vt);
          if ((ok === null)) {
            return [null, vals];
          } else {
            return xaireExecCall(callee, vals, dsts, null, st);
          }
        }
      }
    }
    case sym("call.clo"):
    {
      if ((xaireListLen(args) < 1n)) {
        return [null, [sym("trap"), "arity", "call.clo expects closure"]];
      } else {
        const [ok, vals] = xaireEvalOps(args, env, mdata, vt);
        if ((ok === null)) {
          return [null, vals];
        } else {
          return xaireExecCloCall(head(vals), tail(vals), dsts, null, st);
        }
      }
    }
    case sym("call.ext"):
    case sym("call.ext.raw"):
    {
      if (((xaireListLen(args) < 2n) ||
        (!(al_eq(head(nth(0n, args)), sym("imm-sym")))) ||
        (!(al_eq(head(nth(1n, args)), sym("imm-i")))) ||
        (nth(1n, nth(1n, args)) < 0n))) {
        return [null, [sym("trap"), "arity", (op + " expects (sym C_NAME) (i nfixed) metadata operands")]];
      } else {
        const cname = nth(1n, nth(0n, args));
        return [null, [sym("trap"), "cap", (op + " not supported in alien-air-eval interpreter: " + cname)]];
      }
    }
    case sym("call.rt"):
    {
      if (((xaireListLen(args) < 1n) || (nth(1n, nth(0n, args)) === null))) {
        return [null, [sym("trap"), "arity", "call.rt expects runtime fn"]];
      } else {
        const rname = nth(1n, nth(0n, args));
        const cfn = fmap.get(nth(1n, nth(0n, args)));
        const [ok, vals] = xaireEvalOps(tail(args), env, mdata, vt);
        if ((ok === null)) {
          return [null, vals];
        } else if ((!(cfn === null))) {
          return xaireExecCall(cfn, vals, dsts, null, st);
        } else if (al_equal(rname, "rt_b_funcall")) {
          if ((xaireListLen(vals) < 1n)) {
            return [null, [sym("trap"), "arity", "rt_b_funcall expects closure"]];
          } else {
            return xaireExecCloCall(head(vals), tail(vals), dsts, null, st);
          }
        } else if (al_equal(rname, "rt_b_apply")) {
          if ((xaireListLen(vals) < 2n)) {
            return [null, [sym("trap"), "arity", "rt_b_apply expects closure and args"]];
          } else {
            const [oka, fargs] = xaireFlattenApplyArgs(tail(vals), dgen, mem, null);
            if ((oka === null)) {
              return [null, fargs];
            } else {
              return xaireExecCloCall(head(vals), fargs, dsts, null, st);
            }
          }
        } else if (al_equal(rname, "rt_b_write_stdout")) {
          return xaireExecWriteStdout(vals, dsts, null, st);
        } else if (al_equal(rname, "rt_b_xa_try")) {
          return xaireExecXaTry(vals, dsts, null, st);
        } else if (al_equal(rname, "rt_b_force")) {
          return xaireExecForce(vals, dsts, null, st);
        } else if ((al_equal(rname, "rt_b_vec_set") ||
          al_equal(rname, "rt_fbip_vec_set") ||
          al_equal(rname, "rt_b_put"))) {
          return xaireExecVecSetOrPut(rname, vals, dsts, null, st);
        } else {
          const [okr, rvals] = xaireCallRt(rname, vals, st);
          if ((okr === null)) {
            return [null, rvals];
          } else {
            const [ok2, nenv] = xaireBindDstsLoop(dsts, rvals, env, facts, chkf, dgen, mem, nth(1n, fn));
            if ((ok2 === null)) {
              return [null, nenv];
            } else {
              return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
            }
          }
        }
      }
    }
    case sym("h.mv.call"):
    {
      if ((xaireListLen(args) < 1n)) {
        return [null, [sym("trap"), "arity", "h.mv.call expects target"]];
      } else {
        const a0 = nth(0n, args);
        if ((al_eq(head(a0), sym("imm-sym")) || al_eq(head(a0), sym("imm-str")))) {
          const cname = nth(1n, a0);
          const callee = fmap.get(cname);
          if ((callee === null)) {
            return [null, [sym("trap"), "user", ("h.mv.call unknown fn: " + cname)]];
          } else {
            const [ok, vals] = xaireEvalOps(tail(args), env, mdata, vt);
            if ((ok === null)) {
              return [null, vals];
            } else {
              return xaireExecCall(callee, vals, dsts, null, st);
            }
          }
        } else {
          const [ok, vals] = xaireEvalOps(args, env, mdata, vt);
          if ((ok === null)) {
            return [null, vals];
          } else {
            return xaireExecCloCall(head(vals), tail(vals), dsts, null, st);
          }
        }
      }
    }
    case sym("l.add"):
    case sym("l.sub"):
    case sym("l.mul"):
    case sym("l.and"):
    case sym("l.or"):
    case sym("l.xor"):
    case sym("l.shl"):
    case sym("l.shr"):
    case sym("l.sar"):
    case sym("l.sdiv"):
    case sym("l.udiv"):
    case sym("l.srem"):
    case sym("l.urem"):
    case sym("l.mulh"):
    case sym("l.umulh"):
    case sym("l.rotr32"):
    {
      if ((xaireListLen(args) < 2n)) {
        return [null, [sym("trap"), "arity", (op + " expects 2 args")]];
      } else {
        const w = (pairp(dsts) ? xaireTypeBits(nth(1n, head(dsts))) : 64n);
        const [ok, vals] = xaireEvalOps(args, env, mdata, vt);
        if ((ok === null)) {
          return [null, vals];
        } else {
          const [ok1, ia] = xaireReqInt(nth(0n, vals), op);
          if ((ok1 === null)) {
            return [null, ia];
          } else {
            const [ok2, ib] = xaireReqInt(nth(1n, vals), op);
            if ((ok2 === null)) {
              return [null, ib];
            } else {
              const [ok3, res] = xaireEvalLInt2(op, ia, ib, w);
              if ((ok3 === null)) {
                return [null, res];
              } else {
                const [ok4, nenv] = xaireBindDstsLoop(dsts, [res], env, facts, chkf, dgen, mem, nth(1n, fn));
                if ((ok4 === null)) {
                  return [null, nenv];
                } else {
                  return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
                }
              }
            }
          }
        }
      }
    }
    case sym("l.add.ovf"):
    case sym("l.sub.ovf"):
    case sym("l.mul.ovf"):
    case sym("l.add.c"):
    case sym("l.sub.c"):
    {
      if ((xaireListLen(args) < 2n)) {
        return [null, [sym("trap"), "arity", (op + " expects 2 args")]];
      } else {
        const [ok, vals] = xaireEvalOps(args, env, mdata, vt);
        if ((ok === null)) {
          return [null, vals];
        } else {
          const [ok1, ia] = xaireReqInt(nth(0n, vals), op);
          if ((ok1 === null)) {
            return [null, ia];
          } else {
            const [ok2, ib] = xaireReqInt(nth(1n, vals), op);
            if ((ok2 === null)) {
              return [null, ib];
            } else {
              const [ok3, res] = xaireEvalLOvf(op, ia, ib);
              if ((ok3 === null)) {
                return [null, res];
              } else {
                const [ok4, nenv] = xaireBindDstsLoop(dsts, res, env, facts, chkf, dgen, mem, nth(1n, fn));
                if ((ok4 === null)) {
                  return [null, nenv];
                } else {
                  return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
                }
              }
            }
          }
        }
      }
    }
    case sym("l.not"):
    case sym("l.neg"):
    case sym("l.popcnt"):
    case sym("l.clz"):
    case sym("l.ctz"):
    case sym("l.bswap"):
    {
      if ((xaireListLen(args) < 1n)) {
        return [null, [sym("trap"), "arity", (op + " expects 1 arg")]];
      } else {
        const w = (pairp(dsts) ? xaireTypeBits(nth(1n, head(dsts))) : 64n);
        const [ok, vals] = xaireEvalOps(args, env, mdata, vt);
        if ((ok === null)) {
          return [null, vals];
        } else {
          const [ok1, a] = xaireReqInt(nth(0n, vals), op);
          if ((ok1 === null)) {
            return [null, a];
          } else {
            const rv = (al_equal(op, "l.not") ? xaireIntWrap(xaireU64Not(a, w), w) : (al_equal(op, "l.neg") ? xaireIntWrap((0n - a), w) : (al_equal(op, "l.popcnt") ? xairePopcnt(a, w) : (al_equal(op, "l.clz") ? xaireClz64(a) : (al_equal(op, "l.ctz") ? xaireCtz64(a) : xaireBswap(a, w))))));
            const res = xaireMkIntTyped(rv, (pairp(dsts) ? nth(1n, head(dsts)) : "i64"));
            const [ok2, nenv] = xaireBindDstsLoop(dsts, [res], env, facts, chkf, dgen, mem, nth(1n, fn));
            if ((ok2 === null)) {
              return [null, nenv];
            } else {
              return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
            }
          }
        }
      }
    }
    case sym("l.eq"):
    case sym("l.ne"):
    case sym("l.lt"):
    case sym("l.le"):
    case sym("l.gt"):
    case sym("l.ge"):
    case sym("l.ult"):
    case sym("l.ule"):
    case sym("l.ugt"):
    case sym("l.uge"):
    {
      if ((xaireListLen(args) < 2n)) {
        return [null, [sym("trap"), "arity", (op + " expects 2 args")]];
      } else {
        const [ok, vals] = xaireEvalOps(args, env, mdata, vt);
        if ((ok === null)) {
          return [null, vals];
        } else {
          const [ok1, ia] = xaireReqInt(nth(0n, vals), op);
          if ((ok1 === null)) {
            return [null, ia];
          } else {
            const [ok2, ib] = xaireReqInt(nth(1n, vals), op);
            if ((ok2 === null)) {
              return [null, ib];
            } else {
              const res = xaireEvalLCmp(op, ia, ib);
              const [ok3, nenv] = xaireBindDstsLoop(dsts, [res], env, facts, chkf, dgen, mem, nth(1n, fn));
              if ((ok3 === null)) {
                return [null, nenv];
              } else {
                return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
              }
            }
          }
        }
      }
    }
    case sym("l.select"):
    {
      if ((xaireListLen(args) < 3n)) {
        return [null, [sym("trap"), "arity", "l.select expects 3 args"]];
      } else {
        const [ok, vals] = xaireEvalOps(args, env, mdata, vt);
        if ((ok === null)) {
          return [null, vals];
        } else {
          const res = (al_truthy(xaireB1TrueP(nth(0n, vals))) ? nth(1n, vals) : nth(2n, vals));
          const [ok2, nenv] = xaireBindDstsLoop(dsts, [res], env, facts, chkf, dgen, mem, nth(1n, fn));
          if ((ok2 === null)) {
            return [null, nenv];
          } else {
            return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
          }
        }
      }
    }
    case sym("l.zext"):
    case sym("l.sext"):
    case sym("l.trunc"):
    {
      const dty = (pairp(dsts) ? nth(1n, head(dsts)) : "i64");
      const mr = xaireExtractMtyAndRest(args, dty);
      const mty = head(mr);
      const rem = tail(mr);
      if ((xaireListLen(rem) < 1n)) {
        return [null, [sym("trap"), "arity", (op + " expects 1 operand")]];
      } else {
        const sty = xaireOpValType(head(rem), vt);
        const [ok, vals] = xaireEvalOps(rem, env, mdata, vt);
        if ((ok === null)) {
          return [null, vals];
        } else {
          const [ok1, raw] = xaireReqInt(nth(0n, vals), op);
          if ((ok1 === null)) {
            return [null, raw];
          } else {
            const sw = xaireTypeBits(sty);
            const dw = xaireTypeBits(mty);
            const rv = (al_equal(op, "l.zext") ? xaireIntWrap(xaireUwrap(raw, sw), dw) : (al_equal(op, "l.sext") ? xaireIntWrap(xaireIntWrap(raw, sw), dw) : xaireIntWrap(xaireUwrap(raw, dw), dw)));
            const res = xaireMkIntTyped(rv, mty);
            const [ok2, nenv] = xaireBindDstsLoop(dsts, [res], env, facts, chkf, dgen, mem, nth(1n, fn));
            if ((ok2 === null)) {
              return [null, nenv];
            } else {
              return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
            }
          }
        }
      }
    }
    case sym("l.bitcast"):
    {
      const dty = (pairp(dsts) ? nth(1n, head(dsts)) : "i64");
      const mr = xaireExtractMtyAndRest(args, dty);
      const mty = head(mr);
      const rem = tail(mr);
      if ((xaireListLen(rem) < 1n)) {
        return [null, [sym("trap"), "arity", "l.bitcast expects 1 operand"]];
      } else {
        const sty = xaireOpValType(head(rem), vt);
        const [ok, vals] = xaireEvalOps(rem, env, mdata, vt);
        if ((ok === null)) {
          return [null, vals];
        } else {
          const v0 = nth(0n, vals);
          const [okr, res] = ((al_equal(mty, "f64") &&
  (al_equal(sty, "i64") || al_truthy(xaireTagHeadP(v0, sym("xaire-i64"))))) ? (() => {
  const [oki, iv] = xaireReqInt(v0, op);
  if ((oki === null)) {
    return [null, iv];
  } else {
    return [true, xaireMkF64(xaireBitsToF64(iv))];
  }
})() : ((al_equal(mty, "i64") &&
  (al_equal(sty, "f64") || al_truthy(xaireTagHeadP(v0, sym("xaire-f64"))))) ? (() => {
  const [okf, fv] = xaireReqF64(v0, op);
  if ((okf === null)) {
    return [null, fv];
  } else {
    return [true, xaireMkI64(xaireF64ToBits(fv))];
  }
})() : ((al_equal(mty, "f32") &&
  (al_equal(sty, "i32") || al_truthy(xaireTagHeadP(v0, sym("xaire-i64"))))) ? (() => {
  const [oki, iv] = xaireReqInt(v0, op);
  if ((oki === null)) {
    return [null, iv];
  } else {
    return [true, xaireMkF64(xaireBits32ToF64(iv))];
  }
})() : ((al_equal(mty, "i32") &&
  (al_equal(sty, "f32") || al_truthy(xaireTagHeadP(v0, sym("xaire-f64"))))) ? (() => {
  const [okf, fv] = xaireReqF64(v0, op);
  if ((okf === null)) {
    return [null, fv];
  } else {
    return [true, xaireMkIntTyped(xaireF64ToBits32(fv), "i32")];
  }
})() : ((al_equal(mty, "ptr") &&
  (al_equal(sty, "i64") || al_truthy(xaireTagHeadP(v0, sym("xaire-i64"))))) ? (() => {
  const [oki, iv] = xaireReqInt(v0, op);
  if ((oki === null)) {
    return [null, iv];
  } else {
    return [true, xaireMkPtr(iv)];
  }
})() : ((al_equal(mty, "i64") &&
  (al_equal(sty, "ptr") || al_truthy(xaireTagHeadP(v0, sym("xaire-ptr"))))) ? (() => {
  const [oki, iv] = xaireReqInt(v0, op);
  if ((oki === null)) {
    return [null, iv];
  } else {
    return [true, xaireMkI64(iv)];
  }
})() : ((al_equal(mty, "i64") && (al_equal(sty, "val") || (!al_truthy(xaireRawP(v0))))) ? (() => {
  const [okd, dv] = xaireDeref(v0, dgen);
  if ((okd === null)) {
    return [null, dv];
  } else {
    return [true, xaireMkI64(xaireValToWord64(dv))];
  }
})() : ((al_equal(mty, "val") &&
  (al_equal(sty, "i64") ||
    al_truthy(xaireTagHeadP(v0, sym("xaire-i64"))) ||
    al_truthy(xaireTagHeadP(v0, sym("xaire-ptr"))))) ? (() => {
  const [oki, iv] = xaireReqInt(v0, op);
  if ((oki === null)) {
    return [null, iv];
  } else {
    return [true, xaireWord64ToVal(xaireUwrap(iv, 64n))];
  }
})() : [true, v0]))))))));
          if ((okr === null)) {
            return [null, res];
          } else {
            const [ok2, nenv] = xaireBindDstsLoop(dsts, [res], env, facts, chkf, dgen, mem, nth(1n, fn));
            if ((ok2 === null)) {
              return [null, nenv];
            } else {
              return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
            }
          }
        }
      }
    }
    case sym("l.val.bits"):
    {
      if ((xaireListLen(args) < 1n)) {
        return [null, [sym("trap"), "arity", "l.val.bits expects 1 operand"]];
      } else {
        const [ok, vals] = xaireEvalOps(args, env, mdata, vt);
        if ((ok === null)) {
          return [null, vals];
        } else {
          const [okd, dv] = xaireDeref(nth(0n, vals), dgen);
          if ((okd === null)) {
            return [null, dv];
          } else {
            const w64 = ((al_truthy(xaireTagHeadP(dv, sym("xaire-href"))) ||
              al_truthy(xaireTagHeadP(dv, sym("xaire-ptr"))) ||
              al_truthy(xaireTagHeadP(dv, sym("xaire-i64"))) ||
              al_truthy(xaireTagHeadP(dv, sym("xaire-f64"))) ||
              al_truthy(xaireTagHeadP(dv, sym("xaire-b1"))) ||
              (dv === null) ||
              al_eq(dv, true) ||
              al_truthy(xaireFixnumP(dv))) ? xaireValToWord64(dv) : (numberp(dv) ? ((xaireStrHash56(("B:" + al_str(dv))) * 8n) + 6n) : (symbolp(dv) ? ((xaireStrHash56(("S:" + symbolToString(dv))) * 8n) + 3n) : (stringp(dv) ? ((xaireStrHash56(("T:" + dv)) * 8n) + 2n) : (al_truthy(xaireTagHeadP(dv, sym("xaire-clo"))) ? ((xaireStrHash56(("C:" + formatSexp(dv))) * 8n) + 4n) : (al_truthy(xaireTagHeadP(dv, sym("xaire-hamt-fallback"))) ? 341n : (f64p(dv) ? ((xaireStrHash56(("F:" + al_str(xaireF64ToBits(dv)))) * 8n) + 5n) : ((pairp(dv) && (!al_truthy(xaireRawP(dv))) && (!al_truthy(xaireSpecialValP(dv)))) ? ((xaireStrHash56(("P:" + xaireFormatVal(dv))) * 8n) + 1n) : (() => {
              const [okt, tg] = xaireValTag(dv, dgen, mem);
              if ((al_truthy(okt) && numberp(tg) && (tg >= 1n) && (tg <= 6n))) {
                return ((xaireStrHash56(("V:" + xaireFormatVal(dv))) * 8n) + tg);
              } else {
                return 0n;
              }
            })()))))))));
            const [ok2, nenv] = xaireBindDstsLoop(dsts, [xaireMkI64(w64)], env, facts, chkf, dgen, mem, nth(1n, fn));
            if ((ok2 === null)) {
              return [null, nenv];
            } else {
              return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
            }
          }
        }
      }
    }
    case sym("l.fix.word"):
    {
      if ((xaireListLen(args) < 1n)) {
        return [null, [sym("trap"), "arity", "l.fix.word expects 1 operand"]];
      } else {
        const [ok, vals] = xaireEvalOps(args, env, mdata, vt);
        if ((ok === null)) {
          return [null, vals];
        } else {
          const [oki, w] = xaireReqInt(nth(0n, vals), op);
          if ((oki === null)) {
            return [null, w];
          } else {
            const [ok2, nenv] = xaireBindDstsLoop(dsts, [xaireFixWordToVal(w)], env, facts, chkf, dgen, mem, nth(1n, fn));
            if ((ok2 === null)) {
              return [null, nenv];
            } else {
              return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
            }
          }
        }
      }
    }
    case sym("l.fadd"):
    case sym("l.fsub"):
    case sym("l.fmul"):
    case sym("l.fdiv"):
    case sym("l.fsqrt"):
    case sym("l.fma"):
    case sym("l.cvt.i64.f64"):
    case sym("l.cvt.f64.i64"):
    case sym("l.cvt.f32.f64"):
    case sym("l.cvt.f64.f32"):
    {
      const d0ty = (pairp(dsts) ? nth(1n, head(dsts)) : "f64");
      const [ok, vals] = xaireEvalOps(args, env, mdata, vt);
      if ((ok === null)) {
        return [null, vals];
      } else {
        const [ok3, res] = xaireEvalLFloat(op, vals, d0ty);
        if ((ok3 === null)) {
          return [null, res];
        } else {
          const [ok4, nenv] = xaireBindDstsLoop(dsts, [res], env, facts, chkf, dgen, mem, nth(1n, fn));
          if ((ok4 === null)) {
            return [null, nenv];
          } else {
            return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
          }
        }
      }
    }
    case sym("l.fcmp"):
    {
      const hasP = (pairp(args) && al_eq(head(head(args)), sym("imm-sym")));
      const pred = (al_truthy(hasP) ? nth(1n, head(args)) : "eq");
      const rem = (al_truthy(hasP) ? tail(args) : args);
      if ((xaireListLen(rem) < 2n)) {
        return [null, [sym("trap"), "arity", "l.fcmp expects 2 float args"]];
      } else {
        const [ok, vals] = xaireEvalOps(rem, env, mdata, vt);
        if ((ok === null)) {
          return [null, vals];
        } else {
          const [ok1, fa] = xaireReqF64(nth(0n, vals), op);
          if ((ok1 === null)) {
            return [null, fa];
          } else {
            const [ok2, fb] = xaireReqF64(nth(1n, vals), op);
            if ((ok2 === null)) {
              return [null, fb];
            } else {
              const res = xaireMkB1(xaireFcmp(pred, fa, fb));
              const [ok3, nenv] = xaireBindDstsLoop(dsts, [res], env, facts, chkf, dgen, mem, nth(1n, fn));
              if ((ok3 === null)) {
                return [null, nenv];
              } else {
                return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
              }
            }
          }
        }
      }
    }
    case sym("l.cycles"):
    {
      const [ok2, nenv] = xaireBindDstsLoop(dsts, [xaireMkI64(xaireStCyc(st))], env, facts, chkf, dgen, mem, nth(1n, fn));
      if ((ok2 === null)) {
        return [null, nenv];
      } else {
        return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
      }
    }
    case sym("l.clo.self"):
    {
      const cclo = xaireStCurClo(st);
      if ((cclo === null)) {
        return [null, [sym("trap"), "type", "l.clo.self called outside closure invocation"]];
      } else {
        const [ok2, nenv] = xaireBindDstsLoop(dsts, [cclo], env, facts, chkf, dgen, mem, nth(1n, fn));
        if ((ok2 === null)) {
          return [null, nenv];
        } else {
          return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
        }
      }
    }
    case sym("l.cpu.has"):
    {
      if (((xaireListLen(args) < 1n) || (nth(1n, nth(0n, args)) === null))) {
        return [null, [sym("trap"), "arity", "l.cpu.has expects feature name"]];
      } else {
        const feat = nth(1n, nth(0n, args));
        const [ok2, nenv] = xaireBindDstsLoop(dsts, [xaireMkB1(xaireCpuHasP(feat))], env, facts, chkf, dgen, mem, nth(1n, fn));
        if ((ok2 === null)) {
          return [null, nenv];
        } else {
          return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
        }
      }
    }
    case sym("l.ptr.to.i64"):
    {
      if ((xaireListLen(args) < 1n)) {
        return [null, [sym("trap"), "arity", "l.ptr.to.i64 expects 1 operand"]];
      } else {
        const [ok, vals] = xaireEvalOps(args, env, mdata, vt);
        if ((ok === null)) {
          return [null, vals];
        } else {
          const [oki, iv] = xaireReqInt(nth(0n, vals), op);
          if ((oki === null)) {
            return [null, iv];
          } else {
            const [ok2, nenv] = xaireBindDstsLoop(dsts, [xaireMkI64(iv)], env, facts, chkf, dgen, mem, nth(1n, fn));
            if ((ok2 === null)) {
              return [null, nenv];
            } else {
              return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
            }
          }
        }
      }
    }
    case sym("l.i64.to.ptr"):
    {
      if ((xaireListLen(args) < 1n)) {
        return [null, [sym("trap"), "arity", "l.i64.to.ptr expects 1 operand"]];
      } else {
        const [ok, vals] = xaireEvalOps(args, env, mdata, vt);
        if ((ok === null)) {
          return [null, vals];
        } else {
          const [oki, iv] = xaireReqInt(nth(0n, vals), op);
          if ((oki === null)) {
            return [null, iv];
          } else {
            const [ok2, nenv] = xaireBindDstsLoop(dsts, [xaireMkPtr(iv)], env, facts, chkf, dgen, mem, nth(1n, fn));
            if ((ok2 === null)) {
              return [null, nenv];
            } else {
              return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
            }
          }
        }
      }
    }
    case sym("l.ptr.add"):
    {
      if ((xaireListLen(args) < 2n)) {
        return [null, [sym("trap"), "arity", "l.ptr.add expects 2 operands"]];
      } else {
        const [ok, vals] = xaireEvalOps(args, env, mdata, vt);
        if ((ok === null)) {
          return [null, vals];
        } else {
          const [okb, b] = xaireReqInt(nth(0n, vals), op);
          if ((okb === null)) {
            return [null, b];
          } else {
            const [oko, off] = xaireReqInt(nth(1n, vals), op);
            if ((oko === null)) {
              return [null, off];
            } else {
              const [ok2, nenv] = xaireBindDstsLoop(dsts, [xaireMkPtr((b + off))], env, facts, chkf, dgen, mem, nth(1n, fn));
              if ((ok2 === null)) {
                return [null, nenv];
              } else {
                return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
              }
            }
          }
        }
      }
    }
    case sym("l.val.from.i64"):
    {
      if ((xaireListLen(args) < 1n)) {
        return [null, [sym("trap"), "arity", "l.val.from.i64 expects 1 operand"]];
      } else {
        const [ok, vals] = xaireEvalOps(args, env, mdata, vt);
        if ((ok === null)) {
          return [null, vals];
        } else {
          const [oki, w] = xaireReqInt(nth(0n, vals), op);
          if ((oki === null)) {
            return [null, w];
          } else {
            const [ok2, nenv] = xaireBindDstsLoop(dsts, [xaireWord64ToVal(xaireUwrap(w, 64n))], env, facts, chkf, dgen, mem, nth(1n, fn));
            if ((ok2 === null)) {
              return [null, nenv];
            } else {
              return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
            }
          }
        }
      }
    }
    case sym("l.hp.get"):
    {
      const [ok2, nenv] = xaireBindDstsLoop(dsts, [xaireMkI64(xaireStHp(st))], env, facts, chkf, dgen, mem, nth(1n, fn));
      if ((ok2 === null)) {
        return [null, nenv];
      } else {
        return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
      }
    }
    case sym("l.hp.set"):
    {
      if ((xaireListLen(args) < 1n)) {
        return [null, [sym("trap"), "arity", "l.hp.set expects 1 operand"]];
      } else {
        const [ok, vals] = xaireEvalOps(args, env, mdata, vt);
        if ((ok === null)) {
          return [null, vals];
        } else {
          const [oki, nhp] = xaireReqInt(nth(0n, vals), op);
          if ((oki === null)) {
            return [null, nhp];
          } else {
            return [true, xaireStWithMem(st, al_wrap((pc + 1n)), env, xaireStAgen(st), mem, xaireUwrap(nhp, 64n), xaireStTc(st), 1n, xaireStAsize(st))];
          }
        }
      }
    }
    case sym("l.hl.get"):
    {
      const tc = xaireStTc(st);
      const hl0 = tc.get(-1n);
      const hl = (
        numberp(hl0)
          ? hl0
          : (() => {
            const ne = tc.get(24n);
            if (numberp(ne)) {
              return ne;
            } else {
              return 268500992n;
            }
          })()
      );
      const [ok2, nenv] = xaireBindDstsLoop(dsts, [xaireMkI64(hl)], env, facts, chkf, dgen, mem, nth(1n, fn));
      if ((ok2 === null)) {
        return [null, nenv];
      } else {
        return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
      }
    }
    case sym("l.hl.set"):
    {
      if ((xaireListLen(args) < 1n)) {
        return [null, [sym("trap"), "arity", "l.hl.set expects 1 operand"]];
      } else {
        const [ok, vals] = xaireEvalOps(args, env, mdata, vt);
        if ((ok === null)) {
          return [null, vals];
        } else {
          const [oki, nhl] = xaireReqInt(nth(0n, vals), op);
          if ((oki === null)) {
            return [null, nhl];
          } else {
            const ntc = mapPut(xaireStTc(st), -1n, xaireUwrap(nhl, 64n));
            return [true, xaireStWithMem(st, al_wrap((pc + 1n)), env, xaireStAgen(st), mem, xaireStHp(st), ntc, 1n, xaireStAsize(st))];
          }
        }
      }
    }
    case sym("l.fp.get"):
    {
      const fp = (140737488355328n - ((1n + xaireStCfid(st)) * 64n));
      const [ok2, nenv] = xaireBindDstsLoop(dsts, [xaireMkI64(fp)], env, facts, chkf, dgen, mem, nth(1n, fn));
      if ((ok2 === null)) {
        return [null, nenv];
      } else {
        return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
      }
    }
    case sym("l.sym.addr"):
    {
      if (((xaireListLen(args) < 1n) ||
        (!(al_eq(head(nth(0n, args)), sym("imm-sym")))) ||
        (!(stringp(nth(1n, nth(0n, args))))))) {
        return [null, [sym("trap"), "arity", "l.sym.addr expects (sym LABEL)"]];
      } else {
        const sname = nth(1n, nth(0n, args));
        const addr = (4194304n + (xaireStrHash56(("SYM:" + sname)) * 8n));
        const [ok2, nenv] = xaireBindDstsLoop(dsts, [xaireMkI64(addr)], env, facts, chkf, dgen, mem, nth(1n, fn));
        if ((ok2 === null)) {
          return [null, nenv];
        } else {
          return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), nenv)];
        }
      }
    }
    case sym("l.alloca"):
    {
      if ((xaireListLen(args) < 1n)) {
        return [null, [sym("trap"), "arity", "l.alloca expects 1 operand"]];
      } else {
        const a0 = nth(0n, args);
        if ((!(al_eq(head(a0), sym("imm-i"))))) {
          return [null, [sym("trap"), "type", "l.alloca expects immediate integer size"]];
        } else {
          const sz = nth(1n, a0);
          if (((!numberp(sz)) || f64p(sz) || (sz < 1n) || (sz > 65536n))) {
            return [null, [sym("trap"), "bounds", "l.alloca size must be in 1..65536"]];
          } else if (((xaireStFuel(st) - 1n) < 0n)) {
            return [null, [sym("trap"), "fuel", "l.alloca fuel limit exhausted"]];
          } else {
            const asz = (al_div((sz + 15n), 16n) * 16n);
            const tc = xaireStTc(st);
            const base = al_map_get_or(tc, -2n, 536870912n);
            const nsp = (base + asz);
            const m1 = xaireZeroMemLoop(mem, base, 0n, asz);
            const ntc = mapPut(tc, -2n, nsp);
            const res = xaireMkPtr(base);
            const [ok2, nenv] = xaireBindDstsLoop(dsts, [res], env, facts, chkf, dgen, m1, nth(1n, fn));
            if ((ok2 === null)) {
              return [null, nenv];
            } else {
              return [true, xaireStWithMem(st, al_wrap((pc + 1n)), nenv, xaireStAgen(st), m1, xaireStHp(st), ntc, 1n, xaireStAsize(st))];
            }
          }
        }
      }
    }
    case sym("l.icache.flush"):
    {
      if ((xaireListLen(args) < 2n)) {
        return [null, [sym("trap"), "arity", "l.icache.flush expects 2 operands"]];
      } else {
        const [ok, vals] = xaireEvalOps(args, env, mdata, vt);
        if ((ok === null)) {
          return [null, vals];
        } else {
          const [ok0, _b] = xaireReqInt(nth(0n, vals), op);
          if ((ok0 === null)) {
            return [null, _b];
          } else {
            const [ok1, _l] = xaireReqInt(nth(1n, vals), op);
            if ((ok1 === null)) {
              return [null, _l];
            } else {
              return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), env)];
            }
          }
        }
      }
    }
    case sym("l.fence"):
    case sym("l.spin-hint"):
    {
      return [true, xaireStWithPc(st, fn, blk, al_wrap((pc + 1n)), env)];
    }
    case sym("l.sys"):
    {
      const sname = ((pairp(args) && stringp(nth(1n, nth(0n, args)))) ? nth(1n, nth(0n, args)) : "");
      return [null, [sym("trap"), "cap", ("l.sys syscall not permitted in interpreter: " + sname)]];
    }
    case sym("l.alloc"):
    case sym("l.alloc.fill"):
    case sym("l.tag"):
    case sym("l.addr"):
    case sym("l.load"):
    case sym("l.load.imm"):
    case sym("l.load.vol"):
    case sym("l.store"):
    case sym("l.loadx"):
    case sym("l.storex"):
    case sym("l.store.wb"):
    case sym("l.memcpy"):
    case sym("l.memset"):
    case sym("l.tc.load"):
    case sym("l.tc.store"):
    case sym("l.load.acq"):
    case sym("l.load.sc"):
    case sym("l.store.rel"):
    case sym("l.store.sc"):
    case sym("l.cas"):
    case sym("l.xchg"):
    case sym("l.xadd"):
    {
      return xaireEvalLMem(inst, st);
    }
    case sym("v.load"):
    case sym("v.store"):
    case sym("v.add"):
    case sym("v.mul"):
    case sym("v.fma"):
    case sym("v.broadcast"):
    case sym("v.cmpeq"):
    case sym("v.movemask"):
    case sym("v.reduce"):
    case sym("v.or"):
    case sym("v.widen"):
    case sym("v.extract"):
    case sym("v.zeroupper"):
    {
      return xaireEvalSimd(inst, st);
    }
    default:
    {
      return [null, [sym("trap"), "user", ("unsupported instruction: " + op)]];
    }
  }
}

/** Truncates excess multi-value results or pads missing slots with `nil` to match an exact target arity. */
/** @param {XaaeAnyList} xs @param {bigint} n @param {XaaeAnyList} acc @returns {XaaeAnyList} */
function xaireFitMvVals(xs, n, acc) {
  if ((n <= 0n)) {
    return reverse(acc);
  } else if ((xs === null)) {
    return xaireFitMvVals(null, (n - 1n), cons(null, acc));
  } else {
    return xaireFitMvVals(tail(xs), (n - 1n), cons(head(xs), acc));
  }
}

/** Pops any arenas owned by a returning call frame and marks their generations dead in `dead-gens`. */
/** @param {XaaeArenaStack} astk @param {XaaeGenSet} dgen @param {bigint} cfid @returns {[XaaeArenaStack, XaaeGenSet]} */
function xaireDropArenasForFrame(astk, dgen, cfid) {
  if ((pairp(astk) && (tail(head(astk)) === cfid))) {
    return xaireDropArenasForFrame(tail(astk), mapPut(dgen, head(head(astk)), true), cfid);
  } else {
    return cons(astk, dgen);
  }
}

/** Resolves a `catch-result-count` attribute (literal count, prior `call`, `handler`, or `join`) for exact MV propagation. */
/** @param {XaaeAnyList} attrs @param {XaaeAnyList} args @param {XaaeEnvMap} env */
function xaireResultCountAttr(attrs, args, env) {
  if ((attrs === null)) {
    return null;
  } else {
    const a = head(attrs);
    if (al_equal(head(a), "catch-result-count")) {
      const v = nth(1n, a);
      if ((numberp(v) && (!f64p(v)) && (v >= 0n) && (v <= 8n))) {
        return v;
      } else if ((al_equal(v, "call") && pairp(args) && al_eq(head(head(args)), sym("var")))) {
        return xaireReadResultCount(env, sym("xaire-call-results"), nth(1n, head(args)));
      } else if ((pairp(v) && pairp(tail(v)) && stringp(nth(1n, v)))) {
        if (al_equal(head(v), "handler")) {
          return xaireReadResultCount(env, sym("xaire-catch-results"), nth(1n, v));
        } else if (al_equal(head(v), "join")) {
          return xaireReadResultCount(env, sym("xaire-join-results"), nth(1n, v));
        } else {
          return null;
        }
      } else {
        return null;
      }
    } else {
      return xaireResultCountAttr(tail(attrs), args, env);
    }
  }
}

/** Slices a returned value list down to the dynamic result count when fewer values were produced than static slots. */
/** @param {XaaeAnyList} vals @param {unknown} count @returns {XaaeAnyList} */
function xaireTakeResultCount(vals, count) {
  const n = xaireListLen(vals);
  if (((count === null) || (count >= n))) {
    return vals;
  } else {
    return xaireFitMvVals(vals, count, null);
  }
}

/** Reads a `catch-result-handler` attribute on `ret` to forward the dynamic MV count delivered to that catch handler. */
/** @param {XaaeAnyList} attrs @param {XaaeEnvMap} env */
function xaireRetResultCount(attrs, env) {
  if ((attrs === null)) {
    return null;
  } else {
    const a = head(attrs);
    if (al_equal(head(a), "catch-result-handler")) {
      const handler = nth(1n, a);
      if (stringp(handler)) {
        return xaireReadResultCount(env, sym("xaire-catch-results"), handler);
      } else {
        return null;
      }
    } else {
      return xaireRetResultCount(tail(attrs), env);
    }
  }
}

/**
 * Main terminator dispatcher for `jump`, `br`, `switch`, `ret`, `tailcall*`, `trap`, `h.case`,
 * `unreachable`, and cross-function `h.catch-ret` with call-stack/arena unwinding and evacuation.
 */
// local
/** @param {XaaeAnyList} term @param {XaaeState} st @caps (!io !try) */
function xaireExecTerm(term, st) {
  const op = nth(1n, term);
  const args = nth(2n, term);
  const fn = xaireStFn(st);
  const env = xaireStEnv(st);
  const vt = nth(6n, fn);
  const dgen = xaireStDgen(st);
  const mem = xaireStMem(st);
  const chkf = xaireStChkf(st);
  const mdata = xaireStData(st);
  const fmap = xaireStFmap(st);
  switch (head(term)) {
    case sym("jump"):
    {
      if (((xaireListLen(args) < 1n) || (!(al_eq(head(nth(0n, args)), sym("blk-ref")))))) {
        return [null, [sym("trap"), "arity", "jump expects block ref"]];
      } else {
        const bref = nth(0n, args);
        const bname = nth(1n, bref);
        const bargs = nth(2n, bref);
        const attrs = nth(3n, term);
        const count = ((attrs === null) ? null : xaireResultCountAttr(attrs, bargs, env));
        const nst = (
          ((count === null) && (xaireReadResultCount(env, sym("xaire-join-results"), bname) === null))
            ? st
            : xaireStWithPc(st, fn, xaireStBlk(st), xaireStPc(st), xaireSaveResultCount(env, sym("xaire-join-results"), bname, count))
        );
        return xaireJumpToBlk(nst, fn, bname, bargs);
      }
    }
    case sym("br"):
    {
      if ((xaireListLen(args) < 3n)) {
        return [null, [sym("trap"), "arity", "br expects cond and 2 targets"]];
      } else {
        const [ok, cnd] = xaireEvalOp(nth(0n, args), env, mdata, vt);
        if ((ok === null)) {
          return [null, cnd];
        } else {
          const bref = (al_truthy(xaireB1TrueP(cnd)) ? nth(1n, args) : nth(2n, args));
          return xaireJumpToBlk(st, fn, nth(1n, bref), nth(2n, bref));
        }
      }
    }
    case sym("switch"):
    {
      if ((xaireListLen(args) < 1n)) {
        return [null, [sym("trap"), "arity", "switch expects scrutinee"]];
      } else {
        const [ok, v0] = xaireEvalOp(nth(0n, args), env, mdata, vt);
        if ((ok === null)) {
          return [null, v0];
        } else {
          const [okd, dv] = xaireDeref(v0, dgen);
          if ((okd === null)) {
            return [null, dv];
          } else {
            const bref = xaireMatchCaseArms(dv, tail(args), dgen);
            if ((bref === null)) {
              return [null, [sym("trap"), "bounds", "switch: no default block"]];
            } else {
              return xaireJumpToBlk(st, fn, nth(1n, bref), nth(2n, bref));
            }
          }
        }
      }
    }
    case sym("ret"):
    {
      const [ok, vals] = xaireEvalOps(args, env, mdata, vt);
      if ((ok === null)) {
        return [null, vals];
      } else {
        const attrs = nth(3n, term);
        const count = al_or(xaireResultCountAttr(attrs, args, env), () => xaireRetResultCount(attrs, env));
        const rvals = xaireTakeResultCount(vals, count);
        const cstk = xaireStCstk(st);
        if ((cstk === null)) {
          return [null, cons(sym("done"), xaireReifyMemList(rvals, mem, dgen, null))];
        } else {
          const fr = head(cstk);
          const rgs = nth(8n, fr);
          if (al_eq(head(fr), sym("try-frame"))) {
            return xaireReturnRvals(rvals, null, true, st);
          } else {
            const [okrg, rvals1] = xaireApplyFrameRgs(rgs, rvals, dgen, mem);
            if ((okrg === null)) {
              return [null, rvals1];
            } else if (al_eq(head(fr), sym("root-rg"))) {
              return [null, cons(sym("done"), xaireReifyMemList(rvals1, mem, dgen, null))];
            } else {
              const rfn = nth(0n, fr);
              const rblk = nth(1n, fr);
              const rpc = nth(2n, fr);
              const renv = nth(3n, fr);
              const rdsts = nth(4n, fr);
              const rfid = nth(5n, fr);
              const rclo = nth(6n, fr);
              const nkstk = xaireDropCatchesForFrame(xaireStKstk(st), rfid);
              const ad = xaireDropArenasForFrame(xaireStAstk(st), dgen, xaireStCfid(st));
              const nastk = head(ad);
              const ndgen = tail(ad);
              const rins = al_vec_ref(nth(3n, rblk), al_wrap((rpc - 1n)));
              const rfacts = nth(4n, rins);
              const [ok2, nenv] = (
  (rdsts === null)
    ? [true, renv]
    : xaireBindDstsLoop(rdsts, (al_truthy(nth(7n, fr)) ? xaireFitMvVals(rvals1, xaireListLen(rdsts), null) : rvals1), xaireSaveCallResultCount(rdsts, rvals1, renv), rfacts, chkf, ndgen, mem, nth(1n, rfn))
);
              if ((ok2 === null)) {
                return [null, nenv];
              } else {
                return [true, [
                  rfn,
                  rblk,
                  rpc,
                  nenv,
                  tail(cstk),
                  nkstk,
                  nastk,
                  al_vec_ref(st, 7n),
                  ndgen,
                  al_vec_ref(st, 9n),
                  mem,
                  al_vec_ref(st, 11n),
                  al_vec_ref(st, 12n),
                  (al_vec_ref(st, 13n) - 1n),
                  (al_vec_ref(st, 14n) + 1n),
                  mdata,
                  fmap,
                  chkf,
                  al_vec_ref(st, 18n),
                  rfid,
                  al_vec_ref(st, 20n),
                  rclo
                ]];
              }
            }
          }
        }
      }
    }
    case sym("tailcall"):
    case sym("tailcall.u"):
    {
      if (((xaireListLen(args) < 1n) || (nth(1n, nth(0n, args)) === null))) {
        return [null, [sym("trap"), "arity", (op + " expects callee")]];
      } else {
        const cname = nth(1n, nth(0n, args));
        const callee = fmap.get(cname);
        const rg = xaireTermRetguard(nth(3n, term));
        if ((callee === null)) {
          return [null, [sym("trap"), "user", ("tailcall unknown fn: " + cname)]];
        } else {
          const [ok, vals] = xaireEvalOps(tail(args), env, mdata, vt);
          if ((ok === null)) {
            return [null, vals];
          } else {
            return xaireExecCall(callee, vals, null, true, xairePushTailRg(rg, st));
          }
        }
      }
    }
    case sym("tailcall.clo"):
    {
      if ((xaireListLen(args) < 1n)) {
        return [null, [sym("trap"), "arity", "tailcall.clo expects closure"]];
      } else {
        const rg = xaireTermRetguard(nth(3n, term));
        const [ok, vals] = xaireEvalOps(args, env, mdata, vt);
        if ((ok === null)) {
          return [null, vals];
        } else {
          return xaireExecCloCall(head(vals), tail(vals), null, true, xairePushTailRg(rg, st));
        }
      }
    }
    case sym("tailcall.rt"):
    {
      if (((xaireListLen(args) < 1n) || (nth(1n, nth(0n, args)) === null))) {
        return [null, [sym("trap"), "arity", "tailcall.rt expects runtime fn"]];
      } else {
        const cfid = xaireStCfid(st);
        const kstk = xaireStKstk(st);
        const astk = xaireStAstk(st);
        const rg = xaireTermRetguard(nth(3n, term));
        if (((pairp(kstk) && (nth(0n, head(kstk)) === cfid)) ||
          (pairp(astk) && (tail(head(astk)) === cfid)))) {
          return [null, [sym("trap"), "user", "tailcall.rt illegal inside active catch or arena region"]];
        } else {
          const rname = nth(1n, nth(0n, args));
          const cfn = fmap.get(nth(1n, nth(0n, args)));
          const st1 = xairePushTailRg(rg, st);
          const [ok, vals] = xaireEvalOps(tail(args), env, mdata, vt);
          if ((ok === null)) {
            return [null, vals];
          } else if ((!(cfn === null))) {
            return xaireExecCall(cfn, vals, null, true, st1);
          } else if (al_equal(rname, "rt_b_funcall")) {
            if ((xaireListLen(vals) < 1n)) {
              return [null, [sym("trap"), "arity", "rt_b_funcall expects closure"]];
            } else {
              return xaireExecCloCall(head(vals), tail(vals), null, true, st1);
            }
          } else if (al_equal(rname, "rt_b_apply")) {
            if ((xaireListLen(vals) < 2n)) {
              return [null, [sym("trap"), "arity", "rt_b_apply expects closure and args"]];
            } else {
              const [oka, fargs] = xaireFlattenApplyArgs(tail(vals), dgen, mem, null);
              if ((oka === null)) {
                return [null, fargs];
              } else {
                return xaireExecCloCall(head(vals), fargs, null, true, st1);
              }
            }
          } else if (al_equal(rname, "rt_b_write_stdout")) {
            return xaireExecWriteStdout(vals, null, true, st1);
          } else if (al_equal(rname, "rt_b_xa_try")) {
            return xaireExecXaTry(vals, null, true, st1);
          } else if (al_equal(rname, "rt_b_force")) {
            return xaireExecForce(vals, null, true, st1);
          } else if ((al_equal(rname, "rt_b_vec_set") ||
            al_equal(rname, "rt_fbip_vec_set") ||
            al_equal(rname, "rt_b_put"))) {
            return xaireExecVecSetOrPut(rname, vals, null, true, st1);
          } else {
            const [okr, rvals] = xaireCallRt(rname, vals, st1);
            if ((okr === null)) {
              return [null, rvals];
            } else {
              return xaireReturnRvals(rvals, null, true, st1);
            }
          }
        }
      }
    }
    case sym("h.catch-ret"):
    {
      if ((xaireStKstk(st) === null)) {
        return [null, [sym("trap"), "user", "h.catch-ret with no active catch frame"]];
      } else {
        const [ok, vals] = xaireEvalOps(args, env, mdata, vt);
        if ((ok === null)) {
          return [null, vals];
        } else {
          const rvals = xaireTakeResultCount(vals, xaireResultCountAttr(nth(3n, term), args, env));
          const cf = head(xaireStKstk(st));
          const nkstk = tail(xaireStKstk(st));
          const targetFid = nth(0n, cf);
          const targetFn = nth(1n, cf);
          const hname = nth(2n, cf);
          const senv = nth(3n, cf);
          const sadepth = nth(4n, cf);
          const extra = nth(5n, cf);
          const sclo = nth(6n, cf);
          const ncstk = xaireUnwindCstkTo(xaireStCstk(st), targetFid);
          const outerAstk = xaireUnwindArenasTo(xaireStAstk(st), sadepth, dgen);
          const nastk = head(outerAstk);
          const ndgen = tail(outerAstk);
          const outerGen = ((nastk === null) ? 0n : head(head(nastk)));
          const evst = [mem, xaireStHp(st), xaireStAgen(st), xaireStAsize(st)];
          const [oke, eres] = xaireEvacuateList(rvals, dgen, outerGen, evst, null);
          if ((oke === null)) {
            return [null, eres];
          } else {
            const evacVals = head(eres);
            const nev = tail(eres);
            const nmem = nth(0n, nev);
            const nhp = nth(1n, nev);
            const nagen = nth(2n, nev);
            const nasize = nth(3n, nev);
            const hblk = (nth(4n, targetFn)).get(hname);
            if ((hblk === null)) {
              return [null, [sym("trap"), "user", ("catch handler block not found: " + hname)]];
            } else {
              const hparams = nth(2n, hblk);
              const np = xaireListLen(hparams);
              const nv = xaireListLen(evacVals);
              const ne = xaireListLen(extra);
              const cand = ((np === 0n) ? null : (((ne > 0n) && (np === nv)) ? evacVals : ((ne > 0n) ? xaireAppend(extra, evacVals) : evacVals)));
              const bindVals = ((np === 0n) ? null : xaireFitMvVals(cand, np, null));
              const henv = xaireSaveResultCount(senv, sym("xaire-catch-results"), hname, nv);
              const [ok2, nenv] = xaireBindParamsLoop(hparams, bindVals, henv, chkf, ndgen, nmem, (nth(1n, targetFn) + ":" + hname));
              if ((ok2 === null)) {
                return [null, nenv];
              } else {
                return [true, [
                  targetFn,
                  hblk,
                  0n,
                  nenv,
                  ncstk,
                  nkstk,
                  nastk,
                  al_vec_ref(st, 7n),
                  ndgen,
                  nagen,
                  nmem,
                  nhp,
                  al_vec_ref(st, 12n),
                  (al_vec_ref(st, 13n) - 1n),
                  (al_vec_ref(st, 14n) + 1n),
                  mdata,
                  fmap,
                  chkf,
                  al_vec_ref(st, 18n),
                  targetFid,
                  nasize,
                  sclo
                ]];
              }
            }
          }
        }
      }
    }
    case sym("trap"):
    {
      const kind = ((pairp(args) && stringp(nth(1n, nth(0n, args)))) ? nth(1n, nth(0n, args)) : "user");
      const [ok, rvals] = (pairp(args) ? xaireEvalOps(tail(args), env, mdata, vt) : [true, null]);
      if ((ok === null)) {
        return [null, rvals];
      } else if ((rvals === null)) {
        return [null, [sym("trap"), kind, kind]];
      } else {
        const [okf, parts] = xaireFmtTrapVals(rvals, dgen, mem, null);
        if ((okf === null)) {
          return [null, parts];
        } else {
          return [null, [sym("trap"), kind, xaireJoinSp(parts)]];
        }
      }
    }
    case sym("h.case"):
    {
      if ((xaireListLen(args) < 1n)) {
        return [null, [sym("trap"), "arity", "h.case expects scrutinee"]];
      } else {
        const [ok, v0] = xaireEvalOp(nth(0n, args), env, mdata, vt);
        if ((ok === null)) {
          return [null, v0];
        } else {
          const [okd, dv] = xaireDeref(v0, dgen);
          if ((okd === null)) {
            return [null, dv];
          } else {
            const bref = xaireMatchCaseArms(dv, tail(args), dgen);
            if ((bref === null)) {
              return [null, [sym("trap"), "bounds", "h.case: no matching arm and no default"]];
            } else {
              return xaireJumpToBlk(st, fn, nth(1n, bref), nth(2n, bref));
            }
          }
        }
      }
    }
    case sym("unreachable"):
    {
      return [null, [sym("trap"), "user", "reached unreachable"]];
    }
    default:
    {
      return [null, [sym("trap"), "user", ("unsupported terminator: " + op)]];
    }
  }
}

/** Unwinds the call stack down to the frame owning a `h.catch-ret` target handler, never crossing a `'try-frame`. */
/** @param {XaaeAnyList} cstk @param {bigint} targetFid @returns {XaaeAnyList} */
function xaireUnwindCstkTo(cstk, targetFid) {
  if ((cstk === null)) {
    return null;
  } else {
    const fr = head(cstk);
    if ((al_eq(head(fr), sym("root-rg")) ||
      al_eq(head(fr), sym("try-frame")) ||
      (nth(5n, fr) < targetFid))) {
      return cstk;
    } else {
      return xaireUnwindCstkTo(tail(cstk), targetFid);
    }
  }
}

/** Formats a list of runtime values via `xaire-format-val` for multi-value output and trap messages. */
/** @param {XaaeAnyList} vals @param {XaaeStrList} acc @returns {XaaeStrList} */
function xaireFmtValsList(vals, acc) {
  return xaireListMapLoop(xaireFormatVal, vals, acc);
}

/** Formats `(trap kind arg...)` operands with strings unquoted (matching `error` / `xa-try`) and arena/href deref. */
/** @param {XaaeAnyList} vals @param {XaaeGenSet} dgen @param {XaaeMemMap} mem @param {XaaeStrList} acc */
function xaireFmtTrapVals(vals, dgen, mem, acc) {
  if ((vals === null)) {
    return [true, reverse(acc)];
  } else {
    const [ok, dv] = xaireDeref(head(vals), dgen);
    if ((ok === null)) {
      return [null, dv];
    } else {
      const s = (stringp(dv) ? dv : xaireFormatVal(xaireReifyMemVal(dv, mem)));
      return xaireFmtTrapVals(tail(vals), dgen, mem, cons(s, acc));
    }
  }
}

/** Syncs unpacked hot-loop registers `(fn, blk, pc, env, fuel, cyc)` back into the 22-slot engine state vector. */
// local
/** @param {XaaeState} st @param {XaaeAnyList} fn @param {XaaeAnyList} blk @param {bigint} pc @param {XaaeEnvMap} env @param {bigint} fuel @param {bigint} cyc @returns {XaaeState} */
function xaireSyncSt(st, fn, blk, pc, env, fuel, cyc) {
  return [
    fn,
    blk,
    pc,
    env,
    al_vec_ref(st, 4n),
    al_vec_ref(st, 5n),
    al_vec_ref(st, 6n),
    al_vec_ref(st, 7n),
    al_vec_ref(st, 8n),
    al_vec_ref(st, 9n),
    al_vec_ref(st, 10n),
    al_vec_ref(st, 11n),
    al_vec_ref(st, 12n),
    fuel,
    cyc,
    al_vec_ref(st, 15n),
    al_vec_ref(st, 16n),
    al_vec_ref(st, 17n),
    al_vec_ref(st, 18n),
    al_vec_ref(st, 19n),
    al_vec_ref(st, 20n),
    al_vec_ref(st, 21n)
  ];
}

/** Fast-path lookup for a `'var` operand (or `'imm-i`/`'imm-nil`/`'imm-t`) in `xaire-bind-call-fast`/`xaire-bind-edge-fast`. */
// local
/** @param {XaaeAnyList} op @param {XaaeEnvMap} srcEnv @param {XaaeStrMap} mdata @param {XaaeStrMap} vt */
function xaireEvalEdgeOp(op, srcEnv, mdata, vt) {
  if (al_eq(head(op), sym("var"))) {
    const v = al_map_get_or(srcEnv, head(tail(op)), xaireMissingOperand);
    if (al_eq(v, xaireMissingOperand)) {
      return [null, null];
    } else {
      return [true, v];
    }
  } else {
    return xaireEvalOp(op, srcEnv, mdata, vt);
  }
}

/** Evaluates 0..3 edge/call operands against `src-env` and binds them in parallel into `dst-env` without an intermediate list. */
// local
/** @param {XaaeAnyList} params @param {XaaeAnyList} argOps @param {XaaeEnvMap} srcEnv @param {XaaeEnvMap} dstEnv @param {XaaeStrMap} mdata @param {XaaeStrMap} vt */
function xaireBindEdgeFast(params, argOps, srcEnv, dstEnv, mdata, vt) {
  if (((params === null) && (argOps === null))) {
    return [true, dstEnv];
  } else if ((pairp(params) && pairp(argOps))) {
    const p1 = tail(params);
    const a1 = tail(argOps);
    if (((p1 === null) && (a1 === null))) {
      const [ok0, v0] = xaireEvalEdgeOp(head(argOps), srcEnv, mdata, vt);
      if ((ok0 === null)) {
        return [null, null];
      } else {
        return [true, mapPut(dstEnv, head(head(params)), v0)];
      }
    } else if ((pairp(p1) && pairp(a1))) {
      const p2 = tail(p1);
      const a2 = tail(a1);
      if (((p2 === null) && (a2 === null))) {
        const [ok0, v0] = xaireEvalEdgeOp(head(argOps), srcEnv, mdata, vt);
        if ((ok0 === null)) {
          return [null, null];
        } else {
          const [ok1, v1] = xaireEvalEdgeOp(head(a1), srcEnv, mdata, vt);
          if ((ok1 === null)) {
            return [null, null];
          } else {
            return [true, mapPut(mapPut(dstEnv, head(head(params)), v0), head(head(p1)), v1)];
          }
        }
      } else if ((pairp(p2) && (tail(p2) === null) && pairp(a2) && (tail(a2) === null))) {
        const [ok0, v0] = xaireEvalEdgeOp(head(argOps), srcEnv, mdata, vt);
        if ((ok0 === null)) {
          return [null, null];
        } else {
          const [ok1, v1] = xaireEvalEdgeOp(head(a1), srcEnv, mdata, vt);
          if ((ok1 === null)) {
            return [null, null];
          } else {
            const [ok2, v2] = xaireEvalEdgeOp(head(a2), srcEnv, mdata, vt);
            if ((ok2 === null)) {
              return [null, null];
            } else {
              return [true, mapPut(mapPut(mapPut(dstEnv, head(head(params)), v0), head(head(p1)), v1), head(head(p2)), v2)];
            }
          }
        }
      } else {
        return [null, null];
      }
    } else {
      return [null, null];
    }
  } else {
    return [null, null];
  }
}

/** Evaluates 0..3 call operands against `src-env` and binds both `fparams` and `eparams` into a fresh frame map in one pass. */
// local
/** @param {XaaeAnyList} fparams @param {XaaeAnyList} eparams @param {XaaeAnyList} argOps @param {XaaeEnvMap} srcEnv @param {XaaeStrMap} mdata @param {XaaeStrMap} vt */
function xaireBindCallFast(fparams, eparams, argOps, srcEnv, mdata, vt) {
  if (((fparams === null) && (eparams === null) && (argOps === null))) {
    return [true, new Map()];
  } else if ((pairp(fparams) && pairp(eparams) && pairp(argOps))) {
    const f1 = tail(fparams);
    const e1 = tail(eparams);
    const a1 = tail(argOps);
    const fn0 = head(head(fparams));
    const en0 = head(head(eparams));
    if (((f1 === null) && (e1 === null) && (a1 === null))) {
      const op0 = head(argOps);
      const v0 = (
        al_eq(head(op0), sym("var"))
          ? al_map_get_or(srcEnv, head(tail(op0)), xaireMissingOperand)
          : xaireMissingOperand
      );
      if ((!(al_eq(v0, xaireMissingOperand)))) {
        const m0 = mapPut(new Map(), fn0, v0);
        return [true, (al_equal(fn0, en0) ? m0 : mapPut(m0, en0, v0))];
      } else {
        const [ok0, rv0] = xaireEvalOp(op0, srcEnv, mdata, vt);
        if ((ok0 === null)) {
          return [null, null];
        } else {
          const m0 = mapPut(new Map(), fn0, rv0);
          return [true, (al_equal(fn0, en0) ? m0 : mapPut(m0, en0, rv0))];
        }
      }
    } else if ((pairp(f1) && pairp(e1) && pairp(a1))) {
      const f2 = tail(f1);
      const e2 = tail(e1);
      const a2 = tail(a1);
      const fn1 = head(head(f1));
      const en1 = head(head(e1));
      if (((f2 === null) && (e2 === null) && (a2 === null))) {
        const op0 = head(argOps);
        const op1 = head(a1);
        const v0 = (
          al_eq(head(op0), sym("var"))
            ? al_map_get_or(srcEnv, head(tail(op0)), xaireMissingOperand)
            : xaireMissingOperand
        );
        const v1 = (
          al_eq(head(op1), sym("var"))
            ? al_map_get_or(srcEnv, head(tail(op1)), xaireMissingOperand)
            : xaireMissingOperand
        );
        if (((!(al_eq(v0, xaireMissingOperand))) && (!(al_eq(v1, xaireMissingOperand))))) {
          const m0 = mapPut(mapPut(new Map(), fn0, v0), fn1, v1);
          const m1 = (al_equal(fn0, en0) ? m0 : mapPut(m0, en0, v0));
          return [true, (al_equal(fn1, en1) ? m1 : mapPut(m1, en1, v1))];
        } else {
          const [ok0, rv0] = xaireEvalOp(op0, srcEnv, mdata, vt);
          if ((ok0 === null)) {
            return [null, null];
          } else {
            const [ok1, rv1] = xaireEvalOp(op1, srcEnv, mdata, vt);
            if ((ok1 === null)) {
              return [null, null];
            } else {
              const m0 = mapPut(mapPut(new Map(), fn0, rv0), fn1, rv1);
              const m1 = (al_equal(fn0, en0) ? m0 : mapPut(m0, en0, rv0));
              return [true, (al_equal(fn1, en1) ? m1 : mapPut(m1, en1, rv1))];
            }
          }
        }
      } else if ((pairp(f2) &&
        (tail(f2) === null) &&
        pairp(e2) &&
        (tail(e2) === null) &&
        pairp(a2) &&
        (tail(a2) === null))) {
        const fn2 = head(head(f2));
        const en2 = head(head(e2));
        const op0 = head(argOps);
        const op1 = head(a1);
        const op2 = head(a2);
        const v0 = (
          al_eq(head(op0), sym("var"))
            ? al_map_get_or(srcEnv, head(tail(op0)), xaireMissingOperand)
            : xaireMissingOperand
        );
        const v1 = (
          al_eq(head(op1), sym("var"))
            ? al_map_get_or(srcEnv, head(tail(op1)), xaireMissingOperand)
            : xaireMissingOperand
        );
        const v2 = (
          al_eq(head(op2), sym("var"))
            ? al_map_get_or(srcEnv, head(tail(op2)), xaireMissingOperand)
            : xaireMissingOperand
        );
        if (((!(al_eq(v0, xaireMissingOperand))) &&
          (!(al_eq(v1, xaireMissingOperand))) &&
          (!(al_eq(v2, xaireMissingOperand))))) {
          const m0 = mapPut(mapPut(mapPut(new Map(), fn0, v0), fn1, v1), fn2, v2);
          const m1 = (al_equal(fn0, en0) ? m0 : mapPut(m0, en0, v0));
          const m2 = (al_equal(fn1, en1) ? m1 : mapPut(m1, en1, v1));
          return [true, (al_equal(fn2, en2) ? m2 : mapPut(m2, en2, v2))];
        } else {
          const [ok0, rv0] = xaireEvalOp(op0, srcEnv, mdata, vt);
          if ((ok0 === null)) {
            return [null, null];
          } else {
            const [ok1, rv1] = xaireEvalOp(op1, srcEnv, mdata, vt);
            if ((ok1 === null)) {
              return [null, null];
            } else {
              const [ok2, rv2] = xaireEvalOp(op2, srcEnv, mdata, vt);
              if ((ok2 === null)) {
                return [null, null];
              } else {
                const m0 = mapPut(mapPut(mapPut(new Map(), fn0, rv0), fn1, rv1), fn2, rv2);
                const m1 = (al_equal(fn0, en0) ? m0 : mapPut(m0, en0, rv0));
                const m2 = (al_equal(fn1, en1) ? m1 : mapPut(m1, en1, rv1));
                return [true, (al_equal(fn2, en2) ? m2 : mapPut(m2, en2, rv2))];
              }
            }
          }
        }
      } else {
        return [null, null];
      }
    } else {
      return [null, null];
    }
  } else {
    return [null, null];
  }
}

/** Fast-path lookup macro for an SSA variable operand in `env`, returning `xaire-missing-operand` when non-var or unbound. */
// macro
function xaireFastVar(op, env) {
  return [sym("let"), [[sym("_xfv_op"), op]], [sym("if"), [sym("eq"), [sym("car"), sym("_xfv_op")], [sym("quote"), sym("var")]], [sym("get-or"), env, [sym("cadr"), sym("_xfv_op")], sym("xaire-missing-operand")], sym("xaire-missing-operand")]];
}

/** Cold fallback for instructions/terminators that mutate memory, stack, or take slow/trapping paths. */
// local
/** @param {XaaeAnyList} inst @param {XaaeAnyList} fn @param {XaaeAnyList} blk @param {bigint} pc @param {XaaeEnvMap} env @param {bigint} fuel @param {bigint} cyc @param {XaaeState} st @caps (!io !try) */
function xaireStepSlowInst(inst, fn, blk, pc, env, fuel, cyc, st) {
  const st1 = xaireSyncSt(st, fn, blk, pc, env, fuel, cyc);
  const [ok, res] = xaireExecInst(inst, st1);
  if ((!(ok === null))) {
    const nfn = al_vec_ref(res, 0n);
    const nblk = al_vec_ref(res, 1n);
    const ninsts = nth(3n, nblk);
    return xaireStepLoopFast(nfn, nblk, ninsts, al_len(ninsts), al_vec_ref(res, 2n), al_vec_ref(res, 3n), al_vec_ref(res, 13n), al_vec_ref(res, 14n), res);
  } else {
    const [ok2, res2] = xaireUnwindTrap(res, st1);
    if ((!(ok2 === null))) {
      const nfn = al_vec_ref(res2, 0n);
      const nblk = al_vec_ref(res2, 1n);
      const ninsts = nth(3n, nblk);
      return xaireStepLoopFast(nfn, nblk, ninsts, al_len(ninsts), al_vec_ref(res2, 2n), al_vec_ref(res2, 3n), al_vec_ref(res2, 13n), al_vec_ref(res2, 14n), res2);
    } else if ((pairp(res2) && al_eq(head(res2), sym("xaire-halt")))) {
      return [nth(1n, res2), nth(2n, res2)];
    } else {
      return [res2, xaireStTc(st1)];
    }
  }
}

/** Cold fallback for terminators not handled inline by `xaire-step-loop-fast`. */
// local
/** @param {XaaeAnyList} term @param {XaaeAnyList} fn @param {XaaeAnyList} blk @param {bigint} pc @param {XaaeEnvMap} env @param {bigint} fuel @param {bigint} cyc @param {XaaeState} st @caps (!io !try) */
function xaireStepSlowTerm(term, fn, blk, pc, env, fuel, cyc, st) {
  const st1 = xaireSyncSt(st, fn, blk, pc, env, fuel, cyc);
  const [ok, res] = xaireExecTerm(term, st1);
  if ((!(ok === null))) {
    const nfn = al_vec_ref(res, 0n);
    const nblk = al_vec_ref(res, 1n);
    const ninsts = nth(3n, nblk);
    return xaireStepLoopFast(nfn, nblk, ninsts, al_len(ninsts), al_vec_ref(res, 2n), al_vec_ref(res, 3n), al_vec_ref(res, 13n), al_vec_ref(res, 14n), res);
  } else {
    const [ok2, res2] = xaireUnwindTrap(res, st1);
    if ((!(ok2 === null))) {
      const nfn = al_vec_ref(res2, 0n);
      const nblk = al_vec_ref(res2, 1n);
      const ninsts = nth(3n, nblk);
      return xaireStepLoopFast(nfn, nblk, ninsts, al_len(ninsts), al_vec_ref(res2, 2n), al_vec_ref(res2, 3n), al_vec_ref(res2, 13n), al_vec_ref(res2, 14n), res2);
    } else if ((pairp(res2) && al_eq(head(res2), sym("xaire-halt")))) {
      return [nth(1n, res2), nth(2n, res2)];
    } else {
      return [res2, xaireStTc(st1)];
    }
  }
}

/**
 * Unpacked tail-recursive hot step loop keeping `(fn, blk, insts, ninsts, pc, env, fuel, cyc)` in registers
 * and executing pure AIR-H arithmetic, comparisons, constants, branches, jumps, and tailcalls with zero state-vector copies.
 */
// local
/** @param {XaaeAnyList} fn @param {XaaeAnyList} blk @param {readonly unknown[]} insts @param {bigint} ninsts @param {bigint} pc @param {XaaeEnvMap} env @param {bigint} fuel @param {bigint} cyc @param {XaaeState} st @caps (!io !try) */
function xaireStepLoopFast(fn, blk, insts, ninsts, pc, env, fuel, cyc, st) {
  if ((fuel <= 0n)) {
    return [[sym("trap"), "fuel", "fuel limit exhausted"], xaireStTc(st)];
  } else if ((pc < ninsts)) {
    const inst = al_vec_ref(insts, pc);
    const tag = head(inst);
    const dsts = head(tail(inst));
    const args = head(tail(tail(tail(inst))));
    const facts = head(tail(tail(tail(tail(inst)))));
    const chkf = xaireStChkf(st);
    if ((pairp(dsts) && (tail(dsts) === null) && ((chkf === null) || (facts === null)))) {
      const dnm = head(head(dsts));
      switch (tag) {
        case sym("h.const"):
        {
          if (pairp(args)) {
            const op0 = head(args);
            const t0 = head(op0);
            if ((al_eq(t0, sym("imm-i")) || al_eq(t0, sym("imm-f")))) {
              return xaireStepLoopFast(fn, blk, insts, ninsts, al_wrap((pc + 1n)), mapPut(env, dnm, head(tail(op0))), al_wrap((fuel - 1n)), al_wrap((cyc + 1n)), st);
            } else {
              return xaireStepSlowInst(inst, fn, blk, pc, env, fuel, cyc, st);
            }
          } else {
            return xaireStepSlowInst(inst, fn, blk, pc, env, fuel, cyc, st);
          }
        }
        case sym("h.add"):
        case sym("h.sub"):
        case sym("h.mul"):
        case sym("h.div"):
        case sym("h.mod"):
        {
          if ((pairp(args) && pairp(tail(args)) && (tail(tail(args)) === null))) {
            const v0 = xaireFastVar(head(args), env);
            const v1 = xaireFastVar(head(tail(args)), env);
            if ((numberp(v0) &&
              numberp(v1) &&
              (((!(al_eq(tag, sym("h.div")))) && (!(al_eq(tag, sym("h.mod"))))) || (!(v1 === 0n))))) {
              const r = (() => {
                switch (tag) {
                  case sym("h.add"):
                  {
                    return (v0 + v1);
                  }
                  case sym("h.sub"):
                  {
                    return (v0 - v1);
                  }
                  case sym("h.mul"):
                  {
                    return (v0 * v1);
                  }
                  case sym("h.div"):
                  {
                    return al_div(v0, v1);
                  }
                  default:
                  {
                    return al_mod(v0, v1);
                  }
                }
              })();
              if (((xaireStAstk(st) === null) || al_truthy(xaireFixnumP(r)))) {
                return xaireStepLoopFast(fn, blk, insts, ninsts, al_wrap((pc + 1n)), mapPut(env, dnm, r), al_wrap((fuel - 1n)), al_wrap((cyc + 1n)), st);
              } else {
                return xaireStepSlowInst(inst, fn, blk, pc, env, fuel, cyc, st);
              }
            } else {
              return xaireStepSlowInst(inst, fn, blk, pc, env, fuel, cyc, st);
            }
          } else {
            return xaireStepSlowInst(inst, fn, blk, pc, env, fuel, cyc, st);
          }
        }
        case sym("h.lt"):
        case sym("h.le"):
        case sym("h.gt"):
        case sym("h.ge"):
        case sym("h.num.eq"):
        {
          if ((pairp(args) && pairp(tail(args)) && (tail(tail(args)) === null))) {
            const v0 = xaireFastVar(head(args), env);
            const v1 = xaireFastVar(head(tail(args)), env);
            if ((numberp(v0) && numberp(v1))) {
              const b = (() => {
                switch (tag) {
                  case sym("h.lt"):
                  {
                    return al_bool((v0 < v1));
                  }
                  case sym("h.le"):
                  {
                    return al_bool((v0 <= v1));
                  }
                  case sym("h.gt"):
                  {
                    return al_bool((v0 > v1));
                  }
                  case sym("h.ge"):
                  {
                    return al_bool((v0 >= v1));
                  }
                  default:
                  {
                    return al_bool((v0 === v1));
                  }
                }
              })();
              return xaireStepLoopFast(fn, blk, insts, ninsts, al_wrap((pc + 1n)), mapPut(env, dnm, (al_truthy(b) ? [sym("xaire-b1"), true] : [sym("xaire-b1"), null])), al_wrap((fuel - 1n)), al_wrap((cyc + 1n)), st);
            } else {
              return xaireStepSlowInst(inst, fn, blk, pc, env, fuel, cyc, st);
            }
          } else {
            return xaireStepSlowInst(inst, fn, blk, pc, env, fuel, cyc, st);
          }
        }
        case sym("h.fx.add"):
        case sym("h.fx.sub"):
        case sym("h.fx.mul"):
        case sym("h.fx.and"):
        case sym("h.fx.or"):
        case sym("h.fx.xor"):
        case sym("h.fx.shl"):
        case sym("h.fx.shr"):
        {
          if ((pairp(args) && pairp(tail(args)) && (tail(tail(args)) === null))) {
            const v0 = xaireFastVar(head(args), env);
            const v1 = xaireFastVar(head(tail(args)), env);
            if ((al_truthy(xaireFixnumP(v0)) && al_truthy(xaireFixnumP(v1)))) {
              const r = (() => {
                switch (tag) {
                  case sym("h.fx.add"):
                  {
                    return al_wrap((v0 + v1));
                  }
                  case sym("h.fx.sub"):
                  {
                    return al_wrap((v0 - v1));
                  }
                  case sym("h.fx.mul"):
                  {
                    return al_wrap((v0 * v1));
                  }
                  case sym("h.fx.and"):
                  {
                    return (v0 & v1);
                  }
                  case sym("h.fx.or"):
                  {
                    return (v0 | v1);
                  }
                  case sym("h.fx.xor"):
                  {
                    return (v0 ^ v1);
                  }
                  case sym("h.fx.shl"):
                  {
                    return al_wrap((v0 << ((v1 & 63n) & 63n)));
                  }
                  default:
                  {
                    return (v0 >> ((v1 & 63n) & 63n));
                  }
                }
              })();
              return xaireStepLoopFast(fn, blk, insts, ninsts, al_wrap((pc + 1n)), mapPut(env, dnm, r), al_wrap((fuel - 1n)), al_wrap((cyc + 1n)), st);
            } else {
              return xaireStepSlowInst(inst, fn, blk, pc, env, fuel, cyc, st);
            }
          } else {
            return xaireStepSlowInst(inst, fn, blk, pc, env, fuel, cyc, st);
          }
        }
        case sym("h.fx.eq"):
        case sym("h.fx.lt"):
        case sym("h.fx.le"):
        case sym("h.fx.gt"):
        case sym("h.fx.ge"):
        {
          if ((pairp(args) && pairp(tail(args)) && (tail(tail(args)) === null))) {
            const v0 = xaireFastVar(head(args), env);
            const v1 = xaireFastVar(head(tail(args)), env);
            if ((al_truthy(xaireFixnumP(v0)) && al_truthy(xaireFixnumP(v1)))) {
              const b = (() => {
                switch (tag) {
                  case sym("h.fx.eq"):
                  {
                    return al_bool((v0 === v1));
                  }
                  case sym("h.fx.lt"):
                  {
                    return al_bool((v0 < v1));
                  }
                  case sym("h.fx.le"):
                  {
                    return al_bool((v0 <= v1));
                  }
                  case sym("h.fx.gt"):
                  {
                    return al_bool((v0 > v1));
                  }
                  default:
                  {
                    return al_bool((v0 >= v1));
                  }
                }
              })();
              return xaireStepLoopFast(fn, blk, insts, ninsts, al_wrap((pc + 1n)), mapPut(env, dnm, (al_truthy(b) ? [sym("xaire-b1"), true] : [sym("xaire-b1"), null])), al_wrap((fuel - 1n)), al_wrap((cyc + 1n)), st);
            } else {
              return xaireStepSlowInst(inst, fn, blk, pc, env, fuel, cyc, st);
            }
          } else {
            return xaireStepSlowInst(inst, fn, blk, pc, env, fuel, cyc, st);
          }
        }
        case sym("h.eq"):
        case sym("h.ne"):
        {
          if ((pairp(args) && pairp(tail(args)) && (tail(tail(args)) === null))) {
            const v0 = xaireFastVar(head(args), env);
            const v1 = xaireFastVar(head(tail(args)), env);
            if (((!(al_eq(v0, xaireMissingOperand))) &&
              (!(al_eq(v1, xaireMissingOperand))) &&
              (!pairp(v0)) &&
              (!pairp(v1)))) {
              const b = (al_eq(tag, sym("h.eq")) ? al_eq(v0, v1) : al_bool((!(al_eq(v0, v1)))));
              return xaireStepLoopFast(fn, blk, insts, ninsts, al_wrap((pc + 1n)), mapPut(env, dnm, (al_truthy(b) ? [sym("xaire-b1"), true] : [sym("xaire-b1"), null])), al_wrap((fuel - 1n)), al_wrap((cyc + 1n)), st);
            } else {
              return xaireStepSlowInst(inst, fn, blk, pc, env, fuel, cyc, st);
            }
          } else {
            return xaireStepSlowInst(inst, fn, blk, pc, env, fuel, cyc, st);
          }
        }
        case sym("h.null?"):
        {
          if ((pairp(args) && (tail(args) === null))) {
            const v0 = xaireFastVar(head(args), env);
            if (((!(al_eq(v0, xaireMissingOperand))) && (!pairp(v0)))) {
              return xaireStepLoopFast(fn, blk, insts, ninsts, al_wrap((pc + 1n)), mapPut(env, dnm, ((v0 === null) ? [sym("xaire-b1"), true] : [sym("xaire-b1"), null])), al_wrap((fuel - 1n)), al_wrap((cyc + 1n)), st);
            } else {
              return xaireStepSlowInst(inst, fn, blk, pc, env, fuel, cyc, st);
            }
          } else {
            return xaireStepSlowInst(inst, fn, blk, pc, env, fuel, cyc, st);
          }
        }
        default:
        {
          return xaireStepSlowInst(inst, fn, blk, pc, env, fuel, cyc, st);
        }
      }
    } else {
      return xaireStepSlowInst(inst, fn, blk, pc, env, fuel, cyc, st);
    }
  } else {
    const term = nth(4n, blk);
    const ttag = head(term);
    const targs = head(tail(tail(term)));
    const chkf = xaireStChkf(st);
    if ((!(chkf === null))) {
      return xaireStepSlowTerm(term, fn, blk, pc, env, fuel, cyc, st);
    } else {
      switch (ttag) {
        case sym("br"):
        {
          if ((pairp(targs) && pairp(tail(targs)) && pairp(tail(tail(targs))))) {
            const cnd = xaireFastVar(head(targs), env);
            if (al_eq(cnd, xaireMissingOperand)) {
              return xaireStepSlowTerm(term, fn, blk, pc, env, fuel, cyc, st);
            } else {
              const bref = (al_truthy(xaireB1TrueP(cnd)) ? head(tail(targs)) : head(tail(tail(targs))));
              const tblk = (nth(4n, fn)).get(head(tail(bref)));
              if ((tblk === null)) {
                return xaireStepSlowTerm(term, fn, blk, pc, env, fuel, cyc, st);
              } else {
                const [ok, nenv] = xaireBindEdgeFast(nth(2n, tblk), head(tail(tail(bref))), env, env, xaireStData(st), nth(6n, fn));
                if ((ok === null)) {
                  return xaireStepSlowTerm(term, fn, blk, pc, env, fuel, cyc, st);
                } else {
                  const ni = nth(3n, tblk);
                  return xaireStepLoopFast(fn, tblk, ni, al_len(ni), 0n, nenv, al_wrap((fuel - 1n)), al_wrap((cyc + 1n)), st);
                }
              }
            }
          } else {
            return xaireStepSlowTerm(term, fn, blk, pc, env, fuel, cyc, st);
          }
        }
        case sym("jump"):
        {
          if (((head(tail(tail(tail(term)))) === null) &&
            pairp(targs) &&
            al_eq(head(head(targs)), sym("blk-ref")) &&
            (al_map_get_or(env, sym("xaire-join-results"), null) === null))) {
            const bref = head(targs);
            const tblk = (nth(4n, fn)).get(head(tail(bref)));
            if ((tblk === null)) {
              return xaireStepSlowTerm(term, fn, blk, pc, env, fuel, cyc, st);
            } else {
              const [ok, nenv] = xaireBindEdgeFast(nth(2n, tblk), head(tail(tail(bref))), env, env, xaireStData(st), nth(6n, fn));
              if ((ok === null)) {
                return xaireStepSlowTerm(term, fn, blk, pc, env, fuel, cyc, st);
              } else {
                const ni = nth(3n, tblk);
                return xaireStepLoopFast(fn, tblk, ni, al_len(ni), 0n, nenv, al_wrap((fuel - 1n)), al_wrap((cyc + 1n)), st);
              }
            }
          } else {
            return xaireStepSlowTerm(term, fn, blk, pc, env, fuel, cyc, st);
          }
        }
        case sym("tailcall"):
        case sym("tailcall.u"):
        {
          if (((head(tail(tail(tail(term)))) === null) &&
            (xaireStKstk(st) === null) &&
            (xaireStAstk(st) === null) &&
            pairp(targs) &&
            (!(head(tail(head(targs))) === null)))) {
            const callee = xaireStFmap(st).get(head(tail(head(targs))));
            if ((callee === null)) {
              return xaireStepSlowTerm(term, fn, blk, pc, env, fuel, cyc, st);
            } else {
              const eblk = (nth(4n, callee)).get(nth(5n, callee));
              if ((!(eblk === null))) {
                const [ok, env2] = xaireBindCallFast(nth(2n, callee), nth(2n, eblk), tail(targs), env, xaireStData(st), nth(6n, fn));
                if ((ok === null)) {
                  return xaireStepSlowTerm(term, fn, blk, pc, env, fuel, cyc, st);
                } else {
                  const ni = nth(3n, eblk);
                  const st2 = ((xaireStCurClo(st) === null) ? st : mapPut(st, 21n, null));
                  return xaireStepLoopFast(callee, eblk, ni, al_len(ni), 0n, env2, al_wrap((fuel - 1n)), al_wrap((cyc + 1n)), st2);
                }
              } else {
                return xaireStepSlowTerm(term, fn, blk, pc, env, fuel, cyc, st);
              }
            }
          } else {
            return xaireStepSlowTerm(term, fn, blk, pc, env, fuel, cyc, st);
          }
        }
        default:
        {
          return xaireStepSlowTerm(term, fn, blk, pc, env, fuel, cyc, st);
        }
      }
    }
  }
}

/** Main trampoline step loop (100% tail-recursive), returning (values outcome final-tc) with `xa-try` trap unwinding. */
// local
/** @param {XaaeState} st @caps (!io !try) */
function xaireStepLoop(st) {
  const fn = xaireStFn(st);
  const blk = xaireStBlk(st);
  const insts = nth(3n, blk);
  return xaireStepLoopFast(fn, blk, insts, al_len(insts), xaireStPc(st), xaireStEnv(st), xaireStFuel(st), xaireStCyc(st), st);
}

/** Coerces a parsed CLI literal argument into the raw AIR-L wrapper expected by an entry parameter's declared type. */
/** @param {unknown} arg @param {unknown} pty */
function xaireCoerceCliArg(arg, pty) {
  if (al_equal(pty, "i64")) {
    return xaireMkI64((numberp(arg) ? arg : 0n));
  } else if (al_equal(pty, "i32")) {
    return xaireMkIntTyped((numberp(arg) ? arg : 0n), "i32");
  } else if (al_equal(pty, "i16")) {
    return xaireMkIntTyped((numberp(arg) ? arg : 0n), "i16");
  } else if (al_equal(pty, "i8")) {
    return xaireMkIntTyped((numberp(arg) ? arg : 0n), "i8");
  } else if (al_equal(pty, "f64")) {
    return xaireMkF64((f64p(arg) ? arg : (numberp(arg) ? f64(arg) : f64(0n))));
  } else if (al_equal(pty, "f32")) {
    return xaireMkF64(xaireRoundF32((f64p(arg) ? arg : (numberp(arg) ? f64(arg) : f64(0n)))));
  } else if (al_equal(pty, "b1")) {
    return xaireMkB1(al_bool((!(arg === null))));
  } else if (al_equal(pty, "ptr")) {
    return xaireMkPtr((numberp(arg) ? arg : 0n));
  } else {
    return arg;
  }
}

/** Coerces CLI arguments pairwise against the entry function's parameter list. */
/** @param {XaaeAnyList} args @param {XaaeAnyList} params @param {XaaeAnyList} acc @returns {XaaeAnyList} */
function xaireCoerceCliArgs(args, params, acc) {
  if ((args === null)) {
    return reverse(acc);
  } else if ((params === null)) {
    return xaireAppend(reverse(acc), args);
  } else {
    return xaireCoerceCliArgs(tail(args), tail(params), cons(xaireCoerceCliArg(head(args), nth(1n, head(params))), acc));
  }
}

/** Writes a `raw` data section's byte sequence into virtual memory and yields the updated memory and byte length. */
/** @param {XaaeMemMap} mem @param {unknown} addr @param {XaaeIntList} bs @param {bigint} i */
function xaireWriteRawBytesLoop(mem, addr, bs, i) {
  if ((bs === null)) {
    return [mem, i];
  } else {
    return xaireWriteRawBytesLoop(xaireWriteByte(mem, (addr + i), head(bs)), addr, tail(bs), al_wrap((i + 1n)));
  }
}

/**
 * Allocates all `xaire-raw-bytes` module data buffers into virtual memory (8-byte aligned from
 * 0x08000000) and rebinds their data labels to raw pointers.
 */
/** @param {XaaeStrList} keys @param {XaaeStrMap} mdata @param {XaaeMemMap} mem @param {unknown} dptr */
function xaireMaterializeRawDataLoop(keys, mdata, mem, dptr) {
  if ((keys === null)) {
    return [mdata, mem];
  } else {
    const k = head(keys);
    const v = mdata.get(k);
    if (al_truthy(xaireTagHeadP(v, sym("xaire-raw-bytes")))) {
      const [nmem, nbytes] = xaireWriteRawBytesLoop(mem, dptr, nth(1n, v), 0n);
      const step = ((nbytes <= 0n) ? 8n : (al_div((nbytes + 7n), 8n) * 8n));
      const nmdata = mapPut(mdata, k, xaireMkPtr(dptr));
      return xaireMaterializeRawDataLoop(tail(keys), nmdata, nmem, (dptr + step));
    } else {
      return xaireMaterializeRawDataLoop(tail(keys), mdata, mem, dptr);
    }
  }
}

/** Extracts the concatenated stdout string recorded in TC slot -3 when running with I/O capture enabled. */
/** @param {XaaeMemMap} tc @returns {string} */
function xaireTcCapturedStdout(tc) {
  const cap = tc.get(-3n);
  if ((pairp(cap) && al_eq(head(cap), sym("capture")))) {
    return bytesConcat(reverse(tail(cap)));
  } else {
    return "";
  }
}

/**
 * Materializes raw data, selects the entry function, binds coerced CLI args, and runs the step loop
 * with optional stdout capture into TC slot -3 (returning `(values outcome captured-stdout)`).
 */
/** @param {XaaeAnyList} mod @param {(string | null)} fnNameOpt @param {XaaeAnyList} cliArgs @param {unknown} fuel @param {boolean} checkFacts @param {boolean} captureIo @caps (!io !try) @returns {[XaaeAnyList, string]} */
function xaireEvalModuleOpts(mod, fnNameOpt, cliArgs, fuel, checkFacts, captureIo) {
  const mdata0 = nth(2n, mod);
  const fmap = nth(3n, mod);
  const forder = nth(4n, mod);
  const fname = ((!(fnNameOpt === null)) ? fnNameOpt : (fmap.has("xa_main") ? "xa_main" : (fmap.has("main") ? "main" : al_list_head_or(forder, "xa_main"))));
  const entryFn = fmap.get(fname);
  if ((entryFn === null)) {
    return [[sym("trap"), "user", ("function not found: " + fname)], ""];
  } else {
    const [mdata, mem] = xaireMaterializeRawDataLoop(mapKeys(mdata0), mdata0, new Map(), 134217728n);
    const fparams = nth(2n, entryFn);
    const cargs = xaireCoerceCliArgs(cliArgs, fparams, null);
    const bmap = nth(4n, entryFn);
    const eblk = bmap.get(nth(5n, entryFn));
    const tc0 = xaireTcInit();
    const tc = (al_truthy(captureIo) ? mapPut(tc0, -3n, cons(sym("capture"), null)) : tc0);
    const [ok, env1] = xaireBindParamsLoop(fparams, cargs, new Map(), checkFacts, new Map(), mem, fname);
    if ((ok === null)) {
      return [env1, ""];
    } else {
      const [ok2, env2] = xaireBindParamsLoop(nth(2n, eblk), cargs, env1, checkFacts, new Map(), mem, (fname + ":entry"));
      if ((ok2 === null)) {
        return [env2, ""];
      } else {
        const [res, finalTc] = xaireStepLoop([
  entryFn,
  eblk,
  0n,
  env2,
  null,
  null,
  null,
  1n,
  new Map(),
  new Map(),
  mem,
  xaireHpInit(),
  tc,
  fuel,
  0n,
  mdata,
  fmap,
  checkFacts,
  1n,
  0n,
  new Map(),
  null
]);
        const erets = nth(3n, entryFn);
        const en = xaireListLen(erets);
        const fres = (
          (pairp(res) &&
            al_eq(head(res), sym("done")) &&
            (!(al_truthy(xaireVarResultsP(nth(7n, entryFn))))) &&
            (en >= 1n) &&
            (xaireListLen(tail(res)) < en))
            ? cons(sym("done"), xaireFitMvVals(tail(res), en, null))
            : res
        );
        return [fres, xaireTcCapturedStdout(finalTc)];
      }
    }
  }
}

/**
 * Materializes raw data, selects the entry function (`--call`, `xa_main`, `main`, or first func),
 * binds coerced CLI args, and starts the trampoline step loop.
 */
/** @param {XaaeAnyList} mod @param {(string | null)} fnNameOpt @param {XaaeAnyList} cliArgs @param {unknown} fuel @param {boolean} checkFacts @caps (!io !try) @returns {XaaeAnyList} */
function xaireEvalModule(mod, fnNameOpt, cliArgs, fuel, checkFacts) {
  const [res, _out] = xaireEvalModuleOpts(mod, fnNameOpt, cliArgs, fuel, checkFacts, null);
  return res;
}

/** Parses an AIR module source string and executes it, turning parse failures into `(trap "parse" ...)` results. */
/** @param {unknown} src @param {(string | null)} fnName @param {XaaeAnyList} args @param {unknown} fuel @param {boolean} checkFacts @caps (!io !try) @returns {XaaeAnyList} */
function xaireRunSrc(src, fnName, args, fuel, checkFacts) {
  const mr = xaireParseModule(src);
  if (al_truthy(xaireErrP(mr))) {
    return [sym("trap"), "parse", tail(mr)];
  } else {
    return xaireEvalModule(tail(mr), fnName, args, fuel, checkFacts);
  }
}

/** Parses and runs an AIR module with stdout capture enabled, returning `(values outcome captured-stdout)`. */
/** @param {unknown} src @param {(string | null)} fnName @param {XaaeAnyList} args @param {unknown} fuel @param {boolean} checkFacts @caps (!io !try) @returns {[XaaeAnyList, string]} */
function xaireRunSrcIo(src, fnName, args, fuel, checkFacts) {
  const mr = xaireParseModule(src);
  if (al_truthy(xaireErrP(mr))) {
    return [[sym("trap"), "parse", tail(mr)], ""];
  } else {
    return xaireEvalModuleOpts(tail(mr), fnName, args, fuel, checkFacts, true);
  }
}

/** Formats a terminal interpreter outcome (`done`, `trap`, or `fact-fail`) into its canonical CLI/test output line. */
/** @param {XaaeAnyList} res @returns {string} */
function xaireResOkStr(res) {
  if (al_eq(head(res), sym("done"))) {
    const vs = tail(res);
    if ((vs === null)) {
      return "(values)";
    } else if ((tail(vs) === null)) {
      return xaireFormatVal(head(vs));
    } else {
      return ("(values " + (xaireJoinSp(xaireFmtValsList(vs, null)) + ")"));
    }
  } else if (al_eq(head(res), sym("trap"))) {
    return ("(trap " + (nth(1n, res) + (" " + (formatSexp(nth(2n, res)) + ")"))));
  } else {
    return ("(fact-fail " + (formatSexp(nth(1n, res)) + ")"));
  }
}

/** Executes one self-test AIR module against an expected result tag/value and records its pass/fail entry. */
// local
/** @param {string} name @param {string} src @param {(string | null)} fn @param {XaaeAnyList} args @param {unknown} fuel @param {boolean} chk @param {string} expTag @param {string} expVal @param {XaaeStList} acc @caps (!io !try) @returns {XaaeStList} */
function xaireStCheck(name, src, fn, args, fuel, chk, expTag, expVal, acc) {
  const [res, _out] = xaireRunSrcIo(src, fn, args, fuel, chk);
  const tag = head(res);
  const pass = ((!(al_eq(tag, expTag))) ? null : (al_eq(expTag, sym("done")) ? al_equal(xaireResOkStr(res), expVal) : (al_eq(expTag, sym("trap")) ? al_equal(nth(1n, res), expVal) : (al_eq(expTag, sym("fact-fail")) ? true : null))));
  return cons([name, pass, xaireResOkStr(res), expVal], acc);
}

/** Executes one self-test AIR module with stdout capture and verifies both outcome and exact stdout bytes. */
// local
/** @param {string} name @param {string} src @param {(string | null)} fn @param {XaaeAnyList} args @param {unknown} fuel @param {boolean} chk @param {string} expTag @param {string} expVal @param {string} expOut @param {XaaeStList} acc @caps (!io !try) @returns {XaaeStList} */
function xaireStCheckIo(name, src, fn, args, fuel, chk, expTag, expVal, expOut, acc) {
  const [res, out] = xaireRunSrcIo(src, fn, args, fuel, chk);
  const tag = head(res);
  const resOk = ((!(al_eq(tag, expTag))) ? null : (al_eq(expTag, sym("done")) ? al_equal(xaireResOkStr(res), expVal) : (al_eq(expTag, sym("trap")) ? al_equal(nth(1n, res), expVal) : (al_eq(expTag, sym("fact-fail")) ? true : null))));
  const pass = (al_truthy(resOk) ? al_equal(out, expOut) : null);
  return cons(
    [
      name,
      pass,
      (xaireResOkStr(res) + (" stdout=" + formatSexp(out))),
      (expVal + (" stdout=" + formatSexp(expOut)))
    ],
    acc
  );
}

/**
 * Runs the built-in AIR-H, AIR-L, TCO, arena, catch-ret, IEEE-754/FMA, SIMD, atomic,
 * fact-check, and privileged-op regression suite.
 */
/** @caps (!io !try) @returns {XaaeStList} */
function xaireRunAllSelfTests() {
  const acc = null;
  const m1 = "(air-module m1\n                (func sum-list ((xs val) (acc val)) -> (val)\n                  (block entry ((xs val) (acc val))\n                    (= (c b1) (h.null? xs))\n                    (br c done step))\n                  (block done () (ret acc))\n                  (block step ()\n                    (= p (h.refine xs (kind pair)))\n                    (= tl (h.cdr p))\n                    (= hd (h.car p))\n                    (= s (h.add acc hd))\n                    (jump entry tl s)))\n                (func xa_main () -> (val)\n                  (block entry ()\n                    (= n0 (h.const nil))\n                    (= c4 (h.const 40)) (= l4 (h.cons c4 n0))\n                    (= c3 (h.const 30)) (= l3 (h.cons c3 l4))\n                    (= c2 (h.const 20)) (= l2 (h.cons c2 l3))\n                    (= c1 (h.const 10)) (= l1 (h.cons c1 l2))\n                    (= z (h.const 0))\n                    (= r (call sum-list l1 z))\n                    (ret r))))";
  const acc_2 = xaireStCheck("1.airh_sum_list", m1, "xa_main", null, 100000n, true, sym("done"), "100", acc);
  const m2 = "(air-module m2\n                (func fact ((n val) (acc val)) -> (val)\n                  (block entry ((n val) (acc val))\n                    (= one (h.const 1))\n                    (= done? (h.le n one))\n                    (br done? bdone bstep))\n                  (block bdone () (ret acc))\n                  (block bstep ()\n                    (= one2 (h.const 1))\n                    (= n1 (h.sub n one2))\n                    (= acc1 (h.mul acc n))\n                    (tailcall fact n1 acc1)))\n                (func xa_main () -> (val)\n                  (block entry ()\n                    (= n (h.const 25))\n                    (= a (h.const 1))\n                    (= r (call fact n a))\n                    (ret r))))";
  const acc_3 = xaireStCheck("2.airh_fact25_bigint", m2, "xa_main", null, 100000n, true, sym("done"), "15511210043330985984000000", acc_2);
  const m3 = "(air-module m3\n                (func ping ((n val) (acc val)) -> (val)\n                  (block entry ((n val) (acc val))\n                    (= z (h.const 0))\n                    (= c (h.le n z))\n                    (br c done step))\n                  (block done () (ret acc))\n                  (block step ()\n                    (= one (h.const 1))\n                    (= n1 (h.sub n one))\n                    (= a1 (h.add acc one))\n                    (tailcall pong n1 a1)))\n                (func pong ((n val) (acc val)) -> (val)\n                  (block entry ((n val) (acc val))\n                    (= z (h.const 0))\n                    (= c (h.le n z))\n                    (br c done step))\n                  (block done () (ret acc))\n                  (block step ()\n                    (= one (h.const 1))\n                    (= n1 (h.sub n one))\n                    (= a1 (h.add acc one))\n                    (tailcall ping n1 a1)))\n                (func xa_main () -> (val)\n                  (block entry ()\n                    (= n (h.const 50000))\n                    (= z (h.const 0))\n                    (tailcall ping n z))))";
  const acc_4 = xaireStCheck("3.mutual_tco_50000", m3, "xa_main", null, 2000000n, null, sym("done"), "50000", acc_3);
  const m4 = "(air-module m4\n                (func xa_main () -> (val val)\n                  (block entry ()\n                    (= m (h.const -1152921504606846976))\n                    (= neg1 (h.const -1))\n                    (= big (h.div m neg1))\n                    (= fxw (h.fx.div m neg1))\n                    (ret big fxw))))";
  const acc_5 = xaireStCheck("4.hdiv_vs_hfxdiv", m4, "xa_main", null, 10000n, null, sym("done"), "(values 1152921504606846976 -1152921504606846976)", acc_4);
  const m5 = "(air-module m5\n                (func xa_main () -> (val)\n                  (block entry ()\n                    (= a (h.const 10)) (= b (h.const 0))\n                    (= r (h.div a b)) (ret r))))";
  const acc_6 = xaireStCheck("5.hdiv_div0_trap", m5, "xa_main", null, 1000n, null, sym("trap"), "div0", acc_5);
  const m6 = "(air-module m6\n                (func xa_main () -> (val)\n                  (block entry ()\n                    (= a (h.const 1152921504606846975))\n                    (= one (h.const 1))\n                    (= w (h.fx.add a one))\n                    (= s65 (h.const 65))\n                    (= sh (h.fx.shl one s65))\n                    (= xr (h.fx.xor sh one))\n                    (= res (h.fx.add w xr))\n                    (ret res))))";
  const acc_7 = xaireStCheck("6.hfx_wrap_shift64", m6, "xa_main", null, 1000n, null, sym("done"), "-1152921504606846973", acc_6);
  const m7 = "(air-module m7\n                (func xa_main () -> (val)\n                  (block entry ()\n                    (= c1 (h.const 10)) (= c2 (h.const 20)) (= c3 (h.const 30))\n                    (= v (h.vec.new c1 c2 c3))\n                    (= neg1 (h.const -1))\n                    (= last (h.vec.ref v neg1))\n                    (= i1 (h.const 1)) (= c99 (h.const 99))\n                    (= v2 (h.vec.set.reuse v i1 c99))\n                    (= mid (h.vec.ref v2 i1))\n                    (= ln (h.vec.len v2))\n                    (= s1 (h.add last mid))\n                    (= s2 (h.add s1 ln))\n                    (ret s2))))";
  const acc_8 = xaireStCheck("7.hvec_ops_neg_reuse", m7, "xa_main", null, 1000n, null, sym("done"), "132", acc_7);
  const m7b = "(air-module m7b\n                 (func xa_main () -> (val)\n                   (block entry ()\n                     (= c1 (h.const 1))\n                     (= v (h.vec.new c1))\n                     (= i5 (h.const 5))\n                     (= r (h.vec.ref v i5))\n                     (ret r))))";
  const acc_9 = xaireStCheck("8.hvec_bounds_trap", m7b, "xa_main", null, 1000n, null, sym("trap"), "bounds", acc_8);
  const m9 = "(air-module m9\n                (func add-k ((k val) (x val)) -> (val)\n                  (block entry ((k val) (x val))\n                    (= s (h.add k x)) (ret s)))\n                (func xa_main () -> (val)\n                  (block entry ()\n                    (= k (h.const 7))\n                    (= clo (h.clo.new add-k k))\n                    (= arg (h.const 35))\n                    (= cv (call.clo clo arg))\n                    (= s1 (h.const (str \"ab\"))) (= s2 (h.const (str \"cd\")))\n                    (= sc (h.str.cat s1 s2))\n                    (= sl (h.str.len sc))\n                    (= i2 (h.const 2))\n                    (= ch (h.str.byte sc i2))\n                    (= mp0 (h.const (quote nil)))\n                    (= r1 (h.add cv sl))\n                    (= r2 (h.add r1 ch))\n                    (ret r2))))";
  const acc_10 = xaireStCheck("9.hclo_and_hstr", m9, "xa_main", null, 1000n, null, sym("done"), "145", acc_9);
  const m9b = "(air-module m9b\n                 (func xa_main ((m val)) -> (val)\n                   (block entry ((m val))\n                     (= k1 (h.const (sym a))) (= v1 (h.const 11))\n                     (= k2 (h.const (sym b))) (= v2 (h.const 31))\n                     (= m1 (h.map.put m k1 v1))\n                     (= m2 (h.map.put.reuse m1 k2 v2))\n                     (= g1 (h.map.get m2 k1))\n                     (= g2 (h.map.get m2 k2))\n                     (= s (h.add g1 g2))\n                     (ret s))))";
  const acc_11 = xaireStCheck("10.hmap_put_get", m9b, "xa_main", [new Map()], 1000n, null, sym("done"), "42", acc_10);
  const m11 = "(air-module m11\n                 (func thrower ((x val) (y val)) -> (val)\n                   (block entry ((x val) (y val))\n                     (h.arena.enter)\n                     (= p (h.cons x y))\n                     (h.catch-ret x y p)))\n                 (func mid ((a val) (b val)) -> (val val val)\n                   (block entry ((a val) (b val))\n                     (= r (call thrower a b))\n                     (ret r r r)))\n                 (func xa_main () -> (val val val)\n                   (block entry ()\n                     (= a (h.const 10)) (= b (h.const 20))\n                     (h.catch.enter (blk caught))\n                     (= (r1 r2 r3) (call mid a b))\n                     (h.catch.exit)\n                     (ret r1 r2 r3))\n                   (block caught ((v0 val) (v1 val) (vp val))\n                     (= hd (h.car vp))\n                     (= tl (h.cdr vp))\n                     (= s (h.add hd tl))\n                     (ret v0 v1 s))))";
  const acc_12 = xaireStCheck("11.catch_ret_mv_unwind", m11, "xa_main", null, 1000n, null, sym("done"), "(values 10 20 30)", acc_11);
  const m12 = "(air-module m12\n                 (func xa_main () -> (val)\n                   (block entry ()\n                     (h.arena.enter)\n                     (= a (h.const 11)) (= b (h.const 22))\n                     (= p (h.cons a b))\n                     (= p2 (h.arena.exit p))\n                     (= x (h.car p2))\n                     (= y (h.cdr p2))\n                     (= s (h.add x y))\n                     (ret s))))";
  const acc_13 = xaireStCheck("12.arena_evac_ok", m12, "xa_main", null, 1000n, null, sym("done"), "33", acc_12);
  const m12b = "(air-module m12b\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (h.arena.enter)\n                      (= a (h.const 11)) (= b (h.const 22))\n                      (= dead (h.cons a b))\n                      (= keep (h.const 7))\n                      (= _k (h.arena.exit keep))\n                      (= boom (h.car dead))\n                      (ret boom))))";
  const acc_14 = xaireStCheck("13.arena_uaf_trap", m12b, "xa_main", null, 1000n, null, sym("trap"), "arena-use-after-free", acc_13);
  const m14 = "(air-module m14\n                 (func xa_main () -> (val val)\n                   (block entry ()\n                     (= a (h.const 1)) (= b (h.const 2))\n                     (jump swapped b a))\n                   (block swapped ((x val) (y val))\n                     (ret x y))))";
  const acc_15 = xaireStCheck("14.block_param_swap", m14, "xa_main", null, 1000n, null, sym("done"), "(values 2 1)", acc_14);
  const m14b = "(air-module m14b\n                  (func xa_main () -> (val)\n                    (block entry () (jump loop))\n                    (block loop () (h.fuel) (jump loop))))";
  const acc_16 = xaireStCheck("15.fuel_trap", m14b, "xa_main", null, 200n, null, sym("trap"), "fuel", acc_15);
  const m16 = "(air-module m16\n                 (func xa_main () -> (i64 i64 i64)\n                   (block entry ()\n                     (= (p ptr) (l.alloc (i 24) (i 2056)))\n                     (l.store i64 p (i 8) (i 111))\n                     (l.store i64 p (i 16) (i 222))\n                     (= (v val) (l.tag p (i 1)))\n                     (= (c0 i64) (l.load i64 v (i 7)))\n                     (= (c1 i64) (l.load i64 v (i 15)))\n                     (= (hdr i64) (l.load i64 v (i -1)))\n                     (ret c0 c1 hdr))))";
  const acc_17 = xaireStCheck("16.airl_tag_folded_mem", m16, "xa_main", null, 1000n, null, sym("done"), "(values 111 222 2056)", acc_16);
  const m17 = "(air-module m17\n                 (func xa_main () -> (i64 b1 i64 b1 i64 b1)\n                   (block entry ()\n                     (= ((s1 i64) (ov1 b1)) (l.add.ovf (i 9223372036854775807) (i 1)))\n                     (= ((p1 i64) (ov2 b1)) (l.mul.ovf (i 4294967296) (i 4294967296)))\n                     (= ((d1 i64) (bw b1)) (l.sub.c (i 1) (i 2)))\n                     (ret s1 ov1 p1 ov2 d1 bw))))";
  const acc_18 = xaireStCheck("17.airl_ovf_carry", m17, "xa_main", null, 1000n, null, sym("done"), "(values -9223372036854775808 t 0 t -1 t)", acc_17);
  const m18 = "(air-module m18\n                 (func xa_main () -> (i64 i64 val val val val)\n                   (block entry ()\n                     (= (q i64) (l.sdiv (i -9223372036854775808) (i -1)))\n                     (= (r i64) (l.srem (i -9223372036854775808) (i -1)))\n                     (= lo (l.fix.word q) (facts fix))\n                     (= hi (l.fix.word (i 9223372036854775807)) (facts fix))\n                     (= neg (l.fix.word (i -7)) (facts fix))\n                     (= small (l.fix.word (i 15)) (facts fix))\n                     (ret q r lo hi neg small))))";
  const acc_19 = xaireStCheck("18.airl_sdiv_min_neg1", m18, "xa_main", null, 1000n, true, sym("done"), "(values -9223372036854775808 0 -1152921504606846976 1152921504606846975 -1 1)", acc_18);
  const m18b = "(air-module m18b\n                  (func xa_main () -> (i64)\n                    (block entry ()\n                      (= (q i64) (l.sdiv (i 7) (i 0)))\n                      (ret q))))";
  const acc_20 = xaireStCheck("19.airl_sdiv_div0", m18b, "xa_main", null, 1000n, null, sym("trap"), "div0", acc_19);
  const m20 = "(air-module m20\n                 (func xa_main () -> (i64 i64 i64 i64)\n                   (block entry ()\n                     (= (z1 i64) (l.clz (i 0)))\n                     (= (z2 i64) (l.ctz (i 0)))\n                     (= (rr i64) (l.rotr32 (i 1) (i 1)))\n                     (= (pc i64) (l.popcnt (i 255)))\n                     (ret z1 z2 rr pc))))";
  const acc_21 = xaireStCheck("20.airl_clz_ctz_rotr32", m20, "xa_main", null, 1000n, null, sym("done"), "(values 64 64 2147483648 8)", acc_20);
  const m21 = "(air-module m21\n                 (func xa_main () -> (i64 i64 i64)\n                   (block entry ()\n                     (= (i1 i64) (l.cvt.i64.f64 (f nan)))\n                     (= (i2 i64) (l.cvt.i64.f64 (f 1e30)))\n                     (= (a f64) (l.fadd (f 1.0) (f #x3cb0000000000000)))\n                     (= (b f64) (l.fsub (f 1.0) (f #x3cb0000000000000)))\n                     (= (fm f64) (l.fma a b (f -1.0)))\n                     (= (fb i64) (l.bitcast i64 fm))\n                     (ret i1 i2 fb))))";
  const acc_22 = xaireStCheck("21.airl_f64_sentinel_fma", m21, "xa_main", null, 1000n, null, sym("done"), "(values -9223372036854775808 -9223372036854775808 -5084563979301289984)", acc_21);
  const m22 = "(air-module m22\n                 (func xa_main () -> (i64 b1 i64 i64)\n                   (block entry ()\n                     (= (p ptr) (l.alloc (i 16) (i 8)))\n                     (l.store i64 p (i 8) (i 10))\n                     (= ((old1 i64) (ok1 b1)) (l.cas i64 p (i 8) (i 10) (i 25)) (ord acqrel))\n                     (= (old2 i64) (l.xadd i64 p (i 8) (i 5)) (ord acqrel))\n                     (= (fin i64) (l.load.acq i64 p (i 8)) (ord acq))\n                     (ret old1 ok1 old2 fin))))";
  const acc_23 = xaireStCheck("22.airl_atomics", m22, "xa_main", null, 1000n, null, sym("done"), "(values 10 t 25 30)", acc_22);
  const m22b = "(air-module m22b\n                  (func xa_main () -> (i64)\n                    (block entry ()\n                      (= (p ptr) (l.alloc (i 16) (i 8)))\n                      (= (r i64) (l.xadd i64 p (i 3) (i 1)) (ord acqrel))\n                      (ret r))))";
  const acc_24 = xaireStCheck("23.airl_atomic_misaligned", m22b, "xa_main", null, 1000n, null, sym("trap"), "bounds", acc_23);
  const m24 = "(air-module m24\n                 (func xa_main () -> (i64)\n                   (block entry ()\n                     (= (va (v f64 4)) (v.broadcast (type (v f64 4)) (f 2.0)))\n                     (= (vb (v f64 4)) (v.broadcast (type (v f64 4)) (f 3.0)))\n                     (= (vc (v f64 4)) (v.broadcast (type (v f64 4)) (f 1.5)))\n                     (= (vd (v f64 4)) (v.fma va vb vc))\n                     (= (sum f64) (v.reduce add vd))\n                     (= (res i64) (l.cvt.i64.f64 sum))\n                     (ret res))))";
  const acc_25 = xaireStCheck("24.airl_simd_vfma_reduce", m24, "xa_main", null, 1000n, null, sym("done"), "30", acc_24);
  const m25 = "(air-module m25\n                 (func xa_main ((xs val (kind pair)) (n val (fix (range 1 10) nonzero))) -> (val)\n                   (block entry ((xs val (kind pair)) (n val (fix (range 1 10) nonzero)))\n                     (= p (h.refine xs (tag 1)))\n                     (= hd (h.car p))\n                     (= s (h.add hd n))\n                     (ret s))))";
  const acc_26 = xaireStCheck("25.check_facts_pass", m25, "xa_main", [cons(32n, null), 10n], 1000n, true, sym("done"), "42", acc_25);
  const m25b = "(air-module m25b\n                  (func xa_main ((xs val)) -> (val)\n                    (block entry ((xs val))\n                      (= p (h.refine xs (kind pair)))\n                      (ret p))))";
  const acc_27 = xaireStCheck("26.check_facts_bad_kind", m25b, "xa_main", [99n], 1000n, true, sym("fact-fail"), "", acc_26);
  const m25c = "(air-module m25c\n                  (func xa_main ((n val nonzero)) -> (val)\n                    (block entry ((n val nonzero)) (ret n))))";
  const acc_28 = xaireStCheck("27.check_facts_bad_nonzero", m25c, "xa_main", [0n], 1000n, true, sym("fact-fail"), "", acc_27);
  const m25d = "(air-module m25d\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= x (h.const 15) (facts (range 0 10)))\n                      (ret x))))";
  const acc_29 = xaireStCheck("28.check_facts_bad_range", m25d, "xa_main", null, 1000n, true, sym("fact-fail"), "", acc_28);
  const m26 = "(air-module m26\n                 (func xa_main () -> (val)\n                   (block entry ()\n                     (= c1 (h.const 1)) (= c2 (h.const 2)) (= c3 (h.const 3))\n                     (= v (h.vec.new c1 c2 c3))\n                     (= n (h.vec.len v) (facts (len-of v)))\n                     (ret n))))";
  const acc_30 = xaireStCheck("29.check_facts_len_of", m26, "xa_main", null, 1000n, true, sym("done"), "3", acc_29);
  const m30 = "(air-module m30\n                 (func xa_main () -> (i64 val)\n                   (block entry ()\n                     (= k (h.const (sym beta)))\n                     (h.case k ((alpha (b_a)) (beta (b_b))) (default (b_def))))\n                   (block b_a () (= r0 (h.const 1)) (ret (i 0) r0))\n                   (block b_b ()\n                     (= f1 (h.f64.box (f 3.5)))\n                     (= (f2 f64) (h.f64.unbox f1))\n                     (= (f7 f64) (l.fmul f2 (f 2.0)))\n                     (= (i2 i64) (l.cvt.i64.f64 f7))\n                     (= st (h.struct.new raw-i64-struct i2 (i 35)))\n                     (= (v1 i64) (h.struct.get raw-i64-struct st (i 0)))\n                     (= (v2 i64) (h.struct.get raw-i64-struct st (i 1)))\n                     (= (sum i64) (l.add v1 v2))\n                     (= c1 (h.const 1)) (= c2 (h.const 2)) (= cnil (h.const nil))\n                     (= xs1 (h.cons c2 cnil))\n                     (= xs (h.cons c1 xs1))\n                     (= rev (h.rev.reuse xs))\n                     (= h2 (h.car rev))\n                     (= c40 (h.const 40))\n                     (= res (h.add c40 h2))\n                     (ret sum res))\n                   (block b_def () (= r9 (h.const 0)) (ret (i 0) r9))))";
  const acc_31 = xaireStCheck("30.hcase_struct_f64_rev", m30, "xa_main", null, 1000n, null, sym("done"), "(values 42 42)", acc_30);
  const m31 = "(air-module m31\n                 (func thrower ((x val)) -> (val)\n                   (block entry ((x val))\n                     (h.catch-ret x)))\n                 (func mid ((x val)) -> (val val val)\n                   (block entry ((x val))\n                     (h.catch.enter (blk caught))\n                     (= z (call thrower x))\n                     (h.catch.exit)\n                     (ret z z z))\n                   (block caught ((a val) (b val) (c val))\n                     (ret a b c)))\n                 (func xa_main () -> (val val val)\n                   (block entry ()\n                     (= v (h.const 42))\n                     (= (r1 r2 r3) (call mid v))\n                     (ret r1 r2 r3))))";
  const acc_32 = xaireStCheck("31.catch_ret_nonroot_mv_pad", m31, "xa_main", null, 1000n, null, sym("done"), "(values 42 nil nil)", acc_31);
  const m31b = "(air-module m31b\n                  (func thrower () -> (val)\n                    (block entry ()\n                      (= a (h.const 1)) (= b (h.const 2)) (= c (h.const 3))\n                      (h.catch-ret a b c)))\n                  (func xa_main () -> (val val)\n                    (block entry ()\n                      (= ex (h.const 99))\n                      (h.catch.enter (blk caught ex))\n                      (= _r (call thrower))\n                      (h.catch.exit)\n                      (ret ex ex))\n                    (block caught ((k val) (v0 val))\n                      (ret k v0))))";
  const acc_33 = xaireStCheck("31b.catch_ret_extra_trunc", m31b, "xa_main", null, 1000n, null, sym("done"), "(values 99 1)", acc_32);
  const m32 = "(air-module m32\n                 (func xa_main () -> (i64 i64 i64 i64)\n                   (block entry ()\n                     (= (a f64) (l.fadd (f 1.25) (f 0.0)))\n                     (= (b f64) (l.fadd (f #x3ff0000000000002) (f 0.0)))\n                     (= (f_neg f64) (l.fma a b (f #xb370000000000000)))\n                     (= (b_neg i64) (l.bitcast i64 f_neg))\n                     (= (sub32 i32) (l.bitcast i32 (f #x3800000000000000)))\n                     (= (sub64 i64) (l.zext i64 sub32))\n                     (= (c32 f64) (l.fsub (f #x3e70000000000000) (f #x3ca0000000000000)))\n                     (= (r32 f32) (l.fma (f #x3ff0000020000000) (f 1.0) c32))\n                     (= (rb32 i32) (l.bitcast i32 r32))\n                     (= (rb64 i64) (l.zext i64 rb32))\n                     (= (vf (v f32 2)) (v.broadcast (type (v f32 2)) (f #x3ff0000020000000)))\n                     (= (vone (v f32 2)) (v.broadcast (type (v f32 2)) (f 1.0)))\n                     (= (vc32 (v f32 2)) (v.broadcast (type (v f32 2)) c32))\n                     (= (vsum_v (v f32 2)) (v.fma vf vone vc32))\n                     (= (vsum f32) (v.reduce add vsum_v))\n                     (= (vsb i32) (l.bitcast i32 vsum))\n                     (= (vs64 i64) (l.zext i64 vsb))\n                     (ret b_neg sub64 rb64 vs64))))";
  const acc_34 = xaireStCheck("32.fma_sticky_f32subnorm_directf32", m32, "xa_main", null, 1000n, null, sym("done"), "(values 4608308318706860034 4194304 1065353217 1073741826)", acc_33);
  const m33 = "(air-module m33\n                 (func xa_main () -> (i64 i64 i64)\n                   (block entry ()\n                     (= (va (v f64 2)) (v.broadcast (type (v f64 2)) (f 2.5)))\n                     (= (vb (v f64 2)) (v.broadcast (type (v f64 2)) (f 2.5)))\n                     (= (vc (v f64 2)) (v.cmpeq va vb))\n                     (= (m64 i64) (v.movemask vc))\n                     (= (fa (v f32 4)) (v.broadcast (type (v f32 4)) (f 1.5)))\n                     (= (fb (v f32 4)) (v.broadcast (type (v f32 4)) (f 1.5)))\n                     (= (fc (v f32 4)) (v.cmpeq fa fb))\n                     (= (m32 i64) (v.movemask (type (v f32 4)) fc))\n                     (= (rmin f64) (v.reduce (sym min) (type (v f64 2)) va))\n                     (= (ri i64) (l.cvt.i64.f64 rmin))\n                     (ret m64 m32 ri))))";
  const acc_35 = xaireStCheck("33.simd_float_cmpeq_movemask", m33, "xa_main", null, 1000n, null, sym("done"), "(values 3 15 2)", acc_34);
  const m33a = "(air-module m33a\n                  (func xa_main () -> (i64 i64 i64 i64)\n                    (block entry ()\n                      (= (p ptr) (l.alloc (i 24) (i 8)))\n                      (l.store i64 p (i 0) (i 34359738363))\n                      (l.store i64 p (i 8) (i 47244640265))\n                      (= (a (v i32 4)) (v.load (type (v i32 4)) p (i 0)))\n                      (= (b (v i32 4)) (v.broadcast (type (v i32 4)) (i 16)))\n                      (= (o (v i32 4)) (v.or a b))\n                      (= (o0 i32) (v.extract (type i32) o (i 0)))\n                      (= (o1 i32) (v.extract (type i32) o (i 1)))\n                      (= (w (v i64 2)) (v.widen (type (v i64 2)) o))\n                      (= (w0 i64) (v.extract (type i64) w (i 0)))\n                      (= (fv (v f32 4)) (v.broadcast (type (v f32 4)) (f 1.5)))\n                      (= (fw (v f64 2)) (v.widen (type (v f64 2)) fv))\n                      (= (fr f64) (v.reduce add fw))\n                      (= (fri i64) (l.cvt.i64.f64 fr))\n                      (v.zeroupper)\n                      (= (o0w i64) (l.sext i64 o0))\n                      (= (o1w i64) (l.sext i64 o1))\n                      (ret o0w o1w w0 fri))))";
  const acc_36 = xaireStCheck("33a.simd_or_widen_extract", m33a, "xa_main", null, 1000n, null, sym("done"), "(values -5 23 -5 3)", acc_35);
  const m33b = "(air-module m33b\n                  (func xa_main () -> (i64)\n                    (block entry ()\n                      (= (p ptr) (l.alloc (i 24) (i 8)))\n                      (l.store i64 p (i 0) (i 10))\n                      (l.store i64 p (i 8) (i 3))\n                      (= (v (v i64 2)) (v.load (type (v i64 2)) p (i 0)))\n                      (= (r i64) (v.reduce \"MIN\" v))\n                      (ret r))))";
  const acc_37 = xaireStCheck("33b.vreduce_upper_min", m33b, "xa_main", null, 1000n, null, sym("done"), "3", acc_36);
  const m33c = "(air-module m33c\n                  (func xa_main () -> (f64)\n                    (block entry ()\n                      (= (vf (v f64 2)) (v.broadcast (type (v f64 2)) (f 2.5)))\n                      (= (r f64) (v.reduce (sym and) vf))\n                      (ret r))))";
  const acc_38 = xaireStCheck("33c.vreduce_float_and_trap", m33c, "xa_main", null, 1000n, null, sym("trap"), "type", acc_37);
  const m33d = "(air-module m33d\n                  (func xa_main () -> (i64)\n                    (block entry ()\n                      (= (v (v i64 2)) (v.broadcast (type (v i64 2)) (i 5)))\n                      (= (r i64) (v.reduce (sym bogus) v))\n                      (ret r))))";
  const acc_39 = xaireStCheck("33d.vreduce_bogus_op_trap", m33d, "xa_main", null, 1000n, null, sym("trap"), "type", acc_38);
  const m33e = "(air-module m33e\n                  (func xa_main () -> (i64)\n                    (block entry ()\n                      (= (v (v i64 2)) (v.broadcast (type (v i64 2)) (i 5)))\n                      (= (m i64) (v.movemask v (i 999)))\n                      (ret m))))";
  const acc_40 = xaireStCheck("33e.vmovemask_extra_arg_trap", m33e, "xa_main", null, 1000n, null, sym("trap"), "arity", acc_39);
  const m33f = "(air-module m33f\n                  (func xa_main () -> (i64)\n                    (block entry ()\n                      (= (v (v i64 2)) (v.broadcast (type (v i64 2)) (i 5)))\n                      (= (m i64) (v.movemask (type (v i32 4)) v))\n                      (ret m))))";
  const acc_41 = xaireStCheck("33f.vmovemask_bad_mty_trap", m33f, "xa_main", null, 1000n, null, sym("trap"), "type", acc_40);
  const m33g = "(air-module m33g\n                  (func xa_main () -> (i64)\n                    (block entry ()\n                      (= (v (v i64 2)) (v.broadcast (type (v i64 2)) (i 5)))\n                      (= (r i64) (v.reduce (sym min) (type (v i32 4)) v))\n                      (ret r))))";
  const acc_42 = xaireStCheck("33g.vreduce_bad_mty_trap", m33g, "xa_main", null, 1000n, null, sym("trap"), "type", acc_41);
  const m34a = "(air-module m34a (func xa_main () -> (val) (block entry () (h.fuel -1) (= r (h.const 0)) (ret r))))";
  const acc_43 = xaireStCheck("34a.hfuel_neg_bounds", m34a, "xa_main", null, 100n, null, sym("trap"), "bounds", acc_42);
  const m34b = "(air-module m34b (func xa_main () -> (val) (block entry () (= (p ptr) (l.alloc.fill (i 8000) (i 8) (i 0))) (= r (h.const 1)) (ret r))))";
  const acc_44 = xaireStCheck("34b.alloc_fill_fuel", m34b, "xa_main", null, 50n, null, sym("trap"), "fuel", acc_43);
  const m34c = "(air-module m34c (func xa_main () -> (val) (block entry () (= (p ptr) (l.alloc (i 16) (i 8))) (l.memset p (i 0) (i 1000)) (= r (h.const 1)) (ret r))))";
  const acc_45 = xaireStCheck("34c.memset_fuel", m34c, "xa_main", null, 50n, null, sym("trap"), "fuel", acc_44);
  const m34d = "(air-module m34d (func xa_main () -> (val) (block entry () (= (p ptr) (l.alloc (i 16) (i 8))) (l.memcpy p p (i 1000)) (= r (h.const 1)) (ret r))))";
  const acc_46 = xaireStCheck("34d.memcpy_fuel", m34d, "xa_main", null, 50n, null, sym("trap"), "fuel", acc_45);
  const m35a = "(air-module m35a\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= c1 (h.const 1)) (= c2 (h.const 2)) (= cnil (h.const nil))\n                      (h.arena.enter)\n                      (= x (h.cons c1 cnil))\n                      (= c0 (h.const 0))\n                      (= _k (h.arena.exit c0))\n                      (= w1 (h.cons x c2))\n                      (= w2 (h.cons x c2))\n                      (= (eq? b1) (h.equal w1 w2))\n                      (ret eq?))))";
  const acc_47 = xaireStCheck("35a.nested_dead_hequal", m35a, "xa_main", null, 1000n, null, sym("trap"), "arena-use-after-free", acc_46);
  const m35b = "(air-module m35b\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= c1 (h.const 1)) (= c2 (h.const 2)) (= cnil (h.const nil))\n                      (h.arena.enter)\n                      (= tl (h.cons c2 cnil))\n                      (= c0 (h.const 0))\n                      (= _k (h.arena.exit c0))\n                      (= lst (h.cons c1 tl))\n                      (= r (h.rev.reuse lst))\n                      (ret r))))";
  const acc_48 = xaireStCheck("35b.nested_dead_rev_reuse", m35b, "xa_main", null, 1000n, null, sym("trap"), "arena-use-after-free", acc_47);
  const m35c = "(air-module m35c\n                  (func f ((a val) (b val)) -> (val) (block entry ((a val) (b val)) (= s (h.add a b)) (ret s)))\n                  (func xa_main () -> (b1 b1)\n                    (block entry ()\n                      (= c1k (h.const 1))\n                      (= c1 (h.clo.new f c1k))\n                      (= c2 (h.clo.new f c1k))\n                      (= (same b1) (h.equal c1 c1))\n                      (= (diff b1) (h.equal c1 c2))\n                      (ret same diff))))";
  const acc_49 = xaireStCheck("35c.closure_hequal_eq", m35c, "xa_main", null, 1000n, null, sym("done"), "(values t nil)", acc_48);
  const m36a = "(air-module m36a (func xa_main () -> (i64) (block entry () (= (x i64) (l.add (i 1) (i 2))) (= r (h.refine x (tag 1))) (ret r))))";
  const acc_50 = xaireStCheck("36a.facts_raw_not_tag1", m36a, "xa_main", null, 1000n, true, sym("fact-fail"), "", acc_49);
  const m36b = "(air-module m36b (func xa_main () -> (val) (block entry () (= s (h.struct.new raw-i64-struct (i 1))) (= r (h.refine s (kind raw-f64-struct))) (ret r))))";
  const acc_51 = xaireStCheck("36b.facts_struct_kind", m36b, "xa_main", null, 1000n, true, sym("fact-fail"), "", acc_50);
  const m36c = "(air-module m36c (func xa_main () -> (val) (block entry () (= (p ptr) (l.alloc (i 24) (i 0))) (= (v val) (l.tag p (i 1))) (= r (h.refine v (kind pair))) (ret r))))";
  const acc_52 = xaireStCheck("36c.facts_uninit_href", m36c, "xa_main", null, 1000n, true, sym("fact-fail"), "", acc_51);
  const m36d = "(air-module m36d\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= c1 (h.const 1)) (= c2 (h.const 2))\n                      (= v0 (h.vec.new c1 c2))\n                      (= n0 (h.const 2))\n                      (jump lp n0 v0))\n                    (block lp ((n val (len-of v)) (v val))\n                      (= k2 (h.const 2))\n                      (= (c b1) (h.fx.eq n k2))\n                      (br c step done))\n                    (block step ()\n                      (= c9 (h.const 9))\n                      (= v1 (h.vec.new c9))\n                      (= n1 (h.const 1))\n                      (jump lp n1 v1))\n                    (block done () (ret n))))";
  const acc_53 = xaireStCheck("36d.facts_backedge_len_of", m36d, "xa_main", null, 1000n, true, sym("done"), "1", acc_52);
  const m36e = "(air-module m36e (func xa_main () -> (val) (block entry () (= c1 (h.const 1)) (= (b b1) (h.eq c1 c1)) (= r (h.refine b (range 0 10))) (ret r))))";
  const acc_54 = xaireStCheck("36e.facts_reject_b1_range", m36e, "xa_main", null, 1000n, true, sym("fact-fail"), "", acc_53);
  const m36f = "(air-module m36f\n                  (func xa_main () -> (i64 b1)\n                    (block entry ()\n                      (= ((s i64) (ov b1)) (l.add.ovf (i 5) (i 6)) (facts (range 0 100)))\n                      (ret s ov))))";
  const acc_55 = xaireStCheck("36f.facts_dst0_only_ovf", m36f, "xa_main", null, 1000n, true, sym("done"), "(values 11 nil)", acc_54);
  const acc_56 = xaireStCheck("37a.parse_dangling_quote", "(air-module m '", "xa_main", null, 100n, null, sym("trap"), "parse", acc_55);
  const acc_57 = xaireStCheck("37b.parse_bad_float", "(air-module m (func xa_main () -> (f64) (block entry () (ret (f \"not_a_float\")))))", "xa_main", null, 100n, null, sym("trap"), "parse", acc_56);
  const m37c = "(air-module m37c (func xa_main () -> (i32) (block entry () (= (r i32) (l.sdiv (i 7) (i 4294967296))) (ret r))))";
  const acc_58 = xaireStCheck("37c.sdiv_i32_wrap_div0", m37c, "xa_main", null, 1000n, null, sym("trap"), "div0", acc_57);
  const m38 = "(air-module m38\n                 (func xa_main () -> (i32 b1 val i64 val)\n                   (block entry ()\n                     (= (p ptr) (l.alloc (i 16) (i 8)))\n                     (l.store i32 p (i 8) (i 5))\n                     (= ((old i32) (ok b1)) (l.cas i32 p (i 8) (i 4294967301) (i 99)))\n                     (= (p1 ptr) (l.alloc (i 16) (i 8)))\n                     (= s_ok (h.const (str \"ok\")))\n                     (l.store val p1 (i 8) s_ok)\n                     (= (p2 ptr) (l.alloc (i 16) (i 8)))\n                     (l.memcpy p2 p1 (i 16))\n                     (= copied (l.load val p2 (i 8)))\n                     (= ct (h.const t))\n                     (= (tw i64) (l.bitcast i64 ct))\n                     (= tv (l.bitcast val (i 19)))\n                     (ret old ok copied tw tv))))";
  const acc_59 = xaireStCheck("38.cas_memcpy_wval_t_tag3", m38, "xa_main", null, 1000n, null, sym("done"), "(values 5 t \"ok\" 19 t)", acc_58);
  const m39a = "(air-module m39a\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (h.arena.enter)\n                      (= (p ptr) (l.alloc (i 24) (i 8)))\n                      (= c123 (h.const 123))\n                      (l.store val p (i 8) c123)\n                      (= (v val) (l.tag p (i 1)))\n                      (= v2 (h.arena.exit v))\n                      (= out (l.load val v2 (i 7)))\n                      (ret out))))";
  const acc_60 = xaireStCheck("39a.arena_evac_href", m39a, "xa_main", null, 1000n, null, sym("done"), "123", acc_59);
  const m39b = "(air-module m39b\n                  (func xa_main () -> (i64)\n                    (block entry ()\n                      (h.arena.enter)\n                      (= (p ptr) (l.alloc (i 24) (i 8)))\n                      (l.store i64 p (i 8) (i 123))\n                      (= c0 (h.const 0))\n                      (= _k (h.arena.exit c0))\n                      (= (boom i64) (l.load i64 p (i 8)))\n                      (ret boom))))";
  const acc_61 = xaireStCheck("39b.arena_interior_uaf", m39b, "xa_main", null, 1000n, null, sym("trap"), "arena-use-after-free", acc_60);
  const m39c = "(air-module m39c\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (h.arena.enter)\n                      (= a (h.const 1152921504606846976))\n                      (= big (h.mul a a))\n                      (= c0 (h.const 0))\n                      (= _k (h.arena.exit c0))\n                      (= c1 (h.const 1))\n                      (= boom (h.add big c1))\n                      (ret boom))))";
  const acc_62 = xaireStCheck("39c.arena_bigint_uaf", m39c, "xa_main", null, 1000n, null, sym("trap"), "arena-use-after-free", acc_61);
  const m40 = "(air-module m40\n                 (data dstr string \"frozen\")\n                 (func xa_main ((m val)) -> (val b1 b1 b1 val b1 b1 val)\n                   (block entry ((m val))\n                     (= knil (h.const nil))\n                     (h.case knil ((nil bnil)) (default bdef)))\n                   (block bdef ()\n                     (= z0 (h.const 0))\n                     (= b0 (l.eq (i 0) (i 1)))\n                     (ret z0 b0 b0 b0 z0 b0 b0 z0))\n                   (block bnil ()\n                     (= big1 (h.const 1152921504606846976))\n                     (= big2 (h.const 1152921504606846976))\n                     (= (neq b1) (h.num.eq big1 big2))\n                     (= c3 (h.const 3)) (= c5 (h.const 5))\n                     (= (flt b1) (h.fx.lt c3 c5))\n                     (= c7 (h.const 7))\n                     (= (isf b1) (h.is fix c7))\n                     (= c55 (h.const 55))\n                     (= m1 (call.rt rt_b_put m (sym k) c55))\n                     (= mv (h.map.get m1 (sym k)))\n                     (= (p ptr) (l.alloc (i 16) (i 8)))\n                     (= (pi i64) (l.bitcast i64 p))\n                     (= (p_ok b1) (l.gt pi (i 0)))\n                     (= s1 (h.const (data dstr)))\n                     (= s2 (h.const (data dstr)))\n                     (= (deq b1) (h.eq s1 s2))\n                     (= stv (h.struct.new raw-i64-struct (i 7)))\n                     (ret mv neq flt isf m1 p_ok deq stv))))";
  const acc_63 = xaireStCheck("40.hcase_nil_newops_rtbput_fmt", m40, "xa_main", [new Map()], 1000n, null, sym("done"), "(values 55 t t t #{k:55} t t #<struct raw-i64-struct 7>)", acc_62);
  const m40b = "(air-module m40b\n                  (func helper () -> (val) (block entry () (= r1 (h.const 1)) (ret r1)))\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (h.catch.enter (blk h))\n                      (tailcall helper))\n                    (block h () (= r2 (h.const 2)) (ret r2))))";
  const acc_64 = xaireStCheck("40b.tailcall_inside_catch_trap", m40b, "xa_main", null, 1000n, null, sym("trap"), "user", acc_63);
  const m41 = "(air-module m41\n                 (func vec ((x val)) -> (val) (block entry ((x val)) (= r (h.add x x)) (ret r)))\n                 (func xa_main () -> (val val b1 b1 b1 b1 val val i64 i64 val val b1 val)\n                   (block entry ()\n                     (= cnil (h.const nil))\n                     (= nc (h.car cnil))\n                     (= nd (h.cdr cnil))\n                     (= sa (h.const (sym a)))\n                     (= sb (h.const (sym b)))\n                     (= (wa i64) (l.val.bits sa))\n                     (= (wb i64) (l.val.bits sb))\n                     (= (sym-diff b1) (l.ne wa wb))\n                     (= (sym-same b1) (l.eq wa wa))\n                     (= (lnil b1) (h.is list cnil))\n                     (= c1 (h.const 1))\n                     (= p (h.cons c1 cnil))\n                     (= (lpair b1) (h.is list p))\n                     (= hd (l.load val p (i 7)))\n                     (= tl (l.load val p (i 15)))\n                     (= v (call.rt rt_b_vec c1 c1))\n                     (= (vh i64) (l.load i64 v (i -5)))\n                     (= (vh_k i64) (l.and vh (i 248)))\n                     (= fv (h.f64.box (f 1.5)))\n                     (= (fh i64) (l.load i64 fv (i -5)))\n                     (= (fh_k i64) (l.and fh (i 248)))\n                     (= fnp (call.rt rt_b_numberp fv))\n                     (= inp (call.rt rt_b_numberp c1))\n                     (= (fnum b1) (h.is number fv))\n                     (= bclo (h.clo.new __xa_b_vec))\n                     (= bv (call.clo bclo c1 c1))\n                     (ret nc nd sym-diff sym-same lnil lpair hd tl vh_k fh_k fnp inp fnum bv))))";
  const acc_65 = xaireStCheck("41.m2_neon_eval_fixes", m41, "xa_main", null, 1000n, null, sym("done"), "(values nil nil t t t t 1 nil 104 216 nil t t #(1 1))", acc_64);
  const m41b = "(air-module m41b\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= c42 (h.const 42))\n                      (= r (h.car c42))\n                      (ret r))))";
  const acc_66 = xaireStCheck("41b.hcar_int_trap", m41b, "xa_main", null, 1000n, null, sym("trap"), "type", acc_65);
  const m42 = "(air-module m42\n                 (func add_caps ((x val)) -> (val)\n                   (block entry ((x val))\n                     (= sc (l.clo.self))\n                     (= c0 (l.load val sc (i 36)))\n                     (= c1 (l.load val sc (i 44)))\n                     (= s0 (h.add c0 c1))\n                     (= s1 (h.add s0 x))\n                     (ret s1)))\n                 (func xa_main () -> (val)\n                   (block entry ()\n                     (= a (h.const 10))\n                     (= b (h.const 20))\n                     (= x (h.const 12))\n                     (= clo (h.clo.new add_caps a b))\n                     (= r (call.clo clo x))\n                     (ret r))))";
  const acc_67 = xaireStCheck("42.l_clo_self", m42, "xa_main", null, 1000n, null, sym("done"), "42", acc_66);
  const m43 = "(air-module m43\n                 (attrs privileged)\n                 (data d_bytes bytes \"abc\")\n                 (data d_raw raw (1 2 3))\n                 (func xa_main () -> (val val val i64 b1 b1 b1 b1 b1 i64)\n                   (block entry ()\n                     (= (hp0 i64) (l.hp.get))\n                     (= (hl0 i64) (l.hl.get))\n                     (= (fp0 i64) (l.fp.get))\n                     (= (fp_ok b1) (l.ne fp0 (i 0)))\n                     (= (sa1 i64) (l.sym.addr (sym rt_symtab)))\n                     (= (sa2 i64) (l.sym.addr (sym rt_symtab)))\n                     (= (sa3 i64) (l.sym.addr (sym rt_other)))\n                     (= (sa_eq b1) (l.eq sa1 sa2))\n                     (= (sa_ne b1) (l.ne sa1 sa3))\n                     (= (p0 ptr) (l.i64.to.ptr hp0))\n                     (= (p1 ptr) (l.ptr.add p0 (i 8)))\n                     (= (p2 ptr) (l.ptr.add p0 (i 16)))\n                     (= (i1 i64) (l.ptr.to.i64 p1))\n                     (= (delta i64) (l.sub i1 hp0))\n                     (l.store i64 p0 (i 0) (i 6152))\n                     (= c10 (h.const 10))\n                     (= c20 (h.const 20))\n                     (l.store val p1 (i 0) c10)\n                     (l.store val p2 (i 0) c20)\n                     (= (nhp i64) (l.add hp0 (i 24)))\n                     (l.hp.set nhp)\n                     (= (hp1 i64) (l.hp.get))\n                     (= (hp_ok b1) (l.eq hp1 nhp))\n                     (= (nhl i64) (l.add hl0 (i 4096)))\n                     (l.hl.set nhl)\n                     (= (hl1 i64) (l.hl.get))\n                     (= (hl_ok b1) (l.eq hl1 nhl))\n                     (= (tagw i64) (l.add hp0 (i 1)))\n                     (= (pv val) (l.val.from.i64 tagw))\n                     (= (v7 val) (l.val.from.i64 (i 56)))\n                     (= (vnil val) (l.val.from.i64 (i 7)))\n                     (l.tc.store i64 (sym gc-minor-cnt) (i 42))\n                     (= (mc i64) (l.tc.load i64 (sym gc-minor-cnt)))\n                     (ret pv v7 vnil delta fp_ok hp_ok sa_eq sa_ne hl_ok mc))))";
  const acc_68 = xaireStCheck("43.m4a_priv_ops_and_tc", m43, "xa_main", null, 1000n, null, sym("done"), "(values (10 . 20) 7 nil 8 t t t t t 42)", acc_67);
  const m44 = "(air-module m44\n                 (func xa_main () -> (val)\n                   (block entry ()\n                     (= (v val) (l.tc.load extra-args (i -1)))\n                     (ret v))))";
  const acc_69 = xaireStCheck("44.tc_oob_trap", m44, "xa_main", null, 1000n, null, sym("trap"), "bounds", acc_68);
  const m45 = "(air-module m45\n                 (data db bytes (65 66 67))\n                 (func xa_main () -> (val)\n                   (block entry ()\n                     (= b (h.const (data db)))\n                     (ret b))))";
  const acc_70 = xaireStCheck("45.data_bytes_list", m45, "xa_main", null, 1000n, null, sym("done"), "\"ABC\"", acc_69);
  const m46 = "(air-module m46\n                 (data dr raw (10 20 30 40))\n                 (func xa_main () -> (i64)\n                   (block entry ()\n                     (= (b0 i8) (l.load i8 (data dr) (i 0)))\n                     (= (b2 i8) (l.load i8 (data dr) (i 2)))\n                     (= (w0 i64) (l.zext i64 b0))\n                     (= (w2 i64) (l.zext i64 b2))\n                     (= (s i64) (l.add w0 w2))\n                     (ret s))))";
  const acc_71 = xaireStCheck("46.data_raw_bytes", m46, "xa_main", null, 1000n, null, sym("done"), "40", acc_70);
  const m47 = "(air-module m47\n                 (attrs privileged)\n                 (func xa_main () -> (i64 i64 i64 i64 b1)\n                   (attrs (effects read write sync) (caps))\n                   (block entry ()\n                     (= (buf ptr) (l.alloca (i 24)))\n                     (= (z0 i64) (l.load i64 buf (i 0)))\n                     (= (z1 i64) (l.load i64 buf (i 16)))\n                     (l.store i64 buf (i 0) (i 12345))\n                     (l.store i64 buf (i 8) (i 67890))\n                     (= (v0 i64) (l.load i64 buf (i 0)))\n                     (= (v1 i64) (l.load i64 buf (i 8)))\n                     (= (addr i64) (l.ptr.to.i64 buf))\n                     (= (rem i64) (l.urem addr (i 16)))\n                     (= (aligned b1) (l.eq rem (i 0)))\n                     (l.icache.flush addr (i 32))\n                     (ret z0 z1 v0 v1 aligned))))";
  const acc_72 = xaireStCheck("47.m4b_alloca_icache", m47, "xa_main", null, 1000n, null, sym("done"), "(values 0 0 12345 67890 t)", acc_71);
  const m48 = "(air-module m48\n                 (data s1 string \"abcdefghij\")\n                 (func xa_main () -> (i64 i64 b1)\n                   (block entry ()\n                     (= x (h.const (data s1)))\n                     (= (w0 i64) (l.load i64 x (i 14)))\n                     (= (w1 i64) (l.load i64 x (i 22)))\n                     (= (m1 i64) (l.and w1 (i 65535)))\n                     (= (e b1) (l.eq m1 (i 27241)))\n                     (ret w0 w1 e))))";
  const acc_73 = xaireStCheck("48.str_word_load", m48, "xa_main", null, 1000n, null, sym("done"), "(values 7523094288207667809 27241 t)", acc_72);
  const m48a = "(air-module m48a\n                  (func xa_main () -> (val val val)\n                    (block entry ()\n                      (= s1 (h.const (str \"hi\\n\")))\n                      (= s2 (h.const (str \"\")))\n                      (= s3 (h.const (str \"!\")))\n                      (= r1 (call.rt (sym rt_b_write_stdout) s1))\n                      (= r2 (call.rt (sym rt_b_write_stdout) s2))\n                      (= wclo (h.clo.new __xa_b_write-stdout))\n                      (= r3 (call.clo wclo s3))\n                      (ret r1 r2 r3))))";
  const acc_74 = xaireStCheckIo("48a.rt_write_stdout_ok", m48a, "xa_main", null, 1000n, null, sym("done"), "(values t t t)", "hi\n!", acc_73);
  const m48b = "(air-module m48b\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= s (h.const (str \"tail\")))\n                      (tailcall.rt (sym rt_b_write_stdout) s))))";
  const acc_75 = xaireStCheckIo("48b.rt_write_stdout_tail", m48b, "xa_main", null, 1000n, null, sym("done"), "t", "tail", acc_74);
  const m48c = "(air-module m48c\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= x (h.const 123))\n                      (= r (call.rt (sym rt_b_write_stdout) x))\n                      (ret r))))";
  const acc_76 = xaireStCheck("48c.rt_write_stdout_type_trap", m48c, "xa_main", null, 1000n, null, sym("trap"), "type", acc_75);
  const m49a = "(air-module m49a\n                  (func xa_main () -> (val val val val val val val val val val val)\n                    (block entry ()\n                      (= s (h.const (str \"AbC\")))\n                      (= i0 (h.const 0)) (= ineg1 (h.const -1)) (= i1 (h.const 1)) (= i2 (h.const 2))\n                      (= c0 (call.rt (sym rt_b_string_ref) s i0))\n                      (= cm1 (call.rt (sym rt_b_string_ref) s ineg1))\n                      (= cc (call.rt (sym rt_b_char_code) c0))\n                      (= sub1 (call.rt (sym rt_b_substring) s i1 ineg1))\n                      (= low (call.rt (sym rt_b_string_downcase) s))\n                      (= numstr (h.const (str \"-42\")))\n                      (= nval (call.rt (sym rt_b_string_to_number) numstr))\n                      (= sym1 (call.rt (sym rt_b_string_to_symbol) low))\n                      (= sym2 (call.rt (sym rt_b_sym) (str \"Hi\")))\n                      (= iv (call.rt (sym rt_b_int) numstr))\n                      (= fv (call.rt (sym rt_b_f64) (str \"1.5\")))\n                      (= cn (h.const nil)) (= p2 (h.cons i2 cn)) (= p1 (h.cons i1 p2))\n                      (= rev (call.rt (sym rt_b_reverse) p1))\n                      (= nth0 (call.rt (sym rt_b_nth) i0 rev))\n                      (ret c0 cm1 cc sub1 low nval sym1 sym2 iv fv nth0))))";
  const acc_77 = xaireStCheck("49a.rt_string_ref_and_helpers", m49a, "xa_main", null, 1000n, null, sym("done"), "(values \"A\" \"C\" 65 \"b\" \"abc\" -42 abc hi -42 1.5 2)", acc_76);
  const m49b = "(air-module m49b\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= s (h.const (str \"abc\")))\n                      (= i3 (h.const 3))\n                      (= r (call.rt (sym rt_b_string_ref) s i3))\n                      (ret r))))";
  const acc_78 = xaireStCheck("49b.rt_string_ref_oob_hi", m49b, "xa_main", null, 1000n, null, sym("trap"), "bounds", acc_77);
  const m49c = "(air-module m49c\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= s (h.const (str \"abc\")))\n                      (= im4 (h.const -4))\n                      (= r (call.rt (sym rt_b_string_ref) s im4))\n                      (ret r))))";
  const acc_79 = xaireStCheck("49c.rt_string_ref_oob_lo", m49c, "xa_main", null, 1000n, null, sym("trap"), "bounds", acc_78);
  const m49d = "(air-module m49d\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= x (h.const 99))\n                      (= i0 (h.const 0))\n                      (= r (call.rt (sym rt_b_string_ref) x i0))\n                      (ret r))))";
  const acc_80 = xaireStCheck("49d.rt_string_ref_non_str", m49d, "xa_main", null, 1000n, null, sym("trap"), "type", acc_79);
  const m49e = "(air-module m49e\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= s (h.const (str \"abc\")))\n                      (= big (h.const 18446744073709551616))\n                      (= r (call.rt (sym rt_b_string_ref) s big))\n                      (ret r))))";
  const acc_81 = xaireStCheck("49e.rt_string_ref_bigint_idx", m49e, "xa_main", null, 1000n, null, sym("trap"), "type", acc_80);
  const m50a = "(air-module m50a\n                  (func xa_main () -> (val val val val val val val)\n                    (block entry ()\n                      (= m0 (call.rt (sym rt_b_make_map)))\n                      (= ka (h.const (str \"a\"))) (= v1 (h.const 1))\n                      (= kb (h.const (str \"b\"))) (= vnil (h.const nil))\n                      (= kc (h.const (sym c))) (= v0 (h.const 0))\n                      (= kz (h.const (str \"z\")))\n                      (= m1 (h.map.put m0 ka v1))\n                      (= m2 (h.map.put m1 kb vnil))\n                      (= m3 (h.map.put m2 kc v0))\n                      (= h1 (call.rt (sym rt_b_map_has) m3 ka))\n                      (= h2 (call.rt (sym rt_b_map_has) m3 kb))\n                      (= h3 (call.rt (sym rt_b_map_has) m3 kz))\n                      (= h4 (call.rt (sym rt_b_map_has_raw) m3 kb))\n                      (= h5 (call.rt (sym rt_b_map_has_sym_raw) m3 kc))\n                      (= hclo (h.clo.new __xa_b_map-has))\n                      (= h6 (call.clo hclo m3 kb))\n                      (= h7 (call.clo hclo m3 kz))\n                      (ret h1 h2 h3 h4 h5 h6 h7))))";
  const acc_82 = xaireStCheck("50a.rt_map_has_present_nil_absent", m50a, "xa_main", null, 1000n, null, sym("done"), "(values t t nil t t t nil)", acc_81);
  const m50b = "(air-module m50b\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= x (h.const 42))\n                      (= k (h.const (str \"a\")))\n                      (= r (call.rt (sym rt_b_map_has) x k))\n                      (ret r))))";
  const acc_83 = xaireStCheck("50b.rt_map_has_type_trap", m50b, "xa_main", null, 1000n, null, sym("trap"), "type", acc_82);
  const m51a = "(air-module m51a\n                  (func th_ok () -> (val) (block entry () (= a (h.const 1)) (= b (h.const 2)) (= s (h.add a b)) (ret s)))\n                  (func th_div0 () -> (val) (block entry () (= a (h.const 1)) (= z (h.const 0)) (= q (h.div a z)) (ret q)))\n                  (func th_err () -> (val) (block entry () (= m (h.const (str \"boom\"))) (trap (sym user) m)))\n                  (func th_oob () -> (val) (block entry () (= s (h.const (str \"a\"))) (= i5 (h.const 5)) (= r (call.rt (sym rt_b_string_ref) s i5)) (ret r)))\n                  (func th_arity ((x val)) -> (val) (block entry ((x val)) (ret x)))\n                  (func th_tail () -> (val) (block entry () (= c77 (h.const 77)) (ret c77)))\n                  (func xa_main () -> (val val val val val val)\n                    (block entry ()\n                      (= c1 (h.clo.new th_ok))\n                      (= r1 (call.rt (sym rt_b_xa_try) c1))\n                      (= c2 (h.clo.new th_div0))\n                      (= r2 (call.rt (sym rt_b_xa_try) c2))\n                      (= i0 (h.const 0)) (= t2 (h.vec.ref r2 i0))\n                      (= c3 (h.clo.new th_err))\n                      (= r3 (call.rt (sym rt_b_xa_try) c3))\n                      (= c4 (h.clo.new th_oob))\n                      (= r4 (call.rt (sym rt_b_xa_try) c4))\n                      (= t4 (h.vec.ref r4 i0))\n                      (= c5 (h.clo.new th_arity))\n                      (= r5 (call.rt (sym rt_b_xa_try) c5))\n                      (= t5 (h.vec.ref r5 i0))\n                      (= c6 (h.clo.new th_tail))\n                      (= tclo (h.clo.new __xa_b_xa-try))\n                      (= r6 (call.clo tclo c6))\n                      (ret r1 t2 r3 t4 t5 r6))))";
  const acc_84 = xaireStCheck("51a.rt_xa_try_ok_and_traps", m51a, "xa_main", null, 2000n, null, sym("done"), "(values #(ok 3) err #(err \"boom\") err err #(ok 77))", acc_83);
  const m51b = "(air-module m51b\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= x (h.const 42))\n                      (= r (call.rt (sym rt_b_xa_try) x))\n                      (ret r))))";
  const acc_85 = xaireStCheck("51b.rt_xa_try_nonfn_trap", m51b, "xa_main", null, 1000n, null, sym("trap"), "type", acc_84);
  const m51c = "(air-module m51c\n                  (func th_inner_err () -> (val) (block entry () (= m (h.const (str \"inner\"))) (trap (sym user) m)))\n                  (func th_nested1 () -> (val) (block entry () (= ci (h.clo.new th_inner_err)) (tailcall.rt (sym rt_b_xa_try) ci)))\n                  (func th_ok1 () -> (val) (block entry () (= c1 (h.const 1)) (ret c1)))\n                  (func th_after () -> (val)\n                    (block entry ()\n                      (= c1 (h.clo.new th_ok1))\n                      (= _r (call.rt (sym rt_b_xa_try) c1))\n                      (= m (h.const (str \"after-inner\")))\n                      (trap (sym user) m)))\n                  (func th_nonfn () -> (val) (block entry () (= x (h.const 42)) (= r (call.rt (sym rt_b_xa_try) x)) (ret r)))\n                  (func th_ret_escape () -> (val) (block entry () (= c99 (h.const 99)) (h.catch-ret c99)))\n                  (func th_inner_catch () -> (val)\n                    (block entry ()\n                      (h.catch.enter (blk h))\n                      (= c99 (h.const 99))\n                      (h.catch-ret c99))\n                    (block h ((v val)) (ret v)))\n                  (func th_arena_err () -> (val)\n                    (block entry ()\n                      (h.arena.enter)\n                      (= s (h.const (str \"side\")))\n                      (= _w (call.rt (sym rt_b_write_stdout) s))\n                      (= m (h.const (str \"arena-boom\")))\n                      (trap (sym user) m)))\n                  (func th_bad_rg_helper () -> (val) (block entry () (= s (h.const (str \"not-fix\"))) (ret s)))\n                  (func th_bad_rg () -> (val) (block entry () (tailcall th_bad_rg_helper (attr ret-guard fix))))\n                  (func xa_main () -> (val val val val val val val)\n                    (block entry ()\n                      (= i0 (h.const 0))\n                      (= cn1 (h.clo.new th_nested1))\n                      (= r1 (call.rt (sym rt_b_xa_try) cn1))\n                      (= ca (h.clo.new th_after))\n                      (= r2 (call.rt (sym rt_b_xa_try) ca))\n                      (= cnf (h.clo.new th_nonfn))\n                      (= r3 (call.rt (sym rt_b_xa_try) cnf))\n                      (= t3 (h.vec.ref r3 i0))\n                      (h.catch.enter (blk ch))\n                      (= cre (h.clo.new th_ret_escape))\n                      (= r4 (call.rt (sym rt_b_xa_try) cre))\n                      (h.catch.exit)\n                      (jump cj r4))\n                    (block ch ((cv val)) (jump cj cv))\n                    (block cj ((cr val))\n                      (= i0b (h.const 0))\n                      (= t4 (h.vec.ref cr i0b))\n                      (= cic (h.clo.new th_inner_catch))\n                      (= r5 (call.rt (sym rt_b_xa_try) cic))\n                      (h.arena.enter)\n                      (= c10 (h.const 10)) (= c20 (h.const 20))\n                      (= outer_p (h.cons c10 c20))\n                      (= cae (h.clo.new th_arena_err))\n                      (= r6 (call.rt (sym rt_b_xa_try) cae))\n                      (= oh (h.car outer_p))\n                      (= _ev (h.arena.exit oh))\n                      (= crg (h.clo.new th_bad_rg))\n                      (= r7 (call.rt (sym rt_b_xa_try) crg))\n                      (= t7 (h.vec.ref r7 i0b))\n                      (ret r1 r2 t3 t4 r5 r6 t7))))";
  const acc_86 = xaireStCheckIo("51c.rt_xa_try_nested_barrier_arena_rg", m51c, "xa_main", null, 5000n, null, sym("done"), "(values #(ok #(err \"inner\")) #(err \"after-inner\") err err #(ok 99) #(err \"arena-boom\") err)", "side", acc_85);
  const m51d = "(air-module m51d\n                  (func spin () -> (val) (block entry () (jump lp)) (block lp () (h.fuel) (jump lp)))\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= cs (h.clo.new spin))\n                      (= r (call.rt (sym rt_b_xa_try) cs))\n                      (ret r))))";
  const acc_87 = xaireStCheck("51d.rt_xa_try_fuel_propagates", m51d, "xa_main", null, 200n, null, sym("trap"), "fuel", acc_86);
  const m52 = "(air-module m52\n                 (func xa_main () -> (i64 i64 i64 i64 i64)\n                   (block entry ()\n                     (= s (h.const (sym FooBar)))\n                     (= nm (l.load val s (i 5)))\n                     (= (ln i64) (l.load i64 nm (i 6)))\n                     (= (b0 i8) (l.load i8 nm (i 14)))\n                     (= (b0z i64) (l.zext i64 b0))\n                     (= (i5 i64) (l.sub ln (i 1)))\n                     (= (bl i8) (l.loadx i8 nm i5 (i 1) (i 14)))\n                     (= (blz i64) (l.zext i64 bl))\n                     (= tv (h.const t))\n                     (= tnm (l.load val tv (i 5)))\n                     (= (tln i64) (l.load i64 tnm (i 6)))\n                     (= (tb i8) (l.load i8 tnm (i 14)))\n                     (= (tbz i64) (l.zext i64 tb))\n                     (ret ln b0z blz tln tbz))))";
  const acc_88 = xaireStCheck("52.sym_name_load", m52, "xa_main", null, 1000n, null, sym("done"), "(values 6 102 114 1 116)", acc_87);
  const m52b = "(air-module m52b\n                  (func xa_main () -> (i64 i64 i64 i64)\n                    (block entry ()\n                      (= e (h.const (sym ||)))\n                      (= enm (l.load val e (i 5)))\n                      (= (eln i64) (l.load i64 enm (i 6)))\n                      (= (eb0 i8) (l.load i8 enm (i 14)))\n                      (= (eb0z i64) (l.zext i64 eb0))\n                      (= s (h.const (sym ab)))\n                      (= snm (l.load val s (i 5)))\n                      (= (snul i8) (l.load i8 snm (i 16)))\n                      (= (snulz i64) (l.zext i64 snul))\n                      (= (i2 i64) (l.add eln (i 2)))\n                      (= (sxnul i8) (l.loadx i8 snm i2 (i 1) (i 14)))\n                      (= (sxnulz i64) (l.zext i64 sxnul))\n                      (ret eln eb0z snulz sxnulz))))";
  const acc_89 = xaireStCheck("52b.empty_sym_name_nul", m52b, "xa_main", null, 1000n, null, sym("done"), "(values 0 0 0 0)", acc_88);
  const m52c = "(air-module m52c\n                  (func xa_main () -> (i64)\n                    (block entry ()\n                      (= e (h.const (sym ||)))\n                      (= enm (l.load val e (i 5)))\n                      (= (oob i8) (l.load i8 enm (i 15)))\n                      (= (oobz i64) (l.zext i64 oob))\n                      (ret oobz))))";
  const acc_90 = xaireStCheck("52c.str_load_past_nul_traps", m52c, "xa_main", null, 1000n, null, sym("trap"), "type", acc_89);
  const m52d = "(air-module m52d\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= (v1 val) (h.const (i 1)))\n                      (= (v2 val) (h.const (i 2)))\n                      (= (vn val) (h.const nil))\n                      (= (p1 ptr) (l.alloc (i 24) (i 6152)))\n                      (l.store val p1 (i 8) v2)\n                      (l.store val p1 (i 16) vn)\n                      (= (c1 val) (l.tag p1 (i 1)))\n                      (= (p2 ptr) (l.alloc (i 24) (i 6152)))\n                      (l.store val p2 (i 8) v1)\n                      (l.store val p2 (i 16) c1)\n                      (= (c2 val) (l.tag p2 (i 1)))\n                      (= (rev val) (call.rt (sym rt_fbip_reverse) c2))\n                      (ret rev))))";
  const acc_91 = xaireStCheck("52d.fbip_reverse_href_pair", m52d, "xa_main", null, 1000n, null, sym("done"), "(2 1)", acc_90);
  const m53 = "(air-module m53\n                  (func heap_count () -> (val)\n                    (block entry ()\n                      (= (p ptr) (l.alloc (i 24) (i 6313)))\n                      (l.store i64 p (i 8) (i 3))\n                      (= (m val) (l.tag p (i 5)))\n                      (= (n val) (call.rt (sym rt_b_map_len) m))\n                      (ret n)))\n                  (func dead_count () -> (val)\n                    (block entry ()\n                      (h.arena.enter)\n                      (= (p ptr) (l.alloc (i 24) (i 6312)))\n                      (l.store i64 p (i 8) (i 2))\n                      (= (m val) (l.tag p (i 5)))\n                      (= (out val) (h.arena.exit nil))\n                      (= (n val) (call.rt (sym rt_b_map_len) m))\n                      (ret n))))";
  const m54 = "(air-module m54\n                  (func check_ok () -> (b1 b1 b1 val)\n                    (block entry ()\n                      (= vnil (h.const nil))\n                      (= v0 (h.const 0))\n                      (= vt (h.const t))\n                      (= (b_nil b1) (h.is (kind |nil|) vnil))\n                      (= (b_zero b1) (h.is (kind |nil|) v0))\n                      (= (b_true b1) (h.is (kind |nil|) vt))\n                      (= checked (h.check (kind |nil|) vnil))\n                      (ret b_nil b_zero b_true checked)))\n                  (func check_trap () -> (val)\n                    (block entry ()\n                      (= v42 (h.const 42))\n                      (= bad (h.check (kind |nil|) v42))\n                      (ret bad))))";
  const m55 = "(air-module m55\n                  (func f64_href_flagged () -> (val)\n                    (block entry ()\n                      (= (p ptr) (l.alloc (i 16) (i 4313)))\n                      (l.store f64 p (i 8) (f 3.5))\n                      (= (v val) (l.tag p (i 5)))\n                      (= (s val) (call.rt (sym rt_b_f64_to_str) v))\n                      (ret s)))\n                  (func f64_href_dead () -> (val)\n                    (block entry ()\n                      (h.arena.enter)\n                      (= (p ptr) (l.alloc (i 16) (i 4312)))\n                      (l.store f64 p (i 8) (f 3.5))\n                      (= (v val) (l.tag p (i 5)))\n                      (= (out val) (h.arena.exit nil))\n                      (= (s val) (call.rt (sym rt_b_f64_to_str) v))\n                      (ret s)))\n                  (func bigint_hrefs () -> (val val val)\n                    (block entry ()\n                      (= (p1 ptr) (l.alloc (i 32) (i 8240)))\n                      (l.store i64 p1 (i 8) (i 1))\n                      (l.store i64 p1 (i 16) (i 1))\n                      (l.store i32 p1 (i 24) (i 42))\n                      (= (v1 val) (l.tag p1 (i 6)))\n                      (= (s1 val) (call.rt (sym rt_b_f64_to_str) v1))\n                      (= (p2 ptr) (l.alloc (i 32) (i 8241)))\n                      (l.store i64 p2 (i 8) (i -1))\n                      (l.store i64 p2 (i 16) (i 2))\n                      (l.store i32 p2 (i 24) (i 4294967295))\n                      (l.store i32 p2 (i 28) (i 1))\n                      (= (v2 val) (l.tag p2 (i 6)))\n                      (= (s2 val) (call.rt (sym rt_b_f64_to_str) v2))\n                      (= (p3 ptr) (l.alloc (i 32) (i 8241)))\n                      (l.store i64 p3 (i 8) (i 1))\n                      (l.store i64 p3 (i 16) (i 1))\n                      (l.store i32 p3 (i 24) (i 7))\n                      (= (v3 val) (l.tag p3 (i 6)))\n                      (= (s3 val) (call.rt (sym rt_b_f64_to_str) v3))\n                      (ret s1 s2 s3))))";
  const m56 = "(air-module m56\n                  (func id ((x val)) -> (val) (block entry ((x val)) (ret x)))\n                  (func xa_main () -> (val val val val)\n                    (block entry ()\n                      (= f (h.clo.new id))\n                      (= c1 (h.const 1))\n                      (= vnil (h.const nil))\n                      (= tail (h.cons c1 vnil))\n                      (= lst (h.cons f tail))\n                      (= s1 (call.rt (sym rt_b_str) lst))\n                      (= v (h.vec.new f))\n                      (= s2 (call.rt (sym rt_b_format_sexp) v))\n                      (= (pf ptr) (l.alloc (i 32) (i 8313)))\n                      (= tf (h.const (sym __struct_v2)))\n                      (l.store val pf (i 8) tf)\n                      (l.store f64 pf (i 16) (f 1.5))\n                      (l.store f64 pf (i 24) (f 2.5))\n                      (= (vf val) (l.tag pf (i 5)))\n                      (= s3 (call.rt (sym rt_b_str) vf))\n                      (= (pi ptr) (l.alloc (i 32) (i 8344)))\n                      (= ti (h.const (sym __struct_p2)))\n                      (l.store val pi (i 8) ti)\n                      (l.store i64 pi (i 16) (i 7))\n                      (l.store i64 pi (i 24) (i -9))\n                      (= (vi val) (l.tag pi (i 5)))\n                      (= s4 (call.rt (sym rt_b_format_sexp) vi))\n                      (ret s1 s2 s3 s4))))";
  const m57 = "(air-module m57\n                  (func id1 ((x val)) -> (val) (block entry ((x val)) (ret x)))\n                  (func id2 ((x val)) -> (val) (block entry ((x val)) (ret x)))\n                  (func wrap_h ((n i64) (x val)) -> (val)\n                    (block entry ((n i64) (x val)) (jump loop n x))\n                    (block loop ((k i64) (cur val))\n                      (= (z b1) (l.le k (i 0)))\n                      (br z (done cur) (step k cur)))\n                    (block step ((k i64) (cur val))\n                      (= vnil (h.const nil))\n                      (= nx (h.cons cur vnil))\n                      (= (k1 i64) (l.sub k (i 1)))\n                      (jump loop k1 nx))\n                    (block done ((res val)) (ret res)))\n                  (func wrap_l ((n i64) (x val)) -> (val)\n                    (block entry ((n i64) (x val)) (jump loop n x))\n                    (block loop ((k i64) (cur val))\n                      (= (z b1) (l.le k (i 0)))\n                      (br z (done cur) (step k cur)))\n                    (block step ((k i64) (cur val))\n                      (= (p ptr) (l.alloc (i 24) (i 6152)))\n                      (= vnil (h.const nil))\n                      (l.store val p (i 8) cur)\n                      (l.store val p (i 16) vnil)\n                      (= (nx val) (l.tag p (i 1)))\n                      (= (k1 i64) (l.sub k (i 1)))\n                      (jump loop k1 nx))\n                    (block done ((res val)) (ret res)))\n                  (func deep_clo () -> (val val val val val)\n                    (block entry ()\n                      (= f1 (h.clo.new id1))\n                      (= f2 (h.clo.new id2))\n                      (= a200 (call wrap_h (i 200) f1))\n                      (= b200 (call wrap_l (i 200) f2))\n                      (= sa (call.rt (sym rt_b_str) a200))\n                      (= sb (call.rt (sym rt_b_str) b200))\n                      (= eq200 (call.rt (sym rt_b_equal) sa sb))\n                      (= a500 (call wrap_l (i 500) f1))\n                      (= b500 (call wrap_h (i 500) f2))\n                      (= sc (call.rt (sym rt_b_str) a500))\n                      (= sd (call.rt (sym rt_b_str) b500))\n                      (= eq500 (call.rt (sym rt_b_equal) sc sd))\n                      (= len500 (call.rt (sym rt_b_len) sc))\n                      (= c500 (h.const 500))\n                      (= c505 (h.const 505))\n                      (= c1004 (h.const 1004))\n                      (= c1005 (h.const 1005))\n                      (= mid (call.rt (sym rt_b_substring) sc c500 c505))\n                      (= endc (call.rt (sym rt_b_substring) sc c1004 c1005))\n                      (ret eq200 eq500 len500 mid endc)))\n                  (func deep_data_dotted () -> (val val val val)\n                    (block entry ()\n                      (= c7 (h.const 7))\n                      (= d500 (call wrap_l (i 500) c7))\n                      (= sdata (call.rt (sym rt_b_str) d500))\n                      (= dlen (call.rt (sym rt_b_len) sdata))\n                      (= c500 (h.const 500))\n                      (= c501 (h.const 501))\n                      (= dmid (call.rt (sym rt_b_substring) sdata c500 c501))\n                      (= f1 (h.clo.new id1))\n                      (= c9 (h.const 9))\n                      (= (pd ptr) (l.alloc (i 24) (i 6152)))\n                      (l.store val pd (i 8) f1)\n                      (l.store val pd (i 16) c9)\n                      (= (dp val) (l.tag pd (i 1)))\n                      (= dd500 (call wrap_l (i 500) dp))\n                      (= sdot (call.rt (sym rt_b_format_sexp) dd500))\n                      (= dotlen (call.rt (sym rt_b_len) sdot))\n                      (= c511 (h.const 511))\n                      (= dotmid (call.rt (sym rt_b_substring) sdot c500 c511))\n                      (ret dlen dmid dotlen dotmid)))\n                  (func deep_top_ret () -> (val)\n                    (block entry ()\n                      (= c7 (h.const 7))\n                      (= r (call wrap_l (i 200) c7))\n                      (ret r)))\n                  (func deep_dead_uaf () -> (val)\n                    (block entry ()\n                      (h.arena.enter)\n                      (= (p ptr) (l.alloc (i 16) (i 4312)))\n                      (l.store f64 p (i 8) (f 1.25))\n                      (= (v val) (l.tag p (i 5)))\n                      (= (out val) (h.arena.exit nil))\n                      (= w (call wrap_l (i 200) v))\n                      (= s (call.rt (sym rt_b_str) w))\n                      (ret s))))";
  const m58 = "(air-module m58\n                  (func big_maps () -> (val val val val)\n                    (block entry ()\n                      (= (p1 ptr) (l.alloc (i 24) (i 6313)))\n                      (l.store i64 p1 (i 8) (i 2000))\n                      (= (m1 val) (l.tag p1 (i 5)))\n                      (= (p2 ptr) (l.alloc (i 24) (i 6312)))\n                      (l.store i64 p2 (i 8) (i 1000000))\n                      (= (m2 val) (l.tag p2 (i 5)))\n                      (= n1 (call.rt (sym rt_b_map_len) m1))\n                      (= n2 (call.rt (sym rt_b_len) m1))\n                      (= s1 (call.rt (sym rt_b_str) m1))\n                      (= s2 (call.rt (sym rt_b_format_sexp) m2))\n                      (ret n1 n2 s1 s2)))\n                  (func big_map_nested () -> (val val val val)\n                    (block entry ()\n                      (= (p1 ptr) (l.alloc (i 24) (i 6313)))\n                      (l.store i64 p1 (i 8) (i 2000))\n                      (= (m1 val) (l.tag p1 (i 5)))\n                      (= vnil (h.const nil))\n                      (= c1 (h.const 1))\n                      (= lst (h.cons m1 vnil))\n                      (= dot (h.cons c1 m1))\n                      (= v (h.vec.new m1))\n                      (= s_lst (call.rt (sym rt_b_str) lst))\n                      (= s_dot (call.rt (sym rt_b_format_sexp) dot))\n                      (= s_vec (call.rt (sym rt_b_str) v))\n                      (= s_prg (call.rt (sym rt_b_format_program) lst))\n                      (ret s_lst s_dot s_vec s_prg)))\n                  (func big_map_dead () -> (val)\n                    (block entry ()\n                      (h.arena.enter)\n                      (= (p1 ptr) (l.alloc (i 24) (i 6312)))\n                      (l.store i64 p1 (i 8) (i 2000))\n                      (= (m1 val) (l.tag p1 (i 5)))\n                      (= (out val) (h.arena.exit nil))\n                      (= s (call.rt (sym rt_b_str) m1))\n                      (ret s))))";
  const m59 = "(air-module m59\n                  (func xa_main () -> (val val val val val val val val)\n                    (block entry ()\n                      (= vnil (h.const nil))\n                      (= c10 (h.const 10))\n                      (= c20 (h.const 20))\n                      (= cm1 (h.const -1))\n                      (= c0 (h.const 0))\n                      (= c1 (h.const 1))\n                      (= c4 (h.const 4))\n                      (= c305 (h.const 305419896))\n                      (= t1 (h.cons c20 vnil))\n                      (= xs (h.cons c10 t1))\n                      (= iv (call.rt (sym rt_b_i64_vec_from_list) xs))\n                      (= iv_len (call.rt (sym rt_b_len) iv))\n                      (= iv_last (call.rt (sym rt_b_at) iv cm1))\n                      (= s0 (h.const (str \"xabc\")))\n                      (= sl (call.rt (sym rt_b_slice) s0 c1 c4))\n                      (= sl_len (call.rt (sym rt_b_len) sl))\n                      (= sl_last (call.rt (sym rt_b_at) sl cm1))\n                      (= el_last (call.rt (sym rt_b_elt) s0 cm1))\n                      (= b4 (call.rt (sym rt_b_bytes_u32) c305))\n                      (= u32v (call.rt (sym rt_b_bytes_u32_at) b4 c0))\n                      (= w1 (h.const (str \"ab\")))\n                      (= w2 (h.const (str \"cd\")))\n                      (= sep (h.const (str \"-\")))\n                      (= wt (h.cons w2 vnil))\n                      (= ws (h.cons w1 wt))\n                      (= bc (call.rt (sym rt_b_bytes_concat) ws))\n                      (= sj (call.rt (sym rt_b_string_join) ws sep))\n                      (ret iv_len iv_last sl_len sl_last el_last u32v bc sj))))";
  const m60 = "(air-module m60\n                  (func thunk_add () -> (val)\n                    (block entry ()\n                      (= sclo (l.clo.self))\n                      (= c0 (l.load val sclo (i 36)))\n                      (= c1 (h.const 10))\n                      (= r (h.fx.add c0 c1))\n                      (ret r)))\n                  (func xa_main () -> (val val val val)\n                    (block entry ()\n                      (h.arena.enter)\n                      (= x (h.const 32))\n                      (= clo (h.clo.new thunk_add x))\n                      (= f0 (call.rt (sym rt_b_future) clo))\n                      (= f (h.arena.exit f0))\n                      (= fc (h.check (kind future) f))\n                      (= p1 (call.rt (sym rt_b_futurep) fc))\n                      (= p2 (call.rt (sym rt_b_futurep) x))\n                      (= v (call.rt (sym rt_b_force) fc))\n                      (= fs (call.rt (sym rt_b_str) fc))\n                      (ret p1 p2 v fs)))\n                  (func bad_force () -> (val)\n                    (block entry ()\n                      (= x (h.const 7))\n                      (= v (call.rt (sym rt_b_force) x))\n                      (ret v))))";
  const m61 = "(air-module m61\n                  (func raw_nan_eq () -> (val val val)\n                    (block entry ()\n                      (= (p ptr) (l.alloc (i 24) (i 6264)))\n                      (= tg (h.const (sym __struct_fp)))\n                      (l.store val p (i 8) tg)\n                      (= (nan f64) (l.fdiv (f 0.0) (f 0.0)))\n                      (l.store f64 p (i 16) nan)\n                      (= (fp val) (l.tag p (i 5)))\n                      (= (eq1 b1) (h.equal fp fp))\n                      (= eq2 (call.rt (sym rt_b_equal) fp fp))\n                      (= (p2 ptr) (l.alloc (i 24) (i 6264)))\n                      (l.store val p2 (i 8) tg)\n                      (l.store f64 p2 (i 16) (f 1.0))\n                      (= (fp2 val) (l.tag p2 (i 5)))\n                      (= eq3 (call.rt (sym rt_b_equal) fp2 fp2))\n                      (= vt (h.const t))\n                      (= vf (h.const nil))\n                      (= b1v (l.select eq1 vt vf))\n                      (ret b1v eq2 eq3)))\n                  (func raw_vec_set () -> (val val val val val val)\n                    (block entry ()\n                      (= (pi ptr) (l.alloc (i 32) (i 8344)))\n                      (= tgi (h.const (sym __struct_pt)))\n                      (l.store val pi (i 8) tgi)\n                      (l.store i64 pi (i 16) (i 10))\n                      (l.store i64 pi (i 24) (i 20))\n                      (= (pt val) (l.tag pi (i 5)))\n                      (= c0 (h.const 0))\n                      (= c1 (h.const 1))\n                      (= c2 (h.const 2))\n                      (= c99 (h.const 99))\n                      (= c88 (h.const 88))\n                      (= sbad (h.const (str \"hi\")))\n                      (= oth (h.const (sym other)))\n                      (= pt1 (h.vec.set pt c1 c99))\n                      (= pt2 (call.rt (sym rt_b_put) pt c2 c88))\n                      (= pt3 (call.rt (sym rt_b_vec_set) pt c1 sbad))\n                      (= pt4 (call.rt (sym rt_b_vec_set) pt c0 oth))\n                      (= (pf ptr) (l.alloc (i 32) (i 8312)))\n                      (= tgf (h.const (sym __struct_fp)))\n                      (l.store val pf (i 8) tgf)\n                      (l.store f64 pf (i 16) (f 1.5))\n                      (l.store f64 pf (i 24) (f 2.5))\n                      (= (fp val) (l.tag pf (i 5)))\n                      (= f9 (h.f64.box (f 9.5)))\n                      (= fp1 (call.rt (sym rt_b_vec_set) fp c1 f9))\n                      (= fp2 (call.rt (sym rt_b_put) fp c2 c99))\n                      (ret pt1 pt2 pt3 pt4 fp1 fp2)))\n                  (func href_len_fact () -> (val val)\n                    (block entry ()\n                      (= (pi ptr) (l.alloc (i 32) (i 8344)))\n                      (= tgi (h.const (sym __struct_pt)))\n                      (l.store val pi (i 8) tgi)\n                      (l.store i64 pi (i 16) (i 1))\n                      (l.store i64 pi (i 24) (i 2))\n                      (= (pt val) (l.tag pi (i 5)))\n                      (= n (h.const 3) (facts (len-of pt)))\n                      (= (pv ptr) (l.alloc (i 32) (i 8296)))\n                      (l.store i64 pv (i 8) (i 2))\n                      (l.store val pv (i 16) tgi)\n                      (l.store val pv (i 24) n)\n                      (= (v val) (l.tag pv (i 5)))\n                      (= nv (h.const 2) (facts (len-of v)))\n                      (ret n nv))))";
  const m62 = "(air-module m62\n                  (func nest ((n val)) -> (val)\n                    (block entry ((n val))\n                      (= z (h.const 0))\n                      (= (c b1) (h.le n z))\n                      (br c base deeper))\n                    (block base () (ret n))\n                    (block deeper ()\n                      (h.arena.enter)\n                      (= one (h.const 1))\n                      (= m (h.sub n one))\n                      (= r (call nest m))\n                      (= r2 (h.arena.exit r))\n                      (ret r2)))\n                  (func depth_ok () -> (val)\n                    (block entry () (= n (h.const 64)) (= r (call nest n)) (ret r)))\n                  (func depth_bad () -> (val)\n                    (block entry () (= n (h.const 65)) (= r (call nest n)) (ret r)))\n                  (func thunk10 () -> (val)\n                    (block entry () (= n (h.const 10)) (= r (call nest n)) (ret r)))\n                  (func thunk65 () -> (val)\n                    (block entry () (= n (h.const 65)) (= r (call nest n)) (ret r)))\n                  (func fut_nest ((n val) (th val)) -> (val)\n                    (block entry ((n val) (th val))\n                      (= z (h.const 0))\n                      (= (c b1) (h.le n z))\n                      (br c base deeper))\n                    (block base ()\n                      (= f (call.rt (sym rt_b_future) th))\n                      (= v (call.rt (sym rt_b_force) f))\n                      (ret v))\n                    (block deeper ()\n                      (h.arena.enter)\n                      (= one (h.const 1))\n                      (= m (h.sub n one))\n                      (= r (call fut_nest m th))\n                      (= r2 (h.arena.exit r))\n                      (ret r2)))\n                  (func fut_ok () -> (val)\n                    (block entry ()\n                      (= n (h.const 60))\n                      (= th (h.clo.new thunk10))\n                      (= r (call fut_nest n th))\n                      (ret r)))\n                  (func fut_bad () -> (val)\n                    (block entry ()\n                      (= n (h.const 2))\n                      (= th (h.clo.new thunk65))\n                      (= r (call fut_nest n th))\n                      (ret r)))\n                  (func map_clo () -> (val val val val)\n                    (block entry ()\n                      (= mc (h.clo.new map))\n                      (= ka (h.const (sym a))) (= kb (h.const (sym b)))\n                      (= v1 (h.const 1)) (= v2 (h.const 2)) (= v3 (h.const 3))\n                      (= m (call.clo mc ka v1 kb v2 ka v3))\n                      (= n (call.rt (sym rt_b_map_len) m))\n                      (= ga (h.map.get m ka))\n                      (= gb (h.map.get m kb))\n                      (= e (call.clo mc))\n                      (= ne (call.rt (sym rt_b_map_len) e))\n                      (ret n ga gb ne)))\n                  (func map_odd_thunk () -> (val)\n                    (block entry () (= mc (h.clo.new map)) (= ka (h.const (sym a))) (= r (call.clo mc ka)) (ret r)))\n                  (func err_thunk () -> (val)\n                    (block entry ()\n                      (= ec (h.clo.new error))\n                      (= s (h.const (str \"bad\")))\n                      (= v2 (h.const 2))\n                      (= y (h.const (sym y)))\n                      (= r (call.clo ec s v2 y))\n                      (ret r)))\n                  (func err0_thunk () -> (val)\n                    (block entry () (= ec (h.clo.new error)) (= r (call.clo ec)) (ret r)))\n                  (func clo_errs () -> (val val val)\n                    (block entry ()\n                      (= t1 (h.clo.new map_odd_thunk))\n                      (= r1 (call.rt (sym rt_b_xa_try) t1))\n                      (= t2 (h.clo.new err_thunk))\n                      (= r2 (call.rt (sym rt_b_xa_try) t2))\n                      (= t3 (h.clo.new err0_thunk))\n                      (= r3 (call.rt (sym rt_b_xa_try) t3))\n                      (ret r1 r2 r3))))";
  const exp200 = xaireRepeatWrap(200n, "7");
  const __th_1 = acc_91;
  const __th_2 = xaireStCheck("53a.rt_map_len_href", m53, "heap_count", null, 1000n, null, sym("done"), "3", __th_1);
  const __th_3 = xaireStCheck("53b.rt_map_len_dead_href", m53, "dead_count", null, 1000n, null, sym("trap"), "arena-use-after-free", __th_2);
  const __th_4 = xaireStCheck("54a.kind_nil_is_check", m54, "check_ok", null, 1000n, null, sym("done"), "(values t nil nil nil)", __th_3);
  const __th_5 = xaireStCheck("54b.kind_nil_check_trap", m54, "check_trap", null, 1000n, null, sym("trap"), "type", __th_4);
  const __th_6 = xaireStCheck("55a.rt_f64_to_str_flagged_href", m55, "f64_href_flagged", null, 1000n, null, sym("done"), "\"3.5\"", __th_5);
  const __th_7 = xaireStCheck("55b.rt_f64_to_str_dead_href", m55, "f64_href_dead", null, 1000n, null, sym("trap"), "arena-use-after-free", __th_6);
  const __th_8 = xaireStCheck("55c.rt_f64_to_str_bigint_href", m55, "bigint_hrefs", null, 1000n, null, sym("done"), "(values \"42.0\" \"-8589934591.0\" \"7.0\")", __th_7);
  const __th_9 = xaireStCheck("56.rt_str_nested_clo_and_raw_structs", m56, "xa_main", null, 1000n, null, sym("done"), "(values \"(#<fn> 1)\" \"#(#<fn>)\" \"#(__struct_v2 1.5 2.5)\" \"#(__struct_p2 7 -9)\")", __th_8);
  const __th_10 = xaireStCheck("57a.deep_reify_clo_200_500", m57, "deep_clo", null, 100000n, null, sym("done"), "(values t t 1005 \"#<fn>\" \")\")", __th_9);
  const __th_11 = xaireStCheck("57b.deep_reify_data_and_dotted_500", m57, "deep_data_dotted", null, 100000n, null, sym("done"), "(values 1001 \"7\" 1011 \"(#<fn> . 9)\")", __th_10);
  const __th_12 = xaireStCheck("57c.deep_reify_top_ret_200", m57, "deep_top_ret", null, 100000n, null, sym("done"), exp200, __th_11);
  const __th_13 = xaireStCheck("57d.deep_reify_dead_arena_200", m57, "deep_dead_uaf", null, 100000n, null, sym("trap"), "arena-use-after-free", __th_12);
  const __th_14 = xaireStCheck("58a.map_168_2000_str_and_len", m58, "big_maps", null, 1000n, null, sym("done"), "(values 2000 2000 \"#<map:2000>\" \"#<map:1000000>\")", __th_13);
  const __th_15 = xaireStCheck("58b.map_168_2000_nested_and_dotted", m58, "big_map_nested", null, 1000n, null, sym("done"), "(values \"(#<map:2000>)\" \"(1 . #<map:2000>)\" \"#(#<map:2000>)\" \"#<map:2000>\\n\")", __th_14);
  const __th_16 = xaireStCheck("58c.map_168_2000_dead_uaf", m58, "big_map_dead", null, 1000n, null, sym("trap"), "arena-use-after-free", __th_15);
  const __th_17 = xaireStCheck("59.seq_packed_slice_byte_compose", m59, "xa_main", null, 2000n, null, sym("done"), "(values 2 20 3 99 \"c\" 305419896 \"abcd\" \"ab-cd\")", __th_16);
  const __th_18 = xaireStCheck("60a.future_force_futurep", m60, "xa_main", null, 2000n, null, sym("done"), "(values t nil 42 \"#<future>\")", __th_17);
  const __th_19 = xaireStCheck("60b.force_non_future_trap", m60, "bad_force", null, 2000n, null, sym("trap"), "type", __th_18);
  const __th_20 = xaireStCheck("61a.raw_f64_struct_same_addr_nan_eq", m61, "raw_nan_eq", null, 1000n, null, sym("done"), "(values nil nil t)", __th_19);
  const __th_21 = xaireStCheck("61b.raw_struct_vec_set_and_put", m61, "raw_vec_set", null, 1000n, null, sym("done"), "(values #(__struct_pt 99 20) #(__struct_pt 10 88) #(__struct_pt \"hi\" 20) #(other 10 20) #(__struct_fp 9.5 2.5) #(__struct_fp 1.5 99))", __th_20);
  const __th_22 = xaireStCheck("61c.href_len_of_fact_check", m61, "href_len_fact", null, 1000n, true, sym("done"), "(values 3 2)", __th_21);
  const __th_23 = xaireStCheck("62a.arena_depth_64_ok", m62, "depth_ok", null, 100000n, null, sym("done"), "0", __th_22);
  const __th_24 = xaireStCheck("62b.arena_depth_65_trap", m62, "depth_bad", null, 100000n, null, sym("trap"), "user", __th_23);
  const __th_25 = xaireStCheck("62c.forced_future_fresh_arena_budget", m62, "fut_ok", null, 100000n, null, sym("done"), "0", __th_24);
  const __th_26 = xaireStCheck("62d.forced_future_own_65_trap", m62, "fut_bad", null, 100000n, null, sym("trap"), "user", __th_25);
  const __th_27 = xaireStCheck("62e.first_class_map_clo", m62, "map_clo", null, 10000n, null, sym("done"), "(values 2 3 2 0)", __th_26);
  const __th_28 = xaireStCheck("62f.first_class_map_error_clo_msgs", m62, "clo_errs", null, 10000n, null, sym("done"), "(values #(err \"map expects even number of key/value arguments\\n\") #(err \"bad 2 y\") #(err \"error\"))", __th_27);
  return reverse(__th_28);
}

/** Wraps `inner` in `n` nested parenthesis pairs for deep-reification self-test expectations. */
/** @param {bigint} n @param {string} inner @returns {string} */
function xaireRepeatWrap(n, inner) {
  return xaireRepeatWrapLoop(n, null, [inner]);
}

/** Tail-recursively prepends `n` opening parens and appends `n` closing parens around the initial element of `closes`. */
/** @param {bigint} n @param {XaaeStrList} opens @param {XaaeStrList} closes @returns {string} */
function xaireRepeatWrapLoop(n, opens, closes) {
  if ((n <= 0n)) {
    return bytesConcat(xaireAppend(opens, reverse(closes)));
  } else {
    return xaireRepeatWrapLoop(al_wrap((n - 1n)), cons("(", opens), cons(")", closes));
  }
}

/**
 * Little-endian 8-byte word of a host string's data from byte `idx` (bytes past the end read as the NUL terminator and
 * zero padding of the 8-byte-rounded data area), modelling an i64 `l.load` at `14 + idx` on a string.
 */
/** @param {string} s @param {bigint} idx @param {bigint} k @param {unknown} mul @param {unknown} acc */
function xaireStrWord(s, idx, k, mul, acc) {
  if ((k >= 8n)) {
    return acc;
  } else {
    return xaireStrWord(s, idx, al_wrap((k + 1n)), (mul * 256n), (((idx + k) < al_len(s)) ? (acc + (al_at(s, (idx + k)) * mul)) : acc));
  }
}

/** Prints failing self-test diagnostics to stderr, prints the pass/total summary, and returns exit code 0 or 1. */
/** @param {XaaeStList} results @param {bigint} passCnt @param {bigint} failCnt @caps !io @returns {bigint} */
function xaireReportSelfTests(results, passCnt, failCnt) {
  if ((results === null)) {
    print(("AIR-EVAL SELF-TEST: " + (al_str(passCnt) + ("/" + (al_str((passCnt + failCnt)) + " passed")))));
    if ((failCnt === 0n)) {
      return 0n;
    } else {
      return 1n;
    }
  } else {
    const r = head(results);
    const nm = al_at(r, 0n);
    const ok = al_at(r, 1n);
    const got = al_at(r, 2n);
    const exp = al_at(r, 3n);
    if (al_truthy(ok)) {
      return xaireReportSelfTests(tail(results), al_wrap((passCnt + 1n)), failCnt);
    } else {
      printErr(("FAIL " + (nm + (": got=" + (got + (" expected=" + exp))))));
      return xaireReportSelfTests(tail(results), passCnt, al_wrap((failCnt + 1n)));
    }
  }
}

/** Prints `alien-air-eval` CLI usage and supported flags to stdout and returns exit code 0. */
/** @caps !io @returns {bigint} */
function xairePrintHelp() {
  print("Usage: alien-air-eval [OPTIONS]");
  print("  --self-test           Run built-in AIR-H + AIR-L + fact-check self-test suite");
  print("  --file <path>         Load AIR module from file");
  print("  --eval '<air-mod>'    Load AIR module from string");
  print("  --call <fn>           Entry function (default: xa_main or main)");
  print("  --args '(<arg> ...)'  Optional ALIEN literal args");
  print("  --check-facts         Assert dynamic facts (§4.2) at defs, h.refine & params");
  print("  --fuel <N>            Execution fuel limit (default: 10000000)");
  print("  --expect-trap <KIND>  Exit 0 when execution traps with KIND");
  print("  --help, -h            Show this help message");
  return 0n;
}

/** Constructs the default CLI option map (including the default 10,000,000 fuel limit). */
/** @returns {XaaeStrMap} */
function xaireDefaultCfg() {
  const m = new Map();
  const m_2 = mapPut(m, "self-test", null);
  const m_3 = mapPut(m_2, "file", null);
  const m_4 = mapPut(m_3, "eval", null);
  const m_5 = mapPut(m_4, "call", null);
  const m_6 = mapPut(m_5, "args", null);
  const m_7 = mapPut(m_6, "check-facts", null);
  const m_8 = mapPut(m_7, "fuel", 10000000n);
  const m_9 = mapPut(m_8, "expect-trap", null);
  const m_10 = mapPut(m_9, "help", null);
  return m_10;
}

/**
 * Tail-recursively parses CLI flags (`--self-test`, `--file`, `--eval`, `--call`, `--args`,
 * `--check-facts`, `--fuel`, `--expect-trap`, `--help`).
 */
/** @param {XaaeStrList} args @param {XaaeStrMap} cfg @returns {XaaeParseRes} */
function xaireParseCli(args, cfg) {
  if ((args === null)) {
    return cons(true, cfg);
  } else {
    const a = head(args);
    const rem = tail(args);
    if ((al_equal(a, "--help") || al_equal(a, "-h"))) {
      return xaireParseCli(rem, mapPut(cfg, "help", true));
    } else if (al_equal(a, "--self-test")) {
      return xaireParseCli(rem, mapPut(cfg, "self-test", true));
    } else if (al_equal(a, "--check-facts")) {
      return xaireParseCli(rem, mapPut(cfg, "check-facts", true));
    } else if (al_equal(a, "--file")) {
      if ((rem === null)) {
        return cons(null, "missing value for --file");
      } else {
        return xaireParseCli(tail(rem), mapPut(cfg, "file", head(rem)));
      }
    } else if (al_equal(a, "--eval")) {
      if ((rem === null)) {
        return cons(null, "missing value for --eval");
      } else {
        return xaireParseCli(tail(rem), mapPut(cfg, "eval", head(rem)));
      }
    } else if (al_equal(a, "--call")) {
      if ((rem === null)) {
        return cons(null, "missing value for --call");
      } else {
        return xaireParseCli(tail(rem), mapPut(cfg, "call", head(rem)));
      }
    } else if (al_equal(a, "--args")) {
      if ((rem === null)) {
        return cons(null, "missing value for --args");
      } else {
        return xaireParseCli(tail(rem), mapPut(cfg, "args", head(rem)));
      }
    } else if (al_equal(a, "--fuel")) {
      if ((rem === null)) {
        return cons(null, "missing value for --fuel");
      } else {
        const fv = xaireParseIntStr(head(rem));
        if (((fv === null) || (fv < 0n))) {
          return cons(null, ("invalid --fuel value: " + head(rem)));
        } else {
          return xaireParseCli(tail(rem), mapPut(cfg, "fuel", fv));
        }
      }
    } else if (al_equal(a, "--expect-trap")) {
      if ((rem === null)) {
        return cons(null, "missing value for --expect-trap");
      } else {
        return xaireParseCli(tail(rem), mapPut(cfg, "expect-trap", head(rem)));
      }
    } else {
      return cons(null, ("unknown option: " + a));
    }
  }
}

/** Parses the `--args` S-expression string into a proper list of entry arguments, rejecting malformed or dotted lists. */
/** @param {(string | null)} s @returns {XaaeParseRes} */
function xaireParseCliArgsStr(s) {
  if ((s === null)) {
    return xaireOk(null);
  } else {
    const pr = xaireSafeParseLisp(s);
    if (al_truthy(xaireErrP(pr))) {
      return pr;
    } else {
      const fs = tail(pr);
      if ((fs === null)) {
        return xaireOk(null);
      } else if (((tail(fs) === null) && al_truthy(xaireProperListP(head(fs))))) {
        return xaireOk(head(fs));
      } else {
        return xaireErr("invalid --args: expected exactly one proper list");
      }
    }
  }
}

/** Prints a CLI usage error to stderr and returns exit code 2. */
/** @param {string} msg @caps !io @returns {bigint} */
function xaireUsageErr(msg) {
  printErr(("alien-air-eval: error: " + msg));
  return 2n;
}

/** Read an AIR module from a regular file, mapping stat/read failures to a CLI diagnostic. */
/** @param {string} fp @caps (!fs-ro !try) @returns {XaaeParseRes} */
function xaireReadCliFile(fp) {
  const r = xaTry(
    (() => {
      const st = sysStat(fp);
      if ((st === null)) {
        return xaireErr(("file not found: " + fp));
      } else if ((!((nth(2n, st) & 61440n) === 32768n))) {
        return xaireErr(("not a regular file: " + fp));
      } else {
        return xaireOk(readFile(fp));
      }
    })
  );
  if (al_eq(al_at(r, 0n), sym("ok"))) {
    return al_at(r, 1n);
  } else {
    return xaireErr(("could not read file: " + fp + ": " + al_str(al_at(r, 1n))));
  }
}

/** Exported CLI entrypoint dispatching --help, --self-test, or a module run with --expect-trap. */
/** @caps (!io !fs-ro !try) @returns {bigint} */
function xaCliMain() {
  const pres = xaireParseCli(tail(sysArgv()), xaireDefaultCfg());
  if ((head(pres) === null)) {
    return xaireUsageErr(tail(pres));
  } else {
    const cfg = tail(pres);
    if (al_truthy(cfg.get("help"))) {
      return xairePrintHelp();
    } else if (al_truthy(cfg.get("self-test"))) {
      return xaireReportSelfTests(xaireRunAllSelfTests(), 0n, 0n);
    } else if (((cfg.get("file") === null) && (cfg.get("eval") === null))) {
      return xaireUsageErr("must specify --self-test, --file <path>, or --eval '<air-module>'");
    } else if (((!(cfg.get("file") === null)) && (!(cfg.get("eval") === null)))) {
      return xaireUsageErr("cannot specify both --file and --eval");
    } else {
      const srcRes = ((!(cfg.get("eval") === null)) ? xaireOk(cfg.get("eval")) : xaireReadCliFile(cfg.get("file")));
      if (al_truthy(xaireErrP(srcRes))) {
        printErr(("alien-air-eval: error: " + tail(srcRes)));
        return 1n;
      } else {
        const ar = xaireParseCliArgsStr(cfg.get("args"));
        if (al_truthy(xaireErrP(ar))) {
          return xaireUsageErr(tail(ar));
        } else {
          const res = xaireRunSrc(tail(srcRes), cfg.get("call"), tail(ar), cfg.get("fuel"), cfg.get("check-facts"));
          const out = xaireResOkStr(res);
          const expTrap = cfg.get("expect-trap");
          print(out);
          if (al_eq(head(res), sym("done"))) {
            if ((expTrap === null)) {
              return 0n;
            } else {
              return 1n;
            }
          } else if (al_eq(head(res), sym("trap"))) {
            if (((!(expTrap === null)) && al_equal(nth(1n, res), expTrap))) {
              return 0n;
            } else {
              return 1n;
            }
          } else if (al_eq(head(res), sym("fact-fail"))) {
            if (((!(expTrap === null)) && al_equal(expTrap, "fact-fail"))) {
              return 0n;
            } else {
              return 1n;
            }
          } else {
            return 1n;
          }
        }
      }
    }
  }
}

