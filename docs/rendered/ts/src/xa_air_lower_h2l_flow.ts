// [Alien pure view (ts) | 136 fns, 0 structs | 0 effectful]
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

/** Seed the kind map from function and block parameter facts, in lowering order. */
// local
function xaAirH2lSeedParams(ps: unknown, kindMap: unknown): unknown {
  if ((ps === null)) {
    return kindMap;
  } else {
    const p = head(ps);
    const pk = xaAirH2lExtractFactKind(nth(2n, p));
    return xaAirH2lSeedParams(tail(ps), ((pk === null) ? kindMap : mapPut(kindMap, head(p), pk)));
  }
}

/** Keep function-signature names reserved even in parsed AIR where only block parameters are indexed. */
// local
function xaAirH2lReserveParams(ps: unknown, used: unknown): unknown {
  if ((ps === null)) {
    return used;
  } else {
    const name = head(head(ps));
    return xaAirH2lReserveParams(tail(ps), (used.has(name) ? used : xaSbPut(name, true, used)));
  }
}

/** Shortlist box producers before edge kind propagation. An immediate runtime callee cannot change under SSA substitution. */
// local
function xaAirH2lF64SiteP(op: unknown, args: unknown): unknown {
  return (
    al_equal(op, "h.f64.box")
      ? true
      : (
        al_equal(op, "call.rt")
          ? (
            pairp(args)
              ? (
                al_eq(xaAirVOpTag(head(args)), sym("imm-sym"))
                  ? (() => {
                    const callee = al_str(xaAirVOpArg1(head(args)));
                    return (
                      al_equal(callee, "rt_b_at")
                        ? true
                        : (
                          al_equal(callee, "rt_b_f32_vec_ref")
                            ? true
                            : al_or(stringEqAt(callee, 0n, "rt_b_f64"), () => xaWordRtF64P(callee))
                        )
                    );
                  })()
                  : null
              )
              : null
          )
          : null
      )
  );
}

/**
 * Seed a block's aliases and kinds, and collect only potential box producers and raw unbox definitions.
 * Candidate classification waits until edge kinds and vector-read substitutions are complete.
 */
// local
function xaAirH2lSeedInsts(insts: unknown, i: unknown, n: unknown, b: unknown, subst: unknown, kindMap: unknown, sites: unknown, localf: unknown, dataMap: unknown): unknown {
  if ((i >= n)) {
    return [subst, kindMap, sites, localf];
  } else {
    const ins = al_vec_ref(insts, i);
    const dsts = xaAirInstDsts(ins);
    if (((dsts === null) || (!(tail(dsts) === null)))) {
      return xaAirH2lSeedInsts(insts, al_wrap((i + 1n)), n, b, subst, kindMap, sites, localf, dataMap);
    } else {
      const dnm = head(head(dsts));
      const op0 = xaAirInstOp(ins);
      const op = (stringp(op0) ? op0 : al_str(op0));
      const args = xaAirInstArgs(ins);
      const ns = ((al_equal(op, "h.refine") && pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("var"))) ? (
        al_truthy(xaAirH2lRefineNarrowsP(args, kindMap))
          ? subst
          : mapPut(subst, dnm, xaAirVOpArg1(head(args)))
      ) : ((al_equal(op, "h.check") && pairp(tail(args)) && al_eq(xaAirVOpTag(nth(1n, args)), sym("var"))) ? mapPut(subst, dnm, xaAirVOpArg1(nth(1n, args))) : subst));
      const ik = xaAirH2lInstKind(op, args, xaAirInstFacts(ins), kindMap, dataMap);
      const nkm = ((ik === null) ? kindMap : mapPut(kindMap, dnm, ik));
      const nl = (al_equal(op, "h.f64.unbox") ? mapPut(localf, dnm, b) : localf);
      const nsites = (al_truthy(xaAirH2lF64SiteP(op, args)) ? cons(cons(b, ins), sites) : sites);
      return xaAirH2lSeedInsts(insts, al_wrap((i + 1n)), n, b, ns, nkm, nsites, nl, dataMap);
    }
  }
}

/** Seed H-to-L metadata in block order, reusing the AIR function's existing name indices for fresh-name checks. */
// local
function xaAirH2lSeedBlks(blocks: unknown, b: unknown, nb: unknown, subst: unknown, kindMap: unknown, sites: unknown, localf: unknown, dataMap: unknown): unknown {
  if ((b >= nb)) {
    return [subst, kindMap, sites, localf];
  } else {
    const blk = al_vec_ref(blocks, b);
    const km = xaAirH2lSeedParams(xaAirBlkParams(blk), kindMap);
    const insts = xaAirBlkInsts(blk);
    const r = xaAirH2lSeedInsts(insts, 0n, al_len(insts), b, subst, km, sites, localf, dataMap);
    return xaAirH2lSeedBlks(blocks, al_wrap((b + 1n)), nb, head(r), nth(1n, r), nth(2n, r), nth(3n, r), dataMap);
  }
}

/**
 * Propagate known kinds (fixnum immediates or typed variables) from a single predecessor's branch
 * arguments to target block parameters.
 */
export function xaAirH2lPropParamKinds(params: unknown, args: unknown, kindMap: unknown): unknown {
  if (((params === null) || (args === null))) {
    return kindMap;
  } else {
    const pnm = nth(0n, head(params));
    const a = head(args);
    const ak = (al_eq(xaAirVOpTag(a), sym("imm-i")) ? "fix" : (al_eq(xaAirVOpTag(a), sym("var")) ? xaSbGetVal(xaAirVOpArg1(a), kindMap) : null));
    const nkm = (((!(ak === null)) && (xaSbHasP(pnm, kindMap) === null)) ? xaSbPut(pnm, ak, kindMap) : kindMap);
    return xaAirH2lPropParamKinds(tail(params), tail(args), nkm);
  }
}

/** Propagate kinds along a non-handler block's only forward edge. Instruction-level targets may have extra edges. */
// local
function xaAirH2lPropSinglePred(blocks: unknown, b: unknown, nb: unknown, emap: unknown, irefs: unknown, kindMap: unknown): unknown {
  if ((b >= nb)) {
    return kindMap;
  } else {
    const blk = al_vec_ref(blocks, b);
    const ps = xaAirBlkParams(blk);
    const bname = xaAirBlkName(blk);
    const edges = (pairp(ps) ? emap.get(bname) : null);
    const edge = ((pairp(edges) && (tail(edges) === null)) ? head(edges) : null);
    const nkm = (
      (pairp(edge) &&
        (head(edge) < b) &&
        (!(al_truthy(xaAirVHasAttrP(xaAirBlkAttrs(blk), "handler")))) &&
        (!irefs.has(bname)) &&
        (xaListLen(ps) === xaListLen(tail(edge))))
        ? xaAirH2lPropParamKinds(ps, tail(edge), kindMap)
        : kindMap
    );
    return xaAirH2lPropSinglePred(blocks, al_wrap((b + 1n)), nb, emap, irefs, nkm);
  }
}

/** Record terminator edges as target -> list of (source index . arguments), including repeated switch targets. */
// local
function xaAirH2lRecEdgeArgs(ops: unknown, b: unknown, emap: unknown): unknown {
  if ((ops === null)) {
    return emap;
  } else {
    const opnd = head(ops);
    if (al_eq(xaAirVOpTag(opnd), sym("blk-ref"))) {
      const tname = nth(1n, opnd);
      return xaAirH2lRecEdgeArgs(tail(ops), b, mapPut(emap, tname, cons(cons(b, nth(2n, opnd)), emap.get(tname))));
    } else if ((pairp(opnd) && al_eq(head(opnd), sym("sw-arm")))) {
      return xaAirH2lRecEdgeArgs(cons(nth(2n, opnd), tail(ops)), b, emap);
    } else {
      return xaAirH2lRecEdgeArgs(tail(ops), b, emap);
    }
  }
}

/**
 * Add the blocks named by blk-ref operands (bare or inside sw-arm groups) of one non-terminator instruction (catch
 * handlers, h.case arms) to `acc`.
 */
export function xaAirH2lMarkInstBlkrefs(ops: unknown, acc: unknown): unknown {
  if ((ops === null)) {
    return acc;
  } else {
    const o = head(ops);
    const tag = (pairp(o) ? head(o) : null);
    if (al_eq(tag, sym("blk-ref"))) {
      return xaAirH2lMarkInstBlkrefs(tail(ops), xaSbPut(head(tail(o)), true, acc));
    } else if (al_eq(tag, sym("sw-arm"))) {
      return xaAirH2lMarkInstBlkrefs(cons(nth(2n, o), tail(ops)), acc);
    } else {
      return xaAirH2lMarkInstBlkrefs(tail(ops), acc);
    }
  }
}

/**
 * Collect instruction-level edges, region barriers and vector-shape eligibility in one walk.
 * Once an instruction names a block or opens/closes a region, vector analysis is disabled.
 */
// local
function xaAirH2lScanInstMeta(insts: unknown, i: unknown, n: unknown, subst: unknown, valtbl: unknown, blocks: unknown, irefs: unknown, region: unknown, cls: unknown): unknown {
  if ((i >= n)) {
    return [irefs, region, cls];
  } else {
    const ins = al_vec_ref(insts, i);
    const op0 = xaAirInstOp(ins);
    const op = (stringp(op0) ? op0 : al_str(op0));
    const args = xaAirInstArgs(ins);
    const nextRefs = xaAirH2lMarkInstBlkrefs(args, irefs);
    const nextRegion = (
      al_truthy(region)
        ? region
        : (
          al_equal(op, "h.arena.enter") ||
          (
            al_equal(op, "h.arena.exit") ||
            (al_equal(op, "h.catch.enter") || al_equal(op, "h.catch.exit"))
          )
        )
    );
    const nextCls = ((al_truthy(nextRegion) || (!(nextRefs === null))) ? sym("none") : (al_eq(cls, sym("fbip")) ? cls : (al_truthy(xaAirH2lVsFbipP(op, args)) ? sym("fbip") : ((al_eq(cls, sym("none")) && (!(xaAirH2lVsDesc(op, ins, subst, valtbl, blocks) === null))) ? sym("ok") : cls))));
    return xaAirH2lScanInstMeta(insts, al_wrap((i + 1n)), n, subst, valtbl, blocks, nextRefs, nextRegion, nextCls);
  }
}

/** Compute ((terminator edges . instruction edges) region? vector-class) for one AIR-H function. */
// local
function xaAirH2lScanMeta(blocks: unknown, b: unknown, nb: unknown, subst: unknown, valtbl: unknown, emap: unknown, irefs: unknown, region: unknown, cls: unknown): unknown {
  if ((b >= nb)) {
    return [cons(emap, ((irefs === null) ? new Map() : irefs)), region, cls];
  } else {
    const blk = al_vec_ref(blocks, b);
    const term = xaAirBlkTerm(blk);
    const insts = xaAirBlkInsts(blk);
    const nemap = ((term === null) ? emap : xaAirH2lRecEdgeArgs(xaAirTermArgs(term), b, emap));
    const meta = xaAirH2lScanInstMeta(insts, 0n, al_len(insts), subst, valtbl, blocks, irefs, (al_truthy(region) ? region : xaAirVHasAttrP(xaAirBlkAttrs(blk), "handler")), cls);
    return xaAirH2lScanMeta(blocks, al_wrap((b + 1n)), nb, subst, valtbl, nemap, head(meta), nth(1n, meta), nth(2n, meta));
  }
}

/** True iff every recorded edge passes exactly np arguments. */
export function xaAirH2lMpEdgesArityP(edges: unknown, np: unknown): unknown {
  if ((edges === null)) {
    return true;
  } else if ((xaListLen(tail(head(edges))) === np)) {
    return xaAirH2lMpEdgesArityP(tail(edges), np);
  } else {
    return null;
  }
}

/**
 * Param blocks eligible for edge-based kind inference: (bname params edges) for each non-entry, non-handler block
 * that no instruction operand names and whose recorded edges all pass one argument per param.
 */
export function xaAirH2lMpCands(blocks: unknown, b: unknown, nb: unknown, emap: unknown, irefs: unknown, acc: unknown): unknown {
  if ((b >= nb)) {
    return acc;
  } else {
    const blk = al_vec_ref(blocks, b);
    const bname = xaAirBlkName(blk);
    const ps = xaAirBlkParams(blk);
    const edges = xaSbGetVal(bname, emap);
    const ok = (
      pairp(ps)
        ? (
          pairp(edges)
            ? (
              (!(al_truthy(xaAirVHasAttrP(xaAirBlkAttrs(blk), "handler"))))
                ? ((xaSbGetVal(bname, irefs) === null) ? xaAirH2lMpEdgesArityP(edges, xaListLen(ps)) : null)
                : null
            )
            : null
        )
        : null
    );
    return xaAirH2lMpCands(blocks, al_wrap((b + 1n)), nb, emap, irefs, (al_truthy(ok) ? cons([bname, ps, edges], acc) : acc));
  }
}

/** Add the val-typed params of one candidate block that have no kind yet to the candidate set. */
export function xaAirH2lMpCsetParams(ps: unknown, kindMap: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return acc;
  } else {
    const pnm = nth(0n, head(ps));
    return xaAirH2lMpCsetParams(tail(ps), kindMap, (
      (al_truthy(xaSbHasP(pnm, kindMap)) || (!(al_equal(al_str(nth(1n, head(ps))), "val"))))
        ? acc
        : xaSbPut(pnm, true, acc)
    ));
  }
}

/** Set of all not-yet-kinded params of the candidate blocks. */
export function xaAirH2lMpCset(cands: unknown, kindMap: unknown, acc: unknown): unknown {
  if ((cands === null)) {
    return acc;
  } else {
    return xaAirH2lMpCset(tail(cands), kindMap, xaAirH2lMpCsetParams(nth(1n, head(cands)), kindMap, acc));
  }
}

/**
 * Canonical name of a kind that edge-based param inference propagates (fixnums, the list family, the vector family,
 * strings, symbols, maps and typed vectors; the `str`/`sym` kind aliases of `h.check` canonicalize), else nil. Boxed
 * `f64` stays out: an `f64` param kind selects the unboxed-loop rewrite.
 */
export function xaAirH2lMpKind(k: unknown): unknown {
  if (al_equal(k, "str")) {
    return "string";
  } else if (al_equal(k, "sym")) {
    return "symbol";
  } else if ((al_equal(k, "fix") ||
    al_equal(k, "pair") ||
    al_equal(k, "nil") ||
    al_equal(k, "list") ||
    al_equal(k, "vec") ||
    al_equal(k, "struct") ||
    al_equal(k, "raw-f64-struct") ||
    al_equal(k, "raw-i64-struct") ||
    al_equal(k, "string") ||
    al_equal(k, "symbol") ||
    al_equal(k, "map") ||
    al_equal(k, "future") ||
    al_equal(k, "i64-vec") ||
    al_equal(k, "f64-vec") ||
    al_equal(k, "f32-vec") ||
    al_equal(k, "i32-vec") ||
    al_equal(k, "u8-vec"))) {
    return k;
  } else {
    return null;
  }
}

/** True for the members of the list family (`pair`, `nil`, `list`). */
export function xaAirH2lMpListFamP(k: unknown): unknown {
  return (al_equal(k, "pair") || (al_equal(k, "nil") || al_equal(k, "list")));
}

/** True for the members of the vector family (every one a tag-5 object with subtag 104, 120 or 152). */
export function xaAirH2lMpVecFamP(k: unknown): unknown {
  return (
    al_equal(k, "vec") ||
    (al_equal(k, "struct") || (al_equal(k, "raw-f64-struct") || al_equal(k, "raw-i64-struct")))
  );
}

/**
 * Kind of one edge argument under the current assumption: a propagated kind (`xa-air-h2l-mp-kind`; fixnum literals
 * count as "fix"), 'top (undecided candidate param) or 'none.
 */
export function xaAirH2lMpArgKind(a: unknown, kindMap: unknown, cset: unknown, pk: unknown): unknown {
  const tg = xaAirVOpTag(a);
  if (al_eq(tg, sym("imm-i"))) {
    if (al_truthy(xaAirLFixnumFits(xaAirVOpArg1(a)))) {
      return "fix";
    } else {
      return sym("none");
    }
  } else if (al_eq(tg, sym("imm-nil"))) {
    return "nil";
  } else if (al_eq(tg, sym("var"))) {
    const vn = xaAirVOpArg1(a);
    const k = xaSbGetVal(vn, kindMap);
    if ((!(k === null))) {
      const ck = xaAirH2lMpKind(k);
      if ((ck === null)) {
        return sym("none");
      } else {
        return ck;
      }
    } else if (al_truthy(xaSbHasP(vn, pk))) {
      return xaSbGetVal(vn, pk);
    } else if (al_truthy(xaSbHasP(vn, cset))) {
      return sym("top");
    } else {
      return sym("none");
    }
  } else {
    return sym("none");
  }
}

/**
 * Lattice join of edge kinds: 'top is the identity, 'none absorbs, equal kinds stay, two members of the list or vector
 * family widen to `list` or `vec`, and any other pair is 'none.
 */
export function xaAirH2lMpMeet(acc: unknown, k: unknown): unknown {
  if (al_eq(k, sym("top"))) {
    return acc;
  } else if (al_eq(acc, sym("top"))) {
    return k;
  } else if ((al_eq(acc, sym("none")) || al_eq(k, sym("none")))) {
    return sym("none");
  } else if (al_equal(acc, k)) {
    return acc;
  } else if ((al_truthy(xaAirH2lMpListFamP(acc)) && al_truthy(xaAirH2lMpListFamP(k)))) {
    return "list";
  } else if ((al_truthy(xaAirH2lMpVecFamP(acc)) && al_truthy(xaAirH2lMpVecFamP(k)))) {
    return "vec";
  } else {
    return sym("none");
  }
}

