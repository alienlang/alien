// [Alien pure view (ts) | 158 fns, 0 structs | 0 effectful]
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
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/**
 * True when outlined shadow-frame prologue/epilogue helpers may be emitted strictly as a matched pair.
 * Disabled for functions with catch/try handlers (`has-hnd`) so `$fp`/`tprev` always use local-based restoration.
 */
export function xaBeWasmOutlinedFrameP(fx: unknown, mc: unknown): unknown {
  const ng = (fx.get("noguard") ?? null);
  return (
    al_bool((!(al_truthy((fx.get("has-hnd") ?? null))))) &&
    (
      al_bool((!(xaBeWasmFnInfo("__wasm_epi", mc) === null))) &&
      (
        al_bool((!(xaBeWasmFnInfo("__wasm_epi1", mc) === null))) &&
        (
          al_bool((!(xaBeWasmFnInfo((al_truthy(ng) ? "__wasm_pro_ng" : "__wasm_pro"), mc) === null))) &&
          al_bool((!(xaBeWasmFnInfo((al_truthy(ng) ? "__wasm_pro0_ng" : "__wasm_pro0"), mc) === null)))
        )
      )
    )
  );
}

/** Emit the frame epilogue (restore $fp and $ssp from [$fp] and $fp + 8 via `__wasm_epi`, paired with `__wasm_pro*`). */
export function xaBeWasmEpi(fx: unknown, mc: unknown, acc: unknown): unknown {
  if ((!(al_truthy((fx.get("framed") ?? null))))) {
    return acc;
  } else if (al_truthy(xaBeWasmOutlinedFrameP(fx, mc))) {
    return xaObjWasmCall(nth(0n, xaBeWasmFnInfo("__wasm_epi", mc)), acc);
  } else {
    const a1 = xaBeWasmAsm(
      acc,
      lget((fx.get("tprev") ?? null)),
      gset(xaBeWasmGFp()),
      lget((fx.get("tsb") ?? null)),
      op(173n),
      i64(al_wrap((8n * al_wrap(((fx.get("N") ?? null) + 2n))))),
      op(124n),
      gset(xaBeWasmGSsp())
    );
    if (al_truthy(xaBeWasmO(mc, "compact"))) {
      return xaBeWasmSyncTsbFromFp((fx.get("ti") ?? null), a1);
    } else {
      return a1;
    }
  }
}

/**
 * Scan instructions of one block for acyclic bounded-depth `noframe-nat` analysis: tracks `(all-bad all-cs hot-bad hot-cs)`.
 * Under `cold-wrap`, safepoints in `(attrs cold)` blocks push their own `__wasm_pro`, so they are excluded from `hot-cs`.
 */
export function xaBeWasmNfScanInsts(insts: unknown, i: unknown, n: unknown, coldP: unknown, known: unknown, nogc: unknown, ab: unknown, ac: unknown, hb: unknown, hc: unknown): unknown {
  if ((i >= n)) {
    return [ab, ac, hb, hc];
  } else {
    const ins = xaAirVInstAt(insts, i);
    const op = al_str(xaAirInstOp(ins));
    if ((!al_truthy(xaBeWasmCallOpP(op)))) {
      return xaBeWasmNfScanInsts(insts, al_wrap((i + 1n)), n, coldP, known, nogc, ab, ac, hb, hc);
    } else {
      const dirP = (al_equal(op, "call") || (al_equal(op, "call.u") || al_equal(op, "call.rt")));
      const nm = (al_truthy(dirP) ? xaAirVCalleeName(xaAirInstArgs(ins)) : null);
      const rtLeaf = (al_equal(op, "call.rt") ? (stringp(nm) ? xaBeWasmRtNogcP(nm) : null) : null);
      const knownP = (al_truthy(dirP) ? (stringp(nm) && al_bool((!((known.get(nm) ?? null) === null)))) : null);
      const cwrapSp = (al_truthy(coldP) ? xaBeWasmSafepointP(ins, nogc) : null);
      const ab1 = (al_truthy(ab) ? ab : (al_bool((!al_truthy(rtLeaf))) && al_bool((!al_truthy(knownP)))));
      const ac1 = ((al_truthy(knownP) && (!al_truthy(rtLeaf))) ? cons(nm, ac) : ac);
      const hb1 = (
        al_truthy(cwrapSp)
          ? hb
          : (al_truthy(hb) ? hb : (al_bool((!al_truthy(rtLeaf))) && al_bool((!al_truthy(knownP)))))
      );
      const hc1 = ((al_truthy(cwrapSp) || al_truthy(rtLeaf) || (!al_truthy(knownP))) ? hc : cons(nm, hc));
      return xaBeWasmNfScanInsts(insts, al_wrap((i + 1n)), n, coldP, known, nogc, ab1, ac1, hb1, hc1);
    }
  }
}

/**
 * Scan one terminator for `xa-be-wasm-noframe-nat-set`: tracks `(all-bad all-cs hot-bad hot-cs tail-cs)`.
 * Under `--wasm-no-tail-call`, tail calls grow the native stack and go into `all-cs`/`hot-cs`; otherwise direct tail
 * calls are recorded in `tail-cs` (zero-weight edges so mixed `call` + `return_call` cycles never appear acyclic).
 */
export function xaBeWasmNfScanTerm(tm: unknown, coldP: unknown, noTcP: unknown, known: unknown, ab: unknown, ac: unknown, hb: unknown, hc: unknown, tc: unknown): unknown {
  if ((tm === null)) {
    return [ab, ac, hb, hc, tc];
  } else {
    const op = al_str(xaAirTermOp(tm));
    if ((al_equal(op, "tailcall") || al_equal(op, "tailcall.u") || al_equal(op, "tailcall.rt"))) {
      const nm = xaAirVCalleeName(xaAirTermArgs(tm));
      const rtLeaf = (al_equal(op, "tailcall.rt") ? (stringp(nm) ? xaBeWasmRtNogcP(nm) : null) : null);
      const knownP = (stringp(nm) && al_bool((!((known.get(nm) ?? null) === null))));
      const bad = (al_bool((!al_truthy(rtLeaf))) && al_bool((!al_truthy(knownP))));
      if (al_truthy(noTcP)) {
        const ac1 = ((al_truthy(knownP) && (!al_truthy(rtLeaf))) ? cons(nm, ac) : ac);
        const hc1 = ((al_truthy(knownP) && (!al_truthy(rtLeaf))) ? cons(nm, hc) : hc);
        return [(al_truthy(ab) ? ab : bad), ac1, (al_truthy(hb) ? hb : bad), hc1, tc];
      } else {
        const tc1 = ((al_truthy(knownP) && (!al_truthy(rtLeaf))) ? cons(nm, tc) : tc);
        return [(al_truthy(ab) ? ab : bad), ac, (al_truthy(hb) ? hb : bad), hc, tc1];
      }
    } else if (al_equal(op, "tailcall.clo")) {
      return [true, ac, true, hc, tc];
    } else {
      return [ab, ac, hb, hc, tc];
    }
  }
}

/** Scan all blocks of one function for `xa-be-wasm-noframe-nat-set`. */
export function xaBeWasmNfScanBlks(blks: unknown, i: unknown, n: unknown, noTcP: unknown, known: unknown, nogc: unknown, ab: unknown, ac: unknown, hb: unknown, hc: unknown, tc: unknown): unknown {
  if ((i >= n)) {
    return [ab, ac, hb, hc, tc];
  } else {
    const b = xaAirVBlkAt(blks, i);
    const coldP = xaAirVHasAttrP(xaAirBlkAttrs(b), "cold");
    const insts = xaAirBlkInsts(b);
    const r1 = xaBeWasmNfScanInsts(insts, 0n, xaAirVNinsts(insts), coldP, known, nogc, ab, ac, hb, hc);
    const r2 = xaBeWasmNfScanTerm(xaAirBlkTerm(b), coldP, noTcP, known, nth(0n, r1), nth(1n, r1), nth(2n, r1), nth(3n, r1), tc);
    return xaBeWasmNfScanBlks(blks, al_wrap((i + 1n)), n, noTcP, known, nogc, nth(0n, r2), nth(1n, r2), nth(2n, r2), nth(3n, r2), nth(4n, r2));
  }
}

/** Build per-function call-depth summaries `(name all-bad all-cs hot-bad hot-cs tail-cs)` across `fns`. */
export function xaBeWasmNfSummaries(fns: unknown, known: unknown, nogc: unknown, noTcP: unknown, acc: unknown): unknown {
  if ((fns === null)) {
    return acc;
  } else {
    const f = head(fns);
    const blks = xaAirFnBlocks(f);
    const r = xaBeWasmNfScanBlks(blks, 0n, xaAirVNblks(blks), noTcP, known, nogc, null, null, null, null, null);
    return xaBeWasmNfSummaries(tail(fns), known, nogc, noTcP, cons(cons(xaAirFnName(f), r), acc));
  }
}

/** True when every callee name in `cs` is present in set `prev`. */
export function xaBeWasmNfAllInP(cs: unknown, prev: unknown): unknown {
  if ((cs === null)) {
    return true;
  } else if (((prev.get(head(cs)) ?? null) === null)) {
    return null;
  } else {
    return xaBeWasmNfAllInP(tail(cs), prev);
  }
}

/** Build reverse tail-call adjacency map `callee -> (callers ...)` from summaries `sums`. */
export function xaBeWasmNfTailRev(sums: unknown, rev: unknown): unknown {
  if ((sums === null)) {
    return rev;
  } else {
    const s = head(sums);
    return xaBeWasmNfTailRev(tail(sums), xaBeWasmGcAddCallers(nth(5n, s), nth(0n, s), rev));
  }
}

/** Collect summary names absent from candidate set `cand` as worklist seeds for tail-closure pruning. */
export function xaBeWasmNfOutsideSeeds(sums: unknown, cand: unknown, acc: unknown): unknown {
  if ((sums === null)) {
    return acc;
  } else {
    const nm = nth(0n, head(sums));
    return xaBeWasmNfOutsideSeeds(tail(sums), cand, (((cand.get(nm) ?? null) === null) ? cons(nm, acc) : acc));
  }
}

/**
 * Greatest-fixpoint tail closure of `cand`: removes every function that can reach a node outside `cand` via
 * zero-weight tail-call edges (rejecting mixed `call` + `return_call` cycles like `F -> call G -> return_call F`).
 */
export function xaBeWasmNfTailClose(sums: unknown, cand: unknown, tailRev: unknown): unknown {
  const seeds = xaBeWasmNfOutsideSeeds(sums, cand, null);
  const bad = xaBeWasmGcClose(seeds, tailRev, new Map());
  return xaBeWasmNfKeepNotBad(sums, bad, new Map());
}

/** Keep every summary name in `sums` absent from pruned set `bad`. */
export function xaBeWasmNfKeepNotBad(sums: unknown, bad: unknown, acc: unknown): unknown {
  if ((sums === null)) {
    return acc;
  } else {
    const nm = nth(0n, head(sums));
    return xaBeWasmNfKeepNotBad(tail(sums), bad, (((bad.get(nm) ?? null) === null) ? mapPut(acc, nm, true) : acc));
  }
}

/** One bottom-up bounded-depth step (`use-hot` selects hot-only non-tail edges for `cold-wrap`), closed under tail edges. */
export function xaBeWasmNfStep(sums: unknown, prev: unknown, useHot: unknown, tailRev: unknown): unknown {
  return xaBeWasmNfTailClose(sums, xaBeWasmNfStepRaw(sums, prev, useHot, new Map()), tailRev);
}

/** Raw local depth check before tail-edge closure. */
export function xaBeWasmNfStepRaw(sums: unknown, prev: unknown, useHot: unknown, acc: unknown): unknown {
  if ((sums === null)) {
    return acc;
  } else {
    const s = head(sums);
    const nm = nth(0n, s);
    const bad = (al_truthy(useHot) ? nth(3n, s) : nth(1n, s));
    const cs = (al_truthy(useHot) ? nth(4n, s) : nth(2n, s));
    return xaBeWasmNfStepRaw(tail(sums), prev, useHot, (((!al_truthy(bad)) && al_truthy(xaBeWasmNfAllInP(cs, prev))) ? mapPut(acc, nm, true) : acc));
  }
}

/**
 * Inter-procedural acyclic bounded-depth non-tail call sets `(hot-d0 hot-d2 all-d2)` for Wasm32 shadow-frame
 * elision (with zero-weight tail-edge closure so mixed call/tailcall cycles keep frames): `all-d2` needs zero
 * `nat` reserve when `K=S=R=0`; `hot-d0` (zero hot calls) and `hot-d2` (depth `<= 2`) enable cold-only shrink-wrap.
 */
export function xaBeWasmNoframeNatSet(fns: unknown, nogc: unknown, noTcP: unknown): unknown {
  const known = xaBeWasmFnNameSet(fns, new Map());
  const sums = xaBeWasmNfSummaries(fns, known, nogc, noTcP, null);
  const trev = xaBeWasmNfTailRev(sums, new Map());
  const d0 = xaBeWasmNfStep(sums, new Map(), null, trev);
  const d1 = xaBeWasmNfStep(sums, d0, null, trev);
  const d2 = xaBeWasmNfStep(sums, d1, null, trev);
  const hd0 = xaBeWasmNfStep(sums, new Map(), true, trev);
  const hd2 = xaBeWasmNfStep(sums, d1, true, trev);
  return [hd0, hd2, d2];
}

/** True when no instruction in `insts` is a safepoint under `nogc`. */
export function xaBeWasmInstsNoSpP(insts: unknown, i: unknown, n: unknown, nogc: unknown): unknown {
  if ((i >= n)) {
    return true;
  } else if (al_truthy(xaBeWasmSafepointP(xaAirVInstAt(insts, i), nogc))) {
    return null;
  } else {
    return xaBeWasmInstsNoSpP(insts, al_wrap((i + 1n)), n, nogc);
  }
}

/**
 * True when every safepoint in `blks` lies inside an `(attrs cold)` block and no terminator has a ret-guard or
 * `tailcall.clo` (safe to shrink-wrap `__wasm_pro` / `__wasm_epi` strictly around cold safepoint instructions).
 */
export function xaBeWasmAllSpColdP(blks: unknown, i: unknown, n: unknown, nogc: unknown): unknown {
  if ((i >= n)) {
    return true;
  } else {
    const b = xaAirVBlkAt(blks, i);
    const coldP = xaAirVHasAttrP(xaAirBlkAttrs(b), "cold");
    const tm = xaAirBlkTerm(b);
    const top = ((tm === null) ? "" : al_str(xaAirTermOp(tm)));
    const tmBad = (
      al_bool((!(tm === null))) &&
      (al_equal(top, "tailcall.clo") || al_bool((!(xaBeWasmRetguard(xaAirTermAttrs(tm)) === null))))
    );
    const insts = xaAirBlkInsts(b);
    if (al_truthy(tmBad)) {
      return null;
    } else if (((!al_truthy(coldP)) &&
      (!(al_truthy(xaBeWasmInstsNoSpP(insts, 0n, xaAirVNinsts(insts), nogc)))))) {
      return null;
    } else {
      return xaBeWasmAllSpColdP(blks, al_wrap((i + 1n)), n, nogc);
    }
  }
}

/** Emit the frame prologue via outlined `__wasm_pro0` (strictly N=0, R=0, tot=16) or `__wasm_pro`, paired with epilogue. */
export function xaBeWasmPro(fx: unknown, mc: unknown, acc: unknown): unknown {
  if ((!(al_truthy((fx.get("framed") ?? null))))) {
    return acc;
  } else {
    const n = (fx.get("N") ?? null);
    const rb = (fx.get("R") ?? null);
    const tot = al_wrap((al_wrap((8n * al_wrap((n + 2n)))) + rb));
    const ng = (fx.get("noguard") ?? null);
    const outP = xaBeWasmOutlinedFrameP(fx, mc);
    if ((al_truthy(outP) && (n === 0n) && (rb === 0n))) {
      const _chk = (
        (tot === 16n)
          ? true
          : (() => { throw new Error("xa-be-wasm: __wasm_pro0 requires tot == 16"); })()
      );
      return xaObjWasmCall(nth(0n, xaBeWasmFnInfo((al_truthy(ng) ? "__wasm_pro0_ng" : "__wasm_pro0"), mc)), acc);
    } else if ((al_truthy(outP) &&
      (n === 0n) &&
      (al_len((fx.get("alloca") ?? null)) === 0n) &&
      (!(xaBeWasmFnInfo((al_truthy(ng) ? "__wasm_pro_nat_ng" : "__wasm_pro_nat"), mc) === null)))) {
      return xaBeWasmAsm(
        acc,
        i32(tot),
        call(nth(0n, xaBeWasmFnInfo((al_truthy(ng) ? "__wasm_pro_nat_ng" : "__wasm_pro_nat"), mc)))
      );
    } else if (al_truthy(outP)) {
      const pinfo = xaBeWasmFnInfo((al_truthy(ng) ? "__wasm_pro_ng" : "__wasm_pro"), mc);
      const a0 = xaBeWasmAsm(acc, i32(tot), i32(rb), i32(n), call(nth(0n, pinfo)));
      if (((rb > 0n) && (al_len((fx.get("alloca") ?? null)) > 0n))) {
        return xaBeWasmAsm(a0, ltee((fx.get("tsb") ?? null)), i32(rb), op(107n), lset((fx.get("tlow") ?? null)));
      } else {
        return xaObjWasmLocalSet((fx.get("tsb") ?? null), a0);
      }
    } else {
      const ta = (fx.get("ta") ?? null);
      const lim = (al_truthy(ng) ? xaBeWasmShadowLo() : xaBeWasmShadowSoft());
      const err = xaBeWasmFidx((al_truthy(ng) ? "rt_wasm_stack_trap" : "rt_sb_stack_err"), mc);
      const a0 = xaBeWasmAsm(
        acc,
        gget(xaBeWasmGSsp()),
        i64(tot),
        op(125n),
        ltee(ta),
        i64(lim),
        op(83n),
        if_(64n),
        call(err),
        unreach(),
        end(),
        lget(ta),
        op(167n),
        lset((fx.get("tlow") ?? null)),
        lget(ta),
        i64(rb),
        op(124n),
        op(167n),
        lset((fx.get("tsb") ?? null)),
        gget(xaBeWasmGFp()),
        lset((fx.get("tprev") ?? null)),
        lget((fx.get("tsb") ?? null)),
        lget((fx.get("tprev") ?? null)),
        mem(55n, 3n, al_wrap((8n * al_wrap((n + 1n))))),
        lget((fx.get("tsb") ?? null)),
        i64(n),
        mem(55n, 3n, al_wrap((8n * n)))
      );
      const a1 = (
        (n > 0n)
          ? xaBeWasmAsm(a0, lget((fx.get("tsb") ?? null)), i32(0n), i32(al_wrap((8n * n))), mfill())
          : a0
      );
      const __th_1 = a1;
      const __th_2 = xaObjWasmLocalGet((fx.get("tsb") ?? null), __th_1);
      const __th_3 = xaObjWasmOp(173n, __th_2);
      const __th_4 = xaObjWasmI64Const(al_wrap((8n * al_wrap((n + 1n)))), __th_3);
      const __th_5 = xaObjWasmOp(124n, __th_4);
      const __th_6 = xaObjWasmGlobalSet(xaBeWasmGFp(), __th_5);
      const __th_7 = xaObjWasmLocalGet(ta, __th_6);
      return xaObjWasmGlobalSet(xaBeWasmGSsp(), __th_7);
    }
  }
}

/** Index of an edge target in the emitted block order. */
export function xaBeWasmEdgeIdx(bref: unknown, fx: unknown): unknown {
  return ((fx.get("bidx") ?? null).get(xaAirVOpArg1(bref)) ?? null);
}

/** Number of structured labels already closed upon entering b. */
export function xaBeWasmLabelLevel(fx: unknown, b: unknown): unknown {
  return ((fx.get("label-levels") ?? null).get(b) ?? null);
}

/** Translate a forward edge into its Wasm label depth, using `lstack` under structured CFG or failing closed. */
export function xaBeWasmFwdDepth(bi: unknown, j: unknown, d: unknown, fx: unknown): unknown {
  const ls = (fx.get("lstack") ?? null);
  if ((!(ls === null))) {
    return xaBeWasmScfgDepth(sym("blk"), j, d, ls);
  } else {
    const level = xaBeWasmLabelLevel(fx, j);
    if ((level <= xaBeWasmLabelLevel(fx, al_wrap((j - 1n))))) {
      throw new Error("xa-be-wasm: missing forward branch label");
    } else {
      return al_wrap((al_wrap((al_wrap((level - xaBeWasmLabelLevel(fx, bi))) - 1n)) + d));
    }
  }
}

/** Emit the copy of an edge (sequential direct stores when conflict-free, else parallel stack copy). */
export function xaBeWasmEdgeCopy(bref: unknown, j: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  return xaBeWasmEdgeCopyOpt(xaAirVOpArg2(bref), ((fx.get("bparams") ?? null).get(j) ?? null), fx, mc, acc);
}

/** Assign block-parameter locals and branch, omitting the jump on a top-level fallthrough. */
export function xaBeWasmEdge(bref: unknown, bi: unknown, d: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const j = xaBeWasmEdgeIdx(bref, fx);
  const r = xaBeWasmEdgeCopy(bref, j, fx, mc, acc);
  const a1 = head(r);
  return cons(
    (((j === al_wrap((bi + 1n))) && (d === 0n)) ? a1 : ((j > bi) ? xaObjWasmBr(xaBeWasmFwdDepth(bi, j, d, fx), a1) : xaBeWasmBackEdge(bi, j, d, fx, a1))),
    tail(r)
  );
}

