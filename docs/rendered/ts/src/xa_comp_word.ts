// [Alien pure view (ts) | 34 fns, 0 structs | 0 effectful]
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
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/**
 * Builtin table partition for the word builtins, consulted by xa-builtin-info-b, -fx and -st after their own
 * entries: `(arity direct-rt-label closure-rt-label)`, or nil for any other name.
 */
export function xaWordBuiltinInfo(name: unknown): unknown {
  if (al_equal(name, "bytes-u16-at")) {
    return [2n, "rt_b_bytes_u16_at", "rt_clo_bytes_u16_at"];
  } else if (al_equal(name, "bytes-u56-at")) {
    return [2n, "rt_b_bytes_u56_at", "rt_clo_bytes_u56_at"];
  } else if (al_equal(name, "bytes-u16be-at")) {
    return [2n, "rt_b_bytes_u16be_at", "rt_clo_bytes_u16be_at"];
  } else if (al_equal(name, "bytes-u32be-at")) {
    return [2n, "rt_b_bytes_u32be_at", "rt_clo_bytes_u32be_at"];
  } else if (al_equal(name, "fxmulhi")) {
    return [2n, "rt_b_fxmulhi", "rt_clo_fxmulhi"];
  } else if (al_equal(name, "strbuf-push-u16!")) {
    return [2n, "rt_b_strbuf_push_u16", "rt_clo_strbuf_push_u16"];
  } else if (al_equal(name, "strbuf-push-u32!")) {
    return [2n, "rt_b_strbuf_push_u32", "rt_clo_strbuf_push_u32"];
  } else if (al_equal(name, "strbuf-push-u56!")) {
    return [2n, "rt_b_strbuf_push_u56", "rt_clo_strbuf_push_u56"];
  } else if (al_equal(name, "strbuf-push-u64!")) {
    return [2n, "rt_b_strbuf_push_u64", "rt_clo_strbuf_push_u64"];
  } else if (al_equal(name, "bytes-f64-at")) {
    return [2n, "rt_b_bytes_f64_at", "rt_clo_bytes_f64_at"];
  } else if (al_equal(name, "bytes-f32-at")) {
    return [2n, "rt_b_bytes_f32_at", "rt_clo_bytes_f32_at"];
  } else if (al_equal(name, "bytes-f64be-at")) {
    return [2n, "rt_b_bytes_f64be_at", "rt_clo_bytes_f64be_at"];
  } else if (al_equal(name, "f64-vec-make")) {
    return [2n, "rt_b_f64_vec_make", "rt_clo_f64_vec_make"];
  } else if (al_equal(name, "bytes-ascii-upcase")) {
    return [1n, "rt_b_bytes_ascii_upcase", "rt_clo_bytes_ascii_upcase"];
  } else if (al_equal(name, "bytes-ascii-downcase")) {
    return [1n, "rt_b_bytes_ascii_downcase", "rt_clo_bytes_ascii_downcase"];
  } else {
    return null;
  }
}

/** The strbuf integer appends: two arguments, builder first, returning the builder (an affine update for FBIP). */
export function xaWordPushP(hn: unknown): unknown {
  return xaStrIn(hn, "strbuf-push-u16!", "strbuf-push-u32!", "strbuf-push-u56!", "strbuf-push-u64!");
}

/**
 * Pure two-argument word builtins (the existing `bytes-u32-at` included) that never allocate and always return a
 * fixnum (static type `i64`).
 */
export function xaWordPure2P(hn: unknown): unknown {
  return xaStrIn(
    hn,
    "bytes-u16-at",
    "bytes-u32-at",
    "bytes-u56-at",
    "bytes-u16be-at",
    "bytes-u32be-at",
    "fxmulhi"
  );
}

/** The float string loads: little-endian f64, little-endian f32 widened to f64 and big-endian f64. */
export function xaWordF64loadP(hn: unknown): unknown {
  return xaStrIn(hn, "bytes-f64-at", "bytes-f32-at", "bytes-f64be-at");
}

/** The ASCII case maps, each returning its argument itself when no byte changes. */
export function xaWordCaseP(hn: unknown): unknown {
  return xaStrIn(hn, "bytes-ascii-upcase", "bytes-ascii-downcase");
}

/**
 * Static return type of a wave-2 builtin call (0 when unknown): f64 for the float loads, an f64-vec for
 * f64-vec-make and a string for the ASCII case maps.
 */
export function xaWordRetType(hn: unknown, argc: unknown): unknown {
  if ((al_equal(argc, 2n) && al_truthy(xaWordF64loadP(hn)))) {
    return "f64";
  } else if ((al_equal(argc, 2n) && al_equal(hn, "f64-vec-make"))) {
    return "f64-vec";
  } else if ((al_equal(argc, 1n) && al_truthy(xaWordCaseP(hn)))) {
    return "str";
  } else {
    return 0n;
  }
}

/**
 * Static argument type of a wave-2 builtin call (0 = any): the loads take a string and an integer offset,
 * f64-vec-make an integer count and any number, the ASCII case maps a string.
 */