/** Meet of argument j over every edge. */
export function xaAirH2lMpEdgesMeet(edges: unknown, j: unknown, kindMap: unknown, cset: unknown, pk: unknown, acc: unknown): unknown {
  if (((edges === null) || al_eq(acc, sym("none")))) {
    return acc;
  } else {
    return xaAirH2lMpEdgesMeet(tail(edges), j, kindMap, cset, pk, xaAirH2lMpMeet(acc, xaAirH2lMpArgKind(nth(j, tail(head(edges))), kindMap, cset, pk)));
  }
}

/**
 * Re-evaluate the candidate params of one block; returns (pk . changed). States only descend (top -> kind -> family
 * kind -> none).
 */
export function xaAirH2lMpUpdateParams(ps: unknown, j: unknown, edges: unknown, kindMap: unknown, cset: unknown, pk: unknown, changed: unknown): unknown {
  if ((ps === null)) {
    return cons(pk, changed);
  } else {
    const pnm = nth(0n, head(ps));
    if ((!(al_truthy(xaSbHasP(pnm, cset))))) {
      return xaAirH2lMpUpdateParams(tail(ps), al_wrap((j + 1n)), edges, kindMap, cset, pk, changed);
    } else {
      const cur = (al_truthy(xaSbHasP(pnm, pk)) ? xaSbGetVal(pnm, pk) : sym("top"));
      const nk = xaAirH2lMpEdgesMeet(edges, j, kindMap, cset, pk, sym("top"));
      if ((al_eq(nk, sym("top")) || al_equal(nk, cur))) {
        return xaAirH2lMpUpdateParams(tail(ps), al_wrap((j + 1n)), edges, kindMap, cset, pk, changed);
      } else {
        return xaAirH2lMpUpdateParams(tail(ps), al_wrap((j + 1n)), edges, kindMap, cset, xaSbPut(pnm, nk, pk), true);
      }
    }
  }
}

/** One pass over all candidate blocks; returns (pk . changed). */
export function xaAirH2lMpPass(cands: unknown, kindMap: unknown, cset: unknown, pk: unknown, changed: unknown): unknown {
  if ((cands === null)) {
    return cons(pk, changed);
  } else {
    const c = head(cands);
    const r = xaAirH2lMpUpdateParams(nth(1n, c), 0n, nth(2n, c), kindMap, cset, pk, changed);
    return xaAirH2lMpPass(tail(cands), kindMap, cset, head(r), tail(r));
  }
}

/** Iterate passes to the greatest fixpoint; a run that has not converged within `iters` passes infers nothing. */
export function xaAirH2lMpFix(cands: unknown, kindMap: unknown, cset: unknown, pk: unknown, iters: unknown): unknown {
  const r = xaAirH2lMpPass(cands, kindMap, cset, pk, null);
  if ((tail(r) === null)) {
    return head(r);
  } else if ((iters <= 0n)) {
    return new Map();
  } else {
    return xaAirH2lMpFix(cands, kindMap, cset, head(r), al_wrap((iters - 1n)));
  }
}

/** Copy the params that settled on a concrete kind into the kind map. */
export function xaAirH2lMpMerge(ks: unknown, pk: unknown, kindMap: unknown): unknown {
  if ((ks === null)) {
    return kindMap;
  } else {
    const k = xaSbGetVal(head(ks), pk);
    return xaAirH2lMpMerge(tail(ks), pk, (stringp(k) ? xaSbPut(head(ks), k, kindMap) : kindMap));
  }
}

/**
 * Edge-based kinds for params of multi-predecessor blocks (loop headers, joins): a param gets the join of the kinds
 * every incoming terminator edge passes, with params passed around a cycle optimistically assumed to agree until some
 * edge disagrees (`sc` is the edge pair from xa-air-h2l-scan-meta). Lets h2l drop tag checks on loop-carried typed counters,
 * accumulators and lists (a `list` param tested non-nil is a pair).
 */
export function xaAirH2lPropMultiPred(blocks: unknown, nb: unknown, sc: unknown, kindMap: unknown): unknown {
  const cands = xaAirH2lMpCands(blocks, 1n, nb, head(sc), tail(sc), null);
  const cset = xaAirH2lMpCset(cands, kindMap, new Map());
  if ((al_len(cset) === 0n)) {
    return kindMap;
  } else {
    const pk = xaAirH2lMpFix(cands, kindMap, cset, new Map(), al_wrap((al_wrap((3n * al_len(cset))) + 3n)));
    return xaAirH2lMpMerge(mapKeys(pk), pk, kindMap);
  }
}

/**
 * Classify an instruction as an inline unboxed-f64 consumer (`'unbox`, `'sqrt`, `'f64-to-str`, `'f64-set`,
 * `'f64-push` (an inline float append) or `'bin`) that can read `f64-unbox-map` directly.
 */