/** Jump back to the enclosing Wasm loop directly under structured CFG, or via `$tpc` dispatch for irreducible CFGs. */
export function xaBeWasmBackEdge(bi: unknown, j: unknown, d: unknown, fx: unknown, acc: unknown): unknown {
  const ls = (fx.get("lstack") ?? null);
  if ((!(ls === null))) {
    return xaObjWasmBr(xaBeWasmScfgDepth(sym("loop"), j, d, ls), acc);
  } else {
    const route = (fx.get("dispatch") ?? null);
    const a1 = (
      (route === null)
        ? acc
        : xaObjWasmLocalSet((fx.get("tpc") ?? null), xaObjWasmI32Const((route.get(j) ?? null), acc))
    );
    const depth = al_wrap(((fx.get("nlabels") ?? null) - xaBeWasmLabelLevel(fx, bi)));
    return xaObjWasmBr(al_wrap((depth + d)), a1);
  }
}

/** Push edge arguments converted to the target parameters' valtypes. */
export function xaBeWasmEdgePush(eargs: unknown, params: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  if (((eargs === null) && (params === null))) {
    return cons(acc, mc);
  } else if (((eargs === null) || (params === null))) {
    throw new Error(("xa-be-wasm: block argument count mismatch in " + al_str((fx.get("name") ?? null))));
  } else {
    const r = xaBeWasmOp(head(eargs), xaBeWasmLvt(head(params), fx), null, fx, mc, acc);
    return xaBeWasmEdgePush(tail(eargs), tail(params), fx, tail(r), head(r));
  }
}

/** Pop edge values into the target parameter locals or shadow slots (reverse order). */
export function xaBeWasmEdgePop(rparams: unknown, fx: unknown, acc: unknown): unknown {
  if ((rparams === null)) {
    return acc;
  } else {
    const nm = head(rparams);
    const srm = (fx.get("slot-res") ?? null);
    const sk = ((srm === null) ? null : (srm.get(nm) ?? null));
    if ((!(sk === null))) {
      const wm = (fx.get("wslot-m") ?? null);
      const wf = ((wm === null) ? null : (wm.get(sk) ?? null));
      return xaBeWasmEdgePop(tail(rparams), fx, (
        (!(wf === null))
          ? xaObjWasmCall(wf, acc)
          : (() => {
            const ta = (fx.get("ta") ?? null);
            const __th_1 = acc;
            const __th_2 = xaObjWasmLocalSet(ta, __th_1);
            const __th_3 = xaObjWasmLocalGet((fx.get("tsb") ?? null), __th_2);
            const __th_4 = xaObjWasmLocalGet(ta, __th_3);
            return xaObjWasmMem(55n, 3n, al_wrap((8n * sk)), __th_4);
          })()
      ));
    } else {
      return xaBeWasmEdgePop(tail(rparams), fx, xaObjWasmLocalSet(xaBeWasmLoc(nm, fx), acc));
    }
  }
}

/** A no-argument forward non-fallthrough edge (or structured back-edge) can branch on i32 directly via `br_if`. */
export function xaBeWasmBrifP(bref: unknown, bi: unknown, fx: unknown): unknown {
  const j = xaBeWasmEdgeIdx(bref, fx);
  return (
    al_bool((xaAirVOpArg2(bref) === null)) &&
    (
      al_bool((j > al_wrap((bi + 1n)))) ||
      (al_bool((!((fx.get("lstack") ?? null) === null))) && al_bool((j <= bi)))
    )
  );
}

/** Emit `br_if` to the compact label of a no-argument forward edge or structured loop header. */
export function xaBeWasmBrif(bref: unknown, bi: unknown, d: unknown, fx: unknown, acc: unknown): unknown {
  const j = xaBeWasmEdgeIdx(bref, fx);
  if ((j <= bi)) {
    return xaObjWasmBrIf(xaBeWasmScfgDepth(sym("loop"), j, d, (fx.get("lstack") ?? null)), acc);
  } else {
    return xaObjWasmBrIf(xaBeWasmFwdDepth(bi, j, d, fx), acc);
  }
}

/** An edge to the next emitted block can fall through after assigning its arguments. */
export function xaBeWasmFallP(bref: unknown, bi: unknown, fx: unknown): unknown {
  return al_bool((xaBeWasmEdgeIdx(bref, fx) === al_wrap((bi + 1n))));
}

/** Emit a conditional arm, treating the immediate successor as fallthrough out of the `if`. */
export function xaBeWasmBrArm(bref: unknown, bi: unknown, d: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  if (al_truthy(xaBeWasmFallP(bref, bi, fx))) {
    return xaBeWasmEdgeCopy(bref, al_wrap((bi + 1n)), fx, mc, acc);
  } else {
    return xaBeWasmEdge(bref, bi, d, fx, mc, acc);
  }
}

/** Emit a top-level conditional terminator, folding negated treed comparisons directly into inverted opcodes. */
export function xaBeWasmEmitBr(args: unknown, bi: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const c0 = nth(0n, args);
  const bt = nth(1n, args);
  const bf = nth(2n, args);
  const tf = xaBeWasmFallP(bt, bi, fx);
  const ff = xaBeWasmFallP(bf, bi, fx);
  if (al_truthy(xaBeWasmBrifP(bt, bi, fx))) {
    const r0 = xaBeWasmPushBrCond(c0, null, fx, mc, acc);
    return xaBeWasmEdge(bf, bi, 0n, fx, tail(r0), xaBeWasmBrif(bt, bi, 0n, fx, head(r0)));
  } else if (al_truthy(xaBeWasmBrifP(bf, bi, fx))) {
    const r0 = xaBeWasmPushBrCond(c0, true, fx, mc, acc);
    return xaBeWasmEdge(bt, bi, 0n, fx, tail(r0), xaBeWasmBrif(bf, bi, 0n, fx, head(r0)));
  } else if ((al_truthy(ff) && (xaAirVOpArg2(bf) === null))) {
    const r0 = xaBeWasmPushBrCond(c0, null, fx, mc, acc);
    const r1 = xaBeWasmBrArm(bt, bi, 1n, fx, tail(r0), xaObjWasmIf(64n, head(r0)));
    return cons(xaObjWasmEnd(head(r1)), tail(r1));
  } else if ((al_truthy(tf) && (xaAirVOpArg2(bt) === null))) {
    const r0 = xaBeWasmPushBrCond(c0, true, fx, mc, acc);
    const r1 = xaBeWasmBrArm(bf, bi, 1n, fx, tail(r0), xaObjWasmIf(64n, head(r0)));
    return cons(xaObjWasmEnd(head(r1)), tail(r1));
  } else {
    const r0 = xaBeWasmPushBrCond(c0, null, fx, mc, acc);
    const r1 = xaBeWasmBrArm(bt, bi, 1n, fx, tail(r0), xaObjWasmIf(64n, head(r0)));
    const r2 = xaBeWasmBrArm(bf, bi, 1n, fx, tail(r1), xaObjWasmElse(head(r1)));
    const a1 = xaObjWasmEnd(head(r2));
    return cons(((al_truthy(tf) || al_truthy(ff)) ? a1 : xaObjWasmUnreachable(a1)), tail(r2));
  }
}

/** Lower `ret vals`: primary result, extra results into $mv globals, $mvn, frame pop, return. */
export function xaBeWasmEmitRet(vals: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const res = (fx.get("res") ?? null);
  const r0 = ((res === null) ? cons(acc, mc) : ((vals === null) ? cons(xaBeWasmConv(126n, head(res), xaObjWasmI64Const(7n, acc)), mc) : xaBeWasmOp(head(vals), head(res), null, fx, mc, acc)));
  const r1 = xaBeWasmRetExtra(((vals === null) ? null : tail(vals)), 1n, fx, tail(r0), head(r0));
  const cnt = ((vals === null) ? 1n : xaListLen(vals));
  const skipMvn = (
    (cnt === 1n)
      ? (
        (res === null)
          ? true
          : ((head(res) === 124n) ? true : ((head(res) === 125n) ? true : (fx.get("sv-nomv") ?? null)))
      )
      : null
  );
  const e1 = (
    (al_truthy((fx.get("framed") ?? null)) &&
      (cnt === 1n) &&
      (!al_truthy(skipMvn)) &&
      al_truthy(xaBeWasmOutlinedFrameP(fx, tail(r1))))
      ? xaBeWasmFnInfo("__wasm_epi1", tail(r1))
      : null
  );
  if ((!(e1 === null))) {
    return cons(xaObjWasmReturn(xaObjWasmCall(nth(0n, e1), head(r1))), tail(r1));
  } else if (al_truthy(skipMvn)) {
    return cons(xaObjWasmReturn(xaBeWasmEpi(fx, tail(r1), head(r1))), tail(r1));
  } else {
    return cons(
      (() => {
        const __th_1 = head(r1);
        const __th_2 = xaObjWasmI32Const(cnt, __th_1);
        const __th_3 = xaObjWasmGlobalSet(xaBeWasmGMvn(), __th_2);
        const __th_4 = xaBeWasmEpi(fx, tail(r1), __th_3);
        return xaObjWasmReturn(__th_4);
      })(),
      tail(r1)
    );
  }
}

/** Store extra results into $mv_k (as raw 64-bit words). */
export function xaBeWasmRetExtra(vals: unknown, k: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  if (((vals === null) || (k > 7n))) {
    return cons(acc, mc);
  } else {
    const vt = xaBeWasmVt(xaBeWasmOpty(head(vals), fx));
    const r = xaBeWasmOp(head(vals), ((vt === 124n) ? 124n : 126n), null, fx, mc, acc);
    const a1 = xaObjWasmGlobalSet(xaBeWasmGMv(k), ((vt === 124n) ? cons(189n, head(r)) : head(r)));
    return xaBeWasmRetExtra(tail(vals), al_wrap((k + 1n)), fx, tail(r), a1);
  }
}

/** After a non-tail call left a primary result of valtype pvt, convert it to this function's result and return. */
export function xaBeWasmRetAfterCall(pvt: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const res = (fx.get("res") ?? null);
  const a1 = ((res === null) ? ((pvt === null) ? acc : xaObjWasmDrop(acc)) : ((pvt === null) ? xaBeWasmConv(126n, head(res), xaObjWasmI64Const(7n, acc)) : xaBeWasmConv(pvt, head(res), acc)));
  const __th_1 = a1;
  const __th_2 = xaBeWasmEpi(fx, mc, __th_1);
  return xaObjWasmReturn(__th_2);
}

/** Retguard code for a tailcall attribute list (0 = MV truncation only, nil = none). */
export function xaBeWasmRetguard(attrs: unknown): unknown {
  return xaBeA64RetguardCode(attrs);
}

/** Tail call f: `return_call`, or `call` + `return` under --wasm-no-tail-call (hosts without the tail-call proposal). */
export function xaBeWasmRcall(f: unknown, mc: unknown, acc: unknown): unknown {
  if (al_truthy(xaBeWasmO(mc, "no-tail-call"))) {
    return xaObjWasmReturn(xaObjWasmCall(f, acc));
  } else {
    return xaObjWasmReturnCall(f, acc);
  }
}

/** Tail call through the closure table at type ty: `return_call_indirect`, or `call_indirect` + `return`. */
export function xaBeWasmRicall(ty: unknown, mc: unknown, acc: unknown): unknown {
  if (al_truthy(xaBeWasmO(mc, "no-tail-call"))) {
    return xaObjWasmReturn(xaObjWasmCallIndirect(ty, acc));
  } else {
    return xaObjWasmReturnCallIndirect(ty, acc);
  }
}

/**
 * Lower tailcall / tailcall.u: wasm `return_call` (call + return under --wasm-no-tail-call) when result types
 * match, else call + return.
 */
export function xaBeWasmEmitTailcall(tm: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirTermArgs(tm);
  const nm = xaAirVCalleeName(args);
  const info = xaBeWasmFnInfo(nm, mc);
  const _ = (
    (info === null)
      ? (() => { throw new Error(("unsupported on wasm32: tail call to unknown function " + al_str(nm))); })()
      : true
  );
  const res = (fx.get("res") ?? null);
  const same = al_equal(res, xaBeWasmInfoRvts(info));
  const tg = xaBeWasmRetguard(xaAirTermAttrs(tm));
  if ((al_truthy(same) && (tg === null) && (!(al_truthy(xaBeWasmVariadicP(nm, mc)))))) {
    const r = xaBeWasmOps(tail(args), xaBeWasmInfoPvts(info), fx, mc, acc);
    return cons(xaBeWasmRcall(nth(0n, info), tail(r), xaBeWasmEpi(fx, tail(r), head(r))), tail(r));
  } else {
    const cr = xaBeWasmEmitCallCore(nm, tail(args), fx, mc, acc);
    return cons(
      xaBeWasmGuardRet(tg, nth(2n, cr), fx, nth(1n, cr), xaBeWasmCallLegacy(info, nth(0n, cr))),
      nth(1n, cr)
    );
  }
}

/** Apply an optional return guard to the call result on the stack, then return it. */
export function xaBeWasmGuardRet(tg: unknown, pvt: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  if (((tg === null) || (pvt === null))) {
    return xaBeWasmRetAfterCall(pvt, fx, mc, acc);
  } else {
    const a1 = (
      (tg === 0n)
        ? acc
        : (() => {
          const __th_1 = acc;
          const __th_2 = xaBeWasmConv(pvt, 126n, __th_1);
          const __th_3 = xaObjWasmI64Const(tg, __th_2);
          return xaObjWasmCall(nth(0n, xaBeWasmFnInfo("rt_wasm_retguard", mc)), __th_3);
        })()
    );
    const __th_1 = a1;
    const __th_2 = xaObjWasmI32Const(1n, __th_1);
    const __th_3 = xaObjWasmGlobalSet(xaBeWasmGMvn(), __th_2);
    return xaBeWasmRetAfterCall(((tg === 0n) ? pvt : 126n), fx, mc, __th_3);
  }
}

/** Stage a tail-call handoff. The thunk consumes this buffer before the next safepoint. */
export function xaBeWasmStageTail(args: unknown, j: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  if ((args === null)) {
    return cons(acc, mc);
  } else {
    const a0 = xaBeWasmAddr32("rt_wasm_tail_argv", (8n * j), acc);
    const r = xaBeWasmOp(head(args), 126n, null, fx, mc, a0);
    return xaBeWasmStageTail(tail(args), al_wrap((j + 1n)), fx, tail(r), xaObjWasmMem(55n, 3n, 0n, head(r)));
  }
}

/** Lower tailcall.clo: true `return_call_indirect` through the uniform closure ABI, or guarded call + return. */
export function xaBeWasmEmitTailcallClo(tm: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirTermArgs(tm);
  const cargs = tail(args);
  const tg = xaBeWasmRetguard(xaAirTermAttrs(tm));
  const argc = xaListLen(cargs);
  const tailP = (
    al_bool((tg === null)) &&
    (al_bool((argc <= 1024n)) && al_equal((fx.get("res") ?? null), [126n]))
  );
  const r1 = (
    al_truthy(tailP)
      ? xaBeWasmStageTail(cargs, 0n, fx, mc, acc)
      : xaBeWasmStage(cargs, 0n, fx, mc, acc)
  );
  const r2 = xaBeWasmCloCallee(head(args), argc, tailP, fx, tail(r1), head(r1));
  if (al_truthy(tailP)) {
    return cons(xaBeWasmRicall(xaBeWasmCloType(), tail(r2), xaBeWasmEpi(fx, tail(r2), head(r2))), tail(r2));
  } else {
    return cons(
      xaBeWasmGuardRet(tg, 126n, fx, tail(r2), xaObjWasmCallIndirect(xaBeWasmCloType(), head(r2))),
      tail(r2)
    );
  }
}

/** Map a trap kind to its runtime error routine. */
export function xaBeWasmTrapFn(kind: unknown): unknown {
  if (al_equal(kind, "user_str")) {
    return "rt_wasm_error_str";
  } else {
    return xaBeA64TrapLabel(kind);
  }
}

/** Lower a block's terminator at the outer level of its structured body. */
export function xaBeWasmLowerTerm(tm: unknown, bi: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const op = al_str(xaAirTermOp(tm));
  const args = xaAirTermArgs(tm);
  if (al_equal(op, "jump")) {
    return xaBeWasmEdge(head(args), bi, 0n, fx, mc, acc);
  } else if (al_equal(op, "br")) {
    return xaBeWasmEmitBr(args, bi, fx, mc, acc);
  } else if (al_equal(op, "switch")) {
    return xaBeWasmEmitSwitch(args, bi, 0n, fx, mc, acc);
  } else if (al_equal(op, "ret")) {
    const res = (fx.get("res") ?? null);
    if ((!pairp(tail(res)))) {
      return xaBeWasmEmitRet(args, fx, mc, acc);
    } else {
      const r = xaBeWasmOps(args, res, fx, mc, acc);
      return cons(xaObjWasmReturn(xaBeWasmEpi(fx, tail(r), head(r))), tail(r));
    }
  } else if ((al_equal(op, "tailcall") || al_equal(op, "tailcall.u"))) {
    return xaBeWasmEmitTailcall(tm, fx, mc, acc);
  } else if (al_equal(op, "tailcall.rt")) {
    return xaBeWasmEmitTailcall(tm, fx, mc, acc);
  } else if (al_equal(op, "tailcall.clo")) {
    return xaBeWasmEmitTailcallClo(tm, fx, mc, acc);
  } else if (al_equal(op, "trap")) {
    const kind = al_str(xaAirVOpArg1(head(args)));
    if (al_equal(kind, "user")) {
      const targs = tail(args);
      const r = xaBeWasmStage(targs, 0n, fx, mc, acc);
      return cons(
        (() => {
          const __th_1 = head(r);
          const __th_2 = xaObjWasmI64Const(xaListLen(targs), __th_1);
          const __th_3 = xaBeWasmArgv32(fx, __th_2);
          const __th_4 = xaObjWasmOp(173n, __th_3);
          const __th_5 = xaObjWasmCall(nth(0n, xaBeWasmFnInfo("rt_b_error", tail(r))), __th_4);
          return xaObjWasmUnreachable(__th_5);
        })(),
        tail(r)
      );
    } else {
      const fnm = xaBeWasmTrapFn(kind);
      const info = xaBeWasmFnInfo(fnm, mc);
      const _ = (
        (info === null)
          ? (() => { throw new Error(("unsupported on wasm32: trap stub " + fnm)); })()
          : true
      );
      const np = xaListLen(nth(1n, info));
      const r = xaBeWasmOps(xaBeWasmTakePad(tail(args), np, null), xaBeWasmInfoPvts(info), fx, mc, acc);
      const a1 = xaObjWasmCall(nth(0n, info), head(r));
      const a2 = ((xaBeWasmInfoRvt(info) === null) ? a1 : xaObjWasmDrop(a1));
      return cons(xaObjWasmUnreachable(a2), tail(r));
    }
  } else if (al_equal(op, "unreachable")) {
    return cons(xaObjWasmUnreachable(xaObjWasmCall(nth(0n, xaBeWasmFnInfo("rt_err_type", mc)), acc)), mc);
  } else {
    throw new Error(("unsupported on wasm32: AIR terminator " + op));
  }
}

/** Lower `switch scrut arm... default` as a compare chain (fixnum keys boxed for val scrutinees). */
export function xaBeWasmEmitSwitch(args: unknown, bi: unknown, d: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const scrut = head(args);
  const revRest = reverse(tail(args));
  const dflt = head(revRest);
  const arms = reverse(tail(revRest));
  const valp = al_equal(xaBeWasmOpty(scrut, fx), "val");
  return xaBeWasmSwitchArms(scrut, valp, arms, dflt, bi, d, fx, mc, acc);
}

/** Emit each switch arm test (direct `br_if` when arm has no edge args), then the default edge. */
export function xaBeWasmSwitchArms(scrut: unknown, valp: unknown, arms: unknown, dflt: unknown, bi: unknown, d: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  if ((arms === null)) {
    return xaBeWasmEdge(dflt, bi, d, fx, mc, acc);
  } else {
    const arm = head(arms);
    const key = xaAirVOpArg1(arm);
    const bref = xaAirVOpArg2(arm);
    const r0 = xaBeWasmOp(scrut, 126n, null, fx, mc, acc);
    const r1 = (stringp(key) ? xaBeWasmSymConst(key, tail(r0), head(r0)) : (al_truthy(valp) ? xaBeWasmIntVal(key, tail(r0), head(r0)) : cons(xaObjWasmI64Const(key, head(r0)), tail(r0))));
    if (al_truthy(xaBeWasmBrifP(bref, bi, fx))) {
      return xaBeWasmSwitchArms(scrut, valp, tail(arms), dflt, bi, d, fx, tail(r1), xaBeWasmBrif(bref, bi, d, fx, cons(81n, head(r1))));
    } else {
      const r2 = xaBeWasmEdge(bref, bi, al_wrap((d + 1n)), fx, tail(r1), xaObjWasmIf(64n, cons(81n, head(r1))));
      return xaBeWasmSwitchArms(scrut, valp, tail(arms), dflt, bi, d, fx, tail(r2), xaObjWasmEnd(head(r2)));
    }
  }
}

