// [Alien pure view (go) | 155 fns, 0 structs | 4 effectful]
package alien

// Alien semantics helpers used below
type AlSym string

type AlPair struct {
	Head any
	Tail any
}

func alSym(s string) AlSym { return AlSym(s) }
func alTruthy(x any) bool { return x != nil && x != false } // only nil is false (0, "", [] are true)
func alAnd(a any, b func() any) any { if alTruthy(a) { return b() }; return nil }
func alOr(a any, b func() any) any { if alTruthy(a) { return a }; return b() }
func alEq(a, b any) (eq bool) {
	switch a.(type) {
	case []any, map[any]any:
		return false
	}
	defer func() {
		if recover() != nil {
			eq = false
		}
	}()
	return a == b
}
func alEqual(a, b any) bool { // structural equality
	switch x := a.(type) {
	case []any:
		y, ok := b.([]any)
		if !ok || len(x) != len(y) {
			return false
		}
		for i := range x {
			if !alEqual(x[i], y[i]) {
				return false
			}
		}
		return true
	case map[any]any:
		y, ok := b.(map[any]any)
		if !ok || len(x) != len(y) {
			return false
		}
		for k, v := range x {
			yv, exists := y[k]
			if !exists || !alEqual(v, yv) {
				return false
			}
		}
		return true
	default:
		return alEq(a, b)
	}
}
func alWrap(x int64) int64 { return (x << 3) >> 3 } // 61-bit fixnum wrap
func alShl(a, b int64) int64 { return int64(uint64(a) << (uint(b) & 63)) }
func alShr(a, b int64) int64 { return a >> (uint(b) & 63) }
func alAt(v any, i int64) any {
	switch x := v.(type) {
	case string:
		if i < 0 { i += int64(len(x)) }
		return int64(x[i])
	case []any:
		if i < 0 { i += int64(len(x)) }
		return x[i]
	case []float64:
		if i < 0 { i += int64(len(x)) }
		return x[i]
	case []int64:
		if i < 0 { i += int64(len(x)) }
		return x[i]
	case []float32:
		if i < 0 { i += int64(len(x)) }
		return float64(x[i])
	case []int32:
		if i < 0 { i += int64(len(x)) }
		return int64(x[i])
	case []uint8:
		if i < 0 { i += int64(len(x)) }
		return int64(x[i])
	default:
		return nil
	}
}
func alVecRef(v any, i int64) any { return alAt(v, i) }
func alLen(v any) int64 {
	switch x := v.(type) {
	case string:
		return int64(len(x))
	case []any:
		return int64(len(x))
	case []float64:
		return int64(len(x))
	case []int64:
		return int64(len(x))
	case []float32:
		return int64(len(x))
	case []int32:
		return int64(len(x))
	case []uint8:
		return int64(len(x))
	case map[any]any:
		return int64(len(x))
	default:
		return 0
	}
}
func alStr(x any) string {
	switch v := x.(type) {
	case string:
		return v
	case int64:
		if v == 0 { return "0" }
		neg := v < 0
		var u uint64
		if neg { u = uint64(-v) } else { u = uint64(v) }
		var buf [20]byte
		i := len(buf)
		for u > 0 { i--; buf[i] = byte('0' + u%10); u /= 10 }
		if neg { i--; buf[i] = '-' }
		return string(buf[i:])
	case int:
		return alStr(int64(v))
	case bool:
		if v { return "t" }
		return "nil"
	case nil:
		return "nil"
	default:
		return ""
	}
}
func alCat(parts ...any) string { out := ""; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }
func alGet(m any, k any) any { if mp, ok := m.(map[any]any); ok { return mp[k] }; panic("get: expected map[any]any") }
func alPut(m any, k, v any) any {
	if mp, ok := m.(map[any]any); ok {
		out := make(map[any]any, len(mp)+1)
		for mk, mv := range mp { out[mk] = mv }
		out[k] = v
		return out
	}
	return m
}

// Append unique elements of `xs` onto `acc` (preserving order of first appearance).
// local
func xaBeWasmScfgUniq(xs any, seen any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else if (!(alGet(seen, alHead(xs)) == nil)) {
		return xaBeWasmScfgUniq(alTail(xs), seen, acc)
	} else {
		return xaBeWasmScfgUniq(alTail(xs), alPut(seen, alHead(xs), true), alCons(alHead(xs), acc))
	}
}

// Build unique block-index successor map `bi -> (list succ-idx ...)` for blocks `i..nb-1`.
// local
func xaBeWasmScfgSuccs(blks any, i any, nb any, bidx any, m any) any {
	if (i >= nb) {
		return m
	} else {
		tm := xaAirBlkTerm(xaAirVBlkAt(blks, i))
		s0 := func() any { if (tm == nil) { return nil }; return xaBeWasmNamesToIdx(xaBeWasmTermSuccs(tm), bidx, nil) }()
		return xaBeWasmScfgSuccs(
			blks,
			alWrap((i + 1)),
			nb,
			bidx,
			alPut(m, i, xaBeWasmScfgUniq(s0, map[any]any{}, nil)),
		)
	}
}

// Push unvisited children of `u` onto DFS stack and record active-stack back-edges `(u . v)`.
// local
func xaBeWasmScfgDfsKids(u any, kids any, vis any, onStk any, pushRev any, back any) any {
	if (kids == nil) {
		return alCons(pushRev, back)
	} else {
		v := alHead(kids)
		if (!(alGet(onStk, v) == nil)) {
			return xaBeWasmScfgDfsKids(u, alTail(kids), vis, onStk, pushRev, alCons(alCons(u, v), back))
		} else if (alGet(vis, v) == nil) {
			return xaBeWasmScfgDfsKids(
				u,
				alTail(kids),
				vis,
				onStk,
				alCons(alCons(alSym("enter"), v), pushRev),
				back,
			)
		} else {
			return xaBeWasmScfgDfsKids(u, alTail(kids), vis, onStk, pushRev, back)
		}
	}
}

// Prepend reversed list `xs` onto `ys` (preserving original order of `xs` at front of `ys`).
// local
func xaBeWasmScfgPushRev(xs any, ys any) any {
	if (xs == nil) {
		return ys
	} else {
		return xaBeWasmScfgPushRev(alTail(xs), alCons(alHead(xs), ys))
	}
}

// Iterative DFS from block 0 producing `(list rpo vis back-edges)`.
// local
func xaBeWasmScfgDfs(stk any, succs any, vis any, onStk any, rpo any, back any) any {
	if (stk == nil) {
		return []any{rpo, vis, back}
	} else {
		top := alHead(stk)
		rem := alTail(stk)
		tag := alHead(top)
		u := alTail(top)
		if alEq(tag, alSym("exit")) {
			return xaBeWasmScfgDfs(rem, succs, vis, alPut(onStk, u, nil), alCons(u, rpo), back)
		} else if (!(alGet(vis, u) == nil)) {
			return xaBeWasmScfgDfs(rem, succs, vis, onStk, rpo, back)
		} else {
			vis1 := alPut(vis, u, true)
			on1 := alPut(onStk, u, true)
			kr := xaBeWasmScfgDfsKids(u, alGet(succs, u), vis1, on1, nil, back)
			stk1 := xaBeWasmScfgPushRev(reverse(alHead(kr)), alCons(alCons(alSym("exit"), u), rem))
			return xaBeWasmScfgDfs(stk1, succs, vis1, on1, rpo, alTail(kr))
		}
	}
}

// Map each reachable block index in `rpo` to its RPO number `0..nr-1`, returning the `orig-bi -> rpo-idx` map.
// local
func xaBeWasmScfgRpoPos(rpo any, i any, m any) any {
	if (rpo == nil) {
		return m
	} else {
		return xaBeWasmScfgRpoPos(alTail(rpo), alWrap((i + 1)), alPut(m, alHead(rpo), i))
	}
}

// Remap a single successor list from original block indices to RPO indices.
// local
func xaBeWasmScfgMapIdxs(xs any, rpos any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		ri := alGet(rpos, alHead(xs))
		return xaBeWasmScfgMapIdxs(
			alTail(xs),
			rpos,
			func() any { if (ri == nil) { return acc }; return alCons(ri, acc) }(),
		)
	}
}

// Record RPO predecessor `u` onto every RPO successor in `vs` inside `rpreds`.
// local
func xaBeWasmScfgAddPreds(u any, vs any, rpreds any) any {
	if (vs == nil) {
		return rpreds
	} else {
		v := alHead(vs)
		cur := alGet(rpreds, v)
		return xaBeWasmScfgAddPreds(
			u,
			alTail(vs),
			alPut(rpreds, v, alCons(u, func() any { if (cur == nil) { return nil }; return cur }())),
		)
	}
}

// Populate RPO-indexed `rsuccs` and `rpreds` across `rpo` list from index `ri`.
// local
func xaBeWasmScfgRgraph(rpo any, ri any, rpos any, succs any, rsuccs any, rpreds any) any {
	if (rpo == nil) {
		return alCons(rsuccs, rpreds)
	} else {
		vs := xaBeWasmScfgMapIdxs(alGet(succs, alHead(rpo)), rpos, nil)
		return xaBeWasmScfgRgraph(
			alTail(rpo),
			alWrap((ri + 1)),
			rpos,
			succs,
			alPut(rsuccs, ri, vs),
			xaBeWasmScfgAddPreds(ri, vs, rpreds),
		)
	}
}

// Intersect two dominator tree paths in RPO indices (`a`, `b`) until they meet.
// local
func xaBeWasmScfgDomInter(a any, b any, idom any) any {
	if (a == b) {
		return a
	} else if (a > b) {
		return xaBeWasmScfgDomInter(alGet(idom, a), b, idom)
	} else {
		return xaBeWasmScfgDomInter(a, alGet(idom, b), idom)
	}
}

// Compute candidate immediate dominator of RPO node `i` from its processed predecessors `ps`.
// local
func xaBeWasmScfgIdomNode(ps any, idom any, cur any) any {
	if (ps == nil) {
		return cur
	} else {
		p := alHead(ps)
		if (alGet(idom, p) == nil) {
			return xaBeWasmScfgIdomNode(alTail(ps), idom, cur)
		} else if (cur == nil) {
			return xaBeWasmScfgIdomNode(alTail(ps), idom, p)
		} else {
			return xaBeWasmScfgIdomNode(alTail(ps), idom, xaBeWasmScfgDomInter(p, cur, idom))
		}
	}
}

// One Cooper-Harvey-Kennedy sweep updating `idom` across RPO indices `1..nr-1`.
// local
func xaBeWasmScfgIdomSweep(i any, nr any, rpreds any, idom any, changed any) any {
	if (i >= nr) {
		return alCons(idom, changed)
	} else {
		ni := xaBeWasmScfgIdomNode(alGet(rpreds, i), idom, nil)
		old := alGet(idom, i)
		ch := ((!(ni == nil)) && (!(alEqual(ni, old))))
		return xaBeWasmScfgIdomSweep(
			alWrap((i + 1)),
			nr,
			rpreds,
			func() any { if alTruthy(ch) { return alPut(idom, i, ni) }; return idom }(),
			alOr(changed, func() any { return ch }),
		)
	}
}

// Iterate dominator sweeps until fixed point.
// local
func xaBeWasmScfgIdomFix(nr any, rpreds any, idom any) any {
	r := xaBeWasmScfgIdomSweep(1, nr, rpreds, idom, nil)
	if alTruthy(alTail(r)) {
		return xaBeWasmScfgIdomFix(nr, rpreds, alHead(r))
	} else {
		return alHead(r)
	}
}

// True when RPO node `a` dominates RPO node `b` in dominator tree `idom`.
// local
func xaBeWasmScfgDomP(a any, b any, idom any) any {
	if (a == b) {
		return true
	} else if ((b < a) || (b == 0)) {
		return nil
	} else {
		return xaBeWasmScfgDomP(a, alGet(idom, b), idom)
	}
}

// Verify reducibility: every DFS retreating edge `(u . v)` must have `v` dominating `u`.
// local
func xaBeWasmScfgRedP(back any, rpos any, idom any) any {
	if (back == nil) {
		return true
	} else if alTruthy(xaBeWasmScfgDomP(alGet(rpos, alTail(alHead(back))), alGet(rpos, alHead(alHead(back))), idom)) {
		return xaBeWasmScfgRedP(alTail(back), rpos, idom)
	} else {
		return nil
	}
}

// Partition outgoing edges of RPO node `u` into DAG edges (`dsuccs`/`indeg`) and natural back-edges (`nbacks`).
// local
func xaBeWasmScfgSplitU(u any, vs any, idom any, dacc any, indeg any, nbacks any) any {
	if (vs == nil) {
		return []any{reverse(dacc), indeg, nbacks}
	} else {
		v := alHead(vs)
		if alTruthy(xaBeWasmScfgDomP(v, u, idom)) {
			return xaBeWasmScfgSplitU(u, alTail(vs), idom, dacc, indeg, alCons(alCons(u, v), nbacks))
		} else {
			c := alGet(indeg, v)
			return xaBeWasmScfgSplitU(
				u,
				alTail(vs),
				idom,
				alCons(v, dacc),
				alPut(indeg, v, func() any { if (c == nil) { return 1 }; return alWrap((c + 1)) }()),
				nbacks,
			)
		}
	}
}

// Partition all edges across RPO nodes `i..nr-1` into `(list dsuccs indeg nbacks)`.
// local
func xaBeWasmScfgSplitEdges(i any, nr any, rsuccs any, idom any, dsuccs any, indeg any, nbacks any) any {
	if (i >= nr) {
		return []any{dsuccs, indeg, nbacks}
	} else {
		r := xaBeWasmScfgSplitU(i, alGet(rsuccs, i), idom, nil, indeg, nbacks)
		return xaBeWasmScfgSplitEdges(
			alWrap((i + 1)),
			nr,
			rsuccs,
			idom,
			alPut(dsuccs, i, nth(0, r)),
			nth(1, r),
			nth(2, r),
		)
	}
}

// Backward BFS collecting all RPO nodes belonging to the natural loop of `(u -> h)` into `body`.
// local
func xaBeWasmScfgLoopBfs(wl any, rpreds any, body any) any {
	if (wl == nil) {
		return body
	} else {
		ps := alGet(rpreds, alHead(wl))
		return xaBeWasmScfgLoopBfsPs(ps, alTail(wl), rpreds, body)
	}
}

// Push unvisited predecessors `ps` onto backward BFS worklist `wl` and `body` set.
// local
func xaBeWasmScfgLoopBfsPs(ps any, wl any, rpreds any, body any) any {
	if (ps == nil) {
		return xaBeWasmScfgLoopBfs(wl, rpreds, body)
	} else {
		p := alHead(ps)
		if (alGet(body, p) == nil) {
			return xaBeWasmScfgLoopBfsPs(alTail(ps), alCons(p, wl), rpreds, alPut(body, p, true))
		} else {
			return xaBeWasmScfgLoopBfsPs(alTail(ps), wl, rpreds, body)
		}
	}
}

// Build natural loop body sets `loops[h]` for every natural back-edge `(u . h)` in `nbacks`.
// local
func xaBeWasmScfgBuildLoops(nbacks any, rpreds any, loops any) any {
	if (nbacks == nil) {
		return loops
	} else {
		u := alHead(alHead(nbacks))
		h := alTail(alHead(nbacks))
		cur := func() any {
			b := alGet(loops, h)
			if (b == nil) {
				return alPut(map[any]any{}, h, true)
			} else {
				return b
			}
		}()
		b1 := func() any { if (alGet(cur, u) == nil) { return xaBeWasmScfgLoopBfs([]any{u}, rpreds, alPut(cur, u, true)) }; return cur }()
		return xaBeWasmScfgBuildLoops(alTail(nbacks), rpreds, alPut(loops, h, b1))
	}
}

// Find the innermost enclosing loop header `h != x` containing `x` (or -1 if top-level).
// local
func xaBeWasmScfgParentOf(x any, hs any, loops any, best any, bestSz any) any {
	if (hs == nil) {
		return best
	} else {
		h := alHead(hs)
		b := alGet(loops, h)
		sz := alLen(b)
		if ((!(h == x)) && (!(alGet(b, x) == nil)) && (sz < bestSz)) {
			return xaBeWasmScfgParentOf(x, alTail(hs), loops, h, sz)
		} else {
			return xaBeWasmScfgParentOf(x, alTail(hs), loops, best, bestSz)
		}
	}
}

// Map every RPO node `0..nr-1` to its innermost enclosing scope (`-1` or parent loop header).
// local
func xaBeWasmScfgParents(i any, nr any, hs any, loops any, m any) any {
	if (i >= nr) {
		return m
	} else {
		return xaBeWasmScfgParents(
			alWrap((i + 1)),
			nr,
			hs,
			loops,
			alPut(m, i, xaBeWasmScfgParentOf(i, hs, loops, -1, 1000000000)),
		)
	}
}

// Pick the best ready node from queue `rq`: defer cold dead-end blocks (`dsuccs == nil`), else smallest RPO index.
// local
func xaBeWasmScfgPickBest(rq any, cold any, dsuccs any, best any) any {
	if (rq == nil) {
		return best
	} else {
		x := alHead(rq)
		xc := ((!(alGet(cold, x) == nil)) && (alGet(dsuccs, x) == nil))
		bc := func() any { if (best == nil) { return true }; return ((!(alGet(cold, best) == nil)) && (alGet(dsuccs, best) == nil)) }()
		better := alOr(
			(best == nil),
			func() any {
				return alOr(
					alAnd((!alTruthy(xc)), func() any { return bc }),
					func() any {
						return (alEq(xc, bc) && (x < best))
					},
				)
			},
		)
		return xaBeWasmScfgPickBest(
			alTail(rq),
			cold,
			dsuccs,
			func() any { if alTruthy(better) { return x }; return best }(),
		)
	}
}

// Remove element `target` from list `xs`.
// local
func xaBeWasmScfgDel(xs any, target any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else if (alHead(xs) == target) {
		return xaBeWasmScfgPushRev(acc, alTail(xs))
	} else {
		return xaBeWasmScfgDel(alTail(xs), target, alCons(alHead(xs), acc))
	}
}

// Decrement DAG in-degrees of `vs` and enqueue newly zero-in-degree nodes into their scope's ready queue.
// local
func xaBeWasmScfgRelease(vs any, indeg any, ready any, parents any) any {
	if (vs == nil) {
		return alCons(indeg, ready)
	} else {
		v := alHead(vs)
		d := alWrap((alGet(indeg, v) - 1))
		ind1 := alPut(indeg, v, d)
		if (d == 0) {
			sc := alGet(parents, v)
			rq := alGet(ready, sc)
			return xaBeWasmScfgRelease(
				alTail(vs),
				ind1,
				alPut(ready, sc, alCons(v, func() any { if (rq == nil) { return nil }; return rq }())),
				parents,
			)
		} else {
			return xaBeWasmScfgRelease(alTail(vs), ind1, ready, parents)
		}
	}
}

// Scope-respecting Kahn topological sort emitting every natural loop contiguously: `(list ord lstart lend)`.
// local
func xaBeWasmScfgKahn(active any, ready any, indeg any, dsuccs any, loops any, parents any, cold any, pos any, emitted any, lstart any, lend any) any {
	if (active == nil) {
		return []any{reverse(emitted), lstart, lend}
	} else {
		sc := alHead(active)
		rq := alGet(ready, sc)
		if (rq == nil) {
			return xaBeWasmScfgKahn(
				alTail(active),
				ready,
				indeg,
				dsuccs,
				loops,
				parents,
				cold,
				pos,
				emitted,
				lstart,
				func() any { if (sc >= 0) { return alPut(lend, sc, alWrap((pos - 1))) }; return lend }(),
			)
		} else {
			u := xaBeWasmScfgPickBest(rq, cold, dsuccs, nil)
			rdy0 := alPut(ready, sc, xaBeWasmScfgDel(rq, u, nil))
			rel := xaBeWasmScfgRelease(alGet(dsuccs, u), indeg, rdy0, parents)
			isHdr := (!(alGet(loops, u) == nil))
			return xaBeWasmScfgKahn(
				func() any { if alTruthy(isHdr) { return alCons(u, active) }; return active }(),
				alTail(rel),
				alHead(rel),
				dsuccs,
				loops,
				parents,
				cold,
				alWrap((pos + 1)),
				alCons(u, emitted),
				func() any { if alTruthy(isHdr) { return alPut(lstart, u, pos) }; return lstart }(),
				lend,
			)
		}
	}
}

// Map RPO indices `0..nr-1` to whether the corresponding original block carries `(attrs cold)`.
// local
func xaBeWasmScfgColdMap(rpo any, ri any, blks any, m any) any {
	if (rpo == nil) {
		return m
	} else {
		b := xaAirVBlkAt(blks, alHead(rpo))
		return xaBeWasmScfgColdMap(
			alTail(rpo),
			alWrap((ri + 1)),
			blks,
			func() any { if alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(b), "cold")) { return alPut(m, ri, true) }; return m }(),
		)
	}
}

// Build reordered block list from Kahn RPO order `ord` and RPO-to-orig vector `rpo-vec`.
// local
func xaBeWasmScfgReorderBlks(ord any, rpoVec any, blks any, acc any) any {
	if (ord == nil) {
		return xaAirListToVec(reverse(acc))
	} else {
		return xaBeWasmScfgReorderBlks(
			alTail(ord),
			rpoVec,
			blks,
			alCons(xaAirVBlkAt(blks, alVecRef(rpoVec, alHead(ord))), acc),
		)
	}
}

// Translate `lstart`/`lend` from RPO header keys to new emitted positions `new-pos -> new-end`.
// local
func xaBeWasmScfgRemapLoops(hs any, lstart any, lend any, m any) any {
	if (hs == nil) {
		return m
	} else {
		h := alHead(hs)
		s := alGet(lstart, h)
		e := alGet(lend, h)
		return xaBeWasmScfgRemapLoops(
			alTail(hs),
			lstart,
			lend,
			func() any { if ((s == nil) || (e == nil)) { return m }; return alPut(m, s, e) }(),
		)
	}
}

// Certify every edge `u -> v` of `blks1` is either strictly forward (`v > u`) or a back-edge inside `[v, lend[v]]`.
// local
func xaBeWasmScfgCertVs(u any, vs any, lend any) any {
	if (vs == nil) {
		return true
	} else if (alHead(vs) > u) {
		return xaBeWasmScfgCertVs(u, alTail(vs), lend)
	} else if alTruthy(func() any {
		e := alGet(lend, alHead(vs))
		return ((!(e == nil)) && (u <= e))
	}()) {
		return xaBeWasmScfgCertVs(u, alTail(vs), lend)
	} else {
		return nil
	}
}

// Certify all blocks `i..nr-1` in `blks1` satisfy the structured edge invariant.
// local
func xaBeWasmScfgCertEdges(i any, nr any, succs1 any, lend any) any {
	if (i >= nr) {
		return true
	} else if alTruthy(xaBeWasmScfgCertVs(i, alGet(succs1, i), lend)) {
		return xaBeWasmScfgCertEdges(alWrap((i + 1)), nr, succs1, lend)
	} else {
		return nil
	}
}

// Certify loop intervals `lend` are pairwise disjoint or strictly nested (`h1 < h2` -> `e1 < h2` or `e2 <= e1`).
// local
func xaBeWasmScfgCertPair(h1 any, e1 any, hs any, lend any) any {
	if (hs == nil) {
		return true
	} else {
		h2 := alHead(hs)
		e2 := alGet(lend, h2)
		ok := func() any {
			if (h1 == h2) {
				return true
			} else if (h1 < h2) {
				return ((e1 < h2) || (e2 <= e1))
			} else {
				return ((e2 < h1) || (e1 <= e2))
			}
		}()
		if alTruthy(ok) {
			return xaBeWasmScfgCertPair(h1, e1, alTail(hs), lend)
		} else {
			return nil
		}
	}
}

// Certify all loop intervals in `hs` are properly nested.
// local
func xaBeWasmScfgCertLoops(hs any, allHs any, lend any) any {
	if (hs == nil) {
		return true
	} else if alTruthy(xaBeWasmScfgCertPair(alHead(hs), alGet(lend, alHead(hs)), allHs, lend)) {
		return xaBeWasmScfgCertLoops(alTail(hs), allHs, lend)
	} else {
		return nil
	}
}

// Mark forward targets `j >= min-j` in `blks1` needing a structured `(block` label, skipping inlined diamond joins.
// local
func xaBeWasmScfgMarkVs(vs any, minJ any, skipJ any, m any) any {
	if (vs == nil) {
		return m
	} else {
		v := alHead(vs)
		return xaBeWasmScfgMarkVs(
			alTail(vs),
			minJ,
			skipJ,
			func() any { if ((v >= minJ) && (!(alEqual(v, skipJ)))) { return alPut(m, v, true) }; return m }(),
		)
	}
}

// Collect all forward label targets across blocks `i..nr-1` of `blks1`.
// local
func xaBeWasmScfgNeedLbls(blks1 any, succs1 any, inlif any, i any, nr any, m any) any {
	if (i >= nr) {
		return m
	} else {
		tm := xaAirBlkTerm(xaAirVBlkAt(blks1, i))
		minJ := func() any { if ((!(tm == nil)) && alEqual(alStr(xaAirTermOp(tm)), "switch")) { return alWrap((i + 1)) }; return alWrap((i + 2)) }()
		il := alGet(inlif, i)
		skipJ := func() any { if (il == nil) { return nil }; return nth(1, il) }()
		return xaBeWasmScfgNeedLbls(
			blks1,
			succs1,
			inlif,
			alWrap((i + 1)),
			nr,
			xaBeWasmScfgMarkVs(alGet(succs1, i), minJ, skipJ, m),
		)
	}
}

// Build a set of block indices that are the closing end of any loop in `lend`.
// local
func xaBeWasmScfgEndSet(hs any, lend any, m any) any {
	if (hs == nil) {
		return m
	} else {
		return xaBeWasmScfgEndSet(alTail(hs), lend, alPut(m, alGet(lend, alHead(hs)), true))
	}
}

// True when `mid`'s terminator can be emitted cleanly inline inside `(if 64 ... end)` falling through to `join`.
// local
func xaBeWasmScfgInlifTmOkP(tm any, bidx1 any, mid any, join any) any {
	if (tm == nil) {
		return nil
	} else {
		op := alStr(xaAirTermOp(tm))
		args := xaAirTermArgs(tm)
		if (alEqual(op, "trap") || alEqual(op, "ret") || alEqual(op, "unreachable")) {
			return true
		} else if alEqual(op, "jump") {
			return (alGet(bidx1, xaAirVOpArg1(alHead(args))) == join)
		} else if alEqual(op, "br") {
			bt := nth(1, args)
			bf := nth(2, args)
			ti := alGet(bidx1, xaAirVOpArg1(bt))
			fi := alGet(bidx1, xaAirVOpArg1(bf))
			return (((ti == join) && (!(fi == join)) && (!(fi == mid)) && (xaAirVOpArg2(bf) == nil)) ||
				((fi == join) && (!(ti == join)) && (!(ti == mid)) && (xaAirVOpArg2(bt) == nil)))
		} else {
			return nil
		}
	}
}

// Detect 1-block acyclic `if` diamonds `(bi, mid=bi+1, join=bi+2)` eligible for inline `(if 64 ... end)` emission.
// local
func xaBeWasmScfgInlifScan(blks1 any, bidx1 any, preds1 any, lend any, ends any, i any, nr any, inlif any, skip any) any {
	if (alWrap((i + 2)) >= nr) {
		return alCons(inlif, skip)
	} else if (!(alGet(skip, i) == nil)) {
		return xaBeWasmScfgInlifScan(blks1, bidx1, preds1, lend, ends, alWrap((i + 1)), nr, inlif, skip)
	} else {
		bi := i
		mid := alWrap((i + 1))
		join := alWrap((i + 2))
		tm := xaAirBlkTerm(xaAirVBlkAt(blks1, bi))
		ok0 := alAnd(
			(!(tm == nil)),
			func() any {
				return alAnd(
					alEqual(alStr(xaAirTermOp(tm)), "br"),
					func() any {
						return alAnd(
							alEqual(alGet(preds1, mid), []any{bi}),
							func() any {
								return alAnd(
									(xaAirBlkParams(xaAirVBlkAt(blks1, mid)) == nil),
									func() any {
										return alAnd(
											(alGet(lend, mid) == nil),
											func() any {
												return alAnd(
													(alGet(lend, join) == nil),
													func() any {
														return alAnd(
															(alGet(ends, bi) == nil),
															func() any {
																return alAnd(
																	(alGet(ends, mid) == nil),
																	func() any {
																		return xaBeWasmScfgInlifTmOkP(xaAirBlkTerm(xaAirVBlkAt(blks1, mid)), bidx1, mid, join)
																	},
																)
															},
														)
													},
												)
											},
										)
									},
								)
							},
						)
					},
				)
			},
		)
		if (!alTruthy(ok0)) {
			return xaBeWasmScfgInlifScan(blks1, bidx1, preds1, lend, ends, alWrap((i + 1)), nr, inlif, skip)
		} else {
			args := xaAirTermArgs(tm)
			bt := nth(1, args)
			bf := nth(2, args)
			ti := alGet(bidx1, xaAirVOpArg1(bt))
			fi := alGet(bidx1, xaAirVOpArg1(bf))
			case1 := ((ti == join) && (fi == mid) && (xaAirVOpArg2(bf) == nil))
			case2 := ((fi == join) && (ti == mid) && (xaAirVOpArg2(bt) == nil))
			if (alTruthy(case1) || alTruthy(case2)) {
				ej := func() any { if alTruthy(case1) { return bt }; return bf }()
				invP := case1
				return xaBeWasmScfgInlifScan(
					blks1,
					bidx1,
					preds1,
					lend,
					ends,
					alWrap((i + 2)),
					nr,
					alPut(inlif, bi, []any{mid, join, ej, invP}),
					alPut(skip, mid, true),
				)
			} else {
				return xaBeWasmScfgInlifScan(blks1, bidx1, preds1, lend, ends, alWrap((i + 1)), nr, inlif, skip)
			}
		}
	}
}

// Build `(cons inlif inlif-skip)` map of inlineable 1-block acyclic `if` diamonds for `blks1`.
// local
func xaBeWasmScfgInlifPlan(blks1 any, bidx1 any, succs1 any, lend any, nr any) any {
	preds1 := xaBeWasmScfgPredsFromSuccs(0, nr, succs1, map[any]any{})
	ends := xaBeWasmScfgEndSet(mapKeys(lend), lend, map[any]any{})
	return xaBeWasmScfgInlifScan(blks1, bidx1, preds1, lend, ends, 0, nr, map[any]any{}, map[any]any{})
}

// Build predecessor map `preds[v]` from successor map `succs[i]` across `i..nr-1`.
// local
func xaBeWasmScfgPredsFromSuccs(i any, nr any, succs any, preds any) any {
	if (i >= nr) {
		return preds
	} else {
		return xaBeWasmScfgPredsFromSuccs(
			alWrap((i + 1)),
			nr,
			succs,
			xaBeWasmScfgAddPreds(i, alGet(succs, i), preds),
		)
	}
}

// Emit the terminator of an inlined `mid` block inside `(if 64 ... end)` at nesting offset `d = 1`, falling out to `join`.
// local
func xaBeWasmScfgEmitMidTerm(tm any, mid any, join any, fx_2 any, mc any, acc any) any {
	op := alStr(xaAirTermOp(tm))
	args := xaAirTermArgs(tm)
	if alEqual(op, "jump") {
		return xaBeWasmEdgeCopy(alHead(args), join, fx_2, mc, acc)
	} else if alEqual(op, "br") {
		c0 := nth(0, args)
		bt := nth(1, args)
		bf := nth(2, args)
		ti := xaBeWasmEdgeIdx(bt, fx_2)
		other := func() any { if (ti == join) { return bf }; return bt }()
		jedge := func() any { if (ti == join) { return bt }; return bf }()
		r0 := xaBeWasmPushBrCond(c0, (ti == join), fx_2, mc, acc)
		a1 := xaBeWasmBrif(other, mid, 1, fx_2, alHead(r0))
		return xaBeWasmEdgeCopy(jedge, join, fx_2, alTail(r0), a1)
	} else {
		return xaBeWasmLowerTerm(tm, mid, fx_2, mc, acc)
	}
}

// Emit block `bi` together with its inlined single-pred `mid = bi + 1` diamond inside `(if 64 ... end)`.
// local
func xaBeWasmScfgEmitInlif(blks any, bi any, il any, fx_2 any, mc any, acc any) any {
	mid := nth(0, il)
	join := nth(1, il)
	ej := nth(2, il)
	invP := nth(3, il)
	b0 := xaAirVBlkAt(blks, bi)
	i0 := xaAirBlkInsts(b0)
	r0 := xaBeWasmEmitInsts(i0, 0, xaAirVNinsts(i0), bi, fx_2, mc, acc)
	r1 := xaBeWasmEdgeCopy(ej, join, fx_2, alTail(r0), alHead(r0))
	c0 := nth(0, xaAirTermArgs(xaAirBlkTerm(b0)))
	r2 := xaBeWasmPushBrCond(c0, invP, fx_2, alTail(r1), alHead(r1))
	bm := xaAirVBlkAt(blks, mid)
	im := xaAirBlkInsts(bm)
	r3 := xaBeWasmEmitInsts(
		im,
		0,
		xaAirVNinsts(im),
		mid,
		alPut(fx_2, "cur-bi", mid),
		alTail(r2),
		xaObjWasmIf(64, alHead(r2)),
	)
	r4 := xaBeWasmScfgEmitMidTerm(
		xaAirBlkTerm(bm),
		mid,
		join,
		alPut(fx_2, "cur-bi", mid),
		alTail(r3),
		alHead(r3),
	)
	return alCons(xaObjWasmEnd(alHead(r4)), alTail(r4))
}

// Find largest loop header `h < t` with `t <= lend[h]`, or `-1` if `t` belongs to root scope.
// local
func xaBeWasmScfgOwner(t0 any, hs any, lend any, best any) any {
	if (hs == nil) {
		return best
	} else {
		h := alHead(hs)
		e := alGet(lend, h)
		return xaBeWasmScfgOwner(
			t0,
			alTail(hs),
			lend,
			func() any { if ((h < t0) && (t0 <= e) && (h > best)) { return h }; return best }(),
		)
	}
}

// Insert integer `x` into descending-sorted list `xs`.
// local
func xaBeWasmScfgInsDesc(x any, xs any, acc any) any {
	if (xs == nil) {
		return xaBeWasmScfgPushRev(acc, []any{x})
	} else if (x > alHead(xs)) {
		return xaBeWasmScfgPushRev(acc, alCons(x, xs))
	} else {
		return xaBeWasmScfgInsDesc(x, alTail(xs), alCons(alHead(xs), acc))
	}
}

// Group forward target blocks `ts` into `scope-targets[owner]`, sorted descending (largest opened outermost).
// local
func xaBeWasmScfgScopeTgts(ts any, hs any, lend any, m any) any {
	if (ts == nil) {
		return m
	} else {
		t0 := alHead(ts)
		ow := xaBeWasmScfgOwner(t0, hs, lend, -1)
		cur := func() any {
			c := alGet(m, ow)
			if (c == nil) {
				return nil
			} else {
				return c
			}
		}()
		return xaBeWasmScfgScopeTgts(alTail(ts), hs, lend, alPut(m, ow, xaBeWasmScfgInsDesc(t0, cur, nil)))
	}
}

