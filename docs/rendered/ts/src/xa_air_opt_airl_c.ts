// [Alien pure view (ts) | 112 fns, 0 structs | 0 effectful]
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
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** Mask limit 2^58 (strictly inside 61-bit positive fixnums so all mask ops stay fixnum-exact). */
// local
function xaAirOptLDmLim(): unknown {
  return 288230376151711744n;
}

/**
 * Trailing-zero bitmask `(2^k - 1)` for non-negative `i64` constant `c` (`0 < c < 2^58`); 0 for odd, `2^58 - 1` for 0.
 * True when `v` is an unboxed Alien fixnum integer (never an f64 or bignum, safe for `fx*` ops).
 */
// local
function xaAirOptLDmFxP(v: unknown): unknown {
  return (numberp(v) ? ((!f64p(v)) ? xaAirLFixnumFits(v) : null) : null);
}

/** Bitmask of guaranteed trailing zeros of constant `c` within `[0, 2^58)`, or `0` otherwise. */
// local
function xaAirOptLDmTzm(c: unknown): unknown {
  if ((!al_truthy(xaAirOptLDmFxP(c)))) {
    return 0n;
  } else if ((c === 0n)) {
    return al_wrap((xaAirOptLDmLim() - 1n));
  } else if (((c < 0n) || (c >= xaAirOptLDmLim()))) {
    return 0n;
  } else {
    return al_wrap(((c & al_wrap((0n - c))) - 1n));
  }
}

/** Fill all bits below MSB of positive mask `m < 2^58` -> `(2^(msb(m)+1) - 1)`, or `'all` if outside range. */
// local
function xaAirOptLDmFillLow(m: unknown): unknown {
  if (al_eq(m, sym("all"))) {
    return sym("all");
  } else if ((m === 0n)) {
    return 0n;
  } else if (((m < 0n) || (m >= xaAirOptLDmLim()))) {
    return sym("all");
  } else {
    const x1 = (m | (m >> 1n));
    const x2 = (x1 | (x1 >> 2n));
    const x3 = (x2 | (x2 >> 4n));
    const x4 = (x3 | (x3 >> 8n));
    const x5 = (x4 | (x4 >> 16n));
    return (x5 | (x5 >> 32n));
  }
}

/** Trailing-zero mask of operand `opnd` from `lzm`, or 0. */
// local
function xaAirOptLDmOpLz(opnd: unknown, lzm: unknown): unknown {
  const tg = xaAirVOpTag(opnd);
  if (al_eq(tg, sym("imm-i"))) {
    return xaAirOptLDmTzm(xaAirVOpArg1(opnd));
  } else if (al_eq(tg, sym("var"))) {
    const z = (lzm.get(xaAirVOpArg1(opnd)) ?? null);
    if (numberp(z)) {
      return z;
    } else {
      return 0n;
    }
  } else {
    return 0n;
  }
}

/** True when fact list `fl` contains any `(range ...)` fact (so narrow demand must not drop high-bit masks). */
// local
function xaAirOptLDmHasRangeP(fl: unknown): unknown {
  if ((fl === null)) {
    return null;
  } else if ((pairp(head(fl)) && al_equal(head(head(fl)), "range"))) {
    return true;
  } else {
    return xaAirOptLDmHasRangeP(tail(fl));
  }
}

/** Forward pass over instructions `i..n-1` recording guaranteed trailing-zero masks in `lzm`. */
// local
function xaAirOptLDmLzInsts(insts: unknown, i: unknown, n: unknown, valtbl: unknown, lzm: unknown): unknown {
  if ((i >= n)) {
    return lzm;
  } else {
    const ins = al_vec_ref(insts, i);
    const dsts = xaAirInstDsts(ins);
    const op0 = xaAirInstOp(ins);
    const op = (stringp(op0) ? op0 : al_str(op0));
    const args = xaAirInstArgs(ins);
    const d0 = ((pairp(dsts) && (tail(dsts) === null)) ? head(dsts) : null);
    const dnm = ((d0 === null) ? null : xaAirVDstName(d0));
    const dty = ((d0 === null) ? "" : al_str(xaAirVDstType(d0)));
    const z = ((dnm === null) ? 0n : ((al_equal(op, "l.fix.word") && al_equal(dty, "val") && pairp(args)) ? (xaAirOptLDmOpLz(head(args), lzm) | 7n) : ((al_equal(op, "l.select") &&
      (al_equal(dty, "i64") || al_equal(dty, "val")) &&
      pairp(args) &&
      pairp(tail(args)) &&
      pairp(tail(tail(args)))) ? (xaAirOptLDmOpLz(nth(1n, args), lzm) & xaAirOptLDmOpLz(nth(2n, args), lzm)) : ((!(al_equal(dty, "i64"))) ? 0n : ((al_equal(op, "l.val.bits") && pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("var"))) ? (() => {
      const z0 = xaAirOptLDmOpLz(head(args), lzm);
      const fxp = xaAirVHasFactP(xaAirVValFacts(xaAirVOpArg1(head(args)), valtbl), "fix");
      if (al_truthy(fxp)) {
        return (z0 | 7n);
      } else {
        return z0;
      }
    })() : (((al_equal(op, "l.add") ||
        al_equal(op, "l.sub") ||
        al_equal(op, "l.or") ||
        al_equal(op, "l.xor")) &&
      pairp(args) &&
      pairp(tail(args))) ? (xaAirOptLDmOpLz(nth(0n, args), lzm) & xaAirOptLDmOpLz(nth(1n, args), lzm)) : ((al_equal(op, "l.mul") && pairp(args) && pairp(tail(args))) ? (xaAirOptLDmOpLz(nth(0n, args), lzm) | xaAirOptLDmOpLz(nth(1n, args), lzm)) : ((al_equal(op, "l.and") && pairp(args) && pairp(tail(args))) ? (xaAirOptLDmOpLz(nth(0n, args), lzm) | xaAirOptLDmOpLz(nth(1n, args), lzm)) : ((al_equal(op, "l.shl") &&
      pairp(args) &&
      pairp(tail(args)) &&
      al_eq(xaAirVOpTag(nth(1n, args)), sym("imm-i"))) ? (() => {
      const k = xaAirVOpArg1(nth(1n, args));
      if ((al_truthy(xaAirOptLDmFxP(k)) && (k >= 0n) && (k < 57n))) {
        const lim1 = al_wrap((xaAirOptLDmLim() - 1n));
        const z0 = xaAirOptLDmOpLz(nth(0n, args), lzm);
        const low = al_wrap((al_wrap((1n << (k & 63n))) - 1n));
        const hi = al_wrap(((z0 & (lim1 >> (k & 63n))) << (k & 63n)));
        return (low | hi);
      } else {
        return 0n;
      }
    })() : 0n)))))))));
    return xaAirOptLDmLzInsts(insts, al_wrap((i + 1n)), n, valtbl, ((z > 0n) ? mapPut(lzm, dnm, z) : lzm));
  }
}

/** If block `blk` ends in a fixnum entry-guard (`l.and x 7 == 0` branching to `next` vs `trap`), record `x -> 7` in `lzm`. */
// local
function xaAirOptLDmLzGuard(blk: unknown, blocks: unknown, blkidx: unknown, lzm: unknown): unknown {
  const g = xaAirOptLSlFixGuard(blk, blocks, blkidx);
  if ((g === null)) {
    return lzm;
  } else {
    const d0 = head(xaAirInstDsts(nth(2n, g)));
    return mapPut(lzm, xaAirVDstName(d0), 7n);
  }
}

/** Compute forward trailing-zero map across all blocks `b..nb-1`. */
// local
function xaAirOptLDmLzBlks(blocks: unknown, b: unknown, nb: unknown, blkidx: unknown, valtbl: unknown, lzm: unknown): unknown {
  if ((b >= nb)) {
    return lzm;
  } else {
    const blk = al_vec_ref(blocks, b);
    const insts = xaAirBlkInsts(blk);
    const __th_1 = lzm;
    const __th_2 = xaAirOptLDmLzInsts(insts, 0n, al_len(insts), valtbl, __th_1);
    const __th_3 = xaAirOptLDmLzGuard(blk, blocks, blkidx, __th_2);
    return xaAirOptLDmLzBlks(blocks, al_wrap((b + 1n)), nb, blkidx, valtbl, __th_3);
  }
}

/** Merge demand `d` into demand map `dm` for SSA var `nm` (`'all` dominates); returns `(dm . changed)`. */
// local
function xaAirOptLDmAdd(dm: unknown, nm: unknown, d: unknown, chg: unknown): unknown {
  const cur = (dm.get(nm) ?? null);
  if (al_eq(cur, sym("all"))) {
    return cons(dm, chg);
  } else if (al_eq(d, sym("all"))) {
    return cons(mapPut(dm, nm, sym("all")), true);
  } else if ((d === 0n)) {
    return cons(dm, chg);
  } else if ((cur === null)) {
    return cons(mapPut(dm, nm, d), true);
  } else {
    const nv = (cur | d);
    if ((nv === cur)) {
      return cons(dm, chg);
    } else {
      return cons(mapPut(dm, nm, nv), true);
    }
  }
}

/** Merge demand `d` onto a flat list of `'var` operands `vs` (used inside `'blk-ref` args). */
// local
function xaAirOptLDmMarkVars(vs: unknown, d: unknown, dm: unknown, chg: unknown): unknown {
  if ((vs === null)) {
    return cons(dm, chg);
  } else {
    const o = head(vs);
    if (al_eq(xaAirVOpTag(o), sym("var"))) {
      const r = xaAirOptLDmAdd(dm, xaAirVOpArg1(o), d, chg);
      return xaAirOptLDmMarkVars(tail(vs), d, head(r), tail(r));
    } else {
      return xaAirOptLDmMarkVars(tail(vs), d, dm, chg);
    }
  }
}

/** Merge demand `d` onto all `'var` operands in `ops`; returns `(dm . changed)`. */
// local
function xaAirOptLDmMarkOps(ops: unknown, d: unknown, dm: unknown, chg: unknown): unknown {
  if ((ops === null)) {
    return cons(dm, chg);
  } else {
    const o = head(ops);
    const tg = xaAirVOpTag(o);
    if (al_eq(tg, sym("var"))) {
      const r = xaAirOptLDmAdd(dm, xaAirVOpArg1(o), d, chg);
      return xaAirOptLDmMarkOps(tail(ops), d, head(r), tail(r));
    } else if (al_eq(tg, sym("blk-ref"))) {
      const r = xaAirOptLDmMarkVars(nth(2n, o), d, dm, chg);
      return xaAirOptLDmMarkOps(tail(ops), d, head(r), tail(r));
    } else if ((al_eq(tg, sym("sw-arm")) && pairp(nth(2n, o)) && al_eq(head(nth(2n, o)), sym("blk-ref")))) {
      const r = xaAirOptLDmMarkVars(nth(2n, nth(2n, o)), d, dm, chg);
      return xaAirOptLDmMarkOps(tail(ops), d, head(r), tail(r));
    } else {
      return xaAirOptLDmMarkOps(tail(ops), d, dm, chg);
    }
  }
}

/** Propagate backward bit demand across one instruction `ins`; returns `(dm . changed)`. */
// local
function xaAirOptLDmBackInst(ins: unknown, valtbl: unknown, dm: unknown, chg: unknown): unknown {
  const dsts = xaAirInstDsts(ins);
  const op0 = xaAirInstOp(ins);
  const op = (stringp(op0) ? op0 : al_str(op0));
  const args = xaAirInstArgs(ins);
  const d0 = ((pairp(dsts) && (tail(dsts) === null)) ? head(dsts) : null);
  const dnm = ((d0 === null) ? null : xaAirVDstName(d0));
  const dty = ((d0 === null) ? "" : al_str(xaAirVDstType(d0)));
  const od0 = (
    (dnm === null)
      ? sym("all")
      : (() => {
        const v = (dm.get(dnm) ?? null);
        if ((v === null)) {
          return 0n;
        } else {
          return v;
        }
      })()
  );
  const od = (
    (stringp(dnm) && al_truthy(xaAirOptLDmHasRangeP(xaAirVValFacts(dnm, valtbl))))
      ? sym("all")
      : od0
  );
  if ((dnm === null)) {
    return xaAirOptLDmMarkOps(args, sym("all"), dm, chg);
  } else if ((al_equal(op, "l.fix.word") && al_equal(dty, "val") && pairp(args))) {
    const nd = (numberp(od) ? (od | 7n) : sym("all"));
    return xaAirOptLDmMarkOps([nth(0n, args)], nd, dm, chg);
  } else if ((al_equal(op, "l.val.bits") && al_equal(dty, "i64") && pairp(args))) {
    return xaAirOptLDmMarkOps([nth(0n, args)], od, dm, chg);
  } else if ((al_equal(op, "l.select") &&
    (al_equal(dty, "i64") || al_equal(dty, "val")) &&
    pairp(args) &&
    pairp(tail(args)) &&
    pairp(tail(tail(args))))) {
    const r1 = xaAirOptLDmMarkOps([nth(0n, args)], sym("all"), dm, chg);
    return xaAirOptLDmMarkOps(tail(args), od, head(r1), tail(r1));
  } else if ((!(al_equal(dty, "i64")))) {
    return xaAirOptLDmMarkOps(args, sym("all"), dm, chg);
  } else if ((al_equal(op, "l.and") &&
    pairp(args) &&
    pairp(tail(args)) &&
    al_eq(xaAirVOpTag(nth(1n, args)), sym("imm-i")))) {
    const c = xaAirVOpArg1(nth(1n, args));
    if ((al_truthy(xaAirOptLDmFxP(c)) && (c >= 0n) && (c < xaAirOptLDmLim()))) {
      const nd = (al_eq(od, sym("all")) ? c : (od & c));
      return xaAirOptLDmMarkOps([nth(0n, args)], nd, dm, chg);
    } else {
      return xaAirOptLDmMarkOps(args, sym("all"), dm, chg);
    }
  } else if (((al_equal(op, "l.or") || al_equal(op, "l.xor")) && pairp(args) && pairp(tail(args)))) {
    return xaAirOptLDmMarkOps(args, od, dm, chg);
  } else if (((al_equal(op, "l.add") ||
      al_equal(op, "l.sub") ||
      al_equal(op, "l.mul") ||
      al_equal(op, "l.neg")) &&
    pairp(args))) {
    return xaAirOptLDmMarkOps(args, xaAirOptLDmFillLow(od), dm, chg);
  } else if ((al_equal(op, "l.shl") &&
    pairp(args) &&
    pairp(tail(args)) &&
    al_eq(xaAirVOpTag(nth(1n, args)), sym("imm-i")))) {
    const k = xaAirVOpArg1(nth(1n, args));
    if ((al_truthy(xaAirOptLDmFxP(k)) && (k >= 0n) && (k < 58n) && numberp(od))) {
      return xaAirOptLDmMarkOps([nth(0n, args)], (od >> (k & 63n)), dm, chg);
    } else {
      return xaAirOptLDmMarkOps(args, sym("all"), dm, chg);
    }
  } else {
    return xaAirOptLDmMarkOps(args, sym("all"), dm, chg);
  }
}

/** Backward pass over instructions `i` down to `0`; returns `(dm . changed)`. */
// local
function xaAirOptLDmBackInsts(insts: unknown, i: unknown, valtbl: unknown, dm: unknown, chg: unknown): unknown {
  if ((i < 0n)) {
    return cons(dm, chg);
  } else {
    const r = xaAirOptLDmBackInst(al_vec_ref(insts, i), valtbl, dm, chg);
    return xaAirOptLDmBackInsts(insts, al_wrap((i - 1n)), valtbl, head(r), tail(r));
  }
}

/** Backward pass over blocks `b` down to `0`; returns `(dm . changed)`. */
// local
function xaAirOptLDmBackBlks(blocks: unknown, b: unknown, valtbl: unknown, dm: unknown, chg: unknown): unknown {
  if ((b < 0n)) {
    return cons(dm, chg);
  } else {
    const blk = al_vec_ref(blocks, b);
    const tm = xaAirBlkTerm(blk);
    const r1 = ((tm === null) ? cons(dm, chg) : xaAirOptLDmMarkOps(xaAirTermArgs(tm), sym("all"), dm, chg));
    const insts = xaAirBlkInsts(blk);
    const r2 = xaAirOptLDmBackInsts(insts, al_wrap((al_len(insts) - 1n)), valtbl, head(r1), tail(r1));
    return xaAirOptLDmBackBlks(blocks, al_wrap((b - 1n)), valtbl, head(r2), tail(r2));
  }
}

