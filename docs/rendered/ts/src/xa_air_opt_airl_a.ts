// [Alien pure view (ts) | 150 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
function mapPut(m: any, k: any, v: any): any { const out = new Map(m); out.set(k, v); return out; }
function mapDel(m: any, k: any): any { const out = new Map(m); out.delete(k); return out; }
function cons<A, B>(a: A, b: B): [A, B] { return [a, b]; }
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
function al_at(v: any, i: any): any { // at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
  if (v === null) return null;
  const b = typeof v === "string" ? al_bytes(v) : v; // strings are byte strings (UTF-8)
  const k = i < 0 ? b.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= b.length) throw new Error("Index out of bounds");
  return (b instanceof Uint8Array || b instanceof Int32Array) ? BigInt(b[k]) : b[k]; // integer-typed arrays hold Numbers: widen to BigInt
}
function al_len(v: any): any { // len: strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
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
function al_mod(a: any, b: any): any { // integer floored modulo: result has the sign of b
  if (typeof a !== "bigint" || typeof b !== "bigint") throw new TypeError("mod expects integer operands");
  if (b === 0n) throw new Error("division by zero");
  const m = a % b;
  return (m !== 0n && (m < 0n) !== (b < 0n)) ? m + b : m;
}
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/**
 * Tag-0 & constant-i64 helpers
 * Checks whether an i64 operand is provably a multiple of 8 (low 3 tag bits == 0) for tag0/mask optimizations.
 */
export function xaAirOptLOpTag0P(opnd: unknown, tag0M: unknown): unknown {
  if ((!pairp(opnd))) {
    return null;
  } else {
    const tag = head(opnd);
    if (al_eq(tag, sym("imm-i"))) {
      return al_bool((al_mod(nth(1n, opnd), 8n) === 0n));
    } else if (al_eq(tag, sym("var"))) {
      return al_bool(tag0M.has(nth(1n, opnd)));
    } else {
      return null;
    }
  }
}

/** Tail-recursive helper searching for an unsigned 64-bit power-of-two exponent in 1..63, or -1. */
export function xaAirOptU64Pow2ExpLoop(n: unknown, p: unknown, k: unknown): unknown {
  if ((k > 63n)) {
    return -1n;
  } else if ((n === p)) {
    return k;
  } else if ((n < p)) {
    return -1n;
  } else {
    return xaAirOptU64Pow2ExpLoop(n, (p * 2n), al_wrap((k + 1n)));
  }
}

/** Returns the base-2 exponent for powers of two in 2..2^63, or -1; used by constant div/rem strength reduction. */
export function xaAirOptU64Pow2Exp(n: unknown): unknown {
  if (((!numberp(n)) || f64p(n) || (n < 2n))) {
    return -1n;
  } else {
    return xaAirOptU64Pow2ExpLoop(n, 2n, 1n);
  }
}

/** Computes (ceil(log2(d)) . 2^ceil(log2(d))) for Granlund-Montgomery unsigned division magic synthesis. */
export function xaAirOptCeilLog2Pair(d: unknown, p: unknown, k: unknown): unknown {
  if ((d < p)) {
    return cons(k, p);
  } else {
    return xaAirOptCeilLog2Pair(d, (p * 2n), al_wrap((k + 1n)));
  }
}

/** Reinterprets a signed 64-bit integer as its unsigned [0, 2^64-1] value for udiv/urem constant folding. */
export function xaAirOptU64Wrap(n: unknown): unknown {
  if ((n < 0n)) {
    return (n + 18446744073709551616n);
  } else {
    return n;
  }
}

/** Wraps an unsigned 64-bit value [0, 2^64-1] back into signed two's-complement 64-bit range. */
export function xaAirOptI64Wrap(n: unknown): unknown {
  if ((n >= 9223372036854775808n)) {
    return (n - 18446744073709551616n);
  } else {
    return n;
  }
}

/** Allocates a fresh suffixed SSA or block name that does not collide with existing keys in valtbl. */
export function xaAirOptFreshVar(pfx: unknown, id: unknown, valtbl: unknown): unknown {
  const cand = (pfx + numberToString(id));
  if (((!(valtbl === null)) && valtbl.has(cand))) {
    return xaAirOptFreshVar(pfx, al_wrap((id + 1n)), valtbl);
  } else {
    return cons(cand, al_wrap((id + 1n)));
  }
}

/** Classifies an AIR-L val operand as statically 'k-nil or 'k-non-nil to detect boolean l.select patterns. */
export function xaAirOptValKind(opnd: unknown, defM: unknown): unknown {
  if ((!pairp(opnd))) {
    return null;
  } else {
    const tag = head(opnd);
    if (al_eq(tag, sym("imm-nil"))) {
      return sym("k-nil");
    } else if ((al_eq(tag, sym("imm-t")) ||
      al_eq(tag, sym("imm-sym")) ||
      al_eq(tag, sym("imm-i")) ||
      al_eq(tag, sym("imm-f")) ||
      al_eq(tag, sym("imm-str")) ||
      al_eq(tag, sym("imm-data")))) {
      return sym("k-non-nil");
    } else if (al_eq(tag, sym("var"))) {
      const d = (defM.get(nth(1n, opnd)) ?? null);
      if ((d === null)) {
        return null;
      } else if (al_eq(head(d), sym("const-nil"))) {
        return sym("k-nil");
      } else if ((al_eq(head(d), sym("const-fix")) ||
        al_eq(head(d), sym("const-non-nil")) ||
        al_eq(head(d), sym("fix-word")))) {
        return sym("k-non-nil");
      } else {
        return null;
      }
    } else {
      return null;
    }
  }
}

/** Matches (l.eq v 7) or (l.ne v 7) (either argument order) representing a runtime nil-tag test. */
export function xaAirOptMatchEq7Var(opstr: unknown, args: unknown): unknown {
  if (((al_equal(opstr, "l.eq") || al_equal(opstr, "l.ne")) &&
    pairp(args) &&
    pairp(tail(args)) &&
    (tail(tail(args)) === null))) {
    const a0 = nth(0n, args);
    const a1 = nth(1n, args);
    if ((al_eq(xaAirVOpTag(a0), sym("var")) &&
      al_eq(xaAirVOpTag(a1), sym("imm-i")) &&
      (xaAirVOpArg1(a1) === 7n))) {
      return xaAirVOpArg1(a0);
    } else if ((al_eq(xaAirVOpTag(a1), sym("var")) &&
      al_eq(xaAirVOpTag(a0), sym("imm-i")) &&
      (xaAirVOpArg1(a0) === 7n))) {
      return xaAirVOpArg1(a1);
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Resolves an AIR-L i64 operand to a known integer constant from 'imm-i or the propagated ci64-m map. */
export function xaAirOptLOpConstI64(opnd: unknown, ci64M: unknown): unknown {
  if ((!pairp(opnd))) {
    return null;
  } else {
    const tag = head(opnd);
    if (al_eq(tag, sym("imm-i"))) {
      return cons(true, nth(1n, opnd));
    } else if (al_eq(tag, sym("var"))) {
      return xaSbGet(nth(1n, opnd), ci64M);
    } else {
      return null;
    }
  }
}

/** Constant-folds AIR-L binary i64 arithmetic/bitwise/shift ops (61-bit fast path + full 64-bit bitwise/shift). */
export function xaAirOptLEvalBin(opstr: unknown, a: unknown, b: unknown): unknown {
  if ((!(al_truthy(xaAirLFixnumFits(a)) && al_truthy(xaAirLFixnumFits(b))))) {
    return xaAirOptLEvalBin64(opstr, a, b);
  } else if (al_equal(opstr, "l.add")) {
    const r = (a + b);
    if (al_truthy(xaAirLFixnumFits(r))) {
      return cons(true, r);
    } else {
      return null;
    }
  } else if (al_equal(opstr, "l.sub")) {
    const r = (a - b);
    if (al_truthy(xaAirLFixnumFits(r))) {
      return cons(true, r);
    } else {
      return null;
    }
  } else if (al_equal(opstr, "l.mul")) {
    const r = (a * b);
    if (al_truthy(xaAirLFixnumFits(r))) {
      return cons(true, r);
    } else {
      return null;
    }
  } else if (al_equal(opstr, "l.and")) {
    return cons(true, (a & b));
  } else if (al_equal(opstr, "l.or")) {
    return cons(true, (a | b));
  } else if (al_equal(opstr, "l.xor")) {
    return cons(true, (a ^ b));
  } else if (al_equal(opstr, "l.sar")) {
    return cons(true, (a >> ((b & 63n) & 63n)));
  } else if (al_equal(opstr, "l.shr")) {
    if ((a >= 0n)) {
      return cons(true, (a >> ((b & 63n) & 63n)));
    } else {
      return xaAirOptLEvalBin64(opstr, a, b);
    }
  } else if (al_equal(opstr, "l.shl")) {
    const s = (b & 63n);
    if ((s === 0n)) {
      return cons(true, a);
    } else if ((a === 0n)) {
      return cons(true, 0n);
    } else if ((s > 60n)) {
      return xaAirOptLEvalBin64(opstr, a, b);
    } else {
      const r = (a * xaAirOptPow2Val(s, 1n));
      if (al_truthy(xaAirLFixnumFits(r))) {
        return cons(true, r);
      } else {
        return xaAirOptLEvalBin64(opstr, a, b);
      }
    }
  } else {
    return null;
  }
}

/** Constant-folds signed and unsigned AIR-L integer comparisons (l.eq..l.uge) on two integer constants. */
export function xaAirOptLEvalCmp(opstr: unknown, a: unknown, b: unknown): unknown {
  if (al_equal(opstr, "l.eq")) {
    return cons(true, al_bool((a === b)));
  } else if (al_equal(opstr, "l.ne")) {
    return cons(true, al_bool((!(a === b))));
  } else if (al_equal(opstr, "l.lt")) {
    return cons(true, al_bool((a < b)));
  } else if (al_equal(opstr, "l.le")) {
    return cons(true, al_bool((a <= b)));
  } else if (al_equal(opstr, "l.gt")) {
    return cons(true, al_bool((a > b)));
  } else if (al_equal(opstr, "l.ge")) {
    return cons(true, al_bool((a >= b)));
  } else if (al_equal(opstr, "l.ult")) {
    return cons(true, xaAirOptU64Lt(a, b));
  } else if (al_equal(opstr, "l.ule")) {
    return cons(true, ((a === b) ? true : xaAirOptU64Lt(a, b)));
  } else if (al_equal(opstr, "l.ugt")) {
    return cons(true, xaAirOptU64Lt(b, a));
  } else if (al_equal(opstr, "l.uge")) {
    return cons(true, ((a === b) ? true : xaAirOptU64Lt(b, a)));
  } else {
    return null;
  }
}

/** Returns the static boolean truth value for reflexive integer comparisons (x op x). */
export function xaAirOptLSameCmpTruth(opstr: unknown): unknown {
  if ((al_equal(opstr, "l.eq") ||
    al_equal(opstr, "l.le") ||
    al_equal(opstr, "l.ge") ||
    al_equal(opstr, "l.ule") ||
    al_equal(opstr, "l.uge"))) {
    return cons(true, true);
  } else if ((al_equal(opstr, "l.ne") ||
    al_equal(opstr, "l.lt") ||
    al_equal(opstr, "l.gt") ||
    al_equal(opstr, "l.ult") ||
    al_equal(opstr, "l.ugt"))) {
    return cons(true, null);
  } else {
    return null;
  }
}

/** Materializes a folded AIR-L b1 constant as (l.eq 0 0) for true or (l.eq 0 1) for false. */
export function xaAirOptLB1FoldInst(dsts: unknown, src: unknown, attrs: unknown, truthP: unknown): unknown {
  const rhs = (
    al_truthy(truthP)
      ? [[sym("imm-i"), 0n], [sym("imm-i"), 0n]]
      : [[sym("imm-i"), 0n], [sym("imm-i"), 1n]]
  );
  return xaAirMkInst(dsts, "l.eq", rhs, null, src, attrs);
}

/** Recognizes values that have a fixnum fact or are made by l.fix.word, which masks off the tag bits. */
export function xaAirOptLValHasFixP(opnd: unknown, valtbl: unknown, blocks: unknown): unknown {
  if ((!(al_eq(xaAirVOpTag(opnd), sym("var"))))) {
    return null;
  } else {
    const vn = xaAirVOpArg1(opnd);
    const ent = xaAirVValEntry(vn, valtbl);
    if ((ent === null)) {
      return null;
    } else if (al_truthy(xaAirVHasFactP(nth(2n, ent), "fix"))) {
      return true;
    } else {
      const op0 = nth(5n, ent);
      const op = (stringp(op0) ? op0 : al_str(op0));
      return (
        al_equal(op, "l.fix.word")
          ? true
          : (
            (al_equal(op, "h.refine") || al_equal(op, "h.check"))
              ? xaAirVChainHasFactLoop(vn, "fix", valtbl, blocks, new Map(), 0n)
              : null
          )
      );
    }
  }
}

/** Predicate matching the AIR-L binary i64 arithmetic, bitwise, and shift opcodes handled by strength reduction. */
export function xaAirOptLBinOpP(opstr: unknown): unknown {
  if (((al_len(opstr) < 3n) || (!(al_at(opstr, 0n) === 108n)))) {
    return null;
  } else {
    const c2 = al_at(opstr, 2n);
    if ((c2 === 97n)) {
      return (al_equal(opstr, "l.add") || al_equal(opstr, "l.and"));
    } else if ((c2 === 109n)) {
      return al_equal(opstr, "l.mul");
    } else if ((c2 === 111n)) {
      return al_equal(opstr, "l.or");
    } else if ((c2 === 115n)) {
      return (
        al_equal(opstr, "l.sub") ||
        (al_equal(opstr, "l.shl") || (al_equal(opstr, "l.sar") || al_equal(opstr, "l.shr")))
      );
    } else if ((c2 === 120n)) {
      return al_equal(opstr, "l.xor");
    } else {
      return null;
    }
  }
}

/** Predicate matching the ten signed and unsigned AIR-L integer comparison opcodes. */
export function xaAirOptLCmpOpP(opstr: unknown): unknown {
  if (((al_len(opstr) < 3n) || (!(al_at(opstr, 0n) === 108n)))) {
    return null;
  } else {
    const c2 = al_at(opstr, 2n);
    if ((c2 === 101n)) {
      return al_equal(opstr, "l.eq");
    } else if ((c2 === 103n)) {
      return (al_equal(opstr, "l.gt") || al_equal(opstr, "l.ge"));
    } else if ((c2 === 108n)) {
      return (al_equal(opstr, "l.lt") || al_equal(opstr, "l.le"));
    } else if ((c2 === 110n)) {
      return al_equal(opstr, "l.ne");
    } else if ((c2 === 117n)) {
      return (
        al_equal(opstr, "l.ult") ||
        (al_equal(opstr, "l.ule") || (al_equal(opstr, "l.ugt") || al_equal(opstr, "l.uge")))
      );
    } else {
      return null;
    }
  }
}

/** Identify comparison results that the native backends already materialize as full-width 0 or 1. */
export function xaAirOptLCmpResultP(op: unknown, valtbl: unknown): unknown {
  return (
    al_eq(xaAirVOpTag(op), sym("var"))
      ? (() => {
        const defOp = al_str(nth(5n, xaAirVValEntry(xaAirVOpArg1(op), valtbl)));
        return al_or(xaAirOptLCmpOpP(defOp), () => al_equal(defOp, "l.fcmp"));
      })()
      : null
  );
}

/**
 * Bypass an SSA count mask at the shift use. AIR reduces every shift count modulo 64,
 * including shifts of narrow integers. Normal DCE handles an otherwise unused mask.
 */
export function xaAirOptLUnmaskShiftCount(op: unknown, valtbl: unknown, blocks: unknown): unknown {
  if ((!(al_eq(xaAirVOpTag(op), sym("var"))))) {
    return op;
  } else {
    const ent = xaAirVValEntry(xaAirVOpArg1(op), valtbl);
    if ((!(al_equal(al_str(nth(5n, ent)), "l.and")))) {
      return op;
    } else {
      const blk = xaAirVBlkAt(blocks, nth(3n, ent));
      const ins = xaAirVInstAt(xaAirBlkInsts(blk), nth(4n, ent));
      const args = xaAirInstArgs(ins);
      const a = nth(0n, args);
      const b = nth(1n, args);
      if (al_equal(a, [sym("imm-i"), 63n])) {
        return b;
      } else if (al_equal(b, [sym("imm-i"), 63n])) {
        return a;
      } else {
        return op;
      }
    }
  }
}

/** Remove a nearby block from the remaining layout, rebuilding only the short prefix scanned. */
export function xaAirOptRemoveNearbyBlock(ord: unknown, bid: unknown, budget: unknown, prefix: unknown): unknown {
  if (((ord === null) || (budget === 0n))) {
    return null;
  } else if ((head(ord) === bid)) {
    return cons(true, xaRevPrepend(prefix, tail(ord)));
  } else {
    return xaAirOptRemoveNearbyBlock(tail(ord), bid, al_wrap((budget - 1n)), cons(head(ord), prefix));
  }
}

/**
 * Recognize a hot single-block loop whose body can fall through to the condition.
 * Leave the exit immediately after the condition so the only loop branch is the backedge.
 */
export function xaAirOptLoopLayoutBody(head_2: unknown, ord: unknown, blks: unknown, bmap: unknown): unknown {
  const term = xaAirBlkTerm(head_2);
  const args = xaAirTermArgs(term);
  const take = nth(1n, args);
  if ((al_equal(al_str(xaAirTermOp(term)), "br") && (xaAirVOpArg2(take) === null))) {
    const bodyId = (bmap.get(xaAirVOpArg1(take)) ?? null);
    const exitId = (bmap.get(xaAirVOpArg1(nth(2n, args))) ?? null);
    const rest = (
      ((bodyId === null) || (bodyId === 0n))
        ? null
        : xaAirOptRemoveNearbyBlock(ord, bodyId, 8n, null)
    );
    if ((pairp(tail(rest)) && al_equal(head(tail(rest)), exitId))) {
      const body = xaAirVBlkAt(blks, bodyId);
      const attrs = xaAirBlkAttrs(body);
      const back = xaAirBlkTerm(body);
      if (((xaAirBlkParams(body) === null) &&
        (!(al_truthy(xaAirVHasAttrP(attrs, "cold")))) &&
        (!(al_truthy(xaAirVHasAttrP(attrs, "handler")))) &&
        (!(al_truthy(xaAirVHasAttrP(attrs, "loop-header")))) &&
        al_equal(al_str(xaAirTermOp(back)), "jump") &&
        al_equal(xaAirVOpArg1(head(xaAirTermArgs(back))), xaAirBlkName(head_2)))) {
        return cons(bodyId, tail(rest));
      } else {
        return null;
      }
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/**
 * Rotate native block layout while leaving every CFG edge and its copies in place.
 * Record new loop-body alignment in the returned map for the x86-64 emitter.
 */
export function xaAirOptLoopLayout(ord: unknown, blks: unknown, bmap: unknown, acc: unknown, alignM: unknown): unknown {
  if ((ord === null)) {
    return cons(reverse(acc), alignM);
  } else {
    const bid = head(ord);
    const blk = xaAirVBlkAt(blks, bid);
    const attrs = xaAirBlkAttrs(blk);
    const rot = (
      ((bid > 0n) &&
        pairp(attrs) &&
        al_truthy(xaAirVHasAttrP(attrs, "loop-header")) &&
        (!(al_truthy(xaAirVHasAttrP(attrs, "cold")))) &&
        (!(al_truthy(xaAirVHasAttrP(attrs, "handler")))))
        ? xaAirOptLoopLayoutBody(blk, tail(ord), blks, bmap)
        : null
    );
    if ((rot === null)) {
      return xaAirOptLoopLayout(tail(ord), blks, bmap, cons(bid, acc), alignM);
    } else {
      const m = ((alignM === null) ? new Map() : alignM);
      return xaAirOptLoopLayout(tail(rot), blks, bmap, cons(bid, cons(head(rot), acc)), mapPut(mapPut(m, bid, sym("head")), head(rot), sym("body")));
    }
  }
}

/** Checks whether a single fact ("fix" or fixnum-bounded range) proves an i64 value fits in signed 61 bits. */
export function xaAirOptLFactFit61P(f: unknown): unknown {
  if (al_equal(f, "fix")) {
    return true;
  } else if ((pairp(f) && al_equal(head(f), "range") && pairp(tail(f)) && pairp(tail(tail(f))))) {
    return (al_truthy(xaAirLFixnumFits(nth(1n, f))) ? xaAirLFixnumFits(nth(2n, f)) : null);
  } else {
    return null;
  }
}

/** Checks whether any fact in a list proves an i64 value fits in signed 61 bits. */
export function xaAirOptLFactsFit61P(flist: unknown): unknown {
  if ((flist === null)) {
    return null;
  } else if (al_truthy(xaAirOptLFactFit61P(head(flist)))) {
    return true;
  } else {
    return xaAirOptLFactsFit61P(tail(flist));
  }
}

/** Tests whether an i64 operand is provably signed 61-bit so (l.sar (l.shl x 3) 3) can safely fold to x. */
export function xaAirOptLOpFit61P(opnd: unknown, fit61M: unknown, valtbl: unknown): unknown {
  if ((!pairp(opnd))) {
    return null;
  } else {
    const tag = head(opnd);
    if (al_eq(tag, sym("imm-i"))) {
      return xaAirLFixnumFits(nth(1n, opnd));
    } else if (al_eq(tag, sym("var"))) {
      const vn = nth(1n, opnd);
      return (fit61M.has(vn) ? true : xaAirOptLFactsFit61P(xaAirVValFacts(vn, valtbl)));
    } else {
      return null;
    }
  }
}

/** Identifies instructions that may mutate heap memory or trigger GC/calls, invalidating intra-block f64 forwarding. */
export function xaAirOptLSrKillsMemP(ins: unknown): unknown {
  const op = xaAirInstOp(ins);
  const opstr = al_str(op);
  const info = xaAirOpInfo(op);
  if ((info === null)) {
    return true;
  } else {
    const eff = xaAirOptInstEffWithInfo(ins, info);
    return al_or(
      xaAirVAnyCallOpP(opstr),
      () => (
        al_equal(opstr, "h.mv.call") ||
        (
          al_equal(opstr, "l.alloc.fill") ||
          (
            al_equal(opstr, "l.store") ||
            (
              al_equal(opstr, "l.storex") ||
              (
                al_equal(opstr, "l.store.wb") ||
                (
                  al_equal(opstr, "l.store.rel") ||
                  (
                    al_equal(opstr, "l.store.sc") ||
                    (
                      al_equal(opstr, "l.memcpy") ||
                      (
                        al_equal(opstr, "l.memset") ||
                        (
                          al_equal(opstr, "l.tc.store") ||
                          (
                            al_equal(opstr, "v.store") ||
                            (
                              al_equal(opstr, "l.cas") ||
                              (
                                al_equal(opstr, "l.xchg") ||
                                (
                                  al_equal(opstr, "l.xadd") ||
                                  (
                                    al_equal(opstr, "l.sys") ||
                                    (
                                      al_equal(opstr, "h.arena.enter") ||
                                      (
                                        al_equal(opstr, "h.arena.exit") ||
                                        (
                                          al_equal(opstr, "h.catch.enter") ||
                                          (
                                            al_equal(opstr, "h.catch.exit") ||
                                            (al_bool((!(al_equal(opstr, "l.alloc")))) && al_bool((!((eff & 130n) === 0n))))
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
}

/** Matches (l.val.bits (l.tag p k)) via def-m and returns tag k so (l.and ... 7) folds to a constant. */
export function xaAirOptLMatchTagValbits(xOp: unknown, defM: unknown): unknown {
  if ((!(al_eq(xaAirVOpTag(xOp), sym("var"))))) {
    return null;
  } else {
    const dx = (defM.get(xaAirVOpArg1(xOp)) ?? null);
    if (((!(dx === null)) &&
      al_eq(head(dx), sym("val-bits")) &&
      al_eq(xaAirVOpTag(nth(1n, dx)), sym("var")))) {
      const dv = (defM.get(xaAirVOpArg1(nth(1n, dx))) ?? null);
      if (((!(dv === null)) && al_eq(head(dv), sym("tag")))) {
        return cons(true, nth(2n, dv));
      } else {
        return null;
      }
    } else {
      return null;
    }
  }
}

/** Matches chained wrapping i64 l.add/l.sub with constants via def-m, returning (base-op combined-imm) when signed 32-bit. */
export function xaAirOptLMatchAddImm(opstr: unknown, a0: unknown, a1: unknown, ca: unknown, cb: unknown, defM: unknown): unknown {
  if (((al_equal(opstr, "l.add") || al_equal(opstr, "l.sub")) &&
    al_eq(xaAirVOpTag(a0), sym("var")) &&
    (!(cb === null)) &&
    numberp(tail(cb)) &&
    (!f64p(tail(cb))))) {
    const da = (defM.get(xaAirVOpArg1(a0)) ?? null);
    if (((!(da === null)) && al_eq(head(da), sym("add-imm")))) {
      const d1 = nth(2n, da);
      const k2 = tail(cb);
      const comb = (al_equal(opstr, "l.add") ? (d1 + k2) : (d1 - k2));
      if (((comb >= -2147483648n) && (comb <= 2147483647n))) {
        return [nth(1n, da), comb];
      } else {
        return null;
      }
    } else {
      return null;
    }
  } else if ((al_equal(opstr, "l.add") &&
    al_eq(xaAirVOpTag(a1), sym("var")) &&
    (!(ca === null)) &&
    numberp(tail(ca)) &&
    (!f64p(tail(ca))))) {
    const db = (defM.get(xaAirVOpArg1(a1)) ?? null);
    if (((!(db === null)) && al_eq(head(db), sym("add-imm")))) {
      const comb = (nth(2n, db) + tail(ca));
      if (((comb >= -2147483648n) && (comb <= 2147483647n))) {
        return [nth(1n, db), comb];
      } else {
        return null;
      }
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Matches an f64 l.load against a tracked f64 store to a fresh l.alloc (directly or via l.tag) for box forwarding. */
export function xaAirOptLMatchF64Load(args: unknown, valtbl: unknown, defM: unknown, fstoreM: unknown): unknown {
  const mops = xaAirVMemOperands(args);
  const mty = nth(0n, mops);
  const baseOp = nth(1n, mops);
  const offOp = nth(2n, mops);
  if ((((mty === null) || al_equal(al_str(mty), "f64")) &&
    al_eq(xaAirVOpTag(baseOp), sym("var")) &&
    al_eq(xaAirVOpTag(offOp), sym("imm-i")))) {
    const bname = xaAirVOpArg1(baseOp);
    const loff = xaAirVOpArg1(offOp);
    const dh = (fstoreM.get(bname) ?? null);
    if (((!(dh === null)) && (loff === head(dh)))) {
      return tail(dh);
    } else {
      const dv = (defM.get(bname) ?? null);
      if (((!(dv === null)) && al_eq(head(dv), sym("tag")) && al_eq(xaAirVOpTag(nth(1n, dv)), sym("var")))) {
        const th = (fstoreM.get(xaAirVOpArg1(nth(1n, dv))) ?? null);
        if (((!(th === null)) && ((loff + nth(2n, dv)) === head(th)))) {
          return tail(th);
        } else {
          return null;
        }
      } else {
        return null;
      }
    }
  } else {
    return null;
  }
}

/** Tracks a single-entry f64 store to a freshly allocated l.alloc base at a constant offset for load forwarding. */
export function xaAirOptLUpdateFstore(args: unknown, valtbl: unknown, allocM: unknown): unknown {
  if ((allocM === null)) {
    return null;
  } else {
    const mops = xaAirVMemOperands(args);
    const mty = nth(0n, mops);
    const baseOp = nth(1n, mops);
    const offOp = nth(2n, mops);
    const valOp = nth(3n, mops);
    if ((((mty === null) || al_equal(al_str(mty), "f64")) &&
      (!(valOp === null)) &&
      al_equal(al_str(xaAirVOpType(valOp, valtbl)), "f64") &&
      al_eq(xaAirVOpTag(baseOp), sym("var")) &&
      al_eq(xaAirVOpTag(offOp), sym("imm-i")) &&
      allocM.has(xaAirVOpArg1(baseOp)))) {
      return mapPut(new Map(), xaAirVOpArg1(baseOp), cons(xaAirVOpArg1(offOp), valOp));
    } else {
      return null;
    }
  }
}

/** Records a type-safe copy/immediate replacement in subst and propagates tag0, ci64, def, and fit61 metadata. */
export function xaAirOptLCopyToOp(d0: unknown, repOp: unknown, d0ty: unknown, valtbl: unknown, tag0M: unknown, ci64M: unknown, defM: unknown, fit61M: unknown, subst: unknown): unknown {
  const isVar = al_eq(xaAirVOpTag(repOp), sym("var"));
  const sameTy = (al_truthy(isVar) ? al_equal(al_str(xaAirVOpType(repOp, valtbl)), d0ty) : null);
  const isI64Imm = (al_equal(d0ty, "i64") && al_eq(xaAirVOpTag(repOp), sym("imm-i")));
  const isF64Imm = (al_equal(d0ty, "f64") && al_eq(xaAirVOpTag(repOp), sym("imm-f")));
  const canSubst = (al_truthy(sameTy) ? sameTy : (al_truthy(isI64Imm) ? isI64Imm : isF64Imm));
  const nsubst = (al_truthy(canSubst) ? mapPut(subst, d0, repOp) : subst);
  const ntag0 = (
    (al_equal(d0ty, "i64") && al_truthy(xaAirOptLOpTag0P(repOp, tag0M)))
      ? mapPut(tag0M, d0, true)
      : tag0M
  );
  const rc = xaAirOptLOpConstI64(repOp, ci64M);
  const nci64 = ((al_equal(d0ty, "i64") && (!(rc === null))) ? mapPut(ci64M, d0, tail(rc)) : ci64M);
  const ndef = (
    al_truthy(isVar)
      ? (() => {
        const d = (defM.get(xaAirVOpArg1(repOp)) ?? null);
        if ((d === null)) {
          return defM;
        } else {
          return mapPut(defM, d0, d);
        }
      })()
      : defM
  );
  const nfit = (
    (al_equal(d0ty, "i64") && al_truthy(xaAirOptLOpFit61P(repOp, fit61M, valtbl)))
      ? mapPut(fit61M, d0, true)
      : fit61M
  );
  return [nsubst, ntag0, nci64, ndef, nfit];
}

/**
 * Strength-reduces unsigned l.udiv/l.urem by constant d>1 into shift/mask (pow2) or Granlund-Montgomery
 * l.umulh multiply-shift sequences (with a - q*d subtraction for remainder).
 */
export function xaAirOptLEmitUdivremSr(isRem: unknown, dsts: unknown, a0: unknown, d: unknown, facts: unknown, src: unknown, attrs: unknown, valtbl: unknown, tmpId: unknown, acc: unknown): unknown {
  const p2k = xaAirOptU64Pow2Exp(d);
  if ((p2k >= 1n)) {
    const nins = (
      al_truthy(isRem)
        ? xaAirMkInst(dsts, "l.and", [a0, [sym("imm-i"), (d - 1n)]], facts, src, attrs)
        : xaAirMkInst(dsts, "l.shr", [a0, [sym("imm-i"), p2k]], facts, src, attrs)
    );
    return cons(cons(nins, acc), tmpId);
  } else {
    const lp = xaAirOptCeilLog2Pair(d, 2n, 1n);
    const l = head(lp);
    const pL = tail(lp);
    const s = al_wrap((l - 1n));
    const pS = al_div(pL, 2n);
    const w64 = 18446744073709551616n;
    const p64s = (w64 * pS);
    const r2 = (d - al_mod(p64s, d));
    const nworst = ((w64 - 1n) - al_mod(w64, d));
    const use2op = al_bool(((nworst * r2) < p64s));
    const qr = (al_truthy(isRem) ? xaAirOptFreshVar("_sr_q_", tmpId, valtbl) : cons(null, tmpId));
    const qv = head(qr);
    const id1 = tail(qr);
    const qDsts = (al_truthy(isRem) ? [[qv, "i64"]] : dsts);
    const qFacts = (al_truthy(isRem) ? null : facts);
    const qAttrs = (al_truthy(isRem) ? null : attrs);
    const qres = (
      al_truthy(use2op)
        ? (() => {
          const m2 = (al_div(p64s, d) + 1n);
          const tr1 = xaAirOptFreshVar("_sr_t_", id1, valtbl);
          const t1 = head(tr1);
          const id2 = tail(tr1);
          const i1 = xaAirMkInst([[t1, "i64"]], "l.umulh", [a0, [sym("imm-i"), m2]], null, src, null);
          const i2 = xaAirMkInst(qDsts, "l.shr", [[sym("var"), t1], [sym("imm-i"), s]], qFacts, src, qAttrs);
          return cons(cons(i2, cons(i1, acc)), id2);
        })()
        : (() => {
          const m1 = (al_div((w64 * (pL - d)), d) + 1n);
          const tr1 = xaAirOptFreshVar("_sr_t_", id1, valtbl);
          const t1 = head(tr1);
          const tr2 = xaAirOptFreshVar("_sr_t_", tail(tr1), valtbl);
          const t2 = head(tr2);
          const tr3 = xaAirOptFreshVar("_sr_t_", tail(tr2), valtbl);
          const t3 = head(tr3);
          const tr4 = xaAirOptFreshVar("_sr_t_", tail(tr3), valtbl);
          const t4 = head(tr4);
          const id2 = tail(tr4);
          const i1 = xaAirMkInst([[t1, "i64"]], "l.umulh", [a0, [sym("imm-i"), m1]], null, src, null);
          const i2 = xaAirMkInst([[t2, "i64"]], "l.sub", [a0, [sym("var"), t1]], null, src, null);
          const i3 = xaAirMkInst([[t3, "i64"]], "l.shr", [[sym("var"), t2], [sym("imm-i"), 1n]], null, src, null);
          const i4 = xaAirMkInst([[t4, "i64"]], "l.add", [[sym("var"), t1], [sym("var"), t3]], null, src, null);
          const i5 = xaAirMkInst(qDsts, "l.shr", [[sym("var"), t4], [sym("imm-i"), s]], qFacts, src, qAttrs);
          return cons(cons(i5, cons(i4, cons(i3, cons(i2, cons(i1, acc))))), id2);
        })()
    );
    if ((!al_truthy(isRem))) {
      return qres;
    } else {
      const qdr = xaAirOptFreshVar("_sr_qd_", tail(qres), valtbl);
      const qd = head(qdr);
      const ir1 = xaAirMkInst([[qd, "i64"]], "l.mul", [[sym("var"), qv], [sym("imm-i"), d]], null, src, null);
      const ir2 = xaAirMkInst(dsts, "l.sub", [a0, [sym("var"), qd]], facts, src, attrs);
      return cons(cons(ir2, cons(ir1, head(qres))), tail(qdr));
    }
  }
}

/** Searches for the minimal shift and magic multiplier (s . m) for signed 64-bit division by constant d. */
export function xaAirOptSdivMagicLoop(d: unknown, anc: unknown, p: unknown, p2: unknown): unknown {
  const r = al_mod(p2, d);
  const e = (d - r);
  if (((p >= 127n) || ((e * anc) < p2))) {
    return cons(al_wrap((p - 64n)), al_div((p2 + e), d));
  } else {
    return xaAirOptSdivMagicLoop(d, anc, al_wrap((p + 1n)), (p2 * 2n));
  }
}

/** Computes Hacker's Delight signed 64-bit division magic parameters for a positive constant divisor. */
export function xaAirOptSdivMagic(d: unknown): unknown {
  const h = 9223372036854775808n;
  const anc = ((h - 1n) - al_mod(h, d));
  return xaAirOptSdivMagicLoop(d, anc, 64n, 18446744073709551616n);
}

/** Truncate-toward-zero signed integer division matching x86-64 idiv semantics for l.sdiv constant folding. */
export function xaAirOptTruncSdiv(a: unknown, d: unknown): unknown {
  if ((a >= 0n)) {
    return al_div(a, d);
  } else {
    return (0n - al_div((0n - a), d));
  }
}

/** Truncate-toward-zero signed remainder matching x86-64 idiv semantics for l.srem constant folding. */
export function xaAirOptTruncSrem(a: unknown, d: unknown): unknown {
  if ((a >= 0n)) {
    return al_mod(a, d);
  } else {
    return (0n - al_mod((0n - a), d));
  }
}

/**
 * Strength-reduces signed l.sdiv/l.srem by constant d>1 into sign-biased shifts (pow2) or l.mulh plus
 * sign-correction sequences (with a - q*d subtraction for remainder).
 */
export function xaAirOptLEmitSdivremSr(isRem: unknown, dsts: unknown, a0: unknown, d: unknown, facts: unknown, src: unknown, attrs: unknown, valtbl: unknown, tmpId: unknown, acc: unknown): unknown {
  const p2k = xaAirOptU64Pow2Exp(d);
  const qr = (al_truthy(isRem) ? xaAirOptFreshVar("_sr_sq_", tmpId, valtbl) : cons(null, tmpId));
  const qv = head(qr);
  const id1 = tail(qr);
  const qDsts = (al_truthy(isRem) ? [[qv, "i64"]] : dsts);
  const qFacts = (al_truthy(isRem) ? null : facts);
  const qAttrs = (al_truthy(isRem) ? null : attrs);
  if ((p2k >= 1n)) {
    const qres = (
      (p2k === 1n)
        ? (() => {
          const tr1 = xaAirOptFreshVar("_sr_st_", id1, valtbl);
          const t1 = head(tr1);
          const tr2 = xaAirOptFreshVar("_sr_st_", tail(tr1), valtbl);
          const t2 = head(tr2);
          const id2 = tail(tr2);
          const i1 = xaAirMkInst([[t1, "i64"]], "l.shr", [a0, [sym("imm-i"), 63n]], null, src, null);
          const i2 = xaAirMkInst([[t2, "i64"]], "l.add", [a0, [sym("var"), t1]], null, src, null);
          const i3 = xaAirMkInst(qDsts, "l.sar", [[sym("var"), t2], [sym("imm-i"), 1n]], qFacts, src, qAttrs);
          return cons(cons(i3, cons(i2, cons(i1, acc))), id2);
        })()
        : (() => {
          const tr1 = xaAirOptFreshVar("_sr_st_", id1, valtbl);
          const t1 = head(tr1);
          const tr2 = xaAirOptFreshVar("_sr_st_", tail(tr1), valtbl);
          const t2 = head(tr2);
          const tr3 = xaAirOptFreshVar("_sr_st_", tail(tr2), valtbl);
          const t3 = head(tr3);
          const id2 = tail(tr3);
          const i1 = xaAirMkInst([[t1, "i64"]], "l.sar", [a0, [sym("imm-i"), 63n]], null, src, null);
          const i2 = xaAirMkInst(
            [[t2, "i64"]],
            "l.shr",
            [[sym("var"), t1], [sym("imm-i"), al_wrap((64n - p2k))]],
            null,
            src,
            null
          );
          const i3 = xaAirMkInst([[t3, "i64"]], "l.add", [a0, [sym("var"), t2]], null, src, null);
          const i4 = xaAirMkInst(qDsts, "l.sar", [[sym("var"), t3], [sym("imm-i"), p2k]], qFacts, src, qAttrs);
          return cons(cons(i4, cons(i3, cons(i2, cons(i1, acc)))), id2);
        })()
    );
    if ((!al_truthy(isRem))) {
      return qres;
    } else {
      const qdr = xaAirOptFreshVar("_sr_sqd_", tail(qres), valtbl);
      const qd = head(qdr);
      const ir1 = xaAirMkInst([[qd, "i64"]], "l.shl", [[sym("var"), qv], [sym("imm-i"), p2k]], null, src, null);
      const ir2 = xaAirMkInst(dsts, "l.sub", [a0, [sym("var"), qd]], facts, src, attrs);
      return cons(cons(ir2, cons(ir1, head(qres))), tail(qdr));
    }
  } else {
    const mg = xaAirOptSdivMagic(d);
    const s = head(mg);
    const ms = xaAirOptI64Wrap(tail(mg));
    const tr0 = xaAirOptFreshVar("_sr_sm_", id1, valtbl);
    const t0 = head(tr0);
    const id2 = tail(tr0);
    const i0 = xaAirMkInst([[t0, "i64"]], "l.mulh", [a0, [sym("imm-i"), ms]], null, src, null);
    const acc0 = cons(i0, acc);
    const fixPair = (
      (ms < 0n)
        ? (() => {
          const tr1 = xaAirOptFreshVar("_sr_sm_", id2, valtbl);
          const t1 = head(tr1);
          const ia = xaAirMkInst([[t1, "i64"]], "l.add", [[sym("var"), t0], a0], null, src, null);
          return [t1, cons(ia, acc0), tail(tr1)];
        })()
        : [t0, acc0, id2]
    );
    const v1 = nth(0n, fixPair);
    const acc1 = nth(1n, fixPair);
    const id3 = nth(2n, fixPair);
    const shPair = (
      (s > 0n)
        ? (() => {
          const tr2 = xaAirOptFreshVar("_sr_sm_", id3, valtbl);
          const t2 = head(tr2);
          const ish = xaAirMkInst([[t2, "i64"]], "l.sar", [[sym("var"), v1], [sym("imm-i"), s]], null, src, null);
          return [t2, cons(ish, acc1), tail(tr2)];
        })()
        : [v1, acc1, id3]
    );
    const v2 = nth(0n, shPair);
    const acc2 = nth(1n, shPair);
    const id4 = nth(2n, shPair);
    const trs = xaAirOptFreshVar("_sr_ss_", id4, valtbl);
    const ts = head(trs);
    const id5 = tail(trs);
    const isgn = xaAirMkInst([[ts, "i64"]], "l.shr", [a0, [sym("imm-i"), 63n]], null, src, null);
    const iq = xaAirMkInst(qDsts, "l.add", [[sym("var"), v2], [sym("var"), ts]], qFacts, src, qAttrs);
    const qres = cons(cons(iq, cons(isgn, acc2)), id5);
    if ((!al_truthy(isRem))) {
      return qres;
    } else {
      const qdr = xaAirOptFreshVar("_sr_sqd_", tail(qres), valtbl);
      const qd = head(qdr);
      const ir1 = xaAirMkInst([[qd, "i64"]], "l.mul", [[sym("var"), qv], [sym("imm-i"), d]], null, src, null);
      const ir2 = xaAirMkInst(dsts, "l.sub", [a0, [sym("var"), qd]], facts, src, attrs);
      return cons(cons(ir2, cons(ir1, head(qres))), tail(qdr));
    }
  }
}

/** Finds the b1 underlying an i64 zero-extension tested against a bit constant. */
export function xaAirOptLMatchZextB1(op: unknown, a: unknown, b: unknown, ca: unknown, cb: unknown, defM: unknown): unknown {
  if ((al_equal(op, "l.eq") || al_equal(op, "l.ne"))) {
    const rhsConst = (al_bool((!(cb === null))) && al_eq(xaAirVOpTag(a), sym("var")));
    const lhsConst = (al_bool((!(ca === null))) && al_eq(xaAirVOpTag(b), sym("var")));
    const d = (al_truthy(rhsConst) ? (defM.get(xaAirVOpArg1(a)) ?? null) : (al_truthy(lhsConst) ? (defM.get(xaAirVOpArg1(b)) ?? null) : null));
    const k = (al_truthy(rhsConst) ? cb : ca);
    if ((pairp(d) &&
      al_eq(head(d), sym("zext-b1")) &&
      (!(k === null)) &&
      ((tail(k) === 0n) || (tail(k) === 1n)))) {
      return cons(nth(1n, d), al_eq(al_equal(op, "l.eq"), al_bool((tail(k) === 1n))));
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Appends an instruction into the lazy-copied block accumulator, materializing the prefix only on first edit. */
export function xaAirOptLSrAcc(insts: unknown, i: unknown, ins: unknown, acc: unknown, chg: unknown, newChg: unknown): unknown {
  if (al_truthy(chg)) {
    return cons(ins, acc);
  } else if (al_truthy(newChg)) {
    return cons(ins, xaAirOptGvnPrefix(insts, 0n, i, null));
  } else {
    return null;
  }
}

/** Carries tag0 through overflow arithmetic without rewriting the instruction. */
// local
function xaAirOptLSrOverflow(insts: readonly unknown[], i: bigint, n: bigint, valtbl: unknown, blocks: unknown, tag0M: unknown, ci64M: unknown, cb1M: unknown, notB1M: unknown, defM: unknown, subst: unknown, ext1: unknown, tmpId: unknown, accKeep: unknown, nchgKeep: unknown, opstr: unknown, args: unknown, d0: unknown): unknown {
  const t0A = xaAirOptLOpTag0P(nth(0n, args), tag0M);
  const t0B = xaAirOptLOpTag0P(nth(1n, args), tag0M);
  const isT0 = (al_equal(opstr, "l.mul.ovf") ? (al_truthy(t0A) ? t0A : t0B) : (al_truthy(t0A) ? t0B : null));
  const ntag0 = (al_truthy(isT0) ? mapPut(tag0M, d0, true) : tag0M);
  return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, ntag0, ci64M, cb1M, notB1M, defM, subst, ext1, tmpId, accKeep, nchgKeep);
}

/**
 * Intra-block AIR-L strength reduction and simplification: constant folding, algebraic identities, tag0/fit61
 * tracking, val.bits/fix.word and sar/shl round-trips, add/sub reassociation, f64 box forwarding, and div/rem lowering.
 */
export function xaAirOptLSrInsts(insts: readonly unknown[], i: bigint, n: bigint, valtbl: unknown, blocks: unknown, tag0M: unknown, ci64M: unknown, cb1M: unknown, notB1M: unknown, defM: unknown, subst: unknown, ext: unknown, tmpId: unknown, acc: unknown, chg: unknown): unknown {
  if ((i >= n)) {
    return [
      (al_truthy(chg) ? xaAirListToVec(reverse(acc)) : insts),
      tag0M,
      ci64M,
      cb1M,
      notB1M,
      defM,
      subst,
      nth(0n, ext),
      tmpId,
      chg,
      (al_bool((!(nth(1n, ext) === null))) && al_bool((nth(1n, ext)).has("__hcase__")))
    ];
  } else {
    const orig = al_vec_ref(insts, i);
    const ins = ((al_len(subst) === 0n) ? orig : xaAirOptSubstInst(orig, subst));
    const subChg = al_bool((!(al_eq(ins, orig))));
    const dsts = xaAirInstDsts(ins);
    const iop = xaAirInstOp(ins);
    const iargs = xaAirInstArgs(ins);
    const ifacts = xaAirInstFacts(ins);
    const isrc = xaAirInstSrc(ins);
    const iattrs = xaAirInstAttrs(ins);
    const d0 = (pairp(dsts) ? xaAirVDstName(head(dsts)) : null);
    const fit61M = nth(0n, ext);
    const allocM = nth(1n, ext);
    const fstoreM = nth(2n, ext);
    if ((!stringp(d0))) {
      return xaAirOptLSrVoidInst(
        insts,
        i,
        n,
        valtbl,
        blocks,
        tag0M,
        ci64M,
        cb1M,
        notB1M,
        defM,
        subst,
        ext,
        tmpId,
        acc,
        chg,
        iop,
        iargs,
        ifacts,
        isrc,
        iattrs,
        ins,
        subChg,
        fit61M,
        allocM,
        fstoreM
      );
    } else {
      const op = iop;
      const opstr = (stringp(op) ? op : al_str(op));
      const olen = al_len(opstr);
      const c0 = ((olen >= 3n) ? al_at(opstr, 0n) : 0n);
      const c2 = ((olen >= 3n) ? al_at(opstr, 2n) : 0n);
      const args0 = iargs;
      const count0 = (
        ((c0 === 108n) &&
          (c2 === 115n) &&
          (al_equal(opstr, "l.shl") || al_equal(opstr, "l.shr") || al_equal(opstr, "l.sar")))
          ? nth(1n, args0)
          : null
      );
      const count1 = ((count0 === null) ? null : xaAirOptLUnmaskShiftCount(count0, valtbl, blocks));
      const args = (al_eq(count0, count1) ? args0 : [head(args0), xaAirOptSubstOp(count1, subst)]);
      const facts = ifacts;
      const attrs = iattrs;
      const subChg_2 = (al_truthy(subChg) ? subChg : al_bool((!(al_eq(args, args0)))));
      const ins_2 = (al_eq(args, args0) ? ins : xaAirMkInst(dsts, op, args, facts, isrc, attrs));
      const fstore1 = (((!(fstoreM === null)) && al_truthy(xaAirOptLSrKillsMemP(ins_2))) ? null : fstoreM);
      const ext1 = (al_eq(fstore1, fstoreM) ? ext : [fit61M, allocM, fstore1]);
      const accKeep = xaAirOptLSrAcc(insts, i, ins_2, acc, chg, subChg_2);
      const nchgKeep = (al_truthy(chg) ? chg : subChg_2);
      if ((c0 === 104n)) {
        return xaAirOptLSrHigh(insts, i, n, valtbl, blocks, tag0M, ci64M, cb1M, notB1M, defM, subst, ext1, tmpId, acc, chg, accKeep, nchgKeep, d0, dsts, op, opstr, c2, args, facts, isrc, attrs, ins_2, subChg_2, fit61M, allocM, fstore1);
      } else if ((!(c0 === 108n))) {
        return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, tag0M, ci64M, cb1M, notB1M, defM, subst, ext1, tmpId, accKeep, nchgKeep);
      } else if (((c2 === 118n) && al_equal(opstr, "l.val.bits") && pairp(args))) {
        return xaAirOptLSrValBits(insts, i, n, valtbl, blocks, tag0M, ci64M, cb1M, notB1M, defM, subst, ext1, tmpId, acc, chg, accKeep, nchgKeep, d0, dsts, args, facts, isrc, attrs, ins_2, fit61M, allocM, fstore1);
      } else if (((c2 === 102n) && al_equal(opstr, "l.fix.word") && pairp(args))) {
        return xaAirOptLSrFixWord(insts, i, n, valtbl, blocks, tag0M, ci64M, cb1M, notB1M, defM, subst, ext1, tmpId, acc, chg, accKeep, nchgKeep, d0, dsts, op, args, facts, isrc, attrs, ins_2, subChg_2, fit61M);
      } else if (((c2 === 97n) && al_equal(opstr, "l.alloc"))) {
        return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, tag0M, ci64M, cb1M, notB1M, defM, subst, [fit61M, mapPut(((allocM === null) ? new Map() : allocM), d0, true), fstore1], tmpId, accKeep, nchgKeep);
      } else if (((c2 === 116n) &&
        al_equal(opstr, "l.tag") &&
        pairp(args) &&
        pairp(tail(args)) &&
        al_eq(xaAirVOpTag(nth(1n, args)), sym("imm-i")))) {
        const ndef = mapPut(defM, d0, [sym("tag"), nth(0n, args), xaAirVOpArg1(nth(1n, args))]);
        return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, tag0M, ci64M, cb1M, notB1M, ndef, subst, ext1, tmpId, accKeep, nchgKeep);
      } else if (((c2 === 108n) &&
        al_equal(opstr, "l.load") &&
        (!(fstore1 === null)) &&
        al_equal(al_str(xaAirVDstType(head(dsts))), "f64") &&
        pairp(args))) {
        return xaAirOptLSrF64Load(insts, i, n, valtbl, blocks, tag0M, ci64M, cb1M, notB1M, defM, subst, ext1, tmpId, acc, chg, accKeep, nchgKeep, d0, args, ins_2, fit61M, fstore1);
      } else if (((c2 === 108n) &&
        al_equal(opstr, "l.load") &&
        al_truthy(xaAirVTypeIsP(xaAirVDstType(head(dsts)), "i64")) &&
        pairp(tail(tail(args))) &&
        al_truthy(xaAirOptLSrLenLoadFit61P(args, valtbl)))) {
        return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, tag0M, ci64M, cb1M, notB1M, defM, subst, [mapPut(fit61M, d0, true), allocM, fstore1], tmpId, accKeep, nchgKeep);
      } else if (((c2 === 108n) && al_equal(opstr, "l.loadx") && pairp(args))) {
        const lxf = xaAirOptLFoldLoadxInst(dsts, args, facts, isrc, attrs, ci64M);
        return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, tag0M, ci64M, cb1M, notB1M, defM, subst, ext1, tmpId, ((lxf === null) ? accKeep : xaAirOptLSrAcc(insts, i, lxf, acc, chg, true)), (al_truthy(nchgKeep) ? nchgKeep : al_bool((!(lxf === null)))));
      } else if (((c2 === 117n) &&
        al_equal(al_str(xaAirVDstType(head(dsts))), "i64") &&
        (al_equal(opstr, "l.udiv") || al_equal(opstr, "l.urem")) &&
        pairp(args) &&
        pairp(tail(args)) &&
        al_equal(al_str(xaAirVOpType(nth(0n, args), valtbl)), "i64"))) {
        return xaAirOptLSrUnsignedDivrem(insts, i, n, valtbl, blocks, tag0M, ci64M, cb1M, notB1M, defM, subst, ext1, tmpId, acc, chg, accKeep, nchgKeep, d0, dsts, opstr, args, facts, isrc, attrs, fit61M, allocM, fstore1);
      } else if (((c2 === 115n) &&
        al_equal(al_str(xaAirVDstType(head(dsts))), "i64") &&
        (al_equal(opstr, "l.sdiv") || al_equal(opstr, "l.srem")) &&
        pairp(args) &&
        pairp(tail(args)) &&
        al_equal(al_str(xaAirVOpType(nth(0n, args), valtbl)), "i64"))) {
        return xaAirOptLSrSignedDivrem(insts, i, n, valtbl, blocks, tag0M, ci64M, cb1M, notB1M, defM, subst, ext1, tmpId, acc, chg, accKeep, nchgKeep, d0, dsts, opstr, args, facts, isrc, attrs, fit61M, allocM, fstore1);
      } else if ((al_equal(al_str(xaAirVDstType(head(dsts))), "i64") &&
        pairp(args) &&
        pairp(tail(args)) &&
        al_truthy(xaAirOptLBinOpP(opstr)))) {
        return xaAirOptLSrBinop(insts, i, n, valtbl, blocks, tag0M, ci64M, cb1M, notB1M, defM, subst, ext1, tmpId, acc, chg, accKeep, nchgKeep, d0, dsts, opstr, args, facts, isrc, attrs, ins_2, fit61M, allocM, fstore1);
      } else if (((al_equal(opstr, "l.add.ovf") || al_equal(opstr, "l.sub.ovf") || al_equal(opstr, "l.mul.ovf")) &&
        pairp(args) &&
        pairp(tail(args)))) {
        return xaAirOptLSrOverflow(insts, i, n, valtbl, blocks, tag0M, ci64M, cb1M, notB1M, defM, subst, ext1, tmpId, accKeep, nchgKeep, opstr, args, d0);
      } else if ((pairp(args) && pairp(tail(args)) && al_truthy(xaAirOptLCmpOpP(opstr)))) {
        return xaAirOptLSrCompare(insts, i, n, valtbl, blocks, tag0M, ci64M, cb1M, notB1M, defM, subst, ext1, tmpId, acc, chg, accKeep, nchgKeep, d0, dsts, opstr, args, isrc, attrs, ins_2, fit61M);
      } else if (((c2 === 115n) &&
        al_equal(opstr, "l.select") &&
        pairp(args) &&
        pairp(tail(args)) &&
        pairp(tail(tail(args))))) {
        return xaAirOptLSrSelect(insts, i, n, valtbl, blocks, tag0M, ci64M, cb1M, notB1M, defM, subst, ext1, tmpId, acc, chg, accKeep, nchgKeep, d0, dsts, args, ins_2, fit61M, allocM, fstore1);
      } else if (((c2 === 122n) &&
        al_equal(opstr, "l.zext") &&
        al_equal(al_str(xaAirVDstType(head(dsts))), "i64") &&
        pairp(args))) {
        return xaAirOptLSrZext(insts, i, n, valtbl, blocks, tag0M, ci64M, cb1M, notB1M, defM, subst, ext1, tmpId, acc, chg, accKeep, nchgKeep, d0, dsts, args, facts, isrc, attrs, fit61M, allocM, fstore1);
      } else if (((c2 === 115n) &&
        al_equal(opstr, "l.sext") &&
        al_equal(al_str(xaAirVDstType(head(dsts))), "i64") &&
        pairp(args))) {
        return xaAirOptLSrSext(insts, i, n, valtbl, blocks, tag0M, ci64M, cb1M, notB1M, defM, subst, ext1, tmpId, accKeep, nchgKeep, d0, args, fit61M, allocM, fstore1);
      } else if ((al_equal(al_str(xaAirVDstType(head(dsts))), "i64") &&
        pairp(args) &&
        (al_equal(opstr, "l.ctz") || al_equal(opstr, "l.not")))) {
        return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, tag0M, ci64M, cb1M, notB1M, mapPut(defM, d0, [(al_equal(opstr, "l.ctz") ? sym("ctz") : sym("not")), nth(0n, args)]), subst, ext1, tmpId, accKeep, nchgKeep);
      } else {
        return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, tag0M, ci64M, cb1M, notB1M, defM, subst, ext1, tmpId, accKeep, nchgKeep);
      }
    }
  }
}

/** Records high-level constant definitions and marks blocks containing h.case. */
// local
function xaAirOptLSrHigh(insts: readonly unknown[], i: bigint, n: bigint, valtbl: unknown, blocks: unknown, tag0M: unknown, ci64M: unknown, cb1M: unknown, notB1M: unknown, defM: unknown, subst: unknown, ext1: unknown, tmpId: unknown, acc: unknown, chg: unknown, accKeep: unknown, nchgKeep: unknown, d0: unknown, dsts: unknown, op: unknown, opstr: unknown, c2: unknown, args: unknown, facts: unknown, isrc: unknown, attrs: unknown, ins: unknown, subChg: unknown, fit61M: unknown, allocM: unknown, fstore1: unknown): unknown {
  if (((c2 === 99n) && al_equal(opstr, "h.const") && pairp(args))) {
    const a0 = nth(0n, args);
    const atag = xaAirVOpTag(a0);
    if ((al_eq(atag, sym("imm-i")) && al_truthy(xaAirLFixnumFits(xaAirVOpArg1(a0))))) {
      const nval = xaAirVOpArg1(a0);
      const nfacts = xaAirOptFactsAdd(facts, "fix");
      const fchg = al_bool((!(al_equal(nfacts, facts))));
      const nins = (al_truthy(fchg) ? xaAirMkInst(dsts, op, args, nfacts, isrc, attrs) : ins);
      const ndef = mapPut(defM, d0, [sym("const-fix"), nval]);
      return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, tag0M, ci64M, cb1M, notB1M, ndef, subst, ext1, tmpId, xaAirOptLSrAcc(insts, i, nins, acc, chg, (al_truthy(subChg) ? subChg : fchg)), (al_truthy(nchgKeep) ? nchgKeep : fchg));
    } else if (al_eq(atag, sym("imm-nil"))) {
      const ndef = mapPut(defM, d0, [sym("const-nil")]);
      return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, tag0M, ci64M, cb1M, notB1M, ndef, subst, ext1, tmpId, accKeep, nchgKeep);
    } else if ((al_eq(atag, sym("imm-t")) ||
      al_eq(atag, sym("imm-sym")) ||
      al_eq(atag, sym("imm-i")) ||
      al_eq(atag, sym("imm-f")) ||
      al_eq(atag, sym("imm-str")) ||
      al_eq(atag, sym("imm-data")))) {
      const ndef = mapPut(defM, d0, [sym("const-non-nil")]);
      return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, tag0M, ci64M, cb1M, notB1M, ndef, subst, ext1, tmpId, accKeep, nchgKeep);
    } else {
      return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, tag0M, ci64M, cb1M, notB1M, defM, subst, ext1, tmpId, accKeep, nchgKeep);
    }
  } else if (((c2 === 99n) && al_equal(opstr, "h.case"))) {
    return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, tag0M, ci64M, cb1M, notB1M, defM, subst, [fit61M, mapPut(((allocM === null) ? new Map() : allocM), "__hcase__", true), fstore1], tmpId, accKeep, nchgKeep);
  } else {
    return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, tag0M, ci64M, cb1M, notB1M, defM, subst, ext1, tmpId, accKeep, nchgKeep);
  }
}

/** Folds fixnum and nil bit patterns and records facts for remaining l.val.bits. */
// local
function xaAirOptLSrValBits(insts: readonly unknown[], i: bigint, n: bigint, valtbl: unknown, blocks: unknown, tag0M: unknown, ci64M: unknown, cb1M: unknown, notB1M: unknown, defM: unknown, subst: unknown, ext1: unknown, tmpId: unknown, acc: unknown, chg: unknown, accKeep: unknown, nchgKeep: unknown, d0: unknown, dsts: unknown, args: unknown, facts: unknown, isrc: unknown, attrs: unknown, ins: unknown, fit61M: unknown, allocM: unknown, fstore1: unknown): unknown {
  const a0 = nth(0n, args);
  const a0IsVar = al_eq(xaAirVOpTag(a0), sym("var"));
  const d = (al_truthy(a0IsVar) ? (defM.get(xaAirVOpArg1(a0)) ?? null) : null);
  if (((!(d === null)) && al_eq(head(d), sym("fix-word")))) {
    const wOp = nth(1n, d);
    if (al_truthy(xaAirOptLOpTag0P(wOp, tag0M))) {
      const cr = xaAirOptLCopyToOp(d0, wOp, "i64", valtbl, tag0M, ci64M, defM, fit61M, subst);
      const next = [nth(4n, cr), allocM, fstore1];
      return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, nth(1n, cr), nth(2n, cr), cb1M, notB1M, nth(3n, cr), nth(0n, cr), next, tmpId, xaAirOptLSrAcc(insts, i, ins, acc, chg, true), true);
    } else {
      return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, mapPut(tag0M, d0, true), ci64M, cb1M, notB1M, mapPut(defM, d0, [sym("val-bits"), a0]), subst, ext1, tmpId, accKeep, nchgKeep);
    }
  } else if (((!(d === null)) && al_eq(head(d), sym("const-fix")))) {
    const w = (nth(1n, d) * 8n);
    const nins = xaAirMkInst(dsts, "l.add", [[sym("imm-i"), w], [sym("imm-i"), 0n]], facts, isrc, attrs);
    const nsubst = mapPut(subst, d0, [sym("imm-i"), w]);
    const nci64 = mapPut(ci64M, d0, w);
    const ntag0 = mapPut(tag0M, d0, true);
    const nfit = (al_truthy(xaAirLFixnumFits(w)) ? mapPut(fit61M, d0, true) : fit61M);
    return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, ntag0, nci64, cb1M, notB1M, defM, nsubst, [nfit, allocM, fstore1], tmpId, xaAirOptLSrAcc(insts, i, nins, acc, chg, true), true);
  } else if ((al_eq(xaAirVOpTag(a0), sym("imm-nil")) ||
    ((!(d === null)) && al_eq(head(d), sym("const-nil"))))) {
    const nins = xaAirMkInst(dsts, "l.add", [[sym("imm-i"), 7n], [sym("imm-i"), 0n]], facts, isrc, attrs);
    const nsubst = mapPut(subst, d0, [sym("imm-i"), 7n]);
    const nci64 = mapPut(ci64M, d0, 7n);
    const nfit = mapPut(fit61M, d0, true);
    return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, tag0M, nci64, cb1M, notB1M, defM, nsubst, [nfit, allocM, fstore1], tmpId, xaAirOptLSrAcc(insts, i, nins, acc, chg, true), true);
  } else if (al_truthy(xaAirOptLValHasFixP(a0, valtbl, blocks))) {
    const ntag0 = mapPut(tag0M, d0, true);
    const ndef = mapPut(defM, d0, [sym("val-bits"), a0]);
    return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, ntag0, ci64M, cb1M, notB1M, ndef, subst, ext1, tmpId, accKeep, nchgKeep);
  } else {
    const ndef = mapPut(defM, d0, [sym("val-bits"), a0]);
    return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, tag0M, ci64M, cb1M, notB1M, ndef, subst, ext1, tmpId, accKeep, nchgKeep);
  }
}

/** Cancels a proven fixnum bit round-trip or records the l.fix.word definition. */
// local
function xaAirOptLSrFixWord(insts: readonly unknown[], i: bigint, n: bigint, valtbl: unknown, blocks: unknown, tag0M: unknown, ci64M: unknown, cb1M: unknown, notB1M: unknown, defM: unknown, subst: unknown, ext1: unknown, tmpId: unknown, acc: unknown, chg: unknown, accKeep: unknown, nchgKeep: unknown, d0: unknown, dsts: unknown, op: unknown, args: unknown, facts: unknown, isrc: unknown, attrs: unknown, ins: unknown, subChg: unknown, fit61M: unknown): unknown {
  const a0 = nth(0n, args);
  const a0IsVar = al_eq(xaAirVOpTag(a0), sym("var"));
  const d = (al_truthy(a0IsVar) ? (defM.get(xaAirVOpArg1(a0)) ?? null) : null);
  if (((!(d === null)) &&
    al_eq(head(d), sym("val-bits")) &&
    al_truthy(xaAirOptLValHasFixP(nth(1n, d), valtbl, blocks)))) {
    const xOp = nth(1n, d);
    const cr = xaAirOptLCopyToOp(d0, xOp, "val", valtbl, tag0M, ci64M, defM, fit61M, subst);
    return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, nth(1n, cr), nth(2n, cr), cb1M, notB1M, nth(3n, cr), nth(0n, cr), ext1, tmpId, xaAirOptLSrAcc(insts, i, ins, acc, chg, true), true);
  } else if (al_truthy(xaAirOptLOpTag0P(a0, tag0M))) {
    const hasT0 = xaAirOptTagsHasP(attrs, "tag0");
    const nattrs = (al_truthy(hasT0) ? attrs : xaAirOptAttrsSet(attrs, "tag0", true));
    const nins = (al_truthy(hasT0) ? ins : xaAirMkInst(dsts, op, args, facts, isrc, nattrs));
    const ndef = mapPut(defM, d0, [sym("fix-word"), a0]);
    return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, tag0M, ci64M, cb1M, notB1M, ndef, subst, ext1, tmpId, xaAirOptLSrAcc(insts, i, nins, acc, chg, (al_truthy(subChg) ? subChg : al_bool((!al_truthy(hasT0))))), (al_truthy(nchgKeep) ? nchgKeep : al_bool((!al_truthy(hasT0)))));
  } else {
    const ndef = mapPut(defM, d0, [sym("fix-word"), a0]);
    return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, tag0M, ci64M, cb1M, notB1M, ndef, subst, ext1, tmpId, accKeep, nchgKeep);
  }
}

/** Forwards a tracked f64 box store to a matching load when available. */
// local
function xaAirOptLSrF64Load(insts: readonly unknown[], i: bigint, n: bigint, valtbl: unknown, blocks: unknown, tag0M: unknown, ci64M: unknown, cb1M: unknown, notB1M: unknown, defM: unknown, subst: unknown, ext1: unknown, tmpId: unknown, acc: unknown, chg: unknown, accKeep: unknown, nchgKeep: unknown, d0: unknown, args: unknown, ins: unknown, fit61M: unknown, fstore1: unknown): unknown {
  const fwd = xaAirOptLMatchF64Load(args, valtbl, defM, fstore1);
  if ((fwd === null)) {
    return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, tag0M, ci64M, cb1M, notB1M, defM, subst, ext1, tmpId, accKeep, nchgKeep);
  } else {
    const cr = xaAirOptLCopyToOp(d0, fwd, "f64", valtbl, tag0M, ci64M, defM, fit61M, subst);
    return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, nth(1n, cr), nth(2n, cr), cb1M, notB1M, nth(3n, cr), nth(0n, cr), ext1, tmpId, xaAirOptLSrAcc(insts, i, ins, acc, chg, true), true);
  }
}

/** Folds or lowers unsigned division and remainder by supported positive constants. */
// local
function xaAirOptLSrUnsignedDivrem(insts: readonly unknown[], i: bigint, n: bigint, valtbl: unknown, blocks: unknown, tag0M: unknown, ci64M: unknown, cb1M: unknown, notB1M: unknown, defM: unknown, subst: unknown, ext1: unknown, tmpId: unknown, acc: unknown, chg: unknown, accKeep: unknown, nchgKeep: unknown, d0: unknown, dsts: unknown, opstr: unknown, args: unknown, facts: unknown, isrc: unknown, attrs: unknown, fit61M: unknown, allocM: unknown, fstore1: unknown): unknown {
  const a0 = nth(0n, args);
  const a1 = nth(1n, args);
  const ca = xaAirOptLOpConstI64(a0, ci64M);
  const cb = xaAirOptLOpConstI64(a1, ci64M);
  const d = ((cb === null) ? null : tail(cb));
  const dOk = (
    al_bool((!(d === null))) &&
    (
      numberp(d) &&
      (al_bool((!f64p(d))) && (al_bool((d > 0n)) && al_bool((d < 18446744073709551616n))))
    )
  );
  const isRem = al_equal(opstr, "l.urem");
  if ((!al_truthy(dOk))) {
    return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, tag0M, ci64M, cb1M, notB1M, defM, subst, ext1, tmpId, accKeep, nchgKeep);
  } else if (((!(ca === null)) &&
    numberp(tail(ca)) &&
    (!f64p(tail(ca))) &&
    (xaAirOptU64Wrap(tail(ca)) >= 0n) &&
    (xaAirOptU64Wrap(tail(ca)) < 18446744073709551616n))) {
    const ua = xaAirOptU64Wrap(tail(ca));
    const urv = (al_truthy(isRem) ? al_mod(ua, d) : al_div(ua, d));
    const rv = xaAirOptI64Wrap(urv);
    const nins = xaAirMkInst(dsts, "l.add", [[sym("imm-i"), rv], [sym("imm-i"), 0n]], facts, isrc, attrs);
    const nsubst = mapPut(subst, d0, [sym("imm-i"), rv]);
    const nci64 = mapPut(ci64M, d0, rv);
    const ntag0 = ((al_mod(rv, 8n) === 0n) ? mapPut(tag0M, d0, true) : tag0M);
    const nfit = (al_truthy(xaAirLFixnumFits(rv)) ? mapPut(fit61M, d0, true) : fit61M);
    return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, ntag0, nci64, cb1M, notB1M, defM, nsubst, [nfit, allocM, fstore1], tmpId, xaAirOptLSrAcc(insts, i, nins, acc, chg, true), true);
  } else if ((d === 1n)) {
    if (al_truthy(isRem)) {
      const nins = xaAirMkInst(dsts, "l.add", [[sym("imm-i"), 0n], [sym("imm-i"), 0n]], facts, isrc, attrs);
      const nsubst = mapPut(subst, d0, [sym("imm-i"), 0n]);
      const nci64 = mapPut(ci64M, d0, 0n);
      const ntag0 = mapPut(tag0M, d0, true);
      const nfit = mapPut(fit61M, d0, true);
      return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, ntag0, nci64, cb1M, notB1M, defM, nsubst, [nfit, allocM, fstore1], tmpId, xaAirOptLSrAcc(insts, i, nins, acc, chg, true), true);
    } else {
      const nins = xaAirMkInst(dsts, "l.add", [a0, [sym("imm-i"), 0n]], facts, isrc, attrs);
      const cr = xaAirOptLCopyToOp(d0, a0, "i64", valtbl, tag0M, ci64M, defM, fit61M, subst);
      return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, nth(1n, cr), nth(2n, cr), cb1M, notB1M, nth(3n, cr), nth(0n, cr), [nth(4n, cr), allocM, fstore1], tmpId, xaAirOptLSrAcc(insts, i, nins, acc, chg, true), true);
    }
  } else {
    const acc0 = (al_truthy(chg) ? acc : xaAirOptGvnPrefix(insts, 0n, i, null));
    const sr = xaAirOptLEmitUdivremSr(isRem, dsts, a0, d, facts, isrc, attrs, valtbl, tmpId, acc0);
    return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, tag0M, ci64M, cb1M, notB1M, defM, subst, ext1, tail(sr), head(sr), true);
  }
}

/** Folds or lowers signed division and remainder by supported positive constants. */
// local
function xaAirOptLSrSignedDivrem(insts: readonly unknown[], i: bigint, n: bigint, valtbl: unknown, blocks: unknown, tag0M: unknown, ci64M: unknown, cb1M: unknown, notB1M: unknown, defM: unknown, subst: unknown, ext1: unknown, tmpId: unknown, acc: unknown, chg: unknown, accKeep: unknown, nchgKeep: unknown, d0: unknown, dsts: unknown, opstr: unknown, args: unknown, facts: unknown, isrc: unknown, attrs: unknown, fit61M: unknown, allocM: unknown, fstore1: unknown): unknown {
  const a0 = nth(0n, args);
  const a1 = nth(1n, args);
  const ca = xaAirOptLOpConstI64(a0, ci64M);
  const cb = xaAirOptLOpConstI64(a1, ci64M);
  const d = ((cb === null) ? null : xaAirOptI64Wrap(tail(cb)));
  const dOk = (
    al_bool((!(d === null))) &&
    (
      numberp(d) &&
      (al_bool((!f64p(d))) && (al_bool((d > 0n)) && al_bool((d < 9223372036854775808n))))
    )
  );
  const isRem = al_equal(opstr, "l.srem");
  if ((!al_truthy(dOk))) {
    return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, tag0M, ci64M, cb1M, notB1M, defM, subst, ext1, tmpId, accKeep, nchgKeep);
  } else if (((!(ca === null)) && numberp(tail(ca)) && (!f64p(tail(ca))))) {
    const sa = xaAirOptI64Wrap(tail(ca));
    const rv = (al_truthy(isRem) ? xaAirOptTruncSrem(sa, d) : xaAirOptTruncSdiv(sa, d));
    const nins = xaAirMkInst(dsts, "l.add", [[sym("imm-i"), rv], [sym("imm-i"), 0n]], facts, isrc, attrs);
    const nsubst = mapPut(subst, d0, [sym("imm-i"), rv]);
    const nci64 = mapPut(ci64M, d0, rv);
    const ntag0 = ((al_mod(rv, 8n) === 0n) ? mapPut(tag0M, d0, true) : tag0M);
    const nfit = (al_truthy(xaAirLFixnumFits(rv)) ? mapPut(fit61M, d0, true) : fit61M);
    return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, ntag0, nci64, cb1M, notB1M, defM, nsubst, [nfit, allocM, fstore1], tmpId, xaAirOptLSrAcc(insts, i, nins, acc, chg, true), true);
  } else if ((d === 1n)) {
    if (al_truthy(isRem)) {
      const nins = xaAirMkInst(dsts, "l.add", [[sym("imm-i"), 0n], [sym("imm-i"), 0n]], facts, isrc, attrs);
      const nsubst = mapPut(subst, d0, [sym("imm-i"), 0n]);
      const nci64 = mapPut(ci64M, d0, 0n);
      const ntag0 = mapPut(tag0M, d0, true);
      const nfit = mapPut(fit61M, d0, true);
      return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, ntag0, nci64, cb1M, notB1M, defM, nsubst, [nfit, allocM, fstore1], tmpId, xaAirOptLSrAcc(insts, i, nins, acc, chg, true), true);
    } else {
      const nins = xaAirMkInst(dsts, "l.add", [a0, [sym("imm-i"), 0n]], facts, isrc, attrs);
      const cr = xaAirOptLCopyToOp(d0, a0, "i64", valtbl, tag0M, ci64M, defM, fit61M, subst);
      return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, nth(1n, cr), nth(2n, cr), cb1M, notB1M, nth(3n, cr), nth(0n, cr), [nth(4n, cr), allocM, fstore1], tmpId, xaAirOptLSrAcc(insts, i, nins, acc, chg, true), true);
    }
  } else {
    const acc0 = (al_truthy(chg) ? acc : xaAirOptGvnPrefix(insts, 0n, i, null));
    const sr = xaAirOptLEmitSdivremSr(isRem, dsts, a0, d, facts, isrc, attrs, valtbl, tmpId, acc0);
    return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, tag0M, ci64M, cb1M, notB1M, defM, subst, ext1, tail(sr), head(sr), true);
  }
}