// Mark all non-cold blocks inside any loop `[h, lend[h]]` into `m`.
// local
func xaBeWasmScfgInLoopRange(i any, e any, blks1 any, m any) any {
	if (i > e) {
		return m
	} else {
		b := xaAirVBlkAt(blks1, i)
		return xaBeWasmScfgInLoopRange(
			alWrap((i + 1)),
			e,
			blks1,
			func() any { if alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(b), "cold")) { return m }; return alPut(m, i, true) }(),
		)
	}
}

// Build set of non-cold loop blocks across all loop headers `hs`.
// local
func xaBeWasmScfgInLoops(hs any, lend any, blks1 any, m any) any {
	if (hs == nil) {
		return m
	} else {
		return xaBeWasmScfgInLoops(
			alTail(hs),
			lend,
			blks1,
			xaBeWasmScfgInLoopRange(alHead(hs), alGet(lend, alHead(hs)), blks1, m),
		)
	}
}

// Plan reducible structured CFG for `blks`: returns `(list blks1 lend need-lbl scope-tgts in-loop-blks)` or `nil`.
func xaBeWasmScfgPlan(blks any, nb any, hasHnd any) any {
	if (alTruthy(hasHnd) || (nb <= 0)) {
		return nil
	} else {
		bidx0 := xaBeWasmBidxLoop(blks, 0, nb, map[any]any{})
		succs0 := xaBeWasmScfgSuccs(blks, 0, nb, bidx0, map[any]any{})
		dr := xaBeWasmScfgDfs(
			[]any{alCons(alSym("enter"), 0)},
			succs0,
			map[any]any{},
			map[any]any{},
			nil,
			nil,
		)
		rpo := nth(0, dr)
		nr := xaListLen(rpo)
		rpos := xaBeWasmScfgRpoPos(rpo, 0, map[any]any{})
		rg := xaBeWasmScfgRgraph(rpo, 0, rpos, succs0, map[any]any{}, map[any]any{})
		idom := xaBeWasmScfgIdomFix(nr, alTail(rg), alPut(map[any]any{}, 0, 0))
		if (!(alTruthy(xaBeWasmScfgRedP(nth(2, dr), rpos, idom)))) {
			return nil
		} else {
			sp := xaBeWasmScfgSplitEdges(0, nr, alHead(rg), idom, map[any]any{}, map[any]any{}, nil)
			loops := xaBeWasmScfgBuildLoops(nth(2, sp), alTail(rg), map[any]any{})
			hs := mapKeys(loops)
			parents := xaBeWasmScfgParents(0, nr, hs, loops, map[any]any{})
			cold := xaBeWasmScfgColdMap(rpo, 0, blks, map[any]any{})
			kr := xaBeWasmScfgKahn(
				[]any{-1},
				alPut(map[any]any{}, -1, []any{0}),
				nth(1, sp),
				nth(0, sp),
				loops,
				parents,
				cold,
				0,
				nil,
				map[any]any{},
				map[any]any{},
			)
			ord := nth(0, kr)
			if (!((xaListLen(ord) == nr) && pairp(ord) && (alHead(ord) == 0))) {
				return nil
			} else {
				blks1 := xaBeWasmScfgReorderBlks(ord, xaAirListToVec(rpo), blks, nil)
				lend := xaBeWasmScfgRemapLoops(hs, nth(1, kr), nth(2, kr), map[any]any{})
				bidx1 := xaBeWasmBidxLoop(blks1, 0, nr, map[any]any{})
				succs1 := xaBeWasmScfgSuccs(blks1, 0, nr, bidx1, map[any]any{})
				lhs := mapKeys(lend)
				if (alTruthy(xaBeWasmScfgCertEdges(0, nr, succs1, lend)) &&
					alTruthy(xaBeWasmScfgCertLoops(lhs, lhs, lend))) {
					ilp := xaBeWasmScfgInlifPlan(blks1, bidx1, succs1, lend, nr)
					nlbl := xaBeWasmScfgNeedLbls(blks1, succs1, alHead(ilp), 0, nr, map[any]any{})
					stgts := xaBeWasmScfgScopeTgts(mapKeys(nlbl), lhs, lend, map[any]any{})
					ilb := xaBeWasmScfgInLoops(lhs, lend, blks1, map[any]any{})
					return []any{blks1, lend, nlbl, stgts, ilb, alHead(ilp), alTail(ilp)}
				} else {
					return nil
				}
			}
		}
	}
}

// Look up Wasm branch depth of `(cons kind target)` on label stack `lstack`, adding nesting offset `d`.
func xaBeWasmScfgDepth(kind any, target any, d any, lstack any) any {
	if (lstack == nil) {
		panic(alCat("xa-be-wasm: missing structured label ", alStr(target)))
	} else if (alEq(alHead(alHead(lstack)), kind) && (alTail(alHead(lstack)) == target)) {
		return d
	} else {
		return xaBeWasmScfgDepth(kind, target, alWrap((d + 1)), alTail(lstack))
	}
}

// Open `(block 64)` for each target in `ts` (already descending), pushing `(cons 'blk t)` onto `lstack`.
// local
func xaBeWasmScfgOpenBlks(ts any, lstack any, acc any) any {
	if (ts == nil) {
		return alCons(lstack, acc)
	} else {
		return xaBeWasmScfgOpenBlks(
			alTail(ts),
			alCons(alCons(alSym("blk"), alHead(ts)), lstack),
			xaObjWasmBlock(64, acc),
		)
	}
}

// Close any loops on top of `lstack` whose `lend` equals `bi`.
// local
func xaBeWasmScfgCloseLoops(bi any, lend any, lstack any, acc any) any {
	if (pairp(lstack) &&
		alEq(alHead(alHead(lstack)), alSym("loop")) &&
		(alGet(lend, alTail(alHead(lstack))) == bi)) {
		return xaBeWasmScfgCloseLoops(bi, lend, alTail(lstack), xaObjWasmEnd(acc))
	} else {
		return alCons(lstack, acc)
	}
}

// Emit blocks `bi..nb-1` of a certified structured CFG, maintaining exact Wasm label stack `lstack`.
// local
func xaBeWasmScfgEmitBlks(blks any, bi any, nb any, lend any, nlbl any, stgts any, inlif any, iskip any, lstack any, fx_2 any, mc any, acc any) any {
	if (bi >= nb) {
		if (lstack == nil) {
			return alCons(acc, mc)
		} else {
			panic("xa-be-wasm: unclosed structured CFG labels at end of function")
		}
	} else if (!(alGet(iskip, bi) == nil)) {
		return xaBeWasmScfgEmitBlks(
			blks,
			alWrap((bi + 1)),
			nb,
			lend,
			nlbl,
			stgts,
			inlif,
			iskip,
			lstack,
			fx_2,
			mc,
			acc,
		)
	} else {
		closeB := (pairp(lstack) && alEq(alHead(alHead(lstack)), alSym("blk")) && (alTail(alHead(lstack)) == bi))
		_chk := func() any { if ((!(alGet(nlbl, bi) == nil)) && (!alTruthy(closeB))) { return func() any { panic("xa-be-wasm: misaligned structured block label") }() }; return true }()
		ls1 := func() any { if alTruthy(closeB) { return alTail(lstack) }; return lstack }()
		a1 := func() any { if alTruthy(closeB) { return xaObjWasmEnd(acc) }; return acc }()
		isLp := (!(alGet(lend, bi) == nil))
		ls2 := func() any { if alTruthy(isLp) { return alCons(alCons(alSym("loop"), bi), ls1) }; return ls1 }()
		a2 := func() any { if alTruthy(isLp) { return xaObjWasmLoop(64, a1) }; return a1 }()
		opn := func() any { if alTruthy(isLp) { return xaBeWasmScfgOpenBlks(alGet(stgts, bi), ls2, a2) }; return alCons(ls2, a2) }()
		fx1 := alPut(alPut(fx_2, "lstack", alHead(opn)), "cur-bi", bi)
		il := alGet(inlif, bi)
		r := func() any { if (il == nil) { return xaBeWasmEmitBlk(xaAirVBlkAt(blks, bi), bi, fx1, mc, alTail(opn)) }; return xaBeWasmScfgEmitInlif(blks, bi, il, fx1, mc, alTail(opn)) }()
		cl := xaBeWasmScfgCloseLoops(bi, lend, alHead(opn), alHead(r))
		return xaBeWasmScfgEmitBlks(
			blks,
			alWrap((bi + 1)),
			nb,
			lend,
			nlbl,
			stgts,
			inlif,
			iskip,
			alHead(cl),
			fx_2,
			alTail(r),
			alTail(cl),
		)
	}
}

// Emit a function body using its certified reducible structured CFG plan (zero `$tpc`, zero `br_table`).
func xaBeWasmScfgEmitBody(fn any, fx_2 any, mc any) any {
	scfg := alGet(fx_2, "scfg")
	blks := nth(0, scfg)
	lend := nth(1, scfg)
	nlbl := nth(2, scfg)
	stgts := nth(3, scfg)
	inlif := nth(5, scfg)
	iskip := nth(6, scfg)
	a0 := xaBeWasmInitSlotParams(
		fn,
		fx_2,
		xaBeWasmPro(fx_2, mc, xaBeWasmAllocPro(xaAirFnName(fn), mc, nil)),
	)
	a0b := func() any { if alTruthy(alGet(fx_2, "use-tlim8")) { return xaObjWasmLocalSet(alGet(fx_2, "tlim8"), xaObjWasmGlobalGet(xaBeWasmGLim(8), a0)) }; return a0 }()
	opn := xaBeWasmScfgOpenBlks(alGet(stgts, -1), nil, a0b)
	r := xaBeWasmScfgEmitBlks(
		blks,
		0,
		alGet(fx_2, "nb"),
		lend,
		nlbl,
		stgts,
		inlif,
		iskip,
		alHead(opn),
		fx_2,
		mc,
		alTail(opn),
	)
	return alCons(xaObjWasmUnreachable(alHead(r)), alTail(r))
}

// AIR fixture testing 2-deep nested natural loops, phi-swap diamonds, and 2-entry irreducible CFG fallback.
// local
func xaBeWasmScfgFixture() any {
	return []any{
		alSym("air-module"),
		alSym("wasmscfg"),
		[]any{
			alSym("func"),
			alSym("nested2"),
			[]any{[]any{alSym("n"), alSym("i64")}, []any{alSym("m"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), []any{alSym("effects"), alSym("div")}, []any{alSym("caps")}},
			[]any{
				alSym("block"),
				alSym("entry"),
				[]any{[]any{alSym("n"), alSym("i64")}, []any{alSym("m"), alSym("i64")}},
				[]any{alSym("jump"), []any{alSym("outer"), []any{alSym("i"), 0}, []any{alSym("i"), 0}}},
			},
			[]any{
				alSym("block"),
				alSym("outer"),
				[]any{[]any{alSym("i"), alSym("i64")}, []any{alSym("acc"), alSym("i64")}},
				[]any{alSym("="), []any{alSym("co"), alSym("b1")}, []any{alSym("l.lt"), alSym("i"), alSym("n")}},
				[]any{
					alSym("br"),
					alSym("co"),
					[]any{alSym("inner"), []any{alSym("i"), 0}, alSym("acc")},
					[]any{alSym("done"), alSym("acc")},
				},
			},
			[]any{
				alSym("block"),
				alSym("inner"),
				[]any{[]any{alSym("j"), alSym("i64")}, []any{alSym("s"), alSym("i64")}},
				[]any{alSym("="), []any{alSym("ci"), alSym("b1")}, []any{alSym("l.lt"), alSym("j"), alSym("m")}},
				[]any{alSym("br"), alSym("ci"), alSym("step"), alSym("next")},
			},
			[]any{
				alSym("block"),
				alSym("step"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("p"), alSym("i64")},
					[]any{alSym("l.mul"), alSym("i"), alSym("j")},
				},
				[]any{
					alSym("="),
					[]any{alSym("s1"), alSym("i64")},
					[]any{alSym("l.add"), alSym("s"), alSym("p")},
				},
				[]any{
					alSym("="),
					[]any{alSym("j1"), alSym("i64")},
					[]any{alSym("l.add"), alSym("j"), []any{alSym("i"), 1}},
				},
				[]any{alSym("jump"), []any{alSym("inner"), alSym("j1"), alSym("s1")}},
			},
			[]any{
				alSym("block"),
				alSym("next"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("i1"), alSym("i64")},
					[]any{alSym("l.add"), alSym("i"), []any{alSym("i"), 1}},
				},
				[]any{alSym("jump"), []any{alSym("outer"), alSym("i1"), alSym("s")}},
			},
			[]any{
				alSym("block"),
				alSym("done"),
				[]any{[]any{alSym("r"), alSym("i64")}},
				[]any{alSym("ret"), alSym("r")},
			},
		},
		[]any{
			alSym("func"),
			alSym("irred"),
			[]any{[]any{alSym("c"), alSym("b1")}, []any{alSym("n"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), []any{alSym("effects"), alSym("div")}, []any{alSym("caps")}},
			[]any{
				alSym("block"),
				alSym("entry"),
				[]any{[]any{alSym("c"), alSym("b1")}, []any{alSym("n"), alSym("i64")}},
				[]any{
					alSym("br"),
					alSym("c"),
					[]any{alSym("ba"), alSym("n"), []any{alSym("i"), 1}},
					[]any{alSym("bb"), alSym("n"), []any{alSym("i"), 2}},
				},
			},
			[]any{
				alSym("block"),
				alSym("ba"),
				[]any{[]any{alSym("ka"), alSym("i64")}, []any{alSym("sa"), alSym("i64")}},
				[]any{
					alSym("="),
					[]any{alSym("da"), alSym("b1")},
					[]any{alSym("l.le"), alSym("ka"), []any{alSym("i"), 0}},
				},
				[]any{
					alSym("="),
					[]any{alSym("ka1"), alSym("i64")},
					[]any{alSym("l.sub"), alSym("ka"), []any{alSym("i"), 1}},
				},
				[]any{
					alSym("="),
					[]any{alSym("sa1"), alSym("i64")},
					[]any{alSym("l.add"), alSym("sa"), []any{alSym("i"), 10}},
				},
				[]any{
					alSym("br"),
					alSym("da"),
					[]any{alSym("exit"), alSym("sa")},
					[]any{alSym("bb"), alSym("ka1"), alSym("sa1")},
				},
			},
			[]any{
				alSym("block"),
				alSym("bb"),
				[]any{[]any{alSym("kb"), alSym("i64")}, []any{alSym("sb"), alSym("i64")}},
				[]any{
					alSym("="),
					[]any{alSym("db"), alSym("b1")},
					[]any{alSym("l.le"), alSym("kb"), []any{alSym("i"), 0}},
				},
				[]any{
					alSym("="),
					[]any{alSym("kb1"), alSym("i64")},
					[]any{alSym("l.sub"), alSym("kb"), []any{alSym("i"), 1}},
				},
				[]any{
					alSym("="),
					[]any{alSym("sb1"), alSym("i64")},
					[]any{alSym("l.add"), alSym("sb"), []any{alSym("i"), 3}},
				},
				[]any{
					alSym("br"),
					alSym("db"),
					[]any{alSym("exit"), alSym("sb")},
					[]any{alSym("ba"), alSym("kb1"), alSym("sb1")},
				},
			},
			[]any{
				alSym("block"),
				alSym("exit"),
				[]any{[]any{alSym("r"), alSym("i64")}},
				[]any{alSym("ret"), alSym("r")},
			},
		},
		[]any{
			alSym("func"),
			alSym("phi_swap"),
			[]any{
				[]any{alSym("n"), alSym("i64")},
				[]any{alSym("a"), alSym("i64")},
				[]any{alSym("b"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), []any{alSym("effects"), alSym("div")}, []any{alSym("caps")}},
			[]any{
				alSym("block"),
				alSym("entry"),
				[]any{
					[]any{alSym("n"), alSym("i64")},
					[]any{alSym("a"), alSym("i64")},
					[]any{alSym("b"), alSym("i64")},
				},
				[]any{alSym("jump"), []any{alSym("hdr"), alSym("n"), alSym("a"), alSym("b")}},
			},
			[]any{
				alSym("block"),
				alSym("hdr"),
				[]any{
					[]any{alSym("k"), alSym("i64")},
					[]any{alSym("x"), alSym("i64")},
					[]any{alSym("y"), alSym("i64")},
				},
				[]any{
					alSym("="),
					[]any{alSym("z"), alSym("b1")},
					[]any{alSym("l.le"), alSym("k"), []any{alSym("i"), 0}},
				},
				[]any{alSym("br"), alSym("z"), alSym("done"), alSym("step")},
			},
			[]any{
				alSym("block"),
				alSym("step"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("k1"), alSym("i64")},
					[]any{alSym("l.sub"), alSym("k"), []any{alSym("i"), 1}},
				},
				[]any{
					alSym("="),
					[]any{alSym("ny"), alSym("i64")},
					[]any{alSym("l.add"), alSym("x"), alSym("y")},
				},
				[]any{alSym("jump"), []any{alSym("hdr"), alSym("k1"), alSym("y"), alSym("ny")}},
			},
			[]any{alSym("block"), alSym("done"), nil, []any{alSym("ret"), alSym("x")}},
		},
	}
}

// Lower one fixture function from `xa-be-wasm-scfg-fixture`, verifying expected structured-vs-fallback dispatch mode.
// local
func xaBeWasmScfgFixtureFn(fn any, typeI any, expectScfg any) any {
	mc := alPut(map[any]any{}, "nogc", map[any]any{})
	fx_2 := xaBeWasmMkFx(fn, nil, nil, nil, mc)
	hasScfg := (!(alGet(fx_2, "scfg") == nil))
	hasDisp := (!(alGet(fx_2, "dispatch-depths") == nil))
	_ = func() any { if (alEq(hasScfg, expectScfg) && alEq(hasDisp, (!alTruthy(expectScfg)))) { return true }; return func() any { panic(alCat("scfg fixture mode mismatch for ", alStr(xaAirFnName(fn)))) }() }()
	r := xaBeWasmEmitBody(fn, fx_2, mc)
	pv := xaBeWasmParamVts(xaAirFnParams(fn), nil)
	pp := xaObjWasmPpBody(
		reverse(alHead(r)),
		xaListLen(pv),
		reverse(alGet(fx_2, "ltypes")),
		[]any{126},
		0,
	)
	return []any{typeI, nth(2, pp), xaObjWasmPpFix(nth(0, pp), map[any]any{}, nth(3, pp), nil)}
}

// Emit the structured-CFG + irreducible-fallback selftest Wasm module to the path passed after `--`.
// !caps: (!io !fs)
func xaBeWasmScfgSelftestCli() any {
	av := xaObjCliAfterDd(sysArgv())
	parsed := xaAirParseMod(xaBeWasmScfgFixture())
	m := func() any { if alTruthy(xaAirErrP(parsed)) { return func() any { panic(alTail(parsed)) }() }; return alTail(parsed) }()
	chk := xaAirVerifyModOpts(m, true)
	fs := func() any { if alTruthy(alHead(chk)) { return xaAirModFuncs(m) }; return func() any { panic(xaAirDrvJoinErrs(nth(1, chk), "")) }() }()
	bytes := xaObjWasmEmit(
		[]any{
			alCons(alSym("types"), []any{
				[]any{[]any{126, 126}, []any{126}},
				[]any{[]any{127, 126}, []any{126}},
				[]any{[]any{126, 126, 126}, []any{126}},
			}),
			alCons(alSym("funcs"), []any{
				xaBeWasmScfgFixtureFn(nth(0, fs), 0, true),
				xaBeWasmScfgFixtureFn(nth(1, fs), 1, nil),
				xaBeWasmScfgFixtureFn(nth(2, fs), 2, true),
			}),
			alCons(alSym("memory"), []any{1, 1}),
			alCons(alSym("globals"), xaBeWasmGlobals(61440, 0, 0, map[any]any{})),
			alCons(alSym("exports"), []any{
				[]any{"nested2", 0, 0},
				[]any{"irred", 0, 1},
				[]any{"phi_swap", 0, 2},
				[]any{"memory", 2, 0},
			}),
		},
	)
	xaObjWriteFile(alHead(av), bytes)
	return 0
}

// True when instruction `ins` may grow linear memory (requiring `$tlim8` refresh when hoisted).
func xaBeWasmMayGrowP(ins any, ng any) any {
	op := alStr(xaAirInstOp(ins))
	if alTruthy(xaBeWasmSafepointP(ins, ng)) {
		return true
	} else if (alEqual(op, "call.ext.raw") ||
		alEqual(op, "l.sys") ||
		alEqual(op, "l.store.wb") ||
		alEqual(op, "call") ||
		alEqual(op, "call.u") ||
		alEqual(op, "call.clo")) {
		return true
	} else if alEqual(op, "call.rt") {
		nm := xaAirVCalleeName(xaAirInstArgs(ins))
		return (!(alEqual(nm, "rt_w1d_vec_writable") || alEqual(nm, "rt_w1d_in_nursery")))
	} else {
		return nil
	}
}

// Key string for an indexed `l.loadx`/`l.storex` access `(base, idx, scale)` in `mchk` maps (NUL-separated).
// local
func xaBeWasmMchkXkey(bnm any, inm any, sc any) any {
	return alCat(alStr(bnm), alCat(bytesByte(0), alCat(alStr(inm), alCat(bytesByte(0), alStr(sc)))))
}