export function xaWordArgType(hn: unknown, argc: unknown, idx: unknown): unknown {
  if ((al_equal(argc, 2n) && al_truthy(xaWordF64loadP(hn)))) {
    if (al_equal(idx, 0n)) {
      return "str";
    } else {
      return 1n;
    }
  } else if ((al_equal(argc, 2n) && al_equal(hn, "f64-vec-make"))) {
    if (al_equal(idx, 0n)) {
      return 1n;
    } else {
      return 0n;
    }
  } else if ((al_equal(argc, 1n) && al_truthy(xaWordCaseP(hn)))) {
    return "str";
  } else {
    return 0n;
  }
}

/** Runtime labels of the float string loads: each returns a boxed f64 that the inline lowering keeps unboxed. */
export function xaWordRtF64P(rtn: unknown): unknown {
  return xaStrIn(rtn, "rt_b_bytes_f64_at", "rt_b_bytes_f32_at", "rt_b_bytes_f64be_at");
}

/** Proven result kind of a wave-2 runtime label for the AIR-H facts and the H-to-L kind map, or nil. */
export function xaWordRtKind(rtn: unknown): unknown {
  if (al_truthy(xaWordRtF64P(rtn))) {
    return "f64";
  } else if (al_equal(rtn, "rt_b_f64_vec_make")) {
    return "f64-vec";
  } else if (al_truthy(xaStrIn(rtn, "rt_b_bytes_ascii_upcase", "rt_b_bytes_ascii_downcase"))) {
    return "string";
  } else {
    return null;
  }
}

/** Runtime labels of the pure word builtins: they return a fixnum, never allocate and never reach a safepoint. */
export function xaWordRtFixP(rtn: unknown): unknown {
  return xaStrIn(
    rtn,
    "rt_b_bytes_u16_at",
    "rt_b_bytes_u32_at",
    "rt_b_bytes_u56_at",
    "rt_b_bytes_u16be_at",
    "rt_b_bytes_u32be_at",
    "rt_b_fxmulhi"
  );
}

/**
 * Runtime calls the word lowering emits that never allocate or reach a safepoint: the pure word builtins and the
 * in-place writability probe of the inline appends (both backend kits omit their GC frame bookkeeping).
 */
export function xaWordRtNogcP(rtn: unknown): unknown {
  return al_or(xaWordRtFixP(rtn), () => al_equal(rtn, "rt_w1d_strbuf_writable"));
}

/**
 * Runtime labels of the word builtins, their affine appends, the float loads and f64-vec-make, all of fixed
 * arity two (backend ABI descriptors).
 */
export function xaWordRtArity2P(rtn: unknown): unknown {
  return al_or(
    xaWordRtFixP(rtn),
    () => (
      (xaWordPushRtWidth(rtn) > 0n)
        ? true
        : al_or(xaWordRtF64P(rtn), () => al_equal(rtn, "rt_b_f64_vec_make"))
    )
  );
}

/**
 * Runtime labels taking exactly one argument for the backend ABI descriptors: the ASCII case maps and the inline
 * FBIP ownership probes, so call liveness keeps only the first argument register (AArch64 calls the probes;
 * x86-64 expands `rt_w1d_in_nursery` and `rt_w1d_vec_writable` inline).
 */
export function xaWordRtArity1P(rtn: unknown): unknown {
  return xaStrIn(
    rtn,
    "rt_b_bytes_ascii_upcase",
    "rt_b_bytes_ascii_downcase",
    "rt_w1d_strbuf_writable",
    "rt_w1d_vec_writable",
    "rt_w1d_in_nursery"
  );
}

/** Byte width of an append routine (`rt_b_` or `rt_fbip_strbuf_push_uN`), or 0 for any other label. */
export function xaWordPushRtWidth(rtn: unknown): unknown {
  if (al_truthy(xaStrIn(rtn, "rt_b_strbuf_push_u16", "rt_fbip_strbuf_push_u16"))) {
    return 2n;
  } else if (al_truthy(xaStrIn(rtn, "rt_b_strbuf_push_u32", "rt_fbip_strbuf_push_u32"))) {
    return 4n;
  } else if (al_truthy(xaStrIn(rtn, "rt_b_strbuf_push_u56", "rt_fbip_strbuf_push_u56"))) {
    return 7n;
  } else if (al_truthy(xaStrIn(rtn, "rt_b_strbuf_push_u64", "rt_fbip_strbuf_push_u64"))) {
    return 8n;
  } else {
    return 0n;
  }
}

/** Load kind of a string word read routine for xa-air-h2l-emit-str-word, or nil for any other label. */
export function xaWordLoadRtKind(rtn: unknown): unknown {
  if (al_equal(rtn, "rt_b_bytes_u32_at")) {
    return "i32";
  } else if (al_equal(rtn, "rt_b_bytes_u16_at")) {
    return "i16";
  } else if (al_equal(rtn, "rt_b_bytes_u56_at")) {
    return "u56";
  } else if (al_equal(rtn, "rt_b_bytes_u16be_at")) {
    return "be16";
  } else if (al_equal(rtn, "rt_b_bytes_u32be_at")) {
    return "be32";
  } else {
    return null;
  }
}

