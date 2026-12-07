// [Alien pure view (ts) | 133 fns, 0 structs | 0 effectful]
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
function al_sub(s: any, i: any, j: any): any { // sub: byte-string slice. APPROXIMATE: a cut inside a multi-byte character decodes to U+FFFD (JS strings cannot hold raw bytes)
  if (typeof s !== "string") return s.slice(al_idx(i), al_idx(j));
  return new TextDecoder().decode(al_bytes(s).slice(al_idx(i), al_idx(j)));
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
                                                                                                                          al_equal(op, "l.fmin") ||
                                                                                                                          (
                                                                                                                            al_equal(op, "l.fmax") ||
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
 * ever added on edges, so the walk can stop there), and an allowlisted one drops any proof of the name it defines.
 */
export function xaAirPwfXfer(insts: unknown, i: unknown, n: unknown, st: unknown): unknown {
  if ((i >= n)) {
    return st;
  } else if (al_truthy(xaAirPwfSafeInstP(xaAirVInstAt(insts, i)))) {
    return xaAirPwfXfer(insts, al_wrap((i + 1n)), n, xaAirPwfKill(st, xaAirPwfDst(xaAirVInstAt(insts, i))));
  } else {
    return new Map();
  }
}

/** Proofs `st` without any proof of the SSA name `k` (a name being bound anew). */
export function xaAirPwfKill(st: unknown, k: unknown): unknown {
  if (((!(k === null)) && st.has(k))) {
    return mapDel(st, k);
  } else {
    return st;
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
 * Fresh name `pfx<n>` unused by the function's value table and block index; `fl` is `(n flags valtbl blkidx memo)`.
 * Returns `(name . fl)`.
 */
export function xaAirPwfFresh(pfx: unknown, fl: unknown): unknown {
  const nm = (pfx + al_str(nth(0n, fl)));
  const fl1 = cons(al_wrap((nth(0n, fl) + 1n)), tail(fl));
  if (((!(((nth(2n, fl)).get(nm) ?? null) === null)) || (!(((nth(3n, fl)).get(nm) ?? null) === null)))) {
    return xaAirPwfFresh(pfx, fl1);
  } else {
    return cons(nm, fl1);
  }
}

/**
 * Mode `mode` of a join value at a cycle header (`hdr`), where every proof becomes a flag: `(yes kind)` turns into
 * `(flag kind)`, so xa-air-pwf-uncarry-fn can always revoke it.
 */
export function xaAirPwfHdrMode(mode: unknown, hdr: unknown): unknown {
  if ((al_truthy(hdr) && pairp(mode) && al_eq(head(mode), sym("yes")))) {
    return [sym("flag"), nth(1n, mode)];
  } else {
    return mode;
  }
}

/**
 * Proofs of the parameters `params` (from index `j`) of join `b` added to `st`, creating flags as needed: `(st . fl)`.
 * A parameter without a proof on every edge loses any proof of its name (it is bound anew here).
 */
export function xaAirPwfJoinParams(b: unknown, params: unknown, j: unknown, es: unknown, sts: unknown, st: unknown, fl: unknown, hdr: unknown): unknown {
  if ((params === null)) {
    return cons(st, fl);
  } else {
    const q = head(params);
    const mode = (
      al_equal(al_str(xaAirVParamType(q)), "val")
        ? xaAirPwfHdrMode(xaAirPwfParamMode(es, sts, j, null, true, null), hdr)
        : null
    );
    if ((mode === null)) {
      return xaAirPwfJoinParams(b, tail(params), al_wrap((j + 1n)), es, sts, xaAirPwfKill(st, xaAirVParamName(q)), fl, hdr);
    } else if (al_eq(head(mode), sym("yes"))) {
      return xaAirPwfJoinParams(b, tail(params), al_wrap((j + 1n)), es, sts, mapPut(st, xaAirVParamName(q), cons(nth(1n, mode), true)), fl, hdr);
    } else {
      const nf = xaAirPwfNewFlag(b, j, mode, es, sts, fl);
      return xaAirPwfJoinParams(b, tail(params), al_wrap((j + 1n)), es, sts, mapPut(st, xaAirVParamName(q), cons(nth(1n, mode), head(nf))), tail(nf), hdr);
    }
  }
}

/**
 * New flag for join value `j` (parameter index or SSA name) of block `b` in mode `mode`: `(name . fl)`. The name is
 * memoized by block and join value, so both walks name the flag of one join alike.
 */
export function xaAirPwfNewFlag(b: unknown, j: unknown, mode: unknown, es: unknown, sts: unknown, fl: unknown): unknown {
  const key = (al_str(b) + (stringp(j) ? (" v" + j) : (" p" + al_str(j))));
  const old = ((nth(4n, fl)).get(key) ?? null);
  const nr = ((old === null) ? xaAirPwfFresh("pwf_", fl) : cons(old, fl));
  const fl1 = tail(nr);
  const rec = [head(nr), b, nth(1n, mode), xaAirPwfFlagArgs(es, sts, j, nth(1n, mode), null)];
  return cons(
    head(nr),
    [
      nth(0n, fl1),
      cons(rec, nth(1n, fl1)),
      nth(2n, fl1),
      nth(3n, fl1),
      mapPut(nth(4n, fl1), key, head(nr))
    ]
  );
}

/**
 * Proofs of the values `ks` that reach join `b` unchanged but with differing proofs on its edges (any proof at a
 * cycle header `hdr`), added to `st`: a value proven or flagged with one kind on some edges gets a fresh flag.
 * Returns `(st . fl)`.
 */
export function xaAirPwfJoinVals(b: unknown, ks: unknown, es: unknown, sts: unknown, st: unknown, fl: unknown, hdr: unknown): unknown {
  if ((ks === null)) {
    return cons(st, fl);
  } else {
    const mode = xaAirPwfHdrMode(xaAirPwfParamMode(es, sts, head(ks), null, true, null), hdr);
    if ((pairp(mode) && al_eq(head(mode), sym("flag")))) {
      const nf = xaAirPwfNewFlag(b, head(ks), mode, es, sts, fl);
      return xaAirPwfJoinVals(b, tail(ks), es, sts, mapPut(st, head(ks), cons(nth(1n, mode), head(nf))), tail(nf), hdr);
    } else {
      return xaAirPwfJoinVals(b, tail(ks), es, sts, st, fl, hdr);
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
 * parameter with a proof on some edge, gets a flag instead. At a cycle header (`hdr`, the second walk's dominance
 * data) every proof is a flag, since a back edge's state is the first walk's exit state of its source block, and only
 * a value defined in a block that strictly dominates `b` keeps one: a parameter of `b` is bound anew by each edge and
 * a value defined inside the cycle is defined anew on each trip, so their back-edge proofs describe stale values.
 */
export function xaAirPwfJoin(b: unknown, params: unknown, es: unknown, exits: unknown, wsite: unknown, fl: unknown, hdr: unknown): unknown {
  const sts = xaAirPwfEdgeSts(es, exits, wsite, null);
  const st0 = head(sts);
  const base = (al_truthy(hdr) ? new Map() : xaAirPwfMeetKeys(mapKeys(st0), st0, tail(sts), new Map()));
  const ks = mapKeys(xaAirPwfCandKeys(sts, base, new Map()));
  const vr = xaAirPwfJoinVals(b, (al_truthy(hdr) ? xaAirPwfOuterKeys(ks, b, hdr, null) : ks), es, sts, base, fl, hdr);
  return xaAirPwfJoinParams(b, params, 0n, es, sts, head(vr), tail(vr), hdr);
}

/**
 * The names of `ks` defined in a block that strictly dominates block `b` (`dom` = `(def-blocks . idom)`), consed onto
 * `acc`.
 */
export function xaAirPwfOuterKeys(ks: unknown, b: unknown, dom: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return acc;
  } else if (al_truthy((() => {
    const db = (head(dom).get(head(ks)) ?? null);
    return ((!(db === null)) ? ((!(db === b)) ? xaAirVDomP(db, b, tail(dom)) : null) : null);
  })())) {
    return xaAirPwfOuterKeys(tail(ks), b, dom, cons(head(ks), acc));
  } else {
    return xaAirPwfOuterKeys(tail(ks), b, dom, acc);
  }
}

/** Map from every SSA name of the blocks `b..nb-1` (block parameters and instruction destinations) to its block. */
export function xaAirPwfDefBlks(blocks: unknown, b: unknown, nb: unknown, m: unknown): unknown {
  if ((b >= nb)) {
    return m;
  } else {
    const blk = al_vec_ref(blocks, b);
    return xaAirPwfDefBlks(blocks, al_wrap((b + 1n)), nb, xaAirPwfDefInsts(xaAirBlkInsts(blk), 0n, b, xaAirPwfDefParams(xaAirBlkParams(blk), b, m)));
  }
}

/** Map `m` with each parameter name of `ps` mapped to block `b`. */
export function xaAirPwfDefParams(ps: unknown, b: unknown, m: unknown): unknown {
  if ((ps === null)) {
    return m;
  } else {
    return xaAirPwfDefParams(tail(ps), b, mapPut(m, xaAirVParamName(head(ps)), b));
  }
}

/** Map `m` with the destination of each instruction of `insts` (from index `i`) mapped to block `b`. */
export function xaAirPwfDefInsts(insts: unknown, i: unknown, b: unknown, m: unknown): unknown {
  if ((i >= xaAirVNinsts(insts))) {
    return m;
  } else {
    const d = xaAirPwfDst(xaAirVInstAt(insts, i));
    return xaAirPwfDefInsts(insts, al_wrap((i + 1n)), b, ((d === null) ? m : mapPut(m, d, b)));
  }
}

/** Map from block index to the list of its predecessor blocks, from the in-edge map `preds` over the blocks `ks`. */
export function xaAirPwfPredBlks(ks: unknown, preds: unknown, m: unknown): unknown {
  if ((ks === null)) {
    return m;
  } else {
    return xaAirPwfPredBlks(tail(ks), preds, mapPut(m, head(ks), xaAirPwfEdgeSrcs((preds.get(head(ks)) ?? null), null)));
  }
}

/** Source blocks of the in-edges `es`, consed onto `acc`. */
export function xaAirPwfEdgeSrcs(es: unknown, acc: unknown): unknown {
  if ((es === null)) {
    return acc;
  } else {
    return xaAirPwfEdgeSrcs(tail(es), cons(nth(0n, head(es)), acc));
  }
}

/** Dominance data of the second walk: `(def-blocks . idom)` over the reverse post-order `rr` (`(rpo . ranks)`). */
export function xaAirPwfDomInfo(rr: unknown, blocks: unknown, nb: unknown, preds: unknown): unknown {
  return cons(
    xaAirPwfDefBlks(blocks, 0n, nb, new Map()),
    xaAirVComputeIdomLoop(
      head(rr),
      xaAirPwfPredBlks(mapKeys(preds), preds, new Map()),
      mapPut(new Map(), 0n, 0n),
      xaAirOptRnMap(head(rr), tail(rr))
    )
  );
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

/** True when some in-edge of `es` comes from a block with no reverse post-order rank (unreachable from the entry). */
export function xaAirPwfUnreachP(es: unknown, rn: unknown): unknown {
  if ((es === null)) {
    return null;
  } else if ((xaAirOptRnGet(rn, nth(0n, head(es))) === null)) {
    return true;
  } else {
    return xaAirPwfUnreachP(tail(es), rn);
  }
}

/**
 * Barrier blocks start with no proofs: the entry, exception handlers, targets of unmodelled transfers and blocks
 * with an unreachable predecessor (cycle headers only in the first walk, see xa-air-pwf-walk).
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
              : al_or(xaAirVHasAttrP(xaAirBlkAttrs(blk), "handler"), () => xaAirPwfUnreachP(es, rn))
          )
      )
  );
}

/**
 * True when the second walk may carry proofs into cycle header `blk`: at most 6 parameters. A flag is one more value
 * live around the whole loop, and in a loop that already carries more (bench/tsdb's 13-parameter Gorilla encoder,
 * whose appends run only every few iterations) the extra spill cost more than the skipped checks saved.
 */
export function xaAirPwfCarryOkP(blk: unknown): unknown {
  return al_bool((xaListLen(xaAirBlkParams(blk)) <= 6n));
}

/**
 * Forward proof walk over the blocks of `rpo` (reverse post-order): `(exits fl hdrs)`, `exits` mapping each walked
 * block to the proofs at the end of its instructions and `hdrs` the cycle headers that may carry proofs. The first
 * walk (`pass2` nil) starts every cycle header empty; the second (`pass2` its dominance data, see
 * xa-air-pwf-dom-info) joins those of `hdrs` (xa-air-pwf-carry-ok-p), with the first walk's exits seeded into `exits`
 * (every block's own entry is rewritten before a later block reads it, so only back edges see a seeded state).
 */
export function xaAirPwfWalk(rpo: unknown, blocks: unknown, preds: unknown, irr: unknown, rn: unknown, wsite: unknown, exits: unknown, fl: unknown, pass2: unknown, hdrs: unknown): unknown {
  if ((rpo === null)) {
    return [exits, fl, hdrs];
  } else {
    const b = head(rpo);
    const blk = al_vec_ref(blocks, b);
    const es = (preds.get(b) ?? null);
    const hard = xaAirPwfBarrierP(b, blk, es, irr, rn);
    const cyc = ((!al_truthy(hard)) ? xaAirPwfRetreatP(es, xaAirOptRnGet(rn, b), rn) : null);
    const carry = (al_truthy(cyc) ? xaAirPwfCarryOkP(blk) : null);
    const jr = (
      (al_truthy(hard) || (al_truthy(cyc) && (!(al_truthy(pass2) && al_truthy(carry)))))
        ? cons(new Map(), fl)
        : xaAirPwfJoin(b, xaAirBlkParams(blk), es, exits, wsite, fl, (al_truthy(cyc) ? pass2 : null))
    );
    const insts = xaAirBlkInsts(blk);
    const st = xaAirPwfXfer(insts, 0n, xaAirVNinsts(insts), head(jr));
    return xaAirPwfWalk(tail(rpo), blocks, preds, irr, rn, wsite, mapPut(exits, b, st), tail(jr), pass2, (al_truthy(carry) ? mapPut(hdrs, b, true) : hdrs));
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

/**
 * Block `p` with flag arguments on its `jump`/`br` edges and flag parameters for its own needed flags. A cycle
 * header of the second walk (`hdrs`) also names each of its flags in a `pwfc-<flag>` attribute for
 * xa-air-pwf-uncarry-fn.
 */
export function xaAirPwfRwBlock(blk: unknown, p: unknown, blkidx: unknown, bflags: unknown, hdrs: unknown): unknown {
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
      (hdrs.has(p) ? xaAirPwfCarryAttrs(recs, xaAirBlkAttrs(blk)) : xaAirBlkAttrs(blk))
    );
  }
}

/** Block attributes `attrs` with a `pwfc-<flag>` entry for each flag record of `recs`. */
export function xaAirPwfCarryAttrs(recs: unknown, attrs: unknown): unknown {
  if ((recs === null)) {
    return attrs;
  } else {
    return xaAirPwfCarryAttrs(tail(recs), cons(("pwfc-" + nth(0n, head(recs))), attrs));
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
export function xaAirPwfRwBlocks(blocks: unknown, b: unknown, nb: unknown, blkidx: unknown, bflags: unknown, hdrs: unknown, acc: unknown): unknown {
  if ((b >= nb)) {
    return reverse(acc);
  } else {
    return xaAirPwfRwBlocks(blocks, al_wrap((b + 1n)), nb, blkidx, bflags, hdrs, cons(xaAirPwfRwBlock(al_vec_ref(blocks, b), b, blkidx, bflags, hdrs), acc));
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
 * Both proof walks: the first with cycle headers as barriers, then, when it met a cycle header that may carry proofs,
 * the second seeded with the first walk's exits and flag-name memo (its own flag records start empty) and given the
 * dominance data its header joins need. Returns `(exits fl hdrs)`.
 */
export function xaAirPwfWalks(rr: unknown, blocks: unknown, preds: unknown, irr: unknown, wsite: unknown, fl0: unknown): unknown {
  const w1 = xaAirPwfWalk(head(rr), blocks, preds, irr, tail(rr), wsite, new Map(), fl0, null, new Map());
  if ((al_len(nth(2n, w1)) === 0n)) {
    return w1;
  } else {
    const fl1 = nth(1n, w1);
    return xaAirPwfWalk(head(rr), blocks, preds, irr, tail(rr), wsite, nth(0n, w1), [nth(0n, fl1), null, nth(2n, fl1), nth(3n, fl1), nth(4n, fl1)], xaAirPwfDomInfo(rr, blocks, al_len(blocks), preds), new Map());
  }
}

/**
 * Flag records `recs` with every forwarded incoming flag that no record of `names` defines replaced by 0 (a
 * first-walk flag that the second walk did not recreate; a 0 always runs the checks).
 */
export function xaAirPwfSanitize(recs: unknown, names: unknown, acc: unknown): unknown {
  if ((recs === null)) {
    return reverse(acc);
  } else {
    const r = head(recs);
    return xaAirPwfSanitize(tail(recs), names, cons([nth(0n, r), nth(1n, r), nth(2n, r), xaAirPwfSanitizeArgs(nth(3n, r), names, null)], acc));
  }
}

/** Edge arguments `args` of one flag record with undefined incoming flags replaced by 0. */
export function xaAirPwfSanitizeArgs(args: unknown, names: unknown, acc: unknown): unknown {
  if ((args === null)) {
    return reverse(acc);
  } else {
    const o = tail(head(args));
    return xaAirPwfSanitizeArgs(tail(args), names, cons(
      (
        (al_eq(xaAirVOpTag(o), sym("var")) && (!names.has(xaAirVOpArg1(o))))
          ? cons(head(head(args)), [sym("imm-i"), 0n])
          : head(args)
      ),
      acc
    ));
  }
}

/**
 * Run the pass on a function that has at least one ownership probe: sites, proof walks, decisions, needed flags and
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
      : xaAirPwfWalks(rr, blocks, preds, tail(cfg), xaAirPwfWsite(sites, new Map()), [0n, null, xaAirFnValtbl(fn), blkidx, new Map()])
  );
  const decs = ((wr === null) ? null : xaAirPwfDecide(sites, nth(0n, wr), null));
  if ((decs === null)) {
    return fn;
  } else {
    const fl = nth(1n, wr);
    const fm = xaAirPwfFlagMap(nth(1n, fl), new Map());
    const recs = xaAirPwfSanitize(nth(1n, fl), fm, null);
    const need = xaAirPwfNeed(xaAirPwfDecFlags(decs, null), xaAirPwfFlagMap(recs, new Map()), new Map());
    const bv = xaAirListToVec(xaAirPwfRwBlocks(blocks, 0n, nb, blkidx, xaAirPwfBflags(recs, need, new Map()), nth(2n, wr), null));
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
 * header). A function without an ownership probe is returned unchanged after one cheap scan. When the entry block
 * heads a loop (a self tail call whose parameter guards all folded away), the walks run on a copy with a fresh
 * parameter-passing entry block in front (xa-air-opt-licm-entry-pre), so the old entry can take flag parameters;
 * the copy is kept only when the pass rewrote something.
 */
export function xaAirOptPwfFn(fn: unknown): unknown {
  const blocks = xaAirFnBlocks(fn);
  const nb = (vecp(blocks) ? al_len(blocks) : 0n);
  if (((nb < 4n) || (!(al_truthy(xaAirPwfAnyProbeP(blocks, 0n, nb)))))) {
    return fn;
  } else if ((!(al_truthy(xaAirPwfEntryLoopP(blocks, 0n, nb, xaAirBlkName(al_vec_ref(blocks, 0n))))))) {
    return xaAirPwfRun(fn, blocks, nb);
  } else {
    const fn1 = xaAirOptRebuildFn(
      fn,
      xaAirListToVec(
        xaAirOptLicmEntryPre(
          xaAirOptLicmVecToList(blocks, al_wrap((nb - 1n)), null),
          null,
          xaAirFnBlkidx(fn),
          xaAirFnValtbl(fn)
        )
      )
    );
    const b1 = xaAirFnBlocks(fn1);
    const fn2 = xaAirPwfRun(fn1, b1, al_len(b1));
    if (al_eq(fn2, fn1)) {
      return fn;
    } else {
      return fn2;
    }
  }
}

/** True when the terminator of some block of `b..nb-1` names the entry block `ename` (a loop through the entry). */
export function xaAirPwfEntryLoopP(blocks: unknown, b: unknown, nb: unknown, ename: unknown): unknown {
  if ((b >= nb)) {
    return null;
  } else if (al_truthy((() => {
    const term = xaAirBlkTerm(al_vec_ref(blocks, b));
    return ((!(term === null)) ? xaAirPwfNamesBlkP(xaAirTermArgs(term), ename) : null);
  })())) {
    return true;
  } else {
    return xaAirPwfEntryLoopP(blocks, al_wrap((b + 1n)), nb, ename);
  }
}

/** True when some `blk-ref` operand of `ops` names the block `bname`. */
export function xaAirPwfNamesBlkP(ops: unknown, bname: unknown): unknown {
  if ((ops === null)) {
    return null;
  } else if ((pairp(head(ops)) &&
    al_eq(xaAirVOpTag(head(ops)), sym("blk-ref")) &&
    al_equal(xaAirVOpArg1(head(ops)), bname))) {
    return true;
  } else {
    return xaAirPwfNamesBlkP(tail(ops), bname);
  }
}

/**
 * `(cm . dead)` over the blocks `b..nb-1`: `cm` maps each block name with `pwfc-` flags to the set of their parameter
 * indices, `dead` is the set of those flag names.
 */
export function xaAirPwfCarryMap(blocks: unknown, b: unknown, nb: unknown, cm: unknown, dead: unknown): unknown {
  if ((b >= nb)) {
    return cons(cm, dead);
  } else {
    const blk = al_vec_ref(blocks, b);
    const names = xaAirPwfCarryNames(xaAirBlkAttrs(blk), new Map());
    if ((al_len(names) === 0n)) {
      return xaAirPwfCarryMap(blocks, al_wrap((b + 1n)), nb, cm, dead);
    } else {
      return xaAirPwfCarryMap(blocks, al_wrap((b + 1n)), nb, mapPut(cm, xaAirBlkName(blk), xaAirPwfCarryIdx(xaAirBlkParams(blk), 0n, names, new Map())), xaAirPwfCarryAdd(mapKeys(names), dead));
    }
  }
}

/** Set `dead` with the names of `ns` added. */
export function xaAirPwfCarryAdd(ns: unknown, dead: unknown): unknown {
  if ((ns === null)) {
    return dead;
  } else {
    return xaAirPwfCarryAdd(tail(ns), mapPut(dead, head(ns), true));
  }
}

/** Set of the flag names that the `pwfc-` attributes of `attrs` name. */
export function xaAirPwfCarryNames(attrs: unknown, acc: unknown): unknown {
  if ((attrs === null)) {
    return acc;
  } else if ((stringp(head(attrs)) && al_truthy(stringEqAt(head(attrs), 0n, "pwfc-")))) {
    return xaAirPwfCarryNames(tail(attrs), mapPut(acc, al_sub(head(attrs), 5n, al_len(head(attrs))), true));
  } else {
    return xaAirPwfCarryNames(tail(attrs), acc);
  }
}

/** Set of the indices (from `j`) of the parameters of `params` named in `names`. */
export function xaAirPwfCarryIdx(params: unknown, j: unknown, names: unknown, acc: unknown): unknown {
  if ((params === null)) {
    return acc;
  } else {
    return xaAirPwfCarryIdx(tail(params), al_wrap((j + 1n)), names, (names.has(xaAirVParamName(head(params))) ? mapPut(acc, j, true) : acc));
  }
}

/** The elements of `xs` (from index `j`) whose indices are not in the set `ix`. */
export function xaAirPwfDropIdx(xs: unknown, j: unknown, ix: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    return xaAirPwfDropIdx(tail(xs), al_wrap((j + 1n)), ix, (ix.has(j) ? acc : cons(head(xs), acc)));
  }
}

/** Terminator operands `targs` with the flag arguments of every edge into a flagged header (`cm`) dropped. */
export function xaAirPwfUncarryTargs(targs: unknown, cm: unknown, acc: unknown): unknown {
  if ((targs === null)) {
    return reverse(acc);
  } else {
    const o = head(targs);
    const ix = ((pairp(o) && al_eq(xaAirVOpTag(o), sym("blk-ref"))) ? (cm.get(xaAirVOpArg1(o)) ?? null) : null);
    return xaAirPwfUncarryTargs(tail(targs), cm, cons(
      (
        (ix === null)
          ? o
          : [sym("blk-ref"), xaAirVOpArg1(o), xaAirPwfDropIdx(xaAirVOpArg2(o), 0n, ix, null)]
      ),
      acc
    ));
  }
}

/**
 * Instructions of a block whose terminator `br c T F` tests `c = (l.eq 0 0)`, a revoked flag's site test: the
 * test's definition dropped when it is `c`'s only use, else unchanged (`(insts . jump-p)`).
 */
export function xaAirPwfUncarryTest(insts: unknown, term: unknown, uses: unknown): unknown {
  const n = xaAirVNinsts(insts);
  const last = ((n > 0n) ? xaAirVInstAt(insts, al_wrap((n - 1n))) : null);
  const targs = ((term === null) ? null : xaAirTermArgs(term));
  const c = (
    ((!(term === null)) && al_equal(al_str(xaAirTermOp(term)), "br") && (xaListLen(targs) === 3n))
      ? xaAirPwfVar(head(targs))
      : null
  );
  const largs = ((last === null) ? null : xaAirInstArgs(last));
  if (((!(c === null)) &&
    al_equal(xaAirPwfDst(last), c) &&
    al_equal(xaAirPwfOp(last), "l.eq") &&
    al_equal((uses.get(c) ?? null), 1n) &&
    (xaListLen(largs) === 2n) &&
    al_truthy(xaAirPwfImmP(nth(0n, largs), 0n)) &&
    al_truthy(xaAirPwfImmP(nth(1n, largs), 0n)))) {
    return cons(xaAirPwfTake(insts, 0n, al_wrap((n - 1n)), null, null), true);
  } else {
    return cons(insts, null);
  }
}

/**
 * The blocks `b..nb-1` of `bv` (flag substitution already applied) without the flag parameters of the headers in
 * `cm`, without their in-edge flag arguments, and with each site test on a revoked flag folded to a jump to its
 * check block, as a list.
 */
export function xaAirPwfUncarryBlocks(bv: unknown, b: unknown, nb: unknown, cm: unknown, uses: unknown, acc: unknown): unknown {
  if ((b >= nb)) {
    return reverse(acc);
  } else {
    const blk = al_vec_ref(bv, b);
    const term = xaAirBlkTerm(blk);
    const ix = (cm.get(xaAirBlkName(blk)) ?? null);
    const tr = xaAirPwfUncarryTest(xaAirBlkInsts(blk), term, uses);
    const nterm = ((term === null) ? term : (al_truthy(tail(tr)) ? xaAirMkTerm("jump", [nth(1n, xaAirTermArgs(term))], xaAirTermSrc(term), null) : xaAirMkTerm(
      xaAirTermOp(term),
      xaAirPwfUncarryTargs(xaAirTermArgs(term), cm, null),
      xaAirTermSrc(term),
      xaAirTermAttrs(term)
    )));
    return xaAirPwfUncarryBlocks(bv, al_wrap((b + 1n)), nb, cm, uses, cons(
      xaAirMkBlk(
        xaAirBlkId(blk),
        xaAirBlkName(blk),
        ((ix === null) ? xaAirBlkParams(blk) : xaAirPwfDropIdx(xaAirBlkParams(blk), 0n, ix, null)),
        head(tr),
        nterm,
        xaAirBlkAttrs(blk)
      ),
      acc
    ));
  }
}

/** Substitution map that replaces each flag name of `ns` by the immediate 0. */
export function xaAirPwfZeroSubst(ns: unknown, m: unknown): unknown {
  if ((ns === null)) {
    return m;
  } else {
    return xaAirPwfZeroSubst(tail(ns), mapPut(m, head(ns), [sym("imm-i"), 0n]));
  }
}

/**
 * Revoke every loop-carried writable flag of AIR-L function `fn`: the `pwfc-` flag parameters of each cycle header
 * are removed with their edge arguments, every use becomes 0 and each site test on one jumps to its full checks,
 * which then run on every iteration. The ACR pass calls this before it puts a preemption poll, a GC safepoint that
 * may move or retire a container, at every cycle header.
 */
export function xaAirPwfUncarryFn(fn: unknown): unknown {
  const blocks = xaAirFnBlocks(fn);
  const nb = (vecp(blocks) ? al_len(blocks) : 0n);
  const cd = xaAirPwfCarryMap(blocks, 0n, nb, new Map(), new Map());
  if ((al_len(head(cd)) === 0n)) {
    return fn;
  } else {
    const bv = xaAirOptApplySubstBlks(blocks, 0n, nb, xaAirPwfZeroSubst(mapKeys(tail(cd)), new Map()), null);
    const uses = xaAirPwfUses(bv, 0n, nb, new Map());
    return xaAirOptRebuildFn(fn, xaAirListToVec(xaAirPwfUncarryBlocks(bv, 0n, nb, head(cd), uses, null)));
  }
}

/** True when AIR-H instruction `ins` is a freeze site (a call of `rt_fbip_strbuf_to_str` on one variable). */
export function xaAirSbfSiteP(ins: unknown): unknown {
  const args = xaAirInstArgs(ins);
  return (
    al_equal(xaAirPwfOp(ins), "call.rt") &&
    (
      al_bool((xaListLen(args) === 2n)) &&
      (
        al_equal(xaAirVCalleeName(args), "rt_fbip_strbuf_to_str") &&
        al_eq(xaAirVOpTag(nth(1n, args)), sym("var"))
      )
    )
  );
}

/** True when some instruction of the blocks `b..nb-1` (from instruction `i` of block `b`) is a freeze site. */
export function xaAirSbfAnyP(blocks: unknown, b: unknown, nb: unknown, i: unknown): unknown {
  if ((b >= nb)) {
    return null;
  } else if ((i >= xaAirVNinsts(xaAirBlkInsts(al_vec_ref(blocks, b))))) {
    return xaAirSbfAnyP(blocks, al_wrap((b + 1n)), nb, 0n);
  } else if (al_truthy(xaAirSbfSiteP(xaAirVInstAt(xaAirBlkInsts(al_vec_ref(blocks, b)), i)))) {
    return true;
  } else {
    return xaAirSbfAnyP(blocks, b, nb, al_wrap((i + 1n)));
  }
}

/**
 * Operands whose value instruction `ins` may return: the operand of a check, a refinement or a copy, both arms of a
 * select, and the builder of a builder routine (an append or clear returns its builder when it reuses it in place;
 * `strbuf-new` takes a capacity, not a builder, and always returns a fresh one).
 */
export function xaAirSbfAliasOps(ins: unknown): unknown {
  const op = xaAirPwfOp(ins);
  const args = xaAirInstArgs(ins);
  const rtn = ((al_equal(op, "call.rt") && pairp(tail(args))) ? xaAirVCalleeName(args) : null);
  if ((al_equal(op, "h.check") || al_equal(op, "h.refine") || al_equal(op, "l.copy"))) {
    return args;
  } else if ((al_equal(op, "h.select") || al_equal(op, "l.select"))) {
    return tail(args);
  } else if (((!(rtn === null)) && (!(al_equal(rtn, "rt_b_strbuf_new"))) && al_truthy(xaWordStrbufRtP(rtn)))) {
    return [nth(1n, args)];
  } else {
    return null;
  }
}

/** True when the SSA name `m` is a variable operand of `ops` (at any depth). */
export function xaAirSbfNamesP(m: unknown, ops: unknown): unknown {
  return xaAirSbfInP(m, xaAirSbfVars(ops, null));
}

/** True when `m` is an element of the list `xs`. */
export function xaAirSbfInP(m: unknown, xs: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else if (al_equal(head(xs), m)) {
    return true;
  } else {
    return xaAirSbfInP(m, tail(xs));
  }
}

/** Key of parameter `j` of block `b` in the incoming-argument map. */
export function xaAirSbfPkey(b: unknown, j: unknown): unknown {
  return (al_str(b) + (" " + al_str(j)));
}

/** Map `m` with use record `u` added to the list of SSA name `n`. */
export function xaAirSbfAdd(m: unknown, n: unknown, u: unknown): unknown {
  const old = (m.get(n) ?? null);
  return mapPut(m, n, cons(u, ((old === null) ? null : old)));
}

/** True when operand worklist `stk` contains a block reference at any depth. */
export function xaAirSbfBlkrefP(stk: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else if ((!pairp(head(stk)))) {
    return xaAirSbfBlkrefP(tail(stk));
  } else if (al_eq(head(head(stk)), sym("blk-ref"))) {
    return true;
  } else {
    return xaAirSbfBlkrefP(xaAppendFast(head(stk), tail(stk)));
  }
}

/** Use records `(b pos kind x)` of every `var` (at any depth) of operand worklist `stk` into map `m`. */
export function xaAirSbfUseStk(stk: unknown, b: unknown, pos: unknown, kind: unknown, x: unknown, m: unknown): unknown {
  if ((stk === null)) {
    return m;
  } else {
    const o = head(stk);
    if ((!pairp(o))) {
      return xaAirSbfUseStk(tail(stk), b, pos, kind, x, m);
    } else if ((al_eq(head(o), sym("var")) && pairp(tail(o)))) {
      return xaAirSbfUseStk(tail(stk), b, pos, kind, x, xaAirSbfAdd(m, nth(1n, o), [b, pos, kind, x]));
    } else {
      return xaAirSbfUseStk(xaAppendFast(o, tail(stk)), b, pos, kind, x, m);
    }
  }
}

/** Variable names (at any depth) of operand worklist `stk`, consed onto `acc`. */
export function xaAirSbfVars(stk: unknown, acc: unknown): unknown {
  if ((stk === null)) {
    return acc;
  } else {
    const o = head(stk);
    if ((!pairp(o))) {
      return xaAirSbfVars(tail(stk), acc);
    } else if ((al_eq(head(o), sym("var")) && pairp(tail(o)))) {
      return xaAirSbfVars(tail(stk), cons(nth(1n, o), acc));
    } else {
      return xaAirSbfVars(xaAppendFast(o, tail(stk)), acc);
    }
  }
}

/**
 * Scan state `(defs uses pin)` with the arguments `args` (from index `j`) of an edge into block index `tg`: each
 * variable gets an 'arg use `(tg . j)` and joins the incoming list of that parameter.
 */
export function xaAirSbfArgUses(args: unknown, j: unknown, tg: unknown, b: unknown, pos: unknown, sc: unknown): unknown {
  if ((args === null)) {
    return sc;
  } else {
    const a = head(args);
    return xaAirSbfArgUses(tail(args), al_wrap((j + 1n)), tg, b, pos, (
      al_eq(xaAirVOpTag(a), sym("var"))
        ? [
          nth(0n, sc),
          xaAirSbfAdd(nth(1n, sc), xaAirVOpArg1(a), [b, pos, sym("arg"), cons(tg, j)]),
          xaAirSbfAdd(nth(2n, sc), xaAirSbfPkey(tg, j), xaAirVOpArg1(a))
        ]
        : sc
    ));
  }
}

/**
 * Scan state with the terminator operands `targs` of block `b`: jump and br targets bind arguments, and any other
 * operand is an opaque use.
 */
export function xaAirSbfTermUses(targs: unknown, b: unknown, pos: unknown, blkidx: unknown, sc: unknown): unknown {
  if ((targs === null)) {
    return sc;
  } else {
    const o = head(targs);
    const tg = (
      (pairp(o) && al_eq(xaAirVOpTag(o), sym("blk-ref")))
        ? (blkidx.get(xaAirVOpArg1(o)) ?? null)
        : null
    );
    return xaAirSbfTermUses(tail(targs), b, pos, blkidx, (
      (tg === null)
        ? [nth(0n, sc), xaAirSbfUseStk([o], b, pos, sym("opaque"), null, nth(1n, sc)), nth(2n, sc)]
        : xaAirSbfArgUses(xaAirVOpArg2(o), 0n, tg, b, pos, sc)
    ));
  }
}

/** Definition records `(b -1 nil j)` of the parameters `ps` (from index `j`) of block `b` into map `m`. */
export function xaAirSbfParamDefs(ps: unknown, j: unknown, b: unknown, m: unknown): unknown {
  if ((ps === null)) {
    return m;
  } else {
    return xaAirSbfParamDefs(tail(ps), al_wrap((j + 1n)), b, mapPut(m, xaAirVParamName(head(ps)), [b, -1n, null, j]));
  }
}

/**
 * Scan state with the instructions `i..n-1` of block `b`: definitions `(b i ins)` and their operand uses ('inst,
 * or 'opaque for an instruction that names a block).
 */
export function xaAirSbfScanInsts(insts: unknown, i: unknown, n: unknown, b: unknown, sc: unknown): unknown {
  if ((i >= n)) {
    return sc;
  } else {
    const ins = xaAirVInstAt(insts, i);
    const args = xaAirInstArgs(ins);
    const d = xaAirPwfDst(ins);
    return xaAirSbfScanInsts(insts, al_wrap((i + 1n)), n, b, [
      ((d === null) ? nth(0n, sc) : mapPut(nth(0n, sc), d, [b, i, ins])),
      xaAirSbfUseStk(args, b, i, (al_truthy(xaAirSbfBlkrefP(args)) ? sym("opaque") : sym("inst")), ins, nth(1n, sc)),
      nth(2n, sc)
    ]);
  }
}

/** Scan state `(defs uses pin)` of the blocks `b..nb-1`; terminator uses sit at position `ninsts`. */
export function xaAirSbfScan(blocks: unknown, b: unknown, nb: unknown, blkidx: unknown, sc: unknown): unknown {
  if ((b >= nb)) {
    return sc;
  } else {
    const blk = al_vec_ref(blocks, b);
    const insts = xaAirBlkInsts(blk);
    const n = xaAirVNinsts(insts);
    const sc1 = xaAirSbfScanInsts(insts, 0n, n, b, [xaAirSbfParamDefs(xaAirBlkParams(blk), 0n, b, nth(0n, sc)), nth(1n, sc), nth(2n, sc)]);
    const term = xaAirBlkTerm(blk);
    return xaAirSbfScan(blocks, al_wrap((b + 1n)), nb, blkidx, ((term === null) ? sc1 : xaAirSbfTermUses(xaAirTermArgs(term), b, n, blkidx, sc1)));
  }
}

/**
 * Names the definition record `d` aliases: the alias operands of its instruction (xa-air-sbf-alias-ops), or every
 * argument passed to a block parameter.
 */
export function xaAirSbfDefLinks(d: unknown, pin: unknown): unknown {
  if ((d === null)) {
    return null;
  } else if ((nth(1n, d) === -1n)) {
    return (pin.get(xaAirSbfPkey(nth(0n, d), nth(3n, d))) ?? null);
  } else {
    return xaAirSbfVars(xaAirSbfAliasOps(nth(2n, d)), null);
  }
}

/**
 * Names the use records `us` of the SSA name `m` alias (the destination of an instruction that may return `m`, the
 * parameter a block argument binds), consed onto `acc`.
 */
export function xaAirSbfUseLinks(m: unknown, us: unknown, blocks: unknown, acc: unknown): unknown {
  if ((us === null)) {
    return acc;
  } else {
    const u = head(us);
    const k = nth(2n, u);
    const p = (
      al_eq(k, sym("arg"))
        ? nth(tail(nth(3n, u)), xaAirBlkParams(al_vec_ref(blocks, head(nth(3n, u)))))
        : null
    );
    const nm = (al_eq(k, sym("arg")) ? ((p === null) ? null : xaAirVParamName(p)) : ((al_eq(k, sym("inst")) && al_truthy(xaAirSbfNamesP(m, xaAirSbfAliasOps(nth(3n, u))))) ? xaAirPwfDst(nth(3n, u)) : null));
    return xaAirSbfUseLinks(m, tail(us), blocks, ((nm === null) ? acc : cons(nm, acc)));
  }
}

/** Class `cls` (name -> t) closed over the worklist `wl` (see xa-air-sbf-def-links and xa-air-sbf-use-links). */
export function xaAirSbfClass(wl: unknown, cls: unknown, defs: unknown, uses: unknown, pin: unknown, blocks: unknown): unknown {
  if ((wl === null)) {
    return cls;
  } else if (cls.has(head(wl))) {
    return xaAirSbfClass(tail(wl), cls, defs, uses, pin, blocks);
  } else {
    const m = head(wl);
    return xaAirSbfClass(xaAppendFast(
      xaAirSbfDefLinks((defs.get(m) ?? null), pin),
      xaAirSbfUseLinks(m, (uses.get(m) ?? null), blocks, tail(wl))
    ), mapPut(cls, m, true), defs, uses, pin, blocks);
  }
}

/**
 * True when every occurrence of SSA name `m` among call arguments `xs` (starting at 0-based index `j`) sits in a
 * direct `(var m)` operand whose bit is set in borrow mask `bm` (guaranteed non-escaping by `xa_comp_borrow.aln`).
 */
export function xaAirSbfBorrowArgsOkP(m: unknown, xs: unknown, j: unknown, bm: unknown): unknown {
  if ((xs === null)) {
    return true;
  } else {
    const a = head(xs);
    if ((pairp(a) && al_eq(head(a), sym("var")) && pairp(tail(a)) && (tail(tail(a)) === null))) {
      if (al_equal(nth(1n, a), m)) {
        return (
          (j < 60n)
            ? (
              (!((bm & al_wrap((1n << (j & 63n)))) === 0n))
                ? xaAirSbfBorrowArgsOkP(m, tail(xs), al_wrap((j + 1n)), bm)
                : null
            )
            : null
        );
      } else {
        return xaAirSbfBorrowArgsOkP(m, tail(xs), al_wrap((j + 1n)), bm);
      }
    } else if (al_truthy(xaAirSbfNamesP(m, [a]))) {
      return null;
    } else {
      return xaAirSbfBorrowArgsOkP(m, tail(xs), al_wrap((j + 1n)), bm);
    }
  }
}

/**
 * True when `ins` is a direct `call` carrying a verified `(attr bmask B)` and every occurrence of `m` in its
 * operands is lent to a proven `&` borrow slot (never a non-borrowing sibling argument or callee).
 */
export function xaAirSbfBorrowCallP(m: unknown, ins: unknown): unknown {
  if ((!(al_equal(xaAirPwfOp(ins), "call")))) {
    return null;
  } else {
    const bh = xaAirVGetAttr(xaAirInstAttrs(ins), "bmask");
    const args = xaAirInstArgs(ins);
    return (
      pairp(bh)
        ? (
          numberp(tail(bh))
            ? (
              (tail(bh) > 0n)
                ? (
                  pairp(args)
                    ? (
                      (!(al_truthy(xaAirSbfNamesP(m, [head(args)]))))
                        ? xaAirSbfBorrowArgsOkP(m, tail(args), 0n, tail(bh))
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
}

/**
 * True when the use record `u` of the class member `m` neither extends the class (a block argument, an alias
 * operand) nor only reads its value (the builder length, predicate, both to-str calls, identity/nil tests, or a
 * verified `&` borrow slot of a direct `call`).
 */
export function xaAirSbfEscapeP(m: unknown, u: unknown): unknown {
  const k = nth(2n, u);
  if (al_eq(k, sym("arg"))) {
    return null;
  } else if ((!(al_eq(k, sym("inst"))))) {
    return true;
  } else {
    const ins = nth(3n, u);
    const op = xaAirPwfOp(ins);
    const rtn = (al_equal(op, "call.rt") ? xaAirVCalleeName(xaAirInstArgs(ins)) : null);
    return al_bool((!(al_truthy(xaAirSbfNamesP(m, xaAirSbfAliasOps(ins))) ||
      al_equal(op, "h.is") ||
      al_equal(op, "h.eq") ||
      al_equal(op, "h.null") ||
      al_equal(rtn, "rt_b_strbuf_len") ||
      al_equal(rtn, "rt_b_strbufp") ||
      al_equal(rtn, "rt_b_strbuf_to_str") ||
      al_equal(rtn, "rt_fbip_strbuf_to_str") ||
      al_truthy(xaAirSbfBorrowCallP(m, ins)))));
  }
}

/** True when some use record of `us` (the uses of class member `m`) escapes. */
export function xaAirSbfAnyEscapeP(m: unknown, us: unknown): unknown {
  if ((us === null)) {
    return null;
  } else if (al_truthy(xaAirSbfEscapeP(m, head(us)))) {
    return true;
  } else {
    return xaAirSbfAnyEscapeP(m, tail(us));
  }
}

/** True when some use record of `us` lies in block `x` after position `pos` (-2: anywhere in the block). */
export function xaAirSbfUseInP(us: unknown, x: unknown, pos: unknown): unknown {
  if ((us === null)) {
    return null;
  } else if (((nth(0n, head(us)) === x) && (nth(1n, head(us)) > pos))) {
    return true;
  } else {
    return xaAirSbfUseInP(tail(us), x, pos);
  }
}

/** Block indices of `xs` not in the set `seen`, consed onto `acc`. */
export function xaAirSbfUnseen(xs: unknown, seen: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return acc;
  } else if (seen.has(head(xs))) {
    return xaAirSbfUnseen(tail(xs), seen, acc);
  } else {
    return xaAirSbfUnseen(tail(xs), mapPut(seen, head(xs), true), cons(head(xs), acc));
  }
}

/** Set `seen` with the block indices of `xs` added. */
export function xaAirSbfMark(xs: unknown, seen: unknown): unknown {
  if ((xs === null)) {
    return seen;
  } else {
    return xaAirSbfMark(tail(xs), mapPut(seen, head(xs), true));
  }
}

/**
 * True when a use of `us` is reachable along the blocks of worklist `wl` before the path enters block `db` (the
 * value's definition block, nil when unknown); `seen` holds the blocks already queued.
 */
export function xaAirSbfReachP(wl: unknown, db: unknown, us: unknown, succ: unknown, seen: unknown): unknown {
  if ((wl === null)) {
    return null;
  } else {
    const x = head(wl);
    if (((!(db === null)) && (x === db))) {
      return xaAirSbfReachP(tail(wl), db, us, succ, seen);
    } else if (al_truthy(xaAirSbfUseInP(us, x, -2n))) {
      return true;
    } else {
      const nx = xaAirSbfUnseen((succ.get(x) ?? null), seen, null);
      return xaAirSbfReachP(xaAppendFast(nx, tail(wl)), db, us, succ, xaAirSbfMark(nx, seen));
    }
  }
}

/**
 * True when class member `m` may be used after the freeze site at instruction `si` of block `sb`: a later use in
 * that block (unless `m` is only defined there after the site), or a use reachable from the block's successors.
 */
export function xaAirSbfLiveAfterP(m: unknown, sb: unknown, si: unknown, defs: unknown, uses: unknown, succ: unknown): unknown {
  const d = (defs.get(m) ?? null);
  const db = ((d === null) ? null : nth(0n, d));
  const us = (uses.get(m) ?? null);
  if (((!(db === null)) && (db === sb) && (nth(1n, d) > si))) {
    return null;
  } else if (al_truthy(xaAirSbfUseInP(us, sb, si))) {
    return true;
  } else {
    const s0 = (succ.get(sb) ?? null);
    return xaAirSbfReachP(s0, db, us, succ, xaAirSbfMark(s0, new Map()));
  }
}

/** True when no member of `ms` escapes or is live after the freeze site at instruction `i` of block `b`. */
export function xaAirSbfMembersOkP(ms: unknown, b: unknown, i: unknown, defs: unknown, uses: unknown, succ: unknown): unknown {
  if ((ms === null)) {
    return true;
  } else if (al_truthy(xaAirSbfAnyEscapeP(head(ms), (uses.get(head(ms)) ?? null)))) {
    return null;
  } else if (al_truthy(xaAirSbfLiveAfterP(head(ms), b, i, defs, uses, succ))) {
    return null;
  } else {
    return xaAirSbfMembersOkP(tail(ms), b, i, defs, uses, succ);
  }
}

/**
 * Successor map (block index -> list) of the blocks `b..nb-1`: every block an instruction or the terminator names,
 * plus each handler block of `hl` (an exception may reach a handler from anywhere).
 */
export function xaAirSbfSucc(blocks: unknown, b: unknown, nb: unknown, blkidx: unknown, hl: unknown, m: unknown): unknown {
  if ((b >= nb)) {
    return m;
  } else {
    const blk = al_vec_ref(blocks, b);
    const insts = xaAirBlkInsts(blk);
    const term = xaAirBlkTerm(blk);
    const r0 = xaAirPwfIrrInsts(insts, 0n, xaAirVNinsts(insts), blkidx, new Map());
    const r1 = ((term === null) ? r0 : xaAirPwfIrrStk(xaAirTermArgs(term), blkidx, r0));
    return xaAirSbfSucc(blocks, al_wrap((b + 1n)), nb, blkidx, hl, mapPut(m, b, xaAppendFast(hl, mapKeys(r1))));
  }
}

/** Indices of the handler blocks of `b..nb-1`, consed onto `acc`. */
export function xaAirSbfHandlers(blocks: unknown, b: unknown, nb: unknown, acc: unknown): unknown {
  if ((b >= nb)) {
    return acc;
  } else if (al_truthy(xaAirVHasAttrP(xaAirBlkAttrs(al_vec_ref(blocks, b)), "handler"))) {
    return xaAirSbfHandlers(blocks, al_wrap((b + 1n)), nb, cons(b, acc));
  } else {
    return xaAirSbfHandlers(blocks, al_wrap((b + 1n)), nb, acc);
  }
}

/**
 * Demoted site set ("b i" -> t) of the freeze sites among the instructions of the blocks `b..nb-1` (from
 * instruction `i`) that fail xa-air-sbf-members-ok-p.
 */
export function xaAirSbfDemote(blocks: unknown, b: unknown, nb: unknown, i: unknown, sc: unknown, succ: unknown, dem: unknown): unknown {
  if ((b >= nb)) {
    return dem;
  } else if ((i >= xaAirVNinsts(xaAirBlkInsts(al_vec_ref(blocks, b))))) {
    return xaAirSbfDemote(blocks, al_wrap((b + 1n)), nb, 0n, sc, succ, dem);
  } else {
    const ins = xaAirVInstAt(xaAirBlkInsts(al_vec_ref(blocks, b)), i);
    return xaAirSbfDemote(blocks, b, nb, al_wrap((i + 1n)), sc, succ, (
      (al_truthy(xaAirSbfSiteP(ins)) &&
        (!(al_truthy(xaAirSbfMembersOkP(mapKeys(xaAirSbfClass([xaAirVOpArg1(nth(1n, xaAirInstArgs(ins)))], new Map(), nth(0n, sc), nth(1n, sc), nth(2n, sc), blocks)), b, i, nth(0n, sc), nth(1n, sc), succ)))))
        ? mapPut(dem, xaAirSbfPkey(b, i), true)
        : dem
    ));
  }
}

/**
 * The instructions `i..n-1` of block `b` (list `acc` reversed in front) with every demoted site calling the copying
 * `rt_b_strbuf_to_str`, as a vector.
 */
export function xaAirSbfRwInsts(insts: unknown, i: unknown, n: unknown, b: unknown, dem: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return xaAirListToVec(reverse(acc));
  } else {
    const ins = xaAirVInstAt(insts, i);
    return xaAirSbfRwInsts(insts, al_wrap((i + 1n)), n, b, dem, cons(
      (
        dem.has(xaAirSbfPkey(b, i))
          ? xaAirMkInst(
            xaAirInstDsts(ins),
            xaAirInstOp(ins),
            cons([sym("imm-sym"), "rt_b_strbuf_to_str"], tail(xaAirInstArgs(ins))),
            xaAirInstFacts(ins),
            xaAirInstSrc(ins),
            xaAirInstAttrs(ins)
          )
          : ins
      ),
      acc
    ));
  }
}

/** The blocks `b..nb-1` with their demoted sites rewritten (xa-air-sbf-rw-insts), as a list. */
export function xaAirSbfRwBlocks(blocks: unknown, b: unknown, nb: unknown, dem: unknown, acc: unknown): unknown {
  if ((b >= nb)) {
    return reverse(acc);
  } else {
    const blk = al_vec_ref(blocks, b);
    const insts = xaAirBlkInsts(blk);
    return xaAirSbfRwBlocks(blocks, al_wrap((b + 1n)), nb, dem, cons(
      xaAirMkBlk(
        xaAirBlkId(blk),
        xaAirBlkName(blk),
        xaAirBlkParams(blk),
        xaAirSbfRwInsts(insts, 0n, xaAirVNinsts(insts), b, dem, null),
        xaAirBlkTerm(blk),
        xaAirBlkAttrs(blk)
      ),
      acc
    ));
  }
}

/**
 * Check every freeze site of AIR-H function `fn` (see the section header): a site that fails calls the copying
 * `rt_b_strbuf_to_str` instead. A function without a site is returned unchanged after one scan.
 */
export function xaAirSbfFn(fn: unknown): unknown {
  const blocks = xaAirFnBlocks(fn);
  const nb = (vecp(blocks) ? al_len(blocks) : 0n);
  if ((!(al_truthy(xaAirSbfAnyP(blocks, 0n, nb, 0n))))) {
    return fn;
  } else {
    const blkidx = xaAirFnBlkidx(fn);
    const sc = xaAirSbfScan(blocks, 0n, nb, blkidx, [new Map(), new Map(), new Map()]);
    const succ = xaAirSbfSucc(blocks, 0n, nb, blkidx, xaAirSbfHandlers(blocks, 0n, nb, null), new Map());
    const dem = xaAirSbfDemote(blocks, 0n, nb, 0n, sc, succ, new Map());
    if ((al_len(dem) === 0n)) {
      return fn;
    } else {
      return xaAirOptRebuildFn(fn, xaAirListToVec(xaAirSbfRwBlocks(blocks, 0n, nb, dem, null)));
    }
  }
}