/** Run backward demand propagation to fixpoint (up to `left` sweeps); returns converged map or nil if unconverged. */
// local
function xaAirOptLDmBackFix(blocks: unknown, nb: unknown, valtbl: unknown, dm: unknown, left: unknown): unknown {
  if ((left <= 0n)) {
    return null;
  } else {
    const r = xaAirOptLDmBackBlks(blocks, al_wrap((nb - 1n)), valtbl, dm, null);
    if ((tail(r) === null)) {
      return head(r);
    } else {
      return xaAirOptLDmBackFix(blocks, nb, valtbl, head(r), al_wrap((left - 1n)));
    }
  }
}

/**
 * Find the FIRST redundant `(= (v i64) (l.and x (i M)))` in `insts[i..n-1]`; returns `(cons vnm x-op)` or nil.
 * Committing one mask removal per sweep and recomputing `lzm`/`dm` prevents simultaneous removals from invalidating each other.
 */
// local
function xaAirOptLDmFindOneInsts(insts: unknown, i: unknown, n: unknown, lzm: unknown, dm: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else {
    const ins = al_vec_ref(insts, i);
    const dsts = xaAirInstDsts(ins);
    const op0 = xaAirInstOp(ins);
    const op = (stringp(op0) ? op0 : al_str(op0));
    const args = xaAirInstArgs(ins);
    if ((al_equal(op, "l.and") &&
      pairp(dsts) &&
      (tail(dsts) === null) &&
      al_equal(al_str(xaAirVDstType(head(dsts))), "i64") &&
      pairp(args) &&
      pairp(tail(args)) &&
      al_eq(xaAirVOpTag(nth(0n, args)), sym("var")) &&
      al_eq(xaAirVOpTag(nth(1n, args)), sym("imm-i")))) {
      const vnm = xaAirVDstName(head(dsts));
      const m = xaAirVOpArg1(nth(1n, args));
      const d = (dm.get(vnm) ?? null);
      if ((al_truthy(xaAirOptLDmFxP(m)) &&
        (m > 0n) &&
        (m < xaAirOptLDmLim()) &&
        numberp(d) &&
        (d > 0n) &&
        (d < xaAirOptLDmLim()))) {
        const cleared = al_wrap((d - (d & m)));
        const lzx = xaAirOptLDmOpLz(nth(0n, args), lzm);
        if (((cleared & lzx) === cleared)) {
          return cons(vnm, nth(0n, args));
        } else {
          return xaAirOptLDmFindOneInsts(insts, al_wrap((i + 1n)), n, lzm, dm);
        }
      } else {
        return xaAirOptLDmFindOneInsts(insts, al_wrap((i + 1n)), n, lzm, dm);
      }
    } else {
      return xaAirOptLDmFindOneInsts(insts, al_wrap((i + 1n)), n, lzm, dm);
    }
  }
}

/** Find the FIRST redundant mask across blocks `b..nb-1`; returns `(cons vnm x-op)` or nil. */
// local
function xaAirOptLDmFindOneBlks(blocks: unknown, b: unknown, nb: unknown, lzm: unknown, dm: unknown): unknown {
  if ((b >= nb)) {
    return null;
  } else {
    const insts = xaAirBlkInsts(al_vec_ref(blocks, b));
    const hit = xaAirOptLDmFindOneInsts(insts, 0n, al_len(insts), lzm, dm);
    if ((!(hit === null))) {
      return hit;
    } else {
      return xaAirOptLDmFindOneBlks(blocks, al_wrap((b + 1n)), nb, lzm, dm);
    }
  }
}

/** Drop the single dead `(= (vnm ...) ...)` definition across blocks `b..nb-1` immediately after substituting `vnm -> x`. */
// local
function xaAirOptLDmDropDefInsts(insts: unknown, i: unknown, n: unknown, vnm: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return xaAirListToVec(reverse(acc));
  } else {
    const ins = al_vec_ref(insts, i);
    const dsts = xaAirInstDsts(ins);
    const matchP = (pairp(dsts) && (al_bool((tail(dsts) === null)) && al_equal(xaAirVDstName(head(dsts)), vnm)));
    return xaAirOptLDmDropDefInsts(insts, al_wrap((i + 1n)), n, vnm, (al_truthy(matchP) ? acc : cons(ins, acc)));
  }
}

// local
function xaAirOptLDmDropDefBlks(blocks: unknown, b: unknown, nb: unknown, vnm: unknown, acc: unknown): unknown {
  if ((b >= nb)) {
    return xaAirListToVec(reverse(acc));
  } else {
    const blk = al_vec_ref(blocks, b);
    const ni = xaAirOptLDmDropDefInsts(xaAirBlkInsts(blk), 0n, al_len(xaAirBlkInsts(blk)), vnm, null);
    return xaAirOptLDmDropDefBlks(blocks, al_wrap((b + 1n)), nb, vnm, cons(
      xaAirMkBlk(
        xaAirBlkId(blk),
        xaAirBlkName(blk),
        xaAirBlkParams(blk),
        ni,
        xaAirBlkTerm(blk),
        xaAirBlkAttrs(blk)
      ),
      acc
    ));
  }
}

/** Iterate single-mask removals up to `rem` sweeps, recomputing `lzm` and `dm` fresh after every removal. */
// local
function xaAirOptLDmElimIter(blocks: unknown, nb: unknown, blkidx: unknown, vt: unknown, rem: unknown, chg: unknown): unknown {
  if ((rem <= 0n)) {
    return cons(blocks, chg);
  } else {
    const lzm = xaAirOptLDmLzBlks(blocks, 0n, nb, blkidx, vt, new Map());
    const dm1 = xaAirOptLDmBackFix(blocks, nb, vt, new Map(), 8n);
    const hit = ((dm1 === null) ? null : xaAirOptLDmFindOneBlks(blocks, 0n, nb, lzm, dm1));
    if ((hit === null)) {
      return cons(blocks, chg);
    } else {
      const rep = mapPut(new Map(), head(hit), tail(hit));
      const b1 = xaAirOptLSlApplySm(blocks, 0n, nb, rep, null);
      const b2 = xaAirOptLDmDropDefBlks(b1, 0n, nb, head(hit), null);
      return xaAirOptLDmElimIter(b2, nb, blkidx, vt, al_wrap((rem - 1n)), true);
    }
  }
}

/** Stamp `(attr tag0 t)` onto any `(l.fix.word x)` lacking `tag0` whose input `x` has proven `lz >= 7` in `lzm`. */
// local
function xaAirOptLDmTag0Insts(insts: unknown, i: unknown, n: unknown, lzm: unknown, acc: unknown, chg: unknown): unknown {
  if ((i >= n)) {
    return cons((al_truthy(chg) ? xaAirListToVec(reverse(acc)) : insts), chg);
  } else {
    const ins = al_vec_ref(insts, i);
    const op0 = xaAirInstOp(ins);
    const op = (stringp(op0) ? op0 : al_str(op0));
    const args = xaAirInstArgs(ins);
    const at = xaAirInstAttrs(ins);
    const addT0 = (
      al_equal(op, "l.fix.word") &&
      (
        pairp(args) &&
        (
          al_bool((!(al_truthy(xaAirVHasAttrP(at, "tag0"))))) &&
          al_bool(((xaAirOptLDmOpLz(head(args), lzm) & 7n) === 7n))
        )
      )
    );
    const nins = (
      al_truthy(addT0)
        ? xaAirMkInst(
          xaAirInstDsts(ins),
          op0,
          args,
          xaAirInstFacts(ins),
          xaAirInstSrc(ins),
          cons(["tag0", true], at)
        )
        : ins
    );
    return xaAirOptLDmTag0Insts(insts, al_wrap((i + 1n)), n, lzm, cons(nins, acc), (al_truthy(chg) ? chg : addT0));
  }
}

/** Apply `xa-air-opt-l-dm-tag0-insts` across blocks `b..nb-1`; returns `(blocks1 . changed)`. */
// local
function xaAirOptLDmTag0Blks(blocks: unknown, b: unknown, nb: unknown, lzm: unknown, acc: unknown, chg: unknown): unknown {
  if ((b >= nb)) {
    return cons((al_truthy(chg) ? xaAirListToVec(reverse(acc)) : blocks), chg);
  } else {
    const blk = al_vec_ref(blocks, b);
    const insts = xaAirBlkInsts(blk);
    const r = xaAirOptLDmTag0Insts(insts, 0n, al_len(insts), lzm, null, null);
    const nblk = (
      al_truthy(tail(r))
        ? xaAirMkBlk(
          xaAirBlkId(blk),
          xaAirBlkName(blk),
          xaAirBlkParams(blk),
          head(r),
          xaAirBlkTerm(blk),
          xaAirBlkAttrs(blk)
        )
        : blk
    );
    return xaAirOptLDmTag0Blks(blocks, al_wrap((b + 1n)), nb, lzm, cons(nblk, acc), (al_truthy(chg) ? chg : tail(r)));
  }
}

/**
 * Public AIR-L pass: eliminate `i64` `l.and x (i M)` masks one-at-a-time with fresh demand/known-zero recomputation,
 * then compute fresh `lzm` on the rewritten IR before re-stamping proven `(attr tag0 t)` on `l.fix.word`.
 */
export function xaAirOptLDemandedMaskFn(fn: unknown): unknown {
  const blocks = xaAirFnBlocks(fn);
  const nb = al_len(blocks);
  if ((nb <= 0n)) {
    return fn;
  } else {
    const vt = xaAirFnValtbl(fn);
    const bi = xaAirFnBlkidx(fn);
    const er = xaAirOptLDmElimIter(blocks, nb, bi, vt, 64n, null);
    const b1 = head(er);
    const lzmFinal = xaAirOptLDmLzBlks(b1, 0n, nb, bi, vt, new Map());
    const t0r = xaAirOptLDmTag0Blks(b1, 0n, nb, lzmFinal, null, null);
    if (((tail(er) === null) && (tail(t0r) === null))) {
      return fn;
    } else {
      return xaAirOptDceFn(xaAirOptRebuildFnBi(fn, head(t0r), bi));
    }
  }
}

/**
 * Check if block `blk` is a pure 3-inst fixnum type-guard (`l.val.bits p; l.and 7; l.eq 0; br c next trap`).
 * Returns `(list pnm next-id bits-inst m1-nm c2-nm)` or nil.
 */
// local
function xaAirOptLSlFixGuard(blk: unknown, blks: unknown, blkidx: unknown): unknown {
  const insts = xaAirBlkInsts(blk);
  const tm = xaAirBlkTerm(blk);
  if (((!(al_len(insts) === 3n)) ||
    (tm === null) ||
    al_truthy(xaAirOptTagsHasP(xaAirBlkAttrs(blk), "handler")) ||
    (!(al_equal(al_str(xaAirTermOp(tm)), "br"))))) {
    return null;
  } else {
    const i0 = al_vec_ref(insts, 0n);
    const i1 = al_vec_ref(insts, 1n);
    const i2 = al_vec_ref(insts, 2n);
    const targs = xaAirTermArgs(tm);
    if ((al_equal(al_str(xaAirInstOp(i0)), "l.val.bits") &&
      al_equal(al_str(xaAirInstOp(i1)), "l.and") &&
      al_equal(al_str(xaAirInstOp(i2)), "l.eq") &&
      (xaListLen(targs) === 3n) &&
      al_eq(xaAirVOpTag(nth(1n, targs)), sym("blk-ref")) &&
      (nth(2n, nth(1n, targs)) === null) &&
      al_eq(xaAirVOpTag(nth(2n, targs)), sym("blk-ref")) &&
      (nth(2n, nth(2n, targs)) === null) &&
      pairp(xaAirInstArgs(i0)) &&
      al_eq(xaAirVOpTag(head(xaAirInstArgs(i0))), sym("var")))) {
      const b0 = xaAirVDstName(head(xaAirInstDsts(i0)));
      const a1 = xaAirInstArgs(i1);
      const m1 = xaAirVDstName(head(xaAirInstDsts(i1)));
      const a2 = xaAirInstArgs(i2);
      const c2 = xaAirVDstName(head(xaAirInstDsts(i2)));
      const tid = (blkidx.get(nth(1n, nth(1n, targs))) ?? null);
      const fid = (blkidx.get(nth(1n, nth(2n, targs))) ?? null);
      if ((pairp(a1) &&
        pairp(tail(a1)) &&
        al_equal(nth(0n, a1), [sym("var"), b0]) &&
        al_equal(nth(1n, a1), [sym("imm-i"), 7n]) &&
        pairp(a2) &&
        pairp(tail(a2)) &&
        al_equal(nth(0n, a2), [sym("var"), m1]) &&
        al_equal(nth(1n, a2), [sym("imm-i"), 0n]) &&
        al_equal(nth(0n, targs), [sym("var"), c2]) &&
        numberp(tid) &&
        numberp(fid) &&
        al_truthy((() => {
          const fb = al_vec_ref(blks, fid);
          const ft = xaAirBlkTerm(fb);
          return (
            al_bool((al_len(xaAirBlkInsts(fb)) === 0n)) &&
            (al_bool((!(ft === null))) && al_equal(al_str(xaAirTermOp(ft)), "trap"))
          );
        })()))) {
        return [xaAirVOpArg1(head(xaAirInstArgs(i0))), tid, i0, m1, c2];
      } else {
        return null;
      }
    } else {
      return null;
    }
  }
}

/** True when none of the dropped peeled-guard temporary SSA names in `drops` are referenced by `insts` or `rv`. */
// local
function xaAirOptLSlDropsUnusedP(drops: unknown, insts: unknown, rv: unknown): unknown {
  if ((drops === null)) {
    return true;
  } else if ((al_truthy(xaAirOptLIcOpsUseP([rv], head(drops))) ||
    al_truthy(xaAirOptLIcVecUsesP(insts, 0n, al_len(insts), head(drops))))) {
    return null;
  } else {
    return xaAirOptLSlDropsUnusedP(tail(drops), insts, rv);
  }
}

/**
 * Walk linear fixnum entry-guard blocks from `bid` to a single pure straight-line body block.
 * Returns `(list body-blk guarded-pnames-set hoisted-bits-insts-fwd)` or nil.
 */
// local
function xaAirOptLSlPeelGuards(bid: unknown, blks: unknown, blkidx: unknown, left: unknown, gpM: unknown, bitsAcc: unknown, drops: unknown): unknown {
  if ((left <= 0n)) {
    return null;
  } else {
    const blk = al_vec_ref(blks, bid);
    const rv = xaAirOptLIcRet1(blk);
    if ((!(rv === null))) {
      const insts = xaAirBlkInsts(blk);
      if (((al_len(insts) <= 280n) &&
        al_eq(xaAirVOpTag(rv), sym("var")) &&
        (!(al_truthy(xaAirOptTagsHasP(xaAirBlkAttrs(blk), "handler")))) &&
        al_truthy(xaAirOptLIcArmOkP(insts, 0n, al_len(insts))) &&
        al_truthy(xaAirOptLSlDropsUnusedP(drops, insts, rv)))) {
        return [blk, gpM, reverse(bitsAcc)];
      } else {
        return null;
      }
    } else {
      const g = xaAirOptLSlFixGuard(blk, blks, blkidx);
      if ((g === null)) {
        return null;
      } else {
        return xaAirOptLSlPeelGuards(nth(1n, g), blks, blkidx, al_wrap((left - 1n)), mapPut(gpM, nth(0n, g), true), cons(nth(2n, g), bitsAcc), cons(nth(3n, g), cons(nth(4n, g), drops)));
      }
    }
  }
}

/** True when fact list `fs` contains only `"fix"` and/or `("range" lo hi)` facts (never var-referencing facts like `len-of`). */
// local
function xaAirOptLSlFactsOkP(fs: unknown): unknown {
  if ((fs === null)) {
    return true;
  } else if (al_equal(al_str(head(fs)), "fix")) {
    return xaAirOptLSlFactsOkP(tail(fs));
  } else if ((pairp(head(fs)) &&
    al_equal(al_str(head(head(fs))), "range") &&
    pairp(tail(head(fs))) &&
    pairp(tail(tail(head(fs)))) &&
    numberp(nth(1n, head(fs))) &&
    numberp(nth(2n, head(fs))))) {
    return xaAirOptLSlFactsOkP(tail(fs));
  } else {
    return null;
  }
}