export function xaAirH2lIsF64ConsumerOpP(op: unknown, args: unknown, dsts: unknown, attrs: unknown, valtbl: unknown): unknown {
  if ((al_equal(op, "h.f64.unbox") &&
    (xaListLen(args) === 1n) &&
    pairp(dsts) &&
    (tail(dsts) === null) &&
    al_equal(xaAirVOpType(nth(0n, args), valtbl), "val") &&
    al_equal(xaAirVDstType(head(dsts)), "f64"))) {
    return sym("unbox");
  } else if ((al_equal(op, "call.rt") &&
    pairp(dsts) &&
    (tail(dsts) === null) &&
    al_truthy((() => {
      const d0ty = xaAirVDstType(head(dsts));
      return (al_bool((d0ty === null)) || al_equal(d0ty, "val"));
    })()) &&
    (xaAirVGetAttr(attrs, "cap") === null) &&
    pairp(args) &&
    al_eq(xaAirVOpTag(nth(0n, args)), sym("imm-sym")))) {
    const cname = al_str(xaAirVOpArg1(nth(0n, args)));
    if ((al_equal(cname, "rt_b_f64_sqrt") &&
      (xaListLen(args) === 2n) &&
      al_equal(xaAirVOpType(nth(1n, args), valtbl), "val"))) {
      return sym("sqrt");
    } else if ((al_equal(cname, "rt_b_f64_to_str") &&
      (xaListLen(args) === 2n) &&
      al_equal(xaAirVOpType(nth(1n, args), valtbl), "val"))) {
      return sym("f64-to-str");
    } else if (((al_equal(cname, "rt_fbip_f64_vec_set") || al_equal(cname, "rt_fbip_f32_vec_set")) &&
      (xaListLen(args) === 4n) &&
      (!(nth(0n, head(dsts)) === null)) &&
      al_eq(xaAirVOpTag(nth(1n, args)), sym("var")) &&
      al_equal(xaAirVOpType(nth(1n, args), valtbl), "val") &&
      al_equal(xaAirVOpType(nth(2n, args), valtbl), "val") &&
      al_equal(xaAirVOpType(nth(3n, args), valtbl), "val"))) {
      return sym("f64-set");
    } else if (al_truthy(xaAirH2lWordPushfP(cname, args, valtbl, nth(0n, head(dsts))))) {
      return sym("f64-push");
    } else if ((((!(xaAirH2lF64BinLop(cname) === null)) || (!(xaAirH2lF64CmpPred(cname) === null))) &&
      (xaListLen(args) === 3n) &&
      al_equal(xaAirVOpType(nth(1n, args), valtbl), "val") &&
      al_equal(xaAirVOpType(nth(2n, args), valtbl), "val"))) {
      return sym("bin");
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/**
 * Check whether an instruction produces a boxed `f64` (`h.f64.box`, known-f64 `f64` math/sqrt, `rt_b_f64`, or a
 * typed `f64-vec` element read) eligible for box elision.
 */
export function xaAirH2lIsF64BoxCandP(op: unknown, args: unknown, origArgs: unknown, dsts: unknown, attrs: unknown, valtbl: unknown, blocks: unknown, kmap: unknown): unknown {
  if ((!(pairp(dsts) && (tail(dsts) === null)))) {
    return null;
  } else {
    const d0ty = xaAirVDstType(head(dsts));
    if ((al_equal(op, "h.f64.box") &&
      (xaListLen(args) === 1n) &&
      al_equal(xaAirVOpType(nth(0n, args), valtbl), "f64") &&
      ((d0ty === null) || al_equal(d0ty, "val")) &&
      al_eq(xaAirVOpTag(nth(0n, args)), sym("var")))) {
      return true;
    } else if ((al_equal(op, "call.rt") &&
      ((d0ty === null) || al_equal(d0ty, "val")) &&
      (xaAirVGetAttr(attrs, "cap") === null) &&
      pairp(args) &&
      al_eq(xaAirVOpTag(nth(0n, args)), sym("imm-sym")))) {
      const cname = al_str(xaAirVOpArg1(nth(0n, args)));
      if (((!(xaAirH2lF64BinLop(cname) === null)) &&
        (xaListLen(args) === 3n) &&
        al_equal(xaAirVOpType(nth(1n, args), valtbl), "val") &&
        al_equal(xaAirVOpType(nth(2n, args), valtbl), "val"))) {
        return (
          al_truthy(al_or(
            xaAirH2lOpIsKindP(nth(1n, origArgs), kmap, "f64"),
            () => xaAirH2lOpIsKindP(nth(1n, args), kmap, "f64")
          ))
            ? al_or(
              xaAirH2lOpIsKindP(nth(2n, origArgs), kmap, "f64"),
              () => xaAirH2lOpIsKindP(nth(2n, args), kmap, "f64")
            )
            : null
        );
      } else if ((al_equal(cname, "rt_b_f64_sqrt") &&
        (xaListLen(args) === 2n) &&
        al_equal(xaAirVOpType(nth(1n, args), valtbl), "val"))) {
        return al_or(
          xaAirH2lOpIsKindP(nth(1n, origArgs), kmap, "f64"),
          () => xaAirH2lOpIsKindP(nth(1n, args), kmap, "f64")
        );
      } else if ((al_equal(cname, "rt_b_f64") &&
        (xaListLen(args) === 2n) &&
        al_equal(xaAirVOpType(nth(1n, args), valtbl), "val"))) {
        return true;
      } else if (al_truthy(xaAirH2lTvecFloatP(xaAirH2lTvecRefKind(cname, args, origArgs, dsts, attrs, kmap, valtbl)))) {
        return true;
      } else if (al_truthy(xaAirH2lWordF64P(cname, args, valtbl))) {
        return true;
      } else {
        return null;
      }
    } else {
      return null;
    }
  }
}

/** Boxes of raw f64 parameters may unbox from their dominating parameter in every block. */
// local
function xaAirH2lPboxAdd(op: unknown, dst: unknown, args: unknown, valtbl: unknown, pbox: unknown): unknown {
  if ((al_equal(op, "h.f64.box") &&
    pairp(args) &&
    (tail(args) === null) &&
    al_eq(xaAirVOpTag(head(args)), sym("var")))) {
    const name = xaAirVOpArg1(head(args));
    const ve = xaAirVValEntry(name, valtbl);
    if (((!(ve === null)) &&
      al_equal(al_str(nth(1n, ve)), "f64") &&
      al_equal(al_str(nth(5n, ve)), "param"))) {
      return mapPut(pbox, dst, name);
    } else {
      return pbox;
    }
  } else {
    return pbox;
  }
}

/** Confirm post-propagation box-elision candidates and collect raw parameter boxes from the same shortlist. */
// local
function xaAirH2lF64Sites(sites: unknown, valtbl: unknown, blocks: unknown, subst: unknown, kmap: unknown, defBlk: unknown, cands: unknown, pbox: unknown): unknown {
  if ((sites === null)) {
    return [defBlk, cands, pbox];
  } else {
    const site = head(sites);
    const ins = tail(site);
    const dsts = xaAirInstDsts(ins);
    const dst = head(head(dsts));
    const op = al_str(xaAirInstOp(ins));
    const origArgs = xaAirInstArgs(ins);
    const args = xaAirH2lSubstOps(origArgs, subst);
    const cand = xaAirH2lIsF64BoxCandP(op, args, origArgs, dsts, xaAirInstAttrs(ins), valtbl, blocks, kmap);
    return xaAirH2lF64Sites(tail(sites), valtbl, blocks, subst, kmap, (al_truthy(cand) ? mapPut(defBlk, dst, head(site)) : defBlk), (al_truthy(cand) ? cons(dst, cands) : cands), xaAirH2lPboxAdd(op, dst, origArgs, valtbl, pbox));
  }
}

/**
 * Mark every SSA variable (and its substitution root) referenced in arbitrary operands or terminators as
 * requiring a boxed representation.
 */
export function xaAirH2lMarkVarsStk(stk: unknown, subst: unknown, mustBox: unknown): unknown {
  if ((stk === null)) {
    return mustBox;
  } else {
    const opnd = head(stk);
    const rem = tail(stk);
    if ((!pairp(opnd))) {
      return xaAirH2lMarkVarsStk(rem, subst, mustBox);
    } else {
      const tag = head(opnd);
      if (al_eq(tag, sym("var"))) {
        const vn = nth(1n, opnd);
        const rv = xaAirH2lResolveVar(vn, subst, 0n);
        const mb1 = xaSbPut(vn, true, mustBox);
        return xaAirH2lMarkVarsStk(rem, subst, (al_equal(rv, vn) ? mb1 : xaSbPut(rv, true, mb1)));
      } else if (al_eq(tag, sym("blk-ref"))) {
        return xaAirH2lMarkVarsStk(xaAppendFast(nth(2n, opnd), rem), subst, mustBox);
      } else if (al_eq(tag, sym("sw-arm"))) {
        return xaAirH2lMarkVarsStk(cons(nth(2n, opnd), rem), subst, mustBox);
      } else {
        return xaAirH2lMarkVarsStk(rem, subst, mustBox);
      }
    }
  }
}

/**
 * Mark an f64 consumer operand as `must-box` if it crosses a basic-block boundary, differs from its
 * substitution alias, or pairs with a non-f64 sibling.
 */
export function xaAirH2lMarkF64Arg(opnd: unknown, origOpnd: unknown, b: unknown, otherOp: unknown, otherOrigOp: unknown, isBin: unknown, defBlk: unknown, kmap: unknown, pbox: unknown, mustBox: unknown): unknown {
  const mb0 = (
    (al_eq(xaAirVOpTag(origOpnd), sym("var")) &&
      ((!(al_eq(xaAirVOpTag(opnd), sym("var")))) ||
        (!(al_equal(xaAirVOpArg1(origOpnd), xaAirVOpArg1(opnd))))))
      ? xaSbPut(xaAirVOpArg1(origOpnd), true, mustBox)
      : mustBox
  );
  if ((!(al_eq(xaAirVOpTag(opnd), sym("var"))))) {
    return mb0;
  } else {
    const vn = xaAirVOpArg1(opnd);
    const db = xaSbGetVal(vn, defBlk);
    if ((((db === null) || (db > b)) && (!(al_truthy(xaSbHasP(vn, pbox)))))) {
      return xaSbPut(vn, true, mb0);
    } else if ((al_truthy(isBin) &&
      (!(al_truthy(xaAirH2lOpIsKindP(otherOrigOp, kmap, "f64")) ||
        al_truthy(xaAirH2lOpIsKindP(otherOp, kmap, "f64")))))) {
      return xaSbPut(vn, true, mb0);
    } else {
      return mb0;
    }
  }
}

/**
 * Scan a block's instructions to mark every SSA value that escapes an intra-block unboxed f64 consumer
 * as `must-box`.
 */
export function xaAirH2lScanF64UsesInsts(insts: unknown, i: unknown, n: unknown, b: unknown, valtbl: unknown, subst: unknown, defBlk: unknown, kmap: unknown, pbox: unknown, mustBox: unknown): unknown {
  if ((i >= n)) {
    return mustBox;
  } else {
    const ins = al_vec_ref(insts, i);
    const op = al_str(xaAirInstOp(ins));
    const dsts = xaAirInstDsts(ins);
    const origArgs = xaAirInstArgs(ins);
    const args = xaAirH2lSubstOps(origArgs, subst);
    const ckind = xaAirH2lIsF64ConsumerOpP(op, args, dsts, xaAirInstAttrs(ins), valtbl);
    const nmb = (al_eq(ckind, sym("unbox")) ? xaAirH2lMarkF64Arg(nth(0n, args), nth(0n, origArgs), b, null, null, null, defBlk, kmap, pbox, mustBox) : (al_eq(ckind, sym("sqrt")) ? xaAirH2lMarkF64Arg(nth(1n, args), nth(1n, origArgs), b, null, null, null, defBlk, kmap, pbox, mustBox) : (al_eq(ckind, sym("f64-to-str")) ? xaAirH2lMarkF64Arg(nth(1n, args), nth(1n, origArgs), b, null, null, null, defBlk, kmap, pbox, mustBox) : (al_eq(ckind, sym("f64-set")) ? (() => {
      const mb1 = xaAirH2lMarkVarsStk([nth(1n, origArgs), nth(2n, origArgs)], subst, mustBox);
      return xaAirH2lMarkF64Arg(nth(3n, args), nth(3n, origArgs), b, null, null, null, defBlk, kmap, pbox, mb1);
    })() : (al_eq(ckind, sym("f64-push")) ? (() => {
      const mb1 = xaAirH2lMarkVarsStk([nth(1n, origArgs)], subst, mustBox);
      return xaAirH2lMarkF64Arg(nth(2n, args), nth(2n, origArgs), b, null, null, null, defBlk, kmap, pbox, mb1);
    })() : (al_eq(ckind, sym("bin")) ? (() => {
      const mb1 = xaAirH2lMarkF64Arg(nth(1n, args), nth(1n, origArgs), b, nth(2n, args), nth(2n, origArgs), true, defBlk, kmap, pbox, mustBox);
      return xaAirH2lMarkF64Arg(nth(2n, args), nth(2n, origArgs), b, nth(1n, args), nth(1n, origArgs), true, defBlk, kmap, pbox, mb1);
    })() : xaAirH2lMarkVarsStk(origArgs, subst, mustBox)))))));
    return xaAirH2lScanF64UsesInsts(insts, al_wrap((i + 1n)), n, b, valtbl, subst, defBlk, kmap, pbox, nmb);
  }
}

/**
 * Mark the edge arguments of one `blk-ref` as `must-box`, except an argument defined in this block `b` that flows into
 * an unboxed f64 parameter (`conv`): its raw value is still in the block's `f64-unbox-map` at the terminator.
 */
export function xaAirH2lFpMarkEdgeArgs(args: unknown, qs: unknown, b: unknown, subst: unknown, defBlk: unknown, conv: unknown, mustBox: unknown): unknown {
  if ((args === null)) {
    return mustBox;
  } else {
    const a = head(args);
    const q = (pairp(qs) ? head(qs) : null);
    const rv = (al_eq(xaAirVOpTag(a), sym("var")) ? xaAirH2lResolveVar(xaAirVOpArg1(a), subst, 0n) : null);
    const db = ((rv === null) ? null : xaSbGetVal(rv, defBlk));
    const keep = (
      (!(rv === null))
        ? (
          pairp(q)
            ? (
              al_truthy(xaSbHasP(nth(0n, q), conv))
                ? (al_bool((!(db === null))) && al_bool((db <= b)))
                : null
            )
            : null
        )
        : null
    );
    return xaAirH2lFpMarkEdgeArgs(tail(args), (pairp(qs) ? tail(qs) : null), b, subst, defBlk, conv, (al_truthy(keep) ? mustBox : xaAirH2lMarkVarsStk([a], subst, mustBox)));
  }
}

/** Mark terminator operands as `must-box` (see `xa-air-h2l-fp-mark-edge-args` for edges into unboxed f64 params). */
export function xaAirH2lFpMarkTerm(ops: unknown, b: unknown, subst: unknown, defBlk: unknown, conv: unknown, bpm: unknown, mustBox: unknown): unknown {
  if ((ops === null)) {
    return mustBox;
  } else {
    const o = head(ops);
    if ((pairp(o) && al_eq(head(o), sym("blk-ref")))) {
      return xaAirH2lFpMarkTerm(tail(ops), b, subst, defBlk, conv, bpm, xaAirH2lFpMarkEdgeArgs(nth(2n, o), xaSbGetVal(nth(1n, o), bpm), b, subst, defBlk, conv, mustBox));
    } else if ((pairp(o) && al_eq(head(o), sym("sw-arm")))) {
      return xaAirH2lFpMarkTerm(cons(nth(2n, o), tail(ops)), b, subst, defBlk, conv, bpm, mustBox);
    } else {
      return xaAirH2lFpMarkTerm(tail(ops), b, subst, defBlk, conv, bpm, xaAirH2lMarkVarsStk([o], subst, mustBox));
    }
  }
}

/**
 * Scan all instructions and terminators of a function to compute the complete `must-box` set for f64
 * box-elision analysis.
 */
export function xaAirH2lScanF64UsesBlks(blocks: unknown, b: unknown, nb: unknown, valtbl: unknown, subst: unknown, defBlk: unknown, kmap: unknown, conv: unknown, bpm: unknown, pbox: unknown, mustBox: unknown): unknown {
  if ((b >= nb)) {
    return mustBox;
  } else {
    const blk = al_vec_ref(blocks, b);
    const insts = xaAirBlkInsts(blk);
    const mb1 = xaAirH2lScanF64UsesInsts(insts, 0n, al_len(insts), b, valtbl, subst, defBlk, kmap, pbox, mustBox);
    const term = xaAirBlkTerm(blk);
    const mb2 = ((term === null) ? mb1 : ((al_len(conv) === 0n) ? xaAirH2lMarkVarsStk(xaAirTermArgs(term), subst, mb1) : xaAirH2lFpMarkTerm(xaAirTermArgs(term), b, subst, defBlk, conv, bpm, mb1)));
    return xaAirH2lScanF64UsesBlks(blocks, al_wrap((b + 1n)), nb, valtbl, subst, defBlk, kmap, conv, bpm, pbox, mb2);
  }
}

/** Subtract `must-box` variables from box-elision candidates to form the final `elide-box-set`. */
export function xaAirH2lBuildElideSet(cands: XaAirLStrList, mustBox: XaAirLStrSet, acc: XaAirLStrSet): XaAirLStrSet {
  if ((cands === null)) {
    return acc;
  } else {
    const v = head(cands);
    return xaAirH2lBuildElideSet(tail(cands), mustBox, (mustBox.has(v) ? acc : mapPut(acc, v, true)));
  }
}

/** For converted loop edges, preserve the same-block test even when substitution roots are not box candidates. */
// local
function xaAirH2lSingleDefBlocks(blocks: unknown, b: unknown, nb: unknown, insts: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((i < n)) {
    const ds = xaAirInstDsts(al_vec_ref(insts, i));
    return xaAirH2lSingleDefBlocks(blocks, b, nb, insts, al_wrap((i + 1n)), n, ((pairp(ds) && (tail(ds) === null)) ? mapPut(acc, head(head(ds)), al_wrap((b - 1n))) : acc));
  } else if ((b >= nb)) {
    return acc;
  } else {
    const v = xaAirBlkInsts(al_vec_ref(blocks, b));
    return xaAirH2lSingleDefBlocks(blocks, al_wrap((b + 1n)), nb, v, 0n, al_len(v), acc);
  }
}

/** Compute the subset of box candidates whose uses can consume their unboxed representations. */
// local
function xaAirH2lF64ElideSet(blocks: unknown, nb: unknown, valtbl: unknown, subst: unknown, kmap: unknown, conv: unknown, bpm: unknown, info: unknown): unknown {
  const cands = nth(1n, info);
  if ((cands === null)) {
    return new Map();
  } else {
    const defs = (
      (al_len(conv) === 0n)
        ? head(info)
        : xaAirH2lSingleDefBlocks(blocks, 0n, nb, null, 0n, 0n, new Map())
    );
    const mb = xaAirH2lScanF64UsesBlks(blocks, 0n, nb, valtbl, subst, defs, kmap, conv, bpm, nth(2n, info), new Map());
    return xaAirH2lBuildElideSet(cands, mb, new Map());
  }
}

/** Drop candidates used by an instruction or terminator of another block. */
export function xaAirH2lLocalfPrune(blocks: unknown, b: unknown, nb: unknown, cands: unknown): unknown {
  if ((b >= nb)) {
    return cands;
  } else {
    const blk = al_vec_ref(blocks, b);
    const term = xaAirBlkTerm(blk);
    const c1 = xaAirH2lLocalfPruneInsts(xaAirBlkInsts(blk), 0n, b, cands);
    return xaAirH2lLocalfPrune(blocks, al_wrap((b + 1n)), nb, ((term === null) ? c1 : xaAirH2lLocalfPruneOps(xaAirTermArgs(term), b, c1)));
  }
}

/** Prune over one block's instruction operands. */
export function xaAirH2lLocalfPruneInsts(insts: unknown, i: unknown, b: unknown, cands: unknown): unknown {
  if ((i >= al_len(insts))) {
    return cands;
  } else {
    return xaAirH2lLocalfPruneInsts(insts, al_wrap((i + 1n)), b, xaAirH2lLocalfPruneOps(xaAirInstArgs(al_vec_ref(insts, i)), b, cands));
  }
}

/** Prune over an operand list (nested `blk-ref`/`sw-arm` arguments included). */
export function xaAirH2lLocalfPruneOps(ops: unknown, b: unknown, cands: unknown): unknown {
  if ((ops === null)) {
    return cands;
  } else {
    const o = head(ops);
    if ((!pairp(o))) {
      return xaAirH2lLocalfPruneOps(tail(ops), b, cands);
    } else if (al_eq(head(o), sym("var"))) {
      const db = xaSbGetVal(nth(1n, o), cands);
      return xaAirH2lLocalfPruneOps(tail(ops), b, (((db === null) || (db === b)) ? cands : mapDel(cands, nth(1n, o))));
    } else if (al_eq(head(o), sym("blk-ref"))) {
      return xaAirH2lLocalfPruneOps(xaAppendFast(nth(2n, o), tail(ops)), b, cands);
    } else if (al_eq(head(o), sym("sw-arm"))) {
      return xaAirH2lLocalfPruneOps(cons(nth(2n, o), tail(ops)), b, cands);
    } else {
      return xaAirH2lLocalfPruneOps(tail(ops), b, cands);
    }
  }
}

/** Union of two `name -> raw` maps (entries of `b` win). */
export function xaAirH2lMergeMaps(ks: unknown, b: unknown, a: unknown): unknown {
  if ((ks === null)) {
    return a;
  } else {
    return xaAirH2lMergeMaps(tail(ks), b, xaSbPut(head(ks), xaSbGetVal(head(ks), b), a));
  }
}

/** Map block names to their AIR-H parameter lists (edge positions -> target parameters). */
export function xaAirH2lFpBparams(blocks: unknown, b: unknown, nb: unknown, acc: unknown): unknown {
  if ((b >= nb)) {
    return acc;
  } else {
    const blk = al_vec_ref(blocks, b);
    return xaAirH2lFpBparams(blocks, al_wrap((b + 1n)), nb, xaSbPut(xaAirBlkName(blk), xaAirBlkParams(blk), acc));
  }
}

/** True when an operand list holds only SSA variables. */
export function xaAirH2lFpAllVarsP(ops: unknown): unknown {
  if ((ops === null)) {
    return true;
  } else if (al_eq(xaAirVOpTag(head(ops)), sym("var"))) {
    return xaAirH2lFpAllVarsP(tail(ops));
  } else {
    return null;
  }
}

/** Unbox only arguments of unconditional jumps; a load on a conditional edge could execute on its untaken path. */
// local
function xaAirH2lFpEdgesOkP(edges: unknown, nps: unknown, blocks: unknown): unknown {
  if ((edges === null)) {
    return true;
  } else {
    const edge = head(edges);
    const args = tail(edge);
    const term = xaAirBlkTerm(al_vec_ref(blocks, head(edge)));
    return (
      al_equal(al_str(xaAirTermOp(term)), "jump")
        ? (
          (xaListLen(args) === nps)
            ? (al_truthy(xaAirH2lFpAllVarsP(args)) ? xaAirH2lFpEdgesOkP(tail(edges), nps, blocks) : null)
            : null
        )
        : null
    );
  }
}

/** Add a block's `val` parameters whose kind is `f64` to the candidate set. */
export function xaAirH2lFpCandParams(ps: unknown, kmap: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return acc;
  } else {
    const p = head(ps);
    return xaAirH2lFpCandParams(tail(ps), kmap, (
      (al_equal(al_str(nth(1n, p)), "val") && al_equal(xaSbGetVal(nth(0n, p), kmap), "f64"))
        ? xaSbPut(nth(0n, p), true, acc)
        : acc
    ));
  }
}

/**
 * Candidate parameters of non-entry, non-handler `loop-header` blocks that no instruction operand names, that only
 * unconditional `jump`s enter, and whose incoming edges all pass one variable per parameter.
 */
// local
function xaAirH2lFpCands(blocks: unknown, b: unknown, nb: unknown, emap: unknown, irefs: unknown, kmap: unknown, acc: unknown): unknown {
  if ((b >= nb)) {
    return acc;
  } else {
    const blk = al_vec_ref(blocks, b);
    const bname = xaAirBlkName(blk);
    const ps = xaAirBlkParams(blk);
    const attrs = xaAirBlkAttrs(blk);
    const edges = xaSbGetVal(bname, emap);
    const ok = (
      pairp(ps)
        ? (
          pairp(edges)
            ? (
              al_truthy(xaAirVHasAttrP(attrs, "loop-header"))
                ? (
                  (!(al_truthy(xaAirVHasAttrP(attrs, "handler"))))
                    ? ((xaSbGetVal(bname, irefs) === null) ? xaAirH2lFpEdgesOkP(edges, xaListLen(ps), blocks) : null)
                    : null
                )
                : null
            )
            : null
        )
        : null
    );
    return xaAirH2lFpCands(blocks, al_wrap((b + 1n)), nb, emap, irefs, kmap, (al_truthy(ok) ? xaAirH2lFpCandParams(ps, kmap, acc) : acc));
  }
}

/** Mark every candidate variable occurring anywhere in an operand stack (nested `blk-ref`/`sw-arm` included) as bad. */
export function xaAirH2lFpBadOps(stk: unknown, cands: unknown, bad: unknown): unknown {
  if ((stk === null)) {
    return bad;
  } else {
    const o = head(stk);
    const rem = tail(stk);
    if ((!pairp(o))) {
      return xaAirH2lFpBadOps(rem, cands, bad);
    } else if (al_eq(head(o), sym("var"))) {
      return xaAirH2lFpBadOps(rem, cands, (al_truthy(xaSbHasP(nth(1n, o), cands)) ? xaSbPut(nth(1n, o), true, bad) : bad));
    } else if (al_eq(head(o), sym("blk-ref"))) {
      return xaAirH2lFpBadOps(xaAppendFast(nth(2n, o), rem), cands, bad);
    } else if (al_eq(head(o), sym("sw-arm"))) {
      return xaAirH2lFpBadOps(cons(nth(2n, o), rem), cands, bad);
    } else {
      return xaAirH2lFpBadOps(rem, cands, bad);
    }
  }
}

/**
 * A candidate operand of a binary f64 op stays raw only when the other operand is known f64 (else the op's cold
 * runtime fallback would need the box).
 */
export function xaAirH2lFpBinOpnd(opnd: unknown, other: unknown, otherOrig: unknown, cands: unknown, kmap: unknown, bad: unknown): unknown {
  if ((al_eq(xaAirVOpTag(opnd), sym("var")) &&
    al_truthy(xaSbHasP(xaAirVOpArg1(opnd), cands)) &&
    (!(al_truthy(xaAirH2lOpIsKindP(other, kmap, "f64")) ||
      al_truthy(xaAirH2lOpIsKindP(otherOrig, kmap, "f64")))))) {
    return xaSbPut(xaAirVOpArg1(opnd), true, bad);
  } else {
    return bad;
  }
}

/** Scan one block's instructions: candidates are fine as inline f64 consumer operands, bad anywhere else. */
export function xaAirH2lFpScanInsts(insts: unknown, i: unknown, n: unknown, subst: unknown, valtbl: unknown, cands: unknown, kmap: unknown, bad: unknown): unknown {
  if ((i >= n)) {
    return bad;
  } else {
    const ins = al_vec_ref(insts, i);
    const op = al_str(xaAirInstOp(ins));
    const origArgs = xaAirInstArgs(ins);
    const args = xaAirH2lSubstOps(origArgs, subst);
    const ck = (
      al_equal(op, "h.refine")
        ? sym("skip")
        : xaAirH2lIsF64ConsumerOpP(op, args, xaAirInstDsts(ins), xaAirInstAttrs(ins), valtbl)
    );
    const nbad = ((al_eq(ck, sym("skip")) ||
      al_eq(ck, sym("unbox")) ||
      al_eq(ck, sym("sqrt")) ||
      al_eq(ck, sym("f64-to-str"))) ? bad : (al_eq(ck, sym("bin")) ? xaAirH2lFpBinOpnd(nth(2n, args), nth(1n, args), nth(1n, origArgs), cands, kmap, xaAirH2lFpBinOpnd(nth(1n, args), nth(2n, args), nth(2n, origArgs), cands, kmap, bad)) : xaAirH2lFpBadOps(args, cands, bad)));
    return xaAirH2lFpScanInsts(insts, al_wrap((i + 1n)), n, subst, valtbl, cands, kmap, nbad);
  }
}

/**
 * Record the edge uses of one `blk-ref`: a candidate passed to a candidate parameter depends on it, to anything
 * else it is bad. Returns `(bad . deps)`.
 */
export function xaAirH2lFpEdgeUses(args: unknown, qs: unknown, cands: unknown, bad: unknown, deps: unknown): unknown {
  if ((args === null)) {
    return cons(bad, deps);
  } else {
    const a = head(args);
    const q = (pairp(qs) ? head(qs) : null);
    const v = (al_eq(xaAirVOpTag(a), sym("var")) ? xaAirVOpArg1(a) : null);
    if (((v === null) || (!(al_truthy(xaSbHasP(v, cands)))))) {
      return xaAirH2lFpEdgeUses(tail(args), (pairp(qs) ? tail(qs) : null), cands, bad, deps);
    } else if ((pairp(q) && al_truthy(xaSbHasP(nth(0n, q), cands)))) {
      return xaAirH2lFpEdgeUses(tail(args), tail(qs), cands, bad, xaSbPut(v, cons(nth(0n, q), xaSbGetVal(v, deps)), deps));
    } else {
      return xaAirH2lFpEdgeUses(tail(args), (pairp(qs) ? tail(qs) : null), cands, xaSbPut(v, true, bad), deps);
    }
  }
}

/**
 * Scan terminator operands: edges via `xa-air-h2l-fp-edge-uses`, a lone candidate under `ret` is fine, anything else
 * bad. Returns `(bad . deps)`.
 */
export function xaAirH2lFpScanTerm(ops: unknown, cands: unknown, bpm: unknown, bad: unknown, deps: unknown): unknown {
  if ((ops === null)) {
    return cons(bad, deps);
  } else {
    const o = head(ops);
    if ((pairp(o) && al_eq(head(o), sym("blk-ref")))) {
      const r = xaAirH2lFpEdgeUses(nth(2n, o), xaSbGetVal(nth(1n, o), bpm), cands, bad, deps);
      return xaAirH2lFpScanTerm(tail(ops), cands, bpm, head(r), tail(r));
    } else if ((pairp(o) && al_eq(head(o), sym("sw-arm")))) {
      return xaAirH2lFpScanTerm(cons(nth(2n, o), tail(ops)), cands, bpm, bad, deps);
    } else {
      return xaAirH2lFpScanTerm(tail(ops), cands, bpm, xaAirH2lFpBadOps([o], cands, bad), deps);
    }
  }
}

/**
 * Scan every block for candidate uses, returning `((bad . deps) . rets)` where `rets` holds the candidates a
 * single-value `ret` returns.
 */
export function xaAirH2lFpScanBlks(blocks: unknown, b: unknown, nb: unknown, subst: unknown, valtbl: unknown, cands: unknown, kmap: unknown, bpm: unknown, bad: unknown, deps: unknown, rets: unknown): unknown {
  if ((b >= nb)) {
    return cons(cons(bad, deps), rets);
  } else {
    const blk = al_vec_ref(blocks, b);
    const insts = xaAirBlkInsts(blk);
    const bad1 = xaAirH2lFpScanInsts(insts, 0n, al_len(insts), subst, valtbl, cands, kmap, bad);
    const term = xaAirBlkTerm(blk);
    const targs = ((term === null) ? null : xaAirH2lSubstOps(xaAirTermArgs(term), subst));
    const top = ((term === null) ? "" : al_str(xaAirTermOp(term)));
    const ret1 = (
      al_equal(top, "ret") &&
      (
        pairp(targs) &&
        (al_bool((tail(targs) === null)) && al_eq(xaAirVOpTag(head(targs)), sym("var")))
      )
    );
    const r = ((term === null) ? cons(bad1, deps) : (al_truthy(ret1) ? cons(bad1, deps) : ((al_equal(top, "jump") || al_equal(top, "br") || al_equal(top, "switch")) ? xaAirH2lFpScanTerm(targs, cands, bpm, bad1, deps) : cons(xaAirH2lFpBadOps(targs, cands, bad1), deps))));
    return xaAirH2lFpScanBlks(blocks, al_wrap((b + 1n)), nb, subst, valtbl, cands, kmap, bpm, head(r), tail(r), (al_truthy(ret1) ? xaSbPut(xaAirVOpArg1(head(targs)), true, rets) : rets));
  }
}

/** Candidates that are neither bad nor (transitively) passed to a dropped candidate parameter. */
export function xaAirH2lFpKeep(names: unknown, bad: unknown, deps: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return acc;
  } else {
    return xaAirH2lFpKeep(tail(names), bad, deps, (al_truthy(xaSbHasP(head(names), bad)) ? acc : xaSbPut(head(names), true, acc)));
  }
}

/** Drop every kept candidate with a dependency outside the kept set; returns `(set . changed)`. */
export function xaAirH2lFpPrune(names: unknown, deps: unknown, keep: unknown, changed: unknown): unknown {
  if ((names === null)) {
    return cons(keep, changed);
  } else {
    const v = head(names);
    const ds = xaSbGetVal(v, deps);
    const ok = xaAirH2lFpAllInP(ds, keep);
    if ((al_truthy(ok) || (!(al_truthy(xaSbHasP(v, keep)))))) {
      return xaAirH2lFpPrune(tail(names), deps, keep, changed);
    } else {
      return xaAirH2lFpPrune(tail(names), deps, mapDel(keep, v), true);
    }
  }
}

/** True when every name of a list is in set `m`. */
export function xaAirH2lFpAllInP(xs: unknown, m: unknown): unknown {
  if ((xs === null)) {
    return true;
  } else if (al_truthy(xaSbHasP(head(xs), m))) {
    return xaAirH2lFpAllInP(tail(xs), m);
  } else {
    return null;
  }
}

/** Iterate `xa-air-h2l-fp-prune` to its fixpoint (each pass removes at least one name, so it terminates). */
export function xaAirH2lFpPruneFix(deps: unknown, keep: unknown): unknown {
  const r = xaAirH2lFpPrune(mapKeys(keep), deps, keep, null);
  if (al_truthy(tail(r))) {
    return xaAirH2lFpPruneFix(deps, head(r));
  } else {
    return head(r);
  }
}

/** Selected parameters that need a memo: those returned by a `ret`, and (transitively) those passed to one that does. */
export function xaAirH2lFpMemoFix(names: unknown, deps: unknown, keep: unknown, memo: unknown): unknown {
  const r = xaAirH2lFpMemoPass(names, deps, keep, memo, null);
  if (al_truthy(tail(r))) {
    return xaAirH2lFpMemoFix(names, deps, keep, head(r));
  } else {
    return head(r);
  }
}

/** One propagation pass of `xa-air-h2l-fp-memo-fix`; returns `(memo . changed)`. */
export function xaAirH2lFpMemoPass(names: unknown, deps: unknown, keep: unknown, memo: unknown, changed: unknown): unknown {
  if ((names === null)) {
    return cons(memo, changed);
  } else {
    const v = head(names);
    if ((al_truthy(xaSbHasP(v, memo)) ||
      (!(al_truthy(xaSbHasP(v, keep)))) ||
      (!(al_truthy(xaAirH2lFpAnyInP(xaSbGetVal(v, deps), memo)))))) {
      return xaAirH2lFpMemoPass(tail(names), deps, keep, memo, changed);
    } else {
      return xaAirH2lFpMemoPass(tail(names), deps, keep, xaSbPut(v, true, memo), true);
    }
  }
}

/** True when some name of a list is in set `m`. */
export function xaAirH2lFpAnyInP(xs: unknown, m: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else if (al_truthy(xaSbHasP(head(xs), m))) {
    return true;
  } else {
    return xaAirH2lFpAnyInP(tail(xs), m);
  }
}

/** Kept members of a candidate set. */
export function xaAirH2lFpOnlyKept(names: unknown, keep: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return acc;
  } else {
    return xaAirH2lFpOnlyKept(tail(names), keep, (al_truthy(xaSbHasP(head(names), keep)) ? xaSbPut(head(names), true, acc) : acc));
  }
}

