// [Alien pure view (ts) | 259 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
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

/** Modulus 2^64 of AIR-L integer arithmetic. */
export function xaAirOptKbTwo64(): unknown {
  return 18446744073709551616n;
}

/** Bound 2^63 of the signed word range [-2^63, 2^63). */
export function xaAirOptKbTwo63(): unknown {
  return 9223372036854775808n;
}

/** Exact 2^k for 0 <= k <= 64: a fixnum shift up to 2^59, doubling beyond it. */
export function xaAirOptKbPow2(k: bigint): unknown {
  if ((k <= 59n)) {
    return al_wrap((1n << (k & 63n)));
  } else {
    return (576460752303423488n * xaAirH2lPow2ValLoop(al_wrap((k - 59n)), 1n));
  }
}

/** Signed two's complement view of an exact integer reduced modulo 2^64. */
export function xaAirOptKbWrap(n: unknown): unknown {
  if (al_truthy(xaAirLFixnumFits(n))) {
    return n;
  } else {
    const r = al_mod(n, xaAirOptKbTwo64());
    if ((r >= xaAirOptKbTwo63())) {
      return (r - xaAirOptKbTwo64());
    } else {
      return r;
    }
  }
}

/** Unsigned view [0, 2^64) of a signed word. */
export function xaAirOptKbU64(w: unknown): unknown {
  if ((w < 0n)) {
    return (w + xaAirOptKbTwo64());
  } else {
    return w;
  }
}

/** True for an exact integer inside the signed word range. */
export function xaAirOptKbWordP(n: unknown): unknown {
  return (al_bool((n >= -9223372036854775808n)) && al_bool((n < xaAirOptKbTwo63())));
}

/** Bitwise AND (and-p) or OR of two signed words, combining the 32-bit halves of their unsigned views. */
export function xaAirOptKbBitsSlow(a: unknown, b: unknown, andP: unknown): unknown {
  const h = 4294967296n;
  const ua = xaAirOptKbU64(a);
  const ub = xaAirOptKbU64(b);
  const ah = al_div(ua, h);
  const al = al_mod(ua, h);
  const bh = al_div(ub, h);
  const bl = al_mod(ub, h);
  return xaAirOptKbWrap((((al_truthy(andP) ? (ah & bh) : (ah | bh)) * h) + (al_truthy(andP) ? (al & bl) : (al | bl))));
}

/** Bitwise AND of two signed words; two fixnums AND directly, their 64-bit forms being sign extensions. */
export function xaAirOptKbAnd(a: unknown, b: unknown): unknown {
  if ((al_truthy(xaAirLFixnumFits(a)) && al_truthy(xaAirLFixnumFits(b)))) {
    return (a & b);
  } else {
    return xaAirOptKbBitsSlow(a, b, true);
  }
}

/** Bitwise OR of two signed words. */
export function xaAirOptKbOr(a: unknown, b: unknown): unknown {
  if ((al_truthy(xaAirLFixnumFits(a)) && al_truthy(xaAirLFixnumFits(b)))) {
    return (a | b);
  } else {
    return xaAirOptKbBitsSlow(a, b, null);
  }
}

/** Bitwise NOT of a signed word. */
export function xaAirOptKbNot(w: unknown): unknown {
  return (-1n - w);
}

/** True when no bit set in word a is outside mask m. */
export function xaAirOptKbSubP(a: unknown, m: unknown): unknown {
  return al_bool((xaAirOptKbAnd(a, xaAirOptKbNot(m)) === 0n));
}

/** Word shifted left by k in 0..63, modulo 2^64. */
export function xaAirOptKbShl(w: unknown, k: bigint): unknown {
  if ((k === 0n)) {
    return w;
  } else {
    return xaAirOptKbWrap((w * xaAirOptKbPow2(k)));
  }
}

/** Arithmetic right shift by k in 0..63: fixnum shift fast path avoids BigInt division on 61-bit words. */
export function xaAirOptKbSar(w: unknown, k: bigint): unknown {
  if ((k === 0n)) {
    return w;
  } else if (al_truthy(xaAirLFixnumFits(w))) {
    return (w >> (((k > 60n) ? 60n : k) & 63n));
  } else {
    return al_div(w, xaAirOptKbPow2(k));
  }
}

/** Logical right shift by k in 0..63 of the unsigned view, avoiding BigInt divmod whenever the result fits a fixnum. */
export function xaAirOptKbShr(w: unknown, k: bigint): unknown {
  if ((k === 0n)) {
    return w;
  } else if ((al_truthy(xaAirLFixnumFits(w)) && (w >= 0n))) {
    if ((k >= 60n)) {
      return 0n;
    } else {
      return (w >> (k & 63n));
    }
  } else if ((al_truthy(xaAirLFixnumFits(w)) && (k >= 5n))) {
    return al_wrap((al_wrap((1n << (al_wrap((64n - k)) & 63n))) + (w >> (k & 63n))));
  } else {
    return al_div(xaAirOptKbU64(w), xaAirOptKbPow2(k));
  }
}

/** Smallest all-ones mask 2^j - 1 that is at least the non-negative integer n. */
export function xaAirOptKbCover(n: unknown): unknown {
  return xaAirOptKbCoverLoop(n, 0n);
}

/** Doubling loop of xa-air-opt-kb-cover. */
export function xaAirOptKbCoverLoop(n: unknown, acc: unknown): unknown {
  if ((n <= acc)) {
    return acc;
  } else {
    return xaAirOptKbCoverLoop(n, ((acc * 2n) + 1n));
  }
}

/** Fixnum trailing-zero counter avoiding BigInt mod/div on 61-bit words. */
// local
function xaAirOptKbTzFx(w: bigint, k: bigint): bigint {
  if ((!((w & 1n) === 0n))) {
    return k;
  } else {
    return xaAirOptKbTzFx((w >> 1n), al_wrap((k + 1n)));
  }
}

/** Number of trailing zero bits of a signed word (64 for zero). */
export function xaAirOptKbTz(w: unknown): unknown {
  if ((w === 0n)) {
    return 64n;
  } else if (al_truthy(xaAirLFixnumFits(w))) {
    return xaAirOptKbTzFx(w, 0n);
  } else {
    return xaAirOptKbTzLoop(w, 0n);
  }
}

/** Halving loop of xa-air-opt-kb-tz (floor division keeps negative words exact). */
export function xaAirOptKbTzLoop(w: unknown, k: bigint): unknown {
  if ((al_mod(w, 2n) === 1n)) {
    return k;
  } else {
    return xaAirOptKbTzLoop(al_div(w, 2n), al_wrap((k + 1n)));
  }
}

/** Mask of the bit positions at and above k: the possible ones of a word with k known trailing zeros. */
export function xaAirOptKbHighMask(k: bigint): unknown {
  if ((k >= 64n)) {
    return 0n;
  } else {
    return (0n - xaAirOptKbPow2(k));
  }
}

/** Shift count k mod 64 of a word immediate, as AIR defines every shift count. */
export function xaAirOptKbShcount(c: unknown): bigint {
  return al_mod(c, 64n);
}

/** True when a word fits a sign-extended 32-bit immediate (one x86-64 `and r, imm32`). */
export function xaAirOptKbImm32P(w: unknown): unknown {
  return (al_bool((w >= -2147483648n)) && al_bool((w <= 2147483647n)));
}

/** Source of an abstract value: an `i64` SSA name, the symbol `k`, or nil (also for the unknown value nil). */
export function xaAirOptKbSrc(av: unknown): unknown {
  if (pairp(av)) {
    return head(av);
  } else {
    return null;
  }
}

/** Possible-ones mask of an abstract value (every bit for the unknown value). */
export function xaAirOptKbM(av: unknown): unknown {
  if (pairp(av)) {
    return nth(2n, av);
  } else {
    return -1n;
  }
}

/** Signed lower bound of an abstract value, or nil when unbounded. */
export function xaAirOptKbLo(av: unknown): unknown {
  if (pairp(av)) {
    return nth(3n, av);
  } else {
    return null;
  }
}

/** Signed upper bound of an abstract value, or nil when unbounded. */
export function xaAirOptKbHi(av: unknown): unknown {
  if (pairp(av)) {
    return head(tail(tail(tail(tail(av)))));
  } else {
    return null;
  }
}

/** The word of a constant abstract value, else nil. */
export function xaAirOptKbConst(av: unknown): unknown {
  if ((pairp(av) && al_eq(head(av), sym("k")))) {
    return nth(2n, av);
  } else {
    return null;
  }
}

/** Constant abstract value of word c. */
export function xaAirOptKbK(c: unknown): unknown {
  return [sym("k"), 0n, c, c, c];
}

/**
 * Normalized abstract value: a non-negative mask bounds the range to [0, m], a bounded non-negative range narrows
 * the mask, low-zero mask bits align non-negative bounds to multiples of `2^k`, a one-point range or zero mask becomes
 * a constant, a trivial value becomes nil (unknown), and an empty range gives up to nil.
 */
export function xaAirOptKbMk(src: unknown, s: bigint, m: unknown, lo: unknown, hi: unknown): unknown {
  if (al_eq(src, sym("k"))) {
    return xaAirOptKbK(m);
  } else if ((m === 0n)) {
    return xaAirOptKbK(0n);
  } else {
    const pos = al_bool((m >= 0n));
    const step = ((al_mod(m, 2n) === 0n) ? xaAirOptKbLowStep(m, 1n) : 1n);
    const lo0 = ((al_truthy(pos) && ((lo === null) || (lo < 0n))) ? 0n : lo);
    const hi0 = ((al_truthy(pos) && ((hi === null) || (hi > m))) ? m : hi);
    const lo1 = ((step > 1n) ? xaAirOptKbAlignLo(lo0, step) : lo0);
    const hi1 = ((step > 1n) ? xaAirOptKbAlignHi(hi0, step) : hi0);
    const both = (al_bool((!(lo1 === null))) && al_bool((!(hi1 === null))));
    if (((!(lo1 === null)) && (lo1 > 9223372036854775807n))) {
      return null;
    } else if ((al_truthy(both) && (lo1 > hi1))) {
      return null;
    } else if ((al_truthy(both) && (lo1 === hi1))) {
      return xaAirOptKbK(lo1);
    } else if ((al_truthy(both) && (lo1 >= 0n))) {
      return [src, s, xaAirOptKbAnd(m, xaAirOptKbCover(hi1)), lo1, hi1];
    } else if (((src === null) && (m === -1n) && (lo1 === null) && (hi1 === null))) {
      return null;
    } else {
      return [src, s, m, lo1, hi1];
    }
  }
}

/** Bitfield view of the `i64` SSA value x whose abstract value is av: x itself stands in for a missing source. */
export function xaAirOptKbBf(x: unknown, av: unknown): unknown {
  if ((xaAirOptKbSrc(av) === null)) {
    return [x, 0n, xaAirOptKbM(av), xaAirOptKbLo(av), xaAirOptKbHi(av)];
  } else {
    return av;
  }
}

/** Smaller of two optional lower bounds (an unbounded one absorbs). */
export function xaAirOptKbLo2(a: unknown, b: unknown): unknown {
  if (((a === null) || (b === null))) {
    return null;
  } else if ((a < b)) {
    return a;
  } else {
    return b;
  }
}

/** Larger of two optional upper bounds (an unbounded one absorbs). */
export function xaAirOptKbHi2(a: unknown, b: unknown): unknown {
  if (((a === null) || (b === null))) {
    return null;
  } else if ((a > b)) {
    return a;
  } else {
    return b;
  }
}

/**
 * Least upper bound of two abstract values at a join. A bitfield is an exact equation, so its SSA source, shift and
 * mask survive only when both sides agree on all three; otherwise the value becomes its own source and the possible
 * ones unite.
 */
export function xaAirOptKbJoin(a: unknown, b: unknown): unknown {
  if (((a === null) || (b === null))) {
    return null;
  } else {
    const sa = head(a);
    const same = (
      stringp(sa) &&
      (
        al_equal(sa, head(b)) &&
        (al_bool((nth(1n, a) === nth(1n, b))) && al_bool((nth(2n, a) === nth(2n, b))))
      )
    );
    return xaAirOptKbMk((al_truthy(same) ? sa : null), (al_truthy(same) ? nth(1n, a) : 0n), xaAirOptKbOr(nth(2n, a), nth(2n, b)), xaAirOptKbLo2(nth(3n, a), nth(3n, b)), xaAirOptKbHi2(xaAirOptKbHi(a), xaAirOptKbHi(b)));
  }
}

/** Abstract value of an operand: `imm-i` and `imm-nil` immediates are constant words, SSA vars read av-m. */
export function xaAirOptKbOpnd(op: unknown, avM: unknown): unknown {
  const tag = xaAirVOpTag(op);
  if (al_eq(tag, sym("var"))) {
    return (avM.get(xaAirVOpArg1(op)) ?? null);
  } else if (al_eq(tag, sym("imm-i"))) {
    const c = xaAirVOpArg1(op);
    if ((numberp(c) && (!f64p(c)))) {
      return xaAirOptKbK(xaAirOptKbWrap(c));
    } else {
      return null;
    }
  } else if (al_eq(tag, sym("imm-nil"))) {
    return xaAirOptKbK(7n);
  } else {
    return null;
  }
}

/** Bitfield view of an `i64` operand (an SSA var with no source is its own source), or nil for other operands. */
export function xaAirOptKbOpndBf(op: unknown, avM: unknown): unknown {
  if (al_eq(xaAirVOpTag(op), sym("var"))) {
    return xaAirOptKbBf(xaAirVOpArg1(op), (avM.get(xaAirVOpArg1(op)) ?? null));
  } else {
    return xaAirOptKbOpnd(op, avM);
  }
}

/** Abstract value of the raw bits of an operand: its tracked value, else tag bits zero for a `fix` fact. */
export function xaAirOptKbWord(op: unknown, avM: unknown, valtbl: unknown): unknown {
  if ((!(al_eq(xaAirVOpTag(op), sym("var"))))) {
    return xaAirOptKbOpnd(op, avM);
  } else {
    const av = (avM.get(xaAirVOpArg1(op)) ?? null);
    if ((!(av === null))) {
      return av;
    } else if (al_truthy(xaAirVHasFactP(xaAirVValFacts(xaAirVOpArg1(op), valtbl), "fix"))) {
      return [null, 0n, -8n, null, null];
    } else {
      return null;
    }
  }
}

/**
 * `f & c` for a bitfield f and word c: exact on the mask. A non-negative c bounds the result to [0, c] (and to f's
 * bound when f is non-negative); a negative c only clears non-sign bits, so the result is in [f - ~c, f].
 */
export function xaAirOptKbAndC(f: unknown, c: unknown): unknown {
  if (al_eq(head(f), sym("k"))) {
    return xaAirOptKbK(xaAirOptKbAnd(nth(2n, f), c));
  } else if (al_equal(xaAirOptKbAnd(nth(2n, f), c), nth(2n, f))) {
    return f;
  } else {
    const lo = nth(3n, f);
    const hi = xaAirOptKbHi(f);
    return xaAirOptKbMk(head(f), nth(1n, f), xaAirOptKbAnd(nth(2n, f), c), ((c >= 0n) ? 0n : ((lo === null) ? null : (lo - xaAirOptKbAnd(nth(2n, f), xaAirOptKbNot(c))))), ((c < 0n) ? hi : (((!(lo === null)) && (lo >= 0n) && (!(hi === null)) && (hi < c)) ? hi : c)));
  }
}

/** `a & b` of two non-constant words: masks intersect and a non-negative operand bounds the result by its bound. */
export function xaAirOptKbAndVv(a: unknown, b: unknown): unknown {
  const la = nth(3n, a);
  const lb = nth(3n, b);
  const ha = (((!(la === null)) && (la >= 0n)) ? xaAirOptKbHi(a) : null);
  const hb = (((!(lb === null)) && (lb >= 0n)) ? xaAirOptKbHi(b) : null);
  return xaAirOptKbMk(null, 0n, xaAirOptKbAnd(nth(2n, a), nth(2n, b)), null, ((ha === null) ? hb : ((hb === null) ? ha : ((ha < hb) ? ha : hb))));
}

/**
 * `f << k` for k in 0..63, modulo 2^64: the source shift drops by k and the mask moves up; the range scales only
 * when neither scaled bound leaves the word range.
 */
export function xaAirOptKbShlC(f: unknown, k: bigint): unknown {
  if ((k === 0n)) {
    return f;
  } else if (al_eq(head(f), sym("k"))) {
    return xaAirOptKbK(xaAirOptKbShl(nth(2n, f), k));
  } else if ((al_wrap((nth(1n, f) - k)) < -63n)) {
    return xaAirOptKbK(0n);
  } else {
    const p = xaAirOptKbPow2(k);
    const lo = nth(3n, f);
    const hi = xaAirOptKbHi(f);
    const ok = (
      (!(lo === null))
        ? (
          (!(hi === null))
            ? (al_truthy(xaAirOptKbWordP((lo * p))) ? xaAirOptKbWordP((hi * p)) : null)
            : null
        )
        : null
    );
    return xaAirOptKbMk(head(f), al_wrap((nth(1n, f) - k)), xaAirOptKbShl(nth(2n, f), k), (al_truthy(ok) ? (lo * p) : null), (al_truthy(ok) ? (hi * p) : null));
  }
}

/**
 * `f >>a k` for k in 0..63: exact while bit 63 of f is known, that is when the mask leaves it clear or the source is
 * read at a non-negative shift (bit 63 is then the source's own sign); otherwise V becomes its own source with the
 * arithmetically shifted mask. Bounds shift as floor divisions.
 */
export function xaAirOptKbSarC(f: unknown, k: bigint): unknown {
  if ((k === 0n)) {
    return f;
  } else if (al_eq(head(f), sym("k"))) {
    return xaAirOptKbK(xaAirOptKbSar(nth(2n, f), k));
  } else {
    const m = nth(2n, f);
    const lo = nth(3n, f);
    const hi = xaAirOptKbHi(f);
    const exact = (al_bool((m >= 0n)) || al_bool((nth(1n, f) >= 0n)));
    const s = al_wrap((nth(1n, f) + k));
    return xaAirOptKbMk((al_truthy(exact) ? head(f) : null), (al_truthy(exact) ? ((s > 63n) ? 63n : s) : 0n), xaAirOptKbSar(m, k), xaAirOptKbSar(((lo === null) ? -9223372036854775808n : lo), k), xaAirOptKbSar(((hi === null) ? 9223372036854775807n : hi), k));
  }
}

/**
 * `f >>l k` for k in 0..63: always exact, the shifted mask having its top k bits clear; a non-negative f keeps its
 * shifted bounds.
 */
export function xaAirOptKbShrC(f: unknown, k: bigint): unknown {
  if ((k === 0n)) {
    return f;
  } else if (al_eq(head(f), sym("k"))) {
    return xaAirOptKbK(xaAirOptKbShr(nth(2n, f), k));
  } else {
    const lo = nth(3n, f);
    const hi = xaAirOptKbHi(f);
    const nonneg = (al_bool((!(lo === null))) && al_bool((lo >= 0n)));
    const s = al_wrap((nth(1n, f) + k));
    return xaAirOptKbMk(head(f), ((s > 63n) ? 63n : s), xaAirOptKbShr(nth(2n, f), k), (al_truthy(nonneg) ? xaAirOptKbShr(lo, k) : 0n), ((al_truthy(nonneg) && (!(hi === null))) ? xaAirOptKbShr(hi, k) : null));
  }
}

/** Shift of f by an unknown count: a right shift keeps a non-negative word within [0, f's bound]; else unknown. */
export function xaAirOptKbShiftVar(opstr: unknown, f: unknown): unknown {
  if (((!(al_equal(opstr, "l.shl"))) && (!(nth(3n, f) === null)) && (nth(3n, f) >= 0n))) {
    return xaAirOptKbMk(null, 0n, -1n, 0n, xaAirOptKbHi(f));
  } else {
    return null;
  }
}

/**
 * Bounded variable `a << b` when `a` has non-negative finite bounds `[la, ha]` and `b` has finite bounds `[lb, hb]`
 * inside `[0, 60]` with `ha * 2^hb <= 2^62 - 1` (guaranteed non-wrapping positive signed word).
 */
// local
function xaAirOptKbShlVar(a: unknown, b: unknown): unknown {
  const la = nth(3n, a);
  const ha = xaAirOptKbHi(a);
  const lb = nth(3n, b);
  const hb = xaAirOptKbHi(b);
  if (((la === null) ||
    (ha === null) ||
    (lb === null) ||
    (hb === null) ||
    (la < 0n) ||
    (lb < 0n) ||
    (lb > hb) ||
    (hb > 60n))) {
    return null;
  } else {
    const hi = (ha * xaAirOptKbPow2(hb));
    if ((hi > 4611686018427387903n)) {
      return null;
    } else {
      const lo = (la * xaAirOptKbPow2(lb));
      const tz = al_wrap((xaAirOptKbTz(nth(2n, a)) + lb));
      const m = xaAirOptKbAnd(xaAirOptKbCover(hi), xaAirOptKbHighMask(((tz > 63n) ? 63n : tz)));
      return xaAirOptKbMk(null, 0n, m, lo, hi);
    }
  }
}

/**
 * Interval of a + b (sub-p: a - b) when every bound is finite and neither end leaves the word range, as
 * `(lo . hi)`; nil when the operation may wrap.
 */
export function xaAirOptKbRngAddsub(a: unknown, b: unknown, subP: unknown): unknown {
  const la = nth(3n, a);
  const ha = xaAirOptKbHi(a);
  const lb = nth(3n, b);
  const hb = xaAirOptKbHi(b);
  if (((la === null) || (ha === null) || (lb === null) || (hb === null))) {
    return null;
  } else {
    const lo = (al_truthy(subP) ? (la - hb) : (la + lb));
    const hi = (al_truthy(subP) ? (ha - lb) : (ha + hb));
    if ((al_truthy(xaAirOptKbWordP(lo)) && al_truthy(xaAirOptKbWordP(hi)))) {
      return cons(lo, hi);
    } else {
      return null;
    }
  }
}

/** Interval of a * b from its four corner products when all are words (so no product in the box wraps), else nil. */
export function xaAirOptKbRngMul(a: unknown, b: unknown): unknown {
  const la = nth(3n, a);
  const ha = xaAirOptKbHi(a);
  const lb = nth(3n, b);
  const hb = xaAirOptKbHi(b);
  if (((la === null) || (ha === null) || (lb === null) || (hb === null))) {
    return null;
  } else {
    const p1 = (la * lb);
    const p2 = (la * hb);
    const p3 = (ha * lb);
    const p4 = (ha * hb);
    const lo = xaAirOptKbLo2(xaAirOptKbLo2(p1, p2), xaAirOptKbLo2(p3, p4));
    const hi = xaAirOptKbHi2(xaAirOptKbHi2(p1, p2), xaAirOptKbHi2(p3, p4));
    if ((al_truthy(xaAirOptKbWordP(lo)) && al_truthy(xaAirOptKbWordP(hi)))) {
      return cons(lo, hi);
    } else {
      return null;
    }
  }
}

/**
 * `a op b` for l.add / l.sub / l.mul: constants fold modulo 2^64; otherwise V is its own source with the known
 * trailing zero bits (the fewer of the two for add/sub, their sum for mul) and the exact interval when no wrap
 * is possible.
 */
export function xaAirOptKbArith(opstr: unknown, a: unknown, b: unknown): unknown {
  const ca = xaAirOptKbConst(a);
  const cb = xaAirOptKbConst(b);
  const mulP = al_equal(opstr, "l.mul");
  const subP = al_equal(opstr, "l.sub");
  if (((!(ca === null)) && (!(cb === null)))) {
    return xaAirOptKbK(xaAirOptKbWrap((al_truthy(mulP) ? (ca * cb) : (al_truthy(subP) ? (ca - cb) : (ca + cb)))));
  } else {
    const ta = xaAirOptKbTz(nth(2n, a));
    const tb = xaAirOptKbTz(nth(2n, b));
    const tz = (al_truthy(mulP) ? al_wrap((ta + tb)) : ((ta < tb) ? ta : tb));
    const r = (al_truthy(mulP) ? xaAirOptKbRngMul(a, b) : xaAirOptKbRngAddsub(a, b, subP));
    return xaAirOptKbMk(null, 0n, xaAirOptKbHighMask(tz), ((r === null) ? null : head(r)), ((r === null) ? null : tail(r)));
  }
}

/**
 * `a | b` (or-p) or `a ^ b`: constants fold; otherwise the masks unite, and an OR of two non-negative words is at
 * least the larger lower bound.
 */
export function xaAirOptKbOrxor(orP: unknown, a: unknown, b: unknown): unknown {
  const ca = xaAirOptKbConst(a);
  const cb = xaAirOptKbConst(b);
  const la = nth(3n, a);
  const lb = nth(3n, b);
  if (((!(ca === null)) && (!(cb === null)))) {
    return xaAirOptKbK((
      al_truthy(orP)
        ? xaAirOptKbOr(ca, cb)
        : xaAirOptKbWrap((xaAirOptKbOr(ca, cb) - xaAirOptKbAnd(ca, cb)))
    ));
  } else {
    return xaAirOptKbMk(null, 0n, xaAirOptKbOr(nth(2n, a), nth(2n, b)), (
      (al_truthy(orP) && (!(la === null)) && (!(lb === null)) && (la >= 0n) && (lb >= 0n))
        ? ((la > lb) ? la : lb)
        : null
    ), null);
  }
}

/** Abstract result of a two-operand integer op over operands o0 and o1 (nil when not modelled). */
export function xaAirOptKbBinop(opstr: unknown, o0: unknown, o1: unknown, avM: unknown): unknown {
  const a = xaAirOptKbOpndBf(o0, avM);
  const b = xaAirOptKbOpndBf(o1, avM);
  const ca = xaAirOptKbConst(a);
  const cb = xaAirOptKbConst(b);
  if (((a === null) || (b === null))) {
    return null;
  } else if (al_equal(opstr, "l.and")) {
    if ((!(cb === null))) {
      return xaAirOptKbAndC(a, cb);
    } else if ((!(ca === null))) {
      return xaAirOptKbAndC(b, ca);
    } else {
      return xaAirOptKbAndVv(a, b);
    }
  } else if (al_equal(opstr, "l.shl")) {
    if ((cb === null)) {
      return xaAirOptKbShlVar(a, b);
    } else {
      return xaAirOptKbShlC(a, xaAirOptKbShcount(cb));
    }
  } else if (al_equal(opstr, "l.sar")) {
    if ((cb === null)) {
      return xaAirOptKbShiftVar(opstr, a);
    } else {
      return xaAirOptKbSarC(a, xaAirOptKbShcount(cb));
    }
  } else if (al_equal(opstr, "l.shr")) {
    if ((cb === null)) {
      return xaAirOptKbShiftVar(opstr, a);
    } else {
      return xaAirOptKbShrC(a, xaAirOptKbShcount(cb));
    }
  } else if (al_equal(opstr, "l.or")) {
    return xaAirOptKbOrxor(true, a, b);
  } else if (al_equal(opstr, "l.xor")) {
    return xaAirOptKbOrxor(null, a, b);
  } else if ((al_equal(opstr, "l.add") || al_equal(opstr, "l.sub") || al_equal(opstr, "l.mul"))) {
    return xaAirOptKbArith(opstr, a, b);
  } else {
    return null;
  }
}

/** Width in bits of a narrow integer type (b1 i8 i16 i32), else 0. */
export function xaAirOptKbWidth(ty: unknown): bigint {
  const s = ((ty === null) ? "" : al_str(ty));
  if (al_equal(s, "b1")) {
    return 1n;
  } else if (al_equal(s, "i8")) {
    return 8n;
  } else if (al_equal(s, "i16")) {
    return 16n;
  } else if (al_equal(s, "i32")) {
    return 32n;
  } else {
    return 0n;
  }
}

/** `(l.zext (type i64) x)` (or 1-arg `(l.zext x)`) is in `[0, 2^w - 1]` and `(l.sext ... x)` in `[-2^(w-1), 2^(w-1) - 1]`. */
export function xaAirOptKbExt(zextP: unknown, args: unknown, valtbl: unknown): unknown {
  const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
  const src = (al_truthy(hasTy) ? (pairp(tail(args)) ? nth(1n, args) : null) : (pairp(args) ? head(args) : null));
  const w = ((src === null) ? 0n : xaAirOptKbWidth(xaAirVOpType(src, valtbl)));
  if ((w === 0n)) {
    return null;
  } else if (al_truthy(zextP)) {
    return xaAirOptKbMk(null, 0n, (xaAirOptKbPow2(w) - 1n), 0n, (xaAirOptKbPow2(w) - 1n));
  } else {
    return xaAirOptKbMk(null, 0n, -1n, (0n - xaAirOptKbPow2(al_wrap((w - 1n)))), (xaAirOptKbPow2(al_wrap((w - 1n))) - 1n));
  }
}

/**
 * `(l.load (type i64) s (i 6))` reads the length word of string s: a constant for an `h.const` string whose byte
 * length slen-m records. `(l.load (type i64) v (i 3))` on a proven packed vector is non-negative (`[0, 2^50]`).
 */
export function xaAirOptKbLoad(args: unknown, slenM: unknown, valtbl: unknown): unknown {
  const ty = head(args);
  const base = nth(1n, args);
  const off = nth(2n, args);
  if ((al_eq(xaAirVOpTag(ty), sym("imm-type")) &&
    al_equal(al_str(xaAirVOpArg1(ty)), "i64") &&
    al_eq(xaAirVOpTag(base), sym("var")) &&
    al_equal(off, [sym("imm-i"), 6n]))) {
    const n = (slenM.get(xaAirVOpArg1(base)) ?? null);
    if ((n === null)) {
      return null;
    } else {
      return xaAirOptKbK(n);
    }
  } else if ((al_eq(xaAirVOpTag(ty), sym("imm-type")) &&
    al_equal(al_str(xaAirVOpArg1(ty)), "i64") &&
    al_eq(xaAirVOpTag(base), sym("var")) &&
    al_equal(off, [sym("imm-i"), 3n]) &&
    al_truthy(xaAirOptLicmPvecKindP(xaAirVValFacts(xaAirVOpArg1(base), valtbl))))) {
    return xaAirOptKbMk(null, 0n, 2251799813685247n, 0n, 1125899906842624n);
  } else {
    return null;
  }
}

/** Abstract value of a `val` constant's word: a fixnum n is n << 3 and nil is 7. */
export function xaAirOptKbHconst(args: unknown): unknown {
  const a0 = head(args);
  if ((al_eq(xaAirVOpTag(a0), sym("imm-i")) &&
    numberp(xaAirVOpArg1(a0)) &&
    (!f64p(xaAirVOpArg1(a0))) &&
    al_truthy(xaAirLFixnumFits(xaAirVOpArg1(a0))))) {
    return xaAirOptKbK(xaAirOptKbWrap((8n * xaAirVOpArg1(a0))));
  } else if (al_eq(xaAirVOpTag(a0), sym("imm-nil"))) {
    return xaAirOptKbK(7n);
  } else {
    return null;
  }
}