/**
 * Selects the word builtin `call.rt` sites lowered inline by xa-air-h2l-word-emit: a word load on a proven string,
 * an affine append (`rt_fbip_strbuf_push_uN`) and `fxmulhi`, each with two tagged `val` arguments.
 */
export function xaAirH2lWordP(cname: unknown, args: unknown, origArgs: unknown, ak1: unknown, kmap: unknown, valtbl: unknown, dst: unknown): unknown {
  return (
    (xaListLen(args) === 3n)
      ? (
        al_equal(xaAirVOpType(nth(1n, args), valtbl), "val")
          ? (
            al_equal(xaAirVOpType(nth(2n, args), valtbl), "val")
              ? ((!(xaWordLoadRtKind(cname) === null)) ? xaAirH2lArgKindP(1n, ak1, origArgs, args, kmap, "string") : (al_equal(cname, "rt_b_fxmulhi") ? al_bool((!(dst === null))) : ((xaWordPushRtWidth(cname) > 0n) ? (
                al_truthy(stringEqAt(cname, 0n, "rt_fbip_"))
                  ? (al_bool((!(dst === null))) && al_eq(xaAirVOpTag(nth(1n, args)), sym("var")))
                  : null
              ) : null)))
              : null
          )
          : null
      )
      : null
  );
}

/** Lowers a call accepted by xa-air-h2l-word-p. A constant or proven-fixnum operand drops its tag check. */
export function xaAirH2lWordEmit(cname: unknown, args: unknown, origArgs: unknown, ak1: unknown, ak2: unknown, kmap: unknown, valtbl: unknown, blocks: unknown, dst: unknown, st: unknown): unknown {
  const a1 = nth(1n, args);
  const a2 = nth(2n, args);
  const c2 = xaAirH2lConstFixnum(a2, valtbl, blocks);
  const kf2 = (
    al_equal(ak2, "fix")
      ? true
      : al_or(xaAirH2lOpIsKindP(a2, kmap, "fix"), () => xaAirH2lOpKnownFixP(a2, valtbl, blocks))
  );
  const lk = xaWordLoadRtKind(cname);
  if ((!(lk === null))) {
    const ck = xaAirH2lConstNonnegIdx(a2, null, c2, 268435450n);
    return xaAirH2lEmitStrWord(a1, a2, null, true, kf2, ck, lk, cname, dst, st);
  } else if (al_equal(cname, "rt_b_fxmulhi")) {
    const c1 = xaAirH2lConstFixnum(a1, valtbl, blocks);
    return xaAirH2lWordEmitMulhi(a1, a2, ((!(c1 === null)) ? true : xaAirH2lArgFixP(1n, ak1, origArgs, args, kmap, valtbl, blocks)), ((!(c2 === null)) ? true : kf2), c1, c2, dst, st);
  } else {
    return xaAirH2lWordEmitPush(args, xaWordPushRtWidth(cname), kf2, dst, st);
  }
}

/**
 * `fxmulhi`: the signed high word of the tagged product is floor(a * b / 2^58); doubling it and clearing the low
 * three bits gives the tagged floor(a * b / 2^60), wrapping only for a = b = -2^60. The final `and -8` (not the
 * equal `(H & -4) << 1`) lets alien-ir-verify prove a tagged fixnum live across safepoints. Non-fixnums trap.
 */
export function xaAirH2lWordEmitMulhi(aOp: unknown, bOp: unknown, aFix: unknown, bFix: unknown, aConst: unknown, bConst: unknown, dst: unknown, st: unknown): unknown {
  const gr = xaAirH2lGuardFx2(aOp, bOp, aFix, bFix, aConst, bConst, st);
  const hr = xaAirH2lEmitFresh("i64", "l.mulh", [nth(0n, gr), nth(1n, gr)], nth(2n, gr));
  const sr = xaAirH2lEmitFresh("i64", "l.shl", [[sym("var"), head(hr)], [sym("imm-i"), 1n]], tail(hr));
  const mr = xaAirH2lEmitFresh("i64", "l.and", [[sym("var"), head(sr)], [sym("imm-i"), -8n]], tail(sr));
  return xaAirH2lEmitDst(dst, "val", "l.fix.word", [[sym("var"), head(mr)]], [["tag0", true]], tail(mr));
}

/** Continue in a fresh block when the `b1` comparison `cmp` holds, else branch to `fail`. */
export function xaAirH2lWordGuard(cmp: unknown, args: unknown, fail: unknown, src: unknown, st: unknown): unknown {
  const test = xaAirH2lEmitFresh("b1", cmp, args, st);
  const next = xaAirH2lFreshBlk(tail(test));
  const __th_1 = tail(next);
  const __th_2 = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(test), head(next), null, fail, null, src), __th_1);
  return xaAirH2lOpenBlk(head(next), null, null, __th_2);
}

/**
 * In-place ownership guard of the inline FBIP fast paths for a tagged heap object `v-op` (a string builder; the
 * packed-vector setters emit the same probe): `rt_w1d_vec_writable` on its base address, the nursery or current
 * arena, or old space outside arenas and the sandbox, exactly the test the runtime FBIP routines and
 * `rt_w1d_strbuf_writable` apply, so large builders stay inline (x86-64 expands the probe without a call). Returns
 * the state in the block where `v-op` may be updated in place; a frozen, arena-foreign or sandboxed object
 * branches to `fail`.
 */
