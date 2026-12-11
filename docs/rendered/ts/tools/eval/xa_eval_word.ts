// [Alien pure view (ts) | 13 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x: any): string => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_eq = (a: any, b: any): any => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)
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

xaeDefBBytesAt(xaeBBytesU16At, "bytes-u16-at", 2n, bytesU16At);

xaeDefBBytesAt(xaeBBytesU56At, "bytes-u56-at", 7n, bytesU56At);

xaeDefBBytesAt(xaeBBytesU16beAt, "bytes-u16be-at", 2n, bytesU16beAt);

xaeDefBBytesAt(xaeBBytesU32beAt, "bytes-u32be-at", 4n, bytesU32beAt);

xaeDefB(xaeBFxmulhi, "fxmulhi", fxmulhi, idx, idx);

xaeDefB(xaeBStrbufPushU16, "strbuf-push-u16!", strbufPushU16Bang, any, any);

xaeDefB(xaeBStrbufPushU32, "strbuf-push-u32!", strbufPushU32Bang, any, any);

xaeDefB(xaeBStrbufPushU56, "strbuf-push-u56!", strbufPushU56Bang, any, any);

xaeDefB(xaeBStrbufPushU64, "strbuf-push-u64!", strbufPushU64Bang, any, any);

xaeDefB(xaeBStrbufPushF64, "strbuf-push-f64!", strbufPushF64Bang, any, any);

xaeDefB(xaeBStrbufPushF32, "strbuf-push-f32!", strbufPushF32Bang, any, any);

xaeDefBBytesAt(xaeBBytesF64At, "bytes-f64-at", 8n, bytesF64At);

xaeDefBBytesAt(xaeBBytesF32At, "bytes-f32-at", 4n, bytesF32At);

xaeDefBBytesAt(xaeBBytesF64beAt, "bytes-f64be-at", 8n, bytesF64beAt);

xaeDefB(xaeBF64VecMake, "f64-vec-make", f64VecMake, any, any);

xaeDefB(xaeBVecMake, "vec-make", vecMake, any, any);

xaeDefB(xaeBBytesAsciiUpcase, "bytes-ascii-upcase", bytesAsciiUpcase, str);

xaeDefB(xaeBBytesAsciiDowncase, "bytes-ascii-downcase", bytesAsciiDowncase, str);

xaeDefB(xaeBF64ToBits, "f64->bits", f64ToBits, f64);

xaeDefB(xaeBBitsToF64, "bits->f64", bitsToF64, any);

xaeDefB(xaeBI64Popcnt, "i64-popcnt", i64Popcnt, any);

xaeDefB(xaeBI64Ctz, "i64-ctz", i64Ctz, any);

xaeDefB(xaeBI64Clz, "i64-clz", i64Clz, any);

/**
 * XXH32, exact XXH64 or XXH64 low word (`mode` h32, h64 or low) of bytes start..end-1 of a string. The native
 * builtin checks the string, then the three exact integers, then 0 <= start <= end <= (len s), so it raises the
 * compiled-code errors ("Expected string", "Expected integer", "Index out of bounds") in the compiled order.
 */
export function xaeBBytesXxh(args: unknown, name: unknown, mode: unknown): unknown {
  xaeArity4(args, name);
  const s = head(args);
  const a = head(tail(args));
  const b = nth(2n, args);
  const k = nth(3n, args);
  if (al_eq(mode, sym("h32"))) {
    return bytesXxh32(s, a, b, k);
  } else if (al_eq(mode, sym("h64"))) {
    return bytesXxh64(s, a, b, k);
  } else {
    return bytesXxh64Low(s, a, b, k);
  }
}

/** Seeded IEEE 802.3 CRC-32 over a string slice, delegating all checks to the native builtin. */
export function xaeBCrc32IeeeStr(args: unknown, genv: unknown): unknown {
  xaeArity4(args, "crc32-ieee-str");
  return crc32IeeeStr(head(args), head(tail(args)), nth(2n, args), nth(3n, args));
}

/** Seeded IEEE 802.3 CRC-32 over a u8-vec slice, delegating all checks to the native builtin. */
export function xaeBCrc32IeeeU8Vec(args: unknown, genv: unknown): unknown {
  xaeArity4(args, "crc32-ieee-u8-vec");
  return crc32IeeeU8Vec(head(args), head(tail(args)), nth(2n, args), nth(3n, args));
}