/** Negate a comparison opcode for false-arm `l.select` range refinement. */
// local
function xaAirOptKbNegCmp(op: unknown): unknown {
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

/** Flip a comparison opcode when normalizing `k op x` to `x op' k`. */
// local
function xaAirOptKbFlipCmp(op: unknown): unknown {
  if (al_equal(op, "l.lt")) {
    return "l.gt";
  } else if (al_equal(op, "l.gt")) {
    return "l.lt";
  } else if (al_equal(op, "l.le")) {
    return "l.ge";
  } else if (al_equal(op, "l.ge")) {
    return "l.le";
  } else if (al_equal(op, "l.ult")) {
    return "l.ugt";
  } else if (al_equal(op, "l.ugt")) {
    return "l.ult";
  } else if (al_equal(op, "l.ule")) {
    return "l.uge";
  } else if (al_equal(op, "l.uge")) {
    return "l.ule";
  } else if (al_equal(op, "l.eq")) {
    return "l.eq";
  } else if (al_equal(op, "l.ne")) {
    return "l.ne";
  } else {
    return "";
  }
}

/** Tighten signed interval `(lo . hi)` under `x op k` (unsigned ops tighten when both `lo >= 0` and `k >= 0`). */
// local
function xaAirOptKbRefRng(op: unknown, lo: unknown, hi: unknown, k: unknown): unknown {
  const uok = (al_bool((lo >= 0n)) && al_bool((k >= 0n)));
  const lo1 = ((al_equal(op, "l.ge") || (al_truthy(uok) && al_equal(op, "l.uge")) || al_equal(op, "l.eq")) ? ((k > lo) ? k : lo) : ((al_equal(op, "l.gt") || (al_truthy(uok) && al_equal(op, "l.ugt"))) ? (((k + 1n) > lo) ? (k + 1n) : lo) : ((al_equal(op, "l.ne") && (lo === k)) ? (lo + 1n) : lo)));
  const hi1 = ((al_equal(op, "l.le") || (al_truthy(uok) && al_equal(op, "l.ule")) || al_equal(op, "l.eq")) ? ((k < hi) ? k : hi) : ((al_equal(op, "l.lt") || (al_truthy(uok) && al_equal(op, "l.ult"))) ? (((k - 1n) < hi) ? (k - 1n) : hi) : ((al_equal(op, "l.ne") && (hi === k)) ? (hi - 1n) : hi)));
  return cons(lo1, hi1);
}

/** Build refined abstract value from original `x-av` and tightened interval `(lo . hi)`, or `'empty` when empty. */
// local
function xaAirOptKbMkRef(xAv: unknown, lo: unknown, hi: unknown): unknown {
  if ((lo > hi)) {
    return sym("empty");
  } else if ((lo === hi)) {
    return xaAirOptKbK(lo);
  } else {
    return xaAirOptKbMk(null, 0n, xaAirOptKbM(xAv), lo, hi);
  }
}

/** Extract `(list x true-av false-av)` refining `x`'s known interval under comparison `cond-op`, else nil. */
// local
function xaAirOptKbCondRef(condOp: unknown, avM: unknown, valtbl: unknown, blocks: unknown): unknown {
  const cd = (
    ((!(blocks === null)) && al_eq(xaAirVOpTag(condOp), sym("var")))
      ? xaAirOptKbDefOf(condOp, valtbl, blocks)
      : null
  );
  if ((cd === null)) {
    return null;
  } else {
    const cop = head(cd);
    const cas = xaAirInstArgs(tail(cd));
    if ((!(xaListLen(cas) === 2n))) {
      return null;
    } else {
      const a0 = nth(0n, cas);
      const a1 = nth(1n, cas);
      const v0 = al_eq(xaAirVOpTag(a0), sym("var"));
      const i1 = al_eq(xaAirVOpTag(a1), sym("imm-i"));
      const i0 = al_eq(xaAirVOpTag(a0), sym("imm-i"));
      const v1 = al_eq(xaAirVOpTag(a1), sym("var"));
      const x = ((al_truthy(v0) && al_truthy(i1)) ? xaAirVOpArg1(a0) : ((al_truthy(i0) && al_truthy(v1)) ? xaAirVOpArg1(a1) : null));
      const k0 = ((al_truthy(v0) && al_truthy(i1)) ? xaAirVOpArg1(a1) : ((al_truthy(i0) && al_truthy(v1)) ? xaAirVOpArg1(a0) : null));
      const k = ((numberp(k0) && (!f64p(k0))) ? xaAirOptKbWrap(k0) : null);
      const nop = (al_truthy(v0) ? cop : xaAirOptKbFlipCmp(cop));
      const x64 = (al_bool((!(x === null))) && al_equal(al_str(xaAirVValType(x, valtbl)), "i64"));
      const xav = (al_truthy(x64) ? xaAirOptKbWord([sym("var"), x], avM, valtbl) : null);
      const lo = ((xav === null) ? null : xaAirOptKbLo(xav));
      const hi = ((xav === null) ? null : xaAirOptKbHi(xav));
      if ((al_truthy(x64) &&
        (!(k === null)) &&
        (al_equal(nop, "l.ule") ||
          al_equal(nop, "l.ult") ||
          al_equal(nop, "l.ugt") ||
          al_equal(nop, "l.uge")) &&
        (k >= 0n) &&
        (k < 4611686018427387904n) &&
        al_truthy((() => {
          const dd = xaAirOptKbDefOf([sym("var"), x], valtbl, blocks);
          return (
            pairp(dd)
              ? (
                al_equal(head(dd), "l.sub")
                  ? (() => {
                    const dds = xaAirInstDsts(tail(dd));
                    const das = xaAirInstArgs(tail(dd));
                    return (
                      pairp(dds)
                        ? (
                          al_equal(al_str(xaAirVParamType(head(dds))), "i64")
                            ? (
                              (xaListLen(das) === 2n)
                                ? (
                                  al_eq(xaAirVOpTag(nth(0n, das)), sym("var"))
                                    ? (
                                      al_equal(al_str(xaAirVValType(xaAirVOpArg1(nth(0n, das)), valtbl)), "i64")
                                        ? (
                                          al_eq(xaAirVOpTag(nth(1n, das)), sym("imm-i"))
                                            ? (() => {
                                              const a0_2 = xaAirVOpArg1(nth(1n, das));
                                              return (
                                                numberp(a0_2)
                                                  ? (
                                                    (!f64p(a0_2))
                                                      ? (() => {
                                                        const a = xaAirOptKbWrap(a0_2);
                                                        return (al_bool((a >= -4611686018427387904n)) && al_bool((a <= 4611686018427387904n)));
                                                      })()
                                                      : null
                                                  )
                                                  : null
                                              );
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
                    );
                  })()
                  : null
              )
              : null
          );
        })()))) {
        const das = xaAirInstArgs(tail(xaAirOptKbDefOf([sym("var"), x], valtbl, blocks)));
        const bx = xaAirVOpArg1(nth(0n, das));
        const a = xaAirOptKbWrap(xaAirVOpArg1(nth(1n, das)));
        const bav = xaAirOptKbWord([sym("var"), bx], avM, valtbl);
        const blo = ((bav === null) ? null : xaAirOptKbLo(bav));
        const bhi = ((bav === null) ? null : xaAirOptKbHi(bav));
        const inT = (al_equal(nop, "l.ule") || al_equal(nop, "l.ult"));
        const hir = ((al_equal(nop, "l.ule") || al_equal(nop, "l.ugt")) ? (a + k) : ((a + k) - 1n));
        if (((blo === null) || (bhi === null) || (hir < a))) {
          return null;
        } else {
          const rav = xaAirOptKbMkRef(bav, ((a > blo) ? a : blo), ((hir < bhi) ? hir : bhi));
          if (al_truthy(inT)) {
            return [bx, rav, bav];
          } else {
            return [bx, bav, rav];
          }
        }
      } else if (((!al_truthy(x64)) ||
        (k === null) ||
        (lo === null) ||
        (hi === null) ||
        al_equal(xaAirOptKbNegCmp(nop), ""))) {
        return null;
      } else {
        const rt = xaAirOptKbRefRng(nop, lo, hi, k);
        const rf = xaAirOptKbRefRng(xaAirOptKbNegCmp(nop), lo, hi, k);
        return [x, xaAirOptKbMkRef(xav, head(rt), tail(rt)), xaAirOptKbMkRef(xav, head(rf), tail(rf))];
      }
    }
  }
}

/** True when `y` is `(l.and (l.shl z 3) (* m 8))` and `x` is `(l.and z m)` with `0 < m <= 2^50`, proving `y == x << 3`. */
// local
function xaAirOptKbShl3AliasP(y: unknown, x: unknown, valtbl: unknown, blocks: unknown): unknown {
  const dx = xaAirOptKbDefOf([sym("var"), x], valtbl, blocks);
  const dy = xaAirOptKbDefOf([sym("var"), y], valtbl, blocks);
  if ((!(pairp(dx) && pairp(dy) && al_equal(head(dx), "l.and") && al_equal(head(dy), "l.and")))) {
    return null;
  } else {
    const ax = xaAirInstArgs(tail(dx));
    const ay = xaAirInstArgs(tail(dy));
    const zx = ((xaListLen(ax) === 2n) ? nth(0n, ax) : null);
    const mx = ((xaListLen(ax) === 2n) ? nth(1n, ax) : null);
    const sy = ((xaListLen(ay) === 2n) ? nth(0n, ay) : null);
    const my = ((xaListLen(ay) === 2n) ? nth(1n, ay) : null);
    const ds = (
      ((!(sy === null)) && al_eq(xaAirVOpTag(sy), sym("var")))
        ? xaAirOptKbDefOf(sy, valtbl, blocks)
        : null
    );
    const as = ((pairp(ds) && al_equal(head(ds), "l.shl")) ? xaAirInstArgs(tail(ds)) : null);
    return (
      al_bool((!(as === null))) &&
      (
        al_bool((xaListLen(as) === 2n)) &&
        (
          al_equal(nth(0n, as), zx) &&
          (
            al_equal(nth(1n, as), [sym("imm-i"), 3n]) &&
            (
              al_eq(xaAirVOpTag(mx), sym("imm-i")) &&
              (
                al_eq(xaAirVOpTag(my), sym("imm-i")) &&
                (
                  numberp(xaAirVOpArg1(mx)) &&
                  (
                    al_bool((!f64p(xaAirVOpArg1(mx)))) &&
                    (
                      al_bool((xaAirVOpArg1(mx) > 0n)) &&
                      (
                        al_bool((xaAirVOpArg1(mx) <= 1125899906842624n)) &&
                        al_equal(xaAirVOpArg1(my), (xaAirVOpArg1(mx) * 8n))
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

/** Non-recursive 1-step unwrapper for `xa-air-opt-kb-sel-arm` (keeps Stage-0 tail-rec discipline across `l.fix.word`/`l.shl`/`l.add`). */
// local
function xaAirOptKbSelLeaf(armOp: unknown, x: unknown, xRef: unknown, avM: unknown, foldM: unknown, valtbl: unknown, blocks: unknown, depth: bigint): unknown {
  if (al_eq(xRef, sym("empty"))) {
    return sym("empty");
  } else if ((!(al_eq(xaAirVOpTag(armOp), sym("var"))))) {
    return xaAirOptKbWord(armOp, avM, valtbl);
  } else if (al_equal(xaAirVOpArg1(armOp), x)) {
    return xRef;
  } else if (al_truthy(xaAirOptKbShl3AliasP(xaAirVOpArg1(armOp), x, valtbl, blocks))) {
    return xaAirOptKbShlC(xRef, 3n);
  } else {
    return xaAirOptKbSelArm(armOp, x, xRef, avM, foldM, valtbl, blocks, depth);
  }
}

/**
 * Evaluate one `l.select` arm `arm-op` under refined `x -> x-ref`, looking through `l.fix.word`, `l.val.bits`, `l.shl`,
 * `l.add`/`l.sub` of imm, shifted-mask aliases, and nested `l.select` up to `depth`.
 */
// local
function xaAirOptKbSelArm(armOp: unknown, x: unknown, xRef: unknown, avM: unknown, foldM: unknown, valtbl: unknown, blocks: unknown, depth: bigint): unknown {
  if (al_eq(xRef, sym("empty"))) {
    return sym("empty");
  } else if ((!(al_eq(xaAirVOpTag(armOp), sym("var"))))) {
    return xaAirOptKbWord(armOp, avM, valtbl);
  } else if (al_equal(xaAirVOpArg1(armOp), x)) {
    return xRef;
  } else if (al_truthy(xaAirOptKbShl3AliasP(xaAirVOpArg1(armOp), x, valtbl, blocks))) {
    return xaAirOptKbShlC(xRef, 3n);
  } else {
    const yd = xaAirOptKbDefOf(armOp, valtbl, blocks);
    const aty = al_str(xaAirVValType(xaAirVOpArg1(armOp), valtbl));
    if ((yd === null)) {
      return xaAirOptKbWord(armOp, avM, valtbl);
    } else {
      const yop = head(yd);
      const yas = xaAirInstArgs(tail(yd));
      if (((depth > 0n) && al_equal(yop, "l.fix.word") && (xaListLen(yas) === 1n))) {
        const a0 = xaAirOptKbSelLeaf(nth(0n, yas), x, xRef, avM, foldM, valtbl, blocks, al_wrap((depth - 1n)));
        if (((a0 === null) || al_eq(a0, sym("empty")))) {
          return a0;
        } else {
          return xaAirOptKbAndC(a0, -8n);
        }
      } else if (((depth > 0n) && al_equal(yop, "l.val.bits") && (xaListLen(yas) === 1n))) {
        return xaAirOptKbSelArm(nth(0n, yas), x, xRef, avM, foldM, valtbl, blocks, al_wrap((depth - 1n)));
      } else if (((depth > 0n) &&
        al_equal(aty, "i64") &&
        al_equal(yop, "l.shl") &&
        (xaListLen(yas) === 2n) &&
        al_eq(xaAirVOpTag(nth(1n, yas)), sym("imm-i")) &&
        numberp(xaAirVOpArg1(nth(1n, yas))) &&
        (!(f64p(xaAirVOpArg1(nth(1n, yas))))) &&
        (xaAirVOpArg1(nth(1n, yas)) >= 0n) &&
        (xaAirVOpArg1(nth(1n, yas)) <= 3n))) {
        const a0 = xaAirOptKbSelLeaf(nth(0n, yas), x, xRef, avM, foldM, valtbl, blocks, al_wrap((depth - 1n)));
        if (((a0 === null) || al_eq(a0, sym("empty")))) {
          return a0;
        } else {
          return xaAirOptKbShlC(a0, xaAirVOpArg1(nth(1n, yas)));
        }
      } else if (((depth > 0n) &&
        al_equal(aty, "i64") &&
        (al_equal(yop, "l.add") || al_equal(yop, "l.sub")) &&
        (xaListLen(yas) === 2n) &&
        (al_eq(xaAirVOpTag(nth(1n, yas)), sym("imm-i")) ||
          (al_equal(yop, "l.add") && al_eq(xaAirVOpTag(nth(0n, yas)), sym("imm-i")))))) {
        const v0 = (al_eq(xaAirVOpTag(nth(1n, yas)), sym("imm-i")) ? nth(0n, yas) : nth(1n, yas));
        const a0 = xaAirOptKbSelLeaf(v0, x, xRef, avM, foldM, valtbl, blocks, al_wrap((depth - 1n)));
        const am1 = (
          (al_eq(xaAirVOpTag(v0), sym("var")) && (!(a0 === null)) && (!(al_eq(a0, sym("empty")))))
            ? mapPut(avM, xaAirVOpArg1(v0), a0)
            : mapPut(avM, x, xRef)
        );
        return xaAirOptKbBinop(yop, nth(0n, yas), nth(1n, yas), am1);
      } else if (((depth > 0n) &&
        (al_equal(aty, "i64") || al_equal(aty, "val")) &&
        al_equal(yop, "l.select") &&
        (xaListLen(yas) === 3n))) {
        return xaAirOptKbSelRefine(yas, mapPut(avM, x, xRef), foldM, valtbl, blocks, al_wrap((depth - 1n)));
      } else {
        return xaAirOptKbWord(armOp, avM, valtbl);
      }
    }
  }
}

/** Condition-refined abstract transfer for `(l.select cond t-op f-op)`. */
// local
function xaAirOptKbSelRefine(args: unknown, avM: unknown, foldM: unknown, valtbl: unknown, blocks: unknown, depth: bigint): unknown {
  const cr = xaAirOptKbCondRef(head(args), avM, valtbl, blocks);
  if ((cr === null)) {
    return xaAirOptKbJoin(xaAirOptKbWord(nth(1n, args), avM, valtbl), xaAirOptKbWord(nth(2n, args), avM, valtbl));
  } else {
    const ta = xaAirOptKbSelArm(nth(1n, args), nth(0n, cr), nth(1n, cr), avM, foldM, valtbl, blocks, depth);
    const fa = xaAirOptKbSelArm(nth(2n, args), nth(0n, cr), nth(2n, cr), avM, foldM, valtbl, blocks, depth);
    if (al_eq(ta, sym("empty"))) {
      return fa;
    } else if (al_eq(fa, sym("empty"))) {
      return ta;
    } else {
      return xaAirOptKbJoin(ta, fa);
    }
  }
}

/**
 * Abstract value of the single destination of instruction op/args (nil when unknown): integer ops, the free
 * re-tags `l.val.bits` (same bits) and `l.fix.word` (bits AND -8), `h.refine`, condition-refined `l.select` and constants.
 */
export function xaAirOptKbXferEx(opstr: unknown, args: unknown, avM: unknown, foldM: unknown, slenM: unknown, valtbl: unknown, blocks: unknown): unknown {
  if ((pairp(args) && pairp(tail(args)) && al_truthy(xaAirOptLBinOpP(opstr)))) {
    return xaAirOptKbBinop(opstr, head(args), nth(1n, args), avM);
  } else if (al_equal(opstr, "l.val.bits")) {
    return xaAirOptKbWord(head(args), avM, valtbl);
  } else if (al_equal(opstr, "l.fix.word")) {
    const f = xaAirOptKbOpndBf(head(args), avM);
    if ((f === null)) {
      return null;
    } else {
      return xaAirOptKbAndC(f, -8n);
    }
  } else if (al_equal(opstr, "h.refine")) {
    return xaAirOptKbWord(head(args), avM, valtbl);
  } else if (al_equal(opstr, "h.const")) {
    return xaAirOptKbHconst(args);
  } else if (al_equal(opstr, "l.rotr32")) {
    const ca = (pairp(args) ? xaAirOptKbConst(xaAirOptKbOpnd(head(args), avM)) : null);
    const cb = (
      (pairp(args) && pairp(tail(args)))
        ? xaAirOptKbConst(xaAirOptKbOpnd(nth(1n, args), avM))
        : null
    );
    if (((!(ca === null)) && (!(cb === null)))) {
      const u = xaAirOptKbAnd(ca, 4294967295n);
      const r = (xaAirOptKbShcount(cb) & 31n);
      return xaAirOptKbK((
        (r === 0n)
          ? u
          : xaAirOptKbAnd(xaAirOptKbOr(xaAirOptKbShr(u, r), xaAirOptKbShl(u, al_wrap((32n - r)))), 4294967295n)
      ));
    } else {
      return xaAirOptKbMk(null, 0n, 4294967295n, 0n, 4294967295n);
    }
  } else if (al_equal(opstr, "l.zext")) {
    return xaAirOptKbExt(true, args, valtbl);
  } else if (al_equal(opstr, "l.sext")) {
    return xaAirOptKbExt(null, args, valtbl);
  } else if (al_equal(opstr, "l.load")) {
    return xaAirOptKbLoad(args, slenM, valtbl);
  } else if ((al_equal(opstr, "call.rt") && pairp(args))) {
    const rtn = xaAirVCalleeName(args);
    if (al_equal(rtn, "rt_b_i32_vec_ref")) {
      return xaAirOptKbMk(null, 0n, -8n, -17179869184n, 17179869176n);
    } else if ((al_equal(rtn, "rt_b_u8_vec_ref") || al_equal(rtn, "rt_ffi_read_u8"))) {
      return xaAirOptKbMk(null, 0n, 2040n, 0n, 2040n);
    } else {
      return null;
    }
  } else if ((al_equal(opstr, "l.select") && pairp(args) && pairp(tail(args)) && pairp(tail(tail(args))))) {
    const cv = (
      al_eq(xaAirVOpTag(head(args)), sym("var"))
        ? (foldM.get(xaAirVOpArg1(head(args))) ?? null)
        : null
    );
    if (al_eq(cv, sym("true"))) {
      return xaAirOptKbWord(nth(1n, args), avM, valtbl);
    } else if (al_eq(cv, sym("false"))) {
      return xaAirOptKbWord(nth(2n, args), avM, valtbl);
    } else {
      return xaAirOptKbSelRefine(args, avM, foldM, valtbl, blocks, 5n);
    }
  } else {
    return null;
  }
}

/** 6-arg compatibility wrapper for `xa-air-opt-kb-xfer-ex` without cross-block `l.select` condition lookup. */
export function xaAirOptKbXfer(opstr: unknown, args: unknown, avM: unknown, foldM: unknown, slenM: unknown, valtbl: unknown): unknown {
  return xaAirOptKbXferEx(opstr, args, avM, foldM, slenM, valtbl, null);
}

/** Signed `a < b` (or-eq: `a <= b`) decided by the bounds: 'true, 'false or nil. */
export function xaAirOptKbCmpLt(a: unknown, b: unknown, orEq: unknown): unknown {
  const la = xaAirOptKbLo(a);
  const ha = xaAirOptKbHi(a);
  const lb = xaAirOptKbLo(b);
  const hb = xaAirOptKbHi(b);
  if (((!(ha === null)) &&
    (!(lb === null)) &&
    al_truthy((al_truthy(orEq) ? al_bool((ha <= lb)) : al_bool((ha < lb)))))) {
    return sym("true");
  } else if (((!(la === null)) &&
    (!(hb === null)) &&
    al_truthy((al_truthy(orEq) ? al_bool((la > hb)) : al_bool((la >= hb)))))) {
    return sym("false");
  } else {
    return null;
  }
}

/**
 * Unsigned `a <u b` (or-eq: `<=u`): the signed test when both words are non-negative, and by sign when exactly one
 * is known negative, a negative word being at least 2^63 unsigned.
 */
export function xaAirOptKbCmpUlt(a: unknown, b: unknown, orEq: unknown): unknown {
  const la = xaAirOptKbLo(a);
  const ha = xaAirOptKbHi(a);
  const lb = xaAirOptKbLo(b);
  const hb = xaAirOptKbHi(b);
  if (((!(la === null)) && (la >= 0n) && (!(lb === null)) && (lb >= 0n))) {
    return xaAirOptKbCmpLt(a, b, orEq);
  } else if (((!(ha === null)) && (ha < 0n) && (!(lb === null)) && (lb >= 0n))) {
    return sym("false");
  } else if (((!(la === null)) && (la >= 0n) && (!(hb === null)) && (hb < 0n))) {
    return sym("true");
  } else {
    return null;
  }
}

/** `a == b`: false for disjoint ranges or a constant with a bit the other side never sets, true for equal constants. */
export function xaAirOptKbCmpEq(a: unknown, b: unknown): unknown {
  const ca = xaAirOptKbConst(a);
  const cb = xaAirOptKbConst(b);
  const la = xaAirOptKbLo(a);
  const ha = xaAirOptKbHi(a);
  const lb = xaAirOptKbLo(b);
  const hb = xaAirOptKbHi(b);
  if (((!(ca === null)) && (!(cb === null)))) {
    if ((ca === cb)) {
      return sym("true");
    } else {
      return sym("false");
    }
  } else if (((!(ha === null)) && (!(lb === null)) && (ha < lb))) {
    return sym("false");
  } else if (((!(hb === null)) && (!(la === null)) && (hb < la))) {
    return sym("false");
  } else if (((!(ca === null)) && (!(al_truthy(xaAirOptKbSubP(ca, xaAirOptKbM(b))))))) {
    return sym("false");
  } else if (((!(cb === null)) && (!(al_truthy(xaAirOptKbSubP(cb, xaAirOptKbM(a))))))) {
    return sym("false");
  } else {
    return null;
  }
}

/** Static truth ('true or 'false) of the integer comparison `a opstr b` from its operands' values, else nil. */
export function xaAirOptKbCmp(opstr: unknown, a: unknown, b: unknown): unknown {
  if (((a === null) || (b === null))) {
    return null;
  } else if (al_equal(opstr, "l.lt")) {
    return xaAirOptKbCmpLt(a, b, null);
  } else if (al_equal(opstr, "l.le")) {
    return xaAirOptKbCmpLt(a, b, true);
  } else if (al_equal(opstr, "l.gt")) {
    return xaAirOptKbCmpLt(b, a, null);
  } else if (al_equal(opstr, "l.ge")) {
    return xaAirOptKbCmpLt(b, a, true);
  } else if (al_equal(opstr, "l.ult")) {
    return xaAirOptKbCmpUlt(a, b, null);
  } else if (al_equal(opstr, "l.ule")) {
    return xaAirOptKbCmpUlt(a, b, true);
  } else if (al_equal(opstr, "l.ugt")) {
    return xaAirOptKbCmpUlt(b, a, null);
  } else if (al_equal(opstr, "l.uge")) {
    return xaAirOptKbCmpUlt(b, a, true);
  } else if (al_equal(opstr, "l.eq")) {
    return xaAirOptKbCmpEq(a, b);
  } else if (al_equal(opstr, "l.ne")) {
    const r = xaAirOptKbCmpEq(a, b);
    if (al_eq(r, sym("true"))) {
      return sym("false");
    } else if (al_eq(r, sym("false"))) {
      return sym("true");
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Integer attribute `key` of an instruction attribute list, else nil. */
export function xaAirOptKbAttrInt(attrs: unknown, key: unknown): unknown {
  if ((!pairp(attrs))) {
    return null;
  } else if ((pairp(head(attrs)) &&
    al_equal(al_str(head(head(attrs))), key) &&
    pairp(tail(head(attrs))) &&
    numberp(nth(1n, head(attrs))) &&
    (!(f64p(nth(1n, head(attrs))))))) {
    return nth(1n, head(attrs));
  } else {
    return xaAirOptKbAttrInt(tail(attrs), key);
  }
}

/**
 * Marks the targets of the `blk-ref` / `sw-arm` operands of an `h.case` or `h.catch.enter` in spec-m: they are
 * entered without visible edge arguments, so their parameters stay unknown.
 */
export function xaAirOptKbMarkRefs(args: unknown, blkidx: unknown, specM: unknown): unknown {
  if ((args === null)) {
    return specM;
  } else {
    const a = head(args);
    const tag = xaAirVOpTag(a);
    const bref = (al_eq(tag, sym("blk-ref")) ? a : (al_eq(tag, sym("sw-arm")) ? nth(2n, a) : null));
    const bid = (
      (pairp(bref) && al_eq(head(bref), sym("blk-ref")))
        ? (blkidx.get(xaAirVOpArg1(bref)) ?? null)
        : null
    );
    return xaAirOptKbMarkRefs(tail(args), blkidx, ((bid === null) ? specM : mapPut(specM, bid, true)));
  }
}

/**
 * True for the integer ops whose result the rewriter may replace: and/or/xor/add/sub/mul, shifts, extensions and
 * loads.
 */
export function xaAirOptKbIntOpP(opstr: unknown): unknown {
  return al_or(
    xaAirOptLBinOpP(opstr),
    () => (al_equal(opstr, "l.load") || (al_equal(opstr, "l.zext") || al_equal(opstr, "l.sext")))
  );
}

/** True when ins already is the strength-reduction constant form `(l.add (imm-i c) (imm-i 0))`. */
export function xaAirOptKbConstFormP(ins: unknown, c: unknown): unknown {
  const args = xaAirInstArgs(ins);
  return (
    al_equal(al_str(xaAirInstOp(ins)), "l.add")
      ? (
        pairp(args)
          ? (
            pairp(tail(args))
              ? (
                al_truthy(xaAirOptLicmSinkImmIsP(head(args), c))
                  ? xaAirOptLicmSinkImmIsP(nth(1n, args), 0n)
                  : null
              )
              : null
          )
          : null
      )
      : null
  );
}

/**
 * Operand that a chain link reads, as an SSA name: the non-constant operand of an `l.and` with a constant, the
 * shifted operand of a shift by a constant count, or the operand of a free re-tag; nil for any other instruction.
 */
export function xaAirOptKbLinkSrc(ins: unknown, avM: unknown): unknown {
  const op = xaAirInstOp(ins);
  const opstr = (stringp(op) ? op : al_str(op));
  const args = xaAirInstArgs(ins);
  const a = head(args);
  const b = (pairp(args) ? head(tail(args)) : null);
  const va = (al_eq(xaAirVOpTag(a), sym("var")) ? xaAirVOpArg1(a) : null);
  const vb = (al_eq(xaAirVOpTag(b), sym("var")) ? xaAirVOpArg1(b) : null);
  if ((al_equal(opstr, "l.val.bits") || al_equal(opstr, "l.fix.word"))) {
    return va;
  } else if ((b === null)) {
    return null;
  } else if (al_equal(opstr, "l.and")) {
    if (((!(va === null)) && (!(xaAirOptKbConst(xaAirOptKbOpnd(b, avM)) === null)))) {
      return va;
    } else if (((!(vb === null)) && (!(xaAirOptKbConst(xaAirOptKbOpnd(a, avM)) === null)))) {
      return vb;
    } else {
      return null;
    }
  } else if ((al_equal(opstr, "l.shl") || al_equal(opstr, "l.sar") || al_equal(opstr, "l.shr"))) {
    if (((!(va === null)) && (!(xaAirOptKbConst(xaAirOptKbOpnd(b, avM)) === null)))) {
      return va;
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/**
 * True when instruction ins, whose result has abstract value av, may be rewritten: a constant integer result not
 * yet in constant form, or a link reading a source at least two links back or masking nothing.
 */
export function xaAirOptKbCandP(ins: unknown, opstr: unknown, av: unknown, avM: unknown): unknown {
  const c = xaAirOptKbConst(av);
  if ((!al_truthy(xaAirOptKbIntOpP(opstr)))) {
    return null;
  } else if ((!(c === null))) {
    return (al_truthy(xaAirLFixnumFits(c)) ? al_bool((!(al_truthy(xaAirOptKbConstFormP(ins, c))))) : null);
  } else {
    const x = xaAirOptKbLinkSrc(ins, avM);
    const src = xaAirOptKbSrc(av);
    return (
      (!(x === null))
        ? (
          stringp(src)
            ? (
              (!(al_equal(src, x)))
                ? true
                : (
                  al_equal(opstr, "l.and")
                    ? xaAirOptKbSubP(xaAirOptKbM((avM.get(x) ?? null)), nth(2n, av))
                    : null
                )
            )
            : null
        )
        : null
    );
  }
}

/**
 * Walk step for an `l.*` instruction with one destination: a decided comparison enters fold-m, and an `i64` or
 * `val` result with a known abstract value enters av-m. Returns the new (av-m fold-m slen-m spec-m cand), or nil.
 */
export function xaAirOptKbStepL(ins: unknown, opstr: unknown, blocks: unknown, valtbl: unknown, avM: unknown, foldM: unknown, slenM: unknown, specM: unknown, cand: unknown): unknown {
  const dsts = xaAirInstDsts(ins);
  const args = xaAirInstArgs(ins);
  if (((dsts === null) || (!(tail(dsts) === null)))) {
    return null;
  } else {
    const dn = xaAirVDstName(head(dsts));
    const dty = al_str(xaAirVParamType(head(dsts)));
    if (al_equal(dty, "b1")) {
      if ((pairp(args) && pairp(tail(args)) && al_truthy(xaAirOptLCmpOpP(opstr)))) {
        const tv = xaAirOptKbCmp(opstr, xaAirOptKbWord(head(args), avM, valtbl), xaAirOptKbWord(nth(1n, args), avM, valtbl));
        if ((tv === null)) {
          return null;
        } else {
          return [avM, mapPut(foldM, dn, tv), slenM, specM, true];
        }
      } else {
        return null;
      }
    } else if ((al_equal(dty, "i64") || al_equal(dty, "val"))) {
      if (al_truthy(xaAirOptR2HoistedVarP(dn))) {
        return null;
      } else {
        const av = xaAirOptKbXferEx(opstr, args, avM, foldM, slenM, valtbl, blocks);
        if ((av === null)) {
          return null;
        } else {
          return [
            mapPut(avM, dn, av),
            foldM,
            slenM,
            specM,
            (al_truthy(cand) ? cand : xaAirOptKbCandP(ins, opstr, av, avM))
          ];
        }
      }
    } else {
      return null;
    }
  }
}

/**
 * Walk step for an `h.*` instruction: `h.case` / `h.catch.enter` targets enter spec-m, an `h.const` string its
 * length into slen-m, and `h.const` / `h.refine` words into av-m. Returns the new state list, or nil.
 */
export function xaAirOptKbStepH(ins: unknown, opstr: unknown, blkidx: unknown, valtbl: unknown, avM: unknown, foldM: unknown, slenM: unknown, specM: unknown, cand: unknown): unknown {
  if ((al_equal(opstr, "h.case") || al_equal(opstr, "h.catch.enter"))) {
    return [avM, foldM, slenM, xaAirOptKbMarkRefs(xaAirInstArgs(ins), blkidx, specM), cand];
  } else if ((!(al_equal(opstr, "h.const") || al_equal(opstr, "h.refine")))) {
    return null;
  } else {
    const dsts = xaAirInstDsts(ins);
    const dn = ((pairp(dsts) && (tail(dsts) === null)) ? xaAirVDstName(head(dsts)) : null);
    const sl = (
      ((!(dn === null)) && al_equal(opstr, "h.const"))
        ? xaAirOptKbAttrInt(xaAirInstAttrs(ins), "slen")
        : null
    );
    const av = ((dn === null) ? null : xaAirOptKbXfer(opstr, xaAirInstArgs(ins), avM, foldM, slenM, valtbl));
    if (((sl === null) && (av === null))) {
      return null;
    } else {
      return [
        ((av === null) ? avM : mapPut(avM, dn, av)),
        foldM,
        ((sl === null) ? slenM : mapPut(slenM, dn, sl)),
        specM,
        cand
      ];
    }
  }
}

/**
 * Abstract interpretation of insts[i..n), threading (av-m fold-m slen-m spec-m cand); cand records that some
 * rewrite may apply. Returns that list.
 */
export function xaAirOptKbInsts(insts: readonly unknown[], i: bigint, n: bigint, blocks: unknown, blkidx: unknown, valtbl: unknown, avM: unknown, foldM: unknown, slenM: unknown, specM: unknown, cand: unknown): unknown {
  if ((i >= n)) {
    return [avM, foldM, slenM, specM, cand];
  } else {
    const ins = al_vec_ref(insts, i);
    const op = xaAirInstOp(ins);
    const opstr = (stringp(op) ? op : al_str(op));
    const c0 = ((al_len(opstr) >= 4n) ? al_at(opstr, 0n) : 0n);
    const r = ((c0 === 108n) ? xaAirOptKbStepL(ins, opstr, blocks, valtbl, avM, foldM, slenM, specM, cand) : ((c0 === 104n) ? xaAirOptKbStepH(ins, opstr, blkidx, valtbl, avM, foldM, slenM, specM, cand) : (((c0 === 99n) && al_equal(opstr, "call.rt")) ? xaAirOptKbStepL(ins, opstr, blocks, valtbl, avM, foldM, slenM, specM, cand) : null)));
    if ((r === null)) {
      return xaAirOptKbInsts(insts, al_wrap((i + 1n)), n, blocks, blkidx, valtbl, avM, foldM, slenM, specM, cand);
    } else {
      return xaAirOptKbInsts(insts, al_wrap((i + 1n)), n, blocks, blkidx, valtbl, head(r), nth(1n, r), nth(2n, r), nth(3n, r), head(tail(tail(tail(tail(r))))));
    }
  }
}

/** Abstract values of a list of edge arguments, or the symbol `top` when none is known. */
export function xaAirOptKbArgAvs(args: unknown, avM: unknown, valtbl: unknown, acc: unknown, any: unknown): unknown {
  if ((args === null)) {
    if (al_truthy(any)) {
      return reverse(acc);
    } else {
      return sym("top");
    }
  } else {
    const av = xaAirOptKbWord(head(args), avM, valtbl);
    return xaAirOptKbArgAvs(tail(args), avM, valtbl, cons(av, acc), (al_truthy(any) ? any : al_bool((!(av === null)))));
  }
}

/**
 * Records one forward edge `bref` (a `blk-ref`) leaving the block of RPO rank r: the target's pend-m entry gains the
 * edge's argument values. Back edges (to a rank at or before r) add nothing; their targets' parameters are unknown.
 */
export function xaAirOptKbEdge(bref: unknown, r: unknown, rn: unknown, blkidx: unknown, avM: unknown, valtbl: unknown, pendM: unknown): unknown {
  const s = (
    (pairp(bref) && al_eq(head(bref), sym("blk-ref")))
      ? (blkidx.get(xaAirVOpArg1(bref)) ?? null)
      : null
  );
  if ((s === null)) {
    return pendM;
  } else {
    const rs = xaAirOptRnGet(rn, s);
    if (((rs === null) || (rs <= r))) {
      return pendM;
    } else {
      const args = xaAirVOpArg2(bref);
      return mapPut(pendM, s, cons(
        ((args === null) ? null : xaAirOptKbArgAvs(args, avM, valtbl, null, null)),
        (pendM.get(s) ?? null)
      ));
    }
  }
}

/** Records every `blk-ref` and `sw-arm` target among terminator operands as a live edge. */
export function xaAirOptKbEdgesAll(args: unknown, r: unknown, rn: unknown, blkidx: unknown, avM: unknown, valtbl: unknown, pendM: unknown): unknown {
  if ((args === null)) {
    return pendM;
  } else {
    const a = head(args);
    const tag = xaAirVOpTag(a);
    const bref = (al_eq(tag, sym("blk-ref")) ? a : (al_eq(tag, sym("sw-arm")) ? nth(2n, a) : null));
    return xaAirOptKbEdgesAll(tail(args), r, rn, blkidx, avM, valtbl, ((bref === null) ? pendM : xaAirOptKbEdge(bref, r, rn, blkidx, avM, valtbl, pendM)));
  }
}

/** Records the live out-edges of a terminator: a `br` on a decided condition keeps only its taken edge. */
export function xaAirOptKbEdges(term: unknown, r: unknown, rn: unknown, blkidx: unknown, avM: unknown, foldM: unknown, valtbl: unknown, pendM: unknown): unknown {
  const args = ((term === null) ? null : xaAirTermArgs(term));
  const cv = (
    ((!(term === null)) &&
      al_equal(al_str(xaAirTermOp(term)), "br") &&
      al_eq(xaAirVOpTag(head(args)), sym("var")))
      ? (foldM.get(xaAirVOpArg1(head(args))) ?? null)
      : null
  );
  if (al_eq(cv, sym("true"))) {
    return xaAirOptKbEdge(nth(1n, args), r, rn, blkidx, avM, valtbl, pendM);
  } else if (al_eq(cv, sym("false"))) {
    return xaAirOptKbEdge(nth(2n, args), r, rn, blkidx, avM, valtbl, pendM);
  } else {
    return xaAirOptKbEdgesAll(args, r, rn, blkidx, avM, valtbl, pendM);
  }
}

/** True when some edge record is `top` (every argument unknown). */
export function xaAirOptKbAnyTopP(edges: unknown): unknown {
  if ((edges === null)) {
    return null;
  } else if (al_eq(head(edges), sym("top"))) {
    return true;
  } else {
    return xaAirOptKbAnyTopP(tail(edges));
  }
}

/** Join of the head elements of the edge argument lists (nil when there is no edge). */
export function xaAirOptKbJoinHeads(edges: unknown, acc: unknown): unknown {
  if ((edges === null)) {
    return acc;
  } else if ((acc === null)) {
    return null;
  } else {
    return xaAirOptKbJoinHeads(tail(edges), xaAirOptKbJoin(acc, head(head(edges))));
  }
}

/** Extract `(lo . hi)` from a `(range lo hi)` fact on a parameter, or nil. */
export function xaAirOptKbParamRng(fs: unknown): unknown {
  if ((fs === null)) {
    return null;
  } else if ((pairp(head(fs)) &&
    al_equal(al_str(head(head(fs))), "range") &&
    pairp(tail(head(fs))) &&
    pairp(tail(tail(head(fs)))) &&
    numberp(nth(1n, head(fs))) &&
    (!(f64p(nth(1n, head(fs))))) &&
    numberp(nth(2n, head(fs))) &&
    (!(f64p(nth(2n, head(fs))))) &&
    (nth(1n, head(fs)) <= nth(2n, head(fs))))) {
    return cons(nth(1n, head(fs)), nth(2n, head(fs)));
  } else {
    return xaAirOptKbParamRng(tail(fs));
  }
}

/**
 * Abstract values of a block's parameters: the join of the live incoming edges' arguments, or for blocks with
 * unknown inputs (edges nil) the declared facts (`fix` on a `val` clears the tag bits; `range` narrows [lo, hi]).
 */
export function xaAirOptKbParams(params: unknown, edges: unknown, avM: unknown): unknown {
  if ((params === null)) {
    return avM;
  } else {
    const p = head(params);
    const j = ((edges === null) ? null : xaAirOptKbJoinHeads(tail(edges), head(head(edges))));
    const fs = xaAirVParamFacts(p);
    const av = ((!(j === null)) ? j : ((al_equal(al_str(xaAirVParamType(p)), "val") && al_truthy(xaAirVHasFactP(fs, "fix"))) ? (() => {
      const rg = xaAirOptKbParamRng(fs);
      if (((!(rg === null)) &&
        ((head(rg) * 8n) >= -9223372036854775808n) &&
        ((tail(rg) * 8n) <= 9223372036854775807n))) {
        const lo8 = (head(rg) * 8n);
        const hi8 = (tail(rg) * 8n);
        return xaAirOptKbMk(null, 0n, ((lo8 >= 0n) ? 9223372036854775800n : -8n), lo8, hi8);
      } else {
        return [null, 0n, -8n, null, null];
      }
    })() : null));
    return xaAirOptKbParams(tail(params), ((edges === null) ? null : xaAirOptParStripIdx(edges, null)), ((av === null) ? avM : mapPut(avM, xaAirVParamName(p), av)));
  }
}

/**
 * Marks every target of a terminator operand (`blk-ref` or `sw-arm`) at or before RPO rank r as a back-edge
 * target in back-m.
 */
export function xaAirOptKbBackArgs(args: unknown, r: unknown, rn: unknown, blkidx: unknown, backM: unknown): unknown {
  if ((args === null)) {
    return backM;
  } else {
    const a = head(args);
    const tag = xaAirVOpTag(a);
    const bref = (al_eq(tag, sym("blk-ref")) ? a : (al_eq(tag, sym("sw-arm")) ? nth(2n, a) : null));
    const s = (
      (pairp(bref) && al_eq(head(bref), sym("blk-ref")))
        ? (blkidx.get(xaAirVOpArg1(bref)) ?? null)
        : null
    );
    const rs = ((s === null) ? null : xaAirOptRnGet(rn, s));
    return xaAirOptKbBackArgs(tail(args), r, rn, blkidx, (((!(rs === null)) && (rs <= r)) ? mapPut(backM, s, true) : backM));
  }
}

/** spec-m extended by every block a non-terminator instruction of insts[i..n) targets (`h.case` arms, catch handlers). */
export function xaAirOptKbSpecInsts(insts: readonly unknown[], i: bigint, n: bigint, blkidx: unknown, specM: unknown): unknown {
  if ((i >= n)) {
    return specM;
  } else {
    return xaAirOptKbSpecInsts(insts, al_wrap((i + 1n)), n, blkidx, xaAirOptKbMarkRefs(xaAirInstArgs(al_vec_ref(insts, i)), blkidx, specM));
  }
}

/**
 * Pre-scan of the reachable blocks rpo for instruction-level block targets: such a block is entered with unknown
 * values from wherever its `h.case` or `h.catch.enter` sits, before or after it in RPO.
 */
export function xaAirOptKbSpecScan(rpo: unknown, blocks: unknown, blkidx: unknown, specM: unknown): unknown {
  if ((rpo === null)) {
    return specM;
  } else {
    const insts = xaAirBlkInsts(al_vec_ref(blocks, head(rpo)));
    return xaAirOptKbSpecScan(tail(rpo), blocks, blkidx, xaAirOptKbSpecInsts(insts, 0n, al_len(insts), blkidx, specM));
  }
}

/** Back-edge targets (loop headers) of the reachable blocks rpo. */
export function xaAirOptKbBack(rpo: unknown, blocks: unknown, rn: unknown, blkidx: unknown, backM: unknown): unknown {
  if ((rpo === null)) {
    return backM;
  } else {
    const b = head(rpo);
    const term = xaAirBlkTerm(al_vec_ref(blocks, b));
    return xaAirOptKbBack(tail(rpo), blocks, rn, blkidx, (
      (term === null)
        ? backM
        : xaAirOptKbBackArgs(xaAirTermArgs(term), xaAirOptRnGet(rn, b), rn, blkidx, backM)
    ));
  }
}

/**
 * Forward walk over the blocks rpo. A block is live when it is the entry, a handler, a special target (pre-scanned
 * into spec-m), a back-edge target (its back edge may come from a live block visited later) or has a live forward
 * incoming edge; other blocks are dead and skipped. Returns (av-m fold-m live-m cand).
 */
export function xaAirOptKbWalk(rpo: unknown, blocks: unknown, blkidx: unknown, rn: unknown, valtbl: unknown, avM: unknown, foldM: unknown, slenM: unknown, specM: unknown, pendM: unknown, backM: unknown, liveM: unknown, cand: unknown): unknown {
  if ((rpo === null)) {
    return [avM, foldM, liveM, cand];
  } else {
    const b = head(rpo);
    const blk = al_vec_ref(blocks, b);
    const edges = (pendM.get(b) ?? null);
    const special = ((b === 0n) ? true : (specM.has(b) ? true : xaAirOptTagsHasP(xaAirBlkAttrs(blk), "handler")));
    if (((!al_truthy(special)) && (edges === null) && (!backM.has(b)))) {
      return xaAirOptKbWalk(tail(rpo), blocks, blkidx, rn, valtbl, avM, foldM, slenM, specM, pendM, backM, liveM, cand);
    } else {
      const params = xaAirBlkParams(blk);
      const unknown = (al_truthy(special) ? special : (backM.has(b) ? true : xaAirOptKbAnyTopP(edges)));
      const av1 = ((params === null) ? avM : xaAirOptKbParams(params, (al_truthy(unknown) ? null : edges), avM));
      const insts = xaAirBlkInsts(blk);
      const ir = xaAirOptKbInsts(insts, 0n, al_len(insts), blocks, blkidx, valtbl, av1, foldM, slenM, specM, cand);
      const av2 = head(ir);
      const fold2 = nth(1n, ir);
      const pend2 = xaAirOptKbEdges(xaAirBlkTerm(blk), xaAirOptRnGet(rn, b), rn, blkidx, av2, fold2, valtbl, pendM);
      return xaAirOptKbWalk(tail(rpo), blocks, blkidx, rn, valtbl, av2, fold2, nth(2n, ir), nth(3n, ir), pend2, backM, mapPut(liveM, b, true), head(tail(tail(tail(tail(ir))))));
    }
  }
}

/** Adds the operand uses of insts[i..n) to uses; a decided comparison's operands are not counted. */
export function xaAirOptKbCountInsts(insts: readonly unknown[], i: bigint, n: bigint, foldM: unknown, uses: unknown): unknown {
  if ((i >= n)) {
    return uses;
  } else {
    const ins = al_vec_ref(insts, i);
    const dsts = xaAirInstDsts(ins);
    const folded = (
      pairp(dsts) &&
      (al_bool((tail(dsts) === null)) && al_bool(foldM.has(xaAirVDstName(head(dsts)))))
    );
    return xaAirOptKbCountInsts(insts, al_wrap((i + 1n)), n, foldM, (al_truthy(folded) ? uses : xaAirOptCountUsesOps(xaAirInstArgs(ins), uses)));
  }
}

/** Use counts over the live blocks of rpo, terminators included. */
export function xaAirOptKbCount(rpo: unknown, blocks: unknown, liveM: unknown, foldM: unknown, uses: unknown): unknown {
  if ((rpo === null)) {
    return uses;
  } else {
    const b = head(rpo);
    if ((!liveM.has(b))) {
      return xaAirOptKbCount(tail(rpo), blocks, liveM, foldM, uses);
    } else {
      const blk = al_vec_ref(blocks, b);
      const insts = xaAirBlkInsts(blk);
      const term = xaAirBlkTerm(blk);
      const u1 = xaAirOptKbCountInsts(insts, 0n, al_len(insts), foldM, uses);
      return xaAirOptKbCount(tail(rpo), blocks, liveM, foldM, ((term === null) ? u1 : xaAirOptCountUsesOps(xaAirTermArgs(term), u1)));
    }
  }
}

/**
 * Backward sweep over insts[i] down to index 0: an effect-free instruction whose results are all unused releases
 * its operand uses (decided comparisons never counted theirs).
 */
export function xaAirOptKbSweepInsts(insts: readonly unknown[], i: bigint, foldM: unknown, uses: unknown): unknown {
  if ((i < 0n)) {
    return uses;
  } else {
    const ins = al_vec_ref(insts, i);
    const dsts = xaAirInstDsts(ins);
    const folded = (
      pairp(dsts) &&
      (al_bool((tail(dsts) === null)) && al_bool(foldM.has(xaAirVDstName(head(dsts)))))
    );
    return xaAirOptKbSweepInsts(insts, al_wrap((i - 1n)), foldM, (
      ((!al_truthy(folded)) && al_truthy(xaAirOptDceDroppableP(ins, uses)))
        ? xaAirOptDecUsesOps(xaAirInstArgs(ins), uses)
        : uses
    ));
  }
}

/**
 * Releases the operand uses of dead instructions over the live blocks in reverse RPO (rev-rpo), so that a use count
 * reflects only code that survives dead-code elimination.
 */
export function xaAirOptKbSweep(revRpo: unknown, blocks: unknown, liveM: unknown, foldM: unknown, uses: unknown): unknown {
  if ((revRpo === null)) {
    return uses;
  } else {
    const b = head(revRpo);
    return xaAirOptKbSweep(tail(revRpo), blocks, liveM, foldM, (
      liveM.has(b)
        ? (() => {
          const insts = xaAirBlkInsts(al_vec_ref(blocks, b));
          return xaAirOptKbSweepInsts(insts, al_wrap((al_len(insts) - 1n)), foldM, uses);
        })()
        : uses
    ));
  }
}

/** Machine instructions a chain link costs: re-tags are free, except an `l.fix.word` the backend must mask. */
export function xaAirOptKbLinkCost(ins: unknown, avM: unknown): bigint {
  const op = xaAirInstOp(ins);
  const opstr = (stringp(op) ? op : al_str(op));
  if (al_equal(opstr, "l.val.bits")) {
    return 0n;
  } else if (al_equal(opstr, "l.fix.word")) {
    if ((al_truthy(xaAirOptTagsHasP(xaAirInstAttrs(ins), "tag0")) ||
      al_truthy(xaAirOptKbSubP(xaAirOptKbM(xaAirOptKbOpnd(head(xaAirInstArgs(ins)), avM)), -8n)))) {
      return 0n;
    } else {
      return 1n;
    }
  } else {
    return 1n;
  }
}

/**
 * Instructions that die when chain value vn is recomputed from src, added to acc: the links toward src (starting at
 * vn's own operand) that share the source and whose only use is the next link. ctx = (av-m fold-m uses blocks
 * valtbl).
 */
export function xaAirOptKbOldCost(vn: unknown, src: unknown, ctx: unknown, acc: bigint): bigint {
  const avM = head(ctx);
  const blocks = nth(3n, ctx);
  const valtbl = head(tail(tail(tail(tail(ctx)))));
  const ins = xaAirOptLKgfDef(vn, valtbl, blocks);
  const x = ((ins === null) ? null : xaAirOptKbLinkSrc(ins, avM));
  const xi = (
    ((x === null) || al_equal(x, src) || (!(al_equal(((nth(2n, ctx)).get(x) ?? null), 1n))))
      ? null
      : xaAirOptLKgfDef(x, valtbl, blocks)
  );
  if (((xi === null) ||
    (xaAirOptKbLinkSrc(xi, avM) === null) ||
    (!(al_equal(xaAirOptKbSrc((avM.get(x) ?? null)), src))))) {
    return acc;
  } else {
    return xaAirOptKbOldCost(x, src, ctx, al_wrap((acc + xaAirOptKbLinkCost(xi, avM))));
  }
}

/**
 * Cheapest canonical form of chain value av = (src s m ...) as (cost op shift mask), or nil when none applies: op
 * 'copy (src itself), 'and (`src & m`), 'sar / 'shr / 'shl (the shift alone already equals the value), 'sar-and /
 * 'shl-and (shift, then mask). A mask outside the sign-extended imm32 range costs one more instruction, and one
 * outside the fixnum range is never emitted. A tagged value (tag bits known zero) must end in an instruction the
 * MIR verifier's R1 rule accepts as a fixnum witness: a mask with clear tag bits, a left shift by 3 or more, or a
 * copy of the source when src-bits says it is the word of a `val` (never a bare right shift or short left shift).
 */
export function xaAirOptKbPlan(av: unknown, avM: unknown, srcBits: unknown): unknown {
  const src = head(av);
  const s = nth(1n, av);
  const m = nth(2n, av);
  const poss = xaAirOptKbM((avM.get(src) ?? null));
  const tagged = xaAirOptKbSubP(m, -8n);
  const mc = (al_truthy(xaAirOptKbImm32P(m)) ? 1n : (al_truthy(xaAirLFixnumFits(m)) ? 2n : 0n));
  if ((s === 0n)) {
    if ((al_truthy(xaAirOptKbSubP(poss, m)) && ((!al_truthy(tagged)) || al_truthy(srcBits)))) {
      return [0n, sym("copy"), 0n, m];
    } else if ((mc === 0n)) {
      return null;
    } else {
      return [mc, sym("and"), 0n, m];
    }
  } else if ((s > 0n)) {
    if (((!al_truthy(tagged)) && al_truthy(xaAirOptKbSubP(xaAirOptKbSar(poss, s), m)))) {
      return [1n, sym("sar"), s, m];
    } else if (((!al_truthy(tagged)) &&
      al_truthy(xaAirOptKbSubP(xaAirOptKbShr(poss, s), m)) &&
      (xaAirOptKbShr(m, al_wrap((64n - s))) === 0n))) {
      return [1n, sym("shr"), s, m];
    } else if ((mc === 0n)) {
      return null;
    } else {
      return [al_wrap((1n + mc)), sym("sar-and"), s, m];
    }
  } else if ((al_truthy(xaAirOptKbSubP(xaAirOptKbShl(poss, al_wrap((0n - s))), m)) &&
    ((!al_truthy(tagged)) || (s <= -3n)))) {
    return [1n, sym("shl"), al_wrap((0n - s)), m];
  } else if ((mc === 0n)) {
    return null;
  } else {
    return [al_wrap((1n + mc)), sym("shl-and"), al_wrap((0n - s)), m];
  }
}

/**
 * Prepends the instructions of plan pl (from source src into ins's destination) to the reversed list acc, with a
 * fresh temporary for the shift of a two-step plan; returns (acc . tmp).
 */
export function xaAirOptKbEmit(pl: unknown, src: unknown, ins: unknown, valtbl: unknown, tmp: unknown, acc: unknown): unknown {
  const dsts = xaAirInstDsts(ins);
  const facts = xaAirInstFacts(ins);
  const isrc = xaAirInstSrc(ins);
  const kind = nth(1n, pl);
  const sv = [sym("var"), src];
  const sh = [sym("imm-i"), nth(2n, pl)];
  const mk = [sym("imm-i"), nth(3n, pl)];
  if (al_eq(kind, sym("copy"))) {
    return cons(cons(xaAirMkInst(dsts, "l.add", [sv, [sym("imm-i"), 0n]], facts, isrc, null), acc), tmp);
  } else if (al_eq(kind, sym("and"))) {
    return cons(cons(xaAirMkInst(dsts, "l.and", [sv, mk], facts, isrc, null), acc), tmp);
  } else if (al_eq(kind, sym("sar"))) {
    return cons(cons(xaAirMkInst(dsts, "l.sar", [sv, sh], facts, isrc, null), acc), tmp);
  } else if (al_eq(kind, sym("shr"))) {
    return cons(cons(xaAirMkInst(dsts, "l.shr", [sv, sh], facts, isrc, null), acc), tmp);
  } else if (al_eq(kind, sym("shl"))) {
    return cons(cons(xaAirMkInst(dsts, "l.shl", [sv, sh], facts, isrc, null), acc), tmp);
  } else {
    const fr = xaAirOptFreshVar("kb_", tmp, valtbl);
    const t1 = xaAirMkInst(
      [[head(fr), "i64"]],
      (al_eq(kind, sym("sar-and")) ? "l.sar" : "l.shl"),
      [sv, sh],
      null,
      isrc,
      null
    );
    const t2 = xaAirMkInst(dsts, "l.and", [[sym("var"), head(fr)], mk], facts, isrc, null);
    return cons(cons(t2, cons(t1, acc)), tail(fr));
  }
}

/**
 * Rewrites one `i64` result dn of ins with abstract value av: a constant becomes the constant form, and a chain
 * value whose plan is cheaper than the links that die is recomputed from its source. Returns (acc . tmp), or nil
 * when ins stays.
 */
export function xaAirOptKbRwInt(ins: unknown, dn: unknown, av: unknown, ctx: unknown, tmp: unknown, acc: unknown): unknown {
  const avM = head(ctx);
  const c = xaAirOptKbConst(av);
  const src = xaAirOptKbSrc(av);
  if ((!((nth(2n, ctx)).has(dn)))) {
    return null;
  } else if ((!(c === null))) {
    if (((!al_truthy(xaAirLFixnumFits(c))) || al_truthy(xaAirOptKbConstFormP(ins, c)))) {
      return null;
    } else {
      return cons(
        cons(
          xaAirMkInst(
            xaAirInstDsts(ins),
            "l.add",
            [[sym("imm-i"), c], [sym("imm-i"), 0n]],
            xaAirInstFacts(ins),
            xaAirInstSrc(ins),
            null
          ),
          acc
        ),
        tmp
      );
    }
  } else if (((!stringp(src)) || al_equal(src, dn) || (xaAirOptKbLinkSrc(ins, avM) === null))) {
    return null;
  } else {
    const valtbl = head(tail(tail(tail(tail(ctx)))));
    const d = xaAirOptKbDefOf([sym("var"), src], valtbl, nth(3n, ctx));
    const pl = xaAirOptKbPlan(av, avM, (pairp(d) && al_equal(head(d), "l.val.bits")));
    if (((!(pl === null)) && (head(pl) < xaAirOptKbOldCost(dn, src, ctx, 1n)))) {
      return xaAirOptKbEmit(pl, src, ins, valtbl, tmp, acc);
    } else {
      return null;
    }
  }
}

/**
 * Rewrites insts[i..n) under ctx = (av-m fold-m uses blocks valtbl): decided comparisons become b1 constants, then
 * constant and chain results as above. Returns (insts-or-nil . tmp), nil when unchanged.
 */
export function xaAirOptKbRwInsts(insts: readonly unknown[], i: bigint, n: bigint, ctx: unknown, tmp: unknown, acc: unknown, chg: unknown): unknown {
  if ((i >= n)) {
    return cons((al_truthy(chg) ? xaAirListToVec(reverse(acc)) : null), tmp);
  } else {
    const ins = al_vec_ref(insts, i);
    const dsts = xaAirInstDsts(ins);
    const dn = ((pairp(dsts) && (tail(dsts) === null)) ? xaAirVDstName(head(dsts)) : null);
    const op = xaAirInstOp(ins);
    const opstr = (stringp(op) ? op : al_str(op));
    const tv = ((dn === null) ? null : ((nth(1n, ctx)).get(dn) ?? null));
    const r = ((dn === null) ? null : ((!(tv === null)) ? cons(
      cons(xaAirOptLB1FoldInst(dsts, xaAirInstSrc(ins), xaAirInstAttrs(ins), al_eq(tv, sym("true"))), acc),
      tmp
    ) : ((al_equal(al_str(xaAirVParamType(head(dsts))), "i64") && al_truthy(xaAirOptKbIntOpP(opstr))) ? (() => {
      const av = (head(ctx).get(dn) ?? null);
      if ((av === null)) {
        return null;
      } else {
        return xaAirOptKbRwInt(ins, dn, av, ctx, tmp, acc);
      }
    })() : null)));
    if ((r === null)) {
      return xaAirOptKbRwInsts(insts, al_wrap((i + 1n)), n, ctx, tmp, cons(ins, acc), chg);
    } else {
      return xaAirOptKbRwInsts(insts, al_wrap((i + 1n)), n, ctx, tail(r), head(r), true);
    }
  }
}

/**
 * Rewrites the live blocks of rpo, turning each `br` on a decided condition into a jump to its taken target, so the
 * CFG keeps exactly the edges the walk found live and every value a rewrite reads still dominates its use. Returns
 * (changed-block-map tmp folded), the map from block index to new block and whether a terminator folded.
 */
export function xaAirOptKbRwBlks(rpo: unknown, blocks: unknown, liveM: unknown, ctx: unknown, tmp: unknown, blksM: unknown, folded: unknown): unknown {
  if ((rpo === null)) {
    return [blksM, tmp, folded];
  } else {
    const b = head(rpo);
    if ((!liveM.has(b))) {
      return xaAirOptKbRwBlks(tail(rpo), blocks, liveM, ctx, tmp, blksM, folded);
    } else {
      const blk = al_vec_ref(blocks, b);
      const insts = xaAirBlkInsts(blk);
      const r = xaAirOptKbRwInsts(insts, 0n, al_len(insts), ctx, tmp, null, null);
      const term = xaAirBlkTerm(blk);
      const nterm = xaAirOptCfoldTerm(term, nth(1n, ctx));
      const tchg = al_bool((!(al_eq(nterm, term))));
      return xaAirOptKbRwBlks(tail(rpo), blocks, liveM, ctx, tail(r), (
        ((head(r) === null) && (!al_truthy(tchg)))
          ? blksM
          : mapPut(blksM, b, xaAirMkBlk(
            xaAirBlkId(blk),
            xaAirBlkName(blk),
            xaAirBlkParams(blk),
            ((head(r) === null) ? insts : head(r)),
            nterm,
            xaAirBlkAttrs(blk)
          ))
      ), (al_truthy(folded) ? folded : tchg));
    }
  }
}

/** True for an and or shift whose second operand (for an `l.and`, either operand) is an `imm-i`: a chain link shape. */
export function xaAirOptKbLinkShapeP(opstr: unknown, args: unknown): unknown {
  return (
    pairp(args) &&
    (
      pairp(tail(args)) &&
      (
        (
          al_equal(opstr, "l.and") &&
          (
            al_eq(xaAirVOpTag(head(args)), sym("imm-i")) ||
            al_eq(xaAirVOpTag(nth(1n, args)), sym("imm-i"))
          )
        ) ||
        (
          (al_equal(opstr, "l.sar") || (al_equal(opstr, "l.shr") || al_equal(opstr, "l.shl"))) &&
          al_eq(xaAirVOpTag(nth(1n, args)), sym("imm-i"))
        )
      )
    )
  );
}

/** Defining op and instruction of SSA operand op, as (opstr . ins), or nil for params, immediates and unknown names. */
export function xaAirOptKbDefOf(op: unknown, valtbl: unknown, blocks: unknown): unknown {
  if ((!(al_eq(xaAirVOpTag(op), sym("var"))))) {
    return null;
  } else {
    const ins = xaAirOptLKgfDef(xaAirVOpArg1(op), valtbl, blocks);
    if ((ins === null)) {
      return null;
    } else {
      return cons(xaAirOptLKgfOp(ins), ins);
    }
  }
}

/** Instruction among the three before insts[i] that defines SSA operand op, as (index . ins), or nil. */
export function xaAirOptKbNearIns(insts: readonly unknown[], i: bigint, op: unknown): unknown {
  const j = (al_eq(xaAirVOpTag(op), sym("var")) ? xaAirOptKbNearDef(insts, i, xaAirVOpArg1(op), 3n) : -1n);
  if ((j < 0n)) {
    return null;
  } else {
    return cons(j, al_vec_ref(insts, j));
  }
}

/**
 * True when the link insts[i] reads a value computed just before it by another link, directly or through an
 * `l.val.bits` of an `l.fix.word` (each definition within three instructions of its use, as the lowering emits
 * chains). Chains spread further apart are still folded when another reason brings the function to the walk.
 */
export function xaAirOptKbChainP(insts: readonly unknown[], i: bigint, args: unknown): unknown {
  const x = (al_eq(xaAirVOpTag(head(args)), sym("var")) ? head(args) : nth(1n, args));
  const d = xaAirOptKbNearIns(insts, i, x);
  const op = ((d === null) ? "" : xaAirBswOp(tail(d)));
  const d2 = (
    al_equal(op, "l.val.bits")
      ? xaAirOptKbNearIns(insts, head(d), head(xaAirInstArgs(tail(d))))
      : null
  );
  const d3 = (
    (pairp(d2) && al_equal(xaAirBswOp(tail(d2)), "l.fix.word"))
      ? xaAirOptKbNearIns(insts, head(d2), head(xaAirInstArgs(tail(d2))))
      : d
  );
  return (
    pairp(d3)
      ? al_or(
        xaAirOptKbLinkShapeP(xaAirBswOp(tail(d3)), xaAirInstArgs(tail(d3))),
        () => al_equal(xaAirBswOp(tail(d3)), "l.mul")
      )
      : null
  );
}

/** True for `(l.load (type i64) v (i 6))` reading the length word of an `h.const` string with a recorded length. */
export function xaAirOptKbConstLenLoadP(args: unknown, valtbl: unknown, blocks: unknown): unknown {
  return (
    pairp(args)
      ? (
        pairp(tail(args))
          ? (
            pairp(tail(tail(args)))
              ? (
                al_equal(nth(2n, args), [sym("imm-i"), 6n])
                  ? (() => {
                    const d = xaAirOptKbDefOf(nth(1n, args), valtbl, blocks);
                    return (
                      pairp(d) &&
                      (
                        al_equal(head(d), "h.const") &&
                        al_bool((!(xaAirOptKbAttrInt(xaAirInstAttrs(tail(d)), "slen") === null)))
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

/** Opcodes whose result range can decide a comparison by themselves (masks, shifts, extensions, arithmetic). */
export function xaAirOptKbRangeOpP(opstr: unknown): unknown {
  return (
    al_equal(opstr, "l.and") ||
    (
      al_equal(opstr, "l.shr") ||
      (
        al_equal(opstr, "l.sar") ||
        (
          al_equal(opstr, "l.shl") ||
          (
            al_equal(opstr, "l.zext") ||
            (
              al_equal(opstr, "l.add") ||
              (
                al_equal(opstr, "l.sub") ||
                (al_equal(opstr, "l.mul") || (al_equal(opstr, "l.or") || al_equal(opstr, "l.xor")))
              )
            )
          )
        )
      )
    )
  );
}

/** Index of the instruction among the k before insts[i] whose single destination is name, or -1. */
export function xaAirOptKbNearDef(insts: readonly unknown[], i: bigint, name: unknown, k: bigint): bigint {
  if (((k <= 0n) || (i <= 0n))) {
    return -1n;
  } else if (al_truthy((() => {
    const ds = xaAirInstDsts(al_vec_ref(insts, al_wrap((i - 1n))));
    return (pairp(ds) && (al_bool((tail(ds) === null)) && al_equal(xaAirVDstName(head(ds)), name)));
  })())) {
    return al_wrap((i - 1n));
  } else {
    return xaAirOptKbNearDef(insts, al_wrap((i - 1n)), name, al_wrap((k - 1n)));
  }
}

/**
 * Abstract value of operand v at insts[i] from the definitions just before it (each within three instructions of its
 * use, at most depth deep): range ops and the `l.fix.word` / `l.val.bits` re-tags of the lowering, every other input
 * unknown. The scan's cheap view of a value the walk computes at least as precisely.
 */
export function xaAirOptKbNearAv(insts: readonly unknown[], i: bigint, v: unknown, valtbl: unknown, depth: bigint): unknown {
  const j = (
    ((depth > 0n) && al_eq(xaAirVOpTag(v), sym("var")))
      ? xaAirOptKbNearDef(insts, i, xaAirVOpArg1(v), 3n)
      : -1n
  );
  const d = ((j < 0n) ? null : al_vec_ref(insts, j));
  const op0 = ((d === null) ? "" : xaAirInstOp(d));
  const op = (stringp(op0) ? op0 : al_str(op0));
  if ((!(al_eq(xaAirVOpTag(v), sym("var"))))) {
    return xaAirOptKbOpnd(v, new Map());
  } else if (al_equal(op, "call.rt")) {
    return xaAirOptKbXfer(op, xaAirInstArgs(d), new Map(), new Map(), new Map(), valtbl);
  } else if (((d === null) ||
    (!(al_truthy(xaAirOptKbRangeOpP(op)) || al_equal(op, "l.fix.word") || al_equal(op, "l.val.bits"))))) {
    return null;
  } else {
    const args = xaAirInstArgs(d);
    return xaAirOptKbXfer(op, args, xaAirOptKbNearArgs(insts, j, args, valtbl, al_wrap((depth - 1n)), new Map()), new Map(), new Map(), valtbl);
  }
}

/** av-m holding the near abstract value (xa-air-opt-kb-near-av) at insts[j] of every SSA operand among args. */
export function xaAirOptKbNearArgs(insts: readonly unknown[], j: bigint, args: unknown, valtbl: unknown, depth: bigint, avM: unknown): unknown {
  if ((args === null)) {
    return avM;
  } else if (al_eq(xaAirVOpTag(head(args)), sym("var"))) {
    const av = xaAirOptKbNearAv(insts, j, head(args), valtbl, depth);
    return xaAirOptKbNearArgs(insts, j, tail(args), valtbl, depth, ((av === null) ? avM : mapPut(avM, xaAirVOpArg1(head(args)), av)));
  } else {
    return xaAirOptKbNearArgs(insts, j, tail(args), valtbl, depth, avM);
  }
}

/**
 * True when operand v of insts[i] is a tag extraction `(l.and w (i m))` with 0 <= m <= 7 computed just before it:
 * its test depends on w's tag bits, which the cheap scan never knows, so no abstract value is built for it.
 */
export function xaAirOptKbTagTestP(insts: readonly unknown[], i: bigint, v: unknown): unknown {
  const d = xaAirOptKbNearIns(insts, i, v);
  const args = ((d === null) ? null : xaAirInstArgs(tail(d)));
  const b = ((pairp(args) && pairp(tail(args))) ? nth(1n, args) : null);
  return (
    pairp(d) &&
    (
      al_equal(xaAirBswOp(tail(d)), "l.and") &&
      (
        al_eq(xaAirVOpTag(b), sym("imm-i")) &&
        (
          numberp(xaAirVOpArg1(b)) &&
          (
            al_bool((!f64p(xaAirVOpArg1(b)))) &&
            (al_bool((xaAirVOpArg1(b) >= 0n)) && al_bool((xaAirVOpArg1(b) <= 7n)))
          )
        )
      )
    )
  );
}

/**
 * Single-step abstract value of SSA operand v from its global defining instruction in valtbl/blocks (used when the
 * local near-def window misses a cross-block definition such as a masked slice index checked in a later block).
 */
export function xaAirOptKbDefAv(v: unknown, valtbl: unknown, blocks: unknown): unknown {
  const d = xaAirOptKbDefOf(v, valtbl, blocks);
  if ((d === null)) {
    return null;
  } else {
    const op = head(d);
    const args = xaAirInstArgs(tail(d));
    if ((al_equal(op, "l.and") ||
      al_equal(op, "l.shr") ||
      al_equal(op, "l.sar") ||
      al_equal(op, "l.shl") ||
      al_equal(op, "l.mul") ||
      al_equal(op, "l.zext") ||
      al_equal(op, "l.sext") ||
      al_equal(op, "call.rt"))) {
      return xaAirOptKbXfer(op, args, new Map(), new Map(), new Map(), valtbl);
    } else {
      return null;
    }
  }
}

/**
 * True for an integer comparison insts[i] against an immediate that the near abstract value of its other operand
 * (a mask, shift, extension or arithmetic result computed just before it, or its cross-block defining instruction)
 * already decides, so the walk will fold it.
 */
export function xaAirOptKbCmpDecidedP(opstr: unknown, insts: readonly unknown[], i: bigint, valtbl: unknown, blocks: unknown): unknown {
  const args = xaAirInstArgs(al_vec_ref(insts, i));
  return (
    pairp(args)
      ? (
        pairp(tail(args))
          ? (() => {
            const a = head(args);
            const b = nth(1n, args);
            const immB = al_eq(xaAirVOpTag(b), sym("imm-i"));
            const v = (al_truthy(immB) ? a : (al_eq(xaAirVOpTag(a), sym("imm-i")) ? b : null));
            const av0 = (
              ((v === null) || al_truthy(xaAirOptKbTagTestP(insts, i, v)))
                ? null
                : xaAirOptKbNearAv(insts, i, v, valtbl, 6n)
            );
            const av = (((!(av0 === null)) || (v === null)) ? av0 : xaAirOptKbDefAv(v, valtbl, blocks));
            const k = ((av === null) ? null : xaAirOptKbOpnd((al_truthy(immB) ? b : a), new Map()));
            const u8k = (
              al_equal(opstr, "l.ule")
                ? (
                  al_truthy(immB)
                    ? (
                      al_bool((!(v === null))) &&
                      (al_equal(xaAirVOpArg1(b), 2040n) || al_equal(xaAirVOpArg1(b), 255n))
                    )
                    : null
                )
                : null
            );
            return (
              al_truthy(u8k)
                ? u8k
                : (
                  ((!(av === null)) &&
                    (!((al_truthy(immB) ? xaAirOptKbCmp(opstr, av, k) : xaAirOptKbCmp(opstr, k, av)) === null)))
                    ? true
                    : (
                      (!(v === null))
                        ? (
                          al_eq(xaAirVOpTag(v), sym("var"))
                            ? (() => {
                              const sd = xaAirOptKbDefOf(v, valtbl, blocks);
                              return (pairp(sd) && al_equal(head(sd), "l.select"));
                            })()
                            : null
                        )
                        : null
                    )
                )
            );
          })()
          : null
      )
      : null
  );
}

/** True for the integer comparison opcodes xa-air-opt-kb-cmp decides (c2 is the opcode's third character). */
export function xaAirOptKbCmpOpP(opstr: unknown, c2: bigint): unknown {
  return (
    al_bool((al_len(opstr) <= 5n)) &&
    (
      al_bool((al_at(opstr, 0n) === 108n)) &&
      (
        (
          al_bool((c2 === 108n)) ||
          (
            al_bool((c2 === 103n)) ||
            (al_bool((c2 === 101n)) || (al_bool((c2 === 110n)) || al_bool((c2 === 117n))))
          )
        ) &&
        (
          al_equal(opstr, "l.lt") ||
          (
            al_equal(opstr, "l.le") ||
            (
              al_equal(opstr, "l.gt") ||
              (
                al_equal(opstr, "l.ge") ||
                (
                  al_equal(opstr, "l.eq") ||
                  (
                    al_equal(opstr, "l.ne") ||
                    (
                      al_equal(opstr, "l.ult") ||
                      (al_equal(opstr, "l.ule") || (al_equal(opstr, "l.ugt") || al_equal(opstr, "l.uge")))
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
 * Scan of insts[i..n) accumulating flag bits: 1 for a reason to analyze (the length load of a constant string, so a
 * bounds check may fold; a link fed by another link, so a chain may fold; or a comparison its operands' local values
 * decide), 2 for an `h.case` or `h.catch.enter`, whose targets the RPO must follow.
 */
export function xaAirOptKbScanInsts(insts: readonly unknown[], i: bigint, n: bigint, valtbl: unknown, blocks: unknown, flags: bigint): bigint {
  if (((i >= n) || (flags === 3n))) {
    return flags;
  } else {
    const ins = al_vec_ref(insts, i);
    const op = xaAirInstOp(ins);
    const opstr = (stringp(op) ? op : al_str(op));
    const c2 = ((al_len(opstr) >= 4n) ? al_at(opstr, 2n) : 0n);
    if (((c2 === 99n) &&
      (((al_len(opstr) === 6n) && al_equal(opstr, "h.case")) || al_equal(opstr, "h.catch.enter")))) {
      return xaAirOptKbScanInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, (flags | 2n));
    } else if ((((flags & 1n) === 0n) &&
      (((c2 === 108n) &&
          al_equal(opstr, "l.load") &&
          al_truthy(xaAirOptKbConstLenLoadP(xaAirInstArgs(ins), valtbl, blocks))) ||
        (((c2 === 97n) || (c2 === 115n)) &&
          al_truthy(xaAirOptKbLinkShapeP(opstr, xaAirInstArgs(ins))) &&
          al_truthy(xaAirOptKbChainP(insts, i, xaAirInstArgs(ins)))) ||
        ((c2 === 109n) && al_truthy(xaAirOptR2KbMulTrigP(opstr, c2, ins, valtbl, blocks))) ||
        (al_truthy(xaAirOptKbCmpOpP(opstr, c2)) &&
          al_truthy(xaAirOptKbCmpDecidedP(opstr, insts, i, valtbl, blocks)))))) {
      return xaAirOptKbScanInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, (flags | 1n));
    } else {
      return xaAirOptKbScanInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, flags);
    }
  }
}

/** xa-air-opt-kb-scan-insts over blocks[b..nb). */
export function xaAirOptKbScan(blocks: readonly unknown[], b: bigint, nb: bigint, valtbl: unknown, flags: bigint): bigint {
  if (((b >= nb) || (flags === 3n))) {
    return flags;
  } else {
    const insts = xaAirBlkInsts(al_vec_ref(blocks, b));
    return xaAirOptKbScan(blocks, al_wrap((b + 1n)), nb, valtbl, xaAirOptKbScanInsts(insts, 0n, al_len(insts), valtbl, blocks, flags));
  }
}

/**
 * Counts uses and rewrites the live blocks of a walked function (wr = (av-m fold-m live-m cand)); returns the rebuilt
 * function, or fn itself when nothing changes. When a branch folded, the blocks it orphaned are pruned at once
 * (xa-air-opt-l-cfg-dce), so the result passes the AIR verifier with no catch handler left untargeted.
 */
export function xaAirOptKbApply(fn: unknown, blocks: unknown, blkidx: unknown, valtbl: unknown, rpo: unknown, wr: unknown): unknown {
  const liveM = nth(2n, wr);
  const foldM = nth(1n, wr);
  const u0 = xaAirOptKbCount(rpo, blocks, liveM, foldM, new Map());
  const uses = xaAirOptKbSweep(reverse(rpo), blocks, liveM, foldM, u0);
  const rw = xaAirOptKbRwBlks(rpo, blocks, liveM, [head(wr), foldM, uses, blocks, valtbl], 0n, new Map(), null);
  if ((al_len(head(rw)) === 0n)) {
    return fn;
  } else if (al_truthy(nth(2n, rw))) {
    return xaAirOptLCfgDce(xaAirOptRebuildFnBi(fn, xaAirOptHMergeBlks(blocks, 0n, al_len(blocks), head(rw), null), blkidx));
  } else {
    return xaAirOptRebuildFnBi(fn, xaAirOptHMergeBlks(blocks, 0n, al_len(blocks), head(rw), null), blkidx);
  }
}

/**
 * AIR-L known-bits pass over one function (see the module header): folds the comparisons, constants and and/shift
 * chains its analysis decides and returns the rebuilt function, or fn itself when nothing changes. Functions with
 * neither a constant string nor a link chain are skipped, and the rewrite phase runs only when the walk saw a
 * candidate.
 */
export function xaAirOptKbFn(fn: unknown): unknown {
  const blocks = xaAirFnBlocks(fn);
  const nb = al_len(blocks);
  const valtbl = xaAirFnValtbl(fn);
  const flags = ((nb === 0n) ? 0n : xaAirOptKbScan(blocks, 0n, nb, valtbl, 0n));
  if (((flags & 1n) === 0n)) {
    return fn;
  } else {
    const blkidx = xaAirFnBlkidx(fn);
    const rr = xaAirOptBlksRpoOpt(
      blocks,
      blkidx,
      (((flags & 2n) === 2n) ? true : xaAirOptHasHandlerP(blocks, 0n, nb))
    );
    const rpo = head(rr);
    const rn = tail(rr);
    const backM = xaAirOptKbBack(rpo, blocks, rn, blkidx, new Map());
    const specM = (((flags & 2n) === 2n) ? xaAirOptKbSpecScan(rpo, blocks, blkidx, new Map()) : new Map());
    const wr = xaAirOptKbWalk(rpo, blocks, blkidx, rn, valtbl, new Map(), new Map(), new Map(), specM, new Map(), backM, new Map(), null);
    if ((nth(3n, wr) === null)) {
      return fn;
    } else {
      return xaAirOptKbApply(fn, blocks, blkidx, valtbl, rpo, wr);
    }
  }
}

/** Bitwise XOR of two signed 64-bit integers using BigInt-safe 64-bit two's-complement wrap. */
export function xaAirOptLXor64(a: unknown, b: unknown): unknown {
  if ((al_truthy(xaAirLFixnumFits(a)) && al_truthy(xaAirLFixnumFits(b)))) {
    return (a ^ b);
  } else {
    return xaAirOptKbWrap((xaAirOptKbOr(a, b) - xaAirOptKbAnd(a, b)));
  }
}

/** Evaluates 64-bit bitwise/shift constant folds for operands outside 61-bit fixnums (or shifts > 60). */
export function xaAirOptLEvalBin64(opstr: unknown, a: unknown, b: unknown): unknown {
  if ((!(al_truthy(xaAirOptKbWordP(a)) && al_truthy(xaAirOptKbWordP(b))))) {
    return null;
  } else if (al_equal(opstr, "l.and")) {
    return cons(true, xaAirOptKbAnd(a, b));
  } else if (al_equal(opstr, "l.or")) {
    return cons(true, xaAirOptKbOr(a, b));
  } else if (al_equal(opstr, "l.xor")) {
    return cons(true, xaAirOptLXor64(a, b));
  } else if (al_equal(opstr, "l.shl")) {
    return cons(true, xaAirOptKbShl(a, xaAirOptKbShcount(b)));
  } else if (al_equal(opstr, "l.shr")) {
    return cons(true, xaAirOptKbShr(a, xaAirOptKbShcount(b)));
  } else if (al_equal(opstr, "l.sar")) {
    return cons(true, xaAirOptKbSar(a, xaAirOptKbShcount(b)));
  } else {
    return xaAirOptR2EvalBin64Arith(opstr, a, b);
  }
}

/** Records extra defining shapes (`not`, `shl1`, `shr`, `sar`, `or`, `or-imm`, `and-imm`, `xor-imm`) into `def-m`. */
export function xaAirOptLSrRecordBitDef(defM: unknown, d0: unknown, opstr: unknown, a0: unknown, a1: unknown, ca: unknown, cb: unknown, valtbl: unknown): unknown {
  if ((al_equal(opstr, "l.shl") &&
    (!(ca === null)) &&
    (tail(ca) === 1n) &&
    al_eq(xaAirVOpTag(a1), sym("var")))) {
    return mapPut(defM, d0, [sym("shl1"), a1]);
  } else if (((al_equal(opstr, "l.shl") || al_equal(opstr, "l.shr") || al_equal(opstr, "l.sar")) &&
    (!(cb === null)) &&
    al_truthy(xaAirOptKbWordP(tail(cb))) &&
    al_eq(xaAirVOpTag(a0), sym("var")) &&
    al_equal(al_str(xaAirVOpType(a0, valtbl)), "i64"))) {
    return mapPut(defM, d0, [
      (al_equal(opstr, "l.shl") ? sym("shl") : (al_equal(opstr, "l.shr") ? sym("shr") : sym("sar"))),
      a0,
      xaAirOptKbShcount(tail(cb))
    ]);
  } else if ((al_equal(opstr, "l.xor") &&
    al_eq(xaAirVOpTag(a0), sym("var")) &&
    (!(cb === null)) &&
    (tail(cb) === -1n))) {
    return mapPut(defM, d0, [sym("not"), a0]);
  } else if ((al_equal(opstr, "l.xor") &&
    al_eq(xaAirVOpTag(a1), sym("var")) &&
    (!(ca === null)) &&
    (tail(ca) === -1n))) {
    return mapPut(defM, d0, [sym("not"), a1]);
  } else if (((al_equal(opstr, "l.or") || al_equal(opstr, "l.and") || al_equal(opstr, "l.xor")) &&
    al_eq(xaAirVOpTag(a0), sym("var")) &&
    (!(cb === null)) &&
    al_truthy(xaAirOptKbWordP(tail(cb))) &&
    al_equal(al_str(xaAirVOpType(a0, valtbl)), "i64"))) {
    return mapPut(defM, d0, [
      (al_equal(opstr, "l.or") ? sym("or-imm") : (al_equal(opstr, "l.and") ? sym("and-imm") : sym("xor-imm"))),
      a0,
      tail(cb)
    ]);
  } else if (((al_equal(opstr, "l.or") || al_equal(opstr, "l.and") || al_equal(opstr, "l.xor")) &&
    al_eq(xaAirVOpTag(a1), sym("var")) &&
    (!(ca === null)) &&
    al_truthy(xaAirOptKbWordP(tail(ca))) &&
    al_equal(al_str(xaAirVOpType(a1, valtbl)), "i64"))) {
    return mapPut(defM, d0, [
      (al_equal(opstr, "l.or") ? sym("or-imm") : (al_equal(opstr, "l.and") ? sym("and-imm") : sym("xor-imm"))),
      a1,
      tail(ca)
    ]);
  } else if ((al_equal(opstr, "l.or") &&
    al_eq(xaAirVOpTag(a0), sym("var")) &&
    al_eq(xaAirVOpTag(a1), sym("var")) &&
    al_equal(al_str(xaAirVOpType(a0, valtbl)), "i64") &&
    al_equal(al_str(xaAirVOpType(a1, valtbl)), "i64"))) {
    return mapPut(defM, d0, [sym("or"), a0, a1]);
  } else {
    return xaAirOptR2RecMulDef(defM, d0, opstr, a0, a1, ca, cb, valtbl);
  }
}

/**
 * Matches associative constant folds for `l.or`/`l.and`/`l.xor`, chained constant shifts, and `(a | b) & mask`
 * where `b` has no bits in `mask`. Returns `(kind opnd val)` with kind in `'const`, `'copy`, or `'bin`, else nil.
 */
export function xaAirOptLMatchBitReassoc(opstr: unknown, a0: unknown, a1: unknown, ca: unknown, cb: unknown, defM: unknown, tag0M: unknown): unknown {
  const varFirst = (
    al_eq(xaAirVOpTag(a0), sym("var"))
      ? ((!(cb === null)) ? xaAirOptKbWordP(tail(cb)) : null)
      : null
  );
  const varSecond = (
    (!al_truthy(varFirst))
      ? (
        al_eq(xaAirVOpTag(a1), sym("var"))
          ? ((!(ca === null)) ? xaAirOptKbWordP(tail(ca)) : null)
          : null
      )
      : null
  );
  const vop = (al_truthy(varFirst) ? a0 : (al_truthy(varSecond) ? a1 : null));
  const k2 = (al_truthy(varFirst) ? tail(cb) : (al_truthy(varSecond) ? tail(ca) : null));
  const dv = ((vop === null) ? null : (defM.get(xaAirVOpArg1(vop)) ?? null));
  if ((dv === null)) {
    return null;
  } else if ((al_equal(opstr, "l.or") && al_eq(head(dv), sym("or-imm")))) {
    const c = xaAirOptKbOr(nth(2n, dv), k2);
    if ((c === -1n)) {
      return [sym("const"), null, -1n];
    } else if ((c === 0n)) {
      return [sym("copy"), nth(1n, dv), 0n];
    } else {
      return [sym("bin"), nth(1n, dv), c];
    }
  } else if ((al_equal(opstr, "l.and") && al_eq(head(dv), sym("and-imm")))) {
    const c = xaAirOptKbAnd(nth(2n, dv), k2);
    if ((c === 0n)) {
      return [sym("const"), null, 0n];
    } else if ((c === -1n)) {
      return [sym("copy"), nth(1n, dv), 0n];
    } else {
      return [sym("bin"), nth(1n, dv), c];
    }
  } else if ((al_equal(opstr, "l.xor") && al_eq(head(dv), sym("xor-imm")))) {
    const c = xaAirOptLXor64(nth(2n, dv), k2);
    if ((c === 0n)) {
      return [sym("copy"), nth(1n, dv), 0n];
    } else {
      return [sym("bin"), nth(1n, dv), c];
    }
  } else if ((al_equal(opstr, "l.and") &&
    al_eq(head(dv), sym("or-imm")) &&
    (xaAirOptKbAnd(nth(2n, dv), k2) === 0n))) {
    return [sym("bin"), nth(1n, dv), k2];
  } else if ((al_equal(opstr, "l.and") && al_eq(head(dv), sym("or")) && (k2 >= 0n) && (k2 <= 7n))) {
    if (al_truthy(xaAirOptLOpTag0P(nth(2n, dv), tag0M))) {
      return [sym("bin"), nth(1n, dv), k2];
    } else if (al_truthy(xaAirOptLOpTag0P(nth(1n, dv), tag0M))) {
      return [sym("bin"), nth(2n, dv), k2];
    } else {
      return null;
    }
  } else if ((al_truthy(varFirst) && al_equal(opstr, "l.shr") && al_eq(head(dv), sym("shr")))) {
    const s = al_wrap((nth(2n, dv) + xaAirOptKbShcount(k2)));
    if ((s >= 64n)) {
      return [sym("const"), null, 0n];
    } else {
      return [sym("bin"), nth(1n, dv), s];
    }
  } else if ((al_truthy(varFirst) && al_equal(opstr, "l.shl") && al_eq(head(dv), sym("shl")))) {
    const s = al_wrap((nth(2n, dv) + xaAirOptKbShcount(k2)));
    if ((s >= 64n)) {
      return [sym("const"), null, 0n];
    } else {
      return [sym("bin"), nth(1n, dv), s];
    }
  } else if ((al_truthy(varFirst) && al_equal(opstr, "l.sar") && al_eq(head(dv), sym("sar")))) {
    const s = al_wrap((nth(2n, dv) + xaAirOptKbShcount(k2)));
    return [sym("bin"), nth(1n, dv), ((s >= 64n) ? 63n : s)];
  } else {
    return null;
  }
}

/** Checks whether `s-op` computes `(l.shl 1 (l.ctz (l.not w-name)))` in `def-m`. */
// local
function xaAirOptLCtzSet0P(sOp: unknown, wName: unknown, defM: unknown): unknown {
  if ((!(al_eq(xaAirVOpTag(sOp), sym("var"))))) {
    return null;
  } else {
    const ds = (defM.get(xaAirVOpArg1(sOp)) ?? null);
    if ((pairp(ds) && al_eq(head(ds), sym("shl1")) && al_eq(xaAirVOpTag(nth(1n, ds)), sym("var")))) {
      const dc = (defM.get(xaAirVOpArg1(nth(1n, ds))) ?? null);
      if ((pairp(dc) && al_eq(head(dc), sym("ctz")) && al_eq(xaAirVOpTag(nth(1n, dc)), sym("var")))) {
        const dn = (defM.get(xaAirVOpArg1(nth(1n, dc))) ?? null);
        return (
          pairp(dn) &&
          (
            al_eq(head(dn), sym("not")) &&
            (al_eq(xaAirVOpTag(nth(1n, dn)), sym("var")) && al_equal(xaAirVOpArg1(nth(1n, dn)), wName))
          )
        );
      } else {
        return null;
      }
    } else {
      return null;
    }
  }
}

/** Checks whether `m-op` computes `(l.not (l.shl 1 (l.ctz w-name)))` in `def-m`. */
// local
function xaAirOptLCtzClr1P(mOp: unknown, wName: unknown, defM: unknown): unknown {
  if ((!(al_eq(xaAirVOpTag(mOp), sym("var"))))) {
    return null;
  } else {
    const dm = (defM.get(xaAirVOpArg1(mOp)) ?? null);
    if ((pairp(dm) && al_eq(head(dm), sym("not")) && al_eq(xaAirVOpTag(nth(1n, dm)), sym("var")))) {
      const ds = (defM.get(xaAirVOpArg1(nth(1n, dm))) ?? null);
      if ((pairp(ds) && al_eq(head(ds), sym("shl1")) && al_eq(xaAirVOpTag(nth(1n, ds)), sym("var")))) {
        const dc = (defM.get(xaAirVOpArg1(nth(1n, ds))) ?? null);
        return (
          pairp(dc) &&
          (
            al_eq(head(dc), sym("ctz")) &&
            (al_eq(xaAirVOpTag(nth(1n, dc)), sym("var")) && al_equal(xaAirVOpArg1(nth(1n, dc)), wName))
          )
        );
      } else {
        return null;
      }
    } else {
      return null;
    }
  }
}

/**
 * Matches exact 64-bit bit-twiddling identities:
 *   `w | (1 << ctz(~w))` -> `('set-low0 . w)` (`w | (w + 1)`),
 *   `w & ~(1 << ctz(w))` -> `('clr-low1 . w)` (`w & (w - 1)`).
 */
export function xaAirOptLMatchCtzBit(opstr: unknown, a0: unknown, a1: unknown, defM: unknown, valtbl: unknown): unknown {
  if ((!(al_eq(xaAirVOpTag(a0), sym("var")) && al_eq(xaAirVOpTag(a1), sym("var"))))) {
    return null;
  } else {
    const v0 = xaAirVOpArg1(a0);
    const v1 = xaAirVOpArg1(a1);
    if (al_equal(opstr, "l.or")) {
      if ((al_equal(al_str(xaAirVOpType(a0, valtbl)), "i64") &&
        al_truthy(xaAirOptLCtzSet0P(a1, v0, defM)))) {
        return cons(sym("set-low0"), a0);
      } else if ((al_equal(al_str(xaAirVOpType(a1, valtbl)), "i64") &&
        al_truthy(xaAirOptLCtzSet0P(a0, v1, defM)))) {
        return cons(sym("set-low0"), a1);
      } else {
        return null;
      }
    } else if (al_equal(opstr, "l.and")) {
      if ((al_equal(al_str(xaAirVOpType(a0, valtbl)), "i64") &&
        al_truthy(xaAirOptLCtzClr1P(a1, v0, defM)))) {
        return cons(sym("clr-low1"), a0);
      } else if ((al_equal(al_str(xaAirVOpType(a1, valtbl)), "i64") &&
        al_truthy(xaAirOptLCtzClr1P(a0, v1, defM)))) {
        return cons(sym("clr-low1"), a1);
      } else {
        return null;
      }
    } else {
      return null;
    }
  }
}

/** True when `op` is a pure `i64` arithmetic/bitwise/compare op whose non-imm32 `imm-i` operands can be CSE'd. */
// local
function xaAirOptCi64OpP(op: unknown): unknown {
  return (
    al_equal(op, "l.and")
      ? true
      : (
        al_equal(op, "l.or")
          ? true
          : (
            al_equal(op, "l.xor")
              ? true
              : (
                al_equal(op, "l.add")
                  ? true
                  : (al_equal(op, "l.sub") ? true : (al_equal(op, "l.mul") ? true : xaAirOptLCmpOpP(op)))
              )
          )
      )
  );
}

/** True when `opnd` is a signed 64-bit `imm-i` outside signed 32-bit range (requiring `movabs`/`mov r32` load). */
// local
function xaAirOptCi64BigImmP(opnd: unknown): unknown {
  return (
    al_eq(xaAirVOpTag(opnd), sym("imm-i"))
      ? (() => {
        const k = xaAirVOpArg1(opnd);
        return (
          al_truthy(xaAirOptKbWordP(k))
            ? (al_bool((k < -2147483648n)) || al_bool((k > 2147483647n)))
            : null
        );
      })()
      : null
  );
}

/** True when instruction `ins` is an eligible `i64` binop/cmp (excluding constant-form `l.add imm 0`). */
// local
function xaAirOptCi64InstOkP(ins: unknown, valtbl: unknown): unknown {
  const op = al_str(xaAirInstOp(ins));
  const dsts = xaAirInstDsts(ins);
  const args = xaAirInstArgs(ins);
  return (
    pairp(dsts)
      ? (
        (tail(dsts) === null)
          ? (
            pairp(args)
              ? (
                pairp(tail(args))
                  ? (
                    (tail(tail(args)) === null)
                      ? (
                        al_truthy(xaAirOptCi64OpP(op))
                          ? (
                            (!(al_equal(op, "l.add") && al_equal(nth(1n, args), [sym("imm-i"), 0n])))
                              ? (
                                al_equal(al_str(xaAirVParamType(head(dsts))), "i64")
                                  ? true
                                  : (
                                    al_equal(al_str(xaAirVParamType(head(dsts))), "b1")
                                      ? (
                                        al_truthy(xaAirOptLDpI64OpP(head(args), valtbl))
                                          ? xaAirOptLDpI64OpP(nth(1n, args), valtbl)
                                          : null
                                      )
                                      : null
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

/** Counts non-imm32 `imm-i` occurrences across eligible instructions of a block into `(cnt-m . ord-rev)`. */
// local
function xaAirOptCi64Count(insts: readonly unknown[], i: bigint, n: bigint, valtbl: unknown, cntM: unknown, ordRev: unknown): unknown {
  if ((i >= n)) {
    return cons(cntM, reverse(ordRev));
  } else {
    const ins = al_vec_ref(insts, i);
    if ((!(al_truthy(xaAirOptCi64InstOkP(ins, valtbl))))) {
      return xaAirOptCi64Count(insts, al_wrap((i + 1n)), n, valtbl, cntM, ordRev);
    } else {
      const args = xaAirInstArgs(ins);
      const a0 = head(args);
      const a1 = nth(1n, args);
      const r1 = (
        al_truthy(xaAirOptCi64BigImmP(a0))
          ? (() => {
            const k = xaAirVOpArg1(a0);
            const c = (cntM.get(k) ?? null);
            return cons(
              mapPut(cntM, k, al_wrap((((c === null) ? 0n : c) + 1n))),
              ((c === null) ? cons(k, ordRev) : ordRev)
            );
          })()
          : cons(cntM, ordRev)
      );
      const r2 = (
        al_truthy(xaAirOptCi64BigImmP(a1))
          ? (() => {
            const k = xaAirVOpArg1(a1);
            const c = (head(r1).get(k) ?? null);
            return cons(
              mapPut(head(r1), k, al_wrap((((c === null) ? 0n : c) + 1n))),
              ((c === null) ? cons(k, tail(r1)) : tail(r1))
            );
          })()
          : r1
      );
      return xaAirOptCi64Count(insts, al_wrap((i + 1n)), n, valtbl, head(r2), tail(r2));
    }
  }
}

/** Selects up to `lim` non-imm32 constants occurring >= 2 times in a block, mapping `k -> fresh-var`. */
// local
function xaAirOptCi64Pick(ks: unknown, cntM: unknown, valtbl: unknown, id: unknown, lim: bigint, km: unknown): unknown {
  if (((ks === null) || (lim <= 0n))) {
    return cons(km, id);
  } else {
    const k = head(ks);
    const c = (cntM.get(k) ?? null);
    if (((!(c === null)) && (c >= 2n))) {
      const fr = xaAirOptFreshVar("_c64_", id, valtbl);
      return xaAirOptCi64Pick(tail(ks), cntM, valtbl, tail(fr), al_wrap((lim - 1n)), mapPut(km, k, head(fr)));
    } else {
      return xaAirOptCi64Pick(tail(ks), cntM, valtbl, id, lim, km);
    }
  }
}

/**
 * Rewrites the instructions `insts[i..n)` onto `acc` (reversed), materializing each chosen constant right before its
 * first use.
 */
// local
function xaAirOptCi64RwInsts(insts: readonly unknown[], i: bigint, n: bigint, valtbl: unknown, km: unknown, emitted: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    const ins = al_vec_ref(insts, i);
    if ((!(al_truthy(xaAirOptCi64InstOkP(ins, valtbl))))) {
      return xaAirOptCi64RwInsts(insts, al_wrap((i + 1n)), n, valtbl, km, emitted, cons(ins, acc));
    } else {
      const args = xaAirInstArgs(ins);
      const a0 = head(args);
      const a1 = nth(1n, args);
      const v0 = (al_truthy(xaAirOptCi64BigImmP(a0)) ? (km.get(xaAirVOpArg1(a0)) ?? null) : null);
      const v1 = (al_truthy(xaAirOptCi64BigImmP(a1)) ? (km.get(xaAirVOpArg1(a1)) ?? null) : null);
      const acc0 = (
        ((!(v0 === null)) && (!emitted.has(v0)))
          ? cons(
            xaAirMkInst([[v0, "i64"]], "l.add", [a0, [sym("imm-i"), 0n]], null, xaAirInstSrc(ins), null),
            acc
          )
          : acc
      );
      const em0 = ((!(v0 === null)) ? mapPut(emitted, v0, true) : emitted);
      const acc1 = (
        ((!(v1 === null)) && (!em0.has(v1)))
          ? cons(
            xaAirMkInst([[v1, "i64"]], "l.add", [a1, [sym("imm-i"), 0n]], null, xaAirInstSrc(ins), null),
            acc0
          )
          : acc0
      );
      const em1 = ((!(v1 === null)) ? mapPut(em0, v1, true) : em0);
      const nins = (
        ((v0 === null) && (v1 === null))
          ? ins
          : xaAirMkInst(
            xaAirInstDsts(ins),
            xaAirInstOp(ins),
            [((v0 === null) ? a0 : [sym("var"), v0]), ((v1 === null) ? a1 : [sym("var"), v1])],
            xaAirInstFacts(ins),
            xaAirInstSrc(ins),
            xaAirInstAttrs(ins)
          )
      );
      return xaAirOptCi64RwInsts(insts, al_wrap((i + 1n)), n, valtbl, km, em1, cons(nins, acc1));
    }
  }
}

/**
 * True when `ins` ends a constant-sharing run: a call, an allocation, a barrier store or a region/safepoint AIR-H op
 * (xa-air-l-r1w-call-ins-p, except the code-free `h.const` and `h.refine`). A shared constant live across one would
 * take a callee-saved register or a spill and reload, which cost more than a second `movabs`, and alien-ir-verify
 * treats a raw spill slot left unscanned across a GC call as stale, so an `l.and` by a constant reloaded there no
 * longer proves the `tag0` of the fixnum it builds (R1 at a later GC root count).
 */
// local
function xaAirOptCi64BarrierP(ins: unknown): unknown {
  const o = al_str(xaAirInstOp(ins));
  return (
    (!(al_equal(o, "h.const")))
      ? ((!(al_equal(o, "h.refine"))) ? xaAirLR1wCallInsP(ins) : null)
      : null
  );
}

/** Index of the first instruction of `insts[i..n)` that ends a constant-sharing run (xa-air-opt-ci64-barrier-p), or `n`. */
// local
function xaAirOptCi64RunEnd(insts: readonly unknown[], i: bigint, n: bigint): bigint {
  if ((i >= n)) {
    return n;
  } else if (al_truthy(xaAirOptCi64BarrierP(al_vec_ref(insts, i)))) {
    return i;
  } else {
    return xaAirOptCi64RunEnd(insts, al_wrap((i + 1n)), n);
  }
}

/**
 * Rewrites `insts[i..n)` onto `acc` (reversed) one barrier-free run at a time, each run sharing only its own repeated
 * constants (at most 2, xa-air-opt-ci64-pick) and each barrier copied unchanged: `(acc id changed)`.
 */
// local
function xaAirOptCi64Runs(insts: readonly unknown[], i: bigint, n: bigint, valtbl: unknown, id: unknown, acc: unknown, chg: unknown): unknown {
  if ((i >= n)) {
    return [acc, id, chg];
  } else {
    const e = xaAirOptCi64RunEnd(insts, i, n);
    const cr = xaAirOptCi64Count(insts, i, e, valtbl, new Map(), null);
    const pr = xaAirOptCi64Pick(tail(cr), head(cr), valtbl, id, 2n, new Map());
    const km = head(pr);
    const acc1 = xaAirOptCi64RwInsts(insts, i, e, valtbl, km, new Map(), acc);
    return xaAirOptCi64Runs(insts, al_wrap((e + 1n)), n, valtbl, tail(pr), ((e < n) ? cons(al_vec_ref(insts, e), acc1) : acc1), (al_truthy(chg) ? chg : al_bool((al_len(km) > 0n))));
  }
}

/** True when some constant of `ks` occurs at least twice in `cnt-m` (xa-air-opt-ci64-count), so a run may share it. */
// local
function xaAirOptCi64RepP(ks: unknown, cntM: unknown): unknown {
  if ((ks === null)) {
    return null;
  } else if (((cntM.get(head(ks)) ?? null) >= 2n)) {
    return true;
  } else {
    return xaAirOptCi64RepP(tail(ks), cntM);
  }
}

/** Zero-alloc pre-check: true when `insts` contains at least 2 non-imm32 `imm-i` operands (needed for intra-block CSE). */
// local
function xaAirOptCi64Has2P(insts: readonly unknown[], i: bigint, n: bigint, seen: bigint): boolean {
  if ((seen >= 2n)) {
    return true;
  } else if ((i >= n)) {
    return null;
  } else {
    const args = xaAirInstArgs(al_vec_ref(insts, i));
    const s1 = (
      (pairp(args) && pairp(tail(args)) && (tail(tail(args)) === null))
        ? al_wrap((seen + al_wrap(((al_truthy(xaAirOptCi64BigImmP(head(args))) ? 1n : 0n) + (al_truthy(xaAirOptCi64BigImmP(head(tail(args)))) ? 1n : 0n)))))
        : seen
    );
    return xaAirOptCi64Has2P(insts, al_wrap((i + 1n)), n, s1);
  }
}

/** Copies unchanged blocks `0..end-1` in reverse onto `acc` on the first edited block in `xa-air-opt-ci64-blks`. */
export function xaAirOptCi64BlkPfx(blocks: readonly unknown[], i: bigint, end: bigint, acc: unknown): unknown {
  if ((i >= end)) {
    return acc;
  } else {
    return xaAirOptCi64BlkPfx(blocks, al_wrap((i + 1n)), end, cons(al_vec_ref(blocks, i), acc));
  }
}

/**
 * Walks blocks `b..nb-1` materializing the non-imm32 `imm-i` constants repeated within one barrier-free run of a
 * block (xa-air-opt-ci64-runs), skipping map/list allocations on blocks without at least two big immediates.
 */
// local
function xaAirOptCi64Blks(blocks: readonly unknown[], b: bigint, nb: bigint, valtbl: unknown, id: unknown, acc: unknown, chg: unknown): unknown {
  if ((b >= nb)) {
    return cons((al_truthy(chg) ? xaAirListToVec(reverse(acc)) : blocks), chg);
  } else {
    const blk = al_vec_ref(blocks, b);
    const insts = xaAirBlkInsts(blk);
    const ni = al_len(insts);
    const r = (
      ((ni < 2n) || (!(al_truthy(xaAirOptCi64Has2P(insts, 0n, ni, 0n)))))
        ? null
        : (() => {
          const cr = xaAirOptCi64Count(insts, 0n, ni, valtbl, new Map(), null);
          if (al_truthy(xaAirOptCi64RepP(tail(cr), head(cr)))) {
            return xaAirOptCi64Runs(insts, 0n, ni, valtbl, id, null, null);
          } else {
            return null;
          }
        })()
    );
    if (((r === null) || (!(al_truthy(nth(2n, r)))))) {
      return xaAirOptCi64Blks(blocks, al_wrap((b + 1n)), nb, valtbl, ((r === null) ? id : nth(1n, r)), (al_truthy(chg) ? cons(blk, acc) : acc), chg);
    } else {
      const pfx = (al_truthy(chg) ? acc : xaAirOptCi64BlkPfx(blocks, 0n, b, null));
      return xaAirOptCi64Blks(blocks, al_wrap((b + 1n)), nb, valtbl, nth(1n, r), cons(
        xaAirMkBlk(
          b,
          xaAirBlkName(blk),
          xaAirBlkParams(blk),
          xaAirListToVec(reverse(nth(0n, r))),
          xaAirBlkTerm(blk),
          xaAirBlkAttrs(blk)
        ),
        pfx
      ), true);
    }
  }
}

/**
 * Intra-block CSE for non-imm32 64-bit `imm-i` constants repeated between two calls or safepoints (max 2 per run,
 * xa-air-opt-ci64-barrier-p), avoiding repeated `movabs` without keeping a constant live across a call.
 */
export function xaAirOptLCseImm64Fn(fn: unknown): unknown {
  const blocks = xaAirFnBlocks(fn);
  const nb = al_len(blocks);
  if ((nb === 0n)) {
    return fn;
  } else {
    const r = xaAirOptCi64Blks(blocks, 0n, nb, xaAirFnValtbl(fn), 0n, null, null);
    if ((tail(r) === null)) {
      return fn;
    } else {
      return xaAirOptRebuildFnBi(fn, head(r), xaAirFnBlkidx(fn));
    }
  }
}

/** Collects entry-block `i64` parameter names into a map. */
// local
function xaAirOptUsEntryI64(params: unknown, m: unknown): unknown {
  if ((params === null)) {
    return m;
  } else {
    const p = head(params);
    return xaAirOptUsEntryI64(tail(params), (al_truthy(xaAirVTypeIsP(xaAirVParamType(p), "i64")) ? mapPut(m, xaAirVParamName(p), true) : m));
  }
}

/** Returns `(v . k)` when block `blk` tests `(l.lt (var v) (imm-i k))` (`v` in `e64`, `1 <= k <= 4096`) in its `br`, else nil. */
// local
function xaAirOptUsBlkGuard(blk: unknown, e64: unknown): unknown {
  const tm = xaAirBlkTerm(blk);
  if ((!((!(tm === null)) &&
    al_equal(al_str(xaAirTermOp(tm)), "br") &&
    pairp(xaAirTermArgs(tm)) &&
    al_eq(xaAirVOpTag(head(xaAirTermArgs(tm))), sym("var"))))) {
    return null;
  } else {
    const cn = xaAirVOpArg1(head(xaAirTermArgs(tm)));
    const insts = xaAirBlkInsts(blk);
    return xaAirOptUsFindLt(insts, al_wrap((al_len(insts) - 1n)), cn, e64);
  }
}

/** Scans block `insts` backwards for `(= (cn b1) (l.lt (var v) (imm-i k)))` with `v` in `e64` and `1 <= k <= 4096`. */
// local
function xaAirOptUsFindLt(insts: readonly unknown[], i: bigint, cn: unknown, e64: unknown): unknown {
  if ((i < 0n)) {
    return null;
  } else {
    const ins = al_vec_ref(insts, i);
    const ds = xaAirInstDsts(ins);
    if ((pairp(ds) && (tail(ds) === null) && al_equal(xaAirVDstName(head(ds)), cn))) {
      const args = xaAirInstArgs(ins);
      if ((al_equal(al_str(xaAirInstOp(ins)), "l.lt") &&
        pairp(args) &&
        pairp(tail(args)) &&
        al_eq(xaAirVOpTag(head(args)), sym("var")) &&
        e64.has(xaAirVOpArg1(head(args))) &&
        al_eq(xaAirVOpTag(nth(1n, args)), sym("imm-i")))) {
        const k = xaAirVOpArg1(nth(1n, args));
        if ((numberp(k) && (!f64p(k)) && (k >= 1n) && (k <= 4096n))) {
          return cons(xaAirVOpArg1(head(args)), k);
        } else {
          return null;
        }
      } else {
        return null;
      }
    } else {
      return xaAirOptUsFindLt(insts, al_wrap((i - 1n)), cn, e64);
    }
  }
}

/** Scans blocks `b..nb-1` validating no `handler`/`switch`/`h.case`/`h.catch.enter` and grouping `(v . k)` guard sites. */
// local
function xaAirOptUsScan(blocks: readonly unknown[], b: bigint, nb: bigint, e64: unknown, grp: unknown, ord: unknown): unknown {
  if ((b >= nb)) {
    return cons(grp, reverse(ord));
  } else {
    const blk = al_vec_ref(blocks, b);
    const attrs = xaAirBlkAttrs(blk);
    const tm = xaAirBlkTerm(blk);
    const top = ((tm === null) ? "" : al_str(xaAirTermOp(tm)));
    if ((al_truthy(xaAirOptTagsHasP(attrs, "handler")) ||
      al_equal(top, "switch") ||
      al_truthy(xaAirOptUsHasAbnP(xaAirBlkInsts(blk), 0n, al_len(xaAirBlkInsts(blk)))))) {
      return null;
    } else {
      const g = (
        ((b === 0n) || al_truthy(xaAirOptTagsHasP(attrs, "cold")))
          ? null
          : xaAirOptUsBlkGuard(blk, e64)
      );
      if ((g === null)) {
        return xaAirOptUsScan(blocks, al_wrap((b + 1n)), nb, e64, grp, ord);
      } else {
        const key = (head(g) + ":" + al_str(tail(g)));
        const prev = (grp.get(key) ?? null);
        return xaAirOptUsScan(blocks, al_wrap((b + 1n)), nb, e64, mapPut(grp, key, ((prev === null) ? [head(g), tail(g), [b]] : [head(g), tail(g), cons(b, nth(2n, prev))])), ((prev === null) ? cons(key, ord) : ord));
      }
    }
  }
}

/** True when any instruction in `insts[i..n)` is `h.case`/`h.catch.enter`, volatile/fence I/O, or carries facts. */
// local
function xaAirOptUsHasAbnP(insts: readonly unknown[], i: bigint, n: bigint): unknown {
  if ((i >= n)) {
    return null;
  } else {
    const ins = al_vec_ref(insts, i);
    const op = al_str(xaAirInstOp(ins));
    if ((al_equal(op, "h.case") ||
      al_equal(op, "h.catch.enter") ||
      al_equal(op, "l.load.vol") ||
      al_equal(op, "l.store.vol") ||
      al_equal(op, "l.fence") ||
      (!(xaAirInstFacts(ins) === null)))) {
      return true;
    } else {
      return xaAirOptUsHasAbnP(insts, al_wrap((i + 1n)), n);
    }
  }
}

/** First candidate `(v k bids)` from `ks` appearing in >= 2 non-cold blocks, else nil. */
// local
function xaAirOptUsPick(ks: unknown, grp: unknown): unknown {
  if ((ks === null)) {
    return null;
  } else {
    const ent = (grp.get(head(ks)) ?? null);
    if (((!(ent === null)) && pairp(tail(nth(2n, ent))))) {
      return ent;
    } else {
      return xaAirOptUsPick(tail(ks), grp);
    }
  }
}

/** Lowest common dominator of two blocks `a` and `b` using `idom` and `rpo-pos`. */
// local
function xaAirOptUsLca2(a: bigint, b: bigint, idom: unknown, rpoPos: unknown, fuel: bigint): bigint {
  if ((a === b)) {
    return a;
  } else if ((fuel <= 0n)) {
    return 0n;
  } else {
    const ra = xaAirOptRnGet(rpoPos, a);
    const rb = xaAirOptRnGet(rpoPos, b);
    if (((ra === null) || (rb === null))) {
      return 0n;
    } else if ((ra > rb)) {
      const pa = (idom.get(a) ?? null);
      if (((pa === null) || (pa === a))) {
        return 0n;
      } else {
        return xaAirOptUsLca2(pa, b, idom, rpoPos, al_wrap((fuel - 1n)));
      }
    } else {
      const pb = (idom.get(b) ?? null);
      if (((pb === null) || (pb === b))) {
        return 0n;
      } else {
        return xaAirOptUsLca2(a, pb, idom, rpoPos, al_wrap((fuel - 1n)));
      }
    }
  }
}

/** Lowest common dominator of block list `bs`. */
// local
function xaAirOptUsLca(bs: unknown, cur: unknown, idom: unknown, rpoPos: unknown, fuel: bigint): bigint {
  if ((bs === null)) {
    return cur;
  } else {
    return xaAirOptUsLca(tail(bs), xaAirOptUsLca2(cur, head(bs), idom, rpoPos, fuel), idom, rpoPos, fuel);
  }
}

/** Collects all blocks `b..nb-1` dominated by `s` into map `reg-m`, verifying block params carry no facts. */
// local
function xaAirOptUsDomSet(blocks: readonly unknown[], b: bigint, nb: bigint, s: bigint, idom: unknown, regM: unknown): unknown {
  if ((b >= nb)) {
    return regM;
  } else if (al_truthy(xaAirVDomP(s, b, idom))) {
    if (al_truthy(xaAirOptUsParamsFactsP(xaAirBlkParams(al_vec_ref(blocks, b))))) {
      return null;
    } else {
      return xaAirOptUsDomSet(blocks, al_wrap((b + 1n)), nb, s, idom, mapPut(regM, b, true));
    }
  } else {
    return xaAirOptUsDomSet(blocks, al_wrap((b + 1n)), nb, s, idom, regM);
  }
}

/** True when any block parameter carries refinement facts. */
export function xaAirOptUsParamsFactsP(ps: unknown): unknown {
  if ((ps === null)) {
    return null;
  } else if ((!(xaAirVParamFacts(head(ps)) === null))) {
    return true;
  } else {
    return xaAirOptUsParamsFactsP(tail(ps));
  }
}

/** True when no string in `ks` begins with `pfx`. */
// local
function xaAirOptUsPfxFreeP(ks: unknown, pfx: unknown): unknown {
  if ((ks === null)) {
    return true;
  } else if (((al_len(head(ks)) >= al_len(pfx)) && al_equal(al_sub(head(ks), 0n, al_len(pfx)), pfx))) {
    return null;
  } else {
    return xaAirOptUsPfxFreeP(tail(ks), pfx);
  }
}

/** Picks prefix `"us<k>#"` unused as a prefix by any block name in `blkidx` or SSA var in `valtbl`. */
// local
function xaAirOptUsPickPfx(k: bigint, blkidx: unknown, valtbl: unknown): unknown {
  const pfx = ("us" + al_str(k) + "#");
  if ((al_truthy(xaAirOptUsPfxFreeP(mapKeys(blkidx), pfx)) &&
    al_truthy(xaAirOptUsPfxFreeP(mapKeys(valtbl), pfx)))) {
    return pfx;
  } else {
    return xaAirOptUsPickPfx(al_wrap((k + 1n)), blkidx, valtbl);
  }
}

/** Builds `(bren-m . vren-m)` renaming maps for every block and SSA definition inside `reg-m`. */
// local
function xaAirOptUsRenMaps(blocks: readonly unknown[], b: bigint, nb: bigint, regM: unknown, pfx: unknown, bren: unknown, vren: unknown): unknown {
  if ((b >= nb)) {
    return cons(bren, vren);
  } else if ((!regM.has(b))) {
    return xaAirOptUsRenMaps(blocks, al_wrap((b + 1n)), nb, regM, pfx, bren, vren);
  } else {
    const blk = al_vec_ref(blocks, b);
    const bren1 = mapPut(bren, xaAirBlkName(blk), (pfx + xaAirBlkName(blk)));
    const vren1 = xaAirOptUsRenParams(xaAirBlkParams(blk), pfx, vren);
    const insts = xaAirBlkInsts(blk);
    const vren2 = xaAirOptUsRenInsts(insts, 0n, al_len(insts), pfx, vren1);
    return xaAirOptUsRenMaps(blocks, al_wrap((b + 1n)), nb, regM, pfx, bren1, vren2);
  }
}

/** Adds param-name renamings `pn -> (var (cat pfx pn))` to `vren`. */
// local
function xaAirOptUsRenParams(ps: unknown, pfx: unknown, vren: unknown): unknown {
  if ((ps === null)) {
    return vren;
  } else {
    const pn = xaAirVParamName(head(ps));
    return xaAirOptUsRenParams(tail(ps), pfx, mapPut(vren, pn, [sym("var"), (pfx + pn)]));
  }
}

/** Adds instruction-dst renamings `dn -> (var (cat pfx dn))` to `vren`. */
// local
function xaAirOptUsRenInsts(insts: readonly unknown[], i: bigint, n: bigint, pfx: unknown, vren: unknown): unknown {
  if ((i >= n)) {
    return vren;
  } else {
    return xaAirOptUsRenInsts(insts, al_wrap((i + 1n)), n, pfx, xaAirOptUsRenDsts(xaAirInstDsts(al_vec_ref(insts, i)), pfx, vren));
  }
}

/** Adds one instruction's destination names to `vren`. */
// local
function xaAirOptUsRenDsts(ds: unknown, pfx: unknown, vren: unknown): unknown {
  if ((ds === null)) {
    return vren;
  } else {
    const dn = xaAirVDstName(head(ds));
    return xaAirOptUsRenDsts(tail(ds), pfx, mapPut(vren, dn, [sym("var"), (pfx + dn)]));
  }
}

/** Renames `(name type ...)` param or dst tuples with `pfx`. */
// local
function xaAirOptUsPfxDefs(ds: unknown, pfx: unknown, acc: unknown): unknown {
  if ((ds === null)) {
    return reverse(acc);
  } else {
    return xaAirOptUsPfxDefs(tail(ds), pfx, cons(cons((pfx + head(head(ds))), tail(head(ds))), acc));
  }
}

/** Clones an operand tree renaming vars via `vren` and `blk-ref` targets via `bren`. */
// local
function xaAirOptUsCloneOp(o: unknown, vren: unknown, bren: unknown): unknown {
  if ((!pairp(o))) {
    return o;
  } else {
    const tg = head(o);
    if (al_eq(tg, sym("var"))) {
      const h = (vren.get(nth(1n, o)) ?? null);
      if ((h === null)) {
        return o;
      } else {
        return h;
      }
    } else if (al_eq(tg, sym("blk-ref"))) {
      const nh = (bren.get(nth(1n, o)) ?? null);
      return [
        sym("blk-ref"),
        ((nh === null) ? nth(1n, o) : nh),
        xaAirOptUsCloneOps(nth(2n, o), vren, bren, null)
      ];
    } else {
      return o;
    }
  }
}

/** Clones an operand list via `xa-air-opt-us-clone-op`. */
// local
function xaAirOptUsCloneOps(ops: unknown, vren: unknown, bren: unknown, acc: unknown): unknown {
  if ((ops === null)) {
    return reverse(acc);
  } else {
    return xaAirOptUsCloneOps(tail(ops), vren, bren, cons(xaAirOptUsCloneOp(head(ops), vren, bren), acc));
  }
}

/** Clones one block's instruction vector with renamed dsts and operands. */
// local
function xaAirOptUsCloneInsts(insts: readonly unknown[], i: bigint, n: bigint, pfx: unknown, vren: unknown, bren: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return xaAirListToVec(reverse(acc));
  } else {
    const ins = al_vec_ref(insts, i);
    return xaAirOptUsCloneInsts(insts, al_wrap((i + 1n)), n, pfx, vren, bren, cons(
      xaAirMkInst(
        xaAirOptUsPfxDefs(xaAirInstDsts(ins), pfx, null),
        xaAirInstOp(ins),
        xaAirOptUsCloneOps(xaAirInstArgs(ins), vren, bren, null),
        null,
        xaAirInstSrc(ins),
        xaAirInstAttrs(ins)
      ),
      acc
    ));
  }
}

/** Rewrites outside-region blocks to redirect `sname -> gname`, and builds cold clones of `reg-m`. */
// local
function xaAirOptUsAssemble(blocks: readonly unknown[], b: bigint, nb: bigint, regM: unknown, sname: unknown, gname: unknown, pfx: unknown, bren: unknown, vren: unknown, hotAcc: unknown, coldAcc: unknown): unknown {
  if ((b >= nb)) {
    return cons(reverse(hotAcc), reverse(coldAcc));
  } else {
    const blk = al_vec_ref(blocks, b);
    if ((!regM.has(b))) {
      const tm = xaAirBlkTerm(blk);
      const ntm = (
        (tm === null)
          ? null
          : xaAirMkTerm(
            xaAirTermOp(tm),
            xaAirOptUsCloneOps(xaAirTermArgs(tm), new Map(), mapPut(new Map(), sname, gname), null),
            xaAirTermSrc(tm),
            xaAirTermAttrs(tm)
          )
      );
      const nblk = xaAirMkBlk(b, xaAirBlkName(blk), xaAirBlkParams(blk), xaAirBlkInsts(blk), ntm, xaAirBlkAttrs(blk));
      return xaAirOptUsAssemble(blocks, al_wrap((b + 1n)), nb, regM, sname, gname, pfx, bren, vren, cons(nblk, hotAcc), coldAcc);
    } else {
      const tm = xaAirBlkTerm(blk);
      const ctm = (
        (tm === null)
          ? null
          : xaAirMkTerm(
            xaAirTermOp(tm),
            xaAirOptUsCloneOps(xaAirTermArgs(tm), vren, bren, null),
            xaAirTermSrc(tm),
            xaAirTermAttrs(tm)
          )
      );
      const attrs = xaAirBlkAttrs(blk);
      const cattrs = (al_truthy(xaAirOptTagsHasP(attrs, "cold")) ? attrs : cons("cold", attrs));
      const cblk = xaAirMkBlk(
        -1n,
        (bren.get(xaAirBlkName(blk)) ?? null),
        xaAirOptUsPfxDefs(xaAirBlkParams(blk), pfx, null),
        xaAirOptUsCloneInsts(xaAirBlkInsts(blk), 0n, al_len(xaAirBlkInsts(blk)), pfx, vren, bren, null),
        ctm,
        cattrs
      );
      return xaAirOptUsAssemble(blocks, al_wrap((b + 1n)), nb, regM, sname, gname, pfx, bren, vren, cons(blk, hotAcc), cons(cblk, coldAcc));
    }
  }
}

/**
 * Unswitches repeated entry-parameter length guards `(l.lt v K)` in `no-tc` raw functions by placing a single
 * dominating guard at the lowest common dominator `S` and cloning `S`'s dominated subtree as cold (`v < K`).
 */
export function xaAirOptLUnswitchFn(fn: unknown): unknown {
  const blocks = xaAirFnBlocks(fn);
  const nb = al_len(blocks);
  if (((nb < 4n) || (nb > 128n) || (!(al_truthy(xaAirVHasAttrP(xaAirFnAttrs(fn), "no-tc")))))) {
    return fn;
  } else {
    const e64 = xaAirOptUsEntryI64(xaAirBlkParams(al_vec_ref(blocks, 0n)), new Map());
    const sc = ((al_len(e64) === 0n) ? null : xaAirOptUsScan(blocks, 0n, nb, e64, new Map(), null));
    const cand = ((sc === null) ? null : xaAirOptUsPick(tail(sc), head(sc)));
    if ((cand === null)) {
      return fn;
    } else {
      const v = nth(0n, cand);
      const k = nth(1n, cand);
      const bids = nth(2n, cand);
      const blkidx = xaAirFnBlkidx(fn);
      const pri = xaAirOptBlksPri(blocks, blkidx);
      const rpo = nth(1n, pri);
      const idom = nth(2n, pri);
      const dom = ((nb > 4n) ? xaAirVDomEuler(idom, nb) : idom);
      const rpoPos = xaAirOptBuildRpoNum(rpo, 0n, new Map());
      const s = xaAirOptUsLca(tail(bids), head(bids), idom, rpoPos, al_wrap((nb + 2n)));
      const regM = ((s <= 0n) ? null : xaAirOptUsDomSet(blocks, 0n, nb, s, dom, new Map()));
      if (((regM === null) || (al_len(regM) > 80n))) {
        return fn;
      } else {
        const pfx = xaAirOptUsPickPfx(0n, blkidx, xaAirFnValtbl(fn));
        const sblk = al_vec_ref(blocks, s);
        const sname = xaAirBlkName(sblk);
        const gname = (pfx + "guard");
        const cnm = (pfx + "c");
        const gparams = xaAirOptUsPfxDefs(xaAirBlkParams(sblk), (pfx + "p_"), null);
        const gargs = xaAirSroaParamVars(gparams, null);
        const rm = xaAirOptUsRenMaps(blocks, 0n, nb, regM, pfx, new Map(), new Map());
        const bren = head(rm);
        const vren = tail(rm);
        const gblk = xaAirMkBlk(
          -1n,
          gname,
          gparams,
          [xaAirMkInst([[cnm, "b1"]], "l.lt", [[sym("var"), v], [sym("imm-i"), k]], null, null, null)],
          xaAirMkTerm(
            "br",
            [
              [sym("var"), cnm],
              [sym("blk-ref"), (bren.get(sname) ?? null), gargs],
              [sym("blk-ref"), sname, gargs]
            ],
            null,
            null
          ),
          null
        );
        const ab = xaAirOptUsAssemble(blocks, 0n, nb, regM, sname, gname, pfx, bren, vren, null, null);
        const allBlks = xaAirListToVec(xaAppendFast(head(ab), cons(gblk, tail(ab))));
        return xaAirOptLFnCore(xaAirOptRebuildFn(fn, allBlks));
      }
    }
  }
}

/** Bit pattern of the binary64 constant 2.0, the multiplier that `l.fmul x 2.0` -> `l.fadd x x` removes. */
export function xaAirOptKbF64TwoBits(): unknown {
  return 4611686018427387904n;
}

/** 2^52, the weight of the lowest biased-exponent bit of a binary64 pattern. */
export function xaAirOptKbF64P52(): unknown {
  return 4503599627370496n;
}

/**
 * Fields `(neg e m)` of a signed 64-bit binary64 pattern: the sign flag, the biased exponent 0..2047 and the 52
 * significand bits.
 */
export function xaAirOptKbF64Fields(b: unknown): unknown {
  const neg = al_bool((b < 0n));
  const mag = (al_truthy(neg) ? (b + xaAirOptKbTwo63()) : b);
  const e = al_div(mag, xaAirOptKbF64P52());
  return [neg, e, (mag - (e * xaAirOptKbF64P52()))];
}

/**
 * Exact binary64 value of a signed 64-bit pattern, or nil for a NaN pattern. Only power-of-two scaling of an integer
 * below 2^53 is used (xa-be-a64-f64-ldexp), and every intermediate value is representable, so no step rounds.
 */
export function xaAirOptKbF64OfBits(b: unknown): unknown {
  const fl = xaAirOptKbF64Fields(b);
  const e = nth(1n, fl);
  const m = nth(2n, fl);
  if (((e === 2047n) && (!(m === 0n)))) {
    return null;
  } else {
    const v = ((e === 2047n) ? f64("inf") : ((e === 0n) ? xaBeA64F64Ldexp(f64(m), -1074n) : xaBeA64F64Ldexp(f64((m + xaAirOptKbF64P52())), (e - 1075n))));
    if (al_truthy(nth(0n, fl))) {
      return (v * f64(-1n));
    } else {
      return v;
    }
  }
}

/**
 * Pattern of 1/c for a constant pattern c = +-2^k with -1022 <= k <= 1022 (zero significand, biased exponent e in
 * 1..2045, so 1/c = +-2^-k has biased exponent 2046 - e and is normal too), or nil for any other pattern.
 */
export function xaAirOptKbF64RecipPow2(b: unknown): unknown {
  const fl = xaAirOptKbF64Fields(b);
  const e = nth(1n, fl);
  if (((!(nth(2n, fl) === 0n)) || (e < 1n) || (e > 2045n))) {
    return null;
  } else {
    const r = ((2046n - e) * xaAirOptKbF64P52());
    if (al_truthy(nth(0n, fl))) {
      return (r - xaAirOptKbTwo63());
    } else {
      return r;
    }
  }
}

/** Pattern of a folded result, or nil when it is a NaN (whose sign is target-specific). */
export function xaAirOptKbF64Result(r: unknown): unknown {
  if ((r === r)) {
    return xaBeA64F64ToBits(r);
  } else {
    return null;
  }
}

/**
 * Folds `l.fadd`/`l.fsub`/`l.fmul`/`l.fdiv` over two constant patterns with the compiler's IEEE-754 arithmetic, or
 * nil when an operand or the result is a NaN.
 */
export function xaAirOptKbF64Bin(opstr: unknown, ba: unknown, bb: unknown): unknown {
  const x = xaAirOptKbF64OfBits(ba);
  const y = xaAirOptKbF64OfBits(bb);
  if (((x === null) || (y === null))) {
    return null;
  } else if (al_equal(opstr, "l.fadd")) {
    return xaAirOptKbF64Result((x + y));
  } else if (al_equal(opstr, "l.fsub")) {
    return xaAirOptKbF64Result((x - y));
  } else if (al_equal(opstr, "l.fmul")) {
    return xaAirOptKbF64Result((x * y));
  } else {
    return xaAirOptKbF64Result((x / y));
  }
}

/**
 * Folds `l.fsqrt` of a constant pattern (correctly rounded on every host; sqrt(-0) = -0), or nil for a NaN operand or
 * a negative one (NaN result).
 */
export function xaAirOptKbF64Sqrt(ba: unknown): unknown {
  const x = xaAirOptKbF64OfBits(ba);
  if ((x === null)) {
    return null;
  } else {
    return xaAirOptKbF64Result(f64sqrt(x));
  }
}

/**
 * Truth ('true or 'false) of `l.fcmp pred` over two non-NaN constant patterns, or nil for a NaN operand or an unknown
 * predicate. With no NaN, every ordered and unordered predicate reduces to the plain comparison (x <= y is not y < x).
 */
export function xaAirOptKbF64Cmp(pred: unknown, ba: unknown, bb: unknown): unknown {
  const x = xaAirOptKbF64OfBits(ba);
  const y = xaAirOptKbF64OfBits(bb);
  if (((x === null) || (y === null))) {
    return null;
  } else if ((al_equal(pred, "olt") || al_equal(pred, "lt"))) {
    if ((x < y)) {
      return sym("true");
    } else {
      return sym("false");
    }
  } else if ((al_equal(pred, "ogt") || al_equal(pred, "gt"))) {
    if ((y < x)) {
      return sym("true");
    } else {
      return sym("false");
    }
  } else if ((al_equal(pred, "ole") || al_equal(pred, "le"))) {
    if ((y < x)) {
      return sym("false");
    } else {
      return sym("true");
    }
  } else if ((al_equal(pred, "oge") || al_equal(pred, "ge"))) {
    if ((x < y)) {
      return sym("false");
    } else {
      return sym("true");
    }
  } else if ((al_equal(pred, "oeq") || al_equal(pred, "eq") || al_equal(pred, "ueq"))) {
    if ((x === y)) {
      return sym("true");
    } else {
      return sym("false");
    }
  } else if ((al_equal(pred, "one") || al_equal(pred, "une") || al_equal(pred, "ne"))) {
    if ((x === y)) {
      return sym("false");
    } else {
      return sym("true");
    }
  } else {
    return null;
  }
}

/** Constant pattern of an operand under the constant map cm (an `f64` SSA name -> its pattern), or nil. */
export function xaAirOptKbF64Opnd(op: unknown, cm: unknown): unknown {
  if (al_eq(xaAirVOpTag(op), sym("var"))) {
    return (cm.get(xaAirVOpArg1(op)) ?? null);
  } else {
    return null;
  }
}

/** Pattern an instruction defines when it is an `f64` constant `(l.bitcast (type f64) (i BITS))`, or nil. */
export function xaAirOptKbF64ConstOf(ins: unknown, opstr: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const ds = xaAirInstDsts(ins);
  if ((al_equal(opstr, "l.bitcast") &&
    pairp(ds) &&
    (tail(ds) === null) &&
    al_equal(al_str(xaAirVParamType(head(ds))), "f64") &&
    pairp(args) &&
    pairp(tail(args)) &&
    (tail(tail(args)) === null) &&
    al_eq(xaAirVOpTag(head(args)), sym("imm-type")) &&
    al_equal(al_str(xaAirVOpArg1(head(args))), "f64") &&
    al_eq(xaAirVOpTag(nth(1n, args)), sym("imm-i")) &&
    numberp(xaAirVOpArg1(nth(1n, args))) &&
    (!(f64p(xaAirVOpArg1(nth(1n, args))))) &&
    al_truthy(xaAirOptKbWordP(xaAirVOpArg1(nth(1n, args)))))) {
    return xaAirVOpArg1(nth(1n, args));
  } else {
    return null;
  }
}

/** True for the float ops this section rewrites. */
export function xaAirOptKbF64OpP(opstr: unknown): unknown {
  return (
    al_equal(opstr, "l.fdiv") ||
    (
      al_equal(opstr, "l.fmul") ||
      (
        al_equal(opstr, "l.fadd") ||
        (al_equal(opstr, "l.fsub") || (al_equal(opstr, "l.fsqrt") || al_equal(opstr, "l.fcmp")))
      )
    )
  );
}

/**
 * Scan of insts[i..n) adding every `f64` constant to cm and setting the flag once a rewritable float op appears;
 * returns `(cm . flag)`.
 */
export function xaAirOptKbF64ScanInsts(insts: readonly unknown[], i: bigint, n: bigint, cm: unknown, flag: unknown): unknown {
  if ((i >= n)) {
    return cons(cm, flag);
  } else {
    const ins = al_vec_ref(insts, i);
    const op = xaAirInstOp(ins);
    const opstr = (stringp(op) ? op : al_str(op));
    const c = (
      ((al_len(opstr) < 4n) || (!(al_at(opstr, 2n) === 98n)))
        ? null
        : xaAirOptKbF64ConstOf(ins, opstr)
    );
    return xaAirOptKbF64ScanInsts(insts, al_wrap((i + 1n)), n, ((c === null) ? cm : mapPut(cm, xaAirVDstName(head(xaAirInstDsts(ins))), c)), (
      al_truthy(flag)
        ? flag
        : ((al_len(opstr) >= 5n) ? ((al_at(opstr, 2n) === 102n) ? xaAirOptKbF64OpP(opstr) : null) : null)
    ));
  }
}

/** xa-air-opt-kb-f64-scan-insts over blocks[b..nb). */
export function xaAirOptKbF64Scan(blocks: readonly unknown[], b: bigint, nb: bigint, cm: unknown, flag: unknown): unknown {
  if ((b >= nb)) {
    return cons(cm, flag);
  } else {
    const insts = xaAirBlkInsts(al_vec_ref(blocks, b));
    const r = xaAirOptKbF64ScanInsts(insts, 0n, al_len(insts), cm, flag);
    return xaAirOptKbF64Scan(blocks, al_wrap((b + 1n)), nb, head(r), tail(r));
  }
}

/** `f64` constant instruction defining dsts as the pattern bits, keeping the replaced instruction's source. */
export function xaAirOptKbF64ConstInst(dsts: unknown, bits: unknown, isrc: unknown): unknown {
  return xaAirMkInst(dsts, "l.bitcast", [[sym("imm-type"), "f64"], [sym("imm-i"), bits]], null, isrc, null);
}

/**
 * Rewrite of one binary `f64` op (dst d, operands a and b): a folded constant (outside loops, lp nil), `x / 2^k` as
 * `x * 2^-k` (with a fresh constant from tmp) or `x * 2.0` as `x + x`. Returns `(acc cm tmp)` with the replacement
 * prepended to the reversed list acc, or nil when the instruction stays.
 */
export function xaAirOptKbF64RwBin(ins: unknown, opstr: unknown, d: unknown, a: unknown, b: unknown, cm: unknown, valtbl: unknown, tmp: unknown, acc: unknown, lp: unknown): unknown {
  const ca = xaAirOptKbF64Opnd(a, cm);
  const cb = xaAirOptKbF64Opnd(b, cm);
  const dsts = xaAirInstDsts(ins);
  const isrc = xaAirInstSrc(ins);
  const fv = ((al_truthy(lp) || (ca === null) || (cb === null)) ? null : xaAirOptKbF64Bin(opstr, ca, cb));
  const rb = (
    ((!(fv === null)) || (cb === null) || (!(al_equal(opstr, "l.fdiv"))))
      ? null
      : xaAirOptKbF64RecipPow2(cb)
  );
  if ((!(fv === null))) {
    return [cons(xaAirOptKbF64ConstInst(dsts, fv, isrc), acc), mapPut(cm, d, fv), tmp];
  } else if ((!(rb === null))) {
    const fr = xaAirOptFreshVar("kf_", tmp, valtbl);
    return [
      cons(
        xaAirMkInst(
          dsts,
          "l.fmul",
          [a, [sym("var"), head(fr)]],
          xaAirInstFacts(ins),
          isrc,
          xaAirInstAttrs(ins)
        ),
        cons(xaAirOptKbF64ConstInst([[head(fr), "f64"]], rb, isrc), acc)
      ),
      cm,
      tail(fr)
    ];
  } else if ((!(al_equal(opstr, "l.fmul")))) {
    return null;
  } else if (((!(cb === null)) && (cb === xaAirOptKbF64TwoBits()))) {
    return [
      cons(xaAirMkInst(dsts, "l.fadd", [a, a], xaAirInstFacts(ins), isrc, xaAirInstAttrs(ins)), acc),
      cm,
      tmp
    ];
  } else if (((!(ca === null)) && (ca === xaAirOptKbF64TwoBits()))) {
    return [
      cons(xaAirMkInst(dsts, "l.fadd", [b, b], xaAirInstFacts(ins), isrc, xaAirInstAttrs(ins)), acc),
      cm,
      tmp
    ];
  } else {
    return null;
  }
}

/**
 * Rewrite of one instruction (see xa-air-opt-kb-f64-rw-bin; `l.fsqrt` folds outside loops, `l.fcmp` anywhere).
 * Returns `(acc cm tmp)` or nil when the instruction stays.
 */
export function xaAirOptKbF64Rw(ins: unknown, cm: unknown, valtbl: unknown, tmp: unknown, acc: unknown, lp: unknown): unknown {
  const ds = xaAirInstDsts(ins);
  const dn = ((pairp(ds) && (tail(ds) === null)) ? xaAirVDstName(head(ds)) : null);
  const dty = ((dn === null) ? "" : al_str(xaAirVParamType(head(ds))));
  const op = xaAirInstOp(ins);
  const opstr = (stringp(op) ? op : al_str(op));
  const args = xaAirInstArgs(ins);
  const na = xaListLen(args);
  if (((dn === null) ||
    (al_len(opstr) < 6n) ||
    (!(al_at(opstr, 2n) === 102n)) ||
    (!al_truthy(xaAirOptKbF64OpP(opstr))))) {
    return null;
  } else if (al_equal(opstr, "l.fcmp")) {
    const tv = (
      (al_equal(dty, "b1") &&
        (na === 3n) &&
        al_eq(xaAirVOpTag(head(args)), sym("imm-sym")) &&
        (!(xaAirOptKbF64Opnd(nth(1n, args), cm) === null)) &&
        (!(xaAirOptKbF64Opnd(nth(2n, args), cm) === null)))
        ? xaAirOptKbF64Cmp(al_str(xaAirVOpArg1(head(args))), xaAirOptKbF64Opnd(nth(1n, args), cm), xaAirOptKbF64Opnd(nth(2n, args), cm))
        : null
    );
    if ((tv === null)) {
      return null;
    } else {
      return [
        cons(xaAirOptLB1FoldInst(ds, xaAirInstSrc(ins), xaAirInstAttrs(ins), al_eq(tv, sym("true"))), acc),
        cm,
        tmp
      ];
    }
  } else if ((!(al_equal(dty, "f64")))) {
    return null;
  } else if (al_equal(opstr, "l.fsqrt")) {
    const ca = (((na === 1n) && (!al_truthy(lp))) ? xaAirOptKbF64Opnd(head(args), cm) : null);
    const fv = ((ca === null) ? null : xaAirOptKbF64Sqrt(ca));
    if ((fv === null)) {
      return null;
    } else {
      return [cons(xaAirOptKbF64ConstInst(ds, fv, xaAirInstSrc(ins)), acc), mapPut(cm, dn, fv), tmp];
    }
  } else if ((na === 2n)) {
    return xaAirOptKbF64RwBin(ins, opstr, dn, head(args), nth(1n, args), cm, valtbl, tmp, acc, lp);
  } else {
    return null;
  }
}

/**
 * Rewrites insts[i..n) under cm (lp: the block lies on a cycle); returns `(insts-or-nil cm tmp)`, the new vector
 * being nil when nothing changed.
 */
export function xaAirOptKbF64RwInsts(insts: readonly unknown[], i: bigint, n: bigint, cm: unknown, valtbl: unknown, tmp: unknown, acc: unknown, chg: unknown, lp: unknown): unknown {
  if ((i >= n)) {
    return [(al_truthy(chg) ? xaAirListToVec(reverse(acc)) : null), cm, tmp];
  } else {
    const ins = al_vec_ref(insts, i);
    const r = xaAirOptKbF64Rw(ins, cm, valtbl, tmp, acc, lp);
    if ((r === null)) {
      return xaAirOptKbF64RwInsts(insts, al_wrap((i + 1n)), n, cm, valtbl, tmp, cons(ins, acc), chg, lp);
    } else {
      return xaAirOptKbF64RwInsts(insts, al_wrap((i + 1n)), n, nth(1n, r), valtbl, nth(2n, r), head(r), true, lp);
    }
  }
}

/**
 * True when insts[i..n) hold an `f64` arithmetic op or square root whose operands are all constants under cm (a
 * fold candidate).
 */
export function xaAirOptKbF64CcP(insts: readonly unknown[], i: bigint, n: bigint, cm: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else {
    const ins = al_vec_ref(insts, i);
    const opstr = al_str(xaAirInstOp(ins));
    const args = xaAirInstArgs(ins);
    if ((al_truthy(xaAirOptKbF64OpP(opstr)) &&
      (!(al_equal(opstr, "l.fcmp"))) &&
      pairp(args) &&
      (!(xaAirOptKbF64Opnd(head(args), cm) === null)) &&
      ((tail(args) === null) || (!(xaAirOptKbF64Opnd(nth(1n, args), cm) === null))))) {
      return true;
    } else {
      return xaAirOptKbF64CcP(insts, al_wrap((i + 1n)), n, cm);
    }
  }
}

/**
 * Rewrites the reachable blocks in reverse post-order, so a constant folded in a dominator feeds its users; returns
 * the block index -> rewritten block map. Arithmetic folds only in blocks off every cycle: inside a loop, LICM already
 * computes an invariant constant expression once in the preheader, while a folded constant becomes an optional move
 * that LICM's register-pressure budget may keep in the loop, rematerialized on every iteration.
 */
export function xaAirOptKbF64RwBlks(rpo: unknown, blocks: readonly unknown[], blkidx: unknown, cm: unknown, valtbl: unknown, tmp: unknown, blksM: unknown): unknown {
  if ((rpo === null)) {
    return blksM;
  } else {
    const b = head(rpo);
    const blk = al_vec_ref(blocks, b);
    const insts = xaAirBlkInsts(blk);
    const lp = (
      al_truthy(xaAirOptKbF64CcP(insts, 0n, al_len(insts), cm))
        ? xaAirOptLicmSinkCycP(xaAirOptBlkSuccsOpt(blk, blkidx, null), b, -1n, new Map(), blocks, blkidx)
        : null
    );
    const r = xaAirOptKbF64RwInsts(insts, 0n, al_len(insts), cm, valtbl, tmp, null, null, lp);
    return xaAirOptKbF64RwBlks(tail(rpo), blocks, blkidx, nth(1n, r), valtbl, nth(2n, r), (
      (head(r) === null)
        ? blksM
        : mapPut(blksM, head(rpo), xaAirMkBlk(
          xaAirBlkId(blk),
          xaAirBlkName(blk),
          xaAirBlkParams(blk),
          head(r),
          xaAirBlkTerm(blk),
          xaAirBlkAttrs(blk)
        ))
    ));
  }
}

/**
 * Exact f64 constant folding and strength reduction over one `loop-opt` function (see the section header): returns
 * the rebuilt function, or fn itself when it has no `f64` constant feeding a rewritable float op.
 */
export function xaAirOptKbF64Fn(fn: unknown): unknown {
  const blocks = xaAirFnBlocks(fn);
  const nb = (vecp(blocks) ? al_len(blocks) : 0n);
  const sc = (
    ((nb === 0n) || (!(al_truthy(xaAirOptLicmTagP(xaAirFnAttrs(fn), "loop-opt")))))
      ? null
      : xaAirOptKbF64Scan(blocks, 0n, nb, new Map(), null)
  );
  if (((sc === null) || (tail(sc) === null) || (al_len(head(sc)) === 0n))) {
    return fn;
  } else {
    const blkidx = xaAirFnBlkidx(fn);
    const rpo = head(xaAirOptBlksRpoOpt(blocks, blkidx, xaAirOptHasHandlerP(blocks, 0n, nb)));
    const bm = xaAirOptKbF64RwBlks(rpo, blocks, blkidx, head(sc), xaAirFnValtbl(fn), 0n, new Map());
    if ((al_len(bm) === 0n)) {
      return fn;
    } else {
      return xaAirOptRebuildFnBi(fn, xaAirOptHMergeBlks(blocks, 0n, nb, bm, null), blkidx);
    }
  }
}

/** Key of the struct shape proof list of SSA value `v` in the known-struct map. */
export function xaAirOptKbSpKey(v: unknown): unknown {
  return (v + " sp");
}

/** Known-struct map (FBIP slot 2) of lowering state `st`, or nil. */
export function xaAirOptKbSpKm(st: unknown): unknown {
  return xaAirLNthOrNil(xaAirLStFbip(st), 2n);
}

/** Store `val` under key `k` of the known-struct map of `st`. */
export function xaAirOptKbSpPut(k: unknown, val: unknown, st: unknown): unknown {
  return xaAirLStSetFbipAt(st, 2n, xaSbPut(k, val, xaAirOptKbSpKm(st)));
}

/** First `n` elements of list `xs` (prepended to `acc` in reverse, then restored). */
export function xaAirOptKbSpTake(xs: unknown, n: bigint, acc: unknown): unknown {
  if (((!pairp(xs)) || (n <= 0n))) {
    return reverse(acc);
  } else {
    return xaAirOptKbSpTake(tail(xs), al_wrap((n - 1n)), cons(head(xs), acc));
  }
}

/** Record proof `(kind nf tag c f)` for SSA value `v`, keeping its 8 newest proofs. */
export function xaAirOptKbSpAdd(v: unknown, kind: unknown, nf: unknown, tag: unknown, c: unknown, f: unknown, st: unknown): unknown {
  if (((!stringp(v)) || (!numberp(nf)) || (!stringp(tag)))) {
    return st;
  } else {
    const old = xaSbGetVal(xaAirOptKbSpKey(v), xaAirOptKbSpKm(st));
    return xaAirOptKbSpPut(xaAirOptKbSpKey(v), cons([kind, nf, tag, c, f], xaAirOptKbSpTake(old, 7n, null)), st);
  }
}

/** True when the string `s` is a member of list `xs`. */
export function xaAirOptKbSpMemP(s: unknown, xs: unknown): unknown {
  if ((!pairp(xs))) {
    return null;
  } else if (al_equal(head(xs), s)) {
    return true;
  } else {
    return xaAirOptKbSpMemP(s, tail(xs));
  }
}

/** Block names the `blk-ref` operands of `args` name, directly or one level down (`sw-arm`), prepended to `acc`. */
export function xaAirOptKbSpRefs(args: unknown, acc: unknown): unknown {
  if ((!pairp(args))) {
    return acc;
  } else {
    const a = head(args);
    return xaAirOptKbSpRefs(tail(args), ((!pairp(a)) ? acc : (al_eq(head(a), sym("blk-ref")) ? (stringp(nth(1n, a)) ? cons(nth(1n, a), acc) : acc) : xaAirOptKbSpRefs1(a, acc))));
  }
}

/** Block names of the `blk-ref` elements of the operand list `xs`, prepended to `acc`. */
export function xaAirOptKbSpRefs1(xs: unknown, acc: unknown): unknown {
  if ((!pairp(xs))) {
    return acc;
  } else if ((pairp(head(xs)) && al_eq(head(head(xs)), sym("blk-ref")) && stringp(nth(1n, head(xs))))) {
    return xaAirOptKbSpRefs1(tail(xs), cons(nth(1n, head(xs)), acc));
  } else {
    return xaAirOptKbSpRefs1(tail(xs), acc);
  }
}

/** Successor names of a finished block `(name params insts term attrs)`: its terminator's and instructions' block refs. */
export function xaAirOptKbSpSuccs(fblk: unknown): unknown {
  const term = nth(3n, fblk);
  return xaAirOptKbSpInstRefs(nth(2n, fblk), ((!(term === null)) ? xaAirOptKbSpRefs(xaAirTermArgs(term), null) : null));
}

/** Block refs of every instruction operand list in `insts`, prepended to `acc`. */
export function xaAirOptKbSpInstRefs(insts: unknown, acc: unknown): unknown {
  if ((!pairp(insts))) {
    return acc;
  } else {
    return xaAirOptKbSpInstRefs(tail(insts), xaAirOptKbSpRefs(xaAirInstArgs(head(insts)), acc));
  }
}

/** Add block `name` as a predecessor of every name in `ss` in map `pm`. */
export function xaAirOptKbSpAddPreds(ss: unknown, name: unknown, pm: unknown): unknown {
  if ((!pairp(ss))) {
    return pm;
  } else {
    return xaAirOptKbSpAddPreds(tail(ss), name, mapPut(pm, head(ss), cons(name, (pm.get(head(ss)) ?? null))));
  }
}

/** Fold finished blocks `fbs` into `(pm . hm)`: predecessor map and handler-block set. */
export function xaAirOptKbSpCfgAdd(fbs: unknown, pm: unknown, hm: unknown): unknown {
  if ((!pairp(fbs))) {
    return cons(pm, hm);
  } else {
    const fb = head(fbs);
    return xaAirOptKbSpCfgAdd(tail(fbs), xaAirOptKbSpAddPreds(xaAirOptKbSpSuccs(fb), head(fb), pm), (al_truthy(xaAirOptKbSpMemP("handler", nth(4n, fb))) ? mapPut(hm, head(fb), true) : hm));
  }
}

/** Blocks of the finished-block list `fbs` in front of the cell `head`, and whether `head` was reached: `(hit . new)`. */
export function xaAirOptKbSpNewBlks(fbs: unknown, head_2: unknown, acc: unknown): unknown {
  if (al_eq(fbs, head_2)) {
    return cons(true, acc);
  } else if ((!pairp(fbs))) {
    return cons(null, acc);
  } else {
    return xaAirOptKbSpNewBlks(tail(fbs), head_2, cons(head(fbs), acc));
  }
}

/** CFG summary `(head pm hm)` of the finished blocks of `st`, extended from the cached one: `(cfg . st)`. */
export function xaAirOptKbSpCfg(st: unknown): unknown {
  const fbs = xaAirLStFblks(st);
  const c = xaSbGetVal(" sp-cfg", xaAirOptKbSpKm(st));
  if ((pairp(c) && al_eq(head(c), fbs))) {
    return cons(c, st);
  } else {
    const nw = xaAirOptKbSpNewBlks(fbs, (pairp(c) ? head(c) : null), null);
    const keep = (pairp(c) ? head(nw) : null);
    const r = xaAirOptKbSpCfgAdd(tail(nw), (al_truthy(keep) ? nth(1n, c) : new Map()), (al_truthy(keep) ? nth(2n, c) : new Map()));
    const nc = [fbs, head(r), tail(r)];
    return cons(nc, xaAirOptKbSpPut(" sp-cfg", nc, st));
  }
}

/** Push the names `ps` onto worklist `wl`, skipping `skip`. */
export function xaAirOptKbSpPush(ps: unknown, skip: unknown, wl: unknown): unknown {
  if ((!pairp(ps))) {
    return wl;
  } else if (al_equal(head(ps), skip)) {
    return xaAirOptKbSpPush(tail(ps), skip, wl);
  } else {
    return xaAirOptKbSpPush(tail(ps), skip, cons(head(ps), wl));
  }
}

/**
 * Backward walk from worklist `wl`: true when every path from `entry` into it crosses the edge `c -> f` (any edge
 * into `f` when `c` is nil); fails on `entry`, a handler, a block without predecessors or exhausted fuel.
 */
export function xaAirOptKbSpWalk(wl: unknown, vis: unknown, c: unknown, f: unknown, pm: unknown, hm: unknown, fuel: bigint): unknown {
  if ((!pairp(wl))) {
    return true;
  } else if ((fuel <= 0n)) {
    return null;
  } else {
    const x = head(wl);
    if (vis.has(x)) {
      return xaAirOptKbSpWalk(tail(wl), vis, c, f, pm, hm, fuel);
    } else if (hm.has(x)) {
      return null;
    } else if (al_equal(x, f)) {
      return xaAirOptKbSpWalk(((c === null) ? tail(wl) : xaAirOptKbSpPush((pm.get(x) ?? null), c, tail(wl))), mapPut(vis, x, true), c, f, pm, hm, al_wrap((fuel - 1n)));
    } else if (al_equal(x, "entry")) {
      return null;
    } else if ((!(pairp((pm.get(x) ?? null))))) {
      return null;
    } else {
      return xaAirOptKbSpWalk(xaAirOptKbSpPush((pm.get(x) ?? null), null, tail(wl)), mapPut(vis, x, true), c, f, pm, hm, al_wrap((fuel - 1n)));
    }
  }
}

/** Whether proof scope `c`/`f` covers the open block of `st`: `(bool . st)`. */
export function xaAirOptKbSpDomP(c: unknown, f: unknown, st: unknown): unknown {
  const b = xaAirLStBname(st);
  if (al_eq(c, sym("all"))) {
    return cons(true, st);
  } else if (((!stringp(b)) || (!stringp(f)) || al_truthy(xaAirOptKbSpMemP("handler", xaAirLStBattrs(st))))) {
    return cons(null, st);
  } else if (((c === null) && al_equal(b, f))) {
    return cons(true, st);
  } else {
    const cr = xaAirOptKbSpCfg(st);
    return cons(xaAirOptKbSpWalk([b], new Map(), c, f, nth(1n, head(cr)), nth(2n, head(cr)), 256n), tail(cr));
  }
}

/** First proof in `ps` of kind `kind` (and shape `nf`/`tag` unless `nf` is nil) covering the open block: `(p . st)`. */
export function xaAirOptKbSpFindLoop(ps: unknown, kind: unknown, nf: unknown, tag: unknown, st: unknown): unknown {
  if ((!pairp(ps))) {
    return cons(null, st);
  } else {
    const p = head(ps);
    if ((al_eq(head(p), kind) &&
      ((nf === null) || (al_equal(nth(1n, p), nf) && al_equal(nth(2n, p), tag))))) {
      const dr = xaAirOptKbSpDomP(nth(3n, p), nth(4n, p), st);
      if (al_truthy(head(dr))) {
        return cons(p, tail(dr));
      } else {
        return xaAirOptKbSpFindLoop(tail(ps), kind, nf, tag, tail(dr));
      }
    } else {
      return xaAirOptKbSpFindLoop(tail(ps), kind, nf, tag, st);
    }
  }
}

/** First proof of SSA value `v` of kind `kind` covering the open block, as `(proof-or-nil . st)`. */
export function xaAirOptKbSpFind(v: unknown, kind: unknown, nf: unknown, tag: unknown, st: unknown): unknown {
  if (stringp(v)) {
    return xaAirOptKbSpFindLoop(xaSbGetVal(xaAirOptKbSpKey(v), xaAirOptKbSpKm(st)), kind, nf, tag, st);
  } else {
    return cons(null, st);
  }
}

/** `(nf . tag)` of a nullable exact boxed struct guard descriptor `(opt (struct nf tag))`, else nil. */
export function xaAirOptKbSpOptStruct(gk: unknown): unknown {
  if ((pairp(gk) && al_eq(head(gk), sym("opt")))) {
    const d = xaAirLGkOptInner(gk);
    if ((pairp(d) && al_eq(head(d), sym("struct")) && numberp(nth(1n, d)) && stringp(nth(2n, d)))) {
      return cons(nth(1n, d), nth(2n, d));
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/**
 * `xa-air-l-finish-args` for a planned call: a covering `st` proof proves an -O2 accessor's argument (a temporary
 * `xa-air-l-sacc-key` entry), and an `sp-call` frame records the proofs the returning call yields.
 */
export function xaAirOptKbSpCall(ctag: unknown, cdata: unknown, vnames: unknown, env: unknown, kstk: unknown, st: unknown): unknown {
  const cf = al_eq(ctag, sym("call-fn"));
  const sacc = (al_truthy(cf) ? xaAirLNthOrNil(cdata, 8n) : null);
  const obj = (
    (pairp(sacc) && pairp(vnames) && (tail(vnames) === null) && stringp(head(vnames)))
      ? head(vnames)
      : null
  );
  const rgs = (al_truthy(cf) ? xaAirLNthOrNil(cdata, 5n) : null);
  const og = ((pairp(rgs) && (tail(rgs) === null)) ? xaAirOptKbSpOptStruct(head(rgs)) : null);
  if (((obj === null) && (og === null))) {
    return xaAirLFinishArgs(ctag, cdata, vnames, env, kstk, st);
  } else {
    const nf = ((obj === null) ? null : nth(1n, sacc));
    const tag = ((obj === null) ? null : nth(2n, sacc));
    const pr = (
      ((obj === null) || al_truthy(xaAirLSaccProvenP(obj, nf, tag, st)))
        ? cons(null, st)
        : xaAirOptKbSpFind(obj, sym("st"), nf, tag, st)
    );
    const tmp = al_bool((!(head(pr) === null)));
    const k = ((obj === null) ? null : xaAirLSaccKey(obj));
    const prev = (al_truthy(tmp) ? xaSbGetVal(k, xaAirOptKbSpKm(st)) : null);
    const st1 = (al_truthy(tmp) ? xaAirOptKbSpPut(k, cons(nf, tag), tail(pr)) : tail(pr));
    return xaAirLFinishArgs(
      ctag,
      cdata,
      vnames,
      env,
      cons([sym("sp-call"), obj, nf, tag, tmp, og, prev], kstk),
      st1
    );
  }
}

/**
 * Resume after a call planned by xa-air-opt-kb-sp-call: drop its temporary accessor proof, then record that the
 * accessor's argument is its struct where the call returned and that a `(? S)` guarded result is nil or an `S`.
 */
export function xaAirOptKbSpCallDone(vres: unknown, fr: unknown, rem: unknown, st: unknown): unknown {
  const obj = nth(1n, fr);
  const og = nth(5n, fr);
  const st1 = (al_truthy(nth(4n, fr)) ? xaAirOptKbSpPut(xaAirLSaccKey(obj), nth(6n, fr), st) : st);
  const b = xaAirLStBname(st1);
  const ok = (al_eq(head(vres), sym("ok")) && stringp(b));
  const st2 = (
    (al_truthy(ok) && stringp(obj))
      ? xaAirOptKbSpAdd(obj, sym("st"), nth(2n, fr), nth(3n, fr), null, b, st1)
      : st1
  );
  const st3 = (
    (al_truthy(ok) && pairp(og))
      ? xaAirOptKbSpAdd(nth(1n, vres), sym("ost"), head(og), tail(og), sym("all"), null, st2)
      : st2
  );
  return xaAirLCont(vres, rem, st3);
}

/**
 * Before the branch on `(h.null? v)` closes the open block: a covering `ost` proof of `v` becomes an `st` proof on
 * the edge to the non-nil target `nn-b` (none when both targets coincide).
 */
export function xaAirOptKbSpNarrow(v: unknown, nnB: unknown, nilB: unknown, st: unknown): unknown {
  if (((!stringp(v)) ||
    al_equal(nnB, nilB) ||
    (!stringp(xaAirLStBname(st))) ||
    (xaSbGetVal(xaAirOptKbSpKey(v), xaAirOptKbSpKm(st)) === null))) {
    return st;
  } else {
    const pr = xaAirOptKbSpFind(v, sym("ost"), null, null, st);
    if ((head(pr) === null)) {
      return tail(pr);
    } else {
      return xaAirOptKbSpAdd(v, sym("st"), nth(1n, head(pr)), nth(2n, head(pr)), xaAirLStBname(st), nnB, tail(pr));
    }
  }
}

/**
 * `(nf . tag)` when `e` is the synthesized boxed struct shape test `(and (__xa_plain_vec_p p) (__xa_b_fx=
 * (__xa_b_vec-len p) K) (__xa_b_eq (__xa_b_vec-ref p 0) (quote TAG)))` of symbol `p` (nf = K - 1), else nil.
 */
export function xaAirOptKbSpShape(e: unknown, p: unknown): unknown {
  if ((al_truthy(xaAirProperListP(e)) && (xaListLen(e) === 4n) && al_eq(head(e), sym("and")))) {
    const a = nth(1n, e);
    const b = nth(2n, e);
    const c = nth(3n, e);
    if ((al_equal(a, [sym("__xa_plain_vec_p"), p]) &&
      al_truthy(xaAirProperListP(b)) &&
      (xaListLen(b) === 3n) &&
      al_eq(head(b), sym("__xa_b_fx=")) &&
      al_equal(nth(1n, b), [sym("__xa_b_vec-len"), p]) &&
      numberp(nth(2n, b)) &&
      (!(f64p(nth(2n, b)))) &&
      (nth(2n, b) >= 1n) &&
      al_truthy(xaAirProperListP(c)) &&
      (xaListLen(c) === 3n) &&
      al_eq(head(c), sym("__xa_b_eq")) &&
      al_equal(nth(1n, c), [sym("__xa_b_vec-ref"), p, 0n]) &&
      al_truthy(xaAirProperListP(nth(2n, c))) &&
      (xaListLen(nth(2n, c)) === 2n) &&
      al_eq(head(nth(2n, c)), sym("quote")) &&
      symbolp(nth(1n, nth(2n, c))) &&
      (!(nth(1n, nth(2n, c)) === null)))) {
      return cons(al_wrap((nth(2n, b) - 1n)), symbolToString(nth(1n, nth(2n, c))));
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/**
 * Record the shape proof an `if` test `tst` gives its then block `thn-b`: `(or (__xa_b_null p) SHAPE)` proves the
 * value of symbol `p` nil or the struct (`ost`), `SHAPE` alone proves the struct (`st`).
 */
export function xaAirOptKbSpGuard(tst: unknown, env: unknown, thnB: unknown, st: unknown): unknown {
  const orp = (
    al_truthy(xaAirProperListP(tst))
      ? (
        (xaListLen(tst) === 3n)
          ? (
            al_eq(head(tst), sym("or"))
              ? (
                al_truthy(xaAirProperListP(nth(1n, tst)))
                  ? (al_bool((xaListLen(nth(1n, tst)) === 2n)) && al_eq(head(nth(1n, tst)), sym("__xa_b_null")))
                  : null
              )
              : null
          )
          : null
      )
      : null
  );
  const p = (al_truthy(orp) ? nth(1n, nth(1n, tst)) : ((al_truthy(xaAirProperListP(tst)) && (xaListLen(tst) === 4n) && pairp(nth(1n, tst))) ? nth(1n, nth(1n, tst)) : null));
  const s = (
    (symbolp(p) && (!(p === null)) && (!(al_eq(p, true))))
      ? xaAirOptKbSpShape((al_truthy(orp) ? nth(2n, tst) : tst), p)
      : null
  );
  const v = ((s === null) ? null : xaSbGetVal(symbolToString(p), env));
  if (stringp(v)) {
    return xaAirOptKbSpAdd(v, (al_truthy(orp) ? sym("ost") : sym("st")), head(s), tail(s), null, thnB, st);
  } else {
    return st;
  }
}

/** True when `op` is a 100% pure, non-memory, non-trapping AIR-L op safe to sink down the dominator tree. */
// local
function xaAirCsPureOpP(op: unknown): unknown {
  const n = al_len(op);
  if ((n < 4n)) {
    return null;
  } else {
    const c0 = al_at(op, 0n);
    const c2 = al_at(op, 2n);
    if ((c0 === 104n)) {
      return al_equal(op, "h.const");
    } else if ((!((c0 === 108n) && (al_at(op, 1n) === 46n)))) {
      return null;
    } else if ((c2 === 97n)) {
      return (al_equal(op, "l.add") || al_equal(op, "l.and"));
    } else if ((c2 === 101n)) {
      return al_equal(op, "l.eq");
    } else if ((c2 === 102n)) {
      return al_equal(op, "l.fix.word");
    } else if ((c2 === 103n)) {
      return (al_equal(op, "l.gt") || al_equal(op, "l.ge"));
    } else if ((c2 === 108n)) {
      return (al_equal(op, "l.lt") || al_equal(op, "l.le"));
    } else if ((c2 === 110n)) {
      return (al_equal(op, "l.ne") || (al_equal(op, "l.neg") || al_equal(op, "l.not")));
    } else if ((c2 === 111n)) {
      return al_equal(op, "l.or");
    } else if ((c2 === 115n)) {
      return (
        al_equal(op, "l.shl") ||
        (
          al_equal(op, "l.sar") ||
          (al_equal(op, "l.shr") || (al_equal(op, "l.sub") || al_equal(op, "l.sext")))
        )
      );
    } else if ((c2 === 116n)) {
      return al_equal(op, "l.trunc");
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

/** Update `ub-m` (`var -> (map blk-id -> count)`) adding `delta` (`+1` or `-1`) at block `b` for each `'var` in `ops`. */
// local
function xaAirCsAddOps(ops: unknown, b: bigint, delta: bigint, ubM: unknown): unknown {
  if ((ops === null)) {
    return ubM;
  } else {
    const op = head(ops);
    const tg = xaAirVOpTag(op);
    if (al_eq(tg, sym("var"))) {
      const vn = xaAirVOpArg1(op);
      const bm0 = (ubM.get(vn) ?? null);
      const bm = ((bm0 === null) ? new Map() : bm0);
      const c0 = (() => {
        const v = (bm.get(b) ?? null);
        if ((v === null)) {
          return 0n;
        } else {
          return v;
        }
      })();
      const c1 = al_wrap((c0 + delta));
      const bm1 = ((c1 <= 0n) ? mapDel(bm, b) : mapPut(bm, b, c1));
      return xaAirCsAddOps(tail(ops), b, delta, mapPut(ubM, vn, bm1));
    } else if (al_eq(tg, sym("blk-ref"))) {
      return xaAirCsAddOps(xaAppendFast(nth(2n, op), tail(ops)), b, delta, ubM);
    } else if (al_eq(tg, sym("sw-arm"))) {
      return xaAirCsAddOps(cons(nth(2n, op), tail(ops)), b, delta, ubM);
    } else {
      return xaAirCsAddOps(tail(ops), b, delta, ubM);
    }
  }
}

/** Build initial `ub-m` across all blocks in `rpo`. */
// local
function xaAirCsBuildUb(rpo: unknown, blocks: readonly unknown[], ubM: unknown): unknown {
  if ((rpo === null)) {
    return ubM;
  } else {
    const b = head(rpo);
    const blk = al_vec_ref(blocks, b);
    const iv = xaAirBlkInsts(blk);
    const m1 = xaAirCsBuildUbIs(iv, 0n, al_len(iv), b, ubM);
    const tm = xaAirBlkTerm(blk);
    const m2 = ((tm === null) ? m1 : xaAirCsAddOps(xaAirTermArgs(tm), b, 1n, m1));
    return xaAirCsBuildUb(tail(rpo), blocks, m2);
  }
}

/** Records per-block operand use counts from instruction vector `iv` into `ub-m`. */
// local
function xaAirCsBuildUbIs(iv: readonly unknown[], i: bigint, n: bigint, b: bigint, ubM: unknown): unknown {
  if ((i >= n)) {
    return ubM;
  } else {
    return xaAirCsBuildUbIs(iv, al_wrap((i + 1n)), n, b, xaAirCsAddOps(xaAirInstArgs(al_vec_ref(iv, i)), b, 1n, ubM));
  }
}

/** Collect natural-loop back-edge sources grouped by header block ID `h -> (list u ...)`. */
// local
function xaAirCsBackEdges(rpo: unknown, blocks: readonly unknown[], blkidx: unknown, idom: unknown, acc: unknown): unknown {
  if ((rpo === null)) {
    return acc;
  } else {
    const u = head(rpo);
    const tm = xaAirBlkTerm(al_vec_ref(blocks, u));
    const acc1 = ((tm === null) ? acc : xaAirCsBeOps(xaAirTermArgs(tm), u, blkidx, idom, acc));
    return xaAirCsBackEdges(tail(rpo), blocks, blkidx, idom, acc1);
  }
}

/** Collects retreating back-edges `b -> h` from terminator operands `ops` using dominator relation `idom`. */
// local
function xaAirCsBeOps(ops: unknown, u: bigint, blkidx: unknown, idom: unknown, acc: unknown): unknown {
  if ((ops === null)) {
    return acc;
  } else {
    const op = head(ops);
    const tg = xaAirVOpTag(op);
    if (al_eq(tg, sym("blk-ref"))) {
      const h = (blkidx.get(al_str(xaAirVOpArg1(op))) ?? null);
      return xaAirCsBeOps(tail(ops), u, blkidx, idom, (
        ((!(h === null)) && al_truthy(xaAirVDomP(h, u, idom)))
          ? mapPut(acc, h, cons(u, (acc.get(h) ?? null)))
          : acc
      ));
    } else if (al_eq(tg, sym("sw-arm"))) {
      return xaAirCsBeOps(cons(nth(2n, op), tail(ops)), u, blkidx, idom, acc);
    } else {
      return xaAirCsBeOps(tail(ops), u, blkidx, idom, acc);
    }
  }
}

/** Compute exact natural-loop nesting depth per block ID from header -> back-edge-srcs map `be-m`. */
// local
function xaAirCsLoopDepths(hdrs: unknown, beM: unknown, predsM: unknown, dm: unknown): unknown {
  if ((hdrs === null)) {
    return dm;
  } else {
    const h = head(hdrs);
    const body = xaAirCsLoopBfs((beM.get(h) ?? null), h, predsM, mapPut(new Map(), h, true));
    return xaAirCsLoopDepths(tail(hdrs), beM, predsM, xaAirCsIncDepth(mapKeys(body), dm));
  }
}

/** Computes the natural-loop block set of header `h` by reverse BFS from its back-edge sources. */
// local
function xaAirCsLoopBfs(wl: unknown, h: bigint, predsM: unknown, seen: unknown): unknown {
  if ((wl === null)) {
    return seen;
  } else {
    const x = head(wl);
    if (seen.has(x)) {
      return xaAirCsLoopBfs(tail(wl), h, predsM, seen);
    } else {
      return xaAirCsLoopBfs(xaAppendFast((predsM.get(x) ?? null), tail(wl)), h, predsM, mapPut(seen, x, true));
    }
  }
}

/** Increments loop nesting depth in `dm` for every block in one natural loop body. */
// local
function xaAirCsIncDepth(ks: unknown, dm: unknown): unknown {
  if ((ks === null)) {
    return dm;
  } else {
    const k = head(ks);
    return xaAirCsIncDepth(tail(ks), mapPut(dm, k, al_wrap(((() => {
      const v = (dm.get(k) ?? null);
      if ((v === null)) {
        return 0n;
      } else {
        return v;
      }
    })() + 1n))));
  }
}

/** Dominator-tree LCA of block IDs `a` and `b` using `idom` and `rpo-pos`. */
// local
function xaAirCsLca2(a: bigint, b: bigint, idom: unknown, rpoPos: unknown): unknown {
  if ((a === b)) {
    return a;
  } else if (((rpoPos.get(a) ?? null) > (rpoPos.get(b) ?? null))) {
    return xaAirCsLca2((idom.get(a) ?? null), b, idom, rpoPos);
  } else {
    return xaAirCsLca2(a, (idom.get(b) ?? null), idom, rpoPos);
  }
}

/** Computes the dominator-tree LCA of a non-empty list of user block ids. */
// local
function xaAirCsLcaList(bs: unknown, cur: unknown, idom: unknown, rpoPos: unknown): unknown {
  if ((bs === null)) {
    return cur;
  } else {
    return xaAirCsLcaList(tail(bs), xaAirCsLca2(cur, head(bs), idom, rpoPos), idom, rpoPos);
  }
}

/**
 * Sink pure instructions in reverse-RPO + reverse-inst order down to their dominator-tree LCA target `T`.
 * True when `iv` contains a `call.rt` to `rt_fbip_*_vec_set` (never sink into PTW vector-set fallback blocks before PTW runs!).
 */
// local
function xaAirCsHasFbipP(iv: readonly unknown[], i: bigint, n: bigint): unknown {
  if ((i >= n)) {
    return null;
  } else {
    const ins = al_vec_ref(iv, i);
    const op = xaAirOptLicmOpstr(xaAirInstOp(ins));
    const as = xaAirInstArgs(ins);
    if ((al_equal(op, "call.rt") &&
      pairp(as) &&
      al_eq(xaAirVOpTag(head(as)), sym("imm-sym")) &&
      al_truthy((() => {
        const rn = al_str(xaAirVOpArg1(head(as)));
        return (
          al_equal(rn, "rt_fbip_i32_vec_set") ||
          (
            al_equal(rn, "rt_fbip_i64_vec_set") ||
            (
              al_equal(rn, "rt_fbip_u8_vec_set") ||
              (
                al_equal(rn, "rt_fbip_f64_vec_set") ||
                (al_equal(rn, "rt_fbip_f32_vec_set") || al_equal(rn, "rt_fbip_vec_set"))
              )
            )
          )
        );
      })()))) {
      return true;
    } else {
      return xaAirCsHasFbipP(iv, al_wrap((i + 1n)), n);
    }
  }
}

/** True when `attrs` contains only ordinary fixnum/tag0 annotations (excludes CT/secret or special attributes). */
// local
function xaAirCsAttrsOkP(attrs: unknown): unknown {
  if ((attrs === null)) {
    return true;
  } else if ((pairp(head(attrs)) &&
    al_truthy((() => {
      const k = al_str(head(head(attrs)));
      return (al_equal(k, "k0") || (al_equal(k, "k1") || al_equal(k, "tag0")));
    })()))) {
    return xaAirCsAttrsOkP(tail(attrs));
  } else {
    return null;
  }
}

/** True when any block in `blocks[b..nb)` contains `h.arena.exit` (prevents sinking any load across an arena exit). */
// local
function xaAirCsHasAexitP(blocks: readonly unknown[], b: bigint, nb: bigint): unknown {
  if ((b >= nb)) {
    return null;
  } else {
    const iv = xaAirBlkInsts(al_vec_ref(blocks, b));
    if (al_truthy(xaAirCsBlkAexitP(iv, 0n, al_len(iv)))) {
      return true;
    } else {
      return xaAirCsHasAexitP(blocks, al_wrap((b + 1n)), nb);
    }
  }
}

/** Scans one block's instructions for `h.arena.exit`. */
// local
function xaAirCsBlkAexitP(iv: readonly unknown[], i: bigint, n: bigint): unknown {
  if ((i >= n)) {
    return null;
  } else if (al_equal(xaAirOptLicmOpstr(xaAirInstOp(al_vec_ref(iv, i))), "h.arena.exit")) {
    return true;
  } else {
    return xaAirCsBlkAexitP(iv, al_wrap((i + 1n)), n);
  }
}

/** Walks blocks in reverse RPO, sinking eligible pure instructions toward their user-block LCA (`dom` = Euler or `idom`). */
// local
function xaAirCsRrpo(rrpo: unknown, blocks: readonly unknown[], valtbl: unknown, nomv: unknown, hasAexit: unknown, idom: unknown, dom: unknown, rpoPos: unknown, dm: unknown, frefs: unknown, ubM: unknown, sunkM: unknown, keepM: unknown, chg: unknown): unknown {
  if ((rrpo === null)) {
    return [sunkM, keepM, chg];
  } else {
    const b = head(rrpo);
    const blk = al_vec_ref(blocks, b);
    const iv = xaAirBlkInsts(blk);
    const db = (() => {
      const v = (dm.get(b) ?? null);
      if ((v === null)) {
        return 0n;
      } else {
        return v;
      }
    })();
    const r = xaAirCsScanBlk(iv, al_wrap((al_len(iv) - 1n)), b, db, blocks, valtbl, nomv, hasAexit, idom, dom, rpoPos, dm, frefs, ubM, sunkM, null, null);
    return xaAirCsRrpo(tail(rrpo), blocks, valtbl, nomv, hasAexit, idom, dom, rpoPos, dm, frefs, nth(0n, r), nth(1n, r), (al_truthy(nth(3n, r)) ? mapPut(keepM, b, nth(2n, r)) : keepM), (al_truthy(chg) ? chg : nth(3n, r)));
  }
}

/** Scans block `b` backward and sinks pure single-result instructions into dominated colder/lower-depth blocks. */
// local
function xaAirCsScanBlk(iv: readonly unknown[], i: bigint, b: bigint, db: bigint, blocks: readonly unknown[], valtbl: unknown, nomv: unknown, hasAexit: unknown, idom: unknown, dom: unknown, rpoPos: unknown, dm: unknown, frefs: unknown, ubM: unknown, sunkM: unknown, kept: unknown, bchg: unknown): unknown {
  if ((i < 0n)) {
    return [ubM, sunkM, kept, bchg];
  } else {
    const ins = al_vec_ref(iv, i);
    const dsts = xaAirInstDsts(ins);
    const op = xaAirOptLicmOpstr(xaAirInstOp(ins));
    const as = xaAirInstArgs(ins);
    const immStrLen = (
      (!al_truthy(hasAexit))
        ? (
          al_equal(op, "l.load")
            ? (
              (xaListLen(as) === 3n)
                ? (al_equal(nth(2n, as), [sym("imm-i"), 6n]) ? xaAirOptLicmVecLenArgsP(as, valtbl) : null)
                : null
            )
            : null
        )
        : null
    );
    const one = (
      pairp(dsts)
        ? (
          (tail(dsts) === null)
            ? (
              (xaAirInstFacts(ins) === null)
                ? (
                  al_truthy(xaAirCsAttrsOkP(xaAirInstAttrs(ins)))
                    ? al_or(xaAirCsPureOpP(op), () => immStrLen)
                    : null
                )
                : null
            )
            : null
        )
        : null
    );
    const d0 = (al_truthy(one) ? xaAirVDstName(head(dsts)) : null);
    const dty = (al_truthy(one) ? al_str(xaAirVParamType(head(dsts))) : "");
    const bm = ((al_truthy(one) && (!frefs.has(d0))) ? (ubM.get(d0) ?? null) : null);
    const uks = (((!(bm === null)) && (al_len(bm) > 0n)) ? mapKeys(bm) : null);
    const tgt = (pairp(uks) ? xaAirCsLcaList(tail(uks), head(uks), idom, rpoPos) : null);
    const dt = (
      (tgt === null)
        ? 9999n
        : (() => {
          const v = (dm.get(tgt) ?? null);
          if ((v === null)) {
            return 0n;
          } else {
            return v;
          }
        })()
    );
    const tblk = ((tgt === null) ? null : al_vec_ref(blocks, tgt));
    const tattrs = ((tblk === null) ? null : xaAirBlkAttrs(tblk));
    const ok = (
      (!(tgt === null))
        ? (
          (!(tgt === b))
            ? (
              (dt <= db)
                ? (
                  al_truthy(xaAirVDomP(b, tgt, dom))
                    ? (
                      al_truthy((al_truthy(nomv) ? nomv : (al_bool((dt < db)) || al_bool((!(al_equal(dty, "val")))))))
                        ? (
                          (!(al_truthy(xaAirVHasAttrP(tattrs, "handler"))))
                            ? (
                              (!(al_truthy(xaAirR1BlkPinnedUsesP(blocks, tgt, d0))))
                                ? (
                                  (!(al_truthy(xaAirCsHasFbipP(xaAirBlkInsts(tblk), 0n, al_len(xaAirBlkInsts(tblk))))))
                                    ? (
                                      (dt < db)
                                        ? true
                                        : al_or(xaAirVHasAttrP(tattrs, "cold"), () => xaAirVHasAttrP(tattrs, "pwf-cold"))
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
    if (al_truthy(ok)) {
      const ub1 = xaAirCsAddOps(as, tgt, 1n, xaAirCsAddOps(as, b, -1n, ubM));
      const sm1 = mapPut(sunkM, tgt, cons(ins, (sunkM.get(tgt) ?? null)));
      return xaAirCsScanBlk(iv, al_wrap((i - 1n)), b, db, blocks, valtbl, nomv, hasAexit, idom, dom, rpoPos, dm, frefs, ub1, sm1, kept, true);
    } else {
      return xaAirCsScanBlk(iv, al_wrap((i - 1n)), b, db, blocks, valtbl, nomv, hasAexit, idom, dom, rpoPos, dm, frefs, ubM, sunkM, cons(ins, kept), bchg);
    }
  }
}

/** Rebuilds the block vector by removing sunk instructions from source blocks and inserting them after target pinned prefixes. */
// local
function xaAirCsRebuildBlks(blocks: readonly unknown[], b: bigint, nb: bigint, sunkM: unknown, keepM: unknown, acc: unknown): unknown {
  if ((b >= nb)) {
    return xaAirListToVec(reverse(acc));
  } else {
    const blk = al_vec_ref(blocks, b);
    const sk = (sunkM.get(b) ?? null);
    const hasK = al_bool(keepM.has(b));
    return xaAirCsRebuildBlks(blocks, al_wrap((b + 1n)), nb, sunkM, keepM, cons(
      (
        ((sk === null) && (!al_truthy(hasK)))
          ? blk
          : (() => {
            const body = (
              al_truthy(hasK)
                ? (keepM.get(b) ?? null)
                : reverse(xaAirOptGvnPrefix(xaAirBlkInsts(blk), 0n, al_len(xaAirBlkInsts(blk)), null))
            );
            const nins = xaAirListToVec(((sk === null) ? body : xaAirR1PrependList(sk, body)));
            return xaAirMkBlk(b, xaAirBlkName(blk), xaAirBlkParams(blk), nins, xaAirBlkTerm(blk), xaAirBlkAttrs(blk));
          })()
      ),
      acc
    ));
  }
}

/** `-O2` general pure cold/exit code sinking pass: sinks pure non-memory ops to dominator-tree LCA (`depth[T] <= depth[B]`). */
export function xaAirOptLColdSinkFn(fn: unknown): unknown {
  const blocks = xaAirFnBlocks(fn);
  const nb = (vecp(blocks) ? al_len(blocks) : 0n);
  if (((nb <= 2n) ||
    (!al_truthy(xaAirOptLoopEnabledP(fn))) ||
    al_truthy(xaAirOptHasHandlerP(blocks, 0n, nb)) ||
    al_truthy(xaAirCsHasAexitP(blocks, 0n, nb)))) {
    return fn;
  } else {
    const blkidx = xaAirFnBlkidx(fn);
    const pri = xaAirOptBlksPri(blocks, blkidx);
    const predsM = nth(0n, pri);
    const rpo = nth(1n, pri);
    const idom = nth(2n, pri);
    if (((!(xaListLen(rpo) === nb)) || al_truthy(xaAirOptRpoHasHcaseP(rpo, blocks)))) {
      return fn;
    } else {
      const rpoPos = xaAirOptBuildRpoNum(rpo, 0n, new Map());
      const dom = ((nb > 4n) ? xaAirVDomEuler(idom, nb) : idom);
      const beM = xaAirCsBackEdges(rpo, blocks, blkidx, dom, new Map());
      const dm = xaAirCsLoopDepths(mapKeys(beM), beM, predsM, new Map());
      const frefs = xaAirUivFactRefs(fn, blocks, 0n, nb, xaAirDbpMarkPfacts(xaAirFnParams(fn), new Map()));
      const ubM = xaAirCsBuildUb(rpo, blocks, new Map());
      const nomv = xaAirVHasAttrP(xaAirFnAttrs(fn), "sv-nomv");
      const hasAexit = xaAirCsHasAexitP(blocks, 0n, nb);
      const r = xaAirCsRrpo(reverse(rpo), blocks, xaAirFnValtbl(fn), nomv, hasAexit, idom, dom, rpoPos, dm, frefs, ubM, new Map(), new Map(), null);
      if ((!(al_truthy(nth(2n, r))))) {
        return fn;
      } else {
        return xaAirOptRebuildFnBi(fn, xaAirCsRebuildBlks(blocks, 0n, nb, nth(0n, r), nth(1n, r), null), blkidx);
      }
    }
  }
}

/** True when `op` is a non-negative integer immediate in `[0, 4294967295]`. */
// local
function xaAirLo32ImmU32P(op: unknown): unknown {
  return (
    al_eq(xaAirVOpTag(op), sym("imm-i"))
      ? (() => {
        const c = xaAirVOpArg1(op);
        return (numberp(c) && (al_bool((!f64p(c))) && (al_bool((c >= 0n)) && al_bool((c <= 4294967295n)))));
      })()
      : null
  );
}

/** True when `op` is a non-negative integer immediate in `[0, 34359738360]` (`4294967295 << 3`, tagged `u32` fixnum). */
// local
function xaAirLo32ImmFixu32P(op: unknown): unknown {
  return (
    al_eq(xaAirVOpTag(op), sym("imm-i"))
      ? (() => {
        const c = xaAirVOpArg1(op);
        return (numberp(c) && (al_bool((!f64p(c))) && (al_bool((c >= 0n)) && al_bool((c <= 34359738360n)))));
      })()
      : null
  );
}

/** True when `op` is the exact `0xffffffff` (`4294967295`) immediate or a hoisted constant var in `kff-m`. */
// local
function xaAirLo32ImmFfP(op: unknown, kffM: unknown): unknown {
  return (
    (al_eq(xaAirVOpTag(op), sym("imm-i")) && al_equal(xaAirVOpArg1(op), 4294967295n)) ||
    (
      al_bool((!(kffM === null))) &&
      (al_eq(xaAirVOpTag(op), sym("var")) && al_bool(kffM.has(xaAirVOpArg1(op))))
    )
  );
}

/** True when `op` is an `"i64"` SSA variable in `valtbl`. */
// local
function xaAirLo32I64VarP(op: unknown, valtbl: unknown): unknown {
  return (al_eq(xaAirVOpTag(op), sym("var")) && al_equal(al_str(xaAirVOpType(op, valtbl)), "i64"));
}

/** True when `op` is proven to have bits `32..63 == 0` (either a `u32` immediate or a var in `u32-m`). */
// local
function xaAirLo32OpU32P(op: unknown, u32M: unknown): unknown {
  return al_or(
    xaAirLo32ImmU32P(op),
    () => (al_eq(xaAirVOpTag(op), sym("var")) && al_bool(u32M.has(xaAirVOpArg1(op))))
  );
}

/** Extract `"i64"` var name from `(l.and x 4294967295)` or `(l.and 4294967295 x)` (imm or `kff-m` var), else nil. */
// local
function xaAirLo32And32Src(args: unknown, valtbl: unknown, kffM: unknown): unknown {
  if ((!(pairp(args) && pairp(tail(args))))) {
    return null;
  } else {
    const a0 = head(args);
    const a1 = head(tail(args));
    if ((al_truthy(xaAirLo32I64VarP(a0, valtbl)) && al_truthy(xaAirLo32ImmFfP(a1, kffM)))) {
      return xaAirVOpArg1(a0);
    } else if ((al_truthy(xaAirLo32I64VarP(a1, valtbl)) && al_truthy(xaAirLo32ImmFfP(a0, kffM)))) {
      return xaAirVOpArg1(a1);
    } else {
      return null;
    }
  }
}

/** Fast pre-scan: returns `2` if `h.case` is present (bail), else `1` if `l.or`/`l.rotr32`/`4294967295` is found. */
// local
function xaAirLo32HasCandInsts(insts: readonly unknown[], i: bigint, n: bigint, st: bigint): unknown {
  if (((i >= n) || (st === 2n))) {
    return st;
  } else {
    const ins = al_vec_ref(insts, i);
    const op = al_str(xaAirInstOp(ins));
    const args = xaAirInstArgs(ins);
    const st1 = (al_equal(op, "h.case") ? 2n : ((st === 1n) ? 1n : ((al_equal(op, "l.or") ||
      al_equal(op, "l.rotr32") ||
      ((al_equal(op, "l.and") || al_equal(op, "l.add")) &&
        pairp(args) &&
        pairp(tail(args)) &&
        (al_truthy(xaAirLo32ImmFfP(head(args), null)) ||
          al_truthy(xaAirLo32ImmFfP(head(tail(args)), null))))) ? 1n : 0n)));
    return xaAirLo32HasCandInsts(insts, al_wrap((i + 1n)), n, st1);
  }
}

/** Fast pre-scan over blocks `b..nb-1`: returns `1` iff eligible (candidate present and zero `h.case`). */
// local
function xaAirLo32HasCandBlks(blocks: readonly unknown[], b: bigint, nb: bigint, st: bigint): unknown {
  if (((b >= nb) || (st === 2n))) {
    return al_bool((st === 1n));
  } else {
    const iv = xaAirBlkInsts(al_vec_ref(blocks, b));
    return xaAirLo32HasCandBlks(blocks, al_wrap((b + 1n)), nb, xaAirLo32HasCandInsts(iv, 0n, al_len(iv), st));
  }
}

/** Seed `fixu32-m` with entry `"val"` parameters carrying `fix` and `(range lo hi)` inside `[0, 4294967295]`. */
// local
function xaAirLo32SeedParams(ps: unknown, fixu32M: unknown): unknown {
  if ((ps === null)) {
    return fixu32M;
  } else {
    const p = head(ps);
    const fs = xaAirVParamFacts(p);
    const rng = (
      (al_equal(al_str(xaAirVParamType(p)), "val") && al_truthy(xaAirVHasFactP(fs, "fix")))
        ? xaAirOptKbParamRng(fs)
        : null
    );
    return xaAirLo32SeedParams(tail(ps), (
      (pairp(rng) && (head(rng) >= 0n) && (tail(rng) <= 4294967295n))
        ? mapPut(fixu32M, xaAirVParamName(p), true)
        : fixu32M
    ));
  }
}

/** Scan instructions `i..n-1` recording `defs`, `u32-m`, `fixu32-m`, and hoisted `0xffffffff` vars (`kff-m`). */
// local
function xaAirLo32ScanInsts(insts: readonly unknown[], i: bigint, n: bigint, valtbl: unknown, defs: unknown, u32M: unknown, fixu32M: unknown, kffM: unknown): unknown {
  if ((i >= n)) {
    return [defs, u32M, fixu32M, kffM];
  } else {
    const ins = al_vec_ref(insts, i);
    const dsts = xaAirInstDsts(ins);
    const s1d = (pairp(dsts) && al_bool((tail(dsts) === null)));
    const one = (al_truthy(s1d) ? al_bool((!al_truthy(xaAirR1PinnedInstP(ins)))) : null);
    const d0 = (al_truthy(s1d) ? xaAirVDstName(head(dsts)) : null);
    const dty = (al_truthy(s1d) ? al_str(xaAirVParamType(head(dsts))) : "");
    const op = al_str(xaAirInstOp(ins));
    const args = xaAirInstArgs(ins);
    const k1 = (
      (al_truthy(one) &&
        al_equal(dty, "i64") &&
        al_equal(op, "l.add") &&
        pairp(args) &&
        pairp(tail(args)) &&
        ((al_truthy(xaAirLo32ImmFfP(head(args), null)) && al_equal(head(tail(args)), [sym("imm-i"), 0n])) ||
          (al_truthy(xaAirLo32ImmFfP(head(tail(args)), null)) && al_equal(head(args), [sym("imm-i"), 0n]))))
        ? mapPut(kffM, d0, true)
        : kffM
    );
    const f1 = ((al_truthy(one) &&
      al_equal(dty, "i64") &&
      al_equal(op, "l.val.bits") &&
      pairp(args) &&
      al_eq(xaAirVOpTag(head(args)), sym("var")) &&
      fixu32M.has(xaAirVOpArg1(head(args)))) ? mapPut(fixu32M, d0, true) : ((al_truthy(one) &&
      al_equal(dty, "i64") &&
      al_equal(op, "l.and") &&
      pairp(args) &&
      pairp(tail(args)) &&
      (al_truthy(xaAirLo32ImmFixu32P(head(args))) || al_truthy(xaAirLo32ImmFixu32P(head(tail(args)))))) ? mapPut(fixu32M, d0, true) : ((al_truthy(one) &&
      al_equal(dty, "i64") &&
      al_equal(op, "l.shl") &&
      pairp(args) &&
      pairp(tail(args)) &&
      al_equal(head(tail(args)), [sym("imm-i"), 3n]) &&
      al_truthy(xaAirLo32OpU32P(head(args), u32M))) ? mapPut(fixu32M, d0, true) : ((al_truthy(one) &&
      al_equal(dty, "val") &&
      al_equal(op, "l.fix.word") &&
      pairp(args) &&
      al_eq(xaAirVOpTag(head(args)), sym("var")) &&
      fixu32M.has(xaAirVOpArg1(head(args)))) ? mapPut(fixu32M, d0, true) : ((al_truthy(s1d) &&
      al_equal(dty, "val") &&
      al_equal(op, "h.refine") &&
      pairp(args) &&
      al_eq(xaAirVOpTag(head(args)), sym("var")) &&
      fixu32M.has(xaAirVOpArg1(head(args)))) ? mapPut(fixu32M, d0, true) : fixu32M)))));
    const u1 = (
      (!(al_truthy(one) && al_equal(dty, "i64")))
        ? u32M
        : (() => {
          const isU32 = ((!(al_eq(k1, kffM))) ? true : ((al_equal(op, "l.and") && pairp(args) && pairp(tail(args))) ? al_or(xaAirLo32OpU32P(head(args), u32M), () => xaAirLo32OpU32P(head(tail(args)), u32M)) : (al_equal(op, "l.rotr32") ? true : ((al_equal(op, "l.popcnt") || al_equal(op, "l.ctz") || al_equal(op, "l.clz")) ? true : ((al_equal(op, "l.zext") && pairp(args) && pairp(tail(args))) ? (() => {
            const w = xaAirOptKbWidth(xaAirVOpType(head(tail(args)), valtbl));
            return (al_bool((w > 0n)) && al_bool((w <= 32n)));
          })() : ((al_equal(op, "l.shr") &&
            pairp(args) &&
            pairp(tail(args)) &&
            al_eq(xaAirVOpTag(head(tail(args))), sym("imm-i"))) ? (
            (xaAirOptKbShcount(xaAirVOpArg1(head(tail(args)))) >= 32n)
              ? true
              : xaAirLo32OpU32P(head(args), u32M)
          ) : ((al_equal(op, "l.sar") &&
            pairp(args) &&
            pairp(tail(args)) &&
            al_equal(head(tail(args)), [sym("imm-i"), 3n]) &&
            al_eq(xaAirVOpTag(head(args)), sym("var"))) ? al_bool(fixu32M.has(xaAirVOpArg1(head(args)))) : (((al_equal(op, "l.or") || al_equal(op, "l.xor")) && pairp(args) && pairp(tail(args))) ? (al_truthy(xaAirLo32OpU32P(head(args), u32M)) ? xaAirLo32OpU32P(head(tail(args)), u32M) : null) : ((al_equal(op, "l.copy") && pairp(args)) ? xaAirLo32OpU32P(head(args), u32M) : ((al_equal(op, "l.select") && pairp(args) && pairp(tail(args)) && pairp(tail(tail(args)))) ? (
            al_truthy(xaAirLo32OpU32P(head(tail(args)), u32M))
              ? xaAirLo32OpU32P(nth(2n, args), u32M)
              : null
          ) : null))))))))));
          if (al_truthy(isU32)) {
            return mapPut(u32M, d0, true);
          } else {
            return u32M;
          }
        })()
    );
    const d1 = ((!(al_truthy(one) && al_equal(dty, "i64") && pairp(args) && pairp(tail(args)))) ? defs : (((al_equal(op, "l.shl") || al_equal(op, "l.shr")) &&
      al_truthy(xaAirLo32I64VarP(head(args), valtbl)) &&
      al_eq(xaAirVOpTag(head(tail(args))), sym("imm-i"))) ? (() => {
      const k = xaAirOptKbShcount(xaAirVOpArg1(head(tail(args))));
      if (((k >= 1n) && (k <= 31n))) {
        return mapPut(defs, d0, [(al_equal(op, "l.shl") ? sym("shl") : sym("shr")), xaAirVOpArg1(head(args)), k]);
      } else {
        return defs;
      }
    })() : (al_equal(op, "l.and") ? (() => {
      const src = xaAirLo32And32Src(args, valtbl, k1);
      if ((src === null)) {
        return defs;
      } else {
        return mapPut(defs, d0, [sym("and32"), src]);
      }
    })() : ((al_equal(op, "l.or") &&
      al_truthy(xaAirLo32I64VarP(head(args), valtbl)) &&
      al_truthy(xaAirLo32I64VarP(head(tail(args)), valtbl))) ? mapPut(defs, d0, [sym("or"), xaAirVOpArg1(head(args)), xaAirVOpArg1(head(tail(args)))]) : defs))));
    return xaAirLo32ScanInsts(insts, al_wrap((i + 1n)), n, valtbl, d1, u1, f1, k1);
  }
}

/** Scan all blocks in RPO order to populate `defs`, `u32-m`, `fixu32-m`, and `kff-m`. */
// local
function xaAirLo32ScanRpo(rpo: unknown, blocks: readonly unknown[], valtbl: unknown, defs: unknown, u32M: unknown, fixu32M: unknown, kffM: unknown): unknown {
  if ((rpo === null)) {
    return [defs, u32M, fixu32M, kffM];
  } else {
    const iv = xaAirBlkInsts(al_vec_ref(blocks, head(rpo)));
    const r = xaAirLo32ScanInsts(iv, 0n, al_len(iv), valtbl, defs, u32M, fixu32M, kffM);
    return xaAirLo32ScanRpo(tail(rpo), blocks, valtbl, nth(0n, r), nth(1n, r), nth(2n, r), nth(3n, r));
  }
}

/** Collect regular `jump`/`br` incoming argument lists per block id (`edges-m`) and mark irregular targets (`irr-m`). */
// local
function xaAirLo32CollectEdges(blocks: readonly unknown[], b: bigint, nb: bigint, blkidx: unknown, edgesM: unknown, irrM: unknown): unknown {
  if ((b >= nb)) {
    return cons(edgesM, irrM);
  } else {
    const blk = al_vec_ref(blocks, b);
    const ir0 = xaAirPwfIrrStk(
      xaAirBlkInstsOpsIrr(xaAirBlkInsts(blk), 0n, al_len(xaAirBlkInsts(blk)), null),
      blkidx,
      irrM
    );
    const tm = xaAirBlkTerm(blk);
    const top = ((tm === null) ? "" : al_str(xaAirTermOp(tm)));
    const ta = ((tm === null) ? null : xaAirTermArgs(tm));
    if ((al_equal(top, "jump") &&
      pairp(ta) &&
      (tail(ta) === null) &&
      al_eq(xaAirVOpTag(head(ta)), sym("blk-ref")))) {
      const t0 = (blkidx.get(xaAirVOpArg1(head(ta))) ?? null);
      return xaAirLo32CollectEdges(blocks, al_wrap((b + 1n)), nb, blkidx, (
        (t0 === null)
          ? edgesM
          : mapPut(edgesM, t0, cons(xaAirVOpArg2(head(ta)), (edgesM.get(t0) ?? null)))
      ), ir0);
    } else if ((al_equal(top, "br") &&
      (xaListLen(ta) === 3n) &&
      al_eq(xaAirVOpTag(nth(1n, ta)), sym("blk-ref")) &&
      al_eq(xaAirVOpTag(nth(2n, ta)), sym("blk-ref")))) {
      const t1 = (blkidx.get(xaAirVOpArg1(nth(1n, ta))) ?? null);
      const t2 = (blkidx.get(xaAirVOpArg1(nth(2n, ta))) ?? null);
      const e1 = (
        (t1 === null)
          ? edgesM
          : mapPut(edgesM, t1, cons(xaAirVOpArg2(nth(1n, ta)), (edgesM.get(t1) ?? null)))
      );
      const e2 = ((t2 === null) ? e1 : mapPut(e1, t2, cons(xaAirVOpArg2(nth(2n, ta)), (e1.get(t2) ?? null))));
      return xaAirLo32CollectEdges(blocks, al_wrap((b + 1n)), nb, blkidx, e2, ir0);
    } else {
      return xaAirLo32CollectEdges(blocks, al_wrap((b + 1n)), nb, blkidx, edgesM, ((tm === null) ? ir0 : xaAirPwfIrrStk(ta, blkidx, ir0)));
    }
  }
}

/** Collect any `blk-ref` operands inside `h.case` / `h.catch.enter` instructions of `insts[i..n)` as irregular. */
// local
function xaAirBlkInstsOpsIrr(insts: readonly unknown[], i: bigint, n: bigint, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    const ins = al_vec_ref(insts, i);
    const op = al_str(xaAirInstOp(ins));
    return xaAirBlkInstsOpsIrr(insts, al_wrap((i + 1n)), n, (
      (al_equal(op, "h.case") || al_equal(op, "h.catch.enter"))
        ? xaAppendFast(xaAirInstArgs(ins), acc)
        : acc
    ));
  }
}

/** True when every incoming edge arg at position `j` of param `pnm` is `u32` (or `pnm` itself, with >=1 non-self edge). */
// local
function xaAirLo32BpEdgesU32P(es: unknown, j: bigint, pnm: unknown, u32M: unknown, sawOther: unknown): unknown {
  if ((es === null)) {
    return sawOther;
  } else {
    const ea = head(es);
    if ((j >= xaListLen(ea))) {
      return null;
    } else {
      const a = nth(j, ea);
      if ((al_eq(xaAirVOpTag(a), sym("var")) && al_equal(xaAirVOpArg1(a), pnm))) {
        return xaAirLo32BpEdgesU32P(tail(es), j, pnm, u32M, sawOther);
      } else if (al_truthy(xaAirLo32OpU32P(a, u32M))) {
        return xaAirLo32BpEdgesU32P(tail(es), j, pnm, u32M, true);
      } else {
        return null;
      }
    }
  }
}

/** True when every incoming edge arg at position `j` of param `pnm` is in `fixu32-m` (or `pnm`, with >=1 non-self edge). */
// local
function xaAirLo32BpEdgesFixu32P(es: unknown, j: bigint, pnm: unknown, fixu32M: unknown, sawOther: unknown): unknown {
  if ((es === null)) {
    return sawOther;
  } else {
    const ea = head(es);
    if ((j >= xaListLen(ea))) {
      return null;
    } else {
      const a = nth(j, ea);
      if ((al_eq(xaAirVOpTag(a), sym("var")) && al_equal(xaAirVOpArg1(a), pnm))) {
        return xaAirLo32BpEdgesFixu32P(tail(es), j, pnm, fixu32M, sawOther);
      } else if ((al_eq(xaAirVOpTag(a), sym("var")) && fixu32M.has(xaAirVOpArg1(a)))) {
        return xaAirLo32BpEdgesFixu32P(tail(es), j, pnm, fixu32M, true);
      } else if (al_truthy(xaAirLo32ImmU32P(a))) {
        return xaAirLo32BpEdgesFixu32P(tail(es), j, pnm, fixu32M, true);
      } else {
        return null;
      }
    }
  }
}

/** Add `u32`-proven `"i64"` and `fixu32`-proven `"val"` block params of `ps` to `(u32-m fixu32-m chg)`. */
// local
function xaAirLo32BpParams(ps: unknown, j: bigint, es: unknown, u32M: unknown, fixu32M: unknown, chg: unknown): unknown {
  if ((ps === null)) {
    return [u32M, fixu32M, chg];
  } else {
    const p = head(ps);
    const pnm = xaAirVParamName(p);
    const pty = al_str(xaAirVParamType(p));
    if ((al_equal(pty, "i64") &&
      (!u32M.has(pnm)) &&
      al_truthy(xaAirLo32BpEdgesU32P(es, j, pnm, u32M, null)))) {
      return xaAirLo32BpParams(tail(ps), al_wrap((j + 1n)), es, mapPut(u32M, pnm, true), fixu32M, true);
    } else if ((al_equal(pty, "val") &&
      (!fixu32M.has(pnm)) &&
      al_truthy(xaAirLo32BpEdgesFixu32P(es, j, pnm, fixu32M, null)))) {
      return xaAirLo32BpParams(tail(ps), al_wrap((j + 1n)), es, u32M, mapPut(fixu32M, pnm, true), true);
    } else {
      return xaAirLo32BpParams(tail(ps), al_wrap((j + 1n)), es, u32M, fixu32M, chg);
    }
  }
}

/** Propagate `u32-m` and `fixu32-m` into non-entry, non-handler, non-irregular block parameters. */
// local
function xaAirLo32BpBlks(blocks: readonly unknown[], b: bigint, nb: bigint, edgesM: unknown, irrM: unknown, u32M: unknown, fixu32M: unknown, chg: unknown): unknown {
  if ((b >= nb)) {
    return [u32M, fixu32M, chg];
  } else {
    const blk = al_vec_ref(blocks, b);
    const ps = xaAirBlkParams(blk);
    const es = (edgesM.get(b) ?? null);
    if (((ps === null) ||
      (es === null) ||
      irrM.has(b) ||
      al_truthy(xaAirVHasAttrP(xaAirBlkAttrs(blk), "handler")))) {
      return xaAirLo32BpBlks(blocks, al_wrap((b + 1n)), nb, edgesM, irrM, u32M, fixu32M, chg);
    } else {
      const r = xaAirLo32BpParams(ps, 0n, es, u32M, fixu32M, chg);
      return xaAirLo32BpBlks(blocks, al_wrap((b + 1n)), nb, edgesM, irrM, nth(0n, r), nth(1n, r), nth(2n, r));
    }
  }
}

/** Mark every `var` anywhere in operand list `stk` into map `m`. */
// local
function xaAirLo32MarkVars(stk: unknown, m: unknown): unknown {
  if ((stk === null)) {
    return m;
  } else {
    const o = head(stk);
    if ((!pairp(o))) {
      return xaAirLo32MarkVars(tail(stk), m);
    } else if ((al_eq(head(o), sym("var")) && pairp(tail(o)))) {
      return xaAirLo32MarkVars(tail(stk), mapPut(m, nth(1n, o), true));
    } else {
      return xaAirLo32MarkVars(xaAppendFast(o, tail(stk)), m);
    }
  }
}

/** True when single-dst `op` is pure and side-effect-free so an unused def can be skipped during backward `need64`. */
// local
function xaAirLo32PureOpP(op: unknown): unknown {
  return xaSetHas(
    op,
    " l.add l.sub l.mul l.and l.or l.xor l.shl l.shr l.sar l.rotr32 l.copy l.select l.zext l.sext l.trunc l.not l.neg l.popcnt l.ctz l.clz "
  );
}

/** Mark all operands of `ins` in `used-m` and only those whose high 32 bits may be observed in `need64`. */
// local
function xaAirLo32BackInst(ins: unknown, valtbl: unknown, kffM: unknown, usedM: unknown, need64: unknown): unknown {
  const dsts = xaAirInstDsts(ins);
  const op = al_str(xaAirInstOp(ins));
  const args = xaAirInstArgs(ins);
  const one = (pairp(dsts) && al_bool((tail(dsts) === null)));
  const d0 = (al_truthy(one) ? xaAirVDstName(head(dsts)) : null);
  const dty = (al_truthy(one) ? al_str(xaAirVParamType(head(dsts))) : "");
  if ((al_truthy(one) &&
    al_truthy(xaAirLo32PureOpP(op)) &&
    (!al_truthy(xaAirR1PinnedInstP(ins))) &&
    (!usedM.has(d0)))) {
    return cons(usedM, need64);
  } else {
    const u1 = xaAirLo32MarkVars(args, usedM);
    const dN64 = (
      al_bool((!al_truthy(one))) ||
      (
        al_bool((!(al_equal(dty, "i64")))) ||
        (al_bool((!(xaAirInstFacts(ins) === null))) || al_bool(need64.has(d0)))
      )
    );
    const n1 = ((al_truthy(one) &&
      al_equal(dty, "i64") &&
      al_equal(op, "l.and") &&
      pairp(args) &&
      pairp(tail(args))) ? (() => {
      const a0 = head(args);
      const a1 = head(tail(args));
      if ((al_truthy(xaAirLo32ImmU32P(a1)) || al_truthy(xaAirLo32ImmFfP(a1, kffM)))) {
        return xaAirLo32MarkVars([a1], need64);
      } else if ((al_truthy(xaAirLo32ImmU32P(a0)) || al_truthy(xaAirLo32ImmFfP(a0, kffM)))) {
        return xaAirLo32MarkVars([a0], need64);
      } else if (al_truthy(dN64)) {
        return xaAirLo32MarkVars(args, need64);
      } else {
        return need64;
      }
    })() : ((al_truthy(one) &&
      al_equal(dty, "i64") &&
      al_equal(op, "l.rotr32") &&
      pairp(args) &&
      pairp(tail(args))) ? xaAirLo32MarkVars([head(tail(args))], need64) : ((al_truthy(one) &&
      al_equal(op, "l.trunc") &&
      pairp(args) &&
      pairp(tail(args)) &&
      al_truthy((() => {
        const w = xaAirOptKbWidth(dty);
        return (al_bool((w > 0n)) && al_bool((w <= 32n)));
      })())) ? need64 : (((!al_truthy(dN64)) &&
      (al_equal(op, "l.add") ||
        al_equal(op, "l.sub") ||
        al_equal(op, "l.mul") ||
        al_equal(op, "l.or") ||
        al_equal(op, "l.xor") ||
        al_equal(op, "l.copy"))) ? need64 : (((!al_truthy(dN64)) && al_equal(op, "l.shl") && pairp(args) && pairp(tail(args))) ? xaAirLo32MarkVars([head(tail(args))], need64) : xaAirLo32MarkVars(args, need64))))));
    return cons(u1, n1);
  }
}

/** Walk block instructions `i` down to `0` updating `(used-m . need64)`. */
// local
function xaAirLo32BackInsts(insts: readonly unknown[], i: bigint, valtbl: unknown, kffM: unknown, usedM: unknown, need64: unknown): unknown {
  if ((i < 0n)) {
    return cons(usedM, need64);
  } else {
    const r = xaAirLo32BackInst(al_vec_ref(insts, i), valtbl, kffM, usedM, need64);
    return xaAirLo32BackInsts(insts, al_wrap((i - 1n)), valtbl, kffM, head(r), tail(r));
  }
}

/** Build a set of block indices present in `rpo`. */
// local
function xaAirLo32RpoSet(rpo: unknown, acc: unknown): unknown {
  if ((rpo === null)) {
    return acc;
  } else {
    return xaAirLo32RpoSet(tail(rpo), mapPut(acc, head(rpo), true));
  }
}

/** Seed `used-m` and `need64` from relational facts in block params `ps`. */
// local
function xaAirLo32SeedPfacts(ps: unknown, usedM: unknown, need64: unknown): unknown {
  if ((ps === null)) {
    return cons(usedM, need64);
  } else {
    const fs = xaAirVParamFacts(head(ps));
    if ((fs === null)) {
      return xaAirLo32SeedPfacts(tail(ps), usedM, need64);
    } else {
      return xaAirLo32SeedPfacts(tail(ps), xaAirDbpMarkFacts(fs, usedM), xaAirDbpMarkFacts(fs, need64));
    }
  }
}

/** Seed `used-m` and `need64` from instruction facts (always) and instruction args (for non-RPO blocks). */
// local
function xaAirLo32SeedInsts(insts: readonly unknown[], i: bigint, n: bigint, markArgsP: unknown, usedM: unknown, need64: unknown): unknown {
  if ((i >= n)) {
    return cons(usedM, need64);
  } else {
    const ins = al_vec_ref(insts, i);
    const fs = xaAirInstFacts(ins);
    const u0 = ((fs === null) ? usedM : xaAirDbpMarkFacts(fs, usedM));
    const n0 = ((fs === null) ? need64 : xaAirDbpMarkFacts(fs, need64));
    const as = (al_truthy(markArgsP) ? xaAirInstArgs(ins) : null);
    const u1 = ((as === null) ? u0 : xaAirLo32MarkVars(as, u0));
    const n1 = ((as === null) ? n0 : xaAirLo32MarkVars(as, n0));
    return xaAirLo32SeedInsts(insts, al_wrap((i + 1n)), n, markArgsP, u1, n1);
  }
}

/** Seed `used-m` and `need64` from terminators, relational facts, and any non-RPO blocks across `b..nb-1`. */
// local
function xaAirLo32SeedTerms(blocks: readonly unknown[], b: bigint, nb: bigint, rpoM: unknown, usedM: unknown, need64: unknown): unknown {
  if ((b >= nb)) {
    return cons(usedM, need64);
  } else {
    const blk = al_vec_ref(blocks, b);
    const tm = xaAirBlkTerm(blk);
    const ta = ((tm === null) ? null : xaAirTermArgs(tm));
    const u0 = ((ta === null) ? usedM : xaAirLo32MarkVars(ta, usedM));
    const n0 = ((ta === null) ? need64 : xaAirLo32MarkVars(ta, need64));
    const pf = xaAirLo32SeedPfacts(xaAirBlkParams(blk), u0, n0);
    const iv = xaAirBlkInsts(blk);
    const ir = xaAirLo32SeedInsts(iv, 0n, al_len(iv), al_bool((!rpoM.has(b))), head(pf), tail(pf));
    return xaAirLo32SeedTerms(blocks, al_wrap((b + 1n)), nb, rpoM, head(ir), tail(ir));
  }
}

/** Single reverse-RPO backward sweep computing `need64` (exact for non-terminator SSA uses). */
// local
function xaAirLo32BackRrpo(rrpo: unknown, blocks: readonly unknown[], valtbl: unknown, kffM: unknown, usedM: unknown, need64: unknown): unknown {
  if ((rrpo === null)) {
    return need64;
  } else {
    const iv = xaAirBlkInsts(al_vec_ref(blocks, head(rrpo)));
    const r = xaAirLo32BackInsts(iv, al_wrap((al_len(iv) - 1n)), valtbl, kffM, usedM, need64);
    return xaAirLo32BackRrpo(tail(rrpo), blocks, valtbl, kffM, head(r), tail(r));
  }
}

/** Unwrap `x = (l.and y 4294967295)` -> `y` when `defs` records `and32`, else `x`. */
// local
function xaAirLo32UnwrapAnd32(x: unknown, defs: unknown): unknown {
  const dx = (defs.get(x) ?? null);
  if ((pairp(dx) && al_eq(head(dx), sym("and32")))) {
    return head(tail(dx));
  } else {
    return x;
  }
}

/**
 * Match `{va, vb} = {(l.shl x k), (l.shr x (32 - k))}` (or masked `l.shl` when `allow-mask-shl`) for `u32` `x`.
 * Returns `(raw-x . r)` for `(l.rotr32 raw-x (i r))`, or nil.
 */
// local
function xaAirLo32MatchRotPair(va: unknown, vb: unknown, defs: unknown, u32M: unknown, allowMaskShl: unknown): unknown {
  const da0 = (defs.get(va) ?? null);
  const db0 = (defs.get(vb) ?? null);
  const da = (
    (al_truthy(allowMaskShl) && pairp(da0) && al_eq(head(da0), sym("and32")))
      ? (defs.get(head(tail(da0))) ?? null)
      : da0
  );
  const db = (
    (al_truthy(allowMaskShl) && pairp(db0) && al_eq(head(db0), sym("and32")))
      ? (defs.get(head(tail(db0))) ?? null)
      : db0
  );
  if ((pairp(da) &&
    al_eq(head(da), sym("shl")) &&
    pairp(db) &&
    al_eq(head(db), sym("shr")) &&
    al_equal(nth(1n, da), nth(1n, db)) &&
    (al_wrap((nth(2n, da) + nth(2n, db))) === 32n) &&
    u32M.has(nth(1n, da)) &&
    ((!al_truthy(allowMaskShl)) || (pairp(da0) && al_eq(head(da0), sym("and32")))))) {
    return cons(xaAirLo32UnwrapAnd32(nth(1n, da), defs), nth(2n, db));
  } else if ((pairp(db) &&
    al_eq(head(db), sym("shl")) &&
    pairp(da) &&
    al_eq(head(da), sym("shr")) &&
    al_equal(nth(1n, db), nth(1n, da)) &&
    (al_wrap((nth(2n, db) + nth(2n, da))) === 32n) &&
    u32M.has(nth(1n, db)) &&
    ((!al_truthy(allowMaskShl)) || (pairp(db0) && al_eq(head(db0), sym("and32")))))) {
    return cons(xaAirLo32UnwrapAnd32(nth(1n, db), defs), nth(2n, da));
  } else {
    return null;
  }
}

/** Phase 1: rewrite 32-bit rotate patterns and `l.rotr32 (l.and y 0xffffffff) r` in `insts[i..n)`. */
// local
function xaAirLo32RotInsts(insts: readonly unknown[], i: bigint, n: bigint, valtbl: unknown, defs: unknown, u32M: unknown, kffM: unknown, need64: unknown, acc: unknown, chg: unknown): unknown {
  if ((i >= n)) {
    return cons((al_truthy(chg) ? xaAirListToVec(reverse(acc)) : insts), chg);
  } else {
    const ins = al_vec_ref(insts, i);
    const dsts = xaAirInstDsts(ins);
    const one = (
      pairp(dsts) &&
      (al_bool((tail(dsts) === null)) && al_bool((!al_truthy(xaAirR1PinnedInstP(ins)))))
    );
    const d0 = (al_truthy(one) ? xaAirVDstName(head(dsts)) : null);
    const dty = (al_truthy(one) ? al_str(xaAirVParamType(head(dsts))) : "");
    const op = al_str(xaAirInstOp(ins));
    const args = xaAirInstArgs(ins);
    const rot = ((!(al_truthy(one) && al_equal(dty, "i64") && pairp(args) && pairp(tail(args)))) ? null : ((al_equal(op, "l.or") &&
      al_truthy(xaAirLo32I64VarP(head(args), valtbl)) &&
      al_truthy(xaAirLo32I64VarP(head(tail(args)), valtbl))) ? (() => {
      const va = xaAirVOpArg1(head(args));
      const vb = xaAirVOpArg1(head(tail(args)));
      return al_or(
        (
          ((xaAirInstFacts(ins) === null) && (!need64.has(d0)))
            ? xaAirLo32MatchRotPair(va, vb, defs, u32M, null)
            : null
        ),
        () => xaAirLo32MatchRotPair(va, vb, defs, u32M, true)
      );
    })() : (al_equal(op, "l.and") ? (() => {
      const src = xaAirLo32And32Src(args, valtbl, kffM);
      const ds = ((src === null) ? null : (defs.get(src) ?? null));
      if ((pairp(ds) && al_eq(head(ds), sym("or")))) {
        return xaAirLo32MatchRotPair(nth(1n, ds), nth(2n, ds), defs, u32M, null);
      } else {
        return null;
      }
    })() : ((al_equal(op, "l.rotr32") && al_truthy(xaAirLo32I64VarP(head(args), valtbl))) ? (() => {
      const x = xaAirVOpArg1(head(args));
      const u = xaAirLo32UnwrapAnd32(x, defs);
      if (al_equal(u, x)) {
        return null;
      } else {
        return cons(u, head(tail(args)));
      }
    })() : null))));
    if ((rot === null)) {
      return xaAirLo32RotInsts(insts, al_wrap((i + 1n)), n, valtbl, defs, u32M, kffM, need64, (al_truthy(chg) ? cons(ins, acc) : acc), chg);
    } else {
      const kOp = (numberp(tail(rot)) ? [sym("imm-i"), tail(rot)] : tail(rot));
      const nins = xaAirMkInst(
        dsts,
        "l.rotr32",
        [[sym("var"), head(rot)], kOp],
        xaAirInstFacts(ins),
        xaAirInstSrc(ins),
        xaAirInstAttrs(ins)
      );
      const acc0 = (al_truthy(chg) ? acc : xaAirOptGvnPrefix(insts, 0n, i, null));
      return xaAirLo32RotInsts(insts, al_wrap((i + 1n)), n, valtbl, defs, u32M, kffM, need64, cons(nins, acc0), true);
    }
  }
}

/** Phase 1 across blocks `b..nb-1`. */
// local
function xaAirLo32RotBlks(blocks: readonly unknown[], b: bigint, nb: bigint, valtbl: unknown, defs: unknown, u32M: unknown, kffM: unknown, need64: unknown, acc: unknown, chg: unknown): unknown {
  if ((b >= nb)) {
    return cons((al_truthy(chg) ? xaAirListToVec(reverse(acc)) : blocks), chg);
  } else {
    const blk = al_vec_ref(blocks, b);
    const iv = xaAirBlkInsts(blk);
    const r = xaAirLo32RotInsts(iv, 0n, al_len(iv), valtbl, defs, u32M, kffM, need64, null, null);
    const nbk = (
      al_truthy(tail(r))
        ? xaAirMkBlk(
          b,
          xaAirBlkName(blk),
          xaAirBlkParams(blk),
          head(r),
          xaAirBlkTerm(blk),
          xaAirBlkAttrs(blk)
        )
        : blk
    );
    return xaAirLo32RotBlks(blocks, al_wrap((b + 1n)), nb, valtbl, defs, u32M, kffM, need64, cons(nbk, acc), (al_truthy(chg) ? chg : tail(r)));
  }
}

/** Resolve transitive `subst` chain `v -> root` for `lo32` elision. */
// local
function xaAirLo32SubstRoot(v: unknown, subst: unknown): unknown {
  const hit = (subst.get(v) ?? null);
  if ((pairp(hit) && al_eq(head(hit), sym("var")))) {
    return xaAirLo32SubstRoot(head(tail(hit)), subst);
  } else {
    return v;
  }
}

/** Phase 2: replace dead `(l.and x 4294967295)` (not in `need64`) and `(l.sar (l.shl u32 3) 3)` with `(l.add root 0)`. */
// local
function xaAirLo32ElideInsts(insts: readonly unknown[], i: bigint, n: bigint, valtbl: unknown, defs: unknown, u32M: unknown, kffM: unknown, need64: unknown, subst: unknown, acc: unknown, chg: unknown): unknown {
  if ((i >= n)) {
    return [(al_truthy(chg) ? xaAirListToVec(reverse(acc)) : insts), subst, chg];
  } else {
    const ins = al_vec_ref(insts, i);
    const dsts = xaAirInstDsts(ins);
    const one = (
      pairp(dsts) &&
      (al_bool((tail(dsts) === null)) && al_bool((!al_truthy(xaAirR1PinnedInstP(ins)))))
    );
    const d0 = (al_truthy(one) ? xaAirVDstName(head(dsts)) : null);
    const dty = (al_truthy(one) ? al_str(xaAirVParamType(head(dsts))) : "");
    const op = al_str(xaAirInstOp(ins));
    const args = xaAirInstArgs(ins);
    const src0 = ((!(al_truthy(one) && al_equal(dty, "i64") && (xaAirInstFacts(ins) === null))) ? null : ((al_equal(op, "l.and") && (!need64.has(d0))) ? xaAirLo32And32Src(args, valtbl, kffM) : ((al_equal(op, "l.sar") &&
      pairp(args) &&
      pairp(tail(args)) &&
      al_truthy(xaAirLo32I64VarP(head(args), valtbl)) &&
      al_equal(head(tail(args)), [sym("imm-i"), 3n])) ? (() => {
      const da = (defs.get(xaAirVOpArg1(head(args))) ?? null);
      if ((pairp(da) && al_eq(head(da), sym("shl")) && (nth(2n, da) === 3n) && u32M.has(nth(1n, da)))) {
        return nth(1n, da);
      } else {
        return null;
      }
    })() : null)));
    if ((src0 === null)) {
      return xaAirLo32ElideInsts(insts, al_wrap((i + 1n)), n, valtbl, defs, u32M, kffM, need64, subst, (al_truthy(chg) ? cons(ins, acc) : acc), chg);
    } else {
      const src = xaAirLo32SubstRoot(src0, subst);
      const nins = xaAirMkInst(
        dsts,
        "l.add",
        [[sym("var"), src], [sym("imm-i"), 0n]],
        null,
        xaAirInstSrc(ins),
        xaAirInstAttrs(ins)
      );
      const acc0 = (al_truthy(chg) ? acc : xaAirOptGvnPrefix(insts, 0n, i, null));
      return xaAirLo32ElideInsts(insts, al_wrap((i + 1n)), n, valtbl, defs, u32M, kffM, need64, mapPut(subst, d0, [sym("var"), src]), cons(nins, acc0), true);
    }
  }
}

/** Phase 2 across blocks `b..nb-1`. */
// local
function xaAirLo32ElideBlks(blocks: readonly unknown[], b: bigint, nb: bigint, valtbl: unknown, defs: unknown, u32M: unknown, kffM: unknown, need64: unknown, subst: unknown, acc: unknown, chg: unknown): unknown {
  if ((b >= nb)) {
    return [(al_truthy(chg) ? xaAirListToVec(reverse(acc)) : blocks), subst, chg];
  } else {
    const blk = al_vec_ref(blocks, b);
    const iv = xaAirBlkInsts(blk);
    const r = xaAirLo32ElideInsts(iv, 0n, al_len(iv), valtbl, defs, u32M, kffM, need64, subst, null, null);
    const nbk = (
      al_truthy(nth(2n, r))
        ? xaAirMkBlk(
          b,
          xaAirBlkName(blk),
          xaAirBlkParams(blk),
          nth(0n, r),
          xaAirBlkTerm(blk),
          xaAirBlkAttrs(blk)
        )
        : blk
    );
    return xaAirLo32ElideBlks(blocks, al_wrap((b + 1n)), nb, valtbl, defs, u32M, kffM, need64, nth(1n, r), cons(nbk, acc), (al_truthy(chg) ? chg : nth(2n, r)));
  }
}

/**
 * `-O2` demanded-lo32 & 32-bit rotate recognition pass: rewrites `u32` shift-or rotates to `l.rotr32` and elides
 * redundant `l.and _ 4294967295` masks whose upper 32 bits are never observed.
 */
export function xaAirOptKbLo32Fn(fn: unknown): unknown {
  const blocks = xaAirFnBlocks(fn);
  const nb = (vecp(blocks) ? al_len(blocks) : 0n);
  if (((nb === 0n) ||
    (!al_truthy(xaAirOptLoopEnabledP(fn))) ||
    (!(al_truthy(xaAirLo32HasCandBlks(blocks, 0n, nb, 0n)))))) {
    return fn;
  } else {
    const blkidx = xaAirFnBlkidx(fn);
    const valtbl = xaAirFnValtbl(fn);
    const rpo = nth(1n, xaAirOptBlksPri(blocks, blkidx));
    const rpoM = xaAirLo32RpoSet(rpo, new Map());
    const rrpo = reverse(rpo);
    const f0 = xaAirLo32SeedParams(xaAirBlkParams(al_vec_ref(blocks, 0n)), new Map());
    const s1 = xaAirLo32ScanRpo(rpo, blocks, valtbl, new Map(), new Map(), f0, new Map());
    const ed = xaAirLo32CollectEdges(blocks, 0n, nb, blkidx, new Map(), new Map());
    const bp = xaAirLo32BpBlks(blocks, 1n, nb, head(ed), tail(ed), nth(1n, s1), nth(2n, s1), null);
    const s2 = (
      al_truthy(nth(2n, bp))
        ? xaAirLo32ScanRpo(rpo, blocks, valtbl, nth(0n, s1), nth(0n, bp), nth(1n, bp), nth(3n, s1))
        : s1
    );
    const kff = nth(3n, s2);
    const ts1 = xaAirLo32SeedTerms(blocks, 0n, nb, rpoM, new Map(), new Map());
    const n641 = xaAirLo32BackRrpo(rrpo, blocks, valtbl, kff, head(ts1), tail(ts1));
    const p1 = xaAirLo32RotBlks(blocks, 0n, nb, valtbl, nth(0n, s2), nth(1n, s2), kff, n641, null, null);
    const blks1 = head(p1);
    const n642 = (
      al_truthy(tail(p1))
        ? (() => {
          const ts2 = xaAirLo32SeedTerms(blks1, 0n, nb, rpoM, new Map(), new Map());
          return xaAirLo32BackRrpo(rrpo, blks1, valtbl, kff, head(ts2), tail(ts2));
        })()
        : n641
    );
    const p2 = xaAirLo32ElideBlks(blks1, 0n, nb, valtbl, nth(0n, s2), nth(1n, s2), kff, n642, new Map(), null, null);
    if ((!(al_truthy(tail(p1)) || al_truthy(nth(2n, p2))))) {
      return fn;
    } else {
      const bv0 = nth(0n, p2);
      const sub = nth(1n, p2);
      const bv = ((al_len(sub) === 0n) ? bv0 : xaAirOptApplySubstBlks(bv0, 0n, nb, sub, null));
      return xaAirOptLCfgDce(xaAirOptRebuildFn(fn, bv));
    }
  }
}