export function xaAirH2lWordOwnerGuard(vOp: unknown, fail: unknown, src: unknown, st: unknown): unknown {
  const vw = xaAirH2lEmitFresh("i64", "l.val.bits", [vOp], st);
  const obj = xaAirH2lEmitFresh("i64", "l.sub", [[sym("var"), head(vw)], [sym("imm-i"), 5n]], tail(vw));
  const own = xaAirH2lEmitFresh(
    "i64",
    "call.rt",
    [[sym("imm-sym"), "rt_w1d_vec_writable"], [sym("var"), head(obj)]],
    tail(obj)
  );
  return xaAirH2lWordGuard("l.ne", [[sym("var"), head(own)], [sym("imm-i"), 0n]], fail, src, tail(own));
}

/**
 * Store the low `k` bytes of raw word `raw` at the builder's length `n`: one exact-width store for 2, 4 or 8 bytes,
 * one 8-byte store for 7 (the guard reserved 8 bytes; the extra byte lies past the new length and is never read).
 */
export function xaAirH2lWordPushStore(sbOp: unknown, nOp: unknown, rawOp: unknown, k: unknown, st: unknown): unknown {
  const sty = ((k === 2n) ? "i16" : ((k === 4n) ? "i32" : "i64"));
  const vr = (
    al_equal(sty, "i64")
      ? cons(rawOp, st)
      : (() => {
        const tr = xaAirH2lEmitFresh(sty, "l.trunc", [[sym("imm-type"), sty], rawOp], st);
        return cons([sym("var"), head(tr)], tail(tr));
      })()
  );
  return xaAirH2lEmitFacts(
    null,
    "l.storex",
    [[sym("imm-type"), sty], sbOp, nOp, [sym("imm-i"), 1n], [sym("imm-i"), 19n], head(vr)],
    null,
    null,
    tail(vr)
  );
}

/**
 * Inline an affine strbuf integer append into a writable builder with room for the store (xa-air-h2l-word-owner-guard:
 * the nursery or current arena, or old space outside arenas, so large builders stay inline): length and capacity
 * loads, the store and a length bump. Sandbox mode 2, a non-builder, a frozen or short builder and a non-fixnum
 * value (BigInts included) branch to the cold `rt_fbip_strbuf_push_uN` routine, which owns those cases.
 */
export function xaAirH2lWordEmitPush(args: unknown, k: unknown, kf: unknown, dst: unknown, st: unknown): unknown {
  const sbOp = nth(1n, args);
  const xOp = nth(2n, args);
  const src = xaAirH2lStSrc(st);
  const slow = xaAirH2lFreshBlk(st);
  const fail = head(slow);
  const join = xaAirH2lFreshBlk(tail(slow));
  const sbm = xaAirH2lEmitFresh(
    "i64",
    "l.tc.load",
    [[sym("imm-type"), "i64"], [sym("imm-sym"), "sandbox"]],
    tail(join)
  );
  const s0 = xaAirH2lWordGuard("l.ne", [[sym("var"), head(sbm)], [sym("imm-i"), 2n]], fail, src, tail(sbm));
  const s1 = xaAirH2lEmitSubtagGuard(sbOp, 208n, fail, src, s0);
  const s2 = (al_truthy(kf) ? s1 : xaAirH2lEmitFixGuard(xOp, fail, src, s1));
  const s3 = xaAirH2lWordOwnerGuard(sbOp, fail, src, s2);
  const nr = xaAirH2lEmitFresh("i64", "l.load", [[sym("imm-type"), "i64"], sbOp, [sym("imm-i"), 3n]], s3);
  const capr = xaAirH2lEmitFresh("i64", "l.load", [[sym("imm-type"), "i64"], sbOp, [sym("imm-i"), 11n]], tail(nr));
  const endr = xaAirH2lEmitFresh(
    "i64",
    "l.add",
    [[sym("var"), head(nr)], [sym("imm-i"), ((k === 7n) ? 8n : k)]],
    tail(capr)
  );
  const s4 = xaAirH2lWordGuard("l.ule", [[sym("var"), head(endr)], [sym("var"), head(capr)]], fail, src, tail(endr));
  const xw = xaAirH2lEmitFresh("i64", "l.val.bits", [xOp], s4);
  const raw = xaAirH2lEmitFresh("i64", "l.sar", [[sym("var"), head(xw)], [sym("imm-i"), 3n]], tail(xw));
  const s5 = xaAirH2lWordPushStore(sbOp, [sym("var"), head(nr)], [sym("var"), head(raw)], k, tail(raw));
  const n1 = xaAirH2lEmitFresh("i64", "l.add", [[sym("var"), head(nr)], [sym("imm-i"), k]], s5);
  const s6 = xaAirH2lEmitFacts(
    null,
    "l.store",
    [[sym("imm-type"), "i64"], sbOp, [sym("imm-i"), 3n], [sym("var"), head(n1)]],
    null,
    null,
    tail(n1)
  );
  const s7 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(head(join), [xaAirVOpArg1(sbOp)], src), s6);
  const s8 = xaAirH2lOpenBlk(fail, null, ["cold"], s7);
  const ret = xaAirH2lEmitFresh("val", "call.rt", args, s8);
  const s9 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(head(join), [head(ret)], src), tail(ret));
  return xaAirH2lOpenBlk(head(join), [[dst, "val", null]], null, s9);
}