/** Ops the lowering dispatcher implements (used by the fail-closed pre-scan). */
export function xaBeWasmOpSupportedP(op: unknown): unknown {
  return (
    al_equal(op, "h.const")
      ? true
      : (
        al_equal(op, "h.refine")
          ? true
          : (
            al_equal(op, "h.clo.new")
              ? true
              : (
                al_equal(op, "h.arena.enter")
                  ? true
                  : (
                    al_equal(op, "h.arena.exit")
                      ? true
                      : (
                        al_equal(op, "h.mv.call")
                          ? true
                          : (
                            al_equal(op, "call")
                              ? true
                              : (
                                al_equal(op, "call.u")
                                  ? true
                                  : (
                                    al_equal(op, "call.rt")
                                      ? true
                                      : (
                                        al_equal(op, "call.clo")
                                          ? true
                                          : (
                                            al_equal(op, "call.ext")
                                              ? true
                                              : (
                                                al_equal(op, "call.ext.raw")
                                                  ? true
                                                  : (
                                                    al_equal(op, "v.load")
                                                      ? true
                                                      : (
                                                        al_equal(op, "v.store")
                                                          ? true
                                                          : (
                                                            al_equal(op, "v.zeroupper")
                                                              ? true
                                                              : al_or(
                                                                xaBeWasmSimdOpP(op),
                                                                () => (
                                                                  al_bool((al_len(op) >= 2n)) &&
                                                                  (
                                                                    al_equal(al_sub(op, 0n, 2n), "l.") &&
                                                                    (
                                                                      al_bool((!(xaAirOpInfo(op) === null))) &&
                                                                      (
                                                                        al_bool((!(al_equal(op, "l.alloca.dyn")))) &&
                                                                        (
                                                                          al_bool((!(al_equal(op, "l.load.vol")))) &&
                                                                          (al_bool((!(al_equal(op, "l.store.vol")))) && al_bool((!(al_equal(op, "l.isa")))))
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

/** Return an "unsupported on wasm32" message for the first unsupported construct of a function, or nil. */
export function xaBeWasmFnUnsup(fn: unknown, mc: unknown): unknown {
  const blks = xaAirFnBlocks(fn);
  return xaBeWasmUnsupBlks(blks, 0n, xaAirVNblks(blks), mc);
}

/** Scan blocks for unsupported constructs. */
export function xaBeWasmUnsupBlks(blks: unknown, i: unknown, n: unknown, mc: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else {
    const b = xaAirVBlkAt(blks, i);
    const insts = xaAirBlkInsts(b);
    const m1 = xaBeWasmUnsupInsts(insts, 0n, xaAirVNinsts(insts), mc);
    if ((!(m1 === null))) {
      return m1;
    } else {
      const m2 = xaBeWasmUnsupTerm(xaAirBlkTerm(b), mc);
      if ((!(m2 === null))) {
        return m2;
      } else {
        return xaBeWasmUnsupBlks(blks, al_wrap((i + 1n)), n, mc);
      }
    }
  }
}

/** Format a user-facing reason for calling a native-only runtime routine on wasm32. */
export function xaBeWasmUnsupRtMsg(nm: unknown, kind: unknown): unknown {
  if (al_equal(nm, "rt_b_xa_try")) {
    return "xa-try";
  } else {
    return (kind + " to native-only routine " + al_str(nm));
  }
}

/** Scan instructions for unsupported constructs. */
export function xaBeWasmUnsupInsts(insts: unknown, i: unknown, n: unknown, mc: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else {
    const ins = xaAirVInstAt(insts, i);
    const op = al_str(xaAirInstOp(ins));
    const args = xaAirInstArgs(ins);
    const m = ((!al_truthy(xaBeWasmOpSupportedP(op))) ? ("AIR-L op " + op) : ((al_truthy(xaBeWasmVopP(op)) &&
      (!(al_equal(op, "v.zeroupper"))) &&
      al_truthy(xaBeWasmO(mc, "no-simd"))) ? ("SIMD op " + op + " under --wasm-no-simd") : ((al_truthy(xaBeWasmVopP(op)) && al_truthy(xaBeWasmVWideP(op, args, xaAirInstDsts(ins)))) ? (op + " of a vector that is not 128 bits wide") : ((al_equal(op, "l.fence") && al_truthy(xaAirVIoFenceOrd(args, xaAirInstAttrs(ins)))) ? "native hardware I/O fence" : (al_equal(op, "call.ext.raw") ? ("native-only call.ext.raw " + al_str(xaAirVOpArg1(head(args)))) : (al_equal(op, "call.ext") ? (() => {
      const s = al_str(xaAirVOpArg1(head(args)));
      const imp = ((mc.get("imports") ?? null).get(s) ?? null);
      if (((imp === null) ||
        (!(xaAirVOpArg1(nth(1n, args)) === 0n)) ||
        (!(xaListLen(tail(tail(args))) === xaListLen(nth(1n, imp)))))) {
        return ("undeclared or mismatched host import " + s);
      } else {
        return null;
      }
    })() : ((al_equal(op, "call") || al_equal(op, "call.u") || al_equal(op, "call.rt")) ? (() => {
      const nm = xaAirVCalleeName(args);
      if ((xaBeWasmFnInfo(nm, mc) === null)) {
        return xaBeWasmUnsupRtMsg(nm, "call");
      } else {
        return null;
      }
    })() : (al_equal(op, "l.sym.addr") ? (() => {
      const s = al_str(xaAirVOpArg1(head(args)));
      if (((xaBeWasmCodeLblName(s, mc) === null) && (!(al_truthy(xaBeWasmDataLblKnownP(s, mc)))))) {
        return ("address of native-only symbol " + s);
      } else {
        return null;
      }
    })() : ((al_equal(op, "h.clo.new") && (tail(args) === null)) ? (
      (xaBeA64CloLbl(xaAirVCalleeName(args), (mc.get("flm-any") ?? null)) === null)
        ? ("closure of " + xaAirVCalleeName(args))
        : null
    ) : null)))))))));
    if ((!(m === null))) {
      return m;
    } else {
      return xaBeWasmUnsupInsts(insts, al_wrap((i + 1n)), n, mc);
    }
  }
}

/** Scan a terminator for unsupported constructs. */
export function xaBeWasmUnsupTerm(tm: unknown, mc: unknown): unknown {
  if ((tm === null)) {
    return null;
  } else {
    const op = al_str(xaAirTermOp(tm));
    const args = xaAirTermArgs(tm);
    if ((al_equal(op, "jump") ||
      al_equal(op, "br") ||
      al_equal(op, "switch") ||
      al_equal(op, "ret") ||
      al_equal(op, "unreachable") ||
      al_equal(op, "tailcall.clo"))) {
      return null;
    } else if ((al_equal(op, "tailcall") || al_equal(op, "tailcall.u") || al_equal(op, "tailcall.rt"))) {
      const nm = xaAirVCalleeName(args);
      if ((xaBeWasmFnInfo(nm, mc) === null)) {
        return xaBeWasmUnsupRtMsg(nm, "tail call");
      } else {
        return null;
      }
    } else if (al_equal(op, "trap")) {
      const kind = al_str(xaAirVOpArg1(head(args)));
      if ((al_equal(kind, "user") || (!(xaBeWasmFnInfo(xaBeWasmTrapFn(kind), mc) === null)))) {
        return null;
      } else {
        return ("trap stub " + xaBeWasmTrapFn(kind));
      }
    } else {
      return ("AIR terminator " + op);
    }
  }
}

/** Is `s` a data label the image will define (runtime/user data, cmod-interned labels, or wasm pseudo labels)? */
export function xaBeWasmDataLblKnownP(s: unknown, mc: unknown): unknown {
  return al_bool((!(((mc.get("data-lbls") ?? null).get(s) ?? null) === null)));
}

/** Assign wasm locals: params first, then block params and instruction destinations, returning (loc lvt next ltypes-rev). */
export function xaBeWasmAssignLocals(blks: unknown, i: unknown, n: unknown, loc: unknown, lvt: unknown, next: unknown, lts: unknown): unknown {
  if ((i >= n)) {
    return [loc, lvt, next, lts];
  } else {
    const b = xaAirVBlkAt(blks, i);
    const r1 = (
      (i === 0n)
        ? [loc, lvt, next, lts]
        : xaBeWasmAssignParams(xaAirBlkParams(b), loc, lvt, next, lts)
    );
    const insts = xaAirBlkInsts(b);
    const r2 = xaBeWasmAssignDsts(insts, 0n, xaAirVNinsts(insts), nth(0n, r1), nth(1n, r1), nth(2n, r1), nth(3n, r1));
    return xaBeWasmAssignLocals(blks, al_wrap((i + 1n)), n, nth(0n, r2), nth(1n, r2), nth(2n, r2), nth(3n, r2));
  }
}

/** Assign locals to block parameters. */
export function xaBeWasmAssignParams(ps: unknown, loc: unknown, lvt: unknown, next: unknown, lts: unknown): unknown {
  if ((ps === null)) {
    return [loc, lvt, next, lts];
  } else {
    const nm = xaAirVParamName(head(ps));
    const vt = xaBeWasmVt(xaAirVParamType(head(ps)));
    if ((!((loc.get(nm) ?? null) === null))) {
      return xaBeWasmAssignParams(tail(ps), loc, lvt, next, lts);
    } else {
      return xaBeWasmAssignParams(tail(ps), mapPut(loc, nm, next), mapPut(lvt, nm, vt), al_wrap((next + 1n)), cons(vt, lts));
    }
  }
}

/** Assign locals to instruction destinations of a block. */
export function xaBeWasmAssignDsts(insts: unknown, i: unknown, n: unknown, loc: unknown, lvt: unknown, next: unknown, lts: unknown): unknown {
  if ((i >= n)) {
    return [loc, lvt, next, lts];
  } else {
    const r = xaBeWasmAssignDlist(xaAirInstDsts(xaAirVInstAt(insts, i)), loc, lvt, next, lts);
    return xaBeWasmAssignDsts(insts, al_wrap((i + 1n)), n, nth(0n, r), nth(1n, r), nth(2n, r), nth(3n, r));
  }
}

/** Assign locals to one destination list. */
export function xaBeWasmAssignDlist(ds: unknown, loc: unknown, lvt: unknown, next: unknown, lts: unknown): unknown {
  if ((ds === null)) {
    return [loc, lvt, next, lts];
  } else {
    const nm = xaAirVDstName(head(ds));
    const vt = xaBeWasmVt(xaAirVDstType(head(ds)));
    if ((!((loc.get(nm) ?? null) === null))) {
      return xaBeWasmAssignDlist(tail(ds), loc, lvt, next, lts);
    } else {
      return xaBeWasmAssignDlist(tail(ds), mapPut(loc, nm, next), mapPut(lvt, nm, vt), al_wrap((next + 1n)), cons(vt, lts));
    }
  }
}

/** Seed param locals (function params, aliased by the entry block's parameter names). */
export function xaBeWasmSeedParams(fps: unknown, eps: unknown, i: unknown, loc: unknown, lvt: unknown): unknown {
  if ((fps === null)) {
    return cons(loc, lvt);
  } else {
    const vt = xaBeWasmVt(xaAirVParamType(head(fps)));
    const l1 = mapPut(loc, xaAirVParamName(head(fps)), i);
    const v1 = mapPut(lvt, xaAirVParamName(head(fps)), vt);
    const l2 = (pairp(eps) ? mapPut(l1, xaAirVParamName(head(eps)), i) : l1);
    const v2 = (pairp(eps) ? mapPut(v1, xaAirVParamName(head(eps)), vt) : v1);
    return xaBeWasmSeedParams(tail(fps), (pairp(eps) ? tail(eps) : null), al_wrap((i + 1n)), l2, v2);
  }
}

/** Peak stage-slot need of one instruction. */
export function xaBeWasmInstStage(ins: unknown, mc: unknown): unknown {
  const op = al_str(xaAirInstOp(ins));
  const args = xaAirInstArgs(ins);
  if ((al_equal(op, "call.clo") || al_equal(op, "h.mv.call"))) {
    return al_wrap((xaListLen(args) - 1n));
  } else if ((al_equal(op, "call.rt") || al_equal(op, "call") || al_equal(op, "call.u"))) {
    if (al_truthy(xaBeWasmVariadicP(xaAirVCalleeName(args), mc))) {
      return al_wrap((xaListLen(args) - 1n));
    } else {
      return 0n;
    }
  } else if (al_equal(op, "h.arena.exit")) {
    if ((xaListLen(xaAirInstDsts(ins)) > 1n)) {
      return xaListLen(args);
    } else {
      return 0n;
    }
  } else {
    return 0n;
  }
}

/** Peak stage-slot need of a terminator. */
export function xaBeWasmTermStage(tm: unknown, mc: unknown): unknown {
  if ((tm === null)) {
    return 0n;
  } else {
    const op = al_str(xaAirTermOp(tm));
    const args = xaAirTermArgs(tm);
    if (al_equal(op, "tailcall.clo")) {
      return al_wrap((xaListLen(args) - 1n));
    } else if ((al_equal(op, "tailcall.rt") || al_equal(op, "tailcall") || al_equal(op, "tailcall.u"))) {
      if (al_truthy(xaBeWasmVariadicP(xaAirVCalleeName(args), mc))) {
        return al_wrap((xaListLen(args) - 1n));
      } else {
        return 0n;
      }
    } else if ((al_equal(op, "trap") && al_equal(al_str(xaAirVOpArg1(head(args))), "user"))) {
      return al_wrap((xaListLen(args) - 1n));
    } else {
      return 0n;
    }
  }
}

/**
 * Scan a function for stage need, alloca offsets (16-byte aligned), fp.get use and non-tail calls:
 * (S R alloca-map fp-p calls-p).
 */
export function xaBeWasmScanFn(blks: unknown, i: unknown, n: unknown, mc: unknown, s: unknown, r: unknown, am: unknown, fpp: unknown, cp: unknown): unknown {
  if ((i >= n)) {
    return [s, r, am, fpp, cp];
  } else {
    const b = xaAirVBlkAt(blks, i);
    const insts = xaAirBlkInsts(b);
    const res = xaBeWasmScanInsts(insts, 0n, xaAirVNinsts(insts), mc, s, r, am, fpp, cp);
    const s2 = (() => {
      const ts = xaBeWasmTermStage(xaAirBlkTerm(b), mc);
      if ((ts > nth(0n, res))) {
        return ts;
      } else {
        return nth(0n, res);
      }
    })();
    return xaBeWasmScanFn(blks, al_wrap((i + 1n)), n, mc, s2, nth(1n, res), nth(2n, res), nth(3n, res), nth(4n, res));
  }
}

/**
 * True for the AIR ops lowered to a wasm call that keeps the caller's engine frame live while the callee runs
 * (direct, runtime, closure and host import calls; tail calls are terminators and reuse the frame).
 */
export function xaBeWasmCallOpP(op: unknown): unknown {
  return (
    al_equal(op, "call") ||
    (
      al_equal(op, "call.u") ||
      (
        al_equal(op, "call.rt") ||
        (
          al_equal(op, "call.clo") ||
          (al_equal(op, "h.mv.call") || (al_equal(op, "call.ext") || al_equal(op, "call.ext.raw")))
        )
      )
    )
  );
}

/**
 * Shadow-stack bytes a function that makes calls reserves for its own engine frame: 10 bytes per wasm param or local
 * plus 128, 16-aligned. V8's baseline frames measure about 8.3 bytes per local, so the 960 KiB above the red zone
 * holds less recursion than V8's default 984 KiB stack, and deep Alien recursion raises the recoverable Stack overflow
 * error before the engine could raise an uncatchable RangeError that skips every export-c cleanup.
 */
export function xaBeWasmNativeReserve(nvars: unknown): unknown {
  return xaBeWasmAlign(al_wrap((al_wrap((10n * nvars)) + 128n)), 16n);
}

/**
 * True when instruction `ins` is a non-tail call that can grow the Wasm engine call stack (excludes bounded-depth
 * `nat-leaf` targets and noreturn runtime traps).
 */
// local
function xaBeWasmCallNeedsNatP(ins: unknown, mc: unknown): unknown {
  const op = al_str(xaAirInstOp(ins));
  if ((!al_truthy(xaBeWasmCallOpP(op)))) {
    return null;
  } else {
    const args = xaAirInstArgs(ins);
    const nm = (
      (al_equal(op, "call") || al_equal(op, "call.u") || al_equal(op, "call.rt"))
        ? xaAirVCalleeName(args)
        : null
    );
    const nl = (mc.get("nat-leaf") ?? null);
    return al_bool((!(stringp(nm) &&
      (((!(nl === null)) && (!((nl.get(nm) ?? null) === null))) ||
        (al_equal(op, "call.rt") &&
          (al_truthy(xaBeA64CspEvNoreturnP(nm)) ||
            ((al_len(nm) >= 8n) &&
              al_equal(al_sub(nm, 0n, 8n), "rt_wasm_") &&
              (!(al_equal(nm, "rt_wasm_retguard"))))))))));
  }
}

/**
 * Scan blocks `i..n-1` of a `nogc` function for bounded-depth `nat-leaf` eligibility given already-proven `ok-callees`:
 * returns `(ok-p . tail-callees)`. Every non-tail call must target a noreturn trap, `rt_wasm_*`, or `ok-callees`.
 */
// local
function xaBeWasmNlBlkCallsOkP(insts: unknown, i: unknown, n: unknown, okCallees: unknown): unknown {
  if ((i >= n)) {
    return true;
  } else {
    const ins = xaAirVInstAt(insts, i);
    const op = al_str(xaAirInstOp(ins));
    if ((!al_truthy(xaBeWasmCallOpP(op)))) {
      return xaBeWasmNlBlkCallsOkP(insts, al_wrap((i + 1n)), n, okCallees);
    } else {
      const nm = (
        (al_equal(op, "call") || al_equal(op, "call.u") || al_equal(op, "call.rt"))
          ? xaAirVCalleeName(xaAirInstArgs(ins))
          : null
      );
      if ((stringp(nm) &&
        (((!(okCallees === null)) && (!((okCallees.get(nm) ?? null) === null))) ||
          (al_equal(op, "call.rt") &&
            (al_truthy(xaBeA64CspEvNoreturnP(nm)) ||
              ((al_len(nm) >= 8n) &&
                al_equal(al_sub(nm, 0n, 8n), "rt_wasm_") &&
                (!(al_equal(nm, "rt_wasm_retguard"))))))))) {
        return xaBeWasmNlBlkCallsOkP(insts, al_wrap((i + 1n)), n, okCallees);
      } else {
        return null;
      }
    }
  }
}

/** Scan blocks `i..n-1` of a `nogc` function for `nat-leaf` eligibility: returns `(ok-p . tail-callees)`. */
// local
function xaBeWasmNlScanBlks(blks: unknown, i: unknown, n: unknown, known: unknown, okCallees: unknown, ok: unknown, tc: unknown): unknown {
  if (((!al_truthy(ok)) || (i >= n))) {
    return cons(ok, tc);
  } else {
    const b = xaAirVBlkAt(blks, i);
    const insts = xaAirBlkInsts(b);
    if ((!(al_truthy(xaBeWasmNlBlkCallsOkP(insts, 0n, xaAirVNinsts(insts), okCallees))))) {
      return cons(null, null);
    } else {
      const tm = xaAirBlkTerm(b);
      const top = ((tm === null) ? "" : al_str(xaAirTermOp(tm)));
      if ((al_equal(top, "tailcall") || al_equal(top, "tailcall.u") || al_equal(top, "tailcall.rt"))) {
        const nm = xaAirVCalleeName(xaAirTermArgs(tm));
        if ((!stringp(nm))) {
          return cons(null, null);
        } else if ((al_equal(top, "tailcall.rt") && al_truthy(xaBeA64CspEvNoreturnP(nm)))) {
          return xaBeWasmNlScanBlks(blks, al_wrap((i + 1n)), n, known, okCallees, ok, tc);
        } else if ((!((known.get(nm) ?? null) === null))) {
          return xaBeWasmNlScanBlks(blks, al_wrap((i + 1n)), n, known, okCallees, ok, cons(nm, tc));
        } else {
          return cons(null, null);
        }
      } else if ((al_equal(top, "jump") ||
        al_equal(top, "br") ||
        al_equal(top, "br.cond") ||
        al_equal(top, "switch") ||
        al_equal(top, "trap") ||
        al_equal(top, "unreachable") ||
        al_equal(top, "ret") ||
        al_equal(top, "ret.u"))) {
        return xaBeWasmNlScanBlks(blks, al_wrap((i + 1n)), n, known, okCallees, ok, tc);
      } else {
        return cons(null, null);
      }
    }
  }
}

/** Seed `nat-leaf` candidate map and reverse tail-call edges over all functions `fns` for one bounded-depth layer. */
// local
function xaBeWasmNlSeed(fns: unknown, nogc: unknown, okCallees: unknown, bad: unknown, rev: unknown): unknown {
  if ((fns === null)) {
    return cons(bad, rev);
  } else {
    const f = head(fns);
    const nm = xaAirFnName(f);
    if (((nogc.get(nm) ?? null) === null)) {
      return xaBeWasmNlSeed(tail(fns), nogc, okCallees, cons(nm, bad), rev);
    } else {
      const blks = xaAirFnBlocks(f);
      const r = xaBeWasmNlScanBlks(blks, 0n, xaAirVNblks(blks), nogc, okCallees, true, null);
      if (al_truthy(head(r))) {
        return xaBeWasmNlSeed(tail(fns), nogc, okCallees, bad, xaBeWasmGcAddCallers(tail(r), nm, rev));
      } else {
        return xaBeWasmNlSeed(tail(fns), nogc, okCallees, cons(nm, bad), rev);
      }
    }
  }
}

/** Compute one bounded-depth `nat-leaf` layer from already-proven lower-layer set `ok-callees`. */
// local
function xaBeWasmNlLayer(fns: unknown, nogc: unknown, okCallees: unknown): unknown {
  const sd = xaBeWasmNlSeed(fns, nogc, okCallees, null, new Map());
  const badM = xaBeWasmGcClose(head(sd), tail(sd), new Map());
  return xaBeWasmGcComplement(fns, badM, new Map());
}

/**
 * Compute the inter-procedural bounded-depth `nat-leaf` set: `nogc` functions executing in O(1) engine stack depth
 * (acyclic non-tail call DAG of depth <= 2, closed under tailcalls). Callers calling only `nat-leaf` need no stack guard.
 */
export function xaBeWasmNatLeafSet(fns: unknown, nogc: unknown): unknown {
  const __th_1 = xaBeWasmNlLayer(fns, nogc, new Map());
  const __th_2 = xaBeWasmNlLayer(fns, nogc, __th_1);
  return xaBeWasmNlLayer(fns, nogc, __th_2);
}

/** Scan instructions of one block (see xa-be-wasm-scan-fn). */
export function xaBeWasmScanInsts(insts: unknown, i: unknown, n: unknown, mc: unknown, s: unknown, r: unknown, am: unknown, fpp: unknown, cp: unknown): unknown {
  if ((i >= n)) {
    return [s, r, am, fpp, cp];
  } else {
    const ins = xaAirVInstAt(insts, i);
    const op = al_str(xaAirInstOp(ins));
    const st = xaBeWasmInstStage(ins, mc);
    const s1 = ((st > s) ? st : s);
    const allocaP = al_equal(op, "l.alloca");
    const asz = (
      al_truthy(allocaP)
        ? (() => {
          const a0 = head(xaAirInstArgs(ins));
          return xaBeWasmAlign((al_eq(xaAirVOpTag(a0), sym("imm-i")) ? xaAirVOpArg1(a0) : 8n), 16n);
        })()
        : 0n
    );
    const am1 = (al_truthy(allocaP) ? mapPut(am, xaAirVDstName(head(xaAirInstDsts(ins))), r) : am);
    return xaBeWasmScanInsts(insts, al_wrap((i + 1n)), n, mc, s1, al_wrap((r + asz)), am1, (al_truthy(fpp) ? fpp : al_equal(op, "l.fp.get")), (al_truthy(cp) ? cp : xaBeWasmCallOpP(op)));
  }
}

/** Map block index -> parameter names (entry block uses its own parameter names, aliased to function params). */
export function xaBeWasmBparams(blks: unknown, i: unknown, n: unknown, m: unknown): unknown {
  if ((i >= n)) {
    return m;
  } else {
    return xaBeWasmBparams(blks, al_wrap((i + 1n)), n, mapPut(m, i, xaBeWasmParamNames(xaAirBlkParams(xaAirVBlkAt(blks, i)), null)));
  }
}

/** Mark forward targets that need a label and backward targets that need a dispatcher case, excluding entry. */
export function xaBeWasmLabelTargets(succs: unknown, i: unknown, minJ: unknown, marks: unknown, back: unknown): unknown {
  if ((succs === null)) {
    return cons(marks, back);
  } else {
    const j = head(succs);
    if ((j <= i)) {
      return xaBeWasmLabelTargets(tail(succs), i, minJ, ((j === 0n) ? marks : mapPut(marks, j, true)), mapPut(back, j, true));
    } else if ((j >= minJ)) {
      return xaBeWasmLabelTargets(tail(succs), i, minJ, mapPut(marks, j, true), back);
    } else {
      return xaBeWasmLabelTargets(tail(succs), i, minJ, marks, back);
    }
  }
}

/** Ignore normal fallthroughs and native 2-block loop bodies. An immediate successor of a switch can still be the target of a nested arm. */
export function xaBeWasmLabelMarks(blks: unknown, infos: unknown, nlb: unknown, i: unknown, n: unknown, layout: unknown): unknown {
  if ((i >= n)) {
    return layout;
  } else if ((!((nlb.get(i) ?? null) === null))) {
    return xaBeWasmLabelMarks(blks, infos, nlb, al_wrap((i + 1n)), n, layout);
  } else {
    const tm = xaAirBlkTerm(xaAirVBlkAt(blks, i));
    const minJ = (
      ((!(tm === null)) && al_equal(al_str(xaAirTermOp(tm)), "switch"))
        ? al_wrap((i + 1n))
        : al_wrap((i + 2n))
    );
    return xaBeWasmLabelMarks(blks, infos, nlb, al_wrap((i + 1n)), n, xaBeWasmLabelTargets(nth(0n, (infos.get(i) ?? null)), i, minJ, head(layout), tail(layout)));
  }
}

/** Map each block to the prefix count of used labels through its entry. */
export function xaBeWasmLabelLevels(marks: unknown, i: unknown, n: unknown, level: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    const level1 = (((marks.get(i) ?? null) === null) ? level : al_wrap((level + 1n)));
    return xaBeWasmLabelLevels(marks, al_wrap((i + 1n)), n, level1, mapPut(acc, i, level1));
  }
}

/** Assign compact PCs to actual backward targets. The extra innermost block gives entry label depth 0. */
export function xaBeWasmDispatchPlan(back: unknown, levels: unknown, i: unknown, n: unknown, pc: unknown, routes: unknown, depths: unknown): unknown {
  if ((i >= n)) {
    return cons(routes, reverse(depths));
  } else if (((i === 0n) || (!((back.get(i) ?? null) === null)))) {
    return xaBeWasmDispatchPlan(back, levels, al_wrap((i + 1n)), n, al_wrap((pc + 1n)), mapPut(routes, i, pc), cons((levels.get(i) ?? null), depths));
  } else {
    return xaBeWasmDispatchPlan(back, levels, al_wrap((i + 1n)), n, pc, routes, depths);
  }
}

/** True when any instruction in block `insts` is a catch/try handler op requiring local-based frame epilogues. */
export function xaBeWasmInstsHasHndP(insts: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else {
    const op = al_str(xaAirInstOp(xaAirVInstAt(insts, i)));
    if ((al_equal(op, "h.catch.enter") ||
      al_equal(op, "h.catch.exit") ||
      al_equal(op, "l.catch.enter") ||
      al_equal(op, "h.try") ||
      al_equal(op, "l.try"))) {
      return true;
    } else {
      return xaBeWasmInstsHasHndP(insts, al_wrap((i + 1n)), n);
    }
  }
}

/** True when any block in `blks` is a catch handler or contains a catch/try handler instruction. */
export function xaBeWasmFnHasHndP(blks: unknown, bi: unknown, nb: unknown): unknown {
  if ((bi >= nb)) {
    return null;
  } else {
    const blk = xaAirVBlkAt(blks, bi);
    const insts = xaAirBlkInsts(blk);
    if ((al_truthy(xaAirVHasAttrP(xaAirBlkAttrs(blk), "handler")) ||
      al_truthy(xaBeWasmInstsHasHndP(insts, 0n, xaAirVNinsts(insts))))) {
      return true;
    } else {
      return xaBeWasmFnHasHndP(blks, al_wrap((bi + 1n)), nb);
    }
  }
}

/** Build the function context map (locals, liveness, slots, frame layout, structured CFG, bounds plan) for an AIR fn. */
export function xaBeWasmMkFx(fn: unknown, dm: unknown, flm: unknown, rtP: unknown, mc: unknown): unknown {
  const blks0 = xaAirFnBlocks(fn);
  const nb0 = xaAirVNblks(blks0);
  const hasHnd = xaBeWasmFnHasHndP(blks0, 0n, nb0);
  const scfg = xaBeWasmScfgPlan(blks0, nb0, hasHnd);
  const blks = ((scfg === null) ? blks0 : nth(0n, scfg));
  const nb = xaAirVNblks(blks);
  const valtbl = xaAirFnValtbl(fn);
  const fps = xaAirFnParams(fn);
  const np = xaListLen(fps);
  const eps = ((nb > 0n) ? xaAirBlkParams(xaAirVBlkAt(blks, 0n)) : null);
  const sp = xaBeWasmSeedParams(fps, eps, 0n, new Map(), new Map());
  const al = xaBeWasmAssignLocals(blks, 0n, nb, head(sp), tail(sp), np, null);
  const next = nth(2n, al);
  const uses = xaBeWasmKconstUses(blks, 0n, nb, new Map());
  const kcs = xaBeWasmKconstMap(blks, nb, nth(1n, al), dm);
  const kc = head(kcs);
  const lvtbl = ((al_len(tail(kcs)) === 0n) ? valtbl : xaBeWasmKconstValtbl(mapKeys(tail(kcs)), valtbl));
  const cfg = xaBeWasmCfgInfo(blks, lvtbl);
  const infos = nth(2n, cfg);
  const nloops = ((scfg === null) ? xaBeWasmNloops(blks, infos, nth(1n, cfg), nb) : cons(new Map(), new Map()));
  const layout = (
    (scfg === null)
      ? xaBeWasmLabelMarks(blks, infos, tail(nloops), 0n, nb, cons(new Map(), new Map()))
      : cons(nth(2n, scfg), new Map())
  );
  const levels = ((scfg === null) ? xaBeWasmLabelLevels(head(layout), 0n, nb, 0n, new Map()) : new Map());
  const back = tail(layout);
  const entryOnly = (
    al_bool((!(scfg === null))) ||
    al_eq(al_len(back), (((back.get(0n) ?? null) === null) ? 0n : 1n))
  );
  const dispatch = (al_truthy(entryOnly) ? null : xaBeWasmDispatchPlan(back, levels, 0n, nb, 0n, new Map(), null));
  const livein = xaBeWasmLiveFix(infos, new Map(), nb);
  const across = xaBeWasmAcrossAll(blks, infos, livein, 0n, nb, lvtbl, (mc.get("nogc") ?? null), new Map());
  const sl = xaBeWasmAssignSlots(mapKeys(across), across, new Map(), 0n);
  const srm = xaBeWasmSlotResMap(head(sl), across, uses, blks);
  const vpair = xaBeWasmVpairPlan(blks, nb, nth(1n, al), valtbl, uses, srm, head(sl));
  const mchk = xaBeWasmMchkPlan(blks, infos, nb, scfg, (mc.get("nogc") ?? null), valtbl, head(vpair));
  const ilb = ((scfg === null) ? null : nth(4n, scfg));
  const useTlim8 = (
    al_bool((!(al_truthy(xaBeWasmO(mc, "compact"))))) &&
    (al_bool((!al_truthy(rtP))) && (al_bool((!(ilb === null))) && al_bool((al_len(ilb) > 0n))))
  );
  const bparams = xaBeWasmBparams(blks, 0n, nb, new Map());
  const k = tail(sl);
  const scan = xaBeWasmScanFn(blks, 0n, nb, mc, 0n, 0n, new Map(), null, null);
  const s = nth(0n, scan);
  const r = nth(1n, scan);
  const hasV128 = al_or(
    xaBeWasmHasV128LocalP(nth(3n, al)),
    () => al_or(
      xaBeWasmFnHasSdotP(blks, 0n, nb),
      () => (
        (!(al_truthy(xaBeWasmO(mc, "no-simd"))))
          ? (
            (!(al_truthy(xaBeWasmO(mc, "compact"))))
              ? ((!al_truthy(rtP)) ? xaBeWasmFnHasF64LoadxP(blks, 0n, nb) : null)
              : null
          )
          : null
      )
    )
  );
  const temps = (
    al_truthy(hasV128)
      ? [
        126n,
        126n,
        126n,
        124n,
        124n,
        125n,
        125n,
        127n,
        127n,
        127n,
        127n,
        127n,
        126n,
        126n,
        127n,
        127n,
        127n,
        123n,
        123n,
        123n,
        123n
      ]
      : [
        126n,
        126n,
        126n,
        124n,
        124n,
        125n,
        125n,
        127n,
        127n,
        127n,
        127n,
        127n,
        126n,
        126n,
        127n,
        127n,
        127n
      ]
  );
  const nat0 = (
    al_truthy(nth(4n, scan))
      ? xaBeWasmNativeReserve(al_wrap((np + al_wrap((xaListLen(temps) + xaListLen(nth(3n, al)))))))
      : 0n
  );
  const nfSets = (mc.get("noframe-nat") ?? null);
  const fnNm = xaAirFnName(fn);
  const noNatPure = (
    al_bool((al_wrap((k + s)) === 0n)) &&
    (
      al_bool((r === 0n)) &&
      (
        al_bool((!(al_truthy(nth(3n, scan))))) &&
        (
          al_bool((nat0 <= 2048n)) &&
          (pairp(nfSets) && al_bool((!(((nth(2n, nfSets)).get(fnNm) ?? null) === null))))
        )
      )
    )
  );
  const cwNfOk = (
    pairp(nfSets) &&
    (
      al_bool((!(((nth(0n, nfSets)).get(fnNm) ?? null) === null))) ||
      (al_bool((nat0 <= 2048n)) && al_bool((!(((nth(1n, nfSets)).get(fnNm) ?? null) === null))))
    )
  );
  const coldWrap = (
    (!al_truthy(noNatPure))
      ? (
        (!al_truthy(rtP))
          ? (
            (k > 0n)
              ? (
                (s === 0n)
                  ? (
                    (r === 0n)
                      ? (
                        (!(al_truthy(nth(3n, scan))))
                          ? (
                            (!al_truthy(hasHnd))
                              ? (al_truthy(cwNfOk) ? xaBeWasmAllSpColdP(blks, 0n, nb, (mc.get("nogc") ?? null)) : null)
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
  const nat = (al_truthy(noNatPure) ? 0n : nat0);
  const srm1 = (al_truthy(coldWrap) ? new Map() : srm);
  const framed = (
    al_truthy(coldWrap)
      ? null
      : (
        (al_wrap((k + s)) > 0n)
          ? true
          : ((r > 0n) ? true : al_or(nth(3n, scan), () => al_bool((nat > 0n))))
      )
  );
  const rets = xaAirFnRets(fn);
  const __th_1 = new Map();
  const __th_2 = xaBeWasmMput("name", fnNm, __th_1);
  const __th_3 = xaBeWasmMput("valtbl", valtbl, __th_2);
  const __th_4 = xaBeWasmMput("kconst", kc, __th_3);
  const __th_5 = xaBeWasmMput("tree", xaBeWasmBuildTrees(blks, nb, kc, srm1, head(sl)), __th_4);
  const __th_6 = xaBeWasmMput("vpair-pos", head(vpair), __th_5);
  const __th_7 = xaBeWasmMput("dead-add16", tail(vpair), __th_6);
  const __th_8 = xaBeWasmMput("nloop-hdr", head(nloops), __th_7);
  const __th_9 = xaBeWasmMput("nloop-body", tail(nloops), __th_8);
  const __th_10 = xaBeWasmMput("scfg", scfg, __th_9);
  const __th_11 = xaBeWasmMput("in-loop-blks", ilb, __th_10);
  const __th_12 = xaBeWasmMput("use-tlim8", useTlim8, __th_11);
  const __th_13 = xaBeWasmMput("mchk-skip", head(mchk), __th_12);
  const __th_14 = xaBeWasmMput("mchk-span", tail(mchk), __th_13);
  const __th_15 = xaBeWasmMput("lvtbl", lvtbl, __th_14);
  const __th_16 = xaBeWasmMput("loc", nth(0n, al), __th_15);
  const __th_17 = xaBeWasmMput("lvt", nth(1n, al), __th_16);
  const __th_18 = xaBeWasmMput("ltypes", xaBeWasmRevcat(temps, nth(3n, al)), __th_17);
  const __th_19 = xaBeWasmMput("ta", next, __th_18);
  const __th_20 = xaBeWasmMput("tb", al_wrap((next + 1n)), __th_19);
  const __th_21 = xaBeWasmMput("tc", al_wrap((next + 2n)), __th_20);
  const __th_22 = xaBeWasmMput("tf", al_wrap((next + 3n)), __th_21);
  const __th_23 = xaBeWasmMput("tf2", al_wrap((next + 4n)), __th_22);
  const __th_24 = xaBeWasmMput("tg", al_wrap((next + 5n)), __th_23);
  const __th_25 = xaBeWasmMput("tg2", al_wrap((next + 6n)), __th_24);
  const __th_26 = xaBeWasmMput("ti", al_wrap((next + 7n)), __th_25);
  const __th_27 = xaBeWasmMput("ti2", al_wrap((next + 8n)), __th_26);
  const __th_28 = xaBeWasmMput("tpc", al_wrap((next + 9n)), __th_27);
  const __th_29 = xaBeWasmMput("tsb", al_wrap((next + 10n)), __th_28);
  const __th_30 = xaBeWasmMput("tlow", al_wrap((next + 11n)), __th_29);
  const __th_31 = xaBeWasmMput("tprev", al_wrap((next + 12n)), __th_30);
  const __th_32 = xaBeWasmMput("tlim8", al_wrap((next + 13n)), __th_31);
  const __th_33 = xaBeWasmMput("tb32a", al_wrap((next + 14n)), __th_32);
  const __th_34 = xaBeWasmMput("tb32b", al_wrap((next + 15n)), __th_33);
  const __th_35 = xaBeWasmMput("tiv32", al_wrap((next + 16n)), __th_34);
  const __th_36 = xaBeWasmMput("tv0", (al_truthy(hasV128) ? al_wrap((next + 17n)) : null), __th_35);
  const __th_37 = xaBeWasmMput("tv1", (al_truthy(hasV128) ? al_wrap((next + 18n)) : null), __th_36);
  const __th_38 = xaBeWasmMput("tv2", (al_truthy(hasV128) ? al_wrap((next + 19n)) : null), __th_37);
  const __th_39 = xaBeWasmMput("tv3", (al_truthy(hasV128) ? al_wrap((next + 20n)) : null), __th_38);
  const __th_40 = xaBeWasmMput("slots", head(sl), __th_39);
  const __th_41 = xaBeWasmMput("slot-res", srm1, __th_40);
  const __th_42 = xaBeWasmMput("K", k, __th_41);
  const __th_43 = xaBeWasmMput("S", s, __th_42);
  const __th_44 = xaBeWasmMput("N", al_wrap((k + s)), __th_43);
  const __th_45 = xaBeWasmMput("R", al_wrap((xaBeWasmAlign(r, 16n) + nat)), __th_44);
  const __th_46 = xaBeWasmMput("alloca", nth(2n, scan), __th_45);
  const __th_47 = xaBeWasmMput("framed", framed, __th_46);
  const __th_48 = xaBeWasmMput("cold-wrap", coldWrap, __th_47);
  const __th_49 = xaBeWasmMput("has-hnd", hasHnd, __th_48);
  const __th_50 = xaBeWasmMput("noguard", xaAirVHasAttrP(xaAirFnAttrs(fn), "noguard"), __th_49);
  const __th_51 = xaBeWasmMput("sv-nomv", xaAirVHasAttrP(xaAirFnAttrs(fn), "sv-nomv"), __th_50);
  const __th_52 = xaBeWasmMput("across", across, __th_51);
  const __th_53 = xaBeWasmMput(
    "ssync",
    (
      al_truthy(coldWrap)
        ? new Map()
        : xaBeWasmSsyncSkip(blks, infos, nb, across, bparams, head(sl))
    ),
    __th_52
  );
  const __th_54 = xaBeWasmMput("bidx", nth(1n, cfg), __th_53);
  const __th_55 = xaBeWasmMput("bparams", bparams, __th_54);
  const __th_56 = xaBeWasmMput("nb", nb, __th_55);
  const __th_57 = xaBeWasmMput("back", al_bool((al_len(back) > 0n)), __th_56);
  const __th_58 = xaBeWasmMput("dispatch", head(dispatch), __th_57);
  const __th_59 = xaBeWasmMput("dispatch-depths", tail(dispatch), __th_58);
  const __th_60 = xaBeWasmMput("label-levels", levels, __th_59);
  const __th_61 = xaBeWasmMput("nlabels", al_len(head(layout)), __th_60);
  const __th_62 = xaBeWasmMput(
    "res",
    (() => {
      const info = (((mc.get("fns") ?? null) === null) ? null : xaBeWasmFnInfo(xaAirFnName(fn), mc));
      if ((info === null)) {
        return xaBeWasmResVts(rets);
      } else {
        return xaBeWasmInfoRvts(info);
      }
    })(),
    __th_61
  );
  const __th_63 = xaBeWasmMput("rets", rets, __th_62);
  const __th_64 = xaBeWasmMput("dm", dm, __th_63);
  const __th_65 = xaBeWasmMput("flm", flm, __th_64);
  const __th_66 = xaBeWasmMput("rt-p", rtP, __th_65);
  const __th_67 = xaBeWasmMput(
    "rslot-m",
    (() => {
      const ng = xaAirVHasAttrP(xaAirFnAttrs(fn), "noguard");
      if ((al_truthy(framed) &&
        (!al_truthy(hasHnd)) &&
        al_truthy(xaBeWasmO(mc, "compact")) &&
        (!(xaBeWasmFnInfo("__wasm_epi", mc) === null)) &&
        (!(xaBeWasmFnInfo("__wasm_epi1", mc) === null)) &&
        (!(xaBeWasmFnInfo((al_truthy(ng) ? "__wasm_pro_ng" : "__wasm_pro"), mc) === null)) &&
        (!(xaBeWasmFnInfo((al_truthy(ng) ? "__wasm_pro0_ng" : "__wasm_pro0"), mc) === null)))) {
        return xaBeWasmSlotFidxMap("__wasm_r", 0n, 16n, mc, new Map());
      } else {
        return null;
      }
    })(),
    __th_66
  );
  return xaBeWasmMput(
    "wslot-m",
    (() => {
      const ng = xaAirVHasAttrP(xaAirFnAttrs(fn), "noguard");
      if ((al_truthy(framed) &&
        (!al_truthy(hasHnd)) &&
        al_truthy(xaBeWasmO(mc, "compact")) &&
        (!(xaBeWasmFnInfo("__wasm_epi", mc) === null)) &&
        (!(xaBeWasmFnInfo("__wasm_epi1", mc) === null)) &&
        (!(xaBeWasmFnInfo((al_truthy(ng) ? "__wasm_pro_ng" : "__wasm_pro"), mc) === null)) &&
        (!(xaBeWasmFnInfo((al_truthy(ng) ? "__wasm_pro0_ng" : "__wasm_pro0"), mc) === null)))) {
        return xaBeWasmSlotFidxMap("__wasm_w", 0n, 12n, mc, new Map());
      } else {
        return null;
      }
    })(),
    __th_67
  );
}

/** Emit one block's instructions and terminator, wrapping native 2-block loops in a direct Wasm `loop ... br 0 ... end`. */
export function xaBeWasmEmitBlk(b: unknown, bi: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const hdr = ((fx.get("nloop-hdr") ?? null).get(bi) ?? null);
  const bodyH = ((fx.get("nloop-body") ?? null).get(bi) ?? null);
  const a0 = ((hdr === null) ? acc : xaObjWasmLoop(64n, acc));
  const insts = xaAirBlkInsts(b);
  const r = xaBeWasmEmitInsts(insts, 0n, xaAirVNinsts(insts), bi, fx, mc, a0);
  const tm = xaAirBlkTerm(b);
  const r1 = ((tm === null) ? cons(xaObjWasmUnreachable(head(r)), tail(r)) : ((!(hdr === null)) ? xaBeWasmEmitNloopBr(tm, bi, fx, tail(r), head(r)) : ((!(bodyH === null)) ? xaBeWasmEmitNloopBack(tm, bodyH, fx, tail(r), head(r)) : xaBeWasmLowerTerm(tm, bi, fx, tail(r), head(r)))));
  if ((bodyH === null)) {
    return r1;
  } else {
    return cons(xaObjWasmEnd(head(r1)), tail(r1));
  }
}

/** Emit a block's instructions in order (skipping treed or fused-add16 defs, and fusing paired 2x128-bit vector accesses). */
export function xaBeWasmEmitInsts(insts: unknown, i: unknown, n: unknown, bi: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return cons(acc, mc);
  } else {
    const ins = xaAirVInstAt(insts, i);
    const ds = xaAirInstDsts(ins);
    const dn = ((pairp(ds) && (tail(ds) === null)) ? xaAirVDstName(head(ds)) : null);
    if (((!(dn === null)) &&
      ((!(xaBeWasmTreeOf(dn, fx) === null)) ||
        (!(((fx.get("dead-add16") ?? null).get(dn) ?? null) === null))))) {
      return xaBeWasmEmitInsts(insts, al_wrap((i + 1n)), n, bi, fx, mc, acc);
    } else if ((!(((fx.get("vpair-pos") ?? null).get(al_wrap((al_wrap((bi * 4294967296n)) + i))) ?? null) === null))) {
      const r = xaBeWasmEmitVpair(ins, xaAirVInstAt(insts, al_wrap((i + 1n))), bi, i, fx, mc, acc);
      return xaBeWasmEmitInsts(insts, al_wrap((i + 2n)), n, bi, fx, tail(r), head(r));
    } else {
      const src = xaAirInstSrc(ins);
      const acc0 = (((!(src === null)) && (!(xaBeWasmO(mc, "dbg") === null))) ? cons([sym("dbg"), src], acc) : acc);
      const cw = (
        al_truthy((fx.get("cold-wrap") ?? null))
          ? xaBeWasmSafepointP(ins, (mc.get("nogc") ?? null))
          : null
      );
      const acc1 = (al_truthy(cw) ? xaBeWasmPro(mapPut(fx, "framed", true), mc, acc0) : acc0);
      const r = xaBeWasmLowerInst(ins, bi, i, fx, mc, acc1);
      const a0 = (al_truthy(cw) ? xaBeWasmEpi(mapPut(fx, "framed", true), tail(r), head(r)) : head(r));
      const a1 = (
        (al_truthy((fx.get("use-tlim8") ?? null)) &&
          al_truthy(xaBeWasmMayGrowP(ins, (tail(r).get("nogc") ?? null))))
          ? xaObjWasmLocalSet((fx.get("tlim8") ?? null), xaObjWasmGlobalGet(xaBeWasmGLim(8n), a0))
          : a0
      );
      return xaBeWasmEmitInsts(insts, al_wrap((i + 1n)), n, bi, fx, tail(r), a1);
    }
  }
}

/** Emit all blocks in order, closing a Wasm label only when the next block has one. */
export function xaBeWasmEmitBlks(blks: unknown, i: unknown, n: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return cons(acc, mc);
  } else {
    const r = xaBeWasmEmitBlk(xaAirVBlkAt(blks, i), i, fx, mc, acc);
    const close = (
      al_bool((i < al_wrap((n - 1n)))) &&
      al_bool((xaBeWasmLabelLevel(fx, i) < xaBeWasmLabelLevel(fx, al_wrap((i + 1n)))))
    );
    const a1 = (al_truthy(close) ? xaObjWasmEnd(head(r)) : head(r));
    return xaBeWasmEmitBlks(blks, al_wrap((i + 1n)), n, fx, tail(r), a1);
  }
}

/** Open k nested void blocks. */
export function xaBeWasmOpenBlocks(k: unknown, acc: unknown): unknown {
  if ((k <= 0n)) {
    return acc;
  } else {
    return xaBeWasmOpenBlocks(al_wrap((k - 1n)), xaObjWasmBlock(64n, acc));
  }
}

/** Force a collection at the slow allocator boundary when the host enables the test mode. */
export function xaBeWasmAllocPro(nm: unknown, mc: unknown, acc: unknown): unknown {
  if (al_equal(nm, "rt_alloc")) {
    const __th_1 = acc;
    const __th_2 = xaObjWasmGlobalGet(xaBeWasmGGcStress(), __th_1);
    const __th_3 = xaObjWasmIf(64n, __th_2);
    const __th_4 = xaObjWasmLocalGet(0n, __th_3);
    const __th_5 = xaBeWasmRcall(xaBeWasmFidx("rt_alloc_slow", mc), mc, __th_4);
    return xaObjWasmEnd(__th_5);
  } else if (al_equal(nm, "rt_b_cons")) {
    const __th_1 = acc;
    const __th_2 = xaObjWasmGlobalGet(xaBeWasmGGcStress(), __th_1);
    const __th_3 = xaObjWasmIf(64n, __th_2);
    const __th_4 = xaObjWasmLocalGet(0n, __th_3);
    const __th_5 = xaObjWasmLocalGet(1n, __th_4);
    const __th_6 = xaBeWasmRcall(xaBeWasmFidx("rt_cons_slow", mc), mc, __th_5);
    return xaObjWasmEnd(__th_6);
  } else if (al_equal(nm, "rt_alloc_slow")) {
    const __th_1 = acc;
    const __th_2 = xaObjWasmGlobalGet(xaBeWasmGGcStress(), __th_1);
    const __th_3 = xaObjWasmIf(64n, __th_2);
    const __th_4 = xaObjWasmCall(xaBeWasmFidx("rt_gc_entry", mc), __th_3);
    const __th_5 = xaObjWasmGlobalGet(xaBeWasmGGcStressCount(), __th_4);
    const __th_6 = xaObjWasmI64Const(1n, __th_5);
    const __th_7 = xaObjWasmOp(124n, __th_6);
    const __th_8 = xaObjWasmGlobalSet(xaBeWasmGGcStressCount(), __th_7);
    return xaObjWasmEnd(__th_8);
  } else {
    return acc;
  }
}

/** Enter the loop's first block or the block selected by a previously taken backward edge. */
export function xaBeWasmEmitDispatch(fx: unknown, acc: unknown): unknown {
  const depths = (fx.get("dispatch-depths") ?? null);
  if ((depths === null)) {
    return acc;
  } else {
    const __th_1 = acc;
    const __th_2 = xaObjWasmBlock(64n, __th_1);
    const __th_3 = xaObjWasmLocalGet((fx.get("tpc") ?? null), __th_2);
    const __th_4 = xaObjWasmBrTable(depths, 0n, __th_3);
    return xaObjWasmEnd(__th_4);
  }
}

/** Emit one slot-resident entry-parameter store via outlined `__wasm_w<k>` when available, else inline `i64.store`. */
// local
function xaBeWasmInitSlotStore(k: unknown, i: unknown, tsb: unknown, wm: unknown, acc: unknown): unknown {
  const wf = ((wm === null) ? null : (wm.get(k) ?? null));
  if ((!(wf === null))) {
    return xaObjWasmCall(wf, xaObjWasmLocalGet(i, acc));
  } else {
    const __th_1 = acc;
    const __th_2 = xaObjWasmLocalGet(tsb, __th_1);
    const __th_3 = xaObjWasmLocalGet(i, __th_2);
    return xaObjWasmMem(55n, 3n, al_wrap((8n * k)), __th_3);
  }
}

/** Tail-recursive worker of xa-be-wasm-init-slot-params. */
// local
function xaBeWasmInitSlotParamsLoop(fps: unknown, eps: unknown, i: unknown, srm: unknown, tsb: unknown, wm: unknown, acc: unknown): unknown {
  if ((fps === null)) {
    return acc;
  } else {
    const fnm = xaAirVParamName(head(fps));
    const enm = (pairp(eps) ? xaAirVParamName(head(eps)) : null);
    const k1 = (srm.get(fnm) ?? null);
    const k2 = (((!(enm === null)) && (!(al_equal(enm, fnm)))) ? (srm.get(enm) ?? null) : null);
    const a1 = ((k1 === null) ? acc : xaBeWasmInitSlotStore(k1, i, tsb, wm, acc));
    const a2 = ((k2 === null) ? a1 : xaBeWasmInitSlotStore(k2, i, tsb, wm, a1));
    return xaBeWasmInitSlotParamsLoop(tail(fps), (pairp(eps) ? tail(eps) : null), al_wrap((i + 1n)), srm, tsb, wm, a2);
  }
}

/** Spill any slot-resident entry parameters into their shadow slots before entering the CFG loop. */
export function xaBeWasmInitSlotParams(fn: unknown, fx: unknown, acc: unknown): unknown {
  const srm = (fx.get("slot-res") ?? null);
  if (((srm === null) || (al_len(srm) === 0n))) {
    return acc;
  } else {
    const blks = xaAirFnBlocks(fn);
    const eps = ((xaAirVNblks(blks) > 0n) ? xaAirBlkParams(xaAirVBlkAt(blks, 0n)) : null);
    return xaBeWasmInitSlotParamsLoop(xaAirFnParams(fn), eps, 0n, srm, (fx.get("tsb") ?? null), (fx.get("wslot-m") ?? null), acc);
  }
}

/** Emit the whole function body (prologue + structured reducible CFG or fallback dispatcher), returning (body-rev . mc). */
export function xaBeWasmEmitBody(fn: unknown, fx: unknown, mc: unknown): unknown {
  if ((!((fx.get("scfg") ?? null) === null))) {
    return xaBeWasmScfgEmitBody(fn, fx, mc);
  } else {
    const blks = xaAirFnBlocks(fn);
    const a0 = xaBeWasmInitSlotParams(fn, fx, xaBeWasmPro(fx, mc, xaBeWasmAllocPro(xaAirFnName(fn), mc, null)));
    const back = (fx.get("back") ?? null);
    const a1 = xaBeWasmOpenBlocks((fx.get("nlabels") ?? null), (al_truthy(back) ? xaObjWasmLoop(64n, a0) : a0));
    const r = xaBeWasmEmitBlks(blks, 0n, (fx.get("nb") ?? null), fx, mc, xaBeWasmEmitDispatch(fx, a1));
    const a2 = (al_truthy(back) ? xaObjWasmEnd(head(r)) : head(r));
    return cons(xaObjWasmUnreachable(a2), tail(r));
  }
}

/**
 * Compile one AIR function to (list name type-params type-results locals body-rev), threading mc. Dual-width AVX2
 * selects legalize to 2x128-bit SIMD128 loops (failing closed to xa-air-opt-lv-avx2-strip-fn on unsupported shapes);
 * under --wasm-no-simd they strip to 128-bit, scalarize 128-bit copies, and reject any remaining v128 value.
 */
export function xaBeWasmCompileFn(fn00: unknown, dm: unknown, flm: unknown, rtP: unknown, mc: unknown): unknown {
  const ns = xaBeWasmO(mc, "no-simd");
  const leaf = (al_truthy(rtP) ? xaBeWasmMediaLeafRec(xaAirFnName(fn00), ns) : null);
  if ((!(leaf === null))) {
    return cons(leaf, mc);
  } else {
    const fn0 = (al_truthy(ns) ? xaAirOptLvAvx2StripFn(fn00) : xaBeWasmW256Fn(fn00, mc));
    const fn1 = (al_truthy(ns) ? xaBeWasmNosimdFn(fn0) : fn0);
    const fn = xaBeWasmPruneFn(fn1);
    const nm = xaAirFnName(fn);
    const pv = xaBeWasmParamVts(xaAirFnParams(fn), null);
    const msg = xaBeWasmFnUnsup(fn, mc);
    if ((!(msg === null))) {
      throw new Error(("unsupported on wasm32: " + msg + " in " + al_str(nm)));
    } else {
      const fx = xaBeWasmMkFx(fn, dm, flm, rtP, mc);
      const _ = (
        (al_truthy(ns) &&
          (al_truthy(xaAirVInListP(123n, pv)) ||
            al_truthy(xaAirVInListP(123n, (fx.get("res") ?? null))) ||
            al_truthy(xaAirVInListP(123n, (fx.get("ltypes") ?? null)))))
          ? (() => { throw new Error(("unsupported on wasm32 with --wasm-no-simd: v128 value in " + al_str(nm))); })()
          : true
      );
      const r = xaBeWasmEmitBody(fn, fx, mc);
      const mc1 = xaObjWasmRecDbgVmap(tail(r), rtP, nm, fn, fx, pv);
      return cons([nm, pv, (fx.get("res") ?? null), reverse((fx.get("ltypes") ?? null)), head(r)], mc1);
    }
  }
}

/** Add one reference to each of names in the count map m. */
export function xaBeWasmNsBump(names: unknown, m: unknown): unknown {
  if ((names === null)) {
    return m;
  } else {
    const c = (m.get(head(names)) ?? null);
    return xaBeWasmNsBump(tail(names), mapPut(m, head(names), ((c === null) ? 1n : al_wrap((c + 1n)))));
  }
}

/**
 * --wasm-no-simd use counts of a block's instructions, threading (all references, v.store value references, names
 * defined by 128-bit v.load).
 */
export function xaBeWasmNsCountInsts(insts: unknown, i: unknown, n: unknown, c: unknown): unknown {
  if ((i >= n)) {
    return c;
  } else {
    const ins = xaAirVInstAt(insts, i);
    const op = al_str(xaAirInstOp(ins));
    const args = xaAirInstArgs(ins);
    const d = head(xaAirInstDsts(ins));
    const v = (al_equal(op, "v.store") ? nth(3n, args) : null);
    return xaBeWasmNsCountInsts(insts, al_wrap((i + 1n)), n, [
      xaBeWasmNsBump(xaBeWasmOpsVars(args, null), nth(0n, c)),
      (al_eq(xaAirVOpTag(v), sym("var")) ? xaBeWasmNsBump([nth(1n, v)], nth(1n, c)) : nth(1n, c)),
      (
        (al_equal(op, "v.load") && al_truthy(xaBeWasmV128TyP(xaAirVDstType(d))))
          ? mapPut(nth(2n, c), xaAirVDstName(d), true)
          : nth(2n, c)
      )
    ]);
  }
}

/** Use counts of all blocks, terminator operands included. */
export function xaBeWasmNsCount(blks: unknown, i: unknown, n: unknown, c: unknown): unknown {
  if ((i >= n)) {
    return c;
  } else {
    const b = xaAirVBlkAt(blks, i);
    const insts = xaAirBlkInsts(b);
    const c1 = xaBeWasmNsCountInsts(insts, 0n, xaAirVNinsts(insts), c);
    const tm = xaAirBlkTerm(b);
    return xaBeWasmNsCount(blks, al_wrap((i + 1n)), n, (
      (tm === null)
        ? c1
        : cons(xaBeWasmNsBump(xaBeWasmOpsVars(xaAirTermArgs(tm), null), head(c1)), tail(c1))
    ));
  }
}

/** Whether 128-bit value nm is scalarized: a v.load result whose every reference is a v.store value. */
export function xaBeWasmNsP(nm: unknown, c: unknown): unknown {
  return (
    (!(nm === null))
      ? (
        al_truthy(((nth(2n, c)).get(nm) ?? null))
          ? al_equal(((nth(0n, c)).get(nm) ?? null), ((nth(1n, c)).get(nm) ?? null))
          : null
      )
      : null
  );
}

/**
 * Rewrite a scalarized v.load (v.store) into two i64 l.load (l.store) at off and off + 8, adding the offset in a
 * fresh i64 when it is not an immediate. Returns (insts-rev . valtbl).
 */
export function xaBeWasmNsSplit(ins: unknown, nm: unknown, bi: unknown, i: unknown, vt: unknown, acc: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const ld = al_equal(al_str(xaAirInstOp(ins)), "v.load");
  const off = nth(2n, args);
  const imm = al_eq(xaAirVOpTag(off), sym("imm-i"));
  const tmp = (al_str(nm) + ("%o" + (al_str(bi) + ("_" + al_str(i)))));
  const off8 = (al_truthy(imm) ? [sym("imm-i"), (nth(1n, off) + 8n)] : [sym("var"), tmp]);
  const pre = (
    al_truthy(imm)
      ? acc
      : cons(xaAirMkInst([[tmp, "i64"]], "l.add", [off, [sym("imm-i"), 8n]], null, null, null), acc)
  );
  const lo = (al_str(nm) + "%lo");
  const hi = (al_str(nm) + "%hi");
  const ty = [sym("imm-type"), "i64"];
  const base = nth(1n, args);
  const vt0 = (al_truthy(imm) ? vt : xaBeWasmMput(tmp, [tmp, "i64", null], vt));
  const vt1 = (() => {
    const __th_1 = vt0;
    const __th_2 = xaBeWasmMput(lo, [lo, "i64", null], __th_1);
    return xaBeWasmMput(hi, [hi, "i64", null], __th_2);
  })();
  return cons(
    (
      al_truthy(ld)
        ? cons(
          xaAirMkInst([[hi, "i64"]], "l.load", [ty, base, off8], null, null, null),
          cons(xaAirMkInst([[lo, "i64"]], "l.load", [ty, base, off], null, null, null), pre)
        )
        : cons(
          xaAirMkInst(null, "l.store", [ty, base, off8, [sym("var"), hi]], null, null, null),
          cons(xaAirMkInst(null, "l.store", [ty, base, off, [sym("var"), lo]], null, null, null), pre)
        )
    ),
    vt1
  );
}

/** Scalarize one block's instructions. Returns (insts-rev . valtbl). */
export function xaBeWasmNsInsts(insts: unknown, i: unknown, n: unknown, bi: unknown, c: unknown, vt: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return cons(acc, vt);
  } else {
    const ins = xaAirVInstAt(insts, i);
    const op = al_str(xaAirInstOp(ins));
    const v = nth(3n, xaAirInstArgs(ins));
    const nm = (al_equal(op, "v.load") ? xaAirVDstName(head(xaAirInstDsts(ins))) : ((al_equal(op, "v.store") && al_eq(xaAirVOpTag(v), sym("var"))) ? nth(1n, v) : null));
    const r = (
      al_truthy(xaBeWasmNsP(nm, c))
        ? xaBeWasmNsSplit(ins, nm, bi, i, vt, acc)
        : cons(cons(ins, acc), vt)
    );
    return xaBeWasmNsInsts(insts, al_wrap((i + 1n)), n, bi, c, tail(r), head(r));
  }
}

/** Scalarize every block. Returns (blocks-rev . valtbl). */
export function xaBeWasmNsBlks(blks: unknown, i: unknown, n: unknown, c: unknown, vt: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return cons(acc, vt);
  } else {
    const b = xaAirVBlkAt(blks, i);
    const insts = xaAirBlkInsts(b);
    const r = xaBeWasmNsInsts(insts, 0n, xaAirVNinsts(insts), i, c, vt, null);
    const b1 = xaAirMkBlk(
      xaAirBlkId(b),
      xaAirBlkName(b),
      xaAirBlkParams(b),
      xaAirListToVec(reverse(head(r))),
      xaAirBlkTerm(b),
      xaAirBlkAttrs(b)
    );
    return xaBeWasmNsBlks(blks, al_wrap((i + 1n)), n, c, tail(r), cons(b1, acc));
  }
}

/**
 * --wasm-no-simd: lower the 128-bit copies of the runtime (a v.load feeding only v.stores, as in the GC's object
 * moves) to scalar i64 loads and stores; any other vector code is left for the fail-closed pre-scan.
 */
export function xaBeWasmNosimdFn(fn: unknown): unknown {
  const blks = xaAirFnBlocks(fn);
  const nb = xaAirVNblks(blks);
  const c = xaBeWasmNsCount(blks, 0n, nb, [new Map(), new Map(), new Map()]);
  if ((al_len(nth(2n, c)) === 0n)) {
    return fn;
  } else {
    const r = xaBeWasmNsBlks(blks, 0n, nb, c, (() => {
      const vt = xaAirFnValtbl(fn);
      if ((vt === null)) {
        return new Map();
      } else {
        return vt;
      }
    })(), null);
    return xaAirMkFn(
      xaAirFnName(fn),
      xaAirFnParams(fn),
      xaAirFnRets(fn),
      xaAirFnEffects(fn),
      xaAirFnCaps(fn),
      xaAirListToVec(reverse(head(r))),
      tail(r),
      xaAirFnValord(fn),
      xaAirFnBlkidx(fn),
      xaAirFnAttrs(fn)
    );
  }
}

/** Compile a list of AIR functions, accumulating compiled records (reversed). */
export function xaBeWasmCompileFns(fns: unknown, dm: unknown, flm: unknown, rtP: unknown, mc: unknown, acc: unknown): unknown {
  if ((fns === null)) {
    return cons(acc, mc);
  } else {
    const r = xaBeWasmCompileFn(head(fns), dm, flm, rtP, mc);
    return xaBeWasmCompileFns(tail(fns), dm, flm, rtP, tail(r), cons(head(r), acc));
  }
}

/**
 * (ety lanes lane-bytes bytes) of a 16-byte AIR vector type, failing closed on any other type or width: wasm32
 * SIMD128 has only 128-bit vectors (256-bit AIR vectors are x86-64 AVX only).
 */
export function xaBeWasmVinfo(vty: unknown): unknown {
  if ((pairp(vty) && al_eq(head(vty), sym("vec")) && (nth(3n, xaBeA64VecInfo(vty)) === 16n))) {
    return xaBeA64VecInfo(vty);
  } else {
    throw new Error(("unsupported on wasm32: " + (formatSexp(vty) + " is not a 128-bit vector type")));
  }
}

/** Declared AIR type of operand op (a vector variable's (vec T N) type). */
export function xaBeWasmVopTy(op: unknown, fx: unknown): unknown {
  return xaAirVOpType(op, (fx.get("valtbl") ?? null));
}

/** Whether a lane element type is f32 or f64. */
export function xaBeWasmVflP(ety: unknown): unknown {
  return (al_equal(ety, "f32") || al_equal(ety, "f64"));
}

/**
 * SIMD128 sub-opcode of a lane-wise binary AIR op on element type ety, or nil where the op needs an expansion
 * (float and i64 min/max, i8 multiply). Integer compares and min/max are signed.
 */
export function xaBeWasmVbinCode(op: unknown, ety: unknown): unknown {
  const k = (al_equal(ety, "i8") ? 0n : (al_equal(ety, "i16") ? 1n : (al_equal(ety, "i32") ? 2n : (al_equal(ety, "i64") ? 3n : (al_equal(ety, "f32") ? 4n : 5n)))));
  return xaBeWasmStrCase(
    op,
    "v.add"(nth(k, [110n, 142n, 174n, 206n, 228n, 240n])),
    "v.sub"(nth(k, [113n, 145n, 177n, 209n, 229n, 241n])),
    "v.mul"(nth(k, [null, 149n, 181n, 213n, 230n, 242n])),
    "v.div"(nth(k, [null, null, null, null, 231n, 243n])),
    "v.cmpeq"(nth(k, [35n, 45n, 55n, 214n, 65n, 71n])),
    "v.cmpgt"(nth(k, [39n, 49n, 59n, 217n, 68n, 74n])),
    "v.min"(nth(k, [118n, 150n, 182n, null, null, null])),
    "v.max"(nth(k, [120n, 152n, 184n, null, null, null])),
    "v.and"(78n),
    "v.or"(80n),
    "v.xor"(81n),
    else_(null)
  );
}

/** Push vector operands x then y and apply SIMD128 sub-opcode code. Returns (acc . mc). */
export function xaBeWasmVpush2(x: unknown, y: unknown, code: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const r0 = xaBeWasmOp(x, 123n, null, fx, mc, acc);
  const r1 = xaBeWasmOp(y, 123n, null, fx, tail(r0), head(r0));
  return cons(xaObjWasmSimd(code, head(r1)), tail(r1));
}

/**
 * pmin/pmax sub-opcode for f32/f64 lanes, applied to (b, a): pmin(b, a) = (a < b) ? a : b and pmax(b, a) =
 * (a > b) ? a : b, exactly AIR float v.min/v.max (b on NaN or equal lanes, like minps/maxps with a as destination).
 */
export function xaBeWasmVfmmCode(minP: unknown, ety: unknown): unknown {
  if (al_equal(ety, "f32")) {
    if (al_truthy(minP)) {
      return 234n;
    } else {
      return 235n;
    }
  } else if (al_truthy(minP)) {
    return 246n;
  } else {
    return 247n;
  }
}

/** i64x2 signed min/max: v128.bitselect(a, b, i64x2.gt_s(b, a)) for min, bitselect(a, b, gt_s(a, b)) for max. */
export function xaBeWasmEmitVI64mm(minP: unknown, a: unknown, b: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const r0 = xaBeWasmOp(a, 123n, null, fx, mc, acc);
  const r1 = xaBeWasmOp(b, 123n, null, fx, tail(r0), head(r0));
  const r2 = (
    al_truthy(minP)
      ? xaBeWasmVpush2(b, a, 217n, fx, tail(r1), head(r1))
      : xaBeWasmVpush2(a, b, 217n, fx, tail(r1), head(r1))
  );
  return cons(xaObjWasmSimd(82n, head(r2)), tail(r2));
}

/** i8x16 wrapping multiply: the even (low) bytes of the i16x8.extmul_low/high_i8x16_s products, by one shuffle. */
export function xaBeWasmEmitVI8mul(a: unknown, b: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const r0 = xaBeWasmVpush2(a, b, 156n, fx, mc, acc);
  const r1 = xaBeWasmVpush2(a, b, 157n, fx, tail(r0), head(r0));
  return cons(
    xaObjWasmSimdBytes(
      13n,
      [0n, 2n, 4n, 6n, 8n, 10n, 12n, 14n, 16n, 18n, 20n, 22n, 24n, 26n, 28n, 30n],
      head(r1)
    ),
    tail(r1)
  );
}

/**
 * Push a lane-wise binary v.* op (add sub mul div min max and or xor cmpeq cmpgt) onto the Wasm stack, keeping
 * the exact AIR operand order of every float op so NaN payload selection matches the scalar -O1 code.
 */
export function xaBeWasmPushVbin(ins: unknown, op: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const a = nth(0n, args);
  const b = nth(1n, args);
  const ety = nth(0n, xaBeWasmVinfo(xaBeWasmVopTy(a, fx)));
  const code = xaBeWasmVbinCode(op, ety);
  const mm = (al_equal(op, "v.min") || al_equal(op, "v.max"));
  if ((!(code === null))) {
    return xaBeWasmVpush2(a, b, code, fx, mc, acc);
  } else if ((al_truthy(mm) && al_truthy(xaBeWasmVflP(ety)))) {
    return xaBeWasmVpush2(b, a, xaBeWasmVfmmCode(al_equal(op, "v.min"), ety), fx, mc, acc);
  } else if ((al_truthy(mm) && al_equal(ety, "i64"))) {
    return xaBeWasmEmitVI64mm(al_equal(op, "v.min"), a, b, fx, mc, acc);
  } else if ((al_equal(op, "v.mul") && al_equal(ety, "i8"))) {
    return xaBeWasmEmitVI8mul(a, b, fx, mc, acc);
  } else {
    throw new Error(("unsupported on wasm32: " + (op + (" on " + ety))));
  }
}

/** Lower a lane-wise binary v.* op into its v128 destination. */
export function xaBeWasmEmitVbin(ins: unknown, op: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const d0 = xaAirVDstName(head(xaAirInstDsts(ins)));
  const r = xaBeWasmPushVbin(ins, op, fx, mc, acc);
  return cons(xaBeWasmSet(d0, 123n, fx, head(r)), tail(r));
}

/** Push `v.sqrt` of `(vec f32 4)` (`f32x4.sqrt`, 227) or `(vec f64 2)` (`f64x2.sqrt`, 239) onto the Wasm stack. */
export function xaBeWasmPushVsqrt(ins: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const src = head(xaAirInstArgs(ins));
  const ety = nth(0n, xaBeWasmVinfo(xaBeWasmVopTy(src, fx)));
  const code = (al_equal(ety, "f32") ? 227n : (al_equal(ety, "f64") ? 239n : (() => { throw new Error(("unsupported on wasm32: v.sqrt on " + ety)); })()));
  const r = xaBeWasmOp(src, 123n, null, fx, mc, acc);
  return cons(xaObjWasmSimd(code, head(r)), tail(r));
}

/** Lower `v.sqrt` into its v128 destination, lane-wise IEEE-754 exactly like `l.fsqrt`. */
export function xaBeWasmEmitVsqrt(ins: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const d0 = xaAirVDstName(head(xaAirInstDsts(ins)));
  const r = xaBeWasmPushVsqrt(ins, fx, mc, acc);
  return cons(xaBeWasmSet(d0, 123n, fx, head(r)), tail(r));
}

/** Push lane k of float vector op as an f64 (f32 lanes promoted exactly). Returns (acc . mc). */
export function xaBeWasmVlaneF64(op: unknown, ety: unknown, k: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const r = xaBeWasmOp(op, 123n, null, fx, mc, acc);
  return cons(
    (
      al_equal(ety, "f32")
        ? cons(187n, xaObjWasmSimdLane(31n, k, head(r)))
        : xaObjWasmSimdLane(33n, k, head(r))
    ),
    tail(r)
  );
}

/** Push lane k of integer vector op as an i64, sign-extended from the lane width. Returns (acc . mc). */
export function xaBeWasmVlaneI64(op: unknown, ety: unknown, k: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const r = xaBeWasmOp(op, 123n, null, fx, mc, acc);
  return cons(
    xaBeWasmStrCase(
      ety,
      "i8"(cons(172n, xaObjWasmSimdLane(21n, k, head(r)))),
      "i16"(cons(172n, xaObjWasmSimdLane(24n, k, head(r)))),
      "i32"(cons(172n, xaObjWasmSimdLane(27n, k, head(r)))),
      else_(xaObjWasmSimdLane(29n, k, head(r)))
    ),
    tail(r)
  );
}

/** Prepend n lanes of the eb-byte little-endian two's-complement image of integer v (v128.const immediate bytes). */
export function xaBeWasmVconstRep(v: unknown, eb: unknown, n: unknown, acc: unknown): unknown {
  if ((n <= 0n)) {
    return acc;
  } else {
    return xaBeWasmVconstRep(v, eb, al_wrap((n - 1n)), xaObjWasmLe(v, eb, acc));
  }
}

/**
 * Lower v.broadcast: an integer immediate on integer lanes becomes v128.const (the low lane bits of the value), any
 * other source a splat (i64 sources wrapped to i32 for i8/i16/i32 lanes, which keeps the low lane bits exactly).
 */
export function xaBeWasmEmitVbcast(ins: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const hasTy = al_eq(xaAirVOpTag(head(args)), sym("imm-type"));
  const src = (al_truthy(hasTy) ? nth(1n, args) : head(args));
  const d = head(xaAirInstDsts(ins));
  const vi = xaBeWasmVinfo((al_truthy(hasTy) ? xaAirVOpArg1(head(args)) : xaAirVDstType(d)));
  const ety = nth(0n, vi);
  const fl = xaBeWasmVflP(ety);
  const r = (
    (al_eq(xaAirVOpTag(src), sym("imm-i")) && (!al_truthy(fl)))
      ? cons(xaBeWasmVconstRep(xaAirVOpArg1(src), nth(2n, vi), nth(1n, vi), xaObjWasmSimd(12n, acc)), mc)
      : (() => {
        const r0 = xaBeWasmOp(
          src,
          (al_equal(ety, "f64") ? 124n : (al_equal(ety, "f32") ? 125n : 126n)),
          null,
          fx,
          mc,
          acc
        );
        const a0 = ((al_truthy(fl) || al_equal(ety, "i64")) ? head(r0) : cons(167n, head(r0)));
        return cons(
          xaObjWasmSimd(
            xaBeWasmStrCase(ety, "i8"(15n), "i16"(16n), "i32"(17n), "i64"(18n), "f32"(19n), else_(20n)),
            a0
          ),
          tail(r0)
        );
      })()
  );
  return cons(xaBeWasmSet(xaAirVDstName(d), 123n, fx, head(r)), tail(r));
}

/**
 * Lower v.extract of scalar lane k: integer lanes sign-extended into the i64 local (the canonical narrow form, as
 * AArch64 SMOV), float lanes into their f32/f64 local. Vector-part extraction needs a 256-bit source and fails closed.
 */
export function xaBeWasmEmitVextract(ins: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const rem = (al_eq(xaAirVOpTag(head(args)), sym("imm-type")) ? tail(args) : args);
  const src = nth(0n, rem);
  const k = xaAirVOpArg1(nth(1n, rem));
  const d = head(xaAirInstDsts(ins));
  const vi = xaBeWasmVinfo(xaBeWasmVopTy(src, fx));
  const ety = nth(0n, vi);
  const chk = (
    (pairp(xaAirVDstType(d)) || (!numberp(k)) || (k < 0n) || (k >= nth(1n, vi)))
      ? (() => { throw new Error(("unsupported on wasm32: v.extract lane " + formatSexp(nth(1n, rem)))); })()
      : true
  );
  const r = (
    al_truthy(xaBeWasmVflP(ety))
      ? xaBeWasmOp(src, 123n, null, fx, mc, acc)
      : xaBeWasmVlaneI64(src, ety, k, fx, mc, acc)
  );
  const pr = (al_equal(ety, "f32") ? cons(125n, xaObjWasmSimdLane(31n, k, head(r))) : (al_equal(ety, "f64") ? cons(124n, xaObjWasmSimdLane(33n, k, head(r))) : cons(126n, head(r))));
  return cons(xaBeWasmSet(xaAirVDstName(d), head(pr), fx, tail(pr)), tail(r));
}

/**
 * Lower v.movemask: the lane sign bits in lane order (bit i from lane i, like pmovmskb / movmskps) through
 * i8x16/i16x8/i32x4/i64x2.bitmask, zero-extended to the i64 destination.
 */
export function xaBeWasmEmitVmovemask(ins: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const src = (al_eq(xaAirVOpTag(head(args)), sym("imm-type")) ? nth(1n, args) : head(args));
  const ety = nth(0n, xaBeWasmVinfo(xaBeWasmVopTy(src, fx)));
  const code = (al_equal(ety, "i8") ? 100n : (al_equal(ety, "i16") ? 132n : ((al_equal(ety, "i32") || al_equal(ety, "f32")) ? 164n : 196n)));
  const r = xaBeWasmOp(src, 123n, null, fx, mc, acc);
  return cons(
    xaBeWasmSet(
      xaAirVDstName(head(xaAirInstDsts(ins))),
      126n,
      fx,
      cons(173n, xaObjWasmSimd(code, head(r)))
    ),
    tail(r)
  );
}

/**
 * Lower v.widen of the low lanes to double width (the verified forms): i64x2.extend_low_i32x4_s for i32 -> i64 and
 * f64x2.promote_low_f32x4 for f32 -> f64.
 */
export function xaBeWasmEmitVwiden(ins: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const hasTy = al_eq(xaAirVOpTag(head(args)), sym("imm-type"));
  const src = (al_truthy(hasTy) ? nth(1n, args) : head(args));
  const d = head(xaAirInstDsts(ins));
  const dety = nth(0n, xaBeWasmVinfo((al_truthy(hasTy) ? xaAirVOpArg1(head(args)) : xaAirVDstType(d))));
  const sety = nth(0n, xaBeWasmVinfo(xaBeWasmVopTy(src, fx)));
  const code = ((al_equal(dety, "i64") && al_equal(sety, "i32")) ? 199n : ((al_equal(dety, "f64") && al_equal(sety, "f32")) ? 95n : (() => { throw new Error(("unsupported on wasm32: v.widen " + (sety + (" -> " + dety)))); })()));
  const r = xaBeWasmOp(src, 123n, null, fx, mc, acc);
  return cons(xaBeWasmSet(xaAirVDstName(d), 123n, fx, xaObjWasmSimd(code, head(r))), tail(r));
}

/**
 * Fold integer lanes k..n-1 of src into the i64 accumulator local tb with reduction rop (min/max select the lane
 * on lane < acc / lane > acc, as the AArch64 csel fold).
 */
export function xaBeWasmVredI(rop: unknown, src: unknown, ety: unknown, k: unknown, n: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  if ((k >= n)) {
    return cons(acc, mc);
  } else {
    const tb = (fx.get("tb") ?? null);
    const tc = (fx.get("tc") ?? null);
    const r = xaBeWasmVlaneI64(src, ety, k, fx, mc, acc);
    const a1 = (
      (al_equal(rop, "min") || al_equal(rop, "max"))
        ? xaBeWasmAsm(
          head(r),
          lset(tc),
          lget(tc),
          lget(tb),
          lget(tc),
          lget(tb),
          op((al_equal(rop, "min") ? 83n : 85n)),
          select(),
          lset(tb)
        )
        : xaBeWasmAsm(
          head(r),
          lget(tb),
          op(
            xaBeWasmStrCase(
              rop,
              "mul"(126n),
              "and"(131n),
              "or"(132n),
              "xor"(133n),
              "add"(124n),
              else_((() => { throw new Error(("unsupported on wasm32: v.reduce " + rop)); })())
            )
          ),
          lset(tb)
        )
    );
    return xaBeWasmVredI(rop, src, ety, al_wrap((k + 1n)), n, fx, tail(r), a1);
  }
}

/**
 * Fold float lanes k..n-1 of src into the f64 accumulator local tf: add/mul in lane order, min/max keeping a NaN
 * accumulator, else taking a NaN lane, else the ordered min/max (the AArch64 kit's fold, bit for bit).
 */
export function xaBeWasmVredF(rop: unknown, src: unknown, ety: unknown, k: unknown, n: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  if ((k >= n)) {
    return cons(acc, mc);
  } else {
    const tf = (fx.get("tf") ?? null);
    const tf2 = (fx.get("tf2") ?? null);
    const r = xaBeWasmVlaneF64(src, ety, k, fx, mc, acc);
    const a1 = (
      (al_equal(rop, "min") || al_equal(rop, "max"))
        ? xaBeWasmAsm(
          head(r),
          lset(tf2),
          lget(tf),
          lget(tf2),
          lget(tf),
          lget(tf),
          op(98n),
          lget(tf),
          lget(tf2),
          op((al_equal(rop, "min") ? 101n : 102n)),
          op(114n),
          select(),
          lset(tf)
        )
        : xaBeWasmAsm(
          head(r),
          lset(tf2),
          lget(tf),
          lget(tf2),
          op(
            xaBeWasmStrCase(
              rop,
              "mul"(162n),
              "add"(160n),
              else_((() => { throw new Error(("unsupported on wasm32: v.reduce " + rop)); })())
            )
          ),
          lset(tf)
        )
    );
    return xaBeWasmVredF(rop, src, ety, al_wrap((k + 1n)), n, fx, tail(r), a1);
  }
}

/** Keep the reduction accumulator on the stack in lane order, including f32's wide intermediate. */
export function xaBeWasmVredStack(code: unknown, src: unknown, ety: unknown, k: unknown, n: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  if ((k >= n)) {
    return cons(acc, mc);
  } else {
    const r = (
      al_truthy(xaBeWasmVflP(ety))
        ? xaBeWasmVlaneF64(src, ety, k, fx, mc, acc)
        : xaBeWasmVlaneI64(src, ety, k, fx, mc, acc)
    );
    return xaBeWasmVredStack(code, src, ety, al_wrap((k + 1n)), n, fx, tail(r), ((k === 0n) ? head(r) : cons(code, head(r))));
  }
}

/** Select a stack-fold instruction only where the scalar lane order and operand types stay unchanged. */
export function xaBeWasmVredStackOp(rop: unknown, ety: unknown): unknown {
  if (al_truthy(xaBeWasmVflP(ety))) {
    return xaBeWasmStrCase(rop, "add"(160n), "mul"(162n), else_(null));
  } else {
    return xaBeWasmStrCase(rop, "add"(124n), "mul"(126n), "and"(131n), "or"(132n), "xor"(133n), else_(null));
  }
}

/**
 * Lower v.reduce (add mul and or xor min max, default add) of all lanes in lane order: integer lanes in i64 then
 * wrapped to the lane width, float lanes in f64 with one final rounding for f32.
 */
export function xaBeWasmEmitVreduce(ins: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const hasRop = al_eq(xaAirVOpTag(head(args)), sym("imm-sym"));
  const rop = (al_truthy(hasRop) ? stringDowncase(al_str(xaAirVOpArg1(head(args)))) : "add");
  const rem = (al_truthy(hasRop) ? tail(args) : args);
  const src = (al_eq(xaAirVOpTag(head(rem)), sym("imm-type")) ? nth(1n, rem) : head(rem));
  const vi = xaBeWasmVinfo(xaBeWasmVopTy(src, fx));
  const ety = nth(0n, vi);
  const d0 = xaAirVDstName(head(xaAirInstDsts(ins)));
  const code = xaBeWasmVredStackOp(rop, ety);
  if ((!(code === null))) {
    const r = xaBeWasmVredStack(code, src, ety, 0n, nth(1n, vi), fx, mc, acc);
    const a = head(r);
    return cons(
      (al_equal(ety, "f32") ? xaBeWasmSet(d0, 125n, fx, cons(182n, a)) : (al_equal(ety, "f64") ? xaBeWasmSet(d0, 124n, fx, a) : xaBeWasmSet(d0, 126n, fx, xaBeWasmWrap(ety, a)))),
      tail(r)
    );
  } else if (al_truthy(xaBeWasmVflP(ety))) {
    const tf = (fx.get("tf") ?? null);
    const r0 = xaBeWasmVlaneF64(src, ety, 0n, fx, mc, acc);
    const r1 = xaBeWasmVredF(rop, src, ety, 1n, nth(1n, vi), fx, tail(r0), xaObjWasmLocalSet(tf, head(r0)));
    const a2 = xaObjWasmLocalGet(tf, head(r1));
    return cons(
      (
        al_equal(ety, "f32")
          ? xaBeWasmSet(d0, 125n, fx, cons(182n, a2))
          : xaBeWasmSet(d0, 124n, fx, a2)
      ),
      tail(r1)
    );
  } else {
    const tb = (fx.get("tb") ?? null);
    const r0 = xaBeWasmVlaneI64(src, ety, 0n, fx, mc, acc);
    const r1 = xaBeWasmVredI(rop, src, ety, 1n, nth(1n, vi), fx, tail(r0), xaObjWasmLocalSet(tb, head(r0)));
    return cons(xaBeWasmSet(d0, 126n, fx, xaBeWasmWrap(ety, xaObjWasmLocalGet(tb, head(r1)))), tail(r1));
  }
}

/** SIMD128-lowered v.* ops beyond v.load / v.store / v.zeroupper (used by the fail-closed pre-scan). */
export function xaBeWasmSimdOpP(op: unknown): unknown {
  return (
    al_equal(op, "v.add") ||
    (
      al_equal(op, "v.sub") ||
      (
        al_equal(op, "v.mul") ||
        (
          al_equal(op, "v.min") ||
          (
            al_equal(op, "v.max") ||
            (
              al_equal(op, "v.and") ||
              (
                al_equal(op, "v.or") ||
                (
                  al_equal(op, "v.xor") ||
                  (
                    al_equal(op, "v.cmpeq") ||
                    (
                      al_equal(op, "v.cmpgt") ||
                      (
                        al_equal(op, "v.fma") ||
                        (
                          al_equal(op, "v.sdot") ||
                          (
                            al_equal(op, "v.broadcast") ||
                            (
                              al_equal(op, "v.extract") ||
                              (
                                al_equal(op, "v.movemask") ||
                                (
                                  al_equal(op, "v.widen") ||
                                  (
                                    al_equal(op, "v.reduce") ||
                                    (
                                      al_equal(op, "v.div") ||
                                      (al_equal(op, "v.sqrt") || (al_equal(op, "v.f16.widen") || al_equal(op, "v.f16.narrow")))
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

/** Whether op is a v.* vector op (the fail-closed pre-scan width-checks every one of them). */
export function xaBeWasmVopP(op: unknown): unknown {
  return (stringp(op) && (al_bool((al_len(op) > 2n)) && al_equal(al_sub(op, 0n, 2n), "v.")));
}

/** Whether vector type ty is a 16-byte (vec T N), the only width SIMD128 holds in one v128. */
export function xaBeWasmV128TyP(ty: unknown): unknown {
  return (pairp(ty) && (al_eq(head(ty), sym("vec")) && al_bool((nth(3n, xaBeA64VecInfo(ty)) === 16n))));
}

/** Whether any vector type among the dsts types is not 16 bytes wide. */
export function xaBeWasmVWideDstsP(dsts: unknown): unknown {
  if ((dsts === null)) {
    return null;
  } else if (al_truthy(xaBeWasmVWideTyP(xaAirVDstType(head(dsts))))) {
    return true;
  } else {
    return xaBeWasmVWideDstsP(tail(dsts));
  }
}

/** Whether ty is a (vec T N) type that is not 16 bytes wide (scalar types are never wide). */
export function xaBeWasmVWideTyP(ty: unknown): unknown {
  return (pairp(ty) && (al_eq(head(ty), sym("vec")) && al_bool((!al_truthy(xaBeWasmV128TyP(ty))))));
}

/**
 * Whether v.* op names a vector type SIMD128 cannot hold: a v.load / v.store whose leading imm-type is not a 16-byte
 * vector, any other v.* op whose leading imm-type or result is a vector of another width (every vector operand is
 * some v.* op's result, so checking all of them covers every operand too).
 */
export function xaBeWasmVWideP(op: unknown, args: unknown, dsts: unknown): unknown {
  const a0 = (pairp(args) ? head(args) : null);
  const ty = (al_eq(xaAirVOpTag(a0), sym("imm-type")) ? xaAirVOpArg1(a0) : null);
  if ((al_equal(op, "v.load") || al_equal(op, "v.store"))) {
    return al_bool((!al_truthy(xaBeWasmV128TyP(ty))));
  } else if (al_truthy(xaBeWasmVWideTyP(ty))) {
    return true;
  } else {
    return xaBeWasmVWideDstsP(dsts);
  }
}

/**
 * Pass 1 of bytecode peephole: elide single-use `local.set L; local.get L`, self-copy `local.get L; local.set L`,
 * dead `local.tee L` (0 gets), and turn dead `local.set L` into `drop`.
 */
export function xaBeWasmPeepDeadRw(xs: unknown, np: unknown, gc: unknown, sc: unknown, tc: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else if (pairp(head(xs))) {
    return xaBeWasmPeepDeadRw(tail(xs), np, gc, sc, tc, cons(head(xs), acc));
  } else if ((head(xs) === 34n)) {
    const r1 = xaObjWasmPpUleb(tail(xs), 0n, 1n);
    const idx = head(r1);
    if (((idx >= np) && ((gc.get(idx) ?? null) === null))) {
      return xaBeWasmPeepDeadRw(tail(r1), np, gc, sc, tc, acc);
    } else {
      const cp = xaObjWasmPpCopyImm(34n, tail(xs), cons(34n, acc));
      return xaBeWasmPeepDeadRw(head(cp), np, gc, sc, tc, tail(cp));
    }
  } else if ((head(xs) === 32n)) {
    const r1 = xaObjWasmPpUleb(tail(xs), 0n, 1n);
    const idx = head(r1);
    const sk = xaObjWasmPpSkipDbg(tail(r1), acc);
    const r2 = head(sk);
    if ((pairp(r2) &&
      (!pairp(head(r2))) &&
      (head(r2) === 33n) &&
      (head(xaObjWasmPpUleb(tail(r2), 0n, 1n)) === idx))) {
      return xaBeWasmPeepDeadRw(tail(xaObjWasmPpUleb(tail(r2), 0n, 1n)), np, gc, sc, tc, tail(sk));
    } else {
      const cp = xaObjWasmPpCopyImm(32n, tail(xs), cons(32n, acc));
      return xaBeWasmPeepDeadRw(head(cp), np, gc, sc, tc, tail(cp));
    }
  } else if ((head(xs) === 33n)) {
    const r1 = xaObjWasmPpUleb(tail(xs), 0n, 1n);
    const idx = head(r1);
    const rest = tail(r1);
    if (((idx >= np) && ((gc.get(idx) ?? null) === null) && ((tc.get(idx) ?? null) === null))) {
      return xaBeWasmPeepDeadRw(rest, np, gc, sc, tc, cons(26n, acc));
    } else if (((idx >= np) &&
      al_equal((sc.get(idx) ?? null), 1n) &&
      al_equal((gc.get(idx) ?? null), 1n) &&
      ((tc.get(idx) ?? null) === null))) {
      const sk = xaObjWasmPpSkipDbg(rest, acc);
      const rest2 = head(sk);
      if ((pairp(rest2) && (!pairp(head(rest2))) && (head(rest2) === 32n))) {
        const r2 = xaObjWasmPpUleb(tail(rest2), 0n, 1n);
        if ((head(r2) === idx)) {
          return xaBeWasmPeepDeadRw(tail(r2), np, gc, sc, tc, tail(sk));
        } else {
          const cp = xaObjWasmPpCopyImm(33n, tail(xs), cons(33n, acc));
          return xaBeWasmPeepDeadRw(head(cp), np, gc, sc, tc, tail(cp));
        }
      } else {
        const cp = xaObjWasmPpCopyImm(33n, tail(xs), cons(33n, acc));
        return xaBeWasmPeepDeadRw(head(cp), np, gc, sc, tc, tail(cp));
      }
    } else {
      const cp = xaObjWasmPpCopyImm(33n, tail(xs), cons(33n, acc));
      return xaBeWasmPeepDeadRw(head(cp), np, gc, sc, tc, tail(cp));
    }
  } else {
    const cp = xaObjWasmPpCopyImm(head(xs), tail(xs), cons(head(xs), acc));
    return xaBeWasmPeepDeadRw(head(cp), np, gc, sc, tc, tail(cp));
  }
}

/** Fold identity `i32.const 1; i32.and` (after bool), `i32.const -1; i32.and`, or `i64.const -1; i64.and`. */
export function xaBeWasmPeepAndId(andOp: unknown, nextPrev: unknown, rest: unknown, acc: unknown): unknown {
  const sk = xaObjWasmPpSkipDbg(rest, acc);
  const r = head(sk);
  if ((pairp(r) && (!pairp(head(r))) && (head(r) === andOp))) {
    return [tail(r), nextPrev, tail(sk)];
  } else {
    return null;
  }
}

/**
 * Match `i64.const 3; i64.shl; [i64.const 8*K; i64.add/sub;] i64.const 3; i64.shr_s` right after a 32-bit or
 * narrower i64 producer (`i64.extend_i32_{s,u}` or `i64.load{8,16,32}_{s,u}`), unscaling `8*K -> K` (saving 6+ B).
 */
export function xaBeWasmPeepNarrowUnscale(afterProd: unknown, accProd: unknown): unknown {
  const sk1 = xaObjWasmPpSkipDbg(afterProd, accProd);
  const r1 = head(sk1);
  if ((!(pairp(r1) &&
    (!pairp(head(r1))) &&
    (head(r1) === 66n) &&
    pairp(tail(r1)) &&
    (!pairp(head(tail(r1)))) &&
    (head(tail(r1)) === 3n)))) {
    return null;
  } else {
    const sk2 = xaObjWasmPpSkipDbg(tail(tail(r1)), tail(sk1));
    const r2 = head(sk2);
    if ((!(pairp(r2) && (!pairp(head(r2))) && (head(r2) === 134n)))) {
      return null;
    } else {
      const sk3 = xaObjWasmPpSkipDbg(tail(r2), tail(sk2));
      const r3 = head(sk3);
      if ((!(pairp(r3) && (!pairp(head(r3))) && (head(r3) === 66n) && pairp(tail(r3))))) {
        return null;
      } else {
        const sl = xaBeWasmPeepSleb(tail(r3), 0n, 1n);
        const cv = head(sl);
        const sk4 = xaObjWasmPpSkipDbg(tail(sl), tail(sk3));
        const r4 = head(sk4);
        if ((al_equal(cv, 3n) && pairp(r4) && (!pairp(head(r4))) && (head(r4) === 135n))) {
          return [tail(r4), null, tail(sk4)];
        } else if ((numberp(cv) &&
          (cv >= -2147483648n) &&
          (cv <= 2147483640n) &&
          ((cv & 7n) === 0n) &&
          pairp(r4) &&
          (!pairp(head(r4))) &&
          ((head(r4) === 124n) || (head(r4) === 125n)))) {
          const aop = head(r4);
          const sk5 = xaObjWasmPpSkipDbg(tail(r4), tail(sk4));
          const r5 = head(sk5);
          if ((!(pairp(r5) &&
            (!pairp(head(r5))) &&
            (head(r5) === 66n) &&
            pairp(tail(r5)) &&
            (!pairp(head(tail(r5)))) &&
            (head(tail(r5)) === 3n)))) {
            return null;
          } else {
            const sk6 = xaObjWasmPpSkipDbg(tail(tail(r5)), tail(sk5));
            const r6 = head(sk6);
            if ((pairp(r6) && (!pairp(head(r6))) && (head(r6) === 135n))) {
              const k = (cv >> 3n);
              const a1 = ((k === 0n) ? tail(sk6) : cons(aop, xaObjWasmI64Const(k, tail(sk6))));
              return [tail(r6), null, a1];
            } else {
              return null;
            }
          }
        } else {
          return null;
        }
      }
    }
  }
}

/** Split list `xs` at `k`, returning `(cons prefix-rev tail)`. */
// local
function xaBeWasmSplitAt(xs: unknown, k: unknown, acc: unknown): unknown {
  if (((xs === null) || (k <= 0n))) {
    return cons(reverse(acc), xs);
  } else {
    return xaBeWasmSplitAt(tail(xs), al_wrap((k - 1n)), cons(head(xs), acc));
  }
}

/**
 * Classify function name `nm` + approximate token count `ntok` into a 1-char LZ77 cluster prefix:
 * "0" = runtime `rt_*`, "1" = small getters/stubs (`<= 45` tokens), "2" = `make-*` constructors, "3" = other.
 */
// local
function xaBeWasmKindPfx(nm: unknown, ntok: unknown): unknown {
  const n = al_len(nm);
  if (((n >= 3n) && al_equal(al_sub(nm, 0n, 3n), "rt_"))) {
    return "0";
  } else if ((ntok <= 45n)) {
    return "1";
  } else if (al_truthy((() => {
    const sl = stringFind(nm, "/make-", 0n);
    return (al_bool((sl >= 0n)) || (al_bool((n >= 5n)) && al_equal(al_sub(nm, 0n, 5n), "make-")));
  })())) {
    return "2";
  } else {
    return "3";
  }
}

/** Build map `old-idx -> func-name` from `nms` starting at `i`. */
// local
function xaBeWasmNmMap(nms: unknown, i: unknown, m: unknown): unknown {
  if ((nms === null)) {
    return m;
  } else {
    return xaBeWasmNmMap(tail(nms), al_wrap((i + 1n)), mapPut(m, i, head(nms)));
  }
}

/** Lexicographic byte comparison `a < b` (tail-recursive, Stage-0 safe). */
// local
function xaBeWasmStrLt(a: unknown, b: unknown, i: unknown, na: unknown, nb: unknown): unknown {
  if ((i >= na)) {
    return al_bool((na < nb));
  } else if ((i >= nb)) {
    return null;
  } else {
    const ca = al_at(a, i);
    const cb = al_at(b, i);
    if ((ca === cb)) {
      return xaBeWasmStrLt(a, b, al_wrap((i + 1n)), na, nb);
    } else {
      return al_bool((ca < cb));
    }
  }
}

/** Compare two `(name . (old-idx . fn-rec))` entries by `(name, old-idx)` ascending. */
// local
function xaBeWasmNmLt(a: unknown, b: unknown): unknown {
  const sa = head(a);
  const sb = head(b);
  if (al_equal(sa, sb)) {
    return al_bool((head(tail(a)) < head(tail(b))));
  } else {
    return xaBeWasmStrLt(sa, sb, 0n, al_len(sa), al_len(sb));
  }
}

/** Merge two name-sorted entry lists. */
// local
function xaBeWasmNmMerge(a: unknown, b: unknown, acc: unknown): unknown {
  if ((a === null)) {
    return xaObjWasmPpRevcat(b, acc);
  } else if ((b === null)) {
    return xaObjWasmPpRevcat(a, acc);
  } else if (al_truthy(xaBeWasmNmLt(head(a), head(b)))) {
    return xaBeWasmNmMerge(tail(a), b, cons(head(a), acc));
  } else {
    return xaBeWasmNmMerge(a, tail(b), cons(head(b), acc));
  }
}

/** Merge adjacent sorted run pairs in one tail-recursive pass. */
// local
function xaBeWasmNmPass(runs: unknown, acc: unknown): unknown {
  if ((runs === null)) {
    return acc;
  } else if ((tail(runs) === null)) {
    return cons(head(runs), acc);
  } else {
    return xaBeWasmNmPass(tail(tail(runs)), cons(reverse(xaBeWasmNmMerge(head(runs), head(tail(runs)), null)), acc));
  }
}

/** Repeatedly merge name-sorted runs until one sorted list remains (tail-recursive, Stage-0 safe). */
// local
function xaBeWasmNmFold(runs: unknown): unknown {
  if ((runs === null)) {
    return null;
  } else if ((tail(runs) === null)) {
    return head(runs);
  } else {
    return xaBeWasmNmFold(xaBeWasmNmPass(runs, null));
  }
}

/** Re-key cold hot-entries with `((cat kind-pfx nm) . (old-idx . fn-rec))` for LZ77-friendly clustering. */
// local
function xaBeWasmRekeyNm(es: unknown, nmM: unknown, acc: unknown): unknown {
  if ((es === null)) {
    return reverse(acc);
  } else {
    const e = head(es);
    const idx = head(tail(e));
    const revBody = nth(2n, tail(tail(e)));
    const nm = (() => {
      const v = (nmM.get(idx) ?? null);
      if ((v === null)) {
        return "";
      } else {
        return v;
      }
    })();
    const k = (xaBeWasmKindPfx(nm, xaListLen(revBody)) + nm);
    return xaBeWasmRekeyNm(tail(es), nmM, cons(cons(k, tail(e)), acc));
  }
}

/** Partition hot-entries `es` into `(cons named unnamed)` using `nm-m`, keeping unnamed thunks for the contiguous tail. */
// local
function xaBeWasmSplitNamed(es: unknown, nmM: unknown, named: unknown, unnamed: unknown): unknown {
  if ((es === null)) {
    return cons(reverse(named), reverse(unnamed));
  } else {
    const e = head(es);
    const idx = head(tail(e));
    if ((xaBeWasmDebugName((nmM.get(idx) ?? null)) === null)) {
      return xaBeWasmSplitNamed(tail(es), nmM, named, cons(cons("", tail(e)), unnamed));
    } else {
      return xaBeWasmSplitNamed(tail(es), nmM, cons(e, named), unnamed);
    }
  }
}

/**
 * Order surviving functions for `--wasm-compact`: top `128 - nimp` hottest named callees in 1-byte ULEB128 indices,
 * remaining named functions clustered by `(kind, name)` for Gzip LZ77 matches, and unnamed thunks at the tail.
 */
// local
function xaBeWasmCompactOrder(fs: unknown, nimp: unknown, seen: unknown, allNms: unknown): unknown {
  const cnts = xaObjWasmPpCallCounts(fs, nimp, seen, new Map());
  const sorted = xaObjWasmPpSortHot(xaObjWasmPpHotEnts(fs, nimp, seen, cnts, null));
  const nmM = xaBeWasmNmMap(allNms, 0n, new Map());
  const part = xaBeWasmSplitNamed(sorted, nmM, null, null);
  const sp = xaBeWasmSplitAt(head(part), al_wrap((128n - nimp)), null);
  const hot = head(sp);
  const cold = xaBeWasmNmFold(xaObjWasmPpHotRuns(xaBeWasmRekeyNm(tail(sp), nmM, null), null));
  const thunks = xaBeWasmNmFold(xaObjWasmPpHotRuns(tail(part), null));
  return xaAppendFast(hot, xaAppendFast(cold, thunks));
}

/**
 * Compact Wasm32 shaker: places the top `128 - nimp` hottest named callees in 1-byte ULEB128 indices `nimp..127`,
 * clusters remaining named functions by `(kind, name)` for Gzip LZ77 matches, and keeps unnamed thunks at the tail.
 */
export function xaBeWasmShakeCompact(fs: unknown, nimp: unknown, roots: unknown, allNms: unknown): unknown {
  const seen = xaObjWasmPpReach(roots, xaObjWasmPpCallmap(fs, nimp, new Map()), new Map());
  const impM = xaObjWasmPpImpMap(0n, nimp, new Map());
  if ((al_wrap((nimp + al_len(seen))) <= 128n)) {
    const remap = xaObjWasmPpRenum(fs, nimp, nimp, seen, impM);
    return cons(xaObjWasmPpKeep(fs, nimp, seen, remap, null), remap);
  } else {
    const ordered = xaBeWasmCompactOrder(fs, nimp, seen, allNms);
    const remap = xaObjWasmPpHotRenum(ordered, nimp, impM);
    return cons(xaObjWasmPpHotKeep(ordered, remap, null), remap);
  }
}

/** Like `xa-be-wasm-shake-compact`, returning `(list funcs remap exact-dbg-rows lmaps)` so `-g` preserves exact Code bytes. */
export function xaBeWasmShakeCompactDbg(fs: unknown, nimp: unknown, roots: unknown, allNms: unknown): unknown {
  const seen = xaObjWasmPpReach(roots, xaObjWasmPpCallmap(fs, nimp, new Map()), new Map());
  const impM = xaObjWasmPpImpMap(0n, nimp, new Map());
  if ((al_wrap((nimp + al_len(seen))) <= 128n)) {
    const remap = xaObjWasmPpRenum(fs, nimp, nimp, seen, impM);
    const kr = xaObjWasmPpKeepDbg(fs, nimp, seen, remap, null, null, null);
    return [nth(0n, kr), remap, nth(1n, kr), nth(2n, kr)];
  } else {
    const ordered = xaBeWasmCompactOrder(fs, nimp, seen, allNms);
    const remap = xaObjWasmPpHotRenum(ordered, nimp, impM);
    const kr = xaObjWasmPpHotKeepDbg(ordered, remap, null, null, null);
    return [nth(0n, kr), remap, nth(1n, kr), nth(2n, kr)];
  }
}

/**
 * True when operand `opnd` is a non-heap-pointer immediate (`imm-i` within 61-bit fixnum range, or `imm-nil`/`imm-true`/`imm-bool`).
 * Rejects wide BigInt `imm-i` constants (which lower to heap BigInt objects via `xbig_*` and MUST stay GC-rooted).
 */
// local
function xaBeWasmImmConstOpndP(opnd: unknown): unknown {
  const tg = xaAirVOpTag(opnd);
  if ((al_eq(tg, sym("imm-nil")) || al_eq(tg, sym("imm-true")) || al_eq(tg, sym("imm-bool")))) {
    return true;
  } else if (al_eq(tg, sym("imm-i"))) {
    const v = xaAirVOpArg1(opnd);
    return (
      numberp(v) &&
      (
        al_bool((!f64p(v))) &&
        (al_bool((v >= -1152921504606846976n)) && al_bool((v <= 1152921504606846975n)))
      )
    );
  } else {
    return null;
  }
}

/** True when any block in `blks[i..nb-1]` carries the `"handler"` attribute (in-function catch handler). */
// local
function xaBeWasmImmHasHndP(blks: unknown, i: bigint, nb: bigint): unknown {
  if ((i >= nb)) {
    return null;
  } else if (al_truthy(xaAirVHasAttrP(xaAirBlkAttrs(xaAirVBlkAt(blks, i)), "handler"))) {
    return true;
  } else {
    return xaBeWasmImmHasHndP(blks, al_wrap((i + 1n)), nb);
  }
}

/**
 * Scan instructions of one block to collect proven non-heap-pointer (`fix` / `nil` / `t`) `val` names.
 * In block 0 before any GC safepoint (and only when `has-hnd` is false, so failed `chk_i64` cannot jump to an
 * in-function catch handler), `call.rt rt_wasm_chk_i64(v)` proves `v` is a tagged fixnum for its lifetime.
 */
// local
function xaBeWasmImmInsts(insts: unknown, i: unknown, n: unknown, immM: unknown, immFns: unknown, blk0P: unknown, hasHnd: unknown, safeSeen: unknown, emptyNg: unknown): unknown {
  if ((i >= n)) {
    return immM;
  } else {
    const ins = xaAirVInstAt(insts, i);
    const op = al_str(xaAirInstOp(ins));
    const args = xaAirInstArgs(ins);
    const dst = xaBeWasmGdDst(ins);
    const m1 = ((al_truthy(dst) &&
      al_equal(op, "h.const") &&
      pairp(args) &&
      al_truthy(xaBeWasmImmConstOpndP(head(args)))) ? mapPut(immM, dst, true) : ((al_truthy(dst) && al_equal(op, "l.tag.fix")) ? mapPut(immM, dst, true) : ((al_equal(op, "call.rt") && pairp(args)) ? (() => {
      const cn = xaAirVCalleeName(args);
      if ((al_truthy(dst) && (!al_truthy(hasHnd)) && al_equal(cn, "rt_wasm_sget_i64"))) {
        return mapPut(immM, dst, true);
      } else if ((al_truthy(blk0P) &&
        (!al_truthy(hasHnd)) &&
        (!al_truthy(safeSeen)) &&
        al_equal(cn, "rt_wasm_chk_i64") &&
        (xaListLen(args) === 2n) &&
        al_eq(xaAirVOpTag(nth(1n, args)), sym("var")))) {
        return mapPut(immM, xaAirVOpArg1(nth(1n, args)), true);
      } else {
        return immM;
      }
    })() : ((al_truthy(dst) &&
      (al_equal(op, "call") || al_equal(op, "call.u")) &&
      pairp(args) &&
      (!((immFns.get(xaAirVCalleeName(args)) ?? null) === null))) ? mapPut(immM, dst, true) : immM))));
    const ss1 = (al_truthy(safeSeen) ? safeSeen : (al_truthy(blk0P) ? xaBeWasmSafepointP(ins, emptyNg) : null));
    return xaBeWasmImmInsts(insts, al_wrap((i + 1n)), n, m1, immFns, blk0P, hasHnd, ss1, emptyNg);
  }
}

/** Scan all blocks of `fn` to collect proven non-heap-pointer `val` names. */
// local
function xaBeWasmImmBlks(blks: unknown, bi: unknown, nb: unknown, immM: unknown, immFns: unknown, hasHnd: unknown, emptyNg: unknown): unknown {
  if ((bi >= nb)) {
    return immM;
  } else {
    const b = xaAirVBlkAt(blks, bi);
    const insts = xaAirBlkInsts(b);
    const m1 = xaBeWasmImmInsts(insts, 0n, xaAirVNinsts(insts), immM, immFns, al_bool((bi === 0n)), hasHnd, null, emptyNg);
    return xaBeWasmImmBlks(blks, al_wrap((bi + 1n)), nb, m1, immFns, hasHnd, emptyNg);
  }
}

/** True when every return terminator across `blks` yields a proven non-heap-pointer immediate (rejecting unknown forms). */
// local
function xaBeWasmImmRetsOkP(blks: unknown, bi: unknown, nb: unknown, immM: unknown, immFns: unknown): unknown {
  if ((bi >= nb)) {
    return true;
  } else {
    const b = xaAirVBlkAt(blks, bi);
    const tm = xaAirBlkTerm(b);
    const op = ((tm === null) ? "" : al_str(xaAirTermOp(tm)));
    const ta = ((tm === null) ? null : xaAirTermArgs(tm));
    const ok = (al_equal(op, "ret") ? (
      (xaListLen(ta) === 1n)
        ? al_or(
          xaBeWasmImmConstOpndP(head(ta)),
          () => (
            al_eq(xaAirVOpTag(head(ta)), sym("var")) &&
            al_bool((!((immM.get(xaAirVOpArg1(head(ta))) ?? null) === null)))
          )
        )
        : null
    ) : (al_equal(op, "tailcall.rt") ? (pairp(ta) && al_equal(xaAirVCalleeName(ta), "rt_wasm_sget_i64")) : ((al_equal(op, "tailcall") || al_equal(op, "tailcall.u")) ? (pairp(ta) && al_bool((!((immFns.get(xaAirVCalleeName(ta)) ?? null) === null)))) : ((al_equal(op, "jump") ||
      al_equal(op, "br") ||
      al_equal(op, "switch") ||
      al_equal(op, "trap") ||
      al_equal(op, "unreachable") ||
      al_equal(op, "h.case")) ? true : null))));
    if (al_truthy(ok)) {
      return xaBeWasmImmRetsOkP(blks, al_wrap((bi + 1n)), nb, immM, immFns);
    } else {
      return null;
    }
  }
}

/** Collect names of 1-val-return functions in `fns` whose return value is proven immediate (`fix`/`nil`/`t`). */
export function xaBeWasmImmRetRound(fns: unknown, immFns: unknown, acc: unknown, emptyNg: unknown): unknown {
  if ((fns === null)) {
    return acc;
  } else {
    const fn = head(fns);
    const rets = xaAirFnRets(fn);
    const blks = xaAirFnBlocks(fn);
    const nb = xaAirVNblks(blks);
    const ok = (
      (xaListLen(rets) === 1n)
        ? (
          al_equal(head(rets), "val")
            ? (
              (nb > 0n)
                ? (() => {
                  const hh = xaBeWasmImmHasHndP(blks, 0n, nb);
                  const im = xaBeWasmImmBlks(blks, 0n, nb, new Map(), immFns, hh, emptyNg);
                  return xaBeWasmImmRetsOkP(blks, 0n, nb, im, immFns);
                })()
                : null
            )
            : null
        )
        : null
    );
    return xaBeWasmImmRetRound(tail(fns), immFns, (al_truthy(ok) ? mapPut(acc, xaAirFnName(fn), true) : acc), emptyNg);
  }
}

/** Stamp `"nogc-imm"` fact onto proven immediate `val` entries in `vt` while preserving all 6 SSA metadata fields. */
// local
function xaBeWasmStampVt(ks: unknown, vt: unknown): unknown {
  if ((ks === null)) {
    return vt;
  } else {
    const k = head(ks);
    const e = (vt.get(k) ?? null);
    const vt1 = (
      (pairp(e) &&
        al_equal(xaBeWasmTyname(nth(1n, e)), "val") &&
        (!(al_truthy(xaAirVHasFactP(nth(2n, e), "fix")))) &&
        (!(al_truthy(xaAirVHasFactP(nth(2n, e), "nogc-imm")))))
        ? mapPut(vt, k, cons(nth(0n, e), cons(nth(1n, e), cons(cons("nogc-imm", nth(2n, e)), tail(tail(tail(e)))))))
        : vt
    );
    return xaBeWasmStampVt(tail(ks), vt1);
  }
}

/** Stamp "nogc-imm" across all functions in `fns` using `imm-fns`. */
export function xaBeWasmStampImmFns(fns: unknown, immFns: unknown, emptyNg: unknown, acc: unknown): unknown {
  if ((fns === null)) {
    return reverse(acc);
  } else {
    const fn = head(fns);
    const blks = xaAirFnBlocks(fn);
    const nb = xaAirVNblks(blks);
    const im = (
      (nb > 0n)
        ? xaBeWasmImmBlks(blks, 0n, nb, new Map(), immFns, xaBeWasmImmHasHndP(blks, 0n, nb), emptyNg)
        : new Map()
    );
    const fn1 = (
      (al_len(im) === 0n)
        ? fn
        : (() => {
          const vt0 = xaAirFnValtbl(fn);
          const vt1 = xaBeWasmStampVt(mapKeys(im), vt0);
          return xaAirMkFn(
            xaAirFnName(fn),
            xaAirFnParams(fn),
            xaAirFnRets(fn),
            xaAirFnEffects(fn),
            xaAirFnCaps(fn),
            blks,
            vt1,
            xaAirFnValord(fn),
            xaAirFnBlkidx(fn),
            xaAirFnAttrs(fn)
          );
        })()
    );
    return xaBeWasmStampImmFns(tail(fns), immFns, emptyNg, cons(fn1, acc));
  }
}

/**
 * Recompute cached `$g_tsb` from restored `$fp` (0 when `$fp == 0`, else `(fp - 8) - 8 * load_i64(fp - 8)`),
 * using i32 scratch local `tmp` so unwind/host-return/reset paths never leave `$g_tsb` pointing at an unwound frame.
 */
export function xaBeWasmSyncTsbFromFp(tmp: unknown, acc: unknown): unknown {
  return xaBeWasmAsm(
    acc,
    gget(xaBeWasmGFp()),
    op(167n),
    ltee(tmp),
    if_(64n),
    lget(tmp),
    i32(8n),
    op(107n),
    lget(tmp),
    i32(8n),
    op(107n),
    mem(41n, 3n, 0n),
    op(167n),
    i32(3n),
    op(116n),
    op(107n),
    gset(xaBeWasmGTsb()),
    else_(),
    i32(0n),
    gset(xaBeWasmGTsb()),
    end()
  );
}

/** Compact Wasm32 `rt_w1d_strbuf_push_i64` and `rt_fbip_strbuf_push_i64` (replaces 4 KiB unrolled SWAR8). */
export function xaBeWasmDietStrbufI64Routines(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1d_strbuf_push_i64",
      [[sym("sb"), sym("val")], [sym("value"), sym("val")], [sym("unique"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [
        sym("let*"),
        [
          [sym("x"), sym("i64"), [sym("call"), "rt_w1d_val_to_i64", sym("value")]],
          [sym("neg"), sym("i64"), [sym("if"), [sym("<"), sym("x"), 0n], 1n, 0n]],
          [sym("u"), sym("i64"), [sym("if"), [sym("<"), sym("x"), 0n], [sym("-"), 0n, sym("x")], sym("x")]],
          [sym("buf"), sym("ptr"), [sym("alloca"), 24n]],
          [sym("idx"), sym("i64"), 24n]
        ],
        [
          sym("if"),
          [sym("=="), sym("u"), 0n],
          [
            sym("progn"),
            [sym("set!"), sym("idx"), 23n],
            [sym("store"), sym("i8"), sym("buf"), 23n, [sym("trunc"), sym("i8"), 48n]]
          ],
          [
            sym("while"),
            [sym("!="), sym("u"), 0n],
            [sym("set!"), sym("idx"), [sym("-"), sym("idx"), 1n]],
            [
              sym("store"),
              sym("i8"),
              sym("buf"),
              sym("idx"),
              [sym("trunc"), sym("i8"), [sym("+"), [sym("urem"), sym("u"), 10n], 48n]]
            ],
            [sym("set!"), sym("u"), [sym("udiv"), sym("u"), 10n]]
          ]
        ],
        [
          sym("if"),
          [sym("!="), sym("neg"), 0n],
          [
            sym("progn"),
            [sym("set!"), sym("idx"), [sym("-"), sym("idx"), 1n]],
            [sym("store"), sym("i8"), sym("buf"), sym("idx"), [sym("trunc"), sym("i8"), 45n]]
          ]
        ],
        [
          sym("let"),
          [[sym("cnt"), sym("i64"), [sym("-"), 24n, sym("idx")]]],
          [
            sym("let-mv"),
            [[sym("out"), sym("val")], [sym("n"), sym("i64")]],
            [sym("call"), "rt_w1d_strbuf_reserve", sym("sb"), sym("cnt"), sym("unique")],
            [
              sym("let"),
              [[sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), sym("out")]]]],
              [
                sym("memcpy"),
                [sym("ptr+"), sym("p"), [sym("+"), sym("n"), 19n]],
                [sym("ptr+"), sym("buf"), sym("idx")],
                sym("cnt")
              ],
              [sym("store"), sym("i64"), sym("p"), 3n, [sym("+"), sym("n"), sym("cnt")]],
              [sym("ret"), sym("out")]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_fbip_strbuf_push_i64",
      [[sym("sb"), sym("val")], [sym("x"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [sym("tailcall"), "rt_w1d_strbuf_push_i64", sym("sb"), sym("x"), 1n]
    ]
  ];
}

/** Frameless struct-getter helpers (`rt_wasm_sget_*`) for `--wasm-compact` 1-block getter outlining. */
export function xaBeWasmDietSgetRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_wasm_sget_any",
      [
        [sym("v"), sym("val")],
        [sym("len_fx"), sym("i64")],
        [sym("sym"), sym("val")],
        [sym("off"), sym("i64")]
      ],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [sym("call-void"), "rt_wasm_chk_struct", sym("v"), sym("len_fx"), sym("sym")],
      [sym("ret"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("val->i64"), sym("v")]], sym("off")]]
    ],
    [
      sym("routine"),
      "rt_wasm_sget_i64",
      [
        [sym("v"), sym("val")],
        [sym("len_fx"), sym("i64")],
        [sym("sym"), sym("val")],
        [sym("off"), sym("i64")]
      ],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [sym("call-void"), "rt_wasm_chk_struct", sym("v"), sym("len_fx"), sym("sym")],
      [
        sym("let"),
        [
          [
            sym("r"),
            sym("val"),
            [sym("load"), sym("val"), [sym("i64->ptr"), [sym("val->i64"), sym("v")]], sym("off")]
          ]
        ],
        [sym("call-void"), "rt_wasm_chk_i64", sym("r")],
        [sym("ret"), sym("r")]
      ]
    ],
    [
      sym("routine"),
      "rt_wasm_sget_int",
      [
        [sym("v"), sym("val")],
        [sym("len_fx"), sym("i64")],
        [sym("sym"), sym("val")],
        [sym("off"), sym("i64")]
      ],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [sym("call-void"), "rt_wasm_chk_struct", sym("v"), sym("len_fx"), sym("sym")],
      [
        sym("let"),
        [
          [
            sym("r"),
            sym("val"),
            [sym("load"), sym("val"), [sym("i64->ptr"), [sym("val->i64"), sym("v")]], sym("off")]
          ]
        ],
        [sym("call-void"), "rt_wasm_chk_int", sym("r")],
        [sym("ret"), sym("r")]
      ]
    ],
    [
      sym("routine"),
      "rt_wasm_sget_tag2",
      [
        [sym("v"), sym("val")],
        [sym("len_fx"), sym("i64")],
        [sym("sym"), sym("val")],
        [sym("off"), sym("i64")]
      ],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [sym("call-void"), "rt_wasm_chk_struct", sym("v"), sym("len_fx"), sym("sym")],
      [
        sym("let"),
        [
          [
            sym("r"),
            sym("val"),
            [sym("load"), sym("val"), [sym("i64->ptr"), [sym("val->i64"), sym("v")]], sym("off")]
          ]
        ],
        [sym("call-void"), "rt_wasm_chk_tag2", sym("r")],
        [sym("ret"), sym("r")]
      ]
    ],
    [
      sym("routine"),
      "rt_wasm_sget_pair",
      [
        [sym("v"), sym("val")],
        [sym("len_fx"), sym("i64")],
        [sym("sym"), sym("val")],
        [sym("off"), sym("i64")]
      ],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [sym("call-void"), "rt_wasm_chk_struct", sym("v"), sym("len_fx"), sym("sym")],
      [
        sym("let"),
        [
          [
            sym("r"),
            sym("val"),
            [sym("load"), sym("val"), [sym("i64->ptr"), [sym("val->i64"), sym("v")]], sym("off")]
          ]
        ],
        [sym("call-void"), "rt_wasm_chk_pair", sym("r")],
        [sym("ret"), sym("r")]
      ]
    ],
    [
      sym("routine"),
      "rt_wasm_sget_sub",
      [
        [sym("v"), sym("val")],
        [sym("len_fx"), sym("i64")],
        [sym("sym"), sym("val")],
        [sym("off"), sym("i64")],
        [sym("sub"), sym("i64")]
      ],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [sym("call-void"), "rt_wasm_chk_struct", sym("v"), sym("len_fx"), sym("sym")],
      [
        sym("let"),
        [
          [
            sym("r"),
            sym("val"),
            [sym("load"), sym("val"), [sym("i64->ptr"), [sym("val->i64"), sym("v")]], sym("off")]
          ]
        ],
        [sym("call-void"), "rt_wasm_chk_sub", sym("r"), sym("sub")],
        [sym("ret"), sym("r")]
      ]
    ]
  ];
}

/** True when any parameter `(name . ty)` in `params` has FFI type string `want`. */
// local
function xaBeWasmParamsHasTyP(params: unknown, want: unknown): unknown {
  if ((params === null)) {
    return null;
  } else {
    const p = head(params);
    const ty = (pairp(p) ? al_str(tail(p)) : al_str(p));
    if (al_equal(ty, want)) {
      return true;
    } else {
      return xaBeWasmParamsHasTyP(tail(params), want);
    }
  }
}

/** True when any `export-c` declaration in `exps` takes a parameter of FFI type `want` (e.g. `"c-bytes"`). */
export function xaBeWasmExpsHasTyP(exps: unknown, want: unknown): unknown {
  if ((exps === null)) {
    return null;
  } else if (al_truthy(xaBeWasmParamsHasTyP(xaFfiExpParams(head(exps)), want))) {
    return true;
  } else {
    return xaBeWasmExpsHasTyP(tail(exps), want);
  }
}

/** Convert each export parameter into a val stored in frame slot si (consuming 2 i32 locals for `c-bytes`). */
export function xaBeWasmExpParamsAt(ps: unknown, si: unknown, li: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return acc;
  } else {
    const ty = al_str(tail(head(ps)));
    if (al_equal(ty, "c-bytes")) {
      const push = xaBeWasmAsm(
        null,
        lget(li),
        op(173n),
        lget(al_wrap((li + 1n))),
        op(173n),
        callFn("rt_ffi_cbytes_to_val", mc)
      );
      return xaBeWasmExpParamsAt(tail(ps), al_wrap((si + 1n)), al_wrap((li + 2n)), fx, mc, xaBeWasmSlotPut(si, push, fx, acc));
    } else {
      return xaBeWasmExpParamsAt(tail(ps), al_wrap((si + 1n)), al_wrap((li + 1n)), fx, mc, xaBeWasmSlotPut(si, xaBeWasmFfiIn(ty, mc, xaObjWasmLocalGet(li, null)), fx, acc));
    }
  }
}

/** Convert each export parameter into a val stored in frame slot i. */
export function xaBeWasmExpParams(ps: unknown, i: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  return xaBeWasmExpParamsAt(ps, i, i, fx, mc, acc);
}

/** Wasm valtypes of FFI parameters (`c-bytes` expands to two `i32` params: ptr, len). */
export function xaBeWasmFfiPvts(ps: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return reverse(acc);
  } else {
    const ty = al_str(tail(head(ps)));
    if (al_equal(ty, "c-bytes")) {
      return xaBeWasmFfiPvts(tail(ps), cons(127n, cons(127n, acc)));
    } else {
      return xaBeWasmFfiPvts(tail(ps), cons(xaBeWasmFfiVt(ty), acc));
    }
  }
}

