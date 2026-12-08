// [Alien pure view (ts) | 28 fns, 0 structs | 0 effectful]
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

/** Element kind name string for packed vector kind tag ('f64 'f32 'i64 'i32 'u8). */
export function xaAirH2lTvecKindStr(ek: unknown): unknown {
  if (al_eq(ek, sym("f64"))) {
    return "f64-vec";
  } else if (al_eq(ek, sym("f32"))) {
    return "f32-vec";
  } else if (al_eq(ek, sym("i64"))) {
    return "i64-vec";
  } else if (al_eq(ek, sym("i32"))) {
    return "i32-vec";
  } else if (al_eq(ek, sym("u8"))) {
    return "u8-vec";
  } else {
    return null;
  }
}

/** Packed vector runtime subtag for element kind tag ('f64 'f32 'i64 'i32 'u8). */
export function xaAirH2lTvecSubtag(ek: unknown): unknown {
  if (al_eq(ek, sym("f64"))) {
    return 56n;
  } else if (al_eq(ek, sym("f32"))) {
    return 88n;
  } else if (al_eq(ek, sym("i64"))) {
    return 136n;
  } else if (al_eq(ek, sym("i32"))) {
    return 184n;
  } else if (al_eq(ek, sym("u8"))) {
    return 248n;
  } else {
    return 0n;
  }
}

/** Packed vector element byte stride for element kind tag ('f64 'f32 'i64 'i32 'u8). */
export function xaAirH2lTvecScale(ek: unknown): unknown {
  if ((al_eq(ek, sym("f64")) || al_eq(ek, sym("i64")))) {
    return 8n;
  } else if ((al_eq(ek, sym("f32")) || al_eq(ek, sym("i32")))) {
    return 4n;
  } else {
    return 1n;
  }
}

/** Packed vector raw AIR element type string for element kind tag ('f64 'f32 'i64 'i32 'u8). */
export function xaAirH2lTvecEty(ek: unknown): unknown {
  if (al_eq(ek, sym("f64"))) {
    return "f64";
  } else if (al_eq(ek, sym("f32"))) {
    return "f32";
  } else if (al_eq(ek, sym("i64"))) {
    return "i64";
  } else if (al_eq(ek, sym("i32"))) {
    return "i32";
  } else {
    return "i8";
  }
}

/** True when element kind tag produces a boxed/unboxed f64 result ('f64 or 'f32). */
export function xaAirH2lTvecFloatP(ek: unknown): unknown {
  return (al_eq(ek, sym("f64")) || al_eq(ek, sym("f32")));
}

/** Packed vector kind tag for certified affine FBIP setter routine name, else nil. */
export function xaAirH2lPackedSetKind(cname: unknown): unknown {
  if (al_equal(cname, "rt_fbip_i64_vec_set")) {
    return sym("i64");
  } else if (al_equal(cname, "rt_fbip_f64_vec_set")) {
    return sym("f64");
  } else if (al_equal(cname, "rt_fbip_i32_vec_set")) {
    return sym("i32");
  } else if (al_equal(cname, "rt_fbip_f32_vec_set")) {
    return sym("f32");
  } else if (al_equal(cname, "rt_fbip_u8_vec_set")) {
    return sym("u8");
  } else {
    return null;
  }
}

/** Packed vector kind name for explicit `rt_b_*_vec_len` routine name, else nil. */
export function xaAirH2lTvecLenKind(cname: unknown): unknown {
  if (al_equal(cname, "rt_b_i64_vec_len")) {
    return "i64-vec";
  } else if (al_equal(cname, "rt_b_f64_vec_len")) {
    return "f64-vec";
  } else if (al_equal(cname, "rt_b_i32_vec_len")) {
    return "i32-vec";
  } else if (al_equal(cname, "rt_b_f32_vec_len")) {
    return "f32-vec";
  } else if (al_equal(cname, "rt_b_u8_vec_len")) {
    return "u8-vec";
  } else {
    return null;
  }
}

/**
 * Typed element read lowered by `xa-air-h2l-emit-tvec-ref`: 'f64/'f32/'i64/'i32/'u8 for an explicit
 * typed vector reader or `at` on a vector of known typed-vector kind, else nil.
 */
