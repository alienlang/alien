// [Alien pure view (ts) | 53 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x: any): string => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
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
function al_len(v: any): any { // len: strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}
function al_vec_ref(v: any, i: any): any { // negative i counts from the end; out of range is an error
  const k = i < 0 ? v.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= v.length) throw new Error("Index out of bounds");
  return (v instanceof Uint8Array || v instanceof Int32Array) ? BigInt(v[k]) : v[k]; // integer-typed arrays hold Numbers: widen to BigInt
}
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/**
 * True when indexed memory op scale `isc` and index `idx` access unit-strided lane `u` of stride `sc`:
 * either untagged IV `u` with scale `sc`, or (for 8-byte lanes on a tagged IV) raw tagged bits `X` with scale 1.
 */
export function xaAirOptLvIdxOkP(idx: unknown, isc: unknown, sc: bigint, iv: unknown, fx: unknown): unknown {
  return al_or(
    (al_equal(isc, sc) ? xaAirOptLoopUP(idx, al_vec_ref(iv, 1n), al_vec_ref(iv, 2n), fx) : null),
    () => (
      (sc === 8n)
        ? (
          al_truthy(al_vec_ref(iv, 2n))
            ? (al_equal(isc, 1n) ? xaAirOptLoopXP(idx, al_vec_ref(iv, 1n), true, fx) : null)
            : null
        )
        : null
    )
  );
}

/**
 * True when `op` is a `l.loadx` reading a contiguous unit-indexed element of type `ety`, scale `sc`, offset `off`
 * from an invariant vector/string with kind `kind`, using the loop's IV. Returns the base operand or nil.
 */
export function xaAirOptLvLoadxBase(ins: unknown, ety: unknown, sc: bigint, off: bigint, kind: unknown, lp: unknown, iv: unknown, fx: unknown): unknown {
  const op = xaAirOptLicmOpstr(xaAirInstOp(ins));
  const args = xaAirInstArgs(ins);
  if ((al_equal(op, "l.loadx") &&
    (xaListLen(args) === 5n) &&
    pairp(nth(0n, args)) &&
    al_eq(head(nth(0n, args)), sym("imm-type")) &&
    al_equal(al_str(nth(1n, nth(0n, args))), ety) &&
    al_equal(xaAirOptLoopImm(nth(4n, args)), off) &&
    al_truthy(xaAirOptLvIdxOkP(nth(2n, args), xaAirOptLoopImm(nth(3n, args)), sc, iv, fx)) &&
    al_truthy(xaAirOptLicmVarP(nth(1n, args))) &&
    al_truthy(xaAirOptLoopKindP(xaAirOptLicmFactsOf(nth(1n, nth(1n, args)), al_vec_ref(fx, 2n)), kind)) &&
    al_truthy(xaAirOptLoopInvP(nth(1n, args), lp, fx)))) {
    return nth(1n, args);
  } else {
    return null;
  }
}

/** True when operand `a` is `(l.loadx ...)` matching `xa-air-opt-lv-loadx-base`; returns base operand or nil. */
export function xaAirOptLvLoadxOp(a: unknown, ety: unknown, sc: bigint, off: bigint, kind: unknown, lp: unknown, iv: unknown, fx: unknown): unknown {
  const ins = (al_truthy(xaAirOptLicmVarP(a)) ? xaAirOptLoopDef(nth(1n, a), fx) : null);
  if ((ins === null)) {
    return null;
  } else {
    return xaAirOptLvLoadxBase(ins, ety, sc, off, kind, lp, iv, fx);
  }
}

/**
 * True when `a` is an `i64` zero-extension of a contiguous `i8` load from `kind` at offset `off`: returns (base . nil)
 * for untagged `(l.zext i64 b)` or (base . t) for tagged `(l.shl (l.zext i64 b) 3)`, else nil.
 */
export function xaAirOptLvByteOp(a: unknown, kind: unknown, off: bigint, lp: unknown, iv: unknown, fx: unknown): unknown {
  const op = xaAirOptLoopDefOp(a, fx);
  const args = xaAirOptLoopDefArgs(a, fx);
  if ((al_equal(op, "l.zext") && (xaListLen(args) === 2n))) {
    const b = xaAirOptLvLoadxOp(nth(1n, args), "i8", 1n, off, kind, lp, iv, fx);
    if ((b === null)) {
      return null;
    } else {
      return cons(b, null);
    }
  } else if ((al_equal(op, "l.shl") &&
    (xaListLen(args) === 2n) &&
    al_equal(xaAirOptLoopImm(nth(1n, args)), 3n))) {
    const z = nth(0n, args);
    const za = (al_equal(xaAirOptLoopDefOp(z, fx), "l.zext") ? xaAirOptLoopDefArgs(z, fx) : null);
    const b = (
      (pairp(za) && (xaListLen(za) === 2n))
        ? xaAirOptLvLoadxOp(nth(1n, za), "i8", 1n, off, kind, lp, iv, fx)
        : null
    );
    if ((b === null)) {
      return null;
    } else {
      return cons(b, true);
    }
  } else {
    return null;
  }
}

/**
 * Checks that every header parameter of `lp` other than `pidx` and the allowed varying indices `ok-idxs` is loop
 * invariant (passed back unchanged by the latch).
 */
export function xaAirOptLvOtherInvP(hps: unknown, k: bigint, pidx: unknown, okIdxs: unknown, lp: unknown, fx: unknown): unknown {
  if ((hps === null)) {
    return true;
  } else if (((k === pidx) ||
    al_truthy(xaAirOptLvMemI64P(k, okIdxs)) ||
    al_equal(nth(k, al_vec_ref(lp, 6n)), [sym("var"), nth(0n, head(hps))]))) {
    return xaAirOptLvOtherInvP(tail(hps), al_wrap((k + 1n)), pidx, okIdxs, lp, fx);
  } else {
    return null;
  }
}

/** True when integer `x` appears in list `xs`. */
export function xaAirOptLvMemI64P(x: bigint, xs: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else if ((x === head(xs))) {
    return true;
  } else {
    return xaAirOptLvMemI64P(x, tail(xs));
  }
}

/** Replaces element at index `idx` of list `xs` with `val`. */
export function xaAirOptLvSetNth(xs: unknown, idx: bigint, val: unknown, k: bigint, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    return xaAirOptLvSetNth(tail(xs), idx, val, al_wrap((k + 1n)), cons(((k === idx) ? val : head(xs)), acc));
  }
}

/** True when `op` is a pure integer/unsigned comparison producing `b1`. */
export function xaAirOptLvCmpOpP(op: unknown): unknown {
  return (
    al_equal(op, "l.eq") ||
    (
      al_equal(op, "l.ne") ||
      (
        al_equal(op, "l.lt") ||
        (
          al_equal(op, "l.le") ||
          (
            al_equal(op, "l.gt") ||
            (
              al_equal(op, "l.ge") ||
              (
                al_equal(op, "l.ult") ||
                (al_equal(op, "l.ule") || (al_equal(op, "l.ugt") || al_equal(op, "l.uge")))
              )
            )
          )
        )
      )
    )
  );
}

/** True when a block contains no calls, allocs, stores, or region/sync ops (pure reads/ALU/comparisons only). */
export function xaAirOptLvPureBlkP(blk: unknown): unknown {
  return xaAirOptLvPureInstsP(xaAirBlkInsts(blk), 0n, al_len(xaAirBlkInsts(blk)));
}

/** Tail-recursive instruction scan for xa-air-opt-lv-pure-blk-p. */
export function xaAirOptLvPureInstsP(insts: unknown, i: bigint, n: bigint): unknown {
  if ((i >= n)) {
    return true;
  } else {
    const op = xaAirOptLicmOpstr(xaAirInstOp(al_vec_ref(insts, i)));
    if ((al_eq(xaAirOptLicmOpClass(op), sym("pure")) ||
      al_truthy(xaAirOptLvCmpOpP(op)) ||
      al_equal(op, "l.load") ||
      al_equal(op, "l.loadx") ||
      al_equal(op, "l.mul.ovf"))) {
      return xaAirOptLvPureInstsP(insts, al_wrap((i + 1n)), n);
    } else {
      return null;
    }
  }
}

/** True when every non-cold block in `bids` is pure (no calls, allocs, stores, or region/sync ops). */
export function xaAirOptLvNoncoldPureP(bids: unknown, blocks: unknown): unknown {
  if ((bids === null)) {
    return true;
  } else {
    const blk = al_vec_ref(blocks, head(bids));
    if ((al_truthy(xaAirOptLicmTagP(xaAirBlkAttrs(blk), "cold")) || al_truthy(xaAirOptLvPureBlkP(blk)))) {
      return xaAirOptLvNoncoldPureP(tail(bids), blocks);
    } else {
      return null;
    }
  }
}

/** Counts `l.loadx` and `l.storex` instructions in `blk`: returns `(nloads . nstores)`. */
export function xaAirOptLvMemCounts(insts: unknown, i: bigint, n: bigint, nl: bigint, ns: bigint): unknown {
  if ((i >= n)) {
    return cons(nl, ns);
  } else {
    const op = xaAirOptLicmOpstr(xaAirInstOp(al_vec_ref(insts, i)));
    return xaAirOptLvMemCounts(insts, al_wrap((i + 1n)), n, (al_equal(op, "l.loadx") ? al_wrap((nl + 1n)) : nl), (al_equal(op, "l.storex") ? al_wrap((ns + 1n)) : ns));
  }
}

/**
 * Builds the common vector loop header block `vhdr`: params copied from `H` (plus `extra-ps`), tests `X <= lim_v`,
 * branches to `vbody` or `exit-ref`. Returns `(vhdr-blk vhdr-name h-vars extra-vars xv taken)`.
 */
export function xaAirOptLvMkVhdr(lp: unknown, iv: unknown, fx: unknown, limV: unknown, extraPs: unknown, vbodyName: unknown, exitRefFn: unknown, taken: unknown): unknown {
  const hps = xaAirBlkParams(al_vec_ref(al_vec_ref(fx, 0n), al_vec_ref(lp, 0n)));
  const vn = xaAirOptLoopFreshBlk(al_vec_ref(lp, 5n), "_vec", 0n, al_vec_ref(fx, 1n), taken);
  const r = xaAirOptLoopNameVals(hps, fx, new Map(), mapPut(taken, vn, true));
  const vps = xaAirOptLoopRenParams(hps, head(r), null);
  const hvars = xaAirOptLoopParamVars(vps, null);
  const evars = xaAirOptLoopParamVars(extraPs, null);
  const ms0 = xaAirOptLoopMs(tail(r));
  const ivop = nth(al_vec_ref(iv, 0n), hvars);
  const xv = (
    al_truthy(al_vec_ref(iv, 2n))
      ? xaAirOptLoopEmit(ms0, "lv_vx", "i64", "l.val.bits", [ivop], fx)
      : cons(ivop, ms0)
  );
  const cv = xaAirOptLoopEmit(tail(xv), "lv_vc", "b1", "l.le", [head(xv), limV], fx);
  const eref = (
    stringp(exitRefFn)
      ? [sym("blk-ref"), exitRefFn, append(hvars, evars)]
      : [sym("blk-ref"), al_vec_ref(lp, 5n), hvars]
  );
  const term = xaAirMkTerm("br", [head(cv), [sym("blk-ref"), vbodyName, null], eref], null, null);
  const blk = xaAirMkBlk(
    -1n,
    vn,
    append(vps, extraPs),
    xaAirListToVec(reverse(al_vec_ref(tail(cv), 0n))),
    term,
    ["loop-header"]
  );
  return [blk, vn, hvars, evars, head(xv), al_vec_ref(tail(cv), 1n)];
}