// Extract `(list key const-off width is-load)` for a fixed-offset or indexed `l.load*`/`l.store*`, or `nil`.
// local
func xaBeWasmMchkAccess(ins any, valtbl any) any {
	op := alStr(xaAirInstOp(ins))
	if (alEqual(op, "l.load") ||
		alEqual(op, "l.load.imm") ||
		alEqual(op, "l.load.acq") ||
		alEqual(op, "l.load.sc")) {
		args := xaAirInstArgs(ins)
		ty := xaBeWasmImmType(args)
		rest := func() any { if (ty == nil) { return args }; return alTail(args) }()
		bop := nth(0, rest)
		off := func() any { if pairp(alTail(rest)) { return nth(1, rest) }; return []any{alSym("imm-i"), 0} }()
		d := alHead(xaAirInstDsts(ins))
		mty := func() any { if (ty == nil) { return xaBeWasmTyname(xaAirVDstType(d)) }; return ty }()
		if (alEq(xaAirVOpTag(bop), alSym("var")) &&
			alEq(xaAirVOpTag(off), alSym("imm-i")) &&
			(xaAirVOpArg1(off) >= -2147483648) &&
			(xaAirVOpArg1(off) <= 2147483647)) {
			return []any{alStr(xaAirVOpArg1(bop)), xaAirVOpArg1(off), xaBeWasmMemWidth(mty), true}
		} else {
			return nil
		}
	} else if (alEqual(op, "l.store") || alEqual(op, "l.store.rel") || alEqual(op, "l.store.sc")) {
		args := xaAirInstArgs(ins)
		ty := xaBeWasmImmType(args)
		rest := func() any { if (ty == nil) { return args }; return alTail(args) }()
		bop := nth(0, rest)
		off := nth(1, rest)
		vop := nth(2, rest)
		mty := func() any { if (ty == nil) { return xaBeWasmTyname(xaAirVOpType(vop, valtbl)) }; return ty }()
		if (alEq(xaAirVOpTag(bop), alSym("var")) &&
			alEq(xaAirVOpTag(off), alSym("imm-i")) &&
			(xaAirVOpArg1(off) >= -2147483648) &&
			(xaAirVOpArg1(off) <= 2147483647)) {
			return []any{alStr(xaAirVOpArg1(bop)), xaAirVOpArg1(off), xaBeWasmMemWidth(mty), nil}
		} else {
			return nil
		}
	} else if alEqual(op, "l.loadx") {
		args := xaAirInstArgs(ins)
		ty := xaBeWasmImmType(args)
		rest := func() any { if (ty == nil) { return args }; return alTail(args) }()
		bop := nth(0, rest)
		iop := nth(1, rest)
		sop := nth(2, rest)
		off := func() any { if (xaListLen(rest) >= 4) { return nth(3, rest) }; return []any{alSym("imm-i"), 0} }()
		d := alHead(xaAirInstDsts(ins))
		mty := func() any { if (ty == nil) { return xaBeWasmTyname(xaAirVDstType(d)) }; return ty }()
		if (alEq(xaAirVOpTag(bop), alSym("var")) &&
			alEq(xaAirVOpTag(iop), alSym("var")) &&
			alEq(xaAirVOpTag(sop), alSym("imm-i")) &&
			alEq(xaAirVOpTag(off), alSym("imm-i")) &&
			(xaAirVOpArg1(off) >= -2147483648) &&
			(xaAirVOpArg1(off) <= 2147483647)) {
			return []any{
				xaBeWasmMchkXkey(xaAirVOpArg1(bop), xaAirVOpArg1(iop), xaAirVOpArg1(sop)),
				xaAirVOpArg1(off),
				xaBeWasmMemWidth(mty),
				nil,
			}
		} else {
			return nil
		}
	} else if alEqual(op, "l.storex") {
		args := xaAirInstArgs(ins)
		ty := xaBeWasmImmType(args)
		rest := func() any { if (ty == nil) { return args }; return alTail(args) }()
		n := xaListLen(rest)
		bop := nth(0, rest)
		iop := nth(1, rest)
		sop := nth(2, rest)
		off := func() any { if (n >= 5) { return nth(3, rest) }; return []any{alSym("imm-i"), 0} }()
		vop := nth(alWrap((n - 1)), rest)
		mty := func() any { if (ty == nil) { return xaBeWasmTyname(xaAirVOpType(vop, valtbl)) }; return ty }()
		if (alEq(xaAirVOpTag(bop), alSym("var")) &&
			alEq(xaAirVOpTag(iop), alSym("var")) &&
			alEq(xaAirVOpTag(sop), alSym("imm-i")) &&
			alEq(xaAirVOpTag(off), alSym("imm-i")) &&
			(xaAirVOpArg1(off) >= -2147483648) &&
			(xaAirVOpArg1(off) <= 2147483647)) {
			return []any{
				xaBeWasmMchkXkey(xaAirVOpArg1(bop), xaAirVOpArg1(iop), xaAirVOpArg1(sop)),
				xaAirVOpArg1(off),
				xaBeWasmMemWidth(mty),
				nil,
			}
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// True when offset map `om` (`off -> width`) covers `[k, k + w)`.
// local
func xaBeWasmMchkCoveredP(ks any, om any, k any, w any) any {
	if (ks == nil) {
		return nil
	} else {
		k0 := alHead(ks)
		w0 := alGet(om, k0)
		if ((k0 <= k) && ((k + w) <= (k0 + w0))) {
			return true
		} else {
			return xaBeWasmMchkCoveredP(alTail(ks), om, k, w)
		}
	}
}

// Record proven checked span `[k, k + w)` for base `bnm` in check map `cm`.
// local
func xaBeWasmMchkAdd(cm any, bnm any, k any, w any) any {
	om := func() any {
		v := alGet(cm, bnm)
		if (v == nil) {
			return map[any]any{}
		} else {
			return v
		}
	}()
	old := alGet(om, k)
	return alPut(cm, bnm, alPut(om, k, func() any { if ((old == nil) || (w > old)) { return w }; return old }()))
}

// Intersect two offset maps `om1` and `om2` (`off -> min(w1, w2)`).
// local
func xaBeWasmMchkInterOm(ks any, om1 any, om2 any, acc any) any {
	if (ks == nil) {
		return acc
	} else {
		k := alHead(ks)
		w1 := alGet(om1, k)
		w2 := alGet(om2, k)
		return xaBeWasmMchkInterOm(
			alTail(ks),
			om1,
			om2,
			func() any { if (w2 == nil) { return acc }; return alPut(acc, k, func() any { if (w1 < w2) { return w1 }; return w2 }()) }(),
		)
	}
}

// Intersect two base-check maps `cm1` and `cm2`.
// local
func xaBeWasmMchkInter(ks any, cm1 any, cm2 any, acc any) any {
	if (ks == nil) {
		return acc
	} else {
		b := alHead(ks)
		om2 := alGet(cm2, b)
		if (om2 == nil) {
			return xaBeWasmMchkInter(alTail(ks), cm1, cm2, acc)
		} else {
			om := xaBeWasmMchkInterOm(mapKeys(alGet(cm1, b)), alGet(cm1, b), om2, map[any]any{})
			return xaBeWasmMchkInter(
				alTail(ks),
				cm1,
				cm2,
				func() any { if (alLen(om) > 0) { return alPut(acc, b, om) }; return acc }(),
			)
		}
	}
}

// Meet proven check maps across all strictly-preceding predecessors `ps` of block `bi`.
// local
func xaBeWasmMchkMeet(ps any, bi any, outs any, found any, cur any) any {
	if (ps == nil) {
		if alTruthy(found) {
			return cur
		} else {
			return map[any]any{}
		}
	} else {
		p := alHead(ps)
		if (p >= bi) {
			return map[any]any{}
		} else {
			om := alGet(outs, p)
			if (om == nil) {
				return map[any]any{}
			} else {
				return xaBeWasmMchkMeet(
					alTail(ps),
					bi,
					outs,
					true,
					func() any { if (!alTruthy(found)) { return om }; return xaBeWasmMchkInter(mapKeys(cur), cur, om, map[any]any{}) }(),
				)
			}
		}
	}
}

// True when `ins` is a pure, non-trapping, non-memory instruction safe to cross when coalescing loads on one base.
// local
func xaBeWasmMchkPureP(ins any) any {
	op := alStr(xaAirInstOp(ins))
	return xaBeWasmStrCase(
		op,
		"h.const"(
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
			"l.cpu.has",
		)(true),
		else_(nil),
	)
}

// Look ahead across consecutive pure ops and loads on the same base `bnm` to compute coalescable `[lo, hi)`.
// local
func xaBeWasmMchkSpanAhead(insts any, j any, n any, bnm any, lo any, hi any, cnt any, valtbl any) any {
	if (j >= n) {
		if ((cnt >= 2) && ((hi - lo) <= 4096)) {
			return alCons(lo, (hi - lo))
		} else {
			return nil
		}
	} else {
		ins := xaAirVInstAt(insts, j)
		acc := xaBeWasmMchkAccess(ins, valtbl)
		if ((!(acc == nil)) && alTruthy(nth(3, acc)) && alEqual(nth(0, acc), bnm)) {
			k := nth(1, acc)
			e := (k + nth(2, acc))
			nlo := func() any { if (k < lo) { return k }; return lo }()
			nhi := func() any { if (e > hi) { return e }; return hi }()
			if ((nhi - nlo) <= 4096) {
				return xaBeWasmMchkSpanAhead(insts, alWrap((j + 1)), n, bnm, nlo, nhi, alWrap((cnt + 1)), valtbl)
			} else if (cnt >= 2) {
				return alCons(lo, (hi - lo))
			} else {
				return nil
			}
		} else if alTruthy(xaBeWasmMchkPureP(ins)) {
			return xaBeWasmMchkSpanAhead(insts, alWrap((j + 1)), n, bnm, lo, hi, cnt, valtbl)
		} else {
			if ((cnt >= 2) && ((hi - lo) <= 4096)) {
				return alCons(lo, (hi - lo))
			} else {
				return nil
			}
		}
	}
}

// Scan instructions `ii..n-1` of block `bi` recording redundant checks (`skip`) and coalesced spans (`spans`).
// local
func xaBeWasmMchkInsts(insts any, ii any, n any, bi any, cur any, skip any, spans any, ng any, valtbl any) any {
	if (ii >= n) {
		return []any{cur, skip, spans}
	} else {
		ins := xaAirVInstAt(insts, ii)
		if alTruthy(xaBeWasmSafepointP(ins, ng)) {
			return xaBeWasmMchkInsts(insts, alWrap((ii + 1)), n, bi, map[any]any{}, skip, spans, ng, valtbl)
		} else {
			acc := xaBeWasmMchkAccess(ins, valtbl)
			if (acc == nil) {
				return xaBeWasmMchkInsts(insts, alWrap((ii + 1)), n, bi, cur, skip, spans, ng, valtbl)
			} else {
				bnm := nth(0, acc)
				k := nth(1, acc)
				w := nth(2, acc)
				isLd := nth(3, acc)
				om := alGet(cur, bnm)
				key := alWrap((alWrap((bi * 4294967296)) + ii))
				if ((!(om == nil)) && alTruthy(xaBeWasmMchkCoveredP(mapKeys(om), om, k, w))) {
					return xaBeWasmMchkInsts(
						insts,
						alWrap((ii + 1)),
						n,
						bi,
						cur,
						alPut(skip, key, true),
						spans,
						ng,
						valtbl,
					)
				} else {
					sp := func() any { if alTruthy(isLd) { return xaBeWasmMchkSpanAhead(insts, alWrap((ii + 1)), n, bnm, k, (k + w), 1, valtbl) }; return nil }()
					if ((!(sp == nil)) && (alTail(sp) > w)) {
						return xaBeWasmMchkInsts(
							insts,
							alWrap((ii + 1)),
							n,
							bi,
							xaBeWasmMchkAdd(cur, bnm, alHead(sp), alTail(sp)),
							skip,
							alPut(spans, key, sp),
							ng,
							valtbl,
						)
					} else {
						return xaBeWasmMchkInsts(
							insts,
							alWrap((ii + 1)),
							n,
							bi,
							xaBeWasmMchkAdd(cur, bnm, k, w),
							skip,
							spans,
							ng,
							valtbl,
						)
					}
				}
			}
		}
	}
}

// Run forward bounds-check elimination and intra-block load-span coalescing across blocks `bi..nb-1`.
// local
func xaBeWasmMchkBlks(blks any, bi any, nb any, preds any, lend any, outs any, skip any, spans any, ng any, valtbl any) any {
	if (bi >= nb) {
		return alCons(skip, spans)
	} else {
		inM := func() any { if ((bi == 0) || (!(alGet(lend, bi) == nil))) { return map[any]any{} }; return xaBeWasmMchkMeet(alGet(preds, bi), bi, outs, nil, map[any]any{}) }()
		insts := xaAirBlkInsts(xaAirVBlkAt(blks, bi))
		r := xaBeWasmMchkInsts(insts, 0, xaAirVNinsts(insts), bi, inM, skip, spans, ng, valtbl)
		return xaBeWasmMchkBlks(
			blks,
			alWrap((bi + 1)),
			nb,
			preds,
			lend,
			alPut(outs, bi, nth(0, r)),
			nth(1, r),
			nth(2, r),
			ng,
			valtbl,
		)
	}
}

// Build `(cons skip-chk span-chk)` bounds-check plan for a function.
func xaBeWasmMchkPlan(blks any, infos any, nb any, scfg any, ng any, valtbl any) any {
	preds := xaBeWasmSsyncPreds(infos, 0, nb, map[any]any{})
	lend := func() any { if (scfg == nil) { return map[any]any{} }; return nth(1, scfg) }()
	return xaBeWasmMchkBlks(
		blks,
		0,
		nb,
		preds,
		lend,
		map[any]any{},
		map[any]any{},
		map[any]any{},
		ng,
		valtbl,
	)
}

// True when the current block should emit inline biased bounds checks rather than outlined `__wasm_chk*`/`ld64` calls.
func xaBeWasmInlineMemP(bi any, fx_2 any, mc any) any {
	return alAnd(
		(!(alTruthy(xaBeWasmO(mc, "compact")))),
		func() any {
			return alAnd(
				(!(alTruthy(alGet(fx_2, "rt-p")))),
				func() any {
					return func() any {
						ilb := alGet(fx_2, "in-loop-blks")
						return ((!(ilb == nil)) && (!(alGet(ilb, bi) == nil)))
					}()
				},
			)
		},
	)
}

// Compare `addr - 4096` on the stack against the `nb`-byte limit, reading hoisted `$tlim8` when active.
func xaBeWasmChkLimitFx(nb any, fx_2 any, acc any) any {
	if ((nb == 8) && alTruthy(alGet(fx_2, "use-tlim8"))) {
		return xaObjWasmOp(86, xaObjWasmLocalGet(alGet(fx_2, "tlim8"), acc))
	} else {
		return xaBeWasmChkLimit(nb, xaBeWasmGLim(nb), acc)
	}
}

// Inline biased address check using `$tlim8` when hoisted: leaves biased i32 (`addr - 4096` if `bias-p`, else `addr`).
func xaBeWasmAddrInline(base any, off any, nb any, fx_2 any, mc any, acc any) any {
	ta := alGet(fx_2, "ta")
	if alTruthy(xaBeWasmBiasP(off)) {
		r0 := xaBeWasmOp(base, 126, nil, fx_2, mc, acc)
		return alCons(func() any {
			__th_1 := alHead(r0)
			__th_2 := xaObjWasmI64Const((xaAirVOpArg1(off) - 4096), __th_1)
			__th_3 := xaObjWasmOp(124, __th_2)
			__th_4 := xaObjWasmLocalTee(ta, __th_3)
			__th_5 := xaBeWasmChkLimitFx(nb, fx_2, __th_4)
			__th_6 := xaBeWasmOobBr(__th_5)
			__th_7 := xaObjWasmLocalGet(ta, __th_6)
			return xaObjWasmOp(167, __th_7)
		}(), alTail(r0))
	} else {
		r0 := xaBeWasmOp(base, 126, nil, fx_2, mc, acc)
		r1 := func() any {
			if (alEq(xaAirVOpTag(off), alSym("imm-i")) && (xaAirVOpArg1(off) == 0)) {
				return r0
			} else {
				ro := xaBeWasmOp(off, 126, nil, fx_2, alTail(r0), alHead(r0))
				return alCons(alCons(124, alHead(ro)), alTail(ro))
			}
		}()
		return alCons(func() any {
			__th_1 := alHead(r1)
			__th_2 := xaObjWasmLocalTee(ta, __th_1)
			__th_3 := xaObjWasmI64Const(4096, __th_2)
			__th_4 := xaObjWasmOp(125, __th_3)
			__th_5 := xaBeWasmChkLimitFx(nb, fx_2, __th_4)
			__th_6 := xaBeWasmOobBr(__th_5)
			__th_7 := xaObjWasmLocalGet(ta, __th_6)
			return xaObjWasmOp(167, __th_7)
		}(), alTail(r1))
	}
}

// Inline indexed address check (`base + idx*scale + off`) using `$tlim8` when hoisted and biased memarg offset.
func xaBeWasmAddrxInline(base any, idx any, scale any, off any, nb any, fx_2 any, mc any, acc any) any {
	ta := alGet(fx_2, "ta")
	r0 := xaBeWasmOp(base, 126, nil, fx_2, mc, acc)
	r1 := xaBeWasmOp(idx, 126, nil, fx_2, alTail(r0), alHead(r0))
	sk := func() any { if alEq(xaAirVOpTag(scale), alSym("imm-i")) { return xaAirVOpArg1(scale) }; return 0 }()
	r2 := func() any {
		if (sk == 1) {
			return r1
		} else if (sk == 2) {
			return alCons(alCons(134, xaObjWasmI64Const(1, alHead(r1))), alTail(r1))
		} else if (sk == 4) {
			return alCons(alCons(134, xaObjWasmI64Const(2, alHead(r1))), alTail(r1))
		} else if (sk == 8) {
			return alCons(alCons(134, xaObjWasmI64Const(3, alHead(r1))), alTail(r1))
		} else {
			rs := xaBeWasmOp(scale, 126, nil, fx_2, alTail(r1), alHead(r1))
			return alCons(alCons(126, alHead(rs)), alTail(rs))
		}
	}()
	a2 := alCons(124, alHead(r2))
	if alTruthy(xaBeWasmBiasP(off)) {
		return alCons(func() any {
			__th_1 := a2
			__th_2 := xaObjWasmI64Const((xaAirVOpArg1(off) - 4096), __th_1)
			__th_3 := xaObjWasmOp(124, __th_2)
			__th_4 := xaObjWasmLocalTee(ta, __th_3)
			__th_5 := xaBeWasmChkLimitFx(nb, fx_2, __th_4)
			__th_6 := xaBeWasmOobBr(__th_5)
			__th_7 := xaObjWasmLocalGet(ta, __th_6)
			return xaObjWasmOp(167, __th_7)
		}(), alTail(r2))
	} else {
		r3 := func() any {
			if (alEq(xaAirVOpTag(off), alSym("imm-i")) && (xaAirVOpArg1(off) == 0)) {
				return alCons(a2, alTail(r2))
			} else {
				ro := xaBeWasmOp(off, 126, nil, fx_2, alTail(r2), a2)
				return alCons(alCons(124, alHead(ro)), alTail(ro))
			}
		}()
		return alCons(func() any {
			__th_1 := alHead(r3)
			__th_2 := xaObjWasmLocalTee(ta, __th_1)
			__th_3 := xaObjWasmI64Const(4096, __th_2)
			__th_4 := xaObjWasmOp(125, __th_3)
			__th_5 := xaBeWasmChkLimitFx(nb, fx_2, __th_4)
			__th_6 := xaBeWasmOobBr(__th_5)
			__th_7 := xaObjWasmLocalGet(ta, __th_6)
			return xaObjWasmOp(167, __th_7)
		}(), alTail(r3))
	}
}

// Push an already-proven-safe i32 address; when `0 <= k <= 4096`, `k` folds into the Wasm memarg offset (0 extra ops).
// local
func xaBeWasmUncheckedAddr(base any, k any, fx_2 any, mc any, acc any) any {
	r0 := xaBeWasmOp(base, 126, nil, fx_2, mc, acc)
	a1 := xaObjWasmOp(167, alHead(r0))
	return alCons(func() any { if ((k >= 0) && (k <= 4096)) { return a1 }; return xaObjWasmOp(106, xaObjWasmI32Const(k, a1)) }(), alTail(r0))
}

// Memarg offset paired with `xa-be-wasm-unchecked-addr` / `xa-be-wasm-unchecked-addrx`.
// local
func xaBeWasmUncheckedMoff(k any) any {
	if ((k >= 0) && (k <= 4096)) {
		return k
	} else {
		return 0
	}
}

// Push an already-proven-safe i32 indexed address `(wrap(base) + wrap(idx)*scale)` (+ k when outside 0..4096).
// local
func xaBeWasmUncheckedAddrx(base any, idx any, scale any, k any, fx_2 any, mc any, acc any) any {
	r0 := xaBeWasmOp(base, 126, nil, fx_2, mc, acc)
	a0 := xaObjWasmOp(167, alHead(r0))
	r1 := xaBeWasmOp(idx, 126, nil, fx_2, alTail(r0), a0)
	a1 := xaObjWasmOp(167, alHead(r1))
	sk := func() any { if alEq(xaAirVOpTag(scale), alSym("imm-i")) { return xaAirVOpArg1(scale) }; return 0 }()
	a2 := func() any {
		if (sk == 1) {
			return a1
		} else if (sk == 2) {
			return xaObjWasmOp(116, xaObjWasmI32Const(1, a1))
		} else if (sk == 4) {
			return xaObjWasmOp(116, xaObjWasmI32Const(2, a1))
		} else if (sk == 8) {
			return xaObjWasmOp(116, xaObjWasmI32Const(3, a1))
		} else {
			return xaObjWasmOp(108, xaObjWasmI32Const(sk, a1))
		}
	}()
	a3 := xaObjWasmOp(106, a2)
	return alCons(func() any { if ((k >= 0) && (k <= 4096)) { return a3 }; return xaObjWasmOp(106, xaObjWasmI32Const(k, a3)) }(), alTail(r1))
}

// Check coalesced span `[base + k-min, base + k-min + span)` once and return biased i32 `wrap(base + k-min - 4096)`.
// local
func xaBeWasmSpanAddr(base any, kMin any, span any, fx_2 any, mc any, acc any) any {
	ta := alGet(fx_2, "ta")
	r0 := xaBeWasmOp(base, 126, nil, fx_2, mc, acc)
	a1 := func() any {
		__th_1 := alHead(r0)
		__th_2 := xaObjWasmI64Const((kMin - 4096), __th_1)
		__th_3 := xaObjWasmOp(124, __th_2)
		__th_4 := xaObjWasmLocalTee(ta, __th_3)
		__th_5 := xaObjWasmGlobalGet(xaBeWasmGMemlim(), __th_4)
		__th_6 := xaBeWasmChkSpan(span, __th_5)
		__th_7 := xaBeWasmOobBr(__th_6)
		__th_8 := xaObjWasmLocalGet(ta, __th_7)
		return xaObjWasmOp(167, __th_8)
	}()
	return alCons(a1, alTail(r0))
}

// Optimized `l.load*` lowering: skips dominated redundant checks, coalesces same-base spans, inlines in hot loops.
func xaBeWasmEmitLoadOpt(ins any, bi any, ii any, fx_2 any, mc any, acc any) any {
	args := xaAirInstArgs(ins)
	ty := xaBeWasmImmType(args)
	rest := func() any { if (ty == nil) { return args }; return alTail(args) }()
	d := alHead(xaAirInstDsts(ins))
	mty := func() any { if (ty == nil) { return xaBeWasmTyname(xaAirVDstType(d)) }; return ty }()
	off := func() any { if pairp(alTail(rest)) { return nth(1, rest) }; return []any{alSym("imm-i"), 0} }()
	key := alWrap((alWrap((bi * 4294967296)) + ii))
	skip := alGet(fx_2, "mchk-skip")
	spans := alGet(fx_2, "mchk-span")
	if ((!(skip == nil)) && (!(alGet(skip, key) == nil))) {
		k := xaAirVOpArg1(off)
		r := xaBeWasmUncheckedAddr(nth(0, rest), k, fx_2, mc, acc)
		return alCons(xaBeWasmSet(
			xaAirVDstName(d),
			xaBeWasmMemVt(mty),
			fx_2,
			xaBeWasmLoadTyO(mty, xaBeWasmUncheckedMoff(k), alHead(r)),
		), alTail(r))
	} else if ((!(spans == nil)) && (!(alGet(spans, key) == nil))) {
		sp := alGet(spans, key)
		r := xaBeWasmSpanAddr(nth(0, rest), alHead(sp), alTail(sp), fx_2, mc, acc)
		mo := (4096 + (xaAirVOpArg1(off) - alHead(sp)))
		return alCons(xaBeWasmSet(xaAirVDstName(d), xaBeWasmMemVt(mty), fx_2, xaBeWasmLoadTyO(mty, mo, alHead(r))), alTail(r))
	} else if alTruthy(xaBeWasmInlineMemP(bi, fx_2, mc)) {
		r := xaBeWasmAddrInline(nth(0, rest), off, xaBeWasmMemWidth(mty), fx_2, mc, acc)
		return alCons(xaBeWasmSet(
			xaAirVDstName(d),
			xaBeWasmMemVt(mty),
			fx_2,
			xaBeWasmLoadTyO(mty, xaBeWasmMoff(off), alHead(r)),
		), alTail(r))
	} else {
		return xaBeWasmEmitLoad(ins, fx_2, mc, acc)
	}
}

// Optimized `l.store*` lowering: skips dominated redundant checks and inlines bounds checks in hot loops.
func xaBeWasmEmitStoreOpt(ins any, bi any, ii any, fx_2 any, mc any, acc any) any {
	args := xaAirInstArgs(ins)
	ty := xaBeWasmImmType(args)
	rest := func() any { if (ty == nil) { return args }; return alTail(args) }()
	off := nth(1, rest)
	vop := nth(2, rest)
	mty := func() any { if (ty == nil) { return xaBeWasmOpty(vop, fx_2) }; return ty }()
	key := alWrap((alWrap((bi * 4294967296)) + ii))
	skip := alGet(fx_2, "mchk-skip")
	if ((!(skip == nil)) && (!(alGet(skip, key) == nil))) {
		k := xaAirVOpArg1(off)
		r0 := xaBeWasmUncheckedAddr(nth(0, rest), k, fx_2, mc, acc)
		r1 := xaBeWasmOp(vop, xaBeWasmMemVt(mty), nil, fx_2, alTail(r0), alHead(r0))
		return alCons(xaBeWasmStoreTyO(mty, xaBeWasmUncheckedMoff(k), alHead(r1)), alTail(r1))
	} else if alTruthy(xaBeWasmInlineMemP(bi, fx_2, mc)) {
		r0 := xaBeWasmAddrInline(nth(0, rest), off, xaBeWasmMemWidth(mty), fx_2, mc, acc)
		r1 := xaBeWasmOp(vop, xaBeWasmMemVt(mty), nil, fx_2, alTail(r0), alHead(r0))
		return alCons(xaBeWasmStoreTyO(mty, xaBeWasmMoff(off), alHead(r1)), alTail(r1))
	} else {
		return xaBeWasmEmitStore(ins, fx_2, mc, acc)
	}
}

// Optimized `l.loadx` lowering: skips dominated redundant indexed checks and inlines checks in hot loops.
func xaBeWasmEmitLoadxOpt(ins any, bi any, ii any, fx_2 any, mc any, acc any) any {
	args := xaAirInstArgs(ins)
	ty := xaBeWasmImmType(args)
	rest := func() any { if (ty == nil) { return args }; return alTail(args) }()
	d := alHead(xaAirInstDsts(ins))
	mty := func() any { if (ty == nil) { return xaBeWasmTyname(xaAirVDstType(d)) }; return ty }()
	off := func() any { if (xaListLen(rest) >= 4) { return nth(3, rest) }; return []any{alSym("imm-i"), 0} }()
	key := alWrap((alWrap((bi * 4294967296)) + ii))
	skip := alGet(fx_2, "mchk-skip")
	if ((!(skip == nil)) && (!(alGet(skip, key) == nil))) {
		k := xaAirVOpArg1(off)
		r := xaBeWasmUncheckedAddrx(nth(0, rest), nth(1, rest), nth(2, rest), k, fx_2, mc, acc)
		return alCons(xaBeWasmSet(
			xaAirVDstName(d),
			xaBeWasmMemVt(mty),
			fx_2,
			xaBeWasmLoadTyO(mty, xaBeWasmUncheckedMoff(k), alHead(r)),
		), alTail(r))
	} else if alTruthy(xaBeWasmInlineMemP(bi, fx_2, mc)) {
		r := xaBeWasmAddrxInline(
			nth(0, rest),
			nth(1, rest),
			nth(2, rest),
			off,
			xaBeWasmMemWidth(mty),
			fx_2,
			mc,
			acc,
		)
		return alCons(xaBeWasmSet(
			xaAirVDstName(d),
			xaBeWasmMemVt(mty),
			fx_2,
			xaBeWasmLoadTyO(mty, xaBeWasmMoff(off), alHead(r)),
		), alTail(r))
	} else {
		return xaBeWasmEmitLoadxDiet(ins, fx_2, mc, acc)
	}
}

// Optimized `l.storex` lowering: skips dominated redundant indexed checks and inlines checks in hot loops.
func xaBeWasmEmitStorexOpt(ins any, bi any, ii any, fx_2 any, mc any, acc any) any {
	args := xaAirInstArgs(ins)
	ty := xaBeWasmImmType(args)
	rest := func() any { if (ty == nil) { return args }; return alTail(args) }()
	n := xaListLen(rest)
	vop := nth(alWrap((n - 1)), rest)
	off := func() any { if (n >= 5) { return nth(3, rest) }; return []any{alSym("imm-i"), 0} }()
	mty := func() any { if (ty == nil) { return xaBeWasmOpty(vop, fx_2) }; return ty }()
	key := alWrap((alWrap((bi * 4294967296)) + ii))
	skip := alGet(fx_2, "mchk-skip")
	if ((!(skip == nil)) && (!(alGet(skip, key) == nil))) {
		k := xaAirVOpArg1(off)
		r0 := xaBeWasmUncheckedAddrx(nth(0, rest), nth(1, rest), nth(2, rest), k, fx_2, mc, acc)
		r1 := xaBeWasmOp(vop, xaBeWasmMemVt(mty), nil, fx_2, alTail(r0), alHead(r0))
		return alCons(xaBeWasmStoreTyO(mty, xaBeWasmUncheckedMoff(k), alHead(r1)), alTail(r1))
	} else if alTruthy(xaBeWasmInlineMemP(bi, fx_2, mc)) {
		r0 := xaBeWasmAddrxInline(
			nth(0, rest),
			nth(1, rest),
			nth(2, rest),
			off,
			xaBeWasmMemWidth(mty),
			fx_2,
			mc,
			acc,
		)
		r1 := xaBeWasmOp(vop, xaBeWasmMemVt(mty), nil, fx_2, alTail(r0), alHead(r0))
		return alCons(xaBeWasmStoreTyO(mty, xaBeWasmMoff(off), alHead(r1)), alTail(r1))
	} else {
		return xaBeWasmEmitStorexDiet(ins, fx_2, mc, acc)
	}
}

// Inline Wasm32 fast path for `call.rt rt_w1d_vec_writable(obj)` and `rt_w1d_in_nursery(obj)` (zero call overhead).
// Semantics match `src/xa_air_rt_w1_data.aln` exactly (with Wasm32 `tc[sandbox] == 0`); returns `(acc . mc)` or `nil`.
func xaBeWasmEmitCallInline(ins any, bi any, fx_2 any, mc any, acc any) any {
	op := alStr(xaAirInstOp(ins))
	args := xaAirInstArgs(ins)
	nm := xaAirVCalleeName(args)
	ds := xaAirInstDsts(ins)
	vwP := alEqual(nm, "rt_w1d_vec_writable")
	inP := alEqual(nm, "rt_w1d_in_nursery")
	if (alEqual(op, "call.rt") &&
		(alTruthy(vwP) || alTruthy(inP)) &&
		(xaListLen(args) == 2) &&
		pairp(ds) &&
		(alTail(ds) == nil) &&
		(!(alTruthy(xaBeWasmO(mc, "compact")))) &&
		(!(alTruthy(alGet(fx_2, "rt-p"))))) {
		ta := alGet(fx_2, "ta")
		tb := alGet(fx_2, "tb")
		b0 := xaBeWasmTcBase()
		ns := (b0 + nth(0, xaAirTcSlotInfo("nursery-start")))
		ab := (b0 + nth(0, xaAirTcSlotInfo("arena-base")))
		ne := (b0 + nth(0, xaAirTcSlotInfo("nursery-end")))
		ad := (b0 + nth(0, xaAirTcSlotInfo("arena-depth")))
		os := (b0 + nth(0, xaAirTcSlotInfo("old-start")))
		ob := (b0 + nth(0, xaAirTcSlotInfo("old-bump")))
		r0 := xaBeWasmOp(nth(1, args), 126, nil, fx_2, mc, acc)
		aNur := xaBeWasmAsm(
			alHead(r0),
			ltee(ta),
			i32(ns),
			mem(41, 3, 0),
			op(90),
			lget(ta),
			i32(ab),
			mem(41, 3, 0),
			ltee(tb),
			op(90),
			op(113),
			lget(ta),
			i32(ne),
			mem(41, 3, 0),
			op(84),
			op(113),
		)
		aRes := func() any {
			if alTruthy(inP) {
				return xaObjWasmOp(173, aNur)
			} else {
				return xaBeWasmAsm(
					aNur,
					if_(126),
					i64(1),
					else_(),
					lget(tb),
					i32(ad),
					mem(41, 3, 0),
					op(132),
					op(80),
					lget(ta),
					i32(os),
					mem(41, 3, 0),
					op(90),
					op(113),
					lget(ta),
					i32(ob),
					mem(41, 3, 0),
					op(84),
					op(113),
					op(173),
					end(),
				)
			}
		}()
		return alCons(xaBeWasmSet(xaAirVDstName(alHead(ds)), 126, fx_2, aRes), alTail(r0))
	} else {
		return nil
	}
}

// Push `(cons (fx+ d 1) elem)` onto `stk` for each element of a quoted list spine `xs`.
// local
func xaBeWasmQNeedList(xs any, d any, stk any) any {
	if (xs == nil) {
		return stk
	} else {
		return xaBeWasmQNeedList(alTail(xs), d, alCons(alCons(alWrap((d + 1)), alHead(xs)), stk))
	}
}

// Push `(cons k elem)` for each element of a quoted vector `xs` from slot `k` upward.
// local
func xaBeWasmQNeedVec(xs any, k any, stk any) any {
	if (xs == nil) {
		return stk
	} else {
		return xaBeWasmQNeedVec(alTail(xs), alWrap((k + 1)), alCons(alCons(k, alHead(xs)), stk))
	}
}

// Push `(visit (d+1) elem)` + `(vset d i)` tasks for an in-place O(1)-slot quoted vector (`rev-elems` is reversed).
func xaBeWasmQVecFill(revElems any, d any, i any, rest any) any {
	if (revElems == nil) {
		return rest
	} else {
		return xaBeWasmQVecFill(
			alTail(revElems),
			d,
			alWrap((i - 1)),
			alCons([]any{alSym("visit"), alWrap((d + 1)), alHead(revElems)}, alCons([]any{alSym("vset"), d, i}, rest)),
		)
	}
}

// Fail closed at compile time if `nslots` startup shadow slots exceed usable Wasm32 shadow-stack capacity.
func xaBeWasmQCheckCap(nslots any, mc any) any {
	need := alWrap((8 * alWrap((nslots + 2))))
	avail := alWrap((alWrap((xaBeWasmShadowHi(mc) - xaBeWasmShadowSoft())) - 16384))
	if (need > avail) {
		panic(alCat("unsupported on wasm32: quoted literal requires ", alStr(nslots), " startup shadow slots (exceeds shadow stack capacity)"))
	} else {
		return true
	}
}

// Tail-recursive worklist computing peak startup shadow-slot count needed by `xa-be-wasm-q-work`.
// local
func xaBeWasmQNeedLoop(stk any, mx any) any {
	if (stk == nil) {
		return mx
	} else {
		top := alHead(stk)
		d := alHead(top)
		qv := alTail(top)
		rem := alTail(stk)
		mx1 := func() any { if (alWrap((d + 1)) > mx) { return alWrap((d + 1)) }; return mx }()
		if (pairp(qv) && alEq(alHead(qv), alSym("__xa_vec_lit"))) {
			n := xaListLen(alTail(qv))
			if (n >= 32) {
				mx2 := func() any { if (alWrap((d + 2)) > mx1) { return alWrap((d + 2)) }; return mx1 }()
				return xaBeWasmQNeedLoop(xaBeWasmQNeedList(alTail(qv), d, rem), mx2)
			} else {
				need := alWrap((alWrap((d + n)) + 1))
				mx2 := func() any { if (need > mx1) { return need }; return mx1 }()
				return xaBeWasmQNeedLoop(xaBeWasmQNeedVec(alTail(qv), alWrap((d + 1)), rem), mx2)
			}
		} else if (pairp(qv) && alEq(alHead(qv), alSym("__xa_map_lit"))) {
			return xaBeWasmQNeedLoop(alCons(alCons(alWrap((d + 1)), alTail(qv)), rem), mx1)
		} else if pairp(qv) {
			sp := xaQpairSplit(qv, nil)
			return xaBeWasmQNeedLoop(alCons(alCons(d, alTail(sp)), xaBeWasmQNeedList(alHead(sp), d, rem)), mx1)
		} else {
			return xaBeWasmQNeedLoop(rem, mx1)
		}
	}
}

// Compute exact startup shadow-slot count (minimum 16) needed across eager quotes `quos`.
func xaBeWasmQNeedSlots(quos any) any {
	return xaBeWasmQNeedAll(quos, 16)
}

// Accumulate peak shadow-slot count across quote entries `quos` into `mx`.
// local
func xaBeWasmQNeedAll(quos any, mx any) any {
	if (quos == nil) {
		return mx
	} else {
		return xaBeWasmQNeedAll(alTail(quos), xaBeWasmQNeedLoop([]any{alCons(0, alTail(alHead(quos)))}, mx))
	}
}

// Intern a Wasm32 static-quote source label into `st`, returning `(u32-word . st2)` with `(idx << 3) | tag`.
// `st` is `#(mod src-map src-rev nsrc wide-map wide-rev nwide f64-map f64-rev nf64 hc-fast hc-slow bytes-rev ncells)`.
// local
func xaBeWasmQsSrcWord(lbl any, tag any, st any) any {
	hit := alGet(alAt(st, 1), lbl)
	if (hit == nil) {
		idx := alAt(st, 3)
		if (idx >= 536870912) {
			panic("xa-be-wasm-qs: source table exceeds 29-bit index limit")
		} else {
			st1 := alPut(alPut(alPut(st, 1, alPut(alAt(st, 1), lbl, idx)), 2, alCons(lbl, alAt(st, 2))), 3, alWrap((idx + 1)))
			return alCons((alWrap(alShl(idx, 3)) | tag), st1)
		}
	} else {
		return alCons((alWrap(alShl(hit, 3)) | tag), st)
	}
}

// Intern a wide 61-bit fixnum into a deduplicated 8-byte data slot `xqw_<i>` for Wasm32 static quotes.
// local
func xaBeWasmQsWideWord(x any, st any) any {
	hit := alGet(alAt(st, 4), x)
	if (!(hit == nil)) {
		return xaBeWasmQsSrcWord(hit, 2, st)
	} else {
		wi := alAt(st, 6)
		lbl := xaObjSym("xqw_", wi, alAt(st, 0))
		st1 := alPut(alPut(alPut(st, 4, alPut(alAt(st, 4), x, lbl)), 5, alCons(alCons(lbl, (x * 8)), alAt(st, 5))), 6, alWrap((wi + 1)))
		return xaBeWasmQsSrcWord(lbl, 2, st1)
	}
}

// Intern a static boxed f64 `(4312, bits)` into `xbw_qsf64_<i>`, returning tag-5 source word `(word . st2)`.
// local
func xaBeWasmQsF64Word(x any, st any) any {
	bits := xaBeA64F64ToBits(x)
	hit := alGet(alAt(st, 7), bits)
	if (!(hit == nil)) {
		return xaBeWasmQsSrcWord(hit, 5, st)
	} else {
		fi := alAt(st, 9)
		lbl := xaObjSym("xbw_qsf64_", fi, alAt(st, 0))
		st1 := alPut(alPut(alPut(st, 7, alPut(alAt(st, 7), bits, lbl)), 8, alCons(alCons(lbl, bits), alAt(st, 8))), 9, alWrap((fi + 1)))
		return xaBeWasmQsSrcWord(lbl, 5, st1)
	}
}

// Encode one non-pair atom into a 32-bit Wasm32 DAG field word (`0..2^32-1`), returning `(word . st2)`.
// local
func xaBeWasmQsEncAtom(x any, st any) any {
	if (x == nil) {
		return alCons(7, st)
	} else if f64p(x) {
		return xaBeWasmQsF64Word(x, st)
	} else if numberp(x) {
		if ((x >= -268435456) && (x <= 268435455)) {
			w0 := alWrap((x * 8))
			return alCons(func() any { if (w0 < 0) { return (w0 + 4294967296) }; return w0 }(), st)
		} else if alTruthy(xaBeA64FixnumFits(x)) {
			return xaBeWasmQsWideWord(x, st)
		} else {
			pr := xaCmodInternBig(alStr(x), alAt(st, 0))
			return xaBeWasmQsSrcWord(xaObjSym("xbig_", alHead(pr), alTail(pr)), 2, alPut(st, 0, alTail(pr)))
		}
	} else if stringp(x) {
		if (alLen(x) == 0) {
			return xaBeWasmQsSrcWord("rt_val_empty_str", 2, st)
		} else {
			pr := xaCmodInternStr(x, alAt(st, 0))
			return xaBeWasmQsSrcWord(xaObjSym("xstr_", alHead(pr), alTail(pr)), 4, alPut(st, 0, alTail(pr)))
		}
	} else {
		low := stringDowncase(alStr(x))
		if alEqual(low, "t") {
			return xaBeWasmQsSrcWord("rt_val_t", 2, st)
		} else {
			pr := xaCmodInternSym(low, alAt(st, 0))
			return xaBeWasmQsSrcWord(xaObjSym("xsym_", alHead(pr), alTail(pr)), 2, alPut(st, 0, alTail(pr)))
		}
	}
}

// Append packed 8-byte little-endian `[car-w LE32][cdr-w LE32]` onto reversed chunk list `acc`.
// local
func xaBeWasmQsPushCell(carW any, cdrW any, acc any) any {
	if (cdrW < 268435456) {
		return alCons(bytesU64((carW | alWrap(alShl(cdrW, 32)))), acc)
	} else {
		return alCons(bytesU32(cdrW), alCons(bytesU32(carW), acc))
	}
}

// Hash-cons one pair `(car-w, cdr-w)` into the Wasm32 global DAG in `st`, returning `(cell-field-word . st2)`.
// local
func xaBeWasmQsInternPair(carW any, cdrW any, st any) any {
	fastP := ((carW < 1073741824) && (cdrW < 1073741824))
	k := func() any { if alTruthy(fastP) { return (alWrap(alShl(carW, 30)) | cdrW) }; return ((carW * 4294967296) + cdrW) }()
	slot := func() any { if alTruthy(fastP) { return 10 }; return 11 }()
	tbl := alAt(st, slot)
	hit := alGet(tbl, k)
	if (!(hit == nil)) {
		return alCons((alWrap(alShl(hit, 3)) | 1), st)
	} else {
		idx := alAt(st, 13)
		if (idx >= 536870912) {
			panic("xa-be-wasm-qs: static DAG exceeds 29-bit cell limit")
		} else {
			b1 := xaBeWasmQsPushCell(carW, cdrW, alAt(st, 12))
			st1 := alPut(alPut(alPut(st, slot, alPut(tbl, k, idx)), 12, b1), 13, alWrap((idx + 1)))
			return alCons((alWrap(alShl(idx, 3)) | 1), st1)
		}
	}
}

// Bottom-up iterative postorder hash-consing of one static quote into the Wasm32 DAG; returns `(root-idx . st2)`.
// local
func xaBeWasmQsHcLoop(stk any, wStk any, st any) any {
	if (stk == nil) {
		return alCons(alShr(alHead(wStk), 3), st)
	} else {
		top := alHead(stk)
		rem := alTail(stk)
		if (alHead(top) == 0) {
			x := alTail(top)
			if pairp(x) {
				return xaBeWasmQsHcLoop(
					alCons(alCons(0, alHead(x)), alCons(alCons(0, alTail(x)), alCons(alCons(1, nil), rem))),
					wStk,
					st,
				)
			} else {
				r := xaBeWasmQsEncAtom(x, st)
				return xaBeWasmQsHcLoop(rem, alCons(alHead(r), wStk), alTail(r))
			}
		} else {
			cdrW := alHead(wStk)
			carW := alHead(alTail(wStk))
			r := xaBeWasmQsInternPair(carW, cdrW, st)
			return xaBeWasmQsHcLoop(rem, alCons(alHead(r), alTail(alTail(wStk))), alTail(r))
		}
	}
}

// Hash-cons every static quote of `sq` into one shared Wasm32 DAG; returns `(cons roots-fwd st)`.
// local
func xaBeWasmQsImagesLoop(sq any, rootsRev any, st any) any {
	if (sq == nil) {
		return alCons(reverse(rootsRev), st)
	} else {
		ent := alHead(sq)
		r := xaBeWasmQsHcLoop([]any{alCons(0, alTail(ent))}, nil, st)
		return xaBeWasmQsImagesLoop(alTail(sq), alCons(alCons(alHead(ent), alHead(r)), rootsRev), alTail(r))
	}
}

// Prepend wide-fixnum 8-byte slots onto reversed data accumulator `acc`.
// local
func xaBeWasmQsWideItems(ws any, acc any) any {
	if (ws == nil) {
		return acc
	} else {
		w := alHead(ws)
		return xaBeWasmQsWideItems(
			alTail(ws),
			alCons([]any{48, xaQsWordBytes(alTail(w))}, alCons([]any{0, alHead(w)}, acc)),
		)
	}
}

// Prepend static boxed f64 `(4312, bits)` records onto reversed data accumulator `acc`.
// local
func xaBeWasmQsF64Items(fs any, acc any) any {
	if (fs == nil) {
		return acc
	} else {
		f := alHead(fs)
		return xaBeWasmQsF64Items(
			alTail(fs),
			alCons([]any{46, alTail(f)}, alCons([]any{46, 4312}, alCons([]any{0, alHead(f)}, alCons([]any{50}, acc)))),
		)
	}
}

// Prepend `(root-byte-off+1, &xq_<qid>)` quad pairs onto reversed data accumulator `acc`.
// local
func xaBeWasmQsRootItems(roots any, mod any, acc any) any {
	if (roots == nil) {
		return acc
	} else {
		r := alHead(roots)
		return xaBeWasmQsRootItems(
			alTail(roots),
			mod,
			alCons([]any{47, xaObjSym("xq_", alHead(r), mod)}, alCons([]any{46, alWrap((alWrap((alTail(r) * 24)) + 1))}, acc)),
		)
	}
}

// Build Wasm32 static-quote DAG plan for live quotes `lquos`.
// Returns `(list equos qs-bss-rev qs-data-rev ncells nroots mc2)` (`ncells = 0` when no quotes qualify).
func xaBeWasmQsBuild(lquos any, mc any) any {
	sq := xaQsStaticQuos(lquos, nil)
	if (sq == nil) {
		return []any{lquos, nil, nil, 0, 0, mc}
	} else {
		sqm := xaBeWasmQsQidMap(sq, map[any]any{})
		equos := xaQsEagerQuos(lquos, sqm, nil)
		st0 := []any{
			alGet(mc, "cmod"),
			map[any]any{},
			nil,
			0,
			map[any]any{},
			nil,
			0,
			map[any]any{},
			nil,
			0,
			map[any]any{},
			map[any]any{},
			nil,
			0,
		}
		res := xaBeWasmQsImagesLoop(sq, nil, st0)
		roots := alHead(res)
		st := alTail(res)
		mod := alAt(st, 0)
		ncells := alAt(st, 13)
		nroots := xaListLen(roots)
		bssBytes := (alWrap((alWrap((ncells * 24)) + 15)) & -16)
		packed := bytesConcat(reverse(alAt(st, 12)))
		qbss := []any{[]any{49, bssBytes}, []any{0, "xa_qs_cells"}, []any{51}}
		qdata := func() any {
			__th_1 := []any{[]any{50}}
			__th_2 := xaBeWasmQsWideItems(reverse(alAt(st, 5)), __th_1)
			__th_3 := xaBeWasmQsF64Items(reverse(alAt(st, 8)), __th_2)
			__th_4 := alCons([]any{50}, __th_3)
			__th_5 := alCons([]any{0, "xa_qs_src"}, __th_4)
			__th_6 := xaQsSrcItems(reverse(alAt(st, 2)), __th_5)
			__th_7 := alCons([]any{0, "xa_qs_roots"}, __th_6)
			__th_8 := xaBeWasmQsRootItems(roots, mod, __th_7)
			__th_9 := alCons([]any{0, "xqp_all"}, __th_8)
			return alCons([]any{48, packed}, __th_9)
		}()
		return []any{equos, qbss, qdata, ncells, nroots, alPut(mc, "cmod", mod)}
	}
}

// Build QID lookup map for static quote entries `sq`.
// local
func xaBeWasmQsQidMap(sq any, m any) any {
	if (sq == nil) {
		return m
	} else {
		return xaBeWasmQsQidMap(alTail(sq), alPut(m, alHead(alHead(sq)), true))
	}
}

// Emit one field decode of `rt_wasm_qs_unpack`: load u32 `[xqp+src-off]`, decode tag 1/2/4/5/0/7, store at `[dst+dst-off]`.
// Params: 0=cells_p, 1=xqp_p, 2=ncells, 3=src_p, 4=roots_p, 5=nroots. Locals: 6=dst, 7=w, 8=tag, 9=k.
// local
func xaBeWasmQsUnpackField(srcOff any, dstOff any, acc any) any {
	__th_1 := acc
	__th_2 := xaObjWasmLocalGet(6, __th_1)
	__th_3 := xaObjWasmLocalGet(1, __th_2)
	__th_4 := xaObjWasmMem(40, 2, srcOff, __th_3)
	__th_5 := xaObjWasmLocalTee(7, __th_4)
	__th_6 := xaObjWasmI32Const(7, __th_5)
	__th_7 := xaObjWasmOp(113, __th_6)
	__th_8 := xaObjWasmLocalTee(8, __th_7)
	__th_9 := xaObjWasmI32Const(1, __th_8)
	__th_10 := xaObjWasmOp(70, __th_9)
	__th_11 := xaObjWasmIf(126, __th_10)
	__th_12 := xaObjWasmLocalGet(0, __th_11)
	__th_13 := xaObjWasmLocalGet(7, __th_12)
	__th_14 := xaObjWasmI32Const(3, __th_13)
	__th_15 := xaObjWasmOp(118, __th_14)
	__th_16 := xaObjWasmI32Const(24, __th_15)
	__th_17 := xaObjWasmOp(108, __th_16)
	__th_18 := xaObjWasmOp(106, __th_17)
	__th_19 := xaObjWasmOp(173, __th_18)
	__th_20 := xaObjWasmI64Const(1, __th_19)
	__th_21 := xaObjWasmOp(132, __th_20)
	__th_22 := xaObjWasmElse(__th_21)
	__th_23 := xaObjWasmLocalGet(8, __th_22)
	__th_24 := xaObjWasmI32Const(2, __th_23)
	__th_25 := xaObjWasmOp(70, __th_24)
	__th_26 := xaObjWasmIf(126, __th_25)
	__th_27 := xaObjWasmLocalGet(3, __th_26)
	__th_28 := xaObjWasmLocalGet(7, __th_27)
	__th_29 := xaObjWasmI32Const(-8, __th_28)
	__th_30 := xaObjWasmOp(113, __th_29)
	__th_31 := xaObjWasmOp(106, __th_30)
	__th_32 := xaObjWasmMem(40, 2, 0, __th_31)
	__th_33 := xaObjWasmMem(41, 3, 0, __th_32)
	__th_34 := xaObjWasmElse(__th_33)
	__th_35 := xaObjWasmLocalGet(8, __th_34)
	__th_36 := xaObjWasmI32Const(4, __th_35)
	__th_37 := xaObjWasmOp(70, __th_36)
	__th_38 := xaObjWasmIf(126, __th_37)
	__th_39 := xaObjWasmLocalGet(3, __th_38)
	__th_40 := xaObjWasmLocalGet(7, __th_39)
	__th_41 := xaObjWasmI32Const(-8, __th_40)
	__th_42 := xaObjWasmOp(113, __th_41)
	__th_43 := xaObjWasmOp(106, __th_42)
	__th_44 := xaObjWasmMem(40, 2, 0, __th_43)
	__th_45 := xaObjWasmOp(173, __th_44)
	__th_46 := xaObjWasmI64Const(2, __th_45)
	__th_47 := xaObjWasmOp(132, __th_46)
	__th_48 := xaObjWasmElse(__th_47)
	__th_49 := xaObjWasmLocalGet(8, __th_48)
	__th_50 := xaObjWasmI32Const(5, __th_49)
	__th_51 := xaObjWasmOp(70, __th_50)
	__th_52 := xaObjWasmIf(126, __th_51)
	__th_53 := xaObjWasmLocalGet(3, __th_52)
	__th_54 := xaObjWasmLocalGet(7, __th_53)
	__th_55 := xaObjWasmI32Const(-8, __th_54)
	__th_56 := xaObjWasmOp(113, __th_55)
	__th_57 := xaObjWasmOp(106, __th_56)
	__th_58 := xaObjWasmMem(40, 2, 0, __th_57)
	__th_59 := xaObjWasmOp(173, __th_58)
	__th_60 := xaObjWasmI64Const(5, __th_59)
	__th_61 := xaObjWasmOp(132, __th_60)
	__th_62 := xaObjWasmElse(__th_61)
	__th_63 := xaObjWasmLocalGet(7, __th_62)
	__th_64 := xaObjWasmOp(172, __th_63)
	__th_65 := xaObjWasmEnd(__th_64)
	__th_66 := xaObjWasmEnd(__th_65)
	__th_67 := xaObjWasmEnd(__th_66)
	__th_68 := xaObjWasmEnd(__th_67)
	return xaObjWasmMem(55, 3, dstOff, __th_68)
}

// Wasm32 stub body of `rt_wasm_qs_unpack(cells_p, xqp_p, ncells, src_p, roots_p, nroots)` (zero GC/allocs).
func xaBeWasmQsUnpackBody() any {
	a0 := func() any {
		__th_1 := nil
		__th_2 := xaObjWasmLocalGet(0, __th_1)
		__th_3 := xaObjWasmLocalSet(6, __th_2)
		__th_4 := xaObjWasmLocalGet(2, __th_3)
		__th_5 := xaObjWasmLocalSet(9, __th_4)
		__th_6 := xaObjWasmBlock(64, __th_5)
		__th_7 := xaObjWasmLoop(64, __th_6)
		__th_8 := xaObjWasmLocalGet(9, __th_7)
		__th_9 := xaObjWasmOp(69, __th_8)
		__th_10 := xaObjWasmBrIf(1, __th_9)
		__th_11 := xaObjWasmLocalGet(6, __th_10)
		__th_12 := xaObjWasmI64Const(6152, __th_11)
		return xaObjWasmMem(55, 3, 0, __th_12)
	}()
	a1 := xaBeWasmQsUnpackField(4, 16, xaBeWasmQsUnpackField(0, 8, a0))
	a2 := func() any {
		__th_1 := a1
		__th_2 := xaObjWasmLocalGet(1, __th_1)
		__th_3 := xaObjWasmI32Const(8, __th_2)
		__th_4 := xaObjWasmOp(106, __th_3)
		__th_5 := xaObjWasmLocalSet(1, __th_4)
		__th_6 := xaObjWasmLocalGet(6, __th_5)
		__th_7 := xaObjWasmI32Const(24, __th_6)
		__th_8 := xaObjWasmOp(106, __th_7)
		__th_9 := xaObjWasmLocalSet(6, __th_8)
		__th_10 := xaObjWasmLocalGet(9, __th_9)
		__th_11 := xaObjWasmI32Const(1, __th_10)
		__th_12 := xaObjWasmOp(107, __th_11)
		__th_13 := xaObjWasmLocalSet(9, __th_12)
		__th_14 := xaObjWasmBr(0, __th_13)
		__th_15 := xaObjWasmEnd(__th_14)
		__th_16 := xaObjWasmEnd(__th_15)
		__th_17 := xaObjWasmLocalGet(5, __th_16)
		__th_18 := xaObjWasmLocalSet(9, __th_17)
		__th_19 := xaObjWasmBlock(64, __th_18)
		__th_20 := xaObjWasmLoop(64, __th_19)
		__th_21 := xaObjWasmLocalGet(9, __th_20)
		__th_22 := xaObjWasmOp(69, __th_21)
		__th_23 := xaObjWasmBrIf(1, __th_22)
		__th_24 := xaObjWasmLocalGet(4, __th_23)
		__th_25 := xaObjWasmMem(40, 2, 8, __th_24)
		__th_26 := xaObjWasmLocalGet(0, __th_25)
		__th_27 := xaObjWasmLocalGet(4, __th_26)
		__th_28 := xaObjWasmMem(40, 2, 0, __th_27)
		__th_29 := xaObjWasmOp(106, __th_28)
		__th_30 := xaObjWasmOp(173, __th_29)
		__th_31 := xaObjWasmMem(55, 3, 0, __th_30)
		__th_32 := xaObjWasmLocalGet(4, __th_31)
		__th_33 := xaObjWasmI32Const(16, __th_32)
		__th_34 := xaObjWasmOp(106, __th_33)
		__th_35 := xaObjWasmLocalSet(4, __th_34)
		__th_36 := xaObjWasmLocalGet(9, __th_35)
		__th_37 := xaObjWasmI32Const(1, __th_36)
		__th_38 := xaObjWasmOp(107, __th_37)
		__th_39 := xaObjWasmLocalSet(9, __th_38)
		__th_40 := xaObjWasmBr(0, __th_39)
		__th_41 := xaObjWasmEnd(__th_40)
		return xaObjWasmEnd(__th_41)
	}()
	return []any{[]any{127, 127, 127, 127}, a2}
}

// Intern string `s` into `.debug_str` state `(list tbl parts-rev pos)`, returning `(cons off st2)`.
// local
func xaBeWasmDwStr(s any, st any) any {
	hit := alGet(nth(0, st), s)
	if (!(hit == nil)) {
		return alCons(hit, st)
	} else {
		pos := nth(2, st)
		cs := xaDwCstr(s)
		st1 := []any{alPut(nth(0, st), s, pos), alCons(cs, nth(1, st)), alWrap((pos + alLen(cs)))}
		return alCons(pos, st1)
	}
}

// Map surviving pre-shake user function indices `[i, end)` through `remap` into a post-shake membership set.
// local
func xaBeWasmDwUserSet(i any, end any, remap any, m any) any {
	if (i >= end) {
		return m
	} else {
		ni := alGet(remap, i)
		return xaBeWasmDwUserSet(
			alWrap((i + 1)),
			end,
			remap,
			func() any { if (ni == nil) { return m }; return alPut(m, ni, true) }(),
		)
	}
}

// Look up `(file . line)` for Wasm debug function name `nm` in source scan `lmap`, returning `nil` if unresolved.
// local
func xaBeWasmDwFl(nm any, lmap any) any {
	k := xaDwLineKey(nm)
	h := alGet(lmap, nm)
	if (h == nil) {
		return alGet(lmap, k)
	} else {
		return h
	}
}

// Build DWARF subprogram records `(list name file line low-pc size stmts)` strictly for resolved user functions.
// local
func xaBeWasmDwSubs(spans any, names any, drows any, userSet any, lmap any, idx any, acc any) any {
	if (spans == nil) {
		return reverse(acc)
	} else {
		sp := alHead(spans)
		low := alHead(sp)
		sz := alTail(sp)
		nm := func() any { if pairp(names) { return alHead(names) }; return nil }()
		stmts := func() any { if pairp(drows) { return alHead(drows) }; return nil }()
		fl := func() any { if ((!(alGet(userSet, idx) == nil)) && stringp(nm) && (sz > 0)) { return xaBeWasmDwFl(nm, lmap) }; return nil }()
		return xaBeWasmDwSubs(
			alTail(spans),
			func() any { if pairp(names) { return alTail(names) }; return nil }(),
			func() any { if pairp(drows) { return alTail(drows) }; return nil }(),
			userSet,
			lmap,
			alWrap((idx + 1)),
			func() any { if (fl == nil) { return acc }; return alCons([]any{nm, alHead(fl), alTail(fl), low, sz, stmts}, acc) }(),
		)
	}
}

// Compute `(cons min-low max-end)` across subprogram records `subs`.
// local
func xaBeWasmDwBounds(subs any, lo any, hi any) any {
	if (subs == nil) {
		return alCons(lo, hi)
	} else {
		s := alHead(subs)
		a := nth(3, s)
		b := alWrap((a + nth(4, s)))
		return xaBeWasmDwBounds(
			alTail(subs),
			func() any { if (a < lo) { return a }; return lo }(),
			func() any { if (b > hi) { return b }; return hi }(),
		)
	}
}

// Standard DWARF v4 `.debug_abbrev` for WebAssembly (`DW_TAG_compile_unit` + `DW_TAG_subprogram`, 32-bit PCs).
// local
func xaBeWasmDwAbbrev() any {
	return xaDwJoin(
		[]any{
			xaDwU8(1),
			xaDwU8(17),
			xaDwU8(1),
			xaDwU8(37),
			xaDwU8(14),
			xaDwU8(19),
			xaDwU8(5),
			xaDwU8(3),
			xaDwU8(14),
			xaDwU8(27),
			xaDwU8(14),
			xaDwU8(16),
			xaDwU8(23),
			xaDwU8(17),
			xaDwU8(1),
			xaDwU8(18),
			xaDwU8(6),
			xaDwU8(0),
			xaDwU8(0),
			xaDwU8(2),
			xaDwU8(46),
			xaDwU8(0),
			xaDwU8(3),
			xaDwU8(14),
			xaDwU8(58),
			xaDwU8(6),
			xaDwU8(59),
			xaDwU8(6),
			xaDwU8(17),
			xaDwU8(1),
			xaDwU8(18),
			xaDwU8(6),
			xaDwU8(0),
			xaDwU8(0),
			xaDwU8(0),
		},
	)
}

// Encode all `DW_TAG_subprogram` DIEs into reversed byte-string chunks, updating `.debug_str` state `st`.
// local
func xaBeWasmDwSubDies(subs any, st any, acc any) any {
	if (subs == nil) {
		return alCons(reverse(acc), st)
	} else {
		s := alHead(subs)
		sr := xaBeWasmDwStr(nth(0, s), st)
		die := xaDwJoin(
			[]any{
				xaDwU8(2),
				xaDwU32(alHead(sr)),
				xaDwU32(nth(1, s)),
				xaDwU32(nth(2, s)),
				xaDwU32(nth(3, s)),
				xaDwU32(nth(4, s)),
			},
		)
		return xaBeWasmDwSubDies(alTail(subs), alTail(sr), alCons(die, acc))
	}
}

// Emit statement-level line-program opcodes for one subprogram's exact `(rel-off . src)` list.
// local
func xaBeWasmDwLineStmts(stmts any, sz any, curRel any, curFile any, curLine any, acc any) any {
	if (stmts == nil) {
		return alCons(curRel, acc)
	} else {
		r := alHead(stmts)
		ro := alHead(r)
		src := alTail(r)
		f := xaDwsSrcFile(src)
		l := xaDwsSrcLine(src)
		if ((ro <= curRel) || (ro >= sz) || (f <= 0) || (l <= 0) || ((f == curFile) && (l == curLine))) {
			return xaBeWasmDwLineStmts(alTail(stmts), sz, curRel, curFile, curLine, acc)
		} else {
			a1 := func() any { if (f == curFile) { return acc }; return alCons(xaDwUleb(f), alCons(xaDwU8(4), acc)) }()
			a2 := func() any { if (l == curLine) { return a1 }; return alCons(xaDwSleb(alWrap((l - curLine))), alCons(xaDwU8(3), a1)) }()
			a3 := alCons(xaDwU8(1), alCons(xaDwUleb(alWrap((ro - curRel))), alCons(xaDwU8(2), a2)))
			return xaBeWasmDwLineStmts(alTail(stmts), sz, ro, f, l, a3)
		}
	}
}

// Emit `.debug_line` sequences for all subprograms `subs` (`addr_size = 4`, Code-section-relative PCs).
// local
func xaBeWasmDwLineSeqs(subs any, acc any) any {
	if (subs == nil) {
		return xaDwJoin(reverse(acc))
	} else {
		s := alHead(subs)
		f := nth(1, s)
		l := nth(2, s)
		low := nth(3, s)
		sz := nth(4, s)
		stmts := nth(5, s)
		a0 := alCons(xaDwU8(1), alCons(xaDwSleb(alWrap((l - 1))), alCons(xaDwU8(3), alCons(xaDwUleb(f), alCons(xaDwU8(4), alCons(xaDwU32(low), alCons(xaDwU8(2), alCons(xaDwU8(5), alCons(xaDwU8(0), acc)))))))))
		sr := xaBeWasmDwLineStmts(stmts, sz, 0, f, l, a0)
		a1 := alCons(xaDwU8(1), alCons(xaDwU8(1), alCons(xaDwU8(0), alCons(xaDwUleb(alWrap((sz - alHead(sr)))), alCons(xaDwU8(2), alTail(sr))))))
		return xaBeWasmDwLineSeqs(alTail(subs), a1)
	}
}

// Build DWARF v4 `.debug_line` payload for `subs` and source file list `usrcs`.
// local
func xaBeWasmDwLine(subs any, usrcs any) any {
	files := func() any { if (usrcs == nil) { return []any{"<alien>"} }; return usrcs }()
	pro := xaDwJoin(
		[]any{
			xaDwU8(1),
			xaDwU8(1),
			xaDwU8(1),
			xaDwU8(251),
			xaDwU8(14),
			xaDwU8(13),
			xaDwU8(0),
			xaDwU8(1),
			xaDwU8(1),
			xaDwU8(1),
			xaDwU8(1),
			xaDwU8(0),
			xaDwU8(0),
			xaDwU8(0),
			xaDwU8(1),
			xaDwU8(0),
			xaDwU8(0),
			xaDwU8(1),
			xaDwU8(0),
			xaDwLineFiles(files, nil),
		},
	)
	prog := xaBeWasmDwLineSeqs(subs, nil)
	ulen := alWrap((alWrap((6 + alLen(pro))) + alLen(prog)))
	return xaDwJoin([]any{xaDwU32(ulen), xaDwU16(4), xaDwU32(alLen(pro)), pro, prog})
}

// Build WebAssembly DWARF v4 custom sections (`.debug_abbrev`, `.debug_info`, `.debug_line`, `.debug_str`)
// when `-g` (`dbg`) is active; returns `nil` (zero bytes) when `dbg` is `nil`.
// !caps: (!fs-ro !try)
func xaBeWasmDwarfCustoms(funcs any, allNames any, dbgRows any, nimp any, uStart any, uEnd any, remap any, dbg any) any {
	if (dbg == nil) {
		return nil
	} else {
		disp := xaDwDisplay(dbg)
		cdir := alAt(disp, 0)
		usrcs := alAt(disp, 1)
		scan := xaDwScanSources(nth(1, dbg))
		lmap := alAt(scan, 0)
		spans := xaObjWasmCodeSpans(funcs)
		kept := xaBeWasmKeepNames(allNames, 0, remap, nil)
		fnames := xaBeWasmDropN(kept, nimp)
		uset := xaBeWasmDwUserSet(uStart, uEnd, remap, map[any]any{})
		subs := xaBeWasmDwSubs(spans, fnames, dbgRows, uset, lmap, nimp, nil)
		bnds := func() any { if (subs == nil) { return alCons(0, 0) }; return xaBeWasmDwBounds(subs, nth(3, alHead(subs)), 0) }()
		cuLo := alHead(bnds)
		cuSz := alWrap((alTail(bnds) - cuLo))
		st0 := []any{alPut(map[any]any{}, "", 0), []any{xaDwU8(0)}, 1}
		p0 := xaBeWasmDwStr(xaDwProducer(), st0)
		p1 := xaBeWasmDwStr(
			func() any { if pairp(usrcs) { return alHead(usrcs) }; return "<alien>" }(),
			alTail(p0),
		)
		p2 := xaBeWasmDwStr(cdir, alTail(p1))
		sd := xaBeWasmDwSubDies(subs, alTail(p2), nil)
		cuDie := xaDwJoin(
			[]any{
				xaDwU8(1),
				xaDwU32(alHead(p0)),
				xaDwU16(xaDwLang()),
				xaDwU32(alHead(p1)),
				xaDwU32(alHead(p2)),
				xaDwU32(0),
				xaDwU32(cuLo),
				xaDwU32(cuSz),
			},
		)
		body := xaDwJoin(alCons(cuDie, xaAppendFast(alHead(sd), []any{xaDwU8(0)})))
		info := xaDwJoin([]any{xaDwU32(alWrap((7 + alLen(body)))), xaDwU16(4), xaDwU32(0), xaDwU8(4), body})
		abbrev := xaBeWasmDwAbbrev()
		line := xaBeWasmDwLine(subs, usrcs)
		dstr := xaDwJoin(reverse(nth(1, alTail(sd))))
		return []any{
			[]any{".debug_abbrev", abbrev},
			[]any{".debug_info", info},
			[]any{".debug_line", line},
			[]any{".debug_str", dstr},
		}
	}
}

// AIR fixture testing indexed `mchk-skip` firing on same-width RMW and NOT firing on mixed-width accesses.
// local
func xaBeWasmP4MchkFixture() any {
	return []any{
		alSym("air-module"),
		alSym("wasmp4mchk"),
		[]any{
			alSym("func"),
			alSym("rmw_same"),
			[]any{[]any{alSym("p"), alSym("ptr")}, []any{alSym("i"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{
				alSym("attrs"),
				[]any{alSym("effects"), alSym("read"), alSym("write"), alSym("trap")},
				[]any{alSym("caps")},
			},
			[]any{
				alSym("block"),
				alSym("entry"),
				[]any{[]any{alSym("p"), alSym("ptr")}, []any{alSym("i"), alSym("i64")}},
				[]any{
					alSym("="),
					[]any{alSym("x"), alSym("i64")},
					[]any{
						alSym("l.loadx"),
						[]any{alSym("type"), alSym("i64")},
						alSym("p"),
						alSym("i"),
						[]any{alSym("i"), 8},
						[]any{alSym("i"), 16},
					},
				},
				[]any{
					alSym("="),
					[]any{alSym("y"), alSym("i64")},
					[]any{alSym("l.add"), alSym("x"), []any{alSym("i"), 1}},
				},
				[]any{
					alSym("l.storex"),
					[]any{alSym("type"), alSym("i64")},
					alSym("p"),
					alSym("i"),
					[]any{alSym("i"), 8},
					[]any{alSym("i"), 16},
					alSym("y"),
				},
				[]any{alSym("ret"), alSym("y")},
			},
		},
		[]any{
			alSym("func"),
			alSym("rmw_diff"),
			[]any{
				[]any{alSym("p"), alSym("ptr")},
				[]any{alSym("i"), alSym("i64")},
				[]any{alSym("j"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{
				alSym("attrs"),
				[]any{alSym("effects"), alSym("read"), alSym("write"), alSym("trap")},
				[]any{alSym("caps")},
			},
			[]any{
				alSym("block"),
				alSym("entry"),
				[]any{
					[]any{alSym("p"), alSym("ptr")},
					[]any{alSym("i"), alSym("i64")},
					[]any{alSym("j"), alSym("i64")},
				},
				[]any{
					alSym("="),
					[]any{alSym("x"), alSym("i64")},
					[]any{
						alSym("l.loadx"),
						[]any{alSym("type"), alSym("i64")},
						alSym("p"),
						alSym("i"),
						[]any{alSym("i"), 8},
						[]any{alSym("i"), 16},
					},
				},
				[]any{
					alSym("="),
					[]any{alSym("y"), alSym("i64")},
					[]any{alSym("l.add"), alSym("x"), []any{alSym("i"), 1}},
				},
				[]any{
					alSym("l.storex"),
					[]any{alSym("type"), alSym("i64")},
					alSym("p"),
					alSym("j"),
					[]any{alSym("i"), 8},
					[]any{alSym("i"), 16},
					alSym("y"),
				},
				[]any{alSym("ret"), alSym("y")},
			},
		},
		[]any{
			alSym("func"),
			alSym("mix_idx"),
			[]any{[]any{alSym("p"), alSym("ptr")}, []any{alSym("i"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{
				alSym("attrs"),
				[]any{alSym("effects"), alSym("read"), alSym("write"), alSym("trap")},
				[]any{alSym("caps")},
			},
			[]any{
				alSym("block"),
				alSym("entry"),
				[]any{[]any{alSym("p"), alSym("ptr")}, []any{alSym("i"), alSym("i64")}},
				[]any{
					alSym("="),
					[]any{alSym("b"), alSym("i8")},
					[]any{
						alSym("l.loadx"),
						[]any{alSym("type"), alSym("i8")},
						alSym("p"),
						alSym("i"),
						[]any{alSym("i"), 1},
						[]any{alSym("i"), 16},
					},
				},
				[]any{
					alSym("="),
					[]any{alSym("x"), alSym("i64")},
					[]any{alSym("l.zext"), []any{alSym("type"), alSym("i64")}, alSym("b")},
				},
				[]any{
					alSym("l.storex"),
					[]any{alSym("type"), alSym("i64")},
					alSym("p"),
					alSym("i"),
					[]any{alSym("i"), 1},
					[]any{alSym("i"), 16},
					alSym("x"),
				},
				[]any{alSym("ret"), alSym("x")},
			},
		},
		[]any{
			alSym("func"),
			alSym("mix_fix"),
			[]any{[]any{alSym("p"), alSym("ptr")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{
				alSym("attrs"),
				[]any{alSym("effects"), alSym("read"), alSym("write"), alSym("trap")},
				[]any{alSym("caps")},
			},
			[]any{
				alSym("block"),
				alSym("entry"),
				[]any{[]any{alSym("p"), alSym("ptr")}},
				[]any{
					alSym("="),
					[]any{alSym("b"), alSym("i8")},
					[]any{alSym("l.load"), []any{alSym("type"), alSym("i8")}, alSym("p"), []any{alSym("i"), 16}},
				},
				[]any{
					alSym("="),
					[]any{alSym("x"), alSym("i64")},
					[]any{alSym("l.zext"), []any{alSym("type"), alSym("i64")}, alSym("b")},
				},
				[]any{
					alSym("l.store"),
					[]any{alSym("type"), alSym("i64")},
					alSym("p"),
					[]any{alSym("i"), 16},
					alSym("x"),
				},
				[]any{alSym("ret"), alSym("x")},
			},
		},
	}
}

// Count `mchk-skip` entries for AIR function `fn`.
// local
func xaBeWasmP4SkipCnt(fn any) any {
	mc := alPut(map[any]any{}, "nogc", map[any]any{})
	fx_2 := xaBeWasmMkFx(fn, nil, nil, nil, mc)
	sk := alGet(fx_2, "mchk-skip")
	if (sk == nil) {
		return 0
	} else {
		return alLen(sk)
	}
}

// CLI self-test (`alien-compiler --call xa-be-wasm-p4-selftest-cli`) verifying indexed check skip, mixed-width guard,
// and compile-time shadow-stack capacity fail-closed check under `--wasm-compact` and default builds.
// !caps: (!io !try)
func xaBeWasmP4SelftestCli() any {
	parsed := xaAirParseMod(xaBeWasmP4MchkFixture())
	m := func() any { if alTruthy(xaAirErrP(parsed)) { return func() any { panic(alTail(parsed)) }() }; return alTail(parsed) }()
	chk := xaAirVerifyModOpts(m, true)
	fs := func() any { if alTruthy(alHead(chk)) { return xaAirModFuncs(m) }; return func() any { panic(xaAirDrvJoinErrs(nth(1, chk), "")) }() }()
	cSame := xaBeWasmP4SkipCnt(nth(0, fs))
	cDiff := xaBeWasmP4SkipCnt(nth(1, fs))
	cMixi := xaBeWasmP4SkipCnt(nth(2, fs))
	cMixf := xaBeWasmP4SkipCnt(nth(3, fs))
	mcCmp := alPut(map[any]any{}, "wo", alPut(map[any]any{}, "compact", true))
	mcDef := alPut(map[any]any{}, "wo", map[any]any{})
	_1 := func() any { if ((cSame == 1) && (cDiff == 0) && (cMixi == 0) && (cMixf == 0)) { return true }; return func() any { panic(alCat("p4 mchk-skip mismatch: ", formatSexp([]any{cSame, cDiff, cMixi, cMixf}))) }() }()
	_2 := xaBeWasmQCheckCap(16, mcCmp)
	_3 := xaBeWasmQCheckCap(20000, mcDef)
	rCmp := xaTry(
		func() any {
			return xaBeWasmQCheckCap(20000, mcCmp)
		},
	)
	rDef := xaTry(
		func() any {
			return xaBeWasmQCheckCap(150000, mcDef)
		},
	)
	if (alEq(alAt(rCmp, 0), alSym("err")) && alEq(alAt(rDef, 0), alSym("err"))) {
		print("[PASS] wasm p4 mchk-skip + mixed-width + shadow-cap self-test")
		return 0
	} else {
		panic(alCat("p4 shadow-cap guard did not fail closed: ", formatSexp([]any{rCmp, rDef})))
	}
}

// Verify a 0-param non-handler 1-inst compare-and-branch block `(= (c b1) (op (var lhs) (imm-i imm))) ; (br c ok err)`.
// local
func xaBeWasmGdAdtCmpBrP(blk any, op any, lhs any, imm any, ok any, err any, uc any) any {
	if ((blk == nil) ||
		pairp(xaAirBlkParams(blk)) ||
		alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(blk), "handler")) ||
		(!(xaAirVNinsts(xaAirBlkInsts(blk)) == 1))) {
		return nil
	} else {
		i0 := xaAirVInstAt(xaAirBlkInsts(blk), 0)
		c := xaBeWasmGdDst(i0)
		a0 := xaAirInstArgs(i0)
		tm := xaAirBlkTerm(blk)
		ta := func() any { if ((!(tm == nil)) && alEqual(alStr(xaAirTermOp(tm)), "br")) { return xaAirTermArgs(tm) }; return nil }()
		return alAnd(
			c,
			func() any {
				return (alEqual(alGet(uc, c), 1) &&
					alEqual(alStr(xaAirInstOp(i0)), op) &&
					(xaListLen(a0) == 2) &&
					alEq(xaAirVOpTag(nth(0, a0)), alSym("var")) &&
					alEqual(xaAirVOpArg1(nth(0, a0)), lhs) &&
					alEq(xaAirVOpTag(nth(1, a0)), alSym("imm-i")) &&
					alEqual(xaAirVOpArg1(nth(1, a0)), imm) &&
					(xaListLen(ta) == 3) &&
					alEq(xaAirVOpTag(nth(0, ta)), alSym("var")) &&
					alEqual(xaAirVOpArg1(nth(0, ta)), c) &&
					alEqual(nth(1, nth(1, ta)), ok) &&
					(nth(2, nth(1, ta)) == nil) &&
					alEqual(nth(1, nth(2, ta)), err) &&
					(nth(2, nth(2, ta)) == nil))
			},
		)
	}
}

// Verify a 0-param non-handler 3-inst BigInt compare block (`call.rt rnm a0 a1; l.val.bits; l.ne 7; br ok err`).
// local
func xaBeWasmGdAdtRtBrP(blk any, rnm any, a0 any, a1 any, ok any, err any, uc any) any {
	if ((blk == nil) ||
		pairp(xaAirBlkParams(blk)) ||
		alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(blk), "handler")) ||
		(!(xaAirVNinsts(xaAirBlkInsts(blk)) == 3))) {
		return nil
	} else {
		is := xaAirBlkInsts(blk)
		i0 := xaAirVInstAt(is, 0)
		i1 := xaAirVInstAt(is, 1)
		i2 := xaAirVInstAt(is, 2)
		r := xaBeWasmGdDst(i0)
		w := xaBeWasmGdDst(i1)
		c := xaBeWasmGdDst(i2)
		g0 := xaAirInstArgs(i0)
		g1 := xaAirInstArgs(i1)
		g2 := xaAirInstArgs(i2)
		tm := xaAirBlkTerm(blk)
		ta := func() any { if ((!(tm == nil)) && alEqual(alStr(xaAirTermOp(tm)), "br")) { return xaAirTermArgs(tm) }; return nil }()
		return alAnd(
			r,
			func() any {
				return alAnd(
					w,
					func() any {
						return alAnd(
							c,
							func() any {
								return (alEqual(alGet(uc, r), 1) &&
									alEqual(alGet(uc, w), 1) &&
									alEqual(alGet(uc, c), 1) &&
									alEqual(alStr(xaAirInstOp(i0)), "call.rt") &&
									(xaListLen(g0) == 3) &&
									alEq(xaAirVOpTag(nth(0, g0)), alSym("imm-sym")) &&
									alEqual(alStr(xaAirVOpArg1(nth(0, g0))), rnm) &&
									alEq(xaAirVOpTag(nth(1, g0)), alSym("var")) &&
									alEqual(xaAirVOpArg1(nth(1, g0)), a0) &&
									alEq(xaAirVOpTag(nth(2, g0)), alSym("var")) &&
									alEqual(xaAirVOpArg1(nth(2, g0)), a1) &&
									alEqual(alStr(xaAirInstOp(i1)), "l.val.bits") &&
									(xaListLen(g1) == 1) &&
									alEq(xaAirVOpTag(alHead(g1)), alSym("var")) &&
									alEqual(xaAirVOpArg1(alHead(g1)), r) &&
									alEqual(alStr(xaAirInstOp(i2)), "l.ne") &&
									(xaListLen(g2) == 2) &&
									alEq(xaAirVOpTag(nth(0, g2)), alSym("var")) &&
									alEqual(xaAirVOpArg1(nth(0, g2)), w) &&
									alEq(xaAirVOpTag(nth(1, g2)), alSym("imm-i")) &&
									alEqual(xaAirVOpArg1(nth(1, g2)), 7) &&
									(xaListLen(ta) == 3) &&
									alEq(xaAirVOpTag(nth(0, ta)), alSym("var")) &&
									alEqual(xaAirVOpArg1(nth(0, ta)), c) &&
									alEqual(nth(1, nth(1, ta)), ok) &&
									(nth(2, nth(1, ta)) == nil) &&
									alEqual(nth(1, nth(2, ta)), err) &&
									(nth(2, nth(2, ta)) == nil))
							},
						)
					},
				)
			},
		)
	}
}

// Verify upper-bound tail `b14 -> {b15, blt} -> {ok, err}` of the ADT slow BigInt range check.
// local
func xaBeWasmGdAdtHiOkP(b14 any, tv any, hi_w any, ok any, err any, bmap any, uc any) any {
	if ((b14 == nil) ||
		pairp(xaAirBlkParams(b14)) ||
		alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(b14), "handler")) ||
		(!(xaAirVNinsts(xaAirBlkInsts(b14)) == 4))) {
		return nil
	} else {
		is := xaAirBlkInsts(b14)
		n0 := xaAirVInstAt(is, 0)
		n1 := xaAirVInstAt(is, 1)
		n2 := xaAirVInstAt(is, 2)
		n3 := xaAirVInstAt(is, 3)
		v21 := xaBeWasmGdDst(n0)
		w14 := xaBeWasmGdDst(n1)
		t14 := xaBeWasmGdDst(n2)
		c14 := xaBeWasmGdDst(n3)
		a0 := xaAirInstArgs(n0)
		a1 := xaAirInstArgs(n1)
		a2 := xaAirInstArgs(n2)
		a3 := xaAirInstArgs(n3)
		tm := xaAirBlkTerm(b14)
		ta := func() any { if ((!(tm == nil)) && alEqual(alStr(xaAirTermOp(tm)), "br")) { return xaAirTermArgs(tm) }; return nil }()
		return alAnd(
			v21,
			func() any {
				return alAnd(
					w14,
					func() any {
						return alAnd(
							t14,
							func() any {
								return alAnd(
									c14,
									func() any {
										return alAnd(
											alEqual(alGet(uc, v21), 1),
											func() any {
												return alAnd(
													alEqual(alGet(uc, w14), 2),
													func() any {
														return alAnd(
															alEqual(alGet(uc, t14), 1),
															func() any {
																return alAnd(
																	alEqual(alGet(uc, c14), 1),
																	func() any {
																		return alAnd(
																			alEqual(alStr(xaAirInstOp(n0)), "h.const"),
																			func() any {
																				return alAnd(
																					(xaListLen(a0) == 1),
																					func() any {
																						return alAnd(
																							alEq(xaAirVOpTag(alHead(a0)), alSym("imm-i")),
																							func() any {
																								return alAnd(
																									alEqual(xaAirVOpArg1(alHead(a0)), alShr(hi_w, 3)),
																									func() any {
																										return alAnd(
																											alEqual(alStr(xaAirInstOp(n1)), "l.val.bits"),
																											func() any {
																												return alAnd(
																													(xaListLen(a1) == 1),
																													func() any {
																														return alAnd(
																															alEq(xaAirVOpTag(alHead(a1)), alSym("var")),
																															func() any {
																																return alAnd(
																																	alEqual(xaAirVOpArg1(alHead(a1)), tv),
																																	func() any {
																																		return alAnd(
																																			alEqual(alStr(xaAirInstOp(n2)), "l.and"),
																																			func() any {
																																				return alAnd(
																																					(xaListLen(a2) == 2),
																																					func() any {
																																						return alAnd(
																																							alEq(xaAirVOpTag(nth(0, a2)), alSym("var")),
																																							func() any {
																																								return alAnd(
																																									alEqual(xaAirVOpArg1(nth(0, a2)), w14),
																																									func() any {
																																										return alAnd(
																																											alEq(xaAirVOpTag(nth(1, a2)), alSym("imm-i")),
																																											func() any {
																																												return alAnd(
																																													alEqual(xaAirVOpArg1(nth(1, a2)), 7),
																																													func() any {
																																														return alAnd(
																																															alEqual(alStr(xaAirInstOp(n3)), "l.eq"),
																																															func() any {
																																																return alAnd(
																																																	(xaListLen(a3) == 2),
																																																	func() any {
																																																		return alAnd(
																																																			alEq(xaAirVOpTag(nth(0, a3)), alSym("var")),
																																																			func() any {
																																																				return alAnd(
																																																					alEqual(xaAirVOpArg1(nth(0, a3)), t14),
																																																					func() any {
																																																						return alAnd(
																																																							alEq(xaAirVOpTag(nth(1, a3)), alSym("imm-i")),
																																																							func() any {
																																																								return alAnd(
																																																									alEqual(xaAirVOpArg1(nth(1, a3)), 0),
																																																									func() any {
																																																										return alAnd(
																																																											(xaListLen(ta) == 3),
																																																											func() any {
																																																												return alAnd(
																																																													alEq(xaAirVOpTag(nth(0, ta)), alSym("var")),
																																																													func() any {
																																																														return alAnd(
																																																															alEqual(xaAirVOpArg1(nth(0, ta)), c14),
																																																															func() any {
																																																																return alAnd(
																																																																	(nth(2, nth(1, ta)) == nil),
																																																																	func() any {
																																																																		return alAnd(
																																																																			(nth(2, nth(2, ta)) == nil),
																																																																			func() any {
																																																																				return alAnd(
																																																																					xaBeWasmGdAdtCmpBrP(alGet(bmap, nth(1, nth(1, ta))), "l.lt", w14, hi_w, ok, err, uc),
																																																																					func() any {
																																																																						return xaBeWasmGdAdtRtBrP(alGet(bmap, nth(1, nth(2, ta))), "rt_b_lt", tv, v21, ok, err, uc)
																																																																					},
																																																																				)
																																																																			},
																																																																		)
																																																																	},
																																																																)
																																																															},
																																																														)
																																																													},
																																																												)
																																																											},
																																																										)
																																																									},
																																																								)
																																																							},
																																																						)
																																																					},
																																																				)
																																																			},
																																																		)
																																																	},
																																																)
																																															},
																																														)
																																													},
																																												)
																																											},
																																										)
																																									},
																																								)
																																							},
																																						)
																																					},
																																				)
																																			},
																																		)
																																	},
																																)
																															},
																														)
																													},
																												)
																											},
																										)
																									},
																								)
																							},
																						)
																					},
																				)
																			},
																		)
																	},
																)
															},
														)
													},
												)
											},
										)
									},
								)
							},
						)
					},
				)
			},
		)
	}
}

// Verify every block, operand, truth conversion, and use-count in the ADT slow BigInt range check
// (`b_big -> b_j -> b_a13 -> {b12, bge} -> b14 -> {b15, blt}`) so tag-6 BigInts are provably rejected.
func xaBeWasmGdAdtSlowOkP(b_big any, b_j any, bj_nm any, tv any, tb any, ta any, ct0 any, lo_w any, hi_w any, ok any, err any, bmap any, uc any) any {
	if ((b_big == nil) ||
		(b_j == nil) ||
		pairp(xaAirBlkParams(b_big)) ||
		alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(b_big), "handler")) ||
		alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(b_j), "handler")) ||
		(!(xaAirVNinsts(xaAirBlkInsts(b_big)) == 1)) ||
		(!(xaListLen(xaAirBlkParams(b_j)) == 1)) ||
		(!(xaAirVNinsts(xaAirBlkInsts(b_j)) == 0))) {
		return nil
	} else {
		j0 := xaAirVInstAt(xaAirBlkInsts(b_big), 0)
		j0d := xaBeWasmGdDst(j0)
		ja0 := xaAirInstArgs(j0)
		jp := alHead(alHead(xaAirBlkParams(b_j)))
		tm1 := xaAirBlkTerm(b_big)
		tm2 := xaAirBlkTerm(b_j)
		t2a := func() any { if ((!(tm2 == nil)) && alEqual(alStr(xaAirTermOp(tm2)), "br")) { return xaAirTermArgs(tm2) }; return nil }()
		tm2Ok := (alEqual(alGet(uc, jp), 1) &&
			(xaListLen(t2a) == 3) &&
			alEq(xaAirVOpTag(nth(0, t2a)), alSym("var")) &&
			alEqual(xaAirVOpArg1(nth(0, t2a)), jp) &&
			(nth(2, nth(1, t2a)) == nil) &&
			alEqual(nth(1, nth(2, t2a)), err) &&
			(nth(2, nth(2, t2a)) == nil))
		a13Nm := func() any { if alTruthy(tm2Ok) { return nth(1, nth(1, t2a)) }; return nil }()
		tm1Op := func() any { if (tm1 == nil) { return "" }; return alStr(xaAirTermOp(tm1)) }()
		t1a := func() any { if (tm1 == nil) { return nil }; return xaAirTermArgs(tm1) }()
		tm1Ok := alAnd(
			j0d,
			func() any {
				return (alEqual(alGet(uc, j0d), 1) &&
					((alEqual(tm1Op, "jump") &&
							(xaListLen(t1a) == 1) &&
							alEq(alHead(alHead(t1a)), alSym("blk-ref")) &&
							alEqual(nth(1, alHead(t1a)), bj_nm) &&
							(xaListLen(nth(2, alHead(t1a))) == 1) &&
							alEq(xaAirVOpTag(alHead(nth(2, alHead(t1a)))), alSym("var")) &&
							alEqual(xaAirVOpArg1(alHead(nth(2, alHead(t1a)))), j0d)) ||
						(alEqual(tm1Op, "br") &&
							(xaListLen(t1a) == 3) &&
							alEq(xaAirVOpTag(nth(0, t1a)), alSym("var")) &&
							alEqual(xaAirVOpArg1(nth(0, t1a)), j0d) &&
							alEqual(nth(1, nth(1, t1a)), a13Nm) &&
							(nth(2, nth(1, t1a)) == nil) &&
							alEqual(nth(1, nth(2, t1a)), err) &&
							(nth(2, nth(2, t1a)) == nil))))
			},
		)
		b_a13 := func() any {
			if (alTruthy(tm1Ok) &&
				alTruthy(tm2Ok) &&
				alEqual(alStr(xaAirInstOp(j0)), "l.eq") &&
				(xaListLen(ja0) == 2) &&
				alEq(xaAirVOpTag(nth(0, ja0)), alSym("var")) &&
				alEqual(xaAirVOpArg1(nth(0, ja0)), ta) &&
				alEq(xaAirVOpTag(nth(1, ja0)), alSym("imm-i")) &&
				alEqual(xaAirVOpArg1(nth(1, ja0)), 6)) {
				return alGet(bmap, a13Nm)
			} else {
				return nil
			}
		}()
		if ((!(b_a13 == nil)) &&
			(xaAirBlkParams(b_a13) == nil) &&
			(!(alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(b_a13), "handler")))) &&
			(xaAirVNinsts(xaAirBlkInsts(b_a13)) == 1)) {
			k0 := xaAirVInstAt(xaAirBlkInsts(b_a13), 0)
			v19 := xaBeWasmGdDst(k0)
			ka0 := xaAirInstArgs(k0)
			tm3 := xaAirBlkTerm(b_a13)
			t3a := func() any { if ((!(tm3 == nil)) && alEqual(alStr(xaAirTermOp(tm3)), "br")) { return xaAirTermArgs(tm3) }; return nil }()
			if (alTruthy(v19) &&
				alEqual(alGet(uc, v19), 1) &&
				alEqual(alStr(xaAirInstOp(k0)), "h.const") &&
				(xaListLen(ka0) == 1) &&
				alEq(xaAirVOpTag(alHead(ka0)), alSym("imm-i")) &&
				alEqual(xaAirVOpArg1(alHead(ka0)), alShr(lo_w, 3)) &&
				(xaListLen(t3a) == 3) &&
				alEq(xaAirVOpTag(nth(0, t3a)), alSym("var")) &&
				alEqual(xaAirVOpArg1(nth(0, t3a)), ct0) &&
				(nth(2, nth(1, t3a)) == nil) &&
				(nth(2, nth(2, t3a)) == nil)) {
				b12 := alGet(bmap, nth(1, nth(1, t3a)))
				bge := alGet(bmap, nth(1, nth(2, t3a)))
				t12 := func() any {
					if ((!(b12 == nil)) &&
						(!(xaAirBlkTerm(b12) == nil)) &&
						alEqual(alStr(xaAirTermOp(xaAirBlkTerm(b12))), "br")) {
						return xaAirTermArgs(xaAirBlkTerm(b12))
					} else {
						return nil
					}
				}()
				b14Nm := func() any { if (xaListLen(t12) == 3) { return nth(1, nth(1, t12)) }; return nil }()
				return alAnd(
					(!(b14Nm == nil)),
					func() any {
						return alAnd(
							xaBeWasmGdAdtCmpBrP(b12, "l.ge", tb, lo_w, b14Nm, err, uc),
							func() any {
								return alAnd(
									xaBeWasmGdAdtRtBrP(bge, "rt_b_ge", tv, v19, b14Nm, err, uc),
									func() any {
										return xaBeWasmGdAdtHiOkP(alGet(bmap, b14Nm), tv, hi_w, ok, err, bmap, uc)
									},
								)
							},
						)
					},
				)
			} else {
				return nil
			}
		} else {
			return nil
		}
	}
}

// Increment incoming edge counts in `m` for every `(blk-ref tgt ...)` operand in terminator args `ops`.
// local
func xaBeWasmGdPredOps(ops any, m any) any {
	if (ops == nil) {
		return m
	} else {
		x := alHead(ops)
		if (pairp(x) && alEq(alHead(x), alSym("blk-ref"))) {
			tn := nth(1, x)
			c := alGet(m, tn)
			return xaBeWasmGdPredOps(
				alTail(ops),
				alPut(m, tn, func() any { if (c == nil) { return 1 }; return alWrap((c + 1)) }()),
			)
		} else if (pairp(x) &&
			alEq(alHead(x), alSym("sw-arm")) &&
			pairp(nth(2, x)) &&
			alEq(alHead(nth(2, x)), alSym("blk-ref"))) {
			tn := nth(1, nth(2, x))
			c := alGet(m, tn)
			return xaBeWasmGdPredOps(
				alTail(ops),
				alPut(m, tn, func() any { if (c == nil) { return 1 }; return alWrap((c + 1)) }()),
			)
		} else {
			return xaBeWasmGdPredOps(alTail(ops), m)
		}
	}
}

// Count incoming terminator edge references for every block across `blks[bi..nb-1]`.
func xaBeWasmGdPredCounts(blks any, bi any, nb any, m any) any {
	if (bi >= nb) {
		return m
	} else {
		tm := xaAirBlkTerm(xaAirVBlkAt(blks, bi))
		return xaBeWasmGdPredCounts(
			blks,
			alWrap((bi + 1)),
			nb,
			func() any { if (tm == nil) { return m }; return xaBeWasmGdPredOps(xaAirTermArgs(tm), m) }(),
		)
	}
}

// Match a 0-param 1-inst non-handler jump block `(= (r val) (l.load (type val) v (i off))) ; (jump j r)` with `uc[r]==1`.
func xaBeWasmDmLoadJump(blk any, uc any) any {
	if ((blk == nil) ||
		pairp(xaAirBlkParams(blk)) ||
		alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(blk), "handler")) ||
		(!(xaAirVNinsts(xaAirBlkInsts(blk)) == 1))) {
		return nil
	} else {
		i0 := xaAirVInstAt(xaAirBlkInsts(blk), 0)
		dn := xaBeWasmGdDst(i0)
		a0 := xaAirInstArgs(i0)
		tm := xaAirBlkTerm(blk)
		ta := func() any { if ((!(tm == nil)) && alEqual(alStr(xaAirTermOp(tm)), "jump")) { return xaAirTermArgs(tm) }; return nil }()
		if (alTruthy(dn) &&
			alEqual(alGet(uc, dn), 1) &&
			alEqual(alStr(xaAirInstOp(i0)), "l.load") &&
			(xaListLen(a0) == 3) &&
			alEqual(xaAirVOpArg1(nth(0, a0)), "val") &&
			alEq(xaAirVOpTag(nth(1, a0)), alSym("var")) &&
			alEq(xaAirVOpTag(nth(2, a0)), alSym("imm-i")) &&
			(xaListLen(ta) == 1) &&
			alEq(alHead(alHead(ta)), alSym("blk-ref")) &&
			(xaListLen(nth(2, alHead(ta))) == 1) &&
			alEq(xaAirVOpTag(alHead(nth(2, alHead(ta)))), alSym("var")) &&
			alEqual(xaAirVOpArg1(alHead(nth(2, alHead(ta)))), dn)) {
			return []any{xaAirVOpArg1(nth(1, a0)), xaAirVOpArg1(nth(2, a0)), nth(1, alHead(ta))}
		} else {
			return nil
		}
	}
}

