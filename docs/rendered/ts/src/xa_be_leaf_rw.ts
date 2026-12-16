// [Alien pure view (ts) | 220 fns, 0 structs | 0 effectful]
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
function al_len(v: any): any { // len: nil -> 0n, strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  if (v === null) return 0n;
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** Block record of the replay state: `(name params insts term attrs)` with insts a list. */
export function xaBeLeafRbMk(name: unknown, params: unknown, insts: unknown, term: unknown, attrs: unknown): unknown {
  return [name, params, insts, term, attrs];
}

export function xaBeLeafRbName(b: unknown): unknown {
  return nth(0n, b);
}

export function xaBeLeafRbParams(b: unknown): unknown {
  return nth(1n, b);
}

export function xaBeLeafRbInsts(b: unknown): unknown {
  return nth(2n, b);
}

export function xaBeLeafRbTerm(b: unknown): unknown {
  return nth(3n, b);
}

export function xaBeLeafRbAttrs(b: unknown): unknown {
  return nth(3n, tail(b));
}

/** Convert an instruction vector or list to a list. */
export function xaBeLeafRwInstsList(insts: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return reverse(acc);
  } else {
    return xaBeLeafRwInstsList(insts, al_wrap((i + 1n)), n, cons(xaAirVInstAt(insts, i), acc));
  }
}

/** Collect the blocks of AIR function blocks into `(order . blkmap)`. */
export function xaBeLeafRwBlksOf(blks: unknown, b: unknown, nb: unknown, order: unknown, m: unknown): unknown {
  if ((b >= nb)) {
    return cons(reverse(order), m);
  } else {
    const blk = xaAirVBlkAt(blks, b);
    const nm = xaAirBlkName(blk);
    const is = xaAirBlkInsts(blk);
    return xaBeLeafRwBlksOf(blks, al_wrap((b + 1n)), nb, cons(nm, order), mapPut(m, nm, xaBeLeafRbMk(nm, xaAirBlkParams(blk), xaBeLeafRwInstsList(is, 0n, xaAirVNinsts(is), null), xaAirBlkTerm(blk), xaAirBlkAttrs(blk))));
  }
}

/** Filter module read-only LUT map `ro` to only labels referenced by `h.const (imm-data ...)` in `blks`. */
export function xaBeLeafRwFnRoFilter(blks: unknown, i: unknown, k: unknown, ro: unknown, acc: unknown): unknown {
  if ((i >= xaAirVNblks(blks))) {
    return acc;
  } else {
    const is = xaAirBlkInsts(xaAirVBlkAt(blks, i));
    if ((k >= xaAirVNinsts(is))) {
      return xaBeLeafRwFnRoFilter(blks, al_wrap((i + 1n)), 0n, ro, acc);
    } else {
      const ins = xaAirVInstAt(is, k);
      const a0 = (al_equal(xaBeLeafRwOp(ins), "h.const") ? xaBeLeafRwArg(ins, 0n) : null);
      const nm = ((pairp(a0) && al_eq(head(a0), sym("imm-data"))) ? al_str(nth(1n, a0)) : null);
      return xaBeLeafRwFnRoFilter(blks, i, al_wrap((k + 1n)), ro, ((al_truthy(nm) && ro.has(nm)) ? mapPut(acc, nm, (ro.get(nm) ?? null)) : acc));
    }
  }
}

/**
 * Initial replay state `ref := fn-pre` for C parameters cps (FFI descriptors), C return type cret, and optional
 * immutable module BigInt map `bigs` (`sym -> exact-int` outside 61-bit fixnum range). Maintains exact incremental
 * indexes (`defm`, `uc`, `useb`, `pc`, `preds`) across all block mutations so def/use/pred lookups stay O(1).
 */
export function xaBeLeafRwOfFnEx(fn: unknown, cps: unknown, cret: unknown, bigs0: unknown): unknown {
  const brp = (pairp(bigs0) && al_eq(head(bigs0), sym("bigs-ro")));
  const bigs = (al_truthy(brp) ? nth(1n, bigs0) : bigs0);
  const ro0 = (al_truthy(brp) ? nth(2n, bigs0) : null);
  const crcOk = ((al_truthy(brp) && pairp(tail(tail(tail(bigs0))))) ? nth(3n, bigs0) : null);
  const f64s0 = (
    (al_truthy(brp) && pairp(tail(tail(tail(bigs0)))) && pairp(tail(tail(tail(tail(bigs0))))))
      ? nth(4n, bigs0)
      : null
  );
  const blks = xaAirFnBlocks(fn);
  const ro = ((mapp(ro0) && (al_len(ro0) > 0n)) ? xaBeLeafRwFnRoFilter(blks, 0n, 0n, ro0, new Map()) : null);
  const ro1 = ((mapp(ro) && (al_len(ro) > 0n)) ? ro : null);
  const f64s = (
    (mapp(f64s0) && (al_len(f64s0) > 0n))
      ? xaBeLeafRwFnRoFilter(blks, 0n, 0n, f64s0, new Map())
      : null
  );
  const f64s1 = ((mapp(f64s) && (al_len(f64s) > 0n)) ? f64s : null);
  const ob = xaBeLeafRwBlksOf(blks, 0n, xaAirVNblks(blks), null, new Map());
  const r0 = xaBeLeafIvPuts(
    new Map(),
    [
      "name",
      xaAirFnName(fn),
      "params",
      xaAirFnParams(fn),
      "rets",
      xaAirFnRets(fn),
      "eff",
      xaAirFnEffects(fn),
      "caps",
      xaAirFnCaps(fn),
      "attrs",
      xaAirFnAttrs(fn),
      "order",
      head(ob),
      "blk",
      tail(ob),
      "tags",
      xaBeLeafRwInitTags(xaAirFnParams(fn), cps, new Map()),
      "rp",
      new Map(),
      "nz",
      new Map(),
      "bigs",
      (mapp(bigs) ? bigs : new Map()),
      "ro",
      ro1,
      "f64s",
      f64s1,
      "crc-ok",
      crcOk,
      "has-alloca",
      null,
      "ro-err-blks",
      new Map(),
      "defm",
      new Map(),
      "uc",
      new Map(),
      "useb",
      new Map(),
      "pc",
      new Map(),
      "preds",
      new Map(),
      "tch",
      null,
      "tch-stale",
      null,
      "log",
      null,
      "an",
      null,
      "r6-an",
      null,
      "r6-tch",
      null,
      "dirty",
      true,
      "cps",
      cps,
      "cret",
      cret,
      "round",
      0n,
      "fresh",
      0n
    ]
  );
  return xaBeLeafRwIdxInit(r0, head(ob));
}

/** Populate incremental def/use/pred indexes across initial block list ns in O(N). */
export function xaBeLeafRwIdxInit(ref: unknown, ns: unknown): unknown {
  if ((ns === null)) {
    return ref;
  } else {
    return xaBeLeafRwIdxInit(xaBeLeafRwIdxBlkDelta(ref, xaBeLeafRwBlk(ref, head(ns)), 1n), tail(ns));
  }
}

/** Incremental index helpers: update `uc`/`useb` for one var use, operand lists, instructions, `defm`, and `pc`/`preds`. */
export function xaBeLeafRwIdxUop(st: unknown, bn: unknown, nm: unknown, d: unknown): unknown {
  const uc = head(st);
  const ub = tail(st);
  const c = al_wrap(((uc.has(nm) ? (uc.get(nm) ?? null) : 0n) + d));
  const uc1 = ((c > 0n) ? mapPut(uc, nm, c) : mapDel(uc, nm));
  const bm = (ub.has(nm) ? (ub.get(nm) ?? null) : new Map());
  const bc = al_wrap(((bm.has(bn) ? (bm.get(bn) ?? null) : 0n) + d));
  const bm1 = ((bc > 0n) ? mapPut(bm, bn, bc) : mapDel(bm, bn));
  const ub1 = ((al_len(bm1) > 0n) ? mapPut(ub, nm, bm1) : mapDel(ub, nm));
  return cons(uc1, ub1);
}

export function xaBeLeafRwIdxOps(st: unknown, bn: unknown, os: unknown, d: unknown): unknown {
  if ((os === null)) {
    return st;
  } else if ((!pairp(head(os)))) {
    return xaBeLeafRwIdxOps(st, bn, tail(os), d);
  } else if ((al_eq(head(head(os)), sym("var")) && stringp(nth(1n, head(os))))) {
    return xaBeLeafRwIdxOps(xaBeLeafRwIdxUop(st, bn, nth(1n, head(os)), d), bn, tail(os), d);
  } else if (al_eq(head(head(os)), sym("blk-ref"))) {
    return xaBeLeafRwIdxOps(st, bn, xaAppendFast(nth(2n, head(os)), tail(os)), d);
  } else if (al_eq(head(head(os)), sym("sw-arm"))) {
    return xaBeLeafRwIdxOps(st, bn, xaAppendFast(tail(tail(head(os))), tail(os)), d);
  } else {
    return xaBeLeafRwIdxOps(st, bn, tail(os), d);
  }
}

export function xaBeLeafRwIdxInstsU(st: unknown, bn: unknown, is: unknown, d: unknown): unknown {
  if ((is === null)) {
    return st;
  } else {
    return xaBeLeafRwIdxInstsU(xaBeLeafRwIdxOps(st, bn, xaAirInstArgs(head(is)), d), bn, tail(is), d);
  }
}

export function xaBeLeafRwIdxDefsPs(dm: unknown, bn: unknown, ps: unknown, addP: unknown): unknown {
  if ((ps === null)) {
    return dm;
  } else {
    const nm = head(head(ps));
    return xaBeLeafRwIdxDefsPs((al_truthy(addP) ? mapPut(dm, nm, cons(bn, sym("param"))) : mapDel(dm, nm)), bn, tail(ps), addP);
  }
}

export function xaBeLeafRwIdxDefsDs(dm: unknown, bn: unknown, ins: unknown, ds: unknown, addP: unknown): unknown {
  if ((ds === null)) {
    return dm;
  } else {
    const nm = xaAirVDstName(head(ds));
    return xaBeLeafRwIdxDefsDs((al_truthy(addP) ? mapPut(dm, nm, cons(bn, ins)) : mapDel(dm, nm)), bn, ins, tail(ds), addP);
  }
}

export function xaBeLeafRwIdxDefsIs(dm: unknown, bn: unknown, is: unknown, addP: unknown): unknown {
  if ((is === null)) {
    return dm;
  } else {
    return xaBeLeafRwIdxDefsIs(xaBeLeafRwIdxDefsDs(dm, bn, head(is), xaAirInstDsts(head(is)), addP), bn, tail(is), addP);
  }
}

export function xaBeLeafRwIdxEdges(st: unknown, bn: unknown, rs: unknown, d: unknown): unknown {
  if ((rs === null)) {
    return st;
  } else {
    const pc = head(st);
    const pr = tail(st);
    const tgt = nth(1n, head(rs));
    const c = al_wrap(((pc.has(tgt) ? (pc.get(tgt) ?? null) : 0n) + d));
    const pc1 = ((c > 0n) ? mapPut(pc, tgt, c) : mapDel(pc, tgt));
    const pm = (pr.has(tgt) ? (pr.get(tgt) ?? null) : new Map());
    const ec = al_wrap(((pm.has(bn) ? (pm.get(bn) ?? null) : 0n) + d));
    const pm1 = ((ec > 0n) ? mapPut(pm, bn, ec) : mapDel(pm, bn));
    const pr1 = ((al_len(pm1) > 0n) ? mapPut(pr, tgt, pm1) : mapDel(pr, tgt));
    return xaBeLeafRwIdxEdges(cons(pc1, pr1), bn, tail(rs), d);
  }
}

export function xaBeLeafRwIdxBlkDelta(ref: unknown, b: unknown, d: unknown): unknown {
  const bn = xaBeLeafRbName(b);
  const addP = al_bool((d > 0n));
  const dm1 = xaBeLeafRwIdxDefsIs(xaBeLeafRwIdxDefsPs((ref.get("defm") ?? null), bn, xaBeLeafRbParams(b), addP), bn, xaBeLeafRbInsts(b), addP);
  const u0 = cons((ref.get("uc") ?? null), (ref.get("useb") ?? null));
  const u1 = xaBeLeafRwIdxOps(xaBeLeafRwIdxInstsU(u0, bn, xaBeLeafRbInsts(b), d), bn, xaAirTermArgs(xaBeLeafRbTerm(b)), d);
  const e1 = xaBeLeafRwIdxEdges(cons((ref.get("pc") ?? null), (ref.get("preds") ?? null)), bn, xaBeLeafIvTermRefs(xaBeLeafRbTerm(b)), d);
  return xaBeLeafIvPuts(
    ref,
    ["defm", dm1, "uc", head(u1), "useb", tail(u1), "pc", head(e1), "preds", tail(e1)]
  );
}

/**
 * Initial representation tag of every parameter from its C type (Section 3.4); `raw-u64-mod`, `raw-bool`, and
 * `raw-f64` are only reached through an R11 transaction, so `u64`/`i64`/`int` start tagged and bool/f64 untagged.
 */
export function xaBeLeafRwInitTags(fps: unknown, cps: unknown, m: unknown): unknown {
  if (((fps === null) || (cps === null))) {
    return m;
  } else {
    const fty = xaBeX64ParamFty(head(cps));
    return xaBeLeafRwInitTags(tail(fps), tail(cps), mapPut(m, xaAirVParamName(head(fps)), ((al_equal(fty, "i64") || al_equal(fty, "int")) ? "tagged-61-signed" : (al_equal(fty, "u64") ? "tagged-60-unsigned" : (al_equal(fty, "c-ptr") ? "tagged-56-ptr" : (al_equal(fty, "i32") ? "raw-i32" : (al_equal(fty, "u32") ? "raw-u32" : (al_equal(fty, "bool") ? "val-bool-pending" : (al_equal(fty, "f64") ? "f64-pending" : "unsupported")))))))));
  }
}

/** Rebuild an AIR-L function from replay state ref (blocks numbered by position). */
export function xaBeLeafRwToFn(ref: unknown): unknown {
  const bl = xaBeLeafRwMkBlks(ref, (ref.get("order") ?? null), 0n, null);
  const bv = xaAirListToVec(bl);
  const f0 = xaAirMkFn(
    (ref.get("name") ?? null),
    (ref.get("params") ?? null),
    (ref.get("rets") ?? null),
    (ref.get("eff") ?? null),
    (ref.get("caps") ?? null),
    bv,
    null,
    null,
    null,
    (ref.get("attrs") ?? null)
  );
  return xaAirOptRebuildFn(f0, bv);
}

export function xaBeLeafRwMkBlks(ref: unknown, names: unknown, i: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return reverse(acc);
  } else {
    const b = xaBeLeafRwBlk(ref, head(names));
    return xaBeLeafRwMkBlks(ref, tail(names), al_wrap((i + 1n)), cons(
      xaAirMkBlk(
        i,
        xaBeLeafRbName(b),
        xaBeLeafRbParams(b),
        xaAirListToVec(xaBeLeafRbInsts(b)),
        xaBeLeafRbTerm(b),
        xaBeLeafRbAttrs(b)
      ),
      acc
    ));
  }
}

/** Block record of name nm, or nil. */
export function xaBeLeafRwBlk(ref: unknown, nm: unknown): unknown {
  const m = (ref.get("blk") ?? null);
  if (m.has(nm)) {
    return (m.get(nm) ?? null);
  } else {
    return null;
  }
}

/** Replace (or add) block record b, incrementally updating `defm`/`uc`/`useb`/`pc`/`preds` on changed parts only. */
export function xaBeLeafRwPutBlk(ref: unknown, b: unknown): unknown {
  const bn = xaBeLeafRbName(b);
  const old = xaBeLeafRwBlk(ref, bn);
  if ((old === null)) {
    return mapPut(xaBeLeafRwIdxBlkDelta(ref, b, 1n), "blk", mapPut((ref.get("blk") ?? null), bn, b));
  } else {
    const pChg = al_bool((!(al_eq(xaBeLeafRbParams(old), xaBeLeafRbParams(b)))));
    const iChg = al_bool((!(al_eq(xaBeLeafRbInsts(old), xaBeLeafRbInsts(b)))));
    const tChg = al_bool((!(al_eq(xaBeLeafRbTerm(old), xaBeLeafRbTerm(b)))));
    const dm0 = (ref.get("defm") ?? null);
    const dm1 = (al_truthy(pChg) ? xaBeLeafRwIdxDefsPs(dm0, bn, xaBeLeafRbParams(old), null) : dm0);
    const dm2 = (al_truthy(iChg) ? xaBeLeafRwIdxDefsIs(dm1, bn, xaBeLeafRbInsts(old), null) : dm1);
    const dm3 = (al_truthy(pChg) ? xaBeLeafRwIdxDefsPs(dm2, bn, xaBeLeafRbParams(b), true) : dm2);
    const dm4 = (al_truthy(iChg) ? xaBeLeafRwIdxDefsIs(dm3, bn, xaBeLeafRbInsts(b), true) : dm3);
    const u0 = cons((ref.get("uc") ?? null), (ref.get("useb") ?? null));
    const u1 = (
      al_truthy(iChg)
        ? xaBeLeafRwIdxInstsU(xaBeLeafRwIdxInstsU(u0, bn, xaBeLeafRbInsts(old), -1n), bn, xaBeLeafRbInsts(b), 1n)
        : u0
    );
    const u2 = (
      al_truthy(tChg)
        ? xaBeLeafRwIdxOps(xaBeLeafRwIdxOps(u1, bn, xaAirTermArgs(xaBeLeafRbTerm(old)), -1n), bn, xaAirTermArgs(xaBeLeafRbTerm(b)), 1n)
        : u1
    );
    const e0 = cons((ref.get("pc") ?? null), (ref.get("preds") ?? null));
    const e1 = (
      al_truthy(tChg)
        ? xaBeLeafRwIdxEdges(xaBeLeafRwIdxEdges(e0, bn, xaBeLeafIvTermRefs(xaBeLeafRbTerm(old)), -1n), bn, xaBeLeafIvTermRefs(xaBeLeafRbTerm(b)), 1n)
        : e0
    );
    return xaBeLeafIvPuts(
      ref,
      [
        "blk",
        mapPut((ref.get("blk") ?? null), bn, b),
        "defm",
        dm4,
        "uc",
        head(u2),
        "useb",
        tail(u2),
        "pc",
        head(e1),
        "preds",
        tail(e1)
      ]
    );
  }
}

/** Remove block record named bn and subtract its defs/uses/edges from incremental indexes (also pruning `ro-err-blks`). */
export function xaBeLeafRwDelBlk(ref: unknown, bn: unknown): unknown {
  const old = xaBeLeafRwBlk(ref, bn);
  if ((old === null)) {
    return ref;
  } else {
    const r1 = mapPut(xaBeLeafRwIdxBlkDelta(ref, old, -1n), "blk", mapDel((ref.get("blk") ?? null), bn));
    const rb = (r1.get("ro-err-blks") ?? null);
    if ((mapp(rb) && rb.has(bn))) {
      return mapPut(r1, "ro-err-blks", mapDel(rb, bn));
    } else {
      return r1;
    }
  }
}

/** Mark ref dirty (its cached analysis and `touched` map must be recomputed before the next interval/PRE proof). */
export function xaBeLeafRwDirty(ref: unknown): unknown {
  return xaBeLeafIvPuts(
    ref,
    ["dirty", true, "an", null, "r6-an", null, "r6-tch", null, "tch", null, "tch-stale", null]
  );
}

/** Append a deletion/rewrite record to the accounting log. */
export function xaBeLeafRwLog(ref: unknown, e: unknown): unknown {
  return mapPut(ref, "log", cons(e, (ref.get("log") ?? null)));
}

/** The analysis of the current ref (recomputed when dirty), or 'fail. Seeds come from the current tags. */
export function xaBeLeafRwAn(ref: unknown): unknown {
  if (((!(al_truthy((ref.get("dirty") ?? null)))) && (!((ref.get("an") ?? null) === null)))) {
    return cons(ref, (ref.get("an") ?? null));
  } else {
    const s0 = xaBeLeafRwSeeds(ref, (ref.get("params") ?? null), new Map());
    const ro = (ref.get("ro") ?? null);
    const s1 = ((mapp(ro) && (al_len(ro) > 0n)) ? mapPut(s0, sym("xa-leaf-ro"), ro) : s0);
    const an = xaBeLeafIvAnalyze(xaBeLeafRwToFn(ref), s1);
    return cons(mapPut(mapPut(ref, "an", an), "dirty", null), an);
  }
}

/** Analysis seeds of the function parameters from their current representation tags. */
export function xaBeLeafRwSeeds(ref: unknown, ps: unknown, m: unknown): unknown {
  if ((ps === null)) {
    return m;
  } else {
    const pn = xaAirVParamName(head(ps));
    const tg = ((ref.get("tags") ?? null).get(pn) ?? null);
    return xaBeLeafRwSeeds(ref, tail(ps), mapPut(m, pn, xaBeLeafIvSeed(tg)));
  }
}

/** True when operand o is `(var nm)`. */
export function xaBeLeafRwVarP(o: unknown, nm: unknown): unknown {
  return (pairp(o) && (al_eq(head(o), sym("var")) && al_equal(nth(1n, o), nm)));
}

/** SSA name of `(var x)` operand o, else nil. */
export function xaBeLeafRwVname(o: unknown): unknown {
  if ((pairp(o) && al_eq(head(o), sym("var")) && stringp(nth(1n, o)))) {
    return nth(1n, o);
  } else {
    return null;
  }
}

/** Count reads of nm inside operand list os (block-ref and switch-arm arguments included). */
export function xaBeLeafRwCountOps(os: unknown, nm: unknown, n: unknown): unknown {
  if ((os === null)) {
    return n;
  } else if ((!pairp(head(os)))) {
    return xaBeLeafRwCountOps(tail(os), nm, n);
  } else if (al_truthy(xaBeLeafRwVarP(head(os), nm))) {
    return xaBeLeafRwCountOps(tail(os), nm, al_wrap((n + 1n)));
  } else if (al_eq(head(head(os)), sym("blk-ref"))) {
    return xaBeLeafRwCountOps(xaAppendFast(nth(2n, head(os)), tail(os)), nm, n);
  } else if (al_eq(head(head(os)), sym("sw-arm"))) {
    return xaBeLeafRwCountOps(xaAppendFast(tail(tail(head(os))), tail(os)), nm, n);
  } else {
    return xaBeLeafRwCountOps(tail(os), nm, n);
  }
}

/** Number of reads of SSA name nm anywhere in ref (O(1) via incremental `uc` index). */
export function xaBeLeafRwNuses(ref: unknown, nm: unknown): unknown {
  const uc = (ref.get("uc") ?? null);
  if (uc.has(nm)) {
    return (uc.get(nm) ?? null);
  } else {
    return 0n;
  }
}

/** Use sites of nm: list of `(blkname kind inst)` with kind 'inst or 'term, scanning only blocks in `useb[nm]`. */
export function xaBeLeafRwSites(ref: unknown, nm: unknown): unknown {
  const ub = (ref.get("useb") ?? null);
  const bm = (ub.has(nm) ? (ub.get(nm) ?? null) : null);
  if ((bm === null)) {
    return null;
  } else {
    return xaBeLeafRwSitesBlks(ref, mapKeys(bm), nm, null);
  }
}

export function xaBeLeafRwSitesBlks(ref: unknown, names: unknown, nm: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return reverse(acc);
  } else {
    const b = xaBeLeafRwBlk(ref, head(names));
    const a1 = xaBeLeafRwSitesInsts(head(names), xaBeLeafRbInsts(b), nm, acc);
    const a2 = (
      (xaBeLeafRwCountOps(xaAirTermArgs(xaBeLeafRbTerm(b)), nm, 0n) > 0n)
        ? cons([head(names), sym("term"), xaBeLeafRbTerm(b)], a1)
        : a1
    );
    return xaBeLeafRwSitesBlks(ref, tail(names), nm, a2);
  }
}

export function xaBeLeafRwSitesInsts(bn: unknown, is: unknown, nm: unknown, acc: unknown): unknown {
  if ((is === null)) {
    return acc;
  } else if ((xaBeLeafRwCountOps(xaAirInstArgs(head(is)), nm, 0n) > 0n)) {
    return xaBeLeafRwSitesInsts(bn, tail(is), nm, cons([bn, sym("inst"), head(is)], acc));
  } else {
    return xaBeLeafRwSitesInsts(bn, tail(is), nm, acc);
  }
}

/** Defining `(blkname . inst)` of SSA name nm, `(blkname . 'param)` for a block parameter, or nil (O(1) via `defm`). */
export function xaBeLeafRwDef(ref: unknown, nm: unknown): unknown {
  const dm = (ref.get("defm") ?? null);
  if ((al_truthy(nm) && dm.has(nm))) {
    return (dm.get(nm) ?? null);
  } else {
    return null;
  }
}

/** Defining instruction of nm or nil. */
export function xaBeLeafRwDinst(ref: unknown, nm: unknown): unknown {
  const d = xaBeLeafRwDef(ref, nm);
  if ((pairp(d) && (!(al_eq(tail(d), sym("param")))))) {
    return tail(d);
  } else {
    return null;
  }
}

/** Opcode string of instruction ins. */
export function xaBeLeafRwOp(ins: unknown): unknown {
  return al_str(xaAirInstOp(ins));
}

/** First destination name of ins, or nil. */
export function xaBeLeafRwD0(ins: unknown): unknown {
  const ds = xaAirInstDsts(ins);
  if (pairp(ds)) {
    return xaAirVDstName(head(ds));
  } else {
    return null;
  }
}

/** First destination type string of ins, or "". */
export function xaBeLeafRwDty(ins: unknown): unknown {
  const ds = xaAirInstDsts(ins);
  if (pairp(ds)) {
    return al_str(xaAirVParamType(head(ds)));
  } else {
    return "";
  }
}

/** Substitute operand o for every read of nm inside operand list os. */
export function xaBeLeafRwSubstOps(os: unknown, nm: unknown, o: unknown): unknown {
  return xaBeLeafRwSubstOpsAcc(os, nm, o, null);
}

export function xaBeLeafRwSubstOpsAcc(os: unknown, nm: unknown, o: unknown, acc: unknown): unknown {
  if ((os === null)) {
    return reverse(acc);
  } else if ((!pairp(head(os)))) {
    return xaBeLeafRwSubstOpsAcc(tail(os), nm, o, cons(head(os), acc));
  } else if (al_truthy(xaBeLeafRwVarP(head(os), nm))) {
    return xaBeLeafRwSubstOpsAcc(tail(os), nm, o, cons(o, acc));
  } else if (al_eq(head(head(os)), sym("blk-ref"))) {
    return xaBeLeafRwSubstOpsAcc(tail(os), nm, o, cons([sym("blk-ref"), nth(1n, head(os)), xaBeLeafRwSubstFlat(nth(2n, head(os)), nm, o, null)], acc));
  } else if (al_eq(head(head(os)), sym("sw-arm"))) {
    return xaBeLeafRwSubstOpsAcc(tail(os), nm, o, cons(
      cons(sym("sw-arm"), cons(nth(1n, head(os)), xaBeLeafRwSubstOps(tail(tail(head(os))), nm, o))),
      acc
    ));
  } else {
    return xaBeLeafRwSubstOpsAcc(tail(os), nm, o, cons(head(os), acc));
  }
}