/**
 * The loop-carried f64 parameters to unbox and the subset needing a memo. Build the block-parameter index only
 * when at least one candidate needs edge-use analysis.
 */
// local
function xaAirH2lFpSelect(blocks: unknown, nb: unknown, escan: unknown, kmap: unknown, subst: unknown, valtbl: unknown): unknown {
  const cands = xaAirH2lFpCands(blocks, 1n, nb, head(escan), tail(escan), kmap, new Map());
  if ((al_len(cands) === 0n)) {
    return [cands, new Map(), null];
  } else {
    const bpm = xaAirH2lFpBparams(blocks, 0n, nb, new Map());
    const r = xaAirH2lFpScanBlks(blocks, 0n, nb, subst, valtbl, cands, kmap, bpm, new Map(), new Map(), new Map());
    const deps = tail(head(r));
    const keep = xaAirH2lFpPruneFix(deps, xaAirH2lFpKeep(mapKeys(cands), head(head(r)), deps, new Map()));
    const names = mapKeys(keep);
    return [
      keep,
      xaAirH2lFpMemoFix(names, deps, keep, xaAirH2lFpOnlyKept(mapKeys(tail(r)), keep, new Map())),
      bpm
    ];
  }
}

/**
 * Assign fresh raw `f64` names (and memo `val` names where `memo` asks) to each selected parameter: returns
 * `((conv . seed) . st)` with `conv`: name -> (raw . memo-or-nil) and `seed`: name -> raw (the `f64-unbox-map` every
 * block starts with).
 */
export function xaAirH2lFpNames(names: unknown, memo: unknown, conv: unknown, seed: unknown, st: unknown): unknown {
  if ((names === null)) {
    return cons(cons(conv, seed), st);
  } else {
    const rr = xaAirH2lFreshVal(st);
    const mr = (al_truthy(xaSbHasP(head(names), memo)) ? xaAirH2lFreshVal(tail(rr)) : cons(null, tail(rr)));
    return xaAirH2lFpNames(tail(names), memo, xaSbPut(head(names), cons(head(rr), head(mr)), conv), xaSbPut(head(names), head(rr), seed), tail(mr));
  }
}

/**
 * Rewrite a block's parameters: each selected one becomes its raw `f64` parameter, and the memo `val` parameters are
 * appended in order.
 */
export function xaAirH2lFpBlockParams(ps: unknown, conv: unknown, pacc: unknown, macc: unknown): unknown {
  if ((ps === null)) {
    return xaAppendFast(reverse(pacc), reverse(macc));
  } else {
    const p = head(ps);
    const c = xaSbGetVal(nth(0n, p), conv);
    if ((c === null)) {
      return xaAirH2lFpBlockParams(tail(ps), conv, cons(p, pacc), macc);
    } else {
      return xaAirH2lFpBlockParams(tail(ps), conv, cons([head(c), "f64", null], pacc), ((tail(c) === null) ? macc : cons([tail(c), "val", null], macc)));
    }
  }
}

/**
 * Raw f64 operand and (when `want-memo`) memo operand for edge argument `a` into a selected parameter: a selected
 * parameter forwards its own pair; a value with a live unboxed register passes it (memo `nil` when its box was elided,
 * else the box); any other (known f64) value is loaded. Returns `((raw . memo) . st)`.
 */
export function xaAirH2lFpEdgeArg(a: unknown, conv: unknown, wantMemo: unknown, st: unknown): unknown {
  const v = xaAirVOpArg1(a);
  const c = xaSbGetVal(v, conv);
  const uv = xaSbGetVal(v, xaAirH2lStF64map(st));
  if ((!(c === null))) {
    return cons(cons([sym("var"), head(c)], (al_truthy(wantMemo) ? [sym("var"), tail(c)] : null)), st);
  } else if (((!(uv === null)) && al_truthy(xaSbHasP(v, xaAirH2lStElidebox(st))))) {
    if (al_truthy(wantMemo)) {
      const nr = xaAirH2lEmitFresh("val", "h.const", [[sym("imm-nil")]], st);
      return cons(cons([sym("var"), uv], [sym("var"), head(nr)]), tail(nr));
    } else {
      return cons(cons([sym("var"), uv], null), st);
    }
  } else if ((!(uv === null))) {
    return cons(cons([sym("var"), uv], a), st);
  } else {
    const lr = xaAirH2lEmitFresh("f64", "l.load", [[sym("imm-type"), "f64"], a, [sym("imm-i"), 3n]], st);
    return cons(cons([sym("var"), head(lr)], a), tail(lr));
  }
}

/**
 * Rewrite the arguments of one edge into a block with selected parameters (memo arguments appended in order).
 * Returns `(args . st)`.
 */
export function xaAirH2lFpEdgeArgs(args: unknown, qs: unknown, conv: unknown, racc: unknown, macc: unknown, st: unknown): unknown {
  if ((args === null)) {
    return cons(xaAppendFast(reverse(racc), reverse(macc)), st);
  } else {
    const a = head(args);
    const q = (pairp(qs) ? head(qs) : null);
    if ((pairp(q) && al_truthy(xaSbHasP(nth(0n, q), conv)))) {
      const wm = al_bool((!(tail(xaSbGetVal(nth(0n, q), conv)) === null)));
      const r = xaAirH2lFpEdgeArg(a, conv, wm, st);
      return xaAirH2lFpEdgeArgs(tail(args), tail(qs), conv, cons(head(head(r)), racc), (al_truthy(wm) ? cons(tail(head(r)), macc) : macc), tail(r));
    } else {
      return xaAirH2lFpEdgeArgs(tail(args), (pairp(qs) ? tail(qs) : null), conv, cons(a, racc), macc, st);
    }
  }
}

/** Rewrite the `blk-ref`/`sw-arm` operands of a terminator for targets with selected parameters. Returns `(ops . st)`. */
export function xaAirH2lFpTermOps(ops: unknown, conv: unknown, bpm: unknown, acc: unknown, st: unknown): unknown {
  if ((ops === null)) {
    return cons(reverse(acc), st);
  } else {
    const o = head(ops);
    if ((pairp(o) && al_eq(head(o), sym("blk-ref")))) {
      const r = xaAirH2lFpEdgeArgs(nth(2n, o), xaSbGetVal(nth(1n, o), bpm), conv, null, null, st);
      return xaAirH2lFpTermOps(tail(ops), conv, bpm, cons([sym("blk-ref"), nth(1n, o), head(r)], acc), tail(r));
    } else if ((pairp(o) &&
      al_eq(head(o), sym("sw-arm")) &&
      pairp(nth(2n, o)) &&
      al_eq(head(nth(2n, o)), sym("blk-ref")))) {
      const b = nth(2n, o);
      const r = xaAirH2lFpEdgeArgs(nth(2n, b), xaSbGetVal(nth(1n, b), bpm), conv, null, null, st);
      return xaAirH2lFpTermOps(tail(ops), conv, bpm, cons([sym("sw-arm"), nth(1n, o), [sym("blk-ref"), nth(1n, b), head(r)]], acc), tail(r));
    } else {
      return xaAirH2lFpTermOps(tail(ops), conv, bpm, cons(o, acc), st);
    }
  }
}

/**
 * Close the current block with a (substituted) terminator, unboxing edges into selected parameters; a `ret` of a
 * selected parameter returns its memo box when present and boxes the raw value otherwise.
 */
export function xaAirH2lFpClose(term: unknown, conv: unknown, bpm: unknown, st: unknown): unknown {
  const top = al_str(xaAirTermOp(term));
  const targs = xaAirTermArgs(term);
  const src = xaAirTermSrc(term);
  const tattrs = xaAirTermAttrs(term);
  const c = (
    (al_equal(top, "ret") &&
      pairp(targs) &&
      (tail(targs) === null) &&
      al_eq(xaAirVOpTag(head(targs)), sym("var")))
      ? xaSbGetVal(xaAirVOpArg1(head(targs)), conv)
      : null
  );
  if ((!(c === null))) {
    const wr = xaAirH2lEmitFresh("i64", "l.val.bits", [[sym("var"), tail(c)]], st);
    const cr = xaAirH2lEmitFresh("b1", "l.eq", [[sym("var"), head(wr)], [sym("imm-i"), 7n]], tail(wr));
    const brb = xaAirH2lFreshBlk(tail(cr));
    const brr = xaAirH2lFreshBlk(tail(brb));
    const st1 = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(cr), head(brb), null, head(brr), null, src), tail(brr));
    const st2 = xaAirH2lCloseBlk(
      xaAirMkTerm("ret", [[sym("var"), tail(c)]], src, tattrs),
      xaAirH2lOpenBlk(head(brr), null, null, st1)
    );
    const bxr = xaAirH2lBoxF64To(head(c), null, null, null, xaAirH2lOpenBlk(head(brb), null, null, st2));
    return xaAirH2lCloseBlk(xaAirMkTerm("ret", [[sym("var"), head(bxr)]], src, tattrs), tail(bxr));
  } else if ((al_equal(top, "jump") || al_equal(top, "br") || al_equal(top, "switch"))) {
    const r = xaAirH2lFpTermOps(targs, conv, bpm, null, st);
    return xaAirH2lCloseBlk(xaAirMkTerm(xaAirTermOp(term), head(r), src, tattrs), tail(r));
  } else {
    return xaAirH2lCloseBlk(term, st);
  }
}

/** Lower all AIR-H instructions in a block's instruction vector sequentially into AIR-L. */
export function xaAirH2lInstsLoop(insts: unknown, i: unknown, n: unknown, valtbl: unknown, blocks: unknown, st: unknown): unknown {
  if ((i >= n)) {
    return st;
  } else {
    return xaAirH2lInstsLoop(insts, al_wrap((i + 1n)), n, valtbl, blocks, xaAirH2lInst(al_vec_ref(insts, i), valtbl, blocks, st));
  }
}

/**
 * Lower every basic block of a function from AIR-H to AIR-L, resetting `f64-unbox-map` per block (to the raw
 * registers of unboxed f64 parameters, `fp` = `(conv seed bpm)` or nil) and substituting terminator operands.
 */
export function xaAirH2lBlksLoop(blocks: unknown, b: unknown, nb: unknown, valtbl: unknown, fp: unknown, seed: unknown, st: unknown): unknown {
  if ((b >= nb)) {
    return st;
  } else {
    const blk = al_vec_ref(blocks, b);
    const bname = xaAirBlkName(blk);
    const bparams0 = xaAirBlkParams(blk);
    const bparams = ((fp === null) ? bparams0 : xaAirH2lFpBlockParams(bparams0, nth(0n, fp), null, null));
    const battrs = xaAirBlkAttrs(blk);
    const insts = xaAirBlkInsts(blk);
    const term = xaAirBlkTerm(blk);
    const st0 = xaAirH2lOpenBlk(bname, bparams, battrs, xaAirH2lVsEnter(b, st));
    const st1 = ((b === 0n) ? xaAirH2lStSetF64map(st0, seed) : st0);
    const vs1 = xaAirH2lStVs(st1);
    const fz = ((vs1 === null) ? null : xaSbGetVal(b, al_vec_ref(vs1, 7n)));
    if ((!(fz === null))) {
      return xaAirH2lBlksLoop(blocks, al_wrap((b + 1n)), nb, valtbl, fp, seed, xaAirH2lStSetSubst(
        xaAirH2lEmitIsBr(fz, xaAirH2lVsLeave(b, xaAirH2lInstsLoop(insts, 0n, al_wrap((al_len(insts) - 1n)), valtbl, blocks, st1))),
        xaAirH2lStSubst(st)
      ));
    } else {
      return xaAirH2lBlksLoopTerm(blocks, b, nb, valtbl, fp, seed, insts, term, st1, st);
    }
  }
}

