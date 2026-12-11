// [Alien pure view (ts) | 155 fns, 0 structs | 4 effectful]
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
    al_equal(op, "l.store.wb") ||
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

/** Key string for an indexed `l.loadx`/`l.storex` access `(base, idx, scale)` in `mchk` maps (NUL-separated). */
// local
function xaBeWasmMchkXkey(bnm: unknown, inm: unknown, sc: unknown): unknown {
  return (al_str(bnm) + (bytesByte(0n) + (al_str(inm) + (bytesByte(0n) + al_str(sc)))));
}

/** Extract `(list key const-off width is-load)` for a fixed-offset or indexed `l.load*`/`l.store*`, or `nil`. */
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
      return [al_str(xaAirVOpArg1(bop)), xaAirVOpArg1(off), xaBeWasmMemWidth(mty), true];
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
      return [al_str(xaAirVOpArg1(bop)), xaAirVOpArg1(off), xaBeWasmMemWidth(mty), null];
    } else {
      return null;
    }
  } else if (al_equal(op, "l.loadx")) {
    const args = xaAirInstArgs(ins);
    const ty = xaBeWasmImmType(args);
    const rest = ((ty === null) ? args : tail(args));
    const bop = nth(0n, rest);
    const iop = nth(1n, rest);
    const sop = nth(2n, rest);
    const off = ((xaListLen(rest) >= 4n) ? nth(3n, rest) : [sym("imm-i"), 0n]);
    const d = head(xaAirInstDsts(ins));
    const mty = ((ty === null) ? xaBeWasmTyname(xaAirVDstType(d)) : ty);
    if ((al_eq(xaAirVOpTag(bop), sym("var")) &&
      al_eq(xaAirVOpTag(iop), sym("var")) &&
      al_eq(xaAirVOpTag(sop), sym("imm-i")) &&
      al_eq(xaAirVOpTag(off), sym("imm-i")) &&
      (xaAirVOpArg1(off) >= -2147483648n) &&
      (xaAirVOpArg1(off) <= 2147483647n))) {
      return [
        xaBeWasmMchkXkey(xaAirVOpArg1(bop), xaAirVOpArg1(iop), xaAirVOpArg1(sop)),
        xaAirVOpArg1(off),
        xaBeWasmMemWidth(mty),
        null
      ];
    } else {
      return null;
    }
  } else if (al_equal(op, "l.storex")) {
    const args = xaAirInstArgs(ins);
    const ty = xaBeWasmImmType(args);
    const rest = ((ty === null) ? args : tail(args));
    const n = xaListLen(rest);
    const bop = nth(0n, rest);
    const iop = nth(1n, rest);
    const sop = nth(2n, rest);
    const off = ((n >= 5n) ? nth(3n, rest) : [sym("imm-i"), 0n]);
    const vop = nth(al_wrap((n - 1n)), rest);
    const mty = ((ty === null) ? xaBeWasmTyname(xaAirVOpType(vop, valtbl)) : ty);
    if ((al_eq(xaAirVOpTag(bop), sym("var")) &&
      al_eq(xaAirVOpTag(iop), sym("var")) &&
      al_eq(xaAirVOpTag(sop), sym("imm-i")) &&
      al_eq(xaAirVOpTag(off), sym("imm-i")) &&
      (xaAirVOpArg1(off) >= -2147483648n) &&
      (xaAirVOpArg1(off) <= 2147483647n))) {
      return [
        xaBeWasmMchkXkey(xaAirVOpArg1(bop), xaAirVOpArg1(iop), xaAirVOpArg1(sop)),
        xaAirVOpArg1(off),
        xaBeWasmMemWidth(mty),
        null
      ];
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

/** Push an already-proven-safe i32 address; when `0 <= k <= 4096`, `k` folds into the Wasm memarg offset (0 extra ops). */
// local
function xaBeWasmUncheckedAddr(base: unknown, k: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  const r0 = xaBeWasmOp(base, 126n, null, fx_2, mc, acc);
  const a1 = xaObjWasmOp(167n, head(r0));
  return cons((((k >= 0n) && (k <= 4096n)) ? a1 : xaObjWasmOp(106n, xaObjWasmI32Const(k, a1))), tail(r0));
}

/** Memarg offset paired with `xa-be-wasm-unchecked-addr` / `xa-be-wasm-unchecked-addrx`. */
// local
function xaBeWasmUncheckedMoff(k: unknown): unknown {
  if (((k >= 0n) && (k <= 4096n))) {
    return k;
  } else {
    return 0n;
  }
}

/** Push an already-proven-safe i32 indexed address `(wrap(base) + wrap(idx)*scale)` (+ k when outside 0..4096). */
// local
function xaBeWasmUncheckedAddrx(base: unknown, idx: unknown, scale: unknown, k: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  const r0 = xaBeWasmOp(base, 126n, null, fx_2, mc, acc);
  const a0 = xaObjWasmOp(167n, head(r0));
  const r1 = xaBeWasmOp(idx, 126n, null, fx_2, tail(r0), a0);
  const a1 = xaObjWasmOp(167n, head(r1));
  const sk = (al_eq(xaAirVOpTag(scale), sym("imm-i")) ? xaAirVOpArg1(scale) : 0n);
  const a2 = ((sk === 1n) ? a1 : ((sk === 2n) ? xaObjWasmOp(116n, xaObjWasmI32Const(1n, a1)) : ((sk === 4n) ? xaObjWasmOp(116n, xaObjWasmI32Const(2n, a1)) : ((sk === 8n) ? xaObjWasmOp(116n, xaObjWasmI32Const(3n, a1)) : xaObjWasmOp(108n, xaObjWasmI32Const(sk, a1))))));
  const a3 = xaObjWasmOp(106n, a2);
  return cons((((k >= 0n) && (k <= 4096n)) ? a3 : xaObjWasmOp(106n, xaObjWasmI32Const(k, a3))), tail(r1));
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
    const k = xaAirVOpArg1(off);
    const r = xaBeWasmUncheckedAddr(nth(0n, rest), k, fx_2, mc, acc);
    return cons(
      xaBeWasmSet(
        xaAirVDstName(d),
        xaBeWasmMemVt(mty),
        fx_2,
        xaBeWasmLoadTyO(mty, xaBeWasmUncheckedMoff(k), head(r))
      ),
      tail(r)
    );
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
    const k = xaAirVOpArg1(off);
    const r0 = xaBeWasmUncheckedAddr(nth(0n, rest), k, fx_2, mc, acc);
    const r1 = xaBeWasmOp(vop, xaBeWasmMemVt(mty), null, fx_2, tail(r0), head(r0));
    return cons(xaBeWasmStoreTyO(mty, xaBeWasmUncheckedMoff(k), head(r1)), tail(r1));
  } else if (al_truthy(xaBeWasmInlineMemP(bi, fx_2, mc))) {
    const r0 = xaBeWasmAddrInline(nth(0n, rest), off, xaBeWasmMemWidth(mty), fx_2, mc, acc);
    const r1 = xaBeWasmOp(vop, xaBeWasmMemVt(mty), null, fx_2, tail(r0), head(r0));
    return cons(xaBeWasmStoreTyO(mty, xaBeWasmMoff(off), head(r1)), tail(r1));
  } else {
    return xaBeWasmEmitStore(ins, fx_2, mc, acc);
  }
}

/** Optimized `l.loadx` lowering: skips dominated redundant indexed checks and inlines checks in hot loops. */
export function xaBeWasmEmitLoadxOpt(ins: unknown, bi: unknown, ii: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const ty = xaBeWasmImmType(args);
  const rest = ((ty === null) ? args : tail(args));
  const d = head(xaAirInstDsts(ins));
  const mty = ((ty === null) ? xaBeWasmTyname(xaAirVDstType(d)) : ty);
  const off = ((xaListLen(rest) >= 4n) ? nth(3n, rest) : [sym("imm-i"), 0n]);
  const key = al_wrap((al_wrap((bi * 4294967296n)) + ii));
  const skip = (fx_2.get("mchk-skip") ?? null);
  if (((!(skip === null)) && (!((skip.get(key) ?? null) === null)))) {
    const k = xaAirVOpArg1(off);
    const r = xaBeWasmUncheckedAddrx(nth(0n, rest), nth(1n, rest), nth(2n, rest), k, fx_2, mc, acc);
    return cons(
      xaBeWasmSet(
        xaAirVDstName(d),
        xaBeWasmMemVt(mty),
        fx_2,
        xaBeWasmLoadTyO(mty, xaBeWasmUncheckedMoff(k), head(r))
      ),
      tail(r)
    );
  } else if (al_truthy(xaBeWasmInlineMemP(bi, fx_2, mc))) {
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
  } else {
    return xaBeWasmEmitLoadxDiet(ins, fx_2, mc, acc);
  }
}

/** Optimized `l.storex` lowering: skips dominated redundant indexed checks and inlines checks in hot loops. */
export function xaBeWasmEmitStorexOpt(ins: unknown, bi: unknown, ii: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const ty = xaBeWasmImmType(args);
  const rest = ((ty === null) ? args : tail(args));
  const n = xaListLen(rest);
  const vop = nth(al_wrap((n - 1n)), rest);
  const off = ((n >= 5n) ? nth(3n, rest) : [sym("imm-i"), 0n]);
  const mty = ((ty === null) ? xaBeWasmOpty(vop, fx_2) : ty);
  const key = al_wrap((al_wrap((bi * 4294967296n)) + ii));
  const skip = (fx_2.get("mchk-skip") ?? null);
  if (((!(skip === null)) && (!((skip.get(key) ?? null) === null)))) {
    const k = xaAirVOpArg1(off);
    const r0 = xaBeWasmUncheckedAddrx(nth(0n, rest), nth(1n, rest), nth(2n, rest), k, fx_2, mc, acc);
    const r1 = xaBeWasmOp(vop, xaBeWasmMemVt(mty), null, fx_2, tail(r0), head(r0));
    return cons(xaBeWasmStoreTyO(mty, xaBeWasmUncheckedMoff(k), head(r1)), tail(r1));
  } else if (al_truthy(xaBeWasmInlineMemP(bi, fx_2, mc))) {
    const r0 = xaBeWasmAddrxInline(nth(0n, rest), nth(1n, rest), nth(2n, rest), off, xaBeWasmMemWidth(mty), fx_2, mc, acc);
    const r1 = xaBeWasmOp(vop, xaBeWasmMemVt(mty), null, fx_2, tail(r0), head(r0));
    return cons(xaBeWasmStoreTyO(mty, xaBeWasmMoff(off), head(r1)), tail(r1));
  } else {
    return xaBeWasmEmitStorexDiet(ins, fx_2, mc, acc);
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

/** Push `(cons (fx+ d 1) elem)` onto `stk` for each element of a quoted list spine `xs`. */
// local
function xaBeWasmQNeedList(xs: unknown, d: unknown, stk: unknown): unknown {
  if ((xs === null)) {
    return stk;
  } else {
    return xaBeWasmQNeedList(tail(xs), d, cons(cons(al_wrap((d + 1n)), head(xs)), stk));
  }
}

/** Push `(cons k elem)` for each element of a quoted vector `xs` from slot `k` upward. */
// local
function xaBeWasmQNeedVec(xs: unknown, k: unknown, stk: unknown): unknown {
  if ((xs === null)) {
    return stk;
  } else {
    return xaBeWasmQNeedVec(tail(xs), al_wrap((k + 1n)), cons(cons(k, head(xs)), stk));
  }
}

/** Push `(visit (d+1) elem)` + `(vset d i)` tasks for an in-place O(1)-slot quoted vector (`rev-elems` is reversed). */
export function xaBeWasmQVecFill(revElems: unknown, d: unknown, i: unknown, rest: unknown): unknown {
  if ((revElems === null)) {
    return rest;
  } else {
    return xaBeWasmQVecFill(tail(revElems), d, al_wrap((i - 1n)), cons([sym("visit"), al_wrap((d + 1n)), head(revElems)], cons([sym("vset"), d, i], rest)));
  }
}

/** Fail closed at compile time if `nslots` startup shadow slots exceed usable Wasm32 shadow-stack capacity. */
export function xaBeWasmQCheckCap(nslots: unknown, mc: unknown): unknown {
  const need = al_wrap((8n * al_wrap((nslots + 2n))));
  const avail = al_wrap((al_wrap((xaBeWasmShadowHi(mc) - xaBeWasmShadowSoft())) - 16384n));
  if ((need > avail)) {
    throw new Error(("unsupported on wasm32: quoted literal requires " + al_str(nslots) + " startup shadow slots (exceeds shadow stack capacity)"));
  } else {
    return true;
  }
}

/** Tail-recursive worklist computing peak startup shadow-slot count needed by `xa-be-wasm-q-work`. */
// local
function xaBeWasmQNeedLoop(stk: unknown, mx: unknown): unknown {
  if ((stk === null)) {
    return mx;
  } else {
    const top = head(stk);
    const d = head(top);
    const qv = tail(top);
    const rem = tail(stk);
    const mx1 = ((al_wrap((d + 1n)) > mx) ? al_wrap((d + 1n)) : mx);
    if ((pairp(qv) && al_eq(head(qv), sym("__xa_vec_lit")))) {
      const n = xaListLen(tail(qv));
      if ((n >= 32n)) {
        const mx2 = ((al_wrap((d + 2n)) > mx1) ? al_wrap((d + 2n)) : mx1);
        return xaBeWasmQNeedLoop(xaBeWasmQNeedList(tail(qv), d, rem), mx2);
      } else {
        const need = al_wrap((al_wrap((d + n)) + 1n));
        const mx2 = ((need > mx1) ? need : mx1);
        return xaBeWasmQNeedLoop(xaBeWasmQNeedVec(tail(qv), al_wrap((d + 1n)), rem), mx2);
      }
    } else if ((pairp(qv) && al_eq(head(qv), sym("__xa_map_lit")))) {
      return xaBeWasmQNeedLoop(cons(cons(al_wrap((d + 1n)), tail(qv)), rem), mx1);
    } else if (pairp(qv)) {
      const sp = xaQpairSplit(qv, null);
      return xaBeWasmQNeedLoop(cons(cons(d, tail(sp)), xaBeWasmQNeedList(head(sp), d, rem)), mx1);
    } else {
      return xaBeWasmQNeedLoop(rem, mx1);
    }
  }
}

/** Compute exact startup shadow-slot count (minimum 16) needed across eager quotes `quos`. */
export function xaBeWasmQNeedSlots(quos: unknown): unknown {
  return xaBeWasmQNeedAll(quos, 16n);
}

/** Accumulate peak shadow-slot count across quote entries `quos` into `mx`. */
// local
function xaBeWasmQNeedAll(quos: unknown, mx: unknown): unknown {
  if ((quos === null)) {
    return mx;
  } else {
    return xaBeWasmQNeedAll(tail(quos), xaBeWasmQNeedLoop([cons(0n, tail(head(quos)))], mx));
  }
}

/**
 * Intern a Wasm32 static-quote source label into `st`, returning `(u32-word . st2)` with `(idx << 3) | tag`.
 * `st` is `#(mod src-map src-rev nsrc wide-map wide-rev nwide f64-map f64-rev nf64 hc-fast hc-slow bytes-rev ncells)`.
 */
// local
function xaBeWasmQsSrcWord(lbl: unknown, tag: unknown, st: unknown): unknown {
  const hit = ((al_at(st, 1n)).get(lbl) ?? null);
  if ((hit === null)) {
    const idx = al_at(st, 3n);
    if ((idx >= 536870912n)) {
      throw new Error("xa-be-wasm-qs: source table exceeds 29-bit index limit");
    } else {
      const st1 = mapPut(mapPut(mapPut(st, 1n, mapPut(al_at(st, 1n), lbl, idx)), 2n, cons(lbl, al_at(st, 2n))), 3n, al_wrap((idx + 1n)));
      return cons((al_wrap((idx << 3n)) | tag), st1);
    }
  } else {
    return cons((al_wrap((hit << 3n)) | tag), st);
  }
}

/** Intern a wide 61-bit fixnum into a deduplicated 8-byte data slot `xqw_<i>` for Wasm32 static quotes. */
// local
function xaBeWasmQsWideWord(x: unknown, st: unknown): unknown {
  const hit = ((al_at(st, 4n)).get(x) ?? null);
  if ((!(hit === null))) {
    return xaBeWasmQsSrcWord(hit, 2n, st);
  } else {
    const wi = al_at(st, 6n);
    const lbl = xaObjSym("xqw_", wi, al_at(st, 0n));
    const st1 = mapPut(mapPut(mapPut(st, 4n, mapPut(al_at(st, 4n), x, lbl)), 5n, cons(cons(lbl, (x * 8n)), al_at(st, 5n))), 6n, al_wrap((wi + 1n)));
    return xaBeWasmQsSrcWord(lbl, 2n, st1);
  }
}

/** Intern a static boxed f64 `(4312, bits)` into `xbw_qsf64_<i>`, returning tag-5 source word `(word . st2)`. */
// local
function xaBeWasmQsF64Word(x: unknown, st: unknown): unknown {
  const bits = xaBeA64F64ToBits(x);
  const hit = ((al_at(st, 7n)).get(bits) ?? null);
  if ((!(hit === null))) {
    return xaBeWasmQsSrcWord(hit, 5n, st);
  } else {
    const fi = al_at(st, 9n);
    const lbl = xaObjSym("xbw_qsf64_", fi, al_at(st, 0n));
    const st1 = mapPut(mapPut(mapPut(st, 7n, mapPut(al_at(st, 7n), bits, lbl)), 8n, cons(cons(lbl, bits), al_at(st, 8n))), 9n, al_wrap((fi + 1n)));
    return xaBeWasmQsSrcWord(lbl, 5n, st1);
  }
}

/** Encode one non-pair atom into a 32-bit Wasm32 DAG field word (`0..2^32-1`), returning `(word . st2)`. */
// local
function xaBeWasmQsEncAtom(x: unknown, st: unknown): unknown {
  if ((x === null)) {
    return cons(7n, st);
  } else if (f64p(x)) {
    return xaBeWasmQsF64Word(x, st);
  } else if (numberp(x)) {
    if (((x >= -268435456n) && (x <= 268435455n))) {
      const w0 = al_wrap((x * 8n));
      return cons(((w0 < 0n) ? (w0 + 4294967296n) : w0), st);
    } else if (al_truthy(xaBeA64FixnumFits(x))) {
      return xaBeWasmQsWideWord(x, st);
    } else {
      const pr = xaCmodInternBig(numberToString(x), al_at(st, 0n));
      return xaBeWasmQsSrcWord(xaObjSym("xbig_", head(pr), tail(pr)), 2n, mapPut(st, 0n, tail(pr)));
    }
  } else if (stringp(x)) {
    if ((al_len(x) === 0n)) {
      return xaBeWasmQsSrcWord("rt_val_empty_str", 2n, st);
    } else {
      const pr = xaCmodInternStr(x, al_at(st, 0n));
      return xaBeWasmQsSrcWord(xaObjSym("xstr_", head(pr), tail(pr)), 4n, mapPut(st, 0n, tail(pr)));
    }
  } else {
    const low = stringDowncase(al_str(x));
    if (al_equal(low, "t")) {
      return xaBeWasmQsSrcWord("rt_val_t", 2n, st);
    } else {
      const pr = xaCmodInternSym(low, al_at(st, 0n));
      return xaBeWasmQsSrcWord(xaObjSym("xsym_", head(pr), tail(pr)), 2n, mapPut(st, 0n, tail(pr)));
    }
  }
}

/** Append packed 8-byte little-endian `[car-w LE32][cdr-w LE32]` onto reversed chunk list `acc`. */
// local
function xaBeWasmQsPushCell(carW: unknown, cdrW: unknown, acc: unknown): unknown {
  if ((cdrW < 268435456n)) {
    return cons(bytesU64((carW | al_wrap((cdrW << 32n)))), acc);
  } else {
    return cons(bytesU32(cdrW), cons(bytesU32(carW), acc));
  }
}

/** Hash-cons one pair `(car-w, cdr-w)` into the Wasm32 global DAG in `st`, returning `(cell-field-word . st2)`. */
// local
function xaBeWasmQsInternPair(carW: unknown, cdrW: unknown, st: unknown): unknown {
  const fastP = (al_bool((carW < 1073741824n)) && al_bool((cdrW < 1073741824n)));
  const k = (al_truthy(fastP) ? (al_wrap((carW << 30n)) | cdrW) : ((carW * 4294967296n) + cdrW));
  const slot = (al_truthy(fastP) ? 10n : 11n);
  const tbl = al_at(st, slot);
  const hit = (tbl.get(k) ?? null);
  if ((!(hit === null))) {
    return cons((al_wrap((hit << 3n)) | 1n), st);
  } else {
    const idx = al_at(st, 13n);
    if ((idx >= 536870912n)) {
      throw new Error("xa-be-wasm-qs: static DAG exceeds 29-bit cell limit");
    } else {
      const b1 = xaBeWasmQsPushCell(carW, cdrW, al_at(st, 12n));
      const st1 = mapPut(mapPut(mapPut(st, slot, mapPut(tbl, k, idx)), 12n, b1), 13n, al_wrap((idx + 1n)));
      return cons((al_wrap((idx << 3n)) | 1n), st1);
    }
  }
}

/** Bottom-up iterative postorder hash-consing of one static quote into the Wasm32 DAG; returns `(root-idx . st2)`. */
// local
function xaBeWasmQsHcLoop(stk: unknown, wStk: unknown, st: unknown): unknown {
  if ((stk === null)) {
    return cons((head(wStk) >> 3n), st);
  } else {
    const top = head(stk);
    const rem = tail(stk);
    if ((head(top) === 0n)) {
      const x = tail(top);
      if (pairp(x)) {
        return xaBeWasmQsHcLoop(cons(cons(0n, head(x)), cons(cons(0n, tail(x)), cons(cons(1n, null), rem))), wStk, st);
      } else {
        const r = xaBeWasmQsEncAtom(x, st);
        return xaBeWasmQsHcLoop(rem, cons(head(r), wStk), tail(r));
      }
    } else {
      const cdrW = head(wStk);
      const carW = head(tail(wStk));
      const r = xaBeWasmQsInternPair(carW, cdrW, st);
      return xaBeWasmQsHcLoop(rem, cons(head(r), tail(tail(wStk))), tail(r));
    }
  }
}

/** Hash-cons every static quote of `sq` into one shared Wasm32 DAG; returns `(cons roots-fwd st)`. */
// local
function xaBeWasmQsImagesLoop(sq: unknown, rootsRev: unknown, st: unknown): unknown {
  if ((sq === null)) {
    return cons(reverse(rootsRev), st);
  } else {
    const ent = head(sq);
    const r = xaBeWasmQsHcLoop([cons(0n, tail(ent))], null, st);
    return xaBeWasmQsImagesLoop(tail(sq), cons(cons(head(ent), head(r)), rootsRev), tail(r));
  }
}

/** Prepend wide-fixnum 8-byte slots onto reversed data accumulator `acc`. */
// local
function xaBeWasmQsWideItems(ws: unknown, acc: unknown): unknown {
  if ((ws === null)) {
    return acc;
  } else {
    const w = head(ws);
    return xaBeWasmQsWideItems(tail(ws), cons([48n, xaQsWordBytes(tail(w))], cons([0n, head(w)], acc)));
  }
}

/** Prepend static boxed f64 `(4312, bits)` records onto reversed data accumulator `acc`. */
// local
function xaBeWasmQsF64Items(fs: unknown, acc: unknown): unknown {
  if ((fs === null)) {
    return acc;
  } else {
    const f = head(fs);
    return xaBeWasmQsF64Items(tail(fs), cons([46n, tail(f)], cons([46n, 4312n], cons([0n, head(f)], cons([50n], acc)))));
  }
}

/** Prepend `(root-byte-off+1, &xq_<qid>)` quad pairs onto reversed data accumulator `acc`. */
// local
function xaBeWasmQsRootItems(roots: unknown, mod: unknown, acc: unknown): unknown {
  if ((roots === null)) {
    return acc;
  } else {
    const r = head(roots);
    return xaBeWasmQsRootItems(tail(roots), mod, cons(
      [47n, xaObjSym("xq_", head(r), mod)],
      cons([46n, al_wrap((al_wrap((tail(r) * 24n)) + 1n))], acc)
    ));
  }
}

/**
 * Build Wasm32 static-quote DAG plan for live quotes `lquos`.
 * Returns `(list equos qs-bss-rev qs-data-rev ncells nroots mc2)` (`ncells = 0` when no quotes qualify).
 */
export function xaBeWasmQsBuild(lquos: unknown, mc: unknown): unknown {
  const sq = xaQsStaticQuos(lquos, null);
  if ((sq === null)) {
    return [lquos, null, null, 0n, 0n, mc];
  } else {
    const sqm = xaBeWasmQsQidMap(sq, new Map());
    const equos = xaQsEagerQuos(lquos, sqm, null);
    const st0 = [
      (mc.get("cmod") ?? null),
      new Map(),
      null,
      0n,
      new Map(),
      null,
      0n,
      new Map(),
      null,
      0n,
      new Map(),
      new Map(),
      null,
      0n
    ];
    const res = xaBeWasmQsImagesLoop(sq, null, st0);
    const roots = head(res);
    const st = tail(res);
    const mod = al_at(st, 0n);
    const ncells = al_at(st, 13n);
    const nroots = xaListLen(roots);
    const bssBytes = (al_wrap((al_wrap((ncells * 24n)) + 15n)) & -16n);
    const packed = bytesConcat(reverse(al_at(st, 12n)));
    const qbss = [[49n, bssBytes], [0n, "xa_qs_cells"], [51n]];
    const qdata = (() => {
      const __th_1 = [[50n]];
      const __th_2 = xaBeWasmQsWideItems(reverse(al_at(st, 5n)), __th_1);
      const __th_3 = xaBeWasmQsF64Items(reverse(al_at(st, 8n)), __th_2);
      const __th_4 = cons([50n], __th_3);
      const __th_5 = cons([0n, "xa_qs_src"], __th_4);
      const __th_6 = xaQsSrcItems(reverse(al_at(st, 2n)), __th_5);
      const __th_7 = cons([0n, "xa_qs_roots"], __th_6);
      const __th_8 = xaBeWasmQsRootItems(roots, mod, __th_7);
      const __th_9 = cons([0n, "xqp_all"], __th_8);
      return cons([48n, packed], __th_9);
    })();
    return [equos, qbss, qdata, ncells, nroots, mapPut(mc, "cmod", mod)];
  }
}

/** Build QID lookup map for static quote entries `sq`. */
// local
function xaBeWasmQsQidMap(sq: unknown, m: unknown): unknown {
  if ((sq === null)) {
    return m;
  } else {
    return xaBeWasmQsQidMap(tail(sq), mapPut(m, head(head(sq)), true));
  }
}

/**
 * Emit one field decode of `rt_wasm_qs_unpack`: load u32 `[xqp+src-off]`, decode tag 1/2/4/5/0/7, store at `[dst+dst-off]`.
 * Params: 0=cells_p, 1=xqp_p, 2=ncells, 3=src_p, 4=roots_p, 5=nroots. Locals: 6=dst, 7=w, 8=tag, 9=k.
 */
// local
function xaBeWasmQsUnpackField(srcOff: unknown, dstOff: unknown, acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaObjWasmLocalGet(6n, __th_1);
  const __th_3 = xaObjWasmLocalGet(1n, __th_2);
  const __th_4 = xaObjWasmMem(40n, 2n, srcOff, __th_3);
  const __th_5 = xaObjWasmLocalTee(7n, __th_4);
  const __th_6 = xaObjWasmI32Const(7n, __th_5);
  const __th_7 = xaObjWasmOp(113n, __th_6);
  const __th_8 = xaObjWasmLocalTee(8n, __th_7);
  const __th_9 = xaObjWasmI32Const(1n, __th_8);
  const __th_10 = xaObjWasmOp(70n, __th_9);
  const __th_11 = xaObjWasmIf(126n, __th_10);
  const __th_12 = xaObjWasmLocalGet(0n, __th_11);
  const __th_13 = xaObjWasmLocalGet(7n, __th_12);
  const __th_14 = xaObjWasmI32Const(3n, __th_13);
  const __th_15 = xaObjWasmOp(118n, __th_14);
  const __th_16 = xaObjWasmI32Const(24n, __th_15);
  const __th_17 = xaObjWasmOp(108n, __th_16);
  const __th_18 = xaObjWasmOp(106n, __th_17);
  const __th_19 = xaObjWasmOp(173n, __th_18);
  const __th_20 = xaObjWasmI64Const(1n, __th_19);
  const __th_21 = xaObjWasmOp(132n, __th_20);
  const __th_22 = xaObjWasmElse(__th_21);
  const __th_23 = xaObjWasmLocalGet(8n, __th_22);
  const __th_24 = xaObjWasmI32Const(2n, __th_23);
  const __th_25 = xaObjWasmOp(70n, __th_24);
  const __th_26 = xaObjWasmIf(126n, __th_25);
  const __th_27 = xaObjWasmLocalGet(3n, __th_26);
  const __th_28 = xaObjWasmLocalGet(7n, __th_27);
  const __th_29 = xaObjWasmI32Const(-8n, __th_28);
  const __th_30 = xaObjWasmOp(113n, __th_29);
  const __th_31 = xaObjWasmOp(106n, __th_30);
  const __th_32 = xaObjWasmMem(40n, 2n, 0n, __th_31);
  const __th_33 = xaObjWasmMem(41n, 3n, 0n, __th_32);
  const __th_34 = xaObjWasmElse(__th_33);
  const __th_35 = xaObjWasmLocalGet(8n, __th_34);
  const __th_36 = xaObjWasmI32Const(4n, __th_35);
  const __th_37 = xaObjWasmOp(70n, __th_36);
  const __th_38 = xaObjWasmIf(126n, __th_37);
  const __th_39 = xaObjWasmLocalGet(3n, __th_38);
  const __th_40 = xaObjWasmLocalGet(7n, __th_39);
  const __th_41 = xaObjWasmI32Const(-8n, __th_40);
  const __th_42 = xaObjWasmOp(113n, __th_41);
  const __th_43 = xaObjWasmOp(106n, __th_42);
  const __th_44 = xaObjWasmMem(40n, 2n, 0n, __th_43);
  const __th_45 = xaObjWasmOp(173n, __th_44);
  const __th_46 = xaObjWasmI64Const(2n, __th_45);
  const __th_47 = xaObjWasmOp(132n, __th_46);
  const __th_48 = xaObjWasmElse(__th_47);
  const __th_49 = xaObjWasmLocalGet(8n, __th_48);
  const __th_50 = xaObjWasmI32Const(5n, __th_49);
  const __th_51 = xaObjWasmOp(70n, __th_50);
  const __th_52 = xaObjWasmIf(126n, __th_51);
  const __th_53 = xaObjWasmLocalGet(3n, __th_52);
  const __th_54 = xaObjWasmLocalGet(7n, __th_53);
  const __th_55 = xaObjWasmI32Const(-8n, __th_54);
  const __th_56 = xaObjWasmOp(113n, __th_55);
  const __th_57 = xaObjWasmOp(106n, __th_56);
  const __th_58 = xaObjWasmMem(40n, 2n, 0n, __th_57);
  const __th_59 = xaObjWasmOp(173n, __th_58);
  const __th_60 = xaObjWasmI64Const(5n, __th_59);
  const __th_61 = xaObjWasmOp(132n, __th_60);
  const __th_62 = xaObjWasmElse(__th_61);
  const __th_63 = xaObjWasmLocalGet(7n, __th_62);
  const __th_64 = xaObjWasmOp(172n, __th_63);
  const __th_65 = xaObjWasmEnd(__th_64);
  const __th_66 = xaObjWasmEnd(__th_65);
  const __th_67 = xaObjWasmEnd(__th_66);
  const __th_68 = xaObjWasmEnd(__th_67);
  return xaObjWasmMem(55n, 3n, dstOff, __th_68);
}

/** Wasm32 stub body of `rt_wasm_qs_unpack(cells_p, xqp_p, ncells, src_p, roots_p, nroots)` (zero GC/allocs). */
export function xaBeWasmQsUnpackBody(): unknown {
  const a0 = (() => {
    const __th_1 = null;
    const __th_2 = xaObjWasmLocalGet(0n, __th_1);
    const __th_3 = xaObjWasmLocalSet(6n, __th_2);
    const __th_4 = xaObjWasmLocalGet(2n, __th_3);
    const __th_5 = xaObjWasmLocalSet(9n, __th_4);
    const __th_6 = xaObjWasmBlock(64n, __th_5);
    const __th_7 = xaObjWasmLoop(64n, __th_6);
    const __th_8 = xaObjWasmLocalGet(9n, __th_7);
    const __th_9 = xaObjWasmOp(69n, __th_8);
    const __th_10 = xaObjWasmBrIf(1n, __th_9);
    const __th_11 = xaObjWasmLocalGet(6n, __th_10);
    const __th_12 = xaObjWasmI64Const(6152n, __th_11);
    return xaObjWasmMem(55n, 3n, 0n, __th_12);
  })();
  const a1 = xaBeWasmQsUnpackField(4n, 16n, xaBeWasmQsUnpackField(0n, 8n, a0));
  const a2 = (() => {
    const __th_1 = a1;
    const __th_2 = xaObjWasmLocalGet(1n, __th_1);
    const __th_3 = xaObjWasmI32Const(8n, __th_2);
    const __th_4 = xaObjWasmOp(106n, __th_3);
    const __th_5 = xaObjWasmLocalSet(1n, __th_4);
    const __th_6 = xaObjWasmLocalGet(6n, __th_5);
    const __th_7 = xaObjWasmI32Const(24n, __th_6);
    const __th_8 = xaObjWasmOp(106n, __th_7);
    const __th_9 = xaObjWasmLocalSet(6n, __th_8);
    const __th_10 = xaObjWasmLocalGet(9n, __th_9);
    const __th_11 = xaObjWasmI32Const(1n, __th_10);
    const __th_12 = xaObjWasmOp(107n, __th_11);
    const __th_13 = xaObjWasmLocalSet(9n, __th_12);
    const __th_14 = xaObjWasmBr(0n, __th_13);
    const __th_15 = xaObjWasmEnd(__th_14);
    const __th_16 = xaObjWasmEnd(__th_15);
    const __th_17 = xaObjWasmLocalGet(5n, __th_16);
    const __th_18 = xaObjWasmLocalSet(9n, __th_17);
    const __th_19 = xaObjWasmBlock(64n, __th_18);
    const __th_20 = xaObjWasmLoop(64n, __th_19);
    const __th_21 = xaObjWasmLocalGet(9n, __th_20);
    const __th_22 = xaObjWasmOp(69n, __th_21);
    const __th_23 = xaObjWasmBrIf(1n, __th_22);
    const __th_24 = xaObjWasmLocalGet(4n, __th_23);
    const __th_25 = xaObjWasmMem(40n, 2n, 8n, __th_24);
    const __th_26 = xaObjWasmLocalGet(0n, __th_25);
    const __th_27 = xaObjWasmLocalGet(4n, __th_26);
    const __th_28 = xaObjWasmMem(40n, 2n, 0n, __th_27);
    const __th_29 = xaObjWasmOp(106n, __th_28);
    const __th_30 = xaObjWasmOp(173n, __th_29);
    const __th_31 = xaObjWasmMem(55n, 3n, 0n, __th_30);
    const __th_32 = xaObjWasmLocalGet(4n, __th_31);
    const __th_33 = xaObjWasmI32Const(16n, __th_32);
    const __th_34 = xaObjWasmOp(106n, __th_33);
    const __th_35 = xaObjWasmLocalSet(4n, __th_34);
    const __th_36 = xaObjWasmLocalGet(9n, __th_35);
    const __th_37 = xaObjWasmI32Const(1n, __th_36);
    const __th_38 = xaObjWasmOp(107n, __th_37);
    const __th_39 = xaObjWasmLocalSet(9n, __th_38);
    const __th_40 = xaObjWasmBr(0n, __th_39);
    const __th_41 = xaObjWasmEnd(__th_40);
    return xaObjWasmEnd(__th_41);
  })();
  return [[127n, 127n, 127n, 127n], a2];
}

/** Intern string `s` into `.debug_str` state `(list tbl parts-rev pos)`, returning `(cons off st2)`. */
// local
function xaBeWasmDwStr(s: unknown, st: unknown): unknown {
  const hit = ((nth(0n, st)).get(s) ?? null);
  if ((!(hit === null))) {
    return cons(hit, st);
  } else {
    const pos = nth(2n, st);
    const cs = xaDwCstr(s);
    const st1 = [mapPut(nth(0n, st), s, pos), cons(cs, nth(1n, st)), al_wrap((pos + al_len(cs)))];
    return cons(pos, st1);
  }
}

/** Map surviving pre-shake user function indices `[i, end)` through `remap` into a post-shake membership set. */
// local
function xaBeWasmDwUserSet(i: unknown, end: unknown, remap: unknown, m: unknown): unknown {
  if ((i >= end)) {
    return m;
  } else {
    const ni = (remap.get(i) ?? null);
    return xaBeWasmDwUserSet(al_wrap((i + 1n)), end, remap, ((ni === null) ? m : mapPut(m, ni, true)));
  }
}

/** Look up `(file . line)` for Wasm debug function name `nm` in source scan `lmap`, returning `nil` if unresolved. */
// local
function xaBeWasmDwFl(nm: unknown, lmap: unknown): unknown {
  const k = xaDwLineKey(nm);
  const h = (lmap.get(nm) ?? null);
  if ((h === null)) {
    return (lmap.get(k) ?? null);
  } else {
    return h;
  }
}

/** Build DWARF subprogram records `(list name file line low-pc size stmts)` strictly for resolved user functions. */
// local
function xaBeWasmDwSubs(spans: unknown, names: unknown, drows: unknown, userSet: unknown, lmap: unknown, idx: unknown, acc: unknown): unknown {
  if ((spans === null)) {
    return reverse(acc);
  } else {
    const sp = head(spans);
    const low = head(sp);
    const sz = tail(sp);
    const nm = (pairp(names) ? head(names) : null);
    const stmts = (pairp(drows) ? head(drows) : null);
    const fl = (
      ((!((userSet.get(idx) ?? null) === null)) && stringp(nm) && (sz > 0n))
        ? xaBeWasmDwFl(nm, lmap)
        : null
    );
    return xaBeWasmDwSubs(tail(spans), (pairp(names) ? tail(names) : null), (pairp(drows) ? tail(drows) : null), userSet, lmap, al_wrap((idx + 1n)), ((fl === null) ? acc : cons([nm, head(fl), tail(fl), low, sz, stmts], acc)));
  }
}

/** Compute `(cons min-low max-end)` across subprogram records `subs`. */
// local
function xaBeWasmDwBounds(subs: unknown, lo: unknown, hi: unknown): unknown {
  if ((subs === null)) {
    return cons(lo, hi);
  } else {
    const s = head(subs);
    const a = nth(3n, s);
    const b = al_wrap((a + nth(4n, s)));
    return xaBeWasmDwBounds(tail(subs), ((a < lo) ? a : lo), ((b > hi) ? b : hi));
  }
}

/** Standard DWARF v4 `.debug_abbrev` for WebAssembly (`DW_TAG_compile_unit` + `DW_TAG_subprogram`, 32-bit PCs). */
// local
function xaBeWasmDwAbbrev(): unknown {
  return xaDwJoin(
    [
      xaDwU8(1n),
      xaDwU8(17n),
      xaDwU8(1n),
      xaDwU8(37n),
      xaDwU8(14n),
      xaDwU8(19n),
      xaDwU8(5n),
      xaDwU8(3n),
      xaDwU8(14n),
      xaDwU8(27n),
      xaDwU8(14n),
      xaDwU8(16n),
      xaDwU8(23n),
      xaDwU8(17n),
      xaDwU8(1n),
      xaDwU8(18n),
      xaDwU8(6n),
      xaDwU8(0n),
      xaDwU8(0n),
      xaDwU8(2n),
      xaDwU8(46n),
      xaDwU8(0n),
      xaDwU8(3n),
      xaDwU8(14n),
      xaDwU8(58n),
      xaDwU8(6n),
      xaDwU8(59n),
      xaDwU8(6n),
      xaDwU8(17n),
      xaDwU8(1n),
      xaDwU8(18n),
      xaDwU8(6n),
      xaDwU8(0n),
      xaDwU8(0n),
      xaDwU8(0n)
    ]
  );
}

/** Encode all `DW_TAG_subprogram` DIEs into reversed byte-string chunks, updating `.debug_str` state `st`. */
// local
function xaBeWasmDwSubDies(subs: unknown, st: unknown, acc: unknown): unknown {
  if ((subs === null)) {
    return cons(reverse(acc), st);
  } else {
    const s = head(subs);
    const sr = xaBeWasmDwStr(nth(0n, s), st);
    const die = xaDwJoin(
      [
        xaDwU8(2n),
        xaDwU32(head(sr)),
        xaDwU32(nth(1n, s)),
        xaDwU32(nth(2n, s)),
        xaDwU32(nth(3n, s)),
        xaDwU32(nth(4n, s))
      ]
    );
    return xaBeWasmDwSubDies(tail(subs), tail(sr), cons(die, acc));
  }
}

/** Emit statement-level line-program opcodes for one subprogram's exact `(rel-off . src)` list. */
// local
function xaBeWasmDwLineStmts(stmts: unknown, sz: unknown, curRel: unknown, curFile: unknown, curLine: unknown, acc: unknown): unknown {
  if ((stmts === null)) {
    return cons(curRel, acc);
  } else {
    const r = head(stmts);
    const ro = head(r);
    const src = tail(r);
    const f = xaDwsSrcFile(src);
    const l = xaDwsSrcLine(src);
    if (((ro <= curRel) || (ro >= sz) || (f <= 0n) || (l <= 0n) || ((f === curFile) && (l === curLine)))) {
      return xaBeWasmDwLineStmts(tail(stmts), sz, curRel, curFile, curLine, acc);
    } else {
      const a1 = ((f === curFile) ? acc : cons(xaDwUleb(f), cons(xaDwU8(4n), acc)));
      const a2 = ((l === curLine) ? a1 : cons(xaDwSleb(al_wrap((l - curLine))), cons(xaDwU8(3n), a1)));
      const a3 = cons(xaDwU8(1n), cons(xaDwUleb(al_wrap((ro - curRel))), cons(xaDwU8(2n), a2)));
      return xaBeWasmDwLineStmts(tail(stmts), sz, ro, f, l, a3);
    }
  }
}

/** Emit `.debug_line` sequences for all subprograms `subs` (`addr_size = 4`, Code-section-relative PCs). */
// local
function xaBeWasmDwLineSeqs(subs: unknown, acc: unknown): unknown {
  if ((subs === null)) {
    return xaDwJoin(reverse(acc));
  } else {
    const s = head(subs);
    const f = nth(1n, s);
    const l = nth(2n, s);
    const low = nth(3n, s);
    const sz = nth(4n, s);
    const stmts = nth(5n, s);
    const a0 = cons(
      xaDwU8(1n),
      cons(
        xaDwSleb(al_wrap((l - 1n))),
        cons(
          xaDwU8(3n),
          cons(
            xaDwUleb(f),
            cons(xaDwU8(4n), cons(xaDwU32(low), cons(xaDwU8(2n), cons(xaDwU8(5n), cons(xaDwU8(0n), acc)))))
          )
        )
      )
    );
    const sr = xaBeWasmDwLineStmts(stmts, sz, 0n, f, l, a0);
    const a1 = cons(
      xaDwU8(1n),
      cons(
        xaDwU8(1n),
        cons(xaDwU8(0n), cons(xaDwUleb(al_wrap((sz - head(sr)))), cons(xaDwU8(2n), tail(sr))))
      )
    );
    return xaBeWasmDwLineSeqs(tail(subs), a1);
  }
}

/** Build DWARF v4 `.debug_line` payload for `subs` and source file list `usrcs`. */
// local
function xaBeWasmDwLine(subs: unknown, usrcs: unknown): unknown {
  const files = ((usrcs === null) ? ["<alien>"] : usrcs);
  const pro = xaDwJoin(
    [
      xaDwU8(1n),
      xaDwU8(1n),
      xaDwU8(1n),
      xaDwU8(251n),
      xaDwU8(14n),
      xaDwU8(13n),
      xaDwU8(0n),
      xaDwU8(1n),
      xaDwU8(1n),
      xaDwU8(1n),
      xaDwU8(1n),
      xaDwU8(0n),
      xaDwU8(0n),
      xaDwU8(0n),
      xaDwU8(1n),
      xaDwU8(0n),
      xaDwU8(0n),
      xaDwU8(1n),
      xaDwU8(0n),
      xaDwLineFiles(files, null)
    ]
  );
  const prog = xaBeWasmDwLineSeqs(subs, null);
  const ulen = al_wrap((al_wrap((6n + al_len(pro))) + al_len(prog)));
  return xaDwJoin([xaDwU32(ulen), xaDwU16(4n), xaDwU32(al_len(pro)), pro, prog]);
}

/**
 * Build WebAssembly DWARF v4 custom sections (`.debug_abbrev`, `.debug_info`, `.debug_line`, `.debug_str`)
 * when `-g` (`dbg`) is active; returns `nil` (zero bytes) when `dbg` is `nil`.
 */
/** @caps (!fs-ro !try) */
export function xaBeWasmDwarfCustoms(funcs: unknown, allNames: unknown, dbgRows: unknown, nimp: unknown, uStart: unknown, uEnd: unknown, remap: unknown, dbg: unknown): unknown {
  if ((dbg === null)) {
    return null;
  } else {
    const disp = xaDwDisplay(dbg);
    const cdir = al_at(disp, 0n);
    const usrcs = al_at(disp, 1n);
    const scan = xaDwScanSources(nth(1n, dbg));
    const lmap = al_at(scan, 0n);
    const spans = xaObjWasmCodeSpans(funcs);
    const kept = xaBeWasmKeepNames(allNames, 0n, remap, null);
    const fnames = xaBeWasmDropN(kept, nimp);
    const uset = xaBeWasmDwUserSet(uStart, uEnd, remap, new Map());
    const subs = xaBeWasmDwSubs(spans, fnames, dbgRows, uset, lmap, nimp, null);
    const bnds = ((subs === null) ? cons(0n, 0n) : xaBeWasmDwBounds(subs, nth(3n, head(subs)), 0n));
    const cuLo = head(bnds);
    const cuSz = al_wrap((tail(bnds) - cuLo));
    const st0 = [mapPut(new Map(), "", 0n), [xaDwU8(0n)], 1n];
    const p0 = xaBeWasmDwStr(xaDwProducer(), st0);
    const p1 = xaBeWasmDwStr((pairp(usrcs) ? head(usrcs) : "<alien>"), tail(p0));
    const p2 = xaBeWasmDwStr(cdir, tail(p1));
    const sd = xaBeWasmDwSubDies(subs, tail(p2), null);
    const cuDie = xaDwJoin(
      [
        xaDwU8(1n),
        xaDwU32(head(p0)),
        xaDwU16(xaDwLang()),
        xaDwU32(head(p1)),
        xaDwU32(head(p2)),
        xaDwU32(0n),
        xaDwU32(cuLo),
        xaDwU32(cuSz)
      ]
    );
    const body = xaDwJoin(cons(cuDie, xaAppendFast(head(sd), [xaDwU8(0n)])));
    const info = xaDwJoin([xaDwU32(al_wrap((7n + al_len(body)))), xaDwU16(4n), xaDwU32(0n), xaDwU8(4n), body]);
    const abbrev = xaBeWasmDwAbbrev();
    const line = xaBeWasmDwLine(subs, usrcs);
    const dstr = xaDwJoin(reverse(nth(1n, tail(sd))));
    return [[".debug_abbrev", abbrev], [".debug_info", info], [".debug_line", line], [".debug_str", dstr]];
  }
}

/** AIR fixture testing indexed `mchk-skip` firing on same-width RMW and NOT firing on mixed-width accesses. */
// local
function xaBeWasmP4MchkFixture(): unknown {
  return [
    sym("air-module"),
    sym("wasmp4mchk"),
    [
      sym("func"),
      sym("rmw_same"),
      [[sym("p"), sym("ptr")], [sym("i"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), [sym("effects"), sym("read"), sym("write"), sym("trap")], [sym("caps")]],
      [
        sym("block"),
        sym("entry"),
        [[sym("p"), sym("ptr")], [sym("i"), sym("i64")]],
        [
          sym("="),
          [sym("x"), sym("i64")],
          [sym("l.loadx"), [sym("type"), sym("i64")], sym("p"), sym("i"), [sym("i"), 8n], [sym("i"), 16n]]
        ],
        [sym("="), [sym("y"), sym("i64")], [sym("l.add"), sym("x"), [sym("i"), 1n]]],
        [
          sym("l.storex"),
          [sym("type"), sym("i64")],
          sym("p"),
          sym("i"),
          [sym("i"), 8n],
          [sym("i"), 16n],
          sym("y")
        ],
        [sym("ret"), sym("y")]
      ]
    ],
    [
      sym("func"),
      sym("rmw_diff"),
      [[sym("p"), sym("ptr")], [sym("i"), sym("i64")], [sym("j"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), [sym("effects"), sym("read"), sym("write"), sym("trap")], [sym("caps")]],
      [
        sym("block"),
        sym("entry"),
        [[sym("p"), sym("ptr")], [sym("i"), sym("i64")], [sym("j"), sym("i64")]],
        [
          sym("="),
          [sym("x"), sym("i64")],
          [sym("l.loadx"), [sym("type"), sym("i64")], sym("p"), sym("i"), [sym("i"), 8n], [sym("i"), 16n]]
        ],
        [sym("="), [sym("y"), sym("i64")], [sym("l.add"), sym("x"), [sym("i"), 1n]]],
        [
          sym("l.storex"),
          [sym("type"), sym("i64")],
          sym("p"),
          sym("j"),
          [sym("i"), 8n],
          [sym("i"), 16n],
          sym("y")
        ],
        [sym("ret"), sym("y")]
      ]
    ],
    [
      sym("func"),
      sym("mix_idx"),
      [[sym("p"), sym("ptr")], [sym("i"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), [sym("effects"), sym("read"), sym("write"), sym("trap")], [sym("caps")]],
      [
        sym("block"),
        sym("entry"),
        [[sym("p"), sym("ptr")], [sym("i"), sym("i64")]],
        [
          sym("="),
          [sym("b"), sym("i8")],
          [sym("l.loadx"), [sym("type"), sym("i8")], sym("p"), sym("i"), [sym("i"), 1n], [sym("i"), 16n]]
        ],
        [sym("="), [sym("x"), sym("i64")], [sym("l.zext"), [sym("type"), sym("i64")], sym("b")]],
        [
          sym("l.storex"),
          [sym("type"), sym("i64")],
          sym("p"),
          sym("i"),
          [sym("i"), 1n],
          [sym("i"), 16n],
          sym("x")
        ],
        [sym("ret"), sym("x")]
      ]
    ],
    [
      sym("func"),
      sym("mix_fix"),
      [[sym("p"), sym("ptr")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), [sym("effects"), sym("read"), sym("write"), sym("trap")], [sym("caps")]],
      [
        sym("block"),
        sym("entry"),
        [[sym("p"), sym("ptr")]],
        [
          sym("="),
          [sym("b"), sym("i8")],
          [sym("l.load"), [sym("type"), sym("i8")], sym("p"), [sym("i"), 16n]]
        ],
        [sym("="), [sym("x"), sym("i64")], [sym("l.zext"), [sym("type"), sym("i64")], sym("b")]],
        [sym("l.store"), [sym("type"), sym("i64")], sym("p"), [sym("i"), 16n], sym("x")],
        [sym("ret"), sym("x")]
      ]
    ]
  ];
}

/** Count `mchk-skip` entries for AIR function `fn`. */
// local
function xaBeWasmP4SkipCnt(fn: unknown): unknown {
  const mc = mapPut(new Map(), "nogc", new Map());
  const fx_2 = xaBeWasmMkFx(fn, null, null, null, mc);
  const sk = (fx_2.get("mchk-skip") ?? null);
  if ((sk === null)) {
    return 0n;
  } else {
    return al_len(sk);
  }
}

/**
 * CLI self-test (`alien-compiler --call xa-be-wasm-p4-selftest-cli`) verifying indexed check skip, mixed-width guard,
 * and compile-time shadow-stack capacity fail-closed check under `--wasm-compact` and default builds.
 */
/** @caps (!io !try) */
export function xaBeWasmP4SelftestCli(): unknown {
  const parsed = xaAirParseMod(xaBeWasmP4MchkFixture());
  const m = (al_truthy(xaAirErrP(parsed)) ? (() => { throw new Error(tail(parsed)); })() : tail(parsed));
  const chk = xaAirVerifyModOpts(m, true);
  const fs = (
    al_truthy(head(chk))
      ? xaAirModFuncs(m)
      : (() => { throw new Error(xaAirDrvJoinErrs(nth(1n, chk), "")); })()
  );
  const cSame = xaBeWasmP4SkipCnt(nth(0n, fs));
  const cDiff = xaBeWasmP4SkipCnt(nth(1n, fs));
  const cMixi = xaBeWasmP4SkipCnt(nth(2n, fs));
  const cMixf = xaBeWasmP4SkipCnt(nth(3n, fs));
  const mcCmp = mapPut(new Map(), "wo", mapPut(new Map(), "compact", true));
  const mcDef = mapPut(new Map(), "wo", new Map());
  const _1 = (
    ((cSame === 1n) && (cDiff === 0n) && (cMixi === 0n) && (cMixf === 0n))
      ? true
      : (() => { throw new Error(("p4 mchk-skip mismatch: " + formatSexp([cSame, cDiff, cMixi, cMixf]))); })()
  );
  const _2 = xaBeWasmQCheckCap(16n, mcCmp);
  const _3 = xaBeWasmQCheckCap(20000n, mcDef);
  const rCmp = xaTry(
    (() => {
      return xaBeWasmQCheckCap(20000n, mcCmp);
    })
  );
  const rDef = xaTry(
    (() => {
      return xaBeWasmQCheckCap(150000n, mcDef);
    })
  );
  if ((al_eq(al_at(rCmp, 0n), sym("err")) && al_eq(al_at(rDef, 0n), sym("err")))) {
    print("[PASS] wasm p4 mchk-skip + mixed-width + shadow-cap self-test");
    return 0n;
  } else {
    throw new Error(("p4 shadow-cap guard did not fail closed: " + formatSexp([rCmp, rDef])));
  }
}

/** Verify a 0-param non-handler 1-inst compare-and-branch block `(= (c b1) (op (var lhs) (imm-i imm))) ; (br c ok err)`. */
// local
function xaBeWasmGdAdtCmpBrP(blk: unknown, op: unknown, lhs: unknown, imm: unknown, ok: unknown, err: unknown, uc: unknown): unknown {
  if (((blk === null) ||
    pairp(xaAirBlkParams(blk)) ||
    al_truthy(xaAirVHasAttrP(xaAirBlkAttrs(blk), "handler")) ||
    (!(xaAirVNinsts(xaAirBlkInsts(blk)) === 1n)))) {
    return null;
  } else {
    const i0 = xaAirVInstAt(xaAirBlkInsts(blk), 0n);
    const c = xaBeWasmGdDst(i0);
    const a0 = xaAirInstArgs(i0);
    const tm = xaAirBlkTerm(blk);
    const ta = (((!(tm === null)) && al_equal(al_str(xaAirTermOp(tm)), "br")) ? xaAirTermArgs(tm) : null);
    return (
      al_truthy(c)
        ? (
          al_equal((uc.get(c) ?? null), 1n) &&
          (
            al_equal(al_str(xaAirInstOp(i0)), op) &&
            (
              al_bool((xaListLen(a0) === 2n)) &&
              (
                al_eq(xaAirVOpTag(nth(0n, a0)), sym("var")) &&
                (
                  al_equal(xaAirVOpArg1(nth(0n, a0)), lhs) &&
                  (
                    al_eq(xaAirVOpTag(nth(1n, a0)), sym("imm-i")) &&
                    (
                      al_equal(xaAirVOpArg1(nth(1n, a0)), imm) &&
                      (
                        al_bool((xaListLen(ta) === 3n)) &&
                        (
                          al_eq(xaAirVOpTag(nth(0n, ta)), sym("var")) &&
                          (
                            al_equal(xaAirVOpArg1(nth(0n, ta)), c) &&
                            (
                              al_equal(nth(1n, nth(1n, ta)), ok) &&
                              (
                                al_bool((nth(2n, nth(1n, ta)) === null)) &&
                                (al_equal(nth(1n, nth(2n, ta)), err) && al_bool((nth(2n, nth(2n, ta)) === null)))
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
        : null
    );
  }
}

/** Verify a 0-param non-handler 3-inst BigInt compare block (`call.rt rnm a0 a1; l.val.bits; l.ne 7; br ok err`). */
// local
function xaBeWasmGdAdtRtBrP(blk: unknown, rnm: unknown, a0: unknown, a1: unknown, ok: unknown, err: unknown, uc: unknown): unknown {
  if (((blk === null) ||
    pairp(xaAirBlkParams(blk)) ||
    al_truthy(xaAirVHasAttrP(xaAirBlkAttrs(blk), "handler")) ||
    (!(xaAirVNinsts(xaAirBlkInsts(blk)) === 3n)))) {
    return null;
  } else {
    const is = xaAirBlkInsts(blk);
    const i0 = xaAirVInstAt(is, 0n);
    const i1 = xaAirVInstAt(is, 1n);
    const i2 = xaAirVInstAt(is, 2n);
    const r = xaBeWasmGdDst(i0);
    const w = xaBeWasmGdDst(i1);
    const c = xaBeWasmGdDst(i2);
    const g0 = xaAirInstArgs(i0);
    const g1 = xaAirInstArgs(i1);
    const g2 = xaAirInstArgs(i2);
    const tm = xaAirBlkTerm(blk);
    const ta = (((!(tm === null)) && al_equal(al_str(xaAirTermOp(tm)), "br")) ? xaAirTermArgs(tm) : null);
    return (
      al_truthy(r)
        ? (
          al_truthy(w)
            ? (
              al_truthy(c)
                ? (
                  al_equal((uc.get(r) ?? null), 1n) &&
                  (
                    al_equal((uc.get(w) ?? null), 1n) &&
                    (
                      al_equal((uc.get(c) ?? null), 1n) &&
                      (
                        al_equal(al_str(xaAirInstOp(i0)), "call.rt") &&
                        (
                          al_bool((xaListLen(g0) === 3n)) &&
                          (
                            al_eq(xaAirVOpTag(nth(0n, g0)), sym("imm-sym")) &&
                            (
                              al_equal(al_str(xaAirVOpArg1(nth(0n, g0))), rnm) &&
                              (
                                al_eq(xaAirVOpTag(nth(1n, g0)), sym("var")) &&
                                (
                                  al_equal(xaAirVOpArg1(nth(1n, g0)), a0) &&
                                  (
                                    al_eq(xaAirVOpTag(nth(2n, g0)), sym("var")) &&
                                    (
                                      al_equal(xaAirVOpArg1(nth(2n, g0)), a1) &&
                                      (
                                        al_equal(al_str(xaAirInstOp(i1)), "l.val.bits") &&
                                        (
                                          al_bool((xaListLen(g1) === 1n)) &&
                                          (
                                            al_eq(xaAirVOpTag(head(g1)), sym("var")) &&
                                            (
                                              al_equal(xaAirVOpArg1(head(g1)), r) &&
                                              (
                                                al_equal(al_str(xaAirInstOp(i2)), "l.ne") &&
                                                (
                                                  al_bool((xaListLen(g2) === 2n)) &&
                                                  (
                                                    al_eq(xaAirVOpTag(nth(0n, g2)), sym("var")) &&
                                                    (
                                                      al_equal(xaAirVOpArg1(nth(0n, g2)), w) &&
                                                      (
                                                        al_eq(xaAirVOpTag(nth(1n, g2)), sym("imm-i")) &&
                                                        (
                                                          al_equal(xaAirVOpArg1(nth(1n, g2)), 7n) &&
                                                          (
                                                            al_bool((xaListLen(ta) === 3n)) &&
                                                            (
                                                              al_eq(xaAirVOpTag(nth(0n, ta)), sym("var")) &&
                                                              (
                                                                al_equal(xaAirVOpArg1(nth(0n, ta)), c) &&
                                                                (
                                                                  al_equal(nth(1n, nth(1n, ta)), ok) &&
                                                                  (
                                                                    al_bool((nth(2n, nth(1n, ta)) === null)) &&
                                                                    (al_equal(nth(1n, nth(2n, ta)), err) && al_bool((nth(2n, nth(2n, ta)) === null)))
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
                : null
            )
            : null
        )
        : null
    );
  }
}

/** Verify upper-bound tail `b14 -> {b15, blt} -> {ok, err}` of the ADT slow BigInt range check. */
// local
function xaBeWasmGdAdtHiOkP(b14: unknown, tv: unknown, hi_w: unknown, ok: unknown, err: unknown, bmap: unknown, uc: unknown): unknown {
  if (((b14 === null) ||
    pairp(xaAirBlkParams(b14)) ||
    al_truthy(xaAirVHasAttrP(xaAirBlkAttrs(b14), "handler")) ||
    (!(xaAirVNinsts(xaAirBlkInsts(b14)) === 4n)))) {
    return null;
  } else {
    const is = xaAirBlkInsts(b14);
    const n0 = xaAirVInstAt(is, 0n);
    const n1 = xaAirVInstAt(is, 1n);
    const n2 = xaAirVInstAt(is, 2n);
    const n3 = xaAirVInstAt(is, 3n);
    const v21 = xaBeWasmGdDst(n0);
    const w14 = xaBeWasmGdDst(n1);
    const t14 = xaBeWasmGdDst(n2);
    const c14 = xaBeWasmGdDst(n3);
    const a0 = xaAirInstArgs(n0);
    const a1 = xaAirInstArgs(n1);
    const a2 = xaAirInstArgs(n2);
    const a3 = xaAirInstArgs(n3);
    const tm = xaAirBlkTerm(b14);
    const ta = (((!(tm === null)) && al_equal(al_str(xaAirTermOp(tm)), "br")) ? xaAirTermArgs(tm) : null);
    return (
      al_truthy(v21)
        ? (
          al_truthy(w14)
            ? (
              al_truthy(t14)
                ? (
                  al_truthy(c14)
                    ? (
                      al_equal((uc.get(v21) ?? null), 1n)
                        ? (
                          al_equal((uc.get(w14) ?? null), 2n)
                            ? (
                              al_equal((uc.get(t14) ?? null), 1n)
                                ? (
                                  al_equal((uc.get(c14) ?? null), 1n)
                                    ? (
                                      al_equal(al_str(xaAirInstOp(n0)), "h.const")
                                        ? (
                                          (xaListLen(a0) === 1n)
                                            ? (
                                              al_eq(xaAirVOpTag(head(a0)), sym("imm-i"))
                                                ? (
                                                  al_equal(xaAirVOpArg1(head(a0)), (hi_w >> 3n))
                                                    ? (
                                                      al_equal(al_str(xaAirInstOp(n1)), "l.val.bits")
                                                        ? (
                                                          (xaListLen(a1) === 1n)
                                                            ? (
                                                              al_eq(xaAirVOpTag(head(a1)), sym("var"))
                                                                ? (
                                                                  al_equal(xaAirVOpArg1(head(a1)), tv)
                                                                    ? (
                                                                      al_equal(al_str(xaAirInstOp(n2)), "l.and")
                                                                        ? (
                                                                          (xaListLen(a2) === 2n)
                                                                            ? (
                                                                              al_eq(xaAirVOpTag(nth(0n, a2)), sym("var"))
                                                                                ? (
                                                                                  al_equal(xaAirVOpArg1(nth(0n, a2)), w14)
                                                                                    ? (
                                                                                      al_eq(xaAirVOpTag(nth(1n, a2)), sym("imm-i"))
                                                                                        ? (
                                                                                          al_equal(xaAirVOpArg1(nth(1n, a2)), 7n)
                                                                                            ? (
                                                                                              al_equal(al_str(xaAirInstOp(n3)), "l.eq")
                                                                                                ? (
                                                                                                  (xaListLen(a3) === 2n)
                                                                                                    ? (
                                                                                                      al_eq(xaAirVOpTag(nth(0n, a3)), sym("var"))
                                                                                                        ? (
                                                                                                          al_equal(xaAirVOpArg1(nth(0n, a3)), t14)
                                                                                                            ? (
                                                                                                              al_eq(xaAirVOpTag(nth(1n, a3)), sym("imm-i"))
                                                                                                                ? (
                                                                                                                  al_equal(xaAirVOpArg1(nth(1n, a3)), 0n)
                                                                                                                    ? (
                                                                                                                      (xaListLen(ta) === 3n)
                                                                                                                        ? (
                                                                                                                          al_eq(xaAirVOpTag(nth(0n, ta)), sym("var"))
                                                                                                                            ? (
                                                                                                                              al_equal(xaAirVOpArg1(nth(0n, ta)), c14)
                                                                                                                                ? (
                                                                                                                                  (nth(2n, nth(1n, ta)) === null)
                                                                                                                                    ? (
                                                                                                                                      (nth(2n, nth(2n, ta)) === null)
                                                                                                                                        ? (
                                                                                                                                          al_truthy(xaBeWasmGdAdtCmpBrP((bmap.get(nth(1n, nth(1n, ta))) ?? null), "l.lt", w14, hi_w, ok, err, uc))
                                                                                                                                            ? xaBeWasmGdAdtRtBrP((bmap.get(nth(1n, nth(2n, ta))) ?? null), "rt_b_lt", tv, v21, ok, err, uc)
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
  }
}

/**
 * Verify every block, operand, truth conversion, and use-count in the ADT slow BigInt range check
 * (`b_big -> b_j -> b_a13 -> {b12, bge} -> b14 -> {b15, blt}`) so tag-6 BigInts are provably rejected.
 */
export function xaBeWasmGdAdtSlowOkP(b_big: unknown, b_j: unknown, bj_nm: unknown, tv: unknown, tb: unknown, ta: unknown, ct0: unknown, lo_w: unknown, hi_w: unknown, ok: unknown, err: unknown, bmap: unknown, uc: unknown): unknown {
  if (((b_big === null) ||
    (b_j === null) ||
    pairp(xaAirBlkParams(b_big)) ||
    al_truthy(xaAirVHasAttrP(xaAirBlkAttrs(b_big), "handler")) ||
    al_truthy(xaAirVHasAttrP(xaAirBlkAttrs(b_j), "handler")) ||
    (!(xaAirVNinsts(xaAirBlkInsts(b_big)) === 1n)) ||
    (!(xaListLen(xaAirBlkParams(b_j)) === 1n)) ||
    (!(xaAirVNinsts(xaAirBlkInsts(b_j)) === 0n)))) {
    return null;
  } else {
    const j0 = xaAirVInstAt(xaAirBlkInsts(b_big), 0n);
    const j0d = xaBeWasmGdDst(j0);
    const ja0 = xaAirInstArgs(j0);
    const jp = head(head(xaAirBlkParams(b_j)));
    const tm1 = xaAirBlkTerm(b_big);
    const tm2 = xaAirBlkTerm(b_j);
    const t2a = (((!(tm2 === null)) && al_equal(al_str(xaAirTermOp(tm2)), "br")) ? xaAirTermArgs(tm2) : null);
    const tm2Ok = (
      al_equal((uc.get(jp) ?? null), 1n) &&
      (
        al_bool((xaListLen(t2a) === 3n)) &&
        (
          al_eq(xaAirVOpTag(nth(0n, t2a)), sym("var")) &&
          (
            al_equal(xaAirVOpArg1(nth(0n, t2a)), jp) &&
            (
              al_bool((nth(2n, nth(1n, t2a)) === null)) &&
              (al_equal(nth(1n, nth(2n, t2a)), err) && al_bool((nth(2n, nth(2n, t2a)) === null)))
            )
          )
        )
      )
    );
    const a13Nm = (al_truthy(tm2Ok) ? nth(1n, nth(1n, t2a)) : null);
    const tm1Op = ((tm1 === null) ? "" : al_str(xaAirTermOp(tm1)));
    const t1a = ((tm1 === null) ? null : xaAirTermArgs(tm1));
    const tm1Ok = (
      al_truthy(j0d)
        ? (
          al_equal((uc.get(j0d) ?? null), 1n) &&
          (
            (
              al_equal(tm1Op, "jump") &&
              (
                al_bool((xaListLen(t1a) === 1n)) &&
                (
                  al_eq(head(head(t1a)), sym("blk-ref")) &&
                  (
                    al_equal(nth(1n, head(t1a)), bj_nm) &&
                    (
                      al_bool((xaListLen(nth(2n, head(t1a))) === 1n)) &&
                      (
                        al_eq(xaAirVOpTag(head(nth(2n, head(t1a)))), sym("var")) &&
                        al_equal(xaAirVOpArg1(head(nth(2n, head(t1a)))), j0d)
                      )
                    )
                  )
                )
              )
            ) ||
            (
              al_equal(tm1Op, "br") &&
              (
                al_bool((xaListLen(t1a) === 3n)) &&
                (
                  al_eq(xaAirVOpTag(nth(0n, t1a)), sym("var")) &&
                  (
                    al_equal(xaAirVOpArg1(nth(0n, t1a)), j0d) &&
                    (
                      al_equal(nth(1n, nth(1n, t1a)), a13Nm) &&
                      (
                        al_bool((nth(2n, nth(1n, t1a)) === null)) &&
                        (al_equal(nth(1n, nth(2n, t1a)), err) && al_bool((nth(2n, nth(2n, t1a)) === null)))
                      )
                    )
                  )
                )
              )
            )
          )
        )
        : null
    );
    const b_a13 = (
      (al_truthy(tm1Ok) &&
        al_truthy(tm2Ok) &&
        al_equal(al_str(xaAirInstOp(j0)), "l.eq") &&
        (xaListLen(ja0) === 2n) &&
        al_eq(xaAirVOpTag(nth(0n, ja0)), sym("var")) &&
        al_equal(xaAirVOpArg1(nth(0n, ja0)), ta) &&
        al_eq(xaAirVOpTag(nth(1n, ja0)), sym("imm-i")) &&
        al_equal(xaAirVOpArg1(nth(1n, ja0)), 6n))
        ? (bmap.get(a13Nm) ?? null)
        : null
    );
    if (((!(b_a13 === null)) &&
      (xaAirBlkParams(b_a13) === null) &&
      (!(al_truthy(xaAirVHasAttrP(xaAirBlkAttrs(b_a13), "handler")))) &&
      (xaAirVNinsts(xaAirBlkInsts(b_a13)) === 1n))) {
      const k0 = xaAirVInstAt(xaAirBlkInsts(b_a13), 0n);
      const v19 = xaBeWasmGdDst(k0);
      const ka0 = xaAirInstArgs(k0);
      const tm3 = xaAirBlkTerm(b_a13);
      const t3a = (((!(tm3 === null)) && al_equal(al_str(xaAirTermOp(tm3)), "br")) ? xaAirTermArgs(tm3) : null);
      if ((al_truthy(v19) &&
        al_equal((uc.get(v19) ?? null), 1n) &&
        al_equal(al_str(xaAirInstOp(k0)), "h.const") &&
        (xaListLen(ka0) === 1n) &&
        al_eq(xaAirVOpTag(head(ka0)), sym("imm-i")) &&
        al_equal(xaAirVOpArg1(head(ka0)), (lo_w >> 3n)) &&
        (xaListLen(t3a) === 3n) &&
        al_eq(xaAirVOpTag(nth(0n, t3a)), sym("var")) &&
        al_equal(xaAirVOpArg1(nth(0n, t3a)), ct0) &&
        (nth(2n, nth(1n, t3a)) === null) &&
        (nth(2n, nth(2n, t3a)) === null))) {
        const b12 = (bmap.get(nth(1n, nth(1n, t3a))) ?? null);
        const bge = (bmap.get(nth(1n, nth(2n, t3a))) ?? null);
        const t12 = (
          ((!(b12 === null)) &&
            (!(xaAirBlkTerm(b12) === null)) &&
            al_equal(al_str(xaAirTermOp(xaAirBlkTerm(b12))), "br"))
            ? xaAirTermArgs(xaAirBlkTerm(b12))
            : null
        );
        const b14Nm = ((xaListLen(t12) === 3n) ? nth(1n, nth(1n, t12)) : null);
        return (
          (!(b14Nm === null))
            ? (
              al_truthy(xaBeWasmGdAdtCmpBrP(b12, "l.ge", tb, lo_w, b14Nm, err, uc))
                ? (
                  al_truthy(xaBeWasmGdAdtRtBrP(bge, "rt_b_ge", tv, v19, b14Nm, err, uc))
                    ? xaBeWasmGdAdtHiOkP((bmap.get(b14Nm) ?? null), tv, hi_w, ok, err, bmap, uc)
                    : null
                )
                : null
            )
            : null
        );
      } else {
        return null;
      }
    } else {
      return null;
    }
  }
}

/** Increment incoming edge counts in `m` for every `(blk-ref tgt ...)` operand in terminator args `ops`. */
// local
function xaBeWasmGdPredOps(ops: unknown, m: unknown): unknown {
  if ((ops === null)) {
    return m;
  } else {
    const x = head(ops);
    if ((pairp(x) && al_eq(head(x), sym("blk-ref")))) {
      const tn = nth(1n, x);
      const c = (m.get(tn) ?? null);
      return xaBeWasmGdPredOps(tail(ops), mapPut(m, tn, ((c === null) ? 1n : al_wrap((c + 1n)))));
    } else if ((pairp(x) &&
      al_eq(head(x), sym("sw-arm")) &&
      pairp(nth(2n, x)) &&
      al_eq(head(nth(2n, x)), sym("blk-ref")))) {
      const tn = nth(1n, nth(2n, x));
      const c = (m.get(tn) ?? null);
      return xaBeWasmGdPredOps(tail(ops), mapPut(m, tn, ((c === null) ? 1n : al_wrap((c + 1n)))));
    } else {
      return xaBeWasmGdPredOps(tail(ops), m);
    }
  }
}

/** Count incoming terminator edge references for every block across `blks[bi..nb-1]`. */
export function xaBeWasmGdPredCounts(blks: unknown, bi: unknown, nb: unknown, m: unknown): unknown {
  if ((bi >= nb)) {
    return m;
  } else {
    const tm = xaAirBlkTerm(xaAirVBlkAt(blks, bi));
    return xaBeWasmGdPredCounts(blks, al_wrap((bi + 1n)), nb, ((tm === null) ? m : xaBeWasmGdPredOps(xaAirTermArgs(tm), m)));
  }
}

/** Match a 0-param 1-inst non-handler jump block `(= (r val) (l.load (type val) v (i off))) ; (jump j r)` with `uc[r]==1`. */
export function xaBeWasmDmLoadJump(blk: unknown, uc: unknown): unknown {
  if (((blk === null) ||
    pairp(xaAirBlkParams(blk)) ||
    al_truthy(xaAirVHasAttrP(xaAirBlkAttrs(blk), "handler")) ||
    (!(xaAirVNinsts(xaAirBlkInsts(blk)) === 1n)))) {
    return null;
  } else {
    const i0 = xaAirVInstAt(xaAirBlkInsts(blk), 0n);
    const dn = xaBeWasmGdDst(i0);
    const a0 = xaAirInstArgs(i0);
    const tm = xaAirBlkTerm(blk);
    const ta = (((!(tm === null)) && al_equal(al_str(xaAirTermOp(tm)), "jump")) ? xaAirTermArgs(tm) : null);
    if ((al_truthy(dn) &&
      al_equal((uc.get(dn) ?? null), 1n) &&
      al_equal(al_str(xaAirInstOp(i0)), "l.load") &&
      (xaListLen(a0) === 3n) &&
      al_equal(xaAirVOpArg1(nth(0n, a0)), "val") &&
      al_eq(xaAirVOpTag(nth(1n, a0)), sym("var")) &&
      al_eq(xaAirVOpTag(nth(2n, a0)), sym("imm-i")) &&
      (xaListLen(ta) === 1n) &&
      al_eq(head(head(ta)), sym("blk-ref")) &&
      (xaListLen(nth(2n, head(ta))) === 1n) &&
      al_eq(xaAirVOpTag(head(nth(2n, head(ta)))), sym("var")) &&
      al_equal(xaAirVOpArg1(head(nth(2n, head(ta)))), dn))) {
      return [xaAirVOpArg1(nth(1n, a0)), xaAirVOpArg1(nth(2n, a0)), nth(1n, head(ta))];
    } else {
      return null;
    }
  }
}

/** Match a 0-param 1-inst non-handler jump block `(= (r val) (call.rt (sym rnm) args...)) ; (jump j r [(i 0)])` with `uc[r]==1`. */
export function xaBeWasmDmRtJump(blk: unknown, uc: unknown): unknown {
  if (((blk === null) ||
    pairp(xaAirBlkParams(blk)) ||
    al_truthy(xaAirVHasAttrP(xaAirBlkAttrs(blk), "handler")) ||
    (!(xaAirVNinsts(xaAirBlkInsts(blk)) === 1n)))) {
    return null;
  } else {
    const i0 = xaAirVInstAt(xaAirBlkInsts(blk), 0n);
    const dn = xaBeWasmGdDst(i0);
    const a0 = xaAirInstArgs(i0);
    const tm = xaAirBlkTerm(blk);
    const ta = (((!(tm === null)) && al_equal(al_str(xaAirTermOp(tm)), "jump")) ? xaAirTermArgs(tm) : null);
    const ja = (((xaListLen(ta) === 1n) && al_eq(head(head(ta)), sym("blk-ref"))) ? nth(2n, head(ta)) : null);
    const ex = (pairp(ja) ? tail(ja) : null);
    if ((al_truthy(dn) &&
      al_equal((uc.get(dn) ?? null), 1n) &&
      al_equal(al_str(xaAirInstOp(i0)), "call.rt") &&
      pairp(a0) &&
      al_eq(xaAirVOpTag(head(a0)), sym("imm-sym")) &&
      pairp(ja) &&
      al_eq(xaAirVOpTag(head(ja)), sym("var")) &&
      al_equal(xaAirVOpArg1(head(ja)), dn) &&
      ((ex === null) ||
        ((tail(ex) === null) &&
          al_eq(xaAirVOpTag(head(ex)), sym("imm-i")) &&
          al_equal(xaAirVOpArg1(head(ex)), 0n))))) {
      return [al_str(xaAirVOpArg1(head(a0))), tail(a0), nth(1n, head(ta)), ex];
    } else {
      return null;
    }
  }
}

/** Match a 0-param non-handler 1-inst `l.eq` branch block `(= (c b1) (l.eq (var lhs) (imm-i imm))) ; (br c t f)` with `uc[c]==1`. */
// local
function xaBeWasmDmEqBr(blk: unknown, lhs: unknown, imm: unknown, uc: unknown): unknown {
  if (((blk === null) ||
    pairp(xaAirBlkParams(blk)) ||
    al_truthy(xaAirVHasAttrP(xaAirBlkAttrs(blk), "handler")) ||
    (!(xaAirVNinsts(xaAirBlkInsts(blk)) === 1n)))) {
    return null;
  } else {
    const i0 = xaAirVInstAt(xaAirBlkInsts(blk), 0n);
    const c = xaBeWasmGdDst(i0);
    const a0 = xaAirInstArgs(i0);
    const tm = xaAirBlkTerm(blk);
    const ta = (((!(tm === null)) && al_equal(al_str(xaAirTermOp(tm)), "br")) ? xaAirTermArgs(tm) : null);
    if ((al_truthy(c) &&
      al_equal((uc.get(c) ?? null), 1n) &&
      al_equal(al_str(xaAirInstOp(i0)), "l.eq") &&
      (xaListLen(a0) === 2n) &&
      al_eq(xaAirVOpTag(nth(0n, a0)), sym("var")) &&
      al_equal(xaAirVOpArg1(nth(0n, a0)), lhs) &&
      al_eq(xaAirVOpTag(nth(1n, a0)), sym("imm-i")) &&
      ((imm === null) || al_equal(xaAirVOpArg1(nth(1n, a0)), imm)) &&
      (xaListLen(ta) === 3n) &&
      al_eq(xaAirVOpTag(nth(0n, ta)), sym("var")) &&
      al_equal(xaAirVOpArg1(nth(0n, ta)), c) &&
      (nth(2n, nth(1n, ta)) === null) &&
      (nth(2n, nth(2n, ta)) === null))) {
      return [xaAirVOpArg1(nth(1n, a0)), nth(1n, nth(1n, ta)), nth(1n, nth(2n, ta))];
    } else {
      return null;
    }
  }
}

/**
 * Match a 2-arm 1-field ADT dispatch starting at `b` with zero escaping defs and single-predecessor `bt`.
 * Returns `(list v-op vlen-op t0-imm t1-imm ma-str mf-str arm0 arm1)` or nil.
 */
// local
function xaBeWasmGdMatch2Check(is: unknown, ni: unknown, ta: unknown, entry: unknown, bmap: unknown, uc: unknown, inCnt: unknown): unknown {
  if (((ni < 2n) ||
    (!(xaListLen(ta) === 3n)) ||
    (!(al_eq(xaAirVOpTag(nth(0n, ta)), sym("var")))) ||
    (!(nth(2n, nth(1n, ta)) === null)) ||
    (!(nth(2n, nth(2n, ta)) === null)))) {
    return null;
  } else {
    const i0 = xaAirVInstAt(is, al_wrap((ni - 2n)));
    const i1 = xaAirVInstAt(is, al_wrap((ni - 1n)));
    const lb = xaBeWasmGdDst(i0);
    const c0 = xaBeWasmGdDst(i1);
    const a0 = xaAirInstArgs(i0);
    const a1 = xaAirInstArgs(i1);
    const rt0Nm = nth(1n, nth(1n, ta));
    const errNm = nth(1n, nth(2n, ta));
    const rt0 = xaBeWasmDmRtJump((bmap.get(rt0Nm) ?? null), uc);
    const mf = xaBeWasmGdErrStr((bmap.get(errNm) ?? null));
    const btNm = ((rt0 === null) ? null : nth(2n, rt0));
    const bt = (
      (al_truthy(lb) &&
        al_truthy(c0) &&
        al_truthy(rt0) &&
        al_truthy(mf) &&
        al_equal((uc.get(lb) ?? null), 3n) &&
        al_equal((uc.get(c0) ?? null), 1n) &&
        al_equal(al_str(xaAirInstOp(i0)), "l.val.bits") &&
        (xaListLen(a0) === 1n) &&
        al_eq(xaAirVOpTag(head(a0)), sym("var")) &&
        al_equal(al_str(xaAirInstOp(i1)), "l.ge") &&
        (xaListLen(a1) === 2n) &&
        al_eq(xaAirVOpTag(nth(0n, a1)), sym("var")) &&
        al_equal(xaAirVOpArg1(nth(0n, a1)), lb) &&
        al_eq(xaAirVOpTag(nth(1n, a1)), sym("imm-i")) &&
        al_equal(xaAirVOpArg1(nth(1n, a1)), 8n) &&
        al_equal(xaAirVOpArg1(nth(0n, ta)), c0) &&
        al_equal(nth(0n, rt0), "rt_wasm_vref0") &&
        (xaListLen(nth(1n, rt0)) === 1n) &&
        al_eq(xaAirVOpTag(head(nth(1n, rt0))), sym("var")) &&
        (nth(3n, rt0) === null) &&
        (!(al_equal(btNm, entry))) &&
        al_equal((inCnt.get(btNm) ?? null), 1n))
        ? (bmap.get(btNm) ?? null)
        : null
    );
    if (((!(bt === null)) &&
      (!(al_truthy(xaAirVHasAttrP(xaAirBlkAttrs(bt), "handler")))) &&
      (xaListLen(xaAirBlkParams(bt)) === 1n) &&
      (xaAirVNinsts(xaAirBlkInsts(bt)) === 2n) &&
      (!(xaAirBlkTerm(bt) === null)) &&
      al_equal(al_str(xaAirTermOp(xaAirBlkTerm(bt))), "br"))) {
      const tp = head(head(xaAirBlkParams(bt)));
      const tis = xaAirBlkInsts(bt);
      const tta = xaAirTermArgs(xaAirBlkTerm(bt));
      const t0 = xaAirVInstAt(tis, 0n);
      const t1 = xaAirVInstAt(tis, 1n);
      const eb = xaBeWasmGdDst(t0);
      const ce0 = xaBeWasmGdDst(t1);
      const ta0 = xaAirInstArgs(t0);
      const ta1 = xaAirInstArgs(t1);
      const btOk = (
        al_truthy(eb)
          ? (
            al_truthy(ce0)
              ? (
                al_equal((uc.get(tp) ?? null), 1n) &&
                (
                  al_equal((uc.get(eb) ?? null), 2n) &&
                  (
                    al_equal((uc.get(ce0) ?? null), 1n) &&
                    (
                      al_equal(al_str(xaAirInstOp(t0)), "l.val.bits") &&
                      (
                        al_bool((xaListLen(ta0) === 1n)) &&
                        (
                          al_eq(xaAirVOpTag(head(ta0)), sym("var")) &&
                          (
                            al_equal(xaAirVOpArg1(head(ta0)), tp) &&
                            (
                              al_equal(al_str(xaAirInstOp(t1)), "l.eq") &&
                              (
                                al_bool((xaListLen(ta1) === 2n)) &&
                                (
                                  al_eq(xaAirVOpTag(nth(0n, ta1)), sym("var")) &&
                                  (
                                    al_equal(xaAirVOpArg1(nth(0n, ta1)), eb) &&
                                    (
                                      al_eq(xaAirVOpTag(nth(1n, ta1)), sym("imm-i")) &&
                                      (
                                        al_bool((xaListLen(tta) === 3n)) &&
                                        (
                                          al_eq(xaAirVOpTag(nth(0n, tta)), sym("var")) &&
                                          (
                                            al_equal(xaAirVOpArg1(nth(0n, tta)), ce0) &&
                                            (al_bool((nth(2n, nth(1n, tta)) === null)) && al_bool((nth(2n, nth(2n, tta)) === null)))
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
              : null
          )
          : null
      );
      const ch0Nm = (al_truthy(btOk) ? nth(1n, nth(1n, tta)) : null);
      const cx1Nm = (al_truthy(btOk) ? nth(1n, nth(2n, tta)) : null);
      const mCh0 = (al_truthy(btOk) ? xaBeWasmDmEqBr((bmap.get(ch0Nm) ?? null), lb, 16n, uc) : null);
      const mCx1 = ((!(mCh0 === null)) ? xaBeWasmDmEqBr((bmap.get(cx1Nm) ?? null), eb, null, uc) : null);
      const ch1Nm = (((!(mCx1 === null)) && al_equal(nth(2n, mCx1), errNm)) ? nth(1n, mCx1) : null);
      const mCh1 = ((ch1Nm === null) ? null : xaBeWasmDmEqBr((bmap.get(ch1Nm) ?? null), lb, 16n, uc));
      const ma0 = ((mCh0 === null) ? null : xaBeWasmGdErrStr((bmap.get(nth(2n, mCh0)) ?? null)));
      const ma1 = ((mCh1 === null) ? null : xaBeWasmGdErrStr((bmap.get(nth(2n, mCh1)) ?? null)));
      if ((al_truthy(ma0) && al_equal(ma1, ma0))) {
        const arm0 = nth(1n, mCh0);
        const arm1 = nth(1n, mCh1);
        if ((al_equal(arm0, rt0Nm) ||
          al_equal(arm0, btNm) ||
          al_equal(arm0, ch0Nm) ||
          al_equal(arm0, cx1Nm) ||
          al_equal(arm0, ch1Nm) ||
          al_equal(arm1, rt0Nm) ||
          al_equal(arm1, btNm) ||
          al_equal(arm1, ch0Nm) ||
          al_equal(arm1, cx1Nm) ||
          al_equal(arm1, ch1Nm))) {
          return null;
        } else {
          return [head(nth(1n, rt0)), head(a0), xaAirVOpArg1(nth(1n, ta1)), nth(0n, mCx1), ma0, mf, arm0, arm1];
        }
      } else {
        return null;
      }
    } else {
      return null;
    }
  }
}

/**
 * Collapse 2-arm 1-field ADT `match` (`l.val.bits vlen; l.ge 8 -> rt_wasm_vref0 -> ==t0/==16 | ==t1/==16`)
 * into one `rt_wasm_match_adt2` call across `blks[bi..nb-1]`.
 */
export function xaBeWasmGdMatch2Blks(blks: unknown, bi: unknown, nb: unknown, entry: unknown, bmap: unknown, uc: unknown, inCnt: unknown, vt: unknown, nid: unknown, acc: unknown): unknown {
  if ((bi >= nb)) {
    return [xaAirListToVec(reverse(acc)), vt, nid];
  } else {
    const b = xaAirVBlkAt(blks, bi);
    const is = xaAirBlkInsts(b);
    const ni = xaAirVNinsts(is);
    const tm = xaAirBlkTerm(b);
    const ta = (((!(tm === null)) && al_equal(al_str(xaAirTermOp(tm)), "br")) ? xaAirTermArgs(tm) : null);
    const m2 = ((ta === null) ? null : xaBeWasmGdMatch2Check(is, ni, ta, entry, bmap, uc, inCnt));
    if ((m2 === null)) {
      return xaBeWasmGdMatch2Blks(blks, al_wrap((bi + 1n)), nb, entry, bmap, uc, inCnt, vt, nid, cons(b, acc));
    } else {
      const tsrc = xaAirTermSrc(tm);
      const vma = ("__wm2a_" + al_str(nid));
      const vmf = ("__wm2f_" + al_str(nid));
      const vr = ("__wm2r_" + al_str(nid));
      const vc = ("__wm2c_" + al_str(nid));
      const p0 = xaBeWasmGdPrefixRev(is, 0n, al_wrap((ni - 2n)), null);
      const p1 = cons(
        xaAirMkInst([[vc, "b1"]], "l.ne", [[sym("var"), vr], [sym("imm-i"), 0n]], null, tsrc, null),
        cons(
          xaAirMkInst(
            [[vr, "i64"]],
            "call.rt",
            [
              [sym("imm-sym"), "rt_wasm_match_adt2"],
              nth(0n, m2),
              nth(1n, m2),
              [sym("imm-i"), nth(2n, m2)],
              [sym("imm-i"), nth(3n, m2)],
              [sym("var"), vma],
              [sym("var"), vmf]
            ],
            null,
            tsrc,
            null
          ),
          cons(
            xaAirMkInst([[vmf, "val"]], "h.const", [[sym("imm-data"), nth(5n, m2)]], null, tsrc, null),
            cons(xaAirMkInst([[vma, "val"]], "h.const", [[sym("imm-data"), nth(4n, m2)]], null, tsrc, null), p0)
          )
        )
      );
      const vt1 = mapPut(mapPut(mapPut(mapPut(vt, vma, [vma, "val", null]), vmf, [vmf, "val", null]), vr, [vr, "i64", null]), vc, [vc, "b1", null]);
      return xaBeWasmGdMatch2Blks(blks, al_wrap((bi + 1n)), nb, entry, bmap, uc, inCnt, vt1, al_wrap((nid + 1n)), cons(
        xaAirMkBlk(
          xaAirBlkId(b),
          xaAirBlkName(b),
          xaAirBlkParams(b),
          xaAirListToVec(reverse(p1)),
          xaAirMkTerm(
            "br",
            [[sym("var"), vc], [sym("blk-ref"), nth(6n, m2), null], [sym("blk-ref"), nth(7n, m2), null]],
            tsrc,
            null
          ),
          xaAirBlkAttrs(b)
        ),
        acc
      ));
    }
  }
}

/**
 * Scan `insts[i..n-1]` collecting `h.const (i k)` (`icm`), `l.load -5` (`hdrm`), `l.and 248` (`subm`),
 * `l.eq 104` (`s104m`), `l.val.bits` (`vbitsm`), `l.sar 3` of `val.bits` (`usarm`), and `l.fix.word` (`fixm`).
 */
// local
function xaBeWasmDmScanInsts(insts: unknown, i: unknown, n: unknown, icm: unknown, hdrm: unknown, subm: unknown, s104m: unknown, vbitsm: unknown, usarm: unknown, fixm: unknown): unknown {
  if ((i >= n)) {
    return [icm, hdrm, subm, s104m, vbitsm, usarm, fixm];
  } else {
    const ins = xaAirVInstAt(insts, i);
    const op = al_str(xaAirInstOp(ins));
    const dn = xaBeWasmGdDst(ins);
    const a = xaAirInstArgs(ins);
    const icm1 = (
      (al_truthy(dn) &&
        al_equal(op, "h.const") &&
        (xaListLen(a) === 1n) &&
        al_eq(xaAirVOpTag(head(a)), sym("imm-i")) &&
        numberp(xaAirVOpArg1(head(a))))
        ? mapPut(icm, dn, xaAirVOpArg1(head(a)))
        : icm
    );
    const hdrm1 = (
      (al_truthy(dn) &&
        al_equal(op, "l.load") &&
        (xaListLen(a) === 3n) &&
        al_equal(xaAirVOpArg1(nth(0n, a)), "i64") &&
        al_eq(xaAirVOpTag(nth(1n, a)), sym("var")) &&
        al_eq(xaAirVOpTag(nth(2n, a)), sym("imm-i")) &&
        al_equal(xaAirVOpArg1(nth(2n, a)), -5n))
        ? mapPut(hdrm, dn, xaAirVOpArg1(nth(1n, a)))
        : hdrm
    );
    const subm1 = (
      (al_truthy(dn) &&
        al_equal(op, "l.and") &&
        (xaListLen(a) === 2n) &&
        al_eq(xaAirVOpTag(nth(0n, a)), sym("var")) &&
        al_eq(xaAirVOpTag(nth(1n, a)), sym("imm-i")) &&
        al_equal(xaAirVOpArg1(nth(1n, a)), 248n))
        ? (() => {
          const v = (hdrm1.get(xaAirVOpArg1(nth(0n, a))) ?? null);
          if ((v === null)) {
            return subm;
          } else {
            return mapPut(subm, dn, v);
          }
        })()
        : subm
    );
    const s104m1 = (
      (al_truthy(dn) &&
        al_equal(op, "l.eq") &&
        (xaListLen(a) === 2n) &&
        al_eq(xaAirVOpTag(nth(0n, a)), sym("var")) &&
        al_eq(xaAirVOpTag(nth(1n, a)), sym("imm-i")) &&
        al_equal(xaAirVOpArg1(nth(1n, a)), 104n))
        ? (() => {
          const v = (subm1.get(xaAirVOpArg1(nth(0n, a))) ?? null);
          if ((v === null)) {
            return s104m;
          } else {
            return mapPut(s104m, dn, v);
          }
        })()
        : s104m
    );
    const vbitsm1 = (
      (al_truthy(dn) &&
        al_equal(op, "l.val.bits") &&
        (xaListLen(a) === 1n) &&
        al_eq(xaAirVOpTag(head(a)), sym("var")))
        ? mapPut(vbitsm, dn, xaAirVOpArg1(head(a)))
        : vbitsm
    );
    const usarm1 = (
      (al_truthy(dn) &&
        al_equal(op, "l.sar") &&
        (xaListLen(a) === 2n) &&
        al_eq(xaAirVOpTag(nth(0n, a)), sym("var")) &&
        al_eq(xaAirVOpTag(nth(1n, a)), sym("imm-i")) &&
        al_equal(xaAirVOpArg1(nth(1n, a)), 3n))
        ? (() => {
          const v = (vbitsm1.get(xaAirVOpArg1(nth(0n, a))) ?? null);
          if ((v === null)) {
            return usarm;
          } else {
            return mapPut(usarm, dn, v);
          }
        })()
        : usarm
    );
    const fixm1 = (
      (al_truthy(dn) &&
        al_equal(op, "l.fix.word") &&
        (xaListLen(a) === 1n) &&
        al_eq(xaAirVOpTag(head(a)), sym("var")))
        ? mapPut(fixm, dn, xaAirVOpArg1(head(a)))
        : fixm
    );
    return xaBeWasmDmScanInsts(insts, al_wrap((i + 1n)), n, icm1, hdrm1, subm1, s104m1, vbitsm1, usarm1, fixm1);
  }
}

/** Collect `(list icm hdrm subm s104m vbitsm usarm fixm)` across blocks `blks[bi..nb-1]`. */
// local
function xaBeWasmDmScanBlks(blks: unknown, bi: unknown, nb: unknown, icm: unknown, hdrm: unknown, subm: unknown, s104m: unknown, vbitsm: unknown, usarm: unknown, fixm: unknown): unknown {
  if ((bi >= nb)) {
    return [icm, hdrm, subm, s104m, vbitsm, usarm, fixm];
  } else {
    const is = xaAirBlkInsts(xaAirVBlkAt(blks, bi));
    const r = xaBeWasmDmScanInsts(is, 0n, xaAirVNinsts(is), icm, hdrm, subm, s104m, vbitsm, usarm, fixm);
    return xaBeWasmDmScanBlks(blks, al_wrap((bi + 1n)), nb, nth(0n, r), nth(1n, r), nth(2n, r), nth(3n, r), nth(4n, r), nth(5n, r), nth(6n, r));
  }
}

/** Match `b_104` / `b_raw` blocks of a `vec-len` diamond for `v` -> `j` with exact 1-arg joins and no escaping defs. */
// local
function xaBeWasmDmVeclenArmsP(b104: unknown, braw: unknown, v: unknown, hv: unknown, j: unknown, uc: unknown): unknown {
  if (((b104 === null) ||
    (braw === null) ||
    pairp(xaAirBlkParams(b104)) ||
    pairp(xaAirBlkParams(braw)) ||
    al_truthy(xaAirVHasAttrP(xaAirBlkAttrs(b104), "handler")) ||
    al_truthy(xaAirVHasAttrP(xaAirBlkAttrs(braw), "handler")) ||
    (!(xaAirVNinsts(xaAirBlkInsts(b104)) === 3n)) ||
    (!(xaAirVNinsts(xaAirBlkInsts(braw)) === 3n)))) {
    return null;
  } else {
    const is1 = xaAirBlkInsts(b104);
    const tm1 = xaAirBlkTerm(b104);
    const is2 = xaAirBlkInsts(braw);
    const tm2 = xaAirBlkTerm(braw);
    const p0 = xaAirVInstAt(is1, 0n);
    const p1 = xaAirVInstAt(is1, 1n);
    const p2 = xaAirVInstAt(is1, 2n);
    const q0 = xaAirVInstAt(is2, 0n);
    const q1 = xaAirVInstAt(is2, 1n);
    const q2 = xaAirVInstAt(is2, 2n);
    const d0 = xaBeWasmGdDst(p0);
    const d1 = xaBeWasmGdDst(p1);
    const d2 = xaBeWasmGdDst(p2);
    const e0 = xaBeWasmGdDst(q0);
    const e1 = xaBeWasmGdDst(q1);
    const e2 = xaBeWasmGdDst(q2);
    const t1a = (((!(tm1 === null)) && al_equal(al_str(xaAirTermOp(tm1)), "jump")) ? xaAirTermArgs(tm1) : null);
    const t2a = (((!(tm2 === null)) && al_equal(al_str(xaAirTermOp(tm2)), "jump")) ? xaAirTermArgs(tm2) : null);
    return (
      al_truthy(d0)
        ? (
          al_truthy(d1)
            ? (
              al_truthy(d2)
                ? (
                  al_truthy(e0)
                    ? (
                      al_truthy(e1)
                        ? (
                          al_truthy(e2)
                            ? (
                              al_equal((uc.get(d0) ?? null), 1n) &&
                              (
                                al_equal((uc.get(d1) ?? null), 1n) &&
                                (
                                  al_equal((uc.get(d2) ?? null), 1n) &&
                                  (
                                    al_equal((uc.get(e0) ?? null), 1n) &&
                                    (
                                      al_equal((uc.get(e1) ?? null), 1n) &&
                                      (
                                        al_equal((uc.get(e2) ?? null), 1n) &&
                                        (
                                          al_equal(al_str(xaAirInstOp(p0)), "l.load") &&
                                          (
                                            al_bool((xaListLen(xaAirInstArgs(p0)) === 3n)) &&
                                            (
                                              al_equal(xaAirVOpArg1(nth(0n, xaAirInstArgs(p0))), "i64") &&
                                              (
                                                al_eq(xaAirVOpTag(nth(1n, xaAirInstArgs(p0))), sym("var")) &&
                                                (
                                                  al_equal(xaAirVOpArg1(nth(1n, xaAirInstArgs(p0))), v) &&
                                                  (
                                                    al_eq(xaAirVOpTag(nth(2n, xaAirInstArgs(p0))), sym("imm-i")) &&
                                                    (
                                                      al_equal(xaAirVOpArg1(nth(2n, xaAirInstArgs(p0))), 3n) &&
                                                      (
                                                        al_equal(al_str(xaAirInstOp(p1)), "l.shl") &&
                                                        (
                                                          al_bool((xaListLen(xaAirInstArgs(p1)) === 2n)) &&
                                                          (
                                                            al_eq(xaAirVOpTag(nth(0n, xaAirInstArgs(p1))), sym("var")) &&
                                                            (
                                                              al_equal(xaAirVOpArg1(nth(0n, xaAirInstArgs(p1))), d0) &&
                                                              (
                                                                al_eq(xaAirVOpTag(nth(1n, xaAirInstArgs(p1))), sym("imm-i")) &&
                                                                (
                                                                  al_equal(xaAirVOpArg1(nth(1n, xaAirInstArgs(p1))), 3n) &&
                                                                  (
                                                                    al_equal(al_str(xaAirInstOp(p2)), "l.fix.word") &&
                                                                    (
                                                                      al_bool((xaListLen(xaAirInstArgs(p2)) === 1n)) &&
                                                                      (
                                                                        al_eq(xaAirVOpTag(head(xaAirInstArgs(p2))), sym("var")) &&
                                                                        (
                                                                          al_equal(xaAirVOpArg1(head(xaAirInstArgs(p2))), d1) &&
                                                                          (
                                                                            al_bool((xaListLen(t1a) === 1n)) &&
                                                                            (
                                                                              al_eq(head(head(t1a)), sym("blk-ref")) &&
                                                                              (
                                                                                al_equal(nth(1n, head(t1a)), j) &&
                                                                                (
                                                                                  al_bool((xaListLen(nth(2n, head(t1a))) === 1n)) &&
                                                                                  (
                                                                                    al_eq(xaAirVOpTag(head(nth(2n, head(t1a)))), sym("var")) &&
                                                                                    (
                                                                                      al_equal(xaAirVOpArg1(head(nth(2n, head(t1a)))), d2) &&
                                                                                      (
                                                                                        al_equal(al_str(xaAirInstOp(q0)), "l.shr") &&
                                                                                        (
                                                                                          al_bool((xaListLen(xaAirInstArgs(q0)) === 2n)) &&
                                                                                          (
                                                                                            al_eq(xaAirVOpTag(nth(0n, xaAirInstArgs(q0))), sym("var")) &&
                                                                                            (
                                                                                              al_equal(xaAirVOpArg1(nth(0n, xaAirInstArgs(q0))), hv) &&
                                                                                              (
                                                                                                al_eq(xaAirVOpTag(nth(1n, xaAirInstArgs(q0))), sym("imm-i")) &&
                                                                                                (
                                                                                                  al_equal(xaAirVOpArg1(nth(1n, xaAirInstArgs(q0))), 8n) &&
                                                                                                  (
                                                                                                    al_equal(al_str(xaAirInstOp(q1)), "l.sub") &&
                                                                                                    (
                                                                                                      al_bool((xaListLen(xaAirInstArgs(q1)) === 2n)) &&
                                                                                                      (
                                                                                                        al_eq(xaAirVOpTag(nth(0n, xaAirInstArgs(q1))), sym("var")) &&
                                                                                                        (
                                                                                                          al_equal(xaAirVOpArg1(nth(0n, xaAirInstArgs(q1))), e0) &&
                                                                                                          (
                                                                                                            al_eq(xaAirVOpTag(nth(1n, xaAirInstArgs(q1))), sym("imm-i")) &&
                                                                                                            (
                                                                                                              al_equal(xaAirVOpArg1(nth(1n, xaAirInstArgs(q1))), 8n) &&
                                                                                                              (
                                                                                                                al_equal(al_str(xaAirInstOp(q2)), "l.fix.word") &&
                                                                                                                (
                                                                                                                  al_bool((xaListLen(xaAirInstArgs(q2)) === 1n)) &&
                                                                                                                  (
                                                                                                                    al_eq(xaAirVOpTag(head(xaAirInstArgs(q2))), sym("var")) &&
                                                                                                                    (
                                                                                                                      al_equal(xaAirVOpArg1(head(xaAirInstArgs(q2))), e1) &&
                                                                                                                      (
                                                                                                                        al_bool((xaListLen(t2a) === 1n)) &&
                                                                                                                        (
                                                                                                                          al_eq(head(head(t2a)), sym("blk-ref")) &&
                                                                                                                          (
                                                                                                                            al_equal(nth(1n, head(t2a)), j) &&
                                                                                                                            (
                                                                                                                              al_bool((xaListLen(nth(2n, head(t2a))) === 1n)) &&
                                                                                                                              (
                                                                                                                                al_eq(xaAirVOpTag(head(nth(2n, head(t2a)))), sym("var")) &&
                                                                                                                                al_equal(xaAirVOpArg1(head(nth(2n, head(t2a)))), e2)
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
}

/** Return byte width (`1`/`2`/`4`/`8`) for the 4 FBIP strbuf scalar push runtime helpers, else 0. */
// local
function xaBeWasmDmSbpushWidth(rnm: unknown): unknown {
  if (al_equal(rnm, "rt_fbip_strbuf_push_byte")) {
    return 1n;
  } else if (al_equal(rnm, "rt_fbip_strbuf_push_u16")) {
    return 2n;
  } else if (al_equal(rnm, "rt_fbip_strbuf_push_u32")) {
    return 4n;
  } else if (al_equal(rnm, "rt_fbip_strbuf_push_u64")) {
    return 8n;
  } else {
    return 0n;
  }
}

/** Verify `sis[0..r-end-1]` computes `raw-op == sar(val.bits(xv), 3)` with zero extra instructions or escaping defs. */
// local
function xaBeWasmDmSbpushRawP(sis: unknown, rEnd: unknown, rawOp: unknown, xv: unknown, xc: unknown, uc: unknown, vbitsm: unknown, usarm: unknown, fixm: unknown): unknown {
  if ((rEnd === 0n)) {
    return (
      (
        al_eq(xaAirVOpTag(rawOp), sym("imm-i")) &&
        (al_bool((!(xc === null))) && al_equal(xaAirVOpArg1(rawOp), xc))
      ) ||
      (
        al_eq(xaAirVOpTag(rawOp), sym("var")) &&
        al_equal((usarm.get(xaAirVOpArg1(rawOp)) ?? null), xv)
      )
    );
  } else if ((rEnd === 1n)) {
    const i0 = xaAirVInstAt(sis, 0n);
    const rv = xaBeWasmGdDst(i0);
    const a0 = xaAirInstArgs(i0);
    return (
      al_truthy(rv)
        ? (
          al_equal((uc.get(rv) ?? null), 1n)
            ? (
              al_eq(xaAirVOpTag(rawOp), sym("var"))
                ? (
                  al_equal(xaAirVOpArg1(rawOp), rv)
                    ? (
                      al_equal(al_str(xaAirInstOp(i0)), "l.sar")
                        ? (
                          (xaListLen(a0) === 2n)
                            ? (
                              al_eq(xaAirVOpTag(nth(0n, a0)), sym("var"))
                                ? (
                                  al_truthy((() => {
                                    const xw = xaAirVOpArg1(nth(0n, a0));
                                    return (al_equal((vbitsm.get(xw) ?? null), xv) || al_equal((fixm.get(xv) ?? null), xw));
                                  })())
                                    ? (al_eq(xaAirVOpTag(nth(1n, a0)), sym("imm-i")) && al_equal(xaAirVOpArg1(nth(1n, a0)), 3n))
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
  } else if ((rEnd === 2n)) {
    const i0 = xaAirVInstAt(sis, 0n);
    const i1 = xaAirVInstAt(sis, 1n);
    const xw = xaBeWasmGdDst(i0);
    const rv = xaBeWasmGdDst(i1);
    const a0 = xaAirInstArgs(i0);
    const a1 = xaAirInstArgs(i1);
    return (
      al_truthy(xw)
        ? (
          al_truthy(rv)
            ? (
              al_equal((uc.get(xw) ?? null), 1n) &&
              (
                al_equal((uc.get(rv) ?? null), 1n) &&
                (
                  al_eq(xaAirVOpTag(rawOp), sym("var")) &&
                  (
                    al_equal(xaAirVOpArg1(rawOp), rv) &&
                    (
                      al_equal(al_str(xaAirInstOp(i0)), "l.val.bits") &&
                      (
                        al_bool((xaListLen(a0) === 1n)) &&
                        (
                          al_eq(xaAirVOpTag(head(a0)), sym("var")) &&
                          (
                            al_equal(xaAirVOpArg1(head(a0)), xv) &&
                            (
                              al_equal(al_str(xaAirInstOp(i1)), "l.sar") &&
                              (
                                al_bool((xaListLen(a1) === 2n)) &&
                                (
                                  al_eq(xaAirVOpTag(nth(0n, a1)), sym("var")) &&
                                  (
                                    al_equal(xaAirVOpArg1(nth(0n, a1)), xw) &&
                                    (al_eq(xaAirVOpTag(nth(1n, a1)), sym("imm-i")) && al_equal(xaAirVOpArg1(nth(1n, a1)), 3n))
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
            : null
        )
        : null
    );
  } else {
    return null;
  }
}

/** Verify every instruction, store width/address/payload, length bump, and join edge of fast strbuf store block `bst`. */
// local
function xaBeWasmDmSbpushStoreP(bst: unknown, sb: unknown, xv: unknown, nr: unknown, endr: unknown, k: unknown, j: unknown, ex: unknown, uc: unknown, icm: unknown, vbitsm: unknown, usarm: unknown, fixm: unknown): unknown {
  if (((bst === null) ||
    pairp(xaAirBlkParams(bst)) ||
    al_truthy(xaAirVHasAttrP(xaAirBlkAttrs(bst), "handler")))) {
    return null;
  } else {
    const sis = xaAirBlkInsts(bst);
    const sni = xaAirVNinsts(sis);
    const stm = xaAirBlkTerm(bst);
    const sta = (((!(stm === null)) && al_equal(al_str(xaAirTermOp(stm)), "jump")) ? xaAirTermArgs(stm) : null);
    const ja = (
      ((xaListLen(sta) === 1n) &&
        al_eq(head(head(sta)), sym("blk-ref")) &&
        al_equal(nth(1n, head(sta)), j))
        ? nth(2n, head(sta))
        : null
    );
    const jaOk = (
      pairp(ja)
        ? (
          al_eq(xaAirVOpTag(head(ja)), sym("var"))
            ? (
              al_equal(xaAirVOpArg1(head(ja)), sb)
                ? (
                  (ex === null)
                    ? al_bool((tail(ja) === null))
                    : (
                      al_bool((xaListLen(ja) === 2n)) &&
                      (al_eq(xaAirVOpTag(nth(1n, ja)), sym("imm-i")) && al_equal(xaAirVOpArg1(nth(1n, ja)), 1n))
                    )
                )
                : null
            )
            : null
        )
        : null
    );
    const stLen = ((al_truthy(jaOk) && (sni >= 2n)) ? xaAirVInstAt(sis, al_wrap((sni - 1n))) : null);
    const la = ((stLen === null) ? null : xaAirInstArgs(stLen));
    const n1 = (
      ((!(stLen === null)) &&
        (xaAirInstDsts(stLen) === null) &&
        al_equal(al_str(xaAirInstOp(stLen)), "l.store") &&
        (xaListLen(la) === 4n) &&
        al_equal(xaAirVOpArg1(nth(0n, la)), "i64") &&
        al_eq(xaAirVOpTag(nth(1n, la)), sym("var")) &&
        al_equal(xaAirVOpArg1(nth(1n, la)), sb) &&
        al_eq(xaAirVOpTag(nth(2n, la)), sym("imm-i")) &&
        al_equal(xaAirVOpArg1(nth(2n, la)), 3n) &&
        al_eq(xaAirVOpTag(nth(3n, la)), sym("var")))
        ? xaAirVOpArg1(nth(3n, la))
        : null
    );
    const si = ((n1 === null) ? -1n : (((!(endr === null)) &&
      al_equal(n1, endr) &&
      al_equal((uc.get(nr) ?? null), 2n) &&
      al_equal((uc.get(endr) ?? null), 2n)) ? al_wrap((sni - 2n)) : (((sni >= 3n) &&
      al_equal((uc.get(nr) ?? null), 3n) &&
      ((endr === null) || al_equal((uc.get(endr) ?? null), 1n))) ? (() => {
      const ai = xaAirVInstAt(sis, al_wrap((sni - 2n)));
      const aa = xaAirInstArgs(ai);
      if ((al_equal(xaBeWasmGdDst(ai), n1) &&
        al_equal((uc.get(n1) ?? null), 1n) &&
        al_equal(al_str(xaAirInstOp(ai)), "l.add") &&
        (xaListLen(aa) === 2n) &&
        al_eq(xaAirVOpTag(nth(0n, aa)), sym("var")) &&
        al_equal(xaAirVOpArg1(nth(0n, aa)), nr) &&
        al_eq(xaAirVOpTag(nth(1n, aa)), sym("imm-i")) &&
        al_equal(xaAirVOpArg1(nth(1n, aa)), k))) {
        return al_wrap((sni - 3n));
      } else {
        return -1n;
      }
    })() : -1n)));
    const sty = ((k === 1n) ? "i8" : ((k === 2n) ? "i16" : ((k === 4n) ? "i32" : "i64")));
    const stV = ((si >= 0n) ? xaAirVInstAt(sis, si) : null);
    const va = ((stV === null) ? null : xaAirInstArgs(stV));
    if (((!(stV === null)) &&
      (xaAirInstDsts(stV) === null) &&
      al_equal(al_str(xaAirInstOp(stV)), "l.storex") &&
      (xaListLen(va) === 6n) &&
      al_equal(xaAirVOpArg1(nth(0n, va)), sty) &&
      al_eq(xaAirVOpTag(nth(1n, va)), sym("var")) &&
      al_equal(xaAirVOpArg1(nth(1n, va)), sb) &&
      al_eq(xaAirVOpTag(nth(2n, va)), sym("var")) &&
      al_equal(xaAirVOpArg1(nth(2n, va)), nr) &&
      al_eq(xaAirVOpTag(nth(3n, va)), sym("imm-i")) &&
      al_equal(xaAirVOpArg1(nth(3n, va)), 1n) &&
      al_eq(xaAirVOpTag(nth(4n, va)), sym("imm-i")) &&
      al_equal(xaAirVOpArg1(nth(4n, va)), 19n))) {
      const vop = nth(5n, va);
      const xc = (icm.get(xv) ?? null);
      if ((k === 8n)) {
        return xaBeWasmDmSbpushRawP(sis, si, vop, xv, xc, uc, vbitsm, usarm, fixm);
      } else if (((si === 0n) && al_eq(xaAirVOpTag(vop), sym("imm-i")) && (!(xc === null)))) {
        const mask = ((k === 1n) ? 255n : ((k === 2n) ? 65535n : 4294967295n));
        return al_equal((xaAirVOpArg1(vop) & mask), (xc & mask));
      } else if ((si >= 1n)) {
        const ti = xaAirVInstAt(sis, al_wrap((si - 1n)));
        const tr = xaBeWasmGdDst(ti);
        const ta = xaAirInstArgs(ti);
        return (
          al_truthy(tr)
            ? (
              al_equal((uc.get(tr) ?? null), 1n)
                ? (
                  al_eq(xaAirVOpTag(vop), sym("var"))
                    ? (
                      al_equal(xaAirVOpArg1(vop), tr)
                        ? (
                          al_equal(al_str(xaAirInstOp(ti)), "l.trunc")
                            ? (
                              (xaListLen(ta) === 2n)
                                ? (
                                  al_equal(xaAirVOpArg1(nth(0n, ta)), sty)
                                    ? xaBeWasmDmSbpushRawP(sis, al_wrap((si - 1n)), nth(1n, ta), xv, xc, uc, vbitsm, usarm, fixm)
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
      } else {
        return null;
      }
    } else {
      return null;
    }
  }
}

/** Verify ownership probe block `bw` (`[val.bits sb;] sub 5; rt_w1d_vec_writable; ne 0; br bcap bc`); return `bcap-nm` or nil. */
// local
function xaBeWasmDmSbpushOwn(bw: unknown, bcNm: unknown, sb: unknown, uc: unknown, vbitsm: unknown): unknown {
  const wni = (
    ((bw === null) ||
      pairp(xaAirBlkParams(bw)) ||
      al_truthy(xaAirVHasAttrP(xaAirBlkAttrs(bw), "handler")))
      ? -1n
      : xaAirVNinsts(xaAirBlkInsts(bw))
  );
  if (((!(wni === 3n)) && (!(wni === 4n)))) {
    return null;
  } else {
    const wis = xaAirBlkInsts(bw);
    const o = al_wrap((wni - 3n));
    const w0 = xaAirVInstAt(wis, 0n);
    const wsub = xaAirVInstAt(wis, o);
    const wcall = xaAirVInstAt(wis, al_wrap((o + 1n)));
    const wne = xaAirVInstAt(wis, al_wrap((o + 2n)));
    const dsub = xaBeWasmGdDst(wsub);
    const dcall = xaBeWasmGdDst(wcall);
    const dne = xaBeWasmGdDst(wne);
    const asub = xaAirInstArgs(wsub);
    const acall = xaAirInstArgs(wcall);
    const ane = xaAirInstArgs(wne);
    const wtm = xaAirBlkTerm(bw);
    const wta = (((!(wtm === null)) && al_equal(al_str(xaAirTermOp(wtm)), "br")) ? xaAirTermArgs(wtm) : null);
    const vwOk = (
      (wni === 4n)
        ? (() => {
          const d0 = xaBeWasmGdDst(w0);
          const a0 = xaAirInstArgs(w0);
          return (
            al_truthy(d0)
              ? (
                al_equal((uc.get(d0) ?? null), 1n) &&
                (
                  al_equal(al_str(xaAirInstOp(w0)), "l.val.bits") &&
                  (
                    al_bool((xaListLen(a0) === 1n)) &&
                    (
                      al_eq(xaAirVOpTag(head(a0)), sym("var")) &&
                      (
                        al_equal(xaAirVOpArg1(head(a0)), sb) &&
                        (al_eq(xaAirVOpTag(nth(0n, asub)), sym("var")) && al_equal(xaAirVOpArg1(nth(0n, asub)), d0))
                      )
                    )
                  )
                )
              )
              : null
          );
        })()
        : (
          al_eq(xaAirVOpTag(nth(0n, asub)), sym("var")) &&
          al_equal((vbitsm.get(xaAirVOpArg1(nth(0n, asub))) ?? null), sb)
        )
    );
    if ((al_truthy(vwOk) &&
      al_truthy(dsub) &&
      al_truthy(dcall) &&
      al_truthy(dne) &&
      al_equal((uc.get(dsub) ?? null), 1n) &&
      al_equal((uc.get(dcall) ?? null), 1n) &&
      al_equal((uc.get(dne) ?? null), 1n) &&
      al_equal(al_str(xaAirInstOp(wsub)), "l.sub") &&
      (xaListLen(asub) === 2n) &&
      al_eq(xaAirVOpTag(nth(1n, asub)), sym("imm-i")) &&
      al_equal(xaAirVOpArg1(nth(1n, asub)), 5n) &&
      al_equal(al_str(xaAirInstOp(wcall)), "call.rt") &&
      (xaListLen(acall) === 2n) &&
      al_eq(xaAirVOpTag(nth(0n, acall)), sym("imm-sym")) &&
      al_equal(al_str(xaAirVOpArg1(nth(0n, acall))), "rt_w1d_vec_writable") &&
      al_eq(xaAirVOpTag(nth(1n, acall)), sym("var")) &&
      al_equal(xaAirVOpArg1(nth(1n, acall)), dsub) &&
      al_equal(al_str(xaAirInstOp(wne)), "l.ne") &&
      (xaListLen(ane) === 2n) &&
      al_eq(xaAirVOpTag(nth(0n, ane)), sym("var")) &&
      al_equal(xaAirVOpArg1(nth(0n, ane)), dcall) &&
      al_eq(xaAirVOpTag(nth(1n, ane)), sym("imm-i")) &&
      al_equal(xaAirVOpArg1(nth(1n, ane)), 0n) &&
      (xaListLen(wta) === 3n) &&
      al_eq(xaAirVOpTag(nth(0n, wta)), sym("var")) &&
      al_equal(xaAirVOpArg1(nth(0n, wta)), dne) &&
      (nth(2n, nth(1n, wta)) === null) &&
      al_equal(nth(1n, nth(2n, wta)), bcNm) &&
      (nth(2n, nth(2n, wta)) === null))) {
      return nth(1n, nth(1n, wta));
    } else {
      return null;
    }
  }
}

/** Verify full `bw -> bcap -> bst -> jump j (sb [1])` body of a `strbuf-push-{byte,u16,u32,u64}` diamond; return `bcap-nm` or nil. */
// local
function xaBeWasmDmSbpushBody(bwNm: unknown, bcNm: unknown, k: unknown, sb: unknown, xv: unknown, j: unknown, ex: unknown, bmap: unknown, uc: unknown, icm: unknown, vbitsm: unknown, usarm: unknown, fixm: unknown): unknown {
  const jb = (bmap.get(j) ?? null);
  const jps = ((jb === null) ? null : xaAirBlkParams(jb));
  const jpOk = (
    (!(jb === null))
      ? (
        (ex === null)
          ? al_bool((xaListLen(jps) === 1n))
          : (
            (xaListLen(jps) === 2n)
              ? (al_equal(nth(1n, nth(1n, jps)), "i64") ? stringEqAt(head(nth(1n, jps)), 0n, "pwf_") : null)
              : null
          )
      )
      : null
  );
  const bcapNm = (al_truthy(jpOk) ? xaBeWasmDmSbpushOwn((bmap.get(bwNm) ?? null), bcNm, sb, uc, vbitsm) : null);
  const bc = ((bcapNm === null) ? null : (bmap.get(bcapNm) ?? null));
  const cni = (
    ((bc === null) ||
      pairp(xaAirBlkParams(bc)) ||
      al_truthy(xaAirVHasAttrP(xaAirBlkAttrs(bc), "handler")))
      ? -1n
      : xaAirVNinsts(xaAirBlkInsts(bc))
  );
  const wantCni = ((k === 1n) ? 3n : 4n);
  if ((!(cni === wantCni))) {
    return null;
  } else {
    const cis = xaAirBlkInsts(bc);
    const c0 = xaAirVInstAt(cis, 0n);
    const c1 = xaAirVInstAt(cis, 1n);
    const nr = xaBeWasmGdDst(c0);
    const cap = xaBeWasmGdDst(c1);
    const a0 = xaAirInstArgs(c0);
    const a1 = xaAirInstArgs(c1);
    const ctm = xaAirBlkTerm(bc);
    const cta = (((!(ctm === null)) && al_equal(al_str(xaAirTermOp(ctm)), "br")) ? xaAirTermArgs(ctm) : null);
    const hdrOk = (
      al_truthy(nr)
        ? (
          al_truthy(cap)
            ? (
              al_equal((uc.get(cap) ?? null), 1n) &&
              (
                al_equal(al_str(xaAirInstOp(c0)), "l.load") &&
                (
                  al_bool((xaListLen(a0) === 3n)) &&
                  (
                    al_equal(xaAirVOpArg1(nth(0n, a0)), "i64") &&
                    (
                      al_eq(xaAirVOpTag(nth(1n, a0)), sym("var")) &&
                      (
                        al_equal(xaAirVOpArg1(nth(1n, a0)), sb) &&
                        (
                          al_eq(xaAirVOpTag(nth(2n, a0)), sym("imm-i")) &&
                          (
                            al_equal(xaAirVOpArg1(nth(2n, a0)), 3n) &&
                            (
                              al_equal(al_str(xaAirInstOp(c1)), "l.load") &&
                              (
                                al_bool((xaListLen(a1) === 3n)) &&
                                (
                                  al_equal(xaAirVOpArg1(nth(0n, a1)), "i64") &&
                                  (
                                    al_eq(xaAirVOpTag(nth(1n, a1)), sym("var")) &&
                                    (
                                      al_equal(xaAirVOpArg1(nth(1n, a1)), sb) &&
                                      (
                                        al_eq(xaAirVOpTag(nth(2n, a1)), sym("imm-i")) &&
                                        (
                                          al_equal(xaAirVOpArg1(nth(2n, a1)), 11n) &&
                                          (
                                            al_bool((xaListLen(cta) === 3n)) &&
                                            (
                                              al_eq(xaAirVOpTag(nth(0n, cta)), sym("var")) &&
                                              (
                                                al_bool((nth(2n, nth(1n, cta)) === null)) &&
                                                (al_equal(nth(1n, nth(2n, cta)), bcNm) && al_bool((nth(2n, nth(2n, cta)) === null)))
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
            : null
        )
        : null
    );
    const capRes = ((!al_truthy(hdrOk)) ? null : ((k === 1n) ? (() => {
      const c2 = xaAirVInstAt(cis, 2n);
      const cc = xaBeWasmGdDst(c2);
      const a2 = xaAirInstArgs(c2);
      if ((al_truthy(cc) &&
        al_equal((uc.get(cc) ?? null), 1n) &&
        al_equal(xaAirVOpArg1(nth(0n, cta)), cc) &&
        al_equal(al_str(xaAirInstOp(c2)), "l.ult") &&
        (xaListLen(a2) === 2n) &&
        al_eq(xaAirVOpTag(nth(0n, a2)), sym("var")) &&
        al_equal(xaAirVOpArg1(nth(0n, a2)), nr) &&
        al_eq(xaAirVOpTag(nth(1n, a2)), sym("var")) &&
        al_equal(xaAirVOpArg1(nth(1n, a2)), cap))) {
        return cons(true, null);
      } else {
        return null;
      }
    })() : (() => {
      const c2 = xaAirVInstAt(cis, 2n);
      const c3 = xaAirVInstAt(cis, 3n);
      const endr = xaBeWasmGdDst(c2);
      const cc = xaBeWasmGdDst(c3);
      const a2 = xaAirInstArgs(c2);
      const a3 = xaAirInstArgs(c3);
      if ((al_truthy(endr) &&
        al_truthy(cc) &&
        al_equal((uc.get(cc) ?? null), 1n) &&
        al_equal(xaAirVOpArg1(nth(0n, cta)), cc) &&
        al_equal(al_str(xaAirInstOp(c2)), "l.add") &&
        (xaListLen(a2) === 2n) &&
        al_eq(xaAirVOpTag(nth(0n, a2)), sym("var")) &&
        al_equal(xaAirVOpArg1(nth(0n, a2)), nr) &&
        al_eq(xaAirVOpTag(nth(1n, a2)), sym("imm-i")) &&
        al_equal(xaAirVOpArg1(nth(1n, a2)), k) &&
        al_equal(al_str(xaAirInstOp(c3)), "l.ule") &&
        (xaListLen(a3) === 2n) &&
        al_eq(xaAirVOpTag(nth(0n, a3)), sym("var")) &&
        al_equal(xaAirVOpArg1(nth(0n, a3)), endr) &&
        al_eq(xaAirVOpTag(nth(1n, a3)), sym("var")) &&
        al_equal(xaAirVOpArg1(nth(1n, a3)), cap))) {
        return cons(true, endr);
      } else {
        return null;
      }
    })()));
    if (((!(capRes === null)) &&
      al_truthy(xaBeWasmDmSbpushStoreP((bmap.get(nth(1n, nth(1n, cta))) ?? null), sb, xv, nr, tail(capRes), k, j, ex, uc, icm, vbitsm, usarm, fixm)))) {
      return bcapNm;
    } else {
      return null;
    }
  }
}

/** True when `i0`/`i1` are `sv = l.tc.load sandbox; cv = l.ne sv 2` with `cv == cn` and single uses. */
// local
function xaBeWasmDmSandboxPairP(i0: unknown, i1: unknown, cn: unknown, uc: unknown): unknown {
  const sv = xaBeWasmGdDst(i0);
  const cv = xaBeWasmGdDst(i1);
  const a0 = xaAirInstArgs(i0);
  const a1 = xaAirInstArgs(i1);
  return (
    al_truthy(sv)
      ? (
        al_truthy(cv)
          ? (
            al_equal(cv, cn) &&
            (
              al_equal((uc.get(sv) ?? null), 1n) &&
              (
                al_equal((uc.get(cv) ?? null), 1n) &&
                (
                  al_equal(al_str(xaAirInstOp(i0)), "l.tc.load") &&
                  (
                    al_bool((xaListLen(a0) === 2n)) &&
                    (
                      al_equal(xaAirVOpArg1(nth(0n, a0)), "i64") &&
                      (
                        al_eq(xaAirVOpTag(nth(1n, a0)), sym("imm-sym")) &&
                        (
                          al_equal(al_str(xaAirVOpArg1(nth(1n, a0))), "sandbox") &&
                          (
                            al_equal(al_str(xaAirInstOp(i1)), "l.ne") &&
                            (
                              al_bool((xaListLen(a1) === 2n)) &&
                              (
                                al_eq(xaAirVOpTag(nth(0n, a1)), sym("var")) &&
                                (
                                  al_equal(xaAirVOpArg1(nth(0n, a1)), sv) &&
                                  (al_eq(xaAirVOpTag(nth(1n, a1)), sym("imm-i")) && al_equal(xaAirVOpArg1(nth(1n, a1)), 2n))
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
          : null
      )
      : null
  );
}

/** Match direct `(l.tc.load sandbox; l.ne 2; br bw bc)` or `pwf` `(l.eq pwf_* 0; br pwfb bcap)` strbuf-push diamond. */
// local
function xaBeWasmDmMatchSbpush(insts: unknown, ni: unknown, cn: unknown, t1: unknown, f1: unknown, bmap: unknown, uc: unknown, icm: unknown, vbitsm: unknown, usarm: unknown, fixm: unknown): unknown {
  const rtj = xaBeWasmDmRtJump((bmap.get(f1) ?? null), uc);
  const k1 = ((rtj === null) ? 0n : xaBeWasmDmSbpushWidth(nth(0n, rtj)));
  if (((ni >= 2n) &&
    (k1 > 0n) &&
    (xaListLen(nth(1n, rtj)) === 2n) &&
    al_eq(xaAirVOpTag(nth(0n, nth(1n, rtj))), sym("var")) &&
    al_eq(xaAirVOpTag(nth(1n, nth(1n, rtj))), sym("var")) &&
    al_truthy(xaBeWasmDmSandboxPairP(xaAirVInstAt(insts, al_wrap((ni - 2n))), xaAirVInstAt(insts, al_wrap((ni - 1n))), cn, uc)) &&
    (!(xaBeWasmDmSbpushBody(t1, f1, k1, xaAirVOpArg1(nth(0n, nth(1n, rtj))), xaAirVOpArg1(nth(1n, nth(1n, rtj))), nth(2n, rtj), nth(3n, rtj), bmap, uc, icm, vbitsm, usarm, fixm) === null)))) {
    return cons(2n, rtj);
  } else if (((ni >= 1n) &&
    al_truthy((() => {
      const i0 = xaAirVInstAt(insts, al_wrap((ni - 1n)));
      const pv = xaBeWasmGdDst(i0);
      const a0 = xaAirInstArgs(i0);
      const pwfb = (bmap.get(t1) ?? null);
      return (
        al_truthy(pv)
          ? (
            al_equal(pv, cn)
              ? (
                al_equal((uc.get(pv) ?? null), 1n)
                  ? (
                    al_equal(al_str(xaAirInstOp(i0)), "l.eq")
                      ? (
                        (xaListLen(a0) === 2n)
                          ? (
                            al_eq(xaAirVOpTag(nth(0n, a0)), sym("var"))
                              ? (
                                al_truthy(stringEqAt(xaAirVOpArg1(nth(0n, a0)), 0n, "pwf_"))
                                  ? (
                                    al_eq(xaAirVOpTag(nth(1n, a0)), sym("imm-i")) &&
                                    (
                                      al_equal(xaAirVOpArg1(nth(1n, a0)), 0n) &&
                                      (
                                        al_bool((!(pwfb === null))) &&
                                        (
                                          al_bool((xaAirBlkParams(pwfb) === null)) &&
                                          (
                                            al_bool((!(al_truthy(xaAirVHasAttrP(xaAirBlkAttrs(pwfb), "handler"))))) &&
                                            (
                                              al_bool((xaAirVNinsts(xaAirBlkInsts(pwfb)) === 2n)) &&
                                              (
                                                al_bool((!(xaAirBlkTerm(pwfb) === null))) &&
                                                al_equal(al_str(xaAirTermOp(xaAirBlkTerm(pwfb))), "br")
                                              )
                                            )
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
      );
    })()))) {
    const pwfb = (bmap.get(t1) ?? null);
    const pta = xaAirTermArgs(xaAirBlkTerm(pwfb));
    const p0 = xaAirVInstAt(xaAirBlkInsts(pwfb), 0n);
    const p1 = xaAirVInstAt(xaAirBlkInsts(pwfb), 1n);
    const pcn = (
      ((xaListLen(pta) === 3n) &&
        al_eq(xaAirVOpTag(nth(0n, pta)), sym("var")) &&
        (nth(2n, nth(1n, pta)) === null) &&
        (nth(2n, nth(2n, pta)) === null))
        ? xaAirVOpArg1(nth(0n, pta))
        : null
    );
    const rtj2 = ((pcn === null) ? null : xaBeWasmDmRtJump((bmap.get(nth(1n, nth(2n, pta))) ?? null), uc));
    const k2 = ((rtj2 === null) ? 0n : xaBeWasmDmSbpushWidth(nth(0n, rtj2)));
    if (((k2 > 0n) &&
      (xaListLen(nth(1n, rtj2)) === 2n) &&
      al_eq(xaAirVOpTag(nth(0n, nth(1n, rtj2))), sym("var")) &&
      al_eq(xaAirVOpTag(nth(1n, nth(1n, rtj2))), sym("var")) &&
      al_truthy(xaBeWasmDmSandboxPairP(p0, p1, pcn, uc)) &&
      al_equal(xaBeWasmDmSbpushBody(nth(1n, nth(1n, pta)), nth(1n, nth(2n, pta)), k2, xaAirVOpArg1(nth(0n, nth(1n, rtj2))), xaAirVOpArg1(nth(1n, nth(1n, rtj2))), nth(2n, rtj2), nth(3n, rtj2), bmap, uc, icm, vbitsm, usarm, fixm), f1))) {
      return cons(1n, rtj2);
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Verify bounds-check block `bt` (`lr = l.load i64 v 3; bc = (k < lr); br bc load_blk trap_bounds`) for exact index `k >= 0`. */
// local
function xaBeWasmDmBoundsBlkP(bt: unknown, v: unknown, k: unknown, j: unknown, bmap: unknown, uc: unknown): unknown {
  if (((bt === null) ||
    pairp(xaAirBlkParams(bt)) ||
    al_truthy(xaAirVHasAttrP(xaAirBlkAttrs(bt), "handler")) ||
    (!(xaAirVNinsts(xaAirBlkInsts(bt)) === 2n)))) {
    return null;
  } else {
    const bis = xaAirBlkInsts(bt);
    const b0 = xaAirVInstAt(bis, 0n);
    const b1 = xaAirVInstAt(bis, 1n);
    const lr = xaBeWasmGdDst(b0);
    const bc = xaBeWasmGdDst(b1);
    const a0 = xaAirInstArgs(b0);
    const a1 = xaAirInstArgs(b1);
    const op1 = al_str(xaAirInstOp(b1));
    const cmpOk = (
      al_bool((xaListLen(a1) === 2n)) &&
      (
        (
          (al_equal(op1, "l.ult") || al_equal(op1, "l.lt")) &&
          (
            al_eq(xaAirVOpTag(nth(0n, a1)), sym("imm-i")) &&
            (
              al_equal(xaAirVOpArg1(nth(0n, a1)), k) &&
              (al_eq(xaAirVOpTag(nth(1n, a1)), sym("var")) && al_equal(xaAirVOpArg1(nth(1n, a1)), lr))
            )
          )
        ) ||
        (
          (al_equal(op1, "l.ugt") || al_equal(op1, "l.gt")) &&
          (
            al_eq(xaAirVOpTag(nth(0n, a1)), sym("var")) &&
            (
              al_equal(xaAirVOpArg1(nth(0n, a1)), lr) &&
              (al_eq(xaAirVOpTag(nth(1n, a1)), sym("imm-i")) && al_equal(xaAirVOpArg1(nth(1n, a1)), k))
            )
          )
        )
      )
    );
    const btm = xaAirBlkTerm(bt);
    const bta = (((!(btm === null)) && al_equal(al_str(xaAirTermOp(btm)), "br")) ? xaAirTermArgs(btm) : null);
    const lj1 = (
      ((xaListLen(bta) === 3n) &&
        (nth(2n, nth(1n, bta)) === null) &&
        (nth(2n, nth(2n, bta)) === null))
        ? xaBeWasmDmLoadJump((bmap.get(nth(1n, nth(1n, bta))) ?? null), uc)
        : null
    );
    const eb = ((lj1 === null) ? null : (bmap.get(nth(1n, nth(2n, bta))) ?? null));
    return (
      al_truthy(lr)
        ? (
          al_truthy(bc)
            ? (
              al_truthy(cmpOk)
                ? (
                  al_equal((uc.get(lr) ?? null), 1n) &&
                  (
                    al_equal((uc.get(bc) ?? null), 1n) &&
                    (
                      al_equal(al_str(xaAirInstOp(b0)), "l.load") &&
                      (
                        al_bool((xaListLen(a0) === 3n)) &&
                        (
                          al_equal(xaAirVOpArg1(nth(0n, a0)), "i64") &&
                          (
                            al_eq(xaAirVOpTag(nth(1n, a0)), sym("var")) &&
                            (
                              al_equal(xaAirVOpArg1(nth(1n, a0)), v) &&
                              (
                                al_eq(xaAirVOpTag(nth(2n, a0)), sym("imm-i")) &&
                                (
                                  al_equal(xaAirVOpArg1(nth(2n, a0)), 3n) &&
                                  (
                                    al_eq(xaAirVOpTag(nth(0n, bta)), sym("var")) &&
                                    (
                                      al_equal(xaAirVOpArg1(nth(0n, bta)), bc) &&
                                      (
                                        al_bool((!(lj1 === null))) &&
                                        (
                                          al_equal(nth(0n, lj1), v) &&
                                          (
                                            al_equal(nth(1n, lj1), al_wrap((11n + al_wrap((8n * k))))) &&
                                            (
                                              al_equal(nth(2n, lj1), j) &&
                                              (
                                                al_bool((!(eb === null))) &&
                                                (
                                                  al_bool((xaAirBlkParams(eb) === null)) &&
                                                  (
                                                    al_bool((!(al_truthy(xaAirVHasAttrP(xaAirBlkAttrs(eb), "handler"))))) &&
                                                    (
                                                      al_bool((xaAirVNinsts(xaAirBlkInsts(eb)) === 0n)) &&
                                                      (
                                                        al_bool((!(xaAirBlkTerm(eb) === null))) &&
                                                        (
                                                          al_equal(al_str(xaAirTermOp(xaAirBlkTerm(eb))), "trap") &&
                                                          (
                                                            al_bool((xaListLen(xaAirTermArgs(xaAirBlkTerm(eb))) === 1n)) &&
                                                            al_equal(al_str(xaAirVOpArg1(head(xaAirTermArgs(xaAirBlkTerm(eb))))), "bounds")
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
                : null
            )
            : null
        )
        : null
    );
  }
}

/** Verify `b120 -> b152 -> {braw-nm, bc-nm}` raw-struct subtag dispatch on `sv`; return `braw-nm` or nil. */
// local
function xaBeWasmDmRawSubChain(f1: unknown, sv: unknown, bcNm: unknown, bmap: unknown, uc: unknown): unknown {
  const m120 = xaBeWasmDmEqBr((bmap.get(f1) ?? null), sv, 120n, uc);
  if ((m120 === null)) {
    return null;
  } else {
    const brawNm = nth(1n, m120);
    const m152 = xaBeWasmDmEqBr((bmap.get(nth(2n, m120)) ?? null), sv, 152n, uc);
    if (((!(m152 === null)) && al_equal(nth(1n, m152), brawNm) && al_equal(nth(2n, m152), bcNm))) {
      return brawNm;
    } else {
      return null;
    }
  }
}

/** Match full `tag==5 -> sub==104[/120/152] -> [bounds] -> load` vs `cold rt_b_vec_ref` / `rt_b_vec_len`; return `(list rnm args j nil)` or nil. */
// local
function xaBeWasmDmMatchTag5Vec(v: unknown, bsubNm: unknown, bcNm: unknown, bmap: unknown, uc: unknown, icm: unknown): unknown {
  const rtj = xaBeWasmDmRtJump((bmap.get(bcNm) ?? null), uc);
  const rnm = ((rtj === null) ? "" : nth(0n, rtj));
  const ra = ((rtj === null) ? null : nth(1n, rtj));
  const j = ((rtj === null) ? null : nth(2n, rtj));
  const bsub = (bmap.get(bsubNm) ?? null);
  if (((rtj === null) ||
    (!(nth(3n, rtj) === null)) ||
    (bsub === null) ||
    pairp(xaAirBlkParams(bsub)) ||
    al_truthy(xaAirVHasAttrP(xaAirBlkAttrs(bsub), "handler")) ||
    (!(xaAirVNinsts(xaAirBlkInsts(bsub)) === 3n)) ||
    (xaAirBlkTerm(bsub) === null) ||
    (!(al_equal(al_str(xaAirTermOp(xaAirBlkTerm(bsub))), "br"))) ||
    (!pairp(ra)) ||
    (!(al_eq(xaAirVOpTag(head(ra)), sym("var")))) ||
    (!(al_equal(xaAirVOpArg1(head(ra)), v))))) {
    return null;
  } else {
    const is = xaAirBlkInsts(bsub);
    const ta = xaAirTermArgs(xaAirBlkTerm(bsub));
    const i0 = xaAirVInstAt(is, 0n);
    const i1 = xaAirVInstAt(is, 1n);
    const i2 = xaAirVInstAt(is, 2n);
    const hv = xaBeWasmGdDst(i0);
    const sv = xaBeWasmGdDst(i1);
    const c1 = xaBeWasmGdDst(i2);
    const a0 = xaAirInstArgs(i0);
    const a1 = xaAirInstArgs(i1);
    const a2 = xaAirInstArgs(i2);
    const okHdr = (
      al_truthy(hv)
        ? (
          al_truthy(sv)
            ? (
              al_truthy(c1)
                ? (
                  al_equal((uc.get(c1) ?? null), 1n) &&
                  (
                    al_equal(al_str(xaAirInstOp(i0)), "l.load") &&
                    (
                      al_bool((xaListLen(a0) === 3n)) &&
                      (
                        al_equal(xaAirVOpArg1(nth(0n, a0)), "i64") &&
                        (
                          al_eq(xaAirVOpTag(nth(1n, a0)), sym("var")) &&
                          (
                            al_equal(xaAirVOpArg1(nth(1n, a0)), v) &&
                            (
                              al_eq(xaAirVOpTag(nth(2n, a0)), sym("imm-i")) &&
                              (
                                al_equal(xaAirVOpArg1(nth(2n, a0)), -5n) &&
                                (
                                  al_equal(al_str(xaAirInstOp(i1)), "l.and") &&
                                  (
                                    al_bool((xaListLen(a1) === 2n)) &&
                                    (
                                      al_eq(xaAirVOpTag(nth(0n, a1)), sym("var")) &&
                                      (
                                        al_equal(xaAirVOpArg1(nth(0n, a1)), hv) &&
                                        (
                                          al_eq(xaAirVOpTag(nth(1n, a1)), sym("imm-i")) &&
                                          (
                                            al_equal(xaAirVOpArg1(nth(1n, a1)), 248n) &&
                                            (
                                              al_equal(al_str(xaAirInstOp(i2)), "l.eq") &&
                                              (
                                                al_bool((xaListLen(a2) === 2n)) &&
                                                (
                                                  al_eq(xaAirVOpTag(nth(0n, a2)), sym("var")) &&
                                                  (
                                                    al_equal(xaAirVOpArg1(nth(0n, a2)), sv) &&
                                                    (
                                                      al_eq(xaAirVOpTag(nth(1n, a2)), sym("imm-i")) &&
                                                      (
                                                        al_equal(xaAirVOpArg1(nth(1n, a2)), 104n) &&
                                                        (
                                                          al_bool((xaListLen(ta) === 3n)) &&
                                                          (
                                                            al_eq(xaAirVOpTag(nth(0n, ta)), sym("var")) &&
                                                            (
                                                              al_equal(xaAirVOpArg1(nth(0n, ta)), c1) &&
                                                              (al_bool((nth(2n, nth(1n, ta)) === null)) && al_bool((nth(2n, nth(2n, ta)) === null)))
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
                : null
            )
            : null
        )
        : null
    );
    const t1 = (al_truthy(okHdr) ? nth(1n, nth(1n, ta)) : null);
    const f1 = (al_truthy(okHdr) ? nth(1n, nth(2n, ta)) : null);
    if ((!al_truthy(okHdr))) {
      return null;
    } else if ((al_equal(rnm, "rt_b_vec_len") &&
      (xaListLen(ra) === 1n) &&
      al_equal((uc.get(hv) ?? null), 2n) &&
      al_equal((uc.get(sv) ?? null), 3n))) {
      const brawNm = xaBeWasmDmRawSubChain(f1, sv, bcNm, bmap, uc);
      if (((!(brawNm === null)) &&
        al_truthy(xaBeWasmDmVeclenArmsP((bmap.get(t1) ?? null), (bmap.get(brawNm) ?? null), v, hv, j, uc)))) {
        return rtj;
      } else {
        return null;
      }
    } else if ((al_equal(rnm, "rt_b_vec_ref") &&
      (xaListLen(ra) === 2n) &&
      al_eq(xaAirVOpTag(nth(1n, ra)), sym("var")))) {
      const k0 = (icm.get(xaAirVOpArg1(nth(1n, ra))) ?? null);
      const k = (((!(k0 === null)) && (k0 >= 0n)) ? k0 : null);
      const bt = (bmap.get(t1) ?? null);
      const lj0 = ((k === null) ? null : xaBeWasmDmLoadJump(bt, uc));
      const tOk = (
        (!(k === null))
          ? (
            ((!(lj0 === null)) &&
              al_equal(nth(0n, lj0), v) &&
              al_equal(nth(1n, lj0), al_wrap((11n + al_wrap((8n * k))))) &&
              al_equal(nth(2n, lj0), j))
              ? true
              : xaBeWasmDmBoundsBlkP(bt, v, k, j, bmap, uc)
          )
          : null
      );
      if ((!al_truthy(tOk))) {
        return null;
      } else if ((al_equal(f1, bcNm) && al_equal((uc.get(hv) ?? null), 1n) && al_equal((uc.get(sv) ?? null), 1n))) {
        if ((k === 1n)) {
          return ["rt_wasm_vref1", [head(ra)], j, null];
        } else {
          return rtj;
        }
      } else if (((k === 0n) && al_equal((uc.get(hv) ?? null), 1n) && al_equal((uc.get(sv) ?? null), 3n))) {
        const brawNm = xaBeWasmDmRawSubChain(f1, sv, bcNm, bmap, uc);
        const ljr = ((brawNm === null) ? null : xaBeWasmDmLoadJump((bmap.get(brawNm) ?? null), uc));
        if (((!(ljr === null)) &&
          al_equal(nth(0n, ljr), v) &&
          al_equal(nth(1n, ljr), 3n) &&
          al_equal(nth(2n, ljr), j))) {
          return rtj;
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

/** Construct rewritten block ending with `(= (rv val) (call.rt (sym rnm) args...))` and `(jump (blk-ref j (rv . extra)))`. */
// local
function xaBeWasmDmMkBlk(b: unknown, p0: unknown, rv: unknown, rnm: unknown, args: unknown, j: unknown, ex: unknown, tsrc: unknown): unknown {
  const p1 = cons(xaAirMkInst([[rv, "val"]], "call.rt", cons([sym("imm-sym"), rnm], args), null, tsrc, null), p0);
  return xaAirMkBlk(
    xaAirBlkId(b),
    xaAirBlkName(b),
    xaAirBlkParams(b),
    xaAirListToVec(reverse(p1)),
    xaAirMkTerm("jump", [[sym("blk-ref"), j, cons([sym("var"), rv], ex)]], tsrc, null),
    xaAirBlkAttrs(b)
  );
}

/** Pass 1 of diamond outlining: collapse fast `vref`/`vref0`, full `vec-ref`/`vec-len`, and `strbuf-push-*` diamonds. */
// local
function xaBeWasmDmPass1(blks: unknown, bi: unknown, nb: unknown, bmap: unknown, uc: unknown, icm: unknown, s104m: unknown, vbitsm: unknown, usarm: unknown, fixm: unknown, vt: unknown, nid: unknown, acc: unknown): unknown {
  if ((bi >= nb)) {
    return [xaAirListToVec(reverse(acc)), vt, nid];
  } else {
    const b = xaAirVBlkAt(blks, bi);
    const insts = xaAirBlkInsts(b);
    const ni = xaAirVNinsts(insts);
    const tm = xaAirBlkTerm(b);
    const ta = (((!(tm === null)) && al_equal(al_str(xaAirTermOp(tm)), "br")) ? xaAirTermArgs(tm) : null);
    const brOk = (
      al_bool((xaListLen(ta) === 3n)) &&
      (
        al_eq(xaAirVOpTag(nth(0n, ta)), sym("var")) &&
        (al_bool((nth(2n, nth(1n, ta)) === null)) && al_bool((nth(2n, nth(2n, ta)) === null)))
      )
    );
    const cn = (al_truthy(brOk) ? xaAirVOpArg1(nth(0n, ta)) : null);
    const t1 = (al_truthy(brOk) ? nth(1n, nth(1n, ta)) : null);
    const f1 = (al_truthy(brOk) ? nth(1n, nth(2n, ta)) : null);
    const tsrc = ((tm === null) ? null : xaAirTermSrc(tm));
    const sbm = (
      al_truthy(brOk)
        ? xaBeWasmDmMatchSbpush(insts, ni, cn, t1, f1, bmap, uc, icm, vbitsm, usarm, fixm)
        : null
    );
    const tt = ((al_truthy(brOk) && (sbm === null)) ? xaBeWasmGdTagTail(insts, ni) : null);
    const t5m = (
      ((!(tt === null)) && al_equal(nth(3n, tt), cn) && (nth(4n, tt) === 5n))
        ? xaBeWasmDmMatchTag5Vec(nth(0n, tt), t1, f1, bmap, uc, icm)
        : null
    );
    const lj1 = (
      (al_truthy(brOk) && (sbm === null) && (t5m === null))
        ? xaBeWasmDmLoadJump((bmap.get(t1) ?? null), uc)
        : null
    );
    const rtj = ((!(lj1 === null)) ? xaBeWasmDmRtJump((bmap.get(f1) ?? null), uc) : null);
    const lj2 = (((!(lj1 === null)) && (rtj === null)) ? xaBeWasmDmLoadJump((bmap.get(f1) ?? null), uc) : null);
    const rv = ("__wdm_" + al_str(nid));
    if ((!(sbm === null))) {
      return xaBeWasmDmPass1(blks, al_wrap((bi + 1n)), nb, bmap, uc, icm, s104m, vbitsm, usarm, fixm, mapPut(vt, rv, [rv, "val", null]), al_wrap((nid + 1n)), cons(
        xaBeWasmDmMkBlk(b, xaBeWasmGdPrefixRev(insts, 0n, al_wrap((ni - nth(0n, sbm))), null), rv, nth(1n, sbm), nth(2n, sbm), nth(3n, sbm), nth(4n, sbm), tsrc),
        acc
      ));
    } else if ((!(t5m === null))) {
      const p0 = xaBeWasmGdKeepTail(
        insts,
        ni,
        nth(1n, tt),
        nth(2n, tt),
        nth(3n, tt),
        uc,
        xaBeWasmGdPrefixRev(insts, 0n, al_wrap((ni - 3n)), null)
      );
      return xaBeWasmDmPass1(blks, al_wrap((bi + 1n)), nb, bmap, uc, icm, s104m, vbitsm, usarm, fixm, mapPut(vt, rv, [rv, "val", null]), al_wrap((nid + 1n)), cons(xaBeWasmDmMkBlk(b, p0, rv, nth(0n, t5m), nth(1n, t5m), nth(2n, t5m), null, tsrc), acc));
    } else if (((!(lj1 === null)) &&
      (!(rtj === null)) &&
      (nth(3n, rtj) === null) &&
      al_equal((s104m.get(cn) ?? null), nth(0n, lj1)) &&
      al_equal(nth(0n, rtj), "rt_b_vec_ref") &&
      (xaListLen(nth(1n, rtj)) === 2n) &&
      al_eq(xaAirVOpTag(head(nth(1n, rtj))), sym("var")) &&
      al_equal(xaAirVOpArg1(head(nth(1n, rtj))), nth(0n, lj1)) &&
      al_equal(nth(2n, rtj), nth(2n, lj1)) &&
      al_eq(xaAirVOpTag(nth(1n, nth(1n, rtj))), sym("var")) &&
      al_truthy((() => {
        const k = (icm.get(xaAirVOpArg1(nth(1n, nth(1n, rtj)))) ?? null);
        return (
          al_bool((!(k === null))) &&
          (al_bool((k >= 1n)) && al_equal(nth(1n, lj1), al_wrap((11n + al_wrap((8n * k))))))
        );
      })()))) {
      const k = (icm.get(xaAirVOpArg1(nth(1n, nth(1n, rtj)))) ?? null);
      return xaBeWasmDmPass1(blks, al_wrap((bi + 1n)), nb, bmap, uc, icm, s104m, vbitsm, usarm, fixm, mapPut(vt, rv, [rv, "val", null]), al_wrap((nid + 1n)), cons(
        xaBeWasmDmMkBlk(b, xaBeWasmGdPrefixRev(insts, 0n, ni, null), rv, ((k === 1n) ? "rt_wasm_vref1" : "rt_b_vec_ref"), ((k === 1n) ? [head(nth(1n, rtj))] : nth(1n, rtj)), nth(2n, lj1), null, tsrc),
        acc
      ));
    } else if (((!(lj1 === null)) &&
      (!(lj2 === null)) &&
      al_equal(nth(0n, lj1), (s104m.get(cn) ?? null)) &&
      al_equal(nth(0n, lj2), nth(0n, lj1)) &&
      al_equal(nth(2n, lj1), nth(2n, lj2)) &&
      al_equal(nth(1n, lj1), 11n) &&
      al_equal(nth(1n, lj2), 3n))) {
      return xaBeWasmDmPass1(blks, al_wrap((bi + 1n)), nb, bmap, uc, icm, s104m, vbitsm, usarm, fixm, mapPut(vt, rv, [rv, "val", null]), al_wrap((nid + 1n)), cons(
        xaBeWasmDmMkBlk(b, xaBeWasmGdPrefixRev(insts, 0n, ni, null), rv, "rt_wasm_vref0", [[sym("var"), nth(0n, lj1)]], nth(2n, lj1), null, tsrc),
        acc
      ));
    } else {
      return xaBeWasmDmPass1(blks, al_wrap((bi + 1n)), nb, bmap, uc, icm, s104m, vbitsm, usarm, fixm, vt, nid, cons(b, acc));
    }
  }
}

/** Pass 2 of diamond outlining: collapse known-vec `sub == 104` `vec-len` diamonds once `is104` has no external uses. */
// local
function xaBeWasmDmPass2(blks: unknown, bi: unknown, nb: unknown, bmap: unknown, uc: unknown, vt: unknown, nid: unknown, acc: unknown): unknown {
  if ((bi >= nb)) {
    return [xaAirListToVec(reverse(acc)), vt, nid];
  } else {
    const b = xaAirVBlkAt(blks, bi);
    const insts = xaAirBlkInsts(b);
    const ni = xaAirVNinsts(insts);
    const tm = xaAirBlkTerm(b);
    const ta = (((!(tm === null)) && al_equal(al_str(xaAirTermOp(tm)), "br")) ? xaAirTermArgs(tm) : null);
    const hit = (
      ((ni >= 3n) &&
        (xaListLen(ta) === 3n) &&
        al_eq(xaAirVOpTag(nth(0n, ta)), sym("var")) &&
        (nth(2n, nth(1n, ta)) === null) &&
        (nth(2n, nth(2n, ta)) === null))
        ? (() => {
          const i0 = xaAirVInstAt(insts, al_wrap((ni - 3n)));
          const i1 = xaAirVInstAt(insts, al_wrap((ni - 2n)));
          const i2 = xaAirVInstAt(insts, al_wrap((ni - 1n)));
          const hv = xaBeWasmGdDst(i0);
          const sv = xaBeWasmGdDst(i1);
          const c1 = xaBeWasmGdDst(i2);
          const a0 = xaAirInstArgs(i0);
          const a1 = xaAirInstArgs(i1);
          const a2 = xaAirInstArgs(i2);
          const b104 = (bmap.get(nth(1n, nth(1n, ta))) ?? null);
          const braw = (bmap.get(nth(1n, nth(2n, ta))) ?? null);
          const j = (
            ((!(b104 === null)) &&
              (!(xaAirBlkTerm(b104) === null)) &&
              al_equal(al_str(xaAirTermOp(xaAirBlkTerm(b104))), "jump"))
              ? nth(1n, head(xaAirTermArgs(xaAirBlkTerm(b104))))
              : null
          );
          if ((al_truthy(hv) &&
            al_truthy(sv) &&
            al_truthy(c1) &&
            al_truthy(j) &&
            al_equal(xaAirVOpArg1(nth(0n, ta)), c1) &&
            al_equal((uc.get(hv) ?? null), 2n) &&
            al_equal((uc.get(sv) ?? null), 1n) &&
            al_equal((uc.get(c1) ?? null), 1n) &&
            al_equal(al_str(xaAirInstOp(i0)), "l.load") &&
            (xaListLen(a0) === 3n) &&
            al_equal(xaAirVOpArg1(nth(0n, a0)), "i64") &&
            al_eq(xaAirVOpTag(nth(1n, a0)), sym("var")) &&
            al_eq(xaAirVOpTag(nth(2n, a0)), sym("imm-i")) &&
            al_equal(xaAirVOpArg1(nth(2n, a0)), -5n) &&
            al_equal(al_str(xaAirInstOp(i1)), "l.and") &&
            (xaListLen(a1) === 2n) &&
            al_eq(xaAirVOpTag(nth(0n, a1)), sym("var")) &&
            al_equal(xaAirVOpArg1(nth(0n, a1)), hv) &&
            al_eq(xaAirVOpTag(nth(1n, a1)), sym("imm-i")) &&
            al_equal(xaAirVOpArg1(nth(1n, a1)), 248n) &&
            al_equal(al_str(xaAirInstOp(i2)), "l.eq") &&
            (xaListLen(a2) === 2n) &&
            al_eq(xaAirVOpTag(nth(0n, a2)), sym("var")) &&
            al_equal(xaAirVOpArg1(nth(0n, a2)), sv) &&
            al_eq(xaAirVOpTag(nth(1n, a2)), sym("imm-i")) &&
            al_equal(xaAirVOpArg1(nth(1n, a2)), 104n) &&
            al_truthy(xaBeWasmDmVeclenArmsP(b104, braw, xaAirVOpArg1(nth(1n, a0)), hv, j, uc)))) {
            return cons(xaAirVOpArg1(nth(1n, a0)), j);
          } else {
            return null;
          }
        })()
        : null
    );
    if ((!(hit === null))) {
      const rv = ("__wdm_" + al_str(nid));
      return xaBeWasmDmPass2(blks, al_wrap((bi + 1n)), nb, bmap, uc, mapPut(vt, rv, [rv, "val", null]), al_wrap((nid + 1n)), cons(
        xaBeWasmDmMkBlk(b, xaBeWasmGdPrefixRev(insts, 0n, al_wrap((ni - 3n)), null), rv, "rt_b_vec_len", [[sym("var"), head(hit)]], tail(hit), null, xaAirTermSrc(tm)),
        acc
      ));
    } else {
      return xaBeWasmDmPass2(blks, al_wrap((bi + 1n)), nb, bmap, uc, vt, nid, cons(b, acc));
    }
  }
}

/** Apply compact Wasm32 fast/slow diamond outlining across all functions in `fns`. */
export function xaBeWasmDietDiamondsFns(fns: unknown, acc: unknown): unknown {
  if ((fns === null)) {
    return reverse(acc);
  } else {
    const fn = head(fns);
    const blks0 = xaAirFnBlocks(fn);
    const nb = xaAirVNblks(blks0);
    return xaBeWasmDietDiamondsFns(tail(fns), cons(
      (
        (nb <= 1n)
          ? fn
          : (() => {
            const sc0 = xaBeWasmGdScanBlks(blks0, 0n, nb, new Map(), new Map());
            const dm0 = xaBeWasmDmScanBlks(blks0, 0n, nb, new Map(), new Map(), new Map(), new Map(), new Map(), new Map(), new Map());
            const vt0 = (() => {
              const v = xaAirFnValtbl(fn);
              if ((v === null)) {
                return new Map();
              } else {
                return v;
              }
            })();
            const r1 = xaBeWasmDmPass1(blks0, 0n, nb, head(sc0), tail(sc0), nth(0n, dm0), nth(3n, dm0), nth(4n, dm0), nth(5n, dm0), nth(6n, dm0), vt0, 0n, null);
            const sc1 = xaBeWasmGdScanBlks(nth(0n, r1), 0n, nb, new Map(), new Map());
            const r2 = xaBeWasmDmPass2(nth(0n, r1), 0n, nb, head(sc1), tail(sc1), nth(1n, r1), nth(2n, r1), null);
            return xaAirMkFn(
              xaAirFnName(fn),
              xaAirFnParams(fn),
              xaAirFnRets(fn),
              xaAirFnEffects(fn),
              xaAirFnCaps(fn),
              nth(0n, r2),
              nth(1n, r2),
              xaAirFnValord(fn),
              xaAirFnBlkidx(fn),
              xaAirFnAttrs(fn)
            );
          })()
      ),
      acc
    ));
  }
}

/** AIR fixture (part A) with negative diamond/bounds/strbuf/veclen counterexamples that MUST NOT outline. */
// local
function xaBeWasmDietNegFixtureA(): unknown {
  return [
    sym("air-module"),
    sym("wasmdietnega"),
    [
      sym("func"),
      sym("neg_stricter_bounds"),
      [[sym("v"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("attrs"),
        [
          sym("effects"),
          sym("read"),
          sym("write"),
          sym("alloc"),
          sym("move"),
          sym("hp"),
          sym("trap"),
          sym("div"),
          sym("noreturn")
        ],
        [sym("caps")]
      ],
      [
        sym("block"),
        sym("entry"),
        [[sym("v"), sym("val")]],
        [sym("="), [sym("c1"), sym("val")], [sym("h.const"), [sym("i"), 1n]]],
        [sym("="), [sym("w"), sym("i64")], [sym("l.val.bits"), sym("v")]],
        [sym("="), [sym("tg"), sym("i64")], [sym("l.and"), sym("w"), [sym("i"), 7n]]],
        [sym("="), [sym("is5"), sym("b1")], [sym("l.eq"), sym("tg"), [sym("i"), 5n]]],
        [sym("br"), sym("is5"), sym("bsub"), sym("bc")]
      ],
      [
        sym("block"),
        sym("bsub"),
        null,
        [
          sym("="),
          [sym("h"), sym("i64")],
          [sym("l.load"), [sym("type"), sym("i64")], sym("v"), [sym("i"), -5n]]
        ],
        [sym("="), [sym("s"), sym("i64")], [sym("l.and"), sym("h"), [sym("i"), 248n]]],
        [sym("="), [sym("i104"), sym("b1")], [sym("l.eq"), sym("s"), [sym("i"), 104n]]],
        [sym("br"), sym("i104"), sym("bt"), sym("bc")]
      ],
      [
        sym("block"),
        sym("bt"),
        null,
        [
          sym("="),
          [sym("ln"), sym("i64")],
          [sym("l.load"), [sym("type"), sym("i64")], sym("v"), [sym("i"), 3n]]
        ],
        [sym("="), [sym("ok"), sym("b1")], [sym("l.ult"), [sym("i"), 2n], sym("ln")]],
        [sym("br"), sym("ok"), sym("bld"), sym("btr")]
      ],
      [
        sym("block"),
        sym("bld"),
        null,
        [
          sym("="),
          [sym("r"), sym("val")],
          [sym("l.load"), [sym("type"), sym("val")], sym("v"), [sym("i"), 19n]]
        ],
        [sym("jump"), sym("bj"), sym("r")]
      ],
      [sym("block"), sym("btr"), null, [sym("trap"), [sym("sym"), sym("bounds")]]],
      [
        sym("block"),
        sym("bc"),
        null,
        [
          sym("="),
          [sym("r2"), sym("val")],
          [sym("call.rt"), [sym("sym"), sym("rt_b_vec_ref")], sym("v"), sym("c1")]
        ],
        [sym("jump"), sym("bj"), sym("r2")]
      ],
      [sym("block"), sym("bj"), [[sym("res"), sym("val")]], [sym("ret"), sym("res")]]
    ],
    [
      sym("func"),
      sym("neg_k1_unrel"),
      [[sym("v"), sym("val")], [sym("p"), sym("b1")]],
      sym("->"),
      [sym("val")],
      [
        sym("attrs"),
        [
          sym("effects"),
          sym("read"),
          sym("write"),
          sym("alloc"),
          sym("move"),
          sym("hp"),
          sym("trap"),
          sym("div"),
          sym("noreturn")
        ],
        [sym("caps")]
      ],
      [
        sym("block"),
        sym("entry"),
        [[sym("v"), sym("val")], [sym("p"), sym("b1")]],
        [sym("="), [sym("c1"), sym("val")], [sym("h.const"), [sym("i"), 1n]]],
        [sym("br"), sym("p"), sym("bld"), sym("bc")]
      ],
      [
        sym("block"),
        sym("bld"),
        null,
        [
          sym("="),
          [sym("r"), sym("val")],
          [sym("l.load"), [sym("type"), sym("val")], sym("v"), [sym("i"), 19n]]
        ],
        [sym("jump"), sym("bj"), sym("r")]
      ],
      [
        sym("block"),
        sym("bc"),
        null,
        [
          sym("="),
          [sym("r2"), sym("val")],
          [sym("call.rt"), [sym("sym"), sym("rt_b_vec_ref")], sym("v"), sym("c1")]
        ],
        [sym("jump"), sym("bj"), sym("r2")]
      ],
      [sym("block"), sym("bj"), [[sym("res"), sym("val")]], [sym("ret"), sym("res")]]
    ],
    [
      sym("func"),
      sym("neg_veclen_2arg"),
      [[sym("v"), sym("val")], [sym("ex"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), [sym("effects"), sym("read")], [sym("caps")]],
      [
        sym("block"),
        sym("entry"),
        [[sym("v"), sym("val")], [sym("ex"), sym("i64")]],
        [
          sym("="),
          [sym("h"), sym("i64")],
          [sym("l.load"), [sym("type"), sym("i64")], sym("v"), [sym("i"), -5n]]
        ],
        [sym("="), [sym("s"), sym("i64")], [sym("l.and"), sym("h"), [sym("i"), 248n]]],
        [sym("="), [sym("i104"), sym("b1")], [sym("l.eq"), sym("s"), [sym("i"), 104n]]],
        [sym("br"), sym("i104"), sym("b104"), sym("braw")]
      ],
      [
        sym("block"),
        sym("b104"),
        null,
        [
          sym("="),
          [sym("d0"), sym("i64")],
          [sym("l.load"), [sym("type"), sym("i64")], sym("v"), [sym("i"), 3n]]
        ],
        [sym("="), [sym("d1"), sym("i64")], [sym("l.shl"), sym("d0"), [sym("i"), 3n]]],
        [sym("="), [sym("d2"), sym("val")], [sym("l.fix.word"), sym("d1")]],
        [sym("jump"), sym("bj"), sym("d2"), sym("ex")]
      ],
      [
        sym("block"),
        sym("braw"),
        null,
        [sym("="), [sym("e0"), sym("i64")], [sym("l.shr"), sym("h"), [sym("i"), 8n]]],
        [sym("="), [sym("e1"), sym("i64")], [sym("l.sub"), sym("e0"), [sym("i"), 8n]]],
        [sym("="), [sym("e2"), sym("val")], [sym("l.fix.word"), sym("e1")]],
        [sym("jump"), sym("bj"), sym("e2"), sym("ex")]
      ],
      [
        sym("block"),
        sym("bj"),
        [[sym("res"), sym("val")], [sym("y"), sym("i64")]],
        [sym("ret"), sym("res")]
      ]
    ],
    [
      sym("func"),
      sym("neg_sb_extra"),
      [[sym("sb"), sym("val")], [sym("x"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("attrs"),
        [
          sym("effects"),
          sym("read"),
          sym("write"),
          sym("alloc"),
          sym("move"),
          sym("hp"),
          sym("trap"),
          sym("div"),
          sym("noreturn")
        ],
        [sym("caps")]
      ],
      [
        sym("block"),
        sym("entry"),
        [[sym("sb"), sym("val")], [sym("x"), sym("val")]],
        [
          sym("="),
          [sym("s0"), sym("i64")],
          [sym("l.tc.load"), [sym("type"), sym("i64")], [sym("sym"), sym("sandbox")]]
        ],
        [sym("="), [sym("c0"), sym("b1")], [sym("l.ne"), sym("s0"), [sym("i"), 2n]]],
        [sym("br"), sym("c0"), sym("bw"), sym("bc")]
      ],
      [
        sym("block"),
        sym("bw"),
        null,
        [sym("="), [sym("vw"), sym("i64")], [sym("l.val.bits"), sym("sb")]],
        [sym("="), [sym("ob"), sym("i64")], [sym("l.sub"), sym("vw"), [sym("i"), 5n]]],
        [
          sym("="),
          [sym("ow"), sym("i64")],
          [sym("call.rt"), [sym("sym"), sym("rt_w1d_vec_writable")], sym("ob")]
        ],
        [sym("="), [sym("cw"), sym("b1")], [sym("l.ne"), sym("ow"), [sym("i"), 0n]]],
        [sym("br"), sym("cw"), sym("bcap"), sym("bc")]
      ],
      [
        sym("block"),
        sym("bcap"),
        null,
        [
          sym("="),
          [sym("nr"), sym("i64")],
          [sym("l.load"), [sym("type"), sym("i64")], sym("sb"), [sym("i"), 3n]]
        ],
        [
          sym("="),
          [sym("cp"), sym("i64")],
          [sym("l.load"), [sym("type"), sym("i64")], sym("sb"), [sym("i"), 11n]]
        ],
        [sym("="), [sym("cc"), sym("b1")], [sym("l.ult"), sym("nr"), sym("cp")]],
        [sym("br"), sym("cc"), sym("bst"), sym("bc")]
      ],
      [
        sym("block"),
        sym("bst"),
        null,
        [sym("="), [sym("b8"), sym("i8")], [sym("l.trunc"), [sym("type"), sym("i8")], [sym("i"), 99n]]],
        [
          sym("l.storex"),
          [sym("type"), sym("i8")],
          sym("sb"),
          sym("nr"),
          [sym("i"), 1n],
          [sym("i"), 19n],
          sym("b8")
        ],
        [sym("="), [sym("n1"), sym("i64")], [sym("l.add"), sym("nr"), [sym("i"), 1n]]],
        [sym("l.store"), [sym("type"), sym("i64")], sym("sb"), [sym("i"), 3n], sym("n1")],
        [sym("jump"), sym("bj"), sym("sb")]
      ],
      [
        sym("block"),
        sym("bc"),
        null,
        [
          sym("="),
          [sym("r"), sym("val")],
          [sym("call.rt"), [sym("sym"), sym("rt_fbip_strbuf_push_byte")], sym("sb"), sym("x")]
        ],
        [sym("jump"), sym("bj"), sym("r")]
      ],
      [sym("block"), sym("bj"), [[sym("res"), sym("val")]], [sym("ret"), sym("res")]]
    ],
    [
      sym("func"),
      sym("neg_sb_nonpwf"),
      [[sym("sb"), sym("val")], [sym("x"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("attrs"),
        [
          sym("effects"),
          sym("read"),
          sym("write"),
          sym("alloc"),
          sym("move"),
          sym("hp"),
          sym("trap"),
          sym("div"),
          sym("noreturn")
        ],
        [sym("caps")]
      ],
      [
        sym("block"),
        sym("entry"),
        [[sym("sb"), sym("val")], [sym("x"), sym("val")]],
        [
          sym("="),
          [sym("s0"), sym("i64")],
          [sym("l.tc.load"), [sym("type"), sym("i64")], [sym("sym"), sym("sandbox")]]
        ],
        [sym("="), [sym("c0"), sym("b1")], [sym("l.ne"), sym("s0"), [sym("i"), 2n]]],
        [sym("br"), sym("c0"), sym("bw"), sym("bc")]
      ],
      [
        sym("block"),
        sym("bw"),
        null,
        [sym("="), [sym("vw"), sym("i64")], [sym("l.val.bits"), sym("sb")]],
        [sym("="), [sym("ob"), sym("i64")], [sym("l.sub"), sym("vw"), [sym("i"), 5n]]],
        [
          sym("="),
          [sym("ow"), sym("i64")],
          [sym("call.rt"), [sym("sym"), sym("rt_w1d_vec_writable")], sym("ob")]
        ],
        [sym("="), [sym("cw"), sym("b1")], [sym("l.ne"), sym("ow"), [sym("i"), 0n]]],
        [sym("br"), sym("cw"), sym("bcap"), sym("bc")]
      ],
      [
        sym("block"),
        sym("bcap"),
        null,
        [
          sym("="),
          [sym("nr"), sym("i64")],
          [sym("l.load"), [sym("type"), sym("i64")], sym("sb"), [sym("i"), 3n]]
        ],
        [
          sym("="),
          [sym("cp"), sym("i64")],
          [sym("l.load"), [sym("type"), sym("i64")], sym("sb"), [sym("i"), 11n]]
        ],
        [sym("="), [sym("cc"), sym("b1")], [sym("l.ult"), sym("nr"), sym("cp")]],
        [sym("br"), sym("cc"), sym("bst"), sym("bc")]
      ],
      [
        sym("block"),
        sym("bst"),
        null,
        [sym("="), [sym("xw"), sym("i64")], [sym("l.val.bits"), sym("x")]],
        [sym("="), [sym("rv"), sym("i64")], [sym("l.sar"), sym("xw"), [sym("i"), 3n]]],
        [sym("="), [sym("b8"), sym("i8")], [sym("l.trunc"), [sym("type"), sym("i8")], sym("rv")]],
        [
          sym("l.storex"),
          [sym("type"), sym("i8")],
          sym("sb"),
          sym("nr"),
          [sym("i"), 1n],
          [sym("i"), 19n],
          sym("b8")
        ],
        [sym("="), [sym("n1"), sym("i64")], [sym("l.add"), sym("nr"), [sym("i"), 1n]]],
        [sym("l.store"), [sym("type"), sym("i64")], sym("sb"), [sym("i"), 3n], sym("n1")],
        [sym("jump"), sym("bj"), sym("sb"), [sym("i"), 42n]]
      ],
      [
        sym("block"),
        sym("bc"),
        null,
        [
          sym("="),
          [sym("r"), sym("val")],
          [sym("call.rt"), [sym("sym"), sym("rt_fbip_strbuf_push_byte")], sym("sb"), sym("x")]
        ],
        [sym("jump"), sym("bj"), sym("r"), [sym("i"), 0n]]
      ],
      [
        sym("block"),
        sym("bj"),
        [[sym("res"), sym("val")], [sym("liveflag"), sym("i64")]],
        [sym("ret"), sym("res")]
      ]
    ]
  ];
}

/** AIR fixture (part B) with negative match2/ADT/const-ret counterexamples and valid positive patterns. */
// local
function xaBeWasmDietNegFixtureB(): unknown {
  return [
    sym("air-module"),
    sym("wasmdietnegb"),
    [sym("data"), sym("str_rt"), sym("string"), "Runtime type error"],
    [sym("data"), sym("str_ma"), sym("string"), "corrupted ADT arity"],
    [sym("data"), sym("str_mf"), sym("string"), "Match failure"],
    [
      sym("func"),
      sym("neg_match2_esc"),
      [[sym("v"), sym("val")], [sym("vl"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("attrs"),
        [
          sym("effects"),
          sym("read"),
          sym("write"),
          sym("alloc"),
          sym("move"),
          sym("hp"),
          sym("trap"),
          sym("div"),
          sym("noreturn")
        ],
        [sym("caps")]
      ],
      [
        sym("block"),
        sym("entry"),
        [[sym("v"), sym("val")], [sym("vl"), sym("val")]],
        [sym("="), [sym("lb"), sym("i64")], [sym("l.val.bits"), sym("vl")]],
        [sym("="), [sym("c0"), sym("b1")], [sym("l.ge"), sym("lb"), [sym("i"), 8n]]],
        [sym("br"), sym("c0"), sym("brt"), sym("bmf")]
      ],
      [
        sym("block"),
        sym("brt"),
        null,
        [sym("="), [sym("r"), sym("val")], [sym("call.rt"), [sym("sym"), sym("rt_wasm_vref0")], sym("v")]],
        [sym("jump"), sym("bt"), sym("r")]
      ],
      [
        sym("block"),
        sym("bt"),
        [[sym("tp"), sym("val")]],
        [sym("="), [sym("eb"), sym("i64")], [sym("l.val.bits"), sym("tp")]],
        [sym("="), [sym("ce0"), sym("b1")], [sym("l.eq"), sym("eb"), [sym("i"), 80n]]],
        [sym("br"), sym("ce0"), sym("ch0"), sym("cx1")]
      ],
      [
        sym("block"),
        sym("ch0"),
        null,
        [sym("="), [sym("ci0"), sym("b1")], [sym("l.eq"), sym("lb"), [sym("i"), 16n]]],
        [sym("br"), sym("ci0"), sym("a0"), sym("bma")]
      ],
      [
        sym("block"),
        sym("cx1"),
        null,
        [sym("="), [sym("xi1"), sym("b1")], [sym("l.eq"), sym("eb"), [sym("i"), 88n]]],
        [sym("br"), sym("xi1"), sym("ch1"), sym("bmf")]
      ],
      [
        sym("block"),
        sym("ch1"),
        null,
        [sym("="), [sym("ci1"), sym("b1")], [sym("l.eq"), sym("lb"), [sym("i"), 16n]]],
        [sym("br"), sym("ci1"), sym("a1"), sym("bma")]
      ],
      [sym("block"), sym("a0"), null, [sym("ret"), sym("tp")]],
      [sym("block"), sym("a1"), null, [sym("ret"), sym("v")]],
      [
        sym("block"),
        sym("bma"),
        null,
        [sym("="), [sym("em"), sym("val")], [sym("h.const"), [sym("data"), sym("str_ma")]]],
        [sym("trap"), [sym("sym"), sym("user")], sym("em")]
      ],
      [
        sym("block"),
        sym("bmf"),
        null,
        [sym("="), [sym("ef"), sym("val")], [sym("h.const"), [sym("data"), sym("str_mf")]]],
        [sym("trap"), [sym("sym"), sym("user")], sym("ef")]
      ]
    ],
    [
      sym("func"),
      sym("neg_adt_inv"),
      [[sym("a"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("attrs"),
        [
          sym("effects"),
          sym("read"),
          sym("write"),
          sym("alloc"),
          sym("move"),
          sym("hp"),
          sym("trap"),
          sym("div"),
          sym("noreturn")
        ],
        [sym("caps")]
      ],
      [
        sym("block"),
        sym("entry"),
        [[sym("a"), sym("val")]],
        [sym("="), [sym("l0"), sym("i64")], [sym("l.val.bits"), sym("a")]],
        [sym("="), [sym("l1"), sym("i64")], [sym("l.and"), sym("l0"), [sym("i"), 7n]]],
        [sym("="), [sym("l2"), sym("b1")], [sym("l.eq"), sym("l1"), [sym("i"), 5n]]],
        [sym("br"), sym("l2"), sym("lb0"), sym("els1")]
      ],
      [
        sym("block"),
        sym("lb0"),
        null,
        [
          sym("="),
          [sym("l3"), sym("i64")],
          [sym("l.load"), [sym("type"), sym("i64")], sym("a"), [sym("i"), -5n]]
        ],
        [sym("="), [sym("l4"), sym("i64")], [sym("l.and"), sym("l3"), [sym("i"), 248n]]],
        [sym("="), [sym("l5"), sym("b1")], [sym("l.eq"), sym("l4"), [sym("i"), 104n]]],
        [sym("br"), sym("l5"), sym("and2"), sym("els1")]
      ],
      [
        sym("block"),
        sym("and2"),
        null,
        [
          sym("="),
          [sym("l8"), sym("i64")],
          [sym("l.load"), [sym("type"), sym("i64")], sym("a"), [sym("i"), 3n]]
        ],
        [sym("="), [sym("c8"), sym("b1")], [sym("l.ge"), sym("l8"), [sym("i"), 1n]]],
        [sym("br"), sym("c8"), sym("and4"), sym("els1")]
      ],
      [
        sym("block"),
        sym("and4"),
        null,
        [
          sym("="),
          [sym("v10"), sym("val")],
          [sym("l.load"), [sym("type"), sym("val")], sym("a"), [sym("i"), 11n]]
        ],
        [sym("="), [sym("l11"), sym("i64")], [sym("l.val.bits"), sym("v10")]],
        [sym("="), [sym("l12"), sym("i64")], [sym("l.and"), sym("l11"), [sym("i"), 7n]]],
        [sym("="), [sym("c11"), sym("b1")], [sym("l.eq"), sym("l12"), [sym("i"), 0n]]],
        [sym("br"), sym("c11"), sym("and6"), sym("lb3")]
      ],
      [
        sym("block"),
        sym("and6"),
        null,
        [sym("="), [sym("c14"), sym("b1")], [sym("l.ge"), sym("l11"), [sym("i"), 80n]]],
        [sym("br"), sym("c14"), sym("and7"), [sym("lb4"), sym("c11")]]
      ],
      [
        sym("block"),
        sym("and7"),
        null,
        [sym("="), [sym("c16"), sym("b1")], [sym("l.lt"), sym("l11"), [sym("i"), 96n]]],
        [sym("br"), sym("c16"), sym("ok"), [sym("lb4"), sym("c11")]]
      ],
      [
        sym("block"),
        sym("lb3"),
        null,
        [sym("="), [sym("l18"), sym("b1")], [sym("l.eq"), sym("l12"), [sym("i"), 6n]]],
        [sym("br"), sym("l18"), sym("and8"), sym("els1")]
      ],
      [
        sym("block"),
        sym("lb4"),
        [[sym("l19"), sym("b1")]],
        [sym("br"), sym("l19"), sym("and8"), sym("els1")]
      ],
      [
        sym("block"),
        sym("and8"),
        null,
        [sym("="), [sym("v19"), sym("val")], [sym("h.const"), [sym("i"), 10n]]],
        [sym("br"), sym("c11"), sym("lb5"), sym("lb6")]
      ],
      [
        sym("block"),
        sym("lb5"),
        null,
        [sym("="), [sym("l26"), sym("b1")], [sym("l.ge"), sym("l11"), [sym("i"), 80n]]],
        [sym("br"), sym("l26"), sym("and9"), sym("els1")]
      ],
      [
        sym("block"),
        sym("lb6"),
        null,
        [
          sym("="),
          [sym("l27"), sym("val")],
          [sym("call.rt"), [sym("sym"), sym("rt_b_ge")], sym("v10"), sym("v19")]
        ],
        [sym("="), [sym("l28"), sym("i64")], [sym("l.val.bits"), sym("l27")]],
        [sym("="), [sym("l29"), sym("b1")], [sym("l.ne"), sym("l28"), [sym("i"), 7n]]],
        [sym("br"), sym("l29"), sym("and9"), sym("els1")]
      ],
      [
        sym("block"),
        sym("and9"),
        null,
        [sym("="), [sym("v21"), sym("val")], [sym("h.const"), [sym("i"), 12n]]],
        [sym("="), [sym("l30"), sym("i64")], [sym("l.val.bits"), sym("v10")]],
        [sym("="), [sym("l31"), sym("i64")], [sym("l.and"), sym("l30"), [sym("i"), 7n]]],
        [sym("="), [sym("l32"), sym("b1")], [sym("l.eq"), sym("l31"), [sym("i"), 0n]]],
        [sym("br"), sym("l32"), sym("lb8"), sym("lb9")]
      ],
      [
        sym("block"),
        sym("lb8"),
        null,
        [sym("="), [sym("l33"), sym("b1")], [sym("l.lt"), sym("l30"), [sym("i"), 96n]]],
        [sym("br"), sym("l33"), sym("ok"), sym("els1")]
      ],
      [
        sym("block"),
        sym("lb9"),
        null,
        [
          sym("="),
          [sym("l34"), sym("val")],
          [sym("call.rt"), [sym("sym"), sym("rt_b_lt")], sym("v10"), sym("v21")]
        ],
        [sym("="), [sym("l35"), sym("i64")], [sym("l.val.bits"), sym("l34")]],
        [sym("="), [sym("l36"), sym("b1")], [sym("l.eq"), sym("l35"), [sym("i"), 7n]]],
        [sym("br"), sym("l36"), sym("ok"), sym("els1")]
      ],
      [sym("block"), sym("ok"), null, [sym("ret"), sym("a")]],
      [
        sym("block"),
        sym("els1"),
        null,
        [sym("="), [sym("er"), sym("val")], [sym("h.const"), [sym("data"), sym("str_rt")]]],
        [sym("trap"), [sym("sym"), sym("user")], sym("er")]
      ]
    ],
    [
      sym("func"),
      sym("neg_constret_coll"),
      [[sym("p"), sym("b1")]],
      sym("->"),
      [sym("val")],
      [
        sym("attrs"),
        [
          sym("effects"),
          sym("read"),
          sym("write"),
          sym("alloc"),
          sym("move"),
          sym("hp"),
          sym("trap"),
          sym("div"),
          sym("noreturn")
        ],
        [sym("caps")]
      ],
      [sym("block"), sym("entry"), [[sym("p"), sym("b1")]], [sym("br"), sym("p"), sym("b0"), sym("b1")]],
      [
        sym("block"),
        sym("b0"),
        null,
        [sym("="), [sym("x0"), sym("val")], [sym("h.const"), [sym("sym"), sym("a,s:b")]]],
        [sym("="), [sym("x1"), sym("val")], [sym("h.const"), [sym("sym"), sym("c")]]],
        [
          sym("="),
          [sym("r0"), sym("val")],
          [sym("call.rt"), [sym("sym"), sym("rt_alloc_vec2_wasm")], sym("x0"), sym("x1")]
        ],
        [sym("ret"), sym("r0")]
      ],
      [
        sym("block"),
        sym("b1"),
        null,
        [sym("="), [sym("y0"), sym("val")], [sym("h.const"), [sym("sym"), sym("a")]]],
        [sym("="), [sym("y1"), sym("val")], [sym("h.const"), [sym("sym"), sym("b,s:c")]]],
        [
          sym("="),
          [sym("r1"), sym("val")],
          [sym("call.rt"), [sym("sym"), sym("rt_alloc_vec2_wasm")], sym("y0"), sym("y1")]
        ],
        [sym("ret"), sym("r1")]
      ]
    ],
    [
      sym("func"),
      sym("pos_constret_same"),
      [[sym("p"), sym("b1")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), [sym("effects")], [sym("caps")]],
      [sym("block"), sym("entry"), [[sym("p"), sym("b1")]], [sym("br"), sym("p"), sym("b0"), sym("b1")]],
      [
        sym("block"),
        sym("b0"),
        null,
        [sym("="), [sym("x0"), sym("val")], [sym("h.const"), [sym("i"), 7n]]],
        [sym("ret"), sym("x0")]
      ],
      [
        sym("block"),
        sym("b1"),
        null,
        [sym("="), [sym("x1"), sym("val")], [sym("h.const"), [sym("i"), 7n]]],
        [sym("ret"), sym("x1")]
      ]
    ],
    [
      sym("func"),
      sym("pos_match2_ok"),
      [[sym("v"), sym("val")], [sym("vl"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("attrs"),
        [
          sym("effects"),
          sym("read"),
          sym("write"),
          sym("alloc"),
          sym("move"),
          sym("hp"),
          sym("trap"),
          sym("div"),
          sym("noreturn")
        ],
        [sym("caps")]
      ],
      [
        sym("block"),
        sym("entry"),
        [[sym("v"), sym("val")], [sym("vl"), sym("val")]],
        [sym("="), [sym("lb"), sym("i64")], [sym("l.val.bits"), sym("vl")]],
        [sym("="), [sym("c0"), sym("b1")], [sym("l.ge"), sym("lb"), [sym("i"), 8n]]],
        [sym("br"), sym("c0"), sym("brt"), sym("bmf")]
      ],
      [
        sym("block"),
        sym("brt"),
        null,
        [sym("="), [sym("r"), sym("val")], [sym("call.rt"), [sym("sym"), sym("rt_wasm_vref0")], sym("v")]],
        [sym("jump"), sym("bt"), sym("r")]
      ],
      [
        sym("block"),
        sym("bt"),
        [[sym("tp"), sym("val")]],
        [sym("="), [sym("eb"), sym("i64")], [sym("l.val.bits"), sym("tp")]],
        [sym("="), [sym("ce0"), sym("b1")], [sym("l.eq"), sym("eb"), [sym("i"), 80n]]],
        [sym("br"), sym("ce0"), sym("ch0"), sym("cx1")]
      ],
      [
        sym("block"),
        sym("ch0"),
        null,
        [sym("="), [sym("ci0"), sym("b1")], [sym("l.eq"), sym("lb"), [sym("i"), 16n]]],
        [sym("br"), sym("ci0"), sym("a0"), sym("bma")]
      ],
      [
        sym("block"),
        sym("cx1"),
        null,
        [sym("="), [sym("xi1"), sym("b1")], [sym("l.eq"), sym("eb"), [sym("i"), 88n]]],
        [sym("br"), sym("xi1"), sym("ch1"), sym("bmf")]
      ],
      [
        sym("block"),
        sym("ch1"),
        null,
        [sym("="), [sym("ci1"), sym("b1")], [sym("l.eq"), sym("lb"), [sym("i"), 16n]]],
        [sym("br"), sym("ci1"), sym("a1"), sym("bma")]
      ],
      [sym("block"), sym("a0"), null, [sym("ret"), sym("v")]],
      [sym("block"), sym("a1"), null, [sym("ret"), sym("vl")]],
      [
        sym("block"),
        sym("bma"),
        null,
        [sym("="), [sym("em"), sym("val")], [sym("h.const"), [sym("data"), sym("str_ma")]]],
        [sym("trap"), [sym("sym"), sym("user")], sym("em")]
      ],
      [
        sym("block"),
        sym("bmf"),
        null,
        [sym("="), [sym("ef"), sym("val")], [sym("h.const"), [sym("data"), sym("str_mf")]]],
        [sym("trap"), [sym("sym"), sym("user")], sym("ef")]
      ]
    ]
  ];
}

/** Return true iff AIR function `fn` contains a `call.rt` to `callee`. */
// local
function xaBeWasmDietFnCallsP(fn: unknown, callee: unknown): unknown {
  const blks = xaAirFnBlocks(fn);
  const nb = xaAirVNblks(blks);
  return xaBeWasmDietBlksCallP(blks, 0n, nb, callee);
}

/** Scan `blks[bi..nb-1]` for a `call.rt` to `callee`. */
// local
function xaBeWasmDietBlksCallP(blks: unknown, bi: unknown, nb: unknown, callee: unknown): unknown {
  if ((bi >= nb)) {
    return null;
  } else {
    const is = xaAirBlkInsts(xaAirVBlkAt(blks, bi));
    const ni = xaAirVNinsts(is);
    if (al_truthy(xaBeWasmDietInstsCallP(is, 0n, ni, callee))) {
      return true;
    } else {
      return xaBeWasmDietBlksCallP(blks, al_wrap((bi + 1n)), nb, callee);
    }
  }
}

/** Scan `insts[i..ni-1]` for a `call.rt` to `callee`. */
// local
function xaBeWasmDietInstsCallP(insts: unknown, i: unknown, ni: unknown, callee: unknown): unknown {
  if ((i >= ni)) {
    return null;
  } else {
    const ins = xaAirVInstAt(insts, i);
    const a = xaAirInstArgs(ins);
    if ((al_equal(al_str(xaAirInstOp(ins)), "call.rt") &&
      pairp(a) &&
      al_eq(xaAirVOpTag(head(a)), sym("imm-sym")) &&
      al_equal(al_str(xaAirVOpArg1(head(a))), callee))) {
      return true;
    } else {
      return xaBeWasmDietInstsCallP(insts, al_wrap((i + 1n)), ni, callee);
    }
  }
}

/** Normalize internal `"user_str"` traps back to `"user"` across `blks[bi..nb-1]` for post-diet AIR verification. */
// local
function xaBeWasmDietNormUstrBlks(blks: unknown, bi: unknown, nb: unknown, acc: unknown): unknown {
  if ((bi >= nb)) {
    return xaAirListToVec(reverse(acc));
  } else {
    const b = xaAirVBlkAt(blks, bi);
    const tm = xaAirBlkTerm(b);
    const ta = (((!(tm === null)) && al_equal(al_str(xaAirTermOp(tm)), "trap")) ? xaAirTermArgs(tm) : null);
    const ntm = (
      ((xaListLen(ta) === 2n) && al_equal(al_str(xaAirVOpArg1(head(ta))), "user_str"))
        ? xaAirMkTerm("trap", [[sym("imm-sym"), "user"], nth(1n, ta)], xaAirTermSrc(tm), xaAirTermAttrs(tm))
        : tm
    );
    return xaBeWasmDietNormUstrBlks(blks, al_wrap((bi + 1n)), nb, cons(
      xaAirMkBlk(
        xaAirBlkId(b),
        xaAirBlkName(b),
        xaAirBlkParams(b),
        xaAirBlkInsts(b),
        ntm,
        xaAirBlkAttrs(b)
      ),
      acc
    ));
  }
}

/** Normalize `"user_str"` traps across all functions in `fns` for post-diet AIR verification. */
// local
function xaBeWasmDietNormUstrFns(fns: unknown, acc: unknown): unknown {
  if ((fns === null)) {
    return reverse(acc);
  } else {
    const fn = head(fns);
    const bs = xaAirFnBlocks(fn);
    return xaBeWasmDietNormUstrFns(tail(fns), cons(
      xaAirMkFn(
        xaAirFnName(fn),
        xaAirFnParams(fn),
        xaAirFnRets(fn),
        xaAirFnEffects(fn),
        xaAirFnCaps(fn),
        xaBeWasmDietNormUstrBlks(bs, 0n, xaAirVNblks(bs), null),
        xaAirFnValtbl(fn),
        xaAirFnValord(fn),
        xaAirFnBlkidx(fn),
        xaAirFnAttrs(fn)
      ),
      acc
    ));
  }
}

/** Verify post-diet AIR module `m` with `xa-air-verify-mod-opts` after normalizing internal `user_str` traps. */
// local
function xaBeWasmDietVerifyPost(m: unknown): unknown {
  const m1 = xaAirMkMod(
    xaAirModName(m),
    xaAirModData(m),
    xaBeWasmDietNormUstrFns(xaAirModFuncs(m), null),
    xaAirModAttrs(m)
  );
  const chk = xaAirVerifyModOpts(m1, true);
  if (al_truthy(head(chk))) {
    return true;
  } else {
    throw new Error(("post-diet AIR verify failed: " + xaAirDrvJoinErrs(nth(1n, chk), "")));
  }
}

/**
 * CLI self-test (`alien-compiler --call xa-be-wasm-diet-neg-selftest-cli`) verifying all negative diamond/guard/dedup
 * counterexamples stay un-rewritten and positive rewrites pass `xa-air-verify-mod-opts` post-diet.
 */
/** @caps (!io !try) */
export function xaBeWasmDietNegSelftestCli(): unknown {
  const pa = xaAirParseMod(xaBeWasmDietNegFixtureA());
  const ma = (al_truthy(xaAirErrP(pa)) ? (() => { throw new Error(tail(pa)); })() : tail(pa));
  const ca = xaAirVerifyModOpts(ma, true);
  const _a0 = (al_truthy(head(ca)) ? true : (() => { throw new Error(xaAirDrvJoinErrs(nth(1n, ca), "")); })());
  const pb = xaAirParseMod(xaBeWasmDietNegFixtureB());
  const mb0 = (al_truthy(xaAirErrP(pb)) ? (() => { throw new Error(tail(pb)); })() : tail(pb));
  const cb = xaAirVerifyModOpts(mb0, true);
  const _b0 = (al_truthy(head(cb)) ? true : (() => { throw new Error(xaAirDrvJoinErrs(nth(1n, cb), "")); })());
  const dmb = xaAirBuildDataMapLoop(xaAirModData(mb0), new Map());
  const mb = xaBeWasmSpecPrintMod(mb0, dmb);
  const tdCmp = [null, null, null, null, null, null, null, null, mapPut(new Map(), "compact", true)];
  const tdDbg = [
    null,
    null,
    null,
    null,
    null,
    null,
    null,
    null,
    mapPut(mapPut(new Map(), "compact", true), "dbg", true)
  ];
  const oa = xaBeWasmSpecF64Mod(ma, null, tdCmp);
  const ob = xaBeWasmSpecF64Mod(mb, null, tdCmp);
  const obd = xaBeWasmSpecF64Mod(mb, null, tdDbg);
  const _v1 = xaBeWasmDietVerifyPost(oa);
  const _v2 = xaBeWasmDietVerifyPost(ob);
  const _v3 = xaBeWasmDietVerifyPost(obd);
  const fa = xaAirModFuncs(oa);
  const fb = xaAirModFuncs(ob);
  const fbd = xaAirModFuncs(obd);
  const ok = (
    (!(al_truthy(xaBeWasmDietFnCallsP(nth(0n, fa), "rt_wasm_vref1"))))
      ? (
        (!(al_truthy(xaBeWasmDietFnCallsP(nth(1n, fa), "rt_wasm_vref1"))))
          ? (
            (!(al_truthy(xaBeWasmDietFnCallsP(nth(2n, fa), "rt_b_vec_len"))))
              ? (
                (xaAirVNblks(xaAirFnBlocks(nth(3n, fa))) === 6n)
                  ? (
                    (xaAirVNblks(xaAirFnBlocks(nth(4n, fa))) === 6n)
                      ? (
                        (!(al_truthy(xaBeWasmDietFnCallsP(nth(0n, fb), "rt_wasm_match_adt2"))))
                          ? (
                            (!(al_truthy(xaBeWasmDietFnCallsP(nth(1n, fb), "rt_wasm_chk_adt"))))
                              ? (
                                (xaAirVNblks(xaAirFnBlocks(nth(2n, fb))) === 3n)
                                  ? (
                                    (xaAirVNblks(xaAirFnBlocks(nth(3n, fb))) === 2n)
                                      ? (
                                        (xaAirVNblks(xaAirFnBlocks(nth(3n, fbd))) === 3n)
                                          ? xaBeWasmDietFnCallsP(nth(4n, fb), "rt_wasm_match_adt2")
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
    print("[PASS] wasm compact diet negative/positive + post-diet AIR verify self-test");
    return 0n;
  } else {
    throw new Error("wasm compact diet negative/positive assertion failed");
  }
}

