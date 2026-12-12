// [Alien pure view (ts) | 105 fns, 0 structs | 0 effectful]
// effects: pmap=1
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

/** Same-block `l.select` CSE and pure `i64`/`b1` def-near-use sinking. */
// local
function xaAirR2ssCmpP(op: unknown): unknown {
  return (
    al_equal(op, "l.lt") ||
    (
      al_equal(op, "l.le") ||
      (
        al_equal(op, "l.gt") ||
        (
          al_equal(op, "l.ge") ||
          (
            al_equal(op, "l.eq") ||
            (al_equal(op, "l.ne") || (al_equal(op, "l.ult") || al_equal(op, "l.ule")))
          )
        )
      )
    )
  );
}

// local
function xaAirR2ssCountSels(insts: readonly unknown[], i: bigint, n: bigint, ns: bigint): bigint {
  if ((i >= n)) {
    return ns;
  } else {
    const ins = al_vec_ref(insts, i);
    const ds = xaAirInstDsts(ins);
    const hit = (
      al_equal(al_str(xaAirInstOp(ins)), "l.select") &&
      (
        pairp(ds) &&
        (al_bool((tail(ds) === null)) && al_equal(al_str(xaAirVDstType(head(ds))), "i64"))
      )
    );
    return xaAirR2ssCountSels(insts, al_wrap((i + 1n)), n, (al_truthy(hit) ? al_wrap((ns + 1n)) : ns));
  }
}

// local
function xaAirR2ssOpKey(o: unknown): unknown {
  const tg = xaAirVOpTag(o);
  if (al_eq(tg, sym("var"))) {
    return ("v:" + xaAirVOpArg1(o));
  } else if (al_eq(tg, sym("imm-i"))) {
    return ("i:" + numberToString(xaAirVOpArg1(o)));
  } else {
    return null;
  }
}

// local
function xaAirR2ssCseSel(insts: readonly unknown[], i: bigint, n: bigint, seen: unknown, subM: unknown, acc: unknown, chg: unknown): unknown {
  if ((i >= n)) {
    return [(al_truthy(chg) ? xaAirListToVec(reverse(acc)) : insts), subM, chg];
  } else {
    const ins0 = al_vec_ref(insts, i);
    const ins = (
      (al_len(subM) === 0n)
        ? ins0
        : xaAirMkInst(
          xaAirInstDsts(ins0),
          xaAirInstOp(ins0),
          xaAirOptSubstOps(xaAirInstArgs(ins0), subM, null),
          xaAirInstFacts(ins0),
          xaAirInstSrc(ins0),
          xaAirInstAttrs(ins0)
        )
    );
    const op = al_str(xaAirInstOp(ins));
    const as = xaAirInstArgs(ins);
    const ds = xaAirInstDsts(ins);
    if ((al_equal(op, "l.select") &&
      pairp(ds) &&
      (tail(ds) === null) &&
      (xaListLen(as) === 3n) &&
      (xaAirInstFacts(ins) === null) &&
      (xaAirInstAttrs(ins) === null))) {
      const k0 = xaAirR2ssOpKey(nth(0n, as));
      const k1 = xaAirR2ssOpKey(nth(1n, as));
      const k2 = xaAirR2ssOpKey(nth(2n, as));
      if (((k0 === null) || (k1 === null) || (k2 === null))) {
        return xaAirR2ssCseSel(insts, al_wrap((i + 1n)), n, seen, subM, cons(ins, acc), chg);
      } else {
        const sk = (al_str(xaAirVDstType(head(ds))) + ("|" + (k0 + ("|" + (k1 + ("|" + k2))))));
        const hit = (seen.get(sk) ?? null);
        if ((!(hit === null))) {
          return xaAirR2ssCseSel(insts, al_wrap((i + 1n)), n, seen, mapPut(subM, xaAirVDstName(head(ds)), [sym("var"), hit]), acc, true);
        } else {
          return xaAirR2ssCseSel(insts, al_wrap((i + 1n)), n, mapPut(seen, sk, xaAirVDstName(head(ds))), subM, cons(ins, acc), chg);
        }
      }
    } else {
      return xaAirR2ssCseSel(insts, al_wrap((i + 1n)), n, seen, subM, cons(ins, acc), chg);
    }
  }
}

/** Pure non-pointer scalar ops eligible for same-block & NCA def-near-use sinking. */
export function xaAirR2ssPureSinkP(op: unknown, dty: unknown): unknown {
  return (
    (al_equal(dty, "i64") || al_equal(dty, "b1"))
      ? al_or(
        xaAirR2ssCmpP(op),
        () => (
          al_equal(op, "l.sub") ||
          (
            al_equal(op, "l.add") ||
            (al_equal(op, "l.sar") || (al_equal(op, "l.shl") || al_equal(op, "l.select")))
          )
        )
      )
      : null
  );
}

