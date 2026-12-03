// [Alien pure view (ts) | 598 fns, 0 structs | 6 effectful]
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

/** Backend AArch64 type aliases (Wave 1+2 parameterized containers). */
export type XaBeA64StrList = readonly string[];

export type XaBeA64I64List = readonly bigint[];

export type XaBeA64I64Pair = [bigint, bigint];

export type XaBeA64SlotMap = ReadonlyMap<bigint, bigint>;

export type XaBeA64RegOffList = readonly [string, bigint][];

export type XaBeA64RegPairList = readonly [bigint, bigint][];

export type XaBeA64Alist<K, V> = readonly [K, V][];

/**
 * Check whether a signed integer fits in Alien's 61-bit tagged fixnum range
 * ([-2^60, 2^60 - 1]) so immediate constants avoid heap bigint boxing.
 */
export function xaBeA64FixnumFits(n: unknown): unknown {
  return (al_bool((n >= -1152921504606846976n)) && al_bool((n <= 1152921504606846975n)));
}

/** Check whether a signed integer fits in signed 32-bit range ([-2^31, 2^31 - 1]). */
export function xaBeA64I32Fits(n: unknown): unknown {
  return (al_bool((n >= -2147483648n)) && al_bool((n <= 2147483647n)));
}

/**
 * Round a non-negative integer up to the next multiple of `align` (used for
 * 16B stack frames, 64KiB ELF segments, and static data object alignment).
 */
export function xaBeA64AlignUp(n: bigint, align: bigint): bigint {
  if (((align <= 1n) || (n <= 0n))) {
    if ((n < 0n)) {
      return 0n;
    } else {
      return n;
    }
  } else {
    const rem = al_mod(n, align);
    if (al_equal(rem, 0n)) {
      return n;
    } else {
      return (n + (align - rem));
    }
  }
}

/** Return the larger of two fixnums; used to compute peak frame staging slots. */
export function xaBeA64Max2(a: bigint, b: bigint): bigint {
  if ((a >= b)) {
    return a;
  } else {
    return b;
  }
}

/** Structural list membership predicate used for forbidden-register filtering and selftests. */
export function xaBeA64InListP<A>(x: A, xs: readonly A[]): boolean {
  if ((xs === null)) {
    return null;
  } else if (al_equal(x, head(xs))) {
    return true;
  } else {
    return xaBeA64InListP(x, tail(xs));
  }
}

/** Tail-recursive helper concatenating diagnostic entries with "; " separators. */
export function xaBeA64JoinErrsLoop(errs: unknown, acc: unknown): unknown {
  if ((errs === null)) {
    return acc;
  } else if (pairp(errs)) {
    const s = (stringp(head(errs)) ? head(errs) : formatSexp(head(errs)));
    return xaBeA64JoinErrsLoop(tail(errs), (al_equal(acc, "") ? s : xaCat3(acc, "; ", s)));
  } else {
    if (stringp(errs)) {
      return errs;
    } else {
      return formatSexp(errs);
    }
  }
}

/** Format a list of verifier or IR-checker error values into a single message string. */
export function xaBeA64JoinErrs(errs: unknown): unknown {
  return xaBeA64JoinErrsLoop(errs, "");
}

/** Decode an ASCII hex character ('0'-'9', 'a'-'f', 'A'-'F') to 0..15, or -1. */
export function xaBeA64HexDigit(cc: bigint): bigint {
  if (((cc >= 48n) && (cc <= 57n))) {
    return al_wrap((cc - 48n));
  } else if (((cc >= 97n) && (cc <= 102n))) {
    return al_wrap((10n + al_wrap((cc - 97n))));
  } else if (((cc >= 65n) && (cc <= 70n))) {
    return al_wrap((10n + al_wrap((cc - 65n))));
  } else {
    return -1n;
  }
}

/** Tail-recursively parse hexadecimal digits into an unsigned integer accumulator. */
export function xaBeA64ParseHexLoop(s: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    const d = xaBeA64HexDigit(al_at(s, i));
    if ((d < 0n)) {
      return acc;
    } else {
      return xaBeA64ParseHexLoop(s, al_wrap((i + 1n)), n, ((acc * 16n) + d));
    }
  }
}

/** Reinterpret an unsigned 64-bit value above INT64_MAX as a signed two's-complement i64. */
export function xaBeA64U64ToI64(u: unknown): unknown {
  if ((u > 9223372036854775807n)) {
    return (u - 18446744073709551616n);
  } else {
    return u;
  }
}

/** Parse a "0x..." float bit-pattern literal into a signed 64-bit integer. */
export function xaBeA64ParseHexI64(s: unknown): unknown {
  return xaBeA64U64ToI64(xaBeA64ParseHexLoop(s, 2n, al_len(s), 0n));
}

/** Map symbolic IEEE-754 special literals (+inf, -inf, nan) to their signed 64-bit encodings. */
export function xaBeA64FloatSpecialBits(s: unknown): unknown {
  const low = stringDowncase(s);
  if ((al_equal(low, "inf") || al_equal(low, "+inf"))) {
    return 9218868437227405312n;
  } else if (al_equal(low, "-inf")) {
    return -4503599627370496n;
  } else if (al_equal(low, "nan")) {
    return 9221120237041090560n;
  } else {
    return null;
  }
}

/** Push vector elements in reverse index order onto the quote-normalizer work stack. */
export function xaBeA64NormQvalPushVec(v: unknown, i: unknown, n: unknown, stk: unknown): unknown {
  if ((i < 0n)) {
    return stk;
  } else {
    return xaBeA64NormQvalPushVec(v, al_wrap((i - 1n)), n, cons([sym("eval"), al_vec_ref(v, i)], stk));
  }
}

/** Convert a compile-time map literal into an association list for quote initialization. */
export function xaBeA64NormQvalMapAlist<Tk, Tv>(ks: readonly Tk[], m: ReadonlyMap<Tk, Tv>, acc: XaBeA64Alist<Tk, Tv>): XaBeA64Alist<Tk, Tv> {
  if ((ks === null)) {
    return reverse(acc);
  } else {
    const k = head(ks);
    return xaBeA64NormQvalMapAlist(tail(ks), m, cons(cons(k, m.get(k)), acc));
  }
}

/**
 * Iterative stack machine rewriting nested vectors and maps in quoted AIR data
 * into tagged __xa_vec_lit / __xa_map_lit lists for module quote interning.
 */
export function xaBeA64NormQvalLoop(stk: unknown, valstk: unknown): unknown {
  if ((stk === null)) {
    if (pairp(valstk)) {
      return head(valstk);
    } else {
      return null;
    }
  } else {
    const cmd = head(stk);
    const rem = tail(stk);
    const tag = head(cmd);
    if (al_eq(tag, sym("eval"))) {
      const x = nth(1n, cmd);
      if (mapp(x)) {
        const alist = xaBeA64NormQvalMapAlist(mapKeys(x), x, null);
        return xaBeA64NormQvalLoop(cons([sym("eval"), alist], cons([sym("mkmap")], rem)), valstk);
      } else if (vecp(x)) {
        const n = al_len(x);
        return xaBeA64NormQvalLoop(xaBeA64NormQvalPushVec(x, al_wrap((n - 1n)), n, cons([sym("mkvec"), n], rem)), valstk);
      } else if (pairp(x)) {
        return xaBeA64NormQvalLoop(cons([sym("eval"), head(x)], cons([sym("eval"), tail(x)], cons([sym("mkcons")], rem))), valstk);
      } else {
        return xaBeA64NormQvalLoop(rem, cons(x, valstk));
      }
    } else if (al_eq(tag, sym("mkcons"))) {
      const d = head(valstk);
      const a = head(tail(valstk));
      return xaBeA64NormQvalLoop(rem, cons(cons(a, d), tail(tail(valstk))));
    } else if (al_eq(tag, sym("mkmap"))) {
      return xaBeA64NormQvalLoop(rem, cons(cons(sym("__xa_map_lit"), head(valstk)), tail(valstk)));
    } else if (al_eq(tag, sym("mkvec"))) {
      return xaBeA64NormQvalTake(nth(1n, cmd), rem, valstk, null);
    } else {
      return xaBeA64NormQvalLoop(rem, valstk);
    }
  }
}

/** Pop k normalized elements from the value stack and wrap them in a __xa_vec_lit list. */
export function xaBeA64NormQvalTake(k: unknown, rem: unknown, valstk: unknown, acc: unknown): unknown {
  if ((k <= 0n)) {
    return xaBeA64NormQvalLoop(rem, cons(cons(sym("__xa_vec_lit"), acc), valstk));
  } else {
    return xaBeA64NormQvalTake(al_wrap((k - 1n)), rem, tail(valstk), cons(head(valstk), acc));
  }
}

/** Normalize a quoted constant datum so xa-cmod-add-quote and init-qval can serialize it. */
export function xaBeA64NormQval(x: unknown): unknown {
  return xaBeA64NormQvalLoop([[sym("eval"), x]], null);
}

/** Resolve an AIR function name to its AArch64 code label, defaulting to "xfn_<name>". */
export function xaBeA64FnLbl(fname: unknown, fnLblMap: unknown): unknown {
  const h = ((fnLblMap === null) ? null : fnLblMap.get(fname));
  if ((h === null)) {
    return ("xfn_" + fname);
  } else {
    return nth(0n, h);
  }
}

/**
 * Resolve a function or __xa_b_ builtin name to its static closure label, keeping
 * builtin closures protected from user function-map overrides.
 */
export function xaBeA64CloLbl(fname: unknown, fnLblMap: unknown): unknown {
  if (((al_len(fname) >= 7n) && al_equal(al_sub(fname, 0n, 7n), "__xa_b_"))) {
    const bi = xaBuiltinInfo(al_sub(fname, 7n, al_len(fname)));
    if ((!(bi === null))) {
      return nth(2n, bi);
    } else {
      return null;
    }
  } else {
    const h = ((fnLblMap === null) ? null : fnLblMap.get(fname));
    if ((!(h === null))) {
      return nth(1n, h);
    } else {
      const bi = xaBuiltinInfo(fname);
      if ((!(bi === null))) {
        return nth(2n, bi);
      } else {
        return ("xclo_" + fname);
      }
    }
  }
}

/** Look up a compiled function's declared fixed arity in the label map, or -1. */
export function xaBeA64FnArity(fname: unknown, fnLblMap: unknown): unknown {
  const h = ((fnLblMap === null) ? null : fnLblMap.get(fname));
  if ((h === null)) {
    return -1n;
  } else {
    return nth(2n, h);
  }
}

/** Tail-recursively copy elements of a vector into a list. */
export function xaBeA64VecToListLoop<A>(v: readonly A[], i: bigint, n: bigint, acc: readonly A[]): readonly A[] {
  if ((i >= n)) {
    return reverse(acc);
  } else {
    return xaBeA64VecToListLoop(v, al_wrap((i + 1n)), n, cons(al_vec_ref(v, i), acc));
  }
}

/** Convert a vector datum into a list (passing lists through unchanged) for data emission. */
export function xaBeA64VecToList(v: unknown): unknown {
  if (vecp(v)) {
    return xaBeA64VecToListLoop(v, 0n, al_len(v), null);
  } else {
    return v;
  }
}

/** Map AArch64 (and x86-alias) condition code strings or 4-bit integers to ARMv8 cond nibble 0..15. */
export function xaBeA64CcCode(cc: unknown): unknown {
  if ((al_equal(cc, "eq") || al_equal(cc, "e"))) {
    return 0n;
  } else if (al_equal(cc, "ne")) {
    return 1n;
  } else if ((al_equal(cc, "cs") || al_equal(cc, "hs") || al_equal(cc, "ae"))) {
    return 2n;
  } else if ((al_equal(cc, "cc") || al_equal(cc, "lo") || al_equal(cc, "b"))) {
    return 3n;
  } else if ((al_equal(cc, "mi") || al_equal(cc, "s"))) {
    return 4n;
  } else if ((al_equal(cc, "pl") || al_equal(cc, "ns"))) {
    return 5n;
  } else if ((al_equal(cc, "vs") || al_equal(cc, "o"))) {
    return 6n;
  } else if ((al_equal(cc, "vc") || al_equal(cc, "no"))) {
    return 7n;
  } else if ((al_equal(cc, "hi") || al_equal(cc, "a"))) {
    return 8n;
  } else if ((al_equal(cc, "ls") || al_equal(cc, "be"))) {
    return 9n;
  } else if (al_equal(cc, "ge")) {
    return 10n;
  } else if ((al_equal(cc, "lt") || al_equal(cc, "l"))) {
    return 11n;
  } else if ((al_equal(cc, "gt") || al_equal(cc, "g"))) {
    return 12n;
  } else if (al_equal(cc, "le")) {
    return 13n;
  } else if (al_equal(cc, "al")) {
    return 14n;
  } else if (al_equal(cc, "nv")) {
    return 15n;
  } else if (numberp(cc)) {
    return (cc & 15n);
  } else {
    throw new Error(("Unknown AArch64 cond: " + String(cc)));
  }
}

/** Return the inverted ARMv8 condition mnemonic (used for fallthrough branches and far-branch widening). */
export function xaBeA64InvertCc(cc: unknown): unknown {
  switch (xaBeA64CcCode(cc)) {
    case 0n:
    {
      return "ne";
    }
    case 1n:
    {
      return "eq";
    }
    case 2n:
    {
      return "cc";
    }
    case 3n:
    {
      return "cs";
    }
    case 4n:
    {
      return "pl";
    }
    case 5n:
    {
      return "mi";
    }
    case 6n:
    {
      return "vc";
    }
    case 7n:
    {
      return "vs";
    }
    case 8n:
    {
      return "ls";
    }
    case 9n:
    {
      return "hi";
    }
    case 10n:
    {
      return "lt";
    }
    case 11n:
    {
      return "ge";
    }
    case 12n:
    {
      return "le";
    }
    case 13n:
    {
      return "gt";
    }
    case 14n:
    {
      return "nv";
    }
    case 15n:
    {
      return "al";
    }
    default:
    {
      return "ne";
    }
  }
}

/** Validate that a hardware register index is an integer in 0..31 before bit-packing. */
export function xaBeA64ChkReg31(r: unknown, what: unknown): unknown {
  if ((numberp(r) && (!f64p(r)) && al_truthy(xaBeA64FixnumFits(r)) && (r >= 0n) && (r <= 31n))) {
    return r;
  } else {
    throw new Error(("Invalid AArch64 register for " + (what + (": " + String(r)))));
  }
}

/** Bounds-check an unsigned immediate field against [0, max] during instruction encoding. */
export function xaBeA64ChkU(v: unknown, max_2: unknown, what: unknown): unknown {
  if ((numberp(v) && (v >= 0n) && (v <= max_2))) {
    return v;
  } else {
    throw new Error(("Invalid AArch64 " + (what + (": " + String(v)))));
  }
}

/** Bounds-check a signed immediate field against [lo, hi] during instruction encoding. */
export function xaBeA64ChkS(v: unknown, lo: unknown, hi: unknown, what: unknown): unknown {
  if ((numberp(v) && (v >= lo) && (v <= hi))) {
    return v;
  } else {
    throw new Error(("Invalid AArch64 " + (what + (": " + String(v)))));
  }
}

/** Mask an encoded AArch64 instruction word to 32 unsigned bits. */
export function xaBeA64U32(w: unknown): unknown {
  return (w & 4294967295n);
}

/** Encode a 64-bit move-wide instruction (MOVZ/MOVK/MOVN) with imm16 and 16-bit lane shift hw (0..3). */
export function xaBeA64MovwWord(base: unknown, rd: unknown, imm16: unknown, hw: unknown): unknown {
  return xaBeA64U32((base | (al_wrap((xaBeA64ChkU(hw, 3n, "movw hw") << 21n)) | (al_wrap((xaBeA64ChkU(imm16, 65535n, "movw imm16") << 5n)) | xaBeA64ChkReg31(rd, "movw rd")))));
}

/** Encode a standard 3-register ARMv8 data-processing/FP instruction word (rd, rn, rm). */
export function xaBeA64Dproc2Word(base: unknown, rd: unknown, rn: unknown, rm: unknown): unknown {
  return xaBeA64U32((base | (al_wrap((xaBeA64ChkReg31(rm, "rm") << 16n)) | (al_wrap((xaBeA64ChkReg31(rn, "rn") << 5n)) | xaBeA64ChkReg31(rd, "rd")))));
}

/** Encode a 4-register ARMv8 multiply-accumulate instruction word (MADD/MSUB/FMADD: rd, rn, rm, ra). */
export function xaBeA64Dproc3Word(base: unknown, rd: unknown, rn: unknown, rm: unknown, ra: unknown): unknown {
  return xaBeA64U32((base | (al_wrap((xaBeA64ChkReg31(rm, "rm") << 16n)) | (al_wrap((xaBeA64ChkReg31(ra, "ra") << 10n)) | (al_wrap((xaBeA64ChkReg31(rn, "rn") << 5n)) | xaBeA64ChkReg31(rd, "rd"))))));
}

/** Encode an ARMv8 12-bit unsigned immediate ALU/load-store word (rd, rn, imm12). */
export function xaBeA64Imm12Word(base: unknown, rd: unknown, rn: unknown, imm12: unknown): unknown {
  return xaBeA64U32((base | (al_wrap((xaBeA64ChkU(imm12, 4095n, "imm12") << 10n)) | (al_wrap((xaBeA64ChkReg31(rn, "rn") << 5n)) | xaBeA64ChkReg31(rd, "rd")))));
}

/** Encode an ARMv8 logical-immediate or bitfield instruction word (N, immr, imms, rn, rd). */
export function xaBeA64BitmWord(base: unknown, rd: unknown, rn: unknown, n: unknown, immr: unknown, imms: unknown): unknown {
  return xaBeA64U32((base | (al_wrap(((n & 1n) << 22n)) | (al_wrap((xaBeA64ChkU(immr, 63n, "immr") << 16n)) | (al_wrap((xaBeA64ChkU(imms, 63n, "imms") << 10n)) | (al_wrap((xaBeA64ChkReg31(rn, "rn") << 5n)) | xaBeA64ChkReg31(rd, "rd")))))));
}

/** Encode an ARMv8 unscaled load/store (LDUR* /STUR*) with 9-bit signed byte offset [-256, 255]. */
export function xaBeA64LdstUnscaledWord(base: unknown, rt: unknown, rn: unknown, simm9: unknown): unknown {
  const s = xaBeA64ChkS(simm9, -256n, 255n, "simm9");
  return xaBeA64U32((base | (al_wrap(((s & 511n) << 12n)) | (al_wrap((xaBeA64ChkReg31(rn, "rn") << 5n)) | xaBeA64ChkReg31(rt, "rt")))));
}

/** Encode an ARMv8 register-offset load/store `[Xn, Xm, LSL #scale]` with S-bit scaling toggle (0 or 1, else raises). */
export function xaBeA64LdstRegWord(base: unknown, rt: unknown, rn: unknown, rm: unknown, sbit: unknown): unknown {
  return xaBeA64U32((base | (al_wrap((xaBeA64ChkReg31(rm, "rm") << 16n)) | (al_wrap((xaBeA64ChkU(sbit, 1n, "ldst-reg S bit") << 12n)) | (al_wrap((xaBeA64ChkReg31(rn, "rn") << 5n)) | xaBeA64ChkReg31(rt, "rt"))))));
}

/** Encode an ARMv8 unsigned scaled-offset load/store (LDR* /STR*), verifying alignment and imm12 range. */
export function xaBeA64LdstScaledWord(base: unknown, rt: unknown, rn: unknown, off: unknown, scale: unknown): unknown {
  const u = xaBeA64ChkU(off, (4095n * scale), "scaled offset");
  const rem = al_mod(u, scale);
  if ((!(rem === 0n))) {
    throw new Error(("Unaligned scaled offset: " + String(off)));
  } else {
    return xaBeA64Imm12Word(base, rt, rn, al_div(u, scale));
  }
}

/** Encode an ARMv8 64-bit register-pair load/store (STP/LDP pre, post, or signed offset) with simm7. */
export function xaBeA64PairWord(base: unknown, rt1: unknown, rt2: unknown, rn: unknown, simm7: unknown): unknown {
  const s = xaBeA64ChkS(simm7, -64n, 63n, "pair simm7");
  return xaBeA64U32((base | (al_wrap(((s & 127n) << 15n)) | (al_wrap((xaBeA64ChkReg31(rt2, "rt2") << 10n)) | (al_wrap((xaBeA64ChkReg31(rn, "rn") << 5n)) | xaBeA64ChkReg31(rt1, "rt1"))))));
}

/**
 * NEON (AdvSIMD) integer arrangement bits Q<<30 | size<<22 for `b8 b16 h4 h8 s2 s4 d2`; `d2-ok` is nil for the
 * ops that reserve 64-bit lanes (MUL, MLA). Raises on any other arrangement.
 */
export function xaBeA64VArrBits(arr: unknown, d2Ok: unknown): unknown {
  switch (arr) {
    case sym("b8"):
    {
      return 0n;
    }
    case sym("b16"):
    {
      return 1073741824n;
    }
    case sym("h4"):
    {
      return 4194304n;
    }
    case sym("h8"):
    {
      return 1077936128n;
    }
    case sym("s2"):
    {
      return 8388608n;
    }
    case sym("s4"):
    {
      return 1082130432n;
    }
    case sym("d2"):
    {
      if (al_truthy(d2Ok)) {
        return 1086324736n;
      } else {
        throw new Error("Invalid AArch64 NEON arrangement d2 for this op");
      }
    }
    default:
    {
      throw new Error(("Invalid AArch64 NEON arrangement: " + String(arr)));
    }
  }
}

/** NEON floating-point arrangement bits Q<<30 | sz<<22 for `s2 s4 d2` (bit 23 belongs to the FP opcode). */
export function xaBeA64VFpArrBits(arr: unknown): unknown {
  switch (arr) {
    case sym("s2"):
    {
      return 0n;
    }
    case sym("s4"):
    {
      return 1073741824n;
    }
    case sym("d2"):
    {
      return 1077936128n;
    }
    default:
    {
      throw new Error(("Invalid AArch64 NEON FP arrangement: " + String(arr)));
    }
  }
}

/** Element width in bits of a NEON arrangement symbol. */
export function xaBeA64VArrEbits(arr: unknown): unknown {
  switch (arr) {
    case sym("b8"):
    case sym("b16"):
    {
      return 8n;
    }
    case sym("h4"):
    case sym("h8"):
    {
      return 16n;
    }
    case sym("s2"):
    case sym("s4"):
    {
      return 32n;
    }
    case sym("d2"):
    {
      return 64n;
    }
    default:
    {
      throw new Error(("Invalid AArch64 NEON arrangement: " + String(arr)));
    }
  }
}

/** NEON across-lanes (ADDV/SMINV/SMAXV) arrangement bits: as xa-be-a64-v-arr-bits minus the reserved s2 and d2. */
export function xaBeA64VAcrossBits(arr: unknown): unknown {
  if (al_eq(arr, sym("s2"))) {
    throw new Error("Invalid AArch64 NEON across-lanes arrangement s2");
  } else {
    return xaBeA64VArrBits(arr, null);
  }
}

/**
 * Encode a NEON shift-by-immediate (USHR/USRA): immh:immb = 2*esize - shift for a shift of 1..esize bits; only
 * the Q bit of the arrangement is used (immh carries the element size).
 */
export function xaBeA64VShrWord(base: unknown, arr: unknown, rd: unknown, rn: unknown, sh: unknown): unknown {
  const eb = xaBeA64VArrEbits(arr);
  const s = xaBeA64ChkS(sh, 1n, eb, "NEON shift");
  const qbit = (xaBeA64VArrBits(arr, true) & 1073741824n);
  return xaBeA64Dproc2Word(((base | qbit) | al_wrap((al_wrap((al_wrap((2n * eb)) - s)) << 16n))), rd, rn, 0n);
}

/**
 * imm5 field of a NEON element copy (DUP/UMOV/SMOV): index << (log2(bytes) + 1) | 1 << log2(bytes), the index
 * ranging over one 128-bit register.
 */
export function xaBeA64VImm5(ebits: unknown, idx: unknown): unknown {
  const lg = (() => {
    switch (ebits) {
      case 8n:
      {
        return 0n;
      }
      case 16n:
      {
        return 1n;
      }
      case 32n:
      {
        return 2n;
      }
      case 64n:
      {
        return 3n;
      }
      default:
      {
        throw new Error("Invalid AArch64 NEON element width");
      }
    }
  })();
  return (al_wrap((xaBeA64ChkU(idx, al_wrap(((16n >> (lg & 63n)) - 1n)), "NEON lane index") << (al_wrap((lg + 1n)) & 63n))) | al_wrap((1n << (lg & 63n))));
}

/** Encode a NEON element copy word: base | imm5<<16 | Rn<<5 | Rd (imm5 occupies the 3-register Rm field). */
export function xaBeA64VCopyWord(base: unknown, ebits: unknown, rd: unknown, rn: unknown, idx: unknown): unknown {
  return xaBeA64Dproc2Word(base, rd, rn, xaBeA64VImm5(ebits, idx));
}

/** Look up a label's resolved virtual address in the assembler symbol table, enforcing code-label checks. */
export function xaBeA64LookupLbl(name: unknown, lbls: unknown, codeP: unknown): unknown {
  const info = ((lbls === null) ? null : lbls.get(name));
  if ((info === null)) {
    throw new Error(("Unknown AArch64 label: " + String(name)));
  } else if (pairp(info)) {
    if ((al_truthy(codeP) && (tail(info) === null))) {
      throw new Error(("AArch64 code label required: " + String(name)));
    } else {
      return head(info);
    }
  } else {
    return info;
  }
}

/** Encode a 2-instruction `ADRP rd, page; ADD rd, rd, #pageoff` PC-relative address sequence (±4 GiB). */
export function xaBeA64AdrpWordsAddr(rd: unknown, tgtVaddr: unknown, pcVaddr: unknown): unknown {
  const pcPage = (pcVaddr >> 12n);
  const tgtPage = (tgtVaddr >> 12n);
  const imm21 = (tgtPage - pcPage);
  const _chk = xaBeA64ChkS(imm21, -1048576n, 1048575n, "adrp imm21");
  const immlo = (imm21 & 3n);
  const immhi = ((imm21 >> 2n) & 524287n);
  const w0 = xaBeA64U32((2415919104n | (al_wrap((immlo << 29n)) | (al_wrap((immhi << 5n)) | xaBeA64ChkReg31(rd, "adrp rd")))));
  const __th_1 = (tgtVaddr & 4095n);
  const __th_2 = xaBeA64Imm12Word(2432696320n, rd, rd, __th_1);
  return cons(w0, __th_2);
}

/** Resolve a label address and encode its 2-word ADRP+ADD sequence relative to pc-vaddr. */
export function xaBeA64AdrpWords(rd: unknown, lbl: unknown, pcVaddr: unknown, lbls: unknown): unknown {
  return xaBeA64AdrpWordsAddr(rd, xaBeA64LookupLbl(lbl, lbls, null), pcVaddr);
}

/** Encode an unconditional PC-relative branch (`B`/`BL`) from a 4-byte-aligned ±128 MiB byte delta. */
export function xaBeA64BranchDeltaWord(base: unknown, delta: unknown, lbl: unknown): unknown {
  if (((delta >= -134217728n) && (delta < 134217728n) && ((delta & 3n) === 0n))) {
    return xaBeA64U32((base | ((delta >> 2n) & 67108863n)));
  } else {
    throw new Error(("AArch64 branch target out of ±128MiB range: " + String(lbl)));
  }
}

/** Resolve a code label and encode a PC-relative `B` or `BL` instruction word. */
export function xaBeA64BranchWord(base: unknown, lbl: unknown, pcVaddr: unknown, lbls: unknown): unknown {
  const tgt = xaBeA64LookupLbl(lbl, lbls, true);
  return xaBeA64BranchDeltaWord(base, (tgt - pcVaddr), lbl);
}

/** Encode `B.<cond> label` within ARMv8's ±1 MiB signed imm19 branch range. */
export function xaBeA64BcondWord(cc: unknown, lbl: unknown, pcVaddr: unknown, lbls: unknown): unknown {
  const tgt = xaBeA64LookupLbl(lbl, lbls, true);
  const delta = (tgt - pcVaddr);
  const code = xaBeA64CcCode(cc);
  if (((delta >= -1048576n) && (delta < 1048576n) && ((delta & 3n) === 0n))) {
    return xaBeA64U32((1409286144n | (al_wrap((((delta >> 2n) & 524287n) << 5n)) | code)));
  } else {
    throw new Error(("AArch64 b.cond target out of ±1MiB range: " + String(lbl)));
  }
}

/**
 * Encode a widened 8-byte conditional branch (`B.!cond +8; B label`, or `B label; NOP` for AL/NV)
 * to reach targets beyond ±1 MiB up to ±128 MiB.
 */
export function xaBeA64BcondFarWords(cc: unknown, lbl: unknown, pcVaddr: unknown, lbls: unknown): unknown {
  const c = xaBeA64CcCode(cc);
  if ((c >= 14n)) {
    return cons(xaBeA64BranchWord(335544320n, lbl, pcVaddr, lbls), 3573751839n);
  } else {
    const inv = xaBeA64CcCode(xaBeA64InvertCc(cc));
    const w0 = xaBeA64U32((1409286144n | (al_wrap((2n << 5n)) | inv)));
    const w1 = xaBeA64BranchWord(335544320n, lbl, (pcVaddr + 4n), lbls);
    return cons(w0, w1);
  }
}

/** Encode `CBZ`/`CBNZ Xt, label` within ARMv8's ±1 MiB signed imm19 range. */
export function xaBeA64CbzWord(isNz: unknown, rt: unknown, lbl: unknown, pcVaddr: unknown, lbls: unknown): unknown {
  const tgt = xaBeA64LookupLbl(lbl, lbls, true);
  const delta = (tgt - pcVaddr);
  const base = (al_truthy(isNz) ? 3036676096n : 3019898880n);
  const r = xaBeA64ChkReg31(rt, "cbz rt");
  if (((delta >= -1048576n) && (delta < 1048576n) && ((delta & 3n) === 0n))) {
    return xaBeA64U32((base | (al_wrap((((delta >> 2n) & 524287n) << 5n)) | r)));
  } else {
    throw new Error(("AArch64 cbz/cbnz target out of ±1MiB range: " + String(lbl)));
  }
}

/** Encode a widened 8-byte `CB(N)Z Xt, +8; B label` branch for targets beyond ±1 MiB. */
export function xaBeA64CbzFarWords(isNz: unknown, rt: unknown, lbl: unknown, pcVaddr: unknown, lbls: unknown): unknown {
  const invBase = (al_truthy(isNz) ? 3019898880n : 3036676096n);
  const r = xaBeA64ChkReg31(rt, "cbz rt");
  const w0 = xaBeA64U32((invBase | (al_wrap((2n << 5n)) | r)));
  const w1 = xaBeA64BranchWord(335544320n, lbl, (pcVaddr + 4n), lbls);
  return cons(w0, w1);
}

/** Encode `TBZ`/`TBNZ Xt, #bit, label` within ARMv8's ±32 KiB signed imm14 range. */
export function xaBeA64TbzWord(isNz: unknown, rt: unknown, bit: unknown, lbl: unknown, pcVaddr: unknown, lbls: unknown): unknown {
  const tgt = xaBeA64LookupLbl(lbl, lbls, true);
  const delta = (tgt - pcVaddr);
  const base = (al_truthy(isNz) ? 922746880n : 905969664n);
  const b = xaBeA64ChkU(bit, 63n, "tbz bit");
  const b5 = (b >> 5n);
  const b40 = (b & 31n);
  const r = xaBeA64ChkReg31(rt, "tbz rt");
  if (((delta >= -32768n) && (delta < 32768n) && ((delta & 3n) === 0n))) {
    return xaBeA64U32((base | (al_wrap((b5 << 31n)) | (al_wrap((b40 << 19n)) | (al_wrap((((delta >> 2n) & 16383n) << 5n)) | r)))));
  } else {
    throw new Error(("AArch64 tbz/tbnz target out of ±32KiB range: " + String(lbl)));
  }
}

/** Encode a widened 8-byte `TB(N)Z Xt, #bit, +8; B label` branch for targets beyond ±32 KiB. */
export function xaBeA64TbzFarWords(isNz: unknown, rt: unknown, bit: unknown, lbl: unknown, pcVaddr: unknown, lbls: unknown): unknown {
  const invBase = (al_truthy(isNz) ? 905969664n : 922746880n);
  const b = xaBeA64ChkU(bit, 63n, "tbz bit");
  const b5 = (b >> 5n);
  const b40 = (b & 31n);
  const r = xaBeA64ChkReg31(rt, "tbz rt");
  const w0 = xaBeA64U32((invBase | (al_wrap((b5 << 31n)) | (al_wrap((b40 << 19n)) | (al_wrap((2n << 5n)) | r)))));
  const w1 = xaBeA64BranchWord(335544320n, lbl, (pcVaddr + 4n), lbls);
  return cons(w0, w1);
}

/** Assemble one symbolic AArch64 IR instruction into its 32-bit little-endian ARMv8-A machine word. */
export function xaBeA64InstWord(ins: unknown, pcVaddr: unknown, lbls: unknown): unknown {
  const op = head(ins);
  const args = tail(ins);
  const a1 = (pairp(args) ? head(args) : null);
  const r1 = (pairp(args) ? tail(args) : null);
  const a2 = (pairp(r1) ? head(r1) : null);
  const r2 = (pairp(r1) ? tail(r1) : null);
  const a3 = (pairp(r2) ? head(r2) : null);
  const r3 = (pairp(r2) ? tail(r2) : null);
  const a4 = (pairp(r3) ? head(r3) : null);
  switch (op) {
    case sym("movz"):
    {
      return xaBeA64MovwWord(3531603968n, a1, a2, a3);
    }
    case sym("movk"):
    {
      return xaBeA64MovwWord(4068474880n, a1, a2, a3);
    }
    case sym("movn"):
    {
      return xaBeA64MovwWord(2457862144n, a1, a2, a3);
    }
    case sym("mov-rr"):
    {
      if (((a1 === 31n) || (a2 === 31n))) {
        return xaBeA64Imm12Word(2432696320n, a1, a2, 0n);
      } else {
        return xaBeA64Dproc2Word(2852126720n, a1, 31n, a2);
      }
    }
    case sym("add-r"):
    {
      return xaBeA64Dproc2Word(2332033024n, a1, a2, a3);
    }
    case sym("adds-r"):
    {
      return xaBeA64Dproc2Word(2868903936n, a1, a2, a3);
    }
    case sym("sub-r"):
    {
      return xaBeA64Dproc2Word(3405774848n, a1, a2, a3);
    }
    case sym("subs-r"):
    {
      return xaBeA64Dproc2Word(3942645760n, a1, a2, a3);
    }
    case sym("add-r-lsl"):
    {
      return xaBeA64U32((xaBeA64Dproc2Word(2332033024n, a1, a2, a3) | al_wrap((xaBeA64ChkU(a4, 63n, "lsl") << 10n))));
    }
    case sym("sub-r-lsl"):
    {
      return xaBeA64U32((xaBeA64Dproc2Word(3405774848n, a1, a2, a3) | al_wrap((xaBeA64ChkU(a4, 63n, "lsl") << 10n))));
    }
    case sym("add-ext"):
    {
      return xaBeA64Dproc2Word(2334154752n, a1, a2, a3);
    }
    case sym("sub-ext"):
    {
      return xaBeA64Dproc2Word(3407896576n, a1, a2, a3);
    }
    case sym("cmp-sp"):
    {
      return xaBeA64Dproc2Word(3944767488n, 31n, a1, a2);
    }
    case sym("add-i"):
    {
      return xaBeA64Imm12Word(2432696320n, a1, a2, a3);
    }
    case sym("add-i12"):
    {
      return xaBeA64Imm12Word(2436890624n, a1, a2, a3);
    }
    case sym("sub-i"):
    {
      return xaBeA64Imm12Word(3506438144n, a1, a2, a3);
    }
    case sym("sub-i12"):
    {
      return xaBeA64Imm12Word(3510632448n, a1, a2, a3);
    }
    case sym("adds-i"):
    {
      return xaBeA64Imm12Word(2969567232n, a1, a2, a3);
    }
    case sym("subs-i"):
    {
      return xaBeA64Imm12Word(4043309056n, a1, a2, a3);
    }
    case sym("cmp-r"):
    {
      return xaBeA64Dproc2Word(3942645760n, 31n, a1, a2);
    }
    case sym("cmp-i"):
    {
      return xaBeA64Imm12Word(4043309056n, 31n, a1, a2);
    }
    case sym("cmn-i"):
    {
      return xaBeA64Imm12Word(2969567232n, 31n, a1, a2);
    }
    case sym("cmp-r-asr63"):
    {
      return xaBeA64Dproc2Word(3951098880n, 31n, a1, a2);
    }
    case sym("and-r"):
    {
      return xaBeA64Dproc2Word(2315255808n, a1, a2, a3);
    }
    case sym("orr-r"):
    {
      return xaBeA64Dproc2Word(2852126720n, a1, a2, a3);
    }
    case sym("eor-r"):
    {
      return xaBeA64Dproc2Word(3388997632n, a1, a2, a3);
    }
    case sym("orn-r"):
    {
      return xaBeA64Dproc2Word(2854223872n, a1, a2, a3);
    }
    case sym("mvn-r"):
    {
      return xaBeA64Dproc2Word(2854223872n, a1, 31n, a2);
    }
    case sym("tst-r"):
    {
      return xaBeA64Dproc2Word(3925868544n, 31n, a1, a2);
    }
    case sym("neg-r"):
    {
      return xaBeA64Dproc2Word(3405774848n, a1, 31n, a2);
    }
    case sym("and-bm"):
    {
      return xaBeA64BitmWord(2449473536n, a1, a2, 1n, a3, a4);
    }
    case sym("orr-bm"):
    {
      return xaBeA64BitmWord(2986344448n, a1, a2, 1n, a3, a4);
    }
    case sym("eor-bm"):
    {
      return xaBeA64BitmWord(3523215360n, a1, a2, 1n, a3, a4);
    }
    case sym("tst-bm"):
    {
      return xaBeA64BitmWord(4060086272n, 31n, a1, 1n, a2, a3);
    }
    case sym("and-bm0"):
    {
      return xaBeA64BitmWord(2449473536n, a1, a2, 0n, a3, a4);
    }
    case sym("orr-bm0"):
    {
      return xaBeA64BitmWord(2986344448n, a1, a2, 0n, a3, a4);
    }
    case sym("eor-bm0"):
    {
      return xaBeA64BitmWord(3523215360n, a1, a2, 0n, a3, a4);
    }
    case sym("tst-bm0"):
    {
      return xaBeA64BitmWord(4060086272n, 31n, a1, 0n, a2, a3);
    }
    case sym("mul"):
    {
      return xaBeA64Dproc2Word(2600500224n, a1, a2, a3);
    }
    case sym("madd"):
    {
      return xaBeA64Dproc3Word(2600468480n, a1, a2, a3, a4);
    }
    case sym("msub"):
    {
      return xaBeA64Dproc3Word(2600501248n, a1, a2, a3, a4);
    }
    case sym("smulh"):
    {
      return xaBeA64Dproc2Word(2604694528n, a1, a2, a3);
    }
    case sym("umulh"):
    {
      return xaBeA64Dproc2Word(2613083136n, a1, a2, a3);
    }
    case sym("sdiv"):
    {
      return xaBeA64Dproc2Word(2596277248n, a1, a2, a3);
    }
    case sym("udiv"):
    {
      return xaBeA64Dproc2Word(2596276224n, a1, a2, a3);
    }
    case sym("lslv"):
    {
      return xaBeA64Dproc2Word(2596282368n, a1, a2, a3);
    }
    case sym("lsrv"):
    {
      return xaBeA64Dproc2Word(2596283392n, a1, a2, a3);
    }
    case sym("asrv"):
    {
      return xaBeA64Dproc2Word(2596284416n, a1, a2, a3);
    }
    case sym("rorv"):
    {
      return xaBeA64Dproc2Word(2596285440n, a1, a2, a3);
    }
    case sym("rorv32"):
    {
      return xaBeA64Dproc2Word(448801792n, a1, a2, a3);
    }
    case sym("ror-i32"):
    {
      const sh = xaBeA64ChkU(a3, 31n, "ror-i32");
      return xaBeA64U32((327155712n | (al_wrap((xaBeA64ChkReg31(a2, "rn") << 16n)) | (al_wrap((sh << 10n)) | (al_wrap((a2 << 5n)) | xaBeA64ChkReg31(a1, "rd"))))));
    }
    case sym("ubfm"):
    {
      return xaBeA64BitmWord(3544186880n, a1, a2, 1n, a3, a4);
    }
    case sym("sbfm"):
    {
      return xaBeA64BitmWord(2470445056n, a1, a2, 1n, a3, a4);
    }
    case sym("clz"):
    {
      return xaBeA64Dproc2Word(3670020096n, a1, a2, 0n);
    }
    case sym("rbit"):
    {
      return xaBeA64Dproc2Word(3670016000n, a1, a2, 0n);
    }
    case sym("rev"):
    {
      return xaBeA64Dproc2Word(3670019072n, a1, a2, 0n);
    }
    case sym("rev32"):
    {
      return xaBeA64Dproc2Word(1522534400n, a1, a2, 0n);
    }
    case sym("csel"):
    {
      return xaBeA64U32((xaBeA64Dproc2Word(2592079872n, a1, a2, a3) | al_wrap((xaBeA64CcCode(a4) << 12n))));
    }
    case sym("cset"):
    {
      const inv = (xaBeA64CcCode(a2) ^ 1n);
      return xaBeA64U32((xaBeA64Dproc2Word(2592080896n, a1, 31n, 31n) | al_wrap((inv << 12n))));
    }
    case sym("ldur-x"):
    {
      return xaBeA64LdstUnscaledWord(4164943872n, a1, a2, a3);
    }
    case sym("stur-x"):
    {
      return xaBeA64LdstUnscaledWord(4160749568n, a1, a2, a3);
    }
    case sym("ldur-w"):
    {
      return xaBeA64LdstUnscaledWord(3091202048n, a1, a2, a3);
    }
    case sym("stur-w"):
    {
      return xaBeA64LdstUnscaledWord(3087007744n, a1, a2, a3);
    }
    case sym("ldursw-x"):
    {
      return xaBeA64LdstUnscaledWord(3095396352n, a1, a2, a3);
    }
    case sym("ldur-h"):
    {
      return xaBeA64LdstUnscaledWord(2017460224n, a1, a2, a3);
    }
    case sym("stur-h"):
    {
      return xaBeA64LdstUnscaledWord(2013265920n, a1, a2, a3);
    }
    case sym("ldursh-x"):
    {
      return xaBeA64LdstUnscaledWord(2021654528n, a1, a2, a3);
    }
    case sym("ldur-b"):
    {
      return xaBeA64LdstUnscaledWord(943718400n, a1, a2, a3);
    }
    case sym("stur-b"):
    {
      return xaBeA64LdstUnscaledWord(939524096n, a1, a2, a3);
    }
    case sym("ldursb-x"):
    {
      return xaBeA64LdstUnscaledWord(947912704n, a1, a2, a3);
    }
    case sym("ldur-d"):
    {
      return xaBeA64LdstUnscaledWord(4232052736n, a1, a2, a3);
    }
    case sym("stur-d"):
    {
      return xaBeA64LdstUnscaledWord(4227858432n, a1, a2, a3);
    }
    case sym("ldur-s"):
    {
      return xaBeA64LdstUnscaledWord(3158310912n, a1, a2, a3);
    }
    case sym("stur-s"):
    {
      return xaBeA64LdstUnscaledWord(3154116608n, a1, a2, a3);
    }
    case sym("ldur-q"):
    {
      return xaBeA64LdstUnscaledWord(1019215872n, a1, a2, a3);
    }
    case sym("stur-q"):
    {
      return xaBeA64LdstUnscaledWord(1015021568n, a1, a2, a3);
    }
    case sym("ldr-x"):
    {
      return xaBeA64LdstScaledWord(4181721088n, a1, a2, a3, 8n);
    }
    case sym("str-x"):
    {
      return xaBeA64LdstScaledWord(4177526784n, a1, a2, a3, 8n);
    }
    case sym("ldr-w"):
    {
      return xaBeA64LdstScaledWord(3107979264n, a1, a2, a3, 4n);
    }
    case sym("str-w"):
    {
      return xaBeA64LdstScaledWord(3103784960n, a1, a2, a3, 4n);
    }
    case sym("ldrsw-x"):
    {
      return xaBeA64LdstScaledWord(3112173568n, a1, a2, a3, 4n);
    }
    case sym("ldr-h"):
    {
      return xaBeA64LdstScaledWord(2034237440n, a1, a2, a3, 2n);
    }
    case sym("str-h"):
    {
      return xaBeA64LdstScaledWord(2030043136n, a1, a2, a3, 2n);
    }
    case sym("ldrsh-x"):
    {
      return xaBeA64LdstScaledWord(2038431744n, a1, a2, a3, 2n);
    }
    case sym("ldr-b"):
    {
      return xaBeA64LdstScaledWord(960495616n, a1, a2, a3, 1n);
    }
    case sym("str-b"):
    {
      return xaBeA64LdstScaledWord(956301312n, a1, a2, a3, 1n);
    }
    case sym("ldrsb-x"):
    {
      return xaBeA64LdstScaledWord(964689920n, a1, a2, a3, 1n);
    }
    case sym("ldr-d"):
    {
      return xaBeA64LdstScaledWord(4248829952n, a1, a2, a3, 8n);
    }
    case sym("str-d"):
    {
      return xaBeA64LdstScaledWord(4244635648n, a1, a2, a3, 8n);
    }
    case sym("ldr-s"):
    {
      return xaBeA64LdstScaledWord(3175088128n, a1, a2, a3, 4n);
    }
    case sym("str-s"):
    {
      return xaBeA64LdstScaledWord(3170893824n, a1, a2, a3, 4n);
    }
    case sym("ldr-q"):
    {
      return xaBeA64LdstScaledWord(1035993088n, a1, a2, a3, 16n);
    }
    case sym("str-q"):
    {
      return xaBeA64LdstScaledWord(1031798784n, a1, a2, a3, 16n);
    }
    case sym("ldr-rx"):
    {
      return xaBeA64LdstRegWord(4167067648n, a1, a2, a3, a4);
    }
    case sym("str-rx"):
    {
      return xaBeA64LdstRegWord(4162873344n, a1, a2, a3, a4);
    }
    case sym("ldr-rw"):
    {
      return xaBeA64LdstRegWord(3093325824n, a1, a2, a3, a4);
    }
    case sym("str-rw"):
    {
      return xaBeA64LdstRegWord(3089131520n, a1, a2, a3, a4);
    }
    case sym("ldrsw-rx"):
    {
      return xaBeA64LdstRegWord(3097520128n, a1, a2, a3, a4);
    }
    case sym("ldr-rh"):
    {
      return xaBeA64LdstRegWord(2019584000n, a1, a2, a3, a4);
    }
    case sym("str-rh"):
    {
      return xaBeA64LdstRegWord(2015389696n, a1, a2, a3, a4);
    }
    case sym("ldrsh-rx"):
    {
      return xaBeA64LdstRegWord(2023778304n, a1, a2, a3, a4);
    }
    case sym("ldr-rb"):
    {
      return xaBeA64LdstRegWord(945842176n, a1, a2, a3, a4);
    }
    case sym("str-rb"):
    {
      return xaBeA64LdstRegWord(941647872n, a1, a2, a3, a4);
    }
    case sym("ldrsb-rx"):
    {
      return xaBeA64LdstRegWord(950036480n, a1, a2, a3, a4);
    }
    case sym("ldr-rd"):
    {
      return xaBeA64LdstRegWord(4234176512n, a1, a2, a3, a4);
    }
    case sym("str-rd"):
    {
      return xaBeA64LdstRegWord(4229982208n, a1, a2, a3, a4);
    }
    case sym("ldr-rs"):
    {
      return xaBeA64LdstRegWord(3160434688n, a1, a2, a3, a4);
    }
    case sym("str-rs"):
    {
      return xaBeA64LdstRegWord(3156240384n, a1, a2, a3, a4);
    }
    case sym("stp-pre"):
    {
      return xaBeA64PairWord(2843738112n, a1, a2, a3, a4);
    }
    case sym("ldp-post"):
    {
      return xaBeA64PairWord(2831155200n, a1, a2, a3, a4);
    }
    case sym("stp-off"):
    {
      return xaBeA64PairWord(2835349504n, a1, a2, a3, a4);
    }
    case sym("ldp-off"):
    {
      return xaBeA64PairWord(2839543808n, a1, a2, a3, a4);
    }
    case sym("ldar-x"):
    {
      return xaBeA64Dproc2Word(3370122240n, a1, a2, 0n);
    }
    case sym("stlr-x"):
    {
      return xaBeA64Dproc2Word(3365927936n, a1, a2, 0n);
    }
    case sym("ldaxr-x"):
    {
      return xaBeA64Dproc2Word(3361733632n, a1, a2, 0n);
    }
    case sym("stlxr-x"):
    {
      return xaBeA64Dproc2Word(3355507712n, a2, a3, a1);
    }
    case sym("ldar-w"):
    {
      return xaBeA64Dproc2Word(2296380416n, a1, a2, 0n);
    }
    case sym("stlr-w"):
    {
      return xaBeA64Dproc2Word(2292186112n, a1, a2, 0n);
    }
    case sym("ldaxr-w"):
    {
      return xaBeA64Dproc2Word(2287991808n, a1, a2, 0n);
    }
    case sym("stlxr-w"):
    {
      return xaBeA64Dproc2Word(2281765888n, a2, a3, a1);
    }
    case sym("ldar-h"):
    {
      return xaBeA64Dproc2Word(1222638592n, a1, a2, 0n);
    }
    case sym("stlr-h"):
    {
      return xaBeA64Dproc2Word(1218444288n, a1, a2, 0n);
    }
    case sym("ldaxr-h"):
    {
      return xaBeA64Dproc2Word(1214249984n, a1, a2, 0n);
    }
    case sym("stlxr-h"):
    {
      return xaBeA64Dproc2Word(1208024064n, a2, a3, a1);
    }
    case sym("ldar-b"):
    {
      return xaBeA64Dproc2Word(148896768n, a1, a2, 0n);
    }
    case sym("stlr-b"):
    {
      return xaBeA64Dproc2Word(144702464n, a1, a2, 0n);
    }
    case sym("ldaxr-b"):
    {
      return xaBeA64Dproc2Word(140508160n, a1, a2, 0n);
    }
    case sym("stlxr-b"):
    {
      return xaBeA64Dproc2Word(134282240n, a2, a3, a1);
    }
    case sym("dmb-ish"):
    {
      return 3573758911n;
    }
    case sym("dsb-ish"):
    {
      return 3573758879n;
    }
    case sym("isb"):
    {
      return 3573759967n;
    }
    case sym("yield"):
    {
      return 3573751871n;
    }
    case sym("clrex"):
    {
      return 3573759839n;
    }
    case sym("b"):
    {
      return xaBeA64BranchWord(335544320n, a1, pcVaddr, lbls);
    }
    case sym("bl"):
    {
      return xaBeA64BranchWord(2483027968n, a1, pcVaddr, lbls);
    }
    case sym("bcond"):
    {
      return xaBeA64BcondWord(a1, a2, pcVaddr, lbls);
    }
    case sym("cbz"):
    {
      return xaBeA64CbzWord(null, a1, a2, pcVaddr, lbls);
    }
    case sym("cbnz"):
    {
      return xaBeA64CbzWord(true, a1, a2, pcVaddr, lbls);
    }
    case sym("tbz"):
    {
      return xaBeA64TbzWord(null, a1, a2, a3, pcVaddr, lbls);
    }
    case sym("tbnz"):
    {
      return xaBeA64TbzWord(true, a1, a2, a3, pcVaddr, lbls);
    }
    case sym("br"):
    {
      return xaBeA64Dproc2Word(3592355840n, 0n, a1, 0n);
    }
    case sym("blr"):
    {
      return xaBeA64Dproc2Word(3594452992n, 0n, a1, 0n);
    }
    case sym("ret"):
    {
      return 3596551104n;
    }
    case sym("svc"):
    {
      return xaBeA64U32((3556769793n | al_wrap((xaBeA64ChkU(a1, 65535n, "svc") << 5n))));
    }
    case sym("brk"):
    {
      return xaBeA64U32((3558866944n | al_wrap((xaBeA64ChkU(a1, 65535n, "brk") << 5n))));
    }
    case sym("nop"):
    {
      return 3573751839n;
    }
    case sym("dc-cvau"):
    {
      return xaBeA64U32((3574299424n | xaBeA64ChkReg31(a1, "dc-cvau")));
    }
    case sym("ic-ivau"):
    {
      return xaBeA64U32((3574297888n | xaBeA64ChkReg31(a1, "ic-ivau")));
    }
    case sym("mrs-ctr-el0"):
    {
      return xaBeA64U32((3577413664n | xaBeA64ChkReg31(a1, "mrs-ctr-el0")));
    }
    case sym("msr-tpidr"):
    {
      return xaBeA64U32((3575369792n | xaBeA64ChkReg31(a1, "msr")));
    }
    case sym("mrs-tpidr"):
    {
      return xaBeA64U32((3577466944n | xaBeA64ChkReg31(a1, "mrs")));
    }
    case sym("mrs-cntvct"):
    {
      return xaBeA64U32((3577471040n | xaBeA64ChkReg31(a1, "cntvct")));
    }
    case sym("fadd-d"):
    {
      return xaBeA64Dproc2Word(509618176n, a1, a2, a3);
    }
    case sym("fsub-d"):
    {
      return xaBeA64Dproc2Word(509622272n, a1, a2, a3);
    }
    case sym("fmul-d"):
    {
      return xaBeA64Dproc2Word(509609984n, a1, a2, a3);
    }
    case sym("fdiv-d"):
    {
      return xaBeA64Dproc2Word(509614080n, a1, a2, a3);
    }
    case sym("fsqrt-d"):
    {
      return xaBeA64Dproc2Word(509722624n, a1, a2, 0n);
    }
    case sym("fmadd-d"):
    {
      return xaBeA64Dproc3Word(524288000n, a1, a2, a3, a4);
    }
    case sym("fcmp-d"):
    {
      return xaBeA64Dproc2Word(509616128n, 0n, a1, a2);
    }
    case sym("fmov-dd"):
    {
      return xaBeA64Dproc2Word(509624320n, a1, a2, 0n);
    }
    case sym("fmov-dx"):
    {
      return xaBeA64Dproc2Word(2657550336n, a1, a2, 0n);
    }
    case sym("fmov-xd"):
    {
      return xaBeA64Dproc2Word(2657484800n, a1, a2, 0n);
    }
    case sym("scvtf-dx"):
    {
      return xaBeA64Dproc2Word(2657222656n, a1, a2, 0n);
    }
    case sym("fcvtzs-xd"):
    {
      return xaBeA64Dproc2Word(2658664448n, a1, a2, 0n);
    }
    case sym("fadd-s"):
    {
      return xaBeA64Dproc2Word(505423872n, a1, a2, a3);
    }
    case sym("fsub-s"):
    {
      return xaBeA64Dproc2Word(505427968n, a1, a2, a3);
    }
    case sym("fmul-s"):
    {
      return xaBeA64Dproc2Word(505415680n, a1, a2, a3);
    }
    case sym("fdiv-s"):
    {
      return xaBeA64Dproc2Word(505419776n, a1, a2, a3);
    }
    case sym("fsqrt-s"):
    {
      return xaBeA64Dproc2Word(505528320n, a1, a2, 0n);
    }
    case sym("fmadd-s"):
    {
      return xaBeA64Dproc3Word(520093696n, a1, a2, a3, a4);
    }
    case sym("fcmp-s"):
    {
      return xaBeA64Dproc2Word(505421824n, 0n, a1, a2);
    }
    case sym("fmov-ss"):
    {
      return xaBeA64Dproc2Word(505430016n, a1, a2, 0n);
    }
    case sym("fmov-sx"):
    {
      return xaBeA64Dproc2Word(505872384n, a1, a2, 0n);
    }
    case sym("fmov-xs"):
    {
      return xaBeA64Dproc2Word(505806848n, a1, a2, 0n);
    }
    case sym("fcvt-ds"):
    {
      return xaBeA64Dproc2Word(505593856n, a1, a2, 0n);
    }
    case sym("fcvt-sd"):
    {
      return xaBeA64Dproc2Word(509755392n, a1, a2, 0n);
    }
    case sym("cnt-8b"):
    {
      return xaBeA64Dproc2Word(237000704n, a1, a2, 0n);
    }
    case sym("addv-8b"):
    {
      return xaBeA64Dproc2Word(238139392n, a1, a2, 0n);
    }
    case sym("v-add"):
    {
      return xaBeA64Dproc2Word((237011968n | xaBeA64VArrBits(a1, true)), a2, a3, a4);
    }
    case sym("v-mul"):
    {
      return xaBeA64Dproc2Word((237018112n | xaBeA64VArrBits(a1, null)), a2, a3, a4);
    }
    case sym("v-mla"):
    {
      return xaBeA64Dproc2Word((237016064n | xaBeA64VArrBits(a1, null)), a2, a3, a4);
    }
    case sym("v-cmeq"):
    {
      return xaBeA64Dproc2Word((773884928n | xaBeA64VArrBits(a1, true)), a2, a3, a4);
    }
    case sym("v-fadd"):
    {
      return xaBeA64Dproc2Word((237032448n | xaBeA64VFpArrBits(a1)), a2, a3, a4);
    }
    case sym("v-fmul"):
    {
      return xaBeA64Dproc2Word((773905408n | xaBeA64VFpArrBits(a1)), a2, a3, a4);
    }
    case sym("v-fmla"):
    {
      return xaBeA64Dproc2Word((237030400n | xaBeA64VFpArrBits(a1)), a2, a3, a4);
    }
    case sym("v-fcmeq"):
    {
      return xaBeA64Dproc2Word((237036544n | xaBeA64VFpArrBits(a1)), a2, a3, a4);
    }
    case sym("v-orr"):
    {
      return xaBeA64Dproc2Word((245373952n | (() => {
        switch (a1) {
          case sym("b8"):
          {
            return 0n;
          }
          case sym("b16"):
          {
            return 1073741824n;
          }
          default:
          {
            throw new Error("Invalid AArch64 NEON orr arrangement");
          }
        }
      })()), a2, a3, a4);
    }
    case sym("v-mov"):
    {
      return xaBeA64Dproc2Word(1319115776n, a1, a2, a2);
    }
    case sym("v-fcvtl"):
    {
      return xaBeA64Dproc2Word(241268736n, a1, a2, 0n);
    }
    case sym("v-fcvtl2"):
    {
      return xaBeA64Dproc2Word(1315010560n, a1, a2, 0n);
    }
    case sym("v-sxtl"):
    {
      return xaBeA64Dproc2Word(253797376n, a1, a2, 0n);
    }
    case sym("v-ushr"):
    {
      return xaBeA64VShrWord(788530176n, a1, a2, a3, a4);
    }
    case sym("v-usra"):
    {
      return xaBeA64VShrWord(788534272n, a1, a2, a3, a4);
    }
    case sym("v-addv"):
    {
      return xaBeA64Dproc2Word((238139392n | xaBeA64VAcrossBits(a1)), a2, a3, 0n);
    }
    case sym("v-sminv"):
    {
      return xaBeA64Dproc2Word((238135296n | xaBeA64VAcrossBits(a1)), a2, a3, 0n);
    }
    case sym("v-smaxv"):
    {
      return xaBeA64Dproc2Word((238069760n | xaBeA64VAcrossBits(a1)), a2, a3, 0n);
    }
    case sym("v-addp-d"):
    {
      return xaBeA64Dproc2Word(1592899584n, a1, a2, 0n);
    }
    case sym("v-faddp-d"):
    {
      return xaBeA64Dproc2Word(2121324544n, a1, a2, 0n);
    }
    case sym("v-dup-gpr"):
    {
      const ab = xaBeA64VArrBits(a1, true);
      return xaBeA64VCopyWord((234884096n | (ab & 1073741824n)), xaBeA64VArrEbits(a1), a2, a3, 0n);
    }
    case sym("v-dup-elt"):
    {
      const ab = xaBeA64VArrBits(a1, true);
      return xaBeA64VCopyWord((234882048n | (ab & 1073741824n)), xaBeA64VArrEbits(a1), a2, a3, a4);
    }
    case sym("v-dup-s"):
    {
      return xaBeA64VCopyWord(1577059328n, 32n, a1, a2, a3);
    }
    case sym("v-dup-d"):
    {
      return xaBeA64VCopyWord(1577059328n, 64n, a1, a2, a3);
    }
    case sym("v-umov-b"):
    {
      return xaBeA64VCopyWord(234896384n, 8n, a1, a2, a3);
    }
    case sym("v-umov-h"):
    {
      return xaBeA64VCopyWord(234896384n, 16n, a1, a2, a3);
    }
    case sym("v-umov-s"):
    {
      return xaBeA64VCopyWord(234896384n, 32n, a1, a2, a3);
    }
    case sym("v-umov-d"):
    {
      return xaBeA64VCopyWord(1308638208n, 64n, a1, a2, a3);
    }
    case sym("v-smov-b"):
    {
      return xaBeA64VCopyWord(1308634112n, 8n, a1, a2, a3);
    }
    case sym("v-smov-h"):
    {
      return xaBeA64VCopyWord(1308634112n, 16n, a1, a2, a3);
    }
    case sym("v-smov-s"):
    {
      return xaBeA64VCopyWord(1308634112n, 32n, a1, a2, a3);
    }
    case sym("v-movi0"):
    {
      return xaBeA64U32((1862329344n | xaBeA64ChkReg31(a1, "rd")));
    }
    case sym("ldr-rq"):
    {
      return xaBeA64LdstRegWord(1021339648n, a1, a2, a3, a4);
    }
    case sym("str-rq"):
    {
      return xaBeA64LdstRegWord(1017145344n, a1, a2, a3, a4);
    }
    default:
    {
      throw new Error(("Unknown AArch64 opcode: " + String(op)));
    }
  }
}

/** Split a 64-bit integer into its four 16-bit unsigned halfwords (hw0..hw3) for MOVZ/MOVN/MOVK synthesis. */
export function xaBeA64U64Chunks(n: unknown): unknown {
  const w0 = al_mod(n, 65536n);
  const q0 = al_div((n - w0), 65536n);
  const w1 = al_mod(q0, 65536n);
  const q1 = al_div((q0 - w1), 65536n);
  const w2 = al_mod(q1, 65536n);
  const q2 = al_div((q1 - w2), 65536n);
  const w3 = al_mod(q2, 65536n);
  return [w0, w1, w2, w3];
}

/** Count how many 16-bit chunks equal 0 or 0xffff to choose the shorter MOVZ vs MOVN immediate sequence. */
export function xaBeA64CountEq(xs: XaBeA64I64List, v: bigint, acc: bigint): bigint {
  if ((xs === null)) {
    return acc;
  } else {
    return xaBeA64CountEq(tail(xs), v, ((head(xs) === v) ? al_wrap((acc + 1n)) : acc));
  }
}

/** Emit minimal MOVZ/MOVN + MOVK instructions skipping all-zero (or all-one) 16-bit halfwords. */
export function xaBeA64EmitImm64MovkLoop(rd: unknown, chunks: unknown, hw: unknown, started: unknown, invP: unknown, acc: unknown): unknown {
  if ((chunks === null)) {
    return acc;
  } else {
    const w = head(chunks);
    const skip = (al_truthy(invP) ? al_bool((w === 65535n)) : al_bool((w === 0n)));
    if (al_truthy(skip)) {
      return xaBeA64EmitImm64MovkLoop(rd, tail(chunks), al_wrap((hw + 1n)), started, invP, acc);
    } else {
      const ins = (al_truthy(started) ? [sym("movk"), rd, w, hw] : (al_truthy(invP) ? [sym("movn"), rd, (w ^ 65535n), hw] : [sym("movz"), rd, w, hw]));
      return xaBeA64EmitImm64MovkLoop(rd, tail(chunks), al_wrap((hw + 1n)), true, invP, cons(ins, acc));
    }
  }
}

/**
 * Materialize any 64-bit constant into `rd` using 1-word logical-immediate ORR when encodable,
 * else the shortest MOVZ/MOVN + MOVK sequence.
 */
export function xaBeA64EmitImm64Onto(rd: unknown, val: unknown, acc: unknown): unknown {
  const cs = xaBeA64U64Chunks(val);
  const n0 = xaBeA64CountEq(cs, 0n, 0n);
  const nf = xaBeA64CountEq(cs, 65535n, 0n);
  if ((n0 === 4n)) {
    return cons([sym("movz"), rd, 0n, 0n], acc);
  } else if ((nf === 4n)) {
    return cons([sym("movn"), rd, 0n, 0n], acc);
  } else if (((rd < 31n) && (n0 < 3n) && (nf < 3n))) {
    const bm = xaBeA64EncodeBitmask(val);
    if ((!(bm === null))) {
      return cons(
        [((nth(0n, bm) === 1n) ? sym("orr-bm") : sym("orr-bm0")), rd, 31n, nth(1n, bm), nth(2n, bm)],
        acc
      );
    } else if ((nf > n0)) {
      return xaBeA64EmitImm64MovkLoop(rd, cs, 0n, null, true, acc);
    } else {
      return xaBeA64EmitImm64MovkLoop(rd, cs, 0n, null, null, acc);
    }
  } else if ((nf > n0)) {
    return xaBeA64EmitImm64MovkLoop(rd, cs, 0n, null, true, acc);
  } else {
    return xaBeA64EmitImm64MovkLoop(rd, cs, 0n, null, null, acc);
  }
}

/**
 * Bitmask encoder: returns (list n immr imms) for N=1 (64b) and N=0 (32/16/8/4/2b) or nil
 * Find the lowest set bit position `r` and shifted remainder of a candidate bitmask pattern.
 */
export function xaBeA64BitmaskMatchLoop(w: unknown, r: unknown): unknown {
  if ((r >= 64n)) {
    return null;
  } else {
    const lsb = al_mod(w, 2n);
    const next = al_div((w - lsb), 2n);
    if ((lsb === 1n)) {
      return cons(r, w);
    } else {
      return xaBeA64BitmaskMatchLoop(next, al_wrap((r + 1n)));
    }
  }
}

/** Verify that a shifted value consists solely of a contiguous run of 1-bits and return its length, or nil. */
export function xaBeA64CountOnesU64(w: unknown, acc: unknown): unknown {
  if (al_equal(w, 0n)) {
    return acc;
  } else {
    const b = al_mod(w, 2n);
    if ((b === 0n)) {
      return null;
    } else {
      return xaBeA64CountOnesU64(al_div((w - 1n), 2n), al_wrap((acc + 1n)));
    }
  }
}

/** Attempt ARMv8 N=0 repeating sub-element bitmask encoding (element width 2/4/8/16/32 bits). */
export function xaBeA64EncodeBitmaskSubOne(u: unknown, esize: unknown, mode: unknown, mult: unknown): unknown {
  const pat = al_mod(u, mode);
  if (((pat === 0n) || (pat === al_wrap((mode - 1n))) || (!(al_equal(u, (pat * mult)))))) {
    return null;
  } else {
    const emask = al_wrap((mode - 1n));
    if (((pat & 1n) === 0n)) {
      const m = xaBeA64BitmaskMatchLoop(pat, 0n);
      const r = head(m);
      const k = xaBeA64CountOnesU64(tail(m), 0n);
      if (((!(k === null)) && (k >= 1n) && (k < esize))) {
        return [
          0n,
          (al_wrap((esize - r)) & al_wrap((esize - 1n))),
          al_wrap((al_wrap((64n - al_wrap((2n * esize)))) + al_wrap((k - 1n))))
        ];
      } else {
        return null;
      }
    } else {
      const invP = al_wrap((emask - pat));
      const m = xaBeA64BitmaskMatchLoop(invP, 0n);
      const r0 = head(m);
      const k0 = xaBeA64CountOnesU64(tail(m), 0n);
      if (((!(k0 === null)) && (k0 >= 1n) && (k0 < esize))) {
        const k = al_wrap((esize - k0));
        const r = (al_wrap((r0 + k0)) & al_wrap((esize - 1n)));
        return [
          0n,
          (al_wrap((esize - r)) & al_wrap((esize - 1n))),
          al_wrap((al_wrap((64n - al_wrap((2n * esize)))) + al_wrap((k - 1n))))
        ];
      } else {
        return null;
      }
    }
  }
}

/** Search ARMv8 sub-64-bit repeating element widths (32..2) for a valid N=0 logical immediate encoding. */
export function xaBeA64EncodeBitmaskSub(u: unknown, esizes: unknown): unknown {
  if ((esizes === null)) {
    return null;
  } else {
    const e = head(esizes);
    const mode = (() => {
      switch (e) {
        case 32n:
        {
          return 4294967296n;
        }
        case 16n:
        {
          return 65536n;
        }
        case 8n:
        {
          return 256n;
        }
        case 4n:
        {
          return 16n;
        }
        default:
        {
          return 4n;
        }
      }
    })();
    const mult = (() => {
      switch (e) {
        case 32n:
        {
          return 4294967297n;
        }
        case 16n:
        {
          return 281479271743489n;
        }
        case 8n:
        {
          return 72340172838076673n;
        }
        case 4n:
        {
          return 1229782938247303441n;
        }
        default:
        {
          return 6148914691236517205n;
        }
      }
    })();
    const hit = xaBeA64EncodeBitmaskSubOne(u, e, mode, mult);
    if ((!(hit === null))) {
      return hit;
    } else {
      return xaBeA64EncodeBitmaskSub(u, tail(esizes));
    }
  }
}

/** Encode a 64-bit integer as an ARMv8 logical bitmask immediate `(N immr imms)` for AND/ORR/EOR/TST, or nil. */
export function xaBeA64EncodeBitmask(val: unknown): unknown {
  const u = al_mod(val, 18446744073709551616n);
  if ((al_equal(u, 0n) || al_equal(u, 18446744073709551615n))) {
    return null;
  } else {
    const invU = (18446744073709551615n - u);
    const lo1 = al_mod(u, 2n);
    const n1 = (
      (lo1 === 0n)
        ? (() => {
          const m = xaBeA64BitmaskMatchLoop(u, 0n);
          const r = head(m);
          const k = xaBeA64CountOnesU64(tail(m), 0n);
          if (((!(k === null)) && (k >= 1n) && (k <= 63n))) {
            return [1n, (al_wrap((64n - r)) & 63n), al_wrap((k - 1n))];
          } else {
            return null;
          }
        })()
        : (() => {
          const m = xaBeA64BitmaskMatchLoop(invU, 0n);
          const r0 = head(m);
          const k0 = xaBeA64CountOnesU64(tail(m), 0n);
          if (((!(k0 === null)) && (k0 >= 1n) && (k0 <= 63n))) {
            const k = al_wrap((64n - k0));
            const r = al_mod(al_wrap((r0 + k0)), 64n);
            return [1n, (al_wrap((64n - r)) & 63n), al_wrap((k - 1n))];
          } else {
            return null;
          }
        })()
    );
    if ((!(n1 === null))) {
      return n1;
    } else {
      return xaBeA64EncodeBitmaskSub(u, [32n, 16n, 8n, 4n, 2n]);
    }
  }
}

/** Convert an N=1 bitmask opcode (`and-bm`/`orr-bm`/`eor-bm`/`tst-bm`) to its N=0 (`*-bm0`) variant. */
export function xaBeA64Bm0Op(bmOp: unknown): unknown {
  switch (bmOp) {
    case sym("and-bm"):
    {
      return sym("and-bm0");
    }
    case sym("orr-bm"):
    {
      return sym("orr-bm0");
    }
    case sym("eor-bm"):
    {
      return sym("eor-bm0");
    }
    case sym("tst-bm"):
    {
      return sym("tst-bm0");
    }
    default:
    {
      return bmOp;
    }
  }
}

/** Emit a single-instruction logical immediate when the mask encodes cleanly, else materialize via `tmp`. */
export function xaBeA64EmitBitmOpOnto(bmOp: unknown, rrOp: unknown, rd: unknown, rn: unknown, val: unknown, tmp: unknown, acc: unknown): unknown {
  const bm = xaBeA64EncodeBitmask(val);
  if ((!(bm === null))) {
    const op = ((nth(0n, bm) === 1n) ? bmOp : xaBeA64Bm0Op(bmOp));
    return cons([op, rd, rn, nth(1n, bm), nth(2n, bm)], acc);
  } else {
    const __th_1 = acc;
    const __th_2 = xaBeA64EmitImm64Onto(tmp, val, __th_1);
    return cons([rrOp, rd, rn, tmp], __th_2);
  }
}

/** Emit `rd = rn + off` using ADD/SUB imm12, shifted imm12 (<<12), 2-step 24-bit imm, or imm64 + ADD/ADD-EXT. */
export function xaBeA64EmitAddOffOnto(rd: unknown, rn: unknown, off: unknown, tmp: unknown, acc: unknown): unknown {
  if (al_equal(off, 0n)) {
    if ((rd === rn)) {
      return acc;
    } else {
      return cons([sym("mov-rr"), rd, rn], acc);
    }
  } else if (((off > 0n) && (off <= 4095n))) {
    return cons([sym("add-i"), rd, rn, off], acc);
  } else if (((off < 0n) && (off >= -4095n))) {
    return cons([sym("sub-i"), rd, rn, (0n - off)], acc);
  } else if (((off > 0n) && (off <= 16773120n) && (al_mod(off, 4096n) === 0n))) {
    return cons([sym("add-i12"), rd, rn, al_div(off, 4096n)], acc);
  } else if (((off < 0n) && (off >= -16773120n) && (al_mod((0n - off), 4096n) === 0n))) {
    return cons([sym("sub-i12"), rd, rn, al_div((0n - off), 4096n)], acc);
  } else if (((off > 0n) && (off <= 16777215n))) {
    const hi = al_div(off, 4096n);
    const lo = (off & 4095n);
    const __th_1 = acc;
    const __th_2 = cons([sym("add-i12"), rd, rn, hi], __th_1);
    return cons([sym("add-i"), rd, rd, lo], __th_2);
  } else if (((off < 0n) && (off >= -16777215n))) {
    const a = (0n - off);
    const hi = al_div(a, 4096n);
    const lo = (a & 4095n);
    const __th_1 = acc;
    const __th_2 = cons([sym("sub-i12"), rd, rn, hi], __th_1);
    return cons([sym("sub-i"), rd, rd, lo], __th_2);
  } else {
    const treg = (((rd === rn) || (rd === 31n)) ? tmp : rd);
    const __th_1 = acc;
    const __th_2 = xaBeA64EmitImm64Onto(treg, off, __th_1);
    return cons([(((rd === 31n) || (rn === 31n)) ? sym("add-ext") : sym("add-r")), rd, rn, treg], __th_2);
  }
}

/**
 * Smart load/store with arbitrary offset:
 * `width-kind`: 'x 'w 'sw 'h 'sh 'b 'sb 'd 's 'q
 * Map a width-kind symbol (`x/w/sw/h/sh/b/sb/d/s/q`) to its unscaled LDUR* mnemonic.
 */
export function xaBeA64LdUnscaledOp(wk: unknown): unknown {
  switch (wk) {
    case sym("x"):
    {
      return sym("ldur-x");
    }
    case sym("w"):
    {
      return sym("ldur-w");
    }
    case sym("sw"):
    {
      return sym("ldursw-x");
    }
    case sym("h"):
    {
      return sym("ldur-h");
    }
    case sym("sh"):
    {
      return sym("ldursh-x");
    }
    case sym("b"):
    {
      return sym("ldur-b");
    }
    case sym("sb"):
    {
      return sym("ldursb-x");
    }
    case sym("d"):
    {
      return sym("ldur-d");
    }
    case sym("s"):
    {
      return sym("ldur-s");
    }
    case sym("q"):
    {
      return sym("ldur-q");
    }
    default:
    {
      return sym("ldur-x");
    }
  }
}

/** Map a width-kind symbol (`x/w/h/b/d/s/q`) to its unscaled STUR* mnemonic. */
export function xaBeA64StUnscaledOp(wk: unknown): unknown {
  switch (wk) {
    case sym("x"):
    {
      return sym("stur-x");
    }
    case sym("w"):
    {
      return sym("stur-w");
    }
    case sym("h"):
    {
      return sym("stur-h");
    }
    case sym("b"):
    {
      return sym("stur-b");
    }
    case sym("d"):
    {
      return sym("stur-d");
    }
    case sym("s"):
    {
      return sym("stur-s");
    }
    case sym("q"):
    {
      return sym("stur-q");
    }
    default:
    {
      return sym("stur-x");
    }
  }
}

/** Map a width-kind symbol (`x/w/sw/h/sh/b/sb/d/s/q`) to its scaled unsigned-offset LDR* mnemonic. */
export function xaBeA64LdScaledOp(wk: unknown): unknown {
  switch (wk) {
    case sym("x"):
    {
      return sym("ldr-x");
    }
    case sym("w"):
    {
      return sym("ldr-w");
    }
    case sym("sw"):
    {
      return sym("ldrsw-x");
    }
    case sym("h"):
    {
      return sym("ldr-h");
    }
    case sym("sh"):
    {
      return sym("ldrsh-x");
    }
    case sym("b"):
    {
      return sym("ldr-b");
    }
    case sym("sb"):
    {
      return sym("ldrsb-x");
    }
    case sym("d"):
    {
      return sym("ldr-d");
    }
    case sym("s"):
    {
      return sym("ldr-s");
    }
    case sym("q"):
    {
      return sym("ldr-q");
    }
    default:
    {
      return sym("ldr-x");
    }
  }
}

/** Map a width-kind symbol (`x/w/h/b/d/s/q`) to its scaled unsigned-offset STR* mnemonic. */
export function xaBeA64StScaledOp(wk: unknown): unknown {
  switch (wk) {
    case sym("x"):
    {
      return sym("str-x");
    }
    case sym("w"):
    {
      return sym("str-w");
    }
    case sym("h"):
    {
      return sym("str-h");
    }
    case sym("b"):
    {
      return sym("str-b");
    }
    case sym("d"):
    {
      return sym("str-d");
    }
    case sym("s"):
    {
      return sym("str-s");
    }
    case sym("q"):
    {
      return sym("str-q");
    }
    default:
    {
      return sym("str-x");
    }
  }
}

/** Return the natural byte alignment/scale (1, 2, 4, 8, or 16) for a load/store width-kind. */
export function xaBeA64WkScale(wk: unknown): unknown {
  switch (wk) {
    case sym("x"):
    case sym("d"):
    {
      return 8n;
    }
    case sym("w"):
    case sym("sw"):
    case sym("s"):
    {
      return 4n;
    }
    case sym("h"):
    case sym("sh"):
    {
      return 2n;
    }
    case sym("b"):
    case sym("sb"):
    {
      return 1n;
    }
    case sym("q"):
    {
      return 16n;
    }
    default:
    {
      return 8n;
    }
  }
}

/** Test whether an offset fits directly in either LDUR/STUR simm9 [-256, 255] or scaled imm12. */
export function xaBeA64OffDirectP(off: unknown, scale: unknown): unknown {
  return (
    (al_bool((off >= -256n)) && al_bool((off <= 255n))) ||
    (
      al_bool((off >= 0n)) &&
      (al_bool((off <= (4095n * scale))) && al_equal(al_mod(off, scale), 0n))
    )
  );
}

/** Emit a load from `[rn + off]` using LDUR/LDR when in range, else materialize the effective address first. */
export function xaBeA64EmitLoadOffOnto(wk: unknown, rt: unknown, rn: unknown, off: unknown, tmpHint: unknown, acc: unknown): unknown {
  const scale = xaBeA64WkScale(wk);
  if (((off >= -256n) && (off <= 255n))) {
    return cons([xaBeA64LdUnscaledOp(wk), rt, rn, off], acc);
  } else if (((off >= 0n) && (off <= (4095n * scale)) && al_equal(al_mod(off, scale), 0n))) {
    return cons([xaBeA64LdScaledOp(wk), rt, rn, off], acc);
  } else {
    const isFp = (al_eq(wk, sym("d")) || (al_eq(wk, sym("s")) || al_eq(wk, sym("q"))));
    const areg = ((!al_truthy(isFp)) ? (((rt >= 0n) && (rt <= 30n) && (!(rt === rn))) ? rt : tmpHint) : tmpHint);
    const acc1 = xaBeA64EmitAddOffOnto(areg, rn, off, ((areg === 17n) ? 16n : 17n), acc);
    return cons([xaBeA64LdScaledOp(wk), rt, areg, 0n], acc1);
  }
}

/**
 * Emit a store to `[rn + off]` using STUR/STR when in range, else compute the address cleanly
 * (preserving live `rt`/`rn` and adjusting `off` by +16 if an emergency stack push is needed when `rn == sp`).
 */
export function xaBeA64EmitStoreOffOnto(wk: unknown, rt: unknown, rn: unknown, off: unknown, tmpHint: unknown, acc: unknown): unknown {
  const scale = xaBeA64WkScale(wk);
  if (((off >= -256n) && (off <= 255n))) {
    return cons([xaBeA64StUnscaledOp(wk), rt, rn, off], acc);
  } else if (((off >= 0n) && (off <= (4095n * scale)) && al_equal(al_mod(off, scale), 0n))) {
    return cons([xaBeA64StScaledOp(wk), rt, rn, off], acc);
  } else {
    const isFp = (al_eq(wk, sym("d")) || (al_eq(wk, sym("s")) || al_eq(wk, sym("q"))));
    const cand = (((!al_truthy(isFp)) && (tmpHint === rt)) ? ((tmpHint === 17n) ? 16n : 17n) : tmpHint);
    const areg = ((cand === rn) ? ((cand === 17n) ? 16n : 17n) : cand);
    if ((((!al_truthy(isFp)) && (areg === rt)) || (areg === rn))) {
      const sreg = (((!(rt === 15n)) && (!(rn === 15n))) ? 15n : (((!(rt === 14n)) && (!(rn === 14n))) ? 14n : 13n));
      const __th_1 = acc;
      const __th_2 = cons([sym("sub-i"), 31n, 31n, 16n], __th_1);
      const __th_3 = cons([sym("str-x"), sreg, 31n, 0n], __th_2);
      const __th_4 = xaBeA64EmitAddOffOnto(sreg, rn, ((rn === 31n) ? al_wrap((off + 16n)) : off), sreg, __th_3);
      const __th_5 = cons([xaBeA64StScaledOp(wk), rt, sreg, 0n], __th_4);
      const __th_6 = cons([sym("ldr-x"), sreg, 31n, 0n], __th_5);
      return cons([sym("add-i"), 31n, 31n, 16n], __th_6);
    } else {
      const acc1 = xaBeA64EmitAddOffOnto(areg, rn, off, ((areg === 17n) ? 16n : 17n), acc);
      return cons([xaBeA64StScaledOp(wk), rt, areg, 0n], acc1);
    }
  }
}

/** Compute the byte padding needed to advance `pos` to the next multiple of `align`. */
export function xaBeA64AlignPad(pos: unknown, align: unknown): unknown {
  const rem = al_mod(pos, align);
  if (al_equal(rem, 0n)) {
    return 0n;
  } else {
    return (align - rem);
  }
}

/** Test whether an assembler form is a data/directive item rather than an executable instruction. */
export function xaBeA64DataFormP(op: unknown): unknown {
  return (
    al_eq(op, sym("lbl")) ||
    (
      al_eq(op, sym("align8")) ||
      (
        al_eq(op, sym("align16")) ||
        (
          al_eq(op, sym("u64")) ||
          (
            al_eq(op, sym("u64-lbl")) ||
            (al_eq(op, sym("addr")) || (al_eq(op, sym("bytes")) || al_eq(op, sym("zeros"))))
          )
        )
      )
    )
  );
}

/** Bind queued label names to a virtual address and code/data flag, rejecting duplicate definitions. */
export function xaBeA64BindPending(pending: unknown, vaddr: unknown, codeP: unknown, lbls: unknown): unknown {
  if ((pending === null)) {
    return lbls;
  } else {
    const nm = head(pending);
    if (lbls.has(nm)) {
      throw new Error(("Duplicate AArch64 label: " + String(nm)));
    } else {
      return xaBeA64BindPending(tail(pending), vaddr, codeP, mapPut(lbls, nm, cons(vaddr, codeP)));
    }
  }
}

/** Return the encoded byte length of one AArch64 instruction, far-branch pair (8B), or data directive. */
export function xaBeA64FormSize(form: unknown, pos: unknown): unknown {
  const op = head(form);
  switch (op) {
    case sym("lbl"):
    {
      return 0n;
    }
    case sym("align8"):
    {
      return xaBeA64AlignPad(pos, 8n);
    }
    case sym("align16"):
    {
      return xaBeA64AlignPad(pos, 16n);
    }
    case sym("u64"):
    case sym("u64-lbl"):
    case sym("addr"):
    {
      return 8n;
    }
    case sym("bytes"):
    {
      return al_len(nth(1n, form));
    }
    case sym("zeros"):
    {
      const cnt = nth(1n, form);
      if ((cnt > 0n)) {
        return cnt;
      } else {
        return 0n;
      }
    }
    case sym("adr-lbl"):
    case sym("bcond-far"):
    case sym("cbz-far"):
    case sym("cbnz-far"):
    case sym("tbz-far"):
    case sym("tbnz-far"):
    {
      return 8n;
    }
    default:
    {
      return 4n;
    }
  }
}

/** Pass-1 layout walk assigning virtual addresses to all labels and checking 4-byte instruction alignment. */
export function xaBeA64LayoutLoop(forms: unknown, pos: unknown, vbase: unknown, pending: unknown, lbls: unknown): unknown {
  if ((forms === null)) {
    return cons(pos, xaBeA64BindPending(pending, (vbase + pos), null, lbls));
  } else {
    const form = head(forms);
    const op = head(form);
    if (al_eq(op, sym("lbl"))) {
      return xaBeA64LayoutLoop(tail(forms), pos, vbase, cons(nth(1n, form), pending), lbls);
    } else if ((al_eq(op, sym("align8")) || al_eq(op, sym("align16")))) {
      const pad = xaBeA64AlignPad(pos, (al_eq(op, sym("align16")) ? 16n : 8n));
      return xaBeA64LayoutLoop(tail(forms), (pos + pad), vbase, pending, lbls);
    } else if ((al_eq(op, sym("u64")) ||
      al_eq(op, sym("u64-lbl")) ||
      al_eq(op, sym("addr")) ||
      al_eq(op, sym("bytes")) ||
      al_eq(op, sym("zeros")))) {
      const sz = xaBeA64FormSize(form, pos);
      return xaBeA64LayoutLoop(tail(forms), (pos + sz), vbase, null, xaBeA64BindPending(pending, (vbase + pos), null, lbls));
    } else {
      if ((!((pos & 3n) === 0n))) {
        throw new Error(("Unaligned AArch64 instruction at " + String(pos)));
      } else {
        const sz = (
          (al_eq(op, sym("adr-lbl")) ||
            al_eq(op, sym("bcond-far")) ||
            al_eq(op, sym("cbz-far")) ||
            al_eq(op, sym("cbnz-far")) ||
            al_eq(op, sym("tbz-far")) ||
            al_eq(op, sym("tbnz-far")))
            ? 8n
            : 4n
        );
        return xaBeA64LayoutLoop(tail(forms), (pos + sz), vbase, null, xaBeA64BindPending(pending, (vbase + pos), true, lbls));
      }
    }
  }
}

/** Rewrite out-of-range conditional branches (`bcond`/`cbz`/`cbnz` > ±1 MiB, `tbz`/`tbnz` > ±32 KiB) to `*-far`. */
export function xaBeA64WidenBcondLoop(forms: unknown, pos: unknown, vbase: unknown, lbls: unknown, changed: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return cons(changed, reverse(acc));
  } else {
    const form = head(forms);
    const op = head(form);
    const sz = xaBeA64FormSize(form, pos);
    if ((al_eq(op, sym("bcond")) || al_eq(op, sym("cbz")) || al_eq(op, sym("cbnz")))) {
      const tgt = xaBeA64LookupLbl(nth(2n, form), lbls, true);
      const delta = (tgt - (vbase + pos));
      if (((delta < -1048576n) || (delta >= 1048576n))) {
        const farOp = (() => {
          switch (op) {
            case sym("bcond"):
            {
              return sym("bcond-far");
            }
            case sym("cbz"):
            {
              return sym("cbz-far");
            }
            default:
            {
              return sym("cbnz-far");
            }
          }
        })();
        return xaBeA64WidenBcondLoop(tail(forms), (pos + sz), vbase, lbls, true, cons([farOp, nth(1n, form), nth(2n, form)], acc));
      } else {
        return xaBeA64WidenBcondLoop(tail(forms), (pos + sz), vbase, lbls, changed, cons(form, acc));
      }
    } else if ((al_eq(op, sym("tbz")) || al_eq(op, sym("tbnz")))) {
      const tgt = xaBeA64LookupLbl(nth(3n, form), lbls, true);
      const delta = (tgt - (vbase + pos));
      if (((delta < -32768n) || (delta >= 32768n))) {
        const farOp = (al_eq(op, sym("tbz")) ? sym("tbz-far") : sym("tbnz-far"));
        return xaBeA64WidenBcondLoop(tail(forms), (pos + sz), vbase, lbls, true, cons([farOp, nth(1n, form), nth(2n, form), nth(3n, form)], acc));
      } else {
        return xaBeA64WidenBcondLoop(tail(forms), (pos + sz), vbase, lbls, changed, cons(form, acc));
      }
    } else {
      return xaBeA64WidenBcondLoop(tail(forms), (pos + sz), vbase, lbls, changed, cons(form, acc));
    }
  }
}

/** Fast check for any `tbz`/`tbnz` exceeding ±32 KiB when total code span is between 32 KiB and 1 MiB. */
export function xaBeA64HasOobTbzP(forms: unknown, pos: unknown, vbase: unknown, lbls: unknown): unknown {
  if ((forms === null)) {
    return null;
  } else {
    const form = head(forms);
    const op = head(form);
    const sz = xaBeA64FormSize(form, pos);
    if (((al_eq(op, sym("tbz")) || al_eq(op, sym("tbnz"))) &&
      al_truthy((() => {
        const delta = (xaBeA64LookupLbl(nth(3n, form), lbls, true) - (vbase + pos));
        return (al_bool((delta < -32768n)) || al_bool((delta >= 32768n)));
      })()))) {
      return true;
    } else {
      return xaBeA64HasOobTbzP(tail(forms), (pos + sz), vbase, lbls);
    }
  }
}

/** Iterate layout and conditional-branch widening until all branch displacements fit their instruction ranges. */
export function xaBeA64LayoutCodeFixpoint(forms: unknown, startPos: unknown, vbase: unknown): unknown {
  const lay = xaBeA64LayoutLoop(forms, startPos, vbase, null, new Map());
  const span = (head(lay) - startPos);
  if ((span < 32768n)) {
    return [head(lay), tail(lay), forms];
  } else if (((span < 1048576n) && (!(al_truthy(xaBeA64HasOobTbzP(forms, startPos, vbase, tail(lay))))))) {
    return [head(lay), tail(lay), forms];
  } else {
    const wr = xaBeA64WidenBcondLoop(forms, startPos, vbase, tail(lay), null, null);
    if (al_truthy(head(wr))) {
      return xaBeA64LayoutCodeFixpoint(tail(wr), startPos, vbase);
    } else {
      return [head(lay), tail(lay), forms];
    }
  }
}

/** Pass-2 encoder converting laid-out code or data forms into packed little-endian byte chunks. */
export function xaBeA64EncodeLoop(forms: unknown, pos: unknown, vbase: unknown, lbls: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return acc;
  } else {
    const form = head(forms);
    const op = head(form);
    switch (op) {
      case sym("lbl"):
      {
        return xaBeA64EncodeLoop(tail(forms), pos, vbase, lbls, acc);
      }
      case sym("align8"):
      case sym("align16"):
      {
        const pad = xaBeA64AlignPad(pos, (al_eq(op, sym("align16")) ? 16n : 8n));
        return xaBeA64EncodeLoop(tail(forms), (pos + pad), vbase, lbls, xaPushZerosRaw(pad, acc));
      }
      case sym("zeros"):
      {
        const cnt = nth(1n, form);
        if ((cnt > 0n)) {
          return xaBeA64EncodeLoop(tail(forms), (pos + cnt), vbase, lbls, xaPushZerosRaw(cnt, acc));
        } else {
          return xaBeA64EncodeLoop(tail(forms), pos, vbase, lbls, acc);
        }
      }
      case sym("bytes"):
      {
        const s = nth(1n, form);
        return xaBeA64EncodeLoop(tail(forms), (pos + al_len(s)), vbase, lbls, xaPushAsciiRaw(s, acc));
      }
      case sym("u64"):
      {
        return xaBeA64EncodeLoop(tail(forms), (pos + 8n), vbase, lbls, xaPushU64Raw(nth(1n, form), acc));
      }
      case sym("u64-lbl"):
      case sym("addr"):
      {
        const tgt = xaBeA64LookupLbl(nth(1n, form), lbls, null);
        const addend = ((xaListLen(form) >= 3n) ? nth(2n, form) : 0n);
        return xaBeA64EncodeLoop(tail(forms), (pos + 8n), vbase, lbls, xaPushU64Raw((tgt + addend), acc));
      }
      case sym("adr-lbl"):
      {
        const ws = xaBeA64AdrpWords(nth(1n, form), nth(2n, form), (vbase + pos), lbls);
        return xaBeA64EncodeLoop(tail(forms), (pos + 8n), vbase, lbls, cons(xaPkU32(tail(ws)), cons(xaPkU32(head(ws)), acc)));
      }
      case sym("bcond-far"):
      {
        const ws = xaBeA64BcondFarWords(nth(1n, form), nth(2n, form), (vbase + pos), lbls);
        return xaBeA64EncodeLoop(tail(forms), (pos + 8n), vbase, lbls, cons(xaPkU32(tail(ws)), cons(xaPkU32(head(ws)), acc)));
      }
      case sym("cbz-far"):
      case sym("cbnz-far"):
      {
        const ws = xaBeA64CbzFarWords(al_eq(op, sym("cbnz-far")), nth(1n, form), nth(2n, form), (vbase + pos), lbls);
        return xaBeA64EncodeLoop(tail(forms), (pos + 8n), vbase, lbls, cons(xaPkU32(tail(ws)), cons(xaPkU32(head(ws)), acc)));
      }
      case sym("tbz-far"):
      case sym("tbnz-far"):
      {
        const ws = xaBeA64TbzFarWords(al_eq(op, sym("tbnz-far")), nth(1n, form), nth(2n, form), nth(3n, form), (vbase + pos), lbls);
        return xaBeA64EncodeLoop(tail(forms), (pos + 8n), vbase, lbls, cons(xaPkU32(tail(ws)), cons(xaPkU32(head(ws)), acc)));
      }
      default:
      {
        const w = xaBeA64InstWord(form, (vbase + pos), lbls);
        return xaBeA64EncodeLoop(tail(forms), (pos + 4n), vbase, lbls, cons(xaPkU32(w), acc));
      }
    }
  }
}

/** Emit the 64-byte ELF64 executable header for Linux AArch64 (`e_machine = EM_AARCH64 = 183`). */
export function xaBeA64PushEhdr(entry: unknown, phnum: unknown, acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = cons(xaPk4(127n, 69n, 76n, 70n), __th_1);
  const __th_3 = cons(xaPk4(2n, 1n, 1n, 0n), __th_2);
  const __th_4 = cons(-8n, __th_3);
  const __th_5 = cons(xaPk4(2n, 0n, 183n, 0n), __th_4);
  const __th_6 = cons(xaPk4(1n, 0n, 0n, 0n), __th_5);
  const __th_7 = xaPushU64Raw(entry, __th_6);
  const __th_8 = xaPushU64Raw(64n, __th_7);
  const __th_9 = cons(-12n, __th_8);
  const __th_10 = cons(xaPk4(64n, 0n, 56n, 0n), __th_9);
  const __th_11 = cons(xaPkU32(phnum), __th_10);
  return cons(-4n, __th_11);
}

/** Emit one 56-byte `PT_LOAD` ELF64 program header describing an RX code or RW data+bss segment. */
export function xaBeA64PushPhdr(flags: unknown, off: unknown, vaddr: unknown, filesz: unknown, memsz: unknown, align: unknown, acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = cons(xaPkU32(1n), __th_1);
  const __th_3 = cons(xaPkU32(flags), __th_2);
  const __th_4 = xaPushU64Raw(off, __th_3);
  const __th_5 = xaPushU64Raw(vaddr, __th_4);
  const __th_6 = xaPushU64Raw(vaddr, __th_5);
  const __th_7 = xaPushU64Raw(filesz, __th_6);
  const __th_8 = xaPushU64Raw(memsz, __th_7);
  return xaPushU64Raw(align, __th_8);
}

/**
 * Two-segment static Linux AArch64 ELF64 writer:
 * Segment 0 (RX): ELF header + 2 Phdrs (176B) + code-forms
 * Segment 1 (RW): 64KiB-aligned data-forms + bss
 */
export function xaBeA64EmitElf(codeForms: unknown, dataForms: unknown, bssSize: unknown): unknown {
  const vbase = 4194304n;
  const codeOff = 176n;
  const cinfo = xaBeA64LayoutCodeFixpoint(codeForms, codeOff, vbase);
  const codeEnd = nth(0n, cinfo);
  const tbl1 = nth(1n, cinfo);
  const wcode = nth(2n, cinfo);
  const dataOff = xaBeA64AlignUp(codeEnd, 65536n);
  const dataVaddr = (vbase + dataOff);
  const dlay = xaBeA64LayoutLoop(dataForms, 0n, dataVaddr, null, tbl1);
  const dataSz = head(dlay);
  const tbl2 = tail(dlay);
  const bssPad = xaBeA64AlignPad(dataSz, 8n);
  const bssVaddr = ((dataVaddr + dataSz) + bssPad);
  const tbl3 = mapPut(tbl2, "xa_bss_base", cons(bssVaddr, null));
  const entry = xaBeA64LookupLbl("_start", tbl3, true);
  const dmemsz = ((dataSz + bssPad) + bssSize);
  const r0 = xaBeA64PushEhdr(entry, 2n, null);
  const r1 = xaBeA64PushPhdr(5n, 0n, vbase, codeEnd, codeEnd, 65536n, r0);
  const r2 = xaBeA64PushPhdr(6n, dataOff, dataVaddr, dataSz, dmemsz, 65536n, r1);
  const r3 = xaBeA64EncodeLoop(wcode, codeOff, vbase, tbl3, r2);
  const gap = (dataOff - codeEnd);
  const r4 = xaPushZerosRaw(gap, r3);
  const r5 = xaBeA64EncodeLoop(dataForms, 0n, dataVaddr, tbl3, r4);
  const totBytes = (dataOff + dataSz);
  return cons(totBytes, reverse(r5));
}

/**
 * Peephole pass on lowered AArch64 IR list (tail-recursive, O(n)):
 * Prunes redundant mov-rr/add-i/sub-i/b->lbl, inverts branch-over-branch, folds cmp-i 0 + bcond -> cbz/cbnz,
 * folds add-i/sub-i + load offset, tracks copies/fp-slots (never xzr=31)/and-bm CSE across fallthrough labels.
 * Prunes redundant mov-rr/add-i/sub-i/b->lbl, forwards fp-slot store->load, cancels inverse mov-rr.
 * Identify algebraic no-op AArch64 IR instructions (`mov-rr r r`, `add-i/sub-i r r 0`) for pruning.
 */
export function xaBeA64PeepNopP(ins: unknown): unknown {
  if ((!pairp(ins))) {
    return null;
  } else {
    const op = head(ins);
    if (al_eq(op, sym("mov-rr"))) {
      return al_equal(nth(1n, ins), nth(2n, ins));
    } else if ((al_eq(op, sym("add-i")) || al_eq(op, sym("sub-i")))) {
      return (al_equal(nth(1n, ins), nth(2n, ins)) && al_equal(nth(3n, ins), 0n));
    } else {
      return null;
    }
  }
}

/**
 * Local 2-instruction peephole combiner: elides jump-to-next-label, forwards `[x29+off]` store->load
 * (excluding XZR=31), and drops redundant/inverse `mov-rr` pairs.
 * Tail-recursive linear pass running `peep-nop-p` and `peep-emit` over an AArch64 IR list.
 */
export function xaBeA64PeepAlGet(k: unknown, al: unknown): unknown {
  if ((al === null)) {
    return null;
  } else if ((head(head(al)) === k)) {
    return tail(head(al));
  } else {
    return xaBeA64PeepAlGet(k, tail(al));
  }
}

/** Remove all register-copy entries mentioning `r` as either destination or source. */
export function xaBeA64PeepAlDelCopy(r: bigint, al: XaBeA64RegPairList, acc: XaBeA64RegPairList): XaBeA64RegPairList {
  if ((al === null)) {
    return acc;
  } else {
    const p = head(al);
    if (((head(p) === r) || (tail(p) === r))) {
      return xaBeA64PeepAlDelCopy(r, tail(al), acc);
    } else {
      return xaBeA64PeepAlDelCopy(r, tail(al), cons(p, acc));
    }
  }
}

/** Remove all bitmask-AND cache entries whose target or source register equals `r`. */
export function xaBeA64PeepAlDelAnd(r: bigint, al: unknown, acc: unknown): unknown {
  if ((al === null)) {
    return acc;
  } else {
    const p = head(al);
    if (((head(p) === r) || (head(tail(p)) === r))) {
      return xaBeA64PeepAlDelAnd(r, tail(al), acc);
    } else {
      return xaBeA64PeepAlDelAnd(r, tail(al), cons(p, acc));
    }
  }
}

/** Invalidate cached stack-slot entries holding register `r`. */
export function xaBeA64PeepAlDelSlotReg(r: bigint, al: XaBeA64RegPairList, acc: XaBeA64RegPairList): XaBeA64RegPairList {
  if ((al === null)) {
    return acc;
  } else {
    const p = head(al);
    if ((tail(p) === r)) {
      return xaBeA64PeepAlDelSlotReg(r, tail(al), acc);
    } else {
      return xaBeA64PeepAlDelSlotReg(r, tail(al), cons(p, acc));
    }
  }
}

/** Invalidate cached stack-slot entries for frame offset `off`. */
export function xaBeA64PeepAlDelSlotOff<V>(off: bigint, al: XaBeA64Alist<bigint, V>, acc: XaBeA64Alist<bigint, V>): XaBeA64Alist<bigint, V> {
  if ((al === null)) {
    return acc;
  } else {
    const p = head(al);
    if ((head(p) === off)) {
      return xaBeA64PeepAlDelSlotOff(off, tail(al), acc);
    } else {
      return xaBeA64PeepAlDelSlotOff(off, tail(al), cons(p, acc));
    }
  }
}

export function xaBeA64PeepLocalLblP(lbl: unknown): unknown {
  return (
    numberp(lbl) ||
    (
      stringp(lbl) &&
      (
        al_bool((al_len(lbl) >= 2n)) &&
        (al_bool((al_at(lbl, 0n) === 46n)) && al_bool((al_at(lbl, 1n) === 76n)))
      )
    )
  );
}

export function xaBeA64PeepCountRefs(xs: unknown, refM: unknown): unknown {
  if ((xs === null)) {
    return refM;
  } else {
    const ins = head(xs);
    const op = head(ins);
    switch (op) {
      case sym("b"):
      case sym("b-far"):
      case sym("u64-lbl"):
      case sym("addr"):
      {
        const l = nth(1n, ins);
        return xaBeA64PeepCountRefs(tail(xs), (refM.has(l) ? refM : mapPut(refM, l, true)));
      }
      case sym("bcond"):
      case sym("bcond-far"):
      case sym("cbz"):
      case sym("cbz-far"):
      case sym("cbnz"):
      case sym("cbnz-far"):
      case sym("adr-lbl"):
      {
        const l = nth(2n, ins);
        return xaBeA64PeepCountRefs(tail(xs), (refM.has(l) ? refM : mapPut(refM, l, true)));
      }
      case sym("tbz"):
      case sym("tbz-far"):
      case sym("tbnz"):
      case sym("tbnz-far"):
      {
        const l = nth(3n, ins);
        return xaBeA64PeepCountRefs(tail(xs), (refM.has(l) ? refM : mapPut(refM, l, true)));
      }
      default:
      {
        return xaBeA64PeepCountRefs(tail(xs), refM);
      }
    }
  }
}

export function xaBeA64PeepFlagSinkP(op: unknown): unknown {
  switch (op) {
    case sym("cmp-i"):
    case sym("cmn-i"):
    case sym("cmp-r"):
    case sym("cmp-sp"):
    case sym("tst-bm"):
    case sym("tst-bm0"):
    case sym("tst-r"):
    case sym("adds-i"):
    case sym("subs-i"):
    case sym("adds-r"):
    case sym("subs-r"):
    case sym("fcmp-d"):
    case sym("fcmp-s"):
    case sym("b"):
    case sym("b-far"):
    case sym("bl"):
    case sym("blr"):
    case sym("ret"):
    case sym("svc"):
    {
      return true;
    }
    default:
    {
      return null;
    }
  }
}

export function xaBeA64PeepFlagsDeadAfterP(rest: unknown): unknown {
  if ((rest === null)) {
    return true;
  } else {
    const op1 = head(head(rest));
    if (al_truthy(xaBeA64PeepFlagSinkP(op1))) {
      return true;
    } else if ((al_eq(op1, sym("bcond")) ||
      al_eq(op1, sym("bcond-far")) ||
      al_eq(op1, sym("cset")) ||
      al_eq(op1, sym("csel")))) {
      return null;
    } else if (pairp(tail(rest))) {
      return xaBeA64PeepFlagSinkP(head(head(tail(rest))));
    } else {
      return null;
    }
  }
}

export function xaBeA64PeepLoadWk(op: unknown): unknown {
  switch (op) {
    case sym("ldr-x"):
    case sym("ldur-x"):
    {
      return sym("x");
    }
    case sym("ldr-w"):
    case sym("ldur-w"):
    {
      return sym("w");
    }
    case sym("ldrsw-x"):
    case sym("ldursw-x"):
    {
      return sym("sw");
    }
    case sym("ldr-h"):
    case sym("ldur-h"):
    {
      return sym("h");
    }
    case sym("ldrsh-x"):
    case sym("ldursh-x"):
    {
      return sym("sh");
    }
    case sym("ldr-b"):
    case sym("ldur-b"):
    {
      return sym("b");
    }
    case sym("ldrsb-x"):
    case sym("ldursb-x"):
    {
      return sym("sb");
    }
    default:
    {
      return null;
    }
  }
}

export function xaBeA64PeepFoldAddLoad(ins: unknown, ins1: unknown): unknown {
  const op = head(ins);
  const rd = nth(1n, ins);
  const base = nth(2n, ins);
  const imm = nth(3n, ins);
  const wk = xaBeA64PeepLoadWk(head(ins1));
  if (((wk === null) ||
    (!(rd < 31n)) ||
    (!(base < 31n)) ||
    (!(al_equal(nth(1n, ins1), rd))) ||
    (!(al_equal(nth(2n, ins1), rd))))) {
    return null;
  } else {
    const delta = (al_eq(op, sym("sub-i")) ? (0n - imm) : imm);
    const sum_2 = (delta + nth(3n, ins1));
    const sc = xaBeA64WkScale(wk);
    if (((sum_2 >= 0n) && (sum_2 <= al_wrap((4095n * sc))) && (al_mod(sum_2, sc) === 0n))) {
      return [xaBeA64LdScaledOp(wk), rd, base, sum_2];
    } else if (((sum_2 >= -256n) && (sum_2 <= 255n))) {
      return [xaBeA64LdUnscaledOp(wk), rd, base, sum_2];
    } else {
      return null;
    }
  }
}

/** Invert a conditional branch (`bcond`/`cbz`/`cbnz`/`tbz`/`tbnz`) to jump to `tgt`, or nil for unconditional `al`/`nv`. */
export function xaBeA64PeepInvertBr(ins: unknown, tgt: unknown): unknown {
  const op = head(ins);
  switch (op) {
    case sym("bcond"):
    {
      const cc = nth(1n, ins);
      if ((xaBeA64CcCode(cc) >= 14n)) {
        return null;
      } else {
        return [sym("bcond"), xaBeA64InvertCc(cc), tgt];
      }
    }
    case sym("cbz"):
    {
      return [sym("cbnz"), nth(1n, ins), tgt];
    }
    case sym("cbnz"):
    {
      return [sym("cbz"), nth(1n, ins), tgt];
    }
    case sym("tbz"):
    {
      return [sym("tbnz"), nth(1n, ins), nth(2n, ins), tgt];
    }
    case sym("tbnz"):
    {
      return [sym("tbz"), nth(1n, ins), nth(2n, ins), tgt];
    }
    default:
    {
      return null;
    }
  }
}

/** Extract the target label of a conditional branch instruction, or nil. */
export function xaBeA64PeepBrTgt(ins: unknown): unknown {
  switch (head(ins)) {
    case sym("bcond"):
    case sym("cbz"):
    case sym("cbnz"):
    {
      return nth(2n, ins);
    }
    case sym("tbz"):
    case sym("tbnz"):
    {
      return nth(3n, ins);
    }
    default:
    {
      return null;
    }
  }
}

/** Test whether `target-lbl` appears among consecutive leading `(lbl ...)` forms at the front of `xs`. */
export function xaBeA64PeepLeadingLblP(xs: unknown, targetLbl: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else if ((!(al_eq(head(head(xs)), sym("lbl"))))) {
    return null;
  } else if (al_equal(nth(1n, head(xs)), targetLbl)) {
    return true;
  } else {
    return xaBeA64PeepLeadingLblP(tail(xs), targetLbl);
  }
}

/** Test whether `ins` unconditionally overwrites all 64 bits of GPR `d` without reading `d`. */
export function xaBeA64PeepKillsGprP(ins: unknown, d: unknown): unknown {
  const op = head(ins);
  switch (op) {
    case sym("mov-rr"):
    {
      return (al_equal(nth(1n, ins), d) && al_bool((!(al_equal(nth(2n, ins), d)))));
    }
    case sym("movz"):
    case sym("movn"):
    {
      return al_equal(nth(1n, ins), d);
    }
    case sym("ldur-x"):
    case sym("ldr-x"):
    {
      return (al_equal(nth(1n, ins), d) && al_bool((!(al_equal(nth(2n, ins), d)))));
    }
    default:
    {
      return null;
    }
  }
}

/** Fold two consecutive in-place `add-i`/`sub-i` instructions on GPR `d < 29` when their combined delta fits in `[-4095, 4095]`. */
export function xaBeA64PeepFoldAddAdd(ins: unknown, ins1: unknown): unknown {
  const op2 = head(ins1);
  if ((!(al_eq(op2, sym("add-i")) || al_eq(op2, sym("sub-i"))))) {
    return null;
  } else {
    const d = nth(1n, ins);
    const rn1 = nth(2n, ins);
    if (((!(d < 29n)) ||
      (!(rn1 === d)) ||
      (!(al_equal(nth(1n, ins1), d))) ||
      (!(al_equal(nth(2n, ins1), d))))) {
      return null;
    } else {
      const d1 = (al_eq(head(ins), sym("sub-i")) ? al_wrap((0n - nth(3n, ins))) : nth(3n, ins));
      const d2 = (al_eq(op2, sym("sub-i")) ? al_wrap((0n - nth(3n, ins1))) : nth(3n, ins1));
      const tot = al_wrap((d1 + d2));
      if ((tot === 0n)) {
        return sym("nop");
      } else if (((tot > 0n) && (tot <= 4095n))) {
        return [sym("add-i"), d, d, tot];
      } else if (((tot < 0n) && (tot >= -4095n))) {
        return [sym("sub-i"), d, d, al_wrap((0n - tot))];
      } else {
        return null;
      }
    }
  }
}

export function xaBeA64PeepSingleGprDefP(op: unknown): unknown {
  switch (op) {
    case sym("mov-rr"):
    case sym("movz"):
    case sym("movn"):
    case sym("movk"):
    case sym("add-i"):
    case sym("add-i12"):
    case sym("sub-i"):
    case sym("sub-i12"):
    case sym("adds-i"):
    case sym("subs-i"):
    case sym("add-r"):
    case sym("sub-r"):
    case sym("adds-r"):
    case sym("subs-r"):
    case sym("add-r-lsl"):
    case sym("sub-r-lsl"):
    case sym("add-r-lsr"):
    case sym("add-r-asr"):
    case sym("mul"):
    case sym("smulh"):
    case sym("umulh"):
    case sym("sdiv"):
    case sym("udiv"):
    case sym("madd"):
    case sym("msub"):
    case sym("and-r"):
    case sym("orr-r"):
    case sym("eor-r"):
    case sym("orn-r"):
    case sym("and-bm"):
    case sym("and-bm0"):
    case sym("orr-bm"):
    case sym("orr-bm0"):
    case sym("eor-bm"):
    case sym("eor-bm0"):
    case sym("lsl-v"):
    case sym("lsr-v"):
    case sym("asr-v"):
    case sym("ubfm"):
    case sym("sbfm"):
    case sym("extr"):
    case sym("rorv"):
    case sym("rbit"):
    case sym("clz"):
    case sym("rev"):
    case sym("rev32"):
    case sym("rev16"):
    case sym("cset"):
    case sym("csel"):
    case sym("adr-lbl"):
    case sym("fmov-xd"):
    case sym("fmov-xs"):
    case sym("fcvtzs-xd"):
    case sym("ldr-x"):
    case sym("ldur-x"):
    case sym("ldr-w"):
    case sym("ldur-w"):
    case sym("ldrsw-x"):
    case sym("ldursw-x"):
    case sym("ldr-h"):
    case sym("ldur-h"):
    case sym("ldrsh-x"):
    case sym("ldursh-x"):
    case sym("ldr-b"):
    case sym("ldur-b"):
    case sym("ldrsb-x"):
    case sym("ldursb-x"):
    case sym("ldr-rx"):
    case sym("ldr-rw"):
    case sym("ldrsw-rx"):
    case sym("ldr-rh"):
    case sym("ldrsh-rx"):
    case sym("ldr-rb"):
    case sym("ldrsb-rx"):
    {
      return true;
    }
    default:
    {
      return null;
    }
  }
}

/** Clean up fallthrough b/cond-br or cond-br-over-b at the tail of acc immediately before label lbl. */
export function xaBeA64PeepTrimAccLbl(acc: unknown, lbl: unknown): unknown {
  if ((acc === null)) {
    return acc;
  } else {
    const p0 = head(acc);
    const op0 = head(p0);
    if ((al_eq(op0, sym("b")) && al_equal(nth(1n, p0), lbl))) {
      return xaBeA64PeepTrimAccLbl(tail(acc), lbl);
    } else if (((al_eq(op0, sym("bcond")) ||
        al_eq(op0, sym("cbz")) ||
        al_eq(op0, sym("cbnz")) ||
        al_eq(op0, sym("tbz")) ||
        al_eq(op0, sym("tbnz"))) &&
      al_equal(xaBeA64PeepBrTgt(p0), lbl))) {
      return xaBeA64PeepTrimAccLbl(tail(acc), lbl);
    } else if ((al_eq(op0, sym("b")) &&
      pairp(tail(acc)) &&
      al_truthy((() => {
        const p1 = head(tail(acc));
        const op1 = head(p1);
        return (
          (
            al_eq(op1, sym("bcond")) ||
            (
              al_eq(op1, sym("cbz")) ||
              (al_eq(op1, sym("cbnz")) || (al_eq(op1, sym("tbz")) || al_eq(op1, sym("tbnz"))))
            )
          ) &&
          al_equal(xaBeA64PeepBrTgt(p1), lbl)
        );
      })()))) {
      const inv = xaBeA64PeepInvertBr(head(tail(acc)), nth(1n, p0));
      if ((!(inv === null))) {
        return cons(inv, tail(tail(acc)));
      } else {
        return acc;
      }
    } else {
      return acc;
    }
  }
}

export function xaBeA64PeepRun(xs: unknown, refM: unknown, safeSlotMin: unknown, hasJtblP: unknown, copyM: unknown, andM: unknown, slotM: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const ins = head(xs);
    const r1 = tail(xs);
    const op = head(ins);
    switch (op) {
      case sym("lbl"):
      {
        const lbl = nth(1n, ins);
        const acc1 = xaBeA64PeepTrimAccLbl(acc, nth(1n, ins));
        if (((!al_truthy(hasJtblP)) && al_truthy(xaBeA64PeepLocalLblP(lbl)) && (!refM.has(lbl)))) {
          return xaBeA64PeepRun(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, cons(ins, acc1));
        } else {
          return xaBeA64PeepRun(r1, refM, safeSlotMin, hasJtblP, null, null, null, cons(ins, acc1));
        }
      }
      case sym("mov-rr"):
      {
        const d = nth(1n, ins);
        const s = nth(2n, ins);
        if (al_equal(d, s)) {
          return xaBeA64PeepRun(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, acc);
        } else if (((d < 31n) && (!(d === 29n)) && pairp(r1) && al_truthy(xaBeA64PeepKillsGprP(head(r1), d)))) {
          return xaBeA64PeepRun(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, acc);
        } else if (((d < 31n) &&
          (s < 31n) &&
          (!(copyM === null)) &&
          al_truthy((() => {
            const c1 = xaBeA64PeepAlGet(d, copyM);
            const c2 = xaBeA64PeepAlGet(s, copyM);
            return (
              (al_bool((!(c1 === null))) && al_bool((c1 === s))) ||
              (al_bool((!(c2 === null))) && al_bool((c2 === d)))
            );
          })()))) {
          return xaBeA64PeepRun(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, acc);
        } else if (((d < 31n) && (s < 31n))) {
          const cm1 = cons(cons(d, s), ((copyM === null) ? null : xaBeA64PeepAlDelCopy(d, copyM, null)));
          const am1 = ((andM === null) ? null : xaBeA64PeepAlDelAnd(d, andM, null));
          const sm1 = ((slotM === null) ? null : xaBeA64PeepAlDelSlotReg(d, slotM, null));
          return xaBeA64PeepRun(r1, refM, safeSlotMin, hasJtblP, cm1, am1, sm1, cons(ins, acc));
        } else {
          return xaBeA64PeepRun(r1, refM, safeSlotMin, hasJtblP, null, null, null, cons(ins, acc));
        }
      }
      case sym("b"):
      {
        if (al_truthy(xaBeA64PeepLeadingLblP(r1, nth(1n, ins)))) {
          return xaBeA64PeepRun(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, acc);
        } else if ((pairp(acc) &&
          al_truthy((() => {
            const op0 = head(head(acc));
            return (
              (al_eq(op0, sym("bcond")) ||
                al_eq(op0, sym("cbz")) ||
                al_eq(op0, sym("cbnz")) ||
                al_eq(op0, sym("tbz")) ||
                al_eq(op0, sym("tbnz")))
                ? xaBeA64PeepLeadingLblP(r1, xaBeA64PeepBrTgt(head(acc)))
                : null
            );
          })()))) {
          const inv = xaBeA64PeepInvertBr(head(acc), nth(1n, ins));
          if ((!(inv === null))) {
            return xaBeA64PeepRun(r1, refM, safeSlotMin, hasJtblP, null, null, null, cons(inv, tail(acc)));
          } else {
            return xaBeA64PeepRun(r1, refM, safeSlotMin, hasJtblP, null, null, null, cons(ins, acc));
          }
        } else {
          return xaBeA64PeepRun(r1, refM, safeSlotMin, hasJtblP, null, null, null, cons(ins, acc));
        }
      }
      case sym("bcond"):
      case sym("cbz"):
      case sym("cbnz"):
      case sym("tbz"):
      case sym("tbnz"):
      {
        const tgt = xaBeA64PeepBrTgt(ins);
        if (al_truthy(xaBeA64PeepLeadingLblP(r1, tgt))) {
          return xaBeA64PeepRun(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, acc);
        } else if ((pairp(r1) &&
          al_eq(head(head(r1)), sym("b")) &&
          al_truthy(xaBeA64PeepLeadingLblP(tail(r1), tgt)))) {
          const inv = xaBeA64PeepInvertBr(ins, nth(1n, head(r1)));
          if ((!(inv === null))) {
            return xaBeA64PeepRun(tail(r1), refM, safeSlotMin, hasJtblP, copyM, andM, slotM, cons(inv, acc));
          } else {
            return xaBeA64PeepRun(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, cons(ins, acc));
          }
        } else {
          return xaBeA64PeepRun(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, cons(ins, acc));
        }
      }
      case sym("cmp-i"):
      {
        if ((al_equal(nth(2n, ins), 0n) &&
          (nth(1n, ins) < 31n) &&
          pairp(r1) &&
          al_eq(head(head(r1)), sym("bcond")) &&
          (al_equal(nth(1n, head(r1)), "eq") || al_equal(nth(1n, head(r1)), "ne")) &&
          al_truthy(xaBeA64PeepFlagsDeadAfterP(tail(r1))))) {
          const cb = [(al_equal(nth(1n, head(r1)), "eq") ? sym("cbz") : sym("cbnz")), nth(1n, ins), nth(2n, head(r1))];
          return xaBeA64PeepRun(cons(cb, tail(r1)), refM, safeSlotMin, hasJtblP, copyM, andM, slotM, acc);
        } else {
          return xaBeA64PeepRun(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, cons(ins, acc));
        }
      }
      case sym("add-i"):
      case sym("sub-i"):
      {
        if ((al_equal(nth(1n, ins), nth(2n, ins)) && al_equal(nth(3n, ins), 0n))) {
          return xaBeA64PeepRun(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, acc);
        } else {
          const aa = (pairp(r1) ? xaBeA64PeepFoldAddAdd(ins, head(r1)) : null);
          if (al_eq(aa, sym("nop"))) {
            return xaBeA64PeepRun(tail(r1), refM, safeSlotMin, hasJtblP, copyM, andM, slotM, acc);
          } else if ((!(aa === null))) {
            return xaBeA64PeepRun(cons(aa, tail(r1)), refM, safeSlotMin, hasJtblP, copyM, andM, slotM, acc);
          } else {
            const folded = (pairp(r1) ? xaBeA64PeepFoldAddLoad(ins, head(r1)) : null);
            if ((!(folded === null))) {
              const rd = nth(1n, folded);
              const cm1 = ((copyM === null) ? null : xaBeA64PeepAlDelCopy(rd, copyM, null));
              const am1 = ((andM === null) ? null : xaBeA64PeepAlDelAnd(rd, andM, null));
              const sm1 = ((slotM === null) ? null : xaBeA64PeepAlDelSlotReg(rd, slotM, null));
              return xaBeA64PeepRun(tail(r1), refM, safeSlotMin, hasJtblP, cm1, am1, sm1, cons(folded, acc));
            } else {
              const d = nth(1n, ins);
              const cm1 = (((d < 31n) && (!(copyM === null))) ? xaBeA64PeepAlDelCopy(d, copyM, null) : copyM);
              const am1 = (((d < 31n) && (!(andM === null))) ? xaBeA64PeepAlDelAnd(d, andM, null) : andM);
              const sm1 = (al_equal(nth(2n, ins), 29n) ? null : (((d < 31n) && (!(slotM === null))) ? xaBeA64PeepAlDelSlotReg(d, slotM, null) : slotM));
              return xaBeA64PeepRun(r1, refM, safeSlotMin, hasJtblP, cm1, am1, sm1, cons(ins, acc));
            }
          }
        }
      }
      case sym("and-bm"):
      case sym("and-bm0"):
      {
        const d = nth(1n, ins);
        const rn = nth(2n, ins);
        if (((d < 31n) && (rn < 31n))) {
          const sig = [rn, op, nth(3n, ins), nth(4n, ins)];
          const cur = ((andM === null) ? null : xaBeA64PeepAlGet(d, andM));
          if (al_equal(cur, sig)) {
            return xaBeA64PeepRun(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, acc);
          } else {
            const cm1 = ((copyM === null) ? null : xaBeA64PeepAlDelCopy(d, copyM, null));
            const am0 = ((andM === null) ? null : xaBeA64PeepAlDelAnd(d, andM, null));
            const am1 = ((d === rn) ? am0 : cons(cons(d, sig), am0));
            const sm1 = ((slotM === null) ? null : xaBeA64PeepAlDelSlotReg(d, slotM, null));
            return xaBeA64PeepRun(r1, refM, safeSlotMin, hasJtblP, cm1, am1, sm1, cons(ins, acc));
          }
        } else if ((d < 31n)) {
          const cm1 = ((copyM === null) ? null : xaBeA64PeepAlDelCopy(d, copyM, null));
          const am1 = ((andM === null) ? null : xaBeA64PeepAlDelAnd(d, andM, null));
          const sm1 = ((slotM === null) ? null : xaBeA64PeepAlDelSlotReg(d, slotM, null));
          return xaBeA64PeepRun(r1, refM, safeSlotMin, hasJtblP, cm1, am1, sm1, cons(ins, acc));
        } else {
          return xaBeA64PeepRun(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, cons(ins, acc));
        }
      }
      case sym("ldur-x"):
      {
        const rt = nth(1n, ins);
        const rn = nth(2n, ins);
        const off = nth(3n, ins);
        if ((al_equal(rn, 29n) && (rt < 31n) && (off < 0n) && (off >= safeSlotMin))) {
          const cached = ((slotM === null) ? null : xaBeA64PeepAlGet(off, slotM));
          if (((!(cached === null)) && (cached === rt))) {
            return xaBeA64PeepRun(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, acc);
          } else if ((!(cached === null))) {
            return xaBeA64PeepRun(cons([sym("mov-rr"), rt, cached], r1), refM, safeSlotMin, hasJtblP, copyM, andM, slotM, acc);
          } else {
            const cm1 = ((copyM === null) ? null : xaBeA64PeepAlDelCopy(rt, copyM, null));
            const am1 = ((andM === null) ? null : xaBeA64PeepAlDelAnd(rt, andM, null));
            const sm0 = (
              (slotM === null)
                ? null
                : xaBeA64PeepAlDelSlotReg(rt, xaBeA64PeepAlDelSlotOff(off, slotM, null), null)
            );
            const sm1 = ((rt === 29n) ? sm0 : cons(cons(off, rt), sm0));
            return xaBeA64PeepRun(r1, refM, safeSlotMin, hasJtblP, cm1, am1, sm1, cons(ins, acc));
          }
        } else {
          const cm1 = (((rt < 31n) && (!(copyM === null))) ? xaBeA64PeepAlDelCopy(rt, copyM, null) : copyM);
          const am1 = (((rt < 31n) && (!(andM === null))) ? xaBeA64PeepAlDelAnd(rt, andM, null) : andM);
          const sm1 = (((rt < 31n) && (!(slotM === null))) ? xaBeA64PeepAlDelSlotReg(rt, slotM, null) : slotM);
          return xaBeA64PeepRun(r1, refM, safeSlotMin, hasJtblP, cm1, am1, sm1, cons(ins, acc));
        }
      }
      case sym("stur-x"):
      {
        const rt = nth(1n, ins);
        const rn = nth(2n, ins);
        const off = nth(3n, ins);
        if ((!(al_equal(rn, 29n)))) {
          return xaBeA64PeepRun(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, cons(ins, acc));
        } else if (((off < 0n) && (off >= safeSlotMin))) {
          const cached = ((slotM === null) ? null : xaBeA64PeepAlGet(off, slotM));
          if (((rt < 31n) && (!(cached === null)) && (cached === rt))) {
            return xaBeA64PeepRun(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, acc);
          } else {
            const sm0 = ((slotM === null) ? null : xaBeA64PeepAlDelSlotOff(off, slotM, null));
            const sm1 = (((rt < 31n) && (!(rt === 29n))) ? cons(cons(off, rt), sm0) : sm0);
            return xaBeA64PeepRun(r1, refM, safeSlotMin, hasJtblP, copyM, andM, sm1, cons(ins, acc));
          }
        } else {
          return xaBeA64PeepRun(r1, refM, safeSlotMin, hasJtblP, copyM, andM, null, cons(ins, acc));
        }
      }
      case sym("cmn-i"):
      case sym("cmp-r"):
      case sym("cmp-sp"):
      case sym("tst-bm"):
      case sym("tst-bm0"):
      case sym("tst-r"):
      case sym("fcmp-d"):
      case sym("fcmp-s"):
      case sym("bcond-far"):
      case sym("cbz-far"):
      case sym("cbnz-far"):
      case sym("tbz-far"):
      case sym("tbnz-far"):
      case sym("ldr-d"):
      case sym("ldur-d"):
      case sym("ldr-s"):
      case sym("ldur-s"):
      case sym("ldr-q"):
      case sym("ldur-q"):
      case sym("ldr-rd"):
      case sym("ldr-rs"):
      case sym("ldr-rq"):
      case sym("fadd-d"):
      case sym("fsub-d"):
      case sym("fmul-d"):
      case sym("fdiv-d"):
      case sym("fsqrt-d"):
      case sym("fmadd-d"):
      case sym("fmov-dd"):
      case sym("fmov-dx"):
      case sym("scvtf-dx"):
      case sym("fadd-s"):
      case sym("fsub-s"):
      case sym("fmul-s"):
      case sym("fdiv-s"):
      case sym("fsqrt-s"):
      case sym("fmadd-s"):
      case sym("fcvt-ds"):
      case sym("fcvt-sd"):
      case sym("fmov-ss"):
      case sym("fmov-sx"):
      case sym("v-add"):
      case sym("v-mul"):
      case sym("v-mla"):
      case sym("v-cmeq"):
      case sym("v-fadd"):
      case sym("v-fmul"):
      case sym("v-fmla"):
      case sym("v-fcmeq"):
      case sym("v-orr"):
      case sym("v-mov"):
      case sym("v-fcvtl"):
      case sym("v-fcvtl2"):
      case sym("v-sxtl"):
      case sym("v-ushr"):
      case sym("v-usra"):
      case sym("v-addv"):
      case sym("v-sminv"):
      case sym("v-smaxv"):
      case sym("v-addp-d"):
      case sym("v-faddp-d"):
      case sym("v-dup-gpr"):
      case sym("v-dup-elt"):
      case sym("v-dup-s"):
      case sym("v-dup-d"):
      case sym("v-movi0"):
      {
        return xaBeA64PeepRun(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, cons(ins, acc));
      }
      case sym("str-x"):
      case sym("str-w"):
      case sym("stur-w"):
      case sym("str-h"):
      case sym("stur-h"):
      case sym("str-b"):
      case sym("stur-b"):
      case sym("str-d"):
      case sym("stur-d"):
      case sym("str-s"):
      case sym("stur-s"):
      case sym("str-q"):
      case sym("stur-q"):
      {
        if ((!(al_equal(nth(2n, ins), 29n)))) {
          return xaBeA64PeepRun(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, cons(ins, acc));
        } else {
          return xaBeA64PeepRun(r1, refM, safeSlotMin, hasJtblP, copyM, andM, null, cons(ins, acc));
        }
      }
      case sym("str-rx"):
      case sym("str-rw"):
      case sym("str-rh"):
      case sym("str-rb"):
      case sym("str-rd"):
      case sym("str-rs"):
      case sym("str-rq"):
      {
        if ((al_equal(nth(2n, ins), 29n) || al_equal(nth(3n, ins), 29n))) {
          return xaBeA64PeepRun(r1, refM, safeSlotMin, hasJtblP, copyM, andM, null, cons(ins, acc));
        } else {
          return xaBeA64PeepRun(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, cons(ins, acc));
        }
      }
      case sym("stp-off"):
      {
        return xaBeA64PeepRun(r1, refM, safeSlotMin, hasJtblP, copyM, andM, null, cons(ins, acc));
      }
      case sym("movz"):
      case sym("movn"):
      case sym("movk"):
      case sym("add-i12"):
      case sym("sub-i12"):
      case sym("adds-i"):
      case sym("subs-i"):
      case sym("add-r"):
      case sym("sub-r"):
      case sym("adds-r"):
      case sym("subs-r"):
      case sym("add-r-lsl"):
      case sym("sub-r-lsl"):
      case sym("add-r-lsr"):
      case sym("add-r-asr"):
      case sym("mul"):
      case sym("smulh"):
      case sym("umulh"):
      case sym("sdiv"):
      case sym("udiv"):
      case sym("madd"):
      case sym("msub"):
      case sym("and-r"):
      case sym("orr-r"):
      case sym("eor-r"):
      case sym("orn-r"):
      case sym("orr-bm"):
      case sym("orr-bm0"):
      case sym("eor-bm"):
      case sym("eor-bm0"):
      case sym("lsl-v"):
      case sym("lsr-v"):
      case sym("asr-v"):
      case sym("ubfm"):
      case sym("sbfm"):
      case sym("extr"):
      case sym("rorv"):
      case sym("rbit"):
      case sym("clz"):
      case sym("rev"):
      case sym("rev32"):
      case sym("rev16"):
      case sym("cset"):
      case sym("csel"):
      case sym("adr-lbl"):
      case sym("fmov-xd"):
      case sym("fmov-xs"):
      case sym("fcvtzs-xd"):
      case sym("v-umov-b"):
      case sym("v-umov-h"):
      case sym("v-umov-s"):
      case sym("v-umov-d"):
      case sym("v-smov-b"):
      case sym("v-smov-h"):
      case sym("v-smov-s"):
      case sym("ldr-x"):
      case sym("ldr-w"):
      case sym("ldur-w"):
      case sym("ldrsw-x"):
      case sym("ldursw-x"):
      case sym("ldr-h"):
      case sym("ldur-h"):
      case sym("ldrsh-x"):
      case sym("ldursh-x"):
      case sym("ldr-b"):
      case sym("ldur-b"):
      case sym("ldrsb-x"):
      case sym("ldursb-x"):
      case sym("ldr-rx"):
      case sym("ldr-rw"):
      case sym("ldrsw-rx"):
      case sym("ldr-rh"):
      case sym("ldrsh-rx"):
      case sym("ldr-rb"):
      case sym("ldrsb-rx"):
      {
        const d = nth(1n, ins);
        const cm1 = (((d < 31n) && (!(copyM === null))) ? xaBeA64PeepAlDelCopy(d, copyM, null) : copyM);
        const am1 = (((d < 31n) && (!(andM === null))) ? xaBeA64PeepAlDelAnd(d, andM, null) : andM);
        const sm1 = ((((al_eq(op, sym("add-r")) ||
              al_eq(op, sym("sub-r")) ||
              al_eq(op, sym("add-i12")) ||
              al_eq(op, sym("sub-i12"))) &&
            al_equal(nth(2n, ins), 29n)) ||
          (al_eq(op, sym("add-r")) && al_equal(nth(3n, ins), 29n))) ? null : (((d < 31n) && (!(slotM === null))) ? xaBeA64PeepAlDelSlotReg(d, slotM, null) : slotM));
        return xaBeA64PeepRun(r1, refM, safeSlotMin, hasJtblP, cm1, am1, sm1, cons(ins, acc));
      }
      default:
      {
        return xaBeA64PeepRun(r1, refM, safeSlotMin, hasJtblP, null, null, null, cons(ins, acc));
      }
    }
  }
}

export function xaBeA64PeepholeEx(irList: unknown, safeSlotMin: unknown, hasJtblP: unknown): unknown {
  if ((irList === null)) {
    return irList;
  } else {
    const refM = xaBeA64PeepCountRefs(irList, new Map());
    return xaBeA64PeepRun(irList, refM, safeSlotMin, hasJtblP, null, null, null, null);
  }
}

/** Run the O(n) local AArch64 IR peephole optimizer before assembly. */
export function xaBeA64Peephole(irList: unknown): unknown {
  return xaBeA64PeepholeEx(irList, -1000000000n, true);
}

/**
 * Streaming & packed AArch64 assembler (fn-local ltbl, *-far external widening, NOP=0xd503201f)
 * Initialize a streaming per-function packed AArch64 assembler state `(pos gtbl acc rels widx sdefs)`.
 */
export function xaBeA64StreamNew(startPos: unknown, seedGtbl: unknown): unknown {
  return [startPos, ((seedGtbl === null) ? new Map() : seedGtbl), null, null, 0n, null];
}

/** Append `n` AArch64 `NOP` words (`0xd503201f`) for executable alignment padding in packed chunks. */
export function xaBeA64PushNopWords(n: unknown, acc: unknown): unknown {
  if ((n <= 0n)) {
    return acc;
  } else {
    return xaBeA64PushNopWords(al_wrap((n - 1n)), cons(xaPkU32(3573751839n), acc));
  }
}

/** Collect string labels defined inside a single function so inter-function branches can be identified. */
export function xaBeA64FnCollectStrLbls(forms: unknown, tbl: unknown): unknown {
  if ((forms === null)) {
    return tbl;
  } else {
    const f = head(forms);
    if ((pairp(f) && al_eq(head(f), sym("lbl")) && stringp(nth(1n, f)))) {
      return xaBeA64FnCollectStrLbls(tail(forms), mapPut(tbl, nth(1n, f), true));
    } else {
      return xaBeA64FnCollectStrLbls(tail(forms), tbl);
    }
  }
}

/** Pre-widen conditional branches targeting external string labels to `*-far` so chunk linking only needs 26-bit relocs. */
export function xaBeA64FnWidenExtBr(forms: unknown, fnStrLbls: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return reverse(acc);
  } else {
    const f = head(forms);
    const op = head(f);
    const nf = (((al_eq(op, sym("bcond")) || al_eq(op, sym("cbz")) || al_eq(op, sym("cbnz"))) &&
      stringp(nth(2n, f)) &&
      (!(fnStrLbls.has(nth(2n, f))))) ? [
      (() => {
        switch (op) {
          case sym("bcond"):
          {
            return sym("bcond-far");
          }
          case sym("cbz"):
          {
            return sym("cbz-far");
          }
          default:
          {
            return sym("cbnz-far");
          }
        }
      })(),
      nth(1n, f),
      nth(2n, f)
    ] : (((al_eq(op, sym("tbz")) || al_eq(op, sym("tbnz"))) &&
      stringp(nth(3n, f)) &&
      (!(fnStrLbls.has(nth(3n, f))))) ? [(al_eq(op, sym("tbz")) ? sym("tbz-far") : sym("tbnz-far")), nth(1n, f), nth(2n, f), nth(3n, f)] : f));
    return xaBeA64FnWidenExtBr(tail(forms), fnStrLbls, cons(nf, acc));
  }
}

/** Bind numeric labels into function-local `ltbl` and string labels into chunk `fn-gtbl` + export `sdefs`. */
export function xaBeA64FnBindPending(pending: unknown, pos: unknown, vbase: unknown, ltbl: unknown, fnGtbl: unknown, sdefs: unknown): unknown {
  if ((pending === null)) {
    return [ltbl, fnGtbl, sdefs];
  } else {
    const nm = head(pending);
    const vaddr = (vbase + pos);
    if (numberp(nm)) {
      if (ltbl.has(nm)) {
        throw new Error(("Duplicate AArch64 local label: " + String(nm)));
      } else {
        return xaBeA64FnBindPending(tail(pending), pos, vbase, mapPut(ltbl, nm, cons(vaddr, true)), fnGtbl, sdefs);
      }
    } else if (fnGtbl.has(nm)) {
      throw new Error(("Duplicate AArch64 label: " + String(nm)));
    } else {
      return xaBeA64FnBindPending(tail(pending), pos, vbase, ltbl, mapPut(fnGtbl, nm, cons(vaddr, true)), cons(cons(nm, pos), sdefs));
    }
  }
}

/** Compute per-function instruction offsets and bind local/string labels in streaming packed assembly. */
export function xaBeA64FnLayoutLoop(forms: unknown, pos: unknown, vbase: unknown, pending: unknown, ltbl: unknown, fnGtbl: unknown, sdefs: unknown): unknown {
  if ((forms === null)) {
    const bs = xaBeA64FnBindPending(pending, pos, vbase, ltbl, fnGtbl, sdefs);
    return [pos, nth(0n, bs), nth(1n, bs), nth(2n, bs)];
  } else {
    const form = head(forms);
    const op = head(form);
    if (al_eq(op, sym("lbl"))) {
      return xaBeA64FnLayoutLoop(tail(forms), pos, vbase, cons(nth(1n, form), pending), ltbl, fnGtbl, sdefs);
    } else if ((al_eq(op, sym("align8")) || al_eq(op, sym("align16")))) {
      const pad = xaBeA64AlignPad(pos, (al_eq(op, sym("align16")) ? 16n : 8n));
      return xaBeA64FnLayoutLoop(tail(forms), (pos + pad), vbase, pending, ltbl, fnGtbl, sdefs);
    } else if (al_eq(op, sym("zeros"))) {
      const cnt = nth(1n, form);
      const sz = ((cnt > 0n) ? xaBeA64AlignUp(cnt, 4n) : 0n);
      return xaBeA64FnLayoutLoop(tail(forms), (pos + sz), vbase, pending, ltbl, fnGtbl, sdefs);
    } else {
      if ((!((pos & 3n) === 0n))) {
        throw new Error(("Unaligned AArch64 instruction at " + String(pos)));
      } else {
        const sz = (
          (al_eq(op, sym("adr-lbl")) ||
            al_eq(op, sym("bcond-far")) ||
            al_eq(op, sym("cbz-far")) ||
            al_eq(op, sym("cbnz-far")) ||
            al_eq(op, sym("tbz-far")) ||
            al_eq(op, sym("tbnz-far")))
            ? 8n
            : 4n
        );
        const bs = xaBeA64FnBindPending(pending, pos, vbase, ltbl, fnGtbl, sdefs);
        return xaBeA64FnLayoutLoop(tail(forms), (pos + sz), vbase, null, nth(0n, bs), nth(1n, bs), nth(2n, bs));
      }
    }
  }
}

/** Check whether any function-local `tbz`/`tbnz` exceeds ±32 KiB during streaming function layout. */
export function xaBeA64FnHasOobTbzP(forms: unknown, pos: unknown, vbase: unknown, ltbl: unknown, fnGtbl: unknown): unknown {
  if ((forms === null)) {
    return null;
  } else {
    const form = head(forms);
    const op = head(form);
    const sz = (al_eq(op, sym("zeros")) ? ((nth(1n, form) > 0n) ? xaBeA64AlignUp(nth(1n, form), 4n) : 0n) : xaBeA64FormSize(form, pos));
    if (((al_eq(op, sym("tbz")) || al_eq(op, sym("tbnz"))) &&
      al_truthy((() => {
        const lbl = nth(3n, form);
        const tbl = (numberp(lbl) ? ltbl : fnGtbl);
        const delta = (xaBeA64LookupLbl(lbl, tbl, true) - (vbase + pos));
        return (al_bool((delta < -32768n)) || al_bool((delta >= 32768n)));
      })()))) {
      return true;
    } else {
      return xaBeA64FnHasOobTbzP(tail(forms), (pos + sz), vbase, ltbl, fnGtbl);
    }
  }
}

/** Widen out-of-range function-local `bcond`/`cbz`/`cbnz`/`tbz`/`tbnz` to `*-far` in streaming assembly. */
export function xaBeA64FnWidenBcondLoop(forms: unknown, pos: unknown, vbase: unknown, ltbl: unknown, fnGtbl: unknown, changed: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return cons(changed, reverse(acc));
  } else {
    const form = head(forms);
    const op = head(form);
    const sz = (al_eq(op, sym("zeros")) ? ((nth(1n, form) > 0n) ? xaBeA64AlignUp(nth(1n, form), 4n) : 0n) : xaBeA64FormSize(form, pos));
    if ((al_eq(op, sym("bcond")) || al_eq(op, sym("cbz")) || al_eq(op, sym("cbnz")))) {
      const lbl = nth(2n, form);
      const tbl = (numberp(lbl) ? ltbl : fnGtbl);
      const tgt = xaBeA64LookupLbl(lbl, tbl, true);
      const delta = (tgt - (vbase + pos));
      if (((delta < -1048576n) || (delta >= 1048576n))) {
        const farOp = (() => {
          switch (op) {
            case sym("bcond"):
            {
              return sym("bcond-far");
            }
            case sym("cbz"):
            {
              return sym("cbz-far");
            }
            default:
            {
              return sym("cbnz-far");
            }
          }
        })();
        return xaBeA64FnWidenBcondLoop(tail(forms), (pos + sz), vbase, ltbl, fnGtbl, true, cons([farOp, nth(1n, form), lbl], acc));
      } else {
        return xaBeA64FnWidenBcondLoop(tail(forms), (pos + sz), vbase, ltbl, fnGtbl, changed, cons(form, acc));
      }
    } else if ((al_eq(op, sym("tbz")) || al_eq(op, sym("tbnz")))) {
      const lbl = nth(3n, form);
      const tbl = (numberp(lbl) ? ltbl : fnGtbl);
      const tgt = xaBeA64LookupLbl(lbl, tbl, true);
      const delta = (tgt - (vbase + pos));
      if (((delta < -32768n) || (delta >= 32768n))) {
        const farOp = (al_eq(op, sym("tbz")) ? sym("tbz-far") : sym("tbnz-far"));
        return xaBeA64FnWidenBcondLoop(tail(forms), (pos + sz), vbase, ltbl, fnGtbl, true, cons([farOp, nth(1n, form), nth(2n, form), lbl], acc));
      } else {
        return xaBeA64FnWidenBcondLoop(tail(forms), (pos + sz), vbase, ltbl, fnGtbl, changed, cons(form, acc));
      }
    } else {
      return xaBeA64FnWidenBcondLoop(tail(forms), (pos + sz), vbase, ltbl, fnGtbl, changed, cons(form, acc));
    }
  }
}

/** Run per-function layout + branch-widening fixpoint using split local/global label tables. */
export function xaBeA64FnLayoutFixpoint(forms: unknown, startPos: unknown, vbase: unknown, gtbl: unknown, sdefs: unknown): unknown {
  const lay = xaBeA64FnLayoutLoop(forms, startPos, vbase, null, new Map(), gtbl, sdefs);
  const endPos = nth(0n, lay);
  const ltbl = nth(1n, lay);
  const fnGtbl = nth(2n, lay);
  const sdefs1 = nth(3n, lay);
  const span = (endPos - startPos);
  if ((span < 32768n)) {
    return [endPos, ltbl, fnGtbl, sdefs1, forms];
  } else if (((span < 1048576n) && (!(al_truthy(xaBeA64FnHasOobTbzP(forms, startPos, vbase, ltbl, fnGtbl)))))) {
    return [endPos, ltbl, fnGtbl, sdefs1, forms];
  } else {
    const wr = xaBeA64FnWidenBcondLoop(forms, startPos, vbase, ltbl, fnGtbl, null, null);
    if (al_truthy(head(wr))) {
      return xaBeA64FnLayoutFixpoint(tail(wr), startPos, vbase, gtbl, sdefs);
    } else {
      return [endPos, ltbl, fnGtbl, sdefs1, forms];
    }
  }
}

/** Encode a `B`/`BL` immediately when its target is already known, else emit a placeholder + `'b26` relocation. */
export function xaBeA64FnEncRelBr(base: unknown, lbl: unknown, pcVaddr: unknown, ltbl: unknown, gtbl: unknown, widx: unknown, acc: unknown, rels: unknown): unknown {
  const isNum = numberp(lbl);
  const tbl = (al_truthy(isNum) ? ltbl : gtbl);
  if ((al_truthy(isNum) || tbl.has(lbl))) {
    const w = xaBeA64BranchWord(base, lbl, pcVaddr, tbl);
    return cons(cons(xaPkU32(w), acc), rels);
  } else {
    return cons(cons(xaPkU32(0n), acc), cons([sym("b26"), widx, lbl, base], rels));
  }
}

/** Encode one laid-out function into packed 32-bit instruction words plus deferred `'b26`/`'adrp2` relocations. */
export function xaBeA64FnEncodeLoop(forms: unknown, pos: unknown, vbase: unknown, ltbl: unknown, gtbl: unknown, acc: unknown, rels: unknown, widx: unknown): unknown {
  if ((forms === null)) {
    return [acc, rels, widx];
  } else {
    const form = head(forms);
    const op = head(form);
    switch (op) {
      case sym("lbl"):
      {
        return xaBeA64FnEncodeLoop(tail(forms), pos, vbase, ltbl, gtbl, acc, rels, widx);
      }
      case sym("align8"):
      case sym("align16"):
      {
        const pad = xaBeA64AlignPad(pos, (al_eq(op, sym("align16")) ? 16n : 8n));
        const nw = al_div(pad, 4n);
        return xaBeA64FnEncodeLoop(tail(forms), (pos + pad), vbase, ltbl, gtbl, xaBeA64PushNopWords(nw, acc), rels, al_wrap((widx + nw)));
      }
      case sym("zeros"):
      {
        const cnt = nth(1n, form);
        const nw = ((cnt > 0n) ? al_div(xaBeA64AlignUp(cnt, 4n), 4n) : 0n);
        return xaBeA64FnEncodeLoop(tail(forms), (pos + al_wrap((nw * 4n))), vbase, ltbl, gtbl, xaBeA64PushNopWords(nw, acc), rels, al_wrap((widx + nw)));
      }
      case sym("adr-lbl"):
      {
        const albl = nth(2n, form);
        const arel = (
          numberp(albl)
            ? [sym("adrp2-off"), widx, (xaBeA64LookupLbl(albl, ltbl, null) - vbase), nth(1n, form)]
            : [sym("adrp2"), widx, albl, nth(1n, form)]
        );
        return xaBeA64FnEncodeLoop(tail(forms), (pos + 8n), vbase, ltbl, gtbl, cons(xaPkU32(0n), cons(xaPkU32(0n), acc)), cons(arel, rels), al_wrap((widx + 2n)));
      }
      case sym("bcond-far"):
      {
        const cc = nth(1n, form);
        const lbl = nth(2n, form);
        const c = xaBeA64CcCode(cc);
        if ((c >= 14n)) {
          const pr = xaBeA64FnEncRelBr(335544320n, lbl, (vbase + pos), ltbl, gtbl, widx, acc, rels);
          return xaBeA64FnEncodeLoop(tail(forms), (pos + 8n), vbase, ltbl, gtbl, cons(xaPkU32(3573751839n), head(pr)), tail(pr), al_wrap((widx + 2n)));
        } else {
          const inv = xaBeA64CcCode(xaBeA64InvertCc(cc));
          const w0 = xaBeA64U32((1409286144n | (al_wrap((2n << 5n)) | inv)));
          const pr = xaBeA64FnEncRelBr(335544320n, lbl, ((vbase + pos) + 4n), ltbl, gtbl, al_wrap((widx + 1n)), cons(xaPkU32(w0), acc), rels);
          return xaBeA64FnEncodeLoop(tail(forms), (pos + 8n), vbase, ltbl, gtbl, head(pr), tail(pr), al_wrap((widx + 2n)));
        }
      }
      case sym("cbz-far"):
      case sym("cbnz-far"):
      {
        const invBase = (al_eq(op, sym("cbnz-far")) ? 3019898880n : 3036676096n);
        const r = xaBeA64ChkReg31(nth(1n, form), "cbz rt");
        const w0 = xaBeA64U32((invBase | (al_wrap((2n << 5n)) | r)));
        const pr = xaBeA64FnEncRelBr(335544320n, nth(2n, form), ((vbase + pos) + 4n), ltbl, gtbl, al_wrap((widx + 1n)), cons(xaPkU32(w0), acc), rels);
        return xaBeA64FnEncodeLoop(tail(forms), (pos + 8n), vbase, ltbl, gtbl, head(pr), tail(pr), al_wrap((widx + 2n)));
      }
      case sym("tbz-far"):
      case sym("tbnz-far"):
      {
        const invBase = (al_eq(op, sym("tbnz-far")) ? 905969664n : 922746880n);
        const b = xaBeA64ChkU(nth(2n, form), 63n, "tbz bit");
        const b5 = (b >> 5n);
        const b40 = (b & 31n);
        const r = xaBeA64ChkReg31(nth(1n, form), "tbz rt");
        const w0 = xaBeA64U32((invBase | (al_wrap((b5 << 31n)) | (al_wrap((b40 << 19n)) | (al_wrap((2n << 5n)) | r)))));
        const pr = xaBeA64FnEncRelBr(335544320n, nth(3n, form), ((vbase + pos) + 4n), ltbl, gtbl, al_wrap((widx + 1n)), cons(xaPkU32(w0), acc), rels);
        return xaBeA64FnEncodeLoop(tail(forms), (pos + 8n), vbase, ltbl, gtbl, head(pr), tail(pr), al_wrap((widx + 2n)));
      }
      case sym("b"):
      case sym("bl"):
      {
        const base = (al_eq(op, sym("b")) ? 335544320n : 2483027968n);
        const pr = xaBeA64FnEncRelBr(base, nth(1n, form), (vbase + pos), ltbl, gtbl, widx, acc, rels);
        return xaBeA64FnEncodeLoop(tail(forms), (pos + 4n), vbase, ltbl, gtbl, head(pr), tail(pr), al_wrap((widx + 1n)));
      }
      case sym("bcond"):
      case sym("cbz"):
      case sym("cbnz"):
      {
        const lbl = nth(2n, form);
        const tbl = (numberp(lbl) ? ltbl : gtbl);
        const w = xaBeA64InstWord(form, (vbase + pos), tbl);
        return xaBeA64FnEncodeLoop(tail(forms), (pos + 4n), vbase, ltbl, gtbl, cons(xaPkU32(w), acc), rels, al_wrap((widx + 1n)));
      }
      case sym("tbz"):
      case sym("tbnz"):
      {
        const lbl = nth(3n, form);
        const tbl = (numberp(lbl) ? ltbl : gtbl);
        const w = xaBeA64InstWord(form, (vbase + pos), tbl);
        return xaBeA64FnEncodeLoop(tail(forms), (pos + 4n), vbase, ltbl, gtbl, cons(xaPkU32(w), acc), rels, al_wrap((widx + 1n)));
      }
      default:
      {
        const w = xaBeA64InstWord(form, (vbase + pos), null);
        return xaBeA64FnEncodeLoop(tail(forms), (pos + 4n), vbase, ltbl, gtbl, cons(xaPkU32(w), acc), rels, al_wrap((widx + 1n)));
      }
    }
  }
}

/** Assemble one function's IR into a streaming chunk (external branch widening, fixpoint layout, and encoding). */
export function xaBeA64StreamAddFnIr(forms: unknown, vbase: unknown, sst: unknown): unknown {
  const pos = nth(0n, sst);
  const gtbl = nth(1n, sst);
  const acc = nth(2n, sst);
  const rels = nth(3n, sst);
  const widx = nth(4n, sst);
  const sdefs = nth(5n, sst);
  const fnStrLbls = xaBeA64FnCollectStrLbls(forms, new Map());
  const pforms = xaBeA64FnWidenExtBr(forms, fnStrLbls, null);
  const lay = xaBeA64FnLayoutFixpoint(pforms, pos, vbase, gtbl, sdefs);
  const endPos = nth(0n, lay);
  const ltbl = nth(1n, lay);
  const gtbl1 = nth(2n, lay);
  const sdefs1 = nth(3n, lay);
  const wforms = nth(4n, lay);
  const enc = xaBeA64FnEncodeLoop(wforms, pos, vbase, ltbl, gtbl1, acc, rels, widx);
  return [endPos, gtbl1, nth(0n, enc), nth(1n, enc), nth(2n, enc), sdefs1];
}

/** Pad a streaming code chunk to 16-byte alignment with NOPs and pack its words into an `i64-vec`. */
export function xaBeA64StreamFinishChunk(sst: unknown): unknown {
  const cpos0 = nth(0n, sst);
  const acc0 = nth(2n, sst);
  const cpad = xaBeA64AlignPad(cpos0, 16n);
  const nw = al_div(cpad, 4n);
  const cpos = (cpos0 + cpad);
  const acc1 = xaBeA64PushNopWords(nw, acc0);
  const pvec = [...reverse(acc1)];
  const rels = reverse(nth(3n, sst));
  const sdefs = reverse(nth(5n, sst));
  return [cpos, pvec, rels, sdefs];
}

/** Shift a chunk's relative string label offsets by its final virtual base address into the global symbol table. */
export function xaBeA64ShiftSdefs(sdefs: unknown, cvbase: unknown, gtbl: unknown): unknown {
  if ((sdefs === null)) {
    return gtbl;
  } else {
    const ent = head(sdefs);
    const nm = head(ent);
    const vaddr = (cvbase + tail(ent));
    if (gtbl.has(nm)) {
      throw new Error(("Duplicate AArch64 label: " + String(nm)));
    } else {
      return xaBeA64ShiftSdefs(tail(sdefs), cvbase, mapPut(gtbl, nm, cons(vaddr, true)));
    }
  }
}

/** Place all parallel-compiled packed code chunks contiguously starting at `code-off` and build the global symbol table. */
export function xaBeA64ShiftChunksLoop(chunks: unknown, pos: unknown, vbase: unknown, gtbl: unknown, revPlaced: unknown): unknown {
  if ((chunks === null)) {
    return [pos, gtbl, reverse(revPlaced)];
  } else {
    const ch = head(chunks);
    const cpos = nth(0n, ch);
    const pvec = nth(1n, ch);
    const rels = nth(2n, ch);
    const sdefs = nth(3n, ch);
    const cvbase = (vbase + pos);
    const gtbl1 = xaBeA64ShiftSdefs(sdefs, cvbase, gtbl);
    return xaBeA64ShiftChunksLoop(tail(chunks), (pos + cpos), vbase, gtbl1, cons([pvec, rels, cvbase], revPlaced));
  }
}

/** Resolve a chunk's `'b26`, `'adrp2`, and `'adrp2-off` relocations into `(word-idx, patched-u32)` pairs. */
export function xaBeA64ResolveRelsLoop(rels: unknown, cvbase: unknown, tbl3: unknown, racc: unknown): unknown {
  if ((rels === null)) {
    return [...reverse(racc)];
  } else {
    const rel = head(rels);
    const kind = nth(0n, rel);
    const widx = nth(1n, rel);
    const lbl = nth(2n, rel);
    const extra = nth(3n, rel);
    const pc = (cvbase + al_wrap((widx * 4n)));
    if (al_eq(kind, sym("b26"))) {
      const tgt = xaBeA64LookupLbl(lbl, tbl3, true);
      const w = xaBeA64BranchDeltaWord(extra, (tgt - pc), lbl);
      return xaBeA64ResolveRelsLoop(tail(rels), cvbase, tbl3, cons(xaPkU32(w), cons(widx, racc)));
    } else if (al_eq(kind, sym("adrp2-off"))) {
      const ws = xaBeA64AdrpWordsAddr(extra, (cvbase + lbl), pc);
      return xaBeA64ResolveRelsLoop(tail(rels), cvbase, tbl3, cons(xaPkU32(tail(ws)), cons(al_wrap((widx + 1n)), cons(xaPkU32(head(ws)), cons(widx, racc)))));
    } else {
      const ws = xaBeA64AdrpWords(extra, lbl, pc, tbl3);
      return xaBeA64ResolveRelsLoop(tail(rels), cvbase, tbl3, cons(xaPkU32(tail(ws)), cons(al_wrap((widx + 1n)), cons(xaPkU32(head(ws)), cons(widx, racc)))));
    }
  }
}

/** Attach each placed code chunk's resolved relocation patch vector for streaming ELF emission. */
export function xaBeA64PushResolvedChunks(placed: unknown, tbl3: unknown, acc: unknown): unknown {
  if ((placed === null)) {
    return acc;
  } else {
    const pl = head(placed);
    const pvec = nth(0n, pl);
    const rels = nth(1n, pl);
    const cvbase = nth(2n, pl);
    const acc1 = (
      (al_len(pvec) === 0n)
        ? acc
        : cons([pvec, xaBeA64ResolveRelsLoop(rels, cvbase, tbl3, null)], acc)
    );
    return xaBeA64PushResolvedChunks(tail(placed), tbl3, acc1);
  }
}

/**
 * Link parallel-assembled AArch64 packed code chunks, data forms, and BSS into a 2-segment static ELF64 image;
 * `jit-note-p` adds a third PT_NOTE PHDR carrying the `A64_AIR_JIT_V01` capability note (code then starts at 272).
 */
export function xaBeA64ParMergePackedOpts(codeChunks: unknown, dataForms: unknown, bssSize: unknown, jitNoteP: unknown): unknown {
  const vbase = 4194304n;
  const codeOff = (al_truthy(jitNoteP) ? xaElfAirJitCodeOff() : 176n);
  const sh = xaBeA64ShiftChunksLoop(codeChunks, codeOff, vbase, new Map(), null);
  const codeEnd = nth(0n, sh);
  const tbl1 = nth(1n, sh);
  const placed = nth(2n, sh);
  const dataOff = xaBeA64AlignUp(codeEnd, 65536n);
  const dataVaddr = (vbase + dataOff);
  const dlay = xaBeA64LayoutLoop(dataForms, 0n, dataVaddr, null, tbl1);
  const dataSz = head(dlay);
  const tbl2 = tail(dlay);
  const bssPad = xaBeA64AlignPad(dataSz, 8n);
  const bssVaddr = ((dataVaddr + dataSz) + bssPad);
  const tbl3 = mapPut(tbl2, "xa_bss_base", cons(bssVaddr, null));
  const entry = xaBeA64LookupLbl("_start", tbl3, true);
  const dmemsz = ((dataSz + bssPad) + bssSize);
  const r0 = xaBeA64PushEhdr(entry, (al_truthy(jitNoteP) ? 3n : 2n), null);
  const r1 = xaBeA64PushPhdr(5n, 0n, vbase, codeEnd, codeEnd, 65536n, r0);
  const r2 = xaBeA64PushPhdr(6n, dataOff, dataVaddr, dataSz, dmemsz, 65536n, r1);
  const r2b = (al_truthy(jitNoteP) ? xaPushAirJitNoteRaw(vbase, ("A64_AIR_" + "JIT_V01"), r2) : r2);
  const r3 = xaBeA64PushResolvedChunks(placed, tbl3, r2b);
  const gap = (dataOff - codeEnd);
  const r4 = xaPushZerosRaw(gap, r3);
  const r5 = xaBeA64EncodeLoop(dataForms, 0n, dataVaddr, tbl3, r4);
  const totBytes = (dataOff + dataSz);
  return cons(totBytes, reverse(r5));
}

/** Link parallel-assembled AArch64 packed code chunks, data forms, and BSS into a plain 2-PHDR static ELF64 image. */
export function xaBeA64ParMergePacked(codeChunks: unknown, dataForms: unknown, bssSize: unknown): unknown {
  return xaBeA64ParMergePackedOpts(codeChunks, dataForms, bssSize, null);
}

/**
 * Single-segment compatibility wrapper (for origin/arm64-style form lists)
 * Translate legacy/origin-style AArch64 mnemonic aliases (`label`, `adr`, `ldr`, `add`, etc.) to internal IR forms.
 */
export function xaBeA64NormRawForm(f: unknown): unknown {
  const op = head(f);
  switch (op) {
    case sym("label"):
    {
      return [sym("lbl"), nth(1n, f)];
    }
    case sym("adr"):
    {
      return [sym("adr-lbl"), nth(1n, f), nth(2n, f)];
    }
    case sym("adr-far"):
    {
      return [sym("adr-lbl"), nth(1n, f), nth(2n, f)];
    }
    case sym("u64-address"):
    {
      return [sym("u64-lbl"), nth(1n, f), nth(2n, f)];
    }
    case sym("cmp"):
    {
      return [sym("cmp-r"), nth(1n, f), nth(2n, f)];
    }
    case sym("add"):
    {
      return [sym("add-r"), nth(1n, f), nth(2n, f), nth(3n, f)];
    }
    case sym("adds"):
    {
      return [sym("adds-r"), nth(1n, f), nth(2n, f), nth(3n, f)];
    }
    case sym("sub"):
    {
      return [sym("sub-r"), nth(1n, f), nth(2n, f), nth(3n, f)];
    }
    case sym("and"):
    {
      return [sym("and-r"), nth(1n, f), nth(2n, f), nth(3n, f)];
    }
    case sym("orr"):
    {
      return [sym("orr-r"), nth(1n, f), nth(2n, f), nth(3n, f)];
    }
    case sym("eor"):
    {
      return [sym("eor-r"), nth(1n, f), nth(2n, f), nth(3n, f)];
    }
    case sym("ldr"):
    {
      return [sym("ldr-x"), nth(1n, f), nth(2n, f), nth(3n, f)];
    }
    case sym("str"):
    {
      return [sym("str-x"), nth(1n, f), nth(2n, f), nth(3n, f)];
    }
    case sym("ldrb"):
    {
      return [sym("ldr-b"), nth(1n, f), nth(2n, f), nth(3n, f)];
    }
    case sym("strb"):
    {
      return [sym("str-b"), nth(1n, f), nth(2n, f), nth(3n, f)];
    }
    case sym("movz"):
    {
      return [sym("movz"), nth(1n, f), nth(2n, f), 0n];
    }
    case sym("movk"):
    {
      return [sym("movk"), nth(1n, f), nth(2n, f), al_div(nth(3n, f), 16n)];
    }
    default:
    {
      return f;
    }
  }
}

/** Normalize a list of legacy raw AArch64 assembly forms. */
export function xaBeA64NormRawForms(fs: unknown, acc: unknown): unknown {
  if ((fs === null)) {
    return reverse(acc);
  } else {
    return xaBeA64NormRawForms(tail(fs), cons(xaBeA64NormRawForm(head(fs)), acc));
  }
}

/** Emit a minimal single-segment (RX) Linux AArch64 ELF64 binary from raw assembly forms (compatibility/tests). */
export function xaBeA64EmitRawElf(forms: unknown): unknown {
  return xaBeA64EmitRawElfNfs(xaBeA64NormRawForms(forms, null));
}

/** Emit the single-segment raw ELF of already-normalized (internal-mnemonic) forms. */
export function xaBeA64EmitRawElfNfs(nfs: unknown): unknown {
  const vbase = 4194304n;
  const codeOff = 120n;
  const cinfo = xaBeA64LayoutCodeFixpoint(nfs, codeOff, vbase);
  const sz = nth(0n, cinfo);
  const lbls = nth(1n, cinfo);
  const wforms = nth(2n, cinfo);
  const entry = xaBeA64LookupLbl("_start", lbls, true);
  const __th_1 = null;
  const __th_2 = xaBeA64PushEhdr(entry, 1n, __th_1);
  const __th_3 = xaBeA64PushPhdr(5n, 0n, vbase, sz, sz, 65536n, __th_2);
  const __th_4 = xaBeA64EncodeLoop(wforms, codeOff, vbase, lbls, __th_3);
  const __th_5 = reverse(__th_4);
  return cons(sz, __th_5);
}

/**
 * Test support for tests/run_air_m5a_selftest.aln: compile the privileged `(air-module ...)` form that heads `forms`
 * (full RA, or the fast RA after a leading `(fast-ra)` form) and emit a raw ELF of the remaining raw driver forms
 * (which define `_start`) followed by the compiled code, which skips the legacy raw-form normalization (its
 * `movz`/`movk` operands are already internal). Raises on a parse or compile error.
 */
export function xaBeA64EmitAirRawElf(forms: unknown): unknown {
  const fastP = al_equal(head(forms), [sym("fast-ra")]);
  const fs = (al_truthy(fastP) ? tail(forms) : forms);
  const pr = xaAirParseMod(head(fs));
  const cr = (
    al_truthy(head(pr))
      ? xaBeA64CompileModOpts(tail(pr), new Map(), xaCmodNew(), fastP, true)
      : xaAirErr(("parse: " + String(tail(pr))))
  );
  if (al_truthy(xaAirErrP(cr))) {
    throw new Error(("xa-be-a64-emit-air-raw-elf: " + String(tail(cr))));
  } else {
    return xaBeA64EmitRawElfNfs(xaAppendFast(xaBeA64NormRawForms(tail(fs), null), xaBeA64NeonCatIrs(nth(0n, tail(cr)), null)));
  }
}

/** Return the 38 caller-saved AArch64 registers (x0..x15, d0..d7, d16..d29) clobbered across calls. */
export function xaBeA64CClobbers(): XaBeA64StrList {
  return [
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
    "x15",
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
  ];
}

/** Identify runtime functions using the variadic `(x0=argc, x1=argv_ptr)` ABI rather than fixed arg regs. */
export function xaBeA64RtVariadicP(rtName: string): boolean {
  return (
    al_equal(rtName, "rt_b_vec") ||
    (
      al_equal(rtName, "rt_b_list") ||
      (
        al_equal(rtName, "rt_b_append") ||
        (
          al_equal(rtName, "rt_b_string_append") ||
          (
            al_equal(rtName, "rt_b_print") ||
            (
              al_equal(rtName, "rt_b_print_err") ||
              (
                al_equal(rtName, "rt_b_funcall") ||
                (
                  al_equal(rtName, "rt_b_apply") ||
                  (
                    al_equal(rtName, "rt_b_error") ||
                    (
                      al_equal(rtName, "rt_b_add") ||
                      (
                        al_equal(rtName, "rt_b_sub") ||
                        (
                          al_equal(rtName, "rt_b_mul") ||
                          (
                            al_equal(rtName, "rt_b_fx_sub_v") ||
                            (
                              al_equal(rtName, "rt_b_xa_jit_sandbox") ||
                              (
                                al_equal(rtName, "rt_b_xa_jit_sandbox_stats") ||
                                al_equal(rtName, "rt_b_xa_jit_sandbox_isolated")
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

/** Whitelist runtime helpers proven not to allocate or trigger GC so call.rt sites need no safepoint. */
export function xaBeA64RtNogcP(rtName: string): boolean {
  return (
    al_equal(rtName, "rt_b_fx_add") ||
    (
      al_equal(rtName, "rt_b_fx_sub") ||
      (
        al_equal(rtName, "rt_b_fx_mul") ||
        (
          al_equal(rtName, "rt_b_fx_div") ||
          (
            al_equal(rtName, "rt_b_fx_mod") ||
            (
              al_equal(rtName, "rt_b_fx_lt") ||
              (
                al_equal(rtName, "rt_b_fx_gt") ||
                (
                  al_equal(rtName, "rt_b_fx_le") ||
                  (
                    al_equal(rtName, "rt_b_fx_ge") ||
                    (
                      al_equal(rtName, "rt_b_fx_eq") ||
                      (
                        al_equal(rtName, "rt_b_fxand") ||
                        (
                          al_equal(rtName, "rt_b_fxor") ||
                          (
                            al_equal(rtName, "rt_b_fxxor") ||
                            (
                              al_equal(rtName, "rt_b_fxshl") ||
                              (
                                al_equal(rtName, "rt_b_fxshr") ||
                                (
                                  al_equal(rtName, "rt_b_fx_sub_v") ||
                                  (
                                    al_equal(rtName, "rt_b_null") ||
                                    (
                                      al_equal(rtName, "rt_b_not") ||
                                      (
                                        al_equal(rtName, "rt_b_pairp") ||
                                        (
                                          al_equal(rtName, "rt_b_symbolp") ||
                                          (
                                            al_equal(rtName, "rt_b_stringp") ||
                                            (
                                              al_equal(rtName, "rt_b_numberp") ||
                                              (
                                                al_equal(rtName, "rt_b_functionp") ||
                                                (
                                                  al_equal(rtName, "rt_b_vecp") ||
                                                  (
                                                    al_equal(rtName, "rt_b_mapp") ||
                                                    (
                                                      al_equal(rtName, "rt_b_pidp") ||
                                                      (
                                                        al_equal(rtName, "rt_b_slicep") ||
                                                        (
                                                          al_equal(rtName, "rt_b_futurep") ||
                                                          (
                                                            al_equal(rtName, "rt_b_f64p") ||
                                                            (
                                                              al_equal(rtName, "rt_b_f64_vecp") ||
                                                              (
                                                                al_equal(rtName, "rt_b_i64_vecp") ||
                                                                (
                                                                  al_equal(rtName, "rt_b_f32_vecp") ||
                                                                  (
                                                                    al_equal(rtName, "rt_b_i32_vecp") ||
                                                                    (
                                                                      al_equal(rtName, "rt_b_u8_vecp") ||
                                                                      (
                                                                        al_equal(rtName, "rt_b_eq") ||
                                                                        (
                                                                          al_equal(rtName, "rt_b_equal") ||
                                                                          (
                                                                            al_equal(rtName, "rt_equal_bool") ||
                                                                            (
                                                                              al_equal(rtName, "rt_cmp") ||
                                                                              (
                                                                                al_equal(rtName, "rt_cmp_i") ||
                                                                                (
                                                                                  al_equal(rtName, "rt_b_len") ||
                                                                                  (
                                                                                    al_equal(rtName, "rt_b_length") ||
                                                                                    (
                                                                                      al_equal(rtName, "rt_b_vec_len") ||
                                                                                      (
                                                                                        al_equal(rtName, "rt_b_string_length") ||
                                                                                        (
                                                                                          al_equal(rtName, "rt_b_slice_len") ||
                                                                                          (
                                                                                            al_equal(rtName, "rt_b_map_len") ||
                                                                                            (
                                                                                              al_equal(rtName, "rt_b_f64_vec_len") ||
                                                                                              (
                                                                                                al_equal(rtName, "rt_b_i64_vec_len") ||
                                                                                                (
                                                                                                  al_equal(rtName, "rt_b_f32_vec_len") ||
                                                                                                  (
                                                                                                    al_equal(rtName, "rt_b_i32_vec_len") ||
                                                                                                    (
                                                                                                      al_equal(rtName, "rt_b_u8_vec_len") ||
                                                                                                      (
                                                                                                        al_equal(rtName, "rt_b_char_code") ||
                                                                                                        (
                                                                                                          al_equal(rtName, "rt_b_char_code_at") ||
                                                                                                          (
                                                                                                            al_equal(rtName, "rt_b_string_eq_at") ||
                                                                                                            (
                                                                                                              al_equal(rtName, "rt_b_string_find") ||
                                                                                                              (
                                                                                                                al_equal(rtName, "rt_b_f64_lt") ||
                                                                                                                (
                                                                                                                  al_equal(rtName, "rt_b_f64_gt") ||
                                                                                                                  (
                                                                                                                    al_equal(rtName, "rt_b_f64_eq") ||
                                                                                                                    (
                                                                                                                      al_equal(rtName, "rt_b_i32_vec_ref") ||
                                                                                                                      (
                                                                                                                        al_equal(rtName, "rt_b_u8_vec_ref") ||
                                                                                                                        (
                                                                                                                          al_equal(rtName, "rt_b_u8_vec_find") ||
                                                                                                                          (
                                                                                                                            al_equal(rtName, "rt_b_u8_vec_sum") ||
                                                                                                                            (
                                                                                                                              al_equal(rtName, "rt_b_slice_ref") ||
                                                                                                                              (
                                                                                                                                al_equal(rtName, "rt_b_slice_eq") ||
                                                                                                                                (
                                                                                                                                  al_equal(rtName, "rt_slice_chk") ||
                                                                                                                                  (
                                                                                                                                    al_equal(rtName, "rt_map_get_str_range") ||
                                                                                                                                    (
                                                                                                                                      al_equal(rtName, "rt_str_range_eq") ||
                                                                                                                                      (
                                                                                                                                        al_equal(rtName, "rt_b_map_has") ||
                                                                                                                                        (
                                                                                                                                          al_equal(rtName, "rt_b_map_get") ||
                                                                                                                                          (
                                                                                                                                            al_equal(rtName, "rt_b_map_get_raw") ||
                                                                                                                                            (
                                                                                                                                              al_equal(rtName, "rt_b_map_has_raw") ||
                                                                                                                                              (
                                                                                                                                                al_equal(rtName, "rt_b_map_get_sym_raw") ||
                                                                                                                                                (
                                                                                                                                                  al_equal(rtName, "rt_b_map_has_sym_raw") ||
                                                                                                                                                  (
                                                                                                                                                    al_equal(rtName, "rt_b_bytes_byte") ||
                                                                                                                                                    (
                                                                                                                                                      al_equal(rtName, "rt_b_bytes_u32_at") ||
                                                                                                                                                      (
                                                                                                                                                        al_equal(rtName, "rt_b_bytes_find_byte") ||
                                                                                                                                                        (
                                                                                                                                                          al_equal(rtName, "rt_b_bytes_skip_ws") ||
                                                                                                                                                          (
                                                                                                                                                            al_equal(rtName, "rt_b_unix_close") ||
                                                                                                                                                            (
                                                                                                                                                              al_equal(rtName, "rt_rem_slot") ||
                                                                                                                                                              (
                                                                                                                                                                al_equal(rtName, "rt_arena_enter") ||
                                                                                                                                                                (
                                                                                                                                                                  al_equal(rtName, "rt_arena_exit_mv") ||
                                                                                                                                                                  (
                                                                                                                                                                    al_equal(rtName, "rt_arena_unwind_to") ||
                                                                                                                                                                    (
                                                                                                                                                                      al_equal(rtName, "rt_arena_unwind_to_depth") ||
                                                                                                                                                                      (
                                                                                                                                                                        al_equal(rtName, "rt_f64_unbox") ||
                                                                                                                                                                        (
                                                                                                                                                                          al_equal(rtName, "rt_val_to_i64") ||
                                                                                                                                                                          (
                                                                                                                                                                            al_equal(rtName, "rt_val_to_raw_i64") ||
                                                                                                                                                                            (
                                                                                                                                                                              al_equal(rtName, "rt_b_recv_stash_take") ||
                                                                                                                                                                              (
                                                                                                                                                                                al_equal(rtName, "rt_b_recv_stash_put") ||
                                                                                                                                                                                (
                                                                                                                                                                                  al_equal(rtName, "rt_b_recv_deadline") ||
                                                                                                                                                                                  (
                                                                                                                                                                                    al_equal(rtName, "rt_b_lt") ||
                                                                                                                                                                                    (
                                                                                                                                                                                      al_equal(rtName, "rt_b_gt") ||
                                                                                                                                                                                      (
                                                                                                                                                                                        al_equal(rtName, "rt_b_le") ||
                                                                                                                                                                                        (
                                                                                                                                                                                          al_equal(rtName, "rt_b_ge") ||
                                                                                                                                                                                          (
                                                                                                                                                                                            al_equal(rtName, "rt_b_num_eq") ||
                                                                                                                                                                                            (
                                                                                                                                                                                              al_equal(rtName, "rt_b_nth") ||
                                                                                                                                                                                              (
                                                                                                                                                                                                al_equal(rtName, "rt_f64_both") ||
                                                                                                                                                                                                (
                                                                                                                                                                                                  al_equal(rtName, "rt_big_cmp_abs") ||
                                                                                                                                                                                                  (
                                                                                                                                                                                                    al_equal(rtName, "rt_el_core") ||
                                                                                                                                                                                                    (
                                                                                                                                                                                                      al_equal(rtName, "rt_ryu_ent_mv") ||
                                                                                                                                                                                                      (al_equal(rtName, "rt_ryu_format") || al_equal(rtName, "rt_sha256_blocks_shani"))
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
    )
  );
}

/** Lookup table for 0- and 1-argument fixed-arity AArch64 runtime helpers (delegates >=2 to -2). */
export function xaBeA64RtFixedArity1(rtName: unknown): unknown {
  if ((al_equal(rtName, "rt_b_make_map") ||
    al_equal(rtName, "rt_b_read_line") ||
    al_equal(rtName, "rt_b_cli_args") ||
    al_equal(rtName, "rt_b_sys_argv") ||
    al_equal(rtName, "rt_b_sys_time_ns") ||
    al_equal(rtName, "rt_b_sys_getcwd") ||
    al_equal(rtName, "rt_b_self") ||
    al_equal(rtName, "rt_b_recv") ||
    al_equal(rtName, "rt_b_recv_stash_take") ||
    al_equal(rtName, "rt_arena_enter") ||
    al_equal(rtName, "rt_arena_exit_mv"))) {
    return 0n;
  } else if ((al_equal(rtName, "rt_b_car") ||
    al_equal(rtName, "rt_b_cdr") ||
    al_equal(rtName, "rt_b_cadr") ||
    al_equal(rtName, "rt_b_cddr") ||
    al_equal(rtName, "rt_b_caar") ||
    al_equal(rtName, "rt_b_cdar") ||
    al_equal(rtName, "rt_b_null") ||
    al_equal(rtName, "rt_b_not") ||
    al_equal(rtName, "rt_b_pairp") ||
    al_equal(rtName, "rt_b_symbolp") ||
    al_equal(rtName, "rt_b_stringp") ||
    al_equal(rtName, "rt_b_numberp") ||
    al_equal(rtName, "rt_b_functionp") ||
    al_equal(rtName, "rt_b_vecp") ||
    al_equal(rtName, "rt_b_mapp") ||
    al_equal(rtName, "rt_b_pidp") ||
    al_equal(rtName, "rt_b_slicep") ||
    al_equal(rtName, "rt_b_futurep") ||
    al_equal(rtName, "rt_b_f64p") ||
    al_equal(rtName, "rt_b_f64_vecp") ||
    al_equal(rtName, "rt_b_i64_vecp") ||
    al_equal(rtName, "rt_b_f32_vecp") ||
    al_equal(rtName, "rt_b_i32_vecp") ||
    al_equal(rtName, "rt_b_u8_vecp") ||
    al_equal(rtName, "rt_b_len") ||
    al_equal(rtName, "rt_b_length") ||
    al_equal(rtName, "rt_b_vec_len") ||
    al_equal(rtName, "rt_b_string_length") ||
    al_equal(rtName, "rt_b_slice_len") ||
    al_equal(rtName, "rt_b_map_len") ||
    al_equal(rtName, "rt_b_map_keys") ||
    al_equal(rtName, "rt_b_map_from_pairs") ||
    al_equal(rtName, "rt_b_reverse") ||
    al_equal(rtName, "rt_b_str") ||
    al_equal(rtName, "rt_b_sym") ||
    al_equal(rtName, "rt_b_int") ||
    al_equal(rtName, "rt_b_char_code") ||
    al_equal(rtName, "rt_b_string_downcase") ||
    al_equal(rtName, "rt_b_string_to_symbol") ||
    al_equal(rtName, "rt_b_symbol_to_string") ||
    al_equal(rtName, "rt_b_string_to_number") ||
    al_equal(rtName, "rt_b_number_to_string") ||
    al_equal(rtName, "rt_b_f64") ||
    al_equal(rtName, "rt_b_f64_to_int") ||
    al_equal(rtName, "rt_b_f64_to_str") ||
    al_equal(rtName, "rt_f64_to_str_raw") ||
    al_equal(rtName, "rt_b_f64_sqrt") ||
    al_equal(rtName, "rt_b_format_sexp") ||
    al_equal(rtName, "rt_b_format_program") ||
    al_equal(rtName, "rt_b_parse_lisp") ||
    al_equal(rtName, "rt_b_sha256") ||
    al_equal(rtName, "rt_b_read_file") ||
    al_equal(rtName, "rt_b_mmap_file") ||
    al_equal(rtName, "rt_b_write_stdout") ||
    al_equal(rtName, "rt_b_sys_stat") ||
    al_equal(rtName, "rt_b_sys_lstat") ||
    al_equal(rtName, "rt_b_sys_readlink") ||
    al_equal(rtName, "rt_b_sys_mkdir") ||
    al_equal(rtName, "rt_b_sys_unlink") ||
    al_equal(rtName, "rt_b_sys_readdir") ||
    al_equal(rtName, "rt_b_xa_try") ||
    al_equal(rtName, "rt_b_force") ||
    al_equal(rtName, "rt_b_future") ||
    al_equal(rtName, "rt_b_par_run") ||
    al_equal(rtName, "rt_b_monitor") ||
    al_equal(rtName, "rt_b_recv_timeout") ||
    al_equal(rtName, "rt_b_recv_deadline") ||
    al_equal(rtName, "rt_b_recv_mbox_raw") ||
    al_equal(rtName, "rt_b_recv_stash_put") ||
    al_equal(rtName, "rt_b_unix_listen") ||
    al_equal(rtName, "rt_b_unix_accept") ||
    al_equal(rtName, "rt_b_unix_connect") ||
    al_equal(rtName, "rt_b_unix_read_line") ||
    al_equal(rtName, "rt_b_unix_close") ||
    al_equal(rtName, "rt_b_proc_spawn") ||
    al_equal(rtName, "rt_b_proc_read_line") ||
    al_equal(rtName, "rt_b_proc_wait") ||
    al_equal(rtName, "rt_b_bytes_byte") ||
    al_equal(rtName, "rt_b_bytes_u32") ||
    al_equal(rtName, "rt_b_bytes_u64") ||
    al_equal(rtName, "rt_b_bytes_concat") ||
    al_equal(rtName, "rt_b_slice_to_string") ||
    al_equal(rtName, "rt_b_slice_to_symbol") ||
    al_equal(rtName, "rt_b_f64_vec_from_list") ||
    al_equal(rtName, "rt_b_f64_vec_len") ||
    al_equal(rtName, "rt_b_f64_vec_sum") ||
    al_equal(rtName, "rt_b_i64_vec_from_list") ||
    al_equal(rtName, "rt_b_i64_vec_len") ||
    al_equal(rtName, "rt_b_i64_vec_sum") ||
    al_equal(rtName, "rt_b_f32_vec_from_list") ||
    al_equal(rtName, "rt_b_f32_vec_len") ||
    al_equal(rtName, "rt_b_f32_vec_sum") ||
    al_equal(rtName, "rt_b_i32_vec_from_list") ||
    al_equal(rtName, "rt_b_i32_vec_len") ||
    al_equal(rtName, "rt_b_i32_vec_sum") ||
    al_equal(rtName, "rt_b_u8_vec_from_list") ||
    al_equal(rtName, "rt_b_u8_vec_len") ||
    al_equal(rtName, "rt_b_u8_vec_sum") ||
    al_equal(rtName, "rt_alloc") ||
    al_equal(rtName, "rt_neg") ||
    al_equal(rtName, "rt_arena_exit") ||
    al_equal(rtName, "rt_f64_unbox") ||
    al_equal(rtName, "rt_f64_box") ||
    al_equal(rtName, "rt_f64_box_slow") ||
    al_equal(rtName, "rt_val_to_i64") ||
    al_equal(rtName, "rt_val_to_raw_i64") ||
    al_equal(rtName, "rt_i64_to_val") ||
    al_equal(rtName, "rt_u64_to_val") ||
    al_equal(rtName, "rt_fbip_reverse") ||
    al_equal(rtName, "rt_sb_longjmp") ||
    al_equal(rtName, "rt_unwind_return"))) {
    return 1n;
  } else {
    return xaBeA64RtFixedArity2(rtName);
  }
}

/** Lookup table for 2-, 3-, 4-, and 7-argument fixed-arity AArch64 runtime helpers, or -1 if unknown. */
export function xaBeA64RtFixedArity2(rtName: unknown): unknown {
  if ((al_equal(rtName, "rt_b_cons") ||
    al_equal(rtName, "rt_b_eq") ||
    al_equal(rtName, "rt_b_equal") ||
    al_equal(rtName, "rt_b_at") ||
    al_equal(rtName, "rt_b_nth") ||
    al_equal(rtName, "rt_b_elt") ||
    al_equal(rtName, "rt_b_assoc") ||
    al_equal(rtName, "rt_b_member") ||
    al_equal(rtName, "rt_b_vec_ref") ||
    al_equal(rtName, "rt_b_map_get") ||
    al_equal(rtName, "rt_b_map_has") ||
    al_equal(rtName, "rt_b_map_del") ||
    al_equal(rtName, "rt_b_map_get_raw") ||
    al_equal(rtName, "rt_b_map_has_raw") ||
    al_equal(rtName, "rt_b_map_get_sym_raw") ||
    al_equal(rtName, "rt_b_map_has_sym_raw") ||
    al_equal(rtName, "rt_b_map_merge") ||
    al_equal(rtName, "rt_b_char_code_at") ||
    al_equal(rtName, "rt_b_string_ref") ||
    al_equal(rtName, "rt_b_string_join") ||
    al_equal(rtName, "rt_b_write_file") ||
    al_equal(rtName, "rt_b_append_file") ||
    al_equal(rtName, "rt_b_write_elf_raw") ||
    al_equal(rtName, "rt_b_make_pid") ||
    al_equal(rtName, "rt_b_spawn") ||
    al_equal(rtName, "rt_b_send") ||
    al_equal(rtName, "rt_b_node_listen") ||
    al_equal(rtName, "rt_b_pmap") ||
    al_equal(rtName, "rt_b_pmap_vec") ||
    al_equal(rtName, "rt_b_sys_rename") ||
    al_equal(rtName, "rt_b_sys_exec") ||
    al_equal(rtName, "rt_b_proc_write") ||
    al_equal(rtName, "rt_b_unix_write") ||
    al_equal(rtName, "rt_b_slice_ref") ||
    al_equal(rtName, "rt_b_slice_eq") ||
    al_equal(rtName, "rt_b_hmac_sha256") ||
    al_equal(rtName, "rt_b_bytes_u32_at") ||
    al_equal(rtName, "rt_b_bytes_u64_at") ||
    al_equal(rtName, "rt_b_bytes_i64_at") ||
    al_equal(rtName, "rt_b_bytes_skip_ws") ||
    al_equal(rtName, "rt_b_bytes_scan_atom") ||
    al_equal(rtName, "rt_b_fx_add") ||
    al_equal(rtName, "rt_b_fx_sub") ||
    al_equal(rtName, "rt_b_fx_mul") ||
    al_equal(rtName, "rt_b_fx_div") ||
    al_equal(rtName, "rt_b_fx_mod") ||
    al_equal(rtName, "rt_b_fx_lt") ||
    al_equal(rtName, "rt_b_fx_gt") ||
    al_equal(rtName, "rt_b_fx_le") ||
    al_equal(rtName, "rt_b_fx_ge") ||
    al_equal(rtName, "rt_b_fx_eq") ||
    al_equal(rtName, "rt_b_fxand") ||
    al_equal(rtName, "rt_b_fxor") ||
    al_equal(rtName, "rt_b_fxxor") ||
    al_equal(rtName, "rt_b_fxshl") ||
    al_equal(rtName, "rt_b_fxshr") ||
    al_equal(rtName, "rt_b_lt") ||
    al_equal(rtName, "rt_b_gt") ||
    al_equal(rtName, "rt_b_le") ||
    al_equal(rtName, "rt_b_ge") ||
    al_equal(rtName, "rt_b_num_eq") ||
    al_equal(rtName, "rt_b_f64_add") ||
    al_equal(rtName, "rt_b_f64_sub") ||
    al_equal(rtName, "rt_b_f64_mul") ||
    al_equal(rtName, "rt_b_f64_div") ||
    al_equal(rtName, "rt_b_f64_lt") ||
    al_equal(rtName, "rt_b_f64_gt") ||
    al_equal(rtName, "rt_b_f64_eq") ||
    al_equal(rtName, "rt_b_f64_vec_ref") ||
    al_equal(rtName, "rt_b_f64_vec_dot") ||
    al_equal(rtName, "rt_b_f64_vec_add") ||
    al_equal(rtName, "rt_b_f64_vec_mul") ||
    al_equal(rtName, "rt_b_f64_vec_scale") ||
    al_equal(rtName, "rt_b_i64_vec_make") ||
    al_equal(rtName, "rt_b_i64_vec_ref") ||
    al_equal(rtName, "rt_b_f32_vec_make") ||
    al_equal(rtName, "rt_b_f32_vec_ref") ||
    al_equal(rtName, "rt_b_f32_vec_dot") ||
    al_equal(rtName, "rt_b_f32_vec_add") ||
    al_equal(rtName, "rt_b_f32_vec_scale") ||
    al_equal(rtName, "rt_b_i32_vec_make") ||
    al_equal(rtName, "rt_b_i32_vec_ref") ||
    al_equal(rtName, "rt_b_i32_vec_add") ||
    al_equal(rtName, "rt_b_i32_vec_dot") ||
    al_equal(rtName, "rt_b_u8_vec_make") ||
    al_equal(rtName, "rt_b_u8_vec_ref") ||
    al_equal(rtName, "rt_vref_f64s") ||
    al_equal(rtName, "rt_vref_i64s") ||
    al_equal(rtName, "rt_cstr_to_num") ||
    al_equal(rtName, "rt_call_clo_vec") ||
    al_equal(rtName, "rt_add2") ||
    al_equal(rtName, "rt_sub2") ||
    al_equal(rtName, "rt_mul2") ||
    al_equal(rtName, "rt_div2") ||
    al_equal(rtName, "rt_mod2") ||
    al_equal(rtName, "rt_cmp") ||
    al_equal(rtName, "rt_cmp_i") ||
    al_equal(rtName, "rt_equal_bool") ||
    al_equal(rtName, "rt_str_append2") ||
    al_equal(rtName, "rt_rem_slot") ||
    al_equal(rtName, "rt_arena_unwind_to") ||
    al_equal(rtName, "rt_arena_unwind_to_depth"))) {
    return 2n;
  } else if ((al_equal(rtName, "rt_b_vec_set") ||
    al_equal(rtName, "rt_b_map_put") ||
    al_equal(rtName, "rt_b_put") ||
    al_equal(rtName, "rt_b_substring") ||
    al_equal(rtName, "rt_b_string_eq_at") ||
    al_equal(rtName, "rt_b_string_find") ||
    al_equal(rtName, "rt_b_slice") ||
    al_equal(rtName, "rt_b_node_connect") ||
    al_equal(rtName, "rt_b_xa_jit_call") ||
    al_equal(rtName, "rt_b_bytes_patch_u32") ||
    al_equal(rtName, "rt_b_bytes_write_file") ||
    al_equal(rtName, "rt_b_bytes_find_byte") ||
    al_equal(rtName, "rt_b_unix_read_line_bounded") ||
    al_equal(rtName, "rt_b_unix_write_bounded") ||
    al_equal(rtName, "rt_b_f64_vec_axpy") ||
    al_equal(rtName, "rt_b_f64_vec_set") ||
    al_equal(rtName, "rt_b_i64_vec_set") ||
    al_equal(rtName, "rt_b_f32_vec_set") ||
    al_equal(rtName, "rt_b_i32_vec_set") ||
    al_equal(rtName, "rt_b_u8_vec_set") ||
    al_equal(rtName, "rt_b_u8_vec_find") ||
    al_equal(rtName, "rt_call_clo") ||
    al_equal(rtName, "rt_fbip_vec_set") ||
    al_equal(rtName, "rt_fbip_map_put") ||
    al_equal(rtName, "rt_slice_chk") ||
    al_equal(rtName, "rt_str_range_to_str") ||
    al_equal(rtName, "rt_str_range_to_sym") ||
    al_equal(rtName, "rt_ryu_format") ||
    al_equal(rtName, "rt_sha256_blocks_shani"))) {
    return 3n;
  } else if ((al_equal(rtName, "rt_b_pfold") ||
    al_equal(rtName, "rt_alloc_clo") ||
    al_equal(rtName, "rt_map_get_str_range") ||
    al_equal(rtName, "rt_str_range_eq") ||
    al_equal(rtName, "rt_clone_thread"))) {
    return 4n;
  } else if (al_equal(rtName, "rt_jit_invoke_tramp")) {
    return 7n;
  } else {
    return -1n;
  }
}

/** Build the AArch64 runtime ABI descriptor `(name arity variadic-p gc-p clobbers kind)`. */
export function xaBeA64RtAbi(rtName: unknown): unknown {
  const varP = xaBeA64RtVariadicP(rtName);
  const arity = (al_truthy(varP) ? -1n : xaBeA64RtFixedArity1(rtName));
  const gcP = al_bool((!al_truthy(xaBeA64RtNogcP(rtName))));
  const clobs = xaBeA64CClobbers();
  const kind = (al_truthy(varP) ? sym("variadic") : sym("fixed"));
  return [rtName, arity, varP, gcP, clobs, kind];
}

/** Map an AArch64 GPR name (`"x0"`..`"x30"`, `"sp"`) to register number 0..31, or -1. */
export function xaBeA64GprId(rname: unknown): unknown {
  if ((!stringp(rname))) {
    return -1n;
  } else {
    const n = al_len(rname);
    if ((n === 2n)) {
      const c0 = al_at(rname, 0n);
      const c1 = al_at(rname, 1n);
      if (((c0 === 120n) && (c1 >= 48n) && (c1 <= 57n))) {
        return al_wrap((c1 - 48n));
      } else if (((c0 === 115n) && (c1 === 112n))) {
        return 31n;
      } else {
        return -1n;
      }
    } else if (((n === 3n) && (al_at(rname, 0n) === 120n))) {
      const c1 = al_at(rname, 1n);
      const c2 = al_at(rname, 2n);
      if (((c1 === 49n) && (c2 >= 48n) && (c2 <= 57n))) {
        return al_wrap((10n + al_wrap((c2 - 48n))));
      } else if (((c1 === 50n) && (c2 >= 48n) && (c2 <= 57n))) {
        return al_wrap((20n + al_wrap((c2 - 48n))));
      } else if (((c1 === 51n) && (c2 === 48n))) {
        return 30n;
      } else {
        return -1n;
      }
    } else {
      return -1n;
    }
  }
}

/** Map an AArch64 FP/SIMD register name (`"d0"`..`"d31"`) to register number 0..31, or -1. */
export function xaBeA64FprId(rname: unknown): unknown {
  if ((!stringp(rname))) {
    return -1n;
  } else {
    const n = al_len(rname);
    if (((n === 2n) && (al_at(rname, 0n) === 100n))) {
      const c1 = al_at(rname, 1n);
      if (((c1 >= 48n) && (c1 <= 57n))) {
        return al_wrap((c1 - 48n));
      } else {
        return -1n;
      }
    } else if (((n === 3n) && (al_at(rname, 0n) === 100n))) {
      const c1 = al_at(rname, 1n);
      const c2 = al_at(rname, 2n);
      if (((c1 === 49n) && (c2 >= 48n) && (c2 <= 57n))) {
        return al_wrap((10n + al_wrap((c2 - 48n))));
      } else if (((c1 === 50n) && (c2 >= 48n) && (c2 <= 57n))) {
        return al_wrap((20n + al_wrap((c2 - 48n))));
      } else if (((c1 === 51n) && ((c2 === 48n) || (c2 === 49n)))) {
        return al_wrap((30n + al_wrap((c2 - 48n))));
      } else {
        return -1n;
      }
    } else {
      return -1n;
    }
  }
}

/**
 * Frame descriptor (26-element vector, indices 0..25):
 * (vec 'a64-frame counted-p frameless-p n-gc-ra max-stage-slots n-tot
 *      stage-start saved-roots saved-raw-offs saved-rawsave-offs saved-fpsave-offs
 *      raw-off-map tmp0-off tmp1-off tmp2-off tmp3-off total-below vrep-m has-simd live-m
 *      prof-fid prof-off alloca-base alloca-map pos-after-prof xloc-map)
 * Frame accessor: whether the prologue writes a GC-scanned slot count at `[x29 - 8]`.
 */
export function xaBeA64FrCountedP(fr: unknown): unknown {
  return al_at(fr, 1n);
}

/** Frame accessor: whether the leaf function omits `stp x29, x30` and stack frame allocation. */
export function xaBeA64FrFramelessP(fr: unknown): unknown {
  return al_at(fr, 2n);
}

/** Frame accessor: number of RA-allocated GC spill slots plus saved callee-root slots. */
export function xaBeA64FrNGcRa(fr: unknown): unknown {
  return al_at(fr, 3n);
}

/** Frame accessor: peak GC-rooted staging slots needed for variadic/closure calls, closures, or arena exits. */
export function xaBeA64FrMaxStage(fr: unknown): unknown {
  return al_at(fr, 4n);
}

/** Frame accessor: total GC-scanned slots below `[x29 - 8]`, padded so `(1 + n-tot)` is even for 16B alignment. */
export function xaBeA64FrNTot(fr: unknown): unknown {
  return al_at(fr, 5n);
}

/** Frame accessor: starting GC-slot index of the reusable call/closure staging area. */
export function xaBeA64FrStageStart(fr: unknown): unknown {
  return al_at(fr, 6n);
}

/** Frame accessor: callee-saved GC-root GPR names (`x19..x22`) preserved by this function. */
export function xaBeA64FrSavedRoots(fr: unknown): unknown {
  return al_at(fr, 7n);
}

/** Frame accessor: `(reg . fp-off)` save offsets for callee-saved root GPRs in uncounted frames. */
export function xaBeA64FrSavedRawOffs(fr: unknown): unknown {
  return al_at(fr, 8n);
}

/** Frame accessor: `(reg . fp-off)` save offsets for raw callee-saved GPRs (`x23..x25`). */
export function xaBeA64FrSavedRawsave(fr: unknown): unknown {
  return al_at(fr, 9n);
}

/** Frame accessor: `(reg . fp-off)` save offsets for callee-saved FP registers (`d8..d15`). */
export function xaBeA64FrSavedFpsave(fr: unknown): unknown {
  return al_at(fr, 10n);
}

/** Frame accessor: map from RA raw/SIMD spill slot index to negative `x29` byte offset. */
export function xaBeA64FrRawMap(fr: unknown): unknown {
  return al_at(fr, 11n);
}

/** Frame accessor: negative `x29` offset of 16B-aligned backend scratch slot tmp0. */
export function xaBeA64FrTmp0(fr: unknown): unknown {
  return al_at(fr, 12n);
}

/** Frame accessor: negative `x29` offset of 16B-aligned backend scratch slot tmp1. */
export function xaBeA64FrTmp1(fr: unknown): unknown {
  return al_at(fr, 13n);
}

/** Frame accessor: negative `x29` offset of 16B-aligned backend scratch slot tmp2. */
export function xaBeA64FrTmp2(fr: unknown): unknown {
  return al_at(fr, 14n);
}

/** Frame accessor: negative `x29` offset of 16B-aligned backend scratch slot tmp3. */
export function xaBeA64FrTmp3(fr: unknown): unknown {
  return al_at(fr, 15n);
}

/** Frame accessor: total 16B-aligned bytes subtracted from `sp` below saved `(x29, x30)`. */
export function xaBeA64FrTotBelow(fr: unknown): unknown {
  return al_at(fr, 16n);
}

/** Frame accessor: map from vreg id to normalized representation (`"val"`, `"f64"`, `"simd"`, etc.). */
export function xaBeA64FrVrepM(fr: unknown): unknown {
  return al_at(fr, 17n);
}

/** Frame accessor: whether any vreg uses 128-bit SIMD, forcing 16-byte Q-register saves/moves. */
export function xaBeA64FrHasSimd(fr: unknown): unknown {
  return al_at(fr, 18n);
}

/** Frame accessor: lookup set of live vreg ids used to elide stores to dead parameters/destinations. */
export function xaBeA64FrLiveM(fr: unknown): unknown {
  return al_at(fr, 19n);
}

/** Frame accessor: profiler function id from `(prof-fid N)`, or nil when unprofiled. */
export function xaBeA64FrProfFid(fr: unknown): unknown {
  return al_at(fr, 20n);
}

/** Frame accessor: negative `x29` offset of the 8-byte `CNTVCT_EL0` entry timestamp slot. */
export function xaBeA64FrProfOff(fr: unknown): unknown {
  return al_at(fr, 21n);
}

/** Frame accessor: lowest negative `x29` offset anchoring `l.alloca` raw stack buffers. */
export function xaBeA64FrAllocaBase(fr: unknown): unknown {
  return al_at(fr, 22n);
}

/** Frame accessor: map from `l.alloca` destination vreg name to offset relative to `alloca-base`. */
export function xaBeA64FrAllocaMap(fr: unknown): unknown {
  return al_at(fr, 23n);
}

/** Frame accessor: byte offset below `x29` immediately after spills and optional profiler slot. */
export function xaBeA64FrPosAfterProf(fr: unknown): unknown {
  return al_at(fr, 24n);
}

/** Frame accessor: pre-resolved `vname -> xloc` operand map built once per function. */
export function xaBeA64FrXlocMap(fr: unknown): unknown {
  return al_at(fr, 25n);
}

/** Test whether an AIR attribute list has a truthy flag (bare attribute or `(key val)`). */
export function xaBeA64AttrFlagP(attrs: unknown, key: unknown): unknown {
  const h = xaAirVGetAttr(attrs, key);
  if ((h === null)) {
    return xaAirVHasAttrP(attrs, key);
  } else {
    return al_bool((!(tail(h) === null)));
  }
}

/** Validate that all switch arms have fixnum-sized integer keys and compute their `[min, max]` range. */
export function xaBeA64SwitchJtblScan(arms: unknown, mn: unknown, mx: unknown, n: unknown): unknown {
  if ((arms === null)) {
    return [n, mn, mx];
  } else {
    const key = xaAirVOpArg1(head(arms));
    if (((!numberp(key)) || f64p(key) || (!al_truthy(xaBeA64FixnumFits(key))))) {
      return null;
    } else {
      const nmn = (((mn === null) || (key < mn)) ? key : mn);
      const nmx = (((mx === null) || (key > mx)) ? key : mx);
      return xaBeA64SwitchJtblScan(tail(arms), nmn, nmx, al_wrap((n + 1n)));
    }
  }
}

/**
 * Check if a switch qualifies for dense jump-table dispatch (>=4 integer arms, span <= 256, dense)
 * and return its jump-table metadata.
 */
export function xaBeA64SwitchJtblInfo(args: unknown, valtbl: unknown): unknown {
  if ((!pairp(args))) {
    return null;
  } else {
    const opScrut = head(args);
    const sty = xaAirVOpType(opScrut, valtbl);
    const scrutValP = xaAirVTypeIsP(sty, "val");
    const revRest = reverse(tail(args));
    const defBref = head(revRest);
    const arms = reverse(tail(revRest));
    const sc = xaBeA64SwitchJtblScan(arms, null, null, 0n);
    if ((sc === null)) {
      return null;
    } else {
      const n = nth(0n, sc);
      const mn = nth(1n, sc);
      const mx = nth(2n, sc);
      const span = ((mx - mn) + 1n);
      if (((n >= 4n) && (span > 0n) && (span <= 256n) && (span <= (al_wrap((2n * n)) + 8n)))) {
        return [opScrut, scrutValP, mn, span, arms, defBref];
      } else {
        return null;
      }
    }
  }
}

/** Find the maximum raw spill slot index across allocated vregs and mark which indices are 16B SIMD slots. */
export function xaBeA64ScanRawSlots(vregs: unknown, i: unknown, n: unknown, locMap: unknown, simdM: unknown, maxIdx: unknown): unknown {
  if ((i >= n)) {
    return cons(simdM, maxIdx);
  } else {
    const vr = al_vec_ref(vregs, i);
    const vid = xaAirRaVregId(vr);
    const rep = xaAirRaVregRep(vr);
    const loc = locMap.get(vid);
    if (((!(loc === null)) && al_truthy(xaAirRaRawSlotP(loc)))) {
      const sidx = nth(1n, loc);
      const nmax = ((sidx > maxIdx) ? sidx : maxIdx);
      const nsm = (al_equal(rep, "simd") ? mapPut(simdM, sidx, true) : simdM);
      return xaBeA64ScanRawSlots(vregs, al_wrap((i + 1n)), n, locMap, nsm, nmax);
    } else {
      return xaBeA64ScanRawSlots(vregs, al_wrap((i + 1n)), n, locMap, simdM, maxIdx);
    }
  }
}

/** Detect whether any MIR vreg has `"simd"` representation so FPR moves preserve all 128 bits. */
export function xaBeA64VregsHasSimdP(vregs: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else if (al_equal(xaAirRaVregRep(al_vec_ref(vregs, i)), "simd")) {
    return true;
  } else {
    return xaBeA64VregsHasSimdP(vregs, al_wrap((i + 1n)), n);
  }
}

/** Partition raw spill slot indices 0..max into 16-byte SIMD slots and 8-byte scalar slots. */
export function xaBeA64SplitRawSlots(i: bigint, maxIdx: bigint, simdM: unknown, s16Acc: XaBeA64I64List, s8Acc: XaBeA64I64List): [XaBeA64I64List, XaBeA64I64List] {
  if ((i > maxIdx)) {
    return cons(reverse(s16Acc), reverse(s8Acc));
  } else if (simdM.has(i)) {
    return xaBeA64SplitRawSlots(al_wrap((i + 1n)), maxIdx, simdM, cons(i, s16Acc), s8Acc);
  } else {
    return xaBeA64SplitRawSlots(al_wrap((i + 1n)), maxIdx, simdM, s16Acc, cons(i, s8Acc));
  }
}

/** Assign 16-byte-aligned negative `x29` offsets to SIMD spill slots. */
export function xaBeA64Map16bSlots(slots: XaBeA64I64List, basePos: bigint, m: XaBeA64SlotMap): XaBeA64SlotMap {
  if ((slots === null)) {
    return m;
  } else {
    const npos = al_wrap((basePos + 16n));
    return xaBeA64Map16bSlots(tail(slots), npos, mapPut(m, head(slots), al_wrap((0n - npos))));
  }
}

/** Assign 8-byte negative `x29` offsets to scalar raw spill slots. */
export function xaBeA64Map8bSlots(slots: XaBeA64I64List, basePos: bigint, m: XaBeA64SlotMap): XaBeA64SlotMap {
  if ((slots === null)) {
    return m;
  } else {
    const npos = al_wrap((basePos + 8n));
    return xaBeA64Map8bSlots(tail(slots), npos, mapPut(m, head(slots), al_wrap((0n - npos))));
  }
}

/** Extract callee-saved GC-root register names from RA's `saved-roots` descriptor list. */
export function xaBeA64ExtractRootRegs(savedRoots: unknown, acc: XaBeA64StrList): XaBeA64StrList {
  if ((savedRoots === null)) {
    return reverse(acc);
  } else {
    const it = head(savedRoots);
    const r = (pairp(it) ? tail(it) : it);
    return xaBeA64ExtractRootRegs(tail(savedRoots), cons(r, acc));
  }
}

/** Assign 8-byte negative `x29` save offsets to a list of callee-saved register names. */
export function xaBeA64MapSavedRegs(regs: XaBeA64StrList, basePos: bigint, acc: XaBeA64RegOffList): XaBeA64RegOffList {
  if ((regs === null)) {
    return reverse(acc);
  } else {
    const npos = al_wrap((basePos + 8n));
    return xaBeA64MapSavedRegs(tail(regs), npos, cons(cons(head(regs), al_wrap((0n - npos))), acc));
  }
}

/** Count GPR versus FP/SIMD function parameters. */
export function xaBeA64CountParamsKinds(params: unknown, gcnt: bigint, fcnt: bigint): XaBeA64I64Pair {
  if ((params === null)) {
    return cons(gcnt, fcnt);
  } else {
    const pty = xaAirVParamType(head(params));
    const rk = xaAirRaRepKind(xaAirRaNormRep(((pty === null) ? "val" : pty)));
    if ((al_eq(rk, sym("fp")) || al_eq(rk, sym("simd")))) {
      return xaBeA64CountParamsKinds(tail(params), gcnt, al_wrap((fcnt + 1n)));
    } else {
      return xaBeA64CountParamsKinds(tail(params), al_wrap((gcnt + 1n)), fcnt);
    }
  }
}

/** Count GPR versus FP/SIMD arguments to detect register-ABI overflow (>8 GPR or >8 FPR). */
export function xaBeA64CountArgsKinds(args: unknown, gcnt: bigint, fcnt: bigint, valtbl: unknown): XaBeA64I64Pair {
  if ((args === null)) {
    return cons(gcnt, fcnt);
  } else {
    const oty = xaAirVOpType(head(args), valtbl);
    const rk = xaAirRaRepKind(xaAirRaNormRep(((oty === null) ? "val" : oty)));
    if ((al_eq(rk, sym("fp")) || al_eq(rk, sym("simd")))) {
      return xaBeA64CountArgsKinds(tail(args), gcnt, al_wrap((fcnt + 1n)), valtbl);
    } else {
      return xaBeA64CountArgsKinds(tail(args), al_wrap((gcnt + 1n)), fcnt, valtbl);
    }
  }
}

/** Scan all blocks and terminators to determine if the function makes any call (disqualifying frameless leaves). */
export function xaBeA64FnHasAnyCallP(blks: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else {
    const blk = xaAirVBlkAt(blks, i);
    const insts = xaAirBlkInsts(blk);
    const ni = xaAirVNinsts(insts);
    const term = xaAirBlkTerm(blk);
    const tmOp = ((term === null) ? "" : String(xaAirTermOp(term)));
    if ((al_truthy(xaBeA64InstsHaveCallP(insts, 0n, ni)) ||
      al_equal(tmOp, "tailcall.clo") ||
      al_equal(tmOp, "tailcall.rt") ||
      al_equal(tmOp, "h.catch-ret") ||
      (al_equal(tmOp, "trap") &&
        pairp(xaAirTermArgs(term)) &&
        al_equal(String(xaAirVOpArg1(head(xaAirTermArgs(term)))), "user")))) {
      return true;
    } else {
      return xaBeA64FnHasAnyCallP(blks, al_wrap((i + 1n)), n);
    }
  }
}

/** Check whether a block contains any call, allocation, write barrier, arena, catch, or memset op. */
export function xaBeA64InstsHaveCallP(insts: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else {
    const ins = xaAirVInstAt(insts, i);
    const op = String(xaAirInstOp(ins));
    const args = xaAirInstArgs(ins);
    if ((al_equal(op, "call") ||
      al_equal(op, "call.u") ||
      al_equal(op, "call.clo") ||
      al_equal(op, "call.rt") ||
      al_equal(op, "h.mv.call") ||
      al_equal(op, "l.alloc") ||
      al_equal(op, "l.alloc.fill") ||
      al_equal(op, "l.store.wb") ||
      al_equal(op, "h.arena.enter") ||
      al_equal(op, "h.arena.exit") ||
      al_equal(op, "h.catch.enter") ||
      al_equal(op, "l.memset") ||
      (al_equal(op, "h.clo.new") && (xaListLen(args) > 1n)))) {
      return true;
    } else {
      return xaBeA64InstsHaveCallP(insts, al_wrap((i + 1n)), n);
    }
  }
}

/** Compute peak GC-rooted staging slots required by one instruction across a safepoint. */
export function xaBeA64InstStageNeed(ins: unknown): unknown {
  const op = String(xaAirInstOp(ins));
  const args = xaAirInstArgs(ins);
  const dsts = xaAirInstDsts(ins);
  if ((al_equal(op, "call.clo") || al_equal(op, "h.mv.call"))) {
    return xaBeA64Max2(0n, al_wrap((xaListLen(args) - 1n)));
  } else if (al_equal(op, "call.rt")) {
    const rtName = xaAirVCalleeName(args);
    if ((stringp(rtName) && al_truthy(xaBeA64RtVariadicP(rtName)))) {
      return xaBeA64Max2(0n, al_wrap((xaListLen(args) - 1n)));
    } else {
      return 0n;
    }
  } else if (al_equal(op, "h.arena.exit")) {
    if ((xaListLen(dsts) > 1n)) {
      return xaListLen(args);
    } else {
      return 0n;
    }
  } else if ((al_equal(op, "h.clo.new") && (xaListLen(args) > 1n))) {
    return xaListLen(args);
  } else if (al_equal(op, "l.alloc.fill")) {
    return 1n;
  } else {
    return 0n;
  }
}

/** Compute GC-rooted staging slots required by `tailcall.clo`, variadic `tailcall.rt`, or user `trap`. */
export function xaBeA64TermStageNeed(term: unknown): unknown {
  if ((term === null)) {
    return 0n;
  } else {
    const op = String(xaAirTermOp(term));
    const args = xaAirTermArgs(term);
    if (al_equal(op, "tailcall.clo")) {
      return xaBeA64Max2(0n, al_wrap((xaListLen(args) - 1n)));
    } else if (al_equal(op, "tailcall.rt")) {
      const rtName = xaAirVCalleeName(args);
      if ((stringp(rtName) && al_truthy(xaBeA64RtVariadicP(rtName)))) {
        return xaBeA64Max2(0n, al_wrap((xaListLen(args) - 1n)));
      } else {
        return 0n;
      }
    } else if (al_equal(op, "trap")) {
      if ((pairp(args) && al_equal(String(xaAirVOpArg1(head(args))), "user"))) {
        return xaBeA64Max2(0n, al_wrap((xaListLen(args) - 1n)));
      } else {
        return 0n;
      }
    } else {
      return 0n;
    }
  }
}

/** Compute the maximum staging slot requirement across a block's instructions. */
export function xaBeA64BlkMaxStage(insts: unknown, i: unknown, n: unknown, mx: unknown): unknown {
  if ((i >= n)) {
    return mx;
  } else {
    const need = xaBeA64InstStageNeed(xaAirVInstAt(insts, i));
    return xaBeA64BlkMaxStage(insts, al_wrap((i + 1n)), n, xaBeA64Max2(mx, need));
  }
}

/** Compute the peak GC-rooted staging slot count across all blocks and terminators of a function. */
export function xaBeA64FnMaxStage(blks: unknown, i: unknown, n: unknown, mx: unknown): unknown {
  if ((i >= n)) {
    return mx;
  } else {
    const blk = xaAirVBlkAt(blks, i);
    const insts = xaAirBlkInsts(blk);
    const m1 = xaBeA64BlkMaxStage(insts, 0n, xaAirVNinsts(insts), mx);
    const m2 = xaBeA64TermStageNeed(xaAirBlkTerm(blk));
    return xaBeA64FnMaxStage(blks, al_wrap((i + 1n)), n, xaBeA64Max2(m1, m2));
  }
}

/** Check whether a resolved parallel-copy move list references frame-relative scratch slots. */
export function xaBeA64MovsNeedTmpP(movs: unknown): unknown {
  if ((movs === null)) {
    return null;
  } else if (al_truthy((() => {
    const d = nth(1n, head(movs));
    const s = nth(2n, head(movs));
    return (
      (
        pairp(d) &&
        (
          al_eq(head(d), sym("scratch-slot")) ||
          (
            al_eq(head(d), sym("fp-tmp")) ||
            (
              al_eq(head(d), sym("fp-tmp2")) ||
              (al_eq(head(d), sym("simd-tmp")) || al_eq(head(d), sym("simd-tmp2")))
            )
          )
        )
      ) ||
      (
        pairp(s) &&
        (
          al_eq(head(s), sym("scratch-slot")) ||
          (
            al_eq(head(s), sym("fp-tmp")) ||
            (
              al_eq(head(s), sym("fp-tmp2")) ||
              (al_eq(head(s), sym("simd-tmp")) || al_eq(head(s), sym("simd-tmp2")))
            )
          )
        )
      )
    );
  })())) {
    return true;
  } else {
    return xaBeA64MovsNeedTmpP(tail(movs));
  }
}

/** Check whether any RA parallel copy in the function requires frame scratch slots. */
export function xaBeA64ParcopiesNeedTmpP(pcs: unknown): unknown {
  if ((pcs === null)) {
    return null;
  } else if (al_truthy(xaBeA64MovsNeedTmpP(nth(2n, head(pcs))))) {
    return true;
  } else {
    return xaBeA64ParcopiesNeedTmpP(tail(pcs));
  }
}

/** Detect terminators (>8 GPR / >=2 FP tailcalls, jump-table switches, MV ret) that may need `x29` scratch slots. */
export function xaBeA64TermMayUseTmpP(tm: unknown, valtbl: unknown): unknown {
  if ((tm === null)) {
    return null;
  } else {
    const op = String(xaAirTermOp(tm));
    const args = xaAirTermArgs(tm);
    return al_or(
      (
        (al_equal(op, "tailcall") || al_equal(op, "tailcall.u") || al_equal(op, "tailcall.rt"))
          ? (
            pairp(args)
              ? (() => {
                const kc = xaBeA64CountArgsKinds(tail(args), 0n, 0n, valtbl);
                return (al_bool((head(kc) > 8n)) || al_bool((tail(kc) >= 2n)));
              })()
              : null
          )
          : null
      ),
      () => (
        (
          al_equal(op, "switch") &&
          (
            pairp(args) &&
            (
              al_bool((!(al_eq(xaAirVOpTag(head(args)), sym("var"))))) ||
              al_bool((!(xaBeA64SwitchJtblInfo(args, valtbl) === null)))
            )
          )
        ) ||
        (al_equal(op, "ret") && al_bool((xaListLen(args) > 1n)))
      )
    );
  }
}

/** Check whether any block terminator in a function may require frame scratch slots. */
export function xaBeA64FnUsesTmpP(blks: unknown, i: unknown, n: unknown, valtbl: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else {
    const blk = xaAirVBlkAt(blks, i);
    if (al_truthy(xaBeA64TermMayUseTmpP(xaAirBlkTerm(blk), valtbl))) {
      return true;
    } else {
      return xaBeA64FnUsesTmpP(blks, al_wrap((i + 1n)), n, valtbl);
    }
  }
}

/** Build a lookup set of vreg ids with valid live-interval starts (filtering unused params/defs). */
export function xaBeA64LiveVidsMap(ivs: unknown, m: unknown): unknown {
  if ((ivs === null)) {
    return m;
  } else {
    const iv = head(ivs);
    const s = xaAirRaIvStart(iv);
    return xaBeA64LiveVidsMap(tail(ivs), ((s >= 0n) ? mapPut(m, xaAirRaIvVid(iv), true) : m));
  }
}

/** Single-pass scan for (cons max-stage has-call) over all A64 blocks/instructions */
export function xaBeA64ScanBlkFrame(insts: unknown, i: unknown, n: unknown, mx: unknown, hc: unknown): unknown {
  if ((i >= n)) {
    return cons(mx, hc);
  } else {
    const ins = xaAirVInstAt(insts, i);
    const op = String(xaAirInstOp(ins));
    const c0 = ((al_len(op) > 0n) ? al_at(op, 0n) : 0n);
    if ((c0 === 99n)) {
      const need = (al_equal(op, "call.clo") ? xaBeA64Max2(0n, al_wrap((xaListLen(xaAirInstArgs(ins)) - 1n))) : (al_equal(op, "call.rt") ? (() => {
        const args = xaAirInstArgs(ins);
        const rtName = xaAirVCalleeName(args);
        if ((stringp(rtName) && al_truthy(xaBeA64RtVariadicP(rtName)))) {
          return xaBeA64Max2(0n, al_wrap((xaListLen(args) - 1n)));
        } else {
          return 0n;
        }
      })() : 0n));
      return xaBeA64ScanBlkFrame(insts, al_wrap((i + 1n)), n, xaBeA64Max2(mx, need), true);
    } else if ((c0 === 104n)) {
      if (al_equal(op, "h.mv.call")) {
        const need = xaBeA64Max2(0n, al_wrap((xaListLen(xaAirInstArgs(ins)) - 1n)));
        return xaBeA64ScanBlkFrame(insts, al_wrap((i + 1n)), n, xaBeA64Max2(mx, need), true);
      } else if (al_equal(op, "h.arena.exit")) {
        const need = ((xaListLen(xaAirInstDsts(ins)) > 1n) ? xaListLen(xaAirInstArgs(ins)) : 0n);
        return xaBeA64ScanBlkFrame(insts, al_wrap((i + 1n)), n, xaBeA64Max2(mx, need), true);
      } else if (al_equal(op, "h.clo.new")) {
        const na = xaListLen(xaAirInstArgs(ins));
        if ((na > 1n)) {
          return xaBeA64ScanBlkFrame(insts, al_wrap((i + 1n)), n, xaBeA64Max2(mx, na), true);
        } else {
          return xaBeA64ScanBlkFrame(insts, al_wrap((i + 1n)), n, mx, hc);
        }
      } else if ((al_equal(op, "h.arena.enter") || al_equal(op, "h.catch.enter"))) {
        return xaBeA64ScanBlkFrame(insts, al_wrap((i + 1n)), n, mx, true);
      } else {
        return xaBeA64ScanBlkFrame(insts, al_wrap((i + 1n)), n, mx, hc);
      }
    } else if ((c0 === 108n)) {
      const c2 = ((al_len(op) > 2n) ? al_at(op, 2n) : 0n);
      if ((c2 === 97n)) {
        if (al_equal(op, "l.alloc.fill")) {
          return xaBeA64ScanBlkFrame(insts, al_wrap((i + 1n)), n, xaBeA64Max2(mx, 1n), true);
        } else if (al_equal(op, "l.alloc")) {
          return xaBeA64ScanBlkFrame(insts, al_wrap((i + 1n)), n, mx, true);
        } else {
          return xaBeA64ScanBlkFrame(insts, al_wrap((i + 1n)), n, mx, hc);
        }
      } else if (((c2 === 115n) && al_equal(op, "l.store.wb"))) {
        return xaBeA64ScanBlkFrame(insts, al_wrap((i + 1n)), n, mx, true);
      } else if (((c2 === 109n) && al_equal(op, "l.memset"))) {
        return xaBeA64ScanBlkFrame(insts, al_wrap((i + 1n)), n, mx, true);
      } else {
        return xaBeA64ScanBlkFrame(insts, al_wrap((i + 1n)), n, mx, hc);
      }
    } else {
      return xaBeA64ScanBlkFrame(insts, al_wrap((i + 1n)), n, mx, hc);
    }
  }
}

export function xaBeA64ScanFnFrame(blks: unknown, i: unknown, n: unknown, mx: unknown, hc: unknown): unknown {
  if ((i >= n)) {
    return cons(mx, hc);
  } else {
    const blk = xaAirVBlkAt(blks, i);
    const insts = xaAirBlkInsts(blk);
    const r1 = xaBeA64ScanBlkFrame(insts, 0n, xaAirVNinsts(insts), mx, hc);
    const mx1 = head(r1);
    const hc1 = tail(r1);
    const term = xaAirBlkTerm(blk);
    if ((term === null)) {
      return xaBeA64ScanFnFrame(blks, al_wrap((i + 1n)), n, mx1, hc1);
    } else {
      const tmOp = String(xaAirTermOp(term));
      const c0 = ((al_len(tmOp) > 0n) ? al_at(tmOp, 0n) : 0n);
      if ((c0 === 116n)) {
        const targs = xaAirTermArgs(term);
        const tneed = xaBeA64TermStageNeed(term);
        const thc = (
          al_truthy(hc1)
            ? hc1
            : (
              al_equal(tmOp, "tailcall.clo") ||
              (
                al_equal(tmOp, "tailcall.rt") ||
                (
                  al_equal(tmOp, "trap") &&
                  (pairp(targs) && al_equal(String(xaAirVOpArg1(head(targs))), "user"))
                )
              )
            )
        );
        return xaBeA64ScanFnFrame(blks, al_wrap((i + 1n)), n, xaBeA64Max2(mx1, tneed), thc);
      } else if (((c0 === 104n) && al_equal(tmOp, "h.catch-ret"))) {
        return xaBeA64ScanFnFrame(blks, al_wrap((i + 1n)), n, mx1, true);
      } else {
        return xaBeA64ScanFnFrame(blks, al_wrap((i + 1n)), n, mx1, hc1);
      }
    }
  }
}

/** Pre-resolve every allocated vreg's concrete AArch64 operand into a single `vname -> xloc` map once per function. */
export function xaBeA64BuildXlocMap(vregs: unknown, i: unknown, n: unknown, locMap: unknown, rmap1: unknown, tmp0: unknown, tmp1: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    const vr = al_vec_ref(vregs, i);
    const vid = xaAirRaVregId(vr);
    const loc = locMap.get(vid);
    if ((loc === null)) {
      return xaBeA64BuildXlocMap(vregs, al_wrap((i + 1n)), n, locMap, rmap1, tmp0, tmp1, acc);
    } else {
      const vname = xaAirRaVregName(vr);
      const xloc = (stringp(loc) ? (() => {
        const gid = xaBeA64GprId(loc);
        if ((gid >= 0n)) {
          return cons(sym("gpr"), gid);
        } else {
          const fid = xaBeA64FprId(loc);
          if ((fid >= 0n)) {
            return cons(sym("fpr"), fid);
          } else {
            return null;
          }
        }
      })() : (pairp(loc) ? (() => {
        const tag = head(loc);
        if (al_eq(tag, sym("gc-slot"))) {
          return cons(sym("mem"), al_wrap((-16n - al_wrap((8n * nth(1n, loc))))));
        } else if (al_eq(tag, sym("raw-slot"))) {
          const off = rmap1.get(nth(1n, loc));
          if ((off === null)) {
            return null;
          } else {
            return cons((al_equal(xaAirRaVregRep(vr), "simd") ? sym("mem-simd") : sym("mem")), off);
          }
        } else if (al_eq(tag, sym("simd-slot"))) {
          const off = rmap1.get(nth(1n, loc));
          if ((off === null)) {
            return null;
          } else {
            return cons(sym("mem-simd"), off);
          }
        } else if (al_eq(tag, sym("scratch-slot"))) {
          return cons(sym("mem"), tmp0);
        } else if (al_eq(tag, sym("fp-tmp"))) {
          return cons(sym("mem-16tmp"), tmp0);
        } else if (al_eq(tag, sym("fp-tmp2"))) {
          return cons(sym("mem-16tmp"), tmp1);
        } else if (al_eq(tag, sym("simd-tmp"))) {
          return cons(sym("mem-simd"), tmp0);
        } else if (al_eq(tag, sym("simd-tmp2"))) {
          return cons(sym("mem-simd"), tmp1);
        } else {
          return null;
        }
      })() : null));
      const nacc = ((xloc === null) ? acc : mapPut(acc, vname, xloc));
      return xaBeA64BuildXlocMap(vregs, al_wrap((i + 1n)), n, locMap, rmap1, tmp0, tmp1, nacc);
    }
  }
}

/**
 * Compute the complete 16B-aligned AArch64 stack frame layout: counted GC area, callee-saved
 * roots/raw/FP regs, 16B SIMD + 8B raw spill offsets, tmp0..tmp3, prof slot, and l.alloca area.
 */
export function xaBeA64BuildFrameOpts(airFn: unknown, mfn: unknown, raRes: unknown, vrepM: unknown, forceFrameP: unknown): unknown {
  const blks = xaAirFnBlocks(airFn);
  const nb = xaAirVNblks(blks);
  const vregs = xaAirRaMfnVregs(mfn);
  const nv = al_len(vregs);
  const locMap = xaAirRaResLocMap(raRes);
  const raCounted = xaAirRaResCountedP(raRes);
  const raNgc = xaAirRaResNGcSlots(raRes);
  const fscan = xaBeA64ScanFnFrame(blks, 0n, nb, 0n, null);
  const maxStage = head(fscan);
  const hasCall = tail(fscan);
  const hasSimd = xaBeA64VregsHasSimdP(vregs, 0n, nv);
  const liveM = xaBeA64LiveVidsMap(xaAirRaIvinfoIvs(xaAirRaResIvinfo(raRes)), new Map());
  const savedRoots = xaBeA64ExtractRootRegs(xaAirRaResSavedRoots(raRes), null);
  const savedRawsave = xaAirRaResSavedRawsave(raRes);
  const savedFpsave = xaAirRaResSavedFpsave(raRes);
  const kRoots = xaListLen(savedRoots);
  const effCounted = (al_truthy(raCounted) ? raCounted : al_bool((maxStage > 0n)));
  const effNgcRa = (al_truthy(effCounted) ? (al_truthy(raCounted) ? raNgc : kRoots) : 0n);
  const nTot0 = (al_truthy(effCounted) ? al_wrap((effNgcRa + maxStage)) : 0n);
  const nTot = (
    (al_truthy(effCounted) && (al_mod(al_wrap((1n + nTot0)), 2n) === 1n))
      ? al_wrap((nTot0 + 1n))
      : nTot0
  );
  const stageStart = effNgcRa;
  const rscan = xaBeA64ScanRawSlots(vregs, 0n, nv, locMap, new Map(), -1n);
  const simdM = head(rscan);
  const maxRawIdx = tail(rscan);
  const hasRaw = al_bool((maxRawIdx >= 0n));
  const profH = xaAirVGetAttr(xaAirFnAttrs(airFn), "prof-fid");
  const profFid = (((!(profH === null)) && numberp(tail(profH))) ? tail(profH) : null);
  const allocaScan = xaAirRaScanAllocas(airFn);
  const totalAllocaBytes = head(allocaScan);
  const allocaOffsMap = tail(allocaScan);
  const hasAlloca = al_bool((totalAllocaBytes > 0n));
  const canFramelessBase = (
    al_bool((!al_truthy(forceFrameP))) &&
    (
      al_bool((!al_truthy(effCounted))) &&
      (
        al_bool((!al_truthy(hasCall))) &&
        (
          al_bool((!al_truthy(hasSimd))) &&
          (
            al_bool((savedRoots === null)) &&
            (
              al_bool((savedRawsave === null)) &&
              (
                al_bool((savedFpsave === null)) &&
                (
                  al_bool((!al_truthy(hasRaw))) &&
                  (al_bool((profFid === null)) && al_bool((!al_truthy(hasAlloca))))
                )
              )
            )
          )
        )
      )
    )
  );
  const framelessP = (
    al_truthy(canFramelessBase)
      ? (
        al_bool((!al_truthy(xaBeA64ParcopiesNeedTmpP(xaAirRaResParcopies(raRes))))) &&
        al_bool((!(al_truthy(xaBeA64FnUsesTmpP(blks, 0n, nb, xaAirFnValtbl(airFn))))))
      )
      : null
  );
  const rsplit = (al_truthy(hasRaw) ? xaBeA64SplitRawSlots(0n, maxRawIdx, simdM, null, null) : cons(null, null));
  const s16 = head(rsplit);
  const s8 = tail(rsplit);
  const n16 = xaListLen(s16);
  const n8 = xaListLen(s8);
  const topUsed = al_wrap((8n * al_wrap((1n + nTot))));
  const posAfter16 = (
    (n16 > 0n)
      ? (() => {
        const first16 = xaBeA64AlignUp(topUsed, 16n);
        return al_wrap((first16 + al_wrap((16n * n16))));
      })()
      : topUsed
  );
  const rmap0 = ((n16 > 0n) ? xaBeA64Map16bSlots(s16, xaBeA64AlignUp(topUsed, 16n), new Map()) : new Map());
  const savedRawRegs = (al_truthy(effCounted) ? null : savedRoots);
  const savedRawOffs = xaBeA64MapSavedRegs(savedRawRegs, posAfter16, null);
  const posAfterRr = al_wrap((posAfter16 + al_wrap((8n * xaListLen(savedRawRegs)))));
  const savedRawsaveOffs = xaBeA64MapSavedRegs(savedRawsave, posAfterRr, null);
  const posAfterRs = al_wrap((posAfterRr + al_wrap((8n * xaListLen(savedRawsave)))));
  const savedFpsaveOffs = xaBeA64MapSavedRegs(savedFpsave, posAfterRs, null);
  const posAfterFs = al_wrap((posAfterRs + al_wrap((8n * xaListLen(savedFpsave)))));
  const rmap1 = xaBeA64Map8bSlots(s8, posAfterFs, rmap0);
  const posAfter8 = al_wrap((posAfterFs + al_wrap((8n * n8))));
  const profOff = ((profFid === null) ? 0n : al_wrap((0n - al_wrap((posAfter8 + 8n)))));
  const posAfterProf = ((profFid === null) ? posAfter8 : al_wrap((posAfter8 + 8n)));
  const tmpBase = xaBeA64AlignUp(posAfterProf, 16n);
  const tmp0Off = al_wrap((0n - al_wrap((tmpBase + 16n))));
  const tmp1Off = al_wrap((0n - al_wrap((tmpBase + 32n))));
  const tmp2Off = al_wrap((0n - al_wrap((tmpBase + 48n))));
  const tmp3Off = al_wrap((0n - al_wrap((tmpBase + 64n))));
  const allocaStartPos = xaBeA64AlignUp(al_wrap((tmpBase + 64n)), 16n);
  const allocaEndPos = xaBeA64AlignUp(al_wrap((allocaStartPos + totalAllocaBytes)), 16n);
  const allocaBaseFpOff = (al_truthy(hasAlloca) ? al_wrap((0n - allocaEndPos)) : 0n);
  const totalBelow = (al_truthy(framelessP) ? 0n : (al_truthy(hasAlloca) ? allocaEndPos : xaBeA64AlignUp(al_wrap((tmpBase + 64n)), 16n)));
  const xlocMap = xaBeA64BuildXlocMap(vregs, 0n, nv, locMap, rmap1, tmp0Off, tmp1Off, new Map());
  return [
    sym("a64-frame"),
    effCounted,
    framelessP,
    effNgcRa,
    maxStage,
    nTot,
    stageStart,
    savedRoots,
    savedRawOffs,
    savedRawsaveOffs,
    savedFpsaveOffs,
    rmap1,
    tmp0Off,
    tmp1Off,
    tmp2Off,
    tmp3Off,
    totalBelow,
    vrepM,
    hasSimd,
    liveM,
    profFid,
    profOff,
    allocaBaseFpOff,
    allocaOffsMap,
    posAfterProf,
    xlocMap
  ];
}

/** Build an AArch64 frame descriptor allowing optimistic frameless leaf emission. */
export function xaBeA64BuildFrame(airFn: unknown, mfn: unknown, raRes: unknown, vrepM: unknown): unknown {
  return xaBeA64BuildFrameOpts(airFn, mfn, raRes, vrepM, null);
}

/** Convert an RA location (reg name, gc-slot, raw/simd-slot, scratch/tmp) into a concrete AArch64 operand. */
export function xaBeA64ResolveLocTyped(loc: unknown, simdP: unknown, fr: unknown): unknown {
  if (stringp(loc)) {
    const gid = xaBeA64GprId(loc);
    if ((gid >= 0n)) {
      return cons(sym("gpr"), gid);
    } else {
      const fid = xaBeA64FprId(loc);
      if ((fid >= 0n)) {
        return cons(sym("fpr"), fid);
      } else {
        throw new Error(("Unknown A64 register: " + loc));
      }
    }
  } else if (pairp(loc)) {
    const tag = head(loc);
    if (al_eq(tag, sym("gc-slot"))) {
      return cons(sym("mem"), al_wrap((-16n - al_wrap((8n * nth(1n, loc))))));
    } else if (al_eq(tag, sym("raw-slot"))) {
      const off = xaBeA64FrRawMap(fr).get(nth(1n, loc));
      if ((off === null)) {
        throw new Error(("Missing raw-slot offset: " + String(nth(1n, loc))));
      } else {
        return cons((al_truthy(simdP) ? sym("mem-simd") : sym("mem")), off);
      }
    } else if (al_eq(tag, sym("simd-slot"))) {
      const off = xaBeA64FrRawMap(fr).get(nth(1n, loc));
      if ((off === null)) {
        throw new Error(("Missing simd-slot offset: " + String(nth(1n, loc))));
      } else {
        return cons(sym("mem-simd"), off);
      }
    } else if (al_eq(tag, sym("scratch-slot"))) {
      return cons(sym("mem"), xaBeA64FrTmp0(fr));
    } else if (al_eq(tag, sym("fp-tmp"))) {
      return cons(sym("mem-16tmp"), xaBeA64FrTmp0(fr));
    } else if (al_eq(tag, sym("fp-tmp2"))) {
      return cons(sym("mem-16tmp"), xaBeA64FrTmp1(fr));
    } else if (al_eq(tag, sym("simd-tmp"))) {
      return cons(sym("mem-simd"), xaBeA64FrTmp0(fr));
    } else if (al_eq(tag, sym("simd-tmp2"))) {
      return cons(sym("mem-simd"), xaBeA64FrTmp1(fr));
    } else {
      throw new Error(("Unsupported A64 loc: " + formatSexp(loc)));
    }
  } else {
    throw new Error(("Invalid A64 loc: " + formatSexp(loc)));
  }
}

/** Resolve an RA location to a non-SIMD concrete AArch64 operand. */
export function xaBeA64ResolveLoc(loc: unknown, fr: unknown): unknown {
  return xaBeA64ResolveLocTyped(loc, null, fr);
}

/** Compute the `x29` byte offset for counted GC slot `s`: `-16 - 8*s` (below `[x29 - 8]` slot count). */
export function xaBeA64GcSlotOff(s: unknown): unknown {
  return al_wrap((-16n - al_wrap((8n * s))));
}

/** Compute the `x29` byte offset for reusable GC staging slot `idx`. */
export function xaBeA64StageSlotOff(fr: unknown, idx: unknown): unknown {
  return xaBeA64GcSlotOff(al_wrap((xaBeA64FrStageStart(fr) + idx)));
}

/** Return the lowest `x29` offset of a reverse-staged argv array so `[argv + 8*j]` increases with `j`. */
export function xaBeA64StageArgvOff(fr: unknown, argc: unknown): unknown {
  return xaBeA64GcSlotOff(al_wrap((xaBeA64FrStageStart(fr) + al_wrap((argc - 1n)))));
}

/**
 * State threaded through codegen: (list acc cold-acc cmod)
 * Prepend one AArch64 IR instruction onto the hot code accumulator.
 */
export function xaBeA64Emit(ins: unknown, st: unknown): unknown {
  return cons(cons(ins, head(st)), tail(st));
}

/** Prepend one AArch64 IR instruction onto the out-of-line cold code accumulator. */
export function xaBeA64EmitCold(ins: unknown, st: unknown): unknown {
  const t1 = tail(st);
  return cons(head(st), cons(cons(ins, head(t1)), tail(t1)));
}

/** Allocate a fresh numeric/local code label from `cmod` while preserving codegen accumulators. */
export function xaBeA64NewLbl(pfx: unknown, st: unknown): unknown {
  const t1 = tail(st);
  const lp = xaCmodLabel(pfx, head(tail(t1)));
  return cons(head(lp), cons(head(st), cons(head(t1), cons(tail(lp), null))));
}

/** Allocate a unique parallel-safe static data label carrying the module's object prefix. */
export function xaBeA64NewDataLbl(pfx: unknown, st: unknown): unknown {
  const t1 = tail(st);
  const lp = xaCmodNextId(head(tail(t1)));
  const cm1 = tail(lp);
  return cons(xaObjSym(pfx, head(lp), cm1), cons(head(st), cons(head(t1), cons(cm1, null))));
}

/** Emit a 64-bit immediate load into `reg` directly onto codegen state. */
export function xaBeA64EmitImm64(reg: unknown, val: unknown, st: unknown): unknown {
  return cons(xaBeA64EmitImm64Onto(reg, val, head(st)), tail(st));
}

/** Emit `rd = rn + off` directly onto codegen state. */
export function xaBeA64EmitAddOff(rd: unknown, rn: unknown, off: unknown, tmp: unknown, st: unknown): unknown {
  return cons(xaBeA64EmitAddOffOnto(rd, rn, off, tmp, head(st)), tail(st));
}

/** Emit a typed load from `[rn + off]` directly onto codegen state. */
export function xaBeA64EmitLoadOff(wk: unknown, rt: unknown, rn: unknown, off: unknown, tmpHint: unknown, st: unknown): unknown {
  return cons(xaBeA64EmitLoadOffOnto(wk, rt, rn, off, tmpHint, head(st)), tail(st));
}

/** Emit a typed store to `[rn + off]` directly onto codegen state. */
export function xaBeA64EmitStoreOff(wk: unknown, rt: unknown, rn: unknown, off: unknown, tmpHint: unknown, st: unknown): unknown {
  return cons(xaBeA64EmitStoreOffOnto(wk, rt, rn, off, tmpHint, head(st)), tail(st));
}

/** Emit a logical bitmask operation (immediate or materialized via `tmp`) onto codegen state. */
export function xaBeA64EmitBitm(bmOp: unknown, rrOp: unknown, rd: unknown, rn: unknown, val: unknown, tmp: unknown, st: unknown): unknown {
  return cons(xaBeA64EmitBitmOpOnto(bmOp, rrOp, rd, rn, val, tmp, head(st)), tail(st));
}

/** Extract the GPR number (0..30) from a resolved operand, or -1 if memory/FPR. */
export function xaBeA64OpGprId(xloc: unknown): unknown {
  if ((pairp(xloc) && al_eq(head(xloc), sym("gpr")))) {
    return tail(xloc);
  } else {
    return -1n;
  }
}

/** Extract the FPR/SIMD register number (0..31) from a resolved operand, or -1 if memory/GPR. */
export function xaBeA64OpFprId(xloc: unknown): unknown {
  if ((pairp(xloc) && al_eq(head(xloc), sym("fpr")))) {
    return tail(xloc);
  } else {
    return -1n;
  }
}

/** Return the first candidate register id not in the forbidden list (defaulting to x8). */
export function xaBeA64PickTempLoop(cands: XaBeA64I64List, forbid: XaBeA64I64List): bigint {
  if ((cands === null)) {
    return 8n;
  } else if (al_truthy(xaBeA64InListP(head(cands), forbid))) {
    return xaBeA64PickTempLoop(tail(cands), forbid);
  } else {
    return head(cands);
  }
}

/** Scratch temps from caller-saved x8..x15, x0..x7 (never x16/x17/x18/x26..x31) */
export function xaBeA64PickGprTemp(forbid: XaBeA64I64List): bigint {
  return xaBeA64PickTempLoop([11n, 12n, 13n, 14n, 15n, 8n, 9n, 10n, 0n, 1n, 2n, 3n, 4n, 5n, 6n, 7n], forbid);
}

/** Pick a temporary caller-saved FPR outside the forbidden list (preferring d29..d22, never d30/d31). */
export function xaBeA64PickFprTemp(forbid: XaBeA64I64List): bigint {
  return xaBeA64PickTempLoop([29n, 28n, 27n, 26n, 25n, 24n, 23n, 22n, 0n, 1n, 2n, 3n, 4n, 5n], forbid);
}

/** Load a resolved GPR, `x29`-relative stack slot, or FPR operand into GPR `reg`. */
export function xaBeA64LoadGpr(xloc: unknown, reg: unknown, st: unknown): unknown {
  const tag = head(xloc);
  const val = tail(xloc);
  if (al_eq(tag, sym("gpr"))) {
    if ((val === reg)) {
      return st;
    } else {
      return xaBeA64Emit([sym("mov-rr"), reg, val], st);
    }
  } else if (al_eq(tag, sym("mem"))) {
    return xaBeA64EmitLoadOff(sym("x"), reg, 29n, val, ((reg === 17n) ? 16n : 17n), st);
  } else if (al_eq(tag, sym("fpr"))) {
    return xaBeA64Emit([sym("fmov-xd"), reg, val], st);
  } else {
    return st;
  }
}

/**
 * Store GPR `reg` into a resolved GPR, `x29`-relative stack slot, or FPR, preserving `x16`
 * via a temporary stack push if storing `x17` to a deep frame offset.
 */
export function xaBeA64StoreGpr(xloc: unknown, reg: unknown, st: unknown): unknown {
  const tag = head(xloc);
  const val = tail(xloc);
  if (al_eq(tag, sym("gpr"))) {
    if ((val === reg)) {
      return st;
    } else {
      return xaBeA64Emit([sym("mov-rr"), val, reg], st);
    }
  } else if (al_eq(tag, sym("mem"))) {
    if (((reg === 17n) && (!(al_truthy(xaBeA64OffDirectP(val, 8n)))))) {
      const __th_1 = st;
      const __th_2 = xaBeA64Emit([sym("sub-i"), 31n, 31n, 16n], __th_1);
      const __th_3 = xaBeA64Emit([sym("str-x"), 16n, 31n, 0n], __th_2);
      const __th_4 = xaBeA64EmitAddOff(16n, 29n, val, 16n, __th_3);
      const __th_5 = xaBeA64Emit([sym("str-x"), 17n, 16n, 0n], __th_4);
      const __th_6 = xaBeA64Emit([sym("ldr-x"), 16n, 31n, 0n], __th_5);
      return xaBeA64Emit([sym("add-i"), 31n, 31n, 16n], __th_6);
    } else {
      return xaBeA64EmitStoreOff(sym("x"), reg, 29n, val, ((reg === 17n) ? 16n : 17n), st);
    }
  } else if (al_eq(tag, sym("fpr"))) {
    return xaBeA64Emit([sym("fmov-dx"), val, reg], st);
  } else {
    return st;
  }
}

/** Load a resolved operand into FPR `freg`; FPR->FPR copies keep all 128 bits (`v-mov`) when SIMD is active. */
export function xaBeA64LoadFpr(xloc: unknown, freg: unknown, fr: unknown, st: unknown): unknown {
  const tag = head(xloc);
  const val = tail(xloc);
  if (al_eq(tag, sym("fpr"))) {
    if ((val === freg)) {
      return st;
    } else if (al_truthy(xaBeA64FrHasSimd(fr))) {
      return xaBeA64Emit([sym("v-mov"), freg, val], st);
    } else {
      return xaBeA64Emit([sym("fmov-dd"), freg, val], st);
    }
  } else if (al_eq(tag, sym("mem"))) {
    return xaBeA64EmitLoadOff(sym("d"), freg, 29n, val, 17n, st);
  } else if ((al_eq(tag, sym("mem-simd")) || al_eq(tag, sym("mem-16tmp")))) {
    return xaBeA64EmitLoadOff(sym("q"), freg, 29n, val, 17n, st);
  } else if (al_eq(tag, sym("gpr"))) {
    return xaBeA64Emit([sym("fmov-dx"), freg, val], st);
  } else {
    return st;
  }
}

/** Save an FPR to `[base + off]` using 16B `str-q`/`stur-q` when SIMD is active, else 8B `str-d`/`stur-d`. */
export function xaBeA64FprSaveSt(fr: unknown, base: unknown, off: unknown, freg: unknown, st: unknown): unknown {
  return xaBeA64EmitStoreOff((al_truthy(xaBeA64FrHasSimd(fr)) ? sym("q") : sym("d")), freg, base, off, 17n, st);
}

/** Restore an FPR from `[base + off]` using 16B `ldr-q`/`ldur-q` when SIMD is active, else 8B `ldr-d`/`ldur-d`. */
export function xaBeA64FprRestSt(fr: unknown, freg: unknown, base: unknown, off: unknown, st: unknown): unknown {
  return xaBeA64EmitLoadOff((al_truthy(xaBeA64FrHasSimd(fr)) ? sym("q") : sym("d")), freg, base, off, 17n, st);
}

/** Store FPR `freg` into a resolved destination, preserving full 128-bit lanes when SIMD is active. */
export function xaBeA64StoreFpr(xloc: unknown, freg: unknown, fr: unknown, st: unknown): unknown {
  const tag = head(xloc);
  const val = tail(xloc);
  if (al_eq(tag, sym("fpr"))) {
    if ((val === freg)) {
      return st;
    } else if (al_truthy(xaBeA64FrHasSimd(fr))) {
      return xaBeA64Emit([sym("v-mov"), val, freg], st);
    } else {
      return xaBeA64Emit([sym("fmov-dd"), val, freg], st);
    }
  } else if (al_eq(tag, sym("mem"))) {
    return xaBeA64EmitStoreOff(sym("d"), freg, 29n, val, 17n, st);
  } else if ((al_eq(tag, sym("mem-simd")) || al_eq(tag, sym("mem-16tmp")))) {
    return xaBeA64EmitStoreOff(sym("q"), freg, 29n, val, 17n, st);
  } else if (al_eq(tag, sym("gpr"))) {
    return xaBeA64Emit([sym("fmov-xd"), val, freg], st);
  } else {
    return st;
  }
}

/**
 * Never clobbers x16 (parcopy cycle temp)!
 * Emit a move between any two resolved AArch64 locations (routing mem-to-mem via x17 or q30)
 * while strictly preserving parcopy cycle temporary `x16`.
 */
export function xaBeA64MovXloc(dstXloc: unknown, srcXloc: unknown, fr: unknown, st: unknown): unknown {
  if (al_equal(dstXloc, srcXloc)) {
    return st;
  } else {
    const dt = head(dstXloc);
    const dv = tail(dstXloc);
    const sT = head(srcXloc);
    const sv = tail(srcXloc);
    if (al_eq(dt, sym("gpr"))) {
      return xaBeA64LoadGpr(srcXloc, dv, st);
    } else if (al_eq(sT, sym("gpr"))) {
      return xaBeA64StoreGpr(dstXloc, sv, st);
    } else if (al_eq(dt, sym("fpr"))) {
      return xaBeA64LoadFpr(srcXloc, dv, fr, st);
    } else if (al_eq(sT, sym("fpr"))) {
      return xaBeA64StoreFpr(dstXloc, sv, fr, st);
    } else if (((al_eq(dt, sym("mem-simd")) || al_eq(dt, sym("mem-16tmp"))) &&
      (al_eq(sT, sym("mem-simd")) || al_eq(sT, sym("mem-16tmp"))))) {
      if ((al_truthy(xaBeA64OffDirectP(sv, 16n)) && al_truthy(xaBeA64OffDirectP(dv, 16n)))) {
        const __th_1 = st;
        const __th_2 = xaBeA64EmitLoadOff(sym("q"), 30n, 29n, sv, 17n, __th_1);
        return xaBeA64EmitStoreOff(sym("q"), 30n, 29n, dv, 17n, __th_2);
      } else {
        const __th_1 = st;
        const __th_2 = xaBeA64Emit([sym("sub-i"), 31n, 31n, 16n], __th_1);
        const __th_3 = xaBeA64Emit([sym("str-x"), 16n, 31n, 0n], __th_2);
        const __th_4 = xaBeA64EmitLoadOff(sym("q"), 30n, 29n, sv, 17n, __th_3);
        const __th_5 = xaBeA64EmitStoreOff(sym("q"), 30n, 29n, dv, 17n, __th_4);
        const __th_6 = xaBeA64Emit([sym("ldr-x"), 16n, 31n, 0n], __th_5);
        return xaBeA64Emit([sym("add-i"), 31n, 31n, 16n], __th_6);
      }
    } else {
      const st1 = xaBeA64EmitLoadOff(sym("x"), 17n, 29n, sv, 17n, st);
      if (al_truthy(xaBeA64OffDirectP(dv, 8n))) {
        return xaBeA64EmitStoreOff(sym("x"), 17n, 29n, dv, 17n, st1);
      } else {
        const __th_1 = st1;
        const __th_2 = xaBeA64Emit([sym("sub-i"), 31n, 31n, 16n], __th_1);
        const __th_3 = xaBeA64Emit([sym("str-x"), 16n, 31n, 0n], __th_2);
        const __th_4 = xaBeA64EmitAddOff(16n, 29n, dv, 16n, __th_3);
        const __th_5 = xaBeA64Emit([sym("str-x"), 17n, 16n, 0n], __th_4);
        const __th_6 = xaBeA64Emit([sym("ldr-x"), 16n, 31n, 0n], __th_5);
        return xaBeA64Emit([sym("add-i"), 31n, 31n, 16n], __th_6);
      }
    }
  }
}

/** Lower a cycle-free RA parallel-copy move list into AArch64 instructions. */
export function xaBeA64EmitParcopyMovs(movs: unknown, fr: unknown, st: unknown): unknown {
  if ((movs === null)) {
    return st;
  } else {
    const m = head(movs);
    const dloc = xaBeA64ResolveLoc(nth(1n, m), fr);
    const sloc = xaBeA64ResolveLoc(nth(2n, m), fr);
    return xaBeA64EmitParcopyMovs(tail(movs), fr, xaBeA64MovXloc(dloc, sloc, fr, st));
  }
}

/** Emit an 8B-aligned immutable f64 heap box (header 4312 + bits) in `.data` and load its tag-5 pointer. */
export function xaBeA64EmitStaticF64Box(bits: unknown, reg: unknown, st: unknown): unknown {
  const lp = xaBeA64NewDataLbl("xba_df64_", st);
  const lbl = head(lp);
  const st1 = tail(lp);
  const __th_1 = (() => {
    const __th_1 = nth(2n, st1);
    const __th_2 = xaCmodEmitData([50n], __th_1);
    const __th_3 = xaCmodEmitData([0n, lbl], __th_2);
    const __th_4 = xaCmodEmitData([46n, 4312n], __th_3);
    return xaCmodEmitData([46n, bits], __th_4);
  })();
  const __th_2 = [nth(0n, st1), nth(1n, st1), __th_1];
  const __th_3 = xaBeA64Emit([sym("adr-lbl"), reg, lbl], __th_2);
  return xaBeA64Emit([sym("add-i"), reg, reg, 5n], __th_3);
}

/**
 * Append a raw string .data record: 8-aligned label, the bytes, then 1..8 NULs so it stays NUL-terminated AND ends
 * 8-aligned. Records after it assume an aligned start (a static closure at an odd address tags as 5, "Not callable").
 */
export function xaBeA64EmitRawStrData(lbl: unknown, payload: unknown, cm: unknown): unknown {
  const n = al_len(payload);
  const __th_1 = cm;
  const __th_2 = xaCmodEmitData([50n], __th_1);
  const __th_3 = xaCmodEmitData([0n, lbl], __th_2);
  const __th_4 = xaCmodEmitData([48n, payload], __th_3);
  return xaCmodEmitData([49n, (xaBeA64AlignUp((n + 1n), 8n) - n)], __th_4);
}

/**
 * Self-test helper: a (data "rs" "raw" s) operand of every length n..0, materialized by xa-be-a64-load-const-reg and laid
 * out by the AArch64 data pipeline from an odd offset, must get an 8-aligned label and >= 1 NUL, and end 8-aligned.
 */
export function xaBeA64RawStrAlignOkP(n: unknown): unknown {
  if ((n < 0n)) {
    return true;
  } else {
    const dm = xaSbPut("rs", ["raw", al_sub("0123456789abcdefghijklmnopqrstuvwxyz", 0n, n)], new Map());
    const st = xaBeA64LoadConstReg([sym("imm-data"), "rs"], 0n, null, dm, [null, null, xaCmodNew()]);
    const forms = xaBeA64X86dataToA64Loop(reverse(xaCmodXcmdata(nth(2n, st))), null);
    const lay = xaBeA64LayoutLoop(forms, 3n, 0n, null, new Map());
    const li = nth(1n, forms);
    if ((al_eq(head(li), sym("lbl")) &&
      (xaBeA64LookupLbl(nth(1n, li), tail(lay), null) === 8n) &&
      (head(lay) === (8n + xaBeA64AlignUp((n + 1n), 8n))))) {
      return xaBeA64RawStrAlignOkP((n - 1n));
    } else {
      return null;
    }
  }
}

/**
 * Self-test helper: an xa-rt-data-bclo static closure record, converted and laid out like AArch64 .data from an odd
 * offset, must self-align to 8 (its tagged value is address + 4) and span exactly 40 bytes.
 */
export function xaBeA64BcloAlignOkP(): unknown {
  const lay = xaBeA64LayoutLoop(xaBeA64X86dataToA64Loop(reverse(xaRtDataBclo("c", "f", 1n, null)), null), 3n, 0n, null, new Map());
  return (al_bool((xaBeA64LookupLbl("c", tail(lay), null) === 8n)) && al_bool((head(lay) === 48n)));
}

/** Pack a list of bytes little-endian into 64-bit data words in the module data section. */
export function xaBeA64EmitByteListData(xs: unknown, cm: unknown): unknown {
  if ((xs === null)) {
    return cm;
  } else {
    const b0 = (head(xs) & 255n);
    const r1 = tail(xs);
    const b1 = (pairp(r1) ? (head(r1) & 255n) : 0n);
    const r2 = (pairp(r1) ? tail(r1) : null);
    const b2 = (pairp(r2) ? (head(r2) & 255n) : 0n);
    const r3 = (pairp(r2) ? tail(r2) : null);
    const b3 = (pairp(r3) ? (head(r3) & 255n) : 0n);
    const r4 = (pairp(r3) ? tail(r3) : null);
    const b4 = (pairp(r4) ? (head(r4) & 255n) : 0n);
    const r5 = (pairp(r4) ? tail(r4) : null);
    const b5 = (pairp(r5) ? (head(r5) & 255n) : 0n);
    const r6 = (pairp(r5) ? tail(r5) : null);
    const b6 = (pairp(r6) ? (head(r6) & 255n) : 0n);
    const r7 = (pairp(r6) ? tail(r6) : null);
    const b7 = (pairp(r7) ? (head(r7) & 255n) : 0n);
    const rest = (pairp(r7) ? tail(r7) : null);
    const lo32 = (b0 + ((b1 * 256n) + ((b2 * 65536n) + (b3 * 16777216n))));
    const hi32 = (b4 + ((b5 * 256n) + ((b6 * 65536n) + (b7 * 16777216n))));
    const qw = xaBeA64U64ToI64((lo32 + (hi32 * 4294967296n)));
    return xaBeA64EmitByteListData(rest, xaCmodEmitData([46n, qw], cm));
  }
}

/** Emit a sequence of 64-bit integer words into the module data section. */
export function xaBeA64EmitI64ListData(xs: unknown, cm: unknown): unknown {
  if ((xs === null)) {
    return cm;
  } else {
    return xaBeA64EmitI64ListData(tail(xs), xaCmodEmitData([46n, head(xs)], cm));
  }
}

/** Pack pairs of 32-bit integers little-endian into 64-bit words in the module data section. */
export function xaBeA64EmitI32ListData(xs: unknown, cm: unknown): unknown {
  if ((xs === null)) {
    return cm;
  } else {
    const w0 = al_mod((head(xs) + 4294967296n), 4294967296n);
    const w1 = (pairp(tail(xs)) ? al_mod((head(tail(xs)) + 4294967296n), 4294967296n) : 0n);
    const rest = (pairp(tail(xs)) ? tail(tail(xs)) : null);
    const qw = xaBeA64U64ToI64((w0 + (w1 * 4294967296n)));
    return xaBeA64EmitI32ListData(rest, xaCmodEmitData([46n, qw], cm));
  }
}

/** Load constant operand into GPR `reg` (reg != x17 if cmod load/adr needed) */
export function xaBeA64LoadConstReg(op: unknown, reg: unknown, boxIntP: unknown, dataMap: unknown, st: unknown): unknown {
  const tag = xaAirVOpTag(op);
  const a1 = xaAirVOpArg1(op);
  if (al_eq(tag, sym("imm-nil"))) {
    return xaBeA64Emit([sym("movz"), reg, 7n, 0n], st);
  } else if (al_eq(tag, sym("imm-t"))) {
    const __th_1 = st;
    const __th_2 = xaBeA64Emit([sym("adr-lbl"), reg, "rt_val_t"], __th_1);
    return xaBeA64Emit([sym("ldr-x"), reg, reg, 0n], __th_2);
  } else if (al_eq(tag, sym("imm-i"))) {
    if (al_truthy(boxIntP)) {
      if (al_truthy(xaBeA64FixnumFits(a1))) {
        return xaBeA64EmitImm64(reg, (a1 * 8n), st);
      } else {
        const pair = xaCmodInternBig(numberToString(a1), nth(2n, st));
        const lbl = xaObjSym("xbig_", head(pair), tail(pair));
        const st1 = [nth(0n, st), nth(1n, st), tail(pair)];
        const __th_1 = st1;
        const __th_2 = xaBeA64Emit([sym("adr-lbl"), reg, lbl], __th_1);
        return xaBeA64Emit([sym("ldr-x"), reg, reg, 0n], __th_2);
      }
    } else {
      return xaBeA64EmitImm64(reg, a1, st);
    }
  } else if (al_eq(tag, sym("imm-sym"))) {
    const low = stringDowncase(a1);
    if (al_equal(low, "t")) {
      const __th_1 = st;
      const __th_2 = xaBeA64Emit([sym("adr-lbl"), reg, "rt_val_t"], __th_1);
      return xaBeA64Emit([sym("ldr-x"), reg, reg, 0n], __th_2);
    } else {
      const pair = xaCmodInternSym(low, nth(2n, st));
      const lbl = xaObjSym("xsym_", head(pair), tail(pair));
      const st1 = [nth(0n, st), nth(1n, st), tail(pair)];
      const __th_1 = st1;
      const __th_2 = xaBeA64Emit([sym("adr-lbl"), reg, lbl], __th_1);
      return xaBeA64Emit([sym("ldr-x"), reg, reg, 0n], __th_2);
    }
  } else if (al_eq(tag, sym("imm-str"))) {
    if ((al_len(a1) === 0n)) {
      const __th_1 = st;
      const __th_2 = xaBeA64Emit([sym("adr-lbl"), reg, "rt_val_empty_str"], __th_1);
      return xaBeA64Emit([sym("ldr-x"), reg, reg, 0n], __th_2);
    } else {
      const pair = xaCmodInternStr(a1, nth(2n, st));
      const lbl = xaObjSym("xstr_", head(pair), tail(pair));
      const st1 = [nth(0n, st), nth(1n, st), tail(pair)];
      const __th_1 = st1;
      const __th_2 = xaBeA64Emit([sym("adr-lbl"), reg, lbl], __th_1);
      return xaBeA64Emit([sym("add-i"), reg, reg, 2n], __th_2);
    }
  } else if (al_eq(tag, sym("imm-f"))) {
    const spbits = xaBeA64FloatSpecialBits(a1);
    if ((!(spbits === null))) {
      if (al_truthy(boxIntP)) {
        return xaBeA64EmitStaticF64Box(spbits, reg, st);
      } else {
        return xaBeA64EmitImm64(reg, spbits, st);
      }
    } else if (al_truthy(xaAirHexImmP(a1))) {
      const hbits = xaBeA64ParseHexI64(a1);
      if (al_truthy(boxIntP)) {
        return xaBeA64EmitStaticF64Box(hbits, reg, st);
      } else {
        return xaBeA64EmitImm64(reg, hbits, st);
      }
    } else {
      const bits = xaBeA64F64ToBits(f64(a1));
      if (al_truthy(boxIntP)) {
        return xaBeA64EmitStaticF64Box(bits, reg, st);
      } else {
        return xaBeA64EmitImm64(reg, bits, st);
      }
    }
  } else if (al_eq(tag, sym("imm-data"))) {
    const entry = ((dataMap === null) ? null : dataMap.get(a1));
    if ((entry === null)) {
      return xaBeA64Emit([sym("movz"), reg, 7n, 0n], st);
    } else {
      const kind = nth(0n, entry);
      const payload = nth(1n, entry);
      if (al_equal(kind, "string")) {
        return xaBeA64LoadConstReg([sym("imm-str"), payload], reg, boxIntP, dataMap, st);
      } else if (al_equal(kind, "bytes")) {
        if (stringp(payload)) {
          return xaBeA64LoadConstReg([sym("imm-str"), payload], reg, boxIntP, dataMap, st);
        } else {
          const lp = xaBeA64NewDataLbl("xba_db_", st);
          const lbl = head(lp);
          const st1 = tail(lp);
          const bs = xaBeA64VecToList(payload);
          const n = xaListLen(bs);
          const aligned = xaBeA64AlignUp((17n + n), 8n);
          const hdr = (16n + (aligned * 256n));
          const cm0 = (() => {
            const __th_1 = nth(2n, st1);
            const __th_2 = xaCmodEmitData([50n], __th_1);
            const __th_3 = xaCmodEmitData([0n, lbl], __th_2);
            const __th_4 = xaCmodEmitData([46n, hdr], __th_3);
            const __th_5 = xaCmodEmitData([46n, n], __th_4);
            return xaBeA64EmitByteListData(bs, __th_5);
          })();
          const cm1 = ((al_mod(n, 8n) === 0n) ? xaCmodEmitData([46n, 0n], cm0) : cm0);
          const __th_1 = [nth(0n, st1), nth(1n, st1), cm1];
          const __th_2 = xaBeA64Emit([sym("adr-lbl"), reg, lbl], __th_1);
          return xaBeA64Emit([sym("add-i"), reg, reg, 2n], __th_2);
        }
      } else if (al_equal(kind, "raw")) {
        if (numberp(payload)) {
          return xaBeA64EmitImm64(reg, payload, st);
        } else if (stringp(payload)) {
          const lp = xaBeA64NewDataLbl("xba_dr_", st);
          const lbl = head(lp);
          const st1 = tail(lp);
          const cm1 = xaBeA64EmitRawStrData(lbl, payload, nth(2n, st1));
          return xaBeA64Emit([sym("adr-lbl"), reg, lbl], [nth(0n, st1), nth(1n, st1), cm1]);
        } else if ((pairp(payload) || vecp(payload))) {
          const lp = xaBeA64NewDataLbl("xba_dr_", st);
          const lbl = head(lp);
          const st1 = tail(lp);
          const bs = xaBeA64VecToList(payload);
          const cm1 = xaBeA64EmitByteListData(bs, xaCmodEmitData([0n, lbl], xaCmodEmitData([50n], nth(2n, st1))));
          return xaBeA64Emit([sym("adr-lbl"), reg, lbl], [nth(0n, st1), nth(1n, st1), cm1]);
        } else {
          return xaBeA64Emit([sym("movz"), reg, 0n, 0n], st);
        }
      } else if (al_equal(kind, "symbol")) {
        return xaBeA64LoadConstReg([sym("imm-sym"), String(payload)], reg, boxIntP, dataMap, st);
      } else if (al_equal(kind, "bigint")) {
        const dec = (stringp(payload) ? payload : numberToString(payload));
        const pair = xaCmodInternBig(dec, nth(2n, st));
        const lbl = xaObjSym("xbig_", head(pair), tail(pair));
        const st1 = [nth(0n, st), nth(1n, st), tail(pair)];
        const __th_1 = st1;
        const __th_2 = xaBeA64Emit([sym("adr-lbl"), reg, lbl], __th_1);
        return xaBeA64Emit([sym("ldr-x"), reg, reg, 0n], __th_2);
      } else if (al_equal(kind, "f64")) {
        const s = (f64p(payload) ? f64ToStr(payload) : String(payload));
        return xaBeA64LoadConstReg([sym("imm-f"), s], reg, boxIntP, dataMap, st);
      } else if ((al_equal(kind, "u8-vec") || al_equal(kind, "i32-vec") || al_equal(kind, "i64-vec"))) {
        const lp = xaBeA64NewDataLbl("xba_dtv_", st);
        const lbl = head(lp);
        const st1 = tail(lp);
        const xs = ((payload === null) ? null : xaBeA64VecToList(payload));
        const n = xaListLen(xs);
        const knum = (al_equal(kind, "u8-vec") ? 248n : (al_equal(kind, "i32-vec") ? 184n : 136n));
        const eb = (al_equal(kind, "u8-vec") ? 1n : (al_equal(kind, "i32-vec") ? 4n : 8n));
        const aligned = xaBeA64AlignUp((16n + (n * eb)), 8n);
        const hdr = (knum + (aligned * 256n));
        const cm1 = (() => {
          const __th_1 = nth(2n, st1);
          const __th_2 = xaCmodEmitData([50n], __th_1);
          const __th_3 = xaCmodEmitData([0n, lbl], __th_2);
          const __th_4 = xaCmodEmitData([46n, hdr], __th_3);
          return xaCmodEmitData([46n, n], __th_4);
        })();
        const __th_1 = (al_equal(kind, "u8-vec") ? xaBeA64EmitByteListData(xs, cm1) : (al_equal(kind, "i32-vec") ? xaBeA64EmitI32ListData(xs, cm1) : xaBeA64EmitI64ListData(xs, cm1)));
        const __th_2 = [nth(0n, st1), nth(1n, st1), __th_1];
        const __th_3 = xaBeA64Emit([sym("adr-lbl"), reg, lbl], __th_2);
        return xaBeA64Emit([sym("add-i"), reg, reg, 5n], __th_3);
      } else if ((al_equal(kind, "pair") || al_equal(kind, "vec") || al_equal(kind, "map"))) {
        const qv = xaBeA64NormQval(payload);
        const pair = xaCmodAddQuote(qv, nth(2n, st));
        const lbl = xaObjSym("xq_", head(pair), tail(pair));
        const st1 = [nth(0n, st), nth(1n, st), tail(pair)];
        const __th_1 = st1;
        const __th_2 = xaBeA64Emit([sym("adr-lbl"), reg, lbl], __th_1);
        return xaBeA64Emit([sym("ldr-x"), reg, reg, 0n], __th_2);
      } else {
        return xaBeA64Emit([sym("movz"), reg, 7n, 0n], st);
      }
    }
  } else {
    return xaBeA64Emit([sym("movz"), reg, 7n, 0n], st);
  }
}

/** Look up an AIR vreg's pre-resolved concrete AArch64 operand in O(1), falling back to exact error diagnostics on miss. */
export function xaBeA64VregLoc(vname: unknown, locMap: unknown, vmap: unknown, fr: unknown): unknown {
  const xloc = (al_at(fr, 25n)).get(vname);
  if ((!(xloc === null))) {
    return xloc;
  } else {
    const vid = vmap.get(vname);
    if ((vid === null)) {
      throw new Error(("Unknown AIR vreg: " + vname));
    } else {
      const loc = locMap.get(vid);
      if ((loc === null)) {
        throw new Error(("Unallocated AIR vreg: " + vname));
      } else if (stringp(loc)) {
        const gid = xaBeA64GprId(loc);
        if ((gid >= 0n)) {
          return cons(sym("gpr"), gid);
        } else {
          const fid = xaBeA64FprId(loc);
          if ((fid >= 0n)) {
            return cons(sym("fpr"), fid);
          } else {
            throw new Error(("Unknown A64 register: " + loc));
          }
        }
      } else {
        const rep = xaBeA64FrVrepM(fr).get(vid);
        const simdP = (al_bool((!(rep === null))) && al_equal(rep, "simd"));
        return xaBeA64ResolveLocTyped(loc, simdP, fr);
      }
    }
  }
}

/** Load either a vreg or a constant AIR operand into target GPR `reg`. */
export function xaBeA64LoadOpGpr(op: unknown, reg: unknown, locMap: unknown, vmap: unknown, fr: unknown, boxIntP: unknown, dataMap: unknown, st: unknown): unknown {
  if (al_eq(xaAirVOpTag(op), sym("var"))) {
    return xaBeA64LoadGpr(xaBeA64VregLoc(xaAirVOpArg1(op), locMap, vmap, fr), reg, st);
  } else {
    return xaBeA64LoadConstReg(op, reg, boxIntP, dataMap, st);
  }
}

/** Load a vreg or constant AIR operand into FPR `freg`, using `tmp-gpr` to stage constant bit patterns. */
export function xaBeA64LoadOpFprWithTmp(op: unknown, freg: unknown, tmpGpr: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const tag = xaAirVOpTag(op);
  if (al_eq(tag, sym("var"))) {
    return xaBeA64LoadFpr(xaBeA64VregLoc(xaAirVOpArg1(op), locMap, vmap, fr), freg, fr, st);
  } else {
    const __th_1 = st;
    const __th_2 = xaBeA64LoadConstReg(op, tmpGpr, null, dataMap, __th_1);
    return xaBeA64Emit([sym("fmov-dx"), freg, tmpGpr], __th_2);
  }
}

/** Load a vreg or constant AIR operand into FPR `freg` using default scratch `x16`. */
export function xaBeA64LoadOpFpr(op: unknown, freg: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  return xaBeA64LoadOpFprWithTmp(op, freg, 16n, locMap, vmap, fr, dataMap, st);
}

/** Materialize a constant AIR operand into a GPR or memory destination (routing mem stores through `x16`). */
export function xaBeA64StoreConstXloc(dstXloc: unknown, op: unknown, boxIntP: unknown, dataMap: unknown, st: unknown): unknown {
  if (al_eq(head(dstXloc), sym("gpr"))) {
    return xaBeA64LoadConstReg(op, tail(dstXloc), boxIntP, dataMap, st);
  } else {
    const __th_1 = st;
    const __th_2 = xaBeA64LoadConstReg(op, 16n, boxIntP, dataMap, __th_1);
    return xaBeA64StoreGpr(dstXloc, 16n, __th_2);
  }
}

/** Move any AIR operand (vreg or constant) into any resolved AArch64 destination. */
export function xaBeA64MoveOpToXloc(dstXloc: unknown, op: unknown, locMap: unknown, vmap: unknown, fr: unknown, boxIntP: unknown, dataMap: unknown, st: unknown): unknown {
  if (al_eq(xaAirVOpTag(op), sym("var"))) {
    const sloc = xaBeA64VregLoc(xaAirVOpArg1(op), locMap, vmap, fr);
    return xaBeA64MovXloc(dstXloc, sloc, fr, st);
  } else if (al_eq(head(dstXloc), sym("fpr"))) {
    return xaBeA64LoadOpFpr(op, tail(dstXloc), locMap, vmap, fr, dataMap, st);
  } else {
    return xaBeA64StoreConstXloc(dstXloc, op, boxIntP, dataMap, st);
  }
}

export function xaBeA64MirUseKind(opstr: unknown): unknown {
  const n = al_len(opstr);
  if (((n < 5n) || (!(al_at(opstr, 0n) === 108n)))) {
    return 0n;
  } else {
    switch (al_at(opstr, 2n)) {
      case 109n:
      {
        if ((al_equal(opstr, "l.memcpy") || al_equal(opstr, "l.memset"))) {
          return 1n;
        } else {
          return 0n;
        }
      }
      case 115n:
      {
        if (al_equal(opstr, "l.sys")) {
          return 2n;
        } else {
          return 0n;
        }
      }
      default:
      {
        return 0n;
      }
    }
  }
}

/** Bundle per-instruction AArch64 RA use-constraint parameters (op name, arg/ret regs, FP regs, call flag). */
export function xaBeA64MirMkUseCfg(opstr: unknown, target: unknown, fixedCallP: unknown, retP: unknown): unknown {
  const ukind = (al_truthy(fixedCallP) ? 0n : xaBeA64MirUseKind(opstr));
  const argRegs = (
    al_truthy(fixedCallP)
      ? (al_truthy(retP) ? xaAirRaTgtRets(target) : xaAirRaTgtArgs(target))
      : null
  );
  const nTargs = ((argRegs === null) ? 0n : xaListLen(argRegs));
  const tfp = (al_truthy(fixedCallP) ? xaAirRaTgtFp(target) : null);
  return [ukind, argRegs, tfp, fixedCallP, nTargs];
}

export function xaBeA64MirAddUsesNofixed(rawArgs: unknown, vmap: unknown, vrepM: unknown, acc: unknown): unknown {
  if ((rawArgs === null)) {
    return reverse(acc);
  } else {
    const a = head(rawArgs);
    if ((!(al_eq(xaAirVOpTag(a), sym("var"))))) {
      return xaBeA64MirAddUsesNofixed(tail(rawArgs), vmap, vrepM, acc);
    } else {
      const vid = vmap.get(xaAirVOpArg1(a));
      if ((vid === null)) {
        return xaBeA64MirAddUsesNofixed(tail(rawArgs), vmap, vrepM, acc);
      } else {
        const rh = vrepM.get(vid);
        const con = (
          ((!(rh === null)) && (al_equal(rh, "f64") || al_equal(rh, "f32") || al_equal(rh, "simd")))
            ? sym("fp")
            : sym("any")
        );
        return xaBeA64MirAddUsesNofixed(tail(rawArgs), vmap, vrepM, cons(xaAirRaMkUse(vid, con), acc));
      }
    }
  }
}

/**
 * Translate AIR operand uses into AArch64 RA constraints (x0..x7 / d0..d7 for calls/rets,
 * x0..x2 for memcpy/memset, x8+x0..x5 for Linux AArch64 syscalls), relaxing duplicate fixed vreg uses.
 */
export function xaBeA64MirAddUsesRaw(rawArgs: unknown, rawIdx: unknown, vmap: unknown, vrepM: unknown, ucfg: unknown, gidx: unknown, fidx: unknown, fixedSeen: unknown, acc: unknown): unknown {
  if ((rawArgs === null)) {
    return reverse(acc);
  } else {
    const a = head(rawArgs);
    if ((!(al_eq(xaAirVOpTag(a), sym("var"))))) {
      return xaBeA64MirAddUsesRaw(tail(rawArgs), al_wrap((rawIdx + 1n)), vmap, vrepM, ucfg, gidx, fidx, fixedSeen, acc);
    } else {
      const vid = vmap.get(xaAirVOpArg1(a));
      if ((vid === null)) {
        return xaBeA64MirAddUsesRaw(tail(rawArgs), al_wrap((rawIdx + 1n)), vmap, vrepM, ucfg, gidx, fidx, fixedSeen, acc);
      } else {
        const rh = vrepM.get(vid);
        const fpOrSimd = (
          al_bool((!(rh === null))) &&
          (al_equal(rh, "f64") || (al_equal(rh, "f32") || al_equal(rh, "simd")))
        );
        const ukind = nth(0n, ucfg);
        const targs = nth(1n, ucfg);
        const tfp = nth(2n, ucfg);
        const fixedCallP = nth(3n, ucfg);
        const nTargs = nth(4n, ucfg);
        const conRaw = (al_truthy(fixedCallP) ? (al_truthy(fpOrSimd) ? ((fidx < 8n) ? [sym("fixed"), nth(fidx, tfp)] : sym("fp")) : ((gidx < nTargs) ? [sym("fixed"), nth(gidx, targs)] : sym("any"))) : (((ukind === 1n) && (rawIdx < 3n)) ? [sym("fixed"), nth(rawIdx, ["x0", "x1", "x2"])] : (((ukind === 2n) && (rawIdx < 7n)) ? [sym("fixed"), nth(rawIdx, ["x8", "x0", "x1", "x2", "x3", "x4", "x5"])] : (al_truthy(fpOrSimd) ? sym("fp") : sym("any")))));
        const isFixed = (pairp(conRaw) && al_eq(head(conRaw), sym("fixed")));
        const dupFixed = (al_truthy(isFixed) ? (al_bool((!(fixedSeen === null))) && al_bool(fixedSeen.has(vid))) : null);
        const con = (al_truthy(dupFixed) ? (al_truthy(fpOrSimd) ? sym("fp") : sym("any")) : conRaw);
        const fseen1 = (
          (al_truthy(isFixed) && (!al_truthy(dupFixed)))
            ? mapPut(((fixedSeen === null) ? new Map() : fixedSeen), vid, true)
            : fixedSeen
        );
        const gidx1 = ((al_truthy(fixedCallP) && (!al_truthy(fpOrSimd))) ? al_wrap((gidx + 1n)) : gidx);
        const fidx1 = ((al_truthy(fixedCallP) && al_truthy(fpOrSimd)) ? al_wrap((fidx + 1n)) : fidx);
        return xaBeA64MirAddUsesRaw(tail(rawArgs), al_wrap((rawIdx + 1n)), vmap, vrepM, ucfg, gidx1, fidx1, fseen1, cons(xaAirRaMkUse(vid, con), acc));
      }
    }
  }
}

/** Attach AArch64 RA definition constraints (x0 for `l.sys`, x0..x7 / d0..d7 for calls/rets) to instruction defs. */
export function xaBeA64MirBuildDefsLoop(dvids: unknown, idx: unknown, vrepM: unknown, sysP: unknown, trets: unknown, nTrets: unknown, tfp: unknown, callOrRet: unknown, gidx: unknown, fidx: unknown, acc: unknown): unknown {
  if ((dvids === null)) {
    return reverse(acc);
  } else {
    const vid = head(dvids);
    const rh = vrepM.get(vid);
    const fpOrSimd = (
      al_bool((!(rh === null))) &&
      (al_equal(rh, "f64") || (al_equal(rh, "f32") || al_equal(rh, "simd")))
    );
    const con = (((idx === 0n) && al_truthy(sysP)) ? [sym("fixed"), "x0"] : (al_truthy(callOrRet) ? (al_truthy(fpOrSimd) ? ((fidx < 8n) ? [sym("fixed"), nth(fidx, tfp)] : sym("fp")) : ((gidx < nTrets) ? [sym("fixed"), nth(gidx, trets)] : sym("any"))) : (al_truthy(fpOrSimd) ? sym("fp") : sym("any"))));
    const gidx1 = ((al_truthy(callOrRet) && (!al_truthy(fpOrSimd))) ? al_wrap((gidx + 1n)) : gidx);
    const fidx1 = ((al_truthy(callOrRet) && al_truthy(fpOrSimd)) ? al_wrap((fidx + 1n)) : fidx);
    return xaBeA64MirBuildDefsLoop(tail(dvids), al_wrap((idx + 1n)), vrepM, sysP, trets, nTrets, tfp, callOrRet, gidx1, fidx1, cons(xaAirRaMkDef(vid, con), acc));
  }
}

export function xaBeA64MirBuildDefs(dvids: unknown, idx: unknown, vrepM: unknown, opstr: unknown, target: unknown, callP: unknown, retP: unknown, gidx: unknown, fidx: unknown, acc: unknown): unknown {
  const callOrRet = (al_truthy(callP) ? callP : retP);
  const sysP = (al_bool((!al_truthy(callOrRet))) && al_equal(opstr, "l.sys"));
  const trets = (al_truthy(callOrRet) ? xaAirRaTgtRets(target) : null);
  const nTrets = (al_truthy(callOrRet) ? xaListLen(trets) : 0n);
  const tfp = (al_truthy(callOrRet) ? xaAirRaTgtFp(target) : null);
  return xaBeA64MirBuildDefsLoop(dvids, idx, vrepM, sysP, trets, nTrets, tfp, callOrRet, gidx, fidx, acc);
}

/** Lower one AIR instruction into an RA MIR instruction with safepoint/call/arena/catch flags and clobbers. */
export function xaBeA64MirInst(ins: unknown, vmap: unknown, vrepM: unknown, target: unknown, allCallerClobs: unknown): unknown {
  const opstr = String(xaAirInstOp(ins));
  const c0 = ((al_len(opstr) > 0n) ? al_at(opstr, 0n) : 0n);
  const rawArgs = xaAirInstArgs(ins);
  const defVids = xaAirRaBridgeDstVids(xaAirInstDsts(ins), vmap, null);
  if ((c0 === 108n)) {
    const c2 = ((al_len(opstr) > 2n) ? al_at(opstr, 2n) : 0n);
    const allocP = (al_bool((c2 === 97n)) && (al_equal(opstr, "l.alloc") || al_equal(opstr, "l.alloc.fill")));
    const wbP = (al_bool((c2 === 115n)) && al_equal(opstr, "l.store.wb"));
    const memsetP = (al_bool((c2 === 109n)) && al_equal(opstr, "l.memset"));
    const memcpyP = (al_bool((c2 === 109n)) && al_equal(opstr, "l.memcpy"));
    const sysP = (al_bool((c2 === 115n)) && al_equal(opstr, "l.sys"));
    const flags = (al_truthy(allocP) ? 1n : 0n);
    const clobbers = ((al_truthy(allocP) || al_truthy(wbP) || al_truthy(memsetP)) ? allCallerClobs : (al_truthy(sysP) ? ["x0", "x1", "x2", "x3", "x4", "x5", "x8"] : (al_truthy(memcpyP) ? ["x0", "x1", "x2", "x3"] : null)));
    const ukind = ((al_truthy(memcpyP) || al_truthy(memsetP)) ? 1n : (al_truthy(sysP) ? 2n : 0n));
    const uses = (
      (ukind === 0n)
        ? xaBeA64MirAddUsesNofixed(rawArgs, vmap, vrepM, null)
        : xaBeA64MirAddUsesRaw(rawArgs, 0n, vmap, vrepM, [ukind, null, null, null, 0n], 0n, 0n, null, null)
    );
    const defs = (
      ((defVids === null) || ((c2 === 99n) && al_equal(opstr, "l.clo.self")))
        ? null
        : xaBeA64MirBuildDefsLoop(defVids, 0n, vrepM, sysP, null, 0n, null, null, 0n, 0n, null)
    );
    return xaAirRaMkMinst(opstr, uses, defs, clobbers, flags);
  } else if ((c0 === 118n)) {
    const uses = xaBeA64MirAddUsesNofixed(rawArgs, vmap, vrepM, null);
    const defs = (
      (defVids === null)
        ? null
        : xaBeA64MirBuildDefsLoop(defVids, 0n, vrepM, null, null, 0n, null, null, 0n, 0n, null)
    );
    return xaAirRaMkMinst(opstr, uses, defs, null, 0n);
  } else {
    const attrs = xaAirInstAttrs(ins);
    const callP = (
      (c0 === 99n)
        ? (
          al_equal(opstr, "call") ||
          (al_equal(opstr, "call.u") || (al_equal(opstr, "call.clo") || al_equal(opstr, "call.rt")))
        )
        : al_equal(opstr, "h.mv.call")
    );
    const cloCallP = (al_equal(opstr, "call.clo") || al_equal(opstr, "h.mv.call"));
    const rtCallP = (al_bool((c0 === 99n)) && al_equal(opstr, "call.rt"));
    const rtCallee = ((al_truthy(rtCallP) && pairp(rawArgs)) ? xaAirVCalleeName(rawArgs) : null);
    const rtGcP = ((rtCallee === null) ? true : al_bool((!al_truthy(xaBeA64RtNogcP(rtCallee)))));
    const nogcCallP = (
      al_truthy(rtCallP)
        ? (
          al_truthy((
            (!al_truthy(rtGcP))
              ? true
              : (
                pairp(attrs)
                  ? (() => {
                    const ngAttr = xaAirVGetAttr(attrs, "nogc");
                    return (
                      al_bool((!(ngAttr === null))) &&
                      (
                        al_bool((!(tail(ngAttr) === null))) &&
                        al_bool(((tail(xaAirVAttrEffMask(attrs, 0n, null)) & 28n) === 0n))
                      )
                    );
                  })()
                  : null
              )
          ))
            ? (al_bool((attrs === null)) || al_bool((xaAirVHasAttrP(attrs, "safepoint") === null)))
            : null
        )
        : null
    );
    const arenaEnterP = (al_bool((c0 === 104n)) && al_equal(opstr, "h.arena.enter"));
    const arenaExitP = (al_bool((c0 === 104n)) && al_equal(opstr, "h.arena.exit"));
    const catchEnterP = (al_bool((c0 === 104n)) && al_equal(opstr, "h.catch.enter"));
    const catchExitP = (al_bool((c0 === 104n)) && al_equal(opstr, "h.catch.exit"));
    const cloNewSpP = (al_bool((c0 === 104n)) && (al_equal(opstr, "h.clo.new") && al_bool((xaListLen(rawArgs) > 1n))));
    const safepointP = al_or(
      (al_truthy(callP) ? al_bool((!al_truthy(nogcCallP))) : null),
      () => (
        al_truthy(arenaExitP)
          ? arenaExitP
          : (
            al_truthy(catchEnterP)
              ? catchEnterP
              : (al_truthy(cloNewSpP) ? cloNewSpP : ((c0 === 104n) ? xaAirRaBridgeIsHGcOpP(opstr) : null))
          )
      )
    );
    const f0 = (al_truthy(safepointP) ? 1n : 0n);
    const f1 = (al_truthy(callP) ? (f0 | 2n) : f0);
    const f4 = (al_truthy(arenaEnterP) ? (f1 | 16n) : f1);
    const f5 = (al_truthy(arenaExitP) ? (f4 | 32n) : f4);
    const f6 = (al_truthy(catchEnterP) ? (f5 | 64n) : f5);
    const flags = (al_truthy(catchExitP) ? (f6 | 128n) : f6);
    const clobbers = (
      (al_truthy(callP) || al_truthy(arenaExitP) || al_truthy(safepointP) || al_truthy(arenaEnterP))
        ? allCallerClobs
        : null
    );
    const varRtP = (al_truthy(rtCallP) ? ((!(rtCallee === null)) ? xaBeA64RtVariadicP(rtCallee) : null) : null);
    const fixedCallP = (al_truthy(callP) ? (al_bool((!al_truthy(cloCallP))) && al_bool((!al_truthy(varRtP)))) : null);
    const uses = (
      al_truthy(fixedCallP)
        ? (() => {
          const ucfg = xaBeA64MirMkUseCfg(opstr, target, true, null);
          return xaBeA64MirAddUsesRaw(rawArgs, 0n, vmap, vrepM, ucfg, 0n, 0n, null, null);
        })()
        : xaBeA64MirAddUsesNofixed(rawArgs, vmap, vrepM, null)
    );
    const defs = (
      (defVids === null)
        ? null
        : xaBeA64MirBuildDefs(defVids, 0n, vrepM, opstr, target, callP, null, 0n, 0n, null)
    );
    return xaAirRaMkMinst(opstr, uses, defs, clobbers, flags);
  }
}

/** Collect `l.clo.self` destination vreg ids in one block so closure-self is captured from `x9` at entry. */
export function xaBeA64CollectCloSelfInsts(insts: unknown, i: unknown, n: unknown, vmap: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    const ins = xaAirVInstAt(insts, i);
    const op = xaAirInstOp(ins);
    if ((al_eq(op, sym("l.clo.self")) || al_equal(op, "l.clo.self"))) {
      const dvids = xaAirRaBridgeDstVids(xaAirInstDsts(ins), vmap, null);
      return xaBeA64CollectCloSelfInsts(insts, al_wrap((i + 1n)), n, vmap, xaRevPrepend(dvids, acc));
    } else {
      return xaBeA64CollectCloSelfInsts(insts, al_wrap((i + 1n)), n, vmap, acc);
    }
  }
}

/** Scan all blocks for `l.clo.self` destinations to attach them to the entry block's live parameters. */
export function xaBeA64CollectCloSelfBlks(blocks: unknown, i: unknown, n: unknown, vmap: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return reverse(acc);
  } else {
    const blk = xaAirVBlkAt(blocks, i);
    const insts = xaAirBlkInsts(blk);
    const acc1 = xaBeA64CollectCloSelfInsts(insts, 0n, xaAirVNinsts(insts), vmap, acc);
    return xaBeA64CollectCloSelfBlks(blocks, al_wrap((i + 1n)), n, vmap, acc1);
  }
}

/** Lower a block's AIR instructions into a list of RA MIR instructions. */
export function xaBeA64MirInstsLoop(insts: unknown, i: unknown, n: unknown, vmap: unknown, vrepM: unknown, target: unknown, allCallerClobs: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return reverse(acc);
  } else {
    return xaBeA64MirInstsLoop(insts, al_wrap((i + 1n)), n, vmap, vrepM, target, allCallerClobs, cons(xaBeA64MirInst(xaAirVInstAt(insts, i), vmap, vrepM, target, allCallerClobs), acc));
  }
}

export function xaBeA64MirInstsRev(insts: unknown, i: unknown, n: unknown, vmap: unknown, vrepM: unknown, target: unknown, allCallerClobs: unknown, acc: unknown, fmask: unknown): unknown {
  if ((i >= n)) {
    return cons(acc, fmask);
  } else {
    const mi = xaBeA64MirInst(xaAirVInstAt(insts, i), vmap, vrepM, target, allCallerClobs);
    return xaBeA64MirInstsRev(insts, al_wrap((i + 1n)), n, vmap, vrepM, target, allCallerClobs, cons(mi, acc), (fmask | xaAirRaMinstFlags(mi)));
  }
}

/**
 * Lower all AIR blocks and terminators into RA MIR blocks, marking frame-retaining tailcalls
 * (`tailcall.clo`, variadic `tailcall.rt`) as safepoints and attaching abnormal catch edges.
 */
export function xaBeA64MirBlocksLoop(blocks: unknown, i: unknown, n: unknown, bmap: unknown, bpvids: unknown, vmap: unknown, vrepM: unknown, abnEdgesM: unknown, target: unknown, allCallerClobs: unknown, cloSelfVids: unknown, blkAcc: unknown, spP: unknown, catchP: unknown): unknown {
  if ((i >= n)) {
    return [xaAirListToVec(reverse(blkAcc)), spP, catchP];
  } else {
    const blk = xaAirVBlkAt(blocks, i);
    const bname = xaAirBlkName(blk);
    const battrs = xaAirBlkAttrs(blk);
    const coldP = (pairp(battrs) ? xaAirVHasAttrP(battrs, "cold") : null);
    const handlerP = (pairp(battrs) ? xaAirVHasAttrP(battrs, "handler") : null);
    const params0 = al_vec_ref(bpvids, i);
    const params = (((i === 0n) && pairp(cloSelfVids)) ? xaAppendFast(params0, cloSelfVids) : params0);
    const insts = xaAirBlkInsts(blk);
    const ni = xaAirVNinsts(insts);
    const miRes = xaBeA64MirInstsRev(insts, 0n, ni, vmap, vrepM, target, allCallerClobs, null, 0n);
    const minstsRev = head(miRes);
    const bodyFmask = tail(miRes);
    const tm = xaAirBlkTerm(blk);
    const tmOp = String(xaAirTermOp(tm));
    const tmArgs = xaAirTermArgs(tm);
    const tcallP = xaAirVTailcallOpP(tmOp);
    const cloTcallP = al_equal(tmOp, "tailcall.clo");
    const retP = al_equal(tmOp, "ret");
    const cretP = al_equal(tmOp, "h.catch-ret");
    const userTrapP = (
      al_equal(tmOp, "trap") &&
      (pairp(tmArgs) && al_equal(String(xaAirVOpArg1(head(tmArgs))), "user"))
    );
    const varTrtP = (
      al_equal(tmOp, "tailcall.rt")
        ? (pairp(tmArgs) ? xaBeA64RtVariadicP(xaAirVCalleeName(tmArgs)) : null)
        : null
    );
    const tmFixedCallP = (
      al_truthy((al_truthy(retP) ? retP : tcallP))
        ? (al_bool((!al_truthy(cloTcallP))) && al_bool((!al_truthy(varTrtP))))
        : null
    );
    const tmUses = (
      al_truthy(tmFixedCallP)
        ? (() => {
          const tmUcfg = xaBeA64MirMkUseCfg(tmOp, target, true, retP);
          return xaBeA64MirAddUsesRaw(tmArgs, 0n, vmap, vrepM, tmUcfg, 0n, 0n, null, null);
        })()
        : xaBeA64MirAddUsesNofixed(tmArgs, vmap, vrepM, null)
    );
    const tmFlags = ((al_truthy(tcallP) ? 2n : 0n) | (
      (al_truthy(cloTcallP) || al_truthy(varTrtP) || al_truthy(cretP) || al_truthy(userTrapP))
        ? 1n
        : 0n
    ));
    const tmMinst = xaAirRaMkMinst(tmOp, tmUses, null, null, tmFlags);
    const minsts = reverse(cons(tmMinst, minstsRev));
    const allFmask = (bodyFmask | tmFlags);
    const hcaseRefs = xaAirRaBridgeHcaseRefsInsts(insts, 0n, ni, bmap, bpvids, vmap, null, null);
    const trefs = xaAirRaBridgeBlkRefsLoop(tmArgs, bmap, bpvids, vmap, null, null);
    const abnSuccs = abnEdgesM.get(i);
    const succs = xaAirRaIsetFromList(xaAppendFast(abnSuccs, xaAppendFast(head(hcaseRefs), head(trefs))));
    const ecs = xaAppendFast(tail(hcaseRefs), tail(trefs));
    const blkCatch = (al_truthy(handlerP) ? handlerP : ((!((allFmask & 192n) === 0n)) ? true : cretP));
    const blkSp = (al_truthy(blkCatch) ? blkCatch : al_bool((!((allFmask & 1n) === 0n))));
    const mblk = xaAirRaMkMblkH(i, bname, coldP, handlerP, params, minsts, succs, ecs);
    return xaBeA64MirBlocksLoop(blocks, al_wrap((i + 1n)), n, bmap, bpvids, vmap, vrepM, abnEdgesM, target, allCallerClobs, cloSelfVids, cons(mblk, blkAcc), (al_truthy(spP) ? spP : blkSp), (al_truthy(catchP) ? catchP : blkCatch));
  }
}

/** Fast pre-check for any `handler` block so catch-reachability worklist is skipped in non-catching functions. */
export function xaBeA64AnyHandlerBlkP(blocks: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else if (al_truthy(xaAirVHasAttrP(xaAirBlkAttrs(xaAirVBlkAt(blocks, i)), "handler"))) {
    return true;
  } else {
    return xaBeA64AnyHandlerBlkP(blocks, al_wrap((i + 1n)), n);
  }
}

/** Build the AArch64 MIR function, vreg/block maps, representation map, and closure-self vregs for RA. */
export function xaBeA64BuildMir(airFn: unknown, target: unknown): unknown {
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
  const cloSelfVids = xaBeA64CollectCloSelfBlks(blocks, 0n, nblks, vmap, null);
  const abnEdgesM = (
    ((nblks === 0n) || (!(al_truthy(xaBeA64AnyHandlerBlkP(blocks, 0n, nblks)))))
      ? new Map()
      : xaAirRaBridgeCatchWl(
        xaAirRaQPush(0n, cons(null, null)),
        mapPut(new Map(), 0n, true),
        blocks,
        bmap,
        mapPut(new Map(), 0n, null),
        new Map()
      )
  );
  const allCallerClobs = xaAppendFast(xaAirRaTgtScratch(target), xaAirRaTgtFp(target));
  const bres = xaBeA64MirBlocksLoop(blocks, 0n, nblks, bmap, bpvids, vmap, vrepM, abnEdgesM, target, allCallerClobs, cloSelfVids, null, null, null);
  return [
    xaAirRaMkMfn(
      xaAirFnName(airFn),
      vregs,
      nth(0n, bres),
      nth(1n, bres),
      nth(2n, bres),
      xaAirFnAttrs(airFn)
    ),
    vmap,
    vrepM,
    bmap,
    cloSelfVids
  ];
}

/** Save callee-saved root GPRs into counted GC slots, pairing adjacent slots into `stp-off` when in simm7 range. */
export function xaBeA64SaveRegsOntoGc(regs: unknown, idx: unknown, st: unknown): unknown {
  if ((regs === null)) {
    return st;
  } else {
    const rid0 = xaBeA64GprId(head(regs));
    const off0 = xaBeA64GcSlotOff(idx);
    if (pairp(tail(regs))) {
      const rid1 = xaBeA64GprId(head(tail(regs)));
      const off1 = xaBeA64GcSlotOff(al_wrap((idx + 1n)));
      if (((off1 >= -512n) && (off1 <= 504n) && ((off1 & 7n) === 0n))) {
        return xaBeA64SaveRegsOntoGc(tail(tail(regs)), al_wrap((idx + 2n)), xaBeA64Emit([sym("stp-off"), rid1, rid0, 29n, al_div(off1, 8n)], st));
      } else {
        return xaBeA64SaveRegsOntoGc(tail(regs), al_wrap((idx + 1n)), xaBeA64EmitStoreOff(sym("x"), rid0, 29n, off0, 17n, st));
      }
    } else {
      return xaBeA64SaveRegsOntoGc(tail(regs), al_wrap((idx + 1n)), xaBeA64EmitStoreOff(sym("x"), rid0, 29n, off0, 17n, st));
    }
  }
}

/** Zero-initialize remaining counted GC slots with tagged nil (`x16 = 7`), pairing adjacent stores via `stp-off`. */
export function xaBeA64InitNilSlotsLoop(idx: unknown, lim: unknown, st: unknown): unknown {
  if ((idx >= lim)) {
    return st;
  } else if ((al_wrap((idx + 1n)) < lim)) {
    const off1 = xaBeA64GcSlotOff(al_wrap((idx + 1n)));
    if (((off1 >= -512n) && (off1 <= 504n) && ((off1 & 7n) === 0n))) {
      return xaBeA64InitNilSlotsLoop(al_wrap((idx + 2n)), lim, xaBeA64Emit([sym("stp-off"), 16n, 16n, 29n, al_div(off1, 8n)], st));
    } else {
      return xaBeA64InitNilSlotsLoop(al_wrap((idx + 1n)), lim, xaBeA64EmitStoreOff(sym("x"), 16n, 29n, xaBeA64GcSlotOff(idx), 17n, st));
    }
  } else {
    return xaBeA64InitNilSlotsLoop(al_wrap((idx + 1n)), lim, xaBeA64EmitStoreOff(sym("x"), 16n, 29n, xaBeA64GcSlotOff(idx), 17n, st));
  }
}

/** Save raw callee-saved GPRs or FPRs to their frame slots, pairing adjacent GPRs into `stp-off` when in range. */
export function xaBeA64SaveRawPairs(wk: unknown, pairs: unknown, st: unknown): unknown {
  if ((pairs === null)) {
    return st;
  } else {
    const p0 = head(pairs);
    const r0 = (al_eq(wk, sym("d")) ? xaBeA64FprId(head(p0)) : xaBeA64GprId(head(p0)));
    const off0 = tail(p0);
    if ((al_eq(wk, sym("x")) && pairp(tail(pairs)))) {
      const p1 = head(tail(pairs));
      const r1 = xaBeA64GprId(head(p1));
      const off1 = tail(p1);
      if (((off1 === al_wrap((off0 - 8n))) && (off1 >= -512n) && (off1 <= 504n) && ((off1 & 7n) === 0n))) {
        return xaBeA64SaveRawPairs(wk, tail(tail(pairs)), xaBeA64Emit([sym("stp-off"), r1, r0, 29n, al_div(off1, 8n)], st));
      } else {
        return xaBeA64SaveRawPairs(wk, tail(pairs), xaBeA64EmitStoreOff(wk, r0, 29n, off0, 17n, st));
      }
    } else {
      return xaBeA64SaveRawPairs(wk, tail(pairs), xaBeA64EmitStoreOff(wk, r0, 29n, off0, 17n, st));
    }
  }
}

/** Restore callee-saved root GPRs from counted GC slots, pairing adjacent loads into `ldp-off` when safe. */
export function xaBeA64RestoreRootsCounted(regs: unknown, idx: unknown, st: unknown): unknown {
  if ((regs === null)) {
    return st;
  } else {
    const rid0 = xaBeA64GprId(head(regs));
    const off0 = xaBeA64GcSlotOff(idx);
    if (pairp(tail(regs))) {
      const rid1 = xaBeA64GprId(head(tail(regs)));
      const off1 = xaBeA64GcSlotOff(al_wrap((idx + 1n)));
      if (((!(rid0 === rid1)) && (off1 >= -512n) && (off1 <= 504n) && ((off1 & 7n) === 0n))) {
        return xaBeA64RestoreRootsCounted(tail(tail(regs)), al_wrap((idx + 2n)), xaBeA64Emit([sym("ldp-off"), rid1, rid0, 29n, al_div(off1, 8n)], st));
      } else {
        return xaBeA64RestoreRootsCounted(tail(regs), al_wrap((idx + 1n)), xaBeA64EmitLoadOff(sym("x"), rid0, 29n, off0, 17n, st));
      }
    } else {
      return xaBeA64RestoreRootsCounted(tail(regs), al_wrap((idx + 1n)), xaBeA64EmitLoadOff(sym("x"), rid0, 29n, off0, 17n, st));
    }
  }
}

/** Restore raw callee-saved GPRs or FPRs from their frame slots, pairing adjacent GPR loads via `ldp-off`. */
export function xaBeA64RestoreRawPairs(wk: unknown, pairs: unknown, st: unknown): unknown {
  if ((pairs === null)) {
    return st;
  } else {
    const p0 = head(pairs);
    const r0 = (al_eq(wk, sym("d")) ? xaBeA64FprId(head(p0)) : xaBeA64GprId(head(p0)));
    const off0 = tail(p0);
    if ((al_eq(wk, sym("x")) && pairp(tail(pairs)))) {
      const p1 = head(tail(pairs));
      const r1 = xaBeA64GprId(head(p1));
      const off1 = tail(p1);
      if (((!(r0 === r1)) &&
        (off1 === al_wrap((off0 - 8n))) &&
        (off1 >= -512n) &&
        (off1 <= 504n) &&
        ((off1 & 7n) === 0n))) {
        return xaBeA64RestoreRawPairs(wk, tail(tail(pairs)), xaBeA64Emit([sym("ldp-off"), r1, r0, 29n, al_div(off1, 8n)], st));
      } else {
        return xaBeA64RestoreRawPairs(wk, tail(pairs), xaBeA64EmitLoadOff(wk, r0, 29n, off0, 17n, st));
      }
    } else {
      return xaBeA64RestoreRawPairs(wk, tail(pairs), xaBeA64EmitLoadOff(wk, r0, 29n, off0, 17n, st));
    }
  }
}

/** When `(prof-fid N)` is set, increment `xpc_N_c` and record entry `CNTVCT_EL0` counter in the frame. */
export function xaBeA64EmitProfEntry(fr: unknown, st: unknown): unknown {
  const fid = xaBeA64FrProfFid(fr);
  if ((fid === null)) {
    return st;
  } else {
    const clbl = ("xpc_" + String(fid) + "_c");
    const poff = xaBeA64FrProfOff(fr);
    const __th_1 = st;
    const __th_2 = xaBeA64Emit([sym("adr-lbl"), 16n, clbl], __th_1);
    const __th_3 = xaBeA64Emit([sym("ldr-x"), 17n, 16n, 0n], __th_2);
    const __th_4 = xaBeA64Emit([sym("add-i"), 17n, 17n, 1n], __th_3);
    const __th_5 = xaBeA64Emit([sym("str-x"), 17n, 16n, 0n], __th_4);
    const __th_6 = xaBeA64Emit([sym("mrs-cntvct"), 16n], __th_5);
    return xaBeA64EmitStoreOff(sym("x"), 16n, 29n, poff, 17n, __th_6);
  }
}

/** When `(prof-fid N)` is set, add elapsed `CNTVCT_EL0` ticks since entry into `xpc_N_t`. */
export function xaBeA64EmitProfExit(fr: unknown, st: unknown): unknown {
  const fid = xaBeA64FrProfFid(fr);
  if ((fid === null)) {
    return st;
  } else {
    const tlbl = ("xpc_" + String(fid) + "_t");
    const poff = xaBeA64FrProfOff(fr);
    const t0 = xaBeA64PickGprTemp(null);
    const __th_1 = st;
    const __th_2 = xaBeA64Emit([sym("sub-i"), 31n, 31n, 16n], __th_1);
    const __th_3 = xaBeA64Emit([sym("str-x"), t0, 31n, 0n], __th_2);
    const __th_4 = xaBeA64Emit([sym("mrs-cntvct"), 16n], __th_3);
    const __th_5 = xaBeA64EmitLoadOff(sym("x"), t0, 29n, poff, 17n, __th_4);
    const __th_6 = xaBeA64Emit([sym("sub-r"), 16n, 16n, t0], __th_5);
    const __th_7 = xaBeA64Emit([sym("adr-lbl"), t0, tlbl], __th_6);
    const __th_8 = xaBeA64Emit([sym("ldr-x"), 17n, t0, 0n], __th_7);
    const __th_9 = xaBeA64Emit([sym("add-r"), 16n, 16n, 17n], __th_8);
    const __th_10 = xaBeA64Emit([sym("str-x"), 16n, t0, 0n], __th_9);
    const __th_11 = xaBeA64Emit([sym("ldr-x"), t0, 31n, 0n], __th_10);
    return xaBeA64Emit([sym("add-i"), 31n, 31n, 16n], __th_11);
  }
}

/** Flatten string/symbol/list entry alias specs into assembly label names. */
export function xaBeA64CollectEntryNames(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return acc;
  } else {
    const x = head(xs);
    if (stringp(x)) {
      return xaBeA64CollectEntryNames(tail(xs), cons(x, acc));
    } else if (symbolp(x)) {
      return xaBeA64CollectEntryNames(tail(xs), cons(symbolToString(x), acc));
    } else if (pairp(x)) {
      if (al_truthy(xaAirProperListP(x))) {
        return xaBeA64CollectEntryNames(xaAppendFast(x, tail(xs)), acc);
      } else {
        return xaBeA64CollectEntryNames(tail(xs), acc);
      }
    } else {
      return xaBeA64CollectEntryNames(tail(xs), acc);
    }
  }
}

/** Extract additional public entry labels declared via `(entry ...)` function attributes. */
export function xaBeA64FnEntryAliases(attrs: unknown, acc: unknown): unknown {
  if ((attrs === null)) {
    return reverse(acc);
  } else {
    const it = head(attrs);
    if ((pairp(it) && al_equal(String(head(it)), "entry") && pairp(tail(it)))) {
      return xaBeA64FnEntryAliases(tail(attrs), xaBeA64CollectEntryNames(tail(it), acc));
    } else {
      return xaBeA64FnEntryAliases(tail(attrs), acc);
    }
  }
}

/** Emit label definitions for all extra function entry aliases. */
export function xaBeA64EmitEntryAliases(aliases: unknown, st: unknown): unknown {
  if ((aliases === null)) {
    return st;
  } else {
    return xaBeA64EmitEntryAliases(tail(aliases), xaBeA64Emit([sym("lbl"), head(aliases)], st));
  }
}

/** Emit `sp -= nbytes` using imm12, shifted imm12 (`sub-i12`), or `imm64 + sub-ext` for large frames. */
export function xaBeA64SubSp(nbytes: unknown, st: unknown): unknown {
  if ((nbytes <= 0n)) {
    return st;
  } else if ((nbytes <= 4095n)) {
    return xaBeA64Emit([sym("sub-i"), 31n, 31n, nbytes], st);
  } else if (((nbytes <= 16773120n) && (al_mod(nbytes, 4096n) === 0n))) {
    return xaBeA64Emit([sym("sub-i12"), 31n, 31n, al_div(nbytes, 4096n)], st);
  } else {
    const __th_1 = st;
    const __th_2 = xaBeA64EmitImm64(16n, nbytes, __th_1);
    return xaBeA64Emit([sym("sub-ext"), 31n, 31n, 16n], __th_2);
  }
}

/** Emit a sandbox fuel decrement on `[x28 + 328]`, trapping to `rt_sandbox_fuel_err` when negative. */
export function xaBeA64EmitSbFuel(st: unknown): unknown {
  const __th_1 = st;
  const __th_2 = xaBeA64Emit([sym("ldr-x"), 16n, 28n, 328n], __th_1);
  const __th_3 = xaBeA64Emit([sym("subs-i"), 16n, 16n, 1n], __th_2);
  const __th_4 = xaBeA64Emit([sym("str-x"), 16n, 28n, 328n], __th_3);
  return xaBeA64Emit([sym("bcond"), "lt", "rt_sandbox_fuel_err"], __th_4);
}

/**
 * Emit AArch64 function prologue: entry label(s), `[x28 + 504]` stack guard, optional sandbox fuel check,
 * counted/uncounted/frameless `stp x29, x30` setup, `[x29 - 8]` GC header, callee saves, and profiler hook.
 */
export function xaBeA64EmitPrologueOpts(fnLbl: unknown, aliases: unknown, noguardP: unknown, fr: unknown, st: unknown): unknown {
  const countedP = xaBeA64FrCountedP(fr);
  const framelessP = xaBeA64FrFramelessP(fr);
  const nTot = xaBeA64FrNTot(fr);
  const savedRoots = xaBeA64FrSavedRoots(fr);
  const kRoots = xaListLen(savedRoots);
  const totBelow = xaBeA64FrTotBelow(fr);
  const sbP = ((!al_truthy(noguardP)) ? xaCmodSandboxP(nth(2n, st)) : null);
  const _sbFchk = (
    (al_truthy(sbP) && (totBelow > 32768n))
      ? (() => { throw new Error("Sandbox frame size limit exceeded"); })()
      : true
  );
  const st0 = xaBeA64EmitEntryAliases(aliases, xaBeA64Emit([sym("lbl"), fnLbl], st));
  const st1a = (
    al_truthy(noguardP)
      ? st0
      : (() => {
        const __th_1 = st0;
        const __th_2 = xaBeA64Emit([sym("ldr-x"), 16n, 28n, 504n], __th_1);
        const __th_3 = xaBeA64Emit([sym("cmp-sp"), 31n, 16n], __th_2);
        return xaBeA64Emit([sym("bcond"), "ls", "rt_sb_stack_err"], __th_3);
      })()
  );
  const st1 = (al_truthy(sbP) ? xaBeA64EmitSbFuel(st1a) : st1a);
  if (al_truthy(framelessP)) {
    return st1;
  } else {
    const st2 = (() => {
      const __th_1 = st1;
      const __th_2 = xaBeA64Emit([sym("stp-pre"), 29n, 30n, 31n, -2n], __th_1);
      const __th_3 = xaBeA64Emit([sym("mov-rr"), 29n, 31n], __th_2);
      const __th_4 = xaBeA64SubSp(totBelow, __th_3);
      const __th_5 = xaBeA64EmitImm64(16n, (al_truthy(countedP) ? nTot : 0n), __th_4);
      return xaBeA64Emit([sym("stur-x"), 16n, 29n, -8n], __th_5);
    })();
    const st3 = (
      al_truthy(countedP)
        ? (() => {
          const s3a = xaBeA64SaveRegsOntoGc(savedRoots, 0n, st2);
          if ((nTot > kRoots)) {
            const __th_1 = s3a;
            const __th_2 = xaBeA64Emit([sym("movz"), 16n, 7n, 0n], __th_1);
            return xaBeA64InitNilSlotsLoop(kRoots, nTot, __th_2);
          } else {
            return s3a;
          }
        })()
        : xaBeA64SaveRawPairs(sym("x"), xaBeA64FrSavedRawOffs(fr), st2)
    );
    const __th_1 = st3;
    const __th_2 = xaBeA64SaveRawPairs(sym("x"), xaBeA64FrSavedRawsave(fr), __th_1);
    const __th_3 = xaBeA64SaveRawPairs(sym("d"), xaBeA64FrSavedFpsave(fr), __th_2);
    return xaBeA64EmitProfEntry(fr, __th_3);
  }
}

/** Restore callee-saved GC/raw/FP registers and tear down the AArch64 frame (`mov sp, x29; ldp x29, x30`). */
export function xaBeA64EmitEpilogue(fr: unknown, st: unknown): unknown {
  if (al_truthy(xaBeA64FrFramelessP(fr))) {
    return st;
  } else {
    const st1 = (
      al_truthy(xaBeA64FrCountedP(fr))
        ? xaBeA64RestoreRootsCounted(xaBeA64FrSavedRoots(fr), 0n, st)
        : xaBeA64RestoreRawPairs(sym("x"), xaBeA64FrSavedRawOffs(fr), st)
    );
    const __th_1 = st1;
    const __th_2 = xaBeA64RestoreRawPairs(sym("x"), xaBeA64FrSavedRawsave(fr), __th_1);
    const __th_3 = xaBeA64RestoreRawPairs(sym("d"), xaBeA64FrSavedFpsave(fr), __th_2);
    const __th_4 = xaBeA64Emit([sym("mov-rr"), 31n, 29n], __th_3);
    return xaBeA64Emit([sym("ldp-post"), 29n, 30n, 31n, 2n], __th_4);
  }
}

/** Bounds-check an overflow parameter/argument slot against the 1024-qword `[x28 + 512..]` buffer. */
export function xaBeA64ExtraArgSlotOkP(eidx: unknown, rk: unknown): unknown {
  const nq = (al_eq(rk, sym("simd")) ? 2n : 1n);
  return al_bool((al_wrap((eidx + nq)) <= 1024n));
}

/** Split incoming parameters into AAPCS64 register parcopy pairs (8 GPR, 8 FPR) and `[x28 + 512..]` overflow loads. */
export function xaBeA64EntryParamSplit(params: unknown, gidx: unknown, fidx: unknown, eidx: unknown, locMap: unknown, vmap: unknown, liveM: unknown, target: unknown, regPairs: unknown, extras: unknown): unknown {
  if ((params === null)) {
    if ((eidx > 1024n)) {
      throw new Error(("A64 entry extra-args overflow: max 1024 qwords, got " + String(eidx)));
    } else {
      return [reverse(regPairs), reverse(extras), al_bool((eidx > 0n))];
    }
  } else {
    const p = head(params);
    const pname = xaAirVParamName(p);
    const pty = xaAirVParamType(p);
    const rk = xaAirRaRepKind(xaAirRaNormRep(pty));
    const fpOrSimd = (al_eq(rk, sym("fp")) || al_eq(rk, sym("simd")));
    const simdP = al_eq(rk, sym("simd"));
    const vh = vmap.get(pname);
    const vid = ((vh === null) ? -1n : vh);
    const liveP = (al_bool((vid >= 0n)) && al_bool(liveM.has(vid)));
    const locRaw = ((!al_truthy(liveP)) ? null : locMap.get(vid));
    const loc = (
      ((!(locRaw === null)) && al_truthy(simdP) && al_truthy(xaAirRaRawSlotP(locRaw)))
        ? [sym("simd-slot"), nth(1n, locRaw)]
        : locRaw
    );
    const targs = xaAirRaTgtArgs(target);
    const tfp = xaAirRaTgtFp(target);
    if (al_truthy(fpOrSimd)) {
      if ((fidx < 8n)) {
        return xaBeA64EntryParamSplit(tail(params), gidx, al_wrap((fidx + 1n)), eidx, locMap, vmap, liveM, target, ((loc === null) ? regPairs : cons(cons(loc, nth(fidx, tfp)), regPairs)), extras);
      } else {
        const nextEidx = al_wrap((eidx + (al_truthy(simdP) ? 2n : 1n)));
        if ((!(al_truthy(xaBeA64ExtraArgSlotOkP(eidx, rk))))) {
          throw new Error(("A64 entry extra-args overflow at slot " + String(eidx)));
        } else {
          return xaBeA64EntryParamSplit(tail(params), gidx, al_wrap((fidx + 1n)), nextEidx, locMap, vmap, liveM, target, regPairs, ((loc === null) ? extras : cons([eidx, rk, loc], extras)));
        }
      }
    } else if ((gidx < 8n)) {
      return xaBeA64EntryParamSplit(tail(params), al_wrap((gidx + 1n)), fidx, eidx, locMap, vmap, liveM, target, ((loc === null) ? regPairs : cons(cons(loc, nth(gidx, targs)), regPairs)), extras);
    } else {
      if ((!(al_truthy(xaBeA64ExtraArgSlotOkP(eidx, sym("gpr")))))) {
        throw new Error(("A64 entry extra-args overflow at slot " + String(eidx)));
      } else {
        return xaBeA64EntryParamSplit(tail(params), al_wrap((gidx + 1n)), fidx, al_wrap((eidx + 1n)), locMap, vmap, liveM, target, regPairs, ((loc === null) ? extras : cons([eidx, rk, loc], extras)));
      }
    }
  }
}

/** Load each overflow parameter from `[x28 + 512 + 8*eidx]` into its allocated GPR, FPR, or stack slot. */
export function xaBeA64LoadExtraParamsLoop(extras: unknown, fr: unknown, st: unknown): unknown {
  if ((extras === null)) {
    return st;
  } else {
    const it = head(extras);
    const eidx = nth(0n, it);
    const rk = nth(1n, it);
    const _chk = (
      al_truthy(xaBeA64ExtraArgSlotOkP(eidx, rk))
        ? null
        : (() => { throw new Error(("A64 callee extra-args overflow at slot " + String(eidx))); })()
    );
    const xloc = xaBeA64ResolveLocTyped(nth(2n, it), al_eq(rk, sym("simd")), fr);
    const off = al_wrap((512n + al_wrap((8n * eidx))));
    const st1 = (al_eq(rk, sym("simd")) ? (
      al_eq(head(xloc), sym("fpr"))
        ? xaBeA64EmitLoadOff(sym("q"), tail(xloc), 28n, off, 17n, st)
        : (() => {
          const __th_1 = st;
          const __th_2 = xaBeA64EmitLoadOff(sym("q"), 30n, 28n, off, 17n, __th_1);
          return xaBeA64StoreFpr(xloc, 30n, fr, __th_2);
        })()
    ) : (al_eq(rk, sym("fp")) ? (
      al_eq(head(xloc), sym("fpr"))
        ? xaBeA64EmitLoadOff(sym("d"), tail(xloc), 28n, off, 17n, st)
        : (() => {
          const __th_1 = st;
          const __th_2 = xaBeA64EmitLoadOff(sym("x"), 16n, 28n, off, 17n, __th_1);
          return xaBeA64StoreGpr(xloc, 16n, __th_2);
        })()
    ) : (al_eq(head(xloc), sym("gpr")) ? xaBeA64EmitLoadOff(sym("x"), tail(xloc), 28n, off, 17n, st) : (() => {
      const __th_1 = st;
      const __th_2 = xaBeA64EmitLoadOff(sym("x"), 16n, 28n, off, 17n, __th_1);
      return xaBeA64StoreGpr(xloc, 16n, __th_2);
    })())));
    return xaBeA64LoadExtraParamsLoop(tail(extras), fr, st1);
  }
}

/** Load overflow parameters (>8 GPR / >8 FPR) and clear `[x28 + 200]` (`extra-argc`) via XZR store. */
export function xaBeA64LoadExtraParams(hasExtraP: unknown, extras: unknown, fr: unknown, st: unknown): unknown {
  if ((!al_truthy(hasExtraP))) {
    return st;
  } else {
    const __th_1 = st;
    const __th_2 = xaBeA64LoadExtraParamsLoop(extras, fr, __th_1);
    return xaBeA64Emit([sym("str-x"), 31n, 28n, 200n], __th_2);
  }
}

/** Build entry parcopy pairs capturing closure-self from `x9` for live `l.clo.self` vregs. */
export function xaBeA64CloSelfPairs(vids: unknown, locMap: unknown, liveM: unknown, acc: unknown): unknown {
  if ((vids === null)) {
    return reverse(acc);
  } else {
    const vid = head(vids);
    const liveP = al_bool(liveM.has(vid));
    const lh = (al_truthy(liveP) ? locMap.get(vid) : null);
    return xaBeA64CloSelfPairs(tail(vids), locMap, liveM, ((lh === null) ? acc : cons(cons(lh, "x9"), acc)));
  }
}

/** Resolve and emit cycle-free entry parameter and `x9` closure-self copies plus overflow parameter loads. */
export function xaBeA64EmitEntryParams(airFn: unknown, raRes: unknown, locMap: unknown, vmap: unknown, fr: unknown, target: unknown, cloSelfVids: unknown, st: unknown): unknown {
  const params = xaAirFnParams(airFn);
  const liveM = xaBeA64FrLiveM(fr);
  const sp = xaBeA64EntryParamSplit(params, 0n, 0n, 0n, locMap, vmap, liveM, target, null, null);
  const cloPairs = xaBeA64CloSelfPairs(cloSelfVids, locMap, liveM, null);
  const regPairs = xaAppendFast(nth(0n, sp), cloPairs);
  const extras = nth(1n, sp);
  const hasExtraP = nth(2n, sp);
  const movs = ((regPairs === null) ? null : xaAirRaResolveParcopy(regPairs, "x16"));
  if ((pairp(movs) && al_eq(head(movs), sym("err")))) {
    throw new Error(("A64 entry parcopy error: " + nth(1n, movs)));
  } else {
    const st1 = xaBeA64EmitParcopyMovs(movs, fr, st);
    return xaBeA64LoadExtraParams(hasExtraP, extras, fr, st1);
  }
}

/**
 * Width wrapping on GPR
 * Narrow and sign- or zero-extend a GPR via `sbfm`/`ubfm`/`and-bm` for i8, i16, i32, and b1 widths.
 */
export function xaBeA64WrapRegWidth(reg: unknown, wty: unknown, signedP: unknown, st: unknown): unknown {
  if (al_equal(wty, "i8")) {
    return xaBeA64Emit([(al_truthy(signedP) ? sym("sbfm") : sym("ubfm")), reg, reg, 0n, 7n], st);
  } else if (al_equal(wty, "i16")) {
    return xaBeA64Emit([(al_truthy(signedP) ? sym("sbfm") : sym("ubfm")), reg, reg, 0n, 15n], st);
  } else if (al_equal(wty, "i32")) {
    return xaBeA64Emit([(al_truthy(signedP) ? sym("sbfm") : sym("ubfm")), reg, reg, 0n, 31n], st);
  } else if (al_equal(wty, "b1")) {
    return xaBeA64Emit([sym("and-bm"), reg, reg, 0n, 0n], st);
  } else {
    return st;
  }
}

/**
 * Helper for 3-address GPR ALU
 * Lower 3-address GPR ALU ops (`l.add/sub/mul/and/or/xor`), exploiting commuted immediates,
 * 12-bit/shifted ADD/SUB immediates, and ARMv8 logical bitmask encodings before falling back to register ops.
 */
export function xaBeA64EmitAluGpr(rrOp: unknown, kind: unknown, dstXloc: unknown, opA: unknown, opB: unknown, dty: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const swapP = (
    al_eq(xaAirVOpTag(opA), sym("imm-i")) &&
    (
      al_bool((!(al_eq(xaAirVOpTag(opB), sym("imm-i"))))) &&
      (
        al_eq(kind, sym("add")) ||
        (al_eq(kind, sym("and")) || (al_eq(kind, sym("or")) || al_eq(kind, sym("xor"))))
      )
    )
  );
  const lhs = (al_truthy(swapP) ? opB : opA);
  const rhs = (al_truthy(swapP) ? opA : opB);
  const lVarP = al_eq(xaAirVOpTag(lhs), sym("var"));
  const rVarP = al_eq(xaAirVOpTag(rhs), sym("var"));
  const lXloc = (al_truthy(lVarP) ? xaBeA64VregLoc(xaAirVOpArg1(lhs), locMap, vmap, fr) : null);
  const rXloc = (al_truthy(rVarP) ? xaBeA64VregLoc(xaAirVOpArg1(rhs), locMap, vmap, fr) : null);
  const dg = xaBeA64OpGprId(dstXloc);
  const lg = (al_truthy(lVarP) ? xaBeA64OpGprId(lXloc) : -1n);
  const rg = (al_truthy(rVarP) ? xaBeA64OpGprId(rXloc) : -1n);
  const rImmP = al_eq(xaAirVOpTag(rhs), sym("imm-i"));
  const rImm = (al_truthy(rImmP) ? xaAirVOpArg1(rhs) : 0n);
  const isAddsub = (al_eq(kind, sym("add")) || al_eq(kind, sym("sub")));
  const asImm = ((!(al_truthy(rImmP) && al_truthy(isAddsub))) ? null : (((rImm >= 0n) && (rImm <= 4095n)) ? cons((al_eq(kind, sym("add")) ? sym("add-i") : sym("sub-i")), rImm) : (((rImm < 0n) && (rImm >= -4095n)) ? cons((al_eq(kind, sym("add")) ? sym("sub-i") : sym("add-i")), (0n - rImm)) : (((rImm > 0n) && (rImm <= 16773120n) && (al_mod(rImm, 4096n) === 0n)) ? cons((al_eq(kind, sym("add")) ? sym("add-i12") : sym("sub-i12")), al_div(rImm, 4096n)) : (((rImm < 0n) && (rImm >= -16773120n) && (al_mod((0n - rImm), 4096n) === 0n)) ? cons((al_eq(kind, sym("add")) ? sym("sub-i12") : sym("add-i12")), al_div((0n - rImm), 4096n)) : null)))));
  const bm = (
    (al_truthy(rImmP) &&
      (al_eq(kind, sym("and")) || al_eq(kind, sym("or")) || al_eq(kind, sym("xor"))))
      ? xaBeA64EncodeBitmask(rImm)
      : null
  );
  const rD = ((dg >= 0n) ? dg : 16n);
  if ((!(asImm === null))) {
    const ra = ((lg >= 0n) ? lg : 16n);
    const __th_1 = ((lg >= 0n) ? st : xaBeA64LoadOpGpr(lhs, ra, locMap, vmap, fr, null, dataMap, st));
    const __th_2 = xaBeA64Emit([head(asImm), rD, ra, tail(asImm)], __th_1);
    const __th_3 = xaBeA64WrapRegWidth(rD, dty, true, __th_2);
    return xaBeA64StoreGpr(dstXloc, rD, __th_3);
  } else if ((!(bm === null))) {
    const ra = ((lg >= 0n) ? lg : 16n);
    const baseBm = (() => {
      switch (kind) {
        case sym("and"):
        {
          return sym("and-bm");
        }
        case sym("or"):
        {
          return sym("orr-bm");
        }
        default:
        {
          return sym("eor-bm");
        }
      }
    })();
    const bmOp = ((nth(0n, bm) === 1n) ? baseBm : xaBeA64Bm0Op(baseBm));
    const __th_1 = ((lg >= 0n) ? st : xaBeA64LoadOpGpr(lhs, ra, locMap, vmap, fr, null, dataMap, st));
    const __th_2 = xaBeA64Emit([bmOp, rD, ra, nth(1n, bm), nth(2n, bm)], __th_1);
    const __th_3 = xaBeA64WrapRegWidth(rD, dty, true, __th_2);
    return xaBeA64StoreGpr(dstXloc, rD, __th_3);
  } else if (((lg >= 0n) && (rg >= 0n))) {
    const __th_1 = st;
    const __th_2 = xaBeA64Emit([rrOp, rD, lg, rg], __th_1);
    const __th_3 = xaBeA64WrapRegWidth(rD, dty, true, __th_2);
    return xaBeA64StoreGpr(dstXloc, rD, __th_3);
  } else if ((lg >= 0n)) {
    const __th_1 = st;
    const __th_2 = xaBeA64LoadOpGpr(rhs, 16n, locMap, vmap, fr, null, dataMap, __th_1);
    const __th_3 = xaBeA64Emit([rrOp, rD, lg, 16n], __th_2);
    const __th_4 = xaBeA64WrapRegWidth(rD, dty, true, __th_3);
    return xaBeA64StoreGpr(dstXloc, rD, __th_4);
  } else if ((rg >= 0n)) {
    const __th_1 = st;
    const __th_2 = xaBeA64LoadOpGpr(lhs, 16n, locMap, vmap, fr, null, dataMap, __th_1);
    const __th_3 = xaBeA64Emit([rrOp, rD, 16n, rg], __th_2);
    const __th_4 = xaBeA64WrapRegWidth(rD, dty, true, __th_3);
    return xaBeA64StoreGpr(dstXloc, rD, __th_4);
  } else {
    const t0 = xaBeA64PickGprTemp(((dg >= 0n) ? [dg] : null));
    const tmp0 = xaBeA64FrTmp0(fr);
    const __th_1 = st;
    const __th_2 = xaBeA64EmitStoreOff(sym("x"), t0, 29n, tmp0, 17n, __th_1);
    const __th_3 = xaBeA64LoadOpGpr(lhs, t0, locMap, vmap, fr, null, dataMap, __th_2);
    const __th_4 = xaBeA64LoadOpGpr(rhs, 16n, locMap, vmap, fr, null, dataMap, __th_3);
    const __th_5 = xaBeA64Emit([rrOp, rD, t0, 16n], __th_4);
    const __th_6 = xaBeA64WrapRegWidth(rD, dty, true, __th_5);
    const __th_7 = xaBeA64EmitLoadOff(sym("x"), t0, 29n, tmp0, 17n, __th_6);
    return xaBeA64StoreGpr(dstXloc, rD, __th_7);
  }
}

/** Overflow & Carry arithmetic: sets res_dst and NZCV; optionally materializes flag_dst */
export function xaBeA64EmitAluOvfCore(opKind: unknown, dRes: unknown, dFlag: unknown, matFlagP: unknown, opA: unknown, opB: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const dg = xaBeA64OpGprId(dRes);
  const fg = (al_truthy(matFlagP) ? xaBeA64OpGprId(dFlag) : 0n);
  const isMul = al_eq(opKind, sym("mul-ovf"));
  const commP = (
    (al_eq(opKind, sym("add-ovf")) || al_eq(opKind, sym("add-c"))) &&
    (al_eq(xaAirVOpTag(opA), sym("imm-i")) && al_bool((!(al_eq(xaAirVOpTag(opB), sym("imm-i"))))))
  );
  const lhs = (al_truthy(commP) ? opB : opA);
  const rhs = (al_truthy(commP) ? opA : opB);
  const aVarP = al_eq(xaAirVOpTag(lhs), sym("var"));
  const bVarP = al_eq(xaAirVOpTag(rhs), sym("var"));
  const aXloc = (al_truthy(aVarP) ? xaBeA64VregLoc(xaAirVOpArg1(lhs), locMap, vmap, fr) : null);
  const bXloc = (al_truthy(bVarP) ? xaBeA64VregLoc(xaAirVOpArg1(rhs), locMap, vmap, fr) : null);
  const ag = (al_truthy(aVarP) ? xaBeA64OpGprId(aXloc) : -1n);
  const bg = (al_truthy(bVarP) ? xaBeA64OpGprId(bXloc) : -1n);
  const cc = (() => {
    switch (opKind) {
      case sym("add-ovf"):
      case sym("sub-ovf"):
      {
        return "vs";
      }
      case sym("add-c"):
      {
        return "cs";
      }
      case sym("sub-c"):
      {
        return "cc";
      }
      default:
      {
        return "ne";
      }
    }
  })();
  if ((!al_truthy(isMul))) {
    const isAdd = (al_eq(opKind, sym("add-ovf")) || al_eq(opKind, sym("add-c")));
    const isOvf = (al_eq(opKind, sym("add-ovf")) || al_eq(opKind, sym("sub-ovf")));
    const bImmP = al_eq(xaAirVOpTag(rhs), sym("imm-i"));
    const bImm = (al_truthy(bImmP) ? xaAirVOpArg1(rhs) : 0n);
    const immPair = ((!al_truthy(bImmP)) ? null : (((bImm >= 0n) && (bImm <= 4095n)) ? cons((al_truthy(isAdd) ? sym("adds-i") : sym("subs-i")), bImm) : ((al_truthy(isOvf) && (bImm < 0n) && (bImm >= -4095n)) ? cons((al_eq(opKind, sym("add-ovf")) ? sym("subs-i") : sym("adds-i")), (0n - bImm)) : null)));
    const rrOp = (al_truthy(isAdd) ? sym("adds-r") : sym("subs-r"));
    const rRes = ((dg >= 0n) ? dg : 16n);
    const st1 = ((!(immPair === null)) ? (() => {
      const ra = ((ag >= 0n) ? ag : 16n);
      const __th_1 = ((ag >= 0n) ? st : xaBeA64LoadOpGpr(lhs, ra, locMap, vmap, fr, null, dataMap, st));
      return xaBeA64Emit([head(immPair), rRes, ra, tail(immPair)], __th_1);
    })() : (((ag >= 0n) && (bg >= 0n)) ? xaBeA64Emit([rrOp, rRes, ag, bg], st) : ((ag >= 0n) ? (() => {
      const __th_1 = st;
      const __th_2 = xaBeA64LoadOpGpr(rhs, 16n, locMap, vmap, fr, null, dataMap, __th_1);
      return xaBeA64Emit([rrOp, rRes, ag, 16n], __th_2);
    })() : ((bg >= 0n) ? (() => {
      const __th_1 = st;
      const __th_2 = xaBeA64LoadOpGpr(lhs, 16n, locMap, vmap, fr, null, dataMap, __th_1);
      return xaBeA64Emit([rrOp, rRes, 16n, bg], __th_2);
    })() : (() => {
      const t0 = xaBeA64PickGprTemp(((dg >= 0n) ? [dg] : null));
      const tmp0 = xaBeA64FrTmp0(fr);
      const __th_1 = st;
      const __th_2 = xaBeA64EmitStoreOff(sym("x"), t0, 29n, tmp0, 17n, __th_1);
      const __th_3 = xaBeA64LoadOpGpr(lhs, t0, locMap, vmap, fr, null, dataMap, __th_2);
      const __th_4 = xaBeA64LoadOpGpr(rhs, 16n, locMap, vmap, fr, null, dataMap, __th_3);
      const __th_5 = xaBeA64Emit([rrOp, rRes, t0, 16n], __th_4);
      return xaBeA64EmitLoadOff(sym("x"), t0, 29n, tmp0, 17n, __th_5);
    })()))));
    const st2 = ((dg < 0n) ? xaBeA64StoreGpr(dRes, rRes, st1) : st1);
    const st3 = (
      (!al_truthy(matFlagP))
        ? st2
        : (() => {
          const rFlg = ((fg >= 0n) ? fg : 16n);
          const __th_1 = st2;
          const __th_2 = xaBeA64Emit([sym("cset"), rFlg, cc], __th_1);
          return xaBeA64StoreGpr(dFlag, rFlg, __th_2);
        })()
    );
    return cons(cc, st3);
  } else {
    const tmp0 = xaBeA64FrTmp0(fr);
    const tmp1 = xaBeA64FrTmp1(fr);
    const forb0 = (() => {
      const f0 = ((bg >= 0n) ? [bg] : null);
      if ((dg >= 0n)) {
        return cons(dg, f0);
      } else {
        return f0;
      }
    })();
    const t0 = ((ag >= 0n) ? ag : xaBeA64PickGprTemp(forb0));
    const forb1 = ((dg >= 0n) ? [t0, dg] : [t0]);
    const t1 = ((bg >= 0n) ? bg : xaBeA64PickGprTemp(forb1));
    const saveT0 = al_bool((ag < 0n));
    const saveT1 = (al_bool((bg < 0n)) && al_bool((!(t1 === t0))));
    const rRes = ((dg >= 0n) ? dg : 17n);
    const s0 = (al_truthy(saveT0) ? xaBeA64EmitStoreOff(sym("x"), t0, 29n, tmp0, 17n, st) : st);
    const s1 = (al_truthy(saveT1) ? xaBeA64EmitStoreOff(sym("x"), t1, 29n, tmp1, 17n, s0) : s0);
    const s2 = (al_truthy(saveT0) ? xaBeA64LoadOpGpr(opA, t0, locMap, vmap, fr, null, dataMap, s1) : s1);
    const s3 = ((bg < 0n) ? xaBeA64LoadOpGpr(opB, t1, locMap, vmap, fr, null, dataMap, s2) : s2);
    const s4 = (() => {
      const __th_1 = s3;
      const __th_2 = xaBeA64Emit([sym("smulh"), 16n, t0, t1], __th_1);
      const __th_3 = xaBeA64Emit([sym("mul"), rRes, t0, t1], __th_2);
      return xaBeA64Emit([sym("cmp-r-asr63"), 16n, rRes], __th_3);
    })();
    const s5 = (al_truthy(saveT1) ? xaBeA64EmitLoadOff(sym("x"), t1, 29n, tmp1, 17n, s4) : s4);
    const s6 = (al_truthy(saveT0) ? xaBeA64EmitLoadOff(sym("x"), t0, 29n, tmp0, 17n, s5) : s5);
    const s7 = ((dg < 0n) ? xaBeA64StoreGpr(dRes, rRes, s6) : s6);
    const s8 = (
      (!al_truthy(matFlagP))
        ? s7
        : (() => {
          const rFlg = ((fg >= 0n) ? fg : 16n);
          const __th_1 = s7;
          const __th_2 = xaBeA64Emit([sym("cset"), rFlg, "ne"], __th_1);
          return xaBeA64StoreGpr(dFlag, rFlg, __th_2);
        })()
    );
    return cons("ne", s8);
  }
}

export function xaBeA64SwapCc(cc: unknown): unknown {
  if (al_equal(cc, "eq")) {
    return "eq";
  } else if (al_equal(cc, "ne")) {
    return "ne";
  } else if (al_equal(cc, "lt")) {
    return "gt";
  } else if (al_equal(cc, "gt")) {
    return "lt";
  } else if (al_equal(cc, "le")) {
    return "ge";
  } else if (al_equal(cc, "ge")) {
    return "le";
  } else if ((al_equal(cc, "lo") || al_equal(cc, "cc"))) {
    return "hi";
  } else if (al_equal(cc, "hi")) {
    return "lo";
  } else if (al_equal(cc, "ls")) {
    return "hs";
  } else if ((al_equal(cc, "hs") || al_equal(cc, "cs"))) {
    return "ls";
  } else {
    return null;
  }
}

export function xaBeA64EmitCmpFlagsCc(cc0: unknown, forbid: unknown, opA0: unknown, opB0: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const aImm0 = (al_eq(xaAirVOpTag(opA0), sym("imm-i")) ? xaAirVOpArg1(opA0) : null);
  const swapCc = (
    ((!(cc0 === null)) &&
      (!(aImm0 === null)) &&
      numberp(aImm0) &&
      (!f64p(aImm0)) &&
      (aImm0 >= -4095n) &&
      (aImm0 <= 4095n) &&
      al_eq(xaAirVOpTag(opB0), sym("var")))
      ? xaBeA64SwapCc(cc0)
      : null
  );
  const cc = ((swapCc === null) ? cc0 : swapCc);
  const opA = ((swapCc === null) ? opA0 : opB0);
  const opB = ((swapCc === null) ? opB0 : opA0);
  const st1 = xaBeA64EmitCmpFlags(forbid, opA, opB, locMap, vmap, fr, dataMap, st);
  return cons(cc, st1);
}

/** Emit an integer comparison (`cmp-i`, `cmn-i`, or `cmp-r`) into NZCV flags without clobbering live vregs. */
export function xaBeA64EmitCmpFlags(forbid: unknown, opA: unknown, opB: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const aVarP = al_eq(xaAirVOpTag(opA), sym("var"));
  const bVarP = al_eq(xaAirVOpTag(opB), sym("var"));
  const aXloc = (al_truthy(aVarP) ? xaBeA64VregLoc(xaAirVOpArg1(opA), locMap, vmap, fr) : null);
  const bXloc = (al_truthy(bVarP) ? xaBeA64VregLoc(xaAirVOpArg1(opB), locMap, vmap, fr) : null);
  const ag = (al_truthy(aVarP) ? xaBeA64OpGprId(aXloc) : -1n);
  const bg = (al_truthy(bVarP) ? xaBeA64OpGprId(bXloc) : -1n);
  const bImmP = al_eq(xaAirVOpTag(opB), sym("imm-i"));
  const bImm = (al_truthy(bImmP) ? xaAirVOpArg1(opB) : 0n);
  if (((ag >= 0n) && al_truthy(bImmP) && (bImm >= 0n) && (bImm <= 4095n))) {
    return xaBeA64Emit([sym("cmp-i"), ag, bImm], st);
  } else if (((ag >= 0n) && al_truthy(bImmP) && (bImm < 0n) && (bImm >= -4095n))) {
    return xaBeA64Emit([sym("cmn-i"), ag, (0n - bImm)], st);
  } else if (((ag >= 0n) && (bg >= 0n))) {
    return xaBeA64Emit([sym("cmp-r"), ag, bg], st);
  } else if ((ag >= 0n)) {
    const __th_1 = st;
    const __th_2 = xaBeA64LoadOpGpr(opB, 16n, locMap, vmap, fr, null, dataMap, __th_1);
    return xaBeA64Emit([sym("cmp-r"), ag, 16n], __th_2);
  } else if ((al_truthy(bImmP) && (bImm >= 0n) && (bImm <= 4095n))) {
    const __th_1 = st;
    const __th_2 = xaBeA64LoadOpGpr(opA, 16n, locMap, vmap, fr, null, dataMap, __th_1);
    return xaBeA64Emit([sym("cmp-i"), 16n, bImm], __th_2);
  } else if ((al_truthy(bImmP) && (bImm < 0n) && (bImm >= -4095n))) {
    const __th_1 = st;
    const __th_2 = xaBeA64LoadOpGpr(opA, 16n, locMap, vmap, fr, null, dataMap, __th_1);
    return xaBeA64Emit([sym("cmn-i"), 16n, (0n - bImm)], __th_2);
  } else if ((bg >= 0n)) {
    const __th_1 = st;
    const __th_2 = xaBeA64LoadOpGpr(opA, 16n, locMap, vmap, fr, null, dataMap, __th_1);
    return xaBeA64Emit([sym("cmp-r"), 16n, bg], __th_2);
  } else {
    const t0 = xaBeA64PickGprTemp(forbid);
    const tmp0 = xaBeA64FrTmp0(fr);
    const __th_1 = st;
    const __th_2 = xaBeA64EmitStoreOff(sym("x"), t0, 29n, tmp0, 17n, __th_1);
    const __th_3 = xaBeA64LoadOpGpr(opA, t0, locMap, vmap, fr, null, dataMap, __th_2);
    const __th_4 = xaBeA64LoadOpGpr(opB, 16n, locMap, vmap, fr, null, dataMap, __th_3);
    const __th_5 = xaBeA64Emit([sym("cmp-r"), t0, 16n], __th_4);
    return xaBeA64EmitLoadOff(sym("x"), t0, 29n, tmp0, 17n, __th_5);
  }
}

/** Emit an integer comparison and materialize a 0/1 boolean via `cset`. */
export function xaBeA64EmitCmpB1(cc: unknown, dXloc: unknown, opA: unknown, opB: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const dg = xaBeA64OpGprId(dXloc);
  const cres = xaBeA64EmitCmpFlagsCc(cc, ((dg >= 0n) ? [dg] : null), opA, opB, locMap, vmap, fr, dataMap, st);
  const effCc = head(cres);
  const st1 = tail(cres);
  const rD = ((dg >= 0n) ? dg : 16n);
  const __th_1 = st1;
  const __th_2 = xaBeA64Emit([sym("cset"), rD, effCc], __th_1);
  return xaBeA64StoreGpr(dXloc, rD, __th_2);
}

/** Lower shifts with direct GPR sources when no input width normalization is needed. */
export function xaBeA64EmitShift(skind: unknown, dty: unknown, dstXloc: unknown, opA: unknown, opB: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const dg = xaBeA64OpGprId(dstXloc);
  const rD = ((dg >= 0n) ? dg : 16n);
  const isShr = al_equal(skind, "shr");
  const isSar = al_equal(skind, "sar");
  const sub64Rshift = (
    al_truthy((al_truthy(isShr) ? isShr : isSar))
      ? (al_equal(dty, "i8") || (al_equal(dty, "i16") || al_equal(dty, "i32")))
      : null
  );
  const aVarP = al_eq(xaAirVOpTag(opA), sym("var"));
  const bVarP = al_eq(xaAirVOpTag(opB), sym("var"));
  const ag = (al_truthy(aVarP) ? xaBeA64OpGprId(xaBeA64VregLoc(xaAirVOpArg1(opA), locMap, vmap, fr)) : -1n);
  const bg = (al_truthy(bVarP) ? xaBeA64OpGprId(xaBeA64VregLoc(xaAirVOpArg1(opB), locMap, vmap, fr)) : -1n);
  if (al_eq(xaAirVOpTag(opB), sym("imm-i"))) {
    const cnt = al_mod(xaAirVOpArg1(opB), 64n);
    const direct = (al_bool((ag >= 0n)) && (al_bool((!al_truthy(sub64Rshift))) && al_bool((cnt > 0n))));
    const ra = (al_truthy(direct) ? ag : rD);
    const s0 = (al_truthy(direct) ? st : xaBeA64LoadOpGpr(opA, rD, locMap, vmap, fr, null, dataMap, st));
    const s1 = (al_truthy(sub64Rshift) ? xaBeA64WrapRegWidth(rD, dty, isSar, s0) : s0);
    const s2 = ((cnt === 0n) ? s1 : (al_equal(skind, "shl") ? xaBeA64Emit([sym("ubfm"), rD, ra, al_wrap((64n - cnt)), al_wrap((63n - cnt))], s1) : (al_truthy(isShr) ? xaBeA64Emit([sym("ubfm"), rD, ra, cnt, 63n], s1) : xaBeA64Emit([sym("sbfm"), rD, ra, cnt, 63n], s1))));
    const __th_1 = s2;
    const __th_2 = xaBeA64WrapRegWidth(rD, dty, true, __th_1);
    return xaBeA64StoreGpr(dstXloc, rD, __th_2);
  } else {
    const vop = (al_equal(skind, "shl") ? sym("lslv") : (al_truthy(isShr) ? sym("lsrv") : sym("asrv")));
    const rb = ((bg >= 0n) ? bg : 17n);
    const s0 = ((bg < 0n) ? xaBeA64LoadOpGpr(opB, 17n, locMap, vmap, fr, null, dataMap, st) : st);
    const ra = (al_truthy(sub64Rshift) ? 16n : ((ag >= 0n) ? ag : 16n));
    const s1 = (al_truthy(sub64Rshift) ? (() => {
      const __th_1 = s0;
      const __th_2 = xaBeA64LoadOpGpr(opA, 16n, locMap, vmap, fr, null, dataMap, __th_1);
      return xaBeA64WrapRegWidth(16n, dty, isSar, __th_2);
    })() : ((ag < 0n) ? xaBeA64LoadOpGpr(opA, 16n, locMap, vmap, fr, null, dataMap, s0) : s0));
    const s2 = (() => {
      const __th_1 = s1;
      const __th_2 = xaBeA64Emit([vop, rD, ra, rb], __th_1);
      return xaBeA64WrapRegWidth(rD, dty, true, __th_2);
    })();
    return xaBeA64StoreGpr(dstXloc, rD, s2);
  }
}

/** Signed/unsigned div/rem (AArch64 sdiv handles INT64_MIN/-1 -> INT64_MIN directly; must guard div0!) */
export function xaBeA64EmitDivrem(opstr: unknown, d0Ty: unknown, dstXloc: unknown, opA: unknown, opB: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const signedP = (al_equal(opstr, "l.sdiv") || al_equal(opstr, "l.srem"));
  const remP = (al_equal(opstr, "l.srem") || al_equal(opstr, "l.urem"));
  const wty = String(d0Ty);
  const dg = xaBeA64OpGprId(dstXloc);
  const ag = (
    al_eq(xaAirVOpTag(opA), sym("var"))
      ? xaBeA64OpGprId(xaBeA64VregLoc(xaAirVOpArg1(opA), locMap, vmap, fr))
      : -1n
  );
  const bg = (
    al_eq(xaAirVOpTag(opB), sym("var"))
      ? xaBeA64OpGprId(xaBeA64VregLoc(xaAirVOpArg1(opB), locMap, vmap, fr))
      : -1n
  );
  const needT0 = (al_truthy(remP) ? remP : (al_bool((ag < 0n)) || al_bool((bg < 0n))));
  const forb = (() => {
    const f0 = ((dg >= 0n) ? [dg] : null);
    const f1 = ((ag >= 0n) ? cons(ag, f0) : f0);
    if ((bg >= 0n)) {
      return cons(bg, f1);
    } else {
      return f1;
    }
  })();
  const t0 = xaBeA64PickGprTemp(forb);
  const t1 = xaBeA64PickGprTemp(cons(t0, forb));
  const tmp0 = xaBeA64FrTmp0(fr);
  const tmp1 = xaBeA64FrTmp1(fr);
  const ra = (
    ((ag >= 0n) && (!(al_equal(wty, "i8") || al_equal(wty, "i16") || al_equal(wty, "i32"))))
      ? ag
      : t0
  );
  const rb = (
    ((bg >= 0n) && (!(al_equal(wty, "i8") || al_equal(wty, "i16") || al_equal(wty, "i32"))))
      ? bg
      : t1
  );
  const saveT0 = al_bool((!(ra === ag)));
  const saveT1 = al_bool((!(rb === bg)));
  const rD = ((dg >= 0n) ? dg : 16n);
  const s0 = (al_truthy(saveT0) ? xaBeA64EmitStoreOff(sym("x"), ra, 29n, tmp0, 17n, st) : st);
  const s1 = (al_truthy(saveT1) ? xaBeA64EmitStoreOff(sym("x"), rb, 29n, tmp1, 17n, s0) : s0);
  const s2 = (
    al_truthy(saveT0)
      ? (() => {
        const __th_1 = s1;
        const __th_2 = xaBeA64LoadOpGpr(opA, ra, locMap, vmap, fr, null, dataMap, __th_1);
        return xaBeA64WrapRegWidth(ra, wty, signedP, __th_2);
      })()
      : s1
  );
  const s3 = (
    al_truthy(saveT1)
      ? (() => {
        const __th_1 = s2;
        const __th_2 = xaBeA64LoadOpGpr(opB, rb, locMap, vmap, fr, null, dataMap, __th_1);
        return xaBeA64WrapRegWidth(rb, wty, signedP, __th_2);
      })()
      : s2
  );
  const divOp = (al_truthy(signedP) ? sym("sdiv") : sym("udiv"));
  const lzR = xaBeA64NewLbl(".La_divz_", s3);
  const ldivz = head(lzR);
  const s4 = (() => {
    const __th_1 = tail(lzR);
    const __th_2 = xaBeA64Emit([sym("cmp-i"), rb, 0n], __th_1);
    const __th_3 = xaBeA64Emit([sym("bcond"), "eq", ldivz], __th_2);
    const __th_4 = xaBeA64EmitCold([sym("lbl"), ldivz], __th_3);
    return xaBeA64EmitTrapCallCold("rt_div_zero", fr, __th_4);
  })();
  const s5 = (
    al_truthy(remP)
      ? (() => {
        const __th_1 = s4;
        const __th_2 = xaBeA64Emit([divOp, 16n, ra, rb], __th_1);
        return xaBeA64Emit([sym("msub"), rD, 16n, rb, ra], __th_2);
      })()
      : xaBeA64Emit([divOp, rD, ra, rb], s4)
  );
  const s6 = xaBeA64WrapRegWidth(rD, wty, true, s5);
  const s7 = (
    (al_truthy(saveT1) && (!(rb === rD)))
      ? xaBeA64EmitLoadOff(sym("x"), rb, 29n, tmp1, 17n, s6)
      : s6
  );
  const s8 = (
    (al_truthy(saveT0) && (!(ra === rD)))
      ? xaBeA64EmitLoadOff(sym("x"), ra, 29n, tmp0, 17n, s7)
      : s7
  );
  return xaBeA64StoreGpr(dstXloc, rD, s8);
}

/** Compute effective address (base + off) into `addr-reg` (never clobbers addr-reg before reading base/off) */
export function xaBeA64EmitAddrAdd(addrReg: unknown, opBase: unknown, opOff: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const bVarP = al_eq(xaAirVOpTag(opBase), sym("var"));
  const bXloc = (al_truthy(bVarP) ? xaBeA64VregLoc(xaAirVOpArg1(opBase), locMap, vmap, fr) : null);
  const bg = (al_truthy(bVarP) ? xaBeA64OpGprId(bXloc) : -1n);
  const offImmP = al_eq(xaAirVOpTag(opOff), sym("imm-i"));
  const immOff = (al_truthy(offImmP) ? xaAirVOpArg1(opOff) : 0n);
  if (((bg >= 0n) && al_truthy(offImmP))) {
    return xaBeA64EmitAddOff(addrReg, bg, immOff, ((addrReg === 17n) ? 16n : 17n), st);
  } else if (al_truthy(offImmP)) {
    const __th_1 = st;
    const __th_2 = xaBeA64LoadOpGpr(opBase, addrReg, locMap, vmap, fr, null, dataMap, __th_1);
    return xaBeA64EmitAddOff(addrReg, addrReg, immOff, ((addrReg === 17n) ? 16n : 17n), __th_2);
  } else {
    const oVarP = al_eq(xaAirVOpTag(opOff), sym("var"));
    const og = (al_truthy(oVarP) ? xaBeA64OpGprId(xaBeA64VregLoc(xaAirVOpArg1(opOff), locMap, vmap, fr)) : -1n);
    if ((al_truthy(oVarP) && (og >= 0n) && (!(og === addrReg)))) {
      const __th_1 = st;
      const __th_2 = xaBeA64LoadOpGpr(opBase, addrReg, locMap, vmap, fr, null, dataMap, __th_1);
      return xaBeA64Emit([sym("add-r"), addrReg, addrReg, og], __th_2);
    } else {
      const t0 = xaBeA64PickGprTemp(((bg >= 0n) ? [addrReg, bg] : [addrReg]));
      const tmp2 = xaBeA64FrTmp2(fr);
      const __th_1 = st;
      const __th_2 = xaBeA64EmitStoreOff(sym("x"), t0, 29n, tmp2, 17n, __th_1);
      const __th_3 = xaBeA64LoadOpGpr(opOff, t0, locMap, vmap, fr, null, dataMap, __th_2);
      const __th_4 = xaBeA64LoadOpGpr(opBase, addrReg, locMap, vmap, fr, null, dataMap, __th_3);
      const __th_5 = xaBeA64Emit([sym("add-r"), addrReg, addrReg, t0], __th_4);
      return xaBeA64EmitLoadOff(sym("x"), t0, 29n, tmp2, 17n, __th_5);
    }
  }
}

/** Load a typed value (f64/f32/b1/i8/i16/i32/i64/val) from `[base + disp]` with sign extension or b1 normalization. */
export function xaBeA64LoadFromMem(dstXloc: unknown, ty: unknown, baseReg: unknown, disp: unknown, fr: unknown, st: unknown): unknown {
  if (al_equal(ty, "f64")) {
    const dx = xaBeA64OpFprId(dstXloc);
    if ((dx >= 0n)) {
      return xaBeA64EmitLoadOff(sym("d"), dx, baseReg, disp, 17n, st);
    } else {
      const __th_1 = st;
      const __th_2 = xaBeA64EmitLoadOff(sym("x"), 16n, baseReg, disp, 17n, __th_1);
      return xaBeA64StoreGpr(dstXloc, 16n, __th_2);
    }
  } else if (al_equal(ty, "f32")) {
    const dx = xaBeA64OpFprId(dstXloc);
    if ((dx >= 0n)) {
      return xaBeA64EmitLoadOff(sym("s"), dx, baseReg, disp, 17n, st);
    } else {
      const __th_1 = st;
      const __th_2 = xaBeA64EmitLoadOff(sym("w"), 16n, baseReg, disp, 17n, __th_1);
      return xaBeA64StoreGpr(dstXloc, 16n, __th_2);
    }
  } else if (al_equal(ty, "b1")) {
    const dg = xaBeA64OpGprId(dstXloc);
    const rd = ((dg >= 0n) ? dg : 16n);
    const __th_1 = st;
    const __th_2 = xaBeA64EmitLoadOff(sym("b"), rd, baseReg, disp, 17n, __th_1);
    const __th_3 = xaBeA64Emit([sym("cmp-i"), rd, 0n], __th_2);
    const __th_4 = xaBeA64Emit([sym("cset"), rd, "ne"], __th_3);
    return xaBeA64StoreGpr(dstXloc, rd, __th_4);
  } else if ((al_equal(ty, "i8") || al_equal(ty, "i16") || al_equal(ty, "i32"))) {
    const dg = xaBeA64OpGprId(dstXloc);
    const rd = ((dg >= 0n) ? dg : 16n);
    const wk = (al_equal(ty, "i8") ? sym("sb") : (al_equal(ty, "i16") ? sym("sh") : sym("sw")));
    const __th_1 = st;
    const __th_2 = xaBeA64EmitLoadOff(wk, rd, baseReg, disp, 17n, __th_1);
    return xaBeA64StoreGpr(dstXloc, rd, __th_2);
  } else {
    const dg = xaBeA64OpGprId(dstXloc);
    const rd = ((dg >= 0n) ? dg : 16n);
    const __th_1 = st;
    const __th_2 = xaBeA64EmitLoadOff(sym("x"), rd, baseReg, disp, 17n, __th_1);
    return xaBeA64StoreGpr(dstXloc, rd, __th_2);
  }
}

/** Lower `l.load*`: emits zero-offset `ldar-*` for acquire/SC atomics, direct `[base + disp]`, or computed address. */
export function xaBeA64EmitLoadEx(dstXloc: unknown, args: unknown, dty: unknown, atomP: unknown, zextP: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
  const mty = String((al_truthy(hasTy) ? xaAirVOpArg1(head(args)) : dty));
  const rem = (al_truthy(hasTy) ? tail(args) : args);
  const opBase = nth(0n, rem);
  const opOff = nth(1n, rem);
  const bVarP = al_eq(xaAirVOpTag(opBase), sym("var"));
  const bXloc = (al_truthy(bVarP) ? xaBeA64VregLoc(xaAirVOpArg1(opBase), locMap, vmap, fr) : null);
  const bg = (al_truthy(bVarP) ? xaBeA64OpGprId(bXloc) : -1n);
  const offImmP = al_eq(xaAirVOpTag(opOff), sym("imm-i"));
  const oVarP = al_eq(xaAirVOpTag(opOff), sym("var"));
  const og = (al_truthy(oVarP) ? xaBeA64OpGprId(xaBeA64VregLoc(xaAirVOpArg1(opOff), locMap, vmap, fr)) : -1n);
  if (al_truthy(atomP)) {
    const dg = xaBeA64OpGprId(dstXloc);
    const rd = ((dg >= 0n) ? dg : 16n);
    const ldarOp = ((al_equal(mty, "b1") || al_equal(mty, "i8")) ? sym("ldar-b") : (al_equal(mty, "i16") ? sym("ldar-h") : ((al_equal(mty, "i32") || al_equal(mty, "f32")) ? sym("ldar-w") : sym("ldar-x"))));
    const s1 = (() => {
      const __th_1 = st;
      const __th_2 = xaBeA64EmitAddrAdd(16n, opBase, opOff, locMap, vmap, fr, dataMap, __th_1);
      return xaBeA64Emit([ldarOp, rd, 16n], __th_2);
    })();
    const s2 = (al_equal(mty, "b1") ? (() => {
      const __th_1 = s1;
      const __th_2 = xaBeA64Emit([sym("cmp-i"), rd, 0n], __th_1);
      return xaBeA64Emit([sym("cset"), rd, "ne"], __th_2);
    })() : (((!al_truthy(zextP)) && (al_equal(mty, "i8") || al_equal(mty, "i16") || al_equal(mty, "i32"))) ? xaBeA64WrapRegWidth(rd, mty, true, s1) : s1));
    return xaBeA64StoreGpr(dstXloc, rd, s2);
  } else if (((bg >= 0n) && al_truthy(offImmP))) {
    const disp = xaAirVOpArg1(opOff);
    if ((al_truthy(zextP) && (al_equal(mty, "i8") || al_equal(mty, "i16") || al_equal(mty, "i32")))) {
      const dg = xaBeA64OpGprId(dstXloc);
      const rd = ((dg >= 0n) ? dg : 16n);
      const wk = (al_equal(mty, "i8") ? sym("b") : (al_equal(mty, "i16") ? sym("h") : sym("w")));
      const __th_1 = st;
      const __th_2 = xaBeA64EmitLoadOff(wk, rd, bg, disp, 17n, __th_1);
      return xaBeA64StoreGpr(dstXloc, rd, __th_2);
    } else {
      return xaBeA64LoadFromMem(dstXloc, mty, bg, disp, fr, st);
    }
  } else if (al_truthy(xaBeA64RegOffRegsOkP(bg, og))) {
    if ((al_equal(mty, "f64") || al_equal(mty, "f32"))) {
      const dx = xaBeA64OpFprId(dstXloc);
      const fop = (al_equal(mty, "f64") ? sym("ldr-rd") : sym("ldr-rs"));
      const gop = (al_equal(mty, "f64") ? sym("ldr-rx") : sym("ldr-rw"));
      if ((dx >= 0n)) {
        return xaBeA64Emit([fop, dx, bg, og, 0n], st);
      } else {
        const __th_1 = st;
        const __th_2 = xaBeA64Emit([gop, 16n, bg, og, 0n], __th_1);
        return xaBeA64StoreGpr(dstXloc, 16n, __th_2);
      }
    } else if (al_equal(mty, "b1")) {
      const dg = xaBeA64OpGprId(dstXloc);
      const rd = ((dg >= 0n) ? dg : 16n);
      const __th_1 = st;
      const __th_2 = xaBeA64Emit([sym("ldr-rb"), rd, bg, og, 0n], __th_1);
      const __th_3 = xaBeA64Emit([sym("cmp-i"), rd, 0n], __th_2);
      const __th_4 = xaBeA64Emit([sym("cset"), rd, "ne"], __th_3);
      return xaBeA64StoreGpr(dstXloc, rd, __th_4);
    } else {
      const dg = xaBeA64OpGprId(dstXloc);
      const rd = ((dg >= 0n) ? dg : 16n);
      const lop = (al_equal(mty, "i8") ? (al_truthy(zextP) ? sym("ldr-rb") : sym("ldrsb-rx")) : (al_equal(mty, "i16") ? (al_truthy(zextP) ? sym("ldr-rh") : sym("ldrsh-rx")) : (al_equal(mty, "i32") ? (al_truthy(zextP) ? sym("ldr-rw") : sym("ldrsw-rx")) : sym("ldr-rx"))));
      const __th_1 = st;
      const __th_2 = xaBeA64Emit([lop, rd, bg, og, 0n], __th_1);
      return xaBeA64StoreGpr(dstXloc, rd, __th_2);
    }
  } else {
    const s1 = xaBeA64EmitAddrAdd(16n, opBase, opOff, locMap, vmap, fr, dataMap, st);
    if ((al_truthy(zextP) && (al_equal(mty, "i8") || al_equal(mty, "i16") || al_equal(mty, "i32")))) {
      const dg = xaBeA64OpGprId(dstXloc);
      const rd = ((dg >= 0n) ? dg : 16n);
      const wk = (al_equal(mty, "i8") ? sym("b") : (al_equal(mty, "i16") ? sym("h") : sym("w")));
      const __th_1 = s1;
      const __th_2 = xaBeA64EmitLoadOff(wk, rd, 16n, 0n, 17n, __th_1);
      return xaBeA64StoreGpr(dstXloc, rd, __th_2);
    } else {
      return xaBeA64LoadFromMem(dstXloc, mty, 16n, 0n, fr, s1);
    }
  }
}

export function xaBeA64EmitLoad(dstXloc: unknown, args: unknown, dty: unknown, atomP: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  return xaBeA64EmitLoadEx(dstXloc, args, dty, atomP, null, locMap, vmap, fr, dataMap, st);
}

/** Load an operand into an FPR using `tmp-gpr` for constants, narrowing f64 immediates via `fcvt-sd` for f32. */
export function xaBeA64LoadOpFprTypedWithTmp(op: unknown, ety: unknown, freg: unknown, tmpGpr: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const st1 = xaBeA64LoadOpFprWithTmp(op, freg, tmpGpr, locMap, vmap, fr, dataMap, st);
  if ((al_equal(ety, "f32") && (!(al_eq(xaAirVOpTag(op), sym("var")))))) {
    return xaBeA64Emit([sym("fcvt-sd"), freg, freg], st1);
  } else {
    return st1;
  }
}

/** Load an operand into an FPR with f32 immediate narrowing, using default scratch `x16`. */
export function xaBeA64LoadOpFprTyped(op: unknown, ety: unknown, freg: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  return xaBeA64LoadOpFprTypedWithTmp(op, ety, freg, 16n, locMap, vmap, fr, dataMap, st);
}

/** Store a typed value to `[base + disp]`, emitting `stlr-*` for release/SC atomics without clobbering `base`. */
export function xaBeA64StoreToMem(ty: unknown, baseReg: unknown, disp: unknown, opVal: unknown, atomP: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const vVarP = al_eq(xaAirVOpTag(opVal), sym("var"));
  const vXloc = (al_truthy(vVarP) ? xaBeA64VregLoc(xaAirVOpArg1(opVal), locMap, vmap, fr) : null);
  const vg = (al_truthy(vVarP) ? xaBeA64OpGprId(vXloc) : -1n);
  const vx = (al_truthy(vVarP) ? xaBeA64OpFprId(vXloc) : -1n);
  const ctmp = ((baseReg === 16n) ? 17n : 16n);
  if (al_truthy(atomP)) {
    const areg = ((baseReg === 17n) ? 16n : 17n);
    const stlrOp = ((al_equal(ty, "b1") || al_equal(ty, "i8")) ? sym("stlr-b") : (al_equal(ty, "i16") ? sym("stlr-h") : ((al_equal(ty, "i32") || al_equal(ty, "f32")) ? sym("stlr-w") : sym("stlr-x"))));
    const t0 = xaBeA64PickGprTemp([baseReg]);
    const tmp1 = xaBeA64FrTmp1(fr);
    const s0 = xaBeA64EmitStoreOff(sym("x"), t0, 29n, tmp1, 17n, st);
    const s1 = (al_equal(ty, "f32") ? (() => {
      const __th_1 = s0;
      const __th_2 = xaBeA64LoadOpFprTypedWithTmp(opVal, "f32", 30n, ctmp, locMap, vmap, fr, dataMap, __th_1);
      return xaBeA64Emit([sym("fmov-xs"), t0, 30n], __th_2);
    })() : (al_equal(ty, "f64") ? (() => {
      const __th_1 = s0;
      const __th_2 = xaBeA64LoadOpFprWithTmp(opVal, 30n, ctmp, locMap, vmap, fr, dataMap, __th_1);
      return xaBeA64Emit([sym("fmov-xd"), t0, 30n], __th_2);
    })() : xaBeA64LoadOpGpr(opVal, t0, locMap, vmap, fr, null, dataMap, s0)));
    const s2 = (
      al_equal(ty, "b1")
        ? (() => {
          const __th_1 = s1;
          const __th_2 = xaBeA64Emit([sym("cmp-i"), t0, 0n], __th_1);
          return xaBeA64Emit([sym("cset"), t0, "ne"], __th_2);
        })()
        : s1
    );
    const __th_1 = s2;
    const __th_2 = xaBeA64EmitAddOff(areg, baseReg, disp, ((areg === 17n) ? 16n : 17n), __th_1);
    const __th_3 = xaBeA64Emit([stlrOp, t0, areg], __th_2);
    return xaBeA64EmitLoadOff(sym("x"), t0, 29n, tmp1, 17n, __th_3);
  } else if (al_equal(ty, "f64")) {
    if ((vx >= 0n)) {
      return xaBeA64EmitStoreOff(sym("d"), vx, baseReg, disp, ((baseReg === 17n) ? 16n : 17n), st);
    } else {
      const __th_1 = st;
      const __th_2 = xaBeA64LoadOpFprWithTmp(opVal, 30n, ctmp, locMap, vmap, fr, dataMap, __th_1);
      return xaBeA64EmitStoreOff(sym("d"), 30n, baseReg, disp, ((baseReg === 17n) ? 16n : 17n), __th_2);
    }
  } else if (al_equal(ty, "f32")) {
    if ((vx >= 0n)) {
      return xaBeA64EmitStoreOff(sym("s"), vx, baseReg, disp, ((baseReg === 17n) ? 16n : 17n), st);
    } else {
      const __th_1 = st;
      const __th_2 = xaBeA64LoadOpFprTypedWithTmp(opVal, "f32", 30n, ctmp, locMap, vmap, fr, dataMap, __th_1);
      return xaBeA64EmitStoreOff(sym("s"), 30n, baseReg, disp, ((baseReg === 17n) ? 16n : 17n), __th_2);
    }
  } else if (al_equal(ty, "b1")) {
    const th = ((baseReg === 17n) ? 16n : 17n);
    if ((!(baseReg === 16n))) {
      const __th_1 = st;
      const __th_2 = xaBeA64LoadOpGpr(opVal, 16n, locMap, vmap, fr, null, dataMap, __th_1);
      const __th_3 = xaBeA64Emit([sym("cmp-i"), 16n, 0n], __th_2);
      const __th_4 = xaBeA64Emit([sym("cset"), 16n, "ne"], __th_3);
      return xaBeA64EmitStoreOff(sym("b"), 16n, baseReg, disp, 17n, __th_4);
    } else {
      const t0 = xaBeA64PickGprTemp([baseReg]);
      const tmp1 = xaBeA64FrTmp1(fr);
      const __th_1 = st;
      const __th_2 = xaBeA64EmitStoreOff(sym("x"), t0, 29n, tmp1, 17n, __th_1);
      const __th_3 = xaBeA64LoadOpGpr(opVal, t0, locMap, vmap, fr, null, dataMap, __th_2);
      const __th_4 = xaBeA64Emit([sym("cmp-i"), t0, 0n], __th_3);
      const __th_5 = xaBeA64Emit([sym("cset"), t0, "ne"], __th_4);
      const __th_6 = xaBeA64EmitStoreOff(sym("b"), t0, baseReg, disp, th, __th_5);
      return xaBeA64EmitLoadOff(sym("x"), t0, 29n, tmp1, 17n, __th_6);
    }
  } else {
    const wk = (al_equal(ty, "i8") ? sym("b") : (al_equal(ty, "i16") ? sym("h") : (al_equal(ty, "i32") ? sym("w") : sym("x"))));
    const th = ((baseReg === 17n) ? 16n : 17n);
    if ((vg >= 0n)) {
      return xaBeA64EmitStoreOff(wk, vg, baseReg, disp, th, st);
    } else if ((al_eq(xaAirVOpTag(opVal), sym("imm-i")) && al_equal(xaAirVOpArg1(opVal), 0n))) {
      return xaBeA64EmitStoreOff(wk, 31n, baseReg, disp, th, st);
    } else if ((!(baseReg === 16n))) {
      const __th_1 = st;
      const __th_2 = xaBeA64LoadOpGpr(opVal, 16n, locMap, vmap, fr, null, dataMap, __th_1);
      return xaBeA64EmitStoreOff(wk, 16n, baseReg, disp, 17n, __th_2);
    } else if ((al_truthy(xaBeA64OffDirectP(disp, xaBeA64WkScale(wk))) &&
      (al_eq(xaAirVOpTag(opVal), sym("imm-i")) || al_eq(xaAirVOpTag(opVal), sym("imm-nil"))))) {
      const __th_1 = st;
      const __th_2 = xaBeA64LoadOpGpr(opVal, 17n, locMap, vmap, fr, null, dataMap, __th_1);
      return xaBeA64EmitStoreOff(wk, 17n, baseReg, disp, 17n, __th_2);
    } else {
      const t0 = xaBeA64PickGprTemp([baseReg]);
      const tmp1 = xaBeA64FrTmp1(fr);
      const __th_1 = st;
      const __th_2 = xaBeA64EmitStoreOff(sym("x"), t0, 29n, tmp1, 17n, __th_1);
      const __th_3 = xaBeA64LoadOpGpr(opVal, t0, locMap, vmap, fr, null, dataMap, __th_2);
      const __th_4 = xaBeA64EmitStoreOff(wk, t0, baseReg, disp, th, __th_3);
      return xaBeA64EmitLoadOff(sym("x"), t0, 29n, tmp1, 17n, __th_4);
    }
  }
}

/** Lower `l.store` / `l.store.rel` / `l.store.sc` via direct `[base + disp]` or computed address in `x16`. */
export function xaBeA64EmitStore(args: unknown, atomP: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
  const rem = (al_truthy(hasTy) ? tail(args) : args);
  const opBase = nth(0n, rem);
  const opOff = nth(1n, rem);
  const opVal = nth(2n, rem);
  const mty = String((al_truthy(hasTy) ? xaAirVOpArg1(head(args)) : (al_eq(xaAirVOpTag(opVal), sym("var")) ? (vmap.has(xaAirVOpArg1(opVal)) ? "val" : "i64") : "i64")));
  const bVarP = al_eq(xaAirVOpTag(opBase), sym("var"));
  const bXloc = (al_truthy(bVarP) ? xaBeA64VregLoc(xaAirVOpArg1(opBase), locMap, vmap, fr) : null);
  const bg = (al_truthy(bVarP) ? xaBeA64OpGprId(bXloc) : -1n);
  const offImmP = al_eq(xaAirVOpTag(opOff), sym("imm-i"));
  const oVarP = al_eq(xaAirVOpTag(opOff), sym("var"));
  const og = (al_truthy(oVarP) ? xaBeA64OpGprId(xaBeA64VregLoc(xaAirVOpArg1(opOff), locMap, vmap, fr)) : -1n);
  if (((bg >= 0n) && al_truthy(offImmP) && (!al_truthy(atomP)))) {
    return xaBeA64StoreToMem(mty, bg, xaAirVOpArg1(opOff), opVal, null, locMap, vmap, fr, dataMap, st);
  } else if (((!al_truthy(atomP)) &&
    al_truthy(xaBeA64RegOffRegsOkP(bg, og)) &&
    (!(al_equal(mty, "b1"))) &&
    (!(al_equal(mty, "f64"))) &&
    (!(al_equal(mty, "f32"))))) {
    const vVarP = al_eq(xaAirVOpTag(opVal), sym("var"));
    const vg = (al_truthy(vVarP) ? xaBeA64OpGprId(xaBeA64VregLoc(xaAirVOpArg1(opVal), locMap, vmap, fr)) : -1n);
    const sop = (al_equal(mty, "i8") ? sym("str-rb") : (al_equal(mty, "i16") ? sym("str-rh") : (al_equal(mty, "i32") ? sym("str-rw") : sym("str-rx"))));
    if ((vg >= 0n)) {
      return xaBeA64Emit([sop, vg, bg, og, 0n], st);
    } else if ((al_eq(xaAirVOpTag(opVal), sym("imm-i")) && al_equal(xaAirVOpArg1(opVal), 0n))) {
      return xaBeA64Emit([sop, 31n, bg, og, 0n], st);
    } else {
      const __th_1 = st;
      const __th_2 = xaBeA64LoadOpGpr(opVal, 16n, locMap, vmap, fr, null, dataMap, __th_1);
      return xaBeA64Emit([sop, 16n, bg, og, 0n], __th_2);
    }
  } else {
    const __th_1 = st;
    const __th_2 = xaBeA64EmitAddrAdd(16n, opBase, opOff, locMap, vmap, fr, dataMap, __th_1);
    return xaBeA64StoreToMem(mty, 16n, 0n, opVal, atomP, locMap, vmap, fr, dataMap, __th_2);
  }
}

/** Compute indexed byte address `base + idx * scale + disp` into `areg` without clobbering live vregs. */
export function xaBeA64EmitIdxAddr(areg: unknown, opBase: unknown, opIdx: unknown, opSc: unknown, opDisp: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const bVarP = al_eq(xaAirVOpTag(opBase), sym("var"));
  const bg = (
    al_truthy(bVarP)
      ? xaBeA64OpGprId(xaBeA64VregLoc(xaAirVOpArg1(opBase), locMap, vmap, fr))
      : -1n
  );
  const scVarP = (al_bool((!(opSc === null))) && al_eq(xaAirVOpTag(opSc), sym("var")));
  const sg = (al_truthy(scVarP) ? xaBeA64OpGprId(xaBeA64VregLoc(xaAirVOpArg1(opSc), locMap, vmap, fr)) : -1n);
  const dispVarP = (al_bool((!(opDisp === null))) && al_eq(xaAirVOpTag(opDisp), sym("var")));
  const dg = (
    al_truthy(dispVarP)
      ? xaBeA64OpGprId(xaBeA64VregLoc(xaAirVOpArg1(opDisp), locMap, vmap, fr))
      : -1n
  );
  const scImmP = (al_bool((!(opSc === null))) && al_eq(xaAirVOpTag(opSc), sym("imm-i")));
  const scVal = ((opSc === null) ? 8n : (al_truthy(scImmP) ? xaAirVOpArg1(opSc) : -1n));
  const dispImmP = (al_bool((opDisp === null)) || al_eq(xaAirVOpTag(opDisp), sym("imm-i")));
  const dispVal = (((!(opDisp === null)) && al_truthy(dispImmP)) ? xaAirVOpArg1(opDisp) : 0n);
  const forb0 = ((bg >= 0n) ? [areg, bg] : [areg]);
  const forb1 = ((sg >= 0n) ? cons(sg, forb0) : forb0);
  const forb = ((dg >= 0n) ? cons(dg, forb1) : forb1);
  const t0 = xaBeA64PickGprTemp(forb);
  const tmp1 = xaBeA64FrTmp1(fr);
  const s0 = xaBeA64EmitStoreOff(sym("x"), t0, 29n, tmp1, 17n, st);
  const s1 = xaBeA64LoadOpGpr(opIdx, t0, locMap, vmap, fr, null, dataMap, s0);
  const s2 = ((scVal === 1n) ? s1 : ((scVal === 2n) ? xaBeA64Emit([sym("ubfm"), t0, t0, 63n, 62n], s1) : ((scVal === 4n) ? xaBeA64Emit([sym("ubfm"), t0, t0, 62n, 61n], s1) : ((scVal === 8n) ? xaBeA64Emit([sym("ubfm"), t0, t0, 61n, 60n], s1) : ((scVal >= 0n) ? (() => {
    const __th_1 = s1;
    const __th_2 = xaBeA64EmitImm64(17n, scVal, __th_1);
    return xaBeA64Emit([sym("mul"), t0, t0, 17n], __th_2);
  })() : (() => {
    const __th_1 = s1;
    const __th_2 = xaBeA64LoadOpGpr(opSc, 17n, locMap, vmap, fr, null, dataMap, __th_1);
    return xaBeA64Emit([sym("mul"), t0, t0, 17n], __th_2);
  })())))));
  const s3 = (
    ((!(opDisp === null)) && (!al_truthy(dispImmP)))
      ? (() => {
        const __th_1 = s2;
        const __th_2 = xaBeA64LoadOpGpr(opDisp, 17n, locMap, vmap, fr, null, dataMap, __th_1);
        return xaBeA64Emit([sym("add-r"), t0, t0, 17n], __th_2);
      })()
      : s2
  );
  const s4 = (() => {
    const __th_1 = s3;
    const __th_2 = xaBeA64LoadOpGpr(opBase, areg, locMap, vmap, fr, null, dataMap, __th_1);
    return xaBeA64Emit([sym("add-r"), areg, areg, t0], __th_2);
  })();
  const s5 = (
    (al_truthy(dispImmP) && (!(al_equal(dispVal, 0n))))
      ? xaBeA64EmitAddOff(areg, areg, dispVal, 17n, s4)
      : s4
  );
  return xaBeA64EmitLoadOff(sym("x"), t0, 29n, tmp1, 17n, s5);
}

/** Test whether an optional indexed-memory displacement operand is absent or immediate zero. */
export function xaBeA64ZeroDispP(opDisp: unknown): unknown {
  return (
    al_bool((opDisp === null)) ||
    (al_eq(xaAirVOpTag(opDisp), sym("imm-i")) && al_bool((xaAirVOpArg1(opDisp) === 0n)))
  );
}

/** Extract an i32-bounded immediate displacement for indexed addressing, or nil if dynamic. */
export function xaBeA64DispImm(opDisp: unknown): unknown {
  if ((opDisp === null)) {
    return 0n;
  } else if ((al_eq(xaAirVOpTag(opDisp), sym("imm-i")) && al_truthy(xaBeA64I32Fits(xaAirVOpArg1(opDisp))))) {
    return xaAirVOpArg1(opDisp);
  } else {
    return null;
  }
}

/** Extract an immediate index scale factor (defaulting to 8 when omitted), or -1 if dynamic. */
export function xaBeA64ImmScale(opSc: unknown): unknown {
  if ((opSc === null)) {
    return 8n;
  } else if (al_eq(xaAirVOpTag(opSc), sym("imm-i"))) {
    return xaAirVOpArg1(opSc);
  } else {
    return -1n;
  }
}

/** Verify base and index GPRs are valid non-scratch registers (0..30 excluding x16/x17) for register-offset loads/stores. */
export function xaBeA64RegOffRegsOkP(bg: unknown, ig: unknown): unknown {
  return (
    al_bool((bg >= 0n)) &&
    (
      al_bool((bg <= 30n)) &&
      (
        al_bool((!(bg === 16n))) &&
        (
          al_bool((!(bg === 17n))) &&
          (
            al_bool((ig >= 0n)) &&
            (al_bool((ig <= 30n)) && (al_bool((!(ig === 16n))) && al_bool((!(ig === 17n)))))
          )
        )
      )
    )
  );
}

/** Return the natural byte width (1, 2, 4, or 8) of an AIR scalar memory type. */
export function xaBeA64MtyAccessSize(mty: unknown): unknown {
  if ((al_equal(mty, "f64") || al_equal(mty, "i64") || al_equal(mty, "val") || al_equal(mty, "ptr"))) {
    return 8n;
  } else if ((al_equal(mty, "f32") || al_equal(mty, "i32"))) {
    return 4n;
  } else if (al_equal(mty, "i16")) {
    return 2n;
  } else if ((al_equal(mty, "i8") || al_equal(mty, "b1"))) {
    return 1n;
  } else {
    return 8n;
  }
}

/** Lower `l.loadx` using native AArch64 `[Xn, Xm, LSL #scale]` register-offset loads when scale is 1 or access-size. */
export function xaBeA64EmitLoadxEx(dstXloc: unknown, args: unknown, dty: unknown, zextP: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
  const mty = String((al_truthy(hasTy) ? xaAirVOpArg1(head(args)) : dty));
  const rem = (al_truthy(hasTy) ? tail(args) : args);
  const opBase = nth(0n, rem);
  const opIdx = nth(1n, rem);
  const nrem = xaListLen(rem);
  const opSc = ((nrem >= 3n) ? nth(2n, rem) : null);
  const opDisp = ((nrem >= 4n) ? nth(3n, rem) : null);
  const bg = (
    al_eq(xaAirVOpTag(opBase), sym("var"))
      ? xaBeA64OpGprId(xaBeA64VregLoc(xaAirVOpArg1(opBase), locMap, vmap, fr))
      : -1n
  );
  const ig = (
    al_eq(xaAirVOpTag(opIdx), sym("var"))
      ? xaBeA64OpGprId(xaBeA64VregLoc(xaAirVOpArg1(opIdx), locMap, vmap, fr))
      : -1n
  );
  const scVal = xaBeA64ImmScale(opSc);
  const asz = xaBeA64MtyAccessSize(mty);
  const dispVal = xaBeA64DispImm(opDisp);
  const regoffOk = (
    al_truthy(xaBeA64RegOffRegsOkP(bg, ig))
      ? (al_bool((!(dispVal === null))) && (al_bool((scVal === 1n)) || al_bool((scVal === asz))))
      : null
  );
  const sbit = ((scVal === 1n) ? 0n : 1n);
  if (al_truthy(regoffOk)) {
    const hasDisp = al_bool((!(dispVal === 0n)));
    const base = (al_truthy(hasDisp) ? 16n : bg);
    const st0 = (al_truthy(hasDisp) ? xaBeA64EmitAddOff(16n, bg, dispVal, 17n, st) : st);
    if ((al_equal(mty, "f64") || al_equal(mty, "f32"))) {
      const dx = xaBeA64OpFprId(dstXloc);
      const fop = (al_equal(mty, "f64") ? sym("ldr-rd") : sym("ldr-rs"));
      const gop = (al_equal(mty, "f64") ? sym("ldr-rx") : sym("ldr-rw"));
      if ((dx >= 0n)) {
        return xaBeA64Emit([fop, dx, base, ig, sbit], st0);
      } else {
        const __th_1 = st0;
        const __th_2 = xaBeA64Emit([gop, 16n, base, ig, sbit], __th_1);
        return xaBeA64StoreGpr(dstXloc, 16n, __th_2);
      }
    } else if (al_equal(mty, "b1")) {
      const dg = xaBeA64OpGprId(dstXloc);
      const rd = ((dg >= 0n) ? dg : 16n);
      const __th_1 = st0;
      const __th_2 = xaBeA64Emit([sym("ldr-rb"), rd, base, ig, 0n], __th_1);
      const __th_3 = xaBeA64Emit([sym("cmp-i"), rd, 0n], __th_2);
      const __th_4 = xaBeA64Emit([sym("cset"), rd, "ne"], __th_3);
      return xaBeA64StoreGpr(dstXloc, rd, __th_4);
    } else {
      const dg = xaBeA64OpGprId(dstXloc);
      const rd = ((dg >= 0n) ? dg : 16n);
      const lop = (al_equal(mty, "i8") ? (al_truthy(zextP) ? sym("ldr-rb") : sym("ldrsb-rx")) : (al_equal(mty, "i16") ? (al_truthy(zextP) ? sym("ldr-rh") : sym("ldrsh-rx")) : (al_equal(mty, "i32") ? (al_truthy(zextP) ? sym("ldr-rw") : sym("ldrsw-rx")) : sym("ldr-rx"))));
      const __th_1 = st0;
      const __th_2 = xaBeA64Emit([lop, rd, base, ig, sbit], __th_1);
      return xaBeA64StoreGpr(dstXloc, rd, __th_2);
    }
  } else {
    const s1 = xaBeA64EmitIdxAddr(16n, opBase, opIdx, opSc, opDisp, locMap, vmap, fr, dataMap, st);
    if ((al_truthy(zextP) && (al_equal(mty, "i8") || al_equal(mty, "i16") || al_equal(mty, "i32")))) {
      const dg = xaBeA64OpGprId(dstXloc);
      const rd = ((dg >= 0n) ? dg : 16n);
      const wk = (al_equal(mty, "i8") ? sym("b") : (al_equal(mty, "i16") ? sym("h") : sym("w")));
      const __th_1 = s1;
      const __th_2 = xaBeA64EmitLoadOff(wk, rd, 16n, 0n, 17n, __th_1);
      return xaBeA64StoreGpr(dstXloc, rd, __th_2);
    } else {
      return xaBeA64LoadFromMem(dstXloc, mty, 16n, 0n, fr, s1);
    }
  }
}

export function xaBeA64EmitLoadx(dstXloc: unknown, args: unknown, dty: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  return xaBeA64EmitLoadxEx(dstXloc, args, dty, null, locMap, vmap, fr, dataMap, st);
}

/** Lower `l.storex` using native AArch64 `[Xn, Xm, LSL #scale]` register-offset stores when scale is 1 or access-size. */
export function xaBeA64EmitStorex(args: unknown, valtbl: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
  const rem = (al_truthy(hasTy) ? tail(args) : args);
  const opBase = nth(0n, rem);
  const opIdx = nth(1n, rem);
  const nrem = xaListLen(rem);
  const opVal = head(reverse(rem));
  const vty = xaAirVOpType(opVal, valtbl);
  const mty = String((al_truthy(hasTy) ? xaAirVOpArg1(head(args)) : ((!(vty === null)) ? vty : "i64")));
  const opSc = ((nrem >= 4n) ? nth(2n, rem) : null);
  const opDisp = ((nrem >= 5n) ? nth(3n, rem) : null);
  const bg = (
    al_eq(xaAirVOpTag(opBase), sym("var"))
      ? xaBeA64OpGprId(xaBeA64VregLoc(xaAirVOpArg1(opBase), locMap, vmap, fr))
      : -1n
  );
  const ig = (
    al_eq(xaAirVOpTag(opIdx), sym("var"))
      ? xaBeA64OpGprId(xaBeA64VregLoc(xaAirVOpArg1(opIdx), locMap, vmap, fr))
      : -1n
  );
  const scVal = xaBeA64ImmScale(opSc);
  const asz = xaBeA64MtyAccessSize(mty);
  const dispVal = xaBeA64DispImm(opDisp);
  const regoffOk = (
    al_truthy(xaBeA64RegOffRegsOkP(bg, ig))
      ? (al_bool((!(dispVal === null))) && (al_bool((scVal === 1n)) || al_bool((scVal === asz))))
      : null
  );
  const sbit = ((scVal === 1n) ? 0n : 1n);
  if (al_truthy(regoffOk)) {
    const hasDisp = al_bool((!(dispVal === 0n)));
    const base = (al_truthy(hasDisp) ? 16n : bg);
    const vVarP = al_eq(xaAirVOpTag(opVal), sym("var"));
    const vXloc = (al_truthy(vVarP) ? xaBeA64VregLoc(xaAirVOpArg1(opVal), locMap, vmap, fr) : null);
    const vg = (al_truthy(vVarP) ? xaBeA64OpGprId(vXloc) : -1n);
    const vx = (al_truthy(vVarP) ? xaBeA64OpFprId(vXloc) : -1n);
    const vtmp = (al_truthy(hasDisp) ? 17n : 16n);
    if ((al_equal(mty, "f64") || al_equal(mty, "f32"))) {
      const fop = (al_equal(mty, "f64") ? sym("str-rd") : sym("str-rs"));
      if ((vx >= 0n)) {
        const st0 = (al_truthy(hasDisp) ? xaBeA64EmitAddOff(16n, bg, dispVal, 17n, st) : st);
        return xaBeA64Emit([fop, vx, base, ig, sbit], st0);
      } else {
        const st0 = xaBeA64LoadOpFprTypedWithTmp(opVal, mty, 30n, 16n, locMap, vmap, fr, dataMap, st);
        const __th_1 = (al_truthy(hasDisp) ? xaBeA64EmitAddOff(16n, bg, dispVal, 17n, st0) : st0);
        return xaBeA64Emit([fop, 30n, base, ig, sbit], __th_1);
      }
    } else if (al_equal(mty, "b1")) {
      const st0 = (() => {
        const __th_1 = st;
        const __th_2 = xaBeA64LoadOpGpr(opVal, vtmp, locMap, vmap, fr, null, dataMap, __th_1);
        const __th_3 = xaBeA64Emit([sym("cmp-i"), vtmp, 0n], __th_2);
        return xaBeA64Emit([sym("cset"), vtmp, "ne"], __th_3);
      })();
      const __th_1 = (al_truthy(hasDisp) ? xaBeA64EmitAddOff(16n, bg, dispVal, 17n, st0) : st0);
      return xaBeA64Emit([sym("str-rb"), vtmp, base, ig, 0n], __th_1);
    } else {
      const sop = (al_equal(mty, "i8") ? sym("str-rb") : (al_equal(mty, "i16") ? sym("str-rh") : (al_equal(mty, "i32") ? sym("str-rw") : sym("str-rx"))));
      if ((vg >= 0n)) {
        const st0 = (al_truthy(hasDisp) ? xaBeA64EmitAddOff(16n, bg, dispVal, 17n, st) : st);
        return xaBeA64Emit([sop, vg, base, ig, sbit], st0);
      } else {
        const st0 = xaBeA64LoadOpGpr(opVal, vtmp, locMap, vmap, fr, null, dataMap, st);
        const __th_1 = (al_truthy(hasDisp) ? xaBeA64EmitAddOff(16n, bg, dispVal, 17n, st0) : st0);
        return xaBeA64Emit([sop, vtmp, base, ig, sbit], __th_1);
      }
    }
  } else {
    const __th_1 = st;
    const __th_2 = xaBeA64EmitIdxAddr(16n, opBase, opIdx, opSc, opDisp, locMap, vmap, fr, dataMap, __th_1);
    return xaBeA64StoreToMem(mty, 16n, 0n, opVal, null, locMap, vmap, fr, dataMap, __th_2);
  }
}

/**
 * Lower `l.store.wb`: write slot, fast-skip fixnums/nil and nursery-only writes when no arena is active,
 * and call `rt_rem_slot` only for old-gen or arena-active pointer writes.
 */
export function xaBeA64EmitStoreWb(args: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
  const rem = (al_truthy(hasTy) ? tail(args) : args);
  const opBase = nth(0n, rem);
  const opOff = nth(1n, rem);
  const opVal = nth(2n, rem);
  const vVarP = al_eq(xaAirVOpTag(opVal), sym("var"));
  const vg = (al_truthy(vVarP) ? xaBeA64OpGprId(xaBeA64VregLoc(xaAirVOpArg1(opVal), locMap, vmap, fr)) : -1n);
  const tmp0 = xaBeA64FrTmp0(fr);
  const lskipR = xaBeA64NewLbl(".Lwbs_", st);
  const lskip = head(lskipR);
  const lcallR = xaBeA64NewLbl(".Lwbc_", tail(lskipR));
  const lcall = head(lcallR);
  const st1 = (
    (vg === 0n)
      ? (() => {
        const __th_1 = tail(lcallR);
        const __th_2 = xaBeA64EmitStoreOff(sym("x"), 0n, 29n, tmp0, 17n, __th_1);
        const __th_3 = xaBeA64EmitAddrAdd(0n, opBase, opOff, locMap, vmap, fr, dataMap, __th_2);
        return xaBeA64EmitLoadOff(sym("x"), 1n, 29n, tmp0, 17n, __th_3);
      })()
      : (() => {
        const __th_1 = tail(lcallR);
        const __th_2 = xaBeA64EmitAddrAdd(0n, opBase, opOff, locMap, vmap, fr, dataMap, __th_1);
        return xaBeA64LoadOpGpr(opVal, 1n, locMap, vmap, fr, null, dataMap, __th_2);
      })()
  );
  const __th_1 = st1;
  const __th_2 = xaBeA64Emit([sym("str-x"), 1n, 0n, 0n], __th_1);
  const __th_3 = xaBeA64Emit([sym("tst-bm"), 1n, 0n, 2n], __th_2);
  const __th_4 = xaBeA64Emit([sym("bcond"), "eq", lskip], __th_3);
  const __th_5 = xaBeA64Emit([sym("cmp-i"), 1n, 7n], __th_4);
  const __th_6 = xaBeA64Emit([sym("bcond"), "eq", lskip], __th_5);
  const __th_7 = xaBeA64Emit([sym("ldr-x"), 16n, 28n, 16n], __th_6);
  const __th_8 = xaBeA64Emit([sym("sub-r"), 16n, 0n, 16n], __th_7);
  const __th_9 = xaBeA64Emit([sym("ldr-x"), 17n, 28n, 32n], __th_8);
  const __th_10 = xaBeA64Emit([sym("cmp-r"), 16n, 17n], __th_9);
  const __th_11 = xaBeA64Emit([sym("bcond"), "cs", lcall], __th_10);
  const __th_12 = xaBeA64EmitLoadOff(sym("x"), 16n, 28n, 65496n, 17n, __th_11);
  const __th_13 = xaBeA64Emit([sym("cbnz"), 16n, lcall], __th_12);
  const __th_14 = xaBeA64Emit([sym("lbl"), lskip], __th_13);
  const __th_15 = xaBeA64EmitCold([sym("lbl"), lcall], __th_14);
  const __th_16 = xaBeA64EmitCold([sym("bl"), "rt_rem_slot"], __th_15);
  return xaBeA64EmitCold([sym("b"), lskip], __th_16);
}

/**
 * Emit fast bump-pointer allocation (`x27`/`x26`) for constant 8B-aligned sizes, supporting batched
 * nursery checks (`alloc-batch-total` / `alloc-batch-member`) and cold `rt_alloc` fallback.
 */
export function xaBeA64EmitAllocConstFast(dstXloc: unknown, n: unknown, ntot: unknown, hdr: unknown, batchMemberP: unknown, st: unknown): unknown {
  const dg = xaBeA64OpGprId(dstXloc);
  const rDst = ((dg >= 0n) ? dg : 0n);
  if (al_truthy(batchMemberP)) {
    const __th_1 = st;
    const __th_2 = xaBeA64Emit([sym("mov-rr"), rDst, 27n], __th_1);
    const __th_3 = xaBeA64EmitAddOff(27n, 27n, n, 16n, __th_2);
    const __th_4 = xaBeA64EmitImm64(16n, hdr, __th_3);
    const __th_5 = xaBeA64Emit([sym("str-x"), 16n, rDst, 0n], __th_4);
    return xaBeA64StoreGpr(dstXloc, rDst, __th_5);
  } else {
    const lslowR = xaBeA64NewLbl(".Lalslow_", st);
    const lslow = head(lslowR);
    const ldoneR = xaBeA64NewLbl(".Laldon_", tail(lslowR));
    const ldone = head(ldoneR);
    const st1a = (() => {
      const __th_1 = tail(ldoneR);
      const __th_2 = xaBeA64EmitAddOff(16n, 27n, ntot, 17n, __th_1);
      const __th_3 = xaBeA64Emit([sym("cmp-r"), 16n, 26n], __th_2);
      const __th_4 = xaBeA64Emit([sym("bcond"), "hi", lslow], __th_3);
      return xaBeA64Emit([sym("mov-rr"), rDst, 27n], __th_4);
    })();
    const st1 = (
      (ntot === n)
        ? xaBeA64Emit([sym("mov-rr"), 27n, 16n], st1a)
        : xaBeA64EmitAddOff(27n, 27n, n, 17n, st1a)
    );
    const st2 = (() => {
      const __th_1 = st1;
      const __th_2 = xaBeA64EmitCold([sym("lbl"), lslow], __th_1);
      return xaBeA64EmitCold([sym("mov-rr"), 0n, 27n], __th_2);
    })();
    const st2b = [nth(0n, st2), xaBeA64EmitImm64Onto(0n, ntot, nth(1n, st2)), nth(2n, st2)];
    const st2c = xaBeA64EmitCold([sym("bl"), "rt_alloc"], st2b);
    const st3 = (
      (ntot > n)
        ? (() => {
          const c3 = xaBeA64EmitAddOffOnto(27n, 0n, n, 17n, nth(1n, st2c));
          return [nth(0n, st2c), c3, nth(2n, st2c)];
        })()
        : st2c
    );
    const st4 = ((rDst === 0n) ? st3 : xaBeA64EmitCold([sym("mov-rr"), rDst, 0n], st3));
    const st5 = (() => {
      const __th_1 = st4;
      const __th_2 = xaBeA64EmitCold([sym("b"), ldone], __th_1);
      const __th_3 = xaBeA64Emit([sym("lbl"), ldone], __th_2);
      const __th_4 = xaBeA64EmitImm64(16n, hdr, __th_3);
      return xaBeA64Emit([sym("str-x"), 16n, rDst, 0n], __th_4);
    })();
    return xaBeA64StoreGpr(dstXloc, rDst, st5);
  }
}

/**
 * Lower `l.alloc` and `l.alloc.fill`: const bump fast path or dynamic bounds/alignment check,
 * cold `rt_alloc` slow path, fill loop, and conditional old-gen/arena write-barrier recording.
 */
export function xaBeA64EmitAlloc(dstXloc: unknown, args: unknown, attrs: unknown, fillP: unknown, valtbl: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const opSz = nth(0n, args);
  const opHdr = nth(1n, args);
  const szImmP = (al_eq(xaAirVOpTag(opSz), sym("imm-i")) ? xaBeA64I32Fits(xaAirVOpArg1(opSz)) : null);
  const immRawSz = (al_truthy(szImmP) ? xaAirVOpArg1(opSz) : 0n);
  const immOob = (al_truthy(szImmP) ? (al_bool((immRawSz < 0n)) || al_bool((immRawSz > 536870912n))) : null);
  const immEffSz = (
    (al_truthy(szImmP) && (!al_truthy(immOob)))
      ? (() => {
        const a = xaBeA64AlignUp(immRawSz, 8n);
        if ((a < 8n)) {
          return 8n;
        } else {
          return a;
        }
      })()
      : 0n
  );
  const constFastP = (
    (!al_truthy(fillP))
      ? (
        al_truthy(szImmP)
          ? (
            al_bool((!al_truthy(immOob))) &&
            (
              al_bool((immRawSz > 0n)) &&
              (al_bool((al_mod(immRawSz, 8n) === 0n)) && al_eq(xaAirVOpTag(opHdr), sym("imm-i")))
            )
          )
          : null
      )
      : null
  );
  if (al_truthy(constFastP)) {
    const batchMemberP = xaBeA64AttrFlagP(attrs, "alloc-batch-member");
    const btH = xaAirVGetAttr(attrs, "alloc-batch-total");
    const ntot = (
      ((!(btH === null)) && numberp(tail(btH)) && (tail(btH) >= immEffSz) && (tail(btH) <= 32768n))
        ? tail(btH)
        : immEffSz
    );
    return xaBeA64EmitAllocConstFast(dstXloc, immEffSz, ntot, xaAirVOpArg1(opHdr), batchMemberP, st);
  } else {
    const opFill = (al_truthy(fillP) ? nth(2n, args) : null);
    const valFillP = (
      al_truthy(fillP)
        ? (() => {
          const ft = xaAirVOpTag(opFill);
          if (al_eq(ft, sym("var"))) {
            const fty = xaAirVOpType(opFill, valtbl);
            return (al_bool((fty === null)) || al_equal(String(fty), "val"));
          } else {
            return (
              al_eq(ft, sym("imm-nil")) ||
              (
                al_eq(ft, sym("imm-t")) ||
                (
                  al_eq(ft, sym("imm-sym")) ||
                  (al_eq(ft, sym("imm-str")) || (al_eq(ft, sym("imm-data")) || al_eq(ft, sym("imm-quote"))))
                )
              )
            );
          }
        })()
        : null
    );
    const lslowR = xaBeA64NewLbl(".Lalslow_", st);
    const lslow = head(lslowR);
    const ldoneR = xaBeA64NewLbl(".Laldon_", tail(lslowR));
    const ldone = head(ldoneR);
    const tmp0 = xaBeA64FrTmp0(fr);
    const tmp1 = xaBeA64FrTmp1(fr);
    const tmp2 = xaBeA64FrTmp2(fr);
    const tmp3 = xaBeA64FrTmp3(fr);
    const fillStageOff = xaBeA64StageSlotOff(fr, 0n);
    const fillSlot = (al_truthy(valFillP) ? fillStageOff : tmp2);
    const st1 = (() => {
      const __th_1 = tail(ldoneR);
      const __th_2 = xaBeA64LoadOpGpr(opSz, 16n, locMap, vmap, fr, null, dataMap, __th_1);
      const __th_3 = xaBeA64EmitStoreOff(sym("x"), 16n, 29n, tmp0, 17n, __th_2);
      const __th_4 = xaBeA64LoadOpGpr(opHdr, 16n, locMap, vmap, fr, null, dataMap, __th_3);
      return xaBeA64EmitStoreOff(sym("x"), 16n, 29n, tmp1, 17n, __th_4);
    })();
    const st2a = (
      al_truthy(fillP)
        ? (() => {
          const __th_1 = st1;
          const __th_2 = xaBeA64LoadOpGpr(opFill, 16n, locMap, vmap, fr, valFillP, dataMap, __th_1);
          return xaBeA64EmitStoreOff(sym("x"), 16n, 29n, fillSlot, 17n, __th_2);
        })()
        : st1
    );
    const st2 = (() => {
      const __th_1 = st2a;
      const __th_2 = xaBeA64EmitLoadOff(sym("x"), 0n, 29n, tmp0, 17n, __th_1);
      return xaBeA64EmitLoadOff(sym("x"), 1n, 29n, tmp1, 17n, __th_2);
    })();
    const st3 = (al_truthy(immOob) ? xaBeA64Emit([sym("b"), lslow], st2) : (al_truthy(szImmP) ? (() => {
      const __th_1 = st2;
      const __th_2 = xaBeA64EmitImm64(16n, immEffSz, __th_1);
      const __th_3 = xaBeA64EmitStoreOff(sym("x"), 16n, 29n, tmp0, 17n, __th_2);
      return xaBeA64EmitAddOff(16n, 27n, immEffSz, 17n, __th_3);
    })() : (() => {
      const lnzR = xaBeA64NewLbl(".Laln0_", st2);
      const lnz = head(lnzR);
      const __th_1 = tail(lnzR);
      const __th_2 = xaBeA64EmitImm64(16n, 536870912n, __th_1);
      const __th_3 = xaBeA64Emit([sym("cmp-r"), 0n, 16n], __th_2);
      const __th_4 = xaBeA64Emit([sym("bcond"), "hi", lslow], __th_3);
      const __th_5 = xaBeA64Emit([sym("cmp-i"), 0n, 0n], __th_4);
      const __th_6 = xaBeA64Emit([sym("bcond"), "gt", lnz], __th_5);
      const __th_7 = xaBeA64Emit([sym("movz"), 0n, 8n, 0n], __th_6);
      const __th_8 = xaBeA64Emit([sym("lbl"), lnz], __th_7);
      const __th_9 = xaBeA64Emit([sym("add-i"), 0n, 0n, 7n], __th_8);
      const __th_10 = xaBeA64EmitBitm(sym("and-bm"), sym("and-r"), 0n, 0n, -8n, 16n, __th_9);
      const __th_11 = xaBeA64EmitStoreOff(sym("x"), 0n, 29n, tmp0, 17n, __th_10);
      return xaBeA64Emit([sym("add-r"), 16n, 27n, 0n], __th_11);
    })()));
    const st4 = (
      al_truthy(immOob)
        ? st3
        : (() => {
          const __th_1 = st3;
          const __th_2 = xaBeA64Emit([sym("cmp-r"), 16n, 26n], __th_1);
          const __th_3 = xaBeA64Emit([sym("bcond"), "hi", lslow], __th_2);
          const __th_4 = xaBeA64Emit([sym("mov-rr"), 0n, 27n], __th_3);
          const __th_5 = xaBeA64Emit([sym("mov-rr"), 27n, 16n], __th_4);
          return xaBeA64Emit([sym("str-x"), 1n, 0n, 0n], __th_5);
        })()
    );
    const cBody = (() => {
      const tA = xaBeA64EmitLoadOffOnto(sym("x"), 0n, 29n, tmp0, 17n, cons([sym("lbl"), lslow], nth(1n, st4)));
      return tA;
    })();
    const st5a = [nth(0n, st4), cBody, nth(2n, st4)];
    const st5b = (() => {
      const __th_1 = st5a;
      return xaBeA64EmitCold([sym("bl"), "rt_alloc"], __th_1);
    })();
    const cBody2 = (() => {
      const l1 = xaBeA64EmitLoadOffOnto(sym("x"), 1n, 29n, tmp1, 17n, nth(1n, st5b));
      const l2 = cons([sym("str-x"), 1n, 0n, 0n], l1);
      const l3 = cons([sym("b"), ldone], l2);
      return l3;
    })();
    const st5 = [nth(0n, st5b), cBody2, nth(2n, st5b)];
    const st6 = xaBeA64Emit([sym("lbl"), ldone], st5);
    if ((!al_truthy(fillP))) {
      return xaBeA64StoreGpr(dstXloc, 0n, st6);
    } else {
      const lloopR = xaBeA64NewLbl(".Lalfill_", st6);
      const lloop = head(lloopR);
      const lfendR = xaBeA64NewLbl(".Lalfdn_", tail(lloopR));
      const lfend = head(lfendR);
      const st7 = (() => {
        const __th_1 = tail(lfendR);
        const __th_2 = xaBeA64EmitLoadOff(sym("x"), 1n, 29n, tmp0, 17n, __th_1);
        const __th_3 = xaBeA64EmitLoadOff(sym("x"), 2n, 29n, fillSlot, 17n, __th_2);
        const __th_4 = xaBeA64Emit([sym("add-i"), 3n, 0n, 8n], __th_3);
        const __th_5 = xaBeA64Emit([sym("add-r"), 4n, 0n, 1n], __th_4);
        const __th_6 = xaBeA64Emit([sym("lbl"), lloop], __th_5);
        const __th_7 = xaBeA64Emit([sym("cmp-r"), 3n, 4n], __th_6);
        const __th_8 = xaBeA64Emit([sym("bcond"), "cs", lfend], __th_7);
        const __th_9 = xaBeA64Emit([sym("str-x"), 2n, 3n, 0n], __th_8);
        const __th_10 = xaBeA64Emit([sym("add-i"), 3n, 3n, 8n], __th_9);
        const __th_11 = xaBeA64Emit([sym("b"), lloop], __th_10);
        return xaBeA64Emit([sym("lbl"), lfend], __th_11);
      })();
      if (((!al_truthy(valFillP)) ||
        (al_eq(xaAirVOpTag(opHdr), sym("imm-i")) &&
          (!(al_truthy(xaAirVHdrKindHasValP(al_mod(xaAirVOpArg1(opHdr), 256n)))))))) {
        return xaBeA64StoreGpr(dstXloc, 0n, st7);
      } else {
        const lwbR = xaBeA64NewLbl(".Lalwb_", st7);
        const lwb = head(lwbR);
        const lwbnR = xaBeA64NewLbl(".Lalwbn_", tail(lwbR));
        const lwbn = head(lwbnR);
        const lwbdnR = xaBeA64NewLbl(".Lalwbdn_", tail(lwbnR));
        const lwbdn = head(lwbdnR);
        const lskipR = xaBeA64NewLbl(".Lalwbsk_", tail(lwbdnR));
        const lskip = head(lskipR);
        const wbStart = (
          (al_eq(xaAirVOpTag(opHdr), sym("imm-i")) && (al_mod(xaAirVOpArg1(opHdr), 256n) === 104n))
            ? 16n
            : 8n
        );
        const st8 = (() => {
          const __th_1 = tail(lskipR);
          const __th_2 = xaBeA64Emit([sym("tst-bm"), 2n, 0n, 2n], __th_1);
          const __th_3 = xaBeA64Emit([sym("bcond"), "eq", lskip], __th_2);
          const __th_4 = xaBeA64Emit([sym("cmp-i"), 2n, 7n], __th_3);
          const __th_5 = xaBeA64Emit([sym("bcond"), "eq", lskip], __th_4);
          const __th_6 = xaBeA64Emit([sym("ldr-x"), 5n, 28n, 16n], __th_5);
          const __th_7 = xaBeA64Emit([sym("sub-r"), 16n, 0n, 5n], __th_6);
          const __th_8 = xaBeA64Emit([sym("ldr-x"), 5n, 28n, 32n], __th_7);
          const __th_9 = xaBeA64Emit([sym("cmp-r"), 16n, 5n], __th_8);
          const __th_10 = xaBeA64Emit([sym("bcond"), "cs", lwb], __th_9);
          const __th_11 = xaBeA64EmitLoadOff(sym("x"), 16n, 28n, 65496n, 17n, __th_10);
          const __th_12 = xaBeA64Emit([sym("cmp-i"), 16n, 0n], __th_11);
          const __th_13 = xaBeA64Emit([sym("bcond"), "ne", lwb], __th_12);
          const __th_14 = xaBeA64Emit([sym("b"), lskip], __th_13);
          const __th_15 = xaBeA64Emit([sym("lbl"), lwb], __th_14);
          const __th_16 = xaBeA64EmitStoreOff(sym("x"), 0n, 29n, tmp1, 17n, __th_15);
          const __th_17 = xaBeA64Emit([sym("add-i"), 3n, 0n, wbStart], __th_16);
          const __th_18 = xaBeA64EmitStoreOff(sym("x"), 3n, 29n, tmp2, 17n, __th_17);
          const __th_19 = xaBeA64EmitStoreOff(sym("x"), 4n, 29n, tmp3, 17n, __th_18);
          const __th_20 = xaBeA64Emit([sym("lbl"), lwbn], __th_19);
          const __th_21 = xaBeA64EmitLoadOff(sym("x"), 3n, 29n, tmp2, 17n, __th_20);
          const __th_22 = xaBeA64EmitLoadOff(sym("x"), 4n, 29n, tmp3, 17n, __th_21);
          const __th_23 = xaBeA64Emit([sym("cmp-r"), 3n, 4n], __th_22);
          const __th_24 = xaBeA64Emit([sym("bcond"), "cs", lwbdn], __th_23);
          const __th_25 = xaBeA64Emit([sym("mov-rr"), 0n, 3n], __th_24);
          const __th_26 = xaBeA64EmitLoadOff(sym("x"), 1n, 29n, fillStageOff, 17n, __th_25);
          const __th_27 = xaBeA64Emit([sym("bl"), "rt_rem_slot"], __th_26);
          const __th_28 = xaBeA64EmitLoadOff(sym("x"), 3n, 29n, tmp2, 17n, __th_27);
          const __th_29 = xaBeA64Emit([sym("add-i"), 3n, 3n, 8n], __th_28);
          const __th_30 = xaBeA64EmitStoreOff(sym("x"), 3n, 29n, tmp2, 17n, __th_29);
          const __th_31 = xaBeA64Emit([sym("b"), lwbn], __th_30);
          const __th_32 = xaBeA64Emit([sym("lbl"), lwbdn], __th_31);
          const __th_33 = xaBeA64EmitLoadOff(sym("x"), 0n, 29n, tmp1, 17n, __th_32);
          const __th_34 = xaBeA64Emit([sym("lbl"), lskip], __th_33);
          const __th_35 = xaBeA64Emit([sym("movz"), 16n, 7n, 0n], __th_34);
          return xaBeA64EmitStoreOff(sym("x"), 16n, 29n, fillStageOff, 17n, __th_35);
        })();
        return xaBeA64StoreGpr(dstXloc, 0n, st8);
      }
    }
  }
}

/** Initialize captured environment slots of a newly allocated closure via `rt_rem_slot` write barriers. */
export function xaBeA64EmitFillCloEnv(envs: unknown, idx: unknown, fr: unknown, st: unknown): unknown {
  if ((envs === null)) {
    return st;
  } else {
    const cloOff = xaBeA64StageSlotOff(fr, 0n);
    const envOff = xaBeA64StageSlotOff(fr, al_wrap((idx + 1n)));
    const slotOff = al_wrap((36n + al_wrap((8n * idx))));
    return xaBeA64EmitFillCloEnv(tail(envs), al_wrap((idx + 1n)), fr, (() => {
      const __th_1 = st;
      const __th_2 = xaBeA64EmitLoadOff(sym("x"), 0n, 29n, cloOff, 17n, __th_1);
      const __th_3 = xaBeA64EmitAddOff(0n, 0n, slotOff, 17n, __th_2);
      const __th_4 = xaBeA64EmitLoadOff(sym("x"), 1n, 29n, envOff, 17n, __th_3);
      return xaBeA64Emit([sym("bl"), "rt_rem_slot"], __th_4);
    })());
  }
}

/** Store operands sequentially into GC-rooted staging slots across a safepoint. */
export function xaBeA64StageArgsLoop(args: unknown, idx: unknown, baseSlot: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  if ((args === null)) {
    return st;
  } else {
    const off = xaBeA64GcSlotOff(al_wrap((baseSlot + idx)));
    return xaBeA64StageArgsLoop(tail(args), al_wrap((idx + 1n)), baseSlot, locMap, vmap, fr, dataMap, xaBeA64MoveOpToXloc(cons(sym("mem"), off), head(args), locMap, vmap, fr, null, dataMap, st));
  }
}

/** Stage variadic/closure arguments in reverse GC-slot order so `[argv_ptr + 8*j]` ascends with `j`. */
export function xaBeA64StageArgvLoop(args: unknown, j: unknown, argc: unknown, fr: unknown, locMap: unknown, vmap: unknown, dataMap: unknown, st: unknown): unknown {
  if ((args === null)) {
    return st;
  } else {
    const off = xaBeA64GcSlotOff(al_wrap((xaBeA64FrStageStart(fr) + al_wrap((al_wrap((argc - 1n)) - j)))));
    return xaBeA64StageArgvLoop(tail(args), al_wrap((j + 1n)), argc, fr, locMap, vmap, dataMap, xaBeA64MoveOpToXloc(cons(sym("mem"), off), head(args), locMap, vmap, fr, null, dataMap, st));
  }
}

/** Tail-recursively overwrite staged GC slots with tagged nil (`x16 = 7`). */
export function xaBeA64ScrubStageSlotsLoop(idx: unknown, cnt: unknown, fr: unknown, st: unknown): unknown {
  if ((idx >= cnt)) {
    return st;
  } else {
    const off = xaBeA64StageSlotOff(fr, idx);
    return xaBeA64ScrubStageSlotsLoop(al_wrap((idx + 1n)), cnt, fr, xaBeA64EmitStoreOff(sym("x"), 16n, 29n, off, 17n, st));
  }
}

/** Scrub used GC staging slots back to tagged nil after a call so dead pointers are not retained. */
export function xaBeA64ScrubStageSlots(cnt: unknown, fr: unknown, st: unknown): unknown {
  if ((cnt <= 0n)) {
    return st;
  } else {
    const st1 = xaBeA64Emit([sym("movz"), 16n, 7n, 0n], st);
    return xaBeA64ScrubStageSlotsLoop(0n, cnt, fr, st1);
  }
}

/**
 * Lower `h.clo.new`: load static tag-4 closure pointer when 0 captures, else stage captures,
 * call `rt_alloc_clo`, populate env slots with write barriers, and scrub staging slots.
 */
export function xaBeA64EmitCloNew(dstXloc: unknown, args: unknown, fnLblMap: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const fname = xaAirVCalleeName(args);
  const envs = tail(args);
  const nenv = xaListLen(envs);
  if ((nenv === 0n)) {
    const clbl = xaBeA64CloLbl(fname, fnLblMap);
    if ((clbl === null)) {
      throw new Error(("Unknown builtin closure: " + fname));
    } else {
      const rD = ((xaBeA64OpGprId(dstXloc) >= 0n) ? xaBeA64OpGprId(dstXloc) : 16n);
      const __th_1 = st;
      const __th_2 = xaBeA64Emit([sym("adr-lbl"), rD, clbl], __th_1);
      const __th_3 = xaBeA64Emit([sym("add-i"), rD, rD, 4n], __th_2);
      return xaBeA64StoreGpr(dstXloc, rD, __th_3);
    }
  } else {
    const flbl = xaBeA64FnLbl(fname, fnLblMap);
    const fh = ((fnLblMap === null) ? null : fnLblMap.get(fname));
    const arity = ((fh === null) ? 0n : nth(2n, fh));
    const cloOff = xaBeA64StageSlotOff(fr, 0n);
    const st1 = xaBeA64StageArgsLoop(envs, 1n, xaBeA64FrStageStart(fr), locMap, vmap, fr, dataMap, st);
    const __th_1 = (() => {
      const __th_1 = st1;
      const __th_2 = xaBeA64Emit([sym("adr-lbl"), 0n, flbl], __th_1);
      const __th_3 = xaBeA64EmitImm64(1n, arity, __th_2);
      const __th_4 = xaBeA64EmitImm64(2n, nenv, __th_3);
      const __th_5 = xaBeA64Emit([sym("movz"), 3n, 7n, 0n], __th_4);
      const __th_6 = xaBeA64Emit([sym("bl"), "rt_alloc_clo"], __th_5);
      return xaBeA64EmitStoreOff(sym("x"), 0n, 29n, cloOff, 17n, __th_6);
    })();
    const __th_2 = xaBeA64EmitFillCloEnv(envs, 0n, fr, __th_1);
    const __th_3 = xaBeA64LoadGpr(cons(sym("mem"), cloOff), 0n, __th_2);
    const __th_4 = xaBeA64ScrubStageSlots(al_wrap((1n + nenv)), fr, __th_3);
    return xaBeA64StoreGpr(dstXloc, 0n, __th_4);
  }
}

/** Direct fixed-arg call setup (a0..a7 -> x0..x7, d0..d7, overflow -> [x28 + 512..]) */
export function xaBeA64SplitCallArgs(args: unknown, gidx: unknown, fidx: unknown, eidx: unknown, vmap: unknown, valtbl: unknown, locMap: unknown, regPairs: unknown, immRegs: unknown, extras: unknown): unknown {
  if ((args === null)) {
    if ((eidx > 1024n)) {
      throw new Error(("A64 call extra-args overflow: max 1024 qwords, got " + String(eidx)));
    } else {
      return [reverse(regPairs), reverse(immRegs), reverse(extras), eidx];
    }
  } else {
    const op = head(args);
    const tag = xaAirVOpTag(op);
    const oty = xaAirVOpType(op, valtbl);
    const rk = xaAirRaRepKind(xaAirRaNormRep(((oty === null) ? "val" : oty)));
    const fpOrSimd = (al_eq(rk, sym("fp")) || al_eq(rk, sym("simd")));
    const simdP = al_eq(rk, sym("simd"));
    const targs = ["x0", "x1", "x2", "x3", "x4", "x5", "x6", "x7"];
    const tfp = ["d0", "d1", "d2", "d3", "d4", "d5", "d6", "d7"];
    if (al_truthy(fpOrSimd)) {
      if ((fidx < 8n)) {
        const dstReg = nth(fidx, tfp);
        if (al_eq(tag, sym("var"))) {
          const loc0 = locMap.get(vmap.get(xaAirVOpArg1(op)));
          const loc = (
            (al_truthy(simdP) && al_truthy(xaAirRaRawSlotP(loc0)))
              ? [sym("simd-slot"), nth(1n, loc0)]
              : loc0
          );
          return xaBeA64SplitCallArgs(tail(args), gidx, al_wrap((fidx + 1n)), eidx, vmap, valtbl, locMap, cons(cons(dstReg, loc), regPairs), immRegs, extras);
        } else {
          return xaBeA64SplitCallArgs(tail(args), gidx, al_wrap((fidx + 1n)), eidx, vmap, valtbl, locMap, regPairs, cons(cons(dstReg, op), immRegs), extras);
        }
      } else if ((!(al_truthy(xaBeA64ExtraArgSlotOkP(eidx, rk))))) {
        throw new Error(("A64 call extra-args overflow at slot " + String(eidx)));
      } else {
        return xaBeA64SplitCallArgs(tail(args), gidx, al_wrap((fidx + 1n)), al_wrap((eidx + (al_truthy(simdP) ? 2n : 1n))), vmap, valtbl, locMap, regPairs, immRegs, cons([eidx, rk, op], extras));
      }
    } else if ((gidx < 8n)) {
      const dstReg = nth(gidx, targs);
      if (al_eq(tag, sym("var"))) {
        const loc = locMap.get(vmap.get(xaAirVOpArg1(op)));
        return xaBeA64SplitCallArgs(tail(args), al_wrap((gidx + 1n)), fidx, eidx, vmap, valtbl, locMap, cons(cons(dstReg, loc), regPairs), immRegs, extras);
      } else {
        return xaBeA64SplitCallArgs(tail(args), al_wrap((gidx + 1n)), fidx, eidx, vmap, valtbl, locMap, regPairs, cons(cons(dstReg, op), immRegs), extras);
      }
    } else {
      if ((!(al_truthy(xaBeA64ExtraArgSlotOkP(eidx, sym("gpr")))))) {
        throw new Error(("A64 call extra-args overflow at slot " + String(eidx)));
      } else {
        return xaBeA64SplitCallArgs(tail(args), al_wrap((gidx + 1n)), fidx, al_wrap((eidx + 1n)), vmap, valtbl, locMap, regPairs, immRegs, cons([eidx, sym("gpr"), op], extras));
      }
    }
  }
}

/** Store each overflow call argument (>8 GPR / >8 FPR) into `[x28 + 512 + 8*eidx]`, preserving saved `t0`. */
export function xaBeA64StoreExtraCallArgsLoop(extras: unknown, t0: unknown, tmp0: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  if ((extras === null)) {
    return st;
  } else {
    const it = head(extras);
    const eidx = nth(0n, it);
    const rk = nth(1n, it);
    const _chk = (
      al_truthy(xaBeA64ExtraArgSlotOkP(eidx, rk))
        ? null
        : (() => { throw new Error(("A64 call extra-args overflow at slot " + String(eidx))); })()
    );
    const op = nth(2n, it);
    const off = al_wrap((512n + al_wrap((8n * eidx))));
    const st1 = (al_eq(rk, sym("simd")) ? (() => {
      const __th_1 = st;
      const __th_2 = xaBeA64LoadOpFpr(op, 30n, locMap, vmap, fr, dataMap, __th_1);
      return xaBeA64EmitStoreOff(sym("q"), 30n, 28n, off, 17n, __th_2);
    })() : (al_eq(rk, sym("fp")) ? (() => {
      const __th_1 = st;
      const __th_2 = xaBeA64LoadOpFpr(op, 30n, locMap, vmap, fr, dataMap, __th_1);
      return xaBeA64EmitStoreOff(sym("d"), 30n, 28n, off, 17n, __th_2);
    })() : (() => {
      const inT0P = (
        al_eq(xaAirVOpTag(op), sym("var")) &&
        al_equal(xaBeA64VregLoc(xaAirVOpArg1(op), locMap, vmap, fr), cons(sym("gpr"), t0))
      );
      const st0 = (
        al_truthy(inT0P)
          ? xaBeA64EmitLoadOff(sym("x"), t0, 29n, tmp0, 17n, st)
          : xaBeA64LoadOpGpr(op, t0, locMap, vmap, fr, null, dataMap, st)
      );
      return xaBeA64EmitStoreOff(sym("x"), t0, 28n, off, 17n, st0);
    })()));
    return xaBeA64StoreExtraCallArgsLoop(tail(extras), t0, tmp0, locMap, vmap, fr, dataMap, st1);
  }
}

/** Spill overflow call arguments into `[x28 + 512..]` and store the qword count in `[x28 + 200]`. */
export function xaBeA64StoreExtraCallArgs(extras: unknown, nQwords: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  if ((extras === null)) {
    return st;
  } else {
    const t0 = xaBeA64PickGprTemp(null);
    const tmp0 = xaBeA64FrTmp0(fr);
    const __th_1 = st;
    const __th_2 = xaBeA64EmitStoreOff(sym("x"), t0, 29n, tmp0, 17n, __th_1);
    const __th_3 = xaBeA64StoreExtraCallArgsLoop(extras, t0, tmp0, locMap, vmap, fr, dataMap, __th_2);
    const __th_4 = xaBeA64EmitLoadOff(sym("x"), t0, 29n, tmp0, 17n, __th_3);
    const __th_5 = xaBeA64EmitImm64(16n, nQwords, __th_4);
    return xaBeA64Emit([sym("str-x"), 16n, 28n, 200n], __th_5);
  }
}

/** Load immediate GPR and FPR call arguments after register-to-register parcopies finish. */
export function xaBeA64LoadImmCallArgs(immRegs: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  if ((immRegs === null)) {
    return st;
  } else {
    const it = head(immRegs);
    const rname = head(it);
    const op = tail(it);
    const gid = xaBeA64GprId(rname);
    if ((gid >= 0n)) {
      return xaBeA64LoadImmCallArgs(tail(immRegs), locMap, vmap, fr, dataMap, xaBeA64LoadConstReg(op, gid, null, dataMap, st));
    } else {
      const fid = xaBeA64FprId(rname);
      return xaBeA64LoadImmCallArgs(tail(immRegs), locMap, vmap, fr, dataMap, xaBeA64LoadOpFpr(op, fid, locMap, vmap, fr, dataMap, st));
    }
  }
}

/**
 * Prepare arguments for a fixed-arity direct call: overflow args to `[x28 + 512..]`,
 * cycle-free parcopy into `x0..x7` / `d0..d7`, then immediate loads.
 */
export function xaBeA64EmitFixedArgsSetup(args: unknown, extraPairs: unknown, valtbl: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const sp = xaBeA64SplitCallArgs(args, 0n, 0n, 0n, vmap, valtbl, locMap, null, null, null);
  const regPairs = xaAppendFast(nth(0n, sp), extraPairs);
  const immRegs = nth(1n, sp);
  const extras = nth(2n, sp);
  const nQwords = nth(3n, sp);
  const st1 = xaBeA64StoreExtraCallArgs(extras, nQwords, locMap, vmap, fr, dataMap, st);
  const movs = ((regPairs === null) ? null : xaAirRaResolveParcopy(regPairs, "x16"));
  if ((pairp(movs) && al_eq(head(movs), sym("err")))) {
    throw new Error(("A64 call parcopy error: " + nth(1n, movs)));
  } else {
    const __th_1 = st1;
    const __th_2 = xaBeA64EmitParcopyMovs(movs, fr, __th_1);
    return xaBeA64LoadImmCallArgs(immRegs, locMap, vmap, fr, dataMap, __th_2);
  }
}

/**
 * MV Return / Receive (MV_REG_COUNT = 8 -> x0..x7; overflow 8+ in [x28 + 232..])
 * Map multi-value return index 0..7 to its AAPCS64 return GPR (`"x0"`..`"x7"`).
 */
export function xaBeA64MvRegForIdx(i: unknown): unknown {
  switch (i) {
    case 0n:
    {
      return "x0";
    }
    case 1n:
    {
      return "x1";
    }
    case 2n:
    {
      return "x2";
    }
    case 3n:
    {
      return "x3";
    }
    case 4n:
    {
      return "x4";
    }
    case 5n:
    {
      return "x5";
    }
    case 6n:
    {
      return "x6";
    }
    case 7n:
    {
      return "x7";
    }
    default:
    {
      return null;
    }
  }
}

/** Fill live secondary multi-value destinations with tagged nil when the callee returned a single value. */
export function xaBeA64EmitRecvFillNilXlocs(xlocs: unknown, lives: unknown, st: unknown): unknown {
  if (((xlocs === null) || (lives === null))) {
    return st;
  } else {
    return xaBeA64EmitRecvFillNilXlocs(tail(xlocs), tail(lives), (
      al_truthy(head(lives))
        ? xaBeA64StoreConstXloc(head(xlocs), [sym("imm-nil")], null, null, st)
        : st
    ));
  }
}

/** Build parcopy pairs moving secondary return values (`x1..x7`) into live destination locations. */
export function xaBeA64MvBuildParcopy1to7(rawLocs: unknown, lives: unknown, idx: unknown, acc: unknown): unknown {
  if (((rawLocs === null) || (lives === null) || (idx >= 8n))) {
    return reverse(acc);
  } else if (al_truthy(head(lives))) {
    return xaBeA64MvBuildParcopy1to7(tail(rawLocs), tail(lives), al_wrap((idx + 1n)), cons(cons(head(rawLocs), xaBeA64MvRegForIdx(idx)), acc));
  } else {
    return xaBeA64MvBuildParcopy1to7(tail(rawLocs), tail(lives), al_wrap((idx + 1n)), acc);
  }
}

/** Clamp unused secondary return registers (`x1..x7`) to tagged nil (`x16 = 7`) using `csel` against `mv-count`. */
export function xaBeA64ClampMvRegsLoop(idx: unknown, n: unknown, maxN: unknown, st: unknown): unknown {
  if ((idx > maxN)) {
    return st;
  } else {
    return xaBeA64ClampMvRegsLoop(al_wrap((idx + 1n)), n, maxN, (() => {
      const __th_1 = st;
      const __th_2 = xaBeA64Emit([sym("cmp-i"), 17n, idx], __th_1);
      return xaBeA64Emit([sym("csel"), idx, idx, 16n, "gt"], __th_2);
    })());
  }
}

/** Bounds-check multi-value return index >=8 against the 4-qword thread-context mv-roots area (TC 232..263). */
export function xaBeA64MvOffOkP(idx: unknown): unknown {
  return al_bool((al_wrap((232n + al_wrap((8n * al_wrap((idx - 8n)))))) < 264n));
}

/** Verify FP/SIMD return count fits within `d0..d7` (max 8 registers). */
export function xaBeA64FpRetCountOkP(n: unknown): unknown {
  return al_bool((n <= 8n));
}

/** Receive multi-value return slots 8..11 from `[x28 + 232..256]`, clamping missing values to nil via `mv-count`. */
export function xaBeA64EmitRecvMvExtra8plus(xlocs: unknown, lives: unknown, idx: unknown, fr: unknown, st: unknown): unknown {
  if (((xlocs === null) || (lives === null))) {
    return st;
  } else if ((!al_truthy(xaBeA64MvOffOkP(idx)))) {
    throw new Error(("A64 MV recv overflow: mv-roots max 4 qwords (TC 232..263), got idx " + String(idx)));
  } else if ((!al_truthy(head(lives)))) {
    return xaBeA64EmitRecvMvExtra8plus(tail(xlocs), tail(lives), al_wrap((idx + 1n)), fr, st);
  } else {
    const xloc = head(xlocs);
    const tmp1 = xaBeA64FrTmp1(fr);
    const tcOff = al_wrap((232n + al_wrap((8n * al_wrap((idx - 8n))))));
    const lnilR = xaBeA64NewLbl(".Lmv8n_", st);
    const lnil = head(lnilR);
    const ldoneR = xaBeA64NewLbl(".Lmv8d_", tail(lnilR));
    const ldone = head(ldoneR);
    const st1 = (() => {
      const __th_1 = tail(ldoneR);
      const __th_2 = xaBeA64EmitLoadOff(sym("x"), 16n, 29n, tmp1, 17n, __th_1);
      const __th_3 = xaBeA64Emit([sym("cmp-i"), 16n, idx], __th_2);
      return xaBeA64Emit([sym("bcond"), "le", lnil], __th_3);
    })();
    const st2 = (
      al_eq(head(xloc), sym("gpr"))
        ? xaBeA64EmitLoadOff(sym("x"), tail(xloc), 28n, tcOff, 17n, st1)
        : (() => {
          const __th_1 = st1;
          const __th_2 = xaBeA64EmitLoadOff(sym("x"), 16n, 28n, tcOff, 17n, __th_1);
          return xaBeA64StoreGpr(xloc, 16n, __th_2);
        })()
    );
    const st3 = (() => {
      const __th_1 = st2;
      const __th_2 = xaBeA64Emit([sym("b"), ldone], __th_1);
      const __th_3 = xaBeA64Emit([sym("lbl"), lnil], __th_2);
      const __th_4 = xaBeA64StoreConstXloc(xloc, [sym("imm-nil")], null, null, __th_3);
      return xaBeA64Emit([sym("lbl"), ldone], __th_4);
    })();
    return xaBeA64EmitRecvMvExtra8plus(tail(xlocs), tail(lives), al_wrap((idx + 1n)), fr, st3);
  }
}

/** Skip the first `n` elements of a list (used to slice return destinations 8+). */
export function xaBeA64DropFirstN(xs: unknown, n: unknown): unknown {
  if (((xs === null) || (n <= 0n))) {
    return xs;
  } else {
    return xaBeA64DropFirstN(tail(xs), al_wrap((n - 1n)));
  }
}

/**
 * Cycle-free multi-value GPR receiver shared by calls and catch handlers: checks `[x28+224] == x29`,
 * nil-clamps `x1..x7`, runs parcopy, loads overflow slots 8..11, and clears the MV marker.
 */
export function xaBeA64EmitMvGprRecvCore(raLocs: unknown, xlocs: unknown, liveFlags: unknown, fr: unknown, skipClearMarkerP: unknown, st: unknown): unknown {
  const n = xaListLen(xlocs);
  const lsngR = xaBeA64NewLbl(".Lmvsng_", st);
  const lsng = head(lsngR);
  const ldoneR = xaBeA64NewLbl(".Lmvdon_", tail(lsngR));
  const ldone = head(ldoneR);
  const xloc0 = head(xlocs);
  const live0 = head(liveFlags);
  const tmp0 = xaBeA64FrTmp0(fr);
  const tmp1 = xaBeA64FrTmp1(fr);
  const pairs17 = xaBeA64MvBuildParcopy1to7(tail(raLocs), tail(liveFlags), 1n, null);
  const movs17 = ((pairs17 === null) ? null : xaAirRaResolveParcopy(pairs17, "x16"));
  const maxReg = ((n > 8n) ? 7n : al_wrap((n - 1n)));
  const st1 = (() => {
    const __th_1 = tail(ldoneR);
    const __th_2 = xaBeA64Emit([sym("ldr-x"), 16n, 28n, 224n], __th_1);
    const __th_3 = xaBeA64Emit([sym("cmp-r"), 16n, 29n], __th_2);
    const __th_4 = xaBeA64Emit([sym("bcond"), "ne", lsng], __th_3);
    const __th_5 = xaBeA64EmitStoreOff(sym("x"), 0n, 29n, tmp0, 17n, __th_4);
    const __th_6 = xaBeA64Emit([sym("ldr-x"), 17n, 28n, 216n], __th_5);
    const __th_7 = xaBeA64EmitStoreOff(sym("x"), 17n, 29n, tmp1, 17n, __th_6);
    const __th_8 = xaBeA64Emit([sym("movz"), 16n, 7n, 0n], __th_7);
    return xaBeA64ClampMvRegsLoop(1n, maxReg, 7n, __th_8);
  })();
  const st2 = (
    (pairp(movs17) && al_eq(head(movs17), sym("err")))
      ? (() => { throw new Error(("A64 MV recv parcopy error: " + nth(1n, movs17))); })()
      : xaBeA64EmitParcopyMovs(movs17, fr, st1)
  );
  const rest8 = xaBeA64DropFirstN(xlocs, 8n);
  const rest8L = xaBeA64DropFirstN(liveFlags, 8n);
  const st3 = xaBeA64EmitRecvMvExtra8plus(rest8, rest8L, 8n, fr, st2);
  const st4 = (
    al_truthy(live0)
      ? (() => {
        const __th_1 = st3;
        const __th_2 = xaBeA64EmitLoadOff(sym("x"), 16n, 29n, tmp0, 17n, __th_1);
        return xaBeA64StoreGpr(xloc0, 16n, __th_2);
      })()
      : st3
  );
  const st5 = (() => {
    const __th_1 = st4;
    const __th_2 = xaBeA64Emit([sym("b"), ldone], __th_1);
    return xaBeA64Emit([sym("lbl"), lsng], __th_2);
  })();
  const st6 = (al_truthy(live0) ? xaBeA64StoreGpr(xloc0, 0n, st5) : st5);
  const st7 = (() => {
    const __th_1 = st6;
    const __th_2 = xaBeA64EmitRecvFillNilXlocs(tail(xlocs), tail(liveFlags), __th_1);
    return xaBeA64Emit([sym("lbl"), ldone], __th_2);
  })();
  if (al_truthy(skipClearMarkerP)) {
    return st7;
  } else {
    return xaBeA64Emit([sym("str-x"), 31n, 28n, 224n], st7);
  }
}

/** Check whether a named vreg is live according to RA intervals. */
export function xaBeA64VnameLiveP(vname: unknown, vmap: unknown, liveM: unknown): unknown {
  const vid = vmap.get(vname);
  return (al_bool((!(vid === null))) && al_bool(liveM.has(vid)));
}

/** Partition call return destinations into GPR return lanes and `d0..d7` FP/SIMD parcopy pairs. */
export function xaBeA64SplitRecvDsts(dsts: unknown, locMap: unknown, vmap: unknown, fr: unknown, fidx: unknown, gprRa: unknown, gprXl: unknown, gprLive: unknown, fpPairs: unknown): unknown {
  if ((dsts === null)) {
    return [reverse(gprRa), reverse(gprXl), reverse(gprLive), reverse(fpPairs)];
  } else {
    const d = head(dsts);
    const dname = xaAirVDstName(d);
    const dty = xaAirVDstType(d);
    const rk = xaAirRaRepKind(xaAirRaNormRep(dty));
    const fpOrSimd = (al_eq(rk, sym("fp")) || al_eq(rk, sym("simd")));
    const vid = vmap.get(dname);
    const liveP = al_bool(xaBeA64FrLiveM(fr).has(vid));
    const loc0 = locMap.get(vid);
    const loc = (
      (al_eq(rk, sym("simd")) && al_truthy(xaAirRaRawSlotP(loc0)))
        ? [sym("simd-slot"), nth(1n, loc0)]
        : loc0
    );
    const tfp = ["d0", "d1", "d2", "d3", "d4", "d5", "d6", "d7"];
    if (al_truthy(fpOrSimd)) {
      if ((!(al_truthy(xaBeA64FpRetCountOkP(al_wrap((fidx + 1n))))))) {
        throw new Error(("A64 recv FP overflow: max 8 FP/SIMD return regs, got idx " + String(fidx)));
      } else {
        const np = (al_truthy(liveP) ? cons(cons(loc, nth(fidx, tfp)), fpPairs) : fpPairs);
        return xaBeA64SplitRecvDsts(tail(dsts), locMap, vmap, fr, al_wrap((fidx + 1n)), gprRa, gprXl, gprLive, np);
      }
    } else {
      return xaBeA64SplitRecvDsts(tail(dsts), locMap, vmap, fr, fidx, cons(loc, gprRa), cons(xaBeA64ResolveLoc(loc, fr), gprXl), cons(liveP, gprLive), fpPairs);
    }
  }
}

/** Lower single- or multi-value call return reception across both FPR and GPR/TC return lanes. */
export function xaBeA64EmitRecvResults(dsts: unknown, locMap: unknown, vmap: unknown, fr: unknown, st: unknown): unknown {
  if ((dsts === null)) {
    return st;
  } else {
    const sp = xaBeA64SplitRecvDsts(dsts, locMap, vmap, fr, 0n, null, null, null, null);
    const gprRa = nth(0n, sp);
    const gprXl = nth(1n, sp);
    const gprLive = nth(2n, sp);
    const fpPairs = nth(3n, sp);
    const fpMovs = ((fpPairs === null) ? null : xaAirRaResolveParcopy(fpPairs, "x16"));
    const st1 = (
      (pairp(fpMovs) && al_eq(head(fpMovs), sym("err")))
        ? (() => { throw new Error(("A64 recv FP parcopy error: " + nth(1n, fpMovs))); })()
        : xaBeA64EmitParcopyMovs(fpMovs, fr, st)
    );
    const ng = xaListLen(gprXl);
    if ((ng === 0n)) {
      return st1;
    } else if ((ng === 1n)) {
      if (al_truthy(head(gprLive))) {
        return xaBeA64StoreGpr(head(gprXl), 0n, st1);
      } else {
        return st1;
      }
    } else {
      return xaBeA64EmitMvGprRecvCore(gprRa, gprXl, gprLive, fr, null, st1);
    }
  }
}

/** Compute the base pointer to GC-staged argv slots (or 0 when `argc == 0`) into `reg`. */
export function xaBeA64EmitArgvPtr(reg: unknown, argc: unknown, fr: unknown, st: unknown): unknown {
  if ((argc === 0n)) {
    return xaBeA64Emit([sym("movz"), reg, 0n, 0n], st);
  } else {
    return xaBeA64EmitAddOff(reg, 29n, xaBeA64StageArgvOff(fr, argc), 17n, st);
  }
}

/** Check whether all closure-call arguments are GPR/val (eligible for the inline direct `blr` fast path). */
export function xaBeA64ArgsAllGprP(args: unknown, valtbl: unknown): unknown {
  if ((args === null)) {
    return true;
  } else {
    const oty = xaAirVOpType(head(args), valtbl);
    const rk = xaAirRaRepKind(xaAirRaNormRep(((oty === null) ? "val" : oty)));
    if ((al_eq(rk, sym("fp")) || al_eq(rk, sym("simd")))) {
      return null;
    } else {
      return xaBeA64ArgsAllGprP(tail(args), valtbl);
    }
  }
}

/**
 * Lower `call.clo` / `h.mv.call`: inline tag-4 + arity check with direct `blr` for <=8 GPR args,
 * falling back to GC-staged argv + `rt_call_clo` for variadic, mismatched, or multi-value calls.
 */
export function xaBeA64EmitCallClo(dsts: unknown, args: unknown, locMap: unknown, vmap: unknown, fr: unknown, valtbl: unknown, dataMap: unknown, st: unknown): unknown {
  const opClo = head(args);
  const cargs = tail(args);
  const argc = xaListLen(cargs);
  if (((argc <= 8n) && (xaListLen(dsts) <= 1n) && al_truthy(xaBeA64ArgsAllGprP(cargs, valtbl)))) {
    const lslowR = xaBeA64NewLbl(".Lccslw_", st);
    const lslow = head(lslowR);
    const ldoneR = xaBeA64NewLbl(".Lccdn_", tail(lslowR));
    const ldone = head(ldoneR);
    const st0 = tail(ldoneR);
    const st1a = (() => {
      const __th_1 = st0;
      const __th_2 = xaBeA64LoadOpGpr(opClo, 16n, locMap, vmap, fr, null, dataMap, __th_1);
      const __th_3 = xaBeA64Emit([sym("and-bm"), 17n, 16n, 0n, 2n], __th_2);
      const __th_4 = xaBeA64Emit([sym("cmp-i"), 17n, 4n], __th_3);
      const __th_5 = xaBeA64Emit([sym("bcond"), "ne", lslow], __th_4);
      return xaBeA64Emit([sym("ldur-x"), 17n, 16n, 12n], __th_5);
    })();
    const st1 = (
      (argc === 0n)
        ? xaBeA64Emit([sym("cbnz"), 17n, lslow], st1a)
        : (() => {
          const __th_1 = st1a;
          const __th_2 = xaBeA64Emit([sym("cmp-i"), 17n, argc], __th_1);
          return xaBeA64Emit([sym("bcond"), "ne", lslow], __th_2);
        })()
    );
    const cloPair = (
      al_eq(xaAirVOpTag(opClo), sym("var"))
        ? [cons("x9", locMap.get(vmap.get(xaAirVOpArg1(opClo))))]
        : null
    );
    const st2 = xaBeA64EmitFixedArgsSetup(cargs, cloPair, valtbl, locMap, vmap, fr, dataMap, st1);
    const st3 = (
      al_eq(xaAirVOpTag(opClo), sym("var"))
        ? st2
        : xaBeA64LoadOpGpr(opClo, 9n, locMap, vmap, fr, null, dataMap, st2)
    );
    const st4 = (() => {
      const __th_1 = st3;
      const __th_2 = xaBeA64Emit([sym("ldur-x"), 16n, 9n, 4n], __th_1);
      const __th_3 = xaBeA64Emit([sym("blr"), 16n], __th_2);
      return xaBeA64Emit([sym("lbl"), ldone], __th_3);
    })();
    const st5a = xaBeA64StageArgvLoop(cargs, 0n, argc, fr, locMap, vmap, dataMap, [cons([sym("lbl"), lslow], nth(1n, st4)), nth(0n, st4), nth(2n, st4)]);
    const st5b = (() => {
      const __th_1 = st5a;
      const __th_2 = xaBeA64LoadOpGpr(opClo, 0n, locMap, vmap, fr, null, dataMap, __th_1);
      const __th_3 = xaBeA64EmitImm64(1n, argc, __th_2);
      const __th_4 = xaBeA64EmitArgvPtr(2n, argc, fr, __th_3);
      const __th_5 = xaBeA64Emit([sym("bl"), "rt_call_clo"], __th_4);
      const __th_6 = xaBeA64ScrubStageSlots(argc, fr, __th_5);
      return xaBeA64Emit([sym("b"), ldone], __th_6);
    })();
    const st5 = [nth(1n, st5b), nth(0n, st5b), nth(2n, st5b)];
    return xaBeA64EmitRecvResults(dsts, locMap, vmap, fr, st5);
  } else {
    const st0 = ((xaListLen(dsts) > 1n) ? xaBeA64Emit([sym("str-x"), 31n, 28n, 224n], st) : st);
    const st1 = xaBeA64StageArgvLoop(cargs, 0n, argc, fr, locMap, vmap, dataMap, st0);
    const st2 = xaBeA64LoadOpGpr(opClo, 0n, locMap, vmap, fr, null, dataMap, st1);
    const __th_1 = (() => {
      const __th_1 = st2;
      const __th_2 = xaBeA64EmitImm64(1n, argc, __th_1);
      const __th_3 = xaBeA64EmitArgvPtr(2n, argc, fr, __th_2);
      return xaBeA64Emit([sym("bl"), "rt_call_clo"], __th_3);
    })();
    const __th_2 = xaBeA64ScrubStageSlots(argc, fr, __th_1);
    return xaBeA64EmitRecvResults(dsts, locMap, vmap, fr, __th_2);
  }
}

/** Lower `call.rt` via GC-staged `(argc, argv)` for variadic runtime entries or fixed AAPCS64 register setup. */
export function xaBeA64EmitCallRt(dsts: unknown, args: unknown, locMap: unknown, vmap: unknown, fr: unknown, valtbl: unknown, dataMap: unknown, st: unknown): unknown {
  const rtName = xaAirVCalleeName(args);
  const cargs = tail(args);
  const varP = xaBeA64RtVariadicP(rtName);
  const st0 = ((xaListLen(dsts) > 1n) ? xaBeA64Emit([sym("str-x"), 31n, 28n, 224n], st) : st);
  if (al_truthy(varP)) {
    const argc = xaListLen(cargs);
    const st1 = xaBeA64StageArgvLoop(cargs, 0n, argc, fr, locMap, vmap, dataMap, st0);
    const __th_1 = (() => {
      const __th_1 = st1;
      const __th_2 = xaBeA64EmitImm64(0n, argc, __th_1);
      const __th_3 = xaBeA64EmitArgvPtr(1n, argc, fr, __th_2);
      return xaBeA64Emit([sym("bl"), rtName], __th_3);
    })();
    const __th_2 = xaBeA64ScrubStageSlots(argc, fr, __th_1);
    return xaBeA64EmitRecvResults(dsts, locMap, vmap, fr, __th_2);
  } else {
    const st1 = (() => {
      const __th_1 = st0;
      const __th_2 = xaBeA64EmitFixedArgsSetup(cargs, null, valtbl, locMap, vmap, fr, dataMap, __th_1);
      return xaBeA64Emit([sym("bl"), rtName], __th_2);
    })();
    return xaBeA64EmitRecvResults(dsts, locMap, vmap, fr, st1);
  }
}

/** Write tagged nil into RA-scheduled dead GC slots before arena exit to avoid evacuating dead arena objects. */
export function xaBeA64EmitScrubList(locs: unknown, fr: unknown, st: unknown): unknown {
  if ((locs === null)) {
    return st;
  } else {
    const xloc = xaBeA64ResolveLoc(head(locs), fr);
    return xaBeA64EmitScrubList(tail(locs), fr, xaBeA64StoreConstXloc(xloc, [sym("imm-nil")], null, null, st));
  }
}

/** Look up the GC locations scheduled for scrubbing at an arena-exit instruction position. */
export function xaBeA64FindScrubLocs(aePos: unknown, plan: unknown): unknown {
  if ((plan === null)) {
    return null;
  } else if ((nth(0n, head(plan)) === aePos)) {
    return nth(1n, head(plan));
  } else {
    return xaBeA64FindScrubLocs(aePos, tail(plan));
  }
}

/** Copy evacuated multi-value results from GC staging slots into `h.arena.exit` destinations. */
export function xaBeA64MoveStageToDsts(dsts: unknown, idx: unknown, argc: unknown, fr: unknown, locMap: unknown, vmap: unknown, st: unknown): unknown {
  if ((dsts === null)) {
    return st;
  } else {
    const d = head(dsts);
    const xloc = xaBeA64VregLoc(xaAirVDstName(d), locMap, vmap, fr);
    const st1 = (
      (idx < argc)
        ? xaBeA64MovXloc(xloc, cons(sym("mem"), xaBeA64StageSlotOff(fr, idx)), fr, st)
        : xaBeA64StoreConstXloc(xloc, [sym("imm-nil")], null, null, st)
    );
    return xaBeA64MoveStageToDsts(tail(dsts), al_wrap((idx + 1n)), argc, fr, locMap, vmap, st1);
  }
}

/** Lower `h.arena.exit`: scrub dead arena slots and call `rt_arena_exit` (single) or stage + `rt_arena_exit_mv` (multi). */
export function xaBeA64EmitArenaExit(dsts: unknown, args: unknown, ipos: unknown, raRes: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const nd = xaListLen(dsts);
  const slocs = xaBeA64FindScrubLocs(ipos, xaAirRaResScrubPlan(raRes));
  if ((nd <= 1n)) {
    const st1 = (
      pairp(args)
        ? xaBeA64LoadOpGpr(head(args), 0n, locMap, vmap, fr, null, dataMap, st)
        : xaBeA64Emit([sym("movz"), 0n, 7n, 0n], st)
    );
    const st2 = xaBeA64EmitScrubList(slocs, fr, st1);
    const st3 = xaBeA64Emit([sym("bl"), "rt_arena_exit"], st2);
    if ((nd === 1n)) {
      return xaBeA64StoreGpr(xaBeA64VregLoc(xaAirVDstName(head(dsts)), locMap, vmap, fr), 0n, st3);
    } else {
      return st3;
    }
  } else {
    const argc = xaListLen(args);
    const __th_1 = st;
    const __th_2 = xaBeA64StageArgsLoop(args, 0n, xaBeA64FrStageStart(fr), locMap, vmap, fr, dataMap, __th_1);
    const __th_3 = xaBeA64EmitScrubList(slocs, fr, __th_2);
    const __th_4 = xaBeA64Emit([sym("bl"), "rt_arena_exit_mv"], __th_3);
    const __th_5 = xaBeA64MoveStageToDsts(dsts, 0n, argc, fr, locMap, vmap, __th_4);
    return xaBeA64ScrubStageSlots(argc, fr, __th_5);
  }
}

/**
 * Lower `h.catch.enter`: push a 32-byte catch frame (prev, x29, sp, handler-pc) onto the
 * thread-context catch stack (`[x28 + 208]`) with overflow trap to `rt_err_catch_depth`.
 */
export function xaBeA64EmitCatchEnter(args: unknown, blkLblMap: unknown, bmap: unknown, st: unknown): unknown {
  const bref = head(args);
  const hbid = bmap.get(xaAirVOpArg1(bref));
  const hlbl = blkLblMap.get(hbid);
  const lzR = xaBeA64NewLbl(".Lctz_", st);
  const lzer = head(lzR);
  const lpR = xaBeA64NewLbl(".Lctp_", tail(lzR));
  const lpush = head(lpR);
  const leR = xaBeA64NewLbl(".Lcte_", tail(lpR));
  const lerr = head(leR);
  const __th_1 = tail(leR);
  const __th_2 = xaBeA64Emit([sym("ldr-x"), 1n, 28n, 208n], __th_1);
  const __th_3 = xaBeA64Emit([sym("cmp-i"), 1n, 0n], __th_2);
  const __th_4 = xaBeA64Emit([sym("bcond"), "eq", lzer], __th_3);
  const __th_5 = xaBeA64Emit([sym("add-i"), 2n, 1n, 32n], __th_4);
  const __th_6 = xaBeA64EmitAddOff(0n, 28n, 63392n, 17n, __th_5);
  const __th_7 = xaBeA64Emit([sym("cmp-r"), 2n, 0n], __th_6);
  const __th_8 = xaBeA64Emit([sym("bcond"), "cs", lerr], __th_7);
  const __th_9 = xaBeA64EmitCold([sym("lbl"), lerr], __th_8);
  const __th_10 = xaBeA64EmitCold([sym("bl"), "rt_err_catch_depth"], __th_9);
  const __th_11 = xaBeA64EmitCold([sym("brk"), 0n], __th_10);
  const __th_12 = xaBeA64Emit([sym("b"), lpush], __th_11);
  const __th_13 = xaBeA64Emit([sym("lbl"), lzer], __th_12);
  const __th_14 = xaBeA64EmitAddOff(2n, 28n, 8704n, 17n, __th_13);
  const __th_15 = xaBeA64Emit([sym("lbl"), lpush], __th_14);
  const __th_16 = xaBeA64Emit([sym("str-x"), 1n, 2n, 0n], __th_15);
  const __th_17 = xaBeA64Emit([sym("str-x"), 29n, 2n, 8n], __th_16);
  const __th_18 = xaBeA64Emit([sym("mov-rr"), 0n, 31n], __th_17);
  const __th_19 = xaBeA64Emit([sym("str-x"), 0n, 2n, 16n], __th_18);
  const __th_20 = xaBeA64Emit([sym("adr-lbl"), 0n, hlbl], __th_19);
  const __th_21 = xaBeA64Emit([sym("str-x"), 0n, 2n, 24n], __th_20);
  return xaBeA64Emit([sym("str-x"), 2n, 28n, 208n], __th_21);
}

/**
 * Scalar FP & Conversions
 * Lower 3-address scalar FP binary ops (`l.fadd/fsub/fmul/fdiv`), promoting f32 through f64 to match x64 semantics.
 */
export function xaBeA64EmitFprBinop(ffOp: unknown, dstXloc: unknown, opA: unknown, opB: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown, ety: unknown, f32P: unknown): unknown {
  const dx = xaBeA64OpFprId(dstXloc);
  const aXloc = (
    al_eq(xaAirVOpTag(opA), sym("var"))
      ? xaBeA64VregLoc(xaAirVOpArg1(opA), locMap, vmap, fr)
      : null
  );
  const bXloc = (
    al_eq(xaAirVOpTag(opB), sym("var"))
      ? xaBeA64VregLoc(xaAirVOpArg1(opB), locMap, vmap, fr)
      : null
  );
  const ax = ((aXloc === null) ? -1n : xaBeA64OpFprId(aXloc));
  const bx = ((bXloc === null) ? -1n : xaBeA64OpFprId(bXloc));
  const rD = ((dx >= 0n) ? dx : 30n);
  const sameAb = (
    al_bool((ax >= 0n)) &&
    (al_bool((bx >= 0n)) && (al_bool((ax === bx)) && al_eq(xaAirVOpTag(opA), sym("var"))))
  );
  const ra = (((ax >= 0n) && (!al_truthy(f32P))) ? ax : ((rD === 30n) ? 31n : 30n));
  const s0 = (
    ((ax >= 0n) && (!al_truthy(f32P)))
      ? st
      : xaBeA64LoadOpFprTyped(opA, ety, ra, locMap, vmap, fr, dataMap, st)
  );
  const rb = (al_truthy(sameAb) ? ra : (((bx >= 0n) && (!al_truthy(f32P))) ? bx : ((ra === 31n) ? 30n : 31n)));
  const s1 = (
    (al_truthy(sameAb) || ((bx >= 0n) && (!al_truthy(f32P))))
      ? s0
      : xaBeA64LoadOpFprTyped(opB, ety, rb, locMap, vmap, fr, dataMap, s0)
  );
  const s2 = (
    al_truthy(f32P)
      ? (() => {
        const s1a = xaBeA64Emit([sym("fcvt-ds"), ra, ra], s1);
        const s1b = (al_truthy(sameAb) ? s1a : xaBeA64Emit([sym("fcvt-ds"), rb, rb], s1a));
        const __th_1 = s1b;
        const __th_2 = xaBeA64Emit([ffOp, rD, ra, rb], __th_1);
        return xaBeA64Emit([sym("fcvt-sd"), rD, rD], __th_2);
      })()
      : xaBeA64Emit([ffOp, rD, ra, rb], s1)
  );
  return xaBeA64StoreFpr(dstXloc, rD, fr, s2);
}

/** Find the allocated FPR of an AIR operand, or report that it needs materialization. */
export function xaBeA64OpFprReg(op: unknown, locMap: unknown, vmap: unknown, fr: unknown): unknown {
  if (al_eq(xaAirVOpTag(op), sym("var"))) {
    return xaBeA64OpFprId(xaBeA64VregLoc(xaAirVOpArg1(op), locMap, vmap, fr));
  } else {
    return -1n;
  }
}

/**
 * Feed allocated operands directly to FMADD. Use d30/d31 for missing inputs and borrow
 * a third register only when all inputs and the result lack registers.
 */
export function xaBeA64EmitFma(dstXloc: unknown, d0Ty: unknown, opA: unknown, opB: unknown, opC: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const f32P = al_equal(String(d0Ty), "f32");
  const ety = (al_truthy(f32P) ? "f32" : "f64");
  const dx = xaBeA64OpFprId(dstXloc);
  const ax = xaBeA64OpFprReg(opA, locMap, vmap, fr);
  const bx = xaBeA64OpFprReg(opB, locMap, vmap, fr);
  const cx = xaBeA64OpFprReg(opC, locMap, vmap, fr);
  const rD = ((dx >= 0n) ? dx : 30n);
  const ra = ((ax >= 0n) ? ax : 30n);
  const rb = ((bx >= 0n) ? bx : ((ax < 0n) ? 31n : 30n));
  const borrowP = (al_bool((cx < 0n)) && (al_bool((ax < 0n)) && (al_bool((bx < 0n)) && al_bool((dx < 0n)))));
  const rc = ((cx >= 0n) ? cx : (((ax >= 0n) && (bx >= 0n)) ? 30n : (((ax >= 0n) || (bx >= 0n)) ? 31n : (al_truthy(borrowP) ? xaBeA64PickFprTemp([30n, 31n]) : dx))));
  const tmp1 = xaBeA64FrTmp1(fr);
  const s0 = (al_truthy(borrowP) ? xaBeA64FprSaveSt(fr, 29n, tmp1, rc, st) : st);
  const s1 = ((ax < 0n) ? xaBeA64LoadOpFprTyped(opA, ety, ra, locMap, vmap, fr, dataMap, s0) : s0);
  const s2 = ((bx < 0n) ? xaBeA64LoadOpFprTyped(opB, ety, rb, locMap, vmap, fr, dataMap, s1) : s1);
  const s3 = ((cx < 0n) ? xaBeA64LoadOpFprTyped(opC, ety, rc, locMap, vmap, fr, dataMap, s2) : s2);
  const s4 = xaBeA64Emit([(al_truthy(f32P) ? sym("fmadd-s") : sym("fmadd-d")), rD, ra, rb, rc], s3);
  const s5 = (al_truthy(borrowP) ? xaBeA64FprRestSt(fr, rc, 29n, tmp1, s4) : s4);
  return xaBeA64StoreFpr(dstXloc, rD, fr, s5);
}

/** Convert directly from an allocated FP source, materializing only spilled or immediate operands. */
export function xaBeA64EmitFcvt(opc: unknown, ety: unknown, dst: unknown, op: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const dx = xaBeA64OpFprId(dst);
  const rd = ((dx >= 0n) ? dx : 30n);
  const sx = xaBeA64OpFprReg(op, locMap, vmap, fr);
  const rs = ((sx >= 0n) ? sx : rd);
  const s0 = ((sx >= 0n) ? st : xaBeA64LoadOpFprTyped(op, ety, rs, locMap, vmap, fr, dataMap, st));
  return xaBeA64StoreFpr(dst, rd, fr, xaBeA64Emit([opc, rd, rs], s0));
}

/** Emit `fcmp-d` (promoting f32 operands via `fcvt-ds`) into NZCV flags and return the normalized predicate. */
export function xaBeA64EmitFcmpFlags(args: unknown, valtbl: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const hasPred = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-sym")));
  const pred0 = (al_truthy(hasPred) ? stringDowncase(xaAirVOpArg1(head(args))) : "eq");
  const pred = (al_equal(pred0, "==") ? "eq" : (al_equal(pred0, "!=") ? "une" : (al_equal(pred0, "<") ? "olt" : (al_equal(pred0, "<=") ? "ole" : (al_equal(pred0, ">") ? "ogt" : (al_equal(pred0, ">=") ? "oge" : pred0))))));
  const rem = (al_truthy(hasPred) ? tail(args) : args);
  const opA = nth(0n, rem);
  const opB = nth(1n, rem);
  const f32P = al_or(
    xaAirVTypeIsP(xaAirVOpType(opA, valtbl), "f32"),
    () => xaAirVTypeIsP(xaAirVOpType(opB, valtbl), "f32")
  );
  const ax = (
    al_eq(xaAirVOpTag(opA), sym("var"))
      ? xaBeA64OpFprId(xaBeA64VregLoc(xaAirVOpArg1(opA), locMap, vmap, fr))
      : -1n
  );
  const bx = (
    al_eq(xaAirVOpTag(opB), sym("var"))
      ? xaBeA64OpFprId(xaBeA64VregLoc(xaAirVOpArg1(opB), locMap, vmap, fr))
      : -1n
  );
  const la = (((ax >= 0n) && (!al_truthy(f32P))) ? ax : 30n);
  const rb = (((bx >= 0n) && (!al_truthy(f32P))) ? bx : 31n);
  const s0 = (
    (la === 30n)
      ? xaBeA64LoadOpFprTyped(opA, (al_truthy(f32P) ? "f32" : "f64"), 30n, locMap, vmap, fr, dataMap, st)
      : st
  );
  const s0b = (al_truthy(f32P) ? xaBeA64Emit([sym("fcvt-ds"), 30n, 30n], s0) : s0);
  const s1 = (
    (rb === 31n)
      ? xaBeA64LoadOpFprTyped(opB, (al_truthy(f32P) ? "f32" : "f64"), 31n, locMap, vmap, fr, dataMap, s0b)
      : s0b
  );
  const __th_1 = (al_truthy(f32P) ? xaBeA64Emit([sym("fcvt-ds"), 31n, 31n], s1) : s1);
  const __th_2 = xaBeA64Emit([sym("fcmp-d"), la, rb], __th_1);
  return cons(pred, __th_2);
}

/** Map IEEE-754 float predicates representable by a single ARMv8 condition code after `fcmp-d` (all except `ueq`/`one`). */
export function xaBeA64FcmpSingleCc(pred: unknown): unknown {
  if ((al_equal(pred, "oeq") || al_equal(pred, "eq"))) {
    return "eq";
  } else if ((al_equal(pred, "une") || al_equal(pred, "ne"))) {
    return "ne";
  } else if ((al_equal(pred, "olt") || al_equal(pred, "lt"))) {
    return "mi";
  } else if ((al_equal(pred, "ole") || al_equal(pred, "le"))) {
    return "ls";
  } else if ((al_equal(pred, "ogt") || al_equal(pred, "gt"))) {
    return "gt";
  } else if ((al_equal(pred, "oge") || al_equal(pred, "ge"))) {
    return "ge";
  } else if (al_equal(pred, "ult")) {
    return "lt";
  } else if (al_equal(pred, "ule")) {
    return "le";
  } else if (al_equal(pred, "ugt")) {
    return "hi";
  } else if (al_equal(pred, "uge")) {
    return "pl";
  } else if (al_equal(pred, "ord")) {
    return "vc";
  } else if (al_equal(pred, "uno")) {
    return "vs";
  } else {
    return null;
  }
}

/** Materialize an IEEE-754 floating-point comparison to 0/1 via `cset` (combining two `cset`s for `ueq`/`one`). */
export function xaBeA64EmitFcmp(dstXloc: unknown, args: unknown, valtbl: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const res = xaBeA64EmitFcmpFlags(args, valtbl, locMap, vmap, fr, dataMap, st);
  const pred = head(res);
  const s0 = tail(res);
  const dg = xaBeA64OpGprId(dstXloc);
  const rD = ((dg >= 0n) ? dg : 16n);
  const cc1 = xaBeA64FcmpSingleCc(pred);
  const s1 = ((!(cc1 === null)) ? xaBeA64Emit([sym("cset"), rD, cc1], s0) : (al_equal(pred, "ueq") ? (() => {
    const __th_1 = s0;
    const __th_2 = xaBeA64Emit([sym("cset"), 17n, "eq"], __th_1);
    const __th_3 = xaBeA64Emit([sym("cset"), rD, "vs"], __th_2);
    return xaBeA64Emit([sym("orr-r"), rD, rD, 17n], __th_3);
  })() : (() => {
    const __th_1 = s0;
    const __th_2 = xaBeA64Emit([sym("cset"), 17n, "mi"], __th_1);
    const __th_3 = xaBeA64Emit([sym("cset"), rD, "gt"], __th_2);
    return xaBeA64Emit([sym("orr-r"), rD, rD, 17n], __th_3);
  })()));
  return xaBeA64StoreGpr(dstXloc, rD, s1);
}

/** Atomic ops (<64b or 64b via ldaxr/stlxr) */
export function xaBeA64EmitAtomic(kind: unknown, mty: unknown, dsts: unknown, args: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const opBase = nth(0n, args);
  const opOff = nth(1n, args);
  const isCas = al_equal(kind, "cas");
  const isXadd = al_equal(kind, "xadd");
  const opOld = (al_truthy(isCas) ? nth(2n, args) : null);
  const opVal = (al_truthy(isCas) ? nth(3n, args) : nth(2n, args));
  const d0Xloc = (pairp(dsts) ? xaBeA64VregLoc(xaAirVDstName(nth(0n, dsts)), locMap, vmap, fr) : null);
  const d1Xloc = (
    (al_truthy(isCas) && (xaListLen(dsts) >= 2n))
      ? xaBeA64VregLoc(xaAirVDstName(nth(1n, dsts)), locMap, vmap, fr)
      : null
  );
  const bg = (
    al_eq(xaAirVOpTag(opBase), sym("var"))
      ? xaBeA64OpGprId(xaBeA64VregLoc(xaAirVOpArg1(opBase), locMap, vmap, fr))
      : -1n
  );
  const og = (
    al_eq(xaAirVOpTag(opOff), sym("var"))
      ? xaBeA64OpGprId(xaBeA64VregLoc(xaAirVOpArg1(opOff), locMap, vmap, fr))
      : -1n
  );
  const oldg = (
    (al_truthy(isCas) && al_eq(xaAirVOpTag(opOld), sym("var")))
      ? xaBeA64OpGprId(xaBeA64VregLoc(xaAirVOpArg1(opOld), locMap, vmap, fr))
      : -1n
  );
  const vg = (
    al_eq(xaAirVOpTag(opVal), sym("var"))
      ? xaBeA64OpGprId(xaBeA64VregLoc(xaAirVOpArg1(opVal), locMap, vmap, fr))
      : -1n
  );
  const f0 = ((bg >= 0n) ? [bg] : null);
  const f1 = ((og >= 0n) ? cons(og, f0) : f0);
  const f2 = ((oldg >= 0n) ? cons(oldg, f1) : f1);
  const forbIn = ((vg >= 0n) ? cons(vg, f2) : f2);
  const t0 = xaBeA64PickGprTemp(forbIn);
  const t1 = xaBeA64PickGprTemp(cons(t0, forbIn));
  const t2 = xaBeA64PickGprTemp(cons(t1, cons(t0, forbIn)));
  const t3 = xaBeA64PickGprTemp(cons(t2, cons(t1, cons(t0, forbIn))));
  const tmp0 = xaBeA64FrTmp0(fr);
  const tmp1 = xaBeA64FrTmp1(fr);
  const tmp2 = xaBeA64FrTmp2(fr);
  const tmp3 = xaBeA64FrTmp3(fr);
  const ldaxrOp = ((al_equal(mty, "b1") || al_equal(mty, "i8")) ? sym("ldaxr-b") : (al_equal(mty, "i16") ? sym("ldaxr-h") : ((al_equal(mty, "i32") || al_equal(mty, "f32")) ? sym("ldaxr-w") : sym("ldaxr-x"))));
  const stlxrOp = ((al_equal(mty, "b1") || al_equal(mty, "i8")) ? sym("stlxr-b") : (al_equal(mty, "i16") ? sym("stlxr-h") : ((al_equal(mty, "i32") || al_equal(mty, "f32")) ? sym("stlxr-w") : sym("stlxr-x"))));
  const lloopR = xaBeA64NewLbl(".Latlp_", st);
  const lloop = head(lloopR);
  const lfailR = xaBeA64NewLbl(".Latfl_", tail(lloopR));
  const lfail = head(lfailR);
  const ldoneR = xaBeA64NewLbl(".Latdn_", tail(lfailR));
  const ldone = head(ldoneR);
  const s0 = (() => {
    const __th_1 = tail(ldoneR);
    const __th_2 = xaBeA64Emit([sym("stp-pre"), t2, t3, 31n, -2n], __th_1);
    const __th_3 = xaBeA64EmitStoreOff(sym("x"), t0, 29n, tmp0, 17n, __th_2);
    return xaBeA64EmitStoreOff(sym("x"), t1, 29n, tmp1, 17n, __th_3);
  })();
  const s1 = (al_equal(mty, "f32") ? (() => {
    const __th_1 = s0;
    const __th_2 = xaBeA64LoadOpFprTyped(opVal, "f32", 30n, locMap, vmap, fr, dataMap, __th_1);
    return xaBeA64Emit([sym("fmov-xs"), t0, 30n], __th_2);
  })() : (al_equal(mty, "f64") ? (() => {
    const __th_1 = s0;
    const __th_2 = xaBeA64LoadOpFpr(opVal, 30n, locMap, vmap, fr, dataMap, __th_1);
    return xaBeA64Emit([sym("fmov-xd"), t0, 30n], __th_2);
  })() : xaBeA64LoadOpGpr(opVal, t0, locMap, vmap, fr, null, dataMap, s0)));
  const s1b = (
    al_equal(mty, "b1")
      ? (() => {
        const __th_1 = s1;
        const __th_2 = xaBeA64Emit([sym("cmp-i"), t0, 0n], __th_1);
        return xaBeA64Emit([sym("cset"), t0, "ne"], __th_2);
      })()
      : s1
  );
  const s2 = (
    al_truthy(isCas)
      ? (() => {
        const stO = (al_equal(mty, "f32") ? (() => {
          const __th_1 = s1b;
          const __th_2 = xaBeA64LoadOpFprTyped(opOld, "f32", 30n, locMap, vmap, fr, dataMap, __th_1);
          return xaBeA64Emit([sym("fmov-xs"), t1, 30n], __th_2);
        })() : (al_equal(mty, "f64") ? (() => {
          const __th_1 = s1b;
          const __th_2 = xaBeA64LoadOpFpr(opOld, 30n, locMap, vmap, fr, dataMap, __th_1);
          return xaBeA64Emit([sym("fmov-xd"), t1, 30n], __th_2);
        })() : xaBeA64LoadOpGpr(opOld, t1, locMap, vmap, fr, null, dataMap, s1b)));
        if (al_equal(mty, "b1")) {
          const __th_1 = stO;
          const __th_2 = xaBeA64Emit([sym("cmp-i"), t1, 0n], __th_1);
          return xaBeA64Emit([sym("cset"), t1, "ne"], __th_2);
        } else if (al_equal(mty, "i8")) {
          return xaBeA64Emit([sym("and-bm"), t1, t1, 0n, 7n], stO);
        } else if (al_equal(mty, "i16")) {
          return xaBeA64Emit([sym("and-bm"), t1, t1, 0n, 15n], stO);
        } else if ((al_equal(mty, "i32") || al_equal(mty, "f32"))) {
          return xaBeA64Emit([sym("and-bm"), t1, t1, 0n, 31n], stO);
        } else {
          return stO;
        }
      })()
      : s1b
  );
  const s3 = (() => {
    const __th_1 = s2;
    const __th_2 = xaBeA64EmitAddrAdd(t2, opBase, opOff, locMap, vmap, fr, dataMap, __th_1);
    const __th_3 = xaBeA64Emit([sym("lbl"), lloop], __th_2);
    return xaBeA64Emit([ldaxrOp, 16n, t2], __th_3);
  })();
  const s4 = (al_truthy(isCas) ? (() => {
    const __th_1 = s3;
    const __th_2 = xaBeA64Emit([sym("cmp-r"), 16n, t1], __th_1);
    const __th_3 = xaBeA64Emit([sym("bcond"), "ne", lfail], __th_2);
    return xaBeA64Emit([sym("mov-rr"), 17n, t0], __th_3);
  })() : (al_truthy(isXadd) ? xaBeA64Emit([sym("add-r"), 17n, 16n, t0], s3) : xaBeA64Emit([sym("mov-rr"), 17n, t0], s3)));
  const s5 = (() => {
    const __th_1 = s4;
    const __th_2 = xaBeA64Emit([stlxrOp, t3, 17n, t2], __th_1);
    const __th_3 = xaBeA64Emit([sym("cmp-i"), t3, 0n], __th_2);
    const __th_4 = xaBeA64Emit([sym("bcond"), "ne", lloop], __th_3);
    const __th_5 = xaBeA64Emit([sym("movz"), 17n, 1n, 0n], __th_4);
    const __th_6 = xaBeA64Emit([sym("b"), ldone], __th_5);
    const __th_7 = xaBeA64Emit([sym("lbl"), lfail], __th_6);
    const __th_8 = xaBeA64Emit([sym("clrex")], __th_7);
    const __th_9 = xaBeA64Emit([sym("movz"), 17n, 0n, 0n], __th_8);
    const __th_10 = xaBeA64Emit([sym("lbl"), ldone], __th_9);
    const __th_11 = xaBeA64Emit([sym("dmb-ish")], __th_10);
    const __th_12 = xaBeA64Emit([sym("ldp-post"), t2, t3, 31n, 2n], __th_11);
    const __th_13 = xaBeA64Emit([sym("mov-rr"), t0, 16n], __th_12);
    const __th_14 = xaBeA64Emit([sym("mov-rr"), t1, 17n], __th_13);
    const __th_15 = xaBeA64EmitStoreOff(sym("x"), t0, 29n, tmp3, 17n, __th_14);
    const __th_16 = xaBeA64EmitLoadOff(sym("x"), t0, 29n, tmp0, 17n, __th_15);
    const __th_17 = xaBeA64EmitStoreOff(sym("x"), t1, 29n, tmp0, 17n, __th_16);
    return xaBeA64EmitLoadOff(sym("x"), t1, 29n, tmp1, 17n, __th_17);
  })();
  const s6 = (
    (d0Xloc === null)
      ? s5
      : (() => {
        const sr = (() => {
          const __th_1 = s5;
          return xaBeA64EmitLoadOff(sym("x"), 16n, 29n, tmp3, 17n, __th_1);
        })();
        if (al_equal(mty, "f32")) {
          const __th_1 = sr;
          const __th_2 = xaBeA64Emit([sym("fmov-sx"), 30n, 16n], __th_1);
          return xaBeA64StoreFpr(d0Xloc, 30n, fr, __th_2);
        } else if (al_equal(mty, "f64")) {
          const __th_1 = sr;
          const __th_2 = xaBeA64Emit([sym("fmov-dx"), 30n, 16n], __th_1);
          return xaBeA64StoreFpr(d0Xloc, 30n, fr, __th_2);
        } else {
          const __th_1 = sr;
          const __th_2 = xaBeA64WrapRegWidth(16n, mty, al_bool((!(al_equal(mty, "b1")))), __th_1);
          return xaBeA64StoreGpr(d0Xloc, 16n, __th_2);
        }
      })()
  );
  if ((d1Xloc === null)) {
    return s6;
  } else {
    const __th_1 = s6;
    const __th_2 = xaBeA64EmitLoadOff(sym("x"), 16n, 29n, tmp0, 17n, __th_1);
    return xaBeA64StoreGpr(d1Xloc, 16n, __th_2);
  }
}

/**
 * SIMD: AIR-L `v.*` ops lower to AArch64 AdvSIMD (NEON). Vector operands stay in their allocated V registers;
 * v30/v31 (never allocated) stage spilled operands and results, x16/x17 are the GPR scratch. Every vector is at
 * most 16 bytes (wider ones fail closed in xa-be-a64-v-chk-inst). 4- and 8-byte vectors use the 64-bit
 * arrangement (i64/f64 lanes always 2D) and lanes past a vector's own are don't-care. Forms without a NEON
 * instruction (i64 multiply, most horizontal reductions) keep the lane-by-lane emulation on [x29+tmp0..tmp2].
 * Decode an AIR `(vec elem lanes)` type into `(elem-type lanes elem-bytes total-bytes)`.
 */
export function xaBeA64VecInfo(vty: unknown): unknown {
  if ((pairp(vty) && al_eq(head(vty), sym("vec")))) {
    const ety = String(nth(1n, vty));
    const lanes = nth(2n, vty);
    const eb = xaAirScalarTypeBytes(ety);
    return [ety, lanes, eb, al_wrap((lanes * eb))];
  } else {
    return ["f64", 2n, 8n, 16n];
  }
}

/**
 * NEON arrangement of an AIR vector type: the Q form for vectors over 8 bytes, the 64-bit form otherwise (i64/f64
 * lanes are always 2D, whose second lane a narrower vector ignores).
 */
export function xaBeA64VArrOf(vty: unknown): unknown {
  const vi = xaBeA64VecInfo(vty);
  const eb = nth(2n, vi);
  const q = al_bool((nth(3n, vi) > 8n));
  if ((eb === 1n)) {
    if (al_truthy(q)) {
      return sym("b16");
    } else {
      return sym("b8");
    }
  } else if ((eb === 2n)) {
    if (al_truthy(q)) {
      return sym("h8");
    } else {
      return sym("h4");
    }
  } else if ((eb === 4n)) {
    if (al_truthy(q)) {
      return sym("s4");
    } else {
      return sym("s2");
    }
  } else {
    return sym("d2");
  }
}

/** Load/store width kind for a vector's bytes (4 -> S, 8 -> D, else Q: the 4/8/16-byte forms the backends share). */
export function xaBeA64VMemWk(vty: unknown): unknown {
  const tb = nth(3n, xaBeA64VecInfo(vty));
  if ((tb <= 4n)) {
    return sym("s");
  } else if ((tb <= 8n)) {
    return sym("d");
  } else {
    return sym("q");
  }
}

/** V register holding a vector operand: its allocated register, else `scratch` after loading it. Returns (reg . st). */
export function xaBeA64VSrc(op: unknown, scratch: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const r = xaBeA64OpFprReg(op, locMap, vmap, fr);
  if ((r >= 0n)) {
    return cons(r, st);
  } else {
    return cons(scratch, xaBeA64LoadOpFpr(op, scratch, locMap, vmap, fr, dataMap, st));
  }
}

/** Register a vector result is computed into: its allocated V register, else `scratch` (see xa-be-a64-v-put). */
export function xaBeA64VDstReg(d0Xloc: unknown, scratch: unknown): unknown {
  const dx = xaBeA64OpFprId(d0Xloc);
  if ((dx >= 0n)) {
    return dx;
  } else {
    return scratch;
  }
}

/** Move a result computed in V register `reg` to its destination unless it already is that register. */
export function xaBeA64VPut(d0Xloc: unknown, reg: unknown, fr: unknown, st: unknown): unknown {
  if ((xaBeA64OpFprId(d0Xloc) === reg)) {
    return st;
  } else {
    return xaBeA64StoreFpr(d0Xloc, reg, fr, st);
  }
}

/** GPR id of an AIR operand when it is a GPR-resident variable, else -1. */
export function xaBeA64OpGprReg(op: unknown, locMap: unknown, vmap: unknown, fr: unknown): unknown {
  if (al_eq(xaAirVOpTag(op), sym("var"))) {
    return xaBeA64OpGprId(xaBeA64VregLoc(xaAirVOpArg1(op), locMap, vmap, fr));
  } else {
    return -1n;
  }
}

/**
 * Resolve a `v.load`/`v.store` address: `(base disp nil)` for a GPR base plus an immediate offset, `(base nil off)`
 * for a GPR base and GPR offset, else the sum computed into x16 as `(16 0 nil)`. Returns (form . st).
 */
export function xaBeA64VAddr(opBase: unknown, opOff: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const bg = xaBeA64OpGprReg(opBase, locMap, vmap, fr);
  const og = xaBeA64OpGprReg(opOff, locMap, vmap, fr);
  if (((bg >= 0n) && al_eq(xaAirVOpTag(opOff), sym("imm-i")))) {
    return cons([bg, xaAirVOpArg1(opOff), null], st);
  } else if (((bg >= 0n) && (og >= 0n))) {
    return cons([bg, null, og], st);
  } else {
    return cons([16n, 0n, null], xaBeA64EmitAddrAdd(16n, opBase, opOff, locMap, vmap, fr, dataMap, st));
  }
}

/**
 * Lower `v.load` of a 4/8/16-byte vector: one LDR S/D/Q from `[base, #disp]` or `[base, off]` into the result
 * register (or v30 for a spilled result).
 */
export function xaBeA64EmitVLoad(d0Xloc: unknown, d0Ty: unknown, rem: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const wk = xaBeA64VMemWk(d0Ty);
  const rd = xaBeA64VDstReg(d0Xloc, 30n);
  const pa = xaBeA64VAddr(nth(0n, rem), nth(1n, rem), locMap, vmap, fr, dataMap, st);
  const ad = head(pa);
  return xaBeA64VPut(d0Xloc, rd, fr, (
    (nth(2n, ad) === null)
      ? xaBeA64EmitLoadOff(wk, rd, nth(0n, ad), nth(1n, ad), 17n, tail(pa))
      : xaBeA64Emit([
        (() => {
          switch (wk) {
            case sym("s"):
            {
              return sym("ldr-rs");
            }
            case sym("d"):
            {
              return sym("ldr-rd");
            }
            default:
            {
              return sym("ldr-rq");
            }
          }
        })(),
        rd,
        nth(0n, ad),
        nth(2n, ad),
        0n
      ], tail(pa))
  ));
}

/** Lower `v.store` of a 4/8/16-byte vector: one STR S/D/Q of the value's V register (or v30 when spilled). */
export function xaBeA64EmitVStore(vty: unknown, rem: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const wk = xaBeA64VMemWk(vty);
  const pv = xaBeA64VSrc(nth(2n, rem), 30n, locMap, vmap, fr, dataMap, st);
  const pa = xaBeA64VAddr(nth(0n, rem), nth(1n, rem), locMap, vmap, fr, dataMap, tail(pv));
  const ad = head(pa);
  if ((nth(2n, ad) === null)) {
    return xaBeA64EmitStoreOff(wk, head(pv), nth(0n, ad), nth(1n, ad), 17n, tail(pa));
  } else {
    return xaBeA64Emit([
      (() => {
        switch (wk) {
          case sym("s"):
          {
            return sym("str-rs");
          }
          case sym("d"):
          {
            return sym("str-rd");
          }
          default:
          {
            return sym("str-rq");
          }
        }
      })(),
      head(pv),
      nth(0n, ad),
      nth(2n, ad),
      0n
    ], tail(pa));
  }
}

/**
 * Lower `v.broadcast`: MOVI for a zero literal, DUP from the scalar's V register (float lanes) or GPR (integer
 * lanes, truncated to the lane width), staging other sources in v31 (f32 literals narrowed) or x16.
 */
export function xaBeA64EmitVBroadcast(d0Xloc: unknown, d0Ty: unknown, srcOp: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const ety = nth(0n, xaBeA64VecInfo(d0Ty));
  const arr = xaBeA64VArrOf(d0Ty);
  const tag = xaAirVOpTag(srcOp);
  const zeroP = (
    (al_eq(tag, sym("imm-i")) && al_equal(xaAirVOpArg1(srcOp), 0n)) ||
    (al_eq(tag, sym("imm-f")) && al_equal(xaAirVOpArg1(srcOp), "0.0"))
  );
  const rd = xaBeA64VDstReg(d0Xloc, 30n);
  return xaBeA64VPut(d0Xloc, rd, fr, (al_truthy(zeroP) ? xaBeA64Emit([sym("v-movi0"), rd], st) : ((al_equal(ety, "f64") || al_equal(ety, "f32")) ? (() => {
    const sx = xaBeA64OpFprReg(srcOp, locMap, vmap, fr);
    const rs = ((sx >= 0n) ? sx : 31n);
    const s0 = ((sx >= 0n) ? st : xaBeA64LoadOpFprTyped(srcOp, ety, 31n, locMap, vmap, fr, dataMap, st));
    return xaBeA64Emit([sym("v-dup-elt"), arr, rd, rs, 0n], s0);
  })() : (() => {
    const sg = xaBeA64OpGprReg(srcOp, locMap, vmap, fr);
    const rs = ((sg >= 0n) ? sg : 16n);
    const s0 = ((sg >= 0n) ? st : xaBeA64LoadOpGpr(srcOp, 16n, locMap, vmap, fr, null, dataMap, st));
    return xaBeA64Emit([sym("v-dup-gpr"), arr, rd, rs], s0);
  })())));
}

/** Emit the scalar emulation of one i64 lane of `v.mul` / `v.fma` (a*b, or a*b + c, wrapping) in `tmp0..tmp2`. */
export function xaBeA64SimdLaneStep(opstr: unknown, off: unknown, tmp0: unknown, tmp1: unknown, tmp2: unknown, t0: unknown, st: unknown): unknown {
  const dA = al_wrap((tmp0 + off));
  const s1 = (() => {
    const __th_1 = st;
    const __th_2 = xaBeA64EmitLoadOff(sym("x"), 16n, 29n, dA, 17n, __th_1);
    const __th_3 = xaBeA64EmitLoadOff(sym("x"), t0, 29n, al_wrap((tmp1 + off)), 17n, __th_2);
    return xaBeA64Emit([sym("mul"), 16n, 16n, t0], __th_3);
  })();
  const s2 = (
    al_equal(opstr, "v.fma")
      ? (() => {
        const __th_1 = s1;
        const __th_2 = xaBeA64EmitLoadOff(sym("x"), t0, 29n, al_wrap((tmp2 + off)), 17n, __th_1);
        return xaBeA64Emit([sym("add-r"), 16n, 16n, t0], __th_2);
      })()
      : s1
  );
  return xaBeA64EmitStoreOff(sym("x"), 16n, 29n, dA, 17n, s2);
}

/** Unroll the i64 lane emulation across lanes `0..lanes-1`. */
export function xaBeA64SimdLaneLoop(opstr: unknown, idx: unknown, lanes: unknown, tmp0: unknown, tmp1: unknown, tmp2: unknown, t0: unknown, st: unknown): unknown {
  if ((idx >= lanes)) {
    return st;
  } else {
    return xaBeA64SimdLaneLoop(opstr, al_wrap((idx + 1n)), lanes, tmp0, tmp1, tmp2, t0, xaBeA64SimdLaneStep(opstr, al_wrap((idx * 8n)), tmp0, tmp1, tmp2, t0, st));
  }
}

/**
 * Lower `v.mul` / `v.fma` on i64 lanes, which NEON lacks: operands staged in `tmp0..tmp2`, lanes multiplied (and
 * accumulated) in x16 and a saved GPR temp, the result reloaded from `tmp0`. Raises for any other element type.
 */
export function xaBeA64EmitVLaneOp(opstr: unknown, d0Xloc: unknown, vty: unknown, opA: unknown, opB: unknown, opC: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const vi = xaBeA64VecInfo(vty);
  const chk = (
    al_equal(nth(0n, vi), "i64")
      ? true
      : (() => { throw new Error(("xa_be_a64: no lane emulation for " + opstr + " on " + nth(0n, vi))); })()
  );
  const tmp0 = xaBeA64FrTmp0(fr);
  const tmp1 = xaBeA64FrTmp1(fr);
  const tmp2 = xaBeA64FrTmp2(fr);
  const tmp3 = xaBeA64FrTmp3(fr);
  const t0 = xaBeA64PickGprTemp(null);
  const s0 = (() => {
    const __th_1 = st;
    const __th_2 = xaBeA64LoadOpFpr(opA, 30n, locMap, vmap, fr, dataMap, __th_1);
    const __th_3 = xaBeA64EmitStoreOff(sym("q"), 30n, 29n, tmp0, 17n, __th_2);
    const __th_4 = xaBeA64LoadOpFpr(opB, 30n, locMap, vmap, fr, dataMap, __th_3);
    return xaBeA64EmitStoreOff(sym("q"), 30n, 29n, tmp1, 17n, __th_4);
  })();
  const s1 = (
    (opC === null)
      ? s0
      : (() => {
        const __th_1 = s0;
        const __th_2 = xaBeA64LoadOpFpr(opC, 30n, locMap, vmap, fr, dataMap, __th_1);
        return xaBeA64EmitStoreOff(sym("q"), 30n, 29n, tmp2, 17n, __th_2);
      })()
  );
  const s2 = (() => {
    const __th_1 = s1;
    const __th_2 = xaBeA64EmitStoreOff(sym("x"), t0, 29n, tmp3, 17n, __th_1);
    const __th_3 = xaBeA64SimdLaneLoop(opstr, 0n, nth(1n, vi), tmp0, tmp1, tmp2, t0, __th_2);
    return xaBeA64EmitLoadOff(sym("x"), t0, 29n, tmp3, 17n, __th_3);
  })();
  const dx = xaBeA64OpFprId(d0Xloc);
  if ((dx >= 0n)) {
    return xaBeA64EmitLoadOff(sym("q"), dx, 29n, tmp0, 17n, s2);
  } else {
    return xaBeA64MovXloc(d0Xloc, cons(sym("mem-simd"), tmp0), fr, s2);
  }
}

/**
 * Fails closed (raises) when a `v.*` instruction's result or any operand (variable or `imm-type`) is a vector wider
 * than 128 bits: the AArch64 lowering stages vectors through 16-byte temps. Returns t otherwise.
 */
export function xaBeA64VChkInst(opstr: unknown, args: unknown, d0Ty: unknown, valtbl: unknown): unknown {
  if ((al_truthy(xaBeA64VWideTyP(d0Ty)) || al_truthy(xaBeA64VWideOpsP(args, valtbl)))) {
    throw new Error(("xa_be_a64: " + (opstr + " of a vector wider than 128 bits is x86-64 AVX only")));
  } else {
    return true;
  }
}

/** Whether an AIR type is a vector wider than 16 bytes. */
export function xaBeA64VWideTyP(ty: unknown): unknown {
  return (pairp(ty) && (al_eq(head(ty), sym("vec")) && al_bool((nth(3n, xaBeA64VecInfo(ty)) > 16n))));
}

/** Whether any operand is a vector wider than 16 bytes (an `imm-type` payload or a variable's declared type). */
export function xaBeA64VWideOpsP(ops: unknown, valtbl: unknown): unknown {
  if ((!pairp(ops))) {
    return null;
  } else if (al_truthy((() => {
    const op = head(ops);
    return (
      pairp(op)
        ? al_or(
          (al_eq(xaAirVOpTag(op), sym("imm-type")) ? xaBeA64VWideTyP(xaAirVOpArg1(op)) : null),
          () => (al_eq(xaAirVOpTag(op), sym("var")) ? xaBeA64VWideTyP(xaAirVOpType(op, valtbl)) : null)
        )
        : null
    );
  })())) {
    return true;
  } else {
    return xaBeA64VWideOpsP(tail(ops), valtbl);
  }
}

/**
 * NEON mnemonic for a lane-wise `v.add`/`v.mul`/`v.cmpeq`/`v.fma`/`v.or` on element type `ety`, or nil where
 * NEON has no instruction (64-bit integer multiply), which keeps the lane emulation.
 */
export function xaBeA64VNeonMn(opstr: unknown, ety: unknown): unknown {
  const fl = (al_equal(ety, "f64") || al_equal(ety, "f32"));
  if (al_equal(opstr, "v.add")) {
    if (al_truthy(fl)) {
      return sym("v-fadd");
    } else {
      return sym("v-add");
    }
  } else if (al_equal(opstr, "v.mul")) {
    if (al_truthy(fl)) {
      return sym("v-fmul");
    } else if (al_equal(ety, "i64")) {
      return null;
    } else {
      return sym("v-mul");
    }
  } else if (al_equal(opstr, "v.cmpeq")) {
    if (al_truthy(fl)) {
      return sym("v-fcmeq");
    } else {
      return sym("v-cmeq");
    }
  } else if (al_equal(opstr, "v.fma")) {
    if (al_truthy(fl)) {
      return sym("v-fmla");
    } else if (al_equal(ety, "i64")) {
      return null;
    } else {
      return sym("v-mla");
    }
  } else if (al_equal(opstr, "v.or")) {
    return sym("v-orr");
  } else {
    return null;
  }
}

/** Arrangement operand of a lane-wise NEON op: bytes (b8/b16) for the bitwise ORR, else the vector's lanes. */
export function xaBeA64VOpArr(opstr: unknown, vty: unknown): unknown {
  if (al_equal(opstr, "v.or")) {
    if ((nth(3n, xaBeA64VecInfo(vty)) > 8n)) {
      return sym("b16");
    } else {
      return sym("b8");
    }
  } else {
    return xaBeA64VArrOf(vty);
  }
}

/**
 * Lower `v.add`/`v.mul`/`v.cmpeq`/`v.or` as one NEON instruction vD = vA op vB (float lanes keep the a op b order,
 * so NaN-payload selection matches the scalar FADD/FMUL path); spilled operands stage in v30/v31.
 */
export function xaBeA64EmitVNeonBin(mn: unknown, arr: unknown, d0Xloc: unknown, opA: unknown, opB: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const pa = xaBeA64VSrc(opA, 30n, locMap, vmap, fr, dataMap, st);
  const pb = xaBeA64VSrc(opB, 31n, locMap, vmap, fr, dataMap, tail(pa));
  const rd = xaBeA64VDstReg(d0Xloc, 30n);
  return xaBeA64VPut(d0Xloc, rd, fr, xaBeA64Emit([mn, arr, rd, head(pa), head(pb)], tail(pb)));
}

/**
 * Lower `v.fma` (a*b + c: FMLA single-rounding for float lanes, MLA wrapping for integer lanes) accumulating into
 * c's value: in place when the result shares c's register, else in the result register when it aliases neither
 * multiplicand, else in v31. A spilled multiplicand loads into v30; when both are spilled the second borrows a
 * caller-saved V register saved below sp.
 */
export function xaBeA64EmitVNeonFma(mn: unknown, arr: unknown, d0Xloc: unknown, opA: unknown, opB: unknown, opC: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const dx = xaBeA64OpFprId(d0Xloc);
  const ax = xaBeA64OpFprReg(opA, locMap, vmap, fr);
  const bx = xaBeA64OpFprReg(opB, locMap, vmap, fr);
  const cx = xaBeA64OpFprReg(opC, locMap, vmap, fr);
  const acc = (((dx >= 0n) && ((dx === cx) || ((!(dx === ax)) && (!(dx === bx))))) ? dx : 31n);
  const s0 = ((cx === acc) ? st : ((cx >= 0n) ? xaBeA64Emit([sym("v-mov"), acc, cx], st) : xaBeA64LoadOpFpr(opC, acc, locMap, vmap, fr, dataMap, st)));
  const ra = ((ax >= 0n) ? ax : 30n);
  const s1 = ((ax >= 0n) ? s0 : xaBeA64LoadOpFpr(opA, 30n, locMap, vmap, fr, dataMap, s0));
  const sameAb = (al_bool((ax < 0n)) && (al_bool((bx < 0n)) && al_equal(opA, opB)));
  const borrow = (al_bool((ax < 0n)) && (al_bool((bx < 0n)) && al_bool((!al_truthy(sameAb)))));
  const tf = (al_truthy(borrow) ? xaBeA64PickFprTemp([cx, dx, acc, 30n, 31n]) : -1n);
  const rb = ((bx >= 0n) ? bx : ((ax < 0n) ? (al_truthy(sameAb) ? 30n : tf) : 30n));
  const s2 = (((bx >= 0n) || al_truthy(sameAb)) ? s1 : (al_truthy(borrow) ? (() => {
    const __th_1 = s1;
    const __th_2 = xaBeA64Emit([sym("sub-i"), 31n, 31n, 16n], __th_1);
    const __th_3 = xaBeA64Emit([sym("str-q"), tf, 31n, 0n], __th_2);
    return xaBeA64LoadOpFpr(opB, tf, locMap, vmap, fr, dataMap, __th_3);
  })() : xaBeA64LoadOpFpr(opB, 30n, locMap, vmap, fr, dataMap, s1)));
  const s3 = xaBeA64Emit([mn, arr, acc, ra, rb], s2);
  const s4 = (
    al_truthy(borrow)
      ? (() => {
        const __th_1 = s3;
        const __th_2 = xaBeA64Emit([sym("ldr-q"), tf, 31n, 0n], __th_1);
        return xaBeA64Emit([sym("add-i"), 31n, 31n, 16n], __th_2);
      })()
      : s3
  );
  return xaBeA64VPut(d0Xloc, acc, fr, s4);
}

/** Lower `v.widen` of the low lanes: f32 -> f64 exactly with FCVTL, i32 -> i64 sign-extended with SXTL. */
export function xaBeA64EmitVWiden(d0Xloc: unknown, d0Ty: unknown, srcOp: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const fl = al_equal(nth(0n, xaBeA64VecInfo(d0Ty)), "f64");
  const ps = xaBeA64VSrc(srcOp, 30n, locMap, vmap, fr, dataMap, st);
  const rd = xaBeA64VDstReg(d0Xloc, 30n);
  return xaBeA64VPut(d0Xloc, rd, fr, xaBeA64Emit([(al_truthy(fl) ? sym("v-fcvtl") : sym("v-sxtl")), rd, head(ps)], tail(ps)));
}

/**
 * Lower `v.extract` of lane k (scalar) or of the k-th 4/8/16-byte part (vector): from a V register by SMOV/UMOV
 * (integer lanes sign-extended like the scalar loads) or a scalar DUP / register copy; from a spill slot by one load.
 */
export function xaBeA64EmitVExtract(d0Xloc: unknown, d0Ty: unknown, srcOp: unknown, k: unknown, valtbl: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const sty = xaAirVOpType(srcOp, valtbl);
  const svi = xaBeA64VecInfo(sty);
  const ety = nth(0n, svi);
  const eb = nth(2n, svi);
  const vecP = (pairp(d0Ty) && al_eq(head(d0Ty), sym("vec")));
  const db = (al_truthy(vecP) ? nth(3n, xaBeA64VecInfo(d0Ty)) : eb);
  const fpP = (al_truthy(vecP) ? vecP : (al_equal(ety, "f64") || al_equal(ety, "f32")));
  const chk = (
    ((!al_truthy(fpP)) || (db === 4n) || (db === 8n) || (db === 16n))
      ? true
      : (() => { throw new Error(("xa_be_a64: v.extract of a " + (String(db) + "-byte part is unsupported"))); })()
  );
  const sx = xaBeA64OpFprReg(srcOp, locMap, vmap, fr);
  const sxl = (
    al_eq(xaAirVOpTag(srcOp), sym("var"))
      ? xaBeA64VregLoc(xaAirVOpArg1(srcOp), locMap, vmap, fr)
      : null
  );
  const moff = (
    ((sx < 0n) &&
      pairp(sxl) &&
      (al_eq(head(sxl), sym("mem-simd")) || al_eq(head(sxl), sym("mem-16tmp"))))
      ? tail(sxl)
      : null
  );
  if (((!(moff === null)) && al_truthy(fpP))) {
    const rd = xaBeA64VDstReg(d0Xloc, 30n);
    return xaBeA64VPut(d0Xloc, rd, fr, xaBeA64EmitLoadOff(((db === 16n) ? sym("q") : ((db === 8n) ? sym("d") : sym("s"))), rd, 29n, al_wrap((moff + al_wrap((k * db)))), 17n, st));
  } else if ((!(moff === null))) {
    const dg = xaBeA64OpGprId(d0Xloc);
    const rd = ((dg >= 0n) ? dg : 16n);
    const __th_1 = st;
    const __th_2 = xaBeA64EmitLoadOff(((eb === 1n) ? sym("sb") : ((eb === 2n) ? sym("sh") : ((eb === 4n) ? sym("sw") : sym("x")))), rd, 29n, al_wrap((moff + al_wrap((k * eb)))), 17n, __th_1);
    return xaBeA64StoreGpr(d0Xloc, rd, __th_2);
  } else if (al_truthy(fpP)) {
    const ps = xaBeA64VSrc(srcOp, 30n, locMap, vmap, fr, dataMap, st);
    const rs = head(ps);
    const rd = xaBeA64VDstReg(d0Xloc, 31n);
    return xaBeA64VPut(d0Xloc, rd, fr, ((db === 16n) ? ((rd === rs) ? tail(ps) : xaBeA64Emit([sym("v-mov"), rd, rs], tail(ps))) : ((db === 8n) ? xaBeA64Emit([sym("v-dup-d"), rd, rs, k], tail(ps)) : xaBeA64Emit([sym("v-dup-s"), rd, rs, k], tail(ps)))));
  } else {
    const ps = xaBeA64VSrc(srcOp, 30n, locMap, vmap, fr, dataMap, st);
    const dg = xaBeA64OpGprId(d0Xloc);
    const rd = ((dg >= 0n) ? dg : 16n);
    const mn = ((eb === 1n) ? sym("v-smov-b") : ((eb === 2n) ? sym("v-smov-h") : ((eb === 4n) ? sym("v-smov-s") : sym("v-umov-d"))));
    const __th_1 = tail(ps);
    const __th_2 = xaBeA64Emit([mn, rd, head(ps), k], __th_1);
    return xaBeA64StoreGpr(d0Xloc, rd, __th_2);
  }
}

/**
 * Fold movemask bits in v31: each step merges adjacent s-byte lanes (each holding s/eb mask bits in its low bits)
 * into 2s-byte lanes with USRA by 8s - s/eb, until each 64-bit lane holds its lanes' bits in its low byte.
 */
export function xaBeA64VMaskFoldLoop(s: unknown, eb: unknown, q: unknown, st: unknown): unknown {
  if ((s >= 8n)) {
    return st;
  } else {
    const s2 = al_wrap((s * 2n));
    const arr = ((s2 === 8n) ? sym("d2") : ((s2 === 4n) ? (al_truthy(q) ? sym("s4") : sym("s2")) : (al_truthy(q) ? sym("h8") : sym("h4"))));
    return xaBeA64VMaskFoldLoop(s2, eb, q, xaBeA64Emit([sym("v-usra"), arr, 31n, 31n, al_wrap((al_wrap((8n * s)) - al_div(s, eb)))], st));
  }
}

/**
 * Lower `v.movemask` (lane sign bits packed into the low bits of a GPR): USHR isolates each sign bit, USRA folds
 * lane pairs, then the low bytes of the two 64-bit halves are joined (masked to the vector's lane count).
 */
export function xaBeA64EmitVMovemask(d0Xloc: unknown, srcOp: unknown, valtbl: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const vty = xaAirVOpType(srcOp, valtbl);
  const vi = xaBeA64VecInfo(vty);
  const lanes = nth(1n, vi);
  const eb = nth(2n, vi);
  const q = al_bool((nth(3n, vi) > 8n));
  const half = al_div(8n, eb);
  const all = (al_truthy(q) ? al_wrap((2n * half)) : half);
  const ps = xaBeA64VSrc(srcOp, 30n, locMap, vmap, fr, dataMap, st);
  const dg = xaBeA64OpGprId(d0Xloc);
  const rd = ((dg >= 0n) ? dg : 16n);
  const s0 = (() => {
    const __th_1 = tail(ps);
    const __th_2 = xaBeA64Emit([sym("v-ushr"), xaBeA64VArrOf(vty), 31n, head(ps), al_wrap((al_wrap((8n * eb)) - 1n))], __th_1);
    const __th_3 = xaBeA64VMaskFoldLoop(eb, eb, q, __th_2);
    return xaBeA64Emit([sym("v-umov-b"), rd, 31n, 0n], __th_3);
  })();
  const s1 = (
    al_truthy(q)
      ? (() => {
        const __th_1 = s0;
        const __th_2 = xaBeA64Emit([sym("v-umov-b"), 17n, 31n, 8n], __th_1);
        return xaBeA64Emit([sym("add-r-lsl"), rd, rd, 17n, half], __th_2);
      })()
      : s0
  );
  const s2 = (
    (lanes < all)
      ? xaBeA64EmitBitm(sym("and-bm"), sym("and-r"), rd, rd, al_wrap((al_wrap((1n << (lanes & 63n))) - 1n)), 17n, s1)
      : s1
  );
  return xaBeA64StoreGpr(d0Xloc, rd, s2);
}

/**
 * Lower `v.reduce` with an across-lanes NEON form where it computes the lane fold's exact value: integer add
 * (ADDV; ADDP for i64x2) and signed min/max (SMINV/SMAXV), sign-extended by SMOV; f64x2 add (FADDP); f32x4 add in
 * f64 (FCVTL halves, sequential lane order, one final rounding). Returns nil for every other form.
 */
export function xaBeA64EmitVNeonReduce(d0Xloc: unknown, args: unknown, valtbl: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const a0 = head(args);
  const hasRop = (pairp(args) && al_eq(xaAirVOpTag(a0), sym("imm-sym")));
  const rop = (al_truthy(hasRop) ? stringDowncase(xaAirVOpArg1(a0)) : "add");
  const rem = (al_truthy(hasRop) ? tail(args) : args);
  const hasTy = (pairp(rem) && al_eq(xaAirVOpTag(head(rem)), sym("imm-type")));
  const srcOp = (al_truthy(hasTy) ? nth(1n, rem) : head(rem));
  const vty = xaAirVOpType(srcOp, valtbl);
  const vi = xaBeA64VecInfo(vty);
  const ety = nth(0n, vi);
  const eb = nth(2n, vi);
  const tb = nth(3n, vi);
  const intP = al_bool((!(al_equal(ety, "f64") || al_equal(ety, "f32"))));
  const across = (
    al_truthy(intP)
      ? (al_bool((eb < 8n)) && (al_bool((tb === 16n)) || (al_bool((tb === 8n)) && al_bool((eb < 4n)))))
      : null
  );
  const kind = ((al_truthy(across) && al_equal(rop, "add")) ? sym("v-addv") : ((al_truthy(across) && al_equal(rop, "min")) ? sym("v-sminv") : ((al_truthy(across) && al_equal(rop, "max")) ? sym("v-smaxv") : ((al_equal(ety, "i64") && (tb === 16n) && al_equal(rop, "add")) ? sym("i64-add") : ((al_equal(ety, "f64") && (tb === 16n) && al_equal(rop, "add")) ? sym("f64-add") : ((al_equal(ety, "f32") && (tb === 16n) && al_equal(rop, "add")) ? sym("f32-add") : null))))));
  if ((kind === null)) {
    return null;
  } else {
    const ps = xaBeA64VSrc(srcOp, 30n, locMap, vmap, fr, dataMap, st);
    const rs = head(ps);
    const s0 = tail(ps);
    if ((al_eq(kind, sym("v-addv")) ||
      al_eq(kind, sym("v-sminv")) ||
      al_eq(kind, sym("v-smaxv")) ||
      al_eq(kind, sym("i64-add")))) {
      const dg = xaBeA64OpGprId(d0Xloc);
      const rd = ((dg >= 0n) ? dg : 16n);
      const s1 = (
        al_eq(kind, sym("i64-add"))
          ? (() => {
            const __th_1 = s0;
            const __th_2 = xaBeA64Emit([sym("v-addp-d"), 31n, rs], __th_1);
            return xaBeA64Emit([sym("v-umov-d"), rd, 31n, 0n], __th_2);
          })()
          : (() => {
            const __th_1 = s0;
            const __th_2 = xaBeA64Emit([kind, xaBeA64VArrOf(vty), 31n, rs], __th_1);
            return xaBeA64Emit([((eb === 1n) ? sym("v-smov-b") : ((eb === 2n) ? sym("v-smov-h") : sym("v-smov-s"))), rd, 31n, 0n], __th_2);
          })()
      );
      return xaBeA64StoreGpr(d0Xloc, rd, s1);
    } else if (al_eq(kind, sym("f64-add"))) {
      const rd = xaBeA64VDstReg(d0Xloc, 31n);
      return xaBeA64VPut(d0Xloc, rd, fr, xaBeA64Emit([sym("v-faddp-d"), rd, rs], s0));
    } else {
      const rd = xaBeA64VDstReg(d0Xloc, 31n);
      return xaBeA64VPut(d0Xloc, rd, fr, (() => {
        const __th_1 = s0;
        const __th_2 = xaBeA64Emit([sym("v-fcvtl"), 31n, rs], __th_1);
        const __th_3 = xaBeA64Emit([sym("v-faddp-d"), 31n, 31n], __th_2);
        const __th_4 = xaBeA64Emit([sym("v-fcvtl2"), 30n, rs], __th_3);
        const __th_5 = xaBeA64Emit([sym("fadd-d"), 31n, 31n, 30n], __th_4);
        const __th_6 = xaBeA64Emit([sym("v-dup-d"), 30n, 30n, 1n], __th_5);
        const __th_7 = xaBeA64Emit([sym("fadd-d"), 31n, 31n, 30n], __th_6);
        return xaBeA64Emit([sym("fcvt-sd"), rd, 31n], __th_7);
      })());
    }
  }
}

/** Emit one horizontal float reduction step (add, mul, or NaN-propagating min/max) on FPR accumulators. */
export function xaBeA64SimdRedFloatStep(rop: unknown, ety: unknown, dX: unknown, tf: unknown, st: unknown): unknown {
  const f32P = al_equal(ety, "f32");
  const s0 = (
    al_truthy(f32P)
      ? (() => {
        const __th_1 = st;
        const __th_2 = xaBeA64EmitLoadOff(sym("s"), 31n, 29n, dX, 17n, __th_1);
        return xaBeA64Emit([sym("fcvt-ds"), 31n, 31n], __th_2);
      })()
      : xaBeA64EmitLoadOff(sym("d"), 31n, 29n, dX, 17n, st)
  );
  if (al_equal(rop, "mul")) {
    return xaBeA64Emit([sym("fmul-d"), tf, tf, 31n], s0);
  } else if ((al_equal(rop, "min") || al_equal(rop, "max"))) {
    const lskR = xaBeA64NewLbl(".Lvrfs_", s0);
    const lsk = head(lskR);
    const lcpR = xaBeA64NewLbl(".Lvrfc_", tail(lskR));
    const lcp = head(lcpR);
    const cc = (al_equal(rop, "min") ? "le" : "ge");
    const __th_1 = tail(lcpR);
    const __th_2 = xaBeA64Emit([sym("fcmp-d"), tf, tf], __th_1);
    const __th_3 = xaBeA64Emit([sym("bcond"), "vs", lsk], __th_2);
    const __th_4 = xaBeA64Emit([sym("fcmp-d"), 31n, 31n], __th_3);
    const __th_5 = xaBeA64Emit([sym("bcond"), "vs", lcp], __th_4);
    const __th_6 = xaBeA64Emit([sym("fcmp-d"), tf, 31n], __th_5);
    const __th_7 = xaBeA64Emit([sym("bcond"), cc, lsk], __th_6);
    const __th_8 = xaBeA64Emit([sym("lbl"), lcp], __th_7);
    const __th_9 = xaBeA64Emit([sym("fmov-dd"), tf, 31n], __th_8);
    return xaBeA64Emit([sym("lbl"), lsk], __th_9);
  } else {
    return xaBeA64Emit([sym("fadd-d"), tf, tf, 31n], s0);
  }
}

/** Unroll horizontal floating-point vector reduction across lanes `1..lanes-1`. */
export function xaBeA64SimdRedFloatLoop(rop: unknown, ety: unknown, idx: unknown, lanes: unknown, eb: unknown, tmp0: unknown, tf: unknown, st: unknown): unknown {
  if ((idx >= lanes)) {
    return st;
  } else {
    return xaBeA64SimdRedFloatLoop(rop, ety, al_wrap((idx + 1n)), lanes, eb, tmp0, tf, xaBeA64SimdRedFloatStep(rop, ety, al_wrap((tmp0 + al_wrap((idx * eb)))), tf, st));
  }
}

/** Unroll horizontal integer vector reduction (add/mul/and/or/xor/signed min/max) across lanes `1..lanes-1`. */
export function xaBeA64SimdRedIntLoop(rop: unknown, ety: unknown, idx: unknown, lanes: unknown, eb: unknown, tmp0: unknown, rAcc: unknown, st: unknown): unknown {
  if ((idx >= lanes)) {
    return st;
  } else {
    const dX = al_wrap((tmp0 + al_wrap((idx * eb))));
    const signedP = (al_equal(rop, "min") || al_equal(rop, "max"));
    const wk = (al_equal(ety, "i8") ? (al_truthy(signedP) ? sym("sb") : sym("b")) : (al_equal(ety, "i16") ? (al_truthy(signedP) ? sym("sh") : sym("h")) : (al_equal(ety, "i32") ? (al_truthy(signedP) ? sym("sw") : sym("w")) : sym("x"))));
    const s1 = xaBeA64EmitLoadOff(wk, 16n, 29n, dX, 17n, st);
    const s2 = (al_equal(rop, "mul") ? xaBeA64Emit([sym("mul"), rAcc, rAcc, 16n], s1) : (al_equal(rop, "and") ? xaBeA64Emit([sym("and-r"), rAcc, rAcc, 16n], s1) : (al_equal(rop, "or") ? xaBeA64Emit([sym("orr-r"), rAcc, rAcc, 16n], s1) : (al_equal(rop, "xor") ? xaBeA64Emit([sym("eor-r"), rAcc, rAcc, 16n], s1) : (al_equal(rop, "min") ? (() => {
      const __th_1 = s1;
      const __th_2 = xaBeA64Emit([sym("cmp-r"), 16n, rAcc], __th_1);
      return xaBeA64Emit([sym("csel"), rAcc, 16n, rAcc, "lt"], __th_2);
    })() : (al_equal(rop, "max") ? (() => {
      const __th_1 = s1;
      const __th_2 = xaBeA64Emit([sym("cmp-r"), 16n, rAcc], __th_1);
      return xaBeA64Emit([sym("csel"), rAcc, 16n, rAcc, "gt"], __th_2);
    })() : xaBeA64Emit([sym("add-r"), rAcc, rAcc, 16n], s1)))))));
    return xaBeA64SimdRedIntLoop(rop, ety, al_wrap((idx + 1n)), lanes, eb, tmp0, rAcc, s2);
  }
}

/** Lower `v.reduce` by spilling the vector to `tmp0` and folding all lanes into a scalar GPR or FPR. */
export function xaBeA64EmitVReduce(d0Xloc: unknown, args: unknown, valtbl: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const a0 = head(args);
  const hasRop = (pairp(args) && al_eq(xaAirVOpTag(a0), sym("imm-sym")));
  const rop = (al_truthy(hasRop) ? stringDowncase(xaAirVOpArg1(a0)) : "add");
  const rem = (al_truthy(hasRop) ? tail(args) : args);
  const hasTy = (pairp(rem) && al_eq(xaAirVOpTag(head(rem)), sym("imm-type")));
  const srcOp = (al_truthy(hasTy) ? nth(1n, rem) : head(rem));
  const vty = xaAirVOpType(srcOp, valtbl);
  const vi = xaBeA64VecInfo(vty);
  const ety = nth(0n, vi);
  const lanes = nth(1n, vi);
  const eb = nth(2n, vi);
  const isFl = (al_equal(ety, "f64") || al_equal(ety, "f32"));
  const tmp0 = xaBeA64FrTmp0(fr);
  const tmp1 = xaBeA64FrTmp1(fr);
  if (al_truthy(isFl)) {
    const dx = xaBeA64OpFprId(d0Xloc);
    const tf = ((dx >= 0n) ? dx : 30n);
    const s0 = (() => {
      const __th_1 = st;
      const __th_2 = xaBeA64LoadOpFpr(srcOp, 30n, locMap, vmap, fr, dataMap, __th_1);
      const __th_3 = xaBeA64EmitStoreOff(sym("q"), 30n, 29n, tmp0, 17n, __th_2);
      return xaBeA64EmitLoadOff((al_equal(ety, "f32") ? sym("s") : sym("d")), tf, 29n, tmp0, 17n, __th_3);
    })();
    const s1 = (al_equal(ety, "f32") ? xaBeA64Emit([sym("fcvt-ds"), tf, tf], s0) : s0);
    const s2 = xaBeA64SimdRedFloatLoop(rop, ety, 1n, lanes, eb, tmp0, tf, s1);
    const s3 = (al_equal(ety, "f32") ? xaBeA64Emit([sym("fcvt-sd"), tf, tf], s2) : s2);
    return xaBeA64StoreFpr(d0Xloc, tf, fr, s3);
  } else {
    const dg = xaBeA64OpGprId(d0Xloc);
    const rD = ((dg >= 0n) ? dg : xaBeA64PickGprTemp(null));
    const signedP = (al_equal(rop, "min") || al_equal(rop, "max"));
    const wk = (al_equal(ety, "i8") ? (al_truthy(signedP) ? sym("sb") : sym("b")) : (al_equal(ety, "i16") ? (al_truthy(signedP) ? sym("sh") : sym("h")) : (al_equal(ety, "i32") ? (al_truthy(signedP) ? sym("sw") : sym("w")) : sym("x"))));
    const s0 = ((dg < 0n) ? xaBeA64EmitStoreOff(sym("x"), rD, 29n, tmp1, 17n, st) : st);
    const s1 = (() => {
      const __th_1 = s0;
      const __th_2 = xaBeA64LoadOpFpr(srcOp, 30n, locMap, vmap, fr, dataMap, __th_1);
      const __th_3 = xaBeA64EmitStoreOff(sym("q"), 30n, 29n, tmp0, 17n, __th_2);
      return xaBeA64EmitLoadOff(wk, rD, 29n, tmp0, 17n, __th_3);
    })();
    const s2 = xaBeA64SimdRedIntLoop(rop, ety, 1n, lanes, eb, tmp0, rD, s1);
    const s3 = xaBeA64WrapRegWidth(rD, ety, true, s2);
    const s4 = xaBeA64StoreGpr(d0Xloc, rD, s3);
    if ((dg < 0n)) {
      return xaBeA64EmitLoadOff(sym("x"), rD, 29n, tmp1, 17n, s4);
    } else {
      return s4;
    }
  }
}

/** Linux AArch64 (asm-generic/unistd.h) syscall table */
export function xaBeA64SysNum(sname: unknown): unknown {
  if (al_equal(sname, "getcwd")) {
    return 17n;
  } else if (al_equal(sname, "dup")) {
    return 23n;
  } else if (al_equal(sname, "dup3")) {
    return 24n;
  } else if (al_equal(sname, "fcntl")) {
    return 25n;
  } else if (al_equal(sname, "ioctl")) {
    return 29n;
  } else if (al_equal(sname, "flock")) {
    return 32n;
  } else if (al_equal(sname, "mkdirat")) {
    return 34n;
  } else if (al_equal(sname, "unlinkat")) {
    return 35n;
  } else if (al_equal(sname, "renameat")) {
    return 38n;
  } else if (al_equal(sname, "ftruncate")) {
    return 46n;
  } else if (al_equal(sname, "chdir")) {
    return 49n;
  } else if (al_equal(sname, "fchmod")) {
    return 52n;
  } else if (al_equal(sname, "fchmodat")) {
    return 53n;
  } else if (al_equal(sname, "openat")) {
    return 56n;
  } else if (al_equal(sname, "close")) {
    return 57n;
  } else if (al_equal(sname, "pipe2")) {
    return 59n;
  } else if (al_equal(sname, "getdents64")) {
    return 61n;
  } else if (al_equal(sname, "lseek")) {
    return 62n;
  } else if (al_equal(sname, "read")) {
    return 63n;
  } else if (al_equal(sname, "write")) {
    return 64n;
  } else if (al_equal(sname, "readv")) {
    return 65n;
  } else if (al_equal(sname, "writev")) {
    return 66n;
  } else if (al_equal(sname, "pread64")) {
    return 67n;
  } else if (al_equal(sname, "pwrite64")) {
    return 68n;
  } else if (al_equal(sname, "ppoll")) {
    return 73n;
  } else if (al_equal(sname, "readlinkat")) {
    return 78n;
  } else if (al_equal(sname, "newfstatat")) {
    return 79n;
  } else if (al_equal(sname, "fstat")) {
    return 80n;
  } else if (al_equal(sname, "fsync")) {
    return 82n;
  } else if (al_equal(sname, "fdatasync")) {
    return 83n;
  } else if (al_equal(sname, "exit")) {
    return 93n;
  } else if (al_equal(sname, "exit_group")) {
    return 94n;
  } else if (al_equal(sname, "futex")) {
    return 98n;
  } else if (al_equal(sname, "nanosleep")) {
    return 101n;
  } else if (al_equal(sname, "clock_gettime")) {
    return 113n;
  } else if (al_equal(sname, "sched_yield")) {
    return 124n;
  } else if (al_equal(sname, "kill")) {
    return 129n;
  } else if (al_equal(sname, "rt_sigaction")) {
    return 134n;
  } else if (al_equal(sname, "getrlimit")) {
    return 163n;
  } else if (al_equal(sname, "umask")) {
    return 166n;
  } else if (al_equal(sname, "prctl")) {
    return 167n;
  } else if (al_equal(sname, "getpid")) {
    return 172n;
  } else if (al_equal(sname, "getppid")) {
    return 173n;
  } else if (al_equal(sname, "getuid")) {
    return 174n;
  } else if (al_equal(sname, "geteuid")) {
    return 175n;
  } else if (al_equal(sname, "getgid")) {
    return 176n;
  } else if (al_equal(sname, "getegid")) {
    return 177n;
  } else if (al_equal(sname, "gettid")) {
    return 178n;
  } else if (al_equal(sname, "socket")) {
    return 198n;
  } else if (al_equal(sname, "bind")) {
    return 200n;
  } else if (al_equal(sname, "listen")) {
    return 201n;
  } else if (al_equal(sname, "accept")) {
    return 202n;
  } else if (al_equal(sname, "connect")) {
    return 203n;
  } else if (al_equal(sname, "sendto")) {
    return 206n;
  } else if (al_equal(sname, "recvfrom")) {
    return 207n;
  } else if (al_equal(sname, "setsockopt")) {
    return 208n;
  } else if (al_equal(sname, "getsockopt")) {
    return 209n;
  } else if (al_equal(sname, "shutdown")) {
    return 210n;
  } else if (al_equal(sname, "brk")) {
    return 214n;
  } else if (al_equal(sname, "munmap")) {
    return 215n;
  } else if (al_equal(sname, "clone")) {
    return 220n;
  } else if (al_equal(sname, "execve")) {
    return 221n;
  } else if (al_equal(sname, "mmap")) {
    return 222n;
  } else if (al_equal(sname, "mprotect")) {
    return 226n;
  } else if (al_equal(sname, "accept4")) {
    return 242n;
  } else if (al_equal(sname, "wait4")) {
    return 260n;
  } else if (al_equal(sname, "prlimit64")) {
    return 261n;
  } else if (al_equal(sname, "renameat2")) {
    return 276n;
  } else if (al_equal(sname, "seccomp")) {
    return 277n;
  } else if (al_equal(sname, "getrandom")) {
    return 278n;
  } else if (al_equal(sname, "statx")) {
    return 291n;
  } else if (al_equal(sname, "close_range")) {
    return 436n;
  } else {
    return null;
  }
}

/** Test whether an AIR opcode name is one of the 10 integer comparison ops (`l.eq`..`l.uge`). */
export function xaBeA64CmpOpP(opstr: unknown): unknown {
  const n = al_len(opstr);
  if (((n < 4n) || (n > 5n) || (!(al_at(opstr, 0n) === 108n)))) {
    return null;
  } else {
    switch (al_at(opstr, 2n)) {
      case 101n:
      {
        return al_equal(opstr, "l.eq");
      }
      case 110n:
      {
        return al_equal(opstr, "l.ne");
      }
      case 108n:
      {
        return (al_equal(opstr, "l.lt") || al_equal(opstr, "l.le"));
      }
      case 103n:
      {
        return (al_equal(opstr, "l.gt") || al_equal(opstr, "l.ge"));
      }
      case 117n:
      {
        return (
          al_equal(opstr, "l.ult") ||
          (al_equal(opstr, "l.ule") || (al_equal(opstr, "l.ugt") || al_equal(opstr, "l.uge")))
        );
      }
      default:
      {
        return null;
      }
    }
  }
}

/** Map an AIR integer comparison opcode to its ARMv8 condition code (`eq/ne/lt/le/gt/ge/cc/ls/hi/cs`). */
export function xaBeA64CmpOpCc(opstr: unknown): unknown {
  if (al_equal(opstr, "l.eq")) {
    return "eq";
  } else if (al_equal(opstr, "l.ne")) {
    return "ne";
  } else if (al_equal(opstr, "l.lt")) {
    return "lt";
  } else if (al_equal(opstr, "l.le")) {
    return "le";
  } else if (al_equal(opstr, "l.gt")) {
    return "gt";
  } else if (al_equal(opstr, "l.ge")) {
    return "ge";
  } else if (al_equal(opstr, "l.ult")) {
    return "cc";
  } else if (al_equal(opstr, "l.ule")) {
    return "ls";
  } else if (al_equal(opstr, "l.ugt")) {
    return "hi";
  } else {
    return "cs";
  }
}

/**
 * Main per-instruction lowering dispatcher
 * Classify a `l.select` arm (`gpr`, `zero` for XZR, `dmem`, `mem`, or `imm`) to choose branchless `csel` vs branch.
 */
export function xaBeA64SelArmKind(op: unknown, locMap: unknown, vmap: unknown, fr: unknown): unknown {
  if (al_eq(xaAirVOpTag(op), sym("var"))) {
    const xloc = xaBeA64VregLoc(xaAirVOpArg1(op), locMap, vmap, fr);
    if (al_eq(head(xloc), sym("gpr"))) {
      return cons(sym("gpr"), tail(xloc));
    } else if ((al_eq(head(xloc), sym("mem")) && al_truthy(xaBeA64OffDirectP(tail(xloc), 8n)))) {
      return cons(sym("dmem"), null);
    } else {
      return cons(sym("mem"), null);
    }
  } else if ((al_eq(xaAirVOpTag(op), sym("imm-i")) && al_equal(xaAirVOpArg1(op), 0n))) {
    return cons(sym("zero"), 31n);
  } else {
    return cons(sym("imm"), null);
  }
}

/** Emit an unrolled 16B (`ldp`/`stp`), 8B, 4B, 2B, 1B copy sequence for constant `l.memcpy` lengths <= 64 bytes. */
export function xaBeA64EmitMemcpyUnroll(off: unknown, rem: unknown, st: unknown): unknown {
  if ((rem <= 0n)) {
    return st;
  } else if ((rem >= 16n)) {
    const q = al_div(off, 8n);
    const __th_1 = st;
    const __th_2 = xaBeA64Emit([sym("ldp-off"), 16n, 17n, 1n, q], __th_1);
    const __th_3 = xaBeA64Emit([sym("stp-off"), 16n, 17n, 0n, q], __th_2);
    return xaBeA64EmitMemcpyUnroll(al_wrap((off + 16n)), al_wrap((rem - 16n)), __th_3);
  } else if ((rem >= 8n)) {
    const __th_1 = st;
    const __th_2 = xaBeA64Emit([sym("ldr-x"), 16n, 1n, off], __th_1);
    const __th_3 = xaBeA64Emit([sym("str-x"), 16n, 0n, off], __th_2);
    return xaBeA64EmitMemcpyUnroll(al_wrap((off + 8n)), al_wrap((rem - 8n)), __th_3);
  } else if ((rem >= 4n)) {
    const __th_1 = st;
    const __th_2 = xaBeA64Emit([sym("ldr-w"), 16n, 1n, off], __th_1);
    const __th_3 = xaBeA64Emit([sym("str-w"), 16n, 0n, off], __th_2);
    return xaBeA64EmitMemcpyUnroll(al_wrap((off + 4n)), al_wrap((rem - 4n)), __th_3);
  } else if ((rem >= 2n)) {
    const __th_1 = st;
    const __th_2 = xaBeA64Emit([sym("ldr-h"), 16n, 1n, off], __th_1);
    const __th_3 = xaBeA64Emit([sym("str-h"), 16n, 0n, off], __th_2);
    return xaBeA64EmitMemcpyUnroll(al_wrap((off + 2n)), al_wrap((rem - 2n)), __th_3);
  } else {
    const __th_1 = st;
    const __th_2 = xaBeA64Emit([sym("ldr-b"), 16n, 1n, off], __th_1);
    const __th_3 = xaBeA64Emit([sym("str-b"), 16n, 0n, off], __th_2);
    return xaBeA64EmitMemcpyUnroll(al_wrap((off + 1n)), al_wrap((rem - 1n)), __th_3);
  }
}

/**
 * Main per-instruction AArch64 lowering dispatcher covering all AIR-L ALU, FP, SIMD, memory,
 * atomic, closure, arena, catch, syscall, icache-flush (`dc-cvau`/`ic-ivau`), and call instructions.
 */
export function xaBeA64LowerInst(ins: unknown, ipos: unknown, airFn: unknown, ctx: unknown, st: unknown): unknown {
  const op0 = xaAirInstOp(ins);
  const opstr = (stringp(op0) ? op0 : String(op0));
  const c0 = ((al_len(opstr) > 0n) ? al_at(opstr, 0n) : 0n);
  const args = xaAirInstArgs(ins);
  const dsts = xaAirInstDsts(ins);
  const fnLblMap = al_at(ctx, 0n);
  const dataMap = al_at(ctx, 1n);
  const locMap = al_at(ctx, 2n);
  const vmap = al_at(ctx, 3n);
  const fr = al_at(ctx, 4n);
  const raRes = al_at(ctx, 5n);
  const blkLblMap = al_at(ctx, 6n);
  const bmap = al_at(ctx, 7n);
  const valtbl = xaAirFnValtbl(airFn);
  const hasD0 = pairp(dsts);
  const d0 = (al_truthy(hasD0) ? head(dsts) : null);
  const d0Ty = (al_truthy(hasD0) ? xaAirVDstType(d0) : "val");
  const d0Xloc = (al_truthy(hasD0) ? xaBeA64VregLoc(xaAirVDstName(d0), locMap, vmap, fr) : null);
  if ((c0 === 99n)) {
    if ((al_equal(opstr, "call") || al_equal(opstr, "call.u"))) {
      const cname = xaAirVCalleeName(args);
      const flbl = xaBeA64FnLbl(cname, fnLblMap);
      const st0 = ((xaListLen(dsts) > 1n) ? xaBeA64Emit([sym("str-x"), 31n, 28n, 224n], st) : st);
      const st1 = (() => {
        const __th_1 = st0;
        const __th_2 = xaBeA64EmitFixedArgsSetup(tail(args), null, valtbl, locMap, vmap, fr, dataMap, __th_1);
        return xaBeA64Emit([sym("bl"), flbl], __th_2);
      })();
      return xaBeA64EmitRecvResults(dsts, locMap, vmap, fr, st1);
    } else if (al_equal(opstr, "call.rt")) {
      return xaBeA64EmitCallRt(dsts, args, locMap, vmap, fr, valtbl, dataMap, st);
    } else if (al_equal(opstr, "call.clo")) {
      return xaBeA64EmitCallClo(dsts, args, locMap, vmap, fr, valtbl, dataMap, st);
    } else {
      throw new Error(("Unsupported AIR-L instruction in xa_be_a64: " + opstr));
    }
  } else if ((c0 === 104n)) {
    if (al_equal(opstr, "h.const")) {
      return xaBeA64StoreConstXloc(d0Xloc, head(args), true, dataMap, st);
    } else if (al_equal(opstr, "h.refine")) {
      return xaBeA64MoveOpToXloc(d0Xloc, head(args), locMap, vmap, fr, null, dataMap, st);
    } else if (al_equal(opstr, "h.clo.new")) {
      return xaBeA64EmitCloNew(d0Xloc, args, fnLblMap, locMap, vmap, fr, dataMap, st);
    } else if (al_equal(opstr, "h.mv.call")) {
      return xaBeA64EmitCallClo(dsts, args, locMap, vmap, fr, valtbl, dataMap, st);
    } else if (al_equal(opstr, "h.arena.enter")) {
      return xaBeA64Emit([sym("bl"), "rt_arena_enter"], st);
    } else if (al_equal(opstr, "h.arena.exit")) {
      return xaBeA64EmitArenaExit(dsts, args, ipos, raRes, locMap, vmap, fr, dataMap, st);
    } else if (al_equal(opstr, "h.catch.enter")) {
      return xaBeA64EmitCatchEnter(args, blkLblMap, bmap, st);
    } else if (al_equal(opstr, "h.catch.exit")) {
      const __th_1 = st;
      const __th_2 = xaBeA64Emit([sym("ldr-x"), 16n, 28n, 208n], __th_1);
      const __th_3 = xaBeA64Emit([sym("ldr-x"), 16n, 16n, 0n], __th_2);
      return xaBeA64Emit([sym("str-x"), 16n, 28n, 208n], __th_3);
    } else {
      throw new Error(("Unsupported AIR-L instruction in xa_be_a64: " + opstr));
    }
  } else if ((c0 === 118n)) {
    if ((!(al_truthy(xaBeA64VChkInst(opstr, args, d0Ty, valtbl))))) {
      return st;
    } else if (al_equal(opstr, "v.load")) {
      const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
      const rem = (al_truthy(hasTy) ? tail(args) : args);
      return xaBeA64EmitVLoad(d0Xloc, d0Ty, rem, locMap, vmap, fr, dataMap, st);
    } else if (al_equal(opstr, "v.store")) {
      const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
      const rem = (al_truthy(hasTy) ? tail(args) : args);
      const vty = (al_truthy(hasTy) ? xaAirVOpArg1(head(args)) : xaAirVOpType(nth(2n, rem), valtbl));
      return xaBeA64EmitVStore(vty, rem, locMap, vmap, fr, dataMap, st);
    } else if ((al_equal(opstr, "v.add") ||
      al_equal(opstr, "v.mul") ||
      al_equal(opstr, "v.cmpeq") ||
      al_equal(opstr, "v.or"))) {
      const opA = nth(0n, args);
      const opB = nth(1n, args);
      const vty = xaAirVOpType(opA, valtbl);
      const mn = xaBeA64VNeonMn(opstr, nth(0n, xaBeA64VecInfo(vty)));
      if ((mn === null)) {
        return xaBeA64EmitVLaneOp(opstr, d0Xloc, vty, opA, opB, null, locMap, vmap, fr, dataMap, st);
      } else {
        return xaBeA64EmitVNeonBin(mn, xaBeA64VOpArr(opstr, vty), d0Xloc, opA, opB, locMap, vmap, fr, dataMap, st);
      }
    } else if (al_equal(opstr, "v.fma")) {
      const opA = nth(0n, args);
      const opB = nth(1n, args);
      const opC = nth(2n, args);
      const vty = xaAirVOpType(opA, valtbl);
      const mn = xaBeA64VNeonMn(opstr, nth(0n, xaBeA64VecInfo(vty)));
      if ((mn === null)) {
        return xaBeA64EmitVLaneOp(opstr, d0Xloc, vty, opA, opB, opC, locMap, vmap, fr, dataMap, st);
      } else {
        return xaBeA64EmitVNeonFma(mn, xaBeA64VArrOf(vty), d0Xloc, opA, opB, opC, locMap, vmap, fr, dataMap, st);
      }
    } else if (al_equal(opstr, "v.movemask")) {
      const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
      const srcOp = (al_truthy(hasTy) ? nth(1n, args) : head(args));
      return xaBeA64EmitVMovemask(d0Xloc, srcOp, valtbl, locMap, vmap, fr, dataMap, st);
    } else if (al_equal(opstr, "v.broadcast")) {
      const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
      const srcOp = (al_truthy(hasTy) ? nth(1n, args) : head(args));
      return xaBeA64EmitVBroadcast(d0Xloc, d0Ty, srcOp, locMap, vmap, fr, dataMap, st);
    } else if (al_equal(opstr, "v.reduce")) {
      const r = xaBeA64EmitVNeonReduce(d0Xloc, args, valtbl, locMap, vmap, fr, dataMap, st);
      if ((r === null)) {
        return xaBeA64EmitVReduce(d0Xloc, args, valtbl, locMap, vmap, fr, dataMap, st);
      } else {
        return r;
      }
    } else if (al_equal(opstr, "v.widen")) {
      const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
      const srcOp = (al_truthy(hasTy) ? nth(1n, args) : head(args));
      return xaBeA64EmitVWiden(d0Xloc, d0Ty, srcOp, locMap, vmap, fr, dataMap, st);
    } else if (al_equal(opstr, "v.extract")) {
      const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
      const rem = (al_truthy(hasTy) ? tail(args) : args);
      return xaBeA64EmitVExtract(d0Xloc, d0Ty, nth(0n, rem), xaAirVOpArg1(nth(1n, rem)), valtbl, locMap, vmap, fr, dataMap, st);
    } else if (al_equal(opstr, "v.zeroupper")) {
      return st;
    } else {
      throw new Error(("Unsupported AIR-L instruction in xa_be_a64: " + opstr));
    }
  } else if (al_equal(opstr, "l.load")) {
    return xaBeA64EmitLoad(d0Xloc, args, d0Ty, null, locMap, vmap, fr, dataMap, st);
  } else if (al_equal(opstr, "l.store")) {
    return xaBeA64EmitStore(args, null, locMap, vmap, fr, dataMap, st);
  } else if (al_equal(opstr, "l.add")) {
    return xaBeA64EmitAluGpr(sym("add-r"), sym("add"), d0Xloc, nth(0n, args), nth(1n, args), d0Ty, locMap, vmap, fr, dataMap, st);
  } else if (al_equal(opstr, "l.and")) {
    return xaBeA64EmitAluGpr(sym("and-r"), sym("and"), d0Xloc, nth(0n, args), nth(1n, args), d0Ty, locMap, vmap, fr, dataMap, st);
  } else if (al_equal(opstr, "l.sub")) {
    return xaBeA64EmitAluGpr(sym("sub-r"), sym("sub"), d0Xloc, nth(0n, args), nth(1n, args), d0Ty, locMap, vmap, fr, dataMap, st);
  } else if (al_truthy(xaBeA64CmpOpP(opstr))) {
    return xaBeA64EmitCmpB1(xaBeA64CmpOpCc(opstr), d0Xloc, nth(0n, args), nth(1n, args), locMap, vmap, fr, dataMap, st);
  } else if (al_equal(opstr, "l.clo.self")) {
    return st;
  } else if ((al_equal(opstr, "l.val.bits") ||
    al_equal(opstr, "l.ptr.to.i64") ||
    al_equal(opstr, "l.i64.to.ptr") ||
    al_equal(opstr, "l.val.from.i64"))) {
    return xaBeA64MoveOpToXloc(d0Xloc, head(args), locMap, vmap, fr, null, dataMap, st);
  } else if (al_equal(opstr, "l.ptr.add")) {
    return xaBeA64EmitAluGpr(sym("add-r"), sym("add"), d0Xloc, nth(0n, args), nth(1n, args), "i64", locMap, vmap, fr, dataMap, st);
  } else if (al_equal(opstr, "l.hp.get")) {
    return xaBeA64StoreGpr(d0Xloc, 27n, st);
  } else if (al_equal(opstr, "l.hp.set")) {
    return xaBeA64LoadOpGpr(head(args), 27n, locMap, vmap, fr, null, dataMap, st);
  } else if (al_equal(opstr, "l.hl.get")) {
    return xaBeA64StoreGpr(d0Xloc, 26n, st);
  } else if (al_equal(opstr, "l.hl.set")) {
    return xaBeA64LoadOpGpr(head(args), 26n, locMap, vmap, fr, null, dataMap, st);
  } else if (al_equal(opstr, "l.fp.get")) {
    return xaBeA64StoreGpr(d0Xloc, 29n, st);
  } else if (al_equal(opstr, "l.alloca")) {
    const dname = String(xaAirVDstName(d0));
    const aoff = xaBeA64FrAllocaMap(fr).get(dname);
    if ((aoff === null)) {
      throw new Error(("Missing A64 alloca frame slot for: " + dname));
    } else {
      const effOff = (xaBeA64FrAllocaBase(fr) + aoff);
      const dg = xaBeA64OpGprId(d0Xloc);
      const rD = ((dg >= 0n) ? dg : 16n);
      const st1 = xaBeA64EmitAddOff(rD, 29n, effOff, 17n, st);
      return xaBeA64StoreGpr(d0Xloc, rD, st1);
    }
  } else if (al_equal(opstr, "l.icache.flush")) {
    const ldcR = xaBeA64NewLbl(".La_icdc_", st);
    const ldc = head(ldcR);
    const ldcdR = xaBeA64NewLbl(".La_icdcd_", tail(ldcR));
    const ldcd = head(ldcdR);
    const licR = xaBeA64NewLbl(".La_icic_", tail(ldcdR));
    const lic = head(licR);
    const licdR = xaBeA64NewLbl(".La_icicd_", tail(licR));
    const licd = head(licdR);
    const ldnR = xaBeA64NewLbl(".La_icdn_", tail(licdR));
    const ldn = head(ldnR);
    const __th_1 = tail(ldnR);
    const __th_2 = xaBeA64Emit([sym("stp-pre"), 9n, 10n, 31n, -4n], __th_1);
    const __th_3 = xaBeA64Emit([sym("stp-off"), 11n, 12n, 31n, 2n], __th_2);
    const __th_4 = xaBeA64LoadOpGpr(nth(0n, args), 16n, locMap, vmap, fr, null, dataMap, __th_3);
    const __th_5 = xaBeA64LoadOpGpr(nth(1n, args), 10n, locMap, vmap, fr, null, dataMap, __th_4);
    const __th_6 = xaBeA64Emit([sym("mov-rr"), 9n, 16n], __th_5);
    const __th_7 = xaBeA64Emit([sym("cmp-i"), 10n, 0n], __th_6);
    const __th_8 = xaBeA64Emit([sym("bcond"), "le", ldn], __th_7);
    const __th_9 = xaBeA64Emit([sym("add-r"), 10n, 9n, 10n], __th_8);
    const __th_10 = xaBeA64Emit([sym("mrs-ctr-el0"), 11n], __th_9);
    const __th_11 = xaBeA64Emit([sym("ubfm"), 12n, 11n, 16n, 19n], __th_10);
    const __th_12 = xaBeA64Emit([sym("movz"), 16n, 4n, 0n], __th_11);
    const __th_13 = xaBeA64Emit([sym("lslv"), 12n, 16n, 12n], __th_12);
    const __th_14 = xaBeA64Emit([sym("sub-i"), 16n, 12n, 1n], __th_13);
    const __th_15 = xaBeA64Emit([sym("mvn-r"), 16n, 16n], __th_14);
    const __th_16 = xaBeA64Emit([sym("and-r"), 16n, 9n, 16n], __th_15);
    const __th_17 = xaBeA64Emit([sym("lbl"), ldc], __th_16);
    const __th_18 = xaBeA64Emit([sym("cmp-r"), 16n, 10n], __th_17);
    const __th_19 = xaBeA64Emit([sym("bcond"), "cs", ldcd], __th_18);
    const __th_20 = xaBeA64Emit([sym("dc-cvau"), 16n], __th_19);
    const __th_21 = xaBeA64Emit([sym("add-r"), 16n, 16n, 12n], __th_20);
    const __th_22 = xaBeA64Emit([sym("b"), ldc], __th_21);
    const __th_23 = xaBeA64Emit([sym("lbl"), ldcd], __th_22);
    const __th_24 = xaBeA64Emit([sym("dsb-ish")], __th_23);
    const __th_25 = xaBeA64Emit([sym("and-bm"), 12n, 11n, 0n, 3n], __th_24);
    const __th_26 = xaBeA64Emit([sym("movz"), 16n, 4n, 0n], __th_25);
    const __th_27 = xaBeA64Emit([sym("lslv"), 12n, 16n, 12n], __th_26);
    const __th_28 = xaBeA64Emit([sym("sub-i"), 16n, 12n, 1n], __th_27);
    const __th_29 = xaBeA64Emit([sym("mvn-r"), 16n, 16n], __th_28);
    const __th_30 = xaBeA64Emit([sym("and-r"), 16n, 9n, 16n], __th_29);
    const __th_31 = xaBeA64Emit([sym("lbl"), lic], __th_30);
    const __th_32 = xaBeA64Emit([sym("cmp-r"), 16n, 10n], __th_31);
    const __th_33 = xaBeA64Emit([sym("bcond"), "cs", licd], __th_32);
    const __th_34 = xaBeA64Emit([sym("ic-ivau"), 16n], __th_33);
    const __th_35 = xaBeA64Emit([sym("add-r"), 16n, 16n, 12n], __th_34);
    const __th_36 = xaBeA64Emit([sym("b"), lic], __th_35);
    const __th_37 = xaBeA64Emit([sym("lbl"), licd], __th_36);
    const __th_38 = xaBeA64Emit([sym("dsb-ish")], __th_37);
    const __th_39 = xaBeA64Emit([sym("isb")], __th_38);
    const __th_40 = xaBeA64Emit([sym("lbl"), ldn], __th_39);
    const __th_41 = xaBeA64Emit([sym("ldp-off"), 11n, 12n, 31n, 2n], __th_40);
    return xaBeA64Emit([sym("ldp-post"), 9n, 10n, 31n, 4n], __th_41);
  } else if (al_equal(opstr, "l.sym.addr")) {
    const lbl = String(xaAirVOpArg1(nth(0n, args)));
    const dg = xaBeA64OpGprId(d0Xloc);
    const rD = ((dg >= 0n) ? dg : 16n);
    const __th_1 = st;
    const __th_2 = xaBeA64Emit([sym("adr-lbl"), rD, lbl], __th_1);
    return xaBeA64StoreGpr(d0Xloc, rD, __th_2);
  } else if (al_equal(opstr, "l.fix.word")) {
    if (al_truthy(xaBeA64AttrFlagP(xaAirInstAttrs(ins), "tag0"))) {
      return xaBeA64MoveOpToXloc(d0Xloc, head(args), locMap, vmap, fr, null, dataMap, st);
    } else {
      const rD = ((xaBeA64OpGprId(d0Xloc) >= 0n) ? xaBeA64OpGprId(d0Xloc) : 16n);
      const __th_1 = st;
      const __th_2 = xaBeA64LoadOpGpr(head(args), rD, locMap, vmap, fr, null, dataMap, __th_1);
      const __th_3 = xaBeA64EmitBitm(sym("and-bm"), sym("and-r"), rD, rD, -8n, 17n, __th_2);
      return xaBeA64StoreGpr(d0Xloc, rD, __th_3);
    }
  } else if (al_equal(opstr, "l.bitcast")) {
    const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
    const srcOp = (al_truthy(hasTy) ? nth(1n, args) : head(args));
    const dty = String(d0Ty);
    if ((al_equal(dty, "f32") && al_eq(xaAirVOpTag(srcOp), sym("imm-f")))) {
      const dx = xaBeA64OpFprId(d0Xloc);
      const tx = ((dx >= 0n) ? dx : 30n);
      const __th_1 = st;
      const __th_2 = xaBeA64LoadOpFprTyped(srcOp, "f32", tx, locMap, vmap, fr, dataMap, __th_1);
      return xaBeA64StoreFpr(d0Xloc, tx, fr, __th_2);
    } else if (al_equal(dty, "i32")) {
      const s1 = xaBeA64MoveOpToXloc(d0Xloc, srcOp, locMap, vmap, fr, null, dataMap, st);
      const dg = xaBeA64OpGprId(d0Xloc);
      if ((dg >= 0n)) {
        return xaBeA64WrapRegWidth(dg, "i32", true, s1);
      } else {
        const __th_1 = s1;
        const __th_2 = xaBeA64LoadGpr(d0Xloc, 16n, __th_1);
        const __th_3 = xaBeA64WrapRegWidth(16n, "i32", true, __th_2);
        return xaBeA64StoreGpr(d0Xloc, 16n, __th_3);
      }
    } else {
      return xaBeA64MoveOpToXloc(d0Xloc, srcOp, locMap, vmap, fr, null, dataMap, st);
    }
  } else if (al_equal(opstr, "l.zext")) {
    const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
    const srcOp = (al_truthy(hasTy) ? nth(1n, args) : head(args));
    const sty = String(xaAirVOpType(srcOp, valtbl));
    const rD = ((xaBeA64OpGprId(d0Xloc) >= 0n) ? xaBeA64OpGprId(d0Xloc) : 16n);
    const st1 = xaBeA64LoadOpGpr(srcOp, rD, locMap, vmap, fr, null, dataMap, st);
    const __th_1 = ((!(al_equal(sty, "b1"))) ? xaBeA64WrapRegWidth(rD, sty, null, st1) : (al_truthy(xaAirOptLCmpResultP(srcOp, valtbl)) ? st1 : xaBeA64Emit([sym("and-bm"), rD, rD, 0n, 0n], st1)));
    const __th_2 = xaBeA64WrapRegWidth(rD, String(d0Ty), true, __th_1);
    return xaBeA64StoreGpr(d0Xloc, rD, __th_2);
  } else if (al_equal(opstr, "l.sext")) {
    const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
    const srcOp = (al_truthy(hasTy) ? nth(1n, args) : head(args));
    const sty = String(xaAirVOpType(srcOp, valtbl));
    const rD = ((xaBeA64OpGprId(d0Xloc) >= 0n) ? xaBeA64OpGprId(d0Xloc) : 16n);
    const __th_1 = st;
    const __th_2 = xaBeA64LoadOpGpr(srcOp, rD, locMap, vmap, fr, null, dataMap, __th_1);
    const __th_3 = xaBeA64WrapRegWidth(rD, sty, true, __th_2);
    return xaBeA64StoreGpr(d0Xloc, rD, __th_3);
  } else if (al_equal(opstr, "l.trunc")) {
    const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
    const srcOp = (al_truthy(hasTy) ? nth(1n, args) : head(args));
    const rD = ((xaBeA64OpGprId(d0Xloc) >= 0n) ? xaBeA64OpGprId(d0Xloc) : 16n);
    const __th_1 = st;
    const __th_2 = xaBeA64LoadOpGpr(srcOp, rD, locMap, vmap, fr, null, dataMap, __th_1);
    const __th_3 = xaBeA64WrapRegWidth(rD, String(d0Ty), true, __th_2);
    return xaBeA64StoreGpr(d0Xloc, rD, __th_3);
  } else if (al_equal(opstr, "l.mul")) {
    return xaBeA64EmitAluGpr(sym("mul"), sym("mul"), d0Xloc, nth(0n, args), nth(1n, args), String(d0Ty), locMap, vmap, fr, dataMap, st);
  } else if (al_equal(opstr, "l.or")) {
    return xaBeA64EmitAluGpr(sym("orr-r"), sym("or"), d0Xloc, nth(0n, args), nth(1n, args), String(d0Ty), locMap, vmap, fr, dataMap, st);
  } else if (al_equal(opstr, "l.xor")) {
    return xaBeA64EmitAluGpr(sym("eor-r"), sym("xor"), d0Xloc, nth(0n, args), nth(1n, args), String(d0Ty), locMap, vmap, fr, dataMap, st);
  } else if (al_equal(opstr, "l.not")) {
    const rD = ((xaBeA64OpGprId(d0Xloc) >= 0n) ? xaBeA64OpGprId(d0Xloc) : 16n);
    const __th_1 = st;
    const __th_2 = xaBeA64LoadOpGpr(head(args), rD, locMap, vmap, fr, null, dataMap, __th_1);
    const __th_3 = xaBeA64Emit([sym("mvn-r"), rD, rD], __th_2);
    const __th_4 = xaBeA64WrapRegWidth(rD, String(d0Ty), true, __th_3);
    return xaBeA64StoreGpr(d0Xloc, rD, __th_4);
  } else if (al_equal(opstr, "l.neg")) {
    const rD = ((xaBeA64OpGprId(d0Xloc) >= 0n) ? xaBeA64OpGprId(d0Xloc) : 16n);
    const __th_1 = st;
    const __th_2 = xaBeA64LoadOpGpr(head(args), rD, locMap, vmap, fr, null, dataMap, __th_1);
    const __th_3 = xaBeA64Emit([sym("neg-r"), rD, rD], __th_2);
    const __th_4 = xaBeA64WrapRegWidth(rD, String(d0Ty), true, __th_3);
    return xaBeA64StoreGpr(d0Xloc, rD, __th_4);
  } else if ((al_equal(opstr, "l.add.ovf") ||
    al_equal(opstr, "l.sub.ovf") ||
    al_equal(opstr, "l.mul.ovf") ||
    al_equal(opstr, "l.add.c") ||
    al_equal(opstr, "l.sub.c"))) {
    const d1Xloc = xaBeA64VregLoc(xaAirVDstName(nth(1n, dsts)), locMap, vmap, fr);
    const kind = (al_equal(opstr, "l.add.ovf") ? sym("add-ovf") : (al_equal(opstr, "l.sub.ovf") ? sym("sub-ovf") : (al_equal(opstr, "l.add.c") ? sym("add-c") : (al_equal(opstr, "l.sub.c") ? sym("sub-c") : sym("mul-ovf")))));
    return tail(xaBeA64EmitAluOvfCore(kind, d0Xloc, d1Xloc, true, nth(0n, args), nth(1n, args), locMap, vmap, fr, dataMap, st));
  } else if (al_equal(opstr, "l.shl")) {
    return xaBeA64EmitShift("shl", String(d0Ty), d0Xloc, nth(0n, args), nth(1n, args), locMap, vmap, fr, dataMap, st);
  } else if (al_equal(opstr, "l.shr")) {
    return xaBeA64EmitShift("shr", String(d0Ty), d0Xloc, nth(0n, args), nth(1n, args), locMap, vmap, fr, dataMap, st);
  } else if (al_equal(opstr, "l.sar")) {
    return xaBeA64EmitShift("sar", String(d0Ty), d0Xloc, nth(0n, args), nth(1n, args), locMap, vmap, fr, dataMap, st);
  } else if ((al_equal(opstr, "l.sdiv") ||
    al_equal(opstr, "l.udiv") ||
    al_equal(opstr, "l.srem") ||
    al_equal(opstr, "l.urem"))) {
    return xaBeA64EmitDivrem(opstr, d0Ty, d0Xloc, nth(0n, args), nth(1n, args), locMap, vmap, fr, dataMap, st);
  } else if ((al_equal(opstr, "l.mulh") || al_equal(opstr, "l.umulh"))) {
    const opA = nth(0n, args);
    const opB = nth(1n, args);
    const dg = xaBeA64OpGprId(d0Xloc);
    const ag = (
      al_eq(xaAirVOpTag(opA), sym("var"))
        ? xaBeA64OpGprId(xaBeA64VregLoc(xaAirVOpArg1(opA), locMap, vmap, fr))
        : -1n
    );
    const bg = (
      al_eq(xaAirVOpTag(opB), sym("var"))
        ? xaBeA64OpGprId(xaBeA64VregLoc(xaAirVOpArg1(opB), locMap, vmap, fr))
        : -1n
    );
    const rD = ((dg >= 0n) ? dg : 16n);
    const ra = ((ag >= 0n) ? ag : 16n);
    const rb = ((bg >= 0n) ? bg : 17n);
    const mulhOp = (al_equal(opstr, "l.mulh") ? sym("smulh") : sym("umulh"));
    const st1 = ((ag >= 0n) ? st : xaBeA64LoadOpGpr(opA, 16n, locMap, vmap, fr, null, dataMap, st));
    const st2 = ((bg >= 0n) ? st1 : xaBeA64LoadOpGpr(opB, 17n, locMap, vmap, fr, null, dataMap, st1));
    const __th_1 = st2;
    const __th_2 = xaBeA64Emit([mulhOp, rD, ra, rb], __th_1);
    return xaBeA64StoreGpr(d0Xloc, rD, __th_2);
  } else if (al_equal(opstr, "l.select")) {
    const opC = nth(0n, args);
    const opT = nth(1n, args);
    const opF = nth(2n, args);
    const dg = xaBeA64OpGprId(d0Xloc);
    const kt = ((dg >= 0n) ? xaBeA64SelArmKind(opT, locMap, vmap, fr) : null);
    const kf = ((dg >= 0n) ? xaBeA64SelArmKind(opF, locMap, vmap, fr) : null);
    if (((dg >= 0n) &&
      (!al_truthy(xaAirVFloatTypeP(d0Ty))) &&
      (!(al_eq(head(kt), sym("mem")) && al_eq(head(kf), sym("mem")))))) {
      const cg = (
        al_eq(xaAirVOpTag(opC), sym("var"))
          ? xaBeA64OpGprId(xaBeA64VregLoc(xaAirVOpArg1(opC), locMap, vmap, fr))
          : -1n
      );
      const st1 = (
        (cg >= 0n)
          ? xaBeA64Emit([sym("cmp-i"), cg, 0n], st)
          : (() => {
            const __th_1 = st;
            const __th_2 = xaBeA64LoadOpGpr(opC, 16n, locMap, vmap, fr, null, dataMap, __th_1);
            return xaBeA64Emit([sym("cmp-i"), 16n, 0n], __th_2);
          })()
      );
      const rt = (al_eq(head(kt), sym("gpr")) ? tail(kt) : (al_eq(head(kt), sym("zero")) ? 31n : 16n));
      const rf = (al_eq(head(kf), sym("gpr")) ? tail(kf) : (al_eq(head(kf), sym("zero")) ? 31n : 17n));
      const st2 = (
        al_eq(head(kf), sym("mem"))
          ? (() => {
            const sF = xaBeA64LoadOpGpr(opF, 17n, locMap, vmap, fr, null, dataMap, st1);
            if ((rt === 16n)) {
              return xaBeA64LoadOpGpr(opT, 16n, locMap, vmap, fr, null, dataMap, sF);
            } else {
              return sF;
            }
          })()
          : (() => {
            const sT = ((rt === 16n) ? xaBeA64LoadOpGpr(opT, 16n, locMap, vmap, fr, null, dataMap, st1) : st1);
            if ((rf === 17n)) {
              return xaBeA64LoadOpGpr(opF, 17n, locMap, vmap, fr, null, dataMap, sT);
            } else {
              return sT;
            }
          })()
      );
      return xaBeA64Emit([sym("csel"), dg, rt, rf, "ne"], st2);
    } else {
      const lfR = xaBeA64NewLbl(".Lself_", st);
      const lf = head(lfR);
      const ldnR = xaBeA64NewLbl(".Lseldn_", tail(lfR));
      const ldn = head(ldnR);
      const __th_1 = tail(ldnR);
      const __th_2 = xaBeA64LoadOpGpr(opC, 16n, locMap, vmap, fr, null, dataMap, __th_1);
      const __th_3 = xaBeA64Emit([sym("cmp-i"), 16n, 0n], __th_2);
      const __th_4 = xaBeA64Emit([sym("bcond"), "eq", lf], __th_3);
      const __th_5 = xaBeA64MoveOpToXloc(d0Xloc, opT, locMap, vmap, fr, null, dataMap, __th_4);
      const __th_6 = xaBeA64Emit([sym("b"), ldn], __th_5);
      const __th_7 = xaBeA64Emit([sym("lbl"), lf], __th_6);
      const __th_8 = xaBeA64MoveOpToXloc(d0Xloc, opF, locMap, vmap, fr, null, dataMap, __th_7);
      return xaBeA64Emit([sym("lbl"), ldn], __th_8);
    }
  } else if (al_equal(opstr, "l.alloc")) {
    return xaBeA64EmitAlloc(d0Xloc, args, xaAirInstAttrs(ins), null, valtbl, locMap, vmap, fr, dataMap, st);
  } else if (al_equal(opstr, "l.alloc.fill")) {
    return xaBeA64EmitAlloc(d0Xloc, args, xaAirInstAttrs(ins), true, valtbl, locMap, vmap, fr, dataMap, st);
  } else if (al_equal(opstr, "l.tag")) {
    const tg = xaAirVOpArg1(nth(1n, args));
    const rD = ((xaBeA64OpGprId(d0Xloc) >= 0n) ? xaBeA64OpGprId(d0Xloc) : 16n);
    const __th_1 = st;
    const __th_2 = xaBeA64LoadOpGpr(nth(0n, args), rD, locMap, vmap, fr, null, dataMap, __th_1);
    const __th_3 = xaBeA64EmitAddOff(rD, rD, tg, 17n, __th_2);
    return xaBeA64StoreGpr(d0Xloc, rD, __th_3);
  } else if (al_equal(opstr, "l.addr")) {
    const rD = ((xaBeA64OpGprId(d0Xloc) >= 0n) ? xaBeA64OpGprId(d0Xloc) : 16n);
    const __th_1 = st;
    const __th_2 = xaBeA64LoadOpGpr(nth(0n, args), rD, locMap, vmap, fr, null, dataMap, __th_1);
    const __th_3 = xaBeA64EmitBitm(sym("and-bm"), sym("and-r"), rD, rD, -8n, 17n, __th_2);
    return xaBeA64StoreGpr(d0Xloc, rD, __th_3);
  } else if ((al_equal(opstr, "l.load.imm") ||
    al_equal(opstr, "l.load.vol") ||
    al_equal(opstr, "l.load.acq") ||
    al_equal(opstr, "l.load.sc"))) {
    return xaBeA64EmitLoad(d0Xloc, args, d0Ty, (al_equal(opstr, "l.load.acq") || al_equal(opstr, "l.load.sc")), locMap, vmap, fr, dataMap, st);
  } else if (al_equal(opstr, "l.loadx")) {
    return xaBeA64EmitLoadx(d0Xloc, args, d0Ty, locMap, vmap, fr, dataMap, st);
  } else if ((al_equal(opstr, "l.store.rel") || al_equal(opstr, "l.store.sc"))) {
    return xaBeA64EmitStore(args, (al_equal(opstr, "l.store.rel") || al_equal(opstr, "l.store.sc")), locMap, vmap, fr, dataMap, st);
  } else if (al_equal(opstr, "l.storex")) {
    return xaBeA64EmitStorex(args, valtbl, locMap, vmap, fr, dataMap, st);
  } else if (al_equal(opstr, "l.store.wb")) {
    return xaBeA64EmitStoreWb(args, locMap, vmap, fr, dataMap, st);
  } else if (al_equal(opstr, "l.tc.load")) {
    const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
    const rem = (al_truthy(hasTy) ? tail(args) : args);
    const sname = xaAirVTcSlotName(head(rem));
    const sinfo = xaAirTcSlotInfo(sname);
    const off = nth(0n, sinfo);
    const hasIdx = al_bool((xaListLen(rem) >= 2n));
    const opIdx = (al_truthy(hasIdx) ? nth(1n, rem) : null);
    const idxImm = (al_truthy(hasIdx) ? al_eq(xaAirVOpTag(opIdx), sym("imm-i")) : null);
    const effOff = (al_truthy(idxImm) ? (off + (8n * xaAirVOpArg1(opIdx))) : off);
    const mty = (al_truthy(xaAirVFloatTypeP(d0Ty)) ? "f64" : "i64");
    if (((!al_truthy(hasIdx)) || al_truthy(idxImm))) {
      return xaBeA64LoadFromMem(d0Xloc, mty, 28n, effOff, fr, st);
    } else {
      const __th_1 = st;
      const __th_2 = xaBeA64LoadOpGpr(opIdx, 16n, locMap, vmap, fr, null, dataMap, __th_1);
      const __th_3 = xaBeA64Emit([sym("add-r-lsl"), 16n, 28n, 16n, 3n], __th_2);
      return xaBeA64LoadFromMem(d0Xloc, mty, 16n, off, fr, __th_3);
    }
  } else if (al_equal(opstr, "l.tc.store")) {
    const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
    const rem = (al_truthy(hasTy) ? tail(args) : args);
    const sname = xaAirVTcSlotName(head(rem));
    const sinfo = xaAirTcSlotInfo(sname);
    const off = nth(0n, sinfo);
    const nrem = xaListLen(rem);
    const mty = (al_truthy(hasTy) ? String(xaAirVOpArg1(head(args))) : "i64");
    if ((nrem === 2n)) {
      return xaBeA64StoreToMem(mty, 28n, off, nth(1n, rem), null, locMap, vmap, fr, dataMap, st);
    } else {
      const opIdx = nth(1n, rem);
      const opV = nth(2n, rem);
      if (al_eq(xaAirVOpTag(opIdx), sym("imm-i"))) {
        return xaBeA64StoreToMem(mty, 28n, (off + (8n * xaAirVOpArg1(opIdx))), opV, null, locMap, vmap, fr, dataMap, st);
      } else {
        const __th_1 = st;
        const __th_2 = xaBeA64LoadOpGpr(opIdx, 16n, locMap, vmap, fr, null, dataMap, __th_1);
        const __th_3 = xaBeA64Emit([sym("add-r-lsl"), 16n, 28n, 16n, 3n], __th_2);
        return xaBeA64StoreToMem(mty, 16n, off, opV, null, locMap, vmap, fr, dataMap, __th_3);
      }
    }
  } else if (al_equal(opstr, "l.memcpy")) {
    const opLen = nth(2n, args);
    const immP = (
      al_eq(xaAirVOpTag(opLen), sym("imm-i")) &&
      (numberp(xaAirVOpArg1(opLen)) && al_bool((!f64p(xaAirVOpArg1(opLen)))))
    );
    const immN = (al_truthy(immP) ? xaAirVOpArg1(opLen) : -1n);
    if ((al_truthy(immP) && (immN <= 0n))) {
      return st;
    } else if ((al_truthy(immP) && (immN <= 64n))) {
      const __th_1 = st;
      const __th_2 = xaBeA64EmitFixedArgsSetup([nth(0n, args), nth(1n, args)], null, valtbl, locMap, vmap, fr, dataMap, __th_1);
      return xaBeA64EmitMemcpyUnroll(0n, immN, __th_2);
    } else {
      const l8R = xaBeA64NewLbl(".Lmcp8_", st);
      const l8 = head(l8R);
      const ltR = xaBeA64NewLbl(".Lmcpt_", tail(l8R));
      const lt = head(ltR);
      const ltlR = xaBeA64NewLbl(".Lmcptl_", tail(ltR));
      const ltl = head(ltlR);
      const ldnR = xaBeA64NewLbl(".Lmcdn_", tail(ltlR));
      const ldn = head(ldnR);
      const __th_1 = tail(ldnR);
      const __th_2 = xaBeA64EmitFixedArgsSetup(args, null, valtbl, locMap, vmap, fr, dataMap, __th_1);
      const __th_3 = xaBeA64Emit([sym("cmp-i"), 2n, 0n], __th_2);
      const __th_4 = xaBeA64Emit([sym("bcond"), "le", ldn], __th_3);
      const __th_5 = xaBeA64Emit([sym("cmp-i"), 2n, 8n], __th_4);
      const __th_6 = xaBeA64Emit([sym("bcond"), "lo", lt], __th_5);
      const __th_7 = xaBeA64Emit([sym("lbl"), l8], __th_6);
      const __th_8 = xaBeA64Emit([sym("ldr-x"), 16n, 1n, 0n], __th_7);
      const __th_9 = xaBeA64Emit([sym("str-x"), 16n, 0n, 0n], __th_8);
      const __th_10 = xaBeA64Emit([sym("add-i"), 1n, 1n, 8n], __th_9);
      const __th_11 = xaBeA64Emit([sym("add-i"), 0n, 0n, 8n], __th_10);
      const __th_12 = xaBeA64Emit([sym("sub-i"), 2n, 2n, 8n], __th_11);
      const __th_13 = xaBeA64Emit([sym("cmp-i"), 2n, 8n], __th_12);
      const __th_14 = xaBeA64Emit([sym("bcond"), "cs", l8], __th_13);
      const __th_15 = xaBeA64Emit([sym("lbl"), lt], __th_14);
      const __th_16 = xaBeA64Emit([sym("cbz"), 2n, ldn], __th_15);
      const __th_17 = xaBeA64Emit([sym("lbl"), ltl], __th_16);
      const __th_18 = xaBeA64Emit([sym("ldr-b"), 16n, 1n, 0n], __th_17);
      const __th_19 = xaBeA64Emit([sym("str-b"), 16n, 0n, 0n], __th_18);
      const __th_20 = xaBeA64Emit([sym("add-i"), 1n, 1n, 1n], __th_19);
      const __th_21 = xaBeA64Emit([sym("add-i"), 0n, 0n, 1n], __th_20);
      const __th_22 = xaBeA64Emit([sym("subs-i"), 2n, 2n, 1n], __th_21);
      const __th_23 = xaBeA64Emit([sym("bcond"), "ne", ltl], __th_22);
      return xaBeA64Emit([sym("lbl"), ldn], __th_23);
    }
  } else if (al_equal(opstr, "l.memset")) {
    const l8R = xaBeA64NewLbl(".Lmset8_", st);
    const l8 = head(l8R);
    const ltR = xaBeA64NewLbl(".Lmsett_", tail(l8R));
    const lt = head(ltR);
    const ltlR = xaBeA64NewLbl(".Lmsettl_", tail(ltR));
    const ltl = head(ltlR);
    const ldnR = xaBeA64NewLbl(".Lmsdn_", tail(ltlR));
    const ldn = head(ldnR);
    const __th_1 = tail(ldnR);
    const __th_2 = xaBeA64EmitFixedArgsSetup(args, null, valtbl, locMap, vmap, fr, dataMap, __th_1);
    const __th_3 = xaBeA64Emit([sym("cmp-i"), 2n, 0n], __th_2);
    const __th_4 = xaBeA64Emit([sym("bcond"), "le", ldn], __th_3);
    const __th_5 = xaBeA64Emit([sym("cmp-i"), 2n, 8n], __th_4);
    const __th_6 = xaBeA64Emit([sym("bcond"), "lo", lt], __th_5);
    const __th_7 = xaBeA64Emit([sym("and-bm"), 1n, 1n, 0n, 7n], __th_6);
    const __th_8 = xaBeA64EmitImm64(16n, 72340172838076673n, __th_7);
    const __th_9 = xaBeA64Emit([sym("mul"), 3n, 1n, 16n], __th_8);
    const __th_10 = xaBeA64Emit([sym("lbl"), l8], __th_9);
    const __th_11 = xaBeA64Emit([sym("str-x"), 3n, 0n, 0n], __th_10);
    const __th_12 = xaBeA64Emit([sym("add-i"), 0n, 0n, 8n], __th_11);
    const __th_13 = xaBeA64Emit([sym("sub-i"), 2n, 2n, 8n], __th_12);
    const __th_14 = xaBeA64Emit([sym("cmp-i"), 2n, 8n], __th_13);
    const __th_15 = xaBeA64Emit([sym("bcond"), "cs", l8], __th_14);
    const __th_16 = xaBeA64Emit([sym("lbl"), lt], __th_15);
    const __th_17 = xaBeA64Emit([sym("cbz"), 2n, ldn], __th_16);
    const __th_18 = xaBeA64Emit([sym("lbl"), ltl], __th_17);
    const __th_19 = xaBeA64Emit([sym("str-b"), 1n, 0n, 0n], __th_18);
    const __th_20 = xaBeA64Emit([sym("add-i"), 0n, 0n, 1n], __th_19);
    const __th_21 = xaBeA64Emit([sym("subs-i"), 2n, 2n, 1n], __th_20);
    const __th_22 = xaBeA64Emit([sym("bcond"), "ne", ltl], __th_21);
    return xaBeA64Emit([sym("lbl"), ldn], __th_22);
  } else if ((al_equal(opstr, "l.fadd") ||
    al_equal(opstr, "l.fsub") ||
    al_equal(opstr, "l.fmul") ||
    al_equal(opstr, "l.fdiv"))) {
    const f32P = al_equal(String(d0Ty), "f32");
    const fop = (al_equal(opstr, "l.fadd") ? sym("fadd-d") : (al_equal(opstr, "l.fsub") ? sym("fsub-d") : (al_equal(opstr, "l.fmul") ? sym("fmul-d") : sym("fdiv-d"))));
    return xaBeA64EmitFprBinop(fop, d0Xloc, nth(0n, args), nth(1n, args), locMap, vmap, fr, dataMap, st, (al_truthy(f32P) ? "f32" : "f64"), f32P);
  } else if (al_equal(opstr, "l.fsqrt")) {
    const f32P = al_equal(String(d0Ty), "f32");
    const ety = (al_truthy(f32P) ? "f32" : "f64");
    const dx = xaBeA64OpFprId(d0Xloc);
    const tx = ((dx >= 0n) ? dx : 30n);
    const s0 = xaBeA64LoadOpFprTyped(head(args), ety, tx, locMap, vmap, fr, dataMap, st);
    const s1 = (
      al_truthy(f32P)
        ? (() => {
          const __th_1 = s0;
          const __th_2 = xaBeA64Emit([sym("fcvt-ds"), tx, tx], __th_1);
          const __th_3 = xaBeA64Emit([sym("fsqrt-d"), tx, tx], __th_2);
          return xaBeA64Emit([sym("fcvt-sd"), tx, tx], __th_3);
        })()
        : xaBeA64Emit([sym("fsqrt-d"), tx, tx], s0)
    );
    return xaBeA64StoreFpr(d0Xloc, tx, fr, s1);
  } else if (al_equal(opstr, "l.fma")) {
    return xaBeA64EmitFma(d0Xloc, d0Ty, nth(0n, args), nth(1n, args), nth(2n, args), locMap, vmap, fr, dataMap, st);
  } else if (al_equal(opstr, "l.fcmp")) {
    return xaBeA64EmitFcmp(d0Xloc, args, valtbl, locMap, vmap, fr, dataMap, st);
  } else if (al_equal(opstr, "l.cvt.i64.f64")) {
    const dg = xaBeA64OpGprId(d0Xloc);
    const rD = ((dg >= 0n) ? dg : 17n);
    const __th_1 = st;
    const __th_2 = xaBeA64LoadOpFpr(head(args), 30n, locMap, vmap, fr, dataMap, __th_1);
    const __th_3 = xaBeA64Emit([sym("fcvtzs-xd"), rD, 30n], __th_2);
    const __th_4 = xaBeA64Emit([sym("movz"), 16n, 32768n, 3n], __th_3);
    const __th_5 = xaBeA64Emit([sym("adds-i"), 31n, rD, 1n], __th_4);
    const __th_6 = xaBeA64Emit([sym("csel"), rD, 16n, rD, "vs"], __th_5);
    const __th_7 = xaBeA64Emit([sym("fcmp-d"), 30n, 30n], __th_6);
    const __th_8 = xaBeA64Emit([sym("csel"), rD, 16n, rD, "vs"], __th_7);
    return xaBeA64StoreGpr(d0Xloc, rD, __th_8);
  } else if (al_equal(opstr, "l.cvt.f64.i64")) {
    const dx = xaBeA64OpFprId(d0Xloc);
    const tx = ((dx >= 0n) ? dx : 30n);
    const __th_1 = st;
    const __th_2 = xaBeA64LoadOpGpr(head(args), 16n, locMap, vmap, fr, null, dataMap, __th_1);
    const __th_3 = xaBeA64Emit([sym("scvtf-dx"), tx, 16n], __th_2);
    return xaBeA64StoreFpr(d0Xloc, tx, fr, __th_3);
  } else if (al_equal(opstr, "l.cvt.f32.f64")) {
    return xaBeA64EmitFcvt(sym("fcvt-sd"), "f64", d0Xloc, head(args), locMap, vmap, fr, dataMap, st);
  } else if (al_equal(opstr, "l.cvt.f64.f32")) {
    return xaBeA64EmitFcvt(sym("fcvt-ds"), "f32", d0Xloc, head(args), locMap, vmap, fr, dataMap, st);
  } else if (al_equal(opstr, "l.popcnt")) {
    const rD = ((xaBeA64OpGprId(d0Xloc) >= 0n) ? xaBeA64OpGprId(d0Xloc) : 16n);
    const dty = String(d0Ty);
    const s0 = xaBeA64LoadOpGpr(head(args), 16n, locMap, vmap, fr, null, dataMap, st);
    const s1 = (al_equal(dty, "i8") ? xaBeA64Emit([sym("and-bm"), 16n, 16n, 0n, 7n], s0) : (al_equal(dty, "i16") ? xaBeA64Emit([sym("and-bm"), 16n, 16n, 0n, 15n], s0) : (al_equal(dty, "i32") ? xaBeA64Emit([sym("and-bm"), 16n, 16n, 0n, 31n], s0) : s0)));
    const __th_1 = s1;
    const __th_2 = xaBeA64Emit([sym("fmov-dx"), 31n, 16n], __th_1);
    const __th_3 = xaBeA64Emit([sym("cnt-8b"), 31n, 31n], __th_2);
    const __th_4 = xaBeA64Emit([sym("addv-8b"), 31n, 31n], __th_3);
    const __th_5 = xaBeA64Emit([sym("fmov-xd"), rD, 31n], __th_4);
    return xaBeA64StoreGpr(d0Xloc, rD, __th_5);
  } else if (al_equal(opstr, "l.ctz")) {
    const rD = ((xaBeA64OpGprId(d0Xloc) >= 0n) ? xaBeA64OpGprId(d0Xloc) : 16n);
    const __th_1 = st;
    const __th_2 = xaBeA64LoadOpGpr(head(args), rD, locMap, vmap, fr, null, dataMap, __th_1);
    const __th_3 = xaBeA64Emit([sym("rbit"), rD, rD], __th_2);
    const __th_4 = xaBeA64Emit([sym("clz"), rD, rD], __th_3);
    return xaBeA64StoreGpr(d0Xloc, rD, __th_4);
  } else if (al_equal(opstr, "l.clz")) {
    const rD = ((xaBeA64OpGprId(d0Xloc) >= 0n) ? xaBeA64OpGprId(d0Xloc) : 16n);
    const __th_1 = st;
    const __th_2 = xaBeA64LoadOpGpr(head(args), rD, locMap, vmap, fr, null, dataMap, __th_1);
    const __th_3 = xaBeA64Emit([sym("clz"), rD, rD], __th_2);
    return xaBeA64StoreGpr(d0Xloc, rD, __th_3);
  } else if (al_equal(opstr, "l.bswap")) {
    const rD = ((xaBeA64OpGprId(d0Xloc) >= 0n) ? xaBeA64OpGprId(d0Xloc) : 16n);
    const dty = String(d0Ty);
    const s0 = xaBeA64LoadOpGpr(head(args), rD, locMap, vmap, fr, null, dataMap, st);
    const s1 = (al_equal(dty, "i8") ? xaBeA64WrapRegWidth(rD, "i8", true, s0) : (al_equal(dty, "i16") ? (() => {
      const __th_1 = s0;
      const __th_2 = xaBeA64Emit([sym("rev"), rD, rD], __th_1);
      const __th_3 = xaBeA64Emit([sym("ubfm"), rD, rD, 48n, 63n], __th_2);
      return xaBeA64WrapRegWidth(rD, "i16", true, __th_3);
    })() : (al_equal(dty, "i32") ? (() => {
      const __th_1 = s0;
      const __th_2 = xaBeA64Emit([sym("rev32"), rD, rD], __th_1);
      return xaBeA64WrapRegWidth(rD, "i32", true, __th_2);
    })() : xaBeA64Emit([sym("rev"), rD, rD], s0))));
    return xaBeA64StoreGpr(d0Xloc, rD, s1);
  } else if (al_equal(opstr, "l.rotr32")) {
    const dg = xaBeA64OpGprId(d0Xloc);
    const rD = ((dg >= 0n) ? dg : 16n);
    const wrapTy = (al_equal(String(d0Ty), "i32") ? "i32" : "i64");
    if (al_eq(xaAirVOpTag(nth(1n, args)), sym("imm-i"))) {
      const __th_1 = st;
      const __th_2 = xaBeA64LoadOpGpr(nth(0n, args), rD, locMap, vmap, fr, null, dataMap, __th_1);
      const __th_3 = xaBeA64Emit([sym("ror-i32"), rD, rD, al_mod(xaAirVOpArg1(nth(1n, args)), 32n)], __th_2);
      const __th_4 = xaBeA64WrapRegWidth(rD, wrapTy, true, __th_3);
      return xaBeA64StoreGpr(d0Xloc, rD, __th_4);
    } else {
      const ag = (
        al_eq(xaAirVOpTag(nth(0n, args)), sym("var"))
          ? xaBeA64OpGprId(xaBeA64VregLoc(xaAirVOpArg1(nth(0n, args)), locMap, vmap, fr))
          : -1n
      );
      const bg = (
        al_eq(xaAirVOpTag(nth(1n, args)), sym("var"))
          ? xaBeA64OpGprId(xaBeA64VregLoc(xaAirVOpArg1(nth(1n, args)), locMap, vmap, fr))
          : -1n
      );
      const ra = ((ag >= 0n) ? ag : 16n);
      const rb = ((bg >= 0n) ? bg : 17n);
      const s0 = ((ag < 0n) ? xaBeA64LoadOpGpr(nth(0n, args), ra, locMap, vmap, fr, null, dataMap, st) : st);
      const s1 = ((bg < 0n) ? xaBeA64LoadOpGpr(nth(1n, args), rb, locMap, vmap, fr, null, dataMap, s0) : s0);
      const __th_1 = s1;
      const __th_2 = xaBeA64Emit([sym("rorv32"), rD, ra, rb], __th_1);
      const __th_3 = xaBeA64WrapRegWidth(rD, wrapTy, true, __th_2);
      return xaBeA64StoreGpr(d0Xloc, rD, __th_3);
    }
  } else if (al_equal(opstr, "l.cycles")) {
    const rD = ((xaBeA64OpGprId(d0Xloc) >= 0n) ? xaBeA64OpGprId(d0Xloc) : 16n);
    const __th_1 = st;
    const __th_2 = xaBeA64Emit([sym("mrs-cntvct"), rD], __th_1);
    return xaBeA64StoreGpr(d0Xloc, rD, __th_2);
  } else if (al_equal(opstr, "l.cpu.has")) {
    const a0 = (pairp(args) ? head(args) : null);
    const raw = (((!(a0 === null)) && stringp(xaAirVOpArg1(a0))) ? stringDowncase(xaAirVOpArg1(a0)) : "");
    const v = ((al_equal(raw, "asimd") || al_equal(raw, "neon") || al_equal(raw, "fp")) ? 1n : 0n);
    return xaBeA64StoreConstXloc(d0Xloc, [sym("imm-i"), v], null, null, st);
  } else if (al_equal(opstr, "l.sys")) {
    const sysRegs = ["x8", "x0", "x1", "x2", "x3", "x4", "x5"];
    const a0 = head(args);
    const sysArgs = (
      al_eq(xaAirVOpTag(a0), sym("imm-sym"))
        ? (() => {
          const sname = stringDowncase(xaAirVOpArg1(a0));
          const snum = xaBeA64SysNum(sname);
          if ((snum === null)) {
            throw new Error(("Unknown Linux AArch64 syscall name in l.sys: " + sname));
          } else {
            return cons([sym("imm-i"), snum], tail(args));
          }
        })()
        : args
    );
    const sp = xaBeA64MvRegPairsTyped(sysArgs, sysRegs, null, locMap, vmap, null, null);
    const movs = ((head(sp) === null) ? null : xaAirRaResolveParcopy(head(sp), "x16"));
    const __th_1 = (
      (pairp(movs) && al_eq(head(movs), sym("err")))
        ? (() => { throw new Error(("A64 syscall parcopy error: " + nth(1n, movs))); })()
        : xaBeA64EmitParcopyMovs(movs, fr, st)
    );
    const __th_2 = xaBeA64LoadImmTypedArgs(tail(sp), locMap, vmap, fr, dataMap, __th_1);
    const __th_3 = xaBeA64Emit([sym("svc"), 0n], __th_2);
    return xaBeA64StoreGpr(d0Xloc, 0n, __th_3);
  } else if (al_equal(opstr, "l.fence")) {
    const ord = (() => {
      const h = xaAirVGetAttr(xaAirInstAttrs(ins), "ord");
      if ((h === null)) {
        return "sc";
      } else {
        return String(tail(h));
      }
    })();
    if ((al_equal(ord, "sc") || al_equal(ord, "acqrel"))) {
      return xaBeA64Emit([sym("dmb-ish")], st);
    } else {
      return st;
    }
  } else if (al_equal(opstr, "l.spin-hint")) {
    return xaBeA64Emit([sym("yield")], st);
  } else if ((al_equal(opstr, "l.xchg") || al_equal(opstr, "l.xadd") || al_equal(opstr, "l.cas"))) {
    const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
    const mty = (al_truthy(hasTy) ? String(xaAirVOpArg1(head(args))) : String(d0Ty));
    const rem = (al_truthy(hasTy) ? tail(args) : args);
    const kind = (al_equal(opstr, "l.cas") ? "cas" : (al_equal(opstr, "l.xadd") ? "xadd" : "xchg"));
    return xaBeA64EmitAtomic(kind, mty, dsts, rem, locMap, vmap, fr, dataMap, st);
  } else {
    throw new Error(("Unsupported AIR-L instruction in xa_be_a64: " + opstr));
  }
}

/** Collect `(dst-param-loc . src-arg-loc)` parallel-copy pairs for variable arguments on a CFG edge. */
export function xaBeA64BrefVarPairs(bparams: unknown, argOps: unknown, vmap: unknown, locMap: unknown, vrepM: unknown, acc: unknown): unknown {
  if (((bparams === null) || (argOps === null))) {
    return reverse(acc);
  } else {
    const p = head(bparams);
    const aop = head(argOps);
    if ((!(al_eq(xaAirVOpTag(aop), sym("var"))))) {
      return xaBeA64BrefVarPairs(tail(bparams), tail(argOps), vmap, locMap, vrepM, acc);
    } else {
      const dvid = vmap.get(xaAirVParamName(p));
      const svid = vmap.get(xaAirVOpArg1(aop));
      if (((dvid === null) || (svid === null))) {
        return xaBeA64BrefVarPairs(tail(bparams), tail(argOps), vmap, locMap, vrepM, acc);
      } else {
        const dl = locMap.get(dvid);
        const sl = locMap.get(svid);
        if (((dl === null) || (sl === null))) {
          return xaBeA64BrefVarPairs(tail(bparams), tail(argOps), vmap, locMap, vrepM, acc);
        } else {
          return xaBeA64BrefVarPairs(tail(bparams), tail(argOps), vmap, locMap, vrepM, cons(cons(xaAirRaParcopyTagLoc(dvid, dl, vrepM), xaAirRaParcopyTagLoc(svid, sl, vrepM)), acc));
        }
      }
    }
  }
}

/** Resolve variable SSA block-argument transfers on a CFG edge into cycle-free moves using `x16` as cycle temp. */
export function xaBeA64BrefEdgeMovs(bref: unknown, airFn: unknown, ctx: unknown): unknown {
  const bname = xaAirVOpArg1(bref);
  const bargs = xaAirVOpArg2(bref);
  if ((bargs === null)) {
    return null;
  } else {
    const dstBid = (al_at(ctx, 7n)).get(bname);
    const dblk = xaAirVBlkAt(xaAirFnBlocks(airFn), dstBid);
    const locMap = al_at(ctx, 2n);
    const vmap = al_at(ctx, 3n);
    const vrepM = xaBeA64FrVrepM(al_at(ctx, 4n));
    const pairs = xaBeA64BrefVarPairs(xaAirBlkParams(dblk), bargs, vmap, locMap, vrepM, null);
    if ((pairs === null)) {
      return null;
    } else {
      const movs = xaAirRaResolveParcopy(pairs, "x16");
      if ((pairp(movs) && al_eq(head(movs), sym("err")))) {
        throw new Error(("A64 edge parcopy error: " + nth(1n, movs)));
      } else {
        return movs;
      }
    }
  }
}

/** Materialize constant block arguments into target block-parameter locations on an outgoing edge. */
export function xaBeA64ConstEdgeArgs(bparams: unknown, argOps: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  if (((bparams === null) || (argOps === null))) {
    return st;
  } else {
    const p = head(bparams);
    const op = head(argOps);
    return xaBeA64ConstEdgeArgs(tail(bparams), tail(argOps), locMap, vmap, fr, dataMap, (
      al_eq(xaAirVOpTag(op), sym("var"))
        ? st
        : (() => {
          const dXloc = xaBeA64VregLoc(xaAirVParamName(p), locMap, vmap, fr);
          const boxP = al_equal(String(xaAirVParamType(p)), "val");
          return xaBeA64MoveOpToXloc(dXloc, op, locMap, vmap, fr, boxP, dataMap, st);
        })()
    ));
  }
}

/** Return true if a block reference carries any non-variable (constant) edge argument. */
export function xaBeA64EdgeHasConstP(argOps: unknown): unknown {
  if ((argOps === null)) {
    return null;
  } else if ((!(al_eq(xaAirVOpTag(head(argOps)), sym("var"))))) {
    return true;
  } else {
    return xaBeA64EdgeHasConstP(tail(argOps));
  }
}

/** Emit pre-resolved variable parcopies followed by constant edge argument materializations. */
export function xaBeA64EmitEdgeCopiesMovs(movs: unknown, bref: unknown, airFn: unknown, ctx: unknown, st: unknown): unknown {
  const fr = al_at(ctx, 4n);
  const locMap = al_at(ctx, 2n);
  const vmap = al_at(ctx, 3n);
  const dataMap = al_at(ctx, 1n);
  const bmap = al_at(ctx, 7n);
  const bname = xaAirVOpArg1(bref);
  const dstBid = bmap.get(bname);
  const bparams = xaAirBlkParams(xaAirVBlkAt(xaAirFnBlocks(airFn), dstBid));
  const __th_1 = st;
  const __th_2 = xaBeA64EmitParcopyMovs(movs, fr, __th_1);
  return xaBeA64ConstEdgeArgs(bparams, xaAirVOpArg2(bref), locMap, vmap, fr, dataMap, __th_2);
}

/** Resolve and emit all SSA block-argument transfers for one outgoing CFG edge. */
export function xaBeA64EmitEdgeCopies(srcBid: unknown, bref: unknown, airFn: unknown, ctx: unknown, st: unknown): unknown {
  return xaBeA64EmitEdgeCopiesMovs(xaBeA64BrefEdgeMovs(bref, airFn, ctx), bref, airFn, ctx, st);
}

/** Emit edge copies for a block reference and branch to it unless it falls through to `next-bid`. */
export function xaBeA64EmitJumpToBref(srcBid: unknown, bref0: unknown, nextBid: unknown, airFn: unknown, ctx: unknown, st: unknown): unknown {
  const bjoinM = al_at(ctx, 9n);
  const bref = ((bjoinM === null) ? bref0 : xaBeA64ResolveBref(bref0, bjoinM, 6n));
  const bmap = al_at(ctx, 7n);
  const blkLblMap = al_at(ctx, 6n);
  const dstBid = bmap.get(xaAirVOpArg1(bref));
  const dstLbl = blkLblMap.get(dstBid);
  const st1 = xaBeA64EmitEdgeCopies(srcBid, bref, airFn, ctx, st);
  if (((!(nextBid === null)) && (dstBid === nextBid))) {
    return st1;
  } else {
    return xaBeA64Emit([sym("b"), dstLbl], st1);
  }
}

/** Materialize typed immediate operands (GPR with optional boxing, or f32/f64 FPR) into target registers. */
export function xaBeA64LoadImmTypedArgs(items: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  if ((items === null)) {
    return st;
  } else {
    const it = head(items);
    const rname = nth(0n, it);
    const op = nth(1n, it);
    const boxP = nth(2n, it);
    const rk = nth(3n, it);
    const gid = xaBeA64GprId(rname);
    if ((gid >= 0n)) {
      return xaBeA64LoadImmTypedArgs(tail(items), locMap, vmap, fr, dataMap, xaBeA64LoadOpGpr(op, gid, locMap, vmap, fr, boxP, dataMap, st));
    } else {
      const fid = xaBeA64FprId(rname);
      return xaBeA64LoadImmTypedArgs(tail(items), locMap, vmap, fr, dataMap, xaBeA64LoadOpFprTyped(op, String(rk), fid, locMap, vmap, fr, dataMap, st));
    }
  }
}

/** Split `ret` operands into GPR return items and FP/SIMD return items while preserving vector types. */
export function xaBeA64PartitionRetArgs(args: unknown, rets: unknown, valtbl: unknown, gacc: unknown, facc: unknown): unknown {
  if ((args === null)) {
    return cons(reverse(gacc), reverse(facc));
  } else {
    const op = head(args);
    const rty = (pairp(rets) ? head(rets) : xaAirVOpType(op, valtbl));
    const nrets = (pairp(rets) ? tail(rets) : null);
    const rk = xaAirRaRepKind(xaAirRaNormRep(((rty === null) ? "val" : rty)));
    if ((al_eq(rk, sym("fp")) || al_eq(rk, sym("simd")))) {
      return xaBeA64PartitionRetArgs(tail(args), nrets, valtbl, gacc, cons(cons(op, rty), facc));
    } else {
      return xaBeA64PartitionRetArgs(tail(args), nrets, valtbl, cons(cons(op, rty), gacc), facc);
    }
  }
}

/** Separate typed operands into register parcopy pairs (for vregs) and immediate load descriptors. */
export function xaBeA64TypedRegPairs(items: unknown, regs: unknown, rkSimdP: unknown, vmap: unknown, locMap: unknown, regAcc: unknown, immAcc: unknown): unknown {
  if (((items === null) || (regs === null))) {
    return cons(reverse(regAcc), reverse(immAcc));
  } else {
    const it = head(items);
    const op = head(it);
    const ty = tail(it);
    const boxP = al_equal(String(ty), "val");
    const rk = xaAirRaRepKind(xaAirRaNormRep(((ty === null) ? "val" : ty)));
    const itemSimdP = (al_truthy(rkSimdP) ? al_eq(rk, sym("simd")) : null);
    const rname = head(regs);
    if (al_eq(xaAirVOpTag(op), sym("var"))) {
      const loc0 = locMap.get(vmap.get(xaAirVOpArg1(op)));
      const loc = (
        (al_truthy(itemSimdP) && al_truthy(xaAirRaRawSlotP(loc0)))
          ? [sym("simd-slot"), nth(1n, loc0)]
          : loc0
      );
      return xaBeA64TypedRegPairs(tail(items), tail(regs), rkSimdP, vmap, locMap, cons(cons(rname, loc), regAcc), immAcc);
    } else {
      return xaBeA64TypedRegPairs(tail(items), tail(regs), rkSimdP, vmap, locMap, regAcc, cons([rname, op, boxP, ty], immAcc));
    }
  }
}

/** Store multi-value GPR return values at indices 8..11 into thread-context mv-roots (`[x28 + 232..256]`). */
export function xaBeA64StoreMvExtraTyped(items: unknown, idx: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  if ((items === null)) {
    return st;
  } else if ((idx < 8n)) {
    return xaBeA64StoreMvExtraTyped(tail(items), al_wrap((idx + 1n)), locMap, vmap, fr, dataMap, st);
  } else if ((!al_truthy(xaBeA64MvOffOkP(idx)))) {
    throw new Error(("A64 MV return overflow: mv-roots max 4 qwords (TC 232..263), got idx " + String(idx)));
  } else {
    const it = head(items);
    const op = head(it);
    const boxP = al_equal(String(tail(it)), "val");
    const tcOff = al_wrap((232n + al_wrap((8n * al_wrap((idx - 8n))))));
    return xaBeA64StoreMvExtraTyped(tail(items), al_wrap((idx + 1n)), locMap, vmap, fr, dataMap, (() => {
      const __th_1 = st;
      const __th_2 = xaBeA64LoadOpGpr(op, 16n, locMap, vmap, fr, boxP, dataMap, __th_1);
      return xaBeA64EmitStoreOff(sym("x"), 16n, 28n, tcOff, 17n, __th_2);
    })());
  }
}

/**
 * Lower `ret`: populate `d0..d7` and `x0..x7` (setting `[x28+216]`/`[x28+224]` for MV returns
 * or clearing `[x28+224]` with XZR for single returns), run profiler exit + epilogue, and emit `ret`.
 */
export function xaBeA64EmitRet(args: unknown, airFn: unknown, ctx: unknown, st: unknown): unknown {
  const fr = al_at(ctx, 4n);
  const locMap = al_at(ctx, 2n);
  const vmap = al_at(ctx, 3n);
  const dataMap = al_at(ctx, 1n);
  const valtbl = xaAirFnValtbl(airFn);
  const part = xaBeA64PartitionRetArgs(args, xaAirFnRets(airFn), valtbl, null, null);
  const gprItems = head(part);
  const fpItems = tail(part);
  const _fpChk = (
    al_truthy(xaBeA64FpRetCountOkP(xaListLen(fpItems)))
      ? null
      : (() => { throw new Error(("A64 ret FP overflow: max 8 FP/SIMD return regs, got " + String(xaListLen(fpItems)))); })()
  );
  const tfp = ["d0", "d1", "d2", "d3", "d4", "d5", "d6", "d7"];
  const fpSp = (
    (fpItems === null)
      ? cons(null, null)
      : xaBeA64TypedRegPairs(fpItems, tfp, true, vmap, locMap, null, null)
  );
  const fpMovs = ((head(fpSp) === null) ? null : xaAirRaResolveParcopy(head(fpSp), "x16"));
  const stFp = (
    (pairp(fpMovs) && al_eq(head(fpMovs), sym("err")))
      ? (() => { throw new Error(("A64 ret FP parcopy error: " + nth(1n, fpMovs))); })()
      : (() => {
        const __th_1 = st;
        const __th_2 = xaBeA64EmitParcopyMovs(fpMovs, fr, __th_1);
        return xaBeA64LoadImmTypedArgs(tail(fpSp), locMap, vmap, fr, dataMap, __th_2);
      })()
  );
  const ng = xaListLen(gprItems);
  if ((ng === 0n)) {
    const __th_1 = stFp;
    const __th_2 = xaBeA64Emit([sym("movz"), 0n, 7n, 0n], __th_1);
    const __th_3 = xaBeA64Emit([sym("str-x"), 31n, 28n, 224n], __th_2);
    const __th_4 = xaBeA64EmitProfExit(fr, __th_3);
    const __th_5 = xaBeA64EmitEpilogue(fr, __th_4);
    return xaBeA64Emit([sym("ret")], __th_5);
  } else if ((ng === 1n)) {
    const it0 = head(gprItems);
    const a0 = head(it0);
    const box0 = al_equal(String(tail(it0)), "val");
    const __th_1 = stFp;
    const __th_2 = xaBeA64LoadOpGpr(a0, 0n, locMap, vmap, fr, box0, dataMap, __th_1);
    const __th_3 = xaBeA64Emit([sym("str-x"), 31n, 28n, 224n], __th_2);
    const __th_4 = xaBeA64EmitProfExit(fr, __th_3);
    const __th_5 = xaBeA64EmitEpilogue(fr, __th_4);
    return xaBeA64Emit([sym("ret")], __th_5);
  } else {
    const st1 = xaBeA64StoreMvExtraTyped(gprItems, 0n, locMap, vmap, fr, dataMap, stFp);
    const tret = ["x0", "x1", "x2", "x3", "x4", "x5", "x6", "x7"];
    const mvPairs = xaBeA64TypedRegPairs(gprItems, tret, null, vmap, locMap, null, null);
    const regPairs = head(mvPairs);
    const immItems = tail(mvPairs);
    const movs = ((regPairs === null) ? null : xaAirRaResolveParcopy(regPairs, "x16"));
    const st2 = (
      (pairp(movs) && al_eq(head(movs), sym("err")))
        ? (() => { throw new Error(("A64 ret MV parcopy error: " + nth(1n, movs))); })()
        : xaBeA64EmitParcopyMovs(movs, fr, st1)
    );
    const st3 = xaBeA64LoadImmTypedArgs(immItems, locMap, vmap, fr, dataMap, st2);
    const framelessP = xaBeA64FrFramelessP(fr);
    const st4 = (() => {
      const __th_1 = st3;
      const __th_2 = xaBeA64EmitImm64(16n, ng, __th_1);
      const __th_3 = xaBeA64Emit([sym("str-x"), 16n, 28n, 216n], __th_2);
      const __th_4 = xaBeA64Emit((al_truthy(framelessP) ? [sym("mov-rr"), 16n, 29n] : [sym("ldr-x"), 16n, 29n, 0n]), __th_3);
      return xaBeA64Emit([sym("str-x"), 16n, 28n, 224n], __th_4);
    })();
    const __th_1 = st4;
    const __th_2 = xaBeA64EmitProfExit(fr, __th_1);
    const __th_3 = xaBeA64EmitEpilogue(fr, __th_2);
    return xaBeA64Emit([sym("ret")], __th_3);
  }
}

/** Store extra multi-value `h.catch-ret` operands (indices 8..11) into `[x28 + 232..256]`. */
export function xaBeA64StoreMvExtra(args: unknown, idx: unknown, boxP: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  if ((args === null)) {
    return st;
  } else if ((idx < 8n)) {
    return xaBeA64StoreMvExtra(tail(args), al_wrap((idx + 1n)), boxP, locMap, vmap, fr, dataMap, st);
  } else if ((!al_truthy(xaBeA64MvOffOkP(idx)))) {
    throw new Error(("A64 MV catch-ret overflow: mv-roots max 4 qwords (TC 232..263), got idx " + String(idx)));
  } else {
    const tcOff = al_wrap((232n + al_wrap((8n * al_wrap((idx - 8n))))));
    return xaBeA64StoreMvExtra(tail(args), al_wrap((idx + 1n)), boxP, locMap, vmap, fr, dataMap, (() => {
      const __th_1 = st;
      const __th_2 = xaBeA64LoadOpGpr(head(args), 16n, locMap, vmap, fr, boxP, dataMap, __th_1);
      return xaBeA64EmitStoreOff(sym("x"), 16n, 28n, tcOff, 17n, __th_2);
    })());
  }
}

/** Split operands for MV `h.catch-ret` or `l.sys` into fixed-register parcopy pairs and immediate items. */
export function xaBeA64MvRegPairsTyped(args: unknown, regs: unknown, boxP: unknown, locMap: unknown, vmap: unknown, regAcc: unknown, immAcc: unknown): unknown {
  if (((args === null) || (regs === null))) {
    return cons(reverse(regAcc), reverse(immAcc));
  } else {
    const op = head(args);
    const rname = head(regs);
    if (al_eq(xaAirVOpTag(op), sym("var"))) {
      const loc = locMap.get(vmap.get(xaAirVOpArg1(op)));
      return xaBeA64MvRegPairsTyped(tail(args), tail(regs), boxP, locMap, vmap, cons(cons(rname, loc), regAcc), immAcc);
    } else {
      return xaBeA64MvRegPairsTyped(tail(args), tail(regs), boxP, locMap, vmap, regAcc, cons([rname, op, boxP, "val"], immAcc));
    }
  }
}

/**
 * Forward an active multi-value return across a frame-retaining tailcall by updating `[x28+224]`
 * from `x29` to caller's saved `fp` (`[x29]`) before running epilogue and `ret`.
 */
export function xaBeA64EmitMvFwdEpilogue(fr: unknown, st: unknown): unknown {
  const lskipR = xaBeA64NewLbl(".Lmvfw_", st);
  const lskip = head(lskipR);
  const __th_1 = tail(lskipR);
  const __th_2 = xaBeA64Emit([sym("ldr-x"), 16n, 28n, 224n], __th_1);
  const __th_3 = xaBeA64Emit([sym("cmp-r"), 16n, 29n], __th_2);
  const __th_4 = xaBeA64Emit([sym("bcond"), "ne", lskip], __th_3);
  const __th_5 = xaBeA64Emit([sym("ldr-x"), 16n, 29n, 0n], __th_4);
  const __th_6 = xaBeA64Emit([sym("str-x"), 16n, 28n, 224n], __th_5);
  const __th_7 = xaBeA64Emit([sym("lbl"), lskip], __th_6);
  const __th_8 = xaBeA64EmitProfExit(fr, __th_7);
  const __th_9 = xaBeA64EmitEpilogue(fr, __th_8);
  return xaBeA64Emit([sym("ret")], __th_9);
}

/** Map an AIR tailcall `(attr ret-guard <kind>)` attribute to its AArch64 `rt_tail_guard` descriptor code (0..21), or nil. */
export function xaBeA64RetguardCode(attrs: unknown): unknown {
  const a = xaAirVGetAttr(attrs, "ret-guard");
  if ((a === null)) {
    return null;
  } else {
    const k = tail(a);
    if (al_equal(k, "any")) {
      return 0n;
    } else if (al_equal(k, "fix")) {
      return 1n;
    } else if (al_equal(k, "f64")) {
      return 2n;
    } else if ((al_equal(k, "string") || al_equal(k, "str"))) {
      return 3n;
    } else if ((al_equal(k, "symbol") || al_equal(k, "sym"))) {
      return 4n;
    } else if (al_equal(k, "pair")) {
      return 5n;
    } else if (al_equal(k, "list")) {
      return 6n;
    } else if (al_equal(k, "vec")) {
      return 7n;
    } else if (al_equal(k, "map")) {
      return 8n;
    } else if ((al_equal(k, "closure") || al_equal(k, "clo") || al_equal(k, "fn"))) {
      return 9n;
    } else if (al_equal(k, "slice")) {
      return 10n;
    } else if (al_equal(k, "pid")) {
      return 11n;
    } else if (al_equal(k, "i64-vec")) {
      return 12n;
    } else if (al_equal(k, "f64-vec")) {
      return 13n;
    } else if (al_equal(k, "f32-vec")) {
      return 14n;
    } else if (al_equal(k, "i32-vec")) {
      return 15n;
    } else if (al_equal(k, "u8-vec")) {
      return 16n;
    } else if (al_equal(k, "number")) {
      return 17n;
    } else if (al_equal(k, "bigint")) {
      return 18n;
    } else if (al_equal(k, "future")) {
      return 19n;
    } else if (al_equal(k, "raw-f64-struct")) {
      return 20n;
    } else if (al_equal(k, "raw-i64-struct")) {
      return 21n;
    } else {
      return null;
    }
  }
}

/**
 * Lower `tailcall.clo`: inline tag-4/arity check + true tail `br x16` (or `rt_tail_guard`) for matching closures,
 * falling back to GC-staged `rt_call_clo` + MV-forwarding or ret-guard epilogue for variadic or mismatched calls.
 */
export function xaBeA64EmitTailcallClo(args: unknown, attrs: unknown, airFn: unknown, ctx: unknown, st: unknown): unknown {
  const opClo = head(args);
  const cargs = tail(args);
  const argc = xaListLen(cargs);
  const fr = al_at(ctx, 4n);
  const locMap = al_at(ctx, 2n);
  const vmap = al_at(ctx, 3n);
  const dataMap = al_at(ctx, 1n);
  const valtbl = xaAirFnValtbl(airFn);
  const tg = xaBeA64RetguardCode(attrs);
  const lslowR = xaBeA64NewLbl(".Ltcslw_", st);
  const lslow = head(lslowR);
  const st1 = (() => {
    const __th_1 = tail(lslowR);
    const __th_2 = xaBeA64LoadOpGpr(opClo, 16n, locMap, vmap, fr, null, dataMap, __th_1);
    const __th_3 = xaBeA64Emit([sym("and-bm"), 17n, 16n, 0n, 2n], __th_2);
    const __th_4 = xaBeA64Emit([sym("cmp-i"), 17n, 4n], __th_3);
    const __th_5 = xaBeA64Emit([sym("bcond"), "ne", lslow], __th_4);
    const __th_6 = xaBeA64Emit([sym("ldur-x"), 17n, 16n, 12n], __th_5);
    const __th_7 = xaBeA64EmitImm64(16n, argc, __th_6);
    const __th_8 = xaBeA64Emit([sym("cmp-r"), 17n, 16n], __th_7);
    return xaBeA64Emit([sym("bcond"), "ne", lslow], __th_8);
  })();
  const cloPair = (
    al_eq(xaAirVOpTag(opClo), sym("var"))
      ? [cons("x9", locMap.get(vmap.get(xaAirVOpArg1(opClo))))]
      : null
  );
  const st2 = xaBeA64EmitFixedArgsSetup(cargs, cloPair, valtbl, locMap, vmap, fr, dataMap, st1);
  const st3 = (
    al_eq(xaAirVOpTag(opClo), sym("var"))
      ? st2
      : xaBeA64LoadOpGpr(opClo, 9n, locMap, vmap, fr, null, dataMap, st2)
  );
  const st4a = (() => {
    const __th_1 = st3;
    const __th_2 = xaBeA64EmitProfExit(fr, __th_1);
    return xaBeA64EmitEpilogue(fr, __th_2);
  })();
  const st4 = (
    (tg === null)
      ? (() => {
        const __th_1 = st4a;
        const __th_2 = xaBeA64Emit([sym("ldur-x"), 16n, 9n, 4n], __th_1);
        return xaBeA64Emit([sym("br"), 16n], __th_2);
      })()
      : (() => {
        const __th_1 = st4a;
        const __th_2 = xaBeA64Emit([sym("ldur-x"), 10n, 9n, 4n], __th_1);
        const __th_3 = xaBeA64Emit([sym("movz"), 11n, tg, 0n], __th_2);
        return xaBeA64Emit([sym("b"), "rt_tail_guard"], __th_3);
      })()
  );
  const st5 = (() => {
    const __th_1 = st4;
    const __th_2 = xaBeA64Emit([sym("lbl"), lslow], __th_1);
    const __th_3 = xaBeA64StageArgvLoop(cargs, 0n, argc, fr, locMap, vmap, dataMap, __th_2);
    const __th_4 = xaBeA64LoadOpGpr(opClo, 0n, locMap, vmap, fr, null, dataMap, __th_3);
    const __th_5 = xaBeA64EmitImm64(1n, argc, __th_4);
    const __th_6 = xaBeA64EmitArgvPtr(2n, argc, fr, __th_5);
    const __th_7 = xaBeA64Emit([sym("str-x"), 31n, 28n, 224n], __th_6);
    const __th_8 = xaBeA64Emit([sym("bl"), "rt_call_clo"], __th_7);
    return xaBeA64ScrubStageSlots(argc, fr, __th_8);
  })();
  if ((tg === null)) {
    return xaBeA64EmitMvFwdEpilogue(fr, st5);
  } else {
    const __th_1 = st5;
    const __th_2 = xaBeA64Emit([sym("movz"), 11n, tg, 0n], __th_1);
    const __th_3 = xaBeA64Emit([sym("bl"), "rt_tail_guard_chk"], __th_2);
    const __th_4 = xaBeA64EmitProfExit(fr, __th_3);
    const __th_5 = xaBeA64EmitEpilogue(fr, __th_4);
    return xaBeA64Emit([sym("ret")], __th_5);
  }
}

/** Lower a sparse `switch` terminator as a linear chain of `cmp` + `b.eq` arm checks. */
export function xaBeA64EmitSwitchArms(srcBid: unknown, opScrut: unknown, scrutValP: unknown, arms: unknown, defBref: unknown, nextBid: unknown, airFn: unknown, ctx: unknown, st: unknown): unknown {
  if ((arms === null)) {
    return xaBeA64EmitJumpToBref(srcBid, defBref, nextBid, airFn, ctx, st);
  } else {
    const arm = head(arms);
    const key = xaAirVOpArg1(arm);
    const bref = xaAirVOpArg2(arm);
    const bname = xaAirVOpArg1(bref);
    const dstBid = (al_at(ctx, 7n)).get(bname);
    const dstLbl = (al_at(ctx, 6n)).get(dstBid);
    const fr = al_at(ctx, 4n);
    const locMap = al_at(ctx, 2n);
    const vmap = al_at(ctx, 3n);
    const dataMap = al_at(ctx, 1n);
    const keyOp = (stringp(key) ? [sym("imm-sym"), key] : [sym("imm-i"), key]);
    const sg = (
      al_eq(xaAirVOpTag(opScrut), sym("var"))
        ? xaBeA64OpGprId(xaBeA64VregLoc(xaAirVOpArg1(opScrut), locMap, vmap, fr))
        : -1n
    );
    const movs = xaBeA64BrefEdgeMovs(bref, airFn, ctx);
    const hasEc = al_or(xaBeA64EdgeHasConstP(xaAirVOpArg2(bref)), () => pairp(movs));
    const stCmp = (((sg >= 0n) &&
      numberp(key) &&
      al_truthy((() => {
        const kval = (al_truthy(scrutValP) ? (al_truthy(xaBeA64FixnumFits(key)) ? (key * 8n) : null) : key);
        return (al_bool((!(kval === null))) && (al_bool((kval >= 0n)) && al_bool((kval <= 4095n))));
      })())) ? xaBeA64Emit([sym("cmp-i"), sg, (al_truthy(scrutValP) ? (key * 8n) : key)], st) : ((sg >= 0n) ? (() => {
      const __th_1 = st;
      const __th_2 = xaBeA64LoadConstReg(keyOp, 16n, scrutValP, dataMap, __th_1);
      return xaBeA64Emit([sym("cmp-r"), sg, 16n], __th_2);
    })() : (() => {
      const t0 = xaBeA64PickGprTemp(null);
      const tmp0 = xaBeA64FrTmp0(fr);
      const __th_1 = st;
      const __th_2 = xaBeA64EmitStoreOff(sym("x"), t0, 29n, tmp0, 17n, __th_1);
      const __th_3 = xaBeA64LoadOpGpr(opScrut, t0, locMap, vmap, fr, null, dataMap, __th_2);
      const __th_4 = xaBeA64LoadConstReg(keyOp, 16n, scrutValP, dataMap, __th_3);
      const __th_5 = xaBeA64Emit([sym("cmp-r"), t0, 16n], __th_4);
      return xaBeA64EmitLoadOff(sym("x"), t0, 29n, tmp0, 17n, __th_5);
    })()));
    if ((!al_truthy(hasEc))) {
      return xaBeA64EmitSwitchArms(srcBid, opScrut, scrutValP, tail(arms), defBref, nextBid, airFn, ctx, xaBeA64Emit([sym("bcond"), "eq", dstLbl], stCmp));
    } else {
      const lnxtR = xaBeA64NewLbl(".Lswn_", stCmp);
      const lnxt = head(lnxtR);
      const st2 = (() => {
        const __th_1 = tail(lnxtR);
        const __th_2 = xaBeA64Emit([sym("bcond"), "ne", lnxt], __th_1);
        const __th_3 = xaBeA64EmitEdgeCopiesMovs(movs, bref, airFn, ctx, __th_2);
        const __th_4 = xaBeA64Emit([sym("b"), dstLbl], __th_3);
        return xaBeA64Emit([sym("lbl"), lnxt], __th_4);
      })();
      return xaBeA64EmitSwitchArms(srcBid, opScrut, scrutValP, tail(arms), defBref, nextBid, airFn, ctx, st2);
    }
  }
}

/** Assign unique trampoline labels for each distinct jump-table switch key (preserving first arm on duplicates). */
export function xaBeA64JtblPrepArms(srcBid: unknown, arms: unknown, kmap: unknown, tramps: unknown, ctx: unknown, st: unknown): unknown {
  if ((arms === null)) {
    return [kmap, reverse(tramps), st];
  } else {
    const arm = head(arms);
    const key = xaAirVOpArg1(arm);
    const bref = xaAirVOpArg2(arm);
    if (kmap.has(key)) {
      return xaBeA64JtblPrepArms(srcBid, tail(arms), kmap, tramps, ctx, st);
    } else {
      const bname = xaAirVOpArg1(bref);
      const dstBid = (al_at(ctx, 7n)).get(bname);
      const dstLbl = (al_at(ctx, 6n)).get(dstBid);
      const lp = xaBeA64NewDataLbl("xjta_", st);
      const tlbl = head(lp);
      return xaBeA64JtblPrepArms(srcBid, tail(arms), mapPut(kmap, key, tlbl), cons([tlbl, bref, dstLbl], tramps), ctx, tail(lp));
    }
  }
}

/** Emit contiguous 8-byte label address entries in `.data` for a dense switch jump table. */
export function xaBeA64EmitJtblData(cur: unknown, lim: unknown, kmap: unknown, defTarget: unknown, cm: unknown): unknown {
  if ((cur >= lim)) {
    return cm;
  } else {
    const hit = kmap.get(cur);
    return xaBeA64EmitJtblData((cur + 1n), lim, kmap, defTarget, xaCmodEmitData([47n, ((hit === null) ? defTarget : hit)], cm));
  }
}

/** Emit per-arm jump-table landing pads that run SSA edge copies before branching to the target block. */
export function xaBeA64EmitJtblTramps(srcBid: unknown, tramps: unknown, airFn: unknown, ctx: unknown, st: unknown): unknown {
  if ((tramps === null)) {
    return st;
  } else {
    const tr = head(tramps);
    const tlbl = nth(0n, tr);
    const bref = nth(1n, tr);
    const dstLbl = nth(2n, tr);
    const st1 = (() => {
      const __th_1 = st;
      const __th_2 = xaBeA64Emit([sym("lbl"), tlbl], __th_1);
      const __th_3 = xaBeA64EmitEdgeCopies(srcBid, bref, airFn, ctx, __th_2);
      return xaBeA64Emit([sym("b"), dstLbl], __th_3);
    })();
    return xaBeA64EmitJtblTramps(srcBid, tail(tramps), airFn, ctx, st1);
  }
}

/**
 * Lower a dense integer `switch` into an O(1) bounds-checked jump table (`adr-lbl`, `add-r-lsl`, `br x16`),
 * handling fixnum tag checks for `val` scrutinees and restoring temp `t0` on both arm and default paths.
 */
export function xaBeA64EmitSwitchJtbl(srcBid: unknown, info: unknown, nextBid: unknown, airFn: unknown, ctx: unknown, st: unknown): unknown {
  const opScrut = nth(0n, info);
  const scrutValP = nth(1n, info);
  const mn = nth(2n, info);
  const span = nth(3n, info);
  const arms = nth(4n, info);
  const defBref = nth(5n, info);
  const fr = al_at(ctx, 4n);
  const locMap = al_at(ctx, 2n);
  const vmap = al_at(ctx, 3n);
  const dataMap = al_at(ctx, 1n);
  const dlR = xaBeA64NewLbl(".Lswdr_", st);
  const defEntry = head(dlR);
  const dtR = xaBeA64NewDataLbl("xjtd_", tail(dlR));
  const defTarget = head(dtR);
  const pr = xaBeA64JtblPrepArms(srcBid, arms, new Map(), null, ctx, tail(dtR));
  const kmap = nth(0n, pr);
  const tramps = nth(1n, pr);
  const st1 = nth(2n, pr);
  const jlp = xaBeA64NewDataLbl("xjtbl_", st1);
  const jtblLbl = head(jlp);
  const st2 = tail(jlp);
  const cm1 = (() => {
    const __th_1 = nth(2n, st2);
    const __th_2 = xaCmodEmitData([50n], __th_1);
    const __th_3 = xaCmodEmitData([0n, jtblLbl], __th_2);
    return xaBeA64EmitJtblData(mn, (mn + span), kmap, defTarget, __th_3);
  })();
  const st3 = [nth(0n, st2), nth(1n, st2), cm1];
  const t0 = xaBeA64PickGprTemp(null);
  const tmp0 = xaBeA64FrTmp0(fr);
  const st4 = (() => {
    const __th_1 = st3;
    const __th_2 = xaBeA64EmitStoreOff(sym("x"), t0, 29n, tmp0, 17n, __th_1);
    return xaBeA64LoadOpGpr(opScrut, t0, locMap, vmap, fr, null, dataMap, __th_2);
  })();
  const st5 = (
    al_truthy(scrutValP)
      ? (() => {
        const __th_1 = st4;
        const __th_2 = xaBeA64Emit([sym("and-bm"), 16n, t0, 0n, 2n], __th_1);
        const __th_3 = xaBeA64Emit([sym("cmp-i"), 16n, 0n], __th_2);
        const __th_4 = xaBeA64Emit([sym("bcond"), "ne", defEntry], __th_3);
        return xaBeA64Emit([sym("sbfm"), t0, t0, 3n, 63n], __th_4);
      })()
      : st4
  );
  const st6 = (al_equal(mn, 0n) ? st5 : xaBeA64EmitAddOff(t0, t0, (0n - mn), 16n, st5));
  const st7 = (() => {
    const __th_1 = st6;
    const __th_2 = xaBeA64EmitImm64(16n, span, __th_1);
    const __th_3 = xaBeA64Emit([sym("cmp-r"), t0, 16n], __th_2);
    const __th_4 = xaBeA64Emit([sym("bcond"), "cs", defEntry], __th_3);
    const __th_5 = xaBeA64Emit([sym("adr-lbl"), 16n, jtblLbl], __th_4);
    const __th_6 = xaBeA64Emit([sym("add-r-lsl"), 16n, 16n, t0, 3n], __th_5);
    const __th_7 = xaBeA64Emit([sym("ldr-x"), 16n, 16n, 0n], __th_6);
    const __th_8 = xaBeA64EmitLoadOff(sym("x"), t0, 29n, tmp0, 17n, __th_7);
    const __th_9 = xaBeA64Emit([sym("br"), 16n], __th_8);
    const __th_10 = xaBeA64EmitJtblTramps(srcBid, tramps, airFn, ctx, __th_9);
    const __th_11 = xaBeA64Emit([sym("lbl"), defEntry], __th_10);
    const __th_12 = xaBeA64EmitLoadOff(sym("x"), t0, 29n, tmp0, 17n, __th_11);
    return xaBeA64Emit([sym("lbl"), defTarget], __th_12);
  })();
  return xaBeA64EmitJumpToBref(srcBid, defBref, nextBid, airFn, ctx, st7);
}

/** Construct a `bcond`, `cbz`/`cbnz`, or `tbz`/`tbnz` branch instruction depending on `zreg`. */
export function xaBeA64MkCondBr(cc: unknown, zreg: unknown, lbl: unknown): unknown {
  if ((zreg === null)) {
    return [sym("bcond"), cc, lbl];
  } else if (pairp(zreg)) {
    return [(al_equal(cc, "eq") ? sym("tbz") : sym("tbnz")), head(zreg), tail(zreg), lbl];
  } else {
    return [(al_equal(cc, "eq") ? sym("cbz") : sym("cbnz")), zreg, lbl];
  }
}

/** Emit a conditional branch (`bcond`/`cbz`/`tbz`) with fallthrough optimization and minimal edge-copy blocks. */
export function xaBeA64EmitCondBrCore(cc: unknown, zreg: unknown, bid: unknown, tbref0: unknown, fbref0: unknown, nextBid: unknown, airFn: unknown, ctx: unknown, st: unknown): unknown {
  const blkLblMap = al_at(ctx, 6n);
  const bmap = al_at(ctx, 7n);
  const bjoinM = al_at(ctx, 9n);
  const tbref = ((bjoinM === null) ? tbref0 : xaBeA64ResolveBref(tbref0, bjoinM, 6n));
  const fbref = ((bjoinM === null) ? fbref0 : xaBeA64ResolveBref(fbref0, bjoinM, 6n));
  const tbid = bmap.get(xaAirVOpArg1(tbref));
  const fbid = bmap.get(xaAirVOpArg1(fbref));
  const tlbl = blkLblMap.get(tbid);
  const flbl = blkLblMap.get(fbid);
  const tmovs = xaBeA64BrefEdgeMovs(tbref, airFn, ctx);
  const fmovs = xaBeA64BrefEdgeMovs(fbref, airFn, ctx);
  const tecP = al_or(xaBeA64EdgeHasConstP(xaAirVOpArg2(tbref)), () => pairp(tmovs));
  const fecP = al_or(xaBeA64EdgeHasConstP(xaAirVOpArg2(fbref)), () => pairp(fmovs));
  const invCc = xaBeA64InvertCc(cc);
  if (((!al_truthy(tecP)) && (!al_truthy(fecP)))) {
    if (((!(nextBid === null)) && (fbid === nextBid))) {
      return xaBeA64Emit(xaBeA64MkCondBr(cc, zreg, tlbl), st);
    } else if (((!(nextBid === null)) && (tbid === nextBid))) {
      return xaBeA64Emit(xaBeA64MkCondBr(invCc, zreg, flbl), st);
    } else {
      const __th_1 = st;
      const __th_2 = xaBeA64Emit(xaBeA64MkCondBr(cc, zreg, tlbl), __th_1);
      return xaBeA64Emit([sym("b"), flbl], __th_2);
    }
  } else if ((al_truthy(tecP) && (!al_truthy(fecP)))) {
    const st1 = (() => {
      const __th_1 = st;
      const __th_2 = xaBeA64Emit(xaBeA64MkCondBr(invCc, zreg, flbl), __th_1);
      return xaBeA64EmitEdgeCopiesMovs(tmovs, tbref, airFn, ctx, __th_2);
    })();
    if (((!(nextBid === null)) && (tbid === nextBid))) {
      return st1;
    } else {
      return xaBeA64Emit([sym("b"), tlbl], st1);
    }
  } else if (((!al_truthy(tecP)) && al_truthy(fecP))) {
    const st1 = (() => {
      const __th_1 = st;
      const __th_2 = xaBeA64Emit(xaBeA64MkCondBr(cc, zreg, tlbl), __th_1);
      return xaBeA64EmitEdgeCopiesMovs(fmovs, fbref, airFn, ctx, __th_2);
    })();
    if (((!(nextBid === null)) && (fbid === nextBid))) {
      return st1;
    } else {
      return xaBeA64Emit([sym("b"), flbl], st1);
    }
  } else {
    const lfR = xaBeA64NewLbl(".Lbrf_", st);
    const lf = head(lfR);
    const st1 = (() => {
      const __th_1 = tail(lfR);
      const __th_2 = xaBeA64Emit(xaBeA64MkCondBr(invCc, zreg, lf), __th_1);
      const __th_3 = xaBeA64EmitEdgeCopiesMovs(tmovs, tbref, airFn, ctx, __th_2);
      const __th_4 = xaBeA64Emit([sym("b"), tlbl], __th_3);
      const __th_5 = xaBeA64Emit([sym("lbl"), lf], __th_4);
      return xaBeA64EmitEdgeCopiesMovs(fmovs, fbref, airFn, ctx, __th_5);
    })();
    if (((!(nextBid === null)) && (fbid === nextBid))) {
      return st1;
    } else {
      return xaBeA64Emit([sym("b"), flbl], st1);
    }
  }
}

/** Emit a flag-based conditional branch (`bcond`) with edge copies and fallthrough handling. */
export function xaBeA64EmitCcBr(cc: unknown, bid: unknown, tbref: unknown, fbref: unknown, nextBid: unknown, airFn: unknown, ctx: unknown, st: unknown): unknown {
  return xaBeA64EmitCondBrCore(cc, null, bid, tbref, fbref, nextBid, airFn, ctx, st);
}

/** Emit a zero-test (`cbz`/`cbnz`) or bit-test (`tbz`/`tbnz`) conditional branch with edge copies. */
export function xaBeA64EmitZBr(cc: unknown, zreg: unknown, bid: unknown, tbref: unknown, fbref: unknown, nextBid: unknown, airFn: unknown, ctx: unknown, st: unknown): unknown {
  return xaBeA64EmitCondBrCore(cc, zreg, bid, tbref, fbref, nextBid, airFn, ctx, st);
}

/** Emit the 2-branch NZCV sequence required for compound AArch64 float predicates (`ueq`, `one`) after `fcmp-d`. */
export function xaBeA64EmitFcmp2Br(pred: unknown, bid: unknown, tbref0: unknown, fbref0: unknown, nextBid: unknown, airFn: unknown, ctx: unknown, st: unknown): unknown {
  const blkLblMap = al_at(ctx, 6n);
  const bmap = al_at(ctx, 7n);
  const bjoinM = al_at(ctx, 9n);
  const tbref = ((bjoinM === null) ? tbref0 : xaBeA64ResolveBref(tbref0, bjoinM, 6n));
  const fbref = ((bjoinM === null) ? fbref0 : xaBeA64ResolveBref(fbref0, bjoinM, 6n));
  const tbid = bmap.get(xaAirVOpArg1(tbref));
  const fbid = bmap.get(xaAirVOpArg1(fbref));
  const tlbl = blkLblMap.get(tbid);
  const flbl = blkLblMap.get(fbid);
  const tmovs = xaBeA64BrefEdgeMovs(tbref, airFn, ctx);
  const fmovs = xaBeA64BrefEdgeMovs(fbref, airFn, ctx);
  const tecP = al_or(xaBeA64EdgeHasConstP(xaAirVOpArg2(tbref)), () => pairp(tmovs));
  const fecP = al_or(xaBeA64EdgeHasConstP(xaAirVOpArg2(fbref)), () => pairp(fmovs));
  const trR = (al_truthy(tecP) ? xaBeA64NewLbl(".Lft_", st) : cons(tlbl, st));
  const tEdge = head(trR);
  const frR = (al_truthy(fecP) ? xaBeA64NewLbl(".Lff_", tail(trR)) : cons(flbl, tail(trR)));
  const fEdge = head(frR);
  const s0 = tail(frR);
  const s1 = (
    al_equal(pred, "ueq")
      ? (() => {
        const __th_1 = s0;
        const __th_2 = xaBeA64Emit([sym("bcond"), "eq", tEdge], __th_1);
        const __th_3 = xaBeA64Emit([sym("bcond"), "vs", tEdge], __th_2);
        return xaBeA64Emit([sym("b"), fEdge], __th_3);
      })()
      : (() => {
        const __th_1 = s0;
        const __th_2 = xaBeA64Emit([sym("bcond"), "mi", tEdge], __th_1);
        const __th_3 = xaBeA64Emit([sym("bcond"), "gt", tEdge], __th_2);
        return xaBeA64Emit([sym("b"), fEdge], __th_3);
      })()
  );
  const s2 = (
    al_truthy(tecP)
      ? (() => {
        const st1 = (() => {
          const __th_1 = s1;
          const __th_2 = xaBeA64Emit([sym("lbl"), tEdge], __th_1);
          return xaBeA64EmitEdgeCopiesMovs(tmovs, tbref, airFn, ctx, __th_2);
        })();
        if (((!(nextBid === null)) && (tbid === nextBid) && (!al_truthy(fecP)))) {
          return st1;
        } else {
          return xaBeA64Emit([sym("b"), tlbl], st1);
        }
      })()
      : s1
  );
  if (al_truthy(fecP)) {
    const st2 = (() => {
      const __th_1 = s2;
      const __th_2 = xaBeA64Emit([sym("lbl"), fEdge], __th_1);
      return xaBeA64EmitEdgeCopiesMovs(fmovs, fbref, airFn, ctx, __th_2);
    })();
    if (((!(nextBid === null)) && (fbid === nextBid))) {
      return st2;
    } else {
      return xaBeA64Emit([sym("b"), flbl], st2);
    }
  } else {
    return s2;
  }
}

/** Worklist traversal counting vreg uses across operands, block refs, and switch arms. */
export function xaBeA64CountOpsWl(wl: unknown, m: unknown): unknown {
  if ((wl === null)) {
    return m;
  } else {
    const op = head(wl);
    const rest = tail(wl);
    const tag = xaAirVOpTag(op);
    if (al_eq(tag, sym("var"))) {
      const vn = xaAirVOpArg1(op);
      const cnt = m.get(vn);
      return xaBeA64CountOpsWl(rest, mapPut(m, vn, ((cnt === null) ? 1n : al_wrap((cnt + 1n)))));
    } else if (al_eq(tag, sym("blk-ref"))) {
      return xaBeA64CountOpsWl(xaRevPrepend(xaAirVOpArg2(op), rest), m);
    } else if (al_eq(tag, sym("sw-arm"))) {
      const bref = xaAirVOpArg2(op);
      return xaBeA64CountOpsWl(xaRevPrepend(xaAirVOpArg2(bref), rest), m);
    } else {
      return xaBeA64CountOpsWl(rest, m);
    }
  }
}

/** Accumulate vreg use counts across all instructions in a block. */
export function xaBeA64CountInstsUses(insts: unknown, i: unknown, n: unknown, m: unknown): unknown {
  if ((i >= n)) {
    return m;
  } else {
    const ins = xaAirVInstAt(insts, i);
    return xaBeA64CountInstsUses(insts, al_wrap((i + 1n)), n, xaBeA64CountOpsWl(xaAirInstArgs(ins), m));
  }
}

/** Compute per-vreg use counts across a function to enable `tbz`/`tst`/`cbz`/compare+branch fusion. */
export function xaBeA64CountFnUsesBlks(blks: unknown, i: unknown, n: unknown, m: unknown): unknown {
  if ((i >= n)) {
    return m;
  } else {
    const blk = xaAirVBlkAt(blks, i);
    const insts = xaAirBlkInsts(blk);
    const m1 = xaBeA64CountInstsUses(insts, 0n, xaAirVNinsts(insts), m);
    const tm = xaAirBlkTerm(blk);
    const m2 = ((tm === null) ? m1 : xaBeA64CountOpsWl(xaAirTermArgs(tm), m1));
    return xaBeA64CountFnUsesBlks(blks, al_wrap((i + 1n)), n, m2);
  }
}

/** Find the bit index `k` of a power-of-two unsigned integer, or nil if not a single set bit. */
export function xaBeA64Pow2BitLoop(u: unknown, k: unknown): unknown {
  if ((k >= 64n)) {
    return null;
  } else if (al_equal(u, 1n)) {
    return k;
  } else if ((al_mod(u, 2n) === 1n)) {
    return null;
  } else {
    return xaBeA64Pow2BitLoop(al_div(u, 2n), al_wrap((k + 1n)));
  }
}

/** Return the bit position `0..63` if an integer constant is a single power of two (eligible for `tbz`/`tbnz`), else nil. */
export function xaBeA64Pow2Bit(val: unknown): unknown {
  if (((!numberp(val)) || f64p(val))) {
    return null;
  } else {
    const u = al_mod(val, 18446744073709551616n);
    if ((u <= 0n)) {
      return null;
    } else {
      return xaBeA64Pow2BitLoop(u, 0n);
    }
  }
}

/** Map an AIR integer type (`i8`/`i16`/`i32`/`i64`) to its bit width for masking and bit-test fusion guards. */
export function xaBeA64TypeBitWidth(ty: unknown): unknown {
  const s = String(ty);
  if (al_equal(s, "i8")) {
    return 8n;
  } else if (al_equal(s, "i16")) {
    return 16n;
  } else if (al_equal(s, "i32")) {
    return 32n;
  } else {
    return 64n;
  }
}

/** Pattern-match `m = l.and x, (1<<k); c = l.eq/ne m, (0|1<<k); br c` for 3-op fusion into a single `tbz`/`tbnz`. */
export function xaBeA64BrefVarCountLoop(cname: unknown, ops: unknown, acc: unknown): unknown {
  if ((ops === null)) {
    return acc;
  } else {
    const op = head(ops);
    return xaBeA64BrefVarCountLoop(cname, tail(ops), (
      (al_eq(xaAirVOpTag(op), sym("var")) && al_equal(xaAirVOpArg1(op), cname))
        ? al_wrap((acc + 1n))
        : acc
    ));
  }
}

export function xaBeA64BrefSubstSafeLoop(cname: unknown, bparams: unknown, ops: unknown): unknown {
  if (((bparams === null) || (ops === null))) {
    return true;
  } else if ((al_eq(xaAirVOpTag(head(ops)), sym("var")) &&
    al_equal(xaAirVOpArg1(head(ops)), cname) &&
    al_truthy(xaAirVTypeIsP(xaAirVParamType(head(bparams)), "val")))) {
    return null;
  } else {
    return xaBeA64BrefSubstSafeLoop(cname, tail(bparams), tail(ops));
  }
}

export function xaBeA64BrefSubstSafeP(cname: unknown, bref: unknown, airFn: unknown, bmap: unknown): unknown {
  const bname = xaAirVOpArg1(bref);
  const bargs = xaAirVOpArg2(bref);
  if ((bargs === null)) {
    return true;
  } else {
    const dstBid = bmap.get(bname);
    const dblk = xaAirVBlkAt(xaAirFnBlocks(airFn), dstBid);
    return xaBeA64BrefSubstSafeLoop(cname, xaAirBlkParams(dblk), bargs);
  }
}

export function xaBeA64BrefSubstArgs(cname: unknown, immVal: unknown, ops: unknown, acc: unknown): unknown {
  if ((ops === null)) {
    return reverse(acc);
  } else {
    const op = head(ops);
    return xaBeA64BrefSubstArgs(cname, immVal, tail(ops), cons(
      (
        (al_eq(xaAirVOpTag(op), sym("var")) && al_equal(xaAirVOpArg1(op), cname))
          ? [sym("imm-i"), immVal]
          : op
      ),
      acc
    ));
  }
}

export function xaBeA64BrefSubst(cname: unknown, immVal: unknown, bref: unknown): unknown {
  const bargs = xaAirVOpArg2(bref);
  if ((bargs === null)) {
    return bref;
  } else {
    return [sym("blk-ref"), xaAirVOpArg1(bref), xaBeA64BrefSubstArgs(cname, immVal, bargs, null)];
  }
}

export function xaBeA64BrCondOnlyInTermP(cname: unknown, targs: unknown, useCntM: unknown, airFn: unknown, bmap: unknown, fromBjoinP: unknown): unknown {
  const uc = useCntM.get(cname);
  const tbref = nth(1n, targs);
  const fbref = nth(2n, targs);
  const nt = (al_truthy(fromBjoinP) ? 0n : xaBeA64BrefVarCountLoop(cname, xaAirVOpArg2(tbref), 0n));
  const nf = (al_truthy(fromBjoinP) ? 0n : xaBeA64BrefVarCountLoop(cname, xaAirVOpArg2(fbref), 0n));
  const ne = al_wrap((nt + nf));
  return (
    (!(uc === null))
      ? (
        (uc === al_wrap((1n + ne)))
          ? (
            (ne === 0n)
              ? true
              : (
                (!(airFn === null))
                  ? (
                    al_truthy(xaBeA64BrefSubstSafeP(cname, tbref, airFn, bmap))
                      ? xaBeA64BrefSubstSafeP(cname, fbref, airFn, bmap)
                      : null
                  )
                  : null
              )
          )
          : null
      )
      : null
  );
}

export function xaBeA64MatchTbzBrEx(insts: unknown, ni: unknown, term: unknown, useCntM: unknown, airFn: unknown, bmap: unknown, fromBjoinP: unknown): unknown {
  if (((ni < 2n) || (term === null) || (!(al_equal(String(xaAirTermOp(term)), "br"))))) {
    return null;
  } else {
    const targs = xaAirTermArgs(term);
    if (((targs === null) || (!(al_eq(xaAirVOpTag(head(targs)), sym("var")))))) {
      return null;
    } else {
      const cname = xaAirVOpArg1(head(targs));
      const lastIns = xaAirVInstAt(insts, al_wrap((ni - 1n)));
      const lop = String(xaAirInstOp(lastIns));
      const ldsts = xaAirInstDsts(lastIns);
      if (((!(al_truthy(xaBeA64BrCondOnlyInTermP(cname, targs, useCntM, airFn, bmap, fromBjoinP)))) ||
        (!(al_equal(lop, "l.eq") || al_equal(lop, "l.ne"))) ||
        (!pairp(ldsts)) ||
        (!(tail(ldsts) === null)) ||
        (!(al_equal(xaAirVDstName(head(ldsts)), cname))))) {
        return null;
      } else {
        const prevIns = xaAirVInstAt(insts, al_wrap((ni - 2n)));
        const pop = String(xaAirInstOp(prevIns));
        const pdsts = xaAirInstDsts(prevIns);
        if (((!(al_equal(pop, "l.and"))) || (!pairp(pdsts)) || (!(tail(pdsts) === null)))) {
          return null;
        } else {
          const mname = xaAirVDstName(head(pdsts));
          const muc = useCntM.get(mname);
          const largs = xaAirInstArgs(lastIns);
          const la0 = nth(0n, largs);
          const la1 = nth(1n, largs);
          const cmpVal = ((al_eq(xaAirVOpTag(la0), sym("var")) &&
            al_equal(xaAirVOpArg1(la0), mname) &&
            al_eq(xaAirVOpTag(la1), sym("imm-i"))) ? xaAirVOpArg1(la1) : ((al_eq(xaAirVOpTag(la1), sym("var")) &&
            al_equal(xaAirVOpArg1(la1), mname) &&
            al_eq(xaAirVOpTag(la0), sym("imm-i"))) ? xaAirVOpArg1(la0) : null));
          if (((muc === null) || (!(muc === 1n)) || (cmpVal === null) || (!numberp(cmpVal)) || f64p(cmpVal))) {
            return null;
          } else {
            const pargs = xaAirInstArgs(prevIns);
            const pa0 = nth(0n, pargs);
            const pa1 = nth(1n, pargs);
            const b0 = (al_eq(xaAirVOpTag(pa1), sym("imm-i")) ? xaBeA64Pow2Bit(xaAirVOpArg1(pa1)) : null);
            const b1 = (
              ((b0 === null) && al_eq(xaAirVOpTag(pa0), sym("imm-i")))
                ? xaBeA64Pow2Bit(xaAirVOpArg1(pa0))
                : null
            );
            const bit = ((!(b0 === null)) ? b0 : b1);
            const maskVal = ((!(b0 === null)) ? xaAirVOpArg1(pa1) : ((!(b1 === null)) ? xaAirVOpArg1(pa0) : null));
            const srcOp = ((!(b0 === null)) ? pa0 : pa1);
            const bw = xaBeA64TypeBitWidth(xaAirVDstType(head(pdsts)));
            if (((bit === null) || (bit >= bw))) {
              return null;
            } else {
              const wmod = (() => {
                switch (bw) {
                  case 8n:
                  {
                    return 256n;
                  }
                  case 16n:
                  {
                    return 65536n;
                  }
                  case 32n:
                  {
                    return 4294967296n;
                  }
                  default:
                  {
                    return 18446744073709551616n;
                  }
                }
              })();
              const ucmp = al_mod(cmpVal, wmod);
              const umsk = al_mod(maskVal, wmod);
              if (al_equal(ucmp, 0n)) {
                return [(al_equal(lop, "l.eq") ? "eq" : "ne"), srcOp, bit];
              } else if (al_equal(ucmp, umsk)) {
                return [(al_equal(lop, "l.eq") ? "ne" : "eq"), srcOp, bit];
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

export function xaBeA64MatchTbzBr(insts: unknown, ni: unknown, term: unknown, useCntM: unknown): unknown {
  return xaBeA64MatchTbzBrEx(insts, ni, term, useCntM, null, null, null);
}

/** Lower a matched single-bit mask+compare+branch directly into `tbz`/`tbnz`. */
export function xaBeA64LowerTbzBr(cc: unknown, srcOp: unknown, bit: unknown, bid: unknown, term: unknown, nextBid: unknown, airFn: unknown, ctx: unknown, st: unknown): unknown {
  const targs = xaAirTermArgs(term);
  const cname = xaAirVOpArg1(head(targs));
  const tbref = xaBeA64BrefSubst(cname, 1n, nth(1n, targs));
  const fbref = xaBeA64BrefSubst(cname, 0n, nth(2n, targs));
  const dataMap = al_at(ctx, 1n);
  const locMap = al_at(ctx, 2n);
  const vmap = al_at(ctx, 3n);
  const fr = al_at(ctx, 4n);
  const sg = (
    al_eq(xaAirVOpTag(srcOp), sym("var"))
      ? xaBeA64OpGprId(xaBeA64VregLoc(xaAirVOpArg1(srcOp), locMap, vmap, fr))
      : -1n
  );
  const treg = ((sg >= 0n) ? sg : 16n);
  const st1 = ((sg >= 0n) ? st : xaBeA64LoadOpGpr(srcOp, 16n, locMap, vmap, fr, null, dataMap, st));
  return xaBeA64EmitZBr(cc, cons(treg, bit), bid, tbref, fbref, nextBid, airFn, ctx, st1);
}

/** Pattern-match `m = l.and x, mask; c = l.eq/ne m, 0; br c` for fusion into `tst-bm`/`tst-r` + `bcond`. */
export function xaBeA64MatchTstBrEx(insts: unknown, ni: unknown, term: unknown, useCntM: unknown, ctx: unknown, airFn: unknown, fromBjoinP: unknown): unknown {
  if (((ni < 2n) || (term === null) || (!(al_equal(String(xaAirTermOp(term)), "br"))))) {
    return null;
  } else {
    const targs = xaAirTermArgs(term);
    if (((targs === null) || (!(al_eq(xaAirVOpTag(head(targs)), sym("var")))))) {
      return null;
    } else {
      const cname = xaAirVOpArg1(head(targs));
      const lastIns = xaAirVInstAt(insts, al_wrap((ni - 1n)));
      const lop = String(xaAirInstOp(lastIns));
      const ldsts = xaAirInstDsts(lastIns);
      if (((!(al_truthy(xaBeA64BrCondOnlyInTermP(cname, targs, useCntM, airFn, al_at(ctx, 7n), fromBjoinP)))) ||
        (!(al_equal(lop, "l.eq") || al_equal(lop, "l.ne"))) ||
        (!pairp(ldsts)) ||
        (!(tail(ldsts) === null)) ||
        (!(al_equal(xaAirVDstName(head(ldsts)), cname))))) {
        return null;
      } else {
        const prevIns = xaAirVInstAt(insts, al_wrap((ni - 2n)));
        const pop = String(xaAirInstOp(prevIns));
        const pdsts = xaAirInstDsts(prevIns);
        if (((!(al_equal(pop, "l.and"))) || (!pairp(pdsts)) || (!(tail(pdsts) === null)))) {
          return null;
        } else {
          const mname = xaAirVDstName(head(pdsts));
          const muc = useCntM.get(mname);
          const largs = xaAirInstArgs(lastIns);
          const la0 = nth(0n, largs);
          const la1 = nth(1n, largs);
          const zP = (
            (
              al_eq(xaAirVOpTag(la0), sym("var")) &&
              (
                al_equal(xaAirVOpArg1(la0), mname) &&
                (al_eq(xaAirVOpTag(la1), sym("imm-i")) && al_equal(xaAirVOpArg1(la1), 0n))
              )
            ) ||
            (
              al_eq(xaAirVOpTag(la1), sym("var")) &&
              (
                al_equal(xaAirVOpArg1(la1), mname) &&
                (al_eq(xaAirVOpTag(la0), sym("imm-i")) && al_equal(xaAirVOpArg1(la0), 0n))
              )
            )
          );
          if (((muc === null) || (!(muc === 1n)) || (!al_truthy(zP)))) {
            return null;
          } else {
            const pargs = xaAirInstArgs(prevIns);
            const pa0 = nth(0n, pargs);
            const pa1 = nth(1n, pargs);
            const cc = (al_equal(lop, "l.eq") ? "eq" : "ne");
            const bw = xaBeA64TypeBitWidth(xaAirVDstType(head(pdsts)));
            const wmod = (() => {
              switch (bw) {
                case 8n:
                {
                  return 256n;
                }
                case 16n:
                {
                  return 65536n;
                }
                case 32n:
                {
                  return 4294967296n;
                }
                default:
                {
                  return 18446744073709551616n;
                }
              }
            })();
            const i1P = (
              al_eq(xaAirVOpTag(pa1), sym("imm-i")) &&
              (numberp(xaAirVOpArg1(pa1)) && al_bool((!f64p(xaAirVOpArg1(pa1)))))
            );
            const i0P = (
              al_bool((!al_truthy(i1P))) &&
              (
                al_eq(xaAirVOpTag(pa0), sym("imm-i")) &&
                (numberp(xaAirVOpArg1(pa0)) && al_bool((!f64p(xaAirVOpArg1(pa0)))))
              )
            );
            const srcOp = (al_truthy(i1P) ? pa0 : (al_truthy(i0P) ? pa1 : null));
            const rawMask = (al_truthy(i1P) ? xaAirVOpArg1(pa1) : (al_truthy(i0P) ? xaAirVOpArg1(pa0) : null));
            const umsk = ((rawMask === null) ? null : al_mod(rawMask, wmod));
            const bm = (((umsk === null) || al_equal(umsk, 0n)) ? null : xaBeA64EncodeBitmask(umsk));
            if ((!(bm === null))) {
              return [sym("bm"), cc, srcOp, bm];
            } else if ((bw === 64n)) {
              const locMap = al_at(ctx, 2n);
              const vmap = al_at(ctx, 3n);
              const fr = al_at(ctx, 4n);
              const g0 = (
                al_eq(xaAirVOpTag(pa0), sym("var"))
                  ? xaBeA64OpGprId(xaBeA64VregLoc(xaAirVOpArg1(pa0), locMap, vmap, fr))
                  : -1n
              );
              const g1 = (
                al_eq(xaAirVOpTag(pa1), sym("var"))
                  ? xaBeA64OpGprId(xaBeA64VregLoc(xaAirVOpArg1(pa1), locMap, vmap, fr))
                  : -1n
              );
              if (((g0 >= 0n) || (g1 >= 0n) || al_truthy(i0P) || al_truthy(i1P))) {
                return [sym("rr"), cc, pa0, pa1, g0, g1];
              } else {
                return null;
              }
            } else {
              return null;
            }
          }
        }
      }
    }
  }
}

export function xaBeA64MatchTstBr(insts: unknown, ni: unknown, term: unknown, useCntM: unknown, ctx: unknown): unknown {
  return xaBeA64MatchTstBrEx(insts, ni, term, useCntM, ctx, null, null);
}

/** Lower a matched bitmask-test+branch into `tst-bm`/`tst-bm0`/`tst-r` followed by conditional branch. */
export function xaBeA64LowerTstBr(m: unknown, bid: unknown, term: unknown, nextBid: unknown, airFn: unknown, ctx: unknown, st: unknown): unknown {
  const kind = nth(0n, m);
  const cc = nth(1n, m);
  const targs = xaAirTermArgs(term);
  const cname = xaAirVOpArg1(head(targs));
  const tbref = xaBeA64BrefSubst(cname, 1n, nth(1n, targs));
  const fbref = xaBeA64BrefSubst(cname, 0n, nth(2n, targs));
  const dataMap = al_at(ctx, 1n);
  const locMap = al_at(ctx, 2n);
  const vmap = al_at(ctx, 3n);
  const fr = al_at(ctx, 4n);
  if (al_eq(kind, sym("bm"))) {
    const srcOp = nth(2n, m);
    const bm = nth(3n, m);
    const sg = (
      al_eq(xaAirVOpTag(srcOp), sym("var"))
        ? xaBeA64OpGprId(xaBeA64VregLoc(xaAirVOpArg1(srcOp), locMap, vmap, fr))
        : -1n
    );
    const r0 = ((sg >= 0n) ? sg : 16n);
    const st1 = ((sg >= 0n) ? st : xaBeA64LoadOpGpr(srcOp, 16n, locMap, vmap, fr, null, dataMap, st));
    const top = ((nth(0n, bm) === 1n) ? sym("tst-bm") : sym("tst-bm0"));
    const st2 = xaBeA64Emit([top, r0, nth(1n, bm), nth(2n, bm)], st1);
    return xaBeA64EmitCcBr(cc, bid, tbref, fbref, nextBid, airFn, ctx, st2);
  } else {
    const pa0 = nth(2n, m);
    const pa1 = nth(3n, m);
    const g0 = nth(4n, m);
    const g1 = nth(5n, m);
    if ((g0 >= 0n)) {
      const r1 = ((g1 >= 0n) ? g1 : 17n);
      const __th_1 = ((g1 >= 0n) ? st : xaBeA64LoadOpGpr(pa1, 17n, locMap, vmap, fr, null, dataMap, st));
      const __th_2 = xaBeA64Emit([sym("tst-r"), g0, r1], __th_1);
      return xaBeA64EmitCcBr(cc, bid, tbref, fbref, nextBid, airFn, ctx, __th_2);
    } else if ((g1 >= 0n)) {
      const __th_1 = st;
      const __th_2 = xaBeA64LoadOpGpr(pa0, 16n, locMap, vmap, fr, null, dataMap, __th_1);
      const __th_3 = xaBeA64Emit([sym("tst-r"), 16n, g1], __th_2);
      return xaBeA64EmitCcBr(cc, bid, tbref, fbref, nextBid, airFn, ctx, __th_3);
    } else if (al_eq(xaAirVOpTag(pa1), sym("imm-i"))) {
      const __th_1 = st;
      const __th_2 = xaBeA64LoadOpGpr(pa0, 16n, locMap, vmap, fr, null, dataMap, __th_1);
      const __th_3 = xaBeA64LoadOpGpr(pa1, 17n, locMap, vmap, fr, null, dataMap, __th_2);
      const __th_4 = xaBeA64Emit([sym("tst-r"), 16n, 17n], __th_3);
      return xaBeA64EmitCcBr(cc, bid, tbref, fbref, nextBid, airFn, ctx, __th_4);
    } else {
      const __th_1 = st;
      const __th_2 = xaBeA64LoadOpGpr(pa1, 16n, locMap, vmap, fr, null, dataMap, __th_1);
      const __th_3 = xaBeA64LoadOpGpr(pa0, 17n, locMap, vmap, fr, null, dataMap, __th_2);
      const __th_4 = xaBeA64Emit([sym("tst-r"), 16n, 17n], __th_3);
      return xaBeA64EmitCcBr(cc, bid, tbref, fbref, nextBid, airFn, ctx, __th_4);
    }
  }
}

/** Check if a block's `br` consumes a single-use flag from the immediately preceding cmp/fcmp/ovf instruction. */
export function xaBeA64FusibleBrPEx(insts: unknown, ni: unknown, term: unknown, useCntM: unknown, airFn: unknown, bmap: unknown, fromBjoinP: unknown): unknown {
  if (((ni <= 0n) || (term === null) || (!(al_equal(String(xaAirTermOp(term)), "br"))))) {
    return null;
  } else {
    const targs = xaAirTermArgs(term);
    if (((targs === null) || (!(al_eq(xaAirVOpTag(head(targs)), sym("var")))))) {
      return null;
    } else {
      const cname = xaAirVOpArg1(head(targs));
      if ((!(al_truthy(xaBeA64BrCondOnlyInTermP(cname, targs, useCntM, airFn, bmap, fromBjoinP))))) {
        return null;
      } else {
        const lastIns = xaAirVInstAt(insts, al_wrap((ni - 1n)));
        const lop = String(xaAirInstOp(lastIns));
        const ldsts = xaAirInstDsts(lastIns);
        if ((al_truthy(xaBeA64CmpOpP(lop)) || al_equal(lop, "l.fcmp"))) {
          return (
            pairp(ldsts) &&
            (al_bool((tail(ldsts) === null)) && al_equal(xaAirVDstName(head(ldsts)), cname))
          );
        } else if ((al_equal(lop, "l.add.ovf") ||
          al_equal(lop, "l.sub.ovf") ||
          al_equal(lop, "l.mul.ovf") ||
          al_equal(lop, "l.add.c") ||
          al_equal(lop, "l.sub.c"))) {
          return (pairp(ldsts) && (pairp(tail(ldsts)) && al_equal(xaAirVDstName(nth(1n, ldsts)), cname)));
        } else {
          return null;
        }
      }
    }
  }
}

export function xaBeA64FusibleBrP(insts: unknown, ni: unknown, term: unknown, useCntM: unknown): unknown {
  return xaBeA64FusibleBrPEx(insts, ni, term, useCntM, null, null, null);
}

/** Return the non-zero operand when a comparison tests against immediate 0 (eligible for `cbz`/`cbnz` fusion). */
export function xaBeA64CmpZeroArg(opA: unknown, opB: unknown): unknown {
  if ((al_eq(xaAirVOpTag(opB), sym("imm-i")) && al_equal(xaAirVOpArg1(opB), 0n))) {
    return opA;
  } else if ((al_eq(xaAirVOpTag(opA), sym("imm-i")) && al_equal(xaAirVOpArg1(opA), 0n))) {
    return opB;
  } else {
    return null;
  }
}

/** Lower a fused compare/fcmp/ovf + `br` pair using `cbz`/`cbnz` or direct NZCV `bcond` without `cset`. */
export function xaBeA64LowerFusedBr(bid: unknown, lastIns: unknown, term: unknown, nextBid: unknown, airFn: unknown, ctx: unknown, st: unknown): unknown {
  const lop = String(xaAirInstOp(lastIns));
  const largs = xaAirInstArgs(lastIns);
  const ldsts = xaAirInstDsts(lastIns);
  const targs = xaAirTermArgs(term);
  const cname = xaAirVOpArg1(head(targs));
  const tbref = xaBeA64BrefSubst(cname, 1n, nth(1n, targs));
  const fbref = xaBeA64BrefSubst(cname, 0n, nth(2n, targs));
  const dataMap = al_at(ctx, 1n);
  const locMap = al_at(ctx, 2n);
  const vmap = al_at(ctx, 3n);
  const fr = al_at(ctx, 4n);
  const valtbl = xaAirFnValtbl(airFn);
  if (al_truthy(xaBeA64CmpOpP(lop))) {
    const zarg = (
      (al_equal(lop, "l.eq") || al_equal(lop, "l.ne"))
        ? xaBeA64CmpZeroArg(nth(0n, largs), nth(1n, largs))
        : null
    );
    if ((!(zarg === null))) {
      const zg = (
        al_eq(xaAirVOpTag(zarg), sym("var"))
          ? xaBeA64OpGprId(xaBeA64VregLoc(xaAirVOpArg1(zarg), locMap, vmap, fr))
          : -1n
      );
      const zreg = ((zg >= 0n) ? zg : 16n);
      const st1 = ((zg >= 0n) ? st : xaBeA64LoadOpGpr(zarg, 16n, locMap, vmap, fr, null, dataMap, st));
      return xaBeA64EmitZBr(xaBeA64CmpOpCc(lop), zreg, bid, tbref, fbref, nextBid, airFn, ctx, st1);
    } else {
      const cres = xaBeA64EmitCmpFlagsCc(xaBeA64CmpOpCc(lop), null, nth(0n, largs), nth(1n, largs), locMap, vmap, fr, dataMap, st);
      return xaBeA64EmitCcBr(head(cres), bid, tbref, fbref, nextBid, airFn, ctx, tail(cres));
    }
  } else if (al_equal(lop, "l.fcmp")) {
    const fres = xaBeA64EmitFcmpFlags(largs, valtbl, locMap, vmap, fr, dataMap, st);
    const pred = head(fres);
    const st1 = tail(fres);
    const cc1 = xaBeA64FcmpSingleCc(pred);
    if ((!(cc1 === null))) {
      return xaBeA64EmitCcBr(cc1, bid, tbref, fbref, nextBid, airFn, ctx, st1);
    } else {
      return xaBeA64EmitFcmp2Br(pred, bid, tbref, fbref, nextBid, airFn, ctx, st1);
    }
  } else {
    const d0Xloc = xaBeA64VregLoc(xaAirVDstName(head(ldsts)), locMap, vmap, fr);
    const kind = (al_equal(lop, "l.add.ovf") ? sym("add-ovf") : (al_equal(lop, "l.sub.ovf") ? sym("sub-ovf") : (al_equal(lop, "l.add.c") ? sym("add-c") : (al_equal(lop, "l.sub.c") ? sym("sub-c") : sym("mul-ovf")))));
    const res = xaBeA64EmitAluOvfCore(kind, d0Xloc, null, null, nth(0n, largs), nth(1n, largs), locMap, vmap, fr, dataMap, st);
    return xaBeA64EmitCcBr(head(res), bid, tbref, fbref, nextBid, airFn, ctx, tail(res));
  }
}

/** Emit an inline trap call on AArch64, setting up an x29/x30 frame first when the enclosing function is frameless. */
export function xaBeA64EmitTrapCall(lbl: unknown, fr: unknown, st: unknown): unknown {
  const st1 = (
    al_truthy(xaBeA64FrFramelessP(fr))
      ? (() => {
        const __th_1 = st;
        const __th_2 = xaBeA64Emit([sym("stp-pre"), 29n, 30n, 31n, -2n], __th_1);
        return xaBeA64Emit([sym("mov-rr"), 29n, 31n], __th_2);
      })()
      : st
  );
  const __th_1 = st1;
  const __th_2 = xaBeA64Emit([sym("bl"), lbl], __th_1);
  return xaBeA64Emit([sym("brk"), 0n], __th_2);
}

/** Emit a cold-path AArch64 trap call with a minimal frame when frameless so backtraces include the trapping leaf. */
export function xaBeA64EmitTrapCallCold(lbl: unknown, fr: unknown, st: unknown): unknown {
  const st1 = (
    al_truthy(xaBeA64FrFramelessP(fr))
      ? (() => {
        const __th_1 = st;
        const __th_2 = xaBeA64EmitCold([sym("stp-pre"), 29n, 30n, 31n, -2n], __th_1);
        return xaBeA64EmitCold([sym("mov-rr"), 29n, 31n], __th_2);
      })()
      : st
  );
  const __th_1 = st1;
  const __th_2 = xaBeA64EmitCold([sym("bl"), lbl], __th_1);
  return xaBeA64EmitCold([sym("brk"), 0n], __th_2);
}

/** Map an AIR trap kind (`type`, `bounds`, `div0`, `arity`, `overflow`, `cap`, `stack`, `fuel`, `oom`, etc.) to its runtime label. */
export function xaBeA64TrapLabel(kind: unknown): unknown {
  if (al_equal(kind, "type")) {
    return "rt_err_type";
  } else if (al_equal(kind, "pair")) {
    return "rt_err_pair";
  } else if (al_equal(kind, "int")) {
    return "rt_err_not_num";
  } else if (al_equal(kind, "i64")) {
    return "rt_err_i64_val";
  } else if (al_equal(kind, "bounds")) {
    return "rt_prim_oob";
  } else if (al_equal(kind, "div0")) {
    return "rt_div_zero";
  } else if (al_equal(kind, "arity")) {
    return "rt_err_arity";
  } else if (al_equal(kind, "overflow")) {
    return "rt_err_i64raw_ovf";
  } else if (al_equal(kind, "cap")) {
    return "rt_sb_cap_err";
  } else if (al_equal(kind, "stack")) {
    return "rt_sb_stack_err";
  } else if (al_equal(kind, "fuel")) {
    return "rt_sandbox_fuel_err";
  } else if (al_equal(kind, "oom")) {
    return "rt_gc_oom";
  } else {
    return "rt_err_type";
  }
}

/**
 * Lower all AIR block terminators (`jump`, `br` via `cbz`/`cbnz`, `switch`, `ret`, `tailcall/*`,
 * `h.catch-ret` with arena unwind, `trap`, and `unreachable`).
 */
export function xaBeA64LowerTerm(bid: unknown, term: unknown, nextBid: unknown, airFn: unknown, ctx: unknown, st: unknown): unknown {
  if ((term === null)) {
    return st;
  } else {
    const opstr = String(xaAirTermOp(term));
    const args = xaAirTermArgs(term);
    const fnLblMap = al_at(ctx, 0n);
    const dataMap = al_at(ctx, 1n);
    const locMap = al_at(ctx, 2n);
    const vmap = al_at(ctx, 3n);
    const fr = al_at(ctx, 4n);
    const valtbl = xaAirFnValtbl(airFn);
    if (al_equal(opstr, "jump")) {
      return xaBeA64EmitJumpToBref(bid, head(args), nextBid, airFn, ctx, st);
    } else if (al_equal(opstr, "br")) {
      const opC = nth(0n, args);
      const tbref = nth(1n, args);
      const fbref = nth(2n, args);
      const cg = (
        al_eq(xaAirVOpTag(opC), sym("var"))
          ? xaBeA64OpGprId(xaBeA64VregLoc(xaAirVOpArg1(opC), locMap, vmap, fr))
          : -1n
      );
      const zreg = ((cg >= 0n) ? cg : 16n);
      const stTst = ((cg >= 0n) ? st : xaBeA64LoadOpGpr(opC, 16n, locMap, vmap, fr, null, dataMap, st));
      return xaBeA64EmitZBr("ne", zreg, bid, tbref, fbref, nextBid, airFn, ctx, stTst);
    } else if (al_equal(opstr, "switch")) {
      const jinfo = xaBeA64SwitchJtblInfo(args, valtbl);
      if ((!(jinfo === null))) {
        return xaBeA64EmitSwitchJtbl(bid, jinfo, nextBid, airFn, ctx, st);
      } else {
        const opScrut = head(args);
        const sty = xaAirVOpType(opScrut, valtbl);
        const scrutValP = xaAirVTypeIsP(sty, "val");
        const revRest = reverse(tail(args));
        const defBref = head(revRest);
        const arms = reverse(tail(revRest));
        return xaBeA64EmitSwitchArms(bid, opScrut, scrutValP, arms, defBref, nextBid, airFn, ctx, st);
      }
    } else if (al_equal(opstr, "ret")) {
      return xaBeA64EmitRet(args, airFn, ctx, st);
    } else if ((al_equal(opstr, "tailcall") || al_equal(opstr, "tailcall.u"))) {
      const cname = xaAirVCalleeName(args);
      const flbl = xaBeA64FnLbl(cname, fnLblMap);
      const tg = xaBeA64RetguardCode(xaAirTermAttrs(term));
      const st1 = (() => {
        const __th_1 = st;
        const __th_2 = xaBeA64EmitFixedArgsSetup(tail(args), null, valtbl, locMap, vmap, fr, dataMap, __th_1);
        const __th_3 = xaBeA64EmitProfExit(fr, __th_2);
        return xaBeA64EmitEpilogue(fr, __th_3);
      })();
      if ((tg === null)) {
        return xaBeA64Emit([sym("b"), flbl], st1);
      } else {
        const __th_1 = st1;
        const __th_2 = xaBeA64Emit([sym("adr-lbl"), 10n, flbl], __th_1);
        const __th_3 = xaBeA64Emit([sym("movz"), 11n, tg, 0n], __th_2);
        return xaBeA64Emit([sym("b"), "rt_tail_guard"], __th_3);
      }
    } else if (al_equal(opstr, "tailcall.clo")) {
      return xaBeA64EmitTailcallClo(args, xaAirTermAttrs(term), airFn, ctx, st);
    } else if (al_equal(opstr, "tailcall.rt")) {
      const rtName = xaAirVCalleeName(args);
      const cargs = tail(args);
      const varP = xaBeA64RtVariadicP(rtName);
      const tg = xaBeA64RetguardCode(xaAirTermAttrs(term));
      if (al_truthy(varP)) {
        const argc = xaListLen(cargs);
        const st1 = (() => {
          const __th_1 = st;
          const __th_2 = xaBeA64StageArgvLoop(cargs, 0n, argc, fr, locMap, vmap, dataMap, __th_1);
          const __th_3 = xaBeA64EmitImm64(0n, argc, __th_2);
          const __th_4 = xaBeA64EmitArgvPtr(1n, argc, fr, __th_3);
          const __th_5 = xaBeA64Emit([sym("str-x"), 31n, 28n, 224n], __th_4);
          const __th_6 = xaBeA64Emit([sym("bl"), rtName], __th_5);
          return xaBeA64ScrubStageSlots(argc, fr, __th_6);
        })();
        if ((tg === null)) {
          return xaBeA64EmitMvFwdEpilogue(fr, st1);
        } else {
          const __th_1 = st1;
          const __th_2 = xaBeA64Emit([sym("movz"), 11n, tg, 0n], __th_1);
          const __th_3 = xaBeA64Emit([sym("bl"), "rt_tail_guard_chk"], __th_2);
          const __th_4 = xaBeA64EmitProfExit(fr, __th_3);
          const __th_5 = xaBeA64EmitEpilogue(fr, __th_4);
          return xaBeA64Emit([sym("ret")], __th_5);
        }
      } else {
        const st1 = (() => {
          const __th_1 = st;
          const __th_2 = xaBeA64EmitFixedArgsSetup(cargs, null, valtbl, locMap, vmap, fr, dataMap, __th_1);
          const __th_3 = xaBeA64EmitProfExit(fr, __th_2);
          return xaBeA64EmitEpilogue(fr, __th_3);
        })();
        if ((tg === null)) {
          return xaBeA64Emit([sym("b"), rtName], st1);
        } else {
          const __th_1 = st1;
          const __th_2 = xaBeA64Emit([sym("adr-lbl"), 10n, rtName], __th_1);
          const __th_3 = xaBeA64Emit([sym("movz"), 11n, tg, 0n], __th_2);
          return xaBeA64Emit([sym("b"), "rt_tail_guard"], __th_3);
        }
      }
    } else if (al_equal(opstr, "h.catch-ret")) {
      const m = xaListLen(args);
      if ((m === 0n)) {
        const __th_1 = st;
        const __th_2 = xaBeA64Emit([sym("str-x"), 31n, 28n, 224n], __th_1);
        const __th_3 = xaBeA64Emit([sym("movz"), 0n, 7n, 0n], __th_2);
        return xaBeA64Emit([sym("b"), "rt_unwind_return"], __th_3);
      } else if ((m === 1n)) {
        const __th_1 = st;
        const __th_2 = xaBeA64Emit([sym("str-x"), 31n, 28n, 224n], __th_1);
        const __th_3 = xaBeA64LoadOpGpr(head(args), 0n, locMap, vmap, fr, true, dataMap, __th_2);
        return xaBeA64Emit([sym("b"), "rt_unwind_return"], __th_3);
      } else {
        const lnoaR = xaBeA64NewLbl(".Lcrna_", st);
        const lnoa = head(lnoaR);
        const st1 = xaBeA64StoreMvExtra(args, 0n, true, locMap, vmap, fr, dataMap, tail(lnoaR));
        const tret = ["x0", "x1", "x2", "x3", "x4", "x5", "x6", "x7"];
        const mvPairs = xaBeA64MvRegPairsTyped(args, tret, true, locMap, vmap, null, null);
        const movs = ((head(mvPairs) === null) ? null : xaAirRaResolveParcopy(head(mvPairs), "x16"));
        const __th_1 = (
          (pairp(movs) && al_eq(head(movs), sym("err")))
            ? (() => { throw new Error(("A64 catch-ret parcopy err: " + nth(1n, movs))); })()
            : xaBeA64EmitParcopyMovs(movs, fr, st1)
        );
        const __th_2 = xaBeA64LoadImmTypedArgs(tail(mvPairs), locMap, vmap, fr, dataMap, __th_1);
        const __th_3 = xaBeA64Emit([sym("ldr-x"), 9n, 28n, 208n], __th_2);
        const __th_4 = xaBeA64Emit([sym("cmp-i"), 9n, 0n], __th_3);
        const __th_5 = xaBeA64Emit([sym("bcond"), "eq", "rt_unwind_return"], __th_4);
        const __th_6 = xaBeA64EmitLoadOff(sym("x"), 16n, 28n, 65496n, 17n, __th_5);
        const __th_7 = xaBeA64Emit([sym("cmp-i"), 16n, 0n], __th_6);
        const __th_8 = xaBeA64Emit([sym("bcond"), "eq", lnoa], __th_7);
        const __th_9 = xaBeA64Emit([sym("stp-pre"), 0n, 1n, 31n, -2n], __th_8);
        const __th_10 = xaBeA64Emit([sym("stp-pre"), 2n, 3n, 31n, -2n], __th_9);
        const __th_11 = xaBeA64Emit([sym("stp-pre"), 4n, 5n, 31n, -2n], __th_10);
        const __th_12 = xaBeA64Emit([sym("stp-pre"), 6n, 7n, 31n, -2n], __th_11);
        const __th_13 = xaBeA64Emit([sym("stp-pre"), 9n, 30n, 31n, -2n], __th_12);
        const __th_14 = xaBeA64Emit([sym("ldr-x"), 0n, 9n, 8n], __th_13);
        const __th_15 = xaBeA64Emit([sym("mov-rr"), 1n, 9n], __th_14);
        const __th_16 = xaBeA64Emit([sym("bl"), "rt_arena_unwind_to"], __th_15);
        const __th_17 = xaBeA64Emit([sym("ldp-post"), 9n, 30n, 31n, 2n], __th_16);
        const __th_18 = xaBeA64Emit([sym("ldp-post"), 6n, 7n, 31n, 2n], __th_17);
        const __th_19 = xaBeA64Emit([sym("ldp-post"), 4n, 5n, 31n, 2n], __th_18);
        const __th_20 = xaBeA64Emit([sym("ldp-post"), 2n, 3n, 31n, 2n], __th_19);
        const __th_21 = xaBeA64Emit([sym("ldp-post"), 0n, 1n, 31n, 2n], __th_20);
        const __th_22 = xaBeA64Emit([sym("lbl"), lnoa], __th_21);
        const __th_23 = xaBeA64EmitImm64(16n, m, __th_22);
        const __th_24 = xaBeA64Emit([sym("str-x"), 16n, 28n, 216n], __th_23);
        const __th_25 = xaBeA64Emit([sym("ldr-x"), 16n, 9n, 8n], __th_24);
        const __th_26 = xaBeA64Emit([sym("str-x"), 16n, 28n, 224n], __th_25);
        const __th_27 = xaBeA64Emit([sym("ldr-x"), 16n, 9n, 0n], __th_26);
        const __th_28 = xaBeA64Emit([sym("str-x"), 16n, 28n, 208n], __th_27);
        const __th_29 = xaBeA64Emit([sym("ldr-x"), 29n, 9n, 8n], __th_28);
        const __th_30 = xaBeA64Emit([sym("ldr-x"), 16n, 9n, 16n], __th_29);
        const __th_31 = xaBeA64Emit([sym("mov-rr"), 31n, 16n], __th_30);
        const __th_32 = xaBeA64Emit([sym("ldr-x"), 16n, 9n, 24n], __th_31);
        return xaBeA64Emit([sym("br"), 16n], __th_32);
      }
    } else if (al_equal(opstr, "trap")) {
      const kind = String(xaAirVOpArg1(head(args)));
      if (al_equal(kind, "user")) {
        const targs = tail(args);
        const argc = xaListLen(targs);
        const __th_1 = st;
        const __th_2 = xaBeA64StageArgvLoop(targs, 0n, argc, fr, locMap, vmap, dataMap, __th_1);
        const __th_3 = xaBeA64EmitImm64(0n, argc, __th_2);
        const __th_4 = xaBeA64EmitArgvPtr(1n, argc, fr, __th_3);
        const __th_5 = xaBeA64Emit([sym("bl"), "rt_b_error"], __th_4);
        const __th_6 = xaBeA64ScrubStageSlots(argc, fr, __th_5);
        return xaBeA64EmitMvFwdEpilogue(fr, __th_6);
      } else if ((al_equal(kind, "i64") && pairp(tail(args)))) {
        const __th_1 = st;
        const __th_2 = xaBeA64LoadOpGpr(nth(1n, args), 0n, locMap, vmap, fr, null, dataMap, __th_1);
        return xaBeA64EmitTrapCall(xaBeA64TrapLabel(kind), fr, __th_2);
      } else {
        return xaBeA64EmitTrapCall(xaBeA64TrapLabel(kind), fr, st);
      }
    } else if (al_equal(opstr, "unreachable")) {
      return xaBeA64EmitTrapCall("rt_err_type", fr, st);
    } else {
      throw new Error(("Unknown AIR terminator in xa_be_a64: " + opstr));
    }
  }
}

/** Gather RA locations, resolved AArch64 operands, and liveness flags for a catch handler block's parameters. */
export function xaBeA64CollectHandlerParams(params: unknown, locMap: unknown, vmap: unknown, fr: unknown, raAcc: unknown, xlAcc: unknown, liveAcc: unknown): unknown {
  if ((params === null)) {
    return [reverse(raAcc), reverse(xlAcc), reverse(liveAcc)];
  } else {
    const pname = xaAirVParamName(head(params));
    const vid = vmap.get(pname);
    const liveP = al_bool(xaBeA64FrLiveM(fr).has(vid));
    const raloc = locMap.get(vid);
    const xloc = xaBeA64ResolveLoc(raloc, fr);
    return xaBeA64CollectHandlerParams(tail(params), locMap, vmap, fr, cons(raloc, raAcc), cons(xloc, xlAcc), cons(liveP, liveAcc));
  }
}

/**
 * Emit catch-handler landing-pad entry: restore all callee-saved GC/raw/FP registers and receive
 * single- or multi-value caught payloads while clearing `[x28 + 224]`.
 */
export function xaBeA64EmitHandlerEntry(blk: unknown, ctx: unknown, st: unknown): unknown {
  const fr = al_at(ctx, 4n);
  const locMap = al_at(ctx, 2n);
  const vmap = al_at(ctx, 3n);
  const params = xaAirBlkParams(blk);
  const np = xaListLen(params);
  const s0 = (
    al_truthy(xaBeA64FrCountedP(fr))
      ? xaBeA64RestoreRootsCounted(xaBeA64FrSavedRoots(fr), 0n, st)
      : xaBeA64RestoreRawPairs(sym("x"), xaBeA64FrSavedRawOffs(fr), st)
  );
  const st1 = (() => {
    const __th_1 = s0;
    const __th_2 = xaBeA64RestoreRawPairs(sym("x"), xaBeA64FrSavedRawsave(fr), __th_1);
    return xaBeA64RestoreRawPairs(sym("d"), xaBeA64FrSavedFpsave(fr), __th_2);
  })();
  if ((np === 0n)) {
    return xaBeA64Emit([sym("str-x"), 31n, 28n, 224n], st1);
  } else if ((np === 1n)) {
    const p0 = head(params);
    const pname = xaAirVParamName(p0);
    const live0 = xaBeA64VnameLiveP(pname, vmap, xaBeA64FrLiveM(fr));
    const st2 = (al_truthy(live0) ? xaBeA64StoreGpr(xaBeA64VregLoc(pname, locMap, vmap, fr), 0n, st1) : st1);
    return xaBeA64Emit([sym("str-x"), 31n, 28n, 224n], st2);
  } else {
    const hp = xaBeA64CollectHandlerParams(params, locMap, vmap, fr, null, null, null);
    return xaBeA64EmitMvGprRecvCore(nth(0n, hp), nth(1n, hp), nth(2n, hp), fr, null, st1);
  }
}

export function xaBeA64BoolJoinInfo(blk: unknown, bid: unknown, useCntM: unknown): unknown {
  if ((bid === 0n)) {
    return null;
  } else {
    const battrs = xaAirBlkAttrs(blk);
    if ((pairp(battrs) &&
      (al_truthy(xaAirVHasAttrP(battrs, "handler")) ||
        al_truthy(xaAirVHasAttrP(battrs, "loop-header"))))) {
      return null;
    } else {
      const params = xaAirBlkParams(blk);
      const tm = xaAirBlkTerm(blk);
      if (((params === null) ||
        pairp(tail(params)) ||
        (tm === null) ||
        (!(al_equal(String(xaAirTermOp(tm)), "br"))))) {
        return null;
      } else {
        const p0 = head(params);
        const pname = xaAirVParamName(p0);
        const pty = xaAirVParamType(p0);
        const bname = xaAirBlkName(blk);
        const targs = xaAirTermArgs(tm);
        const tc = head(targs);
        const tbref = nth(1n, targs);
        const fbref = nth(2n, targs);
        const insts = xaAirBlkInsts(blk);
        const ni = xaAirVNinsts(insts);
        if ((al_truthy(xaAirVTypeIsP(pty, "val")) ||
          (!(al_eq(xaAirVOpTag(tc), sym("var")))) ||
          (!(al_equal(useCntM.get(pname), 1n))) ||
          al_equal(xaAirVOpArg1(tbref), bname) ||
          al_equal(xaAirVOpArg1(fbref), bname))) {
          return null;
        } else {
          const cname = xaAirVOpArg1(tc);
          if (((ni === 0n) && al_equal(cname, pname))) {
            return [tbref, fbref];
          } else if ((ni === 1n)) {
            const ins0 = xaAirVInstAt(insts, 0n);
            const op0 = String(xaAirInstOp(ins0));
            const d0s = xaAirInstDsts(ins0);
            const a0s = xaAirInstArgs(ins0);
            if ((!(pairp(d0s) &&
              (tail(d0s) === null) &&
              al_equal(xaAirVDstName(head(d0s)), cname) &&
              al_equal(useCntM.get(cname), 1n)))) {
              return null;
            } else if (((al_equal(op0, "l.ne") || al_equal(op0, "l.eq")) &&
              al_truthy((() => {
                const x0 = nth(0n, a0s);
                const x1 = nth(1n, a0s);
                return (
                  (
                    al_eq(xaAirVOpTag(x0), sym("var")) &&
                    (
                      al_equal(xaAirVOpArg1(x0), pname) &&
                      (al_eq(xaAirVOpTag(x1), sym("imm-i")) && al_equal(xaAirVOpArg1(x1), 0n))
                    )
                  ) ||
                  (
                    al_eq(xaAirVOpTag(x1), sym("var")) &&
                    (
                      al_equal(xaAirVOpArg1(x1), pname) &&
                      (al_eq(xaAirVOpTag(x0), sym("imm-i")) && al_equal(xaAirVOpArg1(x0), 0n))
                    )
                  )
                );
              })()))) {
              if (al_equal(op0, "l.eq")) {
                return [fbref, tbref];
              } else {
                return [tbref, fbref];
              }
            } else if ((al_truthy(xaAirVTypeIsP(pty, "b1")) &&
              al_equal(op0, "l.and") &&
              al_truthy((() => {
                const x0 = nth(0n, a0s);
                const x1 = nth(1n, a0s);
                return (
                  (
                    al_eq(xaAirVOpTag(x0), sym("var")) &&
                    (
                      al_equal(xaAirVOpArg1(x0), pname) &&
                      (al_eq(xaAirVOpTag(x1), sym("imm-i")) && al_equal(xaAirVOpArg1(x1), 1n))
                    )
                  ) ||
                  (
                    al_eq(xaAirVOpTag(x1), sym("var")) &&
                    (
                      al_equal(xaAirVOpArg1(x1), pname) &&
                      (al_eq(xaAirVOpTag(x0), sym("imm-i")) && al_equal(xaAirVOpArg1(x0), 1n))
                    )
                  )
                );
              })()))) {
              return [tbref, fbref];
            } else if ((al_truthy(xaAirVTypeIsP(pty, "b1")) && al_equal(op0, "l.zext"))) {
              const hasTy = (pairp(a0s) && al_eq(xaAirVOpTag(head(a0s)), sym("imm-type")));
              const s0 = (al_truthy(hasTy) ? nth(1n, a0s) : head(a0s));
              if ((al_eq(xaAirVOpTag(s0), sym("var")) && al_equal(xaAirVOpArg1(s0), pname))) {
                return [tbref, fbref];
              } else {
                return null;
              }
            } else {
              return null;
            }
          } else {
            return null;
          }
        }
      }
    }
  }
}

export function xaBeA64BuildBoolJoins(blks: unknown, i: unknown, n: unknown, useCntM: unknown, m: unknown): unknown {
  if ((i >= n)) {
    return m;
  } else {
    const blk = xaAirVBlkAt(blks, i);
    const info = xaBeA64BoolJoinInfo(blk, i, useCntM);
    return xaBeA64BuildBoolJoins(blks, al_wrap((i + 1n)), n, useCntM, ((info === null) ? m : mapPut(m, xaAirBlkName(blk), info)));
  }
}

export function xaBeA64ResolveBref(bref: unknown, bjoinM: unknown, hops: unknown): unknown {
  if (((hops <= 0n) || (bjoinM === null))) {
    return bref;
  } else {
    const bname = xaAirVOpArg1(bref);
    const bargs = xaAirVOpArg2(bref);
    const ent = ((pairp(bargs) && (tail(bargs) === null)) ? bjoinM.get(bname) : null);
    if (((!(ent === null)) && al_eq(xaAirVOpTag(head(bargs)), sym("imm-i")))) {
      const nxt = (al_equal(xaAirVOpArg1(head(bargs)), 0n) ? nth(1n, ent) : nth(0n, ent));
      return xaBeA64ResolveBref(nxt, bjoinM, al_wrap((hops - 1n)));
    } else {
      return bref;
    }
  }
}

export function xaBeA64NormTermBjoin(term: unknown, bjoinM: unknown): unknown {
  if (((term === null) || (bjoinM === null) || (!(al_equal(String(xaAirTermOp(term)), "jump"))))) {
    return term;
  } else {
    const bref = head(xaAirTermArgs(term));
    const bname = xaAirVOpArg1(bref);
    const bargs = xaAirVOpArg2(bref);
    const ent = ((pairp(bargs) && (tail(bargs) === null)) ? bjoinM.get(bname) : null);
    if ((ent === null)) {
      return term;
    } else {
      const a0 = head(bargs);
      if (al_eq(xaAirVOpTag(a0), sym("var"))) {
        return xaAirMkTerm(
          sym("br"),
          [a0, xaBeA64ResolveBref(nth(0n, ent), bjoinM, 5n), xaBeA64ResolveBref(nth(1n, ent), bjoinM, 5n)],
          null,
          null
        );
      } else if (al_eq(xaAirVOpTag(a0), sym("imm-i"))) {
        return xaAirMkTerm(sym("jump"), [xaBeA64ResolveBref(bref, bjoinM, 6n)], null, null);
      } else {
        return term;
      }
    }
  }
}

export function xaBeA64FusibleLoadZextP(ins0: unknown, ins1: unknown, useCntM: unknown): unknown {
  const op1 = String(xaAirInstOp(ins1));
  if ((!(al_equal(op1, "l.zext")))) {
    return null;
  } else {
    const op0 = String(xaAirInstOp(ins0));
    if ((!(al_equal(op0, "l.load") ||
      al_equal(op0, "l.load.imm") ||
      al_equal(op0, "l.load.vol") ||
      al_equal(op0, "l.load.acq") ||
      al_equal(op0, "l.load.sc") ||
      al_equal(op0, "l.loadx")))) {
      return null;
    } else {
      const d0s = xaAirInstDsts(ins0);
      const d1s = xaAirInstDsts(ins1);
      if ((!(pairp(d0s) && (tail(d0s) === null) && pairp(d1s) && (tail(d1s) === null)))) {
        return null;
      } else {
        const ld0 = head(d0s);
        const vname = xaAirVDstName(ld0);
        const dty0 = String(xaAirVDstType(ld0));
        const args0 = xaAirInstArgs(ins0);
        const hasTy0 = (pairp(args0) && al_eq(xaAirVOpTag(head(args0)), sym("imm-type")));
        const mty0 = (al_truthy(hasTy0) ? String(xaAirVOpArg1(head(args0))) : dty0);
        const args1 = xaAirInstArgs(ins1);
        const hasTy1 = (pairp(args1) && al_eq(xaAirVOpTag(head(args1)), sym("imm-type")));
        const src1 = (al_truthy(hasTy1) ? nth(1n, args1) : head(args1));
        const dty1 = String(xaAirVDstType(head(d1s)));
        return (
          al_equal(useCntM.get(vname), 1n) &&
          (
            al_eq(xaAirVOpTag(src1), sym("var")) &&
            (
              al_equal(xaAirVOpArg1(src1), vname) &&
              (
                (
                  al_equal(mty0, "i8") &&
                  (
                    al_equal(dty0, "i8") &&
                    (al_equal(dty1, "i64") || (al_equal(dty1, "i32") || al_equal(dty1, "i16")))
                  )
                ) ||
                (
                  (
                    al_equal(mty0, "i16") &&
                    (al_equal(dty0, "i16") && (al_equal(dty1, "i64") || al_equal(dty1, "i32")))
                  ) ||
                  (al_equal(mty0, "i32") && (al_equal(dty0, "i32") && al_equal(dty1, "i64")))
                )
              )
            )
          )
        );
      }
    }
  }
}

/** Sequentially lower a block's non-fused instructions, threading RA instruction positions for arena scrubbing. */
export function xaBeA64LowerBlkInsts(insts: unknown, i: unknown, n: unknown, bstart: unknown, airFn: unknown, ctx: unknown, st: unknown): unknown {
  if ((i >= n)) {
    return st;
  } else {
    const ins = xaAirVInstAt(insts, i);
    if (((al_wrap((i + 1n)) < n) &&
      al_truthy(xaBeA64FusibleLoadZextP(ins, xaAirVInstAt(insts, al_wrap((i + 1n))), al_at(ctx, 8n))))) {
      const ins1 = xaAirVInstAt(insts, al_wrap((i + 1n)));
      const op0 = String(xaAirInstOp(ins));
      const zd0 = head(xaAirInstDsts(ins1));
      const zd0Xloc = xaBeA64VregLoc(xaAirVDstName(zd0), al_at(ctx, 2n), al_at(ctx, 3n), al_at(ctx, 4n));
      const dty0 = xaAirVDstType(head(xaAirInstDsts(ins)));
      const st1 = (
        al_equal(op0, "l.loadx")
          ? xaBeA64EmitLoadxEx(zd0Xloc, xaAirInstArgs(ins), dty0, true, al_at(ctx, 2n), al_at(ctx, 3n), al_at(ctx, 4n), al_at(ctx, 1n), st)
          : xaBeA64EmitLoadEx(zd0Xloc, xaAirInstArgs(ins), dty0, (al_equal(op0, "l.load.acq") || al_equal(op0, "l.load.sc")), true, al_at(ctx, 2n), al_at(ctx, 3n), al_at(ctx, 4n), al_at(ctx, 1n), st)
      );
      return xaBeA64LowerBlkInsts(insts, al_wrap((i + 2n)), n, bstart, airFn, ctx, st1);
    } else {
      const ipos = al_wrap((bstart + al_wrap((2n * al_wrap((i + 1n))))));
      const st1 = xaBeA64LowerInst(ins, ipos, airFn, ctx, st);
      return xaBeA64LowerBlkInsts(insts, al_wrap((i + 1n)), n, bstart, airFn, ctx, st1);
    }
  }
}

/** Emit all blocks in hot-before-cold order with sandbox loop-header fuel checks, handler entries, and branch fusion. */
export function xaBeA64LowerBlksLoop(ord: unknown, airFn: unknown, ctx: unknown, st: unknown): unknown {
  if ((ord === null)) {
    return st;
  } else {
    const bid = head(ord);
    const nextBid = (pairp(tail(ord)) ? head(tail(ord)) : null);
    const blk = xaAirVBlkAt(xaAirFnBlocks(airFn), bid);
    const blbl = (al_at(ctx, 6n)).get(bid);
    const ivinfo = xaAirRaResIvinfo(al_at(ctx, 5n));
    const bsh = xaAirRaIvinfoBlkSpans(ivinfo).get(bid);
    const bstart = ((bsh === null) ? 0n : head(bsh));
    const st0 = xaBeA64Emit([sym("lbl"), blbl], st);
    const battrs = xaAirBlkAttrs(blk);
    const lhTickP = (
      al_truthy(xaCmodSandboxP(nth(2n, st0)))
        ? (
          pairp(battrs)
            ? (
              al_truthy(xaAirVHasAttrP(battrs, "loop-header"))
                ? al_bool((!(al_truthy(xaAirVHasAttrP(xaAirFnAttrs(airFn), "noguard")))))
                : null
            )
            : null
        )
        : null
    );
    const st0b = (al_truthy(lhTickP) ? xaBeA64EmitSbFuel(st0) : st0);
    const handlerP = (pairp(battrs) ? xaAirVHasAttrP(battrs, "handler") : null);
    const st1 = (al_truthy(handlerP) ? xaBeA64EmitHandlerEntry(blk, ctx, st0b) : st0b);
    const insts = xaAirBlkInsts(blk);
    const ni = xaAirVNinsts(insts);
    const origTerm = xaAirBlkTerm(blk);
    const term = xaBeA64NormTermBjoin(origTerm, al_at(ctx, 9n));
    const fromBjoinP = al_bool((!(al_eq(term, origTerm))));
    const tbzM = xaBeA64MatchTbzBrEx(insts, ni, term, al_at(ctx, 8n), airFn, al_at(ctx, 7n), fromBjoinP);
    const tstM = (
      (tbzM === null)
        ? xaBeA64MatchTstBrEx(insts, ni, term, al_at(ctx, 8n), ctx, airFn, fromBjoinP)
        : null
    );
    const fuseP = (
      ((tbzM === null) && (tstM === null))
        ? xaBeA64FusibleBrPEx(insts, ni, term, al_at(ctx, 8n), airFn, al_at(ctx, 7n), fromBjoinP)
        : null
    );
    const emitN = (((!(tbzM === null)) || (!(tstM === null))) ? al_wrap((ni - 2n)) : (al_truthy(fuseP) ? al_wrap((ni - 1n)) : ni));
    const st2 = xaBeA64LowerBlkInsts(insts, 0n, emitN, bstart, airFn, ctx, st1);
    const st3 = ((!(tbzM === null)) ? xaBeA64LowerTbzBr(nth(0n, tbzM), nth(1n, tbzM), nth(2n, tbzM), bid, term, nextBid, airFn, ctx, st2) : ((!(tstM === null)) ? xaBeA64LowerTstBr(tstM, bid, term, nextBid, airFn, ctx, st2) : (al_truthy(fuseP) ? xaBeA64LowerFusedBr(bid, xaAirVInstAt(insts, al_wrap((ni - 1n))), term, nextBid, airFn, ctx, st2) : xaBeA64LowerTerm(bid, term, nextBid, airFn, ctx, st2))));
    return xaBeA64LowerBlksLoop(tail(ord), airFn, ctx, st3);
  }
}

/** Defer non-entry `cold` blocks after hot blocks to improve I-cache locality and keep branches short. */
export function xaBeA64PartitionColdOrderEx(ord: unknown, blks: unknown, bjoinM: unknown, hotAcc: unknown, coldAcc: unknown): unknown {
  if ((ord === null)) {
    return xaAppendFast(reverse(hotAcc), reverse(coldAcc));
  } else {
    const bid = head(ord);
    const blk = xaAirVBlkAt(blks, bid);
    const coldP = (
      (!(bid === 0n))
        ? al_or(
          (pairp(xaAirBlkAttrs(blk)) ? xaAirVHasAttrP(xaAirBlkAttrs(blk), "cold") : null),
          () => (al_bool((!(bjoinM === null))) && al_bool(bjoinM.has(xaAirBlkName(blk))))
        )
        : null
    );
    if (al_truthy(coldP)) {
      return xaBeA64PartitionColdOrderEx(tail(ord), blks, bjoinM, hotAcc, cons(bid, coldAcc));
    } else {
      return xaBeA64PartitionColdOrderEx(tail(ord), blks, bjoinM, cons(bid, hotAcc), coldAcc);
    }
  }
}

export function xaBeA64PartitionColdOrder(ord: unknown, blks: unknown, hotAcc: unknown, coldAcc: unknown): unknown {
  return xaBeA64PartitionColdOrderEx(ord, blks, null, hotAcc, coldAcc);
}

/** Pre-allocate a unique local label for every block id in the function. */
export function xaBeA64AllocBlkLbls(i: unknown, n: unknown, lblMap: unknown, cmod: unknown): unknown {
  if ((i >= n)) {
    return cons(lblMap, cmod);
  } else {
    const lp = xaCmodLabel(".Lb_", cmod);
    return xaBeA64AllocBlkLbls(al_wrap((i + 1n)), n, mapPut(lblMap, i, head(lp)), tail(lp));
  }
}

/** Check that an IR immediate operand is an exact fixnum (rejecting floats and out-of-range BigInts). */
export function xaBeA64ChkFxP(x: unknown): unknown {
  return (numberp(x) ? ((!f64p(x)) ? xaBeA64FixnumFits(x) : null) : null);
}

/** Validate that an IR register operand is an integer in 0..31. */
export function xaBeA64ChkReg31P(r: unknown): unknown {
  return (al_truthy(xaBeA64ChkFxP(r)) ? (al_bool((r >= 0n)) && al_bool((r <= 31n))) : null);
}

/** Validate that an IR GPR operand is in 0..30 (rejecting SP/XZR=31 where disallowed, e.g. `cbz`/`tbz`). */
export function xaBeA64ChkGpr30P(r: unknown): unknown {
  return (al_truthy(xaBeA64ChkFxP(r)) ? (al_bool((r >= 0n)) && al_bool((r <= 30n))) : null);
}

/** Validate that a condition code string is a legal ARMv8 condition mnemonic. */
export function xaBeA64ChkCcP(cc: unknown): unknown {
  return (
    stringp(cc) &&
    (
      al_equal(cc, "eq") ||
      (
        al_equal(cc, "e") ||
        (
          al_equal(cc, "ne") ||
          (
            al_equal(cc, "cs") ||
            (
              al_equal(cc, "hs") ||
              (
                al_equal(cc, "ae") ||
                (
                  al_equal(cc, "cc") ||
                  (
                    al_equal(cc, "lo") ||
                    (
                      al_equal(cc, "b") ||
                      (
                        al_equal(cc, "mi") ||
                        (
                          al_equal(cc, "s") ||
                          (
                            al_equal(cc, "pl") ||
                            (
                              al_equal(cc, "ns") ||
                              (
                                al_equal(cc, "vs") ||
                                (
                                  al_equal(cc, "o") ||
                                  (
                                    al_equal(cc, "vc") ||
                                    (
                                      al_equal(cc, "no") ||
                                      (
                                        al_equal(cc, "hi") ||
                                        (
                                          al_equal(cc, "a") ||
                                          (
                                            al_equal(cc, "ls") ||
                                            (
                                              al_equal(cc, "be") ||
                                              (
                                                al_equal(cc, "ge") ||
                                                (
                                                  al_equal(cc, "lt") ||
                                                  (
                                                    al_equal(cc, "l") ||
                                                    (al_equal(cc, "gt") || (al_equal(cc, "g") || (al_equal(cc, "le") || al_equal(cc, "al"))))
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

/**
 * Validate one emitted AArch64 IR instruction's mnemonic, register ranges, immediate widths,
 * scaled alignment, and ARMv8 constraints (such as `stlxr` status reg != value/base reg).
 */
export function xaBeA64ChkOneInst(ins: unknown, idx: unknown, errs: unknown): unknown {
  if ((!pairp(ins))) {
    return cons(("non-pair A64 IR instruction at #" + String(idx)), errs);
  } else {
    const op = head(ins);
    switch (op) {
      case sym("lbl"):
      {
        if ((nth(1n, ins) === null)) {
          return cons(("missing label name at #" + String(idx)), errs);
        } else {
          return errs;
        }
      }
      case sym("movz"):
      case sym("movk"):
      case sym("movn"):
      {
        if ((al_truthy(xaBeA64ChkReg31P(nth(1n, ins))) &&
          al_truthy(xaBeA64ChkFxP(nth(2n, ins))) &&
          (nth(2n, ins) >= 0n) &&
          (nth(2n, ins) <= 65535n) &&
          al_truthy(xaBeA64ChkFxP(nth(3n, ins))) &&
          (nth(3n, ins) >= 0n) &&
          (nth(3n, ins) <= 3n))) {
          return errs;
        } else {
          return cons(("invalid movw operand at #" + String(idx)), errs);
        }
      }
      case sym("mov-rr"):
      case sym("mvn-r"):
      case sym("neg-r"):
      case sym("clz"):
      case sym("rbit"):
      case sym("rev"):
      case sym("rev32"):
      case sym("fsqrt-d"):
      case sym("fmov-dd"):
      case sym("fmov-dx"):
      case sym("fmov-xd"):
      case sym("scvtf-dx"):
      case sym("fcvtzs-xd"):
      case sym("fsqrt-s"):
      case sym("fmov-ss"):
      case sym("fmov-sx"):
      case sym("fmov-xs"):
      case sym("fcvt-ds"):
      case sym("fcvt-sd"):
      case sym("cnt-8b"):
      case sym("addv-8b"):
      case sym("ldar-x"):
      case sym("stlr-x"):
      case sym("ldar-w"):
      case sym("stlr-w"):
      case sym("ldar-h"):
      case sym("stlr-h"):
      case sym("ldar-b"):
      case sym("stlr-b"):
      case sym("ldaxr-x"):
      case sym("ldaxr-w"):
      case sym("ldaxr-h"):
      case sym("ldaxr-b"):
      case sym("fcmp-d"):
      case sym("fcmp-s"):
      case sym("cmp-r"):
      case sym("cmp-sp"):
      case sym("cmp-r-asr63"):
      case sym("tst-r"):
      {
        if ((al_truthy(xaBeA64ChkReg31P(nth(1n, ins))) && al_truthy(xaBeA64ChkReg31P(nth(2n, ins))))) {
          return errs;
        } else {
          return cons(("invalid 2-reg operand at #" + String(idx)), errs);
        }
      }
      case sym("stlxr-x"):
      case sym("stlxr-w"):
      case sym("stlxr-h"):
      case sym("stlxr-b"):
      {
        if ((al_truthy(xaBeA64ChkReg31P(nth(1n, ins))) &&
          al_truthy(xaBeA64ChkReg31P(nth(2n, ins))) &&
          al_truthy(xaBeA64ChkReg31P(nth(3n, ins))) &&
          (!(nth(1n, ins) === nth(2n, ins))) &&
          (!(nth(1n, ins) === nth(3n, ins))))) {
          return errs;
        } else {
          return cons(("invalid stlxr operand at #" + String(idx)), errs);
        }
      }
      case sym("add-r"):
      case sym("adds-r"):
      case sym("sub-r"):
      case sym("subs-r"):
      case sym("add-ext"):
      case sym("sub-ext"):
      case sym("and-r"):
      case sym("orr-r"):
      case sym("eor-r"):
      case sym("orn-r"):
      case sym("mul"):
      case sym("smulh"):
      case sym("umulh"):
      case sym("sdiv"):
      case sym("udiv"):
      case sym("lslv"):
      case sym("lsrv"):
      case sym("asrv"):
      case sym("rorv"):
      case sym("rorv32"):
      case sym("fadd-d"):
      case sym("fsub-d"):
      case sym("fmul-d"):
      case sym("fdiv-d"):
      case sym("fadd-s"):
      case sym("fsub-s"):
      case sym("fmul-s"):
      case sym("fdiv-s"):
      {
        if ((al_truthy(xaBeA64ChkReg31P(nth(1n, ins))) &&
          al_truthy(xaBeA64ChkReg31P(nth(2n, ins))) &&
          al_truthy(xaBeA64ChkReg31P(nth(3n, ins))))) {
          return errs;
        } else {
          return cons(("invalid 3-reg operand at #" + String(idx)), errs);
        }
      }
      case sym("add-r-lsl"):
      case sym("sub-r-lsl"):
      {
        if ((al_truthy(xaBeA64ChkReg31P(nth(1n, ins))) &&
          al_truthy(xaBeA64ChkReg31P(nth(2n, ins))) &&
          al_truthy(xaBeA64ChkReg31P(nth(3n, ins))) &&
          al_truthy(xaBeA64ChkFxP(nth(4n, ins))) &&
          (nth(4n, ins) >= 0n) &&
          (nth(4n, ins) <= 63n))) {
          return errs;
        } else {
          return cons(("invalid shifted 3-reg operand at #" + String(idx)), errs);
        }
      }
      case sym("msub"):
      case sym("madd"):
      case sym("fmadd-d"):
      case sym("fmadd-s"):
      {
        if ((al_truthy(xaBeA64ChkReg31P(nth(1n, ins))) &&
          al_truthy(xaBeA64ChkReg31P(nth(2n, ins))) &&
          al_truthy(xaBeA64ChkReg31P(nth(3n, ins))) &&
          al_truthy(xaBeA64ChkReg31P(nth(4n, ins))))) {
          return errs;
        } else {
          return cons(("invalid 4-reg operand at #" + String(idx)), errs);
        }
      }
      case sym("add-i"):
      case sym("add-i12"):
      case sym("sub-i"):
      case sym("sub-i12"):
      case sym("adds-i"):
      case sym("subs-i"):
      {
        if ((al_truthy(xaBeA64ChkReg31P(nth(1n, ins))) &&
          al_truthy(xaBeA64ChkReg31P(nth(2n, ins))) &&
          al_truthy(xaBeA64ChkFxP(nth(3n, ins))) &&
          (nth(3n, ins) >= 0n) &&
          (nth(3n, ins) <= 4095n))) {
          return errs;
        } else {
          return cons(("invalid imm12 operand at #" + String(idx)), errs);
        }
      }
      case sym("cmp-i"):
      case sym("cmn-i"):
      {
        if ((al_truthy(xaBeA64ChkReg31P(nth(1n, ins))) &&
          al_truthy(xaBeA64ChkFxP(nth(2n, ins))) &&
          (nth(2n, ins) >= 0n) &&
          (nth(2n, ins) <= 4095n))) {
          return errs;
        } else {
          return cons(("invalid cmp-i operand at #" + String(idx)), errs);
        }
      }
      case sym("ror-i32"):
      {
        if ((al_truthy(xaBeA64ChkReg31P(nth(1n, ins))) &&
          al_truthy(xaBeA64ChkReg31P(nth(2n, ins))) &&
          al_truthy(xaBeA64ChkFxP(nth(3n, ins))) &&
          (nth(3n, ins) >= 0n) &&
          (nth(3n, ins) <= 31n))) {
          return errs;
        } else {
          return cons(("invalid ror-i32 operand at #" + String(idx)), errs);
        }
      }
      case sym("and-bm"):
      case sym("orr-bm"):
      case sym("eor-bm"):
      case sym("and-bm0"):
      case sym("orr-bm0"):
      case sym("eor-bm0"):
      case sym("ubfm"):
      case sym("sbfm"):
      {
        if ((al_truthy(xaBeA64ChkReg31P(nth(1n, ins))) &&
          al_truthy(xaBeA64ChkReg31P(nth(2n, ins))) &&
          al_truthy(xaBeA64ChkFxP(nth(3n, ins))) &&
          (nth(3n, ins) >= 0n) &&
          (nth(3n, ins) <= 63n) &&
          al_truthy(xaBeA64ChkFxP(nth(4n, ins))) &&
          (nth(4n, ins) >= 0n) &&
          (nth(4n, ins) <= 63n))) {
          return errs;
        } else {
          return cons(("invalid bitfield operand at #" + String(idx)), errs);
        }
      }
      case sym("tst-bm"):
      case sym("tst-bm0"):
      {
        if ((al_truthy(xaBeA64ChkReg31P(nth(1n, ins))) &&
          al_truthy(xaBeA64ChkFxP(nth(2n, ins))) &&
          (nth(2n, ins) >= 0n) &&
          (nth(2n, ins) <= 63n) &&
          al_truthy(xaBeA64ChkFxP(nth(3n, ins))) &&
          (nth(3n, ins) >= 0n) &&
          (nth(3n, ins) <= 63n))) {
          return errs;
        } else {
          return cons(("invalid tst-bm operand at #" + String(idx)), errs);
        }
      }
      case sym("csel"):
      {
        if ((al_truthy(xaBeA64ChkReg31P(nth(1n, ins))) &&
          al_truthy(xaBeA64ChkReg31P(nth(2n, ins))) &&
          al_truthy(xaBeA64ChkReg31P(nth(3n, ins))) &&
          al_truthy(xaBeA64ChkCcP(nth(4n, ins))))) {
          return errs;
        } else {
          return cons(("invalid csel operand at #" + String(idx)), errs);
        }
      }
      case sym("cset"):
      {
        if ((al_truthy(xaBeA64ChkReg31P(nth(1n, ins))) && al_truthy(xaBeA64ChkCcP(nth(2n, ins))))) {
          return errs;
        } else {
          return cons(("invalid cset operand at #" + String(idx)), errs);
        }
      }
      case sym("ldur-x"):
      case sym("stur-x"):
      case sym("ldur-w"):
      case sym("stur-w"):
      case sym("ldursw-x"):
      case sym("ldur-h"):
      case sym("stur-h"):
      case sym("ldursh-x"):
      case sym("ldur-b"):
      case sym("stur-b"):
      case sym("ldursb-x"):
      case sym("ldur-d"):
      case sym("stur-d"):
      case sym("ldur-s"):
      case sym("stur-s"):
      case sym("ldur-q"):
      case sym("stur-q"):
      {
        if ((al_truthy(xaBeA64ChkReg31P(nth(1n, ins))) &&
          al_truthy(xaBeA64ChkReg31P(nth(2n, ins))) &&
          al_truthy(xaBeA64ChkFxP(nth(3n, ins))) &&
          (nth(3n, ins) >= -256n) &&
          (nth(3n, ins) <= 255n))) {
          return errs;
        } else {
          return cons(("invalid unscaled mem simm9 operand at #" + String(idx)), errs);
        }
      }
      case sym("ldr-x"):
      case sym("str-x"):
      case sym("ldr-w"):
      case sym("str-w"):
      case sym("ldrsw-x"):
      case sym("ldr-h"):
      case sym("str-h"):
      case sym("ldrsh-x"):
      case sym("ldr-b"):
      case sym("str-b"):
      case sym("ldrsb-x"):
      case sym("ldr-d"):
      case sym("str-d"):
      case sym("ldr-s"):
      case sym("str-s"):
      case sym("ldr-q"):
      case sym("str-q"):
      {
        const sc = ((al_eq(op, sym("ldr-x")) ||
          al_eq(op, sym("str-x")) ||
          al_eq(op, sym("ldr-d")) ||
          al_eq(op, sym("str-d"))) ? 8n : ((al_eq(op, sym("ldr-w")) ||
          al_eq(op, sym("str-w")) ||
          al_eq(op, sym("ldrsw-x")) ||
          al_eq(op, sym("ldr-s")) ||
          al_eq(op, sym("str-s"))) ? 4n : ((al_eq(op, sym("ldr-h")) || al_eq(op, sym("str-h")) || al_eq(op, sym("ldrsh-x"))) ? 2n : ((al_eq(op, sym("ldr-q")) || al_eq(op, sym("str-q"))) ? 16n : 1n))));
        if ((al_truthy(xaBeA64ChkReg31P(nth(1n, ins))) &&
          al_truthy(xaBeA64ChkReg31P(nth(2n, ins))) &&
          al_truthy(xaBeA64ChkFxP(nth(3n, ins))) &&
          (nth(3n, ins) >= 0n) &&
          (nth(3n, ins) <= al_wrap((4095n * sc))) &&
          (al_mod(nth(3n, ins), sc) === 0n))) {
          return errs;
        } else {
          return cons(("invalid scaled mem operand at #" + String(idx)), errs);
        }
      }
      case sym("ldr-rx"):
      case sym("str-rx"):
      case sym("ldr-rw"):
      case sym("str-rw"):
      case sym("ldrsw-rx"):
      case sym("ldr-rh"):
      case sym("str-rh"):
      case sym("ldrsh-rx"):
      case sym("ldr-rb"):
      case sym("str-rb"):
      case sym("ldrsb-rx"):
      case sym("ldr-rd"):
      case sym("str-rd"):
      case sym("ldr-rs"):
      case sym("str-rs"):
      case sym("ldr-rq"):
      case sym("str-rq"):
      {
        if ((al_truthy(xaBeA64ChkReg31P(nth(1n, ins))) &&
          al_truthy(xaBeA64ChkReg31P(nth(2n, ins))) &&
          al_truthy(xaBeA64ChkReg31P(nth(3n, ins))) &&
          al_truthy(xaBeA64ChkFxP(nth(4n, ins))) &&
          ((nth(4n, ins) === 0n) || (nth(4n, ins) === 1n)))) {
          return errs;
        } else {
          return cons(("invalid reg-offset mem operand at #" + String(idx)), errs);
        }
      }
      case sym("stp-pre"):
      case sym("ldp-post"):
      case sym("stp-off"):
      case sym("ldp-off"):
      {
        if ((al_truthy(xaBeA64ChkReg31P(nth(1n, ins))) &&
          al_truthy(xaBeA64ChkReg31P(nth(2n, ins))) &&
          al_truthy(xaBeA64ChkReg31P(nth(3n, ins))) &&
          al_truthy(xaBeA64ChkFxP(nth(4n, ins))) &&
          (nth(4n, ins) >= -64n) &&
          (nth(4n, ins) <= 63n))) {
          return errs;
        } else {
          return cons(("invalid stp/ldp pair operand at #" + String(idx)), errs);
        }
      }
      case sym("b"):
      case sym("bl"):
      {
        if ((nth(1n, ins) === null)) {
          return cons(("missing branch target at #" + String(idx)), errs);
        } else {
          return errs;
        }
      }
      case sym("bcond"):
      {
        if ((al_truthy(xaBeA64ChkCcP(nth(1n, ins))) && (!(nth(2n, ins) === null)))) {
          return errs;
        } else {
          return cons(("invalid bcond operand at #" + String(idx)), errs);
        }
      }
      case sym("cbz"):
      case sym("cbnz"):
      {
        if ((al_truthy(xaBeA64ChkGpr30P(nth(1n, ins))) && (!(nth(2n, ins) === null)))) {
          return errs;
        } else {
          return cons(("invalid cbz/cbnz operand at #" + String(idx)), errs);
        }
      }
      case sym("tbz"):
      case sym("tbnz"):
      {
        if ((al_truthy(xaBeA64ChkGpr30P(nth(1n, ins))) &&
          al_truthy(xaBeA64ChkFxP(nth(2n, ins))) &&
          (nth(2n, ins) >= 0n) &&
          (nth(2n, ins) <= 63n) &&
          (!(nth(3n, ins) === null)))) {
          return errs;
        } else {
          return cons(("invalid tbz/tbnz operand at #" + String(idx)), errs);
        }
      }
      case sym("adr-lbl"):
      {
        if ((al_truthy(xaBeA64ChkReg31P(nth(1n, ins))) && (!(nth(2n, ins) === null)))) {
          return errs;
        } else {
          return cons(("invalid adr-lbl operand at #" + String(idx)), errs);
        }
      }
      case sym("br"):
      case sym("blr"):
      case sym("msr-tpidr"):
      case sym("mrs-tpidr"):
      case sym("mrs-cntvct"):
      case sym("dc-cvau"):
      case sym("ic-ivau"):
      case sym("mrs-ctr-el0"):
      {
        if (al_truthy(xaBeA64ChkReg31P(nth(1n, ins)))) {
          return errs;
        } else {
          return cons(("invalid single-reg operand at #" + String(idx)), errs);
        }
      }
      case sym("ret"):
      case sym("nop"):
      case sym("dmb-ish"):
      case sym("dsb-ish"):
      case sym("isb"):
      case sym("yield"):
      case sym("clrex"):
      {
        return errs;
      }
      case sym("svc"):
      case sym("brk"):
      {
        if ((al_truthy(xaBeA64ChkFxP(nth(1n, ins))) && (nth(1n, ins) >= 0n) && (nth(1n, ins) <= 65535n))) {
          return errs;
        } else {
          return cons(("invalid svc/brk imm at #" + String(idx)), errs);
        }
      }
      case sym("v-add"):
      case sym("v-mul"):
      case sym("v-mla"):
      case sym("v-cmeq"):
      case sym("v-fadd"):
      case sym("v-fmul"):
      case sym("v-fmla"):
      case sym("v-fcmeq"):
      case sym("v-orr"):
      {
        if ((al_truthy(xaBeA64ChkVArrP(op, nth(1n, ins))) &&
          al_truthy(xaBeA64ChkReg31P(nth(2n, ins))) &&
          al_truthy(xaBeA64ChkReg31P(nth(3n, ins))) &&
          al_truthy(xaBeA64ChkReg31P(nth(4n, ins))))) {
          return errs;
        } else {
          return cons(("invalid NEON 3-reg operand at #" + String(idx)), errs);
        }
      }
      case sym("v-mov"):
      case sym("v-fcvtl"):
      case sym("v-fcvtl2"):
      case sym("v-sxtl"):
      case sym("v-addp-d"):
      case sym("v-faddp-d"):
      {
        if ((al_truthy(xaBeA64ChkReg31P(nth(1n, ins))) && al_truthy(xaBeA64ChkReg31P(nth(2n, ins))))) {
          return errs;
        } else {
          return cons(("invalid NEON 2-reg operand at #" + String(idx)), errs);
        }
      }
      case sym("v-addv"):
      case sym("v-sminv"):
      case sym("v-smaxv"):
      case sym("v-dup-gpr"):
      {
        if ((al_truthy(xaBeA64ChkVArrP(op, nth(1n, ins))) &&
          al_truthy(xaBeA64ChkReg31P(nth(2n, ins))) &&
          al_truthy(xaBeA64ChkReg31P(nth(3n, ins))))) {
          return errs;
        } else {
          return cons(("invalid NEON arrangement/register operand at #" + String(idx)), errs);
        }
      }
      case sym("v-ushr"):
      case sym("v-usra"):
      {
        if ((al_truthy(xaBeA64ChkVArrP(op, nth(1n, ins))) &&
          al_truthy(xaBeA64ChkReg31P(nth(2n, ins))) &&
          al_truthy(xaBeA64ChkReg31P(nth(3n, ins))) &&
          al_truthy(xaBeA64ChkFxP(nth(4n, ins))) &&
          (nth(4n, ins) >= 1n) &&
          (nth(4n, ins) <= xaBeA64VArrEbits(nth(1n, ins))))) {
          return errs;
        } else {
          return cons(("invalid NEON shift operand at #" + String(idx)), errs);
        }
      }
      case sym("v-dup-elt"):
      {
        if ((al_truthy(xaBeA64ChkVArrP(op, nth(1n, ins))) &&
          al_truthy(xaBeA64ChkReg31P(nth(2n, ins))) &&
          al_truthy(xaBeA64ChkReg31P(nth(3n, ins))) &&
          al_truthy(xaBeA64ChkVLaneP(xaBeA64VArrEbits(nth(1n, ins)), nth(4n, ins))))) {
          return errs;
        } else {
          return cons(("invalid NEON dup-element operand at #" + String(idx)), errs);
        }
      }
      case sym("v-dup-s"):
      case sym("v-dup-d"):
      case sym("v-umov-b"):
      case sym("v-umov-h"):
      case sym("v-umov-s"):
      case sym("v-umov-d"):
      case sym("v-smov-b"):
      case sym("v-smov-h"):
      case sym("v-smov-s"):
      {
        if ((al_truthy(xaBeA64ChkReg31P(nth(1n, ins))) &&
          al_truthy(xaBeA64ChkReg31P(nth(2n, ins))) &&
          al_truthy(xaBeA64ChkVLaneP((() => {
            switch (op) {
              case sym("v-umov-b"):
              case sym("v-smov-b"):
              {
                return 8n;
              }
              case sym("v-umov-h"):
              case sym("v-smov-h"):
              {
                return 16n;
              }
              case sym("v-dup-s"):
              case sym("v-umov-s"):
              case sym("v-smov-s"):
              {
                return 32n;
              }
              default:
              {
                return 64n;
              }
            }
          })(), nth(3n, ins))))) {
          return errs;
        } else {
          return cons(("invalid NEON lane-move operand at #" + String(idx)), errs);
        }
      }
      case sym("v-movi0"):
      {
        if (al_truthy(xaBeA64ChkReg31P(nth(1n, ins)))) {
          return errs;
        } else {
          return cons(("invalid NEON movi operand at #" + String(idx)), errs);
        }
      }
      default:
      {
        return cons(("unknown A64 mnemonic at #" + String(idx) + ": " + String(op)), errs);
      }
    }
  }
}

/**
 * Whether `arr` is a NEON arrangement symbol the vector mnemonic `op` accepts (the encodable forms of
 * xa-be-a64-inst-word: FP ops s2/s4/d2, MUL/MLA no d2, across-lanes no s2/d2, ORR b8/b16).
 */
export function xaBeA64ChkVArrP(op: unknown, arr: unknown): unknown {
  switch (op) {
    case sym("v-fadd"):
    case sym("v-fmul"):
    case sym("v-fmla"):
    case sym("v-fcmeq"):
    {
      return (al_eq(arr, sym("s2")) || (al_eq(arr, sym("s4")) || al_eq(arr, sym("d2"))));
    }
    case sym("v-mul"):
    case sym("v-mla"):
    {
      return (
        al_eq(arr, sym("b8")) ||
        (
          al_eq(arr, sym("b16")) ||
          (
            al_eq(arr, sym("h4")) ||
            (al_eq(arr, sym("h8")) || (al_eq(arr, sym("s2")) || al_eq(arr, sym("s4"))))
          )
        )
      );
    }
    case sym("v-addv"):
    case sym("v-sminv"):
    case sym("v-smaxv"):
    {
      return (
        al_eq(arr, sym("b8")) ||
        (
          al_eq(arr, sym("b16")) ||
          (al_eq(arr, sym("h4")) || (al_eq(arr, sym("h8")) || al_eq(arr, sym("s4"))))
        )
      );
    }
    case sym("v-orr"):
    {
      return (al_eq(arr, sym("b8")) || al_eq(arr, sym("b16")));
    }
    default:
    {
      return (
        al_eq(arr, sym("b8")) ||
        (
          al_eq(arr, sym("b16")) ||
          (
            al_eq(arr, sym("h4")) ||
            (
              al_eq(arr, sym("h8")) ||
              (al_eq(arr, sym("s2")) || (al_eq(arr, sym("s4")) || al_eq(arr, sym("d2"))))
            )
          )
        )
      );
    }
  }
}

/**
 * Whether `idx` is a valid lane index of a 128-bit register for `ebits`-wide elements (compared directly against
 * the last lane, so no product can wrap).
 */
export function xaBeA64ChkVLaneP(ebits: unknown, idx: unknown): unknown {
  return (
    al_truthy(xaBeA64ChkFxP(idx))
      ? (
        al_bool((idx >= 0n)) &&
        al_bool((idx <= (() => {
          switch (ebits) {
            case 8n:
            {
              return 15n;
            }
            case 16n:
            {
              return 7n;
            }
            case 32n:
            {
              return 3n;
            }
            case 64n:
            {
              return 1n;
            }
            default:
            {
              return -1n;
            }
          }
        })()))
      )
      : null
  );
}

/** Detect negative `[x29 - k]` frame accesses or `sub x29` instructions (illegal in frameless leaves). */
export function xaBeA64ChkNegFpP(ins: unknown): unknown {
  if ((!pairp(ins))) {
    return null;
  } else {
    const op = head(ins);
    return al_or(
      (
        (al_eq(op, sym("ldur-x")) ||
          al_eq(op, sym("stur-x")) ||
          al_eq(op, sym("ldur-w")) ||
          al_eq(op, sym("stur-w")) ||
          al_eq(op, sym("ldursw-x")) ||
          al_eq(op, sym("ldur-h")) ||
          al_eq(op, sym("stur-h")) ||
          al_eq(op, sym("ldursh-x")) ||
          al_eq(op, sym("ldur-b")) ||
          al_eq(op, sym("stur-b")) ||
          al_eq(op, sym("ldursb-x")) ||
          al_eq(op, sym("ldur-d")) ||
          al_eq(op, sym("stur-d")) ||
          al_eq(op, sym("ldur-s")) ||
          al_eq(op, sym("stur-s")) ||
          al_eq(op, sym("ldur-q")) ||
          al_eq(op, sym("stur-q")))
          ? (
            al_equal(nth(2n, ins), 29n)
              ? (al_truthy(xaBeA64ChkFxP(nth(3n, ins))) ? al_bool((nth(3n, ins) < 0n)) : null)
              : null
          )
          : null
      ),
      () => ((al_eq(op, sym("sub-i")) || al_eq(op, sym("sub-i12"))) && al_equal(nth(2n, ins), 29n))
    );
  }
}

/** Scan an emitted AArch64 IR list for negative `x29` frame accesses to trigger 2-pass frameless retry. */
export function xaBeA64IrUsesNegFpP(ir: unknown): unknown {
  if ((ir === null)) {
    return null;
  } else if (al_truthy(xaBeA64ChkNegFpP(head(ir)))) {
    return true;
  } else {
    return xaBeA64IrUsesNegFpP(tail(ir));
  }
}

/** Track constant `movz`/`movk` values loaded into `x16` so the checker can verify the `[x29 - 8]` GC slot count. */
export function xaBeA64ChkUpdateX16(ins: unknown, curX16: unknown): unknown {
  const op = (pairp(ins) ? head(ins) : null);
  if ((al_eq(op, sym("movz")) &&
    al_equal(nth(1n, ins), 16n) &&
    numberp(nth(2n, ins)) &&
    (!(f64p(nth(2n, ins)))) &&
    numberp(nth(3n, ins)) &&
    (!(f64p(nth(3n, ins)))))) {
    return (nth(2n, ins) * (() => {
      switch (nth(3n, ins)) {
        case 0n:
        {
          return 1n;
        }
        case 1n:
        {
          return 65536n;
        }
        case 2n:
        {
          return 4294967296n;
        }
        default:
        {
          return 281474976710656n;
        }
      }
    })());
  } else if ((al_eq(op, sym("movk")) &&
    al_equal(nth(1n, ins), 16n) &&
    numberp(curX16) &&
    (!f64p(curX16)) &&
    numberp(nth(2n, ins)) &&
    (!(f64p(nth(2n, ins)))) &&
    numberp(nth(3n, ins)) &&
    (!(f64p(nth(3n, ins)))))) {
    return (curX16 + (nth(2n, ins) * (() => {
      switch (nth(3n, ins)) {
        case 0n:
        {
          return 1n;
        }
        case 1n:
        {
          return 65536n;
        }
        case 2n:
        {
          return 4294967296n;
        }
        default:
        {
          return 281474976710656n;
        }
      }
    })()));
  } else if ((al_eq(op, sym("movn")) && al_equal(nth(1n, ins), 16n))) {
    return -1n;
  } else if (((al_eq(op, sym("mov-rr")) ||
      al_eq(op, sym("ldr-x")) ||
      al_eq(op, sym("ldur-x")) ||
      al_eq(op, sym("add-i")) ||
      al_eq(op, sym("sub-i")) ||
      al_eq(op, sym("add-r")) ||
      al_eq(op, sym("sub-r")) ||
      al_eq(op, sym("adr-lbl"))) &&
    al_equal(nth(1n, ins), 16n))) {
    return null;
  } else {
    return curX16;
  }
}

/**
 * Single-pass IR scanner verifying instruction legality, `[x28+504]` stack guard, `stp`/`mov x29, sp` order,
 * counted `[x29-8]` header value, negative-fp accesses, and local label definitions/references.
 */
export function xaBeA64ChkScanLoop(xs: unknown, idx: unknown, hasGuard: unknown, hasStp: unknown, hasMovfp: unknown, x16Val: unknown, nHdr: unknown, usesNegFp: unknown, definedLbls: unknown, refLbls: unknown, errs: unknown): unknown {
  if ((xs === null)) {
    return [hasGuard, hasStp, hasMovfp, nHdr, definedLbls, refLbls, errs, usesNegFp];
  } else {
    const ins = head(xs);
    const op = (pairp(ins) ? head(ins) : null);
    const e1 = xaBeA64ChkOneInst(ins, idx, errs);
    const hg1 = (
      al_truthy(hasGuard)
        ? hasGuard
        : (
          pairp(tail(xs)) &&
          (
            pairp(tail(tail(xs))) &&
            (
              al_equal(ins, [sym("ldr-x"), 16n, 28n, 504n]) &&
              (
                al_equal(head(tail(xs)), [sym("cmp-sp"), 31n, 16n]) &&
                al_equal(head(tail(tail(xs))), [sym("bcond"), "ls", "rt_sb_stack_err"])
              )
            )
          )
        )
    );
    const hstp = (al_truthy(hasStp) ? hasStp : al_equal(ins, [sym("stp-pre"), 29n, 30n, 31n, -2n]));
    const hmfp = (
      al_truthy(hasMovfp)
        ? hasMovfp
        : (al_truthy(hasStp) ? al_equal(ins, [sym("mov-rr"), 29n, 31n]) : null)
    );
    const unfp = (al_truthy(usesNegFp) ? usesNegFp : xaBeA64ChkNegFpP(ins));
    const nx16 = xaBeA64ChkUpdateX16(ins, x16Val);
    const n1 = (
      ((nHdr === null) && al_equal(ins, [sym("stur-x"), 16n, 29n, -8n]) && numberp(x16Val))
        ? x16Val
        : nHdr
    );
    const dl1 = (al_eq(op, sym("lbl")) ? mapPut(definedLbls, nth(1n, ins), true) : definedLbls);
    const rl1 = ((al_eq(op, sym("b")) || al_eq(op, sym("bl"))) ? cons(nth(1n, ins), refLbls) : ((al_eq(op, sym("bcond")) || al_eq(op, sym("cbz")) || al_eq(op, sym("cbnz"))) ? cons(nth(2n, ins), refLbls) : ((al_eq(op, sym("tbz")) || al_eq(op, sym("tbnz"))) ? cons(nth(3n, ins), refLbls) : refLbls)));
    return xaBeA64ChkScanLoop(tail(xs), al_wrap((idx + 1n)), hg1, hstp, hmfp, nx16, n1, unfp, dl1, rl1, e1);
  }
}

/** Verify that every numeric or `.La_*` local branch target referenced in the IR is defined. */
export function xaBeA64ChkLocalRefs(refs: unknown, definedLbls: unknown, errs: unknown): unknown {
  if ((refs === null)) {
    return errs;
  } else {
    const lbl = head(refs);
    if (((numberp(lbl) || (stringp(lbl) && (al_len(lbl) >= 4n) && al_equal(al_sub(lbl, 0n, 4n), ".La_"))) &&
      (!definedLbls.has(lbl)))) {
      return xaBeA64ChkLocalRefs(tail(refs), definedLbls, cons(("undefined local A64 label: " + String(lbl)), errs));
    } else {
      return xaBeA64ChkLocalRefs(tail(refs), definedLbls, errs);
    }
  }
}

/** Run post-emission structural verification on a compiled AArch64 IR function. */
export function xaBeA64CheckIrOpts(a64IrList: unknown, countedP: unknown, nGcSlots: unknown, noguardP: unknown): unknown {
  if (((a64IrList === null) ||
    (!pairp(head(a64IrList))) ||
    (!(al_eq(head(head(a64IrList)), sym("lbl")))))) {
    return cons(null, ["a64-ir-list must start with (lbl fn-lbl)"]);
  } else {
    const sr = xaBeA64ChkScanLoop(a64IrList, 0n, null, null, null, null, null, null, new Map(), null, null);
    const hasGuard = nth(0n, sr);
    const hasStp = nth(1n, sr);
    const hasMovfp = nth(2n, sr);
    const nHdr = nth(3n, sr);
    const defLbls = nth(4n, sr);
    const refLbls = nth(5n, sr);
    const e0 = nth(6n, sr);
    const usesNegFp = nth(7n, sr);
    const e1 = (
      (al_truthy(noguardP) || al_truthy(hasGuard))
        ? e0
        : cons("missing entry stack guard ([x28 + 504])", e0)
    );
    const e1b = (
      (al_truthy(usesNegFp) && (!(al_truthy(hasStp) && al_truthy(hasMovfp))))
        ? cons("frameless function accesses negative [x29 - k] frame offset", e1)
        : e1
    );
    const e2 = (
      al_truthy(countedP)
        ? ((!(al_truthy(hasStp) && al_truthy(hasMovfp))) ? cons("counted frame missing stp x29,x30,[sp,#-16]!; mov x29,sp", e1b) : (((nHdr === null) || (nHdr < nGcSlots)) ? cons("counted frame [x29-8] header missing or smaller than n-gc-slots", e1b) : e1b))
        : e1b
    );
    const e3 = xaBeA64ChkLocalRefs(refLbls, defLbls, e2);
    const finalErrs = reverse(e3);
    return cons(al_bool((finalErrs === null)), finalErrs);
  }
}

/** Run post-emission AArch64 IR verification with stack-guard checking enabled. */
export function xaBeA64CheckIr(a64IrList: unknown, countedP: unknown, nGcSlots: unknown): unknown {
  return xaBeA64CheckIrOpts(a64IrList, countedP, nGcSlots, null);
}

/** Emit prologue, entry parameter setup, and lowered hot+cold blocks into one AArch64 IR list. */
export function xaBeA64BlkHasFpGetP(insts: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else if (al_truthy((() => {
    const op = xaAirInstOp(xaAirVInstAt(insts, i));
    return (al_eq(op, sym("l.fp.get")) || al_equal(op, "l.fp.get"));
  })())) {
    return true;
  } else {
    return xaBeA64BlkHasFpGetP(insts, al_wrap((i + 1n)), n);
  }
}

export function xaBeA64FnHasJtblOrFpP(blks: unknown, i: unknown, n: unknown, hasSw: unknown, hasFp: unknown): unknown {
  if ((i >= n)) {
    return cons(hasSw, hasFp);
  } else {
    const blk = xaAirVBlkAt(blks, i);
    const tm = xaAirBlkTerm(blk);
    const sw1 = (
      al_truthy(hasSw)
        ? hasSw
        : (al_bool((!(tm === null))) && al_equal(String(xaAirTermOp(tm)), "switch"))
    );
    const insts = xaAirBlkInsts(blk);
    const fp1 = (al_truthy(hasFp) ? hasFp : xaBeA64BlkHasFpGetP(insts, 0n, xaAirVNinsts(insts)));
    return xaBeA64FnHasJtblOrFpP(blks, al_wrap((i + 1n)), n, sw1, fp1);
  }
}

export function xaBeA64InsFpBelowP(ins: unknown, limit: unknown): unknown {
  if ((!pairp(ins))) {
    return null;
  } else {
    const op = head(ins);
    if ((al_eq(op, sym("ldur-x")) ||
      al_eq(op, sym("stur-x")) ||
      al_eq(op, sym("ldur-w")) ||
      al_eq(op, sym("stur-w")) ||
      al_eq(op, sym("ldursw-x")) ||
      al_eq(op, sym("ldur-h")) ||
      al_eq(op, sym("stur-h")) ||
      al_eq(op, sym("ldursh-x")) ||
      al_eq(op, sym("ldur-b")) ||
      al_eq(op, sym("stur-b")) ||
      al_eq(op, sym("ldursb-x")) ||
      al_eq(op, sym("ldur-d")) ||
      al_eq(op, sym("stur-d")) ||
      al_eq(op, sym("ldur-s")) ||
      al_eq(op, sym("stur-s")) ||
      al_eq(op, sym("ldur-q")) ||
      al_eq(op, sym("stur-q")))) {
      return (
        al_equal(nth(2n, ins), 29n)
          ? (al_truthy(xaBeA64ChkFxP(nth(3n, ins))) ? al_bool((nth(3n, ins) < limit)) : null)
          : null
      );
    } else if ((al_eq(op, sym("stp-off")) || al_eq(op, sym("ldp-off")))) {
      return (
        al_equal(nth(3n, ins), 29n)
          ? (
            al_truthy(xaBeA64ChkFxP(nth(4n, ins)))
              ? al_bool((al_wrap((nth(4n, ins) * 8n)) < limit))
              : null
          )
          : null
      );
    } else if (al_eq(op, sym("sub-i"))) {
      return (
        al_equal(nth(2n, ins), 29n)
          ? (
            al_truthy(xaBeA64ChkFxP(nth(3n, ins)))
              ? al_bool((al_wrap((0n - nth(3n, ins))) < limit))
              : null
          )
          : null
      );
    } else if ((al_eq(op, sym("sub-i12")) || al_eq(op, sym("sub-r")) || al_eq(op, sym("add-r")))) {
      return al_equal(nth(2n, ins), 29n);
    } else {
      return null;
    }
  }
}

export function xaBeA64IrUsesFpBelowP(ir: unknown, limit: unknown): unknown {
  if ((ir === null)) {
    return null;
  } else if (al_truthy(xaBeA64InsFpBelowP(head(ir), limit))) {
    return true;
  } else {
    return xaBeA64IrUsesFpBelowP(tail(ir), limit);
  }
}

export function xaBeA64PatchPrologueSubSp(xs: unknown, oldTot: unknown, newTot: unknown, seenFp: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const ins = head(xs);
    const op = head(ins);
    if ((al_truthy(seenFp) &&
      al_eq(op, sym("sub-i")) &&
      al_equal(nth(1n, ins), 31n) &&
      al_equal(nth(2n, ins), 31n) &&
      al_equal(nth(3n, ins), oldTot))) {
      if ((newTot > 0n)) {
        return xaRevPrepend(acc, cons([sym("sub-i"), 31n, 31n, newTot], tail(xs)));
      } else {
        return xaRevPrepend(acc, tail(xs));
      }
    } else if ((al_truthy(seenFp) && al_eq(op, sym("lbl")))) {
      return xaRevPrepend(acc, xs);
    } else {
      return xaBeA64PatchPrologueSubSp(tail(xs), oldTot, newTot, (
        al_truthy(seenFp)
          ? seenFp
          : (al_eq(op, sym("mov-rr")) && (al_equal(nth(1n, ins), 29n) && al_equal(nth(2n, ins), 31n)))
      ), cons(ins, acc));
    }
  }
}

export function xaBeA64TrimFrame(irList: unknown, fr: unknown): unknown {
  const posProf = xaBeA64FrPosAfterProf(fr);
  const oldTot = xaBeA64FrTotBelow(fr);
  if ((al_truthy(xaBeA64FrFramelessP(fr)) ||
    (xaBeA64FrAllocaBase(fr) < 0n) ||
    (posProf === null) ||
    (oldTot > 4095n))) {
    return irList;
  } else {
    const newTot = xaBeA64AlignUp(posProf, 16n);
    if (((newTot >= 16n) &&
      (newTot < oldTot) &&
      (!(al_truthy(xaBeA64IrUsesFpBelowP(irList, al_wrap((0n - posProf)))))))) {
      return xaBeA64PatchPrologueSubSp(irList, oldTot, newTot, null, null);
    } else {
      return irList;
    }
  }
}

export function xaBeA64EmitFnBodyEx(airLFn: unknown, raRes: unknown, locMap: unknown, vmap: unknown, fr: unknown, target: unknown, cloSelfVids: unknown, fnLblMap: unknown, dataMap: unknown, blkLblMap: unknown, bmap: unknown, useCntM: unknown, bjoinM: unknown, emitOrd: unknown, cmod1: unknown): unknown {
  const fname = xaAirFnName(airLFn);
  const fnLbl = xaBeA64FnLbl(fname, fnLblMap);
  const fattrs = xaAirFnAttrs(airLFn);
  const noguardP = xaAirVHasAttrP(fattrs, "noguard");
  const entryAliases = xaBeA64FnEntryAliases(fattrs, null);
  const ctx = [fnLblMap, dataMap, locMap, vmap, fr, raRes, blkLblMap, bmap, useCntM, bjoinM];
  const st0 = [null, null, cmod1];
  const st1 = xaBeA64EmitPrologueOpts(fnLbl, entryAliases, noguardP, fr, st0);
  const st2 = xaBeA64EmitEntryParams(airLFn, raRes, locMap, vmap, fr, target, cloSelfVids, st1);
  const st3 = xaBeA64LowerBlksLoop(emitOrd, airLFn, ctx, st2);
  const irList = xaAppendFast(reverse(nth(0n, st3)), reverse(nth(1n, st3)));
  return cons(irList, nth(2n, st3));
}

export function xaBeA64EmitFnBody(airLFn: unknown, raRes: unknown, locMap: unknown, vmap: unknown, fr: unknown, target: unknown, cloSelfVids: unknown, fnLblMap: unknown, dataMap: unknown, blkLblMap: unknown, bmap: unknown, useCntM: unknown, emitOrd: unknown, cmod1: unknown): unknown {
  return xaBeA64EmitFnBodyEx(airLFn, raRes, locMap, vmap, fr, target, cloSelfVids, fnLblMap, dataMap, blkLblMap, bmap, useCntM, null, emitOrd, cmod1);
}

/**
 * Compile one AIR-L function to peephole-optimized AArch64 IR using a prebuilt RA target: MIR build,
 * full or fast RA, optimistic frameless emission with automatic framed retry, and optional IR check.
 */
export function xaBeA64CompileFnWithTgt(airLFn: unknown, fnLblMap: unknown, dataMap: unknown, cmod: unknown, fastRaP: unknown, checkP: unknown, target: unknown): unknown {
  const mirRes = xaBeA64BuildMir(airLFn, target);
  const mfn = nth(0n, mirRes);
  const vmap = nth(1n, mirRes);
  const bmap = nth(3n, mirRes);
  const cloSelfVids = nth(4n, mirRes);
  const raRes = (
    al_truthy(fastRaP)
      ? xaAirRaAllocateFastOpts(mfn, target, checkP)
      : xaAirRaAllocateOpts(mfn, target, checkP)
  );
  const raChk = (al_truthy(checkP) ? xaAirRaCheckResult(mfn, target, raRes) : [true, null]);
  if ((nth(0n, raChk) === null)) {
    return xaAirErr(("Post-RA check failed in " + (xaAirFnName(airLFn) + (": " + xaBeA64JoinErrs(nth(1n, raChk))))));
  } else {
    const fname = xaAirFnName(airLFn);
    const noguardP = xaAirVHasAttrP(xaAirFnAttrs(airLFn), "noguard");
    const blks = xaAirFnBlocks(airLFn);
    const nblks = xaAirVNblks(blks);
    const blRes = xaBeA64AllocBlkLbls(0n, nblks, new Map(), cmod);
    const blkLblMap = head(blRes);
    const cmod1 = tail(blRes);
    const locMap = xaAirRaResLocMap(raRes);
    const useCntM = xaBeA64CountFnUsesBlks(blks, 0n, nblks, new Map());
    const bjoinM = xaBeA64BuildBoolJoins(blks, 0n, nblks, useCntM, new Map());
    const emitOrd0 = xaBeA64PartitionColdOrderEx(xaAirRaResOrder(raRes), blks, bjoinM, null, null);
    const emitOrd = head(xaAirOptLoopLayout(emitOrd0, blks, bmap, null, null));
    const fr0 = xaBeA64BuildFrameOpts(airLFn, mfn, raRes, nth(2n, mirRes), null);
    const em0 = xaBeA64EmitFnBodyEx(airLFn, raRes, locMap, vmap, fr0, target, cloSelfVids, fnLblMap, dataMap, blkLblMap, bmap, useCntM, bjoinM, emitOrd, cmod1);
    const needRetry = (al_truthy(xaBeA64FrFramelessP(fr0)) ? xaBeA64IrUsesNegFpP(head(em0)) : null);
    const fr = (al_truthy(needRetry) ? xaBeA64BuildFrameOpts(airLFn, mfn, raRes, nth(2n, mirRes), true) : fr0);
    const em = (
      al_truthy(needRetry)
        ? xaBeA64EmitFnBodyEx(airLFn, raRes, locMap, vmap, fr, target, cloSelfVids, fnLblMap, dataMap, blkLblMap, bmap, useCntM, bjoinM, emitOrd, cmod1)
        : em0
    );
    const sf = xaBeA64FnHasJtblOrFpP(blks, 0n, nblks, null, null);
    const safeSlotMin = (al_truthy(tail(sf)) ? 0n : ((xaBeA64FrAllocaBase(fr) < 0n) ? xaBeA64FrTmp3(fr) : -1000000000n));
    const irPeep = xaBeA64PeepholeEx(head(em), safeSlotMin, head(sf));
    const irList = xaBeA64TrimFrame(irPeep, fr);
    const newCmod = tail(em);
    const nVregs = al_len(xaAirRaMfnVregs(mfn));
    const nGcSlots = xaBeA64FrNTot(fr);
    const totBytes = xaBeA64FrTotBelow(fr);
    const chk = (
      al_truthy(checkP)
        ? xaBeA64CheckIrOpts(irList, xaBeA64FrCountedP(fr), nGcSlots, noguardP)
        : cons(true, null)
    );
    if ((head(chk) === null)) {
      return xaAirErr(("Post-emission A64 IR check failed in " + (fname + (": " + xaBeA64JoinErrs(tail(chk))))));
    } else {
      return xaAirOk([irList, newCmod, [nVregs, nGcSlots, totBytes, xaAirRaResMode(raRes)]]);
    }
  }
}

/** Compile one AIR-L function to peephole-optimized AArch64 IR using a fresh AArch64 RA target. */
export function xaBeA64CompileFnOpts(airLFn: unknown, fnLblMap: unknown, dataMap: unknown, cmod: unknown, fastRaP: unknown, checkP: unknown): unknown {
  return xaBeA64CompileFnWithTgt(airLFn, fnLblMap, dataMap, cmod, fastRaP, checkP, xaAirRaTargetA64());
}

/** Compile one AIR-L function to AArch64 IR with post-RA and post-emission checks enabled. */
export function xaBeA64CompileFn(airLFn: unknown, fnLblMap: unknown, dataMap: unknown, cmod: unknown, fastRaP: unknown): unknown {
  return xaBeA64CompileFnOpts(airLFn, fnLblMap, dataMap, cmod, fastRaP, true);
}

/** Build a lookup map from AIR module `(data name kind payload)` declarations. */
export function xaBeA64BuildDataMapLoop(entries: unknown, dm: unknown): unknown {
  if ((entries === null)) {
    return dm;
  } else {
    const d = head(entries);
    return xaBeA64BuildDataMapLoop(tail(entries), mapPut(dm, String(nth(0n, d)), [String(nth(1n, d)), nth(2n, d)]));
  }
}

/** Compile a list of AIR-L functions sequentially with a hoisted RA target while threading `cmod`. */
export function xaBeA64CompileModLoopWithTgt(funcs: unknown, fnLblMap: unknown, dataMap: unknown, cmod: unknown, fastRaP: unknown, checkP: unknown, target: unknown, acc: unknown): unknown {
  if ((funcs === null)) {
    return xaAirOk([reverse(acc), cmod]);
  } else {
    const res = xaBeA64CompileFnWithTgt(head(funcs), fnLblMap, dataMap, cmod, fastRaP, checkP, target);
    if (al_truthy(xaAirErrP(res))) {
      return res;
    } else {
      const payload = tail(res);
      const fnIr = nth(0n, payload);
      const cmod1 = nth(1n, payload);
      return xaBeA64CompileModLoopWithTgt(tail(funcs), fnLblMap, dataMap, cmod1, fastRaP, checkP, target, cons(fnIr, acc));
    }
  }
}

/** Compile a list of AIR-L functions sequentially while hoisting the AArch64 RA target once. */
export function xaBeA64CompileModLoopOpts(funcs: unknown, fnLblMap: unknown, dataMap: unknown, cmod: unknown, fastRaP: unknown, checkP: unknown, acc: unknown): unknown {
  return xaBeA64CompileModLoopWithTgt(funcs, fnLblMap, dataMap, cmod, fastRaP, checkP, xaAirRaTargetA64(), acc);
}

/** Compile a module's functions sequentially with post-RA and post-emission checks enabled. */
export function xaBeA64CompileModLoop(funcs: unknown, fnLblMap: unknown, dataMap: unknown, cmod: unknown, fastRaP: unknown, acc: unknown): unknown {
  return xaBeA64CompileModLoopOpts(funcs, fnLblMap, dataMap, cmod, fastRaP, true, acc);
}

/** Fork a clean per-worker `cmod` with a disjoint label-id base and empty local intern logs for parallel compilation. */
export function xaBeA64CmodChunkInit(mod: unknown, baseId: unknown): unknown {
  const v = tail(tail(tail(mod)));
  const nv = mapPut(mapPut(mapPut(mapPut(mapPut(mapPut(v, 5n, null), 7n, null), 9n, null), 11n, null), 12n, null), 13n, null);
  return cons(null, cons(null, cons(baseId, nv)));
}

/** Write merged symbol/string/bigint/quote/data intern tables and advanced id counter back into `cmod`. */
export function xaBeA64CmodMergeFinal(mod: unknown, newId: unknown, syms: unknown, symord: unknown, strs: unknown, strord: unknown, bigs: unknown, bigord: unknown, quos: unknown, data: unknown): unknown {
  const v = tail(tail(tail(mod)));
  const v1 = mapPut(mapPut(mapPut(mapPut(v, 6n, syms), 7n, symord), 8n, strs), 9n, strord);
  const v2 = mapPut(mapPut(mapPut(mapPut(v1, 10n, bigs), 11n, bigord), 12n, quos), 13n, data);
  return cons(null, cons(null, cons(newId, mapPut(v2, 5n, null))));
}

/** Split the first `k` items off a work list to partition functions across parallel compiler workers. */
export function xaBeA64ParTakeDrop(xs: unknown, k: unknown, acc: unknown): unknown {
  if (((k <= 0n) || (xs === null))) {
    return cons(reverse(acc), xs);
  } else {
    return xaBeA64ParTakeDrop(tail(xs), (k - 1n), cons(head(xs), acc));
  }
}

/** Merge a worker's newly interned symbol, string, or bigint entries into the master lookup map. */
export function xaBeA64ParMergeIntern(ord: unknown, tbl: unknown): unknown {
  if ((ord === null)) {
    return tbl;
  } else {
    const it = head(ord);
    const t0 = ((tbl === null) ? new Map() : tbl);
    if ((!t0.has(tail(it)))) {
      return xaBeA64ParMergeIntern(tail(ord), mapPut(t0, tail(it), head(it)));
    } else {
      return xaBeA64ParMergeIntern(tail(ord), t0);
    }
  }
}

/** Partition a function list into `nworkers` balanced worker tasks with disjoint `cmod` id ranges. */
export function xaBeA64ParSplitTasks(funcs: unknown, k: unknown, nworkers: unknown, q: unknown, r: unknown, id0: unknown, idStep: unknown, cmod: unknown, fnLblMap: unknown, dataMap: unknown, fastRaP: unknown, checkP: unknown, acc: unknown): unknown {
  if ((k >= nworkers)) {
    return xaAirListToVec(reverse(acc));
  } else {
    const ck = (q + ((k < r) ? 1n : 0n));
    const pr = xaBeA64ParTakeDrop(funcs, ck, null);
    const task = [(id0 + ((k + 1n) * idStep)), head(pr), cmod, fnLblMap, dataMap, fastRaP, checkP];
    return xaBeA64ParSplitTasks(tail(pr), (k + 1n), nworkers, q, r, id0, idStep, cmod, fnLblMap, dataMap, fastRaP, checkP, cons(task, acc));
  }
}

/** Worker entry point compiling one chunk of AIR-L functions to AArch64 IR lists. */
export function xaBeA64ParCompileChunk(task: unknown): unknown {
  const baseId = nth(0n, task);
  const chunkFuncs = nth(1n, task);
  const cmod = nth(2n, task);
  const fnLblMap = nth(3n, task);
  const dataMap = nth(4n, task);
  const fastRaP = nth(5n, task);
  const checkP = nth(6n, task);
  const m0 = xaBeA64CmodChunkInit(cmod, baseId);
  return xaBeA64CompileModLoopOpts(chunkFuncs, fnLblMap, dataMap, m0, fastRaP, checkP, null);
}

/** Merge parallel worker IR lists and intern tables back into deterministic order. */
export function xaBeA64ParMergeRes(resVec: unknown, idx: unknown, nchunks: unknown, cmod: unknown, newId: unknown, irsRev: unknown, syms: unknown, symord: unknown, strs: unknown, strord: unknown, bigs: unknown, bigord: unknown, quos: unknown, data: unknown): unknown {
  if ((idx >= nchunks)) {
    return xaAirOk(
      [
        reverse(irsRev),
        xaBeA64CmodMergeFinal(cmod, newId, syms, symord, strs, strord, bigs, bigord, quos, data)
      ]
    );
  } else {
    const cr = al_at(resVec, idx);
    if (al_truthy(xaAirErrP(cr))) {
      return cr;
    } else {
      const pl = tail(cr);
      const cirs = nth(0n, pl);
      const cm = nth(1n, pl);
      const csymord = xaCmodXcmsymord(cm);
      const cstrord = xaCmodXcmstrord(cm);
      const cbigord = xaCmodXcmbigord(cm);
      const cquos = xaCmodXcmquos(cm);
      const cdata = xaCmodXcmdata(cm);
      return xaBeA64ParMergeRes(resVec, al_wrap((idx + 1n)), nchunks, cmod, newId, xaRevPrepend(cirs, irsRev), xaBeA64ParMergeIntern(csymord, syms), xaAppendFast(csymord, symord), xaBeA64ParMergeIntern(cstrord, strs), xaAppendFast(cstrord, strord), xaBeA64ParMergeIntern(cbigord, bigs), xaAppendFast(cbigord, bigord), xaAppendFast(cquos, quos), xaAppendFast(cdata, data));
    }
  }
}

/** Compile an AIR-L function list using 8 parallel `pmap-vec` workers when `nfuncs >= 32`, else sequentially. */
export function xaBeA64CompileModPar(funcs: unknown, fnLblMap: unknown, dataMap: unknown, cmod: unknown, fastRaP: unknown, checkP: unknown): unknown {
  const nfuncs = xaListLen(funcs);
  if ((nfuncs < 32n)) {
    return xaBeA64CompileModLoopOpts(funcs, fnLblMap, dataMap, cmod, fastRaP, checkP, null);
  } else {
    const nworkers = 8n;
    const q = al_div(nfuncs, nworkers);
    const r = al_mod(nfuncs, nworkers);
    const id0 = xaCmodXcmid(cmod);
    const idStep = 10000000n;
    const tasks = xaBeA64ParSplitTasks(funcs, 0n, nworkers, q, r, id0, idStep, cmod, fnLblMap, dataMap, fastRaP, checkP, null);
    const resVec = pmapVec(xaBeA64ParCompileChunk, tasks);
    const newId = (id0 + ((nworkers + 1n) * idStep));
    return xaBeA64ParMergeRes(resVec, 0n, nworkers, cmod, newId, null, xaCmodXcmsyms(cmod), xaCmodXcmsymord(cmod), xaCmodXcmstrs(cmod), xaCmodXcmstrord(cmod), xaCmodXcmbigs(cmod), xaCmodXcmbigord(cmod), xaCmodXcmquos(cmod), xaCmodXcmdata(cmod));
  }
}

/** Compile and immediately stream-assemble functions into one packed `i64-vec` code chunk to bound peak memory. */
export function xaBeA64CompileFnsPackedLoop(funcs: unknown, fnLblMap: unknown, dataMap: unknown, cmod: unknown, fastRaP: unknown, checkP: unknown, target: unknown, sst: unknown): unknown {
  if ((funcs === null)) {
    return xaAirOk([xaBeA64StreamFinishChunk(sst), cmod]);
  } else {
    const res = xaBeA64CompileFnWithTgt(head(funcs), fnLblMap, dataMap, cmod, fastRaP, checkP, target);
    if (al_truthy(xaAirErrP(res))) {
      return res;
    } else {
      const payload = tail(res);
      const fnIr = nth(0n, payload);
      const cmod1 = nth(1n, payload);
      const sst1 = xaBeA64StreamAddFnIr(fnIr, 0n, sst);
      return xaBeA64CompileFnsPackedLoop(tail(funcs), fnLblMap, dataMap, cmod1, fastRaP, checkP, target, sst1);
    }
  }
}

/** Worker entry point compiling and stream-assembling a chunk of functions into a packed code chunk. */
export function xaBeA64ParCompilePackedChunk(task: unknown): unknown {
  const baseId = nth(0n, task);
  const chunkFuncs = nth(1n, task);
  const cmod = nth(2n, task);
  const fnLblMap = nth(3n, task);
  const dataMap = nth(4n, task);
  const fastRaP = nth(5n, task);
  const checkP = nth(6n, task);
  const m0 = xaBeA64CmodChunkInit(cmod, baseId);
  return xaBeA64CompileFnsPackedLoop(chunkFuncs, fnLblMap, dataMap, m0, fastRaP, checkP, xaAirRaTargetA64(), xaBeA64StreamNew(0n, null));
}

/** Merge parallel-assembled packed code chunks and intern tables in deterministic worker order. */
export function xaBeA64ParMergePackedRes(resVec: unknown, idx: unknown, nchunks: unknown, cmod: unknown, newId: unknown, chunksRev: unknown, syms: unknown, symord: unknown, strs: unknown, strord: unknown, bigs: unknown, bigord: unknown, quos: unknown, data: unknown): unknown {
  if ((idx >= nchunks)) {
    return xaAirOk(
      [
        reverse(chunksRev),
        xaBeA64CmodMergeFinal(cmod, newId, syms, symord, strs, strord, bigs, bigord, quos, data)
      ]
    );
  } else {
    const cr = al_at(resVec, idx);
    if (al_truthy(xaAirErrP(cr))) {
      return cr;
    } else {
      const pl = tail(cr);
      const ch = nth(0n, pl);
      const cm = nth(1n, pl);
      const csymord = xaCmodXcmsymord(cm);
      const cstrord = xaCmodXcmstrord(cm);
      const cbigord = xaCmodXcmbigord(cm);
      const cquos = xaCmodXcmquos(cm);
      const cdata = xaCmodXcmdata(cm);
      return xaBeA64ParMergePackedRes(resVec, al_wrap((idx + 1n)), nchunks, cmod, newId, cons(ch, chunksRev), xaBeA64ParMergeIntern(csymord, syms), xaAppendFast(csymord, symord), xaBeA64ParMergeIntern(cstrord, strs), xaAppendFast(cstrord, strord), xaBeA64ParMergeIntern(cbigord, bigs), xaAppendFast(cbigord, bigord), xaAppendFast(cquos, quos), xaAppendFast(cdata, data));
    }
  }
}

/** Compile and stream-assemble a module into packed code chunks using 8 parallel workers for `nfuncs >= 32`. */
export function xaBeA64CompileModPackedPar(funcs: unknown, fnLblMap: unknown, dataMap: unknown, cmod: unknown, fastRaP: unknown, checkP: unknown): unknown {
  const nfuncs = xaListLen(funcs);
  if ((nfuncs < 32n)) {
    const r = xaBeA64CompileFnsPackedLoop(funcs, fnLblMap, dataMap, cmod, fastRaP, checkP, xaAirRaTargetA64(), xaBeA64StreamNew(0n, null));
    if (al_truthy(xaAirErrP(r))) {
      return r;
    } else {
      return xaAirOk([[nth(0n, tail(r))], nth(1n, tail(r))]);
    }
  } else {
    const nworkers = 8n;
    const q = al_div(nfuncs, nworkers);
    const r = al_mod(nfuncs, nworkers);
    const id0 = xaCmodXcmid(cmod);
    const idStep = 10000000n;
    const tasks = xaBeA64ParSplitTasks(funcs, 0n, nworkers, q, r, id0, idStep, cmod, fnLblMap, dataMap, fastRaP, checkP, null);
    const resVec = pmapVec(xaBeA64ParCompilePackedChunk, tasks);
    const newId = (id0 + ((nworkers + 1n) * idStep));
    return xaBeA64ParMergePackedRes(resVec, 0n, nworkers, cmod, newId, null, xaCmodXcmsyms(cmod), xaCmodXcmsymord(cmod), xaCmodXcmstrs(cmod), xaCmodXcmstrord(cmod), xaCmodXcmbigs(cmod), xaCmodXcmbigord(cmod), xaCmodXcmquos(cmod), xaCmodXcmdata(cmod));
  }
}

/**
 * Partition top-level AST definitions into 8 parallel tasks with disjoint label-id and data-id ranges
 * for the fused AST -> AIR-H -> AIR-L -> AArch64 packed pipeline (`prof` rides along for `--profile`).
 */
export function xaBeA64SplitFusedChunksLoop(items: unknown, k: unknown, nworkers: unknown, q: unknown, r: unknown, id0: unknown, cmodp: unknown, fnSigs: unknown, fnLblMap0: unknown, topFn: unknown, prof: unknown, acc: unknown): unknown {
  if ((k >= nworkers)) {
    return xaAirListToVec(reverse(acc));
  } else {
    const ck = (q + ((k < r) ? 1n : 0n));
    const pr = xaBeA64ParTakeDrop(items, ck, null);
    const task = [
      k,
      (id0 + ((k + 1n) * 10000000n)),
      ((k + 1n) * 1000000n),
      head(pr),
      cmodp,
      fnSigs,
      fnLblMap0,
      topFn,
      prof
    ];
    return xaBeA64SplitFusedChunksLoop(tail(pr), (k + 1n), nworkers, q, r, id0, cmodp, fnSigs, fnLblMap0, topFn, prof, cons(task, acc));
  }
}

/** Deduplicate string runtime references incrementally into `(seen . acc)` while streaming fused chunks. */
export function xaBeA64DedupRefsLoop(xs: unknown, seen: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return cons(seen, acc);
  } else {
    const x = head(xs);
    if ((stringp(x) && (!seen.has(x)))) {
      return xaBeA64DedupRefsLoop(tail(xs), mapPut(seen, x, true), cons(x, acc));
    } else {
      return xaBeA64DedupRefsLoop(tail(xs), seen, acc);
    }
  }
}

/**
 * Run per-function AIR-H opt, H2L lowering, AIR-L opt, optional `--profile` fid tagging, incremental ref/bclo/JIT
 * scanning, AArch64 codegen, and streaming assembly in one fused pass without retaining lowered AIR-L functions.
 */
export function xaBeA64ParFusedChunkLoop(hfuncs: unknown, dataKinds: unknown, funs: unknown, topFn: unknown, prof: unknown, fnLblMap: unknown, dataMap: unknown, bcloTbl: unknown, mod: unknown, sst: unknown, target: unknown, jitP: unknown, bcloSeen: unknown, bcloAcc: unknown, rtSeen: unknown, rtAcc: unknown): unknown {
  if ((hfuncs === null)) {
    return [mod, sst, jitP, bcloSeen, bcloAcc, rtAcc];
  } else {
    const afn1 = xaAirOptHFn(head(hfuncs));
    const afn2 = xaAirH2lFnWithData(afn1, dataKinds);
    const afn3 = xaAirOptLFn(afn2);
    const afn4 = ((prof === null) ? afn3 : xaAirAttachProfFidOne(afn3, funs, topFn));
    const blks = xaAirFnBlocks(afn4);
    const nb = xaAirVNblks(blks);
    const fnRefs = (al_truthy(jitP) ? null : xaAirRtShakeScanBlks(blks, 0n, nb, null));
    const br = (
      al_truthy(jitP)
        ? cons(bcloSeen, bcloAcc)
        : xaAirRtCollectBlksBclos(blks, 0n, nb, bcloTbl, bcloSeen, bcloAcc)
    );
    const nbSeen = head(br);
    const nbAcc = tail(br);
    const jit1 = (
      al_truthy(jitP)
        ? jitP
        : al_or(
          xaAirRtJitFnNameP(xaAirFnName(afn4)),
          () => al_or(
            xaAirRtAnyJitRefP(fnRefs),
            () => ((!(al_eq(nbAcc, bcloAcc))) ? xaAirRtAnyJitRefP(nbAcc) : null)
          )
        )
    );
    const rr = (al_truthy(jit1) ? cons(rtSeen, rtAcc) : xaBeA64DedupRefsLoop(fnRefs, rtSeen, rtAcc));
    const res = xaBeA64CompileFnWithTgt(afn4, fnLblMap, dataMap, mod, null, null, target);
    if (al_truthy(xaAirErrP(res))) {
      throw new Error(tail(res));
    } else {
      const payload = tail(res);
      const fnIr = nth(0n, payload);
      const newMod = nth(1n, payload);
      const nsst = xaBeA64StreamAddFnIr(fnIr, 0n, sst);
      return xaBeA64ParFusedChunkLoop(tail(hfuncs), dataKinds, funs, topFn, prof, fnLblMap, dataMap, bcloTbl, xaBeA64CmodResetCode(newMod), nsst, target, jit1, nbSeen, nbAcc, head(rr), tail(rr));
    }
  }
}

/**
 * Worker entry point for large programs (>=64 defs): lowers AST defs through AIR to a packed AArch64 chunk
 * and streams runtime shaker references, builtin closure refs, and JIT usage flags incrementally.
 */
export function xaBeA64ParFusedChunk(task: unknown): unknown {
  const k = nth(0n, task);
  const baseId = nth(1n, task);
  const baseDid = nth(2n, task);
  const chunkDefs = nth(3n, task);
  const cmodp = nth(4n, task);
  const fnSigs = nth(5n, task);
  const fnLblMap0 = nth(6n, task);
  const topFn = nth(7n, task);
  const prof = nth(8n, task);
  const st0 = xaAirLMkSt(fnSigs, new Map(), null, baseDid);
  const st0a = xaAirLStSetOpts(st0, true, null, null, topFn);
  const lr = xaAirLLowerDefsLoop(chunkDefs, st0a, null);
  if (al_truthy(xaAirErrP(lr))) {
    throw new Error(tail(lr));
  } else {
    const hfuncs = head(tail(lr));
    const chunkData = tail(tail(lr));
    const dataMap = xaAirBuildDataMapLoop(chunkData, new Map());
    const dataKinds = xaAirH2lBuildDataKinds(chunkData, new Map());
    const objpfx = ("_c" + (String(k) + "_"));
    const fnLblMap = xaAirRegLiftedLamsPfxLoop(hfuncs, fnLblMap0, objpfx, 0n);
    const m0a = xaBeA64CmodChunkInit(cmodp, baseId);
    const m0 = xaBeA64CmodSetData(m0a, xaAirEmitLamClosLoop(hfuncs, fnLblMap, topFn, fnLblMap0, xaCmodXcmdata(m0a)));
    const bcloTbl = xaAirRtBcloTable();
    const target = xaAirRaTargetA64();
    const res = xaBeA64ParFusedChunkLoop(hfuncs, dataKinds, xaCmodXcmfuns(m0), topFn, prof, fnLblMap, dataMap, bcloTbl, m0, xaBeA64StreamNew(0n, null), target, null, new Map(), null, new Map(), null);
    const mf = nth(0n, res);
    const csst = nth(1n, res);
    const jit0 = nth(2n, res);
    const bseen0 = nth(3n, res);
    const bacc0 = nth(4n, res);
    const rtRefs = nth(5n, res);
    const chunk = xaBeA64StreamFinishChunk(csst);
    const b1 = (
      al_truthy(jit0)
        ? cons(bseen0, bacc0)
        : xaAirRtScanSexpBclos(chunkData, bcloTbl, bseen0, bacc0)
    );
    const b2 = (al_truthy(jit0) ? b1 : xaAirRtScanSexpBclos(xaCmodXcmdata(mf), bcloTbl, head(b1), tail(b1)));
    const b3 = (al_truthy(jit0) ? b2 : xaAirRtScanSexpBclos(xaCmodXcmquos(mf), bcloTbl, head(b2), tail(b2)));
    const bcloRefs = (al_truthy(jit0) ? null : reverse(tail(b3)));
    const usesJitP = (al_truthy(jit0) ? jit0 : xaAirRtAnyJitRefP(bcloRefs));
    const uRefs = (al_truthy(usesJitP) ? null : rtRefs);
    return xaAirOk([chunk, mf, uRefs, bcloRefs, usesJitP]);
  }
}

/** Merge results of fused parallel workers (packed chunks, cmod interns, runtime refs, bclo refs, JIT flag). */
export function xaBeA64ParMergeFusedRes(resVec: unknown, idx: unknown, nchunks: unknown, cmod: unknown, newId: unknown, chunksRev: unknown, urefsRev: unknown, bcloRefs: unknown, usesJitP: unknown, syms: unknown, symord: unknown, strs: unknown, strord: unknown, bigs: unknown, bigord: unknown, quos: unknown, data: unknown): unknown {
  if ((idx >= nchunks)) {
    return xaAirOk(
      [
        reverse(chunksRev),
        xaBeA64CmodMergeFinal(cmod, newId, syms, symord, strs, strord, bigs, bigord, quos, data),
        reverse(urefsRev),
        bcloRefs,
        usesJitP
      ]
    );
  } else {
    const cr = al_at(resVec, idx);
    if (al_truthy(xaAirErrP(cr))) {
      return cr;
    } else {
      const pl = tail(cr);
      const ch = nth(0n, pl);
      const cm = nth(1n, pl);
      const curefs = nth(2n, pl);
      const cbclos = nth(3n, pl);
      const cjit = nth(4n, pl);
      const csymord = xaCmodXcmsymord(cm);
      const cstrord = xaCmodXcmstrord(cm);
      const cbigord = xaCmodXcmbigord(cm);
      const cquos = xaCmodXcmquos(cm);
      const cdata = xaCmodXcmdata(cm);
      return xaBeA64ParMergeFusedRes(resVec, al_wrap((idx + 1n)), nchunks, cmod, newId, cons(ch, chunksRev), xaRevPrepend(curefs, urefsRev), xaBeA64MergeBclos(bcloRefs, cbclos), (al_truthy(usesJitP) ? usesJitP : cjit), xaBeA64ParMergeIntern(csymord, syms), xaAppendFast(csymord, symord), xaBeA64ParMergeIntern(cstrord, strs), xaAppendFast(cstrord, strord), xaBeA64ParMergeIntern(cbigord, bigs), xaAppendFast(cbigord, bigord), xaAppendFast(cquos, quos), xaAppendFast(cdata, data));
    }
  }
}

/** Verify and parallel-compile an AIR-L module to AArch64 IR lists with explicit privilege/check flags. */
export function xaBeA64CompileModParOpts(airLMod: unknown, fnLblMap: unknown, cmod: unknown, fastRaP: unknown, allowPrivP: unknown, verifyP: unknown, checkP: unknown): unknown {
  const vres = (al_truthy(verifyP) ? xaAirVerifyModOpts(airLMod, allowPrivP) : [true, null]);
  if ((nth(0n, vres) === null)) {
    return xaAirErr(("AIR module verification failed: " + xaBeA64JoinErrs(nth(1n, vres))));
  } else {
    const dm = xaBeA64BuildDataMapLoop(xaAirModData(airLMod), new Map());
    return xaBeA64CompileModPar(xaAirModFuncs(airLMod), fnLblMap, dm, cmod, fastRaP, checkP);
  }
}

/** Verify and sequentially compile an AIR-L module to AArch64 IR lists with explicit privilege/check flags. */
export function xaBeA64CompileModFullOpts(airLMod: unknown, fnLblMap: unknown, cmod: unknown, fastRaP: unknown, allowPrivP: unknown, verifyP: unknown, checkP: unknown): unknown {
  const vres = (al_truthy(verifyP) ? xaAirVerifyModOpts(airLMod, allowPrivP) : [true, null]);
  if ((nth(0n, vres) === null)) {
    return xaAirErr(("AIR module verification failed: " + xaBeA64JoinErrs(nth(1n, vres))));
  } else {
    const dm = xaBeA64BuildDataMapLoop(xaAirModData(airLMod), new Map());
    return xaBeA64CompileModLoopOpts(xaAirModFuncs(airLMod), fnLblMap, dm, cmod, fastRaP, checkP, null);
  }
}

/** Verify and compile an AIR-L module with checks enabled and configurable privileged-op permission. */
export function xaBeA64CompileModOpts(airLMod: unknown, fnLblMap: unknown, cmod: unknown, fastRaP: unknown, allowPrivP: unknown): unknown {
  return xaBeA64CompileModFullOpts(airLMod, fnLblMap, cmod, fastRaP, allowPrivP, true, true);
}

/** Public entry point to verify and compile a standard AIR-L module to AArch64 IR lists. */
export function xaBeA64CompileMod(airLMod: unknown, fnLblMap: unknown, cmod: unknown, fastRaP: unknown): unknown {
  return xaBeA64CompileModOpts(airLMod, fnLblMap, cmod, fastRaP, null);
}

/** Update cmod :data slot (index 16) cleanly without forward macro xa-cmod-upd */
export function xaBeA64CmodSetData(mod: unknown, dacc: unknown): unknown {
  const v = tail(tail(tail(mod)));
  return xaCmodWithV(mod, mapPut(v, 13n, dacc));
}

/** Clear hot/cold code accumulators on `cmod` while keeping interned symbols, strings, quotes, and data. */
export function xaBeA64CmodResetCode(mod: unknown): unknown {
  return cons(null, cons(null, tail(tail(mod))));
}

/** Convert x86 assembler data ops (0, 46..51) or AArch64 forms into AArch64 data forms */
export function xaBeA64X86dataToA64Loop(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const f = head(xs);
    const op = (pairp(f) ? head(f) : null);
    const nf = (numberp(op) ? (() => {
      switch (op) {
        case 0n:
        {
          return [sym("lbl"), nth(1n, f)];
        }
        case 46n:
        {
          return [sym("u64"), nth(1n, f)];
        }
        case 47n:
        {
          return [sym("addr"), nth(1n, f)];
        }
        case 48n:
        {
          return [sym("bytes"), nth(1n, f)];
        }
        case 49n:
        {
          return [sym("zeros"), nth(1n, f)];
        }
        case 50n:
        {
          return [sym("align8")];
        }
        case 51n:
        {
          return [sym("align16")];
        }
        default:
        {
          throw new Error(("Unsupported x86 data opcode for A64: " + String(op)));
        }
      }
    })() : f);
    return xaBeA64X86dataToA64Loop(tail(xs), cons(nf, acc));
  }
}

/** Concatenate a list of IR instruction lists in reverse accumulator order. */
export function xaBeA64FlattenIrs(irs: unknown, acc: unknown): unknown {
  if ((irs === null)) {
    return acc;
  } else {
    return xaBeA64FlattenIrs(tail(irs), xaRevPrepend(head(irs), acc));
  }
}

/** Build static AArch64 data forms for an Alien heap-formatted string object (header + len + bytes + 8B pad). */
export function xaBeA64RtStrData(lbl: unknown, s: unknown): unknown {
  const n = al_len(s);
  const aligned = xaBeA64AlignUp((17n + n), 8n);
  const hdr = (16n + (aligned * 256n));
  const pad = (aligned - (16n + n));
  return [[sym("lbl"), lbl], [sym("u64"), hdr], [sym("u64"), n], [sym("bytes"), s], [sym("zeros"), pad]];
}

/** Build static AArch64 data forms for an 8B-aligned NUL-terminated C string. */
export function xaBeA64RtCstrData(lbl: unknown, s: unknown): unknown {
  const n = al_len(s);
  const pad = al_wrap((xaBeA64AlignUp((n + 1n), 8n) - n));
  return [[sym("lbl"), lbl], [sym("bytes"), s], [sym("zeros"), pad]];
}

/** Emit static 40-byte builtin closure structs (header 10272, fn addr, arity, 0 env, nil) for referenced builtins. */
export function xaBeA64RtBcloDataLoop(refs: unknown, bcloTbl: unknown, seen: unknown, acc: unknown): unknown {
  if ((refs === null)) {
    return reverse(acc);
  } else {
    const clbl = head(refs);
    if (seen.has(clbl)) {
      return xaBeA64RtBcloDataLoop(tail(refs), bcloTbl, seen, acc);
    } else {
      const info = bcloTbl.get(clbl);
      if ((info === null)) {
        return xaBeA64RtBcloDataLoop(tail(refs), bcloTbl, mapPut(seen, clbl, true), acc);
      } else {
        const flbl = nth(0n, info);
        const arity = nth(1n, info);
        const acc1 = (() => {
          const __th_1 = acc;
          const __th_2 = cons([sym("align8")], __th_1);
          const __th_3 = cons([sym("lbl"), clbl], __th_2);
          const __th_4 = cons([sym("u64"), 10272n], __th_3);
          const __th_5 = cons([sym("addr"), flbl], __th_4);
          const __th_6 = cons([sym("u64"), arity], __th_5);
          const __th_7 = cons([sym("u64"), 0n], __th_6);
          return cons([sym("u64"), 7n], __th_7);
        })();
        return xaBeA64RtBcloDataLoop(tail(refs), bcloTbl, mapPut(seen, clbl, true), acc1);
      }
    }
  }
}

/** Emit static runtime error messages, CLI flag strings, and benchmark/GC-stats formatting labels. */
export function xaBeA64RtDataStrs(): unknown {
  return reverse(
    xaBeA64FlattenIrs([
      xaBeA64RtStrData("a64_d_msg_bad_try", "xa-try expects a 0-arg closure\n"),
      xaBeA64RtStrData("a64_d_msg_sb_try", "xa-try is not available inside a sandbox"),
      xaBeA64RtStrData("a64_d_msg_bad_ret", "return-val outside catch-return\n"),
      xaBeA64RtCstrData("a64_fl_sbworker", "--sandbox-worker"),
      xaBeA64RtCstrData("a64_fl_gcsize", "--gc-size"),
      xaBeA64RtCstrData("a64_fl_gcthresh", "--gc-thresh"),
      xaBeA64RtCstrData("a64_fl_call", "--call"),
      xaBeA64RtCstrData("a64_fl_arg", "--arg"),
      xaBeA64RtCstrData("a64_fl_intarg", "--int-arg"),
      xaBeA64RtCstrData("a64_fl_args", "--args"),
      xaBeA64RtCstrData("a64_fl_filearg", "--file-arg"),
      xaBeA64RtCstrData("a64_fl_filearg2", "--file-arg2"),
      xaBeA64RtCstrData("a64_fl_alnfilearg", "--aln-file-arg"),
      xaBeA64RtCstrData("a64_fl_alnmanifest", "--aln-manifest"),
      xaBeA64RtCstrData("a64_fl_out", "--out"),
      xaBeA64RtCstrData("a64_fl_outelf", "--out-elf"),
      xaBeA64RtCstrData("a64_fl_outelfhex", "--out-elf-hex"),
      xaBeA64RtCstrData("a64_fl_jitaln", "--jit-aln"),
      xaBeA64RtCstrData("a64_fl_bench", "--bench"),
      xaBeA64RtCstrData("a64_fl_gcstats", "--gc-stats"),
      xaBeA64RtCstrData("a64_fl_raw", "--raw"),
      xaBeA64RtCstrData("a64_fl_fmtprog", "--format-program"),
      xaBeA64RtCstrData("a64_fl_profile", "--profile"),
      xaBeA64RtCstrData("a64_fl_profjson", "--profile-json"),
      xaBeA64RtCstrData("a64_fl_compd", "--compile-daemon"),
      xaBeA64RtCstrData("a64_fl_rinit", "--repl-init"),
      xaBeA64RtCstrData("a64_fl_rstep", "--repl-step"),
      xaBeA64RtCstrData("a64_fl_rreply", "--repl-reply"),
      xaBeA64RtCstrData("a64_fl_tsep", "--turn-sep"),
      xaBeA64RtCstrData("a64_fl_sfile", "--script-file"),
      xaBeA64RtCstrData("a64_fl_dashdash", "--"),
      xaBeA64RtCstrData("a64_cstr_xa_cli_main", "xa-cli-main"),
      xaBeA64RtCstrData("a64_msg_bench_pfx", "BENCH_MS="),
      xaBeA64RtCstrData("a64_msg_gccoll_pfx", "GC_COLLECTIONS="),
      xaBeA64RtCstrData("a64_msg_gc_minor", " MINOR="),
      xaBeA64RtCstrData("a64_msg_gc_major", " MAJOR="),
      xaBeA64RtCstrData("a64_msg_gc_alloc", " ALLOC_BYTES="),
      xaBeA64RtCstrData("a64_msg_gc_live", " LIVE_BYTES="),
      xaBeA64RtCstrData("a64_msg_gc_wswept", " WEAK_SWEPT="),
      xaBeA64RtCstrData("a64_msg_dot", "."),
      xaBeA64RtCstrData("a64_msg_nl", "\n"),
      xaBeA64RtCstrData("a64_msg_bad_call", "Unknown --call function\n"),
      xaBeA64RtCstrData("a64_msg_bad_cli", "Invalid CLI option\n")
    ], null)
  );
}

/**
 * Emit the core RW runtime data layout: GC-scanned static root slots (`rt_static_roots_start..end`),
 * symbol/actor/peer/unix-fd tables, thread-pool state, and CLI option globals.
 */
export function xaBeA64RtDataGlobalsBase(): unknown {
  return [
    [sym("align8")],
    [sym("lbl"), "a64_static_roots_start"],
    [sym("lbl"), "rt_static_roots_start"],
    [sym("lbl"), "rt_val_t"],
    [sym("u64"), 7n],
    [sym("lbl"), "rt_user_cli_list"],
    [sym("u64"), 7n],
    [sym("lbl"), "rt_cli_call_args"],
    [sym("u64"), 7n],
    [sym("lbl"), "rt_static_roots_end"],
    [sym("lbl"), "rt_cli_argc"],
    [sym("u64"), 0n],
    [sym("lbl"), "rt_cli_argv"],
    [sym("u64"), 0n],
    [sym("lbl"), "rt_cli_envp"],
    [sym("u64"), 0n],
    [sym("lbl"), "rt_main_stk_limit"],
    [sym("u64"), 0n],
    [sym("lbl"), "rt_nur_rsv_base"],
    [sym("u64"), 0n],
    [sym("lbl"), "rt_nur_rsv_end"],
    [sym("u64"), 0n],
    [sym("lbl"), "rt_const_frozen"],
    [sym("u64"), 0n],
    [sym("lbl"), "rt_perm_lock"],
    [sym("u64"), 0n],
    [sym("lbl"), "rt_perm_ptr"],
    [sym("u64"), 0n],
    [sym("lbl"), "rt_perm_end"],
    [sym("u64"), 0n],
    [sym("lbl"), "rt_sym_lock"],
    [sym("u64"), 0n],
    [sym("lbl"), "rt_sym_buckets"],
    [sym("u64"), 0n],
    [sym("lbl"), "rt_hash_seed"],
    [sym("u64"), 0n],
    [sym("lbl"), "rt_semi_size"],
    [sym("u64"), 33554432n],
    [sym("lbl"), "rt_multicore_active"],
    [sym("u64"), 0n],
    [sym("lbl"), "rt_weak_swept"],
    [sym("u64"), 0n],
    [sym("lbl"), "rt_node_id"],
    [sym("u64"), 0n],
    [sym("lbl"), "rt_next_local_id"],
    [sym("u64"), 2n],
    [sym("lbl"), "rt_actor_lock"],
    [sym("u64"), 0n],
    [sym("lbl"), "rt_actor_buckets"],
    [sym("zeros"), 8192n],
    [sym("lbl"), "rt_mon_fl_lock"],
    [sym("u64"), 0n],
    [sym("lbl"), "rt_mon_freelist"],
    [sym("u64"), 0n],
    [sym("lbl"), "rt_msg_slab_lock"],
    [sym("u64"), 0n],
    [sym("lbl"), "rt_msg_slab_head"],
    [sym("u64"), 0n],
    [sym("lbl"), "rt_msg_slab_cnt"],
    [sym("u64"), 0n],
    [sym("lbl"), "rt_xf_blk_lock"],
    [sym("u64"), 0n],
    [sym("lbl"), "rt_xf_blk_head"],
    [sym("zeros"), 40n],
    [sym("lbl"), "rt_xf_blk_cnt"],
    [sym("zeros"), 40n],
    [sym("lbl"), "rt_dead_thr_lock"],
    [sym("u64"), 0n],
    [sym("lbl"), "rt_dead_thr_head"],
    [sym("u64"), 0n],
    [sym("lbl"), "rt_pool_lock"],
    [sym("u64"), 0n],
    [sym("lbl"), "rt_pool_inited"],
    [sym("u64"), 0n],
    [sym("lbl"), "rt_pool_nworkers"],
    [sym("u64"), 0n],
    [sym("lbl"), "rt_pool_wake_seq"],
    [sym("u64"), 0n],
    [sym("lbl"), "rt_pool_l0_lock"],
    [sym("u64"), 0n],
    [sym("lbl"), "rt_pool_l0_job"],
    [sym("u64"), 0n],
    [sym("lbl"), "rt_pool_l0_gen"],
    [sym("u64"), 0n],
    [sym("lbl"), "rt_pool_l0_done"],
    [sym("u64"), 0n],
    [sym("lbl"), "rt_pool_l0_scratch"],
    [sym("u64"), 0n],
    [sym("lbl"), "rt_pool_l0_inline_job"],
    [sym("zeros"), 2112n],
    [sym("lbl"), "rt_pool_l1_lock"],
    [sym("u64"), 0n],
    [sym("lbl"), "rt_pool_l1_job"],
    [sym("u64"), 0n],
    [sym("lbl"), "rt_pool_l1_done"],
    [sym("u64"), 0n],
    [sym("lbl"), "rt_pool_l1_helpers"],
    [sym("u64"), 0n],
    [sym("lbl"), "rt_pool_l1_inline_job"],
    [sym("zeros"), 320n],
    [sym("lbl"), "rt_pool_fut_lock"],
    [sym("u64"), 0n],
    [sym("lbl"), "rt_pool_fut_ring"],
    [sym("u64"), 0n],
    [sym("lbl"), "rt_pool_fut_head"],
    [sym("u64"), 0n],
    [sym("lbl"), "rt_pool_fut_tail"],
    [sym("u64"), 0n],
    [sym("lbl"), "rt_peer_lock"],
    [sym("u64"), 0n],
    [sym("lbl"), "rt_peer_buckets"],
    [sym("zeros"), 2048n],
    [sym("lbl"), "rt_listen_fd"],
    [sym("u64"), -1n],
    [sym("lbl"), "rt_listen_port"],
    [sym("u64"), 0n],
    [sym("lbl"), "rt_tcp_conn_cnt"],
    [sym("u64"), 0n],
    [sym("lbl"), "rt_remote_pend"],
    [sym("u64"), 0n],
    [sym("lbl"), "rt_cpend_next"],
    [sym("u64"), 0n],
    [sym("lbl"), "rt_conn_pend"],
    [sym("zeros"), 2048n],
    [sym("lbl"), "rt_hs_next"],
    [sym("u64"), 0n],
    [sym("lbl"), "rt_hs_slots"],
    [sym("zeros"), 256n],
    [sym("lbl"), "rt_ux_fd_lock"],
    [sym("u64"), 0n],
    [sym("lbl"), "rt_ux_fd_generation"],
    [sym("u64"), 0n],
    [sym("lbl"), "rt_unix_fd_tab"],
    [sym("zeros"), 32768n],
    [sym("lbl"), "rt_proc_lock"],
    [sym("u64"), 0n],
    [sym("lbl"), "rt_proc_generation"],
    [sym("u64"), 0n],
    [sym("lbl"), "rt_rl_stdin_poison"],
    [sym("u64"), 0n],
    [sym("lbl"), "rt_proc_tab"],
    [sym("zeros"), 2048n],
    [sym("lbl"), "rt_opt_sbworker"],
    [sym("u64"), 0n],
    [sym("lbl"), "a64_opt_call_cstr"],
    [sym("u64"), 0n],
    [sym("lbl"), "a64_opt_out_cstr"],
    [sym("u64"), 0n],
    [sym("lbl"), "a64_opt_outelf_cstr"],
    [sym("u64"), 0n],
    [sym("lbl"), "a64_opt_outelfhex_cstr"],
    [sym("u64"), 0n],
    [sym("lbl"), "a64_opt_jit_cstr"],
    [sym("u64"), 0n],
    [sym("lbl"), "a64_opt_bench"],
    [sym("u64"), 0n],
    [sym("lbl"), "a64_opt_gcstats"],
    [sym("u64"), 0n],
    [sym("lbl"), "a64_opt_raw"],
    [sym("u64"), 0n],
    [sym("lbl"), "a64_opt_fmtprog"],
    [sym("u64"), 0n],
    [sym("lbl"), "a64_opt_profile"],
    [sym("u64"), 0n],
    [sym("lbl"), "a64_opt_profjson"],
    [sym("u64"), 0n],
    [sym("lbl"), "a64_opt_compd"],
    [sym("u64"), 0n],
    [sym("lbl"), "a64_opt_rinit"],
    [sym("u64"), 0n],
    [sym("lbl"), "a64_opt_rstep"],
    [sym("u64"), 0n],
    [sym("lbl"), "a64_opt_rreply"],
    [sym("u64"), 0n],
    [sym("lbl"), "a64_opt_tsep"],
    [sym("u64"), 0n],
    [sym("lbl"), "a64_opt_sfile"],
    [sym("u64"), 0n],
    [sym("lbl"), "a64_bench_t0"],
    [sym("zeros"), 16n],
    [sym("lbl"), "a64_bench_t1"],
    [sym("zeros"), 16n],
    [sym("lbl"), "rt_has_avx2_fma"],
    [sym("u64"), 1n],
    [sym("lbl"), "rt_has_sha_ni"],
    [sym("u64"), 0n]
  ];
}

/** Emit core runtime globals followed by an empty `rt_jit_symtab` terminator. */
export function xaBeA64RtDataGlobals(): unknown {
  return xaAppendFast(
    xaBeA64RtDataGlobalsBase(),
    [[sym("lbl"), "rt_jit_symtab"], [sym("u64"), 0n], [sym("u64"), 0n]]
  );
}

/** Emit NUL-terminated C string names for every exported symbol in `rt_jit_symtab`. */
export function xaBeA64RtJsymStrsLoop(syms: unknown, idx: unknown, acc: unknown): unknown {
  if ((syms === null)) {
    return acc;
  } else {
    const cstr = xaBeA64RtCstrData((".La_jsym_" + String(idx)), head(syms));
    return xaBeA64RtJsymStrsLoop(tail(syms), al_wrap((idx + 1n)), xaRevPrepend(cstr, acc));
  }
}

/** Emit `(name-ptr, symbol-addr)` pairs terminated by `(0, 0)` for the in-process AArch64 JIT symbol table. */
export function xaBeA64RtJsymEntsLoop(syms: unknown, idx: unknown, acc: unknown): unknown {
  if ((syms === null)) {
    return reverse(cons([sym("u64"), 0n], cons([sym("u64"), 0n], acc)));
  } else {
    const clbl = (".La_jsym_" + String(idx));
    return xaBeA64RtJsymEntsLoop(tail(syms), al_wrap((idx + 1n)), cons([sym("addr"), head(syms)], cons([sym("addr"), clbl], acc)));
  }
}

/** Build the complete `rt_jit_symtab` data section prefixed with the `__xa_arch_a64` architecture sentinel. */
export function xaBeA64RtJitSymtabData(syms: unknown): unknown {
  const s0 = xaRevPrepend(xaBeA64RtCstrData(".La_jsym_arch", "__xa_arch_a64"), null);
  const s1 = reverse(xaBeA64RtJsymStrsLoop(syms, 0n, s0));
  const hdr = [[sym("align8")], [sym("lbl"), "rt_jit_symtab"], [sym("addr"), ".La_jsym_arch"], [sym("u64"), 1n]];
  const ents = xaBeA64RtJsymEntsLoop(syms, 0n, null);
  return xaAppendFast(s1, xaAppendFast(hdr, ents));
}

/** Assemble all static runtime `.data` forms (core strings, empty string, globals, builtin closures, and JIT symtab). */
export function xaBeA64RtDataForOpts(bcloRefs: unknown, jitSyms: unknown): unknown {
  const bcloData = (
    (bcloRefs === null)
      ? null
      : xaBeA64RtBcloDataLoop(bcloRefs, xaAirRtBcloTable(), new Map(), null)
  );
  const symtabData = (
    (jitSyms === null)
      ? [[sym("lbl"), "rt_jit_symtab"], [sym("u64"), 0n], [sym("u64"), 0n]]
      : xaBeA64RtJitSymtabData(jitSyms)
  );
  return xaAppendFast(
    [
      [sym("align8")],
      [sym("lbl"), "a64_str_t_raw"],
      [sym("bytes"), "t"],
      [sym("zeros"), 7n],
      [sym("lbl"), "a64_str_ok_raw"],
      [sym("bytes"), "ok"],
      [sym("zeros"), 6n],
      [sym("lbl"), "a64_str_err_raw"],
      [sym("bytes"), "err"],
      [sym("zeros"), 5n],
      [sym("lbl"), "rt_str_empty"],
      [sym("u64"), 6160n],
      [sym("u64"), 0n],
      [sym("u64"), 0n],
      [sym("lbl"), "rt_val_empty_str"],
      [sym("u64"), 7n]
    ],
    xaAppendFast(
      xaBeA64RtDataStrs(),
      xaAppendFast(xaBeA64RtDataGlobalsBase(), xaAppendFast(bcloData, symtabData))
    )
  );
}

/** Assemble static runtime `.data` forms for a given builtin closure set without JIT symbols. */
export function xaBeA64RtDataFor(bcloRefs: unknown): unknown {
  return xaBeA64RtDataForOpts(bcloRefs, null);
}

/** Assemble minimal static runtime `.data` forms with no extra builtin closures or JIT symbols. */
export function xaBeA64RtData(): unknown {
  return xaBeA64RtDataFor(null);
}

/**
 * Emit the Linux AArch64 `_start` entrypoint and raw CLI helpers: parses `--gc-size`/`--sandbox-worker`,
 * mmaps TC (`x28`/TPIDR_EL0) and 4 MiB nursery, runs `xa_init_program`, and dispatches `xa-cli-main` or `--call`/`--jit-aln`/`--bench`/`--gc-stats`.
 */
export function xaBeA64TrampStartIr(): unknown {
  return [
    [sym("lbl"), "a64_cstr_eq"],
    [sym("movz"), 2n, 0n, 0n],
    [sym("lbl"), ".La_ceq_lp"],
    [sym("add-r"), 16n, 0n, 2n],
    [sym("ldr-b"), 3n, 16n, 0n],
    [sym("add-r"), 16n, 1n, 2n],
    [sym("ldr-b"), 4n, 16n, 0n],
    [sym("cmp-r"), 3n, 4n],
    [sym("bcond"), "ne", ".La_ceq_no"],
    [sym("cmp-i"), 3n, 0n],
    [sym("bcond"), "eq", ".La_ceq_yes"],
    [sym("add-i"), 2n, 2n, 1n],
    [sym("b"), ".La_ceq_lp"],
    [sym("lbl"), ".La_ceq_yes"],
    [sym("movz"), 0n, 1n, 0n],
    [sym("ret")],
    [sym("lbl"), ".La_ceq_no"],
    [sym("movz"), 0n, 0n, 0n],
    [sym("ret")],
    [sym("lbl"), "a64_write_cstr_raw"],
    [sym("movz"), 2n, 0n, 0n],
    [sym("lbl"), ".La_wcr_lp"],
    [sym("add-r"), 16n, 1n, 2n],
    [sym("ldr-b"), 3n, 16n, 0n],
    [sym("cmp-i"), 3n, 0n],
    [sym("bcond"), "eq", ".La_wcr_go"],
    [sym("add-i"), 2n, 2n, 1n],
    [sym("b"), ".La_wcr_lp"],
    [sym("lbl"), ".La_wcr_go"],
    [sym("movz"), 8n, 64n, 0n],
    [sym("svc"), 0n],
    [sym("ret")],
    [sym("lbl"), "a64_write_u64"],
    [sym("stp-pre"), 29n, 30n, 31n, -2n],
    [sym("mov-rr"), 29n, 31n],
    [sym("sub-i"), 31n, 31n, 48n],
    [sym("str-x"), 0n, 31n, 0n],
    [sym("mov-rr"), 3n, 29n],
    [sym("movz"), 4n, 10n, 0n],
    [sym("movz"), 5n, 0n, 0n],
    [sym("lbl"), ".La_wu_lp"],
    [sym("udiv"), 6n, 1n, 4n],
    [sym("msub"), 7n, 6n, 4n, 1n],
    [sym("add-i"), 7n, 7n, 48n],
    [sym("sub-i"), 3n, 3n, 1n],
    [sym("str-b"), 7n, 3n, 0n],
    [sym("add-i"), 5n, 5n, 1n],
    [sym("mov-rr"), 1n, 6n],
    [sym("cmp-i"), 1n, 0n],
    [sym("bcond"), "ne", ".La_wu_lp"],
    [sym("lbl"), ".La_wu_pad"],
    [sym("cmp-r"), 5n, 2n],
    [sym("bcond"), "ge", ".La_wu_wr"],
    [sym("movz"), 7n, 48n, 0n],
    [sym("sub-i"), 3n, 3n, 1n],
    [sym("str-b"), 7n, 3n, 0n],
    [sym("add-i"), 5n, 5n, 1n],
    [sym("b"), ".La_wu_pad"],
    [sym("lbl"), ".La_wu_wr"],
    [sym("ldr-x"), 0n, 31n, 0n],
    [sym("mov-rr"), 1n, 3n],
    [sym("mov-rr"), 2n, 5n],
    [sym("movz"), 8n, 64n, 0n],
    [sym("svc"), 0n],
    [sym("mov-rr"), 31n, 29n],
    [sym("ldp-post"), 29n, 30n, 31n, 2n],
    [sym("ret")],
    [sym("lbl"), "_start"],
    [sym("ldr-x"), 19n, 31n, 0n],
    [sym("add-i"), 20n, 31n, 8n],
    [sym("adr-lbl"), 16n, "rt_cli_argc"],
    [sym("str-x"), 19n, 16n, 0n],
    [sym("adr-lbl"), 16n, "rt_cli_argv"],
    [sym("str-x"), 20n, 16n, 0n],
    [sym("add-i"), 0n, 19n, 1n],
    [sym("add-r-lsl"), 0n, 20n, 0n, 3n],
    [sym("adr-lbl"), 16n, "rt_cli_envp"],
    [sym("str-x"), 0n, 16n, 0n],
    [sym("movz"), 21n, 64n, 1n],
    [sym("movz"), 23n, 0n, 0n],
    [sym("movz"), 22n, 1n, 0n],
    [sym("lbl"), ".La_m4a_arg_lp"],
    [sym("cmp-r"), 22n, 19n],
    [sym("bcond"), "ge", ".La_m4a_arg_dn"],
    [sym("add-r-lsl"), 9n, 20n, 22n, 3n],
    [sym("ldr-x"), 9n, 9n, 0n],
    [sym("cmp-i"), 9n, 0n],
    [sym("bcond"), "eq", ".La_m4a_arg_dn"],
    [sym("ldr-b"), 0n, 9n, 0n],
    [sym("cmp-i"), 0n, 45n],
    [sym("bcond"), "ne", ".La_m4a_arg_nx"],
    [sym("ldr-b"), 0n, 9n, 1n],
    [sym("cmp-i"), 0n, 45n],
    [sym("bcond"), "eq", ".La_m4a_arg_dd"],
    [sym("cmp-i"), 0n, 115n],
    [sym("bcond"), "ne", ".La_m4a_arg_nx"],
    [sym("ldr-b"), 0n, 9n, 2n],
    [sym("cmp-i"), 0n, 0n],
    [sym("bcond"), "eq", ".La_m4a_arg_sz"],
    [sym("b"), ".La_m4a_arg_nx"],
    [sym("lbl"), ".La_m4a_arg_dd"],
    [sym("ldr-b"), 0n, 9n, 2n],
    [sym("cmp-i"), 0n, 0n],
    [sym("bcond"), "eq", ".La_m4a_arg_dn"],
    [sym("mov-rr"), 0n, 9n],
    [sym("adr-lbl"), 1n, "a64_fl_sbworker"],
    [sym("bl"), "a64_cstr_eq"],
    [sym("cmp-i"), 0n, 0n],
    [sym("bcond"), "eq", ".La_m4a_chk_gcsz"],
    [sym("movz"), 16n, 1n, 0n],
    [sym("adr-lbl"), 17n, "rt_opt_sbworker"],
    [sym("str-x"), 16n, 17n, 0n],
    [sym("b"), ".La_m4a_arg_nx"],
    [sym("lbl"), ".La_m4a_chk_gcsz"],
    [sym("mov-rr"), 0n, 9n],
    [sym("adr-lbl"), 1n, "a64_fl_gcsize"],
    [sym("bl"), "a64_cstr_eq"],
    [sym("cmp-i"), 0n, 0n],
    [sym("bcond"), "ne", ".La_m4a_arg_sz"],
    [sym("mov-rr"), 0n, 9n],
    [sym("adr-lbl"), 1n, "a64_fl_gcthresh"],
    [sym("bl"), "a64_cstr_eq"],
    [sym("cmp-i"), 0n, 0n],
    [sym("bcond"), "ne", ".La_m4a_arg_sz"],
    [sym("b"), ".La_m4a_arg_nx"],
    [sym("lbl"), ".La_m4a_arg_sz"],
    [sym("add-i"), 22n, 22n, 1n],
    [sym("cmp-r"), 22n, 19n],
    [sym("bcond"), "ge", ".La_m4a_arg_dn"],
    [sym("add-r-lsl"), 9n, 20n, 22n, 3n],
    [sym("ldr-x"), 9n, 9n, 0n],
    [sym("cmp-i"), 9n, 0n],
    [sym("bcond"), "eq", ".La_m4a_arg_dn"],
    [sym("movz"), 0n, 0n, 0n],
    [sym("movz"), 1n, 0n, 0n],
    [sym("movz"), 3n, 10n, 0n],
    [sym("movz"), 4n, 16384n, 1n],
    [sym("lbl"), ".La_m4a_num_lp"],
    [sym("add-r"), 16n, 9n, 1n],
    [sym("ldr-b"), 2n, 16n, 0n],
    [sym("cmp-i"), 2n, 48n],
    [sym("bcond"), "lt", ".La_m4a_num_dn"],
    [sym("cmp-i"), 2n, 57n],
    [sym("bcond"), "gt", ".La_m4a_num_dn"],
    [sym("cmp-i"), 1n, 18n],
    [sym("bcond"), "lt", ".La_m4a_num_dig"],
    [sym("mov-rr"), 0n, 4n],
    [sym("b"), ".La_m4a_num_nx"],
    [sym("lbl"), ".La_m4a_num_dig"],
    [sym("sub-i"), 2n, 2n, 48n],
    [sym("mul"), 0n, 0n, 3n],
    [sym("add-r"), 0n, 0n, 2n],
    [sym("cmp-r"), 0n, 4n],
    [sym("bcond"), "le", ".La_m4a_num_nx"],
    [sym("mov-rr"), 0n, 4n],
    [sym("lbl"), ".La_m4a_num_nx"],
    [sym("add-i"), 1n, 1n, 1n],
    [sym("b"), ".La_m4a_num_lp"],
    [sym("lbl"), ".La_m4a_num_dn"],
    [sym("cmp-i"), 1n, 0n],
    [sym("bcond"), "eq", ".La_m4a_arg_nx"],
    [sym("movz"), 3n, 1n, 1n],
    [sym("cmp-r"), 0n, 3n],
    [sym("bcond"), "cs", ".La_m4a_num_ok"],
    [sym("mov-rr"), 0n, 3n],
    [sym("lbl"), ".La_m4a_num_ok"],
    [sym("add-i"), 0n, 0n, 4095n],
    [sym("and-bm"), 21n, 0n, 52n, 51n],
    [sym("movz"), 23n, 1n, 0n],
    [sym("lbl"), ".La_m4a_arg_nx"],
    [sym("add-i"), 22n, 22n, 1n],
    [sym("b"), ".La_m4a_arg_lp"],
    [sym("lbl"), ".La_m4a_arg_dn"],
    [sym("movz"), 0n, 0n, 0n],
    [sym("movz"), 1n, 2n, 1n],
    [sym("movz"), 2n, 3n, 0n],
    [sym("movz"), 3n, 34n, 0n],
    [sym("movn"), 4n, 0n, 0n],
    [sym("movz"), 5n, 0n, 0n],
    [sym("movz"), 8n, 222n, 0n],
    [sym("svc"), 0n],
    [sym("cmp-i"), 0n, 0n],
    [sym("bcond"), "le", ".La_m4a_oom"],
    [sym("mov-rr"), 28n, 0n],
    [sym("str-x"), 28n, 28n, 0n],
    [sym("msr-tpidr"), 28n],
    [sym("add-i12"), 16n, 28n, 15n],
    [sym("movz"), 17n, 7n, 0n],
    [sym("str-x"), 17n, 16n, 4040n],
    [sym("mov-rr"), 0n, 21n],
    [sym("bl"), "rt_w1s_init_heap"],
    [sym("cmp-i"), 0n, 0n],
    [sym("bcond"), "le", ".La_m4a_oom"],
    [sym("add-r"), 1n, 0n, 21n],
    [sym("str-x"), 0n, 28n, 16n],
    [sym("str-x"), 1n, 28n, 24n],
    [sym("str-x"), 21n, 28n, 32n],
    [sym("mov-rr"), 27n, 0n],
    [sym("mov-rr"), 26n, 1n],
    [sym("cmp-i"), 23n, 0n],
    [sym("bcond"), "eq", ".La_m4a_semi_ok"],
    [sym("adr-lbl"), 16n, "rt_semi_size"],
    [sym("str-x"), 21n, 16n, 0n],
    [sym("lbl"), ".La_m4a_semi_ok"],
    [sym("mov-rr"), 0n, 31n],
    [sym("sub-i12"), 0n, 0n, 1536n],
    [sym("str-x"), 0n, 28n, 504n],
    [sym("adr-lbl"), 0n, "rt_str_empty"],
    [sym("add-i"), 0n, 0n, 2n],
    [sym("adr-lbl"), 16n, "rt_val_empty_str"],
    [sym("str-x"), 0n, 16n, 0n],
    [sym("movz"), 29n, 0n, 0n],
    [sym("movz"), 30n, 0n, 0n],
    [sym("stp-pre"), 29n, 30n, 31n, -2n],
    [sym("mov-rr"), 29n, 31n],
    [sym("sub-i"), 31n, 31n, 48n],
    [sym("movz"), 16n, 4n, 0n],
    [sym("stur-x"), 16n, 29n, -8n],
    [sym("movz"), 16n, 7n, 0n],
    [sym("stur-x"), 16n, 29n, -16n],
    [sym("stur-x"), 16n, 29n, -24n],
    [sym("stur-x"), 16n, 29n, -32n],
    [sym("stur-x"), 16n, 29n, -40n],
    [sym("movz"), 19n, 7n, 0n],
    [sym("movz"), 20n, 7n, 0n],
    [sym("movz"), 21n, 7n, 0n],
    [sym("movz"), 22n, 7n, 0n],
    [sym("bl"), "rt_sigaction_ign_pipe"],
    [sym("bl"), "rt_init_main_stk"],
    [sym("bl"), "rt_cli_env_telemetry"],
    [sym("tbz"), 0n, 0n, ".La_env_nogc"],
    [sym("movz"), 16n, 1n, 0n],
    [sym("adr-lbl"), 17n, "a64_opt_gcstats"],
    [sym("str-x"), 16n, 17n, 0n],
    [sym("lbl"), ".La_env_nogc"],
    [sym("tbz"), 0n, 1n, ".La_env_noprof"],
    [sym("movz"), 16n, 1n, 0n],
    [sym("adr-lbl"), 17n, "a64_opt_profile"],
    [sym("str-x"), 16n, 17n, 0n],
    [sym("adr-lbl"), 17n, "a64_opt_profjson"],
    [sym("str-x"), 16n, 17n, 0n],
    [sym("lbl"), ".La_env_noprof"],
    [sym("adr-lbl"), 0n, "a64_str_t_raw"],
    [sym("movz"), 1n, 1n, 0n],
    [sym("bl"), "rt_intern_buf"],
    [sym("adr-lbl"), 16n, "rt_val_t"],
    [sym("str-x"), 0n, 16n, 0n],
    [sym("bl"), "xa_init_program"],
    [sym("bl"), "rt_freeze_const_globals"],
    [sym("movz"), 23n, 1n, 0n],
    [sym("adr-lbl"), 16n, "rt_cli_argc"],
    [sym("ldr-x"), 24n, 16n, 0n],
    [sym("adr-lbl"), 16n, "rt_cli_argv"],
    [sym("ldr-x"), 25n, 16n, 0n],
    [sym("lbl"), ".La_cli_dd_find"],
    [sym("cmp-r"), 23n, 24n],
    [sym("bcond"), "ge", ".La_cli_dd_done"],
    [sym("add-r-lsl"), 16n, 25n, 23n, 3n],
    [sym("ldr-x"), 0n, 16n, 0n],
    [sym("cmp-i"), 0n, 0n],
    [sym("bcond"), "eq", ".La_cli_dd_done"],
    [sym("adr-lbl"), 1n, "a64_fl_dashdash"],
    [sym("bl"), "a64_cstr_eq"],
    [sym("cmp-i"), 0n, 0n],
    [sym("bcond"), "ne", ".La_cli_dd_found"],
    [sym("add-i"), 23n, 23n, 1n],
    [sym("b"), ".La_cli_dd_find"],
    [sym("lbl"), ".La_cli_dd_found"],
    [sym("add-i"), 23n, 23n, 1n],
    [sym("sub-i"), 24n, 24n, 1n],
    [sym("lbl"), ".La_cli_dd_build"],
    [sym("cmp-r"), 24n, 23n],
    [sym("bcond"), "lt", ".La_cli_dd_done"],
    [sym("add-r-lsl"), 16n, 25n, 24n, 3n],
    [sym("ldr-x"), 0n, 16n, 0n],
    [sym("bl"), "rt_w1s_str_from_cstr"],
    [sym("adr-lbl"), 16n, "rt_user_cli_list"],
    [sym("ldr-x"), 1n, 16n, 0n],
    [sym("bl"), "rt_b_cons"],
    [sym("adr-lbl"), 16n, "rt_user_cli_list"],
    [sym("str-x"), 0n, 16n, 0n],
    [sym("sub-i"), 24n, 24n, 1n],
    [sym("b"), ".La_cli_dd_build"],
    [sym("lbl"), ".La_cli_dd_done"],
    [sym("adr-lbl"), 16n, "rt_opt_sbworker"],
    [sym("ldr-x"), 16n, 16n, 0n],
    [sym("cmp-i"), 16n, 0n],
    [sym("bcond"), "eq", ".La_cli_sbw_done"],
    [sym("bl"), "rt_sandbox_worker_main"],
    [sym("b"), ".La_cli_exit0"],
    [sym("lbl"), ".La_cli_sbw_done"],
    [sym("adr-lbl"), 0n, "xa_exports_table"],
    [sym("adr-lbl"), 1n, "a64_cstr_xa_cli_main"],
    [sym("bl"), "rt_find_export"],
    [sym("cmp-i"), 0n, 0n],
    [sym("bcond"), "eq", ".La_cli_nocli"],
    [sym("movz"), 1n, 0n, 0n],
    [sym("mov-rr"), 2n, 31n],
    [sym("bl"), "rt_call_clo"],
    [sym("mov-rr"), 25n, 0n],
    [sym("b"), ".La_cli_after_call"],
    [sym("lbl"), ".La_cli_nocli"],
    [sym("bl"), "rt_cli_validate_flags"],
    [sym("movz"), 23n, 1n, 0n],
    [sym("adr-lbl"), 16n, "rt_cli_argc"],
    [sym("ldr-x"), 24n, 16n, 0n],
    [sym("adr-lbl"), 16n, "rt_cli_argv"],
    [sym("ldr-x"), 25n, 16n, 0n],
    [sym("lbl"), ".La_cli_fl_lp"],
    [sym("cmp-r"), 23n, 24n],
    [sym("bcond"), "ge", ".La_cli_fl_dn"],
    [sym("add-r-lsl"), 16n, 25n, 23n, 3n],
    [sym("ldr-x"), 0n, 16n, 0n],
    [sym("cmp-i"), 0n, 0n],
    [sym("bcond"), "eq", ".La_cli_fl_dn"],
    [sym("adr-lbl"), 1n, "a64_fl_dashdash"],
    [sym("bl"), "a64_cstr_eq"],
    [sym("cmp-i"), 0n, 0n],
    [sym("bcond"), "ne", ".La_cli_fl_dn"],
    [sym("add-r-lsl"), 16n, 25n, 23n, 3n],
    [sym("ldr-x"), 0n, 16n, 0n],
    [sym("adr-lbl"), 1n, "a64_fl_gcstats"],
    [sym("bl"), "a64_cstr_eq"],
    [sym("cmp-i"), 0n, 0n],
    [sym("bcond"), "eq", ".La_cli_chk_gcsz"],
    [sym("movz"), 16n, 1n, 0n],
    [sym("adr-lbl"), 17n, "a64_opt_gcstats"],
    [sym("str-x"), 16n, 17n, 0n],
    [sym("b"), ".La_cli_fl_nx"],
    [sym("lbl"), ".La_cli_chk_gcsz"],
    [sym("add-r-lsl"), 16n, 25n, 23n, 3n],
    [sym("ldr-x"), 9n, 16n, 0n],
    [sym("ldr-b"), 0n, 9n, 0n],
    [sym("cmp-i"), 0n, 45n],
    [sym("bcond"), "ne", ".La_cli_chk_raw"],
    [sym("ldr-b"), 0n, 9n, 1n],
    [sym("cmp-i"), 0n, 115n],
    [sym("bcond"), "ne", ".La_cli_chk_gcsz2"],
    [sym("ldr-b"), 0n, 9n, 2n],
    [sym("cmp-i"), 0n, 0n],
    [sym("bcond"), "eq", ".La_cli_skip_val"],
    [sym("b"), ".La_cli_chk_raw"],
    [sym("lbl"), ".La_cli_chk_gcsz2"],
    [sym("mov-rr"), 0n, 9n],
    [sym("adr-lbl"), 1n, "a64_fl_gcsize"],
    [sym("bl"), "a64_cstr_eq"],
    [sym("cmp-i"), 0n, 0n],
    [sym("bcond"), "ne", ".La_cli_skip_val"],
    [sym("mov-rr"), 0n, 9n],
    [sym("adr-lbl"), 1n, "a64_fl_gcthresh"],
    [sym("bl"), "a64_cstr_eq"],
    [sym("cmp-i"), 0n, 0n],
    [sym("bcond"), "eq", ".La_cli_chk_raw"],
    [sym("lbl"), ".La_cli_skip_val"],
    [sym("add-i"), 23n, 23n, 1n],
    [sym("cmp-r"), 23n, 24n],
    [sym("bcond"), "ge", ".La_cli_bad"],
    [sym("b"), ".La_cli_fl_nx"],
    [sym("lbl"), ".La_cli_chk_raw"],
    [sym("add-r-lsl"), 16n, 25n, 23n, 3n],
    [sym("ldr-x"), 0n, 16n, 0n],
    [sym("adr-lbl"), 1n, "a64_fl_raw"],
    [sym("bl"), "a64_cstr_eq"],
    [sym("cmp-i"), 0n, 0n],
    [sym("bcond"), "eq", ".La_cli_chk_call"],
    [sym("movz"), 16n, 1n, 0n],
    [sym("adr-lbl"), 17n, "a64_opt_raw"],
    [sym("str-x"), 16n, 17n, 0n],
    [sym("b"), ".La_cli_fl_nx"],
    [sym("lbl"), ".La_cli_chk_call"],
    [sym("add-r-lsl"), 16n, 25n, 23n, 3n],
    [sym("ldr-x"), 0n, 16n, 0n],
    [sym("adr-lbl"), 1n, "a64_fl_call"],
    [sym("bl"), "a64_cstr_eq"],
    [sym("cmp-i"), 0n, 0n],
    [sym("bcond"), "eq", ".La_cli_chk_arg"],
    [sym("add-i"), 23n, 23n, 1n],
    [sym("cmp-r"), 23n, 24n],
    [sym("bcond"), "ge", ".La_cli_bad"],
    [sym("add-r-lsl"), 16n, 25n, 23n, 3n],
    [sym("ldr-x"), 0n, 16n, 0n],
    [sym("adr-lbl"), 16n, "a64_opt_call_cstr"],
    [sym("str-x"), 0n, 16n, 0n],
    [sym("b"), ".La_cli_fl_nx"],
    [sym("lbl"), ".La_cli_chk_arg"],
    [sym("add-r-lsl"), 16n, 25n, 23n, 3n],
    [sym("ldr-x"), 0n, 16n, 0n],
    [sym("adr-lbl"), 1n, "a64_fl_arg"],
    [sym("bl"), "a64_cstr_eq"],
    [sym("cmp-i"), 0n, 0n],
    [sym("bcond"), "eq", ".La_cli_chk_iarg"],
    [sym("add-i"), 23n, 23n, 1n],
    [sym("cmp-r"), 23n, 24n],
    [sym("bcond"), "ge", ".La_cli_bad"],
    [sym("add-r-lsl"), 16n, 25n, 23n, 3n],
    [sym("ldr-x"), 0n, 16n, 0n],
    [sym("bl"), "rt_w1s_str_from_cstr"],
    [sym("adr-lbl"), 16n, "rt_cli_call_args"],
    [sym("ldr-x"), 1n, 16n, 0n],
    [sym("bl"), "rt_b_cons"],
    [sym("adr-lbl"), 16n, "rt_cli_call_args"],
    [sym("str-x"), 0n, 16n, 0n],
    [sym("b"), ".La_cli_fl_nx"],
    [sym("lbl"), ".La_cli_chk_iarg"],
    [sym("add-r-lsl"), 16n, 25n, 23n, 3n],
    [sym("ldr-x"), 0n, 16n, 0n],
    [sym("adr-lbl"), 1n, "a64_fl_intarg"],
    [sym("bl"), "a64_cstr_eq"],
    [sym("cmp-i"), 0n, 0n],
    [sym("bcond"), "eq", ".La_cli_chk_args"],
    [sym("add-i"), 23n, 23n, 1n],
    [sym("cmp-r"), 23n, 24n],
    [sym("bcond"), "ge", ".La_cli_bad"],
    [sym("add-r-lsl"), 16n, 25n, 23n, 3n],
    [sym("ldr-x"), 0n, 16n, 0n],
    [sym("bl"), "rt_w1s_str_from_cstr"],
    [sym("bl"), "rt_b_string_to_number"],
    [sym("adr-lbl"), 16n, "rt_cli_call_args"],
    [sym("ldr-x"), 1n, 16n, 0n],
    [sym("bl"), "rt_b_cons"],
    [sym("adr-lbl"), 16n, "rt_cli_call_args"],
    [sym("str-x"), 0n, 16n, 0n],
    [sym("b"), ".La_cli_fl_nx"],
    [sym("lbl"), ".La_cli_chk_args"],
    [sym("add-r-lsl"), 16n, 25n, 23n, 3n],
    [sym("ldr-x"), 0n, 16n, 0n],
    [sym("adr-lbl"), 1n, "a64_fl_args"],
    [sym("bl"), "a64_cstr_eq"],
    [sym("cmp-i"), 0n, 0n],
    [sym("bcond"), "eq", ".La_cli_chk_bench"],
    [sym("add-i"), 23n, 23n, 1n],
    [sym("cmp-r"), 23n, 24n],
    [sym("bcond"), "ge", ".La_cli_bad"],
    [sym("add-r-lsl"), 16n, 25n, 23n, 3n],
    [sym("ldr-x"), 0n, 16n, 0n],
    [sym("bl"), "rt_w1s_str_from_cstr"],
    [sym("bl"), "rt_b_parse_lisp"],
    [sym("bl"), "rt_cli_args_list"],
    [sym("stur-x"), 0n, 29n, -32n],
    [sym("lbl"), ".La_cli_args_lp"],
    [sym("ldur-x"), 0n, 29n, -32n],
    [sym("and-bm"), 16n, 0n, 0n, 2n],
    [sym("cmp-i"), 16n, 1n],
    [sym("bcond"), "ne", ".La_cli_fl_nx"],
    [sym("bl"), "rt_b_car"],
    [sym("adr-lbl"), 16n, "rt_cli_call_args"],
    [sym("ldr-x"), 1n, 16n, 0n],
    [sym("bl"), "rt_b_cons"],
    [sym("adr-lbl"), 16n, "rt_cli_call_args"],
    [sym("str-x"), 0n, 16n, 0n],
    [sym("ldur-x"), 0n, 29n, -32n],
    [sym("bl"), "rt_b_cdr"],
    [sym("stur-x"), 0n, 29n, -32n],
    [sym("b"), ".La_cli_args_lp"],
    [sym("lbl"), ".La_cli_chk_bench"],
    [sym("add-r-lsl"), 16n, 25n, 23n, 3n],
    [sym("ldr-x"), 0n, 16n, 0n],
    [sym("adr-lbl"), 1n, "a64_fl_bench"],
    [sym("bl"), "a64_cstr_eq"],
    [sym("cmp-i"), 0n, 0n],
    [sym("bcond"), "eq", ".La_cli_chk_filearg"],
    [sym("add-i"), 23n, 23n, 1n],
    [sym("cmp-r"), 23n, 24n],
    [sym("bcond"), "ge", ".La_cli_bad"],
    [sym("add-r-lsl"), 16n, 25n, 23n, 3n],
    [sym("ldr-x"), 9n, 16n, 0n],
    [sym("movz"), 0n, 0n, 0n],
    [sym("movz"), 1n, 0n, 0n],
    [sym("movz"), 3n, 10n, 0n],
    [sym("lbl"), ".La_cli_bn_lp"],
    [sym("add-r"), 16n, 9n, 1n],
    [sym("ldr-b"), 2n, 16n, 0n],
    [sym("cmp-i"), 2n, 0n],
    [sym("bcond"), "eq", ".La_cli_bn_dn"],
    [sym("sub-i"), 2n, 2n, 48n],
    [sym("cmp-i"), 2n, 9n],
    [sym("bcond"), "hi", ".La_cli_bad"],
    [sym("mul"), 0n, 0n, 3n],
    [sym("add-r"), 0n, 0n, 2n],
    [sym("add-i"), 1n, 1n, 1n],
    [sym("cmp-i"), 1n, 18n],
    [sym("bcond"), "hi", ".La_cli_bad"],
    [sym("b"), ".La_cli_bn_lp"],
    [sym("lbl"), ".La_cli_bn_dn"],
    [sym("cmp-i"), 1n, 0n],
    [sym("bcond"), "eq", ".La_cli_bad"],
    [sym("adr-lbl"), 16n, "a64_opt_bench"],
    [sym("str-x"), 0n, 16n, 0n],
    [sym("b"), ".La_cli_fl_nx"],
    [sym("lbl"), ".La_cli_chk_filearg"],
    [sym("add-r-lsl"), 16n, 25n, 23n, 3n],
    [sym("ldr-x"), 0n, 16n, 0n],
    [sym("adr-lbl"), 1n, "a64_fl_filearg"],
    [sym("bl"), "a64_cstr_eq"],
    [sym("cmp-i"), 0n, 0n],
    [sym("bcond"), "ne", ".La_cli_do_filearg"],
    [sym("add-r-lsl"), 16n, 25n, 23n, 3n],
    [sym("ldr-x"), 0n, 16n, 0n],
    [sym("adr-lbl"), 1n, "a64_fl_filearg2"],
    [sym("bl"), "a64_cstr_eq"],
    [sym("cmp-i"), 0n, 0n],
    [sym("bcond"), "eq", ".La_cli_chk_alnfilearg"],
    [sym("lbl"), ".La_cli_do_filearg"],
    [sym("add-i"), 23n, 23n, 1n],
    [sym("cmp-r"), 23n, 24n],
    [sym("bcond"), "ge", ".La_cli_bad"],
    [sym("add-r-lsl"), 16n, 25n, 23n, 3n],
    [sym("ldr-x"), 0n, 16n, 0n],
    [sym("bl"), "rt_cli_file_arg"],
    [sym("adr-lbl"), 16n, "rt_cli_call_args"],
    [sym("ldr-x"), 1n, 16n, 0n],
    [sym("bl"), "rt_b_cons"],
    [sym("adr-lbl"), 16n, "rt_cli_call_args"],
    [sym("str-x"), 0n, 16n, 0n],
    [sym("b"), ".La_cli_fl_nx"],
    [sym("lbl"), ".La_cli_chk_alnfilearg"],
    [sym("add-r-lsl"), 16n, 25n, 23n, 3n],
    [sym("ldr-x"), 0n, 16n, 0n],
    [sym("adr-lbl"), 1n, "a64_fl_alnfilearg"],
    [sym("bl"), "a64_cstr_eq"],
    [sym("cmp-i"), 0n, 0n],
    [sym("bcond"), "eq", ".La_cli_chk_alnmanifest"],
    [sym("add-i"), 23n, 23n, 1n],
    [sym("cmp-r"), 23n, 24n],
    [sym("bcond"), "ge", ".La_cli_bad"],
    [sym("add-r-lsl"), 16n, 25n, 23n, 3n],
    [sym("ldr-x"), 0n, 16n, 0n],
    [sym("bl"), "rt_cli_aln_file_arg"],
    [sym("adr-lbl"), 16n, "rt_cli_call_args"],
    [sym("ldr-x"), 1n, 16n, 0n],
    [sym("bl"), "rt_b_cons"],
    [sym("adr-lbl"), 16n, "rt_cli_call_args"],
    [sym("str-x"), 0n, 16n, 0n],
    [sym("b"), ".La_cli_fl_nx"],
    [sym("lbl"), ".La_cli_chk_alnmanifest"],
    [sym("add-r-lsl"), 16n, 25n, 23n, 3n],
    [sym("ldr-x"), 0n, 16n, 0n],
    [sym("adr-lbl"), 1n, "a64_fl_alnmanifest"],
    [sym("bl"), "a64_cstr_eq"],
    [sym("cmp-i"), 0n, 0n],
    [sym("bcond"), "eq", ".La_cli_chk_out"],
    [sym("add-i"), 23n, 23n, 1n],
    [sym("cmp-r"), 23n, 24n],
    [sym("bcond"), "ge", ".La_cli_bad"],
    [sym("add-r-lsl"), 16n, 25n, 23n, 3n],
    [sym("ldr-x"), 0n, 16n, 0n],
    [sym("bl"), "rt_cli_aln_manifest"],
    [sym("adr-lbl"), 16n, "rt_cli_call_args"],
    [sym("ldr-x"), 1n, 16n, 0n],
    [sym("bl"), "rt_b_cons"],
    [sym("adr-lbl"), 16n, "rt_cli_call_args"],
    [sym("str-x"), 0n, 16n, 0n],
    [sym("b"), ".La_cli_fl_nx"],
    [sym("lbl"), ".La_cli_chk_out"],
    [sym("add-r-lsl"), 16n, 25n, 23n, 3n],
    [sym("ldr-x"), 0n, 16n, 0n],
    [sym("adr-lbl"), 1n, "a64_fl_out"],
    [sym("bl"), "a64_cstr_eq"],
    [sym("cmp-i"), 0n, 0n],
    [sym("bcond"), "eq", ".La_cli_chk_outelf"],
    [sym("add-i"), 23n, 23n, 1n],
    [sym("cmp-r"), 23n, 24n],
    [sym("bcond"), "ge", ".La_cli_bad"],
    [sym("add-r-lsl"), 16n, 25n, 23n, 3n],
    [sym("ldr-x"), 0n, 16n, 0n],
    [sym("adr-lbl"), 16n, "a64_opt_out_cstr"],
    [sym("str-x"), 0n, 16n, 0n],
    [sym("b"), ".La_cli_fl_nx"],
    [sym("lbl"), ".La_cli_chk_outelf"],
    [sym("add-r-lsl"), 16n, 25n, 23n, 3n],
    [sym("ldr-x"), 0n, 16n, 0n],
    [sym("adr-lbl"), 1n, "a64_fl_outelf"],
    [sym("bl"), "a64_cstr_eq"],
    [sym("cmp-i"), 0n, 0n],
    [sym("bcond"), "eq", ".La_cli_chk_outelfhex"],
    [sym("add-i"), 23n, 23n, 1n],
    [sym("cmp-r"), 23n, 24n],
    [sym("bcond"), "ge", ".La_cli_bad"],
    [sym("add-r-lsl"), 16n, 25n, 23n, 3n],
    [sym("ldr-x"), 0n, 16n, 0n],
    [sym("adr-lbl"), 16n, "a64_opt_outelf_cstr"],
    [sym("str-x"), 0n, 16n, 0n],
    [sym("b"), ".La_cli_fl_nx"],
    [sym("lbl"), ".La_cli_chk_outelfhex"],
    [sym("add-r-lsl"), 16n, 25n, 23n, 3n],
    [sym("ldr-x"), 0n, 16n, 0n],
    [sym("adr-lbl"), 1n, "a64_fl_outelfhex"],
    [sym("bl"), "a64_cstr_eq"],
    [sym("cmp-i"), 0n, 0n],
    [sym("bcond"), "eq", ".La_cli_chk_jitaln"],
    [sym("add-i"), 23n, 23n, 1n],
    [sym("cmp-r"), 23n, 24n],
    [sym("bcond"), "ge", ".La_cli_bad"],
    [sym("add-r-lsl"), 16n, 25n, 23n, 3n],
    [sym("ldr-x"), 0n, 16n, 0n],
    [sym("adr-lbl"), 16n, "a64_opt_outelfhex_cstr"],
    [sym("str-x"), 0n, 16n, 0n],
    [sym("b"), ".La_cli_fl_nx"],
    [sym("lbl"), ".La_cli_chk_jitaln"],
    [sym("add-r-lsl"), 16n, 25n, 23n, 3n],
    [sym("ldr-x"), 0n, 16n, 0n],
    [sym("adr-lbl"), 1n, "a64_fl_jitaln"],
    [sym("bl"), "a64_cstr_eq"],
    [sym("cmp-i"), 0n, 0n],
    [sym("bcond"), "eq", ".La_cli_chk_prof"],
    [sym("add-i"), 23n, 23n, 1n],
    [sym("cmp-r"), 23n, 24n],
    [sym("bcond"), "ge", ".La_cli_bad"],
    [sym("add-r-lsl"), 16n, 25n, 23n, 3n],
    [sym("ldr-x"), 0n, 16n, 0n],
    [sym("adr-lbl"), 16n, "a64_opt_jit_cstr"],
    [sym("str-x"), 0n, 16n, 0n],
    [sym("b"), ".La_cli_fl_nx"],
    [sym("lbl"), ".La_cli_chk_prof"],
    [sym("add-r-lsl"), 16n, 25n, 23n, 3n],
    [sym("ldr-x"), 0n, 16n, 0n],
    [sym("adr-lbl"), 1n, "a64_fl_profile"],
    [sym("bl"), "a64_cstr_eq"],
    [sym("cmp-i"), 0n, 0n],
    [sym("bcond"), "eq", ".La_cli_chk_profj"],
    [sym("movz"), 16n, 1n, 0n],
    [sym("adr-lbl"), 17n, "a64_opt_profile"],
    [sym("str-x"), 16n, 17n, 0n],
    [sym("b"), ".La_cli_fl_nx"],
    [sym("lbl"), ".La_cli_chk_profj"],
    [sym("add-r-lsl"), 16n, 25n, 23n, 3n],
    [sym("ldr-x"), 0n, 16n, 0n],
    [sym("adr-lbl"), 1n, "a64_fl_profjson"],
    [sym("bl"), "a64_cstr_eq"],
    [sym("cmp-i"), 0n, 0n],
    [sym("bcond"), "eq", ".La_cli_chk_fmtprog"],
    [sym("movz"), 16n, 1n, 0n],
    [sym("adr-lbl"), 17n, "a64_opt_profile"],
    [sym("str-x"), 16n, 17n, 0n],
    [sym("adr-lbl"), 17n, "a64_opt_profjson"],
    [sym("str-x"), 16n, 17n, 0n],
    [sym("b"), ".La_cli_fl_nx"],
    [sym("lbl"), ".La_cli_chk_fmtprog"],
    [sym("add-r-lsl"), 16n, 25n, 23n, 3n],
    [sym("ldr-x"), 0n, 16n, 0n],
    [sym("adr-lbl"), 1n, "a64_fl_fmtprog"],
    [sym("bl"), "a64_cstr_eq"],
    [sym("cmp-i"), 0n, 0n],
    [sym("bcond"), "eq", ".La_cli_chk_compd"],
    [sym("movz"), 16n, 1n, 0n],
    [sym("adr-lbl"), 17n, "a64_opt_fmtprog"],
    [sym("str-x"), 16n, 17n, 0n],
    [sym("b"), ".La_cli_fl_nx"],
    [sym("lbl"), ".La_cli_chk_compd"],
    [sym("add-r-lsl"), 16n, 25n, 23n, 3n],
    [sym("ldr-x"), 0n, 16n, 0n],
    [sym("adr-lbl"), 1n, "a64_fl_compd"],
    [sym("bl"), "a64_cstr_eq"],
    [sym("cmp-i"), 0n, 0n],
    [sym("bcond"), "eq", ".La_cli_chk_rinit"],
    [sym("movz"), 16n, 1n, 0n],
    [sym("adr-lbl"), 17n, "a64_opt_compd"],
    [sym("str-x"), 16n, 17n, 0n],
    [sym("b"), ".La_cli_fl_nx"],
    [sym("lbl"), ".La_cli_chk_rinit"],
    [sym("add-r-lsl"), 16n, 25n, 23n, 3n],
    [sym("ldr-x"), 0n, 16n, 0n],
    [sym("adr-lbl"), 1n, "a64_fl_rinit"],
    [sym("bl"), "a64_cstr_eq"],
    [sym("cmp-i"), 0n, 0n],
    [sym("bcond"), "eq", ".La_cli_chk_rstep"],
    [sym("add-i"), 23n, 23n, 1n],
    [sym("cmp-r"), 23n, 24n],
    [sym("bcond"), "ge", ".La_cli_bad"],
    [sym("add-r-lsl"), 16n, 25n, 23n, 3n],
    [sym("ldr-x"), 0n, 16n, 0n],
    [sym("adr-lbl"), 16n, "a64_opt_rinit"],
    [sym("str-x"), 0n, 16n, 0n],
    [sym("b"), ".La_cli_fl_nx"],
    [sym("lbl"), ".La_cli_chk_rstep"],
    [sym("add-r-lsl"), 16n, 25n, 23n, 3n],
    [sym("ldr-x"), 0n, 16n, 0n],
    [sym("adr-lbl"), 1n, "a64_fl_rstep"],
    [sym("bl"), "a64_cstr_eq"],
    [sym("cmp-i"), 0n, 0n],
    [sym("bcond"), "eq", ".La_cli_chk_rreply"],
    [sym("add-i"), 23n, 23n, 1n],
    [sym("cmp-r"), 23n, 24n],
    [sym("bcond"), "ge", ".La_cli_bad"],
    [sym("add-r-lsl"), 16n, 25n, 23n, 3n],
    [sym("ldr-x"), 0n, 16n, 0n],
    [sym("adr-lbl"), 16n, "a64_opt_rstep"],
    [sym("str-x"), 0n, 16n, 0n],
    [sym("b"), ".La_cli_fl_nx"],
    [sym("lbl"), ".La_cli_chk_rreply"],
    [sym("add-r-lsl"), 16n, 25n, 23n, 3n],
    [sym("ldr-x"), 0n, 16n, 0n],
    [sym("adr-lbl"), 1n, "a64_fl_rreply"],
    [sym("bl"), "a64_cstr_eq"],
    [sym("cmp-i"), 0n, 0n],
    [sym("bcond"), "eq", ".La_cli_chk_tsep"],
    [sym("add-i"), 23n, 23n, 1n],
    [sym("cmp-r"), 23n, 24n],
    [sym("bcond"), "ge", ".La_cli_bad"],
    [sym("add-r-lsl"), 16n, 25n, 23n, 3n],
    [sym("ldr-x"), 0n, 16n, 0n],
    [sym("adr-lbl"), 16n, "a64_opt_rreply"],
    [sym("str-x"), 0n, 16n, 0n],
    [sym("b"), ".La_cli_fl_nx"],
    [sym("lbl"), ".La_cli_chk_tsep"],
    [sym("add-r-lsl"), 16n, 25n, 23n, 3n],
    [sym("ldr-x"), 0n, 16n, 0n],
    [sym("adr-lbl"), 1n, "a64_fl_tsep"],
    [sym("bl"), "a64_cstr_eq"],
    [sym("cmp-i"), 0n, 0n],
    [sym("bcond"), "eq", ".La_cli_chk_sfile"],
    [sym("add-i"), 23n, 23n, 1n],
    [sym("cmp-r"), 23n, 24n],
    [sym("bcond"), "ge", ".La_cli_bad"],
    [sym("add-r-lsl"), 16n, 25n, 23n, 3n],
    [sym("ldr-x"), 0n, 16n, 0n],
    [sym("adr-lbl"), 16n, "a64_opt_tsep"],
    [sym("str-x"), 0n, 16n, 0n],
    [sym("b"), ".La_cli_fl_nx"],
    [sym("lbl"), ".La_cli_chk_sfile"],
    [sym("add-r-lsl"), 16n, 25n, 23n, 3n],
    [sym("ldr-x"), 0n, 16n, 0n],
    [sym("adr-lbl"), 1n, "a64_fl_sfile"],
    [sym("bl"), "a64_cstr_eq"],
    [sym("cmp-i"), 0n, 0n],
    [sym("bcond"), "eq", ".La_cli_fl_nx"],
    [sym("add-i"), 23n, 23n, 1n],
    [sym("cmp-r"), 23n, 24n],
    [sym("bcond"), "ge", ".La_cli_bad"],
    [sym("add-r-lsl"), 16n, 25n, 23n, 3n],
    [sym("ldr-x"), 0n, 16n, 0n],
    [sym("adr-lbl"), 16n, "a64_opt_sfile"],
    [sym("str-x"), 0n, 16n, 0n],
    [sym("lbl"), ".La_cli_fl_nx"],
    [sym("add-i"), 23n, 23n, 1n],
    [sym("b"), ".La_cli_fl_lp"],
    [sym("lbl"), ".La_cli_fl_dn"],
    [sym("adr-lbl"), 16n, "rt_cli_call_args"],
    [sym("ldr-x"), 0n, 16n, 0n],
    [sym("bl"), "rt_b_reverse"],
    [sym("adr-lbl"), 16n, "rt_cli_call_args"],
    [sym("str-x"), 0n, 16n, 0n],
    [sym("movz"), 25n, 7n, 0n],
    [sym("adr-lbl"), 16n, "a64_opt_compd"],
    [sym("ldr-x"), 0n, 16n, 0n],
    [sym("cmp-i"), 0n, 0n],
    [sym("bcond"), "eq", ".La_cli_chk_dorepl"],
    [sym("bl"), "rt_cli_run_comp_daemon"],
    [sym("b"), ".La_cli_after_call"],
    [sym("lbl"), ".La_cli_chk_dorepl"],
    [sym("adr-lbl"), 16n, "a64_opt_rinit"],
    [sym("ldr-x"), 0n, 16n, 0n],
    [sym("cmp-i"), 0n, 0n],
    [sym("bcond"), "eq", ".La_cli_chk_dojit"],
    [sym("adr-lbl"), 16n, "a64_opt_rstep"],
    [sym("ldr-x"), 1n, 16n, 0n],
    [sym("adr-lbl"), 16n, "a64_opt_rreply"],
    [sym("ldr-x"), 2n, 16n, 0n],
    [sym("adr-lbl"), 16n, "a64_opt_tsep"],
    [sym("ldr-x"), 3n, 16n, 0n],
    [sym("adr-lbl"), 16n, "a64_opt_sfile"],
    [sym("ldr-x"), 4n, 16n, 0n],
    [sym("adr-lbl"), 16n, "a64_opt_raw"],
    [sym("ldr-x"), 5n, 16n, 0n],
    [sym("bl"), "rt_cli_run_repl"],
    [sym("b"), ".La_cli_after_call"],
    [sym("lbl"), ".La_cli_chk_dojit"],
    [sym("adr-lbl"), 16n, "a64_opt_jit_cstr"],
    [sym("ldr-x"), 0n, 16n, 0n],
    [sym("cmp-i"), 0n, 0n],
    [sym("bcond"), "eq", ".La_cli_chk_docall"],
    [sym("bl"), "rt_cli_aln_file_arg"],
    [sym("adr-lbl"), 16n, "a64_opt_call_cstr"],
    [sym("ldr-x"), 1n, 16n, 0n],
    [sym("adr-lbl"), 16n, "rt_cli_call_args"],
    [sym("ldr-x"), 2n, 16n, 0n],
    [sym("bl"), "rt_w2s_jit_cli_exec"],
    [sym("stur-x"), 0n, 29n, -24n],
    [sym("adr-lbl"), 16n, "a64_opt_call_cstr"],
    [sym("ldr-x"), 1n, 16n, 0n],
    [sym("cmp-i"), 1n, 0n],
    [sym("bcond"), "eq", ".La_cli_after_call"],
    [sym("b"), ".La_cli_print_res"],
    [sym("lbl"), ".La_cli_chk_docall"],
    [sym("adr-lbl"), 16n, "a64_opt_call_cstr"],
    [sym("ldr-x"), 1n, 16n, 0n],
    [sym("cmp-i"), 1n, 0n],
    [sym("bcond"), "eq", ".La_cli_after_call"],
    [sym("adr-lbl"), 0n, "xa_exports_table"],
    [sym("bl"), "rt_find_export"],
    [sym("cmp-i"), 0n, 0n],
    [sym("bcond"), "eq", ".La_cli_bad_call"],
    [sym("stur-x"), 0n, 29n, -16n],
    [sym("adr-lbl"), 16n, "a64_opt_bench"],
    [sym("ldr-x"), 23n, 16n, 0n],
    [sym("cmp-i"), 23n, 0n],
    [sym("bcond"), "gt", ".La_cli_have_it"],
    [sym("movz"), 23n, 1n, 0n],
    [sym("lbl"), ".La_cli_have_it"],
    [sym("mov-rr"), 24n, 23n],
    [sym("adr-lbl"), 16n, "a64_opt_bench"],
    [sym("ldr-x"), 0n, 16n, 0n],
    [sym("cmp-i"), 0n, 0n],
    [sym("bcond"), "le", ".La_cli_blp"],
    [sym("movz"), 0n, 1n, 0n],
    [sym("adr-lbl"), 1n, "a64_bench_t0"],
    [sym("movz"), 8n, 113n, 0n],
    [sym("svc"), 0n],
    [sym("lbl"), ".La_cli_blp"],
    [sym("ldur-x"), 0n, 29n, -16n],
    [sym("adr-lbl"), 16n, "rt_cli_call_args"],
    [sym("ldr-x"), 1n, 16n, 0n],
    [sym("bl"), "rt_apply_list"],
    [sym("stur-x"), 0n, 29n, -24n],
    [sym("sub-i"), 23n, 23n, 1n],
    [sym("cmp-i"), 23n, 0n],
    [sym("bcond"), "gt", ".La_cli_blp"],
    [sym("adr-lbl"), 16n, "a64_opt_bench"],
    [sym("ldr-x"), 0n, 16n, 0n],
    [sym("cmp-i"), 0n, 0n],
    [sym("bcond"), "le", ".La_cli_print_res"],
    [sym("movz"), 0n, 1n, 0n],
    [sym("adr-lbl"), 1n, "a64_bench_t1"],
    [sym("movz"), 8n, 113n, 0n],
    [sym("svc"), 0n],
    [sym("adr-lbl"), 16n, "a64_bench_t0"],
    [sym("adr-lbl"), 17n, "a64_bench_t1"],
    [sym("ldr-x"), 0n, 17n, 0n],
    [sym("ldr-x"), 1n, 16n, 0n],
    [sym("sub-r"), 0n, 0n, 1n],
    [sym("movz"), 2n, 51712n, 0n],
    [sym("movk"), 2n, 15258n, 1n],
    [sym("mul"), 0n, 0n, 2n],
    [sym("ldr-x"), 1n, 17n, 8n],
    [sym("ldr-x"), 2n, 16n, 8n],
    [sym("sub-r"), 1n, 1n, 2n],
    [sym("add-r"), 0n, 0n, 1n],
    [sym("movz"), 2n, 1000n, 0n],
    [sym("mul"), 1n, 24n, 2n],
    [sym("udiv"), 0n, 0n, 1n],
    [sym("udiv"), 23n, 0n, 2n],
    [sym("msub"), 24n, 23n, 2n, 0n],
    [sym("movz"), 0n, 2n, 0n],
    [sym("adr-lbl"), 1n, "a64_msg_bench_pfx"],
    [sym("bl"), "a64_write_cstr_raw"],
    [sym("movz"), 0n, 2n, 0n],
    [sym("mov-rr"), 1n, 23n],
    [sym("movz"), 2n, 1n, 0n],
    [sym("bl"), "a64_write_u64"],
    [sym("movz"), 0n, 2n, 0n],
    [sym("adr-lbl"), 1n, "a64_msg_dot"],
    [sym("bl"), "a64_write_cstr_raw"],
    [sym("movz"), 0n, 2n, 0n],
    [sym("mov-rr"), 1n, 24n],
    [sym("movz"), 2n, 3n, 0n],
    [sym("bl"), "a64_write_u64"],
    [sym("movz"), 0n, 2n, 0n],
    [sym("adr-lbl"), 1n, "a64_msg_nl"],
    [sym("bl"), "a64_write_cstr_raw"],
    [sym("lbl"), ".La_cli_print_res"],
    [sym("ldur-x"), 0n, 29n, -24n],
    [sym("adr-lbl"), 16n, "a64_opt_fmtprog"],
    [sym("ldr-x"), 1n, 16n, 0n],
    [sym("cmp-i"), 1n, 0n],
    [sym("bcond"), "eq", ".La_cli_use_raw"],
    [sym("movz"), 1n, 2n, 0n],
    [sym("b"), ".La_cli_raw_ok"],
    [sym("lbl"), ".La_cli_use_raw"],
    [sym("adr-lbl"), 16n, "a64_opt_raw"],
    [sym("ldr-x"), 1n, 16n, 0n],
    [sym("lbl"), ".La_cli_raw_ok"],
    [sym("adr-lbl"), 16n, "a64_opt_out_cstr"],
    [sym("ldr-x"), 2n, 16n, 0n],
    [sym("adr-lbl"), 16n, "a64_opt_outelf_cstr"],
    [sym("ldr-x"), 3n, 16n, 0n],
    [sym("adr-lbl"), 16n, "a64_opt_outelfhex_cstr"],
    [sym("ldr-x"), 4n, 16n, 0n],
    [sym("bl"), "rt_cli_emit_result"],
    [sym("bl"), "rt_w2s_jit_cli_cleanup"],
    [sym("lbl"), ".La_cli_after_call"],
    [sym("adr-lbl"), 16n, "a64_opt_profile"],
    [sym("ldr-x"), 0n, 16n, 0n],
    [sym("adr-lbl"), 16n, "a64_opt_profjson"],
    [sym("ldr-x"), 1n, 16n, 0n],
    [sym("orr-r"), 16n, 0n, 1n],
    [sym("cmp-i"), 16n, 0n],
    [sym("bcond"), "eq", ".La_cli_chk_gcst"],
    [sym("mov-rr"), 0n, 1n],
    [sym("bl"), "rt_print_profile"],
    [sym("lbl"), ".La_cli_chk_gcst"],
    [sym("adr-lbl"), 16n, "a64_opt_gcstats"],
    [sym("ldr-x"), 0n, 16n, 0n],
    [sym("cmp-i"), 0n, 0n],
    [sym("bcond"), "eq", ".La_cli_exit_ret"],
    [sym("movz"), 0n, 2n, 0n],
    [sym("adr-lbl"), 1n, "a64_msg_gccoll_pfx"],
    [sym("bl"), "a64_write_cstr_raw"],
    [sym("ldr-x"), 1n, 28n, 144n],
    [sym("ldr-x"), 2n, 28n, 152n],
    [sym("add-r"), 1n, 1n, 2n],
    [sym("movz"), 0n, 2n, 0n],
    [sym("movz"), 2n, 1n, 0n],
    [sym("bl"), "a64_write_u64"],
    [sym("movz"), 0n, 2n, 0n],
    [sym("adr-lbl"), 1n, "a64_msg_gc_minor"],
    [sym("bl"), "a64_write_cstr_raw"],
    [sym("movz"), 0n, 2n, 0n],
    [sym("ldr-x"), 1n, 28n, 144n],
    [sym("movz"), 2n, 1n, 0n],
    [sym("bl"), "a64_write_u64"],
    [sym("movz"), 0n, 2n, 0n],
    [sym("adr-lbl"), 1n, "a64_msg_gc_major"],
    [sym("bl"), "a64_write_cstr_raw"],
    [sym("movz"), 0n, 2n, 0n],
    [sym("ldr-x"), 1n, 28n, 152n],
    [sym("movz"), 2n, 1n, 0n],
    [sym("bl"), "a64_write_u64"],
    [sym("movz"), 0n, 2n, 0n],
    [sym("adr-lbl"), 1n, "a64_msg_gc_alloc"],
    [sym("bl"), "a64_write_cstr_raw"],
    [sym("ldr-x"), 1n, 28n, 160n],
    [sym("ldr-x"), 2n, 28n, 16n],
    [sym("sub-r"), 3n, 27n, 2n],
    [sym("add-r"), 1n, 1n, 3n],
    [sym("movz"), 0n, 2n, 0n],
    [sym("movz"), 2n, 1n, 0n],
    [sym("bl"), "a64_write_u64"],
    [sym("movz"), 0n, 2n, 0n],
    [sym("adr-lbl"), 1n, "a64_msg_gc_live"],
    [sym("bl"), "a64_write_cstr_raw"],
    [sym("movz"), 0n, 2n, 0n],
    [sym("ldr-x"), 1n, 28n, 168n],
    [sym("movz"), 2n, 1n, 0n],
    [sym("bl"), "a64_write_u64"],
    [sym("movz"), 0n, 2n, 0n],
    [sym("adr-lbl"), 1n, "a64_msg_gc_wswept"],
    [sym("bl"), "a64_write_cstr_raw"],
    [sym("adr-lbl"), 16n, "rt_weak_swept"],
    [sym("ldr-x"), 1n, 16n, 0n],
    [sym("movz"), 0n, 2n, 0n],
    [sym("movz"), 2n, 1n, 0n],
    [sym("bl"), "a64_write_u64"],
    [sym("movz"), 0n, 2n, 0n],
    [sym("adr-lbl"), 1n, "a64_msg_nl"],
    [sym("bl"), "a64_write_cstr_raw"],
    [sym("lbl"), ".La_cli_exit_ret"],
    [sym("and-bm"), 16n, 25n, 0n, 2n],
    [sym("cmp-i"), 16n, 0n],
    [sym("bcond"), "ne", ".La_cli_exit0"],
    [sym("movz"), 16n, 3n, 0n],
    [sym("asrv"), 0n, 25n, 16n],
    [sym("movz"), 8n, 94n, 0n],
    [sym("svc"), 0n],
    [sym("lbl"), ".La_cli_exit0"],
    [sym("movz"), 0n, 0n, 0n],
    [sym("movz"), 8n, 94n, 0n],
    [sym("svc"), 0n],
    [sym("lbl"), ".La_cli_bad_call"],
    [sym("movz"), 0n, 2n, 0n],
    [sym("adr-lbl"), 1n, "a64_msg_bad_call"],
    [sym("bl"), "a64_write_cstr_raw"],
    [sym("movz"), 0n, 1n, 0n],
    [sym("movz"), 8n, 94n, 0n],
    [sym("svc"), 0n],
    [sym("lbl"), ".La_cli_bad"],
    [sym("movz"), 0n, 2n, 0n],
    [sym("adr-lbl"), 1n, "a64_msg_bad_cli"],
    [sym("bl"), "a64_write_cstr_raw"],
    [sym("movz"), 0n, 2n, 0n],
    [sym("movz"), 8n, 94n, 0n],
    [sym("svc"), 0n],
    [sym("lbl"), ".La_m4a_oom"],
    [sym("movz"), 0n, 1n, 0n],
    [sym("movz"), 8n, 94n, 0n],
    [sym("svc"), 0n]
  ];
}

/**
 * Emit hand-written AArch64 low-level runtime trampolines: `rt_gc_entry`, `rt_call_clo`,
 * `rt_call_clo_vec` (fixed tail-jump + variadic counted frame), and `rt_clone_thread` (Linux clone syscall 220).
 */
export function xaBeA64TrampCoreIr(): unknown {
  return [
    [sym("lbl"), "rt_gc_entry"],
    [sym("stp-pre"), 29n, 30n, 31n, -2n],
    [sym("mov-rr"), 29n, 31n],
    [sym("sub-i"), 31n, 31n, 48n],
    [sym("movz"), 16n, 4n, 0n],
    [sym("stur-x"), 16n, 29n, -8n],
    [sym("stur-x"), 19n, 29n, -16n],
    [sym("stur-x"), 20n, 29n, -24n],
    [sym("stur-x"), 21n, 29n, -32n],
    [sym("stur-x"), 22n, 29n, -40n],
    [sym("bl"), "rt_gc_run"],
    [sym("ldur-x"), 19n, 29n, -16n],
    [sym("ldur-x"), 20n, 29n, -24n],
    [sym("ldur-x"), 21n, 29n, -32n],
    [sym("ldur-x"), 22n, 29n, -40n],
    [sym("mov-rr"), 31n, 29n],
    [sym("ldp-post"), 29n, 30n, 31n, 2n],
    [sym("ret")],
    [sym("lbl"), "rt_call_clo"],
    [sym("and-bm"), 16n, 0n, 0n, 2n],
    [sym("cmp-i"), 16n, 4n],
    [sym("bcond"), "ne", "rt_err_notfn"],
    [sym("ldur-x"), 10n, 0n, 4n],
    [sym("ldur-x"), 11n, 0n, 12n],
    [sym("cmn-i"), 11n, 1n],
    [sym("bcond"), "ne", ".La_cclo_fixed"],
    [sym("mov-rr"), 9n, 0n],
    [sym("mov-rr"), 0n, 1n],
    [sym("mov-rr"), 1n, 2n],
    [sym("br"), 10n],
    [sym("lbl"), ".La_cclo_fixed"],
    [sym("cmp-r"), 1n, 11n],
    [sym("bcond"), "ne", "rt_err_arity_clo"],
    [sym("mov-rr"), 9n, 0n],
    [sym("cmp-i"), 1n, 8n],
    [sym("bcond"), "le", ".La_cclo_regs"],
    [sym("sub-i"), 12n, 1n, 8n],
    [sym("cmp-i"), 12n, 1024n],
    [sym("bcond"), "hi", "rt_err_arity"],
    [sym("str-x"), 12n, 28n, 200n],
    [sym("add-i"), 13n, 28n, 512n],
    [sym("add-i"), 14n, 2n, 64n],
    [sym("movz"), 15n, 0n, 0n],
    [sym("lbl"), ".La_cclo_xloop"],
    [sym("cmp-r"), 15n, 12n],
    [sym("bcond"), "cs", ".La_cclo_regs"],
    [sym("add-r-lsl"), 16n, 14n, 15n, 3n],
    [sym("ldr-x"), 17n, 16n, 0n],
    [sym("add-r-lsl"), 16n, 13n, 15n, 3n],
    [sym("str-x"), 17n, 16n, 0n],
    [sym("add-i"), 15n, 15n, 1n],
    [sym("b"), ".La_cclo_xloop"],
    [sym("lbl"), ".La_cclo_regs"],
    [sym("mov-rr"), 12n, 2n],
    [sym("mov-rr"), 13n, 1n],
    [sym("cmp-i"), 13n, 1n],
    [sym("bcond"), "lt", ".La_cclo_go"],
    [sym("ldr-x"), 0n, 12n, 0n],
    [sym("cmp-i"), 13n, 2n],
    [sym("bcond"), "lt", ".La_cclo_go"],
    [sym("ldr-x"), 1n, 12n, 8n],
    [sym("cmp-i"), 13n, 3n],
    [sym("bcond"), "lt", ".La_cclo_go"],
    [sym("ldr-x"), 2n, 12n, 16n],
    [sym("cmp-i"), 13n, 4n],
    [sym("bcond"), "lt", ".La_cclo_go"],
    [sym("ldr-x"), 3n, 12n, 24n],
    [sym("cmp-i"), 13n, 5n],
    [sym("bcond"), "lt", ".La_cclo_go"],
    [sym("ldr-x"), 4n, 12n, 32n],
    [sym("cmp-i"), 13n, 6n],
    [sym("bcond"), "lt", ".La_cclo_go"],
    [sym("ldr-x"), 5n, 12n, 40n],
    [sym("cmp-i"), 13n, 7n],
    [sym("bcond"), "lt", ".La_cclo_go"],
    [sym("ldr-x"), 6n, 12n, 48n],
    [sym("cmp-i"), 13n, 8n],
    [sym("bcond"), "lt", ".La_cclo_go"],
    [sym("ldr-x"), 7n, 12n, 56n],
    [sym("lbl"), ".La_cclo_go"],
    [sym("br"), 10n],
    [sym("lbl"), "rt_tail_guard"],
    [sym("adr-lbl"), 12n, "rt_tail_guard_ret"],
    [sym("cmp-r"), 30n, 12n],
    [sym("bcond"), "ne", ".La_tg_push_new"],
    [sym("cbz"), 11n, ".La_tg_go"],
    [sym("cmp-i"), 11n, 1n],
    [sym("bcond"), "ne", ".La_tg_upd_b"],
    [sym("ldur-x"), 14n, 29n, -16n],
    [sym("movz"), 15n, 65532n, 0n],
    [sym("movk"), 15n, 63n, 1n],
    [sym("and-r"), 13n, 14n, 15n],
    [sym("ubfm"), 13n, 13n, 41n, 40n],
    [sym("ubfm"), 14n, 14n, 22n, 63n],
    [sym("ubfm"), 14n, 14n, 42n, 41n],
    [sym("orr-r"), 14n, 14n, 13n],
    [sym("movz"), 15n, 64n, 1n],
    [sym("orr-r"), 14n, 14n, 15n],
    [sym("stur-x"), 14n, 29n, -16n],
    [sym("b"), ".La_tg_go"],
    [sym("lbl"), ".La_tg_upd_b"],
    [sym("movz"), 13n, 1n, 0n],
    [sym("lslv"), 13n, 13n, 11n],
    [sym("ldur-x"), 14n, 29n, -16n],
    [sym("orr-r"), 14n, 14n, 13n],
    [sym("stur-x"), 14n, 29n, -16n],
    [sym("lbl"), ".La_tg_go"],
    [sym("br"), 10n],
    [sym("lbl"), ".La_tg_push_new"],
    [sym("cbz"), 11n, ".La_tg_push"],
    [sym("cmp-i"), 11n, 1n],
    [sym("bcond"), "ne", ".La_tg_init_b"],
    [sym("movz"), 11n, 64n, 1n],
    [sym("b"), ".La_tg_push"],
    [sym("lbl"), ".La_tg_init_b"],
    [sym("movz"), 13n, 1n, 0n],
    [sym("lslv"), 11n, 13n, 11n],
    [sym("lbl"), ".La_tg_push"],
    [sym("stp-pre"), 29n, 30n, 31n, -2n],
    [sym("mov-rr"), 29n, 31n],
    [sym("sub-i"), 31n, 31n, 16n],
    [sym("movz"), 16n, 0n, 0n],
    [sym("stur-x"), 16n, 29n, -8n],
    [sym("stur-x"), 11n, 29n, -16n],
    [sym("blr"), 10n],
    [sym("lbl"), "rt_tail_guard_ret"],
    [sym("ldur-x"), 14n, 29n, -16n],
    [sym("movz"), 15n, 65532n, 0n],
    [sym("movk"), 15n, 63n, 1n],
    [sym("and-r"), 12n, 14n, 15n],
    [sym("movz"), 11n, 0n, 0n],
    [sym("lbl"), ".La_tg_p1_lp"],
    [sym("cbz"), 12n, ".La_tg_p2"],
    [sym("tbz"), 12n, 0n, ".La_tg_p1_sk"],
    [sym("bl"), "rt_tail_guard_chk"],
    [sym("lbl"), ".La_tg_p1_sk"],
    [sym("ubfm"), 12n, 12n, 1n, 63n],
    [sym("add-i"), 11n, 11n, 1n],
    [sym("b"), ".La_tg_p1_lp"],
    [sym("lbl"), ".La_tg_p2"],
    [sym("tbz"), 14n, 22n, ".La_tg_p3"],
    [sym("movz"), 11n, 1n, 0n],
    [sym("bl"), "rt_tail_guard_chk"],
    [sym("lbl"), ".La_tg_p3"],
    [sym("ubfm"), 12n, 14n, 23n, 63n],
    [sym("movz"), 11n, 0n, 0n],
    [sym("lbl"), ".La_tg_p3_lp"],
    [sym("cbz"), 12n, ".La_tg_done"],
    [sym("tbz"), 12n, 0n, ".La_tg_p3_sk"],
    [sym("bl"), "rt_tail_guard_chk"],
    [sym("lbl"), ".La_tg_p3_sk"],
    [sym("ubfm"), 12n, 12n, 1n, 63n],
    [sym("add-i"), 11n, 11n, 1n],
    [sym("b"), ".La_tg_p3_lp"],
    [sym("lbl"), ".La_tg_done"],
    [sym("str-x"), 31n, 28n, 224n],
    [sym("mov-rr"), 31n, 29n],
    [sym("ldp-post"), 29n, 30n, 31n, 2n],
    [sym("ret")],
    [sym("lbl"), "rt_tail_guard_chk"],
    [sym("str-x"), 31n, 28n, 224n],
    [sym("cbz"), 11n, ".La_tg_ok"],
    [sym("cmp-i"), 11n, 1n],
    [sym("bcond"), "ne", ".La_tg_c6"],
    [sym("and-bm"), 17n, 0n, 0n, 2n],
    [sym("cbz"), 17n, ".La_tg_ok"],
    [sym("b"), "rt_err_i64_val"],
    [sym("lbl"), ".La_tg_c6"],
    [sym("cmp-i"), 11n, 6n],
    [sym("bcond"), "ne", ".La_tg_c17"],
    [sym("cmp-i"), 0n, 7n],
    [sym("bcond"), "eq", ".La_tg_ok"],
    [sym("and-bm"), 17n, 0n, 0n, 2n],
    [sym("cmp-i"), 17n, 1n],
    [sym("bcond"), "eq", ".La_tg_ok"],
    [sym("b"), "rt_err_type"],
    [sym("lbl"), ".La_tg_c17"],
    [sym("cmp-i"), 11n, 17n],
    [sym("bcond"), "ne", ".La_tg_c7"],
    [sym("and-bm"), 17n, 0n, 0n, 2n],
    [sym("cbz"), 17n, ".La_tg_ok"],
    [sym("cmp-i"), 17n, 6n],
    [sym("bcond"), "eq", ".La_tg_ok"],
    [sym("cmp-i"), 17n, 5n],
    [sym("bcond"), "ne", "rt_err_type"],
    [sym("ldur-x"), 17n, 0n, -5n],
    [sym("and-bm"), 17n, 17n, 61n, 4n],
    [sym("cmp-i"), 17n, 216n],
    [sym("bcond"), "eq", ".La_tg_ok"],
    [sym("b"), "rt_err_type"],
    [sym("lbl"), ".La_tg_c7"],
    [sym("cmp-i"), 11n, 7n],
    [sym("bcond"), "ne", ".La_tg_tags"],
    [sym("and-bm"), 17n, 0n, 0n, 2n],
    [sym("cmp-i"), 17n, 5n],
    [sym("bcond"), "ne", "rt_err_type"],
    [sym("ldur-x"), 17n, 0n, -5n],
    [sym("and-bm"), 17n, 17n, 61n, 4n],
    [sym("cmp-i"), 17n, 104n],
    [sym("bcond"), "eq", ".La_tg_ok"],
    [sym("cmp-i"), 17n, 120n],
    [sym("bcond"), "eq", ".La_tg_ok"],
    [sym("cmp-i"), 17n, 152n],
    [sym("bcond"), "eq", ".La_tg_ok"],
    [sym("b"), "rt_err_type"],
    [sym("lbl"), ".La_tg_tags"],
    [sym("and-bm"), 17n, 0n, 0n, 2n],
    [sym("cmp-i"), 11n, 3n],
    [sym("bcond"), "ne", ".La_tg_t4"],
    [sym("cmp-i"), 17n, 2n],
    [sym("bcond"), "eq", ".La_tg_ok"],
    [sym("b"), "rt_err_type"],
    [sym("lbl"), ".La_tg_t4"],
    [sym("cmp-i"), 11n, 4n],
    [sym("bcond"), "ne", ".La_tg_t5"],
    [sym("cmp-i"), 17n, 3n],
    [sym("bcond"), "eq", ".La_tg_ok"],
    [sym("b"), "rt_err_type"],
    [sym("lbl"), ".La_tg_t5"],
    [sym("cmp-i"), 11n, 5n],
    [sym("bcond"), "ne", ".La_tg_t9"],
    [sym("cmp-i"), 17n, 1n],
    [sym("bcond"), "eq", ".La_tg_ok"],
    [sym("b"), "rt_err_type"],
    [sym("lbl"), ".La_tg_t9"],
    [sym("cmp-i"), 11n, 9n],
    [sym("bcond"), "ne", ".La_tg_t18"],
    [sym("cmp-i"), 17n, 4n],
    [sym("bcond"), "eq", ".La_tg_ok"],
    [sym("b"), "rt_err_type"],
    [sym("lbl"), ".La_tg_t18"],
    [sym("cmp-i"), 11n, 18n],
    [sym("bcond"), "ne", ".La_tg_sub"],
    [sym("cmp-i"), 17n, 6n],
    [sym("bcond"), "eq", ".La_tg_ok"],
    [sym("b"), "rt_err_type"],
    [sym("lbl"), ".La_tg_sub"],
    [sym("cmp-i"), 17n, 5n],
    [sym("bcond"), "ne", "rt_err_type"],
    [sym("ldur-x"), 17n, 0n, -5n],
    [sym("and-bm"), 17n, 17n, 61n, 4n],
    [sym("cmp-i"), 11n, 2n],
    [sym("bcond"), "ne", ".La_tg_s8"],
    [sym("cmp-i"), 17n, 216n],
    [sym("bcond"), "eq", ".La_tg_ok"],
    [sym("b"), "rt_err_type"],
    [sym("lbl"), ".La_tg_s8"],
    [sym("cmp-i"), 11n, 8n],
    [sym("bcond"), "ne", ".La_tg_s10"],
    [sym("cmp-i"), 17n, 168n],
    [sym("bcond"), "eq", ".La_tg_ok"],
    [sym("b"), "rt_err_type"],
    [sym("lbl"), ".La_tg_s10"],
    [sym("cmp-i"), 11n, 10n],
    [sym("bcond"), "ne", ".La_tg_s11"],
    [sym("cmp-i"), 17n, 200n],
    [sym("bcond"), "eq", ".La_tg_ok"],
    [sym("b"), "rt_err_type"],
    [sym("lbl"), ".La_tg_s11"],
    [sym("cmp-i"), 11n, 11n],
    [sym("bcond"), "ne", ".La_tg_s12"],
    [sym("cmp-i"), 17n, 72n],
    [sym("bcond"), "eq", ".La_tg_ok"],
    [sym("b"), "rt_err_type"],
    [sym("lbl"), ".La_tg_s12"],
    [sym("cmp-i"), 11n, 12n],
    [sym("bcond"), "ne", ".La_tg_s13"],
    [sym("cmp-i"), 17n, 136n],
    [sym("bcond"), "eq", ".La_tg_ok"],
    [sym("b"), "rt_err_type"],
    [sym("lbl"), ".La_tg_s13"],
    [sym("cmp-i"), 11n, 13n],
    [sym("bcond"), "ne", ".La_tg_s14"],
    [sym("cmp-i"), 17n, 56n],
    [sym("bcond"), "eq", ".La_tg_ok"],
    [sym("b"), "rt_err_type"],
    [sym("lbl"), ".La_tg_s14"],
    [sym("cmp-i"), 11n, 14n],
    [sym("bcond"), "ne", ".La_tg_s15"],
    [sym("cmp-i"), 17n, 88n],
    [sym("bcond"), "eq", ".La_tg_ok"],
    [sym("b"), "rt_err_type"],
    [sym("lbl"), ".La_tg_s15"],
    [sym("cmp-i"), 11n, 15n],
    [sym("bcond"), "ne", ".La_tg_s16"],
    [sym("cmp-i"), 17n, 184n],
    [sym("bcond"), "eq", ".La_tg_ok"],
    [sym("b"), "rt_err_type"],
    [sym("lbl"), ".La_tg_s16"],
    [sym("cmp-i"), 11n, 16n],
    [sym("bcond"), "ne", ".La_tg_s19"],
    [sym("cmp-i"), 17n, 248n],
    [sym("bcond"), "eq", ".La_tg_ok"],
    [sym("b"), "rt_err_type"],
    [sym("lbl"), ".La_tg_s19"],
    [sym("cmp-i"), 11n, 19n],
    [sym("bcond"), "ne", ".La_tg_s20"],
    [sym("cmp-i"), 17n, 176n],
    [sym("bcond"), "eq", ".La_tg_ok"],
    [sym("b"), "rt_err_type"],
    [sym("lbl"), ".La_tg_s20"],
    [sym("cmp-i"), 11n, 20n],
    [sym("bcond"), "ne", ".La_tg_s21"],
    [sym("cmp-i"), 17n, 120n],
    [sym("bcond"), "eq", ".La_tg_ok"],
    [sym("b"), "rt_err_type"],
    [sym("lbl"), ".La_tg_s21"],
    [sym("cmp-i"), 11n, 21n],
    [sym("bcond"), "ne", "rt_err_type"],
    [sym("cmp-i"), 17n, 152n],
    [sym("bcond"), "eq", ".La_tg_ok"],
    [sym("b"), "rt_err_type"],
    [sym("lbl"), ".La_tg_ok"],
    [sym("ret")],
    [sym("lbl"), "rt_call_clo_vec"],
    [sym("and-bm"), 16n, 0n, 0n, 2n],
    [sym("cmp-i"), 16n, 4n],
    [sym("bcond"), "ne", "rt_err_notfn"],
    [sym("and-bm"), 16n, 1n, 0n, 2n],
    [sym("cmp-i"), 16n, 5n],
    [sym("bcond"), "ne", "rt_err_not_vec"],
    [sym("ldur-x"), 16n, 1n, -5n],
    [sym("and-bm"), 16n, 16n, 61n, 4n],
    [sym("cmp-i"), 16n, 104n],
    [sym("bcond"), "ne", "rt_err_not_vec"],
    [sym("ldur-x"), 10n, 0n, 4n],
    [sym("ldur-x"), 11n, 0n, 12n],
    [sym("ldur-x"), 12n, 1n, 3n],
    [sym("add-i"), 13n, 1n, 11n],
    [sym("cmp-i"), 12n, 1032n],
    [sym("bcond"), "hi", "rt_err_arity"],
    [sym("cmn-i"), 11n, 1n],
    [sym("bcond"), "eq", ".La_ccv_var"],
    [sym("cmp-r"), 12n, 11n],
    [sym("bcond"), "ne", ".La_ccv_arerr"],
    [sym("mov-rr"), 9n, 0n],
    [sym("cmp-i"), 12n, 8n],
    [sym("bcond"), "le", ".La_ccv_regs"],
    [sym("sub-i"), 14n, 12n, 8n],
    [sym("str-x"), 14n, 28n, 200n],
    [sym("add-i"), 15n, 28n, 512n],
    [sym("add-i"), 16n, 13n, 64n],
    [sym("movz"), 17n, 0n, 0n],
    [sym("lbl"), ".La_ccv_xlp"],
    [sym("cmp-r"), 17n, 14n],
    [sym("bcond"), "cs", ".La_ccv_regs"],
    [sym("add-r-lsl"), 0n, 16n, 17n, 3n],
    [sym("ldr-x"), 1n, 0n, 0n],
    [sym("add-r-lsl"), 0n, 15n, 17n, 3n],
    [sym("str-x"), 1n, 0n, 0n],
    [sym("add-i"), 17n, 17n, 1n],
    [sym("b"), ".La_ccv_xlp"],
    [sym("lbl"), ".La_ccv_regs"],
    [sym("cmp-i"), 12n, 1n],
    [sym("bcond"), "lt", ".La_ccv_go"],
    [sym("ldr-x"), 0n, 13n, 0n],
    [sym("cmp-i"), 12n, 2n],
    [sym("bcond"), "lt", ".La_ccv_go"],
    [sym("ldr-x"), 1n, 13n, 8n],
    [sym("cmp-i"), 12n, 3n],
    [sym("bcond"), "lt", ".La_ccv_go"],
    [sym("ldr-x"), 2n, 13n, 16n],
    [sym("cmp-i"), 12n, 4n],
    [sym("bcond"), "lt", ".La_ccv_go"],
    [sym("ldr-x"), 3n, 13n, 24n],
    [sym("cmp-i"), 12n, 5n],
    [sym("bcond"), "lt", ".La_ccv_go"],
    [sym("ldr-x"), 4n, 13n, 32n],
    [sym("cmp-i"), 12n, 6n],
    [sym("bcond"), "lt", ".La_ccv_go"],
    [sym("ldr-x"), 5n, 13n, 40n],
    [sym("cmp-i"), 12n, 7n],
    [sym("bcond"), "lt", ".La_ccv_go"],
    [sym("ldr-x"), 6n, 13n, 48n],
    [sym("cmp-i"), 12n, 8n],
    [sym("bcond"), "lt", ".La_ccv_go"],
    [sym("ldr-x"), 7n, 13n, 56n],
    [sym("lbl"), ".La_ccv_go"],
    [sym("br"), 10n],
    [sym("lbl"), ".La_ccv_arerr"],
    [sym("mov-rr"), 1n, 12n],
    [sym("b"), "rt_err_arity_clo"],
    [sym("lbl"), ".La_ccv_var"],
    [sym("orr-bm"), 14n, 12n, 0n, 0n],
    [sym("add-i"), 15n, 14n, 1n],
    [sym("movz"), 16n, 3n, 0n],
    [sym("lslv"), 15n, 15n, 16n],
    [sym("ldr-x"), 16n, 28n, 504n],
    [sym("cmp-i"), 16n, 0n],
    [sym("bcond"), "eq", ".La_ccv_stk_ok"],
    [sym("add-i"), 16n, 16n, 16n],
    [sym("add-r"), 16n, 16n, 15n],
    [sym("cmp-sp"), 31n, 16n],
    [sym("bcond"), "ls", "rt_sb_stack_err"],
    [sym("lbl"), ".La_ccv_stk_ok"],
    [sym("stp-pre"), 29n, 30n, 31n, -2n],
    [sym("mov-rr"), 29n, 31n],
    [sym("sub-ext"), 31n, 31n, 15n],
    [sym("stur-x"), 14n, 29n, -8n],
    [sym("movz"), 16n, 7n, 0n],
    [sym("stur-x"), 16n, 29n, -16n],
    [sym("movz"), 15n, 0n, 0n],
    [sym("lbl"), ".La_ccv_vlp"],
    [sym("cmp-r"), 15n, 12n],
    [sym("bcond"), "cs", ".La_ccv_vcall"],
    [sym("add-r-lsl"), 16n, 13n, 15n, 3n],
    [sym("ldr-x"), 17n, 16n, 0n],
    [sym("movz"), 16n, 3n, 0n],
    [sym("lslv"), 16n, 15n, 16n],
    [sym("add-ext"), 16n, 31n, 16n],
    [sym("str-x"), 17n, 16n, 0n],
    [sym("add-i"), 15n, 15n, 1n],
    [sym("b"), ".La_ccv_vlp"],
    [sym("lbl"), ".La_ccv_vcall"],
    [sym("mov-rr"), 9n, 0n],
    [sym("mov-rr"), 0n, 12n],
    [sym("mov-rr"), 1n, 31n],
    [sym("blr"), 10n],
    [sym("ldr-x"), 16n, 28n, 224n],
    [sym("cmp-r"), 16n, 29n],
    [sym("bcond"), "ne", ".La_ccv_nomv"],
    [sym("ldr-x"), 16n, 29n, 0n],
    [sym("str-x"), 16n, 28n, 224n],
    [sym("lbl"), ".La_ccv_nomv"],
    [sym("mov-rr"), 31n, 29n],
    [sym("ldp-post"), 29n, 30n, 31n, 2n],
    [sym("ret")],
    [sym("lbl"), "rt_clone_thread"],
    [sym("and-bm"), 2n, 2n, 60n, 59n],
    [sym("sub-i"), 9n, 2n, 32n],
    [sym("str-x"), 0n, 9n, 0n],
    [sym("str-x"), 1n, 9n, 8n],
    [sym("str-x"), 3n, 9n, 16n],
    [sym("str-x"), 31n, 9n, 24n],
    [sym("movz"), 0n, 3840n, 0n],
    [sym("movk"), 0n, 5n, 1n],
    [sym("mov-rr"), 1n, 9n],
    [sym("movz"), 2n, 0n, 0n],
    [sym("movz"), 3n, 0n, 0n],
    [sym("movz"), 4n, 0n, 0n],
    [sym("movz"), 8n, 220n, 0n],
    [sym("svc"), 0n],
    [sym("cmp-i"), 0n, 0n],
    [sym("bcond"), "eq", ".La_clone_child"],
    [sym("ret")],
    [sym("lbl"), ".La_clone_child"],
    [sym("ldr-x"), 9n, 31n, 0n],
    [sym("ldr-x"), 0n, 31n, 8n],
    [sym("ldr-x"), 28n, 31n, 16n],
    [sym("add-i"), 31n, 31n, 32n],
    [sym("msr-tpidr"), 28n],
    [sym("str-x"), 28n, 28n, 0n],
    [sym("movz"), 29n, 0n, 0n],
    [sym("movz"), 19n, 7n, 0n],
    [sym("movz"), 20n, 7n, 0n],
    [sym("movz"), 21n, 7n, 0n],
    [sym("movz"), 22n, 7n, 0n],
    [sym("ldr-x"), 27n, 28n, 16n],
    [sym("ldr-x"), 26n, 28n, 24n],
    [sym("ldr-x"), 16n, 28n, 504n],
    [sym("cmp-i"), 16n, 0n],
    [sym("bcond"), "ne", ".La_clone_sg_ok"],
    [sym("sub-i12"), 16n, 31n, 64n],
    [sym("str-x"), 16n, 28n, 504n],
    [sym("lbl"), ".La_clone_sg_ok"],
    [sym("blr"), 9n],
    [sym("movz"), 0n, 0n, 0n],
    [sym("movz"), 8n, 93n, 0n],
    [sym("svc"), 0n]
  ];
}

/**
 * Emit AArch64 error-boundary and non-local return trampolines: `rt_b_xa_try`, `rt_try_catch`,
 * `rt_bad_ret`, and `rt_unwind_return` (saving/restoring callee regs, catch barrier, and arena depth).
 */
export function xaBeA64TrampTryIr(): unknown {
  return [
    [sym("lbl"), "rt_b_xa_try"],
    [sym("ldr-x"), 16n, 28n, 320n],
    [sym("cmp-i"), 16n, 0n],
    [sym("bcond"), "eq", ".La_try_mok"],
    [sym("cmp-i"), 16n, 3n],
    [sym("bcond"), "ne", ".La_try_nested_err"],
    [sym("lbl"), ".La_try_mok"],
    [sym("and-bm"), 16n, 0n, 0n, 2n],
    [sym("cmp-i"), 16n, 4n],
    [sym("bcond"), "ne", ".La_try_notfn"],
    [sym("ldr-x"), 16n, 28n, 504n],
    [sym("cmp-sp"), 31n, 16n],
    [sym("bcond"), "ls", "rt_sb_stack_err"],
    [sym("stp-pre"), 29n, 30n, 31n, -2n],
    [sym("mov-rr"), 29n, 31n],
    [sym("sub-i"), 31n, 31n, 320n],
    [sym("movz"), 16n, 6n, 0n],
    [sym("stur-x"), 16n, 29n, -8n],
    [sym("stur-x"), 19n, 29n, -16n],
    [sym("stur-x"), 20n, 29n, -24n],
    [sym("stur-x"), 21n, 29n, -32n],
    [sym("stur-x"), 22n, 29n, -40n],
    [sym("stur-x"), 0n, 29n, -48n],
    [sym("movz"), 16n, 7n, 0n],
    [sym("stur-x"), 16n, 29n, -56n],
    [sym("stur-x"), 23n, 29n, -64n],
    [sym("stur-x"), 24n, 29n, -72n],
    [sym("stur-x"), 25n, 29n, -80n],
    [sym("stur-d"), 8n, 29n, -88n],
    [sym("stur-d"), 9n, 29n, -96n],
    [sym("stur-d"), 10n, 29n, -104n],
    [sym("stur-d"), 11n, 29n, -112n],
    [sym("stur-d"), 12n, 29n, -120n],
    [sym("stur-d"), 13n, 29n, -128n],
    [sym("stur-d"), 14n, 29n, -136n],
    [sym("stur-d"), 15n, 29n, -144n],
    [sym("ldr-x"), 16n, 28n, 320n],
    [sym("stur-x"), 16n, 29n, -152n],
    [sym("ldr-x"), 16n, 28n, 344n],
    [sym("stur-x"), 16n, 29n, -160n],
    [sym("ldr-x"), 16n, 28n, 352n],
    [sym("stur-x"), 16n, 29n, -168n],
    [sym("ldr-x"), 16n, 28n, 360n],
    [sym("stur-x"), 16n, 29n, -176n],
    [sym("ldr-x"), 16n, 28n, 376n],
    [sym("stur-x"), 16n, 29n, -184n],
    [sym("ldr-x"), 16n, 28n, 384n],
    [sym("stur-x"), 16n, 29n, -192n],
    [sym("ldr-x"), 16n, 28n, 392n],
    [sym("stur-x"), 16n, 29n, -200n],
    [sym("ldr-x"), 16n, 28n, 208n],
    [sym("stur-x"), 16n, 29n, -208n],
    [sym("ldr-x"), 16n, 28n, 224n],
    [sym("stur-x"), 16n, 29n, -216n],
    [sym("ldr-x"), 16n, 28n, 504n],
    [sym("stur-x"), 16n, 29n, -224n],
    [sym("ldr-x"), 16n, 28n, 496n],
    [sym("stur-x"), 16n, 29n, -240n],
    [sym("add-i12"), 17n, 28n, 15n],
    [sym("ldr-x"), 16n, 17n, 4056n],
    [sym("stur-x"), 16n, 29n, -232n],
    [sym("ldr-x"), 16n, 17n, 1960n],
    [sym("str-x"), 16n, 31n, 0n],
    [sym("ldr-x"), 16n, 17n, 4088n],
    [sym("str-x"), 16n, 31n, 8n],
    [sym("ldr-x"), 16n, 17n, 1968n],
    [sym("str-x"), 16n, 31n, 24n],
    [sym("add-i12"), 17n, 28n, 17n],
    [sym("ldr-x"), 16n, 17n, 64n],
    [sym("str-x"), 16n, 31n, 16n],
    [sym("ldr-x"), 16n, 17n, 24n],
    [sym("str-x"), 16n, 31n, 32n],
    [sym("ldr-x"), 16n, 17n, 32n],
    [sym("str-x"), 16n, 31n, 40n],
    [sym("ldr-x"), 16n, 17n, 40n],
    [sym("str-x"), 16n, 31n, 48n],
    [sym("ldr-x"), 16n, 17n, 48n],
    [sym("str-x"), 16n, 31n, 56n],
    [sym("ldr-x"), 16n, 17n, 56n],
    [sym("str-x"), 16n, 31n, 64n],
    [sym("ldr-x"), 9n, 28n, 208n],
    [sym("cmp-i"), 9n, 0n],
    [sym("bcond"), "eq", ".La_try_cb_zero"],
    [sym("add-i"), 10n, 9n, 32n],
    [sym("add-i12"), 11n, 28n, 15n],
    [sym("add-i"), 11n, 11n, 1952n],
    [sym("cmp-r"), 10n, 11n],
    [sym("bcond"), "ne", ".La_try_cb_nj"],
    [sym("add-i12"), 10n, 28n, 16n],
    [sym("add-i"), 10n, 10n, 1088n],
    [sym("b"), ".La_try_cb_push"],
    [sym("lbl"), ".La_try_cb_nj"],
    [sym("add-i12"), 11n, 28n, 17n],
    [sym("cmp-r"), 10n, 11n],
    [sym("bcond"), "cs", "rt_err_catch_depth"],
    [sym("b"), ".La_try_cb_push"],
    [sym("lbl"), ".La_try_cb_zero"],
    [sym("add-i12"), 10n, 28n, 2n],
    [sym("add-i"), 10n, 10n, 512n],
    [sym("lbl"), ".La_try_cb_push"],
    [sym("str-x"), 9n, 10n, 0n],
    [sym("str-x"), 29n, 10n, 8n],
    [sym("mov-rr"), 16n, 31n],
    [sym("str-x"), 16n, 10n, 16n],
    [sym("adr-lbl"), 16n, "rt_bad_ret"],
    [sym("str-x"), 16n, 10n, 24n],
    [sym("str-x"), 10n, 28n, 208n],
    [sym("str-x"), 29n, 28n, 344n],
    [sym("mov-rr"), 16n, 31n],
    [sym("str-x"), 16n, 28n, 352n],
    [sym("adr-lbl"), 16n, "rt_try_catch"],
    [sym("str-x"), 16n, 28n, 360n],
    [sym("str-x"), 23n, 28n, 376n],
    [sym("str-x"), 24n, 28n, 384n],
    [sym("str-x"), 25n, 28n, 392n],
    [sym("add-i12"), 17n, 28n, 17n],
    [sym("str-x"), 31n, 17n, 24n],
    [sym("str-x"), 31n, 17n, 32n],
    [sym("str-x"), 31n, 17n, 40n],
    [sym("str-x"), 31n, 17n, 48n],
    [sym("str-x"), 31n, 17n, 56n],
    [sym("str-x"), 31n, 17n, 64n],
    [sym("ldr-x"), 16n, 28n, 400n],
    [sym("add-i12"), 17n, 28n, 15n],
    [sym("str-x"), 16n, 17n, 1968n],
    [sym("sub-i12"), 16n, 31n, 256n],
    [sym("mov-rr"), 17n, 31n],
    [sym("cmp-r"), 16n, 17n],
    [sym("bcond"), "cc", ".La_try_nw"],
    [sym("movz"), 16n, 0n, 0n],
    [sym("lbl"), ".La_try_nw"],
    [sym("ldr-x"), 17n, 28n, 504n],
    [sym("cmp-i"), 17n, 0n],
    [sym("bcond"), "eq", ".La_try_fok"],
    [sym("cmp-r"), 16n, 17n],
    [sym("bcond"), "cs", ".La_try_fok"],
    [sym("mov-rr"), 16n, 17n],
    [sym("lbl"), ".La_try_fok"],
    [sym("str-x"), 16n, 28n, 504n],
    [sym("movz"), 16n, 3n, 0n],
    [sym("str-x"), 16n, 28n, 320n],
    [sym("ldur-x"), 0n, 29n, -48n],
    [sym("movz"), 1n, 0n, 0n],
    [sym("mov-rr"), 2n, 31n],
    [sym("bl"), "rt_call_clo"],
    [sym("stur-x"), 0n, 29n, -48n],
    [sym("ldur-x"), 16n, 29n, -152n],
    [sym("str-x"), 16n, 28n, 320n],
    [sym("ldur-x"), 16n, 29n, -160n],
    [sym("str-x"), 16n, 28n, 344n],
    [sym("ldur-x"), 16n, 29n, -168n],
    [sym("str-x"), 16n, 28n, 352n],
    [sym("ldur-x"), 16n, 29n, -176n],
    [sym("str-x"), 16n, 28n, 360n],
    [sym("ldur-x"), 16n, 29n, -184n],
    [sym("str-x"), 16n, 28n, 376n],
    [sym("ldur-x"), 16n, 29n, -192n],
    [sym("str-x"), 16n, 28n, 384n],
    [sym("ldur-x"), 16n, 29n, -200n],
    [sym("str-x"), 16n, 28n, 392n],
    [sym("ldur-x"), 16n, 29n, -208n],
    [sym("str-x"), 16n, 28n, 208n],
    [sym("ldur-x"), 16n, 29n, -216n],
    [sym("str-x"), 16n, 28n, 224n],
    [sym("ldur-x"), 16n, 29n, -224n],
    [sym("str-x"), 16n, 28n, 504n],
    [sym("ldur-x"), 16n, 29n, -240n],
    [sym("str-x"), 16n, 28n, 496n],
    [sym("add-i12"), 17n, 28n, 15n],
    [sym("ldr-x"), 16n, 31n, 0n],
    [sym("str-x"), 16n, 17n, 1960n],
    [sym("ldr-x"), 16n, 31n, 8n],
    [sym("str-x"), 16n, 17n, 4088n],
    [sym("ldr-x"), 16n, 31n, 24n],
    [sym("str-x"), 16n, 17n, 1968n],
    [sym("add-i12"), 17n, 28n, 17n],
    [sym("ldr-x"), 16n, 31n, 16n],
    [sym("str-x"), 16n, 17n, 64n],
    [sym("ldr-x"), 16n, 31n, 32n],
    [sym("str-x"), 16n, 17n, 24n],
    [sym("ldr-x"), 16n, 31n, 40n],
    [sym("str-x"), 16n, 17n, 32n],
    [sym("ldr-x"), 16n, 31n, 48n],
    [sym("str-x"), 16n, 17n, 40n],
    [sym("ldr-x"), 16n, 31n, 56n],
    [sym("str-x"), 16n, 17n, 48n],
    [sym("ldr-x"), 16n, 31n, 64n],
    [sym("str-x"), 16n, 17n, 56n],
    [sym("str-x"), 31n, 28n, 200n],
    [sym("adr-lbl"), 0n, "a64_str_ok_raw"],
    [sym("movz"), 1n, 2n, 0n],
    [sym("bl"), "rt_intern_buf"],
    [sym("stur-x"), 0n, 29n, -56n],
    [sym("b"), ".La_try_mkvec"],
    [sym("lbl"), "rt_try_catch"],
    [sym("ldr-x"), 29n, 28n, 344n],
    [sym("ldr-x"), 16n, 28n, 352n],
    [sym("mov-rr"), 31n, 16n],
    [sym("ldur-x"), 19n, 29n, -16n],
    [sym("ldur-x"), 20n, 29n, -24n],
    [sym("ldur-x"), 21n, 29n, -32n],
    [sym("ldur-x"), 22n, 29n, -40n],
    [sym("stur-x"), 0n, 29n, -48n],
    [sym("ldur-x"), 16n, 29n, -152n],
    [sym("str-x"), 16n, 28n, 320n],
    [sym("ldur-x"), 16n, 29n, -160n],
    [sym("str-x"), 16n, 28n, 344n],
    [sym("ldur-x"), 16n, 29n, -168n],
    [sym("str-x"), 16n, 28n, 352n],
    [sym("ldur-x"), 16n, 29n, -176n],
    [sym("str-x"), 16n, 28n, 360n],
    [sym("ldur-x"), 16n, 29n, -184n],
    [sym("str-x"), 16n, 28n, 376n],
    [sym("ldur-x"), 16n, 29n, -192n],
    [sym("str-x"), 16n, 28n, 384n],
    [sym("ldur-x"), 16n, 29n, -200n],
    [sym("str-x"), 16n, 28n, 392n],
    [sym("ldur-x"), 16n, 29n, -208n],
    [sym("str-x"), 16n, 28n, 208n],
    [sym("ldur-x"), 16n, 29n, -216n],
    [sym("str-x"), 16n, 28n, 224n],
    [sym("ldur-x"), 16n, 29n, -224n],
    [sym("str-x"), 16n, 28n, 504n],
    [sym("ldur-x"), 16n, 29n, -240n],
    [sym("str-x"), 16n, 28n, 496n],
    [sym("add-i12"), 17n, 28n, 15n],
    [sym("ldr-x"), 16n, 31n, 0n],
    [sym("str-x"), 16n, 17n, 1960n],
    [sym("ldr-x"), 16n, 31n, 8n],
    [sym("str-x"), 16n, 17n, 4088n],
    [sym("ldr-x"), 16n, 31n, 24n],
    [sym("str-x"), 16n, 17n, 1968n],
    [sym("add-i12"), 17n, 28n, 17n],
    [sym("ldr-x"), 16n, 31n, 16n],
    [sym("str-x"), 16n, 17n, 64n],
    [sym("ldr-x"), 16n, 31n, 32n],
    [sym("str-x"), 16n, 17n, 24n],
    [sym("ldr-x"), 16n, 31n, 40n],
    [sym("str-x"), 16n, 17n, 32n],
    [sym("ldr-x"), 16n, 31n, 48n],
    [sym("str-x"), 16n, 17n, 40n],
    [sym("ldr-x"), 16n, 31n, 56n],
    [sym("str-x"), 16n, 17n, 48n],
    [sym("ldr-x"), 16n, 31n, 64n],
    [sym("str-x"), 16n, 17n, 56n],
    [sym("str-x"), 31n, 28n, 200n],
    [sym("add-i12"), 16n, 28n, 15n],
    [sym("ldr-x"), 16n, 16n, 4056n],
    [sym("ldur-x"), 17n, 29n, -232n],
    [sym("cmp-r"), 16n, 17n],
    [sym("bcond"), "ls", ".La_try_noar"],
    [sym("mov-rr"), 0n, 29n],
    [sym("movz"), 1n, 0n, 0n],
    [sym("bl"), "rt_arena_unwind_to"],
    [sym("lbl"), ".La_try_noar"],
    [sym("adr-lbl"), 0n, "a64_str_err_raw"],
    [sym("movz"), 1n, 3n, 0n],
    [sym("bl"), "rt_intern_buf"],
    [sym("stur-x"), 0n, 29n, -56n],
    [sym("lbl"), ".La_try_mkvec"],
    [sym("movz"), 0n, 2n, 0n],
    [sym("sub-i"), 1n, 29n, 56n],
    [sym("bl"), "rt_b_vec"],
    [sym("ldur-x"), 19n, 29n, -16n],
    [sym("ldur-x"), 20n, 29n, -24n],
    [sym("ldur-x"), 21n, 29n, -32n],
    [sym("ldur-x"), 22n, 29n, -40n],
    [sym("ldur-x"), 23n, 29n, -64n],
    [sym("ldur-x"), 24n, 29n, -72n],
    [sym("ldur-x"), 25n, 29n, -80n],
    [sym("ldur-d"), 8n, 29n, -88n],
    [sym("ldur-d"), 9n, 29n, -96n],
    [sym("ldur-d"), 10n, 29n, -104n],
    [sym("ldur-d"), 11n, 29n, -112n],
    [sym("ldur-d"), 12n, 29n, -120n],
    [sym("ldur-d"), 13n, 29n, -128n],
    [sym("ldur-d"), 14n, 29n, -136n],
    [sym("ldur-d"), 15n, 29n, -144n],
    [sym("mov-rr"), 31n, 29n],
    [sym("ldp-post"), 29n, 30n, 31n, 2n],
    [sym("ret")],
    [sym("lbl"), ".La_try_notfn"],
    [sym("adr-lbl"), 0n, "a64_d_msg_bad_try"],
    [sym("add-i"), 0n, 0n, 2n],
    [sym("b"), "rt_fatal_str"],
    [sym("lbl"), ".La_try_nested_err"],
    [sym("adr-lbl"), 0n, "a64_d_msg_sb_try"],
    [sym("add-i"), 0n, 0n, 2n],
    [sym("b"), "rt_fatal_str"],
    [sym("lbl"), "rt_bad_ret"],
    [sym("adr-lbl"), 0n, "a64_d_msg_bad_ret"],
    [sym("add-i"), 0n, 0n, 2n],
    [sym("b"), "rt_fatal_str"],
    [sym("lbl"), "rt_unwind_return"],
    [sym("ldr-x"), 9n, 28n, 208n],
    [sym("cmp-i"), 9n, 0n],
    [sym("bcond"), "eq", "rt_bad_ret"],
    [sym("add-i12"), 16n, 28n, 15n],
    [sym("ldr-x"), 16n, 16n, 4056n],
    [sym("cmp-i"), 16n, 0n],
    [sym("bcond"), "eq", ".La_ur_noarena"],
    [sym("stp-pre"), 0n, 9n, 31n, -2n],
    [sym("ldr-x"), 0n, 9n, 8n],
    [sym("mov-rr"), 1n, 9n],
    [sym("bl"), "rt_arena_unwind_to"],
    [sym("ldp-post"), 0n, 9n, 31n, 2n],
    [sym("lbl"), ".La_ur_noarena"],
    [sym("ldr-x"), 10n, 9n, 0n],
    [sym("str-x"), 10n, 28n, 208n],
    [sym("ldr-x"), 29n, 9n, 8n],
    [sym("ldr-x"), 16n, 9n, 16n],
    [sym("mov-rr"), 31n, 16n],
    [sym("str-x"), 31n, 28n, 224n],
    [sym("ldr-x"), 16n, 9n, 24n],
    [sym("br"), 16n]
  ];
}

/**
 * Emit AArch64 JIT/sandbox invocation and unwind trampolines: `rt_jit_invoke_tramp` (raw + sandboxed modes
 * with fuel/memory/stack isolation), `rt_sb_catch_a64`, and `rt_sb_longjmp`.
 */
export function xaBeA64TrampSbIr(): unknown {
  return [
    [sym("lbl"), "rt_jit_invoke_tramp"],
    [sym("cmp-i"), 3n, 0n],
    [sym("bcond"), "ne", ".La_jit_sb"],
    [sym("mov-rr"), 9n, 0n],
    [sym("mov-rr"), 13n, 1n],
    [sym("mov-rr"), 12n, 2n],
    [sym("cmp-i"), 13n, 8n],
    [sym("bcond"), "le", ".La_jit0_regs"],
    [sym("sub-i"), 14n, 13n, 8n],
    [sym("cmp-i"), 14n, 1024n],
    [sym("bcond"), "hi", "rt_err_arity"],
    [sym("str-x"), 14n, 28n, 200n],
    [sym("add-i"), 15n, 28n, 512n],
    [sym("add-i"), 16n, 12n, 64n],
    [sym("movz"), 17n, 0n, 0n],
    [sym("lbl"), ".La_jit0_xlp"],
    [sym("cmp-r"), 17n, 14n],
    [sym("bcond"), "cs", ".La_jit0_regs"],
    [sym("add-r-lsl"), 0n, 16n, 17n, 3n],
    [sym("ldr-x"), 1n, 0n, 0n],
    [sym("add-r-lsl"), 0n, 15n, 17n, 3n],
    [sym("str-x"), 1n, 0n, 0n],
    [sym("add-i"), 17n, 17n, 1n],
    [sym("b"), ".La_jit0_xlp"],
    [sym("lbl"), ".La_jit0_regs"],
    [sym("cmp-i"), 13n, 1n],
    [sym("bcond"), "lt", ".La_jit0_go"],
    [sym("ldr-x"), 0n, 12n, 0n],
    [sym("cmp-i"), 13n, 2n],
    [sym("bcond"), "lt", ".La_jit0_go"],
    [sym("ldr-x"), 1n, 12n, 8n],
    [sym("cmp-i"), 13n, 3n],
    [sym("bcond"), "lt", ".La_jit0_go"],
    [sym("ldr-x"), 2n, 12n, 16n],
    [sym("cmp-i"), 13n, 4n],
    [sym("bcond"), "lt", ".La_jit0_go"],
    [sym("ldr-x"), 3n, 12n, 24n],
    [sym("cmp-i"), 13n, 5n],
    [sym("bcond"), "lt", ".La_jit0_go"],
    [sym("ldr-x"), 4n, 12n, 32n],
    [sym("cmp-i"), 13n, 6n],
    [sym("bcond"), "lt", ".La_jit0_go"],
    [sym("ldr-x"), 5n, 12n, 40n],
    [sym("cmp-i"), 13n, 7n],
    [sym("bcond"), "lt", ".La_jit0_go"],
    [sym("ldr-x"), 6n, 12n, 48n],
    [sym("cmp-i"), 13n, 8n],
    [sym("bcond"), "lt", ".La_jit0_go"],
    [sym("ldr-x"), 7n, 12n, 56n],
    [sym("lbl"), ".La_jit0_go"],
    [sym("br"), 9n],
    [sym("lbl"), ".La_jit_sb"],
    [sym("ldr-x"), 16n, 28n, 504n],
    [sym("cmp-sp"), 31n, 16n],
    [sym("bcond"), "ls", "rt_sb_stack_err"],
    [sym("stp-pre"), 29n, 30n, 31n, -2n],
    [sym("mov-rr"), 29n, 31n],
    [sym("sub-i"), 31n, 31n, 336n],
    [sym("movz"), 16n, 6n, 0n],
    [sym("stur-x"), 16n, 29n, -8n],
    [sym("stur-x"), 19n, 29n, -16n],
    [sym("stur-x"), 20n, 29n, -24n],
    [sym("stur-x"), 21n, 29n, -32n],
    [sym("stur-x"), 22n, 29n, -40n],
    [sym("movz"), 16n, 7n, 0n],
    [sym("stur-x"), 16n, 29n, -48n],
    [sym("stur-x"), 16n, 29n, -56n],
    [sym("stur-x"), 23n, 29n, -64n],
    [sym("stur-x"), 24n, 29n, -72n],
    [sym("stur-x"), 25n, 29n, -80n],
    [sym("stur-d"), 8n, 29n, -88n],
    [sym("stur-d"), 9n, 29n, -96n],
    [sym("stur-d"), 10n, 29n, -104n],
    [sym("stur-d"), 11n, 29n, -112n],
    [sym("stur-d"), 12n, 29n, -120n],
    [sym("stur-d"), 13n, 29n, -128n],
    [sym("stur-d"), 14n, 29n, -136n],
    [sym("stur-d"), 15n, 29n, -144n],
    [sym("ldr-x"), 16n, 28n, 320n],
    [sym("stur-x"), 16n, 29n, -152n],
    [sym("ldr-x"), 16n, 28n, 344n],
    [sym("stur-x"), 16n, 29n, -160n],
    [sym("ldr-x"), 16n, 28n, 352n],
    [sym("stur-x"), 16n, 29n, -168n],
    [sym("ldr-x"), 16n, 28n, 360n],
    [sym("stur-x"), 16n, 29n, -176n],
    [sym("ldr-x"), 16n, 28n, 376n],
    [sym("stur-x"), 16n, 29n, -184n],
    [sym("ldr-x"), 16n, 28n, 384n],
    [sym("stur-x"), 16n, 29n, -192n],
    [sym("ldr-x"), 16n, 28n, 392n],
    [sym("stur-x"), 16n, 29n, -200n],
    [sym("ldr-x"), 16n, 28n, 208n],
    [sym("stur-x"), 16n, 29n, -208n],
    [sym("ldr-x"), 16n, 28n, 224n],
    [sym("stur-x"), 16n, 29n, -216n],
    [sym("ldr-x"), 16n, 28n, 496n],
    [sym("stur-x"), 16n, 29n, -224n],
    [sym("ldr-x"), 16n, 28n, 504n],
    [sym("stur-x"), 16n, 29n, -232n],
    [sym("add-i12"), 16n, 28n, 15n],
    [sym("ldr-x"), 16n, 16n, 4056n],
    [sym("stur-x"), 16n, 29n, -240n],
    [sym("ldr-x"), 16n, 28n, 368n],
    [sym("stur-x"), 16n, 29n, -248n],
    [sym("str-x"), 0n, 31n, 0n],
    [sym("str-x"), 1n, 31n, 8n],
    [sym("str-x"), 2n, 31n, 16n],
    [sym("str-x"), 3n, 31n, 24n],
    [sym("ldr-x"), 16n, 28n, 408n],
    [sym("str-x"), 16n, 31n, 32n],
    [sym("ldr-x"), 16n, 28n, 416n],
    [sym("str-x"), 16n, 31n, 40n],
    [sym("ldr-x"), 16n, 28n, 424n],
    [sym("str-x"), 16n, 31n, 48n],
    [sym("str-x"), 4n, 31n, 56n],
    [sym("str-x"), 5n, 31n, 64n],
    [sym("str-x"), 6n, 31n, 72n],
    [sym("ldr-x"), 9n, 28n, 208n],
    [sym("cmp-i"), 9n, 0n],
    [sym("bcond"), "eq", ".La_jit_cb_zero"],
    [sym("add-i"), 10n, 9n, 32n],
    [sym("add-i12"), 11n, 28n, 15n],
    [sym("add-i"), 11n, 11n, 1952n],
    [sym("cmp-r"), 10n, 11n],
    [sym("bcond"), "cs", "rt_err_catch_depth"],
    [sym("b"), ".La_jit_cb_push"],
    [sym("lbl"), ".La_jit_cb_zero"],
    [sym("add-i12"), 10n, 28n, 2n],
    [sym("add-i"), 10n, 10n, 512n],
    [sym("lbl"), ".La_jit_cb_push"],
    [sym("str-x"), 9n, 10n, 0n],
    [sym("str-x"), 29n, 10n, 8n],
    [sym("mov-rr"), 16n, 31n],
    [sym("str-x"), 16n, 10n, 16n],
    [sym("adr-lbl"), 16n, "rt_bad_ret"],
    [sym("str-x"), 16n, 10n, 24n],
    [sym("str-x"), 10n, 28n, 208n],
    [sym("str-x"), 29n, 28n, 344n],
    [sym("mov-rr"), 16n, 31n],
    [sym("str-x"), 16n, 28n, 352n],
    [sym("adr-lbl"), 16n, "rt_sb_catch_a64"],
    [sym("str-x"), 16n, 28n, 360n],
    [sym("str-x"), 23n, 28n, 376n],
    [sym("str-x"), 24n, 28n, 384n],
    [sym("str-x"), 25n, 28n, 392n],
    [sym("ldr-x"), 16n, 31n, 56n],
    [sym("str-x"), 16n, 28n, 328n],
    [sym("ldr-x"), 16n, 31n, 64n],
    [sym("str-x"), 16n, 28n, 336n],
    [sym("ldr-x"), 16n, 31n, 72n],
    [sym("str-x"), 16n, 28n, 496n],
    [sym("ldr-x"), 16n, 31n, 24n],
    [sym("str-x"), 16n, 28n, 320n],
    [sym("cmp-i"), 16n, 2n],
    [sym("bcond"), "ne", ".La_jit_no_m2"],
    [sym("str-x"), 27n, 28n, 408n],
    [sym("str-x"), 26n, 28n, 368n],
    [sym("str-x"), 31n, 28n, 416n],
    [sym("str-x"), 31n, 28n, 424n],
    [sym("ldr-x"), 16n, 31n, 64n],
    [sym("add-r"), 17n, 27n, 16n],
    [sym("cmp-r"), 17n, 27n],
    [sym("bcond"), "cc", ".La_jit_no_m2"],
    [sym("cmp-r"), 17n, 26n],
    [sym("bcond"), "cs", ".La_jit_no_m2"],
    [sym("mov-rr"), 26n, 17n],
    [sym("lbl"), ".La_jit_no_m2"],
    [sym("ldr-x"), 9n, 31n, 0n],
    [sym("ldr-x"), 13n, 31n, 8n],
    [sym("ldr-x"), 12n, 31n, 16n],
    [sym("add-i12"), 16n, 28n, 15n],
    [sym("ldr-x"), 16n, 16n, 4032n],
    [sym("cmp-i"), 16n, 0n],
    [sym("bcond"), "eq", ".La_jit_nosbstk"],
    [sym("str-x"), 16n, 28n, 504n],
    [sym("movz"), 17n, 65520n, 0n],
    [sym("movk"), 17n, 253n, 1n],
    [sym("add-r"), 16n, 16n, 17n],
    [sym("mov-rr"), 31n, 16n],
    [sym("b"), ".La_jit_stk_ok"],
    [sym("lbl"), ".La_jit_nosbstk"],
    [sym("mov-rr"), 16n, 31n],
    [sym("sub-i12"), 16n, 16n, 256n],
    [sym("cmp-sp"), 31n, 16n],
    [sym("bcond"), "hi", ".La_jit_nw"],
    [sym("movz"), 16n, 0n, 0n],
    [sym("lbl"), ".La_jit_nw"],
    [sym("ldr-x"), 17n, 28n, 504n],
    [sym("cmp-i"), 17n, 0n],
    [sym("bcond"), "eq", ".La_jit_set_sg"],
    [sym("cmp-r"), 16n, 17n],
    [sym("bcond"), "ls", ".La_jit_stk_ok"],
    [sym("lbl"), ".La_jit_set_sg"],
    [sym("str-x"), 16n, 28n, 504n],
    [sym("lbl"), ".La_jit_stk_ok"],
    [sym("cmp-i"), 13n, 8n],
    [sym("bcond"), "le", ".La_jit_regs"],
    [sym("sub-i"), 14n, 13n, 8n],
    [sym("cmp-i"), 14n, 1024n],
    [sym("bcond"), "hi", "rt_err_arity"],
    [sym("str-x"), 14n, 28n, 200n],
    [sym("add-i"), 15n, 28n, 512n],
    [sym("add-i"), 16n, 12n, 64n],
    [sym("movz"), 17n, 0n, 0n],
    [sym("lbl"), ".La_jit_xlp"],
    [sym("cmp-r"), 17n, 14n],
    [sym("bcond"), "cs", ".La_jit_regs"],
    [sym("add-r-lsl"), 0n, 16n, 17n, 3n],
    [sym("ldr-x"), 1n, 0n, 0n],
    [sym("add-r-lsl"), 0n, 15n, 17n, 3n],
    [sym("str-x"), 1n, 0n, 0n],
    [sym("add-i"), 17n, 17n, 1n],
    [sym("b"), ".La_jit_xlp"],
    [sym("lbl"), ".La_jit_regs"],
    [sym("cmp-i"), 13n, 1n],
    [sym("bcond"), "lt", ".La_jit_go"],
    [sym("ldr-x"), 0n, 12n, 0n],
    [sym("cmp-i"), 13n, 2n],
    [sym("bcond"), "lt", ".La_jit_go"],
    [sym("ldr-x"), 1n, 12n, 8n],
    [sym("cmp-i"), 13n, 3n],
    [sym("bcond"), "lt", ".La_jit_go"],
    [sym("ldr-x"), 2n, 12n, 16n],
    [sym("cmp-i"), 13n, 4n],
    [sym("bcond"), "lt", ".La_jit_go"],
    [sym("ldr-x"), 3n, 12n, 24n],
    [sym("cmp-i"), 13n, 5n],
    [sym("bcond"), "lt", ".La_jit_go"],
    [sym("ldr-x"), 4n, 12n, 32n],
    [sym("cmp-i"), 13n, 6n],
    [sym("bcond"), "lt", ".La_jit_go"],
    [sym("ldr-x"), 5n, 12n, 40n],
    [sym("cmp-i"), 13n, 7n],
    [sym("bcond"), "lt", ".La_jit_go"],
    [sym("ldr-x"), 6n, 12n, 48n],
    [sym("cmp-i"), 13n, 8n],
    [sym("bcond"), "lt", ".La_jit_go"],
    [sym("ldr-x"), 7n, 12n, 56n],
    [sym("lbl"), ".La_jit_go"],
    [sym("blr"), 9n],
    [sym("ldr-x"), 16n, 28n, 352n],
    [sym("mov-rr"), 31n, 16n],
    [sym("stur-x"), 0n, 29n, -48n],
    [sym("ldr-x"), 16n, 31n, 24n],
    [sym("cmp-i"), 16n, 2n],
    [sym("bcond"), "ne", ".La_jit_n2"],
    [sym("ldr-x"), 16n, 28n, 368n],
    [sym("cmp-i"), 16n, 0n],
    [sym("bcond"), "eq", ".La_jit_n2"],
    [sym("mov-rr"), 26n, 16n],
    [sym("lbl"), ".La_jit_n2"],
    [sym("ldur-x"), 16n, 29n, -152n],
    [sym("str-x"), 16n, 28n, 320n],
    [sym("ldur-x"), 16n, 29n, -160n],
    [sym("str-x"), 16n, 28n, 344n],
    [sym("ldur-x"), 16n, 29n, -168n],
    [sym("str-x"), 16n, 28n, 352n],
    [sym("ldur-x"), 16n, 29n, -176n],
    [sym("str-x"), 16n, 28n, 360n],
    [sym("ldur-x"), 16n, 29n, -184n],
    [sym("str-x"), 16n, 28n, 376n],
    [sym("ldur-x"), 16n, 29n, -192n],
    [sym("str-x"), 16n, 28n, 384n],
    [sym("ldur-x"), 16n, 29n, -200n],
    [sym("str-x"), 16n, 28n, 392n],
    [sym("ldur-x"), 16n, 29n, -208n],
    [sym("str-x"), 16n, 28n, 208n],
    [sym("ldur-x"), 16n, 29n, -216n],
    [sym("str-x"), 16n, 28n, 224n],
    [sym("ldur-x"), 16n, 29n, -224n],
    [sym("str-x"), 16n, 28n, 496n],
    [sym("ldur-x"), 16n, 29n, -232n],
    [sym("str-x"), 16n, 28n, 504n],
    [sym("ldur-x"), 16n, 29n, -248n],
    [sym("str-x"), 16n, 28n, 368n],
    [sym("str-x"), 31n, 28n, 200n],
    [sym("add-i12"), 16n, 28n, 15n],
    [sym("ldr-x"), 16n, 16n, 4056n],
    [sym("ldur-x"), 17n, 29n, -240n],
    [sym("cmp-r"), 16n, 17n],
    [sym("bcond"), "ls", ".La_jit_noar1"],
    [sym("ldur-x"), 0n, 29n, -240n],
    [sym("movz"), 1n, 0n, 0n],
    [sym("bl"), "rt_arena_unwind_to_depth"],
    [sym("lbl"), ".La_jit_noar1"],
    [sym("adr-lbl"), 0n, "a64_str_ok_raw"],
    [sym("movz"), 1n, 2n, 0n],
    [sym("bl"), "rt_intern_buf"],
    [sym("stur-x"), 0n, 29n, -56n],
    [sym("b"), ".La_jit_mkvec"],
    [sym("lbl"), "rt_sb_catch_a64"],
    [sym("stur-x"), 0n, 29n, -48n],
    [sym("ldr-x"), 16n, 31n, 24n],
    [sym("cmp-i"), 16n, 2n],
    [sym("bcond"), "ne", ".La_jit_c2"],
    [sym("ldr-x"), 16n, 28n, 368n],
    [sym("cmp-i"), 16n, 0n],
    [sym("bcond"), "eq", ".La_jit_c2"],
    [sym("mov-rr"), 26n, 16n],
    [sym("lbl"), ".La_jit_c2"],
    [sym("ldur-x"), 16n, 29n, -152n],
    [sym("str-x"), 16n, 28n, 320n],
    [sym("ldur-x"), 16n, 29n, -160n],
    [sym("str-x"), 16n, 28n, 344n],
    [sym("ldur-x"), 16n, 29n, -168n],
    [sym("str-x"), 16n, 28n, 352n],
    [sym("ldur-x"), 16n, 29n, -176n],
    [sym("str-x"), 16n, 28n, 360n],
    [sym("ldur-x"), 16n, 29n, -184n],
    [sym("str-x"), 16n, 28n, 376n],
    [sym("ldur-x"), 16n, 29n, -192n],
    [sym("str-x"), 16n, 28n, 384n],
    [sym("ldur-x"), 16n, 29n, -200n],
    [sym("str-x"), 16n, 28n, 392n],
    [sym("ldur-x"), 16n, 29n, -208n],
    [sym("str-x"), 16n, 28n, 208n],
    [sym("ldur-x"), 16n, 29n, -216n],
    [sym("str-x"), 16n, 28n, 224n],
    [sym("ldur-x"), 16n, 29n, -224n],
    [sym("str-x"), 16n, 28n, 496n],
    [sym("ldur-x"), 16n, 29n, -232n],
    [sym("str-x"), 16n, 28n, 504n],
    [sym("ldur-x"), 16n, 29n, -248n],
    [sym("str-x"), 16n, 28n, 368n],
    [sym("str-x"), 31n, 28n, 200n],
    [sym("add-i12"), 16n, 28n, 15n],
    [sym("ldr-x"), 16n, 16n, 4056n],
    [sym("ldur-x"), 17n, 29n, -240n],
    [sym("cmp-r"), 16n, 17n],
    [sym("bcond"), "ls", ".La_jit_noar2"],
    [sym("ldur-x"), 0n, 29n, -240n],
    [sym("movz"), 1n, 0n, 0n],
    [sym("bl"), "rt_arena_unwind_to_depth"],
    [sym("lbl"), ".La_jit_noar2"],
    [sym("adr-lbl"), 0n, "a64_str_err_raw"],
    [sym("movz"), 1n, 3n, 0n],
    [sym("bl"), "rt_intern_buf"],
    [sym("stur-x"), 0n, 29n, -56n],
    [sym("lbl"), ".La_jit_mkvec"],
    [sym("movz"), 0n, 2n, 0n],
    [sym("sub-i"), 1n, 29n, 56n],
    [sym("bl"), "rt_b_vec"],
    [sym("ldur-x"), 19n, 29n, -16n],
    [sym("ldur-x"), 20n, 29n, -24n],
    [sym("ldur-x"), 21n, 29n, -32n],
    [sym("ldur-x"), 22n, 29n, -40n],
    [sym("ldur-x"), 23n, 29n, -64n],
    [sym("ldur-x"), 24n, 29n, -72n],
    [sym("ldur-x"), 25n, 29n, -80n],
    [sym("ldur-d"), 8n, 29n, -88n],
    [sym("ldur-d"), 9n, 29n, -96n],
    [sym("ldur-d"), 10n, 29n, -104n],
    [sym("ldur-d"), 11n, 29n, -112n],
    [sym("ldur-d"), 12n, 29n, -120n],
    [sym("ldur-d"), 13n, 29n, -128n],
    [sym("ldur-d"), 14n, 29n, -136n],
    [sym("ldur-d"), 15n, 29n, -144n],
    [sym("mov-rr"), 31n, 29n],
    [sym("ldp-post"), 29n, 30n, 31n, 2n],
    [sym("ret")],
    [sym("lbl"), "rt_sb_longjmp"],
    [sym("ldr-x"), 29n, 28n, 344n],
    [sym("ldr-x"), 16n, 28n, 352n],
    [sym("mov-rr"), 31n, 16n],
    [sym("ldr-x"), 23n, 28n, 376n],
    [sym("ldr-x"), 24n, 28n, 384n],
    [sym("ldr-x"), 25n, 28n, 392n],
    [sym("ldr-x"), 16n, 28n, 360n],
    [sym("br"), 16n],
    [sym("lbl"), "rt_sha256_blocks_shani"],
    [sym("ret")]
  ];
}

/** Concatenate all hand-written AArch64 startup, GC, closure, thread, try/catch, and sandbox trampolines. */
export function xaBeA64TrampolineIr(): unknown {
  return xaAppendFast(
    xaBeA64TrampStartIr(),
    xaAppendFast(xaBeA64TrampCoreIr(), xaAppendFast(xaBeA64TrampTryIr(), xaBeA64TrampSbIr()))
  );
}

/**
 * Pure AArch64 initializer helpers (syms, bigs, quotes) without x86 codegen
 * Emit startup code interning every static symbol literal via `rt_intern_buf` into its `xsym_*` global.
 */
export function xaBeA64InitSymsLoop(symord: unknown, cmod: unknown, acc: unknown): unknown {
  if ((symord === null)) {
    return acc;
  } else {
    const ent = head(symord);
    const sid = head(ent);
    const nm = tail(ent);
    const slbl = xaObjSym("xsym_", sid, cmod);
    const nlbl = xaObjSym("xsymn_", sid, cmod);
    const __th_1 = acc;
    const __th_2 = cons([sym("adr-lbl"), 0n, nlbl], __th_1);
    const __th_3 = xaBeA64EmitImm64Onto(1n, al_len(nm), __th_2);
    const __th_4 = cons([sym("bl"), "rt_intern_buf"], __th_3);
    const __th_5 = cons([sym("adr-lbl"), 16n, slbl], __th_4);
    const __th_6 = cons([sym("str-x"), 0n, 16n, 0n], __th_5);
    return xaBeA64InitSymsLoop(tail(symord), cmod, __th_6);
  }
}

/** Emit startup code parsing every static bigint decimal literal via `rt_cstr_to_num` into its `xbig_*` global. */
export function xaBeA64InitBigsLoop(bigord: unknown, cmod: unknown, acc: unknown): unknown {
  if ((bigord === null)) {
    return acc;
  } else {
    const ent = head(bigord);
    const bid = head(ent);
    const dec = tail(ent);
    const blbl = xaObjSym("xbig_", bid, cmod);
    const nlbl = xaObjSym("xbign_", bid, cmod);
    const __th_1 = acc;
    const __th_2 = cons([sym("adr-lbl"), 0n, nlbl], __th_1);
    const __th_3 = xaBeA64EmitImm64Onto(1n, al_len(dec), __th_2);
    const __th_4 = cons([sym("bl"), "rt_cstr_to_num"], __th_3);
    const __th_5 = cons([sym("adr-lbl"), 16n, blbl], __th_4);
    const __th_6 = cons([sym("str-x"), 0n, 16n, 0n], __th_5);
    return xaBeA64InitBigsLoop(tail(bigord), cmod, __th_6);
  }
}

/** Split a quoted list into reversed head elements and tail (stopping before `__xa_vec_lit`/`__xa_map_lit` markers). */
export function xaBeA64QListSplit(xs: unknown, acc: unknown): unknown {
  if ((pairp(xs) === null)) {
    return cons(acc, xs);
  } else if ((symbolp(head(xs)) &&
    (al_equal(String(head(xs)), "__xa_vec_lit") || al_equal(String(head(xs)), "__xa_map_lit")))) {
    return cons(acc, xs);
  } else {
    return xaBeA64QListSplit(tail(xs), cons(head(xs), acc));
  }
}

/** Return `2^64` as an f64 constant for pure-Lisp IEEE-754 exponent scaling. */
export function xaBeA64F64Two64(): unknown {
  return (f64(4294967296n) * f64(4294967296n));
}

/** Multiply an f64 by `2^k` in 64-bit and 1-bit steps without relying on C `libm` `ldexp`. */
export function xaBeA64F64Ldexp(x: unknown, k: unknown): unknown {
  if ((k === 0n)) {
    return x;
  } else if ((k >= 64n)) {
    return xaBeA64F64Ldexp((x * xaBeA64F64Two64()), al_wrap((k - 64n)));
  } else if ((k >= 1n)) {
    return xaBeA64F64Ldexp((x * f64(2n)), al_wrap((k - 1n)));
  } else if ((k <= -64n)) {
    return xaBeA64F64Ldexp((x / xaBeA64F64Two64()), al_wrap((k + 64n)));
  } else {
    return xaBeA64F64Ldexp((x / f64(2n)), al_wrap((k + 1n)));
  }
}

/** Normalize a positive normal f64 into `[2^52, 2^53)` while tracking its biased IEEE-754 exponent. */
export function xaBeA64F64ScaleStep(ax: unknown, e: unknown, lo: unknown, hi: unknown): unknown {
  if ((ax < lo)) {
    return xaBeA64F64ScaleStep((ax * f64(2n)), al_wrap((e - 1n)), lo, hi);
  } else if ((!(ax < hi))) {
    return xaBeA64F64ScaleStep((ax / f64(2n)), al_wrap((e + 1n)), lo, hi);
  } else {
    return cons(ax, e);
  }
}

/** Pure-Lisp IEEE-754 binary64 serializer converting an f64 (including NaN, ±inf, -0.0, subnormals) to signed i64 bits. */
export function xaBeA64F64ToBits(x: unknown): unknown {
  if ((!(x === x))) {
    return 9221120237041090560n;
  } else if ((x === f64("inf"))) {
    return 9218868437227405312n;
  } else if ((x === f64("-inf"))) {
    return -4503599627370496n;
  } else if ((x === f64(0n))) {
    if (((f64(1n) / x) < f64(0n))) {
      return xaBeA64U64ToI64(9223372036854775808n);
    } else {
      return 0n;
    }
  } else {
    const sign = ((x < f64(0n)) ? 1n : 0n);
    const ax = ((sign === 1n) ? (x * f64(-1n)) : x);
    const p52 = 4503599627370496n;
    const minNorm = xaBeA64F64Ldexp(f64(1n), -1022n);
    const signBit = ((sign === 1n) ? 9223372036854775808n : 0n);
    if ((ax < minNorm)) {
      return xaBeA64U64ToI64((signBit + f64ToInt(xaBeA64F64Ldexp(ax, 1074n))));
    } else {
      const lo = f64(p52);
      const hi = f64((p52 * 2n));
      const sc = xaBeA64F64ScaleStep(ax, 1075n, lo, hi);
      const mant = f64ToInt(head(sc));
      const exp = tail(sc);
      const frac = (mant - p52);
      return xaBeA64U64ToI64((signBit + ((exp * p52) + frac)));
    }
  }
}

/** Emit startup code evaluating each element of a quoted vector into reverse-ordered GC slots. */
export function xaBeA64QInitVecLoop(elems: unknown, slot: unknown, subSlot: unknown, maxSlot: unknown, cmod: unknown, acc: unknown): unknown {
  if ((elems === null)) {
    return [maxSlot, cmod, acc];
  } else {
    const r0 = xaBeA64InitQval(head(elems), subSlot, maxSlot, cmod, acc);
    const m1 = nth(0n, r0);
    const cm1 = nth(1n, r0);
    const a1 = nth(2n, r0);
    const off = xaBeA64GcSlotOff(slot);
    const a2 = xaBeA64EmitStoreOffOnto(sym("x"), 0n, 29n, off, 17n, a1);
    return xaBeA64QInitVecLoop(tail(elems), al_wrap((slot - 1n)), subSlot, m1, cm1, a2);
  }
}

/** Emit startup code building a quoted cons list right-to-left via `rt_b_cons` with GC-rooted tail. */
export function xaBeA64QInitListLoop(revs: unknown, stail: unknown, slot: unknown, maxSlot: unknown, cmod: unknown, acc: unknown): unknown {
  if ((revs === null)) {
    return [maxSlot, cmod, acc];
  } else {
    const r0 = xaBeA64InitQval(head(revs), slot, maxSlot, cmod, acc);
    const m1 = nth(0n, r0);
    const cm1 = nth(1n, r0);
    const a1 = nth(2n, r0);
    const toff = xaBeA64GcSlotOff(stail);
    const a2 = xaBeA64EmitLoadOffOnto(sym("x"), 1n, 29n, toff, 17n, a1);
    const a3 = cons([sym("bl"), "rt_b_cons"], a2);
    if ((tail(revs) === null)) {
      return [m1, cm1, a3];
    } else {
      const a4 = xaBeA64EmitStoreOffOnto(sym("x"), 0n, 29n, toff, 17n, a3);
      return xaBeA64QInitListLoop(tail(revs), stail, slot, m1, cm1, a4);
    }
  }
}

/** Emit startup code constructing a quoted map literal from its pair alist via `rt_b_map_from_pairs`. */
export function xaBeA64InitQmap(qv: unknown, nextSlot: unknown, maxSlot: unknown, cmod: unknown, acc: unknown): unknown {
  const r0 = xaBeA64InitQval(tail(qv), nextSlot, maxSlot, cmod, acc);
  return [nth(0n, r0), nth(1n, r0), cons([sym("bl"), "rt_b_map_from_pairs"], nth(2n, r0))];
}

/** Emit startup code constructing a quoted proper or dotted list in GC-rooted initializer slots. */
export function xaBeA64InitQlist(qv: unknown, nextSlot: unknown, maxSlot: unknown, cmod: unknown, acc: unknown): unknown {
  const sp = xaBeA64QListSplit(qv, null);
  const revs = head(sp);
  const tail_2 = tail(sp);
  const m0 = xaBeA64Max2(maxSlot, al_wrap((nextSlot + 1n)));
  const rt = xaBeA64InitQval(tail_2, al_wrap((nextSlot + 1n)), m0, cmod, acc);
  const toff = xaBeA64GcSlotOff(nextSlot);
  const a1 = xaBeA64EmitStoreOffOnto(sym("x"), 0n, 29n, toff, 17n, nth(2n, rt));
  return xaBeA64QInitListLoop(revs, nextSlot, al_wrap((nextSlot + 1n)), nth(0n, rt), nth(1n, rt), a1);
}

/** Emit pure AArch64 startup IR materializing any quoted datum (nil, f64, fixnum/bigint, string, sym, vec, map, pair). */
export function xaBeA64InitQval(qv: unknown, nextSlot: unknown, maxSlot: unknown, cmod: unknown, acc: unknown): unknown {
  if ((qv === null)) {
    return [maxSlot, cmod, cons([sym("movz"), 0n, 7n, 0n], acc)];
  } else if (f64p(qv)) {
    const bits = xaBeA64F64ToBits(qv);
    const lp = xaCmodNextId(cmod);
    const cm0 = tail(lp);
    const lbl = xaObjSym("xba_df64_", head(lp), cm0);
    const cm1 = (() => {
      const __th_1 = cm0;
      const __th_2 = xaCmodEmitData([50n], __th_1);
      const __th_3 = xaCmodEmitData([0n, lbl], __th_2);
      const __th_4 = xaCmodEmitData([46n, 4312n], __th_3);
      return xaCmodEmitData([46n, bits], __th_4);
    })();
    const a1 = cons([sym("add-i"), 0n, 0n, 5n], cons([sym("adr-lbl"), 0n, lbl], acc));
    return [maxSlot, cm1, a1];
  } else if (numberp(qv)) {
    if (al_truthy(xaBeA64FixnumFits(qv))) {
      return [maxSlot, cmod, xaBeA64EmitImm64Onto(0n, (qv * 8n), acc)];
    } else {
      const pr = xaCmodInternBig(numberToString(qv), cmod);
      const cm1 = tail(pr);
      const lbl = xaObjSym("xbig_", head(pr), cm1);
      const a1 = cons([sym("ldr-x"), 0n, 0n, 0n], cons([sym("adr-lbl"), 0n, lbl], acc));
      return [maxSlot, cm1, a1];
    }
  } else if (stringp(qv)) {
    if ((al_len(qv) === 0n)) {
      return [
        maxSlot,
        cmod,
        cons([sym("ldr-x"), 0n, 0n, 0n], cons([sym("adr-lbl"), 0n, "rt_val_empty_str"], acc))
      ];
    } else {
      const pr = xaCmodInternStr(qv, cmod);
      const cm1 = tail(pr);
      const lbl = xaObjSym("xstr_", head(pr), cm1);
      const a1 = cons([sym("add-i"), 0n, 0n, 2n], cons([sym("adr-lbl"), 0n, lbl], acc));
      return [maxSlot, cm1, a1];
    }
  } else if (symbolp(qv)) {
    const low = stringDowncase(String(qv));
    if (al_equal(low, "t")) {
      return [maxSlot, cmod, cons([sym("ldr-x"), 0n, 0n, 0n], cons([sym("adr-lbl"), 0n, "rt_val_t"], acc))];
    } else {
      const pr = xaCmodInternSym(low, cmod);
      const cm1 = tail(pr);
      const lbl = xaObjSym("xsym_", head(pr), cm1);
      const a1 = cons([sym("ldr-x"), 0n, 0n, 0n], cons([sym("adr-lbl"), 0n, lbl], acc));
      return [maxSlot, cm1, a1];
    }
  } else if ((!pairp(qv))) {
    throw new Error(("Unsupported A64 quoted literal: " + formatSexp(qv)));
  } else if ((symbolp(head(qv)) && al_equal(String(head(qv)), "__xa_vec_lit"))) {
    const elems = tail(qv);
    const n = xaListLen(elems);
    if ((n === 0n)) {
      return [
        maxSlot,
        cmod,
        (() => {
          const __th_1 = acc;
          const __th_2 = cons([sym("movz"), 0n, 0n, 0n], __th_1);
          const __th_3 = cons([sym("movz"), 1n, 0n, 0n], __th_2);
          return cons([sym("bl"), "rt_b_vec"], __th_3);
        })()
      ];
    } else {
      const subSlot = al_wrap((nextSlot + n));
      const topsl = al_wrap((subSlot - 1n));
      const m1 = xaBeA64Max2(maxSlot, subSlot);
      const rv = xaBeA64QInitVecLoop(elems, topsl, subSlot, m1, cmod, acc);
      const toff = xaBeA64GcSlotOff(topsl);
      const __th_1 = rv;
      const __th_2 = nth(2n, __th_1);
      const __th_3 = xaBeA64EmitImm64Onto(0n, n, __th_2);
      const __th_4 = xaBeA64EmitAddOffOnto(1n, 29n, toff, 17n, __th_3);
      const __th_5 = cons([sym("bl"), "rt_b_vec"], __th_4);
      return [nth(0n, rv), nth(1n, rv), __th_5];
    }
  } else if ((symbolp(head(qv)) && al_equal(String(head(qv)), "__xa_map_lit"))) {
    return xaBeA64InitQmap(qv, nextSlot, maxSlot, cmod, acc);
  } else {
    return xaBeA64InitQlist(qv, nextSlot, maxSlot, cmod, acc);
  }
}

/** Emit startup code initializing every `xq_*` quoted constant global while tracking peak GC slot depth. */
export function xaBeA64InitQuotesLoop(quos: unknown, maxSlot: unknown, cmod: unknown, acc: unknown): unknown {
  if ((quos === null)) {
    return [maxSlot, cmod, acc];
  } else {
    const ent = head(quos);
    const qid = head(ent);
    const qv = tail(ent);
    const r0 = xaBeA64InitQval(qv, 0n, maxSlot, cmod, acc);
    const m1 = nth(0n, r0);
    const cm1 = nth(1n, r0);
    const qlbl = xaObjSym("xq_", qid, cm1);
    const __th_1 = cons([sym("adr-lbl"), 16n, qlbl], nth(2n, r0));
    const __th_2 = cons([sym("str-x"), 0n, 16n, 0n], __th_1);
    return xaBeA64InitQuotesLoop(tail(quos), m1, cm1, __th_2);
  }
}

/**
 * Synthesize module init IR under `initlbl` (counted GC frame, symbol/bigint/quote init, optional sandbox guard);
 * for XAO units, split `top-fn` invocation into `xa_top_<objid>` so the linker freezes all units' constants first.
 */
export function xaBeA64InitProgramIrAs(initlbl: unknown, allowskip: unknown, cmod: unknown, topFn: unknown, fnLblMap: unknown): unknown {
  const qr = xaBeA64InitQuotesLoop(reverse(xaCmodXcmquos(cmod)), 0n, cmod, null);
  const nq0 = nth(0n, qr);
  const cmod1 = nth(1n, qr);
  const quocodeRev = nth(2n, qr);
  const nslots = ((al_mod(al_wrap((1n + nq0)), 2n) === 1n) ? al_wrap((nq0 + 1n)) : nq0);
  const totBelow = al_wrap((8n * al_wrap((1n + nslots))));
  const sbP = xaCmodSandboxP(cmod1);
  const _sbFchk = (
    (al_truthy(sbP) && (totBelow > 32768n))
      ? (() => { throw new Error("Sandbox frame size limit exceeded"); })()
      : true
  );
  const symbigRev = (() => {
    const __th_1 = null;
    const __th_2 = xaBeA64InitSymsLoop(reverse(xaCmodXcmsymord(cmod1)), cmod1, __th_1);
    return xaBeA64InitBigsLoop(reverse(xaCmodXcmbigord(cmod1)), cmod1, __th_2);
  })();
  const st0 = [null, null, cmod1];
  const st0a = xaBeA64Emit([sym("lbl"), initlbl], st0);
  const st0b = (
    al_truthy(sbP)
      ? (() => {
        const __th_1 = st0a;
        const __th_2 = xaBeA64Emit([sym("ldr-x"), 16n, 28n, 504n], __th_1);
        const __th_3 = xaBeA64Emit([sym("cmp-sp"), 31n, 16n], __th_2);
        const __th_4 = xaBeA64Emit([sym("bcond"), "ls", "rt_sb_stack_err"], __th_3);
        return xaBeA64EmitSbFuel(__th_4);
      })()
      : st0a
  );
  const st1 = (() => {
    const __th_1 = st0b;
    const __th_2 = xaBeA64Emit([sym("stp-pre"), 29n, 30n, 31n, -2n], __th_1);
    const __th_3 = xaBeA64Emit([sym("mov-rr"), 29n, 31n], __th_2);
    const __th_4 = xaBeA64SubSp(totBelow, __th_3);
    const __th_5 = xaBeA64EmitImm64(16n, nslots, __th_4);
    const __th_6 = xaBeA64Emit([sym("stur-x"), 16n, 29n, -8n], __th_5);
    const __th_7 = xaBeA64Emit([sym("movz"), 16n, 7n, 0n], __th_6);
    return xaBeA64InitNilSlotsLoop(0n, nslots, __th_7);
  })();
  const st2 = [xaRevPrepend(reverse(quocodeRev), xaRevPrepend(reverse(symbigRev), nth(0n, st1))), null, cmod1];
  const splitXao = (
    al_truthy(allowskip)
      ? (al_bool((sbP === null)) && al_bool((!(al_equal(initlbl, "xa_init_program")))))
      : null
  );
  const hasTop = (
    al_bool((!(xaCmodXcmtops(cmod1) === null))) ||
    (al_bool((!(fnLblMap === null))) && al_bool(fnLblMap.has(topFn)))
  );
  const skipLbl = (
    al_equal(al_len(xaCmodXcmobjpfx(cmod1)), 0n)
      ? ".La_skip_top"
      : (".La_skip_top_" + xaCmodXcmobjpfx(cmod1))
  );
  const st4 = (
    al_truthy(splitXao)
      ? (() => {
        const stEnd = (() => {
          const __th_1 = st2;
          const __th_2 = xaBeA64Emit([sym("mov-rr"), 31n, 29n], __th_1);
          const __th_3 = xaBeA64Emit([sym("ldp-post"), 29n, 30n, 31n, 2n], __th_2);
          return xaBeA64Emit([sym("ret")], __th_3);
        })();
        if (al_truthy(hasTop)) {
          const __th_1 = stEnd;
          const __th_2 = xaBeA64Emit([sym("lbl"), ("xa_top_" + xaCmodXcmobjpfx(cmod1))], __th_1);
          const __th_3 = xaBeA64Emit([sym("stp-pre"), 29n, 30n, 31n, -2n], __th_2);
          const __th_4 = xaBeA64Emit([sym("mov-rr"), 29n, 31n], __th_3);
          const __th_5 = xaBeA64Emit([sym("sub-i"), 31n, 31n, 16n], __th_4);
          const __th_6 = xaBeA64Emit([sym("movz"), 16n, 0n, 0n], __th_5);
          const __th_7 = xaBeA64Emit([sym("stur-x"), 16n, 29n, -8n], __th_6);
          const __th_8 = xaBeA64Emit([sym("adr-lbl"), 16n, "rt_opt_sbworker"], __th_7);
          const __th_9 = xaBeA64Emit([sym("ldr-x"), 16n, 16n, 0n], __th_8);
          const __th_10 = xaBeA64Emit([sym("cmp-i"), 16n, 0n], __th_9);
          const __th_11 = xaBeA64Emit([sym("bcond"), "ne", skipLbl], __th_10);
          const __th_12 = xaBeA64Emit([sym("bl"), xaBeA64FnLbl(topFn, fnLblMap)], __th_11);
          const __th_13 = xaBeA64Emit([sym("lbl"), skipLbl], __th_12);
          const __th_14 = xaBeA64Emit([sym("mov-rr"), 31n, 29n], __th_13);
          const __th_15 = xaBeA64Emit([sym("ldp-post"), 29n, 30n, 31n, 2n], __th_14);
          return xaBeA64Emit([sym("ret")], __th_15);
        } else {
          return stEnd;
        }
      })()
      : (() => {
        const st2b = (
          (al_truthy(allowskip) && (sbP === null) && al_equal(initlbl, "xa_init_program"))
            ? xaBeA64Emit([sym("bl"), "rt_freeze_const_globals"], st2)
            : st2
        );
        const st3 = (
          al_truthy(hasTop)
            ? (
              (al_truthy(allowskip) && (sbP === null))
                ? (() => {
                  const __th_1 = st2b;
                  const __th_2 = xaBeA64Emit([sym("adr-lbl"), 16n, "rt_opt_sbworker"], __th_1);
                  const __th_3 = xaBeA64Emit([sym("ldr-x"), 16n, 16n, 0n], __th_2);
                  const __th_4 = xaBeA64Emit([sym("cmp-i"), 16n, 0n], __th_3);
                  const __th_5 = xaBeA64Emit([sym("bcond"), "ne", skipLbl], __th_4);
                  const __th_6 = xaBeA64Emit([sym("bl"), xaBeA64FnLbl(topFn, fnLblMap)], __th_5);
                  return xaBeA64Emit([sym("lbl"), skipLbl], __th_6);
                })()
                : xaBeA64Emit([sym("bl"), xaBeA64FnLbl(topFn, fnLblMap)], st2b)
            )
            : st2b
        );
        const __th_1 = st3;
        const __th_2 = xaBeA64Emit([sym("mov-rr"), 31n, 29n], __th_1);
        const __th_3 = xaBeA64Emit([sym("ldp-post"), 29n, 30n, 31n, 2n], __th_2);
        return xaBeA64Emit([sym("ret")], __th_3);
      })()
  );
  return cons(cmod1, reverse(nth(0n, st4)));
}

/** Synthesize the standard `xa_init_program` initializer with sandbox-worker top-level skip enabled. */
export function xaBeA64InitProgramIr(cmod: unknown, topFn: unknown, fnLblMap: unknown): unknown {
  return xaBeA64InitProgramIrAs("xa_init_program", true, cmod, topFn, fnLblMap);
}

/**
 * Demand-driven runtime call-graph shaker: keeps only rt-mod functions reachable from
 * user-lmod + extra-roots + core GC/error/string/symbol runtime routines.
 * Resolve a `h.clo.new` target (including `__xa_b_*` builtins) into its runtime function and closure labels for shaking.
 */
export function xaBeA64ShakeAddCloRef(cname: unknown, acc: unknown): unknown {
  const subnm = (
    ((al_len(cname) >= 7n) && al_equal(al_sub(cname, 0n, 7n), "__xa_b_"))
      ? al_sub(cname, 7n, al_len(cname))
      : cname
  );
  const bi = xaBuiltinInfo(subnm);
  if ((bi === null)) {
    return cons(cname, acc);
  } else {
    return cons(nth(1n, bi), cons(nth(2n, bi), acc));
  }
}

/** Extract all runtime symbol references implied by one AIR instruction (calls, closures, allocs, traps, ryu). */
export function xaBeA64ShakeFnRefsInst(ins: unknown, acc: unknown): unknown {
  const op = String(xaAirInstOp(ins));
  const args = xaAirInstArgs(ins);
  if ((al_equal(op, "call") || al_equal(op, "call.u") || al_equal(op, "call.rt"))) {
    const cn = xaAirVCalleeName(args);
    if (al_equal(cn, "rt_f64_to_str_raw")) {
      return cons("rt_ryu_format", cons(cn, acc));
    } else {
      return cons(cn, acc);
    }
  } else if (al_equal(op, "l.sym.addr")) {
    return cons(String(xaAirVOpArg1(nth(0n, args))), acc);
  } else if (al_equal(op, "h.clo.new")) {
    const acc1 = ((xaListLen(args) > 1n) ? cons("rt_alloc_clo", acc) : acc);
    return xaBeA64ShakeAddCloRef(xaAirVCalleeName(args), acc1);
  } else if (al_equal(op, "h.const")) {
    if ((pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-sym")))) {
      return cons(String(xaAirVOpArg1(head(args))), acc);
    } else {
      return acc;
    }
  } else if (al_equal(op, "h.arena.enter")) {
    return cons("rt_arena_enter", acc);
  } else if (al_equal(op, "h.arena.exit")) {
    return cons("rt_arena_exit", cons("rt_arena_exit_mv", acc));
  } else if (al_equal(op, "h.catch.enter")) {
    return cons("rt_err_catch_depth", acc);
  } else if ((al_equal(op, "call.clo") || al_equal(op, "h.mv.call"))) {
    return cons("rt_call_clo", acc);
  } else if ((al_equal(op, "l.alloc") || al_equal(op, "l.alloc.fill"))) {
    return cons("rt_alloc", cons("rt_alloc_slow", cons("rt_rem_slot", acc)));
  } else if (al_equal(op, "l.store.wb")) {
    return cons("rt_rem_slot", acc);
  } else if ((al_equal(op, "l.sdiv") ||
    al_equal(op, "l.udiv") ||
    al_equal(op, "l.srem") ||
    al_equal(op, "l.urem"))) {
    return cons("rt_div_zero", acc);
  } else {
    return acc;
  }
}

/** Extract all runtime symbol references implied by one AIR terminator (tailcalls, catch-ret, traps, unreachable). */
export function xaBeA64ShakeFnRefsTerm(tm: unknown, acc: unknown): unknown {
  if ((tm === null)) {
    return acc;
  } else {
    const op = String(xaAirTermOp(tm));
    const args = xaAirTermArgs(tm);
    if ((al_equal(op, "tailcall") || al_equal(op, "tailcall.u") || al_equal(op, "tailcall.rt"))) {
      const cn = xaAirVCalleeName(args);
      if (al_equal(cn, "rt_f64_to_str_raw")) {
        return cons("rt_ryu_format", cons(cn, acc));
      } else {
        return cons(cn, acc);
      }
    } else if (al_equal(op, "tailcall.clo")) {
      return cons("rt_call_clo", acc);
    } else if (al_equal(op, "h.catch-ret")) {
      return cons("rt_arena_unwind_to", cons("rt_unwind_return", acc));
    } else if (al_equal(op, "trap")) {
      if (pairp(args)) {
        const kind = String(xaAirVOpArg1(head(args)));
        return cons((al_equal(kind, "user") ? "rt_b_error" : xaBeA64TrapLabel(kind)), acc);
      } else {
        return acc;
      }
    } else if (al_equal(op, "unreachable")) {
      return cons("rt_err_type", acc);
    } else {
      return acc;
    }
  }
}

/** Scan all instructions in a block and accumulate referenced runtime symbols. */
export function xaBeA64ShakeScanInsts(insts: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    return xaBeA64ShakeScanInsts(insts, al_wrap((i + 1n)), n, xaBeA64ShakeFnRefsInst(xaAirVInstAt(insts, i), acc));
  }
}

/** Scan all blocks and terminators of a function to gather outgoing runtime symbol references. */
export function xaBeA64ShakeScanBlks(blks: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    const blk = xaAirVBlkAt(blks, i);
    const insts = xaAirBlkInsts(blk);
    const __th_1 = acc;
    const __th_2 = xaBeA64ShakeScanInsts(insts, 0n, xaAirVNinsts(insts), __th_1);
    const __th_3 = xaBeA64ShakeFnRefsTerm(xaAirBlkTerm(blk), __th_2);
    return xaBeA64ShakeScanBlks(blks, al_wrap((i + 1n)), n, __th_3);
  }
}

/** Collect all runtime symbol references across every function in a module. */
export function xaBeA64ShakeScanModFns(fns: unknown, acc: unknown): unknown {
  if ((fns === null)) {
    return acc;
  } else {
    return xaBeA64ShakeScanModFns(tail(fns), xaBeA64ShakeScanBlks(xaAirFnBlocks(head(fns)), 0n, xaAirVNblks(xaAirFnBlocks(head(fns))), acc));
  }
}

/** Map each `(entry ...)` alias of a runtime function back to its canonical function name. */
export function xaBeA64ShakeRegAliases(aliases: unknown, canon: unknown, aliasM: unknown): unknown {
  if ((aliases === null)) {
    return aliasM;
  } else {
    return xaBeA64ShakeRegAliases(tail(aliases), canon, mapPut(aliasM, head(aliases), canon));
  }
}

/** Index runtime functions by name and entry alias, and collect all `rt_err_*` handlers as permanent roots. */
export function xaBeA64ShakeBuildRtMaps(fns: unknown, fnM: unknown, aliasM: unknown, alwaysAcc: unknown): unknown {
  if ((fns === null)) {
    return [fnM, aliasM, alwaysAcc];
  } else {
    const fn = head(fns);
    const nm = xaAirFnName(fn);
    const aliases = xaBeA64FnEntryAliases(xaAirFnAttrs(fn), null);
    const fnM1 = mapPut(fnM, nm, fn);
    const aliasM1 = xaBeA64ShakeRegAliases(aliases, nm, mapPut(aliasM, nm, nm));
    const alw1 = (
      ((al_len(nm) >= 7n) && al_equal(al_sub(nm, 0n, 7n), "rt_err_"))
        ? cons(nm, alwaysAcc)
        : alwaysAcc
    );
    return xaBeA64ShakeBuildRtMaps(tail(fns), fnM1, aliasM1, alw1);
  }
}

/** BFS/worklist reachability closure over runtime functions starting from user/core/extra roots. */
export function xaBeA64ShakeWorklist(wl: unknown, visited: unknown, aliasM: unknown, fnM: unknown): unknown {
  if ((wl === null)) {
    return visited;
  } else {
    const sym_2 = head(wl);
    const rest = tail(wl);
    const cname = (stringp(sym_2) ? aliasM.get(sym_2) : null);
    if ((cname === null)) {
      return xaBeA64ShakeWorklist(rest, visited, aliasM, fnM);
    } else if (visited.has(cname)) {
      return xaBeA64ShakeWorklist(rest, visited, aliasM, fnM);
    } else {
      const visited1 = mapPut(visited, cname, true);
      const fn = fnM.get(cname);
      const blks = ((fn === null) ? null : xaAirFnBlocks(fn));
      const refs = ((blks === null) ? null : xaBeA64ShakeScanBlks(blks, 0n, xaAirVNblks(blks), null));
      return xaBeA64ShakeWorklist(xaRevPrepend(refs, rest), visited1, aliasM, fnM);
    }
  }
}

/** Filter a runtime module's function list down to those marked reachable in `visited`. */
export function xaBeA64ShakeFilterFns(fns: unknown, visited: unknown, acc: unknown): unknown {
  if ((fns === null)) {
    return reverse(acc);
  } else {
    const fn = head(fns);
    return xaBeA64ShakeFilterFns(tail(fns), visited, (visited.has(xaAirFnName(fn)) ? cons(fn, acc) : acc));
  }
}

/** Tree-shake the AArch64 AIR runtime module, retaining only functions reachable from user code and core roots. */
export function xaBeA64ShakeRtFns(userLmod: unknown, rtMod: unknown, extraRoots: unknown): unknown {
  const rtFns = xaAirModFuncs(rtMod);
  const maps = xaBeA64ShakeBuildRtMaps(rtFns, new Map(), new Map(), null);
  const fnM = nth(0n, maps);
  const aliasM = nth(1n, maps);
  const errRoots = nth(2n, maps);
  const coreRoots = [
    "rt_alloc_slow",
    "rt_gc_run",
    "rt_gc_copy",
    "rt_gc_scan_obj",
    "rt_gc_scan_range",
    "rt_gc_sweep_syms",
    "rt_gc_grow_for",
    "rt_intern_buf",
    "rt_b_string_to_symbol",
    "rt_str_alloc",
    "rt_sb_stack_err",
    "rt_div_zero",
    "rt_prim_oob",
    "rt_b_error",
    "rt_fatal_str",
    "rt_err_notfn",
    "rt_err_arity",
    "rt_err_arity_clo",
    "rt_err_type",
    "rt_err_i64_val",
    "rt_err_catch_depth"
  ];
  const uRefs = xaBeA64ShakeScanModFns(xaAirModFuncs(userLmod), null);
  const wl0 = xaRevPrepend(errRoots, xaRevPrepend(coreRoots, xaRevPrepend(extraRoots, uRefs)));
  const visited = xaBeA64ShakeWorklist(wl0, new Map(), aliasM, fnM);
  const keptFns = xaBeA64ShakeFilterFns(rtFns, visited, null);
  return xaAirMkMod(xaAirModName(rtMod), xaAirModData(rtMod), keptFns, xaAirModAttrs(rtMod));
}

/** Map referenced builtin closure labels to their underlying runtime implementation function labels. */
export function xaBeA64CollectBcloFlbls(refs: unknown, bcloTbl: unknown, acc: unknown): unknown {
  if ((refs === null)) {
    return acc;
  } else {
    const ent = bcloTbl.get(head(refs));
    if ((ent === null)) {
      return xaBeA64CollectBcloFlbls(tail(refs), bcloTbl, acc);
    } else {
      return xaBeA64CollectBcloFlbls(tail(refs), bcloTbl, cons(nth(0n, ent), acc));
    }
  }
}

/** Deduplicate a list of builtin closure labels while preserving first-seen order. */
export function xaBeA64MergeBclosLoop(xs: unknown, seen: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const x = head(xs);
    if ((!seen.has(x))) {
      return xaBeA64MergeBclosLoop(tail(xs), mapPut(seen, x, true), cons(x, acc));
    } else {
      return xaBeA64MergeBclosLoop(tail(xs), seen, acc);
    }
  }
}

/** Union and deduplicate two lists of referenced builtin closure labels. */
export function xaBeA64MergeBclos(a: unknown, b: unknown): unknown {
  return xaBeA64MergeBclosLoop(xaAppendFast(a, b), new Map(), null);
}

/** Insert every `'lbl` definition from an AArch64 code/data form list into a symbol set. */
export function xaBeA64CollectLblsInto(forms: unknown, tbl: unknown): unknown {
  if ((forms === null)) {
    return tbl;
  } else {
    const f = head(forms);
    if ((pairp(f) && al_eq(head(f), sym("lbl")) && (!(nth(1n, f) === null)))) {
      return xaBeA64CollectLblsInto(tail(forms), mapPut(tbl, nth(1n, f), true));
    } else {
      return xaBeA64CollectLblsInto(tail(forms), tbl);
    }
  }
}

/** Assemble the required runtime shaker roots for `_start`/trampolines, builtin closures, quotes/bigints, and optional JIT. */
export function xaBeA64ExtraRoots(cmod0c: unknown, bcloFlbls: unknown, usesJitP: unknown): unknown {
  const baseRoots = [
    "rt_gc_run",
    "rt_intern_buf",
    "rt_err_notfn",
    "rt_err_arity",
    "rt_err_arity_clo",
    "rt_err_type",
    "rt_err_i64_val",
    "rt_err_catch_depth",
    "rt_err_not_vec",
    "rt_fatal_str",
    "rt_b_vec",
    "rt_arena_unwind_to",
    "rt_arena_unwind_to_depth",
    "rt_sigaction_ign_pipe",
    "rt_init_main_stk",
    "rt_w1s_init_heap",
    "rt_freeze_const_globals",
    "rt_find_export",
    "rt_b_format_sexp",
    "rt_write_cstr",
    "rt_b_string_to_number",
    "rt_w1s_str_from_cstr",
    "rt_b_cons",
    "rt_b_reverse",
    "rt_b_parse_lisp",
    "rt_cli_args_list",
    "rt_b_car",
    "rt_b_cdr",
    "rt_apply_list",
    "rt_sb_stack_err",
    "rt_cli_file_arg",
    "rt_cli_aln_file_arg",
    "rt_cli_aln_manifest",
    "rt_cli_env_telemetry",
    "rt_cli_validate_flags",
    "rt_cli_run_repl",
    "rt_cli_run_comp_daemon",
    "rt_cli_emit_result",
    "rt_print_profile"
  ];
  const jitRoots = (
    al_truthy(usesJitP)
      ? cons(
        "rt_sandbox_worker_main",
        cons("rt_w2s_jit_cli_exec", cons("rt_w2s_jit_cli_cleanup", baseRoots))
      )
      : baseRoots
  );
  const r0 = xaRevPrepend(bcloFlbls, jitRoots);
  const r1 = ((xaCmodXcmbigord(cmod0c) === null) ? r0 : cons("rt_cstr_to_num", r0));
  const r2 = (
    (xaCmodXcmquos(cmod0c) === null)
      ? r1
      : cons("rt_b_cons", cons("rt_b_map_from_pairs", cons("rt_cstr_to_num", r1)))
  );
  return r2;
}

/** Emit minimal exit/ret stubs for `rt_sandbox_worker_main` / `rt_w2s_jit_cli_*` when JIT was shaken out. */
export function xaBeA64UnusedJitCliStubs(rtMod: unknown): unknown {
  const fns = xaAirModFuncs(rtMod);
  const s0 = (
    (xaAirRtFindFn(fns, "rt_sandbox_worker_main") === null)
      ? [
        [sym("lbl"), "rt_sandbox_worker_main"],
        [sym("movz"), 0n, 1n, 0n],
        [sym("movz"), 8n, 94n, 0n],
        [sym("svc"), 0n]
      ]
      : null
  );
  const s1 = (
    (xaAirRtFindFn(fns, "rt_w2s_jit_cli_exec") === null)
      ? cons(
        [sym("lbl"), "rt_w2s_jit_cli_exec"],
        cons([sym("movz"), 0n, 1n, 0n], cons([sym("movz"), 8n, 94n, 0n], cons([sym("svc"), 0n], s0)))
      )
      : s0
  );
  const s2 = (
    (xaAirRtFindFn(fns, "rt_w2s_jit_cli_cleanup") === null)
      ? cons([sym("lbl"), "rt_w2s_jit_cli_cleanup"], cons([sym("ret")], s1))
      : s1
  );
  return s2;
}

/** Insert a chunk's string symbol definitions into a defined-label lookup set. */
export function xaBeA64CollectSdefsInto(sdefs: unknown, tbl: unknown): unknown {
  if ((sdefs === null)) {
    return tbl;
  } else {
    return xaBeA64CollectSdefsInto(tail(sdefs), mapPut(tbl, head(head(sdefs)), true));
  }
}

/** Gather all string symbol definitions across a list of packed code chunks. */
export function xaBeA64CollectChunksLbls(chunks: unknown, tbl: unknown): unknown {
  if ((chunks === null)) {
    return tbl;
  } else {
    return xaBeA64CollectChunksLbls(tail(chunks), xaBeA64CollectSdefsInto(nth(3n, head(chunks)), tbl));
  }
}

/** Compile the shaken runtime, synthesize `xa_init_program` and JIT symtab, and link user+runtime+top chunks into ELF64. */
export function xaBeA64FinishElfFromUserOpts(uChunks: unknown, topChunks: unknown, cmod0c: unknown, usesJitP: unknown, bcloRefs0: unknown, rtPr: unknown, topFn: unknown, fnLblMap0: unknown): unknown {
  const bcloTbl = xaAirRtBcloTable();
  const rtMod = head(rtPr);
  const rtFnLblMap = tail(rtPr);
  const bcloRefs = (
    al_truthy(usesJitP)
      ? mapKeys(bcloTbl)
      : xaBeA64MergeBclos(bcloRefs0, xaAirRtCollectBcloRefs(rtMod, cmod0c))
  );
  const rtModData = xaAirModData(rtMod);
  const rtDm = xaBeA64BuildDataMapLoop(rtModData, new Map());
  const cmod0p = xaAirPreinternDataLoop(rtModData, cmod0c);
  const rtRes = xaBeA64CompileModPackedPar(xaAirModFuncs(rtMod), rtFnLblMap, rtDm, cmod0p, null, null);
  const rtPl = (al_truthy(xaAirErrP(rtRes)) ? (() => { throw new Error(tail(rtRes)); })() : tail(rtRes));
  const rtChunks = nth(0n, rtPl);
  const cmod1 = xaBeA64CmodResetCode(nth(1n, rtPl));
  const ipr = xaBeA64InitProgramIr(cmod1, topFn, fnLblMap0);
  const modf = head(ipr);
  const initIr = tail(ipr);
  const bcloRefsF = (
    al_truthy(usesJitP)
      ? bcloRefs
      : xaBeA64MergeBclos(bcloRefs, xaAirRtCollectBcloRefs(null, modf))
  );
  const jitStubs = xaBeA64UnusedJitCliStubs(rtMod);
  const pfxIr = xaAppendFast(xaBeA64TrampolineIr(), jitStubs);
  const pfxChunk = xaBeA64StreamFinishChunk(xaBeA64StreamAddFnIr(pfxIr, 0n, xaBeA64StreamNew(0n, null)));
  const initChunk = xaBeA64StreamFinishChunk(xaBeA64StreamAddFnIr(initIr, 0n, xaBeA64StreamNew(0n, null)));
  const jitSyms = (
    al_truthy(usesJitP)
      ? (() => {
        const rtData0 = xaBeA64RtDataForOpts(bcloRefsF, null);
        const defLbls = (() => {
          const __th_1 = mapPut(new Map(), "xa_bss_base", true);
          const __th_2 = xaBeA64CollectSdefsInto(nth(3n, pfxChunk), __th_1);
          const __th_3 = xaBeA64CollectChunksLbls(rtChunks, __th_2);
          return xaBeA64CollectLblsInto(rtData0, __th_3);
        })();
        return xaAirRtFilterDefinedSyms(xaAirRtJitSymsFrom(rtFnLblMap), defLbls, null);
      })()
      : null
  );
  const codeChunks = cons(pfxChunk, xaAppendFast(rtChunks, xaAppendFast(uChunks, cons(initChunk, topChunks))));
  const udata = xaBeA64X86dataToA64Loop(xaBuildUserData(modf), null);
  const dataForms = xaAppendFast(xaBeA64RtDataForOpts(bcloRefsF, jitSyms), udata);
  const jitNoteP = (al_truthy(usesJitP) ? xaStrInListP("xa-jit-compile", xaExportNamesFor(modf)) : null);
  return xaBeA64ParMergePackedOpts(codeChunks, dataForms, 0n, jitNoteP);
}

/** Link compiled user chunks into an AArch64 ELF64 binary with no separate post-init top chunks. */
export function xaBeA64FinishElfFromUser(uChunks: unknown, cmod0c: unknown, usesJitP: unknown, bcloRefs0: unknown, rtPr: unknown, topFn: unknown, fnLblMap0: unknown): unknown {
  return xaBeA64FinishElfFromUserOpts(uChunks, null, cmod0c, usesJitP, bcloRefs0, rtPr, topFn, fnLblMap0);
}

/** Merge the top-init fused worker result into the main AArch64 fused payload while keeping its code chunks separate. */
export function xaBeA64MergeTopFused(topRes: unknown, mpl: unknown, newId: unknown): unknown {
  if ((topRes === null)) {
    return [null, nth(1n, mpl), nth(2n, mpl), nth(3n, mpl), nth(4n, mpl)];
  } else if (al_truthy(xaAirErrP(topRes))) {
    throw new Error(tail(topRes));
  } else {
    const cmod = nth(1n, mpl);
    const m2 = xaBeA64ParMergeFusedRes([topRes], 0n, 1n, cmod, newId, null, reverse(nth(2n, mpl)), nth(3n, mpl), nth(4n, mpl), xaCmodXcmsyms(cmod), xaCmodXcmsymord(cmod), xaCmodXcmstrs(cmod), xaCmodXcmstrord(cmod), xaCmodXcmbigs(cmod), xaCmodXcmbigord(cmod), xaCmodXcmquos(cmod), xaCmodXcmdata(cmod));
    if (al_truthy(xaAirErrP(m2))) {
      throw new Error(tail(m2));
    } else {
      return tail(m2);
    }
  }
}

/** Select the full AArch64 runtime when JIT is used, else tree-shake it (re-including sandbox worker if isolated sandbox is live). */
export function xaBeA64ShakeRtFor(usesJitP: unknown, lmod: unknown, extraRoots: unknown): unknown {
  if (al_truthy(usesJitP)) {
    return xaAirRtFullModAndLblMap("aarch64");
  } else {
    const pr1 = xaAirRtShakenModAndLblMapOpts("aarch64", lmod, extraRoots, null);
    if (((!(xaAirRtFindFn(xaAirModFuncs(head(pr1)), "rt_b_xa_jit_sandbox_isolated") === null)) &&
      (xaAirRtFindFn(xaAirModFuncs(head(pr1)), "rt_sandbox_worker_main") === null))) {
      return xaAirRtShakenModAndLblMapOpts("aarch64", lmod, cons("rt_sandbox_worker_main", extraRoots), null);
    } else {
      return pr1;
    }
  }
}

/**
 * End-to-end Linux AArch64 static ELF64 compiler from Alien AST forms (fused parallel pipeline for >=64 defs)
 * honoring `--profile` (per-function fids, no inlining), `--check-contracts`, and `--trace`.
 */
/** @caps (!jit !io !try) */
export function xaBeA64BuildElfFromAirOpts(forms: unknown, capsStr: unknown, shk: unknown, prof: unknown, pure: unknown, o2: unknown, contracts: unknown, traceFn: unknown): unknown {
  const cmod0 = xaAirPrepCmodOpts(forms, capsStr, shk, prof, pure, o2, contracts, traceFn, true);
  const topFn = xaAirPickTopFn(xaCmodXcmfuns(cmod0), 0n);
  const nF0 = al_wrap((xaListLen(xaCmodXcmfunord(cmod0)) + xaListLen(xaCmodXcmtops(cmod0))));
  const fnLblMap0 = xaAirBuildFnLblMap(cmod0, topFn);
  const sb = xaCmodSandboxP(cmod0);
  const bcloTbl = xaAirRtBcloTable();
  if (((sb === null) && (nF0 >= 64n))) {
    const sr = xaAirLScanCmod(cmod0, topFn, null);
    if (al_truthy(xaAirErrP(sr))) {
      throw new Error(tail(sr));
    } else {
      const fnSigs = nth(0n, tail(sr));
      const dSp = xaAirSplitTopDefs(nth(1n, tail(sr)), topFn, null, null);
      const defs = head(dSp);
      const topDefs = tail(dSp);
      const nDefs = xaListLen(defs);
      const nworkers = ((nF0 >= 160n) ? 8n : 4n);
      const qd = al_div(nDefs, nworkers);
      const rd = al_mod(nDefs, nworkers);
      const cmodp = xaParPreinternLoop(xaCmodXcmtops(cmod0), xaParPreinternDefuns(xaCmodXcmfunord(cmod0), cmod0));
      const cmodw = xaBeA64CmodChunkInit(cmodp, 0n);
      const id0 = xaCmodXcmid(cmodp);
      const tasks = xaBeA64SplitFusedChunksLoop(defs, 0n, nworkers, qd, rd, id0, cmodw, fnSigs, fnLblMap0, topFn, prof, null);
      const resVec = pmapVec(xaBeA64ParFusedChunk, tasks);
      const topRes = (
        (topDefs === null)
          ? null
          : xaBeA64ParFusedChunk([
            nworkers,
            (id0 + ((nworkers + 1n) * 10000000n)),
            ((nworkers + 1n) * 1000000n),
            topDefs,
            cmodw,
            fnSigs,
            fnLblMap0,
            topFn,
            prof
          ])
      );
      const newId = (id0 + ((nworkers + 2n) * 10000000n));
      const mres = xaBeA64ParMergeFusedRes(resVec, 0n, nworkers, cmodp, newId, null, null, null, null, xaCmodXcmsyms(cmodp), xaCmodXcmsymord(cmodp), xaCmodXcmstrs(cmodp), xaCmodXcmstrord(cmodp), xaCmodXcmbigs(cmodp), xaCmodXcmbigord(cmodp), xaCmodXcmquos(cmodp), xaCmodXcmdata(cmodp));
      const mpl0 = (al_truthy(xaAirErrP(mres)) ? (() => { throw new Error(tail(mres)); })() : tail(mres));
      const mpl = xaBeA64MergeTopFused(topRes, mpl0, newId);
      const uChunks = nth(0n, mpl0);
      const topChunks = nth(0n, mpl);
      const cmod0c = nth(1n, mpl);
      const uRefs = nth(2n, mpl);
      const bcloRefs0 = nth(3n, mpl);
      const usesJitP = nth(4n, mpl);
      const bcloFlbls = xaBeA64CollectBcloFlbls(bcloRefs0, bcloTbl, null);
      const extraRoots = xaAppendFast(uRefs, xaBeA64ExtraRoots(cmod0c, bcloFlbls, usesJitP));
      const rtPr = xaBeA64ShakeRtFor(usesJitP, null, extraRoots);
      return xaBeA64FinishElfFromUserOpts(uChunks, topChunks, cmod0c, usesJitP, bcloRefs0, rtPr, topFn, fnLblMap0);
    }
  } else {
    const lr = xaAirLLowerModCmodOpts(cmod0, topFn, ["module", true, null]);
    const hmod = (al_truthy(xaAirErrP(lr)) ? (() => { throw new Error(tail(lr)); })() : tail(lr));
    const hfuncs0 = xaAirModFuncs(hmod);
    const modData = xaAirModData(hmod);
    const fnLblMap = xaAirRegLiftedLamsLoop(hfuncs0, fnLblMap0, 0n);
    const lamDacc = xaAirEmitLamClosLoop(hfuncs0, fnLblMap, topFn, xaCmodXcmfuns(cmod0), xaCmodXcmdata(cmod0));
    const cmod0b = xaBeA64CmodSetData(cmod0, lamDacc);
    const cmod0p = xaAirPreinternDataLoop(modData, cmod0b);
    const dataMap = xaBeA64BuildDataMapLoop(modData, new Map());
    const noInl = (al_bool((!(prof === null))) || al_bool((!(xaCmodTraceFn(cmod0) === null))));
    const lmod = xaAirOptCompileHmodOpts(null, hmod, noInl);
    const lfuncs0 = xaAirModFuncs(lmod);
    const lfuncs = (
      (prof === null)
        ? lfuncs0
        : xaAirAttachProfFidsLoop(lfuncs0, xaCmodXcmfuns(cmod0p), topFn, null)
    );
    const fSp = xaAirSplitTopFn(lfuncs, topFn, xaCmodXcmfuns(cmod0p), null, null);
    const uRes = xaBeA64CompileModPackedPar(head(fSp), fnLblMap, dataMap, cmod0p, null, null);
    const uPl = (al_truthy(xaAirErrP(uRes)) ? (() => { throw new Error(tail(uRes)); })() : tail(uRes));
    const uChunks = nth(0n, uPl);
    const cmod0c1 = nth(1n, uPl);
    const tRes = (
      (tail(fSp) === null)
        ? xaAirOk([null, cmod0c1])
        : xaBeA64CompileModPackedPar(tail(fSp), fnLblMap, dataMap, cmod0c1, null, null)
    );
    const tPl = (al_truthy(xaAirErrP(tRes)) ? (() => { throw new Error(tail(tRes)); })() : tail(tRes));
    const topChunks = nth(0n, tPl);
    const cmod0c = nth(1n, tPl);
    const usesJitP = xaAirRtModUsesJitP(lmod);
    const bcloRefs0 = xaAirRtCollectBcloRefs(lmod, cmod0c);
    const bcloFlbls = xaBeA64CollectBcloFlbls(bcloRefs0, bcloTbl, null);
    const extraRoots = xaBeA64ExtraRoots(cmod0c, bcloFlbls, usesJitP);
    const rtPr = xaBeA64ShakeRtFor(usesJitP, lmod, extraRoots);
    return xaBeA64FinishElfFromUserOpts(uChunks, topChunks, cmod0c, usesJitP, bcloRefs0, rtPr, topFn, fnLblMap);
  }
}

/** Default-option AArch64 AIR ELF64 build (no profiling, contracts, or tracing). */
/** @caps (!jit !io !try) */
export function xaBeA64BuildElfFromAir(forms: unknown, capsStr: unknown, shk: unknown, pure: unknown, o2: unknown): unknown {
  return xaBeA64BuildElfFromAirOpts(forms, capsStr, shk, null, pure, o2, null, null);
}

/** Compile Alien AST forms to a packed Linux AArch64 ELF64 image with default full-caps, shaken, pure settings. */
/** @caps (!jit !io !try) */
export function xaBeA64CompileElfPacked(forms: unknown): unknown {
  return xaBeA64BuildElfFromAir(forms, "all", true, true, null);
}

/** Read an `.aln` source file, compile it to a standalone Linux AArch64 ELF64 binary, and write it to disk. */
/** @caps (!jit !fs !io !try) */
export function xaBeA64CompileToElfFile(alnPath: unknown, outElfPath: unknown): unknown {
  const src = readFile(alnPath);
  const forms = xaStdParseLisp(src);
  const packed = xaBeA64BuildElfFromAir(forms, "all", true, true, null);
  return xaWriteElfRaw(outElfPath, packed);
}

/** Build a fast lookup map from host runtime symbol names to absolute 64-bit addresses for JIT linking. */
export function xaBeA64JitExtTbl(symalist: unknown, tbl: unknown): unknown {
  if ((symalist === null)) {
    return tbl;
  } else {
    const ent = head(symalist);
    return xaBeA64JitExtTbl(tail(symalist), mapPut(tbl, head(ent), tail(ent)));
  }
}

/** Look up an external host runtime symbol address in `ext-tbl`, erroring if unresolved. */
export function xaBeA64JitLookupExt(sym_2: unknown, extTbl: unknown): unknown {
  const hit = extTbl.get(sym_2);
  if ((hit === null)) {
    throw new Error(("Unknown AArch64 JIT symbol: " + String(sym_2)));
  } else {
    return hit;
  }
}

/** Emit a fixed `movz`/`movk` sequence materializing a 48/64-bit absolute host address into `rd`. */
export function xaBeA64JitEmitMov64Onto(rd: unknown, addr: unknown, acc: unknown): unknown {
  const w0 = (addr & 65535n);
  const w1 = ((addr >> 16n) & 65535n);
  const w2 = ((addr >> 32n) & 65535n);
  const w3 = ((addr >> 48n) & 65535n);
  const a1 = (() => {
    const __th_1 = acc;
    const __th_2 = cons([sym("movz"), rd, w0, 0n], __th_1);
    const __th_3 = cons([sym("movk"), rd, w1, 1n], __th_2);
    return cons([sym("movk"), rd, w2, 2n], __th_3);
  })();
  if ((w3 === 0n)) {
    return a1;
  } else {
    return cons([sym("movk"), rd, w3, 3n], a1);
  }
}

/** Deduplicate and append a `movz/movk x16, #addr; br x16` trampoline veneer for out-of-range JIT calls/branches. */
export function xaBeA64JitAddVeneer(sym_2: unknown, extTbl: unknown, nextId: unknown, venMap: unknown, venRev: unknown): unknown {
  const hit = venMap.get(sym_2);
  if ((!(hit === null))) {
    return [hit, nextId, venMap, venRev];
  } else {
    const addr = xaBeA64JitLookupExt(sym_2, extTbl);
    const vlbl = (".Ljit_ven_" + String(nextId));
    const vforms = xaBeA64JitEmitMov64Onto(16n, addr, [[sym("lbl"), vlbl]]);
    const vforms2 = cons([sym("br"), 16n], vforms);
    return [vlbl, al_wrap((nextId + 1n)), mapPut(venMap, sym_2, vlbl), xaAppendFast(vforms2, venRev)];
  }
}

/** Rewrite external branches in JIT code to target local veneers and external `adr-lbl` to absolute 64-bit loads. */
export function xaBeA64JitRewriteCode(forms: unknown, localLbls: unknown, extTbl: unknown, nextId: unknown, venMap: unknown, venRev: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return xaAppendFast(reverse(acc), reverse(venRev));
  } else {
    const ins = head(forms);
    const op = head(ins);
    if (((al_eq(op, sym("bl")) || al_eq(op, sym("b"))) && (!(localLbls.has(nth(1n, ins)))))) {
      const vr = xaBeA64JitAddVeneer(nth(1n, ins), extTbl, nextId, venMap, venRev);
      return xaBeA64JitRewriteCode(tail(forms), localLbls, extTbl, nth(1n, vr), nth(2n, vr), nth(3n, vr), cons([op, nth(0n, vr)], acc));
    } else if (((al_eq(op, sym("bcond")) ||
        al_eq(op, sym("bcond-far")) ||
        al_eq(op, sym("cbz")) ||
        al_eq(op, sym("cbnz")) ||
        al_eq(op, sym("cbz-far")) ||
        al_eq(op, sym("cbnz-far"))) &&
      (!(localLbls.has(nth(2n, ins)))))) {
      const vr = xaBeA64JitAddVeneer(nth(2n, ins), extTbl, nextId, venMap, venRev);
      return xaBeA64JitRewriteCode(tail(forms), localLbls, extTbl, nth(1n, vr), nth(2n, vr), nth(3n, vr), cons([op, nth(1n, ins), nth(0n, vr)], acc));
    } else if (((al_eq(op, sym("tbz")) ||
        al_eq(op, sym("tbnz")) ||
        al_eq(op, sym("tbz-far")) ||
        al_eq(op, sym("tbnz-far"))) &&
      (!(localLbls.has(nth(3n, ins)))))) {
      const vr = xaBeA64JitAddVeneer(nth(3n, ins), extTbl, nextId, venMap, venRev);
      return xaBeA64JitRewriteCode(tail(forms), localLbls, extTbl, nth(1n, vr), nth(2n, vr), nth(3n, vr), cons([op, nth(1n, ins), nth(2n, ins), nth(0n, vr)], acc));
    } else if ((al_eq(op, sym("adr-lbl")) && (!(localLbls.has(nth(2n, ins)))))) {
      const addr = xaBeA64JitLookupExt(nth(2n, ins), extTbl);
      const acc1 = xaBeA64JitEmitMov64Onto(nth(1n, ins), addr, acc);
      return xaBeA64JitRewriteCode(tail(forms), localLbls, extTbl, nextId, venMap, venRev, acc1);
    } else {
      return xaBeA64JitRewriteCode(tail(forms), localLbls, extTbl, nextId, venMap, venRev, cons(ins, acc));
    }
  }
}

/** Resolve external `addr`/`u64-lbl` relocations in JIT data forms to absolute `u64` host addresses. */
export function xaBeA64JitRewriteData(forms: unknown, localLbls: unknown, extTbl: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return reverse(acc);
  } else {
    const form = head(forms);
    const op = head(form);
    if (((al_eq(op, sym("addr")) || al_eq(op, sym("u64-lbl"))) && (!(localLbls.has(nth(1n, form)))))) {
      const addr = xaBeA64JitLookupExt(nth(1n, form), extTbl);
      const addend = ((xaListLen(form) >= 3n) ? nth(2n, form) : 0n);
      return xaBeA64JitRewriteData(tail(forms), localLbls, extTbl, cons([sym("u64"), (addr + addend)], acc));
    } else {
      return xaBeA64JitRewriteData(tail(forms), localLbls, extTbl, cons(form, acc));
    }
  }
}

/**
 * Assemble and relocate AArch64 code and data into an in-process W^X JIT image at `jitvbase`
 * (64KiB-aligned RX code + RW data, returning entry/export/global addresses and packed bytes).
 */
export function xaBeA64EmitJit(codeForms: unknown, dataForms: unknown, extTbl: unknown, jitvbase: unknown): unknown {
  const localLbls = xaBeA64CollectLblsInto(dataForms, xaBeA64CollectLblsInto(codeForms, new Map()));
  const codeForms2 = xaBeA64JitRewriteCode(codeForms, localLbls, extTbl, 0n, new Map(), null, null);
  const dataForms2 = xaBeA64JitRewriteData(dataForms, localLbls, extTbl, null);
  const cinfo = xaBeA64LayoutCodeFixpoint(codeForms2, 0n, jitvbase);
  const codeend = nth(0n, cinfo);
  const tbl1 = nth(1n, cinfo);
  const wcode = nth(2n, cinfo);
  const dataoff = xaBeA64AlignUp(codeend, 65536n);
  const datavaddr = (jitvbase + dataoff);
  const dlay = xaBeA64LayoutLoop(dataForms2, 0n, datavaddr, null, tbl1);
  const datasz = head(dlay);
  const tbl2 = tail(dlay);
  const initaddr = xaBeA64LookupLbl("xa_init_program", tbl2, true);
  const expaddr = xaBeA64LookupLbl("xa_exports_table", tbl2, null);
  const gsaddr = xaBeA64LookupLbl("xa_user_globals_start", tbl2, null);
  const geaddr = xaBeA64LookupLbl("xa_user_globals_end", tbl2, null);
  const r1 = xaBeA64EncodeLoop(wcode, 0n, jitvbase, tbl2, null);
  const padlen = (dataoff - codeend);
  const r2 = xaPushZerosRaw(padlen, r1);
  const r3 = xaBeA64EncodeLoop(dataForms2, 0n, datavaddr, tbl2, r2);
  const chunks = reverse(r3);
  const totbytes = (dataoff + datasz);
  return [totbytes, dataoff, initaddr, expaddr, gsaddr, geaddr, chunks];
}

/** Lower a prepared `cmod` through AIR to AArch64 IR and emit a relocated in-process W^X JIT image. */
export function xaBeA64CompileJitFromCmod(cmod0: unknown, symalist: unknown, jitvbase: unknown): unknown {
  const topFn = xaAirPickTopFn(xaCmodXcmfuns(cmod0), 0n);
  const fnLblMap0 = xaAirBuildFnLblMap(cmod0, topFn);
  const lr = xaAirLLowerModCmodOpts(cmod0, topFn, ["jit", true, null]);
  const hmod = (al_truthy(xaAirErrP(lr)) ? (() => { throw new Error(tail(lr)); })() : tail(lr));
  const hfuncs0 = xaAirModFuncs(hmod);
  const modData = xaAirModData(hmod);
  const fnLblMap = xaAirRegLiftedLamsLoop(hfuncs0, fnLblMap0, 0n);
  const lamDacc = xaAirEmitLamClosLoop(hfuncs0, fnLblMap, topFn, xaCmodXcmfuns(cmod0), xaCmodXcmdata(cmod0));
  const cmod0b = xaBeA64CmodSetData(cmod0, lamDacc);
  const dataMap = xaBeA64BuildDataMapLoop(modData, new Map());
  const sb = xaCmodSandboxP(cmod0b);
  const lmod = (al_truthy(sb) ? xaAirOptVerifyHmod(true, hmod) : xaAirOptCompileHmod(null, hmod));
  const fSp = xaAirSplitTopFn(xaAirModFuncs(lmod), topFn, xaCmodXcmfuns(cmod0b), null, null);
  const uRes = (
    al_truthy(sb)
      ? xaBeA64CompileModLoopOpts(head(fSp), fnLblMap, dataMap, cmod0b, null, true, null)
      : xaBeA64CompileModPar(head(fSp), fnLblMap, dataMap, cmod0b, null, null)
  );
  const uPl = (al_truthy(xaAirErrP(uRes)) ? (() => { throw new Error(tail(uRes)); })() : tail(uRes));
  const uIrs = nth(0n, uPl);
  const cmod0c1 = xaBeA64CmodResetCode(nth(1n, uPl));
  const tRes = ((tail(fSp) === null) ? xaAirOk([null, cmod0c1]) : (al_truthy(sb) ? xaBeA64CompileModLoopOpts(tail(fSp), fnLblMap, dataMap, cmod0c1, null, true, null) : xaBeA64CompileModPar(tail(fSp), fnLblMap, dataMap, cmod0c1, null, null)));
  const tPl = (al_truthy(xaAirErrP(tRes)) ? (() => { throw new Error(tail(tRes)); })() : tail(tRes));
  const topIrs = nth(0n, tPl);
  const cmod0c = xaBeA64CmodResetCode(nth(1n, tPl));
  const ipr = xaBeA64InitProgramIrAs("xa_init_program", null, cmod0c, topFn, fnLblMap);
  const modf = head(ipr);
  const initIr = tail(ipr);
  const codeForms = reverse(xaBeA64FlattenIrs(topIrs, xaRevPrepend(initIr, xaBeA64FlattenIrs(uIrs, null))));
  const udata = xaBeA64X86dataToA64Loop(xaBuildUserData(modf), null);
  const extTbl = xaBeA64JitExtTbl(symalist, new Map());
  return xaBeA64EmitJit(codeForms, udata, extTbl, jitvbase);
}

/** Compile raw Alien AST forms (with macro/std expansion and type inference) into an in-process AArch64 JIT image. */
/** @caps (!jit !io !try) */
export function xaBeA64CompileJit(forms: unknown, symalist: unknown, jitvbase: unknown): unknown {
  const uforms = xaExpandUserMacros(forms);
  const mforms = xaPrepFormsWith(uforms, xaFormsUseStdP([uforms]));
  const noTc = xaCliNoTypecheckP();
  const mod0a = xaCmodNew();
  const mod0 = (
    al_truthy(noTc)
      ? xaCmodUpd(mod0a, _o2, [null, null, null, xaCflagsWithNoTc(null, true)])
      : mod0a
  );
  const mod1 = xaScanTopLoop(mforms, mod0);
  const mod1s = xaShakeMod(xaCheckUniqueMod(xaCheckFnCapsMod(xaCheckJitExportUniq(mod1), null)), null);
  const mod1f = xaInferFixparams(mod1s);
  const mod1ty = xaInferTypesMod(mod1f);
  return xaBeA64CompileJitFromCmod(mod1ty, symalist, jitvbase);
}

/** Validate AST depth/purity/capabilities and compile untrusted forms into a fuel-checked AArch64 sandbox JIT image. */
/** @caps !io */
export function xaBeA64CompileJitSandbox(forms0: unknown, symalist: unknown, jitvbase: unknown, caps: unknown): unknown {
  const forms = xaNormVecLits(forms0);
  const _dchk = xaSbxCheckDepth(forms);
  const _chk = xaCheckNoInternalOps(forms);
  const _pchk = xaCheckPureSyntax(forms);
  const _sbok = xaSbValidateAst(forms);
  const _nchk = xaModChkNestedModimp(forms);
  const mforms = (al_truthy(xaModHasFormsP(forms)) ? xaExpandModules(forms) : forms);
  const _nomac = (
    al_truthy(xaUmacHasDefmacroP(mforms))
      ? (() => { throw new Error("defmacro is not supported inside xa-jit-sandbox; pre-expand macros first"); })()
      : true
  );
  const expanded = xaExpandMacrosLim(mforms, 20000n);
  const _dchk2 = xaSbxCheckDepth(expanded);
  const _nstd = xaSbCheckNoStdRedef(expanded);
  const pforms = xaAppendFast(xaPrepStdForms(expanded), expanded);
  const cspec = xaSandboxCapsSpec(caps);
  const cf = xaCflagsWithNoTc([null, cspec, true], xaCliNoTypecheckDirectP());
  const mod0a = xaCmodNew();
  const mod0 = xaCmodUpd(mod0a, _pure, true, _o2, [null, null, null, cf]);
  const mod1 = xaScanTopLoop(pforms, mod0);
  const mod1u = xaCheckUniqueMod(xaCheckFnCapsMod(xaCheckJitExportUniq(mod1), true));
  const mod1s = xaShakeMod(mod1u, null);
  const mod1c = xaCheckCapsMod(xaCheckFnCapsMod(mod1s, true));
  const mod1f = xaInferFixparams(mod1c);
  const mod1ty = xaInferTypesMod(mod1f);
  return xaBeA64CompileJitFromCmod(mod1ty, symalist, jitvbase);
}

/** Pre-widen conditional branches targeting external symbols to `*-far` so XAO1 only emits 26-bit text relocations. */
export function xaBeA64XaoWidenExtBcond(forms: unknown, localLbls: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return reverse(acc);
  } else {
    const ins = head(forms);
    const op = head(ins);
    const nins = (((al_eq(op, sym("bcond")) || al_eq(op, sym("cbz")) || al_eq(op, sym("cbnz"))) &&
      (!(localLbls.has(nth(2n, ins))))) ? [
      (() => {
        switch (op) {
          case sym("bcond"):
          {
            return sym("bcond-far");
          }
          case sym("cbz"):
          {
            return sym("cbz-far");
          }
          default:
          {
            return sym("cbnz-far");
          }
        }
      })(),
      nth(1n, ins),
      nth(2n, ins)
    ] : (((al_eq(op, sym("tbz")) || al_eq(op, sym("tbnz"))) && (!(localLbls.has(nth(3n, ins))))) ? [
      (al_eq(op, sym("tbz")) ? sym("tbz-far") : sym("tbnz-far")),
      nth(1n, ins),
      nth(2n, ins),
      nth(3n, ins)
    ] : ins));
    return xaBeA64XaoWidenExtBcond(tail(forms), localLbls, cons(nins, acc));
  }
}

/** Encode `bcond-far` for XAO1 `.text`, emitting a `TEXT_REL_A64_JUMP26` relocation when the target is external. */
export function xaBeA64EncTextXaoBcondFar(cc: unknown, sym_2: unknown, pos: unknown, tbl: unknown, chs: unknown, rels: unknown): unknown {
  if (tbl.has(sym_2)) {
    const ws = xaBeA64BcondFarWords(cc, sym_2, pos, tbl);
    return [cons(xaPkU32(tail(ws)), cons(xaPkU32(head(ws)), chs)), rels];
  } else {
    const c = xaBeA64CcCode(cc);
    if ((c >= 14n)) {
      return [
        cons(xaPkU32(3573751839n), cons(xaPkU32(335544320n), chs)),
        cons(["TEXT_REL_A64_JUMP26", pos, sym_2], rels)
      ];
    } else {
      const inv = xaBeA64CcCode(xaBeA64InvertCc(cc));
      const w0 = xaBeA64U32((1409286144n | (al_wrap((2n << 5n)) | inv)));
      return [
        cons(xaPkU32(335544320n), cons(xaPkU32(w0), chs)),
        cons(["TEXT_REL_A64_JUMP26", (pos + 4n), sym_2], rels)
      ];
    }
  }
}

/** Encode `cbz-far`/`cbnz-far` for XAO1 `.text`, emitting a `TEXT_REL_A64_JUMP26` relocation when external. */
export function xaBeA64EncTextXaoCbzFar(isNz: unknown, rt: unknown, sym_2: unknown, pos: unknown, tbl: unknown, chs: unknown, rels: unknown): unknown {
  if (tbl.has(sym_2)) {
    const ws = xaBeA64CbzFarWords(isNz, rt, sym_2, pos, tbl);
    return [cons(xaPkU32(tail(ws)), cons(xaPkU32(head(ws)), chs)), rels];
  } else {
    const invBase = (al_truthy(isNz) ? 3019898880n : 3036676096n);
    const r = xaBeA64ChkReg31(rt, "cbz rt");
    const w0 = xaBeA64U32((invBase | (al_wrap((2n << 5n)) | r)));
    return [
      cons(xaPkU32(335544320n), cons(xaPkU32(w0), chs)),
      cons(["TEXT_REL_A64_JUMP26", (pos + 4n), sym_2], rels)
    ];
  }
}

/** Encode `tbz-far`/`tbnz-far` for XAO1 `.text`, emitting a `TEXT_REL_A64_JUMP26` relocation when external. */
export function xaBeA64EncTextXaoTbzFar(isNz: unknown, rt: unknown, bit: unknown, sym_2: unknown, pos: unknown, tbl: unknown, chs: unknown, rels: unknown): unknown {
  if (tbl.has(sym_2)) {
    const ws = xaBeA64TbzFarWords(isNz, rt, bit, sym_2, pos, tbl);
    return [cons(xaPkU32(tail(ws)), cons(xaPkU32(head(ws)), chs)), rels];
  } else {
    const invBase = (al_truthy(isNz) ? 905969664n : 922746880n);
    const b = xaBeA64ChkU(bit, 63n, "tbz bit");
    const b5 = (b >> 5n);
    const b40 = (b & 31n);
    const r = xaBeA64ChkReg31(rt, "tbz rt");
    const w0 = xaBeA64U32((invBase | (al_wrap((b5 << 31n)) | (al_wrap((b40 << 19n)) | (al_wrap((2n << 5n)) | r)))));
    return [
      cons(xaPkU32(335544320n), cons(xaPkU32(w0), chs)),
      cons(["TEXT_REL_A64_JUMP26", (pos + 4n), sym_2], rels)
    ];
  }
}

/** Encode AArch64 code forms into XAO1 `.text` chunks, collecting string symbol defs and CALL26/JUMP26/ADR21 relocs. */
export function xaBeA64EncTextXaoLoop(forms: unknown, pos: unknown, tbl: unknown, chs: unknown, defs: unknown, rels: unknown): unknown {
  if ((forms === null)) {
    return [pos, reverse(chs), reverse(defs), reverse(rels)];
  } else {
    const ins = head(forms);
    const op = head(ins);
    const rem = tail(forms);
    if (al_eq(op, sym("lbl"))) {
      const nm = nth(1n, ins);
      return xaBeA64EncTextXaoLoop(rem, pos, tbl, chs, (stringp(nm) ? cons(cons(nm, pos), defs) : defs), rels);
    } else if ((al_eq(op, sym("bl")) && (!(tbl.has(nth(1n, ins)))))) {
      return xaBeA64EncTextXaoLoop(rem, (pos + 4n), tbl, cons(xaPkU32(2483027968n), chs), defs, cons(["TEXT_REL_A64_CALL26", pos, nth(1n, ins)], rels));
    } else if ((al_eq(op, sym("b")) && (!(tbl.has(nth(1n, ins)))))) {
      return xaBeA64EncTextXaoLoop(rem, (pos + 4n), tbl, cons(xaPkU32(335544320n), chs), defs, cons(["TEXT_REL_A64_JUMP26", pos, nth(1n, ins)], rels));
    } else if (al_eq(op, sym("adr-lbl"))) {
      const rd = nth(1n, ins);
      const w0 = xaBeA64U32((2415919104n | xaBeA64ChkReg31(rd, "adrp rd")));
      const w1 = xaBeA64Imm12Word(2432696320n, rd, rd, 0n);
      return xaBeA64EncTextXaoLoop(rem, (pos + 8n), tbl, cons(xaPkU32(w1), cons(xaPkU32(w0), chs)), defs, cons(["TEXT_REL_A64_ADR21", pos, nth(2n, ins)], rels));
    } else if (al_eq(op, sym("bcond-far"))) {
      const r = xaBeA64EncTextXaoBcondFar(nth(1n, ins), nth(2n, ins), pos, tbl, chs, rels);
      return xaBeA64EncTextXaoLoop(rem, (pos + 8n), tbl, nth(0n, r), defs, nth(1n, r));
    } else if ((al_eq(op, sym("cbz-far")) || al_eq(op, sym("cbnz-far")))) {
      const r = xaBeA64EncTextXaoCbzFar(al_eq(op, sym("cbnz-far")), nth(1n, ins), nth(2n, ins), pos, tbl, chs, rels);
      return xaBeA64EncTextXaoLoop(rem, (pos + 8n), tbl, nth(0n, r), defs, nth(1n, r));
    } else if ((al_eq(op, sym("tbz-far")) || al_eq(op, sym("tbnz-far")))) {
      const r = xaBeA64EncTextXaoTbzFar(al_eq(op, sym("tbnz-far")), nth(1n, ins), nth(2n, ins), nth(3n, ins), pos, tbl, chs, rels);
      return xaBeA64EncTextXaoLoop(rem, (pos + 8n), tbl, nth(0n, r), defs, nth(1n, r));
    } else if (((al_eq(op, sym("bcond")) || al_eq(op, sym("cbz")) || al_eq(op, sym("cbnz"))) &&
      (!(tbl.has(nth(2n, ins)))))) {
      throw new Error(("AArch64 XAO1 conditional branch to external symbol: " + String(nth(2n, ins))));
    } else if (((al_eq(op, sym("tbz")) || al_eq(op, sym("tbnz"))) && (!(tbl.has(nth(3n, ins)))))) {
      throw new Error(("AArch64 XAO1 tbz/tbnz branch to external symbol: " + String(nth(3n, ins))));
    } else {
      const w = xaBeA64InstWord(ins, pos, tbl);
      return xaBeA64EncTextXaoLoop(rem, (pos + 4n), tbl, cons(xaPkU32(w), chs), defs, rels);
    }
  }
}

/** Lay out and encode an AArch64 code stream into raw XAO1 `.text` chunks, symbol defs, and relocations. */
export function xaBeA64EncTextXaoChs(codeForms: unknown): unknown {
  const localLbls = xaBeA64CollectLblsInto(codeForms, new Map());
  const forms0 = xaBeA64XaoWidenExtBcond(codeForms, localLbls, null);
  const cinfo = xaBeA64LayoutCodeFixpoint(forms0, 0n, 0n);
  const tbl = nth(1n, cinfo);
  const wcode = nth(2n, cinfo);
  return xaBeA64EncTextXaoLoop(wcode, 0n, tbl, null, null, null);
}

/** Encode AArch64 code forms into a hex-string XAO1 `.text` payload for text-based object files. */
export function xaBeA64EncTextXao(codeForms: unknown): unknown {
  const r = xaBeA64EncTextXaoChs(codeForms);
  return [nth(0n, r), xaChunksToHexLoop(nth(1n, r), null), nth(2n, r), nth(3n, r)];
}

/** Encode AArch64 code forms into a binary-bytes XAO1 `.text` payload. */
export function xaBeA64EncTextXaoBin(codeForms: unknown): unknown {
  const r = xaBeA64EncTextXaoChs(codeForms);
  return [nth(0n, r), xaChunksToBytes(nth(1n, r)), nth(2n, r), nth(3n, r)];
}

/** Encode AArch64 data forms into XAO1 `.data` chunks, emitting 64-bit `CDATA_REL64` relocations for symbol addresses. */
export function xaBeA64EncDataXaoLoop(forms: unknown, pos: unknown, chs: unknown, defs: unknown, rel64s: unknown): unknown {
  if ((forms === null)) {
    return [pos, reverse(chs), reverse(defs), reverse(rel64s)];
  } else {
    const form = head(forms);
    const op = head(form);
    const rem = tail(forms);
    switch (op) {
      case sym("lbl"):
      {
        const nm = nth(1n, form);
        return xaBeA64EncDataXaoLoop(rem, pos, chs, (stringp(nm) ? cons(cons(nm, pos), defs) : defs), rel64s);
      }
      case sym("align8"):
      case sym("align16"):
      {
        const pad = xaBeA64AlignPad(pos, (al_eq(op, sym("align16")) ? 16n : 8n));
        return xaBeA64EncDataXaoLoop(rem, (pos + pad), xaPushZerosRaw(pad, chs), defs, rel64s);
      }
      case sym("zeros"):
      {
        const cnt = nth(1n, form);
        if ((cnt > 0n)) {
          return xaBeA64EncDataXaoLoop(rem, (pos + cnt), xaPushZerosRaw(cnt, chs), defs, rel64s);
        } else {
          return xaBeA64EncDataXaoLoop(rem, pos, chs, defs, rel64s);
        }
      }
      case sym("bytes"):
      {
        const s = nth(1n, form);
        return xaBeA64EncDataXaoLoop(rem, (pos + al_len(s)), xaPushAsciiRaw(s, chs), defs, rel64s);
      }
      case sym("u64"):
      {
        return xaBeA64EncDataXaoLoop(rem, (pos + 8n), xaPushU64Raw(nth(1n, form), chs), defs, rel64s);
      }
      case sym("addr"):
      case sym("u64-lbl"):
      {
        if (((xaListLen(form) >= 3n) && (!(al_equal(nth(2n, form), 0n))))) {
          throw new Error(("AArch64 XAO1 CDATA_REL64 does not support non-zero addend for: " + nth(1n, form)));
        } else {
          return xaBeA64EncDataXaoLoop(rem, (pos + 8n), xaPushZerosRaw(8n, chs), defs, cons(cons(pos, nth(1n, form)), rel64s));
        }
      }
      default:
      {
        throw new Error(("Unsupported AArch64 XAO1 data form: " + String(op)));
      }
    }
  }
}

/** Encode AArch64 data forms into a hex-string XAO1 `.data` payload. */
export function xaBeA64EncDataXao(dataForms: unknown): unknown {
  const r = xaBeA64EncDataXaoLoop(dataForms, 0n, null, null, null);
  return [nth(0n, r), xaChunksToHexLoop(nth(1n, r), null), nth(2n, r), nth(3n, r)];
}

/** Encode AArch64 data forms into a binary-bytes XAO1 `.data` payload. */
export function xaBeA64EncDataXaoBin(dataForms: unknown): unknown {
  const r = xaBeA64EncDataXaoLoop(dataForms, 0n, null, null, null);
  return [nth(0n, r), xaChunksToBytes(nth(1n, r)), nth(2n, r), nth(3n, r)];
}

/** Selftest helper: check whether an AArch64 IR list contains any instruction with mnemonic `op`. */
export function xaBeA64IrHasOpP(ir: unknown, op: unknown): unknown {
  if ((ir === null)) {
    return null;
  } else if ((pairp(head(ir)) && al_eq(head(head(ir)), op))) {
    return true;
  } else {
    return xaBeA64IrHasOpP(tail(ir), op);
  }
}

/** Selftest helper: check whether an AArch64 IR list contains an instruction matching an exact tuple. */
export function xaBeA64IrHasExactOpP(ir: unknown, pat: unknown): unknown {
  if ((ir === null)) {
    return null;
  } else if (al_equal(head(ir), pat)) {
    return true;
  } else {
    return xaBeA64IrHasExactOpP(tail(ir), pat);
  }
}

/** Selftest helper: return the 0-based index of the first AArch64 IR instruction matching `pat`, or -1 if absent. */
export function xaBeA64IrIndexExact(ir: unknown, pat: unknown, idx: unknown): unknown {
  if ((ir === null)) {
    return -1n;
  } else if (al_equal(head(ir), pat)) {
    return idx;
  } else {
    return xaBeA64IrIndexExact(tail(ir), pat, al_wrap((idx + 1n)));
  }
}

/** Selftest helper: return the 0-based index of the first AArch64 IR instruction with mnemonic `op`, or -1 if absent. */
export function xaBeA64IrIndexOp(ir: unknown, op: unknown, idx: unknown): unknown {
  if ((ir === null)) {
    return -1n;
  } else if ((pairp(head(ir)) && al_eq(head(head(ir)), op))) {
    return idx;
  } else {
    return xaBeA64IrIndexOp(tail(ir), op, al_wrap((idx + 1n)));
  }
}

/** Selftest helper: count occurrences of a given mnemonic in an AArch64 IR list. */
export function xaBeA64IrCountOpLoop(ir: unknown, op: unknown, acc: unknown): unknown {
  if ((ir === null)) {
    return acc;
  } else if ((pairp(head(ir)) && al_eq(head(head(ir)), op))) {
    return xaBeA64IrCountOpLoop(tail(ir), op, al_wrap((acc + 1n)));
  } else {
    return xaBeA64IrCountOpLoop(tail(ir), op, acc);
  }
}

/** Selftest helper: check whether an AArch64 IR list defines `(lbl <lbl>)`. */
export function xaBeA64IrHasLblDefP(ir: unknown, lbl: unknown): unknown {
  if ((ir === null)) {
    return null;
  } else if (al_equal(head(ir), [sym("lbl"), lbl])) {
    return true;
  } else {
    return xaBeA64IrHasLblDefP(tail(ir), lbl);
  }
}

/** Selftest helper: check whether an AArch64 IR list branches to or calls `lbl`. */
export function xaBeA64IrHasLblRefP(ir: unknown, lbl: unknown): unknown {
  if ((ir === null)) {
    return null;
  } else if ((pairp(head(ir)) &&
    al_truthy((() => {
      const op = head(head(ir));
      return (
        ((al_eq(op, sym("b")) || al_eq(op, sym("bl"))) && al_equal(nth(1n, head(ir)), lbl)) ||
        (
          (
            (al_eq(op, sym("bcond")) || (al_eq(op, sym("cbz")) || al_eq(op, sym("cbnz")))) &&
            al_equal(nth(2n, head(ir)), lbl)
          ) ||
          ((al_eq(op, sym("tbz")) || al_eq(op, sym("tbnz"))) && al_equal(nth(3n, head(ir)), lbl))
        )
      );
    })()))) {
    return true;
  } else {
    return xaBeA64IrHasLblRefP(tail(ir), lbl);
  }
}

/** Return the multi-function AIR selftest module exercising arithmetic, FP/f32, SIMD, atomics, arenas, catches, and batch alloc. */
export function xaBeA64SelftestSrc(): unknown {
  return "(air-module be_a64_test\n    (data d_str string \"hello\")\n    (data d_big bigint 123456789012345678901234567890)\n    (data d_f64 f64 3.5)\n    (data d_pair pair (1 . 2))\n    (func helper ((a val) (b val) (c val) (d val) (e val) (f val) (g val)) -> (val val)\n      (attrs (effects read write alloc move hp) (caps))\n      (block entry ((a val) (b val) (c val) (d val) (e val) (f val) (g val))\n        (= (p ptr) (l.alloc (i 24) (i 6152)))\n        (l.store (type val) p (i 8) a)\n        (l.store (type val) p (i 16) g)\n        (= (pv val) (l.tag p (i 1)))\n        (l.store.wb (type val) pv (i 7) b)\n        (ret pv g)))\n    (func arith_ops ((x i64) (y i64) (fx f64) (fy f64)) -> (i64)\n      (attrs (effects div trap) (caps))\n      (block entry ((x i64) (y i64) (fx f64) (fy f64))\n        (= ((s i64) (ovf b1)) (l.add.ovf x y))\n        (= ((mp i64) (mov b1)) (l.mul.ovf x y))\n        (= (q i64) (l.sdiv s y))\n        (= (r i64) (l.srem mp y))\n        (= (sh i64) (l.shl q r))\n        (= (rt i32) (l.trunc q))\n        (= (r32 i32) (l.trunc r))\n        (= (rr i32) (l.rotr32 rt r32))\n        (= (pc i64) (l.popcnt sh))\n        (= (lz i64) (l.clz pc))\n        (= (tz i64) (l.ctz lz))\n        (= (has_neon b1) (l.cpu.has (sym neon)))\n        (= (fz f64) (l.fadd fx fy))\n        (= (fm f64) (l.fma fx fy fz))\n        (= (fs f64) (l.fsqrt fm))\n        (= (fc b1) (l.fcmp (sym ult) fx fs))\n        (= (f32a f32) (l.cvt.f32.f64 fx))\n        (= (f32b f32) (l.cvt.f32.f64 fy))\n        (= (f32m f32) (l.fma f32a f32b f32a))\n        (= (f32s f32) (l.fsqrt f32m))\n        (= (f32c b1) (l.fcmp (sym oeq) f32a f32s))\n        (= (fc64 i64) (l.zext fc))\n        (= (f32c64 i64) (l.zext f32c))\n        (= (cboth i64) (l.or fc64 f32c64))\n        (= (tzc i64) (l.add tz cboth))\n        (= (rri i64) (l.zext rr))\n        (= (tzi i64) (l.add tzc rri))\n        (= (fi i64) (l.cvt.i64.f64 fm))\n        (= (mov64 i64) (l.zext mov))\n        (= (sel0 i64) (l.select ovf fi tzi))\n        (= (sel i64) (l.add sel0 mov64))\n        (switch sel ((i 0) (b0 sel)) ((i 1) (b1 sel)) (default (bdef sel))))\n      (block b0 ((v0 i64))\n        (= (b0v i64) (l.add v0 (i 10)))\n        (ret b0v))\n      (block b1 ((v1 i64))\n        (= (b1v i64) (l.sub v1 (i 1)))\n        (ret b1v))\n      (block bdef ((vd i64))\n        (ret vd)))\n    (func fp10_mix ((a0 f64) (a1 f64) (a2 f64) (a3 f64) (a4 f64) (a5 f64) (a6 f64) (a7 f64) (a8 f64) (a9 f64) (unused val)) -> (val f64)\n      (attrs (effects) (caps))\n      (block entry ((a0 f64) (a1 f64) (a2 f64) (a3 f64) (a4 f64) (a5 f64) (a6 f64) (a7 f64) (a8 f64) (a9 f64) (unused val))\n        (= (s89 f64) (l.fadd a8 a9))\n        (= (s f64) (l.fadd a0 s89))\n        (= (cinf val) (h.const (f inf)))\n        (ret cinf s)))\n    (func simd_mem ((p ptr) (n i64)) -> (i64)\n      (attrs (effects read write alloc move hp sync) (caps))\n      (block entry ((p ptr) (n i64))\n        (l.storex (type i64) p n (i 8) (i 0) (i 42))\n        (= (lv i64) (l.loadx (type i64) p n (i 8) (i 0)))\n        (= (c1 i32) (l.trunc (i 1)))\n        (= (c2 i32) (l.trunc (i 2)))\n        (= ((old32 i32) (ok b1)) (l.cas (type i32) p (i 0) c1 c2) (ord sc))\n        (= (cnil val) (h.const nil))\n        (= (dynp ptr) (l.alloc.fill (i 24) (i 6152) cnil))\n        (= (dynt val) (l.tag dynp (i 1)))\n        (= (va (vec f64 2)) (v.broadcast (type (vec f64 2)) (f 1.5)))\n        (= (vb (vec f64 2)) (v.load (type (vec f64 2)) dynp (i 0)))\n        (= (vc (vec f64 2)) (v.fma va vb va))\n        (v.store (type (vec f64 2)) dynp (i 0) vc)\n        (= (rsum f64) (v.reduce vc))\n        (= (c7 i32) (l.trunc (i 7)))\n        (= (vi (vec i32 4)) (v.broadcast (type (vec i32 4)) c7))\n        (= (vj (vec i32 4)) (v.add vi vi))\n        (= (vceq (vec i32 4)) (v.cmpeq vj vi))\n        (= (msk i64) (v.movemask vceq))\n        (= (ri i64) (l.cvt.i64.f64 rsum))\n        (= (s1 i64) (l.add msk ri))\n        (= (s2 i64) (l.add lv s1))\n        (ret s2)))\n    (func arena_catch_mv ((x val) (n i64)) -> (val)\n      (attrs (effects read write alloc move hp trap div) (caps dyn))\n      (block entry ((x val) (n i64))\n        (= cnil (h.const nil))\n        (= ct (h.const t))\n        (= csym (h.const (sym foo)))\n        (= cstr (h.const \"hi\"))\n        (= cs (h.const (data d_str)))\n        (= cb (h.const (data d_big)))\n        (= cf (h.const (data d_f64)))\n        (= cp (h.const (data d_pair)))\n        (= clo0 (h.clo.new (sym helper)))\n        (= ((r0 val) (r1 val)) (call helper cnil ct csym cstr cs cb cf))\n        (h.arena.enter)\n        (= (p ptr) (l.alloc (i 24) (i 6152)))\n        (l.store (type val) p (i 8) r0)\n        (l.store (type val) p (i 16) r1)\n        (= (av val) (l.tag p (i 1)))\n        (= ((e0 val) (e1 val)) (h.arena.exit av cp))\n        (= (vv val) (call.rt (sym rt_b_vec) e0 e1))\n        (h.catch.enter (blk hblk))\n        (= (cv val) (call.clo clo0 e0 vv cnil ct csym cstr cs))\n        (h.catch.exit)\n        (ret cv))\n      (block hblk ((hv0 val) (unused1 val) (unused2 val)) (attrs handler)\n        (ret hv0)))\n    (func tail_fp_target ((a f64) (b f64)) -> (f64)\n      (attrs (effects) (caps))\n      (block entry ((a f64) (b f64))\n        (= (s f64) (l.fadd a b))\n        (ret s)))\n    (func tail_fp_swap ((a f64) (b f64)) -> (f64)\n      (attrs (effects) (caps))\n      (block entry ((a f64) (b f64))\n        (tailcall tail_fp_target b a)))\n    (func m3_features ((x val) (y i64)) -> (val)\n      (attrs (effects read write alloc move hp) (caps) (prof-fid 42))\n      (block entry ((x val) (y i64))\n        (= (p1 ptr) (l.alloc (i 24) (i 6152)) (attr alloc-batch-total 48))\n        (l.store (type val) p1 (i 8) x)\n        (l.store (type val) p1 (i 16) x)\n        (= (t1 val) (l.tag p1 (i 1)))\n        (= (p2 ptr) (l.alloc (i 24) (i 6152)) (attr alloc-batch-member t))\n        (l.store (type val) p2 (i 8) t1)\n        (l.store (type val) p2 (i 16) t1)\n        (= (t2 val) (l.tag p2 (i 1)))\n        (ret t2)))\n    (func reg_fixes ((p ptr) (idx i64) (a f32)) -> (f32)\n      (attrs (effects read write) (caps))\n      (block entry ((p ptr) (idx i64) (a f32))\n        (l.store (type f64) p idx (f 1.5))\n        (= (fa f32) (l.fadd a a))\n        (ret fa))))";
}

/** Return the privileged AIR selftest module testing `l.sys`, `l.hp.get/set`, `noguard`, and `(entry ...)` aliases. */
export function xaBeA64SelftestPrivSrc(): unknown {
  return "(air-module be_a64_priv (attrs privileged)\n    (func sys_demo ((fd i64) (buf ptr) (n i64)) -> (i64)\n      (attrs (effects read write move hp trap div sync) (caps io) noguard (entry \"my_sys_alias\"))\n      (block entry ((fd i64) (buf ptr) (n i64))\n        (= (r i64) (l.sys (sym write) fd buf n))\n        (= (hp i64) (l.hp.get))\n        (l.hp.set hp)\n        (ret r))))";
}

/** Verify that far-branch widening encodes unconditional `AL`/`NV` (cond 14/15) as `B target; NOP` in ELF and XAO1. */
export function xaBeA64FarUnconditionalSelftest(): unknown {
  const tbl = mapPut(new Map(), "far", cons(1048584n, true));
  const expected = cons(335806466n, 3573751839n);
  const local = xaBeA64EncTextXaoBcondFar("nv", "far", 0n, tbl, null, null);
  const external = xaBeA64EncTextXaoBcondFar(15n, "external", 0n, tbl, null, null);
  if ((al_equal(expected, xaBeA64BcondFarWords("al", "far", 0n, tbl)) &&
    al_equal(expected, xaBeA64BcondFarWords(15n, "far", 0n, tbl)) &&
    al_equal(local, [[xaPkU32(3573751839n), xaPkU32(335806466n)], null]) &&
    al_equal(external, [[xaPkU32(3573751839n), xaPkU32(335544320n)], [["TEXT_REL_A64_JUMP26", 0n, "external"]]]))) {
    return true;
  } else {
    throw new Error("AArch64 far AL/NV branch encoding failed");
  }
}

/** Verify that streaming packed assembly encodes local and external `bcond-far` with `AL`/`NV` correctly. */
export function xaBeA64PackedFarUnconditionalSelftest(): unknown {
  const ltbl = mapPut(new Map(), 1n, cons(1048584n, true));
  const local = xaBeA64FnEncodeLoop([[sym("bcond-far"), "nv", 1n]], 0n, 0n, ltbl, new Map(), null, null, 0n);
  const external = xaBeA64FnEncodeLoop([[sym("bcond-far"), 15n, "external"]], 0n, 0n, ltbl, new Map(), null, null, 0n);
  if ((al_equal(local, [[xaPkU32(3573751839n), xaPkU32(335806466n)], null, 2n]) &&
    al_equal(external, [[xaPkU32(3573751839n), xaPkU32(0n)], [[sym("b26"), 0n, "external", 335544320n]], 2n]))) {
    return true;
  } else {
    throw new Error("AArch64 packed far NV branch encoding failed");
  }
}

/**
 * LLVM-sourced (clang --target=aarch64-linux-gnu, objdump) words for the NEON forms of xa-be-a64-inst-word, covering
 * every mnemonic, arrangement class, shift/lane limit and register extreme the lowering emits.
 */
export function xaBeA64NeonEncTable(): unknown {
  return [
    [[sym("v-add"), sym("b8"), 0n, 1n, 2n], 237143072n],
    [[sym("v-add"), sym("b16"), 3n, 4n, 5n], 1311081603n],
    [[sym("v-add"), sym("h4"), 6n, 7n, 8n], 241730790n],
    [[sym("v-add"), sym("h8"), 9n, 10n, 11n], 1315669321n],
    [[sym("v-add"), sym("s2"), 12n, 13n, 14n], 246318508n],
    [[sym("v-add"), sym("s4"), 15n, 16n, 17n], 1320257039n],
    [[sym("v-add"), sym("d2"), 29n, 30n, 31n], 1325369309n],
    [[sym("v-mul"), sym("b16"), 0n, 1n, 2n], 1310891040n],
    [[sym("v-mul"), sym("h8"), 3n, 4n, 5n], 1315282051n],
    [[sym("v-mul"), sym("s2"), 6n, 7n, 8n], 245931238n],
    [[sym("v-mul"), sym("s4"), 30n, 31n, 0n], 1319149566n],
    [[sym("v-mla"), sym("h4"), 1n, 2n, 3n], 241407041n],
    [[sym("v-mla"), sym("s4"), 31n, 30n, 29n], 1321048031n],
    [[sym("v-cmeq"), sym("b16"), 0n, 1n, 2n], 1847757856n],
    [[sym("v-cmeq"), sym("s2"), 3n, 4n, 5n], 782601347n],
    [[sym("v-cmeq"), sym("d2"), 6n, 7n, 8n], 1860734182n],
    [[sym("v-fadd"), sym("s2"), 0n, 1n, 2n], 237163552n],
    [[sym("v-fadd"), sym("s4"), 3n, 4n, 5n], 1311102083n],
    [[sym("v-fadd"), sym("d2"), 30n, 31n, 29n], 1316870142n],
    [[sym("v-fmul"), sym("s4"), 6n, 7n, 8n], 1848171750n],
    [[sym("v-fmul"), sym("d2"), 9n, 10n, 11n], 1852562761n],
    [[sym("v-fmla"), sym("s2"), 12n, 13n, 14n], 237948332n],
    [[sym("v-fmla"), sym("s4"), 15n, 16n, 17n], 1311886863n],
    [[sym("v-fmla"), sym("d2"), 31n, 30n, 0n], 1314967519n],
    [[sym("v-fcmeq"), sym("s4"), 1n, 2n, 3n], 1310975041n],
    [[sym("v-fcmeq"), sym("d2"), 4n, 5n, 6n], 1315366052n],
    [[sym("v-orr"), sym("b8"), 7n, 8n, 9n], 245964039n],
    [[sym("v-orr"), sym("b16"), 10n, 11n, 12n], 1319902570n],
    [[sym("v-mov"), 30n, 7n], 1319574782n],
    [[sym("v-mov"), 0n, 31n], 1321148384n],
    [[sym("v-fcvtl"), 1n, 2n], 241268801n],
    [[sym("v-fcvtl2"), 30n, 31n], 1315011582n],
    [[sym("v-sxtl"), 3n, 4n], 253797507n],
    [[sym("v-ushr"), sym("b8"), 0n, 1n, 1n], 789513248n],
    [[sym("v-ushr"), sym("b16"), 31n, 30n, 7n], 1862862815n],
    [[sym("v-ushr"), sym("h4"), 2n, 3n, 15n], 789644386n],
    [[sym("v-ushr"), sym("h8"), 4n, 5n, 16n], 1863320740n],
    [[sym("v-ushr"), sym("s2"), 6n, 7n, 31n], 790693094n],
    [[sym("v-ushr"), sym("s4"), 8n, 9n, 32n], 1864369448n],
    [[sym("v-ushr"), sym("d2"), 10n, 11n, 63n], 1866532202n],
    [[sym("v-ushr"), sym("d2"), 12n, 13n, 64n], 1866466732n],
    [[sym("v-usra"), sym("h4"), 31n, 31n, 7n], 790173695n],
    [[sym("v-usra"), sym("h8"), 31n, 31n, 7n], 1863915519n],
    [[sym("v-usra"), sym("s2"), 31n, 31n, 14n], 791812095n],
    [[sym("v-usra"), sym("s4"), 31n, 31n, 14n], 1865553919n],
    [[sym("v-usra"), sym("s4"), 31n, 31n, 15n], 1865488383n],
    [[sym("v-usra"), sym("d2"), 31n, 31n, 28n], 1868830719n],
    [[sym("v-usra"), sym("d2"), 31n, 31n, 31n], 1868634111n],
    [[sym("v-addv"), sym("b8"), 0n, 1n], 238139424n],
    [[sym("v-addv"), sym("b16"), 2n, 3n], 1311881314n],
    [[sym("v-addv"), sym("h4"), 4n, 5n], 242333860n],
    [[sym("v-addv"), sym("h8"), 6n, 7n], 1316075750n],
    [[sym("v-addv"), sym("s4"), 31n, 30n], 1320270815n],
    [[sym("v-sminv"), sym("b16"), 0n, 1n], 1311877152n],
    [[sym("v-sminv"), sym("h8"), 2n, 3n], 1316071522n],
    [[sym("v-sminv"), sym("s4"), 4n, 5n], 1320265892n],
    [[sym("v-sminv"), sym("b8"), 6n, 7n], 238135526n],
    [[sym("v-smaxv"), sym("b16"), 31n, 30n], 1311812575n],
    [[sym("v-smaxv"), sym("h4"), 8n, 9n], 242264360n],
    [[sym("v-smaxv"), sym("s4"), 10n, 11n], 1320200554n],
    [[sym("v-addp-d"), 31n, 30n], 1592900575n],
    [[sym("v-faddp-d"), 1n, 2n], 2121324609n],
    [[sym("v-dup-gpr"), sym("b8"), 0n, 16n], 234950144n],
    [[sym("v-dup-gpr"), sym("b16"), 1n, 17n], 1308692001n],
    [[sym("v-dup-gpr"), sym("h4"), 2n, 3n], 235015266n],
    [[sym("v-dup-gpr"), sym("h8"), 4n, 5n], 1308757156n],
    [[sym("v-dup-gpr"), sym("s2"), 6n, 7n], 235146470n],
    [[sym("v-dup-gpr"), sym("s4"), 30n, 0n], 1308888094n],
    [[sym("v-dup-gpr"), sym("d2"), 31n, 16n], 1309150751n],
    [[sym("v-dup-elt"), sym("d2"), 0n, 31n, 0n], 1309149152n],
    [[sym("v-dup-elt"), sym("d2"), 1n, 2n, 1n], 1310196801n],
    [[sym("v-dup-elt"), sym("s4"), 3n, 4n, 3n], 1310459011n],
    [[sym("v-dup-elt"), sym("s2"), 5n, 6n, 0n], 235144389n],
    [[sym("v-dup-s"), 0n, 1n, 3n], 1578894368n],
    [[sym("v-dup-s"), 30n, 31n, 0n], 1577322494n],
    [[sym("v-dup-d"), 2n, 3n, 1n], 1578632290n],
    [[sym("v-dup-d"), 31n, 30n, 0n], 1577584607n],
    [[sym("v-umov-b"), 0n, 1n, 15n], 236928032n],
    [[sym("v-umov-b"), 16n, 31n, 0n], 234962928n],
    [[sym("v-umov-b"), 17n, 31n, 8n], 236011505n],
    [[sym("v-umov-h"), 2n, 3n, 7n], 236862562n],
    [[sym("v-umov-s"), 4n, 5n, 3n], 236731556n],
    [[sym("v-umov-d"), 6n, 7n, 1n], 1310211302n],
    [[sym("v-umov-d"), 16n, 31n, 0n], 1309163504n],
    [[sym("v-smov-b"), 0n, 1n, 15n], 1310665760n],
    [[sym("v-smov-b"), 16n, 31n, 0n], 1308700656n],
    [[sym("v-smov-h"), 2n, 3n, 7n], 1310600290n],
    [[sym("v-smov-s"), 4n, 5n, 3n], 1310469284n],
    [[sym("v-movi0"), 31n], 1862329375n],
    [[sym("v-movi0"), 0n], 1862329344n],
    [[sym("ldr-rq"), 0n, 1n, 2n, 0n], 1021470752n],
    [[sym("ldr-rq"), 3n, 4n, 5n, 1n], 1021671555n],
    [[sym("str-rq"), 6n, 7n, 8n, 0n], 1017669862n],
    [[sym("str-rq"), 30n, 16n, 17n, 1n], 1018264094n]
  ];
}

/**
 * NEON forms the A64 IR checker must reject: reserved or unknown arrangements, registers past 31, shifts outside
 * 1..esize, lane indices past the 128-bit register (including ones whose product with the lane width would wrap a
 * fixnum) and register-offset scales other than 0/1.
 */
export function xaBeA64NeonBadForms(): unknown {
  return [
    [sym("v-mul"), sym("d2"), 0n, 1n, 2n],
    [sym("v-mla"), sym("d2"), 0n, 1n, 2n],
    [sym("v-addv"), sym("s2"), 0n, 1n],
    [sym("v-addv"), sym("d2"), 0n, 1n],
    [sym("v-sminv"), sym("d2"), 0n, 1n],
    [sym("v-orr"), sym("s4"), 0n, 1n, 2n],
    [sym("v-fadd"), sym("b16"), 0n, 1n, 2n],
    [sym("v-fmla"), sym("h8"), 0n, 1n, 2n],
    [sym("v-add"), sym("q4"), 0n, 1n, 2n],
    [sym("v-add"), sym("s4"), 32n, 0n, 0n],
    [sym("v-ushr"), sym("b16"), 0n, 1n, 0n],
    [sym("v-ushr"), sym("b16"), 0n, 1n, 9n],
    [sym("v-usra"), sym("d2"), 0n, 1n, 65n],
    [sym("v-dup-elt"), sym("d2"), 0n, 1n, 2n],
    [sym("v-dup-elt"), sym("b16"), 0n, 1n, 16n],
    [sym("v-umov-b"), 0n, 1n, 16n],
    [sym("v-smov-s"), 0n, 1n, 4n],
    [sym("v-dup-d"), 0n, 1n, 2n],
    [sym("v-movi0"), 32n],
    [sym("ldr-rq"), 0n, 1n, 2n, 2n],
    [sym("v-dup-gpr"), sym("x2"), 0n, 1n],
    [sym("v-mov"), 0n, 32n],
    [sym("v-umov-d"), 0n, 1n, 18014398509481984n],
    [sym("v-umov-b"), 0n, 1n, 144115188075855872n],
    [sym("v-dup-elt"), sym("d2"), 0n, 1n, 1152921504606846975n]
  ];
}

/** Collect the table entries whose encoding differs from LLVM or which the checker rejects. */
export function xaBeA64NeonEncLoop(tbl: unknown, acc: unknown): unknown {
  if ((tbl === null)) {
    return reverse(acc);
  } else {
    const ins = head(head(tbl));
    const want = nth(1n, head(tbl));
    const got = xaBeA64InstWord(ins, 0n, new Map());
    const errs = xaBeA64ChkOneInst(ins, 0n, null);
    return xaBeA64NeonEncLoop(tail(tbl), ((al_equal(got, want) && (errs === null)) ? acc : cons([ins, want, got, errs], acc)));
  }
}

/** Collect the forms of `forms` that the checker wrongly accepts. */
export function xaBeA64NeonBadLoop(forms: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return reverse(acc);
  } else {
    return xaBeA64NeonBadLoop(tail(forms), ((xaBeA64ChkOneInst(head(forms), 0n, null) === null) ? cons(head(forms), acc) : acc));
  }
}

/** Whether instruction `ins` matches `pat` element-wise, the symbol `_` matching any element. */
export function xaBeA64InsMatchP(ins: unknown, pat: unknown): unknown {
  if ((pat === null)) {
    return al_bool((ins === null));
  } else if ((!pairp(ins))) {
    return null;
  } else if ((al_eq(head(pat), sym("_")) || al_equal(head(pat), head(ins)))) {
    return xaBeA64InsMatchP(tail(ins), tail(pat));
  } else {
    return null;
  }
}

/** Whether some instruction of `ir` matches `pat` (see xa-be-a64-ins-match-p). */
export function xaBeA64IrMatchP(ir: unknown, pat: unknown): unknown {
  if ((ir === null)) {
    return null;
  } else if (al_truthy(xaBeA64InsMatchP(head(ir), pat))) {
    return true;
  } else {
    return xaBeA64IrMatchP(tail(ir), pat);
  }
}

/** Concatenate a module's per-function IR lists. */
export function xaBeA64NeonCatIrs(irs: unknown, acc: unknown): unknown {
  if ((irs === null)) {
    return acc;
  } else {
    return xaBeA64NeonCatIrs(tail(irs), xaAppendFast(acc, head(irs)));
  }
}

/** Collect the patterns no instruction of `ir` matches. */
export function xaBeA64NeonMissingLoop(ir: unknown, pats: unknown, acc: unknown): unknown {
  if ((pats === null)) {
    return reverse(acc);
  } else {
    return xaBeA64NeonMissingLoop(ir, tail(pats), (al_truthy(xaBeA64IrMatchP(ir, head(pats))) ? acc : cons(head(pats), acc)));
  }
}

/**
 * AIR module whose f64x2/f32x4/i32x4/u8x16 `v.*` ops must take their NEON forms (i64x2 multiply and multiply-add keep
 * the lane emulation); its execution counterpart is the NEON step of tests/run_air_m5a_selftest.aln.
 */
export function xaBeA64NeonSelftestSrc(): unknown {
  return "(air-module a64_neon (attrs privileged)\n     (func n_f64 ((p ptr)) -> (f64)\n       (attrs (effects read write) noguard)\n       (block b0 ((p ptr))\n         (= (a (vec f64 2)) (v.load (type (vec f64 2)) p (i 0)))\n         (= (b (vec f64 2)) (v.load (type (vec f64 2)) p (i 16)))\n         (= (c (vec f64 2)) (v.fma a b a))\n         (= (d (vec f64 2)) (v.mul c b))\n         (= (e (vec f64 2)) (v.add d a))\n         (= (z (vec f64 2)) (v.broadcast (type (vec f64 2)) (f 0.0)))\n         (= (q (vec f64 2)) (v.cmpeq e z))\n         (v.store (type (vec f64 2)) p (i 32) q)\n         (= (k (vec f64 2)) (v.broadcast (type (vec f64 2)) (f 1.5)))\n         (v.store (type (vec f64 2)) p (i 48) k)\n         (= (h f64) (v.extract (type f64) e (i 1)))\n         (= (s f64) (v.reduce (sym add) (type (vec f64 2)) e))\n         (= (r f64) (l.fadd s h))\n         (ret r)))\n     (func n_f32 ((p ptr)) -> (f32)\n       (attrs (effects read write) noguard)\n       (block b0 ((p ptr))\n         (= (a (vec f32 4)) (v.load (type (vec f32 4)) p (i 0)))\n         (= (b (vec f32 4)) (v.fma a a a))\n         (= (w (vec f64 2)) (v.widen (type (vec f64 2)) b))\n         (v.store (type (vec f64 2)) p (i 16) w)\n         (= (s f32) (v.reduce (sym add) (type (vec f32 4)) b))\n         (ret s)))\n     (func n_i32 ((p ptr) (k i64)) -> (i64)\n       (attrs (effects read write) noguard)\n       (block b0 ((p ptr) (k i64))\n         (= (a (vec i32 4)) (v.load (type (vec i32 4)) p k))\n         (= (b (vec i32 4)) (v.mul a a))\n         (= (c (vec i32 4)) (v.fma a b a))\n         (= (d (vec i32 4)) (v.add c b))\n         (= (w (vec i64 2)) (v.widen (type (vec i64 2)) d))\n         (v.store (type (vec i64 2)) p k w)\n         (= (e i32) (v.extract (type i32) d (i 2)))\n         (= (s i32) (v.reduce (sym add) (type (vec i32 4)) d))\n         (= (s64 i64) (l.sext (type i64) s))\n         (= (e64 i64) (l.sext (type i64) e))\n         (= (r i64) (l.add s64 e64))\n         (ret r)))\n     (func n_u8 ((p ptr) (tg i64)) -> (i64)\n       (attrs (effects read) noguard)\n       (block b0 ((p ptr) (tg i64))\n         (= (tv (vec i8 16)) (v.broadcast (type (vec i8 16)) tg))\n         (= (a (vec i8 16)) (v.load (type (vec i8 16)) p (i 0)))\n         (= (e (vec i8 16)) (v.cmpeq a tv))\n         (= (o (vec i8 16)) (v.or e a))\n         (= (m i64) (v.movemask (type (vec i8 16)) o))\n         (= (lo i8) (v.reduce (sym min) (type (vec i8 16)) e))\n         (= (hi i8) (v.reduce (sym max) (type (vec i8 16)) e))\n         (= (lo64 i64) (l.sext (type i64) lo))\n         (= (hi64 i64) (l.sext (type i64) hi))\n         (= (r1 i64) (l.add m lo64))\n         (= (r i64) (l.add r1 hi64))\n         (ret r)))\n     (func n_i64 ((p ptr)) -> (i64)\n       (attrs (effects read write) noguard)\n       (block b0 ((p ptr))\n         (= (a (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n         (= (b (vec i64 2)) (v.mul a a))\n         (v.store (type (vec i64 2)) p (i 16) b)\n         (= (c (vec i64 2)) (v.fma a b a))\n         (v.store (type (vec i64 2)) p (i 32) c)\n         (= (x i64) (v.extract (type i64) b (i 1)))\n         (= (s i64) (v.reduce (sym add) (type (vec i64 2)) a))\n         (= (r i64) (l.add s x))\n         (ret r))))";
}

/** NEON instruction shapes the lowering of xa-be-a64-neon-selftest-src must produce (`_` = any operand). */
export function xaBeA64NeonLowerPats(): unknown {
  return [
    [sym("v-fmla"), sym("d2"), sym("_"), sym("_"), sym("_")],
    [sym("v-fmul"), sym("d2"), sym("_"), sym("_"), sym("_")],
    [sym("v-fadd"), sym("d2"), sym("_"), sym("_"), sym("_")],
    [sym("v-fcmeq"), sym("d2"), sym("_"), sym("_"), sym("_")],
    [sym("v-movi0"), sym("_")],
    [sym("v-dup-d"), sym("_"), sym("_"), 1n],
    [sym("v-dup-elt"), sym("d2"), sym("_"), 31n, 0n],
    [sym("v-faddp-d"), sym("_"), sym("_")],
    [sym("v-fmla"), sym("s4"), sym("_"), sym("_"), sym("_")],
    [sym("v-fcvtl"), sym("_"), sym("_")],
    [sym("v-fcvtl2"), 30n, sym("_")],
    [sym("fcvt-sd"), sym("_"), 31n],
    [sym("v-mul"), sym("s4"), sym("_"), sym("_"), sym("_")],
    [sym("v-mla"), sym("s4"), sym("_"), sym("_"), sym("_")],
    [sym("v-add"), sym("s4"), sym("_"), sym("_"), sym("_")],
    [sym("v-sxtl"), sym("_"), sym("_")],
    [sym("v-smov-s"), sym("_"), sym("_"), 2n],
    [sym("v-addv"), sym("s4"), 31n, sym("_")],
    [sym("v-smov-s"), sym("_"), 31n, 0n],
    [sym("v-dup-gpr"), sym("b16"), sym("_"), sym("_")],
    [sym("v-cmeq"), sym("b16"), sym("_"), sym("_"), sym("_")],
    [sym("v-orr"), sym("b16"), sym("_"), sym("_"), sym("_")],
    [sym("v-ushr"), sym("b16"), 31n, sym("_"), 7n],
    [sym("v-usra"), sym("h8"), 31n, 31n, 7n],
    [sym("v-usra"), sym("s4"), 31n, 31n, 14n],
    [sym("v-usra"), sym("d2"), 31n, 31n, 28n],
    [sym("v-umov-b"), sym("_"), 31n, 0n],
    [sym("v-umov-b"), 17n, 31n, 8n],
    [sym("add-r-lsl"), sym("_"), sym("_"), 17n, 8n],
    [sym("v-sminv"), sym("b16"), 31n, sym("_")],
    [sym("v-smaxv"), sym("b16"), 31n, sym("_")],
    [sym("v-smov-b"), sym("_"), 31n, 0n],
    [sym("v-addp-d"), 31n, sym("_")],
    [sym("v-umov-d"), sym("_"), 31n, 0n],
    [sym("v-umov-d"), sym("_"), sym("_"), 1n]
  ];
}

/**
 * Compile the NEON self-test module (full or fast RA) and return the problems: a compile error, the lowering shapes
 * it lacks, or an i64x2 multiply / multiply-add that left the lane emulation.
 */
export function xaBeA64NeonLowerCheck(fastP: unknown): unknown {
  const pr = xaAirParseStr(xaBeA64NeonSelftestSrc());
  const cr = (
    al_truthy(head(pr))
      ? xaBeA64CompileModOpts(tail(pr), new Map(), xaCmodNew(), fastP, true)
      : xaAirErr(("parse: " + String(tail(pr))))
  );
  const ir = (al_truthy(xaAirErrP(cr)) ? null : xaBeA64NeonCatIrs(nth(0n, tail(cr)), null));
  if (al_truthy(xaAirErrP(cr))) {
    return [sym("compile"), tail(cr)];
  } else if ((al_truthy(xaBeA64IrMatchP(ir, [sym("v-mul"), sym("d2"), sym("_"), sym("_"), sym("_")])) ||
    al_truthy(xaBeA64IrMatchP(ir, [sym("v-mla"), sym("d2"), sym("_"), sym("_"), sym("_")])))) {
    return [sym("i64-mul-not-emulated")];
  } else {
    return xaBeA64NeonMissingLoop(ir, (
      al_truthy(fastP)
        ? xaBeA64NeonLowerPats()
        : cons(
          [sym("ldr-rq"), sym("_"), sym("_"), sym("_"), 0n],
          cons([sym("str-rq"), sym("_"), sym("_"), sym("_"), 0n], xaBeA64NeonLowerPats())
        )
    ), null);
  }
}

/**
 * AArch64 NEON self-test: LLVM-checked encodings, checker rejections, and the NEON shapes of the v.* lowering under
 * both register allocators (i64x2 multiply stays emulated). Returns t or raises with the failures.
 */
export function xaBeA64NeonSelftest(): unknown {
  const encBad = xaBeA64NeonEncLoop(xaBeA64NeonEncTable(), null);
  const chkBad = xaBeA64NeonBadLoop(xaBeA64NeonBadForms(), null);
  const fullBad = xaBeA64NeonLowerCheck(null);
  const fastBad = xaBeA64NeonLowerCheck(true);
  if (((encBad === null) && (chkBad === null) && (fullBad === null) && (fastBad === null))) {
    return true;
  } else {
    throw new Error(("a64 NEON selftest failed: " + formatSexp([sym("enc"), encBad, sym("chk"), chkBad, sym("full"), fullBad, sym("fast"), fastBad])));
  }
}

/**
 * Comprehensive AArch64 backend self-test covering ARMv8 word encodings, 2-segment & packed ELF64,
 * full/fast RA, peephole, bitmask N=0, branch widening/fusion, atomics, trampolines, and runtime shaker.
 */
export function xaBeA64Selftest(): unknown {
  const _tailFrameCheck = xaBeX64TailFrameSelftest(true);
  const wRet = xaBeA64InstWord([sym("ret")], 4194480n, null);
  const wSvc = xaBeA64InstWord([sym("svc"), 0n], 4194480n, null);
  const wCmpAsr63 = xaBeA64InstWord([sym("cmp-r-asr63"), 16n, 0n], 4194480n, null);
  const wCmpsp = xaBeA64InstWord([sym("cmp-sp"), 31n, 16n], 4194480n, null);
  const wCnt = xaBeA64InstWord([sym("cnt-8b"), 31n, 31n], 4194480n, null);
  const wAddext = xaBeA64InstWord([sym("add-ext"), 31n, 31n, 16n], 4194480n, null);
  const wSubext = xaBeA64InstWord([sym("sub-ext"), 31n, 31n, 16n], 4194480n, null);
  const wBrk = xaBeA64InstWord([sym("brk"), 1n], 4194480n, null);
  const wDccvau = xaBeA64InstWord([sym("dc-cvau"), 16n], 4194480n, null);
  const wIcivau = xaBeA64InstWord([sym("ic-ivau"), 16n], 4194480n, null);
  const wCtr = xaBeA64InstWord([sym("mrs-ctr-el0"), 11n], 4194480n, null);
  const lblsT = mapPut(new Map(), "t", cons(4259840n, null));
  const wAdrp = xaBeA64AdrpWords(0n, "t", 4194480n, lblsT);
  const encOk = (
    al_bool((wRet === 3596551104n)) &&
    (
      al_bool((wSvc === 3556769793n)) &&
      (
        al_bool((wCmpAsr63 === 3951099423n)) &&
        (
          al_bool((wCmpsp === 3945817087n)) &&
          (
            al_bool((wCnt === 237001727n)) &&
            (
              al_bool((wAddext === 2335204351n)) &&
              (
                al_bool((wSubext === 3408946175n)) &&
                (
                  al_bool((wBrk === 3558866976n)) &&
                  (
                    al_bool((wDccvau === 3574299440n)) &&
                    (
                      al_bool((wIcivau === 3574297904n)) &&
                      (
                        al_bool((wCtr === 3577413675n)) &&
                        (al_bool((head(wAdrp) === 2415919232n)) && al_bool((tail(wAdrp) === 2432696320n)))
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
  const _e1 = (
    al_truthy(encOk)
      ? null
      : (() => { throw new Error(("enc-ok failed: cmp-asr63=" + String(wCmpAsr63))); })()
  );
  const rawElf = xaBeA64EmitRawElf([
    [sym("label"), "_start"],
    [sym("movz"), 0n, 42n, 0n],
    [sym("movz"), 8n, 93n, 0n],
    [sym("svc"), 0n],
    [sym("ret")]
  ]);
  const seg2Elf = xaBeA64EmitElf([
    [sym("lbl"), "_start"],
    [sym("adr-lbl"), 0n, "msg"],
    [sym("movz"), 0n, 0n, 0n],
    [sym("movz"), 8n, 94n, 0n],
    [sym("svc"), 0n]
  ], [[sym("lbl"), "msg"], [sym("bytes"), "ok"], [sym("zeros"), 6n]], 0n);
  const _e2 = (
    ((head(rawElf) > 120n) && (head(seg2Elf) > 65536n))
      ? null
      : (() => { throw new Error("elf size check failed"); })()
  );
  const pr = xaAirParseStr(xaBeA64SelftestSrc());
  const hmod = (
    al_truthy(head(pr))
      ? tail(pr)
      : (() => { throw new Error(("selftest parse error: " + tail(pr))); })()
  );
  const lr = xaAirH2lMod(hmod);
  const lmod = (al_truthy(xaAirErrP(lr)) ? (() => { throw new Error(tail(lr)); })() : tail(lr));
  const cmod0 = xaCmodNew();
  const fmap = mapPut(mapPut(mapPut(mapPut(mapPut(mapPut(mapPut(mapPut(mapPut(mapPut(new Map(), "reg_fixes", ["xfn_reg_fixes", "xclo_reg_fixes", 3n]), "m3_features", ["xfn_m3_features", "xclo_m3_features", 2n]), "tail_fp_swap", ["xfn_tail_fp_swap", "xclo_tail_fp_swap", 2n]), "tail_fp_target", ["xfn_tail_fp_target", "xclo_tail_fp_target", 2n]), "sys_demo", ["xfn_sys_demo", "xclo_sys_demo", 3n]), "arena_catch_mv", ["xfn_arena_catch_mv", "xclo_arena_catch_mv", 2n]), "simd_mem", ["xfn_simd_mem", "xclo_simd_mem", 2n]), "fp10_mix", ["xfn_fp10_mix", "xclo_fp10_mix", 11n]), "arith_ops", ["xfn_arith_ops", "xclo_arith_ops", 4n]), "helper", ["xfn_helper", "xclo_helper", 7n]);
  const crFull = xaBeA64CompileModOpts(lmod, fmap, cmod0, null, null);
  const crFast = xaBeA64CompileModOpts(lmod, fmap, cmod0, true, null);
  const _fullChk = (al_truthy(xaAirErrP(crFull)) ? (() => { throw new Error(tail(crFull)); })() : null);
  const _fastChk = (al_truthy(xaAirErrP(crFast)) ? (() => { throw new Error(tail(crFast)); })() : null);
  const prPriv = xaAirParseStr(xaBeA64SelftestPrivSrc());
  const privMod = (
    al_truthy(head(prPriv))
      ? tail(prPriv)
      : (() => { throw new Error(("priv parse error: " + tail(prPriv))); })()
  );
  const crPriv = xaBeA64CompileModOpts(privMod, fmap, cmod0, null, true);
  const _privChk = (al_truthy(xaAirErrP(crPriv)) ? (() => { throw new Error(tail(crPriv)); })() : null);
  const irs = nth(0n, tail(crFull));
  const pirs = nth(0n, tail(crPriv));
  const irArith = nth(1n, irs);
  const irReg = nth(8n, irs);
  const irSys = nth(0n, pirs);
  const irOk = (
    al_truthy(xaBeA64IrHasOpP(irArith, sym("smulh")))
      ? (
        al_truthy(xaBeA64IrHasOpP(irArith, sym("cmp-r-asr63")))
          ? (
            al_truthy(xaBeA64IrHasLblRefP(irArith, "rt_sb_stack_err"))
              ? (
                al_truthy(xaBeA64IrHasOpP(irArith, sym("fadd-d")))
                  ? (
                    al_truthy(xaBeA64IrHasOpP(irArith, sym("fcvtzs-xd")))
                      ? (
                        al_truthy(xaBeA64IrHasOpP(irSys, sym("svc")))
                          ? (
                            al_truthy(xaBeA64IrHasLblDefP(irSys, "my_sys_alias"))
                              ? (
                                (!(al_truthy(xaBeA64IrHasLblRefP(irSys, "rt_sb_stack_err"))))
                                  ? (
                                    al_truthy(xaBeA64IrHasExactOpP(irReg, [sym("fmov-dx"), 30n, 17n]))
                                      ? (
                                        al_bool((!(al_truthy(xaBeA64IrHasExactOpP(irReg, [sym("fmov-dx"), 30n, 16n]))))) &&
                                        al_bool((xaBeA64IrCountOpLoop(irReg, sym("fcvt-ds"), 0n) === 1n))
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
  const _e3 = (al_truthy(irOk) ? null : (() => { throw new Error("ir-ok check failed"); })());
  const mfr = [
    sym("a64-frame"),
    null,
    null,
    0n,
    0n,
    0n,
    0n,
    null,
    null,
    null,
    null,
    mapPut(new Map(), 0n, -32n),
    -48n,
    -64n,
    -80n,
    -96n,
    96n,
    new Map(),
    null,
    new Map(),
    null,
    0n,
    0n,
    new Map(),
    null,
    new Map()
  ];
  const mfn = xaAirMkFn("m", null, null, null, null, null, new Map(), null, new Map(), null);
  const cvtVm = mapPut(mapPut(new Map(), "fx", 1n), "d", 0n);
  const cvtLm = mapPut(mapPut(new Map(), 1n, "d0"), 0n, [sym("raw-slot"), 0n]);
  const cvtCtx = [fmap, new Map(), cvtLm, cvtVm, mfr, null, new Map(), new Map(), new Map(), null];
  const cvtIns = xaAirMkInst([["d", "i64"]], "l.cvt.i64.f64", [[sym("var"), "fx"]], null, null, null);
  const cvtIr = reverse(nth(0n, xaBeA64LowerInst(cvtIns, 0n, mfn, cvtCtx, [null, null, cmod0])));
  const cvtOk = (
    al_truthy(xaBeA64IrHasExactOpP(cvtIr, [sym("adds-i"), 31n, 17n, 1n]))
      ? al_bool((!(al_truthy(xaBeA64IrHasExactOpP(cvtIr, [sym("adds-i"), 17n, 17n, 1n])))))
      : null
  );
  const _e4a = (
    al_truthy(cvtOk)
      ? null
      : (() => { throw new Error("l.cvt.i64.f64 spilled dst check failed"); })()
  );
  const casVm = mapPut(mapPut(mapPut(mapPut(mapPut(new Map(), "n", 4n), "o", 3n), "p", 2n), "ok", 1n), "d", 0n);
  const casLm = mapPut(mapPut(mapPut(mapPut(mapPut(new Map(), 4n, "x3"), 3n, "x2"), 2n, "x11"), 1n, "x1"), 0n, "x0");
  const casIr = reverse(
    nth(
      0n,
      xaBeA64EmitAtomic("cas", "i64", [["d", "i64"], ["ok", "b1"]], [[sym("var"), "p"], [sym("i"), 0n], [sym("var"), "o"], [sym("var"), "n"]], casLm, casVm, mfr, new Map(), [null, null, cmod0])
    )
  );
  const casOk = (
    al_bool((!(al_truthy(xaBeA64IrHasExactOpP(casIr, [sym("stur-x"), 11n, 29n, -48n]))))) &&
    (
      al_bool((!(al_truthy(xaBeA64IrHasExactOpP(casIr, [sym("stur-x"), 11n, 29n, -64n]))))) &&
      (
        al_bool((!(al_truthy(xaBeA64IrHasExactOpP(casIr, [sym("stur-x"), 11n, 29n, -80n]))))) &&
        al_bool((!(al_truthy(xaBeA64IrHasExactOpP(casIr, [sym("str-x"), 11n, 31n, 0n])))))
      )
    )
  );
  const _e4b = (
    al_truthy(casOk)
      ? null
      : (() => { throw new Error("l.cas x11 preservation check failed"); })()
  );
  const lepSt = xaBeA64LoadExtraParams(true, null, mfr, [null, null, cmod0]);
  const _e4c = (
    al_truthy(xaBeA64IrHasExactOpP(nth(0n, lepSt), [sym("str-x"), 31n, 28n, 200n]))
      ? null
      : (() => { throw new Error("load-extra-params stale [x28+200] check failed"); })()
  );
  const qfR = xaBeA64InitQval(f64(1.5), 0n, 0n, cmod0, null);
  const qvR = xaBeA64InitQval(xaBeA64NormQval([10n, [20n, 30n]]), 0n, 0n, cmod0, null);
  const _e4d = (
    (al_truthy(xaBeA64IrHasExactOpP(nth(2n, qfR), [sym("add-i"), 0n, 0n, 5n])) &&
      (nth(0n, qvR) >= 4n))
      ? null
      : (() => { throw new Error("init-qval f64/nested-vec check failed"); })()
  );
  const sg17Ir = reverse(nth(0n, xaBeA64StoreGpr(cons(sym("mem"), -300n), 17n, [null, null, cmod0])));
  const _e4e = (
    (al_truthy(xaBeA64IrHasExactOpP(sg17Ir, [sym("str-x"), 16n, 31n, 0n])) &&
      al_truthy(xaBeA64IrHasExactOpP(sg17Ir, [sym("ldr-x"), 16n, 31n, 0n])) &&
      al_truthy(xaBeA64IrHasExactOpP(sg17Ir, [sym("str-x"), 17n, 16n, 0n])))
      ? null
      : (() => { throw new Error("store-gpr x17 deep-slot x16 save/restore check failed"); })()
  );
  const _e4f = (
    (al_truthy(xaBeA64IrHasExactOpP(casIr, [sym("stp-pre"), 14n, 15n, 31n, -2n])) &&
      al_truthy(xaBeA64IrHasExactOpP(casIr, [sym("ldp-post"), 14n, 15n, 31n, 2n])) &&
      (!(al_truthy(xaBeA64IrHasExactOpP(casIr, [sym("stur-x"), 14n, 29n, -80n])))))
      ? null
      : (() => { throw new Error("emit-atomic t2/t3 stack save check failed"); })()
  );
  const spOffIr = reverse(xaBeA64EmitStoreOffOnto(sym("x"), 17n, 31n, -300n, 31n, null));
  const _e4g = (
    al_truthy(xaBeA64IrHasExactOpP(spOffIr, [sym("sub-i"), 15n, 31n, 284n]))
      ? null
      : (() => { throw new Error("emit-store-off-onto rn=31 offset adjust check failed"); })()
  );
  const _e4h = (
    (al_truthy(xaBeA64RawStrAlignOkP(24n)) && al_truthy(xaBeA64BcloAlignOkP()))
      ? null
      : (() => { throw new Error("raw string / static closure .data 8-byte alignment check failed"); })()
  );
  const badChk = xaBeA64CheckIrOpts([[sym("lbl"), "f"], [sym("ret")]], null, 0n, null);
  const badBig = xaBeA64CheckIrOpts([[sym("lbl"), "f"], [sym("movz"), 0n, 184467440737095516160n, 0n], [sym("ret")]], null, 0n, true);
  const badStl = xaBeA64CheckIrOpts([[sym("lbl"), "f"], [sym("stlxr-x"), 8n, 8n, 9n], [sym("ret")]], null, 0n, true);
  const badOrd = xaBeA64CheckIrOpts([[sym("lbl"), "f"], [sym("mov-rr"), 29n, 31n], [sym("stp-pre"), 29n, 30n, 31n, -2n], [sym("ret")]], true, 0n, true);
  const m4bSysOk = (
    al_equal(xaBeA64SysNum("fchmod"), 52n) &&
    (
      al_equal(xaBeA64SysNum("fchmodat"), 53n) &&
      (
        al_equal(xaBeA64SysNum("prctl"), 167n) &&
        (
          al_equal(xaBeA64SysNum("accept4"), 242n) &&
          (
            al_equal(xaBeA64SysNum("prlimit64"), 261n) &&
            (
              al_equal(xaBeA64SysNum("seccomp"), 277n) &&
              (al_equal(xaBeA64SysNum("statx"), 291n) && al_equal(xaBeA64SysNum("close_range"), 436n))
            )
          )
        )
      )
    )
  );
  const m4bSrc = "(air-module m4b_a64_mod (attrs privileged)\n              (func m4b_alloca_fn ((n i64)) -> (i64)\n                (attrs (effects read write) (caps))\n                (block entry ((n i64))\n                  (= (buf0 ptr) (l.alloca (i 24)))\n                  (= (buf1 ptr) (l.alloca (i 16)))\n                  (l.store (type i64) buf0 (i 0) n)\n                  (l.store (type i64) buf1 (i 0) (i 9))\n                  (= (v0 i64) (l.load (type i64) buf0 (i 0)))\n                  (= (v1 i64) (l.load (type i64) buf1 (i 0)))\n                  (= (a0 i64) (l.ptr.to.i64 buf0))\n                  (= (a1 i64) (l.ptr.to.i64 buf1))\n                  (= (s0 i64) (l.add v0 v1))\n                  (= (s1 i64) (l.xor a0 a1))\n                  (= (out i64) (l.add s0 s1))\n                  (ret out)))\n              (func m4b_flush_fn ((p i64) (n i64)) -> (i64)\n                (attrs (effects sync) (caps))\n                (block entry ((p i64) (n i64))\n                  (l.icache.flush p n)\n                  (ret n)))\n              (func m4b_sys_fn ((p i64)) -> (i64)\n                (attrs (effects read write trap div sync) (caps io))\n                (block entry ((p i64))\n                  (= (buf ptr) (l.alloca (i 256)))\n                  (= (bi i64) (l.ptr.to.i64 buf))\n                  (= (s0 i64) (l.sys (sym prctl) (i 0) (i 0) (i 0) (i 0) (i 0)))\n                  (= (s1 i64) (l.sys (sym statx) (i -100) p (i 0) (i 0) bi))\n                  (= (s2 i64) (l.sys (sym seccomp) (i 0) (i 0) (i 0)))\n                  (= (r0 i64) (l.add s0 s1))\n                  (= (out i64) (l.add r0 s2))\n                  (ret out))))";
  const m4bPr = xaAirParseStr(m4bSrc);
  const m4bMod = (
    al_truthy(head(m4bPr))
      ? tail(m4bPr)
      : (() => { throw new Error(("m4b a64 parse: " + tail(m4bPr))); })()
  );
  const m4bCr = xaBeA64CompileModOpts(m4bMod, fmap, cmod0, null, true);
  const _m4bChk = (al_truthy(xaAirErrP(m4bCr)) ? (() => { throw new Error(tail(m4bCr)); })() : null);
  const m4bIrs = nth(0n, tail(m4bCr));
  const irAl = nth(0n, m4bIrs);
  const irFl = nth(1n, m4bIrs);
  const irSy = nth(2n, m4bIrs);
  const trIr = xaBeA64TrampolineIr();
  const trStubs = [
    [sym("lbl"), "rt_sigaction_ign_pipe"],
    [sym("ret")],
    [sym("lbl"), "rt_init_main_stk"],
    [sym("ret")],
    [sym("lbl"), "rt_w1s_init_heap"],
    [sym("ret")],
    [sym("lbl"), "rt_intern_buf"],
    [sym("ret")],
    [sym("lbl"), "xa_init_program"],
    [sym("ret")],
    [sym("lbl"), "rt_freeze_const_globals"],
    [sym("ret")],
    [sym("lbl"), "rt_w1s_str_from_cstr"],
    [sym("ret")],
    [sym("lbl"), "rt_b_cons"],
    [sym("ret")],
    [sym("lbl"), "rt_sandbox_worker_main"],
    [sym("ret")],
    [sym("lbl"), "rt_find_export"],
    [sym("ret")],
    [sym("lbl"), "rt_b_string_to_number"],
    [sym("ret")],
    [sym("lbl"), "rt_b_parse_lisp"],
    [sym("ret")],
    [sym("lbl"), "rt_cli_args_list"],
    [sym("ret")],
    [sym("lbl"), "rt_b_car"],
    [sym("ret")],
    [sym("lbl"), "rt_b_cdr"],
    [sym("ret")],
    [sym("lbl"), "rt_b_reverse"],
    [sym("ret")],
    [sym("lbl"), "rt_apply_list"],
    [sym("ret")],
    [sym("lbl"), "rt_b_format_sexp"],
    [sym("ret")],
    [sym("lbl"), "rt_write_cstr"],
    [sym("ret")],
    [sym("lbl"), "rt_gc_run"],
    [sym("ret")],
    [sym("lbl"), "rt_err_notfn"],
    [sym("ret")],
    [sym("lbl"), "rt_err_arity"],
    [sym("ret")],
    [sym("lbl"), "rt_err_arity_clo"],
    [sym("ret")],
    [sym("lbl"), "rt_err_type"],
    [sym("ret")],
    [sym("lbl"), "rt_err_i64_val"],
    [sym("ret")],
    [sym("lbl"), "rt_err_not_vec"],
    [sym("ret")],
    [sym("lbl"), "rt_sb_stack_err"],
    [sym("ret")],
    [sym("lbl"), "rt_err_catch_depth"],
    [sym("ret")],
    [sym("lbl"), "rt_arena_unwind_to"],
    [sym("ret")],
    [sym("lbl"), "rt_arena_unwind_to_depth"],
    [sym("ret")],
    [sym("lbl"), "rt_b_vec"],
    [sym("ret")],
    [sym("lbl"), "rt_fatal_str"],
    [sym("ret")],
    [sym("lbl"), "rt_cli_file_arg"],
    [sym("ret")],
    [sym("lbl"), "rt_cli_aln_file_arg"],
    [sym("ret")],
    [sym("lbl"), "rt_cli_aln_manifest"],
    [sym("ret")],
    [sym("lbl"), "rt_cli_env_telemetry"],
    [sym("ret")],
    [sym("lbl"), "rt_cli_validate_flags"],
    [sym("ret")],
    [sym("lbl"), "rt_cli_run_repl"],
    [sym("ret")],
    [sym("lbl"), "rt_cli_run_comp_daemon"],
    [sym("ret")],
    [sym("lbl"), "rt_cli_emit_result"],
    [sym("ret")],
    [sym("lbl"), "rt_print_profile"],
    [sym("ret")],
    [sym("lbl"), "rt_w2s_jit_cli_exec"],
    [sym("ret")],
    [sym("lbl"), "rt_w2s_jit_cli_cleanup"],
    [sym("ret")]
  ];
  const trElf = xaBeA64EmitElf(xaAppendFast(trIr, trStubs), xaAppendFast(
    xaBeA64RtDataFor(null),
    [
      [sym("lbl"), "xa_exports_table"],
      [sym("u64"), 0n],
      [sym("u64"), 0n],
      [sym("u64"), 0n],
      [sym("lbl"), "xa_prof_table"],
      [sym("u64"), 0n]
    ]
  ), 0n);
  const shkUPr = xaAirParseStr("(air-module shk_u (func f ((a val) (b val)) -> (val) (attrs (effects read write alloc) (caps)) (block entry ((a val) (b val)) (= (p val) (call.rt (sym rt_b_cons) a b)) (ret p))))");
  const shkU = (al_truthy(head(shkUPr)) ? tail(shkUPr) : (() => { throw new Error("shk_u parse"); })());
  const shkRt = xaBeA64ShakeRtFns(shkU, xaAirRtCoreMod("aarch64"), null);
  const shkFns = xaAirModFuncs(shkRt);
  const m4bOk = (
    al_truthy(m4bSysOk)
      ? (
        al_truthy(xaBeA64IrHasOpP(irAl, sym("stp-pre")))
          ? (
            al_truthy(xaBeA64IrHasOpP(irAl, sym("sub-i")))
              ? (
                al_truthy(head(xaBeA64CheckIrOpts(irAl, null, 0n, null)))
                  ? (
                    al_truthy(xaBeA64IrHasOpP(irFl, sym("mrs-ctr-el0")))
                      ? (
                        al_truthy(xaBeA64IrHasOpP(irFl, sym("dc-cvau")))
                          ? (
                            al_truthy(xaBeA64IrHasOpP(irFl, sym("dsb-ish")))
                              ? (
                                al_truthy(xaBeA64IrHasOpP(irFl, sym("ic-ivau")))
                                  ? (
                                    al_truthy(xaBeA64IrHasOpP(irFl, sym("isb")))
                                      ? (
                                        al_truthy(head(xaBeA64CheckIrOpts(irFl, null, 0n, null)))
                                          ? (
                                            al_truthy(xaBeA64IrHasOpP(irSy, sym("svc")))
                                              ? (
                                                al_truthy(head(xaBeA64CheckIrOpts(irSy, null, 0n, null)))
                                                  ? (
                                                    al_truthy(xaBeA64IrHasLblDefP(trIr, "rt_call_clo"))
                                                      ? (
                                                        al_truthy(xaBeA64IrHasLblDefP(trIr, "rt_tail_guard"))
                                                          ? (
                                                            al_truthy(xaBeA64IrHasLblDefP(trIr, "rt_tail_guard_chk"))
                                                              ? (
                                                                al_truthy(xaBeA64IrHasLblDefP(trIr, "rt_call_clo_vec"))
                                                                  ? (
                                                                    al_truthy(xaBeA64IrHasLblDefP(trIr, "rt_clone_thread"))
                                                                      ? (
                                                                        al_truthy(xaBeA64IrHasLblDefP(trIr, "rt_jit_invoke_tramp"))
                                                                          ? (
                                                                            al_truthy(xaBeA64IrHasLblDefP(trIr, "rt_sb_longjmp"))
                                                                              ? (
                                                                                al_truthy(xaBeA64IrHasLblDefP(trIr, "rt_b_xa_try"))
                                                                                  ? (
                                                                                    al_truthy(xaBeA64IrHasLblDefP(trIr, "rt_try_catch"))
                                                                                      ? (
                                                                                        al_truthy(xaBeA64IrHasLblDefP(trIr, "rt_unwind_return"))
                                                                                          ? (
                                                                                            (head(trElf) > 65536n)
                                                                                              ? (
                                                                                                al_truthy(nth(3n, xaBeA64RtAbi("rt_b_i64_vec_ref")))
                                                                                                  ? (
                                                                                                    al_equal(nth(1n, xaBeA64RtAbi("rt_call_clo_vec")), 2n)
                                                                                                      ? (
                                                                                                        al_equal(nth(1n, xaBeA64RtAbi("rt_clone_thread")), 4n)
                                                                                                          ? (
                                                                                                            al_equal(nth(1n, xaBeA64RtAbi("rt_jit_invoke_tramp")), 7n)
                                                                                                              ? (
                                                                                                                al_equal(nth(1n, xaBeA64RtAbi("rt_sb_longjmp")), 1n)
                                                                                                                  ? (
                                                                                                                    (!(xaAirRtFindFn(shkFns, "rt_b_cons") === null))
                                                                                                                      ? (
                                                                                                                        (!(xaAirRtFindFn(shkFns, "rt_gc_run") === null))
                                                                                                                          ? (
                                                                                                                            (xaAirRtFindFn(shkFns, "rt_b_reverse") === null)
                                                                                                                              ? (
                                                                                                                                al_truthy(xaBeA64IrHasExactOpP(trIr, [sym("movz"), 17n, 65520n, 0n]))
                                                                                                                                  ? (
                                                                                                                                    al_truthy(xaBeA64IrHasExactOpP(trIr, [sym("movk"), 17n, 253n, 1n]))
                                                                                                                                      ? (
                                                                                                                                        al_truthy(xaBeA64IrHasExactOpP(trIr, [sym("str-x"), 17n, 16n, 4040n]))
                                                                                                                                          ? (
                                                                                                                                            al_truthy(xaBeA64IrHasExactOpP(trIr, [sym("mov-rr"), 17n, 31n]))
                                                                                                                                              ? (
                                                                                                                                                al_truthy(xaBeA64IrHasExactOpP(trIr, [sym("cmp-r"), 16n, 17n]))
                                                                                                                                                  ? (
                                                                                                                                                    (!(al_truthy(xaBeA64IrHasExactOpP(trIr, [sym("cmp-r"), 16n, 31n]))))
                                                                                                                                                      ? (
                                                                                                                                                        al_truthy(xaBeA64IrHasLblDefP(trIr, ".La_ccv_nomv"))
                                                                                                                                                          ? (
                                                                                                                                                            al_truthy(xaBeA64IrHasLblDefP(trIr, ".La_ccv_stk_ok"))
                                                                                                                                                              ? (
                                                                                                                                                                al_truthy(xaBeA64IrHasLblDefP(trIr, ".La_cli_chk_raw"))
                                                                                                                                                                  ? (
                                                                                                                                                                    al_truthy(xaBeA64IrHasLblDefP(xaBeA64RtDataFor(null), "rt_opt_sbworker"))
                                                                                                                                                                      ? xaBeA64IrHasExactOpP(tail(xaBeA64InitProgramIr(cmod0, "helper", fmap)), [sym("bcond"), "ne", ".La_skip_top"])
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
  const limOk = (
    al_truthy(xaBeA64MvOffOkP(11n))
      ? (
        (!al_truthy(xaBeA64MvOffOkP(12n)))
          ? (
            al_truthy(xaBeA64FpRetCountOkP(8n))
              ? (
                (!al_truthy(xaBeA64FpRetCountOkP(9n)))
                  ? (
                    al_truthy(xaBeA64ExtraArgSlotOkP(1023n, sym("gpr")))
                      ? (
                        (!(al_truthy(xaBeA64ExtraArgSlotOkP(1024n, sym("gpr")))))
                          ? (
                            al_truthy(xaBeA64ExtraArgSlotOkP(1022n, sym("simd")))
                              ? al_bool((!(al_truthy(xaBeA64ExtraArgSlotOkP(1023n, sym("simd"))))))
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
  const erNojit = xaBeA64ExtraRoots(cmod0, null, null);
  const erJit = xaBeA64ExtraRoots(cmod0, null, true);
  const stubsNj = xaBeA64UnusedJitCliStubs(shkRt);
  const gateOk = (
    (!(al_truthy(xaBeA64InListP("rt_sandbox_worker_main", erNojit))))
      ? (
        (!(al_truthy(xaBeA64InListP("rt_w2s_jit_cli_exec", erNojit))))
          ? (
            (!(al_truthy(xaBeA64InListP("rt_w2s_jit_cli_cleanup", erNojit))))
              ? (
                al_truthy(xaBeA64InListP("rt_cli_file_arg", erNojit))
                  ? (
                    al_truthy(xaBeA64InListP("rt_cli_aln_file_arg", erNojit))
                      ? (
                        al_truthy(xaBeA64InListP("rt_cli_emit_result", erNojit))
                          ? (
                            al_truthy(xaBeA64InListP("rt_b_format_sexp", erNojit))
                              ? (
                                al_truthy(xaBeA64InListP("rt_b_parse_lisp", erNojit))
                                  ? (
                                    al_truthy(xaBeA64InListP("rt_cli_args_list", erNojit))
                                      ? (
                                        al_truthy(xaBeA64InListP("rt_sandbox_worker_main", erJit))
                                          ? (
                                            al_truthy(xaBeA64InListP("rt_w2s_jit_cli_exec", erJit))
                                              ? (
                                                al_truthy(xaBeA64InListP("rt_w2s_jit_cli_cleanup", erJit))
                                                  ? (
                                                    al_truthy(xaBeA64IrHasLblDefP(stubsNj, "rt_sandbox_worker_main"))
                                                      ? (
                                                        al_truthy(xaBeA64IrHasLblDefP(stubsNj, "rt_w2s_jit_cli_exec"))
                                                          ? xaBeA64IrHasLblDefP(stubsNj, "rt_w2s_jit_cli_cleanup")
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
  const rxVm = mapPut(mapPut(mapPut(new Map(), "v", 2n), "i", 1n), "b", 0n);
  const rxLm = mapPut(mapPut(mapPut(new Map(), 2n, "x2"), 1n, "x1"), 0n, "x0");
  const rxL64 = reverse(
    nth(
      0n,
      xaBeA64EmitLoadx(cons(sym("gpr"), 2n), [
        [sym("imm-type"), "i64"],
        [sym("var"), "b"],
        [sym("var"), "i"],
        [sym("imm-i"), 8n],
        [sym("imm-i"), 0n]
      ], "i64", rxLm, rxVm, mfr, new Map(), [null, null, cmod0])
    )
  );
  const rxL32 = reverse(
    nth(
      0n,
      xaBeA64EmitLoadx(cons(sym("gpr"), 2n), [
        [sym("imm-type"), "i32"],
        [sym("var"), "b"],
        [sym("var"), "i"],
        [sym("imm-i"), 4n],
        [sym("imm-i"), 0n]
      ], "i32", rxLm, rxVm, mfr, new Map(), [null, null, cmod0])
    )
  );
  const rxL1 = reverse(
    nth(
      0n,
      xaBeA64EmitLoadx(cons(sym("gpr"), 2n), [
        [sym("imm-type"), "i64"],
        [sym("var"), "b"],
        [sym("var"), "i"],
        [sym("imm-i"), 1n],
        [sym("imm-i"), 0n]
      ], "i64", rxLm, rxVm, mfr, new Map(), [null, null, cmod0])
    )
  );
  const rxLf64 = reverse(
    nth(
      0n,
      xaBeA64EmitLoadx(cons(sym("fpr"), 0n), [
        [sym("imm-type"), "f64"],
        [sym("var"), "b"],
        [sym("var"), "i"],
        [sym("imm-i"), 8n],
        [sym("imm-i"), 0n]
      ], "f64", rxLm, rxVm, mfr, new Map(), [null, null, cmod0])
    )
  );
  const rxS64 = reverse(
    nth(
      0n,
      xaBeA64EmitStorex([
        [sym("imm-type"), "i64"],
        [sym("var"), "b"],
        [sym("var"), "i"],
        [sym("imm-i"), 8n],
        [sym("imm-i"), 0n],
        [sym("var"), "v"]
      ], new Map(), rxLm, rxVm, mfr, new Map(), [null, null, cmod0])
    )
  );
  const rxS32 = reverse(
    nth(
      0n,
      xaBeA64EmitStorex([
        [sym("imm-type"), "i32"],
        [sym("var"), "b"],
        [sym("var"), "i"],
        [sym("imm-i"), 4n],
        [sym("imm-i"), 0n],
        [sym("var"), "v"]
      ], new Map(), rxLm, rxVm, mfr, new Map(), [null, null, cmod0])
    )
  );
  const rxD16 = reverse(
    nth(
      0n,
      xaBeA64EmitLoadx(cons(sym("gpr"), 2n), [
        [sym("imm-type"), "i64"],
        [sym("var"), "b"],
        [sym("var"), "i"],
        [sym("imm-i"), 8n],
        [sym("imm-i"), 16n]
      ], "i64", rxLm, rxVm, mfr, new Map(), [null, null, cmod0])
    )
  );
  const rxSc3 = reverse(
    nth(
      0n,
      xaBeA64EmitLoadx(cons(sym("gpr"), 2n), [
        [sym("imm-type"), "i64"],
        [sym("var"), "b"],
        [sym("var"), "i"],
        [sym("imm-i"), 3n],
        [sym("imm-i"), 0n]
      ], "i64", rxLm, rxVm, mfr, new Map(), [null, null, cmod0])
    )
  );
  const shiftB = [sym("var"), "b"];
  const shiftD = cons(sym("gpr"), 2n);
  const shift5 = [sym("imm-i"), 5n];
  const shiftSt = [null, null, cmod0];
  const shiftOk = (
    al_equal(head(xaBeA64EmitShift("shl", "i64", shiftD, shiftB, shift5, rxLm, rxVm, mfr, new Map(), shiftSt)), [[sym("ubfm"), 2n, 0n, 59n, 58n]]) &&
    (
      al_equal(head(xaBeA64EmitShift("shr", "i64", shiftD, shiftB, shift5, rxLm, rxVm, mfr, new Map(), shiftSt)), [[sym("ubfm"), 2n, 0n, 5n, 63n]]) &&
      (
        al_equal(head(xaBeA64EmitShift("sar", "i64", shiftD, shiftB, shift5, rxLm, rxVm, mfr, new Map(), shiftSt)), [[sym("sbfm"), 2n, 0n, 5n, 63n]]) &&
        (
          al_equal(head(xaBeA64EmitShift("sar", "i8", shiftD, shiftB, shift5, rxLm, rxVm, mfr, new Map(), shiftSt)), [
            [sym("sbfm"), 2n, 2n, 0n, 7n],
            [sym("sbfm"), 2n, 2n, 5n, 63n],
            [sym("sbfm"), 2n, 2n, 0n, 7n],
            [sym("mov-rr"), 2n, 0n]
          ]) &&
          al_equal(head(xaBeA64EmitShift("shl", "i64", shiftD, shiftB, [sym("imm-i"), 64n], rxLm, rxVm, mfr, new Map(), shiftSt)), [[sym("mov-rr"), 2n, 0n]])
        )
      )
    )
  );
  const rxOk = (
    al_equal(xaBeA64InstWord([sym("ldr-rx"), 0n, 1n, 2n, 1n], 0n, new Map()), 4167202848n)
      ? (
        al_equal(xaBeA64InstWord([sym("ldrsw-rx"), 0n, 1n, 2n, 1n], 0n, new Map()), 3097655328n)
          ? (
            al_equal(xaBeA64InstWord([sym("str-rx"), 0n, 1n, 2n, 0n], 0n, new Map()), 4163004448n)
              ? (
                al_truthy(xaBeA64IrHasExactOpP(rxL64, [sym("ldr-rx"), 2n, 0n, 1n, 1n]))
                  ? (
                    (xaListLen(rxL64) === 1n)
                      ? (
                        al_truthy(xaBeA64IrHasExactOpP(rxL32, [sym("ldrsw-rx"), 2n, 0n, 1n, 1n]))
                          ? (
                            (xaBeA64IrCountOpLoop(rxL32, sym("sbfm"), 0n) === 0n)
                              ? (
                                al_truthy(xaBeA64IrHasExactOpP(rxL1, [sym("ldr-rx"), 2n, 0n, 1n, 0n]))
                                  ? (
                                    al_truthy(xaBeA64IrHasExactOpP(rxLf64, [sym("ldr-rd"), 0n, 0n, 1n, 1n]))
                                      ? (
                                        al_truthy(xaBeA64IrHasExactOpP(rxS64, [sym("str-rx"), 2n, 0n, 1n, 1n]))
                                          ? (
                                            (xaListLen(rxS64) === 1n)
                                              ? (
                                                al_truthy(xaBeA64IrHasExactOpP(rxS32, [sym("str-rw"), 2n, 0n, 1n, 1n]))
                                                  ? (
                                                    (xaListLen(rxS32) === 1n)
                                                      ? (
                                                        al_truthy(xaBeA64IrHasExactOpP(rxD16, [sym("add-i"), 16n, 0n, 16n]))
                                                          ? (
                                                            al_truthy(xaBeA64IrHasExactOpP(rxD16, [sym("ldr-rx"), 2n, 16n, 1n, 1n]))
                                                              ? (
                                                                (!(al_truthy(xaBeA64IrHasOpP(rxSc3, sym("ldr-rx")))))
                                                                  ? (
                                                                    al_truthy(head(xaBeA64CheckIrOpts(cons([sym("lbl"), "f"], xaAppendFast(rxL64, [[sym("ret")]])), null, 0n, true)))
                                                                      ? (
                                                                        al_truthy(head(xaBeA64CheckIrOpts(cons([sym("lbl"), "f"], xaAppendFast(rxL32, [[sym("ret")]])), null, 0n, true)))
                                                                          ? head(xaBeA64CheckIrOpts(cons([sym("lbl"), "f"], xaAppendFast(rxS64, [[sym("ret")]])), null, 0n, true))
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
  );
  const cbzLbls = mapPut(new Map(), "t", cons(4194488n, true));
  const wCbz = xaBeA64InstWord([sym("cbz"), 0n, "t"], 4194480n, cbzLbls);
  const wCbnz = xaBeA64InstWord([sym("cbnz"), 1n, "t"], 4194480n, cbzLbls);
  const wCbzFar = xaBeA64CbzFarWords(null, 0n, "t", 4194480n, cbzLbls);
  const badCbz = xaBeA64CheckIrOpts([[sym("lbl"), "f"], [sym("cbz"), 31n, "f"], [sym("ret")]], null, 0n, true);
  const widenCbz = xaBeA64LayoutCodeFixpoint([
    [sym("lbl"), "s"],
    [sym("cbz"), 0n, "far"],
    [sym("zeros"), 1048580n],
    [sym("lbl"), "far"],
    [sym("ret")]
  ], 0n, 0n);
  const rtFullPr = xaAirRtFullModAndLblMap("aarch64");
  const rtShkPr = xaAirRtShakenModAndLblMapOpts("aarch64", shkU, null, null);
  const r3Src = "(air-module r3_test (attrs privileged)\n              (func leaf_ok ((x i64) (y i64) (flag b1)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64) (y i64) (flag b1))\n                  (br flag (bt) (bf)))\n                (block bt ()\n                  (= (z i64) (l.add x y))\n                  (= (c b1) (l.eq z (i 0)))\n                  (br c (bz) (bnz)))\n                (block bf ()\n                  (= (s i64) (l.select flag (i 42) (i 0)))\n                  (ret s))\n                (block bz ()\n                  (ret (i 1)))\n                (block bnz ()\n                  (ret z)))\n              (func leaf_need_frame ((x i64) (y i64)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64) (y i64))\n                  (= ((h i64) (ov b1)) (l.mul.ovf x (i 3)))\n                  (= (c b1) (l.eq h (i 0)))\n                  (br c (bt) (bf)))\n                (block bt ()\n                  (ret (i 7)))\n                (block bf ()\n                  (ret h)))\n              (func leaf_mulh ((x i64) (y i64)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64) (y i64))\n                  (= (h0 i64) (l.mulh x y))\n                  (= (h1 i64) (l.umulh x y))\n                  (= (s i64) (l.add h0 h1))\n                  (ret s)))\n              (func tbz_demo ((x i64) (y i64)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64) (y i64))\n                  (= (m0 i64) (l.and x (i 8)))\n                  (= (c0 b1) (l.ne m0 (i 0)))\n                  (br c0 (bset) (bclr)))\n                (block bset ()\n                  (= (m1 i64) (l.and y (i 16)))\n                  (= (c1 b1) (l.eq m1 (i 0)))\n                  (br c1 (b1set) (b1clr)))\n                (block bclr ()\n                  (ret (i 0)))\n                (block b1set ()\n                  (ret (i 1)))\n                (block b1clr ()\n                  (ret (i 2))))\n              (func mem_ops ((d ptr) (s ptr) (n i64)) -> (i64)\n                (attrs (effects read write) (caps))\n                (block entry ((d ptr) (s ptr) (n i64))\n                  (l.memcpy d s n)\n                  (l.memset d (i 65) n)\n                  (ret n))))";
  const r3Pr = xaAirParseStr(r3Src);
  const r3Mod = (
    al_truthy(head(r3Pr))
      ? tail(r3Pr)
      : (() => { throw new Error(("r3 parse: " + tail(r3Pr))); })()
  );
  const r3Fmap = mapPut(mapPut(mapPut(mapPut(mapPut(new Map(), "mem_ops", ["xfn_mem_ops", "xclo_mem_ops", 3n]), "tbz_demo", ["xfn_tbz_demo", "xclo_tbz_demo", 2n]), "leaf_mulh", ["xfn_leaf_mulh", "xclo_leaf_mulh", 2n]), "leaf_need_frame", ["xfn_leaf_need_frame", "xclo_leaf_need_frame", 2n]), "leaf_ok", ["xfn_leaf_ok", "xclo_leaf_ok", 3n]);
  const r3Cr = xaBeA64CompileModOpts(r3Mod, r3Fmap, cmod0, null, true);
  const _r3Chk = (al_truthy(xaAirErrP(r3Cr)) ? (() => { throw new Error(tail(r3Cr)); })() : null);
  const r3Irs = nth(0n, tail(r3Cr));
  const irLeafOk = nth(0n, r3Irs);
  const irLeafFr = nth(1n, r3Irs);
  const irLeafMulh = nth(2n, r3Irs);
  const irTbz = nth(3n, r3Irs);
  const irMem = nth(4n, r3Irs);
  const lfFn = nth(1n, xaAirModFuncs(r3Mod));
  const lf2p = xaBeA64CompileFnOpts(lfFn, r3Fmap, new Map(), cmod0, null, true);
  const lfId2p = xaCmodXcmid(nth(1n, tail(lf2p)));
  const irHelper = nth(0n, irs);
  const skipForms = [
    [sym("lbl"), "s"],
    [sym("bcond"), "eq", "e"],
    [sym("zeros"), 4096n],
    [sym("lbl"), "e"],
    [sym("ret")]
  ];
  const skipLay = xaBeA64LayoutCodeFixpoint(skipForms, 0n, 0n);
  const wTbz = xaBeA64InstWord([sym("tbz"), 0n, 3n, "t"], 4194480n, cbzLbls);
  const wTbnz = xaBeA64InstWord([sym("tbnz"), 1n, 35n, "t"], 4194480n, cbzLbls);
  const wTbzFar = xaBeA64TbzFarWords(null, 0n, 3n, "t", 4194480n, cbzLbls);
  const badTbz = xaBeA64CheckIrOpts([[sym("lbl"), "f"], [sym("tbz"), 0n, 64n, "f"], [sym("ret")]], null, 0n, true);
  const badNumlbl = xaBeA64CheckIrOpts([[sym("lbl"), "f"], [sym("b"), 999999n], [sym("ret")]], null, 0n, true);
  const widenTbz = xaBeA64LayoutCodeFixpoint([
    [sym("lbl"), "s"],
    [sym("tbz"), 0n, 3n, "far"],
    [sym("zeros"), 32772n],
    [sym("lbl"), "far"],
    [sym("ret")]
  ], 0n, 0n);
  const lblNewR = xaBeA64NewLbl(".Ltst_", [null, null, cmod0]);
  const blkLblR = xaBeA64AllocBlkLbls(0n, 2n, new Map(), cmod0);
  const xaoTbzLoc = xaBeA64EncTextXao([[sym("lbl"), "fn_t"], [sym("lbl"), 12345n], [sym("tbz"), 0n, 3n, 12345n], [sym("ret")]]);
  const xaoTbzExt = xaBeA64EncTextXao([[sym("lbl"), "fn_e"], [sym("tbnz"), 1n, 33n, "ext_tgt"], [sym("ret")]]);
  const mhVm = mapPut(mapPut(mapPut(new Map(), "b", 2n), "a", 1n), "d", 0n);
  const mhLm = mapPut(mapPut(mapPut(new Map(), 2n, [sym("raw-slot"), 2n]), 1n, [sym("raw-slot"), 1n]), 0n, [sym("raw-slot"), 0n]);
  const mhFr = [
    sym("a64-frame"),
    null,
    null,
    0n,
    0n,
    0n,
    0n,
    null,
    null,
    null,
    null,
    mapPut(mapPut(mapPut(new Map(), 2n, -32n), 1n, -24n), 0n, -16n),
    -48n,
    -64n,
    -80n,
    -96n,
    96n,
    new Map(),
    null,
    new Map(),
    null,
    0n,
    0n,
    new Map(),
    null,
    new Map()
  ];
  const mhCtx = [fmap, new Map(), mhLm, mhVm, mhFr, null, new Map(), new Map(), new Map(), null];
  const mhIns = xaAirMkInst([["d", "i64"]], "l.umulh", [[sym("var"), "a"], [sym("var"), "b"]], null, null, null);
  const mhIr = reverse(nth(0n, xaBeA64LowerInst(mhIns, 0n, mfn, mhCtx, [null, null, cmod0])));
  const mirNoHnd = xaBeA64BuildMir(nth(0n, xaAirModFuncs(r3Mod)), xaAirRaTargetA64());
  const mirWHnd = xaBeA64BuildMir(nth(4n, xaAirModFuncs(lmod)), xaAirRaTargetA64());
  const r4Ok = (
    al_eq(nth(2n, skipLay), skipForms)
      ? (
        numberp(head(lblNewR))
          ? (
            numberp(head(blkLblR).get(0n))
              ? (
                numberp(head(blkLblR).get(1n))
                  ? (
                    al_equal(nth(2n, xaoTbzLoc), [cons("fn_t", 0n)])
                      ? (
                        (nth(3n, xaoTbzLoc) === null)
                          ? (
                            al_equal(nth(3n, xaoTbzExt), [["TEXT_REL_A64_JUMP26", 4n, "ext_tgt"]])
                              ? (
                                (head(badTbz) === null)
                                  ? (
                                    (head(badNumlbl) === null)
                                      ? (
                                        (wTbz === 907542592n)
                                          ? (
                                            (wTbnz === 3071803457n)
                                              ? (
                                                (head(wTbzFar) === 924319808n)
                                                  ? (
                                                    (tail(wTbzFar) === 335544321n)
                                                      ? (
                                                        al_truthy(xaBeA64IrHasOpP(nth(2n, widenTbz), sym("tbz-far")))
                                                          ? (
                                                            (!(al_truthy(xaBeA64IrHasOpP(irLeafMulh, sym("stp-pre")))))
                                                              ? (
                                                                al_truthy(xaBeA64IrHasOpP(irLeafMulh, sym("smulh")))
                                                                  ? (
                                                                    al_truthy(xaBeA64IrHasOpP(irLeafMulh, sym("umulh")))
                                                                      ? (
                                                                        (!(al_truthy(xaBeA64IrHasOpP(irLeafMulh, sym("stur-x")))))
                                                                          ? (
                                                                            al_truthy(xaBeA64IrHasExactOpP(mhIr, [sym("ldur-x"), 16n, 29n, -24n]))
                                                                              ? (
                                                                                al_truthy(xaBeA64IrHasExactOpP(mhIr, [sym("ldur-x"), 17n, 29n, -32n]))
                                                                                  ? (
                                                                                    al_truthy(xaBeA64IrHasExactOpP(mhIr, [sym("umulh"), 16n, 16n, 17n]))
                                                                                      ? (
                                                                                        al_truthy(xaBeA64IrHasExactOpP(mhIr, [sym("stur-x"), 16n, 29n, -16n]))
                                                                                          ? (
                                                                                            (xaListLen(mhIr) === 4n)
                                                                                              ? (
                                                                                                (!(al_truthy(xaBeA64IrHasExactOpP(mhIr, [sym("stur-x"), 11n, 29n, -48n]))))
                                                                                                  ? (
                                                                                                    al_truthy(xaBeA64IrHasExactOpP(irLeafOk, [sym("str-x"), 31n, 28n, 224n]))
                                                                                                      ? (
                                                                                                        al_truthy(xaBeA64IrHasExactOpP(irHelper, [sym("str-x"), 16n, 28n, 224n]))
                                                                                                          ? (
                                                                                                            al_truthy(xaBeA64IrHasOpP(irHelper, sym("stp-off")))
                                                                                                              ? (
                                                                                                                al_truthy(xaBeA64IrHasOpP(irHelper, sym("ldp-off")))
                                                                                                                  ? (
                                                                                                                    (!(al_truthy(xaBeA64IrHasOpP(irTbz, sym("and-bm")))))
                                                                                                                      ? (
                                                                                                                        al_truthy(xaBeA64IrHasOpP(irTbz, sym("tbnz")))
                                                                                                                          ? (
                                                                                                                            al_truthy(xaBeA64IrHasOpP(irTbz, sym("tbz")))
                                                                                                                              ? (
                                                                                                                                al_truthy(xaBeA64IrHasExactOpP(trIr, [sym("movz"), 21n, 64n, 1n]))
                                                                                                                                  ? (al_bool((!(nth(0n, mirNoHnd) === null))) && al_bool((!(nth(0n, mirWHnd) === null))))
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
          )
          : null
      )
      : null
  );
  const r3Ok = (
    (wCbz === 3019898944n)
      ? (
        (wCbnz === 3036676161n)
          ? (
            (head(wCbzFar) === 3036676160n)
              ? (
                (tail(wCbzFar) === 335544321n)
                  ? (
                    (head(badCbz) === null)
                      ? (
                        al_truthy(xaBeA64IrHasOpP(nth(2n, widenCbz), sym("cbz-far")))
                          ? (
                            tail(rtFullPr).has("rt_call_clo_vec")
                              ? (
                                (!(xaAirRtFindFn(xaAirModFuncs(head(rtShkPr)), "rt_b_cons") === null))
                                  ? (
                                    tail(rtShkPr).has("rt_gc_entry")
                                      ? (
                                        (!(al_truthy(xaBeA64IrHasOpP(irReg, sym("stp-pre")))))
                                          ? (
                                            (!(al_truthy(xaBeA64IrHasOpP(irLeafOk, sym("stp-pre")))))
                                              ? (
                                                al_truthy(xaBeA64IrHasOpP(irLeafFr, sym("stp-pre")))
                                                  ? (
                                                    (lfId2p === (xaCmodXcmid(cmod0) + 3n))
                                                      ? (
                                                        al_truthy(al_or(xaBeA64IrHasOpP(irLeafOk, sym("cbz")), () => xaBeA64IrHasOpP(irLeafOk, sym("cbnz"))))
                                                          ? (
                                                            al_truthy(xaBeA64IrHasOpP(irArith, sym("csel")))
                                                              ? (
                                                                al_truthy(xaBeA64IrHasOpP(irLeafOk, sym("csel")))
                                                                  ? (
                                                                    al_truthy(xaBeA64IrHasExactOpP(irLeafOk, [sym("csel"), 0n, 16n, 31n, "ne"]))
                                                                      ? (
                                                                        al_truthy(xaBeA64IrHasOpP(irMem, sym("ldr-x")))
                                                                          ? (
                                                                            al_truthy(xaBeA64IrHasOpP(irMem, sym("str-x")))
                                                                              ? (
                                                                                al_truthy(xaBeA64IrHasOpP(irMem, sym("cbz")))
                                                                                  ? (
                                                                                    al_truthy(xaBeA64IrHasOpP(irMem, sym("subs-i")))
                                                                                      ? (
                                                                                        al_truthy(xaBeA64IrHasOpP(irMem, sym("ldr-b")))
                                                                                          ? (
                                                                                            al_truthy(xaBeA64IrHasOpP(irMem, sym("str-b")))
                                                                                              ? (
                                                                                                al_truthy(xaBeA64RtNogcP("rt_b_lt"))
                                                                                                  ? (
                                                                                                    al_truthy(xaBeA64RtNogcP("rt_b_gt"))
                                                                                                      ? (
                                                                                                        al_truthy(xaBeA64RtNogcP("rt_b_le"))
                                                                                                          ? (
                                                                                                            al_truthy(xaBeA64RtNogcP("rt_b_ge"))
                                                                                                              ? (
                                                                                                                al_truthy(xaBeA64RtNogcP("rt_b_num_eq"))
                                                                                                                  ? (
                                                                                                                    al_truthy(xaBeA64RtNogcP("rt_b_nth"))
                                                                                                                      ? (
                                                                                                                        al_truthy(xaBeA64RtNogcP("rt_f64_both"))
                                                                                                                          ? (
                                                                                                                            al_truthy(xaBeA64RtNogcP("rt_big_cmp_abs"))
                                                                                                                              ? (
                                                                                                                                al_truthy(xaBeA64RtNogcP("rt_el_core"))
                                                                                                                                  ? (
                                                                                                                                    al_truthy(xaBeA64RtNogcP("rt_ryu_ent_mv"))
                                                                                                                                      ? (
                                                                                                                                        al_bool((!al_truthy(xaBeA64RtNogcP("rt_b_int")))) &&
                                                                                                                                        (
                                                                                                                                          al_bool((!al_truthy(xaBeA64RtNogcP("rt_b_f64_to_int")))) &&
                                                                                                                                          (
                                                                                                                                            al_bool((!al_truthy(xaBeA64RtNogcP("rt_b_string_to_number")))) &&
                                                                                                                                            (
                                                                                                                                              al_bool((!al_truthy(xaBeA64RtNogcP("rt_b_string_ref")))) &&
                                                                                                                                              al_bool((!al_truthy(xaBeA64RtNogcP("rt_b_elt"))))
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
  );
  const sbTrIr = xaBeA64TrampSbIr();
  const irClo = nth(4n, irs);
  const abiF64str = xaBeA64RtAbi("rt_f64_to_str_raw");
  const bm0 = xaBeA64EncodeBitmask(6148914691236517205n);
  const immBm0 = reverse(xaBeA64EmitImm64Onto(0n, 6148914691236517205n, null));
  const peepIn = [
    [sym("lbl"), "fn"],
    [sym("mov-rr"), 0n, 0n],
    [sym("add-i"), 1n, 1n, 0n],
    [sym("sub-i"), 2n, 2n, 0n],
    [sym("b"), 10n],
    [sym("lbl"), 10n],
    [sym("stur-x"), 2n, 29n, -16n],
    [sym("ldur-x"), 3n, 29n, -16n],
    [sym("mov-rr"), 3n, 2n],
    [sym("mov-rr"), 2n, 3n],
    [sym("stur-x"), 4n, 29n, -24n],
    [sym("ldur-x"), 4n, 29n, -24n],
    [sym("stur-x"), 31n, 29n, -16n],
    [sym("ldur-x"), 0n, 29n, -16n],
    [sym("ret")]
  ];
  const peepOut = xaBeA64Peephole(peepIn);
  const sd16Ir = reverse(
    nth(
      0n,
      xaBeA64EmitStorex([
        [sym("imm-type"), "i64"],
        [sym("var"), "b"],
        [sym("var"), "i"],
        [sym("imm-i"), 8n],
        [sym("imm-i"), 16n],
        [sym("var"), "v"]
      ], new Map(), rxLm, rxVm, mfr, new Map(), [null, null, cmod0])
    )
  );
  const ovfAddR = xaBeA64EmitAluOvfCore(sym("add-ovf"), cons(sym("gpr"), 0n), null, null, [sym("var"), "b"], [sym("imm-i"), 42n], rxLm, rxVm, mfr, new Map(), [null, null, cmod0]);
  const addcNegR = xaBeA64EmitAluOvfCore(sym("add-c"), cons(sym("gpr"), 0n), null, null, [sym("var"), "b"], [sym("imm-i"), -1n], rxLm, rxVm, mfr, new Map(), [null, null, cmod0]);
  const fmaVm = mapPut(mapPut(mapPut(mapPut(new Map(), "c", 3n), "b", 2n), "a", 1n), "d", 0n);
  const fmaLm = mapPut(mapPut(mapPut(mapPut(new Map(), 3n, [sym("raw-slot"), 0n]), 2n, "d2"), 1n, "d1"), 0n, "d0");
  const fmaIr = reverse(
    nth(
      0n,
      xaBeA64EmitFma(cons(sym("gpr"), -1n), "f64", [sym("var"), "a"], [sym("var"), "b"], [sym("var"), "c"], fmaLm, fmaVm, mfr, new Map(), [null, null, cmod0])
    )
  );
  const r5Src = "(air-module r5_mod (attrs privileged)\n              (func r5_tst ((x i64)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64))\n                  (= (m i64) (l.and x (i 255)))\n                  (= (c b1) (l.eq m (i 0)))\n                  (br c (bz) (bnz)))\n                (block bz () (ret (i 1)))\n                (block bnz () (ret (i 2))))\n              (func r5_mcp24 ((d ptr) (s ptr)) -> (i64)\n                (attrs (effects read write) (caps))\n                (block entry ((d ptr) (s ptr))\n                  (l.memcpy d s (i 24))\n                  (ret (i 24))))\n              (func r5_mcp_big ((d ptr) (s ptr)) -> (i64)\n                (attrs (effects read write) (caps))\n                (block entry ((d ptr) (s ptr))\n                  (l.memcpy d s (i 1152921504606846976))\n                  (ret (i 0))))\n              (func r5_f64str ((f f64)) -> (val)\n                (attrs (effects read write alloc move hp trap div) (caps))\n                (block entry ((f f64))\n                  (= (s val) (call.rt (sym rt_f64_to_str_raw) f))\n                  (ret s)))\n              (func r5_trap_leaf ((x val)) -> (val)\n                (attrs (effects trap noreturn) (caps))\n                (block entry ((x val))\n                  (= (ok b1) (l.eq (i 1) (i 0)))\n                  (br ok (bok) (btp)))\n                (block bok () (ret x))\n                (block btp () (attrs cold) (trap (sym i64) x))))";
  const r5Pr = xaAirParseStr(r5Src);
  const r5Mod = (
    al_truthy(head(r5Pr))
      ? tail(r5Pr)
      : (() => { throw new Error(("r5 parse: " + tail(r5Pr))); })()
  );
  const r5Fmap = mapPut(mapPut(mapPut(mapPut(mapPut(new Map(), "r5_trap_leaf", ["xfn_r5_trap_leaf", "xclo_r5_trap_leaf", 1n]), "r5_f64str", ["xfn_r5_f64str", "xclo_r5_f64str", 1n]), "r5_mcp_big", ["xfn_r5_mcp_big", "xclo_r5_mcp_big", 2n]), "r5_mcp24", ["xfn_r5_mcp24", "xclo_r5_mcp24", 2n]), "r5_tst", ["xfn_r5_tst", "xclo_r5_tst", 1n]);
  const r5Cr = xaBeA64CompileModOpts(r5Mod, r5Fmap, cmod0, null, true);
  const _r5Chk = (al_truthy(xaAirErrP(r5Cr)) ? (() => { throw new Error(tail(r5Cr)); })() : null);
  const r5Irs = nth(0n, tail(r5Cr));
  const irR5Tst = nth(0n, r5Irs);
  const irR5Mcp = nth(1n, r5Irs);
  const irR5McpBig = nth(2n, r5Irs);
  const irR5F64 = nth(3n, r5Irs);
  const irR5Trap = nth(4n, r5Irs);
  const shkF64 = xaBeA64ShakeRtFns(r5Mod, xaAirRtFullMod("aarch64"), null);
  const r1Src = "(air-module a64_r1_fixes\n              (func r1_cret ((a0 val) (a1 val)) -> (val)\n                (attrs (effects read write move hp trap noreturn) (caps))\n                (block entry ((a0 val) (a1 val))\n                  (h.catch-ret a0 a1)))\n              (func r1_udiv8 ((a i8) (b i8)) -> (i8)\n                (attrs (effects trap) (caps))\n                (block entry ((a i8) (b i8))\n                  (= (q i8) (l.udiv a b))\n                  (ret q)))\n              (func r1_urem16 ((a i16) (b i16)) -> (i16)\n                (attrs (effects trap) (caps))\n                (block entry ((a i16) (b i16))\n                  (= (r i16) (l.urem a b))\n                  (ret r)))\n              (func r1_udiv32 ((a i32) (b i32)) -> (i32)\n                (attrs (effects trap) (caps))\n                (block entry ((a i32) (b i32))\n                  (= (q i32) (l.udiv a b))\n                  (ret q))))";
  const r1Pr = xaAirParseStr(r1Src);
  const r1Mod = (
    al_truthy(head(r1Pr))
      ? tail(r1Pr)
      : (() => { throw new Error(("r1 parse: " + tail(r1Pr))); })()
  );
  const r1Fmap = mapPut(mapPut(mapPut(mapPut(new Map(), "r1_udiv32", ["xfn_r1_udiv32", "xclo_r1_udiv32", 2n]), "r1_urem16", ["xfn_r1_urem16", "xclo_r1_urem16", 2n]), "r1_udiv8", ["xfn_r1_udiv8", "xclo_r1_udiv8", 2n]), "r1_cret", ["xfn_r1_cret", "xclo_r1_cret", 2n]);
  const r1Cr = xaBeA64CompileModOpts(r1Mod, r1Fmap, cmod0, null, true);
  const _r1Chk = (al_truthy(xaAirErrP(r1Cr)) ? (() => { throw new Error(tail(r1Cr)); })() : null);
  const r1Irs = nth(0n, tail(r1Cr));
  const irR1Cr = nth(0n, r1Irs);
  const irR1U8 = nth(1n, r1Irs);
  const irR1R16 = nth(2n, r1Irs);
  const irR1U32 = nth(3n, r1Irs);
  const r1AuwIdx = xaBeA64IrIndexExact(irR1Cr, [sym("bl"), "rt_arena_unwind_to"], 0n);
  const r1MvcIdx = xaBeA64IrIndexExact(irR1Cr, [sym("str-x"), 16n, 28n, 216n], 0n);
  const r1MvmIdx = xaBeA64IrIndexExact(irR1Cr, [sym("str-x"), 16n, 28n, 224n], 0n);
  const wbOnlyPr = xaAirParseStr("(air-module wb_only_a64\n                (func wb ((p val) (v val)) -> (val)\n                  (attrs (effects write) (caps))\n                  (block entry ((p val) (v val))\n                    (l.store.wb (type val) p (i 7) v)\n                    (ret p))))");
  const wbOnlyMod = (
    al_truthy(head(wbOnlyPr))
      ? tail(wbOnlyPr)
      : (() => { throw new Error(("wb parse: " + tail(wbOnlyPr))); })()
  );
  const wbOnlyRefs = xaBeA64ShakeScanModFns(xaAirModFuncs(wbOnlyMod), null);
  const r1Ok = (
    (r1AuwIdx >= 0n)
      ? (
        (r1AuwIdx < r1MvcIdx)
          ? (
            (r1AuwIdx < r1MvmIdx)
              ? (
                al_truthy(xaBeA64InListP("rt_rem_slot", wbOnlyRefs))
                  ? (
                    al_bool((xaBeA64IrIndexOp(irR1U8, sym("udiv"), 0n) >= 0n)) &&
                    (
                      al_bool((xaBeA64IrIndexOp(irR1U8, sym("udiv"), 0n) < xaBeA64IrIndexOp(irR1U8, sym("sbfm"), 0n))) &&
                      (
                        al_bool((xaBeA64IrIndexOp(irR1R16, sym("msub"), 0n) >= 0n)) &&
                        (
                          al_bool((xaBeA64IrIndexOp(irR1R16, sym("msub"), 0n) < xaBeA64IrIndexOp(irR1R16, sym("sbfm"), 0n))) &&
                          (
                            al_bool((xaBeA64IrIndexOp(irR1U32, sym("udiv"), 0n) >= 0n)) &&
                            al_bool((xaBeA64IrIndexOp(irR1U32, sym("udiv"), 0n) < xaBeA64IrIndexOp(irR1U32, sym("sbfm"), 0n)))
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
  );
  const btblA64 = xaBeA64X86dataToA64Loop([[0n, "xa_exports_table"], [46n, 0n], [46n, 1112817986n], [46n, 0n]], null);
  const pkSst = xaBeA64StreamAddFnIr([
    [sym("lbl"), "_start"],
    [sym("lbl"), 1n],
    [sym("adr-lbl"), 0n, "msg"],
    [sym("cbz"), 0n, 1n],
    [sym("bcond"), "eq", "ext_miss"],
    [sym("movz"), 8n, 93n, 0n],
    [sym("svc"), 0n]
  ], 0n, xaBeA64StreamNew(0n, null));
  const pkCh0 = xaBeA64StreamFinishChunk(pkSst);
  const pkCh1 = xaBeA64StreamFinishChunk(xaBeA64StreamAddFnIr([[sym("lbl"), "ext_miss"], [sym("ret")]], 0n, xaBeA64StreamNew(0n, null)));
  const pkElf = xaBeA64ParMergePacked([pkCh0, pkCh1], [[sym("lbl"), "msg"], [sym("bytes"), "ok"], [sym("zeros"), 6n]], 0n);
  const r5Ok = (
    al_truthy(xaBeA64PackedFarUnconditionalSelftest())
      ? (
        al_truthy(xaBeA64IrHasExactOpP(sbTrIr, [sym("ldur-x"), 0n, 29n, -240n]))
          ? (
            al_truthy(xaBeA64IrHasExactOpP(sbTrIr, [sym("bl"), "rt_arena_unwind_to_depth"]))
              ? (
                (!(al_truthy(xaBeA64IrHasExactOpP(sbTrIr, [sym("bl"), "rt_arena_unwind_to"]))))
                  ? (
                    al_truthy(xaBeA64InListP("rt_arena_unwind_to_depth", erNojit))
                      ? (
                        al_truthy(xaBeA64IrHasExactOpP(irClo, [sym("blr"), 16n]))
                          ? (
                            al_truthy(xaBeA64IrHasExactOpP(irClo, [sym("bl"), "rt_call_clo"]))
                              ? (
                                al_equal(nth(1n, abiF64str), 1n)
                                  ? (
                                    (nth(2n, abiF64str) === null)
                                      ? (
                                        al_equal(nth(3n, abiF64str), true)
                                          ? (
                                            (!(xaAirRtFindFn(xaAirModFuncs(shkF64), "rt_f64_to_str_raw") === null))
                                              ? (
                                                (!(xaAirRtFindFn(xaAirModFuncs(shkF64), "rt_ryu_format") === null))
                                                  ? (
                                                    al_equal(xaBeA64InstWord([sym("madd"), 0n, 1n, 2n, 3n], 0n, new Map()), 2600602656n)
                                                      ? (
                                                        (!(bm0 === null))
                                                          ? (
                                                            (nth(0n, bm0) === 0n)
                                                              ? (
                                                                (xaListLen(immBm0) === 1n)
                                                                  ? (
                                                                    al_truthy(xaBeA64IrHasOpP(immBm0, sym("orr-bm0")))
                                                                      ? (
                                                                        al_truthy(xaBeA64IrHasExactOpP(peepOut, [sym("mov-rr"), 3n, 2n]))
                                                                          ? (
                                                                            (!(al_truthy(xaBeA64IrHasExactOpP(peepOut, [sym("mov-rr"), 0n, 0n]))))
                                                                              ? (
                                                                                (!(al_truthy(xaBeA64IrHasExactOpP(peepOut, [sym("mov-rr"), 2n, 3n]))))
                                                                                  ? (
                                                                                    (!(al_truthy(xaBeA64IrHasExactOpP(peepOut, [sym("add-i"), 1n, 1n, 0n]))))
                                                                                      ? (
                                                                                        (!(al_truthy(xaBeA64IrHasExactOpP(peepOut, [sym("b"), 10n]))))
                                                                                          ? (
                                                                                            (!(al_truthy(xaBeA64IrHasExactOpP(peepOut, [sym("ldur-x"), 4n, 29n, -24n]))))
                                                                                              ? (
                                                                                                al_truthy(xaBeA64IrHasExactOpP(peepOut, [sym("stur-x"), 31n, 29n, -16n]))
                                                                                                  ? (
                                                                                                    al_truthy(xaBeA64IrHasExactOpP(peepOut, [sym("ldur-x"), 0n, 29n, -16n]))
                                                                                                      ? (
                                                                                                        al_truthy(xaBeA64IrHasExactOpP(sd16Ir, [sym("add-i"), 16n, 0n, 16n]))
                                                                                                          ? (
                                                                                                            al_truthy(xaBeA64IrHasExactOpP(sd16Ir, [sym("str-rx"), 2n, 16n, 1n, 1n]))
                                                                                                              ? (
                                                                                                                al_truthy(xaBeA64IrHasOpP(reverse(nth(0n, tail(ovfAddR))), sym("adds-i")))
                                                                                                                  ? (
                                                                                                                    (!(al_truthy(xaBeA64IrHasOpP(reverse(nth(0n, tail(addcNegR))), sym("subs-i")))))
                                                                                                                      ? (
                                                                                                                        (!(al_truthy(xaBeA64IrHasOpP(fmaIr, sym("stur-d")))))
                                                                                                                          ? (
                                                                                                                            al_truthy(xaBeA64IrHasExactOpP(fmaIr, [sym("fmadd-d"), 30n, 1n, 2n, 30n]))
                                                                                                                              ? (
                                                                                                                                al_truthy(xaBeA64IrHasOpP(irR5Tst, sym("tst-bm")))
                                                                                                                                  ? (
                                                                                                                                    (!(al_truthy(xaBeA64IrHasOpP(irR5Tst, sym("and-bm")))))
                                                                                                                                      ? (
                                                                                                                                        al_truthy(xaBeA64IrHasOpP(irR5Mcp, sym("ldp-off")))
                                                                                                                                          ? (
                                                                                                                                            al_truthy(xaBeA64IrHasOpP(irR5Mcp, sym("stp-off")))
                                                                                                                                              ? (
                                                                                                                                                al_truthy(xaBeA64IrHasOpP(irR5Mcp, sym("ldr-x")))
                                                                                                                                                  ? (
                                                                                                                                                    al_truthy(xaBeA64IrHasOpP(irR5Mcp, sym("str-x")))
                                                                                                                                                      ? (
                                                                                                                                                        (!(al_truthy(xaBeA64IrHasOpP(irR5Mcp, sym("cmp-i")))))
                                                                                                                                                          ? (
                                                                                                                                                            al_truthy(xaBeA64IrHasOpP(irR5McpBig, sym("cmp-i")))
                                                                                                                                                              ? (
                                                                                                                                                                al_truthy(xaBeA64IrHasExactOpP(irR5F64, [sym("bl"), "rt_f64_to_str_raw"]))
                                                                                                                                                                  ? (
                                                                                                                                                                    al_truthy(xaBeA64IrHasExactOpP(irR5Trap, [sym("stp-pre"), 29n, 30n, 31n, -2n]))
                                                                                                                                                                      ? (
                                                                                                                                                                        al_truthy(xaBeA64IrHasExactOpP(irR5Trap, [sym("mov-rr"), 29n, 31n]))
                                                                                                                                                                          ? (
                                                                                                                                                                            al_truthy(xaBeA64IrHasExactOpP(irR5Trap, [sym("bl"), "rt_err_i64_val"]))
                                                                                                                                                                              ? (
                                                                                                                                                                                al_truthy(xaBeA64IrHasExactOpP(irR5Trap, [sym("brk"), 0n]))
                                                                                                                                                                                  ? (
                                                                                                                                                                                    (!(xaAirRtFindFn(xaAirModFuncs(shkF64), "rt_print_backtrace") === null))
                                                                                                                                                                                      ? (
                                                                                                                                                                                        (!(xaAirRtFindFn(xaAirModFuncs(shkF64), "rt_bt_scan_any") === null))
                                                                                                                                                                                          ? (
                                                                                                                                                                                            (!(xaAirRtFindFn(xaAirModFuncs(shkF64), "rt_bt_scan_tbl") === null))
                                                                                                                                                                                              ? (
                                                                                                                                                                                                al_equal(nth(2n, btblA64), [sym("u64"), 1112817986n])
                                                                                                                                                                                                  ? ((head(pkElf) > 65536n) ? r1Ok : null)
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
  );
  const bjPr = xaAirParseStr("(air-module bj_mod (attrs privileged)\n                     (func bj_bug ((a i64) (b i64)) -> (i64)\n                       (attrs (effects div) (caps))\n                       (block entry ((a i64) (b i64))\n                         (= (c b1) (l.lt a b))\n                         (jump (j c)))\n                       (block j ((p b1))\n                         (br p (exit c) (retry)))\n                       (block retry ()\n                         (= (t1 b1) (l.eq a a))\n                         (jump (j t1)))\n                       (block exit ((res b1))\n                         (= (z i64) (l.zext res))\n                         (ret z))))");
  const bjMod = (
    al_truthy(head(bjPr))
      ? tail(bjPr)
      : (() => { throw new Error(("a64 bj parse: " + tail(bjPr))); })()
  );
  const bjFmap = mapPut(new Map(), "bj_bug", ["xfn_bj_bug", "xclo_bj_bug", 2n]);
  const bjCr = xaBeA64CompileModOpts(bjMod, bjFmap, cmod0, null, true);
  const bjIr = (al_truthy(xaAirErrP(bjCr)) ? null : nth(0n, nth(0n, tail(bjCr))));
  const flPeep = xaBeA64Peephole([
    [sym("cmp-i"), 0n, 0n],
    [sym("bcond"), "eq", 10n],
    [sym("mov-rr"), 2n, 3n],
    [sym("csel"), 2n, 1n, 0n, "eq"],
    [sym("lbl"), 10n]
  ]);
  const advOk = (
    (!al_truthy(xaAirErrP(bjCr)))
      ? (
        al_truthy(xaBeA64IrHasOpP(bjIr, sym("cset")))
          ? xaBeA64IrHasExactOpP(flPeep, [sym("cmp-i"), 0n, 0n])
          : null
      )
      : null
  );
  if ((al_truthy(xaBeA64FarUnconditionalSelftest()) &&
    al_truthy(xaBeA64NeonSelftest()) &&
    (head(badChk) === null) &&
    (head(badBig) === null) &&
    (head(badStl) === null) &&
    (head(badOrd) === null) &&
    al_truthy(m4bOk) &&
    al_truthy(limOk) &&
    al_truthy(gateOk) &&
    al_truthy(rxOk) &&
    al_truthy(shiftOk) &&
    al_truthy(r3Ok) &&
    al_truthy(r4Ok) &&
    al_truthy(r5Ok) &&
    al_truthy(advOk))) {
    return true;
  } else {
    throw new Error(("a64 selftest failed: " + formatSexp(
  [
    sym("m4b"),
    m4bOk,
    sym("lim"),
    limOk,
    sym("gate"),
    gateOk,
    sym("rx"),
    rxOk,
    sym("shift"),
    shiftOk,
    sym("r3"),
    r3Ok,
    sym("r4"),
    r4Ok,
    sym("r5"),
    r5Ok,
    sym("wcbz"),
    wCbz,
    sym("wcbnz"),
    wCbnz,
    sym("wcfar"),
    wCbzFar,
    sym("badcbz"),
    head(badCbz),
    sym("widen"),
    xaBeA64IrHasOpP(nth(2n, widenCbz), sym("cbz-far")),
    sym("reg-stp"),
    xaBeA64IrHasOpP(irReg, sym("stp-pre")),
    sym("leaf-stp"),
    xaBeA64IrHasOpP(irLeafOk, sym("stp-pre")),
    sym("lfr-stp"),
    xaBeA64IrHasOpP(irLeafFr, sym("stp-pre")),
    sym("lfid"),
    lfId2p,
    sym("c0id"),
    xaCmodXcmid(cmod0),
    sym("arith-csel"),
    xaBeA64IrHasOpP(irArith, sym("csel")),
    sym("leaf-csel"),
    xaBeA64IrHasOpP(irLeafOk, sym("csel")),
    sym("leaf-ir"),
    irLeafOk,
    sym("mem-ir"),
    irMem,
    sym("w64"),
    xaBeA64InstWord([sym("ldr-rx"), 0n, 1n, 2n, 1n], 0n, new Map()),
    sym("w32"),
    xaBeA64InstWord([sym("ldrsw-rx"), 0n, 1n, 2n, 1n], 0n, new Map()),
    sym("ws64"),
    xaBeA64InstWord([sym("str-rx"), 0n, 1n, 2n, 0n], 0n, new Map()),
    sym("l64"),
    rxL64,
    sym("l32"),
    rxL32,
    sym("l1"),
    rxL1,
    sym("lf64"),
    rxLf64,
    sym("s64"),
    rxS64,
    sym("s32"),
    rxS32,
    sym("d16"),
    rxD16,
    sym("sc3"),
    rxSc3
  ]
)));
  }
}