export function xaAirH2lTvecRefKind(cname: unknown, args: unknown, origArgs: unknown, dsts: unknown, attrs: unknown, kmap: unknown, valtbl: unknown): unknown {
  if ((!((al_equal(cname, "rt_b_at") ||
      al_equal(cname, "rt_b_f64_vec_ref") ||
      al_equal(cname, "rt_b_i64_vec_ref") ||
      al_equal(cname, "rt_b_i32_vec_ref") ||
      al_equal(cname, "rt_b_f32_vec_ref") ||
      al_equal(cname, "rt_b_u8_vec_ref")) &&
    (xaListLen(args) === 3n) &&
    pairp(dsts) &&
    (tail(dsts) === null) &&
    (!(nth(0n, head(dsts)) === null)) &&
    al_eq(xaAirVOpTag(nth(1n, args)), sym("var")) &&
    al_equal(xaAirVOpType(nth(1n, args), valtbl), "val") &&
    al_equal(xaAirVOpType(nth(2n, args), valtbl), "val")))) {
    return null;
  } else if (al_equal(cname, "rt_b_f64_vec_ref")) {
    return sym("f64");
  } else if (al_equal(cname, "rt_b_f32_vec_ref")) {
    return sym("f32");
  } else if (al_equal(cname, "rt_b_i64_vec_ref")) {
    return sym("i64");
  } else if (al_equal(cname, "rt_b_i32_vec_ref")) {
    return sym("i32");
  } else if (al_equal(cname, "rt_b_u8_vec_ref")) {
    return sym("u8");
  } else {
    const ak1h = xaAirVGetAttr(attrs, "k1");
    const ak1 = ((ak1h === null) ? null : tail(ak1h));
    if (al_truthy(xaAirH2lArgKindP(1n, ak1, origArgs, args, kmap, "f64-vec"))) {
      return sym("f64");
    } else if (al_truthy(xaAirH2lArgKindP(1n, ak1, origArgs, args, kmap, "f32-vec"))) {
      return sym("f32");
    } else if (al_truthy(xaAirH2lArgKindP(1n, ak1, origArgs, args, kmap, "i64-vec"))) {
      return sym("i64");
    } else if (al_truthy(xaAirH2lArgKindP(1n, ak1, origArgs, args, kmap, "i32-vec"))) {
      return sym("i32");
    } else if (al_truthy(xaAirH2lArgKindP(1n, ak1, origArgs, args, kmap, "u8-vec"))) {
      return sym("u8");
    } else {
      return null;
    }
  }
}

/**
 * True for 8-byte lanes (f64/i64 and boxed `vec` slots): a tagged fixnum index's raw bits (`i << 3`) are already the
 * lane's byte offset, so the read indexes with scale 1 and needs no untagging `l.sar`.
 */
export function xaAirH2lTvecBitsIdxP(ek: unknown): unknown {
  return al_bool((xaAirH2lTvecScale(ek) === 8n));
}

/**
 * Emit the raw element load (constant offset or indexed SIB) for a packed typed vector read; an 8-byte lane takes
 * `ui-op` as the tagged index bits (byte offset, scale 1), narrower lanes the untagged index.
 */
// local
function xaAirH2lTvecLoadRaw(ek: unknown, xOp: unknown, uiOp: unknown, constK: unknown, st: unknown): unknown {
  const ety = xaAirH2lTvecEty(ek);
  const sc = xaAirH2lTvecScale(ek);
  if ((!(constK === null))) {
    return xaAirH2lEmitFresh(
      ety,
      "l.load",
      [[sym("imm-type"), ety], xOp, [sym("imm-i"), al_wrap((11n + al_wrap((sc * constK))))]],
      st
    );
  } else {
    return xaAirH2lEmitFresh(
      ety,
      "l.loadx",
      [[sym("imm-type"), ety], xOp, uiOp, [sym("imm-i"), ((sc === 8n) ? 1n : sc)], [sym("imm-i"), 11n]],
      st
    );
  }
}

/**
 * Lower an element read of a packed typed vector inline: fixnum index, unsigned bounds check
 * against count at +3, raw element load at +11. Float elements ('f64/'f32) join unboxed into
 * `f64-unbox-map`; narrow integers ('i32/'u8) sign/zero-extend directly to fixnums without an
 * overflow branch.
 */
export function xaAirH2lEmitTvecRef(ek: unknown, rtn: unknown, xOp: unknown, iOp: unknown, known: unknown, constK: unknown, knownFix: unknown, inb: unknown, dst: unknown, facts: unknown, attrs: unknown, st: unknown): unknown {
  if ((al_truthy(inb) && al_truthy(known) && (!(constK === null)) && (!(al_eq(ek, sym("i64")))))) {
    const er = xaAirH2lTvecLoadRaw(ek, xOp, null, constK, st);
    if (al_eq(ek, sym("f64"))) {
      return tail(xaAirH2lBoxF64To(head(er), dst, facts, attrs, tail(er)));
    } else if (al_eq(ek, sym("f32"))) {
      const wr = xaAirH2lEmitFresh("f64", "l.cvt.f64.f32", [[sym("var"), head(er)]], tail(er));
      return tail(xaAirH2lBoxF64To(head(wr), dst, facts, attrs, tail(wr)));
    } else {
      const extop = (al_eq(ek, sym("u8")) ? "l.zext" : "l.sext");
      const xr = xaAirH2lEmitFresh("i64", extop, [[sym("imm-type"), "i64"], [sym("var"), head(er)]], tail(er));
      const sr = xaAirH2lEmitFresh("i64", "l.shl", [[sym("var"), head(xr)], [sym("imm-i"), 3n]], tail(xr));
      return xaAirH2lEmitDst(dst, "val", "l.fix.word", [[sym("var"), head(sr)]], [["tag0", true]], tail(sr));
    }
  } else {
    return xaAirH2lEmitTvecRefChk(ek, rtn, xOp, iOp, known, constK, knownFix, inb, dst, facts, attrs, st);
  }
}