/** Lower block `b`'s instructions and its own terminator (the unfused path of `xa-air-h2l-blks-loop`), then continue. */
export function xaAirH2lBlksLoopTerm(blocks: unknown, b: unknown, nb: unknown, valtbl: unknown, fp: unknown, seed: unknown, insts: unknown, term: unknown, st1: unknown, st: unknown): unknown {
  const st2 = xaAirH2lVsLeave(b, xaAirH2lInstsLoop(insts, 0n, al_len(insts), valtbl, blocks, st1));
  const nterm = (
    (term === null)
      ? null
      : xaAirMkTerm(
        xaAirTermOp(term),
        xaAirH2lSubstOps(xaAirTermArgs(term), xaAirH2lStSubst(st2)),
        xaAirTermSrc(term),
        xaAirTermAttrs(term)
      )
  );
  return xaAirH2lBlksLoop(blocks, al_wrap((b + 1n)), nb, valtbl, fp, seed, xaAirH2lStSetSubst(
    (
      ((fp === null) || (nterm === null))
        ? xaAirH2lCloseBlk(nterm, st2)
        : xaAirH2lFpClose(nterm, nth(0n, fp), nth(2n, fp), st2)
    ),
    xaAirH2lStSubst(st)
  ));
}

/** Append all deferred per-function shared cold trap blocks at the end of the lowered function. */
export function xaAirH2lEmitSharedTrapBlks(ents: unknown, st: unknown): unknown {
  if ((ents === null)) {
    return st;
  } else {
    const e = head(ents);
    return xaAirH2lEmitSharedTrapBlks(tail(ents), xaAirH2lEmitTrapBlk(head(tail(e)), head(e), tail(tail(e)), st));
  }
}

/** Root SSA name of a `var` operand through the refine/check substitution map, else nil. */
export function xaAirH2lVsRoot(op: unknown, subst: unknown): unknown {
  if (al_eq(xaAirVOpTag(op), sym("var"))) {
    return xaAirH2lResolveVar(xaAirVOpArg1(op), subst, 0n);
  } else {
    return null;
  }
}

/** Constant non-negative index `k` of an element-read index operand (a raw `i64` immediate or a constant fixnum). */
export function xaAirH2lVsConstIdx(io: unknown, valtbl: unknown, blocks: unknown): unknown {
  const isI64 = al_equal(xaAirVOpType(io, valtbl), "i64");
  return xaAirH2lConstNonnegIdx(
    io,
    isI64,
    (al_truthy(isI64) ? null : xaAirH2lConstFixnum(io, valtbl, blocks)),
    268435454n
  );
}

/**
 * True for the runtime length routines of a vector family whose result is the element count the header stores at
 * +3: exactly the quantity `vec-len`/`len` return and every element bounds check compares against.
 */
export function xaAirH2lVsTlenRtP(cn: unknown): unknown {
  return (
    al_equal(cn, "rt_b_vec_len") ||
    (
      al_equal(cn, "rt_b_f64_vec_len") ||
      (
        al_equal(cn, "rt_b_i64_vec_len") ||
        (
          al_equal(cn, "rt_b_f32_vec_len") ||
          (al_equal(cn, "rt_b_i32_vec_len") || al_equal(cn, "rt_b_u8_vec_len"))
        )
      )
    )
  );
}

/**
 * Kind a length routine verifies before returning the count, as the short tag the length keys carry: "gen" for
 * polymorphic `len` (which accepts strings, lists and maps and verifies no vector kind at all) and one tag per
 * vector family. Nil for anything that is not a length routine. Keys are partitioned by this tag so a length a
 * dominating read produced under one kind never stands in for a read that must still verify a different one.
 */
export function xaAirH2lVsLenKt(cn: unknown): unknown {
  if (al_equal(cn, "rt_b_len")) {
    return "gen";
  } else if (al_equal(cn, "rt_b_vec_len")) {
    return "vec";
  } else if (al_equal(cn, "rt_b_f64_vec_len")) {
    return "f64v";
  } else if (al_equal(cn, "rt_b_i64_vec_len")) {
    return "i64v";
  } else if (al_equal(cn, "rt_b_f32_vec_len")) {
    return "f32v";
  } else if (al_equal(cn, "rt_b_i32_vec_len")) {
    return "i32v";
  } else if (al_equal(cn, "rt_b_u8_vec_len")) {
    return "u8v";
  } else {
    return null;
  }
}

/**
 * Verified kind of a length-read descriptor tag, else nil for the element-read and `h.vec.new` tags. `h.vec.len`
 * ("L") verifies the plain vector kind exactly as `rt_b_vec_len` ("Nvec") does, so both carry "vec".
 */
export function xaAirH2lVsTagKt(tag: unknown): unknown {
  if (al_equal(tag, "L")) {
    return "vec";
  } else if (al_equal(tag, "Ngen")) {
    return "gen";
  } else if (al_equal(tag, "Nvec")) {
    return "vec";
  } else if (al_equal(tag, "Nf64v")) {
    return "f64v";
  } else if (al_equal(tag, "Ni64v")) {
    return "i64v";
  } else if (al_equal(tag, "Nf32v")) {
    return "f32v";
  } else if (al_equal(tag, "Ni32v")) {
    return "i32v";
  } else if (al_equal(tag, "Nu8v")) {
    return "u8v";
  } else {
    return null;
  }
}

/**
 * Kind tags of the typed length families, in key order: the facts a polymorphic `len` may soundly reuse, since
 * each one was established by a routine that proved its vector kind before returning the element count.
 */
export function xaAirH2lVsKindTags(): unknown {
  return ["vec", "f64v", "i64v", "f32v", "i32v", "u8v"];
}

/**
 * True for the runtime element-read routines of a typed vector: a completed read proves the stored count
 * exceeds the index (unlike `rt_b_at` on a list, which yields nil past the end).
 */
export function xaAirH2lVsTrefRtP(cn: unknown): unknown {
  return (
    al_equal(cn, "rt_b_f64_vec_ref") ||
    (
      al_equal(cn, "rt_b_i64_vec_ref") ||
      (
        al_equal(cn, "rt_b_f32_vec_ref") ||
        (al_equal(cn, "rt_b_i32_vec_ref") || al_equal(cn, "rt_b_u8_vec_ref"))
      )
    )
  );
}

/**
 * Constant negative index `k` (`-1` = last element) of an element-read index operand, else nil. Only `vec-ref`
 * and the typed `*-vec-ref` routines resolve a negative index against the length, so only they use this.
 */
export function xaAirH2lVsNegIdx(io: unknown, valtbl: unknown, blocks: unknown): unknown {
  const isI64 = al_equal(xaAirVOpType(io, valtbl), "i64");
  const k = ((al_truthy(isI64) && al_eq(xaAirVOpTag(io), sym("imm-i"))) ? xaAirVOpArg1(io) : (al_truthy(isI64) ? null : (() => {
    const c = xaAirH2lConstFixnum(io, valtbl, blocks);
    if (pairp(c)) {
      return tail(c);
    } else {
      return null;
    }
  })()));
  if ((numberp(k) && (f64p(k) === null) && (k < 0n) && (k > -268435454n))) {
    return k;
  } else {
    return null;
  }
}

/**
 * Vector-read descriptor `(tag root k)` of a single-destination AIR-H instruction: "L" `h.vec.len`, "N<kind>" a
 * length routine tagged with the kind it verifies ("Ngen" polymorphic `rt_b_len`, "Nvec", "Nf64v", "Ni64v",
 * "Nf32v", "Ni32v", "Nu8v"), "R" constant-index `h.vec.ref`, "A" constant-index `rt_b_at`, "T" constant-index
 * typed `rt_b_*_vec_ref`, "G" negative constant-index `vec-ref` / typed `*-vec-ref`, "V" `h.vec.new`
 * (root = its result, k = its length).
 */