/** RFC 1950 Adler-32 update over a string or u8-vec slice, delegating all checks to the native builtin. */
export function xaeBAdler32Update(args: unknown, genv: unknown): unknown {
  xaeArity4(args, "adler32-update");
  return adler32Update(head(args), head(tail(args)), nth(2n, args), nth(3n, args));
}

/** RFC 1950 Adler-32 combine over two canonical checksums and non-negative suffix length. */
export function xaeBAdler32Combine(args: unknown, genv: unknown): unknown {
  xaeArity3(args, "adler32-combine");
  return adler32Combine(head(args), head(tail(args)), nth(2n, args));
}

/** Little-endian unsigned word read on a u8-vec (width 2, 4, or 7) with compiled check order. */
// local
function xaeU8WordAt(args: unknown, name: unknown, width: bigint, op: unknown): unknown {
  xaeArity2(args, name);
  const v = xaeExpectU8vec(head(args), name);
  const off = xaeExpectCidx(head(tail(args)), name);
  const n = al_len(v);
  if (((off < 0n) || (off > n) || (width > (n - off)))) {
    return xaeRaise("Index out of bounds");
  } else {
    return op(v, off);
  }
}

/** Little-endian word write on a u8-vec (width 2, 4, or 7), validating bounds and fixnum val before calling native. */
// local
function xaeU8SetWord(args: unknown, name: unknown, width: bigint, op: unknown): unknown {
  xaeArity3(args, name);
  const v = xaeExpectU8vec(head(args), name);
  const off = xaeExpectCidx(head(tail(args)), name);
  const n = al_len(v);
  if (((off < 0n) || (off > n) || (width > (n - off)))) {
    return xaeRaise("Index out of bounds");
  } else {
    const val = xaeExpectIdx(nth(2n, args), name);
    return op(v, off, val);
  }
}

/** Overlap-safe memmove copy between u8-vecs with compiled check order and persistent evaluator semantics. */
export function xaeBU8VecCopy(args: unknown, genv: unknown): unknown {
  xaeArityExact(args, 5n, "u8-vec-copy");
  const d = xaeExpectU8vec(head(args), "u8-vec-copy");
  const s = xaeExpectU8vec(nth(2n, args), "u8-vec-copy");
  const doff = xaeExpectCidx(nth(1n, args), "u8-vec-copy");
  const soff = xaeExpectCidx(nth(3n, args), "u8-vec-copy");
  const cnt = xaeExpectCidx(nth(4n, args), "u8-vec-copy");
  const dl = al_len(d);
  const sl = al_len(s);
  if (((doff < 0n) ||
    (soff < 0n) ||
    (cnt < 0n) ||
    (doff > dl) ||
    (soff > sl) ||
    (cnt > (dl - doff)) ||
    (cnt > (sl - soff)))) {
    return xaeRaise("Index out of bounds");
  } else {
    return u8VecCopy(d, doff, s, soff, cnt);
  }
}

/** Bulk byte fill on a u8-vec validating receiver, bounds, and fixnum byte before calling native. */
export function xaeBU8VecFill(args: unknown, genv: unknown): unknown {
  xaeArity4(args, "u8-vec-fill");
  const d = xaeExpectU8vec(head(args), "u8-vec-fill");
  const off = xaeExpectCidx(nth(1n, args), "u8-vec-fill");
  const cnt = xaeExpectCidx(nth(2n, args), "u8-vec-fill");
  const dl = al_len(d);
  if (((off < 0n) || (cnt < 0n) || (off > dl) || (cnt > (dl - off)))) {
    return xaeRaise("Index out of bounds");
  } else {
    const b = xaeExpectIdx(nth(3n, args), "u8-vec-fill");
    return u8VecFill(d, off, cnt, b);
  }
}

/** Recursive byte-range comparison helper for xae-b-u8-vec-eq-range. */
export function xaeU8EqRangeLoop(a: unknown, aoff: unknown, b: unknown, boff: unknown, i: unknown, cnt: unknown): unknown {
  if ((i >= cnt)) {
    return true;
  } else if ((!(al_vec_ref(a, (aoff + i)) === al_vec_ref(b, (boff + i))))) {
    return null;
  } else {
    return xaeU8EqRangeLoop(a, aoff, b, boff, (i + 1n), cnt);
  }
}