/** Finish the checked element read once the raw lane value `er` has been loaded. */
// local
function xaAirH2lTvecRefFinish(ek: unknown, rtn: unknown, xOp: unknown, iOp: unknown, er: unknown, sblk: unknown, jblk: unknown, src: unknown, dst: unknown, facts: unknown, attrs: unknown, st: unknown): unknown {
  if (al_truthy(xaAirH2lTvecFloatP(ek))) {
    const fr = (
      al_eq(ek, sym("f32"))
        ? xaAirH2lEmitFresh("f64", "l.cvt.f64.f32", [[sym("var"), head(er)]], st)
        : cons(head(er), st)
    );
    const st4 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, [head(fr)], src), tail(fr));
    const st5 = xaAirH2lOpenBlk(sblk, null, ["cold"], st4);
    const svr = xaAirH2lEmitFresh("val", "call.rt", [[sym("imm-sym"), rtn], xOp, iOp], st5);
    const uvr = xaAirH2lEmitFresh(
      "f64",
      "call.rt",
      [[sym("imm-sym"), "rt_f64_unbox"], [sym("var"), head(svr)]],
      tail(svr)
    );
    const st6 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, [head(uvr)], src), tail(uvr));
    const fvr = xaAirH2lFreshVal(st6);
    const st7 = xaAirH2lOpenBlk(jblk, [[head(fvr), "f64", null]], null, tail(fvr));
    return tail(xaAirH2lBoxF64To(head(fvr), dst, facts, attrs, st7));
  } else if ((al_eq(ek, sym("i32")) || al_eq(ek, sym("u8")))) {
    const extop = (al_eq(ek, sym("u8")) ? "l.zext" : "l.sext");
    const xr = xaAirH2lEmitFresh("i64", extop, [[sym("imm-type"), "i64"], [sym("var"), head(er)]], st);
    const sxr = xaAirH2lEmitFresh("i64", "l.shl", [[sym("var"), head(xr)], [sym("imm-i"), 3n]], tail(xr));
    const fwr = xaAirH2lEmitFreshAttrs("val", "l.fix.word", [[sym("var"), head(sxr)]], [["tag0", true]], tail(sxr));
    const st5 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, [head(fwr)], src), tail(fwr));
    const st6 = xaAirH2lOpenBlk(sblk, null, ["cold"], st5);
    const svr = xaAirH2lEmitFresh("val", "call.rt", [[sym("imm-sym"), rtn], xOp, iOp], st6);
    const st7 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, [head(svr)], src), tail(svr));
    return xaAirH2lOpenBlk(jblk, [[dst, "val", null]], null, st7);
  } else {
    const sxv = xaAirH2lFreshVal(st);
    const ovv = xaAirH2lFreshVal(tail(sxv));
    const s1 = xaAirH2lEmit(
      [[head(sxv), "i64"], [head(ovv), "b1"]],
      "l.mul.ovf",
      [[sym("var"), head(er)], [sym("imm-i"), 8n]],
      null,
      tail(ovv)
    );
    const bro = xaAirH2lFreshBlk(s1);
    const st4 = (() => {
      const __th_1 = tail(bro);
      const __th_2 = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(ovv), sblk, null, head(bro), null, src), __th_1);
      return xaAirH2lOpenBlk(head(bro), null, null, __th_2);
    })();
    const fwr = xaAirH2lEmitFreshAttrs("val", "l.fix.word", [[sym("var"), head(sxv)]], [["tag0", true]], st4);
    const st5 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, [head(fwr)], src), tail(fwr));
    const st6 = xaAirH2lOpenBlk(sblk, null, ["cold"], st5);
    const svr = xaAirH2lEmitFresh("val", "call.rt", [[sym("imm-sym"), rtn], xOp, iOp], st6);
    const st7 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, [head(svr)], src), tail(svr));
    return xaAirH2lOpenBlk(jblk, [[dst, "val", null]], null, st7);
  }
}

/**
 * Emit the checked form of a typed element read (`xa-air-h2l-emit-tvec-ref`), skipping the bounds comparison when
 * `inb` proves the constant index in range; a read whose every failing check raises takes the call-free trap form.
 */
export function xaAirH2lEmitTvecRefChk(ek: unknown, rtn: unknown, xOp: unknown, iOp: unknown, known: unknown, constK: unknown, knownFix: unknown, inb: unknown, dst: unknown, facts: unknown, attrs: unknown, st: unknown): unknown {
  if (al_truthy(xaAirH2lTvecTrapP(ek, rtn, known, attrs))) {
    return xaAirH2lEmitTvecRefTrap(ek, rtn, xOp, iOp, known, constK, knownFix, inb, dst, facts, attrs, st);
  } else {
    return xaAirH2lEmitTvecRefJoin(ek, rtn, xOp, iOp, known, constK, knownFix, inb, dst, facts, attrs, st);
  }
}

