// [Alien pure view (ts) | 55 fns, 0 structs | 0 effectful]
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

export function xaAirOptR2SchedSelFn(fn: unknown): unknown {
  if (((!al_truthy(xaAirOptLoopEnabledP(fn))) ||
    al_truthy(xaAirVHasAttrP(xaAirFnAttrs(fn), "ffi-export")))) {
    return fn;
  } else {
    const blocks = xaAirFnBlocks(fn);
    const nb = al_len(blocks);
    const r = xaAirR2ssBlks(blocks, 0n, nb, new Map(), null, null);
    if ((!(al_truthy(nth(2n, r))))) {
      return fn;
    } else {
      const blks1 = nth(0n, r);
      const sm = nth(1n, r);
      if (((al_len(sm) > 0n) && (!(al_truthy(xaAirR2uFactsCleanP(fn, blocks, sm)))))) {
        return fn;
      } else {
        const blks2 = ((al_len(sm) === 0n) ? blks1 : xaAirOptApplySubstBlks(blks1, 0n, nb, sm, null));
        return xaAirOptRebuildFn(fn, blks2);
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