/** Checked byte-range equality between two u8-vecs validating receivers and bounds. */
export function xaeBU8VecEqRange(args: unknown, genv: unknown): unknown {
  xaeArityExact(args, 5n, "u8-vec-eq-range");
  const a = xaeExpectU8vec(head(args), "u8-vec-eq-range");
  const b = xaeExpectU8vec(nth(2n, args), "u8-vec-eq-range");
  const aoff = xaeExpectCidx(nth(1n, args), "u8-vec-eq-range");
  const boff = xaeExpectCidx(nth(3n, args), "u8-vec-eq-range");
  const cnt = xaeExpectCidx(nth(4n, args), "u8-vec-eq-range");
  const al = al_len(a);
  const bl = al_len(b);
  if (((aoff < 0n) ||
    (boff < 0n) ||
    (cnt < 0n) ||
    (aoff > al) ||
    (boff > bl) ||
    (cnt > (al - aoff)) ||
    (cnt > (bl - boff)))) {
    return xaeRaise("Index out of bounds");
  } else {
    return xaeU8EqRangeLoop(a, aoff, b, boff, 0n, cnt);
  }
}

xaeDefB(xaeBU64, "u64", u64, any);

xaeDefB(xaeBU64ToI64, "u64->i64", u64ToI64, any);

xaeDefB(xaeBU64Not, "u64-not", u64Not, any);

xaeDefB(xaeBU64Bswap, "u64-bswap", u64Bswap, any);

xaeDefB(xaeBU64Add, "u64+", u64Plus, any, any);

xaeDefB(xaeBU64Sub, "u64-", u64_2, any, any);

xaeDefB(xaeBU64Mul, "u64*", u64Star, any, any);

xaeDefB(xaeBU64Mulhi, "u64-mulhi", u64Mulhi, any, any);

xaeDefB(xaeBU64Div, "u64-div", u64Div, any, any);

xaeDefB(xaeBU64Rem, "u64-rem", u64Rem, any, any);

xaeDefB(xaeBU64AddCarry, "u64-add-carry", u64AddCarry, any, any);

xaeDefB(xaeBU64SubBorrow, "u64-sub-borrow", u64SubBorrow, any, any);

xaeDefB(xaeBU64And, "u64-and", u64And, any, any);

xaeDefB(xaeBU64Or, "u64-or", u64Or, any, any);

xaeDefB(xaeBU64Xor, "u64-xor", u64Xor, any, any);

xaeDefB(xaeBU64Shl, "u64-shl", u64Shl, any, any);

xaeDefB(xaeBU64Shr, "u64-shr", u64Shr, any, any);

xaeDefB(xaeBU64Sar, "u64-sar", u64Sar, any, any);

xaeDefB(xaeBU64Rotl, "u64-rotl", u64Rotl, any, any);

xaeDefB(xaeBU64Rotr, "u64-rotr", u64Rotr, any, any);

xaeDefB(xaeBU64Eq, "u64=", u64Eq, any, any);

xaeDefB(xaeBU64Lt, "u64<", u64Lt, any, any);

xaeDefB(xaeBU64Le, "u64<=", u64LtEq, any, any);

xaeDefB(xaeBU64Gt, "u64>", u64Gt, any, any);

xaeDefB(xaeBU64Ge, "u64>=", u64GtEq, any, any);