/**
 * True when every failing check of a typed element read raises (an explicit `rt_b_*_vec_ref`, or `at` on a proven
 * receiver) and no lane needs a returning call: an i64 lane outside the fixnum range boxes through `rtn` unless
 * `fxuse` proves the immediately following instruction is an `h.fx.*` op that traps `int` on any non-fixnum.
 */
// local
function xaAirH2lTvecTrapP(ek: unknown, rtn: unknown, known: unknown, attrs: unknown): unknown {
  return (
    ((!(al_eq(ek, sym("i64")))) || (!(xaAirVGetAttr(attrs, "fxuse") === null)))
      ? (al_truthy(known) ? known : al_bool((!(al_equal(rtn, "rt_b_at")))))
      : null
  );
}

/**
 * Typed element read whose slow path only raises: a bad index reaches the shared `bounds` trap (the readers' own
 * error), a negative one is rebased in a cold block, and a wrong receiver re-runs `rtn` in a never-returning block.
 * An `inb` of `'var` (a variable index the vector shape facts proved within `[0, count)`) drops only the bounds
 * comparison: the receiver and fixnum index checks stay.
 */
export function xaAirH2lEmitTvecRefTrap(ek: unknown, rtn: unknown, xOp: unknown, iOp: unknown, known: unknown, constK: unknown, knownFix: unknown, inb: unknown, dst: unknown, facts: unknown, attrs: unknown, st: unknown): unknown {
  const src = xaAirH2lStSrc(st);
  const brg = xaAirH2lFreshBlk(st);
  const gblk = head(brg);
  const bce = al_or(
    (al_truthy(inb) ? al_bool((!(constK === null))) : null),
    () => (al_eq(inb, sym("var")) ? knownFix : null)
  );
  const brt = (al_truthy(bce) ? cons(null, tail(brg)) : xaAirH2lEnsureTypeTrapBlk("bounds", src, tail(brg)));
  const tblk = head(brt);
  const st1 = (
    al_truthy(known)
      ? tail(brt)
      : xaAirH2lEmitSubtagGuard(xOp, xaAirH2lTvecSubtag(ek), gblk, src, tail(brt))
  );
  const st2 = (
    ((!(constK === null)) || al_truthy(knownFix))
      ? st1
      : xaAirH2lEmitFixGuard(iOp, tblk, src, st1)
  );
  const cr = (((constK === null) && al_eq(inb, sym("var"))) ? xaAirH2lTvecVidxInb(ek, iOp, src, st2) : ((constK === null) ? xaAirH2lTvecVidxChk(ek, xOp, iOp, tblk, src, st2) : ((!al_truthy(inb)) ? xaAirH2lTvecCidxChk(constK, xOp, tblk, src, st2) : (al_truthy(known) ? null : (() => {
    const brl = xaAirH2lFreshBlk(st2);
    return cons(head(brl), cons(null, xaAirH2lCloseBlk(xaAirH2lJumpTerm(head(brl), null, src), tail(brl))));
  })()))));
  const st3 = (
    (cr === null)
      ? st2
      : (() => {
        const s0 = (
          al_truthy(bce)
            ? tail(tail(cr))
            : xaAirH2lFinishLocalTrapBlk("bounds", tblk, src, tail(tail(cr)))
        );
        const s1 = (al_truthy(known) ? s0 : xaAirH2lTvecEmitTrapBlk(gblk, rtn, xOp, iOp, src, s0));
        return xaAirH2lOpenBlk(head(cr), ((nth(1n, cr) === null) ? null : [[nth(1n, cr), "i64", null]]), null, s1);
      })()
  );
  const uiOp = (((!(cr === null)) && (!(nth(1n, cr) === null))) ? [sym("var"), nth(1n, cr)] : null);
  const er = xaAirH2lTvecLoadRaw(ek, xOp, uiOp, constK, st3);
  return xaAirH2lTvecRefFinishTr(ek, er, dst, facts, attrs, tail(er));
}

/**
 * Bounds check of a variable fixnum index: below the count, or negative and rebased by `+ n` in a cold block, it
 * enters the load block, else the `bounds` trap `tblk`. An 8-byte lane compares the tagged bits against `n << 3` and
 * passes them on as the byte offset. Leaves no block open; returns `(load-blk index-param . st)`.
 */