export function xaAirH2lVsDesc(op: unknown, ins: unknown, subst: unknown, valtbl: unknown, blocks: unknown): unknown {
  if ((!(al_equal(op, "call.rt") || al_truthy(stringEqAt(op, 0n, "h.vec."))))) {
    return null;
  } else {
    const args = xaAirInstArgs(ins);
    const dsts = xaAirInstDsts(ins);
    if (((!pairp(dsts)) || pairp(tail(dsts)) || (!(al_equal(xaAirVDstType(head(dsts)), "val"))))) {
      return null;
    } else if (al_equal(op, "h.vec.len")) {
      const r = (pairp(args) ? xaAirH2lVsRoot(head(args), subst) : null);
      if ((r === null)) {
        return null;
      } else {
        return ["L", r, null];
      }
    } else if (al_equal(op, "h.vec.ref")) {
      if ((pairp(args) && pairp(tail(args)))) {
        const r = xaAirH2lVsRoot(head(args), subst);
        const k = xaAirH2lVsConstIdx(nth(1n, args), valtbl, blocks);
        if ((r === null)) {
          return null;
        } else if ((!(k === null))) {
          return ["R", r, k];
        } else {
          const nk = xaAirH2lVsNegIdx(nth(1n, args), valtbl, blocks);
          if ((nk === null)) {
            return null;
          } else {
            return ["G", r, nk];
          }
        }
      } else {
        return null;
      }
    } else if (al_equal(op, "h.vec.new")) {
      return ["V", head(head(dsts)), xaListLen(args)];
    } else if ((al_equal(op, "call.rt") && pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-sym")))) {
      const cn = al_str(xaAirVOpArg1(head(args)));
      if (((!(xaAirH2lVsLenKt(cn) === null)) && (xaListLen(args) === 2n))) {
        const r = xaAirH2lVsRoot(nth(1n, args), subst);
        if ((r === null)) {
          return null;
        } else {
          return [("N" + xaAirH2lVsLenKt(cn)), r, null];
        }
      } else if ((al_equal(cn, "rt_b_at") && (xaListLen(args) === 3n))) {
        const r = xaAirH2lVsRoot(nth(1n, args), subst);
        const k = xaAirH2lVsConstIdx(nth(2n, args), valtbl, blocks);
        if (((r === null) || (k === null))) {
          return null;
        } else {
          return ["A", r, k];
        }
      } else if ((al_truthy(xaAirH2lVsTrefRtP(cn)) && (xaListLen(args) === 3n))) {
        const r = xaAirH2lVsRoot(nth(1n, args), subst);
        const k = xaAirH2lVsConstIdx(nth(2n, args), valtbl, blocks);
        if ((r === null)) {
          return null;
        } else if ((!(k === null))) {
          return ["T", r, k];
        } else {
          const nk = xaAirH2lVsNegIdx(nth(2n, args), valtbl, blocks);
          if ((nk === null)) {
            return null;
          } else {
            return ["G", r, nk];
          }
        }
      } else {
        return null;
      }
    } else {
      return null;
    }
  }
}

/** In-place FBIP updates disable vector read reuse, but not length facts or header-subtag checks. */
export function xaAirH2lVsFbipP(op: unknown, args: unknown): unknown {
  return al_or(
    ((al_len(op) >= 6n) ? stringEqAt(op, al_wrap((al_len(op) - 6n)), ".reuse") : null),
    () => (
      al_equal(op, "call.rt")
        ? (
          pairp(args)
            ? (
              al_eq(xaAirVOpTag(head(args)), sym("imm-sym"))
                ? stringEqAt(al_str(xaAirVOpArg1(head(args))), 0n, "rt_fbip_")
                : null
            )
            : null
        )
        : null
    )
  );
}

/** Read-key string of descriptor tag `tag` on `root` (with constant index `k` for element reads). */
export function xaAirH2lVsKey(tag: unknown, root: unknown, k: unknown): unknown {
  if ((k === null)) {
    return xaCat3(tag, "|", root);
  } else {
    return xaCat5(tag, "|", root, "|", al_str(k));
  }
}

/** Defining AIR-H instruction of SSA value `vn` (via the value table), or nil for parameters and unknown values. */
export function xaAirH2lVsDefInst(vn: unknown, valtbl: unknown, blocks: unknown): unknown {
  const ve = xaAirVValEntry(vn, valtbl);
  const vb = (pairp(ve) ? nth(3n, ve) : null);
  const vi = (pairp(ve) ? head(tail(tail(tail(tail(ve))))) : null);
  if (((ve === null) ||
    (!numberp(vb)) ||
    (!numberp(vi)) ||
    (vb < 0n) ||
    (vi < 0n) ||
    (vb >= al_len(blocks)))) {
    return null;
  } else {
    const insts = xaAirBlkInsts(al_vec_ref(blocks, vb));
    if ((vi >= al_len(insts))) {
      return null;
    } else {
      return al_vec_ref(insts, vi);
    }
  }
}

/** Relation of a comparison opcode on fixnums as 'ge/'gt/'le/'lt/'eq, else nil. */
export function xaAirH2lVsRel(op: unknown): unknown {
  if ((al_equal(op, "h.fx.ge") || al_equal(op, "h.ge"))) {
    return sym("ge");
  } else if ((al_equal(op, "h.fx.gt") || al_equal(op, "h.gt"))) {
    return sym("gt");
  } else if ((al_equal(op, "h.fx.le") || al_equal(op, "h.le"))) {
    return sym("le");
  } else if ((al_equal(op, "h.fx.lt") || al_equal(op, "h.lt"))) {
    return sym("lt");
  } else if ((al_equal(op, "h.fx.eq") || al_equal(op, "h.num.eq") || al_equal(op, "h.eq"))) {
    return sym("eq");
  } else {
    return null;
  }
}

/** Relation with its operands swapped. */
export function xaAirH2lVsFlip(rel: unknown): unknown {
  if (al_eq(rel, sym("ge"))) {
    return sym("le");
  } else if (al_eq(rel, sym("gt"))) {
    return sym("lt");
  } else if (al_eq(rel, sym("le"))) {
    return sym("ge");
  } else if (al_eq(rel, sym("lt"))) {
    return sym("gt");
  } else {
    return rel;
  }
}

/** Raise the proven minimum length of `root` in `ml` to `n` (bounds below 1 prove nothing). */
export function xaAirH2lVsRaise(root: unknown, n: unknown, ml: unknown): unknown {
  const old = xaSbGetVal(root, ml);
  if (((n < 1n) || ((!(old === null)) && (old >= n)))) {
    return ml;
  } else {
    return xaSbPut(root, n, ml);
  }
}

/**
 * Key of the exact-length fact of `root` under verified kind `kt` in the length-fact map (`E|<kt>|<root>`): the
 * length read of `root` on this edge is exactly `N`, not merely at least `N`, and the routine that proved it
 * verified kind `kt`. Partitioning by kind keeps a fact a polymorphic `len` (or one vector family) established
 * from folding a read that must still verify a different kind. `P|` and `A|` (`at` reads) share the same map.
 */
export function xaAirH2lVsExactKey(root: unknown, kt: unknown): unknown {
  return xaCat4("E|", kt, "|", root);
}

/**
 * Record `length(root) == n` as verified under kind `kt` (a `len == N` branch edge, or the exact size of an
 * `h.vec.new`). A later contradictory fact of the same kind simply replaces this one: it dominates, and two
 * different exact lengths of one value make the code holding both unreachable.
 */
export function xaAirH2lVsSetExact(root: unknown, kt: unknown, n: unknown, ml: unknown): unknown {
  if (((root === null) || (kt === null) || (n < 0n))) {
    return ml;
  } else {
    return xaSbPut(xaAirH2lVsExactKey(root, kt), n, ml);
  }
}

/** Exact length proven for `root` under verified kind `kt`, else nil. */
export function xaAirH2lVsExactGet(root: unknown, kt: unknown, ml: unknown): unknown {
  if (((root === null) || (kt === null))) {
    return null;
  } else {
    return xaSbGetVal(xaAirH2lVsExactKey(root, kt), ml);
  }
}

/**
 * Exact length proven for `root` under any kind in `kts`, else nil. Only a read whose own verification is implied
 * by the fact's kind may use this: a fact of any vector family proves both the kind and the element count a
 * polymorphic `len` would return, and every negative constant index resolves against that same count once the
 * read's own kind check has passed.
 */
export function xaAirH2lVsExactAny(root: unknown, kts: unknown, ml: unknown): unknown {
  if (((root === null) || (kts === null))) {
    return null;
  } else {
    const v = xaAirH2lVsExactGet(root, head(kts), ml);
    if ((v === null)) {
      return xaAirH2lVsExactAny(root, tail(kts), ml);
    } else {
      return v;
    }
  }
}

/**
 * Exact length of `root` proven under any kind: the polymorphic fact first, then each vector family's. Only a read
 * whose own verification the fact's kind implies may use it: every family's fact proves both the kind and the
 * element count `len` returns, and a negative constant index resolves against that count once the read's own kind
 * check has passed.
 */
export function xaAirH2lVsExactAnyKind(root: unknown, ml: unknown): unknown {
  const g = xaAirH2lVsExactGet(root, "gen", ml);
  if ((g === null)) {
    return xaAirH2lVsExactAny(root, xaAirH2lVsKindTags(), ml);
  } else {
    return g;
  }
}

/** Minimum length implied by `len REL k` having truth value `truth` (nil when it bounds nothing from below). */
export function xaAirH2lVsBound(rel: unknown, truth: unknown, k: unknown): unknown {
  if ((al_truthy(truth) && (al_eq(rel, sym("ge")) || al_eq(rel, sym("eq"))))) {
    return k;
  } else if ((al_truthy(truth) && al_eq(rel, sym("gt")))) {
    return al_wrap((k + 1n));
  } else if (((!al_truthy(truth)) && al_eq(rel, sym("lt")))) {
    return k;
  } else if (((!al_truthy(truth)) && al_eq(rel, sym("le")))) {
    return al_wrap((k + 1n));
  } else {
    return null;
  }
}

/**
 * Add the length facts of branch condition `c-op` taking value `truth`: a comparison of a length read (`lenof` maps
 * length-read results to `(root . kind)`, the value read and the kind that read verified) with a fixnum constant
 * raises the minimum length, and a true `len == N` edge also pins the exact length under that kind (which folds
 * later length reads verifying the same kind, and proves constant indices in bounds).
 */
export function xaAirH2lVsCondFact(cOp: unknown, truth: unknown, valtbl: unknown, blocks: unknown, lenof: unknown, ml: unknown): unknown {
  const ins = (
    al_eq(xaAirVOpTag(cOp), sym("var"))
      ? xaAirH2lVsDefInst(xaAirVOpArg1(cOp), valtbl, blocks)
      : null
  );
  if ((ins === null)) {
    return ml;
  } else {
    const rel = xaAirH2lVsRel(al_str(xaAirInstOp(ins)));
    const args = xaAirInstArgs(ins);
    if (((rel === null) || (!(xaListLen(args) === 2n)))) {
      return ml;
    } else {
      const a = nth(0n, args);
      const b = nth(1n, args);
      const ra = (al_eq(xaAirVOpTag(a), sym("var")) ? xaSbGetVal(xaAirVOpArg1(a), lenof) : null);
      const rb = (al_eq(xaAirVOpTag(b), sym("var")) ? xaSbGetVal(xaAirVOpArg1(b), lenof) : null);
      const kb = ((ra === null) ? null : xaAirH2lConstFixnum(b, valtbl, blocks));
      const ka = (((!(ra === null)) || (rb === null)) ? null : xaAirH2lConstFixnum(a, valtbl, blocks));
      const rp = ((kb === null) ? rb : ra);
      const root = ((rp === null) ? null : head(rp));
      const kt = ((rp === null) ? null : tail(rp));
      const rel2 = ((kb === null) ? xaAirH2lVsFlip(rel) : rel);
      const kc = ((kb === null) ? ka : kb);
      const k = ((kc === null) ? null : tail(kc));
      const n = ((k === null) ? null : xaAirH2lVsBound(rel2, truth, k));
      const ml1 = (((n === null) || (root === null)) ? ml : xaAirH2lVsRaise(root, n, ml));
      if ((al_truthy(truth) && al_eq(rel2, sym("eq")) && (!(k === null)) && (k >= 0n))) {
        return xaAirH2lVsSetExact(root, kt, k, ml1);
      } else {
        return ml1;
      }
    }
  }
}

/** Length facts on entry to block `b` from its single predecessor `p`'s `br` terminator. */
export function xaAirH2lVsEdgeFact(p: unknown, b: unknown, blocks: unknown, valtbl: unknown, lenof: unknown, ml: unknown): unknown {
  const term = xaAirBlkTerm(al_vec_ref(blocks, p));
  const targs = ((term === null) ? null : xaAirTermArgs(term));
  if (((term === null) ||
    (!(al_equal(al_str(xaAirTermOp(term)), "br"))) ||
    (!(xaListLen(targs) === 3n)) ||
    (!(al_eq(xaAirVOpTag(nth(1n, targs)), sym("blk-ref")))) ||
    (!(al_eq(xaAirVOpTag(nth(2n, targs)), sym("blk-ref")))))) {
    return ml;
  } else {
    const bname = xaAirBlkName(al_vec_ref(blocks, b));
    const tn = nth(1n, nth(1n, targs));
    const fname = nth(1n, nth(2n, targs));
    if ((al_equal(tn, bname) && (!(al_equal(fname, bname))))) {
      return xaAirH2lVsCondFact(nth(0n, targs), true, valtbl, blocks, lenof, ml);
    } else if ((al_equal(fname, bname) && (!(al_equal(tn, bname))))) {
      return xaAirH2lVsCondFact(nth(0n, targs), null, valtbl, blocks, lenof, ml);
    } else {
      return ml;
    }
  }
}

/**
 * Truth of comparison `ins` (a length read against a fixnum constant, either operand order) implied by the proven
 * minimum lengths `ml` (lengths are never negative): 't, 'f, or nil when undecided. Only plain `ml` keys count: the
 * `A|` keys that `at` reads raise do not bound list lengths (`at` past a list's end yields nil).
 */
export function xaAirH2lVsCmpTruth(op: unknown, ins: unknown, valtbl: unknown, blocks: unknown, lenof: unknown, ml: unknown): unknown {
  const rel = xaAirH2lVsRel(op);
  const args = xaAirInstArgs(ins);
  const dsts = xaAirInstDsts(ins);
  if (((rel === null) ||
    (!(xaListLen(args) === 2n)) ||
    (!pairp(dsts)) ||
    pairp(tail(dsts)) ||
    (!(al_equal(xaAirVDstType(head(dsts)), "b1"))))) {
    return null;
  } else {
    const a = nth(0n, args);
    const b = nth(1n, args);
    const ra = (al_eq(xaAirVOpTag(a), sym("var")) ? xaSbGetVal(xaAirVOpArg1(a), lenof) : null);
    const rb = (
      ((ra === null) && al_eq(xaAirVOpTag(b), sym("var")))
        ? xaSbGetVal(xaAirVOpArg1(b), lenof)
        : null
    );
    const kc = ((!(ra === null)) ? xaAirH2lConstFixnum(b, valtbl, blocks) : ((!(rb === null)) ? xaAirH2lConstFixnum(a, valtbl, blocks) : null));
    if ((kc === null)) {
      return null;
    } else {
      const r = ((ra === null) ? xaAirH2lVsFlip(rel) : rel);
      const m0 = xaSbGetVal(head(((ra === null) ? rb : ra)), ml);
      const m = ((m0 === null) ? 0n : m0);
      const k = tail(kc);
      if ((al_eq(r, sym("ge")) && (m >= k))) {
        return true;
      } else if ((al_eq(r, sym("gt")) && (m > k))) {
        return true;
      } else if ((al_eq(r, sym("lt")) && (m >= k))) {
        return sym("f");
      } else if ((al_eq(r, sym("le")) && (m > k))) {
        return sym("f");
      } else if ((al_eq(r, sym("eq")) && (m > k))) {
        return sym("f");
      } else {
        return null;
      }
    }
  }
}

/**
 * Extract the `var` operand when `c-op` is `l.eq (l.and (l.load i64 v -5) 248) 104`, proving `v` is a plain
 * tag-5 boxed vector (subtag 104); returns its resolved root name or nil.
 */
export function xaAirH2lVsPlainCondRoot(cOp: unknown, subst: unknown, valtbl: unknown, blocks: unknown): unknown {
  const cins = (
    al_eq(xaAirVOpTag(cOp), sym("var"))
      ? xaAirH2lVsDefInst(xaAirVOpArg1(cOp), valtbl, blocks)
      : null
  );
  if (((cins === null) ||
    (!(al_equal(al_str(xaAirInstOp(cins)), "l.eq"))) ||
    (!(xaListLen(xaAirInstArgs(cins)) === 2n)))) {
    return null;
  } else {
    const ca = xaAirInstArgs(cins);
    const subOp = ((al_eq(xaAirVOpTag(nth(1n, ca)), sym("imm-i")) && al_equal(xaAirVOpArg1(nth(1n, ca)), 104n)) ? nth(0n, ca) : ((al_eq(xaAirVOpTag(nth(0n, ca)), sym("imm-i")) && al_equal(xaAirVOpArg1(nth(0n, ca)), 104n)) ? nth(1n, ca) : null));
    const sins = (
      ((!(subOp === null)) && al_eq(xaAirVOpTag(subOp), sym("var")))
        ? xaAirH2lVsDefInst(xaAirVOpArg1(subOp), valtbl, blocks)
        : null
    );
    if (((sins === null) ||
      (!(al_equal(al_str(xaAirInstOp(sins)), "l.and"))) ||
      (!(xaListLen(xaAirInstArgs(sins)) === 2n)))) {
      return null;
    } else {
      const sa = xaAirInstArgs(sins);
      const hdrOp = ((al_eq(xaAirVOpTag(nth(1n, sa)), sym("imm-i")) && al_equal(xaAirVOpArg1(nth(1n, sa)), 248n)) ? nth(0n, sa) : ((al_eq(xaAirVOpTag(nth(0n, sa)), sym("imm-i")) && al_equal(xaAirVOpArg1(nth(0n, sa)), 248n)) ? nth(1n, sa) : null));
      const hins = (
        ((!(hdrOp === null)) && al_eq(xaAirVOpTag(hdrOp), sym("var")))
          ? xaAirH2lVsDefInst(xaAirVOpArg1(hdrOp), valtbl, blocks)
          : null
      );
      if (((!(hins === null)) &&
        al_equal(al_str(xaAirInstOp(hins)), "l.load") &&
        (xaListLen(xaAirInstArgs(hins)) === 3n) &&
        al_truthy((() => {
          const ha = xaAirInstArgs(hins);
          return (
            al_eq(xaAirVOpTag(nth(0n, ha)), sym("imm-type")) &&
            (
              al_equal(al_str(xaAirVOpArg1(nth(0n, ha))), "i64") &&
              (al_eq(xaAirVOpTag(nth(2n, ha)), sym("imm-i")) && al_equal(xaAirVOpArg1(nth(2n, ha)), -5n))
            )
          );
        })()))) {
        return xaAirH2lVsRoot(nth(1n, xaAirInstArgs(hins)), subst);
      } else {
        return null;
      }
    }
  }
}

/** Plain-vector (`subtag 104`) edge facts on entry to block `b` from its single predecessor `p`'s `br` terminator. */
export function xaAirH2lVsEdgePlain(p: unknown, b: unknown, blocks: unknown, subst: unknown, valtbl: unknown, plain: unknown): unknown {
  const term = xaAirBlkTerm(al_vec_ref(blocks, p));
  const targs = ((term === null) ? null : xaAirTermArgs(term));
  if (((term === null) ||
    (!(al_equal(al_str(xaAirTermOp(term)), "br"))) ||
    (!(xaListLen(targs) === 3n)) ||
    (!(al_eq(xaAirVOpTag(nth(1n, targs)), sym("blk-ref")))) ||
    (!(al_eq(xaAirVOpTag(nth(2n, targs)), sym("blk-ref")))))) {
    return plain;
  } else {
    const bname = xaAirBlkName(al_vec_ref(blocks, b));
    const tn = nth(1n, nth(1n, targs));
    const fname = nth(1n, nth(2n, targs));
    if ((al_equal(tn, bname) && (!(al_equal(fname, bname))))) {
      const pr = xaAirH2lVsPlainCondRoot(nth(0n, targs), subst, valtbl, blocks);
      if ((pr === null)) {
        return plain;
      } else {
        return xaSbPut(pr, true, plain);
      }
    } else {
      return plain;
    }
  }
}

/** Extract vector root for dynamic-index `h.vec.ref` / `rt_b_at` (for recording plain-vec reads). */
export function xaAirH2lVsDynVecRoot(ins: unknown, subst: unknown): unknown {
  const op0 = xaAirInstOp(ins);
  const op = (stringp(op0) ? op0 : al_str(op0));
  const args = xaAirInstArgs(ins);
  const dsts = xaAirInstDsts(ins);
  if (((!pairp(dsts)) || pairp(tail(dsts)) || (!(al_equal(xaAirVDstType(head(dsts)), "val"))))) {
    return null;
  } else if ((al_equal(op, "h.vec.ref") && pairp(args))) {
    return xaAirH2lVsRoot(head(args), subst);
  } else if ((al_equal(op, "call.rt") &&
    (xaListLen(args) === 3n) &&
    al_eq(xaAirVOpTag(head(args)), sym("imm-sym")) &&
    al_equal(al_str(xaAirVOpArg1(head(args))), "rt_b_at"))) {
    return xaAirH2lVsRoot(nth(1n, args), subst);
  } else {
    return null;
  }
}

/** Collect resolved SSA variable names of `h.vec.new` arguments (<= 12 elements, all `'var`), or nil. */
export function xaAirH2lVsVnArgs(args: unknown, subst: unknown, cse: unknown, acc: unknown): unknown {
  if ((args === null)) {
    return xaAirListToVec(reverse(acc));
  } else if ((!(al_eq(xaAirVOpTag(head(args)), sym("var"))))) {
    return null;
  } else {
    const r0 = xaAirH2lResolveVar(xaAirVOpArg1(head(args)), subst, 0n);
    const r1 = xaAirH2lResolveVar(r0, cse, 0n);
    return xaAirH2lVsVnArgs(tail(args), subst, cse, cons(r1, acc));
  }
}

/**
 * Recognize `(l.load (imm-type "val") v (imm-i off))` at a plain-vector element slot (`off = 11 + 8*k`, `k >= 0`),
 * returning `(root . k)` or nil.
 */
export function xaAirH2lVsVloadSlot(ins: unknown, subst: unknown): unknown {
  const op0 = xaAirInstOp(ins);
  const op = (stringp(op0) ? op0 : al_str(op0));
  const dsts = xaAirInstDsts(ins);
  const args = xaAirInstArgs(ins);
  if ((al_equal(op, "l.load") &&
    pairp(dsts) &&
    (tail(dsts) === null) &&
    al_equal(xaAirVDstType(head(dsts)), "val") &&
    (xaListLen(args) === 3n) &&
    al_eq(xaAirVOpTag(nth(0n, args)), sym("imm-type")) &&
    al_equal(al_str(xaAirVOpArg1(nth(0n, args))), "val") &&
    al_eq(xaAirVOpTag(nth(1n, args)), sym("var")) &&
    al_eq(xaAirVOpTag(nth(2n, args)), sym("imm-i")))) {
    const off = xaAirVOpArg1(nth(2n, args));
    if ((numberp(off) && (!f64p(off)) && (off >= 11n) && ((al_wrap((off - 11n)) & 7n) === 0n))) {
      return cons(xaAirH2lVsRoot(nth(1n, args), subst), (al_wrap((off - 11n)) >> 3n));
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/**
 * True when `ins` is a call or raw store that could potentially mutate a heap vector (all `call`/`call.clo`/`call.u`/
 * `h.mv.call`, `l.store*`, and `call.rt` other than pure read-only accessors), requiring `vne` forwarding to reset.
 */
export function xaAirH2lVsCallClobbersP(ins: unknown): unknown {
  const op0 = xaAirInstOp(ins);
  const op = (stringp(op0) ? op0 : al_str(op0));
  if ((al_equal(op, "call") ||
    al_equal(op, "call.clo") ||
    al_equal(op, "call.u") ||
    al_equal(op, "h.mv.call") ||
    al_equal(op, "l.store") ||
    al_equal(op, "l.storex") ||
    al_equal(op, "l.store.rel") ||
    al_equal(op, "l.store.sc") ||
    al_equal(op, "l.store.wb"))) {
    return true;
  } else if (al_equal(op, "call.rt")) {
    const args = xaAirInstArgs(ins);
    const cn = (
      (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-sym")))
        ? al_str(xaAirVOpArg1(head(args)))
        : ""
    );
    return al_bool((!(al_equal(cn, "rt_b_at") ||
      al_equal(cn, "rt_b_len") ||
      al_equal(cn, "rt_b_vec_len") ||
      al_equal(cn, "rt_b_vec_ref") ||
      al_equal(cn, "rt_b_string_length") ||
      al_equal(cn, "rt_b_char_code_at"))));
  } else {
    return null;
  }
}

/** Look up an intra-block forwarded element variable from `vne` (`root -> elem-vec`) for slot `k`, else nil. */
export function xaAirH2lVsVneGet(root: unknown, k: unknown, vne: unknown): unknown {
  if (((al_len(vne) === 0n) || (root === null) || (k === null) || (k < 0n))) {
    return null;
  } else {
    const ev = xaSbGetVal(root, vne);
    if (((!(ev === null)) && (k < al_len(ev)))) {
      return al_vec_ref(ev, k);
    } else {
      return null;
    }
  }
}

/**
 * Walk one block's instructions with the reads available (`avail`: key -> result), length bounds (`ml`),
 * proven plain-vector (`subtag 104`) set (`plain`), and intra-block `h.vec.new` elements (`vne`).
 * `acc` is `(vec cse inb lenof cmpk plain-insts)`. Returns `((list avail ml plain) . acc)`.
 * True when element read `tag` on `root` may stand in for a dominated identical read: never for `at` ("A": each read
 * of a packed float or wide i64 element boxes afresh), and for `h.vec.ref` ("R") only on a vector this function built
 * with `h.vec.new` (marked `P|root` in `ml`: its slots hold values, whereas a raw f64 struct field boxes afresh).
 */
export function xaAirH2lVsReuseP(tag: unknown, root: unknown, ml: unknown): unknown {
  return (al_equal(tag, "R") && al_bool((!(xaSbGetVal(("P|" + root), ml) === null))));
}

/**
 * Result of a dominating length read of `root` that a polymorphic `len` read may stand down for: any typed
 * family's read, which verified its kind and returned the same element count `len` would. The reverse never
 * holds, so a typed read only ever reuses its own kind's key.
 */
export function xaAirH2lVsGenPrev(root: unknown, kts: unknown, avail: unknown): unknown {
  if ((kts === null)) {
    return null;
  } else {
    const v = xaSbGetVal(xaAirH2lVsKey(("N" + head(kts)), root, null), avail);
    if ((v === null)) {
      return xaAirH2lVsGenPrev(root, tail(kts), avail);
    } else {
      return v;
    }
  }
}

/** Walk block instructions in order, recording verified vector shapes and redundant reads. */
export function xaAirH2lVsInsts(insts: unknown, i: unknown, n: unknown, subst: unknown, valtbl: unknown, blocks: unknown, dataMap: unknown, cseOk: unknown, avail: unknown, ml: unknown, plain: unknown, vne: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return cons([avail, ml, plain], acc);
  } else {
    const ins = al_vec_ref(insts, i);
    const op0 = xaAirInstOp(ins);
    const op = (stringp(op0) ? op0 : al_str(op0));
    const d = xaAirH2lVsDesc(op, ins, subst, valtbl, blocks);
    if ((d === null)) {
      const vl = ((al_truthy(cseOk) && (al_len(vne) > 0n)) ? xaAirH2lVsVloadSlot(ins, subst) : null);
      const fwd = ((vl === null) ? null : xaAirH2lVsVneGet(head(vl), tail(vl), vne));
      if ((!(fwd === null))) {
        return xaAirH2lVsInsts(insts, al_wrap((i + 1n)), n, subst, valtbl, blocks, dataMap, cseOk, avail, ml, plain, vne, [
          xaSbPut(head(head(xaAirInstDsts(ins))), fwd, al_vec_ref(acc, 0n)),
          al_vec_ref(acc, 1n),
          al_vec_ref(acc, 2n),
          al_vec_ref(acc, 3n),
          al_vec_ref(acc, 4n),
          al_vec_ref(acc, 5n),
          al_vec_ref(acc, 6n)
        ]);
      } else {
        const lenof = al_vec_ref(acc, 2n);
        const ct = ((al_len(lenof) === 0n) ? null : xaAirH2lVsCmpTruth(op, ins, valtbl, blocks, lenof, ml));
        const dsts = xaAirInstDsts(ins);
        const args = xaAirInstArgs(ins);
        const isConstVec = (
          al_equal(op, "h.const") &&
          (
            pairp(dsts) &&
            (
              al_bool((tail(dsts) === null)) &&
              (
                pairp(args) &&
                (
                  al_eq(xaAirVOpTag(head(args)), sym("imm-data")) &&
                  al_equal(xaSbGetVal(al_str(xaAirVOpArg1(head(args))), dataMap), "vec")
                )
              )
            )
          )
        );
        const nplain = (al_truthy(isConstVec) ? xaSbPut(head(head(dsts)), true, plain) : plain);
        const nvne = (((al_len(vne) > 0n) && al_truthy(xaAirH2lVsCallClobbersP(ins))) ? new Map() : vne);
        const dr = ((al_len(nplain) === 0n) ? null : xaAirH2lVsDynVecRoot(ins, subst));
        const pi = (
          ((!(dr === null)) && al_truthy(xaSbHasP(dr, nplain)))
            ? xaSbPut(head(head(dsts)), true, al_vec_ref(acc, 4n))
            : al_vec_ref(acc, 4n)
        );
        const nacc = (
          ((ct === null) && al_eq(pi, al_vec_ref(acc, 4n)))
            ? acc
            : [
              al_vec_ref(acc, 0n),
              al_vec_ref(acc, 1n),
              al_vec_ref(acc, 2n),
              ((ct === null) ? al_vec_ref(acc, 3n) : xaSbPut(head(head(dsts)), ct, al_vec_ref(acc, 3n))),
              pi,
              al_vec_ref(acc, 5n),
              al_vec_ref(acc, 6n)
            ]
        );
        return xaAirH2lVsInsts(insts, al_wrap((i + 1n)), n, subst, valtbl, blocks, dataMap, cseOk, avail, ml, nplain, nvne, nacc);
      }
    } else {
      const tag = nth(0n, d);
      const root = nth(1n, d);
      const k = nth(2n, d);
      const kt = xaAirH2lVsTagKt(tag);
      const dst = head(head(xaAirInstDsts(ins)));
      const key = xaAirH2lVsKey(tag, root, k);
      const fwd = (
        (al_truthy(cseOk) && (al_equal(tag, "R") || al_equal(tag, "A")))
          ? xaAirH2lVsVneGet(root, k, vne)
          : null
      );
      const prev = ((!(fwd === null)) ? fwd : (((!al_truthy(cseOk)) ||
        al_equal(tag, "V") ||
        al_equal(tag, "A") ||
        al_equal(tag, "T") ||
        al_equal(tag, "G") ||
        (al_equal(tag, "R") && (!(al_truthy(xaAirH2lVsReuseP(tag, root, ml)))))) ? null : ((!(xaSbGetVal(key, avail) === null)) ? xaSbGetVal(key, avail) : (al_equal(tag, "Ngen") ? xaAirH2lVsGenPrev(root, xaAirH2lVsKindTags(), avail) : null))));
      const lenof = ((kt === null) ? al_vec_ref(acc, 2n) : xaSbPut(dst, cons(root, kt), al_vec_ref(acc, 2n)));
      const pi = (
        ((!(al_equal(tag, "V"))) && al_truthy(xaSbHasP(root, plain)))
          ? xaSbPut(dst, true, al_vec_ref(acc, 4n))
          : al_vec_ref(acc, 4n)
      );
      if (al_equal(tag, "V")) {
        const vargs = xaAirInstArgs(ins);
        const ev = (
          (al_truthy(cseOk) && (k <= 12n))
            ? xaAirH2lVsVnArgs(vargs, subst, al_vec_ref(acc, 0n), null)
            : null
        );
        const nvne = ((ev === null) ? vne : xaSbPut(root, ev, vne));
        return xaAirH2lVsInsts(insts, al_wrap((i + 1n)), n, subst, valtbl, blocks, dataMap, cseOk, avail, xaSbPut(("P|" + root), 1n, xaAirH2lVsSetExact(root, "vec", k, xaAirH2lVsRaise(root, k, ml))), xaSbPut(root, true, plain), nvne, acc);
      } else if ((!(prev === null))) {
        return xaAirH2lVsInsts(insts, al_wrap((i + 1n)), n, subst, valtbl, blocks, dataMap, cseOk, avail, ml, plain, vne, [
          xaSbPut(dst, prev, al_vec_ref(acc, 0n)),
          al_vec_ref(acc, 1n),
          lenof,
          al_vec_ref(acc, 3n),
          pi,
          al_vec_ref(acc, 5n),
          al_vec_ref(acc, 6n)
        ]);
      } else if ((!(kt === null))) {
        const ex = (al_equal(kt, "gen") ? xaAirH2lVsExactAnyKind(root, ml) : xaAirH2lVsExactGet(root, kt, ml));
        const lenk = ((ex === null) ? al_vec_ref(acc, 5n) : xaSbPut(dst, ex, al_vec_ref(acc, 5n)));
        return xaAirH2lVsInsts(insts, al_wrap((i + 1n)), n, subst, valtbl, blocks, dataMap, cseOk, (al_truthy(cseOk) ? xaSbPut(key, dst, avail) : avail), ml, plain, vne, [
          al_vec_ref(acc, 0n),
          al_vec_ref(acc, 1n),
          lenof,
          al_vec_ref(acc, 3n),
          pi,
          lenk,
          al_vec_ref(acc, 6n)
        ]);
      } else if (al_equal(tag, "G")) {
        const ex = xaAirH2lVsExactAnyKind(root, ml);
        const nk = ((ex === null) ? null : al_wrap((ex + k)));
        const ok = (al_bool((!(nk === null))) && al_bool((nk >= 0n)));
        const inb = (al_truthy(ok) ? xaSbPut(dst, true, al_vec_ref(acc, 1n)) : al_vec_ref(acc, 1n));
        const negk = (al_truthy(ok) ? xaSbPut(dst, nk, al_vec_ref(acc, 6n)) : al_vec_ref(acc, 6n));
        return xaAirH2lVsInsts(insts, al_wrap((i + 1n)), n, subst, valtbl, blocks, dataMap, cseOk, avail, ml, plain, vne, [al_vec_ref(acc, 0n), inb, lenof, al_vec_ref(acc, 3n), pi, al_vec_ref(acc, 5n), negk]);
      } else {
        const akey = ("A|" + root);
        const h0 = xaSbGetVal(root, ml);
        const h1 = xaSbGetVal(akey, ml);
        const have = ((h1 === null) ? h0 : ((h0 === null) ? h1 : ((h1 > h0) ? h1 : h0)));
        const inb = (
          ((!(have === null)) && (have > k))
            ? xaSbPut(dst, true, al_vec_ref(acc, 1n))
            : al_vec_ref(acc, 1n)
        );
        return xaAirH2lVsInsts(insts, al_wrap((i + 1n)), n, subst, valtbl, blocks, dataMap, cseOk, (
          (al_truthy(cseOk) && al_truthy(xaAirH2lVsReuseP(tag, root, ml)))
            ? xaSbPut(key, dst, avail)
            : avail
        ), xaAirH2lVsRaise((al_equal(tag, "A") ? akey : root), al_wrap((k + 1n)), ml), plain, vne, [al_vec_ref(acc, 0n), inb, lenof, al_vec_ref(acc, 3n), pi, al_vec_ref(acc, 5n), al_vec_ref(acc, 6n)]);
      }
    }
  }
}

/**
 * Walk the reachable blocks in reverse postorder, starting each from the facts at the end of its immediate dominator
 * plus its single-predecessor edge facts (the entry block starts empty). Returns `acc`.
 */
export function xaAirH2lVsWalk(rpo: unknown, blocks: unknown, idom: unknown, predsM: unknown, subst: unknown, valtbl: unknown, dataMap: unknown, cseOk: unknown, ends: unknown, acc: unknown): unknown {
  if ((rpo === null)) {
    return acc;
  } else {
    const b = head(rpo);
    const d = ((b === 0n) ? null : xaSbGetVal(b, idom));
    const base = ((d === null) ? null : xaSbGetVal(d, ends));
    const avail0 = ((base === null) ? new Map() : nth(0n, base));
    const ml0 = ((base === null) ? new Map() : nth(1n, base));
    const plain0 = ((base === null) ? new Map() : nth(2n, base));
    const ps = ((base === null) ? null : xaSbGetVal(b, predsM));
    const singleP = (pairp(ps) && (al_bool((tail(ps) === null)) && al_bool((head(ps) === d))));
    const ml1 = (al_truthy(singleP) ? xaAirH2lVsEdgeFact(d, b, blocks, valtbl, al_vec_ref(acc, 2n), ml0) : ml0);
    const plain1 = (al_truthy(singleP) ? xaAirH2lVsEdgePlain(d, b, blocks, subst, valtbl, plain0) : plain0);
    const insts = xaAirBlkInsts(al_vec_ref(blocks, b));
    const r = xaAirH2lVsInsts(insts, 0n, al_len(insts), subst, valtbl, blocks, dataMap, cseOk, avail0, ml1, plain1, new Map(), acc);
    return xaAirH2lVsWalk(tail(rpo), blocks, idom, predsM, subst, valtbl, dataMap, cseOk, xaSbPut(b, head(r), ends), tail(r));
  }
}

/**
 * Vector shape facts of a region-free AIR-H function: `(cse . vs)` where `cse` maps each skipped read's result to the
 * reused one (merged into the substitution map) and `vs` is the 9-slot H->L state vector
 * `(vec skip inb hdr-cur hdr-ends idom cmpk edge-hdrs fuse plain-insts)`; nil when the function has no vector reads.
 */
export function xaAirH2lVsAnalyze(fn: unknown, subst: unknown, valtbl: unknown, dataMap: unknown, cls: unknown): unknown {
  if (al_eq(cls, sym("none"))) {
    return null;
  } else {
    const blocks = xaAirFnBlocks(fn);
    const cr = xaAirOptBlksPri(blocks, xaAirFnBlkidx(fn));
    const predsM = nth(0n, cr);
    const idom = nth(2n, cr);
    const acc = xaAirH2lVsWalk(nth(1n, cr), blocks, idom, predsM, subst, valtbl, dataMap, al_eq(cls, sym("ok")), new Map(), [new Map(), new Map(), new Map(), new Map(), new Map(), new Map(), new Map()]);
    const cse = al_vec_ref(acc, 0n);
    return cons(
      cse,
      [
        cse,
        al_vec_ref(acc, 1n),
        new Map(),
        new Map(),
        idom,
        al_vec_ref(acc, 3n),
        new Map(),
        new Map(),
        al_vec_ref(acc, 4n),
        al_vec_ref(acc, 5n),
        al_vec_ref(acc, 6n)
      ]
    );
  }
}

/** True when vector read `dst` operates on a value proven to be a plain subtag-104 boxed vector. */
export function xaAirH2lVsPlainP(dst: unknown, st: unknown): unknown {
  const vs = xaAirH2lStVs(st);
  return ((!(vs === null)) ? ((!(dst === null)) ? xaSbHasP(dst, al_vec_ref(vs, 8n)) : null) : null);
}

/** Published header subtag of vector root `v-op` visible in the current block, or nil. */
export function xaAirH2lVsHdrGet(vOp: unknown, st: unknown): unknown {
  const vs = xaAirH2lStVs(st);
  if (((vs === null) || (!(al_eq(xaAirVOpTag(vOp), sym("var")))))) {
    return null;
  } else {
    return xaSbGetVal(xaAirVOpArg1(vOp), al_vec_ref(vs, 2n));
  }
}

/**
 * Header subtag of known vector `v-op`: the published subtag, else a fresh header load and mask whose subtag is
 * published for the reads this one dominates (only the masked subtag, so the full header word never stays live
 * across later safepoints). Returns `(sub . st)`.
 */
export function xaAirH2lVsHdr(vOp: unknown, st: unknown): unknown {
  const hit = xaAirH2lVsHdrGet(vOp, st);
  if ((!(hit === null))) {
    return cons(hit, st);
  } else {
    const hdrr = xaAirH2lEmitFresh("i64", "l.load", [[sym("imm-type"), "i64"], vOp, [sym("imm-i"), -5n]], st);
    const subr = xaAirH2lEmitFresh("i64", "l.and", [[sym("var"), head(hdrr)], [sym("imm-i"), 248n]], tail(hdrr));
    const vs = xaAirH2lStVs(tail(subr));
    return cons(
      head(subr),
      (
        ((vs === null) || (!(al_eq(xaAirVOpTag(vOp), sym("var")))))
          ? tail(subr)
          : xaAirH2lStSetVs(
            tail(subr),
            xaAirH2lVsWith(vs, 2n, xaSbPut(xaAirVOpArg1(vOp), head(subr), al_vec_ref(vs, 2n)))
          )
      )
    );
  }
}

/**
 * Exact constant length a dominating fact proved for the vector whose length read produced `dst`, else nil:
 * the length folds to that constant instead of reloading the header count.
 */
export function xaAirH2lVsLenKnown(dst: unknown, st: unknown): unknown {
  const vs = xaAirH2lStVs(st);
  if (((vs === null) || (dst === null))) {
    return null;
  } else {
    return xaSbGetVal(dst, al_vec_ref(vs, 9n));
  }
}

/**
 * Non-negative index a negative constant index normalized to (`E + k` for a value of proven exact length
 * `E`), else nil: the read lowers as that constant index, with no runtime index resolution.
 */
export function xaAirH2lVsNegk(dst: unknown, st: unknown): unknown {
  const vs = xaAirH2lStVs(st);
  if (((vs === null) || (dst === null))) {
    return null;
  } else {
    return xaSbGetVal(dst, al_vec_ref(vs, 10n));
  }
}

/** True when element read `dst` was proven in bounds of the plain-vector length. */
export function xaAirH2lVsInbP(dst: unknown, st: unknown): unknown {
  const vs = xaAirH2lStVs(st);
  return ((!(vs === null)) ? ((!(dst === null)) ? xaSbHasP(dst, al_vec_ref(vs, 1n)) : null) : null);
}

/**
 * Start lowering block `b`: the published headers are those at the end of its immediate dominator when that block
 * was already lowered (blocks lower in index order), else none; plus the subtag a fused vector test published for its
 * true edge into `b` (`xa-air-h2l-emit-is-br`).
 */
export function xaAirH2lVsEnter(b: unknown, st: unknown): unknown {
  const vs = xaAirH2lStVs(st);
  if ((vs === null)) {
    return st;
  } else {
    const d = ((b === 0n) ? null : xaSbGetVal(b, al_vec_ref(vs, 4n)));
    const cur0 = ((d === null) ? null : xaSbGetVal(d, al_vec_ref(vs, 3n)));
    const cur1 = ((cur0 === null) ? new Map() : cur0);
    const eh = xaSbGetVal(b, al_vec_ref(vs, 6n));
    return xaAirH2lStSetVs(
      st,
      xaAirH2lVsWith(vs, 2n, ((eh === null) ? cur1 : xaSbPut(head(eh), tail(eh), cur1)))
    );
  }
}

/**
 * Blocks whose `br` terminator only tests the vector-family `h.is` the block computes last: block index ->
 * `(cvar x-op subtags t-name f-name t-idx src)`. The test result has no other use, neither target takes arguments, and the
 * true target has no other predecessor (nor an instruction operand naming it), so the subtag the fused test loads
 * dominates that target (`xa-air-h2l-emit-is-br`).
 */
export function xaAirH2lFuseBlocks(blocks: unknown, nb: unknown, blkidx: unknown, emap: unknown, irefs: unknown): unknown {
  const cands = xaAirH2lFuseCands(blocks, 0n, nb, blkidx, emap, irefs, new Map());
  if ((al_len(cands) === 0n)) {
    return cands;
  } else {
    const ks = mapKeys(cands);
    const uses = xaAirH2lFuseUses(blocks, 0n, nb, xaAirH2lFuseCvars(ks, cands, new Map()), new Map());
    return xaAirH2lFuseKeep(ks, cands, uses, new Map());
  }
}

/** Collect `xa-air-h2l-fuse-cand` entries of blocks `b..nb-1` into `acc`. */
export function xaAirH2lFuseCands(blocks: unknown, b: unknown, nb: unknown, blkidx: unknown, emap: unknown, irefs: unknown, acc: unknown): unknown {
  if ((b >= nb)) {
    return acc;
  } else {
    const c = xaAirH2lFuseCand(al_vec_ref(blocks, b), blkidx, emap, irefs);
    return xaAirH2lFuseCands(blocks, al_wrap((b + 1n)), nb, blkidx, emap, irefs, ((c === null) ? acc : xaSbPut(b, c, acc)));
  }
}

/** Fusion entry of one block (see `xa-air-h2l-fuse-blocks`; the single-use check comes later), else nil. */
export function xaAirH2lFuseCand(blk: unknown, blkidx: unknown, emap: unknown, irefs: unknown): unknown {
  const term = xaAirBlkTerm(blk);
  const insts = xaAirBlkInsts(blk);
  const n = al_len(insts);
  const targs = ((term === null) ? null : xaAirTermArgs(term));
  if (((term === null) ||
    (n === 0n) ||
    (!(al_equal(al_str(xaAirTermOp(term)), "br"))) ||
    (!(xaListLen(targs) === 3n)))) {
    return null;
  } else {
    const cop = nth(0n, targs);
    const tref = nth(1n, targs);
    const fref = nth(2n, targs);
    const ins = al_vec_ref(insts, al_wrap((n - 1n)));
    const dsts = xaAirInstDsts(ins);
    const iargs = xaAirInstArgs(ins);
    const kd = (
      ((xaListLen(iargs) === 2n) && al_eq(xaAirVOpTag(nth(0n, iargs)), sym("imm-kind")))
        ? al_str(xaAirVOpArg1(nth(0n, iargs)))
        : null
    );
    if ((al_eq(xaAirVOpTag(cop), sym("var")) &&
      al_eq(xaAirVOpTag(tref), sym("blk-ref")) &&
      al_eq(xaAirVOpTag(fref), sym("blk-ref")) &&
      (nth(2n, tref) === null) &&
      (nth(2n, fref) === null) &&
      (!(al_equal(nth(1n, tref), nth(1n, fref)))) &&
      pairp(dsts) &&
      (tail(dsts) === null) &&
      al_equal(head(head(dsts)), xaAirVOpArg1(cop)) &&
      al_equal(al_str(xaAirInstOp(ins)), "h.is") &&
      (!(kd === null)) &&
      al_truthy(xaAirH2lMpVecFamP(kd)) &&
      al_eq(xaAirVOpTag(nth(1n, iargs)), sym("var")) &&
      al_truthy((() => {
        const edges = emap.get(nth(1n, tref));
        return (pairp(edges) && al_bool((tail(edges) === null)));
      })()) &&
      (xaSbGetVal(nth(1n, tref), irefs) === null) &&
      al_truthy(xaSbHasP(nth(1n, tref), blkidx)))) {
      return [
        xaAirVOpArg1(cop),
        nth(1n, iargs),
        tail(xaAirH2lKindSpec(kd)),
        nth(1n, tref),
        nth(1n, fref),
        xaSbGetVal(nth(1n, tref), blkidx),
        xaAirInstSrc(ins)
      ];
    } else {
      return null;
    }
  }
}

/** Set of the candidates' test result names. */
export function xaAirH2lFuseCvars(ks: unknown, cands: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return acc;
  } else {
    return xaAirH2lFuseCvars(tail(ks), cands, xaSbPut(head(xaSbGetVal(head(ks), cands)), true, acc));
  }
}

/** Count the operand uses of the names in `cset` across every instruction and terminator of blocks `b..nb-1`. */
export function xaAirH2lFuseUses(blocks: unknown, b: unknown, nb: unknown, cset: unknown, acc: unknown): unknown {
  if ((b >= nb)) {
    return acc;
  } else {
    const blk = al_vec_ref(blocks, b);
    const insts = xaAirBlkInsts(blk);
    const term = xaAirBlkTerm(blk);
    const a1 = xaAirH2lFuseUsesInsts(insts, 0n, al_len(insts), cset, acc);
    return xaAirH2lFuseUses(blocks, al_wrap((b + 1n)), nb, cset, ((term === null) ? a1 : xaAirH2lFuseCountOps(xaAirTermArgs(term), cset, a1)));
  }
}

/** Count candidate uses in the operands of instructions `i..n-1`. */
export function xaAirH2lFuseUsesInsts(insts: unknown, i: unknown, n: unknown, cset: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    return xaAirH2lFuseUsesInsts(insts, al_wrap((i + 1n)), n, cset, xaAirH2lFuseCountOps(xaAirInstArgs(al_vec_ref(insts, i)), cset, acc));
  }
}

/** Count candidate `var` operands, including those inside `blk-ref` argument lists and `sw-arm` groups. */
export function xaAirH2lFuseCountOps(ops: unknown, cset: unknown, acc: unknown): unknown {
  if ((ops === null)) {
    return acc;
  } else {
    const o = head(ops);
    if ((!pairp(o))) {
      return xaAirH2lFuseCountOps(tail(ops), cset, acc);
    } else if (al_eq(head(o), sym("var"))) {
      const nm = nth(1n, o);
      return xaAirH2lFuseCountOps(tail(ops), cset, (
        al_truthy(xaSbHasP(nm, cset))
          ? xaSbPut(nm, al_wrap((1n + (al_truthy(xaSbHasP(nm, acc)) ? xaSbGetVal(nm, acc) : 0n))), acc)
          : acc
      ));
    } else if (al_eq(head(o), sym("blk-ref"))) {
      return xaAirH2lFuseCountOps(xaAppendFast(nth(2n, o), tail(ops)), cset, acc);
    } else if (al_eq(head(o), sym("sw-arm"))) {
      return xaAirH2lFuseCountOps(cons(nth(2n, o), tail(ops)), cset, acc);
    } else {
      return xaAirH2lFuseCountOps(tail(ops), cset, acc);
    }
  }
}

/** Keep the candidates whose test result is used exactly once (by their own `br`). */
export function xaAirH2lFuseKeep(ks: unknown, cands: unknown, uses: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return acc;
  } else {
    const c = xaSbGetVal(head(ks), cands);
    return xaAirH2lFuseKeep(tail(ks), cands, uses, (al_equal(xaSbGetVal(head(c), uses), 1n) ? xaSbPut(head(ks), c, acc) : acc));
  }
}

/**
 * Lower a fused vector-family test and `br` (`xa-air-h2l-fuse-blocks` entry `fz`) into tag-5 and header-subtag
 * branches straight to the targets, publishing the loaded subtag for the true target, whose only predecessor this
 * test is: its first vector read reuses the subtag instead of reloading the header.
 */
export function xaAirH2lEmitIsBr(fz: unknown, st: unknown): unknown {
  const xOp = xaAirH2lSubstOp(nth(1n, fz), xaAirH2lStSubst(st));
  const subtags = nth(2n, fz);
  const tblk = nth(3n, fz);
  const fblk = nth(4n, fz);
  const src = nth(6n, fz);
  const st0 = xaAirH2lStSetSrc(st, src);
  const wr = xaAirH2lEmitFresh("i64", "l.val.bits", [xOp], st0);
  const tr = xaAirH2lEmitFresh("i64", "l.and", [[sym("var"), head(wr)], [sym("imm-i"), 7n]], tail(wr));
  const t5r = xaAirH2lEmitFresh("b1", "l.eq", [[sym("var"), head(tr)], [sym("imm-i"), 5n]], tail(tr));
  const brh = xaAirH2lFreshBlk(tail(t5r));
  const hblk = head(brh);
  const st1 = (() => {
    const __th_1 = tail(brh);
    const __th_2 = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(t5r), hblk, null, fblk, null, src), __th_1);
    return xaAirH2lOpenBlk(hblk, null, null, __th_2);
  })();
  const hr = xaAirH2lEmitFresh("i64", "l.load", [[sym("imm-type"), "i64"], xOp, [sym("imm-i"), -5n]], st1);
  const sr = xaAirH2lEmitFresh("i64", "l.and", [[sym("var"), head(hr)], [sym("imm-i"), 248n]], tail(hr));
  const st2 = xaAirH2lEmitSubtagBr(head(sr), subtags, tblk, fblk, src, tail(sr));
  const vs = xaAirH2lStVs(st2);
  if (((vs === null) || (!(al_eq(xaAirVOpTag(xOp), sym("var")))))) {
    return st2;
  } else {
    return xaAirH2lStSetVs(
      st2,
      xaAirH2lVsWith(vs, 6n, xaSbPut(nth(5n, fz), cons(xaAirVOpArg1(xOp), head(sr)), al_vec_ref(vs, 6n)))
    );
  }
}