/** Registers the word builtins in the global binding map built by xae-make-env-ex. */
export function xaeWordRegBuiltins(m: XaeSymMap): XaeSymMap {
  return xaeRegBuiltins(
    m,
    [
      sym("bytes-u16-at"),
      sym("bytes-u56-at"),
      sym("bytes-u16be-at"),
      sym("bytes-u32be-at"),
      sym("fxmulhi"),
      sym("strbuf-push-u16!"),
      sym("strbuf-push-u32!"),
      sym("strbuf-push-u56!"),
      sym("strbuf-push-u64!"),
      sym("bytes-f64-at"),
      sym("bytes-f32-at"),
      sym("bytes-f64be-at"),
      sym("f64-vec-make"),
      sym("vec-make"),
      sym("bytes-ascii-upcase"),
      sym("bytes-ascii-downcase"),
      sym("bytes-xxh32"),
      sym("bytes-xxh64"),
      sym("bytes-xxh64-low"),
      sym("strbuf-push-f64!"),
      sym("strbuf-push-f32!"),
      sym("f64->bits"),
      sym("bits->f64"),
      sym("i64-popcnt"),
      sym("i64-ctz"),
      sym("i64-clz"),
      sym("crc32-ieee-str"),
      sym("crc32-ieee-u8-vec"),
      sym("adler32-update"),
      sym("adler32-combine"),
      sym("u8-vec-u16-at"),
      sym("u8-vec-u32-at"),
      sym("u8-vec-u56-at"),
      sym("u8-vec-set-u16"),
      sym("u8-vec-set-u32"),
      sym("u8-vec-set-u56"),
      sym("u8-vec-copy"),
      sym("u8-vec-fill"),
      sym("u8-vec-eq-range"),
      sym("u64"),
      sym("u64->i64"),
      sym("u64-not"),
      sym("u64-bswap"),
      sym("u64+"),
      sym("u64-"),
      sym("u64*"),
      sym("u64-mulhi"),
      sym("u64-div"),
      sym("u64-rem"),
      sym("u64-add-carry"),
      sym("u64-sub-borrow"),
      sym("u64-and"),
      sym("u64-or"),
      sym("u64-xor"),
      sym("u64-shl"),
      sym("u64-shr"),
      sym("u64-sar"),
      sym("u64-rotl"),
      sym("u64-rotr"),
      sym("u64="),
      sym("u64<"),
      sym("u64<="),
      sym("u64>"),
      sym("u64>=")
    ]
  );
}

