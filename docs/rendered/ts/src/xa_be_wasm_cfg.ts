// [Alien pure view (ts) | 79 fns, 0 structs | 1 effectful]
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

/** Append unique elements of `xs` onto `acc` (preserving order of first appearance). */
// local
function xaBeWasmScfgUniq(xs: unknown, seen: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else if ((!((seen.get(head(xs)) ?? null) === null))) {
    return xaBeWasmScfgUniq(tail(xs), seen, acc);
  } else {
    return xaBeWasmScfgUniq(tail(xs), mapPut(seen, head(xs), true), cons(head(xs), acc));
  }
}

/** Build unique block-index successor map `bi -> (list succ-idx ...)` for blocks `i..nb-1`. */
// local
function xaBeWasmScfgSuccs(blks: unknown, i: unknown, nb: unknown, bidx: unknown, m: unknown): unknown {
  if ((i >= nb)) {
    return m;
  } else {
    const tm = xaAirBlkTerm(xaAirVBlkAt(blks, i));
    const s0 = ((tm === null) ? null : xaBeWasmNamesToIdx(xaBeWasmTermSuccs(tm), bidx, null));
    return xaBeWasmScfgSuccs(blks, al_wrap((i + 1n)), nb, bidx, mapPut(m, i, xaBeWasmScfgUniq(s0, new Map(), null)));
  }
}

/** Push unvisited children of `u` onto DFS stack and record active-stack back-edges `(u . v)`. */
// local
function xaBeWasmScfgDfsKids(u: unknown, kids: unknown, vis: unknown, onStk: unknown, pushRev: unknown, back: unknown): unknown {
  if ((kids === null)) {
    return cons(pushRev, back);
  } else {
    const v = head(kids);
    if ((!((onStk.get(v) ?? null) === null))) {
      return xaBeWasmScfgDfsKids(u, tail(kids), vis, onStk, pushRev, cons(cons(u, v), back));
    } else if (((vis.get(v) ?? null) === null)) {
      return xaBeWasmScfgDfsKids(u, tail(kids), vis, onStk, cons(cons(sym("enter"), v), pushRev), back);
    } else {
      return xaBeWasmScfgDfsKids(u, tail(kids), vis, onStk, pushRev, back);
    }
  }
}

/** Prepend reversed list `xs` onto `ys` (preserving original order of `xs` at front of `ys`). */
// local
function xaBeWasmScfgPushRev(xs: unknown, ys: unknown): unknown {
  if ((xs === null)) {
    return ys;
  } else {
    return xaBeWasmScfgPushRev(tail(xs), cons(head(xs), ys));
  }
}

/** Iterative DFS from block 0 producing `(list rpo vis back-edges)`. */
// local
function xaBeWasmScfgDfs(stk: unknown, succs: unknown, vis: unknown, onStk: unknown, rpo: unknown, back: unknown): unknown {
  if ((stk === null)) {
    return [rpo, vis, back];
  } else {
    const top = head(stk);
    const rem = tail(stk);
    const tag = head(top);
    const u = tail(top);
    if (al_eq(tag, sym("exit"))) {
      return xaBeWasmScfgDfs(rem, succs, vis, mapPut(onStk, u, null), cons(u, rpo), back);
    } else if ((!((vis.get(u) ?? null) === null))) {
      return xaBeWasmScfgDfs(rem, succs, vis, onStk, rpo, back);
    } else {
      const vis1 = mapPut(vis, u, true);
      const on1 = mapPut(onStk, u, true);
      const kr = xaBeWasmScfgDfsKids(u, (succs.get(u) ?? null), vis1, on1, null, back);
      const stk1 = xaBeWasmScfgPushRev(reverse(head(kr)), cons(cons(sym("exit"), u), rem));
      return xaBeWasmScfgDfs(stk1, succs, vis1, on1, rpo, tail(kr));
    }
  }
}

/** Map each reachable block index in `rpo` to its RPO number `0..nr-1`, returning the `orig-bi -> rpo-idx` map. */
// local
function xaBeWasmScfgRpoPos(rpo: unknown, i: unknown, m: unknown): unknown {
  if ((rpo === null)) {
    return m;
  } else {
    return xaBeWasmScfgRpoPos(tail(rpo), al_wrap((i + 1n)), mapPut(m, head(rpo), i));
  }
}

/** Remap a single successor list from original block indices to RPO indices. */
// local
function xaBeWasmScfgMapIdxs(xs: unknown, rpos: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const ri = (rpos.get(head(xs)) ?? null);
    return xaBeWasmScfgMapIdxs(tail(xs), rpos, ((ri === null) ? acc : cons(ri, acc)));
  }
}

/** Record RPO predecessor `u` onto every RPO successor in `vs` inside `rpreds`. */
// local
function xaBeWasmScfgAddPreds(u: unknown, vs: unknown, rpreds: unknown): unknown {
  if ((vs === null)) {
    return rpreds;
  } else {
    const v = head(vs);
    const cur = (rpreds.get(v) ?? null);
    return xaBeWasmScfgAddPreds(u, tail(vs), mapPut(rpreds, v, cons(u, ((cur === null) ? null : cur))));
  }
}

/** Populate RPO-indexed `rsuccs` and `rpreds` across `rpo` list from index `ri`. */
// local
function xaBeWasmScfgRgraph(rpo: unknown, ri: unknown, rpos: unknown, succs: unknown, rsuccs: unknown, rpreds: unknown): unknown {
  if ((rpo === null)) {
    return cons(rsuccs, rpreds);
  } else {
    const vs = xaBeWasmScfgMapIdxs((succs.get(head(rpo)) ?? null), rpos, null);
    return xaBeWasmScfgRgraph(tail(rpo), al_wrap((ri + 1n)), rpos, succs, mapPut(rsuccs, ri, vs), xaBeWasmScfgAddPreds(ri, vs, rpreds));
  }
}

/** Intersect two dominator tree paths in RPO indices (`a`, `b`) until they meet. */
// local
function xaBeWasmScfgDomInter(a: unknown, b: unknown, idom: unknown): unknown {
  if ((a === b)) {
    return a;
  } else if ((a > b)) {
    return xaBeWasmScfgDomInter((idom.get(a) ?? null), b, idom);
  } else {
    return xaBeWasmScfgDomInter(a, (idom.get(b) ?? null), idom);
  }
}

/** Compute candidate immediate dominator of RPO node `i` from its processed predecessors `ps`. */
// local
function xaBeWasmScfgIdomNode(ps: unknown, idom: unknown, cur: unknown): unknown {
  if ((ps === null)) {
    return cur;
  } else {
    const p = head(ps);
    if (((idom.get(p) ?? null) === null)) {
      return xaBeWasmScfgIdomNode(tail(ps), idom, cur);
    } else if ((cur === null)) {
      return xaBeWasmScfgIdomNode(tail(ps), idom, p);
    } else {
      return xaBeWasmScfgIdomNode(tail(ps), idom, xaBeWasmScfgDomInter(p, cur, idom));
    }
  }
}

/** One Cooper-Harvey-Kennedy sweep updating `idom` across RPO indices `1..nr-1`. */
// local
function xaBeWasmScfgIdomSweep(i: unknown, nr: unknown, rpreds: unknown, idom: unknown, changed: unknown): unknown {
  if ((i >= nr)) {
    return cons(idom, changed);
  } else {
    const ni = xaBeWasmScfgIdomNode((rpreds.get(i) ?? null), idom, null);
    const old = (idom.get(i) ?? null);
    const ch = (al_bool((!(ni === null))) && al_bool((!(al_equal(ni, old)))));
    return xaBeWasmScfgIdomSweep(al_wrap((i + 1n)), nr, rpreds, (al_truthy(ch) ? mapPut(idom, i, ni) : idom), (al_truthy(changed) ? changed : ch));
  }
}

/** Iterate dominator sweeps until fixed point. */
// local
function xaBeWasmScfgIdomFix(nr: unknown, rpreds: unknown, idom: unknown): unknown {
  const r = xaBeWasmScfgIdomSweep(1n, nr, rpreds, idom, null);
  if (al_truthy(tail(r))) {
    return xaBeWasmScfgIdomFix(nr, rpreds, head(r));
  } else {
    return head(r);
  }
}

/** True when RPO node `a` dominates RPO node `b` in dominator tree `idom`. */
// local
function xaBeWasmScfgDomP(a: unknown, b: unknown, idom: unknown): unknown {
  if ((a === b)) {
    return true;
  } else if (((b < a) || (b === 0n))) {
    return null;
  } else {
    return xaBeWasmScfgDomP(a, (idom.get(b) ?? null), idom);
  }
}

/** Verify reducibility: every DFS retreating edge `(u . v)` must have `v` dominating `u`. */
// local
function xaBeWasmScfgRedP(back: unknown, rpos: unknown, idom: unknown): unknown {
  if ((back === null)) {
    return true;
  } else if (al_truthy(xaBeWasmScfgDomP((rpos.get(tail(head(back))) ?? null), (rpos.get(head(head(back))) ?? null), idom))) {
    return xaBeWasmScfgRedP(tail(back), rpos, idom);
  } else {
    return null;
  }
}

/** Partition outgoing edges of RPO node `u` into DAG edges (`dsuccs`/`indeg`) and natural back-edges (`nbacks`). */
// local
function xaBeWasmScfgSplitU(u: unknown, vs: unknown, idom: unknown, dacc: unknown, indeg: unknown, nbacks: unknown): unknown {
  if ((vs === null)) {
    return [reverse(dacc), indeg, nbacks];
  } else {
    const v = head(vs);
    if (al_truthy(xaBeWasmScfgDomP(v, u, idom))) {
      return xaBeWasmScfgSplitU(u, tail(vs), idom, dacc, indeg, cons(cons(u, v), nbacks));
    } else {
      const c = (indeg.get(v) ?? null);
      return xaBeWasmScfgSplitU(u, tail(vs), idom, cons(v, dacc), mapPut(indeg, v, ((c === null) ? 1n : al_wrap((c + 1n)))), nbacks);
    }
  }
}

