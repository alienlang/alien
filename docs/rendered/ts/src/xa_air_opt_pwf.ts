// [Alien pure view (ts) | 72 fns, 0 structs | 0 effectful]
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

/** Container kind of an inline FBIP slow-path routine (the cold callee of a fused update site), else nil. */
export function xaAirPwfRtKind(rtn: unknown): unknown {
  if ((!stringp(rtn))) {
    return null;
  } else if (al_equal(rtn, "rt_fbip_i64_vec_set")) {
    return sym("i64");
  } else if (al_equal(rtn, "rt_fbip_f64_vec_set")) {
    return sym("f64");
  } else if (al_equal(rtn, "rt_fbip_i32_vec_set")) {
    return sym("i32");
  } else if (al_equal(rtn, "rt_fbip_f32_vec_set")) {
    return sym("f32");
  } else if (al_equal(rtn, "rt_fbip_u8_vec_set")) {
    return sym("u8");
  } else if (al_truthy(stringEqAt(rtn, 0n, "rt_fbip_strbuf_push_"))) {
    return sym("strbuf");
  } else {
    return null;
  }
}

/** Header subtag (`header & 248`) of a container kind. */
export function xaAirPwfSubtag(k: unknown): unknown {
  if (al_eq(k, sym("f64"))) {
    return 56n;
  } else if (al_eq(k, sym("f32"))) {
    return 88n;
  } else if (al_eq(k, sym("i64"))) {
    return 136n;
  } else if (al_eq(k, sym("i32"))) {
    return 184n;
  } else if (al_eq(k, sym("u8"))) {
    return 248n;
  } else if (al_eq(k, sym("strbuf"))) {
    return 208n;
  } else {
    return -1n;
  }
}

/** Opcode string of an instruction (ops may be strings or symbols). */
export function xaAirPwfOp(ins: unknown): unknown {
  const o = xaAirInstOp(ins);
  if (stringp(o)) {
    return o;
  } else {
    return al_str(o);
  }
}

/** Single destination name of an instruction, else nil. */
export function xaAirPwfDst(ins: unknown): unknown {
  const ds = xaAirInstDsts(ins);
  if ((pairp(ds) && (tail(ds) === null))) {
    return xaAirVDstName(head(ds));
  } else {
    return null;
  }
}

/** SSA name of a `var` operand, else nil. */
export function xaAirPwfVar(op: unknown): unknown {
  if (al_eq(xaAirVOpTag(op), sym("var"))) {
    return xaAirVOpArg1(op);
  } else {
    return null;
  }
}

/** True when operand `op` is the immediate integer `k`. */
export function xaAirPwfImmP(op: unknown, k: unknown): unknown {
  return (al_eq(xaAirVOpTag(op), sym("imm-i")) && al_equal(xaAirVOpArg1(op), k));
}

/**
 * Instructions that leave every proof intact: pure value computation, loads (including thread-context reads),
 * plain stores and the inline ownership probes. Nothing here calls, allocates, reaches a GC safepoint, changes the
 * thread context or an arena, or returns abnormally except by a noreturn trap.
 */