/** Substitute o for `(var nm)` in a flat operand list (block-reference arguments). */
export function xaBeLeafRwSubstFlat(os: unknown, nm: unknown, o: unknown, acc: unknown): unknown {
  if ((os === null)) {
    return reverse(acc);
  } else if (al_truthy(xaBeLeafRwVarP(head(os), nm))) {
    return xaBeLeafRwSubstFlat(tail(os), nm, o, cons(o, acc));
  } else {
    return xaBeLeafRwSubstFlat(tail(os), nm, o, cons(head(os), acc));
  }
}

/**
 * Instruction ins with its operands rewritten by `(xa-be-leaf-rw-subst-ops args nm o)` (the identical record when
 * it does not read nm, so instruction identity survives unrelated substitutions).
 */
export function xaBeLeafRwSubstInst(ins: unknown, nm: unknown, o: unknown): unknown {
  if ((xaBeLeafRwCountOps(xaAirInstArgs(ins), nm, 0n) === 0n)) {
    return ins;
  } else {
    return xaBeLeafRwSubstInst1(ins, nm, o);
  }
}

export function xaBeLeafRwSubstInst1(ins: unknown, nm: unknown, o: unknown): unknown {
  return xaAirMkInst(
    xaAirInstDsts(ins),
    xaAirInstOp(ins),
    xaBeLeafRwSubstOps(xaAirInstArgs(ins), nm, o),
    xaAirInstFacts(ins),
    xaAirInstSrc(ins),
    xaAirInstAttrs(ins)
  );
}

/** Terminator tm with operands rewritten (identical when it does not read nm). */
export function xaBeLeafRwSubstTerm(tm: unknown, nm: unknown, o: unknown): unknown {
  if ((xaBeLeafRwCountOps(xaAirTermArgs(tm), nm, 0n) === 0n)) {
    return tm;
  } else {
    return xaBeLeafRwSubstTerm1(tm, nm, o);
  }
}

export function xaBeLeafRwSubstTerm1(tm: unknown, nm: unknown, o: unknown): unknown {
  return xaAirMkTerm(
    xaAirTermOp(tm),
    xaBeLeafRwSubstOps(xaAirTermArgs(tm), nm, o),
    xaAirTermSrc(tm),
    xaAirTermAttrs(tm)
  );
}

/** Replace every read of nm in ref by operand o, visiting only blocks in `useb[nm]`. */
export function xaBeLeafRwSubst(ref: unknown, nm: unknown, o: unknown): unknown {
  const ub = (ref.get("useb") ?? null);
  const bm = (ub.has(nm) ? (ub.get(nm) ?? null) : null);
  if ((bm === null)) {
    return ref;
  } else {
    return xaBeLeafRwSubstBlks(ref, mapKeys(bm), nm, o);
  }
}

export function xaBeLeafRwSubstBlks(ref: unknown, names: unknown, nm: unknown, o: unknown): unknown {
  if ((names === null)) {
    return ref;
  } else {
    const b = xaBeLeafRwBlk(ref, head(names));
    return xaBeLeafRwSubstBlks(xaBeLeafRwPutBlk(ref, xaBeLeafRbMk(xaBeLeafRbName(b), xaBeLeafRbParams(b), xaBeLeafRwSubstIs(xaBeLeafRbInsts(b), nm, o, null), xaBeLeafRwSubstTerm(xaBeLeafRbTerm(b), nm, o), xaBeLeafRbAttrs(b))), tail(names), nm, o);
  }
}

export function xaBeLeafRwSubstIs(is: unknown, nm: unknown, o: unknown, acc: unknown): unknown {
  if ((is === null)) {
    return reverse(acc);
  } else {
    return xaBeLeafRwSubstIs(tail(is), nm, o, cons(xaBeLeafRwSubstInst(head(is), nm, o), acc));
  }
}

/**
 * Delete the instruction defining nm (logged as `(rule blk dst op)`): O(1) index lookup/delta on `defm`/`uc`/`useb`,
 * plus O(I) instruction-list prefix scan and rebuild via `xa-be-leaf-rw-rm-inst` (up to O(I^2) for I dead defs in one block).
 */
export function xaBeLeafRwDelDef(ref: unknown, nm: unknown, rule: unknown): unknown {
  const d = xaBeLeafRwDef(ref, nm);
  if (((d === null) || al_eq(tail(d), sym("param")))) {
    return ref;
  } else {
    const bn = head(d);
    const ins = tail(d);
    const b = xaBeLeafRwBlk(ref, bn);
    const nb = xaBeLeafRbMk(bn, xaBeLeafRbParams(b), xaBeLeafRwRmInst(xaBeLeafRbInsts(b), ins, null), xaBeLeafRbTerm(b), xaBeLeafRbAttrs(b));
    const dm1 = xaBeLeafRwIdxDefsDs((ref.get("defm") ?? null), bn, ins, xaAirInstDsts(ins), null);
    const u1 = xaBeLeafRwIdxOps(cons((ref.get("uc") ?? null), (ref.get("useb") ?? null)), bn, xaAirInstArgs(ins), -1n);
    return xaBeLeafRwLog(xaBeLeafIvPuts(
      ref,
      ["blk", mapPut((ref.get("blk") ?? null), bn, nb), "defm", dm1, "uc", head(u1), "useb", tail(u1)]
    ), [rule, bn, nm, xaBeLeafRwOp(ins)]);
  }
}

export function xaBeLeafRwRmInst(is: unknown, ins: unknown, acc: unknown): unknown {
  if ((is === null)) {
    return reverse(acc);
  } else if (al_eq(head(is), ins)) {
    return xaAppendFast(reverse(acc), tail(is));
  } else {
    return xaBeLeafRwRmInst(tail(is), ins, cons(head(is), acc));
  }
}

/** Replace instruction old (by identity) with new in ref, applying the index delta only when old was found in block bn. */
export function xaBeLeafRwReplInst(ref: unknown, bn: unknown, old: unknown, new_: unknown): unknown {
  const b = xaBeLeafRwBlk(ref, bn);
  const nis = (al_truthy(b) ? xaBeLeafRwReplIs(xaBeLeafRbInsts(b), old, new_, null) : null);
  if ((nis === null)) {
    return ref;
  } else {
    const nb = xaBeLeafRbMk(bn, xaBeLeafRbParams(b), nis, xaBeLeafRbTerm(b), xaBeLeafRbAttrs(b));
    const dm1 = xaBeLeafRwIdxDefsDs(xaBeLeafRwIdxDefsDs((ref.get("defm") ?? null), bn, old, xaAirInstDsts(old), null), bn, new_, xaAirInstDsts(new_), true);
    const u1 = xaBeLeafRwIdxOps(xaBeLeafRwIdxOps(cons((ref.get("uc") ?? null), (ref.get("useb") ?? null)), bn, xaAirInstArgs(old), -1n), bn, xaAirInstArgs(new_), 1n);
    return xaBeLeafIvPuts(
      ref,
      ["blk", mapPut((ref.get("blk") ?? null), bn, nb), "defm", dm1, "uc", head(u1), "useb", tail(u1)]
    );
  }
}

export function xaBeLeafRwReplIs(is: unknown, old: unknown, new_: unknown, acc: unknown): unknown {
  if ((is === null)) {
    return null;
  } else if (al_eq(head(is), old)) {
    return xaAppendFast(reverse(cons(new_, acc)), tail(is));
  } else {
    return xaBeLeafRwReplIs(tail(is), old, new_, cons(head(is), acc));
  }
}

/** Replace instruction old (by identity) with a list of instructions news in block bn of ref. */
export function xaBeLeafRwReplInstMany(ref: unknown, bn: unknown, old: unknown, news: unknown): unknown {
  const b = xaBeLeafRwBlk(ref, bn);
  const nb = xaBeLeafRbMk(bn, xaBeLeafRbParams(b), xaBeLeafRwReplIsMany(xaBeLeafRbInsts(b), old, news, null), xaBeLeafRbTerm(b), xaBeLeafRbAttrs(b));
  const dm1 = xaBeLeafRwIdxDefsIs(xaBeLeafRwIdxDefsDs((ref.get("defm") ?? null), bn, old, xaAirInstDsts(old), null), bn, news, true);
  const u1 = xaBeLeafRwIdxInstsU(xaBeLeafRwIdxOps(cons((ref.get("uc") ?? null), (ref.get("useb") ?? null)), bn, xaAirInstArgs(old), -1n), bn, news, 1n);
  return xaBeLeafIvPuts(
    ref,
    ["blk", mapPut((ref.get("blk") ?? null), bn, nb), "defm", dm1, "uc", head(u1), "useb", tail(u1)]
  );
}

export function xaBeLeafRwReplIsMany(is: unknown, old: unknown, news: unknown, acc: unknown): unknown {
  if ((is === null)) {
    return reverse(acc);
  } else if (al_eq(head(is), old)) {
    return xaRevPrepend(acc, xaAppendFast(news, tail(is)));
  } else {
    return xaBeLeafRwReplIsMany(tail(is), old, news, cons(head(is), acc));
  }
}

/** Replace the terminator of block bn. */
export function xaBeLeafRwSetTerm(ref: unknown, bn: unknown, tm: unknown): unknown {
  const b = xaBeLeafRwBlk(ref, bn);
  return xaBeLeafRwPutBlk(ref, xaBeLeafRbMk(bn, xaBeLeafRbParams(b), xaBeLeafRbInsts(b), tm, xaBeLeafRbAttrs(b)));
}

/**
 * Every reference `(pblk slot args)` to block nm from terminators of ref, in block order: avoids an `order` scan when
 * nm has 0 or 1 distinct predecessor via `preds[nm]` (scanned predecessor terminators and returned edges still cost
 * work), and scans `order` (O(V)) when nm has >= 2 distinct predecessor blocks to preserve block order.
 */
export function xaBeLeafRwRefsTo(ref: unknown, nm: unknown): unknown {
  const pr = (ref.get("preds") ?? null);
  const pm = (pr.has(nm) ? (pr.get(nm) ?? null) : null);
  if ((pm === null)) {
    return null;
  } else if ((al_len(pm) === 1n)) {
    return xaBeLeafRwRefsToBlks(ref, mapKeys(pm), nm, null);
  } else {
    return xaBeLeafRwRefsToIn(ref, (ref.get("order") ?? null), pm, nm, null);
  }
}

export function xaBeLeafRwRefsToBlks(ref: unknown, names: unknown, nm: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return reverse(acc);
  } else {
    return xaBeLeafRwRefsToBlks(ref, tail(names), nm, xaBeLeafRwRefsMatch(head(names), xaBeLeafIvTermRefs(xaBeLeafRbTerm(xaBeLeafRwBlk(ref, head(names)))), nm, acc));
  }
}

export function xaBeLeafRwRefsToIn(ref: unknown, names: unknown, pm: unknown, nm: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return reverse(acc);
  } else if (pm.has(head(names))) {
    return xaBeLeafRwRefsToIn(ref, tail(names), pm, nm, xaBeLeafRwRefsMatch(head(names), xaBeLeafIvTermRefs(xaBeLeafRbTerm(xaBeLeafRwBlk(ref, head(names)))), nm, acc));
  } else {
    return xaBeLeafRwRefsToIn(ref, tail(names), pm, nm, acc);
  }
}

export function xaBeLeafRwRefsMatch(pb: unknown, rs: unknown, nm: unknown, acc: unknown): unknown {
  if ((rs === null)) {
    return acc;
  } else if (al_equal(nth(1n, head(rs)), nm)) {
    return xaBeLeafRwRefsMatch(pb, tail(rs), nm, cons([pb, nth(0n, head(rs)), nth(2n, head(rs))], acc));
  } else {
    return xaBeLeafRwRefsMatch(pb, tail(rs), nm, acc);
  }
}

/** True when block attrs carry `cold`. */
export function xaBeLeafRwColdP(b: unknown): unknown {
  return xaAirVHasAttrP(xaBeLeafRbAttrs(b), "cold");
}

/** Terminator opcode string of block b. */
export function xaBeLeafRwTop(b: unknown): unknown {
  return al_str(xaAirTermOp(xaBeLeafRbTerm(b)));
}

/**
 * True when the cached interval analysis of ref (possibly older than ref) holds a type for name nm: such a name may
 * carry a stale interval there, so `xa-be-leaf-rw-fresh` never reuses it.
 */
export function xaBeLeafRwAnKnowsP(ref: unknown, nm: unknown): unknown {
  const an = (ref.get("an") ?? null);
  return (
    mapp(an) &&
    (
      mapp((an.get("cfg") ?? null)) &&
      (
        mapp(((an.get("cfg") ?? null).get("ty") ?? null)) &&
        al_bool(((an.get("cfg") ?? null).get("ty") ?? null).has(nm))
      )
    )
  );
}

/** Fresh SSA/block name derived from base that is unused in ref; returns `(name . ref)`. */
export function xaBeLeafRwFresh(ref: unknown, base: unknown): unknown {
  const k = (ref.get("fresh") ?? null);
  const nm = (base + "__lf" + al_str(k));
  if ((al_truthy(xaBeLeafRwBlk(ref, nm)) ||
    al_truthy(xaBeLeafRwDef(ref, nm)) ||
    (xaBeLeafRwNuses(ref, nm) > 0n) ||
    al_truthy(xaBeLeafRwAnKnowsP(ref, nm)))) {
    return xaBeLeafRwFresh(mapPut(ref, "fresh", al_wrap((k + 1n))), base);
  } else {
    return cons(nm, mapPut(ref, "fresh", al_wrap((k + 1n))));
  }
}

/** Retarget slot `slot` of the terminator of block pb to block name tgt (keeping its arguments). */
export function xaBeLeafRwRetarget(ref: unknown, pb: unknown, slot: unknown, tgt: unknown): unknown {
  const tm = xaBeLeafRbTerm(xaBeLeafRwBlk(ref, pb));
  const op = al_str(xaAirTermOp(tm));
  const ta = xaAirTermArgs(tm);
  return xaBeLeafRwSetTerm(ref, pb, xaAirMkTerm(
    xaAirTermOp(tm),
    (al_equal(op, "jump") ? [xaBeLeafRwRenameBref(head(ta), tgt)] : (al_equal(op, "br") ? [
      head(ta),
      ((slot === 1n) ? xaBeLeafRwRenameBref(nth(1n, ta), tgt) : nth(1n, ta)),
      ((slot === 2n) ? xaBeLeafRwRenameBref(nth(2n, ta), tgt) : nth(2n, ta))
    ] : cons(head(ta), xaBeLeafRwRetargetSw(tail(ta), 3n, slot, tgt)))),
    xaAirTermSrc(tm),
    xaAirTermAttrs(tm)
  ));
}

export function xaBeLeafRwRenameBref(r: unknown, tgt: unknown): unknown {
  return [sym("blk-ref"), tgt, nth(2n, r)];
}

export function xaBeLeafRwRetargetSw(os: unknown, k: unknown, slot: unknown, tgt: unknown): unknown {
  return xaBeLeafRwRetargetSwAcc(os, k, slot, tgt, null);
}

export function xaBeLeafRwRetargetSwAcc(os: unknown, k: unknown, slot: unknown, tgt: unknown, acc: unknown): unknown {
  if ((os === null)) {
    return reverse(acc);
  } else if ((pairp(head(os)) && al_eq(head(head(os)), sym("blk-ref")))) {
    return xaBeLeafRwRetargetSwAcc(tail(os), al_wrap((k + 1n)), slot, tgt, cons(((k === slot) ? xaBeLeafRwRenameBref(head(os), tgt) : head(os)), acc));
  } else if ((pairp(head(os)) && al_eq(head(head(os)), sym("sw-arm")))) {
    return xaBeLeafRwRetargetSwAcc(tail(os), al_wrap((k + 1n)), slot, tgt, cons(
      (
        (k === slot)
          ? [sym("sw-arm"), nth(1n, head(os)), xaBeLeafRwRenameBref(nth(2n, head(os)), tgt)]
          : head(os)
      ),
      acc
    ));
  } else {
    return xaBeLeafRwRetargetSwAcc(tail(os), k, slot, tgt, cons(head(os), acc));
  }
}

/** Remove every block not reachable from entry in the current ref structurally (logged as `('prune blk)`). */
export function xaBeLeafRwPrune(ref: unknown): unknown {
  const seen = xaBeLeafRwReach(ref, [head((ref.get("order") ?? null))], new Map());
  const dead = xaBeLeafRwUnseen((ref.get("order") ?? null), seen, null);
  return xaBeLeafRwRmBlks(ref, dead);
}

export function xaBeLeafRwReach(ref: unknown, wl: unknown, seen: unknown): unknown {
  if ((wl === null)) {
    return seen;
  } else if (seen.has(head(wl))) {
    return xaBeLeafRwReach(ref, tail(wl), seen);
  } else {
    return xaBeLeafRwReach(ref, xaBeLeafRwRefNames(xaBeLeafIvTermRefs(xaBeLeafRbTerm(xaBeLeafRwBlk(ref, head(wl)))), tail(wl)), mapPut(seen, head(wl), true));
  }
}

export function xaBeLeafRwRefNames(rs: unknown, acc: unknown): unknown {
  if ((rs === null)) {
    return acc;
  } else {
    return xaBeLeafRwRefNames(tail(rs), cons(nth(1n, head(rs)), acc));
  }
}

export function xaBeLeafRwUnseen(names: unknown, seen: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return reverse(acc);
  } else if (seen.has(head(names))) {
    return xaBeLeafRwUnseen(tail(names), seen, acc);
  } else {
    return xaBeLeafRwUnseen(tail(names), seen, cons(head(names), acc));
  }
}

export function xaBeLeafRwRmBlks(ref: unknown, dead: unknown): unknown {
  if ((dead === null)) {
    return ref;
  } else {
    const dm = xaBeLeafRwSetAdd(new Map(), dead);
    return xaBeLeafRwRmBlksLog(mapPut(xaBeLeafRwDelBlks(ref, dead), "order", xaBeLeafRwUnseen((ref.get("order") ?? null), dm, null)), dead);
  }
}

export function xaBeLeafRwDelBlks(ref: unknown, dead: unknown): unknown {
  if ((dead === null)) {
    return ref;
  } else {
    return xaBeLeafRwDelBlks(xaBeLeafRwDelBlk(ref, head(dead)), tail(dead));
  }
}

export function xaBeLeafRwRmBlksLog(ref: unknown, dead: unknown): unknown {
  if ((dead === null)) {
    return ref;
  } else {
    return xaBeLeafRwRmBlksLog(xaBeLeafRwLog(ref, [sym("prune"), head(dead)]), tail(dead));
  }
}

export function xaBeLeafRwListRm(xs: unknown, x: unknown): unknown {
  return xaBeLeafRwListRmAcc(xs, x, null);
}

export function xaBeLeafRwListRmAcc(xs: unknown, x: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else if (al_equal(head(xs), x)) {
    return xaRevPrepend(acc, tail(xs));
  } else {
    return xaBeLeafRwListRmAcc(tail(xs), x, cons(head(xs), acc));
  }
}

/** Positive whitelist PRE_OPS (Section 3.5); every other opcode is NON_PRE. */
export function xaBeLeafRwPreOpP(op: unknown): unknown {
  return xaSetHas(
    op,
    " h.refine l.val.bits l.fix.word l.add l.sub l.mul l.and l.or l.xor l.not l.neg l.shl l.shr l.sar l.rotr32 l.bswap l.clz l.ctz l.umulh l.mulh l.add.c l.sub.c l.add.ovf l.sub.ovf l.mul.ovf l.eq l.ne l.lt l.le l.gt l.ge l.ult l.ule l.ugt l.uge l.sext l.zext l.trunc l.select l.i64.to.ptr "
  );
}

/**
 * True when instruction ins is in PRE_OPS: `h.const` only for an in-range `imm-i` (signed 61-bit) or `imm-nil`
 * (NEVER `imm-data`, an out-of-range BigInt, or an uncanonicalized `imm-t`).
 */
export function xaBeLeafRwPreInstP(ins: unknown): unknown {
  const op = xaBeLeafRwOp(ins);
  const a = xaAirInstArgs(ins);
  if (al_equal(op, "h.const")) {
    return (
      pairp(a)
        ? (
          pairp(head(a))
            ? al_or(
              (al_eq(head(head(a)), sym("imm-i")) ? xaBeLeafIvFixP(nth(1n, head(a))) : null),
              () => al_eq(head(head(a)), sym("imm-nil"))
            )
            : null
        )
        : null
    );
  } else {
    return xaBeLeafRwPreOpP(op);
  }
}

/** True when ins is a pure immutable module BigInt constant `(h.const (data sym))` with `sym` in `bigs`. */
export function xaBeLeafRwPreBigP(ref: unknown, ins: unknown): unknown {
  const bigs = (ref.get("bigs") ?? null);
  const a = xaAirInstArgs(ins);
  return (
    mapp(bigs) &&
    (
      al_bool((al_len(bigs) > 0n)) &&
      (
        al_equal(xaBeLeafRwOp(ins), "h.const") &&
        (
          pairp(a) &&
          (
            pairp(head(a)) &&
            (al_eq(head(head(a)), sym("imm-data")) && al_bool(bigs.has(al_str(nth(1n, head(a))))))
          )
        )
      )
    )
  );
}

/** True when ins is a pure immutable `.rodata` LUT constant `(h.const (data sym))` with `sym` in `ro`. */
export function xaBeLeafRwPreRoP(ref: unknown, ins: unknown): unknown {
  const ro = (ref.get("ro") ?? null);
  return (
    (!(ro === null))
      ? (
        al_equal(xaBeLeafRwOp(ins), "h.const")
          ? (() => {
            const a = xaAirInstArgs(ins);
            return (
              pairp(a) &&
              (
                pairp(head(a)) &&
                (al_eq(head(head(a)), sym("imm-data")) && al_bool(ro.has(al_str(nth(1n, head(a))))))
              )
            );
          })()
          : null
      )
      : null
  );
}

/**
 * True when ins is a strict-PRE replayable private-stack (`l.alloca`) integer memory op with statically constant
 * offset (`l.alloca`, base+disp `l.load`/`l.store`, or constant-index `l.loadx`/`l.storex`), matching MIR's
 * independent `xa-be-leaf-pre-prov-mem-p` (zero caller memory, zero FP ops/flags, zero dynamic index).
 */
export function xaBeLeafRwPreMemP(ref: unknown, an: unknown, bn: unknown, ins: unknown): unknown {
  if (al_eq(an, sym("fail"))) {
    return null;
  } else {
    const op = xaBeLeafRwOp(ins);
    const a0 = xaBeLeafRwArg(ins, 0n);
    const ity = (
      pairp(a0)
        ? (
          al_eq(head(a0), sym("imm-type"))
            ? (() => {
              const ty = al_str(nth(1n, a0));
              return (al_equal(ty, "i8") || (al_equal(ty, "i16") || (al_equal(ty, "i32") || al_equal(ty, "i64"))));
            })()
            : null
        )
        : null
    );
    if (al_equal(op, "l.alloca")) {
      return (
        al_truthy((ref.get("has-alloca") ?? null))
          ? (
            al_equal(xaBeLeafRwDty(ins), "ptr") &&
            (
              pairp(a0) &&
              (
                al_eq(head(a0), sym("imm-i")) &&
                (
                  numberp(nth(1n, a0)) &&
                  (
                    al_bool((!(f64p(nth(1n, a0))))) &&
                    (al_bool((nth(1n, a0) >= 1n)) && al_bool((nth(1n, a0) <= 2048n)))
                  )
                )
              )
            )
          )
          : null
      );
    } else if ((al_equal(op, "l.load") || al_equal(op, "l.store"))) {
      return (
        al_truthy((ref.get("has-alloca") ?? null))
          ? (al_truthy(ity) ? xaBeLeafUbAllocaMemOkP(ref, an, bn, ins) : null)
          : null
      );
    } else if ((al_equal(op, "l.loadx") || al_equal(op, "l.storex"))) {
      return (
        al_truthy((ref.get("has-alloca") ?? null))
          ? (
            al_truthy(ity)
              ? (
                al_truthy((() => {
                  const idx = xaBeLeafRwArg(ins, 2n);
                  return (pairp(idx) && al_eq(head(idx), sym("imm-i")));
                })())
                  ? xaBeLeafUbAllocaMemOkP(ref, an, bn, ins)
                  : null
              )
              : null
          )
          : null
      );
    } else {
      return null;
    }
  }
}

/**
 * True when ins is a read-only integer load (`i8`/`i16`/`i32`/`i64`, never FP, never stores) from `ptr-raw`,
 * bounds-proven `.rodata`, or bounds-proven `l.alloca`: replayable strictly ahead of per-site `R8e` cold-error
 * bailouts (never ahead of strict `R6`/`R8`/`R9g` bailouts).
 */
