// [Alien pure view (js) | 91 fns, 0 structs | 0 effectful]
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
function al_len(v) { // len: strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}
function al_vec_ref(v, i) { // negative i counts from the end; out of range is an error
  const k = i < 0 ? v.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= v.length) throw new Error("Index out of bounds");
  return (v instanceof Uint8Array || v instanceof Int32Array) ? BigInt(v[k]) : v[k]; // integer-typed arrays hold Numbers: widen to BigInt
}
const al_wrap = (x) => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** Normalizes an AIR opcode (string or symbol) to its string spelling. */
function xaAirOptLicmOpstr(op) {
  if (stringp(op)) {
    return op;
  } else {
    return al_str(op);
  }
}

/** Linear string membership over a short constant list. */
function xaAirOptLicmStrInP(s, xs) {
  if ((xs === null)) {
    return null;
  } else if (al_equal(s, head(xs))) {
    return true;
  } else {
    return xaAirOptLicmStrInP(s, tail(xs));
  }
}

/** Total, effect-free, non-trapping opcodes whose speculative execution in a preheader is always safe. */
function xaAirOptLicmPureOps() {
  return [
    "l.add",
    "l.sub",
    "l.mul",
    "l.and",
    "l.or",
    "l.xor",
    "l.shl",
    "l.shr",
    "l.sar",
    "l.neg",
    "l.not",
    "l.mulh",
    "l.umulh",
    "l.select",
    "l.zext",
    "l.sext",
    "l.trunc",
    "l.val.bits",
    "l.fix.word",
    "l.fadd",
    "l.fsub",
    "l.fmul",
    "l.fdiv",
    "l.fsqrt",
    "l.fma",
    "l.fmin",
    "l.fmax",
    "l.cvt.i64.f64",
    "l.cvt.f64.i64",
    "l.cvt.f32.f64",
    "l.cvt.f64.f32",
    "l.bitcast",
    "l.popcnt",
    "l.clz",
    "l.ctz",
    "l.bswap",
    "l.rotr32",
    "l.ptr.add",
    "l.sym.addr",
    "h.const"
  ];
}

/** True when an AIR fact list proves a packed typed vector kind (whose +8 length word is immutable forever). */
function xaAirOptLicmPvecKindP(facts) {
  if ((facts === null)) {
    return null;
  } else if ((pairp(head(facts)) && al_equal(head(head(facts)), "kind") && pairp(tail(head(facts))))) {
    const k = nth(1n, head(facts));
    if ((al_equal(k, "i64-vec") ||
      al_equal(k, "f64-vec") ||
      al_equal(k, "i32-vec") ||
      al_equal(k, "f32-vec") ||
      al_equal(k, "u8-vec"))) {
      return true;
    } else {
      return xaAirOptLicmPvecKindP(tail(facts));
    }
  } else {
    return xaAirOptLicmPvecKindP(tail(facts));
  }
}

/** True when `l.tc.load` reads the immutable process-wide `sandbox` slot. */
function xaAirOptLicmSandboxTcP(op, args) {
  return (
    al_equal(op, "l.tc.load") &&
    (
      pairp(args) &&
      (
        pairp(tail(args)) &&
        (
          al_eq(head(nth(1n, args)), sym("imm-sym")) &&
          al_equal(al_str(nth(1n, nth(1n, args))), "sandbox")
        )
      )
    )
  );
}