/** Seed `gp-m` with every parameter in `ps` that carries `"fix"`, returning `'reject` on any non-fix/non-range fact. */
// local
function xaAirOptLSlSeedParamFix(ps: unknown, gpM: unknown): unknown {
  if ((ps === null)) {
    return gpM;
  } else {
    const p = head(ps);
    const fs = xaAirVParamFacts(p);
    if ((fs === null)) {
      return xaAirOptLSlSeedParamFix(tail(ps), gpM);
    } else if (al_truthy(xaAirOptLSlFactsOkP(fs))) {
      return xaAirOptLSlSeedParamFix(tail(ps), (al_truthy(xaAirVHasFactP(fs, "fix")) ? mapPut(gpM, xaAirVParamName(p), true) : gpM));
    } else {
      return sym("reject");
    }
  }
}

/** True when every parameter in `ps` carries only plain, `(fix)`, or `(range lo hi)` facts. */
// local
function xaAirOptLSlParamsFixOnlyP(ps: unknown): unknown {
  return al_bool((!(al_eq(xaAirOptLSlSeedParamFix(ps, new Map()), sym("reject")))));
}

/** Collect `l.fix.word` and fixnum `h.const` definitions across `insts[i..n-1]` into `gp`. */
// local
function xaAirOptLSlFixInsts(insts: unknown, i: unknown, n: unknown, gp: unknown): unknown {
  if ((i >= n)) {
    return gp;
  } else {
    const ins = al_vec_ref(insts, i);
    const op0 = xaAirInstOp(ins);
    const op = (stringp(op0) ? op0 : al_str(op0));
    const dsts = xaAirInstDsts(ins);
    const args = xaAirInstArgs(ins);
    const d0 = ((pairp(dsts) && (tail(dsts) === null)) ? head(dsts) : null);
    const dnm = ((d0 === null) ? null : xaAirVDstName(d0));
    const isFx = (
      stringp(dnm)
        ? (
          al_equal(op, "l.fix.word")
            ? true
            : (
              al_equal(op, "h.const")
                ? (
                  pairp(args)
                    ? (
                      al_eq(xaAirVOpTag(head(args)), sym("imm-i"))
                        ? (numberp(xaAirVOpArg1(head(args))) ? xaAirLFixnumFits(xaAirVOpArg1(head(args))) : null)
                        : null
                    )
                    : null
                )
                : null
            )
        )
        : null
    );
    return xaAirOptLSlFixInsts(insts, al_wrap((i + 1n)), n, (al_truthy(isFx) ? mapPut(gp, dnm, true) : gp));
  }
}

/** Collect `l.fix.word` and fixnum `h.const` definitions across `blks[b..nb-1]` into `gp`. */
// local
function xaAirOptLSlFixBlks(blks: unknown, b: unknown, nb: unknown, gp: unknown): unknown {
  if ((b >= nb)) {
    return gp;
  } else {
    const insts = xaAirBlkInsts(al_vec_ref(blks, b));
    return xaAirOptLSlFixBlks(blks, al_wrap((b + 1n)), nb, xaAirOptLSlFixInsts(insts, 0n, al_len(insts), gp));
  }
}

/** Candidate descriptor `(list fn body-blk gp-m bits-insts)` for a straight-line pure helper, or nil. */
// local
function xaAirOptLSlCandDesc(fn: unknown): unknown {
  const blks = xaAirFnBlocks(fn);
  const nb = al_len(blks);
  const vt = xaAirFnValtbl(fn);
  if (((nb <= 0n) ||
    (!mapp(xaAirFnBlkidx(fn))) ||
    (!mapp(vt)) ||
    (!(al_equal(xaAirFnCaps(fn), 0n))) ||
    al_truthy(xaAirOptHInlineFnForbiddenAttrP(fn)) ||
    (!(al_truthy(xaAirOptHInlineParamsOkP(xaAirFnParams(fn), vt)))) ||
    (!(xaListLen(xaAirFnRets(fn)) === 1n)))) {
    return null;
  } else {
    const ep = xaAirBlkParams(al_vec_ref(blks, 0n));
    const bps = ((ep === null) ? xaAirFnParams(fn) : ep);
    const gp0 = xaAirOptLSlSeedParamFix(bps, new Map());
    if (al_eq(gp0, sym("reject"))) {
      return null;
    } else {
      const r = xaAirOptLSlPeelGuards(0n, blks, xaAirFnBlkidx(fn), 8n, gp0, null, null);
      if ((r === null)) {
        return null;
      } else {
        return [fn, nth(0n, r), nth(1n, r), nth(2n, r)];
      }
    }
  }
}

/** Index pure straight-line helpers (incl. guarded `ffi-export` helpers) by function name. */
// local
function xaAirOptLSlCollect(fns: unknown, m: unknown): unknown {
  if ((fns === null)) {
    return m;
  } else {
    const d = xaAirOptLSlCandDesc(head(fns));
    return xaAirOptLSlCollect(tail(fns), ((d === null) ? m : mapPut(m, al_str(xaAirFnName(head(fns))), d)));
  }
}

/** Check that every caller argument's type in `caller-vt` matches its corresponding callee parameter type. */
// local
function xaAirOptLSlArgsTyOkP(ps: unknown, args: unknown, callerVt: unknown): unknown {
  if (((ps === null) && (args === null))) {
    return true;
  } else if (((ps === null) || (args === null))) {
    return null;
  } else {
    const aty = xaAirVOpType(head(args), callerVt);
    if (((!(aty === null)) && al_equal(al_str(aty), al_str(xaAirVParamType(head(ps)))))) {
      return xaAirOptLSlArgsTyOkP(tail(ps), tail(args), callerVt);
    } else {
      return null;
    }
  }
}

/** Walk linear fixnum entry-guard prefix from `bid` in a caller; returns map of guarded parameter names (proven `fix` at every non-guard call site). */
// local
function xaAirOptLSlCallerGuards(bid: unknown, blks: unknown, blkidx: unknown, left: unknown, gpM: unknown): unknown {
  if ((left <= 0n)) {
    return gpM;
  } else {
    const g = xaAirOptLSlFixGuard(al_vec_ref(blks, bid), blks, blkidx);
    if ((g === null)) {
      return gpM;
    } else {
      return xaAirOptLSlCallerGuards(nth(1n, g), blks, blkidx, al_wrap((left - 1n)), mapPut(gpM, nth(0n, g), true));
    }
  }
}

/** Check that every guarded or `(fix)`-annotated parameter in `gp-m` receives a caller argument proven `fix` in `caller-vt` or `caller-gp`. */
// local
function xaAirOptLSlArgsFixP(ps: unknown, args: unknown, gpM: unknown, callerVt: unknown, callerGp: unknown): unknown {
  if (((ps === null) || (args === null))) {
    return true;
  } else if (gpM.has(xaAirVParamName(head(ps)))) {
    if ((al_eq(xaAirVOpTag(head(args)), sym("var")) &&
      al_truthy((() => {
        const anm = xaAirVOpArg1(head(args));
        return (callerGp.has(anm) ? true : xaAirVHasFactP(xaAirVValFacts(anm, callerVt), "fix"));
      })()))) {
      return xaAirOptLSlArgsFixP(tail(ps), tail(args), gpM, callerVt, callerGp);
    } else {
      return null;
    }
  } else {
    return xaAirOptLSlArgsFixP(tail(ps), tail(args), gpM, callerVt, callerGp);
  }
}

/** Substitute one AIR operand through var-replacement map `sm` (var-name -> operand). */
// local
function xaAirOptLSlSubOp(o: unknown, sm: unknown): unknown {
  const tg = xaAirVOpTag(o);
  if (al_eq(tg, sym("var"))) {
    const h = (sm.get(xaAirVOpArg1(o)) ?? null);
    if ((h === null)) {
      return o;
    } else {
      return h;
    }
  } else if (al_eq(tg, sym("blk-ref"))) {
    return [sym("blk-ref"), nth(1n, o), xaAirOptLSlSubOps(nth(2n, o), sm, null)];
  } else if ((al_eq(tg, sym("sw-arm")) && pairp(nth(2n, o)) && al_eq(head(nth(2n, o)), sym("blk-ref")))) {
    const br = nth(2n, o);
    return [sym("sw-arm"), nth(1n, o), [sym("blk-ref"), nth(1n, br), xaAirOptLSlSubOps(nth(2n, br), sm, null)]];
  } else {
    return o;
  }
}

/** Substitute an operand list through `sm`. */
// local
function xaAirOptLSlSubOps(ops: unknown, sm: unknown, acc: unknown): unknown {
  if ((ops === null)) {
    return reverse(acc);
  } else {
    return xaAirOptLSlSubOps(tail(ops), sm, cons(xaAirOptLSlSubOp(head(ops), sm), acc));
  }
}

/** Seed parameter substitution map `p_i -> arg_i`. */
// local
function xaAirOptLSlBindParams(ps: unknown, args: unknown, sm: unknown): unknown {
  if (((ps === null) || (args === null))) {
    return sm;
  } else {
    return xaAirOptLSlBindParams(tail(ps), tail(args), mapPut(sm, xaAirVParamName(head(ps)), head(args)));
  }
}

/** Splice renamed callee instructions `i..n-1` onto `acc`, extending local rename map `lm`. */
// local
function xaAirOptLSlSplice(cinsts: unknown, i: unknown, n: unknown, pfx: unknown, lm: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return cons(acc, lm);
  } else {
    const ins = al_vec_ref(cinsts, i);
    const d0 = head(xaAirInstDsts(ins));
    const onm = xaAirVDstName(d0);
    const nnm = (pfx + onm);
    const nargs = xaAirOptLSlSubOps(xaAirInstArgs(ins), lm, null);
    const nins = xaAirMkInst(
      [[nnm, xaAirVDstType(d0)]],
      xaAirInstOp(ins),
      nargs,
      xaAirInstFacts(ins),
      xaAirInstSrc(ins),
      xaAirInstAttrs(ins)
    );
    return xaAirOptLSlSplice(cinsts, al_wrap((i + 1n)), n, pfx, mapPut(lm, onm, [sym("var"), nnm]), cons(nins, acc));
  }
}

/** Splice renamed callee list instructions onto `acc`, extending local rename map `lm`. */
// local
function xaAirOptLSlSpliceList(xs: unknown, pfx: unknown, lm: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return cons(acc, lm);
  } else {
    const ins = head(xs);
    const d0 = head(xaAirInstDsts(ins));
    const onm = xaAirVDstName(d0);
    const nnm = (pfx + onm);
    const nargs = xaAirOptLSlSubOps(xaAirInstArgs(ins), lm, null);
    const nins = xaAirMkInst(
      [[nnm, xaAirVDstType(d0)]],
      xaAirInstOp(ins),
      nargs,
      xaAirInstFacts(ins),
      xaAirInstSrc(ins),
      xaAirInstAttrs(ins)
    );
    return xaAirOptLSlSpliceList(tail(xs), pfx, mapPut(lm, onm, [sym("var"), nnm]), cons(nins, acc));
  }
}

/** True when no key in `ks` starts with string prefix `pfx`. */
// local
function xaAirOptLSlPfxFreeKeysP(ks: unknown, pfx: unknown, plen: unknown): unknown {
  if ((ks === null)) {
    return true;
  } else if (al_truthy((() => {
    const k = head(ks);
    return (stringp(k) ? ((al_len(k) >= plen) ? stringEqAt(k, 0n, pfx) : null) : null);
  })())) {
    return null;
  } else {
    return xaAirOptLSlPfxFreeKeysP(tail(ks), pfx, plen);
  }
}

/** Choose a fresh prefix `<base><k>_` guaranteed unused as a prefix of any SSA var or block label in `fn`. */
// local
function xaAirOptLSlFreshPfx(base: unknown, vks: unknown, bks: unknown, k: unknown): unknown {
  const pfx = (base + (al_str(k) + "_"));
  if ((al_truthy(xaAirOptLSlPfxFreeKeysP(vks, pfx, al_len(pfx))) &&
    al_truthy(xaAirOptLSlPfxFreeKeysP(bks, pfx, al_len(pfx))))) {
    return pfx;
  } else {
    return xaAirOptLSlFreshPfx(base, vks, bks, al_wrap((k + 1n)));
  }
}

/** True when a direct `call`/`call.u` instruction has no attributes or ownership facts blocking AIR-L splicing. */
// local
function xaAirOptLSlCallAttrsOkP(ins: unknown, callerVt: unknown): unknown {
  const attrs = xaAirInstAttrs(ins);
  return (
    al_truthy(xaAirIpaCallOkP(ins, callerVt))
      ? (
        al_bool((!(al_truthy(xaAirVHasAttrP(attrs, "abi"))))) &&
        (
          al_bool((!(al_truthy(xaAirVHasAttrP(attrs, "handler"))))) &&
          al_bool((!(al_truthy(xaAirVHasAttrP(attrs, "safepoint")))))
        )
      )
      : null
  );
}

/** True when any parameter in `ps` carries declared AIR facts that caller arguments must cover. */
// local
function xaAirOptLSlParamsHaveFactsP(ps: unknown): unknown {
  if ((ps === null)) {
    return null;
  } else if ((!(xaAirVParamFacts(head(ps)) === null))) {
    return true;
  } else {
    return xaAirOptLSlParamsHaveFactsP(tail(ps));
  }
}

/** Proven AIR facts for call-site argument `a`: `ll-arg-facts` plus `caller-gp` `"fix"` and fixnum `h.const` `(range k k)`. */
// local
function xaAirOptLSlArgFacts(a: unknown, callerVt: unknown, callerBlks: unknown, callerGp: unknown): unknown {
  const fs0 = xaAirOptLlArgFacts(a, callerVt, callerBlks);
  const tg = xaAirVOpTag(a);
  if ((!(al_eq(tg, sym("var"))))) {
    return fs0;
  } else {
    const anm = xaAirVOpArg1(a);
    const fs1 = (callerGp.has(anm) ? xaAirOptFactsAdd(fs0, "fix") : fs0);
    const ve = xaAirVValEntry(anm, callerVt);
    const b = ((ve === null) ? -1n : nth(3n, ve));
    const idx = ((ve === null) ? -1n : nth(4n, ve));
    if ((numberp(b) && (b >= 0n) && numberp(idx) && (idx >= 0n))) {
      const ins = al_vec_ref(xaAirBlkInsts(al_vec_ref(callerBlks, b)), idx);
      const op = xaAirOptLicmOpstr(xaAirInstOp(ins));
      const ias = xaAirInstArgs(ins);
      if ((al_equal(op, "h.const") &&
        pairp(ias) &&
        al_eq(xaAirVOpTag(head(ias)), sym("imm-i")) &&
        numberp(xaAirVOpArg1(head(ias))) &&
        al_truthy(xaAirLFixnumFits(xaAirVOpArg1(head(ias)))))) {
        const k = xaAirVOpArg1(head(ias));
        return xaAirOptFactsAdd(xaAirOptFactsAdd(fs1, "fix"), ["range", k, k]);
      } else {
        return fs1;
      }
    } else {
      return fs1;
    }
  }
}

/** Verify caller arguments cover every declared callee parameter fact (including `caller-gp` fixnum proofs). */
// local
function xaAirOptLSlPfsOkLoop(bps: unknown, cargs: unknown, callerVt: unknown, callerBlks: unknown, callerGp: unknown): unknown {
  if (((bps === null) && (cargs === null))) {
    return true;
  } else if (((bps === null) || (cargs === null))) {
    return null;
  } else {
    const pfs = xaAirVParamFacts(head(bps));
    if (((pfs === null) ||
      al_truthy(xaAirOptLicmFactsSubP(pfs, xaAirOptLSlArgFacts(head(cargs), callerVt, callerBlks, callerGp))))) {
      return xaAirOptLSlPfsOkLoop(tail(bps), tail(cargs), callerVt, callerBlks, callerGp);
    } else {
      return null;
    }
  }
}

/** Verify caller arguments cover callee parameter facts (when any parameter declares facts). */
// local
function xaAirOptLSlPfsOkP(bps: unknown, cargs: unknown, callerVt: unknown, callerBlks: unknown, callerGp: unknown): unknown {
  if ((!al_truthy(xaAirOptLSlParamsHaveFactsP(bps)))) {
    return true;
  } else {
    return xaAirOptLSlPfsOkLoop(bps, cargs, callerVt, callerBlks, callerGp);
  }
}