/** Partition all edges across RPO nodes `i..nr-1` into `(list dsuccs indeg nbacks)`. */
// local
function xaBeWasmScfgSplitEdges(i: unknown, nr: unknown, rsuccs: unknown, idom: unknown, dsuccs: unknown, indeg: unknown, nbacks: unknown): unknown {
  if ((i >= nr)) {
    return [dsuccs, indeg, nbacks];
  } else {
    const r = xaBeWasmScfgSplitU(i, (rsuccs.get(i) ?? null), idom, null, indeg, nbacks);
    return xaBeWasmScfgSplitEdges(al_wrap((i + 1n)), nr, rsuccs, idom, mapPut(dsuccs, i, nth(0n, r)), nth(1n, r), nth(2n, r));
  }
}

/** Backward BFS collecting all RPO nodes belonging to the natural loop of `(u -> h)` into `body`. */
// local
function xaBeWasmScfgLoopBfs(wl: unknown, rpreds: unknown, body: unknown): unknown {
  if ((wl === null)) {
    return body;
  } else {
    const ps = (rpreds.get(head(wl)) ?? null);
    return xaBeWasmScfgLoopBfsPs(ps, tail(wl), rpreds, body);
  }
}

/** Push unvisited predecessors `ps` onto backward BFS worklist `wl` and `body` set. */
// local
function xaBeWasmScfgLoopBfsPs(ps: unknown, wl: unknown, rpreds: unknown, body: unknown): unknown {
  if ((ps === null)) {
    return xaBeWasmScfgLoopBfs(wl, rpreds, body);
  } else {
    const p = head(ps);
    if (((body.get(p) ?? null) === null)) {
      return xaBeWasmScfgLoopBfsPs(tail(ps), cons(p, wl), rpreds, mapPut(body, p, true));
    } else {
      return xaBeWasmScfgLoopBfsPs(tail(ps), wl, rpreds, body);
    }
  }
}

/** Build natural loop body sets `loops[h]` for every natural back-edge `(u . h)` in `nbacks`. */
// local
function xaBeWasmScfgBuildLoops(nbacks: unknown, rpreds: unknown, loops: unknown): unknown {
  if ((nbacks === null)) {
    return loops;
  } else {
    const u = head(head(nbacks));
    const h = tail(head(nbacks));
    const cur = (() => {
      const b = (loops.get(h) ?? null);
      if ((b === null)) {
        return mapPut(new Map(), h, true);
      } else {
        return b;
      }
    })();
    const b1 = (((cur.get(u) ?? null) === null) ? xaBeWasmScfgLoopBfs([u], rpreds, mapPut(cur, u, true)) : cur);
    return xaBeWasmScfgBuildLoops(tail(nbacks), rpreds, mapPut(loops, h, b1));
  }
}

/** Find the innermost enclosing loop header `h != x` containing `x` (or -1 if top-level). */
// local
function xaBeWasmScfgParentOf(x: unknown, hs: unknown, loops: unknown, best: unknown, bestSz: unknown): unknown {
  if ((hs === null)) {
    return best;
  } else {
    const h = head(hs);
    const b = (loops.get(h) ?? null);
    const sz = al_len(b);
    if (((!(h === x)) && (!((b.get(x) ?? null) === null)) && (sz < bestSz))) {
      return xaBeWasmScfgParentOf(x, tail(hs), loops, h, sz);
    } else {
      return xaBeWasmScfgParentOf(x, tail(hs), loops, best, bestSz);
    }
  }
}

/** Map every RPO node `0..nr-1` to its innermost enclosing scope (`-1` or parent loop header). */
// local
function xaBeWasmScfgParents(i: unknown, nr: unknown, hs: unknown, loops: unknown, m: unknown): unknown {
  if ((i >= nr)) {
    return m;
  } else {
    return xaBeWasmScfgParents(al_wrap((i + 1n)), nr, hs, loops, mapPut(m, i, xaBeWasmScfgParentOf(i, hs, loops, -1n, 1000000000n)));
  }
}

/** Pick the best ready node from queue `rq`: defer cold dead-end blocks (`dsuccs == nil`), else smallest RPO index. */
// local
function xaBeWasmScfgPickBest(rq: unknown, cold: unknown, dsuccs: unknown, best: unknown): unknown {
  if ((rq === null)) {
    return best;
  } else {
    const x = head(rq);
    const xc = (al_bool((!((cold.get(x) ?? null) === null))) && al_bool(((dsuccs.get(x) ?? null) === null)));
    const bc = (
      (best === null)
        ? true
        : (
          al_bool((!((cold.get(best) ?? null) === null))) &&
          al_bool(((dsuccs.get(best) ?? null) === null))
        )
    );
    const better = (
      (best === null)
        ? true
        : al_or(((!al_truthy(xc)) ? bc : null), () => (al_eq(xc, bc) && al_bool((x < best))))
    );
    return xaBeWasmScfgPickBest(tail(rq), cold, dsuccs, (al_truthy(better) ? x : best));
  }
}

/** Remove element `target` from list `xs`. */
// local
function xaBeWasmScfgDel(xs: unknown, target: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else if ((head(xs) === target)) {
    return xaBeWasmScfgPushRev(acc, tail(xs));
  } else {
    return xaBeWasmScfgDel(tail(xs), target, cons(head(xs), acc));
  }
}

/** Decrement DAG in-degrees of `vs` and enqueue newly zero-in-degree nodes into their scope's ready queue. */
// local
function xaBeWasmScfgRelease(vs: unknown, indeg: unknown, ready: unknown, parents: unknown): unknown {
  if ((vs === null)) {
    return cons(indeg, ready);
  } else {
    const v = head(vs);
    const d = al_wrap(((indeg.get(v) ?? null) - 1n));
    const ind1 = mapPut(indeg, v, d);
    if ((d === 0n)) {
      const sc = (parents.get(v) ?? null);
      const rq = (ready.get(sc) ?? null);
      return xaBeWasmScfgRelease(tail(vs), ind1, mapPut(ready, sc, cons(v, ((rq === null) ? null : rq))), parents);
    } else {
      return xaBeWasmScfgRelease(tail(vs), ind1, ready, parents);
    }
  }
}

/** Scope-respecting Kahn topological sort emitting every natural loop contiguously: `(list ord lstart lend)`. */
// local
function xaBeWasmScfgKahn(active: unknown, ready: unknown, indeg: unknown, dsuccs: unknown, loops: unknown, parents: unknown, cold: unknown, pos: unknown, emitted: unknown, lstart: unknown, lend: unknown): unknown {
  if ((active === null)) {
    return [reverse(emitted), lstart, lend];
  } else {
    const sc = head(active);
    const rq = (ready.get(sc) ?? null);
    if ((rq === null)) {
      return xaBeWasmScfgKahn(tail(active), ready, indeg, dsuccs, loops, parents, cold, pos, emitted, lstart, ((sc >= 0n) ? mapPut(lend, sc, al_wrap((pos - 1n))) : lend));
    } else {
      const u = xaBeWasmScfgPickBest(rq, cold, dsuccs, null);
      const rdy0 = mapPut(ready, sc, xaBeWasmScfgDel(rq, u, null));
      const rel = xaBeWasmScfgRelease((dsuccs.get(u) ?? null), indeg, rdy0, parents);
      const isHdr = al_bool((!((loops.get(u) ?? null) === null)));
      return xaBeWasmScfgKahn((al_truthy(isHdr) ? cons(u, active) : active), tail(rel), head(rel), dsuccs, loops, parents, cold, al_wrap((pos + 1n)), cons(u, emitted), (al_truthy(isHdr) ? mapPut(lstart, u, pos) : lstart), lend);
    }
  }
}

/** Map RPO indices `0..nr-1` to whether the corresponding original block carries `(attrs cold)`. */
// local
function xaBeWasmScfgColdMap(rpo: unknown, ri: unknown, blks: unknown, m: unknown): unknown {
  if ((rpo === null)) {
    return m;
  } else {
    const b = xaAirVBlkAt(blks, head(rpo));
    return xaBeWasmScfgColdMap(tail(rpo), al_wrap((ri + 1n)), blks, (al_truthy(xaAirVHasAttrP(xaAirBlkAttrs(b), "cold")) ? mapPut(m, ri, true) : m));
  }
}

/** Build reordered block list from Kahn RPO order `ord` and RPO-to-orig vector `rpo-vec`. */
// local
function xaBeWasmScfgReorderBlks(ord: unknown, rpoVec: unknown, blks: unknown, acc: unknown): unknown {
  if ((ord === null)) {
    return xaAirListToVec(reverse(acc));
  } else {
    return xaBeWasmScfgReorderBlks(tail(ord), rpoVec, blks, cons(xaAirVBlkAt(blks, al_vec_ref(rpoVec, head(ord))), acc));
  }
}

/** Translate `lstart`/`lend` from RPO header keys to new emitted positions `new-pos -> new-end`. */
// local
function xaBeWasmScfgRemapLoops(hs: unknown, lstart: unknown, lend: unknown, m: unknown): unknown {
  if ((hs === null)) {
    return m;
  } else {
    const h = head(hs);
    const s = (lstart.get(h) ?? null);
    const e = (lend.get(h) ?? null);
    return xaBeWasmScfgRemapLoops(tail(hs), lstart, lend, (((s === null) || (e === null)) ? m : mapPut(m, s, e)));
  }
}

/** Certify every edge `u -> v` of `blks1` is either strictly forward (`v > u`) or a back-edge inside `[v, lend[v]]`. */
// local
function xaBeWasmScfgCertVs(u: unknown, vs: unknown, lend: unknown): unknown {
  if ((vs === null)) {
    return true;
  } else if ((head(vs) > u)) {
    return xaBeWasmScfgCertVs(u, tail(vs), lend);
  } else if (al_truthy((() => {
    const e = (lend.get(head(vs)) ?? null);
    return (al_bool((!(e === null))) && al_bool((u <= e)));
  })())) {
    return xaBeWasmScfgCertVs(u, tail(vs), lend);
  } else {
    return null;
  }
}

/** Certify all blocks `i..nr-1` in `blks1` satisfy the structured edge invariant. */
// local
function xaBeWasmScfgCertEdges(i: unknown, nr: unknown, succs1: unknown, lend: unknown): unknown {
  if ((i >= nr)) {
    return true;
  } else if (al_truthy(xaBeWasmScfgCertVs(i, (succs1.get(i) ?? null), lend))) {
    return xaBeWasmScfgCertEdges(al_wrap((i + 1n)), nr, succs1, lend);
  } else {
    return null;
  }
}

