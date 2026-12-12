// [Alien pure view (ts) | 254 fns, 0 structs | 0 effectful]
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
function al_len(v: any): any { // len: nil -> 0n, strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  if (v === null) return 0n;
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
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
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** True when the function carries the `loop-opt` attribute that enables this pass. */
export function xaAirOptLoopEnabledP(fn: unknown): unknown {
  return xaAirOptLicmTagP(xaAirFnAttrs(fn), "loop-opt");
}

/** True when an operand is a block reference. */
export function xaAirOptLoopRefP(a: unknown): unknown {
  return (pairp(a) && al_eq(head(a), sym("blk-ref")));
}

/**
 * Integer value of an `imm-i` operand that is a 61-bit fixnum, or nil (a wider BigInt immediate, such as a 64-bit
 * magic multiplier of a divisibility test, is not a usable step or factor).
 */
export function xaAirOptLoopImm(a: unknown): unknown {
  const v = ((pairp(a) && al_eq(head(a), sym("imm-i")) && pairp(tail(a))) ? nth(1n, a) : null);
  if ((numberp(v) && (!f64p(v)) && (v >= -1152921504606846976n) && (v <= 1152921504606846975n))) {
    return v;
  } else {
    return null;
  }
}

/** Instruction defining SSA value `vn` (validated against the blocks), or nil for parameters and unknown names. */
export function xaAirOptLoopDef(vn: unknown, fx: unknown): unknown {
  const site = xaAirOptLicmSite(vn, al_vec_ref(fx, 2n), al_vec_ref(fx, 0n));
  if ((site === null)) {
    return null;
  } else {
    return nth(1n, site);
  }
}

/** Defining block id of SSA value `vn`, or nil. */
export function xaAirOptLoopDblk(vn: unknown, fx: unknown): unknown {
  const site = xaAirOptLicmSite(vn, al_vec_ref(fx, 2n), al_vec_ref(fx, 0n));
  if ((site === null)) {
    return null;
  } else {
    return nth(0n, site);
  }
}

/** Opcode string of the instruction defining operand `a`, or nil. */
export function xaAirOptLoopDefOp(a: unknown, fx: unknown): unknown {
  const ins = (al_truthy(xaAirOptLicmVarP(a)) ? xaAirOptLoopDef(nth(1n, a), fx) : null);
  if ((ins === null)) {
    return null;
  } else {
    return xaAirOptLicmOpstr(xaAirInstOp(ins));
  }
}

/** Operand list of the instruction defining operand `a`, or nil. */
export function xaAirOptLoopDefArgs(a: unknown, fx: unknown): unknown {
  const ins = (al_truthy(xaAirOptLicmVarP(a)) ? xaAirOptLoopDef(nth(1n, a), fx) : null);
  if ((ins === null)) {
    return null;
  } else {
    return xaAirInstArgs(ins);
  }
}

/** True when a fact list carries `(kind k)` for the kind string `k`. */
export function xaAirOptLoopKindP(facts: unknown, k: unknown): unknown {
  if ((facts === null)) {
    return null;
  } else if ((pairp(head(facts)) &&
    al_equal(al_str(head(head(facts))), "kind") &&
    pairp(tail(head(facts))) &&
    al_equal(al_str(nth(1n, head(facts))), k))) {
    return true;
  } else {
    return xaAirOptLoopKindP(tail(facts), k);
  }
}

/** Index of the parameter named `vn` in a parameter list, or -1. */
export function xaAirOptLoopParamIdx(params: unknown, vn: unknown, k: bigint): unknown {
  if ((params === null)) {
    return -1n;
  } else if (al_equal(nth(0n, head(params)), vn)) {
    return k;
  } else {
    return xaAirOptLoopParamIdx(tail(params), vn, al_wrap((k + 1n)));
  }
}

/** Fresh block name `base` + `sfx` + n not present in the block index or the `taken` map. */
export function xaAirOptLoopFreshBlk(base: unknown, sfx: unknown, n: bigint, blkidx: unknown, taken: unknown): unknown {
  const cand = (base + (sfx + numberToString(n)));
  if ((blkidx.has(cand) || taken.has(cand))) {
    return xaAirOptLoopFreshBlk(base, sfx, al_wrap((n + 1n)), blkidx, taken);
  } else {
    return cand;
  }
}

/** Variable operands naming each parameter of a parameter list, in order. */
export function xaAirOptLoopParamVars(params: unknown, acc: unknown): unknown {
  if ((params === null)) {
    return reverse(acc);
  } else {
    return xaAirOptLoopParamVars(tail(params), cons([sym("var"), nth(0n, head(params))], acc));
  }
}

/** Number of code-emitting instructions (free re-tags and constants excluded) of the blocks `bids`. */
export function xaAirOptLoopNinsts(bids: unknown, blocks: unknown, acc: bigint): unknown {
  if ((bids === null)) {
    return acc;
  } else {
    const insts = xaAirBlkInsts(al_vec_ref(blocks, head(bids)));
    return xaAirOptLoopNinsts(tail(bids), blocks, xaAirOptLoopNcost(insts, 0n, al_len(insts), acc));
  }
}

/** Adds the code-emitting instructions of insts[i..n) to a count. */
export function xaAirOptLoopNcost(insts: unknown, i: bigint, n: bigint, acc: bigint): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    return xaAirOptLoopNcost(insts, al_wrap((i + 1n)), n, (
      al_truthy(xaAirOptLicmFreeOpP(xaAirOptLicmOpstr(xaAirInstOp(al_vec_ref(insts, i)))))
        ? acc
        : al_wrap((acc + 1n))
    ));
  }
}

/** Facts of a fact list without `len-of` entries (which would name values of another scope). */
export function xaAirOptLoopLocalFacts(facts: unknown, acc: unknown): unknown {
  if ((facts === null)) {
    return reverse(acc);
  } else if ((pairp(head(facts)) && al_equal(al_str(head(head(facts))), "len-of"))) {
    return xaAirOptLoopLocalFacts(tail(facts), acc);
  } else {
    return xaAirOptLoopLocalFacts(tail(facts), cons(head(facts), acc));
  }
}

/** Block references of a terminator operand list (`blk-ref` operands and `sw-arm` targets), in order. */
export function xaAirOptLoopRefs(args: unknown, acc: unknown): unknown {
  if ((args === null)) {
    return reverse(acc);
  } else {
    const a = head(args);
    const r = (al_truthy(xaAirOptLoopRefP(a)) ? a : ((pairp(a) && al_eq(head(a), sym("sw-arm"))) ? nth(2n, a) : null));
    return xaAirOptLoopRefs(tail(args), (al_truthy(xaAirOptLoopRefP(r)) ? cons(r, acc) : acc));
  }
}

/** Block references of a block's terminator. */
export function xaAirOptLoopBlkRefs(blk: unknown): unknown {
  const term = xaAirBlkTerm(blk);
  if ((term === null)) {
    return null;
  } else {
    return xaAirOptLoopRefs(xaAirTermArgs(term), null);
  }
}

/** Block references among `refs` that target block `name`. */
export function xaAirOptLoopRefsTo(refs: unknown, name: unknown, acc: unknown): unknown {
  if ((refs === null)) {
    return reverse(acc);
  } else if (al_equal(nth(1n, head(refs)), name)) {
    return xaAirOptLoopRefsTo(tail(refs), name, cons(head(refs), acc));
  } else {
    return xaAirOptLoopRefsTo(tail(refs), name, acc);
  }
}

/** Edge arguments of the single edge from block `blk` to block `name`, or 'no when there is not exactly one. */
export function xaAirOptLoopEdgeArgs(blk: unknown, name: unknown): unknown {
  const rs = xaAirOptLoopRefsTo(xaAirOptLoopBlkRefs(blk), name, null);
  if ((pairp(rs) && (tail(rs) === null))) {
    return nth(2n, head(rs));
  } else {
    return sym("no");
  }
}

/**
 * Rewrites one block reference: its target renamed through `bmap`, and `extra` appended to its arguments when it
 * targets `ext-name`.
 */
export function xaAirOptLoopRtRef(r: unknown, bmap: unknown, extName: unknown, extra: unknown): unknown {
  const args = (al_equal(nth(1n, r), extName) ? append(nth(2n, r), extra) : nth(2n, r));
  return [sym("blk-ref"), (bmap.has(nth(1n, r)) ? (bmap.get(nth(1n, r)) ?? null) : nth(1n, r)), args];
}

/** Rewrites the block references of a terminator operand list (see xa-air-opt-loop-rt-ref). */
export function xaAirOptLoopRtArgs(args: unknown, bmap: unknown, extName: unknown, extra: unknown, acc: unknown): unknown {
  if ((args === null)) {
    return reverse(acc);
  } else {
    const a = head(args);
    const na = (al_truthy(xaAirOptLoopRefP(a)) ? xaAirOptLoopRtRef(a, bmap, extName, extra) : ((pairp(a) && al_eq(head(a), sym("sw-arm")) && al_truthy(xaAirOptLoopRefP(nth(2n, a)))) ? [sym("sw-arm"), nth(1n, a), xaAirOptLoopRtRef(nth(2n, a), bmap, extName, extra)] : a));
    return xaAirOptLoopRtArgs(tail(args), bmap, extName, extra, cons(na, acc));
  }
}

/** Terminator with its targets renamed through `bmap` and `extra` arguments appended on the edge to `ext-name`. */
export function xaAirOptLoopRtTerm(term: unknown, bmap: unknown, extName: unknown, extra: unknown): unknown {
  if ((term === null)) {
    return term;
  } else {
    return xaAirMkTerm(
      xaAirTermOp(term),
      xaAirOptLoopRtArgs(xaAirTermArgs(term), bmap, extName, extra, null),
      xaAirTermSrc(term),
      xaAirTermAttrs(term)
    );
  }
}

/** Block with a replaced instruction vector and terminator. */
export function xaAirOptLoopWith(blk: unknown, insts: unknown, term: unknown): unknown {
  return xaAirMkBlk(xaAirBlkId(blk), xaAirBlkName(blk), xaAirBlkParams(blk), insts, term, xaAirBlkAttrs(blk));
}

/** Block whose terminator is renamed through `bmap` (see xa-air-opt-loop-rt-term). */
export function xaAirOptLoopRetarget(blk: unknown, bmap: unknown, extName: unknown, extra: unknown): unknown {
  return xaAirOptLoopWith(blk, xaAirBlkInsts(blk), xaAirOptLoopRtTerm(xaAirBlkTerm(blk), bmap, extName, extra));
}

/** `jump` terminator along block reference `r`. */
export function xaAirOptLoopJump(r: unknown): unknown {
  return xaAirMkTerm("jump", [r], null, null);
}

/** True when every successor of the blocks `bids` other than the header lies in the loop body. */
export function xaAirOptLoopClosedP(bids: unknown, h: unknown, body: unknown, blocks: unknown, blkidx: unknown): unknown {
  if ((bids === null)) {
    return true;
  } else if ((head(bids) === h)) {
    return xaAirOptLoopClosedP(tail(bids), h, body, blocks, blkidx);
  } else if (al_truthy(xaAirOptLoopRefsInP(xaAirOptLoopBlkRefs(al_vec_ref(blocks, head(bids))), body, blkidx))) {
    return xaAirOptLoopClosedP(tail(bids), h, body, blocks, blkidx);
  } else {
    return null;
  }
}

/** True when every block reference targets a body block. */
export function xaAirOptLoopRefsInP(refs: unknown, body: unknown, blkidx: unknown): unknown {
  if ((refs === null)) {
    return true;
  } else if (body.has((blkidx.get(nth(1n, head(refs))) ?? null))) {
    return xaAirOptLoopRefsInP(tail(refs), body, blkidx);
  } else {
    return null;
  }
}

/** Function context #(blocks blkidx valtbl preds-m rpo idom hm rn), or nil when the function has no natural loop. */
export function xaAirOptLoopFcx(fn: unknown): unknown {
  const blocks = xaAirFnBlocks(fn);
  const blkidx = xaAirFnBlkidx(fn);
  const pri = xaAirOptBlksPri(blocks, blkidx);
  const rpo = nth(1n, pri);
  const idom = nth(2n, pri);
  const hm = xaAirOptLicmBackedges(rpo, blocks, blkidx, idom, new Map());
  if ((al_len(hm) === 0n)) {
    return null;
  } else {
    return [
      blocks,
      blkidx,
      xaAirFnValtbl(fn),
      nth(0n, pri),
      rpo,
      idom,
      hm,
      xaAirOptBuildRpoNum(rpo, 0n, new Map())
    ];
  }
}

/** True when a non-header block of `bids` is itself a loop header (the loop is not innermost). */
export function xaAirOptLoopNestedP(bids: unknown, h: unknown, hm: unknown): unknown {
  if ((bids === null)) {
    return null;
  } else if (((!(head(bids) === h)) && hm.has(head(bids)))) {
    return true;
  } else {
    return xaAirOptLoopNestedP(tail(bids), h, hm);
  }
}

/** Canonical innermost loop of at most 24 body blocks (the strength-reduction, unrolling and vectorizer limit). */
export function xaAirOptLoopRec(h: unknown, fx: unknown): unknown {
  return xaAirOptLoopRecN(h, fx, 24n);
}

/**
 * Canonical innermost loop #(h body bids latch pre hname latch-args pre-args) of at most `lim` body blocks for header
 * `h`, or nil. `pre` is the unique outside predecessor, or 'entry for an entry-block header (which needs a preheader
 * before any rewrite).
 */
export function xaAirOptLoopRecN(h: unknown, fx: unknown, lim: bigint): unknown {
  const blocks = al_vec_ref(fx, 0n);
  const predsM = al_vec_ref(fx, 3n);
  const latches = ((al_vec_ref(fx, 6n)).get(h) ?? null);
  const body = xaAirOptLicmBodyWl(latches, mapPut(new Map(), h, true), predsM, al_vec_ref(fx, 7n));
  const bids = xaAirOptLicmBodyOrder(al_vec_ref(fx, 4n), body, null);
  const outs = xaAirOptLicmOutsidePreds((predsM.get(h) ?? null), body, null);
  const hname = xaAirBlkName(al_vec_ref(blocks, h));
  const pre = ((h === 0n) ? ((outs === null) ? sym("entry") : null) : ((pairp(outs) && (tail(outs) === null)) ? head(outs) : null));
  const la = (
    (pairp(latches) && (tail(latches) === null))
      ? xaAirOptLoopEdgeArgs(al_vec_ref(blocks, head(latches)), hname)
      : sym("no")
  );
  const pa = (numberp(pre) ? xaAirOptLoopEdgeArgs(al_vec_ref(blocks, pre), hname) : null);
  if (((pre === null) ||
    al_eq(la, sym("no")) ||
    al_eq(pa, sym("no")) ||
    (xaListLen(bids) > lim) ||
    al_truthy(xaAirOptLoopNestedP(bids, h, al_vec_ref(fx, 6n))))) {
    return null;
  } else {
    return [h, body, bids, head(latches), pre, hname, la, pa];
  }
}

/** Incoming edge arguments for a parameter `u` of a non-header body block of `lp`, or nil. */
export function xaAirOptLoopJoinInArgs(u: unknown, lp: unknown, fx: unknown): unknown {
  const site = (
    al_truthy(xaAirOptLicmVarP(u))
      ? xaAirOptLicmSite(nth(1n, u), al_vec_ref(fx, 2n), al_vec_ref(fx, 0n))
      : null
  );
  const m = ((pairp(site) && (nth(1n, site) === null)) ? nth(0n, site) : null);
  const mb = (numberp(m) ? al_vec_ref(al_vec_ref(fx, 0n), m) : null);
  const as = (
    ((mb === null) || (m === al_vec_ref(lp, 0n)) || (!(al_vec_ref(lp, 1n)).has(m)))
      ? sym("no")
      : xaAirOptLoopInArgs(xaAirOptLoopParamIdx(xaAirBlkParams(mb), nth(1n, u), 0n), ((al_vec_ref(fx, 3n)).get(m) ?? null), al_vec_ref(fx, 0n), xaAirBlkName(mb), null)
  );
  if ((al_eq(as, sym("no")) || (as === null))) {
    return null;
  } else {
    return as;
  }
}

/** True when every operand of worklist `ws` equals `want`, directly or through non-header body joins of `lp`. */
export function xaAirOptLoopInvWl(ws: unknown, want: unknown, lp: unknown, fx: unknown, seen: unknown, n: bigint): unknown {
  if ((ws === null)) {
    return true;
  } else if (al_equal(head(ws), want)) {
    return xaAirOptLoopInvWl(tail(ws), want, lp, fx, seen, n);
  } else if (((n > 16n) || (!al_truthy(xaAirOptLicmVarP(head(ws)))))) {
    return null;
  } else if (seen.has(nth(1n, head(ws)))) {
    return xaAirOptLoopInvWl(tail(ws), want, lp, fx, seen, n);
  } else {
    const as = xaAirOptLoopJoinInArgs(head(ws), lp, fx);
    if ((as === null)) {
      return null;
    } else {
      return xaAirOptLoopInvWl(append(as, tail(ws)), want, lp, fx, mapPut(seen, nth(1n, head(ws)), true), al_wrap((n + 1n)));
    }
  }
}

/**
 * True when header parameter `vn` (at index k) is passed back unchanged by the latch (directly or through
 * non-header body joins, as xa-air-opt-loop-fwd's merged latch).
 */
export function xaAirOptLoopInvParamP(vn: unknown, lp: unknown, fx: unknown): unknown {
  const k = xaAirOptLoopParamIdx(xaAirBlkParams(al_vec_ref(al_vec_ref(fx, 0n), al_vec_ref(lp, 0n))), vn, 0n);
  const la = ((k < 0n) ? null : nth(k, al_vec_ref(lp, 6n)));
  const want = [sym("var"), vn];
  return (
    (k >= 0n)
      ? (al_equal(la, want) ? true : xaAirOptLoopInvWl([la], want, lp, fx, new Map(), 0n))
      : null
  );
}

/** Fresh materialization state over the `taken` name map. */
export function xaAirOptLoopMs(taken: unknown): unknown {
  return [null, taken, new Map()];
}

/** Appends `(= (fresh dty) (op args...))` to the state: returns (operand . state). */
export function xaAirOptLoopEmit(ms: unknown, base: unknown, dty: unknown, op: unknown, args: unknown, fx: unknown): unknown {
  const nn = xaAirOptLicmFresh(base, "_lv", 0n, al_vec_ref(fx, 2n), al_vec_ref(ms, 1n));
  return cons(
    [sym("var"), nn],
    [
      cons(xaAirMkInst([[nn, dty]], op, args, null, null, null), al_vec_ref(ms, 0n)),
      mapPut(al_vec_ref(ms, 1n), nn, true),
      al_vec_ref(ms, 2n)
    ]
  );
}

/**
 * Appends a two-destination instruction `(= (fresh1 dty1) (fresh2 dty2) (op args...))` to the state: returns
 * (list op1 op2 state).
 */
export function xaAirOptLoopEmit2(ms: unknown, b1: unknown, t1: unknown, b2: unknown, t2: unknown, op: unknown, args: unknown, fx: unknown): unknown {
  const n1 = xaAirOptLicmFresh(b1, "_lv", 0n, al_vec_ref(fx, 2n), al_vec_ref(ms, 1n));
  const tk1 = mapPut(al_vec_ref(ms, 1n), n1, true);
  const n2 = xaAirOptLicmFresh(b2, "_lv", 0n, al_vec_ref(fx, 2n), tk1);
  return [
    [sym("var"), n1],
    [sym("var"), n2],
    [
      cons(xaAirMkInst([[n1, t1], [n2, t2]], op, args, null, null, null), al_vec_ref(ms, 0n)),
      mapPut(tk1, n2, true),
      al_vec_ref(ms, 2n)
    ]
  ];
}

/**
 * True when `(l.load (type i64) V (i off))` reads the immutable length word of a packed vector (off 3) or string
 * (off 6) whose kind V's facts prove.
 */