/** Non-safepoint non-call ops that only need their own operand deps flushed (everything else flushes all pending defs). */
// local
function xaAirR2ssNoBarrierP(op: unknown): unknown {
  return (
    al_equal(op, "l.storex") ||
    (
      al_equal(op, "l.store") ||
      (
        al_equal(op, "l.loadx") ||
        (
          al_equal(op, "l.load") ||
          (
            al_equal(op, "l.trunc") ||
            (
              al_equal(op, "l.sext") ||
              (
                al_equal(op, "l.zext") ||
                (
                  al_equal(op, "l.mul") ||
                  (
                    al_equal(op, "l.and") ||
                    (
                      al_equal(op, "l.or") ||
                      (al_equal(op, "l.xor") || (al_equal(op, "l.shl") || al_equal(op, "l.sar")))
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
 * Sink pure `i64`/`b1` defs right before their first use in the same block; flush all pending defs at any call/safepoint.
 * Fail-closed: if the worklist fuel ever runs out (unreachable on acyclic SSA), return original `insts` unchanged.
 */
// local
function xaAirR2ssSinkScan(insts: readonly unknown[], i: bigint, n: bigint, pendM: unknown, order: unknown, acc: unknown, chg: unknown): unknown {
  if ((i >= n)) {
    const tail_2 = xaAirR2ssFlushOrd(reverse(order), pendM, acc);
    if ((tail_2 === null)) {
      return cons(insts, null);
    } else {
      return cons((al_truthy(chg) ? xaAirListToVec(reverse(tail_2)) : insts), chg);
    }
  } else {
    const ins = al_vec_ref(insts, i);
    const op = al_str(xaAirInstOp(ins));
    const ds = xaAirInstDsts(ins);
    const as = xaAirInstArgs(ins);
    const one = (pairp(ds) && al_bool((tail(ds) === null)));
    const dn = (al_truthy(one) ? xaAirVDstName(head(ds)) : null);
    const dty = (al_truthy(one) ? al_str(xaAirVDstType(head(ds))) : "");
    if ((al_truthy(one) &&
      al_truthy(xaAirR2ssPureSinkP(op, dty)) &&
      (xaAirInstFacts(ins) === null) &&
      (xaAirInstAttrs(ins) === null))) {
      return xaAirR2ssSinkScan(insts, al_wrap((i + 1n)), n, mapPut(pendM, dn, ins), cons(dn, order), acc, chg);
    } else if (((!al_truthy(xaAirR2ssNoBarrierP(op))) ||
      (!(xaAirInstFacts(ins) === null)) ||
      (!(xaAirInstAttrs(ins) === null)))) {
      const acc1 = xaAirR2ssFlushOrd(reverse(order), pendM, acc);
      if ((acc1 === null)) {
        return cons(insts, null);
      } else {
        return xaAirR2ssSinkScan(insts, al_wrap((i + 1n)), n, new Map(), null, cons(ins, acc1), chg);
      }
    } else {
      const fl = xaAirR2ssEmitDeps(as, pendM, acc, null, al_wrap((al_wrap((4n * al_len(pendM))) + 64n)));
      if ((fl === null)) {
        return cons(insts, null);
      } else {
        return xaAirR2ssSinkScan(insts, al_wrap((i + 1n)), n, nth(1n, fl), order, cons(ins, nth(0n, fl)), (al_truthy(chg) ? chg : nth(2n, fl)));
      }
    }
  }
}

/** Emit all pending defs needed by `wl` in dependency order; returns `nil` if fuel is exhausted (fail-closed). */
// local
function xaAirR2ssEmitDeps(wl: unknown, pm: unknown, acc: unknown, did: unknown, fuel: bigint): unknown {
  if ((wl === null)) {
    return [acc, pm, did];
  } else if ((fuel <= 0n)) {
    return null;
  } else {
    const item = head(wl);
    const rest = tail(wl);
    if ((pairp(item) && al_eq(head(item), sym("emit")))) {
      const vn = tail(item);
      if (pm.has(vn)) {
        return xaAirR2ssEmitDeps(rest, mapDel(pm, vn), cons((pm.get(vn) ?? null), acc), true, al_wrap((fuel - 1n)));
      } else {
        return xaAirR2ssEmitDeps(rest, pm, acc, did, fuel);
      }
    } else if ((pairp(item) && al_eq(xaAirVOpTag(item), sym("var")))) {
      const vn = xaAirVOpArg1(item);
      if (pm.has(vn)) {
        const pi = (pm.get(vn) ?? null);
        return xaAirR2ssEmitDeps(xaAppendFast(xaAirInstArgs(pi), cons(cons(sym("emit"), vn), rest)), pm, acc, did, al_wrap((fuel - 1n)));
      } else {
        return xaAirR2ssEmitDeps(rest, pm, acc, did, fuel);
      }
    } else {
      return xaAirR2ssEmitDeps(rest, pm, acc, did, fuel);
    }
  }
}

// local
function xaAirR2ssFlushOrd(ks: unknown, pm: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return acc;
  } else {
    const vn = head(ks);
    if (pm.has(vn)) {
      const r = xaAirR2ssEmitDeps([[sym("var"), vn]], pm, acc, null, al_wrap((al_wrap((4n * al_len(pm))) + 64n)));
      if ((r === null)) {
        return null;
      } else {
        return xaAirR2ssFlushOrd(tail(ks), nth(1n, r), nth(0n, r));
      }
    } else {
      return xaAirR2ssFlushOrd(tail(ks), pm, acc);
    }
  }
}

// local
function xaAirR2ssBlks(blocks: readonly unknown[], b: bigint, nb: bigint, subM: unknown, acc: unknown, chg: unknown): unknown {
  if ((b >= nb)) {
    return [xaAirListToVec(reverse(acc)), subM, chg];
  } else {
    const blk = al_vec_ref(blocks, b);
    const iv = xaAirBlkInsts(blk);
    const ni = al_len(iv);
    if ((xaAirR2ssCountSels(iv, 0n, ni, 0n) < 3n)) {
      return xaAirR2ssBlks(blocks, al_wrap((b + 1n)), nb, subM, cons(blk, acc), chg);
    } else {
      const cr = xaAirR2ssCseSel(iv, 0n, ni, new Map(), new Map(), null, null);
      const sr = xaAirR2ssSinkScan(nth(0n, cr), 0n, al_len(nth(0n, cr)), new Map(), null, null, null);
      const bchg = al_or(nth(2n, cr), () => tail(sr));
      const nblk = (
        al_truthy(bchg)
          ? xaAirMkBlk(
            b,
            xaAirBlkName(blk),
            xaAirBlkParams(blk),
            head(sr),
            xaAirBlkTerm(blk),
            xaAirBlkAttrs(blk)
          )
          : blk
      );
      const sm1 = (
        (al_len(nth(1n, cr)) === 0n)
          ? subM
          : xaAirR2mMergeMap(mapKeys(nth(1n, cr)), nth(1n, cr), subM)
      );
      return xaAirR2ssBlks(blocks, al_wrap((b + 1n)), nb, sm1, cons(nblk, acc), (al_truthy(chg) ? chg : bchg));
    }
  }
}

/** Runs R2 typed-vector/counted-loop cleanups, GC-safe commutative GVN, and same-block `l.select` CSE + sinking. */
export function xaAirOptR2SchedSelFn(fn: unknown): unknown {
  const fn0 = xaAirOptR2GvnFn(xaAirOptR2TvecCleanFn(fn));
  if (((!al_truthy(xaAirOptLoopEnabledP(fn0))) ||
    al_truthy(xaAirVHasAttrP(xaAirFnAttrs(fn0), "ffi-export")))) {
    return fn0;
  } else {
    const blocks = xaAirFnBlocks(fn0);
    const nb = al_len(blocks);
    const r = xaAirR2ssBlks(blocks, 0n, nb, new Map(), null, null);
    if ((!(al_truthy(nth(2n, r))))) {
      return fn0;
    } else {
      const blks1 = nth(0n, r);
      const sm = nth(1n, r);
      if (((al_len(sm) > 0n) && (!(al_truthy(xaAirR2uFactsCleanP(fn0, blocks, sm)))))) {
        return fn0;
      } else {
        const blks2 = ((al_len(sm) === 0n) ? blks1 : xaAirOptApplySubstBlks(blks1, 0n, nb, sm, null));
        return xaAirOptRebuildFn(fn0, blks2);
      }
    }
  }
}

/** Entry-invariant branch unswitching for compact (`nb <= 24`) self-recursive functions. */
// local
function xaAirR2usFindPred(blocks: readonly unknown[], b: bigint, nb: bigint, b0Defs: unknown, cntM: unknown, best: unknown): unknown {
  if ((b >= nb)) {
    return best;
  } else {
    const iv = xaAirBlkInsts(al_vec_ref(blocks, b));
    const r = xaAirR2usScanInsts(iv, 0n, al_len(iv), b0Defs, cntM, best);
    return xaAirR2usFindPred(blocks, al_wrap((b + 1n)), nb, b0Defs, head(r), tail(r));
  }
}

// local
function xaAirR2usScanInsts(insts: readonly unknown[], i: bigint, n: bigint, b0Defs: unknown, cntM: unknown, best: unknown): unknown {
  if ((i >= n)) {
    return cons(cntM, best);
  } else {
    const ins = al_vec_ref(insts, i);
    const op = al_str(xaAirInstOp(ins));
    const as = xaAirInstArgs(ins);
    const ok = (
      (al_equal(op, "l.ge") || al_equal(op, "l.eq"))
        ? (
          (xaListLen(as) === 2n)
            ? (
              al_eq(xaAirVOpTag(nth(0n, as)), sym("var"))
                ? (
                  b0Defs.has(xaAirVOpArg1(nth(0n, as)))
                    ? (
                      al_eq(xaAirVOpTag(nth(1n, as)), sym("imm-i"))
                        ? xaAirS3FixnumP(xaAirVOpArg1(nth(1n, as)))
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
    if ((!al_truthy(ok))) {
      return xaAirR2usScanInsts(insts, al_wrap((i + 1n)), n, b0Defs, cntM, best);
    } else {
      const k = (op + (":" + (xaAirVOpArg1(nth(0n, as)) + (":" + numberToString(xaAirVOpArg1(nth(1n, as)))))));
      const nc = (() => {
        const o = (cntM.get(k) ?? null);
        if ((o === null)) {
          return 1n;
        } else {
          return al_wrap((o + 1n));
        }
      })();
      const nbest = (
        ((nc >= 2n) && ((best === null) || (nc > nth(0n, best))))
          ? [nc, op, xaAirVOpArg1(nth(0n, as)), xaAirVOpArg1(nth(1n, as))]
          : best
      );
      return xaAirR2usScanInsts(insts, al_wrap((i + 1n)), n, b0Defs, mapPut(cntM, k, nc), nbest);
    }
  }
}

// local
function xaAirR2usHasSelfcall(blocks: readonly unknown[], b: bigint, nb: bigint, fname: unknown): unknown {
  if ((b >= nb)) {
    return null;
  } else {
    const iv = xaAirBlkInsts(al_vec_ref(blocks, b));
    const n = al_len(iv);
    if (al_truthy(xaAirR2usScInsts(iv, 0n, n, fname))) {
      return true;
    } else {
      return xaAirR2usHasSelfcall(blocks, al_wrap((b + 1n)), nb, fname);
    }
  }
}

// local
function xaAirR2usScInsts(insts: readonly unknown[], i: bigint, n: bigint, fname: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else {
    const ins = al_vec_ref(insts, i);
    const op = al_str(xaAirInstOp(ins));
    const as = xaAirInstArgs(ins);
    if (((al_equal(op, "call") || al_equal(op, "call.u")) &&
      pairp(as) &&
      al_eq(xaAirVOpTag(head(as)), sym("imm-sym")) &&
      al_equal(al_str(xaAirVOpArg1(head(as))), fname))) {
      return true;
    } else {
      return xaAirR2usScInsts(insts, al_wrap((i + 1n)), n, fname);
    }
  }
}

// local
function xaAirR2usFoldInsts(insts: readonly unknown[], i: bigint, n: bigint, pop: unknown, pvar: unknown, pval: bigint, truth: bigint, acc: unknown): unknown {
  if ((i >= n)) {
    return xaAirListToVec(reverse(acc));
  } else {
    const ins = al_vec_ref(insts, i);
    const op = al_str(xaAirInstOp(ins));
    const as = xaAirInstArgs(ins);
    const ds = xaAirInstDsts(ins);
    const hit = (
      al_equal(op, pop) &&
      (
        pairp(ds) &&
        (
          al_bool((tail(ds) === null)) &&
          (
            al_bool((xaListLen(as) === 2n)) &&
            (
              al_eq(xaAirVOpTag(nth(0n, as)), sym("var")) &&
              (
                al_equal(xaAirVOpArg1(nth(0n, as)), pvar) &&
                (al_eq(xaAirVOpTag(nth(1n, as)), sym("imm-i")) && al_equal(xaAirVOpArg1(nth(1n, as)), pval))
              )
            )
          )
        )
      )
    );
    const nins = (
      al_truthy(hit)
        ? xaAirMkInst(
          ds,
          "l.eq",
          (
            (truth === 1n)
              ? [[sym("imm-i"), 0n], [sym("imm-i"), 0n]]
              : [[sym("imm-i"), 0n], [sym("imm-i"), 1n]]
          ),
          xaAirInstFacts(ins),
          xaAirInstSrc(ins),
          xaAirInstAttrs(ins)
        )
        : ins
    );
    return xaAirR2usFoldInsts(insts, al_wrap((i + 1n)), n, pop, pvar, pval, truth, cons(nins, acc));
  }
}

// local
function xaAirR2usCloneRest(blocks: readonly unknown[], b: bigint, nb: bigint, vren: unknown, bsetN: unknown, sfx: unknown, pop: unknown, pvar: unknown, pval: bigint, acc: unknown): unknown {
  if ((b >= nb)) {
    return reverse(acc);
  } else {
    const blk = al_vec_ref(blocks, b);
    const bn = (al_str(xaAirBlkName(blk)) + sfx);
    const nps = xaAirR2uRenDsts(xaAirBlkParams(blk), vren, null);
    const is0 = xaAirR2usFoldInsts(xaAirBlkInsts(blk), 0n, al_len(xaAirBlkInsts(blk)), pop, pvar, pval, 1n, null);
    const nis = xaAirR2uRenInsts(is0, 0n, al_len(is0), vren, bsetN, "", "", sfx, null);
    const tm = xaAirBlkTerm(blk);
    const ntm = (
      (tm === null)
        ? null
        : xaAirMkTerm(
          xaAirTermOp(tm),
          xaAirR2uRenOps(xaAirTermArgs(tm), vren, bsetN, "", "", sfx, null),
          xaAirTermSrc(tm),
          xaAirTermAttrs(tm)
        )
    );
    return xaAirR2usCloneRest(blocks, al_wrap((b + 1n)), nb, vren, bsetN, sfx, pop, pvar, pval, cons(xaAirMkBlk(-1n, bn, nps, nis, ntm, xaAirBlkAttrs(blk)), acc));
  }
}

// local
function xaAirR2usFoldFalse(blocks: readonly unknown[], b: bigint, nb: bigint, pop: unknown, pvar: unknown, pval: bigint, acc: unknown): unknown {
  if ((b >= nb)) {
    return reverse(acc);
  } else {
    const blk = al_vec_ref(blocks, b);
    const nis = xaAirR2usFoldInsts(xaAirBlkInsts(blk), 0n, al_len(xaAirBlkInsts(blk)), pop, pvar, pval, 0n, null);
    return xaAirR2usFoldFalse(blocks, al_wrap((b + 1n)), nb, pop, pvar, pval, cons(
      xaAirMkBlk(b, xaAirBlkName(blk), xaAirBlkParams(blk), nis, xaAirBlkTerm(blk), xaAirBlkAttrs(blk)),
      acc
    ));
  }
}

// local
function xaAirR2usDset(blocks: readonly unknown[], b: bigint, nb: bigint, dset: unknown, bsetN: unknown): unknown {
  if ((b >= nb)) {
    return cons(dset, bsetN);
  } else {
    const blk = al_vec_ref(blocks, b);
    const iv = xaAirBlkInsts(blk);
    const d1 = xaAirOptLoopDset(xaAirBlkParams(blk), xaAirOptLoopDsetInsts(iv, 0n, al_len(iv), dset));
    return xaAirR2usDset(blocks, al_wrap((b + 1n)), nb, d1, mapPut(bsetN, al_str(xaAirBlkName(blk)), true));
  }
}

/**
 * Check whether `pvar` is `i64` and (`pop == "l.eq"` or `pop == "l.ge"` with `(range _ hi)` where `pval == hi * 8`),
 * proving `pvar == pval` identically on the true arm!
 */
// local
function xaAirR2usExactConstP(pop: unknown, pvar: unknown, pval: bigint, b0: unknown, vt: unknown): unknown {
  return (
    al_equal(al_str(xaAirVValType(pvar, vt)), "i64")
      ? (al_equal(pop, "l.eq") ? true : (al_equal(pop, "l.ge") ? (() => {
        const iv = xaAirBlkInsts(b0);
        const n = al_len(iv);
        return xaAirR2usHiMatchP(iv, 0n, n, pvar, pval, vt);
      })() : null))
      : null
  );
}

// local
function xaAirR2usHiMatchP(insts: readonly unknown[], i: bigint, n: bigint, pvar: unknown, pval: bigint, vt: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else {
    const ins = al_vec_ref(insts, i);
    const ds = xaAirInstDsts(ins);
    const as = xaAirInstArgs(ins);
    if ((pairp(ds) &&
      (tail(ds) === null) &&
      al_equal(xaAirVDstName(head(ds)), pvar) &&
      al_equal(al_str(xaAirInstOp(ins)), "l.val.bits") &&
      pairp(as) &&
      al_eq(xaAirVOpTag(head(as)), sym("var")))) {
      const fs = xaAirVValFacts(xaAirVOpArg1(head(as)), vt);
      const rg = (al_truthy(xaAirOptTagsHasP(fs, "fix")) ? xaAirOptBwRangeFact(fs) : null);
      return (
        (!(rg === null))
          ? (al_truthy(xaAirS3FixnumP(tail(rg))) ? al_equal((tail(rg) * 8n), pval) : null)
          : null
      );
    } else {
      return xaAirR2usHiMatchP(insts, al_wrap((i + 1n)), n, pvar, pval, vt);
    }
  }
}

/** Also propagate `pvar == pval` through pure `b0` derived defs (`l.sar pvar 3`, `l.add pvar k`, `l.sub pvar k`) on the true arm! */
// local
function xaAirR2usB0ConstMap(insts: readonly unknown[], i: bigint, n: bigint, sm: unknown): unknown {
  if ((i >= n)) {
    return sm;
  } else {
    const ins = al_vec_ref(insts, i);
    const op = al_str(xaAirInstOp(ins));
    const ds = xaAirInstDsts(ins);
    const as = xaAirInstArgs(ins);
    const one = (
      pairp(ds) &&
      (
        al_bool((tail(ds) === null)) &&
        (
          al_bool((xaListLen(as) === 2n)) &&
          (al_bool((xaAirInstFacts(ins) === null)) && al_bool((xaAirInstAttrs(ins) === null)))
        )
      )
    );
    const dn = (al_truthy(one) ? xaAirVDstName(head(ds)) : "");
    const a0 = (
      al_truthy(one)
        ? (() => {
          const o = nth(0n, as);
          if (al_eq(xaAirVOpTag(o), sym("imm-i"))) {
            return xaAirVOpArg1(o);
          } else if ((al_eq(xaAirVOpTag(o), sym("var")) && sm.has(xaAirVOpArg1(o)))) {
            return xaAirVOpArg1((sm.get(xaAirVOpArg1(o)) ?? null));
          } else {
            return null;
          }
        })()
        : null
    );
    const a1 = (
      al_truthy(one)
        ? (() => {
          const o = nth(1n, as);
          if (al_eq(xaAirVOpTag(o), sym("imm-i"))) {
            return xaAirVOpArg1(o);
          } else if ((al_eq(xaAirVOpTag(o), sym("var")) && sm.has(xaAirVOpArg1(o)))) {
            return xaAirVOpArg1((sm.get(xaAirVOpArg1(o)) ?? null));
          } else {
            return null;
          }
        })()
        : null
    );
    const kv = (((a0 === null) ||
      (a1 === null) ||
      (!al_truthy(xaAirS3FixnumP(a0))) ||
      (!al_truthy(xaAirS3FixnumP(a1)))) ? null : ((al_equal(op, "l.sar") && (a1 >= 0n) && (a1 <= 30n)) ? xaAirDpSarExact(a0, a1) : ((al_equal(op, "l.add") &&
      (a0 >= -1000000000n) &&
      (a0 <= 1000000000n) &&
      (a1 >= -1000000000n) &&
      (a1 <= 1000000000n)) ? (a0 + a1) : ((al_equal(op, "l.sub") &&
      (a0 >= -1000000000n) &&
      (a0 <= 1000000000n) &&
      (a1 >= -1000000000n) &&
      (a1 <= 1000000000n)) ? (a0 - a1) : null))));
    return xaAirR2usB0ConstMap(insts, al_wrap((i + 1n)), n, ((kv === null) ? sm : mapPut(sm, dn, [sym("imm-i"), kv])));
  }
}

// local
function xaAirR2usSubBlks(blks: unknown, sm: unknown, acc: unknown): unknown {
  if ((blks === null)) {
    return reverse(acc);
  } else {
    const blk = head(blks);
    const iv = xaAirBlkInsts(blk);
    const tm = xaAirBlkTerm(blk);
    const ni = xaAirR2rlSubInsts(iv, sm);
    const nt = (
      (tm === null)
        ? null
        : xaAirMkTerm(
          xaAirTermOp(tm),
          xaAirOptSubstOps(xaAirTermArgs(tm), sm, null),
          xaAirTermSrc(tm),
          xaAirTermAttrs(tm)
        )
    );
    return xaAirR2usSubBlks(tail(blks), sm, cons(
      xaAirMkBlk(xaAirBlkId(blk), xaAirBlkName(blk), xaAirBlkParams(blk), ni, nt, xaAirBlkAttrs(blk)),
      acc
    ));
  }
}

/** Allow `nb <= 96` when the folded true arm eliminates self-calls and stays compact (`nb1 <= nb + 32`, e.g. `c == 7` frameless leaf!). */
export function xaAirOptR2UnswitchLeafFn(fn: unknown): unknown {
  const blocks = xaAirFnBlocks(fn);
  const nb = al_len(blocks);
  const at = xaAirFnAttrs(fn);
  if (((!al_truthy(xaAirOptLoopEnabledP(fn))) ||
    al_truthy(xaAirVHasAttrP(at, "opt-size")) ||
    al_truthy(xaAirVHasAttrP(at, "wproof-body")) ||
    (nb < 4n) ||
    (nb > 96n) ||
    al_truthy(xaAirOptHasHandlerP(blocks, 0n, nb)) ||
    (!(al_truthy(xaAirR2usHasSelfcall(blocks, 1n, nb, al_str(xaAirFnName(fn)))))))) {
    return fn;
  } else {
    const b0 = al_vec_ref(blocks, 0n);
    const tm0 = xaAirBlkTerm(b0);
    const top0 = ((tm0 === null) ? "" : al_str(xaAirTermOp(tm0)));
    if (((!(al_equal(top0, "jump") || al_equal(top0, "br"))) ||
      (!(xaAirTermAttrs(tm0) === null)) ||
      al_truthy(xaAirVHasAttrP(xaAirBlkAttrs(b0), "loop-header")))) {
      return fn;
    } else {
      const b0Defs = xaAirOptLoopDset(
        xaAirBlkParams(b0),
        xaAirOptLoopDsetInsts(xaAirBlkInsts(b0), 0n, al_len(xaAirBlkInsts(b0)), new Map())
      );
      const best = xaAirR2usFindPred(blocks, 1n, nb, b0Defs, new Map(), null);
      if ((best === null)) {
        return fn;
      } else {
        const pop = nth(1n, best);
        const pvar = nth(2n, best);
        const pval = nth(3n, best);
        const vt = xaAirFnValtbl(fn);
        const bi = xaAirFnBlkidx(fn);
        const cnm = xaAirOptLoopFreshBlk("_r2us_c", "", 0n, vt, new Map());
        const b0fNm = xaAirOptLoopFreshBlk("us_f0_", "", 0n, bi, new Map());
        const b0tNm = xaAirOptLoopFreshBlk("us_t0_", "", 0n, bi, mapPut(new Map(), b0fNm, true));
        const db = xaAirR2usDset(blocks, 1n, nb, new Map(), new Map());
        const bsetN = tail(db);
        const tsm = (
          al_truthy(xaAirR2usExactConstP(pop, pvar, pval, b0, vt))
            ? xaAirR2usB0ConstMap(xaAirBlkInsts(b0), 0n, al_len(xaAirBlkInsts(b0)), mapPut(new Map(), pvar, [sym("imm-i"), pval]))
            : new Map()
        );
        if ((!(al_truthy(xaAirR2uFactsCleanP(fn, blocks, xaAirR2mMergeMap(mapKeys(tsm), tsm, head(db))))))) {
          return fn;
        } else {
          const vt1 = mapPut(vt, cnm, true);
          const bi1 = mapPut(mapPut(bi, b0fNm, true), b0tNm, true);
          const sfx = xaAirR2PickSfx("_ust", mapKeys(head(db)), mapKeys(bsetN), vt1, bi1, 0n);
          const vren = xaAirR2uBuildVren(mapKeys(head(db)), sfx, new Map());
          const b0Is = xaAirListToVec(
            xaAppendFast(
              reverse(xaAirOptGvnPrefix(xaAirBlkInsts(b0), 0n, al_len(xaAirBlkInsts(b0)), null)),
              [xaAirMkInst([[cnm, "b1"]], pop, [[sym("var"), pvar], [sym("imm-i"), pval]], null, null, null)]
            )
          );
          const fBlks = xaAirR2usFoldFalse(blocks, 1n, nb, pop, pvar, pval, null);
          const tBlks0 = xaAirR2usCloneRest(blocks, 1n, nb, vren, bsetN, sfx, pop, pvar, pval, null);
          const tBlks = ((al_len(tsm) > 0n) ? xaAirR2usSubBlks(tBlks0, tsm, null) : tBlks0);
          const allBlks = (
            al_equal(top0, "jump")
              ? (() => {
                const tRef = head(xaAirTermArgs(tm0));
                const tRefCl = [sym("blk-ref"), (al_str(xaAirVOpArg1(tRef)) + sfx), nth(2n, tRef)];
                const nb0 = xaAirMkBlk(
                  0n,
                  xaAirBlkName(b0),
                  xaAirBlkParams(b0),
                  b0Is,
                  xaAirMkTerm("br", [[sym("var"), cnm], tRefCl, tRef], xaAirTermSrc(tm0), null),
                  xaAirBlkAttrs(b0)
                );
                return cons(nb0, xaAppendFast(fBlks, tBlks));
              })()
              : (() => {
                const nb0 = xaAirMkBlk(
                  0n,
                  xaAirBlkName(b0),
                  xaAirBlkParams(b0),
                  b0Is,
                  xaAirMkTerm(
                    "br",
                    [[sym("var"), cnm], [sym("blk-ref"), b0tNm, null], [sym("blk-ref"), b0fNm, null]],
                    xaAirTermSrc(tm0),
                    null
                  ),
                  xaAirBlkAttrs(b0)
                );
                const b0f = xaAirMkBlk(-1n, b0fNm, null, xaAirListToVec(null), tm0, null);
                const b0t = xaAirMkBlk(
                  -1n,
                  b0tNm,
                  null,
                  xaAirListToVec(null),
                  xaAirMkTerm(
                    "br",
                    xaAirR2uRenOps(xaAirTermArgs(tm0), vren, bsetN, "", "", sfx, null),
                    xaAirTermSrc(tm0),
                    null
                  ),
                  null
                );
                return cons(nb0, cons(b0f, cons(b0t, xaAppendFast(fBlks, tBlks))));
              })()
          );
          const f1 = xaAirOptLFnCore(xaAirOptRebuildFn(fn, xaAirListToVec(allBlks)));
          if (((al_len(xaAirFnBlocks(f1)) <= al_wrap((nb + 32n))) &&
            (xaAirR2usCountCalls(xaAirFnBlocks(f1), 0n, al_len(xaAirFnBlocks(f1)), al_str(xaAirFnName(fn)), 0n) <= xaAirR2usCountCalls(blocks, 0n, nb, al_str(xaAirFnName(fn)), 0n)))) {
            return f1;
          } else {
            return fn;
          }
        }
      }
    }
  }
}

/** Correlated-branch jump threading across 0/1-param `(l.eq x K)` join blocks (stops at handlers & `inst-tgts`). */
// local
function xaAirR2jtFacts(b: bigint, blocks: unknown, idom: unknown, predCnt: unknown, defM: unknown, instTgts: unknown, eqM: unknown, neM: unknown, fuel: bigint): unknown {
  if (((b <= 0n) ||
    (fuel <= 0n) ||
    al_truthy(xaAirVHasAttrP(xaAirBlkAttrs(al_vec_ref(blocks, b)), "handler")) ||
    instTgts.has(al_str(xaAirBlkName(al_vec_ref(blocks, b)))))) {
    return cons(eqM, neM);
  } else {
    const p = (idom.get(b) ?? null);
    if (((p === null) || (p === b))) {
      return cons(eqM, neM);
    } else {
      const pblk = al_vec_ref(blocks, p);
      const bnm = al_str(xaAirBlkName(al_vec_ref(blocks, b)));
      const tm = xaAirBlkTerm(pblk);
      const tas = (
        (al_equal((predCnt.get(b) ?? null), 1n) &&
          (!(tm === null)) &&
          al_equal(al_str(xaAirTermOp(tm)), "br"))
          ? xaAirTermArgs(tm)
          : null
      );
      const ok = (
        al_bool((xaListLen(tas) >= 3n)) &&
        (
          al_eq(xaAirVOpTag(nth(0n, tas)), sym("var")) &&
          (
            al_eq(xaAirVOpTag(nth(1n, tas)), sym("blk-ref")) &&
            (
              al_eq(xaAirVOpTag(nth(2n, tas)), sym("blk-ref")) &&
              al_bool((!(al_equal(al_str(xaAirVOpArg1(nth(1n, tas))), al_str(xaAirVOpArg1(nth(2n, tas)))))))
            )
          )
        )
      );
      const isT = (al_truthy(ok) ? al_equal(al_str(xaAirVOpArg1(nth(1n, tas))), bnm) : null);
      const isF = (al_truthy(ok) ? al_equal(al_str(xaAirVOpArg1(nth(2n, tas))), bnm) : null);
      const ci = ((al_truthy(isT) || al_truthy(isF)) ? (defM.get(xaAirVOpArg1(nth(0n, tas))) ?? null) : null);
      const cop = ((ci === null) ? "" : al_str(xaAirInstOp(ci)));
      const cas = ((ci === null) ? null : xaAirInstArgs(ci));
      const ceq = (
        (al_equal(cop, "l.eq") || al_equal(cop, "l.ne"))
          ? (
            (xaListLen(cas) === 2n)
              ? (
                al_eq(xaAirVOpTag(nth(0n, cas)), sym("var"))
                  ? (
                    al_eq(xaAirVOpTag(nth(1n, cas)), sym("imm-i"))
                      ? xaAirS3FixnumP(xaAirVOpArg1(nth(1n, cas)))
                      : null
                  )
                  : null
              )
              : null
          )
          : null
      );
      const vn = (al_truthy(ceq) ? xaAirVOpArg1(nth(0n, cas)) : null);
      const kv = (al_truthy(ceq) ? xaAirVOpArg1(nth(1n, cas)) : 0n);
      const holdsEq = (
        al_truthy(ceq)
          ? al_or(
            (al_truthy(isT) ? al_equal(cop, "l.eq") : null),
            () => (al_truthy(isF) ? al_equal(cop, "l.ne") : null)
          )
          : null
      );
      const holdsNe = (
        al_truthy(ceq)
          ? al_or(
            (al_truthy(isF) ? al_equal(cop, "l.eq") : null),
            () => (al_truthy(isT) ? al_equal(cop, "l.ne") : null)
          )
          : null
      );
      const em1 = ((al_truthy(holdsEq) && (!eqM.has(vn))) ? mapPut(eqM, vn, kv) : eqM);
      const nm1 = (al_truthy(holdsNe) ? mapPut(neM, (vn + (":" + numberToString(kv))), true) : neM);
      return xaAirR2jtFacts(p, blocks, idom, predCnt, defM, instTgts, em1, nm1, al_wrap((fuel - 1n)));
    }
  }
}

/** Match a 1-instruction `(l.eq x (i K))` + `br` join block `J` (0/1 param; no `inst-tgts`, no `term-attrs`, no facts/escape). */
// local
function xaAirR2jtMatchJoin(fn: unknown, jblk: unknown, jid: bigint, blocks: unknown, nb: bigint, instTgts: unknown): unknown {
  const iv = xaAirBlkInsts(jblk);
  const tm = xaAirBlkTerm(jblk);
  const jat = xaAirBlkAttrs(jblk);
  const jps = xaAirBlkParams(jblk);
  if (((!(al_len(iv) === 1n)) ||
    (tm === null) ||
    (!(al_equal(al_str(xaAirTermOp(tm)), "br"))) ||
    (!(xaAirTermAttrs(tm) === null)) ||
    instTgts.has(al_str(xaAirBlkName(jblk))) ||
    al_truthy(xaAirVHasAttrP(jat, "handler")) ||
    al_truthy(xaAirVHasAttrP(jat, "loop-header")) ||
    (pairp(jps) && pairp(tail(jps))))) {
    return null;
  } else {
    const ci = al_vec_ref(iv, 0n);
    const ds = xaAirInstDsts(ci);
    const cas = xaAirInstArgs(ci);
    const tas = xaAirTermArgs(tm);
    const p0 = (pairp(jps) ? xaAirVParamName(head(jps)) : null);
    const cd = ((pairp(ds) && (tail(ds) === null)) ? xaAirVDstName(head(ds)) : null);
    const escD = ((cd === null) ? new Map() : ((p0 === null) ? mapPut(new Map(), cd, true) : mapPut(mapPut(new Map(), p0, true), cd, true)));
    const p0Ok = (
      (!(cd === null))
        ? (
          (xaAirInstFacts(ci) === null)
            ? (
              al_truthy(xaAirR2jtAttrsOkP(xaAirInstAttrs(ci)))
                ? (
                  ((p0 === null) ||
                    (!(al_equal(p0, ((pairp(cas) && al_eq(xaAirVOpTag(nth(0n, cas)), sym("var"))) ? xaAirVOpArg1(nth(0n, cas)) : "")))))
                    ? (
                      al_truthy(xaAirR2uNoEsc(blocks, 0n, nb, mapPut(new Map(), jid, true), escD))
                        ? xaAirR2uFactsCleanP(fn, blocks, escD)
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
    if ((al_truthy(p0Ok) &&
      al_equal(al_str(xaAirInstOp(ci)), "l.eq") &&
      (xaListLen(cas) === 2n) &&
      al_eq(xaAirVOpTag(nth(0n, cas)), sym("var")) &&
      al_eq(xaAirVOpTag(nth(1n, cas)), sym("imm-i")) &&
      al_truthy(xaAirS3FixnumP(xaAirVOpArg1(nth(1n, cas)))) &&
      (xaListLen(tas) >= 3n) &&
      al_eq(xaAirVOpTag(nth(0n, tas)), sym("var")) &&
      al_equal(xaAirVOpArg1(nth(0n, tas)), cd) &&
      al_eq(xaAirVOpTag(nth(1n, tas)), sym("blk-ref")) &&
      al_eq(xaAirVOpTag(nth(2n, tas)), sym("blk-ref")) &&
      al_truthy(xaAirR2uNoEscOps(nth(2n, nth(1n, tas)), mapPut(new Map(), cd, true))) &&
      al_truthy(xaAirR2uNoEscOps(nth(2n, nth(2n, tas)), mapPut(new Map(), cd, true))))) {
      return [xaAirVOpArg1(nth(0n, cas)), xaAirVOpArg1(nth(1n, cas)), nth(1n, tas), nth(2n, tas), p0];
    } else {
      return null;
    }
  }
}

// local
function xaAirR2jtTgtOkP(bref: unknown, blkidx: unknown, blocks: unknown, instTgts: unknown): unknown {
  const nm = al_str(xaAirVOpArg1(bref));
  const sid = (blkidx.get(nm) ?? null);
  return (
    (!(sid === null))
      ? (
        (!instTgts.has(nm))
          ? (() => {
            const sat = xaAirBlkAttrs(al_vec_ref(blocks, sid));
            return (
              al_bool((!(al_truthy(xaAirVHasAttrP(sat, "handler"))))) &&
              al_bool((!(al_truthy(xaAirVHasAttrP(sat, "loop-header")))))
            );
          })()
          : null
      )
      : null
  );
}

// local
function xaAirR2jtScan(fn: unknown, blocks: readonly unknown[], b: bigint, nb: bigint, blkidx: unknown, idom: unknown, predCnt: unknown, defM: unknown, instTgts: unknown, acc: unknown, chg: unknown): unknown {
  if ((b >= nb)) {
    return cons((al_truthy(chg) ? xaAirListToVec(reverse(acc)) : blocks), chg);
  } else {
    const blk = al_vec_ref(blocks, b);
    const tm = xaAirBlkTerm(blk);
    if (((tm === null) ||
      (!(al_equal(al_str(xaAirTermOp(tm)), "jump"))) ||
      (!(xaAirTermAttrs(tm) === null)))) {
      return xaAirR2jtScan(fn, blocks, al_wrap((b + 1n)), nb, blkidx, idom, predCnt, defM, instTgts, cons(blk, acc), chg);
    } else {
      const bref = head(xaAirTermArgs(tm));
      const jid = (blkidx.get(al_str(xaAirVOpArg1(bref))) ?? null);
      const mj = (
        ((!(jid === null)) && (!(jid === b)))
          ? xaAirR2jtMatchJoin(fn, al_vec_ref(blocks, jid), jid, blocks, nb, instTgts)
          : null
      );
      if ((mj === null)) {
        return xaAirR2jtScan(fn, blocks, al_wrap((b + 1n)), nb, blkidx, idom, predCnt, defM, instTgts, cons(blk, acc), chg);
      } else {
        const fs = xaAirR2jtFacts(b, blocks, idom, predCnt, defM, instTgts, new Map(), new Map(), 24n);
        const eqV = (head(fs).get(nth(0n, mj)) ?? null);
        const isT = (al_bool((!(eqV === null))) && al_equal(eqV, nth(1n, mj)));
        const isF = (
          (al_bool((!(eqV === null))) && al_bool((!(al_equal(eqV, nth(1n, mj)))))) ||
          al_bool(tail(fs).has((nth(0n, mj) + (":" + numberToString(nth(1n, mj))))))
        );
        const rawRef = (al_truthy(isT) ? nth(2n, mj) : nth(3n, mj));
        if (((!(al_truthy(isT) || al_truthy(isF))) ||
          (!(al_truthy(xaAirR2jtTgtOkP(rawRef, blkidx, blocks, instTgts)))))) {
          return xaAirR2jtScan(fn, blocks, al_wrap((b + 1n)), nb, blkidx, idom, predCnt, defM, instTgts, cons(blk, acc), chg);
        } else {
          const p0 = nth(4n, mj);
          const jargs = nth(2n, bref);
          const newRef = (
            ((!(p0 === null)) && pairp(jargs))
              ? head(xaAirOptSubstOps([rawRef], mapPut(new Map(), p0, head(jargs)), null))
              : rawRef
          );
          const nbk = xaAirMkBlk(
            b,
            xaAirBlkName(blk),
            xaAirBlkParams(blk),
            xaAirBlkInsts(blk),
            xaAirMkTerm("jump", [newRef], xaAirTermSrc(tm), null),
            xaAirBlkAttrs(blk)
          );
          return xaAirR2jtScan(fn, blocks, al_wrap((b + 1n)), nb, blkidx, idom, predCnt, defM, instTgts, cons(nbk, acc), true);
        }
      }
    }
  }
}

// local
function xaAirR2jtRounds(fn: unknown, rem: bigint): unknown {
  if ((rem <= 0n)) {
    return fn;
  } else {
    const blocks = xaAirFnBlocks(fn);
    const nb = al_len(blocks);
    if ((nb < 4n)) {
      return fn;
    } else {
      const bi = xaAirFnBlkidx(fn);
      const idom = nth(2n, xaAirOptBlksPri(blocks, bi));
      const predCnt = xaAirOptLDpPredCounts(blocks, 0n, nb, bi, new Map());
      const defM = nth(0n, xaAirR1ScanBlks(blocks, 0n, nb, new Map(), new Map(), new Map(), new Map()));
      const instTgts = xaAirDbpInstTgtsBlks(blocks, 0n, nb, new Map());
      const r = xaAirR2jtScan(fn, blocks, 0n, nb, bi, idom, predCnt, defM, instTgts, null, null);
      if ((!al_truthy(tail(r)))) {
        return fn;
      } else {
        return xaAirR2jtRounds(xaAirOptLCfgDce(xaAirOptRebuildFn(fn, head(r))), al_wrap((rem - 1n)));
      }
    }
  }
}

export function xaAirOptR2JthreadFn(fn: unknown): unknown {
  if ((!al_truthy(xaAirOptLoopEnabledP(fn)))) {
    return fn;
  } else {
    return xaAirR2jtRounds(fn, 4n);
  }
}

// local
function xaAirR2usCountCalls(blocks: readonly unknown[], b: bigint, nb: bigint, fname: unknown, acc: bigint): bigint {
  if ((b >= nb)) {
    return acc;
  } else {
    return xaAirR2usCountCalls(blocks, al_wrap((b + 1n)), nb, fname, xaAirR2usCcInsts(xaAirBlkInsts(al_vec_ref(blocks, b)), 0n, al_len(xaAirBlkInsts(al_vec_ref(blocks, b))), fname, acc));
  }
}

// local
function xaAirR2usCcInsts(insts: readonly unknown[], i: bigint, n: bigint, fname: unknown, acc: bigint): bigint {
  if ((i >= n)) {
    return acc;
  } else {
    const ins = al_vec_ref(insts, i);
    const op = al_str(xaAirInstOp(ins));
    const as = xaAirInstArgs(ins);
    const hit = (
      (al_equal(op, "call") || al_equal(op, "call.u")) &&
      (
        pairp(as) &&
        (
          al_eq(xaAirVOpTag(head(as)), sym("imm-sym")) &&
          al_equal(al_str(xaAirVOpArg1(head(as))), fname)
        )
      )
    );
    return xaAirR2usCcInsts(insts, al_wrap((i + 1n)), n, fname, (al_truthy(hit) ? al_wrap((acc + 1n)) : acc));
  }
}

/**
 * W2B-2: Preheader-guarded 4x unrolling of tight strided single-store `nogc` inner loops
 * (`for (k = k0; k <= lim; k += step) buf[k] = val;`) -> 4 stores per branch + 0..3 cleanup tail.
 */
// local
function xaAirR2s2Find(fn: unknown, blocks: readonly unknown[], b: bigint, nb: bigint, blkidx: unknown, predsM: unknown, idom: unknown, instTgts: unknown): unknown {
  if ((b >= nb)) {
    return null;
  } else {
    const hblk = al_vec_ref(blocks, b);
    const hnm = al_str(xaAirBlkName(hblk));
    const hat = xaAirBlkAttrs(hblk);
    const ps = (predsM.get(b) ?? null);
    const hps = xaAirBlkParams(hblk);
    if (((!(al_truthy(xaAirVHasAttrP(hat, "loop-header")))) ||
      al_truthy(xaAirVHasAttrP(hat, "handler")) ||
      instTgts.has(hnm) ||
      (!(xaListLen(ps) === 2n)))) {
      return xaAirR2s2Find(fn, blocks, al_wrap((b + 1n)), nb, blkidx, predsM, idom, instTgts);
    } else {
      const p0 = nth(0n, ps);
      const p1 = nth(1n, ps);
      const pre = ((al_truthy(xaAirR1DomP(b, p0, idom, nb)) && (!(al_truthy(xaAirR1DomP(b, p1, idom, nb))))) ? p1 : ((al_truthy(xaAirR1DomP(b, p1, idom, nb)) && (!(al_truthy(xaAirR1DomP(b, p0, idom, nb))))) ? p0 : -1n));
      const lat = ((pre === p0) ? p1 : p0);
      const pblk = ((pre >= 0n) ? al_vec_ref(blocks, pre) : null);
      const lblk = ((pre >= 0n) ? al_vec_ref(blocks, lat) : null);
      const ptm = ((pblk === null) ? null : xaAirBlkTerm(pblk));
      const htm = xaAirBlkTerm(hblk);
      const his = xaAirBlkInsts(hblk);
      const ltm = ((lblk === null) ? null : xaAirBlkTerm(lblk));
      const lis = ((lblk === null) ? null : xaAirBlkInsts(lblk));
      if (((pre < 0n) ||
        (ptm === null) ||
        (!(al_equal(al_str(xaAirTermOp(ptm)), "jump"))) ||
        (!(xaAirTermAttrs(ptm) === null)) ||
        al_truthy(xaAirVHasAttrP(xaAirBlkAttrs(pblk), "handler")) ||
        instTgts.has(al_str(xaAirBlkName(pblk))) ||
        (htm === null) ||
        (!(al_equal(al_str(xaAirTermOp(htm)), "br"))) ||
        (!(xaAirTermAttrs(htm) === null)) ||
        (!(al_len(his) === 1n)) ||
        (ltm === null) ||
        (!(al_equal(al_str(xaAirTermOp(ltm)), "jump"))) ||
        (!(xaAirTermAttrs(ltm) === null)) ||
        (!(al_len(lis) === 2n)) ||
        al_truthy(xaAirVHasAttrP(xaAirBlkAttrs(lblk), "handler")) ||
        instTgts.has(al_str(xaAirBlkName(lblk))) ||
        (!(xaListLen(hps) === 2n)) ||
        (!(al_equal(al_str(xaAirVParamType(nth(1n, hps))), "i64"))) ||
        (!(xaAirBlkParams(lblk) === null)))) {
        return xaAirR2s2Find(fn, blocks, al_wrap((b + 1n)), nb, blkidx, predsM, idom, instTgts);
      } else {
        const ci = al_vec_ref(his, 0n);
        const cas = xaAirInstArgs(ci);
        const htas = xaAirTermArgs(htm);
        const stIns = al_vec_ref(lis, 0n);
        const addIns = al_vec_ref(lis, 1n);
        const stAs = xaAirInstArgs(stIns);
        const addAs = xaAirInstArgs(addIns);
        const p0nm = xaAirVParamName(nth(0n, hps));
        const ivnm = xaAirVParamName(nth(1n, hps));
        const cds = xaAirInstDsts(ci);
        const cdnm = ((pairp(cds) && (tail(cds) === null)) ? xaAirVDstName(head(cds)) : null);
        const ltas = nth(2n, head(xaAirTermArgs(ltm)));
        const exAs = (
          ((xaListLen(htas) >= 3n) && al_eq(xaAirVOpTag(nth(1n, htas)), sym("blk-ref")))
            ? nth(2n, nth(1n, htas))
            : null
        );
        const stTy = (
          (pairp(stAs) && al_eq(xaAirVOpTag(nth(0n, stAs)), sym("imm-type")))
            ? al_str(xaAirVOpArg1(nth(0n, stAs)))
            : ""
        );
        const rawSt = (
          al_equal(stTy, "i8") ||
          (
            al_equal(stTy, "i16") ||
            (
              al_equal(stTy, "i32") ||
              (al_equal(stTy, "i64") || (al_equal(stTy, "f32") || al_equal(stTy, "f64")))
            )
          )
        );
        const ok = (
          (!(cdnm === null))
            ? (
              al_truthy(rawSt)
                ? (
                  al_equal(al_str(xaAirInstOp(ci)), "l.gt")
                    ? (
                      (xaListLen(cas) === 2n)
                        ? (
                          (xaAirInstFacts(ci) === null)
                            ? (
                              al_truthy(xaAirR2jtAttrsOkP(xaAirInstAttrs(ci)))
                                ? (
                                  (xaAirInstFacts(addIns) === null)
                                    ? (
                                      al_truthy(xaAirR2jtAttrsOkP(xaAirInstAttrs(addIns)))
                                        ? (
                                          al_eq(xaAirVOpTag(nth(0n, cas)), sym("var"))
                                            ? (
                                              al_equal(xaAirVOpArg1(nth(0n, cas)), ivnm)
                                                ? (
                                                  al_eq(xaAirVOpTag(nth(1n, cas)), sym("imm-i"))
                                                    ? (
                                                      al_truthy(xaAirS3FixnumP(xaAirVOpArg1(nth(1n, cas))))
                                                        ? (
                                                          (xaAirVOpArg1(nth(1n, cas)) > 8n)
                                                            ? (
                                                              (xaAirVOpArg1(nth(1n, cas)) <= 1000000000n)
                                                                ? (
                                                                  al_eq(xaAirVOpTag(nth(0n, htas)), sym("var"))
                                                                    ? (
                                                                      al_equal(xaAirVOpArg1(nth(0n, htas)), cdnm)
                                                                        ? (
                                                                          pairp(exAs)
                                                                            ? (
                                                                              (tail(exAs) === null)
                                                                                ? (
                                                                                  al_eq(xaAirVOpTag(head(exAs)), sym("var"))
                                                                                    ? (
                                                                                      al_equal(xaAirVOpArg1(head(exAs)), p0nm)
                                                                                        ? (
                                                                                          al_eq(xaAirVOpTag(nth(2n, htas)), sym("blk-ref"))
                                                                                            ? (
                                                                                              al_equal((blkidx.get(xaAirVOpArg1(nth(2n, htas))) ?? null), lat)
                                                                                                ? (
                                                                                                  al_truthy(xaAirR2uNoEsc(
                                                                                                    blocks,
                                                                                                    0n,
                                                                                                    nb,
                                                                                                    mapPut(mapPut(new Map(), b, true), lat, true),
                                                                                                    mapPut(mapPut(mapPut(new Map(), p0nm, true), ivnm, true), cdnm, true)
                                                                                                  ))
                                                                                                    ? (
                                                                                                      al_equal(al_str(xaAirInstOp(stIns)), "l.storex")
                                                                                                        ? (
                                                                                                          (xaListLen(stAs) === 6n)
                                                                                                            ? (
                                                                                                              (xaAirInstAttrs(stIns) === null)
                                                                                                                ? (
                                                                                                                  (xaAirInstFacts(stIns) === null)
                                                                                                                    ? (
                                                                                                                      al_eq(xaAirVOpTag(nth(1n, stAs)), sym("var"))
                                                                                                                        ? (
                                                                                                                          al_equal(xaAirVOpArg1(nth(1n, stAs)), p0nm)
                                                                                                                            ? (
                                                                                                                              al_eq(xaAirVOpTag(nth(2n, stAs)), sym("var"))
                                                                                                                                ? (
                                                                                                                                  al_equal(xaAirVOpArg1(nth(2n, stAs)), ivnm)
                                                                                                                                    ? (
                                                                                                                                      al_equal(al_str(xaAirInstOp(addIns)), "l.add")
                                                                                                                                        ? (
                                                                                                                                          (xaListLen(addAs) === 2n)
                                                                                                                                            ? (
                                                                                                                                              al_eq(xaAirVOpTag(nth(0n, addAs)), sym("var"))
                                                                                                                                                ? (
                                                                                                                                                  al_equal(xaAirVOpArg1(nth(0n, addAs)), ivnm)
                                                                                                                                                    ? (
                                                                                                                                                      al_eq(xaAirVOpTag(nth(1n, addAs)), sym("var"))
                                                                                                                                                        ? (
                                                                                                                                                          al_truthy((() => {
                                                                                                                                                            const anm = xaAirVDstName(head(xaAirInstDsts(addIns)));
                                                                                                                                                            const locD = mapPut(mapPut(mapPut(mapPut(new Map(), p0nm, true), ivnm, true), cdnm, true), anm, true);
                                                                                                                                                            return (
                                                                                                                                                              al_truthy(xaAirR2uNoEscOps([nth(3n, stAs), nth(4n, stAs), nth(5n, stAs), nth(1n, addAs)], locD))
                                                                                                                                                                ? xaAirR2uFactsCleanP(fn, blocks, locD)
                                                                                                                                                                : null
                                                                                                                                                            );
                                                                                                                                                          })())
                                                                                                                                                            ? (
                                                                                                                                                              al_bool((xaListLen(ltas) === 2n)) &&
                                                                                                                                                              (
                                                                                                                                                                al_eq(xaAirVOpTag(nth(0n, ltas)), sym("var")) &&
                                                                                                                                                                (
                                                                                                                                                                  al_equal(xaAirVOpArg1(nth(0n, ltas)), p0nm) &&
                                                                                                                                                                  (
                                                                                                                                                                    al_eq(xaAirVOpTag(nth(1n, ltas)), sym("var")) &&
                                                                                                                                                                    al_equal(xaAirVOpArg1(nth(1n, ltas)), xaAirVDstName(head(xaAirInstDsts(addIns))))
                                                                                                                                                                  )
                                                                                                                                                                )
                                                                                                                                                              )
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
        if (al_truthy(ok)) {
          return [b, pre, lat, xaAirVOpArg1(nth(1n, cas)), xaAirVOpArg1(nth(1n, addAs))];
        } else {
          return xaAirR2s2Find(fn, blocks, al_wrap((b + 1n)), nb, blkidx, predsM, idom, instTgts);
        }
      }
    }
  }
}

export function xaAirOptR2Unroll2StridedFn(fn: unknown): unknown {
  if ((!al_truthy(xaAirOptLoopEnabledP(fn)))) {
    return fn;
  } else {
    const blocks = xaAirFnBlocks(fn);
    const nb = al_len(blocks);
    if ((nb < 3n)) {
      return fn;
    } else {
      const bi = xaAirFnBlkidx(fn);
      const vt = xaAirFnValtbl(fn);
      const idom = nth(2n, xaAirOptBlksPri(blocks, bi));
      const predsM = xaAirR2uPreds(blocks, 0n, nb, bi, new Map());
      const hit = xaAirR2s2Find(fn, blocks, 1n, nb, bi, predsM, idom, xaAirDbpInstTgtsBlks(blocks, 0n, nb, new Map()));
      if ((hit === null)) {
        return fn;
      } else {
        const hbid = nth(0n, hit);
        const pre = nth(1n, hit);
        const lat = nth(2n, hit);
        const lim = nth(3n, hit);
        const sv = nth(4n, hit);
        const hblk = al_vec_ref(blocks, hbid);
        const hnm = al_str(xaAirBlkName(hblk));
        const pblk = al_vec_ref(blocks, pre);
        const ptm = xaAirBlkTerm(pblk);
        const stAs = xaAirInstArgs(al_vec_ref(xaAirBlkInsts(al_vec_ref(blocks, lat)), 0n));
        const p0 = nth(0n, xaAirBlkParams(hblk));
        const pArgs = nth(2n, head(xaAirTermArgs(ptm)));
        const h4pNm = xaAirOptLoopFreshBlk((hnm + "_s4p"), "", 0n, bi, new Map());
        const h4Nm = xaAirOptLoopFreshBlk((hnm + "_s4h"), "", 0n, bi, mapPut(new Map(), h4pNm, true));
        const b4Nm = xaAirOptLoopFreshBlk((hnm + "_s4b"), "", 0n, bi, mapPut(mapPut(new Map(), h4pNm, true), h4Nm, true));
        const sm1 = xaAirOptLoopFreshBlk("_s4_m1", "", hbid, vt, new Map());
        const sg = xaAirOptLoopFreshBlk("_s4_g", "", hbid, vt, mapPut(new Map(), sm1, true));
        const s2 = xaAirOptLoopFreshBlk("_s4_s2", "", hbid, vt, mapPut(mapPut(new Map(), sm1, true), sg, true));
        const s3 = xaAirOptLoopFreshBlk(
          "_s4_s3",
          "",
          hbid,
          vt,
          mapPut(mapPut(mapPut(new Map(), sm1, true), sg, true), s2, true)
        );
        const s4 = xaAirOptLoopFreshBlk(
          "_s4_s4",
          "",
          hbid,
          vt,
          mapPut(mapPut(mapPut(mapPut(new Map(), sm1, true), sg, true), s2, true), s3, true)
        );
        const lm3 = xaAirOptLoopFreshBlk(
          "_s4_lm",
          "",
          hbid,
          vt,
          mapPut(mapPut(mapPut(mapPut(mapPut(new Map(), sm1, true), sg, true), s2, true), s3, true), s4, true)
        );
        const tk0 = mapPut(mapPut(mapPut(mapPut(mapPut(mapPut(new Map(), sm1, true), sg, true), s2, true), s3, true), s4, true), lm3, true);
        const p04 = xaAirOptLoopFreshBlk("_s4_v", "", hbid, vt, tk0);
        const k0 = xaAirOptLoopFreshBlk("_s4_k0", "", hbid, vt, mapPut(tk0, p04, true));
        const c4 = xaAirOptLoopFreshBlk("_s4_c", "", hbid, vt, mapPut(mapPut(tk0, p04, true), k0, true));
        const k1 = xaAirOptLoopFreshBlk(
          "_s4_k1",
          "",
          hbid,
          vt,
          mapPut(mapPut(mapPut(tk0, p04, true), k0, true), c4, true)
        );
        const k2 = xaAirOptLoopFreshBlk(
          "_s4_k2",
          "",
          hbid,
          vt,
          mapPut(mapPut(mapPut(mapPut(tk0, p04, true), k0, true), c4, true), k1, true)
        );
        const k3 = xaAirOptLoopFreshBlk(
          "_s4_k3",
          "",
          hbid,
          vt,
          mapPut(mapPut(mapPut(mapPut(mapPut(tk0, p04, true), k0, true), c4, true), k1, true), k2, true)
        );
        const k4 = xaAirOptLoopFreshBlk(
          "_s4_k4",
          "",
          hbid,
          vt,
          mapPut(mapPut(mapPut(mapPut(mapPut(mapPut(tk0, p04, true), k0, true), c4, true), k1, true), k2, true), k3, true)
        );
        const maxs = (lim >> 2n);
        const hEx = nth(1n, xaAirTermArgs(xaAirBlkTerm(hblk)));
        const ck0 = xaAirOptLoopFreshBlk(
          "_s4_ck",
          "",
          hbid,
          vt,
          mapPut(mapPut(mapPut(mapPut(mapPut(mapPut(mapPut(tk0, p04, true), k0, true), c4, true), k1, true), k2, true), k3, true), k4, true)
        );
        const chkNm = xaAirOptLoopFreshBlk(
          (hnm + "_s4c"),
          "",
          0n,
          bi,
          mapPut(mapPut(mapPut(new Map(), h4pNm, true), h4Nm, true), b4Nm, true)
        );
        const pis = xaAirListToVec(
          xaAppendFast(
            reverse(xaAirOptGvnPrefix(xaAirBlkInsts(pblk), 0n, al_len(xaAirBlkInsts(pblk)), null)),
            [xaAirMkInst([[ck0, "b1"]], "l.gt", [nth(1n, pArgs), [sym("imm-i"), lim]], null, null, null)]
          )
        );
        const npblk = xaAirMkBlk(
          pre,
          xaAirBlkName(pblk),
          xaAirBlkParams(pblk),
          pis,
          xaAirMkTerm(
            "br",
            [
              [sym("var"), ck0],
              [sym("blk-ref"), xaAirVOpArg1(hEx), [nth(0n, pArgs)]],
              [sym("blk-ref"), chkNm, null]
            ],
            xaAirTermSrc(ptm),
            null
          ),
          xaAirBlkAttrs(pblk)
        );
        const chkBlk = xaAirMkBlk(
          -1n,
          chkNm,
          null,
          xaAirListToVec(
            [
              xaAirMkInst([[sm1, "i64"]], "l.sub", [[sym("var"), sv], [sym("imm-i"), 1n]], null, null, null),
              xaAirMkInst([[sg, "b1"]], "l.ult", [[sym("var"), sm1], [sym("imm-i"), maxs]], null, null, null)
            ]
          ),
          xaAirMkTerm(
            "br",
            [[sym("var"), sg], [sym("blk-ref"), h4pNm, null], [sym("blk-ref"), hnm, pArgs]],
            null,
            null
          ),
          null
        );
        const h4pBlk = xaAirMkBlk(
          -1n,
          h4pNm,
          null,
          xaAirListToVec(
            [
              xaAirMkInst([[s2, "i64"]], "l.shl", [[sym("var"), sv], [sym("imm-i"), 1n]], null, null, null),
              xaAirMkInst([[s3, "i64"]], "l.add", [[sym("var"), s2], [sym("var"), sv]], null, null, null),
              xaAirMkInst([[s4, "i64"]], "l.shl", [[sym("var"), sv], [sym("imm-i"), 2n]], null, null, null),
              xaAirMkInst([[lm3, "i64"]], "l.sub", [[sym("imm-i"), lim], [sym("var"), s3]], null, null, null)
            ]
          ),
          xaAirMkTerm("jump", [[sym("blk-ref"), h4Nm, pArgs]], null, null),
          null
        );
        const h4Blk = xaAirMkBlk(
          -1n,
          h4Nm,
          [cons(p04, tail(p0)), [k0, "i64", null]],
          xaAirListToVec([xaAirMkInst([[c4, "b1"]], "l.gt", [[sym("var"), k0], [sym("var"), lm3]], null, null, null)]),
          xaAirMkTerm(
            "br",
            [
              [sym("var"), c4],
              [sym("blk-ref"), hnm, [[sym("var"), p04], [sym("var"), k0]]],
              [sym("blk-ref"), b4Nm, null]
            ],
            null,
            null
          ),
          ["loop-header"]
        );
        const b4Blk = xaAirMkBlk(
          -1n,
          b4Nm,
          null,
          xaAirListToVec(
            [
              xaAirMkInst(
                null,
                "l.storex",
                [nth(0n, stAs), [sym("var"), p04], [sym("var"), k0], nth(3n, stAs), nth(4n, stAs), nth(5n, stAs)],
                null,
                null,
                null
              ),
              xaAirMkInst([[k1, "i64"]], "l.add", [[sym("var"), k0], [sym("var"), sv]], null, null, null),
              xaAirMkInst(
                null,
                "l.storex",
                [nth(0n, stAs), [sym("var"), p04], [sym("var"), k1], nth(3n, stAs), nth(4n, stAs), nth(5n, stAs)],
                null,
                null,
                null
              ),
              xaAirMkInst([[k2, "i64"]], "l.add", [[sym("var"), k0], [sym("var"), s2]], null, null, null),
              xaAirMkInst(
                null,
                "l.storex",
                [nth(0n, stAs), [sym("var"), p04], [sym("var"), k2], nth(3n, stAs), nth(4n, stAs), nth(5n, stAs)],
                null,
                null,
                null
              ),
              xaAirMkInst([[k3, "i64"]], "l.add", [[sym("var"), k0], [sym("var"), s3]], null, null, null),
              xaAirMkInst(
                null,
                "l.storex",
                [nth(0n, stAs), [sym("var"), p04], [sym("var"), k3], nth(3n, stAs), nth(4n, stAs), nth(5n, stAs)],
                null,
                null,
                null
              ),
              xaAirMkInst([[k4, "i64"]], "l.add", [[sym("var"), k0], [sym("var"), s4]], null, null, null)
            ]
          ),
          xaAirMkTerm("jump", [[sym("blk-ref"), h4Nm, [[sym("var"), p04], [sym("var"), k4]]]], null, null),
          null
        );
        const blks1 = xaAirR2ApplyEdits(blocks, 0n, nb, mapPut(new Map(), pre, npblk), null);
        return xaAirOptRebuildFn(fn, xaAirOptLAppendBlks(blks1, 0n, nb, [chkBlk, h4pBlk, h4Blk, b4Blk], null));
      }
    }
  }
}

/**
 * W2B-1: Store-Seeded Bottom-Up 2-Lane `(vec f64 2)` SLP Vectorizer (zero false cross-field pairings).
 * Step 1: Collect adjacent `f64` store seeds `(base, d) + (base, d+8)` and walk backwards through isomorphic
 * `l.fadd`/`l.fsub`/`l.fmul` trees to exact `(base, o) + (base, o+8)` load pairs (`want-ld`: `p0|p1 -> t`).
 * Step 2: Run the O(N) forward emitter ONLY on load pairs in `want-ld` (guaranteeing exact `(x,y)` & `(vx,vy)` pairing!).
 */
// local
function xaAirR2vStoreSeeds(insts: readonly unknown[], i: bigint, n: bigint, acc: unknown): unknown {
  if ((al_wrap((i + 1n)) >= n)) {
    return acc;
  } else {
    const i0 = al_vec_ref(insts, i);
    const i1 = al_vec_ref(insts, al_wrap((i + 1n)));
    const a0 = xaAirInstArgs(i0);
    const a1 = xaAirInstArgs(i1);
    const ok = (
      al_equal(al_str(xaAirInstOp(i0)), "l.store")
        ? (
          al_equal(al_str(xaAirInstOp(i1)), "l.store")
            ? (
              (xaListLen(a0) === 4n)
                ? (
                  (xaListLen(a1) === 4n)
                    ? (
                      al_eq(xaAirVOpTag(nth(0n, a0)), sym("imm-type"))
                        ? (
                          al_equal(al_str(xaAirVOpArg1(nth(0n, a0))), "f64")
                            ? (
                              al_eq(xaAirVOpTag(nth(0n, a1)), sym("imm-type"))
                                ? (
                                  al_equal(al_str(xaAirVOpArg1(nth(0n, a1))), "f64")
                                    ? (
                                      al_eq(xaAirVOpTag(nth(1n, a0)), sym("var"))
                                        ? (
                                          al_eq(xaAirVOpTag(nth(1n, a1)), sym("var"))
                                            ? (
                                              al_equal(xaAirVOpArg1(nth(1n, a0)), xaAirVOpArg1(nth(1n, a1)))
                                                ? (
                                                  al_eq(xaAirVOpTag(nth(2n, a0)), sym("imm-i"))
                                                    ? (
                                                      al_eq(xaAirVOpTag(nth(2n, a1)), sym("imm-i"))
                                                        ? (
                                                          al_truthy(xaAirS3FixnumP(xaAirVOpArg1(nth(2n, a0))))
                                                            ? (
                                                              al_truthy(xaAirS3FixnumP(xaAirVOpArg1(nth(2n, a1))))
                                                                ? (
                                                                  al_bool((al_wrap((xaAirVOpArg1(nth(2n, a0)) + 8n)) === xaAirVOpArg1(nth(2n, a1)))) &&
                                                                  (
                                                                    al_bool((xaAirInstAttrs(i0) === null)) &&
                                                                    (
                                                                      al_bool((xaAirInstAttrs(i1) === null)) &&
                                                                      (
                                                                        al_bool((xaAirInstFacts(i0) === null)) &&
                                                                        (
                                                                          al_bool((xaAirInstFacts(i1) === null)) &&
                                                                          (al_eq(xaAirVOpTag(nth(3n, a0)), sym("var")) && al_eq(xaAirVOpTag(nth(3n, a1)), sym("var")))
                                                                        )
                                                                      )
                                                                    )
                                                                  )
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
    if (al_truthy(ok)) {
      return xaAirR2vStoreSeeds(insts, al_wrap((i + 2n)), n, cons(cons(xaAirVOpArg1(nth(3n, a0)), xaAirVOpArg1(nth(3n, a1))), acc));
    } else {
      return xaAirR2vStoreSeeds(insts, al_wrap((i + 1n)), n, acc);
    }
  }
}

// local
function xaAirR2vWantWalk(wl: unknown, defM: unknown, posM: unknown, seen: unknown, wantLd: unknown, wantBin: unknown, fuel: bigint): unknown {
  if (((wl === null) || (fuel <= 0n))) {
    return cons(wantLd, wantBin);
  } else {
    const pr = head(wl);
    const a = head(pr);
    const b = tail(pr);
    const pk = (a + ("|" + b));
    if ((al_equal(a, b) || seen.has(pk))) {
      return xaAirR2vWantWalk(tail(wl), defM, posM, seen, wantLd, wantBin, fuel);
    } else {
      const seen1 = mapPut(seen, pk, true);
      const ia = (defM.get(a) ?? null);
      const ib = (defM.get(b) ?? null);
      if (((ia === null) || (ib === null))) {
        return xaAirR2vWantWalk(tail(wl), defM, posM, seen1, wantLd, wantBin, al_wrap((fuel - 1n)));
      } else {
        const oa = al_str(xaAirInstOp(ia));
        const ob = al_str(xaAirInstOp(ib));
        const aa = xaAirInstArgs(ia);
        const ab = xaAirInstArgs(ib);
        const pa = (posM.get(a) ?? null);
        const pb = (posM.get(b) ?? null);
        if ((al_equal(oa, "l.load") &&
          al_equal(ob, "l.load") &&
          (xaListLen(aa) === 3n) &&
          (xaListLen(ab) === 3n) &&
          (xaAirInstAttrs(ia) === null) &&
          (xaAirInstAttrs(ib) === null) &&
          (xaAirInstFacts(ia) === null) &&
          (xaAirInstFacts(ib) === null) &&
          al_eq(xaAirVOpTag(nth(0n, aa)), sym("imm-type")) &&
          al_equal(al_str(xaAirVOpArg1(nth(0n, aa))), "f64") &&
          al_eq(xaAirVOpTag(nth(0n, ab)), sym("imm-type")) &&
          al_equal(al_str(xaAirVOpArg1(nth(0n, ab))), "f64") &&
          al_eq(xaAirVOpTag(nth(1n, aa)), sym("var")) &&
          al_eq(xaAirVOpTag(nth(1n, ab)), sym("var")) &&
          al_equal(xaAirVOpArg1(nth(1n, aa)), xaAirVOpArg1(nth(1n, ab))) &&
          al_eq(xaAirVOpTag(nth(2n, aa)), sym("imm-i")) &&
          al_eq(xaAirVOpTag(nth(2n, ab)), sym("imm-i")) &&
          al_truthy(xaAirS3FixnumP(xaAirVOpArg1(nth(2n, aa)))) &&
          al_truthy(xaAirS3FixnumP(xaAirVOpArg1(nth(2n, ab)))) &&
          (al_wrap((xaAirVOpArg1(nth(2n, aa)) + 8n)) === xaAirVOpArg1(nth(2n, ab))))) {
          return xaAirR2vWantWalk(tail(wl), defM, posM, seen1, mapPut(wantLd, pk, cons(a, b)), wantBin, al_wrap((fuel - 1n)));
        } else if (((!(pa === null)) &&
          (!(pb === null)) &&
          (pa < pb) &&
          (xaAirInstAttrs(ia) === null) &&
          (xaAirInstAttrs(ib) === null) &&
          (xaAirInstFacts(ia) === null) &&
          (xaAirInstFacts(ib) === null) &&
          al_equal(oa, ob) &&
          (!(xaAirR2vFop(oa) === null)) &&
          (xaListLen(aa) === 2n) &&
          (xaListLen(ab) === 2n) &&
          al_eq(xaAirVOpTag(nth(0n, aa)), sym("var")) &&
          al_eq(xaAirVOpTag(nth(0n, ab)), sym("var")) &&
          al_eq(xaAirVOpTag(nth(1n, aa)), sym("var")) &&
          al_eq(xaAirVOpTag(nth(1n, ab)), sym("var")))) {
          const wb1 = mapPut(wantBin, a, [
            b,
            oa,
            xaAirVOpArg1(nth(0n, aa)),
            xaAirVOpArg1(nth(1n, aa)),
            xaAirVOpArg1(nth(0n, ab)),
            xaAirVOpArg1(nth(1n, ab))
          ]);
          return xaAirR2vWantWalk(cons(
            cons(xaAirVOpArg1(nth(0n, aa)), xaAirVOpArg1(nth(0n, ab))),
            cons(cons(xaAirVOpArg1(nth(1n, aa)), xaAirVOpArg1(nth(1n, ab))), tail(wl))
          ), defM, posM, seen1, wantLd, wb1, al_wrap((fuel - 1n)));
        } else {
          return xaAirR2vWantWalk(tail(wl), defM, posM, seen1, wantLd, wantBin, al_wrap((fuel - 1n)));
        }
      }
    }
  }
}

/** Resolve paired operand `(a, b)` into `'vec` or `'sca` (broadcast) when BOTH are already ready in `lane-m` / `def-before`. */
// local
function xaAirR2vPairReady(a: unknown, b: unknown, laneM: unknown, pairM: unknown): unknown {
  if (al_equal(a, b)) {
    return cons(sym("sca"), a);
  } else if ((!((pairM.get((a + ("|" + b))) ?? null) === null))) {
    return cons(sym("vec"), (pairM.get((a + ("|" + b))) ?? null));
  } else {
    const la = (laneM.get(a) ?? null);
    const lb = (laneM.get(b) ?? null);
    if (((!(la === null)) &&
      (!(lb === null)) &&
      al_equal(nth(0n, la), nth(0n, lb)) &&
      (nth(1n, la) === 0n) &&
      (nth(1n, lb) === 1n))) {
      return cons(sym("vec"), nth(0n, la));
    } else {
      return null;
    }
  }
}

// local
function xaAirR2vV2ty(): unknown {
  return [sym("vec"), "f64", 2n];
}

// local
function xaAirR2vFop(op: unknown): unknown {
  if (al_equal(op, "l.fadd")) {
    return "v.add";
  } else if (al_equal(op, "l.fsub")) {
    return "v.sub";
  } else if (al_equal(op, "l.fmul")) {
    return "v.mul";
  } else {
    return null;
  }
}

// local
function xaAirR2vLkey(opnd: unknown, laneM: unknown, wantLane: bigint): unknown {
  if ((!(al_eq(xaAirVOpTag(opnd), sym("var"))))) {
    return null;
  } else {
    const vn = xaAirVOpArg1(opnd);
    const le = (laneM.get(vn) ?? null);
    if (((!(le === null)) && (nth(1n, le) === wantLane))) {
      return cons(sym("vec"), nth(0n, le));
    } else {
      return cons(sym("sca"), vn);
    }
  }
}

// local
function xaAirR2vEmitVecOp(opndK: unknown, v2ty: unknown, pfx: unknown, vt: unknown, taken: unknown, acc: unknown): unknown {
  if (al_eq(head(opndK), sym("vec"))) {
    return [[sym("var"), tail(opndK)], acc, taken];
  } else {
    const bnm = xaAirOptLoopFreshBlk(pfx, "_bc", 0n, vt, taken);
    const bins = xaAirMkInst(
      [[bnm, v2ty]],
      "v.broadcast",
      [[sym("imm-type"), v2ty], [sym("var"), tail(opndK)]],
      null,
      null,
      null
    );
    return [[sym("var"), bnm], cons(bins, acc), mapPut(taken, bnm, true)];
  }
}

// local
function xaAirR2vBlkLoop(insts: readonly unknown[], i: bigint, n: bigint, p0M: unknown, p1M: unknown, wantBin: unknown, vt: unknown, taken: unknown, laneM: unknown, pairM: unknown, skipB: unknown, binM: unknown, pendSt: unknown, fwdM: unknown, subM: unknown, acc: unknown, chg: unknown): unknown {
  if ((i >= n)) {
    return [
      (
        al_truthy(chg)
          ? xaAirListToVec(reverse(((pendSt === null) ? acc : cons(nth(3n, pendSt), acc))))
          : insts
      ),
      taken,
      subM,
      chg
    ];
  } else {
    const insRaw = al_vec_ref(insts, i);
    const ins0 = (
      (al_len(fwdM) === 0n)
        ? insRaw
        : xaAirMkInst(
          xaAirInstDsts(insRaw),
          xaAirInstOp(insRaw),
          xaAirOptSubstOps(xaAirInstArgs(insRaw), fwdM, null),
          xaAirInstFacts(insRaw),
          xaAirInstSrc(insRaw),
          xaAirInstAttrs(insRaw)
        )
    );
    const op = al_str(xaAirInstOp(ins0));
    const as = xaAirInstArgs(ins0);
    const ds = xaAirInstDsts(ins0);
    const one = (pairp(ds) && al_bool((tail(ds) === null)));
    const dnm = (al_truthy(one) ? xaAirVDstName(head(ds)) : null);
    const v2ty = xaAirR2vV2ty();
    if (((!(pendSt === null)) &&
      al_equal(op, "l.store") &&
      (xaListLen(as) === 4n) &&
      (xaAirInstAttrs(ins0) === null) &&
      (xaAirInstFacts(ins0) === null) &&
      al_eq(xaAirVOpTag(nth(0n, as)), sym("imm-type")) &&
      al_equal(al_str(xaAirVOpArg1(nth(0n, as))), "f64") &&
      al_eq(xaAirVOpTag(nth(1n, as)), sym("var")) &&
      al_equal(xaAirVOpArg1(nth(1n, as)), nth(0n, pendSt)) &&
      al_eq(xaAirVOpTag(nth(2n, as)), sym("imm-i")) &&
      al_equal(xaAirVOpArg1(nth(2n, as)), al_wrap((nth(1n, pendSt) + 8n))) &&
      al_eq(xaAirVOpTag(nth(3n, as)), sym("var")) &&
      al_truthy((() => {
        const blim = xaAirR2vF64LimScan(xaAirVValFacts(nth(0n, pendSt), vt), -1n, null);
        return (
          al_bool((blim > 0n)) &&
          (al_bool((nth(1n, pendSt) >= 11n)) && al_bool((al_wrap((nth(1n, pendSt) + 16n)) <= blim)))
        );
      })()) &&
      (!((pairM.get((nth(2n, pendSt) + ("|" + xaAirVOpArg1(nth(3n, as))))) ?? null) === null)))) {
      const vv = (pairM.get((nth(2n, pendSt) + ("|" + xaAirVOpArg1(nth(3n, as))))) ?? null);
      const vst = xaAirMkInst(
        null,
        "v.store",
        [[sym("imm-type"), v2ty], nth(1n, as), [sym("imm-i"), nth(1n, pendSt)], [sym("var"), vv]],
        null,
        null,
        null
      );
      return xaAirR2vBlkLoop(insts, al_wrap((i + 1n)), n, p0M, p1M, wantBin, vt, taken, laneM, pairM, skipB, binM, null, fwdM, subM, cons(vst, acc), true);
    } else if ((al_equal(op, "l.store") &&
      (xaListLen(as) === 4n) &&
      (xaAirInstAttrs(ins0) === null) &&
      (xaAirInstFacts(ins0) === null) &&
      al_eq(xaAirVOpTag(nth(0n, as)), sym("imm-type")) &&
      al_equal(al_str(xaAirVOpArg1(nth(0n, as))), "f64") &&
      al_eq(xaAirVOpTag(nth(1n, as)), sym("var")) &&
      al_eq(xaAirVOpTag(nth(2n, as)), sym("imm-i")) &&
      al_truthy(xaAirS3FixnumP(xaAirVOpArg1(nth(2n, as)))) &&
      (xaAirVOpArg1(nth(2n, as)) >= 0n) &&
      al_eq(xaAirVOpTag(nth(3n, as)), sym("var")))) {
      const acc1 = ((pendSt === null) ? acc : cons(nth(3n, pendSt), acc));
      return xaAirR2vBlkLoop(insts, al_wrap((i + 1n)), n, p0M, p1M, wantBin, vt, taken, laneM, pairM, skipB, binM, [xaAirVOpArg1(nth(1n, as)), xaAirVOpArg1(nth(2n, as)), xaAirVOpArg1(nth(3n, as)), ins0], fwdM, subM, acc1, chg);
    } else if ((!(pendSt === null))) {
      return xaAirR2vBlkLoop(insts, i, n, p0M, p1M, wantBin, vt, taken, laneM, pairM, skipB, binM, null, fwdM, subM, cons(nth(3n, pendSt), acc), chg);
    } else if ((al_truthy(one) && al_equal(op, "l.load") && p0M.has(dnm))) {
      const p1 = (p0M.get(dnm) ?? null);
      const vnm = xaAirOptLoopFreshBlk("_slp_ld", "", i, vt, taken);
      const vld = xaAirMkInst(
        [[vnm, v2ty]],
        "v.load",
        [[sym("imm-type"), v2ty], nth(1n, as), nth(2n, as)],
        null,
        null,
        null
      );
      const e0 = xaAirOptLoopFreshBlk("_slp_e0_", "", i, vt, mapPut(taken, vnm, true));
      const e1 = xaAirOptLoopFreshBlk("_slp_e1_", "", i, vt, mapPut(mapPut(taken, vnm, true), e0, true));
      const ex0 = xaAirMkInst(
        [[e0, "f64"]],
        "v.extract",
        [[sym("imm-type"), "f64"], [sym("var"), vnm], [sym("imm-i"), 0n]],
        null,
        null,
        null
      );
      const ex1 = xaAirMkInst(
        [[e1, "f64"]],
        "v.extract",
        [[sym("imm-type"), "f64"], [sym("var"), vnm], [sym("imm-i"), 1n]],
        null,
        null,
        null
      );
      const lm1 = mapPut(mapPut(mapPut(mapPut(laneM, dnm, [vnm, 0n]), p1, [vnm, 1n]), e0, [vnm, 0n]), e1, [vnm, 1n]);
      const pm1 = mapPut(mapPut(pairM, (dnm + ("|" + p1)), vnm), (e0 + ("|" + e1)), vnm);
      const tk1 = mapPut(mapPut(mapPut(taken, vnm, true), e0, true), e1, true);
      const fm1 = mapPut(mapPut(fwdM, dnm, [sym("var"), e0]), p1, [sym("var"), e1]);
      const sm1 = mapPut(mapPut(subM, dnm, [sym("var"), e0]), p1, [sym("var"), e1]);
      return xaAirR2vBlkLoop(insts, al_wrap((i + 1n)), n, p0M, p1M, wantBin, vt, tk1, lm1, pm1, skipB, binM, null, fm1, sm1, cons(ex1, cons(ex0, cons(vld, acc))), true);
    } else if ((al_truthy(one) && ((al_equal(op, "l.load") && p1M.has(dnm)) || skipB.has(dnm)))) {
      return xaAirR2vBlkLoop(insts, al_wrap((i + 1n)), n, p0M, p1M, wantBin, vt, taken, laneM, pairM, skipB, binM, null, fwdM, subM, acc, true);
    } else if ((al_truthy(one) &&
      wantBin.has(dnm) &&
      al_truthy((() => {
        const wb = (wantBin.get(dnm) ?? null);
        const ra = xaAirR2vPairReady(nth(2n, wb), nth(4n, wb), laneM, pairM);
        const rb = xaAirR2vPairReady(nth(3n, wb), nth(5n, wb), laneM, pairM);
        return (
          al_bool((!(ra === null))) &&
          (al_bool((!(rb === null))) && (al_eq(head(ra), sym("vec")) || al_eq(head(rb), sym("vec"))))
        );
      })()))) {
      const wb = (wantBin.get(dnm) ?? null);
      const bnm = nth(0n, wb);
      const bop = nth(1n, wb);
      const ra = xaAirR2vPairReady(nth(2n, wb), nth(4n, wb), laneM, pairM);
      const rb = xaAirR2vPairReady(nth(3n, wb), nth(5n, wb), laneM, pairM);
      const ea = xaAirR2vEmitVecOp(ra, v2ty, ("_slp_a" + numberToString(i)), vt, taken, acc);
      const eb = xaAirR2vEmitVecOp(rb, v2ty, ("_slp_b" + numberToString(i)), vt, nth(2n, ea), nth(1n, ea));
      const vnm = xaAirOptLoopFreshBlk("_slp_v", "", i, vt, nth(2n, eb));
      const vins = xaAirMkInst([[vnm, v2ty]], xaAirR2vFop(bop), [nth(0n, ea), nth(0n, eb)], null, null, null);
      const e0 = xaAirOptLoopFreshBlk("_slp_x0_", "", i, vt, mapPut(nth(2n, eb), vnm, true));
      const e1 = xaAirOptLoopFreshBlk("_slp_x1_", "", i, vt, mapPut(mapPut(nth(2n, eb), vnm, true), e0, true));
      const ex0 = xaAirMkInst(
        [[e0, "f64"]],
        "v.extract",
        [[sym("imm-type"), "f64"], [sym("var"), vnm], [sym("imm-i"), 0n]],
        null,
        null,
        null
      );
      const ex1 = xaAirMkInst(
        [[e1, "f64"]],
        "v.extract",
        [[sym("imm-type"), "f64"], [sym("var"), vnm], [sym("imm-i"), 1n]],
        null,
        null,
        null
      );
      const tk1 = mapPut(mapPut(mapPut(nth(2n, eb), vnm, true), e0, true), e1, true);
      const lm1 = mapPut(mapPut(mapPut(mapPut(laneM, dnm, [vnm, 0n]), bnm, [vnm, 1n]), e0, [vnm, 0n]), e1, [vnm, 1n]);
      const pm1 = mapPut(mapPut(pairM, (dnm + ("|" + bnm)), vnm), (e0 + ("|" + e1)), vnm);
      const fm1 = mapPut(mapPut(fwdM, dnm, [sym("var"), e0]), bnm, [sym("var"), e1]);
      const sm1 = mapPut(mapPut(subM, dnm, [sym("var"), e0]), bnm, [sym("var"), e1]);
      return xaAirR2vBlkLoop(insts, al_wrap((i + 1n)), n, p0M, p1M, wantBin, vt, tk1, lm1, pm1, mapPut(skipB, bnm, true), binM, null, fm1, sm1, cons(ex1, cons(ex0, cons(vins, nth(1n, eb)))), true);
    } else if ((al_truthy(one) &&
      (!(xaAirR2vFop(op) === null)) &&
      (xaListLen(as) === 2n) &&
      (xaAirInstAttrs(ins0) === null) &&
      (xaAirInstFacts(ins0) === null))) {
      const a0 = nth(0n, as);
      const a1 = nth(1n, as);
      const k0a = xaAirR2vLkey(a0, laneM, 0n);
      const k0b = xaAirR2vLkey(a1, laneM, 0n);
      const k1a = xaAirR2vLkey(a0, laneM, 1n);
      const k1b = xaAirR2vLkey(a1, laneM, 1n);
      const hasV0 = (
        al_bool((!(k0a === null))) &&
        (al_bool((!(k0b === null))) && (al_eq(head(k0a), sym("vec")) || al_eq(head(k0b), sym("vec"))))
      );
      const hasV1 = (
        al_bool((!(k1a === null))) &&
        (al_bool((!(k1b === null))) && (al_eq(head(k1a), sym("vec")) || al_eq(head(k1b), sym("vec"))))
      );
      const bkey1 = (
        al_truthy(hasV1)
          ? (op + (":" + (al_str(head(k1a)) + (":" + (tail(k1a) + ("|" + (al_str(head(k1b)) + (":" + tail(k1b)))))))))
          : null
      );
      const hit0 = ((bkey1 === null) ? null : (binM.get(bkey1) ?? null));
      if ((!(hit0 === null))) {
        const ea = xaAirR2vEmitVecOp(k1a, v2ty, ("_slp_a" + numberToString(i)), vt, taken, acc);
        const eb = xaAirR2vEmitVecOp(k1b, v2ty, ("_slp_b" + numberToString(i)), vt, nth(2n, ea), nth(1n, ea));
        const vnm = xaAirOptLoopFreshBlk("_slp_v", "", i, vt, nth(2n, eb));
        const vins = xaAirMkInst([[vnm, v2ty]], xaAirR2vFop(op), [nth(0n, ea), nth(0n, eb)], null, null, null);
        const e0 = xaAirOptLoopFreshBlk("_slp_x0_", "", i, vt, mapPut(nth(2n, eb), vnm, true));
        const e1 = xaAirOptLoopFreshBlk("_slp_x1_", "", i, vt, mapPut(mapPut(nth(2n, eb), vnm, true), e0, true));
        const ex0 = xaAirMkInst(
          [[e0, "f64"]],
          "v.extract",
          [[sym("imm-type"), "f64"], [sym("var"), vnm], [sym("imm-i"), 0n]],
          null,
          null,
          null
        );
        const ex1 = xaAirMkInst(
          [[e1, "f64"]],
          "v.extract",
          [[sym("imm-type"), "f64"], [sym("var"), vnm], [sym("imm-i"), 1n]],
          null,
          null,
          null
        );
        const tk1 = mapPut(mapPut(mapPut(nth(2n, eb), vnm, true), e0, true), e1, true);
        const lm1 = mapPut(mapPut(mapPut(mapPut(laneM, hit0, [vnm, 0n]), dnm, [vnm, 1n]), e0, [vnm, 0n]), e1, [vnm, 1n]);
        const pm1 = mapPut(mapPut(pairM, (hit0 + ("|" + dnm)), vnm), (e0 + ("|" + e1)), vnm);
        const fm1 = mapPut(mapPut(fwdM, hit0, [sym("var"), e0]), dnm, [sym("var"), e1]);
        const sm1 = mapPut(subM, dnm, [sym("var"), e1]);
        return xaAirR2vBlkLoop(insts, al_wrap((i + 1n)), n, p0M, p1M, wantBin, vt, tk1, lm1, pm1, skipB, mapDel(binM, bkey1), null, fm1, sm1, cons(ex1, cons(ex0, cons(vins, nth(1n, eb)))), true);
      } else if (al_truthy(hasV0)) {
        const bkey0 = (op + (":" + (al_str(head(k0a)) + (":" + (tail(k0a) + ("|" + (al_str(head(k0b)) + (":" + tail(k0b)))))))));
        return xaAirR2vBlkLoop(insts, al_wrap((i + 1n)), n, p0M, p1M, wantBin, vt, taken, laneM, pairM, skipB, mapPut(binM, bkey0, dnm), null, fwdM, subM, cons(ins0, acc), chg);
      } else {
        return xaAirR2vBlkLoop(insts, al_wrap((i + 1n)), n, p0M, p1M, wantBin, vt, taken, laneM, pairM, skipB, binM, null, fwdM, subM, cons(ins0, acc), chg);
      }
    } else {
      return xaAirR2vBlkLoop(insts, al_wrap((i + 1n)), n, p0M, p1M, wantBin, vt, taken, laneM, pairM, skipB, binM, null, fwdM, subM, cons(ins0, acc), chg);
    }
  }
}

// local
function xaAirR2vBlks(blocks: readonly unknown[], b: bigint, nb: bigint, vt: unknown, taken: unknown, subM: unknown, acc: unknown, chg: unknown): unknown {
  if ((b >= nb)) {
    return [xaAirListToVec(reverse(acc)), subM, chg];
  } else {
    const blk = al_vec_ref(blocks, b);
    const iv = xaAirBlkInsts(blk);
    const ni = al_len(iv);
    const seeds = ((ni >= 8n) ? xaAirR2vStoreSeeds(iv, 0n, ni, null) : null);
    const dp = ((seeds === null) ? null : xaAirR2vDefPos(iv, 0n, ni, new Map(), new Map()));
    const wr = (
      (dp === null)
        ? null
        : xaAirR2vWantWalk(seeds, head(dp), tail(dp), new Map(), new Map(), new Map(), 256n)
    );
    const wantLd = ((wr === null) ? null : head(wr));
    const wantBin = ((wr === null) ? null : tail(wr));
    const ldms = (
      ((!(wantLd === null)) && (al_len(wantLd) > 0n))
        ? xaAirR2vBuildLdMaps(mapKeys(wantLd), wantLd, tail(dp), iv, vt, new Map(), new Map())
        : null
    );
    const r = (
      ((!(ldms === null)) && (al_len(head(ldms)) > 0n))
        ? xaAirR2vBlkLoop(iv, 0n, ni, head(ldms), tail(ldms), wantBin, vt, taken, new Map(), new Map(), new Map(), new Map(), null, new Map(), new Map(), null, null)
        : [iv, taken, new Map(), null]
    );
    const nblk = (
      al_truthy(nth(3n, r))
        ? xaAirMkBlk(
          b,
          xaAirBlkName(blk),
          xaAirBlkParams(blk),
          nth(0n, r),
          xaAirBlkTerm(blk),
          xaAirBlkAttrs(blk)
        )
        : blk
    );
    const sm1 = ((al_len(nth(2n, r)) === 0n) ? subM : xaAirR2mMergeMap(mapKeys(nth(2n, r)), nth(2n, r), subM));
    return xaAirR2vBlks(blocks, al_wrap((b + 1n)), nb, vt, nth(1n, r), sm1, cons(nblk, acc), (al_truthy(chg) ? chg : nth(3n, r)));
  }
}

export function xaAirOptR2Slp2Fn(fn: unknown): unknown {
  if (((!al_truthy(xaAirOptLoopEnabledP(fn))) ||
    al_truthy(xaAirVHasAttrP(xaAirFnAttrs(fn), "opt-size")))) {
    return fn;
  } else {
    const blocks = xaAirFnBlocks(fn);
    const nb = al_len(blocks);
    const r = xaAirR2vBlks(blocks, 0n, nb, xaAirFnValtbl(fn), new Map(), new Map(), null, null);
    if ((!(al_truthy(nth(2n, r))))) {
      return fn;
    } else {
      const blks1 = nth(0n, r);
      const sm = nth(1n, r);
      if (((al_len(sm) > 0n) && (!(al_truthy(xaAirR2uFactsCleanP(fn, blocks, sm)))))) {
        return fn;
      } else {
        const blks2 = ((al_len(sm) === 0n) ? blks1 : xaAirOptApplySubstBlks(blks1, 0n, nb, sm, null));
        return xaAirOptLCfgDce(xaAirOptRebuildFn(fn, blks2));
      }
    }
  }
}

/** Record derived-bound (`ubv:`/`ub8v:`) and dominating `ult` (`ul:`/`um:`) facts along one branch edge in dom-prop `ptr-m`. */
export function xaAirOptDpRelEdge(cinfo: unknown, pol: unknown, ptrM: unknown, srng: unknown): unknown {
  if ((!pairp(cinfo))) {
    return ptrM;
  } else {
    const op0 = head(cinfo);
    const op = (al_truthy(pol) ? op0 : xaAirOptLDpNegCmp(op0));
    const a = nth(1n, cinfo);
    const b = nth(2n, cinfo);
    if ((al_equal(op, "l.ult") &&
      al_eq(xaAirVOpTag(a), sym("var")) &&
      al_eq(xaAirVOpTag(b), sym("var")))) {
      const ia = xaAirVOpArg1(a);
      const lb = xaAirVOpArg1(b);
      const p1 = mapPut(ptrM, ("ul:" + (ia + (":" + lb))), true);
      const ak = (ptrM.get(("ak:" + ia)) ?? null);
      const br = ((ak === null) ? null : (srng.get(head(ak)) ?? null));
      if (((!(ak === null)) &&
        pairp(br) &&
        (!(head(br) === null)) &&
        (head(br) >= 0n) &&
        (!(tail(br) === null)) &&
        (tail(br) <= 4611686018427387903n))) {
        const mk = ("um:" + (head(ak) + (":" + lb)));
        const old = (p1.get(mk) ?? null);
        const p2 = mapPut(p1, ("ul:" + (head(ak) + (":" + lb))), true);
        if ((numberp(old) && (old >= tail(ak)))) {
          return p2;
        } else {
          return mapPut(p2, mk, tail(ak));
        }
      } else {
        return p1;
      }
    } else if ((al_equal(op, "l.le") || al_equal(op, "l.lt") || al_equal(op, "l.ge") || al_equal(op, "l.gt"))) {
      const sw = (al_equal(op, "l.ge") || al_equal(op, "l.gt"));
      const loOp = (al_truthy(sw) ? b : a);
      const hiOp = (al_truthy(sw) ? a : b);
      const stP = (al_equal(op, "l.lt") || al_equal(op, "l.gt"));
      if ((!(al_eq(xaAirVOpTag(loOp), sym("var")) && al_eq(xaAirVOpTag(hiOp), sym("var"))))) {
        return ptrM;
      } else {
        const an = xaAirVOpArg1(loOp);
        const bn = xaAirVOpArg1(hiOp);
        const ra = (srng.get(an) ?? null);
        if ((!(pairp(ra) && (!(head(ra) === null)) && (head(ra) >= 0n)))) {
          return ptrM;
        } else {
          const b8 = (ptrM.get(("lb8:" + bn)) ?? null);
          const bu = (ptrM.get(("lb:" + bn)) ?? null);
          if ((pairp(b8) && (al_wrap((tail(b8) + (al_truthy(stP) ? 1n : 0n))) >= 1n))) {
            return mapPut(ptrM, ("ub8v:" + an), cons(head(b8), al_wrap((tail(b8) + (al_truthy(stP) ? 1n : 0n)))));
          } else if ((pairp(bu) && (al_wrap((tail(bu) + (al_truthy(stP) ? 1n : 0n))) >= 1n))) {
            return mapPut(ptrM, ("ubv:" + an), cons(head(bu), al_wrap((tail(bu) + (al_truthy(stP) ? 1n : 0n)))));
          } else {
            return ptrM;
          }
        }
      }
    } else {
      return ptrM;
    }
  }
}

/** True when `iv[i..end-1]` consists exclusively of strictly pure, non-trapping scalar instructions. */
// local
function xaAirR2tcPurePrefixP(iv: readonly unknown[], i: bigint, end: bigint): unknown {
  if ((i >= end)) {
    return true;
  } else {
    const op = al_str(xaAirInstOp(al_vec_ref(iv, i)));
    if ((al_equal(op, "l.val.bits") ||
      al_equal(op, "l.eq") ||
      al_equal(op, "l.ne") ||
      al_equal(op, "l.lt") ||
      al_equal(op, "l.le") ||
      al_equal(op, "l.gt") ||
      al_equal(op, "l.ge") ||
      al_equal(op, "l.add") ||
      al_equal(op, "l.sub") ||
      al_equal(op, "l.bitcast") ||
      al_equal(op, "h.const"))) {
      return xaAirR2tcPurePrefixP(iv, al_wrap((i + 1n)), end);
    } else {
      return null;
    }
  }
}

/** True when every operand in `ops` is an immediate or a direct `(var p)` belonging to entry parameter set `pset`. */
// local
function xaAirR2tcArgsInParamsP(ops: unknown, pset: unknown): unknown {
  if ((ops === null)) {
    return true;
  } else {
    const tg = xaAirVOpTag(head(ops));
    if ((al_eq(tg, sym("imm-i")) ||
      al_eq(tg, sym("imm-f")) ||
      al_eq(tg, sym("imm-nil")) ||
      al_eq(tg, sym("imm-t")) ||
      al_eq(tg, sym("imm-sym")) ||
      (al_eq(tg, sym("var")) && pset.has(xaAirVOpArg1(head(ops)))))) {
      return xaAirR2tcArgsInParamsP(tail(ops), pset);
    } else {
      return null;
    }
  }
}

/**
 * Match a self-recursive function whose entry block has a strictly pure prefix ending in `br (l.eq (l.val.bits p_k) K) base rec`
 * where `base` is empty and ends in `tailcall`/`tailcall.u` using ONLY entry parameters or immediates.
 */
// local
function xaAirR2tcMatch(fn: unknown): unknown {
  const blocks = xaAirFnBlocks(fn);
  const nb = al_len(blocks);
  const bi = xaAirFnBlkidx(fn);
  if (((nb < 3n) ||
    al_truthy(xaAirVHasAttrP(xaAirFnAttrs(fn), "opt-size")) ||
    al_truthy(xaAirVHasAttrP(xaAirFnAttrs(fn), "wproof-body")))) {
    return null;
  } else {
    const b0 = al_vec_ref(blocks, 0n);
    const iv0 = xaAirBlkInsts(b0);
    const n0 = al_len(iv0);
    const tm0 = xaAirBlkTerm(b0);
    if (((tm0 === null) ||
      (!(al_equal(al_str(xaAirTermOp(tm0)), "br"))) ||
      (!(xaAirTermAttrs(tm0) === null)) ||
      (n0 < 2n) ||
      (n0 > 4n) ||
      (!(al_truthy(xaAirR2tcPurePrefixP(iv0, 0n, al_wrap((n0 - 1n)))))))) {
      return null;
    } else {
      const ci = al_vec_ref(iv0, al_wrap((n0 - 1n)));
      const cop = al_str(xaAirInstOp(ci));
      const cas = xaAirInstArgs(ci);
      const tas = xaAirTermArgs(tm0);
      const ok = (
        al_equal(cop, "l.eq")
          ? (
            (xaListLen(cas) === 2n)
              ? (
                al_eq(xaAirVOpTag(nth(0n, cas)), sym("var"))
                  ? (
                    al_eq(xaAirVOpTag(nth(1n, cas)), sym("imm-i"))
                      ? (
                        al_truthy(xaAirS3FixnumP(xaAirVOpArg1(nth(1n, cas))))
                          ? (
                            al_bool((xaListLen(tas) >= 3n)) &&
                            (
                              al_eq(xaAirVOpTag(nth(0n, tas)), sym("var")) &&
                              (
                                al_equal(xaAirVOpArg1(nth(0n, tas)), xaAirVDstName(head(xaAirInstDsts(ci)))) &&
                                (al_eq(xaAirVOpTag(nth(1n, tas)), sym("blk-ref")) && al_bool((nth(2n, nth(1n, tas)) === null)))
                              )
                            )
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
      const bid = (al_truthy(ok) ? (bi.get(al_str(xaAirVOpArg1(nth(1n, tas)))) ?? null) : null);
      const bb = ((bid === null) ? null : al_vec_ref(blocks, bid));
      const tmb = ((bb === null) ? null : xaAirBlkTerm(bb));
      const tcop = ((tmb === null) ? "" : al_str(xaAirTermOp(tmb)));
      const pset = xaAirOptLoopDset(xaAirBlkParams(b0), new Map());
      const tcOk = (
        (!(bb === null))
          ? (
            (al_len(xaAirBlkInsts(bb)) === 0n)
              ? (
                (!(al_truthy(xaAirVHasAttrP(xaAirBlkAttrs(bb), "handler"))))
                  ? (
                    (!(al_truthy(xaAirVHasAttrP(xaAirBlkAttrs(bb), "loop-header"))))
                      ? (
                        (al_equal(tcop, "tailcall") || al_equal(tcop, "tailcall.u"))
                          ? (
                            pairp(xaAirTermArgs(tmb))
                              ? (
                                al_eq(xaAirVOpTag(head(xaAirTermArgs(tmb))), sym("imm-sym"))
                                  ? (
                                    (!(al_equal(al_str(xaAirVOpArg1(head(xaAirTermArgs(tmb)))), al_str(xaAirFnName(fn)))))
                                      ? xaAirR2tcArgsInParamsP(tail(xaAirTermArgs(tmb)), pset)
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
      const pidx = (
        al_truthy(tcOk)
          ? xaAirR2rlParamOf(xaAirVOpArg1(nth(0n, cas)), xaAirBlkParams(b0), iv0, iv0, 0n)
          : -1n
      );
      if ((pidx < 0n)) {
        return null;
      } else {
        return [
          pidx,
          xaAirVOpArg1(nth(1n, cas)),
          xaAirTermArgs(tmb),
          xaAirTermAttrs(tmb),
          bid,
          (al_equal(tcop, "tailcall.u") ? "call.u" : "call")
        ];
      }
    }
  }
}

// local
function xaAirR2tcFindCall(blocks: readonly unknown[], b: bigint, nb: bigint, fname: unknown, np: bigint, nret: bigint, skipB: bigint, instTgts: unknown): unknown {
  if ((b >= nb)) {
    return null;
  } else {
    const blk = al_vec_ref(blocks, b);
    if (((b === skipB) ||
      al_truthy(xaAirVHasAttrP(xaAirBlkAttrs(blk), "handler")) ||
      instTgts.has(al_str(xaAirBlkName(blk))) ||
      (!(al_truthy(xaAirR2rlNoRegP(xaAirBlkInsts(blk), 0n, al_len(xaAirBlkInsts(blk)))))))) {
      return xaAirR2tcFindCall(blocks, al_wrap((b + 1n)), nb, fname, np, nret, skipB, instTgts);
    } else {
      const iv = xaAirBlkInsts(blk);
      const hit = xaAirR2tcFindInst(iv, 0n, al_len(iv), fname, np, nret);
      if ((hit === null)) {
        return xaAirR2tcFindCall(blocks, al_wrap((b + 1n)), nb, fname, np, nret, skipB, instTgts);
      } else {
        return cons(b, hit);
      }
    }
  }
}

// local
function xaAirR2tcFindInst(insts: readonly unknown[], i: bigint, n: bigint, fname: unknown, np: bigint, nret: bigint): unknown {
  if ((i >= n)) {
    return null;
  } else {
    const ins = al_vec_ref(insts, i);
    const op = al_str(xaAirInstOp(ins));
    const ds = xaAirInstDsts(ins);
    const as = xaAirInstArgs(ins);
    if (((al_equal(op, "call") || al_equal(op, "call.u")) &&
      (xaListLen(ds) === nret) &&
      (xaAirInstFacts(ins) === null) &&
      pairp(as) &&
      al_eq(xaAirVOpTag(head(as)), sym("imm-sym")) &&
      al_equal(al_str(xaAirVOpArg1(head(as))), fname) &&
      (xaListLen(tail(as)) === np))) {
      return [i, ins];
    } else {
      return xaAirR2tcFindInst(insts, al_wrap((i + 1n)), n, fname, np, nret);
    }
  }
}

// local
function xaAirR2tcFreshDsts(ds: unknown, pfx: unknown, k: bigint, vt: unknown, taken: unknown, dacc: unknown, vacc: unknown): unknown {
  if ((ds === null)) {
    return [reverse(dacc), reverse(vacc), taken];
  } else {
    const d = head(ds);
    const nm = xaAirOptLoopFreshBlk(pfx, "", k, vt, taken);
    return xaAirR2tcFreshDsts(tail(ds), pfx, al_wrap((k + 1n)), vt, mapPut(taken, nm, true), cons([nm, xaAirVDstType(d)], dacc), cons([sym("var"), nm], vacc));
  }
}

export function xaAirOptR2RecTcPeelFn(fn: unknown): unknown {
  const sp = xaAirR2tcMatch(fn);
  if ((sp === null)) {
    return fn;
  } else {
    const blocks = xaAirFnBlocks(fn);
    const nb = al_len(blocks);
    const vt = xaAirFnValtbl(fn);
    const bi = xaAirFnBlkidx(fn);
    const instTgts = xaAirDbpInstTgtsBlks(blocks, 0n, nb, new Map());
    const site = xaAirR2tcFindCall(blocks, 1n, nb, al_str(xaAirFnName(fn)), xaListLen(xaAirFnParams(fn)), xaListLen(xaAirFnRets(fn)), nth(4n, sp), instTgts);
    if (((site === null) || instTgts.has(al_str(xaAirBlkName(al_vec_ref(blocks, nth(4n, sp))))))) {
      return fn;
    } else {
      const pidx = nth(0n, sp);
      const kval = nth(1n, sp);
      const tcArgs = nth(2n, sp);
      const tcAttrs = nth(3n, sp);
      const bid = nth(0n, site);
      const idx = nth(1n, site);
      const cins = nth(2n, site);
      const cds = xaAirInstDsts(cins);
      const cargs = tail(xaAirInstArgs(cins));
      const blk = al_vec_ref(blocks, bid);
      const iv = xaAirBlkInsts(blk);
      const ni = al_len(iv);
      const ps0 = xaAirBlkParams(al_vec_ref(blocks, 0n));
      const pmap = xaAirR2jBindParams(ps0, cargs, new Map());
      if ((!(al_truthy(xaAirR2uFactsCleanP(fn, blocks, pmap))))) {
        return fn;
      } else {
        const argk = nth(pidx, cargs);
        const isVal = al_equal(al_str(xaAirVParamType(nth(pidx, ps0))), "val");
        const vb = xaAirOptLoopFreshBlk("_tcb_", "", 0n, vt, new Map());
        const cm = xaAirOptLoopFreshBlk("_tcc_", "", 0n, vt, mapPut(new Map(), vb, true));
        const tk0 = mapPut(mapPut(new Map(), vb, true), cm, true);
        const df = xaAirR2tcFreshDsts(cds, "_tcf_", 0n, vt, tk0, null, null);
        const ds = xaAirR2tcFreshDsts(cds, "_tcs_", 0n, vt, nth(2n, df), null, null);
        const fnm = xaAirOptLoopFreshBlk("tc_fast_", "", 0n, bi, new Map());
        const snm = xaAirOptLoopFreshBlk("tc_slow_", "", 0n, bi, mapPut(new Map(), fnm, true));
        const cnm = xaAirOptLoopFreshBlk("tc_cont_", "", 0n, bi, mapPut(mapPut(new Map(), fnm, true), snm, true));
        const preIs = reverse(xaAirOptGvnPrefix(iv, 0n, idx, null));
        const chkIs = (
          al_truthy(isVal)
            ? [
              xaAirMkInst([[vb, "i64"]], "l.val.bits", [argk], null, null, null),
              xaAirMkInst([[cm, "b1"]], "l.eq", [[sym("var"), vb], [sym("imm-i"), kval]], null, null, null)
            ]
            : [xaAirMkInst([[cm, "b1"]], "l.eq", [argk, [sym("imm-i"), kval]], null, null, null)]
        );
        const nbHd = xaAirMkBlk(
          bid,
          xaAirBlkName(blk),
          xaAirBlkParams(blk),
          xaAirListToVec(xaAppendFast(preIs, chkIs)),
          xaAirMkTerm(
            "br",
            [[sym("var"), cm], [sym("blk-ref"), fnm, null], [sym("blk-ref"), snm, null]],
            null,
            null
          ),
          xaAirBlkAttrs(blk)
        );
        const fArgs = cons(head(tcArgs), xaAirOptSubstOps(tail(tcArgs), pmap, null));
        const fAttrs = (() => {
          const mva = xaAirVGetAttr(xaAirInstAttrs(cins), "mv-exact");
          if (((mva === null) || (!(xaAirVGetAttr(tcAttrs, "mv-exact") === null)))) {
            return tcAttrs;
          } else {
            return cons(["mv-exact", mva], tcAttrs);
          }
        })();
        const nbF = xaAirMkBlk(
          -1n,
          fnm,
          null,
          xaAirListToVec([xaAirMkInst(nth(0n, df), nth(5n, sp), fArgs, null, xaAirInstSrc(cins), fAttrs)]),
          xaAirMkTerm("jump", [[sym("blk-ref"), cnm, nth(1n, df)]], null, null),
          null
        );
        const nbS = xaAirMkBlk(
          -1n,
          snm,
          null,
          xaAirListToVec(
            [
              xaAirMkInst(
                nth(0n, ds),
                xaAirInstOp(cins),
                xaAirInstArgs(cins),
                xaAirInstFacts(cins),
                xaAirInstSrc(cins),
                xaAirInstAttrs(cins)
              )
            ]
          ),
          xaAirMkTerm("jump", [[sym("blk-ref"), cnm, nth(1n, ds)]], null, null),
          null
        );
        const nbC = xaAirMkBlk(
          -1n,
          cnm,
          cds,
          xaAirR1VecSlice(iv, al_wrap((idx + 1n)), ni, null),
          xaAirBlkTerm(blk),
          xaAirR2uStripLh(xaAirBlkAttrs(blk), null)
        );
        const blks1 = xaAirR2ApplyEdits(blocks, 0n, nb, mapPut(new Map(), bid, nbHd), null);
        return xaAirOptLFnCore(xaAirOptRebuildFn(fn, xaAirOptLAppendBlks(blks1, 0n, nb, [nbF, nbS, nbC], null)));
      }
    }
  }
}

export function xaAirR2uRenHeInsts(iv: readonly unknown[], i: bigint, n: bigint, vren: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return xaAirListToVec(reverse(acc));
  } else {
    const ins = al_vec_ref(iv, i);
    return xaAirR2uRenHeInsts(iv, al_wrap((i + 1n)), n, vren, cons(
      xaAirMkInst(
        xaAirInstDsts(ins),
        xaAirInstOp(ins),
        xaAirR2uRenOps(xaAirInstArgs(ins), vren, new Map(), "", "", "", null),
        xaAirInstFacts(ins),
        xaAirInstSrc(ins),
        xaAirInstAttrs(ins)
      ),
      acc
    ));
  }
}

/** True when any target in `he-blk`'s terminator jumps back into `lset` (must reject in-place `he-clone-p`). */
// local
function xaAirR2uHeReentersOps(ops: unknown, lset: unknown, bi: unknown): unknown {
  if ((ops === null)) {
    return null;
  } else if (al_eq(xaAirVOpTag(head(ops)), sym("blk-ref"))) {
    const bid = (bi.get(al_str(xaAirVOpArg1(head(ops)))) ?? null);
    if (((!(bid === null)) && lset.has(bid))) {
      return true;
    } else {
      return xaAirR2uHeReentersOps(tail(ops), lset, bi);
    }
  } else if (al_eq(xaAirVOpTag(head(ops)), sym("sw-arm"))) {
    return xaAirR2uHeReentersOps(cons(nth(2n, head(ops)), tail(ops)), lset, bi);
  } else {
    return xaAirR2uHeReentersOps(tail(ops), lset, bi);
  }
}

export function xaAirR2uHeReentersP(heBlk: unknown, lset: unknown, bi: unknown): unknown {
  const tm = xaAirBlkTerm(heBlk);
  if ((tm === null)) {
    return null;
  } else {
    return xaAirR2uHeReentersOps(xaAirTermArgs(tm), lset, bi);
  }
}

/** True when SSA name is a hoisted or CSE'd 64-bit constant (`_lhk_*` or `_c64_*`) that must never be folded back inline. */
export function xaAirOptR2HoistedVarP(name: unknown): unknown {
  return (
    stringp(name)
      ? (
        (al_len(name) >= 5n)
          ? al_or(stringEqAt(name, 0n, "_lhk_"), () => stringEqAt(name, 0n, "_c64_"))
          : null
      )
      : null
  );
}

/** True when AIR operand references a hoisted 64-bit constant variable (`_lhk_*` or `_c64_*`). */
export function xaAirOptR2HoistedOpP(opnd: unknown): unknown {
  return (al_eq(xaAirVOpTag(opnd), sym("var")) ? xaAirOptR2HoistedVarP(xaAirVOpArg1(opnd)) : null);
}

/** Base-2 exponent in 1..63 for exact wrapping 64-bit powers of two (including -2^63 === 2^63 mod 2^64), else -1. */
export function xaAirOptR2Pow2Exp64(n: unknown): bigint {
  if (((!numberp(n)) || f64p(n))) {
    return -1n;
  } else if ((n === -9223372036854775808n)) {
    return 63n;
  } else if ((n < 2n)) {
    return -1n;
  } else {
    return xaAirOptU64Pow2Exp(n);
  }
}

/** Wrapping signed 64-bit constant evaluation for l.add, l.sub, and l.mul using exact arbitrary-precision arithmetic. */
export function xaAirOptR2EvalBin64Arith(opstr: unknown, a: unknown, b: unknown): unknown {
  if ((!(al_truthy(xaAirOptKbWordP(a)) && al_truthy(xaAirOptKbWordP(b))))) {
    return null;
  } else if (al_equal(opstr, "l.mul")) {
    return cons(true, xaAirOptKbWrap((a * b)));
  } else if (al_equal(opstr, "l.add")) {
    return cons(true, xaAirOptKbWrap((a + b)));
  } else if (al_equal(opstr, "l.sub")) {
    return cons(true, xaAirOptKbWrap((a - b)));
  } else {
    return null;
  }
}

/** Records non-hoisted wrapping `l.mul x C` shapes into `def-m` for downstream constant-multiply reassociation. */
export function xaAirOptR2RecMulDef(defM: unknown, d0: unknown, opstr: unknown, a0: unknown, a1: unknown, ca: unknown, cb: unknown, valtbl: unknown): unknown {
  if ((!(al_equal(opstr, "l.mul")))) {
    return defM;
  } else if ((al_eq(xaAirVOpTag(a0), sym("var")) &&
    (!(cb === null)) &&
    al_truthy(xaAirOptKbWordP(tail(cb))) &&
    (!al_truthy(xaAirOptR2HoistedOpP(a1))) &&
    al_equal(al_str(xaAirVOpType(a0, valtbl)), "i64"))) {
    return mapPut(defM, d0, [sym("mul-imm"), a0, tail(cb)]);
  } else if ((al_eq(xaAirVOpTag(a1), sym("var")) &&
    (!(ca === null)) &&
    al_truthy(xaAirOptKbWordP(tail(ca))) &&
    (!al_truthy(xaAirOptR2HoistedOpP(a0))) &&
    al_equal(al_str(xaAirVOpType(a1, valtbl)), "i64"))) {
    return mapPut(defM, d0, [sym("mul-imm"), a1, tail(ca)]);
  } else {
    return defM;
  }
}

/** Classifies combined wrapping 64-bit multiplier `c` on `x-op` into `'const`, `'copy`, `'neg`, `'shl`, or `'mul`. */
// local
function xaAirOptR2MulCombine(xOp: unknown, c: unknown): unknown {
  if ((c === 0n)) {
    return [sym("const"), null, 0n];
  } else if ((c === 1n)) {
    return [sym("copy"), xOp, 0n];
  } else if ((c === -1n)) {
    return [sym("neg"), xOp, 0n];
  } else {
    const k = xaAirOptR2Pow2Exp64(c);
    if ((k >= 1n)) {
      return [sym("shl"), xOp, k];
    } else {
      return [sym("mul"), xOp, c];
    }
  }
}

/**
 * Matches wrapping 64-bit `(l.mul (l.mul x C1) C2)`, `(l.mul (l.shl x k) C2)`, and `(l.mul x -1)`.
 * Never touches hoisted `_lhk_*`/`_c64_*` constants or attributed instructions.
 */
export function xaAirOptR2MatchMulReassoc(opstr: unknown, a0: unknown, a1: unknown, ca: unknown, cb: unknown, defM: unknown, attrs: unknown): unknown {
  if (((!(al_equal(opstr, "l.mul"))) ||
    (!(attrs === null)) ||
    al_truthy(xaAirOptR2HoistedOpP(a0)) ||
    al_truthy(xaAirOptR2HoistedOpP(a1)))) {
    return null;
  } else {
    const vf = (
      al_eq(xaAirVOpTag(a0), sym("var"))
        ? ((!(cb === null)) ? xaAirOptKbWordP(tail(cb)) : null)
        : null
    );
    const vs = (
      (!al_truthy(vf))
        ? (
          al_eq(xaAirVOpTag(a1), sym("var"))
            ? ((!(ca === null)) ? xaAirOptKbWordP(tail(ca)) : null)
            : null
        )
        : null
    );
    const vop = (al_truthy(vf) ? a0 : (al_truthy(vs) ? a1 : null));
    const k2 = (al_truthy(vf) ? tail(cb) : (al_truthy(vs) ? tail(ca) : null));
    const dv = ((vop === null) ? null : (defM.get(xaAirVOpArg1(vop)) ?? null));
    if ((vop === null)) {
      return null;
    } else if ((pairp(dv) && al_eq(head(dv), sym("mul-imm")))) {
      return xaAirOptR2MulCombine(nth(1n, dv), xaAirOptKbWrap((nth(2n, dv) * k2)));
    } else if ((pairp(dv) && al_eq(head(dv), sym("shl")) && (nth(2n, dv) >= 1n) && (nth(2n, dv) <= 63n))) {
      const c = xaAirOptKbWrap((xaAirOptKbPow2(nth(2n, dv)) * k2));
      const pk = xaAirOptR2Pow2Exp64(c);
      if ((c === 0n)) {
        return [sym("const"), null, 0n];
      } else if ((pk >= 1n)) {
        return [sym("shl"), nth(1n, dv), pk];
      } else if (((nth(2n, dv) < 3n) && al_truthy(xaAirOptKbImm32P(c)))) {
        return [sym("mul"), nth(1n, dv), c];
      } else {
        return null;
      }
    } else if ((k2 === -1n)) {
      return [sym("neg"), vop, 0n];
    } else {
      return null;
    }
  }
}

/** Emits a matched wrapping constant-mul rewrite (`const`/`copy`/`neg`/`shl`/`mul`) and resumes `xa-air-opt-l-sr-insts`. */
export function xaAirOptR2EmitMulReassoc(insts: readonly unknown[], i: bigint, n: bigint, valtbl: unknown, blocks: unknown, tag0M: unknown, ci64M: unknown, cb1M: unknown, notB1M: unknown, defM: unknown, subst: unknown, ext1: unknown, tmpId: unknown, acc: unknown, chg: unknown, d0: unknown, dsts: unknown, facts: unknown, isrc: unknown, attrs: unknown, ins: unknown, fit61M: unknown, allocM: unknown, fstore1: unknown, mr: unknown): unknown {
  const mk = head(mr);
  const mx = nth(1n, mr);
  const mv = nth(2n, mr);
  if (al_eq(mk, sym("const"))) {
    const nins = xaAirMkInst(dsts, "l.add", [[sym("imm-i"), mv], [sym("imm-i"), 0n]], facts, isrc, attrs);
    return xaAirOptLSrInsts(
      insts,
      al_wrap((i + 1n)),
      n,
      valtbl,
      blocks,
      ((al_mod(mv, 8n) === 0n) ? mapPut(tag0M, d0, true) : tag0M),
      mapPut(ci64M, d0, mv),
      cb1M,
      notB1M,
      defM,
      mapPut(subst, d0, [sym("imm-i"), mv]),
      [(al_truthy(xaAirLFixnumFits(mv)) ? mapPut(fit61M, d0, true) : fit61M), allocM, fstore1],
      tmpId,
      xaAirOptLSrAcc(insts, i, nins, acc, chg, true),
      true
    );
  } else if (al_eq(mk, sym("copy"))) {
    const cr = xaAirOptLCopyToOp(d0, mx, "i64", valtbl, tag0M, ci64M, defM, fit61M, subst);
    return xaAirOptLSrInsts(
      insts,
      al_wrap((i + 1n)),
      n,
      valtbl,
      blocks,
      nth(1n, cr),
      nth(2n, cr),
      cb1M,
      notB1M,
      nth(3n, cr),
      nth(0n, cr),
      [nth(4n, cr), allocM, fstore1],
      tmpId,
      xaAirOptLSrAcc(insts, i, ins, acc, chg, true),
      true
    );
  } else if (al_eq(mk, sym("neg"))) {
    const nins = xaAirMkInst(dsts, "l.sub", [[sym("imm-i"), 0n], mx], facts, isrc, attrs);
    const ndef = (
      (al_eq(xaAirVOpTag(mx), sym("var")) && al_equal(al_str(xaAirVOpType(mx, valtbl)), "i64"))
        ? mapPut(defM, d0, [sym("mul-imm"), mx, -1n])
        : defM
    );
    return xaAirOptLSrInsts(
      insts,
      al_wrap((i + 1n)),
      n,
      valtbl,
      blocks,
      tag0M,
      ci64M,
      cb1M,
      notB1M,
      ndef,
      subst,
      ext1,
      tmpId,
      xaAirOptLSrAcc(insts, i, nins, acc, chg, true),
      true
    );
  } else if (al_eq(mk, sym("shl"))) {
    const nins = xaAirMkInst(dsts, "l.shl", [mx, [sym("imm-i"), mv]], facts, isrc, attrs);
    const nt0 = (((mv >= 3n) || al_truthy(xaAirOptLOpTag0P(mx, tag0M))) ? mapPut(tag0M, d0, true) : tag0M);
    const d1 = mapPut(defM, d0, [sym("shl"), mx, mv]);
    const ndef = ((mv === 3n) ? mapPut(d1, "!s3!", true) : d1);
    return xaAirOptLSrInsts(
      insts,
      al_wrap((i + 1n)),
      n,
      valtbl,
      blocks,
      nt0,
      ci64M,
      cb1M,
      notB1M,
      ndef,
      subst,
      ext1,
      tmpId,
      xaAirOptLSrAcc(insts, i, nins, acc, chg, true),
      true
    );
  } else {
    const nins = xaAirMkInst(dsts, "l.mul", [mx, [sym("imm-i"), mv]], facts, isrc, attrs);
    const nt0 = (
      ((al_mod(mv, 8n) === 0n) || al_truthy(xaAirOptLOpTag0P(mx, tag0M)))
        ? mapPut(tag0M, d0, true)
        : tag0M
    );
    const ndef = mapPut(defM, d0, [sym("mul-imm"), mx, mv]);
    return xaAirOptLSrInsts(
      insts,
      al_wrap((i + 1n)),
      n,
      valtbl,
      blocks,
      nt0,
      ci64M,
      cb1M,
      notB1M,
      ndef,
      subst,
      ext1,
      tmpId,
      xaAirOptLSrAcc(insts, i, nins, acc, chg, true),
      true
    );
  }
}

/** True when operand `op` has a cheap local witness of trailing zero bits for triggering KB analysis on `l.mul`. */
// local
function xaAirOptR2KbTzArgP(op: unknown, valtbl: unknown, blocks: unknown): unknown {
  const tg = xaAirVOpTag(op);
  if (al_eq(tg, sym("imm-i"))) {
    const k = xaAirVOpArg1(op);
    return (numberp(k) && (al_bool((!f64p(k))) && al_bool((al_mod(k, 2n) === 0n))));
  } else if (al_eq(tg, sym("var"))) {
    const vn = xaAirVOpArg1(op);
    if (al_truthy(xaAirOptR2HoistedVarP(vn))) {
      return null;
    } else {
      const d = xaAirOptKbDefOf(op, valtbl, blocks);
      return (
        pairp(d)
          ? (() => {
            const dop = head(d);
            return (
              al_equal(dop, "l.shl") ||
              (al_equal(dop, "l.mul") || (al_equal(dop, "l.and") || al_equal(dop, "l.val.bits")))
            );
          })()
          : null
      );
    }
  } else {
    return null;
  }
}

/** Cheap KB scan trigger: returns t when `l.mul` has BOTH operands with trailing zeros so KB can fold `tz(a)+tz(b) >= 64` to 0. */
export function xaAirOptR2KbMulTrigP(opstr: unknown, c2: bigint, ins: unknown, valtbl: unknown, blocks: unknown): unknown {
  if ((!((c2 === 109n) && al_equal(opstr, "l.mul")))) {
    return null;
  } else {
    const args = xaAirInstArgs(ins);
    return (
      pairp(args)
        ? (
          pairp(tail(args))
            ? (
              al_truthy(xaAirOptR2KbTzArgP(head(args), valtbl, blocks))
                ? xaAirOptR2KbTzArgP(nth(1n, args), valtbl, blocks)
                : null
            )
            : null
        )
        : null
    );
  }
}

/** Lexicographic `a < b` comparison on strings in pure Stage-0 Lisp for deterministic commutative operand ordering. */
// local
function xaAirR2gStrLt(a: string, b: string, i: bigint, na: bigint, nb: bigint): boolean {
  if ((i >= na)) {
    return al_bool((na < nb));
  } else if ((i >= nb)) {
    return null;
  } else {
    const ca = al_at(a, i);
    const cb = al_at(b, i);
    if ((ca < cb)) {
      return true;
    } else if ((ca > cb)) {
      return null;
    } else {
      return xaAirR2gStrLt(a, b, al_wrap((i + 1n)), na, nb);
    }
  }
}

/** Self-delimiting key fragment for one scalar AIR-L operand (`var` or `imm-i`), else nil. */
// local
function xaAirR2gOpndKey(o: unknown): unknown {
  const tg = xaAirVOpTag(o);
  if (al_eq(tg, sym("var"))) {
    const vn = xaAirVOpArg1(o);
    if (stringp(vn)) {
      return ("v" + al_str(al_len(vn)) + ":" + vn);
    } else {
      return null;
    }
  } else if (al_eq(tg, sym("imm-i"))) {
    const v = xaAirVOpArg1(o);
    if ((numberp(v) && (!f64p(v)))) {
      return ("i" + al_str(v) + ";");
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** True when binary scalar op is commutative (`l.mul`, `l.xor`, `l.or`, `l.and`, `l.add`, `l.eq`, `l.ne`). */
// local
function xaAirR2gCommP(op: unknown): unknown {
  return (
    al_equal(op, "l.mul") ||
    (
      al_equal(op, "l.xor") ||
      (
        al_equal(op, "l.or") ||
        (
          al_equal(op, "l.and") ||
          (al_equal(op, "l.add") || (al_equal(op, "l.eq") || al_equal(op, "l.ne")))
        )
      )
    )
  );
}

/** Canonical GVN key for same-block `b1` comparisons (`l.eq`/`l.ne`/`l.lt`..`l.uge`) feeding `l.select` CSE. */
// local
function xaAirR2gCmpKey(op: unknown, args: unknown): unknown {
  if ((!((xaListLen(args) === 2n) &&
    (al_equal(op, "l.eq") ||
      al_equal(op, "l.ne") ||
      al_equal(op, "l.lt") ||
      al_equal(op, "l.le") ||
      al_equal(op, "l.gt") ||
      al_equal(op, "l.ge") ||
      al_equal(op, "l.ult") ||
      al_equal(op, "l.ule") ||
      al_equal(op, "l.ugt") ||
      al_equal(op, "l.uge"))))) {
    return null;
  } else {
    const k0 = xaAirR2gOpndKey(nth(0n, args));
    const k1 = xaAirR2gOpndKey(nth(1n, args));
    if (((k0 === null) || (k1 === null))) {
      return null;
    } else if ((al_truthy(xaAirR2gCommP(op)) && al_truthy(xaAirR2gStrLt(k1, k0, 0n, al_len(k1), al_len(k0))))) {
      return ("#cmp|" + op + "|" + k1 + "|" + k0);
    } else {
      return ("#cmp|" + op + "|" + k0 + "|" + k1);
    }
  }
}

/** Canonical GVN key for `l.mul`, `l.xor`, `l.or`, `l.and`, `l.shl`, `l.shr`, `l.sar`, `l.add`, `l.sub`, or `l.select`. */
export function xaAirR2gExprKey(op: unknown, args: unknown, allowAddSel: unknown): unknown {
  if ((al_truthy(allowAddSel) && al_equal(op, "l.select") && (xaListLen(args) === 3n))) {
    const k0 = xaAirR2gOpndKey(nth(0n, args));
    const k1 = xaAirR2gOpndKey(nth(1n, args));
    const k2 = xaAirR2gOpndKey(nth(2n, args));
    if (((k0 === null) || (k1 === null) || (k2 === null))) {
      return null;
    } else {
      return ("#sel|" + k0 + "|" + k1 + "|" + k2);
    }
  } else if ((!(xaListLen(args) === 2n))) {
    return null;
  } else if ((!(al_equal(op, "l.mul") ||
    al_equal(op, "l.xor") ||
    al_equal(op, "l.or") ||
    al_equal(op, "l.and") ||
    al_equal(op, "l.shl") ||
    al_equal(op, "l.shr") ||
    al_equal(op, "l.sar") ||
    (al_truthy(allowAddSel) && (al_equal(op, "l.add") || al_equal(op, "l.sub")))))) {
    return null;
  } else if ((al_equal(op, "l.add") &&
    al_eq(xaAirVOpTag(nth(0n, args)), sym("imm-i")) &&
    al_equal(nth(1n, args), [sym("imm-i"), 0n]))) {
    return null;
  } else {
    const k0 = xaAirR2gOpndKey(nth(0n, args));
    const k1 = xaAirR2gOpndKey(nth(1n, args));
    if (((k0 === null) || (k1 === null))) {
      return null;
    } else if ((al_truthy(xaAirR2gCommP(op)) && al_truthy(xaAirR2gStrLt(k1, k0, 0n, al_len(k1), al_len(k0))))) {
      return ("#bw|" + op + "|" + k1 + "|" + k0);
    } else {
      return ("#bw|" + op + "|" + k0 + "|" + k1);
    }
  }
}

/**
 * Dom-prop fast-sub hook extending AIR-L GVN to `l.mul`, `l.xor`, `l.or`, `l.shr` (commutative canonicalized).
 * Leaves `l.shl`/`l.sar`/`l.and` intact for pre-R2 `uiv2`/`r1-bce-win`/`r2-post-dom` pattern matchers; all 7 ops
 * (`l.mul`, `l.xor`, `l.shr`, `l.shl`, `l.or`, `l.and`, `l.sar`) are GVN'd post-`uiv2` by `xa-air-opt-r2-gvn-fn`.
 */
export function xaAirOptR2DpBwMulSub(op: unknown, args: unknown, valtbl: unknown, addM0: unknown): unknown {
  if ((!(al_equal(op, "l.mul") ||
    al_equal(op, "l.xor") ||
    al_equal(op, "l.or") ||
    al_equal(op, "l.shr")))) {
    return null;
  } else {
    const k = xaAirR2gExprKey(op, args, null);
    if ((k === null)) {
      return null;
    } else {
      const hit = (addM0.get(k) ?? null);
      if ((hit === null)) {
        return cons(sym("rec"), k);
      } else {
        return cons(sym("hit"), hit);
      }
    }
  }
}

/** Intersects two availability maps, retaining `k -> v` only when both maps bind `k` to the exact same SSA name `v`. */
// local
function xaAirR2gInterKs(ks: unknown, m1: unknown, m2: unknown, out: unknown): unknown {
  if ((ks === null)) {
    return out;
  } else {
    const k = head(ks);
    const v1 = (m1.get(k) ?? null);
    const v2 = (m2.get(k) ?? null);
    return xaAirR2gInterKs(tail(ks), m1, m2, (((!(v2 === null)) && al_equal(v1, v2)) ? mapPut(out, k, v1) : out));
  }
}

/** Joins predecessor exit availability maps for a non-loop-header block; returns `(map)` if any predecessor is unvisited. */
// local
function xaAirR2gJoinPreds(ps: unknown, exitM: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    if ((acc === null)) {
      return new Map();
    } else {
      return acc;
    }
  } else {
    const em = (exitM.get(head(ps)) ?? null);
    if (((em === null) || (al_len(em) === 0n))) {
      return new Map();
    } else if ((acc === null)) {
      return xaAirR2gJoinPreds(tail(ps), exitM, em);
    } else {
      const n1 = al_len(acc);
      const n2 = al_len(em);
      const nx = (
        (n1 <= n2)
          ? xaAirR2gInterKs(mapKeys(acc), acc, em, new Map())
          : xaAirR2gInterKs(mapKeys(em), em, acc, new Map())
      );
      if ((al_len(nx) === 0n)) {
        return new Map();
      } else {
        return xaAirR2gJoinPreds(tail(ps), exitM, nx);
      }
    }
  }
}

/** Scans one block for GC-call-free commutative bitwise/mul/shift/select GVN; wipes `av` and `b1-av` at every call/alloc/safepoint. */
// local
function xaAirR2gInsts(insts: readonly unknown[], i: bigint, n: bigint, av: unknown, b1Av: unknown, subst: unknown, acc: unknown, chg: unknown): unknown {
  if ((i >= n)) {
    return [(al_truthy(chg) ? xaAirListToVec(reverse(acc)) : insts), av, subst, chg];
  } else {
    const ins0 = al_vec_ref(insts, i);
    const ins = ((al_len(subst) === 0n) ? ins0 : xaAirOptSubstInst(ins0, subst));
    const subChg = al_bool((!(al_eq(ins, ins0))));
    const op = xaAirOptLicmOpstr(xaAirInstOp(ins));
    const attrs = xaAirInstAttrs(ins);
    const facts = xaAirInstFacts(ins);
    const dsts = xaAirInstDsts(ins);
    const one = (pairp(dsts) && al_bool((tail(dsts) === null)));
    const d0 = (al_truthy(one) ? xaAirVDstName(head(dsts)) : null);
    const dty = (al_truthy(one) ? al_str(xaAirVDstType(head(dsts))) : "");
    const keepAcc = (al_truthy(chg) ? cons(ins, acc) : (al_truthy(subChg) ? cons(ins, xaAirOptGvnPrefix(insts, 0n, i, null)) : null));
    if ((!(al_truthy(xaAirOptLDpNoncallNogcP(op, attrs))))) {
      return xaAirR2gInsts(insts, al_wrap((i + 1n)), n, new Map(), new Map(), subst, keepAcc, (al_truthy(chg) ? chg : subChg));
    } else if ((al_truthy(one) &&
      al_equal(dty, "i64") &&
      (facts === null) &&
      (attrs === null) &&
      (!al_truthy(xaAirOptR2HoistedVarP(d0))))) {
      const k = xaAirR2gExprKey(op, xaAirInstArgs(ins), true);
      const hit = ((k === null) ? null : (av.get(k) ?? null));
      if ((!(hit === null))) {
        return xaAirR2gInsts(insts, al_wrap((i + 1n)), n, av, b1Av, mapPut(subst, d0, [sym("var"), hit]), (al_truthy(chg) ? acc : xaAirOptGvnPrefix(insts, 0n, i, null)), true);
      } else if ((!(k === null))) {
        return xaAirR2gInsts(insts, al_wrap((i + 1n)), n, mapPut(av, k, d0), b1Av, subst, keepAcc, (al_truthy(chg) ? chg : subChg));
      } else {
        return xaAirR2gInsts(insts, al_wrap((i + 1n)), n, av, b1Av, subst, keepAcc, (al_truthy(chg) ? chg : subChg));
      }
    } else if ((al_truthy(one) && al_equal(dty, "b1") && (facts === null) && (attrs === null))) {
      const k = xaAirR2gCmpKey(op, xaAirInstArgs(ins));
      const hit = ((k === null) ? null : (b1Av.get(k) ?? null));
      if ((!(hit === null))) {
        return xaAirR2gInsts(insts, al_wrap((i + 1n)), n, av, b1Av, mapPut(subst, d0, [sym("var"), hit]), (al_truthy(chg) ? acc : xaAirOptGvnPrefix(insts, 0n, i, null)), true);
      } else if ((!(k === null))) {
        return xaAirR2gInsts(insts, al_wrap((i + 1n)), n, av, mapPut(b1Av, k, d0), subst, keepAcc, (al_truthy(chg) ? chg : subChg));
      } else {
        return xaAirR2gInsts(insts, al_wrap((i + 1n)), n, av, b1Av, subst, keepAcc, (al_truthy(chg) ? chg : subChg));
      }
    } else {
      return xaAirR2gInsts(insts, al_wrap((i + 1n)), n, av, b1Av, subst, keepAcc, (al_truthy(chg) ? chg : subChg));
    }
  }
}

/** Walks RPO blocks running `xa-air-r2g-insts` on non-cold blocks without ever stretching raw `i64` across calls/GC. */
// local
function xaAirR2gRpo(rpo: unknown, blocks: readonly unknown[], predsM: unknown, instTgts: unknown, exitM: unknown, subst: unknown, edits: unknown, chg: unknown): unknown {
  if ((rpo === null)) {
    return [edits, subst, chg];
  } else {
    const b = head(rpo);
    const blk = al_vec_ref(blocks, b);
    const bat = xaAirBlkAttrs(blk);
    const bnm = al_str(xaAirBlkName(blk));
    const coldP = al_or(xaAirVHasAttrP(bat, "cold"), () => xaAirVHasAttrP(bat, "pwf-cold"));
    const resetP = (
      (b === 0n)
        ? true
        : (
          al_truthy(coldP)
            ? coldP
            : al_or(
              xaAirVHasAttrP(bat, "handler"),
              () => al_or(xaAirVHasAttrP(bat, "loop-header"), () => al_bool(instTgts.has(bnm)))
            )
        )
    );
    const av0 = (al_truthy(resetP) ? new Map() : xaAirR2gJoinPreds((predsM.get(b) ?? null), exitM, null));
    const iv = xaAirBlkInsts(blk);
    if (al_truthy(coldP)) {
      return xaAirR2gRpo(tail(rpo), blocks, predsM, instTgts, mapPut(exitM, b, new Map()), subst, edits, chg);
    } else {
      const r = xaAirR2gInsts(iv, 0n, al_len(iv), av0, new Map(), subst, null, null);
      const tm0 = xaAirBlkTerm(blk);
      const tm1 = (((tm0 === null) || (al_len(nth(2n, r)) === 0n)) ? tm0 : xaAirOptSubstTerm(tm0, nth(2n, r)));
      const bchg = al_or(nth(3n, r), () => al_bool((!(al_eq(tm1, tm0)))));
      const ed1 = (
        al_truthy(bchg)
          ? mapPut(edits, b, xaAirMkBlk(b, xaAirBlkName(blk), xaAirBlkParams(blk), nth(0n, r), tm1, bat))
          : edits
      );
      return xaAirR2gRpo(tail(rpo), blocks, predsM, instTgts, mapPut(exitM, b, nth(1n, r)), nth(2n, r), ed1, (al_truthy(chg) ? chg : bchg));
    }
  }
}

/**
 * Post-`uiv2`/post-`r2u` R2 AIR-L GVN for commutative `l.mul`/`l.xor`/`l.or`/`l.and`/`l.add` + shifts/sub/select.
 * Strictly restricts cross-block reuse to GC-call-free dominating paths (R1-safe on x86-64 and AArch64).
 */
export function xaAirOptR2GvnFn(fn: unknown): unknown {
  if (((!al_truthy(xaAirOptLoopEnabledP(fn))) ||
    al_truthy(xaAirVHasAttrP(xaAirFnAttrs(fn), "ffi-export")))) {
    return fn;
  } else {
    const blocks = xaAirFnBlocks(fn);
    const nb = al_len(blocks);
    if ((nb === 0n)) {
      return fn;
    } else {
      const blkidx = xaAirFnBlkidx(fn);
      const pri = ((nb === 1n) ? [new Map(), [0n], mapPut(new Map(), 0n, 0n)] : xaAirOptBlksPri(blocks, blkidx));
      const instTgts = xaAirDbpInstTgtsBlks(blocks, 0n, nb, new Map());
      const r = xaAirR2gRpo(nth(1n, pri), blocks, nth(0n, pri), instTgts, new Map(), new Map(), new Map(), null);
      if ((!(al_truthy(nth(2n, r))))) {
        return fn;
      } else {
        const sm = nth(1n, r);
        if (((al_len(sm) > 0n) && (!(al_truthy(xaAirR2uFactsCleanP(fn, blocks, sm)))))) {
          return fn;
        } else {
          const b0 = xaAirOptHMergeBlks(blocks, 0n, nb, nth(0n, r), null);
          const b1 = ((al_len(sm) === 0n) ? b0 : xaAirOptApplySubstBlks(b0, 0n, nb, sm, null));
          return xaAirOptDceFn(xaAirOptRebuildFnBi(fn, b1, blkidx));
        }
      }
    }
  }
}

/** Collects single-dst instruction defs (`def-m`) and packed-vector length loads (`plen-m`) across all blocks. */
// local
function xaAirR2tPrescanIs(insts: readonly unknown[], i: bigint, n: bigint, valtbl: unknown, defM: unknown, plenM: unknown): unknown {
  if ((i >= n)) {
    return cons(defM, plenM);
  } else {
    const ins = al_vec_ref(insts, i);
    const ds = xaAirInstDsts(ins);
    const one = (pairp(ds) && al_bool((tail(ds) === null)));
    const d0 = (al_truthy(one) ? xaAirVDstName(head(ds)) : null);
    const op = (al_truthy(one) ? xaAirOptLicmOpstr(xaAirInstOp(ins)) : "");
    const args = (al_truthy(one) ? xaAirInstArgs(ins) : null);
    const dm1 = (al_truthy(one) ? mapPut(defM, d0, ins) : defM);
    const isPlen = (
      al_truthy(one)
        ? (
          al_equal(op, "l.load")
            ? (
              (xaListLen(args) === 3n)
                ? (
                  al_eq(xaAirVOpTag(nth(0n, args)), sym("imm-type"))
                    ? (
                      al_equal(al_str(xaAirVOpArg1(nth(0n, args))), "i64")
                        ? (
                          al_eq(xaAirVOpTag(nth(1n, args)), sym("var"))
                            ? (
                              al_equal(nth(2n, args), [sym("imm-i"), 3n])
                                ? xaAirOptLicmPvecKindP(xaAirVValFacts(xaAirVOpArg1(nth(1n, args)), valtbl))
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
    return xaAirR2tPrescanIs(insts, al_wrap((i + 1n)), n, valtbl, dm1, (al_truthy(isPlen) ? mapPut(plenM, d0, true) : plenM));
  }
}

/** Block loop for `xa-air-r2t-prescan-is`. */
// local
function xaAirR2tPrescan(blocks: readonly unknown[], b: bigint, nb: bigint, valtbl: unknown, defM: unknown, plenM: unknown): unknown {
  if ((b >= nb)) {
    return cons(defM, plenM);
  } else {
    const iv = xaAirBlkInsts(al_vec_ref(blocks, b));
    const r = xaAirR2tPrescanIs(iv, 0n, al_len(iv), valtbl, defM, plenM);
    return xaAirR2tPrescan(blocks, al_wrap((b + 1n)), nb, valtbl, head(r), tail(r));
  }
}

/** True when `vn` is provably bounded `|vn| <= lim` (used for overflow-free `(x + 8*k) >> 3` and narrowing folds). */
// local
function xaAirR2tBoundedP(vn: unknown, defM: unknown, valtbl: unknown, bndM: unknown, lim: unknown): unknown {
  if (bndM.has(vn)) {
    return al_bool((lim >= 1125899906842624n));
  } else {
    const ins = (defM.get(vn) ?? null);
    if ((ins === null)) {
      return null;
    } else {
      const op = xaAirOptLicmOpstr(xaAirInstOp(ins));
      const as = xaAirInstArgs(ins);
      if (((al_equal(op, "l.zext") || al_equal(op, "l.sext")) && (xaListLen(as) === 2n))) {
        const w = xaAirOptKbWidth(xaAirVOpType(nth(1n, as), valtbl));
        return (al_bool((w > 0n)) && al_bool((lim >= 4294967295n)));
      } else if ((al_equal(op, "l.and") && (xaListLen(as) === 2n))) {
        const k = (al_eq(xaAirVOpTag(nth(1n, as)), sym("imm-i")) ? xaAirVOpArg1(nth(1n, as)) : (al_eq(xaAirVOpTag(nth(0n, as)), sym("imm-i")) ? xaAirVOpArg1(nth(0n, as)) : null));
        return (numberp(k) && (al_bool((!f64p(k))) && (al_bool((k >= 0n)) && al_bool((k <= lim)))));
      } else if ((al_equal(op, "l.val.bits") && pairp(as) && al_eq(xaAirVOpTag(head(as)), sym("var")))) {
        const fs = xaAirVValFacts(xaAirVOpArg1(head(as)), valtbl);
        const rg = (al_truthy(xaAirVHasFactP(fs, "fix")) ? xaAirOptKbParamRng(fs) : null);
        return (pairp(rg) && (al_bool(((head(rg) * 8n) >= (0n - lim))) && al_bool(((tail(rg) * 8n) <= lim))));
      } else if ((al_equal(op, "l.shl") &&
        (xaListLen(as) === 2n) &&
        al_eq(xaAirVOpTag(nth(0n, as)), sym("var")) &&
        al_equal(nth(1n, as), [sym("imm-i"), 3n]))) {
        return xaAirR2tBoundedP(xaAirVOpArg1(nth(0n, as)), defM, valtbl, bndM, al_div(lim, 8n));
      } else {
        return null;
      }
    }
  }
}

/** True when `vn` is provably in signed `i32` (`[-2^31, 2^31-1]`) or unsigned `[0, hi]` range. */
// local
function xaAirR2tInRangeP(vn: unknown, defM: unknown, valtbl: unknown, signedI32: unknown, hi: unknown): unknown {
  const ins = (defM.get(vn) ?? null);
  if ((ins === null)) {
    return null;
  } else {
    const op = xaAirOptLicmOpstr(xaAirInstOp(ins));
    const as = xaAirInstArgs(ins);
    if ((al_equal(op, "l.zext") && (xaListLen(as) === 2n))) {
      const w = xaAirOptKbWidth(xaAirVOpType(nth(1n, as), valtbl));
      return (al_bool((w > 0n)) && al_bool(((xaAirOptKbPow2(w) - 1n) <= hi)));
    } else if ((al_truthy(signedI32) && al_equal(op, "l.sext") && (xaListLen(as) === 2n))) {
      const w = xaAirOptKbWidth(xaAirVOpType(nth(1n, as), valtbl));
      return (al_bool((w > 0n)) && al_bool((w <= 32n)));
    } else if ((al_equal(op, "l.and") && (xaListLen(as) === 2n))) {
      const k = (al_eq(xaAirVOpTag(nth(1n, as)), sym("imm-i")) ? xaAirVOpArg1(nth(1n, as)) : (al_eq(xaAirVOpTag(nth(0n, as)), sym("imm-i")) ? xaAirVOpArg1(nth(0n, as)) : null));
      return (numberp(k) && (al_bool((!f64p(k))) && (al_bool((k >= 0n)) && al_bool((k <= hi)))));
    } else {
      return null;
    }
  }
}

/** True when `vn` has low 3 bits provably zero (`l.and _ (8*m)` or `l.val.bits` of `fix`). */
// local
function xaAirR2tTag0P(vn: unknown, defM: unknown, valtbl: unknown): unknown {
  const ins = (defM.get(vn) ?? null);
  if ((ins === null)) {
    return null;
  } else {
    const op = xaAirOptLicmOpstr(xaAirInstOp(ins));
    const as = xaAirInstArgs(ins);
    if ((al_equal(op, "l.val.bits") && pairp(as) && al_eq(xaAirVOpTag(head(as)), sym("var")))) {
      return xaAirVHasFactP(xaAirVValFacts(xaAirVOpArg1(head(as)), valtbl), "fix");
    } else if ((al_equal(op, "l.and") && (xaListLen(as) === 2n))) {
      const k = (al_eq(xaAirVOpTag(nth(1n, as)), sym("imm-i")) ? xaAirVOpArg1(nth(1n, as)) : (al_eq(xaAirVOpTag(nth(0n, as)), sym("imm-i")) ? xaAirVOpArg1(nth(0n, as)) : null));
      return (numberp(k) && (al_bool((!f64p(k))) && al_bool((al_mod(k, 8n) === 0n))));
    } else {
      return null;
    }
  }
}

/**
 * Matches `(l.add (var x) (i c))` / `(l.add (i c) (var x))` / `(l.sub (var x) (i c))` with `c = 8*k`, `|c| <= 2^56`.
 * Returns `(cons xn k)` or nil.
 */
// local
function xaAirR2tMatchAdd8k(ins: unknown): unknown {
  if ((ins === null)) {
    return null;
  } else {
    const op = xaAirOptLicmOpstr(xaAirInstOp(ins));
    const as = xaAirInstArgs(ins);
    if ((!((al_equal(op, "l.add") || al_equal(op, "l.sub")) && (xaListLen(as) === 2n)))) {
      return null;
    } else {
      const a0 = nth(0n, as);
      const a1 = nth(1n, as);
      const p = ((al_eq(xaAirVOpTag(a0), sym("var")) && al_eq(xaAirVOpTag(a1), sym("imm-i"))) ? cons(xaAirVOpArg1(a0), (al_equal(op, "l.sub") ? (0n - xaAirVOpArg1(a1)) : xaAirVOpArg1(a1))) : ((al_equal(op, "l.add") &&
        al_eq(xaAirVOpTag(a1), sym("var")) &&
        al_eq(xaAirVOpTag(a0), sym("imm-i"))) ? cons(xaAirVOpArg1(a1), xaAirVOpArg1(a0)) : null));
      if ((pairp(p) &&
        numberp(tail(p)) &&
        (!f64p(tail(p))) &&
        (al_mod(tail(p), 8n) === 0n) &&
        (tail(p) >= -72057594037927936n) &&
        (tail(p) <= 72057594037927936n))) {
        return cons(head(p), al_div(tail(p), 8n));
      } else {
        return null;
      }
    }
  }
}

/** Counts all uses of SSA variable `vn` across instructions and terminators of `blocks[b..nb)`. */
// local
function xaAirR2tTotalUses(blocks: readonly unknown[], b: bigint, nb: bigint, vn: unknown, acc: bigint): bigint {
  if ((b >= nb)) {
    return acc;
  } else {
    const blk = al_vec_ref(blocks, b);
    const iv = xaAirBlkInsts(blk);
    const a1 = xaAirR2tUsesIs(iv, 0n, al_len(iv), vn, acc);
    const tm = xaAirBlkTerm(blk);
    const a2 = ((tm === null) ? a1 : xaAirUivCountOps(xaAirTermArgs(tm), vn, a1));
    return xaAirR2tTotalUses(blocks, al_wrap((b + 1n)), nb, vn, a2);
  }
}

/** Counts uses of `vn` across `insts[i..n)`. */
// local
function xaAirR2tUsesIs(insts: readonly unknown[], i: bigint, n: bigint, vn: unknown, acc: bigint): bigint {
  if ((i >= n)) {
    return acc;
  } else {
    return xaAirR2tUsesIs(insts, al_wrap((i + 1n)), n, vn, xaAirUivCountOps(xaAirInstArgs(al_vec_ref(insts, i)), vn, acc));
  }
}

/** True when instruction `ins` is a single-occurrence foldable `l.loadx`/`l.storex` index use of `vn` with `0 <= d + k*sc <= 4095`. */
// local
function xaAirR2tFoldableMemxP(ins: unknown, vn: unknown, k: unknown): boolean {
  const op = xaAirOptLicmOpstr(xaAirInstOp(ins));
  const args = xaAirInstArgs(ins);
  const al = xaListLen(args);
  const isLd = al_equal(op, "l.loadx");
  const isSt = al_equal(op, "l.storex");
  return (
    al_truthy((al_truthy(isLd) ? isLd : isSt))
      ? (
        (xaAirInstFacts(ins) === null)
          ? (
            (xaAirInstAttrs(ins) === null)
              ? (
                al_truthy((
                  al_truthy(isLd)
                    ? (al_bool((al === 4n)) || al_bool((al === 5n)))
                    : (al_bool((al === 5n)) || al_bool((al === 6n)))
                ))
                  ? (
                    al_eq(xaAirVOpTag(nth(0n, args)), sym("imm-type"))
                      ? (
                        al_eq(xaAirVOpTag(nth(2n, args)), sym("var"))
                          ? (
                            al_equal(xaAirVOpArg1(nth(2n, args)), vn)
                              ? (
                                al_eq(xaAirVOpTag(nth(3n, args)), sym("imm-i"))
                                  ? (
                                    (!(al_truthy(xaAirUivOpsMentionP([nth(1n, args)], vn, "__none__"))))
                                      ? (
                                        al_truthy((
                                          al_truthy(isLd)
                                            ? isLd
                                            : al_bool((!(al_truthy(xaAirUivOpsMentionP([((al === 6n) ? nth(5n, args) : nth(4n, args))], vn, "__none__")))))
                                        ))
                                          ? (() => {
                                            const sc = xaAirVOpArg1(nth(3n, args));
                                            const hasD = (al_truthy(isLd) ? al_bool((al === 5n)) : al_bool((al === 6n)));
                                            const d = ((!al_truthy(hasD)) ? 0n : (al_eq(xaAirVOpTag(nth(4n, args)), sym("imm-i")) ? xaAirVOpArg1(nth(4n, args)) : -1n));
                                            return (
                                              numberp(sc) &&
                                              (
                                                al_bool((!f64p(sc))) &&
                                                (
                                                  (
                                                    al_bool((sc === 1n)) ||
                                                    (al_bool((sc === 2n)) || (al_bool((sc === 4n)) || al_bool((sc === 8n))))
                                                  ) &&
                                                  (
                                                    numberp(d) &&
                                                    (al_bool((!f64p(d))) && (al_bool(((d + (k * sc)) >= 0n)) && al_bool(((d + (k * sc)) <= 4095n))))
                                                  )
                                                )
                                              )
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

/** Scans `insts[i..n)` stopping at the first call/GC barrier; returns `(cons count hit-barrier-p)` (`-1` on non-foldable use). */
// local
function xaAirR2tGcfreeIs(insts: readonly unknown[], i: bigint, n: bigint, vn: unknown, k: unknown, acc: bigint): unknown {
  if ((i >= n)) {
    return cons(acc, null);
  } else {
    const ins = al_vec_ref(insts, i);
    const op = xaAirOptLicmOpstr(xaAirInstOp(ins));
    if ((!(al_truthy(xaAirOptLDpNoncallNogcP(op, xaAirInstAttrs(ins)))))) {
      return cons(acc, true);
    } else if ((!(al_truthy(xaAirUivOpsMentionP(xaAirInstArgs(ins), vn, "__none__"))))) {
      return xaAirR2tGcfreeIs(insts, al_wrap((i + 1n)), n, vn, k, acc);
    } else if (al_truthy(xaAirR2tFoldableMemxP(ins, vn, k))) {
      return xaAirR2tGcfreeIs(insts, al_wrap((i + 1n)), n, vn, k, al_wrap((acc + 1n)));
    } else {
      return cons(-1n, true);
    }
  }
}

/** Walks single-pred GC-free successor blocks from `(cur-b, cur-i)` counting foldable `l.loadx`/`l.storex` uses of `vn`. */
// local
function xaAirR2tGcfreeWl(wl: unknown, blocks: readonly unknown[], blkidx: unknown, predsM: unknown, vn: unknown, k: unknown, acc: bigint, fuel: bigint): bigint {
  if (((wl === null) || (fuel <= 0n))) {
    return acc;
  } else {
    const it = head(wl);
    const b = head(it);
    const i0 = tail(it);
    const blk = al_vec_ref(blocks, b);
    const iv = xaAirBlkInsts(blk);
    const sr = xaAirR2tGcfreeIs(iv, i0, al_len(iv), vn, k, acc);
    if ((head(sr) < 0n)) {
      return -1n;
    } else if (al_truthy(tail(sr))) {
      return xaAirR2tGcfreeWl(tail(wl), blocks, blkidx, predsM, vn, k, head(sr), al_wrap((fuel - 1n)));
    } else {
      const tm = xaAirBlkTerm(blk);
      const top = ((tm === null) ? "" : al_str(xaAirTermOp(tm)));
      const tas = ((tm === null) ? null : xaAirTermArgs(tm));
      const nwl = xaAirR2tPushSpSuccs(top, tas, blocks, blkidx, predsM, tail(wl));
      return xaAirR2tGcfreeWl(nwl, blocks, blkidx, predsM, vn, k, head(sr), al_wrap((fuel - 1n)));
    }
  }
}

/** Pushes single-pred non-loop non-cold `jump`/`br` target blocks onto worklist `wl`. */
// local
function xaAirR2tPushSpSuccs(top: unknown, tas: unknown, blocks: readonly unknown[], blkidx: unknown, predsM: unknown, wl: unknown): unknown {
  const refs = ((al_equal(top, "jump") && pairp(tas)) ? [head(tas)] : ((al_equal(top, "br") && (xaListLen(tas) >= 3n)) ? [nth(1n, tas), nth(2n, tas)] : null));
  return xaAirR2tPushRefs(refs, blocks, blkidx, predsM, wl);
}

/** Appends eligible single-pred target blocks from `refs` onto `wl`. */
// local
function xaAirR2tPushRefs(refs: unknown, blocks: readonly unknown[], blkidx: unknown, predsM: unknown, wl: unknown): unknown {
  if ((refs === null)) {
    return wl;
  } else {
    const r = head(refs);
    const tid = (al_eq(xaAirVOpTag(r), sym("blk-ref")) ? (blkidx.get(al_str(xaAirVOpArg1(r))) ?? null) : null);
    const ps = ((tid === null) ? null : (predsM.get(tid) ?? null));
    const ok = (
      (!(tid === null))
        ? (
          pairp(ps)
            ? (
              (tail(ps) === null)
                ? (() => {
                  const at = xaAirBlkAttrs(al_vec_ref(blocks, tid));
                  return (
                    al_bool((!(al_truthy(xaAirVHasAttrP(at, "cold"))))) &&
                    (
                      al_bool((!(al_truthy(xaAirVHasAttrP(at, "pwf-cold"))))) &&
                      (
                        al_bool((!(al_truthy(xaAirVHasAttrP(at, "handler"))))) &&
                        al_bool((!(al_truthy(xaAirVHasAttrP(at, "loop-header")))))
                      )
                    )
                  );
                })()
                : null
            )
            : null
        )
        : null
    );
    return xaAirR2tPushRefs(tail(refs), blocks, blkidx, predsM, (al_truthy(ok) ? cons(cons(tid, 0n), wl) : wl));
  }
}

/** True iff every use of `vn` in the whole function is a foldable `l.loadx`/`l.storex` index reachable without crossing a call/GC. */
// local
function xaAirR2tAllMemxUsesP(blocks: readonly unknown[], nb: bigint, curB: bigint, curI: bigint, blkidx: unknown, predsM: unknown, vn: unknown, k: unknown): boolean {
  const tot = xaAirR2tTotalUses(blocks, 0n, nb, vn, 0n);
  if ((tot <= 0n)) {
    return null;
  } else {
    return al_bool((xaAirR2tGcfreeWl([cons(curB, al_wrap((curI + 1n)))], blocks, blkidx, predsM, vn, k, 0n, 12n) === tot));
  }
}

/**
 * Matches `(= (d0 i64) (l.sar (var a) (i 3)))` where `a = x + 8*k` (defined in GC-free `ng-def`) and `x` cannot wrap 64-bit signed.
 * Returns `(list new-insts-rev tmp-id sar3-av1 addk-m1)` or nil.
 */
// local
function xaAirR2tTrySar3Add(d0: unknown, dsts: unknown, isrc: unknown, args: unknown, blocks: readonly unknown[], nb: bigint, curB: bigint, curI: bigint, blkidx: unknown, predsM: unknown, defM: unknown, ngDef: unknown, valtbl: unknown, bndM: unknown, sar3Av: unknown, addkM: unknown, tmp: bigint): unknown {
  if ((!((xaListLen(args) === 2n) &&
    al_eq(xaAirVOpTag(nth(0n, args)), sym("var")) &&
    al_equal(nth(1n, args), [sym("imm-i"), 3n])))) {
    return null;
  } else {
    const ak = xaAirR2tMatchAdd8k((ngDef.get(xaAirVOpArg1(nth(0n, args))) ?? null));
    if (((ak === null) ||
      (!(al_truthy(xaAirR2tBoundedP(head(ak), defM, valtbl, bndM, 1152921504606846975n)))))) {
      return null;
    } else {
      const xn = head(ak);
      const k = tail(ak);
      const dxNg = (ngDef.get(xn) ?? null);
      const dx = (defM.get(xn) ?? null);
      const dxopNg = ((dxNg === null) ? "" : xaAirOptLicmOpstr(xaAirInstOp(dxNg)));
      const dxasNg = ((dxNg === null) ? null : xaAirInstArgs(dxNg));
      const dxop = ((dx === null) ? "" : xaAirOptLicmOpstr(xaAirInstOp(dx)));
      const hit = (sar3Av.get(xn) ?? null);
      if ((al_equal(dxopNg, "l.shl") &&
        (xaListLen(dxasNg) === 2n) &&
        al_eq(xaAirVOpTag(nth(0n, dxasNg)), sym("var")) &&
        al_equal(nth(1n, dxasNg), [sym("imm-i"), 3n]) &&
        al_truthy(xaAirR2tBoundedP(xaAirVOpArg1(nth(0n, dxasNg)), defM, valtbl, bndM, 144115188075855871n)))) {
        const yn = xaAirVOpArg1(nth(0n, dxasNg));
        const ni = xaAirMkInst(dsts, "l.add", [[sym("var"), yn], [sym("imm-i"), k]], null, isrc, null);
        return [[ni], tmp, sar3Av, mapPut(addkM, d0, cons(yn, k))];
      } else if ((!(hit === null))) {
        const ni = xaAirMkInst(dsts, "l.add", [[sym("var"), hit], [sym("imm-i"), k]], null, isrc, null);
        return [[ni], tmp, sar3Av, mapPut(addkM, d0, cons(hit, k))];
      } else if ((al_equal(dxopNg, "l.and") &&
        (xaListLen(dxasNg) === 2n) &&
        al_eq(xaAirVOpTag(nth(0n, dxasNg)), sym("var")) &&
        al_eq(xaAirVOpTag(nth(1n, dxasNg)), sym("imm-i")) &&
        al_truthy((() => {
          const m = xaAirVOpArg1(nth(1n, dxasNg));
          return (
            numberp(m) &&
            (
              al_bool((!f64p(m))) &&
              (
                al_bool((m >= 0n)) &&
                (al_bool((m <= 1152921504606846975n)) && al_bool((al_mod(m, 8n) === 0n)))
              )
            )
          );
        })()) &&
        al_truthy(xaAirR2tAllMemxUsesP(blocks, nb, curB, curI, blkidx, predsM, d0, k)))) {
        const zn = xaAirVOpArg1(nth(0n, dxasNg));
        const m = xaAirVOpArg1(nth(1n, dxasNg));
        const dz = (ngDef.get(zn) ?? null);
        const dzop = ((dz === null) ? "" : xaAirOptLicmOpstr(xaAirInstOp(dz)));
        const dzas = ((dz === null) ? null : xaAirInstArgs(dz));
        if ((al_equal(dzop, "l.sar") &&
          (xaListLen(dzas) === 2n) &&
          al_eq(xaAirVOpTag(nth(0n, dzas)), sym("var")) &&
          al_eq(xaAirVOpTag(nth(1n, dzas)), sym("imm-i")) &&
          al_truthy((() => {
            const s = xaAirVOpArg1(nth(1n, dzas));
            return (numberp(s) && (al_bool((!f64p(s))) && (al_bool((s >= 1n)) && al_bool((s <= 60n)))));
          })()))) {
          const s = xaAirVOpArg1(nth(1n, dzas));
          const fr1 = xaAirOptFreshVar("_r2ts_", tmp, valtbl);
          const fr2 = xaAirOptFreshVar("_r2tm_", tail(fr1), valtbl);
          const i1 = xaAirMkInst(
            [[head(fr1), "i64"]],
            "l.sar",
            [nth(0n, dzas), [sym("imm-i"), al_wrap((s + 3n))]],
            null,
            isrc,
            null
          );
          const i2 = xaAirMkInst(
            [[head(fr2), "i64"]],
            "l.and",
            [[sym("var"), head(fr1)], [sym("imm-i"), al_div(m, 8n)]],
            null,
            isrc,
            null
          );
          const i3 = xaAirMkInst(dsts, "l.add", [[sym("var"), head(fr2)], [sym("imm-i"), k]], null, isrc, null);
          return [[i3, i2, i1], tail(fr2), mapPut(sar3Av, xn, head(fr2)), mapPut(addkM, d0, cons(head(fr2), k))];
        } else {
          return null;
        }
      } else if ((al_equal(dxop, "l.val.bits") &&
        al_truthy(xaAirR2tAllMemxUsesP(blocks, nb, curB, curI, blkidx, predsM, d0, k)))) {
        const fr = xaAirOptFreshVar("_r2tu_", tmp, valtbl);
        const i1 = xaAirMkInst([[head(fr), "i64"]], "l.sar", [[sym("var"), xn], [sym("imm-i"), 3n]], null, isrc, null);
        const i2 = xaAirMkInst(dsts, "l.add", [[sym("var"), head(fr)], [sym("imm-i"), k]], null, isrc, null);
        return [[i2, i1], tail(fr), mapPut(sar3Av, xn, head(fr)), mapPut(addkM, d0, cons(head(fr), k))];
      } else {
        return null;
      }
    }
  }
}

/** Folds `(l.loadx/l.storex T base (var idx) sc [d] [val])` when `idx -> (base_idx . k)` in `addk-m` and `0 <= d+k*sc <= 4095`. */
// local
function xaAirR2tFoldMemx(ins: unknown, op: unknown, args: unknown, addkM: unknown): unknown {
  const isLd = al_equal(op, "l.loadx");
  const n = xaListLen(args);
  const okN = (
    al_truthy(isLd)
      ? (al_bool((n === 4n)) || al_bool((n === 5n)))
      : (al_bool((n === 5n)) || al_bool((n === 6n)))
  );
  if ((!(al_truthy(okN) &&
    (xaAirInstFacts(ins) === null) &&
    (xaAirInstAttrs(ins) === null) &&
    al_eq(xaAirVOpTag(nth(0n, args)), sym("imm-type")) &&
    al_eq(xaAirVOpTag(nth(2n, args)), sym("var")) &&
    al_eq(xaAirVOpTag(nth(3n, args)), sym("imm-i"))))) {
    return null;
  } else {
    const hit = (addkM.get(xaAirVOpArg1(nth(2n, args))) ?? null);
    const sc = xaAirVOpArg1(nth(3n, args));
    const hasD = (al_truthy(isLd) ? al_bool((n === 5n)) : al_bool((n === 6n)));
    const d = ((!al_truthy(hasD)) ? 0n : (al_eq(xaAirVOpTag(nth(4n, args)), sym("imm-i")) ? xaAirVOpArg1(nth(4n, args)) : null));
    if (((hit === null) ||
      (d === null) ||
      (!numberp(sc)) ||
      f64p(sc) ||
      (!((sc === 1n) || (sc === 2n) || (sc === 4n) || (sc === 8n))))) {
      return null;
    } else {
      const nd = (d + (tail(hit) * sc));
      if (((nd >= 0n) && (nd <= 4095n))) {
        return xaAirMkInst(
          xaAirInstDsts(ins),
          op,
          (
            al_truthy(isLd)
              ? [nth(0n, args), nth(1n, args), [sym("var"), head(hit)], nth(3n, args), [sym("imm-i"), nd]]
              : [
                nth(0n, args),
                nth(1n, args),
                [sym("var"), head(hit)],
                nth(3n, args),
                [sym("imm-i"), nd],
                (al_truthy(hasD) ? nth(5n, args) : nth(4n, args))
              ]
          ),
          null,
          xaAirInstSrc(ins),
          null
        );
      } else {
        return null;
      }
    }
  }
}

/** Rewrites signed compare `(cmp (l.shl narrow 3) tag0_var)` -> `(cmp narrow tag0_sar3)` when `tag0_sar3` already exists. */
// local
function xaAirR2tTryCmpShl3(ins: unknown, op: unknown, args: unknown, defM: unknown, valtbl: unknown, bndM: unknown, sar3Av: unknown): unknown {
  if ((!((al_equal(op, "l.eq") ||
      al_equal(op, "l.ne") ||
      al_equal(op, "l.lt") ||
      al_equal(op, "l.le") ||
      al_equal(op, "l.gt") ||
      al_equal(op, "l.ge")) &&
    (xaListLen(args) === 2n) &&
    (xaAirInstFacts(ins) === null) &&
    al_truthy(xaAirOptLSrCmpAttrsOkP(xaAirInstAttrs(ins))) &&
    al_eq(xaAirVOpTag(nth(0n, args)), sym("var")) &&
    al_eq(xaAirVOpTag(nth(1n, args)), sym("var"))))) {
    return null;
  } else {
    const v0 = xaAirVOpArg1(nth(0n, args));
    const v1 = xaAirVOpArg1(nth(1n, args));
    const d0 = (defM.get(v0) ?? null);
    const d1 = (defM.get(v1) ?? null);
    const s0 = (
      al_bool((!(d0 === null))) &&
      (
        al_equal(xaAirOptLicmOpstr(xaAirInstOp(d0)), "l.shl") &&
        (
          al_bool((xaListLen(xaAirInstArgs(d0)) === 2n)) &&
          (
            al_eq(xaAirVOpTag(nth(0n, xaAirInstArgs(d0))), sym("var")) &&
            al_equal(nth(1n, xaAirInstArgs(d0)), [sym("imm-i"), 3n])
          )
        )
      )
    );
    const s1 = (
      al_bool((!al_truthy(s0))) &&
      (
        al_bool((!(d1 === null))) &&
        (
          al_equal(xaAirOptLicmOpstr(xaAirInstOp(d1)), "l.shl") &&
          (
            al_bool((xaListLen(xaAirInstArgs(d1)) === 2n)) &&
            (
              al_eq(xaAirVOpTag(nth(0n, xaAirInstArgs(d1))), sym("var")) &&
              al_equal(nth(1n, xaAirInstArgs(d1)), [sym("imm-i"), 3n])
            )
          )
        )
      )
    );
    if ((al_truthy(s0) && al_truthy(xaAirR2tTag0P(v1, defM, valtbl)) && sar3Av.has(v1))) {
      const n0 = xaAirVOpArg1(nth(0n, xaAirInstArgs(d0)));
      if (al_truthy(xaAirR2tBoundedP(n0, defM, valtbl, bndM, 1152921504606846975n))) {
        return xaAirMkInst(
          xaAirInstDsts(ins),
          op,
          [[sym("var"), n0], [sym("var"), (sar3Av.get(v1) ?? null)]],
          null,
          xaAirInstSrc(ins),
          null
        );
      } else {
        return null;
      }
    } else if ((al_truthy(s1) && al_truthy(xaAirR2tTag0P(v0, defM, valtbl)) && sar3Av.has(v0))) {
      const n1 = xaAirVOpArg1(nth(0n, xaAirInstArgs(d1)));
      if (al_truthy(xaAirR2tBoundedP(n1, defM, valtbl, bndM, 1152921504606846975n))) {
        return xaAirMkInst(
          xaAirInstDsts(ins),
          op,
          [[sym("var"), (sar3Av.get(v0) ?? null)], [sym("var"), n1]],
          null,
          xaAirInstSrc(ins),
          null
        );
      } else {
        return null;
      }
    } else {
      return null;
    }
  }
}

/**
 * Redundant width-mask / ext-of-trunc elimination (`l.and (l.zext narrow) full_mask`, `l.trunc (l.and x full_mask)`,
 * `l.sext/l.zext (l.trunc x)` when `x` already fits). Returns `('sub . var)`, `('inst . nins)`, or nil.
 */
// local
function xaAirR2tTryNarrow(ins: unknown, op: unknown, args: unknown, dty: unknown, defM: unknown, valtbl: unknown, andM: unknown, trM: unknown): unknown {
  if (((!(xaAirInstFacts(ins) === null)) || (!(xaAirInstAttrs(ins) === null)))) {
    return null;
  } else if ((al_equal(op, "l.and") && al_equal(dty, "i64") && (xaListLen(args) === 2n))) {
    const a0 = nth(0n, args);
    const a1 = nth(1n, args);
    const pr = ((al_eq(xaAirVOpTag(a0), sym("var")) && al_eq(xaAirVOpTag(a1), sym("imm-i"))) ? cons(xaAirVOpArg1(a0), xaAirVOpArg1(a1)) : ((al_eq(xaAirVOpTag(a1), sym("var")) && al_eq(xaAirVOpTag(a0), sym("imm-i"))) ? cons(xaAirVOpArg1(a1), xaAirVOpArg1(a0)) : null));
    const di = ((pr === null) ? null : (defM.get(head(pr)) ?? null));
    if (((!(di === null)) &&
      al_equal(xaAirOptLicmOpstr(xaAirInstOp(di)), "l.zext") &&
      (xaListLen(xaAirInstArgs(di)) === 2n))) {
      const w = xaAirOptKbWidth(xaAirVOpType(nth(1n, xaAirInstArgs(di)), valtbl));
      const full = ((w > 0n) ? (xaAirOptKbPow2(w) - 1n) : 0n);
      if (((w > 0n) && al_truthy(xaAirOptKbWordP(tail(pr))) && (xaAirOptKbAnd(tail(pr), full) === full))) {
        return cons(sym("sub"), head(pr));
      } else {
        return null;
      }
    } else {
      return null;
    }
  } else if ((al_equal(op, "l.trunc") &&
    (xaListLen(args) === 2n) &&
    al_eq(xaAirVOpTag(nth(1n, args)), sym("var")))) {
    const w = xaAirOptKbWidth(dty);
    const hit = ((w > 0n) ? (andM.get(xaAirVOpArg1(nth(1n, args))) ?? null) : null);
    const full = ((w > 0n) ? (xaAirOptKbPow2(w) - 1n) : 0n);
    if ((pairp(hit) && (xaAirOptKbAnd(tail(hit), full) === full))) {
      return cons(
        sym("inst"),
        xaAirMkInst(
          xaAirInstDsts(ins),
          "l.trunc",
          [nth(0n, args), [sym("var"), head(hit)]],
          null,
          xaAirInstSrc(ins),
          null
        )
      );
    } else {
      return null;
    }
  } else if (((al_equal(op, "l.sext") || al_equal(op, "l.zext")) &&
    al_equal(dty, "i64") &&
    (xaListLen(args) === 2n) &&
    al_eq(xaAirVOpTag(nth(1n, args)), sym("var")))) {
    const hit = (trM.get(xaAirVOpArg1(nth(1n, args))) ?? null);
    if ((hit === null)) {
      return null;
    } else {
      const tw = head(hit);
      const xv = tail(hit);
      if ((al_equal(op, "l.sext") &&
        (tw === 32n) &&
        al_truthy(xaAirR2tInRangeP(xv, defM, valtbl, true, 2147483647n)))) {
        return cons(sym("sub"), xv);
      } else if ((al_equal(op, "l.zext") &&
        (tw === 8n) &&
        al_truthy(xaAirR2tInRangeP(xv, defM, valtbl, null, 255n)))) {
        return cons(sym("sub"), xv);
      } else if ((al_equal(op, "l.zext") &&
        (tw === 32n) &&
        al_truthy(xaAirR2tInRangeP(xv, defM, valtbl, null, 4294967295n)))) {
        return cons(sym("sub"), xv);
      } else {
        return null;
      }
    }
  } else {
    return null;
  }
}

/** Single-block instruction pass for `xa-air-opt-r2-tvec-clean-fn` (wipes GC-sensitive state on any call/safepoint). */
// local
function xaAirR2tInsts(insts: readonly unknown[], i: bigint, n: bigint, blocks: readonly unknown[], nb: bigint, curB: bigint, blkidx: unknown, predsM: unknown, defM: unknown, ngDef: unknown, valtbl: unknown, bndM: unknown, sar3Av: unknown, addkM: unknown, andM: unknown, trM: unknown, subst: unknown, tmp: bigint, acc: unknown, chg: unknown): unknown {
  if ((i >= n)) {
    return [
      (al_truthy(chg) ? xaAirListToVec(reverse(acc)) : insts),
      ngDef,
      sar3Av,
      addkM,
      andM,
      trM,
      subst,
      tmp,
      chg
    ];
  } else {
    const ins0 = al_vec_ref(insts, i);
    const ins = ((al_len(subst) === 0n) ? ins0 : xaAirOptSubstInst(ins0, subst));
    const subChg = al_bool((!(al_eq(ins, ins0))));
    const op = xaAirOptLicmOpstr(xaAirInstOp(ins));
    const args = xaAirInstArgs(ins);
    const attrs = xaAirInstAttrs(ins);
    const facts = xaAirInstFacts(ins);
    const dsts = xaAirInstDsts(ins);
    const one = (pairp(dsts) && al_bool((tail(dsts) === null)));
    const d0 = (al_truthy(one) ? xaAirVDstName(head(dsts)) : null);
    const dty = (al_truthy(one) ? al_str(xaAirVDstType(head(dsts))) : "");
    const ng1 = (al_truthy(one) ? mapPut(ngDef, d0, ins) : ngDef);
    const keepAcc = (al_truthy(chg) ? cons(ins, acc) : (al_truthy(subChg) ? cons(ins, xaAirOptGvnPrefix(insts, 0n, i, null)) : null));
    if ((!(al_truthy(xaAirOptLDpNoncallNogcP(op, attrs))))) {
      return xaAirR2tInsts(insts, al_wrap((i + 1n)), n, blocks, nb, curB, blkidx, predsM, defM, new Map(), valtbl, bndM, new Map(), new Map(), new Map(), new Map(), subst, tmp, keepAcc, (al_truthy(chg) ? chg : subChg));
    } else if ((al_truthy(one) &&
      al_equal(op, "l.sar") &&
      al_equal(dty, "i64") &&
      (facts === null) &&
      (attrs === null))) {
      const sr = xaAirR2tTrySar3Add(d0, dsts, xaAirInstSrc(ins), args, blocks, nb, curB, i, blkidx, predsM, defM, ngDef, valtbl, bndM, sar3Av, addkM, tmp);
      if ((!(sr === null))) {
        const pfx = (al_truthy(chg) ? acc : xaAirOptGvnPrefix(insts, 0n, i, null));
        return xaAirR2tInsts(insts, al_wrap((i + 1n)), n, blocks, nb, curB, blkidx, predsM, defM, ngDef, valtbl, bndM, nth(2n, sr), nth(3n, sr), andM, trM, subst, nth(1n, sr), xaAppendFast(nth(0n, sr), pfx), true);
      } else {
        const s1 = (
          ((xaListLen(args) === 2n) &&
            al_eq(xaAirVOpTag(nth(0n, args)), sym("var")) &&
            al_equal(nth(1n, args), [sym("imm-i"), 3n]))
            ? mapPut(sar3Av, xaAirVOpArg1(nth(0n, args)), d0)
            : sar3Av
        );
        return xaAirR2tInsts(insts, al_wrap((i + 1n)), n, blocks, nb, curB, blkidx, predsM, defM, ng1, valtbl, bndM, s1, addkM, andM, trM, subst, tmp, keepAcc, (al_truthy(chg) ? chg : subChg));
      }
    } else if (((al_equal(op, "l.loadx") || al_equal(op, "l.storex")) && (al_len(addkM) > 0n))) {
      const mf = xaAirR2tFoldMemx(ins, op, args, addkM);
      if ((!(mf === null))) {
        return xaAirR2tInsts(insts, al_wrap((i + 1n)), n, blocks, nb, curB, blkidx, predsM, defM, ng1, valtbl, bndM, sar3Av, addkM, andM, trM, subst, tmp, cons(mf, (al_truthy(chg) ? acc : xaAirOptGvnPrefix(insts, 0n, i, null))), true);
      } else {
        return xaAirR2tInsts(insts, al_wrap((i + 1n)), n, blocks, nb, curB, blkidx, predsM, defM, ng1, valtbl, bndM, sar3Av, addkM, andM, trM, subst, tmp, keepAcc, (al_truthy(chg) ? chg : subChg));
      }
    } else if ((al_truthy(one) && al_equal(dty, "b1") && (al_len(sar3Av) > 0n))) {
      const cf = xaAirR2tTryCmpShl3(ins, op, args, ngDef, valtbl, bndM, sar3Av);
      if ((!(cf === null))) {
        return xaAirR2tInsts(insts, al_wrap((i + 1n)), n, blocks, nb, curB, blkidx, predsM, defM, ng1, valtbl, bndM, sar3Av, addkM, andM, trM, subst, tmp, cons(cf, (al_truthy(chg) ? acc : xaAirOptGvnPrefix(insts, 0n, i, null))), true);
      } else {
        return xaAirR2tInsts(insts, al_wrap((i + 1n)), n, blocks, nb, curB, blkidx, predsM, defM, ng1, valtbl, bndM, sar3Av, addkM, andM, trM, subst, tmp, keepAcc, (al_truthy(chg) ? chg : subChg));
      }
    } else if ((al_truthy(one) &&
      (al_equal(op, "l.and") ||
        al_equal(op, "l.trunc") ||
        al_equal(op, "l.sext") ||
        al_equal(op, "l.zext")))) {
      const nr = xaAirR2tTryNarrow(ins, op, args, dty, ngDef, valtbl, andM, trM);
      if ((pairp(nr) && al_eq(head(nr), sym("sub")))) {
        return xaAirR2tInsts(insts, al_wrap((i + 1n)), n, blocks, nb, curB, blkidx, predsM, defM, ngDef, valtbl, bndM, sar3Av, addkM, andM, trM, mapPut(subst, d0, [sym("var"), tail(nr)]), tmp, (al_truthy(chg) ? acc : xaAirOptGvnPrefix(insts, 0n, i, null)), true);
      } else if ((pairp(nr) && al_eq(head(nr), sym("inst")))) {
        return xaAirR2tInsts(insts, al_wrap((i + 1n)), n, blocks, nb, curB, blkidx, predsM, defM, ng1, valtbl, bndM, sar3Av, addkM, andM, trM, subst, tmp, cons(tail(nr), (al_truthy(chg) ? acc : xaAirOptGvnPrefix(insts, 0n, i, null))), true);
      } else {
        const and1 = (
          (al_equal(op, "l.and") &&
            al_equal(dty, "i64") &&
            (xaListLen(args) === 2n) &&
            al_eq(xaAirVOpTag(nth(0n, args)), sym("var")) &&
            al_eq(xaAirVOpTag(nth(1n, args)), sym("imm-i")) &&
            al_truthy(xaAirOptKbWordP(xaAirVOpArg1(nth(1n, args)))))
            ? mapPut(andM, d0, cons(xaAirVOpArg1(nth(0n, args)), xaAirVOpArg1(nth(1n, args))))
            : andM
        );
        const tr1 = (
          (al_equal(op, "l.trunc") &&
            (xaListLen(args) === 2n) &&
            al_eq(xaAirVOpTag(nth(1n, args)), sym("var")) &&
            al_equal(al_str(xaAirVOpType(nth(1n, args), valtbl)), "i64") &&
            (xaAirOptKbWidth(dty) > 0n))
            ? mapPut(trM, d0, cons(xaAirOptKbWidth(dty), xaAirVOpArg1(nth(1n, args))))
            : trM
        );
        return xaAirR2tInsts(insts, al_wrap((i + 1n)), n, blocks, nb, curB, blkidx, predsM, defM, ng1, valtbl, bndM, sar3Av, addkM, and1, tr1, subst, tmp, keepAcc, (al_truthy(chg) ? chg : subChg));
      }
    } else {
      const ak1 = (
        (al_truthy(one) &&
          al_equal(dty, "i64") &&
          (facts === null) &&
          (attrs === null) &&
          (al_equal(op, "l.add") || al_equal(op, "l.sub")) &&
          (xaListLen(args) === 2n))
          ? (() => {
            const a0 = nth(0n, args);
            const a1 = nth(1n, args);
            if ((al_eq(xaAirVOpTag(a0), sym("var")) &&
              al_eq(xaAirVOpTag(a1), sym("imm-i")) &&
              al_truthy(xaAirS3FixnumP(xaAirVOpArg1(a1))))) {
              return mapPut(addkM, d0, cons(xaAirVOpArg1(a0), (al_equal(op, "l.sub") ? (0n - xaAirVOpArg1(a1)) : xaAirVOpArg1(a1))));
            } else if ((al_equal(op, "l.add") &&
              al_eq(xaAirVOpTag(a1), sym("var")) &&
              al_eq(xaAirVOpTag(a0), sym("imm-i")) &&
              al_truthy(xaAirS3FixnumP(xaAirVOpArg1(a0))))) {
              return mapPut(addkM, d0, cons(xaAirVOpArg1(a1), xaAirVOpArg1(a0)));
            } else {
              return addkM;
            }
          })()
          : addkM
      );
      return xaAirR2tInsts(insts, al_wrap((i + 1n)), n, blocks, nb, curB, blkidx, predsM, defM, ng1, valtbl, bndM, sar3Av, ak1, andM, trM, subst, tmp, keepAcc, (al_truthy(chg) ? chg : subChg));
    }
  }
}

/** Propagates `l.ult x pvec_len` bounds along a single-predecessor `br` true edge into `bnd-m`. */
// local
function xaAirR2tEdgeBnd(pblk: unknown, bnm: unknown, defM: unknown, plenM: unknown, bndM: unknown): unknown {
  const tm = xaAirBlkTerm(pblk);
  if ((!((!(tm === null)) &&
    al_equal(al_str(xaAirTermOp(tm)), "br") &&
    (xaListLen(xaAirTermArgs(tm)) >= 3n) &&
    al_eq(xaAirVOpTag(nth(0n, xaAirTermArgs(tm))), sym("var")) &&
    al_eq(xaAirVOpTag(nth(1n, xaAirTermArgs(tm))), sym("blk-ref")) &&
    al_equal(al_str(xaAirVOpArg1(nth(1n, xaAirTermArgs(tm)))), bnm) &&
    (!(al_equal(al_str(xaAirVOpArg1(nth(2n, xaAirTermArgs(tm)))), bnm)))))) {
    return bndM;
  } else {
    const ci = (defM.get(xaAirVOpArg1(nth(0n, xaAirTermArgs(tm)))) ?? null);
    if (((!(ci === null)) &&
      al_equal(xaAirOptLicmOpstr(xaAirInstOp(ci)), "l.ult") &&
      (xaListLen(xaAirInstArgs(ci)) === 2n) &&
      al_eq(xaAirVOpTag(nth(0n, xaAirInstArgs(ci))), sym("var")) &&
      al_eq(xaAirVOpTag(nth(1n, xaAirInstArgs(ci))), sym("var")) &&
      plenM.has(xaAirVOpArg1(nth(1n, xaAirInstArgs(ci)))))) {
      return mapPut(bndM, xaAirVOpArg1(nth(0n, xaAirInstArgs(ci))), true);
    } else {
      return bndM;
    }
  }
}

/** RPO walk for `xa-air-opt-r2-tvec-clean-fn` inheriting GC-free state only across single-pred non-loop non-cold edges. */
// local
function xaAirR2tRpo(rpo: unknown, blocks: readonly unknown[], blkidx: unknown, predsM: unknown, instTgts: unknown, defM: unknown, plenM: unknown, valtbl: unknown, exM: unknown, subst: unknown, tmp: bigint, edits: unknown, chg: unknown): unknown {
  if ((rpo === null)) {
    return [edits, subst, chg];
  } else {
    const b = head(rpo);
    const blk = al_vec_ref(blocks, b);
    const bat = xaAirBlkAttrs(blk);
    const bnm = al_str(xaAirBlkName(blk));
    const coldP = al_or(xaAirVHasAttrP(bat, "cold"), () => xaAirVHasAttrP(bat, "pwf-cold"));
    const ps = (predsM.get(b) ?? null);
    const sp = (
      ((b > 0n) &&
        (!al_truthy(coldP)) &&
        (!(al_truthy(xaAirVHasAttrP(bat, "handler")))) &&
        (!(al_truthy(xaAirVHasAttrP(bat, "loop-header")))) &&
        (!instTgts.has(bnm)) &&
        pairp(ps) &&
        (tail(ps) === null))
        ? head(ps)
        : -1n
    );
    const pst = ((sp >= 0n) ? (exM.get(sp) ?? null) : null);
    const bnd0 = (
      (pst === null)
        ? new Map()
        : xaAirR2tEdgeBnd(al_vec_ref(blocks, sp), bnm, defM, plenM, nth(0n, pst))
    );
    const ng0 = ((pst === null) ? new Map() : nth(1n, pst));
    const sar0 = ((pst === null) ? new Map() : nth(2n, pst));
    const ak0 = ((pst === null) ? new Map() : nth(3n, pst));
    const and0 = ((pst === null) ? new Map() : nth(4n, pst));
    const tr0 = ((pst === null) ? new Map() : nth(5n, pst));
    if (al_truthy(coldP)) {
      return xaAirR2tRpo(tail(rpo), blocks, blkidx, predsM, instTgts, defM, plenM, valtbl, exM, subst, tmp, edits, chg);
    } else {
      const iv = xaAirBlkInsts(blk);
      const r = xaAirR2tInsts(iv, 0n, al_len(iv), blocks, al_len(blocks), b, blkidx, predsM, defM, ng0, valtbl, bnd0, sar0, ak0, and0, tr0, subst, tmp, null, null);
      const tm0 = xaAirBlkTerm(blk);
      const tm1 = (((tm0 === null) || (al_len(nth(6n, r)) === 0n)) ? tm0 : xaAirOptSubstTerm(tm0, nth(6n, r)));
      const bchg = al_or(nth(8n, r), () => al_bool((!(al_eq(tm1, tm0)))));
      const ed1 = (
        al_truthy(bchg)
          ? mapPut(edits, b, xaAirMkBlk(b, xaAirBlkName(blk), xaAirBlkParams(blk), nth(0n, r), tm1, bat))
          : edits
      );
      const ex1 = mapPut(exM, b, [bnd0, nth(1n, r), nth(2n, r), nth(3n, r), nth(4n, r), nth(5n, r)]);
      return xaAirR2tRpo(tail(rpo), blocks, blkidx, predsM, instTgts, defM, plenM, valtbl, ex1, nth(6n, r), nth(7n, r), ed1, (al_truthy(chg) ? chg : bchg));
    }
  }
}

/**
 * General-purpose typed-vector / counted-loop AIR-L cleanup: `(x + 8*k) >> 3` folding into `l.loadx`/`l.storex`
 * displacements, `(l.shl narrow 3)` vs `tag0` compare untagging, and redundant width-mask/ext-of-trunc elimination.
 */
export function xaAirOptR2TvecCleanFn(fn: unknown): unknown {
  if (((!al_truthy(xaAirOptLoopEnabledP(fn))) ||
    al_truthy(xaAirVHasAttrP(xaAirFnAttrs(fn), "ffi-export")))) {
    return fn;
  } else {
    const blocks = xaAirFnBlocks(fn);
    const nb = al_len(blocks);
    if ((nb === 0n)) {
      return fn;
    } else {
      const blkidx = xaAirFnBlkidx(fn);
      const valtbl = xaAirFnValtbl(fn);
      const pri = ((nb === 1n) ? [new Map(), [0n], mapPut(new Map(), 0n, 0n)] : xaAirOptBlksPri(blocks, blkidx));
      const ps = xaAirR2tPrescan(blocks, 0n, nb, valtbl, new Map(), new Map());
      const instTgts = xaAirDbpInstTgtsBlks(blocks, 0n, nb, new Map());
      const r = xaAirR2tRpo(nth(1n, pri), blocks, blkidx, nth(0n, pri), instTgts, head(ps), tail(ps), valtbl, new Map(), new Map(), 0n, new Map(), null);
      if ((!(al_truthy(nth(2n, r))))) {
        return fn;
      } else {
        const sm = nth(1n, r);
        if (((al_len(sm) > 0n) && (!(al_truthy(xaAirR2uFactsCleanP(fn, blocks, sm)))))) {
          return fn;
        } else {
          const b0 = xaAirOptHMergeBlks(blocks, 0n, nb, nth(0n, r), null);
          const b1 = ((al_len(sm) === 0n) ? b0 : xaAirOptApplySubstBlks(b0, 0n, nb, sm, null));
          return xaAirOptDceFn(xaAirOptRebuildFnBi(fn, b1, blkidx));
        }
      }
    }
  }
}

/** Build a valid verified AIR-L 2-load window fixture whose `b3` has a backedge from `b4` (`lh-attr` toggles `loop-header`). */
// local
function xaAirOptR2StL2Src(lhAttr: string): unknown {
  return ("(air-module r2_l2_back\n" + "  (func l2_back ((m val ((kind u8-vec))) (x i64) (lim i64)) -> (i64) (attrs (effects read trap div noreturn) loop-opt)\n" + "    (block entry ((m val ((kind u8-vec))) (x i64) (lim i64))\n" + "      (= (ln i64) (l.load (type i64) m (i 3)))\n" + "      (= (c1 b1) (l.ult x ln)) (br c1 (b2 x) (trapb)))\n" + "    (block b2 ((p1 i64))\n" + "      (= (ld1 i8) (l.loadx (type i8) m p1 (i 1) (i 11)))\n" + "      (= (ex1 i64) (l.zext (type i64) ld1))\n" + "      (= (x2 i64) (l.add x (i 1))) (= (c2 b1) (l.ult x2 ln)) (br c2 (b3 x2) (trapb)))\n" + "    (block b3 ((p2 i64)) " + lhAttr + "\n" + "      (= (ld2 i8) (l.loadx (type i8) m p2 (i 1) (i 11)))\n" + "      (= (ex2 i64) (l.zext (type i64) ld2))\n" + "      (= (sum i64) (l.add ex1 ex2)) (= (done b1) (l.ge sum lim)) (br done (exit sum) (b4)))\n" + "    (block b4 () (= (nx i64) (l.and ex2 (i 7))) (jump (b3 nx)))\n" + "    (block exit ((res i64)) (ret res))\n" + "    (block trapb () (attrs cold) (trap (sym bounds)))))\n");
}

/** Check that `xa-air-opt-r1-load2-win-fn` rejects a `b3` with a backedge and keeps `xa-air-verify-mod` clean. */
// local
function xaAirOptR2StL2OkP(lhAttr: string): unknown {
  const p = xaAirParseStr(xaAirOptR2StL2Src(lhAttr));
  const m0 = (al_truthy(xaAirErrP(p)) ? null : tail(p));
  const v0 = ((m0 === null) ? null : xaAirVerifyMod(m0));
  const f0 = ((m0 === null) ? null : head(xaAirModFuncs(m0)));
  const f1 = ((f0 === null) ? null : xaAirOptR1Load2WinFn(f0));
  const v1 = ((f1 === null) ? null : xaAirVerifyMod(xaAirMkMod("r2_l2_back", null, [f1], null)));
  return (
    al_bool((!(v0 === null))) &&
    (
      al_bool((!(head(v0) === null))) &&
      (
        al_bool((!(v1 === null))) &&
        (
          al_bool((!(head(v1) === null))) &&
          al_bool((al_len(xaAirFnBlocks(f1)) === al_len(xaAirFnBlocks(f0))))
        )
      )
    )
  );
}

/** Check that `xa-air-opt-r3-sink-dom-fn` preserves leading `h.refine` pinned-op prefix when sinking into a block. */
// local
function xaAirOptR2StR3sdOkP(): unknown {
  const s = ("(air-module r2_r3sd_pin\n" + "  (func sink_pin ((v val) (x i64) (c b1)) -> (i64) (attrs (effects read) loop-opt)\n" + "    (block entry ((v val) (x i64) (c b1))\n" + "      (= (k i64) (l.add x (i 7))) (br c (hot) (cold)))\n" + "    (block hot ()\n" + "      (= (vr val) (h.refine v (fact (kind vec))))\n" + "      (= (ln i64) (l.load (type i64) vr (i 3)))\n" + "      (= (res i64) (l.add ln k)) (ret res))\n" + "    (block cold () (ret (i 0)))))\n");
  const p = xaAirParseStr(s);
  const m0 = (al_truthy(xaAirErrP(p)) ? null : tail(p));
  const v0 = ((m0 === null) ? null : xaAirVerifyMod(m0));
  const f0 = ((m0 === null) ? null : head(xaAirModFuncs(m0)));
  const f1 = ((f0 === null) ? null : xaAirOptR3SinkDomFn(f0));
  const v1 = ((f1 === null) ? null : xaAirVerifyMod(xaAirMkMod("r2_r3sd_pin", null, [f1], null)));
  return (
    al_bool((!(v0 === null))) &&
    (
      al_bool((!(head(v0) === null))) &&
      (al_bool((!(v1 === null))) && al_bool((!(head(v1) === null))))
    )
  );
}

/**
 * Soundness regressions: (1) SROA `l.shr` by 60/61/63 on non-negative fixnums folds to 0 without 61-bit wrap or div-by-zero,
 * (2) R1-H `load2-win` rejects loop-header/backedge `B3` blocks so `B2` dominance of `nb3` stays intact, and
 * (3) R3-W1B `sink-dom` inserts sunk defs after leading `h.refine` pinned ops instead of breaking the pinned prefix.
 */
export function xaAirOptR2Selftest(): unknown {
  const sroaUOk = (
    al_bool((xaAirSroaPow2(59n, 1n) === 576460752303423488n)) &&
    (
      al_bool((xaAirSroaPow2(60n, 1n) === 1152921504606846976n)) &&
      (
        al_bool((xaAirSroaPow2(61n, 1n) === 2305843009213693952n)) &&
        (
          al_equal(xaAirSroaFoldI64("l.shr", [[sym("imm-i"), 1152921504606846975n], [sym("imm-i"), 59n]], new Map()), 1n) &&
          (
            al_equal(xaAirSroaFoldI64("l.shr", [[sym("imm-i"), 104n], [sym("imm-i"), 60n]], new Map()), 0n) &&
            (
              al_equal(xaAirSroaFoldI64("l.shr", [[sym("imm-i"), 1152921504606846975n], [sym("imm-i"), 60n]], new Map()), 0n) &&
              (
                al_equal(xaAirSroaFoldI64("l.shr", [[sym("imm-i"), 1152921504606846975n], [sym("imm-i"), 61n]], new Map()), 0n) &&
                al_equal(xaAirSroaFoldI64("l.shr", [[sym("imm-i"), 1152921504606846975n], [sym("imm-i"), 63n]], new Map()), 0n)
              )
            )
          )
        )
      )
    )
  );
  const sSr = ("(air-module r2_sroa_shr\n" + "  (func sroa_shr61 ((x val)) -> (i64) (attrs (effects read alloc) loop-opt)\n" + "    (block entry ((x val))\n" + "      (= (v val) (h.vec.new x))\n" + "      (= (hdr i64) (l.load (type i64) v (i -5)))\n" + "      (= (q60 i64) (l.shr hdr (i 60))) (= (q61 i64) (l.shr hdr (i 61)))\n" + "      (= (c0 b1) (l.eq q60 (i 0))) (br c0 (ok) (bad)))\n" + "    (block ok () (ret q61))\n" + "    (block bad () (ret (i 99)))))\n");
  const pSr = xaAirParseStr(sSr);
  const mSr = (al_truthy(xaAirErrP(pSr)) ? null : tail(pSr));
  const fSr = ((mSr === null) ? null : xaAirOptSroaFn(head(xaAirModFuncs(mSr))));
  const vSr = ((fSr === null) ? null : xaAirVerifyMod(xaAirMkMod("r2_sroa_shr", null, [fSr], null)));
  const sroaOk = (al_truthy(sroaUOk) ? (al_bool((!(vSr === null))) && al_bool((!(head(vSr) === null)))) : null);
  const l2LhOk = xaAirOptR2StL2OkP("(attrs loop-header)");
  const l2BeOk = xaAirOptR2StL2OkP("");
  const sdPinOk = xaAirOptR2StR3sdOkP();
  return xaAirOptLicmStFails(
    [
      xaAirOptLicmStCheck(sroaOk, "sroa-shr60-shr61-no-wrap-div0"),
      xaAirOptLicmStCheck(l2LhOk, "r1-l2-reject-loop-header-b3"),
      xaAirOptLicmStCheck(l2BeOk, "r1-l2-reject-unmarked-backedge-b3"),
      xaAirOptLicmStCheck(sdPinOk, "r3-sink-dom-after-pinned-refine")
    ],
    null
  );
}

/** Self-test guards for R2 typed-vec trunc width check and R3 dom-NCA sinking past pinned `h.refine` prefixes. */
export function xaAirOptR2StGuardsP(): unknown {
  const s1 = "(air-module r2_trm (func f ((x i8)) -> (i64) (attrs loop-opt) (block entry ((x i8)) (= (a i32) (l.zext (type i32) x)) (= (b i8) (l.trunc (type i8) a)) (= (c i64) (l.zext (type i64) b)) (ret c))))";
  const p1 = xaAirParseStr(s1);
  const f1 = (al_truthy(xaAirErrP(p1)) ? null : xaAirOptR2TvecCleanFn(head(xaAirModFuncs(tail(p1)))));
  const v1 = ((f1 === null) ? null : xaAirVerifyMod(xaAirMkMod("r2_trm", null, [f1], null)));
  const s2 = ("(air-module r3_ref (func f ((c b1) (p val) (k i64)) -> (i64) (attrs loop-opt) " + "(block entry ((c b1) (p val) (k i64)) (= (s i64) (l.select c (i 8) (i 0))) (= (g b1) (l.eq k (i 0))) (br g t_blk f_blk)) " + "(block t_blk () (= (pr val) (h.refine p (fact fix))) (= (pb i64) (l.val.bits pr)) (= (r i64) (l.add pb s)) (ret r)) " + "(block f_blk () (ret (i 0)))))");
  const p2 = xaAirParseStr(s2);
  const f2 = (al_truthy(xaAirErrP(p2)) ? null : xaAirOptR3SinkDomFn(head(xaAirModFuncs(tail(p2)))));
  const v2 = ((f2 === null) ? null : xaAirVerifyMod(xaAirMkMod("r3_ref", null, [f2], null)));
  return (
    al_bool((!(v1 === null))) &&
    (
      al_bool((!(head(v1) === null))) &&
      (al_bool((!(v2 === null))) && al_bool((!(head(v2) === null))))
    )
  );
}

/** If `av` is defined by `(l.fix.word (var w))` in a block dominating `b`, return `w`, else nil. */
export function xaAirUiv2FixwordSrc(av: unknown, b: bigint, valtbl: unknown, blocks: unknown, idom: unknown): unknown {
  const st = xaAirOptLicmSite(av, valtbl, blocks);
  if (((st === null) || (nth(1n, st) === null) || (!(al_truthy(xaAirVDomP(nth(0n, st), b, idom)))))) {
    return null;
  } else {
    const ins = nth(1n, st);
    const as = xaAirInstArgs(ins);
    if ((al_equal(xaAirOptLicmOpstr(xaAirInstOp(ins)), "l.fix.word") &&
      pairp(as) &&
      (tail(as) === null) &&
      al_eq(xaAirVOpTag(head(as)), sym("var")))) {
      return xaAirVOpArg1(head(as));
    } else {
      return null;
    }
  }
}

/** Find an existing `(= (dn i64) (l.sar (var bn) (i 3)))` in instruction vector `iv[i..n)`, else nil. */
export function xaAirUiv2FindSar3(iv: readonly unknown[], i: bigint, n: bigint, bn: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else {
    const ins = al_vec_ref(iv, i);
    const as = xaAirInstArgs(ins);
    const ds = xaAirInstDsts(ins);
    if ((al_equal(xaAirOptLicmOpstr(xaAirInstOp(ins)), "l.sar") &&
      pairp(ds) &&
      pairp(as) &&
      pairp(tail(as)) &&
      al_eq(xaAirVOpTag(head(as)), sym("var")) &&
      al_equal(xaAirVOpArg1(head(as)), bn) &&
      al_eq(xaAirVOpTag(head(tail(as))), sym("imm-i")) &&
      al_equal(xaAirVOpArg1(head(tail(as))), 3n))) {
      return xaAirVDstName(head(ds));
    } else {
      return xaAirUiv2FindSar3(iv, al_wrap((i + 1n)), n, bn);
    }
  }
}