export function xaBeLeafRwRoLoadP(ref: unknown, an: unknown, bn: unknown, ins: unknown): unknown {
  const op = xaBeLeafRwOp(ins);
  const a0 = xaBeLeafRwArg(ins, 0n);
  return (
    (al_equal(op, "l.load") || al_equal(op, "l.loadx"))
      ? (
        pairp(a0)
          ? (
            al_eq(head(a0), sym("imm-type"))
              ? (
                al_truthy((() => {
                  const ty = al_str(nth(1n, a0));
                  return (al_equal(ty, "i8") || (al_equal(ty, "i16") || (al_equal(ty, "i32") || al_equal(ty, "i64"))));
                })())
                  ? al_or(
                    xaBeLeafUbPtrP(ref, xaBeLeafRwArg(ins, 1n)),
                    () => al_or(
                      (
                        (!(al_eq(an, sym("fail"))))
                          ? (
                            (!((ref.get("ro") ?? null) === null))
                              ? xaBeLeafUbRoValP(ref, an, xaBeLeafRwVname(xaBeLeafRwArg(ins, 1n)))
                              : null
                          )
                          : null
                      ),
                      () => (
                        (!(al_eq(an, sym("fail"))))
                          ? (al_truthy((ref.get("has-alloca") ?? null)) ? xaBeLeafUbAllocaMemOkP(ref, an, bn, ins) : null)
                          : null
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
  );
}

/**
 * True when block b contains a NON_PRE instruction under `ref` (divisions are NON_PRE here; read-only module
 * BigInt and `.rodata` LUT constants are side-effect-free in PRE).
 */
export function xaBeLeafRwNonpreBlkRefP(ref: unknown, b: unknown): unknown {
  return xaBeLeafRwAnyNonpreRefP(ref, xaBeLeafRbInsts(b));
}

export function xaBeLeafRwAnyNonpreRefP(ref: unknown, is: unknown): unknown {
  if ((is === null)) {
    return null;
  } else if ((al_truthy(xaBeLeafRwPreInstP(head(is))) ||
    al_truthy(xaBeLeafRwPreBigP(ref, head(is))) ||
    al_truthy(xaBeLeafRwPreRoP(ref, head(is))))) {
    return xaBeLeafRwAnyNonpreRefP(ref, tail(is));
  } else {
    return true;
  }
}

/**
 * True when block bn contains a NON_PRE instruction under analysis an: a 64-bit integer division (`l.sdiv`/`l.srem`/
 * `l.udiv`/`l.urem`) is replayable in PRE ONLY when it already has a re-derived W1/W2 nonzero divisor witness
 * (every idiv is either guarded or has a proven non-INT64_MIN dividend, and the MIR re-verifies every division `#DE`-free);
 * proven private `l.alloca` and immutable `.rodata` LUT accesses are also replayable in PRE.
 */
export function xaBeLeafRwNonpreBlkAtP(ref: unknown, an: unknown, bn: unknown, b: unknown): unknown {
  return xaBeLeafRwAnyNonpreAtP(ref, an, bn, xaBeLeafRbInsts(b));
}

export function xaBeLeafRwAnyNonpreAtP(ref: unknown, an: unknown, bn: unknown, is: unknown): unknown {
  if ((is === null)) {
    return null;
  } else if ((al_truthy(xaBeLeafRwPreInstP(head(is))) ||
    al_truthy(xaBeLeafRwPreBigP(ref, head(is))) ||
    al_truthy(xaBeLeafRwPreRoP(ref, head(is))) ||
    al_truthy(xaBeLeafRwPreMemP(ref, an, bn, head(is))))) {
    return xaBeLeafRwAnyNonpreAtP(ref, an, bn, tail(is));
  } else if (((!(al_eq(an, sym("fail")))) && (!(xaBeLeafRwDivWit(ref, an, bn, head(is)) === null)))) {
    return xaBeLeafRwAnyNonpreAtP(ref, an, bn, tail(is));
  } else {
    return true;
  }
}

/** Indexed variant of `nonpre-blk-at-p` (`wr-p = t` also permits read-only integer foreign loads for `R8e`). */
export function xaBeLeafRwAnyNonpreWmP(ref: unknown, an: unknown, wm: unknown, wrP: unknown, bn: unknown, is: unknown): unknown {
  if ((is === null)) {
    return null;
  } else if ((al_truthy(xaBeLeafRwPreInstP(head(is))) ||
    al_truthy(xaBeLeafRwPreBigP(ref, head(is))) ||
    al_truthy(xaBeLeafRwPreRoP(ref, head(is))) ||
    al_truthy(xaBeLeafRwPreMemP(ref, an, bn, head(is))) ||
    (al_truthy(wrP) && al_truthy(xaBeLeafRwRoLoadP(ref, an, bn, head(is)))))) {
    return xaBeLeafRwAnyNonpreWmP(ref, an, wm, wrP, bn, tail(is));
  } else if (((!(al_eq(an, sym("fail")))) && (!(xaBeLeafRwDivWitWm(ref, an, wm, bn, head(is)) === null)))) {
    return xaBeLeafRwAnyNonpreWmP(ref, an, wm, wrP, bn, tail(is));
  } else {
    return true;
  }
}

/** True when any instruction of ref is a 64-bit integer division (`l.sdiv`/`l.srem`/`l.udiv`/`l.urem`). */
export function xaBeLeafRwHasDivP(ref: unknown): unknown {
  return xaBeLeafRwHasDivNs(ref, (ref.get("order") ?? null));
}

export function xaBeLeafRwHasDivNs(ref: unknown, ns: unknown): unknown {
  if ((ns === null)) {
    return null;
  } else if (al_truthy(xaBeLeafRwHasDivIs(xaBeLeafRbInsts(xaBeLeafRwBlk(ref, head(ns)))))) {
    return true;
  } else {
    return xaBeLeafRwHasDivNs(ref, tail(ns));
  }
}

export function xaBeLeafRwHasDivIs(is: unknown): unknown {
  if ((is === null)) {
    return null;
  } else if (al_truthy((() => {
    const o = xaBeLeafRwOp(head(is));
    return (
      al_equal(o, "l.sdiv") ||
      (al_equal(o, "l.srem") || (al_equal(o, "l.udiv") || al_equal(o, "l.urem")))
    );
  })())) {
    return true;
  } else {
    return xaBeLeafRwHasDivIs(tail(is));
  }
}

/** Incremental use-count map `ssa-name -> count` across all instructions and terminators of ref (O(1) lookup). */
export function xaBeLeafRwUseCounts(ref: unknown): unknown {
  return (ref.get("uc") ?? null);
}

/** Incremental incoming CFG reference count map `blk-name -> count` across all terminators of ref (O(1) lookup). */
export function xaBeLeafRwPredCounts(ref: unknown): unknown {
  return (ref.get("pc") ?? null);
}

/**
 * Conservative cached `touched-effect` map `(ref1 . tm)` (`wr-p = nil`: strict Theorem-2 PRE; `wr-p = t`: read-only
 * `wr-touched` for `R8e` terminal cold-error outlining, permitting read-only integer foreign loads).
 */
export function xaBeLeafRwTouchedCore(ref: unknown, wrP: unknown): unknown {
  if (((!al_truthy(wrP)) && (!((ref.get("tch") ?? null) === null)))) {
    return cons(ref, (ref.get("tch") ?? null));
  } else {
    const divP = xaBeLeafRwHasDivP(ref);
    const needAn = (
      al_truthy(divP)
        ? divP
        : al_or((ref.get("has-alloca") ?? null), () => al_bool((!((ref.get("ro") ?? null) === null))))
    );
    const ra = (al_truthy(needAn) ? xaBeLeafRwAn(ref) : cons(ref, null));
    const ref1 = head(ra);
    const an = tail(ra);
    const wm = ((al_truthy(divP) && (!(al_eq(an, sym("fail"))))) ? xaBeLeafRwW2Index(ref1, an) : null);
    const seed = xaBeLeafRwTouchedSeed(ref1, an, wm, wrP, (ref1.get("order") ?? null), new Map(), null);
    const tm = xaBeLeafRwTouchedBfs(ref1, tail(seed), head(seed));
    return cons((al_truthy(wrP) ? ref1 : mapPut(mapPut(ref1, "tch", tm), "tch-stale", null)), tm);
  }
}

export function xaBeLeafRwTouchedRes(ref: unknown): unknown {
  return xaBeLeafRwTouchedCore(ref, null);
}

export function xaBeLeafRwTouched(ref: unknown): unknown {
  return tail(xaBeLeafRwTouchedCore(ref, null));
}

export function xaBeLeafRwTouchedSeed(ref: unknown, an: unknown, wm: unknown, wrP: unknown, ns: unknown, tm: unknown, wl: unknown): unknown {
  if ((ns === null)) {
    return cons(tm, wl);
  } else {
    const bn = head(ns);
    const b = xaBeLeafRwBlk(ref, bn);
    const np = (al_truthy(wrP) ? xaBeLeafRwAnyNonpreWmP(ref, an, wm, true, bn, xaBeLeafRbInsts(b)) : ((an === null) ? xaBeLeafRwNonpreBlkRefP(ref, b) : xaBeLeafRwAnyNonpreWmP(ref, an, wm, null, bn, xaBeLeafRbInsts(b))));
    if (al_truthy(np)) {
      const st = xaBeLeafRwPushSuccs(xaBeLeafIvTermRefs(xaBeLeafRbTerm(b)), tm, wl);
      return xaBeLeafRwTouchedSeed(ref, an, wm, wrP, tail(ns), head(st), tail(st));
    } else {
      return xaBeLeafRwTouchedSeed(ref, an, wm, wrP, tail(ns), tm, wl);
    }
  }
}

export function xaBeLeafRwTouchedBfs(ref: unknown, wl: unknown, tm: unknown): unknown {
  if ((wl === null)) {
    return tm;
  } else {
    const b = xaBeLeafRwBlk(ref, head(wl));
    const st = (
      al_truthy(b)
        ? xaBeLeafRwPushSuccs(xaBeLeafIvTermRefs(xaBeLeafRbTerm(b)), tm, tail(wl))
        : cons(tm, tail(wl))
    );
    return xaBeLeafRwTouchedBfs(ref, tail(st), head(st));
  }
}

export function xaBeLeafRwPushSuccs(rs: unknown, tm: unknown, wl: unknown): unknown {
  if ((rs === null)) {
    return cons(tm, wl);
  } else {
    const t0 = nth(1n, head(rs));
    if (tm.has(t0)) {
      return xaBeLeafRwPushSuccs(tail(rs), tm, wl);
    } else {
      return xaBeLeafRwPushSuccs(tail(rs), mapPut(tm, t0, true), cons(t0, wl));
    }
  }
}

/** True when a `(trap "leaf_bail")` terminator tm is in its canonical form (kind operand only, no extra operands). */
export function xaBeLeafRwBailTermP(tm: unknown): unknown {
  return (
    al_equal(al_str(xaAirTermOp(tm)), "trap") &&
    (
      al_equal(xaAirVTrapKindNorm(head(xaAirTermArgs(tm))), "leaf_bail") &&
      al_bool((tail(xaAirTermArgs(tm)) === null))
    )
  );
}

/** The canonical bailout terminator. */
export function xaBeLeafRwBailTerm(): unknown {
  return xaAirMkTerm("trap", [[sym("imm-str"), "leaf_bail"]], null, null);
}

/** Rename every destination and block parameter of block b with suffix sfx, returning the renamed block. */
export function xaBeLeafRwRenameBlk(b: unknown, sfx: unknown): unknown {
  const names = xaAppendFast(
    xaBeX64LeafNames(xaBeLeafRbParams(b), null),
    xaBeLeafRwBlkDsts(xaBeLeafRbInsts(b), null)
  );
  const b1 = xaBeLeafRbMk((xaBeLeafRbName(b) + sfx), xaBeLeafRwRenamePs(xaBeLeafRbParams(b), sfx), xaBeLeafRwRenameIs(xaBeLeafRbInsts(b), sfx), xaBeLeafRbTerm(b), xaBeLeafRbAttrs(b));
  return xaBeLeafRwRenameUses(b1, names, sfx);
}

export function xaBeLeafRwBlkDsts(is: unknown, acc: unknown): unknown {
  if ((is === null)) {
    return reverse(acc);
  } else {
    return xaBeLeafRwBlkDsts(tail(is), xaRevPrepend(xaBeX64LeafNames(xaAirInstDsts(head(is)), null), acc));
  }
}

export function xaBeLeafRwRenamePs(ps: unknown, sfx: unknown): unknown {
  return xaBeLeafRwRenamePsAcc(ps, sfx, null);
}

export function xaBeLeafRwRenamePsAcc(ps: unknown, sfx: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return reverse(acc);
  } else {
    return xaBeLeafRwRenamePsAcc(tail(ps), sfx, cons(cons((head(head(ps)) + sfx), tail(head(ps))), acc));
  }
}

export function xaBeLeafRwRenameIs(is: unknown, sfx: unknown): unknown {
  return xaBeLeafRwRenameIsAcc(is, sfx, null);
}

export function xaBeLeafRwRenameIsAcc(is: unknown, sfx: unknown, acc: unknown): unknown {
  if ((is === null)) {
    return reverse(acc);
  } else {
    return xaBeLeafRwRenameIsAcc(tail(is), sfx, cons(
      xaAirMkInst(
        xaBeLeafRwRenamePs(xaAirInstDsts(head(is)), sfx),
        xaAirInstOp(head(is)),
        xaAirInstArgs(head(is)),
        xaAirInstFacts(head(is)),
        xaAirInstSrc(head(is)),
        xaAirInstAttrs(head(is))
      ),
      acc
    ));
  }
}

export function xaBeLeafRwRenameUses(b: unknown, names: unknown, sfx: unknown): unknown {
  if ((names === null)) {
    return b;
  } else {
    const o = [sym("var"), (head(names) + sfx)];
    return xaBeLeafRwRenameUses(xaBeLeafRbMk(xaBeLeafRbName(b), xaBeLeafRbParams(b), xaBeLeafRwSubstIs(xaBeLeafRbInsts(b), head(names), o, null), xaBeLeafRwSubstTerm(xaBeLeafRbTerm(b), head(names), o), xaBeLeafRbAttrs(b)), tail(names), sfx);
  }
}

/**
 * True when SSA name nm is never read outside block bn (O(1) via incremental `useb` index: dead when absent from
 * `useb`, or strictly local when `useb[nm]` has exactly one entry, `bn`).
 */
export function xaBeLeafRwLocalNameP(ub: unknown, bn: unknown, nm: unknown): unknown {
  const bm = (ub.has(nm) ? (ub.get(nm) ?? null) : null);
  return (al_bool((bm === null)) || (al_bool((al_len(bm) === 1n)) && al_bool(bm.has(bn))));
}

export function xaBeLeafRwLocalNamesP(ref: unknown, bn: unknown, names: unknown): unknown {
  return xaBeLeafRwLocalNamesUb((ref.get("useb") ?? null), bn, names);
}

export function xaBeLeafRwLocalNamesUb(ub: unknown, bn: unknown, names: unknown): unknown {
  if ((names === null)) {
    return true;
  } else if (al_truthy(xaBeLeafRwLocalNameP(ub, bn, head(names)))) {
    return xaBeLeafRwLocalNamesUb(ub, bn, tail(names));
  } else {
    return null;
  }
}

/**
 * True when no value defined in block b (parameter or destination) is read outside b (O(D) via O(1) `useb` lookups,
 * zero intermediate list allocation, and early exit on the first escaping def).
 */
export function xaBeLeafRwLocalDefsP(ref: unknown, b: unknown): unknown {
  const ub = (ref.get("useb") ?? null);
  const bn = xaBeLeafRbName(b);
  return (
    al_truthy(xaBeLeafRwLocalPsP(ub, bn, xaBeLeafRbParams(b)))
      ? xaBeLeafRwLocalIsP(ub, bn, xaBeLeafRbInsts(b))
      : null
  );
}

export function xaBeLeafRwLocalPsP(ub: unknown, bn: unknown, ps: unknown): unknown {
  if ((ps === null)) {
    return true;
  } else if (al_truthy(xaBeLeafRwLocalNameP(ub, bn, xaAirVParamName(head(ps))))) {
    return xaBeLeafRwLocalPsP(ub, bn, tail(ps));
  } else {
    return null;
  }
}

export function xaBeLeafRwLocalDsP(ub: unknown, bn: unknown, ds: unknown): unknown {
  if ((ds === null)) {
    return true;
  } else if (al_truthy(xaBeLeafRwLocalNameP(ub, bn, xaAirVDstName(head(ds))))) {
    return xaBeLeafRwLocalDsP(ub, bn, tail(ds));
  } else {
    return null;
  }
}

export function xaBeLeafRwLocalIsP(ub: unknown, bn: unknown, is: unknown): unknown {
  if ((is === null)) {
    return true;
  } else if (al_truthy(xaBeLeafRwLocalDsP(ub, bn, xaAirInstDsts(head(is))))) {
    return xaBeLeafRwLocalIsP(ub, bn, tail(is));
  } else {
    return null;
  }
}

/**
 * (R0) Split a shared `("cold")` block bn with multiple incoming references into one private copy per reference,
 * each repeating the original body exactly (SSA names suffixed `__e<k>`), placed at bn's position.
 */
export function xaBeLeafRwR0(ref: unknown, bn: unknown): unknown {
  const b = xaBeLeafRwBlk(ref, bn);
  const rs = (al_truthy(b) ? xaBeLeafRwRefsTo(ref, bn) : null);
  if (((b === null) ||
    (!al_truthy(xaBeLeafRwColdP(b))) ||
    (xaListLen(rs) < 2n) ||
    al_equal(bn, head((ref.get("order") ?? null))) ||
    (!(al_truthy(xaBeLeafRwLocalDefsP(ref, b)))))) {
    return sym("fail");
  } else {
    return xaBeLeafRwR0Copies(ref, b, rs, 0n, null);
  }
}

export function xaBeLeafRwR0Copies(ref: unknown, b: unknown, rs: unknown, k: unknown, names: unknown): unknown {
  if ((rs === null)) {
    const ord = xaBeLeafRwSplice((ref.get("order") ?? null), xaBeLeafRbName(b), reverse(names));
    return xaBeLeafRwDirty(xaBeLeafRwLog(mapPut(xaBeLeafRwDelBlk(ref, xaBeLeafRbName(b)), "order", ord), [sym("r0"), xaBeLeafRbName(b), reverse(names)]));
  } else {
    const sfx = ("__e" + al_str(k));
    const c = xaBeLeafRwRenameBlk(b, sfx);
    if (al_truthy(xaBeLeafRwBlk(ref, xaBeLeafRbName(c)))) {
      return sym("fail");
    } else {
      return xaBeLeafRwR0Copies(xaBeLeafRwRetarget(xaBeLeafRwPutBlk(ref, c), nth(0n, head(rs)), nth(1n, head(rs)), xaBeLeafRbName(c)), b, tail(rs), al_wrap((k + 1n)), cons(xaBeLeafRbName(c), names));
    }
  }
}

export function xaBeLeafRwSplice(order: unknown, bn: unknown, names: unknown): unknown {
  return xaBeLeafRwSpliceAcc(order, bn, names, null);
}

export function xaBeLeafRwSpliceAcc(order: unknown, bn: unknown, names: unknown, acc: unknown): unknown {
  if ((order === null)) {
    return reverse(acc);
  } else if (al_equal(head(order), bn)) {
    return xaRevPrepend(acc, xaAppendFast(names, tail(order)));
  } else {
    return xaBeLeafRwSpliceAcc(tail(order), bn, names, cons(head(order), acc));
  }
}

/**
 * (R1) Fold the `br` of block bn to a `jump` on a b1 proved constant in the post-fixpoint of the CURRENT ref (or by a
 * dominating loop-versioning non-overflow sum bound for `p + i > 0`), then prune unreachable blocks via a CFG walk.
 * Keeps cached `an` valid within the current round (dead edges pruned) and clears cached `tch` so subsequent R8 sees
 * newly-untouched blocks immediately.
 */
export function xaBeLeafRwR1(ref: unknown, bn: unknown): unknown {
  const ra = xaBeLeafRwAn(ref);
  const ref1 = head(ra);
  const an = tail(ra);
  const b = xaBeLeafRwBlk(ref1, bn);
  const bi = ((al_eq(an, sym("fail")) || (b === null)) ? null : xaBeLeafIvBidx(an, bn));
  const d0 = ((al_truthy(bi) && al_equal(xaBeLeafRwTop(b), "br")) ? xaBeLeafIvDecision(an, bi) : null);
  const d = (
    ((d0 === null) &&
      al_truthy(bi) &&
      al_equal(xaBeLeafRwTop(b), "br") &&
      al_truthy(xaBeLeafRwR1DomSumP(ref1, an, bi, bn, b)))
      ? sym("true")
      : d0
  );
  if ((d === null)) {
    return sym("fail");
  } else {
    const ta = xaAirTermArgs(xaBeLeafRbTerm(b));
    const keep = (al_eq(d, sym("true")) ? nth(1n, ta) : nth(2n, ta));
    const tm = xaAirMkTerm("jump", [keep], xaAirTermSrc(xaBeLeafRbTerm(b)), xaAirTermAttrs(xaBeLeafRbTerm(b)));
    return xaBeLeafIvPuts(
      xaBeLeafRwPrune(xaBeLeafRwLog(xaBeLeafRwSetTerm(ref1, bn, tm), [sym("r1"), bn, d])),
      ["tch", null, "tch-stale", null]
    );
  }
}

/**
 * (R1b) Constant-BigInt comparison collapse at block hn: checks structural `H -> (F, C)` + `bigs` match FIRST
 * before computing/reading the post-fixpoint `an` to prove `Z(x) == true`.
 */
export function xaBeLeafRwR1b(ref: unknown, hn: unknown): unknown {
  const bigs = (ref.get("bigs") ?? null);
  const m = ((mapp(bigs) && (al_len(bigs) > 0n)) ? xaBeLeafRwR1bMatch(ref, bigs, hn) : null);
  if ((m === null)) {
    return sym("fail");
  } else {
    const ra = xaBeLeafRwAn(ref);
    const ref1 = head(ra);
    const an = tail(ra);
    const xn = nth(3n, m);
    if ((al_eq(an, sym("fail")) || (!(al_truthy(xaBeLeafIvZ(xaBeLeafRwAv(an, hn, [sym("var"), xn]))))))) {
      return sym("fail");
    } else {
      const keep = nth(0n, m);
      const sw = nth(1n, m);
      const sym_2 = nth(2n, m);
      const r1 = xaBeLeafRwSetTerm(ref1, hn, xaAirMkTerm("jump", [keep], null, null));
      const r2 = xaBeLeafRwPrune(r1);
      const r3 = xaBeLeafRwSweep(r2, sw);
      return xaBeLeafRwDirty(xaBeLeafRwLog(r3, [sym("r1b"), hn, sym_2]));
    }
  }
}

/** True when every instruction in list is is pure. */
export function xaBeLeafRwAllPureP(is: unknown): unknown {
  if ((is === null)) {
    return true;
  } else if (al_truthy(xaBeLeafRwPureP(head(is)))) {
    return xaBeLeafRwAllPureP(tail(is));
  } else {
    return null;
  }
}

/** Exact boolean result of comparing any 61-bit fixnum `x in [-2^60, 2^60 - 1]` against exact BigInt B outside that range. */
export function xaBeLeafRwBigCmpEval(rtsym: unknown, bval: unknown, swapped: unknown): unknown {
  const bpos = al_bool((bval > 1152921504606846975n));
  if (al_equal(rtsym, "rt_b_num_eq")) {
    return null;
  } else if ((al_equal(rtsym, "rt_b_lt") || al_equal(rtsym, "rt_b_le"))) {
    if (al_truthy(swapped)) {
      return al_bool((!al_truthy(bpos)));
    } else {
      return bpos;
    }
  } else if ((al_equal(rtsym, "rt_b_gt") || al_equal(rtsym, "rt_b_ge"))) {
    if (al_truthy(swapped)) {
      return bpos;
    } else {
      return al_bool((!al_truthy(bpos)));
    }
  } else {
    return null;
  }
}

/** Structural match of the R1b constant-BigInt comparison diamond headed by hn: `(keep-bref sweep-names sym xname)` or nil. */
export function xaBeLeafRwR1bMatch(ref: unknown, bigs: unknown, hn: unknown): unknown {
  const hb = xaBeLeafRwBlk(ref, hn);
  const ta = (
    (al_truthy(hb) && al_equal(xaBeLeafRwTop(hb), "br"))
      ? xaAirTermArgs(xaBeLeafRbTerm(hb))
      : null
  );
  const c = (al_truthy(ta) ? xaBeLeafRwVname(head(ta)) : null);
  const fn = (al_truthy(ta) ? nth(1n, nth(1n, ta)) : null);
  const cn = (al_truthy(ta) ? nth(1n, nth(2n, ta)) : null);
  const fb = (al_truthy(fn) ? xaBeLeafRwBlk(ref, fn) : null);
  const cb = (al_truthy(cn) ? xaBeLeafRwBlk(ref, cn) : null);
  if ((!(al_truthy(c) &&
    al_truthy(fb) &&
    al_truthy(cb) &&
    (!(al_equal(fn, cn))) &&
    (nth(2n, nth(1n, ta)) === null) &&
    (nth(2n, nth(2n, ta)) === null) &&
    al_truthy(xaBeLeafRwColdP(cb)) &&
    (xaListLen(xaBeLeafRbInsts(cb)) === 3n) &&
    al_truthy(xaBeLeafRwSingleEntryP(ref, fn, hn, 1n)) &&
    al_truthy(xaBeLeafRwSingleEntryP(ref, cn, hn, 2n)) &&
    al_truthy(xaBeLeafRwAllPureP(xaBeLeafRbInsts(fb))) &&
    al_truthy(xaBeLeafRwLocalDefsP(ref, fb)) &&
    al_truthy(xaBeLeafRwLocalDefsP(ref, cb))))) {
    return null;
  } else {
    const cis = xaBeLeafRbInsts(cb);
    const ctm = xaBeLeafRbTerm(cb);
    const cta = (al_equal(xaBeLeafRwTop(cb), "br") ? xaAirTermArgs(ctm) : null);
    const i0 = (al_truthy(cta) ? nth(0n, cis) : null);
    const i1 = (al_truthy(i0) ? nth(1n, cis) : null);
    const i2 = (al_truthy(i0) ? nth(2n, cis) : null);
    const rts = (al_truthy(i0) ? xaBeLeafRwRtSym(i0) : "");
    const cOk = (
      al_truthy(i0)
        ? (
          (al_equal(rts, "rt_b_lt") ||
            al_equal(rts, "rt_b_le") ||
            al_equal(rts, "rt_b_gt") ||
            al_equal(rts, "rt_b_ge") ||
            al_equal(rts, "rt_b_num_eq"))
            ? (
              (xaListLen(xaAirInstArgs(i0)) === 3n)
                ? (
                  al_equal(xaBeLeafRwOp(i1), "l.val.bits")
                    ? (
                      al_truthy(xaBeLeafRwVarP(xaBeLeafRwArg(i1, 0n), xaBeLeafRwD0(i0)))
                        ? (
                          al_equal(xaBeLeafRwOp(i2), "l.ne")
                            ? (
                              al_truthy(al_or(
                                (
                                  al_truthy(xaBeLeafRwVarP(xaBeLeafRwArg(i2, 0n), xaBeLeafRwD0(i1)))
                                    ? xaBeLeafRwImmP(xaBeLeafRwArg(i2, 1n), 7n)
                                    : null
                                ),
                                () => (
                                  al_truthy(xaBeLeafRwVarP(xaBeLeafRwArg(i2, 1n), xaBeLeafRwD0(i1)))
                                    ? xaBeLeafRwImmP(xaBeLeafRwArg(i2, 0n), 7n)
                                    : null
                                )
                              ))
                                ? xaBeLeafRwVarP(head(cta), xaBeLeafRwD0(i2))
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
    const a1 = (al_truthy(cOk) ? xaBeLeafRwVname(xaBeLeafRwArg(i0, 1n)) : null);
    const a2 = (al_truthy(cOk) ? xaBeLeafRwVname(xaBeLeafRwArg(i0, 2n)) : null);
    const k1 = (al_truthy(a1) ? xaBeLeafRwR1bBigSym(ref, bigs, a1) : null);
    const k2 = (al_truthy(a2) ? xaBeLeafRwR1bBigSym(ref, bigs, a2) : null);
    const sw = (al_truthy(k1) ? al_bool((k2 === null)) : null);
    const kn = ((al_truthy(k2) && (k1 === null)) ? a2 : (al_truthy(sw) ? a1 : null));
    const sym_2 = ((al_truthy(k2) && (k1 === null)) ? k2 : (al_truthy(sw) ? k1 : null));
    const xn = ((al_truthy(k2) && (k1 === null)) ? a1 : (al_truthy(sw) ? a2 : null));
    const swp = (
      (al_truthy(kn) && al_truthy(xn) && al_equal(xaBeLeafRwTy(ref, xn), "val"))
        ? xaBeLeafRwR1bTagChain(ref, c, kn)
        : null
    );
    if ((swp === null)) {
      return null;
    } else {
      return [
        (
          al_truthy(xaBeLeafRwBigCmpEval(rts, (bigs.get(sym_2) ?? null), sw))
            ? nth(1n, cta)
            : nth(2n, cta)
        ),
        xaAppendFast(swp, [kn]),
        sym_2,
        xn
      ];
    }
  }
}

/** Immutable module BigInt symbol of `(h.const (data sym))` value vn when `bigs[sym]` is outside 61-bit fixnum range. */
export function xaBeLeafRwR1bBigSym(ref: unknown, bigs: unknown, vn: unknown): unknown {
  const hi = xaBeLeafRwDop(ref, vn, "h.const");
  const a0 = ((al_truthy(hi) && al_equal(xaBeLeafRwDty(hi), "val")) ? xaBeLeafRwArg(hi, 0n) : null);
  const sym_2 = ((pairp(a0) && al_eq(head(a0), sym("imm-data"))) ? al_str(nth(1n, a0)) : null);
  const bv = ((al_truthy(sym_2) && bigs.has(sym_2)) ? (bigs.get(sym_2) ?? null) : null);
  if ((numberp(bv) && (!f64p(bv)) && (!al_truthy(xaBeLeafIvFixP(bv))))) {
    return sym_2;
  } else {
    return null;
  }
}

/** Verify `c = (l.eq (l.and (l.or _ wk | wk) 7) 0)` where `wk = (l.val.bits kn)`: returns dead chain names or nil. */
export function xaBeLeafRwR1bTagChain(ref: unknown, c: unknown, kn: unknown): unknown {
  const ci = xaBeLeafRwDop(ref, c, "l.eq");
  const tv = ((ci === null) ? null : (al_truthy(xaBeLeafRwImmP(xaBeLeafRwArg(ci, 1n), 0n)) ? xaBeLeafRwVname(xaBeLeafRwArg(ci, 0n)) : (al_truthy(xaBeLeafRwImmP(xaBeLeafRwArg(ci, 0n), 0n)) ? xaBeLeafRwVname(xaBeLeafRwArg(ci, 1n)) : null)));
  const ti = xaBeLeafRwDop(ref, tv, "l.and");
  const mv = ((ti === null) ? null : (al_truthy(xaBeLeafRwImmP(xaBeLeafRwArg(ti, 1n), 7n)) ? xaBeLeafRwVname(xaBeLeafRwArg(ti, 0n)) : (al_truthy(xaBeLeafRwImmP(xaBeLeafRwArg(ti, 0n), 7n)) ? xaBeLeafRwVname(xaBeLeafRwArg(ti, 1n)) : null)));
  const oi = xaBeLeafRwDop(ref, mv, "l.or");
  const wk = ((al_truthy(mv) && al_truthy(xaBeLeafRwWordOfP(ref, mv, kn))) ? mv : ((al_truthy(oi) && al_truthy(xaBeLeafRwWordOfP(ref, xaBeLeafRwVname(xaBeLeafRwArg(oi, 0n)), kn))) ? xaBeLeafRwVname(xaBeLeafRwArg(oi, 0n)) : ((al_truthy(oi) && al_truthy(xaBeLeafRwWordOfP(ref, xaBeLeafRwVname(xaBeLeafRwArg(oi, 1n)), kn))) ? xaBeLeafRwVname(xaBeLeafRwArg(oi, 1n)) : null)));
  if (al_truthy(wk)) {
    return [c, tv, mv, wk];
  } else {
    return null;
  }
}

/**
 * (R1bt) Constant-BigInt tag-6 non-fixnum branch fold at block hn: any `(br c T F)` where `c` is
 * `(l.eq (l.and (l.or _ wk | wk) 7) 0)` and `wk = (l.val.bits kn)` for an immutable out-of-fixnum module BigInt
 * constant `kn` (`bigs[sym]`) is unconditionally false (tag 6 sets bits 1..2), so `hn` folds to `(jump F)`.
 */
export function xaBeLeafRwR1bt(ref: unknown, hn: unknown): unknown {
  const bigs = (ref.get("bigs") ?? null);
  const hb = ((mapp(bigs) && (al_len(bigs) > 0n)) ? xaBeLeafRwBlk(ref, hn) : null);
  const ta = (
    (al_truthy(hb) && al_equal(xaBeLeafRwTop(hb), "br"))
      ? xaAirTermArgs(xaBeLeafRbTerm(hb))
      : null
  );
  const c = (al_truthy(ta) ? xaBeLeafRwVname(head(ta)) : null);
  const m = (al_truthy(c) ? xaBeLeafRwR1btMatch(ref, bigs, c) : null);
  if ((m === null)) {
    return sym("fail");
  } else {
    const r1 = xaBeLeafRwSetTerm(ref, hn, xaAirMkTerm("jump", [nth(2n, ta)], null, null));
    const r2 = xaBeLeafRwPrune(r1);
    const r3 = xaBeLeafRwSweep(r2, tail(m));
    return xaBeLeafRwDirty(xaBeLeafRwLog(r3, [sym("r1bt"), hn, head(m)]));
  }
}

export function xaBeLeafRwR1btMatch(ref: unknown, bigs: unknown, c: unknown): unknown {
  const ci = xaBeLeafRwDop(ref, c, "l.eq");
  const tv = ((ci === null) ? null : (al_truthy(xaBeLeafRwImmP(xaBeLeafRwArg(ci, 1n), 0n)) ? xaBeLeafRwVname(xaBeLeafRwArg(ci, 0n)) : (al_truthy(xaBeLeafRwImmP(xaBeLeafRwArg(ci, 0n), 0n)) ? xaBeLeafRwVname(xaBeLeafRwArg(ci, 1n)) : null)));
  const ti = xaBeLeafRwDop(ref, tv, "l.and");
  const mv = ((ti === null) ? null : (al_truthy(xaBeLeafRwImmP(xaBeLeafRwArg(ti, 1n), 7n)) ? xaBeLeafRwVname(xaBeLeafRwArg(ti, 0n)) : (al_truthy(xaBeLeafRwImmP(xaBeLeafRwArg(ti, 0n), 7n)) ? xaBeLeafRwVname(xaBeLeafRwArg(ti, 1n)) : null)));
  const oi = xaBeLeafRwDop(ref, mv, "l.or");
  const hit = ((mv === null) ? null : (al_truthy(xaBeLeafRwR1btWord(ref, bigs, mv)) ? cons(mv, xaBeLeafRwR1btWord(ref, bigs, mv)) : ((al_truthy(oi) &&
    al_truthy(xaBeLeafRwR1btWord(ref, bigs, xaBeLeafRwVname(xaBeLeafRwArg(oi, 0n))))) ? cons(
    xaBeLeafRwVname(xaBeLeafRwArg(oi, 0n)),
    xaBeLeafRwR1btWord(ref, bigs, xaBeLeafRwVname(xaBeLeafRwArg(oi, 0n)))
  ) : ((al_truthy(oi) &&
    al_truthy(xaBeLeafRwR1btWord(ref, bigs, xaBeLeafRwVname(xaBeLeafRwArg(oi, 1n))))) ? cons(
    xaBeLeafRwVname(xaBeLeafRwArg(oi, 1n)),
    xaBeLeafRwR1btWord(ref, bigs, xaBeLeafRwVname(xaBeLeafRwArg(oi, 1n)))
  ) : null))));
  if (al_truthy(hit)) {
    return cons(tail(tail(hit)), [c, tv, mv, head(hit), head(tail(hit))]);
  } else {
    return null;
  }
}

export function xaBeLeafRwR1btWord(ref: unknown, bigs: unknown, w: unknown): unknown {
  const wi = xaBeLeafRwDop(ref, w, "l.val.bits");
  const kn = (al_truthy(wi) ? xaBeLeafRwVname(xaBeLeafRwArg(wi, 0n)) : null);
  const sym_2 = (al_truthy(kn) ? xaBeLeafRwR1bBigSym(ref, bigs, kn) : null);
  if (al_truthy(sym_2)) {
    return cons(kn, sym_2);
  } else {
    return null;
  }
}

/**
 * (R2) Invariant I1 sandbox fold at the `br` of block bn: ONLY `(l.tc.load i64 sandbox) == 2 -> false` and
 * `!= 2 -> true` (never `== 0`, `== 3`, or a bare value use), deleting the compare and, when its only use was that
 * compare, the then-dead `l.tc.load`.
 */
export function xaBeLeafRwR2(ref: unknown, bn: unknown): unknown {
  const b = xaBeLeafRwBlk(ref, bn);
  const ta = ((al_truthy(b) && al_equal(xaBeLeafRwTop(b), "br")) ? xaAirTermArgs(xaBeLeafRbTerm(b)) : null);
  const cn = (al_truthy(ta) ? xaBeLeafRwVname(head(ta)) : null);
  const ci = (al_truthy(cn) ? xaBeLeafRwDinst(ref, cn) : null);
  const cop = (al_truthy(ci) ? xaBeLeafRwOp(ci) : "");
  const tn = (al_truthy(ci) ? xaBeLeafRwSbOperand(ref, ci) : null);
  if (((tn === null) ||
    (!(al_equal(cop, "l.eq") || al_equal(cop, "l.ne"))) ||
    (!(xaBeLeafRwNuses(ref, cn) === 1n)))) {
    return sym("fail");
  } else {
    const keep = (al_equal(cop, "l.eq") ? nth(2n, ta) : nth(1n, ta));
    const r1 = xaBeLeafRwSetTerm(ref, bn, xaAirMkTerm("jump", [keep], xaAirTermSrc(xaBeLeafRbTerm(b)), null));
    const r2 = xaBeLeafRwDelDef(r1, cn, sym("r2"));
    const r3 = ((xaBeLeafRwNuses(r2, tn) === 0n) ? xaBeLeafRwDelDef(r2, tn, sym("r2")) : r2);
    return xaBeLeafRwDirty(xaBeLeafRwPrune(xaBeLeafRwLog(r3, [sym("r2"), bn])));
  }
}

/**
 * (R2z) Invariant I1 sandbox fold on a zext'd compare `z = (l.zext i64 (l.eq|l.ne (l.tc.load i64 sandbox) 2))`
 * (emitted by `-O2` loop versioning): `== 2 -> 0`, `!= 2 -> 1`, deleting z, the compare, and the then-dead `l.tc.load`.
 */
export function xaBeLeafRwR2z(ref: unknown, zn: unknown): unknown {
  const zi = xaBeLeafRwDop(ref, zn, "l.zext");
  const zas = (al_truthy(zi) ? xaAirInstArgs(zi) : null);
  const cn = (
    (al_truthy(zi) &&
      al_equal(xaBeLeafRwDty(zi), "i64") &&
      (xaListLen(zas) === 2n) &&
      pairp(head(zas)) &&
      al_eq(head(head(zas)), sym("imm-type")) &&
      al_equal(al_str(nth(1n, head(zas))), "i64"))
      ? xaBeLeafRwVname(nth(1n, zas))
      : null
  );
  const ci = (al_truthy(cn) ? xaBeLeafRwDinst(ref, cn) : null);
  const cop = (al_truthy(ci) ? xaBeLeafRwOp(ci) : "");
  const tn = (al_truthy(ci) ? xaBeLeafRwSbOperand(ref, ci) : null);
  if (((tn === null) ||
    (!(al_equal(cop, "l.eq") || al_equal(cop, "l.ne"))) ||
    (!(xaBeLeafRwNuses(ref, cn) === 1n)))) {
    return sym("fail");
  } else {
    const imm = [sym("imm-i"), (al_equal(cop, "l.eq") ? 0n : 1n)];
    const r1 = xaBeLeafRwDelDef(xaBeLeafRwSubst(ref, zn, imm), zn, sym("r2"));
    const r2 = xaBeLeafRwDelDef(r1, cn, sym("r2"));
    const r3 = ((xaBeLeafRwNuses(r2, tn) === 0n) ? xaBeLeafRwDelDef(r2, tn, sym("r2")) : r2);
    return xaBeLeafRwDirty(xaBeLeafRwLog(r3, [sym("r2z"), zn]));
  }
}

/** Name of the `(l.tc.load (type i64) (sym sandbox))` operand of compare ci against the immediate 2, else nil. */
export function xaBeLeafRwSbOperand(ref: unknown, ci: unknown): unknown {
  const as = xaAirInstArgs(ci);
  const a = (pairp(as) ? head(as) : null);
  const b = ((pairp(as) && pairp(tail(as))) ? nth(1n, as) : null);
  const vn = ((al_truthy(xaBeLeafRwVname(a)) && al_equal(b, [sym("imm-i"), 2n])) ? xaBeLeafRwVname(a) : ((al_truthy(xaBeLeafRwVname(b)) && al_equal(a, [sym("imm-i"), 2n])) ? xaBeLeafRwVname(b) : null));
  const ti = (al_truthy(vn) ? xaBeLeafRwDinst(ref, vn) : null);
  if ((al_truthy(ti) && al_equal(xaBeLeafRwOp(ti), "l.tc.load") && al_truthy(xaBeLeafRwSbLoadP(ti)))) {
    return vn;
  } else {
    return null;
  }
}

export function xaBeLeafRwSbLoadP(ti: unknown): unknown {
  const as = xaAirInstArgs(ti);
  return (
    al_equal(xaBeLeafRwDty(ti), "i64") &&
    (
      al_bool((xaListLen(as) === 2n)) &&
      (
        pairp(head(as)) &&
        (
          al_eq(head(head(as)), sym("imm-type")) &&
          (
            al_equal(al_str(nth(1n, head(as))), "i64") &&
            (
              pairp(nth(1n, as)) &&
              (al_eq(head(nth(1n, as)), sym("imm-sym")) && al_equal(al_str(nth(1n, nth(1n, as))), "sandbox"))
            )
          )
        )
      )
    )
  );
}

/**
 * Positive purity whitelist (Sol R1 A2): the ONLY opcodes R10 and the transaction sweeps may delete once dead, and the
 * only ones the Section 3.4 (b) effect trace omits. An opcode is pure only when it is listed here AND the AIR operation
 * table (`xa-air-op-info`) gives it a zero effect mask, so an opcode whose AIR semantics allocate, read, write, trap,
 * divide or synchronize (`l.xadd`, `l.cas`, `l.alloc.fill`, `l.sys`, `l.fence`, ...) and every unknown or future opcode
 * is effectful. FP ops (status flags), `l.cvt.*` and `l.bitcast` stay effectful by design although their mask is 0.
 */
export function xaBeLeafRwPureOpP(op: unknown): unknown {
  return (
    al_truthy((
      al_equal(op, "h.const")
        ? true
        : (al_equal(op, "l.tag") ? true : (al_equal(op, "l.popcnt") ? true : xaBeLeafRwPreOpP(op)))
    ))
      ? (() => {
        const oi = xaAirOpInfo(op);
        return (pairp(oi) && al_equal(nth(4n, oi), 0n));
      })()
      : null
  );
}

/**
 * Conservative effect classifier of the independent replay effect accounting (Section 3.4 (b)): every opcode outside
 * the purity whitelist is traced (allocation, memory, TC, calls, divisions, FP, atomics, syscalls, unknown ops).
 */
export function xaBeLeafRwEffectOpP(op: unknown): unknown {
  return al_bool((!al_truthy(xaBeLeafRwPureOpP(op))));
}

/** True when ins is a pure instruction R10 may delete once dead (never an effect-traced op or a trap). */
export function xaBeLeafRwPureP(ins: unknown): unknown {
  return xaBeLeafRwPureOpP(xaBeLeafRwOp(ins));
}

/**
 * (R10) Delete the pure instruction defining nm when none of its destinations has a remaining use (O(1) `defm`/`uc`
 * lookup plus O(I) instruction-list prefix rebuild via `del-def`). Preserves live values, CFG edges, and dominance
 * (`an` stays valid); cached `tch` stays a conservative over-approximation (deleting a dead pure non-PRE `h.const` can
 * leave a stale positive bit that only declines a subsequent R8 until round reset/invalidation, never falsely allows one).
 */
export function xaBeLeafRwR10(ref: unknown, nm: unknown): unknown {
  const ins = xaBeLeafRwDinst(ref, nm);
  if (((ins === null) ||
    (!al_truthy(xaBeLeafRwPureP(ins))) ||
    (!(al_truthy(xaBeLeafRwAllDeadP(ref, xaBeX64LeafNames(xaAirInstDsts(ins), null))))))) {
    return sym("fail");
  } else {
    return xaBeLeafRwDelDef(ref, nm, sym("r10"));
  }
}

export function xaBeLeafRwAllDeadP(ref: unknown, ns: unknown): unknown {
  if ((ns === null)) {
    return true;
  } else if ((xaBeLeafRwNuses(ref, head(ns)) === 0n)) {
    return xaBeLeafRwAllDeadP(ref, tail(ns));
  } else {
    return null;
  }
}

/**
 * (R10p) Prune unused parameter j of non-entry block bn together with the matching argument of EVERY incoming CFG
 * reference, touching only predecessor blocks in `preds[bn]` (work scales with target parameter width plus the total
 * inspected predecessor terminator and operand size, including multi-arm switches, not the whole CFG). Preserves
 * live values, CFG edges, dominance, and conservative `an`/`tch`.
 * (R10s) Substitute and remove all block parameters of non-entry block `bn` when it has exactly one incoming edge
 * `(pbn slot args)` with `pbn != bn` (so `pbn` strictly dominates `bn` and every `args[j]` dominates all uses of `ps[j]`).
 */
export function xaBeLeafRwR10s(ref: unknown, bn: unknown): unknown {
  const b = xaBeLeafRwBlk(ref, bn);
  const ps = (al_truthy(b) ? xaBeLeafRbParams(b) : null);
  const rs = (
    (al_truthy(ps) && (!(al_equal(bn, head((ref.get("order") ?? null))))))
      ? xaBeLeafRwRefsTo(ref, bn)
      : null
  );
  if ((!(pairp(rs) &&
    (tail(rs) === null) &&
    (!(al_equal(nth(0n, head(rs)), bn))) &&
    (xaListLen(nth(2n, head(rs))) === xaListLen(ps))))) {
    return sym("fail");
  } else {
    const pbn = nth(0n, head(rs));
    const as = nth(2n, head(rs));
    const r1 = xaBeLeafRwR10sSubst(ref, ps, as);
    const r2 = (
      al_eq(r1, sym("fail"))
        ? sym("fail")
        : xaBeLeafRwR10sDrop(r1, pbn, bn, al_wrap((xaListLen(ps) - 1n)))
    );
    if (al_eq(r2, sym("fail"))) {
      return sym("fail");
    } else {
      return xaBeLeafRwDirty(xaBeLeafRwLog(r2, [sym("r10s"), bn]));
    }
  }
}

/**
 * Substitute each parameter of ps by its argument in as, checking and threading return provenance (`rp`) step by step
 * as `xa-be-leaf-rw-r10m-subst` does: 'fail when a parameter's `rp` differs from its `var` argument's current one (so
 * a kept unsigned `u64` join of R3 is never merged into its signed word, and one argument feeding two parameters of
 * different `rp` fails at the second) or when a parameter with `rp` receives an immediate; otherwise the parameter's
 * `rp` and `vb` marks carry over to the argument and the parameter's own `rp` entry is dropped.
 */
export function xaBeLeafRwR10sSubst(ref: unknown, ps: unknown, as: unknown): unknown {
  if (((ps === null) || (as === null))) {
    return ref;
  } else {
    const pn = xaAirVParamName(head(ps));
    const an = xaBeLeafRwVname(head(as));
    const rp = (mapp((ref.get("rp") ?? null)) ? (ref.get("rp") ?? null) : new Map());
    const vb = (((ref.get("vb") ?? null) === null) ? new Map() : (ref.get("vb") ?? null));
    const prp = (rp.has(pn) ? (rp.get(pn) ?? null) : null);
    const arp = ((al_truthy(an) && rp.has(an)) ? (rp.get(an) ?? null) : null);
    if (((al_truthy(prp) && (an === null)) ||
      (al_truthy(prp) && al_truthy(arp) && (!(al_eq(prp, arp)))))) {
      return sym("fail");
    } else {
      const r1 = xaBeLeafRwSubst(ref, pn, head(as));
      const m1 = (al_truthy(prp) ? mapDel(((arp === null) ? mapPut(rp, an, prp) : rp), pn) : rp);
      const r2 = mapPut(r1, "rp", m1);
      const r3 = ((al_truthy(an) && vb.has(pn)) ? mapPut(r2, "vb", mapPut(vb, an, true)) : r2);
      return xaBeLeafRwR10sSubst(r3, tail(ps), tail(as));
    }
  }
}

export function xaBeLeafRwR10sDrop(ref: unknown, pbn: unknown, bn: unknown, j: unknown): unknown {
  if ((j < 0n)) {
    return ref;
  } else {
    const b = xaBeLeafRwBlk(ref, bn);
    return xaBeLeafRwR10sDrop(xaBeLeafRwDropArgRefs(xaBeLeafRwPutBlk(ref, xaBeLeafRbMk(bn, xaBeLeafRwDropNth(xaBeLeafRbParams(b), j), xaBeLeafRbInsts(b), xaBeLeafRbTerm(b), xaBeLeafRbAttrs(b))), [pbn], bn, j), pbn, bn, al_wrap((j - 1n)));
  }
}

export function xaBeLeafRwR10p(ref: unknown, bn: unknown, j: unknown): unknown {
  const b = xaBeLeafRwBlk(ref, bn);
  const ps = (al_truthy(b) ? xaBeLeafRbParams(b) : null);
  const pn = ((al_truthy(ps) && (j < xaListLen(ps))) ? xaAirVParamName(nth(j, ps)) : null);
  if (((pn === null) ||
    al_equal(bn, head((ref.get("order") ?? null))) ||
    (!(xaBeLeafRwNuses(ref, pn) === 0n)))) {
    return sym("fail");
  } else {
    const pr = (ref.get("preds") ?? null);
    const pns = (pr.has(bn) ? mapKeys((pr.get(bn) ?? null)) : null);
    return xaBeLeafRwLog(xaBeLeafRwDropArgRefs(xaBeLeafRwPutBlk(ref, xaBeLeafRbMk(bn, xaBeLeafRwDropNth(ps, j), xaBeLeafRbInsts(b), xaBeLeafRbTerm(b), xaBeLeafRbAttrs(b))), pns, bn, j), [sym("r10p"), bn, pn]);
  }
}

export function xaBeLeafRwDropNth(xs: unknown, j: unknown): unknown {
  return xaBeLeafRwDropNthAcc(xs, j, null);
}

export function xaBeLeafRwDropNthAcc(xs: unknown, j: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else if ((j === 0n)) {
    return xaRevPrepend(acc, tail(xs));
  } else {
    return xaBeLeafRwDropNthAcc(tail(xs), al_wrap((j - 1n)), cons(head(xs), acc));
  }
}

export function xaBeLeafRwDropArgRefs(ref: unknown, names: unknown, bn: unknown, j: unknown): unknown {
  if ((names === null)) {
    return ref;
  } else {
    const tm = xaBeLeafRbTerm(xaBeLeafRwBlk(ref, head(names)));
    return xaBeLeafRwDropArgRefs(xaBeLeafRwSetTerm(ref, head(names), xaAirMkTerm(
      xaAirTermOp(tm),
      xaBeLeafRwDropArgOps(xaAirTermArgs(tm), bn, j),
      xaAirTermSrc(tm),
      xaAirTermAttrs(tm)
    )), tail(names), bn, j);
  }
}

export function xaBeLeafRwDropArgOps(os: unknown, bn: unknown, j: unknown): unknown {
  return xaBeLeafRwDropArgAcc(os, bn, j, null);
}

export function xaBeLeafRwDropArgAcc(os: unknown, bn: unknown, j: unknown, acc: unknown): unknown {
  if ((os === null)) {
    return reverse(acc);
  } else if ((pairp(head(os)) && al_eq(head(head(os)), sym("blk-ref")) && al_equal(nth(1n, head(os)), bn))) {
    return xaBeLeafRwDropArgAcc(tail(os), bn, j, cons([sym("blk-ref"), bn, xaBeLeafRwDropNth(nth(2n, head(os)), j)], acc));
  } else if ((pairp(head(os)) &&
    al_eq(head(head(os)), sym("sw-arm")) &&
    pairp(nth(2n, head(os))) &&
    al_equal(nth(1n, nth(2n, head(os))), bn))) {
    return xaBeLeafRwDropArgAcc(tail(os), bn, j, cons(
      [
        sym("sw-arm"),
        nth(1n, head(os)),
        [sym("blk-ref"), bn, xaBeLeafRwDropNth(nth(2n, nth(2n, head(os))), j)]
      ],
      acc
    ));
  } else {
    return xaBeLeafRwDropArgAcc(tail(os), bn, j, cons(head(os), acc));
  }
}

/**
 * (R10m) Merge non-cold single-predecessor jump successor `tgt` into non-cold block `pn` when `pn` ends in
 * `(jump tgt args)` (all block-arg values are `var`s so R6/R9 operand forms stay intact, `tgt != pn`, `tgt != entry`,
 * `tgt` is non-cold and not a `trap` block, and `tgt`'s sole incoming CFG reference is `pn` slot 0). Eliminates
 * trivial straight-line jump chains left behind by folded fixnum/FFI/sandbox guards before the post-unbox block cap.
 */
export function xaBeLeafRwR10m(ref: unknown, pn: unknown): unknown {
  const pb = xaBeLeafRwBlk(ref, pn);
  const ta = (
    (al_truthy(pb) && (!al_truthy(xaBeLeafRwColdP(pb))) && al_equal(xaBeLeafRwTop(pb), "jump"))
      ? xaAirTermArgs(xaBeLeafRbTerm(pb))
      : null
  );
  const bref = ((pairp(ta) && pairp(head(ta)) && al_eq(head(head(ta)), sym("blk-ref"))) ? head(ta) : null);
  const tgt = (al_truthy(bref) ? nth(1n, bref) : null);
  const jargs = (al_truthy(bref) ? nth(2n, bref) : null);
  const tb = (
    (al_truthy(tgt) &&
      (!(al_equal(tgt, pn))) &&
      (!(al_equal(tgt, head((ref.get("order") ?? null))))))
      ? xaBeLeafRwBlk(ref, tgt)
      : null
  );
  const rs = (al_truthy(tb) ? xaBeLeafRwRefsTo(ref, tgt) : null);
  const tps = (al_truthy(tb) ? xaBeLeafRbParams(tb) : null);
  const cv = (ref.get("conv") ?? null);
  if ((!(al_truthy(tb) &&
    (!al_truthy(xaBeLeafRwColdP(tb))) &&
    (!(al_equal(xaBeLeafRwTop(tb), "trap"))) &&
    (!(mapp(cv) && (cv.has(pn) || cv.has(tgt)))) &&
    pairp(rs) &&
    (tail(rs) === null) &&
    al_equal(nth(0n, head(rs)), pn) &&
    (nth(1n, head(rs)) === 0n) &&
    (xaListLen(tps) === xaListLen(jargs)) &&
    al_truthy(xaBeLeafRwAllVarsP(jargs)) &&
    (!(al_truthy(xaBeLeafRwNamesAnyP(jargs, xaBeX64LeafNames(tps, null)))))))) {
    return sym("fail");
  } else {
    const r1 = xaBeLeafRwR10mSubst(ref, tps, jargs);
    if (al_eq(r1, sym("fail"))) {
      return sym("fail");
    } else {
      const pb1 = xaBeLeafRwBlk(r1, pn);
      const tb1 = xaBeLeafRwBlk(r1, tgt);
      const mb = xaBeLeafRbMk(pn, xaBeLeafRbParams(pb1), xaAppendFast(xaBeLeafRbInsts(pb1), xaBeLeafRbInsts(tb1)), xaBeLeafRbTerm(tb1), xaBeLeafRbAttrs(pb1));
      const r2 = mapPut(xaBeLeafRwPutBlk(xaBeLeafRwDelBlk(r1, tgt), mb), "order", xaBeLeafRwListRm((r1.get("order") ?? null), tgt));
      const ex = (r1.get("r8ncro-excl") ?? null);
      const r3 = (
        (mapp(ex) && al_truthy((ex.get(tgt) ?? null)))
          ? mapPut(r2, "r8ncro-excl", mapPut(mapPut(ex, tgt, null), pn, true))
          : r2
      );
      return xaBeLeafRwDirty(xaBeLeafRwLog(r3, [sym("r10m"), pn, tgt]));
    }
  }
}

/** True when every operand in os is a `(var nm)`. */
export function xaBeLeafRwAllVarsP(os: unknown): unknown {
  if ((os === null)) {
    return true;
  } else if (al_truthy(xaBeLeafRwVname(head(os)))) {
    return xaBeLeafRwAllVarsP(tail(os));
  } else {
    return null;
  }
}

/** Substitute merged block parameters `tps` with their single-edge `var` arguments `jargs`, propagating `vb`/`rp`. */
export function xaBeLeafRwR10mSubst(ref: unknown, tps: unknown, jargs: unknown): unknown {
  if ((tps === null)) {
    return ref;
  } else {
    const pnm = head(head(tps));
    const anm = xaBeLeafRwVname(head(jargs));
    const rp = (ref.get("rp") ?? null);
    const vb = (((ref.get("vb") ?? null) === null) ? new Map() : (ref.get("vb") ?? null));
    const prp = ((al_truthy(rp) && rp.has(pnm)) ? (rp.get(pnm) ?? null) : null);
    const arp = ((al_truthy(rp) && rp.has(anm)) ? (rp.get(anm) ?? null) : null);
    if ((al_truthy(prp) && al_truthy(arp) && (!(al_eq(prp, arp))))) {
      return sym("fail");
    } else {
      const r1 = xaBeLeafRwSubst(ref, pnm, head(jargs));
      const r2 = (al_truthy(prp) ? mapPut(r1, "rp", mapDel(mapPut((r1.get("rp") ?? null), anm, prp), pnm)) : r1);
      const r3 = (vb.has(pnm) ? mapPut(r2, "vb", mapPut(vb, anm, true)) : r2);
      return xaBeLeafRwR10mSubst(r3, tail(tps), tail(jargs));
    }
  }
}

/**
 * R8 footprint (Theorem 2 dead cold-boxing, Sol R1 A3, Sol R2-M1; Sections 3.4-3.5), checked over the WHOLE block:
 * only PRE_OPS instructions and dead boxing (a fresh `l.alloc`, an `l.store` whose DESTINATION operand is such a box and
 * whose type, offset and value operands name no box, an `l.tag` of a box) precede the single slow `call.rt`, which MUST
 * be the block's LAST instruction, immediately before its `ret` / `jump` / `br` / `trap` terminator: no instruction,
 * not even a pure one, follows the call. A block without a call must end in `trap`. Every box and tagged box stays
 * private: read only by instructions of the block (its stores as their destination, its tag, the terminal call), never
 * by a terminator or another block. Returns t or nil.
 */
export function xaBeLeafRwR8BodyOkP(ref: unknown, b: unknown): unknown {
  const r = xaBeLeafRwR8Scan(xaBeLeafRbInsts(b), null, null, null, null);
  return (
    (!(al_eq(r, sym("fail"))))
      ? (
        al_truthy((
          al_truthy(nth(0n, r))
            ? xaBeX64LeafInP(xaBeLeafRwTop(b), ["ret", "jump", "br", "trap"])
            : al_equal(xaBeLeafRwTop(b), "trap")
        ))
          ? (
            al_truthy(xaBeLeafRwR8PrivateP(ref, xaBeLeafRbName(b), xaAppendFast(nth(1n, r), nth(2n, r))))
              ? xaBeLeafRwLocalNamesP(ref, xaBeLeafRbName(b), nth(3n, r))
              : null
          )
          : null
      )
      : null
  );
}

/** Scan state `(call-p boxes tags consts)` after instructions is, or 'fail (a second call, or any instruction after the call). */
export function xaBeLeafRwR8Scan(is: unknown, callP: unknown, boxes: unknown, tags: unknown, consts: unknown): unknown {
  if ((is === null)) {
    return [callP, boxes, tags, consts];
  } else {
    const i = head(is);
    const op = xaBeLeafRwOp(i);
    const as = xaAirInstArgs(i);
    const bt = xaAppendFast(boxes, tags);
    if (al_truthy(callP)) {
      return sym("fail");
    } else if (al_equal(op, "call.rt")) {
      return xaBeLeafRwR8Scan(tail(is), true, boxes, tags, consts);
    } else if (al_truthy(xaBeLeafRwPreInstP(i))) {
      if (al_truthy(xaBeLeafRwNamesAnyP(as, bt))) {
        return sym("fail");
      } else {
        return xaBeLeafRwR8Scan(tail(is), null, boxes, tags, consts);
      }
    } else if ((al_equal(op, "h.const") && al_truthy(xaBeLeafRwD0(i)))) {
      return xaBeLeafRwR8Scan(tail(is), null, boxes, tags, cons(xaBeLeafRwD0(i), consts));
    } else if ((al_equal(op, "l.alloc") &&
      (!(al_truthy(xaBeLeafRwNamesAnyP(as, bt)))) &&
      al_truthy(xaBeLeafRwD0(i)))) {
      return xaBeLeafRwR8Scan(tail(is), null, cons(xaBeLeafRwD0(i), boxes), tags, consts);
    } else if ((al_equal(op, "l.store") &&
      (xaListLen(as) === 4n) &&
      al_truthy(xaBeLeafRwVname(nth(1n, as))) &&
      al_truthy(member(xaBeLeafRwVname(nth(1n, as)), boxes)) &&
      (!(al_truthy(xaBeLeafRwNamesAnyP([nth(0n, as), nth(2n, as), nth(3n, as)], bt)))))) {
      return xaBeLeafRwR8Scan(tail(is), null, boxes, tags, consts);
    } else if ((al_equal(op, "l.tag") &&
      (xaListLen(as) === 2n) &&
      al_truthy(xaBeLeafRwVname(head(as))) &&
      al_truthy(member(xaBeLeafRwVname(head(as)), boxes)) &&
      (!(al_truthy(xaBeLeafRwNamesAnyP(tail(as), bt)))) &&
      al_truthy(xaBeLeafRwD0(i)))) {
      return xaBeLeafRwR8Scan(tail(is), null, boxes, cons(xaBeLeafRwD0(i), tags), consts);
    } else {
      return sym("fail");
    }
  }
}

/** True when some operand of os reads a name of ns. */
export function xaBeLeafRwNamesAnyP(os: unknown, ns: unknown): unknown {
  if ((ns === null)) {
    return null;
  } else if ((xaBeLeafRwCountOps(os, head(ns), 0n) > 0n)) {
    return true;
  } else {
    return xaBeLeafRwNamesAnyP(os, tail(ns));
  }
}

/** True when every read of every name of ns is an instruction of block bn (no terminator, no other block). */
export function xaBeLeafRwR8PrivateP(ref: unknown, bn: unknown, ns: unknown): unknown {
  if ((ns === null)) {
    return true;
  } else if (al_truthy(xaBeLeafRwR8SitesInP(xaBeLeafRwSites(ref, head(ns)), bn))) {
    return xaBeLeafRwR8PrivateP(ref, bn, tail(ns));
  } else {
    return null;
  }
}

export function xaBeLeafRwR8SitesInP(ss: unknown, bn: unknown): unknown {
  if ((ss === null)) {
    return true;
  } else if ((al_equal(nth(0n, head(ss)), bn) && al_eq(nth(1n, head(ss)), sym("inst")))) {
    return xaBeLeafRwR8SitesInP(tail(ss), bn);
  } else {
    return null;
  }
}

/**
 * (R8) Rewrite the reachable `("cold")` or trap block bn with `touched-effect[bn] == false` (strictly inside PRE)
 * from its entry to the single terminator `(trap "leaf_bail")`, dropping dead boxing (pruning unreachable blocks via
 * a CFG walk on success). Checks body shape FIRST before computing/reading conservative cached `tch`. Within a round,
 * keeps `an` and over-approximating `tch`, marking `"tch-stale"` when `bn` had outgoing edges so any later `R8` in the
 * same round hitting a positive `tch` entry refreshes `tch` once (reusing cached `an`, zero extra `iv-analyze`).
 */
export function xaBeLeafRwR8(ref: unknown, bn: unknown): unknown {
  const b = xaBeLeafRwBlk(ref, bn);
  if (((b === null) ||
    al_truthy(xaBeLeafRwBailTermP(xaBeLeafRbTerm(b))) ||
    (!(al_truthy(xaBeLeafRwColdP(b)) || al_equal(xaBeLeafRwTop(b), "trap"))) ||
    (!(al_truthy(xaBeLeafRwR8BodyOkP(ref, b)))))) {
    return sym("fail");
  } else {
    const rt0 = xaBeLeafRwTouchedRes(ref);
    const rt = (
      (tail(rt0).has(bn) && al_truthy((head(rt0).get("tch-stale") ?? null)))
        ? xaBeLeafRwTouchedRes(mapPut(mapPut(head(rt0), "tch", null), "tch-stale", null))
        : rt0
    );
    const ref1 = head(rt);
    const tch = tail(rt);
    if (tch.has(bn)) {
      return sym("fail");
    } else {
      const hadOut = pairp(xaBeLeafIvTermRefs(xaBeLeafRbTerm(b)));
      const r2 = xaBeLeafRwPrune(xaBeLeafRwLog(xaBeLeafRwPutBlk(ref1, xaBeLeafRbMk(bn, xaBeLeafRbParams(b), null, xaBeLeafRwBailTerm(), xaBeLeafRbAttrs(b))), [sym("r8"), bn]));
      if (al_truthy(hadOut)) {
        return mapPut(r2, "tch-stale", true);
      } else {
        return r2;
      }
    }
  }
}

/** True when ref has at least one reachable block ending in `ret`. */
export function xaBeLeafRwHasRetP(ref: unknown): unknown {
  return xaBeLeafRwHasRetNs(ref, (ref.get("order") ?? null));
}

export function xaBeLeafRwHasRetNs(ref: unknown, ns: unknown): unknown {
  if ((ns === null)) {
    return null;
  } else if (al_equal(xaBeLeafRwTop(xaBeLeafRwBlk(ref, head(ns))), "ret")) {
    return true;
  } else {
    return xaBeLeafRwHasRetNs(ref, tail(ns));
  }
}

/** True when block b contains at least one instruction not admitted by `xa-be-leaf-ub-inst-ok-an-p` or ends in a non-bail trap. */
export function xaBeLeafRwHasIrredP(ref: unknown, b: unknown): unknown {
  return (
    (al_equal(xaBeLeafRwTop(b), "trap") && (!al_truthy(xaBeLeafRwBailTermP(xaBeLeafRbTerm(b)))))
      ? true
      : (
        (al_truthy((ref.get("has-alloca") ?? null)) || (!((ref.get("ro") ?? null) === null)))
          ? (() => {
            const ra = xaBeLeafRwAn(ref);
            return xaBeLeafRwAnyIrredIs(head(ra), tail(ra), xaBeLeafRbName(b), xaBeLeafRbInsts(b));
          })()
          : xaBeLeafRwAnyIrredIs(ref, sym("fail"), xaBeLeafRbName(b), xaBeLeafRbInsts(b))
      )
  );
}

export function xaBeLeafRwAnyIrredIs(ref: unknown, an: unknown, bn: unknown, is: unknown): unknown {
  if ((is === null)) {
    return null;
  } else if (al_truthy((() => {
    const i = head(is);
    const a0 = (al_equal(xaBeLeafRwOp(i), "h.const") ? xaBeLeafRwArg(i, 0n) : null);
    return (
      al_bool((!(al_truthy(xaBeLeafUbInstOkAnP(ref, an, bn, i))))) &&
      al_bool((!(pairp(a0) && (al_eq(head(a0), sym("imm-nil")) || al_eq(head(a0), sym("imm-t"))))))
    );
  })())) {
    return true;
  } else {
    return xaBeLeafRwAnyIrredIs(ref, an, bn, tail(is));
  }
}

/**
 * (R8nc) Late Theorem-2 bailout of a non-entry (possibly non-cold) block bn strictly inside PRE (`touched-effect[bn] == false`):
 * replaces the whole block from its entry by `(trap "leaf_bail")` (zero instructions of bn execute before bailout), prunes
 * unreachable blocks, and requires at least one `ret` block to remain reachable so no degenerate all-bailout leaf is ever emitted.
 */
export function xaBeLeafRwR8nc(ref: unknown, bn: unknown): unknown {
  const ord = (ref.get("order") ?? null);
  const b = ((pairp(ord) && (!(al_equal(bn, head(ord))))) ? xaBeLeafRwBlk(ref, bn) : null);
  if (((b === null) || al_truthy(xaBeLeafRwBailTermP(xaBeLeafRbTerm(b))))) {
    return sym("fail");
  } else {
    const rt0 = xaBeLeafRwTouchedRes(ref);
    const rt = (
      (tail(rt0).has(bn) && al_truthy((head(rt0).get("tch-stale") ?? null)))
        ? xaBeLeafRwTouchedRes(mapPut(mapPut(head(rt0), "tch", null), "tch-stale", null))
        : rt0
    );
    const ref1 = head(rt);
    const tch = tail(rt);
    if (tch.has(bn)) {
      return sym("fail");
    } else {
      const hadOut = pairp(xaBeLeafIvTermRefs(xaBeLeafRbTerm(b)));
      const r2 = xaBeLeafRwPrune(xaBeLeafRwLog(xaBeLeafRwPutBlk(ref1, xaBeLeafRbMk(bn, xaBeLeafRbParams(b), null, xaBeLeafRwBailTerm(), xaBeLeafRbAttrs(b))), [sym("r8"), bn]));
      if ((!al_truthy(xaBeLeafRwHasRetP(r2)))) {
        return sym("fail");
      } else if (al_truthy(hadOut)) {
        return mapPut(r2, "tch-stale", true);
      } else {
        return r2;
      }
    }
  }
}

/**
 * (R8edge) PRE-edge bailout on `br` terminator arm `slot` (1 or 2) of block `bn`: requires `touched[bn] == false` AND
 * `nonpre-blk[bn] == false` (zero memory/call/FP/unwitnessed-div effects on any path through the end of `bn`), redirects
 * arm `slot` to a fresh cold `(trap "leaf_bail")` block `<bn>_eb<slot>`, prunes dead blocks, and keeps >= 1 reachable `ret`.
 */
export function xaBeLeafRwR8edge(ref: unknown, bn: unknown, slot: unknown): unknown {
  const b = xaBeLeafRwBlk(ref, bn);
  const tm = (al_truthy(b) ? xaBeLeafRbTerm(b) : null);
  const ta = ((al_truthy(b) && al_equal(xaBeLeafRwTop(b), "br")) ? xaAirTermArgs(tm) : null);
  const ok0 = (
    al_truthy(b)
      ? ((al_bool((slot === 1n)) || al_bool((slot === 2n))) && al_bool((xaListLen(ta) === 3n)))
      : null
  );
  const tgt = (al_truthy(ok0) ? nth(1n, nth(slot, ta)) : null);
  const tb = (al_truthy(tgt) ? xaBeLeafRwBlk(ref, tgt) : null);
  const bailBn = (al_truthy(ok0) ? (bn + ((slot === 1n) ? "_eb1" : "_eb2")) : null);
  if (((!al_truthy(ok0)) ||
    (tb === null) ||
    al_truthy(xaBeLeafRwBailTermP(xaBeLeafRbTerm(tb))) ||
    (!(xaBeLeafRwBlk(ref, bailBn) === null)))) {
    return sym("fail");
  } else {
    const rt0 = xaBeLeafRwTouchedRes(ref);
    const rt = (
      (tail(rt0).has(bn) && al_truthy((head(rt0).get("tch-stale") ?? null)))
        ? xaBeLeafRwTouchedRes(mapPut(mapPut(head(rt0), "tch", null), "tch-stale", null))
        : rt0
    );
    const ref1 = head(rt);
    const tch = tail(rt);
    const ra = (tch.has(bn) ? null : xaBeLeafRwAn(ref1));
    const ref2 = (al_truthy(ra) ? head(ra) : ref1);
    const an = (al_truthy(ra) ? tail(ra) : sym("fail"));
    if ((tch.has(bn) || al_eq(an, sym("fail")) || al_truthy(xaBeLeafRwNonpreBlkAtP(ref2, an, bn, b)))) {
      return sym("fail");
    } else {
      const bref = [sym("blk-ref"), bailBn, null];
      const nta = ((slot === 1n) ? [nth(0n, ta), bref, nth(2n, ta)] : [nth(0n, ta), nth(1n, ta), bref]);
      const ntm = xaAirMkTerm("br", nta, xaAirTermSrc(tm), xaAirTermAttrs(tm));
      const bblk = xaBeLeafRbMk(bailBn, null, null, xaBeLeafRwBailTerm(), ["cold"]);
      const r1 = mapPut(xaBeLeafRwPutBlk(xaBeLeafRwSetTerm(ref2, bn, ntm), bblk), "order", xaAppendFast((ref2.get("order") ?? null), [bailBn]));
      const r2 = xaBeLeafRwPrune(xaBeLeafRwLog(r1, [sym("r8edge"), bailBn]));
      if ((!al_truthy(xaBeLeafRwHasRetP(r2)))) {
        return sym("fail");
      } else {
        return mapPut(r2, "tch-stale", true);
      }
    }
  }
}

/** List of predecessor block names of `nm` from `ref`'s incremental `preds` index. */
// local
function xaBeLeafRwPreds(ref: unknown, nm: unknown): unknown {
  const pr = (ref.get("preds") ?? null);
  if (pr.has(nm)) {
    return mapKeys((pr.get(nm) ?? null));
  } else {
    return null;
  }
}

/** Follow invariant/single-pred non-entry block-parameter copies on SSA var `v` up to `fuel` hops to canonicalize aliases. */
// local
function xaBeLeafRwRootVal(ref: unknown, v: unknown, fuel: unknown): unknown {
  if (((fuel <= 0n) || (!stringp(v)))) {
    return v;
  } else {
    const dm = (ref.get("defm") ?? null);
    const de = (dm.has(v) ? (dm.get(v) ?? null) : null);
    const e0 = head((ref.get("order") ?? null));
    const bn = ((pairp(de) && al_eq(tail(de), sym("param")) && (!(al_equal(head(de), e0)))) ? head(de) : null);
    const b = (al_truthy(bn) ? xaBeLeafRwBlk(ref, bn) : null);
    const ps = (al_truthy(b) ? xaBeLeafRbParams(b) : null);
    const idx = (al_truthy(ps) ? xaBeLeafRwParamPos(ps, v, 0n) : -1n);
    const prs = ((idx >= 0n) ? xaBeLeafRwPreds(ref, bn) : null);
    const nv = (pairp(prs) ? xaBeLeafRwInvParamSrc(ref, bn, idx, v, prs, null) : null);
    if ((al_truthy(nv) && (!(al_equal(nv, v))))) {
      return xaBeLeafRwRootVal(ref, nv, al_wrap((fuel - 1n)));
    } else {
      return v;
    }
  }
}

/** Sole non-self incoming SSA var at param `idx` of block `bn` across all predecessors `prs`, else nil. */
// local
function xaBeLeafRwInvParamSrc(ref: unknown, bn: unknown, idx: unknown, v: unknown, prs: unknown, cur: unknown): unknown {
  if ((prs === null)) {
    return cur;
  } else {
    const pb = xaBeLeafRwBlk(ref, head(prs));
    const refs = (al_truthy(pb) ? xaBeLeafIvTermRefs(xaBeLeafRbTerm(pb)) : null);
    const mref = (al_truthy(refs) ? xaBeLeafRwSoleBref(refs, bn, null) : null);
    const arg = (
      (al_truthy(mref) && pairp(nth(2n, mref)) && (idx < xaListLen(nth(2n, mref))))
        ? nth(idx, nth(2n, mref))
        : null
    );
    const av = (al_truthy(arg) ? xaBeLeafRwVname(arg) : null);
    if ((av === null)) {
      return null;
    } else if (al_equal(av, v)) {
      return xaBeLeafRwInvParamSrc(ref, bn, idx, v, tail(prs), cur);
    } else if (((cur === null) || al_equal(cur, av))) {
      return xaBeLeafRwInvParamSrc(ref, bn, idx, v, tail(prs), av);
    } else {
      return null;
    }
  }
}

/** Index of parameter `v` in block parameter list `ps`, or -1. */
// local
function xaBeLeafRwParamPos(ps: unknown, v: unknown, i: bigint): unknown {
  if ((ps === null)) {
    return -1n;
  } else if (al_equal(xaAirVParamName(head(ps)), v)) {
    return i;
  } else {
    return xaBeLeafRwParamPos(tail(ps), v, al_wrap((i + 1n)));
  }
}

/** Sole `blk-ref` in `refs` targeting `bn`, or nil when zero or multiple refs target `bn`. */
// local
function xaBeLeafRwSoleBref(refs: unknown, bn: unknown, found: unknown): unknown {
  if ((refs === null)) {
    return found;
  } else if (al_equal(nth(1n, head(refs)), bn)) {
    if (al_truthy(found)) {
      return null;
    } else {
      return xaBeLeafRwSoleBref(tail(refs), bn, head(refs));
    }
  } else {
    return xaBeLeafRwSoleBref(tail(refs), bn, found);
  }
}

/** Canonical identity of a tagged fixnum word: `(l.val.bits v)` or `(l.shl v 3)` canonicalizes through root copies. */
// local
function xaBeLeafRwWordId(ref: unknown, wn: unknown): unknown {
  const rw = xaBeLeafRwRootVal(ref, wn, 8n);
  const iv = xaBeLeafRwDop(ref, rw, "l.val.bits");
  const is = (al_truthy(iv) ? null : xaBeLeafRwDop(ref, rw, "l.shl"));
  if ((al_truthy(iv) && al_truthy(xaBeLeafRwVname(xaBeLeafRwArg(iv, 0n))))) {
    return cons(sym("vb"), xaBeLeafRwRootVal(ref, xaBeLeafRwVname(xaBeLeafRwArg(iv, 0n)), 8n));
  } else if ((al_truthy(is) &&
    al_equal(xaBeLeafRwArg(is, 1n), [sym("imm-i"), 3n]) &&
    al_truthy(xaBeLeafRwVname(xaBeLeafRwArg(is, 0n))))) {
    return cons(sym("shl3"), xaBeLeafRwRootVal(ref, xaBeLeafRwVname(xaBeLeafRwArg(is, 0n)), 8n));
  } else {
    return cons(sym("raw"), rw);
  }
}

/** True when `tgt` is a non-entry block whose every non-backedge predecessor is `dn` via `br` arm `slot` only. */
// local
function xaBeLeafRwDomArmP(ref: unknown, an: unknown, idom: unknown, tgt: unknown, dn: unknown, slot: unknown): unknown {
  const ti = xaBeLeafIvBidx(an, tgt);
  const db = xaBeLeafRwBlk(ref, dn);
  const ta = (
    (al_truthy(db) && al_equal(xaBeLeafRwTop(db), "br"))
      ? xaAirTermArgs(xaBeLeafRbTerm(db))
      : null
  );
  const oSlot = ((slot === 1n) ? 2n : 1n);
  return (
    al_truthy(ti)
      ? (
        (ti > 0n)
          ? (
            (!(al_equal(tgt, head((ref.get("order") ?? null)))))
              ? (
                al_truthy(ta)
                  ? (
                    al_equal(nth(1n, nth(slot, ta)), tgt)
                      ? (
                        (!(al_equal(nth(1n, nth(oSlot, ta)), tgt)))
                          ? xaBeLeafRwDomArmPredsP(an, idom, ti, dn, xaBeLeafRwPreds(ref, tgt))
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

/** Verify every predecessor in `prs` is either `dn` or dominated by `ti` (a loop backedge). */
// local
function xaBeLeafRwDomArmPredsP(an: unknown, idom: unknown, ti: unknown, dn: unknown, prs: unknown): unknown {
  if ((prs === null)) {
    return true;
  } else if (al_equal(head(prs), dn)) {
    return xaBeLeafRwDomArmPredsP(an, idom, ti, dn, tail(prs));
  } else {
    const pi = xaBeLeafIvBidx(an, head(prs));
    return (
      al_truthy(pi)
        ? (
          al_truthy(xaBeLeafIvDomP(idom, ti, pi))
            ? xaBeLeafRwDomArmPredsP(an, idom, ti, dn, tail(prs))
            : null
        )
        : null
    );
  }
}

/** Return untagged var `u` when `wn = (l.shl u 3)` and `0 <= u <= 2^60 - 1` at `bn` (no shift wraparound), else nil. */
// local
function xaBeLeafRwUntagOf(ref: unknown, an: unknown, bn: unknown, wn: unknown): unknown {
  const i = xaBeLeafRwDop(ref, wn, "l.shl");
  const u = (
    (al_truthy(i) && al_equal(xaBeLeafRwArg(i, 1n), [sym("imm-i"), 3n]))
      ? xaBeLeafRwVname(xaBeLeafRwArg(i, 0n))
      : null
  );
  const uav = (al_truthy(u) ? xaBeLeafRwAv(an, bn, [sym("var"), u]) : null);
  if ((al_truthy(u) &&
    vecp(uav) &&
    (xaBeLeafIvLo(uav) >= 0n) &&
    (xaBeLeafIvHi(uav) <= 1152921504606846975n))) {
    return u;
  } else {
    return null;
  }
}

/** Collect `(req-true . req-false)` `b1` sets implied by `b1` var `cn` being true (walking `l.ne ... 0`, `l.and`, `l.zext`, `l.eq ... 0`, `l.or`). */
// local
function xaBeLeafRwReqB1(ref: unknown, wl: unknown, rt: unknown, rf: unknown, fuel: unknown): unknown {
  if (((wl === null) || (fuel <= 0n))) {
    return cons(rt, rf);
  } else {
    const it = head(wl);
    const mode = head(it);
    const nm = tail(it);
    const ins = xaBeLeafRwDinst(ref, nm);
    const op = (al_truthy(ins) ? xaBeLeafRwOp(ins) : "");
    if ((al_eq(mode, sym("t1")) && rt.has(nm))) {
      return xaBeLeafRwReqB1(ref, tail(wl), rt, rf, fuel);
    } else if ((al_eq(mode, sym("f1")) && rf.has(nm))) {
      return xaBeLeafRwReqB1(ref, tail(wl), rt, rf, fuel);
    } else if (al_eq(mode, sym("t1"))) {
      const rt1 = mapPut(rt, nm, true);
      if ((al_equal(op, "l.ne") &&
        al_equal(xaBeLeafRwArg(ins, 1n), [sym("imm-i"), 0n]) &&
        al_truthy(xaBeLeafRwVname(xaBeLeafRwArg(ins, 0n))))) {
        return xaBeLeafRwReqB1(ref, cons(cons(sym("nz"), xaBeLeafRwVname(xaBeLeafRwArg(ins, 0n))), tail(wl)), rt1, rf, al_wrap((fuel - 1n)));
      } else if ((al_equal(op, "l.eq") &&
        al_equal(xaBeLeafRwArg(ins, 1n), [sym("imm-i"), 0n]) &&
        al_truthy(xaBeLeafRwVname(xaBeLeafRwArg(ins, 0n))))) {
        return xaBeLeafRwReqB1(ref, cons(cons(sym("zr"), xaBeLeafRwVname(xaBeLeafRwArg(ins, 0n))), tail(wl)), rt1, rf, al_wrap((fuel - 1n)));
      } else {
        return xaBeLeafRwReqB1(ref, tail(wl), rt1, rf, al_wrap((fuel - 1n)));
      }
    } else if (al_eq(mode, sym("f1"))) {
      return xaBeLeafRwReqB1(ref, tail(wl), rt, mapPut(rf, nm, true), al_wrap((fuel - 1n)));
    } else if (al_eq(mode, sym("nz"))) {
      if ((al_equal(op, "l.and") &&
        al_truthy(xaBeLeafRwVname(xaBeLeafRwArg(ins, 0n))) &&
        al_truthy(xaBeLeafRwVname(xaBeLeafRwArg(ins, 1n))))) {
        return xaBeLeafRwReqB1(ref, cons(
          cons(sym("nz"), xaBeLeafRwVname(xaBeLeafRwArg(ins, 0n))),
          cons(cons(sym("nz"), xaBeLeafRwVname(xaBeLeafRwArg(ins, 1n))), tail(wl))
        ), rt, rf, al_wrap((fuel - 1n)));
      } else if ((al_equal(op, "l.and") &&
        al_equal(xaBeLeafRwArg(ins, 0n), [sym("imm-i"), 1n]) &&
        al_truthy(xaBeLeafRwVname(xaBeLeafRwArg(ins, 1n))))) {
        return xaBeLeafRwReqB1(ref, cons(cons(sym("nz"), xaBeLeafRwVname(xaBeLeafRwArg(ins, 1n))), tail(wl)), rt, rf, al_wrap((fuel - 1n)));
      } else if ((al_equal(op, "l.and") &&
        al_equal(xaBeLeafRwArg(ins, 1n), [sym("imm-i"), 1n]) &&
        al_truthy(xaBeLeafRwVname(xaBeLeafRwArg(ins, 0n))))) {
        return xaBeLeafRwReqB1(ref, cons(cons(sym("nz"), xaBeLeafRwVname(xaBeLeafRwArg(ins, 0n))), tail(wl)), rt, rf, al_wrap((fuel - 1n)));
      } else if ((al_equal(op, "l.zext") && al_truthy(xaBeLeafRwVname(xaBeLeafRwArg(ins, 1n))))) {
        return xaBeLeafRwReqB1(ref, cons(cons(sym("t1"), xaBeLeafRwVname(xaBeLeafRwArg(ins, 1n))), tail(wl)), rt, rf, al_wrap((fuel - 1n)));
      } else {
        return xaBeLeafRwReqB1(ref, tail(wl), rt, rf, al_wrap((fuel - 1n)));
      }
    } else if (al_eq(mode, sym("zr"))) {
      if ((al_equal(op, "l.or") &&
        al_truthy(xaBeLeafRwVname(xaBeLeafRwArg(ins, 0n))) &&
        al_truthy(xaBeLeafRwVname(xaBeLeafRwArg(ins, 1n))))) {
        return xaBeLeafRwReqB1(ref, cons(
          cons(sym("zr"), xaBeLeafRwVname(xaBeLeafRwArg(ins, 0n))),
          cons(cons(sym("zr"), xaBeLeafRwVname(xaBeLeafRwArg(ins, 1n))), tail(wl))
        ), rt, rf, al_wrap((fuel - 1n)));
      } else if ((al_equal(op, "l.or") &&
        al_equal(xaBeLeafRwArg(ins, 0n), [sym("imm-i"), 0n]) &&
        al_truthy(xaBeLeafRwVname(xaBeLeafRwArg(ins, 1n))))) {
        return xaBeLeafRwReqB1(ref, cons(cons(sym("zr"), xaBeLeafRwVname(xaBeLeafRwArg(ins, 1n))), tail(wl)), rt, rf, al_wrap((fuel - 1n)));
      } else if ((al_equal(op, "l.or") &&
        al_equal(xaBeLeafRwArg(ins, 1n), [sym("imm-i"), 0n]) &&
        al_truthy(xaBeLeafRwVname(xaBeLeafRwArg(ins, 0n))))) {
        return xaBeLeafRwReqB1(ref, cons(cons(sym("zr"), xaBeLeafRwVname(xaBeLeafRwArg(ins, 0n))), tail(wl)), rt, rf, al_wrap((fuel - 1n)));
      } else if ((al_equal(op, "l.zext") && al_truthy(xaBeLeafRwVname(xaBeLeafRwArg(ins, 1n))))) {
        return xaBeLeafRwReqB1(ref, cons(cons(sym("f1"), xaBeLeafRwVname(xaBeLeafRwArg(ins, 1n))), tail(wl)), rt, rf, al_wrap((fuel - 1n)));
      } else {
        return xaBeLeafRwReqB1(ref, tail(wl), rt, rf, al_wrap((fuel - 1n)));
      }
    } else {
      return xaBeLeafRwReqB1(ref, tail(wl), rt, rf, al_wrap((fuel - 1n)));
    }
  }
}

/** True when `rt`/`rf` (proven true/false `b1` vars) prove `ovf(pw' + (nw' - 8)) == 0 && (pw' + (nw' - 8)) > 0`. */
// local
function xaBeLeafRwReqHasSumP(ref: unknown, rtKs: unknown, rf: unknown, pid: unknown, nid: unknown): unknown {
  if ((rtKs === null)) {
    return null;
  } else {
    const ci = xaBeLeafRwDop(ref, head(rtKs), "l.gt");
    const rv = (
      (al_truthy(ci) && al_equal(xaBeLeafRwArg(ci, 1n), [sym("imm-i"), 0n]))
        ? xaBeLeafRwVname(xaBeLeafRwArg(ci, 0n))
        : null
    );
    const ai = (al_truthy(rv) ? xaBeLeafRwDop(ref, rv, "l.add.ovf") : null);
    const ds = (al_truthy(ai) ? xaAirInstDsts(ai) : null);
    const o1 = (
      (al_truthy(ds) && pairp(tail(ds)) && al_equal(xaAirVDstName(head(ds)), rv))
        ? xaAirVDstName(nth(1n, ds))
        : null
    );
    const a0 = (al_truthy(o1) ? xaBeLeafRwVname(xaBeLeafRwArg(ai, 0n)) : null);
    const a1 = (al_truthy(o1) ? xaBeLeafRwVname(xaBeLeafRwArg(ai, 1n)) : null);
    const ok = (
      al_truthy(o1)
        ? (
          rf.has(o1)
            ? (
              al_truthy(a0)
                ? (
                  al_truthy(a1)
                    ? al_or(
                      (al_equal(xaBeLeafRwWordId(ref, a0), pid) ? xaBeLeafRwSub8OfP(ref, a1, nid) : null),
                      () => (al_equal(xaBeLeafRwWordId(ref, a1), pid) ? xaBeLeafRwSub8OfP(ref, a0, nid) : null)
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
      return true;
    } else {
      return xaBeLeafRwReqHasSumP(ref, tail(rtKs), rf, pid, nid);
    }
  }
}

/** True when `xn` is `(l.sub nw' (imm-i 8))` whose `nw'` matches word-id `nid`. */
// local
function xaBeLeafRwSub8OfP(ref: unknown, xn: unknown, nid: unknown): unknown {
  const si = xaBeLeafRwDop(ref, xn, "l.sub");
  return (
    al_truthy(si)
      ? (
        al_equal(xaBeLeafRwArg(si, 1n), [sym("imm-i"), 8n])
          ? (() => {
            const n0 = xaBeLeafRwVname(xaBeLeafRwArg(si, 0n));
            return (al_truthy(n0) ? al_equal(xaBeLeafRwWordId(ref, n0), nid) : null);
          })()
          : null
      )
      : null
  );
}

/** Walk dominator chain from `cur` to find a strictly dominating `single-entry` true-arm `br` proving `ovf(pid + nid - 8) == 0 && > 0`. */
// local
function xaBeLeafRwDomOvfOkP(ref: unknown, an: unknown, idom: unknown, blks: unknown, bi: unknown, cur: unknown, pid: unknown, nid: unknown, fuel: unknown): unknown {
  if (((fuel <= 0n) || (!idom.has(cur)))) {
    return null;
  } else {
    const d = (idom.get(cur) ?? null);
    const dn = xaAirBlkName(xaAirVBlkAt(blks, d));
    const db = (al_truthy(dn) ? xaBeLeafRwBlk(ref, dn) : null);
    const ta = (
      (al_truthy(db) && al_equal(xaBeLeafRwTop(db), "br"))
        ? xaAirTermArgs(xaBeLeafRbTerm(db))
        : null
    );
    const cn = (al_truthy(ta) ? xaBeLeafRwVname(head(ta)) : null);
    const t1 = (al_truthy(ta) ? nth(1n, nth(1n, ta)) : null);
    const hit = (
      al_truthy(cn)
        ? (
          al_truthy(t1)
            ? (
              al_truthy(xaBeLeafRwDomArmP(ref, an, idom, t1, dn, 1n))
                ? (
                  al_truthy((() => {
                    const t1i = xaBeLeafIvBidx(an, t1);
                    return (al_truthy(t1i) ? xaBeLeafIvDomP(idom, t1i, bi) : null);
                  })())
                    ? (() => {
                      const rq = xaBeLeafRwReqB1(ref, [cons(sym("t1"), cn)], new Map(), new Map(), 64n);
                      return xaBeLeafRwReqHasSumP(ref, mapKeys(head(rq)), tail(rq), pid, nid);
                    })()
                    : null
                )
                : null
            )
            : null
        )
        : null
    );
    if (al_truthy(hit)) {
      return true;
    } else if ((d === cur)) {
      return null;
    } else {
      return xaBeLeafRwDomOvfOkP(ref, an, idom, blks, bi, d, pid, nid, al_wrap((fuel - 1n)));
    }
  }
}

/** Return `word-id` of upper bound `nw` if `nw` has `Z(nw) = true` (multiple of 8) at `dn`, else nil. */
// local
function xaBeLeafRwTag0Nid(ref: unknown, an: unknown, dn: unknown, nw: unknown): unknown {
  const nav = (al_truthy(nw) ? xaBeLeafRwAv(an, dn, [sym("var"), nw]) : null);
  if ((vecp(nav) && al_truthy(xaBeLeafIvZ(nav)))) {
    return xaBeLeafRwWordId(ref, nw);
  } else {
    return null;
  }
}

/** Walk `idom` from `cur` to find a dominating strict upper bound `iw < nw` (or `iu < nw >> 3`) with `Z(nw) = true`. */
// local
function xaBeLeafRwDomLtNid(ref: unknown, an: unknown, idom: unknown, blks: unknown, bi: unknown, cur: unknown, iw: unknown, iu: unknown, fuel: unknown): unknown {
  if (((fuel <= 0n) || (!idom.has(cur)))) {
    return null;
  } else {
    const d = (idom.get(cur) ?? null);
    const dn = xaAirBlkName(xaAirVBlkAt(blks, d));
    const db = (al_truthy(dn) ? xaBeLeafRwBlk(ref, dn) : null);
    const ta = (
      (al_truthy(db) && al_equal(xaBeLeafRwTop(db), "br"))
        ? xaAirTermArgs(xaBeLeafRbTerm(db))
        : null
    );
    const cn = (al_truthy(ta) ? xaBeLeafRwVname(head(ta)) : null);
    const ci = (al_truthy(cn) ? xaBeLeafRwDinst(ref, cn) : null);
    const cop = (al_truthy(ci) ? xaBeLeafRwOp(ci) : "");
    const t1 = (al_truthy(ta) ? nth(1n, nth(1n, ta)) : null);
    const t2 = (al_truthy(ta) ? nth(1n, nth(2n, ta)) : null);
    const t1i = (al_truthy(t1) ? xaBeLeafIvBidx(an, t1) : null);
    const t2i = (al_truthy(t2) ? xaBeLeafIvBidx(an, t2) : null);
    const inT = (
      al_truthy(t1i)
        ? (al_truthy(xaBeLeafRwDomArmP(ref, an, idom, t1, dn, 1n)) ? xaBeLeafIvDomP(idom, t1i, bi) : null)
        : null
    );
    const inF = (
      al_truthy(t2i)
        ? (al_truthy(xaBeLeafRwDomArmP(ref, an, idom, t2, dn, 2n)) ? xaBeLeafIvDomP(idom, t2i, bi) : null)
        : null
    );
    const a0 = (al_truthy(ci) ? xaBeLeafRwVname(xaBeLeafRwArg(ci, 0n)) : null);
    const a1 = (al_truthy(ci) ? xaBeLeafRwVname(xaBeLeafRwArg(ci, 1n)) : null);
    const ub = ((al_truthy(a0) &&
      al_truthy(a1) &&
      ((al_truthy(inT) && al_equal(cop, "l.lt")) || (al_truthy(inF) && al_equal(cop, "l.ge")))) ? (al_equal(a0, iw) ? xaBeLeafRwTag0Nid(ref, an, dn, a1) : ((al_truthy(iu) && al_equal(a0, iu)) ? (() => {
      const si = xaBeLeafRwDop(ref, xaBeLeafRwRootVal(ref, a1, 8n), "l.sar");
      if ((al_truthy(si) && al_equal(xaBeLeafRwArg(si, 1n), [sym("imm-i"), 3n]))) {
        return xaBeLeafRwTag0Nid(ref, an, dn, xaBeLeafRwVname(xaBeLeafRwArg(si, 0n)));
      } else {
        return null;
      }
    })() : null)) : ((al_truthy(a0) &&
      al_truthy(a1) &&
      ((al_truthy(inT) && al_equal(cop, "l.gt")) || (al_truthy(inF) && al_equal(cop, "l.le")))) ? (al_equal(a1, iw) ? xaBeLeafRwTag0Nid(ref, an, dn, a0) : ((al_truthy(iu) && al_equal(a1, iu)) ? (() => {
      const si = xaBeLeafRwDop(ref, xaBeLeafRwRootVal(ref, a0, 8n), "l.sar");
      if ((al_truthy(si) && al_equal(xaBeLeafRwArg(si, 1n), [sym("imm-i"), 3n]))) {
        return xaBeLeafRwTag0Nid(ref, an, dn, xaBeLeafRwVname(xaBeLeafRwArg(si, 0n)));
      } else {
        return null;
      }
    })() : null)) : null));
    if ((!(ub === null))) {
      return ub;
    } else if ((d === cur)) {
      return null;
    } else {
      return xaBeLeafRwDomLtNid(ref, an, idom, blks, bi, d, iw, iu, al_wrap((fuel - 1n)));
    }
  }
}

/** Prove `br (l.gt (l.add pw iw) 0)` statically true when `0 < pw`, `0 <= iw < nw` (all tag0), and a dominating dispatch proved `pw + nw - 8` non-overflowing > 0. */
// local
function xaBeLeafRwR1DomSumP(ref: unknown, an: unknown, bi: unknown, bn: unknown, b: unknown): unknown {
  const ta = xaAirTermArgs(xaBeLeafRbTerm(b));
  const cn = xaBeLeafRwVname(head(ta));
  const ci = (al_truthy(cn) ? xaBeLeafRwDop(ref, cn, "l.gt") : null);
  const sv = (
    (al_truthy(ci) && al_equal(xaBeLeafRwArg(ci, 1n), [sym("imm-i"), 0n]))
      ? xaBeLeafRwVname(xaBeLeafRwArg(ci, 0n))
      : null
  );
  const si = (al_truthy(sv) ? xaBeLeafRwDop(ref, sv, "l.add") : null);
  const x0 = (al_truthy(si) ? xaBeLeafRwVname(xaBeLeafRwArg(si, 0n)) : null);
  const x1 = (al_truthy(si) ? xaBeLeafRwVname(xaBeLeafRwArg(si, 1n)) : null);
  if ((!(al_truthy(x0) && al_truthy(x1)))) {
    return null;
  } else {
    const av0 = xaBeLeafRwAv(an, bn, [sym("var"), x0]);
    const av1 = xaBeLeafRwAv(an, bn, [sym("var"), x1]);
    const ok0 = (
      vecp(av0)
        ? (al_truthy(xaBeLeafIvZ(av0)) ? (vecp(av1) ? xaBeLeafIvZ(av1) : null) : null)
        : null
    );
    const idom = (an.get("idom") ?? null);
    const blks = ((an.get("cfg") ?? null).get("blks") ?? null);
    return (
      al_truthy(ok0)
        ? al_or(
          (
            (xaBeLeafIvLo(av0) > 0n)
              ? (
                (xaBeLeafIvLo(av1) >= 0n)
                  ? (() => {
                    const nid = xaBeLeafRwDomLtNid(ref, an, idom, blks, bi, bi, x1, xaBeLeafRwUntagOf(ref, an, bn, x1), 64n);
                    return (
                      al_truthy(nid)
                        ? xaBeLeafRwDomOvfOkP(ref, an, idom, blks, bi, bi, xaBeLeafRwWordId(ref, x0), nid, 64n)
                        : null
                    );
                  })()
                  : null
              )
              : null
          ),
          () => (
            (xaBeLeafIvLo(av1) > 0n)
              ? (
                (xaBeLeafIvLo(av0) >= 0n)
                  ? (() => {
                    const nid = xaBeLeafRwDomLtNid(ref, an, idom, blks, bi, bi, x0, xaBeLeafRwUntagOf(ref, an, bn, x0), 64n);
                    return (
                      al_truthy(nid)
                        ? xaBeLeafRwDomOvfOkP(ref, an, idom, blks, bi, bi, xaBeLeafRwWordId(ref, x1), nid, 64n)
                        : null
                    );
                  })()
                  : null
              )
              : null
          )
        )
        : null
    );
  }
}

/** Normalized trap kind of terminator `tm` (string), or `nil` when `tm` is not a trap or has no valid kind. */
export function xaBeLeafRwTrapKind(tm: unknown): unknown {
  if (al_equal(al_str(xaAirTermOp(tm)), "trap")) {
    const as = xaAirTermArgs(tm);
    if (pairp(as)) {
      return xaAirVTrapKindNorm(head(as));
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/**
 * True when `tm` is a non-bail, non-`div0` AIR `trap` terminator eligible for `R8e` read-only cold-error outlining
 * (`"div0"` stays strictly under `R8` so division-after-read witnesses remain fail-closed).
 */
export function xaBeLeafRwR8eTrapP(tm: unknown): unknown {
  const k = xaBeLeafRwTrapKind(tm);
  return (stringp(k) && (al_bool((!(al_equal(k, "leaf_bail")))) && al_bool((!(al_equal(k, "div0"))))));
}

/**
 * True when block b is a terminal cold error/panic/trap block (zero outgoing CFG edges back to normal execution):
 * rejects `"leaf_bail"` and `"div0"` up front; when `b`'s final instruction is `call.rt`, unconditionally requires
 * the callee to be in the cold non-div0 error allowlist (regardless of whether `b` ends in `trap` or `ret`);
 * otherwise requires a non-bail, non-`div0` `(trap ...)` terminator (e.g. `(error "msg")` or bare `(trap bounds)`).
 */
export function xaBeLeafRwR8eBlkOkP(ref: unknown, b: unknown): unknown {
  const tm = xaBeLeafRbTerm(b);
  const top = xaBeLeafRwTop(b);
  const tk = xaBeLeafRwTrapKind(tm);
  const is = xaBeLeafRbInsts(b);
  const lastI = (pairp(is) ? xaBeLeafLast(is) : null);
  const callP = (al_truthy(lastI) ? al_equal(xaBeLeafRwOp(lastI), "call.rt") : null);
  const rs = (al_truthy(callP) ? xaBeLeafRwRtSym(lastI) : "");
  return (
    (!al_truthy(xaBeLeafRwBailTermP(tm)))
      ? (
        (!(al_equal(tk, "div0")))
          ? (
            al_truthy(xaBeLeafRwLocalDefsP(ref, b))
              ? (
                al_truthy(xaBeLeafRwR8BodyOkP(ref, b))
                  ? (
                    al_truthy(callP)
                      ? (
                        (al_equal(top, "trap") || al_equal(top, "ret"))
                          ? xaSetHas(
                            rs,
                            " rt_error rt_err_user rt_err_type rt_err_not_num rt_err_not_str rt_err_i64_msg rt_prim_oob rt_prim_oob_val rt_ffi_trap_msg rt_ffi_err_int_ovf rt_ffi_sb_cap_val rt_ffi_sb_cap_i64 rt_w1d_err_not_num_val rt_w1d_err_vsz_val rt_w1d_err_not_i32v_val rt_w1d_err_not_i64v_val rt_w1d_err_not_u8v_val rt_w1d_err_not_f64v_val rt_w1d_err_i32_rng_val "
                          )
                          : null
                      )
                      : xaBeLeafRwR8eTrapP(tm)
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
 * (R8e) Read-only terminal cold-error outlining: rewrites a non-entry terminal error/trap block `bn` with
 * `wr-touched[bn] == false` (zero foreign stores, zero `l.memcpy`, zero FP ops, zero `l.popcnt`, zero unwitnessed
 * divisions, and zero calls on any path from entry; only pure ALU, constant-offset private stack scratch, and
 * read-only integer loads may precede it) to `(trap "leaf_bail")`, recording `bn` in `"ro-err-blks"` for per-exit
 * AIR and dual-label MIR verification. Never touches `R6` return checks or value-returning fallbacks.
 */
export function xaBeLeafRwR8e(ref: unknown, bn: unknown): unknown {
  const ord = (ref.get("order") ?? null);
  const b = ((pairp(ord) && (!(al_equal(bn, head(ord))))) ? xaBeLeafRwBlk(ref, bn) : null);
  if (((b === null) || (!(al_truthy(xaBeLeafRwR8eBlkOkP(ref, b)))))) {
    return sym("fail");
  } else {
    const rt = xaBeLeafRwTouchedCore(ref, true);
    const ref1 = head(rt);
    const wt = tail(rt);
    if (wt.has(bn)) {
      return sym("fail");
    } else {
      const r2 = xaBeLeafRwPrune(xaBeLeafRwLog(xaBeLeafRwPutBlk(ref1, xaBeLeafRbMk(bn, xaBeLeafRbParams(b), null, xaBeLeafRwBailTerm(), xaBeLeafRbAttrs(b))), [sym("r8"), bn]));
      if ((!al_truthy(xaBeLeafRwHasRetP(r2)))) {
        return sym("fail");
      } else {
        return xaBeLeafRwDirty(mapPut(r2, "ro-err-blks", mapPut((r2.get("ro-err-blks") ?? null), bn, true)));
      }
    }
  }
}

/**
 * True when runtime symbol `rs` is a scalar FFI read/write/ptr-add fallback (must be proved by R1/R3/R3w or
 * remain strict `R8` under Theorem 2 Test #5, never outlined by `R8ncro`).
 */
export function xaBeLeafRwScalarFfiFbP(rs: unknown): unknown {
  return (
    (al_len(rs) > 11n)
      ? (
        al_truthy(stringEqAt(rs, 0n, "rt_ffi_"))
          ? xaSetHas(
            rs,
            " rt_ffi_read_u8 rt_ffi_read_u16 rt_ffi_read_i32 rt_ffi_read_u32 rt_ffi_read_u32_be rt_ffi_read_i64 rt_ffi_read_i64_fx rt_ffi_read_u64 rt_ffi_read_u64_be rt_ffi_read_f32 rt_ffi_read_f64 rt_ffi_read_f32_u rt_ffi_read_f64_u rt_ffi_write_u8 rt_ffi_write_u16 rt_ffi_write_i32 rt_ffi_write_u32_be rt_ffi_write_i64 rt_ffi_write_u64_be rt_ffi_write_f32 rt_ffi_write_f64 rt_ffi_write_f32_u rt_ffi_write_f64_u rt_ffi_ptr_add "
          )
          : null
      )
      : null
  );
}

/** True when decoded runtime callee name `rs` is `rt_div_zero` or a scalar FFI fallback. */
export function xaBeLeafRwExclRtP(rs: unknown): unknown {
  return (stringp(rs) ? (al_equal(rs, "rt_div_zero") ? true : xaBeLeafRwScalarFfiFbP(rs)) : null);
}

/** True when instruction list `is` contains a scalar FFI fallback call or `rt_div_zero` (any `xa-air-v-callee-name` encoding). */
export function xaBeLeafRwHasExclCallP(is: unknown): unknown {
  if ((is === null)) {
    return null;
  } else if ((al_equal(xaBeLeafRwOp(head(is)), "call.rt") &&
    al_truthy(xaBeLeafRwExclRtP(xaAirVCalleeName(xaAirInstArgs(head(is))))))) {
    return true;
  } else {
    return xaBeLeafRwHasExclCallP(tail(is));
  }
}

/** True when terminator `tm` is an `R8ncro`-excluded `"div0"` trap or `tailcall.rt` targeting `rt_div_zero`/scalar FFI. */
export function xaBeLeafRwExclTermP(tm: unknown): unknown {
  return (
    al_equal(xaBeLeafRwTrapKind(tm), "div0")
      ? true
      : (
        al_equal(al_str(xaAirTermOp(tm)), "tailcall.rt")
          ? xaBeLeafRwExclRtP(xaAirVCalleeName(xaAirTermArgs(tm)))
          : null
      )
  );
}

/** True when block `b` carries an `R8ncro`-excluded `div0` trap, `rt_div_zero`, or scalar FFI fallback call/tailcall. */
export function xaBeLeafRwR8ncroExclBlkP(b: unknown): unknown {
  return (
    al_truthy(b)
      ? al_or(xaBeLeafRwExclTermP(xaBeLeafRbTerm(b)), () => xaBeLeafRwHasExclCallP(xaBeLeafRbInsts(b)))
      : null
  );
}

/** Collect into `acc` (`bn -> t`) every block in `order` carrying an `R8ncro`-excluded `div0`/scalar-FFI site. */
export function xaBeLeafRwExclBlks(ref: unknown, order: unknown, acc: unknown): unknown {
  if ((order === null)) {
    return acc;
  } else {
    const bn = head(order);
    const b = xaBeLeafRwBlk(ref, bn);
    return xaBeLeafRwExclBlks(ref, tail(order), (al_truthy(xaBeLeafRwR8ncroExclBlkP(b)) ? mapPut(acc, bn, true) : acc));
  }
}

/** Propagate `"r8ncro-excl"` across a block split (`bn` -> prefix `bn` + continuation `cn` in `R9g`/`R5aloop`/`R17`). */
export function xaBeLeafRwExclSplit(ref: unknown, bn: unknown, cn: unknown): unknown {
  const ex = (ref.get("r8ncro-excl") ?? null);
  if ((!(mapp(ex) && al_truthy((ex.get(bn) ?? null))))) {
    return ref;
  } else {
    const bk = xaBeLeafRwR8ncroExclBlkP(xaBeLeafRwBlk(ref, bn));
    const ck = xaBeLeafRwR8ncroExclBlkP(xaBeLeafRwBlk(ref, cn));
    return mapPut(ref, "r8ncro-excl", mapPut(mapPut(ex, bn, (al_truthy(bk) ? true : null)), cn, ((al_truthy(ck) || (!al_truthy(bk))) ? true : null)));
  }
}

/** True when any active block name in `ex` (`bn -> t`) has been deleted from `ref`. */
export function xaBeLeafRwExclMissingP(ref: unknown, ex: unknown): unknown {
  if ((!mapp(ex))) {
    return null;
  } else {
    return xaBeLeafRwExclMissingKs(ref, ex, mapKeys(ex));
  }
}

export function xaBeLeafRwExclMissingKs(ref: unknown, ex: unknown, ks: unknown): unknown {
  if ((ks === null)) {
    return null;
  } else if ((al_truthy((ex.get(head(ks)) ?? null)) && (xaBeLeafRwBlk(ref, head(ks)) === null))) {
    return true;
  } else {
    return xaBeLeafRwExclMissingKs(ref, ex, tail(ks));
  }
}

/**
 * (R8ncro) Read-only general cold-arm bailout: rewrites a non-entry block `bn` with `wr-touched[bn] == false`
 * (only pure ALU, constant-offset private stack scratch, and read-only GPR integer loads may precede `bn`; zero
 * foreign stores, `l.memcpy`, FP ops, `l.popcnt`, unwitnessed divisions, or calls) to `(trap "leaf_bail")` and
 * records `bn` in `"ro-err-blks"` for per-exit AIR and dual-label MIR 3-state lattice verification. Unconditionally
 * refuses any block (or pruned dominated subgraph) containing `"div0"`, `rt_div_zero`, or a scalar FFI fallback,
 * and unions all live excluded block names into `"r8ncro-excl"` so downstream replay/shared-prefix steps reject
 * any transitive pruning of excluded blocks across resumed rounds.
 */
export function xaBeLeafRwR8ncRo(ref: unknown, bn: unknown): unknown {
  const ord = (ref.get("order") ?? null);
  const b = ((pairp(ord) && (!(al_equal(bn, head(ord))))) ? xaBeLeafRwBlk(ref, bn) : null);
  const tm = (al_truthy(b) ? xaBeLeafRbTerm(b) : null);
  if (((b === null) || al_truthy(xaBeLeafRwBailTermP(tm)) || al_truthy(xaBeLeafRwR8ncroExclBlkP(b)))) {
    return sym("fail");
  } else {
    const rt = xaBeLeafRwTouchedCore(ref, true);
    const ref1 = head(rt);
    const wt = tail(rt);
    if (wt.has(bn)) {
      return sym("fail");
    } else {
      const ex0 = (ref1.get("r8ncro-excl") ?? null);
      const ex1 = xaBeLeafRwExclBlks(ref1, (ref1.get("order") ?? null), (mapp(ex0) ? ex0 : new Map()));
      const r2 = xaBeLeafRwPrune(xaBeLeafRwLog(xaBeLeafRwPutBlk(ref1, xaBeLeafRbMk(bn, xaBeLeafRbParams(b), null, xaBeLeafRwBailTerm(), xaBeLeafRbAttrs(b))), [sym("r8"), bn]));
      if (((!al_truthy(xaBeLeafRwHasRetP(r2))) || al_truthy(xaBeLeafRwExclMissingP(r2, ex1)))) {
        return sym("fail");
      } else {
        return xaBeLeafRwDirty(mapPut(mapPut(r2, "ro-err-blks", mapPut((r2.get("ro-err-blks") ?? null), bn, true)), "r8ncro-excl", ex1));
      }
    }
  }
}

/** Exact Castagnoli (0x82F63B78 = 2197175160) 256-entry CRC32C table as an immutable `.rodata` `'i32v` entry. */
export function xaBeLeafCrc32cLoop(i: unknown, c: unknown, k: unknown, acc: unknown): unknown {
  if ((k > 0n)) {
    return xaBeLeafCrc32cLoop(i, ((c >> 1n) ^ (((c & 1n) === 1n) ? 2197175160n : 0n)), al_wrap((k - 1n)), acc);
  } else if ((i >= 256n)) {
    return [sym("i32v"), 256n, reverse(acc)];
  } else {
    return xaBeLeafCrc32cLoop(al_wrap((i + 1n)), al_wrap((i + 1n)), 8n, cons(c, acc));
  }
}

/** Instruction-list effect trace for R17 replay logging. */
export function xaBeLeafRwR17IsEffs(is: unknown, acc: unknown): unknown {
  if ((is === null)) {
    return reverse(acc);
  } else if (al_truthy(xaBeLeafRwEffectOpP(xaBeLeafRwOp(head(is))))) {
    return xaBeLeafRwR17IsEffs(tail(is), cons(cons(xaBeLeafRwOp(head(is)), xaBeLeafRwD0(head(is))), acc));
  } else {
    return xaBeLeafRwR17IsEffs(tail(is), acc);
  }
}

/** AV of `o` at `bn`, meeting with the refined AV of `w` when `o = (l.fix.word w)` with `Z(w)` (same 64-bit word). */
export function xaBeLeafRwR17Av(ref: unknown, an: unknown, bn: unknown, o: unknown): unknown {
  const a0 = xaBeLeafRwAv(an, bn, o);
  const fi = xaBeLeafRwDop(ref, xaBeLeafRwVname(o), "l.fix.word");
  const wo = (al_truthy(fi) ? xaBeLeafRwArg(fi, 0n) : null);
  const a1 = (al_truthy(wo) ? xaBeLeafRwAv(an, bn, wo) : null);
  if ((vecp(a0) && vecp(a1) && al_truthy(xaBeLeafIvZ(a1)))) {
    return xaBeLeafIvMeet(a0, a1);
  } else {
    return a0;
  }
}

/** Shared bounds & AIR-builder helpers for R17 expansions (each expansion uses one fresh prefix `p` from `fresh`). */
export function xaBeLeafRwR17Avs(ref: unknown, an: unknown, bn: unknown, xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    return xaBeLeafRwR17Avs(ref, an, bn, tail(xs), cons(xaBeLeafRwR17Av(ref, an, bn, head(xs)), acc));
  }
}

export function xaBeLeafRwR17FixInP(av: unknown, lo: unknown, hi: unknown): unknown {
  return (
    vecp(av)
      ? (
        al_truthy(xaBeLeafIvZ(av))
          ? (al_bool((xaBeLeafIvLo(av) >= lo)) && al_bool((xaBeLeafIvHi(av) <= hi)))
          : null
      )
      : null
  );
}

export function xaBeLeafRwR17SpanOkP(ap: unknown, ao: unknown, anv: unknown): unknown {
  return (
    al_truthy(xaBeLeafRwR17FixInP(ap, 8n, (xaBeLeafIvSmax() - 2147483656n)))
      ? (
        al_truthy(xaBeLeafRwR17FixInP(ao, 0n, 2147483648n))
          ? (
            al_truthy(xaBeLeafRwR17FixInP(anv, 0n, 2147483648n))
              ? al_bool((((xaBeLeafIvHi(ap) + xaBeLeafIvHi(ao)) + xaBeLeafIvHi(anv)) <= (xaBeLeafIvSmax() - 8n)))
              : null
          )
          : null
      )
      : null
  );
}

/**
 * Compact R17 template interpreter: `(d op . args)` defaults dst type to `"i64"` (use `b1`/`val`/`ptr`/`i8`/`i32`
 * shorthand opcodes `vb`/`fw`/`i2p`/`ld8`/`ld32`/`ld64`/`st8`/`st64`/`st64m`/`z64`/`t8`/`hc`/`crt`/`+`/`-`/`*`/`&`/`|`/`^`/`~`/`<<`/`>>`/`>>s`/`==`/`!=`/`<`/`<=`/`>`/`>=`/`u<`/`u<=`/`u>`/`u>=`/`ctz`/`neg`)
 * so all 14 R17 templates fit in ~3.5 KiB total in `.data` with 0 B static cons `.bss`.
 */
export function xaBeLeafRwR17Eas(p: unknown, env: unknown, as: unknown, acc: unknown): unknown {
  if ((as === null)) {
    return reverse(acc);
  } else {
    const a = head(as);
    return xaBeLeafRwR17Eas(p, env, tail(as), cons(
      (numberp(a) ? [sym("imm-i"), a] : (stringp(a) ? [sym("var"), (p + a)] : (al_eq(a, true) ? [sym("imm-t")] : (al_eq(a, null) ? [sym("imm-nil")] : (symbolp(a) ? (() => {
        switch (a) {
          case sym("kp1"):
          {
            return [sym("imm-i"), -7046029288634856825n];
          }
          case sym("kp2"):
          {
            return [sym("imm-i"), -4417276706812531889n];
          }
          case sym("kp3"):
          {
            return [sym("imm-i"), 1609587929392839161n];
          }
          case sym("kp4"):
          {
            return [sym("imm-i"), -8796714831421723037n];
          }
          case sym("kp5"):
          {
            return [sym("imm-i"), 2870177450012600261n];
          }
          case sym("km01"):
          {
            return [sym("imm-i"), 72340172838076673n];
          }
          case sym("km80"):
          {
            return [sym("imm-i"), -9187201950435737472n];
          }
          default:
          {
            if (env.has(a)) {
              return (env.get(a) ?? null);
            } else {
              return [sym("var"), (p + al_str(a))];
            }
          }
        }
      })() : (al_eq(head(a), sym("ty")) ? [sym("imm-type"), al_str(nth(1n, a))] : (al_eq(head(a), sym("sym")) ? [sym("imm-sym"), al_str(nth(1n, a))] : [sym("imm-data"), al_str(nth(1n, a))]))))))),
      acc
    ));
  }
}

/** Decode compact R17 op alias `s` to AIR-L opcode string (zero static cons pairs in `.data`). */
export function xaBeLeafRwR17Op(s: unknown): unknown {
  switch (s) {
    case sym("vb"):
    {
      return "l.val.bits";
    }
    case sym("fw"):
    {
      return "l.fix.word";
    }
    case sym("i2p"):
    {
      return "l.i64.to.ptr";
    }
    case sym("hc"):
    {
      return "h.const";
    }
    case sym("crt"):
    case sym("crti"):
    {
      return "call.rt";
    }
    case sym("+"):
    {
      return "l.add";
    }
    case sym("-"):
    {
      return "l.sub";
    }
    case sym("*"):
    {
      return "l.mul";
    }
    case sym("&"):
    {
      return "l.and";
    }
    case sym("bor"):
    {
      return "l.or";
    }
    case sym("^"):
    {
      return "l.xor";
    }
    case sym("~"):
    {
      return "l.not";
    }
    case sym("neg"):
    {
      return "l.neg";
    }
    case sym("<<"):
    {
      return "l.shl";
    }
    case sym(">>"):
    {
      return "l.shr";
    }
    case sym(">>s"):
    {
      return "l.sar";
    }
    case sym("ctz"):
    {
      return "l.ctz";
    }
    case sym("z64"):
    {
      return "l.zext";
    }
    case sym("t8"):
    {
      return "l.trunc";
    }
    case sym("=="):
    {
      return "l.eq";
    }
    case sym("!="):
    {
      return "l.ne";
    }
    case sym("<"):
    {
      return "l.lt";
    }
    case sym("<="):
    {
      return "l.le";
    }
    case sym(">"):
    {
      return "l.gt";
    }
    case sym(">="):
    {
      return "l.ge";
    }
    case sym("u<"):
    {
      return "l.ult";
    }
    case sym("u<="):
    {
      return "l.ule";
    }
    case sym("u>"):
    {
      return "l.ugt";
    }
    case sym("u>="):
    {
      return "l.uge";
    }
    case sym("ld8"):
    case sym("ld32"):
    case sym("ld64"):
    {
      return "l.loadx";
    }
    case sym("st8"):
    case sym("st64"):
    {
      return "l.storex";
    }
    case sym("st64m"):
    {
      return "l.store";
    }
    default:
    {
      return null;
    }
  }
}

export function xaBeLeafRwR17Eis(p: unknown, env: unknown, ss: unknown, acc: unknown): unknown {
  if ((ss === null)) {
    return reverse(acc);
  } else {
    const s = head(ss);
    const d = nth(0n, s);
    const so = nth(1n, s);
    if (al_eq(so, sym("rol"))) {
      const dn = (p + al_str(d));
      const xv = head(xaBeLeafRwR17Eas(p, env, [nth(2n, s)], null));
      const k = nth(3n, s);
      const i0 = xaBeLeafRwMk((dn + "a"), "i64", "l.shl", [xv, [sym("imm-i"), k]]);
      const i1 = xaBeLeafRwMk((dn + "b"), "i64", "l.shr", [xv, [sym("imm-i"), al_wrap((64n - k))]]);
      const i2 = xaBeLeafRwMk(dn, "i64", "l.or", [[sym("var"), (dn + "a")], [sym("var"), (dn + "b")]]);
      return xaBeLeafRwR17Eis(p, env, tail(ss), cons(i2, cons(i1, cons(i0, acc))));
    } else {
      const mop = xaBeLeafRwR17Op(so);
      const op = (al_truthy(mop) ? mop : al_str(nth(2n, s)));
      const ty = (
        (mop === null)
          ? al_str(so)
          : (() => {
            switch (so) {
              case sym("fw"):
              case sym("hc"):
              case sym("crt"):
              {
                return "val";
              }
              case sym("i2p"):
              {
                return "ptr";
              }
              case sym("t8"):
              case sym("ld8"):
              {
                return "i8";
              }
              case sym("ld32"):
              {
                return "i32";
              }
              case sym("=="):
              case sym("!="):
              case sym("<"):
              case sym("<="):
              case sym(">"):
              case sym(">="):
              case sym("u<"):
              case sym("u<="):
              case sym("u>"):
              case sym("u>="):
              {
                return "b1";
              }
              default:
              {
                return "i64";
              }
            }
          })()
      );
      const eas0 = xaBeLeafRwR17Eas(p, env, (al_truthy(mop) ? tail(tail(s)) : tail(tail(tail(s)))), null);
      const eas = ((al_truthy((() => {
          switch (so) {
            case sym("ld8"):
            case sym("ld32"):
            case sym("ld64"):
            {
              return true;
            }
            default:
            {
              return null;
            }
          }
        })()) &&
        (xaListLen(eas0) === 2n)) ? xaAppendFast(eas0, [[sym("imm-i"), 1n], [sym("imm-i"), 0n]]) : ((al_truthy((() => {
          switch (so) {
            case sym("st8"):
            case sym("st64"):
            {
              return true;
            }
            default:
            {
              return null;
            }
          }
        })()) &&
        (xaListLen(eas0) === 3n)) ? [nth(0n, eas0), nth(1n, eas0), [sym("imm-i"), 1n], [sym("imm-i"), 0n], nth(2n, eas0)] : eas0));
      const as = (() => {
        switch (so) {
          case sym("z64"):
          case sym("ld64"):
          case sym("st64"):
          case sym("st64m"):
          {
            return cons([sym("imm-type"), "i64"], eas);
          }
          case sym("ld32"):
          {
            return cons([sym("imm-type"), "i32"], eas);
          }
          case sym("t8"):
          case sym("ld8"):
          case sym("st8"):
          {
            return cons([sym("imm-type"), "i8"], eas);
          }
          default:
          {
            return eas;
          }
        }
      })();
      return xaBeLeafRwR17Eis(p, env, tail(ss), cons(
        ((d === null) ? xaAirMkInst(null, op, as, null, null, null) : (al_equal(op, "l.i64.to.ptr") ? xaAirMkInst([[(p + al_str(d)), "ptr"]], op, as, null, null, [["cap", "ffi"]]) : xaBeLeafRwMk((p + al_str(d)), ty, op, as))),
        acc
      ));
    }
  }
}

export function xaBeLeafRwR17Etm(p: unknown, env: unknown, tm: unknown): unknown {
  if (al_eq(head(tm), sym("j"))) {
    return xaAirMkTerm(
      "jump",
      [[sym("blk-ref"), (p + al_str(nth(1n, tm))), xaBeLeafRwR17Eas(p, env, nth(2n, tm), null)]],
      null,
      null
    );
  } else {
    return xaAirMkTerm(
      "br",
      [
        [sym("var"), (p + al_str(nth(1n, tm)))],
        [sym("blk-ref"), (p + al_str(nth(2n, tm))), xaBeLeafRwR17Eas(p, env, nth(3n, tm), null)],
        [sym("blk-ref"), (p + al_str(nth(4n, tm))), xaBeLeafRwR17Eas(p, env, nth(5n, tm), null)]
      ],
      null,
      null
    );
  }
}

/** Instantiate R17 template block parameter list `ps` under fresh prefix `p` (defaulting untyped params to `i64`). */
export function xaBeLeafRwR17Eps(p: unknown, ps: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return reverse(acc);
  } else {
    const e = head(ps);
    return xaBeLeafRwR17Eps(p, tail(ps), cons(
      (pairp(e) ? [(p + al_str(head(e))), al_str(nth(1n, e)), null] : [(p + al_str(e)), "i64", null]),
      acc
    ));
  }
}

export function xaBeLeafRwR17Ebs(p: unknown, env: unknown, bs: unknown, acc: unknown): unknown {
  if ((bs === null)) {
    return reverse(acc);
  } else {
    const b = head(bs);
    const at = (pairp(tail(tail(tail(tail(b))))) ? nth(4n, b) : null);
    return xaBeLeafRwR17Ebs(p, env, tail(bs), cons(
      xaBeLeafRbMk((p + al_str(nth(0n, b))), xaBeLeafRwR17Eps(p, nth(1n, b), null), xaBeLeafRwR17Eis(p, env, nth(2n, b), null), xaBeLeafRwR17Etm(p, env, nth(3n, b)), at),
      acc
    ));
  }
}

/** Splice expanded blocks `(pre-extra pre-term new-blks jn jty bail-or-nil)` into block `bn` at `(pre . post)` for `dn`. */
export function xaBeLeafRwR17Commit(ref: unknown, bn: unknown, b: unknown, pre: unknown, post: unknown, dn: unknown, preIs: unknown, preTm: unknown, newBlks: unknown, jn: unknown, jty: unknown, bail: unknown): unknown {
  const r1 = xaBeLeafRwPutBlk(ref, xaBeLeafRbMk(bn, xaBeLeafRbParams(b), xaAppendFast(pre, preIs), preTm, xaBeLeafRbAttrs(b)));
  const pb = xaBeLeafRwR17PutBs(r1, newBlks, null, null);
  const r3 = xaBeLeafRwPutBlk(nth(0n, pb), xaBeLeafRbMk(jn, [[dn, jty, null]], post, xaBeLeafRbTerm(b), null));
  const r4 = xaBeLeafRwExclSplit(mapPut(r3, "order", xaBeLeafRwSplice((r3.get("order") ?? null), bn, xaAppendFast(cons(bn, nth(1n, pb)), [jn]))), bn, jn);
  return xaBeLeafRwDirty(xaBeLeafRwLog(r4, [sym("r17"), bn, jn, dn, xaBeLeafRwR17IsEffs(preIs, null), nth(2n, pb), bail]));
}

export function xaBeLeafRwR17PutBs(ref: unknown, bs: unknown, nms: unknown, effs: unknown): unknown {
  if ((bs === null)) {
    return [ref, reverse(nms), reverse(effs)];
  } else {
    const b = head(bs);
    return xaBeLeafRwR17PutBs(xaBeLeafRwPutBlk(ref, b), tail(bs), cons(xaBeLeafRbName(b), nms), cons(cons(xaBeLeafRbName(b), xaBeLeafRwR17IsEffs(xaBeLeafRbInsts(b), null)), effs));
  }
}

/** Parse a flat-string R17 template `(pre-tpl tm-tpl blks-tpl)` on demand (zero static cons/GC-root bloat in `.data`/`.bss`). */
export function xaBeLeafRwR17P(s: unknown, bp: unknown): unknown {
  const xs = xaStdParseLisp(s);
  return [nth(0n, xs), nth(1n, xs), nth(2n, xs), bp];
}

/** Single-engine R17 template expansion: `(pre-tpl tm-tpl blks-tpl bail-p)` -> 1 shared `fresh`/`eis`/`ebs`/`commit`. */
export function xaBeLeafRwR17Spec(ref: unknown, an: unknown, bn: unknown, rs: unknown, args: unknown, avs: unknown, pre: unknown): unknown {
  const z0 = xaBeLeafIvConst(0n);
  const na = xaListLen(args);
  const pse = "((pw vb a1)(pb >> pw 3)(pp i2p pb)(sw vb a2)(sv >>s sw 3)(ew vb a3)(ev >>s ew 3)";
  if ((al_equal(rs, "rt_ffi_crc32c") &&
    (na === 3n) &&
    al_truthy(xaBeLeafRwR17SpanOkP(nth(0n, avs), z0, nth(1n, avs))))) {
    const bp = (
      (xaBeLeafIvHi(nth(1n, avs)) > 2048n)
        ? ((!xaBeLeafRwTouched(ref).has(bn)) ? xaBeLeafRwR9gPreOkP(ref, an, bn, pre) : null)
        : null
    );
    return xaBeLeafRwR17P(("((pw vb a1)(pb >> pw 3)(pp i2p pb)(nw vb a2)(nv >>s nw 3)(tb hc (dt __leaf_crc32c_t0))" + (al_truthy(bp) ? "(g u<= nv 32))(b g h (0 4294967295) _bl nil)" : ")(j h (0 4294967295))") + "((h (i c)((lc < i nv))(b lc b nil d nil))(b nil((b8 ld8 pp i)(bz z64 b8)(xr ^ c bz)(ix & xr 255)(t3 ld32 tb ix 4 11)(tz z64 t3)(cs >> c 8)(c1 ^ cs tz)(i1 + i 1))(j h (i1 c1)))(d nil((fx ^ c 4294967295)(fa & fx 4294967295)(fs << fa 3)(f fw fs))(j _j (f))))"), bp);
  } else if ((al_equal(rs, "rt_ffi_find_byte") &&
    (na === 5n) &&
    al_truthy(xaBeLeafRwR17SpanOkP(nth(0n, avs), z0, nth(2n, avs))) &&
    al_truthy(xaBeLeafRwR17FixInP(nth(1n, avs), 0n, xaBeLeafIvSmax())) &&
    al_truthy(xaBeLeafRwR17FixInP(nth(3n, avs), 0n, 2040n)) &&
    al_truthy(xaBeLeafRwR17LeDomP(ref, an, bn, nth(2n, args), nth(3n, args))))) {
    return xaBeLeafRwR17P((pse + "(bw vb a4)(bv >>s bw 3)(rp * bv km01)(l8 - ev 8))(j sh (sv))((sh (i)((c1 <= i l8))(b c1 sb nil th (i)))(sb nil((w ld64 pp i)(x ^ w rp)(x1 - x km01)(nx ~ x)(m0 & x1 nx)(m & m0 km80)(cm != m 0))(b cm ht nil sn nil))(ht nil((tz ctz m)(by >> tz 3)(fi + i by)(fs << fi 3)(f fw fs))(j _j (f)))(sn nil((i8 + i 8))(j sh (i8)))(th (ti)((c2 < ti ev))(b c2 tb nil ms nil))(tb nil((b8 ld8 pp ti)(bz z64 b8)(ce == bz bv))(b ce h2 nil tn nil))(h2 nil((ts << ti 3)(tw fw ts))(j _j (tw)))(tn nil((t1 + ti 1))(j th (t1)))(ms nil((m1 hc -1))(j _j (m1))))"), null);
  } else if ((al_equal(rs, "rt_ffi_memeq") &&
    (na === 6n) &&
    al_truthy(xaBeLeafRwR17SpanOkP(nth(0n, avs), nth(1n, avs), nth(4n, avs))) &&
    al_truthy(xaBeLeafRwR17SpanOkP(nth(2n, avs), nth(3n, avs), nth(4n, avs))))) {
    return xaBeLeafRwR17P("((w1 vb a1)(b1 >> w1 3)(o1 vb a2)(v1 >>s o1 3)(q1 + b1 v1)(p1 i2p q1)(w2 vb a3)(b2 >> w2 3)(o2 vb a4)(v2 >>s o2 3)(q2 + b2 v2)(p2 i2p q2)(nw vb a5)(nv >>s nw 3)(l8 - nv 8))(j sh (0))((sh (i)((c1 <= i l8))(b c1 sb nil th (i)))(sb nil((u1 ld64 p1 i)(u2 ld64 p2 i)(ce == u1 u2))(b ce sn nil nq nil))(sn nil((i8 + i 8))(j sh (i8)))(th (ti)((c2 < ti nv))(b c2 tb nil eq nil))(tb nil((x1 ld8 p1 ti)(z1 z64 x1)(x2 ld8 p2 ti)(z2 z64 x2)(cb == z1 z2))(b cb tn nil nq nil))(tn nil((t1 + ti 1))(j th (t1)))(eq nil((vt hc t))(j _j (vt)))(nq nil((vn hc nil))(j _j (vn))))", null);
  } else if ((al_equal(rs, "rt_ffi_memset") &&
    (na === 4n) &&
    al_truthy(xaBeLeafRwR17SpanOkP(nth(0n, avs), z0, nth(2n, avs))) &&
    al_truthy(xaBeLeafRwR17FixInP(nth(1n, avs), 0n, 2040n)))) {
    return xaBeLeafRwR17P("((dw vb a1)(db >> dw 3)(dp i2p db)(bw vb a2)(bv >>s bw 3)(b8 t8 bv)(rp * bv km01)(nw vb a3)(nv >>s nw 3)(l8 - nv 8))(j sh (0))((sh (i)((c1 <= i l8))(b c1 sb nil th (i)))(sb nil((nil st64 dp i rp)(i8 + i 8))(j sh (i8)))(th (ti)((c2 < ti nv))(b c2 tb nil _j (a3)))(tb nil((nil st8 dp ti b8)(t1 + ti 1))(j th (t1))))", null);
  } else if (((al_equal(rs, "rt_ffi_memcpy") &&
      (na === 4n) &&
      al_truthy(xaBeLeafRwR17SpanOkP(nth(0n, avs), z0, nth(2n, avs))) &&
      al_truthy(xaBeLeafRwR17SpanOkP(nth(1n, avs), z0, nth(2n, avs)))) ||
    (al_equal(rs, "rt_ffi_copy_at") &&
      (na === 6n) &&
      al_truthy(xaBeLeafRwR17SpanOkP(nth(0n, avs), nth(1n, avs), nth(4n, avs))) &&
      al_truthy(xaBeLeafRwR17SpanOkP(nth(2n, avs), nth(3n, avs), nth(4n, avs)))))) {
    const catP = al_bool((na === 6n));
    return xaBeLeafRwR17P(((
      al_truthy(catP)
        ? "((dw vb a1)(db >> dw 3)(do vb a2)(dv >>s do 3)(da + db dv)(dp i2p da)(sw vb a3)(sb >> sw 3)(so vb a4)(sv >>s so 3)(sa + sb sv)(sp i2p sa)(nw vb a5)(nv >>s nw 3)(l8 - nv 8))"
        : "((dw vb a1)(db >> dw 3)(dp i2p db)(sw vb a2)(sb >> sw 3)(sp i2p sb)(nw vb a3)(nv >>s nw 3)(l8 - nv 8))"
    ) + "(j sh (0))((sh (i)((c1 <= i l8))(b c1 sb nil th (i)))(sb nil((w ld64 sp i)(nil st64 dp i w)(i8 + i 8))(j sh (i8)))(th (ti)((c2 < ti nv))(b c2 tb nil _j (" + (al_truthy(catP) ? "a5" : "a3") + ")))(tb nil((b8 ld8 sp ti)(nil st8 dp ti b8)(t1 + ti 1))(j th (t1))))"), null);
  } else {
    return xaBeLeafRwR17SpecB(ref, an, bn, rs, args, avs, pse);
  }
}

/** Generate one XXH64 stripe round (`m-p = nil`) or lane-merge round (`m-p = t`) template string for lane `j`. */
export function xaBeLeafRwR17XxhS(mP: unknown, j: unknown, a: unknown): unknown {
  const k = al_str(j);
  if (al_truthy(mP)) {
    return ("(t" + k + " * v" + k + " kp2)(u" + k + "c rol t" + k + " 31)(u" + k + " * u" + k + "c kp1)(x" + k + " ^ " + a + " u" + k + ")(y" + k + " * x" + k + " kp1)(z" + k + " + y" + k + " kp4)");
  } else {
    return ("(w" + k + " ld64 pp si 1 " + al_str(a) + ")(m" + k + " * w" + k + " kp2)(q" + k + " + v" + k + " m" + k + ")(r" + k + " rol q" + k + " 31)(n" + k + " * r" + k + " kp1)");
  }
}

/** Exact upstream XXH64 R17 template (`rt_ffi_xxh64`, 4-lane stripe + 8/4/1 tail + avalanche). */
export function xaBeLeafRwR17Xxh64(rawSeedP: unknown): unknown {
  return xaBeLeafRwR17P(((
    al_truthy(rawSeedP)
      ? "((pw vb a1)(pb >> pw 3)(pp i2p pb)(nw vb a2)(nv >>s nw 3))(j kj (a3))("
      : "((pw vb a1)(pb >> pw 3)(pp i2p pb)(nw vb a2)(nv >>s nw 3)(kw vb a3)(kt & kw 7)(kf == kt 0))(b kf kfx nil kcl nil)((kfx nil((k0 >>s kw 3))(j kj (k0)))(kcl nil((k1 crti (sym rt_w1d_val_to_low_u64) a3))(j kj (k1))(\"cold\"))"
  ) + "(kj (kv)((g32 >= nv 32))(b g32 s0 nil sm nil))(s0 nil((v1a + kv kp1)(v10 + v1a kp2)(v20 + kv kp2)(v40 - kv kp1)(l32 - nv 32))(j sl (0 v10 v20 kv v40)))(sl (si v1 v2 v3 v4)((sc <= si l32))(b sc sb nil sd nil))(sb nil(" + xaBeLeafRwR17XxhS(null, 1n, 0n) + xaBeLeafRwR17XxhS(null, 2n, 8n) + xaBeLeafRwR17XxhS(null, 3n, 16n) + xaBeLeafRwR17XxhS(null, 4n, 24n) + "(si2 + si 32))(j sl (si2 n1 n2 n3 n4)))(sd nil((c1 rol v1 1)(c2 rol v2 7)(c3 rol v3 12)(c4 rol v4 18)(h0a + c1 c2)(h0b + c3 c4)(h00 + h0a h0b)" + xaBeLeafRwR17XxhS(true, 1n, "h00") + xaBeLeafRwR17XxhS(true, 2n, "z1") + xaBeLeafRwR17XxhS(true, 3n, "z2") + xaBeLeafRwR17XxhS(true, 4n, "z3") + ")(j ta (si z4)))(sm nil((hs + kv kp5))(j ta (0 hs)))(ta (ti h0)((h1 + h0 nv)(l8 - nv 8))(j t8h (ti h1)))(t8h (i8 h8)((c8 <= i8 l8))(b c8 t8b nil t4 nil))(t8b nil((w8 ld64 pp i8)(p8 * w8 kp2)(q8 rol p8 31)(k8 * q8 kp1)(x8 ^ h8 k8)(d8 rol x8 27)(e8 * d8 kp1)(h8n + e8 kp4)(i8n + i8 8))(j t8h (i8n h8n)))(t4 nil((l4 - nv 4)(c40 <= i8 l4))(b c40 t4b nil t1h (i8 h8)))(t4b nil((w40 ld32 pp i8)(w4z z64 w40)(k4 * w4z kp1)(x40 ^ h8 k4)(d4 rol x40 23)(e4 * d4 kp2)(h4n + e4 kp3)(i4n + i8 4))(j t1h (i4n h4n)))(t1h (i1 h1a)((c10 < i1 nv))(b c10 t1b nil av nil))(t1b nil((b10 ld8 pp i1)(b1z z64 b10)(k10 * b1z kp5)(x10 ^ h1a k10)(d1 rol x10 11)(h1n * d1 kp1)(i1n + i1 1))(j t1h (i1n h1n)))(av nil((av1 >> h1a 33)(av2 ^ h1a av1)(av3 * av2 kp2)(av4 >> av3 29)(av5 ^ av3 av4)(av6 * av5 kp3)(av7 >> av6 32)(hf ^ av6 av7)(rv crt (sym rt_w1d_u64_to_val) hf))(j _j (rv))))"), null);
}

/** R17 template builder for LEB128/ZigZag read (`zz-p = nil/t`) and write (`zz-p = nil/t`). */
export function xaBeLeafRwR17ReadLeb(zzP: unknown, pse: unknown): unknown {
  return xaBeLeafRwR17P((pse + "(ow vb a4)(ob >> ow 3)(fw vb a5)(fv >>s fw 3)(oa + ob fv)(op i2p oa)(ce >= sv ev))(b ce er nil f0 nil)((er nil((m1 hc -1))(j _j (m1)))(f0 nil((b0 ld8 pp sv)(z0 z64 b0)(c0 < z0 128)(p1 + sv 1))(b c0 st (z0 p1) lp0 nil))(lp0 nil((q0 & z0 127))(j lh (p1 q0 7)))(lh (p ac sh)((cs < sh 63))(b cs lb nil b9c nil))(lb nil((cp >= p ev))(b cp er nil lb2 nil))(lb2 nil((bi ld8 pp p)(bz z64 bi)(p2 + p 1)(bm & bz 127)(bs << bm sh)(q2 bor ac bs)(hi & bz 128)(cd == hi 0)(sh2 + sh 7))(b cd st (q2 p2) lh (p2 q2 sh2)))(b9c nil((cp9 >= p ev))(b cp9 er nil b9 nil))(b9 nil((b98 ld8 pp p)(b9z z64 b98)(ov9 u> b9z 1)(b9s << b9z 63)(q9 bor ac b9s)(p9 + p 1))(b ov9 er nil st (q9 p9)))" + (
    al_truthy(zzP)
      ? "(st (rv0 rp)((zs >> rv0 1)(za & rv0 1)(zn neg za)(zv ^ zs zn)(nil st64m op 0 zv)(rs << rp 3)(rw fw rs))(j _j (rw))))"
      : "(st (rv0 rp)((nil st64m op 0 rv0)(rs << rp 3)(rw fw rs))(j _j (rw))))"
  )), null);
}

/** Build R17 LEB128/ZigZag write template string (`zz-p` = zigzag, `raw-u-p` = untagged `raw-u64-mod` input). */
export function xaBeLeafRwR17WriteLeb(zzP: unknown, rawUP: unknown, pse: unknown): unknown {
  return xaBeLeafRwR17P((pse + (al_truthy(zzP) ? "(vw vb a4)(vs >>s vw 3)(vl << vs 1)(vr >>s vs 63)(u0 ^ vl vr)(ce >= sv ev))" : (al_truthy(rawUP) ? "(u0 + a4 0)(ce >= sv ev))" : "(vw vb a4)(u0 >> vw 3)(ce >= sv ev))")) + "(b ce er nil f0 nil)((er nil((m1 hc -1))(j _j (m1)))(f0 nil((c1 u< u0 128))(b c1 f1 nil ch (u0 1)))(f1 nil((b0 t8 u0)(nil st8 pp sv b0)(p1 + sv 1)(s1 << p1 3)(w1 fw s1))(j _j (w1)))(ch (tt nd)((ct u>= tt 128))(b ct cb nil ck nil))(cb nil((t2 >> tt 7)(n2 + nd 1))(j ch (t2 n2)))(ck nil((pe + sv nd)(ov > pe ev))(b ov er nil wh (sv u0)))(wh (wp wv)((cw2 u>= wv 128))(b cw2 wb nil wd nil))(wb nil((wm & wv 127)(wo bor wm 128)(w8 t8 wo)(nil st8 pp wp w8)(wp2 + wp 1)(wv2 >> wv 7))(j wh (wp2 wv2)))(wd nil((wf8 t8 wv)(nil st8 pp wp wf8)(wpf + wp 1)(ws << wpf 3)(ww fw ws))(j _j (ww))))"), null);
}

/** Second half of R17 specs (XXH64, JSON WS/special SWAR, `.rodata` span_eq, LEB128/ZigZag read/write). */
export function xaBeLeafRwR17SpecB(ref: unknown, an: unknown, bn: unknown, rs: unknown, args: unknown, avs: unknown, pse: unknown): unknown {
  const z0 = xaBeLeafIvConst(0n);
  const na = xaListLen(args);
  if ((al_equal(rs, "rt_ffi_xxh64") &&
    (na === 4n) &&
    al_truthy(xaBeLeafRwR17SpanOkP(nth(0n, avs), z0, nth(1n, avs))))) {
    const sn = xaBeLeafRwVname(nth(3n, args));
    const stg = (al_truthy(sn) ? ((ref.get("tags") ?? null).get(sn) ?? null) : null);
    const rawP = (
      al_truthy(sn)
        ? (al_equal(xaBeLeafRwTy(ref, sn), "i64") && al_equal(stg, "raw-u64-mod"))
        : null
    );
    const ok = (
      al_truthy(rawP)
        ? rawP
        : al_or(
          (vecp(nth(2n, avs)) ? xaBeLeafIvZ(nth(2n, avs)) : null),
          () => (al_equal(stg, "tagged-60-unsigned") || al_equal(stg, "tagged-61-signed"))
        )
    );
    if (al_truthy(ok)) {
      return xaBeLeafRwR17Xxh64(rawP);
    } else {
      return null;
    }
  } else if ((al_equal(rs, "rt_ffi_skip_json_ws") &&
    (na === 4n) &&
    al_truthy(xaBeLeafRwR17SpanOkP(nth(0n, avs), z0, nth(2n, avs))) &&
    al_truthy(xaBeLeafRwR17FixInP(nth(1n, avs), 0n, xaBeLeafIvSmax())) &&
    al_truthy(xaBeLeafRwR17LeDomP(ref, an, bn, nth(2n, args), nth(3n, args))))) {
    return xaBeLeafRwR17P((pse + ")(j h (sv))((h (i)((c < i ev))(b c b nil d nil))(b nil((b8 ld8 pp i)(bz z64 b8)(cg > bz 32))(b cg d nil b2 nil))(b2 nil((sh >> 4294977024 bz)(m & sh 1)(cw != m 0)(i1 + i 1))(b cw h (i1) d nil))(d nil((fs << i 3)(f fw fs))(j _j (f))))"), null);
  } else if ((al_equal(rs, "rt_ffi_find_json_special") &&
    (na === 4n) &&
    al_truthy(xaBeLeafRwR17SpanOkP(nth(0n, avs), z0, nth(2n, avs))) &&
    al_truthy(xaBeLeafRwR17FixInP(nth(1n, avs), 0n, xaBeLeafIvSmax())) &&
    al_truthy(xaBeLeafRwR17LeDomP(ref, an, bn, nth(2n, args), nth(3n, args))))) {
    return xaBeLeafRwR17P((pse + "(l8 - ev 8))(j sh (sv))((sh (i)((c1 <= i l8))(b c1 sb nil th (i)))(sb nil((w ld64 pp i)(q ^ w 2459565876494606882)(b ^ w 6655295901103053916)(w0 - w 2314885530818453536)(lo bor w w0)(q1 - q km01)(nq ~ q)(mq & q1 nq)(b1 - b km01)(nb ~ b)(mb & b1 nb)(m0 bor mq mb)(m1 bor lo m0)(m & m1 km80)(cm != m 0))(b cm ht nil sn nil))(ht nil((tz ctz m)(by >> tz 3)(fi + i by)(fs << fi 3)(f fw fs))(j _j (f)))(sn nil((i8 + i 8))(j sh (i8)))(th (ti)((c2 < ti ev))(b c2 tb nil ms nil))(tb nil((b8 ld8 pp ti)(bz z64 b8)(bd - bz 32)(s1 u> bd 95))(b s1 h2 nil tb2 nil))(tb2 nil((s3 == bz 34))(b s3 h2 nil tb3 nil))(tb3 nil((s4 == bz 92))(b s4 h2 nil tn nil))(h2 nil((ts << ti 3)(tw fw ts))(j _j (tw)))(tn nil((t1 + ti 1))(j th (t1)))(ms nil((es << ev 3)(ew2 fw es))(j _j (ew2))))"), null);
  } else if ((al_equal(rs, "rt_ffi_span_eq") && (na === 4n))) {
    const ro = (ref.get("ro") ?? null);
    const hi = (mapp(ro) ? xaBeLeafRwDop(ref, xaBeLeafRwVname(nth(3n, args)), "h.const") : null);
    const a0 = ((al_truthy(hi) && al_equal(xaBeLeafRwDty(hi), "val")) ? xaBeLeafRwArg(hi, 0n) : null);
    const re = (
      (pairp(a0) && al_eq(head(a0), sym("imm-data")) && ro.has(al_str(nth(1n, a0))))
        ? (ro.get(al_str(nth(1n, a0))) ?? null)
        : null
    );
    const sl = ((al_truthy(re) && al_eq(head(re), sym("str"))) ? nth(1n, re) : null);
    if ((al_truthy(sl) &&
      al_truthy(xaBeLeafRwR17SpanOkP(nth(0n, avs), nth(1n, avs), xaBeLeafIvConst((sl * 8n)))))) {
      return xaBeLeafRwR17P(("((pw vb a1)(pb >> pw 3)(ow vb a2)(ov >>s ow 3)(pa + pb ov)(pp i2p pa))(j h (0))((h (i)((c < i " + al_str(sl) + "))(b c b nil eq nil))(b nil((x1 ld8 pp i)(z1 z64 x1)(x2 ld8 a3 i 1 14)(z2 z64 x2)(ce == z1 z2))(b ce n nil nq nil))(n nil((i1 + i 1))(j h (i1)))(eq nil((vt hc t))(j _j (vt)))(nq nil((vn hc nil))(j _j (vn))))"), null);
    } else {
      return null;
    }
  } else if (((al_equal(rs, "rt_ffi_read_leb128_to") || al_equal(rs, "rt_ffi_read_zigzag_to")) &&
    (na === 6n) &&
    al_truthy(xaBeLeafRwR17SpanOkP(nth(0n, avs), z0, nth(2n, avs))) &&
    al_truthy(xaBeLeafRwR17FixInP(nth(1n, avs), 0n, xaBeLeafIvSmax())) &&
    al_truthy(xaBeLeafRwR17LeDomP(ref, an, bn, nth(2n, args), nth(3n, args))) &&
    al_truthy(xaBeLeafRwR17SpanOkP(nth(3n, avs), nth(4n, avs), xaBeLeafIvConst(64n))))) {
    return xaBeLeafRwR17ReadLeb(al_equal(rs, "rt_ffi_read_zigzag_to"), pse);
  } else if (((al_equal(rs, "rt_ffi_write_leb128") || al_equal(rs, "rt_ffi_write_zigzag")) &&
    (na === 5n) &&
    al_truthy(xaBeLeafRwR17SpanOkP(nth(0n, avs), z0, nth(2n, avs))) &&
    al_truthy(xaBeLeafRwR17FixInP(nth(1n, avs), 0n, xaBeLeafIvSmax())) &&
    al_truthy(xaBeLeafRwR17LeDomP(ref, an, bn, nth(2n, args), nth(3n, args))))) {
    const zzP = al_equal(rs, "rt_ffi_write_zigzag");
    const vn = xaBeLeafRwVname(nth(4n, args));
    const rawP = (
      (!al_truthy(zzP))
        ? (
          al_truthy(vn)
            ? (
              al_equal(xaBeLeafRwTy(ref, vn), "i64") &&
              al_equal(((ref.get("tags") ?? null).get(vn) ?? null), "raw-u64-mod")
            )
            : null
        )
        : null
    );
    const vok = (al_truthy(zzP) ? (vecp(nth(3n, avs)) ? xaBeLeafIvZ(nth(3n, avs)) : null) : (al_truthy(rawP) ? true : xaBeLeafRwR17FixInP(nth(3n, avs), 0n, xaBeLeafIvSmax())));
    if (al_truthy(vok)) {
      return xaBeLeafRwR17WriteLeb(zzP, rawP, pse);
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** True when `so <= eo` is proven at block `bn` by intervals or a strictly dominating single-entry compare edge. */
export function xaBeLeafRwR17LeDomP(ref: unknown, an: unknown, bn: unknown, so: unknown, eo: unknown): unknown {
  return (
    (xaBeLeafIvHi(xaBeLeafRwAv(an, bn, so)) <= xaBeLeafIvLo(xaBeLeafRwAv(an, bn, eo)))
      ? true
      : (() => {
        const bi = xaBeLeafIvBidx(an, bn);
        const cfg = (an.get("cfg") ?? null);
        const sk = (
          (pairp(so) && al_eq(head(so), sym("var")))
            ? xaBeLeafIvCkey((an.get("cfg") ?? null), nth(1n, so))
            : null
        );
        const ek = (
          (pairp(eo) && al_eq(head(eo), sym("var")))
            ? xaBeLeafIvCkey((an.get("cfg") ?? null), nth(1n, eo))
            : null
        );
        return (
          al_truthy(bi)
            ? (
              al_truthy(sk)
                ? (
                  al_truthy(ek)
                    ? xaBeLeafRwR17LeWalk(ref, cfg, (an.get("idom") ?? null), bi, sk, ek, (ref.get("order") ?? null))
                    : null
                )
                : null
            )
            : null
        );
      })()
  );
}

export function xaBeLeafRwR17LeWalk(ref: unknown, cfg: unknown, idom: unknown, bi: unknown, sk: unknown, ek: unknown, ns: unknown): unknown {
  if ((ns === null)) {
    return null;
  } else {
    const pn = head(ns);
    const b = xaBeLeafRwBlk(ref, pn);
    const ta = ((al_truthy(b) && al_equal(xaBeLeafRwTop(b), "br")) ? xaAirTermArgs(xaBeLeafRbTerm(b)) : null);
    const ci = (al_truthy(ta) ? xaBeLeafRwDinst(ref, xaBeLeafRwVname(head(ta))) : null);
    const op = (al_truthy(ci) ? xaBeLeafRwOp(ci) : "");
    const a0 = (al_truthy(ci) ? xaBeLeafRwVname(xaBeLeafRwArg(ci, 0n)) : null);
    const a1 = (al_truthy(ci) ? xaBeLeafRwVname(xaBeLeafRwArg(ci, 1n)) : null);
    const k0 = (al_truthy(a0) ? xaBeLeafIvCkey(cfg, a0) : null);
    const k1 = (al_truthy(a1) ? xaBeLeafIvCkey(cfg, a1) : null);
    const ltP = (al_equal(op, "l.lt") || al_equal(op, "l.le"));
    const gtP = (al_equal(op, "l.gt") || al_equal(op, "l.ge"));
    const slot = ((al_equal(k0, sk) && al_equal(k1, ek)) ? (al_truthy(ltP) ? 1n : (al_truthy(gtP) ? 2n : 0n)) : ((al_equal(k0, ek) && al_equal(k1, sk)) ? (al_truthy(gtP) ? 1n : (al_truthy(ltP) ? 2n : 0n)) : 0n));
    const tn = ((slot > 0n) ? nth(1n, nth(slot, ta)) : null);
    const tbi = (al_truthy(tn) ? ((cfg.get("bidx") ?? null).get(tn) ?? null) : null);
    if ((al_truthy(tbi) &&
      al_truthy(xaBeLeafRwSingleEntryP(ref, tn, pn, slot)) &&
      al_truthy(xaBeLeafIvDomP(idom, tbi, bi)))) {
      return true;
    } else {
      return xaBeLeafRwR17LeWalk(ref, cfg, idom, bi, sk, ek, tail(ns));
    }
  }
}

/** True when runtime symbol `rs` is one of the 14 pure borrowed-slice FFI routines expanded by R17. */
export function xaBeLeafRwR17SymP(rs: unknown): unknown {
  return (
    stringp(rs)
      ? (
        (al_len(rs) >= 12n)
          ? (
            al_truthy(stringEqAt(rs, 0n, "rt_ffi_"))
              ? xaSetHas(
                rs,
                " rt_ffi_crc32c rt_ffi_find_byte rt_ffi_memeq rt_ffi_memset rt_ffi_memcpy rt_ffi_copy_at rt_ffi_xxh64 rt_ffi_skip_json_ws rt_ffi_find_json_special rt_ffi_span_eq rt_ffi_read_leb128_to rt_ffi_read_zigzag_to rt_ffi_write_leb128 rt_ffi_write_zigzag "
              )
              : null
          )
          : null
      )
      : null
  );
}

/** (R17) Checked borrowed-slice FFI call expansion for `dn = (call.rt (sym rt_ffi_*) ...)`. */
export function xaBeLeafRwR17(ref: unknown, dn: unknown): unknown {
  const d = xaBeLeafRwDef(ref, dn);
  const bn = ((al_truthy(d) && (!(al_eq(tail(d), sym("param"))))) ? head(d) : null);
  const ci = (al_truthy(bn) ? tail(d) : null);
  const rs = (al_truthy(ci) ? xaBeLeafRwRtSym(ci) : "");
  const args = (al_truthy(ci) ? xaAirInstArgs(ci) : null);
  const capOk = xaAirCapAllowedP(
    xaAirCapBit("ffi"),
    (() => {
      const c = (ref.get("caps") ?? null);
      if ((c === null)) {
        return 0n;
      } else {
        return c;
      }
    })()
  );
  if ((!(al_truthy(capOk) &&
    al_truthy(xaBeLeafRwR17SymP(rs)) &&
    ((!(al_equal(rs, "rt_ffi_crc32c"))) || al_truthy((ref.get("crc-ok") ?? null)))))) {
    return sym("fail");
  } else {
    const ra = xaBeLeafRwAn(ref);
    const ref1 = head(ra);
    const an = tail(ra);
    const b = xaBeLeafRwBlk(ref1, bn);
    const sp = (
      (al_truthy(b) && (!(al_eq(an, sym("fail")))))
        ? xaBeLeafRwR9gSplit(xaBeLeafRbInsts(b), ci, null)
        : null
    );
    const spec = (
      al_truthy(sp)
        ? xaBeLeafRwR17Spec(ref1, an, bn, rs, args, xaBeLeafRwR17Avs(ref1, an, bn, tail(args), null), head(sp))
        : null
    );
    if ((spec === null)) {
      return sym("fail");
    } else {
      const fr = xaBeLeafRwFresh(ref1, (dn + "_r"));
      const p = head(fr);
      const r0 = (
        al_equal(rs, "rt_ffi_crc32c")
          ? (() => {
            const ro0 = (tail(fr).get("ro") ?? null);
            return mapPut(tail(fr), "ro", mapPut((mapp(ro0) ? ro0 : new Map()), "__leaf_crc32c_t0", [sym("i32v"), 256n, null]));
          })()
          : tail(fr)
      );
      const env = xaBeLeafRwR17Env([sym("a1"), sym("a2"), sym("a3"), sym("a4"), sym("a5")], tail(args), new Map());
      const preIs = xaBeLeafRwR17Eis(p, env, nth(0n, spec), null);
      const preTm = xaBeLeafRwR17Etm(p, env, nth(1n, spec));
      const bs0 = xaBeLeafRwR17Ebs(p, env, nth(2n, spec), null);
      const bp = nth(3n, spec);
      const blks = (
        al_truthy(bp)
          ? cons(xaBeLeafRbMk((p + "_bl"), null, null, xaBeLeafRwBailTerm(), ["cold"]), bs0)
          : bs0
      );
      return xaBeLeafRwR17Commit(r0, bn, b, head(sp), tail(tail(sp)), dn, preIs, preTm, blks, (p + "_j"), "val", (al_truthy(bp) ? (p + "_bl") : null));
    }
  }
}

export function xaBeLeafRwR17Env(ks: unknown, xs: unknown, m: unknown): unknown {
  if (((ks === null) || (xs === null))) {
    return m;
  } else {
    return xaBeLeafRwR17Env(tail(ks), tail(xs), mapPut(m, head(ks), head(xs)));
  }
}