/**
 * Emits the common vector preheader range checks (`b0 >= 0`, `lim_v = L - W*step`, `lim_v < L`, `b0 <= lim_v`,
 * `L + step > L`, and `u_hi = untag(L - 1)`): returns `#(conds lim_v ml uhi ms)` or nil.
 */
export function xaAirOptLvPreRange(lp: unknown, iv: unknown, fx: unknown, dk: unknown, w: bigint): unknown {
  const am = al_vec_ref(dk, 2n);
  const pval = al_vec_ref(iv, 2n);
  const step = al_vec_ref(iv, 5n);
  const wstep = al_wrap((w * step));
  const b0 = xaAirOptLoopB0(iv, dk, xaAirOptLoopMs(al_vec_ref(dk, 3n)), fx);
  const ml = xaAirOptLoopMat(al_vec_ref(iv, 4n), lp, fx, am, tail(b0), 0n);
  if ((ml === null)) {
    return null;
  } else {
    const c1 = xaAirOptLoopEmit(tail(ml), "lv_nn", "b1", "l.ge", [head(b0), [sym("imm-i"), 0n]], fx);
    const limv = xaAirOptLoopEmit(tail(c1), "lv_vl", "i64", "l.sub", [head(ml), [sym("imm-i"), wstep]], fx);
    const c2 = xaAirOptLoopEmit(tail(limv), "lv_vw", "b1", "l.lt", [head(limv), head(ml)], fx);
    const c3 = xaAirOptLoopEmit(tail(c2), "lv_vt", "b1", "l.le", [head(b0), head(limv)], fx);
    const lc = xaAirOptLoopEmit(tail(c3), "lv_lc", "i64", "l.add", [head(ml), [sym("imm-i"), step]], fx);
    const c4 = xaAirOptLoopEmit(tail(lc), "lv_nw", "b1", "l.gt", [head(lc), head(ml)], fx);
    const lm1 = xaAirOptLoopEmit(tail(c4), "lv_m1", "i64", "l.sub", [head(ml), [sym("imm-i"), 1n]], fx);
    const uhi = (
      al_truthy(pval)
        ? xaAirOptLoopEmit(tail(lm1), "lv_uh", "i64", "l.sar", [head(lm1), [sym("imm-i"), 3n]], fx)
        : lm1
    );
    return [[head(c1), head(c2), head(c3), head(c4)], head(limv), head(ml), head(uhi), tail(uhi)];
  }
}

/**
 * Emits a bounds check `uhi < len(v)` for vector/string `v` (length offset `loff`: 3 for pvec, 6 for string):
 * returns `(cond . state)`.
 */
export function xaAirOptLvChkLen(v: unknown, loff: bigint, uhi: unknown, ms: unknown, fx: unknown): unknown {
  const ln = xaAirOptLoopEmit(
    ms,
    "lv_ln",
    "i64",
    "l.load",
    [[sym("imm-type"), "i64"], v, [sym("imm-i"), loff]],
    fx
  );
  return xaAirOptLoopEmit(tail(ln), "lv_bl", "b1", "l.lt", [uhi, head(ln)], fx);
}

/** Emits the vector IV advance `i_v + w*step` (re-tagged if `pval`): returns `(iv-next . state)`. */
export function xaAirOptLvStepIv(xv: unknown, iv: unknown, w: bigint, ms: unknown, fx: unknown): unknown {
  const xn = xaAirOptLoopEmit(
    ms,
    "lv_vn",
    "i64",
    "l.add",
    [xv, [sym("imm-i"), al_wrap((w * al_vec_ref(iv, 5n)))]],
    fx
  );
  if (al_truthy(al_vec_ref(iv, 2n))) {
    return xaAirOptLoopEmit(tail(xn), "lv_vf", "val", "l.fix.word", [head(xn)], fx);
  } else {
    return xn;
  }
}

/**
 * Matches an accumulator increment block `iblk`: computes `acc + step` (8 for tagged `val`, 1 for `i64`) and jumps
 * to `jname` with that single result. Returns `acc-val-p` (t or nil) or 'no.
 */
export function xaAirOptLvBeqIncP(iblk: unknown, jname: unknown, accNm: unknown, accVal: unknown, fx: unknown): unknown {
  const term = xaAirBlkTerm(iblk);
  const args = ((term === null) ? null : xaAirTermArgs(term));
  if ((!(al_truthy(xaAirOptLvPureBlkP(iblk)) &&
    (!(term === null)) &&
    al_equal(xaAirOptLicmOpstr(xaAirTermOp(term)), "jump") &&
    (xaListLen(args) === 1n) &&
    al_equal(nth(1n, head(args)), jname) &&
    (xaListLen(nth(2n, head(args))) === 1n)))) {
    return null;
  } else {
    const v = head(nth(2n, head(args)));
    const st = xaAirOptLoopPlainStep(v, accNm, accVal, fx);
    return al_equal(st, (al_truthy(accVal) ? 8n : 1n));
  }
}

/** Recognizes a 16-wide byte-equal-count loop: returns `#(src tgt tagged-cmp off loff acc-idx acc-val)` or nil. */
export function xaAirOptLvMatchBeq(lp: unknown, iv: unknown, fx: unknown): unknown {
  const blocks = al_vec_ref(fx, 0n);
  const blkidx = al_vec_ref(fx, 1n);
  const bids = al_vec_ref(lp, 2n);
  const tbid = (blkidx.get(nth(1n, al_vec_ref(iv, 6n))) ?? null);
  const tblk = (numberp(tbid) ? al_vec_ref(blocks, tbid) : null);
  const tterm = ((tblk === null) ? null : xaAirBlkTerm(tblk));
  const targs = ((tterm === null) ? null : xaAirTermArgs(tterm));
  if ((!((xaListLen(bids) === 4n) &&
    (!(tblk === null)) &&
    al_truthy(xaAirOptLvPureBlkP(tblk)) &&
    al_equal(xaAirOptLvMemCounts(xaAirBlkInsts(tblk), 0n, al_len(xaAirBlkInsts(tblk)), 0n, 0n), cons(1n, 0n)) &&
    (!(tterm === null)) &&
    al_equal(xaAirOptLicmOpstr(xaAirTermOp(tterm)), "br") &&
    (xaListLen(targs) === 3n) &&
    al_equal(xaAirOptLoopDefOp(nth(0n, targs), fx), "l.eq")))) {
    return null;
  } else {
    const eqa = xaAirOptLoopDefArgs(nth(0n, targs), fx);
    const b0 = xaAirOptLvByteOp(nth(0n, eqa), "u8-vec", 11n, lp, iv, fx);
    const b1 = ((b0 === null) ? xaAirOptLvByteOp(nth(0n, eqa), "string", 14n, lp, iv, fx) : null);
    const b2 = (
      ((b0 === null) && (b1 === null))
        ? xaAirOptLvByteOp(nth(1n, eqa), "u8-vec", 11n, lp, iv, fx)
        : null
    );
    const b3 = (
      ((b0 === null) && (b1 === null) && (b2 === null))
        ? xaAirOptLvByteOp(nth(1n, eqa), "string", 14n, lp, iv, fx)
        : null
    );
    const bt = ((!(b0 === null)) ? b0 : ((!(b1 === null)) ? b1 : ((!(b2 === null)) ? b2 : b3)));
    const strP = (al_bool((!(b1 === null))) || al_bool((!(b3 === null))));
    const tgt = (((!(b0 === null)) || (!(b1 === null))) ? nth(1n, eqa) : nth(0n, eqa));
    const inm = nth(1n, nth(1n, targs));
    const jnm = nth(1n, nth(2n, targs));
    const jargs = nth(2n, nth(2n, targs));
    const ibid = (blkidx.get(inm) ?? null);
    const jbid = (blkidx.get(jnm) ?? null);
    const jblk = (numberp(jbid) ? al_vec_ref(blocks, jbid) : null);
    const jps = ((jblk === null) ? null : xaAirBlkParams(jblk));
    const hps = xaAirBlkParams(al_vec_ref(blocks, al_vec_ref(lp, 0n)));
    if ((!((!(bt === null)) &&
      al_truthy(xaAirOptLoopInvI64P(tgt, lp, fx)) &&
      numberp(ibid) &&
      numberp(jbid) &&
      (jbid === al_vec_ref(lp, 3n)) &&
      (xaListLen(jps) === 1n) &&
      (al_len(xaAirBlkInsts(jblk)) === 0n) &&
      (xaListLen(jargs) === 1n) &&
      al_truthy(xaAirOptLicmVarP(head(jargs)))))) {
      return null;
    } else {
      const anm = nth(1n, head(jargs));
      const aidx = xaAirOptLoopParamIdx(hps, anm, 0n);
      const aty = ((aidx >= 0n) ? nth(1n, nth(aidx, hps)) : null);
      const aval = al_equal(aty, "val");
      if (((aidx >= 0n) &&
        (!(aidx === al_vec_ref(iv, 0n))) &&
        (al_equal(aty, "i64") || (al_truthy(aval) && al_truthy(xaAirOptLoopFixParamP(anm, lp, fx)))) &&
        al_equal(nth(aidx, al_vec_ref(lp, 6n)), [sym("var"), nth(0n, head(jps))]) &&
        al_truthy(xaAirOptLvOtherInvP(hps, 0n, al_vec_ref(iv, 0n), [aidx], lp, fx)) &&
        al_truthy(xaAirOptLvBeqIncP(al_vec_ref(blocks, ibid), jnm, anm, aval, fx)))) {
        return [head(bt), tgt, tail(bt), (al_truthy(strP) ? 14n : 11n), (al_truthy(strP) ? 6n : 3n), aidx, aval];
      } else {
        return null;
      }
    }
  }
}