/** Branch on masked subtag `subv`: each listed subtag jumps to `tblk`, and a mismatch of the last one to `fblk`. */
export function xaAirH2lEmitSubtagBr(subv: unknown, subtags: unknown, tblk: unknown, fblk: unknown, src: unknown, st: unknown): unknown {
  const cr = xaAirH2lEmitFresh("b1", "l.eq", [[sym("var"), subv], [sym("imm-i"), head(subtags)]], st);
  if ((tail(subtags) === null)) {
    return xaAirH2lCloseBlk(xaAirH2lBrTerm(head(cr), tblk, null, fblk, null, src), tail(cr));
  } else {
    const brn = xaAirH2lFreshBlk(tail(cr));
    const __th_1 = tail(brn);
    const __th_2 = xaAirH2lCloseBlk(xaAirH2lBrTerm(head(cr), tblk, null, head(brn), null, src), __th_1);
    const __th_3 = xaAirH2lOpenBlk(head(brn), null, null, __th_2);
    return xaAirH2lEmitSubtagBr(subv, tail(subtags), tblk, fblk, src, __th_3);
  }
}

/** Copy of the 9-slot vector shape state `vs` with slot `i` replaced by `v`. */
export function xaAirH2lVsWith(vs: unknown, i: unknown, v: unknown): unknown {
  return [
    ((i === 0n) ? v : al_vec_ref(vs, 0n)),
    ((i === 1n) ? v : al_vec_ref(vs, 1n)),
    ((i === 2n) ? v : al_vec_ref(vs, 2n)),
    ((i === 3n) ? v : al_vec_ref(vs, 3n)),
    ((i === 4n) ? v : al_vec_ref(vs, 4n)),
    ((i === 5n) ? v : al_vec_ref(vs, 5n)),
    ((i === 6n) ? v : al_vec_ref(vs, 6n)),
    ((i === 7n) ? v : al_vec_ref(vs, 7n)),
    ((i === 8n) ? v : al_vec_ref(vs, 8n)),
    ((i === 9n) ? v : al_vec_ref(vs, 9n)),
    ((i === 10n) ? v : al_vec_ref(vs, 10n))
  ];
}