/** True when `need` destination facts on a call are covered by the callee's return operand or its substituted caller var. */
// local
function xaAirOptLSlRetFactsOkP(need: unknown, rvCal: unknown, rvSub: unknown, calleeVt: unknown, callerVt: unknown): unknown {
  if ((need === null)) {
    return true;
  } else if ((al_eq(xaAirVOpTag(rvCal), sym("var")) &&
    al_truthy(xaAirOptLicmFactsSubP(need, xaAirVValFacts(xaAirVOpArg1(rvCal), calleeVt))))) {
    return true;
  } else if ((al_eq(xaAirVOpTag(rvSub), sym("var")) &&
    al_truthy(xaAirOptLicmFactsSubP(need, xaAirVValFacts(xaAirVOpArg1(rvSub), callerVt))))) {
    return true;
  } else {
    return null;
  }
}

/** Scan one block's instructions `i..n-1`, splicing calls to straight-line pure helpers in `cands`. */
// local
function xaAirOptLSlBlkInsts(insts: unknown, i: unknown, n: unknown, cands: unknown, selfNm: unknown, callerVt: unknown, callerBlks: unknown, callerGp0: unknown, callerGp: unknown, compactP: unknown, pfx0: unknown, sm: unknown, cnt: unknown, acc: unknown, chg: unknown): unknown {
  if ((i >= n)) {
    return [xaAirListToVec(reverse(acc)), sm, cnt, chg];
  } else {
    const ins = al_vec_ref(insts, i);
    const op0 = xaAirInstOp(ins);
    const op = (stringp(op0) ? op0 : al_str(op0));
    const dsts = xaAirInstDsts(ins);
    const args = xaAirInstArgs(ins);
    const calNm = (
      ((al_equal(op, "call") || al_equal(op, "call.u")) &&
        pairp(dsts) &&
        (tail(dsts) === null) &&
        pairp(args) &&
        al_truthy(xaAirOptLSlCallAttrsOkP(ins, callerVt)))
        ? xaAirVCalleeName(args)
        : null
    );
    const desc = ((stringp(calNm) && (!(al_equal(calNm, selfNm)))) ? (cands.get(calNm) ?? null) : null);
    const callee = ((desc === null) ? null : nth(0n, desc));
    const cargs = ((desc === null) ? null : xaAirOptLSlSubOps(tail(args), sm, null));
    const bps = (
      (desc === null)
        ? null
        : (() => {
          const cb0 = al_vec_ref(xaAirFnBlocks(callee), 0n);
          const ep = xaAirBlkParams(cb0);
          if ((ep === null)) {
            return xaAirFnParams(callee);
          } else {
            return ep;
          }
        })()
    );
    const bodyB = ((desc === null) ? null : nth(1n, desc));
    const rv0 = ((bodyB === null) ? null : xaAirOptLIcRet1(bodyB));
    const needF = xaAirInstFacts(ins);
    const useGp = ((al_truthy(compactP) && (!(desc === null)) && pairp(nth(3n, desc))) ? callerGp0 : callerGp);
    if (((!(desc === null)) &&
      (xaListLen(cargs) === xaListLen(bps)) &&
      al_equal(al_str(xaAirVDstType(head(dsts))), al_str(head(xaAirFnRets(callee)))) &&
      al_truthy(xaAirOptLSlArgsTyOkP(bps, tail(args), callerVt)) &&
      al_truthy(xaAirOptLSlArgsFixP(bps, cargs, nth(2n, desc), callerVt, useGp)) &&
      al_truthy(xaAirOptLSlPfsOkP(bps, cargs, callerVt, callerBlks, useGp)) &&
      al_truthy(xaAirOptLSlRetFactsOkP(needF, rv0, xaAirOptLSlSubOp(rv0, xaAirOptLSlBindParams(bps, cargs, new Map())), xaAirFnValtbl(callee), callerVt)))) {
      const lm0 = xaAirOptLSlBindParams(bps, cargs, new Map());
      const pfx = (pfx0 + (al_str(cnt) + "_"));
      const sp0 = xaAirOptLSlSpliceList(nth(3n, desc), pfx, lm0, acc);
      const sp = xaAirOptLSlSplice(xaAirBlkInsts(bodyB), 0n, al_len(xaAirBlkInsts(bodyB)), pfx, tail(sp0), head(sp0));
      const rv = xaAirOptLSlSubOp(rv0, tail(sp));
      if (al_eq(xaAirVOpTag(rv), sym("var"))) {
        return xaAirOptLSlBlkInsts(insts, al_wrap((i + 1n)), n, cands, selfNm, callerVt, callerBlks, callerGp0, callerGp, compactP, pfx0, mapPut(sm, xaAirVDstName(head(dsts)), rv), al_wrap((cnt + 1n)), head(sp), true);
      } else {
        const nins = (
          (al_len(sm) === 0n)
            ? ins
            : xaAirMkInst(
              dsts,
              op0,
              xaAirOptLSlSubOps(args, sm, null),
              needF,
              xaAirInstSrc(ins),
              xaAirInstAttrs(ins)
            )
        );
        return xaAirOptLSlBlkInsts(insts, al_wrap((i + 1n)), n, cands, selfNm, callerVt, callerBlks, callerGp0, callerGp, compactP, pfx0, sm, cnt, cons(nins, acc), chg);
      }
    } else {
      const nins = (
        (al_len(sm) === 0n)
          ? ins
          : xaAirMkInst(
            dsts,
            op0,
            xaAirOptLSlSubOps(args, sm, null),
            needF,
            xaAirInstSrc(ins),
            xaAirInstAttrs(ins)
          )
      );
      return xaAirOptLSlBlkInsts(insts, al_wrap((i + 1n)), n, cands, selfNm, callerVt, callerBlks, callerGp0, callerGp, compactP, pfx0, sm, cnt, cons(nins, acc), chg);
    }
  }
}

/** Apply accumulated substitution `sm` across all blocks of `fn` when any splice occurred. */
// local
function xaAirOptLSlApplySm(blocks: unknown, b: unknown, nb: unknown, sm: unknown, acc: unknown): unknown {
  if ((b >= nb)) {
    return xaAirListToVec(reverse(acc));
  } else {
    const blk = al_vec_ref(blocks, b);
    const insts = xaAirBlkInsts(blk);
    const ni = al_len(insts);
    const ninsts = xaAirOptLSlApplyInsts(insts, 0n, ni, sm, null);
    const tm = xaAirBlkTerm(blk);
    const ntm = (
      (tm === null)
        ? null
        : xaAirMkTerm(
          xaAirTermOp(tm),
          xaAirOptLSlSubOps(xaAirTermArgs(tm), sm, null),
          xaAirTermSrc(tm),
          xaAirTermAttrs(tm)
        )
    );
    return xaAirOptLSlApplySm(blocks, al_wrap((b + 1n)), nb, sm, cons(
      xaAirMkBlk(xaAirBlkId(blk), xaAirBlkName(blk), xaAirBlkParams(blk), ninsts, ntm, xaAirBlkAttrs(blk)),
      acc
    ));
  }
}

/** Helper for `xa-air-opt-l-sl-apply-sm` over one block's instructions. */
// local
function xaAirOptLSlApplyInsts(insts: unknown, i: unknown, n: unknown, sm: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return xaAirListToVec(reverse(acc));
  } else {
    const ins = al_vec_ref(insts, i);
    return xaAirOptLSlApplyInsts(insts, al_wrap((i + 1n)), n, sm, cons(
      xaAirMkInst(
        xaAirInstDsts(ins),
        xaAirInstOp(ins),
        xaAirOptLSlSubOps(xaAirInstArgs(ins), sm, null),
        xaAirInstFacts(ins),
        xaAirInstSrc(ins),
        xaAirInstAttrs(ins)
      ),
      acc
    ));
  }
}

/** Inline a plain `tailcall`/`tailcall.u` terminator (no `ret-guard`/ABI/handler attrs) into `blk` if its callee is in `cands`. */
// local
function xaAirOptLSlTryTail(blk: unknown, cands: unknown, selfNm: unknown, callerVt: unknown, callerBlks: unknown, callerGp0: unknown, callerGp: unknown, compactP: unknown, callerRet: unknown, pfx0: unknown, sm: unknown, cnt: unknown): unknown {
  const tm = xaAirBlkTerm(blk);
  const top = (
    (tm === null)
      ? ""
      : (() => {
        const o = xaAirTermOp(tm);
        if (stringp(o)) {
          return o;
        } else {
          return al_str(o);
        }
      })()
  );
  const targs = ((tm === null) ? null : xaAirTermArgs(tm));
  if ((!((al_equal(top, "tailcall") || al_equal(top, "tailcall.u")) &&
    (xaAirTermAttrs(tm) === null) &&
    pairp(targs) &&
    stringp(callerRet)))) {
    return null;
  } else {
    const calNm = xaAirVCalleeName(targs);
    const desc = ((stringp(calNm) && (!(al_equal(calNm, selfNm)))) ? (cands.get(calNm) ?? null) : null);
    const callee = ((desc === null) ? null : nth(0n, desc));
    const cargs = ((desc === null) ? null : xaAirOptLSlSubOps(tail(targs), sm, null));
    const bps = (
      (desc === null)
        ? null
        : (() => {
          const cb0 = al_vec_ref(xaAirFnBlocks(callee), 0n);
          const ep = xaAirBlkParams(cb0);
          if ((ep === null)) {
            return xaAirFnParams(callee);
          } else {
            return ep;
          }
        })()
    );
    const useGp = ((al_truthy(compactP) && (!(desc === null)) && pairp(nth(3n, desc))) ? callerGp0 : callerGp);
    if (((!(desc === null)) &&
      (xaListLen(cargs) === xaListLen(bps)) &&
      al_equal(callerRet, al_str(head(xaAirFnRets(callee)))) &&
      al_truthy(xaAirOptLSlArgsTyOkP(bps, tail(targs), callerVt)) &&
      al_truthy(xaAirOptLSlArgsFixP(bps, cargs, nth(2n, desc), callerVt, useGp)) &&
      al_truthy(xaAirOptLSlPfsOkP(bps, cargs, callerVt, callerBlks, useGp)))) {
      const bodyB = nth(1n, desc);
      const lm0 = xaAirOptLSlBindParams(bps, cargs, new Map());
      const pfx = (pfx0 + (al_str(cnt) + "_"));
      const curI = xaAirBlkInsts(blk);
      const acc0 = xaAirOptLIcPushVec(curI, 0n, al_len(curI), null);
      const sp0 = xaAirOptLSlSpliceList(nth(3n, desc), pfx, lm0, acc0);
      const sp = xaAirOptLSlSplice(xaAirBlkInsts(bodyB), 0n, al_len(xaAirBlkInsts(bodyB)), pfx, tail(sp0), head(sp0));
      const rv = xaAirOptLSlSubOp(xaAirOptLIcRet1(bodyB), tail(sp));
      const nblk = xaAirMkBlk(
        xaAirBlkId(blk),
        xaAirBlkName(blk),
        xaAirBlkParams(blk),
        xaAirListToVec(reverse(head(sp))),
        xaAirMkTerm("ret", [rv], xaAirTermSrc(tm), null),
        xaAirBlkAttrs(blk)
      );
      return [nblk, al_wrap((cnt + 1n)), true];
    } else {
      return null;
    }
  }
}

/** Transitively resolve variable substitution chain `sm` (so out-of-order block vectors `[entry, use, def]` never leave dangling deleted defs). */
// local
function xaAirOptLSlResOp(o: unknown, sm: unknown, left: unknown): unknown {
  if ((!(al_eq(xaAirVOpTag(o), sym("var"))))) {
    return o;
  } else {
    const h = (sm.get(xaAirVOpArg1(o)) ?? null);
    if ((h === null)) {
      return o;
    } else if ((left <= 0n)) {
      return null;
    } else {
      return xaAirOptLSlResOp(h, sm, al_wrap((left - 1n)));
    }
  }
}

/** Flatten `sm` so every mapped key resolves directly to its final non-deleted operand. */
// local
function xaAirOptLSlFlattenSm(ks: unknown, sm: unknown, lim: unknown, out: unknown): unknown {
  if ((ks === null)) {
    return out;
  } else {
    const rv = xaAirOptLSlResOp((sm.get(head(ks)) ?? null), sm, lim);
    if ((rv === null)) {
      return null;
    } else {
      return xaAirOptLSlFlattenSm(tail(ks), sm, lim, mapPut(out, head(ks), rv));
    }
  }
}

/** Inline straight-line pure-ALU helpers across one caller function, then run demanded-mask cleanup. */
// local
function xaAirOptLSlInlineFn(fn: unknown, cands: unknown): unknown {
  if (((!(al_truthy(xaAirVHasAttrP(xaAirFnAttrs(fn), "loop-opt")))) ||
    (!mapp(xaAirFnValtbl(fn))) ||
    (!mapp(xaAirFnBlkidx(fn))))) {
    return fn;
  } else {
    const blks = xaAirFnBlocks(fn);
    const nb = al_len(blks);
    const selfNm = al_str(xaAirFnName(fn));
    const callerVt = xaAirFnValtbl(fn);
    const callerBi = xaAirFnBlkidx(fn);
    const compactP = xaAirVHasAttrP(xaAirFnAttrs(fn), "wasm-compact");
    const callerGp0 = ((nb > 0n) ? xaAirOptLSlCallerGuards(0n, blks, callerBi, 8n, new Map()) : new Map());
    const callerGp = xaAirOptLSlFixBlks(blks, 0n, nb, callerGp0);
    const rets = xaAirFnRets(fn);
    const callerRet = ((pairp(rets) && (tail(rets) === null)) ? al_str(head(rets)) : null);
    const pfx0 = xaAirOptLSlFreshPfx("_sl", mapKeys(callerVt), mapKeys(callerBi), 0n);
    const r = xaAirOptLSlBlks(blks, 0n, nb, cands, selfNm, callerVt, callerGp0, callerGp, compactP, callerRet, pfx0, new Map(), 0n, null, null);
    if ((nth(2n, r) === null)) {
      return fn;
    } else {
      const b1 = xaAirListToVec(reverse(nth(0n, r)));
      const sm0 = nth(1n, r);
      const smN = al_len(sm0);
      const sm1 = ((smN === 0n) ? sm0 : xaAirOptLSlFlattenSm(mapKeys(sm0), sm0, al_wrap((smN + 1n)), new Map()));
      if ((sm1 === null)) {
        return fn;
      } else {
        const b2 = ((smN === 0n) ? b1 : xaAirOptLSlApplySm(b1, 0n, nb, sm1, null));
        return xaAirOptLDemandedMaskFn(xaAirOptLFnCore(xaAirOptRebuildFnBi(fn, b2, callerBi)));
      }
    }
  }
}

/** Loop over blocks `b..nb-1` splicing calls and tailcalls to straight-line pure helpers. */
// local
function xaAirOptLSlBlks(blks: unknown, b: unknown, nb: unknown, cands: unknown, selfNm: unknown, callerVt: unknown, callerGp0: unknown, callerGp: unknown, compactP: unknown, callerRet: unknown, pfx0: unknown, sm: unknown, cnt: unknown, acc: unknown, chg: unknown): unknown {
  if ((b >= nb)) {
    return [acc, sm, chg];
  } else {
    const blk = al_vec_ref(blks, b);
    const r = xaAirOptLSlBlkInsts(xaAirBlkInsts(blk), 0n, al_len(xaAirBlkInsts(blk)), cands, selfNm, callerVt, blks, callerGp0, callerGp, compactP, pfx0, sm, cnt, null, null);
    const nblk0 = xaAirMkBlk(
      xaAirBlkId(blk),
      xaAirBlkName(blk),
      xaAirBlkParams(blk),
      nth(0n, r),
      xaAirBlkTerm(blk),
      xaAirBlkAttrs(blk)
    );
    const tr = xaAirOptLSlTryTail(nblk0, cands, selfNm, callerVt, blks, callerGp0, callerGp, compactP, callerRet, pfx0, nth(1n, r), nth(2n, r));
    const nblk = ((tr === null) ? nblk0 : nth(0n, tr));
    const cnt1 = ((tr === null) ? nth(2n, r) : nth(1n, tr));
    const chg1 = (al_truthy(chg) ? chg : al_or(nth(3n, r), () => al_bool((!(tr === null)))));
    return xaAirOptLSlBlks(blks, al_wrap((b + 1n)), nb, cands, selfNm, callerVt, callerGp0, callerGp, compactP, callerRet, pfx0, nth(1n, r), cnt1, cons(nblk, acc), chg1);
  }
}