/** Tracks tag0, defining operations, and fit61 on binops left unchanged. */
// local
function xaAirOptLSrBinopFacts(insts: readonly unknown[], i: bigint, n: bigint, valtbl: unknown, blocks: unknown, tag0M: unknown, ci64M: unknown, cb1M: unknown, notB1M: unknown, defM: unknown, subst: unknown, ext1: unknown, tmpId: unknown, accKeep: unknown, nchgKeep: unknown, d0: unknown, opstr: unknown, fit61M: unknown, allocM: unknown, fstore1: unknown, a0: unknown, a1: unknown, ca: unknown, cb: unknown): unknown {
  const isT0 = (al_equal(opstr, "l.shl") ? al_or(
    (
      (!(cb === null))
        ? (al_truthy(xaAirLFixnumFits(tail(cb))) ? al_bool(((tail(cb) & 63n) >= 3n)) : null)
        : null
    ),
    () => xaAirOptLOpTag0P(a0, tag0M)
  ) : ((al_equal(opstr, "l.mul") || al_equal(opstr, "l.and")) ? al_or(
    xaAirOptLOpTag0P(a0, tag0M),
    () => al_or(
      xaAirOptLOpTag0P(a1, tag0M),
      () => (
        (al_bool((!(ca === null))) && al_bool((al_mod(tail(ca), 8n) === 0n))) ||
        (al_bool((!(cb === null))) && al_bool((al_mod(tail(cb), 8n) === 0n)))
      )
    )
  ) : ((al_equal(opstr, "l.add") ||
    al_equal(opstr, "l.sub") ||
    al_equal(opstr, "l.or") ||
    al_equal(opstr, "l.xor")) ? (al_truthy(xaAirOptLOpTag0P(a0, tag0M)) ? xaAirOptLOpTag0P(a1, tag0M) : null) : null)));
  const ntag0 = (al_truthy(isT0) ? mapPut(tag0M, d0, true) : tag0M);
  const ndef = ((al_equal(opstr, "l.shl") && (!(cb === null)) && al_truthy(xaAirLFixnumFits(tail(cb)))) ? (() => {
    const sh = (tail(cb) & 63n);
    if ((sh === 3n)) {
      return mapPut(mapPut(defM, d0, [sym("shl"), a0, sh]), "!s3!", true);
    } else {
      return mapPut(defM, d0, [sym("shl"), a0, sh]);
    }
  })() : ((al_equal(opstr, "l.add") &&
    al_eq(xaAirVOpTag(a0), sym("var")) &&
    (!(cb === null)) &&
    numberp(tail(cb)) &&
    (!f64p(tail(cb))) &&
    al_equal(al_str(xaAirVOpType(a0, valtbl)), "i64")) ? mapPut(defM, d0, [sym("add-imm"), a0, tail(cb)]) : ((al_equal(opstr, "l.add") &&
    al_eq(xaAirVOpTag(a1), sym("var")) &&
    (!(ca === null)) &&
    numberp(tail(ca)) &&
    (!f64p(tail(ca))) &&
    al_equal(al_str(xaAirVOpType(a1, valtbl)), "i64")) ? mapPut(defM, d0, [sym("add-imm"), a1, tail(ca)]) : ((al_equal(opstr, "l.sub") &&
    al_eq(xaAirVOpTag(a0), sym("var")) &&
    (!(cb === null)) &&
    numberp(tail(cb)) &&
    (!f64p(tail(cb))) &&
    al_equal(al_str(xaAirVOpType(a0, valtbl)), "i64")) ? mapPut(defM, d0, [sym("add-imm"), a0, (0n - tail(cb))]) : xaAirOptLSrRecordBitDef(defM, d0, opstr, a0, a1, ca, cb, valtbl)))));
  const isF61 = (al_equal(opstr, "l.sar") ? (
    (!(cb === null))
      ? (al_truthy(xaAirLFixnumFits(tail(cb))) ? al_bool(((tail(cb) & 63n) >= 3n)) : null)
      : null
  ) : (al_equal(opstr, "l.shr") ? (
    (!(cb === null))
      ? (al_truthy(xaAirLFixnumFits(tail(cb))) ? al_bool(((tail(cb) & 63n) >= 4n)) : null)
      : null
  ) : (al_equal(opstr, "l.and") ? (
    ((!(ca === null)) && (tail(ca) >= 0n) && (tail(ca) <= 1152921504606846975n))
      ? true
      : (
        ((!(cb === null)) && (tail(cb) >= 0n) && (tail(cb) <= 1152921504606846975n))
          ? true
          : (
            al_truthy(xaAirOptLOpFit61P(a0, fit61M, valtbl))
              ? xaAirOptLOpFit61P(a1, fit61M, valtbl)
              : null
          )
      )
  ) : ((al_equal(opstr, "l.or") || al_equal(opstr, "l.xor")) ? (
    al_truthy(xaAirOptLOpFit61P(a0, fit61M, valtbl))
      ? xaAirOptLOpFit61P(a1, fit61M, valtbl)
      : null
  ) : null))));
  const nfit = (al_truthy(isF61) ? mapPut(fit61M, d0, true) : fit61M);
  const next = (al_eq(nfit, fit61M) ? ext1 : [nfit, allocM, fstore1]);
  return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, ntag0, ci64M, cb1M, notB1M, ndef, subst, next, tmpId, accKeep, nchgKeep);
}