// Match a 0-param 1-inst non-handler jump block `(= (r val) (call.rt (sym rnm) args...)) ; (jump j r [(i 0)])` with `uc[r]==1`.
func xaBeWasmDmRtJump(blk any, uc any) any {
	if ((blk == nil) ||
		pairp(xaAirBlkParams(blk)) ||
		alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(blk), "handler")) ||
		(!(xaAirVNinsts(xaAirBlkInsts(blk)) == 1))) {
		return nil
	} else {
		i0 := xaAirVInstAt(xaAirBlkInsts(blk), 0)
		dn := xaBeWasmGdDst(i0)
		a0 := xaAirInstArgs(i0)
		tm := xaAirBlkTerm(blk)
		ta := func() any { if ((!(tm == nil)) && alEqual(alStr(xaAirTermOp(tm)), "jump")) { return xaAirTermArgs(tm) }; return nil }()
		ja := func() any { if ((xaListLen(ta) == 1) && alEq(alHead(alHead(ta)), alSym("blk-ref"))) { return nth(2, alHead(ta)) }; return nil }()
		ex := func() any { if pairp(ja) { return alTail(ja) }; return nil }()
		if (alTruthy(dn) &&
			alEqual(alGet(uc, dn), 1) &&
			alEqual(alStr(xaAirInstOp(i0)), "call.rt") &&
			pairp(a0) &&
			alEq(xaAirVOpTag(alHead(a0)), alSym("imm-sym")) &&
			pairp(ja) &&
			alEq(xaAirVOpTag(alHead(ja)), alSym("var")) &&
			alEqual(xaAirVOpArg1(alHead(ja)), dn) &&
			((ex == nil) ||
				((alTail(ex) == nil) &&
					alEq(xaAirVOpTag(alHead(ex)), alSym("imm-i")) &&
					alEqual(xaAirVOpArg1(alHead(ex)), 0)))) {
			return []any{alStr(xaAirVOpArg1(alHead(a0))), alTail(a0), nth(1, alHead(ta)), ex}
		} else {
			return nil
		}
	}
}