/** One sweep of straight-line pure-ALU helper inlining across `fns`; returns `(fns1 . changed)`. */
// local
function xaAirOptLSlModSweep(fns: unknown, cands: unknown, acc: unknown, chg: unknown): unknown {
  if ((fns === null)) {
    return cons(reverse(acc), chg);
  } else {
    const f0 = head(fns);
    const f1 = xaAirOptLSlInlineFn(f0, cands);
    return xaAirOptLSlModSweep(tail(fns), cands, cons(f1, acc), (al_truthy(chg) ? chg : al_bool((!(al_eq(f1, f0))))));
  }
}

/** Verify all blocks `bi..nb-1` of a pure-scalar loop candidate contain only pure ALU ops, plain/fix params, and `jump`/`br`/`ret1` terms. */
// local
function xaAirOptLSlLoopBlksOkP(blks: unknown, bi: unknown, nb: unknown, tot: unknown, maxIns: unknown): unknown {
  if ((bi >= nb)) {
    return al_bool((tot <= maxIns));
  } else {
    const blk = al_vec_ref(blks, bi);
    const insts = xaAirBlkInsts(blk);
    const ni = al_len(insts);
    const tm = xaAirBlkTerm(blk);
    const top = (
      (tm === null)
        ? ""
        : (() => {
          const o = xaAirTermOp(tm);
          if (stringp(o)) {
            return o;
          } else {
            return al_str(o);
          }
        })()
    );
    const targs = ((tm === null) ? null : xaAirTermArgs(tm));
    const tok = (
      (al_equal(top, "ret") && (pairp(targs) && al_bool((tail(targs) === null)))) ||
      (
        (
          al_equal(top, "jump") &&
          (
            pairp(targs) &&
            (al_bool((tail(targs) === null)) && al_eq(xaAirVOpTag(head(targs)), sym("blk-ref")))
          )
        ) ||
        (
          al_equal(top, "br") &&
          (
            al_bool((xaListLen(targs) === 3n)) &&
            (
              al_eq(xaAirVOpTag(nth(1n, targs)), sym("blk-ref")) &&
              al_eq(xaAirVOpTag(nth(2n, targs)), sym("blk-ref"))
            )
          )
        )
      )
    );
    if ((al_truthy(tok) &&
      al_truthy(xaAirOptLIcArmOkP(insts, 0n, ni)) &&
      al_truthy(xaAirOptLSlParamsFixOnlyP(xaAirBlkParams(blk))) &&
      (!(al_truthy(xaAirOptTagsHasP(xaAirBlkAttrs(blk), "handler")))))) {
      return xaAirOptLSlLoopBlksOkP(blks, al_wrap((bi + 1n)), nb, al_wrap((tot + ni)), maxIns);
    } else {
      return null;
    }
  }
}

/** Increment call-site count for `nm` in `cm`. */
// local
function xaAirOptLSlCcInc(cm: unknown, nm: unknown): unknown {
  if ((!stringp(nm))) {
    return cm;
  } else {
    const v = (cm.get(nm) ?? null);
    return mapPut(cm, nm, ((v === null) ? 1n : al_wrap((v + 1n))));
  }
}

/** Count direct calls across `insts[i..n-1]`. */
// local
function xaAirOptLSlCcInsts(insts: unknown, i: unknown, n: unknown, cm: unknown): unknown {
  if ((i >= n)) {
    return cm;
  } else {
    const ins = al_vec_ref(insts, i);
    const op0 = xaAirInstOp(ins);
    const op = (stringp(op0) ? op0 : al_str(op0));
    const cm1 = (
      (al_equal(op, "call") || al_equal(op, "call.u"))
        ? xaAirOptLSlCcInc(cm, xaAirVCalleeName(xaAirInstArgs(ins)))
        : cm
    );
    return xaAirOptLSlCcInsts(insts, al_wrap((i + 1n)), n, cm1);
  }
}

/** Count direct calls and tailcalls across `blks[b..nb-1]`. */
// local
function xaAirOptLSlCcBlks(blks: unknown, b: unknown, nb: unknown, cm: unknown): unknown {
  if ((b >= nb)) {
    return cm;
  } else {
    const blk = al_vec_ref(blks, b);
    const insts = xaAirBlkInsts(blk);
    const cm1 = xaAirOptLSlCcInsts(insts, 0n, al_len(insts), cm);
    const tm = xaAirBlkTerm(blk);
    const top = (
      (tm === null)
        ? ""
        : (() => {
          const o = xaAirTermOp(tm);
          if (stringp(o)) {
            return o;
          } else {
            return al_str(o);
          }
        })()
    );
    const cm2 = (
      (al_equal(top, "tailcall") || al_equal(top, "tailcall.u"))
        ? xaAirOptLSlCcInc(cm1, xaAirVCalleeName(xaAirTermArgs(tm)))
        : cm1
    );
    return xaAirOptLSlCcBlks(blks, al_wrap((b + 1n)), nb, cm2);
  }
}

/** Count total direct call/tailcall sites per callee across `fns`. */
// local
function xaAirOptLSlCallCounts(fns: unknown, cm: unknown): unknown {
  if ((fns === null)) {
    return cm;
  } else {
    const blks = xaAirFnBlocks(head(fns));
    return xaAirOptLSlCallCounts(tail(fns), xaAirOptLSlCcBlks(blks, 0n, al_len(blks), cm));
  }
}