/** Applies tag and shift rewrites before falling back to binop fact tracking. */
// local
function xaAirOptLSrBinopBits(insts: readonly unknown[], i: bigint, n: bigint, valtbl: unknown, blocks: unknown, tag0M: unknown, ci64M: unknown, cb1M: unknown, notB1M: unknown, defM: unknown, subst: unknown, ext1: unknown, tmpId: unknown, acc: unknown, chg: unknown, accKeep: unknown, nchgKeep: unknown, d0: unknown, dsts: unknown, opstr: unknown, facts: unknown, isrc: unknown, attrs: unknown, ins: unknown, fit61M: unknown, allocM: unknown, fstore1: unknown, a0: unknown, a1: unknown, ca: unknown, cb: unknown): unknown {
  if ((al_equal(opstr, "l.and") &&
    (((!(cb === null)) && (tail(cb) === 7n) && (!(xaAirOptLMatchTagValbits(a0, defM) === null))) ||
      ((!(ca === null)) && (tail(ca) === 7n) && (!(xaAirOptLMatchTagValbits(a1, defM) === null)))))) {
    const tv = (
      ((!(cb === null)) && (tail(cb) === 7n))
        ? xaAirOptLMatchTagValbits(a0, defM)
        : xaAirOptLMatchTagValbits(a1, defM)
    );
    const rv = tail(tv);
    const nins = xaAirMkInst(dsts, "l.add", [[sym("imm-i"), rv], [sym("imm-i"), 0n]], facts, isrc, attrs);
    const nsubst = mapPut(subst, d0, [sym("imm-i"), rv]);
    const nci64 = mapPut(ci64M, d0, rv);
    const nfit = mapPut(fit61M, d0, true);
    return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, tag0M, nci64, cb1M, notB1M, defM, nsubst, [nfit, allocM, fstore1], tmpId, xaAirOptLSrAcc(insts, i, nins, acc, chg, true), true);
  } else if ((al_equal(opstr, "l.and") &&
    (((!(cb === null)) &&
        (tail(cb) >= 0n) &&
        (tail(cb) <= 7n) &&
        al_truthy(xaAirOptLOpTag0P(a0, tag0M))) ||
      ((!(ca === null)) &&
        (tail(ca) >= 0n) &&
        (tail(ca) <= 7n) &&
        al_truthy(xaAirOptLOpTag0P(a1, tag0M)))))) {
    const nins = xaAirMkInst(dsts, "l.add", [[sym("imm-i"), 0n], [sym("imm-i"), 0n]], facts, isrc, attrs);
    const nsubst = mapPut(subst, d0, [sym("imm-i"), 0n]);
    const nci64 = mapPut(ci64M, d0, 0n);
    const ntag0 = mapPut(tag0M, d0, true);
    const nfit = mapPut(fit61M, d0, true);
    return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, ntag0, nci64, cb1M, notB1M, defM, nsubst, [nfit, allocM, fstore1], tmpId, xaAirOptLSrAcc(insts, i, nins, acc, chg, true), true);
  } else if ((al_equal(opstr, "l.sar") &&
    (!(cb === null)) &&
    (tail(cb) === 3n) &&
    al_eq(xaAirVOpTag(a0), sym("var")) &&
    al_truthy((() => {
      const da0 = (defM.get(xaAirVOpArg1(a0)) ?? null);
      return (
        (!(da0 === null))
          ? (
            al_eq(head(da0), sym("shl"))
              ? ((nth(2n, da0) === 3n) ? xaAirOptLOpFit61P(nth(1n, da0), fit61M, valtbl) : null)
              : null
          )
          : null
      );
    })()))) {
    const xOp = nth(1n, (defM.get(xaAirVOpArg1(a0)) ?? null));
    const cr = xaAirOptLCopyToOp(d0, xOp, "i64", valtbl, tag0M, ci64M, defM, fit61M, subst);
    return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, nth(1n, cr), nth(2n, cr), cb1M, notB1M, nth(3n, cr), nth(0n, cr), [nth(4n, cr), allocM, fstore1], tmpId, xaAirOptLSrAcc(insts, i, ins, acc, chg, true), true);
  } else if ((al_equal(opstr, "l.mul") &&
    (((!(cb === null)) && (xaAirOptPow2Exp(tail(cb)) >= 1n)) ||
      ((!(ca === null)) && (xaAirOptPow2Exp(tail(ca)) >= 1n))))) {
    const rightP = (al_bool((!(cb === null))) && al_bool((xaAirOptPow2Exp(tail(cb)) >= 1n)));
    const xOp = (al_truthy(rightP) ? a0 : a1);
    const k = xaAirOptPow2Exp((al_truthy(rightP) ? tail(cb) : tail(ca)));
    const nins = xaAirMkInst(dsts, "l.shl", [xOp, [sym("imm-i"), k]], facts, isrc, attrs);
    const isT0 = ((k >= 3n) ? true : xaAirOptLOpTag0P(xOp, tag0M));
    const ntag0 = (al_truthy(isT0) ? mapPut(tag0M, d0, true) : tag0M);
    const ndef = mapPut(defM, d0, [sym("shl"), xOp, k]);
    return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, ntag0, ci64M, cb1M, notB1M, ndef, subst, ext1, tmpId, xaAirOptLSrAcc(insts, i, nins, acc, chg, true), true);
  } else if ((!(xaAirOptLMatchMulK(opstr, a0, a1, ca, cb, defM, tag0M) === null))) {
    return xaAirOptLSrMulK(
      insts,
      i,
      n,
      valtbl,
      blocks,
      tag0M,
      ci64M,
      cb1M,
      notB1M,
      defM,
      subst,
      ext1,
      tmpId,
      acc,
      chg,
      d0,
      dsts,
      facts,
      isrc,
      attrs,
      xaAirOptLMatchMulK(opstr, a0, a1, ca, cb, defM, tag0M)
    );
  } else if ((!(xaAirOptLMatchBitReassoc(opstr, a0, a1, ca, cb, defM, tag0M) === null))) {
    const br = xaAirOptLMatchBitReassoc(opstr, a0, a1, ca, cb, defM, tag0M);
    const bk = head(br);
    const bx = nth(1n, br);
    const bv = nth(2n, br);
    if (al_eq(bk, sym("const"))) {
      const nins = xaAirMkInst(dsts, "l.add", [[sym("imm-i"), bv], [sym("imm-i"), 0n]], facts, isrc, attrs);
      return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, ((al_mod(bv, 8n) === 0n) ? mapPut(tag0M, d0, true) : tag0M), mapPut(ci64M, d0, bv), cb1M, notB1M, defM, mapPut(subst, d0, [sym("imm-i"), bv]), [(al_truthy(xaAirLFixnumFits(bv)) ? mapPut(fit61M, d0, true) : fit61M), allocM, fstore1], tmpId, xaAirOptLSrAcc(insts, i, nins, acc, chg, true), true);
    } else if (al_eq(bk, sym("copy"))) {
      const cr = xaAirOptLCopyToOp(d0, bx, "i64", valtbl, tag0M, ci64M, defM, fit61M, subst);
      return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, nth(1n, cr), nth(2n, cr), cb1M, notB1M, nth(3n, cr), nth(0n, cr), [nth(4n, cr), allocM, fstore1], tmpId, xaAirOptLSrAcc(insts, i, ins, acc, chg, true), true);
    } else {
      const nins = xaAirMkInst(dsts, opstr, [bx, [sym("imm-i"), bv]], facts, isrc, attrs);
      const ndef = xaAirOptLSrRecordBitDef(defM, d0, opstr, bx, [sym("imm-i"), bv], null, cons(true, bv), valtbl);
      const nt0 = (
        ((al_equal(opstr, "l.shl") && (bv >= 3n)) ||
          (al_equal(opstr, "l.and") && (al_mod(bv, 8n) === 0n)))
          ? mapPut(tag0M, d0, true)
          : tag0M
      );
      return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, nt0, ci64M, cb1M, notB1M, ndef, subst, ext1, tmpId, xaAirOptLSrAcc(insts, i, nins, acc, chg, true), true);
    }
  } else if ((!(xaAirOptLMatchCtzBit(opstr, a0, a1, defM, valtbl) === null))) {
    const cm = xaAirOptLMatchCtzBit(opstr, a0, a1, defM, valtbl);
    const wOp = tail(cm);
    const tr = xaAirOptFreshVar("_sr_bt_", tmpId, valtbl);
    const tv = head(tr);
    const i1 = xaAirMkInst(
      [[tv, "i64"]],
      (al_eq(head(cm), sym("set-low0")) ? "l.add" : "l.sub"),
      [wOp, [sym("imm-i"), 1n]],
      null,
      isrc,
      null
    );
    const i2 = xaAirMkInst(dsts, opstr, [wOp, [sym("var"), tv]], facts, isrc, attrs);
    const acc0 = (al_truthy(chg) ? acc : xaAirOptGvnPrefix(insts, 0n, i, null));
    return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, tag0M, ci64M, cb1M, notB1M, defM, subst, ext1, tail(tr), cons(i2, cons(i1, acc0)), true);
  } else {
    return xaAirOptLSrBinopFacts(insts, i, n, valtbl, blocks, tag0M, ci64M, cb1M, notB1M, defM, subst, ext1, tmpId, accKeep, nchgKeep, d0, opstr, fit61M, allocM, fstore1, a0, a1, ca, cb);
  }
}

