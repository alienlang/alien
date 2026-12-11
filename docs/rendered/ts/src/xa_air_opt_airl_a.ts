// [Alien pure view (ts) | 80 fns, 0 structs | 0 effectful]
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
function al_at(v: any, i: any): any { // at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
  if (v === null) return null;
  const b = typeof v === "string" ? al_bytes(v) : v; // strings are byte strings (UTF-8)
  const k = i < 0 ? b.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= b.length) throw new Error("Index out of bounds");
  return (b instanceof Uint8Array || b instanceof Int32Array) ? BigInt(b[k]) : b[k]; // integer-typed arrays hold Numbers: widen to BigInt
}
function al_len(v: any): any { // len: nil -> 0n, strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  if (v === null) return 0n;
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
        const lxf0 = xaAirOptLFoldLoadxInst(dsts, args, facts, isrc, attrs, ci64M);
        const lxf = ((lxf0 === null) ? xaWordLFoldLoadxAdd(dsts, args, facts, isrc, attrs, defM) : lxf0);
        return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, tag0M, ci64M, cb1M, notB1M, defM, subst, ext1, tmpId, ((lxf === null) ? accKeep : xaAirOptLSrAcc(insts, i, lxf, acc, chg, true)), (al_truthy(nchgKeep) ? nchgKeep : al_bool((!(lxf === null)))));
      } else if (((c2 === 117n) &&
        al_equal(al_str(xaAirVDstType(head(dsts))), "i64") &&
        (al_equal(opstr, "l.udiv") || al_equal(opstr, "l.urem") || al_equal(opstr, "l.umulh")) &&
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
  if (al_equal(opstr, "l.umulh")) {
    return xaWordLSrUmulhStep(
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
      accKeep,
      nchgKeep,
      d0,
      dsts,
      a0,
      a1,
      ca,
      cb,
      facts,
      isrc,
      attrs,
      fit61M,
      allocM,
      fstore1
    );
  } else if ((!al_truthy(dOk))) {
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
  } else if ((al_equal(opstr, "l.sar") &&
    (!(cb === null)) &&
    (tail(cb) === 3n) &&
    (!(xaAirOptLMatchSar3Add(a0, defM, valtbl, blocks) === null)))) {
    const mr = xaAirOptLMatchSar3Add(a0, defM, valtbl, blocks);
    const nins = xaAirMkInst(dsts, "l.add", [head(mr), [sym("imm-i"), tail(mr)]], facts, isrc, attrs);
    return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, tag0M, ci64M, cb1M, notB1M, mapPut(defM, d0, [sym("add-imm"), head(mr), tail(mr)]), subst, [mapPut(fit61M, d0, true), allocM, fstore1], tmpId, xaAirOptLSrAcc(insts, i, nins, acc, chg, true), true);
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

/** True when some entry block parameter of `ps` has type `"val"`. */
// local
function xaAirPwfPtwValParamP(ps: unknown): unknown {
  if ((ps === null)) {
    return null;
  } else if (al_equal(al_str(xaAirVParamType(head(ps))), "val")) {
    return true;
  } else {
    return xaAirPwfPtwValParamP(tail(ps));
  }
}

/** Cheap AIR-H header screen matching `xa-air-ptw-analyze-fn` and `xa-air-ptw-forbid-attr-p` invariants. */
// local
function xaAirPwfPtwEligP(fn: unknown): unknown {
  const nm = xaAirFnName(fn);
  const nl = al_len(nm);
  const at = xaAirFnAttrs(fn);
  const bs = xaAirFnBlocks(fn);
  return (
    vecp(bs)
      ? (
        (al_len(bs) >= 1n)
          ? (
            al_truthy(xaAirVHasAttrP(at, "loop-opt"))
              ? (
                (!(al_truthy(xaAirVHasAttrP(at, "entry"))))
                  ? (
                    (!(al_truthy(xaAirVHasAttrP(at, "acr-preempt"))))
                      ? (
                        (!(al_truthy(xaAirVHasAttrP(at, "wproof-calls"))))
                          ? (
                            (!(al_truthy(xaAirVHasAttrP(at, "ffi-export"))))
                              ? (
                                (!al_truthy(xaAirPtwForbidAttrP(fn)))
                                  ? (
                                    (!((nl >= 5n) && al_truthy(stringEqAt(nm, al_wrap((nl - 5n)), "__pwf"))))
                                      ? xaAirPwfPtwValParamP(xaAirBlkParams(al_vec_ref(bs, 0n)))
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
      )
      : null
  );
}

/** Scan AIR-H instructions `i..n-1` for packed-vector FBIP writes and direct call or closure-capture targets. */
// local
function xaAirPwfPtwScanInsts(insts: unknown, i: unknown, n: unknown, fb: unknown, cs: unknown): unknown {
  if ((i >= n)) {
    return cons(fb, cs);
  } else {
    const ins = xaAirVInstAt(insts, i);
    const op = xaAirPwfOp(ins);
    const args = xaAirInstArgs(ins);
    if (al_equal(op, "call.rt")) {
      const k = xaAirPwfRtKind(xaAirVCalleeName(args));
      return xaAirPwfPtwScanInsts(insts, al_wrap((i + 1n)), n, (al_truthy(fb) ? fb : (al_bool((!(k === null))) && al_bool((!(al_eq(k, sym("strbuf"))))))), cs);
    } else if ((al_truthy(xaAirVCallOpP(op)) || al_equal(op, "h.clo.new"))) {
      const cn = xaAirVCalleeName(args);
      return xaAirPwfPtwScanInsts(insts, al_wrap((i + 1n)), n, fb, (stringp(cn) ? cons(cn, cs) : cs));
    } else {
      return xaAirPwfPtwScanInsts(insts, al_wrap((i + 1n)), n, fb, cs);
    }
  }
}

/** Scan AIR-H blocks `b..nb-1` for packed-vector FBIP writes and direct/tailcall/closure targets. */
// local
function xaAirPwfPtwScanBlks(blks: unknown, b: unknown, nb: unknown, fb: unknown, cs: unknown): unknown {
  if ((b >= nb)) {
    return cons(fb, cs);
  } else {
    const blk = al_vec_ref(blks, b);
    const ins = xaAirBlkInsts(blk);
    const ir = xaAirPwfPtwScanInsts(ins, 0n, xaAirVNinsts(ins), fb, cs);
    const term = xaAirBlkTerm(blk);
    const cn = (
      ((!(term === null)) && al_truthy(xaAirVCallOpP(al_str(xaAirTermOp(term)))))
        ? xaAirVCalleeName(xaAirTermArgs(term))
        : null
    );
    return xaAirPwfPtwScanBlks(blks, al_wrap((b + 1n)), nb, head(ir), (stringp(cn) ? cons(cn, tail(ir)) : tail(ir)));
  }
}

/** Record `caller` in the reverse-call adjacency map `rev` for each callee in `cs`. */
// local
function xaAirPwfPtwAddRev(cs: unknown, caller: unknown, rev: unknown): unknown {
  if ((cs === null)) {
    return rev;
  } else {
    const c = head(cs);
    const old = (rev.get(c) ?? null);
    return xaAirPwfPtwAddRev(tail(cs), caller, mapPut(rev, c, cons(caller, ((old === null) ? null : old))));
  }
}

/** Single-pass AIR-H module scan: builds `(all-names rev-calls fbip-seeds)` in O(insts). */
// local
function xaAirPwfPtwScanAll(fns: unknown, allM: unknown, rev: unknown, seeds: unknown): unknown {
  if ((fns === null)) {
    return [allM, rev, seeds];
  } else {
    const fn = head(fns);
    const nm = xaAirFnName(fn);
    const am = mapPut(allM, nm, true);
    if ((!al_truthy(xaAirPwfPtwEligP(fn)))) {
      return xaAirPwfPtwScanAll(tail(fns), am, rev, seeds);
    } else {
      const bs = xaAirFnBlocks(fn);
      const sr = xaAirPwfPtwScanBlks(bs, 0n, al_len(bs), null, null);
      return xaAirPwfPtwScanAll(tail(fns), am, xaAirPwfPtwAddRev(tail(sr), nm, rev), (al_truthy(head(sr)) ? cons(nm, seeds) : seeds));
    }
  }
}

/** Reverse-call BFS from packed-vector FBIP seeds, excluding names whose `<name>__pwf` collides with `all-m` or `flm0`. */
// local
function xaAirPwfPtwBfs(wl: unknown, rev: unknown, allM: unknown, flm0: unknown, sel: unknown): unknown {
  if ((wl === null)) {
    return sel;
  } else {
    const x = head(wl);
    const tw = (x + "__pwf");
    if ((sel.has(x) || allM.has(tw) || (!(xaSbGet(tw, flm0) === null)))) {
      return xaAirPwfPtwBfs(tail(wl), rev, allM, flm0, sel);
    } else {
      return xaAirPwfPtwBfs(xaRevPrepend((rev.get(x) ?? null), tail(wl)), rev, allM, flm0, mapPut(sel, x, true));
    }
  }
}

/** Partition `fns` into `(ptw-fns . rest-fns)` by membership in `sel`, preserving module order. */
// local
function xaAirPwfPtwPart(fns: unknown, sel: unknown, pacc: unknown, racc: unknown): unknown {
  if ((fns === null)) {
    return cons(reverse(pacc), reverse(racc));
  } else {
    const fn = head(fns);
    if (sel.has(xaAirFnName(fn))) {
      return xaAirPwfPtwPart(tail(fns), sel, cons(fn, pacc), racc);
    } else {
      return xaAirPwfPtwPart(tail(fns), sel, pacc, cons(fn, racc));
    }
  }
}

/** True when unique-param list `pu` names a packed-vector base type (or external `!any`). */
// local
function xaAirPwfPuPvecP(pu: unknown): unknown {
  if ((!pairp(pu))) {
    return null;
  } else {
    const x = head(pu);
    if ((stringp(x) &&
      (al_equal(x, "i64-vec") ||
        al_equal(x, "f64-vec") ||
        al_equal(x, "i32-vec") ||
        al_equal(x, "f32-vec") ||
        al_equal(x, "u8-vec") ||
        al_equal(x, "!any")))) {
      return true;
    } else {
      return xaAirPwfPuPvecP(tail(pu));
    }
  }
}

/** True when any function in `ks` declares a packed-vector `!`-parameter in `utbl`. */
// local
function xaAirPwfUtblKsP(ks: unknown, utbl: unknown): unknown {
  if ((ks === null)) {
    return null;
  } else {
    const ent = xaSbGetVal(head(ks), utbl);
    if ((pairp(ent) && al_truthy(xaAirPwfPuPvecP(head(ent))))) {
      return true;
    } else {
      return xaAirPwfUtblKsP(tail(ks), utbl);
    }
  }
}

/** True when `utbl` declares at least one packed-vector `!`-parameter (fast-skips `!strbuf`/`!vec`/`!map`-only modules). */
export function xaAirPwfUtblPvecP(utbl: unknown): unknown {
  if ((!al_truthy(xaUqUtblNonemptyP(utbl)))) {
    return null;
  } else {
    return xaAirPwfUtblKsP((al_truthy(xaSbHasP(" ?saw_fnmeta", utbl)) ? xaSbGetVal(" ?uq_pfns", utbl) : mapKeys(utbl)), utbl);
  }
}

/** Map of newly emitted twin names in `fns` (names absent from `all-m`), plus `nm -> fn` lookup from `pre`. */
// local
function xaAirPwfPtwFnMap(fns: unknown, acc: unknown): unknown {
  if ((fns === null)) {
    return acc;
  } else {
    return xaAirPwfPtwFnMap(tail(fns), mapPut(acc, xaAirFnName(head(fns)), head(fns)));
  }
}

/** Mark twin `nm` and every callee in `cs` that is also in `twm` as chained twins in `acc`. */
// local
function xaAirPwfPtwMarkCs(cs: unknown, nm: unknown, twm: unknown, acc: unknown): unknown {
  if ((cs === null)) {
    return acc;
  } else {
    const c = head(cs);
    return xaAirPwfPtwMarkCs(tail(cs), nm, twm, (twm.has(c) ? mapPut(mapPut(acc, nm, true), c, true) : acc));
  }
}

/** Keep only twins participating in a multi-callee/recursive twin call edge (drops standalone single-fn self-loops). */
// local
function xaAirPwfPtwChained(fns: unknown, twm: unknown, acc: unknown): unknown {
  if ((fns === null)) {
    return acc;
  } else {
    const fn = head(fns);
    const nm = xaAirFnName(fn);
    if ((!twm.has(nm))) {
      return xaAirPwfPtwChained(tail(fns), twm, acc);
    } else {
      const bs = xaAirFnBlocks(fn);
      const sr = xaAirPwfPtwScanBlks(bs, 0n, al_len(bs), null, null);
      return xaAirPwfPtwChained(tail(fns), twm, xaAirPwfPtwMarkCs(tail(sr), nm, twm, acc));
    }
  }
}

/**
 * Keep wrapped originals for twins in `keep` (restoring unwrapped `prem` fns for dropped standalone twins) and tag
 * kept twins with `("ipa-owner" orig)` for exact backtraces and `-g` symbols. Returns `(marked-fns . new-twins)`.
 */
// local
function xaAirPwfPtwFilterMark(fns: unknown, allM: unknown, keep: unknown, prem: unknown, macc: unknown, tacc: unknown): unknown {
  if ((fns === null)) {
    return cons(reverse(macc), reverse(tacc));
  } else {
    const fn = head(fns);
    const nm = xaAirFnName(fn);
    if (allM.has(nm)) {
      return xaAirPwfPtwFilterMark(tail(fns), allM, keep, prem, cons((keep.has((nm + "__pwf")) ? fn : (prem.get(nm) ?? null)), macc), tacc);
    } else if ((!keep.has(nm))) {
      return xaAirPwfPtwFilterMark(tail(fns), allM, keep, prem, macc, tacc);
    } else {
      const at = xaAirFnAttrs(fn);
      const nl = al_len(nm);
      const fn1 = (
        ((xaAirVGetAttr(at, "ipa-owner") === null) &&
          (nl > 5n) &&
          al_truthy(stringEqAt(nm, al_wrap((nl - 5n)), "__pwf")))
          ? xaAirMkFn(
            nm,
            xaAirFnParams(fn),
            xaAirFnRets(fn),
            xaAirFnEffects(fn),
            xaAirFnCaps(fn),
            xaAirFnBlocks(fn),
            xaAirFnValtbl(fn),
            xaAirFnValord(fn),
            xaAirFnBlkidx(fn),
            cons(["ipa-owner", al_sub(nm, 0n, al_wrap((nl - 5n)))], at)
          )
          : fn
      );
      return xaAirPwfPtwFilterMark(tail(fns), allM, keep, prem, cons(fn1, macc), cons(fn1, tacc));
    }
  }
}

/** Set of newly emitted twin names in `fns` (names absent from `all-m`). */
// local
function xaAirPwfPtwTwinSet(fns: unknown, allM: unknown, acc: unknown): unknown {
  if ((fns === null)) {
    return acc;
  } else {
    const nm = xaAirFnName(head(fns));
    return xaAirPwfPtwTwinSet(tail(fns), allM, (allM.has(nm) ? acc : mapPut(acc, nm, true)));
  }
}

/** Wrap pre-lowered AIR-L functions `lfns` with `'ptw-l` tags so fused M4b workers run only `xa-air-opt-l-fn-post`. */
export function xaAirPwfPtwTag(lfns: unknown, acc: unknown): unknown {
  if ((lfns === null)) {
    return reverse(acc);
  } else {
    return xaAirPwfPtwTag(tail(lfns), cons(cons(sym("ptw-l"), head(lfns)), acc));
  }
}

/**
 * Selective module-wide PTW pre-pass for parallel M4b `-O2` builds: pre-screens AIR-H functions in O(insts), lowers
 * only the reverse-call closure of packed-vector FBIP sites (via `pmap-vec` when >= 16 fns), runs `xa-air-ptw-mod-pass-safe`,
 * retains multi-callee/recursive twins with `ipa-owner`, and returns `(list hfuncs nil nil)` when zero twins remain.
 */
export function xaAirPwfPtwParPrep(hfuncs: unknown, dataKinds: unknown, modData: unknown, flm0: unknown): unknown {
  const sc = xaAirPwfPtwScanAll(hfuncs, new Map(), new Map(), null);
  const seeds = nth(2n, sc);
  if ((seeds === null)) {
    return [hfuncs, null, null];
  } else {
    const allM = nth(0n, sc);
    const sel = xaAirPwfPtwBfs(seeds, nth(1n, sc), allM, flm0, new Map());
    if ((al_len(sel) === 0n)) {
      return [hfuncs, null, null];
    } else {
      const pt = xaAirPwfPtwPart(hfuncs, sel, null, null);
      const pfns = head(pt);
      const tg = xaAirOptParTagAll(pfns, 0n, null, 0n);
      const pre = (
        ((nth(1n, tg) < 16n) || (nth(2n, tg) < 200n))
          ? xaAirOptHlFnsLoop(pfns, dataKinds, null, null)
          : (() => {
            const bks = xaAirOptParLptBuckets(nth(0n, tg), xaAirChooseNchunks(nth(1n, tg), null));
            const ts = xaAirOptParMkTasks(bks, cons(dataKinds, null), null);
            const m = xaAirOptParMergeRes(pmapVec(xaAirOptHlParChunk, ts));
            return xaAirOptParStripIdx(tail(m), null);
          })()
      );
      const mid = xaAirPtwModPassSafe(pre, modData);
      if (al_eq(mid, pre)) {
        return [hfuncs, null, null];
      } else {
        const keep = xaAirPwfPtwChained(mid, xaAirPwfPtwTwinSet(mid, allM, new Map()), new Map());
        if ((al_len(keep) === 0n)) {
          return [hfuncs, null, null];
        } else {
          const mk = xaAirPwfPtwFilterMark(mid, allM, keep, xaAirPwfPtwFnMap(pre, new Map()), null, null);
          return [tail(pt), head(mk), tail(mk)];
        }
      }
    }
  }
}

/** True for the `__xa_vec_lit` / `__xa_map_lit` heads that make a quoted pair a vector or map literal. */
export function xaQsMarkerP(hd: unknown): unknown {
  return (
    symbolp(hd)
      ? (
        (!(hd === null))
          ? (() => {
            const s = al_str(hd);
            return (al_equal(s, "__xa_vec_lit") || al_equal(s, "__xa_map_lit"));
          })()
          : null
      )
      : null
  );
}

/**
 * Route a module with pending W-proof proposals or `-O2` packed-vector `!` signatures through AIR-H lowering and
 * `xa-air-m4b-finish-hmod-par` so `xa-air-wproof-certify-fns-opt` and `xa-air-pwf-ptw-par-prep` both run.
 */
export function xaAirM4bWproofRoute(cmod: unknown, topFn: unknown, prof: unknown, chk: unknown): unknown {
  const sr = xaAirLScanCmod(cmod, topFn, null);
  const sigs = (al_truthy(xaAirErrP(sr)) ? (() => { throw new Error(tail(sr)); })() : nth(0n, tail(sr)));
  const hd = xaAirM4bLowerDefsPar(nth(1n, tail(sr)), sigs, topFn, xaAirLCmodPureCloP(cmod, true));
  const hf = (
    (al_truthy(xaCmodO2P(cmod)) &&
      (!(al_truthy(xaAirM4bNoInlineP(cmod, prof)))) &&
      (!al_truthy(xaAirWproofModuleProposalsP(cmod))))
      ? xaAirOptHKnownCloLocal(head(hd))
      : head(hd)
  );
  return xaAirM4bFinishHmodPar(cmod, topFn, prof, hf, tail(hd), chk);
}

