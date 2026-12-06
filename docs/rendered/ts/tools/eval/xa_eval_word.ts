// [Alien pure view (ts) | 2 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x: any): string => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n

xaeDefBBytesAt(xaeBBytesU16At, "bytes-u16-at", 2n, bytesU16At);

xaeDefBBytesAt(xaeBBytesU56At, "bytes-u56-at", 7n, bytesU56At);

xaeDefBBytesAt(xaeBBytesU16beAt, "bytes-u16be-at", 2n, bytesU16beAt);

xaeDefBBytesAt(xaeBBytesU32beAt, "bytes-u32be-at", 4n, bytesU32beAt);

xaeDefB(xaeBFxmulhi, "fxmulhi", fxmulhi, idx, idx);

xaeDefB(xaeBStrbufPushU16, "strbuf-push-u16!", strbufPushU16Bang, any, any);

xaeDefB(xaeBStrbufPushU32, "strbuf-push-u32!", strbufPushU32Bang, any, any);

xaeDefB(xaeBStrbufPushU56, "strbuf-push-u56!", strbufPushU56Bang, any, any);

xaeDefB(xaeBStrbufPushU64, "strbuf-push-u64!", strbufPushU64Bang, any, any);

xaeDefBBytesAt(xaeBBytesF64At, "bytes-f64-at", 8n, bytesF64At);

xaeDefBBytesAt(xaeBBytesF32At, "bytes-f32-at", 4n, bytesF32At);

xaeDefBBytesAt(xaeBBytesF64beAt, "bytes-f64be-at", 8n, bytesF64beAt);

xaeDefB(xaeBF64VecMake, "f64-vec-make", f64VecMake, any, any);

xaeDefB(xaeBBytesAsciiUpcase, "bytes-ascii-upcase", bytesAsciiUpcase, str);

xaeDefB(xaeBBytesAsciiDowncase, "bytes-ascii-downcase", bytesAsciiDowncase, str);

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
      sym("bytes-ascii-upcase"),
      sym("bytes-ascii-downcase")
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
    case sym("bytes-ascii-upcase"):
    {
      return xaeBBytesAsciiUpcase(argVals, genv);
    }
    case sym("bytes-ascii-downcase"):
    {
      return xaeBBytesAsciiDowncase(argVals, genv);
    }
    default:
    {
      return xaeRaise(("Unknown builtin: " + al_str(bname)));
    }
  }
}