/** Add each skipped read's `result -> reused result` pair to the refine/check substitution map. */
export function xaAirH2lVsMergeSubst(ks: unknown, cse: unknown, subst: unknown): unknown {
  if ((ks === null)) {
    return subst;
  } else {
    return xaAirH2lVsMergeSubst(tail(ks), cse, xaSbPut(head(ks), xaSbGetVal(head(ks), cse), subst));
  }
}

/** Finish lowering block `b`: remember its published headers for the blocks it dominates. */
export function xaAirH2lVsLeave(b: unknown, st: unknown): unknown {
  const vs = xaAirH2lStVs(st);
  if ((vs === null)) {
    return st;
  } else {
    return xaAirH2lStSetVs(st, xaAirH2lVsWith(vs, 3n, xaSbPut(b, al_vec_ref(vs, 2n), al_vec_ref(vs, 3n))));
  }
}

/**
 * Legalize one AIR-H function into AIR-L using module data kinds: seed kinds/substs, compute f64 box
 * elision, lower all blocks, and rebuild indices.
 */
export function xaAirH2lFnWithData(fn: unknown, dataMap: unknown): unknown {
  const fparams = xaAirFnParams(fn);
  const blocks = xaAirFnBlocks(fn);
  const nb = al_len(blocks);
  const valtbl = xaAirFnValtbl(fn);
  const blkidx = xaAirFnBlkidx(fn);
  const sr = xaAirH2lSeedBlks(blocks, 0n, nb, new Map(), xaAirH2lSeedParams(fparams, new Map()), null, new Map(), dataMap);
  const meta = xaAirH2lScanMeta(blocks, 0n, nb, head(sr), valtbl, new Map(), null, null, sym("none"));
  const escan = head(meta);
  const kmap1 = xaAirH2lPropMultiPred(blocks, nb, escan, xaAirH2lPropSinglePred(blocks, 1n, nb, head(escan), tail(escan), nth(1n, sr)));
  const hasReg = nth(1n, meta);
  const vsr = (
    (al_truthy(hasReg) || (al_len(tail(escan)) > 0n))
      ? null
      : xaAirH2lVsAnalyze(fn, head(sr), valtbl, dataMap, nth(2n, meta))
  );
  const subst0 = ((vsr === null) ? head(sr) : xaAirH2lVsMergeSubst(mapKeys(head(vsr)), head(vsr), head(sr)));
  const fsel = (
    al_truthy(hasReg)
      ? [new Map(), new Map(), null]
      : xaAirH2lFpSelect(blocks, nb, escan, kmap1, subst0, valtbl)
  );
  const conv0 = head(fsel);
  const bpm = nth(2n, fsel);
  const finfo = xaAirH2lF64Sites(reverse(nth(2n, sr)), valtbl, blocks, subst0, kmap1, new Map(), null, new Map());
  const pbox = nth(2n, finfo);
  const elideM = xaAirH2lF64ElideSet(blocks, nb, valtbl, subst0, kmap1, conv0, bpm, finfo);
  const st0a = xaAirH2lStSetElidebox(
    xaAirH2lStSetKinds(
      xaAirH2lMkSt(xaAirH2lReserveParams(fparams, valtbl), blkidx, subst0),
      kmap1,
      dataMap
    ),
    elideM
  );
  const lc = nth(3n, sr);
  const st0l = xaAirH2lStSetLocalf(st0a, ((al_len(lc) === 0n) ? lc : xaAirH2lLocalfPrune(blocks, 0n, nb, lc)));
  const st0v = (
    (vsr === null)
      ? st0l
      : xaAirH2lStSetVs(
        st0l,
        xaAirH2lVsWith(tail(vsr), 7n, xaAirH2lFuseBlocks(blocks, nb, blkidx, head(escan), tail(escan)))
      )
  );
  const st0b = (al_truthy(hasReg) ? xaAirH2lStSetTraptype(st0v, sym("no-share")) : st0v);
  const fpn = (
    (al_len(conv0) === 0n)
      ? null
      : xaAirH2lFpNames(mapKeys(conv0), nth(1n, fsel), new Map(), new Map(), st0b)
  );
  const fp = ((fpn === null) ? null : [head(head(fpn)), tail(head(fpn)), bpm]);
  const st0 = ((fpn === null) ? st0b : tail(fpn));
  const seed = ((al_len(pbox) === 0n) ? ((fp === null) ? new Map() : nth(1n, fp)) : ((fp === null) ? pbox : xaAirH2lMergeMaps(mapKeys(pbox), pbox, nth(1n, fp))));
  const st1 = xaAirH2lBlksLoop(blocks, 0n, nb, valtbl, fp, seed, st0);
  const tt = xaAirH2lStTraptype(st1);
  const st2 = (pairp(tt) ? xaAirH2lEmitSharedTrapBlks(tt, st1) : st1);
  const rawBlks = reverse(xaAirH2lStFblks(st2));
  const bi = xaAirLBuildBlksLoop(rawBlks, 0n, null, null, null, new Map(), null, 0n, new Map());
  return xaAirMkFn(
    xaAirFnName(fn),
    fparams,
    xaAirFnRets(fn),
    xaAirFnEffects(fn),
    xaAirFnCaps(fn),
    xaAirListToVec(nth(0n, bi)),
    nth(1n, bi),
    nth(2n, bi),
    nth(3n, bi),
    xaAirFnAttrs(fn)
  );
}

/** Legalize a standalone AIR-H function into AIR-L with an empty module data-kind map. */
export function xaAirH2lFn(fn: unknown): unknown {
  return xaAirH2lFnWithData(fn, new Map());
}

/** Legalize every function in a module from AIR-H to AIR-L in order. */
export function xaAirH2lFnsLoop(fns: unknown, dataMap: unknown, acc: unknown): unknown {
  if ((fns === null)) {
    return reverse(acc);
  } else {
    return xaAirH2lFnsLoop(tail(fns), dataMap, cons(xaAirH2lFnWithData(head(fns), dataMap), acc));
  }
}

/**
 * Legalize an entire AIR-H module into AIR-L and recompute exact interprocedural effect summaries on the
 * lowered functions.
 */
export function xaAirH2lMod(hmod: unknown): unknown {
  const dataMap = xaAirH2lBuildDataKinds(xaAirModData(hmod), new Map());
  const fns1 = xaAirH2lFnsLoop(xaAirModFuncs(hmod), dataMap, null);
  const privP = xaAirVHasAttrP(xaAirModAttrs(hmod), "privileged");
  const fns = xaAirLFixEffectsOpts(fns1, privP);
  return xaAirOk(xaAirMkMod(xaAirModName(hmod), xaAirModData(hmod), fns, xaAirModAttrs(hmod)));
}

/** Public API: lower module forms to AIR-H, verify, legalize to AIR-L, and verify the resulting AIR-L module. */
export function xaAirLowerToLModForms(modName: unknown, forms: unknown, topFnName: unknown): unknown {
  const hr = xaAirLowerModForms(modName, forms, topFnName);
  if (al_truthy(xaAirErrP(hr))) {
    return hr;
  } else {
    const hmod = tail(hr);
    const privP = xaAirVHasAttrP(xaAirModAttrs(hmod), "privileged");
    const vr1 = xaAirVerifyModOpts(hmod, privP);
    if ((head(vr1) === null)) {
      return xaAirErr(xaAirLJoinErrs(nth(1n, vr1), ""));
    } else {
      const lr = xaAirH2lMod(hmod);
      if (al_truthy(xaAirErrP(lr))) {
        return lr;
      } else {
        const lmod = tail(lr);
        const vr2 = xaAirVerifyModOpts(lmod, privP);
        if ((head(vr2) === null)) {
          return xaAirErr(xaAirLJoinErrs(nth(1n, vr2), ""));
        } else {
          return xaAirOk(lmod);
        }
      }
    }
  }
}

/** Public API: lower module forms to verified AIR-L using the default `xa_main` entry function name. */
export function xaAirLowerToLForms(modName: unknown, forms: unknown): unknown {
  return xaAirLowerToLModForms(modName, forms, "xa_main");
}

/** Public API: parse an ALIEN source string, lower and verify to AIR-L, and pretty-print as AIR text. */
export function xaAirLowerToLText(modName: unknown, src: unknown): unknown {
  if ((!stringp(src))) {
    return xaAirErr("air-lower: expected string source");
  } else {
    const forms = xaStdParseLisp(src);
    const lr = xaAirLowerToLForms(modName, forms);
    if (al_truthy(xaAirErrP(lr))) {
      return lr;
    } else {
      return xaAirOk(xaAirPrintMod(tail(lr)));
    }
  }
}