/** Folds raw integer binops and applies algebraic identities and reassociation first. */
// local
function xaAirOptLSrBinop(insts: readonly unknown[], i: bigint, n: bigint, valtbl: unknown, blocks: unknown, tag0M: unknown, ci64M: unknown, cb1M: unknown, notB1M: unknown, defM: unknown, subst: unknown, ext1: unknown, tmpId: unknown, acc: unknown, chg: unknown, accKeep: unknown, nchgKeep: unknown, d0: unknown, dsts: unknown, opstr: unknown, args: unknown, facts: unknown, isrc: unknown, attrs: unknown, ins: unknown, fit61M: unknown, allocM: unknown, fstore1: unknown): unknown {
  const a0 = nth(0n, args);
  const a1 = nth(1n, args);
  const ca = xaAirOptLOpConstI64(a0, ci64M);
  const cb = xaAirOptLOpConstI64(a1, ci64M);
  const cfold = (((!(ca === null)) && (!(cb === null))) ? xaAirOptLEvalBin(opstr, tail(ca), tail(cb)) : null);
  const addRe = (
    ((cfold === null) && (al_equal(opstr, "l.add") || al_equal(opstr, "l.sub")))
      ? xaAirOptLMatchAddImm(opstr, a0, a1, ca, cb, defM)
      : null
  );
  if ((!(cfold === null))) {
    const rv = tail(cfold);
    const nins = xaAirMkInst(dsts, "l.add", [[sym("imm-i"), rv], [sym("imm-i"), 0n]], facts, isrc, attrs);
    const nsubst = mapPut(subst, d0, [sym("imm-i"), rv]);
    const nci64 = mapPut(ci64M, d0, rv);
    const ntag0 = ((al_mod(rv, 8n) === 0n) ? mapPut(tag0M, d0, true) : tag0M);
    const nfit = (al_truthy(xaAirLFixnumFits(rv)) ? mapPut(fit61M, d0, true) : fit61M);
    return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, ntag0, nci64, cb1M, notB1M, defM, nsubst, [nfit, allocM, fstore1], tmpId, xaAirOptLSrAcc(insts, i, nins, acc, chg, true), true);
  } else if (((al_equal(opstr, "l.mul") &&
      (((!(ca === null)) && (tail(ca) === 0n)) || ((!(cb === null)) && (tail(cb) === 0n)))) ||
    (al_equal(opstr, "l.and") &&
      (((!(ca === null)) && (tail(ca) === 0n)) || ((!(cb === null)) && (tail(cb) === 0n)))) ||
    ((al_equal(opstr, "l.sub") || al_equal(opstr, "l.xor")) &&
      al_eq(xaAirVOpTag(a0), sym("var")) &&
      al_eq(xaAirVOpTag(a1), sym("var")) &&
      al_equal(xaAirVOpArg1(a0), xaAirVOpArg1(a1))))) {
    const nins = xaAirMkInst(dsts, "l.add", [[sym("imm-i"), 0n], [sym("imm-i"), 0n]], facts, isrc, attrs);
    const nsubst = mapPut(subst, d0, [sym("imm-i"), 0n]);
    const nci64 = mapPut(ci64M, d0, 0n);
    const ntag0 = mapPut(tag0M, d0, true);
    const nfit = mapPut(fit61M, d0, true);
    return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, ntag0, nci64, cb1M, notB1M, defM, nsubst, [nfit, allocM, fstore1], tmpId, xaAirOptLSrAcc(insts, i, nins, acc, chg, true), true);
  } else if ((((al_equal(opstr, "l.add") ||
        al_equal(opstr, "l.sub") ||
        al_equal(opstr, "l.or") ||
        al_equal(opstr, "l.xor")) &&
      (!(cb === null)) &&
      (tail(cb) === 0n)) ||
    ((al_equal(opstr, "l.shl") || al_equal(opstr, "l.sar") || al_equal(opstr, "l.shr")) &&
      (!(cb === null)) &&
      al_truthy(xaAirLFixnumFits(tail(cb))) &&
      ((tail(cb) & 63n) === 0n)) ||
    (al_equal(opstr, "l.mul") && (!(cb === null)) && (tail(cb) === 1n)) ||
    (al_equal(opstr, "l.and") && (!(cb === null)) && (tail(cb) === -1n)) ||
    ((al_equal(opstr, "l.and") || al_equal(opstr, "l.or")) &&
      al_eq(xaAirVOpTag(a0), sym("var")) &&
      al_eq(xaAirVOpTag(a1), sym("var")) &&
      al_equal(xaAirVOpArg1(a0), xaAirVOpArg1(a1))))) {
    const cr = xaAirOptLCopyToOp(d0, a0, "i64", valtbl, tag0M, ci64M, defM, fit61M, subst);
    return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, nth(1n, cr), nth(2n, cr), cb1M, notB1M, nth(3n, cr), nth(0n, cr), [nth(4n, cr), allocM, fstore1], tmpId, xaAirOptLSrAcc(insts, i, ins, acc, chg, true), true);
  } else if ((((al_equal(opstr, "l.add") || al_equal(opstr, "l.or") || al_equal(opstr, "l.xor")) &&
      (!(ca === null)) &&
      (tail(ca) === 0n)) ||
    (al_equal(opstr, "l.mul") && (!(ca === null)) && (tail(ca) === 1n)) ||
    (al_equal(opstr, "l.and") && (!(ca === null)) && (tail(ca) === -1n)))) {
    const cr = xaAirOptLCopyToOp(d0, a1, "i64", valtbl, tag0M, ci64M, defM, fit61M, subst);
    return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, nth(1n, cr), nth(2n, cr), cb1M, notB1M, nth(3n, cr), nth(0n, cr), [nth(4n, cr), allocM, fstore1], tmpId, xaAirOptLSrAcc(insts, i, ins, acc, chg, true), true);
  } else if ((!(addRe === null))) {
    const xOp = nth(0n, addRe);
    const comb = nth(1n, addRe);
    if ((comb === 0n)) {
      const cr = xaAirOptLCopyToOp(d0, xOp, "i64", valtbl, tag0M, ci64M, defM, fit61M, subst);
      return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, nth(1n, cr), nth(2n, cr), cb1M, notB1M, nth(3n, cr), nth(0n, cr), [nth(4n, cr), allocM, fstore1], tmpId, xaAirOptLSrAcc(insts, i, ins, acc, chg, true), true);
    } else {
      const useSub = (al_bool((comb < 0n)) && al_bool((comb >= -2147483647n)));
      const nins = (
        al_truthy(useSub)
          ? xaAirMkInst(dsts, "l.sub", [xOp, [sym("imm-i"), (0n - comb)]], facts, isrc, attrs)
          : xaAirMkInst(dsts, "l.add", [xOp, [sym("imm-i"), comb]], facts, isrc, attrs)
      );
      const isT0 = (al_truthy(xaAirOptLOpTag0P(xOp, tag0M)) ? al_bool((al_mod(comb, 8n) === 0n)) : null);
      const ntag0 = (al_truthy(isT0) ? mapPut(tag0M, d0, true) : tag0M);
      const ndef = mapPut(defM, d0, [sym("add-imm"), xOp, comb]);
      return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, ntag0, ci64M, cb1M, notB1M, ndef, subst, ext1, tmpId, xaAirOptLSrAcc(insts, i, nins, acc, chg, true), true);
    }
  } else {
    return xaAirOptLSrBinopBits(insts, i, n, valtbl, blocks, tag0M, ci64M, cb1M, notB1M, defM, subst, ext1, tmpId, acc, chg, accKeep, nchgKeep, d0, dsts, opstr, facts, isrc, attrs, ins, fit61M, allocM, fstore1, a0, a1, ca, cb);
  }
}

/** Folds integer comparisons and tracks direct or negated b1 equivalents. */
// local
function xaAirOptLSrCompare(insts: readonly unknown[], i: bigint, n: bigint, valtbl: unknown, blocks: unknown, tag0M: unknown, ci64M: unknown, cb1M: unknown, notB1M: unknown, defM: unknown, subst: unknown, ext1: unknown, tmpId: unknown, acc: unknown, chg: unknown, accKeep: unknown, nchgKeep: unknown, d0: unknown, dsts: unknown, opstr: unknown, args: unknown, isrc: unknown, attrs: unknown, ins: unknown, fit61M: unknown): unknown {
  const a0 = nth(0n, args);
  const a1 = nth(1n, args);
  const ca = xaAirOptLOpConstI64(a0, ci64M);
  const cb = xaAirOptLOpConstI64(a1, ci64M);
  const res = ((al_eq(xaAirVOpTag(a0), sym("var")) &&
    al_eq(xaAirVOpTag(a1), sym("var")) &&
    al_equal(xaAirVOpArg1(a0), xaAirVOpArg1(a1))) ? xaAirOptLSameCmpTruth(opstr) : (((!(ca === null)) &&
    (!(cb === null)) &&
    al_truthy(xaAirLFixnumFits(tail(ca))) &&
    al_truthy(xaAirLFixnumFits(tail(cb)))) ? xaAirOptLEvalCmp(opstr, tail(ca), tail(cb)) : null));
  if ((!(res === null))) {
    const truth = tail(res);
    const nins = xaAirOptLB1FoldInst(dsts, isrc, attrs, truth);
    return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, tag0M, ci64M, mapPut(cb1M, d0, (al_truthy(truth) ? sym("true") : sym("false"))), notB1M, defM, subst, ext1, tmpId, xaAirOptLSrAcc(insts, i, nins, acc, chg, true), true);
  } else {
    const zb = xaAirOptLMatchZextB1(opstr, a0, a1, ca, cb, defM);
    const eq7v = ((zb === null) ? xaAirOptMatchEq7Var(opstr, args) : null);
    const vb = ((eq7v === null) ? null : (defM.get(eq7v) ?? null));
    const selOp = (
      ((!(vb === null)) &&
        al_eq(head(vb), sym("val-bits")) &&
        al_eq(xaAirVOpTag(nth(1n, vb)), sym("var")))
        ? (defM.get(xaAirVOpArg1(nth(1n, vb))) ?? null)
        : null
    );
    const shl3R = (
      ((zb === null) && (selOp === null) && (al_len(opstr) === 4n) && defM.has("!s3!"))
        ? xaAirOptLSrCmpShl3(opstr, a0, a1, ca, cb, attrs, defM, fit61M, valtbl, blocks)
        : null
    );
    const defM1 = (pairp(shl3R) ? head(shl3R) : defM);
    const shl3 = (pairp(shl3R) ? tail(shl3R) : null);
    if ((pairp(zb) && al_truthy(tail(zb)))) {
      return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, tag0M, ci64M, cb1M, notB1M, defM, mapPut(subst, d0, head(zb)), ext1, tmpId, xaAirOptLSrAcc(insts, i, ins, acc, chg, true), true);
    } else if (pairp(zb)) {
      return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, tag0M, ci64M, cb1M, mapPut(notB1M, d0, head(zb)), defM, subst, ext1, tmpId, accKeep, nchgKeep);
    } else if (((!(selOp === null)) &&
      al_eq(head(selOp), sym("select-bool")) &&
      al_eq(xaAirVOpTag(nth(1n, selOp)), sym("var")))) {
      const flagOp = nth(1n, selOp);
      const tIsNil = nth(2n, selOp);
      const isEq = al_equal(opstr, "l.eq");
      if (al_eq(isEq, tIsNil)) {
        const cr = xaAirOptLCopyToOp(d0, flagOp, "b1", valtbl, tag0M, ci64M, defM, fit61M, subst);
        return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, nth(1n, cr), nth(2n, cr), cb1M, notB1M, nth(3n, cr), nth(0n, cr), ext1, tmpId, xaAirOptLSrAcc(insts, i, ins, acc, chg, true), true);
      } else {
        return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, tag0M, ci64M, cb1M, mapPut(notB1M, d0, flagOp), defM, subst, ext1, tmpId, accKeep, nchgKeep);
      }
    } else if ((pairp(shl3) && al_eq(head(shl3), sym("const")))) {
      return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, tag0M, ci64M, mapPut(cb1M, d0, (al_truthy(tail(shl3)) ? sym("true") : sym("false"))), notB1M, defM1, subst, ext1, tmpId, xaAirOptLSrAcc(insts, i, xaAirOptLB1FoldInst(dsts, isrc, null, tail(shl3)), acc, chg, true), true);
    } else if ((pairp(shl3) && al_eq(head(shl3), sym("cmp")))) {
      return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, tag0M, ci64M, cb1M, notB1M, defM1, subst, ext1, tmpId, xaAirOptLSrAcc(insts, i, xaAirMkInst(dsts, nth(1n, shl3), [nth(2n, shl3), nth(3n, shl3)], null, isrc, null), acc, chg, true), true);
    } else {
      return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, tag0M, ci64M, cb1M, notB1M, defM1, subst, ext1, tmpId, accKeep, nchgKeep);
    }
  }
}

/** Eliminates constant selects or records boolean and fit61 facts about their arms. */
// local
function xaAirOptLSrSelect(insts: readonly unknown[], i: bigint, n: bigint, valtbl: unknown, blocks: unknown, tag0M: unknown, ci64M: unknown, cb1M: unknown, notB1M: unknown, defM: unknown, subst: unknown, ext1: unknown, tmpId: unknown, acc: unknown, chg: unknown, accKeep: unknown, nchgKeep: unknown, d0: unknown, dsts: unknown, args: unknown, ins: unknown, fit61M: unknown, allocM: unknown, fstore1: unknown): unknown {
  const cOp = nth(0n, args);
  const cv = (al_eq(xaAirVOpTag(cOp), sym("var")) ? (cb1M.get(xaAirVOpArg1(cOp)) ?? null) : null);
  if ((!(cv === null))) {
    const arm = (al_eq(cv, sym("true")) ? nth(1n, args) : nth(2n, args));
    const cr = xaAirOptLCopyToOp(d0, arm, al_str(xaAirVDstType(head(dsts))), valtbl, tag0M, ci64M, defM, fit61M, subst);
    return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, nth(1n, cr), nth(2n, cr), cb1M, notB1M, nth(3n, cr), nth(0n, cr), [nth(4n, cr), allocM, fstore1], tmpId, xaAirOptLSrAcc(insts, i, ins, acc, chg, true), true);
  } else {
    const tk = xaAirOptValKind(nth(1n, args), defM);
    const fk = xaAirOptValKind(nth(2n, args), defM);
    const ndef = (
      ((!(tk === null)) && (!(fk === null)) && (!(al_eq(tk, fk))))
        ? mapPut(defM, d0, [sym("select-bool"), cOp, al_eq(tk, sym("k-nil"))])
        : defM
    );
    const nfit = (
      (al_equal(al_str(xaAirVDstType(head(dsts))), "i64") &&
        al_truthy(xaAirOptLOpFit61P(nth(1n, args), fit61M, valtbl)) &&
        al_truthy(xaAirOptLOpFit61P(nth(2n, args), fit61M, valtbl)))
        ? mapPut(fit61M, d0, true)
        : fit61M
    );
    const next = (al_eq(nfit, fit61M) ? ext1 : [nfit, allocM, fstore1]);
    return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, tag0M, ci64M, cb1M, notB1M, ndef, subst, next, tmpId, accKeep, nchgKeep);
  }
}

/** Folds zero-extended b1 constants and tracks the width of narrow extensions. */
// local
function xaAirOptLSrZext(insts: readonly unknown[], i: bigint, n: bigint, valtbl: unknown, blocks: unknown, tag0M: unknown, ci64M: unknown, cb1M: unknown, notB1M: unknown, defM: unknown, subst: unknown, ext1: unknown, tmpId: unknown, acc: unknown, chg: unknown, accKeep: unknown, nchgKeep: unknown, d0: unknown, dsts: unknown, args: unknown, facts: unknown, isrc: unknown, attrs: unknown, fit61M: unknown, allocM: unknown, fstore1: unknown): unknown {
  const sOp = (al_eq(xaAirVOpTag(head(args)), sym("imm-type")) ? nth(1n, args) : head(args));
  const cv = (
    ((!(sOp === null)) && al_eq(xaAirVOpTag(sOp), sym("var")))
      ? (cb1M.get(xaAirVOpArg1(sOp)) ?? null)
      : null
  );
  if ((cv === null)) {
    const sty = ((sOp === null) ? null : al_str(xaAirVOpType(sOp, valtbl)));
    const isSmall = (al_equal(sty, "b1") || (al_equal(sty, "i8") || (al_equal(sty, "i16") || al_equal(sty, "i32"))));
    const nfit = (al_truthy(isSmall) ? mapPut(fit61M, d0, true) : fit61M);
    const ndef = (
      (al_equal(sty, "b1") && al_eq(xaAirVOpTag(sOp), sym("var")))
        ? mapPut(defM, d0, [sym("zext-b1"), sOp])
        : defM
    );
    const next = (al_eq(nfit, fit61M) ? ext1 : [nfit, allocM, fstore1]);
    return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, tag0M, ci64M, cb1M, notB1M, ndef, subst, next, tmpId, accKeep, nchgKeep);
  } else {
    const rv = (al_eq(cv, sym("true")) ? 1n : 0n);
    const nins = xaAirMkInst(dsts, "l.add", [[sym("imm-i"), rv], [sym("imm-i"), 0n]], facts, isrc, attrs);
    const nsubst = mapPut(subst, d0, [sym("imm-i"), rv]);
    const nci64 = mapPut(ci64M, d0, rv);
    const nfit = mapPut(fit61M, d0, true);
    return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, tag0M, nci64, cb1M, notB1M, defM, nsubst, [nfit, allocM, fstore1], tmpId, xaAirOptLSrAcc(insts, i, nins, acc, chg, true), true);
  }
}

/** Marks narrow sign extensions as fitting within a signed fixnum. */
// local
function xaAirOptLSrSext(insts: readonly unknown[], i: bigint, n: bigint, valtbl: unknown, blocks: unknown, tag0M: unknown, ci64M: unknown, cb1M: unknown, notB1M: unknown, defM: unknown, subst: unknown, ext1: unknown, tmpId: unknown, accKeep: unknown, nchgKeep: unknown, d0: unknown, args: unknown, fit61M: unknown, allocM: unknown, fstore1: unknown): unknown {
  const sOp = (al_eq(xaAirVOpTag(head(args)), sym("imm-type")) ? nth(1n, args) : head(args));
  const sty = ((sOp === null) ? null : al_str(xaAirVOpType(sOp, valtbl)));
  const isSmall = (al_equal(sty, "i8") || (al_equal(sty, "i16") || al_equal(sty, "i32")));
  const nfit = (al_truthy(isSmall) ? mapPut(fit61M, d0, true) : fit61M);
  const next = (al_eq(nfit, fit61M) ? ext1 : [nfit, allocM, fstore1]);
  return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, tag0M, ci64M, cb1M, notB1M, defM, subst, next, tmpId, accKeep, nchgKeep);
}

/** Inverts br targets when branching on a tracked negated b1, then folds constant branches into jumps. */
export function xaAirOptLSrTerm(term: unknown, notB1M: unknown, cb1M: unknown): unknown {
  const t1 = (
    ((!(term === null)) && al_equal(al_str(xaAirTermOp(term)), "br") && (al_len(notB1M) > 0n))
      ? (() => {
        const args = xaAirTermArgs(term);
        const cOp = nth(0n, args);
        if (al_eq(xaAirVOpTag(cOp), sym("var"))) {
          const origC = (notB1M.get(xaAirVOpArg1(cOp)) ?? null);
          if ((origC === null)) {
            return term;
          } else {
            return xaAirMkTerm("br", [origC, nth(2n, args), nth(1n, args)], xaAirTermSrc(term), xaAirTermAttrs(term));
          }
        } else {
          return term;
        }
      })()
      : term
  );
  return xaAirOptCfoldTerm(t1, cb1M);
}

/** Drives AIR-L strength reduction across blocks in RPO order while keeping alloc/fstore tracking block-local. */
export function xaAirOptLSrRpoLoop(rpo: unknown, blocks: unknown, valtbl: unknown, tag0M: unknown, ci64M: unknown, cb1M: unknown, notB1M: unknown, defM: unknown, fit61M: unknown, subst: unknown, tmpId: unknown, blksM: unknown, cfgChg: unknown, hasHcase: unknown): unknown {
  if ((rpo === null)) {
    return [subst, blksM, cfgChg, hasHcase];
  } else {
    const b = head(rpo);
    const blk = al_vec_ref(blocks, b);
    const bname = xaAirBlkName(blk);
    const bparams = xaAirBlkParams(blk);
    const insts = xaAirBlkInsts(blk);
    const origTerm = xaAirBlkTerm(blk);
    const battrs = xaAirBlkAttrs(blk);
    const ir = xaAirOptLSrInsts(insts, 0n, al_len(insts), valtbl, blocks, tag0M, ci64M, cb1M, notB1M, defM, subst, [fit61M, null, null], tmpId, null, null);
    const ir1 = tail(ir);
    const nt0 = head(ir1);
    const ir2 = tail(ir1);
    const nci = head(ir2);
    const ir3 = tail(ir2);
    const ncb1 = head(ir3);
    const ir4 = tail(ir3);
    const nnotb1 = head(ir4);
    const ir5 = tail(ir4);
    const ndef = head(ir5);
    const ir6 = tail(ir5);
    const nsubst = head(ir6);
    const ir7 = tail(ir6);
    const nfit = head(ir7);
    const ir8 = tail(ir7);
    const ntmp = head(ir8);
    const ir9 = tail(ir8);
    const ichg = head(ir9);
    const nhcase = (al_truthy(hasHcase) ? hasHcase : head(tail(ir9)));
    const term0 = ((al_len(nsubst) === 0n) ? origTerm : xaAirOptSubstTerm(origTerm, nsubst));
    const nterm = xaAirOptLSrTerm(term0, nnotb1, ncb1);
    const tchg = al_bool((!(al_eq(nterm, term0))));
    const bchg = (al_truthy(ichg) ? ichg : al_bool((!(al_eq(nterm, origTerm)))));
    const nblksM = (
      al_truthy(bchg)
        ? mapPut(blksM, b, xaAirMkBlk(b, bname, bparams, nth(0n, ir), nterm, battrs))
        : blksM
    );
    return xaAirOptLSrRpoLoop(tail(rpo), blocks, valtbl, nt0, nci, ncb1, nnotb1, ndef, nfit, nsubst, ntmp, nblksM, (al_truthy(cfgChg) ? cfgChg : tchg), nhcase);
  }
}

/**
 * Runs AIR-L strength reduction with a precomputed has-hnd flag so RPO avoids re-scanning handler attrs.
 * Returns (blocks changed rpo-pair has-hcase).
 */
export function xaAirOptLSrWithRpoOpt(blocks: unknown, valtbl: unknown, blkidx: unknown, hasHnd: unknown): unknown {
  const nb = al_len(blocks);
  if ((nb <= 0n)) {
    return [blocks, null, null, null];
  } else {
    const rpoPair = (
      (nb === 1n)
        ? cons([0n], mapPut(new Map(), 0n, 0n))
        : xaAirOptBlksRpoOpt(blocks, blkidx, hasHnd)
    );
    const rpo = head(rpoPair);
    const rr = xaAirOptLSrRpoLoop(rpo, blocks, valtbl, new Map(), new Map(), new Map(), new Map(), new Map(), new Map(), new Map(), 0n, new Map(), null, null);
    const subst = nth(0n, rr);
    const blksM = nth(1n, rr);
    const cfgChg = nth(2n, rr);
    const hasHcase = nth(3n, rr);
    if (((al_len(blksM) === 0n) && (al_len(subst) === 0n))) {
      return [blocks, null, rpoPair, hasHcase];
    } else {
      const blks0 = ((al_len(blksM) === 0n) ? blocks : xaAirOptHMergeBlks(blocks, 0n, nb, blksM, null));
      const allVis = al_bool((xaAirOptRnCount(tail(rpoPair)) === nb));
      const blks1 = (
        ((al_len(subst) === 0n) || al_truthy(allVis))
          ? blks0
          : xaAirOptApplySubstBlks(blks0, 0n, al_len(blks0), subst, null)
      );
      return [blks1, true, (al_truthy(cfgChg) ? null : rpoPair), hasHcase];
    }
  }
}

/** Runs AIR-L strength reduction over a block vector, merges edited blocks, and applies deferred substitutions. */
export function xaAirOptLSrWithRpo(blocks: unknown, valtbl: unknown, blkidx: unknown): unknown {
  const nb = al_len(blocks);
  return xaAirOptLSrWithRpoOpt(blocks, valtbl, blkidx, ((nb <= 1n) ? null : xaAirOptHasHandlerP(blocks, 0n, nb)));
}

/** Runs AIR-L strength reduction and algebraic simplification over raw block arrays, returning `(blocks . changed-p)`. */
export function xaAirOptLSrCore(blocks: unknown, valtbl: unknown, blkidx: unknown): unknown {
  const sr = xaAirOptLSrWithRpo(blocks, valtbl, blkidx);
  return cons(nth(0n, sr), nth(1n, sr));
}

/** Standalone AIR-L strength-reduction and algebraic-simplification pass on a function. */
export function xaAirOptLSr(fn: unknown): unknown {
  const sr = xaAirOptLSrCore(xaAirFnBlocks(fn), xaAirFnValtbl(fn), xaAirFnBlkidx(fn));
  if ((tail(sr) === null)) {
    return fn;
  } else {
    return xaAirOptRebuildFn(fn, head(sr));
  }
}

/**
 * Allocation Coalescing (straight-line barrier-free runs, total <= YOUNG_MAX=32768)
 * Extracts the constant 8-byte-aligned size (8..YOUNG_MAX) of an l.alloc eligible for coalescing, or -1.
 */
export function xaAirOptLConstAllocSize(ins: unknown): unknown {
  const op = xaAirInstOp(ins);
  if (al_equal((stringp(op) ? op : al_str(op)), "l.alloc")) {
    const args = xaAirInstArgs(ins);
    if ((pairp(args) &&
      pairp(tail(args)) &&
      al_eq(xaAirVOpTag(nth(0n, args)), sym("imm-i")) &&
      al_eq(xaAirVOpTag(nth(1n, args)), sym("imm-i")))) {
      const sz = xaAirVOpArg1(nth(0n, args));
      if (((sz >= 8n) && (sz <= xaAirYoungMax()) && (al_mod(sz, 8n) === 0n))) {
        return sz;
      } else {
        return -1n;
      }
    } else {
      return -1n;
    }
  } else {
    return -1n;
  }
}