/** Emits the 16-wide `v16i8` byte-equal-count loop in front of `lp`: returns `(new-fn . vhdr-name)` or nil. */
export function xaAirOptLvEmitBeq(fn: unknown, fx: unknown, lp: unknown, iv: unknown, spec: unknown): unknown {
  const dk = xaAirOptLoopDisp(lp, fx, new Map());
  const am = al_vec_ref(dk, 2n);
  const pr = xaAirOptLvPreRange(lp, iv, fx, dk, 16n);
  const msrc = (
    (pr === null)
      ? null
      : xaAirOptLoopMat(al_vec_ref(spec, 0n), lp, fx, am, al_vec_ref(pr, 4n), 0n)
  );
  const mtgt = ((msrc === null) ? null : xaAirOptLoopMat(al_vec_ref(spec, 1n), lp, fx, am, tail(msrc), 0n));
  if ((mtgt === null)) {
    return null;
  } else {
    const tlow = (
      al_truthy(al_vec_ref(spec, 2n))
        ? xaAirOptLoopEmit(tail(mtgt), "lv_tl", "i64", "l.and", [head(mtgt), [sym("imm-i"), 7n]], fx)
        : cons(null, tail(mtgt))
    );
    const ctag = (
      al_truthy(al_vec_ref(spec, 2n))
        ? xaAirOptLoopEmit(tail(tlow), "lv_tf", "b1", "l.eq", [head(tlow), [sym("imm-i"), 0n]], fx)
        : cons(null, tail(tlow))
    );
    const tgu = (
      al_truthy(al_vec_ref(spec, 2n))
        ? xaAirOptLoopEmit(tail(ctag), "lv_tu", "i64", "l.sar", [head(mtgt), [sym("imm-i"), 3n]], fx)
        : mtgt
    );
    const ct = xaAirOptLoopEmit(tail(tgu), "lv_tb", "b1", "l.ult", [head(tgu), [sym("imm-i"), 256n]], fx);
    const cl = xaAirOptLvChkLen(head(msrc), al_vec_ref(spec, 4n), al_vec_ref(pr, 3n), tail(ct), fx);
    const vt = xaAirOptLoopEmit(
      tail(cl),
      "lv_vt",
      [sym("vec"), "i8", 16n],
      "v.broadcast",
      [[sym("imm-type"), [sym("vec"), "i8", 16n]], head(tgu)],
      fx
    );
    const cs0 = cons(head(ct), cons(head(cl), al_vec_ref(pr, 0n)));
    const cs = (al_truthy(al_vec_ref(spec, 2n)) ? cons(head(ctag), cs0) : cs0);
    const all = xaAirOptLoopAll(cs, tail(vt), fx);
    const vbNm = xaAirOptLoopFreshBlk(al_vec_ref(lp, 5n), "_vb", 0n, al_vec_ref(fx, 1n), al_vec_ref(tail(all), 1n));
    const vh = xaAirOptLvMkVhdr(lp, iv, fx, al_vec_ref(pr, 1n), null, vbNm, null, mapPut(al_vec_ref(tail(all), 1n), vbNm, true));
    const vbody = xaAirOptLvBeqBody(vbNm, nth(1n, vh), nth(2n, vh), nth(4n, vh), head(msrc), head(vt), iv, spec, fx, nth(5n, vh));
    const dps = xaAirOptLoopParamVars(al_vec_ref(dk, 1n), null);
    const dterm = xaAirMkTerm(
      "br",
      [head(all), [sym("blk-ref"), nth(1n, vh), dps], [sym("blk-ref"), al_vec_ref(lp, 5n), dps]],
      null,
      null
    );
    const dblk = xaAirOptLoopDispBlk(dk, tail(all), dterm);
    return cons(
      xaAirOptLoopAssemble(fn, fx, lp, new Map(), [dblk, nth(0n, vh), vbody], al_vec_ref(dk, 0n)),
      nth(1n, vh)
    );
  }
}

/** Builds the 16-wide `v16i8` loop body block for byte-equal-count. */
export function xaAirOptLvBeqBody(vbNm: unknown, vhNm: unknown, hvars: unknown, xv: unknown, msrc: unknown, vt: unknown, iv: unknown, spec: unknown, fx: unknown, taken: unknown): unknown {
  const ms0 = xaAirOptLoopMs(taken);
  const u = (
    al_truthy(al_vec_ref(iv, 2n))
      ? xaAirOptLoopEmit(ms0, "lv_vu", "i64", "l.sar", [xv, [sym("imm-i"), 3n]], fx)
      : cons(xv, ms0)
  );
  const off = xaAirOptLoopEmit(
    tail(u),
    "lv_vo",
    "i64",
    "l.add",
    [head(u), [sym("imm-i"), al_vec_ref(spec, 3n)]],
    fx
  );
  const ld = xaAirOptLoopEmit(
    tail(off),
    "lv_vl",
    [sym("vec"), "i8", 16n],
    "v.load",
    [[sym("imm-type"), [sym("vec"), "i8", 16n]], msrc, head(off)],
    fx
  );
  const eq = xaAirOptLoopEmit(tail(ld), "lv_ve", [sym("vec"), "i8", 16n], "v.cmpeq", [head(ld), vt], fx);
  const mk = xaAirOptLoopEmit(
    tail(eq),
    "lv_vm",
    "i64",
    "v.movemask",
    [[sym("imm-type"), [sym("vec"), "i8", 16n]], head(eq)],
    fx
  );
  const pc = xaAirOptLoopEmit(tail(mk), "lv_vp", "i64", "l.popcnt", [head(mk)], fx);
  const aidx = al_vec_ref(spec, 5n);
  const av = nth(aidx, hvars);
  const an = (
    al_truthy(al_vec_ref(spec, 6n))
      ? (() => {
        const p8 = xaAirOptLoopEmit(tail(pc), "lv_p8", "i64", "l.shl", [head(pc), [sym("imm-i"), 3n]], fx);
        const ab = xaAirOptLoopEmit(tail(p8), "lv_ab", "i64", "l.val.bits", [av], fx);
        const as = xaAirOptLoopEmit(tail(ab), "lv_as", "i64", "l.add", [head(ab), head(p8)], fx);
        return xaAirOptLoopEmit(tail(as), "lv_af", "val", "l.fix.word", [head(as)], fx);
      })()
      : xaAirOptLoopEmit(tail(pc), "lv_as", "i64", "l.add", [av, head(pc)], fx)
  );
  const in_ = xaAirOptLvStepIv(xv, iv, 16n, tail(an), fx);
  const args1 = xaAirOptLvSetNth(hvars, al_vec_ref(iv, 0n), head(in_), 0n, null);
  const args2 = xaAirOptLvSetNth(args1, aidx, head(an), 0n, null);
  return xaAirMkBlk(
    -1n,
    vbNm,
    null,
    xaAirListToVec(reverse(al_vec_ref(tail(in_), 0n))),
    xaAirOptLoopJump([sym("blk-ref"), vhNm, args2]),
    null
  );
}

/** Maps scalar `i64` reduction op to its SIMD vector op, or nil. */
export function xaAirOptLvRedVop(op: unknown): unknown {
  if (al_equal(op, "l.add")) {
    return "v.add";
  } else if (al_equal(op, "l.xor")) {
    return "v.xor";
  } else if (al_equal(op, "l.and")) {
    return "v.and";
  } else if (al_equal(op, "l.or")) {
    return "v.or";
  } else {
    return null;
  }
}

/**
 * Matches `acc OP elem` (or `elem OP acc`) for a direct reduction where `elem` is either `ld` (`i64`) or
 * `(l.shl ld 3)` (tagged `val`): returns `(rop src acc-idx acc-val)` or nil.
 */
export function xaAirOptLvMatchRedDirect(lp: unknown, iv: unknown, fx: unknown): unknown {
  const blocks = al_vec_ref(fx, 0n);
  const bids = al_vec_ref(lp, 2n);
  const tbid = ((al_vec_ref(fx, 1n)).get(nth(1n, al_vec_ref(iv, 6n))) ?? null);
  const tblk = (numberp(tbid) ? al_vec_ref(blocks, tbid) : null);
  const hps = xaAirBlkParams(al_vec_ref(blocks, al_vec_ref(lp, 0n)));
  if ((!((xaListLen(bids) === 2n) &&
    numberp(tbid) &&
    (tbid === al_vec_ref(lp, 3n)) &&
    al_truthy(xaAirOptLvPureBlkP(tblk)) &&
    al_equal(xaAirOptLvMemCounts(xaAirBlkInsts(tblk), 0n, al_len(xaAirBlkInsts(tblk)), 0n, 0n), cons(1n, 0n))))) {
    return null;
  } else {
    return xaAirOptLvFindRedParam(hps, 0n, lp, iv, fx, null);
  }
}

/** Finds the unique non-IV varying header parameter that reduces an `i64-vec` load via `add`/`xor`/`and`/`or`. */
export function xaAirOptLvFindRedParam(hps: unknown, k: bigint, lp: unknown, iv: unknown, fx: unknown, chk61Src: unknown): unknown {
  if ((hps === null)) {
    return null;
  } else {
    const p = head(hps);
    const pn = nth(0n, p);
    const pty = nth(1n, p);
    const la = nth(k, al_vec_ref(lp, 6n));
    if (((k === al_vec_ref(iv, 0n)) || al_equal(la, [sym("var"), pn]))) {
      return xaAirOptLvFindRedParam(tail(hps), al_wrap((k + 1n)), lp, iv, fx, chk61Src);
    } else {
      const aval = al_equal(pty, "val");
      const w = ((al_truthy(aval) && al_equal(xaAirOptLoopDefOp(la, fx), "l.fix.word")) ? head(xaAirOptLoopDefArgs(la, fx)) : (al_equal(pty, "i64") ? la : null));
      const rop = ((w === null) ? null : xaAirOptLoopDefOp(w, fx));
      const wa = ((rop === null) ? null : xaAirOptLoopDefArgs(w, fx));
      const hps0 = xaAirBlkParams(al_vec_ref(al_vec_ref(fx, 0n), al_vec_ref(lp, 0n)));
      if ((!((!(xaAirOptLvRedVop(rop) === null)) &&
        (xaListLen(wa) === 2n) &&
        ((!al_truthy(aval)) || al_truthy(xaAirOptLoopFixParamP(pn, lp, fx))) &&
        al_truthy(xaAirOptLvOtherInvP(hps0, 0n, al_vec_ref(iv, 0n), [k], lp, fx))))) {
        return null;
      } else {
        const a0 = nth(0n, wa);
        const a1 = nth(1n, wa);
        const o0 = xaAirOptLoopXP(a0, pn, aval, fx);
        const o1 = xaAirOptLoopXP(a1, pn, aval, fx);
        const eop = (al_truthy(o0) ? a1 : (al_truthy(o1) ? a0 : null));
        if ((eop === null)) {
          return null;
        } else if ((!(chk61Src === null))) {
          if ((al_truthy(aval) && al_equal(eop, nth(1n, chk61Src)))) {
            return [nth(0n, chk61Src), rop, k, aval, true];
          } else {
            return null;
          }
        } else {
          const el = (
            al_truthy(aval)
              ? (
                (al_equal(xaAirOptLoopDefOp(eop, fx), "l.shl") &&
                  al_equal(nth(1n, xaAirOptLoopDefArgs(eop, fx)), [sym("imm-i"), 3n]))
                  ? nth(0n, xaAirOptLoopDefArgs(eop, fx))
                  : null
              )
              : eop
          );
          const src = ((el === null) ? null : xaAirOptLvLoadxOp(el, "i64", 8n, 11n, "i64-vec", lp, iv, fx));
          if ((src === null)) {
            return null;
          } else {
            return [src, rop, k, aval, null];
          }
        }
      }
    }
  }
}