// local
function xaAirH2lTvecVidxChk(ek: unknown, xOp: unknown, iOp: unknown, tblk: unknown, src: unknown, st: unknown): unknown {
  const bitsP = xaAirH2lTvecBitsIdxP(ek);
  const wir = xaAirH2lEmitFresh("i64", "l.val.bits", [iOp], st);
  const sr = (
    al_truthy(bitsP)
      ? wir
      : xaAirH2lEmitFresh("i64", "l.sar", [[sym("var"), head(wir)], [sym("imm-i"), 3n]], tail(wir))
  );
  const lr = xaAirH2lEmitFresh("i64", "l.load", [[sym("imm-type"), "i64"], xOp, [sym("imm-i"), 3n]], tail(sr));
  const l8r = (
    al_truthy(bitsP)
      ? xaAirH2lEmitFresh("i64", "l.shl", [[sym("var"), head(lr)], [sym("imm-i"), 3n]], tail(lr))
      : lr
  );
  const cr = xaAirH2lEmitFresh("b1", "l.ult", [[sym("var"), head(sr)], [sym("var"), head(l8r)]], tail(l8r));
  const brl = xaAirH2lFreshBlk(tail(cr));
  const brn = xaAirH2lFreshBlk(tail(brl));
  const st1 = (() => {
    const __th_1 = tail(brn);
    const __th_2 = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(cr), head(brl), [head(sr)], head(brn), null, src), __th_1);
    return xaAirH2lOpenBlk(head(brn), null, ["cold"], __th_2);
  })();
  const ur = (
    al_truthy(bitsP)
      ? xaAirH2lEmitFresh("i64", "l.sar", [[sym("var"), head(wir)], [sym("imm-i"), 3n]], st1)
      : cons(head(sr), st1)
  );
  const ar = xaAirH2lEmitFresh("i64", "l.add", [[sym("var"), head(ur)], [sym("var"), head(lr)]], tail(ur));
  const c2r = xaAirH2lEmitFresh("b1", "l.ult", [[sym("var"), head(ar)], [sym("var"), head(lr)]], tail(ar));
  const pxr = (
    al_truthy(bitsP)
      ? xaAirH2lEmitFresh("i64", "l.shl", [[sym("var"), head(ar)], [sym("imm-i"), 3n]], tail(c2r))
      : cons(head(ar), tail(c2r))
  );
  const st2 = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(c2r), head(brl), [head(pxr)], tblk, null, src), tail(pxr));
  const pr = xaAirH2lFreshVal(st2);
  return cons(head(brl), cons(head(pr), tail(pr)));
}

/**
 * Variable fixnum index proven within `[0, count)`: enter the load block with no comparison, passing the tagged bits
 * for an 8-byte lane (already the byte offset) or the untagged index otherwise. Leaves no block open; returns
 * `(load-blk index-param . st)` like `xa-air-h2l-tvec-vidx-chk`.
 */
// local
function xaAirH2lTvecVidxInb(ek: unknown, iOp: unknown, src: unknown, st: unknown): unknown {
  const wir = xaAirH2lEmitFresh("i64", "l.val.bits", [iOp], st);
  const sr = (
    al_truthy(xaAirH2lTvecBitsIdxP(ek))
      ? wir
      : xaAirH2lEmitFresh("i64", "l.sar", [[sym("var"), head(wir)], [sym("imm-i"), 3n]], tail(wir))
  );
  const brl = xaAirH2lFreshBlk(tail(sr));
  const st1 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(head(brl), [head(sr)], src), tail(brl));
  const pr = xaAirH2lFreshVal(st1);
  return cons(head(brl), cons(head(pr), tail(pr)));
}

/**
 * Bounds check of a constant non-negative index (past the count it branches to `tblk`). Leaves no block open;
 * returns `(load-blk nil . st)`.
 */
// local
function xaAirH2lTvecCidxChk(constK: unknown, xOp: unknown, tblk: unknown, src: unknown, st: unknown): unknown {
  const lr = xaAirH2lEmitFresh("i64", "l.load", [[sym("imm-type"), "i64"], xOp, [sym("imm-i"), 3n]], st);
  const cr = xaAirH2lEmitFresh("b1", "l.ult", [[sym("imm-i"), constK], [sym("var"), head(lr)]], tail(lr));
  const brl = xaAirH2lFreshBlk(tail(cr));
  return cons(
    head(brl),
    cons(null, xaAirH2lCloseBlk(xaAirH2lBrTerm(head(cr), head(brl), null, tblk, null, src), tail(brl)))
  );
}

/** Cold block `tblk` of a failed receiver guard: `rtn` on the original operands raises the exact type error. */
// local
function xaAirH2lTvecEmitTrapBlk(tblk: unknown, rtn: unknown, xOp: unknown, iOp: unknown, src: unknown, st: unknown): unknown {
  return xaAirH2lCloseTrapCall(rtn, xOp, iOp, src, xaAirH2lOpenBlk(tblk, null, ["cold"], st));
}

/**
 * Close the open cold block with `rtn x i`, a runtime reader call on operands it rejects (it raises and never
 * returns), then `unreachable`. Shared by the typed-vector and string reads.
 */
export function xaAirH2lCloseTrapCall(rtn: unknown, xOp: unknown, iOp: unknown, src: unknown, st: unknown): unknown {
  const cr = xaAirH2lEmitFresh("val", "call.rt", [[sym("imm-sym"), rtn], xOp, iOp], st);
  return xaAirH2lCloseBlk(xaAirMkTerm("unreachable", null, src, null), tail(cr));
}