// Match a 0-param non-handler 1-inst `l.eq` branch block `(= (c b1) (l.eq (var lhs) (imm-i imm))) ; (br c t f)` with `uc[c]==1`.
// local
func xaBeWasmDmEqBr(blk any, lhs any, imm any, uc any) any {
	if ((blk == nil) ||
		pairp(xaAirBlkParams(blk)) ||
		alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(blk), "handler")) ||
		(!(xaAirVNinsts(xaAirBlkInsts(blk)) == 1))) {
		return nil
	} else {
		i0 := xaAirVInstAt(xaAirBlkInsts(blk), 0)
		c := xaBeWasmGdDst(i0)
		a0 := xaAirInstArgs(i0)
		tm := xaAirBlkTerm(blk)
		ta := func() any { if ((!(tm == nil)) && alEqual(alStr(xaAirTermOp(tm)), "br")) { return xaAirTermArgs(tm) }; return nil }()
		if (alTruthy(c) &&
			alEqual(alGet(uc, c), 1) &&
			alEqual(alStr(xaAirInstOp(i0)), "l.eq") &&
			(xaListLen(a0) == 2) &&
			alEq(xaAirVOpTag(nth(0, a0)), alSym("var")) &&
			alEqual(xaAirVOpArg1(nth(0, a0)), lhs) &&
			alEq(xaAirVOpTag(nth(1, a0)), alSym("imm-i")) &&
			((imm == nil) || alEqual(xaAirVOpArg1(nth(1, a0)), imm)) &&
			(xaListLen(ta) == 3) &&
			alEq(xaAirVOpTag(nth(0, ta)), alSym("var")) &&
			alEqual(xaAirVOpArg1(nth(0, ta)), c) &&
			(nth(2, nth(1, ta)) == nil) &&
			(nth(2, nth(2, ta)) == nil)) {
			return []any{xaAirVOpArg1(nth(1, a0)), nth(1, nth(1, ta)), nth(1, nth(2, ta))}
		} else {
			return nil
		}
	}
}

// Match a 2-arm 1-field ADT dispatch starting at `b` with zero escaping defs and single-predecessor `bt`.
// Returns `(list v-op vlen-op t0-imm t1-imm ma-str mf-str arm0 arm1)` or nil.
// local
func xaBeWasmGdMatch2Check(is any, ni any, ta any, entry any, bmap any, uc any, inCnt any) any {
	if ((ni < 2) ||
		(!(xaListLen(ta) == 3)) ||
		(!(alEq(xaAirVOpTag(nth(0, ta)), alSym("var")))) ||
		(!(nth(2, nth(1, ta)) == nil)) ||
		(!(nth(2, nth(2, ta)) == nil))) {
		return nil
	} else {
		i0 := xaAirVInstAt(is, alWrap((ni - 2)))
		i1 := xaAirVInstAt(is, alWrap((ni - 1)))
		lb := xaBeWasmGdDst(i0)
		c0 := xaBeWasmGdDst(i1)
		a0 := xaAirInstArgs(i0)
		a1 := xaAirInstArgs(i1)
		rt0Nm := nth(1, nth(1, ta))
		errNm := nth(1, nth(2, ta))
		rt0 := xaBeWasmDmRtJump(alGet(bmap, rt0Nm), uc)
		mf := xaBeWasmGdErrStr(alGet(bmap, errNm))
		btNm := func() any { if (rt0 == nil) { return nil }; return nth(2, rt0) }()
		bt := func() any {
			if (alTruthy(lb) &&
				alTruthy(c0) &&
				alTruthy(rt0) &&
				alTruthy(mf) &&
				alEqual(alGet(uc, lb), 3) &&
				alEqual(alGet(uc, c0), 1) &&
				alEqual(alStr(xaAirInstOp(i0)), "l.val.bits") &&
				(xaListLen(a0) == 1) &&
				alEq(xaAirVOpTag(alHead(a0)), alSym("var")) &&
				alEqual(alStr(xaAirInstOp(i1)), "l.ge") &&
				(xaListLen(a1) == 2) &&
				alEq(xaAirVOpTag(nth(0, a1)), alSym("var")) &&
				alEqual(xaAirVOpArg1(nth(0, a1)), lb) &&
				alEq(xaAirVOpTag(nth(1, a1)), alSym("imm-i")) &&
				alEqual(xaAirVOpArg1(nth(1, a1)), 8) &&
				alEqual(xaAirVOpArg1(nth(0, ta)), c0) &&
				alEqual(nth(0, rt0), "rt_wasm_vref0") &&
				(xaListLen(nth(1, rt0)) == 1) &&
				alEq(xaAirVOpTag(alHead(nth(1, rt0))), alSym("var")) &&
				(nth(3, rt0) == nil) &&
				(!(alEqual(btNm, entry))) &&
				alEqual(alGet(inCnt, btNm), 1)) {
				return alGet(bmap, btNm)
			} else {
				return nil
			}
		}()
		if ((!(bt == nil)) &&
			(!(alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(bt), "handler")))) &&
			(xaListLen(xaAirBlkParams(bt)) == 1) &&
			(xaAirVNinsts(xaAirBlkInsts(bt)) == 2) &&
			(!(xaAirBlkTerm(bt) == nil)) &&
			alEqual(alStr(xaAirTermOp(xaAirBlkTerm(bt))), "br")) {
			tp := alHead(alHead(xaAirBlkParams(bt)))
			tis := xaAirBlkInsts(bt)
			tta := xaAirTermArgs(xaAirBlkTerm(bt))
			t0 := xaAirVInstAt(tis, 0)
			t1 := xaAirVInstAt(tis, 1)
			eb := xaBeWasmGdDst(t0)
			ce0 := xaBeWasmGdDst(t1)
			ta0 := xaAirInstArgs(t0)
			ta1 := xaAirInstArgs(t1)
			btOk := alAnd(
				eb,
				func() any {
					return alAnd(
						ce0,
						func() any {
							return (alEqual(alGet(uc, tp), 1) &&
								alEqual(alGet(uc, eb), 2) &&
								alEqual(alGet(uc, ce0), 1) &&
								alEqual(alStr(xaAirInstOp(t0)), "l.val.bits") &&
								(xaListLen(ta0) == 1) &&
								alEq(xaAirVOpTag(alHead(ta0)), alSym("var")) &&
								alEqual(xaAirVOpArg1(alHead(ta0)), tp) &&
								alEqual(alStr(xaAirInstOp(t1)), "l.eq") &&
								(xaListLen(ta1) == 2) &&
								alEq(xaAirVOpTag(nth(0, ta1)), alSym("var")) &&
								alEqual(xaAirVOpArg1(nth(0, ta1)), eb) &&
								alEq(xaAirVOpTag(nth(1, ta1)), alSym("imm-i")) &&
								(xaListLen(tta) == 3) &&
								alEq(xaAirVOpTag(nth(0, tta)), alSym("var")) &&
								alEqual(xaAirVOpArg1(nth(0, tta)), ce0) &&
								(nth(2, nth(1, tta)) == nil) &&
								(nth(2, nth(2, tta)) == nil))
						},
					)
				},
			)
			ch0Nm := func() any { if alTruthy(btOk) { return nth(1, nth(1, tta)) }; return nil }()
			cx1Nm := func() any { if alTruthy(btOk) { return nth(1, nth(2, tta)) }; return nil }()
			mCh0 := func() any { if alTruthy(btOk) { return xaBeWasmDmEqBr(alGet(bmap, ch0Nm), lb, 16, uc) }; return nil }()
			mCx1 := func() any { if (!(mCh0 == nil)) { return xaBeWasmDmEqBr(alGet(bmap, cx1Nm), eb, nil, uc) }; return nil }()
			ch1Nm := func() any { if ((!(mCx1 == nil)) && alEqual(nth(2, mCx1), errNm)) { return nth(1, mCx1) }; return nil }()
			mCh1 := func() any { if (ch1Nm == nil) { return nil }; return xaBeWasmDmEqBr(alGet(bmap, ch1Nm), lb, 16, uc) }()
			ma0 := func() any { if (mCh0 == nil) { return nil }; return xaBeWasmGdErrStr(alGet(bmap, nth(2, mCh0))) }()
			ma1 := func() any { if (mCh1 == nil) { return nil }; return xaBeWasmGdErrStr(alGet(bmap, nth(2, mCh1))) }()
			if (alTruthy(ma0) && alEqual(ma1, ma0)) {
				arm0 := nth(1, mCh0)
				arm1 := nth(1, mCh1)
				if (alEqual(arm0, rt0Nm) ||
					alEqual(arm0, btNm) ||
					alEqual(arm0, ch0Nm) ||
					alEqual(arm0, cx1Nm) ||
					alEqual(arm0, ch1Nm) ||
					alEqual(arm1, rt0Nm) ||
					alEqual(arm1, btNm) ||
					alEqual(arm1, ch0Nm) ||
					alEqual(arm1, cx1Nm) ||
					alEqual(arm1, ch1Nm)) {
					return nil
				} else {
					return []any{
						alHead(nth(1, rt0)),
						alHead(a0),
						xaAirVOpArg1(nth(1, ta1)),
						nth(0, mCx1),
						ma0,
						mf,
						arm0,
						arm1,
					}
				}
			} else {
				return nil
			}
		} else {
			return nil
		}
	}
}

// Collapse 2-arm 1-field ADT `match` (`l.val.bits vlen; l.ge 8 -> rt_wasm_vref0 -> ==t0/==16 | ==t1/==16`)
// into one `rt_wasm_match_adt2` call across `blks[bi..nb-1]`.
func xaBeWasmGdMatch2Blks(blks any, bi any, nb any, entry any, bmap any, uc any, inCnt any, vt any, nid any, acc any) any {
	if (bi >= nb) {
		return []any{xaAirListToVec(reverse(acc)), vt, nid}
	} else {
		b := xaAirVBlkAt(blks, bi)
		is := xaAirBlkInsts(b)
		ni := xaAirVNinsts(is)
		tm := xaAirBlkTerm(b)
		ta := func() any { if ((!(tm == nil)) && alEqual(alStr(xaAirTermOp(tm)), "br")) { return xaAirTermArgs(tm) }; return nil }()
		m2 := func() any { if (ta == nil) { return nil }; return xaBeWasmGdMatch2Check(is, ni, ta, entry, bmap, uc, inCnt) }()
		if (m2 == nil) {
			return xaBeWasmGdMatch2Blks(
				blks,
				alWrap((bi + 1)),
				nb,
				entry,
				bmap,
				uc,
				inCnt,
				vt,
				nid,
				alCons(b, acc),
			)
		} else {
			tsrc := xaAirTermSrc(tm)
			vma := alCat("__wm2a_", alStr(nid))
			vmf := alCat("__wm2f_", alStr(nid))
			vr := alCat("__wm2r_", alStr(nid))
			vc := alCat("__wm2c_", alStr(nid))
			p0 := xaBeWasmGdPrefixRev(is, 0, alWrap((ni - 2)), nil)
			p1 := alCons(xaAirMkInst(
				[]any{[]any{vc, "b1"}},
				"l.ne",
				[]any{[]any{alSym("var"), vr}, []any{alSym("imm-i"), 0}},
				nil,
				tsrc,
				nil,
			), alCons(xaAirMkInst(
				[]any{[]any{vr, "i64"}},
				"call.rt",
				[]any{
					[]any{alSym("imm-sym"), "rt_wasm_match_adt2"},
					nth(0, m2),
					nth(1, m2),
					[]any{alSym("imm-i"), nth(2, m2)},
					[]any{alSym("imm-i"), nth(3, m2)},
					[]any{alSym("var"), vma},
					[]any{alSym("var"), vmf},
				},
				nil,
				tsrc,
				nil,
			), alCons(xaAirMkInst(
				[]any{[]any{vmf, "val"}},
				"h.const",
				[]any{[]any{alSym("imm-data"), nth(5, m2)}},
				nil,
				tsrc,
				nil,
			), alCons(xaAirMkInst(
				[]any{[]any{vma, "val"}},
				"h.const",
				[]any{[]any{alSym("imm-data"), nth(4, m2)}},
				nil,
				tsrc,
				nil,
			), p0))))
			vt1 := alPut(alPut(alPut(alPut(vt, vma, []any{vma, "val", nil}), vmf, []any{vmf, "val", nil}), vr, []any{vr, "i64", nil}), vc, []any{vc, "b1", nil})
			return xaBeWasmGdMatch2Blks(
				blks,
				alWrap((bi + 1)),
				nb,
				entry,
				bmap,
				uc,
				inCnt,
				vt1,
				alWrap((nid + 1)),
				alCons(xaAirMkBlk(
					xaAirBlkId(b),
					xaAirBlkName(b),
					xaAirBlkParams(b),
					xaAirListToVec(reverse(p1)),
					xaAirMkTerm(
						"br",
						[]any{
							[]any{alSym("var"), vc},
							[]any{alSym("blk-ref"), nth(6, m2), nil},
							[]any{alSym("blk-ref"), nth(7, m2), nil},
						},
						tsrc,
						nil,
					),
					xaAirBlkAttrs(b),
				), acc),
			)
		}
	}
}

// Scan `insts[i..n-1]` collecting `h.const (i k)` (`icm`), `l.load -5` (`hdrm`), `l.and 248` (`subm`),
// `l.eq 104` (`s104m`), `l.val.bits` (`vbitsm`), `l.sar 3` of `val.bits` (`usarm`), and `l.fix.word` (`fixm`).
// local
func xaBeWasmDmScanInsts(insts any, i any, n any, icm any, hdrm any, subm any, s104m any, vbitsm any, usarm any, fixm any) any {
	if (i >= n) {
		return []any{icm, hdrm, subm, s104m, vbitsm, usarm, fixm}
	} else {
		ins := xaAirVInstAt(insts, i)
		op := alStr(xaAirInstOp(ins))
		dn := xaBeWasmGdDst(ins)
		a := xaAirInstArgs(ins)
		icm1 := func() any {
			if (alTruthy(dn) &&
				alEqual(op, "h.const") &&
				(xaListLen(a) == 1) &&
				alEq(xaAirVOpTag(alHead(a)), alSym("imm-i")) &&
				numberp(xaAirVOpArg1(alHead(a)))) {
				return alPut(icm, dn, xaAirVOpArg1(alHead(a)))
			} else {
				return icm
			}
		}()
		hdrm1 := func() any {
			if (alTruthy(dn) &&
				alEqual(op, "l.load") &&
				(xaListLen(a) == 3) &&
				alEqual(xaAirVOpArg1(nth(0, a)), "i64") &&
				alEq(xaAirVOpTag(nth(1, a)), alSym("var")) &&
				alEq(xaAirVOpTag(nth(2, a)), alSym("imm-i")) &&
				alEqual(xaAirVOpArg1(nth(2, a)), -5)) {
				return alPut(hdrm, dn, xaAirVOpArg1(nth(1, a)))
			} else {
				return hdrm
			}
		}()
		subm1 := func() any {
			if (alTruthy(dn) &&
				alEqual(op, "l.and") &&
				(xaListLen(a) == 2) &&
				alEq(xaAirVOpTag(nth(0, a)), alSym("var")) &&
				alEq(xaAirVOpTag(nth(1, a)), alSym("imm-i")) &&
				alEqual(xaAirVOpArg1(nth(1, a)), 248)) {
				v := alGet(hdrm1, xaAirVOpArg1(nth(0, a)))
				if (v == nil) {
					return subm
				} else {
					return alPut(subm, dn, v)
				}
			} else {
				return subm
			}
		}()
		s104m1 := func() any {
			if (alTruthy(dn) &&
				alEqual(op, "l.eq") &&
				(xaListLen(a) == 2) &&
				alEq(xaAirVOpTag(nth(0, a)), alSym("var")) &&
				alEq(xaAirVOpTag(nth(1, a)), alSym("imm-i")) &&
				alEqual(xaAirVOpArg1(nth(1, a)), 104)) {
				v := alGet(subm1, xaAirVOpArg1(nth(0, a)))
				if (v == nil) {
					return s104m
				} else {
					return alPut(s104m, dn, v)
				}
			} else {
				return s104m
			}
		}()
		vbitsm1 := func() any {
			if (alTruthy(dn) &&
				alEqual(op, "l.val.bits") &&
				(xaListLen(a) == 1) &&
				alEq(xaAirVOpTag(alHead(a)), alSym("var"))) {
				return alPut(vbitsm, dn, xaAirVOpArg1(alHead(a)))
			} else {
				return vbitsm
			}
		}()
		usarm1 := func() any {
			if (alTruthy(dn) &&
				alEqual(op, "l.sar") &&
				(xaListLen(a) == 2) &&
				alEq(xaAirVOpTag(nth(0, a)), alSym("var")) &&
				alEq(xaAirVOpTag(nth(1, a)), alSym("imm-i")) &&
				alEqual(xaAirVOpArg1(nth(1, a)), 3)) {
				v := alGet(vbitsm1, xaAirVOpArg1(nth(0, a)))
				if (v == nil) {
					return usarm
				} else {
					return alPut(usarm, dn, v)
				}
			} else {
				return usarm
			}
		}()
		fixm1 := func() any {
			if (alTruthy(dn) &&
				alEqual(op, "l.fix.word") &&
				(xaListLen(a) == 1) &&
				alEq(xaAirVOpTag(alHead(a)), alSym("var"))) {
				return alPut(fixm, dn, xaAirVOpArg1(alHead(a)))
			} else {
				return fixm
			}
		}()
		return xaBeWasmDmScanInsts(
			insts,
			alWrap((i + 1)),
			n,
			icm1,
			hdrm1,
			subm1,
			s104m1,
			vbitsm1,
			usarm1,
			fixm1,
		)
	}
}

// Collect `(list icm hdrm subm s104m vbitsm usarm fixm)` across blocks `blks[bi..nb-1]`.
// local
func xaBeWasmDmScanBlks(blks any, bi any, nb any, icm any, hdrm any, subm any, s104m any, vbitsm any, usarm any, fixm any) any {
	if (bi >= nb) {
		return []any{icm, hdrm, subm, s104m, vbitsm, usarm, fixm}
	} else {
		is := xaAirBlkInsts(xaAirVBlkAt(blks, bi))
		r := xaBeWasmDmScanInsts(is, 0, xaAirVNinsts(is), icm, hdrm, subm, s104m, vbitsm, usarm, fixm)
		return xaBeWasmDmScanBlks(
			blks,
			alWrap((bi + 1)),
			nb,
			nth(0, r),
			nth(1, r),
			nth(2, r),
			nth(3, r),
			nth(4, r),
			nth(5, r),
			nth(6, r),
		)
	}
}