/** Bytes spanned by a string word load kind (see xa-air-h2l-emit-str-word). */
export function xaAirH2lWordSpan(ty: unknown): unknown {
  if (al_equal(ty, "i8")) {
    return 1n;
  } else if (al_truthy(xaStrIn(ty, "i16", "be16"))) {
    return 2n;
  } else if (al_equal(ty, "u56")) {
    return 7n;
  } else {
    return 4n;
  }
}

/**
 * `(memory-type . payload-displacement)` of a string word load kind. The payload starts at +14 from the tagged
 * pointer; `be16` reads the 32-bit word ending at offset + 2 and `u56` the 64-bit word ending at offset + 7, so
 * neither touches a byte past the string (both stay inside the length word at offset 0).
 */
export function xaAirH2lWordMem(ty: unknown): unknown {
  if (al_equal(ty, "u56")) {
    return cons("i64", 13n);
  } else if (al_equal(ty, "be16")) {
    return cons("i32", 12n);
  } else if (al_equal(ty, "be32")) {
    return cons("i32", 14n);
  } else {
    return cons(ty, 14n);
  }
}

/** Turn the loaded `mty` word `wv` into the zero-extended unsigned value of load kind `ty`: `(var . state)`. */
export function xaAirH2lWordValue(ty: unknown, mty: unknown, wv: unknown, st: unknown): unknown {
  if (al_equal(ty, "u56")) {
    return xaAirH2lEmitFresh("i64", "l.shr", [[sym("var"), wv], [sym("imm-i"), 8n]], st);
  } else if (al_truthy(xaStrIn(ty, "be16", "be32"))) {
    const sw = xaAirH2lEmitFresh(mty, "l.bswap", [[sym("var"), wv]], st);
    const zr = xaAirH2lEmitFresh("i64", "l.zext", [[sym("imm-type"), "i64"], [sym("var"), head(sw)]], tail(sw));
    if (al_equal(ty, "be32")) {
      return zr;
    } else {
      return xaAirH2lEmitFresh("i64", "l.and", [[sym("var"), head(zr)], [sym("imm-i"), 65535n]], tail(zr));
    }
  } else {
    return xaAirH2lEmitFresh("i64", "l.zext", [[sym("imm-type"), "i64"], [sym("var"), wv]], st);
  }
}

/**
 * Emit the string tag and fixnum index checks of a word load (each skipped when proven) and return the state
 * positioned in the block where both passed; a failed check branches to `sblk`.
 */
export function xaAirH2lWordStrGuards(sOp: unknown, idxOp: unknown, knownStr: unknown, idxKnown: unknown, sblk: unknown, src: unknown, st1: unknown): unknown {
  if ((al_truthy(knownStr) && al_truthy(idxKnown))) {
    return st1;
  } else if (al_truthy(knownStr)) {
    const brl = xaAirH2lFreshBlk(st1);
    const lblk = head(brl);
    const wir = xaAirH2lEmitFresh("i64", "l.val.bits", [idxOp], tail(brl));
    const itr = xaAirH2lEmitFresh("i64", "l.and", [[sym("var"), head(wir)], [sym("imm-i"), 7n]], tail(wir));
    const ifr = xaAirH2lEmitFresh("b1", "l.eq", [[sym("var"), head(itr)], [sym("imm-i"), 0n]], tail(itr));
    const s0 = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(ifr), lblk, null, sblk, null, src), tail(ifr));
    return xaAirH2lOpenBlk(lblk, null, null, s0);
  } else {
    const brl = xaAirH2lFreshBlk(st1);
    const lblk = head(brl);
    const wr = xaAirH2lEmitFresh("i64", "l.val.bits", [sOp], tail(brl));
    const tgr = xaAirH2lEmitFresh("i64", "l.and", [[sym("var"), head(wr)], [sym("imm-i"), 7n]], tail(wr));
    const i2r = xaAirH2lEmitFresh("b1", "l.eq", [[sym("var"), head(tgr)], [sym("imm-i"), 2n]], tail(tgr));
    const s0 = (
      al_truthy(idxKnown)
        ? xaAirH2lCloseBlk(xaAirH2lBrTerm(head(i2r), lblk, null, sblk, null, src), tail(i2r))
        : (() => {
          const brix = xaAirH2lFreshBlk(tail(i2r));
          const ixblk = head(brix);
          const s0a = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(i2r), ixblk, null, sblk, null, src), tail(brix));
          const s0b = xaAirH2lOpenBlk(ixblk, null, null, s0a);
          const wir = xaAirH2lEmitFresh("i64", "l.val.bits", [idxOp], s0b);
          const itr = xaAirH2lEmitFresh("i64", "l.and", [[sym("var"), head(wir)], [sym("imm-i"), 7n]], tail(wir));
          const ifr = xaAirH2lEmitFresh("b1", "l.eq", [[sym("var"), head(itr)], [sym("imm-i"), 0n]], tail(itr));
          return xaAirH2lCloseBlk(xaAirH2lBrTerm(head(ifr), lblk, null, sblk, null, src), tail(ifr));
        })()
    );
    return xaAirH2lOpenBlk(lblk, null, null, s0);
  }
}