/**
 * Finish a trap-form read in its load block: floats join the unboxed-f64 map, i32/u8 lanes become `tag0`
 * fixnums directly in `dst`, and fixnum-consumed i64 lanes check 61-bit range with `l.mul.ovf` and trap `int`.
 */
// local
function xaAirH2lTvecRefFinishTr(ek: unknown, er: unknown, dst: unknown, facts: unknown, attrs: unknown, st: unknown): unknown {
  if (al_eq(ek, sym("f64"))) {
    return tail(xaAirH2lBoxF64To(head(er), dst, facts, attrs, st));
  } else if (al_eq(ek, sym("f32"))) {
    const wr = xaAirH2lEmitFresh("f64", "l.cvt.f64.f32", [[sym("var"), head(er)]], st);
    return tail(xaAirH2lBoxF64To(head(wr), dst, facts, attrs, tail(wr)));
  } else if (al_eq(ek, sym("i64"))) {
    const src = xaAirH2lStSrc(st);
    const brt = xaAirH2lEnsureTypeTrapBlk("int", src, st);
    const itblk = head(brt);
    const sxv = xaAirH2lFreshVal(tail(brt));
    const ovv = xaAirH2lFreshVal(tail(sxv));
    const s1 = xaAirH2lEmit(
      [[head(sxv), "i64"], [head(ovv), "b1"]],
      "l.mul.ovf",
      [[sym("var"), head(er)], [sym("imm-i"), 8n]],
      null,
      tail(ovv)
    );
    const bro = xaAirH2lFreshBlk(s1);
    const s2 = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(ovv), itblk, null, head(bro), null, src), tail(bro));
    const s3 = xaAirH2lFinishLocalTrapBlk("int", itblk, src, s2);
    const s4 = xaAirH2lOpenBlk(head(bro), null, null, s3);
    const s5 = xaAirH2lEmitDst(dst, "val", "l.fix.word", [[sym("var"), head(sxv)]], [["tag0", true]], s4);
    return xaAirH2lStSetKinds(s5, xaSbPut(dst, "fix", xaAirH2lStKmap(s5)), xaAirH2lStDkmap(s5));
  } else {
    const xr = xaAirH2lEmitFresh(
      "i64",
      (al_eq(ek, sym("u8")) ? "l.zext" : "l.sext"),
      [[sym("imm-type"), "i64"], [sym("var"), head(er)]],
      st
    );
    const sr = xaAirH2lEmitFresh("i64", "l.shl", [[sym("var"), head(xr)], [sym("imm-i"), 3n]], tail(xr));
    return xaAirH2lEmitDst(dst, "val", "l.fix.word", [[sym("var"), head(sr)]], [["tag0", true]], tail(sr));
  }
}

/**
 * Checked typed element read whose slow path may return (an i64 lane, or `at` on an unproven receiver): every
 * failing check calls `rtn` in one cold block that rejoins the fast path's result.
 */
export function xaAirH2lEmitTvecRefJoin(ek: unknown, rtn: unknown, xOp: unknown, iOp: unknown, known: unknown, constK: unknown, knownFix: unknown, inb: unknown, dst: unknown, facts: unknown, attrs: unknown, st: unknown): unknown {
  const src = xaAirH2lStSrc(st);
  const brs = xaAirH2lFreshBlk(st);
  const sblk = head(brs);
  const brj = xaAirH2lFreshBlk(tail(brs));
  const jblk = head(brj);
  const st1 = (
    al_truthy(known)
      ? tail(brj)
      : xaAirH2lEmitSubtagGuard(xOp, xaAirH2lTvecSubtag(ek), sblk, src, tail(brj))
  );
  const st2 = (
    ((!(constK === null)) || al_truthy(knownFix))
      ? st1
      : xaAirH2lEmitFixGuard(iOp, sblk, src, st1)
  );
  const bitsP = ((constK === null) ? xaAirH2lTvecBitsIdxP(ek) : null);
  const uir = (
    (!(constK === null))
      ? cons([sym("imm-i"), constK], st2)
      : (() => {
        const wir = xaAirH2lEmitFresh("i64", "l.val.bits", [iOp], st2);
        const sr = (
          al_truthy(bitsP)
            ? wir
            : xaAirH2lEmitFresh("i64", "l.sar", [[sym("var"), head(wir)], [sym("imm-i"), 3n]], tail(wir))
        );
        return cons([sym("var"), head(sr)], tail(sr));
      })()
  );
  const uiOp = head(uir);
  const bce = al_or((al_truthy(inb) ? al_bool((!(constK === null))) : null), () => al_eq(inb, sym("var")));
  const st3 = (
    al_truthy(bce)
      ? tail(uir)
      : (() => {
        const lr0 = xaAirH2lEmitFresh("i64", "l.load", [[sym("imm-type"), "i64"], xOp, [sym("imm-i"), 3n]], tail(uir));
        const lr = (
          al_truthy(bitsP)
            ? xaAirH2lEmitFresh("i64", "l.shl", [[sym("var"), head(lr0)], [sym("imm-i"), 3n]], tail(lr0))
            : lr0
        );
        const bndr = xaAirH2lEmitFresh("b1", "l.ult", [uiOp, [sym("var"), head(lr)]], tail(lr));
        const brf = xaAirH2lFreshBlk(tail(bndr));
        const __th_1 = tail(brf);
        const __th_2 = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(bndr), head(brf), null, sblk, null, src), __th_1);
        return xaAirH2lOpenBlk(head(brf), null, null, __th_2);
      })()
  );
  const er = xaAirH2lTvecLoadRaw(ek, xOp, uiOp, constK, st3);
  return xaAirH2lTvecRefFinish(ek, rtn, xOp, iOp, er, sblk, jblk, src, dst, facts, attrs, tail(er));
}