// Match `b_104` / `b_raw` blocks of a `vec-len` diamond for `v` -> `j` with exact 1-arg joins and no escaping defs.
// local
func xaBeWasmDmVeclenArmsP(b104 any, braw any, v any, hv any, j any, uc any) any {
	if ((b104 == nil) ||
		(braw == nil) ||
		pairp(xaAirBlkParams(b104)) ||
		pairp(xaAirBlkParams(braw)) ||
		alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(b104), "handler")) ||
		alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(braw), "handler")) ||
		(!(xaAirVNinsts(xaAirBlkInsts(b104)) == 3)) ||
		(!(xaAirVNinsts(xaAirBlkInsts(braw)) == 3))) {
		return nil
	} else {
		is1 := xaAirBlkInsts(b104)
		tm1 := xaAirBlkTerm(b104)
		is2 := xaAirBlkInsts(braw)
		tm2 := xaAirBlkTerm(braw)
		p0 := xaAirVInstAt(is1, 0)
		p1 := xaAirVInstAt(is1, 1)
		p2 := xaAirVInstAt(is1, 2)
		q0 := xaAirVInstAt(is2, 0)
		q1 := xaAirVInstAt(is2, 1)
		q2 := xaAirVInstAt(is2, 2)
		d0 := xaBeWasmGdDst(p0)
		d1 := xaBeWasmGdDst(p1)
		d2 := xaBeWasmGdDst(p2)
		e0 := xaBeWasmGdDst(q0)
		e1 := xaBeWasmGdDst(q1)
		e2 := xaBeWasmGdDst(q2)
		t1a := func() any { if ((!(tm1 == nil)) && alEqual(alStr(xaAirTermOp(tm1)), "jump")) { return xaAirTermArgs(tm1) }; return nil }()
		t2a := func() any { if ((!(tm2 == nil)) && alEqual(alStr(xaAirTermOp(tm2)), "jump")) { return xaAirTermArgs(tm2) }; return nil }()
		return alAnd(
			d0,
			func() any {
				return alAnd(
					d1,
					func() any {
						return alAnd(
							d2,
							func() any {
								return alAnd(
									e0,
									func() any {
										return alAnd(
											e1,
											func() any {
												return alAnd(
													e2,
													func() any {
														return (alEqual(alGet(uc, d0), 1) &&
															alEqual(alGet(uc, d1), 1) &&
															alEqual(alGet(uc, d2), 1) &&
															alEqual(alGet(uc, e0), 1) &&
															alEqual(alGet(uc, e1), 1) &&
															alEqual(alGet(uc, e2), 1) &&
															alEqual(alStr(xaAirInstOp(p0)), "l.load") &&
															(xaListLen(xaAirInstArgs(p0)) == 3) &&
															alEqual(xaAirVOpArg1(nth(0, xaAirInstArgs(p0))), "i64") &&
															alEq(xaAirVOpTag(nth(1, xaAirInstArgs(p0))), alSym("var")) &&
															alEqual(xaAirVOpArg1(nth(1, xaAirInstArgs(p0))), v) &&
															alEq(xaAirVOpTag(nth(2, xaAirInstArgs(p0))), alSym("imm-i")) &&
															alEqual(xaAirVOpArg1(nth(2, xaAirInstArgs(p0))), 3) &&
															alEqual(alStr(xaAirInstOp(p1)), "l.shl") &&
															(xaListLen(xaAirInstArgs(p1)) == 2) &&
															alEq(xaAirVOpTag(nth(0, xaAirInstArgs(p1))), alSym("var")) &&
															alEqual(xaAirVOpArg1(nth(0, xaAirInstArgs(p1))), d0) &&
															alEq(xaAirVOpTag(nth(1, xaAirInstArgs(p1))), alSym("imm-i")) &&
															alEqual(xaAirVOpArg1(nth(1, xaAirInstArgs(p1))), 3) &&
															alEqual(alStr(xaAirInstOp(p2)), "l.fix.word") &&
															(xaListLen(xaAirInstArgs(p2)) == 1) &&
															alEq(xaAirVOpTag(alHead(xaAirInstArgs(p2))), alSym("var")) &&
															alEqual(xaAirVOpArg1(alHead(xaAirInstArgs(p2))), d1) &&
															(xaListLen(t1a) == 1) &&
															alEq(alHead(alHead(t1a)), alSym("blk-ref")) &&
															alEqual(nth(1, alHead(t1a)), j) &&
															(xaListLen(nth(2, alHead(t1a))) == 1) &&
															alEq(xaAirVOpTag(alHead(nth(2, alHead(t1a)))), alSym("var")) &&
															alEqual(xaAirVOpArg1(alHead(nth(2, alHead(t1a)))), d2) &&
															alEqual(alStr(xaAirInstOp(q0)), "l.shr") &&
															(xaListLen(xaAirInstArgs(q0)) == 2) &&
															alEq(xaAirVOpTag(nth(0, xaAirInstArgs(q0))), alSym("var")) &&
															alEqual(xaAirVOpArg1(nth(0, xaAirInstArgs(q0))), hv) &&
															alEq(xaAirVOpTag(nth(1, xaAirInstArgs(q0))), alSym("imm-i")) &&
															alEqual(xaAirVOpArg1(nth(1, xaAirInstArgs(q0))), 8) &&
															alEqual(alStr(xaAirInstOp(q1)), "l.sub") &&
															(xaListLen(xaAirInstArgs(q1)) == 2) &&
															alEq(xaAirVOpTag(nth(0, xaAirInstArgs(q1))), alSym("var")) &&
															alEqual(xaAirVOpArg1(nth(0, xaAirInstArgs(q1))), e0) &&
															alEq(xaAirVOpTag(nth(1, xaAirInstArgs(q1))), alSym("imm-i")) &&
															alEqual(xaAirVOpArg1(nth(1, xaAirInstArgs(q1))), 8) &&
															alEqual(alStr(xaAirInstOp(q2)), "l.fix.word") &&
															(xaListLen(xaAirInstArgs(q2)) == 1) &&
															alEq(xaAirVOpTag(alHead(xaAirInstArgs(q2))), alSym("var")) &&
															alEqual(xaAirVOpArg1(alHead(xaAirInstArgs(q2))), e1) &&
															(xaListLen(t2a) == 1) &&
															alEq(alHead(alHead(t2a)), alSym("blk-ref")) &&
															alEqual(nth(1, alHead(t2a)), j) &&
															(xaListLen(nth(2, alHead(t2a))) == 1) &&
															alEq(xaAirVOpTag(alHead(nth(2, alHead(t2a)))), alSym("var")) &&
															alEqual(xaAirVOpArg1(alHead(nth(2, alHead(t2a)))), e2))
													},
												)
											},
										)
									},
								)
							},
						)
					},
				)
			},
		)
	}
}

// Return byte width (`1`/`2`/`4`/`8`) for the 4 FBIP strbuf scalar push runtime helpers, else 0.
// local
func xaBeWasmDmSbpushWidth(rnm any) any {
	if alEqual(rnm, "rt_fbip_strbuf_push_byte") {
		return 1
	} else if alEqual(rnm, "rt_fbip_strbuf_push_u16") {
		return 2
	} else if alEqual(rnm, "rt_fbip_strbuf_push_u32") {
		return 4
	} else if alEqual(rnm, "rt_fbip_strbuf_push_u64") {
		return 8
	} else {
		return 0
	}
}

// Verify `sis[0..r-end-1]` computes `raw-op == sar(val.bits(xv), 3)` with zero extra instructions or escaping defs.
// local
func xaBeWasmDmSbpushRawP(sis any, rEnd any, rawOp any, xv any, xc any, uc any, vbitsm any, usarm any, fixm any) any {
	if (rEnd == 0) {
		return ((alEq(xaAirVOpTag(rawOp), alSym("imm-i")) && (!(xc == nil)) && alEqual(xaAirVOpArg1(rawOp), xc)) ||
			(alEq(xaAirVOpTag(rawOp), alSym("var")) && alEqual(alGet(usarm, xaAirVOpArg1(rawOp)), xv)))
	} else if (rEnd == 1) {
		i0 := xaAirVInstAt(sis, 0)
		rv := xaBeWasmGdDst(i0)
		a0 := xaAirInstArgs(i0)
		return alAnd(
			rv,
			func() any {
				return alAnd(
					alEqual(alGet(uc, rv), 1),
					func() any {
						return alAnd(
							alEq(xaAirVOpTag(rawOp), alSym("var")),
							func() any {
								return alAnd(
									alEqual(xaAirVOpArg1(rawOp), rv),
									func() any {
										return alAnd(
											alEqual(alStr(xaAirInstOp(i0)), "l.sar"),
											func() any {
												return alAnd(
													(xaListLen(a0) == 2),
													func() any {
														return alAnd(
															alEq(xaAirVOpTag(nth(0, a0)), alSym("var")),
															func() any {
																return alAnd(
																	func() any {
																		xw := xaAirVOpArg1(nth(0, a0))
																		return (alEqual(alGet(vbitsm, xw), xv) || alEqual(alGet(fixm, xv), xw))
																	}(),
																	func() any {
																		return (alEq(xaAirVOpTag(nth(1, a0)), alSym("imm-i")) && alEqual(xaAirVOpArg1(nth(1, a0)), 3))
																	},
																)
															},
														)
													},
												)
											},
										)
									},
								)
							},
						)
					},
				)
			},
		)
	} else if (rEnd == 2) {
		i0 := xaAirVInstAt(sis, 0)
		i1 := xaAirVInstAt(sis, 1)
		xw := xaBeWasmGdDst(i0)
		rv := xaBeWasmGdDst(i1)
		a0 := xaAirInstArgs(i0)
		a1 := xaAirInstArgs(i1)
		return alAnd(
			xw,
			func() any {
				return alAnd(
					rv,
					func() any {
						return (alEqual(alGet(uc, xw), 1) &&
							alEqual(alGet(uc, rv), 1) &&
							alEq(xaAirVOpTag(rawOp), alSym("var")) &&
							alEqual(xaAirVOpArg1(rawOp), rv) &&
							alEqual(alStr(xaAirInstOp(i0)), "l.val.bits") &&
							(xaListLen(a0) == 1) &&
							alEq(xaAirVOpTag(alHead(a0)), alSym("var")) &&
							alEqual(xaAirVOpArg1(alHead(a0)), xv) &&
							alEqual(alStr(xaAirInstOp(i1)), "l.sar") &&
							(xaListLen(a1) == 2) &&
							alEq(xaAirVOpTag(nth(0, a1)), alSym("var")) &&
							alEqual(xaAirVOpArg1(nth(0, a1)), xw) &&
							alEq(xaAirVOpTag(nth(1, a1)), alSym("imm-i")) &&
							alEqual(xaAirVOpArg1(nth(1, a1)), 3))
					},
				)
			},
		)
	} else {
		return nil
	}
}

// Verify every instruction, store width/address/payload, length bump, and join edge of fast strbuf store block `bst`.
// local
func xaBeWasmDmSbpushStoreP(bst any, sb any, xv any, nr any, endr any, k any, j any, ex any, uc any, icm any, vbitsm any, usarm any, fixm any) any {
	if ((bst == nil) ||
		pairp(xaAirBlkParams(bst)) ||
		alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(bst), "handler"))) {
		return nil
	} else {
		sis := xaAirBlkInsts(bst)
		sni := xaAirVNinsts(sis)
		stm := xaAirBlkTerm(bst)
		sta := func() any { if ((!(stm == nil)) && alEqual(alStr(xaAirTermOp(stm)), "jump")) { return xaAirTermArgs(stm) }; return nil }()
		ja := func() any {
			if ((xaListLen(sta) == 1) &&
				alEq(alHead(alHead(sta)), alSym("blk-ref")) &&
				alEqual(nth(1, alHead(sta)), j)) {
				return nth(2, alHead(sta))
			} else {
				return nil
			}
		}()
		jaOk := alAnd(
			pairp(ja),
			func() any {
				return alAnd(
					alEq(xaAirVOpTag(alHead(ja)), alSym("var")),
					func() any {
						return alAnd(
							alEqual(xaAirVOpArg1(alHead(ja)), sb),
							func() any {
								return func() any {
									if (ex == nil) {
										return (alTail(ja) == nil)
									} else {
										return ((xaListLen(ja) == 2) &&
											alEq(xaAirVOpTag(nth(1, ja)), alSym("imm-i")) &&
											alEqual(xaAirVOpArg1(nth(1, ja)), 1))
									}
								}()
							},
						)
					},
				)
			},
		)
		stLen := func() any { if (alTruthy(jaOk) && (sni >= 2)) { return xaAirVInstAt(sis, alWrap((sni - 1))) }; return nil }()
		la := func() any { if (stLen == nil) { return nil }; return xaAirInstArgs(stLen) }()
		n1 := func() any {
			if ((!(stLen == nil)) &&
				(xaAirInstDsts(stLen) == nil) &&
				alEqual(alStr(xaAirInstOp(stLen)), "l.store") &&
				(xaListLen(la) == 4) &&
				alEqual(xaAirVOpArg1(nth(0, la)), "i64") &&
				alEq(xaAirVOpTag(nth(1, la)), alSym("var")) &&
				alEqual(xaAirVOpArg1(nth(1, la)), sb) &&
				alEq(xaAirVOpTag(nth(2, la)), alSym("imm-i")) &&
				alEqual(xaAirVOpArg1(nth(2, la)), 3) &&
				alEq(xaAirVOpTag(nth(3, la)), alSym("var"))) {
				return xaAirVOpArg1(nth(3, la))
			} else {
				return nil
			}
		}()
		si := func() any {
			if (n1 == nil) {
				return -1
			} else if ((!(endr == nil)) &&
				alEqual(n1, endr) &&
				alEqual(alGet(uc, nr), 2) &&
				alEqual(alGet(uc, endr), 2)) {
				return alWrap((sni - 2))
			} else if ((sni >= 3) && alEqual(alGet(uc, nr), 3) && ((endr == nil) || alEqual(alGet(uc, endr), 1))) {
				ai := xaAirVInstAt(sis, alWrap((sni - 2)))
				aa := xaAirInstArgs(ai)
				if (alEqual(xaBeWasmGdDst(ai), n1) &&
					alEqual(alGet(uc, n1), 1) &&
					alEqual(alStr(xaAirInstOp(ai)), "l.add") &&
					(xaListLen(aa) == 2) &&
					alEq(xaAirVOpTag(nth(0, aa)), alSym("var")) &&
					alEqual(xaAirVOpArg1(nth(0, aa)), nr) &&
					alEq(xaAirVOpTag(nth(1, aa)), alSym("imm-i")) &&
					alEqual(xaAirVOpArg1(nth(1, aa)), k)) {
					return alWrap((sni - 3))
				} else {
					return -1
				}
			} else {
				return -1
			}
		}()
		sty := func() any {
			if (k == 1) {
				return "i8"
			} else if (k == 2) {
				return "i16"
			} else if (k == 4) {
				return "i32"
			} else {
				return "i64"
			}
		}()
		stV := func() any { if (si >= 0) { return xaAirVInstAt(sis, si) }; return nil }()
		va := func() any { if (stV == nil) { return nil }; return xaAirInstArgs(stV) }()
		if ((!(stV == nil)) &&
			(xaAirInstDsts(stV) == nil) &&
			alEqual(alStr(xaAirInstOp(stV)), "l.storex") &&
			(xaListLen(va) == 6) &&
			alEqual(xaAirVOpArg1(nth(0, va)), sty) &&
			alEq(xaAirVOpTag(nth(1, va)), alSym("var")) &&
			alEqual(xaAirVOpArg1(nth(1, va)), sb) &&
			alEq(xaAirVOpTag(nth(2, va)), alSym("var")) &&
			alEqual(xaAirVOpArg1(nth(2, va)), nr) &&
			alEq(xaAirVOpTag(nth(3, va)), alSym("imm-i")) &&
			alEqual(xaAirVOpArg1(nth(3, va)), 1) &&
			alEq(xaAirVOpTag(nth(4, va)), alSym("imm-i")) &&
			alEqual(xaAirVOpArg1(nth(4, va)), 19)) {
			vop := nth(5, va)
			xc := alGet(icm, xv)
			if (k == 8) {
				return xaBeWasmDmSbpushRawP(sis, si, vop, xv, xc, uc, vbitsm, usarm, fixm)
			} else if ((si == 0) && alEq(xaAirVOpTag(vop), alSym("imm-i")) && (!(xc == nil))) {
				mask := func() any {
					if (k == 1) {
						return 255
					} else if (k == 2) {
						return 65535
					} else {
						return 4294967295
					}
				}()
				return alEqual((xaAirVOpArg1(vop) & mask), (xc & mask))
			} else if (si >= 1) {
				ti := xaAirVInstAt(sis, alWrap((si - 1)))
				tr := xaBeWasmGdDst(ti)
				ta := xaAirInstArgs(ti)
				return alAnd(
					tr,
					func() any {
						return alAnd(
							alEqual(alGet(uc, tr), 1),
							func() any {
								return alAnd(
									alEq(xaAirVOpTag(vop), alSym("var")),
									func() any {
										return alAnd(
											alEqual(xaAirVOpArg1(vop), tr),
											func() any {
												return alAnd(
													alEqual(alStr(xaAirInstOp(ti)), "l.trunc"),
													func() any {
														return alAnd(
															(xaListLen(ta) == 2),
															func() any {
																return alAnd(
																	alEqual(xaAirVOpArg1(nth(0, ta)), sty),
																	func() any {
																		return xaBeWasmDmSbpushRawP(sis, alWrap((si - 1)), nth(1, ta), xv, xc, uc, vbitsm, usarm, fixm)
																	},
																)
															},
														)
													},
												)
											},
										)
									},
								)
							},
						)
					},
				)
			} else {
				return nil
			}
		} else {
			return nil
		}
	}
}

// Verify ownership probe block `bw` (`[val.bits sb;] sub 5; rt_w1d_vec_writable; ne 0; br bcap bc`); return `bcap-nm` or nil.
// local
func xaBeWasmDmSbpushOwn(bw any, bcNm any, sb any, uc any, vbitsm any) any {
	wni := func() any {
		if ((bw == nil) ||
			pairp(xaAirBlkParams(bw)) ||
			alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(bw), "handler"))) {
			return -1
		} else {
			return xaAirVNinsts(xaAirBlkInsts(bw))
		}
	}()
	if ((!(wni == 3)) && (!(wni == 4))) {
		return nil
	} else {
		wis := xaAirBlkInsts(bw)
		o := alWrap((wni - 3))
		w0 := xaAirVInstAt(wis, 0)
		wsub := xaAirVInstAt(wis, o)
		wcall := xaAirVInstAt(wis, alWrap((o + 1)))
		wne := xaAirVInstAt(wis, alWrap((o + 2)))
		dsub := xaBeWasmGdDst(wsub)
		dcall := xaBeWasmGdDst(wcall)
		dne := xaBeWasmGdDst(wne)
		asub := xaAirInstArgs(wsub)
		acall := xaAirInstArgs(wcall)
		ane := xaAirInstArgs(wne)
		wtm := xaAirBlkTerm(bw)
		wta := func() any { if ((!(wtm == nil)) && alEqual(alStr(xaAirTermOp(wtm)), "br")) { return xaAirTermArgs(wtm) }; return nil }()
		vwOk := func() any {
			if (wni == 4) {
				d0 := xaBeWasmGdDst(w0)
				a0 := xaAirInstArgs(w0)
				return alAnd(
					d0,
					func() any {
						return (alEqual(alGet(uc, d0), 1) &&
							alEqual(alStr(xaAirInstOp(w0)), "l.val.bits") &&
							(xaListLen(a0) == 1) &&
							alEq(xaAirVOpTag(alHead(a0)), alSym("var")) &&
							alEqual(xaAirVOpArg1(alHead(a0)), sb) &&
							alEq(xaAirVOpTag(nth(0, asub)), alSym("var")) &&
							alEqual(xaAirVOpArg1(nth(0, asub)), d0))
					},
				)
			} else {
				return (alEq(xaAirVOpTag(nth(0, asub)), alSym("var")) &&
					alEqual(alGet(vbitsm, xaAirVOpArg1(nth(0, asub))), sb))
			}
		}()
		if (alTruthy(vwOk) &&
			alTruthy(dsub) &&
			alTruthy(dcall) &&
			alTruthy(dne) &&
			alEqual(alGet(uc, dsub), 1) &&
			alEqual(alGet(uc, dcall), 1) &&
			alEqual(alGet(uc, dne), 1) &&
			alEqual(alStr(xaAirInstOp(wsub)), "l.sub") &&
			(xaListLen(asub) == 2) &&
			alEq(xaAirVOpTag(nth(1, asub)), alSym("imm-i")) &&
			alEqual(xaAirVOpArg1(nth(1, asub)), 5) &&
			alEqual(alStr(xaAirInstOp(wcall)), "call.rt") &&
			(xaListLen(acall) == 2) &&
			alEq(xaAirVOpTag(nth(0, acall)), alSym("imm-sym")) &&
			alEqual(alStr(xaAirVOpArg1(nth(0, acall))), "rt_w1d_vec_writable") &&
			alEq(xaAirVOpTag(nth(1, acall)), alSym("var")) &&
			alEqual(xaAirVOpArg1(nth(1, acall)), dsub) &&
			alEqual(alStr(xaAirInstOp(wne)), "l.ne") &&
			(xaListLen(ane) == 2) &&
			alEq(xaAirVOpTag(nth(0, ane)), alSym("var")) &&
			alEqual(xaAirVOpArg1(nth(0, ane)), dcall) &&
			alEq(xaAirVOpTag(nth(1, ane)), alSym("imm-i")) &&
			alEqual(xaAirVOpArg1(nth(1, ane)), 0) &&
			(xaListLen(wta) == 3) &&
			alEq(xaAirVOpTag(nth(0, wta)), alSym("var")) &&
			alEqual(xaAirVOpArg1(nth(0, wta)), dne) &&
			(nth(2, nth(1, wta)) == nil) &&
			alEqual(nth(1, nth(2, wta)), bcNm) &&
			(nth(2, nth(2, wta)) == nil)) {
			return nth(1, nth(1, wta))
		} else {
			return nil
		}
	}
}

// Verify full `bw -> bcap -> bst -> jump j (sb [1])` body of a `strbuf-push-{byte,u16,u32,u64}` diamond; return `bcap-nm` or nil.
// local
func xaBeWasmDmSbpushBody(bwNm any, bcNm any, k any, sb any, xv any, j any, ex any, bmap any, uc any, icm any, vbitsm any, usarm any, fixm any) any {
	jb := alGet(bmap, j)
	jps := func() any { if (jb == nil) { return nil }; return xaAirBlkParams(jb) }()
	jpOk := alAnd(
		(!(jb == nil)),
		func() any {
			return func() any {
				if (ex == nil) {
					return (xaListLen(jps) == 1)
				} else {
					return alAnd(
						(xaListLen(jps) == 2),
						func() any {
							return alAnd(
								alEqual(nth(1, nth(1, jps)), "i64"),
								func() any {
									return stringEqAt(alHead(nth(1, jps)), 0, "pwf_")
								},
							)
						},
					)
				}
			}()
		},
	)
	bcapNm := func() any { if alTruthy(jpOk) { return xaBeWasmDmSbpushOwn(alGet(bmap, bwNm), bcNm, sb, uc, vbitsm) }; return nil }()
	bc := func() any { if (bcapNm == nil) { return nil }; return alGet(bmap, bcapNm) }()
	cni := func() any {
		if ((bc == nil) ||
			pairp(xaAirBlkParams(bc)) ||
			alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(bc), "handler"))) {
			return -1
		} else {
			return xaAirVNinsts(xaAirBlkInsts(bc))
		}
	}()
	wantCni := func() any { if (k == 1) { return 3 }; return 4 }()
	if (!(cni == wantCni)) {
		return nil
	} else {
		cis := xaAirBlkInsts(bc)
		c0 := xaAirVInstAt(cis, 0)
		c1 := xaAirVInstAt(cis, 1)
		nr := xaBeWasmGdDst(c0)
		cap_2 := xaBeWasmGdDst(c1)
		a0 := xaAirInstArgs(c0)
		a1 := xaAirInstArgs(c1)
		ctm := xaAirBlkTerm(bc)
		cta := func() any { if ((!(ctm == nil)) && alEqual(alStr(xaAirTermOp(ctm)), "br")) { return xaAirTermArgs(ctm) }; return nil }()
		hdrOk := alAnd(
			nr,
			func() any {
				return alAnd(
					cap_2,
					func() any {
						return (alEqual(alGet(uc, cap_2), 1) &&
							alEqual(alStr(xaAirInstOp(c0)), "l.load") &&
							(xaListLen(a0) == 3) &&
							alEqual(xaAirVOpArg1(nth(0, a0)), "i64") &&
							alEq(xaAirVOpTag(nth(1, a0)), alSym("var")) &&
							alEqual(xaAirVOpArg1(nth(1, a0)), sb) &&
							alEq(xaAirVOpTag(nth(2, a0)), alSym("imm-i")) &&
							alEqual(xaAirVOpArg1(nth(2, a0)), 3) &&
							alEqual(alStr(xaAirInstOp(c1)), "l.load") &&
							(xaListLen(a1) == 3) &&
							alEqual(xaAirVOpArg1(nth(0, a1)), "i64") &&
							alEq(xaAirVOpTag(nth(1, a1)), alSym("var")) &&
							alEqual(xaAirVOpArg1(nth(1, a1)), sb) &&
							alEq(xaAirVOpTag(nth(2, a1)), alSym("imm-i")) &&
							alEqual(xaAirVOpArg1(nth(2, a1)), 11) &&
							(xaListLen(cta) == 3) &&
							alEq(xaAirVOpTag(nth(0, cta)), alSym("var")) &&
							(nth(2, nth(1, cta)) == nil) &&
							alEqual(nth(1, nth(2, cta)), bcNm) &&
							(nth(2, nth(2, cta)) == nil))
					},
				)
			},
		)
		capRes := func() any {
			if (!alTruthy(hdrOk)) {
				return nil
			} else if (k == 1) {
				c2 := xaAirVInstAt(cis, 2)
				cc := xaBeWasmGdDst(c2)
				a2 := xaAirInstArgs(c2)
				if (alTruthy(cc) &&
					alEqual(alGet(uc, cc), 1) &&
					alEqual(xaAirVOpArg1(nth(0, cta)), cc) &&
					alEqual(alStr(xaAirInstOp(c2)), "l.ult") &&
					(xaListLen(a2) == 2) &&
					alEq(xaAirVOpTag(nth(0, a2)), alSym("var")) &&
					alEqual(xaAirVOpArg1(nth(0, a2)), nr) &&
					alEq(xaAirVOpTag(nth(1, a2)), alSym("var")) &&
					alEqual(xaAirVOpArg1(nth(1, a2)), cap_2)) {
					return alCons(true, nil)
				} else {
					return nil
				}
			} else {
				c2 := xaAirVInstAt(cis, 2)
				c3 := xaAirVInstAt(cis, 3)
				endr := xaBeWasmGdDst(c2)
				cc := xaBeWasmGdDst(c3)
				a2 := xaAirInstArgs(c2)
				a3 := xaAirInstArgs(c3)
				if (alTruthy(endr) &&
					alTruthy(cc) &&
					alEqual(alGet(uc, cc), 1) &&
					alEqual(xaAirVOpArg1(nth(0, cta)), cc) &&
					alEqual(alStr(xaAirInstOp(c2)), "l.add") &&
					(xaListLen(a2) == 2) &&
					alEq(xaAirVOpTag(nth(0, a2)), alSym("var")) &&
					alEqual(xaAirVOpArg1(nth(0, a2)), nr) &&
					alEq(xaAirVOpTag(nth(1, a2)), alSym("imm-i")) &&
					alEqual(xaAirVOpArg1(nth(1, a2)), k) &&
					alEqual(alStr(xaAirInstOp(c3)), "l.ule") &&
					(xaListLen(a3) == 2) &&
					alEq(xaAirVOpTag(nth(0, a3)), alSym("var")) &&
					alEqual(xaAirVOpArg1(nth(0, a3)), endr) &&
					alEq(xaAirVOpTag(nth(1, a3)), alSym("var")) &&
					alEqual(xaAirVOpArg1(nth(1, a3)), cap_2)) {
					return alCons(true, endr)
				} else {
					return nil
				}
			}
		}()
		if ((!(capRes == nil)) &&
			alTruthy(xaBeWasmDmSbpushStoreP(
				alGet(bmap, nth(1, nth(1, cta))),
				sb,
				xv,
				nr,
				alTail(capRes),
				k,
				j,
				ex,
				uc,
				icm,
				vbitsm,
				usarm,
				fixm,
			))) {
			return bcapNm
		} else {
			return nil
		}
	}
}

// True when `i0`/`i1` are `sv = l.tc.load sandbox; cv = l.ne sv 2` with `cv == cn` and single uses.
// local
func xaBeWasmDmSandboxPairP(i0 any, i1 any, cn any, uc any) any {
	sv := xaBeWasmGdDst(i0)
	cv := xaBeWasmGdDst(i1)
	a0 := xaAirInstArgs(i0)
	a1 := xaAirInstArgs(i1)
	return alAnd(
		sv,
		func() any {
			return alAnd(
				cv,
				func() any {
					return (alEqual(cv, cn) &&
						alEqual(alGet(uc, sv), 1) &&
						alEqual(alGet(uc, cv), 1) &&
						alEqual(alStr(xaAirInstOp(i0)), "l.tc.load") &&
						(xaListLen(a0) == 2) &&
						alEqual(xaAirVOpArg1(nth(0, a0)), "i64") &&
						alEq(xaAirVOpTag(nth(1, a0)), alSym("imm-sym")) &&
						alEqual(alStr(xaAirVOpArg1(nth(1, a0))), "sandbox") &&
						alEqual(alStr(xaAirInstOp(i1)), "l.ne") &&
						(xaListLen(a1) == 2) &&
						alEq(xaAirVOpTag(nth(0, a1)), alSym("var")) &&
						alEqual(xaAirVOpArg1(nth(0, a1)), sv) &&
						alEq(xaAirVOpTag(nth(1, a1)), alSym("imm-i")) &&
						alEqual(xaAirVOpArg1(nth(1, a1)), 2))
				},
			)
		},
	)
}

// Match direct `(l.tc.load sandbox; l.ne 2; br bw bc)` or `pwf` `(l.eq pwf_* 0; br pwfb bcap)` strbuf-push diamond.
// local
func xaBeWasmDmMatchSbpush(insts any, ni any, cn any, t1 any, f1 any, bmap any, uc any, icm any, vbitsm any, usarm any, fixm any) any {
	rtj := xaBeWasmDmRtJump(alGet(bmap, f1), uc)
	k1 := func() any { if (rtj == nil) { return 0 }; return xaBeWasmDmSbpushWidth(nth(0, rtj)) }()
	if ((ni >= 2) &&
		(k1 > 0) &&
		(xaListLen(nth(1, rtj)) == 2) &&
		alEq(xaAirVOpTag(nth(0, nth(1, rtj))), alSym("var")) &&
		alEq(xaAirVOpTag(nth(1, nth(1, rtj))), alSym("var")) &&
		alTruthy(xaBeWasmDmSandboxPairP(
			xaAirVInstAt(insts, alWrap((ni - 2))),
			xaAirVInstAt(insts, alWrap((ni - 1))),
			cn,
			uc,
		)) &&
		(!(xaBeWasmDmSbpushBody(
			t1,
			f1,
			k1,
			xaAirVOpArg1(nth(0, nth(1, rtj))),
			xaAirVOpArg1(nth(1, nth(1, rtj))),
			nth(2, rtj),
			nth(3, rtj),
			bmap,
			uc,
			icm,
			vbitsm,
			usarm,
			fixm,
		) == nil))) {
		return alCons(2, rtj)
	} else if ((ni >= 1) &&
		alTruthy(func() any {
			i0 := xaAirVInstAt(insts, alWrap((ni - 1)))
			pv := xaBeWasmGdDst(i0)
			a0 := xaAirInstArgs(i0)
			pwfb := alGet(bmap, t1)
			return alAnd(
				pv,
				func() any {
					return alAnd(
						alEqual(pv, cn),
						func() any {
							return alAnd(
								alEqual(alGet(uc, pv), 1),
								func() any {
									return alAnd(
										alEqual(alStr(xaAirInstOp(i0)), "l.eq"),
										func() any {
											return alAnd(
												(xaListLen(a0) == 2),
												func() any {
													return alAnd(
														alEq(xaAirVOpTag(nth(0, a0)), alSym("var")),
														func() any {
															return alAnd(
																stringEqAt(xaAirVOpArg1(nth(0, a0)), 0, "pwf_"),
																func() any {
																	return (alEq(xaAirVOpTag(nth(1, a0)), alSym("imm-i")) &&
																		alEqual(xaAirVOpArg1(nth(1, a0)), 0) &&
																		(!(pwfb == nil)) &&
																		(xaAirBlkParams(pwfb) == nil) &&
																		(!(alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(pwfb), "handler")))) &&
																		(xaAirVNinsts(xaAirBlkInsts(pwfb)) == 2) &&
																		(!(xaAirBlkTerm(pwfb) == nil)) &&
																		alEqual(alStr(xaAirTermOp(xaAirBlkTerm(pwfb))), "br"))
																},
															)
														},
													)
												},
											)
										},
									)
								},
							)
						},
					)
				},
			)
		}())) {
		pwfb := alGet(bmap, t1)
		pta := xaAirTermArgs(xaAirBlkTerm(pwfb))
		p0 := xaAirVInstAt(xaAirBlkInsts(pwfb), 0)
		p1 := xaAirVInstAt(xaAirBlkInsts(pwfb), 1)
		pcn := func() any {
			if ((xaListLen(pta) == 3) &&
				alEq(xaAirVOpTag(nth(0, pta)), alSym("var")) &&
				(nth(2, nth(1, pta)) == nil) &&
				(nth(2, nth(2, pta)) == nil)) {
				return xaAirVOpArg1(nth(0, pta))
			} else {
				return nil
			}
		}()
		rtj2 := func() any { if (pcn == nil) { return nil }; return xaBeWasmDmRtJump(alGet(bmap, nth(1, nth(2, pta))), uc) }()
		k2 := func() any { if (rtj2 == nil) { return 0 }; return xaBeWasmDmSbpushWidth(nth(0, rtj2)) }()
		if ((k2 > 0) &&
			(xaListLen(nth(1, rtj2)) == 2) &&
			alEq(xaAirVOpTag(nth(0, nth(1, rtj2))), alSym("var")) &&
			alEq(xaAirVOpTag(nth(1, nth(1, rtj2))), alSym("var")) &&
			alTruthy(xaBeWasmDmSandboxPairP(p0, p1, pcn, uc)) &&
			alEqual(xaBeWasmDmSbpushBody(
				nth(1, nth(1, pta)),
				nth(1, nth(2, pta)),
				k2,
				xaAirVOpArg1(nth(0, nth(1, rtj2))),
				xaAirVOpArg1(nth(1, nth(1, rtj2))),
				nth(2, rtj2),
				nth(3, rtj2),
				bmap,
				uc,
				icm,
				vbitsm,
				usarm,
				fixm,
			), f1)) {
			return alCons(1, rtj2)
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Verify bounds-check block `bt` (`lr = l.load i64 v 3; bc = (k < lr); br bc load_blk trap_bounds`) for exact index `k >= 0`.
// local
func xaBeWasmDmBoundsBlkP(bt any, v any, k any, j any, bmap any, uc any) any {
	if ((bt == nil) ||
		pairp(xaAirBlkParams(bt)) ||
		alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(bt), "handler")) ||
		(!(xaAirVNinsts(xaAirBlkInsts(bt)) == 2))) {
		return nil
	} else {
		bis := xaAirBlkInsts(bt)
		b0 := xaAirVInstAt(bis, 0)
		b1 := xaAirVInstAt(bis, 1)
		lr := xaBeWasmGdDst(b0)
		bc := xaBeWasmGdDst(b1)
		a0 := xaAirInstArgs(b0)
		a1 := xaAirInstArgs(b1)
		op1 := alStr(xaAirInstOp(b1))
		cmpOk := ((xaListLen(a1) == 2) &&
			(((alEqual(op1, "l.ult") || alEqual(op1, "l.lt")) &&
					alEq(xaAirVOpTag(nth(0, a1)), alSym("imm-i")) &&
					alEqual(xaAirVOpArg1(nth(0, a1)), k) &&
					alEq(xaAirVOpTag(nth(1, a1)), alSym("var")) &&
					alEqual(xaAirVOpArg1(nth(1, a1)), lr)) ||
				((alEqual(op1, "l.ugt") || alEqual(op1, "l.gt")) &&
					alEq(xaAirVOpTag(nth(0, a1)), alSym("var")) &&
					alEqual(xaAirVOpArg1(nth(0, a1)), lr) &&
					alEq(xaAirVOpTag(nth(1, a1)), alSym("imm-i")) &&
					alEqual(xaAirVOpArg1(nth(1, a1)), k))))
		btm := xaAirBlkTerm(bt)
		bta := func() any { if ((!(btm == nil)) && alEqual(alStr(xaAirTermOp(btm)), "br")) { return xaAirTermArgs(btm) }; return nil }()
		lj1 := func() any { if ((xaListLen(bta) == 3) && (nth(2, nth(1, bta)) == nil) && (nth(2, nth(2, bta)) == nil)) { return xaBeWasmDmLoadJump(alGet(bmap, nth(1, nth(1, bta))), uc) }; return nil }()
		eb := func() any { if (lj1 == nil) { return nil }; return alGet(bmap, nth(1, nth(2, bta))) }()
		return alAnd(
			lr,
			func() any {
				return alAnd(
					bc,
					func() any {
						return alAnd(
							cmpOk,
							func() any {
								return (alEqual(alGet(uc, lr), 1) &&
									alEqual(alGet(uc, bc), 1) &&
									alEqual(alStr(xaAirInstOp(b0)), "l.load") &&
									(xaListLen(a0) == 3) &&
									alEqual(xaAirVOpArg1(nth(0, a0)), "i64") &&
									alEq(xaAirVOpTag(nth(1, a0)), alSym("var")) &&
									alEqual(xaAirVOpArg1(nth(1, a0)), v) &&
									alEq(xaAirVOpTag(nth(2, a0)), alSym("imm-i")) &&
									alEqual(xaAirVOpArg1(nth(2, a0)), 3) &&
									alEq(xaAirVOpTag(nth(0, bta)), alSym("var")) &&
									alEqual(xaAirVOpArg1(nth(0, bta)), bc) &&
									(!(lj1 == nil)) &&
									alEqual(nth(0, lj1), v) &&
									alEqual(nth(1, lj1), alWrap((11 + alWrap((8 * k))))) &&
									alEqual(nth(2, lj1), j) &&
									(!(eb == nil)) &&
									(xaAirBlkParams(eb) == nil) &&
									(!(alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(eb), "handler")))) &&
									(xaAirVNinsts(xaAirBlkInsts(eb)) == 0) &&
									(!(xaAirBlkTerm(eb) == nil)) &&
									alEqual(alStr(xaAirTermOp(xaAirBlkTerm(eb))), "trap") &&
									(xaListLen(xaAirTermArgs(xaAirBlkTerm(eb))) == 1) &&
									alEqual(alStr(xaAirVOpArg1(alHead(xaAirTermArgs(xaAirBlkTerm(eb))))), "bounds"))
							},
						)
					},
				)
			},
		)
	}
}