/**
 * Checked inline string read (`ty` "i8" for `byte`/`char-code-at`, else a word load) into a fixnum `dst`: a bad index
 * reaches the shared `bounds` trap and a failed guard re-runs `rtn`, so the hot path keeps no call and no join.
 */
export function xaAirH2lEmitStrWord(sOp: unknown, idxOp: unknown, isI64Idx: unknown, knownStr: unknown, knownFixIdx: unknown, constK: unknown, ty: unknown, rtn: unknown, dst: unknown, st: unknown): unknown {
  const src = xaAirH2lStSrc(st);
  const hasConstK = al_bool((!(constK === null)));
  const span = xaAirH2lWordSpan(ty);
  const mem = xaAirH2lWordMem(ty);
  const idxKnown = (al_truthy(isI64Idx) ? isI64Idx : (al_truthy(knownFixIdx) ? knownFixIdx : hasConstK));
  const brg = xaAirH2lFreshBlk(st);
  const brt = xaAirH2lEnsureTypeTrapBlk("bounds", src, tail(brg));
  const st4 = xaAirH2lWordStrGuards(sOp, idxOp, knownStr, idxKnown, head(brg), src, tail(brt));
  const uir = xaAirH2lWordRawIdx(idxOp, isI64Idx, constK, st4);
  const lr = xaAirH2lEmitFresh("i64", "l.load", [[sym("imm-type"), "i64"], sOp, [sym("imm-i"), 6n]], tail(uir));
  const cr = xaAirH2lWordBoundsTr(head(uir), head(lr), span, (al_bool((span === 1n)) && al_bool((!al_truthy(hasConstK)))), head(brt), src, tail(lr));
  const st5 = (() => {
    const __th_1 = tail(tail(cr));
    const __th_2 = xaAirH2lFinishLocalTrapBlk("bounds", head(brt), src, __th_1);
    return xaAirH2lWordGuardTrap((al_truthy(knownStr) ? idxKnown : null), head(brg), sOp, idxOp, isI64Idx, rtn, src, __th_2);
  })();
  const st6 = xaAirH2lOpenBlk(head(cr), ((nth(1n, cr) === null) ? null : [[nth(1n, cr), "i64", null]]), null, st5);
  const uiOp = ((nth(1n, cr) === null) ? head(uir) : [sym("var"), nth(1n, cr)]);
  const b8r = (
    al_truthy(hasConstK)
      ? xaAirH2lEmitFresh(
        head(mem),
        "l.load",
        [[sym("imm-type"), head(mem)], sOp, [sym("imm-i"), (tail(mem) + constK)]],
        st6
      )
      : xaAirH2lEmitFresh(
        head(mem),
        "l.loadx",
        [[sym("imm-type"), head(mem)], sOp, uiOp, [sym("imm-i"), 1n], [sym("imm-i"), tail(mem)]],
        st6
      )
  );
  const zr = xaAirH2lWordValue(ty, head(mem), head(b8r), tail(b8r));
  const shr = xaAirH2lEmitFresh("i64", "l.shl", [[sym("var"), head(zr)], [sym("imm-i"), 3n]], tail(zr));
  return xaAirH2lEmitDst(dst, "val", "l.fix.word", [[sym("var"), head(shr)]], [["tag0", true]], tail(shr));
}

/**
 * Check untagged `ui-op` (first byte, then a word's last) against length `n` into a fresh load block, else `tblk`;
 * `rebase` re-enters a negative index plus `n` from a cold block. Returns `(load-blk index-param-or-nil . st)`.
 */