/** Identifies instructions that may GC, trap, call, or write-barrier, terminating an allocation-coalescing run. */
export function xaAirOptLCoalesceBarrierP(ins: unknown): unknown {
  const op = xaAirInstOp(ins);
  const opstr = al_str(op);
  const info = xaAirOpInfo(op);
  if ((info === null)) {
    return true;
  } else {
    const flags = xaAirVOpFlags(info);
    const eff = xaAirOptInstEffWithInfo(ins, info);
    return (
      (!((eff & 508n) === 0n))
        ? true
        : (
          (!((flags & 1001n) === 0n))
            ? true
            : al_or(
              xaAirVAnyCallOpP(opstr),
              () => (
                al_equal(opstr, "h.mv.call") ||
                (
                  al_equal(opstr, "l.alloc") ||
                  (
                    al_equal(opstr, "l.alloc.fill") ||
                    (
                      al_equal(opstr, "l.store.wb") ||
                      (
                        al_equal(opstr, "l.memcpy") ||
                        (
                          al_equal(opstr, "l.memset") ||
                          (
                            al_equal(opstr, "l.tc.store") ||
                            (
                              al_equal(opstr, "l.sys") ||
                              (
                                al_equal(opstr, "h.arena.enter") ||
                                (
                                  al_equal(opstr, "h.arena.exit") ||
                                  (
                                    al_equal(opstr, "h.catch.enter") ||
                                    (al_equal(opstr, "h.catch.exit") || al_equal(opstr, "h.fuel"))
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
}

/** Strips prior alloc-batch-total and alloc-batch-member attributes so coalescing annotation stays idempotent. */
export function xaAirOptLStripBatchAttrs(attrs: unknown): unknown {
  return xaAirOptAttrsDel(xaAirOptAttrsDel(attrs, "alloc-batch-total"), "alloc-batch-member");
}

/** Clears stale allocation-coalescing attributes from an l.alloc instruction before re-marking. */
export function xaAirOptLClearBatchInst(ins: unknown): unknown {
  if (al_equal(al_str(xaAirInstOp(ins)), "l.alloc")) {
    return xaAirMkInst(
      xaAirInstDsts(ins),
      xaAirInstOp(ins),
      xaAirInstArgs(ins),
      xaAirInstFacts(ins),
      xaAirInstSrc(ins),
      xaAirOptLStripBatchAttrs(xaAirInstAttrs(ins))
    );
  } else {
    return ins;
  }
}

/** Rewrites a block's instructions to stamp coalesced l.alloc leaders with alloc-batch-total and followers with alloc-batch-member. */
export function xaAirOptLMarkBatchInsts(insts: unknown, i: unknown, n: unknown, batchMap: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return xaAirListToVec(reverse(acc));
  } else {
    const ins = xaAirOptLClearBatchInst(al_vec_ref(insts, i));
    const bval = (batchMap.get(i) ?? null);
    const nins = (
      (bval === null)
        ? ins
        : (() => {
          const nattrs = (
            al_eq(bval, sym("member"))
              ? xaAirOptAttrsSet(xaAirInstAttrs(ins), "alloc-batch-member", true)
              : xaAirOptAttrsSet(xaAirInstAttrs(ins), "alloc-batch-total", bval)
          );
          return xaAirMkInst(
            xaAirInstDsts(ins),
            xaAirInstOp(ins),
            xaAirInstArgs(ins),
            xaAirInstFacts(ins),
            xaAirInstSrc(ins),
            nattrs
          );
        })()
    );
    return xaAirOptLMarkBatchInsts(insts, al_wrap((i + 1n)), n, batchMap, cons(nins, acc));
  }
}

/** Records a completed run of 2+ barrier-free l.alloc instructions into the batch-annotation map. */
export function xaAirOptLFlushBatch(leaderIdx: unknown, members: unknown, total: unknown, batchMap: unknown): unknown {
  if (((leaderIdx < 0n) || (members === null))) {
    return batchMap;
  } else {
    return xaAirOptLFlushMembers(members, mapPut(((batchMap === null) ? new Map() : batchMap), leaderIdx, total));
  }
}

/** Marks every follower instruction index of a coalesced allocation batch as 'member. */
export function xaAirOptLFlushMembers(members: unknown, batchMap: unknown): unknown {
  if ((members === null)) {
    return batchMap;
  } else {
    return xaAirOptLFlushMembers(tail(members), mapPut(batchMap, head(members), sym("member")));
  }
}

/** Scans a block linearly to partition barrier-free constant l.alloc runs whose total size fits in YOUNG_MAX. */
export function xaAirOptLScanCoalesce(insts: unknown, i: unknown, n: unknown, leaderIdx: unknown, members: unknown, total: unknown, batchMap: unknown): unknown {
  if ((i >= n)) {
    return xaAirOptLFlushBatch(leaderIdx, members, total, batchMap);
  } else {
    const ins = al_vec_ref(insts, i);
    const sz = xaAirOptLConstAllocSize(ins);
    if ((sz > 0n)) {
      if (((leaderIdx >= 0n) && ((total + sz) <= xaAirYoungMax()))) {
        return xaAirOptLScanCoalesce(insts, al_wrap((i + 1n)), n, leaderIdx, cons(i, members), (total + sz), batchMap);
      } else {
        const bm1 = xaAirOptLFlushBatch(leaderIdx, members, total, batchMap);
        return xaAirOptLScanCoalesce(insts, al_wrap((i + 1n)), n, i, null, sz, bm1);
      }
    } else if (((leaderIdx >= 0n) && al_truthy(xaAirOptLCoalesceBarrierP(ins)))) {
      const bm1 = xaAirOptLFlushBatch(leaderIdx, members, total, batchMap);
      return xaAirOptLScanCoalesce(insts, al_wrap((i + 1n)), n, -1n, null, 0n, bm1);
    } else {
      return xaAirOptLScanCoalesce(insts, al_wrap((i + 1n)), n, leaderIdx, members, total, batchMap);
    }
  }
}

/** Annotates coalesced allocation batches within a single basic block. */
export function xaAirOptLCoalesceBlk(blk: unknown): unknown {
  const insts = xaAirBlkInsts(blk);
  const n = al_len(insts);
  if ((n < 2n)) {
    return cons(blk, null);
  } else {
    const bm = xaAirOptLScanCoalesce(insts, 0n, n, -1n, null, 0n, null);
    if ((bm === null)) {
      return cons(blk, null);
    } else {
      const ninsts = xaAirOptLMarkBatchInsts(insts, 0n, n, bm, null);
      return cons(
        xaAirMkBlk(
          xaAirBlkId(blk),
          xaAirBlkName(blk),
          xaAirBlkParams(blk),
          ninsts,
          xaAirBlkTerm(blk),
          xaAirBlkAttrs(blk)
        ),
        true
      );
    }
  }
}

/** Runs allocation-coalescing batch annotation across every block in a block vector. */
export function xaAirOptLCoalesceBlks(blocks: unknown, b: unknown, nb: unknown, acc: unknown, changed: unknown): unknown {
  if ((b >= nb)) {
    if ((changed === null)) {
      return cons(blocks, null);
    } else {
      return cons(xaAirListToVec(reverse(acc)), true);
    }
  } else {
    const br = xaAirOptLCoalesceBlk(al_vec_ref(blocks, b));
    return xaAirOptLCoalesceBlks(blocks, al_wrap((b + 1n)), nb, cons(head(br), acc), (al_truthy(changed) ? changed : tail(br)));
  }
}

/** Standalone AIR-L allocation-coalescing pass on a function (preserves valtbl/valord/blkidx). */
export function xaAirOptLCoalesce(fn: unknown): unknown {
  const blocks = xaAirFnBlocks(fn);
  const cr = xaAirOptLCoalesceBlks(blocks, 0n, al_len(blocks), null, null);
  if ((tail(cr) === null)) {
    return fn;
  } else {
    return xaAirMkFn(
      xaAirFnName(fn),
      xaAirFnParams(fn),
      xaAirFnRets(fn),
      xaAirFnEffects(fn),
      xaAirFnCaps(fn),
      head(cr),
      xaAirFnValtbl(fn),
      xaAirFnValord(fn),
      xaAirFnBlkidx(fn),
      xaAirFnAttrs(fn)
    );
  }
}

/**
 * L-level Jump Threading, Unreachable Block Pruning & Effect-Safe DCE
 * Detects an empty, parameterless, non-entry/non-handler/non-loop-header jump-only block and returns its target 'blk-ref.
 */
export function xaAirOptLPassthruTarget(blk: unknown): unknown {
  const bparams = xaAirBlkParams(blk);
  const binsts = xaAirBlkInsts(blk);
  if (((xaAirBlkId(blk) === 0n) || pairp(bparams) || (!(al_len(binsts) === 0n)))) {
    return null;
  } else {
    const term = xaAirBlkTerm(blk);
    const battrs = xaAirBlkAttrs(blk);
    const targs = ((term === null) ? null : xaAirTermArgs(term));
    if (((!(term === null)) &&
      al_truthy((() => {
        const top = xaAirTermOp(term);
        return al_equal((stringp(top) ? top : al_str(top)), "jump");
      })()) &&
      pairp(targs) &&
      (!(al_truthy(xaAirOptTagsHasP(battrs, "handler")))) &&
      (!(al_truthy(xaAirOptTagsHasP(battrs, "loop-header")))))) {
      const tgt = head(targs);
      if ((al_eq(xaAirVOpTag(tgt), sym("blk-ref")) && (!(al_equal(xaAirVOpArg1(tgt), xaAirBlkName(blk)))))) {
        return tgt;
      } else {
        return null;
      }
    } else {
      return null;
    }
  }
}

/** Finds a branch-join shape and its required single-use names before scanning any uses. */
export function xaAirOptLCbrCandidate(blk: unknown): unknown {
  const bparams = xaAirBlkParams(blk);
  const insts = xaAirBlkInsts(blk);
  if (((xaAirBlkId(blk) === 0n) || (!pairp(bparams)) || pairp(tail(bparams)) || (al_len(insts) > 2n))) {
    return null;
  } else {
    const bname = xaAirBlkName(blk);
    const battrs = xaAirBlkAttrs(blk);
    const term = xaAirBlkTerm(blk);
    if (((!(term === null)) &&
      al_truthy((() => {
        const top = xaAirTermOp(term);
        return al_equal((stringp(top) ? top : al_str(top)), "br");
      })()) &&
      pairp(xaAirTermArgs(term)) &&
      pairp(tail(xaAirTermArgs(term))) &&
      pairp(tail(tail(xaAirTermArgs(term)))) &&
      (!(al_truthy(xaAirOptTagsHasP(battrs, "handler")))) &&
      (!(al_truthy(xaAirOptTagsHasP(battrs, "loop-header")))))) {
      const targs = xaAirTermArgs(term);
      const cOp = nth(0n, targs);
      const tRef = nth(1n, targs);
      const fRef = nth(2n, targs);
      if ((al_eq(xaAirVOpTag(cOp), sym("var")) &&
        al_eq(xaAirVOpTag(tRef), sym("blk-ref")) &&
        al_eq(xaAirVOpTag(fRef), sym("blk-ref")) &&
        (!(al_equal(xaAirVOpArg1(tRef), bname))) &&
        (!(al_equal(xaAirVOpArg1(fRef), bname))))) {
        const p = xaAirVParamName(head(bparams));
        const pty = al_str(xaAirVParamType(head(bparams)));
        const cname = xaAirVOpArg1(cOp);
        const ni = al_len(insts);
        if (((ni === 0n) && al_equal(pty, "b1") && al_equal(cname, p))) {
          return cons([sym("b1-direct"), tRef, fRef], [p]);
        } else if (((ni === 2n) && al_equal(pty, "val"))) {
          const i0 = al_vec_ref(insts, 0n);
          const i1 = al_vec_ref(insts, 1n);
          const d0s = xaAirInstDsts(i0);
          const d1s = xaAirInstDsts(i1);
          if ((al_equal(al_str(xaAirInstOp(i0)), "l.val.bits") &&
            pairp(d0s) &&
            (tail(d0s) === null) &&
            al_equal(al_str(xaAirVDstType(head(d0s))), "i64") &&
            al_equal(xaAirInstArgs(i0), [[sym("var"), p]]) &&
            pairp(d1s) &&
            (tail(d1s) === null) &&
            al_equal(xaAirVDstName(head(d1s)), cname))) {
            const v1 = xaAirVDstName(head(d0s));
            const op1 = al_str(xaAirInstOp(i1));
            const eq7v = xaAirOptMatchEq7Var(op1, xaAirInstArgs(i1));
            if (al_equal(eq7v, v1)) {
              return cons([(al_equal(op1, "l.eq") ? sym("val-is-nil") : sym("val-not-nil")), tRef, fRef], [p, v1, cname]);
            } else {
              return null;
            }
          } else {
            return null;
          }
        } else {
          return null;
        }
      } else {
        return null;
      }
    } else {
      return null;
    }
  }
}

/** Tests only the SSA names whose single-use status matters for a threading candidate. */
export function xaAirOptLCbrSingleUsesP(names: unknown, usesM: unknown): unknown {
  return (
    (names === null)
      ? true
      : (
        al_equal((usesM.get(head(names)) ?? null), 1n)
          ? xaAirOptLCbrSingleUsesP(tail(names), usesM)
          : null
      )
  );
}

/** Shares a whole-function use count lazily across the structurally eligible branch joins. */
export function xaAirOptLBuildPtCbrMaps(blocks: unknown, b: unknown, nb: unknown, usesM: unknown, ptM: unknown, cbrM: unknown): unknown {
  if ((b >= nb)) {
    return cons(ptM, cbrM);
  } else {
    const blk = al_vec_ref(blocks, b);
    const bname = xaAirBlkName(blk);
    const pt = xaAirOptLPassthruTarget(blk);
    const npt = ((pt === null) ? ptM : mapPut(ptM, bname, pt));
    const cand = ((pt === null) ? xaAirOptLCbrCandidate(blk) : null);
    const nu = (
      ((!(cand === null)) && (usesM === null))
        ? xaAirOptCountUsesBlks(blocks, 0n, nb, new Map())
        : usesM
    );
    const ncbr = (
      ((!(cand === null)) && al_truthy(xaAirOptLCbrSingleUsesP(tail(cand), nu)))
        ? mapPut(cbrM, bname, head(cand))
        : cbrM
    );
    return xaAirOptLBuildPtCbrMaps(blocks, al_wrap((b + 1n)), nb, nu, npt, ncbr);
  }
}

/**
 * First pass of xa-air-opt-l-pt-cbr-maps: the passthrough map plus the threading candidates in block order, each
 * `(bname shape . names)`, with `want` giving every candidate name a distinct counter slot below `nw`.
 * Returns `(pt-m cands-rev want nw)`.
 */
export function xaAirOptLPtCbrScan(blocks: unknown, b: unknown, nb: unknown, ptM: unknown, cands: unknown, want: unknown, nw: bigint): unknown {
  if ((b >= nb)) {
    return [ptM, cands, want, nw];
  } else {
    const blk = al_vec_ref(blocks, b);
    const bname = xaAirBlkName(blk);
    const pt = xaAirOptLPassthruTarget(blk);
    const cand = ((pt === null) ? xaAirOptLCbrCandidate(blk) : null);
    if ((!(pt === null))) {
      return xaAirOptLPtCbrScan(blocks, al_wrap((b + 1n)), nb, mapPut(ptM, bname, pt), cands, want, nw);
    } else if ((cand === null)) {
      return xaAirOptLPtCbrScan(blocks, al_wrap((b + 1n)), nb, ptM, cands, want, nw);
    } else {
      const wr = xaAirOptLCbrWantNames(tail(cand), want, nw);
      return xaAirOptLPtCbrScan(blocks, al_wrap((b + 1n)), nb, ptM, cons(cons(bname, cand), cands), head(wr), tail(wr));
    }
  }
}

/** Gives each not yet wanted name a fresh counter slot; returns `(want . nw)`. */
export function xaAirOptLCbrWantNames(names: unknown, want: unknown, nw: bigint): unknown {
  if ((names === null)) {
    return cons(want, nw);
  } else if (want.has(head(names))) {
    return xaAirOptLCbrWantNames(tail(names), want, nw);
  } else {
    return xaAirOptLCbrWantNames(tail(names), mapPut(want, head(names), nw), al_wrap((nw + 1n)));
  }
}

/**
 * Counts the uses of wanted names into their slots of `cnt` in place, walking operands exactly like
 * xa-air-opt-count-uses-ops (edge arguments of `blk-ref` and `sw-arm` operands included).
 */
// local
/** @unique cnt: !i64-vec, -> !i64-vec */
function xaAirOptLCbrCountOps(wl: unknown, want: unknown, cnt: bigint[]): bigint[] {
  if ((wl === null)) {
    return cnt;
  } else {
    const op = head(wl);
    const rem = tail(wl);
    if ((!pairp(op))) {
      return xaAirOptLCbrCountOps(rem, want, cnt);
    } else {
      const tag = head(op);
      if (al_eq(tag, sym("var"))) {
        const k = (want.get(head(tail(op))) ?? null);
        if ((k === null)) {
          return xaAirOptLCbrCountOps(rem, want, cnt);
        } else {
          return xaAirOptLCbrCountOps(rem, want, i64VecSet(cnt, k, al_wrap((al_vec_ref(cnt, k) + 1n))));
        }
      } else if (al_eq(tag, sym("blk-ref"))) {
        const args = nth(2n, op);
        return xaAirOptLCbrCountOps(((rem === null) ? args : xaRevPrepend(args, rem)), want, cnt);
      } else if (al_eq(tag, sym("sw-arm"))) {
        const bref = nth(2n, op);
        if ((pairp(bref) && al_eq(head(bref), sym("blk-ref")))) {
          const args = nth(2n, bref);
          return xaAirOptLCbrCountOps(((rem === null) ? args : xaRevPrepend(args, rem)), want, cnt);
        } else {
          return xaAirOptLCbrCountOps(rem, want, cnt);
        }
      } else {
        return xaAirOptLCbrCountOps(rem, want, cnt);
      }
    }
  }
}

/** Counts wanted-name uses over one block's instruction arguments. */
// local
/** @unique cnt: !i64-vec, -> !i64-vec */
function xaAirOptLCbrCountInsts(insts: unknown, i: bigint, n: bigint, want: unknown, cnt: bigint[]): bigint[] {
  if ((i >= n)) {
    return cnt;
  } else {
    return xaAirOptLCbrCountInsts(insts, al_wrap((i + 1n)), n, want, xaAirOptLCbrCountOps(xaAirInstArgs(al_vec_ref(insts, i)), want, cnt));
  }
}

/** Counts wanted-name uses over every block's instructions and terminator, like xa-air-opt-count-uses-blks. */
// local
/** @unique cnt: !i64-vec, -> !i64-vec */
function xaAirOptLCbrCountBlks(blocks: unknown, b: bigint, nb: bigint, want: unknown, cnt: bigint[]): bigint[] {
  if ((b >= nb)) {
    return cnt;
  } else {
    const blk = al_vec_ref(blocks, b);
    const insts = xaAirBlkInsts(blk);
    const term = xaAirBlkTerm(blk);
    return xaAirOptLCbrCountBlks(blocks, al_wrap((b + 1n)), nb, want, xaAirOptLCbrCountOps(((term === null) ? null : xaAirTermArgs(term)), want, xaAirOptLCbrCountInsts(insts, 0n, al_len(insts), want, cnt)));
  }
}

/** True when every name of a candidate has exactly one use in the counter slots. */
export function xaAirOptLCbrSingleSlotsP(names: unknown, want: unknown, cnt: unknown): unknown {
  return (
    (names === null)
      ? true
      : (
        (al_vec_ref(cnt, (want.get(head(names)) ?? null)) === 1n)
          ? xaAirOptLCbrSingleSlotsP(tail(names), want, cnt)
          : null
      )
  );
}

/** Records each candidate whose names are all single-use (one candidate per block, so the visiting order is free). */
export function xaAirOptLCbrCollect(candsRev: unknown, want: unknown, cnt: unknown, cbrM: unknown): unknown {
  if ((candsRev === null)) {
    return cbrM;
  } else {
    const c = head(candsRev);
    return xaAirOptLCbrCollect(tail(candsRev), want, cnt, (
      al_truthy(xaAirOptLCbrSingleSlotsP(tail(tail(c)), want, cnt))
        ? mapPut(cbrM, head(c), head(tail(c)))
        : cbrM
    ));
  }
}

/**
 * Passthrough and boolean-select threading maps `(pt-m . cbr-m)`, equal to xa-air-opt-l-build-pt-cbr-maps' but counting
 * only the uses of the candidates' single-use names (in a dense counter vector) instead of every SSA name.
 */
export function xaAirOptLPtCbrMaps(blocks: unknown, nb: bigint): unknown {
  const sc = xaAirOptLPtCbrScan(blocks, 0n, nb, new Map(), null, new Map(), 0n);
  const cands = nth(1n, sc);
  const nw = nth(3n, sc);
  if ((cands === null)) {
    return cons(nth(0n, sc), new Map());
  } else if ((nw > xaAirOptDenseCap())) {
    return xaAirOptLBuildPtCbrMaps(blocks, 0n, nb, null, new Map(), new Map());
  } else {
    const cnt = xaAirOptLCbrCountBlks(blocks, 0n, nb, nth(2n, sc), new Array(al_idx(((nw === 0n) ? 1n : nw))).fill(0n));
    return cons(nth(0n, sc), xaAirOptLCbrCollect(cands, nth(2n, sc), cnt, new Map()));
  }
}

/** Scans a predecessor for selected booleans and local constants; resolves the truth of the given edge argument. */
export function xaAirOptLScanPredSelects(insts: unknown, i: unknown, n: unknown, defM: unknown, selM: unknown, argOp: unknown): unknown {
  if ((i >= n)) {
    const kind = xaAirOptValKind(argOp, defM);
    if (al_eq(kind, sym("k-nil"))) {
      return sym("nil-val");
    } else if (al_eq(kind, sym("k-non-nil"))) {
      return sym("non-nil-val");
    } else {
      return (selM.get(xaAirVOpArg1(argOp)) ?? null);
    }
  } else {
    const ins = al_vec_ref(insts, i);
    const op = xaAirInstOp(ins);
    const opstr = (stringp(op) ? op : al_str(op));
    const dsts = xaAirInstDsts(ins);
    const args = xaAirInstArgs(ins);
    const d0 = (pairp(dsts) ? xaAirVDstName(head(dsts)) : null);
    if ((!stringp(d0))) {
      return xaAirOptLScanPredSelects(insts, al_wrap((i + 1n)), n, defM, selM, argOp);
    } else if ((al_equal(opstr, "h.const") && pairp(args))) {
      const atag = xaAirVOpTag(nth(0n, args));
      if (al_eq(atag, sym("imm-nil"))) {
        return xaAirOptLScanPredSelects(insts, al_wrap((i + 1n)), n, mapPut(defM, d0, [sym("const-nil")]), selM, argOp);
      } else if ((al_eq(atag, sym("imm-t")) ||
        al_eq(atag, sym("imm-sym")) ||
        al_eq(atag, sym("imm-i")) ||
        al_eq(atag, sym("imm-f")) ||
        al_eq(atag, sym("imm-str")) ||
        al_eq(atag, sym("imm-data")))) {
        return xaAirOptLScanPredSelects(insts, al_wrap((i + 1n)), n, mapPut(defM, d0, [sym("const-non-nil")]), selM, argOp);
      } else {
        return xaAirOptLScanPredSelects(insts, al_wrap((i + 1n)), n, defM, selM, argOp);
      }
    } else if (al_equal(opstr, "l.tag")) {
      return xaAirOptLScanPredSelects(insts, al_wrap((i + 1n)), n, mapPut(defM, d0, [sym("const-non-nil")]), selM, argOp);
    } else if ((al_equal(opstr, "l.select") && pairp(args) && pairp(tail(args)) && pairp(tail(tail(args))))) {
      const cOp = nth(0n, args);
      const tk = xaAirOptValKind(nth(1n, args), defM);
      const fk = xaAirOptValKind(nth(2n, args), defM);
      const nsel = (
        (al_eq(xaAirVOpTag(cOp), sym("var")) &&
          (!(tk === null)) &&
          (!(fk === null)) &&
          (!(al_eq(tk, fk))))
          ? mapPut(selM, d0, [cOp, al_eq(tk, sym("k-non-nil"))])
          : selM
      );
      return xaAirOptLScanPredSelects(insts, al_wrap((i + 1n)), n, defM, nsel, argOp);
    } else {
      return xaAirOptLScanPredSelects(insts, al_wrap((i + 1n)), n, defM, selM, argOp);
    }
  }
}

/** Follows chains of parameterless passthrough-jump blocks (up to 32 hops, cycle-guarded) to the final 'blk-ref. */
export function xaAirOptLResolveBlkref(bref: unknown, ptM: unknown, visited: unknown, steps: unknown): unknown {
  if (((steps >= 32n) || (!(pairp(bref) && al_eq(head(bref), sym("blk-ref")))))) {
    return bref;
  } else {
    const bname = nth(1n, bref);
    const bargs = nth(2n, bref);
    if (((!(bargs === null)) || visited.has(bname))) {
      return bref;
    } else {
      const tgt = (ptM.get(bname) ?? null);
      if ((tgt === null)) {
        return bref;
      } else {
        return xaAirOptLResolveBlkref(tgt, ptM, mapPut(visited, bname, true), al_wrap((steps + 1n)));
      }
    }
  }
}

/** Threads passthrough targets inside a single 'blk-ref or 'sw-arm operand. */
export function xaAirOptLThreadOp(opnd: unknown, ptM: unknown): unknown {
  if ((!pairp(opnd))) {
    return cons(opnd, null);
  } else {
    const tag = head(opnd);
    if (al_eq(tag, sym("blk-ref"))) {
      const res = xaAirOptLResolveBlkref(opnd, ptM, new Map(), 0n);
      return cons(res, al_bool((!(al_eq(res, opnd)))));
    } else if (al_eq(tag, sym("sw-arm"))) {
      const bref = nth(2n, opnd);
      const res = xaAirOptLResolveBlkref(bref, ptM, new Map(), 0n);
      if (al_eq(res, bref)) {
        return cons(opnd, null);
      } else {
        return cons([sym("sw-arm"), nth(1n, opnd), res], true);
      }
    } else {
      return cons(opnd, null);
    }
  }
}

/** Threads passthrough targets across an operand list for terminators or h.case instructions. */
export function xaAirOptLThreadOps(ops: unknown, ptM: unknown, acc: unknown, chg: unknown): unknown {
  if ((ops === null)) {
    return cons(reverse(acc), chg);
  } else {
    const r = xaAirOptLThreadOp(head(ops), ptM);
    return xaAirOptLThreadOps(tail(ops), ptM, cons(head(r), acc), (al_truthy(chg) ? chg : tail(r)));
  }
}

/** Threads one `br` arm passing branch condition `cname` (known `truth-p` on this arm) into a `b1-direct` cbr block. */
export function xaAirOptLThreadBrArm(bref: unknown, cname: unknown, truthP: unknown, ptM: unknown, cbrM: unknown): unknown {
  if ((!(al_eq(xaAirVOpTag(bref), sym("blk-ref"))))) {
    return cons(bref, null);
  } else {
    const bname = xaAirVOpArg1(bref);
    const bargs = xaAirVOpArg2(bref);
    if ((pairp(bargs) &&
      (tail(bargs) === null) &&
      al_eq(xaAirVOpTag(head(bargs)), sym("var")) &&
      al_equal(xaAirVOpArg1(head(bargs)), cname))) {
      const cbr = (cbrM.get(bname) ?? null);
      if (((!(cbr === null)) && al_eq(nth(0n, cbr), sym("b1-direct")))) {
        const raw = (al_truthy(truthP) ? nth(1n, cbr) : nth(2n, cbr));
        const res = ((al_len(ptM) === 0n) ? raw : xaAirOptLResolveBlkref(raw, ptM, new Map(), 0n));
        return cons(res, true);
      } else {
        return cons(bref, null);
      }
    } else {
      return cons(bref, null);
    }
  }
}

/** Rewrites a jump passing a b1 or boolean-selected val, or a br arm passing its own condition, into a cbr-m join block. */
export function xaAirOptLThreadCbrTerm(term: unknown, insts: unknown, ptM: unknown, cbrM: unknown): unknown {
  if (((term === null) || (al_len(cbrM) === 0n))) {
    return cons(term, null);
  } else {
    const top = al_str(xaAirTermOp(term));
    const targs = xaAirTermArgs(term);
    if ((al_equal(top, "br") &&
      pairp(targs) &&
      pairp(tail(targs)) &&
      pairp(tail(tail(targs))) &&
      al_eq(xaAirVOpTag(nth(0n, targs)), sym("var")))) {
      const cname = xaAirVOpArg1(nth(0n, targs));
      const tr = xaAirOptLThreadBrArm(nth(1n, targs), cname, true, ptM, cbrM);
      const fr = xaAirOptLThreadBrArm(nth(2n, targs), cname, null, ptM, cbrM);
      if ((al_truthy(tail(tr)) || al_truthy(tail(fr)))) {
        return cons(
          xaAirMkTerm("br", [nth(0n, targs), head(tr), head(fr)], xaAirTermSrc(term), xaAirTermAttrs(term)),
          true
        );
      } else {
        return cons(term, null);
      }
    } else if ((!(al_equal(top, "jump") &&
      pairp(targs) &&
      (tail(targs) === null) &&
      al_eq(xaAirVOpTag(head(targs)), sym("blk-ref"))))) {
      return cons(term, null);
    } else {
      const bref = head(targs);
      const bname = xaAirVOpArg1(bref);
      const bargs = xaAirVOpArg2(bref);
      const cbr = ((pairp(bargs) && (tail(bargs) === null)) ? (cbrM.get(bname) ?? null) : null);
      if ((cbr === null)) {
        return cons(term, null);
      } else {
        const argOp = head(bargs);
        const ckind = nth(0n, cbr);
        const tRef0 = nth(1n, cbr);
        const fRef0 = nth(2n, cbr);
        const tRef = ((al_len(ptM) === 0n) ? tRef0 : xaAirOptLResolveBlkref(tRef0, ptM, new Map(), 0n));
        const fRef = ((al_len(ptM) === 0n) ? fRef0 : xaAirOptLResolveBlkref(fRef0, ptM, new Map(), 0n));
        if ((!(al_eq(xaAirVOpTag(argOp), sym("var"))))) {
          return cons(term, null);
        } else if (al_eq(ckind, sym("b1-direct"))) {
          return cons(xaAirMkTerm("br", [argOp, tRef, fRef], xaAirTermSrc(term), xaAirTermAttrs(term)), true);
        } else {
          const si = xaAirOptLScanPredSelects(insts, 0n, al_len(insts), new Map(), new Map(), argOp);
          const wantNonNilForT = al_eq(ckind, sym("val-not-nil"));
          if ((si === null)) {
            return cons(term, null);
          } else if ((al_eq(si, sym("nil-val")) || al_eq(si, sym("non-nil-val")))) {
            const target = (al_eq(al_eq(si, sym("non-nil-val")), wantNonNilForT) ? tRef : fRef);
            return cons(xaAirMkTerm("jump", [target], xaAirTermSrc(term), xaAirTermAttrs(term)), true);
          } else {
            const flagOp = nth(0n, si);
            const flagToT = al_eq(nth(1n, si), wantNonNilForT);
            return cons(
              xaAirMkTerm(
                "br",
                [flagOp, (al_truthy(flagToT) ? tRef : fRef), (al_truthy(flagToT) ? fRef : tRef)],
                xaAirTermSrc(term),
                xaAirTermAttrs(term)
              ),
              true
            );
          }
        }
      }
    }
  }
}

/** Applies conditional-branch threading first and falls back to passthrough threading on jump/br/switch terminators. */
export function xaAirOptLThreadTerm(term: unknown, insts: unknown, ptM: unknown, cbrM: unknown): unknown {
  if ((term === null)) {
    return cons(null, null);
  } else {
    const cr = xaAirOptLThreadCbrTerm(term, insts, ptM, cbrM);
    const t1 = head(cr);
    const cchg = tail(cr);
    if ((!(cchg === null))) {
      return cons(xaAirOptCollapseSameBr(t1), true);
    } else {
      const opstr = al_str(xaAirTermOp(t1));
      if (((al_len(ptM) > 0n) &&
        (al_equal(opstr, "jump") || al_equal(opstr, "br") || al_equal(opstr, "switch")))) {
        const r = xaAirOptLThreadOps(xaAirTermArgs(t1), ptM, null, null);
        if ((tail(r) === null)) {
          return cons(t1, null);
        } else {
          const nt = xaAirMkTerm(xaAirTermOp(t1), head(r), xaAirTermSrc(t1), xaAirTermAttrs(t1));
          return cons((al_equal(opstr, "br") ? xaAirOptCollapseSameBr(nt) : nt), true);
        }
      } else {
        return cons(t1, null);
      }
    }
  }
}

/** Threads passthrough block references embedded inside h.case instructions within a block. */
export function xaAirOptLThreadInsts(insts: unknown, i: unknown, n: unknown, ptM: unknown, acc: unknown, chg: unknown): unknown {
  if (((i >= n) || (al_len(ptM) === 0n))) {
    if (((chg === null) || (al_len(ptM) === 0n))) {
      return cons(insts, null);
    } else {
      return cons(xaAirListToVec(reverse(acc)), chg);
    }
  } else {
    const ins = al_vec_ref(insts, i);
    const op = xaAirInstOp(ins);
    const ir = (
      (al_equal(op, "h.case") || al_eq(op, sym("h.case")))
        ? (() => {
          const r = xaAirOptLThreadOps(xaAirInstArgs(ins), ptM, null, null);
          if ((tail(r) === null)) {
            return cons(ins, null);
          } else {
            return cons(
              xaAirMkInst(
                xaAirInstDsts(ins),
                op,
                head(r),
                xaAirInstFacts(ins),
                xaAirInstSrc(ins),
                xaAirInstAttrs(ins)
              ),
              true
            );
          }
        })()
        : cons(ins, null)
    );
    return xaAirOptLThreadInsts(insts, al_wrap((i + 1n)), n, ptM, cons(head(ir), acc), (al_truthy(chg) ? chg : tail(ir)));
  }
}

/** Applies instruction (optional h.case scan) and terminator jump threading across every block in a function. */
export function xaAirOptLThreadBlksOpt(blocks: unknown, b: unknown, nb: unknown, ptM: unknown, cbrM: unknown, scanInstsP: unknown, acc: unknown, chg: unknown): unknown {
  if ((b >= nb)) {
    return cons(xaAirListToVec(reverse(acc)), chg);
  } else {
    const blk = al_vec_ref(blocks, b);
    const insts = xaAirBlkInsts(blk);
    const ir = (
      al_truthy(scanInstsP)
        ? xaAirOptLThreadInsts(insts, 0n, al_len(insts), ptM, null, null)
        : cons(insts, null)
    );
    const tr = xaAirOptLThreadTerm(xaAirBlkTerm(blk), insts, ptM, cbrM);
    const bchg = al_or(tail(ir), () => tail(tr));
    const nblk = (
      (bchg === null)
        ? blk
        : xaAirMkBlk(
          xaAirBlkId(blk),
          xaAirBlkName(blk),
          xaAirBlkParams(blk),
          head(ir),
          head(tr),
          xaAirBlkAttrs(blk)
        )
    );
    return xaAirOptLThreadBlksOpt(blocks, al_wrap((b + 1n)), nb, ptM, cbrM, scanInstsP, cons(nblk, acc), (al_truthy(chg) ? chg : bchg));
  }
}

/** Applies instruction and terminator jump threading across every block in a function. */
export function xaAirOptLThreadBlks(blocks: unknown, b: unknown, nb: unknown, ptM: unknown, cbrM: unknown, acc: unknown, chg: unknown): unknown {
  return xaAirOptLThreadBlksOpt(blocks, b, nb, ptM, cbrM, true, acc, chg);
}

/** Orchestrates AIR-L passthrough and boolean-select conditional jump threading, optionally skipping h.case scans. */
export function xaAirOptLJumpThreadCoreOpt(blocks: unknown, scanInstsP: unknown): unknown {
  const nb = al_len(blocks);
  const maps = xaAirOptLPtCbrMaps(blocks, nb);
  const ptM = head(maps);
  const cbrM = tail(maps);
  if (((al_len(ptM) === 0n) && (al_len(cbrM) === 0n))) {
    return cons(blocks, null);
  } else {
    return xaAirOptLThreadBlksOpt(blocks, 0n, nb, ptM, cbrM, scanInstsP, null, null);
  }
}

/** Orchestrates AIR-L passthrough and boolean-select conditional jump threading over a block vector. */
export function xaAirOptLJumpThreadCore(blocks: unknown): unknown {
  return xaAirOptLJumpThreadCoreOpt(blocks, true);
}

/** Standalone AIR-L jump-threading pass on a function. */
export function xaAirOptLJumpThread(fn: unknown): unknown {
  const tr = xaAirOptLJumpThreadCore(xaAirFnBlocks(fn));
  if ((tail(tr) === null)) {
    return fn;
  } else {
    return xaAirOptRebuildFn(fn, head(tr));
  }
}

/** Combined AIR-L CFG cleanup pass: jump threading -> unreachable block pruning -> reverse-RPO DCE. */
export function xaAirOptLCfgDce(fn: unknown): unknown {
  const blocks0 = xaAirFnBlocks(fn);
  const blkidx0 = xaAirFnBlkidx(fn);
  const tr = xaAirOptLJumpThreadCore(blocks0);
  const pr = xaAirOptPruneUnreachableCore(head(tr), blkidx0);
  const dr = xaAirOptDceCore(nth(0n, pr), nth(1n, pr));
  if ((al_truthy(tail(tr)) || al_truthy(nth(2n, pr)) || al_truthy(tail(dr)))) {
    return xaAirOptRebuildFn(fn, head(dr));
  } else {
    return fn;
  }
}

/** True for FFI runtime calls that enforce the Tier-1 `sandbox == 2` trap on entry and never mutate TC[sandbox]. */
export function xaAirOptLSbposRtGatedP(rtn: unknown): unknown {
  return (
    al_equal(rtn, "rt_ffi_find_json_special") ||
    (
      al_equal(rtn, "rt_ffi_skip_json_ws") ||
      (
        al_equal(rtn, "rt_ffi_span_eq") ||
        (
          al_equal(rtn, "rt_ffi_memeq") ||
          (
            al_equal(rtn, "rt_ffi_copy_at") ||
            (
              al_equal(rtn, "rt_ffi_memcpy") ||
              (
                al_equal(rtn, "rt_ffi_memset") ||
                (
                  al_equal(rtn, "rt_ffi_read_u8") ||
                  (
                    al_equal(rtn, "rt_ffi_write_u8") ||
                    (
                      al_equal(rtn, "rt_ffi_read_i64") ||
                      (
                        al_equal(rtn, "rt_ffi_read_i64_fx") ||
                        (
                          al_equal(rtn, "rt_ffi_write_i64") ||
                          (
                            al_equal(rtn, "rt_ffi_read_i32") ||
                            (
                              al_equal(rtn, "rt_ffi_read_u32") ||
                              (
                                al_equal(rtn, "rt_ffi_write_i32") ||
                                (
                                  al_equal(rtn, "rt_ffi_read_u32_be") ||
                                  (
                                    al_equal(rtn, "rt_ffi_write_u32_be") ||
                                    (
                                      al_equal(rtn, "rt_ffi_read_u64_be") ||
                                      (
                                        al_equal(rtn, "rt_ffi_write_u64_be") ||
                                        (
                                          al_equal(rtn, "rt_ffi_read_f64") ||
                                          (
                                            al_equal(rtn, "rt_ffi_write_f64") ||
                                            (
                                              al_equal(rtn, "rt_ffi_read_f32") ||
                                              (
                                                al_equal(rtn, "rt_ffi_write_f32") ||
                                                (
                                                  al_equal(rtn, "rt_ffi_f64_dot_ptr_u") ||
                                                  (
                                                    al_equal(rtn, "rt_ffi_parse_f64_to") ||
                                                    (
                                                      al_equal(rtn, "rt_ffi_scan_copy_json_str") ||
                                                      (
                                                        al_equal(rtn, "rt_ffi_parse_i64_to") ||
                                                        (
                                                          al_equal(rtn, "rt_ffi_read_leb128_to") ||
                                                          (
                                                            al_equal(rtn, "rt_ffi_read_zigzag_to") ||
                                                            (
                                                              al_equal(rtn, "rt_ffi_read_zigzag_array") ||
                                                              (
                                                                al_equal(rtn, "rt_ffi_write_leb128") ||
                                                                (
                                                                  al_equal(rtn, "rt_ffi_write_zigzag") ||
                                                                  (
                                                                    al_equal(rtn, "rt_ffi_write_zigzag_from") ||
                                                                    (
                                                                      al_equal(rtn, "rt_ffi_write_zigzag_array") ||
                                                                      (al_equal(rtn, "rt_ffi_write_bytes") || al_equal(rtn, "rt_ffi_write_i64_dec"))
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

/** True for verified call.rt targets that cannot mutate TC[sandbox] (Tier-1 FFI, read-only scan/string, pure numeric). */
export function xaAirOptLSbposRtPureP(rtn: unknown): unknown {
  return al_or(
    xaAirOptLSbposRtGatedP(rtn),
    () => (
      al_equal(rtn, "rt_b_bytes_find_json_special") ||
      (
        al_equal(rtn, "rt_b_bytes_skip_json_ws") ||
        (
          al_equal(rtn, "rt_b_bytes_find_byte") ||
          (
            al_equal(rtn, "rt_b_bytes_find_byte_in") ||
            (
              al_equal(rtn, "rt_b_bytes_find_html_special") ||
              (
                al_equal(rtn, "rt_b_bytes_u32_at") ||
                (
                  al_equal(rtn, "rt_b_string_eq_at") ||
                  (
                    al_equal(rtn, "rt_b_char_code_at") ||
                    (
                      al_equal(rtn, "rt_add2") ||
                      (
                        al_equal(rtn, "rt_sub2") ||
                        (
                          al_equal(rtn, "rt_mul2") ||
                          (
                            al_equal(rtn, "rt_add2_fold") ||
                            (
                              al_equal(rtn, "rt_sub2_fold") ||
                              (
                                al_equal(rtn, "rt_mul2_fold") ||
                                (
                                  al_equal(rtn, "rt_b_lt") ||
                                  (
                                    al_equal(rtn, "rt_b_le") ||
                                    (
                                      al_equal(rtn, "rt_b_gt") ||
                                      (al_equal(rtn, "rt_b_ge") || (al_equal(rtn, "rt_b_eq") || al_equal(rtn, "rt_f64_unbox")))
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

/** Allowlist of non-call AIR-L/AIR-H instructions that cannot mutate TC[sandbox] (all stores/calls clear by default). */
export function xaAirOptLSbposSafeOpP(op: unknown): unknown {
  if ((al_len(op) < 3n)) {
    return null;
  } else {
    const c0 = al_at(op, 0n);
    const c2 = al_at(op, 2n);
    if ((c0 === 104n)) {
      return (
        al_equal(op, "h.const") ||
        (
          al_equal(op, "h.refine") ||
          (al_equal(op, "h.check") || (al_equal(op, "h.is") || al_equal(op, "h.copy")))
        )
      );
    } else if ((!(c0 === 108n))) {
      return null;
    } else if ((c2 === 97n)) {
      return (al_equal(op, "l.add") || (al_equal(op, "l.add.ovf") || al_equal(op, "l.and")));
    } else if ((c2 === 98n)) {
      return (al_equal(op, "l.bits.f64") || (al_equal(op, "l.bitcast") || al_equal(op, "l.bswap")));
    } else if ((c2 === 99n)) {
      return (
        al_equal(op, "l.copy") ||
        (
          al_equal(op, "l.clz") ||
          (
            al_equal(op, "l.ctz") ||
            (
              al_equal(op, "l.cvt.f64.f32") ||
              (
                al_equal(op, "l.cvt.f32.f64") ||
                (al_equal(op, "l.cvt.f64.i64") || al_equal(op, "l.cvt.i64.f64"))
              )
            )
          )
        )
      );
    } else if ((c2 === 101n)) {
      return al_equal(op, "l.eq");
    } else if ((c2 === 102n)) {
      return (
        al_equal(op, "l.fix.word") ||
        (
          al_equal(op, "l.fadd") ||
          (
            al_equal(op, "l.fsub") ||
            (
              al_equal(op, "l.fmul") ||
              (
                al_equal(op, "l.fdiv") ||
                (
                  al_equal(op, "l.feq") ||
                  (
                    al_equal(op, "l.flt") ||
                    (
                      al_equal(op, "l.fle") ||
                      (
                        al_equal(op, "l.fgt") ||
                        (
                          al_equal(op, "l.fge") ||
                          (
                            al_equal(op, "l.fne") ||
                            (
                              al_equal(op, "l.f64.to.i64") ||
                              (
                                al_equal(op, "l.f64.bits") ||
                                (
                                  al_equal(op, "l.fmin") ||
                                  (
                                    al_equal(op, "l.fmax") ||
                                    (
                                      al_equal(op, "l.fcmp") ||
                                      (al_equal(op, "l.fsqrt") || (al_equal(op, "l.fma") || al_equal(op, "l.fmsub")))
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
    } else if ((c2 === 103n)) {
      return (al_equal(op, "l.gt") || al_equal(op, "l.ge"));
    } else if ((c2 === 105n)) {
      return (al_equal(op, "l.i64.to.ptr") || al_equal(op, "l.i64.to.f64"));
    } else if ((c2 === 108n)) {
      return (
        al_equal(op, "l.load") ||
        (
          al_equal(op, "l.loadx") ||
          (al_equal(op, "l.load.imm") || (al_equal(op, "l.lt") || al_equal(op, "l.le")))
        )
      );
    } else if ((c2 === 109n)) {
      return (al_equal(op, "l.mul") || (al_equal(op, "l.mul.ovf") || al_equal(op, "l.memcpy")));
    } else if ((c2 === 110n)) {
      return (
        al_equal(op, "l.ne") ||
        (al_equal(op, "l.neg") || (al_equal(op, "l.not") || al_equal(op, "l.nop")))
      );
    } else if ((c2 === 111n)) {
      return al_equal(op, "l.or");
    } else if ((c2 === 112n)) {
      return (al_equal(op, "l.ptr.to.i64") || al_equal(op, "l.popcnt"));
    } else if ((c2 === 115n)) {
      return (
        al_equal(op, "l.sub") ||
        (
          al_equal(op, "l.sub.ovf") ||
          (
            al_equal(op, "l.shl") ||
            (
              al_equal(op, "l.shr") ||
              (
                al_equal(op, "l.sar") ||
                (
                  al_equal(op, "l.select") ||
                  (al_equal(op, "l.sext") || (al_equal(op, "l.store") || al_equal(op, "l.storex")))
                )
              )
            )
          )
        )
      );
    } else if ((c2 === 116n)) {
      return (al_equal(op, "l.tag") || (al_equal(op, "l.tc.load") || al_equal(op, "l.trunc")));
    } else if ((c2 === 117n)) {
      return (
        al_equal(op, "l.untag") ||
        (
          al_equal(op, "l.ult") ||
          (al_equal(op, "l.ule") || (al_equal(op, "l.ugt") || al_equal(op, "l.uge")))
        )
      );
    } else if ((c2 === 118n)) {
      return al_equal(op, "l.val.bits");
    } else if ((c2 === 120n)) {
      return al_equal(op, "l.xor");
    } else if ((c2 === 122n)) {
      return al_equal(op, "l.zext");
    } else {
      return null;
    }
  }
}

/** True when an instruction is a canonical unindexed `(l.tc.load (type i64) (sym sandbox))` with no special attrs. */
export function xaAirOptLSbposTcSbP(op: unknown, args: unknown, attrs: unknown): unknown {
  return (
    al_equal(op, "l.tc.load") &&
    (
      al_bool((attrs === null)) &&
      (
        pairp(args) &&
        (
          pairp(tail(args)) &&
          (
            al_bool((tail(tail(args)) === null)) &&
            (
              al_eq(xaAirVOpTag(head(args)), sym("imm-type")) &&
              (
                al_equal(al_str(xaAirVOpArg1(head(args))), "i64") &&
                (
                  al_eq(xaAirVOpTag(nth(1n, args)), sym("imm-sym")) &&
                  al_equal(al_str(xaAirVOpArg1(nth(1n, args))), "sandbox")
                )
              )
            )
          )
        )
      )
    )
  );
}

/** Returns the SSA var name when `args` holds one `'var` and one `(imm-i want)` in either order, else nil. */
export function xaAirOptLSbposVarImm(args: unknown, want: unknown): unknown {
  if ((pairp(args) && pairp(tail(args)) && (tail(tail(args)) === null))) {
    const a = head(args);
    const b = nth(1n, args);
    if ((al_eq(xaAirVOpTag(a), sym("var")) &&
      al_eq(xaAirVOpTag(b), sym("imm-i")) &&
      al_equal(xaAirVOpArg1(b), want))) {
      return xaAirVOpArg1(a);
    } else if ((al_eq(xaAirVOpTag(b), sym("var")) &&
      al_eq(xaAirVOpTag(a), sym("imm-i")) &&
      al_equal(xaAirVOpArg1(a), want))) {
      return xaAirVOpArg1(b);
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Returns the SSA var name `v` for `(l.gt v (i 0))` or `(l.lt (i 0) v)`, else nil. */
export function xaAirOptLSbposGt0Var(op: unknown, args: unknown): unknown {
  if ((pairp(args) && pairp(tail(args)) && (tail(tail(args)) === null))) {
    const a = head(args);
    const b = nth(1n, args);
    if ((al_equal(op, "l.gt") &&
      al_eq(xaAirVOpTag(a), sym("var")) &&
      al_eq(xaAirVOpTag(b), sym("imm-i")) &&
      al_equal(xaAirVOpArg1(b), 0n))) {
      return xaAirVOpArg1(a);
    } else if ((al_equal(op, "l.lt") &&
      al_eq(xaAirVOpTag(a), sym("imm-i")) &&
      al_equal(xaAirVOpArg1(a), 0n) &&
      al_eq(xaAirVOpTag(b), sym("var")))) {
      return xaAirVOpArg1(b);
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/**
 * Extracts an SSA var name from `(nth k args)` when the operand is `'var`, else nil. Used to record proven
 * non-null pointer slots on return from verified FFI runtime calls.
 */
export function xaAirOptLSbposNthVarName(args: unknown, k: unknown): unknown {
  const n = xaListLen(args);
  if ((k < n)) {
    const a = nth(k, args);
    if (((!(a === null)) && al_eq(xaAirVOpTag(a), sym("var")))) {
      return xaAirVOpArg1(a);
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Puts `v` into `m` when `v` is non-nil; returns `m` unchanged otherwise. */
export function xaAirOptLSbposMaybePut(m: unknown, v: unknown): unknown {
  if ((v === null)) {
    return m;
  } else {
    return mapPut(m, v, true);
  }
}

/** Records proven (val.bits p) > 0 on canonical user-space platforms (< 2^63); never populate with weaker !=0 facts pointer arguments guaranteed on normal return from verified FFI runtime calls. */
export function xaAirOptLSbposRtNzArgs(rtn: unknown, args: unknown, zeroM: unknown, nzM: unknown): unknown {
  const a1 = (pairp(tail(args)) ? nth(1n, args) : null);
  const p1 = (((!(a1 === null)) && al_eq(xaAirVOpTag(a1), sym("var"))) ? xaAirVOpArg1(a1) : null);
  if ((p1 === null)) {
    return nzM;
  } else if ((al_equal(rtn, "rt_ffi_find_json_special") ||
    al_equal(rtn, "rt_ffi_skip_json_ws") ||
    al_equal(rtn, "rt_ffi_span_eq") ||
    al_equal(rtn, "rt_ffi_memset"))) {
    return mapPut(nzM, p1, true);
  } else if (al_equal(rtn, "rt_ffi_memcpy")) {
    const m1 = mapPut(nzM, p1, true);
    const a2 = (pairp(tail(tail(args))) ? nth(2n, args) : null);
    if (((!(a2 === null)) && al_eq(xaAirVOpTag(a2), sym("var")))) {
      return mapPut(m1, xaAirVOpArg1(a2), true);
    } else {
      return m1;
    }
  } else if ((al_equal(rtn, "rt_ffi_copy_at") ||
    al_equal(rtn, "rt_ffi_memeq") ||
    al_equal(rtn, "rt_ffi_write_zigzag_from") ||
    al_equal(rtn, "rt_ffi_write_zigzag_array"))) {
    const m1 = mapPut(nzM, p1, true);
    const a3 = ((pairp(tail(tail(args))) && pairp(tail(tail(tail(args))))) ? nth(3n, args) : null);
    if (((!(a3 === null)) && al_eq(xaAirVOpTag(a3), sym("var")))) {
      return mapPut(m1, xaAirVOpArg1(a3), true);
    } else {
      return m1;
    }
  } else if ((al_equal(rtn, "rt_ffi_scan_copy_json_str") ||
    al_equal(rtn, "rt_ffi_parse_i64_to") ||
    al_equal(rtn, "rt_ffi_parse_f64_to") ||
    al_equal(rtn, "rt_ffi_read_leb128_to") ||
    al_equal(rtn, "rt_ffi_read_zigzag_to") ||
    al_equal(rtn, "rt_ffi_read_zigzag_array"))) {
    const m1 = mapPut(nzM, p1, true);
    return xaAirOptLSbposMaybePut(m1, xaAirOptLSbposNthVarName(args, 4n));
  } else if ((al_equal(rtn, "rt_ffi_read_u8") ||
    al_equal(rtn, "rt_ffi_write_u8") ||
    al_equal(rtn, "rt_ffi_read_i64") ||
    al_equal(rtn, "rt_ffi_read_i64_fx") ||
    al_equal(rtn, "rt_ffi_write_i64") ||
    al_equal(rtn, "rt_ffi_read_i32") ||
    al_equal(rtn, "rt_ffi_read_u32") ||
    al_equal(rtn, "rt_ffi_write_i32") ||
    al_equal(rtn, "rt_ffi_read_u32_be") ||
    al_equal(rtn, "rt_ffi_write_u32_be") ||
    al_equal(rtn, "rt_ffi_read_u64_be") ||
    al_equal(rtn, "rt_ffi_write_u64_be") ||
    al_equal(rtn, "rt_ffi_read_f64") ||
    al_equal(rtn, "rt_ffi_write_f64") ||
    al_equal(rtn, "rt_ffi_read_f32") ||
    al_equal(rtn, "rt_ffi_write_f32") ||
    al_equal(rtn, "rt_ffi_write_leb128") ||
    al_equal(rtn, "rt_ffi_write_zigzag") ||
    al_equal(rtn, "rt_ffi_write_bytes") ||
    al_equal(rtn, "rt_ffi_write_i64_dec") ||
    al_equal(rtn, "rt_ffi_ptr_add"))) {
    return mapPut(nzM, p1, true);
  } else {
    return nzM;
  }
}

/** True when a `call.rt` target is verified to return a tagged fixnum on every normal-return path. */
export function xaAirOptLSbposRtFixRetP(rtn: unknown): unknown {
  return (
    al_equal(rtn, "rt_ffi_read_u8") ||
    (
      al_equal(rtn, "rt_ffi_read_i64_fx") ||
      (
        al_equal(rtn, "rt_ffi_read_i32") ||
        (
          al_equal(rtn, "rt_ffi_read_u32") ||
          (
            al_equal(rtn, "rt_ffi_read_u32_be") ||
            (
              al_equal(rtn, "rt_ffi_scan_copy_json_str") ||
              (
                al_equal(rtn, "rt_ffi_parse_i64_to") ||
                (
                  al_equal(rtn, "rt_ffi_parse_f64_to") ||
                  (
                    al_equal(rtn, "rt_ffi_read_leb128_to") ||
                    (
                      al_equal(rtn, "rt_ffi_read_zigzag_to") ||
                      (
                        al_equal(rtn, "rt_ffi_read_zigzag_array") ||
                        (
                          al_equal(rtn, "rt_ffi_write_leb128") ||
                          (
                            al_equal(rtn, "rt_ffi_write_zigzag") ||
                            (
                              al_equal(rtn, "rt_ffi_write_zigzag_from") ||
                              (
                                al_equal(rtn, "rt_ffi_write_zigzag_array") ||
                                (
                                  al_equal(rtn, "rt_ffi_write_bytes") ||
                                  (
                                    al_equal(rtn, "rt_ffi_write_i64_dec") ||
                                    (al_equal(rtn, "rt_ffi_find_json_special") || al_equal(rtn, "rt_ffi_skip_json_ws"))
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

/**
 * True when operand `opnd` is a proven fixnum SSA variable under `fix-v` (raw `'imm-i` immediates are never
 * treated as tagged `val` fixnums, preventing any unboxed-immediate confusion on `l.select` or block edges).
 */
export function xaAirOptLSbposOpIsFixP(opnd: unknown, ptype: unknown, fixV: unknown): unknown {
  return (al_eq(xaAirVOpTag(opnd), sym("var")) && al_bool(fixV.has(xaAirVOpArg1(opnd))));
}

/**
 * True for instruction forms that introduce a fresh provably-fix-tagged value: `l.fix.word`, any
 * instruction whose refinement facts already carry the "fix" bit, fixnum `h.const` / copy / refine / select,
 * or single-dst `call.rt` to a runtime routine proven to always return a tagged fixnum on normal return.
 */
export function xaAirOptLSbposDefAddsFixP(op: unknown, ins: unknown, fixV: unknown): unknown {
  if (al_equal(op, "l.fix.word")) {
    return true;
  } else if (al_truthy(xaAirVHasFactP(xaAirInstFacts(ins), "fix"))) {
    return true;
  } else if (al_equal(op, "h.const")) {
    const dsts = xaAirInstDsts(ins);
    const args = xaAirInstArgs(ins);
    return (
      pairp(dsts)
        ? (
          (tail(dsts) === null)
            ? (
              pairp(args)
                ? (
                  (tail(args) === null)
                    ? (
                      al_equal(al_str(xaAirVDstType(head(dsts))), "val")
                        ? (
                          al_eq(xaAirVOpTag(head(args)), sym("imm-i"))
                            ? xaAirLFixnumFits(xaAirVOpArg1(head(args)))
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
  } else if ((al_equal(op, "h.refine") || al_equal(op, "h.copy") || al_equal(op, "l.copy"))) {
    const args = xaAirInstArgs(ins);
    return (
      pairp(args) &&
      (al_eq(xaAirVOpTag(head(args)), sym("var")) && al_bool(fixV.has(xaAirVOpArg1(head(args)))))
    );
  } else if (al_equal(op, "l.select")) {
    const dsts = xaAirInstDsts(ins);
    const args = xaAirInstArgs(ins);
    return (
      pairp(dsts)
        ? (
          (tail(dsts) === null)
            ? (
              pairp(args)
                ? (
                  pairp(tail(args))
                    ? (
                      pairp(tail(tail(args)))
                        ? (() => {
                          const dty = xaAirVDstType(head(dsts));
                          return (
                            al_equal(al_str(dty), "val")
                              ? (
                                al_truthy(xaAirOptLSbposOpIsFixP(nth(1n, args), dty, fixV))
                                  ? xaAirOptLSbposOpIsFixP(nth(2n, args), dty, fixV)
                                  : null
                              )
                              : null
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
    );
  } else if (al_equal(op, "call.rt")) {
    const args = xaAirInstArgs(ins);
    const a0 = (pairp(args) ? head(args) : null);
    return (
      (!(a0 === null))
        ? (
          al_eq(xaAirVOpTag(a0), sym("imm-sym"))
            ? xaAirOptLSbposRtFixRetP(al_str(xaAirVOpArg1(a0)))
            : null
        )
        : null
    );
  } else {
    return null;
  }
}

/**
 * Seeds the entry fix-v set from function parameters (block 0's params) that carry the "fix" refinement fact,
 * so closed-world guard-elided `i64`/fixnum params participate in the `(l.gt (l.val.bits p) 0)` fold.
 */
export function xaAirOptLSbposInitFixVParams(params: unknown, acc: unknown): unknown {
  if ((params === null)) {
    return acc;
  } else {
    const p = head(params);
    return xaAirOptLSbposInitFixVParams(tail(params), (
      al_truthy(xaAirVHasFactP(xaAirVParamFacts(p), "fix"))
        ? mapPut(acc, xaAirVParamName(p), true)
        : acc
    ));
  }
}

/** Unified in-place `!map` prescan over reachable blocks in RPO order, tracking `has-cand` and `has-sb` (`l.tc.load sandbox`). */
// local
/** @unique zeroM: !map, vbM: !map, a7M: !map, fixM: !map, nfixM: !map, gt0M: !map */
function xaAirOptLSbposPrescanU(rpo: unknown, blocks: readonly unknown[], insts: unknown, i: bigint, ni: bigint, hasCand: unknown, hasSb: unknown, zeroM: ReadonlyMap<unknown, unknown>, vbM: ReadonlyMap<unknown, unknown>, a7M: ReadonlyMap<unknown, unknown>, fixM: ReadonlyMap<unknown, unknown>, nfixM: ReadonlyMap<unknown, unknown>, gt0M: ReadonlyMap<unknown, unknown>): unknown {
  if ((i < ni)) {
    const ins = al_vec_ref(insts, i);
    const op0 = xaAirInstOp(ins);
    const op = (stringp(op0) ? op0 : al_str(op0));
    const c0 = ((al_len(op) > 2n) ? al_at(op, 0n) : 0n);
    const c2 = ((al_len(op) > 2n) ? al_at(op, 2n) : 0n);
    if ((!(((c0 === 104n) && (c2 === 99n)) ||
      ((c0 === 108n) &&
        ((c2 === 118n) ||
          (c2 === 97n) ||
          (c2 === 101n) ||
          (c2 === 110n) ||
          (c2 === 103n) ||
          (c2 === 108n) ||
          (c2 === 116n)))))) {
      return xaAirOptLSbposPrescanU(rpo, blocks, insts, al_wrap((i + 1n)), ni, hasCand, hasSb, zeroM, vbM, a7M, fixM, nfixM, gt0M);
    } else {
      const dsts = xaAirInstDsts(ins);
      const d0 = ((pairp(dsts) && (tail(dsts) === null)) ? xaAirVDstName(head(dsts)) : null);
      const args = xaAirInstArgs(ins);
      const zHit = (
        al_bool((!(d0 === null))) &&
        (
          al_bool((c0 === 104n)) &&
          (
            al_equal(op, "h.const") &&
            (
              pairp(args) &&
              (
                al_bool((tail(args) === null)) &&
                (al_eq(xaAirVOpTag(head(args)), sym("imm-i")) && al_equal(xaAirVOpArg1(head(args)), 0n))
              )
            )
          )
        )
      );
      const vbHit = (
        al_bool((!(d0 === null))) &&
        (
          al_bool((c2 === 118n)) &&
          (
            al_equal(op, "l.val.bits") &&
            (pairp(args) && (al_bool((tail(args) === null)) && al_eq(xaAirVOpTag(head(args)), sym("var"))))
          )
        )
      );
      const vb1: ReadonlyMap<unknown, unknown> = (al_truthy(vbHit) ? mapPut(vbM, d0, xaAirVOpArg1(head(args))) : vbM); // !unique
      const a7v = (
        ((!(d0 === null)) && (c2 === 97n) && al_equal(op, "l.and"))
          ? xaAirOptLSbposVarImm(args, 7n)
          : null
      );
      const a71: ReadonlyMap<unknown, unknown> = (((!(a7v === null)) && vb1.has(a7v)) ? mapPut(a7M, d0, (vb1.get(a7v) ?? null)) : a7M); // !unique
      const eq0v = (
        ((!(d0 === null)) && (c2 === 101n) && al_equal(op, "l.eq"))
          ? xaAirOptLSbposVarImm(args, 0n)
          : null
      );
      const fixVal = ((!(eq0v === null)) ? (a71.get(eq0v) ?? null) : null);
      const fixHit = al_bool((!(fixVal === null)));
      const ne0v = (
        ((!(d0 === null)) && (c2 === 110n) && al_equal(op, "l.ne"))
          ? xaAirOptLSbposVarImm(args, 0n)
          : null
      );
      const nfixVal = ((!(ne0v === null)) ? (a71.get(ne0v) ?? null) : null);
      const nfixHit = al_bool((!(nfixVal === null)));
      const gtv = ((((c2 === 103n) || (c2 === 108n)) && (!(d0 === null))) ? xaAirOptLSbposGt0Var(op, args) : null);
      const sbHit = ((c2 === 116n) ? xaAirOptLSbposTcSbP(op, args, xaAirInstAttrs(ins)) : null);
      return xaAirOptLSbposPrescanU(rpo, blocks, insts, al_wrap((i + 1n)), ni, (
        al_truthy(hasCand)
          ? hasCand
          : (al_truthy(sbHit) ? sbHit : ((!(gtv === null)) ? true : (al_truthy(fixHit) ? fixHit : nfixHit)))
      ), (al_truthy(hasSb) ? hasSb : sbHit), (al_truthy(zHit) ? mapPut(zeroM, d0, true) : zeroM), vb1, a71, (al_truthy(fixHit) ? mapPut(fixM, d0, fixVal) : fixM), (al_truthy(nfixHit) ? mapPut(nfixM, d0, nfixVal) : nfixM), ((!(gtv === null)) ? mapPut(gt0M, d0, gtv) : gt0M));
    }
  } else if ((rpo === null)) {
    return [hasCand, zeroM, vbM, fixM, nfixM, gt0M, hasSb];
  } else {
    const nis = xaAirBlkInsts(al_vec_ref(blocks, head(rpo)));
    return xaAirOptLSbposPrescanU(tail(rpo), blocks, nis, 0n, al_len(nis), hasCand, hasSb, zeroM, vbM, a7M, fixM, nfixM, gt0M);
  }
}

/** Prescans all reachable blocks in RPO order using in-place `!map`s so every SSA def is seen before its uses. */
export function xaAirOptLSbposPrescanRpo(rpo: unknown, blocks: unknown, hasCand: unknown, zeroM: unknown, vbM: unknown, a7M: unknown, fixM: unknown, nfixM: unknown, gt0M: unknown): unknown {
  return xaAirOptLSbposPrescanU(rpo, blocks, null, 0n, 0n, hasCand, null, new Map(), new Map(), new Map(), new Map(), new Map(), new Map());
}

/** Intersects keys of `ks` against `other`, accumulating matching entries into `acc`. */
export function xaAirOptLSbposMapInterLoop(ks: unknown, other: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return acc;
  } else {
    const k = head(ks);
    return xaAirOptLSbposMapInterLoop(tail(ks), other, (other.has(k) ? mapPut(acc, k, true) : acc));
  }
}

/** True when every key of the boolean fact map `m1` is in `m2`: one native unsorted merge, no sorted `map-keys`. */
export function xaAirOptLSbposSubP(m1: unknown, m2: unknown): unknown {
  return (al_eq(m1, m2) || al_bool((al_len(mapMerge(m2, m1)) === al_len(m2))));
}

/**
 * Computes the key intersection of two boolean fact maps (every value is `t`): an operand contained in the other is
 * the result as is; otherwise the smaller map's keys are scanned.
 */
export function xaAirOptLSbposMapInter(m1: unknown, m2: unknown): unknown {
  const n1 = al_len(m1);
  const n2 = al_len(m2);
  if (al_eq(m1, m2)) {
    return m1;
  } else if (((n1 === 0n) || (n2 === 0n))) {
    return new Map();
  } else if ((n1 <= n2)) {
    if (al_truthy(xaAirOptLSbposSubP(m1, m2))) {
      return m1;
    } else {
      return xaAirOptLSbposMapInterLoop(mapKeys(m1), m2, new Map());
    }
  } else if (al_truthy(xaAirOptLSbposSubP(m2, m1))) {
    return m2;
  } else {
    return xaAirOptLSbposMapInterLoop(mapKeys(m2), m1, new Map());
  }
}

/** True when two boolean fact maps contain the exact same key set. */
export function xaAirOptLSbposMapEqP(m1: unknown, m2: unknown): unknown {
  return ((al_len(m1) === al_len(m2)) ? xaAirOptLSbposSubP(m1, m2) : null);
}

/** Lattice bottom state: nothing known about TC[sandbox] or positive/fixnum SSA values. */
export function xaAirOptLSbposBot(): unknown {
  return [null, new Map(), new Map(), new Map(), new Map()];
}

/** Lattice meet of two dataflow states (`'top` is the identity element). */
export function xaAirOptLSbposMeet(s1: unknown, s2: unknown): unknown {
  if ((al_eq(s1, sym("top")) || al_eq(s1, s2))) {
    return s2;
  } else if (al_eq(s2, sym("top"))) {
    return s1;
  } else {
    return [
      (al_truthy(nth(0n, s1)) ? nth(0n, s2) : null),
      xaAirOptLSbposMapInter(nth(1n, s1), nth(1n, s2)),
      xaAirOptLSbposMapInter(nth(2n, s1), nth(2n, s2)),
      xaAirOptLSbposMapInter(nth(3n, s1), nth(3n, s2)),
      xaAirOptLSbposMapInter(nth(4n, s1), nth(4n, s2))
    ];
  }
}

/** Exact structural equality on two concrete dataflow states (for fixpoint convergence). */
export function xaAirOptLSbposStateEqP(s1: unknown, s2: unknown): unknown {
  if (al_eq(s1, s2)) {
    return true;
  } else if ((al_eq(s1, sym("top")) || al_eq(s2, sym("top")))) {
    return null;
  } else {
    return (
      al_eq(nth(0n, s1), nth(0n, s2))
        ? (
          al_truthy(xaAirOptLSbposMapEqP(nth(1n, s1), nth(1n, s2)))
            ? (
              al_truthy(xaAirOptLSbposMapEqP(nth(2n, s1), nth(2n, s2)))
                ? (
                  al_truthy(xaAirOptLSbposMapEqP(nth(3n, s1), nth(3n, s2)))
                    ? xaAirOptLSbposMapEqP(nth(4n, s1), nth(4n, s2))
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

/** Transfers `(sb-not2 pos-m pos-v nz-v fix-v)` plus intra-block `sb-loads`/`sb-eq2s` across one block's instructions. */
export function xaAirOptLSbposXferInsts(insts: unknown, i: unknown, n: unknown, sb: unknown, posM: unknown, posV: unknown, nzV: unknown, fixV: unknown, sbLoads: unknown, sbEq2s: unknown, zeroM: unknown): unknown {
  if ((i >= n)) {
    return cons([sb, posM, posV, nzV, fixV], sbEq2s);
  } else {
    const ins = al_vec_ref(insts, i);
    const op0 = xaAirInstOp(ins);
    const op = (stringp(op0) ? op0 : al_str(op0));
    const dsts = xaAirInstDsts(ins);
    const d0 = ((pairp(dsts) && (tail(dsts) === null)) ? xaAirVDstName(head(dsts)) : null);
    const args = xaAirInstArgs(ins);
    const attrs = xaAirInstAttrs(ins);
    const fixV_2 = (
      ((!(d0 === null)) && al_truthy(xaAirOptLSbposDefAddsFixP(op, ins, fixV)))
        ? mapPut(fixV, d0, true)
        : fixV
    );
    if (((!(d0 === null)) &&
      al_equal(op, "call.rt") &&
      pairp(args) &&
      al_eq(xaAirVOpTag(head(args)), sym("imm-sym")))) {
      const rtn = al_str(xaAirVOpArg1(head(args)));
      const nz1 = xaAirOptLSbposRtNzArgs(rtn, args, zeroM, nzV);
      if (al_truthy(xaAirOptLSbposRtGatedP(rtn))) {
        return xaAirOptLSbposXferInsts(insts, al_wrap((i + 1n)), n, true, posM, posV, nz1, fixV_2, sbLoads, sbEq2s, zeroM);
      } else if (al_truthy(xaAirOptLSbposRtPureP(rtn))) {
        return xaAirOptLSbposXferInsts(insts, al_wrap((i + 1n)), n, sb, posM, posV, nz1, fixV_2, sbLoads, sbEq2s, zeroM);
      } else {
        return xaAirOptLSbposXferInsts(insts, al_wrap((i + 1n)), n, null, posM, posV, nz1, fixV_2, new Map(), new Map(), zeroM);
      }
    } else if (((!(d0 === null)) && al_truthy(xaAirOptLSbposTcSbP(op, args, attrs)))) {
      return xaAirOptLSbposXferInsts(insts, al_wrap((i + 1n)), n, sb, posM, posV, nzV, fixV_2, mapPut(sbLoads, d0, true), sbEq2s, zeroM);
    } else if (((!(d0 === null)) && al_equal(op, "l.eq"))) {
      const sbm = xaAirOptLSbposVarImm(args, 2n);
      const eq1 = (((!(sbm === null)) && sbLoads.has(sbm)) ? mapPut(sbEq2s, d0, true) : sbEq2s);
      return xaAirOptLSbposXferInsts(insts, al_wrap((i + 1n)), n, sb, posM, posV, nzV, fixV_2, sbLoads, eq1, zeroM);
    } else if (al_truthy(xaAirOptLSbposSafeOpP(op))) {
      return xaAirOptLSbposXferInsts(insts, al_wrap((i + 1n)), n, sb, posM, posV, nzV, fixV_2, sbLoads, sbEq2s, zeroM);
    } else {
      return xaAirOptLSbposXferInsts(insts, al_wrap((i + 1n)), n, null, posM, posV, nzV, fixV_2, new Map(), new Map(), zeroM);
    }
  }
}

/** Removes all block-parameter names in `params` from `fix-v` (conservative fallback for unmatched/mismatched edges). */
export function xaAirOptLSbposDelParams(params: unknown, fixV: unknown): unknown {
  if ((params === null)) {
    return fixV;
  } else {
    const pn = xaAirVParamName(head(params));
    return xaAirOptLSbposDelParams(tail(params), (fixV.has(pn) ? mapDel(fixV, pn) : fixV));
  }
}

/**
 * Simultaneously binds `params` from incoming `eargs` against snapshot `old-fix`, setting proven-fix params and
 * clearing non-fix params so backedges cannot retain stale loop-header facts from prior fixpoint iterations.
 */
export function xaAirOptLSbposBindParamsLoop(params: unknown, eargs: unknown, oldFix: unknown, curFix: unknown): unknown {
  if ((params === null)) {
    return curFix;
  } else {
    const p = head(params);
    const pn = xaAirVParamName(p);
    const pt = xaAirVParamType(p);
    const ok = al_or(
      xaAirVHasFactP(xaAirVParamFacts(p), "fix"),
      () => xaAirOptLSbposOpIsFixP(head(eargs), pt, oldFix)
    );
    const nf = (al_truthy(ok) ? mapPut(curFix, pn, true) : (curFix.has(pn) ? mapDel(curFix, pn) : curFix));
    return xaAirOptLSbposBindParamsLoop(tail(params), tail(eargs), oldFix, nf);
  }
}

/** Applies incoming edge argument list `eargs` to target block parameters `bparams` on state `st`. */
export function xaAirOptLSbposWithEdgeParams(st: unknown, bparams: unknown, eargs: unknown): unknown {
  if ((bparams === null)) {
    return st;
  } else {
    const oldFx = nth(4n, st);
    const newFx = (
      (xaListLen(bparams) === xaListLen(eargs))
        ? xaAirOptLSbposBindParamsLoop(bparams, eargs, oldFx, oldFx)
        : xaAirOptLSbposDelParams(bparams, oldFx)
    );
    return [nth(0n, st), nth(1n, st), nth(2n, st), nth(3n, st), newFx];
  }
}

/** Conservatively clears all `bparams` from `st`'s `fix-v` when no matching edge-argument list is available. */
export function xaAirOptLSbposClearEdgeParams(st: unknown, bparams: unknown): unknown {
  if ((bparams === null)) {
    return st;
  } else {
    return [nth(0n, st), nth(1n, st), nth(2n, st), nth(3n, st), xaAirOptLSbposDelParams(bparams, nth(4n, st))];
  }
}

/** Refines a `br` predecessor's exit state for its true (`is-true-p=t`) or false arm when `bt != bf`. */
export function xaAirOptLSbposBrArmState(outPair: unknown, cOp: unknown, isTrueP: unknown, bt: unknown, bf: unknown, info: unknown): unknown {
  const st = head(outPair);
  const sbEq2s = tail(outPair);
  if (((!(al_eq(xaAirVOpTag(cOp), sym("var")))) || (bt === null) || (bf === null) || (bt === bf))) {
    return st;
  } else {
    const cn = xaAirVOpArg1(cOp);
    const sb = nth(0n, st);
    const posM = nth(1n, st);
    const posV = nth(2n, st);
    const nzV = nth(3n, st);
    const fixV = nth(4n, st);
    const vbM = nth(2n, info);
    const fixM = nth(3n, info);
    const gt0M = nth(5n, info);
    if ((!al_truthy(isTrueP))) {
      if (sbEq2s.has(cn)) {
        return [true, posM, posV, nzV, fixV];
      } else {
        return st;
      }
    } else {
      const gv = (gt0M.get(cn) ?? null);
      const gp = ((gv === null) ? null : (vbM.get(gv) ?? null));
      const pos1 = ((gv === null) ? posM : mapPut(posM, gv, true));
      const pv1 = ((gp === null) ? posV : mapPut(posV, gp, true));
      const nz1 = ((gp === null) ? nzV : mapPut(nzV, gp, true));
      const fp = (fixM.get(cn) ?? null);
      const fx1 = ((fp === null) ? fixV : mapPut(fixV, fp, true));
      return [sb, pos1, pv1, nz1, fx1];
    }
  }
}

/** Meets all `switch` outgoing arms targeting `dst-b` (with their edge argument lists) into `acc`, returning `(cons acc hit-p)`. */
export function xaAirOptLSbposMeetSwEdges(sargs: unknown, st: unknown, blkidx: unknown, dstB: unknown, bparams: unknown, acc: unknown, hitP: unknown): unknown {
  if ((sargs === null)) {
    return cons(acc, hitP);
  } else {
    const a = head(sargs);
    const tag = xaAirVOpTag(a);
    const bref = (al_eq(tag, sym("blk-ref")) ? a : (al_eq(tag, sym("sw-arm")) ? xaAirVOpArg2(a) : null));
    if (((!(bref === null)) &&
      al_eq(xaAirVOpTag(bref), sym("blk-ref")) &&
      al_equal((blkidx.get(xaAirVOpArg1(bref)) ?? null), dstB))) {
      return xaAirOptLSbposMeetSwEdges(tail(sargs), st, blkidx, dstB, bparams, xaAirOptLSbposMeet(acc, xaAirOptLSbposWithEdgeParams(st, bparams, xaAirVOpArg2(bref))), true);
    } else {
      return xaAirOptLSbposMeetSwEdges(tail(sargs), st, blkidx, dstB, bparams, acc, hitP);
    }
  }
}

/**
 * Meets every outgoing CFG edge from one predecessor `term` targeting `dst-b`, refining branch guards before
 * binding `bparams` from each edge's argument list (handling multi-edge `br`/`switch` joins soundly).
 */
export function xaAirOptLSbposMeetPredEdges(outPair: unknown, term: unknown, blkidx: unknown, info: unknown, dstB: unknown, bparams: unknown, acc: unknown): unknown {
  const st = head(outPair);
  const top = ((term === null) ? "" : al_str(xaAirTermOp(term)));
  const targs = ((term === null) ? null : xaAirTermArgs(term));
  if ((al_equal(top, "jump") &&
    pairp(targs) &&
    al_eq(xaAirVOpTag(head(targs)), sym("blk-ref")) &&
    al_equal((blkidx.get(xaAirVOpArg1(head(targs))) ?? null), dstB))) {
    return xaAirOptLSbposMeet(acc, xaAirOptLSbposWithEdgeParams(st, bparams, xaAirVOpArg2(head(targs))));
  } else if ((al_equal(top, "br") && pairp(targs) && pairp(tail(targs)) && pairp(tail(tail(targs))))) {
    const cOp = nth(0n, targs);
    const btOp = nth(1n, targs);
    const bfOp = nth(2n, targs);
    const bt = (al_eq(xaAirVOpTag(btOp), sym("blk-ref")) ? (blkidx.get(xaAirVOpArg1(btOp)) ?? null) : null);
    const bf = (al_eq(xaAirVOpTag(bfOp), sym("blk-ref")) ? (blkidx.get(xaAirVOpArg1(bfOp)) ?? null) : null);
    const hitT = al_equal(bt, dstB);
    const hitF = al_equal(bf, dstB);
    const acc1 = (
      al_truthy(hitT)
        ? xaAirOptLSbposMeet(acc, xaAirOptLSbposWithEdgeParams(xaAirOptLSbposBrArmState(outPair, cOp, true, bt, bf, info), bparams, xaAirVOpArg2(btOp)))
        : acc
    );
    const acc2 = (
      al_truthy(hitF)
        ? xaAirOptLSbposMeet(acc1, xaAirOptLSbposWithEdgeParams(xaAirOptLSbposBrArmState(outPair, cOp, null, bt, bf, info), bparams, xaAirVOpArg2(bfOp)))
        : acc1
    );
    if ((al_truthy(hitT) || al_truthy(hitF))) {
      return acc2;
    } else {
      return xaAirOptLSbposMeet(acc, xaAirOptLSbposClearEdgeParams(st, bparams));
    }
  } else if ((al_equal(top, "switch") && pairp(targs))) {
    const r = xaAirOptLSbposMeetSwEdges(tail(targs), st, blkidx, dstB, bparams, acc, null);
    if (al_truthy(tail(r))) {
      return head(r);
    } else {
      return xaAirOptLSbposMeet(acc, xaAirOptLSbposClearEdgeParams(st, bparams));
    }
  } else {
    return xaAirOptLSbposMeet(acc, xaAirOptLSbposClearEdgeParams(st, bparams));
  }
}

/** Meets incoming edge states from predecessor list `ps` into accumulator `acc` (`'top` until a visited pred is seen). */
export function xaAirOptLSbposMeetPreds(ps: unknown, dstB: unknown, bparams: unknown, blocks: unknown, outM: unknown, blkidx: unknown, info: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return acc;
  } else {
    const p = head(ps);
    const op = (outM.get(p) ?? null);
    if ((op === null)) {
      return xaAirOptLSbposMeetPreds(tail(ps), dstB, bparams, blocks, outM, blkidx, info, acc);
    } else {
      return xaAirOptLSbposMeetPreds(tail(ps), dstB, bparams, blocks, outM, blkidx, info, xaAirOptLSbposMeetPredEdges(op, xaAirBlkTerm(al_vec_ref(blocks, p)), blkidx, info, dstB, bparams, acc));
    }
  }
}

/**
 * Entry/handler/unreachable fallback: carries the per-fn `init-fix-v` seeded from (facts fix) params so
 * immutable parameter facts hold on every reachable block including handlers.
 */
export function xaAirOptLSbposBotInit(initFixV: unknown): unknown {
  return [null, new Map(), new Map(), new Map(), initFixV];
}

/** Fast transfer over one block when `has-sb == nil` and `gt0-m` is empty: only tracks `fix-v` additions (zero map allocs). */
// local
function xaAirOptLSbposXferFixOnly(insts: unknown, i: bigint, n: bigint, fixV: unknown): unknown {
  if ((i >= n)) {
    return fixV;
  } else {
    const ins = al_vec_ref(insts, i);
    const dsts = xaAirInstDsts(ins);
    const d0 = ((pairp(dsts) && (tail(dsts) === null)) ? xaAirVDstName(head(dsts)) : null);
    if ((d0 === null)) {
      return xaAirOptLSbposXferFixOnly(insts, al_wrap((i + 1n)), n, fixV);
    } else {
      const op0 = xaAirInstOp(ins);
      const op = (stringp(op0) ? op0 : al_str(op0));
      return xaAirOptLSbposXferFixOnly(insts, al_wrap((i + 1n)), n, (al_truthy(xaAirOptLSbposDefAddsFixP(op, ins, fixV)) ? mapPut(fixV, d0, true) : fixV));
    }
  }
}

/** Fused `!map` (`in-m`) bounded optimistic fixpoint solver (up to `max-iter` RPO sweeps). */
// local
/** @unique inM: !map */
function xaAirOptLSbposFixU(iter: unknown, maxIter: unknown, fullRpo: unknown, rpo: unknown, blocks: unknown, preds: unknown, blkidx: unknown, info: unknown, initBot: unknown, inM: ReadonlyMap<unknown, unknown>, outM: unknown, chg: unknown): unknown {
  if ((rpo === null)) {
    if ((!al_truthy(chg))) {
      return cons(inM, outM);
    } else if ((al_wrap((iter + 1n)) >= maxIter)) {
      return null;
    } else {
      return xaAirOptLSbposFixU(al_wrap((iter + 1n)), maxIter, fullRpo, fullRpo, blocks, preds, blkidx, info, initBot, inM, outM, null);
    }
  } else {
    const b = head(rpo);
    const ps = (preds.get(b) ?? null);
    const bparams = ((b === 0n) ? null : xaAirBlkParams(al_vec_ref(blocks, b)));
    const stIn0 = (((b === 0n) || al_eq(ps, sym("handler")) || (ps === null)) ? initBot : (() => {
      const m = xaAirOptLSbposMeetPreds(ps, b, bparams, blocks, outM, blkidx, info, sym("top"));
      if (al_eq(m, sym("top"))) {
        return initBot;
      } else {
        return m;
      }
    })());
    const stIn = (
      (bparams === null)
        ? stIn0
        : [
          nth(0n, stIn0),
          nth(1n, stIn0),
          nth(2n, stIn0),
          nth(3n, stIn0),
          xaAirOptLSbposInitFixVParams(bparams, nth(4n, stIn0))
        ]
    );
    const prevIn = (inM.get(b) ?? null);
    const bchg = (al_bool((prevIn === null)) || al_bool((!(al_truthy(xaAirOptLSbposStateEqP(prevIn, stIn))))));
    const insts = xaAirBlkInsts(al_vec_ref(blocks, b));
    const fixOnly = (al_bool((!(al_truthy(nth(6n, info))))) && al_bool((al_len(nth(5n, info)) === 0n)));
    const outPair = (
      (al_truthy(bchg) || ((outM.get(b) ?? null) === null))
        ? (
          al_truthy(fixOnly)
            ? (() => {
              const fx1 = xaAirOptLSbposXferFixOnly(insts, 0n, al_len(insts), nth(4n, stIn));
              return cons(
                (al_eq(fx1, nth(4n, stIn)) ? stIn : [null, nth(1n, stIn), nth(2n, stIn), nth(3n, stIn), fx1]),
                new Map()
              );
            })()
            : xaAirOptLSbposXferInsts(insts, 0n, al_len(insts), nth(0n, stIn), nth(1n, stIn), nth(2n, stIn), nth(3n, stIn), nth(4n, stIn), new Map(), new Map(), nth(1n, info))
        )
        : (outM.get(b) ?? null)
    );
    return xaAirOptLSbposFixU(iter, maxIter, fullRpo, tail(rpo), blocks, preds, blkidx, info, initBot, (al_truthy(bchg) ? mapPut(inM, b, stIn) : inM), (al_truthy(bchg) ? mapPut(outM, b, outPair) : outM), (al_truthy(chg) ? chg : bchg));
  }
}

/** Bounded optimistic fixpoint solver (up to `max-iter` RPO sweeps); returns `(cons in-m out-m)` or nil. */
export function xaAirOptLSbposFixpoint(iter: unknown, maxIter: unknown, rpo: unknown, blocks: unknown, preds: unknown, blkidx: unknown, info: unknown, initBot: unknown, inM: unknown, outM: unknown): unknown {
  if ((iter >= maxIter)) {
    return null;
  } else {
    return xaAirOptLSbposFixU(iter, maxIter, rpo, rpo, blocks, preds, blkidx, info, initBot, ((al_len(inM) === 0n) ? new Map() : xaAirCopyToUmap(mapKeys(inM), inM, new Map())), outM, null);
  }
}

/** True when `(signed-i64 v) > 0` is guaranteed by `pos-m`, `pos-v`, or `nz-v` + `fix-v`. */
export function xaAirOptLSbposPosProvenP(v: unknown, posM: unknown, posV: unknown, nzV: unknown, fixV: unknown, vbM: unknown): unknown {
  if (posM.has(v)) {
    return true;
  } else {
    const p = (vbM.get(v) ?? null);
    if ((p === null)) {
      return null;
    } else {
      return (al_bool(posV.has(p)) || (al_bool(nzV.has(p)) && al_bool(fixV.has(p))));
    }
  }
}

/** Rewrites one block's instructions using the converged entry state, folding proven `sandbox == 2` and `v > 0` tests. */
export function xaAirOptLSbposRwInsts(insts: unknown, i: unknown, n: unknown, sb: unknown, posM: unknown, posV: unknown, nzV: unknown, fixV: unknown, sbLoads: unknown, info: unknown, foldedB1: unknown, acc: unknown, chg: unknown): unknown {
  if ((i >= n)) {
    return [(al_truthy(chg) ? xaAirListToVec(reverse(acc)) : insts), foldedB1, chg];
  } else {
    const ins = al_vec_ref(insts, i);
    const op0 = xaAirInstOp(ins);
    const op = (stringp(op0) ? op0 : al_str(op0));
    const dsts = xaAirInstDsts(ins);
    const d0 = ((pairp(dsts) && (tail(dsts) === null)) ? xaAirVDstName(head(dsts)) : null);
    const args = xaAirInstArgs(ins);
    const attrs = xaAirInstAttrs(ins);
    const zeroM = nth(1n, info);
    const vbM = nth(2n, info);
    const fixV_2 = (
      ((!(d0 === null)) && al_truthy(xaAirOptLSbposDefAddsFixP(op, ins, fixV)))
        ? mapPut(fixV, d0, true)
        : fixV
    );
    if (((!(d0 === null)) &&
      al_truthy(sb) &&
      al_equal(op, "l.eq") &&
      al_truthy((() => {
        const sbm = xaAirOptLSbposVarImm(args, 2n);
        return (al_bool((!(sbm === null))) && al_bool(sbLoads.has(sbm)));
      })()))) {
      const acc0 = (al_truthy(chg) ? acc : xaAirOptGvnPrefix(insts, 0n, i, null));
      const nins = xaAirOptLB1FoldInst(dsts, xaAirInstSrc(ins), attrs, null);
      return xaAirOptLSbposRwInsts(insts, al_wrap((i + 1n)), n, sb, posM, posV, nzV, fixV_2, sbLoads, info, mapPut(foldedB1, d0, sym("false")), cons(nins, acc0), true);
    } else if (((!(d0 === null)) &&
      al_truthy((() => {
        const gv = xaAirOptLSbposGt0Var(op, args);
        return ((!(gv === null)) ? xaAirOptLSbposPosProvenP(gv, posM, posV, nzV, fixV_2, vbM) : null);
      })()))) {
      const acc0 = (al_truthy(chg) ? acc : xaAirOptGvnPrefix(insts, 0n, i, null));
      const nins = xaAirOptLB1FoldInst(dsts, xaAirInstSrc(ins), attrs, true);
      return xaAirOptLSbposRwInsts(insts, al_wrap((i + 1n)), n, sb, posM, posV, nzV, fixV_2, sbLoads, info, mapPut(foldedB1, d0, sym("true")), cons(nins, acc0), true);
    } else if (((!(d0 === null)) &&
      al_truthy((() => {
        const fixM = nth(3n, info);
        const fv = (fixM.get(d0) ?? null);
        return (al_bool((!(fv === null))) && al_bool(fixV_2.has(fv)));
      })()))) {
      const acc0 = (al_truthy(chg) ? acc : xaAirOptGvnPrefix(insts, 0n, i, null));
      const nins = xaAirOptLB1FoldInst(dsts, xaAirInstSrc(ins), attrs, true);
      return xaAirOptLSbposRwInsts(insts, al_wrap((i + 1n)), n, sb, posM, posV, nzV, fixV_2, sbLoads, info, mapPut(foldedB1, d0, sym("true")), cons(nins, acc0), true);
    } else if (((!(d0 === null)) &&
      al_truthy((() => {
        const nfixM = nth(4n, info);
        const nfv = (nfixM.get(d0) ?? null);
        return (al_bool((!(nfv === null))) && al_bool(fixV_2.has(nfv)));
      })()))) {
      const acc0 = (al_truthy(chg) ? acc : xaAirOptGvnPrefix(insts, 0n, i, null));
      const nins = xaAirOptLB1FoldInst(dsts, xaAirInstSrc(ins), attrs, null);
      return xaAirOptLSbposRwInsts(insts, al_wrap((i + 1n)), n, sb, posM, posV, nzV, fixV_2, sbLoads, info, mapPut(foldedB1, d0, sym("false")), cons(nins, acc0), true);
    } else if (((!(d0 === null)) &&
      al_equal(op, "call.rt") &&
      pairp(args) &&
      al_eq(xaAirVOpTag(head(args)), sym("imm-sym")))) {
      const rtn = al_str(xaAirVOpArg1(head(args)));
      const nz1 = xaAirOptLSbposRtNzArgs(rtn, args, zeroM, nzV);
      const sb1 = (al_truthy(xaAirOptLSbposRtGatedP(rtn)) ? true : (al_truthy(xaAirOptLSbposRtPureP(rtn)) ? sb : null));
      const sl1 = (al_truthy(xaAirOptLSbposRtPureP(rtn)) ? sbLoads : new Map());
      return xaAirOptLSbposRwInsts(insts, al_wrap((i + 1n)), n, sb1, posM, posV, nz1, fixV_2, sl1, info, foldedB1, (al_truthy(chg) ? cons(ins, acc) : acc), chg);
    } else if (((!(d0 === null)) && al_truthy(xaAirOptLSbposTcSbP(op, args, attrs)))) {
      return xaAirOptLSbposRwInsts(insts, al_wrap((i + 1n)), n, sb, posM, posV, nzV, fixV_2, mapPut(sbLoads, d0, true), info, foldedB1, (al_truthy(chg) ? cons(ins, acc) : acc), chg);
    } else if (al_truthy(xaAirOptLSbposSafeOpP(op))) {
      return xaAirOptLSbposRwInsts(insts, al_wrap((i + 1n)), n, sb, posM, posV, nzV, fixV_2, sbLoads, info, foldedB1, (al_truthy(chg) ? cons(ins, acc) : acc), chg);
    } else {
      return xaAirOptLSbposRwInsts(insts, al_wrap((i + 1n)), n, null, posM, posV, nzV, fixV_2, new Map(), info, foldedB1, (al_truthy(chg) ? cons(ins, acc) : acc), chg);
    }
  }
}

/** Rewrites all reachable blocks in RPO order using the converged dataflow states and folds `br` on folded b1s. */
export function xaAirOptLSbposRwRpo(rpo: unknown, blocks: unknown, inM: unknown, info: unknown, foldedB1: unknown, blksM: unknown): unknown {
  if ((rpo === null)) {
    return blksM;
  } else {
    const b = head(rpo);
    const blk = al_vec_ref(blocks, b);
    const st = (inM.get(b) ?? null);
    const insts = xaAirBlkInsts(blk);
    const rr = xaAirOptLSbposRwInsts(insts, 0n, al_len(insts), nth(0n, st), nth(1n, st), nth(2n, st), nth(3n, st), nth(4n, st), new Map(), info, foldedB1, null, null);
    const ninsts = nth(0n, rr);
    const fb1 = nth(1n, rr);
    const ichg = nth(2n, rr);
    const term = xaAirBlkTerm(blk);
    const nterm = ((al_len(fb1) === 0n) ? term : xaAirOptCfoldTerm(term, fb1));
    const tchg = al_bool((!(al_eq(nterm, term))));
    const bm1 = (
      (al_truthy(ichg) || al_truthy(tchg))
        ? mapPut(blksM, b, xaAirMkBlk(
          xaAirBlkId(blk),
          xaAirBlkName(blk),
          xaAirBlkParams(blk),
          ninsts,
          nterm,
          xaAirBlkAttrs(blk)
        ))
        : blksM
    );
    return xaAirOptLSbposRwRpo(tail(rpo), blocks, inM, info, fb1, bm1);
  }
}

/** Builds a block-name -> block-index map across `blocks[i..n)`. */
export function xaAirOptLBuildBlkidx(blocks: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    return xaAirOptLBuildBlkidx(blocks, al_wrap((i + 1n)), n, mapPut(acc, xaAirBlkName(al_vec_ref(blocks, i)), i));
  }
}

/** Copies `blocks[0..nb)` into a list with `extra` appended. */
export function xaAirOptLAppendBlks(blocks: unknown, i: unknown, nb: unknown, extra: unknown, acc: unknown): unknown {
  if ((i >= nb)) {
    return xaAirListToVec(xaAppendFast(reverse(acc), extra));
  } else {
    return xaAirOptLAppendBlks(blocks, al_wrap((i + 1n)), nb, extra, cons(al_vec_ref(blocks, i), acc));
  }
}

/** True when operand list `ops` references SSA name `v1` or `v2` (strictly tail-recursive worklist). */
export function xaAirOptLSbposOpsUse2P(ops: unknown, v1: unknown, v2: unknown): unknown {
  if ((ops === null)) {
    return null;
  } else {
    const o = head(ops);
    const tg = xaAirVOpTag(o);
    if ((al_eq(tg, sym("var")) &&
      al_truthy((() => {
        const nm = xaAirVOpArg1(o);
        return (al_equal(nm, v1) || al_equal(nm, v2));
      })()))) {
      return true;
    } else if (al_eq(tg, sym("blk-ref"))) {
      return xaAirOptLSbposOpsUse2P(xaAppendFast(xaAirVOpArg2(o), tail(ops)), v1, v2);
    } else if (al_eq(tg, sym("sw-arm"))) {
      return xaAirOptLSbposOpsUse2P(cons(xaAirVOpArg2(o), tail(ops)), v1, v2);
    } else {
      return xaAirOptLSbposOpsUse2P(tail(ops), v1, v2);
    }
  }
}

/** True when any instruction in `insts[i..n)` references SSA name `v1` or `v2`. */
// local
function xaAirOptLSbposInstsUse2P(insts: unknown, i: unknown, n: unknown, v1: unknown, v2: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else if (al_truthy(xaAirOptLSbposOpsUse2P(xaAirInstArgs(al_vec_ref(insts, i)), v1, v2))) {
    return true;
  } else {
    return xaAirOptLSbposInstsUse2P(insts, al_wrap((i + 1n)), n, v1, v2);
  }
}

/**
 * True when any name in `(name ...)` entry list `es` starts with `pfx` or equals `v1` or `v2` (allocation-free prefix
 * test: this scan runs over every SSA definition once per sandbox-peeling candidate header).
 */
// local
function xaAirOptLSbposEntriesHitP(es: unknown, pfx: unknown, pn: unknown, v1: unknown, v2: unknown): unknown {
  if ((es === null)) {
    return null;
  } else {
    const nm = head(head(es));
    if ((al_equal(nm, v1) ||
      al_equal(nm, v2) ||
      (stringp(nm) && (al_len(nm) >= pn) && al_truthy(stringEqAt(nm, 0n, pfx))))) {
      return true;
    } else {
      return xaAirOptLSbposEntriesHitP(tail(es), pfx, pn, v1, v2);
    }
  }
}

/** True when any instruction in `insts[i..n)` defines a name hitting `pfx`/`v1`/`v2`. */
// local
function xaAirOptLSbposInstsDefHitP(insts: unknown, i: unknown, n: unknown, pfx: unknown, pn: unknown, v1: unknown, v2: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else if (al_truthy(xaAirOptLSbposEntriesHitP(xaAirInstDsts(al_vec_ref(insts, i)), pfx, pn, v1, v2))) {
    return true;
  } else {
    return xaAirOptLSbposInstsDefHitP(insts, al_wrap((i + 1n)), n, pfx, pn, v1, v2);
  }
}

/** True when any block in `blocks[i..nb)` defines an SSA param/dst colliding with `pfx`/`v1`/`v2`. */
export function xaAirOptLSbposSsaClashP(blocks: unknown, i: unknown, nb: unknown, pfx: unknown, pn: unknown, v1: unknown, v2: unknown): unknown {
  if ((i >= nb)) {
    return null;
  } else {
    const blk = al_vec_ref(blocks, i);
    const insts = xaAirBlkInsts(blk);
    if ((al_truthy(xaAirOptLSbposEntriesHitP(xaAirBlkParams(blk), pfx, pn, v1, v2)) ||
      al_truthy(xaAirOptLSbposInstsDefHitP(insts, 0n, al_len(insts), pfx, pn, v1, v2)))) {
      return true;
    } else {
      return xaAirOptLSbposSsaClashP(blocks, al_wrap((i + 1n)), nb, pfx, pn, v1, v2);
    }
  }
}

/** True when any block other than `skip-b` references `v1` or `v2`. */
export function xaAirOptLSbposUsedOtherP(blocks: unknown, i: unknown, nb: unknown, skipB: unknown, v1: unknown, v2: unknown): unknown {
  if ((i >= nb)) {
    return null;
  } else if ((i === skipB)) {
    return xaAirOptLSbposUsedOtherP(blocks, al_wrap((i + 1n)), nb, skipB, v1, v2);
  } else {
    const blk = al_vec_ref(blocks, i);
    const insts = xaAirBlkInsts(blk);
    const term = xaAirBlkTerm(blk);
    if ((al_truthy(xaAirOptLSbposInstsUse2P(insts, 0n, al_len(insts), v1, v2)) ||
      ((!(term === null)) && al_truthy(xaAirOptLSbposOpsUse2P(xaAirTermArgs(term), v1, v2))))) {
      return true;
    } else {
      return xaAirOptLSbposUsedOtherP(blocks, al_wrap((i + 1n)), nb, skipB, v1, v2);
    }
  }
}

/** Scans `insts[i..n)` skipping pure ops (`xa-air-opt-l-sbpos-safe-op-p`) for a leading sandbox-gated `call.rt`. */
// local
function xaAirOptLSbposLeadGatedCallP(insts: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else {
    const ins = al_vec_ref(insts, i);
    const op = al_str(xaAirInstOp(ins));
    const args = xaAirInstArgs(ins);
    if (((al_equal(op, "call.rt") || al_equal(op, "tailcall.rt")) &&
      pairp(args) &&
      al_eq(xaAirVOpTag(head(args)), sym("imm-sym")))) {
      return xaAirOptLSbposRtGatedP(al_str(xaAirVOpArg1(head(args))));
    } else if (al_truthy(xaAirOptLSbposSafeOpP(op))) {
      return xaAirOptLSbposLeadGatedCallP(insts, al_wrap((i + 1n)), n);
    } else {
      return null;
    }
  }
}

/** True when block `lt-idx` unconditionally raises a Tier-1 sandbox capability trap when `sandbox == 2`. */
export function xaAirOptLSbposIsSbtrapBlkP(blocks: unknown, ltIdx: unknown): unknown {
  if ((ltIdx === null)) {
    return null;
  } else {
    const blk = al_vec_ref(blocks, ltIdx);
    const insts = xaAirBlkInsts(blk);
    const n = al_len(insts);
    const term = xaAirBlkTerm(blk);
    if (((n === 0n) &&
      (!(term === null)) &&
      al_equal(al_str(xaAirTermOp(term)), "trap") &&
      pairp(xaAirTermArgs(term)) &&
      al_eq(xaAirVOpTag(head(xaAirTermArgs(term))), sym("imm-sym")) &&
      al_equal(al_str(xaAirVOpArg1(head(xaAirTermArgs(term)))), "cap"))) {
      return true;
    } else if ((n >= 1n)) {
      return xaAirOptLSbposLeadGatedCallP(insts, 0n, n);
    } else {
      return null;
    }
  }
}

/**
 * Inspects all incoming edges from `ps` into `dst-b`: returns `(cons has-t has-nil)` if every edge is `jump`/`br`
 * with computed exit state, else `nil`.
 */
export function xaAirOptLSbposPredSbMix(ps: unknown, dstB: unknown, blocks: unknown, outM: unknown, blkidx: unknown, info: unknown, hasT: unknown, hasNil: unknown): unknown {
  if ((ps === null)) {
    if ((al_truthy(hasT) && al_truthy(hasNil))) {
      return cons(hasT, hasNil);
    } else {
      return null;
    }
  } else {
    const p = head(ps);
    const op = (outM.get(p) ?? null);
    const term = xaAirBlkTerm(al_vec_ref(blocks, p));
    const top = ((term === null) ? "" : al_str(xaAirTermOp(term)));
    const targs = ((term === null) ? null : xaAirTermArgs(term));
    if ((op === null)) {
      return null;
    } else if ((al_equal(top, "jump") &&
      pairp(targs) &&
      al_eq(xaAirVOpTag(head(targs)), sym("blk-ref")) &&
      al_equal((blkidx.get(xaAirVOpArg1(head(targs))) ?? null), dstB))) {
      const sb = nth(0n, head(op));
      return xaAirOptLSbposPredSbMix(tail(ps), dstB, blocks, outM, blkidx, info, (al_truthy(hasT) ? hasT : sb), (al_truthy(hasNil) ? hasNil : al_bool((!al_truthy(sb)))));
    } else if ((al_equal(top, "br") && pairp(targs) && pairp(tail(targs)) && pairp(tail(tail(targs))))) {
      const cOp = nth(0n, targs);
      const bt = (
        al_eq(xaAirVOpTag(nth(1n, targs)), sym("blk-ref"))
          ? (blkidx.get(xaAirVOpArg1(nth(1n, targs))) ?? null)
          : null
      );
      const bf = (
        al_eq(xaAirVOpTag(nth(2n, targs)), sym("blk-ref"))
          ? (blkidx.get(xaAirVOpArg1(nth(2n, targs))) ?? null)
          : null
      );
      const ht = al_equal(bt, dstB);
      const hf = al_equal(bf, dstB);
      const sbt = (al_truthy(ht) ? nth(0n, xaAirOptLSbposBrArmState(op, cOp, true, bt, bf, info)) : null);
      const sbf = (al_truthy(hf) ? nth(0n, xaAirOptLSbposBrArmState(op, cOp, null, bt, bf, info)) : null);
      if ((!(al_truthy(ht) || al_truthy(hf)))) {
        return null;
      } else {
        return xaAirOptLSbposPredSbMix(tail(ps), dstB, blocks, outM, blkidx, info, (
          al_truthy(hasT)
            ? hasT
            : al_or((al_truthy(ht) ? sbt : null), () => (al_truthy(hf) ? sbf : null))
        ), (
          al_truthy(hasNil)
            ? hasNil
            : al_or(
              (al_truthy(ht) ? al_bool((!al_truthy(sbt))) : null),
              () => (al_truthy(hf) ? al_bool((!al_truthy(sbf))) : null)
            )
        ));
      }
    } else {
      return null;
    }
  }
}

/** Builds fresh pre-check block params and forwarding var args mirroring `bparams`. */
export function xaAirOptLSbposMkPreParams(bparams: unknown, pfx: unknown, k: unknown, pacc: unknown, aacc: unknown): unknown {
  if ((bparams === null)) {
    return cons(reverse(pacc), reverse(aacc));
  } else {
    const p = head(bparams);
    const qnm = (pfx + al_str(k));
    const pt = xaAirVParamType(p);
    const pf = xaAirVParamFacts(p);
    const qp = ((pf === null) ? [qnm, pt] : [qnm, pt, pf]);
    return xaAirOptLSbposMkPreParams(tail(bparams), pfx, al_wrap((k + 1n)), cons(qp, pacc), cons([sym("var"), qnm], aacc));
  }
}

/** Redirects `sb == nil` edges targeting `dst-b` inside predecessor `p` to `pre-name`. */
export function xaAirOptLSbposRedirPreds(ps: unknown, dstB: unknown, preName: unknown, blocks: unknown, outM: unknown, blkidx: unknown, info: unknown, blksM: unknown): unknown {
  if ((ps === null)) {
    return blksM;
  } else {
    const p = head(ps);
    const blk = (() => {
      const m = (blksM.get(p) ?? null);
      if ((m === null)) {
        return al_vec_ref(blocks, p);
      } else {
        return m;
      }
    })();
    const op = (outM.get(p) ?? null);
    const term = xaAirBlkTerm(blk);
    const top = al_str(xaAirTermOp(term));
    const targs = xaAirTermArgs(term);
    const nterm = (al_equal(top, "jump") ? (
      (al_truthy(nth(0n, head(op))) ||
        (!(pairp(targs) &&
          al_eq(xaAirVOpTag(head(targs)), sym("blk-ref")) &&
          al_equal((blkidx.get(xaAirVOpArg1(head(targs))) ?? null), dstB))))
        ? term
        : xaAirMkTerm(
          "jump",
          [[sym("blk-ref"), preName, xaAirVOpArg2(head(targs))]],
          xaAirTermSrc(term),
          xaAirTermAttrs(term)
        )
    ) : (al_equal(top, "br") ? (() => {
      const cOp = nth(0n, targs);
      const btOp = nth(1n, targs);
      const bfOp = nth(2n, targs);
      const bt = (blkidx.get(xaAirVOpArg1(btOp)) ?? null);
      const bf = (blkidx.get(xaAirVOpArg1(bfOp)) ?? null);
      const rt = (
        al_equal(bt, dstB) &&
        al_bool((!(al_truthy(nth(0n, xaAirOptLSbposBrArmState(op, cOp, true, bt, bf, info))))))
      );
      const rf = (
        al_equal(bf, dstB) &&
        al_bool((!(al_truthy(nth(0n, xaAirOptLSbposBrArmState(op, cOp, null, bt, bf, info))))))
      );
      if ((al_truthy(rt) || al_truthy(rf))) {
        return xaAirMkTerm(
          "br",
          [
            cOp,
            (al_truthy(rt) ? [sym("blk-ref"), preName, xaAirVOpArg2(btOp)] : btOp),
            (al_truthy(rf) ? [sym("blk-ref"), preName, xaAirVOpArg2(bfOp)] : bfOp)
          ],
          xaAirTermSrc(term),
          xaAirTermAttrs(term)
        );
      } else {
        return term;
      }
    })() : term));
    return xaAirOptLSbposRedirPreds(tail(ps), dstB, preName, blocks, outM, blkidx, info, (
      al_eq(nterm, term)
        ? blksM
        : mapPut(blksM, p, xaAirMkBlk(
          xaAirBlkId(blk),
          xaAirBlkName(blk),
          xaAirBlkParams(blk),
          xaAirBlkInsts(blk),
          nterm,
          xaAirBlkAttrs(blk)
        ))
    ));
  }
}

/**
 * Finds the first loop-header sandbox-check block with mixed `sb == nil` (entry) and `sb == t` (back-edge)
 * predecessors and peels a pre-check block on entry edges so back-edges skip `tc.load sandbox` (W12C).
 */
// local
function xaAirOptLSbposTrySplitLoop(rpo: unknown, blocks: unknown, preds: unknown, inM: unknown, outM: unknown, blkidx: unknown, info: unknown, nb: unknown): unknown {
  if ((rpo === null)) {
    return null;
  } else {
    const b = head(rpo);
    const st = (inM.get(b) ?? null);
    const ps = (preds.get(b) ?? null);
    if (((b === 0n) ||
      (st === null) ||
      al_truthy(nth(0n, st)) ||
      al_eq(ps, sym("handler")) ||
      (!pairp(ps)) ||
      (!pairp(tail(ps))))) {
      return xaAirOptLSbposTrySplitLoop(tail(rpo), blocks, preds, inM, outM, blkidx, info, nb);
    } else {
      const blk = al_vec_ref(blocks, b);
      const bn = xaAirBlkName(blk);
      const insts = xaAirBlkInsts(blk);
      const term = xaAirBlkTerm(blk);
      const preName = ("__sbpre_" + al_str(nb));
      const trpName = ("__sbtrp_" + al_str(nb));
      const ppfx = ("__sbp_" + al_str(nb) + "_");
      const vSb2 = ("__sbv_" + al_str(nb));
      const vEq2 = ("__sbe_" + al_str(nb));
      if (((!(al_len(insts) === 2n)) ||
        (term === null) ||
        (!(al_equal(al_str(xaAirTermOp(term)), "br"))) ||
        blkidx.has(preName) ||
        blkidx.has(trpName))) {
        return xaAirOptLSbposTrySplitLoop(tail(rpo), blocks, preds, inM, outM, blkidx, info, nb);
      } else {
        const i0 = al_vec_ref(insts, 0n);
        const i1 = al_vec_ref(insts, 1n);
        const d0s = xaAirInstDsts(i0);
        const d1s = xaAirInstDsts(i1);
        const vsb = ((pairp(d0s) && (tail(d0s) === null)) ? xaAirVDstName(head(d0s)) : null);
        const veq = ((pairp(d1s) && (tail(d1s) === null)) ? xaAirVDstName(head(d1s)) : null);
        const targs = xaAirTermArgs(term);
        const cOp = nth(0n, targs);
        const btOp = nth(1n, targs);
        const bfOp = nth(2n, targs);
        if (((!(vsb === null)) &&
          (!(veq === null)) &&
          al_truthy(xaAirOptLSbposTcSbP(al_str(xaAirInstOp(i0)), xaAirInstArgs(i0), xaAirInstAttrs(i0))) &&
          al_equal(al_str(xaAirInstOp(i1)), "l.eq") &&
          al_equal(xaAirOptLSbposVarImm(xaAirInstArgs(i1), 2n), vsb) &&
          al_eq(xaAirVOpTag(cOp), sym("var")) &&
          al_equal(xaAirVOpArg1(cOp), veq) &&
          al_eq(xaAirVOpTag(btOp), sym("blk-ref")) &&
          al_eq(xaAirVOpTag(bfOp), sym("blk-ref")) &&
          (!(al_equal(xaAirVOpArg1(btOp), bn))) &&
          (!(al_equal(xaAirVOpArg1(bfOp), bn))) &&
          (!(al_equal(xaAirVOpArg1(btOp), xaAirVOpArg1(bfOp)))) &&
          al_truthy(xaAirOptLSbposIsSbtrapBlkP(blocks, (blkidx.get(xaAirVOpArg1(btOp)) ?? null))) &&
          (!(al_truthy(xaAirOptLSbposOpsUse2P(xaAirVOpArg2(btOp), vsb, veq)))) &&
          (!(al_truthy(xaAirOptLSbposOpsUse2P(xaAirVOpArg2(bfOp), vsb, veq)))) &&
          (!(al_truthy(xaAirOptLSbposUsedOtherP(blocks, 0n, nb, b, vsb, veq)))) &&
          (!(xaAirOptLSbposPredSbMix(ps, b, blocks, outM, blkidx, info, null, null) === null)) &&
          (!(al_truthy(xaAirOptLSbposSsaClashP(blocks, 0n, nb, ppfx, al_len(ppfx), vSb2, vEq2)))))) {
          const pp = xaAirOptLSbposMkPreParams(xaAirBlkParams(blk), ppfx, 0n, null, null);
          const pi0 = xaAirMkInst(
            [[vSb2, "i64"]],
            "l.tc.load",
            [[sym("imm-type"), "i64"], [sym("imm-sym"), "sandbox"]],
            null,
            null,
            null
          );
          const pi1 = xaAirMkInst([[vEq2, "b1"]], "l.eq", [[sym("var"), vSb2], [sym("imm-i"), 2n]], null, null, null);
          const pterm = xaAirMkTerm(
            "br",
            [[sym("var"), vEq2], [sym("blk-ref"), trpName, null], [sym("blk-ref"), bn, tail(pp)]],
            null,
            null
          );
          const bPre = xaAirMkBlk(nb, preName, head(pp), xaAirListToVec([pi0, pi1]), pterm, null);
          const bTrp = xaAirMkBlk(
            al_wrap((nb + 1n)),
            trpName,
            null,
            xaAirListToVec(null),
            xaAirMkTerm("trap", [[sym("imm-sym"), "cap"]], null, null),
            ["cold"]
          );
          const bNew = xaAirMkBlk(
            xaAirBlkId(blk),
            bn,
            xaAirBlkParams(blk),
            xaAirListToVec(null),
            xaAirMkTerm("jump", [bfOp], xaAirTermSrc(term), xaAirTermAttrs(term)),
            xaAirBlkAttrs(blk)
          );
          const bm0 = xaAirOptLSbposRedirPreds(ps, b, preName, blocks, outM, blkidx, info, mapPut(new Map(), b, bNew));
          const merged = xaAirOptHMergeBlks(blocks, 0n, nb, bm0, null);
          return xaAirOptLAppendBlks(merged, 0n, nb, [bPre, bTrp], null);
        } else {
          return xaAirOptLSbposTrySplitLoop(tail(rpo), blocks, preds, inM, outM, blkidx, info, nb);
        }
      }
    }
  }
}

/**
 * Forward dataflow pass folding dominated `sandbox == 2` and `wp > 0` guards to compile-time b1 constants,
 * plus W12C loop-header sandbox pre-check peeling when entry has `sb=nil` and back-edges prove `sb=t`.
 */
export function xaAirOptLSbPosCore(blocks: unknown, blkidx: unknown, rrOpt: unknown, hasHnd: unknown, hasHcase: unknown): unknown {
  const nb = al_len(blocks);
  if (((nb <= 1n) || al_truthy(hasHcase))) {
    return cons(blocks, null);
  } else {
    const rr = ((rrOpt === null) ? xaAirOptBlksRpoOpt(blocks, blkidx, hasHnd) : rrOpt);
    const rpo = head(rr);
    const info = xaAirOptLSbposPrescanRpo(rpo, blocks, null, new Map(), new Map(), new Map(), new Map(), new Map(), new Map());
    if ((!(al_truthy(nth(0n, info))))) {
      return cons(blocks, null);
    } else {
      const preds = xaAirOptGvnPredsOpt(rpo, blocks, blkidx, new Map(), (al_truthy(hasHnd) ? hasHnd : hasHcase));
      if ((preds === null)) {
        return cons(blocks, null);
      } else {
        const initFixV = xaAirOptLSbposInitFixVParams(xaAirBlkParams(al_vec_ref(blocks, 0n)), new Map());
        const initBot = xaAirOptLSbposBotInit(initFixV);
        const fxp = xaAirOptLSbposFixpoint(0n, 12n, rpo, blocks, preds, blkidx, info, initBot, new Map(), new Map());
        if ((fxp === null)) {
          return cons(blocks, null);
        } else {
          const inM = head(fxp);
          const outM = tail(fxp);
          const blksM = xaAirOptLSbposRwRpo(rpo, blocks, inM, info, new Map(), new Map());
          if ((al_len(blksM) > 0n)) {
            return cons(xaAirOptHMergeBlks(blocks, 0n, nb, blksM, null), true);
          } else if ((!(al_truthy(nth(6n, info))))) {
            return cons(blocks, null);
          } else {
            const cands = xaAirOptLSbposSplitCands(rpo, blocks, preds, inM, outM, blkidx, info, null);
            const s1 = (
              (cands === null)
                ? null
                : xaAirOptLSbposTrySplitLoop(cands, blocks, preds, inM, outM, blkidx, info, nb)
            );
            const sblks = (
              (al_truthy(s1) || (cands === null))
                ? s1
                : xaAirOptLSbposTrySplitHdr(cands, blocks, preds, inM, outM, blkidx, info, nb)
            );
            if ((sblks === null)) {
              return cons(blocks, null);
            } else {
              return cons(sblks, true);
            }
          }
        }
      }
    }
  }
}