/**
 * Unbox/validate lane value `x` for packed setter of kind `ek` and emit `l.storex`. For 8-byte lanes (`f64`/`i64`),
 * `i-var` holds the tagged fixnum bits (byte offset, scale 1) matching `xa-air-h2l-tvec-load-raw`.
 */
// local
function xaAirH2lEmitPackedSetStore(ek: unknown, v: unknown, iVar: unknown, x: unknown, knownX: unknown, fail: unknown, src: unknown, st: unknown): unknown {
  const ty = xaAirH2lTvecEty(ek);
  const sc0 = xaAirH2lTvecScale(ek);
  const sc = ((sc0 === 8n) ? 1n : sc0);
  if (al_truthy(xaAirH2lTvecFloatP(ek))) {
    const fr = xaAirH2lUnboxF64Chk(x, knownX, fail, src, st);
    const lane = (
      al_eq(ek, sym("f32"))
        ? xaAirH2lEmitFresh("f32", "l.cvt.f32.f64", [[sym("var"), head(fr)]], tail(fr))
        : fr
    );
    return xaAirH2lEmitFacts(
      null,
      "l.storex",
      [
        [sym("imm-type"), ty],
        v,
        [sym("var"), iVar],
        [sym("imm-i"), sc],
        [sym("imm-i"), 11n],
        [sym("var"), head(lane)]
      ],
      null,
      null,
      tail(lane)
    );
  } else {
    const s6 = (al_truthy(knownX) ? st : xaAirH2lEmitFixGuard(x, fail, src, st));
    const xw = xaAirH2lEmitFresh("i64", "l.val.bits", [x], s6);
    const raw = xaAirH2lEmitFresh("i64", "l.sar", [[sym("var"), head(xw)], [sym("imm-i"), 3n]], tail(xw));
    const lane = (al_eq(ek, sym("u8")) ? (() => {
      const ok = xaAirH2lGuard("l.ule", [[sym("var"), head(raw)], [sym("imm-i"), 255n]], fail, src, tail(raw));
      return xaAirH2lEmitFresh("i8", "l.trunc", [[sym("imm-type"), "i8"], [sym("var"), head(raw)]], ok);
    })() : (al_eq(ek, sym("i32")) ? (() => {
      const __th_1 = xaAirH2lGuard("l.ge", [[sym("var"), head(raw)], [sym("imm-i"), -2147483648n]], fail, src, tail(raw));
      const __th_2 = xaAirH2lGuard("l.le", [[sym("var"), head(raw)], [sym("imm-i"), 2147483647n]], fail, src, __th_1);
      return xaAirH2lEmitFresh("i32", "l.trunc", [[sym("imm-type"), "i32"], [sym("var"), head(raw)]], __th_2);
    })() : raw));
    return xaAirH2lEmitFacts(
      null,
      "l.storex",
      [
        [sym("imm-type"), ty],
        v,
        [sym("var"), iVar],
        [sym("imm-i"), sc],
        [sym("imm-i"), 11n],
        [sym("var"), head(lane)]
      ],
      null,
      null,
      tail(lane)
    );
  }
}

/**
 * Inline certified affine packed vector setters (`rt_fbip_{i64,f64,i32,f32,u8}_vec_set`).
 * Checks sandbox != 2, subtag (skipped if `known-v`), in-place ownership via `rt_w1d_vec_writable` (the nursery or
 * current arena, or old space outside arenas: the exact test the FBIP routines apply, so large vectors stay inline;
 * expanded inline on x86-64, zero privileged TC slot reads in user AIR!), non-negative in-bounds fixnum index, and raw
 * lane value (consuming `f64-unbox-map` directly for f64/f32 so box allocation is elided). For 8-byte lanes (`i64`/`f64`),
 * checks the tagged fixnum bits directly against `len << 3` and stores with scale 1, sharing the exact bounds expression
 * and byte offset with `i64-vec-ref`/`f64-vec-ref`. Cold slow path re-boxes elided f64 if needed and delegates to the
 * full FBIP routine for frozen/sandboxed/negative-index/fixnum-to-f64/error cases.
 */