export function xaAirH2lWordBoundsTr(uiOp: unknown, n: unknown, span: unknown, rebase: unknown, tblk: unknown, src: unknown, st: unknown): unknown {
  const brl = xaAirH2lFreshBlk(st);
  const pr = (al_truthy(rebase) ? xaAirH2lFreshVal(tail(brl)) : cons(null, tail(brl)));
  const st1 = ((al_truthy(rebase) && (!(al_eq(xaAirVOpTag(uiOp), sym("var"))))) ? (() => {
    const ar = xaAirH2lEmitFresh("i64", "l.add", [[sym("var"), n], uiOp], tail(pr));
    const c2 = xaAirH2lEmitFresh("b1", "l.ult", [[sym("var"), head(ar)], [sym("var"), n]], tail(ar));
    return xaAirH2lCloseBlk(xaAirH2lBrTerm(head(c2), head(brl), [head(ar)], tblk, null, src), tail(c2));
  })() : (al_truthy(rebase) ? (() => {
    const c1 = xaAirH2lEmitFresh("b1", "l.ult", [uiOp, [sym("var"), n]], tail(pr));
    const brn = xaAirH2lFreshBlk(tail(c1));
    const s0 = (() => {
      const __th_1 = tail(brn);
      const __th_2 = xaAirH2lCloseBlk(
        xaAirH2lBrTerm(head(c1), head(brl), [xaAirVOpArg1(uiOp)], head(brn), null, src),
        __th_1
      );
      return xaAirH2lOpenBlk(head(brn), null, ["cold"], __th_2);
    })();
    const ar = xaAirH2lEmitFresh("i64", "l.add", [uiOp, [sym("var"), n]], s0);
    const c2 = xaAirH2lEmitFresh("b1", "l.ult", [[sym("var"), head(ar)], [sym("var"), n]], tail(ar));
    return xaAirH2lCloseBlk(xaAirH2lBrTerm(head(c2), head(brl), [head(ar)], tblk, null, src), tail(c2));
  })() : (() => {
    const c1 = xaAirH2lEmitFresh("b1", "l.ult", [uiOp, [sym("var"), n]], tail(pr));
    const more = xaAirH2lFreshBlk(tail(c1));
    const c2 = (
      (span === 1n)
        ? cons(head(c1), tail(more))
        : (() => {
          const s0 = (() => {
            const __th_1 = tail(more);
            const __th_2 = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(c1), head(more), null, tblk, null, src), __th_1);
            return xaAirH2lOpenBlk(head(more), null, null, __th_2);
          })();
          const last = xaAirH2lEmitFresh("i64", "l.add", [uiOp, [sym("imm-i"), al_wrap((span - 1n))]], s0);
          return xaAirH2lEmitFresh("b1", "l.ult", [[sym("var"), head(last)], [sym("var"), n]], tail(last));
        })()
    );
    return xaAirH2lCloseBlk(xaAirH2lBrTerm(head(c2), head(brl), null, tblk, null, src), tail(c2));
  })()));
  return cons(head(brl), cons(head(pr), st1));
}

/**
 * Unless `skip`, emit the cold block `gblk` of a failed string or index guard: `rtn` on the original operands (a raw
 * i64 index boxed, saturating) raises the exact error.
 */
export function xaAirH2lWordGuardTrap(skip: unknown, gblk: unknown, sOp: unknown, idxOp: unknown, isI64Idx: unknown, rtn: unknown, src: unknown, st: unknown): unknown {
  if (al_truthy(skip)) {
    return st;
  } else {
    const st1 = xaAirH2lOpenBlk(gblk, null, ["cold"], st);
    const boxr = (al_truthy(isI64Idx) ? xaAirH2lBoxI64Idx(idxOp, st1) : cons(idxOp, st1));
    return xaAirH2lCloseTrapCall(rtn, sOp, head(boxr), src, tail(boxr));
  }
}

/**
 * Raw string index operand of a checked read: the constant offset, the raw i64 index, or the untagged fixnum
 * index, as `(operand . state)`.
 */
export function xaAirH2lWordRawIdx(idxOp: unknown, isI64Idx: unknown, constK: unknown, st: unknown): unknown {
  if ((!(constK === null))) {
    return cons([sym("imm-i"), constK], st);
  } else if (al_truthy(isI64Idx)) {
    return cons(idxOp, st);
  } else {
    const wir = xaAirH2lEmitFresh("i64", "l.val.bits", [idxOp], st);
    const sr = xaAirH2lEmitFresh("i64", "l.sar", [[sym("var"), head(wir)], [sym("imm-i"), 3n]], tail(wir));
    return cons([sym("var"), head(sr)], tail(sr));
  }
}

/**
 * Unsigned bounds check of a span-byte string read at raw index ui-op against the length at +6: the first byte,
 * then (span > 1) the last one, since adding span - 1 to an index below the length cannot wrap. Returns the state
 * opened in `fblk`, where both held; a failure branches to `sblk`.
 */
export function xaAirH2lWordBounds(sOp: unknown, uiOp: unknown, span: unknown, fblk: unknown, sblk: unknown, src: unknown, st: unknown): unknown {
  const lr = xaAirH2lEmitFresh("i64", "l.load", [[sym("imm-type"), "i64"], sOp, [sym("imm-i"), 6n]], st);
  const bndr = (
    (span === 1n)
      ? xaAirH2lEmitFresh("b1", "l.ult", [uiOp, [sym("var"), head(lr)]], tail(lr))
      : (() => {
        const first = xaAirH2lEmitFresh("b1", "l.ult", [uiOp, [sym("var"), head(lr)]], tail(lr));
        const more = xaAirH2lFreshBlk(tail(first));
        const sb = (() => {
          const __th_1 = tail(more);
          const __th_2 = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(first), head(more), null, sblk, null, src), __th_1);
          return xaAirH2lOpenBlk(head(more), null, null, __th_2);
        })();
        const last = xaAirH2lEmitFresh("i64", "l.add", [uiOp, [sym("imm-i"), al_wrap((span - 1n))]], sb);
        return xaAirH2lEmitFresh("b1", "l.ult", [[sym("var"), head(last)], [sym("var"), head(lr)]], tail(last));
      })()
  );
  const __th_1 = tail(bndr);
  const __th_2 = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(bndr), fblk, null, sblk, null, src), __th_1);
  return xaAirH2lOpenBlk(fblk, null, null, __th_2);
}