export function xaAirOptLoopLenLoadP(op: unknown, args: unknown, fx: unknown): unknown {
  return (
    al_equal(op, "l.load")
      ? (
        (xaListLen(args) === 3n)
          ? (
            pairp(nth(0n, args))
              ? (
                al_eq(head(nth(0n, args)), sym("imm-type"))
                  ? (
                    al_equal(al_str(nth(1n, nth(0n, args))), "i64")
                      ? (
                        al_truthy(xaAirOptLicmVarP(nth(1n, args)))
                          ? (() => {
                            const f = xaAirOptLicmFactsOf(nth(1n, nth(1n, args)), al_vec_ref(fx, 2n));
                            const off = xaAirOptLoopImm(nth(2n, args));
                            return al_or(
                              (al_equal(off, 3n) ? xaAirOptLicmPvecKindP(f) : null),
                              () => (al_equal(off, 6n) ? xaAirOptLoopKindP(f, "string") : null)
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
}

/** True when a fact list carries `(len-of V)` where V is a proven packed vector or string that is loop invariant. */
export function xaAirOptLoopLenFactP(facts: unknown, lp: unknown, fx: unknown): unknown {
  if ((facts === null)) {
    return null;
  } else if ((pairp(head(facts)) &&
    al_equal(al_str(head(head(facts))), "len-of") &&
    pairp(tail(head(facts))))) {
    const vn = nth(1n, head(facts));
    const vf = xaAirOptLicmFactsOf(vn, al_vec_ref(fx, 2n));
    if (((al_truthy(xaAirOptLicmPvecKindP(vf)) || al_truthy(xaAirOptLoopKindP(vf, "string"))) &&
      al_truthy(xaAirOptLoopInvP([sym("var"), vn], lp, fx)))) {
      return true;
    } else {
      return xaAirOptLoopLenFactP(tail(facts), lp, fx);
    }
  } else {
    return xaAirOptLoopLenFactP(tail(facts), lp, fx);
  }
}

/**
 * True when variable operand `n` of loop `lp` is the length word of a loop-invariant or length-stable
 * (xa-air-opt-loop-lenstable-p) packed vector or string (loaded or carrying a propagated `(len-of V)` fact), or that
 * word shifted left by 3 (the limit a raw tagged index is checked against).
 */
export function xaAirOptLoopLenOpndP(n: unknown, lp: unknown, fx: unknown, d: bigint): unknown {
  const ni = xaAirOptLoopDef(nth(1n, n), fx);
  const nop = ((ni === null) ? "" : xaAirOptLicmOpstr(xaAirInstOp(ni)));
  const nargs = ((ni === null) ? null : xaAirInstArgs(ni));
  if (al_truthy(xaAirOptLoopLenFactP(xaAirOptLicmFactsOf(nth(1n, n), al_vec_ref(fx, 2n)), lp, fx))) {
    return true;
  } else if ((ni === null)) {
    return null;
  } else if ((al_truthy(xaAirOptLoopLenLoadP(nop, nargs, fx)) ||
    al_truthy(xaAirOptLoopHoistedLenP(nth(1n, n), nop, nargs, lp, fx)) ||
    (!(xaAirOptLoopStableLenHp(nop, nargs, lp, fx, xaAirOptLoopIdentityAm(lp, fx)) === null)))) {
    return true;
  } else {
    return (
      (d === 0n)
        ? (
          (xaListLen(nargs) === 2n)
            ? (
              al_truthy(xaAirOptLicmVarP(nth(0n, nargs)))
                ? (
                  al_truthy((
                    (al_equal(nop, "l.shl") && al_equal(xaAirOptLoopImm(nth(1n, nargs)), 3n))
                      ? true
                      : (
                        al_equal(nop, "l.sub")
                          ? (() => {
                            const k = xaAirOptLoopImm(nth(1n, nargs));
                            return (numberp(k) && (al_bool((k >= 1n)) && al_bool((k <= 15n))));
                          })()
                          : null
                      )
                  ))
                    ? xaAirOptLoopLenOpndP(nth(0n, nargs), lp, fx, 1n)
                    : null
                )
                : null
            )
            : null
        )
        : null
    );
  }
}

/** Materializes operand `a` at the loop entry: (operand . state), or nil when `a` varies in the loop. */
export function xaAirOptLoopMat(a: unknown, lp: unknown, fx: unknown, am: unknown, ms: unknown, d: bigint): unknown {
  if ((!al_truthy(xaAirOptLicmVarP(a)))) {
    return cons(a, ms);
  } else if ((d > 6n)) {
    return null;
  } else if ((al_vec_ref(ms, 2n)).has(nth(1n, a))) {
    return cons(((al_vec_ref(ms, 2n)).get(nth(1n, a)) ?? null), ms);
  } else {
    return xaAirOptLoopMatVar(nth(1n, a), lp, fx, am, ms, d);
  }
}

/**
 * Variable case of xa-air-opt-loop-mat: outside values stay, invariant header parameters map through `am`, and pure
 * or length-word instructions of the body are re-emitted over materialized operands.
 */
export function xaAirOptLoopMatVar(vn: unknown, lp: unknown, fx: unknown, am: unknown, ms: unknown, d: unknown): unknown {
  const site = xaAirOptLicmSite(vn, al_vec_ref(fx, 2n), al_vec_ref(fx, 0n));
  if ((site === null)) {
    return null;
  } else if ((!(al_vec_ref(lp, 1n)).has(nth(0n, site)))) {
    return cons([sym("var"), vn], ms);
  } else if ((!(nth(1n, site) === null))) {
    return xaAirOptLoopMatIns(nth(1n, site), lp, fx, am, ms, d);
  } else if (((nth(0n, site) === al_vec_ref(lp, 0n)) &&
    am.has(vn) &&
    al_truthy(xaAirOptLoopInvParamP(vn, lp, fx)))) {
    return cons((am.get(vn) ?? null), ms);
  } else {
    return null;
  }
}

/**
 * True unless `(l.val.bits A)` reads a `val` not proven a non-pointer (by a fact or a dominating tag test) in a loop
 * with a safepoint (or an unknown or region op): the raw bits of a heap pointer taken at the loop entry go stale once
 * the loop moves the object, the rule LICM follows (xa-air-opt-licm-stable-p).
 */
export function xaAirOptLoopBitsOkP(op: unknown, args: unknown, lp: unknown, fx: unknown): unknown {
  return (
    (!(al_equal(op, "l.val.bits")))
      ? true
      : al_or(
        (
          pairp(args)
            ? (
              al_truthy(xaAirOptLicmVarP(head(args)))
                ? al_or(
                  xaAirOptLicmNonptrFactsP(xaAirOptLicmFactsOf(nth(1n, head(args)), al_vec_ref(fx, 2n))),
                  () => xaAirOptLoopImmDomP(nth(1n, head(args)), lp, fx, al_vec_ref(lp, 0n), 0n)
                )
                : null
            )
            : null
        ),
        () => (() => {
          const blocks = al_vec_ref(fx, 0n);
          const sum_2 = xaAirOptLicmSummary(
            al_vec_ref(lp, 2n),
            xaAirOptLicmBmInit(blocks, 0n, al_len(blocks), new Map()),
            blocks,
            [null, null, null]
          );
          return al_bool((!(al_truthy(nth(0n, sum_2)) || al_truthy(nth(2n, sum_2)))));
        })()
      )
  );
}

/**
 * True when a branch on a dominator of block `b` (at most 32 up) tests the low tag bits of the `val` named `an` against
 * 0 or 7 (an immediate, as the entry checks of an `i64` parameter do) and the loop header is reached only through its
 * true arm: the true block is the header entered from outside only from the branch, or a block other than the entry
 * (whose implicit function-entry edge no predecessor list shows) that the branch alone enters and that dominates the
 * header. A then never moves, so its raw bits are stable across safepoints.
 */
export function xaAirOptLoopImmDomP(an: unknown, lp: unknown, fx: unknown, b: bigint, n: bigint): unknown {
  const d = xaSbGetVal(b, al_vec_ref(fx, 5n));
  const term = ((numberp(d) && (!(d === b))) ? xaAirBlkTerm(al_vec_ref(al_vec_ref(fx, 0n), d)) : null);
  const args = ((term === null) ? null : xaAirTermArgs(term));
  const br = (
    (!(term === null))
      ? (
        al_equal(xaAirOptLicmOpstr(xaAirTermOp(term)), "br")
          ? (
            (xaListLen(args) === 3n)
              ? (al_truthy(xaAirOptLoopRefP(nth(1n, args))) ? xaAirOptLoopRefP(nth(2n, args)) : null)
              : null
          )
          : null
      )
      : null
  );
  const x = (al_truthy(br) ? ((al_vec_ref(fx, 1n)).get(nth(1n, nth(1n, args))) ?? null) : null);
  const h = al_vec_ref(lp, 0n);
  if ((numberp(x) &&
    (!(al_equal(x, ((al_vec_ref(fx, 1n)).get(nth(1n, nth(2n, args))) ?? null)))) &&
    al_truthy(xaAirOptLoopTagTestP(nth(0n, args), an, fx)) &&
    al_truthy((
      (x === h)
        ? al_equal(al_vec_ref(lp, 4n), d)
        : (
          (!(x === 0n))
            ? (
              al_equal(((al_vec_ref(fx, 3n)).get(x) ?? null), [d])
                ? xaAirVDomP(x, h, al_vec_ref(fx, 5n))
                : null
            )
            : null
        )
    )))) {
    return true;
  } else if (((!numberp(d)) || (d === b) || (n >= 32n))) {
    return null;
  } else {
    return xaAirOptLoopImmDomP(an, lp, fx, d, al_wrap((n + 1n)));
  }
}

/** True when operand `c` is `(l.eq (l.and (l.val.bits A) 7) k)` with k 0 or 7 and A the `val` named `an`. */
export function xaAirOptLoopTagTestP(c: unknown, an: unknown, fx: unknown): unknown {
  const ca = (al_equal(xaAirOptLoopDefOp(c, fx), "l.eq") ? xaAirOptLoopDefArgs(c, fx) : null);
  const k = xaAirOptLoopImm(nth(1n, ca));
  const m = (
    al_equal(xaAirOptLoopDefOp(nth(0n, ca), fx), "l.and")
      ? xaAirOptLoopDefArgs(nth(0n, ca), fx)
      : null
  );
  const w = (al_equal(xaAirOptLoopImm(nth(1n, m)), 7n) ? nth(0n, m) : null);
  const va = (al_equal(xaAirOptLoopDefOp(w, fx), "l.val.bits") ? nth(0n, xaAirOptLoopDefArgs(w, fx)) : null);
  return (
    (al_equal(k, 0n) || al_equal(k, 7n))
      ? (al_truthy(xaAirOptLicmVarP(va)) ? al_equal(nth(1n, va), an) : null)
      : null
  );
}

/**
 * Instruction case of xa-air-opt-loop-mat (single non-`b1`, non-`ptr` result; total pure op or length word; raw
 * bits only of a proven non-pointer). The length word of a vector length-equal to a length-stable header parameter
 * reads that parameter's entry operand (xa-air-opt-loop-stable-len-hp). Equal re-emitted instructions are shared.
 */
export function xaAirOptLoopMatIns(ins: unknown, lp: unknown, fx: unknown, am: unknown, ms: unknown, d: unknown): unknown {
  const op = xaAirOptLicmOpstr(xaAirInstOp(ins));
  const dsts = xaAirInstDsts(ins);
  const dty = ((pairp(dsts) && (tail(dsts) === null)) ? nth(1n, head(dsts)) : null);
  const args = xaAirInstArgs(ins);
  if ((!(stringp(dty) &&
    (!(al_equal(dty, "b1"))) &&
    (!(al_equal(dty, "ptr"))) &&
    al_truthy(xaAirOptLoopBitsOkP(op, args, lp, fx)) &&
    (al_eq(xaAirOptLicmOpClass(op), sym("pure")) ||
      al_truthy(xaAirOptLoopLenLoadP(op, args, fx)) ||
      (!(xaAirOptLoopStableLenHp(op, args, lp, fx, am) === null)))))) {
    return null;
  } else {
    const hp = xaAirOptLoopStableLenHp(op, args, lp, fx, am);
    const r = (
      (hp === null)
        ? xaAirOptLoopMatArgs(args, lp, fx, am, ms, al_wrap((d + 1n)), null)
        : cons([nth(0n, args), (am.get(hp) ?? null), nth(2n, args)], ms)
    );
    if ((r === null)) {
      return null;
    } else {
      const sig = ("#" + al_str([op, dty, head(r)]));
      const hit = ((al_vec_ref(tail(r), 2n)).get(sig) ?? null);
      const e = (
        (hit === null)
          ? xaAirOptLoopEmit(tail(r), nth(0n, head(dsts)), dty, xaAirInstOp(ins), head(r), fx)
          : cons(hit, tail(r))
      );
      const ms2 = tail(e);
      return cons(
        head(e),
        [
          al_vec_ref(ms2, 0n),
          al_vec_ref(ms2, 1n),
          mapPut(mapPut(al_vec_ref(ms2, 2n), nth(0n, head(dsts)), head(e)), sig, head(e))
        ]
      );
    }
  }
}

/** Materializes an operand list: (operands . state), or nil when any operand varies. */
export function xaAirOptLoopMatArgs(args: unknown, lp: unknown, fx: unknown, am: unknown, ms: unknown, d: unknown, acc: unknown): unknown {
  if ((args === null)) {
    return cons(reverse(acc), ms);
  } else {
    const r = xaAirOptLoopMat(head(args), lp, fx, am, ms, d);
    if ((r === null)) {
      return null;
    } else {
      return xaAirOptLoopMatArgs(tail(args), lp, fx, am, tail(r), d, cons(head(r), acc));
    }
  }
}

/** True when operand `a` is loop invariant (a dry materialization succeeds). */
export function xaAirOptLoopInvP(a: unknown, lp: unknown, fx: unknown): unknown {
  return al_bool((!(xaAirOptLoopMat(a, lp, fx, xaAirOptLoopIdentityAm(lp, fx), xaAirOptLoopMs(new Map()), 0n) === null)));
}

/** Parameter map sending each header parameter to itself (for invariance probes). */
export function xaAirOptLoopIdentityAm(lp: unknown, fx: unknown): unknown {
  return xaAirOptLoopAmFrom(xaAirBlkParams(al_vec_ref(al_vec_ref(fx, 0n), al_vec_ref(lp, 0n))), xaAirOptLoopParamVars(xaAirBlkParams(al_vec_ref(al_vec_ref(fx, 0n), al_vec_ref(lp, 0n))), null), new Map());
}

/** Map from each parameter name to the operand at the same position of `ops`. */
export function xaAirOptLoopAmFrom(params: unknown, ops: unknown, m: unknown): unknown {
  if (((params === null) || (ops === null))) {
    return m;
  } else {
    return xaAirOptLoopAmFrom(tail(params), tail(ops), mapPut(m, nth(0n, head(params)), head(ops)));
  }
}

/**
 * Continue relation ("lt" "le" "gt" "ge" "ne") of a loop that stays on the true arm of a compare `op` (on its false arm
 * when `inv`), or nil.
 */
export function xaAirOptLoopRel(op: unknown, inv: unknown): unknown {
  if (al_equal(op, "l.lt")) {
    if (al_truthy(inv)) {
      return "ge";
    } else {
      return "lt";
    }
  } else if (al_equal(op, "l.le")) {
    if (al_truthy(inv)) {
      return "gt";
    } else {
      return "le";
    }
  } else if (al_equal(op, "l.gt")) {
    if (al_truthy(inv)) {
      return "le";
    } else {
      return "gt";
    }
  } else if (al_equal(op, "l.ge")) {
    if (al_truthy(inv)) {
      return "lt";
    } else {
      return "ge";
    }
  } else if (al_equal(op, "l.ne")) {
    if (al_truthy(inv)) {
      return null;
    } else {
      return "ne";
    }
  } else if (al_equal(op, "l.eq")) {
    if (al_truthy(inv)) {
      return "ne";
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** (Y . k) when operand `a` is `(l.add Y (i k))` (either order) with k in 1..2^20, else nil. */
export function xaAirOptLoopGoff(a: unknown, fx: unknown): unknown {
  const args = (al_equal(xaAirOptLoopDefOp(a, fx), "l.add") ? xaAirOptLoopDefArgs(a, fx) : null);
  const k0 = xaAirOptLoopImm(nth(1n, args));
  const k1 = xaAirOptLoopImm(nth(0n, args));
  const k = (numberp(k0) ? k0 : k1);
  if (((xaListLen(args) === 2n) && numberp(k) && (k > 0n) && (k <= 1048576n))) {
    return cons((numberp(k0) ? nth(0n, args) : nth(1n, args)), k);
  } else {
    return null;
  }
}

/**
 * (x l incl k eq) of continue relation `rel` over the compare operands (P Q): the loop runs while X + k < L (incl nil)
 * or X + k <= L (incl t), or while X != L (eq t), L invariant. Mode 0 accepts only the strict k = 0 forms.
 */
export function xaAirOptLoopGform(rel: unknown, ca: unknown, lp: unknown, fx: unknown, gm: bigint): unknown {
  const pq = (al_equal(rel, "lt") || al_equal(rel, "le"));
  const ne = al_equal(rel, "ne");
  const qi = xaAirOptLoopInvP(nth(1n, ca), lp, fx);
  const a = ((al_truthy(pq) || (al_truthy(ne) && al_truthy(qi))) ? nth(0n, ca) : nth(1n, ca));
  const l = ((al_truthy(pq) || (al_truthy(ne) && al_truthy(qi))) ? nth(1n, ca) : nth(0n, ca));
  const incl = (al_equal(rel, "le") || al_equal(rel, "ge"));
  const ao = ((al_truthy(ne) || (gm === 0n)) ? null : xaAirOptLoopGoff(a, fx));
  if ((((gm === 0n) && (al_truthy(incl) || al_truthy(ne))) || al_truthy(xaAirOptLoopInvP(a, lp, fx)))) {
    return null;
  } else if ((!(al_truthy(xaAirOptLoopInvP(l, lp, fx))))) {
    return null;
  } else if ((ao === null)) {
    return [a, l, incl, 0n, ne];
  } else {
    return [head(ao), l, incl, tail(ao), null];
  }
}

/**
 * Guard (cname x-opnd l-opnd t-ref e-ref inv-p gblk incl k eq) ending block `b` of loop `lp`: `br c A B` with c defined
 * in b, one arm T in the body entered only from b, the other E outside, and the loop continuing on T while X and L
 * satisfy the relation of xa-air-opt-loop-gform. inv-p marks continuing on the false arm: mode 0 accepts `l.lt X L`
 * or `l.gt L X`, or the inverted `l.ge X L` or `l.le L X` that `(if (>= i n) done ...)` lowers to; mode 1 adds
 * inclusive, offset (`(fx<= (fx+ i 4) n)`) and `l.eq`/`l.ne` guards. Else nil.
 */
export function xaAirOptLoopGuardAt(b: unknown, lp: unknown, fx: unknown, gm: bigint): unknown {
  const term = xaAirBlkTerm(al_vec_ref(al_vec_ref(fx, 0n), b));
  const args = ((term === null) ? null : xaAirTermArgs(term));
  if ((!((!(term === null)) &&
    al_equal(xaAirOptLicmOpstr(xaAirTermOp(term)), "br") &&
    (xaListLen(args) === 3n) &&
    al_truthy(xaAirOptLicmVarP(nth(0n, args))) &&
    al_truthy(xaAirOptLoopRefP(nth(1n, args))) &&
    al_truthy(xaAirOptLoopRefP(nth(2n, args))) &&
    al_equal(xaAirOptLoopDblk(nth(1n, nth(0n, args)), fx), b)))) {
    return null;
  } else {
    const a1 = ((al_vec_ref(fx, 1n)).get(nth(1n, nth(1n, args))) ?? null);
    const inv = al_bool((!(al_vec_ref(lp, 1n)).has(a1)));
    const ti = ((al_vec_ref(fx, 1n)).get(nth(1n, nth((al_truthy(inv) ? 2n : 1n), args))) ?? null);
    const ei = ((al_vec_ref(fx, 1n)).get(nth(1n, nth((al_truthy(inv) ? 1n : 2n), args))) ?? null);
    const tps = (numberp(ti) ? ((al_vec_ref(fx, 3n)).get(ti) ?? null) : null);
    const rel = xaAirOptLoopRel(xaAirOptLoopDefOp(nth(0n, args), fx), inv);
    const ca = xaAirOptLoopDefArgs(nth(0n, args), fx);
    const f = ((stringp(rel) && (xaListLen(ca) === 2n)) ? xaAirOptLoopGform(rel, ca, lp, fx, gm) : null);
    if (((!(f === null)) &&
      numberp(ti) &&
      numberp(ei) &&
      (al_vec_ref(lp, 1n)).has(ti) &&
      (!(al_vec_ref(lp, 1n)).has(ei)) &&
      pairp(tps) &&
      (tail(tps) === null) &&
      (head(tps) === b))) {
      return [
        nth(1n, nth(0n, args)),
        nth(0n, f),
        nth(1n, f),
        nth((al_truthy(inv) ? 2n : 1n), args),
        nth((al_truthy(inv) ? 1n : 2n), args),
        inv,
        b,
        nth(2n, f),
        nth(3n, f),
        nth(4n, f)
      ];
    } else {
      return null;
    }
  }
}

/**
 * Next block of the header's spine after body block `b` of loop `lp`: b ends in a branch with one arm outside the
 * body and the other entering a non-header block that b alone enters, which is returned; else nil.
 */
export function xaAirOptLoopSpineNext(b: unknown, lp: unknown, fx: unknown): unknown {
  const rs = xaAirOptLoopBlkRefs(al_vec_ref(al_vec_ref(fx, 0n), b));
  const r1 = ((xaListLen(rs) === 2n) ? ((al_vec_ref(fx, 1n)).get(nth(1n, nth(0n, rs))) ?? null) : null);
  const r2 = ((xaListLen(rs) === 2n) ? ((al_vec_ref(fx, 1n)).get(nth(1n, nth(1n, rs))) ?? null) : null);
  const i1 = (numberp(r1) && al_bool((al_vec_ref(lp, 1n)).has(r1)));
  const i2 = (numberp(r2) && al_bool((al_vec_ref(lp, 1n)).has(r2)));
  const nx = ((al_truthy(i1) && (!al_truthy(i2))) ? r1 : ((al_truthy(i2) && (!al_truthy(i1))) ? r2 : null));
  const ps = (numberp(nx) ? ((al_vec_ref(fx, 3n)).get(nx) ?? null) : null);
  if ((pairp(ps) && (tail(ps) === null) && (head(ps) === b) && (!(nx === al_vec_ref(lp, 0n))))) {
    return nx;
  } else {
    return null;
  }
}

/**
 * Guard of loop `lp` at block `b` (xa-air-opt-loop-guard-at) or, in mode 2, at a block of the header's spine
 * (xa-air-opt-loop-spine-next, at most 4 deep), a deeper ordered guard beating the first `l.ne` one (`best`): the body
 * past the guard is entered only through its continuing arm, and earlier spine exits just leave the loop sooner.
 */
export function xaAirOptLoopGuardSp(b: unknown, lp: unknown, fx: unknown, gm: bigint, n: bigint, best: unknown): unknown {
  const g = xaAirOptLoopGuardAt(b, lp, fx, ((gm > 1n) ? 1n : gm));
  const nx = (((gm < 2n) || (n >= 4n)) ? null : xaAirOptLoopSpineNext(b, lp, fx));
  if ((pairp(g) && (!(al_truthy(nth(9n, g)))))) {
    return g;
  } else if ((nx === null)) {
    if ((best === null)) {
      return g;
    } else {
      return best;
    }
  } else {
    return xaAirOptLoopGuardSp(nx, lp, fx, gm, al_wrap((n + 1n)), ((best === null) ? g : best));
  }
}

/** True when operand `a` is the IV value X of parameter `p`: `(l.val.bits p)` for a tagged p, p itself otherwise. */
export function xaAirOptLoopXP(a: unknown, p: unknown, pval: unknown, fx: unknown): unknown {
  if (al_truthy(pval)) {
    return (
      al_equal(xaAirOptLoopDefOp(a, fx), "l.val.bits") &&
      al_equal(head(xaAirOptLoopDefArgs(a, fx)), [sym("var"), p])
    );
  } else {
    return al_equal(a, [sym("var"), p]);
  }
}

/**
 * Step c of `(l.add X (i c))` or `(l.add (i c) X)` over the IV value of `p`, or nil (c > 0, below 2^20, a
 * multiple of 8 when p is tagged).
 */
export function xaAirOptLoopAddStep(op: unknown, args: unknown, p: unknown, pval: unknown, fx: unknown): unknown {
  const c0 = ((xaListLen(args) === 2n) ? xaAirOptLoopImm(nth(1n, args)) : null);
  const c1 = ((xaListLen(args) === 2n) ? xaAirOptLoopImm(nth(0n, args)) : null);
  const c = ((numberp(c0) && al_truthy(xaAirOptLoopXP(nth(0n, args), p, pval, fx))) ? c0 : ((numberp(c1) && al_truthy(xaAirOptLoopXP(nth(1n, args), p, pval, fx))) ? c1 : null));
  if (((al_equal(op, "l.add") || al_equal(op, "l.add.ovf")) &&
    numberp(c) &&
    (c > 0n) &&
    (c < 1048576n) &&
    ((!al_truthy(pval)) || ((c & 7n) === 0n)))) {
    return c;
  } else {
    return null;
  }
}

/** Step of a plain-add latch value `u` of the IV `p`: `(l.add X (i c))`, or `(l.fix.word w)` of one for tagged p. */
export function xaAirOptLoopPlainStep(u: unknown, p: unknown, pval: unknown, fx: unknown): unknown {
  if ((!al_truthy(xaAirOptLicmVarP(u)))) {
    return null;
  } else if ((!al_truthy(pval))) {
    if (al_equal(xaAirOptLoopDefOp(u, fx), "l.add")) {
      return xaAirOptLoopAddStep("l.add", xaAirOptLoopDefArgs(u, fx), p, null, fx);
    } else {
      return null;
    }
  } else if (al_equal(xaAirOptLoopDefOp(u, fx), "l.fix.word")) {
    const w = head(xaAirOptLoopDefArgs(u, fx));
    if (al_equal(xaAirOptLoopDefOp(w, fx), "l.add")) {
      return xaAirOptLoopAddStep("l.add", xaAirOptLoopDefArgs(w, fx), p, true, fx);
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/**
 * Step `(c ovf-p slow-rs)` shared by every operand of worklist `ws` (walking non-header body joins of `lp`), each
 * operand a plain step (or, when `pval`, an overflow-merge step) with the same step `c`, or nil.
 */
export function xaAirOptLoopJoinIv(ws: unknown, p: unknown, pval: unknown, lp: unknown, fx: unknown, c: unknown, ovf: unknown, rs: unknown, seen: unknown, n: bigint): unknown {
  if ((ws === null)) {
    if (numberp(c)) {
      return [c, ovf, rs];
    } else {
      return null;
    }
  } else if (((n > 16n) || (!al_truthy(xaAirOptLicmVarP(head(ws)))))) {
    return null;
  } else {
    const a = head(ws);
    const c1 = xaAirOptLoopPlainStep(a, p, pval, fx);
    const ov = ((numberp(c1) || (!al_truthy(pval))) ? null : xaAirOptLoopOvfStep(a, lp, p, fx));
    if ((numberp(c1) && ((c === null) || al_equal(c, c1)))) {
      return xaAirOptLoopJoinIv(tail(ws), p, pval, lp, fx, c1, ovf, rs, seen, n);
    } else if ((pairp(ov) && ((c === null) || al_equal(c, nth(0n, ov))))) {
      return xaAirOptLoopJoinIv(tail(ws), p, pval, lp, fx, nth(0n, ov), true, append(nth(1n, ov), rs), seen, n);
    } else if (seen.has(nth(1n, a))) {
      return xaAirOptLoopJoinIv(tail(ws), p, pval, lp, fx, c, ovf, rs, seen, n);
    } else {
      const nx = xaAirOptLoopJoinInArgs(a, lp, fx);
      if ((nx === null)) {
        return null;
      } else {
        return xaAirOptLoopJoinIv(append(nx, tail(ws)), p, pval, lp, fx, c, ovf, rs, mapPut(seen, nth(1n, a), true), al_wrap((n + 1n)));
      }
    }
  }
}

/**
 * Classifies one incoming edge `q -> M` of an overflow-merge latch value: ('fast c flag) for `(l.fix.word w)` of a
 * `l.add.ovf` result, ('slow r flag) when q is reached only from the true arm of `br flag` in block r, else nil.
 */
export function xaAirOptLoopOvfEdge(q: unknown, mname: unknown, j: unknown, lp: unknown, p: unknown, fx: unknown): unknown {
  const blocks = al_vec_ref(fx, 0n);
  const al = xaAirOptLoopEdgeArgs(al_vec_ref(blocks, q), mname);
  const a = ((al_eq(al, sym("no")) || (j >= xaListLen(al))) ? null : nth(j, al));
  const w = (al_equal(xaAirOptLoopDefOp(a, fx), "l.fix.word") ? head(xaAirOptLoopDefArgs(a, fx)) : null);
  const wi = (al_truthy(xaAirOptLicmVarP(w)) ? xaAirOptLoopDef(nth(1n, w), fx) : null);
  const wds = ((wi === null) ? null : xaAirInstDsts(wi));
  const qps = ((al_vec_ref(fx, 3n)).get(q) ?? null);
  if (((!(wi === null)) &&
    (xaListLen(wds) === 2n) &&
    al_equal(nth(0n, head(wds)), nth(1n, w)) &&
    numberp(xaAirOptLoopAddStep(xaAirOptLicmOpstr(xaAirInstOp(wi)), xaAirInstArgs(wi), p, true, fx)) &&
    al_equal(xaAirOptLicmOpstr(xaAirInstOp(wi)), "l.add.ovf"))) {
    return [
      sym("fast"),
      xaAirOptLoopAddStep("l.add.ovf", xaAirInstArgs(wi), p, true, fx),
      nth(0n, nth(1n, wds))
    ];
  } else if ((pairp(qps) &&
    (tail(qps) === null) &&
    (al_vec_ref(lp, 1n)).has(head(qps)) &&
    (!(head(qps) === al_vec_ref(lp, 0n))))) {
    return xaAirOptLoopSlowEdge(q, head(qps), blocks);
  } else {
    return null;
  }
}

/** ('slow r flag) when block r ends in `br flag Q X` whose true arm is block q and false arm another block. */
export function xaAirOptLoopSlowEdge(q: unknown, r: unknown, blocks: unknown): unknown {
  const term = xaAirBlkTerm(al_vec_ref(blocks, r));
  const args = ((term === null) ? null : xaAirTermArgs(term));
  const qn = xaAirBlkName(al_vec_ref(blocks, q));
  if (((!(term === null)) &&
    al_equal(xaAirOptLicmOpstr(xaAirTermOp(term)), "br") &&
    (xaListLen(args) === 3n) &&
    al_truthy(xaAirOptLicmVarP(nth(0n, args))) &&
    al_truthy(xaAirOptLoopRefP(nth(1n, args))) &&
    al_truthy(xaAirOptLoopRefP(nth(2n, args))) &&
    al_equal(nth(1n, nth(1n, args)), qn) &&
    (!(al_equal(nth(1n, nth(2n, args)), qn))))) {
    return [sym("slow"), r, nth(1n, nth(0n, args))];
  } else {
    return null;
  }
}

/** Folds the edge classes of an overflow-merge latch value into (c flag slow-rs), or nil when inconsistent. */
export function xaAirOptLoopOvfFold(qs: unknown, mname: unknown, j: unknown, lp: unknown, p: unknown, fx: unknown, c: unknown, flag: unknown, rs: unknown): unknown {
  if ((qs === null)) {
    if ((numberp(c) && (!(flag === null)))) {
      return [c, flag, rs];
    } else {
      return null;
    }
  } else {
    const e = ((al_vec_ref(lp, 1n)).has(head(qs)) ? xaAirOptLoopOvfEdge(head(qs), mname, j, lp, p, fx) : null);
    if ((e === null)) {
      return null;
    } else if (al_eq(nth(0n, e), sym("fast"))) {
      if ((((c === null) || al_equal(c, nth(1n, e))) && ((flag === null) || al_equal(flag, nth(2n, e))))) {
        return xaAirOptLoopOvfFold(tail(qs), mname, j, lp, p, fx, nth(1n, e), nth(2n, e), rs);
      } else {
        return null;
      }
    } else if (((flag === null) || al_equal(flag, nth(2n, e)))) {
      return xaAirOptLoopOvfFold(tail(qs), mname, j, lp, p, fx, c, nth(2n, e), cons(nth(1n, e), rs));
    } else {
      return null;
    }
  }
}

/** Overflow-merge step (c slow-rs) of a tagged latch value `u` that is a body block parameter, or nil. */
export function xaAirOptLoopOvfStep(u: unknown, lp: unknown, p: unknown, fx: unknown): unknown {
  const site = (
    al_truthy(xaAirOptLicmVarP(u))
      ? xaAirOptLicmSite(nth(1n, u), al_vec_ref(fx, 2n), al_vec_ref(fx, 0n))
      : null
  );
  const m = ((pairp(site) && (nth(1n, site) === null)) ? nth(0n, site) : null);
  if (((m === null) || (m === al_vec_ref(lp, 0n)) || (!(al_vec_ref(lp, 1n)).has(m)))) {
    return null;
  } else {
    const mblk = al_vec_ref(al_vec_ref(fx, 0n), m);
    const j = xaAirOptLoopParamIdx(xaAirBlkParams(mblk), nth(1n, u), 0n);
    const r = xaAirOptLoopOvfFold(((al_vec_ref(fx, 3n)).get(m) ?? null), xaAirBlkName(mblk), j, lp, p, fx, null, null, null);
    if ((r === null)) {
      return null;
    } else {
      return [nth(0n, r), nth(2n, r)];
    }
  }
}

/**
 * Induction record #(pidx pname pval x l c t-ref e-ref form slow-rs cname inv-p gblk incl k eq) of a canonical loop with
 * a mode-0 header guard (xa-air-opt-loop-iv-x), or nil.
 */
export function xaAirOptLoopIv(lp: unknown, fx: unknown): unknown {
  return xaAirOptLoopIvX(lp, fx, 0n);
}

/**
 * Induction record of loop `lp` under guard mode `gm` (xa-air-opt-loop-guard-sp), or nil. A tagged IV must carry the
 * `fix` fact: its raw bits then never move under a GC, so every `(l.val.bits p)` agrees. inv-p marks an inverted
 * guard (exit on the true arm), gblk is the guard block; an `l.ne`/`l.eq` guard needs a power-of-two step.
 */
export function xaAirOptLoopIvX(lp: unknown, fx: unknown, gm: bigint): unknown {
  const g = xaAirOptLoopGuardSp(al_vec_ref(lp, 0n), lp, fx, gm, 0n, null);
  const h = al_vec_ref(lp, 0n);
  const hps = xaAirBlkParams(al_vec_ref(al_vec_ref(fx, 0n), h));
  const x = ((g === null) ? null : nth(1n, g));
  const xop = xaAirOptLoopDefOp(x, fx);
  const pv = ((!al_truthy(xaAirOptLicmVarP(x))) ? null : (al_equal(xop, "l.val.bits") ? head(xaAirOptLoopDefArgs(x, fx)) : x));
  const pn = (al_truthy(xaAirOptLicmVarP(pv)) ? nth(1n, pv) : null);
  const k = ((pn === null) ? -1n : xaAirOptLoopParamIdx(hps, pn, 0n));
  const pty = ((k < 0n) ? null : nth(1n, nth(k, hps)));
  const pval = al_equal(pty, "val");
  if (((k < 0n) ||
    (!(al_truthy(pval) || al_equal(pty, "i64"))) ||
    (al_truthy(pval) &&
      (!(al_equal(xop, "l.val.bits") && al_truthy(xaAirOptLicmTagP(nth(2n, nth(k, hps)), "fix"))))))) {
    return null;
  } else {
    const u = nth(k, al_vec_ref(lp, 6n));
    const c1 = xaAirOptLoopPlainStep(u, pn, pval, fx);
    const ov0 = ((numberp(c1) || (!al_truthy(pval))) ? null : xaAirOptLoopOvfStep(u, lp, pn, fx));
    const jv = (
      (numberp(c1) || pairp(ov0) || (gm === 0n))
        ? null
        : (() => {
          const as = xaAirOptLoopJoinInArgs(u, lp, fx);
          if ((as === null)) {
            return null;
          } else {
            return xaAirOptLoopJoinIv(as, pn, pval, lp, fx, null, null, null, new Map(), 0n);
          }
        })()
    );
    const c = (numberp(c1) ? c1 : (pairp(ov0) ? nth(0n, ov0) : (pairp(jv) ? nth(0n, jv) : null)));
    const ovp = (pairp(ov0) ? true : (pairp(jv) ? nth(1n, jv) : null));
    const rs = (pairp(ov0) ? nth(1n, ov0) : (pairp(jv) ? nth(2n, jv) : null));
    if ((al_truthy(nth(9n, g)) && numberp(c) && (!((c & al_wrap((c - 1n))) === 0n)))) {
      return null;
    } else if (numberp(c)) {
      return [
        k,
        pn,
        pval,
        x,
        nth(2n, g),
        c,
        nth(3n, g),
        nth(4n, g),
        (al_truthy(ovp) ? sym("ovf") : sym("add")),
        rs,
        nth(0n, g),
        nth(5n, g),
        nth(6n, g),
        nth(7n, g),
        nth(8n, g),
        nth(9n, g)
      ];
    } else {
      return null;
    }
  }
}

/** Adds fresh names for the parameters or instruction destinations `ds` to the value map: returns (vmap . taken). */
export function xaAirOptLoopNameVals(ds: unknown, fx: unknown, vmap: unknown, taken: unknown): unknown {
  if ((ds === null)) {
    return cons(vmap, taken);
  } else {
    const nn = xaAirOptLicmFresh(nth(0n, head(ds)), "_lc", 0n, al_vec_ref(fx, 2n), taken);
    return xaAirOptLoopNameVals(tail(ds), fx, mapPut(vmap, nth(0n, head(ds)), [sym("var"), nn]), mapPut(taken, nn, true));
  }
}

/** Adds fresh names for the destinations of insts[i..n) to the value map: returns (vmap . taken). */
export function xaAirOptLoopNameInsts(insts: unknown, i: bigint, n: bigint, fx: unknown, vmap: unknown, taken: unknown): unknown {
  if ((i >= n)) {
    return cons(vmap, taken);
  } else {
    const r = xaAirOptLoopNameVals(xaAirInstDsts(al_vec_ref(insts, i)), fx, vmap, taken);
    return xaAirOptLoopNameInsts(insts, al_wrap((i + 1n)), n, fx, head(r), tail(r));
  }
}

/** Fresh block and value names for a clone of `blks` (block records): returns #(bmap vmap taken). */
export function xaAirOptLoopNameBlks(blks: unknown, fx: unknown, sfx: unknown, bmap: unknown, vmap: unknown, taken: unknown): unknown {
  if ((blks === null)) {
    return [bmap, vmap, taken];
  } else {
    const blk = head(blks);
    const bn = xaAirOptLoopFreshBlk(xaAirBlkName(blk), sfx, 0n, al_vec_ref(fx, 1n), taken);
    const r1 = xaAirOptLoopNameVals(xaAirBlkParams(blk), fx, vmap, mapPut(taken, bn, true));
    const insts = xaAirBlkInsts(blk);
    const r2 = xaAirOptLoopNameInsts(insts, 0n, al_len(insts), fx, head(r1), tail(r1));
    return xaAirOptLoopNameBlks(tail(blks), fx, sfx, mapPut(bmap, xaAirBlkName(blk), bn), head(r2), tail(r2));
  }
}

/** Destinations or parameters renamed through the value map. */
export function xaAirOptLoopRenDs(ds: unknown, vmap: unknown, acc: unknown): unknown {
  if ((ds === null)) {
    return reverse(acc);
  } else {
    const d = head(ds);
    return xaAirOptLoopRenDs(tail(ds), vmap, cons((vmap.has(nth(0n, d)) ? cons(nth(1n, (vmap.get(nth(0n, d)) ?? null)), tail(d)) : d), acc));
  }
}

/** Block parameters renamed through the value map, their `len-of` facts rewritten too. */
export function xaAirOptLoopRenParams(ps: unknown, vmap: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return reverse(acc);
  } else {
    const p = head(ps);
    const nn = (vmap.has(nth(0n, p)) ? nth(1n, (vmap.get(nth(0n, p)) ?? null)) : nth(0n, p));
    return xaAirOptLoopRenParams(tail(ps), vmap, cons(
      (
        pairp(tail(tail(p)))
          ? [nn, nth(1n, p), xaAirOptSubstFacts(nth(2n, p), vmap, null)]
          : cons(nn, tail(p))
      ),
      acc
    ));
  }
}

/** Instructions of a cloned block: operands substituted and destinations renamed. */
export function xaAirOptLoopRenInsts(insts: unknown, i: bigint, n: bigint, vmap: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return xaAirListToVec(reverse(acc));
  } else {
    const ins = xaAirOptSubstInst(al_vec_ref(insts, i), vmap);
    return xaAirOptLoopRenInsts(insts, al_wrap((i + 1n)), n, vmap, cons(
      xaAirMkInst(
        xaAirOptLoopRenDs(xaAirInstDsts(ins), vmap, null),
        xaAirInstOp(ins),
        xaAirInstArgs(ins),
        xaAirInstFacts(ins),
        xaAirInstSrc(ins),
        xaAirInstAttrs(ins)
      ),
      acc
    ));
  }
}

/** Clone of one block under (bmap vmap): renamed parameters, instructions, edge arguments and in-loop targets. */
export function xaAirOptLoopCloneBlk(blk: unknown, bmap: unknown, vmap: unknown): unknown {
  const insts = xaAirBlkInsts(blk);
  return xaAirMkBlk(
    -1n,
    (bmap.get(xaAirBlkName(blk)) ?? null),
    xaAirOptLoopRenParams(xaAirBlkParams(blk), vmap, null),
    xaAirOptLoopRenInsts(insts, 0n, al_len(insts), vmap, null),
    xaAirOptLoopRtTerm(xaAirOptSubstTerm(xaAirBlkTerm(blk), vmap), bmap, null, null),
    xaAirBlkAttrs(blk)
  );
}

/** Clones the blocks `blks`: returns #(new-blocks bmap vmap taken), new blocks in the order of `blks`. */
export function xaAirOptLoopClone(blks: unknown, fx: unknown, sfx: unknown, taken: unknown): unknown {
  const nm = xaAirOptLoopNameBlks(blks, fx, sfx, new Map(), new Map(), taken);
  return [
    xaAirOptLoopCloneList(blks, al_vec_ref(nm, 0n), al_vec_ref(nm, 1n), null),
    al_vec_ref(nm, 0n),
    al_vec_ref(nm, 1n),
    al_vec_ref(nm, 2n)
  ];
}

/** Tail-recursive list loop of xa-air-opt-loop-clone. */
export function xaAirOptLoopCloneList(blks: unknown, bmap: unknown, vmap: unknown, acc: unknown): unknown {
  if ((blks === null)) {
    return reverse(acc);
  } else {
    return xaAirOptLoopCloneList(tail(blks), bmap, vmap, cons(xaAirOptLoopCloneBlk(head(blks), bmap, vmap), acc));
  }
}

/** Current block records of `bids` from the working replacement map `rm` (falling back to the original blocks). */
export function xaAirOptLoopCurBlks(bids: unknown, rm: unknown, blocks: unknown, acc: unknown): unknown {
  if ((bids === null)) {
    return reverse(acc);
  } else {
    return xaAirOptLoopCurBlks(tail(bids), rm, blocks, cons((rm.has(head(bids)) ? (rm.get(head(bids)) ?? null) : al_vec_ref(blocks, head(bids))), acc));
  }
}

/** Replaces, in a block list, the block named `name` by the block record `nblk`. */
export function xaAirOptLoopReplaceNamed(blks: unknown, name: unknown, nblk: unknown, acc: unknown): unknown {
  if ((blks === null)) {
    return reverse(acc);
  } else if (al_equal(xaAirBlkName(head(blks)), name)) {
    return xaAirOptLoopReplaceNamed(tail(blks), name, nblk, cons(nblk, acc));
  } else {
    return xaAirOptLoopReplaceNamed(tail(blks), name, nblk, cons(head(blks), acc));
  }
}

/** Block named `name` in a block list, or nil. */
export function xaAirOptLoopFindNamed(blks: unknown, name: unknown): unknown {
  if ((blks === null)) {
    return null;
  } else if (al_equal(xaAirBlkName(head(blks)), name)) {
    return head(blks);
  } else {
    return xaAirOptLoopFindNamed(tail(blks), name);
  }
}

/**
 * Dispatch skeleton #(dname dparams am taken): fresh copies of the header parameters (facts kept) mapping each header
 * parameter name to its copy.
 */
export function xaAirOptLoopDisp(lp: unknown, fx: unknown, taken: unknown): unknown {
  const hps = xaAirBlkParams(al_vec_ref(al_vec_ref(fx, 0n), al_vec_ref(lp, 0n)));
  const dn = xaAirOptLoopFreshBlk(al_vec_ref(lp, 5n), "_lvd", 0n, al_vec_ref(fx, 1n), taken);
  const r = xaAirOptLoopNameVals(hps, fx, new Map(), mapPut(taken, dn, true));
  const dps = xaAirOptLoopRenParams(hps, head(r), null);
  return [dn, dps, xaAirOptLoopAmFrom(hps, xaAirOptLoopParamVars(dps, null), new Map()), tail(r)];
}

/**
 * New function from the original blocks with replacements `rm` (id -> block) and appended blocks `extra`; the
 * preheader's edge to the header is redirected to the block named `dname`.
 */
export function xaAirOptLoopAssemble(fn: unknown, fx: unknown, lp: unknown, rm: unknown, extra: unknown, dname: unknown): unknown {
  const pre = al_vec_ref(lp, 4n);
  const pblk = (rm.has(pre) ? (rm.get(pre) ?? null) : al_vec_ref(al_vec_ref(fx, 0n), pre));
  const rm2 = mapPut(rm, pre, xaAirOptLoopRetarget(pblk, mapPut(new Map(), al_vec_ref(lp, 5n), dname), null, null));
  return xaAirOptRebuildFn(
    fn,
    xaAirListToVec(xaAirOptLoopBlkList(al_vec_ref(fx, 0n), 0n, al_len(al_vec_ref(fx, 0n)), rm2, extra, null))
  );
}

/** Tail-recursive block list builder of xa-air-opt-loop-assemble. */
export function xaAirOptLoopBlkList(blocks: unknown, i: bigint, n: bigint, rm: unknown, extra: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return xaRevPrepend(acc, extra);
  } else {
    return xaAirOptLoopBlkList(blocks, al_wrap((i + 1n)), n, rm, extra, cons((rm.has(i) ? (rm.get(i) ?? null) : al_vec_ref(blocks, i)), acc));
  }
}

/** Dispatch block from a skeleton, the materialization state's instructions and a terminator. */
export function xaAirOptLoopDispBlk(dk: unknown, ms: unknown, term: unknown): unknown {
  return xaAirMkBlk(
    -1n,
    al_vec_ref(dk, 0n),
    al_vec_ref(dk, 1n),
    xaAirListToVec(reverse(al_vec_ref(ms, 0n))),
    term,
    null
  );
}

/** Entry IV value B0 at the dispatch block: the raw bits of the entry operand of a tagged IV, the operand otherwise. */
export function xaAirOptLoopB0(iv: unknown, dk: unknown, ms: unknown, fx: unknown): unknown {
  const a0 = ((al_vec_ref(dk, 2n)).get(al_vec_ref(iv, 1n)) ?? null);
  if (al_truthy(al_vec_ref(iv, 2n))) {
    return xaAirOptLoopEmit(ms, "lv_b0", "i64", "l.val.bits", [a0], fx);
  } else {
    return cons(a0, ms);
  }
}

/**
 * Conjunction of `b1` operands as one `b1` value: zero-extended, and-ed (xa-air-opt-loop-fold), compared with 0.
 * Returns (operand . state).
 */
export function xaAirOptLoopAll(cs: unknown, ms: unknown, fx: unknown): unknown {
  if ((tail(cs) === null)) {
    return cons(head(cs), ms);
  } else {
    const a = xaAirOptLoopFold("l.and", cs, ms, fx);
    return xaAirOptLoopEmit(tail(a), "lv_ok", "b1", "l.ne", [head(a), [sym("imm-i"), 0n]], fx);
  }
}

/**
 * Bitwise `op` (`l.and` or `l.or`) of the zero-extended `b1` operands `cs` (duplicates once) as one `i64` operand, each
 * extension and fold step placed right after the instruction of state `ms` that defines its operand (operands defined
 * outside `ms` fold first). Every flag of a dispatch then dies where it is made instead of all of them staying live,
 * and spilled, until one chain at the end; the value is the same (`and` / `or` are associative, commutative and
 * idempotent). Returns (operand . state).
 */
export function xaAirOptLoopFold(op: unknown, cs: unknown, ms: unknown, fx: unknown): unknown {
  const defs = xaAirOptLoopFoldDefs(al_vec_ref(ms, 0n), new Map());
  const s0 = xaAirOptLoopFoldOuts(op, cs, defs, new Map(), cons(null, [null, al_vec_ref(ms, 1n), al_vec_ref(ms, 2n)]), fx);
  return xaAirOptLoopFoldWalk(op, reverse(al_vec_ref(ms, 0n)), xaAirOptLoopFoldPend(cs, defs, new Map()), head(s0), tail(s0), fx);
}

/** Map of every destination name of the instructions `insts`. */
export function xaAirOptLoopFoldDefs(insts: unknown, m: unknown): unknown {
  if ((insts === null)) {
    return m;
  } else {
    return xaAirOptLoopFoldDefs(tail(insts), xaAirOptLoopFoldDs(xaAirInstDsts(head(insts)), m));
  }
}

/** The map `m` with the names of destinations `ds` added. */
export function xaAirOptLoopFoldDs(ds: unknown, m: unknown): unknown {
  if ((ds === null)) {
    return m;
  } else {
    return xaAirOptLoopFoldDs(tail(ds), mapPut(m, nth(0n, head(ds)), true));
  }
}

/** Map of the variable operands of `cs` that `defs` defines (folded during the walk). */
export function xaAirOptLoopFoldPend(cs: unknown, defs: unknown, m: unknown): unknown {
  if ((cs === null)) {
    return m;
  } else if ((al_truthy(xaAirOptLicmVarP(head(cs))) && defs.has(nth(1n, head(cs))))) {
    return xaAirOptLoopFoldPend(tail(cs), defs, mapPut(m, nth(1n, head(cs)), true));
  } else {
    return xaAirOptLoopFoldPend(tail(cs), defs, m);
  }
}

/**
 * Folds the operands of `cs` that `defs` does not define (each distinct one once, `seen` by text) into the pair
 * (acc . state), acc nil before the first. Returns the pair.
 */
export function xaAirOptLoopFoldOuts(op: unknown, cs: unknown, defs: unknown, seen: unknown, s: unknown, fx: unknown): unknown {
  if ((cs === null)) {
    return s;
  } else if ((seen.has(al_str(head(cs))) ||
    (al_truthy(xaAirOptLicmVarP(head(cs))) && defs.has(nth(1n, head(cs)))))) {
    return xaAirOptLoopFoldOuts(op, tail(cs), defs, seen, s, fx);
  } else {
    return xaAirOptLoopFoldOuts(op, tail(cs), defs, mapPut(seen, al_str(head(cs)), true), xaAirOptLoopFoldOne(op, head(cs), head(s), tail(s), fx), fx);
  }
}

/** Zero-extension of `c` folded into `acc` (nil: the extension itself becomes the accumulator). Returns (acc . state). */
export function xaAirOptLoopFoldOne(op: unknown, c: unknown, acc: unknown, ms: unknown, fx: unknown): unknown {
  const z = xaAirOptLoopEmit(ms, "lv_z", "i64", "l.zext", [[sym("imm-type"), "i64"], c], fx);
  if ((acc === null)) {
    return z;
  } else {
    return xaAirOptLoopEmit(tail(z), (al_equal(op, "l.and") ? "lv_a" : "lv_or"), "i64", op, [acc, head(z)], fx);
  }
}

/**
 * Forward walk of xa-air-opt-loop-fold over the instructions `insts` in order: each is re-emitted, then every pending
 * flag among its destinations is folded once. Returns (acc . state).
 */
export function xaAirOptLoopFoldWalk(op: unknown, insts: unknown, pend: unknown, acc: unknown, ms: unknown, fx: unknown): unknown {
  if ((insts === null)) {
    return cons(acc, ms);
  } else {
    const r = xaAirOptLoopFoldDsts(op, xaAirInstDsts(head(insts)), pend, acc, [cons(head(insts), al_vec_ref(ms, 0n)), al_vec_ref(ms, 1n), al_vec_ref(ms, 2n)], fx);
    return xaAirOptLoopFoldWalk(op, tail(insts), al_vec_ref(r, 0n), al_vec_ref(r, 1n), al_vec_ref(r, 2n), fx);
  }
}

/** Folds the pending flags among destinations `ds` (removing them from `pend`): returns #(pend acc state). */
export function xaAirOptLoopFoldDsts(op: unknown, ds: unknown, pend: unknown, acc: unknown, ms: unknown, fx: unknown): unknown {
  if ((ds === null)) {
    return [pend, acc, ms];
  } else if (pend.has(nth(0n, head(ds)))) {
    const f = xaAirOptLoopFoldOne(op, [sym("var"), nth(0n, head(ds))], acc, ms, fx);
    return xaAirOptLoopFoldDsts(op, tail(ds), mapDel(pend, nth(0n, head(ds))), head(f), tail(f), fx);
  } else {
    return xaAirOptLoopFoldDsts(op, tail(ds), pend, acc, ms, fx);
  }
}

/** True when every latch block in `latches` passes `(var pname)` unchanged at parameter index `k` of header `hname`. */
export function xaAirOptLoopAllLatchesInvP(latches: unknown, hname: unknown, pname: unknown, k: bigint, blocks: unknown): unknown {
  if ((latches === null)) {
    return true;
  } else {
    const al = xaAirOptLoopEdgeArgs(al_vec_ref(blocks, head(latches)), hname);
    if (((!(al_eq(al, sym("no")))) && (k < xaListLen(al)) && al_equal(nth(k, al), [sym("var"), pname]))) {
      return xaAirOptLoopAllLatchesInvP(tail(latches), hname, pname, k, blocks);
    } else {
      return null;
    }
  }
}

/** Common variable name passed at parameter index `k` by all outside predecessors `outs` into `hname`, or nil. */
export function xaAirOptLoopOutsSameVar(outs: unknown, hname: unknown, k: bigint, blocks: unknown, cur: unknown): unknown {
  if ((outs === null)) {
    return cur;
  } else {
    const al = xaAirOptLoopEdgeArgs(al_vec_ref(blocks, head(outs)), hname);
    const a = (((!(al_eq(al, sym("no")))) && (k < xaListLen(al))) ? nth(k, al) : null);
    if ((al_truthy(xaAirOptLicmVarP(a)) && ((cur === null) || al_equal(cur, nth(1n, a))))) {
      return xaAirOptLoopOutsSameVar(tail(outs), hname, k, blocks, nth(1n, a));
    } else {
      return null;
    }
  }
}

/** True when fact `f` is already present in `facts`. */
export function xaAirOptLoopFactMemP(f: unknown, facts: unknown): unknown {
  if ((facts === null)) {
    return null;
  } else if (al_equal(head(facts), f)) {
    return true;
  } else {
    return xaAirOptLoopFactMemP(f, tail(facts));
  }
}

/** Merges propagatable facts (`fix`, `kind`, and dominating `len-of`) from `src-facts` into `dst-facts`. */
export function xaAirOptLoopMergeFacts(srcFacts: unknown, dstFacts: unknown, pty: unknown, h: unknown, fx: unknown, changed: unknown): unknown {
  if ((srcFacts === null)) {
    return cons(dstFacts, changed);
  } else {
    const f = head(srcFacts);
    const ok = (al_truthy(xaAirOptLoopFactMemP(f, dstFacts)) ? null : ((al_equal(pty, "val") && al_equal(al_str(f), "fix")) ? true : ((al_equal(pty, "val") && pairp(f) && al_equal(al_str(head(f)), "kind")) ? true : ((al_equal(pty, "i64") && pairp(f) && al_equal(al_str(head(f)), "len-of") && pairp(tail(f))) ? (() => {
      const vb = xaAirOptLoopDblk(nth(1n, f), fx);
      return (numberp(vb) ? xaAirVDomP(vb, h, al_vec_ref(fx, 5n)) : null);
    })() : null))));
    return xaAirOptLoopMergeFacts(tail(srcFacts), (al_truthy(ok) ? cons(f, dstFacts) : dstFacts), pty, h, fx, (al_truthy(changed) ? changed : ok));
  }
}

/** Propagates invariant facts into the parameters of one loop header `h`: returns (new-params extra-fm changed-p). */
export function xaAirOptLoopPropParams(ps: unknown, k: bigint, h: unknown, hname: unknown, latches: unknown, outs: unknown, fx: unknown, fm: unknown, acc: unknown, changed: unknown): unknown {
  if ((ps === null)) {
    return [reverse(acc), fm, changed];
  } else {
    const p = head(ps);
    const pn = nth(0n, p);
    const pty = nth(1n, p);
    const pfs = (pairp(tail(tail(p))) ? nth(2n, p) : null);
    const src = (
      ((al_equal(pty, "val") || al_equal(pty, "i64")) &&
        al_truthy(xaAirOptLoopAllLatchesInvP(latches, hname, pn, k, al_vec_ref(fx, 0n))))
        ? xaAirOptLoopOutsSameVar(outs, hname, k, al_vec_ref(fx, 0n), null)
        : null
    );
    const sfs = ((src === null) ? null : (fm.has(src) ? (fm.get(src) ?? null) : xaAirOptLicmFactsOf(src, al_vec_ref(fx, 2n))));
    const mg = ((sfs === null) ? cons(pfs, null) : xaAirOptLoopMergeFacts(sfs, pfs, pty, h, fx, null));
    const np = (al_truthy(tail(mg)) ? [pn, pty, head(mg)] : p);
    const fm2 = (al_truthy(tail(mg)) ? mapPut(fm, pn, head(mg)) : fm);
    return xaAirOptLoopPropParams(tail(ps), al_wrap((k + 1n)), h, hname, latches, outs, fx, fm2, cons(np, acc), (al_truthy(changed) ? changed : tail(mg)));
  }
}

/** Walks RPO headers (outer before inner) propagating invariant `kind`, `fix` and `len-of` facts across nested loops. */
export function xaAirOptLoopPropHdrs(rpo: unknown, fx: unknown, rm: unknown, fm: unknown, changed: unknown): unknown {
  if ((rpo === null)) {
    return cons(rm, changed);
  } else {
    const h = head(rpo);
    if ((!(al_vec_ref(fx, 6n)).has(h))) {
      return xaAirOptLoopPropHdrs(tail(rpo), fx, rm, fm, changed);
    } else {
      const blocks = al_vec_ref(fx, 0n);
      const latches = ((al_vec_ref(fx, 6n)).get(h) ?? null);
      const body = xaAirOptLicmBodyWl(latches, mapPut(new Map(), h, true), al_vec_ref(fx, 3n), al_vec_ref(fx, 7n));
      const outs = xaAirOptLicmOutsidePreds(((al_vec_ref(fx, 3n)).get(h) ?? null), body, null);
      const hblk = al_vec_ref(blocks, h);
      const res = (
        (outs === null)
          ? null
          : xaAirOptLoopPropParams(xaAirBlkParams(hblk), 0n, h, xaAirBlkName(hblk), latches, outs, fx, fm, null, null)
      );
      if (((!(res === null)) && al_truthy(nth(2n, res)))) {
        const h2 = xaAirMkBlk(
          h,
          xaAirBlkName(hblk),
          nth(0n, res),
          xaAirBlkInsts(hblk),
          xaAirBlkTerm(hblk),
          xaAirBlkAttrs(hblk)
        );
        return xaAirOptLoopPropHdrs(tail(rpo), fx, mapPut(rm, h, h2), nth(1n, res), true);
      } else {
        return xaAirOptLoopPropHdrs(tail(rpo), fx, rm, ((res === null) ? fm : nth(1n, res)), changed);
      }
    }
  }
}

/**
 * Propagates invariant vector/string `kind`, `fix`, and dominating `len-of` facts across the nested loop headers of
 * `fn`, given its already built (non-nil) function context `fx`.
 */
export function xaAirOptLoopPropFactsFx(fn: unknown, fx: unknown): unknown {
  const r = xaAirOptLoopPropHdrs(al_vec_ref(fx, 4n), fx, new Map(), new Map(), null);
  if ((!al_truthy(tail(r)))) {
    return fn;
  } else {
    return xaAirOptOptRebuildOrNoop(fn, fx, head(r));
  }
}

/** Rebuilds `fn` from `fx` with replaced blocks `rm`. */
export function xaAirOptOptRebuildOrNoop(fn: unknown, fx: unknown, rm: unknown): unknown {
  return xaAirOptRebuildFn(
    fn,
    xaAirListToVec(xaAirOptLoopBlkList(al_vec_ref(fx, 0n), 0n, al_len(al_vec_ref(fx, 0n)), rm, null, null))
  );
}

/** True when operand `a` is the untagged IV `u`: `(l.sar X 3)` for a tagged IV, `(var pn)` otherwise. */
export function xaAirOptLoopUP(a: unknown, pn: unknown, pval: unknown, fx: unknown): unknown {
  if (al_truthy(pval)) {
    return (
      al_equal(xaAirOptLoopDefOp(a, fx), "l.sar")
        ? (
          al_equal(nth(1n, xaAirOptLoopDefArgs(a, fx)), [sym("imm-i"), 3n])
            ? xaAirOptLoopXP(nth(0n, xaAirOptLoopDefArgs(a, fx)), pn, true, fx)
            : null
        )
        : null
    );
  } else {
    return al_equal(a, [sym("var"), pn]);
  }
}

/** True when operand `k` is a loop-invariant `i64` constant or variable. */
export function xaAirOptLoopInvI64P(k: unknown, lp: unknown, fx: unknown): unknown {
  return (
    numberp(xaAirOptLoopImm(k))
      ? true
      : (
        al_truthy(xaAirOptLicmVarP(k))
          ? (
            al_equal(xaAirOptLicmTypeOf(nth(1n, k), al_vec_ref(fx, 2n)), "i64")
              ? xaAirOptLoopInvP(k, lp, fx)
              : null
          )
          : null
      )
  );
}

/**
 * Linear form (s S ts c), S dropped when s = 0, or nil past the small ranges the dispatch assumes (|s|, |k| <= 2^20,
 * |c| <= 2^32, at most 4 terms).
 */
export function xaAirOptLoopLinMk(s: bigint, sv: unknown, ts: unknown, c: bigint): unknown {
  if (((s > 1048576n) ||
    (s < -1048576n) ||
    (c > 4294967296n) ||
    (c < -4294967296n) ||
    (xaListLen(ts) > 4n) ||
    (!al_truthy(xaAirOptLoopLinSmallP(ts))))) {
    return null;
  } else {
    return [s, ((s === 0n) ? null : sv), ts, c];
  }
}

/** True when every term coefficient of `ts` lies in -2^20..2^20. */
export function xaAirOptLoopLinSmallP(ts: unknown): unknown {
  if ((ts === null)) {
    return true;
  } else if (((head(head(ts)) > 1048576n) || (head(head(ts)) < -1048576n))) {
    return null;
  } else {
    return xaAirOptLoopLinSmallP(tail(ts));
  }
}

/** Term list `ts` with `(k . a)` added: k joins the coefficient of an equal operand (a zero sum drops the term). */
export function xaAirOptLoopLinT1(ts: unknown, k: bigint, a: unknown, acc: unknown): unknown {
  if ((ts === null)) {
    if ((k === 0n)) {
      return reverse(acc);
    } else {
      return reverse(cons(cons(k, a), acc));
    }
  } else if (al_equal(tail(head(ts)), a)) {
    return xaRevPrepend(
      acc,
      (
        (al_wrap((k + head(head(ts)))) === 0n)
          ? tail(ts)
          : cons(cons(al_wrap((k + head(head(ts)))), a), tail(ts))
      )
    );
  } else {
    return xaAirOptLoopLinT1(tail(ts), k, a, cons(head(ts), acc));
  }
}

/** Term list `ts` plus every term of `us` scaled by `k`. */
export function xaAirOptLoopLinTs(ts: unknown, us: unknown, k: bigint): unknown {
  if ((us === null)) {
    return ts;
  } else {
    return xaAirOptLoopLinTs(xaAirOptLoopLinT1(ts, al_wrap((k * head(head(us)))), tail(head(us)), null), tail(us), k);
  }
}

/** Linear form l1 + k*l2 (|k| at most 2^20), or nil when either is nil or both scale the base by different strides. */
export function xaAirOptLoopLinAdd(l1: unknown, l2: unknown, k: bigint): unknown {
  if (((l1 === null) ||
    (l2 === null) ||
    ((!(nth(0n, l1) === 0n)) && (!(nth(0n, l2) === 0n)) && (!(al_equal(nth(1n, l1), nth(1n, l2))))))) {
    return null;
  } else {
    return xaAirOptLoopLinMk(al_wrap((nth(0n, l1) + al_wrap((k * nth(0n, l2))))), ((nth(0n, l1) === 0n) ? nth(1n, l2) : nth(1n, l1)), xaAirOptLoopLinTs(nth(2n, l1), nth(2n, l2), k), al_wrap((nth(3n, l1) + al_wrap((k * nth(3n, l2))))));
  }
}

/** Form (s y nil 0) when `l` is a pure multiple (s nil nil 0) of the base and `y` an invariant `i64` operand, else nil. */
export function xaAirOptLoopLinStr(l: unknown, y: unknown, lp: unknown, fx: unknown): unknown {
  if ((pairp(l) &&
    (!(nth(0n, l) === 0n)) &&
    (nth(1n, l) === null) &&
    (nth(2n, l) === null) &&
    (nth(3n, l) === 0n) &&
    al_truthy(xaAirOptLoopInvI64P(y, lp, fx)))) {
    return [nth(0n, l), y, null, 0n];
  } else {
    return null;
  }
}

/**
 * Linear form (s S ts c) of `i64` operand `a` over IV base B (`b` 'u: untagged, 'x: raw tagged bits): s*B (times the
 * invariant stride S) + sum of k*t over the invariant terms (k . t) of ts + c, through sums, differences, shifts,
 * disjoint-bit `l.or`, and constant multiples, and a pure multiple of B times one invariant operand; else nil.
 */
export function xaAirOptLoopLin(a: unknown, b: unknown, lp: unknown, iv: unknown, fx: unknown, d: bigint): unknown {
  const op = xaAirOptLoopDefOp(a, fx);
  const args = xaAirOptLoopDefArgs(a, fx);
  const x = nth(0n, args);
  const y = nth(1n, args);
  const ky = xaAirOptLoopImm(y);
  const kx = xaAirOptLoopImm(x);
  const ka = xaAirOptLoopImm(a);
  if (numberp(ka)) {
    return xaAirOptLoopLinMk(0n, null, null, ka);
  } else if (al_truthy((
    al_eq(b, sym("u"))
      ? xaAirOptLoopUP(a, al_vec_ref(iv, 1n), al_vec_ref(iv, 2n), fx)
      : xaAirOptLoopXP(a, al_vec_ref(iv, 1n), true, fx)
  ))) {
    return [1n, null, null, 0n];
  } else if (al_truthy(xaAirOptLoopInvI64P(a, lp, fx))) {
    return [0n, null, [cons(1n, a)], 0n];
  } else if (((d > 8n) || (!(xaListLen(args) === 2n)))) {
    return null;
  } else if ((al_equal(op, "l.add") || al_equal(op, "l.sub"))) {
    return xaAirOptLoopLinAdd(xaAirOptLoopLin1(x, b, lp, iv, fx, d), xaAirOptLoopLin1(y, b, lp, iv, fx, d), (al_equal(op, "l.add") ? 1n : -1n));
  } else if ((al_equal(op, "l.or") && numberp(ky) && al_truthy(xaAirOptOrDisjointP(x, ky, fx)))) {
    return xaAirOptLoopLinAdd(xaAirOptLoopLin1(x, b, lp, iv, fx, d), xaAirOptLoopLinMk(0n, null, null, ky), 1n);
  } else if ((al_equal(op, "l.or") && numberp(kx) && al_truthy(xaAirOptOrDisjointP(y, kx, fx)))) {
    return xaAirOptLoopLinAdd(xaAirOptLoopLin1(y, b, lp, iv, fx, d), xaAirOptLoopLinMk(0n, null, null, kx), 1n);
  } else if ((al_equal(op, "l.shl") && numberp(ky) && (ky >= 0n) && (ky <= 20n))) {
    return xaAirOptLoopLinAdd([0n, null, null, 0n], xaAirOptLoopLin1(x, b, lp, iv, fx, d), al_wrap((1n << (ky & 63n))));
  } else if ((!(al_equal(op, "l.mul")))) {
    return null;
  } else if ((numberp(ky) && (ky <= 1048576n) && (ky >= -1048576n))) {
    return xaAirOptLoopLinAdd([0n, null, null, 0n], xaAirOptLoopLin1(x, b, lp, iv, fx, d), ky);
  } else if ((numberp(kx) && (kx <= 1048576n) && (kx >= -1048576n))) {
    return xaAirOptLoopLinAdd([0n, null, null, 0n], xaAirOptLoopLin1(y, b, lp, iv, fx, d), kx);
  } else {
    const s1 = xaAirOptLoopLinStr(xaAirOptLoopLin1(x, b, lp, iv, fx, d), y, lp, fx);
    if ((s1 === null)) {
      return xaAirOptLoopLinStr(xaAirOptLoopLin1(y, b, lp, iv, fx, d), x, lp, fx);
    } else {
      return s1;
    }
  }
}

/** Linear form (xa-air-opt-loop-lin) of the subexpression `a` one level deeper. */
export function xaAirOptLoopLin1(a: unknown, b: unknown, lp: unknown, iv: unknown, fx: unknown, d: bigint): unknown {
  return xaAirOptLoopLin(a, b, lp, iv, fx, al_wrap((d + 1n)));
}

/**
 * Index spec (l base sar) of bounds-check index `i`: its linear form (xa-air-opt-loop-lin) over the untagged IV
 * ('u), or for a tagged IV over its raw bits ('x), inside `(l.sar W 3)` (sar t) or raw (checked against the length
 * shifted left by 3); else nil.
 */
export function xaAirOptLoopIdx(i: unknown, lp: unknown, iv: unknown, fx: unknown): unknown {
  const l = xaAirOptLoopLin(i, sym("u"), lp, iv, fx, 0n);
  const su = (al_truthy(al_vec_ref(iv, 2n)) ? xaAirOptLoopIdxSarU(i, iv, fx) : null);
  const sa = xaAirOptLoopDefArgs(i, fx);
  if ((!(l === null))) {
    return [l, sym("u"), null];
  } else if ((!(su === null))) {
    return [su, sym("u"), null];
  } else if ((!(al_truthy(al_vec_ref(iv, 2n))))) {
    return null;
  } else if ((al_equal(xaAirOptLoopDefOp(i, fx), "l.sar") && al_equal(nth(1n, sa), [sym("imm-i"), 3n]))) {
    const w = xaAirOptLoopLin(head(sa), sym("x"), lp, iv, fx, 0n);
    if ((w === null)) {
      return null;
    } else {
      return [w, sym("x"), true];
    }
  } else {
    const w = xaAirOptLoopLin(i, sym("x"), lp, iv, fx, 0n);
    if ((w === null)) {
      return null;
    } else {
      return [w, sym("x"), null];
    }
  }
}

/**
 * Bounds check `(bid cname n-opnd spec)` of body block `b`: it ends in `br (l.ult I N) ...` defined in b, with I an
 * index of spec xa-air-opt-loop-idx (not a negative constant, which always wraps from the end) and N an invariant
 * length operand; else nil.
 */
export function xaAirOptLoopCheck(b: unknown, lp: unknown, iv: unknown, fx: unknown): unknown {
  const term = xaAirBlkTerm(al_vec_ref(al_vec_ref(fx, 0n), b));
  const args = ((term === null) ? null : xaAirTermArgs(term));
  const c = (
    ((!(term === null)) &&
      al_equal(xaAirOptLicmOpstr(xaAirTermOp(term)), "br") &&
      (xaListLen(args) === 3n) &&
      al_truthy(xaAirOptLicmVarP(nth(0n, args))))
      ? nth(0n, args)
      : null
  );
  const cop = (
    ((!(c === null)) && al_equal(xaAirOptLoopDblk(nth(1n, c), fx), b))
      ? xaAirOptLoopDefOp(c, fx)
      : ""
  );
  const ca = ((al_equal(cop, "l.ult") || al_equal(cop, "l.ule")) ? xaAirOptLoopDefArgs(c, fx) : null);
  const n = (pairp(ca) ? nth(1n, ca) : null);
  const k0 = ((al_equal(cop, "l.ule") && pairp(ca)) ? xaAirOptLoopImm(nth(0n, ca)) : null);
  const sp = ((!pairp(ca)) ? null : (al_equal(cop, "l.ult") ? xaAirOptLoopIdx(nth(0n, ca), lp, iv, fx) : ((numberp(k0) && (k0 >= 1n) && (k0 <= 15n)) ? [[0n, null, null, al_wrap((k0 - 1n))], sym("u"), null] : null)));
  if (((!(sp === null)) &&
    al_truthy(xaAirOptLicmVarP(n)) &&
    al_truthy(xaAirOptLoopLenOpndP(n, lp, fx, (al_equal(cop, "l.ule") ? 1n : 0n))) &&
    ((!(nth(0n, head(sp)) === 0n)) || pairp(nth(2n, head(sp))) || (nth(3n, head(sp)) >= 0n)) &&
    al_truthy(xaAirOptLoopInvP(n, lp, fx)))) {
    return [b, nth(1n, c), n, sp];
  } else {
    return null;
  }
}

/**
 * Bounds checks of the non-cold body blocks `bids` past the guard (dominated by its continuing arm, so the IV stays
 * below its limit there), at most 64. Cold negative-index wraparound blocks (e.g. `i + len <u len`) are skipped so
 * they never pollute the fast-path dispatch conjunction.
 */
export function xaAirOptLoopChecks(bids: unknown, lp: unknown, iv: unknown, fx: unknown, acc: unknown): unknown {
  if (((bids === null) || (xaListLen(acc) >= 64n))) {
    return reverse(acc);
  } else if (((head(bids) === al_vec_ref(lp, 0n)) ||
    al_truthy(xaAirOptLicmTagP(xaAirBlkAttrs(al_vec_ref(al_vec_ref(fx, 0n), head(bids))), "cold")) ||
    (!(al_truthy(xaAirVDomP(
      ((al_vec_ref(fx, 1n)).get(nth(1n, al_vec_ref(iv, 6n))) ?? null),
      head(bids),
      al_vec_ref(fx, 5n)
    )))))) {
    return xaAirOptLoopChecks(tail(bids), lp, iv, fx, acc);
  } else {
    const ck = xaAirOptLoopCheck(head(bids), lp, iv, fx);
    return xaAirOptLoopChecks(tail(bids), lp, iv, fx, ((ck === null) ? acc : cons(ck, acc)));
  }
}

/** Appends `(= (fresh dty) (op args...))` to the dispatch state #(good bad ms): returns (operand . state). */
export function xaAirOptLoopSemit(st: unknown, base: unknown, dty: unknown, op: unknown, args: unknown, fx: unknown): unknown {
  const e = xaAirOptLoopEmit(al_vec_ref(st, 2n), base, dty, op, args, fx);
  return cons(head(e), [al_vec_ref(st, 0n), al_vec_ref(st, 1n), tail(e)]);
}

/** Emits the test `(op a b)` into the dispatch state, its result joining the terms that must hold: returns the state. */
export function xaAirOptLoopGood(op: unknown, a: unknown, b: unknown, st: unknown, fx: unknown): unknown {
  const e = xaAirOptLoopSemit(st, "lv_c", "b1", op, [a, b], fx);
  return [cons(head(e), al_vec_ref(tail(e), 0n)), al_vec_ref(tail(e), 1n), al_vec_ref(tail(e), 2n)];
}

/**
 * Emits `(op a b)` with its signed-overflow flag (op `l.add.ovf`, `l.sub.ovf` or `l.mul.ovf`), the flag joining the
 * terms that must not hold: returns (result . state). Adding a zero constant emits nothing.
 */
export function xaAirOptLoopOvf(op: unknown, a: unknown, b: unknown, st: unknown, fx: unknown): unknown {
  if ((al_equal(op, "l.add.ovf") && al_equal(b, [sym("imm-i"), 0n]))) {
    return cons(a, st);
  } else {
    const e = xaAirOptLoopEmit2(al_vec_ref(st, 2n), "lv_r", "i64", "lv_o", "b1", op, [a, b], fx);
    return cons(nth(0n, e), [al_vec_ref(st, 0n), cons(nth(1n, e), al_vec_ref(st, 1n)), nth(2n, e)]);
  }
}

/** Adds one term holding when no overflow flag of the state's `bad` list is set: returns the state (nil stays nil). */
export function xaAirOptLoopNobad(st: unknown, fx: unknown): unknown {
  if (((st === null) || (al_vec_ref(st, 1n) === null))) {
    return st;
  } else {
    const o = xaAirOptLoopFold("l.or", al_vec_ref(st, 1n), al_vec_ref(st, 2n), fx);
    const e = xaAirOptLoopEmit(tail(o), "lv_nov", "b1", "l.eq", [head(o), [sym("imm-i"), 0n]], fx);
    return [cons(head(e), al_vec_ref(st, 0n)), null, tail(e)];
  }
}

/**
 * Effective exclusive IV limit L': L, else L - k (+ 1 when inclusive), wrapping for the short-trip test; with `ck` it
 * and L + c are redone overflow-checked, so `X + k` never wraps below L' + c. A constant L' is folded only inside the
 * fixnum range the compiler computes in. Returns (limit . state), or nil for a BigInt L or an out-of-range constant.
 */
export function xaAirOptLoopLeff(iv: unknown, l: unknown, st: unknown, fx: unknown, ck: unknown): unknown {
  const k = al_vec_ref(iv, 14n);
  const incl = al_vec_ref(iv, 13n);
  const lv = xaAirOptLoopImm(l);
  if (((k === 0n) && (!al_truthy(incl)))) {
    return cons(l, st);
  } else if (numberp(lv)) {
    if (((lv < al_wrap((-1152921504606846976n + k))) ||
      (al_truthy(incl) && (k === 0n) && (lv === 1152921504606846975n)))) {
      return null;
    } else {
      return cons([sym("imm-i"), al_wrap((al_wrap((lv - k)) + (al_truthy(incl) ? 1n : 0n)))], st);
    }
  } else if ((!al_truthy(xaAirOptLicmVarP(l)))) {
    return null;
  } else {
    const lk = ((k === 0n) ? cons(l, st) : xaAirOptLoopOp2(ck, "l.sub", l, [sym("imm-i"), k], st, fx));
    const li = (
      al_truthy(incl)
        ? xaAirOptLoopOp2(ck, "l.add", head(lk), [sym("imm-i"), 1n], tail(lk), fx)
        : lk
    );
    if (al_truthy(ck)) {
      return cons(
        head(li),
        tail(xaAirOptLoopOvf("l.add.ovf", l, [sym("imm-i"), al_vec_ref(iv, 5n)], tail(li), fx))
      );
    } else {
      return li;
    }
  }
}

/** `(op a b)` into the dispatch state: overflow-checked (xa-air-opt-loop-ovf) when `ck`, else wrapping. */
export function xaAirOptLoopOp2(ck: unknown, op: unknown, a: unknown, b: unknown, st: unknown, fx: unknown): unknown {
  if (al_truthy(ck)) {
    return xaAirOptLoopOvf((op + ".ovf"), a, b, st, fx);
  } else {
    return xaAirOptLoopSemit(st, "lv_le", "i64", op, [a, b], fx);
  }
}

/** Materialized terms ((k . operand) ...) of the term list `ts` at the dispatch: (terms . state), or nil. */
export function xaAirOptLoopMatTs(ts: unknown, lp: unknown, fx: unknown, am: unknown, ms: unknown, acc: unknown): unknown {
  if ((ts === null)) {
    return cons(reverse(acc), ms);
  } else {
    const r = xaAirOptLoopMat(tail(head(ts)), lp, fx, am, ms, 0n);
    if ((r === null)) {
      return null;
    } else {
      return xaAirOptLoopMatTs(tail(ts), lp, fx, am, tail(r), cons(cons(head(head(ts)), head(r)), acc));
    }
  }
}

/** Group list `gs` of (key cmin cmax) with the constant `c` joined to the group of `key` (a new one when absent). */
export function xaAirOptLoopGput(gs: unknown, key: unknown, c: bigint, acc: unknown): unknown {
  if ((gs === null)) {
    return reverse(cons([key, c, c], acc));
  } else if (al_equal(head(head(gs)), key)) {
    const g = head(gs);
    return xaRevPrepend(
      acc,
      cons([key, ((c < nth(1n, g)) ? c : nth(1n, g)), ((c > nth(2n, g)) ? c : nth(2n, g))], tail(gs))
    );
  } else {
    return xaAirOptLoopGput(tail(gs), key, c, cons(head(gs), acc));
  }
}

/**
 * Dispatch groups (key cmin cmax) of the checks `cks`: checks of one length N whose indices differ only in c share
 * the key (N base sar s S terms) of materialized operands. Returns (groups . ms), or nil.
 */
export function xaAirOptLoopGroups(cks: unknown, lp: unknown, fx: unknown, am: unknown, ms: unknown, acc: unknown): unknown {
  if ((cks === null)) {
    return cons(acc, ms);
  } else {
    const sp = nth(3n, head(cks));
    const l = nth(0n, sp);
    const rn = xaAirOptLoopMat(nth(2n, head(cks)), lp, fx, am, ms, 0n);
    const rs = (
      ((rn === null) || (nth(1n, l) === null))
        ? rn
        : xaAirOptLoopMat(nth(1n, l), lp, fx, am, tail(rn), 0n)
    );
    const rt = ((rs === null) ? null : xaAirOptLoopMatTs(nth(2n, l), lp, fx, am, tail(rs), null));
    if ((rt === null)) {
      return null;
    } else {
      return xaAirOptLoopGroups(tail(cks), lp, fx, am, tail(rt), xaAirOptLoopGput(acc, [
        head(rn),
        nth(1n, sp),
        nth(2n, sp),
        nth(0n, l),
        ((nth(1n, l) === null) ? null : head(rs)),
        head(rt)
      ], nth(3n, l), null));
    }
  }
}

/**
 * Sum of the materialized terms `ts` ((k . operand) ...) added to operand `acc` (nil when none yet), overflow-checked:
 * returns (operand-or-nil . state).
 */
export function xaAirOptLoopTsum(ts: unknown, acc: unknown, st: unknown, fx: unknown): unknown {
  if ((ts === null)) {
    return cons(acc, st);
  } else {
    const p = (
      (head(head(ts)) === 1n)
        ? cons(tail(head(ts)), st)
        : xaAirOptLoopOvf("l.mul.ovf", tail(head(ts)), [sym("imm-i"), head(head(ts))], st, fx)
    );
    const s = ((acc === null) ? p : xaAirOptLoopOvf("l.add.ovf", acc, head(p), tail(p), fx));
    return xaAirOptLoopTsum(tail(ts), head(s), tail(s), fx);
  }
}

/**
 * Group endpoint s*W + T + c (W the IV endpoint already times the stride, T the term sum or nil), shifted right by 3
 * under `sar`, overflow-checked: returns (operand . state), an immediate when s = 0 and T is nil.
 */
export function xaAirOptLoopGend(w: unknown, s: bigint, tt: unknown, c: bigint, sar: unknown, st: unknown, fx: unknown): unknown {
  const p = (
    ((s === 0n) || (s === 1n))
      ? cons(((s === 0n) ? null : w), st)
      : xaAirOptLoopOvf("l.mul.ovf", w, [sym("imm-i"), s], st, fx)
  );
  const q = (
    ((head(p) === null) || (tt === null))
      ? cons(((head(p) === null) ? tt : head(p)), tail(p))
      : xaAirOptLoopOvf("l.add.ovf", head(p), tt, tail(p), fx)
  );
  const e = (
    (head(q) === null)
      ? cons([sym("imm-i"), ((!al_truthy(sar)) ? c : ((c < 0n) ? -1n : al_wrap(al_div(c, 8n))))], tail(q))
      : xaAirOptLoopOvf("l.add.ovf", head(q), [sym("imm-i"), c], tail(q), fx)
  );
  if ((al_truthy(sar) && (!(head(q) === null)))) {
    return xaAirOptLoopSemit(tail(e), "lv_ix", "i64", "l.sar", [head(e), [sym("imm-i"), 3n]], fx);
  } else {
    return e;
  }
}

/**
 * Dispatch terms of group `g` over the IV endpoints `ep` #(b0 xhi ulo uhi): S >= 0 for a stride S, lo = s*Wlo + T +
 * cmin >= 0 and hi = s*Whi + T + cmax < N (W the endpoints times S, swapped for s < 0; shifted right by 3 under sar),
 * exactly the conjunction of its checks. Returns the state, or nil for a negative constant endpoint.
 */
export function xaAirOptLoopGcond(g: unknown, ep: unknown, st: unknown, fx: unknown): unknown {
  const key = nth(0n, g);
  const s = nth(3n, key);
  const sv = nth(4n, key);
  const bx = al_eq(nth(1n, key), sym("x"));
  const st1 = ((sv === null) ? st : xaAirOptLoopGood("l.ge", sv, [sym("imm-i"), 0n], st, fx));
  const w0 = (
    (sv === null)
      ? cons(al_vec_ref(ep, (al_truthy(bx) ? 0n : 2n)), st1)
      : xaAirOptLoopOvf("l.mul.ovf", al_vec_ref(ep, (al_truthy(bx) ? 0n : 2n)), sv, st1, fx)
  );
  const w1 = (
    (sv === null)
      ? cons(al_vec_ref(ep, (al_truthy(bx) ? 1n : 3n)), tail(w0))
      : xaAirOptLoopOvf("l.mul.ovf", al_vec_ref(ep, (al_truthy(bx) ? 1n : 3n)), sv, tail(w0), fx)
  );
  const tt = xaAirOptLoopTsum(nth(5n, key), null, tail(w1), fx);
  const lo = xaAirOptLoopGend(head(((s < 0n) ? w1 : w0)), s, head(tt), nth(1n, g), nth(2n, key), tail(tt), fx);
  const hi = xaAirOptLoopGend(head(((s < 0n) ? w0 : w1)), s, head(tt), nth(2n, g), nth(2n, key), tail(lo), fx);
  const lv = xaAirOptLoopImm(head(lo));
  const st2 = (numberp(lv) ? tail(hi) : xaAirOptLoopGood("l.ge", head(lo), [sym("imm-i"), 0n], tail(hi), fx));
  if ((numberp(lv) && (lv < 0n))) {
    return null;
  } else if (numberp(xaAirOptLoopImm(head(hi)))) {
    return xaAirOptLoopGood("l.gt", nth(0n, key), head(hi), st2, fx);
  } else {
    return xaAirOptLoopGood("l.lt", head(hi), nth(0n, key), st2, fx);
  }
}

/** Dispatch terms of every group: returns the state or nil. */
export function xaAirOptLoopGconds(gs: unknown, ep: unknown, st: unknown, fx: unknown): unknown {
  if (((gs === null) || (st === null))) {
    return st;
  } else {
    return xaAirOptLoopGconds(tail(gs), ep, xaAirOptLoopGcond(head(gs), ep, st, fx), fx);
  }
}

/**
 * BCE dispatch state `#(ok sm k ms)`: `sm` tests a short trip (`L' - B0 < 8c`, L' of xa-air-opt-loop-leff) by the first
 * `k` instructions; the IV spans B0 to its last value below L', exactly `L' - 1 - ((L' - 1 - B0) & (c - 1))` for a
 * power-of-two c (low bits are exact even when the difference wraps), else `L' - 1` (tagged: & -8). `ok` conjoins
 * `B0 < L'`, `L' + c > L'`, `(L' - B0) & (c - 1) = 0` under an `l.ne` guard, every group test (xa-air-opt-loop-gcond)
 * free of signed overflow, and the writable plan's probes (`wf`). Returns nil when a term cannot be materialized.
 */
export function xaAirOptLoopBceCond(cks: unknown, fcks: unknown, wf: unknown, lp: unknown, iv: unknown, fx: unknown, dk: unknown): unknown {
  const am = al_vec_ref(dk, 2n);
  const pval = al_vec_ref(iv, 2n);
  const c = al_vec_ref(iv, 5n);
  const b0 = xaAirOptLoopB0(iv, dk, xaAirOptLoopMs(al_vec_ref(dk, 3n)), fx);
  const ml = xaAirOptLoopMat(al_vec_ref(iv, 4n), lp, fx, am, tail(b0), 0n);
  const mt = ((xaListLen(cks) >= 4n) ? 3n : 8n);
  const le = ((ml === null) ? null : xaAirOptLoopLeff(iv, head(ml), [null, null, tail(ml)], fx, null));
  if (((le === null) || al_truthy(xaAirOptLoopShortTripP(head(le), iv, fx, c, mt)))) {
    return null;
  } else {
    const lim = head(le);
    const tc = xaAirOptLoopSemit(tail(le), "lv_tc", "i64", "l.sub", [lim, head(b0)], fx);
    const sm = xaAirOptLoopSemit(tail(tc), "lv_sm", "b1", "l.lt", [head(tc), [sym("imm-i"), al_wrap((mt * c))]], fx);
    const k = xaListLen(al_vec_ref(al_vec_ref(tail(sm), 2n), 0n));
    const lc = xaAirOptLoopSemit(xaAirOptLoopGood("l.lt", head(b0), lim, tail(xaAirOptLoopLeff(iv, head(ml), tail(sm), fx, true)), fx), "lv_lc", "i64", "l.add", [lim, [sym("imm-i"), c]], fx);
    const s2 = xaAirOptLoopGood("l.gt", head(lc), lim, tail(lc), fx);
    const dv = (
      ((!(al_truthy(al_vec_ref(iv, 15n)))) || (c === 1n))
        ? cons(null, s2)
        : xaAirOptLoopSemit(s2, "lv_dv", "i64", "l.and", [head(tc), [sym("imm-i"), al_wrap((c - 1n))]], fx)
    );
    const s3 = (
      (head(dv) === null)
        ? tail(dv)
        : xaAirOptLoopGood("l.eq", head(dv), [sym("imm-i"), 0n], tail(dv), fx)
    );
    const lm1 = xaAirOptLoopSemit(s3, "lv_lm1", "i64", "l.sub", [lim, [sym("imm-i"), 1n]], fx);
    const p2 = (al_bool((c > 1n)) && al_bool(((c & al_wrap((c - 1n))) === 0n)));
    const rd = (
      al_truthy(p2)
        ? xaAirOptLoopSemit(tail(lm1), "lv_rd", "i64", "l.sub", [head(lm1), head(b0)], fx)
        : lm1
    );
    const rm = (
      al_truthy(p2)
        ? xaAirOptLoopSemit(tail(rd), "lv_rm", "i64", "l.and", [head(rd), [sym("imm-i"), al_wrap((c - 1n))]], fx)
        : rd
    );
    const xhi = (al_truthy(p2) ? xaAirOptLoopSemit(tail(rm), "lv_xh", "i64", "l.sub", [head(lm1), head(rm)], fx) : (al_truthy(pval) ? xaAirOptLoopSemit(tail(lm1), "lv_xh", "i64", "l.and", [head(lm1), [sym("imm-i"), -8n]], fx) : lm1));
    const ulo = (
      al_truthy(pval)
        ? xaAirOptLoopSemit(tail(xhi), "lv_ul", "i64", "l.sar", [head(b0), [sym("imm-i"), 3n]], fx)
        : cons(head(b0), tail(xhi))
    );
    const uhi = (
      al_truthy(pval)
        ? xaAirOptLoopSemit(tail(ulo), "lv_uh", "i64", "l.sar", [head(xhi), [sym("imm-i"), 3n]], fx)
        : cons(head(xhi), tail(ulo))
    );
    const ep = [head(b0), head(xhi), head(ulo), head(uhi)];
    const gs = xaAirOptLoopGroups(cks, lp, fx, am, al_vec_ref(tail(uhi), 2n), null);
    const st0 = (
      (gs === null)
        ? null
        : xaAirOptLoopGconds(head(gs), ep, [al_vec_ref(tail(uhi), 0n), al_vec_ref(tail(uhi), 1n), tail(gs)], fx)
    );
    const st1 = ((st0 === null) ? null : xaAirOptLoopFfiConds(fcks, lp, iv, fx, am, ep, st0, new Map()));
    const st = ((st1 === null) ? null : xaAirOptLoopNobad(st1, fx));
    const wc = ((st === null) ? null : ((wf === null) ? cons(al_vec_ref(st, 0n), al_vec_ref(st, 2n)) : xaAirOptLoopWfConds(wf, am, al_vec_ref(st, 2n), al_vec_ref(st, 0n), fx)));
    const ok = ((wc === null) ? null : xaAirOptLoopAll(head(wc), tail(wc), fx));
    if ((ok === null)) {
      return null;
    } else {
      return [head(ok), head(sm), k, tail(ok)];
    }
  }
}

/** The first `k` elements of `xs` and the rest: (head . tail). */
export function xaAirOptLoopSplit(xs: unknown, k: bigint, acc: unknown): unknown {
  if (((xs === null) || (k <= 0n))) {
    return cons(reverse(acc), xs);
  } else {
    return xaAirOptLoopSplit(tail(xs), al_wrap((k - 1n)), cons(head(xs), acc));
  }
}

/** Names of the values defined in the blocks `bids` (parameters and instruction destinations) as a set. */
export function xaAirOptLoopDefs(bids: unknown, blocks: unknown, m: unknown): unknown {
  if ((bids === null)) {
    return m;
  } else {
    const blk = al_vec_ref(blocks, head(bids));
    return xaAirOptLoopDefs(tail(bids), blocks, xaAirOptLoopDsetInsts(xaAirBlkInsts(blk), 0n, al_len(xaAirBlkInsts(blk)), xaAirOptLoopDset(xaAirBlkParams(blk), m)));
  }
}

/** Adds the destination names of insts[i..n) to a set. */
export function xaAirOptLoopDsetInsts(insts: unknown, i: bigint, n: bigint, m: unknown): unknown {
  if ((i >= n)) {
    return m;
  } else {
    return xaAirOptLoopDsetInsts(insts, al_wrap((i + 1n)), n, xaAirOptLoopDset(xaAirInstDsts(al_vec_ref(insts, i)), m));
  }
}

/** Adds the names of parameters or destinations to a set. */
export function xaAirOptLoopDset(ds: unknown, m: unknown): unknown {
  if ((ds === null)) {
    return m;
  } else {
    return xaAirOptLoopDset(tail(ds), mapPut(m, nth(0n, head(ds)), true));
  }
}

/** Adds to `acc` (a set) the names of `defs` read by the operands, edge arguments or `len-of` facts in `ops`. */
export function xaAirOptLoopUsesOps(ops: unknown, defs: unknown, acc: unknown): unknown {
  if ((ops === null)) {
    return acc;
  } else {
    const a = head(ops);
    if (al_truthy(xaAirOptLoopRefP(a))) {
      return xaAirOptLoopUsesOps(append(nth(2n, a), tail(ops)), defs, acc);
    } else if ((pairp(a) && al_eq(head(a), sym("sw-arm")))) {
      return xaAirOptLoopUsesOps(cons(nth(2n, a), tail(ops)), defs, acc);
    } else if ((al_truthy(xaAirOptLicmVarP(a)) && defs.has(nth(1n, a)))) {
      return xaAirOptLoopUsesOps(tail(ops), defs, mapPut(acc, nth(1n, a), true));
    } else if ((pairp(a) && al_equal(al_str(head(a)), "len-of") && pairp(tail(a)) && defs.has(nth(1n, a)))) {
      return xaAirOptLoopUsesOps(tail(ops), defs, mapPut(acc, nth(1n, a), true));
    } else {
      return xaAirOptLoopUsesOps(tail(ops), defs, acc);
    }
  }
}

/** Adds the uses of `defs` by insts[i..n) to a set. */
export function xaAirOptLoopUsesInsts(insts: unknown, i: bigint, n: bigint, defs: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    const ins = al_vec_ref(insts, i);
    return xaAirOptLoopUsesInsts(insts, al_wrap((i + 1n)), n, defs, xaAirOptLoopUsesOps(xaAirInstFacts(ins), defs, xaAirOptLoopUsesOps(xaAirInstArgs(ins), defs, acc)));
  }
}

/** Set of loop-defined names used by blocks outside the loop body (blocks b..nb-1). */
export function xaAirOptLoopOutUses(blocks: unknown, b: bigint, nb: bigint, body: unknown, defs: unknown, acc: unknown): unknown {
  if ((b >= nb)) {
    return acc;
  } else {
    const blk = al_vec_ref(blocks, b);
    const term = xaAirBlkTerm(blk);
    const acc1 = (
      body.has(b)
        ? acc
        : xaAirOptLoopUsesOps(((term === null) ? null : xaAirTermArgs(term)), defs, xaAirOptLoopUsesInsts(xaAirBlkInsts(blk), 0n, al_len(xaAirBlkInsts(blk)), defs, xaAirOptLoopUsesParams(xaAirBlkParams(blk), defs, acc)))
    );
    return xaAirOptLoopOutUses(blocks, al_wrap((b + 1n)), nb, body, defs, acc1);
  }
}

/** Adds the uses of `defs` by the `len-of` facts of block parameters to a set. */
export function xaAirOptLoopUsesParams(ps: unknown, defs: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return acc;
  } else {
    return xaAirOptLoopUsesParams(tail(ps), defs, (pairp(tail(tail(head(ps)))) ? xaAirOptLoopUsesOps(nth(2n, head(ps)), defs, acc) : acc));
  }
}

/**
 * Exit parameters for the loop values `us` used after the loop: returns (params subst taken) with fresh names, the
 * values' types and their facts minus `len-of`.
 */
export function xaAirOptLoopExitParams(us: unknown, fx: unknown, taken: unknown, ps: unknown, subst: unknown): unknown {
  if ((us === null)) {
    return [reverse(ps), subst, taken];
  } else {
    const u = head(us);
    const nn = xaAirOptLicmFresh(u, "_lx", 0n, al_vec_ref(fx, 2n), taken);
    const fs = xaAirOptLoopLocalFacts(xaAirOptLicmFactsOf(u, al_vec_ref(fx, 2n)), null);
    return xaAirOptLoopExitParams(tail(us), fx, mapPut(taken, nn, true), cons([nn, xaAirOptLicmTypeOf(u, al_vec_ref(fx, 2n)), fs], ps), mapPut(subst, u, [sym("var"), nn]));
  }
}

/** Rewrites every block outside the loop body through `subst`, into the replacement map. */
export function xaAirOptLoopSubstOut(blocks: unknown, b: bigint, nb: bigint, body: unknown, subst: unknown, rm: unknown): unknown {
  if ((b >= nb)) {
    return rm;
  } else {
    const blk = (rm.has(b) ? (rm.get(b) ?? null) : al_vec_ref(blocks, b));
    const one = xaAirOptApplySubstBlks([blk], 0n, 1n, subst, null);
    return xaAirOptLoopSubstOut(blocks, al_wrap((b + 1n)), nb, body, subst, (body.has(b) ? rm : mapPut(rm, b, al_vec_ref(one, 0n))));
  }
}

/**
 * Exit SSA repair for versioning region `rg` = (set . ids): loop values used outside it become new parameters of the
 * guard-only exit E (entered only from the guard block G) passed by both copies, each value defined in a body block
 * dominating G. Returns (replacements . taken), or 'no for other exits or E predecessors.
 */
export function xaAirOptLoopLcssa(lp: unknown, iv: unknown, fx: unknown, rg: unknown, taken: unknown): unknown {
  const blocks = al_vec_ref(fx, 0n);
  const h = al_vec_ref(iv, 12n);
  const defs = xaAirOptLoopDefs(tail(rg), blocks, new Map());
  const us = mapKeys(xaAirOptLoopOutUses(blocks, 0n, al_len(blocks), head(rg), defs, new Map()));
  const en = nth(1n, al_vec_ref(iv, 7n));
  const ei = ((al_vec_ref(fx, 1n)).get(en) ?? null);
  const eps = ((al_vec_ref(fx, 3n)).get(ei) ?? null);
  if ((us === null)) {
    return cons(new Map(), taken);
  } else if ((!(pairp(eps) &&
    (tail(eps) === null) &&
    (head(eps) === h) &&
    al_truthy(xaAirOptLoopShutP(tail(rg), h, head(rg), blocks, al_vec_ref(fx, 1n), defs)) &&
    al_truthy(xaAirOptLoopAllInP(us, h, lp, fx))))) {
    return sym("no");
  } else {
    const ep = xaAirOptLoopExitParams(us, fx, taken, null, new Map());
    const eblk = al_vec_ref(blocks, ei);
    const rm0 = xaAirOptLoopSubstOut(blocks, 0n, al_len(blocks), head(rg), nth(1n, ep), new Map());
    const e2 = (rm0.get(ei) ?? null);
    const hblk = al_vec_ref(blocks, h);
    return cons(
      mapPut(mapPut(rm0, ei, xaAirMkBlk(
        xaAirBlkId(eblk),
        en,
        append(xaAirBlkParams(eblk), nth(0n, ep)),
        xaAirBlkInsts(e2),
        xaAirBlkTerm(e2),
        xaAirBlkAttrs(eblk)
      )), h, xaAirOptLoopRetarget(hblk, new Map(), en, xaAirOptLoopNameVars(us, null))),
      nth(2n, ep)
    );
  }
}

/**
 * True when every successor of the region blocks `bids` but the guard block `g` lies in the region `set` or is a
 * terminal block reading no region value `defs` (a shared trap, which both copies may then enter).
 */
export function xaAirOptLoopShutP(bids: unknown, g: bigint, set_2: unknown, blocks: unknown, blkidx: unknown, defs: unknown): unknown {
  if ((bids === null)) {
    return true;
  } else if (((head(bids) === g) ||
    al_truthy(xaAirOptLoopShutRefsP(xaAirOptLoopBlkRefs(al_vec_ref(blocks, head(bids))), set_2, blocks, blkidx, defs)))) {
    return xaAirOptLoopShutP(tail(bids), g, set_2, blocks, blkidx, defs);
  } else {
    return null;
  }
}

/** Successor test of xa-air-opt-loop-shut-p over the block references `refs`. */
export function xaAirOptLoopShutRefsP(refs: unknown, set_2: unknown, blocks: unknown, blkidx: unknown, defs: unknown): unknown {
  const s = ((refs === null) ? null : (blkidx.get(nth(1n, head(refs))) ?? null));
  if ((refs === null)) {
    return true;
  } else if ((set_2.has(s) ||
    (numberp(s) &&
      (xaAirOptLoopBlkRefs(al_vec_ref(blocks, s)) === null) &&
      (al_len(xaAirOptLoopOutUses(blocks, s, al_wrap((s + 1n)), set_2, defs, new Map())) === 0n)))) {
    return xaAirOptLoopShutRefsP(tail(refs), set_2, blocks, blkidx, defs);
  } else {
    return null;
  }
}

/** Variable operands of a name list. */
export function xaAirOptLoopNameVars(ns: unknown, acc: unknown): unknown {
  if ((ns === null)) {
    return reverse(acc);
  } else {
    return xaAirOptLoopNameVars(tail(ns), cons([sym("var"), head(ns)], acc));
  }
}

/** True when every name is defined in a body block of loop `lp` that dominates block `g`. */
export function xaAirOptLoopAllInP(ns: unknown, g: unknown, lp: unknown, fx: unknown): unknown {
  const d = ((ns === null) ? null : xaAirOptLoopDblk(head(ns), fx));
  if ((ns === null)) {
    return true;
  } else if ((numberp(d) && (al_vec_ref(lp, 1n)).has(d) && al_truthy(xaAirVDomP(d, g, al_vec_ref(fx, 5n))))) {
    return xaAirOptLoopAllInP(tail(ns), g, lp, fx);
  } else {
    return null;
  }
}

/**
 * Turns, in the cloned blocks, the terminator of the clone of each block id in `bids` from `br c A B` into a jump
 * along arm `arm` (1 = true arm, 2 = false arm).
 */
export function xaAirOptLoopForce(cblks: unknown, bids: unknown, blocks: unknown, bmap: unknown, arm: unknown): unknown {
  if ((bids === null)) {
    return cblks;
  } else {
    const cn = (bmap.get(xaAirBlkName(al_vec_ref(blocks, head(bids)))) ?? null);
    const cb = xaAirOptLoopFindNamed(cblks, cn);
    const term = xaAirBlkTerm(cb);
    const brP = (al_bool((!(term === null))) && al_equal(xaAirOptLicmOpstr(xaAirTermOp(term)), "br"));
    return xaAirOptLoopForce((
      al_truthy(brP)
        ? xaAirOptLoopReplaceNamed(cblks, cn, xaAirOptLoopWith(cb, xaAirBlkInsts(cb), xaAirOptLoopJump(nth(arm, xaAirTermArgs(term)))), null)
        : cblks
    ), tail(bids), blocks, bmap, arm);
  }
}

/** Block ids of a check list. */
export function xaAirOptLoopCkBids(cks: unknown, acc: unknown): unknown {
  if ((cks === null)) {
    return reverse(acc);
  } else {
    return xaAirOptLoopCkBids(tail(cks), cons(nth(0n, head(cks)), acc));
  }
}

/** Loop BCE versioning of one canonical loop with at least one bounds check. */
export function xaAirOptLoopBce(fn: unknown, fx: unknown, lp: unknown, iv: unknown): unknown {
  return xaAirOptLoopBceN(fn, fx, lp, iv, 1n);
}

/**
 * Loop BCE/FFI versioning of one canonical loop with at least `mn` bounds or FFI guards: returns (new-fn . header-names)
 * or nil. When every inline setter of the loop qualifies (xa-air-opt-loop-wf-plan), the dispatch also proves their
 * containers writable and the clone drops their sandbox and ownership checks with the bounds and FFI checks.
 */
export function xaAirOptLoopBceN(fn: unknown, fx: unknown, lp: unknown, iv: unknown, mn: bigint): unknown {
  const cks = xaAirOptLoopChecks(al_vec_ref(lp, 2n), lp, iv, fx, null);
  const fcks = xaAirOptLoopFfiChecks(al_vec_ref(lp, 2n), lp, iv, fx, null);
  if ((al_wrap((xaListLen(cks) + xaListLen(fcks))) < mn)) {
    return null;
  } else {
    const rg = xaAirOptLoopRegion(lp, fx);
    const lc = xaAirOptLoopLcssa(lp, iv, fx, rg, new Map());
    if (al_eq(lc, sym("no"))) {
      return null;
    } else {
      const wf = xaAirOptLoopWfPlan(fx, lp, iv, cks, fcks);
      const dk = xaAirOptLoopDisp(lp, fx, tail(lc));
      const cr = xaAirOptLoopBceCond(cks, fcks, wf, lp, iv, fx, dk);
      if ((cr === null)) {
        return null;
      } else {
        return xaAirOptLoopBceApply(fn, fx, lp, iv, cks, fcks, head(lc), dk, cr, tail(rg), wf);
      }
    }
  }
}

/**
 * Versioned region (set . ids): every block the header dominates when that subtree is small (its values are used
 * nowhere else, so cloning it needs no SSA repair), else the loop body plus the terminal exits entered only from it.
 */
export function xaAirOptLoopRegion(lp: unknown, fx: unknown): unknown {
  const dt = xaAirOptLoopDomtree(al_vec_ref(fx, 4n), al_vec_ref(lp, 0n), fx, new Map(), null, 0n);
  if (pairp(dt)) {
    return dt;
  } else {
    return xaAirOptLoopSinks(al_vec_ref(lp, 2n), lp, fx, al_vec_ref(lp, 1n), reverse(al_vec_ref(lp, 2n)));
  }
}

/** Blocks of `rpo` dominated by `h` as (set . ids), or nil above 40 blocks or 400 instructions. */
export function xaAirOptLoopDomtree(rpo: unknown, h: unknown, fx: unknown, set_2: unknown, rev: unknown, ni: bigint): unknown {
  if (((xaListLen(rev) > 40n) || (ni > 400n))) {
    return null;
  } else if ((rpo === null)) {
    return cons(set_2, reverse(rev));
  } else if (al_truthy(xaAirVDomP(h, head(rpo), al_vec_ref(fx, 5n)))) {
    return xaAirOptLoopDomtree(tail(rpo), h, fx, mapPut(set_2, head(rpo), true), cons(head(rpo), rev), al_wrap((ni + al_len(xaAirBlkInsts(al_vec_ref(al_vec_ref(fx, 0n), head(rpo)))))));
  } else {
    return xaAirOptLoopDomtree(tail(rpo), h, fx, set_2, rev, ni);
  }
}

/** Tail-recursive scan of xa-air-opt-loop-region over the body ids. */
export function xaAirOptLoopSinks(bids: unknown, lp: unknown, fx: unknown, set_2: unknown, rev: unknown): unknown {
  if ((bids === null)) {
    return cons(set_2, reverse(rev));
  } else {
    const r = xaAirOptLoopSinksRefs(xaAirOptLoopBlkRefs(al_vec_ref(al_vec_ref(fx, 0n), head(bids))), lp, fx, set_2, rev);
    return xaAirOptLoopSinks(tail(bids), lp, fx, head(r), tail(r));
  }
}

/**
 * Adds the terminal targets among `refs` whose predecessors all lie in the body to the region: returns (set . ids-rev).
 * A sink also reached from outside the body would stay reachable from the clone through that path.
 */
export function xaAirOptLoopSinksRefs(refs: unknown, lp: unknown, fx: unknown, set_2: unknown, rev: unknown): unknown {
  if ((refs === null)) {
    return cons(set_2, rev);
  } else {
    const s = ((al_vec_ref(fx, 1n)).get(nth(1n, head(refs))) ?? null);
    if ((numberp(s) &&
      (!set_2.has(s)) &&
      (xaListLen(rev) < 160n) &&
      (xaAirOptLoopBlkRefs(al_vec_ref(al_vec_ref(fx, 0n), s)) === null) &&
      al_truthy(xaAirOptLoopAllInSetP(((al_vec_ref(fx, 3n)).get(s) ?? null), al_vec_ref(lp, 1n))))) {
      return xaAirOptLoopSinksRefs(tail(refs), lp, fx, mapPut(set_2, s, true), cons(s, rev));
    } else {
      return xaAirOptLoopSinksRefs(tail(refs), lp, fx, set_2, rev);
    }
  }
}

/** True when every id of a list is in the set. */
export function xaAirOptLoopAllInSetP(ids: unknown, set_2: unknown): unknown {
  if ((ids === null)) {
    return true;
  } else if (set_2.has(head(ids))) {
    return xaAirOptLoopAllInSetP(tail(ids), set_2);
  } else {
    return null;
  }
}

/**
 * Rewriting half of xa-air-opt-loop-bce: clones the loop (after the exit repair `rm`), forces the checks, the IV
 * overflow branches and the planned setter sites (`wf`) of the clone, and routes the preheader through the dispatch:
 * its first block sends short trips to the original loop, its second block (marked `lv-wdisp` under a writable plan,
 * for the ACR revocation xa-air-opt-loop-unforce-fn) picks the clone when every term `cr` holds.
 */
export function xaAirOptLoopBceApply(fn: unknown, fx: unknown, lp: unknown, iv: unknown, cks: unknown, fcks: unknown, rm: unknown, dk: unknown, cr: unknown, rids: unknown, wf: unknown): unknown {
  const blocks = al_vec_ref(fx, 0n);
  const ms = al_vec_ref(cr, 3n);
  const cl = xaAirOptLoopClone(xaAirOptLoopCurBlks(rids, rm, blocks, null), fx, "_lf", al_vec_ref(ms, 1n));
  const bmap = al_vec_ref(cl, 1n);
  const cb1 = xaAirOptLoopFfiForce(
    fcks,
    xaAirOptLoopForce(al_vec_ref(cl, 0n), xaAirOptLoopCkBids(cks, null), blocks, bmap, 1n),
    blocks,
    bmap
  );
  const cb2 = xaAirOptLoopForce(cb1, al_vec_ref(iv, 9n), blocks, bmap, 2n);
  const hn = al_vec_ref(lp, 5n);
  const fh = (bmap.get(hn) ?? null);
  const cb3 = (
    (wf === null)
      ? cb2
      : xaAirOptLoopMarkFh(xaAirOptLoopWfForce(nth(0n, wf), cb2, blocks, bmap, nth(3n, wf)), fh)
  );
  const dps = xaAirOptLoopParamVars(al_vec_ref(dk, 1n), null);
  const sp = xaAirOptLoopSplit(reverse(al_vec_ref(ms, 0n)), al_vec_ref(cr, 2n), null);
  const tn = xaAirOptLoopFreshBlk(al_vec_ref(dk, 0n), "_t", 0n, al_vec_ref(fx, 1n), al_vec_ref(cl, 3n));
  const d0 = xaAirMkBlk(
    -1n,
    al_vec_ref(dk, 0n),
    al_vec_ref(dk, 1n),
    xaAirListToVec(head(sp)),
    xaAirMkTerm(
      "br",
      [al_vec_ref(cr, 1n), [sym("blk-ref"), hn, dps], [sym("blk-ref"), tn, null]],
      null,
      null
    ),
    null
  );
  const d1 = xaAirMkBlk(
    -1n,
    tn,
    null,
    xaAirListToVec(tail(sp)),
    xaAirMkTerm(
      "br",
      [al_vec_ref(cr, 0n), [sym("blk-ref"), fh, dps], [sym("blk-ref"), hn, dps]],
      null,
      null
    ),
    ((wf === null) ? null : ["lv-wdisp"])
  );
  return cons(xaAirOptLoopAssemble(fn, fx, lp, rm, cons(d0, cons(d1, cb3)), al_vec_ref(dk, 0n)), [hn, fh]);
}

/**
 * True when `rtn` names a packed setter routine (`rt_fbip_*_vec_set`, `rt_b_*_vec_set` of the five packed kinds): it
 * stores in place and returns its vector, returns a copy of the same length, or raises.
 */
export function xaAirOptLoopSetRtP(rtn: unknown): unknown {
  return (
    stringp(rtn) &&
    (
      al_equal(rtn, "rt_fbip_i64_vec_set") ||
      (
        al_equal(rtn, "rt_fbip_f64_vec_set") ||
        (
          al_equal(rtn, "rt_fbip_i32_vec_set") ||
          (
            al_equal(rtn, "rt_fbip_f32_vec_set") ||
            (
              al_equal(rtn, "rt_fbip_u8_vec_set") ||
              (
                al_equal(rtn, "rt_fbip_u8_vec_set_u16") ||
                (
                  al_equal(rtn, "rt_fbip_u8_vec_set_u32") ||
                  (
                    al_equal(rtn, "rt_fbip_u8_vec_set_u56") ||
                    (
                      al_equal(rtn, "rt_b_i64_vec_set") ||
                      (
                        al_equal(rtn, "rt_b_f64_vec_set") ||
                        (
                          al_equal(rtn, "rt_b_i32_vec_set") ||
                          (
                            al_equal(rtn, "rt_b_f32_vec_set") ||
                            (
                              al_equal(rtn, "rt_b_u8_vec_set") ||
                              (
                                al_equal(rtn, "rt_b_u8_vec_set_u16") ||
                                (al_equal(rtn, "rt_b_u8_vec_set_u32") || al_equal(rtn, "rt_b_u8_vec_set_u56"))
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
 * Arguments at parameter index `j` of the edges from the blocks `preds` into the block named `bname`, consed onto
 * `acc`, or 'no when an index is out of range or a predecessor has no single edge there.
 */
export function xaAirOptLoopInArgs(j: bigint, preds: unknown, blocks: unknown, bname: unknown, acc: unknown): unknown {
  if ((preds === null)) {
    return acc;
  } else {
    const al = xaAirOptLoopEdgeArgs(al_vec_ref(blocks, head(preds)), bname);
    if (((j < 0n) || al_eq(al, sym("no")) || (j >= xaListLen(al)))) {
      return sym("no");
    } else {
      return xaAirOptLoopInArgs(j, tail(preds), blocks, bname, cons(nth(j, al), acc));
    }
  }
}

/** Operands whose length the value `vn` of loop `lp` has (see xa-air-opt-loop-leneq-p), or 'no. */
export function xaAirOptLoopLeneqSrcs(vn: unknown, lp: unknown, fx: unknown): unknown {
  const site = xaAirOptLicmSite(vn, al_vec_ref(fx, 2n), al_vec_ref(fx, 0n));
  const b = (pairp(site) ? nth(0n, site) : null);
  const ins = (pairp(site) ? nth(1n, site) : null);
  const op = ((ins === null) ? "" : xaAirOptLicmOpstr(xaAirInstOp(ins)));
  const args = ((ins === null) ? null : xaAirInstArgs(ins));
  if (((b === null) || (!(al_vec_ref(lp, 1n)).has(b)))) {
    return sym("no");
  } else if ((ins === null)) {
    if ((b === al_vec_ref(lp, 0n))) {
      return sym("no");
    } else {
      const blk = al_vec_ref(al_vec_ref(fx, 0n), b);
      return xaAirOptLoopInArgs(xaAirOptLoopParamIdx(xaAirBlkParams(blk), vn, 0n), ((al_vec_ref(fx, 3n)).get(b) ?? null), al_vec_ref(fx, 0n), xaAirBlkName(blk), null);
    }
  } else if (((al_equal(op, "h.refine") || al_equal(op, "l.copy")) && pairp(args))) {
    return [head(args)];
  } else if ((al_equal(op, "call.rt") &&
    (xaListLen(args) >= 2n) &&
    al_truthy(xaAirOptLoopSetRtP(xaAirVCalleeName(args))))) {
    return [nth(1n, args)];
  } else {
    return sym("no");
  }
}

/**
 * True when every operand of the worklist `ws` has the length of header parameter `pn` on every path of one
 * iteration: `pn` itself, or a value all of whose sources (xa-air-opt-loop-leneq-srcs) do. `seen` skips values already
 * expanded; at most 48 values are examined.
 */
export function xaAirOptLoopLeneqP(ws: unknown, pn: unknown, lp: unknown, fx: unknown, seen: unknown, n: bigint): unknown {
  if ((ws === null)) {
    return true;
  } else if (((n > 48n) || (!al_truthy(xaAirOptLicmVarP(head(ws)))))) {
    return null;
  } else if ((al_equal(nth(1n, head(ws)), pn) || seen.has(nth(1n, head(ws))))) {
    return xaAirOptLoopLeneqP(tail(ws), pn, lp, fx, seen, n);
  } else {
    const nx = xaAirOptLoopLeneqSrcs(nth(1n, head(ws)), lp, fx);
    if (al_eq(nx, sym("no"))) {
      return null;
    } else {
      return xaAirOptLoopLeneqP(append(nx, tail(ws)), pn, lp, fx, mapPut(seen, nth(1n, head(ws)), true), al_wrap((n + 1n)));
    }
  }
}

/**
 * True when header parameter `pn` of loop `lp` holds a packed vector of one length on every iteration: it carries a
 * packed kind fact and its latch argument is length-equal to it (xa-air-opt-loop-leneq-p).
 */
export function xaAirOptLoopLenstableP(pn: unknown, lp: unknown, fx: unknown): unknown {
  const k = xaAirOptLoopParamIdx(xaAirBlkParams(al_vec_ref(al_vec_ref(fx, 0n), al_vec_ref(lp, 0n))), pn, 0n);
  return (
    (k >= 0n)
      ? (
        al_truthy(xaAirOptLicmPvecKindP(xaAirOptLicmFactsOf(pn, al_vec_ref(fx, 2n))))
          ? xaAirOptLoopLeneqP([nth(k, al_vec_ref(lp, 6n))], pn, lp, fx, new Map(), 0n)
          : null
      )
      : null
  );
}

/**
 * Length-stable header parameter P of loop `lp` (xa-air-opt-loop-lenstable-p), covered by the parameter map `am`,
 * whose length the vector V of the load `(l.load (type i64) V (i 3))` (`op`, `args`) has on every path, else nil:
 * the word then materializes from P's entry. V is P or length-equal to it (xa-air-opt-loop-leneq-p), as a setter
 * chain's later updates are; every such value is a vector of P's packed kind (a setter returns its vector or a copy
 * of it, or raises), so offset 3 is its length word even when V itself carries no kind fact.
 */
export function xaAirOptLoopStableLenHp(op: unknown, args: unknown, lp: unknown, fx: unknown, am: unknown): unknown {
  if ((al_equal(op, "l.load") &&
    (xaListLen(args) === 3n) &&
    pairp(nth(0n, args)) &&
    al_eq(head(nth(0n, args)), sym("imm-type")) &&
    al_equal(al_str(nth(1n, nth(0n, args))), "i64") &&
    al_truthy(xaAirOptLicmVarP(nth(1n, args))) &&
    al_equal(xaAirOptLoopImm(nth(2n, args)), 3n))) {
    return xaAirOptLoopLenHp(xaAirBlkParams(al_vec_ref(al_vec_ref(fx, 0n), al_vec_ref(lp, 0n))), nth(1n, args), lp, fx, am);
  } else {
    return null;
  }
}

/** First header parameter of `ps` that `am` covers, that is length-stable, and that operand `v` is length-equal to. */
export function xaAirOptLoopLenHp(ps: unknown, v: unknown, lp: unknown, fx: unknown, am: unknown): unknown {
  if ((ps === null)) {
    return null;
  } else if (al_truthy((() => {
    const pn = nth(0n, head(ps));
    return (
      am.has(pn)
        ? (
          al_truthy(xaAirOptLoopLenstableP(pn, lp, fx))
            ? xaAirOptLoopLeneqP([v], pn, lp, fx, new Map(), 0n)
            : null
        )
        : null
    );
  })())) {
    return nth(0n, head(ps));
  } else {
    return xaAirOptLoopLenHp(tail(ps), v, lp, fx, am);
  }
}

/** Forcing map `m` with arm `arm` (1 true, 2 false) set for every block id of `ids`. */
export function xaAirOptLoopFmapArm(ids: unknown, arm: unknown, m: unknown): unknown {
  if ((ids === null)) {
    return m;
  } else {
    return xaAirOptLoopFmapArm(tail(ids), arm, mapPut(m, head(ids), arm));
  }
}

/** Forcing map `m` with the check block H and the probe block W of every site forced to their pass arm (1). */
export function xaAirOptLoopFmapSites(sites: unknown, m: unknown): unknown {
  if ((sites === null)) {
    return m;
  } else {
    return xaAirOptLoopFmapSites(tail(sites), mapPut(mapPut(m, nth(0n, head(sites)), 1n), nth(1n, head(sites)), 1n));
  }
}

/** Block ids of the block references `refs` pushed onto the worklist `wl`. */
export function xaAirOptLoopRefIds(refs: unknown, blkidx: unknown, wl: unknown): unknown {
  if ((refs === null)) {
    return wl;
  } else {
    return xaAirOptLoopRefIds(tail(refs), blkidx, cons((blkidx.get(nth(1n, head(refs))) ?? null), wl));
  }
}

/**
 * Blocks of the body set `body` reachable from the worklist `wl` when each block of the forcing map `fm` follows only
 * the forced arm of its `br`: a set.
 */
export function xaAirOptLoopReach(wl: unknown, fm: unknown, blocks: unknown, blkidx: unknown, body: unknown, seen: unknown): unknown {
  if ((wl === null)) {
    return seen;
  } else if (((!numberp(head(wl))) || seen.has(head(wl)) || (!body.has(head(wl))))) {
    return xaAirOptLoopReach(tail(wl), fm, blocks, blkidx, body, seen);
  } else {
    const b = head(wl);
    const term = xaAirBlkTerm(al_vec_ref(blocks, b));
    const arm = (fm.get(b) ?? null);
    const refs = (
      (numberp(arm) &&
        (!(term === null)) &&
        al_equal(xaAirOptLicmOpstr(xaAirTermOp(term)), "br") &&
        (xaListLen(xaAirTermArgs(term)) === 3n))
        ? [nth(arm, xaAirTermArgs(term))]
        : xaAirOptLoopBlkRefs(al_vec_ref(blocks, b))
    );
    return xaAirOptLoopReach(xaAirOptLoopRefIds(refs, blkidx, tail(wl)), fm, blocks, blkidx, body, mapPut(seen, b, true));
  }
}

/** True when every instruction of insts[i..n) keeps a pwf proof (xa-air-pwf-safe-inst-p). */
export function xaAirOptLoopSafeInstsP(insts: unknown, i: bigint, n: bigint): unknown {
  if ((i >= n)) {
    return true;
  } else if (al_truthy(xaAirPwfSafeInstP(al_vec_ref(insts, i)))) {
    return xaAirOptLoopSafeInstsP(insts, al_wrap((i + 1n)), n);
  } else {
    return null;
  }
}

/** True when every instruction of the blocks `ids` keeps a pwf proof. */
export function xaAirOptLoopSafeBlksP(ids: unknown, blocks: unknown): unknown {
  if ((ids === null)) {
    return true;
  } else if (al_truthy((() => {
    const insts = xaAirBlkInsts(al_vec_ref(blocks, head(ids)));
    return xaAirOptLoopSafeInstsP(insts, 0n, al_len(insts));
  })())) {
    return xaAirOptLoopSafeBlksP(tail(ids), blocks);
  } else {
    return null;
  }
}

/** The ids of `ids` in the set `rs`. */
export function xaAirOptLoopInSet(ids: unknown, rs: unknown, acc: unknown): unknown {
  if ((ids === null)) {
    return reverse(acc);
  } else if (rs.has(head(ids))) {
    return xaAirOptLoopInSet(tail(ids), rs, cons(head(ids), acc));
  } else {
    return xaAirOptLoopInSet(tail(ids), rs, acc);
  }
}

/**
 * Header parameter that the value `v` is on every path reachable under the forcing (the set `rs`), or nil: `v` itself
 * when it is a length-stable header parameter, else, for a parameter of a non-header body block, the one such
 * parameter that every reachable in-edge passes (at most 8 joins deep).
 */
export function xaAirOptLoopIdent(v: unknown, lp: unknown, fx: unknown, rs: unknown, n: bigint): unknown {
  const site = xaAirOptLicmSite(v, al_vec_ref(fx, 2n), al_vec_ref(fx, 0n));
  const b = (pairp(site) ? nth(0n, site) : null);
  if (((b === null) || (!(nth(1n, site) === null)) || (n > 8n))) {
    return null;
  } else if ((b === al_vec_ref(lp, 0n))) {
    if (al_truthy(xaAirOptLoopLenstableP(v, lp, fx))) {
      return v;
    } else {
      return null;
    }
  } else if ((!(al_vec_ref(lp, 1n)).has(b))) {
    return null;
  } else {
    const blk = al_vec_ref(al_vec_ref(fx, 0n), b);
    const as = xaAirOptLoopInArgs(xaAirOptLoopParamIdx(xaAirBlkParams(blk), v, 0n), xaAirOptLoopInSet(((al_vec_ref(fx, 3n)).get(b) ?? null), rs, null), al_vec_ref(fx, 0n), xaAirBlkName(blk), null);
    if ((al_eq(as, sym("no")) || (as === null))) {
      return null;
    } else {
      return xaAirOptLoopIdentAll(as, lp, fx, rs, al_wrap((n + 1n)), null);
    }
  }
}

/** Common header parameter (xa-air-opt-loop-ident) of the operands `as` (seeded by `hp`), or nil. */
export function xaAirOptLoopIdentAll(as: unknown, lp: unknown, fx: unknown, rs: unknown, n: bigint, hp: unknown): unknown {
  if ((as === null)) {
    return hp;
  } else {
    const h1 = (
      al_truthy(xaAirOptLicmVarP(head(as)))
        ? xaAirOptLoopIdent(nth(1n, head(as)), lp, fx, rs, n)
        : null
    );
    if (((h1 === null) || ((!(hp === null)) && (!(al_equal(h1, hp)))))) {
      return null;
    } else {
      return xaAirOptLoopIdentAll(tail(as), lp, fx, rs, n, h1);
    }
  }
}

/** True when the string `s` is an element of the list `xs`. */
export function xaAirOptLoopStrMemP(s: unknown, xs: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else if (al_equal(s, head(xs))) {
    return true;
  } else {
    return xaAirOptLoopStrMemP(s, tail(xs));
  }
}

/**
 * Distinct container header parameters of `sites` (xa-air-opt-loop-ident under the reachable set `rs`) consed onto
 * `acc`, or 'no when some container is not one or its latch argument is not that very parameter.
 */
export function xaAirOptLoopWfHps(sites: unknown, lp: unknown, fx: unknown, rs: unknown, acc: unknown): unknown {
  if ((sites === null)) {
    return acc;
  } else {
    const hp = xaAirOptLoopIdent(nth(4n, head(sites)), lp, fx, rs, 0n);
    const k = (
      (hp === null)
        ? -1n
        : xaAirOptLoopParamIdx(xaAirBlkParams(al_vec_ref(al_vec_ref(fx, 0n), al_vec_ref(lp, 0n))), hp, 0n)
    );
    const la = ((k < 0n) ? null : nth(k, al_vec_ref(lp, 6n)));
    if (((hp === null) ||
      (!al_truthy(xaAirOptLicmVarP(la))) ||
      (!(al_equal((al_equal(nth(1n, la), hp) ? hp : xaAirOptLoopIdent(nth(1n, la), lp, fx, rs, 0n)), hp))))) {
      return sym("no");
    } else if (al_truthy(xaAirOptLoopStrMemP(hp, acc))) {
      return xaAirOptLoopWfHps(tail(sites), lp, fx, rs, acc);
    } else {
      return xaAirOptLoopWfHps(tail(sites), lp, fx, rs, cons(hp, acc));
    }
  }
}

/**
 * Setter sites (pwf records `(h w p f v kind guards)`) of the body blocks `bids` consed onto `acc`, or 'no when one has
 * subtag guards (an unproven container kind) or a block outside the body set `body`.
 */
export function xaAirOptLoopWfSites(bids: unknown, blocks: unknown, preds: unknown, defs: unknown, uses: unknown, blkidx: unknown, body: unknown, acc: unknown): unknown {
  if ((bids === null)) {
    return acc;
  } else {
    const s = xaAirPwfSite(blocks, head(bids), preds, defs, uses, blkidx);
    if ((s === null)) {
      return xaAirOptLoopWfSites(tail(bids), blocks, preds, defs, uses, blkidx, body, acc);
    } else if (((!(nth(6n, s) === null)) ||
      (!(body.has(nth(0n, s)))) ||
      (!(body.has(nth(2n, s)))) ||
      (!(body.has(nth(3n, s)))))) {
      return sym("no");
    } else {
      return xaAirOptLoopWfSites(tail(bids), blocks, preds, defs, uses, blkidx, body, cons(s, acc));
    }
  }
}

/**
 * Map from each site's check block H to the length of its trailing single-use sandbox test (xa-air-pwf-sb-tail),
 * which the forced clone drops.
 */
export function xaAirOptLoopHdrop(sites: unknown, blocks: unknown, uses: unknown, m: unknown): unknown {
  if ((sites === null)) {
    return m;
  } else {
    const h = nth(0n, head(sites));
    const hb = al_vec_ref(blocks, h);
    return xaAirOptLoopHdrop(tail(sites), blocks, uses, mapPut(m, h, xaAirPwfSbTail(xaAirBlkInsts(hb), xaAirPwfVar(head(xaAirTermArgs(xaAirBlkTerm(hb)))), uses)));
  }
}

/**
 * Writable-versioning plan (sites hps fmap hdrop) of a loop with bounds checks `cks`, or nil (see the section
 * header): the body's setter sites, their distinct container parameters, the forcing map and the check-block test
 * lengths (xa-air-opt-loop-hdrop).
 */
export function xaAirOptLoopWfPlan(fx: unknown, lp: unknown, iv: unknown, cks: unknown, fcks: unknown): unknown {
  const blocks = al_vec_ref(fx, 0n);
  const nb = al_len(blocks);
  const blkidx = al_vec_ref(fx, 1n);
  const any = xaAirPwfAnyProbeP(blocks, 0n, nb);
  const preds = (al_truthy(any) ? head(xaAirPwfCfg(blocks, 0n, nb, blkidx, new Map(), new Map())) : null);
  const uses = (al_truthy(any) ? xaAirPwfUses(blocks, 0n, nb, new Map()) : null);
  const sites = (
    al_truthy(any)
      ? xaAirOptLoopWfSites(al_vec_ref(lp, 2n), blocks, preds, xaAirPwfDefs(blocks, 0n, nb, null, 0n, new Map()), uses, blkidx, al_vec_ref(lp, 1n), null)
      : null
  );
  if (((sites === null) || al_eq(sites, sym("no")))) {
    return null;
  } else {
    const fm = xaAirOptLoopFmapSites(sites, xaAirOptLoopFfiFmap(
      fcks,
      xaAirOptLoopFmapArm(xaAirOptLoopCkBids(cks, null), 1n, xaAirOptLoopFmapArm(al_vec_ref(iv, 9n), 2n, new Map()))
    ));
    const rs = xaAirOptLoopReach([al_vec_ref(lp, 0n)], fm, blocks, blkidx, al_vec_ref(lp, 1n), new Map());
    const hps = (
      al_truthy(xaAirOptLoopSafeBlksP(mapKeys(rs), blocks))
        ? xaAirOptLoopWfHps(sites, lp, fx, rs, null)
        : sym("no")
    );
    if ((al_eq(hps, sym("no")) || (hps === null))) {
      return null;
    } else {
      return [sites, hps, fm, xaAirOptLoopHdrop(sites, blocks, uses, new Map())];
    }
  }
}

/**
 * Appends to the dispatch terms `terms` the writable plan's container terms: `sandbox != 2`, then per container
 * parameter `rt_w1d_vec_writable(obj) != 0` on its entry value (the setters' own probe). Returns (terms . state).
 */
export function xaAirOptLoopWfConds(wf: unknown, am: unknown, ms: unknown, terms: unknown, fx: unknown): unknown {
  const sb = xaAirOptLoopEmit(ms, "lv_sb", "i64", "l.tc.load", [[sym("imm-type"), "i64"], [sym("imm-sym"), "sandbox"]], fx);
  const cs = xaAirOptLoopEmit(tail(sb), "lv_sbok", "b1", "l.ne", [head(sb), [sym("imm-i"), 2n]], fx);
  return xaAirOptLoopWrConds(nth(1n, wf), am, tail(cs), append(terms, [head(cs)]), fx);
}

/** Per-parameter ownership probes of xa-air-opt-loop-wf-conds over the container parameter names `hps`. */
export function xaAirOptLoopWrConds(hps: unknown, am: unknown, ms: unknown, terms: unknown, fx: unknown): unknown {
  if ((hps === null)) {
    return cons(terms, ms);
  } else {
    const vw = xaAirOptLoopEmit(ms, "lv_vw", "i64", "l.val.bits", [(am.get(head(hps)) ?? null)], fx);
    const ob = xaAirOptLoopEmit(tail(vw), "lv_ob", "i64", "l.sub", [head(vw), [sym("imm-i"), 5n]], fx);
    const ow = xaAirOptLoopEmit(tail(ob), "lv_ow", "i64", "call.rt", [[sym("imm-sym"), "rt_w1d_vec_writable"], head(ob)], fx);
    const cw = xaAirOptLoopEmit(tail(ow), "lv_wok", "b1", "l.ne", [head(ow), [sym("imm-i"), 0n]], fx);
    return xaAirOptLoopWrConds(tail(hps), am, tail(cw), append(terms, [head(cw)]), fx);
  }
}

/**
 * Cloned blocks `cblks` with every site of `sites` forced: its check block H jumps to its pass arm without its
 * trailing sandbox test (`hdrop`), and its probe block W, whose values are local guard computations only (pwf site
 * rule), becomes an empty jump to the in-place block P. The forced clone header is marked `lv-wfh`.
 */
export function xaAirOptLoopWfForce(sites: unknown, cblks: unknown, blocks: unknown, bmap: unknown, hdrop: unknown): unknown {
  if ((sites === null)) {
    return cblks;
  } else {
    const s = head(sites);
    const hn = (bmap.get(xaAirBlkName(al_vec_ref(blocks, nth(0n, s)))) ?? null);
    const wn = (bmap.get(xaAirBlkName(al_vec_ref(blocks, nth(1n, s)))) ?? null);
    const hb = xaAirOptLoopFindNamed(cblks, hn);
    const wb = xaAirOptLoopFindNamed(cblks, wn);
    const hi = xaAirBlkInsts(hb);
    const h2 = xaAirOptLoopWith(hb, xaAirPwfTake(hi, 0n, al_wrap((al_len(hi) - (hdrop.get(nth(0n, s)) ?? null))), null, null), xaAirOptLoopJump(nth(1n, xaAirTermArgs(xaAirBlkTerm(hb)))));
    const w2 = xaAirOptLoopWith(wb, xaAirListToVec(null), xaAirOptLoopJump(nth(1n, xaAirTermArgs(xaAirBlkTerm(wb)))));
    return xaAirOptLoopWfForce(tail(sites), xaAirOptLoopReplaceNamed(xaAirOptLoopReplaceNamed(cblks, hn, h2, null), wn, w2, null), blocks, bmap, hdrop);
  }
}

/** Cloned blocks with the fast header named `fh` carrying the `lv-wfh` mark (xa-air-opt-loop-unforce-fn). */
export function xaAirOptLoopMarkFh(cblks: unknown, fh: unknown): unknown {
  const b = xaAirOptLoopFindNamed(cblks, fh);
  return xaAirOptLoopReplaceNamed(cblks, fh, xaAirMkBlk(
    xaAirBlkId(b),
    fh,
    xaAirBlkParams(b),
    xaAirBlkInsts(b),
    xaAirBlkTerm(b),
    cons("lv-wfh", xaAirBlkAttrs(b))
  ), null);
}

/** True when some block of `b..nb-1` carries the attribute `key`. */
export function xaAirOptLoopAttrAnyP(blocks: unknown, b: bigint, nb: bigint, key: unknown): unknown {
  if ((b >= nb)) {
    return null;
  } else if (al_truthy(xaAirOptLicmTagP(xaAirBlkAttrs(al_vec_ref(blocks, b)), key))) {
    return true;
  } else {
    return xaAirOptLoopAttrAnyP(blocks, al_wrap((b + 1n)), nb, key);
  }
}

/**
 * The blocks `b..nb-1` with every `lv-wdisp` dispatch `br c F S` replaced by an unmarked `jump S` that keeps its
 * parameters and instructions, as a list: LICM or GVN may have placed values there that the original loop uses.
 */
export function xaAirOptLoopUnforceBlks(blocks: unknown, b: bigint, nb: bigint, acc: unknown): unknown {
  if ((b >= nb)) {
    return reverse(acc);
  } else {
    const blk = al_vec_ref(blocks, b);
    const term = xaAirBlkTerm(blk);
    const targs = ((term === null) ? null : xaAirTermArgs(term));
    return xaAirOptLoopUnforceBlks(blocks, al_wrap((b + 1n)), nb, cons(
      (
        (al_truthy(xaAirOptLicmTagP(xaAirBlkAttrs(blk), "lv-wdisp")) &&
          (!(term === null)) &&
          al_equal(xaAirOptLicmOpstr(xaAirTermOp(term)), "br") &&
          (xaListLen(targs) === 3n))
          ? xaAirMkBlk(
            xaAirBlkId(blk),
            xaAirBlkName(blk),
            xaAirBlkParams(blk),
            xaAirBlkInsts(blk),
            xaAirOptLoopJump(nth(2n, targs)),
            null
          )
          : blk
      ),
      acc
    ));
  }
}

/** Names of the `lv-wdisp` blocks of `b..nb-1` as a set. */
export function xaAirOptLoopWdispNames(blocks: unknown, b: bigint, nb: bigint, m: unknown): unknown {
  if ((b >= nb)) {
    return m;
  } else if (al_truthy(xaAirOptLicmTagP(xaAirBlkAttrs(al_vec_ref(blocks, b)), "lv-wdisp"))) {
    return xaAirOptLoopWdispNames(blocks, al_wrap((b + 1n)), nb, mapPut(m, xaAirBlkName(al_vec_ref(blocks, b)), true));
  } else {
    return xaAirOptLoopWdispNames(blocks, al_wrap((b + 1n)), nb, m);
  }
}

/**
 * True when instruction `ins` only computes its result (a pure op, a comparison, a load, a thread-context read, the
 * ownership probe or a CPU-feature query), so it can go once nothing uses that result.
 */
export function xaAirOptLoopDeadOpP(ins: unknown): unknown {
  const op = xaAirOptLicmOpstr(xaAirInstOp(ins));
  const k = xaAirOptLicmOpClass(op);
  return (
    al_eq(k, sym("pure")) ||
    (
      al_eq(k, sym("load")) ||
      (
        al_eq(k, sym("tc-load")) ||
        (
          al_equal(op, "l.cpu.has") ||
          (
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
                        (
                          al_equal(op, "l.ule") ||
                          (
                            al_equal(op, "l.ugt") ||
                            (
                              al_equal(op, "l.uge") ||
                              (
                                al_equal(op, "call.rt") &&
                                al_equal(xaAirVCalleeName(xaAirInstArgs(ins)), "rt_w1d_vec_writable")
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

/** Use counts `uses` with one use of every variable operand of `args` taken back. */
export function xaAirOptLoopUnuse(args: unknown, uses: unknown): unknown {
  if ((args === null)) {
    return uses;
  } else if (al_truthy(xaAirOptLicmVarP(head(args)))) {
    const c = (uses.get(nth(1n, head(args))) ?? null);
    return xaAirOptLoopUnuse(tail(args), ((c === null) ? uses : mapPut(uses, nth(1n, head(args)), al_wrap((c - 1n)))));
  } else {
    return xaAirOptLoopUnuse(tail(args), uses);
  }
}

/**
 * Instructions insts[0..i] of a revoked dispatch, scanned last to first, minus those whose single result has no use
 * left and whose op only computes it (xa-air-opt-loop-dead-op-p): the dispatch tests die with its branch, a value
 * the loop uses stays. Returns (kept instructions in order . uses).
 */
export function xaAirOptLoopDceInsts(insts: unknown, i: bigint, uses: unknown, acc: unknown): unknown {
  if ((i < 0n)) {
    return cons(acc, uses);
  } else {
    const ins = al_vec_ref(insts, i);
    const ds = xaAirInstDsts(ins);
    const dn = ((pairp(ds) && (tail(ds) === null)) ? nth(0n, head(ds)) : null);
    const c = ((dn === null) ? null : (uses.get(dn) ?? null));
    if (((!(dn === null)) && ((c === null) || (c <= 0n)) && al_truthy(xaAirOptLoopDeadOpP(ins)))) {
      return xaAirOptLoopDceInsts(insts, al_wrap((i - 1n)), xaAirOptLoopUnuse(xaAirInstArgs(ins), uses), acc);
    } else {
      return xaAirOptLoopDceInsts(insts, al_wrap((i - 1n)), uses, cons(ins, acc));
    }
  }
}

/** The blocks `b..nb-1` with the dead dispatch instructions of the blocks named in `rw` removed, as a list. */
export function xaAirOptLoopDceBlks(blocks: unknown, b: bigint, nb: bigint, rw: unknown, uses: unknown, acc: unknown): unknown {
  if ((b >= nb)) {
    return reverse(acc);
  } else {
    const blk = al_vec_ref(blocks, b);
    if ((!rw.has(xaAirBlkName(blk)))) {
      return xaAirOptLoopDceBlks(blocks, al_wrap((b + 1n)), nb, rw, uses, cons(blk, acc));
    } else {
      const insts = xaAirBlkInsts(blk);
      const r = xaAirOptLoopDceInsts(insts, al_wrap((al_len(insts) - 1n)), uses, null);
      return xaAirOptLoopDceBlks(blocks, al_wrap((b + 1n)), nb, rw, tail(r), cons(xaAirOptLoopWith(blk, xaAirListToVec(head(r)), xaAirBlkTerm(blk)), acc));
    }
  }
}

/**
 * ACR revocation of the writable-versioned loops of AIR-L function `fn`: every `lv-wdisp` dispatch jumps straight to
 * its original, fully checked loop, the unreachable fast clones are removed, and so are the dispatch tests nothing
 * uses any more. The ACR pass calls this before it puts a preemption poll, a GC safepoint, at every cycle header, so
 * no forced store runs after a safepoint that follows its dispatch probe. A forced clone that is still reachable
 * afterwards is a compiler error (fail closed).
 */
export function xaAirOptLoopUnforceFn(fn: unknown): unknown {
  const blocks = xaAirFnBlocks(fn);
  const nb = (vecp(blocks) ? al_len(blocks) : 0n);
  if ((!(al_truthy(xaAirOptLoopAttrAnyP(blocks, 0n, nb, "lv-wfh"))))) {
    return fn;
  } else {
    const rw = xaAirOptLoopWdispNames(blocks, 0n, nb, new Map());
    const f1 = xaAirOptLCfgDce(xaAirOptRebuildFn(fn, xaAirListToVec(xaAirOptLoopUnforceBlks(blocks, 0n, nb, null))));
    const b1 = xaAirFnBlocks(f1);
    const n1 = al_len(b1);
    const f2 = xaAirOptRebuildFn(
      f1,
      xaAirListToVec(xaAirOptLoopDceBlks(b1, 0n, n1, rw, xaAirPwfUses(b1, 0n, n1, new Map()), null))
    );
    if (al_truthy(xaAirOptLoopAttrAnyP(b1, 0n, n1, "lv-wfh"))) {
      throw new Error(("loop-opt: writable-versioned loop not revocable for ACR in " + al_str(xaAirFnName(fn))));
    } else {
      return f2;
    }
  }
}

/**
 * Strength-reduction spec of an instruction, or nil: ('b K) for X * K or X << s (K = 2^s, or an invariant `i64` K),
 * ('s K) for (l.sar X 3) * K with K an integer multiple of 8 (tagged fixnum IV).
 */
export function xaAirOptLoopSrSpec(ins: unknown, lp: unknown, iv: unknown, fx: unknown): unknown {
  const op = xaAirOptLicmOpstr(xaAirInstOp(ins));
  const args = xaAirInstArgs(ins);
  const ds = xaAirInstDsts(ins);
  if ((!(pairp(ds) &&
    (tail(ds) === null) &&
    al_equal(nth(1n, head(ds)), "i64") &&
    (xaListLen(args) === 2n)))) {
    return null;
  } else if (al_equal(op, "l.mul")) {
    const r = xaAirOptLoopSrMul(nth(0n, args), nth(1n, args), lp, iv, fx);
    if ((r === null)) {
      return xaAirOptLoopSrMul(nth(1n, args), nth(0n, args), lp, iv, fx);
    } else {
      return r;
    }
  } else if (al_equal(op, "l.shl")) {
    const s = xaAirOptLoopImm(nth(1n, args));
    if ((numberp(s) && (s >= 1n) && (s <= 30n))) {
      return xaAirOptLoopSrMul(nth(0n, args), [sym("imm-i"), xaAirOptPow2Val(s, 1n)], lp, iv, fx);
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Multiplier spec of `x * k` (see xa-air-opt-loop-sr-spec), or nil. */
export function xaAirOptLoopSrMul(x: unknown, k: unknown, lp: unknown, iv: unknown, fx: unknown): unknown {
  const pn = al_vec_ref(iv, 1n);
  const pval = al_vec_ref(iv, 2n);
  const kc = xaAirOptLoopImm(k);
  const kok = (
    numberp(kc) &&
    (
      al_bool((kc < 2147483648n)) &&
      (al_bool((kc > -2147483648n)) && (al_bool((!(kc === 0n))) && al_bool((!(kc === 1n)))))
    )
  );
  const xa = xaAirOptLoopDefArgs(x, fx);
  if (al_truthy(xaAirOptLoopXP(x, pn, pval, fx))) {
    if (al_truthy(kok)) {
      return [sym("b"), kc];
    } else if ((al_truthy(xaAirOptLicmVarP(k)) &&
      al_equal(xaAirOptLicmTypeOf(nth(1n, k), al_vec_ref(fx, 2n)), "i64") &&
      al_truthy(xaAirOptLoopInvP(k, lp, fx)))) {
      return [sym("b"), k];
    } else {
      return null;
    }
  } else if ((al_truthy(pval) &&
    al_truthy(kok) &&
    ((kc & 7n) === 0n) &&
    al_equal(xaAirOptLoopDefOp(x, fx), "l.sar") &&
    al_equal(nth(1n, xa), [sym("imm-i"), 3n]) &&
    al_truthy(xaAirOptLoopXP(nth(0n, xa), pn, true, fx)) &&
    al_truthy(xaAirOptLoopFixParamP(pn, lp, fx)))) {
    return [sym("s"), kc];
  } else {
    return null;
  }
}

/** True when header parameter `pn` carries the `fix` fact (every value a tagged fixnum, raw bits a multiple of 8). */
export function xaAirOptLoopFixParamP(pn: unknown, lp: unknown, fx: unknown): unknown {
  const hps = xaAirBlkParams(al_vec_ref(al_vec_ref(fx, 0n), al_vec_ref(lp, 0n)));
  const k = xaAirOptLoopParamIdx(hps, pn, 0n);
  return ((k >= 0n) ? xaAirOptLicmTagP(nth(2n, nth(k, hps)), "fix") : null);
}

/** Strength-reduction candidates (dst-name spec) of the loop blocks, at most `room`. */
export function xaAirOptLoopSrCands(bids: unknown, lp: unknown, iv: unknown, fx: unknown, room: bigint, acc: unknown): unknown {
  if (((bids === null) || (room <= xaListLen(acc)))) {
    return acc;
  } else {
    const insts = xaAirBlkInsts(al_vec_ref(al_vec_ref(fx, 0n), head(bids)));
    return xaAirOptLoopSrCands(tail(bids), lp, iv, fx, room, xaAirOptLoopSrCandsInsts(insts, 0n, al_len(insts), lp, iv, fx, room, acc));
  }
}

/** Candidate scan over insts[i..n) of one block. */
export function xaAirOptLoopSrCandsInsts(insts: unknown, i: bigint, n: bigint, lp: unknown, iv: unknown, fx: unknown, room: bigint, acc: unknown): unknown {
  if (((i >= n) || (room <= xaListLen(acc)))) {
    return acc;
  } else {
    const ins = al_vec_ref(insts, i);
    const sp = xaAirOptLoopSrSpec(ins, lp, iv, fx);
    return xaAirOptLoopSrCandsInsts(insts, al_wrap((i + 1n)), n, lp, iv, fx, room, ((sp === null) ? acc : cons([nth(0n, head(xaAirInstDsts(ins))), sp], acc)));
  }
}

/** Emits the entry value Q0 and the step S of one candidate at the dispatch block: returns ((q0 s) . state). */
export function xaAirOptLoopSrInit(cand: unknown, b0: unknown, lp: unknown, iv: unknown, fx: unknown, am: unknown, ms: unknown): unknown {
  const sp = nth(1n, cand);
  const k = nth(1n, sp);
  const c = al_vec_ref(iv, 5n);
  const x0 = (
    al_eq(nth(0n, sp), sym("s"))
      ? xaAirOptLoopEmit(ms, "lv_x0", "i64", "l.sar", [b0, [sym("imm-i"), 3n]], fx)
      : cons(b0, ms)
  );
  const km = (numberp(k) ? cons([sym("imm-i"), k], tail(x0)) : xaAirOptLoopMat(k, lp, fx, am, tail(x0), 0n));
  const q0 = xaAirOptLoopEmit(tail(km), "lv_q0", "i64", "l.mul", [head(x0), head(km)], fx);
  const cs = (al_eq(nth(0n, sp), sym("s")) ? al_wrap(al_div(c, 8n)) : c);
  const st = (
    numberp(k)
      ? cons([sym("imm-i"), al_wrap((cs * k))], tail(q0))
      : xaAirOptLoopEmit(tail(q0), "lv_qs", "i64", "l.mul", [head(km), [sym("imm-i"), cs]], fx)
  );
  return cons([head(q0), head(st)], tail(st));
}

/** Emits Q0 and S for every candidate: returns (((q0 s) ...) . state). */
export function xaAirOptLoopSrInits(cands: unknown, b0: unknown, lp: unknown, iv: unknown, fx: unknown, am: unknown, ms: unknown, acc: unknown): unknown {
  if ((cands === null)) {
    return cons(reverse(acc), ms);
  } else {
    const r = xaAirOptLoopSrInit(head(cands), b0, lp, iv, fx, am, ms);
    return xaAirOptLoopSrInits(tail(cands), b0, lp, iv, fx, am, tail(r), cons(head(r), acc));
  }
}

/**
 * New header parameters (q i64), latch increments `(= (qn i64) (l.add q s))`, the latch's extra edge arguments and
 * the substitution candidate-dst -> q, as (params incs latch-args subst taken).
 */
export function xaAirOptLoopSrNames(cands: unknown, qs: unknown, fx: unknown, taken: unknown, ps: unknown, incs: unknown, las: unknown, subst: unknown): unknown {
  if ((cands === null)) {
    return [reverse(ps), reverse(incs), reverse(las), subst, taken];
  } else {
    const q = xaAirOptLicmFresh("lv_q", "_", 0n, al_vec_ref(fx, 2n), taken);
    const qn = xaAirOptLicmFresh("lv_qn", "_", 0n, al_vec_ref(fx, 2n), mapPut(taken, q, true));
    return xaAirOptLoopSrNames(tail(cands), tail(qs), fx, mapPut(mapPut(taken, q, true), qn, true), cons([q, "i64"], ps), cons(
      xaAirMkInst([[qn, "i64"]], "l.add", [[sym("var"), q], nth(1n, head(qs))], null, null, null),
      incs
    ), cons([sym("var"), qn], las), mapPut(subst, nth(0n, head(cands)), [sym("var"), q]));
  }
}

/** Removes the instructions whose single destination is in `dead` from insts[i..n). */
export function xaAirOptLoopDrop(insts: unknown, i: bigint, n: bigint, dead: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return reverse(acc);
  } else {
    const ins = al_vec_ref(insts, i);
    const ds = xaAirInstDsts(ins);
    const hit = (pairp(ds) && (al_bool((tail(ds) === null)) && al_bool(dead.has(nth(0n, head(ds))))));
    return xaAirOptLoopDrop(insts, al_wrap((i + 1n)), n, dead, (al_truthy(hit) ? acc : cons(ins, acc)));
  }
}

/** Strength reduction of one canonical plain-add loop: returns (new-fn . header-names) or nil. */
export function xaAirOptLoopLsr(fn: unknown, fx: unknown, lp: unknown, iv: unknown): unknown {
  const hps = xaAirBlkParams(al_vec_ref(al_vec_ref(fx, 0n), al_vec_ref(lp, 0n)));
  const room = (
    al_eq(al_vec_ref(iv, 8n), sym("add"))
      ? ((xaListLen(hps) < 8n) ? 2n : al_wrap((10n - xaListLen(hps))))
      : 0n
  );
  const cands = ((room > 0n) ? reverse(xaAirOptLoopSrCands(al_vec_ref(lp, 2n), lp, iv, fx, room, null)) : null);
  if ((cands === null)) {
    return null;
  } else {
    const dk = xaAirOptLoopDisp(lp, fx, new Map());
    const b0 = xaAirOptLoopB0(iv, dk, xaAirOptLoopMs(al_vec_ref(dk, 3n)), fx);
    const ir = xaAirOptLoopSrInits(cands, head(b0), lp, iv, fx, al_vec_ref(dk, 2n), tail(b0), null);
    return xaAirOptLoopLsrApply(fn, fx, lp, cands, dk, ir);
  }
}

/**
 * Rewriting half of xa-air-opt-loop-lsr: adds the Q header parameters and latch increments, drops the candidates,
 * substitutes their uses by Q, and enters through a dispatch block that jumps to the header with Q0.
 */
export function xaAirOptLoopLsrApply(fn: unknown, fx: unknown, lp: unknown, cands: unknown, dk: unknown, ir: unknown): unknown {
  const blocks = al_vec_ref(fx, 0n);
  const h = al_vec_ref(lp, 0n);
  const la = al_vec_ref(lp, 3n);
  const ms = tail(ir);
  const nm = xaAirOptLoopSrNames(cands, head(ir), fx, al_vec_ref(ms, 1n), null, null, null, new Map());
  const dead = xaAirOptLoopCandSet(cands, new Map());
  const hblk = al_vec_ref(blocks, h);
  const lblk = al_vec_ref(blocks, la);
  const lins = xaAirBlkInsts(lblk);
  const h2 = xaAirMkBlk(
    h,
    xaAirBlkName(hblk),
    append(xaAirBlkParams(hblk), nth(0n, nm)),
    xaAirBlkInsts(hblk),
    xaAirBlkTerm(hblk),
    xaAirBlkAttrs(hblk)
  );
  const l2 = xaAirOptLoopWith(lblk, xaAirListToVec(append(xaAirOptLoopDrop(lins, 0n, al_len(lins), dead, null), nth(1n, nm))), xaAirOptLoopRtTerm(xaAirBlkTerm(lblk), new Map(), al_vec_ref(lp, 5n), nth(2n, nm)));
  const rm = xaAirOptLoopDropBlks(al_vec_ref(lp, 2n), blocks, dead, mapPut(mapPut(new Map(), la, l2), h, h2));
  const dterm = xaAirOptLoopJump([
    sym("blk-ref"),
    al_vec_ref(lp, 5n),
    append(xaAirOptLoopParamVars(al_vec_ref(dk, 1n), null), xaAirOptLoopQ0s(head(ir), null))
  ]);
  const dblk = xaAirOptLoopDispBlk(dk, [al_vec_ref(ms, 0n), nth(4n, nm), al_vec_ref(ms, 2n)], dterm);
  const f1 = xaAirOptLoopAssemble(fn, fx, lp, rm, [dblk], al_vec_ref(dk, 0n));
  const bs = xaAirFnBlocks(f1);
  return cons(
    xaAirOptRebuildFn(f1, xaAirOptApplySubstBlks(bs, 0n, al_len(bs), nth(3n, nm), null)),
    [al_vec_ref(lp, 5n)]
  );
}

/** Entry values Q0 of the candidate inits. */
export function xaAirOptLoopQ0s(inits: unknown, acc: unknown): unknown {
  if ((inits === null)) {
    return reverse(acc);
  } else {
    return xaAirOptLoopQ0s(tail(inits), cons(nth(0n, head(inits)), acc));
  }
}

/** Set of candidate destination names. */
export function xaAirOptLoopCandSet(cands: unknown, m: unknown): unknown {
  if ((cands === null)) {
    return m;
  } else {
    return xaAirOptLoopCandSet(tail(cands), mapPut(m, nth(0n, head(cands)), true));
  }
}

/** Drops the candidate instructions from every loop block into the replacement map (keeping prior replacements). */
export function xaAirOptLoopDropBlks(bids: unknown, blocks: unknown, dead: unknown, rm: unknown): unknown {
  if ((bids === null)) {
    return rm;
  } else {
    const blk = (rm.has(head(bids)) ? (rm.get(head(bids)) ?? null) : al_vec_ref(blocks, head(bids)));
    const insts = xaAirBlkInsts(blk);
    return xaAirOptLoopDropBlks(tail(bids), blocks, dead, mapPut(rm, head(bids), xaAirOptLoopWith(blk, xaAirListToVec(xaAirOptLoopDrop(insts, 0n, al_len(insts), dead, null)), xaAirBlkTerm(blk))));
  }
}

/** True when no loop block is `cold` (tiny hot loops only). */
export function xaAirOptLoopNoColdP(bids: unknown, blocks: unknown): unknown {
  if ((bids === null)) {
    return true;
  } else if (al_truthy(xaAirOptLicmTagP(xaAirBlkAttrs(al_vec_ref(blocks, head(bids))), "cold"))) {
    return null;
  } else {
    return xaAirOptLoopNoColdP(tail(bids), blocks);
  }
}

/** Unroll factor of a canonical loop with induction record `iv`: 4, 2, or 0 when the loop is not a tiny pure loop. */
export function xaAirOptLoopFactor(lp: unknown, iv: unknown, fx: unknown): unknown {
  const blocks = al_vec_ref(fx, 0n);
  const bids = al_vec_ref(lp, 2n);
  const n = xaAirOptLoopNinsts(bids, blocks, 0n);
  const sum_2 = xaAirOptLicmSummary(
    bids,
    xaAirOptLicmBmInit(blocks, 0n, al_len(blocks), new Map()),
    blocks,
    [null, null, null]
  );
  return xaWordLoopUnrollFactor(bids, blocks, n, sum_2, lp, fx);
}

/** Clones the loop `f` times: returns (copies . taken) with copies a list of #(blocks bmap vmap). */
export function xaAirOptLoopCopies(blks: unknown, fx: unknown, f: bigint, taken: unknown, acc: unknown): unknown {
  if ((f <= 0n)) {
    return cons(reverse(acc), taken);
  } else {
    const cl = xaAirOptLoopClone(blks, fx, "_lu", taken);
    return xaAirOptLoopCopies(blks, fx, al_wrap((f - 1n)), al_vec_ref(cl, 3n), cons(cl, acc));
  }
}

/**
 * Rewrites copy j of the unrolled body: its header ends in `br (l.lt X_j Lm) T_j H` for j = 0 and in a jump to T_j
 * otherwise, and its latch edge enters the header of the next copy (copy 0 after the last).
 */
export function xaAirOptLoopUnrollCopy(cl: unknown, nextHn: unknown, lp: unknown, iv: unknown, fx: unknown, lm: unknown, cu: unknown): unknown {
  const bmap = al_vec_ref(cl, 1n);
  const vmap = al_vec_ref(cl, 2n);
  const hn = (bmap.get(al_vec_ref(lp, 5n)) ?? null);
  const ln = (bmap.get(xaAirBlkName(al_vec_ref(al_vec_ref(fx, 0n), al_vec_ref(lp, 3n)))) ?? null);
  const hb = xaAirOptLoopFindNamed(al_vec_ref(cl, 0n), hn);
  const tref = nth((al_truthy(al_vec_ref(iv, 11n)) ? 2n : 1n), xaAirTermArgs(xaAirBlkTerm(hb)));
  const hb2 = (
    (cu === null)
      ? xaAirMkBlk(
        -1n,
        xaAirBlkName(hb),
        xaWordLoopStripRangeParams(xaAirBlkParams(hb), null),
        xaAirBlkInsts(hb),
        xaAirOptLoopJump(tref),
        xaAirBlkAttrs(hb)
      )
      : xaAirOptLoopUnrollHead(hb, tref, lp, iv, vmap, lm, cu)
  );
  const b0 = xaAirOptLoopReplaceNamed(al_vec_ref(cl, 0n), hn, hb2, null);
  const b1 = ((cu === null) ? b0 : xaAirOptLoopMoveTick(b0, hn, nth(1n, tref)));
  const lb = xaAirOptLoopFindNamed(b1, ln);
  return xaAirOptLoopReplaceNamed(b1, ln, xaAirOptLoopRetarget(lb, mapPut(new Map(), hn, nextHn), null, null), null);
}

/** Attribute list without `loop-header` items. */
export function xaAirOptLoopNoLh(attrs: unknown, acc: unknown): unknown {
  if ((attrs === null)) {
    return reverse(acc);
  } else if (al_equal(al_str(head(attrs)), "loop-header")) {
    return xaAirOptLoopNoLh(tail(attrs), acc);
  } else {
    return xaAirOptLoopNoLh(tail(attrs), cons(head(attrs), acc));
  }
}

/**
 * Moves the `loop-header` mark of copy 0 from its header `hn` to its guard's true block `tn`: the sandbox fuel tick then runs
 * once per iteration, and a failing guard reaches the original header (which ticks) without a second tick. A header
 * without the mark leaves `blks` unchanged.
 */
export function xaAirOptLoopMoveTick(blks: unknown, hn: unknown, tn: unknown): unknown {
  const hb = xaAirOptLoopFindNamed(blks, hn);
  const tb = xaAirOptLoopFindNamed(blks, tn);
  if ((!(al_truthy(xaAirOptLicmTagP(xaAirBlkAttrs(hb), "loop-header"))))) {
    return blks;
  } else {
    const h2 = xaAirMkBlk(
      -1n,
      xaAirBlkName(hb),
      xaAirBlkParams(hb),
      xaAirBlkInsts(hb),
      xaAirBlkTerm(hb),
      xaAirOptLoopNoLh(xaAirBlkAttrs(hb), null)
    );
    const t2 = xaAirMkBlk(
      -1n,
      tn,
      xaAirBlkParams(tb),
      xaAirBlkInsts(tb),
      xaAirBlkTerm(tb),
      cons("loop-header", xaAirOptLoopNoLh(xaAirBlkAttrs(tb), null))
    );
    return xaAirOptLoopReplaceNamed(xaAirOptLoopReplaceNamed(blks, hn, h2, null), tn, t2, null);
  }
}

/** Header of copy 0: appends `(= (cu b1) (l.lt X_0 Lm))` and branches to T_0 or to the original header. */
export function xaAirOptLoopUnrollHead(hb: unknown, tref: unknown, lp: unknown, iv: unknown, vmap: unknown, lm: unknown, cu: unknown): unknown {
  const x = al_vec_ref(iv, 3n);
  const x0 = (vmap.has(nth(1n, x)) ? (vmap.get(nth(1n, x)) ?? null) : x);
  const ci = xaAirMkInst([[cu, "b1"]], "l.lt", [x0, lm], null, null, null);
  const insts = xaAirBlkInsts(hb);
  return xaAirOptLoopWith(hb, xaAirOptLicmVecAppend(insts, 0n, al_len(insts), [ci], null), xaAirMkTerm(
    "br",
    [
      [sym("var"), cu],
      tref,
      [sym("blk-ref"), al_vec_ref(lp, 5n), xaAirOptLoopParamVars(xaAirBlkParams(hb), null)]
    ],
    null,
    null
  ));
}

/**
 * Rewrites every copy (j = 0..f-1, `hs` the headers from copy j on, `h0` the header of copy 0) and concatenates
 * their blocks.
 */
export function xaAirOptLoopUnrollAll(cls: unknown, hs: unknown, h0: unknown, lp: unknown, iv: unknown, fx: unknown, lm: unknown, cu: unknown, j: bigint, acc: unknown): unknown {
  if ((cls === null)) {
    return acc;
  } else {
    const next = ((tail(hs) === null) ? h0 : nth(1n, hs));
    return xaAirOptLoopUnrollAll(tail(cls), tail(hs), h0, lp, iv, fx, lm, cu, al_wrap((j + 1n)), append(acc, xaAirOptLoopUnrollCopy(head(cls), next, lp, iv, fx, lm, ((j === 0n) ? cu : null))));
  }
}

/** Copy header names of the clone list. */
export function xaAirOptLoopCopyHns(cls: unknown, hn: unknown, acc: unknown): unknown {
  if ((cls === null)) {
    return reverse(acc);
  } else {
    return xaAirOptLoopCopyHns(tail(cls), hn, cons(((al_vec_ref(head(cls), 1n)).get(hn) ?? null), acc));
  }
}

/** Unrolling of one tiny canonical loop: returns (new-fn . header-names) or nil. */
export function xaAirOptLoopUnroll(fn: unknown, fx: unknown, lp: unknown, iv: unknown): unknown {
  const f = xaAirOptLoopFactor(lp, iv, fx);
  const k = al_wrap((al_wrap((f - 1n)) * al_vec_ref(iv, 5n)));
  if (((f === 0n) || (k >= 1048576n))) {
    return null;
  } else {
    const dk = xaAirOptLoopDisp(lp, fx, new Map());
    const ml = xaAirOptLoopMat(al_vec_ref(iv, 4n), lp, fx, al_vec_ref(dk, 2n), xaAirOptLoopMs(al_vec_ref(dk, 3n)), 0n);
    if ((ml === null)) {
      return null;
    } else {
      const lm = xaAirOptLoopEmit(tail(ml), "lv_lm", "i64", "l.sub", [head(ml), [sym("imm-i"), k]], fx);
      const ok = xaAirOptLoopEmit(tail(lm), "lv_uk", "b1", "l.lt", [head(lm), head(ml)], fx);
      return xaAirOptLoopUnrollApply(fn, fx, lp, iv, f, dk, head(lm), ok);
    }
  }
}

/** Rewriting half of xa-air-opt-loop-unroll: builds the copies, chains them, and dispatches on the wrap test. */
export function xaAirOptLoopUnrollApply(fn: unknown, fx: unknown, lp: unknown, iv: unknown, f: unknown, dk: unknown, lm: unknown, ok: unknown): unknown {
  const blocks = al_vec_ref(fx, 0n);
  const ms = tail(ok);
  const cp = xaAirOptLoopCopies(xaAirOptLoopCurBlks(al_vec_ref(lp, 2n), new Map(), blocks, null), fx, f, al_vec_ref(ms, 1n), null);
  const cu = xaAirOptLicmFresh("lv_cu", "_", 0n, al_vec_ref(fx, 2n), tail(cp));
  const hns = xaAirOptLoopCopyHns(head(cp), al_vec_ref(lp, 5n), null);
  const cblks = xaAirOptLoopUnrollAll(head(cp), hns, head(hns), lp, iv, fx, lm, cu, 0n, null);
  const dps = xaAirOptLoopParamVars(al_vec_ref(dk, 1n), null);
  const dterm = xaAirMkTerm(
    "br",
    [head(ok), [sym("blk-ref"), head(hns), dps], [sym("blk-ref"), al_vec_ref(lp, 5n), dps]],
    null,
    null
  );
  const dblk = xaAirOptLoopDispBlk(dk, ms, dterm);
  return cons(
    xaAirOptLoopAssemble(fn, fx, lp, new Map(), cons(dblk, cblks), al_vec_ref(dk, 0n)),
    cons(al_vec_ref(lp, 5n), hns)
  );
}

/**
 * True when operand `a` (a variable, edge reference or switch arm, recursively) only reads values that dominate
 * position `i` of reachable block `b` (block parameters sit at position -1) and every edge matches its target's arity.
 */
export function xaAirOptLoopDomOpsP(ops: unknown, b: unknown, i: bigint, fx: unknown): unknown {
  if ((ops === null)) {
    return true;
  } else {
    const a = head(ops);
    if (al_truthy(xaAirOptLoopRefP(a))) {
      return (
        al_truthy(xaAirOptLoopArityP(a, fx))
          ? xaAirOptLoopDomOpsP(append(nth(2n, a), tail(ops)), b, i, fx)
          : null
      );
    } else if ((pairp(a) && al_eq(head(a), sym("sw-arm")))) {
      return xaAirOptLoopDomOpsP(cons(nth(2n, a), tail(ops)), b, i, fx);
    } else if ((!al_truthy(xaAirOptLicmVarP(a)))) {
      return xaAirOptLoopDomOpsP(tail(ops), b, i, fx);
    } else if (al_truthy(xaAirOptLoopDomUseP(((al_vec_ref(fx, 2n)).get(nth(1n, a)) ?? null), b, i, fx))) {
      return xaAirOptLoopDomOpsP(tail(ops), b, i, fx);
    } else {
      return null;
    }
  }
}

/** True when block reference `r` names an existing block and passes one argument of the right type per parameter. */
export function xaAirOptLoopArityP(r: unknown, fx: unknown): unknown {
  const t0 = ((al_vec_ref(fx, 1n)).get(nth(1n, r)) ?? null);
  return (
    numberp(t0)
      ? (
        (xaListLen(nth(2n, r)) === xaListLen(xaAirBlkParams(al_vec_ref(al_vec_ref(fx, 0n), t0))))
          ? xaAirOptLoopArgTypesP(nth(2n, r), xaAirBlkParams(al_vec_ref(al_vec_ref(fx, 0n), t0)), fx)
          : null
      )
      : null
  );
}

/** True when every variable edge argument has its target parameter's type (immediates are not checked). */
export function xaAirOptLoopArgTypesP(args: unknown, ps: unknown, fx: unknown): unknown {
  if (((args === null) || (ps === null))) {
    return true;
  } else if ((al_truthy(xaAirOptLicmVarP(head(args))) &&
    (!(al_equal(xaAirOptLicmTypeOf(nth(1n, head(args)), al_vec_ref(fx, 2n)), nth(1n, head(ps))))))) {
    return null;
  } else {
    return xaAirOptLoopArgTypesP(tail(args), tail(ps), fx);
  }
}

/** True when the value-table entry `e` of a used value defines it before position `i` of block `b` or in a dominator. */
export function xaAirOptLoopDomUseP(e: unknown, b: unknown, i: bigint, fx: unknown): unknown {
  return (
    pairp(e)
      ? (
        numberp(nth(3n, e))
          ? (
            numberp(nth(4n, e))
              ? ((nth(3n, e) === b) ? al_bool((nth(4n, e) < i)) : xaAirVDomP(nth(3n, e), b, al_vec_ref(fx, 5n)))
              : null
          )
          : null
      )
      : null
  );
}

/** True when every instruction and the terminator of reachable block `b` read only dominating values. */
export function xaAirOptLoopDomInstsP(insts: unknown, i: bigint, n: bigint, b: unknown, fx: unknown): unknown {
  if ((i >= n)) {
    return true;
  } else {
    return (
      al_truthy(xaAirOptLoopDomOpsP(xaAirInstArgs(al_vec_ref(insts, i)), b, i, fx))
        ? xaAirOptLoopDomInstsP(insts, al_wrap((i + 1n)), n, b, fx)
        : null
    );
  }
}

/** SSA safety net over the reachable blocks `rpo` of a rewritten function: every use is dominated by its definition. */
export function xaAirOptLoopSsaOkP(rpo: unknown, fx: unknown): unknown {
  if ((rpo === null)) {
    return true;
  } else {
    const blk = al_vec_ref(al_vec_ref(fx, 0n), head(rpo));
    const insts = xaAirBlkInsts(blk);
    const n = al_len(insts);
    const term = xaAirBlkTerm(blk);
    return (
      al_truthy(xaAirOptLoopDomInstsP(insts, 0n, n, head(rpo), fx))
        ? (
          al_truthy(xaAirOptLoopDomOpsP(((term === null) ? null : xaAirTermArgs(term)), head(rpo), n, fx))
            ? xaAirOptLoopSsaOkP(tail(rpo), fx)
            : null
        )
        : null
    );
  }
}

/** True when a rewritten function keeps SSA dominance on its reachable blocks (checked before it is accepted). */
export function xaAirOptLoopFnOkP(fn: unknown): unknown {
  const blocks = xaAirFnBlocks(fn);
  const blkidx = xaAirFnBlkidx(fn);
  const pri = xaAirOptBlksPri(blocks, blkidx);
  const fx = [blocks, blkidx, xaAirFnValtbl(fn), nth(0n, pri), nth(1n, pri), nth(2n, pri), null, null];
  return xaAirOptLoopSsaOkP(nth(1n, pri), fx);
}

/** Applies transformation `kind` ('bce, 'lsr or 'unroll) to a canonical loop: (new-fn . header-names) or nil. */
export function xaAirOptLoopApply(kind: unknown, fn: unknown, fx: unknown, lp: unknown, iv: unknown): unknown {
  if (al_eq(kind, sym("bce"))) {
    return xaAirOptLoopBce(fn, fx, lp, iv);
  } else if (al_eq(kind, sym("lsr"))) {
    return xaAirOptLoopLsr(fn, fx, lp, iv);
  } else {
    return xaAirOptLoopUnroll(fn, fx, lp, iv);
  }
}

/** Marks `kind` done for every header name. */
export function xaAirOptLoopMark(kind: unknown, names: unknown, done: unknown): unknown {
  if ((names === null)) {
    return done;
  } else {
    return xaAirOptLoopMark(kind, tail(names), mapPut(done, (al_str(kind) + (":" + head(names))), true));
  }
}

/** Gives an entry-block loop header a fresh empty preheader so the header has a unique outside predecessor. */
export function xaAirOptLoopCanonEntry(fn: unknown, fx: unknown): unknown {
  const blks = xaAirOptLicmVecToList(al_vec_ref(fx, 0n), al_wrap((al_len(al_vec_ref(fx, 0n)) - 1n)), null);
  return xaAirOptRebuildFn(
    fn,
    xaAirListToVec(xaAirOptLicmEntryPre(blks, null, al_vec_ref(fx, 1n), al_vec_ref(fx, 2n)))
  );
}

/**
 * Function `fn` with a fresh block O passing its parameters (copies of header h's, facts kept) on to h, entered instead
 * of h by the predecessors `ps`: the outside ones and all latches but one (that latch alone then closes an inner loop
 * nested in O's, as LLVM's loop-simplify separates nested loops), or every latch (O then is the only latch).
 */
export function xaAirOptLoopFwd(fn: unknown, fx: unknown, h: bigint, ps: unknown): unknown {
  const blocks = al_vec_ref(fx, 0n);
  const hb = al_vec_ref(blocks, h);
  const on = xaAirOptLoopFreshBlk(xaAirBlkName(hb), "_lo", 0n, al_vec_ref(fx, 1n), new Map());
  const r = xaAirOptLoopNameVals(xaAirBlkParams(hb), fx, new Map(), mapPut(new Map(), on, true));
  const ops = xaAirOptLoopRenParams(xaAirBlkParams(hb), head(r), null);
  const ob = xaAirMkBlk(
    -1n,
    on,
    ops,
    xaAirListToVec(null),
    xaAirOptLoopJump([sym("blk-ref"), xaAirBlkName(hb), xaAirOptLoopParamVars(ops, null)]),
    null
  );
  return xaAirOptRebuildFn(
    fn,
    xaAirListToVec(xaAirOptLoopBlkList(blocks, 0n, al_len(blocks), xaAirOptLoopFwdRm(ps, blocks, mapPut(new Map(), xaAirBlkName(hb), on), new Map()), [ob], null))
  );
}

/** Replacement map retargeting, through `bm`, the edges of every block of `ps`. */
export function xaAirOptLoopFwdRm(ps: unknown, blocks: unknown, bm: unknown, rm: unknown): unknown {
  if ((ps === null)) {
    return rm;
  } else {
    return xaAirOptLoopFwdRm(tail(ps), blocks, bm, mapPut(rm, head(ps), xaAirOptLoopRetarget(al_vec_ref(blocks, head(ps)), bm, null, null)));
  }
}

/** True when block `tgt` is reachable from worklist `wl` without passing through blocks `s1` or `s2`. */
export function xaAirOptLoopReachesP(wl: unknown, tgt: bigint, s1: bigint, s2: bigint, fx: unknown, seen: unknown): unknown {
  if ((wl === null)) {
    return null;
  } else {
    const b = head(wl);
    if ((!numberp(b))) {
      return xaAirOptLoopReachesP(tail(wl), tgt, s1, s2, fx, seen);
    } else if ((b === tgt)) {
      return true;
    } else if (((b === s1) || (b === s2) || seen.has(b))) {
      return xaAirOptLoopReachesP(tail(wl), tgt, s1, s2, fx, seen);
    } else {
      return xaAirOptLoopReachesP(xaAirOptLoopRefIds(xaAirOptLoopBlkRefs(al_vec_ref(al_vec_ref(fx, 0n), b)), al_vec_ref(fx, 1n), tail(wl)), tgt, s1, s2, fx, mapPut(seen, b, true));
    }
  }
}

/**
 * BCE of a loop of header `h` with the latches `ls`, rebuilt by xa-air-opt-loop-fwd: first with every latch merged
 * (the paths of one loop body), then (two latches) with each latch in turn, largest natural loop first, closing an
 * inner loop whose guard exit reaches the separated outer latch: (new-fn . header-names) or nil. `cs` lists
 * `(preds . outer-latch)` candidates; an inner loop needs at least `mn` (4) checks to pay for its per-outer-trip guard.
 */
export function xaAirOptLoopSepBce(cs: unknown, fn: unknown, fx: unknown, h: bigint, mn: bigint): unknown {
  if ((cs === null)) {
    return null;
  } else {
    const cand = head(cs);
    const f1 = xaAirOptLoopFwd(fn, fx, h, head(cand));
    const fx1 = xaAirOptLoopFcx(f1);
    const lp = ((fx1 === null) ? null : xaAirOptLoopRecN(h, fx1, 128n));
    const iv = (((!(lp === null)) && numberp(al_vec_ref(lp, 4n))) ? xaAirOptLoopIvX(lp, fx1, 2n) : null);
    const ok = (
      (!(iv === null))
        ? (
          (tail(cand) === null)
            ? true
            : xaAirOptLoopReachesP([((al_vec_ref(fx1, 1n)).get(nth(1n, al_vec_ref(iv, 7n))) ?? null)], tail(cand), h, al_vec_ref(lp, 4n), fx1, new Map())
        )
        : null
    );
    const r = ((!al_truthy(ok)) ? null : xaAirOptLoopBceN(f1, fx1, lp, iv, mn));
    if ((r === null)) {
      return xaAirOptLoopSepBce(tail(cs), fn, fx, h, 4n);
    } else {
      return r;
    }
  }
}

/**
 * Candidate `(preds . outer-latch)` entries of xa-air-opt-loop-sep-bce for header `h` with latches `ls`: all latches
 * merged (`outer-latch` nil), then, for two latches only, each by decreasing natural-loop size with every other pred.
 */
export function xaAirOptLoopSepSets(ls: unknown, fx: unknown, h: bigint): unknown {
  return cons(
    cons(ls, null),
    (
      pairp(tail(tail(ls)))
        ? null
        : (() => {
          const ord = xaAirOptLoopBySize(ls, fx, h, null);
          const ps = ((al_vec_ref(fx, 3n)).get(h) ?? null);
          return [
            cons(xaAirOptLicmOutsidePreds(ps, mapPut(new Map(), nth(0n, ord), true), null), nth(1n, ord)),
            cons(xaAirOptLicmOutsidePreds(ps, mapPut(new Map(), nth(1n, ord), true), null), nth(0n, ord))
          ];
        })()
    )
  );
}

/** Latches `ls` of header `h` by decreasing natural-loop size, inserted as (latch size) into `acc`. */
export function xaAirOptLoopBySize(ls: unknown, fx: unknown, h: bigint, acc: unknown): unknown {
  if ((ls === null)) {
    return xaAirOptLoopCkBids(acc, null);
  } else {
    const sz = xaAirOptLoopNinsts(mapKeys(xaAirOptLicmBodyWl([head(ls)], mapPut(new Map(), h, true), al_vec_ref(fx, 3n), al_vec_ref(fx, 7n))), al_vec_ref(fx, 0n), 0n);
    return xaAirOptLoopBySize(tail(ls), fx, h, xaAirOptLoopInsDesc([head(ls), sz], acc, null));
  }
}

/** List `ps` of (latch size) with `x` inserted before the first entry of a smaller size. */
export function xaAirOptLoopInsDesc(x: unknown, ps: unknown, acc: unknown): unknown {
  if (((ps === null) || (nth(1n, x) > nth(1n, head(ps))))) {
    return xaRevPrepend(acc, cons(x, ps));
  } else {
    return xaAirOptLoopInsDesc(x, tail(ps), cons(head(ps), acc));
  }
}

/**
 * Tries `kind` on the headers `hdrs` (inner loops first): returns (fn done real-p), or nil when no header is left.
 * BCE takes loops of up to 128 blocks and guards down the header's spine, and 'mbce only multi-latch loops (2 to 4
 * latches, xa-air-opt-loop-sep-bce); strength reduction takes the mode-1 guards, unrolling only the mode-0 ones.
 */
export function xaAirOptLoopTry(kind: unknown, hdrs: unknown, fn: unknown, fx: unknown, done: unknown): unknown {
  if ((hdrs === null)) {
    return null;
  } else {
    const h = head(hdrs);
    const key = (al_str(kind) + (":" + xaAirBlkName(al_vec_ref(al_vec_ref(fx, 0n), h))));
    const bce = (al_eq(kind, sym("bce")) || al_eq(kind, sym("mbce")));
    const ls = ((al_vec_ref(fx, 6n)).get(h) ?? null);
    const lp = (done.has(key) ? null : xaAirOptLoopRecN(h, fx, (al_truthy(bce) ? 128n : 24n)));
    const iv = (
      (lp === null)
        ? null
        : xaAirOptLoopIvX(lp, fx, (al_truthy(bce) ? 2n : (al_eq(kind, sym("lsr")) ? 1n : 0n)))
    );
    if (done.has(key)) {
      return xaAirOptLoopTry(kind, tail(hdrs), fn, fx, done);
    } else if ((al_eq(kind, sym("mbce")) && (lp === null) && pairp(tail(ls)) && (xaListLen(ls) <= 4n))) {
      if ((h === 0n)) {
        return [xaAirOptLoopCanonEntry(fn, fx), done, null];
      } else {
        return xaAirOptLoopTook(kind, xaAirOptLoopSepBce(xaAirOptLoopSepSets(ls, fx, h), fn, fx, h, 1n), hdrs, fn, fx, done, key);
      }
    } else if (((iv === null) || al_eq(kind, sym("mbce")))) {
      return xaAirOptLoopTry(kind, tail(hdrs), fn, fx, mapPut(done, key, true));
    } else if (al_eq(al_vec_ref(lp, 4n), sym("entry"))) {
      return [xaAirOptLoopCanonEntry(fn, fx), done, null];
    } else {
      return xaAirOptLoopTook(kind, xaAirOptLoopApply(kind, fn, fx, lp, iv), hdrs, fn, fx, done, key);
    }
  }
}

/**
 * Outcome of xa-air-opt-loop-try for the rewrite `r` (or nil) of loop `key`: (fn done t) when it keeps SSA dominance
 * (xa-air-opt-loop-fn-ok-p), else the search goes on past the loop.
 */
export function xaAirOptLoopTook(kind: unknown, r: unknown, hdrs: unknown, fn: unknown, fx: unknown, done: unknown, key: unknown): unknown {
  if (((r === null) || (!al_truthy(xaAirOptLoopFnOkP(head(r)))))) {
    return xaAirOptLoopTry(kind, tail(hdrs), fn, fx, mapPut(done, key, true));
  } else {
    return [head(r), xaAirOptLoopMark(kind, tail(r), mapPut(done, key, true)), true];
  }
}

/** Runs `kind` until no loop is left, the budget is spent or the function has grown past 600 blocks: (fn done count). */
export function xaAirOptLoopPhase(kind: unknown, fn: unknown, done: unknown, cnt: bigint, left: bigint): unknown {
  const r = xaAirOptLoopPhaseC(kind, fn, done, cnt, left, null);
  return [nth(0n, r), nth(1n, r), nth(2n, r)];
}

/**
 * Function context of `fn` (xa-air-opt-loop-fcx), reusing `cache` `(fn0 . fx0)` when `fn` is still the very function
 * `fx0` was built for: a phase that rewrites nothing hands its context on, so a loop-carrying function whose loops no
 * phase transforms builds its CFG, RPO and dominator tables once instead of once per phase.
 */
export function xaAirOptLoopFcxC(fn: unknown, cache: unknown): unknown {
  if ((pairp(cache) && al_eq(head(cache), fn))) {
    return tail(cache);
  } else {
    return xaAirOptLoopFcx(fn);
  }
}

/**
 * xa-air-opt-loop-phase threading the context cache `cache` (or nil): (fn done count cache), the returned cache
 * holding the context of the returned function when one was built for it.
 */
export function xaAirOptLoopPhaseC(kind: unknown, fn: unknown, done: unknown, cnt: bigint, left: bigint, cache: unknown): unknown {
  const fx = (((left <= 0n) || (al_len(xaAirFnBlocks(fn)) > 600n)) ? null : xaAirOptLoopFcxC(fn, cache));
  if ((fx === null)) {
    return [fn, done, cnt, ((pairp(cache) && al_eq(head(cache), fn)) ? cache : null)];
  } else {
    const r = xaAirOptLoopTry(kind, xaAirOptLicmHeaders(al_vec_ref(fx, 4n), al_vec_ref(fx, 6n), null), fn, fx, done);
    if ((r === null)) {
      return [fn, done, cnt, cons(fn, fx)];
    } else {
      return xaAirOptLoopPhaseC(kind, nth(0n, r), nth(1n, r), (al_truthy(nth(2n, r)) ? al_wrap((cnt + 1n)) : cnt), al_wrap((left - 1n)), null);
    }
  }
}

/**
 * Runs nested fact propagation, BCE, 128-bit SIMD vectorization (skipped for functions marked `no-loop-vec`; every
 * target, wasm32 SIMD128 included, lowers the vector ops), multi-latch BCE (only when vectorization, whose two-latch trace and SLP forms
 * serve those loops better, rewrote nothing), strength-reduction and unrolling phases: returns (fn count). Phases share
 * one function context while none of them rewrites the function (xa-air-opt-loop-fcx-c).
 */
export function xaAirOptLoopPhases(fn: unknown): unknown {
  const fx0 = xaAirOptLoopFcx(fn);
  const f0 = ((fx0 === null) ? fn : xaAirOptLoopPropFactsFx(fn, fx0));
  const p1 = xaAirOptLoopPhaseC(sym("bce"), f0, new Map(), 0n, 6n, (al_eq(f0, fn) ? cons(fn, fx0) : null));
  const f1a = ((nth(2n, p1) > 0n) ? xaAirOptLFnCore(nth(0n, p1)) : nth(0n, p1));
  const f1b = ((nth(2n, p1) > 0n) ? xaWordLBceSarFn(f1a) : f1a);
  const f1 = (al_eq(f1b, f1a) ? f1a : xaAirOptLFnCore(f1b));
  const noVec = al_or(
    xaAirOptLicmTagP(xaAirFnAttrs(f1), "no-loop-vec"),
    () => xaAirOptLicmTagP(xaAirFnAttrs(f1), "opt-size")
  );
  const pv = (
    al_truthy(noVec)
      ? [f1, nth(1n, p1), nth(2n, p1)]
      : xaAirOptLoopVecPhaseAll(f1, nth(1n, p1), nth(2n, p1), 4n)
  );
  const vd = al_bool((nth(2n, pv) > nth(2n, p1)));
  const f2 = (al_truthy(vd) ? xaAirOptLFnCore(nth(0n, pv)) : nth(0n, pv));
  const pm = (
    al_truthy(vd)
      ? [f2, nth(1n, pv), nth(2n, pv), null]
      : xaAirOptLoopPhaseC(sym("mbce"), f2, nth(1n, pv), nth(2n, pv), 6n, nth(3n, p1))
  );
  const f3 = ((nth(2n, pm) > nth(2n, pv)) ? xaAirOptLFnCore(nth(0n, pm)) : nth(0n, pm));
  const p2 = xaAirOptLoopPhaseC(sym("lsr"), f3, nth(1n, pm), nth(2n, pm), 6n, nth(3n, pm));
  const p3 = xaAirOptLoopPhaseC(sym("unroll"), nth(0n, p2), nth(1n, p2), nth(2n, p2), 6n, nth(3n, p2));
  return [nth(0n, p3), nth(2n, p3)];
}

/**
 * Public AIR-L loop pass: loop BCE versioning, IV strength reduction and selective unrolling on `loop-opt`
 * functions, followed by the AIR-L core cleanup and LICM. Returns the input function unchanged when nothing applies.
 */
export function xaAirOptLoopFn(fn: unknown): unknown {
  const blocks = xaAirFnBlocks(fn);
  const nb = (vecp(blocks) ? al_len(blocks) : 0n);
  const blkidx = xaAirFnBlkidx(fn);
  if (((nb <= 1n) || (nb > 400n) || (blkidx === null))) {
    return fn;
  } else if ((!al_truthy(xaAirOptLoopEnabledP(fn)))) {
    return fn;
  } else if ((!(al_truthy(xaAirOptLicmHasRetreatP(blocks, 0n, nb, blkidx))))) {
    return fn;
  } else if (al_truthy(xaAirOptHasHandlerP(blocks, 0n, nb))) {
    return fn;
  } else if (al_truthy(xaAirOptRpoHasHcaseP(xaAirOptLicmIota(0n, nb, null), blocks))) {
    return fn;
  } else {
    const r = xaAirOptLoopPhases(fn);
    if ((nth(1n, r) === 0n)) {
      return fn;
    } else {
      return xaWordLoopPostOpt(nth(0n, r));
    }
  }
}

/** Applies xa-air-opt-loop-fn to every function of an AIR-L module record. */
export function xaAirOptLoopMod(lmod: unknown): unknown {
  return xaAirMkMod(
    xaAirModName(lmod),
    xaAirModData(lmod),
    xaAirOptLoopFns(xaAirModFuncs(lmod), null),
    xaAirModAttrs(lmod)
  );
}

/** Tail-recursive function-list loop backing xa-air-opt-loop-mod. */
export function xaAirOptLoopFns(fns: unknown, acc: unknown): unknown {
  if ((fns === null)) {
    return reverse(acc);
  } else {
    return xaAirOptLoopFns(tail(fns), cons(xaAirOptLoopFn(head(fns)), acc));
  }
}

/**
 * Loop BCE fixtures: a tagged-IV vector loop (versioned), a loop-varying vector (kept), a long exit continuation
 * reading header values (exit repair), and a shared exit path (cloned with the header's dominator subtree).
 */
export function xaAirOptLoopStBceSrc(): unknown {
  return ("  (func lp_bce ((v val ((kind i64-vec))) (i val (fix)) (n val (fix)) (acc val (fix))) -> (val)\n" + "    (attrs (effects read trap div noreturn) loop-opt)\n" + "    (block entry ((v val ((kind i64-vec))) (i val (fix)) (n val (fix)) (acc val (fix))) (jump (hdr i acc)))\n" + "    (block hdr ((bi val (fix)) (ba val (fix))) (attrs loop-header) (= (x i64) (l.val.bits bi))\n" + "      (= (lim i64) (l.val.bits n)) (= (c b1) (l.lt x lim)) (br c body done)) (block body ()\n" + "      (= (x8 i64) (l.add x (i 8))) (= (nx val) (l.fix.word x8) (attr tag0 t)) (= (ix i64) (l.sar x (i 3)))\n" + "      (= (ln i64) (l.load (type i64) v (i 3))) (= (ok b1) (l.ult ix ln)) (br ok rd oob)) (block rd ()\n" + "      (= (w i64) (l.loadx (type i64) v ix (i 8) (i 11))) (= (ws i64) (l.shl w (i 3)))\n" + "      (= (ab i64) (l.val.bits ba)) (= (s i64) (l.add ab ws)) (= (na val) (l.fix.word s) (attr tag0 t))\n" + "      (jump (hdr nx na))) (block oob () (attrs cold) (trap (sym bounds))) (block done () (ret ba)))\n" + "  (func lp_var ((v val ((kind i64-vec))) (w val ((kind i64-vec))) (n i64)) -> (i64)\n" + "    (attrs (effects read trap div noreturn) loop-opt)\n" + "    (block entry ((v val ((kind i64-vec))) (w val ((kind i64-vec))) (n i64)) (jump (hdr (i 0) (i 0) v)))\n" + "    (block hdr ((i i64) (acc i64) (cv val ((kind i64-vec)))) (attrs loop-header) (= (c b1) (l.lt i n))\n" + "      (br c body done)) (block body () (= (ln i64) (l.load (type i64) cv (i 3))) (= (ok b1) (l.ult i ln))\n" + "      (br ok rd oob)) (block rd () (= (e i64) (l.loadx (type i64) cv i (i 8) (i 11)))\n" + "      (= (a2 i64) (l.add acc e)) (= (i2 i64) (l.add i (i 1))) (jump (hdr i2 a2 w))) (block oob () (attrs cold)\n" + "      (trap (sym bounds))) (block done () (ret acc)))\n" + "  (func lp_exit ((v val ((kind i64-vec))) (n i64)) -> (i64) (attrs (effects read trap div noreturn) loop-opt)\n" + "    (block entry ((v val ((kind i64-vec))) (n i64)) (jump (hdr (i 0) (i 0))))\n" + "    (block hdr ((i i64) (acc i64)) (attrs loop-header) (= (c b1) (l.lt i n)) (br c body done)) (block body ()\n" + "      (= (ln i64) (l.load (type i64) v (i 3))) (= (ok b1) (l.ult i ln)) (br ok rd oob)) (block rd ()\n" + "      (= (e i64) (l.loadx (type i64) v i (i 8) (i 11))) (= (a2 i64) (l.add acc e))\n" + "      (= (i2 i64) (l.add i (i 1))) (jump (hdr i2 a2))) (block oob () (attrs cold) (trap (sym bounds)))\n" + "    (block done () (= (r i64) (l.add acc i)) (jump (lc0 r)))\n" + xaAirOptLoopStChain(0n, 44n, "") + "    (block fin ((r2 i64)) (ret r2))) (func lp_pass ((v val ((kind i64-vec))) (n i64)) -> (i64)\n" + "    (attrs (effects read trap div noreturn) loop-opt) (block entry ((v val ((kind i64-vec))) (n i64))\n" + "      (jump (hdr (i 0) (i 0)))) (block hdr ((i i64) (acc i64)) (attrs loop-header) (= (c b1) (l.lt i n))\n" + "      (br c body done)) (block body () (= (ln i64) (l.load (type i64) v (i 3))) (= (ok b1) (l.ult i ln))\n" + "      (br ok rd oob)) (block rd () (= (e i64) (l.loadx (type i64) v i (i 8) (i 11))) (= (z b1) (l.eq e (i 0)))\n" + "      (br z pass cont)) (block pass () (jump done)) (block cont () (= (a2 i64) (l.add acc e))\n" + "      (= (i2 i64) (l.add i (i 1))) (jump (hdr i2 a2))) (block oob () (attrs cold) (trap (sym bounds)))\n" + "    (block done ()\n" + "      (ret acc)))\n");
}

/**
 * A chain of `n` pass-through blocks `lc<k>` forwarding one `i64` to `fin`, so the exit continuation of `lp_exit` is
 * too large to clone and the exit-parameter repair runs instead.
 */
export function xaAirOptLoopStChain(k: bigint, n: bigint, acc: unknown): unknown {
  if ((k >= n)) {
    return acc;
  } else {
    const nxt = ((al_wrap((k + 1n)) === n) ? "fin" : ("lc" + numberToString(al_wrap((k + 1n)))));
    return xaAirOptLoopStChain(al_wrap((k + 1n)), n, (acc + ("    (block lc" + (numberToString(k) + (" ((x" + (numberToString(k) + (" i64))\n      (jump (" + (nxt + (" x" + (numberToString(k) + ")))\n"))))))))));
  }
}

/**
 * Strength-reduction and unrolling fixtures: `i * 24` beside a store (reduced, not unrolled), the variant `i * i`
 * beside a store (kept), a tiny pure loop (unrolled 4x), and a zero-step loop (untouched).
 */
export function xaAirOptLoopStSrSrc(): unknown {
  return ("  (func lp_lsr ((p ptr) (n i64)) -> (i64) (attrs (effects read write trap div noreturn) loop-opt)\n" + "    (block entry ((p ptr) (n i64)) (jump (hdr (i 0) (i 0))))\n" + "    (block hdr ((i i64) (acc i64)) (attrs loop-header) (= (c b1) (l.lt i n)) (br c body done)) (block body ()\n" + "      (= (tm i64) (l.mul i (i 24))) (= (a2 i64) (l.add acc tm)) (l.store (type i64) p (i 0) a2)\n" + "      (= (i2 i64) (l.add i (i 1))) (jump (hdr i2 a2))) (block done () (ret acc)))\n" + "  (func lp_sqr ((p ptr) (n i64)) -> (i64) (attrs (effects read write trap div noreturn) loop-opt)\n" + "    (block entry ((p ptr) (n i64)) (jump (hdr (i 0) (i 0))))\n" + "    (block hdr ((i i64) (acc i64)) (attrs loop-header) (= (c b1) (l.lt i n)) (br c body done)) (block body ()\n" + "      (= (tm i64) (l.mul i i)) (= (a2 i64) (l.add acc tm)) (l.store (type i64) p (i 0) a2)\n" + "      (= (i2 i64) (l.add i (i 1))) (jump (hdr i2 a2))) (block done () (ret acc)))\n" + "  (func lp_unroll ((n i64)) -> (i64) (attrs (effects div) loop-opt) (block entry ((n i64))\n" + "      (jump (hdr (i 0) (i 0)))) (block hdr ((i i64) (acc i64)) (attrs loop-header) (= (c b1) (l.lt i n))\n" + "      (br c body done)) (block body () (= (sq i64) (l.mul i i)) (= (a2 i64) (l.add acc sq))\n" + "      (= (i2 i64) (l.add i (i 1))) (jump (hdr i2 a2))) (block done () (ret acc)))\n" + "  (func lp_step0 ((n i64)) -> (i64) (attrs (effects div) loop-opt) (block entry ((n i64))\n" + "      (jump (hdr (i 0) (i 0)))) (block hdr ((i i64) (acc i64)) (attrs loop-header) (= (c b1) (l.lt i n))\n" + "      (br c body done)) (block body () (= (sq i64) (l.mul i i)) (= (a2 i64) (l.add acc sq))\n" + "      (= (i2 i64) (l.add i (i 0))) (jump (hdr i2 a2))) (block done ()\n" + "      (ret acc)))\n");
}

/**
 * Writable-versioning fixtures (inverted `l.ge` guards): an f64 fill through an inline setter site on a
 * loop-carried vector (versioned, its sandbox, ownership and bounds checks forced in the fast clone), the same fill
 * with an allocation in the body (bounds versioned, ownership checks kept), the fill over constant bounds 0..100 with
 * a loop-invariant `l.fadd` (the short-trip test folds, so LICM hoists the invariant into the dispatch's second block,
 * which ACR revocation must keep), and an i64 IV read loop with `j + 2` and `m - i` indices (both checks versioned).
 */
export function xaAirOptLoopStWfSrc(): unknown {
  return (xaAirOptLoopStFill("lp_wf", "(v val ((kind f64-vec))) (i val (fix)) (n val (fix))", "(jump (hdr v i))", "(= (lim i64) (l.val.bits n))", "lim", "(= (fv f64) (l.cvt.f64.i64 ix))", "") + xaAirOptLoopStFill("lp_wfa", "(v val ((kind f64-vec))) (i val (fix)) (n val (fix))", "(jump (hdr v i))", "(= (lim i64) (l.val.bits n))", "lim", "(= (fv f64) (l.cvt.f64.i64 ix))", "(= (junk ptr) (l.alloc (i 16) (i 4312))) (l.store (type f64) junk (i 8) fv) (= (jv val) (l.tag junk (i 5)))") + xaAirOptLoopStFill("lp_const", "(v val ((kind f64-vec))) (scale f64)", "(= (z val) (l.fix.word (i 0)) (attr tag0 t)) (jump (hdr v z))", "", "(i 100)", "(= (fv0 f64) (l.cvt.f64.i64 ix)) (= (fv1 f64) (l.fadd scale (f 1.25))) (= (fv f64) (l.fmul fv0 fv1))", "") + xaAirOptLoopStScaledSrc() + xaAirOptLoopStR4Src() + "  (func lp_off ((v val ((kind i64-vec))) (m i64) (n i64)) -> (i64)\n" + "    (attrs (effects read trap div noreturn) loop-opt) (block entry ((v val ((kind i64-vec))) (m i64) (n i64))\n" + "      (jump (hdr (i 0) (i 0)))) (block hdr ((i i64) (acc i64)) (attrs loop-header) (= (c b1) (l.ge i n))\n" + "      (br c done body)) (block body () (= (j i64) (l.add i (i 2))) (= (ln i64) (l.load (type i64) v (i 3)))\n" + "      (= (ok b1) (l.ult j ln)) (br ok rd oob)) (block rd () (= (e i64) (l.loadx (type i64) v j (i 8) (i 11)))\n" + "      (= (k i64) (l.sub m i)) (= (ok2 b1) (l.ult k ln)) (br ok2 rd2 oob)) (block rd2 ()\n" + "      (= (e2 i64) (l.loadx (type i64) v k (i 8) (i 11))) (= (a2 i64) (l.add acc e)) (= (a3 i64) (l.add a2 e2))\n" + "      (= (i2 i64) (l.add i (i 1))) (jump (hdr i2 a3))) (block oob () (attrs cold) (trap (sym bounds)))\n" + "    (block done () (ret acc))) (func lp_big ((p ptr) (n i64)) -> (i64)\n" + "    (attrs (effects read write trap div noreturn) loop-opt) (block entry ((p ptr) (n i64))\n" + "      (jump (hdr (i 0) (i 0)))) (block hdr ((i i64) (acc i64)) (attrs loop-header) (= (c b1) (l.lt i n))\n" + "      (br c body done)) (block body () (= (tm i64) (l.mul i (i -8116567392432202711)))\n" + "      (= (a2 i64) (l.add acc tm)) (l.store (type i64) p (i 0) a2) (= (i2 i64) (l.add i (i 1)))\n" + "      (jump (hdr i2 a2))) (block done ()\n" + "      (ret acc)))\n");
}

/**
 * f64 fill fixture `name` (xa-air-opt-loop-st-wf-src) through an inline setter site: parameters `ps`, entry text
 * `ent`, header limit operand `lim` defined by `ld`, value text `fv` defining `fv`, and extra in-place block text `st`.
 */
export function xaAirOptLoopStFill(name: unknown, ps: unknown, ent: unknown, ld: unknown, lim: unknown, fv: unknown, st: unknown): unknown {
  return ("  (func " + name + " (" + ps + ") -> (val)\n" + "    (attrs (effects read write alloc move hp trap div) loop-opt)\n" + "    (block entry (" + ps + ")\n      " + ent + ")\n" + "    (block hdr ((out val ((kind f64-vec))) (bi val (fix))) (attrs loop-header)\n" + "      (= (x i64) (l.val.bits bi)) " + ld + "\n" + "      (= (c b1) (l.ge x " + lim + "))\n" + "      (br c done body))\n" + "    (block body ()\n" + "      (= (ix i64) (l.sar x (i 3))) " + fv + "\n" + "      (= (sb i64) (l.tc.load (type i64) (sym sandbox)))\n" + "      (= (sok b1) (l.ne sb (i 2)))\n" + "      (br sok probe slow))\n" + "    (block probe ()\n" + "      (= (vw i64) (l.val.bits out))\n" + "      (= (ob i64) (l.sub vw (i 5)))\n" + "      (= (own i64) (call.rt (sym rt_w1d_vec_writable) ob))\n" + "      (= (wok b1) (l.ne own (i 0)))\n" + "      (br wok bnd slow))\n" + "    (block bnd ()\n" + "      (= (ln i64) (l.load (type i64) out (i 3)))\n" + "      (= (inb b1) (l.ult ix ln))\n" + "      (br inb st slow))\n" + "    (block st ()\n      " + st + "\n" + "      (l.storex (type f64) out ix (i 8) (i 11) fv)\n" + "      (jump (join out)))\n" + "    (block slow () (attrs cold)\n" + "      (= (bx ptr) (l.alloc (i 16) (i 4312)))\n" + "      (l.store (type f64) bx (i 8) fv)\n" + "      (= (bv val) (l.tag bx (i 5)))\n" + "      (= (r val) (call.rt (sym rt_fbip_f64_vec_set) out bi bv))\n" + "      (jump (join r)))\n" + "    (block join ((o2 val))\n" + "      (= (x8 i64) (l.add x (i 8)))\n" + "      (= (nx val) (l.fix.word x8) (attr tag0 t))\n" + "      (jump (hdr o2 nx)))\n" + "    (block done ()\n" + "      (ret out)))\n");
}

/** A read checked on its raw tagged index against the length shifted left by 3, as packed reads lower: still versioned. */
export function xaAirOptLoopStScaledSrc(): unknown {
  return ("  (func lp_scaled ((v val ((kind f64-vec))) (n val (fix))) -> (f64)\n" + "    (attrs (effects read trap div noreturn) loop-opt) (block entry ((v val ((kind f64-vec))) (n val (fix)))\n" + "      (= (z val) (l.fix.word (i 0)) (attr tag0 t)) (jump (hdr z (f 0.0))))\n" + "    (block hdr ((bi val (fix)) (acc f64)) (attrs loop-header) (= (x i64) (l.val.bits bi))\n" + "      (= (lim i64) (l.val.bits n)) (= (c b1) (l.ge x lim)) (br c done body)) (block body ()\n" + "      (= (ln i64) (l.load (type i64) v (i 3))) (= (ln8 i64) (l.shl ln (i 3))) (= (ok b1) (l.ult x ln8))\n" + "      (br ok rd oob)) (block rd () (= (e f64) (l.loadx (type f64) v x (i 1) (i 11)))\n" + "      (= (a2 f64) (l.fadd acc e)) (= (x8 i64) (l.add x (i 8))) (= (nx val) (l.fix.word x8) (attr tag0 t))\n" + "      (jump (hdr nx a2))) (block oob () (attrs cold) (trap (sym bounds))) (block done ()\n" + "      (ret acc)))\n");
}

/**
 * Guard-form fixtures: a two-latch radix-4-style loop (separated inner loop, IV guard below an invariant spine exit,
 * nested invariant offsets `b + j + q`, invariant stride `3 * j * s`), an `l.eq` guard with an invariant index, and an
 * inclusive offset guard `i + 2 <= n` over two coalesced reads: all versioned.
 */
export function xaAirOptLoopStR4Src(): unknown {
  return ("  (func lp_r4 ((v val ((kind i64-vec))) (w val ((kind i64-vec))) (n i64) (q i64) (s i64)) -> (i64)\n" + "    (attrs (effects read trap div noreturn) loop-opt)\n" + "    (block entry ((v val ((kind i64-vec))) (w val ((kind i64-vec))) (n i64) (q i64) (s i64))\n" + "      (jump (hdr (i 0) (i 0) (i 0))))\n" + "    (block hdr ((b i64) (j i64) (acc i64)) (attrs loop-header) (= (c0 b1) (l.ge b n)) (br c0 done sp))\n" + "    (block sp () (= (c1 b1) (l.lt j q)) (br c1 body nxt))\n" + "    (block body () (= (i0 i64) (l.add b j)) (= (i1 i64) (l.add i0 q)) (= (i2 i64) (l.add i1 q))\n" + "      (= (ln i64) (l.load (type i64) v (i 3))) (= (ok0 b1) (l.ult i0 ln)) (br ok0 r0 oob))\n" + "    (block r0 () (= (e0 i64) (l.loadx (type i64) v i0 (i 8) (i 11))) (= (ok1 b1) (l.ult i1 ln)) (br ok1 r1 oob))\n" + "    (block r1 () (= (e1 i64) (l.loadx (type i64) v i1 (i 8) (i 11))) (= (ok2 b1) (l.ult i2 ln)) (br ok2 r2 oob))\n" + "    (block r2 () (= (e2 i64) (l.loadx (type i64) v i2 (i 8) (i 11))) (= (k i64) (l.mul j s))\n" + "      (= (k3 i64) (l.mul k (i 3))) (= (lw i64) (l.load (type i64) w (i 3))) (= (ok3 b1) (l.ult k3 lw)) (br ok3 r3 oob))\n" + "    (block r3 () (= (e3 i64) (l.loadx (type i64) w k3 (i 8) (i 11))) (= (a1 i64) (l.add acc e0))\n" + "      (= (a2 i64) (l.add a1 e1)) (= (a3 i64) (l.add a2 e2)) (= (a4 i64) (l.add a3 e3)) (= (j2 i64) (l.add j (i 1)))\n" + "      (jump (hdr b j2 a4)))\n" + "    (block nxt () (= (b2 i64) (l.add b q)) (jump (hdr b2 (i 0) acc)))\n" + "    (block oob () (attrs cold) (trap (sym bounds)))\n" + "    (block done () (ret acc)))\n" + xaAirOptLoopStG2("lp_eq", "(= (c b1) (l.eq i n)) (br c done body)", "m", "(= (i2 i64) (l.add i (i 1)))", "(i 0)") + xaAirOptLoopStG2("lp_inc", "(= (i2 i64) (l.add i (i 2))) (= (c b1) (l.le i2 n)) (br c body done)", "i", "", "(i 0)") + xaAirOptLoopStG2("lp_lmax", "(= (c b1) (l.le i (i 1152921504606846975))) (br c body done)", "i", "(= (i2 i64) (l.add i (i 1)))", "m") + xaAirOptLoopStG2("lp_lmin", "(= (i2 i64) (l.add i (i 1))) (= (c b1) (l.le i2 (i -1152921504606846976))) (br c body done)", "i", "", "m") + "  (func lp_tagent ((a val) (v val ((kind i64-vec))) (base i64) (n i64)) -> (i64)\n" + "    (attrs (effects read write alloc move hp trap div noreturn) loop-opt)\n" + "    (block entry ((a val) (v val ((kind i64-vec))) (base i64) (n i64)) (attrs loop-header)\n" + "      (= (ab i64) (l.val.bits a)) (= (at i64) (l.and ab (i 7))) (= (isfix b1) (l.eq at (i 0)))\n" + "      (br isfix (entry a v base n) (hdr (i 0) (i 0))))\n" + "    (block hdr ((i i64) (acc i64)) (attrs loop-header) (= (c b1) (l.lt i n)) (br c body done))\n" + "    (block body () (= (bits i64) (l.val.bits a)) (= (off i64) (l.sub bits base)) (= (idx i64) (l.add i off))\n" + "      (= (ln i64) (l.load (type i64) v (i 3))) (= (ok b1) (l.ult idx ln)) (br ok rd oob))\n" + "    (block rd () (= (e i64) (l.loadx (type i64) v idx (i 8) (i 11))) (= (junk ptr) (l.alloc (i 16) (i 4312)))\n" + "      (l.store (type i64) junk (i 8) e) (= (jv val) (l.tag junk (i 5)))\n" + "      (= (a2 i64) (l.add acc e)) (= (i2 i64) (l.add i (i 1))) (jump (hdr i2 a2)))\n" + "    (block oob () (attrs cold) (trap (sym bounds)))\n" + "    (block done () (ret acc)))\n");
}

/**
 * i64 read loop `name` of xa-air-opt-loop-st-r4-src from IV value `i0`: header text `hd`, reads at `ia` and `ia + 1`,
 * and the latch passing `i2` (defined by `nx` unless the header defines it).
 */
export function xaAirOptLoopStG2(name: unknown, hd: unknown, ia: unknown, nx: unknown, i0: unknown): unknown {
  return ("  (func " + name + " ((v val ((kind i64-vec))) (m i64) (n i64)) -> (i64)\n" + "    (attrs (effects read trap div noreturn) loop-opt)\n" + "    (block entry ((v val ((kind i64-vec))) (m i64) (n i64)) (jump (hdr " + i0 + " (i 0))))\n" + "    (block hdr ((i i64) (acc i64)) (attrs loop-header) " + hd + ")\n" + "    (block body () (= (ln i64) (l.load (type i64) v (i 3))) (= (ok b1) (l.ult " + ia + " ln)) (br ok rd oob))\n" + "    (block rd () (= (e i64) (l.loadx (type i64) v " + ia + " (i 8) (i 11))) (= (j i64) (l.add " + ia + " (i 1)))\n" + "      (= (ok2 b1) (l.ult j ln)) (br ok2 rd2 oob))\n" + "    (block rd2 () (= (e2 i64) (l.loadx (type i64) v j (i 8) (i 11))) (= (a2 i64) (l.add acc e))\n" + "      (= (a3 i64) (l.add a2 e2)) " + nx + " (jump (hdr i2 a3)))\n" + "    (block oob () (attrs cold) (trap (sym bounds)))\n" + "    (block done () (ret acc)))\n");
}

/** Number of instructions with opcode `op` in insts[i..n). */
export function xaAirOptLoopStNopInsts(insts: unknown, i: bigint, n: bigint, op: unknown, acc: bigint): unknown {
  if ((i >= n)) {
    return acc;
  } else if (al_equal(xaAirOptLicmOpstr(xaAirInstOp(al_vec_ref(insts, i))), op)) {
    return xaAirOptLoopStNopInsts(insts, al_wrap((i + 1n)), n, op, al_wrap((acc + 1n)));
  } else {
    return xaAirOptLoopStNopInsts(insts, al_wrap((i + 1n)), n, op, acc);
  }
}

/** Number of instructions with opcode `op` (a string) or blocks with attribute `op` (a symbol) in blocks b..nb-1. */
export function xaAirOptLoopStCount(blocks: unknown, b: bigint, nb: bigint, op: unknown, acc: bigint): unknown {
  if ((b >= nb)) {
    return acc;
  } else {
    return xaAirOptLoopStCount(blocks, al_wrap((b + 1n)), nb, op, xaAirOptLoopStBlkCount(al_vec_ref(blocks, b), op, acc));
  }
}

/** Adds one block's share of xa-air-opt-loop-st-count to a count. */
export function xaAirOptLoopStBlkCount(blk: unknown, op: unknown, acc: bigint): unknown {
  if (stringp(op)) {
    return xaAirOptLoopStNopInsts(xaAirBlkInsts(blk), 0n, al_len(xaAirBlkInsts(blk)), op, acc);
  } else if (al_truthy(xaAirOptLicmTagP(xaAirBlkAttrs(blk), al_str(op)))) {
    return al_wrap((acc + 1n));
  } else {
    return acc;
  }
}

/** Count of `op` (see xa-air-opt-loop-st-count) in function `fname` of module `m`, or -1 when it is missing. */
export function xaAirOptLoopStN(m: unknown, fname: unknown, op: unknown): unknown {
  const fn = xaAirOptLicmStFindFn(m, fname);
  if ((fn === null)) {
    return -1n;
  } else {
    return xaAirOptLoopStCount(xaAirFnBlocks(fn), 0n, al_len(xaAirFnBlocks(fn)), op, 0n);
  }
}

/** P9 loop-v2 fixtures: nested loop `kind`+`len-of` propagation, affine reverse scan `n-1-i`, and direct `f64-vec` sub map. */
export function xaAirOptLoopStV2Src(): unknown {
  return ("  (func lp_nested ((v val ((kind i64-vec))) (rows i64) (cols i64)) -> (i64)\n" + "    (attrs (effects read trap div noreturn) loop-opt)\n" + "    (block entry ((v val ((kind i64-vec))) (rows i64) (cols i64))\n" + "      (= (ln0 i64) (l.load (type i64) v (i 3)) (facts (len-of v))) (jump (ohdr (i 0) (i 0) v ln0)))\n" + "    (block ohdr ((r i64) (acc i64) (ov val) (oln i64)) (attrs loop-header) (= (oc b1) (l.lt r rows))\n" + "      (br oc op_in odone)) (block op_in () (= (base i64) (l.mul r cols)) (jump (ihdr (i 0) acc ov oln)))\n" + "    (block ihdr ((c i64) (iacc i64) (iv val) (iln i64)) (attrs loop-header) (= (ic b1) (l.lt c cols))\n" + "      (br ic ibody idon)) (block ibody () (= (idx i64) (l.add base c)) (= (ok b1) (l.ult idx iln))\n" + "      (br ok ird ioob)) (block ird () (= (e i64) (l.loadx (type i64) iv idx (i 8) (i 11)))\n" + "      (= (ia2 i64) (l.add iacc e)) (= (c2 i64) (l.add c (i 1))) (jump (ihdr c2 ia2 iv iln)))\n" + "    (block ioob () (attrs cold) (trap (sym bounds))) (block idon () (= (r2 i64) (l.add r (i 1)))\n" + "      (jump (ohdr r2 iacc ov oln))) (block odone () (ret acc)))\n" + "  (func lp_rev ((v val ((kind i64-vec))) (n i64)) -> (i64) (attrs (effects read trap div noreturn) loop-opt)\n" + "    (block entry ((v val ((kind i64-vec))) (n i64)) (= (nm1 i64) (l.sub n (i 1))) (jump (hdr (i 0) (i 0))))\n" + "    (block hdr ((i i64) (acc i64)) (attrs loop-header) (= (c b1) (l.lt i n)) (br c body done)) (block body ()\n" + "      (= (ri i64) (l.sub nm1 i)) (= (ln i64) (l.load (type i64) v (i 3))) (= (ok b1) (l.ult ri ln))\n" + "      (br ok rd oob)) (block rd () (= (e i64) (l.loadx (type i64) v ri (i 8) (i 11)))\n" + "      (= (a2 i64) (l.add acc e)) (= (i2 i64) (l.add i (i 1))) (jump (hdr i2 a2))) (block oob () (attrs cold)\n" + "      (trap (sym bounds))) (block done () (ret acc)))\n" + "  (func lp_fsub ((d val ((kind f64-vec))) (a val ((kind f64-vec))) (b val ((kind f64-vec))) (n i64)) -> (val)\n" + "    (attrs (effects read write trap div noreturn) loop-opt)\n" + "    (block entry ((d val ((kind f64-vec))) (a val ((kind f64-vec))) (b val ((kind f64-vec))) (n i64))\n" + "      (jump (hdr (i 0)))) (block hdr ((i i64)) (attrs loop-header) (= (c b1) (l.lt i n)) (br c body done))\n" + "    (block body () (= (xa f64) (l.loadx (type f64) a i (i 8) (i 11)))\n" + "      (= (xb f64) (l.loadx (type f64) b i (i 8) (i 11))) (= (df f64) (l.fsub xa xb))\n" + "      (l.storex (type f64) d i (i 8) (i 11) df) (= (i2 i64) (l.add i (i 1))) (jump (hdr i2))) (block done ()\n" + "      (ret d)))\n");
}

/**
 * Parses the fixtures, runs the loop pass and verifies both modules: returns (m0 m verify-in verify-out), or the
 * parse error message.
 */
export function xaAirOptLoopStMod(): unknown {
  const src = ("(air-module loop_st (attrs privileged)\n" + (xaAirOptLoopStBceSrc() + (xaAirOptLoopStSrSrc() + (xaAirOptLoopStV2Src() + (xaAirOptLoopStWfSrc() + (xaAirOptLvStSrc() + ")\n"))))));
  const pr = xaAirParseStr(src);
  if (al_truthy(xaAirErrP(pr))) {
    return tail(pr);
  } else {
    const m = xaAirOptLoopMod(tail(pr));
    const v0 = xaAirVerifyModOpts(tail(pr), true);
    const v1 = xaAirVerifyModOpts(m, true);
    return [tail(pr), m, al_bool((!(head(v0) === null))), al_bool((!(head(v1) === null)))];
  }
}

/**
 * Debugging entry (`alien-compiler --call xa-air-opt-loop-dump --file-arg f.air`): the loop pass applied to an AIR
 * module text, printed back, or the parse error.
 */
export function xaAirOptLoopDump(src: unknown): unknown {
  const pr = xaAirParseStr(src);
  if (al_truthy(xaAirErrP(pr))) {
    return tail(pr);
  } else {
    return xaAirPrintMod(xaAirOptLoopMod(tail(pr)));
  }
}

/** The `lp_bce` fixture without its `loop-opt` attribute is returned unchanged. */
export function xaAirOptLoopStNoattr(m0: unknown): unknown {
  const fn = xaAirOptLicmStFindFn(m0, "lp_bce");
  const bare = (
    (fn === null)
      ? null
      : xaAirMkFn(
        xaAirFnName(fn),
        xaAirFnParams(fn),
        xaAirFnRets(fn),
        xaAirFnEffects(fn),
        xaAirFnCaps(fn),
        xaAirFnBlocks(fn),
        xaAirFnValtbl(fn),
        xaAirFnValord(fn),
        xaAirFnBlkidx(fn),
        null
      )
  );
  return (al_bool((!(bare === null))) && al_eq(xaAirOptLoopFn(bare), bare));
}

/** True when adding `extra-attr` to fixture `fname` prevents `xa-air-opt-loop-fn` from emitting `op`. */
export function xaAirOptLoopStAttrNovec(m0: unknown, fname: unknown, extraAttr: unknown, op: unknown): unknown {
  const fn = xaAirOptLicmStFindFn(m0, fname);
  const fn1 = (
    (fn === null)
      ? null
      : xaAirMkFn(
        xaAirFnName(fn),
        xaAirFnParams(fn),
        xaAirFnRets(fn),
        xaAirFnEffects(fn),
        xaAirFnCaps(fn),
        xaAirFnBlocks(fn),
        xaAirFnValtbl(fn),
        xaAirFnValord(fn),
        xaAirFnBlkidx(fn),
        cons(extraAttr, xaAirFnAttrs(fn))
      )
  );
  const out = ((fn1 === null) ? null : xaAirOptLoopFn(fn1));
  return (
    al_bool((!(out === null))) &&
    al_bool((xaAirOptLoopStCount(xaAirFnBlocks(out), 0n, al_len(xaAirFnBlocks(out)), op, 0n) === 0n))
  );
}

/**
 * Runs the loop-pass self-test: versioned, reduced and unrolled fixtures change as expected, the negative ones stay,
 * and the transformed module passes the privileged AIR verifier. Returns nil on success or the failing check names.
 */
export function xaAirOptLoopSelftest(): unknown {
  const r = xaAirOptLoopStMod();
  if ((!pairp(r))) {
    return [("loop-parse: " + al_str(r))];
  } else {
    const m0 = nth(0n, r);
    const m = nth(1n, r);
    return xaAirOptLicmStFails(
      [
        xaAirOptLicmStCheck(nth(2n, r), "loop-fixture-verify"),
        xaAirOptLicmStCheck(nth(3n, r), "loop-out-verify"),
        xaAirOptLicmStCheck(al_bool((xaAirOptLoopStN(m, "lp_bce", "l.ult") === 1n)), "loop-bce-check-gone"),
        xaAirOptLicmStCheck(
          al_bool((xaAirOptLoopStN(m, "lp_bce", sym("loop-header")) === 3n)),
          "loop-bce-versioned-unrolled"
        ),
        xaAirOptLicmStCheck(al_bool((xaAirOptLoopStN(m, "lp_bce", "v.add") === 1n)), "loop-bce-vec-add"),
        xaAirOptLicmStCheck(
          al_bool((xaAirOptLoopStN(m, "lp_var", sym("loop-header")) === 1n)),
          "loop-bce-variant-vec"
        ),
        xaAirOptLicmStCheck(
          al_bool((xaAirOptLoopStN(m, "lp_exit", "l.ult") === 1n)),
          "loop-bce-exit-repair"
        ),
        xaAirOptLicmStCheck(
          al_bool((xaAirOptLoopStN(m, "lp_exit", sym("loop-header")) === 3n)),
          "loop-bce-exit-versioned"
        ),
        xaAirOptLicmStCheck(
          al_bool((xaAirOptLoopStN(m, "lp_exit", "v.add") === 1n)),
          "loop-bce-exit-vec-add"
        ),
        xaAirOptLicmStCheck(xaAirOptLoopStNoattr(m0), "loop-no-attr"),
        xaAirOptLicmStCheck(
          al_bool((xaAirOptLoopStN(m, "lp_pass", sym("loop-header")) === 2n)),
          "loop-bce-shared-exit-cloned"
        ),
        xaAirOptLicmStCheck(
          al_bool((xaAirOptLoopStN(m, "lp_pass", "l.ult") === 1n)),
          "loop-bce-shared-exit-check-gone"
        ),
        xaAirOptLicmStCheck(al_bool((xaAirOptLoopStN(m, "lp_lsr", "l.mul") === 0n)), "loop-lsr-mul-reduced"),
        xaAirOptLicmStCheck(
          al_bool((xaAirOptLoopStN(m, "lp_lsr", sym("loop-header")) === 1n)),
          "loop-lsr-no-unroll"
        ),
        xaAirOptLicmStCheck(
          al_bool((xaAirOptLoopStN(m, "lp_sqr", "l.mul") === 1n)),
          "loop-lsr-variant-kept"
        ),
        xaAirOptLicmStCheck(
          al_bool((xaAirOptLoopStN(m, "lp_unroll", sym("loop-header")) === 5n)),
          "loop-unroll-4x"
        ),
        xaAirOptLicmStCheck(al_bool((xaAirOptLoopStN(m, "lp_unroll", "l.mul") === 5n)), "loop-unroll-body"),
        xaAirOptLicmStCheck(
          al_eq(xaAirOptLicmStFindFn(m, "lp_step0"), xaAirOptLicmStFindFn(m0, "lp_step0")),
          "loop-step0-untouched"
        ),
        xaAirOptLicmStCheck(
          al_bool((xaAirOptLoopStN(m, "lp_nested", "l.ult") === 1n)),
          "loop-nested-len-prop-bce"
        ),
        xaAirOptLicmStCheck(al_bool((xaAirOptLoopStN(m, "lp_rev", "l.ult") === 1n)), "loop-affine-rev-bce"),
        xaAirOptLicmStCheck(
          (
            (xaAirOptLoopStN(m, "lp_fsub", "v.sub") === 2n)
              ? xaAirOptLvStDualOk(m, "lp_fsub", 2n, 1n)
              : null
          ),
          "loop-vec-fsub"
        ),
        xaAirOptLicmStCheck(xaAirOptLoopStAttrNovec(m0, "lp_bce", "no-loop-vec", "v.add"), "loop-novec-red"),
        xaAirOptLicmStCheck(
          xaAirOptLoopStAttrNovec(m0, "lp_fsub", "no-loop-vec", "v.sub"),
          "loop-novec-map"
        ),
        xaAirOptLicmStCheck(
          xaAirOptLoopStAttrNovec(m0, "lp_fsub", "acr-preempt", "v.sub"),
          "loop-acr-nomap"
        ),
        xaAirOptLoopStWfChecks(m),
        xaAirOptLvStChecks(m)
      ],
      null
    );
  }
}

/**
 * Writable-versioning, offset-index and BigInt-immediate checks over the transformed fixtures, plus the ACR
 * revocation of the versioned fill: nil when all pass, else the failure list.
 */
export function xaAirOptLoopStWfChecks(m: unknown): unknown {
  const wf = xaAirOptLicmStFindFn(m, "lp_wf");
  const uf = ((wf === null) ? null : xaAirOptLoopUnforceFn(wf));
  const um = ((uf === null) ? null : xaAirMkMod(xaAirModName(m), xaAirModData(m), [uf], xaAirModAttrs(m)));
  const cf = xaAirOptLicmStFindFn(m, "lp_const");
  const ucf = ((cf === null) ? null : xaAirOptLoopUnforceFn(cf));
  const ucm = ((ucf === null) ? null : xaAirMkMod(xaAirModName(m), xaAirModData(m), [ucf], xaAirModAttrs(m)));
  return xaAirOptLicmStFails(
    [
      xaAirOptLicmStCheck(
        al_bool((xaAirOptLoopStN(m, "lp_wf", sym("lv-wdisp")) === 1n)),
        "loop-wf-dispatch"
      ),
      xaAirOptLicmStCheck(
        al_bool((xaAirOptLoopStN(m, "lp_wf", sym("lv-wfh")) === 1n)),
        "loop-wf-fast-header"
      ),
      xaAirOptLicmStCheck(al_bool((xaAirOptLoopStN(m, "lp_wf", "l.ult") === 1n)), "loop-wf-bounds-forced"),
      xaAirOptLicmStCheck(
        al_bool((xaAirOptLoopStN(m, "lp_wf", "call.rt") === 3n)),
        "loop-wf-probe-forced"
      ),
      xaAirOptLicmStCheck(
        al_bool((xaAirOptLoopStN(m, "lp_wfa", sym("lv-wdisp")) === 0n)),
        "loop-wf-alloc-kept"
      ),
      xaAirOptLicmStCheck(
        al_bool((xaAirOptLoopStN(m, "lp_wfa", "l.ult") === 1n)),
        "loop-wf-alloc-bounds-forced"
      ),
      xaAirOptLicmStCheck(
        al_bool((xaAirOptLoopStN(m, "lp_wfa", "call.rt") === 4n)),
        "loop-wf-alloc-probes-kept"
      ),
      xaAirOptLicmStCheck(
        al_bool((xaAirOptLoopStN(m, "lp_off", "l.ult") === 2n)),
        "loop-bce-offset-forms"
      ),
      xaAirOptLicmStCheck(
        al_bool((xaAirOptLoopStN(m, "lp_off", sym("loop-header")) >= 2n)),
        "loop-bce-offset-versioned"
      ),
      xaAirOptLicmStCheck(
        al_bool((xaAirOptLoopStN(m, "lp_big", "l.mul") === 1n)),
        "loop-lsr-bigint-imm-kept"
      ),
      xaAirOptLicmStCheck(
        (
          al_bool((xaAirOptLoopStN(m, "lp_r4", "l.ult") === 4n)) &&
          al_bool((xaAirOptLoopStN(m, "lp_r4", sym("loop-header")) === 2n))
        ),
        "loop-bce-r4-split-spine"
      ),
      xaAirOptLicmStCheck(
        (
          al_bool((xaAirOptLoopStN(m, "lp_eq", "l.ult") === 2n)) &&
          al_bool((xaAirOptLoopStN(m, "lp_eq", sym("loop-header")) === 2n))
        ),
        "loop-bce-eq-guard"
      ),
      xaAirOptLicmStCheck(
        (
          al_bool((xaAirOptLoopStN(m, "lp_inc", "l.ult") === 2n)) &&
          al_bool((xaAirOptLoopStN(m, "lp_inc", sym("loop-header")) === 2n))
        ),
        "loop-bce-incl-offset-guard"
      ),
      xaAirOptLicmStCheck(
        al_bool((xaAirOptLoopStN(m, "lp_lmax", sym("loop-header")) === 1n)),
        "loop-bce-limit-max-no-wrap"
      ),
      xaAirOptLicmStCheck(
        al_bool((xaAirOptLoopStN(m, "lp_lmin", sym("loop-header")) === 1n)),
        "loop-bce-limit-min-no-wrap"
      ),
      xaAirOptLicmStCheck(
        al_bool((xaAirOptLoopStN(m, "lp_tagent", sym("loop-header")) === 2n)),
        "loop-entry-tag-test-not-proof"
      ),
      xaAirOptLicmStCheck(
        (
          al_bool((!(um === null))) &&
          (
            al_bool((xaAirOptLoopStN(um, "lp_wf", sym("lv-wfh")) === 0n)) &&
            (
              al_bool((xaAirOptLoopStN(um, "lp_wf", "call.rt") === 2n)) &&
              al_bool((!(head(xaAirVerifyModOpts(um, true)) === null)))
            )
          )
        ),
        "loop-wf-acr-revoked"
      ),
      xaAirOptLicmStCheck(
        al_bool((xaAirOptLoopStN(m, "lp_scaled", "l.ult") === 1n)),
        "loop-bce-scaled-form"
      ),
      xaAirOptLicmStCheck(
        al_bool((xaAirOptLoopStN(m, "lp_scaled", sym("loop-header")) >= 2n)),
        "loop-bce-scaled-versioned"
      ),
      xaAirOptLicmStCheck(
        al_bool((xaAirOptLoopStN(m, "lp_const", sym("lv-wdisp")) === 1n)),
        "loop-wf-const-dispatch"
      ),
      xaAirOptLicmStCheck(
        (
          al_bool((!(ucm === null))) &&
          (
            al_bool((xaAirOptLoopStN(ucm, "lp_const", sym("lv-wfh")) === 0n)) &&
            (
              al_bool((xaAirOptLoopStN(ucm, "lp_const", "l.fadd") === 1n)) &&
              al_bool((!(head(xaAirVerifyModOpts(ucm, true)) === null)))
            )
          )
        ),
        "loop-wf-const-acr-revoked"
      )
    ],
    null
  );
}