// Verify `b120 -> b152 -> {braw-nm, bc-nm}` raw-struct subtag dispatch on `sv`; return `braw-nm` or nil.
// local
func xaBeWasmDmRawSubChain(f1 any, sv any, bcNm any, bmap any, uc any) any {
	m120 := xaBeWasmDmEqBr(alGet(bmap, f1), sv, 120, uc)
	if (m120 == nil) {
		return nil
	} else {
		brawNm := nth(1, m120)
		m152 := xaBeWasmDmEqBr(alGet(bmap, nth(2, m120)), sv, 152, uc)
		if ((!(m152 == nil)) && alEqual(nth(1, m152), brawNm) && alEqual(nth(2, m152), bcNm)) {
			return brawNm
		} else {
			return nil
		}
	}
}

// Match full `tag==5 -> sub==104[/120/152] -> [bounds] -> load` vs `cold rt_b_vec_ref` / `rt_b_vec_len`; return `(list rnm args j nil)` or nil.
// local
func xaBeWasmDmMatchTag5Vec(v any, bsubNm any, bcNm any, bmap any, uc any, icm any) any {
	rtj := xaBeWasmDmRtJump(alGet(bmap, bcNm), uc)
	rnm := func() any { if (rtj == nil) { return "" }; return nth(0, rtj) }()
	ra := func() any { if (rtj == nil) { return nil }; return nth(1, rtj) }()
	j := func() any { if (rtj == nil) { return nil }; return nth(2, rtj) }()
	bsub := alGet(bmap, bsubNm)
	if ((rtj == nil) ||
		(!(nth(3, rtj) == nil)) ||
		(bsub == nil) ||
		pairp(xaAirBlkParams(bsub)) ||
		alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(bsub), "handler")) ||
		(!(xaAirVNinsts(xaAirBlkInsts(bsub)) == 3)) ||
		(xaAirBlkTerm(bsub) == nil) ||
		(!(alEqual(alStr(xaAirTermOp(xaAirBlkTerm(bsub))), "br"))) ||
		(!pairp(ra)) ||
		(!(alEq(xaAirVOpTag(alHead(ra)), alSym("var")))) ||
		(!(alEqual(xaAirVOpArg1(alHead(ra)), v)))) {
		return nil
	} else {
		is := xaAirBlkInsts(bsub)
		ta := xaAirTermArgs(xaAirBlkTerm(bsub))
		i0 := xaAirVInstAt(is, 0)
		i1 := xaAirVInstAt(is, 1)
		i2 := xaAirVInstAt(is, 2)
		hv := xaBeWasmGdDst(i0)
		sv := xaBeWasmGdDst(i1)
		c1 := xaBeWasmGdDst(i2)
		a0 := xaAirInstArgs(i0)
		a1 := xaAirInstArgs(i1)
		a2 := xaAirInstArgs(i2)
		okHdr := alAnd(
			hv,
			func() any {
				return alAnd(
					sv,
					func() any {
						return alAnd(
							c1,
							func() any {
								return (alEqual(alGet(uc, c1), 1) &&
									alEqual(alStr(xaAirInstOp(i0)), "l.load") &&
									(xaListLen(a0) == 3) &&
									alEqual(xaAirVOpArg1(nth(0, a0)), "i64") &&
									alEq(xaAirVOpTag(nth(1, a0)), alSym("var")) &&
									alEqual(xaAirVOpArg1(nth(1, a0)), v) &&
									alEq(xaAirVOpTag(nth(2, a0)), alSym("imm-i")) &&
									alEqual(xaAirVOpArg1(nth(2, a0)), -5) &&
									alEqual(alStr(xaAirInstOp(i1)), "l.and") &&
									(xaListLen(a1) == 2) &&
									alEq(xaAirVOpTag(nth(0, a1)), alSym("var")) &&
									alEqual(xaAirVOpArg1(nth(0, a1)), hv) &&
									alEq(xaAirVOpTag(nth(1, a1)), alSym("imm-i")) &&
									alEqual(xaAirVOpArg1(nth(1, a1)), 248) &&
									alEqual(alStr(xaAirInstOp(i2)), "l.eq") &&
									(xaListLen(a2) == 2) &&
									alEq(xaAirVOpTag(nth(0, a2)), alSym("var")) &&
									alEqual(xaAirVOpArg1(nth(0, a2)), sv) &&
									alEq(xaAirVOpTag(nth(1, a2)), alSym("imm-i")) &&
									alEqual(xaAirVOpArg1(nth(1, a2)), 104) &&
									(xaListLen(ta) == 3) &&
									alEq(xaAirVOpTag(nth(0, ta)), alSym("var")) &&
									alEqual(xaAirVOpArg1(nth(0, ta)), c1) &&
									(nth(2, nth(1, ta)) == nil) &&
									(nth(2, nth(2, ta)) == nil))
							},
						)
					},
				)
			},
		)
		t1 := func() any { if alTruthy(okHdr) { return nth(1, nth(1, ta)) }; return nil }()
		f1 := func() any { if alTruthy(okHdr) { return nth(1, nth(2, ta)) }; return nil }()
		if (!alTruthy(okHdr)) {
			return nil
		} else if (alEqual(rnm, "rt_b_vec_len") &&
			(xaListLen(ra) == 1) &&
			alEqual(alGet(uc, hv), 2) &&
			alEqual(alGet(uc, sv), 3)) {
			brawNm := xaBeWasmDmRawSubChain(f1, sv, bcNm, bmap, uc)
			if ((!(brawNm == nil)) &&
				alTruthy(xaBeWasmDmVeclenArmsP(alGet(bmap, t1), alGet(bmap, brawNm), v, hv, j, uc))) {
				return rtj
			} else {
				return nil
			}
		} else if (alEqual(rnm, "rt_b_vec_ref") &&
			(xaListLen(ra) == 2) &&
			alEq(xaAirVOpTag(nth(1, ra)), alSym("var"))) {
			k0 := alGet(icm, xaAirVOpArg1(nth(1, ra)))
			k := func() any { if ((!(k0 == nil)) && (k0 >= 0)) { return k0 }; return nil }()
			bt := alGet(bmap, t1)
			lj0 := func() any { if (k == nil) { return nil }; return xaBeWasmDmLoadJump(bt, uc) }()
			tOk := alAnd(
				(!(k == nil)),
				func() any {
					return alOr(
						((!(lj0 == nil)) &&
							alEqual(nth(0, lj0), v) &&
							alEqual(nth(1, lj0), alWrap((11 + alWrap((8 * k))))) &&
							alEqual(nth(2, lj0), j)),
						func() any {
							return xaBeWasmDmBoundsBlkP(bt, v, k, j, bmap, uc)
						},
					)
				},
			)
			if (!alTruthy(tOk)) {
				return nil
			} else if (alEqual(f1, bcNm) && alEqual(alGet(uc, hv), 1) && alEqual(alGet(uc, sv), 1)) {
				if (k == 1) {
					return []any{"rt_wasm_vref1", []any{alHead(ra)}, j, nil}
				} else {
					return rtj
				}
			} else if ((k == 0) && alEqual(alGet(uc, hv), 1) && alEqual(alGet(uc, sv), 3)) {
				brawNm := xaBeWasmDmRawSubChain(f1, sv, bcNm, bmap, uc)
				ljr := func() any { if (brawNm == nil) { return nil }; return xaBeWasmDmLoadJump(alGet(bmap, brawNm), uc) }()
				if ((!(ljr == nil)) &&
					alEqual(nth(0, ljr), v) &&
					alEqual(nth(1, ljr), 3) &&
					alEqual(nth(2, ljr), j)) {
					return rtj
				} else {
					return nil
				}
			} else {
				return nil
			}
		} else {
			return nil
		}
	}
}

// Construct rewritten block ending with `(= (rv val) (call.rt (sym rnm) args...))` and `(jump (blk-ref j (rv . extra)))`.
// local
func xaBeWasmDmMkBlk(b any, p0 any, rv any, rnm any, args any, j any, ex any, tsrc any) any {
	p1 := alCons(xaAirMkInst(
		[]any{[]any{rv, "val"}},
		"call.rt",
		alCons([]any{alSym("imm-sym"), rnm}, args),
		nil,
		tsrc,
		nil,
	), p0)
	return xaAirMkBlk(
		xaAirBlkId(b),
		xaAirBlkName(b),
		xaAirBlkParams(b),
		xaAirListToVec(reverse(p1)),
		xaAirMkTerm(
			"jump",
			[]any{[]any{alSym("blk-ref"), j, alCons([]any{alSym("var"), rv}, ex)}},
			tsrc,
			nil,
		),
		xaAirBlkAttrs(b),
	)
}

// Pass 1 of diamond outlining: collapse fast `vref`/`vref0`, full `vec-ref`/`vec-len`, and `strbuf-push-*` diamonds.
// local
func xaBeWasmDmPass1(blks any, bi any, nb any, bmap any, uc any, icm any, s104m any, vbitsm any, usarm any, fixm any, vt any, nid any, acc any) any {
	if (bi >= nb) {
		return []any{xaAirListToVec(reverse(acc)), vt, nid}
	} else {
		b := xaAirVBlkAt(blks, bi)
		insts := xaAirBlkInsts(b)
		ni := xaAirVNinsts(insts)
		tm := xaAirBlkTerm(b)
		ta := func() any { if ((!(tm == nil)) && alEqual(alStr(xaAirTermOp(tm)), "br")) { return xaAirTermArgs(tm) }; return nil }()
		brOk := ((xaListLen(ta) == 3) &&
			alEq(xaAirVOpTag(nth(0, ta)), alSym("var")) &&
			(nth(2, nth(1, ta)) == nil) &&
			(nth(2, nth(2, ta)) == nil))
		cn := func() any { if alTruthy(brOk) { return xaAirVOpArg1(nth(0, ta)) }; return nil }()
		t1 := func() any { if alTruthy(brOk) { return nth(1, nth(1, ta)) }; return nil }()
		f1 := func() any { if alTruthy(brOk) { return nth(1, nth(2, ta)) }; return nil }()
		tsrc := func() any { if (tm == nil) { return nil }; return xaAirTermSrc(tm) }()
		sbm := func() any { if alTruthy(brOk) { return xaBeWasmDmMatchSbpush(insts, ni, cn, t1, f1, bmap, uc, icm, vbitsm, usarm, fixm) }; return nil }()
		tt := func() any { if (alTruthy(brOk) && (sbm == nil)) { return xaBeWasmGdTagTail(insts, ni) }; return nil }()
		t5m := func() any { if ((!(tt == nil)) && alEqual(nth(3, tt), cn) && (nth(4, tt) == 5)) { return xaBeWasmDmMatchTag5Vec(nth(0, tt), t1, f1, bmap, uc, icm) }; return nil }()
		lj1 := func() any { if (alTruthy(brOk) && (sbm == nil) && (t5m == nil)) { return xaBeWasmDmLoadJump(alGet(bmap, t1), uc) }; return nil }()
		rtj := func() any { if (!(lj1 == nil)) { return xaBeWasmDmRtJump(alGet(bmap, f1), uc) }; return nil }()
		lj2 := func() any { if ((!(lj1 == nil)) && (rtj == nil)) { return xaBeWasmDmLoadJump(alGet(bmap, f1), uc) }; return nil }()
		rv := alCat("__wdm_", alStr(nid))
		if (!(sbm == nil)) {
			return xaBeWasmDmPass1(
				blks,
				alWrap((bi + 1)),
				nb,
				bmap,
				uc,
				icm,
				s104m,
				vbitsm,
				usarm,
				fixm,
				alPut(vt, rv, []any{rv, "val", nil}),
				alWrap((nid + 1)),
				alCons(xaBeWasmDmMkBlk(
					b,
					xaBeWasmGdPrefixRev(insts, 0, alWrap((ni - nth(0, sbm))), nil),
					rv,
					nth(1, sbm),
					nth(2, sbm),
					nth(3, sbm),
					nth(4, sbm),
					tsrc,
				), acc),
			)
		} else if (!(t5m == nil)) {
			p0 := xaBeWasmGdKeepTail(
				insts,
				ni,
				nth(1, tt),
				nth(2, tt),
				nth(3, tt),
				uc,
				xaBeWasmGdPrefixRev(insts, 0, alWrap((ni - 3)), nil),
			)
			return xaBeWasmDmPass1(
				blks,
				alWrap((bi + 1)),
				nb,
				bmap,
				uc,
				icm,
				s104m,
				vbitsm,
				usarm,
				fixm,
				alPut(vt, rv, []any{rv, "val", nil}),
				alWrap((nid + 1)),
				alCons(xaBeWasmDmMkBlk(b, p0, rv, nth(0, t5m), nth(1, t5m), nth(2, t5m), nil, tsrc), acc),
			)
		} else if ((!(lj1 == nil)) &&
			(!(rtj == nil)) &&
			(nth(3, rtj) == nil) &&
			alEqual(alGet(s104m, cn), nth(0, lj1)) &&
			alEqual(nth(0, rtj), "rt_b_vec_ref") &&
			(xaListLen(nth(1, rtj)) == 2) &&
			alEq(xaAirVOpTag(alHead(nth(1, rtj))), alSym("var")) &&
			alEqual(xaAirVOpArg1(alHead(nth(1, rtj))), nth(0, lj1)) &&
			alEqual(nth(2, rtj), nth(2, lj1)) &&
			alEq(xaAirVOpTag(nth(1, nth(1, rtj))), alSym("var")) &&
			alTruthy(func() any {
				k := alGet(icm, xaAirVOpArg1(nth(1, nth(1, rtj))))
				return ((!(k == nil)) && (k >= 1) && alEqual(nth(1, lj1), alWrap((11 + alWrap((8 * k))))))
			}())) {
			k := alGet(icm, xaAirVOpArg1(nth(1, nth(1, rtj))))
			return xaBeWasmDmPass1(
				blks,
				alWrap((bi + 1)),
				nb,
				bmap,
				uc,
				icm,
				s104m,
				vbitsm,
				usarm,
				fixm,
				alPut(vt, rv, []any{rv, "val", nil}),
				alWrap((nid + 1)),
				alCons(xaBeWasmDmMkBlk(
					b,
					xaBeWasmGdPrefixRev(insts, 0, ni, nil),
					rv,
					func() any { if (k == 1) { return "rt_wasm_vref1" }; return "rt_b_vec_ref" }(),
					func() any { if (k == 1) { return []any{alHead(nth(1, rtj))} }; return nth(1, rtj) }(),
					nth(2, lj1),
					nil,
					tsrc,
				), acc),
			)
		} else if ((!(lj1 == nil)) &&
			(!(lj2 == nil)) &&
			alEqual(nth(0, lj1), alGet(s104m, cn)) &&
			alEqual(nth(0, lj2), nth(0, lj1)) &&
			alEqual(nth(2, lj1), nth(2, lj2)) &&
			alEqual(nth(1, lj1), 11) &&
			alEqual(nth(1, lj2), 3)) {
			return xaBeWasmDmPass1(
				blks,
				alWrap((bi + 1)),
				nb,
				bmap,
				uc,
				icm,
				s104m,
				vbitsm,
				usarm,
				fixm,
				alPut(vt, rv, []any{rv, "val", nil}),
				alWrap((nid + 1)),
				alCons(xaBeWasmDmMkBlk(
					b,
					xaBeWasmGdPrefixRev(insts, 0, ni, nil),
					rv,
					"rt_wasm_vref0",
					[]any{[]any{alSym("var"), nth(0, lj1)}},
					nth(2, lj1),
					nil,
					tsrc,
				), acc),
			)
		} else {
			return xaBeWasmDmPass1(
				blks,
				alWrap((bi + 1)),
				nb,
				bmap,
				uc,
				icm,
				s104m,
				vbitsm,
				usarm,
				fixm,
				vt,
				nid,
				alCons(b, acc),
			)
		}
	}
}

// Pass 2 of diamond outlining: collapse known-vec `sub == 104` `vec-len` diamonds once `is104` has no external uses.
// local
func xaBeWasmDmPass2(blks any, bi any, nb any, bmap any, uc any, vt any, nid any, acc any) any {
	if (bi >= nb) {
		return []any{xaAirListToVec(reverse(acc)), vt, nid}
	} else {
		b := xaAirVBlkAt(blks, bi)
		insts := xaAirBlkInsts(b)
		ni := xaAirVNinsts(insts)
		tm := xaAirBlkTerm(b)
		ta := func() any { if ((!(tm == nil)) && alEqual(alStr(xaAirTermOp(tm)), "br")) { return xaAirTermArgs(tm) }; return nil }()
		hit := func() any {
			if ((ni >= 3) &&
				(xaListLen(ta) == 3) &&
				alEq(xaAirVOpTag(nth(0, ta)), alSym("var")) &&
				(nth(2, nth(1, ta)) == nil) &&
				(nth(2, nth(2, ta)) == nil)) {
				i0 := xaAirVInstAt(insts, alWrap((ni - 3)))
				i1 := xaAirVInstAt(insts, alWrap((ni - 2)))
				i2 := xaAirVInstAt(insts, alWrap((ni - 1)))
				hv := xaBeWasmGdDst(i0)
				sv := xaBeWasmGdDst(i1)
				c1 := xaBeWasmGdDst(i2)
				a0 := xaAirInstArgs(i0)
				a1 := xaAirInstArgs(i1)
				a2 := xaAirInstArgs(i2)
				b104 := alGet(bmap, nth(1, nth(1, ta)))
				braw := alGet(bmap, nth(1, nth(2, ta)))
				j := func() any {
					if ((!(b104 == nil)) &&
						(!(xaAirBlkTerm(b104) == nil)) &&
						alEqual(alStr(xaAirTermOp(xaAirBlkTerm(b104))), "jump")) {
						return nth(1, alHead(xaAirTermArgs(xaAirBlkTerm(b104))))
					} else {
						return nil
					}
				}()
				if (alTruthy(hv) &&
					alTruthy(sv) &&
					alTruthy(c1) &&
					alTruthy(j) &&
					alEqual(xaAirVOpArg1(nth(0, ta)), c1) &&
					alEqual(alGet(uc, hv), 2) &&
					alEqual(alGet(uc, sv), 1) &&
					alEqual(alGet(uc, c1), 1) &&
					alEqual(alStr(xaAirInstOp(i0)), "l.load") &&
					(xaListLen(a0) == 3) &&
					alEqual(xaAirVOpArg1(nth(0, a0)), "i64") &&
					alEq(xaAirVOpTag(nth(1, a0)), alSym("var")) &&
					alEq(xaAirVOpTag(nth(2, a0)), alSym("imm-i")) &&
					alEqual(xaAirVOpArg1(nth(2, a0)), -5) &&
					alEqual(alStr(xaAirInstOp(i1)), "l.and") &&
					(xaListLen(a1) == 2) &&
					alEq(xaAirVOpTag(nth(0, a1)), alSym("var")) &&
					alEqual(xaAirVOpArg1(nth(0, a1)), hv) &&
					alEq(xaAirVOpTag(nth(1, a1)), alSym("imm-i")) &&
					alEqual(xaAirVOpArg1(nth(1, a1)), 248) &&
					alEqual(alStr(xaAirInstOp(i2)), "l.eq") &&
					(xaListLen(a2) == 2) &&
					alEq(xaAirVOpTag(nth(0, a2)), alSym("var")) &&
					alEqual(xaAirVOpArg1(nth(0, a2)), sv) &&
					alEq(xaAirVOpTag(nth(1, a2)), alSym("imm-i")) &&
					alEqual(xaAirVOpArg1(nth(1, a2)), 104) &&
					alTruthy(xaBeWasmDmVeclenArmsP(b104, braw, xaAirVOpArg1(nth(1, a0)), hv, j, uc))) {
					return alCons(xaAirVOpArg1(nth(1, a0)), j)
				} else {
					return nil
				}
			} else {
				return nil
			}
		}()
		if (!(hit == nil)) {
			rv := alCat("__wdm_", alStr(nid))
			return xaBeWasmDmPass2(
				blks,
				alWrap((bi + 1)),
				nb,
				bmap,
				uc,
				alPut(vt, rv, []any{rv, "val", nil}),
				alWrap((nid + 1)),
				alCons(xaBeWasmDmMkBlk(
					b,
					xaBeWasmGdPrefixRev(insts, 0, alWrap((ni - 3)), nil),
					rv,
					"rt_b_vec_len",
					[]any{[]any{alSym("var"), alHead(hit)}},
					alTail(hit),
					nil,
					xaAirTermSrc(tm),
				), acc),
			)
		} else {
			return xaBeWasmDmPass2(blks, alWrap((bi + 1)), nb, bmap, uc, vt, nid, alCons(b, acc))
		}
	}
}

// Apply compact Wasm32 fast/slow diamond outlining across all functions in `fns`.
func xaBeWasmDietDiamondsFns(fns any, acc any) any {
	if (fns == nil) {
		return reverse(acc)
	} else {
		fn := alHead(fns)
		blks0 := xaAirFnBlocks(fn)
		nb := xaAirVNblks(blks0)
		return xaBeWasmDietDiamondsFns(
			alTail(fns),
			alCons(func() any {
				if (nb <= 1) {
					return fn
				} else {
					sc0 := xaBeWasmGdScanBlks(blks0, 0, nb, map[any]any{}, map[any]any{})
					dm0 := xaBeWasmDmScanBlks(
						blks0,
						0,
						nb,
						map[any]any{},
						map[any]any{},
						map[any]any{},
						map[any]any{},
						map[any]any{},
						map[any]any{},
						map[any]any{},
					)
					vt0 := func() any {
						v := xaAirFnValtbl(fn)
						if (v == nil) {
							return map[any]any{}
						} else {
							return v
						}
					}()
					r1 := xaBeWasmDmPass1(
						blks0,
						0,
						nb,
						alHead(sc0),
						alTail(sc0),
						nth(0, dm0),
						nth(3, dm0),
						nth(4, dm0),
						nth(5, dm0),
						nth(6, dm0),
						vt0,
						0,
						nil,
					)
					sc1 := xaBeWasmGdScanBlks(nth(0, r1), 0, nb, map[any]any{}, map[any]any{})
					r2 := xaBeWasmDmPass2(nth(0, r1), 0, nb, alHead(sc1), alTail(sc1), nth(1, r1), nth(2, r1), nil)
					return xaAirMkFn(
						xaAirFnName(fn),
						xaAirFnParams(fn),
						xaAirFnRets(fn),
						xaAirFnEffects(fn),
						xaAirFnCaps(fn),
						nth(0, r2),
						nth(1, r2),
						xaAirFnValord(fn),
						xaAirFnBlkidx(fn),
						xaAirFnAttrs(fn),
					)
				}
			}(), acc),
		)
	}
}

// AIR fixture (part A) with negative diamond/bounds/strbuf/veclen counterexamples that MUST NOT outline.
// local
func xaBeWasmDietNegFixtureA() any {
	return []any{
		alSym("air-module"),
		alSym("wasmdietnega"),
		[]any{
			alSym("func"),
			alSym("neg_stricter_bounds"),
			[]any{[]any{alSym("v"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("attrs"),
				[]any{
					alSym("effects"),
					alSym("read"),
					alSym("write"),
					alSym("alloc"),
					alSym("move"),
					alSym("hp"),
					alSym("trap"),
					alSym("div"),
					alSym("noreturn"),
				},
				[]any{alSym("caps")},
			},
			[]any{
				alSym("block"),
				alSym("entry"),
				[]any{[]any{alSym("v"), alSym("val")}},
				[]any{
					alSym("="),
					[]any{alSym("c1"), alSym("val")},
					[]any{alSym("h.const"), []any{alSym("i"), 1}},
				},
				[]any{alSym("="), []any{alSym("w"), alSym("i64")}, []any{alSym("l.val.bits"), alSym("v")}},
				[]any{
					alSym("="),
					[]any{alSym("tg"), alSym("i64")},
					[]any{alSym("l.and"), alSym("w"), []any{alSym("i"), 7}},
				},
				[]any{
					alSym("="),
					[]any{alSym("is5"), alSym("b1")},
					[]any{alSym("l.eq"), alSym("tg"), []any{alSym("i"), 5}},
				},
				[]any{alSym("br"), alSym("is5"), alSym("bsub"), alSym("bc")},
			},
			[]any{
				alSym("block"),
				alSym("bsub"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("h"), alSym("i64")},
					[]any{alSym("l.load"), []any{alSym("type"), alSym("i64")}, alSym("v"), []any{alSym("i"), -5}},
				},
				[]any{
					alSym("="),
					[]any{alSym("s"), alSym("i64")},
					[]any{alSym("l.and"), alSym("h"), []any{alSym("i"), 248}},
				},
				[]any{
					alSym("="),
					[]any{alSym("i104"), alSym("b1")},
					[]any{alSym("l.eq"), alSym("s"), []any{alSym("i"), 104}},
				},
				[]any{alSym("br"), alSym("i104"), alSym("bt"), alSym("bc")},
			},
			[]any{
				alSym("block"),
				alSym("bt"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("ln"), alSym("i64")},
					[]any{alSym("l.load"), []any{alSym("type"), alSym("i64")}, alSym("v"), []any{alSym("i"), 3}},
				},
				[]any{
					alSym("="),
					[]any{alSym("ok"), alSym("b1")},
					[]any{alSym("l.ult"), []any{alSym("i"), 2}, alSym("ln")},
				},
				[]any{alSym("br"), alSym("ok"), alSym("bld"), alSym("btr")},
			},
			[]any{
				alSym("block"),
				alSym("bld"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("r"), alSym("val")},
					[]any{alSym("l.load"), []any{alSym("type"), alSym("val")}, alSym("v"), []any{alSym("i"), 19}},
				},
				[]any{alSym("jump"), alSym("bj"), alSym("r")},
			},
			[]any{
				alSym("block"),
				alSym("btr"),
				nil,
				[]any{alSym("trap"), []any{alSym("sym"), alSym("bounds")}},
			},
			[]any{
				alSym("block"),
				alSym("bc"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("r2"), alSym("val")},
					[]any{alSym("call.rt"), []any{alSym("sym"), alSym("rt_b_vec_ref")}, alSym("v"), alSym("c1")},
				},
				[]any{alSym("jump"), alSym("bj"), alSym("r2")},
			},
			[]any{
				alSym("block"),
				alSym("bj"),
				[]any{[]any{alSym("res"), alSym("val")}},
				[]any{alSym("ret"), alSym("res")},
			},
		},
		[]any{
			alSym("func"),
			alSym("neg_k1_unrel"),
			[]any{[]any{alSym("v"), alSym("val")}, []any{alSym("p"), alSym("b1")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("attrs"),
				[]any{
					alSym("effects"),
					alSym("read"),
					alSym("write"),
					alSym("alloc"),
					alSym("move"),
					alSym("hp"),
					alSym("trap"),
					alSym("div"),
					alSym("noreturn"),
				},
				[]any{alSym("caps")},
			},
			[]any{
				alSym("block"),
				alSym("entry"),
				[]any{[]any{alSym("v"), alSym("val")}, []any{alSym("p"), alSym("b1")}},
				[]any{
					alSym("="),
					[]any{alSym("c1"), alSym("val")},
					[]any{alSym("h.const"), []any{alSym("i"), 1}},
				},
				[]any{alSym("br"), alSym("p"), alSym("bld"), alSym("bc")},
			},
			[]any{
				alSym("block"),
				alSym("bld"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("r"), alSym("val")},
					[]any{alSym("l.load"), []any{alSym("type"), alSym("val")}, alSym("v"), []any{alSym("i"), 19}},
				},
				[]any{alSym("jump"), alSym("bj"), alSym("r")},
			},
			[]any{
				alSym("block"),
				alSym("bc"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("r2"), alSym("val")},
					[]any{alSym("call.rt"), []any{alSym("sym"), alSym("rt_b_vec_ref")}, alSym("v"), alSym("c1")},
				},
				[]any{alSym("jump"), alSym("bj"), alSym("r2")},
			},
			[]any{
				alSym("block"),
				alSym("bj"),
				[]any{[]any{alSym("res"), alSym("val")}},
				[]any{alSym("ret"), alSym("res")},
			},
		},
		[]any{
			alSym("func"),
			alSym("neg_veclen_2arg"),
			[]any{[]any{alSym("v"), alSym("val")}, []any{alSym("ex"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), []any{alSym("effects"), alSym("read")}, []any{alSym("caps")}},
			[]any{
				alSym("block"),
				alSym("entry"),
				[]any{[]any{alSym("v"), alSym("val")}, []any{alSym("ex"), alSym("i64")}},
				[]any{
					alSym("="),
					[]any{alSym("h"), alSym("i64")},
					[]any{alSym("l.load"), []any{alSym("type"), alSym("i64")}, alSym("v"), []any{alSym("i"), -5}},
				},
				[]any{
					alSym("="),
					[]any{alSym("s"), alSym("i64")},
					[]any{alSym("l.and"), alSym("h"), []any{alSym("i"), 248}},
				},
				[]any{
					alSym("="),
					[]any{alSym("i104"), alSym("b1")},
					[]any{alSym("l.eq"), alSym("s"), []any{alSym("i"), 104}},
				},
				[]any{alSym("br"), alSym("i104"), alSym("b104"), alSym("braw")},
			},
			[]any{
				alSym("block"),
				alSym("b104"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("d0"), alSym("i64")},
					[]any{alSym("l.load"), []any{alSym("type"), alSym("i64")}, alSym("v"), []any{alSym("i"), 3}},
				},
				[]any{
					alSym("="),
					[]any{alSym("d1"), alSym("i64")},
					[]any{alSym("l.shl"), alSym("d0"), []any{alSym("i"), 3}},
				},
				[]any{alSym("="), []any{alSym("d2"), alSym("val")}, []any{alSym("l.fix.word"), alSym("d1")}},
				[]any{alSym("jump"), alSym("bj"), alSym("d2"), alSym("ex")},
			},
			[]any{
				alSym("block"),
				alSym("braw"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("e0"), alSym("i64")},
					[]any{alSym("l.shr"), alSym("h"), []any{alSym("i"), 8}},
				},
				[]any{
					alSym("="),
					[]any{alSym("e1"), alSym("i64")},
					[]any{alSym("l.sub"), alSym("e0"), []any{alSym("i"), 8}},
				},
				[]any{alSym("="), []any{alSym("e2"), alSym("val")}, []any{alSym("l.fix.word"), alSym("e1")}},
				[]any{alSym("jump"), alSym("bj"), alSym("e2"), alSym("ex")},
			},
			[]any{
				alSym("block"),
				alSym("bj"),
				[]any{[]any{alSym("res"), alSym("val")}, []any{alSym("y"), alSym("i64")}},
				[]any{alSym("ret"), alSym("res")},
			},
		},
		[]any{
			alSym("func"),
			alSym("neg_sb_extra"),
			[]any{[]any{alSym("sb"), alSym("val")}, []any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("attrs"),
				[]any{
					alSym("effects"),
					alSym("read"),
					alSym("write"),
					alSym("alloc"),
					alSym("move"),
					alSym("hp"),
					alSym("trap"),
					alSym("div"),
					alSym("noreturn"),
				},
				[]any{alSym("caps")},
			},
			[]any{
				alSym("block"),
				alSym("entry"),
				[]any{[]any{alSym("sb"), alSym("val")}, []any{alSym("x"), alSym("val")}},
				[]any{
					alSym("="),
					[]any{alSym("s0"), alSym("i64")},
					[]any{
						alSym("l.tc.load"),
						[]any{alSym("type"), alSym("i64")},
						[]any{alSym("sym"), alSym("sandbox")},
					},
				},
				[]any{
					alSym("="),
					[]any{alSym("c0"), alSym("b1")},
					[]any{alSym("l.ne"), alSym("s0"), []any{alSym("i"), 2}},
				},
				[]any{alSym("br"), alSym("c0"), alSym("bw"), alSym("bc")},
			},
			[]any{
				alSym("block"),
				alSym("bw"),
				nil,
				[]any{alSym("="), []any{alSym("vw"), alSym("i64")}, []any{alSym("l.val.bits"), alSym("sb")}},
				[]any{
					alSym("="),
					[]any{alSym("ob"), alSym("i64")},
					[]any{alSym("l.sub"), alSym("vw"), []any{alSym("i"), 5}},
				},
				[]any{
					alSym("="),
					[]any{alSym("ow"), alSym("i64")},
					[]any{alSym("call.rt"), []any{alSym("sym"), alSym("rt_w1d_vec_writable")}, alSym("ob")},
				},
				[]any{
					alSym("="),
					[]any{alSym("cw"), alSym("b1")},
					[]any{alSym("l.ne"), alSym("ow"), []any{alSym("i"), 0}},
				},
				[]any{alSym("br"), alSym("cw"), alSym("bcap"), alSym("bc")},
			},
			[]any{
				alSym("block"),
				alSym("bcap"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("nr"), alSym("i64")},
					[]any{alSym("l.load"), []any{alSym("type"), alSym("i64")}, alSym("sb"), []any{alSym("i"), 3}},
				},
				[]any{
					alSym("="),
					[]any{alSym("cp"), alSym("i64")},
					[]any{alSym("l.load"), []any{alSym("type"), alSym("i64")}, alSym("sb"), []any{alSym("i"), 11}},
				},
				[]any{
					alSym("="),
					[]any{alSym("cc"), alSym("b1")},
					[]any{alSym("l.ult"), alSym("nr"), alSym("cp")},
				},
				[]any{alSym("br"), alSym("cc"), alSym("bst"), alSym("bc")},
			},
			[]any{
				alSym("block"),
				alSym("bst"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("b8"), alSym("i8")},
					[]any{alSym("l.trunc"), []any{alSym("type"), alSym("i8")}, []any{alSym("i"), 99}},
				},
				[]any{
					alSym("l.storex"),
					[]any{alSym("type"), alSym("i8")},
					alSym("sb"),
					alSym("nr"),
					[]any{alSym("i"), 1},
					[]any{alSym("i"), 19},
					alSym("b8"),
				},
				[]any{
					alSym("="),
					[]any{alSym("n1"), alSym("i64")},
					[]any{alSym("l.add"), alSym("nr"), []any{alSym("i"), 1}},
				},
				[]any{
					alSym("l.store"),
					[]any{alSym("type"), alSym("i64")},
					alSym("sb"),
					[]any{alSym("i"), 3},
					alSym("n1"),
				},
				[]any{alSym("jump"), alSym("bj"), alSym("sb")},
			},
			[]any{
				alSym("block"),
				alSym("bc"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("r"), alSym("val")},
					[]any{
						alSym("call.rt"),
						[]any{alSym("sym"), alSym("rt_fbip_strbuf_push_byte")},
						alSym("sb"),
						alSym("x"),
					},
				},
				[]any{alSym("jump"), alSym("bj"), alSym("r")},
			},
			[]any{
				alSym("block"),
				alSym("bj"),
				[]any{[]any{alSym("res"), alSym("val")}},
				[]any{alSym("ret"), alSym("res")},
			},
		},
		[]any{
			alSym("func"),
			alSym("neg_sb_nonpwf"),
			[]any{[]any{alSym("sb"), alSym("val")}, []any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("attrs"),
				[]any{
					alSym("effects"),
					alSym("read"),
					alSym("write"),
					alSym("alloc"),
					alSym("move"),
					alSym("hp"),
					alSym("trap"),
					alSym("div"),
					alSym("noreturn"),
				},
				[]any{alSym("caps")},
			},
			[]any{
				alSym("block"),
				alSym("entry"),
				[]any{[]any{alSym("sb"), alSym("val")}, []any{alSym("x"), alSym("val")}},
				[]any{
					alSym("="),
					[]any{alSym("s0"), alSym("i64")},
					[]any{
						alSym("l.tc.load"),
						[]any{alSym("type"), alSym("i64")},
						[]any{alSym("sym"), alSym("sandbox")},
					},
				},
				[]any{
					alSym("="),
					[]any{alSym("c0"), alSym("b1")},
					[]any{alSym("l.ne"), alSym("s0"), []any{alSym("i"), 2}},
				},
				[]any{alSym("br"), alSym("c0"), alSym("bw"), alSym("bc")},
			},
			[]any{
				alSym("block"),
				alSym("bw"),
				nil,
				[]any{alSym("="), []any{alSym("vw"), alSym("i64")}, []any{alSym("l.val.bits"), alSym("sb")}},
				[]any{
					alSym("="),
					[]any{alSym("ob"), alSym("i64")},
					[]any{alSym("l.sub"), alSym("vw"), []any{alSym("i"), 5}},
				},
				[]any{
					alSym("="),
					[]any{alSym("ow"), alSym("i64")},
					[]any{alSym("call.rt"), []any{alSym("sym"), alSym("rt_w1d_vec_writable")}, alSym("ob")},
				},
				[]any{
					alSym("="),
					[]any{alSym("cw"), alSym("b1")},
					[]any{alSym("l.ne"), alSym("ow"), []any{alSym("i"), 0}},
				},
				[]any{alSym("br"), alSym("cw"), alSym("bcap"), alSym("bc")},
			},
			[]any{
				alSym("block"),
				alSym("bcap"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("nr"), alSym("i64")},
					[]any{alSym("l.load"), []any{alSym("type"), alSym("i64")}, alSym("sb"), []any{alSym("i"), 3}},
				},
				[]any{
					alSym("="),
					[]any{alSym("cp"), alSym("i64")},
					[]any{alSym("l.load"), []any{alSym("type"), alSym("i64")}, alSym("sb"), []any{alSym("i"), 11}},
				},
				[]any{
					alSym("="),
					[]any{alSym("cc"), alSym("b1")},
					[]any{alSym("l.ult"), alSym("nr"), alSym("cp")},
				},
				[]any{alSym("br"), alSym("cc"), alSym("bst"), alSym("bc")},
			},
			[]any{
				alSym("block"),
				alSym("bst"),
				nil,
				[]any{alSym("="), []any{alSym("xw"), alSym("i64")}, []any{alSym("l.val.bits"), alSym("x")}},
				[]any{
					alSym("="),
					[]any{alSym("rv"), alSym("i64")},
					[]any{alSym("l.sar"), alSym("xw"), []any{alSym("i"), 3}},
				},
				[]any{
					alSym("="),
					[]any{alSym("b8"), alSym("i8")},
					[]any{alSym("l.trunc"), []any{alSym("type"), alSym("i8")}, alSym("rv")},
				},
				[]any{
					alSym("l.storex"),
					[]any{alSym("type"), alSym("i8")},
					alSym("sb"),
					alSym("nr"),
					[]any{alSym("i"), 1},
					[]any{alSym("i"), 19},
					alSym("b8"),
				},
				[]any{
					alSym("="),
					[]any{alSym("n1"), alSym("i64")},
					[]any{alSym("l.add"), alSym("nr"), []any{alSym("i"), 1}},
				},
				[]any{
					alSym("l.store"),
					[]any{alSym("type"), alSym("i64")},
					alSym("sb"),
					[]any{alSym("i"), 3},
					alSym("n1"),
				},
				[]any{alSym("jump"), alSym("bj"), alSym("sb"), []any{alSym("i"), 42}},
			},
			[]any{
				alSym("block"),
				alSym("bc"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("r"), alSym("val")},
					[]any{
						alSym("call.rt"),
						[]any{alSym("sym"), alSym("rt_fbip_strbuf_push_byte")},
						alSym("sb"),
						alSym("x"),
					},
				},
				[]any{alSym("jump"), alSym("bj"), alSym("r"), []any{alSym("i"), 0}},
			},
			[]any{
				alSym("block"),
				alSym("bj"),
				[]any{[]any{alSym("res"), alSym("val")}, []any{alSym("liveflag"), alSym("i64")}},
				[]any{alSym("ret"), alSym("res")},
			},
		},
	}
}