export function xaAirH2lEmitPackedSet(ek: unknown, args: unknown, knownV: unknown, knownI: unknown, knownX: unknown, dst: unknown, st: unknown): unknown {
  const v = nth(1n, args);
  const idx = nth(2n, args);
  const x = nth(3n, args);
  const uvX = (al_truthy(xaAirH2lTvecFloatP(ek)) ? xaAirH2lLookupUnboxedF64(x, st) : null);
  const bitsP = xaAirH2lTvecBitsIdxP(ek);
  const src = xaAirH2lStSrc(st);
  const slow = xaAirH2lFreshBlk(st);
  const fail = head(slow);
  const join = xaAirH2lFreshBlk(tail(slow));
  const sb = xaAirH2lEmitFresh(
    "i64",
    "l.tc.load",
    [[sym("imm-type"), "i64"], [sym("imm-sym"), "sandbox"]],
    tail(join)
  );
  const s0 = xaAirH2lGuard("l.ne", [[sym("var"), head(sb)], [sym("imm-i"), 2n]], fail, src, tail(sb));
  const s1 = (al_truthy(knownV) ? s0 : xaAirH2lEmitSubtagGuard(v, xaAirH2lTvecSubtag(ek), fail, src, s0));
  const vw = xaAirH2lEmitFresh("i64", "l.val.bits", [v], s1);
  const obj = xaAirH2lEmitFresh("i64", "l.sub", [[sym("var"), head(vw)], [sym("imm-i"), 5n]], tail(vw));
  const owner = xaAirH2lEmitFresh(
    "i64",
    "call.rt",
    [[sym("imm-sym"), "rt_w1d_vec_writable"], [sym("var"), head(obj)]],
    tail(obj)
  );
  const s3 = xaAirH2lGuard("l.ne", [[sym("var"), head(owner)], [sym("imm-i"), 0n]], fail, src, tail(owner));
  const s4 = (al_truthy(knownI) ? s3 : xaAirH2lEmitFixGuard(idx, fail, src, s3));
  const iw = xaAirH2lEmitFresh("i64", "l.val.bits", [idx], s4);
  const i = (
    al_truthy(bitsP)
      ? iw
      : xaAirH2lEmitFresh("i64", "l.sar", [[sym("var"), head(iw)], [sym("imm-i"), 3n]], tail(iw))
  );
  const lenr0 = xaAirH2lEmitFresh("i64", "l.load", [[sym("imm-type"), "i64"], v, [sym("imm-i"), 3n]], tail(i));
  const lenr = (
    al_truthy(bitsP)
      ? xaAirH2lEmitFresh("i64", "l.shl", [[sym("var"), head(lenr0)], [sym("imm-i"), 3n]], tail(lenr0))
      : lenr0
  );
  const s5 = xaAirH2lGuard("l.ult", [[sym("var"), head(i)], [sym("var"), head(lenr)]], fail, src, tail(lenr));
  const s7 = xaAirH2lEmitPackedSetStore(ek, v, head(i), x, (al_truthy(knownX) ? knownX : al_bool((!(uvX === null)))), fail, src, s5);
  const s8 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(head(join), [xaAirVOpArg1(v)], src), s7);
  const s9 = xaAirH2lOpenBlk(fail, null, ["cold"], s8);
  const ret = (
    (!(uvX === null))
      ? (() => {
        const bx = xaAirH2lBoxF64To(uvX, null, null, null, s9);
        return xaAirH2lEmitFresh("val", "call.rt", [nth(0n, args), v, idx, [sym("var"), head(bx)]], tail(bx));
      })()
      : xaAirH2lEmitFresh("val", "call.rt", args, s9)
  );
  const s10 = xaAirH2lCloseBlk(xaAirH2lJumpTerm(head(join), [head(ret)], src), tail(ret));
  return xaAirH2lOpenBlk(head(join), [[dst, "val", null]], null, s10);
}

/**
 * Drop the entry guards a guard-eliding worker may skip; B calls this where `__air_lam_<name>_f64` is built.
 * The stub drops nothing and returns the function unchanged.
 */
export function xaAirLWorkerDropGuards(fn: unknown): unknown {
  return fn;
}

/**
 * Module-wide certifier on final AIR-H, run before any chunk split; returns `(fns . data-kinds)`. With no
 * proposals in the module (always, until W13-C) both inputs come back unchanged.
 */
export function xaAirWproofCertifyFns(fns: unknown, dataKinds: unknown): unknown {
  return cons(fns, dataKinds);
}

/** AIR-L revalidation of `wproof` call sites at the end of `xa-air-opt-l-fn`; the stub returns the function. */
export function xaAirWproofLCheck(lfn: unknown): unknown {
  return lfn;
}

/**
 * Sound over-approximation of "this module may carry W13-C proof proposals", which keeps chunk-local workers
 * (that never see a certificate table) off such modules. The stub reports none.
 */
export function xaAirWproofModuleProposalsP(cmod: unknown): unknown {
  return null;
}