/** True when `cond-op` is `(l.eq (l.and rvar 7) 0)` (fixnum low-tag check). */
export function xaAirOptLvFixTagCondP(condOp: unknown, rvar: unknown, fx: unknown): unknown {
  if ((!(al_equal(xaAirOptLoopDefOp(condOp, fx), "l.eq")))) {
    return null;
  } else {
    const ea = xaAirOptLoopDefArgs(condOp, fx);
    const m = (al_equal(nth(1n, ea), [sym("imm-i"), 0n]) ? nth(0n, ea) : (al_equal(nth(0n, ea), [sym("imm-i"), 0n]) ? nth(1n, ea) : null));
    const ma = (
      ((!(m === null)) && al_equal(xaAirOptLoopDefOp(m, fx), "l.and"))
        ? xaAirOptLoopDefArgs(m, fx)
        : null
    );
    return (
      al_bool((!(ma === null))) &&
      (
        (al_equal(nth(0n, ma), rvar) && al_equal(nth(1n, ma), [sym("imm-i"), 7n])) ||
        (al_equal(nth(1n, ma), rvar) && al_equal(nth(0n, ma), [sym("imm-i"), 7n]))
      )
    );
  }
}

/**
 * Parses the 61-bit fixnum range branch `targs` of an `i64-vec-ref` load block: either the `l.mul.ovf ld 8` form
 * (`(br ov cold ok)`) or the `l.eq (l.sar (l.shl ld 3) 3) ld` form (`(br ok ok cold)`). Returns `(src sh-op okb slb)`
 * or nil.
 */
export function xaAirOptLvChk61Branch(targs: unknown, lp: unknown, iv: unknown, fx: unknown): unknown {
  const blkidx = al_vec_ref(fx, 1n);
  const c = nth(0n, targs);
  const cop = xaAirOptLoopDefOp(c, fx);
  if (al_equal(cop, "l.mul.ovf")) {
    const cins = xaAirOptLoopDef(nth(1n, c), fx);
    const ca = ((cins === null) ? null : xaAirInstArgs(cins));
    const ds = ((cins === null) ? null : xaAirInstDsts(cins));
    const ldOp = (
      ((xaListLen(ca) === 2n) &&
        (xaListLen(ds) === 2n) &&
        al_equal(nth(0n, nth(1n, ds)), nth(1n, c)) &&
        al_equal(xaAirOptLoopImm(nth(1n, ca)), 8n))
        ? nth(0n, ca)
        : null
    );
    const src = ((ldOp === null) ? null : xaAirOptLvLoadxOp(ldOp, "i64", 8n, 11n, "i64-vec", lp, iv, fx));
    if ((src === null)) {
      return null;
    } else {
      return [
        src,
        [sym("var"), nth(0n, nth(0n, ds))],
        (blkidx.get(nth(1n, nth(2n, targs))) ?? null),
        (blkidx.get(nth(1n, nth(1n, targs))) ?? null)
      ];
    }
  } else if (al_equal(cop, "l.eq")) {
    const eqa = xaAirOptLoopDefArgs(c, fx);
    const sarOp = nth(0n, eqa);
    const ldOp = nth(1n, eqa);
    const shOp = (
      (al_equal(xaAirOptLoopDefOp(sarOp, fx), "l.sar") &&
        al_equal(nth(1n, xaAirOptLoopDefArgs(sarOp, fx)), [sym("imm-i"), 3n]))
        ? nth(0n, xaAirOptLoopDefArgs(sarOp, fx))
        : null
    );
    const src = (
      ((!(shOp === null)) &&
        al_equal(xaAirOptLoopDefOp(shOp, fx), "l.shl") &&
        al_equal(nth(1n, xaAirOptLoopDefArgs(shOp, fx)), [sym("imm-i"), 3n]) &&
        al_equal(nth(0n, xaAirOptLoopDefArgs(shOp, fx)), ldOp))
        ? xaAirOptLvLoadxOp(ldOp, "i64", 8n, 11n, "i64-vec", lp, iv, fx)
        : null
    );
    if ((src === null)) {
      return null;
    } else {
      return [
        src,
        shOp,
        (blkidx.get(nth(1n, nth(1n, targs))) ?? null),
        (blkidx.get(nth(1n, nth(2n, targs))) ?? null)
      ];
    }
  } else {
    return null;
  }
}

/**
 * Recognizes a user-level `i64-vec-ref` reduction with the 61-bit fixnum check (`lb_3`/`lb_0`/`lb_1`/`lb_4`/`lb_5`):
 * returns `#(src rop acc-idx t t)` or nil.
 */
export function xaAirOptLvMatchRedChk61(lp: unknown, iv: unknown, fx: unknown): unknown {
  const blocks = al_vec_ref(fx, 0n);
  const blkidx = al_vec_ref(fx, 1n);
  const tbid = (blkidx.get(nth(1n, al_vec_ref(iv, 6n))) ?? null);
  const tblk = (numberp(tbid) ? al_vec_ref(blocks, tbid) : null);
  const tterm = ((tblk === null) ? null : xaAirBlkTerm(tblk));
  const targs = ((tterm === null) ? null : xaAirTermArgs(tterm));
  const br61 = (
    ((xaListLen(al_vec_ref(lp, 2n)) === 6n) &&
      (!(tblk === null)) &&
      al_truthy(xaAirOptLvNoncoldPureP(al_vec_ref(lp, 2n), blocks)) &&
      al_equal(xaAirOptLvMemCounts(xaAirBlkInsts(tblk), 0n, al_len(xaAirBlkInsts(tblk)), 0n, 0n), cons(1n, 0n)) &&
      (!(tterm === null)) &&
      al_equal(xaAirOptLicmOpstr(xaAirTermOp(tterm)), "br"))
      ? xaAirOptLvChk61Branch(targs, lp, iv, fx)
      : null
  );
  if ((br61 === null)) {
    return null;
  } else {
    const src = nth(0n, br61);
    const shOp = nth(1n, br61);
    const okb = nth(2n, br61);
    const slb = nth(3n, br61);
    const lbid = al_vec_ref(lp, 3n);
    const lblk = al_vec_ref(blocks, lbid);
    if ((!((!(src === null)) &&
      numberp(okb) &&
      numberp(slb) &&
      al_truthy(xaAirOptLicmTagP(xaAirBlkAttrs(al_vec_ref(blocks, slb)), "cold"))))) {
      return null;
    } else {
      const okt = xaAirBlkTerm(al_vec_ref(blocks, okb));
      const okRef = (
        ((!(okt === null)) &&
          al_equal(xaAirOptLicmOpstr(xaAirTermOp(okt)), "jump") &&
          (xaListLen(xaAirTermArgs(okt)) === 1n))
          ? head(xaAirTermArgs(okt))
          : null
      );
      const okArg = (((!(okRef === null)) && (xaListLen(nth(2n, okRef)) === 1n)) ? head(nth(2n, okRef)) : null);
      const okBoxP = (
        al_bool((!(okArg === null))) &&
        (
          al_equal(xaAirOptLoopDefOp(okArg, fx), "l.fix.word") &&
          al_equal(xaAirOptLoopDefArgs(okArg, fx), [shOp])
        )
      );
      const jbid = (al_truthy(okBoxP) ? (blkidx.get(nth(1n, okRef)) ?? null) : null);
      const jblk = (numberp(jbid) ? al_vec_ref(blocks, jbid) : null);
      const jps = ((jblk === null) ? null : xaAirBlkParams(jblk));
      const jterm = ((jblk === null) ? null : xaAirBlkTerm(jblk));
      const jargs = ((jterm === null) ? null : xaAirTermArgs(jterm));
      if ((!((!(jblk === null)) &&
        (xaListLen(jps) === 1n) &&
        (!(jterm === null)) &&
        al_equal(xaAirOptLicmOpstr(xaAirTermOp(jterm)), "br") &&
        al_equal(nth(1n, nth(1n, jargs)), xaAirBlkName(lblk)) &&
        al_truthy(xaAirOptLvTrapBlkP((blkidx.get(nth(1n, nth(2n, jargs))) ?? null), blocks))))) {
        return null;
      } else {
        const rvar = xaAirOptLvFindValBits(xaAirBlkInsts(jblk), 0n, al_len(xaAirBlkInsts(jblk)), nth(0n, head(jps)));
        if (((rvar === null) || (!(al_truthy(xaAirOptLvFixTagCondP(nth(0n, jargs), rvar, fx)))))) {
          return null;
        } else {
          return xaAirOptLvFindRedParam(xaAirBlkParams(al_vec_ref(blocks, al_vec_ref(lp, 0n))), 0n, lp, iv, fx, [src, rvar]);
        }
      }
    }
  }
}

/** True when block id `bid` is a cold trap block (single `trap` terminator, no instructions). */
export function xaAirOptLvTrapBlkP(bid: unknown, blocks: unknown): unknown {
  if ((!numberp(bid))) {
    return null;
  } else {
    const blk = al_vec_ref(blocks, bid);
    const term = xaAirBlkTerm(blk);
    return (
      al_bool((al_len(xaAirBlkInsts(blk)) === 0n)) &&
      (al_bool((!(term === null))) && al_equal(xaAirOptLicmOpstr(xaAirTermOp(term)), "trap"))
    );
  }
}

/** Finds `(l.val.bits vn)` in `insts[i..n)` and returns its `(var dst)` operand, or nil. */
export function xaAirOptLvFindValBits(insts: unknown, i: bigint, n: bigint, vn: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else {
    const ins = al_vec_ref(insts, i);
    if ((al_equal(xaAirOptLicmOpstr(xaAirInstOp(ins)), "l.val.bits") &&
      al_equal(head(xaAirInstArgs(ins)), [sym("var"), vn]))) {
      return [sym("var"), nth(0n, head(xaAirInstDsts(ins)))];
    } else {
      return xaAirOptLvFindValBits(insts, al_wrap((i + 1n)), n, vn);
    }
  }
}