/** True when `l.load` reads offset 3 (+8 untagged length word) of a `val` with proven packed-vector kind. */
function xaAirOptLicmVecLenArgsP(args, valtbl) {
  return (
    pairp(args)
      ? (
        pairp(tail(args))
          ? (
            pairp(tail(tail(args)))
              ? (
                al_eq(head(nth(0n, args)), sym("imm-type"))
                  ? (
                    al_equal(al_str(nth(1n, nth(0n, args))), "i64")
                      ? (
                        al_truthy(xaAirOptLicmVarP(nth(1n, args)))
                          ? (
                            al_eq(head(nth(2n, args)), sym("imm-i"))
                              ? (
                                (nth(1n, nth(2n, args)) === 3n)
                                  ? xaAirOptLicmPvecKindP(xaAirOptLicmFactsOf(nth(1n, nth(1n, args)), valtbl))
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
}

/** Classifies an opcode as 'pure, 'div (traps only on a zero divisor), 'load (may fault), 'tc-load or nil. */
function xaAirOptLicmOpClass(op) {
  if (al_truthy(xaAirOptLicmStrInP(op, xaAirOptLicmPureOps()))) {
    return sym("pure");
  } else if ((al_equal(op, "l.sdiv") ||
    al_equal(op, "l.udiv") ||
    al_equal(op, "l.srem") ||
    al_equal(op, "l.urem"))) {
    return sym("div");
  } else if ((al_equal(op, "l.load") || al_equal(op, "l.load.imm"))) {
    return sym("load");
  } else if (al_equal(op, "l.tc.load")) {
    return sym("tc-load");
  } else {
    return null;
  }
}

/** Free re-tags that cost no machine work; like constants they move only to feed another hoisted instruction. */
function xaAirOptLicmFreeOpP(op) {
  return (al_equal(op, "h.const") || (al_equal(op, "l.val.bits") || al_equal(op, "l.fix.word")));
}

/** True when an operand is an SSA variable reference. */
function xaAirOptLicmVarP(opnd) {
  return (pairp(opnd) && al_eq(head(opnd), sym("var")));
}

/** True when an operand list holds no SSA variable reference (an all-immediate constant computation). */
function xaAirOptLicmNoVarsP(args) {
  if ((args === null)) {
    return true;
  } else if (al_truthy(xaAirOptLicmVarP(head(args)))) {
    return null;
  } else {
    return xaAirOptLicmNoVarsP(tail(args));
  }
}

/** Bit mask of an integer type narrower than 64 bits, 0 for `i64` (full width) and -1 for any other type. */
function xaAirOptLicmWidthMask(dty) {
  if (al_equal(dty, "i8")) {
    return 255n;
  } else if (al_equal(dty, "i16")) {
    return 65535n;
  } else if (al_equal(dty, "i32")) {
    return 4294967295n;
  } else if (al_equal(dty, "i64")) {
    return 0n;
  } else {
    return -1n;
  }
}

/**
 * True when the divisor operand of a `dty` division is an integer immediate that stays non-zero after truncation
 * to the `dty` width (so `(i 256)` divides an `i8` by zero and is rejected). Non-integer types, float immediates
 * and narrow-type immediates outside +-2^32 are conservatively rejected.
 */
function xaAirOptLicmNonzeroImmP(opnd, dty) {
  const mask = xaAirOptLicmWidthMask(dty);
  const n = ((pairp(opnd) && al_eq(head(opnd), sym("imm-i")) && pairp(tail(opnd))) ? nth(1n, opnd) : null);
  if (((!numberp(n)) || f64p(n) || (mask === -1n))) {
    return null;
  } else if ((mask === 0n)) {
    return al_bool((!(n === 0n)));
  } else if (((n < -4294967296n) || (n > 4294967296n))) {
    return null;
  } else {
    return al_bool((!((n & mask) === 0n)));
  }
}

/** True when an item list (attributes, facts) contains a bare or keyed entry named `key`. */
function xaAirOptLicmTagP(items, key) {
  if ((!pairp(items))) {
    return null;
  } else if (al_equal(al_str((pairp(head(items)) ? head(head(items)) : head(items))), key)) {
    return true;
  } else {
    return xaAirOptLicmTagP(tail(items), key);
  }
}

/** Fact list of an SSA value from the value table, or nil. */
function xaAirOptLicmFactsOf(vn, valtbl) {
  const e = ((valtbl === null) ? null : (valtbl.get(vn) ?? null));
  if (pairp(e)) {
    return nth(2n, e);
  } else {
    return null;
  }
}

/** Type of an SSA value from the value table, or nil. */
function xaAirOptLicmTypeOf(vn, valtbl) {
  const e = ((valtbl === null) ? null : (valtbl.get(vn) ?? null));
  if (pairp(e)) {
    return nth(1n, e);
  } else {
    return null;
  }
}

/** True when every fact of `need` also appears in `have` (structural equality). */
function xaAirOptLicmFactsSubP(need, have) {
  if ((need === null)) {
    return true;
  } else if (al_truthy(xaAirOptListHasEqP(have, head(need)))) {
    return xaAirOptLicmFactsSubP(tail(need), have);
  } else {
    return null;
  }
}

/** True when a fact list proves its value a non-pointer word (fixnum, or tag 0 / tag 7 immediate). */
function xaAirOptLicmNonptrFactsP(facts) {
  if ((facts === null)) {
    return null;
  } else if (al_equal(head(facts), "fix")) {
    return true;
  } else if (al_equal(head(facts), ["tag", 0n])) {
    return true;
  } else if (al_equal(head(facts), ["tag", 7n])) {
    return true;
  } else {
    return xaAirOptLicmNonptrFactsP(tail(facts));
  }
}

/** Fresh name `base` + `sfx` + n (n >= 0) not present in valtbl or the `taken` map. */
/** @param {bigint} n */
function xaAirOptLicmFresh(base, sfx, n, valtbl, taken) {
  const cand = (base + (sfx + numberToString(n)));
  if ((valtbl.has(cand) || taken.has(cand))) {
    return xaAirOptLicmFresh(base, sfx, al_wrap((n + 1n)), valtbl, taken);
  } else {
    return cand;
  }
}

/** Fresh block name `pfx` + n not present in the block-name index. */
/** @param {bigint} n */
function xaAirOptLicmFreshBlk(pfx, n, blkidx) {
  const cand = (pfx + numberToString(n));
  if (blkidx.has(cand)) {
    return xaAirOptLicmFreshBlk(pfx, al_wrap((n + 1n)), blkidx);
  } else {
    return cand;
  }
}

/**
 * True when an instruction defines a word that is never a heap pointer: `l.fix.word`, or `h.const` of an integer
 * or nil immediate.
 */
function xaAirOptLicmNonptrDefP(op, args) {
  if (al_equal(op, "l.fix.word")) {
    return true;
  } else if (al_equal(op, "h.const")) {
    const a = (pairp(args) ? head(args) : null);
    return (pairp(a) && (al_eq(head(a), sym("imm-i")) || al_eq(head(a), sym("imm-nil"))));
  } else {
    return null;
  }
}

/** True when some id in a successor list is at or before block `b` (every CFG cycle has such an edge). */
/** @param {bigint} b */
function xaAirOptLicmAnyLeP(ss, b) {
  if ((ss === null)) {
    return null;
  } else if ((head(ss) <= b)) {
    return true;
  } else {
    return xaAirOptLicmAnyLeP(tail(ss), b);
  }
}

/** Cheap necessary condition for a natural loop: some terminator edge retreats in block order. */
/** @param {bigint} b @param {bigint} nb */
function xaAirOptLicmHasRetreatP(blocks, b, nb, blkidx) {
  if ((b >= nb)) {
    return null;
  } else if (al_truthy(xaAirOptLicmAnyLeP(xaAirOptBlkSuccsOpt(al_vec_ref(blocks, b), blkidx, null), b))) {
    return true;
  } else {
    return xaAirOptLicmHasRetreatP(blocks, al_wrap((b + 1n)), nb, blkidx);
  }
}

/** Adds the backedges `b -> s` (s dominates b) of one block to the header -> latches map. */
function xaAirOptLicmBeSuccs(ss, b, idom, hm) {
  if ((ss === null)) {
    return hm;
  } else if (al_truthy(xaAirVDomP(head(ss), b, idom))) {
    const h = head(ss);
    return xaAirOptLicmBeSuccs(tail(ss), b, idom, mapPut(hm, h, cons(b, (hm.get(h) ?? null))));
  } else {
    return xaAirOptLicmBeSuccs(tail(ss), b, idom, hm);
  }
}

/** Collects the header -> latches map over all reachable blocks in RPO. */
function xaAirOptLicmBackedges(rpo, blocks, blkidx, idom, hm) {
  if ((rpo === null)) {
    return hm;
  } else {
    const b = head(rpo);
    return xaAirOptLicmBackedges(tail(rpo), blocks, blkidx, idom, xaAirOptLicmBeSuccs(xaAirOptBlkSuccsOpt(al_vec_ref(blocks, b), blkidx, null), b, idom, hm));
  }
}

/** Loop headers in reverse RPO, so inner loops are processed before the loops that contain them. */
function xaAirOptLicmHeaders(rpo, hm, acc) {
  if ((rpo === null)) {
    return acc;
  } else if (hm.has(head(rpo))) {
    return xaAirOptLicmHeaders(tail(rpo), hm, cons(head(rpo), acc));
  } else {
    return xaAirOptLicmHeaders(tail(rpo), hm, acc);
  }
}

/** Pushes the reachable predecessors of a block onto a worklist. */
function xaAirOptLicmPushPreds(ps, rn, wl) {
  if ((ps === null)) {
    return wl;
  } else if (rn.has(head(ps))) {
    return xaAirOptLicmPushPreds(tail(ps), rn, cons(head(ps), wl));
  } else {
    return xaAirOptLicmPushPreds(tail(ps), rn, wl);
  }
}

/** Grows a loop body backwards from its latches, stopping at blocks already in the body (the header first). */
function xaAirOptLicmBodyWl(wl, body, predsM, rn) {
  if ((wl === null)) {
    return body;
  } else if (body.has(head(wl))) {
    return xaAirOptLicmBodyWl(tail(wl), body, predsM, rn);
  } else {
    const b = head(wl);
    return xaAirOptLicmBodyWl(xaAirOptLicmPushPreds((predsM.get(b) ?? null), rn, tail(wl)), mapPut(body, b, true), predsM, rn);
  }
}

/** Body blocks in RPO order. */
function xaAirOptLicmBodyOrder(rpo, body, acc) {
  if ((rpo === null)) {
    return reverse(acc);
  } else if (body.has(head(rpo))) {
    return xaAirOptLicmBodyOrder(tail(rpo), body, cons(head(rpo), acc));
  } else {
    return xaAirOptLicmBodyOrder(tail(rpo), body, acc);
  }
}

/** Predecessors of the header that lie outside the loop body (reachable or not). */
function xaAirOptLicmOutsidePreds(ps, body, acc) {
  if ((ps === null)) {
    return acc;
  } else if (body.has(head(ps))) {
    return xaAirOptLicmOutsidePreds(tail(ps), body, acc);
  } else {
    return xaAirOptLicmOutsidePreds(tail(ps), body, cons(head(ps), acc));
  }
}

/** Folds one opcode into a loop summary `(sp mem bar)`: safepoint/alloc, memory write/call/volatile, region barrier. */
function xaAirOptLicmSumOp(op, sum_2) {
  const info = xaAirOpInfo(op);
  if ((info === null)) {
    return [nth(0n, sum_2), nth(1n, sum_2), true];
  } else {
    const eff = nth(4n, info);
    const fl = nth(5n, info);
    const sp = (al_bool((!((fl & 1n) === 0n))) || al_bool((!((eff & 28n) === 0n))));
    const mem = (al_bool((!((eff & 130n) === 0n))) || al_bool((!((fl & 514n) === 0n))));
    const bar = al_bool((!((fl & 480n) === 0n)));
    return [
      (al_truthy(sp) ? sp : nth(0n, sum_2)),
      (al_truthy(mem) ? mem : nth(1n, sum_2)),
      (al_truthy(bar) ? bar : nth(2n, sum_2))
    ];
  }
}

/** Folds every instruction of one block into a loop summary. */
/** @param {bigint} i @param {bigint} n */
function xaAirOptLicmSumInsts(insts, i, n, sum_2) {
  if ((i >= n)) {
    return sum_2;
  } else {
    return xaAirOptLicmSumInsts(insts, al_wrap((i + 1n)), n, xaAirOptLicmSumOp(xaAirOptLicmOpstr(xaAirInstOp(al_vec_ref(insts, i))), sum_2));
  }
}

/** Summary `(sp mem bar)` of all loop body blocks; a terminator with effects counts as a barrier. */
function xaAirOptLicmSummary(bids, bm, blocks, sum_2) {
  if ((bids === null)) {
    return sum_2;
  } else {
    const b = head(bids);
    const insts = (bm.get(b) ?? null);
    const term = xaAirBlkTerm(al_vec_ref(blocks, b));
    const tinfo = ((term === null) ? null : xaAirOpInfo(xaAirOptLicmOpstr(xaAirTermOp(term))));
    const tbar = (al_bool((tinfo === null)) || al_bool((!(nth(4n, tinfo) === 0n))));
    const s1 = xaAirOptLicmSumInsts(insts, 0n, al_len(insts), sum_2);
    return xaAirOptLicmSummary(tail(bids), bm, blocks, (al_truthy(tbar) ? [nth(0n, s1), nth(1n, s1), true] : s1));
  }
}

/** Edge-argument lists of every `blk-ref` / `sw-arm` operand of a terminator that targets block `hname`. */
function xaAirOptLicmRefsTo(args, hname, acc) {
  if ((args === null)) {
    return acc;
  } else {
    const a = head(args);
    const r = ((pairp(a) && al_eq(head(a), sym("blk-ref"))) ? a : ((pairp(a) && al_eq(head(a), sym("sw-arm"))) ? nth(2n, a) : null));
    if ((pairp(r) && al_eq(head(r), sym("blk-ref")) && al_equal(nth(1n, r), hname))) {
      return xaAirOptLicmRefsTo(tail(args), hname, cons(nth(2n, r), acc));
    } else {
      return xaAirOptLicmRefsTo(tail(args), hname, acc);
    }
  }
}

/** Edge-argument lists of every edge from the blocks `bids` into the header `hname`. */
function xaAirOptLicmEdgeArgs(bids, blocks, hname, acc) {
  if ((bids === null)) {
    return acc;
  } else {
    const term = xaAirBlkTerm(al_vec_ref(blocks, head(bids)));
    return xaAirOptLicmEdgeArgs(tail(bids), blocks, hname, ((term === null) ? acc : xaAirOptLicmRefsTo(xaAirTermArgs(term), hname, acc)));
  }
}

/** True when argument `k` of every edge-argument list is exactly the variable `pname`. */
/** @param {bigint} k */
function xaAirOptLicmAllPassP(argLists, k, pname) {
  if ((argLists === null)) {
    return true;
  } else if (al_equal(nth(k, head(argLists)), [sym("var"), pname])) {
    return xaAirOptLicmAllPassP(tail(argLists), k, pname);
  } else {
    return null;
  }
}

/** True when argument `k` of every edge-argument list equals the operand `x`. */
/** @param {bigint} k */
function xaAirOptLicmAllSameP(argLists, k, x) {
  if ((argLists === null)) {
    return true;
  } else if (al_equal(nth(k, head(argLists)), x)) {
    return xaAirOptLicmAllSameP(tail(argLists), k, x);
  } else {
    return null;
  }
}

/**
 * Maps each header parameter that every latch passes back unchanged to its preheader value: the variable on every
 * preheader edge (same type, facts covering the parameter's facts), or the parameter itself for a new entry preheader.
 */
/** @param {bigint} k */
function xaAirOptLicmInvParams(params, k, latchArgs, preArgs, entryP, valtbl, ps) {
  if ((params === null)) {
    return ps;
  } else {
    const p = head(params);
    const pn = nth(0n, p);
    const pass = xaAirOptLicmAllPassP(latchArgs, k, pn);
    const x = ((!al_truthy(pass)) ? null : (al_truthy(entryP) ? [sym("var"), pn] : ((preArgs === null) ? null : nth(k, head(preArgs)))));
    const ok = (
      (!(x === null))
        ? (
          al_truthy(entryP)
            ? entryP
            : (
              al_truthy(xaAirOptLicmVarP(x))
                ? (
                  al_truthy(xaAirOptLicmAllSameP(preArgs, k, x))
                    ? (
                      al_equal(xaAirOptLicmTypeOf(nth(1n, x), valtbl), nth(1n, p))
                        ? xaAirOptLicmFactsSubP(nth(2n, p), xaAirOptLicmFactsOf(nth(1n, x), valtbl))
                        : null
                    )
                    : null
                )
                : null
            )
        )
        : null
    );
    return xaAirOptLicmInvParams(tail(params), al_wrap((k + 1n)), latchArgs, preArgs, entryP, valtbl, (al_truthy(ok) ? mapPut(ps, pn, x) : ps));
  }
}

/** Loop context: (vec body hoist-overrides param-subst valtbl blocks sp mem jump-p). */
function xaAirOptLicmMkCx(body, ovr, ps, valtbl, blocks, sp, mem, jumpP) {
  return [body, ovr, ps, valtbl, blocks, sp, mem, jumpP];
}

/** True when a block parameter list declares `vn`. */
function xaAirOptLicmParamHasP(params, vn) {
  if ((params === null)) {
    return null;
  } else if (al_equal(nth(0n, head(params)), vn)) {
    return true;
  } else {
    return xaAirOptLicmParamHasP(tail(params), vn);
  }
}

/**
 * Validated definition site `(blk inst-or-nil)` of `vn`: the value-table coordinates, accepted only when the
 * parameter list or instruction found there in the original blocks really defines `vn`; nil otherwise.
 */
function xaAirOptLicmSite(vn, valtbl, blocks) {
  const e = ((valtbl === null) ? null : (valtbl.get(vn) ?? null));
  if ((!(pairp(e) &&
    numberp(nth(3n, e)) &&
    numberp(nth(4n, e)) &&
    (nth(3n, e) >= 0n) &&
    (nth(3n, e) < al_len(blocks))))) {
    return null;
  } else {
    const blk = al_vec_ref(blocks, nth(3n, e));
    const i = nth(4n, e);
    if ((i < 0n)) {
      if (al_truthy(xaAirOptLicmParamHasP(xaAirBlkParams(blk), vn))) {
        return [nth(3n, e), null];
      } else {
        return null;
      }
    } else if ((i >= al_len(xaAirBlkInsts(blk)))) {
      return null;
    } else {
      const ins = al_vec_ref(xaAirBlkInsts(blk), i);
      if (al_truthy(xaAirOptLicmParamHasP(xaAirInstDsts(ins), vn))) {
        return [nth(3n, e), ins];
      } else {
        return null;
      }
    }
  }
}

/** Defining block of `vn`: the preheader it was hoisted into, else its validated site, else nil (loop variant). */
function xaAirOptLicmDblk(vn, cx) {
  if ((al_vec_ref(cx, 1n)).has(vn)) {
    return ((al_vec_ref(cx, 1n)).get(vn) ?? null);
  } else {
    const site = xaAirOptLicmSite(vn, al_vec_ref(cx, 3n), al_vec_ref(cx, 4n));
    if ((site === null)) {
      return null;
    } else {
      return nth(0n, site);
    }
  }
}

/** True when `vn` is defined outside the loop body. */
function xaAirOptLicmOutsideP(vn, cx) {
  const db = xaAirOptLicmDblk(vn, cx);
  return (numberp(db) && al_bool((!(al_vec_ref(cx, 0n)).has(db))));
}

/** True when the instruction defining `vn` yields a non-pointer word (see xa-air-opt-licm-nonptr-def-p). */
function xaAirOptLicmNonptrVnP(vn, cx) {
  const site = xaAirOptLicmSite(vn, al_vec_ref(cx, 3n), al_vec_ref(cx, 4n));
  const ins = ((site === null) ? null : nth(1n, site));
  return (
    (!(ins === null))
      ? xaAirOptLicmNonptrDefP(xaAirOptLicmOpstr(xaAirInstOp(ins)), xaAirInstArgs(ins))
      : null
  );
}

/** Rewrites one operand through the invariant-parameter map, or returns 'no when it is not loop invariant. */
function xaAirOptLicmMapOpnd(a, cx, sel) {
  if ((!al_truthy(xaAirOptLicmVarP(a)))) {
    return a;
  } else {
    const vn = nth(1n, a);
    const ps = al_vec_ref(cx, 2n);
    if (ps.has(vn)) {
      return (ps.get(vn) ?? null);
    } else if (sel.has(vn)) {
      return a;
    } else if (al_truthy(xaAirOptLicmOutsideP(vn, cx))) {
      return a;
    } else {
      return sym("no");
    }
  }
}

/** Rewrites an operand list for the preheader, or returns 'no when any operand varies inside the loop. */
function xaAirOptLicmMapArgs(args, cx, sel, acc) {
  if ((args === null)) {
    return reverse(acc);
  } else {
    const m = xaAirOptLicmMapOpnd(head(args), cx, sel);
    if (al_eq(m, sym("no"))) {
      return sym("no");
    } else {
      return xaAirOptLicmMapArgs(tail(args), cx, sel, cons(m, acc));
    }
  }
}

/** True when every `len-of` fact names a value available in the preheader. */
function xaAirOptLicmFactsOkP(facts, cx, sel) {
  if ((facts === null)) {
    return true;
  } else if ((pairp(head(facts)) && al_equal(head(head(facts)), "len-of"))) {
    const vn = nth(1n, head(facts));
    if ((sel.has(vn) || (al_truthy(xaAirOptLicmOutsideP(vn, cx)) && (!(al_vec_ref(cx, 2n)).has(vn))))) {
      return xaAirOptLicmFactsOkP(tail(facts), cx, sel);
    } else {
      return null;
    }
  } else {
    return xaAirOptLicmFactsOkP(tail(facts), cx, sel);
  }
}

/** True when an operand of type `val` is a proven non-pointer, so its raw bits survive a moving GC. */
function xaAirOptLicmStableP(orig, mapped, cx) {
  const valtbl = al_vec_ref(cx, 3n);
  return (
    (!al_truthy(xaAirOptLicmVarP(mapped)))
      ? true
      : (
        (!(al_equal(xaAirOptLicmTypeOf(nth(1n, mapped), valtbl), "val")))
          ? true
          : al_or(
            xaAirOptLicmNonptrVnP(nth(1n, mapped), cx),
            () => al_or(
              xaAirOptLicmNonptrVnP(nth(1n, orig), cx),
              () => al_or(
                xaAirOptLicmNonptrFactsP(xaAirOptLicmFactsOf(nth(1n, orig), valtbl)),
                () => xaAirOptLicmNonptrFactsP(xaAirOptLicmFactsOf(nth(1n, mapped), valtbl))
              )
            )
          )
      )
  );
}

/** True when every original/mapped operand pair is GC-stable (see xa-air-opt-licm-stable-p). */
function xaAirOptLicmAllStableP(origs, mapped, cx) {
  if ((origs === null)) {
    return true;
  } else if (al_truthy(xaAirOptLicmStableP(head(origs), head(mapped), cx))) {
    return xaAirOptLicmAllStableP(tail(origs), tail(mapped), cx);
  } else {
    return null;
  }
}

/** True when the opcode class and loop summary allow executing the instruction once in the preheader. */
function xaAirOptLicmClassOkP(cls, args, dty, cx, prefixOk) {
  if (al_eq(cls, sym("pure"))) {
    return true;
  } else if (al_eq(cls, sym("div"))) {
    return (pairp(args) ? (pairp(tail(args)) ? xaAirOptLicmNonzeroImmP(nth(1n, args), dty) : null) : null);
  } else if (al_eq(cls, sym("load"))) {
    return (
      al_truthy(prefixOk)
        ? (
          al_truthy(al_vec_ref(cx, 7n))
            ? (al_bool((!(al_truthy(al_vec_ref(cx, 5n))))) && al_bool((!(al_truthy(al_vec_ref(cx, 6n))))))
            : null
        )
        : null
    );
  } else {
    return null;
  }
}

/**
 * The preheader copy of a loop-invariant instruction (operands rewritten through invariant parameters), or nil.
 * The cheap destination test runs before the opcode classification.
 */
function xaAirOptLicmCand(ins, cx, sel, prefixOk) {
  const dsts = xaAirInstDsts(ins);
  const d0 = ((pairp(dsts) && (tail(dsts) === null)) ? head(dsts) : null);
  const dty = (pairp(d0) ? nth(1n, d0) : null);
  if (((!stringp(dty)) ||
    al_equal(dty, "b1") ||
    (al_equal(dty, "ptr") && al_truthy(al_vec_ref(cx, 5n))))) {
    return null;
  } else {
    return xaAirOptLicmCandOp(ins, dsts, dty, xaAirOptLicmOpstr(xaAirInstOp(ins)), cx, sel, prefixOk);
  }
}

/**
 * Second half of xa-air-opt-licm-cand for a single-result, non-`b1` instruction with opcode string `op`.
 * Also hoists `(l.tc.load i64 sandbox)` when the loop has no non-nogc calls (so sandbox mode cannot toggle),
 * and immutable packed-vector lengths `(l.load i64 v 3)` when `prefix-ok` and `v` has a proven packed-vector kind.
 */
function xaAirOptLicmCandOp(ins, dsts, dty, op, cx, sel, prefixOk) {
  const cls = xaAirOptLicmOpClass(op);
  const args = xaAirInstArgs(ins);
  const sbP = (
    (!(al_truthy(al_vec_ref(cx, 5n))))
      ? (al_eq(cls, sym("tc-load")) ? xaAirOptLicmSandboxTcP(op, args) : null)
      : null
  );
  const vlP = (
    al_truthy(prefixOk)
      ? (
        al_equal(op, "l.load")
          ? (al_equal(dty, "i64") ? xaAirOptLicmVecLenArgsP(args, al_vec_ref(cx, 3n)) : null)
          : null
      )
      : null
  );
  if (((cls === null) ||
    ((!al_truthy(sbP)) &&
      (!al_truthy(vlP)) &&
      (!(al_truthy(xaAirOptLicmClassOkP(cls, args, dty, cx, prefixOk))))) ||
    (!(al_truthy(xaAirOptLicmFactsOkP(xaAirInstFacts(ins), cx, sel)))))) {
    return null;
  } else {
    const nargs = xaAirOptLicmMapArgs(args, cx, sel, null);
    if (al_eq(nargs, sym("no"))) {
      return null;
    } else if ((al_truthy(vlP) && (!(al_truthy(xaAirOptLicmVecLenArgsP(nargs, al_vec_ref(cx, 3n))))))) {
      return null;
    } else if (((!al_truthy(sbP)) &&
      (!al_truthy(vlP)) &&
      al_truthy(al_vec_ref(cx, 5n)) &&
      (!(al_equal(dty, "val"))) &&
      (!(al_truthy(xaAirOptLicmAllStableP(args, nargs, cx)))))) {
      return null;
    } else {
      return xaAirMkInst(
        dsts,
        xaAirInstOp(ins),
        nargs,
        xaAirInstFacts(ins),
        xaAirInstSrc(ins),
        xaAirInstAttrs(ins)
      );
    }
  }
}

/** True when an instruction cannot fault or have effects, so a later header load may still be hoisted past it. */
function xaAirOptLicmPrefixSafeP(ins) {
  const op = xaAirOptLicmOpstr(xaAirInstOp(ins));
  const info = xaAirOpInfo(op);
  return (
    al_bool((!(info === null))) &&
    (al_bool((nth(4n, info) === 0n)) && al_bool((!(al_eq(xaAirOptLicmOpClass(op), sym("load"))))))
  );
}

/**
 * Walks one body block's instructions, collecting preheader copies of invariant instructions in order.
 * State `st` is (list sel-rev sel-set); `skip-p` marks a cold block (only constant computations considered).
 */
/** @param {bigint} i @param {bigint} n */
function xaAirOptLicmSelInsts(insts, i, n, cx, st, prefixOk, skipP) {
  if ((i >= n)) {
    return st;
  } else {
    const ins = al_vec_ref(insts, i);
    const constP = xaAirOptLicmNoVarsP(xaAirInstArgs(ins));
    const c = (
      (al_truthy(skipP) && (!al_truthy(constP)))
        ? null
        : xaAirOptLicmCand(ins, cx, nth(1n, st), prefixOk)
    );
    const st1 = (
      (c === null)
        ? st
        : [cons(c, nth(0n, st)), mapPut(nth(1n, st), nth(0n, head(xaAirInstDsts(ins))), true)]
    );
    const pok = (al_truthy(prefixOk) ? ((!(c === null)) ? true : xaAirOptLicmPrefixSafeP(ins)) : null);
    return xaAirOptLicmSelInsts(insts, al_wrap((i + 1n)), n, cx, st1, pok, skipP);
  }
}

/** Walks the loop body in RPO; only the header starts with an open load prefix. */
function xaAirOptLicmSelBlks(bids, hdr, bm, blocks, cx, st) {
  if ((bids === null)) {
    return st;
  } else {
    const b = head(bids);
    const insts = (bm.get(b) ?? null);
    const cold = xaAirOptLicmTagP(xaAirBlkAttrs(al_vec_ref(blocks, b)), "cold");
    return xaAirOptLicmSelBlks(tail(bids), hdr, bm, blocks, cx, xaAirOptLicmSelInsts(insts, 0n, al_len(insts), cx, st, al_bool((b === hdr)), cold));
  }
}

/** Adds the variable operands of an instruction to a name set. */
function xaAirOptLicmAddUses(args, need) {
  if ((args === null)) {
    return need;
  } else if (al_truthy(xaAirOptLicmVarP(head(args)))) {
    return xaAirOptLicmAddUses(tail(args), mapPut(need, nth(1n, head(args)), true));
  } else {
    return xaAirOptLicmAddUses(tail(args), need);
  }
}

/** Adds the variables named by `len-of` facts to a name set (a hoisted fact must keep its referent dominating it). */
function xaAirOptLicmAddFactUses(facts, need) {
  if ((facts === null)) {
    return need;
  } else if ((pairp(head(facts)) && al_equal(head(head(facts)), "len-of") && pairp(tail(head(facts))))) {
    return xaAirOptLicmAddFactUses(tail(facts), mapPut(need, nth(1n, head(facts)), true));
  } else {
    return xaAirOptLicmAddFactUses(tail(facts), need);
  }
}

/**
 * Cost filter over the selection in reverse order (users before defs): constants and free re-tags stay only when a
 * kept instruction uses them as an operand or `len-of` fact. Loads are never free, since dropping one would let a
 * later kept load move ahead of it. Returns the kept instructions in original order.
 */
function xaAirOptLicmKeep(selRev, need, acc) {
  if ((selRev === null)) {
    return acc;
  } else {
    const ins = head(selRev);
    const args = xaAirInstArgs(ins);
    const op = xaAirOptLicmOpstr(xaAirInstOp(ins));
    const dn = nth(0n, head(xaAirInstDsts(ins)));
    const free = (
      (!(al_eq(xaAirOptLicmOpClass(op), sym("load"))))
        ? (
          (!(al_eq(xaAirOptLicmOpClass(op), sym("tc-load"))))
            ? al_or(xaAirOptLicmNoVarsP(args), () => xaAirOptLicmFreeOpP(op))
            : null
        )
        : null
    );
    if ((al_truthy(free) && (!need.has(dn)))) {
      return xaAirOptLicmKeep(tail(selRev), need, acc);
    } else {
      return xaAirOptLicmKeep(tail(selRev), xaAirOptLicmAddFactUses(xaAirInstFacts(ins), xaAirOptLicmAddUses(args, need)), cons(ins, acc));
    }
  }
}

/** Name set of the destinations of a list of instructions. */
function xaAirOptLicmDstSet(insts, m) {
  if ((insts === null)) {
    return m;
  } else {
    return xaAirOptLicmDstSet(tail(insts), mapPut(m, nth(0n, head(xaAirInstDsts(head(insts)))), true));
  }
}

/** Copies the instructions of a block whose single destination is not in the hoisted set. */
/** @param {bigint} i @param {bigint} n */
function xaAirOptLicmDropInsts(insts, i, n, hs, acc, changed) {
  if ((i >= n)) {
    if (al_truthy(changed)) {
      return xaAirListToVec(reverse(acc));
    } else {
      return insts;
    }
  } else {
    const ins = al_vec_ref(insts, i);
    const dsts = xaAirInstDsts(ins);
    const hit = (pairp(dsts) && (al_bool((tail(dsts) === null)) && al_bool(hs.has(nth(0n, head(dsts))))));
    return xaAirOptLicmDropInsts(insts, al_wrap((i + 1n)), n, hs, (al_truthy(hit) ? acc : cons(ins, acc)), (al_truthy(changed) ? changed : hit));
  }
}

/** Removes hoisted instructions from every body block in the block -> instructions map. */
function xaAirOptLicmDropBlks(bids, bm, hs) {
  if ((bids === null)) {
    return bm;
  } else {
    const insts = (bm.get(head(bids)) ?? null);
    return xaAirOptLicmDropBlks(tail(bids), mapPut(bm, head(bids), xaAirOptLicmDropInsts(insts, 0n, al_len(insts), hs, null, null)), hs);
  }
}

/** Points the def-block entries of hoisted destinations at the preheader. */
function xaAirOptLicmMoveDefs(kept, pre, dm) {
  if ((kept === null)) {
    return dm;
  } else {
    return xaAirOptLicmMoveDefs(tail(kept), pre, mapPut(dm, nth(0n, head(xaAirInstDsts(head(kept)))), pre));
  }
}

/** Appends a list to the elements of a vector, returning a new vector. */
/** @param {bigint} i @param {bigint} n */
function xaAirOptLicmVecAppend(v, i, n, tail_2, acc) {
  if ((i >= n)) {
    return xaAirListToVec(xaRevPrepend(acc, tail_2));
  } else {
    return xaAirOptLicmVecAppend(v, al_wrap((i + 1n)), n, tail_2, cons(al_vec_ref(v, i), acc));
  }
}

/** Loop analysis for header `h`: `(bids pre ps sp mem bar)` with pre = preheader id, 'entry or nil (not transformable). */
function xaAirOptLicmLoopInfo(h, hm, predsM, rn, rpo, bm, blocks, blkidx, valtbl) {
  const body = xaAirOptLicmBodyWl((hm.get(h) ?? null), mapPut(new Map(), h, true), predsM, rn);
  const bids = xaAirOptLicmBodyOrder(rpo, body, null);
  const outs = xaAirOptLicmOutsidePreds((predsM.get(h) ?? null), body, null);
  const entryP = al_bool((h === 0n));
  const pre = (al_truthy(entryP) ? ((outs === null) ? sym("entry") : null) : ((pairp(outs) && (tail(outs) === null)) ? head(outs) : null));
  const sum_2 = xaAirOptLicmSummary(bids, bm, blocks, [null, null, null]);
  const hblk = al_vec_ref(blocks, h);
  const hname = xaAirBlkName(hblk);
  const latchArgs = xaAirOptLicmEdgeArgs((hm.get(h) ?? null), blocks, hname, null);
  const preArgs = (numberp(pre) ? xaAirOptLicmEdgeArgs([pre], blocks, hname, null) : null);
  const ps = (
    ((pre === null) || al_truthy(nth(2n, sum_2)))
      ? new Map()
      : xaAirOptLicmInvParams(xaAirBlkParams(hblk), 0n, latchArgs, preArgs, entryP, valtbl, new Map())
  );
  return [body, bids, (al_truthy(nth(2n, sum_2)) ? null : pre), ps, nth(0n, sum_2), nth(1n, sum_2)];
}

/** True when the preheader's terminator is an unconditional `jump` (so its only successor is the header). */
function xaAirOptLicmPreJumpP(pre, blocks) {
  if (al_eq(pre, sym("entry"))) {
    return true;
  } else {
    const term = xaAirBlkTerm(al_vec_ref(blocks, pre));
    return (al_bool((!(term === null))) && al_equal(xaAirOptLicmOpstr(xaAirTermOp(term)), "jump"));
  }
}

/** Processes one loop. State `gs` is (vec bm overrides entry-hoisted count); returns the updated state. */
function xaAirOptLicmOne(h, hm, predsM, rn, rpo, blocks, blkidx, valtbl, gs) {
  const bm = al_vec_ref(gs, 0n);
  const dm = al_vec_ref(gs, 1n);
  const li = xaAirOptLicmLoopInfo(h, hm, predsM, rn, rpo, bm, blocks, blkidx, valtbl);
  const pre = nth(2n, li);
  if ((pre === null)) {
    return gs;
  } else {
    const cx = xaAirOptLicmMkCx(nth(0n, li), dm, nth(3n, li), valtbl, blocks, nth(4n, li), nth(5n, li), xaAirOptLicmPreJumpP(pre, blocks));
    const st = xaAirOptLicmSelBlks(nth(1n, li), h, bm, blocks, cx, [null, new Map()]);
    const kept = xaAirOptLicmKeep(nth(0n, st), new Map(), null);
    if ((kept === null)) {
      return gs;
    } else {
      const hs = xaAirOptLicmDstSet(kept, new Map());
      const bm1 = xaAirOptLicmDropBlks(nth(1n, li), bm, hs);
      const cnt = al_wrap((al_vec_ref(gs, 3n) + xaListLen(kept)));
      if (al_eq(pre, sym("entry"))) {
        return [bm1, dm, kept, cnt];
      } else {
        const pv = (bm1.get(pre) ?? null);
        return [
          mapPut(bm1, pre, xaAirOptLicmVecAppend(pv, 0n, al_len(pv), kept, null)),
          xaAirOptLicmMoveDefs(kept, pre, dm),
          al_vec_ref(gs, 2n),
          cnt
        ];
      }
    }
  }
}

/** Runs xa-air-opt-licm-one over the headers (inner loops first, the entry loop last). */
function xaAirOptLicmLoops(hdrs, hm, predsM, rn, rpo, blocks, blkidx, valtbl, gs) {
  if ((hdrs === null)) {
    return gs;
  } else {
    return xaAirOptLicmLoops(tail(hdrs), hm, predsM, rn, rpo, blocks, blkidx, valtbl, xaAirOptLicmOne(head(hdrs), hm, predsM, rn, rpo, blocks, blkidx, valtbl, gs));
  }
}

/** Initial block -> instructions map. */
/** @param {bigint} b @param {bigint} nb */
function xaAirOptLicmBmInit(blocks, b, nb, bm) {
  if ((b >= nb)) {
    return bm;
  } else {
    return xaAirOptLicmBmInit(blocks, al_wrap((b + 1n)), nb, mapPut(bm, b, xaAirBlkInsts(al_vec_ref(blocks, b))));
  }
}

/** Rebuilds the block vector from the instruction map (blocks whose instructions did not change are reused). */
/** @param {bigint} b @param {bigint} nb */
function xaAirOptLicmBlksFromBm(blocks, b, nb, bm, acc) {
  if ((b >= nb)) {
    return reverse(acc);
  } else {
    const blk = al_vec_ref(blocks, b);
    const insts = (bm.get(b) ?? null);
    const nblk = (
      al_eq(insts, xaAirBlkInsts(blk))
        ? blk
        : xaAirMkBlk(
          xaAirBlkId(blk),
          xaAirBlkName(blk),
          xaAirBlkParams(blk),
          insts,
          xaAirBlkTerm(blk),
          xaAirBlkAttrs(blk)
        )
    );
    return xaAirOptLicmBlksFromBm(blocks, al_wrap((b + 1n)), nb, bm, cons(nblk, acc));
  }
}

/** Renames the old entry parameters to fresh names: returns `(new-params subst taken)`. */
function xaAirOptLicmRenameParams(params, valtbl, taken, subst, acc) {
  if ((params === null)) {
    return [reverse(acc), subst, taken];
  } else {
    const p = head(params);
    const pn = nth(0n, p);
    const nn = xaAirOptLicmFresh(pn, "_lh", 0n, valtbl, taken);
    return xaAirOptLicmRenameParams(tail(params), valtbl, mapPut(taken, nn, true), mapPut(subst, pn, [sym("var"), nn]), cons(cons(nn, tail(p)), acc));
  }
}

/** Variable operands passing each entry parameter unchanged (the new preheader's jump arguments). */
function xaAirOptLicmParamVars(params, acc) {
  if ((params === null)) {
    return reverse(acc);
  } else {
    return xaAirOptLicmParamVars(tail(params), cons([sym("var"), nth(0n, head(params))], acc));
  }
}

/**
 * Creates the entry preheader holding `kept`: the new block 0 takes the function parameters and jumps to the old
 * entry, whose parameters (and every use of them) are renamed. Returns the new block list.
 */
function xaAirOptLicmEntryPre(blks, kept, blkidx, valtbl) {
  const old = head(blks);
  const params = xaAirBlkParams(old);
  const rn = xaAirOptLicmRenameParams(params, valtbl, new Map(), new Map(), null);
  const renamed = xaAirMkBlk(
    xaAirBlkId(old),
    xaAirBlkName(old),
    nth(0n, rn),
    xaAirBlkInsts(old),
    xaAirBlkTerm(old),
    xaAirBlkAttrs(old)
  );
  const bv = xaAirListToVec(cons(renamed, tail(blks)));
  const sv = xaAirOptApplySubstBlks(bv, 0n, al_len(bv), nth(1n, rn), null);
  const pname = xaAirOptLicmFreshBlk("licm_pre", 0n, blkidx);
  const pterm = xaAirMkTerm(
    "jump",
    [[sym("blk-ref"), xaAirBlkName(old), xaAirOptLicmParamVars(params, null)]],
    null,
    null
  );
  const pblk = xaAirMkBlk(-1n, pname, params, xaAirListToVec(kept), pterm, null);
  return cons(pblk, xaAirOptLicmVecToList(sv, al_wrap((al_len(sv) - 1n)), null));
}

/** Converts a vector to a list. */
/** @param {bigint} i */
function xaAirOptLicmVecToList(v, i, acc) {
  if ((i < 0n)) {
    return acc;
  } else {
    return xaAirOptLicmVecToList(v, al_wrap((i - 1n)), cons(al_vec_ref(v, i), acc));
  }
}

/** Full analysis and rewrite of a multi-block function known to contain a retreating edge. */
function xaAirOptLicmRun(fn, blocks, blkidx, valtbl) {
  const nb = al_len(blocks);
  const pri = xaAirOptBlksPri(blocks, blkidx);
  const predsM = nth(0n, pri);
  const rpo = nth(1n, pri);
  const idom = nth(2n, pri);
  const hm = xaAirOptLicmBackedges(rpo, blocks, blkidx, idom, new Map());
  if ((al_len(hm) === 0n)) {
    return fn;
  } else {
    const rn = xaAirOptBuildRpoNum(rpo, 0n, new Map());
    const gs = xaAirOptLicmLoops(xaAirOptLicmHeaders(rpo, hm, null), hm, predsM, rn, rpo, blocks, blkidx, valtbl, [xaAirOptLicmBmInit(blocks, 0n, nb, new Map()), new Map(), null, 0n]);
    if ((al_vec_ref(gs, 3n) === 0n)) {
      return fn;
    } else {
      const blks = xaAirOptLicmBlksFromBm(blocks, 0n, nb, al_vec_ref(gs, 0n), null);
      const blks2 = (
        (al_vec_ref(gs, 2n) === null)
          ? blks
          : xaAirOptLicmEntryPre(blks, al_vec_ref(gs, 2n), blkidx, valtbl)
      );
      return xaAirOptRebuildFn(fn, xaAirListToVec(blks2));
    }
  }
}

/**
 * Public AIR-L LICM entry point: hoists loop-invariant, speculation-safe instructions into loop preheaders.
 * Returns the input function unchanged when nothing moves; skips handler and `h.case` functions entirely.
 */
function xaAirOptLicmFn(fn) {
  const blocks = xaAirFnBlocks(fn);
  const nb = (vecp(blocks) ? al_len(blocks) : 0n);
  const blkidx = xaAirFnBlkidx(fn);
  if ((nb <= 1n)) {
    return fn;
  } else if ((blkidx === null)) {
    return fn;
  } else if ((!(al_truthy(xaAirOptLicmHasRetreatP(blocks, 0n, nb, blkidx))))) {
    return fn;
  } else if (al_truthy(xaAirOptHasHandlerP(blocks, 0n, nb))) {
    return fn;
  } else if (al_truthy(xaAirOptRpoHasHcaseP(xaAirOptLicmIota(0n, nb, null), blocks))) {
    return fn;
  } else {
    return xaAirOptLicmRun(fn, blocks, blkidx, xaAirFnValtbl(fn));
  }
}

/** Block id list `[i, n)` in descending construction order (reversed back to ascending). */
/** @param {bigint} i @param {bigint} n */
function xaAirOptLicmIota(i, n, acc) {
  if ((i >= n)) {
    return reverse(acc);
  } else {
    return xaAirOptLicmIota(al_wrap((i + 1n)), n, cons(i, acc));
  }
}

/** Applies xa-air-opt-licm-fn to every function of an AIR-L module record (verification is the caller's job). */
function xaAirOptLicmMod(lmod) {
  return xaAirMkMod(
    xaAirModName(lmod),
    xaAirModData(lmod),
    xaAirOptLicmFns(xaAirModFuncs(lmod), null),
    xaAirModAttrs(lmod)
  );
}

/** Tail-recursive function-list loop backing xa-air-opt-licm-mod. */
function xaAirOptLicmFns(fns, acc) {
  if ((fns === null)) {
    return reverse(acc);
  } else {
    return xaAirOptLicmFns(tail(fns), cons(xaAirOptLicmFn(head(fns)), acc));
  }
}

/** Self-test assertion: nil on pass, the check name on failure. */
function xaAirOptLicmStCheck(ok, name) {
  if (al_truthy(ok)) {
    return null;
  } else {
    return name;
  }
}

/** Failing check names of a self-test result list, in order. */
function xaAirOptLicmStFails(xs, acc) {
  if ((xs === null)) {
    return reverse(acc);
  } else if ((head(xs) === null)) {
    return xaAirOptLicmStFails(tail(xs), acc);
  } else {
    return xaAirOptLicmStFails(tail(xs), cons(head(xs), acc));
  }
}

/** Function record named `fname` in a module's function list, or nil. */
function xaAirOptLicmStFindFnLoop(fns, fname) {
  if ((fns === null)) {
    return null;
  } else if (al_equal(xaAirFnName(head(fns)), fname)) {
    return head(fns);
  } else {
    return xaAirOptLicmStFindFnLoop(tail(fns), fname);
  }
}

/** Function record named `fname` in an AIR module, or nil. */
function xaAirOptLicmStFindFn(mod, fname) {
  return xaAirOptLicmStFindFnLoop(xaAirModFuncs(mod), fname);
}

/** True when an instruction vector defines `dn`. */
/** @param {bigint} i @param {bigint} n */
function xaAirOptLicmStInstsDefP(insts, i, n, dn) {
  if ((i >= n)) {
    return null;
  } else if (al_truthy(xaAirOptLicmParamHasP(xaAirInstDsts(al_vec_ref(insts, i)), dn))) {
    return true;
  } else {
    return xaAirOptLicmStInstsDefP(insts, al_wrap((i + 1n)), n, dn);
  }
}

/** Name of the block defining SSA value `dn` (parameter or instruction) among blocks `b..nb-1`, or nil. */
/** @param {bigint} b @param {bigint} nb */
function xaAirOptLicmStDefLoop(blocks, b, nb, dn) {
  if ((b >= nb)) {
    return null;
  } else {
    const blk = al_vec_ref(blocks, b);
    const insts = xaAirBlkInsts(blk);
    if ((al_truthy(xaAirOptLicmParamHasP(xaAirBlkParams(blk), dn)) ||
      al_truthy(xaAirOptLicmStInstsDefP(insts, 0n, al_len(insts), dn)))) {
      return xaAirBlkName(blk);
    } else {
      return xaAirOptLicmStDefLoop(blocks, al_wrap((b + 1n)), nb, dn);
    }
  }
}

/** Name of the block defining SSA value `dn` in a function, or nil. */
function xaAirOptLicmStDefBlk(fn, dn) {
  const blocks = xaAirFnBlocks(fn);
  return xaAirOptLicmStDefLoop(blocks, 0n, al_len(blocks), dn);
}

/** Positive fixtures: simple, entry-header, nested, constant-divisor, header-load and fixnum-bits hoisting. */
function xaAirOptLicmStPosSrc() {
  return ("  (func licm_simple ((n i64) (k i64)) -> (i64)\n" + "    (attrs (effects trap div))\n" + "    (block entry ((n i64) (k i64))\n" + "      (= (k3 i64) (l.mul k (i 3)))\n" + "      (jump (hdr (i 0) (i 0))))\n" + "    (block hdr ((i i64) (acc i64)) (attrs loop-header)\n" + "      (= (kk i64) (l.mul k (i 7)))\n" + "      (= (c b1) (l.lt i n))\n" + "      (br c body done))\n" + "    (block body ()\n" + "      (= (t1 i64) (l.add kk k3))\n" + "      (= (q5 i64) (l.sdiv t1 (i 5)))\n" + "      (= (t2 i64) (l.add acc q5))\n" + "      (= (i2 i64) (l.add i (i 1)))\n" + "      (jump (hdr i2 t2)))\n" + "    (block done ()\n" + "      (ret acc)))\n" + "  (func licm_entry ((i i64) (n i64) (a i64) (acc i64)) -> (i64)\n" + "    (attrs (effects div))\n" + "    (block entry ((i i64) (n i64) (a i64) (acc i64)) (attrs loop-header)\n" + "      (= (c b1) (l.lt i n))\n" + "      (br c body done))\n" + "    (block body ()\n" + "      (= (a2 i64) (l.mul a a))\n" + "      (= (a3 i64) (l.add a2 (i 5)))\n" + "      (= (s i64) (l.add acc a3))\n" + "      (= (i2 i64) (l.add i (i 1)))\n" + "      (jump (entry i2 n a s)))\n" + "    (block done ()\n" + "      (ret acc)))\n" + "  (func licm_nested ((n i64) (m i64) (k i64)) -> (i64)\n" + "    (attrs (effects div))\n" + "    (block entry ((n i64) (m i64) (k i64))\n" + "      (jump (oh (i 0) (i 0))))\n" + "    (block oh ((i i64) (acc i64)) (attrs loop-header)\n" + "      (= (c b1) (l.lt i n))\n" + "      (br c opre done))\n" + "    (block opre ()\n" + "      (jump (ih (i 0) acc)))\n" + "    (block ih ((j i64) (acc2 i64)) (attrs loop-header)\n" + "      (= (c2 b1) (l.lt j m))\n" + "      (br c2 ibody olatch))\n" + "    (block ibody ()\n" + "      (= (kk i64) (l.mul k (i 9)))\n" + "      (= (ik i64) (l.mul i kk))\n" + "      (= (s i64) (l.add acc2 ik))\n" + "      (= (j2 i64) (l.add j (i 1)))\n" + "      (jump (ih j2 s)))\n" + "    (block olatch ()\n" + "      (= (i2 i64) (l.add i (i 1)))\n" + "      (jump (oh i2 acc2)))\n" + "    (block done ()\n" + "      (ret acc)))\n" + "  (func licm_load ((p ptr) (n i64)) -> (i64)\n" + "    (attrs (effects read div))\n" + "    (block entry ((p ptr) (n i64))\n" + "      (jump (hdr (i 0) (i 0))))\n" + "    (block hdr ((i i64) (acc i64)) (attrs loop-header)\n" + "      (= (ln i64) (l.load (type i64) p (i 8)))\n" + "      (= (q ptr) (l.ptr.add p (i 16)))\n" + "      (= (c b1) (l.lt i ln))\n" + "      (br c body done))\n" + "    (block body ()\n" + "      (= (w i64) (l.load (type i64) q (i 0)))\n" + "      (= (s i64) (l.add acc w))\n" + "      (= (i2 i64) (l.add i (i 1)))\n" + "      (jump (hdr i2 s)))\n" + "    (block done ()\n" + "      (ret acc)))\n");
}

/** Negative fixtures: guarded/zero division, loads across a store or call, missing preheader, GC-moved pointer bits. */
function xaAirOptLicmStNegSrc() {
  return ("  (func helper ((x val)) -> (val) (attrs (effects alloc move hp) (caps))\n" + "    (block entry ((x val)) (= (c val) (h.cons x x)) (ret c)))\n" + "  (func licm_div ((n i64) (d i64)) -> (i64)\n" + "    (attrs (effects trap div))\n" + "    (block entry ((n i64) (d i64))\n" + "      (jump (hdr (i 0) (i 0))))\n" + "    (block hdr ((i i64) (acc i64)) (attrs loop-header)\n" + "      (= (c b1) (l.lt i n))\n" + "      (br c chk done))\n" + "    (block chk ()\n" + "      (= (nz b1) (l.ne d (i 0)))\n" + "      (br nz dv skip))\n" + "    (block dv ()\n" + "      (= (qd i64) (l.sdiv n d))\n" + "      (= (q0 i64) (l.sdiv n (i 0)))\n" + "      (= (s i64) (l.add qd q0))\n" + "      (jump (lt s)))\n" + "    (block skip ()\n" + "      (jump (lt acc)))\n" + "    (block lt ((a2 i64))\n" + "      (= (i2 i64) (l.add i (i 1)))\n" + "      (jump (hdr i2 a2)))\n" + "    (block done ()\n" + "      (ret acc)))\n" + "  (func licm_store ((p ptr) (n i64)) -> (i64)\n" + "    (attrs (effects read write div))\n" + "    (block entry ((p ptr) (n i64))\n" + "      (jump (hdr (i 0))))\n" + "    (block hdr ((i i64)) (attrs loop-header)\n" + "      (= (ln i64) (l.load (type i64) p (i 8)))\n" + "      (= (c b1) (l.lt i ln))\n" + "      (br c body done))\n" + "    (block body ()\n" + "      (l.store (type i64) p (i 8) i)\n" + "      (= (i2 i64) (l.add i (i 1)))\n" + "      (jump (hdr i2)))\n" + "    (block done ()\n" + "      (ret i)))\n" + "  (func licm_call ((x val) (fx val (fix)) (n i64)) -> (i64)\n" + "    (attrs (effects read alloc move hp trap div))\n" + "    (block entry ((x val) (fx val (fix)) (n i64))\n" + "      (jump (hdr (i 0) (i 0))))\n" + "    (block hdr ((i i64) (acc i64)) (attrs loop-header)\n" + "      (= (ln i64) (l.load (type i64) x (i 7)))\n" + "      (= (c b1) (l.lt i n))\n" + "      (br c body done))\n" + "    (block body ()\n" + "      (= (xb i64) (l.val.bits x))\n" + "      (= (xm i64) (l.and xb (i 4095)))\n" + "      (= (fb i64) (l.val.bits fx))\n" + "      (= (fm i64) (l.sar fb (i 3)))\n" + "      (= (r val) (call helper x))\n" + "      (= (s1 i64) (l.add acc xm))\n" + "      (= (s2 i64) (l.add s1 fm))\n" + "      (= (s i64) (l.add s2 ln))\n" + "      (= (i2 i64) (l.add i (i 1)))\n" + "      (jump (hdr i2 s)))\n" + "    (block done ()\n" + "      (ret acc)))\n" + "  (func licm_nopre ((n i64) (k i64) (f b1)) -> (i64)\n" + "    (attrs (effects div))\n" + "    (block entry ((n i64) (k i64) (f b1))\n" + "      (br f a b))\n" + "    (block a ()\n" + "      (jump (hdr (i 0))))\n" + "    (block b ()\n" + "      (jump (hdr (i 1))))\n" + "    (block hdr ((i i64)) (attrs loop-header)\n" + "      (= (kk i64) (l.mul k (i 7)))\n" + "      (= (i2 i64) (l.add i kk))\n" + "      (= (c b1) (l.lt i2 n))\n" + "      (br c (hdr i2) done))\n" + "    (block done ()\n" + "      (ret i)))\n");
}

/**
 * Round-2 regression fixtures: narrow divisors that truncate to zero, a hoisted `len-of` fact whose referent is a
 * free re-tag, and an all-immediate header load ahead of a variable header load.
 */
function xaAirOptLicmStR2Src() {
  return ("  (func licm_divw ((x8 i8) (x16 i16) (x32 i32) (x64 i64) (n i64)) -> (i64)\n" + "    (attrs (effects trap div))\n" + "    (block entry ((x8 i8) (x16 i16) (x32 i32) (x64 i64) (n i64))\n" + "      (jump (hdr (i 0))))\n" + "    (block hdr ((i i64)) (attrs loop-header)\n" + "      (= (c b1) (l.lt i n))\n" + "      (br c body done))\n" + "    (block body ()\n" + "      (= (q8 i8) (l.sdiv x8 (i 256)))\n" + "      (= (q16 i16) (l.udiv x16 (i 65536)))\n" + "      (= (q32 i32) (l.srem x32 (i 4294967296)))\n" + "      (= (q8n i8) (l.urem x8 (i -256)))\n" + "      (= (q8ok i8) (l.sdiv x8 (i 3)))\n" + "      (= (q64ok i64) (l.sdiv x64 (i 4294967296)))\n" + "      (= (i2 i64) (l.add i (i 1)))\n" + "      (jump (hdr i2)))\n" + "    (block done ()\n" + "      (ret i)))\n" + "  (func licm_lenof ((x val) (k i64) (n i64)) -> (i64)\n" + "    (attrs (effects div))\n" + "    (block entry ((x val) (k i64) (n i64))\n" + "      (jump (hdr (i 0))))\n" + "    (block hdr ((i i64)) (attrs loop-header)\n" + "      (= (c b1) (l.lt i n))\n" + "      (br c body done))\n" + "    (block body ()\n" + "      (= (xb i64) (l.val.bits x))\n" + "      (= (y i64) (l.and k (i 7)) (facts (len-of xb)))\n" + "      (= (i2 i64) (l.add i y))\n" + "      (jump (hdr i2)))\n" + "    (block done ()\n" + "      (ret i)))\n" + "  (func licm_ldimm ((p ptr) (n i64)) -> (i64)\n" + "    (attrs (effects read div))\n" + "    (block entry ((p ptr) (n i64))\n" + "      (jump (hdr (i 0))))\n" + "    (block hdr ((i i64)) (attrs loop-header)\n" + "      (= (g i64) (l.load (type i64) (data licm_d) (i 0)))\n" + "      (= (ln i64) (l.load (type i64) p (i 8)))\n" + "      (= (c b1) (l.lt i ln))\n" + "      (br c body done))\n" + "    (block body ()\n" + "      (= (i2 i64) (l.add i (i 1)))\n" + "      (jump (hdr i2)))\n" + "    (block done ()\n" + "      (ret i)))\n");
}

/** Parses, hoists and verifies the privileged fixture module, returning `(fn-or-nil verify-ok)` lookups by name. */
function xaAirOptLicmStMod() {
  const src = ("(air-module licm_st (attrs privileged) (data licm_d string \"abcdefgh\")\n" + (xaAirOptLicmStPosSrc() + (xaAirOptLicmStNegSrc() + (xaAirOptLicmStR2Src() + ")\n"))));
  const pr = xaAirParseStr(src);
  if (al_truthy(xaAirErrP(pr))) {
    return null;
  } else {
    const m = xaAirOptLicmMod(tail(pr));
    const v0 = xaAirVerifyModOpts(tail(pr), true);
    const v1 = xaAirVerifyModOpts(m, true);
    return [m, al_bool((!(head(v0) === null))), al_bool((!(head(v1) === null)))];
  }
}

/** True when SSA value `dn` of function `fname` is defined in a block named `bname` (nil `bname`: any block 0). */
function xaAirOptLicmStAtP(m, fname, dn, bname) {
  const fn = xaAirOptLicmStFindFn(m, fname);
  return (
    al_bool((!(fn === null))) &&
    al_equal(xaAirOptLicmStDefBlk(fn, dn), ((bname === null) ? xaAirBlkName(al_vec_ref(xaAirFnBlocks(fn), 0n)) : bname))
  );
}

/**
 * Round-2 checks over the transformed module `m`: truncated-zero divisors stay, non-zero ones move, a `len-of`
 * referent moves with its user, and an immediate header load stays ordered before the variable load it precedes.
 */
function xaAirOptLicmStR2Checks(m) {
  return [
    xaAirOptLicmStCheck(xaAirOptLicmStAtP(m, "licm_divw", "q8", "body"), "licm-div-i8-256"),
    xaAirOptLicmStCheck(xaAirOptLicmStAtP(m, "licm_divw", "q16", "body"), "licm-div-i16-65536"),
    xaAirOptLicmStCheck(xaAirOptLicmStAtP(m, "licm_divw", "q32", "body"), "licm-div-i32-2^32"),
    xaAirOptLicmStCheck(xaAirOptLicmStAtP(m, "licm_divw", "q8n", "body"), "licm-div-i8-neg256"),
    xaAirOptLicmStCheck(xaAirOptLicmStAtP(m, "licm_divw", "q8ok", "entry"), "licm-div-i8-3"),
    xaAirOptLicmStCheck(xaAirOptLicmStAtP(m, "licm_divw", "q64ok", "entry"), "licm-div-i64-2^32"),
    xaAirOptLicmStCheck(xaAirOptLicmStAtP(m, "licm_lenof", "y", "entry"), "licm-lenof-user"),
    xaAirOptLicmStCheck(xaAirOptLicmStAtP(m, "licm_lenof", "xb", "entry"), "licm-lenof-referent"),
    xaAirOptLicmStCheck(xaAirOptLicmStAtP(m, "licm_ldimm", "g", "entry"), "licm-ldimm-kept"),
    xaAirOptLicmStCheck(xaAirOptLicmStAtP(m, "licm_ldimm", "ln", "entry"), "licm-ldimm-next")
  ];
}

/**
 * Runs the LICM self-test: positive hoists land in the expected preheaders, every negative stays put, and the
 * transformed module passes the privileged AIR verifier. Returns nil on success or a list of failing check names.
 */
function xaAirOptLicmSelftest() {
  const r = xaAirOptLicmStMod();
  if ((r === null)) {
    return ["licm-parse"];
  } else {
    const m = nth(0n, r);
    const entryFn = xaAirOptLicmStFindFn(m, "licm_entry");
    const checks = [
      xaAirOptLicmStCheck(nth(1n, r), "licm-fixture-verify"),
      xaAirOptLicmStCheck(nth(2n, r), "licm-out-verify"),
      xaAirOptLicmStCheck(xaAirOptLicmStAtP(m, "licm_simple", "kk", "entry"), "licm-simple-kk"),
      xaAirOptLicmStCheck(xaAirOptLicmStAtP(m, "licm_simple", "t1", "entry"), "licm-simple-t1"),
      xaAirOptLicmStCheck(xaAirOptLicmStAtP(m, "licm_simple", "q5", "entry"), "licm-simple-div5"),
      xaAirOptLicmStCheck(xaAirOptLicmStAtP(m, "licm_simple", "c", "hdr"), "licm-simple-b1-stays"),
      xaAirOptLicmStCheck(xaAirOptLicmStAtP(m, "licm_simple", "i2", "body"), "licm-simple-iv-stays"),
      xaAirOptLicmStCheck(xaAirOptLicmStAtP(m, "licm_entry", "a3", null), "licm-entry-a3"),
      xaAirOptLicmStCheck((
        al_bool((!(entryFn === null))) &&
        al_bool((!(al_equal(xaAirBlkName(al_vec_ref(xaAirFnBlocks(entryFn), 0n)), "entry"))))
      ), "licm-entry-preheader"),
      xaAirOptLicmStCheck(xaAirOptLicmStAtP(m, "licm_nested", "kk", "entry"), "licm-nested-outer"),
      xaAirOptLicmStCheck(xaAirOptLicmStAtP(m, "licm_nested", "ik", "opre"), "licm-nested-inner"),
      xaAirOptLicmStCheck(xaAirOptLicmStAtP(m, "licm_load", "ln", "entry"), "licm-load-hdr"),
      xaAirOptLicmStCheck(xaAirOptLicmStAtP(m, "licm_load", "q", "entry"), "licm-ptr-add"),
      xaAirOptLicmStCheck(xaAirOptLicmStAtP(m, "licm_load", "w", "body"), "licm-load-body-stays"),
      xaAirOptLicmStCheck(xaAirOptLicmStAtP(m, "licm_div", "qd", "dv"), "licm-div-guarded"),
      xaAirOptLicmStCheck(xaAirOptLicmStAtP(m, "licm_div", "q0", "dv"), "licm-div-zero"),
      xaAirOptLicmStCheck(xaAirOptLicmStAtP(m, "licm_store", "ln", "hdr"), "licm-load-store"),
      xaAirOptLicmStCheck(xaAirOptLicmStAtP(m, "licm_call", "ln", "hdr"), "licm-load-call"),
      xaAirOptLicmStCheck(xaAirOptLicmStAtP(m, "licm_call", "xm", "body"), "licm-gc-ptr-bits"),
      xaAirOptLicmStCheck(xaAirOptLicmStAtP(m, "licm_call", "fm", "entry"), "licm-gc-fix-bits"),
      xaAirOptLicmStCheck(xaAirOptLicmStAtP(m, "licm_nopre", "kk", "hdr"), "licm-no-preheader")
    ];
    return xaAirOptLicmStFails(append(checks, xaAirOptLicmStR2Checks(m)), null);
  }
}