/** Collect pure-scalar multi-block loop helpers for tail/single-site splicing (`<= 36` blks for single-site, `<= 16` otherwise). */
// local
function xaAirOptLSlLoopCollect(fns: unknown, cc: unknown, m: unknown): unknown {
  if ((fns === null)) {
    return m;
  } else {
    const f = head(fns);
    const nm = al_str(xaAirFnName(f));
    const blks = xaAirFnBlocks(f);
    const nb = al_len(blks);
    const at = xaAirFnAttrs(f);
    const vt = xaAirFnValtbl(f);
    const cnt = (() => {
      const v = (cc.get(nm) ?? null);
      if ((v === null)) {
        return 0n;
      } else {
        return v;
      }
    })();
    const singleP = al_bool((cnt === 1n));
    const maxB = (al_truthy(singleP) ? 36n : 16n);
    const maxI = (al_truthy(singleP) ? 280n : 140n);
    const bps = ((nb <= 0n) ? null : xaAirOptLSlCalleeBps(f));
    const gpM = ((nb >= 2n) ? xaAirOptLSlSeedParamFix(bps, new Map()) : sym("reject"));
    const ok = (
      (nb >= 2n)
        ? (
          (nb <= maxB)
            ? (
              mapp(vt)
                ? (
                  (!(al_eq(gpM, sym("reject"))))
                    ? (
                      al_equal(xaAirFnCaps(f), 0n)
                        ? (
                          (!al_truthy(xaAirOptHInlineFnForbiddenAttrP(f)))
                            ? (
                              (!(al_truthy(xaAirVHasAttrP(at, "ffi-export"))))
                                ? (
                                  al_truthy(xaAirOptHInlineParamsOkP(xaAirFnParams(f), vt))
                                    ? ((xaListLen(xaAirFnRets(f)) === 1n) ? xaAirOptLSlLoopBlksOkP(blks, 0n, nb, 0n, maxI) : null)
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
    return xaAirOptLSlLoopCollect(tail(fns), cc, (al_truthy(ok) ? mapPut(m, nm, [f, singleP, bps, gpM]) : m));
  }
}

/** Prefix block-ref target names (with disjoint `"b_"` namespace) and SSA var names across an operand for loop splicing. */
// local
function xaAirOptLSlRenOp(o: unknown, pfx: unknown): unknown {
  const tg = xaAirVOpTag(o);
  if (al_eq(tg, sym("var"))) {
    return [sym("var"), (pfx + xaAirVOpArg1(o))];
  } else if (al_eq(tg, sym("blk-ref"))) {
    return [sym("blk-ref"), (pfx + ("b_" + nth(1n, o))), xaAirOptLSlRenOps(nth(2n, o), pfx, null)];
  } else {
    return o;
  }
}

/** Prefix all operands in `ops` with `pfx`. */
// local
function xaAirOptLSlRenOps(ops: unknown, pfx: unknown, acc: unknown): unknown {
  if ((ops === null)) {
    return reverse(acc);
  } else {
    return xaAirOptLSlRenOps(tail(ops), pfx, cons(xaAirOptLSlRenOp(head(ops), pfx), acc));
  }
}

/** Prefix all parameter names in `ps` with `pfx`, preserving only verified `"fix"` facts (never unverified `(range ...)`). */
// local
function xaAirOptLSlRenParams(ps: unknown, pfx: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return reverse(acc);
  } else {
    const p = head(ps);
    const nnm = (pfx + xaAirVParamName(p));
    const ty = xaAirVParamType(p);
    const fs = xaAirVParamFacts(p);
    const np = (al_truthy(xaAirVHasFactP(fs, "fix")) ? [nnm, ty, ["fix"]] : [nnm, ty]);
    return xaAirOptLSlRenParams(tail(ps), pfx, cons(np, acc));
  }
}

/** Prefix dst names and operand names across `insts[i..n-1]`. */
// local
function xaAirOptLSlRenInsts(insts: unknown, i: unknown, n: unknown, pfx: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return xaAirListToVec(reverse(acc));
  } else {
    const ins = al_vec_ref(insts, i);
    const d0 = head(xaAirInstDsts(ins));
    const nins = xaAirMkInst(
      [[(pfx + xaAirVDstName(d0)), xaAirVDstType(d0)]],
      xaAirInstOp(ins),
      xaAirOptLSlRenOps(xaAirInstArgs(ins), pfx, null),
      xaAirInstFacts(ins),
      xaAirInstSrc(ins),
      xaAirInstAttrs(ins)
    );
    return xaAirOptLSlRenInsts(insts, al_wrap((i + 1n)), n, pfx, cons(nins, acc));
  }
}

/** Clone callee blocks `bi..nb-1` with prefix `pfx` and IDs from `next-id`; if `ret-cont` is non-nil, rewrite `ret v` -> `jump ret-cont v`. */
// local
function xaAirOptLSlCloneLoopBlks(cblks: unknown, bi: unknown, nb: unknown, pfx: unknown, fnPs: unknown, retCont: unknown, nextId: unknown, acc: unknown): unknown {
  if ((bi >= nb)) {
    return reverse(acc);
  } else {
    const b = al_vec_ref(cblks, bi);
    const bps0 = (((bi === 0n) && (xaAirBlkParams(b) === null)) ? fnPs : xaAirBlkParams(b));
    const nbps = xaAirOptLSlRenParams(bps0, pfx, null);
    const ninsts = xaAirOptLSlRenInsts(xaAirBlkInsts(b), 0n, al_len(xaAirBlkInsts(b)), pfx, null);
    const tm = xaAirBlkTerm(b);
    const top0 = xaAirTermOp(tm);
    const top = (stringp(top0) ? top0 : al_str(top0));
    const rargs = xaAirOptLSlRenOps(xaAirTermArgs(tm), pfx, null);
    const ntm = (
      (stringp(retCont) && al_equal(top, "ret"))
        ? xaAirMkTerm("jump", [[sym("blk-ref"), retCont, rargs]], xaAirTermSrc(tm), null)
        : xaAirMkTerm(top0, rargs, xaAirTermSrc(tm), xaAirTermAttrs(tm))
    );
    const nb1 = xaAirMkBlk(nextId, (pfx + ("b_" + xaAirBlkName(b))), nbps, ninsts, ntm, xaAirBlkAttrs(b));
    return xaAirOptLSlCloneLoopBlks(cblks, al_wrap((bi + 1n)), nb, pfx, fnPs, retCont, al_wrap((nextId + 1n)), cons(nb1, acc));
  }
}

/** Copy slice `insts[i..end-1]` into a vector. */
// local
function xaAirOptLSlSliceInsts(insts: unknown, i: unknown, end: unknown, acc: unknown): unknown {
  if ((i >= end)) {
    return xaAirListToVec(reverse(acc));
  } else {
    return xaAirOptLSlSliceInsts(insts, al_wrap((i + 1n)), end, cons(al_vec_ref(insts, i), acc));
  }
}

/** True when any instruction in `insts[i..n-1]` opens/closes a catch/arena region or is an `h.case`. */
// local
function xaAirOptLSlInstsRegionP(insts: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else if (al_truthy((() => {
    const o = xaAirInstOp(al_vec_ref(insts, i));
    const s = (stringp(o) ? o : al_str(o));
    return (
      al_equal(s, "h.case")
        ? true
        : al_or(stringEqAt(s, 0n, "h.catch"), () => stringEqAt(s, 0n, "h.arena"))
    );
  })())) {
    return true;
  } else {
    return xaAirOptLSlInstsRegionP(insts, al_wrap((i + 1n)), n);
  }
}

/** True when any block in `blks[b..nb-1]` contains a catch/arena region or `h.case` instruction. */
// local
function xaAirOptLSlHasRegionP(blks: unknown, b: unknown, nb: unknown): unknown {
  if ((b >= nb)) {
    return null;
  } else {
    const insts = xaAirBlkInsts(al_vec_ref(blks, b));
    if (al_truthy(xaAirOptLSlInstsRegionP(insts, 0n, al_len(insts)))) {
      return true;
    } else {
      return xaAirOptLSlHasRegionP(blks, al_wrap((b + 1n)), nb);
    }
  }
}

/** Return entry block parameters of `callee`, falling back to function-level parameters when entry block omits them. */
// local
function xaAirOptLSlCalleeBps(callee: unknown): unknown {
  const ep = xaAirBlkParams(al_vec_ref(xaAirFnBlocks(callee), 0n));
  if ((ep === null)) {
    return xaAirFnParams(callee);
  } else {
    return ep;
  }
}

/** Verify every `ret` operand across `cblks[bi..cnb-1]` covers `need` facts after `ren-params` cloning. */
// local
function xaAirOptLSlLoopRetsOkP(cblks: unknown, bi: unknown, cnb: unknown, calleeVt: unknown, need: unknown): unknown {
  if (((need === null) || (bi >= cnb))) {
    return true;
  } else {
    const rv = xaAirOptLIcRet1(al_vec_ref(cblks, bi));
    if ((rv === null)) {
      return xaAirOptLSlLoopRetsOkP(cblks, al_wrap((bi + 1n)), cnb, calleeVt, need);
    } else if (al_eq(xaAirVOpTag(rv), sym("var"))) {
      const ve = xaAirVValEntry(xaAirVOpArg1(rv), calleeVt);
      const fs = ((ve === null) ? null : nth(2n, ve));
      const idx = ((ve === null) ? -1n : nth(4n, ve));
      const pfs = ((numberp(idx) && (idx >= 0n)) ? fs : (al_truthy(xaAirVHasFactP(fs, "fix")) ? ["fix"] : null));
      if (al_truthy(xaAirOptLicmFactsSubP(need, pfs))) {
        return xaAirOptLSlLoopRetsOkP(cblks, al_wrap((bi + 1n)), cnb, calleeVt, need);
      } else {
        return null;
      }
    } else {
      return null;
    }
  }
}

/** Find the first non-tail `(call (sym single-site-loop) ...)` in `insts[i..n-1]`; returns `(list i callee dst args facts)` or nil. */
// local
function xaAirOptLSlFindNtLoop(insts: unknown, i: unknown, n: unknown, lcands: unknown, selfNm: unknown, callerVt: unknown, callerBlks: unknown, callerGp: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else {
    const ins = al_vec_ref(insts, i);
    const op0 = xaAirInstOp(ins);
    const op = (stringp(op0) ? op0 : al_str(op0));
    const dsts = xaAirInstDsts(ins);
    const args = xaAirInstArgs(ins);
    if (((al_equal(op, "call") || al_equal(op, "call.u")) &&
      pairp(dsts) &&
      (tail(dsts) === null) &&
      pairp(args) &&
      al_truthy(xaAirOptLSlCallAttrsOkP(ins, callerVt)))) {
      const cnm = xaAirVCalleeName(args);
      const ent = ((stringp(cnm) && (!(al_equal(cnm, selfNm)))) ? (lcands.get(cnm) ?? null) : null);
      const d0 = head(dsts);
      if ((pairp(ent) &&
        (!(nth(1n, ent) === null)) &&
        al_truthy((() => {
          const cfn = nth(0n, ent);
          const bps = nth(2n, ent);
          const gpM = nth(3n, ent);
          const cblks = xaAirFnBlocks(cfn);
          return (
            (xaListLen(tail(args)) === xaListLen(bps))
              ? (
                al_equal(al_str(xaAirVDstType(d0)), al_str(head(xaAirFnRets(cfn))))
                  ? (
                    al_truthy(xaAirOptLSlArgsTyOkP(bps, tail(args), callerVt))
                      ? (
                        al_truthy(xaAirOptLSlArgsFixP(bps, tail(args), gpM, callerVt, callerGp))
                          ? (
                            al_truthy(xaAirOptLSlPfsOkP(bps, tail(args), callerVt, callerBlks, callerGp))
                              ? xaAirOptLSlLoopRetsOkP(cblks, 0n, al_len(cblks), xaAirFnValtbl(cfn), xaAirInstFacts(ins))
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
        })()))) {
        return [i, nth(0n, ent), d0, tail(args), xaAirInstFacts(ins)];
      } else {
        return xaAirOptLSlFindNtLoop(insts, al_wrap((i + 1n)), n, lcands, selfNm, callerVt, callerBlks, callerGp);
      }
    } else {
      return xaAirOptLSlFindNtLoop(insts, al_wrap((i + 1n)), n, lcands, selfNm, callerVt, callerBlks, callerGp);
    }
  }
}

/** Merge effects of all spliced cyclic callees in `cfns` onto `fn` (including `div` bit 64 unless `fn` is `total`). */
// local
function xaAirOptLSlMergeEffs(fn: unknown, cfns: unknown): unknown {
  if ((cfns === null)) {
    return fn;
  } else {
    return xaAirOptLSlMergeEffs(xaAirOptLlMergeEff(fn, head(cfns)), tail(cfns));
  }
}

/** Splice pure-scalar multi-block loop tailcalls and single-site non-tail loop calls into `fn`. */
// local
function xaAirOptLSlTailLoopFn(fn: unknown, lcands: unknown): unknown {
  const blks = xaAirFnBlocks(fn);
  const nb = al_len(blks);
  if (((!(al_truthy(xaAirVHasAttrP(xaAirFnAttrs(fn), "loop-opt")))) ||
    (!mapp(xaAirFnValtbl(fn))) ||
    (!mapp(xaAirFnBlkidx(fn))) ||
    (nb > 56n) ||
    al_truthy(xaAirOptHasHandlerP(blks, 0n, nb)) ||
    al_truthy(xaAirOptLSlHasRegionP(blks, 0n, nb)))) {
    return fn;
  } else {
    const selfNm = al_str(xaAirFnName(fn));
    const callerVt = xaAirFnValtbl(fn);
    const callerBi = xaAirFnBlkidx(fn);
    const callerGp = xaAirOptLSlFixBlks(blks, 0n, nb, ((nb > 0n) ? xaAirOptLSlCallerGuards(0n, blks, callerBi, 8n, new Map()) : new Map()));
    const rets = xaAirFnRets(fn);
    const cret = ((pairp(rets) && (tail(rets) === null)) ? al_str(head(rets)) : null);
    const pfx0 = xaAirOptLSlFreshPfx("_lp", mapKeys(callerVt), mapKeys(callerBi), 0n);
    const r = xaAirOptLSlTlScan(blks, 0n, nb, lcands, selfNm, callerVt, callerGp, cret, pfx0, nb, 0n, null, null, null);
    if ((nth(2n, r) === null)) {
      return fn;
    } else {
      const allB = xaAirListToVec(xaAppendFast(reverse(nth(0n, r)), nth(1n, r)));
      const fn1 = xaAirOptLSlMergeEffs(xaAirOptRebuildFn(fn, allB), nth(2n, r));
      return xaAirOptLDemandedMaskFn(xaAirOptLFnCore(fn1));
    }
  }
}

/** Scan blocks `b..nb-1` for single-site non-tail loop calls or plain tailcall loops; returns `(list upd-blks-rev appended-blks-fwd spliced-callees)`. */
// local
function xaAirOptLSlTlScan(blks: unknown, b: unknown, nb: unknown, lcands: unknown, selfNm: unknown, callerVt: unknown, callerGp: unknown, cret: unknown, pfx0: unknown, nextId: unknown, cnt: unknown, bacc: unknown, appAcc: unknown, cfns: unknown): unknown {
  if ((b >= nb)) {
    return [bacc, appAcc, cfns];
  } else {
    const blk = al_vec_ref(blks, b);
    const insts = xaAirBlkInsts(blk);
    const ni = al_len(insts);
    const nt = (
      (nextId < 60n)
        ? xaAirOptLSlFindNtLoop(insts, 0n, ni, lcands, selfNm, callerVt, blks, callerGp)
        : null
    );
    if ((!(nt === null))) {
      const ci = nth(0n, nt);
      const callee = nth(1n, nt);
      const d0 = nth(2n, nt);
      const cargs = nth(3n, nt);
      const dfacts = nth(4n, nt);
      const cblks = xaAirFnBlocks(callee);
      const cnb = al_len(cblks);
      const pfx = (pfx0 + (al_str(cnt) + "_"));
      const contNm = (pfx + "_cont");
      const cloned = xaAirOptLSlCloneLoopBlks(cblks, 0n, cnb, pfx, xaAirFnParams(callee), contNm, nextId, null);
      const b0Nm = (pfx + ("b_" + xaAirBlkName(al_vec_ref(cblks, 0n))));
      const bPre = xaAirMkBlk(
        xaAirBlkId(blk),
        xaAirBlkName(blk),
        xaAirBlkParams(blk),
        xaAirOptLSlSliceInsts(insts, 0n, ci, null),
        xaAirMkTerm("jump", [[sym("blk-ref"), b0Nm, cargs]], null, null),
        xaAirBlkAttrs(blk)
      );
      const cparam = (
        (dfacts === null)
          ? [xaAirVDstName(d0), xaAirVDstType(d0)]
          : [xaAirVDstName(d0), xaAirVDstType(d0), dfacts]
      );
      const bCont = xaAirMkBlk(
        al_wrap((nextId + cnb)),
        contNm,
        [cparam],
        xaAirOptLSlSliceInsts(insts, al_wrap((ci + 1n)), ni, null),
        xaAirBlkTerm(blk),
        null
      );
      return xaAirOptLSlTlScan(blks, al_wrap((b + 1n)), nb, lcands, selfNm, callerVt, callerGp, cret, pfx0, al_wrap((al_wrap((nextId + cnb)) + 1n)), al_wrap((cnt + 1n)), cons(bPre, bacc), xaAppendFast(appAcc, xaAppendFast(cloned, [bCont])), cons(callee, cfns));
    } else {
      const tm = xaAirBlkTerm(blk);
      const top = (
        (tm === null)
          ? ""
          : (() => {
            const o = xaAirTermOp(tm);
            if (stringp(o)) {
              return o;
            } else {
              return al_str(o);
            }
          })()
      );
      const targs = ((tm === null) ? null : xaAirTermArgs(tm));
      const calNm = (
        ((al_equal(top, "tailcall") || al_equal(top, "tailcall.u")) &&
          (xaAirTermAttrs(tm) === null) &&
          pairp(targs) &&
          stringp(cret))
          ? xaAirVCalleeName(targs)
          : null
      );
      const ent = (
        (stringp(calNm) && (!(al_equal(calNm, selfNm))) && (nextId < 60n))
          ? (lcands.get(calNm) ?? null)
          : null
      );
      const callee = (pairp(ent) ? nth(0n, ent) : null);
      const bps = (pairp(ent) ? nth(2n, ent) : null);
      const gpM = (pairp(ent) ? nth(3n, ent) : null);
      if (((!(callee === null)) &&
        (xaListLen(tail(targs)) === xaListLen(bps)) &&
        al_equal(cret, al_str(head(xaAirFnRets(callee)))) &&
        al_truthy(xaAirOptLSlArgsTyOkP(bps, tail(targs), callerVt)) &&
        al_truthy(xaAirOptLSlArgsFixP(bps, tail(targs), gpM, callerVt, callerGp)) &&
        al_truthy(xaAirOptLSlPfsOkP(bps, tail(targs), callerVt, blks, callerGp)))) {
        const cblks = xaAirFnBlocks(callee);
        const cnb = al_len(cblks);
        const pfx = (pfx0 + (al_str(cnt) + "_"));
        const cloned = xaAirOptLSlCloneLoopBlks(cblks, 0n, cnb, pfx, xaAirFnParams(callee), null, nextId, null);
        const b0Nm = (pfx + ("b_" + xaAirBlkName(al_vec_ref(cblks, 0n))));
        const nblk = xaAirMkBlk(
          xaAirBlkId(blk),
          xaAirBlkName(blk),
          xaAirBlkParams(blk),
          insts,
          xaAirMkTerm("jump", [[sym("blk-ref"), b0Nm, tail(targs)]], xaAirTermSrc(tm), null),
          xaAirBlkAttrs(blk)
        );
        return xaAirOptLSlTlScan(blks, al_wrap((b + 1n)), nb, lcands, selfNm, callerVt, callerGp, cret, pfx0, al_wrap((nextId + cnb)), al_wrap((cnt + 1n)), cons(nblk, bacc), xaAppendFast(appAcc, cloned), cons(callee, cfns));
      } else {
        return xaAirOptLSlTlScan(blks, al_wrap((b + 1n)), nb, lcands, selfNm, callerVt, callerGp, cret, pfx0, nextId, cnt, cons(blk, bacc), appAcc, cfns);
      }
    }
  }
}

/** One sweep of loop splicing across `fns`. */
// local
function xaAirOptLSlTlSweep(fns: unknown, lcands: unknown, acc: unknown, chg: unknown): unknown {
  if ((fns === null)) {
    return cons(reverse(acc), chg);
  } else {
    const f0 = head(fns);
    const f1 = xaAirOptLSlTailLoopFn(f0, lcands);
    return xaAirOptLSlTlSweep(tail(fns), lcands, cons(f1, acc), (al_truthy(chg) ? chg : al_bool((!(al_eq(f1, f0))))));
  }
}

/** Bounded loop splice fixpoint (up to `rem` sweeps so nested pure loops collapse into their entry export). */
// local
function xaAirOptLSlTlIter(fns: unknown, rem: unknown): unknown {
  if ((rem <= 0n)) {
    return fns;
  } else {
    const cc = xaAirOptLSlCallCounts(fns, new Map());
    const lc = xaAirOptLSlLoopCollect(fns, cc, new Map());
    if ((al_len(lc) === 0n)) {
      return fns;
    } else {
      const r = xaAirOptLSlTlSweep(fns, lc, null, null);
      if ((tail(r) === null)) {
        return head(r);
      } else {
        return xaAirOptLSlTlIter(head(r), al_wrap((rem - 1n)));
      }
    }
  }
}

/** Module pass: inline pure-ALU straight-line helpers (up to 2 sweeps) and pure-scalar loops (up to 4 sweeps). */
export function xaAirOptLInlineStraightMod(fns: unknown): unknown {
  const cands0 = xaAirOptLSlCollect(fns, new Map());
  const fns1 = (
    (al_len(cands0) === 0n)
      ? fns
      : (() => {
        const s1 = xaAirOptLSlModSweep(fns, cands0, null, null);
        if ((tail(s1) === null)) {
          return head(s1);
        } else {
          const cands1 = xaAirOptLSlCollect(head(s1), new Map());
          if ((al_len(cands1) === 0n)) {
            return head(s1);
          } else {
            return head(xaAirOptLSlModSweep(head(s1), cands1, null, null));
          }
        }
      })()
  );
  return xaAirOptLSlTlIter(fns1, 4n);
}

/** Whitelist of pure, trap-free, cheap scalar ALU opcodes safe to speculate across a branch into `l.select`. */
// local
function xaAirOptLIcOpOkP(op: unknown): unknown {
  return (
    al_equal(op, "h.const") ||
    (
      al_equal(op, "l.val.bits") ||
      (
        al_equal(op, "l.fix.word") ||
        (
          al_equal(op, "l.select") ||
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
                                                    (al_equal(op, "l.zext") || (al_equal(op, "l.sext") || al_equal(op, "l.trunc")))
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

/** Scalar value types accepted by `l.select` across x86-64, AArch64, and Wasm32 backends. */
// local
function xaAirOptLIcSelTyP(ty: unknown): unknown {
  const ts = (stringp(ty) ? ty : al_str(ty));
  return (
    al_equal(ts, "i64") ||
    (
      al_equal(ts, "i32") ||
      (
        al_equal(ts, "i16") ||
        (
          al_equal(ts, "i8") ||
          (
            al_equal(ts, "b1") ||
            (al_equal(ts, "val") || (al_equal(ts, "ptr") || (al_equal(ts, "f64") || al_equal(ts, "f32"))))
          )
        )
      )
    )
  );
}

/** True when `op` is an integer comparison whose output fuses with an immediately following `l.select`. */
// local
function xaAirOptLIcCmpOpP(op: unknown): unknown {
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

/** Verify all instructions `i..n-1` of a candidate arm are pure, single-dst, trap-free scalar ALU ops. */
// local
function xaAirOptLIcArmOkP(insts: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return true;
  } else {
    const ins = al_vec_ref(insts, i);
    const op0 = xaAirInstOp(ins);
    const op = (stringp(op0) ? op0 : al_str(op0));
    const dsts = xaAirInstDsts(ins);
    const args = xaAirInstArgs(ins);
    if ((!(pairp(dsts) && (tail(dsts) === null)))) {
      return null;
    } else if ((!al_truthy(xaAirOptLIcOpOkP(op)))) {
      return null;
    } else if (al_equal(op, "h.const")) {
      const a0 = (pairp(args) ? head(args) : null);
      if ((pairp(a0) &&
        (al_eq(head(a0), sym("imm-i")) ||
          al_eq(head(a0), sym("imm-nil")) ||
          al_eq(head(a0), sym("imm-t"))))) {
        return xaAirOptLIcArmOkP(insts, al_wrap((i + 1n)), n);
      } else {
        return null;
      }
    } else if ((al_equal(op, "l.shl") || al_equal(op, "l.shr") || al_equal(op, "l.sar"))) {
      const a1 = ((pairp(args) && pairp(tail(args))) ? nth(1n, args) : null);
      if ((pairp(a1) &&
        al_eq(head(a1), sym("imm-i")) &&
        al_truthy(xaAirOptLDmFxP(nth(1n, a1))) &&
        (nth(1n, a1) >= 0n) &&
        (nth(1n, a1) < 64n))) {
        return xaAirOptLIcArmOkP(insts, al_wrap((i + 1n)), n);
      } else {
        return null;
      }
    } else {
      return xaAirOptLIcArmOkP(insts, al_wrap((i + 1n)), n);
    }
  }
}

/** Strip branch-predicated facts/attrs from hoisted instructions (except unconditional `h.const` facts). */
// local
function xaAirOptLIcStripInst(ins: unknown): unknown {
  const op0 = xaAirInstOp(ins);
  const op = (stringp(op0) ? op0 : al_str(op0));
  if (al_equal(op, "h.const")) {
    return ins;
  } else {
    return xaAirMkInst(xaAirInstDsts(ins), op0, xaAirInstArgs(ins), null, xaAirInstSrc(ins), null);
  }
}

/** True when any operand in `ops` is `(var nm)`. */
// local
function xaAirOptLIcOpsUseP(ops: unknown, nm: unknown): unknown {
  if ((ops === null)) {
    return null;
  } else if ((al_eq(xaAirVOpTag(head(ops)), sym("var")) && al_equal(xaAirVOpArg1(head(ops)), nm))) {
    return true;
  } else {
    return xaAirOptLIcOpsUseP(tail(ops), nm);
  }
}

/** True when any instruction in `insts[i..n-1]` uses `(var nm)`. */
// local
function xaAirOptLIcVecUsesP(insts: unknown, i: unknown, n: unknown, nm: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else if (al_truthy(xaAirOptLIcOpsUseP(xaAirInstArgs(al_vec_ref(insts, i)), nm))) {
    return true;
  } else {
    return xaAirOptLIcVecUsesP(insts, al_wrap((i + 1n)), n, nm);
  }
}

/** Collect single-dst type bindings from an arm instruction vector into `tm`. */
// local
function xaAirOptLIcArmTypes(insts: unknown, i: unknown, n: unknown, tm: unknown): unknown {
  if ((i >= n)) {
    return tm;
  } else {
    const d0 = head(xaAirInstDsts(al_vec_ref(insts, i)));
    return xaAirOptLIcArmTypes(insts, al_wrap((i + 1n)), n, mapPut(tm, xaAirVDstName(d0), al_str(xaAirVDstType(d0))));
  }
}

/** Resolve type string of `'var` operand `opnd` from `valtbl` or hoisted-arm type map `tm`, else nil. */
// local
function xaAirOptLIcVarTy(opnd: unknown, valtbl: unknown, tm: unknown): unknown {
  if ((!(al_eq(xaAirVOpTag(opnd), sym("var"))))) {
    return null;
  } else {
    const nm = xaAirVOpArg1(opnd);
    const t0 = (tm.get(nm) ?? null);
    if (stringp(t0)) {
      return t0;
    } else {
      const ty = xaAirVOpType(opnd, valtbl);
      if ((ty === null)) {
        return null;
      } else if (stringp(ty)) {
        return ty;
      } else {
        return al_str(ty);
      }
    }
  }
}

/** First fresh SSA name `ic_s_<n>` absent from `valtbl`, `blkidx`, and `used`. */
// local
function xaAirOptLIcFresh(n: unknown, valtbl: unknown, blkidx: unknown, used: unknown): unknown {
  const nm = ("ic_s_" + al_str(n));
  if (((!((valtbl.get(nm) ?? null) === null)) ||
    (!((blkidx.get(nm) ?? null) === null)) ||
    used.has(nm))) {
    return xaAirOptLIcFresh(al_wrap((n + 1n)), valtbl, blkidx, used);
  } else {
    return cons(nm, al_wrap((n + 1n)));
  }
}

/** True when `opnd` is proven `fix` in `valtbl` or `fm` (from `l.fix.word` / integer `h.const`). */
// local
function xaAirOptLIcFixP(opnd: unknown, valtbl: unknown, fm: unknown): unknown {
  return (
    al_eq(xaAirVOpTag(opnd), sym("var"))
      ? (() => {
        const nm = xaAirVOpArg1(opnd);
        return (fm.has(nm) ? true : xaAirVHasFactP(xaAirVValFacts(nm, valtbl), "fix"));
      })()
      : null
  );
}

/** Collect proven-`fix` dst names from pure arm instructions `i..n-1` into `fm`. */
// local
function xaAirOptLIcArmFix(insts: unknown, i: unknown, n: unknown, valtbl: unknown, fm: unknown): unknown {
  if ((i >= n)) {
    return fm;
  } else {
    const ins = al_vec_ref(insts, i);
    const op0 = xaAirInstOp(ins);
    const op = (stringp(op0) ? op0 : al_str(op0));
    const dnm = xaAirVDstName(head(xaAirInstDsts(ins)));
    const args = xaAirInstArgs(ins);
    const isFx = (
      al_equal(op, "l.fix.word")
        ? true
        : al_or(
          (
            al_equal(op, "h.const")
              ? (
                pairp(args)
                  ? (
                    al_eq(xaAirVOpTag(head(args)), sym("imm-i"))
                      ? xaAirLFixnumFits(xaAirVOpArg1(head(args)))
                      : null
                  )
                  : null
              )
              : null
          ),
          () => (
            al_equal(op, "l.select")
              ? (
                pairp(args)
                  ? (
                    pairp(tail(args))
                      ? (
                        pairp(tail(tail(args)))
                          ? (
                            al_truthy(xaAirOptLIcFixP(nth(1n, args), valtbl, fm))
                              ? xaAirOptLIcFixP(nth(2n, args), valtbl, fm)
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
        )
    );
    return xaAirOptLIcArmFix(insts, al_wrap((i + 1n)), n, valtbl, (al_truthy(isFx) ? mapPut(fm, dnm, true) : fm));
  }
}

/**
 * Build select instructions and final arg list for join parameters `jps`, true-args `tas`, false-args `fas`.
 * Returns `(list sel-insts-fwd final-args next-n used1)` or nil if any operand pair is incompatible.
 */
// local
function xaAirOptLIcBuildSels(cOp: unknown, jps: unknown, tas: unknown, fas: unknown, src: unknown, valtbl: unknown, blkidx: unknown, tm: unknown, fm: unknown, n: unknown, used: unknown, sels: unknown, args: unknown): unknown {
  if ((jps === null)) {
    return [reverse(sels), reverse(args), n, used];
  } else if (((tas === null) || (fas === null))) {
    return null;
  } else {
    const ta = head(tas);
    const fa = head(fas);
    const pty = (stringp(head(jps)) ? head(jps) : al_str(xaAirVParamType(head(jps))));
    if (al_equal(ta, fa)) {
      return xaAirOptLIcBuildSels(cOp, tail(jps), tail(tas), tail(fas), src, valtbl, blkidx, tm, fm, n, used, sels, cons(ta, args));
    } else {
      const tt = xaAirOptLIcVarTy(ta, valtbl, tm);
      const ft = xaAirOptLIcVarTy(fa, valtbl, tm);
      if ((stringp(tt) &&
        stringp(ft) &&
        al_equal(tt, pty) &&
        al_equal(ft, pty) &&
        al_truthy(xaAirOptLIcSelTyP(pty)))) {
        const fr = xaAirOptLIcFresh(n, valtbl, blkidx, used);
        const snm = head(fr);
        const fcts = (
          (al_equal(pty, "val") &&
            al_truthy(xaAirOptLIcFixP(ta, valtbl, fm)) &&
            al_truthy(xaAirOptLIcFixP(fa, valtbl, fm)))
            ? ["fix"]
            : null
        );
        const si = xaAirMkInst([[snm, pty]], "l.select", [cOp, ta, fa], fcts, src, null);
        return xaAirOptLIcBuildSels(cOp, tail(jps), tail(tas), tail(fas), src, valtbl, blkidx, tm, (pairp(fcts) ? mapPut(fm, snm, true) : fm), tail(fr), mapPut(used, snm, true), cons(si, sels), cons([sym("var"), snm], args));
      } else {
        return null;
      }
    }
  }
}

/** Append stripped instructions from `vec[i..n-1]` onto reversed accumulator `acc`. */
// local
function xaAirOptLIcPushArm(v: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    return xaAirOptLIcPushArm(v, al_wrap((i + 1n)), n, cons(xaAirOptLIcStripInst(al_vec_ref(v, i)), acc));
  }
}

/** Push list `xs` in order onto reversed accumulator `acc`. */
// local
function xaAirOptLIcPushList(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return acc;
  } else {
    return xaAirOptLIcPushList(tail(xs), cons(head(xs), acc));
  }
}

/** Push vector slice `v[i..n-1]` verbatim onto reversed accumulator `acc`. */
// local
function xaAirOptLIcPushVec(v: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    return xaAirOptLIcPushVec(v, al_wrap((i + 1n)), n, cons(al_vec_ref(v, i), acc));
  }
}

/**
 * Combine `p-insts` with hoisted `t-insts`/`e-insts` and `sel-insts`, placing arms before a trailing `c = l.<cmp>`
 * when neither arm references `c` so backends fuse `cmp` + `cmovcc`/`csel` directly.
 */
// local
function xaAirOptLIcSpliceInsts(pInsts: unknown, cName: unknown, tInsts: unknown, eInsts: unknown, selInsts: unknown): unknown {
  const np = al_len(pInsts);
  const nt = ((tInsts === null) ? 0n : al_len(tInsts));
  const ne = ((eInsts === null) ? 0n : al_len(eInsts));
  const lastI = ((np > 0n) ? al_vec_ref(pInsts, al_wrap((np - 1n))) : null);
  const lDsts = ((lastI === null) ? null : xaAirInstDsts(lastI));
  const lOp = (
    (lastI === null)
      ? ""
      : (() => {
        const o = xaAirInstOp(lastI);
        if (stringp(o)) {
          return o;
        } else {
          return al_str(o);
        }
      })()
  );
  const hoistBeforeCmp = (
    (np > 0n)
      ? (
        pairp(lDsts)
          ? (
            (tail(lDsts) === null)
              ? (
                al_equal(xaAirVDstName(head(lDsts)), cName)
                  ? (
                    al_truthy(xaAirOptLIcCmpOpP(lOp))
                      ? (
                        (al_bool((nt === 0n)) || al_bool((!(al_truthy(xaAirOptLIcVecUsesP(tInsts, 0n, nt, cName)))))) &&
                        (al_bool((ne === 0n)) || al_bool((!(al_truthy(xaAirOptLIcVecUsesP(eInsts, 0n, ne, cName))))))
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
  if (al_truthy(hoistBeforeCmp)) {
    const a0 = xaAirOptLIcPushVec(pInsts, 0n, al_wrap((np - 1n)), null);
    const a1 = ((nt === 0n) ? a0 : xaAirOptLIcPushArm(tInsts, 0n, nt, a0));
    const __th_1 = ((ne === 0n) ? a1 : xaAirOptLIcPushArm(eInsts, 0n, ne, a1));
    const __th_2 = cons(lastI, __th_1);
    const __th_3 = xaAirOptLIcPushList(selInsts, __th_2);
    const __th_4 = reverse(__th_3);
    return xaAirListToVec(__th_4);
  } else {
    const a0 = xaAirOptLIcPushVec(pInsts, 0n, np, null);
    const a1 = ((nt === 0n) ? a0 : xaAirOptLIcPushArm(tInsts, 0n, nt, a0));
    const __th_1 = ((ne === 0n) ? a1 : xaAirOptLIcPushArm(eInsts, 0n, ne, a1));
    const __th_2 = xaAirOptLIcPushList(selInsts, __th_1);
    const __th_3 = reverse(__th_2);
    return xaAirListToVec(__th_3);
  }
}

/** True when block `blk` (id `bid`) is a valid single-predecessor pure-ALU arm (`<= 5` insts, no params/attrs). */
// local
function xaAirOptLIcValidArmP(blk: unknown, bid: unknown, pId: unknown, ic: unknown, dead: unknown, modM: unknown): unknown {
  return (
    (!(bid === pId))
      ? (
        (!(bid === 0n))
          ? (
            (!dead.has(bid))
              ? (
                (!modM.has(bid))
                  ? (
                    al_equal((ic.get(bid) ?? null), 1n)
                      ? (
                        (xaAirBlkParams(blk) === null)
                          ? (
                            al_truthy(xaAirOptLFdPlainBlkP(blk))
                              ? (() => {
                                const ni = al_len(xaAirBlkInsts(blk));
                                return ((ni <= 18n) ? xaAirOptLIcArmOkP(xaAirBlkInsts(blk), 0n, ni) : null);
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
      )
      : null
  );
}

/**
 * If `blk` is a shared (`ic > 1`) plain 0-param block whose sole instruction is `(= (d val) (h.const (i K)))`
 * ending in `(ret d)`, clone that single const instruction with a fresh SSA name; returns `(list insts-vec ret-op next-n used1)` or nil.
 */
// local
function xaAirOptLIcSharedCret(blk: unknown, bid: unknown, pId: unknown, dead: unknown, modM: unknown, valtbl: unknown, blkidx: unknown, n: unknown, used: unknown): unknown {
  if (((bid === pId) ||
    (bid === 0n) ||
    dead.has(bid) ||
    modM.has(bid) ||
    (!(xaAirBlkParams(blk) === null)) ||
    (!al_truthy(xaAirOptLFdPlainBlkP(blk))))) {
    return null;
  } else {
    const rv = xaAirOptLIcRet1(blk);
    const insts = xaAirBlkInsts(blk);
    if (((!(rv === null)) && al_eq(xaAirVOpTag(rv), sym("var")) && (al_len(insts) === 1n))) {
      const ins = al_vec_ref(insts, 0n);
      const dsts = xaAirInstDsts(ins);
      const op0 = xaAirInstOp(ins);
      const op = (stringp(op0) ? op0 : al_str(op0));
      const args = xaAirInstArgs(ins);
      if ((al_equal(op, "h.const") &&
        pairp(dsts) &&
        (tail(dsts) === null) &&
        al_equal(xaAirVDstName(head(dsts)), xaAirVOpArg1(rv)) &&
        pairp(args) &&
        al_eq(head(head(args)), sym("imm-i")))) {
        const fr = xaAirOptLIcFresh(n, valtbl, blkidx, used);
        const fnm = head(fr);
        const nins = xaAirMkInst(
          [[fnm, xaAirVDstType(head(dsts))]],
          xaAirInstOp(ins),
          args,
          xaAirInstFacts(ins),
          xaAirInstSrc(ins),
          xaAirInstAttrs(ins)
        );
        return [xaAirListToVec([nins]), [sym("var"), fnm], tail(fr), mapPut(used, fnm, true)];
      } else {
        return null;
      }
    } else {
      return null;
    }
  }
}

/** Handle 2-ret if-conversion where at least one arm is a shared 1-inst `h.const` ret block (cloned with a fresh SSA name). */
// local
function xaAirOptLIcTryRet2Shared(blk: unknown, b: unknown, bt: unknown, be: unknown, tId: unknown, eId: unknown, tOk: unknown, eOk: unknown, cOp: unknown, cName: unknown, src: unknown, valtbl: unknown, blkidx: unknown, dead: unknown, modM: unknown, n: unknown, used: unknown): unknown {
  const vt0 = (al_truthy(tOk) ? xaAirOptLIcRet1(bt) : null);
  const ve0 = (al_truthy(eOk) ? xaAirOptLIcRet1(be) : null);
  const ct = (
    (!(vt0 === null))
      ? null
      : xaAirOptLIcSharedCret(bt, tId, b, dead, modM, valtbl, blkidx, n, used)
  );
  const n1 = ((ct === null) ? n : nth(2n, ct));
  const u1 = ((ct === null) ? used : nth(3n, ct));
  const ce = (
    (!(ve0 === null))
      ? null
      : xaAirOptLIcSharedCret(be, eId, b, dead, modM, valtbl, blkidx, n1, u1)
  );
  if (((tId === eId) || ((vt0 === null) && (ct === null)) || ((ve0 === null) && (ce === null)))) {
    return null;
  } else {
    const ti = ((ct === null) ? xaAirBlkInsts(bt) : nth(0n, ct));
    const ei = ((ce === null) ? xaAirBlkInsts(be) : nth(0n, ce));
    const vt = ((ct === null) ? vt0 : nth(1n, ct));
    const ve = ((ce === null) ? ve0 : nth(1n, ce));
    const n2 = ((ce === null) ? n1 : nth(2n, ce));
    const u2 = ((ce === null) ? u1 : nth(3n, ce));
    const dids = xaAppendFast(((ct === null) ? [tId] : null), ((ce === null) ? [eId] : null));
    if ((al_wrap((al_len(ti) + al_len(ei))) > 28n)) {
      return null;
    } else {
      const tm1 = xaAirOptLIcArmTypes(ei, 0n, al_len(ei), xaAirOptLIcArmTypes(ti, 0n, al_len(ti), new Map()));
      const fm1 = xaAirOptLIcArmFix(ei, 0n, al_len(ei), valtbl, xaAirOptLIcArmFix(ti, 0n, al_len(ti), valtbl, new Map()));
      const rty = xaAirOptLIcVarTy(vt, valtbl, tm1);
      const sr = (
        stringp(rty)
          ? xaAirOptLIcBuildSels(cOp, [rty], [vt], [ve], src, valtbl, blkidx, tm1, fm1, n2, u2, null, null)
          : null
      );
      if ((sr === null)) {
        return null;
      } else {
        const ninsts = xaAirOptLIcSpliceInsts(xaAirBlkInsts(blk), cName, ti, ei, nth(0n, sr));
        const nterm = xaAirMkTerm("ret", nth(1n, sr), src, null);
        return [
          xaAirMkBlk(
            xaAirBlkId(blk),
            xaAirBlkName(blk),
            xaAirBlkParams(blk),
            ninsts,
            nterm,
            xaAirBlkAttrs(blk)
          ),
          dids,
          nth(2n, sr),
          nth(3n, sr)
        ];
      }
    }
  }
}

/** Single-value `ret` operand of `blk`, or nil. */
// local
function xaAirOptLIcRet1(blk: unknown): unknown {
  const tm = xaAirBlkTerm(blk);
  const op = (
    (tm === null)
      ? ""
      : (() => {
        const o = xaAirTermOp(tm);
        if (stringp(o)) {
          return o;
        } else {
          return al_str(o);
        }
      })()
  );
  const args = ((tm === null) ? null : xaAirTermArgs(tm));
  if ((al_equal(op, "ret") && pairp(args) && (tail(args) === null))) {
    return head(args);
  } else {
    return null;
  }
}

/**
 * Attempt to if-convert block `b` into straight-line `l.select` (diamond to J, triangle to J, or 2-ret diamond).
 * Returns `(list new-blk dead-ids next-n used1)` or nil.
 */
// local
function xaAirOptLIcTryBlk(blk: unknown, b: unknown, blocks: unknown, blkidx: unknown, valtbl: unknown, ic: unknown, dead: unknown, modM: unknown, n: unknown, used: unknown): unknown {
  const tm = xaAirBlkTerm(blk);
  const op = (
    (tm === null)
      ? ""
      : (() => {
        const o = xaAirTermOp(tm);
        if (stringp(o)) {
          return o;
        } else {
          return al_str(o);
        }
      })()
  );
  const targs = (al_equal(op, "br") ? xaAirTermArgs(tm) : null);
  if ((!(pairp(targs) &&
    (xaListLen(targs) === 3n) &&
    al_eq(xaAirVOpTag(nth(0n, targs)), sym("var")) &&
    al_eq(xaAirVOpTag(nth(1n, targs)), sym("blk-ref")) &&
    al_eq(xaAirVOpTag(nth(2n, targs)), sym("blk-ref"))))) {
    return null;
  } else {
    const cOp = nth(0n, targs);
    const cName = xaAirVOpArg1(cOp);
    const tRef = nth(1n, targs);
    const eRef = nth(2n, targs);
    const tId = (blkidx.get(nth(1n, tRef)) ?? null);
    const eId = (blkidx.get(nth(1n, eRef)) ?? null);
    const tEa = nth(2n, tRef);
    const eEa = nth(2n, eRef);
    const src = xaAirTermSrc(tm);
    if (((tId === null) || (eId === null) || (tId === b) || (eId === b))) {
      return null;
    } else {
      const bt = al_vec_ref(blocks, tId);
      const be = al_vec_ref(blocks, eId);
      const tOk = ((tEa === null) ? xaAirOptLIcValidArmP(bt, tId, b, ic, dead, modM) : null);
      const eOk = ((eEa === null) ? xaAirOptLIcValidArmP(be, eId, b, ic, dead, modM) : null);
      const tj = (al_truthy(tOk) ? xaAirOptLFdJump(bt, blkidx) : null);
      const ej = (al_truthy(eOk) ? xaAirOptLFdJump(be, blkidx) : null);
      if ((al_truthy(tOk) &&
        al_truthy(eOk) &&
        (!(tId === eId)) &&
        (!(tj === null)) &&
        (!(ej === null)) &&
        (head(tj) === head(ej)))) {
        const jId = head(tj);
        const bj = al_vec_ref(blocks, jId);
        const jps = xaAirBlkParams(bj);
        const ti = xaAirBlkInsts(bt);
        const ei = xaAirBlkInsts(be);
        if (((!(jId === b)) &&
          (!(jId === 0n)) &&
          (!(jId === tId)) &&
          (!(jId === eId)) &&
          pairp(jps) &&
          (xaListLen(jps) <= 2n) &&
          (al_wrap((al_len(ti) + al_len(ei))) <= 14n))) {
          const tm1 = xaAirOptLIcArmTypes(ei, 0n, al_len(ei), xaAirOptLIcArmTypes(ti, 0n, al_len(ti), new Map()));
          const fm1 = xaAirOptLIcArmFix(ei, 0n, al_len(ei), valtbl, xaAirOptLIcArmFix(ti, 0n, al_len(ti), valtbl, new Map()));
          const sr = xaAirOptLIcBuildSels(cOp, jps, tail(tj), tail(ej), src, valtbl, blkidx, tm1, fm1, n, used, null, null);
          if ((sr === null)) {
            return null;
          } else {
            const ninsts = xaAirOptLIcSpliceInsts(xaAirBlkInsts(blk), cName, ti, ei, nth(0n, sr));
            const nterm = xaAirMkTerm("jump", [[sym("blk-ref"), xaAirBlkName(bj), nth(1n, sr)]], src, null);
            return [
              xaAirMkBlk(
                xaAirBlkId(blk),
                xaAirBlkName(blk),
                xaAirBlkParams(blk),
                ninsts,
                nterm,
                xaAirBlkAttrs(blk)
              ),
              [tId, eId],
              nth(2n, sr),
              nth(3n, sr)
            ];
          }
        } else {
          return null;
        }
      } else if (((tEa === null) &&
        (eEa === null) &&
        (!(tId === eId)) &&
        (!(xaAirOptLIcRet1(bt) === null)) &&
        (!(xaAirOptLIcRet1(be) === null)))) {
        return xaAirOptLIcTryRet2Shared(blk, b, bt, be, tId, eId, tOk, eOk, cOp, cName, src, valtbl, blkidx, dead, modM, n, used);
      } else if ((al_truthy(tOk) && (!(tj === null)) && (head(tj) === eId) && (!(eId === 0n)))) {
        const bj = be;
        const jps = xaAirBlkParams(bj);
        const ti = xaAirBlkInsts(bt);
        if ((pairp(jps) && (xaListLen(jps) <= 2n))) {
          const tm1 = xaAirOptLIcArmTypes(ti, 0n, al_len(ti), new Map());
          const fm1 = xaAirOptLIcArmFix(ti, 0n, al_len(ti), valtbl, new Map());
          const sr = xaAirOptLIcBuildSels(cOp, jps, tail(tj), eEa, src, valtbl, blkidx, tm1, fm1, n, used, null, null);
          if ((sr === null)) {
            return null;
          } else {
            const ninsts = xaAirOptLIcSpliceInsts(xaAirBlkInsts(blk), cName, ti, null, nth(0n, sr));
            const nterm = xaAirMkTerm("jump", [[sym("blk-ref"), xaAirBlkName(bj), nth(1n, sr)]], src, null);
            return [
              xaAirMkBlk(
                xaAirBlkId(blk),
                xaAirBlkName(blk),
                xaAirBlkParams(blk),
                ninsts,
                nterm,
                xaAirBlkAttrs(blk)
              ),
              [tId],
              nth(2n, sr),
              nth(3n, sr)
            ];
          }
        } else {
          return null;
        }
      } else if ((al_truthy(eOk) && (!(ej === null)) && (head(ej) === tId) && (!(tId === 0n)))) {
        const bj = bt;
        const jps = xaAirBlkParams(bj);
        const ei = xaAirBlkInsts(be);
        if ((pairp(jps) && (xaListLen(jps) <= 2n))) {
          const tm1 = xaAirOptLIcArmTypes(ei, 0n, al_len(ei), new Map());
          const fm1 = xaAirOptLIcArmFix(ei, 0n, al_len(ei), valtbl, new Map());
          const sr = xaAirOptLIcBuildSels(cOp, jps, tEa, tail(ej), src, valtbl, blkidx, tm1, fm1, n, used, null, null);
          if ((sr === null)) {
            return null;
          } else {
            const ninsts = xaAirOptLIcSpliceInsts(xaAirBlkInsts(blk), cName, null, ei, nth(0n, sr));
            const nterm = xaAirMkTerm("jump", [[sym("blk-ref"), xaAirBlkName(bj), nth(1n, sr)]], src, null);
            return [
              xaAirMkBlk(
                xaAirBlkId(blk),
                xaAirBlkName(blk),
                xaAirBlkParams(blk),
                ninsts,
                nterm,
                xaAirBlkAttrs(blk)
              ),
              [eId],
              nth(2n, sr),
              nth(3n, sr)
            ];
          }
        } else {
          return null;
        }
      } else if (((tId === eId) && (!(tId === 0n)))) {
        const bj = bt;
        const jps = xaAirBlkParams(bj);
        if ((pairp(jps) && (xaListLen(jps) <= 2n))) {
          const sr = xaAirOptLIcBuildSels(cOp, jps, tEa, eEa, src, valtbl, blkidx, new Map(), new Map(), n, used, null, null);
          if ((sr === null)) {
            return null;
          } else {
            const ninsts = xaAirOptLIcSpliceInsts(xaAirBlkInsts(blk), cName, null, null, nth(0n, sr));
            const nterm = xaAirMkTerm("jump", [[sym("blk-ref"), xaAirBlkName(bj), nth(1n, sr)]], src, null);
            return [
              xaAirMkBlk(
                xaAirBlkId(blk),
                xaAirBlkName(blk),
                xaAirBlkParams(blk),
                ninsts,
                nterm,
                xaAirBlkAttrs(blk)
              ),
              null,
              nth(2n, sr),
              nth(3n, sr)
            ];
          }
        } else {
          return null;
        }
      } else {
        return null;
      }
    }
  }
}

/** Add block IDs in `ids` to map `m`. */
// local
function xaAirOptLIcMarkDead(ids: unknown, m: unknown): unknown {
  if ((ids === null)) {
    return m;
  } else {
    return xaAirOptLIcMarkDead(tail(ids), mapPut(m, head(ids), true));
  }
}

/** Compute incoming edge count map across all blocks `b..nb-1`. */
// local
function xaAirOptLIcIncnts(blocks: unknown, b: unknown, nb: unknown, blkidx: unknown, ic: unknown): unknown {
  if ((b >= nb)) {
    return ic;
  } else {
    const tm = xaAirBlkTerm(al_vec_ref(blocks, b));
    return xaAirOptLIcIncnts(blocks, al_wrap((b + 1n)), nb, blkidx, ((tm === null) ? ic : xaAirOptLFdIncntOps(xaAirTermArgs(tm), blkidx, ic)));
  }
}

/** Scan all blocks for one if-conversion pass: `(list blks-m changed)`. */
// local
function xaAirOptLIcScan(blocks: unknown, b: unknown, nb: unknown, blkidx: unknown, valtbl: unknown, ic: unknown, dead: unknown, modM: unknown, n: unknown, used: unknown, chg: unknown): unknown {
  if ((b >= nb)) {
    return cons(modM, chg);
  } else if (dead.has(b)) {
    return xaAirOptLIcScan(blocks, al_wrap((b + 1n)), nb, blkidx, valtbl, ic, dead, modM, n, used, chg);
  } else {
    const r = xaAirOptLIcTryBlk(al_vec_ref(blocks, b), b, blocks, blkidx, valtbl, ic, dead, modM, n, used);
    if ((r === null)) {
      return xaAirOptLIcScan(blocks, al_wrap((b + 1n)), nb, blkidx, valtbl, ic, dead, modM, n, used, chg);
    } else {
      return xaAirOptLIcScan(blocks, al_wrap((b + 1n)), nb, blkidx, valtbl, ic, xaAirOptLIcMarkDead(nth(1n, r), dead), mapPut(modM, b, nth(0n, r)), nth(2n, r), nth(3n, r), true);
    }
  }
}

/**
 * One bounded fixpoint iteration of pure-ALU diamond/triangle/2-ret if-conversion on `fn`.
 * True when any block in `blocks[b..nb-1]` contains an `h.case` body-edge instruction.
 */
// local
function xaAirOptLIcInstsHcaseP(insts: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else if (al_truthy((() => {
    const o = xaAirInstOp(al_vec_ref(insts, i));
    return al_equal((stringp(o) ? o : al_str(o)), "h.case");
  })())) {
    return true;
  } else {
    return xaAirOptLIcInstsHcaseP(insts, al_wrap((i + 1n)), n);
  }
}

// local
function xaAirOptLIcHasHcaseP(blocks: unknown, b: unknown, nb: unknown): unknown {
  if ((b >= nb)) {
    return null;
  } else {
    const insts = xaAirBlkInsts(al_vec_ref(blocks, b));
    if (al_truthy(xaAirOptLIcInstsHcaseP(insts, 0n, al_len(insts)))) {
      return true;
    } else {
      return xaAirOptLIcHasHcaseP(blocks, al_wrap((b + 1n)), nb);
    }
  }
}

// local
function xaAirOptLIfconvIter(fn: unknown, left: unknown): unknown {
  const blocks = xaAirFnBlocks(fn);
  const nb = al_len(blocks);
  if (((left <= 0n) ||
    (nb < 3n) ||
    al_truthy(xaAirOptHasHandlerP(blocks, 0n, nb)) ||
    al_truthy(xaAirOptLIcHasHcaseP(blocks, 0n, nb)))) {
    return fn;
  } else {
    const blkidx = xaAirFnBlkidx(fn);
    const valtbl = xaAirFnValtbl(fn);
    const ic = xaAirOptLIcIncnts(blocks, 0n, nb, blkidx, new Map());
    const r = xaAirOptLIcScan(blocks, 0n, nb, blkidx, valtbl, ic, new Map(), new Map(), 0n, new Map(), null);
    if ((tail(r) === null)) {
      return fn;
    } else {
      const nblks = xaAirOptLFdRebuild(blocks, 0n, nb, head(r), null);
      const fn1 = xaAirOptLFnCore(xaAirOptPruneUnreachable(xaAirOptRebuildFnBi(fn, nblks, blkidx)));
      return xaAirOptLIfconvIter(fn1, al_wrap((left - 1n)));
    }
  }
}

/** Public AIR-L pass: convert small pure-ALU diamonds, triangles, and 2-ret diamonds into branchless `l.select`. */
export function xaAirOptLIfconvFn(fn: unknown): unknown {
  if ((!(al_truthy(xaAirVHasAttrP(xaAirFnAttrs(fn), "loop-opt"))))) {
    return fn;
  } else {
    return xaAirOptLIfconvIter(fn, 6n);
  }
}

/** Self-test Cycle 3 AIR-L straight-line/loop-splice guards: forged `(fix)` param facts and immediate-return identity calls stay sound. */
export function xaAirOptLC3Selftest(): unknown {
  const s1 = ("(air-module c3_sl_fix\n" + "  (func h_fix ((x val (fix))) -> (val) (attrs loop-opt)\n" + "    (block e ((x val (fix))) (= (b i64) (l.val.bits x)) (= (r val) (l.fix.word b) (attr tag0 t)) (ret r)))\n" + "  (func id_i ((x i64)) -> (i64) (attrs loop-opt)\n" + "    (block e ((x i64)) (ret x)))\n" + "  (func lp_fix ((x val (fix)) (n i64)) -> (val) (attrs (effects div) loop-opt)\n" + "    (block e ((x val (fix)) (n i64)) (jump (h x n)))\n" + "    (block h ((px val (fix)) (pn i64)) (attrs loop-header) (= (c b1) (l.le pn (i 0))) (br c d s))\n" + "    (block s () (= (nn i64) (l.sub pn (i 1))) (jump (h px nn)))\n" + "    (block d () (ret px)))\n" + "  (func caller ((v val) (c b1) (y i64) (n i64)) -> (val) (attrs (effects trap div) loop-opt)\n" + "    (block e ((v val) (c b1) (y i64) (n i64))\n" + "      (= (a val) (call (sym h_fix) v))\n" + "      (= (k i64) (call (sym id_i) (i 42)))\n" + "      (= (z i64) (l.select c k y))\n" + "      (= (b val) (call (sym lp_fix) a z))\n" + "      (ret b))))\n");
  const p1 = xaAirParseStr(s1);
  const fns1 = (al_truthy(xaAirErrP(p1)) ? null : xaAirOptLInlineStraightMod(xaAirModFuncs(tail(p1))));
  const fc = ((fns1 === null) ? null : xaAirOptStFindFnLoop(fns1, "caller"));
  const vr = ((fns1 === null) ? null : xaAirVerifyMod(xaAirMkMod("c3_sl_fix", null, fns1, null)));
  const ok = (
    al_bool((!(fc === null))) &&
    (
      al_bool((!(vr === null))) &&
      (
        al_bool((!(head(vr) === null))) &&
        (
          al_bool((xaAirOptStCountCallee(fc, "h_fix") === 1n)) &&
          (
            al_bool((xaAirOptStCountCallee(fc, "id_i") === 1n)) &&
            al_bool((xaAirOptStCountCallee(fc, "lp_fix") === 1n))
          )
        )
      )
    )
  );
  return xaAirOptLicmStFails([xaAirOptLicmStCheck(ok, "c3-sl-fix-imm-loop-guards")], null);
}