/** Last pure dispatch stage: the word builtins, else the unknown-builtin error. */
export function xaeDispatchWord(bname: unknown, argVals: unknown, genv: unknown): unknown {
  switch (bname) {
    case sym("bytes-u16-at"):
    {
      return xaeBBytesU16At(argVals, genv);
    }
    case sym("bytes-u56-at"):
    {
      return xaeBBytesU56At(argVals, genv);
    }
    case sym("bytes-u16be-at"):
    {
      return xaeBBytesU16beAt(argVals, genv);
    }
    case sym("bytes-u32be-at"):
    {
      return xaeBBytesU32beAt(argVals, genv);
    }
    case sym("fxmulhi"):
    {
      return xaeBFxmulhi(argVals, genv);
    }
    case sym("strbuf-push-u16!"):
    {
      return xaeBStrbufPushU16(argVals, genv);
    }
    case sym("strbuf-push-u32!"):
    {
      return xaeBStrbufPushU32(argVals, genv);
    }
    case sym("strbuf-push-u56!"):
    {
      return xaeBStrbufPushU56(argVals, genv);
    }
    case sym("strbuf-push-u64!"):
    {
      return xaeBStrbufPushU64(argVals, genv);
    }
    case sym("bytes-f64-at"):
    {
      return xaeBBytesF64At(argVals, genv);
    }
    case sym("bytes-f32-at"):
    {
      return xaeBBytesF32At(argVals, genv);
    }
    case sym("bytes-f64be-at"):
    {
      return xaeBBytesF64beAt(argVals, genv);
    }
    case sym("f64-vec-make"):
    {
      return xaeBF64VecMake(argVals, genv);
    }
    case sym("vec-make"):
    {
      return xaeBVecMake(argVals, genv);
    }
    case sym("bytes-ascii-upcase"):
    {
      return xaeBBytesAsciiUpcase(argVals, genv);
    }
    case sym("bytes-ascii-downcase"):
    {
      return xaeBBytesAsciiDowncase(argVals, genv);
    }
    case sym("bytes-xxh32"):
    {
      return xaeBBytesXxh(argVals, "bytes-xxh32", sym("h32"));
    }
    case sym("bytes-xxh64"):
    {
      return xaeBBytesXxh(argVals, "bytes-xxh64", sym("h64"));
    }
    case sym("bytes-xxh64-low"):
    {
      return xaeBBytesXxh(argVals, "bytes-xxh64-low", sym("low"));
    }
    case sym("strbuf-push-f64!"):
    {
      return xaeBStrbufPushF64(argVals, genv);
    }
    case sym("strbuf-push-f32!"):
    {
      return xaeBStrbufPushF32(argVals, genv);
    }
    case sym("f64->bits"):
    {
      return xaeBF64ToBits(argVals, genv);
    }
    case sym("bits->f64"):
    {
      return xaeBBitsToF64(argVals, genv);
    }
    case sym("i64-popcnt"):
    {
      return xaeBI64Popcnt(argVals, genv);
    }
    case sym("i64-ctz"):
    {
      return xaeBI64Ctz(argVals, genv);
    }
    case sym("i64-clz"):
    {
      return xaeBI64Clz(argVals, genv);
    }
    case sym("crc32-ieee-str"):
    {
      return xaeBCrc32IeeeStr(argVals, genv);
    }
    case sym("crc32-ieee-u8-vec"):
    {
      return xaeBCrc32IeeeU8Vec(argVals, genv);
    }
    case sym("adler32-update"):
    {
      return xaeBAdler32Update(argVals, genv);
    }
    case sym("adler32-combine"):
    {
      return xaeBAdler32Combine(argVals, genv);
    }
    case sym("u8-vec-u16-at"):
    {
      return xaeU8WordAt(argVals, "u8-vec-u16-at", 2n, u8VecU16At);
    }
    case sym("u8-vec-u32-at"):
    {
      return xaeU8WordAt(argVals, "u8-vec-u32-at", 4n, u8VecU32At);
    }
    case sym("u8-vec-u56-at"):
    {
      return xaeU8WordAt(argVals, "u8-vec-u56-at", 7n, u8VecU56At);
    }
    case sym("u8-vec-set-u16"):
    {
      return xaeU8SetWord(argVals, "u8-vec-set-u16", 2n, u8VecSetU16);
    }
    case sym("u8-vec-set-u32"):
    {
      return xaeU8SetWord(argVals, "u8-vec-set-u32", 4n, u8VecSetU32);
    }
    case sym("u8-vec-set-u56"):
    {
      return xaeU8SetWord(argVals, "u8-vec-set-u56", 7n, u8VecSetU56);
    }
    case sym("u8-vec-copy"):
    {
      return xaeBU8VecCopy(argVals, genv);
    }
    case sym("u8-vec-fill"):
    {
      return xaeBU8VecFill(argVals, genv);
    }
    case sym("u8-vec-eq-range"):
    {
      return xaeBU8VecEqRange(argVals, genv);
    }
    case sym("u64"):
    {
      return xaeBU64(argVals, genv);
    }
    case sym("u64->i64"):
    {
      return xaeBU64ToI64(argVals, genv);
    }
    case sym("u64-not"):
    {
      return xaeBU64Not(argVals, genv);
    }
    case sym("u64-bswap"):
    {
      return xaeBU64Bswap(argVals, genv);
    }
    case sym("u64+"):
    {
      return xaeBU64Add(argVals, genv);
    }
    case sym("u64-"):
    {
      return xaeBU64Sub(argVals, genv);
    }
    case sym("u64*"):
    {
      return xaeBU64Mul(argVals, genv);
    }
    case sym("u64-mulhi"):
    {
      return xaeBU64Mulhi(argVals, genv);
    }
    case sym("u64-div"):
    {
      return xaeBU64Div(argVals, genv);
    }
    case sym("u64-rem"):
    {
      return xaeBU64Rem(argVals, genv);
    }
    case sym("u64-add-carry"):
    {
      return xaeBU64AddCarry(argVals, genv);
    }
    case sym("u64-sub-borrow"):
    {
      return xaeBU64SubBorrow(argVals, genv);
    }
    case sym("u64-and"):
    {
      return xaeBU64And(argVals, genv);
    }
    case sym("u64-or"):
    {
      return xaeBU64Or(argVals, genv);
    }
    case sym("u64-xor"):
    {
      return xaeBU64Xor(argVals, genv);
    }
    case sym("u64-shl"):
    {
      return xaeBU64Shl(argVals, genv);
    }
    case sym("u64-shr"):
    {
      return xaeBU64Shr(argVals, genv);
    }
    case sym("u64-sar"):
    {
      return xaeBU64Sar(argVals, genv);
    }
    case sym("u64-rotl"):
    {
      return xaeBU64Rotl(argVals, genv);
    }
    case sym("u64-rotr"):
    {
      return xaeBU64Rotr(argVals, genv);
    }
    case sym("u64="):
    {
      return xaeBU64Eq(argVals, genv);
    }
    case sym("u64<"):
    {
      return xaeBU64Lt(argVals, genv);
    }
    case sym("u64<="):
    {
      return xaeBU64Le(argVals, genv);
    }
    case sym("u64>"):
    {
      return xaeBU64Gt(argVals, genv);
    }
    case sym("u64>="):
    {
      return xaeBU64Ge(argVals, genv);
    }
    default:
    {
      return xaeRaise(("Unknown builtin: " + al_str(bname)));
    }
  }
}