/** Certify loop intervals `lend` are pairwise disjoint or strictly nested (`h1 < h2` -> `e1 < h2` or `e2 <= e1`). */
// local
function xaBeWasmScfgCertPair(h1: unknown, e1: unknown, hs: unknown, lend: unknown): unknown {
  if ((hs === null)) {
    return true;
  } else {
    const h2 = head(hs);
    const e2 = (lend.get(h2) ?? null);
    const ok = ((h1 === h2) ? true : ((h1 < h2) ? (al_bool((e1 < h2)) || al_bool((e2 <= e1))) : (al_bool((e2 < h1)) || al_bool((e1 <= e2)))));
    if (al_truthy(ok)) {
      return xaBeWasmScfgCertPair(h1, e1, tail(hs), lend);
    } else {
      return null;
    }
  }
}

/** Certify all loop intervals in `hs` are properly nested. */
// local
function xaBeWasmScfgCertLoops(hs: unknown, allHs: unknown, lend: unknown): unknown {
  if ((hs === null)) {
    return true;
  } else if (al_truthy(xaBeWasmScfgCertPair(head(hs), (lend.get(head(hs)) ?? null), allHs, lend))) {
    return xaBeWasmScfgCertLoops(tail(hs), allHs, lend);
  } else {
    return null;
  }
}

/** Mark forward targets `j >= min-j` in `blks1` needing a structured `(block` label, skipping inlined diamond joins. */
// local
function xaBeWasmScfgMarkVs(vs: unknown, minJ: unknown, skipJ: unknown, m: unknown): unknown {
  if ((vs === null)) {
    return m;
  } else {
    const v = head(vs);
    return xaBeWasmScfgMarkVs(tail(vs), minJ, skipJ, (((v >= minJ) && (!(al_equal(v, skipJ)))) ? mapPut(m, v, true) : m));
  }
}

/** Collect all forward label targets across blocks `i..nr-1` of `blks1`. */
// local
function xaBeWasmScfgNeedLbls(blks1: unknown, succs1: unknown, inlif: unknown, i: unknown, nr: unknown, m: unknown): unknown {
  if ((i >= nr)) {
    return m;
  } else {
    const tm = xaAirBlkTerm(xaAirVBlkAt(blks1, i));
    const minJ = (
      ((!(tm === null)) && al_equal(al_str(xaAirTermOp(tm)), "switch"))
        ? al_wrap((i + 1n))
        : al_wrap((i + 2n))
    );
    const il = (inlif.get(i) ?? null);
    const skipJ = ((il === null) ? null : nth(1n, il));
    return xaBeWasmScfgNeedLbls(blks1, succs1, inlif, al_wrap((i + 1n)), nr, xaBeWasmScfgMarkVs((succs1.get(i) ?? null), minJ, skipJ, m));
  }
}

/** Build a set of block indices that are the closing end of any loop in `lend`. */
// local
function xaBeWasmScfgEndSet(hs: unknown, lend: unknown, m: unknown): unknown {
  if ((hs === null)) {
    return m;
  } else {
    return xaBeWasmScfgEndSet(tail(hs), lend, mapPut(m, (lend.get(head(hs)) ?? null), true));
  }
}

/** True when `mid`'s terminator can be emitted cleanly inline inside `(if 64 ... end)` falling through to `join`. */
// local
function xaBeWasmScfgInlifTmOkP(tm: unknown, bidx1: unknown, mid: unknown, join: unknown): unknown {
  if ((tm === null)) {
    return null;
  } else {
    const op = al_str(xaAirTermOp(tm));
    const args = xaAirTermArgs(tm);
    if ((al_equal(op, "trap") || al_equal(op, "ret") || al_equal(op, "unreachable"))) {
      return true;
    } else if (al_equal(op, "jump")) {
      return al_bool(((bidx1.get(xaAirVOpArg1(head(args))) ?? null) === join));
    } else if (al_equal(op, "br")) {
      const bt = nth(1n, args);
      const bf = nth(2n, args);
      const ti = (bidx1.get(xaAirVOpArg1(bt)) ?? null);
      const fi = (bidx1.get(xaAirVOpArg1(bf)) ?? null);
      return (
        (
          al_bool((ti === join)) &&
          (
            al_bool((!(fi === join))) &&
            (al_bool((!(fi === mid))) && al_bool((xaAirVOpArg2(bf) === null)))
          )
        ) ||
        (
          al_bool((fi === join)) &&
          (
            al_bool((!(ti === join))) &&
            (al_bool((!(ti === mid))) && al_bool((xaAirVOpArg2(bt) === null)))
          )
        )
      );
    } else {
      return null;
    }
  }
}