/** Emits the 2-wide `v2i64` integer reduction loop in front of `lp`: returns `(new-fn . vhdr-name)` or nil. */
export function xaAirOptLvEmitI64Red(fn: unknown, fx: unknown, lp: unknown, iv: unknown, spec: unknown): unknown {
  const dk = xaAirOptLoopDisp(lp, fx, new Map());
  const am = al_vec_ref(dk, 2n);
  const pr = xaAirOptLvPreRange(lp, iv, fx, dk, 2n);
  const msrc = (
    (pr === null)
      ? null
      : xaAirOptLoopMat(al_vec_ref(spec, 0n), lp, fx, am, al_vec_ref(pr, 4n), 0n)
  );
  if ((msrc === null)) {
    return null;
  } else {
    const cl = xaAirOptLvChkLen(head(msrc), 3n, al_vec_ref(pr, 3n), tail(msrc), fx);
    const rop = al_vec_ref(spec, 1n);
    const chk61 = al_vec_ref(spec, 4n);
    const idv = (al_equal(rop, "l.and") ? -1n : 0n);
    const vid = xaAirOptLoopEmit(
      tail(cl),
      "lv_vi",
      [sym("vec"), "i64", 2n],
      "v.broadcast",
      [[sym("imm-type"), [sym("vec"), "i64", 2n]], [sym("imm-i"), idv]],
      fx
    );
    const vb = (
      al_truthy(chk61)
        ? xaAirOptLoopEmit(
          tail(vid),
          "lv_vb",
          [sym("vec"), "i64", 2n],
          "v.broadcast",
          [[sym("imm-type"), [sym("vec"), "i64", 2n]], [sym("imm-i"), 1152921504606846976n]],
          fx
        )
        : cons(null, tail(vid))
    );
    const vz = (
      al_truthy(chk61)
        ? xaAirOptLoopEmit(
          tail(vb),
          "lv_vz",
          [sym("vec"), "i64", 2n],
          "v.broadcast",
          [[sym("imm-type"), [sym("vec"), "i64", 2n]], [sym("imm-i"), 0n]],
          fx
        )
        : cons(null, tail(vb))
    );
    const all = xaAirOptLoopAll(cons(head(cl), al_vec_ref(pr, 0n)), tail(vz), fx);
    const tk0 = al_vec_ref(tail(all), 1n);
    const vbNm = xaAirOptLoopFreshBlk(al_vec_ref(lp, 5n), "_vb", 0n, al_vec_ref(fx, 1n), tk0);
    const veNm = xaAirOptLoopFreshBlk(al_vec_ref(lp, 5n), "_ve", 0n, al_vec_ref(fx, 1n), mapPut(tk0, vbNm, true));
    const vaNm = xaAirOptLicmFresh("lv_va", "_", 0n, al_vec_ref(fx, 2n), mapPut(mapPut(tk0, vbNm, true), veNm, true));
    const voNm = (
      al_truthy(chk61)
        ? xaAirOptLicmFresh(
          "lv_vo",
          "_",
          0n,
          al_vec_ref(fx, 2n),
          mapPut(mapPut(mapPut(tk0, vbNm, true), veNm, true), vaNm, true)
        )
        : null
    );
    const eps = (
      al_truthy(chk61)
        ? [[vaNm, [sym("vec"), "i64", 2n]], [voNm, [sym("vec"), "i64", 2n]]]
        : [[vaNm, [sym("vec"), "i64", 2n]]]
    );
    const tk1 = (
      al_truthy(chk61)
        ? mapPut(mapPut(mapPut(mapPut(tk0, vbNm, true), veNm, true), vaNm, true), voNm, true)
        : mapPut(mapPut(mapPut(tk0, vbNm, true), veNm, true), vaNm, true)
    );
    const vh = xaAirOptLvMkVhdr(lp, iv, fx, al_vec_ref(pr, 1n), eps, vbNm, veNm, tk1);
    const vbody = xaAirOptLvI64RedBody(vbNm, nth(1n, vh), nth(2n, vh), nth(3n, vh), nth(4n, vh), head(msrc), head(vb), iv, spec, fx, nth(5n, vh));
    const dps = xaAirOptLoopParamVars(al_vec_ref(dk, 1n), null);
    const vexit = xaAirOptLvI64RedExit(veNm, lp, nth(2n, vh), nth(3n, vh), dps, iv, spec, fx, tail(vbody));
    const initE = (al_truthy(chk61) ? [head(vid), head(vz)] : [head(vid)]);
    const dterm = xaAirMkTerm(
      "br",
      [
        head(all),
        [sym("blk-ref"), nth(1n, vh), append(dps, initE)],
        [sym("blk-ref"), al_vec_ref(lp, 5n), dps]
      ],
      null,
      null
    );
    const dblk = xaAirOptLoopDispBlk(dk, tail(all), dterm);
    return cons(
      xaAirOptLoopAssemble(
        fn,
        fx,
        lp,
        new Map(),
        [dblk, nth(0n, vh), head(vbody), vexit],
        al_vec_ref(dk, 0n)
      ),
      nth(1n, vh)
    );
  }
}

/** Builds the 2-wide `v2i64` loop body block for `i64-vec` reduction: returns `(blk . taken)`. */
export function xaAirOptLvI64RedBody(vbNm: unknown, vhNm: unknown, hvars: unknown, evars: unknown, xv: unknown, msrc: unknown, vbias: unknown, iv: unknown, spec: unknown, fx: unknown, taken: unknown): unknown {
  const ms0 = xaAirOptLoopMs(taken);
  const boff = (
    al_truthy(al_vec_ref(iv, 2n))
      ? xaAirOptLoopEmit(ms0, "lv_of", "i64", "l.add", [xv, [sym("imm-i"), 11n]], fx)
      : (() => {
        const sh = xaAirOptLoopEmit(ms0, "lv_sh", "i64", "l.shl", [xv, [sym("imm-i"), 3n]], fx);
        return xaAirOptLoopEmit(tail(sh), "lv_of", "i64", "l.add", [head(sh), [sym("imm-i"), 11n]], fx);
      })()
  );
  const ld = xaAirOptLoopEmit(
    tail(boff),
    "lv_ld",
    [sym("vec"), "i64", 2n],
    "v.load",
    [[sym("imm-type"), [sym("vec"), "i64", 2n]], msrc, head(boff)],
    fx
  );
  const vop = xaAirOptLvRedVop(al_vec_ref(spec, 1n));
  const va2 = xaAirOptLoopEmit(tail(ld), "lv_va", [sym("vec"), "i64", 2n], vop, [nth(0n, evars), head(ld)], fx);
  const vo2 = (
    al_truthy(al_vec_ref(spec, 4n))
      ? (() => {
        const bt = xaAirOptLoopEmit(tail(va2), "lv_bt", [sym("vec"), "i64", 2n], "v.add", [head(ld), vbias], fx);
        return xaAirOptLoopEmit(tail(bt), "lv_vo", [sym("vec"), "i64", 2n], "v.or", [nth(1n, evars), head(bt)], fx);
      })()
      : cons(null, tail(va2))
  );
  const in_ = xaAirOptLvStepIv(xv, iv, 2n, tail(vo2), fx);
  const args1 = xaAirOptLvSetNth(hvars, al_vec_ref(iv, 0n), head(in_), 0n, null);
  const eargs = (al_truthy(al_vec_ref(spec, 4n)) ? [head(va2), head(vo2)] : [head(va2)]);
  const blk = xaAirMkBlk(
    -1n,
    vbNm,
    null,
    xaAirListToVec(reverse(al_vec_ref(tail(in_), 0n))),
    xaAirOptLoopJump([sym("blk-ref"), vhNm, append(args1, eargs)]),
    null
  );
  return cons(blk, al_vec_ref(tail(in_), 1n));
}

/** Builds the `v2i64` horizontal reduction + optional 61-bit trap-check exit block jumping to scalar `H`. */
export function xaAirOptLvI64RedExit(veNm: unknown, lp: unknown, hvars: unknown, evars: unknown, dps: unknown, iv: unknown, spec: unknown, fx: unknown, taken: unknown): unknown {
  const hps = xaAirBlkParams(al_vec_ref(al_vec_ref(fx, 0n), al_vec_ref(lp, 0n)));
  const r = xaAirOptLoopNameVals(hps, fx, new Map(), taken);
  const eps0 = xaAirOptLoopRenParams(hps, head(r), null);
  const hvs = xaAirOptLoopParamVars(eps0, null);
  const vaN = xaAirOptLicmFresh("lv_ea", "_", 0n, al_vec_ref(fx, 2n), tail(r));
  const tk1 = mapPut(tail(r), vaN, true);
  const voN = (
    al_truthy(al_vec_ref(spec, 4n))
      ? xaAirOptLicmFresh("lv_eo", "_", 0n, al_vec_ref(fx, 2n), tk1)
      : null
  );
  const tk2 = (al_truthy(al_vec_ref(spec, 4n)) ? mapPut(tk1, voN, true) : tk1);
  const epx = (
    al_truthy(al_vec_ref(spec, 4n))
      ? [[vaN, [sym("vec"), "i64", 2n]], [voN, [sym("vec"), "i64", 2n]]]
      : [[vaN, [sym("vec"), "i64", 2n]]]
  );
  const ms0 = xaAirOptLoopMs(tk2);
  const rop = al_vec_ref(spec, 1n);
  const e0 = xaAirOptLoopEmit(
    ms0,
    "lv_e0",
    "i64",
    "v.extract",
    [[sym("imm-type"), "i64"], [sym("var"), vaN], [sym("imm-i"), 0n]],
    fx
  );
  const e1 = xaAirOptLoopEmit(
    tail(e0),
    "lv_e1",
    "i64",
    "v.extract",
    [[sym("imm-type"), "i64"], [sym("var"), vaN], [sym("imm-i"), 1n]],
    fx
  );
  const rd = xaAirOptLoopEmit(tail(e1), "lv_rd", "i64", rop, [head(e0), head(e1)], fx);
  const aidx = al_vec_ref(spec, 2n);
  const av = nth(aidx, hvs);
  const comb = (
    al_truthy(al_vec_ref(spec, 3n))
      ? (() => {
        const r8 = xaAirOptLoopEmit(tail(rd), "lv_r8", "i64", "l.shl", [head(rd), [sym("imm-i"), 3n]], fx);
        const ab = xaAirOptLoopEmit(tail(r8), "lv_ab", "i64", "l.val.bits", [av], fx);
        const ac = xaAirOptLoopEmit(tail(ab), "lv_ac", "i64", rop, [head(ab), head(r8)], fx);
        return xaAirOptLoopEmit(tail(ac), "lv_af", "val", "l.fix.word", [head(ac)], fx);
      })()
      : xaAirOptLoopEmit(tail(rd), "lv_ac", "i64", rop, [av, head(rd)], fx)
  );
  const remArgs = xaAirOptLvSetNth(hvs, aidx, head(comb), 0n, null);
  if ((!(al_truthy(al_vec_ref(spec, 4n))))) {
    return xaAirMkBlk(
      -1n,
      veNm,
      append(eps0, epx),
      xaAirListToVec(reverse(al_vec_ref(tail(comb), 0n))),
      xaAirOptLoopJump([sym("blk-ref"), al_vec_ref(lp, 5n), remArgs]),
      null
    );
  } else {
    const o0 = xaAirOptLoopEmit(
      tail(comb),
      "lv_o0",
      "i64",
      "v.extract",
      [[sym("imm-type"), "i64"], [sym("var"), voN], [sym("imm-i"), 0n]],
      fx
    );
    const o1 = xaAirOptLoopEmit(
      tail(o0),
      "lv_o1",
      "i64",
      "v.extract",
      [[sym("imm-type"), "i64"], [sym("var"), voN], [sym("imm-i"), 1n]],
      fx
    );
    const oo = xaAirOptLoopEmit(tail(o1), "lv_oo", "i64", "l.or", [head(o0), head(o1)], fx);
    const om = xaAirOptLoopEmit(
      tail(oo),
      "lv_om",
      "i64",
      "l.and",
      [head(oo), [sym("imm-i"), -2305843009213693952n]],
      fx
    );
    const ok = xaAirOptLoopEmit(tail(om), "lv_ok", "b1", "l.eq", [head(om), [sym("imm-i"), 0n]], fx);
    return xaAirMkBlk(
      -1n,
      veNm,
      append(eps0, epx),
      xaAirListToVec(reverse(al_vec_ref(tail(ok), 0n))),
      xaAirMkTerm(
        "br",
        [head(ok), [sym("blk-ref"), al_vec_ref(lp, 5n), remArgs], [sym("blk-ref"), al_vec_ref(lp, 5n), dps]],
        null,
        null
      ),
      null
    );
  }
}