/**
 * Selects the float string load `call.rt` sites lowered inline by xa-air-h2l-word-emit-f64 (two tagged arguments);
 * the H-to-L box-elision scan uses the same test, since every such site joins an unboxed f64.
 */
export function xaAirH2lWordF64P(cname: unknown, args: unknown, valtbl: unknown): unknown {
  return (
    al_truthy(xaWordRtF64P(cname))
      ? (
        al_bool((xaListLen(args) === 3n)) &&
        (
          al_equal(xaAirVOpType(nth(1n, args), valtbl), "val") &&
          al_equal(xaAirVOpType(nth(2n, args), valtbl), "val")
        )
      )
      : null
  );
}

/**
 * Load the float at raw index ui-op (constant offset ck when known) as `(f64-var . state)`: one unaligned f64 load,
 * an f32 load widened by `l.cvt.f64.f32` (exact), or a byte-swapped i64 bitcast to f64 for the big-endian load.
 */
export function xaAirH2lWordF64Load(cname: unknown, sOp: unknown, uiOp: unknown, ck: unknown, st: unknown): unknown {
  const mty = (al_equal(cname, "rt_b_bytes_f64_at") ? "f64" : (al_equal(cname, "rt_b_bytes_f32_at") ? "f32" : "i64"));
  const lr = (
    (ck === null)
      ? xaAirH2lEmitFresh(
        mty,
        "l.loadx",
        [[sym("imm-type"), mty], sOp, uiOp, [sym("imm-i"), 1n], [sym("imm-i"), 14n]],
        st
      )
      : xaAirH2lEmitFresh(mty, "l.load", [[sym("imm-type"), mty], sOp, [sym("imm-i"), (14n + ck)]], st)
  );
  if (al_equal(mty, "f64")) {
    return lr;
  } else if (al_equal(mty, "f32")) {
    return xaAirH2lEmitFresh("f64", "l.cvt.f64.f32", [[sym("var"), head(lr)]], tail(lr));
  } else {
    const sw = xaAirH2lEmitFresh("i64", "l.bswap", [[sym("var"), head(lr)]], tail(lr));
    return xaAirH2lEmitFresh("f64", "l.bitcast", [[sym("imm-type"), "f64"], [sym("var"), head(sw)]], tail(sw));
  }
}

/**
 * Lowers a float string load inline: string tag and fixnum index guards (each skipped when proven), the unsigned
 * bounds check, one load converted to an unboxed f64 and its box, which an f64 consumer elides. A failed check
 * calls the runtime routine (cold) for the error, whose boxed result the join unboxes.
 */
export function xaAirH2lWordEmitF64(cname: unknown, args: unknown, origArgs: unknown, ak1: unknown, ak2: unknown, kmap: unknown, valtbl: unknown, blocks: unknown, dst: unknown, facts: unknown, attrs: unknown, st: unknown): unknown {
  const sOp = nth(1n, args);
  const idxOp = nth(2n, args);
  const ck = xaAirH2lConstNonnegIdx(idxOp, null, xaAirH2lConstFixnum(idxOp, valtbl, blocks), 268435450n);
  const kf = (
    (!(ck === null))
      ? true
      : (
        al_equal(ak2, "fix")
          ? true
          : al_or(xaAirH2lOpIsKindP(idxOp, kmap, "fix"), () => xaAirH2lOpKnownFixP(idxOp, valtbl, blocks))
      )
  );
  const src = xaAirH2lStSrc(st);
  const brf = xaAirH2lFreshBlk(st);
  const brs = xaAirH2lFreshBlk(tail(brf));
  const sblk = head(brs);
  const brj = xaAirH2lFreshBlk(tail(brs));
  const jblk = head(brj);
  const st4 = xaAirH2lWordStrGuards(sOp, idxOp, xaAirH2lArgKindP(1n, ak1, origArgs, args, kmap, "string"), kf, sblk, src, tail(brj));
  const uir = xaAirH2lWordRawIdx(idxOp, null, ck, st4);
  const st6 = xaAirH2lWordBounds(sOp, head(uir), (al_equal(cname, "rt_b_bytes_f32_at") ? 4n : 8n), head(brf), sblk, src, tail(uir));
  const fr = xaAirH2lWordF64Load(cname, sOp, head(uir), ck, st6);
  const st7 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, [head(fr)], src), tail(fr));
  const st8 = xaAirH2lOpenBlk(sblk, null, ["cold"], st7);
  const svr = xaAirH2lEmitFresh("val", "call.rt", [[sym("imm-sym"), cname], sOp, idxOp], st8);
  const uvr = xaAirH2lEmitFresh(
    "f64",
    "call.rt",
    [[sym("imm-sym"), "rt_f64_unbox"], [sym("var"), head(svr)]],
    tail(svr)
  );
  const st9 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, [head(uvr)], src), tail(uvr));
  const fvr = xaAirH2lFreshVal(st9);
  const st10 = xaAirH2lOpenBlk(jblk, [[head(fvr), "f64", null]], null, tail(fvr));
  return tail(xaAirH2lBoxF64To(head(fvr), dst, facts, attrs, st10));
}