// AIR fixture (part B) with negative match2/ADT/const-ret counterexamples and valid positive patterns.
// local
func xaBeWasmDietNegFixtureB() any {
	return []any{
		alSym("air-module"),
		alSym("wasmdietnegb"),
		[]any{alSym("data"), alSym("str_rt"), alSym("string"), "Runtime type error"},
		[]any{alSym("data"), alSym("str_ma"), alSym("string"), "corrupted ADT arity"},
		[]any{alSym("data"), alSym("str_mf"), alSym("string"), "Match failure"},
		[]any{
			alSym("func"),
			alSym("neg_match2_esc"),
			[]any{[]any{alSym("v"), alSym("val")}, []any{alSym("vl"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("attrs"),
				[]any{
					alSym("effects"),
					alSym("read"),
					alSym("write"),
					alSym("alloc"),
					alSym("move"),
					alSym("hp"),
					alSym("trap"),
					alSym("div"),
					alSym("noreturn"),
				},
				[]any{alSym("caps")},
			},
			[]any{
				alSym("block"),
				alSym("entry"),
				[]any{[]any{alSym("v"), alSym("val")}, []any{alSym("vl"), alSym("val")}},
				[]any{alSym("="), []any{alSym("lb"), alSym("i64")}, []any{alSym("l.val.bits"), alSym("vl")}},
				[]any{
					alSym("="),
					[]any{alSym("c0"), alSym("b1")},
					[]any{alSym("l.ge"), alSym("lb"), []any{alSym("i"), 8}},
				},
				[]any{alSym("br"), alSym("c0"), alSym("brt"), alSym("bmf")},
			},
			[]any{
				alSym("block"),
				alSym("brt"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("r"), alSym("val")},
					[]any{alSym("call.rt"), []any{alSym("sym"), alSym("rt_wasm_vref0")}, alSym("v")},
				},
				[]any{alSym("jump"), alSym("bt"), alSym("r")},
			},
			[]any{
				alSym("block"),
				alSym("bt"),
				[]any{[]any{alSym("tp"), alSym("val")}},
				[]any{alSym("="), []any{alSym("eb"), alSym("i64")}, []any{alSym("l.val.bits"), alSym("tp")}},
				[]any{
					alSym("="),
					[]any{alSym("ce0"), alSym("b1")},
					[]any{alSym("l.eq"), alSym("eb"), []any{alSym("i"), 80}},
				},
				[]any{alSym("br"), alSym("ce0"), alSym("ch0"), alSym("cx1")},
			},
			[]any{
				alSym("block"),
				alSym("ch0"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("ci0"), alSym("b1")},
					[]any{alSym("l.eq"), alSym("lb"), []any{alSym("i"), 16}},
				},
				[]any{alSym("br"), alSym("ci0"), alSym("a0"), alSym("bma")},
			},
			[]any{
				alSym("block"),
				alSym("cx1"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("xi1"), alSym("b1")},
					[]any{alSym("l.eq"), alSym("eb"), []any{alSym("i"), 88}},
				},
				[]any{alSym("br"), alSym("xi1"), alSym("ch1"), alSym("bmf")},
			},
			[]any{
				alSym("block"),
				alSym("ch1"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("ci1"), alSym("b1")},
					[]any{alSym("l.eq"), alSym("lb"), []any{alSym("i"), 16}},
				},
				[]any{alSym("br"), alSym("ci1"), alSym("a1"), alSym("bma")},
			},
			[]any{alSym("block"), alSym("a0"), nil, []any{alSym("ret"), alSym("tp")}},
			[]any{alSym("block"), alSym("a1"), nil, []any{alSym("ret"), alSym("v")}},
			[]any{
				alSym("block"),
				alSym("bma"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("em"), alSym("val")},
					[]any{alSym("h.const"), []any{alSym("data"), alSym("str_ma")}},
				},
				[]any{alSym("trap"), []any{alSym("sym"), alSym("user")}, alSym("em")},
			},
			[]any{
				alSym("block"),
				alSym("bmf"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("ef"), alSym("val")},
					[]any{alSym("h.const"), []any{alSym("data"), alSym("str_mf")}},
				},
				[]any{alSym("trap"), []any{alSym("sym"), alSym("user")}, alSym("ef")},
			},
		},
		[]any{
			alSym("func"),
			alSym("neg_adt_inv"),
			[]any{[]any{alSym("a"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("attrs"),
				[]any{
					alSym("effects"),
					alSym("read"),
					alSym("write"),
					alSym("alloc"),
					alSym("move"),
					alSym("hp"),
					alSym("trap"),
					alSym("div"),
					alSym("noreturn"),
				},
				[]any{alSym("caps")},
			},
			[]any{
				alSym("block"),
				alSym("entry"),
				[]any{[]any{alSym("a"), alSym("val")}},
				[]any{alSym("="), []any{alSym("l0"), alSym("i64")}, []any{alSym("l.val.bits"), alSym("a")}},
				[]any{
					alSym("="),
					[]any{alSym("l1"), alSym("i64")},
					[]any{alSym("l.and"), alSym("l0"), []any{alSym("i"), 7}},
				},
				[]any{
					alSym("="),
					[]any{alSym("l2"), alSym("b1")},
					[]any{alSym("l.eq"), alSym("l1"), []any{alSym("i"), 5}},
				},
				[]any{alSym("br"), alSym("l2"), alSym("lb0"), alSym("els1")},
			},
			[]any{
				alSym("block"),
				alSym("lb0"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("l3"), alSym("i64")},
					[]any{alSym("l.load"), []any{alSym("type"), alSym("i64")}, alSym("a"), []any{alSym("i"), -5}},
				},
				[]any{
					alSym("="),
					[]any{alSym("l4"), alSym("i64")},
					[]any{alSym("l.and"), alSym("l3"), []any{alSym("i"), 248}},
				},
				[]any{
					alSym("="),
					[]any{alSym("l5"), alSym("b1")},
					[]any{alSym("l.eq"), alSym("l4"), []any{alSym("i"), 104}},
				},
				[]any{alSym("br"), alSym("l5"), alSym("and2"), alSym("els1")},
			},
			[]any{
				alSym("block"),
				alSym("and2"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("l8"), alSym("i64")},
					[]any{alSym("l.load"), []any{alSym("type"), alSym("i64")}, alSym("a"), []any{alSym("i"), 3}},
				},
				[]any{
					alSym("="),
					[]any{alSym("c8"), alSym("b1")},
					[]any{alSym("l.ge"), alSym("l8"), []any{alSym("i"), 1}},
				},
				[]any{alSym("br"), alSym("c8"), alSym("and4"), alSym("els1")},
			},
			[]any{
				alSym("block"),
				alSym("and4"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("v10"), alSym("val")},
					[]any{alSym("l.load"), []any{alSym("type"), alSym("val")}, alSym("a"), []any{alSym("i"), 11}},
				},
				[]any{alSym("="), []any{alSym("l11"), alSym("i64")}, []any{alSym("l.val.bits"), alSym("v10")}},
				[]any{
					alSym("="),
					[]any{alSym("l12"), alSym("i64")},
					[]any{alSym("l.and"), alSym("l11"), []any{alSym("i"), 7}},
				},
				[]any{
					alSym("="),
					[]any{alSym("c11"), alSym("b1")},
					[]any{alSym("l.eq"), alSym("l12"), []any{alSym("i"), 0}},
				},
				[]any{alSym("br"), alSym("c11"), alSym("and6"), alSym("lb3")},
			},
			[]any{
				alSym("block"),
				alSym("and6"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("c14"), alSym("b1")},
					[]any{alSym("l.ge"), alSym("l11"), []any{alSym("i"), 80}},
				},
				[]any{alSym("br"), alSym("c14"), alSym("and7"), []any{alSym("lb4"), alSym("c11")}},
			},
			[]any{
				alSym("block"),
				alSym("and7"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("c16"), alSym("b1")},
					[]any{alSym("l.lt"), alSym("l11"), []any{alSym("i"), 96}},
				},
				[]any{alSym("br"), alSym("c16"), alSym("ok"), []any{alSym("lb4"), alSym("c11")}},
			},
			[]any{
				alSym("block"),
				alSym("lb3"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("l18"), alSym("b1")},
					[]any{alSym("l.eq"), alSym("l12"), []any{alSym("i"), 6}},
				},
				[]any{alSym("br"), alSym("l18"), alSym("and8"), alSym("els1")},
			},
			[]any{
				alSym("block"),
				alSym("lb4"),
				[]any{[]any{alSym("l19"), alSym("b1")}},
				[]any{alSym("br"), alSym("l19"), alSym("and8"), alSym("els1")},
			},
			[]any{
				alSym("block"),
				alSym("and8"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("v19"), alSym("val")},
					[]any{alSym("h.const"), []any{alSym("i"), 10}},
				},
				[]any{alSym("br"), alSym("c11"), alSym("lb5"), alSym("lb6")},
			},
			[]any{
				alSym("block"),
				alSym("lb5"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("l26"), alSym("b1")},
					[]any{alSym("l.ge"), alSym("l11"), []any{alSym("i"), 80}},
				},
				[]any{alSym("br"), alSym("l26"), alSym("and9"), alSym("els1")},
			},
			[]any{
				alSym("block"),
				alSym("lb6"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("l27"), alSym("val")},
					[]any{alSym("call.rt"), []any{alSym("sym"), alSym("rt_b_ge")}, alSym("v10"), alSym("v19")},
				},
				[]any{alSym("="), []any{alSym("l28"), alSym("i64")}, []any{alSym("l.val.bits"), alSym("l27")}},
				[]any{
					alSym("="),
					[]any{alSym("l29"), alSym("b1")},
					[]any{alSym("l.ne"), alSym("l28"), []any{alSym("i"), 7}},
				},
				[]any{alSym("br"), alSym("l29"), alSym("and9"), alSym("els1")},
			},
			[]any{
				alSym("block"),
				alSym("and9"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("v21"), alSym("val")},
					[]any{alSym("h.const"), []any{alSym("i"), 12}},
				},
				[]any{alSym("="), []any{alSym("l30"), alSym("i64")}, []any{alSym("l.val.bits"), alSym("v10")}},
				[]any{
					alSym("="),
					[]any{alSym("l31"), alSym("i64")},
					[]any{alSym("l.and"), alSym("l30"), []any{alSym("i"), 7}},
				},
				[]any{
					alSym("="),
					[]any{alSym("l32"), alSym("b1")},
					[]any{alSym("l.eq"), alSym("l31"), []any{alSym("i"), 0}},
				},
				[]any{alSym("br"), alSym("l32"), alSym("lb8"), alSym("lb9")},
			},
			[]any{
				alSym("block"),
				alSym("lb8"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("l33"), alSym("b1")},
					[]any{alSym("l.lt"), alSym("l30"), []any{alSym("i"), 96}},
				},
				[]any{alSym("br"), alSym("l33"), alSym("ok"), alSym("els1")},
			},
			[]any{
				alSym("block"),
				alSym("lb9"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("l34"), alSym("val")},
					[]any{alSym("call.rt"), []any{alSym("sym"), alSym("rt_b_lt")}, alSym("v10"), alSym("v21")},
				},
				[]any{alSym("="), []any{alSym("l35"), alSym("i64")}, []any{alSym("l.val.bits"), alSym("l34")}},
				[]any{
					alSym("="),
					[]any{alSym("l36"), alSym("b1")},
					[]any{alSym("l.eq"), alSym("l35"), []any{alSym("i"), 7}},
				},
				[]any{alSym("br"), alSym("l36"), alSym("ok"), alSym("els1")},
			},
			[]any{alSym("block"), alSym("ok"), nil, []any{alSym("ret"), alSym("a")}},
			[]any{
				alSym("block"),
				alSym("els1"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("er"), alSym("val")},
					[]any{alSym("h.const"), []any{alSym("data"), alSym("str_rt")}},
				},
				[]any{alSym("trap"), []any{alSym("sym"), alSym("user")}, alSym("er")},
			},
		},
		[]any{
			alSym("func"),
			alSym("neg_constret_coll"),
			[]any{[]any{alSym("p"), alSym("b1")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("attrs"),
				[]any{
					alSym("effects"),
					alSym("read"),
					alSym("write"),
					alSym("alloc"),
					alSym("move"),
					alSym("hp"),
					alSym("trap"),
					alSym("div"),
					alSym("noreturn"),
				},
				[]any{alSym("caps")},
			},
			[]any{
				alSym("block"),
				alSym("entry"),
				[]any{[]any{alSym("p"), alSym("b1")}},
				[]any{alSym("br"), alSym("p"), alSym("b0"), alSym("b1")},
			},
			[]any{
				alSym("block"),
				alSym("b0"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("x0"), alSym("val")},
					[]any{alSym("h.const"), []any{alSym("sym"), alSym("a,s:b")}},
				},
				[]any{
					alSym("="),
					[]any{alSym("x1"), alSym("val")},
					[]any{alSym("h.const"), []any{alSym("sym"), alSym("c")}},
				},
				[]any{
					alSym("="),
					[]any{alSym("r0"), alSym("val")},
					[]any{
						alSym("call.rt"),
						[]any{alSym("sym"), alSym("rt_alloc_vec2_wasm")},
						alSym("x0"),
						alSym("x1"),
					},
				},
				[]any{alSym("ret"), alSym("r0")},
			},
			[]any{
				alSym("block"),
				alSym("b1"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("y0"), alSym("val")},
					[]any{alSym("h.const"), []any{alSym("sym"), alSym("a")}},
				},
				[]any{
					alSym("="),
					[]any{alSym("y1"), alSym("val")},
					[]any{alSym("h.const"), []any{alSym("sym"), alSym("b,s:c")}},
				},
				[]any{
					alSym("="),
					[]any{alSym("r1"), alSym("val")},
					[]any{
						alSym("call.rt"),
						[]any{alSym("sym"), alSym("rt_alloc_vec2_wasm")},
						alSym("y0"),
						alSym("y1"),
					},
				},
				[]any{alSym("ret"), alSym("r1")},
			},
		},
		[]any{
			alSym("func"),
			alSym("pos_constret_same"),
			[]any{[]any{alSym("p"), alSym("b1")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), []any{alSym("effects")}, []any{alSym("caps")}},
			[]any{
				alSym("block"),
				alSym("entry"),
				[]any{[]any{alSym("p"), alSym("b1")}},
				[]any{alSym("br"), alSym("p"), alSym("b0"), alSym("b1")},
			},
			[]any{
				alSym("block"),
				alSym("b0"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("x0"), alSym("val")},
					[]any{alSym("h.const"), []any{alSym("i"), 7}},
				},
				[]any{alSym("ret"), alSym("x0")},
			},
			[]any{
				alSym("block"),
				alSym("b1"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("x1"), alSym("val")},
					[]any{alSym("h.const"), []any{alSym("i"), 7}},
				},
				[]any{alSym("ret"), alSym("x1")},
			},
		},
		[]any{
			alSym("func"),
			alSym("pos_match2_ok"),
			[]any{[]any{alSym("v"), alSym("val")}, []any{alSym("vl"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("attrs"),
				[]any{
					alSym("effects"),
					alSym("read"),
					alSym("write"),
					alSym("alloc"),
					alSym("move"),
					alSym("hp"),
					alSym("trap"),
					alSym("div"),
					alSym("noreturn"),
				},
				[]any{alSym("caps")},
			},
			[]any{
				alSym("block"),
				alSym("entry"),
				[]any{[]any{alSym("v"), alSym("val")}, []any{alSym("vl"), alSym("val")}},
				[]any{alSym("="), []any{alSym("lb"), alSym("i64")}, []any{alSym("l.val.bits"), alSym("vl")}},
				[]any{
					alSym("="),
					[]any{alSym("c0"), alSym("b1")},
					[]any{alSym("l.ge"), alSym("lb"), []any{alSym("i"), 8}},
				},
				[]any{alSym("br"), alSym("c0"), alSym("brt"), alSym("bmf")},
			},
			[]any{
				alSym("block"),
				alSym("brt"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("r"), alSym("val")},
					[]any{alSym("call.rt"), []any{alSym("sym"), alSym("rt_wasm_vref0")}, alSym("v")},
				},
				[]any{alSym("jump"), alSym("bt"), alSym("r")},
			},
			[]any{
				alSym("block"),
				alSym("bt"),
				[]any{[]any{alSym("tp"), alSym("val")}},
				[]any{alSym("="), []any{alSym("eb"), alSym("i64")}, []any{alSym("l.val.bits"), alSym("tp")}},
				[]any{
					alSym("="),
					[]any{alSym("ce0"), alSym("b1")},
					[]any{alSym("l.eq"), alSym("eb"), []any{alSym("i"), 80}},
				},
				[]any{alSym("br"), alSym("ce0"), alSym("ch0"), alSym("cx1")},
			},
			[]any{
				alSym("block"),
				alSym("ch0"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("ci0"), alSym("b1")},
					[]any{alSym("l.eq"), alSym("lb"), []any{alSym("i"), 16}},
				},
				[]any{alSym("br"), alSym("ci0"), alSym("a0"), alSym("bma")},
			},
			[]any{
				alSym("block"),
				alSym("cx1"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("xi1"), alSym("b1")},
					[]any{alSym("l.eq"), alSym("eb"), []any{alSym("i"), 88}},
				},
				[]any{alSym("br"), alSym("xi1"), alSym("ch1"), alSym("bmf")},
			},
			[]any{
				alSym("block"),
				alSym("ch1"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("ci1"), alSym("b1")},
					[]any{alSym("l.eq"), alSym("lb"), []any{alSym("i"), 16}},
				},
				[]any{alSym("br"), alSym("ci1"), alSym("a1"), alSym("bma")},
			},
			[]any{alSym("block"), alSym("a0"), nil, []any{alSym("ret"), alSym("v")}},
			[]any{alSym("block"), alSym("a1"), nil, []any{alSym("ret"), alSym("vl")}},
			[]any{
				alSym("block"),
				alSym("bma"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("em"), alSym("val")},
					[]any{alSym("h.const"), []any{alSym("data"), alSym("str_ma")}},
				},
				[]any{alSym("trap"), []any{alSym("sym"), alSym("user")}, alSym("em")},
			},
			[]any{
				alSym("block"),
				alSym("bmf"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("ef"), alSym("val")},
					[]any{alSym("h.const"), []any{alSym("data"), alSym("str_mf")}},
				},
				[]any{alSym("trap"), []any{alSym("sym"), alSym("user")}, alSym("ef")},
			},
		},
	}
}

// Return true iff AIR function `fn` contains a `call.rt` to `callee`.
// local
func xaBeWasmDietFnCallsP(fn any, callee any) any {
	blks := xaAirFnBlocks(fn)
	nb := xaAirVNblks(blks)
	return xaBeWasmDietBlksCallP(blks, 0, nb, callee)
}

// Scan `blks[bi..nb-1]` for a `call.rt` to `callee`.
// local
func xaBeWasmDietBlksCallP(blks any, bi any, nb any, callee any) any {
	if (bi >= nb) {
		return nil
	} else {
		is := xaAirBlkInsts(xaAirVBlkAt(blks, bi))
		ni := xaAirVNinsts(is)
		if alTruthy(xaBeWasmDietInstsCallP(is, 0, ni, callee)) {
			return true
		} else {
			return xaBeWasmDietBlksCallP(blks, alWrap((bi + 1)), nb, callee)
		}
	}
}

// Scan `insts[i..ni-1]` for a `call.rt` to `callee`.
// local
func xaBeWasmDietInstsCallP(insts any, i any, ni any, callee any) any {
	if (i >= ni) {
		return nil
	} else {
		ins := xaAirVInstAt(insts, i)
		a := xaAirInstArgs(ins)
		if (alEqual(alStr(xaAirInstOp(ins)), "call.rt") &&
			pairp(a) &&
			alEq(xaAirVOpTag(alHead(a)), alSym("imm-sym")) &&
			alEqual(alStr(xaAirVOpArg1(alHead(a))), callee)) {
			return true
		} else {
			return xaBeWasmDietInstsCallP(insts, alWrap((i + 1)), ni, callee)
		}
	}
}

// Normalize internal `"user_str"` traps back to `"user"` across `blks[bi..nb-1]` for post-diet AIR verification.
// local
func xaBeWasmDietNormUstrBlks(blks any, bi any, nb any, acc any) any {
	if (bi >= nb) {
		return xaAirListToVec(reverse(acc))
	} else {
		b := xaAirVBlkAt(blks, bi)
		tm := xaAirBlkTerm(b)
		ta := func() any { if ((!(tm == nil)) && alEqual(alStr(xaAirTermOp(tm)), "trap")) { return xaAirTermArgs(tm) }; return nil }()
		ntm := func() any {
			if ((xaListLen(ta) == 2) && alEqual(alStr(xaAirVOpArg1(alHead(ta))), "user_str")) {
				return xaAirMkTerm(
					"trap",
					[]any{[]any{alSym("imm-sym"), "user"}, nth(1, ta)},
					xaAirTermSrc(tm),
					xaAirTermAttrs(tm),
				)
			} else {
				return tm
			}
		}()
		return xaBeWasmDietNormUstrBlks(
			blks,
			alWrap((bi + 1)),
			nb,
			alCons(xaAirMkBlk(
				xaAirBlkId(b),
				xaAirBlkName(b),
				xaAirBlkParams(b),
				xaAirBlkInsts(b),
				ntm,
				xaAirBlkAttrs(b),
			), acc),
		)
	}
}

// Normalize `"user_str"` traps across all functions in `fns` for post-diet AIR verification.
// local
func xaBeWasmDietNormUstrFns(fns any, acc any) any {
	if (fns == nil) {
		return reverse(acc)
	} else {
		fn := alHead(fns)
		bs := xaAirFnBlocks(fn)
		return xaBeWasmDietNormUstrFns(
			alTail(fns),
			alCons(xaAirMkFn(
				xaAirFnName(fn),
				xaAirFnParams(fn),
				xaAirFnRets(fn),
				xaAirFnEffects(fn),
				xaAirFnCaps(fn),
				xaBeWasmDietNormUstrBlks(bs, 0, xaAirVNblks(bs), nil),
				xaAirFnValtbl(fn),
				xaAirFnValord(fn),
				xaAirFnBlkidx(fn),
				xaAirFnAttrs(fn),
			), acc),
		)
	}
}

// Verify post-diet AIR module `m` with `xa-air-verify-mod-opts` after normalizing internal `user_str` traps.
// local
func xaBeWasmDietVerifyPost(m any) any {
	m1 := xaAirMkMod(
		xaAirModName(m),
		xaAirModData(m),
		xaBeWasmDietNormUstrFns(xaAirModFuncs(m), nil),
		xaAirModAttrs(m),
	)
	chk := xaAirVerifyModOpts(m1, true)
	if alTruthy(alHead(chk)) {
		return true
	} else {
		panic(alCat("post-diet AIR verify failed: ", xaAirDrvJoinErrs(nth(1, chk), "")))
	}
}

// CLI self-test (`alien-compiler --call xa-be-wasm-diet-neg-selftest-cli`) verifying all negative diamond/guard/dedup
// counterexamples stay un-rewritten and positive rewrites pass `xa-air-verify-mod-opts` post-diet.
// !caps: (!io !try)
func xaBeWasmDietNegSelftestCli() any {
	pa := xaAirParseMod(xaBeWasmDietNegFixtureA())
	ma := func() any { if alTruthy(xaAirErrP(pa)) { return func() any { panic(alTail(pa)) }() }; return alTail(pa) }()
	ca := xaAirVerifyModOpts(ma, true)
	_a0 := func() any { if alTruthy(alHead(ca)) { return true }; return func() any { panic(xaAirDrvJoinErrs(nth(1, ca), "")) }() }()
	pb := xaAirParseMod(xaBeWasmDietNegFixtureB())
	mb0 := func() any { if alTruthy(xaAirErrP(pb)) { return func() any { panic(alTail(pb)) }() }; return alTail(pb) }()
	cb := xaAirVerifyModOpts(mb0, true)
	_b0 := func() any { if alTruthy(alHead(cb)) { return true }; return func() any { panic(xaAirDrvJoinErrs(nth(1, cb), "")) }() }()
	dmb := xaAirBuildDataMapLoop(xaAirModData(mb0), map[any]any{})
	mb := xaBeWasmSpecPrintMod(mb0, dmb)
	tdCmp := []any{nil, nil, nil, nil, nil, nil, nil, nil, alPut(map[any]any{}, "compact", true)}
	tdDbg := []any{
		nil,
		nil,
		nil,
		nil,
		nil,
		nil,
		nil,
		nil,
		alPut(alPut(map[any]any{}, "compact", true), "dbg", true),
	}
	oa := xaBeWasmSpecF64Mod(ma, nil, tdCmp)
	ob := xaBeWasmSpecF64Mod(mb, nil, tdCmp)
	obd := xaBeWasmSpecF64Mod(mb, nil, tdDbg)
	_v1 := xaBeWasmDietVerifyPost(oa)
	_v2 := xaBeWasmDietVerifyPost(ob)
	_v3 := xaBeWasmDietVerifyPost(obd)
	fa := xaAirModFuncs(oa)
	fb := xaAirModFuncs(ob)
	fbd := xaAirModFuncs(obd)
	ok := alAnd(
		(!(alTruthy(xaBeWasmDietFnCallsP(nth(0, fa), "rt_wasm_vref1")))),
		func() any {
			return alAnd(
				(!(alTruthy(xaBeWasmDietFnCallsP(nth(1, fa), "rt_wasm_vref1")))),
				func() any {
					return alAnd(
						(!(alTruthy(xaBeWasmDietFnCallsP(nth(2, fa), "rt_b_vec_len")))),
						func() any {
							return alAnd(
								(xaAirVNblks(xaAirFnBlocks(nth(3, fa))) == 6),
								func() any {
									return alAnd(
										(xaAirVNblks(xaAirFnBlocks(nth(4, fa))) == 6),
										func() any {
											return alAnd(
												(!(alTruthy(xaBeWasmDietFnCallsP(nth(0, fb), "rt_wasm_match_adt2")))),
												func() any {
													return alAnd(
														(!(alTruthy(xaBeWasmDietFnCallsP(nth(1, fb), "rt_wasm_chk_adt")))),
														func() any {
															return alAnd(
																(xaAirVNblks(xaAirFnBlocks(nth(2, fb))) == 3),
																func() any {
																	return alAnd(
																		(xaAirVNblks(xaAirFnBlocks(nth(3, fb))) == 2),
																		func() any {
																			return alAnd(
																				(xaAirVNblks(xaAirFnBlocks(nth(3, fbd))) == 3),
																				func() any {
																					return xaBeWasmDietFnCallsP(nth(4, fb), "rt_wasm_match_adt2")
																				},
																			)
																		},
																	)
																},
															)
														},
													)
												},
											)
										},
									)
								},
							)
						},
					)
				},
			)
		},
	)
	if alTruthy(ok) {
		print("[PASS] wasm compact diet negative/positive + post-diet AIR verify self-test")
		return 0
	} else {
		panic("wasm compact diet negative/positive assertion failed")
	}
}