/** Maps scalar elementwise op to SIMD op for element type `ety`, or nil. */
export function xaAirOptLvMapVop(op: unknown, ety: unknown): unknown {
  if (al_equal(ety, "f64")) {
    if (al_equal(op, "l.fadd")) {
      return "v.add";
    } else if (al_equal(op, "l.fsub")) {
      return "v.sub";
    } else if (al_equal(op, "l.fmul")) {
      return "v.mul";
    } else {
      return null;
    }
  } else if (al_equal(ety, "i64")) {
    if (al_equal(op, "l.add")) {
      return "v.add";
    } else if (al_equal(op, "l.sub")) {
      return "v.sub";
    } else if (al_equal(op, "l.xor")) {
      return "v.xor";
    } else if (al_equal(op, "l.and")) {
      return "v.and";
    } else if (al_equal(op, "l.or")) {
      return "v.or";
    } else {
      return null;
    }
  } else if (al_equal(ety, "i8")) {
    if (al_equal(op, "l.xor")) {
      return "v.xor";
    } else if (al_equal(op, "l.and")) {
      return "v.and";
    } else if (al_equal(op, "l.or")) {
      return "v.or";
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/**
 * Matches one leaf of an elementwise map expression: `('vec base-op)` for a contiguous load or `('sc inv-op)` for a
 * loop-invariant scalar of type `ety`, else nil. For `i8`, requires leaf tagging to match `tag-p`.
 */
export function xaAirOptLvMapLeaf(a: unknown, ety: unknown, kind: unknown, sc: bigint, tagP: unknown, lp: unknown, iv: unknown, fx: unknown): unknown {
  if (al_equal(ety, "i8")) {
    const bo = xaAirOptLvByteOp(a, kind, 11n, lp, iv, fx);
    if (((!(bo === null)) && al_equal(tail(bo), tagP))) {
      return [sym("vec"), head(bo)];
    } else {
      return null;
    }
  } else {
    const b = xaAirOptLvLoadxOp(a, ety, sc, 11n, kind, lp, iv, fx);
    if ((!(b === null))) {
      return [sym("vec"), b];
    } else if ((((!al_truthy(xaAirOptLicmVarP(a))) ||
        al_equal(xaAirOptLicmTypeOf(nth(1n, a), al_vec_ref(fx, 2n)), ety)) &&
      al_truthy(xaAirOptLoopInvP(a, lp, fx)))) {
      return [sym("sc"), a];
    } else {
      return null;
    }
  }
}

/**
 * Matches an elementwise map expression tree (depth <= 2, e.g. `a[i] op b[i]` or `alpha * a[i] + b[i]`): returns
 * `('bin vop lhs rhs)` or `('axpy a-vec b-vec alpha-sc mul-swap add-swap)`, or nil.
 */
export function xaAirOptLvMapExpr(val: unknown, ety: unknown, kind: unknown, sc: bigint, lp: unknown, iv: unknown, fx: unknown): unknown {
  const trP = (al_equal(ety, "i8") && al_equal(xaAirOptLoopDefOp(val, fx), "l.trunc"));
  const ta = (al_truthy(trP) ? nth(1n, xaAirOptLoopDefArgs(val, fx)) : val);
  const tagP = (
    al_truthy(trP)
      ? (
        al_equal(xaAirOptLoopDefOp(ta, fx), "l.sar") &&
        al_equal(nth(1n, xaAirOptLoopDefArgs(ta, fx)), [sym("imm-i"), 3n])
      )
      : null
  );
  const v0 = (al_truthy(tagP) ? nth(0n, xaAirOptLoopDefArgs(ta, fx)) : ta);
  const op = xaAirOptLoopDefOp(v0, fx);
  const vop = xaAirOptLvMapVop(op, ety);
  const args = xaAirOptLoopDefArgs(v0, fx);
  if (((vop === null) || (!(xaListLen(args) === 2n)))) {
    return null;
  } else {
    const l0 = xaAirOptLvMapLeaf(nth(0n, args), ety, kind, sc, tagP, lp, iv, fx);
    const l1 = xaAirOptLvMapLeaf(nth(1n, args), ety, kind, sc, tagP, lp, iv, fx);
    if (((!(l0 === null)) &&
      (!(l1 === null)) &&
      (al_eq(head(l0), sym("vec")) || al_eq(head(l1), sym("vec"))))) {
      return [sym("bin"), vop, l0, l1];
    } else if ((al_equal(ety, "f64") &&
      al_equal(op, "l.fadd") &&
      (!(l1 === null)) &&
      al_eq(head(l1), sym("vec")))) {
      return xaAirOptLvMatchAxpy(nth(0n, args), nth(1n, l1), null, lp, iv, fx);
    } else if ((al_equal(ety, "f64") &&
      al_equal(op, "l.fadd") &&
      (!(l0 === null)) &&
      al_eq(head(l0), sym("vec")))) {
      return xaAirOptLvMatchAxpy(nth(1n, args), nth(1n, l0), true, lp, iv, fx);
    } else {
      return null;
    }
  }
}

/**
 * Matches `fmul(alpha, a[i])` or `fmul(a[i], alpha)` inside `fadd(..., b[i])`, preserving scalar operand order for
 * IEEE-754 NaN payload parity: returns `('axpy a b alpha mul-swap add-swap)` or nil.
 */
export function xaAirOptLvMatchAxpy(mulOp: unknown, bVec: unknown, addSwap: unknown, lp: unknown, iv: unknown, fx: unknown): unknown {
  if ((!(al_equal(xaAirOptLoopDefOp(mulOp, fx), "l.fmul")))) {
    return null;
  } else {
    const ma = xaAirOptLoopDefArgs(mulOp, fx);
    const m0 = xaAirOptLvMapLeaf(nth(0n, ma), "f64", "f64-vec", 8n, null, lp, iv, fx);
    const m1 = xaAirOptLvMapLeaf(nth(1n, ma), "f64", "f64-vec", 8n, null, lp, iv, fx);
    if (((!(m0 === null)) &&
      (!(m1 === null)) &&
      al_eq(head(m0), sym("vec")) &&
      al_eq(head(m1), sym("sc")))) {
      return [sym("axpy"), nth(1n, m0), bVec, nth(1n, m1), null, addSwap];
    } else if (((!(m0 === null)) &&
      (!(m1 === null)) &&
      al_eq(head(m1), sym("vec")) &&
      al_eq(head(m0), sym("sc")))) {
      return [sym("axpy"), nth(1n, m1), bVec, nth(1n, m0), true, addSwap];
    } else {
      return null;
    }
  }
}

/** Finds the unique `l.storex` instruction inside blocks `bids`: returns `(blk-id . inst)` or nil if != 1 storex. */
export function xaAirOptLvFindStorex(bids: unknown, blocks: unknown, found: unknown): unknown {
  if ((bids === null)) {
    return found;
  } else {
    const blk = al_vec_ref(blocks, head(bids));
    const r = xaAirOptLvFindStorexInsts(xaAirBlkInsts(blk), 0n, al_len(xaAirBlkInsts(blk)), head(bids), found);
    if (al_eq(r, sym("many"))) {
      return null;
    } else {
      return xaAirOptLvFindStorex(tail(bids), blocks, r);
    }
  }
}

/** Scans insts[i..n) for `l.storex`, returning 'many if more than one is found. */
export function xaAirOptLvFindStorexInsts(insts: unknown, i: bigint, n: bigint, bid: unknown, found: unknown): unknown {
  if ((i >= n)) {
    return found;
  } else {
    const ins = al_vec_ref(insts, i);
    if (al_equal(xaAirOptLicmOpstr(xaAirInstOp(ins)), "l.storex")) {
      if ((found === null)) {
        return xaAirOptLvFindStorexInsts(insts, al_wrap((i + 1n)), n, bid, cons(bid, ins));
      } else {
        return sym("many");
      }
    } else {
      return xaAirOptLvFindStorexInsts(insts, al_wrap((i + 1n)), n, bid, found);
    }
  }
}

/**
 * Recognizes an elementwise map loop (`f64-vec`, `u8-vec`, or direct `i64-vec`, either 1-block pure store or
 * `pwf`-guarded FBIP loop): returns `#(ety kind sc lanes dst-op dst-idx pwf-idx expr)` or nil.
 */
export function xaAirOptLvMatchMap(lp: unknown, iv: unknown, fx: unknown): unknown {
  const blocks = al_vec_ref(fx, 0n);
  const bids = al_vec_ref(lp, 2n);
  const st = xaAirOptLvFindStorex(bids, blocks, null);
  if ((st === null)) {
    return null;
  } else {
    const sins = tail(st);
    const sargs = xaAirInstArgs(sins);
    const ety = (
      ((xaListLen(sargs) === 6n) &&
        pairp(nth(0n, sargs)) &&
        al_eq(head(nth(0n, sargs)), sym("imm-type")))
        ? al_str(nth(1n, nth(0n, sargs)))
        : null
    );
    const sc = (al_equal(ety, "f64") ? 8n : (al_equal(ety, "i64") ? 8n : (al_equal(ety, "i8") ? 1n : 0n)));
    const kind = (al_equal(ety, "f64") ? "f64-vec" : (al_equal(ety, "i64") ? "i64-vec" : (al_equal(ety, "i8") ? "u8-vec" : null)));
    const lanes = (al_equal(ety, "i8") ? 16n : 2n);
    const dstop = ((sc > 0n) ? nth(1n, sargs) : null);
    const hps = xaAirBlkParams(al_vec_ref(blocks, al_vec_ref(lp, 0n)));
    if ((!((sc > 0n) &&
      al_equal(xaAirOptLoopImm(nth(4n, sargs)), 11n) &&
      al_truthy(xaAirOptLvIdxOkP(nth(2n, sargs), xaAirOptLoopImm(nth(3n, sargs)), sc, iv, fx)) &&
      al_truthy(xaAirOptLicmVarP(dstop)) &&
      al_truthy(xaAirOptLoopKindP(xaAirOptLicmFactsOf(nth(1n, dstop), al_vec_ref(fx, 2n)), kind))))) {
      return null;
    } else {
      const didx = xaAirOptLoopParamIdx(hps, nth(1n, dstop), 0n);
      const pwfIdx = xaAirOptLvFindPwfIdx(hps, 0n, xaAirBlkAttrs(al_vec_ref(blocks, al_vec_ref(lp, 0n))));
      const okIdxs = (((didx >= 0n) && (pwfIdx >= 0n)) ? [didx, pwfIdx] : ((didx >= 0n) ? [didx] : null));
      const dstOk = al_or(
        (
          al_truthy(xaAirOptLoopInvP(dstop, lp, fx))
            ? ((xaListLen(bids) === 2n) ? xaAirOptLvBodySafeMapP(bids, blocks) : null)
            : null
        ),
        () => ((didx >= 0n) ? xaAirOptLvPwfStoreOkP(head(st), nth(1n, dstop), lp, fx) : null)
      );
      const expr = (
        (al_truthy(dstOk) &&
          al_truthy(xaAirOptLvOtherInvP(hps, 0n, al_vec_ref(iv, 0n), okIdxs, lp, fx)))
          ? xaAirOptLvMapExpr(nth(5n, sargs), ety, kind, sc, lp, iv, fx)
          : null
      );
      if ((expr === null)) {
        return null;
      } else {
        return [ety, kind, sc, lanes, dstop, didx, pwfIdx, expr];
      }
    }
  }
}

/** Index of the `pwf` header parameter named by `(pwfc-<name>)` attribute, or -1. */
export function xaAirOptLvFindPwfIdx(hps: unknown, k: bigint, attrs: unknown): unknown {
  if ((hps === null)) {
    return -1n;
  } else if (al_truthy(xaAirOptLicmTagP(attrs, ("pwfc-" + nth(0n, head(hps)))))) {
    return k;
  } else {
    return xaAirOptLvFindPwfIdx(tail(hps), al_wrap((k + 1n)), attrs);
  }
}

/**
 * Verifies that a `pwf`-guarded store block `sbid` jumps to the latch passing `(dst, 1)`, and that the non-cold
 * body has no calls other than `rt_w1d_vec_writable`.
 */
export function xaAirOptLvPwfStoreOkP(sbid: unknown, dnm: unknown, lp: unknown, fx: unknown): unknown {
  const blocks = al_vec_ref(fx, 0n);
  const sblk = al_vec_ref(blocks, sbid);
  const sterm = xaAirBlkTerm(sblk);
  const sargs = ((sterm === null) ? null : xaAirTermArgs(sterm));
  const lbid = al_vec_ref(lp, 3n);
  const lblk = al_vec_ref(blocks, lbid);
  return (
    (!(sterm === null))
      ? (
        al_equal(xaAirOptLicmOpstr(xaAirTermOp(sterm)), "jump")
          ? (
            (xaListLen(sargs) === 1n)
              ? (
                al_equal(nth(1n, head(sargs)), xaAirBlkName(lblk))
                  ? (
                    (al_equal(nth(2n, head(sargs)), [[sym("var"), dnm]]) ||
                      al_equal(nth(2n, head(sargs)), [[sym("var"), dnm], [sym("imm-i"), 1n]]))
                      ? xaAirOptLvBodySafeMapP(al_vec_ref(lp, 2n), blocks)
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

/** True when every non-cold block in `bids` has no calls other than `rt_w1d_vec_writable` and no allocations. */
export function xaAirOptLvBodySafeMapP(bids: unknown, blocks: unknown): unknown {
  if ((bids === null)) {
    return true;
  } else {
    const blk = al_vec_ref(blocks, head(bids));
    if ((al_truthy(xaAirOptLicmTagP(xaAirBlkAttrs(blk), "cold")) ||
      al_truthy(xaAirOptLvSafeMapInstsP(xaAirBlkInsts(blk), 0n, al_len(xaAirBlkInsts(blk)))))) {
      return xaAirOptLvBodySafeMapP(tail(bids), blocks);
    } else {
      return null;
    }
  }
}

/** Tail-recursive instruction check for xa-air-opt-lv-body-safe-map-p. */
export function xaAirOptLvSafeMapInstsP(insts: unknown, i: bigint, n: bigint): unknown {
  if ((i >= n)) {
    return true;
  } else {
    const ins = al_vec_ref(insts, i);
    const op = xaAirOptLicmOpstr(xaAirInstOp(ins));
    if ((al_eq(xaAirOptLicmOpClass(op), sym("pure")) ||
      al_truthy(xaAirOptLvCmpOpP(op)) ||
      al_equal(op, "l.load") ||
      al_equal(op, "l.loadx") ||
      al_equal(op, "l.storex") ||
      al_equal(op, "l.tc.load") ||
      (al_equal(op, "call.rt") &&
        al_equal(xaAirVCalleeName(xaAirInstArgs(ins)), "rt_w1d_vec_writable")))) {
      return xaAirOptLvSafeMapInstsP(insts, al_wrap((i + 1n)), n);
    } else {
      return null;
    }
  }
}

/** Collects all source vector operands referenced by a map expression `expr`. */
export function xaAirOptLvExprVecs(expr: unknown): unknown {
  if (al_eq(head(expr), sym("axpy"))) {
    return [nth(1n, expr), nth(2n, expr)];
  } else {
    const l0 = nth(2n, expr);
    const l1 = nth(3n, expr);
    return append(
      (al_eq(head(l0), sym("vec")) ? [nth(1n, l0)] : null),
      (al_eq(head(l1), sym("vec")) ? [nth(1n, l1)] : null)
    );
  }
}

/**
 * Materializes all source vectors and emits bounds + pointer-disjointness (`dst != src`) checks: returns
 * `(list mat-vecs conds state)` or nil.
 */
export function xaAirOptLvMatSrcs(srcs: unknown, dstBits: unknown, uhi: unknown, lp: unknown, fx: unknown, am: unknown, ms: unknown, mvs: unknown, conds: unknown): unknown {
  if ((srcs === null)) {
    return [reverse(mvs), conds, ms];
  } else {
    const r = xaAirOptLoopMat(head(srcs), lp, fx, am, ms, 0n);
    if ((r === null)) {
      return null;
    } else {
      const cl = xaAirOptLvChkLen(head(r), 3n, uhi, tail(r), fx);
      const sb = xaAirOptLoopEmit(tail(cl), "lv_sb", "i64", "l.val.bits", [head(r)], fx);
      const cd = xaAirOptLoopEmit(tail(sb), "lv_dj", "b1", "l.ne", [dstBits, head(sb)], fx);
      return xaAirOptLvMatSrcs(tail(srcs), dstBits, uhi, lp, fx, am, tail(cd), cons(head(r), mvs), cons(head(cl), cons(head(cd), conds)));
    }
  }
}

/** Emits FBIP writability checks (`sandbox != 2` and `rt_w1d_vec_writable`) when `didx >= 0`: returns `(conds . state)`. */
export function xaAirOptLvMapWrChks(didx: bigint, mdst: unknown, ms: unknown, fx: unknown, conds: unknown): unknown {
  if ((didx < 0n)) {
    return cons(conds, ms);
  } else {
    const sb = xaAirOptLoopEmit(
      ms,
      "lv_sb",
      "i64",
      "l.tc.load",
      [[sym("imm-type"), "i64"], [sym("imm-sym"), "sandbox"]],
      fx
    );
    const csb = xaAirOptLoopEmit(tail(sb), "lv_ns", "b1", "l.ne", [head(sb), [sym("imm-i"), 2n]], fx);
    const db0 = xaAirOptLoopEmit(tail(csb), "lv_d0", "i64", "l.val.bits", [mdst], fx);
    const dp = xaAirOptLoopEmit(tail(db0), "lv_dp", "i64", "l.sub", [head(db0), [sym("imm-i"), 5n]], fx);
    const wr = xaAirOptLoopEmit(
      tail(dp),
      "lv_wr",
      "i64",
      "call.rt",
      [[sym("imm-sym"), "rt_w1d_vec_writable"], head(dp)],
      fx
    );
    const cwr = xaAirOptLoopEmit(tail(wr), "lv_cw", "b1", "l.ne", [head(wr), [sym("imm-i"), 0n]], fx);
    return cons(cons(head(csb), cons(head(cwr), conds)), tail(cwr));
  }
}

/** Emits the 128-bit SIMD elementwise map loop in front of `lp`: returns `(new-fn . vhdr-name)` or nil. */
export function xaAirOptLvEmitMap(fn: unknown, fx: unknown, lp: unknown, iv: unknown, spec: unknown): unknown {
  const dk = xaAirOptLoopDisp(lp, fx, new Map());
  const am = al_vec_ref(dk, 2n);
  const lanes = al_vec_ref(spec, 3n);
  const pr = xaAirOptLvPreRange(lp, iv, fx, dk, lanes);
  const didx = al_vec_ref(spec, 5n);
  const mdst = ((pr === null) ? null : ((didx >= 0n) ? cons((am.get(nth(1n, al_vec_ref(spec, 4n))) ?? null), al_vec_ref(pr, 4n)) : xaAirOptLoopMat(al_vec_ref(spec, 4n), lp, fx, am, al_vec_ref(pr, 4n), 0n)));
  if ((mdst === null)) {
    return null;
  } else {
    const wc = xaAirOptLvMapWrChks(didx, head(mdst), tail(mdst), fx, al_vec_ref(pr, 0n));
    const cdl = xaAirOptLvChkLen(head(mdst), 3n, al_vec_ref(pr, 3n), tail(wc), fx);
    const db = xaAirOptLoopEmit(tail(cdl), "lv_db", "i64", "l.val.bits", [head(mdst)], fx);
    const sr = xaAirOptLvMatSrcs(xaAirOptLvExprVecs(al_vec_ref(spec, 7n)), head(db), al_vec_ref(pr, 3n), lp, fx, am, tail(db), null, cons(head(cdl), head(wc)));
    if ((sr === null)) {
      return null;
    } else {
      return xaAirOptLvEmitMapBuild(fn, fx, lp, iv, spec, dk, pr, head(mdst), nth(0n, sr), nth(1n, sr), nth(2n, sr));
    }
  }
}

/** Second half of xa-air-opt-lv-emit-map: broadcasts any scalar operand, builds `vhdr`, `vbody`, and dispatch `dblk`. */
export function xaAirOptLvEmitMapBuild(fn: unknown, fx: unknown, lp: unknown, iv: unknown, spec: unknown, dk: unknown, pr: unknown, mdst: unknown, msrcs: unknown, conds: unknown, ms: unknown): unknown {
  const ety = al_vec_ref(spec, 0n);
  const lanes = al_vec_ref(spec, 3n);
  const vty = [sym("vec"), ety, lanes];
  const expr = al_vec_ref(spec, 7n);
  const scOp = (al_eq(head(expr), sym("axpy")) ? nth(3n, expr) : (al_eq(head(nth(2n, expr)), sym("sc")) ? nth(1n, nth(2n, expr)) : (al_eq(head(nth(3n, expr)), sym("sc")) ? nth(1n, nth(3n, expr)) : null)));
  const msc = ((scOp === null) ? cons(null, ms) : xaAirOptLoopMat(scOp, lp, fx, al_vec_ref(dk, 2n), ms, 0n));
  if ((msc === null)) {
    return null;
  } else {
    const vsc = (
      (scOp === null)
        ? cons(null, tail(msc))
        : xaAirOptLoopEmit(tail(msc), "lv_vs", vty, "v.broadcast", [[sym("imm-type"), vty], head(msc)], fx)
    );
    const all = xaAirOptLoopAll(conds, tail(vsc), fx);
    const tk0 = al_vec_ref(tail(all), 1n);
    const vbNm = xaAirOptLoopFreshBlk(al_vec_ref(lp, 5n), "_vb", 0n, al_vec_ref(fx, 1n), tk0);
    const vh = xaAirOptLvMkVhdr(lp, iv, fx, al_vec_ref(pr, 1n), null, vbNm, null, mapPut(tk0, vbNm, true));
    const vbody = xaAirOptLvMapBody(vbNm, nth(1n, vh), nth(2n, vh), nth(4n, vh), mdst, msrcs, head(vsc), iv, spec, vty, fx, nth(5n, vh));
    const dps = xaAirOptLoopParamVars(al_vec_ref(dk, 1n), null);
    const pwfIdx = al_vec_ref(spec, 6n);
    const vhArgs = ((pwfIdx >= 0n) ? xaAirOptLvSetNth(dps, pwfIdx, [sym("imm-i"), 1n], 0n, null) : dps);
    const dterm = xaAirMkTerm(
      "br",
      [head(all), [sym("blk-ref"), nth(1n, vh), vhArgs], [sym("blk-ref"), al_vec_ref(lp, 5n), dps]],
      null,
      null
    );
    const dblk = xaAirOptLoopDispBlk(dk, tail(all), dterm);
    return cons(
      xaAirOptLoopAssemble(fn, fx, lp, new Map(), [dblk, nth(0n, vh), vbody], al_vec_ref(dk, 0n)),
      nth(1n, vh)
    );
  }
}

/** Builds the 128-bit SIMD elementwise map body block. */
export function xaAirOptLvMapBody(vbNm: unknown, vhNm: unknown, hvars: unknown, xv: unknown, mdst: unknown, msrcs: unknown, vsc: unknown, iv: unknown, spec: unknown, vty: unknown, fx: unknown, taken: unknown): unknown {
  const ms0 = xaAirOptLoopMs(taken);
  const sc = al_vec_ref(spec, 2n);
  const lanes = al_vec_ref(spec, 3n);
  const off = ((sc === 8n) ? (
    al_truthy(al_vec_ref(iv, 2n))
      ? xaAirOptLoopEmit(ms0, "lv_of", "i64", "l.add", [xv, [sym("imm-i"), 11n]], fx)
      : (() => {
        const sh = xaAirOptLoopEmit(ms0, "lv_sh", "i64", "l.shl", [xv, [sym("imm-i"), 3n]], fx);
        return xaAirOptLoopEmit(tail(sh), "lv_of", "i64", "l.add", [head(sh), [sym("imm-i"), 11n]], fx);
      })()
  ) : (() => {
    const u = (
      al_truthy(al_vec_ref(iv, 2n))
        ? xaAirOptLoopEmit(ms0, "lv_vu", "i64", "l.sar", [xv, [sym("imm-i"), 3n]], fx)
        : cons(xv, ms0)
    );
    return xaAirOptLoopEmit(tail(u), "lv_of", "i64", "l.add", [head(u), [sym("imm-i"), 11n]], fx);
  })());
  const expr = al_vec_ref(spec, 7n);
  const res = (
    al_eq(head(expr), sym("axpy"))
      ? (() => {
        const la = xaAirOptLoopEmit(
          tail(off),
          "lv_la",
          vty,
          "v.load",
          [[sym("imm-type"), vty], nth(0n, msrcs), head(off)],
          fx
        );
        const lb = xaAirOptLoopEmit(
          tail(la),
          "lv_lb",
          vty,
          "v.load",
          [[sym("imm-type"), vty], nth(1n, msrcs), head(off)],
          fx
        );
        const margs = (al_truthy(nth(4n, expr)) ? [vsc, head(la)] : [head(la), vsc]);
        const mp = xaAirOptLoopEmit(tail(lb), "lv_mp", vty, "v.mul", margs, fx);
        const aargs = (al_truthy(nth(5n, expr)) ? [head(lb), head(mp)] : [head(mp), head(lb)]);
        return xaAirOptLoopEmit(tail(mp), "lv_ad", vty, "v.add", aargs, fx);
      })()
      : (() => {
        const l0 = nth(2n, expr);
        const l1 = nth(3n, expr);
        const o0 = (
          al_eq(head(l0), sym("vec"))
            ? xaAirOptLoopEmit(
              tail(off),
              "lv_la",
              vty,
              "v.load",
              [[sym("imm-type"), vty], nth(0n, msrcs), head(off)],
              fx
            )
            : cons(vsc, tail(off))
        );
        const s1 = (al_eq(head(l0), sym("vec")) ? nth(1n, msrcs) : nth(0n, msrcs));
        const o1 = (
          al_eq(head(l1), sym("vec"))
            ? xaAirOptLoopEmit(tail(o0), "lv_lb", vty, "v.load", [[sym("imm-type"), vty], s1, head(off)], fx)
            : cons(vsc, tail(o0))
        );
        return xaAirOptLoopEmit(tail(o1), "lv_vr", vty, nth(1n, expr), [head(o0), head(o1)], fx);
      })()
  );
  const stIns = xaAirMkInst(null, "v.store", [[sym("imm-type"), vty], mdst, head(off), head(res)], null, null, null);
  const ms1 = [cons(stIns, al_vec_ref(tail(res), 0n)), al_vec_ref(tail(res), 1n), al_vec_ref(tail(res), 2n)];
  const in_ = xaAirOptLvStepIv(xv, iv, lanes, ms1, fx);
  const args1 = xaAirOptLvSetNth(hvars, al_vec_ref(iv, 0n), head(in_), 0n, null);
  return xaAirMkBlk(
    -1n,
    vbNm,
    null,
    xaAirListToVec(reverse(al_vec_ref(tail(in_), 0n))),
    xaAirOptLoopJump([sym("blk-ref"), vhNm, args1]),
    null
  );
}

/** True when every non-header successor of body blocks `bids` is either in `body` or a terminal `trap` block. */
export function xaAirOptLvClosedOrTrapP(bids: unknown, h: unknown, body: unknown, blocks: unknown, blkidx: unknown): unknown {
  if ((bids === null)) {
    return true;
  } else if ((head(bids) === h)) {
    return xaAirOptLvClosedOrTrapP(tail(bids), h, body, blocks, blkidx);
  } else if (al_truthy(xaAirOptLvRefsInOrTrapP(xaAirOptLoopBlkRefs(al_vec_ref(blocks, head(bids))), body, blocks, blkidx))) {
    return xaAirOptLvClosedOrTrapP(tail(bids), h, body, blocks, blkidx);
  } else {
    return null;
  }
}

/** True when every block reference targets either a body block or a terminal `trap` block. */
export function xaAirOptLvRefsInOrTrapP(refs: unknown, body: unknown, blocks: unknown, blkidx: unknown): unknown {
  if ((refs === null)) {
    return true;
  } else {
    const tid = (blkidx.get(nth(1n, head(refs))) ?? null);
    if ((numberp(tid) && (body.has(tid) || al_truthy(xaAirOptLvTrapBlkP(tid, blocks))))) {
      return xaAirOptLvRefsInOrTrapP(tail(refs), body, blocks, blkidx);
    } else {
      return null;
    }
  }
}

/** Attempts 128-bit SIMD auto-vectorization on one canonical unit-stride loop `lp`: returns `(new-fn . vhdr-name)` or nil. */
export function xaAirOptLvTryLoop(fn: unknown, fx: unknown, lp: unknown, iv: unknown): unknown {
  const step = (al_truthy(al_vec_ref(iv, 2n)) ? 8n : 1n);
  const hblk = al_vec_ref(al_vec_ref(fx, 0n), al_vec_ref(lp, 0n));
  const closed = xaAirOptLoopClosedP(
    al_vec_ref(lp, 2n),
    al_vec_ref(lp, 0n),
    al_vec_ref(lp, 1n),
    al_vec_ref(fx, 0n),
    al_vec_ref(fx, 1n)
  );
  const noMap = xaAirOptLicmTagP(xaAirFnAttrs(fn), "acr-preempt");
  if ((!(al_eq(al_vec_ref(iv, 8n), sym("add")) &&
    (al_vec_ref(iv, 5n) === step) &&
    al_truthy(xaAirOptLvPureBlkP(hblk))))) {
    return null;
  } else {
    const s1 = (al_truthy(closed) ? xaAirOptLvMatchBeq(lp, iv, fx) : null);
    if ((!(s1 === null))) {
      return xaAirOptLvEmitBeq(fn, fx, lp, iv, s1);
    } else {
      const s2 = (al_truthy(closed) ? xaAirOptLvMatchRedDirect(lp, iv, fx) : null);
      if ((!(s2 === null))) {
        return xaAirOptLvEmitI64Red(fn, fx, lp, iv, s2);
      } else {
        const s3 = (
          (al_truthy(closed) ||
            al_truthy(xaAirOptLvClosedOrTrapP(al_vec_ref(lp, 2n), al_vec_ref(lp, 0n), al_vec_ref(lp, 1n), al_vec_ref(fx, 0n), al_vec_ref(fx, 1n))))
            ? xaAirOptLvMatchRedChk61(lp, iv, fx)
            : null
        );
        if ((!(s3 === null))) {
          return xaAirOptLvEmitI64Red(fn, fx, lp, iv, s3);
        } else {
          const s4 = ((al_truthy(closed) && (!al_truthy(noMap))) ? xaAirOptLvMatchMap(lp, iv, fx) : null);
          if ((!(s4 === null))) {
            return xaAirOptLvEmitMap(fn, fx, lp, iv, s4);
          } else {
            return null;
          }
        }
      }
    }
  }
}

/** Tries vectorization on the headers `hdrs` (inner loops first): returns `(fn done real-p)` or nil. */
export function xaAirOptLvTryHdrs(hdrs: unknown, fn: unknown, fx: unknown, done: unknown): unknown {
  if ((hdrs === null)) {
    return null;
  } else {
    const h = head(hdrs);
    const hn = xaAirBlkName(al_vec_ref(al_vec_ref(fx, 0n), h));
    const key = ("vec:" + hn);
    const lp = (done.has(key) ? null : xaAirOptLoopRec(h, fx));
    const iv = ((lp === null) ? null : xaAirOptLoopIv(lp, fx));
    if (done.has(key)) {
      return xaAirOptLvTryHdrs(tail(hdrs), fn, fx, done);
    } else if ((iv === null)) {
      return xaAirOptLvTryHdrs(tail(hdrs), fn, fx, mapPut(done, key, true));
    } else if (al_eq(al_vec_ref(lp, 4n), sym("entry"))) {
      return [xaAirOptLoopCanonEntry(fn, fx), done, null];
    } else {
      const r = xaAirOptLvTryLoop(fn, fx, lp, iv);
      if (((r === null) || (!al_truthy(xaAirOptLoopFnOkP(head(r)))))) {
        return xaAirOptLvTryHdrs(tail(hdrs), fn, fx, mapPut(done, key, true));
      } else {
        const vh = tail(r);
        const d1 = mapPut(mapPut(mapPut(mapPut(done, key, true), ("vec:" + vh), true), ("lsr:" + vh), true), ("unroll:" + vh), true);
        return [head(r), d1, true];
      }
    }
  }
}

/**
 * Runs the 128-bit SIMD auto-vectorization phase until no candidate loop remains or budget `left` is spent:
 * returns `(fn done count)`.
 */
export function xaAirOptLoopVecPhase(fn: unknown, done: unknown, cnt: bigint, left: bigint): unknown {
  const fx = (((left <= 0n) || (al_len(xaAirFnBlocks(fn)) > 600n)) ? null : xaAirOptLoopFcx(fn));
  if ((fx === null)) {
    return [fn, done, cnt];
  } else {
    const r = xaAirOptLvTryHdrs(xaAirOptLicmHeaders(al_vec_ref(fx, 4n), al_vec_ref(fx, 6n), null), fn, fx, done);
    if ((r === null)) {
      return [fn, done, cnt];
    } else {
      return xaAirOptLoopVecPhase(nth(0n, r), nth(1n, r), (al_truthy(nth(2n, r)) ? al_wrap((cnt + 1n)) : cnt), al_wrap((left - 1n)));
    }
  }
}