/** Detect 1-block acyclic `if` diamonds `(bi, mid=bi+1, join=bi+2)` eligible for inline `(if 64 ... end)` emission. */
// local
function xaBeWasmScfgInlifScan(blks1: unknown, bidx1: unknown, preds1: unknown, lend: unknown, ends: unknown, i: unknown, nr: unknown, inlif: unknown, skip: unknown): unknown {
  if ((al_wrap((i + 2n)) >= nr)) {
    return cons(inlif, skip);
  } else if ((!((skip.get(i) ?? null) === null))) {
    return xaBeWasmScfgInlifScan(blks1, bidx1, preds1, lend, ends, al_wrap((i + 1n)), nr, inlif, skip);
  } else {
    const bi = i;
    const mid = al_wrap((i + 1n));
    const join = al_wrap((i + 2n));
    const tm = xaAirBlkTerm(xaAirVBlkAt(blks1, bi));
    const ok0 = (
      (!(tm === null))
        ? (
          al_equal(al_str(xaAirTermOp(tm)), "br")
            ? (
              al_equal((preds1.get(mid) ?? null), [bi])
                ? (
                  (xaAirBlkParams(xaAirVBlkAt(blks1, mid)) === null)
                    ? (
                      ((lend.get(mid) ?? null) === null)
                        ? (
                          ((lend.get(join) ?? null) === null)
                            ? (
                              ((ends.get(bi) ?? null) === null)
                                ? (
                                  ((ends.get(mid) ?? null) === null)
                                    ? xaBeWasmScfgInlifTmOkP(xaAirBlkTerm(xaAirVBlkAt(blks1, mid)), bidx1, mid, join)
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
    if ((!al_truthy(ok0))) {
      return xaBeWasmScfgInlifScan(blks1, bidx1, preds1, lend, ends, al_wrap((i + 1n)), nr, inlif, skip);
    } else {
      const args = xaAirTermArgs(tm);
      const bt = nth(1n, args);
      const bf = nth(2n, args);
      const ti = (bidx1.get(xaAirVOpArg1(bt)) ?? null);
      const fi = (bidx1.get(xaAirVOpArg1(bf)) ?? null);
      const case1 = (al_bool((ti === join)) && (al_bool((fi === mid)) && al_bool((xaAirVOpArg2(bf) === null))));
      const case2 = (al_bool((fi === join)) && (al_bool((ti === mid)) && al_bool((xaAirVOpArg2(bt) === null))));
      if ((al_truthy(case1) || al_truthy(case2))) {
        const ej = (al_truthy(case1) ? bt : bf);
        const invP = case1;
        return xaBeWasmScfgInlifScan(blks1, bidx1, preds1, lend, ends, al_wrap((i + 2n)), nr, mapPut(inlif, bi, [mid, join, ej, invP]), mapPut(skip, mid, true));
      } else {
        return xaBeWasmScfgInlifScan(blks1, bidx1, preds1, lend, ends, al_wrap((i + 1n)), nr, inlif, skip);
      }
    }
  }
}

/** Build `(cons inlif inlif-skip)` map of inlineable 1-block acyclic `if` diamonds for `blks1`. */
// local
function xaBeWasmScfgInlifPlan(blks1: unknown, bidx1: unknown, succs1: unknown, lend: unknown, nr: unknown): unknown {
  const preds1 = xaBeWasmScfgPredsFromSuccs(0n, nr, succs1, new Map());
  const ends = xaBeWasmScfgEndSet(mapKeys(lend), lend, new Map());
  return xaBeWasmScfgInlifScan(blks1, bidx1, preds1, lend, ends, 0n, nr, new Map(), new Map());
}

/** Build predecessor map `preds[v]` from successor map `succs[i]` across `i..nr-1`. */
// local
function xaBeWasmScfgPredsFromSuccs(i: unknown, nr: unknown, succs: unknown, preds: unknown): unknown {
  if ((i >= nr)) {
    return preds;
  } else {
    return xaBeWasmScfgPredsFromSuccs(al_wrap((i + 1n)), nr, succs, xaBeWasmScfgAddPreds(i, (succs.get(i) ?? null), preds));
  }
}

/** Emit the terminator of an inlined `mid` block inside `(if 64 ... end)` at nesting offset `d = 1`, falling out to `join`. */
// local
function xaBeWasmScfgEmitMidTerm(tm: unknown, mid: unknown, join: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  const op = al_str(xaAirTermOp(tm));
  const args = xaAirTermArgs(tm);
  if (al_equal(op, "jump")) {
    return xaBeWasmEdgeCopy(head(args), join, fx_2, mc, acc);
  } else if (al_equal(op, "br")) {
    const c0 = nth(0n, args);
    const bt = nth(1n, args);
    const bf = nth(2n, args);
    const ti = xaBeWasmEdgeIdx(bt, fx_2);
    const other = ((ti === join) ? bf : bt);
    const jedge = ((ti === join) ? bt : bf);
    const r0 = xaBeWasmPushBrCond(c0, al_bool((ti === join)), fx_2, mc, acc);
    const a1 = xaBeWasmBrif(other, mid, 1n, fx_2, head(r0));
    return xaBeWasmEdgeCopy(jedge, join, fx_2, tail(r0), a1);
  } else {
    return xaBeWasmLowerTerm(tm, mid, fx_2, mc, acc);
  }
}

/** Emit block `bi` together with its inlined single-pred `mid = bi + 1` diamond inside `(if 64 ... end)`. */
// local
function xaBeWasmScfgEmitInlif(blks: unknown, bi: unknown, il: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  const mid = nth(0n, il);
  const join = nth(1n, il);
  const ej = nth(2n, il);
  const invP = nth(3n, il);
  const b0 = xaAirVBlkAt(blks, bi);
  const i0 = xaAirBlkInsts(b0);
  const r0 = xaBeWasmEmitInsts(i0, 0n, xaAirVNinsts(i0), bi, fx_2, mc, acc);
  const r1 = xaBeWasmEdgeCopy(ej, join, fx_2, tail(r0), head(r0));
  const c0 = nth(0n, xaAirTermArgs(xaAirBlkTerm(b0)));
  const r2 = xaBeWasmPushBrCond(c0, invP, fx_2, tail(r1), head(r1));
  const bm = xaAirVBlkAt(blks, mid);
  const im = xaAirBlkInsts(bm);
  const r3 = xaBeWasmEmitInsts(
    im,
    0n,
    xaAirVNinsts(im),
    mid,
    mapPut(fx_2, "cur-bi", mid),
    tail(r2),
    xaObjWasmIf(64n, head(r2))
  );
  const r4 = xaBeWasmScfgEmitMidTerm(xaAirBlkTerm(bm), mid, join, mapPut(fx_2, "cur-bi", mid), tail(r3), head(r3));
  return cons(xaObjWasmEnd(head(r4)), tail(r4));
}

/** Find largest loop header `h < t` with `t <= lend[h]`, or `-1` if `t` belongs to root scope. */
// local
function xaBeWasmScfgOwner(t0: unknown, hs: unknown, lend: unknown, best: unknown): unknown {
  if ((hs === null)) {
    return best;
  } else {
    const h = head(hs);
    const e = (lend.get(h) ?? null);
    return xaBeWasmScfgOwner(t0, tail(hs), lend, (((h < t0) && (t0 <= e) && (h > best)) ? h : best));
  }
}

/** Insert integer `x` into descending-sorted list `xs`. */
// local
function xaBeWasmScfgInsDesc(x: unknown, xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return xaBeWasmScfgPushRev(acc, [x]);
  } else if ((x > head(xs))) {
    return xaBeWasmScfgPushRev(acc, cons(x, xs));
  } else {
    return xaBeWasmScfgInsDesc(x, tail(xs), cons(head(xs), acc));
  }
}

/** Group forward target blocks `ts` into `scope-targets[owner]`, sorted descending (largest opened outermost). */
// local
function xaBeWasmScfgScopeTgts(ts: unknown, hs: unknown, lend: unknown, m: unknown): unknown {
  if ((ts === null)) {
    return m;
  } else {
    const t0 = head(ts);
    const ow = xaBeWasmScfgOwner(t0, hs, lend, -1n);
    const cur = (() => {
      const c = (m.get(ow) ?? null);
      if ((c === null)) {
        return null;
      } else {
        return c;
      }
    })();
    return xaBeWasmScfgScopeTgts(tail(ts), hs, lend, mapPut(m, ow, xaBeWasmScfgInsDesc(t0, cur, null)));
  }
}

/** Mark all non-cold blocks inside any loop `[h, lend[h]]` into `m`. */
// local
function xaBeWasmScfgInLoopRange(i: unknown, e: unknown, blks1: unknown, m: unknown): unknown {
  if ((i > e)) {
    return m;
  } else {
    const b = xaAirVBlkAt(blks1, i);
    return xaBeWasmScfgInLoopRange(al_wrap((i + 1n)), e, blks1, (al_truthy(xaAirVHasAttrP(xaAirBlkAttrs(b), "cold")) ? m : mapPut(m, i, true)));
  }
}

/** Build set of non-cold loop blocks across all loop headers `hs`. */
// local
function xaBeWasmScfgInLoops(hs: unknown, lend: unknown, blks1: unknown, m: unknown): unknown {
  if ((hs === null)) {
    return m;
  } else {
    return xaBeWasmScfgInLoops(tail(hs), lend, blks1, xaBeWasmScfgInLoopRange(head(hs), (lend.get(head(hs)) ?? null), blks1, m));
  }
}

/** Plan reducible structured CFG for `blks`: returns `(list blks1 lend need-lbl scope-tgts in-loop-blks)` or `nil`. */
export function xaBeWasmScfgPlan(blks: unknown, nb: unknown, hasHnd: unknown): unknown {
  if ((al_truthy(hasHnd) || (nb <= 0n))) {
    return null;
  } else {
    const bidx0 = xaBeWasmBidxLoop(blks, 0n, nb, new Map());
    const succs0 = xaBeWasmScfgSuccs(blks, 0n, nb, bidx0, new Map());
    const dr = xaBeWasmScfgDfs([cons(sym("enter"), 0n)], succs0, new Map(), new Map(), null, null);
    const rpo = nth(0n, dr);
    const nr = xaListLen(rpo);
    const rpos = xaBeWasmScfgRpoPos(rpo, 0n, new Map());
    const rg = xaBeWasmScfgRgraph(rpo, 0n, rpos, succs0, new Map(), new Map());
    const idom = xaBeWasmScfgIdomFix(nr, tail(rg), mapPut(new Map(), 0n, 0n));
    if ((!(al_truthy(xaBeWasmScfgRedP(nth(2n, dr), rpos, idom))))) {
      return null;
    } else {
      const sp = xaBeWasmScfgSplitEdges(0n, nr, head(rg), idom, new Map(), new Map(), null);
      const loops = xaBeWasmScfgBuildLoops(nth(2n, sp), tail(rg), new Map());
      const hs = mapKeys(loops);
      const parents = xaBeWasmScfgParents(0n, nr, hs, loops, new Map());
      const cold = xaBeWasmScfgColdMap(rpo, 0n, blks, new Map());
      const kr = xaBeWasmScfgKahn([-1n], mapPut(new Map(), -1n, [0n]), nth(1n, sp), nth(0n, sp), loops, parents, cold, 0n, null, new Map(), new Map());
      const ord = nth(0n, kr);
      if ((!((xaListLen(ord) === nr) && pairp(ord) && (head(ord) === 0n)))) {
        return null;
      } else {
        const blks1 = xaBeWasmScfgReorderBlks(ord, xaAirListToVec(rpo), blks, null);
        const lend = xaBeWasmScfgRemapLoops(hs, nth(1n, kr), nth(2n, kr), new Map());
        const bidx1 = xaBeWasmBidxLoop(blks1, 0n, nr, new Map());
        const succs1 = xaBeWasmScfgSuccs(blks1, 0n, nr, bidx1, new Map());
        const lhs = mapKeys(lend);
        if ((al_truthy(xaBeWasmScfgCertEdges(0n, nr, succs1, lend)) &&
          al_truthy(xaBeWasmScfgCertLoops(lhs, lhs, lend)))) {
          const ilp = xaBeWasmScfgInlifPlan(blks1, bidx1, succs1, lend, nr);
          const nlbl = xaBeWasmScfgNeedLbls(blks1, succs1, head(ilp), 0n, nr, new Map());
          const stgts = xaBeWasmScfgScopeTgts(mapKeys(nlbl), lhs, lend, new Map());
          const ilb = xaBeWasmScfgInLoops(lhs, lend, blks1, new Map());
          return [blks1, lend, nlbl, stgts, ilb, head(ilp), tail(ilp)];
        } else {
          return null;
        }
      }
    }
  }
}

/** Look up Wasm branch depth of `(cons kind target)` on label stack `lstack`, adding nesting offset `d`. */
export function xaBeWasmScfgDepth(kind: unknown, target: unknown, d: unknown, lstack: unknown): unknown {
  if ((lstack === null)) {
    throw new Error(("xa-be-wasm: missing structured label " + al_str(target)));
  } else if ((al_eq(head(head(lstack)), kind) && (tail(head(lstack)) === target))) {
    return d;
  } else {
    return xaBeWasmScfgDepth(kind, target, al_wrap((d + 1n)), tail(lstack));
  }
}

/** Open `(block 64)` for each target in `ts` (already descending), pushing `(cons 'blk t)` onto `lstack`. */
// local
function xaBeWasmScfgOpenBlks(ts: unknown, lstack: unknown, acc: unknown): unknown {
  if ((ts === null)) {
    return cons(lstack, acc);
  } else {
    return xaBeWasmScfgOpenBlks(tail(ts), cons(cons(sym("blk"), head(ts)), lstack), xaObjWasmBlock(64n, acc));
  }
}

/** Close any loops on top of `lstack` whose `lend` equals `bi`. */
// local
function xaBeWasmScfgCloseLoops(bi: unknown, lend: unknown, lstack: unknown, acc: unknown): unknown {
  if ((pairp(lstack) &&
    al_eq(head(head(lstack)), sym("loop")) &&
    ((lend.get(tail(head(lstack))) ?? null) === bi))) {
    return xaBeWasmScfgCloseLoops(bi, lend, tail(lstack), xaObjWasmEnd(acc));
  } else {
    return cons(lstack, acc);
  }
}

/** Emit blocks `bi..nb-1` of a certified structured CFG, maintaining exact Wasm label stack `lstack`. */
// local
function xaBeWasmScfgEmitBlks(blks: unknown, bi: unknown, nb: unknown, lend: unknown, nlbl: unknown, stgts: unknown, inlif: unknown, iskip: unknown, lstack: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  if ((bi >= nb)) {
    if ((lstack === null)) {
      return cons(acc, mc);
    } else {
      throw new Error("xa-be-wasm: unclosed structured CFG labels at end of function");
    }
  } else if ((!((iskip.get(bi) ?? null) === null))) {
    return xaBeWasmScfgEmitBlks(blks, al_wrap((bi + 1n)), nb, lend, nlbl, stgts, inlif, iskip, lstack, fx_2, mc, acc);
  } else {
    const closeB = (
      pairp(lstack) &&
      (al_eq(head(head(lstack)), sym("blk")) && al_bool((tail(head(lstack)) === bi)))
    );
    const _chk = (
      ((!((nlbl.get(bi) ?? null) === null)) && (!al_truthy(closeB)))
        ? (() => { throw new Error("xa-be-wasm: misaligned structured block label"); })()
        : true
    );
    const ls1 = (al_truthy(closeB) ? tail(lstack) : lstack);
    const a1 = (al_truthy(closeB) ? xaObjWasmEnd(acc) : acc);
    const isLp = al_bool((!((lend.get(bi) ?? null) === null)));
    const ls2 = (al_truthy(isLp) ? cons(cons(sym("loop"), bi), ls1) : ls1);
    const a2 = (al_truthy(isLp) ? xaObjWasmLoop(64n, a1) : a1);
    const opn = (al_truthy(isLp) ? xaBeWasmScfgOpenBlks((stgts.get(bi) ?? null), ls2, a2) : cons(ls2, a2));
    const fx1 = mapPut(mapPut(fx_2, "lstack", head(opn)), "cur-bi", bi);
    const il = (inlif.get(bi) ?? null);
    const r = (
      (il === null)
        ? xaBeWasmEmitBlk(xaAirVBlkAt(blks, bi), bi, fx1, mc, tail(opn))
        : xaBeWasmScfgEmitInlif(blks, bi, il, fx1, mc, tail(opn))
    );
    const cl = xaBeWasmScfgCloseLoops(bi, lend, head(opn), head(r));
    return xaBeWasmScfgEmitBlks(blks, al_wrap((bi + 1n)), nb, lend, nlbl, stgts, inlif, iskip, head(cl), fx_2, tail(r), tail(cl));
  }
}

/** Emit a function body using its certified reducible structured CFG plan (zero `$tpc`, zero `br_table`). */
export function xaBeWasmScfgEmitBody(fn: unknown, fx_2: unknown, mc: unknown): unknown {
  const scfg = (fx_2.get("scfg") ?? null);
  const blks = nth(0n, scfg);
  const lend = nth(1n, scfg);
  const nlbl = nth(2n, scfg);
  const stgts = nth(3n, scfg);
  const inlif = nth(5n, scfg);
  const iskip = nth(6n, scfg);
  const a0 = xaBeWasmInitSlotParams(fn, fx_2, xaBeWasmPro(fx_2, mc, xaBeWasmAllocPro(xaAirFnName(fn), mc, null)));
  const a0b = (
    al_truthy((fx_2.get("use-tlim8") ?? null))
      ? xaObjWasmLocalSet((fx_2.get("tlim8") ?? null), xaObjWasmGlobalGet(xaBeWasmGLim(8n), a0))
      : a0
  );
  const opn = xaBeWasmScfgOpenBlks((stgts.get(-1n) ?? null), null, a0b);
  const r = xaBeWasmScfgEmitBlks(blks, 0n, (fx_2.get("nb") ?? null), lend, nlbl, stgts, inlif, iskip, head(opn), fx_2, mc, tail(opn));
  return cons(xaObjWasmUnreachable(head(r)), tail(r));
}

/** AIR fixture testing 2-deep nested natural loops, phi-swap diamonds, and 2-entry irreducible CFG fallback. */
// local
function xaBeWasmScfgFixture(): unknown {
  return [
    sym("air-module"),
    sym("wasmscfg"),
    [
      sym("func"),
      sym("nested2"),
      [[sym("n"), sym("i64")], [sym("m"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), [sym("effects"), sym("div")], [sym("caps")]],
      [
        sym("block"),
        sym("entry"),
        [[sym("n"), sym("i64")], [sym("m"), sym("i64")]],
        [sym("jump"), [sym("outer"), [sym("i"), 0n], [sym("i"), 0n]]]
      ],
      [
        sym("block"),
        sym("outer"),
        [[sym("i"), sym("i64")], [sym("acc"), sym("i64")]],
        [sym("="), [sym("co"), sym("b1")], [sym("l.lt"), sym("i"), sym("n")]],
        [sym("br"), sym("co"), [sym("inner"), [sym("i"), 0n], sym("acc")], [sym("done"), sym("acc")]]
      ],
      [
        sym("block"),
        sym("inner"),
        [[sym("j"), sym("i64")], [sym("s"), sym("i64")]],
        [sym("="), [sym("ci"), sym("b1")], [sym("l.lt"), sym("j"), sym("m")]],
        [sym("br"), sym("ci"), sym("step"), sym("next")]
      ],
      [
        sym("block"),
        sym("step"),
        null,
        [sym("="), [sym("p"), sym("i64")], [sym("l.mul"), sym("i"), sym("j")]],
        [sym("="), [sym("s1"), sym("i64")], [sym("l.add"), sym("s"), sym("p")]],
        [sym("="), [sym("j1"), sym("i64")], [sym("l.add"), sym("j"), [sym("i"), 1n]]],
        [sym("jump"), [sym("inner"), sym("j1"), sym("s1")]]
      ],
      [
        sym("block"),
        sym("next"),
        null,
        [sym("="), [sym("i1"), sym("i64")], [sym("l.add"), sym("i"), [sym("i"), 1n]]],
        [sym("jump"), [sym("outer"), sym("i1"), sym("s")]]
      ],
      [sym("block"), sym("done"), [[sym("r"), sym("i64")]], [sym("ret"), sym("r")]]
    ],
    [
      sym("func"),
      sym("irred"),
      [[sym("c"), sym("b1")], [sym("n"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), [sym("effects"), sym("div")], [sym("caps")]],
      [
        sym("block"),
        sym("entry"),
        [[sym("c"), sym("b1")], [sym("n"), sym("i64")]],
        [sym("br"), sym("c"), [sym("ba"), sym("n"), [sym("i"), 1n]], [sym("bb"), sym("n"), [sym("i"), 2n]]]
      ],
      [
        sym("block"),
        sym("ba"),
        [[sym("ka"), sym("i64")], [sym("sa"), sym("i64")]],
        [sym("="), [sym("da"), sym("b1")], [sym("l.le"), sym("ka"), [sym("i"), 0n]]],
        [sym("="), [sym("ka1"), sym("i64")], [sym("l.sub"), sym("ka"), [sym("i"), 1n]]],
        [sym("="), [sym("sa1"), sym("i64")], [sym("l.add"), sym("sa"), [sym("i"), 10n]]],
        [sym("br"), sym("da"), [sym("exit"), sym("sa")], [sym("bb"), sym("ka1"), sym("sa1")]]
      ],
      [
        sym("block"),
        sym("bb"),
        [[sym("kb"), sym("i64")], [sym("sb"), sym("i64")]],
        [sym("="), [sym("db"), sym("b1")], [sym("l.le"), sym("kb"), [sym("i"), 0n]]],
        [sym("="), [sym("kb1"), sym("i64")], [sym("l.sub"), sym("kb"), [sym("i"), 1n]]],
        [sym("="), [sym("sb1"), sym("i64")], [sym("l.add"), sym("sb"), [sym("i"), 3n]]],
        [sym("br"), sym("db"), [sym("exit"), sym("sb")], [sym("ba"), sym("kb1"), sym("sb1")]]
      ],
      [sym("block"), sym("exit"), [[sym("r"), sym("i64")]], [sym("ret"), sym("r")]]
    ],
    [
      sym("func"),
      sym("phi_swap"),
      [[sym("n"), sym("i64")], [sym("a"), sym("i64")], [sym("b"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), [sym("effects"), sym("div")], [sym("caps")]],
      [
        sym("block"),
        sym("entry"),
        [[sym("n"), sym("i64")], [sym("a"), sym("i64")], [sym("b"), sym("i64")]],
        [sym("jump"), [sym("hdr"), sym("n"), sym("a"), sym("b")]]
      ],
      [
        sym("block"),
        sym("hdr"),
        [[sym("k"), sym("i64")], [sym("x"), sym("i64")], [sym("y"), sym("i64")]],
        [sym("="), [sym("z"), sym("b1")], [sym("l.le"), sym("k"), [sym("i"), 0n]]],
        [sym("br"), sym("z"), sym("done"), sym("step")]
      ],
      [
        sym("block"),
        sym("step"),
        null,
        [sym("="), [sym("k1"), sym("i64")], [sym("l.sub"), sym("k"), [sym("i"), 1n]]],
        [sym("="), [sym("ny"), sym("i64")], [sym("l.add"), sym("x"), sym("y")]],
        [sym("jump"), [sym("hdr"), sym("k1"), sym("y"), sym("ny")]]
      ],
      [sym("block"), sym("done"), null, [sym("ret"), sym("x")]]
    ]
  ];
}

/** Lower one fixture function from `xa-be-wasm-scfg-fixture`, verifying expected structured-vs-fallback dispatch mode. */
// local
function xaBeWasmScfgFixtureFn(fn: unknown, typeI: unknown, expectScfg: unknown): unknown {
  const mc = mapPut(new Map(), "nogc", new Map());
  const fx_2 = xaBeWasmMkFx(fn, null, null, null, mc);
  const hasScfg = al_bool((!((fx_2.get("scfg") ?? null) === null)));
  const hasDisp = al_bool((!((fx_2.get("dispatch-depths") ?? null) === null)));
  const _ = (
    (al_eq(hasScfg, expectScfg) && al_eq(hasDisp, al_bool((!al_truthy(expectScfg)))))
      ? true
      : (() => { throw new Error(("scfg fixture mode mismatch for " + al_str(xaAirFnName(fn)))); })()
  );
  const r = xaBeWasmEmitBody(fn, fx_2, mc);
  const pv = xaBeWasmParamVts(xaAirFnParams(fn), null);
  const pp = xaObjWasmPpBody(reverse(head(r)), xaListLen(pv), reverse((fx_2.get("ltypes") ?? null)), [126n], 0n);
  return [typeI, nth(2n, pp), xaObjWasmPpFix(nth(0n, pp), new Map(), nth(3n, pp), null)];
}

/** Emit the structured-CFG + irreducible-fallback selftest Wasm module to the path passed after `--`. */
/** @caps (!io !fs) */
export function xaBeWasmScfgSelftestCli(): unknown {
  const av = xaObjCliAfterDd(sysArgv());
  const parsed = xaAirParseMod(xaBeWasmScfgFixture());
  const m = (al_truthy(xaAirErrP(parsed)) ? (() => { throw new Error(tail(parsed)); })() : tail(parsed));
  const chk = xaAirVerifyModOpts(m, true);
  const fs = (
    al_truthy(head(chk))
      ? xaAirModFuncs(m)
      : (() => { throw new Error(xaAirDrvJoinErrs(nth(1n, chk), "")); })()
  );
  const bytes = xaObjWasmEmit(
    [
      cons(sym("types"), [[[126n, 126n], [126n]], [[127n, 126n], [126n]], [[126n, 126n, 126n], [126n]]]),
      cons(
        sym("funcs"),
        [
          xaBeWasmScfgFixtureFn(nth(0n, fs), 0n, true),
          xaBeWasmScfgFixtureFn(nth(1n, fs), 1n, null),
          xaBeWasmScfgFixtureFn(nth(2n, fs), 2n, true)
        ]
      ),
      cons(sym("memory"), [1n, 1n]),
      cons(sym("globals"), xaBeWasmGlobals(61440n, 0n, 0n, new Map())),
      cons(
        sym("exports"),
        [["nested2", 0n, 0n], ["irred", 0n, 1n], ["phi_swap", 0n, 2n], ["memory", 2n, 0n]]
      )
    ]
  );
  xaObjWriteFile(head(av), bytes);
  return 0n;
}

/** True when instruction `ins` may grow linear memory (requiring `$tlim8` refresh when hoisted). */
export function xaBeWasmMayGrowP(ins: unknown, ng: unknown): unknown {
  const op = al_str(xaAirInstOp(ins));
  if (al_truthy(xaBeWasmSafepointP(ins, ng))) {
    return true;
  } else if ((al_equal(op, "call.ext.raw") ||
    al_equal(op, "l.sys") ||
    al_equal(op, "call") ||
    al_equal(op, "call.u") ||
    al_equal(op, "call.clo"))) {
    return true;
  } else if (al_equal(op, "call.rt")) {
    const nm = xaAirVCalleeName(xaAirInstArgs(ins));
    return al_bool((!(al_equal(nm, "rt_w1d_vec_writable") || al_equal(nm, "rt_w1d_in_nursery"))));
  } else {
    return null;
  }
}

/** Extract `(list base-var const-off width is-load)` for a fixed-offset `l.load*`/`l.store*`, or `nil`. */
// local
function xaBeWasmMchkAccess(ins: unknown, valtbl: unknown): unknown {
  const op = al_str(xaAirInstOp(ins));
  if ((al_equal(op, "l.load") ||
    al_equal(op, "l.load.imm") ||
    al_equal(op, "l.load.acq") ||
    al_equal(op, "l.load.sc"))) {
    const args = xaAirInstArgs(ins);
    const ty = xaBeWasmImmType(args);
    const rest = ((ty === null) ? args : tail(args));
    const bop = nth(0n, rest);
    const off = (pairp(tail(rest)) ? nth(1n, rest) : [sym("imm-i"), 0n]);
    const d = head(xaAirInstDsts(ins));
    const mty = ((ty === null) ? xaBeWasmTyname(xaAirVDstType(d)) : ty);
    if ((al_eq(xaAirVOpTag(bop), sym("var")) &&
      al_eq(xaAirVOpTag(off), sym("imm-i")) &&
      (xaAirVOpArg1(off) >= -2147483648n) &&
      (xaAirVOpArg1(off) <= 2147483647n))) {
      return [xaAirVOpArg1(bop), xaAirVOpArg1(off), xaBeWasmMemWidth(mty), true];
    } else {
      return null;
    }
  } else if ((al_equal(op, "l.store") || al_equal(op, "l.store.rel") || al_equal(op, "l.store.sc"))) {
    const args = xaAirInstArgs(ins);
    const ty = xaBeWasmImmType(args);
    const rest = ((ty === null) ? args : tail(args));
    const bop = nth(0n, rest);
    const off = nth(1n, rest);
    const vop = nth(2n, rest);
    const mty = ((ty === null) ? xaBeWasmTyname(xaAirVOpType(vop, valtbl)) : ty);
    if ((al_eq(xaAirVOpTag(bop), sym("var")) &&
      al_eq(xaAirVOpTag(off), sym("imm-i")) &&
      (xaAirVOpArg1(off) >= -2147483648n) &&
      (xaAirVOpArg1(off) <= 2147483647n))) {
      return [xaAirVOpArg1(bop), xaAirVOpArg1(off), xaBeWasmMemWidth(mty), null];
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** True when offset map `om` (`off -> width`) covers `[k, k + w)`. */
// local
function xaBeWasmMchkCoveredP(ks: unknown, om: unknown, k: unknown, w: unknown): unknown {
  if ((ks === null)) {
    return null;
  } else {
    const k0 = head(ks);
    const w0 = (om.get(k0) ?? null);
    if (((k0 <= k) && ((k + w) <= (k0 + w0)))) {
      return true;
    } else {
      return xaBeWasmMchkCoveredP(tail(ks), om, k, w);
    }
  }
}

/** Record proven checked span `[k, k + w)` for base `bnm` in check map `cm`. */
// local
function xaBeWasmMchkAdd(cm: unknown, bnm: unknown, k: unknown, w: unknown): unknown {
  const om = (() => {
    const v = (cm.get(bnm) ?? null);
    if ((v === null)) {
      return new Map();
    } else {
      return v;
    }
  })();
  const old = (om.get(k) ?? null);
  return mapPut(cm, bnm, mapPut(om, k, (((old === null) || (w > old)) ? w : old)));
}

/** Intersect two offset maps `om1` and `om2` (`off -> min(w1, w2)`). */
// local
function xaBeWasmMchkInterOm(ks: unknown, om1: unknown, om2: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return acc;
  } else {
    const k = head(ks);
    const w1 = (om1.get(k) ?? null);
    const w2 = (om2.get(k) ?? null);
    return xaBeWasmMchkInterOm(tail(ks), om1, om2, ((w2 === null) ? acc : mapPut(acc, k, ((w1 < w2) ? w1 : w2))));
  }
}

/** Intersect two base-check maps `cm1` and `cm2`. */
// local
function xaBeWasmMchkInter(ks: unknown, cm1: unknown, cm2: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return acc;
  } else {
    const b = head(ks);
    const om2 = (cm2.get(b) ?? null);
    if ((om2 === null)) {
      return xaBeWasmMchkInter(tail(ks), cm1, cm2, acc);
    } else {
      const om = xaBeWasmMchkInterOm(mapKeys((cm1.get(b) ?? null)), (cm1.get(b) ?? null), om2, new Map());
      return xaBeWasmMchkInter(tail(ks), cm1, cm2, ((al_len(om) > 0n) ? mapPut(acc, b, om) : acc));
    }
  }
}

/** Meet proven check maps across all strictly-preceding predecessors `ps` of block `bi`. */
// local
function xaBeWasmMchkMeet(ps: unknown, bi: unknown, outs: unknown, found: unknown, cur: unknown): unknown {
  if ((ps === null)) {
    if (al_truthy(found)) {
      return cur;
    } else {
      return new Map();
    }
  } else {
    const p = head(ps);
    if ((p >= bi)) {
      return new Map();
    } else {
      const om = (outs.get(p) ?? null);
      if ((om === null)) {
        return new Map();
      } else {
        return xaBeWasmMchkMeet(tail(ps), bi, outs, true, ((!al_truthy(found)) ? om : xaBeWasmMchkInter(mapKeys(cur), cur, om, new Map())));
      }
    }
  }
}

/** True when `ins` is a pure, non-trapping, non-memory instruction safe to cross when coalescing loads on one base. */
// local
function xaBeWasmMchkPureP(ins: unknown): unknown {
  const op = al_str(xaAirInstOp(ins));
  return xaBeWasmStrCase(
    op,
    ("h.const"(
      "h.refine",
      "l.mov",
      "l.val.bits",
      "l.fix.word",
      "l.tag",
      "l.untag",
      "l.addr",
      "l.ptr.add",
      "l.i64.to.ptr",
      "l.ptr.to.i64",
      "l.add",
      "l.sub",
      "l.mul",
      "l.and",
      "l.or",
      "l.xor",
      "l.shl",
      "l.shr",
      "l.sar",
      "l.eq",
      "l.ne",
      "l.lt",
      "l.le",
      "l.gt",
      "l.ge",
      "l.ult",
      "l.ule",
      "l.ugt",
      "l.uge",
      "l.select",
      "l.zext",
      "l.sext",
      "l.trunc",
      "l.bitcast",
      "l.not",
      "l.neg",
      "l.clz",
      "l.ctz",
      "l.popcnt",
      "l.bswap",
      "l.fadd",
      "l.fsub",
      "l.fmul",
      "l.fdiv",
      "l.fcmp",
      "l.fmin",
      "l.fmax",
      "l.fsqrt",
      "l.cvt.i64.f64",
      "l.cvt.f64.i64",
      "l.cvt.f32.f64",
      "l.cvt.f64.f32",
      "l.tc.load",
      "l.cpu.has"
    ))(true),
    else_(null)
  );
}

/** Look ahead across consecutive pure ops and loads on the same base `bnm` to compute coalescable `[lo, hi)`. */
// local
function xaBeWasmMchkSpanAhead(insts: unknown, j: unknown, n: unknown, bnm: unknown, lo: unknown, hi: unknown, cnt: unknown, valtbl: unknown): unknown {
  if ((j >= n)) {
    if (((cnt >= 2n) && ((hi - lo) <= 4096n))) {
      return cons(lo, (hi - lo));
    } else {
      return null;
    }
  } else {
    const ins = xaAirVInstAt(insts, j);
    const acc = xaBeWasmMchkAccess(ins, valtbl);
    if (((!(acc === null)) && al_truthy(nth(3n, acc)) && al_equal(nth(0n, acc), bnm))) {
      const k = nth(1n, acc);
      const e = (k + nth(2n, acc));
      const nlo = ((k < lo) ? k : lo);
      const nhi = ((e > hi) ? e : hi);
      if (((nhi - nlo) <= 4096n)) {
        return xaBeWasmMchkSpanAhead(insts, al_wrap((j + 1n)), n, bnm, nlo, nhi, al_wrap((cnt + 1n)), valtbl);
      } else if ((cnt >= 2n)) {
        return cons(lo, (hi - lo));
      } else {
        return null;
      }
    } else if (al_truthy(xaBeWasmMchkPureP(ins))) {
      return xaBeWasmMchkSpanAhead(insts, al_wrap((j + 1n)), n, bnm, lo, hi, cnt, valtbl);
    } else {
      if (((cnt >= 2n) && ((hi - lo) <= 4096n))) {
        return cons(lo, (hi - lo));
      } else {
        return null;
      }
    }
  }
}

/** Scan instructions `ii..n-1` of block `bi` recording redundant checks (`skip`) and coalesced spans (`spans`). */
// local
function xaBeWasmMchkInsts(insts: unknown, ii: unknown, n: unknown, bi: unknown, cur: unknown, skip: unknown, spans: unknown, ng: unknown, valtbl: unknown): unknown {
  if ((ii >= n)) {
    return [cur, skip, spans];
  } else {
    const ins = xaAirVInstAt(insts, ii);
    if (al_truthy(xaBeWasmSafepointP(ins, ng))) {
      return xaBeWasmMchkInsts(insts, al_wrap((ii + 1n)), n, bi, new Map(), skip, spans, ng, valtbl);
    } else {
      const acc = xaBeWasmMchkAccess(ins, valtbl);
      if ((acc === null)) {
        return xaBeWasmMchkInsts(insts, al_wrap((ii + 1n)), n, bi, cur, skip, spans, ng, valtbl);
      } else {
        const bnm = nth(0n, acc);
        const k = nth(1n, acc);
        const w = nth(2n, acc);
        const isLd = nth(3n, acc);
        const om = (cur.get(bnm) ?? null);
        const key = al_wrap((al_wrap((bi * 4294967296n)) + ii));
        if (((!(om === null)) && al_truthy(xaBeWasmMchkCoveredP(mapKeys(om), om, k, w)))) {
          return xaBeWasmMchkInsts(insts, al_wrap((ii + 1n)), n, bi, cur, mapPut(skip, key, true), spans, ng, valtbl);
        } else {
          const sp = (
            al_truthy(isLd)
              ? xaBeWasmMchkSpanAhead(insts, al_wrap((ii + 1n)), n, bnm, k, (k + w), 1n, valtbl)
              : null
          );
          if (((!(sp === null)) && (tail(sp) > w))) {
            return xaBeWasmMchkInsts(insts, al_wrap((ii + 1n)), n, bi, xaBeWasmMchkAdd(cur, bnm, head(sp), tail(sp)), skip, mapPut(spans, key, sp), ng, valtbl);
          } else {
            return xaBeWasmMchkInsts(insts, al_wrap((ii + 1n)), n, bi, xaBeWasmMchkAdd(cur, bnm, k, w), skip, spans, ng, valtbl);
          }
        }
      }
    }
  }
}

/** Run forward bounds-check elimination and intra-block load-span coalescing across blocks `bi..nb-1`. */
// local
function xaBeWasmMchkBlks(blks: unknown, bi: unknown, nb: unknown, preds: unknown, lend: unknown, outs: unknown, skip: unknown, spans: unknown, ng: unknown, valtbl: unknown): unknown {
  if ((bi >= nb)) {
    return cons(skip, spans);
  } else {
    const inM = (
      ((bi === 0n) || (!((lend.get(bi) ?? null) === null)))
        ? new Map()
        : xaBeWasmMchkMeet((preds.get(bi) ?? null), bi, outs, null, new Map())
    );
    const insts = xaAirBlkInsts(xaAirVBlkAt(blks, bi));
    const r = xaBeWasmMchkInsts(insts, 0n, xaAirVNinsts(insts), bi, inM, skip, spans, ng, valtbl);
    return xaBeWasmMchkBlks(blks, al_wrap((bi + 1n)), nb, preds, lend, mapPut(outs, bi, nth(0n, r)), nth(1n, r), nth(2n, r), ng, valtbl);
  }
}

/** Build `(cons skip-chk span-chk)` bounds-check plan for a function. */
export function xaBeWasmMchkPlan(blks: unknown, infos: unknown, nb: unknown, scfg: unknown, ng: unknown, valtbl: unknown): unknown {
  const preds = xaBeWasmSsyncPreds(infos, 0n, nb, new Map());
  const lend = ((scfg === null) ? new Map() : nth(1n, scfg));
  return xaBeWasmMchkBlks(blks, 0n, nb, preds, lend, new Map(), new Map(), new Map(), ng, valtbl);
}

/** True when the current block should emit inline biased bounds checks rather than outlined `__wasm_chk*`/`ld64` calls. */
export function xaBeWasmInlineMemP(bi: unknown, fx_2: unknown, mc: unknown): unknown {
  return (
    (!(al_truthy(xaBeWasmO(mc, "compact"))))
      ? (
        (!(al_truthy((fx_2.get("rt-p") ?? null))))
          ? (() => {
            const ilb = (fx_2.get("in-loop-blks") ?? null);
            return (al_bool((!(ilb === null))) && al_bool((!((ilb.get(bi) ?? null) === null))));
          })()
          : null
      )
      : null
  );
}

/** Compare `addr - 4096` on the stack against the `nb`-byte limit, reading hoisted `$tlim8` when active. */
export function xaBeWasmChkLimitFx(nb: unknown, fx_2: unknown, acc: unknown): unknown {
  if (((nb === 8n) && al_truthy((fx_2.get("use-tlim8") ?? null)))) {
    return xaObjWasmOp(86n, xaObjWasmLocalGet((fx_2.get("tlim8") ?? null), acc));
  } else {
    return xaBeWasmChkLimit(nb, xaBeWasmGLim(nb), acc);
  }
}

/** Inline biased address check using `$tlim8` when hoisted: leaves biased i32 (`addr - 4096` if `bias-p`, else `addr`). */
export function xaBeWasmAddrInline(base: unknown, off: unknown, nb: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  const ta = (fx_2.get("ta") ?? null);
  if (al_truthy(xaBeWasmBiasP(off))) {
    const r0 = xaBeWasmOp(base, 126n, null, fx_2, mc, acc);
    return cons(
      (() => {
        const __th_1 = head(r0);
        const __th_2 = xaObjWasmI64Const((xaAirVOpArg1(off) - 4096n), __th_1);
        const __th_3 = xaObjWasmOp(124n, __th_2);
        const __th_4 = xaObjWasmLocalTee(ta, __th_3);
        const __th_5 = xaBeWasmChkLimitFx(nb, fx_2, __th_4);
        const __th_6 = xaBeWasmOobBr(__th_5);
        const __th_7 = xaObjWasmLocalGet(ta, __th_6);
        return xaObjWasmOp(167n, __th_7);
      })(),
      tail(r0)
    );
  } else {
    const r0 = xaBeWasmOp(base, 126n, null, fx_2, mc, acc);
    const r1 = (
      (al_eq(xaAirVOpTag(off), sym("imm-i")) && (xaAirVOpArg1(off) === 0n))
        ? r0
        : (() => {
          const ro = xaBeWasmOp(off, 126n, null, fx_2, tail(r0), head(r0));
          return cons(cons(124n, head(ro)), tail(ro));
        })()
    );
    return cons(
      (() => {
        const __th_1 = head(r1);
        const __th_2 = xaObjWasmLocalTee(ta, __th_1);
        const __th_3 = xaObjWasmI64Const(4096n, __th_2);
        const __th_4 = xaObjWasmOp(125n, __th_3);
        const __th_5 = xaBeWasmChkLimitFx(nb, fx_2, __th_4);
        const __th_6 = xaBeWasmOobBr(__th_5);
        const __th_7 = xaObjWasmLocalGet(ta, __th_6);
        return xaObjWasmOp(167n, __th_7);
      })(),
      tail(r1)
    );
  }
}

/** Inline indexed address check (`base + idx*scale + off`) using `$tlim8` when hoisted and biased memarg offset. */
export function xaBeWasmAddrxInline(base: unknown, idx: unknown, scale: unknown, off: unknown, nb: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  const ta = (fx_2.get("ta") ?? null);
  const r0 = xaBeWasmOp(base, 126n, null, fx_2, mc, acc);
  const r1 = xaBeWasmOp(idx, 126n, null, fx_2, tail(r0), head(r0));
  const sk = (al_eq(xaAirVOpTag(scale), sym("imm-i")) ? xaAirVOpArg1(scale) : 0n);
  const r2 = ((sk === 1n) ? r1 : ((sk === 2n) ? cons(cons(134n, xaObjWasmI64Const(1n, head(r1))), tail(r1)) : ((sk === 4n) ? cons(cons(134n, xaObjWasmI64Const(2n, head(r1))), tail(r1)) : ((sk === 8n) ? cons(cons(134n, xaObjWasmI64Const(3n, head(r1))), tail(r1)) : (() => {
    const rs = xaBeWasmOp(scale, 126n, null, fx_2, tail(r1), head(r1));
    return cons(cons(126n, head(rs)), tail(rs));
  })()))));
  const a2 = cons(124n, head(r2));
  if (al_truthy(xaBeWasmBiasP(off))) {
    return cons(
      (() => {
        const __th_1 = a2;
        const __th_2 = xaObjWasmI64Const((xaAirVOpArg1(off) - 4096n), __th_1);
        const __th_3 = xaObjWasmOp(124n, __th_2);
        const __th_4 = xaObjWasmLocalTee(ta, __th_3);
        const __th_5 = xaBeWasmChkLimitFx(nb, fx_2, __th_4);
        const __th_6 = xaBeWasmOobBr(__th_5);
        const __th_7 = xaObjWasmLocalGet(ta, __th_6);
        return xaObjWasmOp(167n, __th_7);
      })(),
      tail(r2)
    );
  } else {
    const r3 = (
      (al_eq(xaAirVOpTag(off), sym("imm-i")) && (xaAirVOpArg1(off) === 0n))
        ? cons(a2, tail(r2))
        : (() => {
          const ro = xaBeWasmOp(off, 126n, null, fx_2, tail(r2), a2);
          return cons(cons(124n, head(ro)), tail(ro));
        })()
    );
    return cons(
      (() => {
        const __th_1 = head(r3);
        const __th_2 = xaObjWasmLocalTee(ta, __th_1);
        const __th_3 = xaObjWasmI64Const(4096n, __th_2);
        const __th_4 = xaObjWasmOp(125n, __th_3);
        const __th_5 = xaBeWasmChkLimitFx(nb, fx_2, __th_4);
        const __th_6 = xaBeWasmOobBr(__th_5);
        const __th_7 = xaObjWasmLocalGet(ta, __th_6);
        return xaObjWasmOp(167n, __th_7);
      })(),
      tail(r3)
    );
  }
}

/** Push an already-proven-safe i32 address `(wrap(base) + k) mod 2^32` (zero bounds check, exact for all 64-bit bases). */
// local
function xaBeWasmUncheckedAddr(base: unknown, k: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  const r0 = xaBeWasmOp(base, 126n, null, fx_2, mc, acc);
  const a1 = xaObjWasmOp(167n, head(r0));
  return cons(((k === 0n) ? a1 : xaObjWasmOp(106n, xaObjWasmI32Const(k, a1))), tail(r0));
}

/** Check coalesced span `[base + k-min, base + k-min + span)` once and return biased i32 `wrap(base + k-min - 4096)`. */
// local
function xaBeWasmSpanAddr(base: unknown, kMin: unknown, span: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  const ta = (fx_2.get("ta") ?? null);
  const r0 = xaBeWasmOp(base, 126n, null, fx_2, mc, acc);
  const a1 = (() => {
    const __th_1 = head(r0);
    const __th_2 = xaObjWasmI64Const((kMin - 4096n), __th_1);
    const __th_3 = xaObjWasmOp(124n, __th_2);
    const __th_4 = xaObjWasmLocalTee(ta, __th_3);
    const __th_5 = xaObjWasmGlobalGet(xaBeWasmGMemlim(), __th_4);
    const __th_6 = xaBeWasmChkSpan(span, __th_5);
    const __th_7 = xaBeWasmOobBr(__th_6);
    const __th_8 = xaObjWasmLocalGet(ta, __th_7);
    return xaObjWasmOp(167n, __th_8);
  })();
  return cons(a1, tail(r0));
}

/** Optimized `l.load*` lowering: skips dominated redundant checks, coalesces same-base spans, inlines in hot loops. */
export function xaBeWasmEmitLoadOpt(ins: unknown, bi: unknown, ii: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const ty = xaBeWasmImmType(args);
  const rest = ((ty === null) ? args : tail(args));
  const d = head(xaAirInstDsts(ins));
  const mty = ((ty === null) ? xaBeWasmTyname(xaAirVDstType(d)) : ty);
  const off = (pairp(tail(rest)) ? nth(1n, rest) : [sym("imm-i"), 0n]);
  const key = al_wrap((al_wrap((bi * 4294967296n)) + ii));
  const skip = (fx_2.get("mchk-skip") ?? null);
  const spans = (fx_2.get("mchk-span") ?? null);
  if (((!(skip === null)) && (!((skip.get(key) ?? null) === null)))) {
    const r = xaBeWasmUncheckedAddr(nth(0n, rest), xaAirVOpArg1(off), fx_2, mc, acc);
    return cons(xaBeWasmSet(xaAirVDstName(d), xaBeWasmMemVt(mty), fx_2, xaBeWasmLoadTy(mty, head(r))), tail(r));
  } else if (((!(spans === null)) && (!((spans.get(key) ?? null) === null)))) {
    const sp = (spans.get(key) ?? null);
    const r = xaBeWasmSpanAddr(nth(0n, rest), head(sp), tail(sp), fx_2, mc, acc);
    const mo = (4096n + (xaAirVOpArg1(off) - head(sp)));
    return cons(
      xaBeWasmSet(xaAirVDstName(d), xaBeWasmMemVt(mty), fx_2, xaBeWasmLoadTyO(mty, mo, head(r))),
      tail(r)
    );
  } else if (al_truthy(xaBeWasmInlineMemP(bi, fx_2, mc))) {
    const r = xaBeWasmAddrInline(nth(0n, rest), off, xaBeWasmMemWidth(mty), fx_2, mc, acc);
    return cons(
      xaBeWasmSet(
        xaAirVDstName(d),
        xaBeWasmMemVt(mty),
        fx_2,
        xaBeWasmLoadTyO(mty, xaBeWasmMoff(off), head(r))
      ),
      tail(r)
    );
  } else {
    return xaBeWasmEmitLoad(ins, fx_2, mc, acc);
  }
}

/** Optimized `l.store*` lowering: skips dominated redundant checks and inlines bounds checks in hot loops. */
export function xaBeWasmEmitStoreOpt(ins: unknown, bi: unknown, ii: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const ty = xaBeWasmImmType(args);
  const rest = ((ty === null) ? args : tail(args));
  const off = nth(1n, rest);
  const vop = nth(2n, rest);
  const mty = ((ty === null) ? xaBeWasmOpty(vop, fx_2) : ty);
  const key = al_wrap((al_wrap((bi * 4294967296n)) + ii));
  const skip = (fx_2.get("mchk-skip") ?? null);
  if (((!(skip === null)) && (!((skip.get(key) ?? null) === null)))) {
    const r0 = xaBeWasmUncheckedAddr(nth(0n, rest), xaAirVOpArg1(off), fx_2, mc, acc);
    const r1 = xaBeWasmOp(vop, xaBeWasmMemVt(mty), null, fx_2, tail(r0), head(r0));
    return cons(xaBeWasmStoreTy(mty, head(r1)), tail(r1));
  } else if (al_truthy(xaBeWasmInlineMemP(bi, fx_2, mc))) {
    const r0 = xaBeWasmAddrInline(nth(0n, rest), off, xaBeWasmMemWidth(mty), fx_2, mc, acc);
    const r1 = xaBeWasmOp(vop, xaBeWasmMemVt(mty), null, fx_2, tail(r0), head(r0));
    return cons(xaBeWasmStoreTyO(mty, xaBeWasmMoff(off), head(r1)), tail(r1));
  } else {
    return xaBeWasmEmitStore(ins, fx_2, mc, acc);
  }
}

/** Optimized `l.loadx` lowering: inlines biased indexed bounds checks inside hot non-compact loops. */
export function xaBeWasmEmitLoadxOpt(ins: unknown, bi: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  if ((!(al_truthy(xaBeWasmInlineMemP(bi, fx_2, mc))))) {
    return xaBeWasmEmitLoadxDiet(ins, fx_2, mc, acc);
  } else {
    const args = xaAirInstArgs(ins);
    const ty = xaBeWasmImmType(args);
    const rest = ((ty === null) ? args : tail(args));
    const d = head(xaAirInstDsts(ins));
    const mty = ((ty === null) ? xaBeWasmTyname(xaAirVDstType(d)) : ty);
    const off = ((xaListLen(rest) >= 4n) ? nth(3n, rest) : [sym("imm-i"), 0n]);
    const r = xaBeWasmAddrxInline(nth(0n, rest), nth(1n, rest), nth(2n, rest), off, xaBeWasmMemWidth(mty), fx_2, mc, acc);
    return cons(
      xaBeWasmSet(
        xaAirVDstName(d),
        xaBeWasmMemVt(mty),
        fx_2,
        xaBeWasmLoadTyO(mty, xaBeWasmMoff(off), head(r))
      ),
      tail(r)
    );
  }
}

/** Optimized `l.storex` lowering: inlines biased indexed bounds checks inside hot non-compact loops. */
export function xaBeWasmEmitStorexOpt(ins: unknown, bi: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  if ((!(al_truthy(xaBeWasmInlineMemP(bi, fx_2, mc))))) {
    return xaBeWasmEmitStorexDiet(ins, fx_2, mc, acc);
  } else {
    const args = xaAirInstArgs(ins);
    const ty = xaBeWasmImmType(args);
    const rest = ((ty === null) ? args : tail(args));
    const n = xaListLen(rest);
    const vop = nth(al_wrap((n - 1n)), rest);
    const off = ((n >= 5n) ? nth(3n, rest) : [sym("imm-i"), 0n]);
    const mty = ((ty === null) ? xaBeWasmOpty(vop, fx_2) : ty);
    const r0 = xaBeWasmAddrxInline(nth(0n, rest), nth(1n, rest), nth(2n, rest), off, xaBeWasmMemWidth(mty), fx_2, mc, acc);
    const r1 = xaBeWasmOp(vop, xaBeWasmMemVt(mty), null, fx_2, tail(r0), head(r0));
    return cons(xaBeWasmStoreTyO(mty, xaBeWasmMoff(off), head(r1)), tail(r1));
  }
}

/**
 * Inline Wasm32 fast path for `call.rt rt_w1d_vec_writable(obj)` and `rt_w1d_in_nursery(obj)` (zero call overhead).
 * Semantics match `src/xa_air_rt_w1_data.aln` exactly (with Wasm32 `tc[sandbox] == 0`); returns `(acc . mc)` or `nil`.
 */
export function xaBeWasmEmitCallInline(ins: unknown, bi: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  const op = al_str(xaAirInstOp(ins));
  const args = xaAirInstArgs(ins);
  const nm = xaAirVCalleeName(args);
  const ds = xaAirInstDsts(ins);
  const vwP = al_equal(nm, "rt_w1d_vec_writable");
  const inP = al_equal(nm, "rt_w1d_in_nursery");
  if ((al_equal(op, "call.rt") &&
    (al_truthy(vwP) || al_truthy(inP)) &&
    (xaListLen(args) === 2n) &&
    pairp(ds) &&
    (tail(ds) === null) &&
    (!(al_truthy(xaBeWasmO(mc, "compact")))) &&
    (!(al_truthy((fx_2.get("rt-p") ?? null)))))) {
    const ta = (fx_2.get("ta") ?? null);
    const tb = (fx_2.get("tb") ?? null);
    const b0 = xaBeWasmTcBase();
    const ns = (b0 + nth(0n, xaAirTcSlotInfo("nursery-start")));
    const ab = (b0 + nth(0n, xaAirTcSlotInfo("arena-base")));
    const ne = (b0 + nth(0n, xaAirTcSlotInfo("nursery-end")));
    const ad = (b0 + nth(0n, xaAirTcSlotInfo("arena-depth")));
    const os = (b0 + nth(0n, xaAirTcSlotInfo("old-start")));
    const ob = (b0 + nth(0n, xaAirTcSlotInfo("old-bump")));
    const r0 = xaBeWasmOp(nth(1n, args), 126n, null, fx_2, mc, acc);
    const aNur = xaBeWasmAsm(
      head(r0),
      ltee(ta),
      i32(ns),
      mem(41n, 3n, 0n),
      op(90n),
      lget(ta),
      i32(ab),
      mem(41n, 3n, 0n),
      ltee(tb),
      op(90n),
      op(113n),
      lget(ta),
      i32(ne),
      mem(41n, 3n, 0n),
      op(84n),
      op(113n)
    );
    const aRes = (
      al_truthy(inP)
        ? xaObjWasmOp(173n, aNur)
        : xaBeWasmAsm(
          aNur,
          if_(126n),
          i64(1n),
          else_(),
          lget(tb),
          i32(ad),
          mem(41n, 3n, 0n),
          op(132n),
          op(80n),
          lget(ta),
          i32(os),
          mem(41n, 3n, 0n),
          op(90n),
          op(113n),
          lget(ta),
          i32(ob),
          mem(41n, 3n, 0n),
          op(84n),
          op(113n),
          op(173n),
          end()
        )
    );
    return cons(xaBeWasmSet(xaAirVDstName(head(ds)), 126n, fx_2, aRes), tail(r0));
  } else {
    return null;
  }
}