export function xaAirPwfSafeOpP(op: unknown): unknown {
  return (
    al_equal(op, "h.const") ||
    (
      al_equal(op, "h.refine") ||
      (
        al_equal(op, "l.add") ||
        (
          al_equal(op, "l.sub") ||
          (
            al_equal(op, "l.mul") ||
            (
              al_equal(op, "l.and") ||
              (
                al_equal(op, "l.or") ||
                (
                  al_equal(op, "l.xor") ||
                  (
                    al_equal(op, "l.shl") ||
                    (
                      al_equal(op, "l.shr") ||
                      (
                        al_equal(op, "l.sar") ||
                        (
                          al_equal(op, "l.neg") ||
                          (
                            al_equal(op, "l.not") ||
                            (
                              al_equal(op, "l.add.ovf") ||
                              (
                                al_equal(op, "l.sub.ovf") ||
                                (
                                  al_equal(op, "l.mul.ovf") ||
                                  (
                                    al_equal(op, "l.add.c") ||
                                    (
                                      al_equal(op, "l.sub.c") ||
                                      (
                                        al_equal(op, "l.mulh") ||
                                        (
                                          al_equal(op, "l.umulh") ||
                                          (
                                            al_equal(op, "l.sdiv") ||
                                            (
                                              al_equal(op, "l.srem") ||
                                              (
                                                al_equal(op, "l.udiv") ||
                                                (
                                                  al_equal(op, "l.urem") ||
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
                                                                        al_equal(op, "l.select") ||
                                                                        (
                                                                          al_equal(op, "l.copy") ||
                                                                          (
                                                                            al_equal(op, "l.load") ||
                                                                            (
                                                                              al_equal(op, "l.loadx") ||
                                                                              (
                                                                                al_equal(op, "l.load.imm") ||
                                                                                (
                                                                                  al_equal(op, "l.tc.load") ||
                                                                                  (
                                                                                    al_equal(op, "l.store") ||
                                                                                    (
                                                                                      al_equal(op, "l.storex") ||
                                                                                      (
                                                                                        al_equal(op, "l.fix.word") ||
                                                                                        (
                                                                                          al_equal(op, "l.val.bits") ||
                                                                                          (
                                                                                            al_equal(op, "l.tag") ||
                                                                                            (
                                                                                              al_equal(op, "l.untag") ||
                                                                                              (
                                                                                                al_equal(op, "l.i64.to.ptr") ||
                                                                                                (
                                                                                                  al_equal(op, "l.ptr.to.i64") ||
                                                                                                  (
                                                                                                    al_equal(op, "l.ptr.add") ||
                                                                                                    (
                                                                                                      al_equal(op, "l.trunc") ||
                                                                                                      (
                                                                                                        al_equal(op, "l.zext") ||
                                                                                                        (
                                                                                                          al_equal(op, "l.sext") ||
                                                                                                          (
                                                                                                            al_equal(op, "l.fadd") ||
                                                                                                            (
                                                                                                              al_equal(op, "l.fsub") ||
                                                                                                              (
                                                                                                                al_equal(op, "l.fmul") ||
                                                                                                                (
                                                                                                                  al_equal(op, "l.fdiv") ||
                                                                                                                  (
                                                                                                                    al_equal(op, "l.fsqrt") ||
                                                                                                                    (
                                                                                                                      al_equal(op, "l.fma") ||
                                                                                                                      (
                                                                                                                        al_equal(op, "l.fmsub") ||
                                                                                                                        (
                                                                                                                          al_equal(op, "l.fcmp") ||
                                                                                                                          (
                                                                                                                            al_equal(op, "l.cvt.i64.f64") ||
                                                                                                                            (
                                                                                                                              al_equal(op, "l.cvt.f64.i64") ||
                                                                                                                              (
                                                                                                                                al_equal(op, "l.cvt.f32.f64") ||
                                                                                                                                (
                                                                                                                                  al_equal(op, "l.cvt.f64.f32") ||
                                                                                                                                  (
                                                                                                                                    al_equal(op, "l.bitcast") ||
                                                                                                                                    (
                                                                                                                                      al_equal(op, "l.bits.f64") ||
                                                                                                                                      (
                                                                                                                                        al_equal(op, "l.f64.bits") ||
                                                                                                                                        (
                                                                                                                                          al_equal(op, "l.clz") ||
                                                                                                                                          (
                                                                                                                                            al_equal(op, "l.ctz") ||
                                                                                                                                            (
                                                                                                                                              al_equal(op, "l.popcnt") ||
                                                                                                                                              (al_equal(op, "l.bswap") || (al_equal(op, "l.rotr32") || al_equal(op, "l.nop")))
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

/** True when instruction `ins` keeps every proof: an allowlisted op, or one of the inline TC-window probes. */
export function xaAirPwfSafeInstP(ins: unknown): unknown {
  const op = xaAirPwfOp(ins);
  if (al_equal(op, "call.rt")) {
    const rtn = xaAirVCalleeName(xaAirInstArgs(ins));
    return (
      al_bool((xaListLen(xaAirInstArgs(ins)) === 2n)) &&
      (al_equal(rtn, "rt_w1d_vec_writable") || al_equal(rtn, "rt_w1d_in_nursery"))
    );
  } else {
    return xaAirPwfSafeOpP(op);
  }
}

/** Increment the use count of SSA name `n` in map `m`. */
export function xaAirPwfBump(m: unknown, n: unknown): unknown {
  const c = (m.get(n) ?? null);
  return mapPut(m, n, ((c === null) ? 1n : al_wrap((c + 1n))));
}

/**
 * Count every `var` use in an operand worklist `stk` into map `m` (nested block-reference arguments, switch arms
 * and any other list form included, so a count is never low).
 */
export function xaAirPwfUseStk(stk: unknown, m: unknown): unknown {
  if ((stk === null)) {
    return m;
  } else {
    const o = head(stk);
    if ((!pairp(o))) {
      return xaAirPwfUseStk(tail(stk), m);
    } else if ((al_eq(head(o), sym("var")) && pairp(tail(o)))) {
      return xaAirPwfUseStk(tail(stk), xaAirPwfBump(m, nth(1n, o)));
    } else {
      return xaAirPwfUseStk(xaAppendFast(o, tail(stk)), m);
    }
  }
}

/** Use counts of the instructions `i..n-1` of one block into map `m`. */
export function xaAirPwfUseInsts(insts: unknown, i: unknown, n: unknown, m: unknown): unknown {
  if ((i >= n)) {
    return m;
  } else {
    return xaAirPwfUseInsts(insts, al_wrap((i + 1n)), n, xaAirPwfUseStk(xaAirInstArgs(xaAirVInstAt(insts, i)), m));
  }
}

/** Use counts (instruction and terminator operands) of the blocks `b..nb-1` into map `m`. */
export function xaAirPwfUses(blocks: unknown, b: unknown, nb: unknown, m: unknown): unknown {
  if ((b >= nb)) {
    return m;
  } else {
    const blk = al_vec_ref(blocks, b);
    const insts = xaAirBlkInsts(blk);
    const m1 = xaAirPwfUseInsts(insts, 0n, xaAirVNinsts(insts), m);
    const term = xaAirBlkTerm(blk);
    return xaAirPwfUses(blocks, al_wrap((b + 1n)), nb, ((term === null) ? m1 : xaAirPwfUseStk(xaAirTermArgs(term), m1)));
  }
}

/** Map every instruction destination of the blocks `b..nb-1` to `(block-index . instruction)`. */
export function xaAirPwfDefs(blocks: unknown, b: unknown, nb: unknown, insts: unknown, i: unknown, m: unknown): unknown {
  if ((i < xaAirVNinsts(insts))) {
    const ins = xaAirVInstAt(insts, i);
    const d = xaAirPwfDst(ins);
    return xaAirPwfDefs(blocks, b, nb, insts, al_wrap((i + 1n)), ((d === null) ? m : mapPut(m, d, cons(al_wrap((b - 1n)), ins))));
  } else if ((b >= nb)) {
    return m;
  } else {
    return xaAirPwfDefs(blocks, al_wrap((b + 1n)), nb, xaAirBlkInsts(al_vec_ref(blocks, b)), 0n, m);
  }
}

/** Defining instruction of the SSA name in operand `op` when its opcode is `want`, else nil. */
export function xaAirPwfDefOf(op: unknown, want: unknown, defs: unknown): unknown {
  const n = xaAirPwfVar(op);
  const d = ((n === null) ? null : (defs.get(n) ?? null));
  if ((pairp(d) && al_equal(xaAirPwfOp(tail(d)), want))) {
    return tail(d);
  } else {
    return null;
  }
}

/**
 * Record every `blk-ref` target named anywhere in operand worklist `stk` as irregular (reached by a transfer this
 * pass does not model, so it never carries a proof).
 */
export function xaAirPwfIrrStk(stk: unknown, blkidx: unknown, m: unknown): unknown {
  if ((stk === null)) {
    return m;
  } else {
    const o = head(stk);
    if ((!pairp(o))) {
      return xaAirPwfIrrStk(tail(stk), blkidx, m);
    } else if (al_eq(head(o), sym("blk-ref"))) {
      const t0 = (blkidx.get(xaAirVOpArg1(o)) ?? null);
      return xaAirPwfIrrStk(cons(nth(2n, o), tail(stk)), blkidx, ((t0 === null) ? m : mapPut(m, t0, true)));
    } else {
      return xaAirPwfIrrStk(xaAppendFast(o, tail(stk)), blkidx, m);
    }
  }
}

/** Regular `jump`/`br` edges of block `b` as `(target-index arm args)` (arm 0 = jump, 1/2 = br true/false), or nil. */
export function xaAirPwfEdges(term: unknown, b: unknown, blkidx: unknown): unknown {
  const top = ((term === null) ? "" : al_str(xaAirTermOp(term)));
  const targs = ((term === null) ? null : xaAirTermArgs(term));
  if ((al_equal(top, "jump") &&
    pairp(targs) &&
    (tail(targs) === null) &&
    al_eq(xaAirVOpTag(head(targs)), sym("blk-ref")))) {
    return [[(blkidx.get(xaAirVOpArg1(head(targs))) ?? null), 0n, xaAirVOpArg2(head(targs))]];
  } else if ((al_equal(top, "br") &&
    (xaListLen(targs) === 3n) &&
    al_eq(xaAirVOpTag(nth(1n, targs)), sym("blk-ref")) &&
    al_eq(xaAirVOpTag(nth(2n, targs)), sym("blk-ref")))) {
    return [
      [(blkidx.get(xaAirVOpArg1(nth(1n, targs))) ?? null), 1n, xaAirVOpArg2(nth(1n, targs))],
      [(blkidx.get(xaAirVOpArg1(nth(2n, targs))) ?? null), 2n, xaAirVOpArg2(nth(2n, targs))]
    ];
  } else {
    return null;
  }
}

/** Add the regular in-edges of block `b` (`edges`) to predecessor map `pm` (target -> list of `(pred arm args)`). */
export function xaAirPwfAddPreds(edges: unknown, b: unknown, pm: unknown): unknown {
  if ((edges === null)) {
    return pm;
  } else {
    const e = head(edges);
    const tg = nth(0n, e);
    const old = (pm.get(tg) ?? null);
    return xaAirPwfAddPreds(tail(edges), b, (
      (tg === null)
        ? pm
        : mapPut(pm, tg, cons([b, nth(1n, e), nth(2n, e)], ((old === null) ? null : old)))
    ));
  }
}

/**
 * Predecessor map and irregular-target set of the blocks `b..nb-1`: `(preds . irregular)`. Instruction operands that
 * name blocks (case dispatch, catch entry) and terminators other than `jump`/`br` make their targets irregular.
 */
export function xaAirPwfCfg(blocks: unknown, b: unknown, nb: unknown, blkidx: unknown, pm: unknown, irr: unknown): unknown {
  if ((b >= nb)) {
    return cons(pm, irr);
  } else {
    const blk = al_vec_ref(blocks, b);
    const insts = xaAirBlkInsts(blk);
    const term = xaAirBlkTerm(blk);
    const edges = xaAirPwfEdges(term, b, blkidx);
    const irr1 = xaAirPwfIrrInsts(insts, 0n, xaAirVNinsts(insts), blkidx, irr);
    const irr2 = (((term === null) || pairp(edges)) ? irr1 : xaAirPwfIrrStk(xaAirTermArgs(term), blkidx, irr1));
    return xaAirPwfCfg(blocks, al_wrap((b + 1n)), nb, blkidx, xaAirPwfAddPreds(edges, b, pm), irr2);
  }
}

/** Irregular targets named by the instruction operands `i..n-1` of one block. */
export function xaAirPwfIrrInsts(insts: unknown, i: unknown, n: unknown, blkidx: unknown, irr: unknown): unknown {
  if ((i >= n)) {
    return irr;
  } else {
    return xaAirPwfIrrInsts(insts, al_wrap((i + 1n)), n, blkidx, xaAirPwfIrrStk(xaAirInstArgs(xaAirVInstAt(insts, i)), blkidx, irr));
  }
}

/** The only `(pred arm args)` in-edge of block `b`, else nil. */
export function xaAirPwfSolePred(preds: unknown, b: unknown): unknown {
  const ps = (preds.get(b) ?? null);
  if ((pairp(ps) && (tail(ps) === null))) {
    return head(ps);
  } else {
    return null;
  }
}

/**
 * Condition SSA name of block `blk`'s `br` when its true arm and its false arm (to block `fname`) carry no
 * arguments, else nil.
 */
export function xaAirPwfBrCond(blk: unknown, fname: unknown): unknown {
  const term = xaAirBlkTerm(blk);
  const targs = ((term === null) ? null : xaAirTermArgs(term));
  if (((!(term === null)) &&
    al_equal(al_str(xaAirTermOp(term)), "br") &&
    (xaListLen(targs) === 3n) &&
    al_eq(xaAirVOpTag(nth(1n, targs)), sym("blk-ref")) &&
    al_eq(xaAirVOpTag(nth(2n, targs)), sym("blk-ref")) &&
    (xaAirVOpArg2(nth(1n, targs)) === null) &&
    (xaAirVOpArg2(nth(2n, targs)) === null) &&
    al_equal(xaAirVOpArg1(nth(2n, targs)), fname))) {
    return xaAirPwfVar(nth(0n, targs));
  } else {
    return null;
  }
}

/** True when block `blk` ends in the update's `sandbox != 2` check: `br (l.ne (l.tc.load sandbox) 2) _ FAIL`. */
export function xaAirPwfSbCheckP(blk: unknown, fname: unknown, defs: unknown): unknown {
  const c = xaAirPwfBrCond(blk, fname);
  const ne = ((c === null) ? null : xaAirPwfDefOf([sym("var"), c], "l.ne", defs));
  const nargs = ((ne === null) ? null : xaAirInstArgs(ne));
  const ld = (
    ((xaListLen(nargs) === 2n) && al_truthy(xaAirPwfImmP(nth(1n, nargs), 2n)))
      ? xaAirPwfDefOf(nth(0n, nargs), "l.tc.load", defs)
      : null
  );
  const largs = ((ld === null) ? null : xaAirInstArgs(ld));
  return (
    al_bool((xaListLen(largs) === 2n)) &&
    (
      al_eq(xaAirVOpTag(nth(0n, largs)), sym("imm-type")) &&
      (
        al_equal(al_str(xaAirVOpArg1(nth(0n, largs))), "i64") &&
        (
          al_eq(xaAirVOpTag(nth(1n, largs)), sym("imm-sym")) &&
          al_equal(al_str(xaAirVOpArg1(nth(1n, largs))), "sandbox")
        )
      )
    )
  );
}

/**
 * True when block `blk` is one of the two subtag guards on `v` of `xa-air-h2l-emit-subtag-guard`, branching to FAIL
 * otherwise: `which` 'tag is `((l.val.bits v) & 7) == 5`, 'sub is `((l.load i64 v -5) & 248) == want`.
 */
export function xaAirPwfGuardP(blk: unknown, fname: unknown, v: unknown, which: unknown, want: unknown, defs: unknown): unknown {
  const c = xaAirPwfBrCond(blk, fname);
  const eqIns = ((c === null) ? null : xaAirPwfDefOf([sym("var"), c], "l.eq", defs));
  const eargs = ((eqIns === null) ? null : xaAirInstArgs(eqIns));
  const andIns = (
    ((xaListLen(eargs) === 2n) && al_truthy(xaAirPwfImmP(nth(1n, eargs), want)))
      ? xaAirPwfDefOf(nth(0n, eargs), "l.and", defs)
      : null
  );
  const aargs = ((andIns === null) ? null : xaAirInstArgs(andIns));
  const src = (
    ((xaListLen(aargs) === 2n) &&
      al_truthy(xaAirPwfImmP(nth(1n, aargs), (al_eq(which, sym("tag")) ? 7n : 248n))))
      ? xaAirPwfDefOf(nth(0n, aargs), (al_eq(which, sym("tag")) ? "l.val.bits" : "l.load"), defs)
      : null
  );
  const sargs = ((src === null) ? null : xaAirInstArgs(src));
  if ((src === null)) {
    return null;
  } else if (al_eq(which, sym("tag"))) {
    return al_equal(xaAirPwfVar(nth(0n, sargs)), v);
  } else {
    return (
      (xaListLen(sargs) === 3n)
        ? (al_equal(xaAirPwfVar(nth(1n, sargs)), v) ? xaAirPwfImmP(nth(2n, sargs), -5n) : null)
        : null
    );
  }
}

/** Container kind of the update whose cold block `blk` calls an inline FBIP routine on `v`, else nil. */
export function xaAirPwfFailKind(insts: unknown, i: unknown, n: unknown, v: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else {
    const ins = xaAirVInstAt(insts, i);
    const args = xaAirInstArgs(ins);
    const k = (al_equal(xaAirPwfOp(ins), "call.rt") ? xaAirPwfRtKind(xaAirVCalleeName(args)) : null);
    if (((!(k === null)) && pairp(tail(args)) && al_equal(xaAirPwfVar(nth(1n, args)), v))) {
      return k;
    } else {
      return xaAirPwfFailKind(insts, al_wrap((i + 1n)), n, v);
    }
  }
}

/** Pure guard computations the rewrite may skip (it never skips a store, call or trapping op). */
export function xaAirPwfSkipOpP(ins: unknown): unknown {
  const op = xaAirPwfOp(ins);
  return (
    al_equal(op, "l.val.bits") ||
    (
      al_equal(op, "l.and") ||
      (
        al_equal(op, "l.eq") ||
        (
          al_equal(op, "l.ne") ||
          (
            al_equal(op, "l.load") ||
            (
              al_equal(op, "l.sub") ||
              (
                al_equal(op, "h.const") ||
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
  );
}

/**
 * True when every instruction `i..n-1` of a skipped block is a pure guard computation whose value is used only
 * inside the skipped blocks (`uses` counts the whole function, `lu` the skipped blocks).
 */
export function xaAirPwfSkipInstsOkP(insts: unknown, i: unknown, n: unknown, uses: unknown, lu: unknown): unknown {
  if ((i >= n)) {
    return true;
  } else {
    const ins = xaAirVInstAt(insts, i);
    const d = xaAirPwfDst(ins);
    return (
      al_truthy(xaAirPwfSkipOpP(ins))
        ? (
          (!(d === null))
            ? (
              al_equal((uses.get(d) ?? null), (lu.get(d) ?? null))
                ? xaAirPwfSkipInstsOkP(insts, al_wrap((i + 1n)), n, uses, lu)
                : null
            )
            : null
        )
        : null
    );
  }
}

/** Use counts restricted to the blocks `bs` (instructions and terminators). */
export function xaAirPwfLocalUses(blocks: unknown, bs: unknown, m: unknown): unknown {
  if ((bs === null)) {
    return m;
  } else {
    const blk = al_vec_ref(blocks, head(bs));
    const insts = xaAirBlkInsts(blk);
    const m1 = xaAirPwfUseInsts(insts, 0n, xaAirVNinsts(insts), m);
    return xaAirPwfLocalUses(blocks, tail(bs), xaAirPwfUseStk(xaAirTermArgs(xaAirBlkTerm(blk)), m1));
  }
}

/** True when every block of `bs` passes `xa-air-pwf-skip-insts-ok-p`. */
export function xaAirPwfSkipOkP(blocks: unknown, bs: unknown, uses: unknown, lu: unknown): unknown {
  if ((bs === null)) {
    return true;
  } else if (al_truthy((() => {
    const insts = xaAirBlkInsts(al_vec_ref(blocks, head(bs)));
    return xaAirPwfSkipInstsOkP(insts, 0n, xaAirVNinsts(insts), uses, lu);
  })())) {
    return xaAirPwfSkipOkP(blocks, tail(bs), uses, lu);
  } else {
    return null;
  }
}

/**
 * Walk back from the probe block W through its subtag guards on `v` (when present) to the block H whose `br` checks
 * `sandbox != 2`: every hop is a sole in-edge on a guard's true arm and every false arm reaches FAIL. Returns the
 * site `(h w p f v kind guards)` when the skipped blocks are clean, else nil.
 */
export function xaAirPwfSiteH(blocks: unknown, w: unknown, p: unknown, f: unknown, v: unknown, kind: unknown, preds: unknown, defs: unknown, uses: unknown): unknown {
  const fname = xaAirBlkName(al_vec_ref(blocks, f));
  const e1 = xaAirPwfSolePred(preds, w);
  const x = ((pairp(e1) && (nth(1n, e1) === 1n)) ? nth(0n, e1) : null);
  const subP = (
    (!(x === null))
      ? xaAirPwfGuardP(al_vec_ref(blocks, x), fname, v, sym("sub"), xaAirPwfSubtag(kind), defs)
      : null
  );
  const e2 = (al_truthy(subP) ? xaAirPwfSolePred(preds, x) : null);
  const g1 = (
    (pairp(e2) &&
      (nth(1n, e2) === 1n) &&
      al_truthy(xaAirPwfGuardP(al_vec_ref(blocks, nth(0n, e2)), fname, v, sym("tag"), 5n, defs)))
      ? nth(0n, e2)
      : null
  );
  const e3 = ((g1 === null) ? null : xaAirPwfSolePred(preds, g1));
  const h = ((x === null) ? null : ((!al_truthy(subP)) ? (al_truthy(xaAirPwfSbCheckP(al_vec_ref(blocks, x), fname, defs)) ? x : null) : ((pairp(e3) &&
    (nth(1n, e3) === 1n) &&
    al_truthy(xaAirPwfSbCheckP(al_vec_ref(blocks, nth(0n, e3)), fname, defs))) ? nth(0n, e3) : null)));
  const guards = (al_truthy(subP) ? [g1, x] : null);
  const skip = cons(w, guards);
  if (((!(h === null)) &&
    (!(h === w)) &&
    (!(h === p)) &&
    al_truthy(xaAirPwfSkipOkP(blocks, skip, uses, xaAirPwfLocalUses(blocks, skip, new Map()))))) {
    return [h, w, p, f, v, kind, guards];
  } else {
    return null;
  }
}

/**
 * Update site whose ownership probe ends block `w`: its last two instructions are `own = rt_w1d_vec_writable(obj)`,
 * `c = own != 0` and its `br c P FAIL` reaches the in-place block P (W its sole predecessor) and the cold FAIL block
 * that calls the update's FBIP routine on the same container. Returns the site record, else nil.
 */
export function xaAirPwfSite(blocks: unknown, w: unknown, preds: unknown, defs: unknown, uses: unknown, blkidx: unknown): unknown {
  const blk = al_vec_ref(blocks, w);
  const insts = xaAirBlkInsts(blk);
  const ni = xaAirVNinsts(insts);
  const term = xaAirBlkTerm(blk);
  const targs = ((term === null) ? null : xaAirTermArgs(term));
  const brP = (
    al_bool((ni >= 2n)) &&
    (
      al_equal(al_str(xaAirTermOp(term)), "br") &&
      (
        al_bool((xaListLen(targs) === 3n)) &&
        (
          al_eq(xaAirVOpTag(nth(1n, targs)), sym("blk-ref")) &&
          al_eq(xaAirVOpTag(nth(2n, targs)), sym("blk-ref"))
        )
      )
    )
  );
  const ownIns = (al_truthy(brP) ? xaAirVInstAt(insts, al_wrap((ni - 2n))) : null);
  const tstIns = (al_truthy(brP) ? xaAirVInstAt(insts, al_wrap((ni - 1n))) : null);
  const oargs = (al_truthy(brP) ? xaAirInstArgs(ownIns) : null);
  const targs2 = (al_truthy(brP) ? xaAirInstArgs(tstIns) : null);
  const probeP = (
    al_truthy(brP)
      ? (
        al_equal(xaAirPwfOp(ownIns), "call.rt")
          ? (
            (xaListLen(oargs) === 2n)
              ? (
                al_equal(xaAirVCalleeName(oargs), "rt_w1d_vec_writable")
                  ? (
                    al_equal(xaAirPwfOp(tstIns), "l.ne")
                      ? (
                        (xaListLen(targs2) === 2n)
                          ? (
                            al_equal(xaAirPwfVar(nth(0n, targs2)), xaAirPwfDst(ownIns))
                              ? (
                                al_truthy(xaAirPwfImmP(nth(1n, targs2), 0n))
                                  ? al_equal(xaAirPwfVar(nth(0n, targs)), xaAirPwfDst(tstIns))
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
  const subIns = (al_truthy(probeP) ? xaAirPwfDefOf(nth(1n, oargs), "l.sub", defs) : null);
  const sargs = ((subIns === null) ? null : xaAirInstArgs(subIns));
  const vbIns = (
    ((xaListLen(sargs) === 2n) && al_truthy(xaAirPwfImmP(nth(1n, sargs), 5n)))
      ? xaAirPwfDefOf(nth(0n, sargs), "l.val.bits", defs)
      : null
  );
  const v = ((vbIns === null) ? null : xaAirPwfVar(head(xaAirInstArgs(vbIns))));
  const p = ((v === null) ? null : (blkidx.get(xaAirVOpArg1(nth(1n, targs))) ?? null));
  const f = ((v === null) ? null : (blkidx.get(xaAirVOpArg1(nth(2n, targs))) ?? null));
  const fins = ((f === null) ? null : xaAirBlkInsts(al_vec_ref(blocks, f)));
  const kind = ((f === null) ? null : xaAirPwfFailKind(fins, 0n, xaAirVNinsts(fins), v));
  const pe = ((kind === null) ? null : xaAirPwfSolePred(preds, p));
  if ((pairp(pe) &&
    (nth(0n, pe) === w) &&
    (!(p === f)) &&
    (xaAirVOpArg2(nth(1n, targs)) === null) &&
    (xaAirVOpArg2(nth(2n, targs)) === null) &&
    (xaAirBlkParams(al_vec_ref(blocks, p)) === null))) {
    return xaAirPwfSiteH(blocks, w, p, f, v, kind, preds, defs, uses);
  } else {
    return null;
  }
}

/** Update sites of the blocks `b..nb-1` (see `xa-air-pwf-site`). */
export function xaAirPwfSites(blocks: unknown, b: unknown, nb: unknown, preds: unknown, defs: unknown, uses: unknown, blkidx: unknown, acc: unknown): unknown {
  if ((b >= nb)) {
    return acc;
  } else {
    const s = xaAirPwfSite(blocks, b, preds, defs, uses, blkidx);
    return xaAirPwfSites(blocks, al_wrap((b + 1n)), nb, preds, defs, uses, blkidx, ((s === null) ? acc : cons(s, acc)));
  }
}

/** True when some block of `b..nb-1` ends with an ownership probe and its test (the cheap pre-screen). */
export function xaAirPwfAnyProbeP(blocks: unknown, b: unknown, nb: unknown): unknown {
  if ((b >= nb)) {
    return null;
  } else {
    const insts = xaAirBlkInsts(al_vec_ref(blocks, b));
    const n = xaAirVNinsts(insts);
    const ins = ((n >= 2n) ? xaAirVInstAt(insts, al_wrap((n - 2n))) : null);
    if (((!(ins === null)) &&
      al_equal(xaAirPwfOp(ins), "call.rt") &&
      al_equal(xaAirVCalleeName(xaAirInstArgs(ins)), "rt_w1d_vec_writable"))) {
      return true;
    } else {
      return xaAirPwfAnyProbeP(blocks, al_wrap((b + 1n)), nb);
    }
  }
}

/**
 * Exit proofs of a block from its entry proofs: any instruction outside the allowlist drops them all (proofs are only
 * ever added on edges, so the walk can stop there).
 */
export function xaAirPwfXfer(insts: unknown, i: unknown, n: unknown, st: unknown): unknown {
  if ((i >= n)) {
    return st;
  } else if (al_truthy(xaAirPwfSafeInstP(xaAirVInstAt(insts, i)))) {
    return xaAirPwfXfer(insts, al_wrap((i + 1n)), n, st);
  } else {
    return new Map();
  }
}

/**
 * Proofs on the in-edge `(pred arm args)`: the predecessor's exit proofs, plus the site container proven of its kind
 * on the in-place (true) arm of a site's probe block.
 */
export function xaAirPwfEdgeSt(e: unknown, exits: unknown, wsite: unknown): unknown {
  const p = nth(0n, e);
  const st = (exits.get(p) ?? null);
  const site = (wsite.get(p) ?? null);
  if ((st === null)) {
    return new Map();
  } else if ((pairp(site) && (nth(1n, e) === 1n))) {
    return mapPut(st, nth(4n, site), cons(nth(5n, site), true));
  } else {
    return st;
  }
}

/** Edge states of the in-edges `es`, in order. */
export function xaAirPwfEdgeSts(es: unknown, exits: unknown, wsite: unknown, acc: unknown): unknown {
  if ((es === null)) {
    return reverse(acc);
  } else {
    return xaAirPwfEdgeSts(tail(es), exits, wsite, cons(xaAirPwfEdgeSt(head(es), exits, wsite), acc));
  }
}

/** True when every edge state of `sts` maps key `k` to proof `pv`. */
export function xaAirPwfAllSameP(sts: unknown, k: unknown, pv: unknown): unknown {
  if ((sts === null)) {
    return true;
  } else if (al_equal((head(sts).get(k) ?? null), pv)) {
    return xaAirPwfAllSameP(tail(sts), k, pv);
  } else {
    return null;
  }
}

/** Keys of `ks` whose proof in `st0` is identical in every other edge state `sts`, added to `acc`. */
export function xaAirPwfMeetKeys(ks: unknown, st0: unknown, sts: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return acc;
  } else {
    const k = head(ks);
    return xaAirPwfMeetKeys(tail(ks), st0, sts, (
      al_truthy(xaAirPwfAllSameP(sts, k, (st0.get(k) ?? null)))
        ? mapPut(acc, k, (st0.get(k) ?? null))
        : acc
    ));
  }
}

/**
 * Proof on in-edge `e` (edge state `st`) of the join value `j`: argument `j` of the edge for a parameter index (only
 * `var` arguments carry one), the value itself for an SSA name that flows into the join unchanged.
 */
export function xaAirPwfArgProof(e: unknown, j: unknown, st: unknown): unknown {
  if (stringp(j)) {
    return (st.get(j) ?? null);
  } else {
    const a = nth(j, nth(2n, e));
    if (al_eq(xaAirVOpTag(a), sym("var"))) {
      return (st.get(xaAirVOpArg1(a)) ?? null);
    } else {
      return null;
    }
  }
}

/**
 * Mode of a join value (`xa-air-pwf-arg-proof`) from its per-edge proofs: `(yes kind)` when proven of one kind on every edge,
 * `(flag kind)` when proven or flagged of one kind on some edges, else nil.
 */
export function xaAirPwfParamMode(es: unknown, sts: unknown, j: unknown, kind: unknown, allYes: unknown, any: unknown): unknown {
  if ((es === null)) {
    if ((al_truthy(any) && al_truthy(allYes))) {
      return [sym("yes"), kind];
    } else if (al_truthy(any)) {
      return [sym("flag"), kind];
    } else {
      return null;
    }
  } else {
    const pf = xaAirPwfArgProof(head(es), j, head(sts));
    if ((pf === null)) {
      return xaAirPwfParamMode(tail(es), tail(sts), j, kind, null, any);
    } else if ((al_truthy(any) && (!(al_eq(head(pf), kind))))) {
      return null;
    } else {
      return xaAirPwfParamMode(tail(es), tail(sts), j, head(pf), (al_truthy(allYes) ? al_eq(tail(pf), true) : null), true);
    }
  }
}

/**
 * Edge arguments `((edge-key . operand) ...)` of a new flag for join value `j` of kind `kind`: 1 when the edge proves
 * the container, the incoming flag when it flags it, else 0.
 */
export function xaAirPwfFlagArgs(es: unknown, sts: unknown, j: unknown, kind: unknown, acc: unknown): unknown {
  if ((es === null)) {
    return acc;
  } else {
    const e = head(es);
    const pf = xaAirPwfArgProof(e, j, head(sts));
    const op = (((pf === null) || (!(al_eq(head(pf), kind)))) ? [sym("imm-i"), 0n] : (al_eq(tail(pf), true) ? [sym("imm-i"), 1n] : [sym("var"), tail(pf)]));
    return xaAirPwfFlagArgs(tail(es), tail(sts), j, kind, cons(cons(xaAirPwfEkey(nth(0n, e), nth(1n, e)), op), acc));
  }
}

/** Edge key of arm `arm` (0 jump, 1/2 br true/false) of block `p`. */
export function xaAirPwfEkey(p: unknown, arm: unknown): unknown {
  return (al_str(p) + (":" + al_str(arm)));
}

/**
 * Fresh name `pfx<n>` unused by the function's value table and block index; `fl` is `(n flags valtbl blkidx)`.
 * Returns `(name . fl)`.
 */
export function xaAirPwfFresh(pfx: unknown, fl: unknown): unknown {
  const nm = (pfx + al_str(nth(0n, fl)));
  const fl1 = [al_wrap((nth(0n, fl) + 1n)), nth(1n, fl), nth(2n, fl), nth(3n, fl)];
  if (((!(((nth(2n, fl)).get(nm) ?? null) === null)) || (!(((nth(3n, fl)).get(nm) ?? null) === null)))) {
    return xaAirPwfFresh(pfx, fl1);
  } else {
    return cons(nm, fl1);
  }
}

/** Proofs of the parameters `params` (from index `j`) of join `b` added to `st`, creating flags as needed: `(st . fl)`. */
export function xaAirPwfJoinParams(b: unknown, params: unknown, j: unknown, es: unknown, sts: unknown, st: unknown, fl: unknown): unknown {
  if ((params === null)) {
    return cons(st, fl);
  } else {
    const q = head(params);
    const mode = (
      al_equal(al_str(xaAirVParamType(q)), "val")
        ? xaAirPwfParamMode(es, sts, j, null, true, null)
        : null
    );
    if ((mode === null)) {
      return xaAirPwfJoinParams(b, tail(params), al_wrap((j + 1n)), es, sts, st, fl);
    } else if (al_eq(head(mode), sym("yes"))) {
      return xaAirPwfJoinParams(b, tail(params), al_wrap((j + 1n)), es, sts, mapPut(st, xaAirVParamName(q), cons(nth(1n, mode), true)), fl);
    } else {
      const nf = xaAirPwfNewFlag(b, j, mode, es, sts, fl);
      return xaAirPwfJoinParams(b, tail(params), al_wrap((j + 1n)), es, sts, mapPut(st, xaAirVParamName(q), cons(nth(1n, mode), head(nf))), tail(nf));
    }
  }
}

/** New flag for join value `j` (parameter index or SSA name) of block `b` in mode `mode`: `(name . fl)`. */
export function xaAirPwfNewFlag(b: unknown, j: unknown, mode: unknown, es: unknown, sts: unknown, fl: unknown): unknown {
  const nr = xaAirPwfFresh("pwf_", fl);
  const fl1 = tail(nr);
  const rec = [head(nr), b, nth(1n, mode), xaAirPwfFlagArgs(es, sts, j, nth(1n, mode), null)];
  return cons(head(nr), [nth(0n, fl1), cons(rec, nth(1n, fl1)), nth(2n, fl1), nth(3n, fl1)]);
}

/**
 * Proofs of the values `ks` that reach join `b` unchanged but with differing proofs on its edges, added to `st`: a
 * value proven or flagged with one kind on some edges gets a fresh flag. Returns `(st . fl)`.
 */
export function xaAirPwfJoinVals(b: unknown, ks: unknown, es: unknown, sts: unknown, st: unknown, fl: unknown): unknown {
  if ((ks === null)) {
    return cons(st, fl);
  } else {
    const mode = xaAirPwfParamMode(es, sts, head(ks), null, true, null);
    if ((pairp(mode) && al_eq(head(mode), sym("flag")))) {
      const nf = xaAirPwfNewFlag(b, head(ks), mode, es, sts, fl);
      return xaAirPwfJoinVals(b, tail(ks), es, sts, mapPut(st, head(ks), cons(nth(1n, mode), head(nf))), tail(nf));
    } else {
      return xaAirPwfJoinVals(b, tail(ks), es, sts, st, fl);
    }
  }
}

/** Keys of the edge states `sts` missing from `base` (the values whose proofs differ between the edges). */
export function xaAirPwfCandKeys(sts: unknown, base: unknown, acc: unknown): unknown {
  if ((sts === null)) {
    return acc;
  } else {
    return xaAirPwfCandKeys(tail(sts), base, xaAirPwfCandAdd(mapKeys(head(sts)), base, acc));
  }
}

/** Add the keys of `ks` missing from `base` to the set `acc`. */
export function xaAirPwfCandAdd(ks: unknown, base: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return acc;
  } else if (base.has(head(ks))) {
    return xaAirPwfCandAdd(tail(ks), base, acc);
  } else {
    return xaAirPwfCandAdd(tail(ks), base, mapPut(acc, head(ks), true));
  }
}

/**
 * Entry proofs of the non-barrier join `b` (in-edges `es`) and the flags it creates: `(st . fl)`. A value proven
 * identically on every edge keeps its proof; one proven or flagged on only some edges, and every container
 * parameter with a proof on some edge, gets a flag instead.
 */
export function xaAirPwfJoin(b: unknown, params: unknown, es: unknown, exits: unknown, wsite: unknown, fl: unknown): unknown {
  const sts = xaAirPwfEdgeSts(es, exits, wsite, null);
  const st0 = head(sts);
  const base = xaAirPwfMeetKeys(mapKeys(st0), st0, tail(sts), new Map());
  const vr = xaAirPwfJoinVals(b, mapKeys(xaAirPwfCandKeys(sts, base, new Map())), es, sts, base, fl);
  return xaAirPwfJoinParams(b, params, 0n, es, sts, head(vr), tail(vr));
}

/**
 * True when some in-edge of `es` comes from a block that is unreachable or not strictly earlier in reverse
 * post-order than the block of rank `rb` (a retreating edge into a cycle header).
 */
export function xaAirPwfRetreatP(es: unknown, rb: unknown, rn: unknown): unknown {
  if ((es === null)) {
    return null;
  } else if (al_truthy((() => {
    const rp = xaAirOptRnGet(rn, nth(0n, head(es)));
    return (al_bool((rp === null)) || (al_bool((rb === null)) || al_bool((rp >= rb))));
  })())) {
    return true;
  } else {
    return xaAirPwfRetreatP(tail(es), rb, rn);
  }
}

/**
 * Barrier blocks start with no proofs: the entry, exception handlers, targets of unmodelled transfers and cycle
 * headers (where the ACR preemption pass later inserts its GC-safepoint poll).
 */
export function xaAirPwfBarrierP(b: unknown, blk: unknown, es: unknown, irr: unknown, rn: unknown): unknown {
  return (
    (b === 0n)
      ? true
      : (
        (es === null)
          ? true
          : (
            irr.has(b)
              ? true
              : al_or(
                xaAirVHasAttrP(xaAirBlkAttrs(blk), "handler"),
                () => xaAirPwfRetreatP(es, xaAirOptRnGet(rn, b), rn)
              )
          )
      )
  );
}

/**
 * Forward proof walk over the blocks of `rpo` (reverse post-order): `(exits . fl)`, `exits` mapping each walked
 * block to the proofs at the end of its instructions.
 */
export function xaAirPwfWalk(rpo: unknown, blocks: unknown, preds: unknown, irr: unknown, rn: unknown, wsite: unknown, exits: unknown, fl: unknown): unknown {
  if ((rpo === null)) {
    return cons(exits, fl);
  } else {
    const b = head(rpo);
    const blk = al_vec_ref(blocks, b);
    const es = (preds.get(b) ?? null);
    const jr = (
      al_truthy(xaAirPwfBarrierP(b, blk, es, irr, rn))
        ? cons(new Map(), fl)
        : xaAirPwfJoin(b, xaAirBlkParams(blk), es, exits, wsite, fl)
    );
    const insts = xaAirBlkInsts(blk);
    const st = xaAirPwfXfer(insts, 0n, xaAirVNinsts(insts), head(jr));
    return xaAirPwfWalk(tail(rpo), blocks, preds, irr, rn, wsite, mapPut(exits, b, st), tail(jr));
  }
}

/**
 * Rewrite decisions `(site . proof)` of the sites whose container is proven of the site's kind at the end of their
 * check block H: proof t (H's checks are redundant) or the flag that proves it.
 */
export function xaAirPwfDecide(sites: unknown, exits: unknown, acc: unknown): unknown {
  if ((sites === null)) {
    return acc;
  } else {
    const s = head(sites);
    const st = (exits.get(nth(0n, s)) ?? null);
    const pf = ((st === null) ? null : (st.get(nth(4n, s)) ?? null));
    return xaAirPwfDecide(tail(sites), exits, ((pairp(pf) && al_eq(head(pf), nth(5n, s))) ? cons(cons(s, tail(pf)), acc) : acc));
  }
}

/** Map from probe block index to its site. */
export function xaAirPwfWsite(sites: unknown, m: unknown): unknown {
  if ((sites === null)) {
    return m;
  } else {
    return xaAirPwfWsite(tail(sites), mapPut(m, nth(1n, head(sites)), head(sites)));
  }
}

/** Map from flag name to its record `(name block kind edge-args)`. */
export function xaAirPwfFlagMap(recs: unknown, m: unknown): unknown {
  if ((recs === null)) {
    return m;
  } else {
    return xaAirPwfFlagMap(tail(recs), mapPut(m, nth(0n, head(recs)), head(recs)));
  }
}

/** Flag names the decisions test, consed onto `acc`. */
export function xaAirPwfDecFlags(decs: unknown, acc: unknown): unknown {
  if ((decs === null)) {
    return acc;
  } else if (stringp(tail(head(decs)))) {
    return xaAirPwfDecFlags(tail(decs), cons(tail(head(decs)), acc));
  } else {
    return xaAirPwfDecFlags(tail(decs), acc);
  }
}

/** Incoming flags forwarded by the edge arguments `args`, consed onto `acc`. */
export function xaAirPwfArgFlags(args: unknown, acc: unknown): unknown {
  if ((args === null)) {
    return acc;
  } else {
    const o = tail(head(args));
    return xaAirPwfArgFlags(tail(args), (al_eq(xaAirVOpTag(o), sym("var")) ? cons(xaAirVOpArg1(o), acc) : acc));
  }
}

/** Close the flags of `work` over the incoming flags their edge arguments forward: map name -> t. */
export function xaAirPwfNeed(work: unknown, fm: unknown, need: unknown): unknown {
  if ((work === null)) {
    return need;
  } else if (need.has(head(work))) {
    return xaAirPwfNeed(tail(work), fm, need);
  } else {
    return xaAirPwfNeed(xaAirPwfArgFlags(nth(3n, (fm.get(head(work)) ?? null)), tail(work)), fm, mapPut(need, head(work), true));
  }
}

/** Needed flag records grouped by their join block: map block -> records (one fixed order for params and arguments). */
export function xaAirPwfBflags(recs: unknown, need: unknown, m: unknown): unknown {
  if ((recs === null)) {
    return m;
  } else if (need.has(nth(0n, head(recs)))) {
    const r = head(recs);
    const old = (m.get(nth(1n, r)) ?? null);
    return xaAirPwfBflags(tail(recs), need, mapPut(m, nth(1n, r), cons(r, ((old === null) ? null : old))));
  } else {
    return xaAirPwfBflags(tail(recs), need, m);
  }
}

/** Value of key `k` in association list `al` as its `(k . v)` cell, else nil. */
export function xaAirPwfAssoc(k: unknown, al: unknown): unknown {
  if ((al === null)) {
    return null;
  } else if (al_equal(head(head(al)), k)) {
    return head(al);
  } else {
    return xaAirPwfAssoc(k, tail(al));
  }
}

/** Flag arguments of the records `recs` on the edge `key` (0 when the edge was not recorded). */
export function xaAirPwfRecArgs(recs: unknown, key: unknown, acc: unknown): unknown {
  if ((recs === null)) {
    return reverse(acc);
  } else {
    const a = xaAirPwfAssoc(key, nth(3n, head(recs)));
    return xaAirPwfRecArgs(tail(recs), key, cons(((a === null) ? [sym("imm-i"), 0n] : tail(a)), acc));
  }
}

/** Block reference `ref` (arm `arm` of block `p`) with the flag arguments of its target appended. */
export function xaAirPwfRefArgs(ref: unknown, p: unknown, arm: unknown, blkidx: unknown, bflags: unknown): unknown {
  const tg = (blkidx.get(xaAirVOpArg1(ref)) ?? null);
  const recs = ((tg === null) ? null : (bflags.get(tg) ?? null));
  if ((recs === null)) {
    return ref;
  } else {
    return [
      sym("blk-ref"),
      xaAirVOpArg1(ref),
      xaAppendFast(xaAirVOpArg2(ref), xaAirPwfRecArgs(recs, xaAirPwfEkey(p, arm), null))
    ];
  }
}

/** Block `p` with flag arguments on its `jump`/`br` edges and flag parameters for its own needed flags. */
export function xaAirPwfRwBlock(blk: unknown, p: unknown, blkidx: unknown, bflags: unknown): unknown {
  const term = xaAirBlkTerm(blk);
  const targs = ((term === null) ? null : xaAirTermArgs(term));
  const top = ((term === null) ? "" : al_str(xaAirTermOp(term)));
  const regP = pairp(xaAirPwfEdges(term, p, blkidx));
  const nargs = ((!al_truthy(regP)) ? targs : (al_equal(top, "jump") ? [xaAirPwfRefArgs(head(targs), p, 0n, blkidx, bflags)] : [
    head(targs),
    xaAirPwfRefArgs(nth(1n, targs), p, 1n, blkidx, bflags),
    xaAirPwfRefArgs(nth(2n, targs), p, 2n, blkidx, bflags)
  ]));
  const recs = (bflags.get(p) ?? null);
  const params = (
    (recs === null)
      ? xaAirBlkParams(blk)
      : xaAppendFast(xaAirBlkParams(blk), xaAirPwfFlagParams(recs, null))
  );
  if (((recs === null) && al_equal(nargs, targs))) {
    return blk;
  } else {
    return xaAirMkBlk(
      xaAirBlkId(blk),
      xaAirBlkName(blk),
      params,
      xaAirBlkInsts(blk),
      (
        al_truthy(regP)
          ? xaAirMkTerm(xaAirTermOp(term), nargs, xaAirTermSrc(term), xaAirTermAttrs(term))
          : term
      ),
      xaAirBlkAttrs(blk)
    );
  }
}

/** i64 flag parameters of the records `recs`. */
export function xaAirPwfFlagParams(recs: unknown, acc: unknown): unknown {
  if ((recs === null)) {
    return reverse(acc);
  } else {
    return xaAirPwfFlagParams(tail(recs), cons([nth(0n, head(recs)), "i64", null], acc));
  }
}

/** Rewrite the blocks `b..nb-1` (`xa-air-pwf-rw-block`) into a list. */
export function xaAirPwfRwBlocks(blocks: unknown, b: unknown, nb: unknown, blkidx: unknown, bflags: unknown, acc: unknown): unknown {
  if ((b >= nb)) {
    return reverse(acc);
  } else {
    return xaAirPwfRwBlocks(blocks, al_wrap((b + 1n)), nb, blkidx, bflags, cons(xaAirPwfRwBlock(al_vec_ref(blocks, b), b, blkidx, bflags), acc));
  }
}

/** Instructions `i..n-1` of `insts` followed by the list `tail`, as a vector. */
export function xaAirPwfTake(insts: unknown, i: unknown, n: unknown, tail_2: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return xaAirListToVec(xaRevPrepend(acc, tail_2));
  } else {
    return xaAirPwfTake(insts, al_wrap((i + 1n)), n, tail_2, cons(xaAirVInstAt(insts, i), acc));
  }
}

/**
 * Number of trailing instructions of H that form its single-use sandbox check (`s = tc.load sandbox; c = s != 2`,
 * or just `c`): those move into the check block H2 (or die with H's checks).
 */
export function xaAirPwfSbTail(insts: unknown, c: unknown, uses: unknown): unknown {
  const n = xaAirVNinsts(insts);
  const last = ((n > 0n) ? xaAirVInstAt(insts, al_wrap((n - 1n))) : null);
  const cP = (
    al_bool((!(last === null))) &&
    (al_equal(xaAirPwfDst(last), c) && al_equal((uses.get(c) ?? null), 1n))
  );
  const prev = ((al_truthy(cP) && (n > 1n)) ? xaAirVInstAt(insts, al_wrap((n - 2n))) : null);
  const s = ((prev === null) ? null : xaAirPwfDst(prev));
  if ((!al_truthy(cP))) {
    return 0n;
  } else if (((!(s === null)) &&
    al_equal(xaAirPwfOp(prev), "l.tc.load") &&
    al_equal((uses.get(s) ?? null), 1n) &&
    al_equal(xaAirPwfVar(head(xaAirInstArgs(last))), s))) {
    return 2n;
  } else {
    return 1n;
  }
}

/**
 * Apply one decision to its check block H (read from the rewritten blocks `bv`): H's checks become
 * `br (flag == 0) H2 P` (P on the false arm, so the proven path is the fall-through) with the new block H2 (block
 * index `nid`) holding H's sandbox check and original terminator, or a plain `jump P` for a proof t. Returns
 * `(fl new-h h2-or-nil)`.
 */
export function xaAirPwfRwSite(dec: unknown, bv: unknown, uses: unknown, fl: unknown, nid: unknown): unknown {
  const s = head(dec);
  const h = nth(0n, s);
  const hb = al_vec_ref(bv, h);
  const insts = xaAirBlkInsts(hb);
  const n = xaAirVNinsts(insts);
  const term = xaAirBlkTerm(hb);
  const k = xaAirPwfSbTail(insts, xaAirPwfVar(head(xaAirTermArgs(term))), uses);
  const pref = [sym("blk-ref"), xaAirBlkName(al_vec_ref(bv, nth(2n, s))), null];
  if (al_eq(tail(dec), true)) {
    return [
      fl,
      xaAirMkBlk(
        h,
        xaAirBlkName(hb),
        xaAirBlkParams(hb),
        xaAirPwfTake(insts, 0n, al_wrap((n - k)), null, null),
        xaAirMkTerm("jump", [pref], xaAirTermSrc(term), null),
        xaAirBlkAttrs(hb)
      ),
      null
    ];
  } else {
    const tr = xaAirPwfFresh("pwt_", fl);
    const br = xaAirPwfFresh("pwfb_", tail(tr));
    const tst = xaAirMkInst(
      [[head(tr), "b1"]],
      "l.eq",
      [[sym("var"), tail(dec)], [sym("imm-i"), 0n]],
      null,
      null,
      null
    );
    return [
      tail(br),
      xaAirMkBlk(
        h,
        xaAirBlkName(hb),
        xaAirBlkParams(hb),
        xaAirPwfTake(insts, 0n, al_wrap((n - k)), [tst], null),
        xaAirMkTerm(
          "br",
          [[sym("var"), head(tr)], [sym("blk-ref"), head(br), null], pref],
          xaAirTermSrc(term),
          null
        ),
        xaAirBlkAttrs(hb)
      ),
      xaAirMkBlk(nid, head(br), null, xaAirPwfTake(insts, al_wrap((n - k)), n, null, null), term, null)
    ];
  }
}

/**
 * Apply every decision: `(fl hmap extra)` with `hmap` mapping each check block index to its new block and `extra`
 * the new H2 blocks (reverse order, indices from `nid`).
 */
export function xaAirPwfRwSites(decs: unknown, bv: unknown, uses: unknown, fl: unknown, hmap: unknown, extra: unknown, nid: unknown): unknown {
  if ((decs === null)) {
    return [fl, hmap, extra];
  } else {
    const r = xaAirPwfRwSite(head(decs), bv, uses, fl, nid);
    return xaAirPwfRwSites(tail(decs), bv, uses, nth(0n, r), mapPut(hmap, nth(0n, head(head(decs))), nth(1n, r)), ((nth(2n, r) === null) ? extra : cons(nth(2n, r), extra)), ((nth(2n, r) === null) ? nid : al_wrap((nid + 1n))));
  }
}

/** Final block list: each block of `bv` (or its rewritten check block from `hmap`) followed by the new H2 blocks. */
export function xaAirPwfAssemble(bv: unknown, i: unknown, nb: unknown, hmap: unknown, extra: unknown, acc: unknown): unknown {
  if ((i >= nb)) {
    return xaAirListToVec(xaRevPrepend(acc, reverse(extra)));
  } else {
    const nbk = (hmap.get(i) ?? null);
    return xaAirPwfAssemble(bv, al_wrap((i + 1n)), nb, hmap, extra, cons(((nbk === null) ? al_vec_ref(bv, i) : nbk), acc));
  }
}

/**
 * Run the pass on a function that has at least one ownership probe: sites, proof walk, decisions, needed flags and
 * the rewrite (followed by the CFG cleanup when a proof made a site's checks unreachable).
 */
export function xaAirPwfRun(fn: unknown, blocks: unknown, nb: unknown): unknown {
  const blkidx = xaAirFnBlkidx(fn);
  const cfg = xaAirPwfCfg(blocks, 0n, nb, blkidx, new Map(), new Map());
  const preds = head(cfg);
  const defs = xaAirPwfDefs(blocks, 0n, nb, null, 0n, new Map());
  const uses = xaAirPwfUses(blocks, 0n, nb, new Map());
  const sites = xaAirPwfSites(blocks, 0n, nb, preds, defs, uses, blkidx, null);
  const rr = ((sites === null) ? null : xaAirOptBlksRpo(blocks, blkidx));
  const wr = (
    (sites === null)
      ? null
      : xaAirPwfWalk(head(rr), blocks, preds, tail(cfg), tail(rr), xaAirPwfWsite(sites, new Map()), new Map(), [0n, null, xaAirFnValtbl(fn), blkidx])
  );
  const decs = ((wr === null) ? null : xaAirPwfDecide(sites, head(wr), null));
  if ((decs === null)) {
    return fn;
  } else {
    const fl = tail(wr);
    const need = xaAirPwfNeed(xaAirPwfDecFlags(decs, null), xaAirPwfFlagMap(nth(1n, fl), new Map()), new Map());
    const bv = xaAirListToVec(xaAirPwfRwBlocks(blocks, 0n, nb, blkidx, xaAirPwfBflags(nth(1n, fl), need, new Map()), null));
    const sr = xaAirPwfRwSites(decs, bv, uses, fl, new Map(), null, nb);
    const fn1 = xaAirOptRebuildFn(fn, xaAirPwfAssemble(bv, 0n, nb, nth(1n, sr), nth(2n, sr), null));
    if (al_truthy(xaAirPwfAnyElimP(decs))) {
      return xaAirOptLCfgDce(fn1);
    } else {
      return fn1;
    }
  }
}

/** True when some decision is a proof t (a site whose checks the rewrite bypasses entirely). */
export function xaAirPwfAnyElimP(decs: unknown): unknown {
  if ((decs === null)) {
    return null;
  } else if (al_eq(tail(head(decs)), true)) {
    return true;
  } else {
    return xaAirPwfAnyElimP(tail(decs));
  }
}

/**
 * Thread writable-container proofs between the chained inline FBIP updates of AIR-L function `fn` (see the module
 * header). A function without an ownership probe is returned unchanged after one cheap scan.
 */
export function xaAirOptPwfFn(fn: unknown): unknown {
  const blocks = xaAirFnBlocks(fn);
  const nb = (vecp(blocks) ? al_len(blocks) : 0n);
  if (((nb < 4n) || (!(al_truthy(xaAirPwfAnyProbeP(blocks, 0n, nb)))))) {
    return fn;
  } else {
    return xaAirPwfRun(fn, blocks, nb);
  }
}

