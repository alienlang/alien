// [Alien pure view (ts) | 7 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x: any): string => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_eq = (a: any, b: any): any => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)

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
      sym("adler32-combine")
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
    default:
    {
      return xaeRaise(("Unknown builtin: " + al_str(bname)));
    }
  }
}

