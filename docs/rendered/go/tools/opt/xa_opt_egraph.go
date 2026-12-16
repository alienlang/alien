// [Alien pure view (go) | 138 fns, 0 structs | 0 effectful]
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
	case AlPair:
		y, ok := b.(AlPair)
		return ok && alEqual(x.Head, y.Head) && alEqual(x.Tail, y.Tail)
	default:
		return alEq(a, b)
	}
}
func alWrap(x int64) int64 { return (x << 3) >> 3 } // 61-bit fixnum wrap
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
func alVecGetOr(v any, i any, d any) any {
	xs, ok := v.([]any)
	if !ok {
		panic("vec-get-or: expected vec")
	}
	var idx int64
	switch iv := i.(type) {
	case int64:
		idx = iv
	case int:
		idx = int64(iv)
	default:
		panic("vec-get-or: expected integer index")
	}
	if idx < 0 {
		idx += int64(len(xs))
	}
	if idx < 0 || idx >= int64(len(xs)) {
		return d
	}
	return xs[idx]
}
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
	case AlPair:
		var n int64
		cur := v
		for p, ok := cur.(AlPair); ok; p, ok = cur.(AlPair) {
			n++
			cur = p.Tail
		}
		if s, ok := cur.([]any); ok {
			n += int64(len(s))
		}
		return n
	default:
		return 0
	}
}
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }
func alList(xs ...any) []any { return xs }
func alGet(m any, k any) any { if mp, ok := m.(map[any]any); ok { return mp[k] }; panic("get: expected map[any]any") }
func alMapGetOr(m any, k any, d any) any {
	mp, ok := m.(map[any]any)
	if !ok {
		panic("map-get-or: expected map")
	}
	if v, found := mp[k]; found {
		return v
	}
	return d
}
func alPut(m any, k, v any) any {
	if mp, ok := m.(map[any]any); ok {
		out := make(map[any]any, len(mp)+1)
		for mk, mv := range mp { out[mk] = mv }
		out[k] = v
		return out
	}
	return m
}
func alHas(m any, k any) bool { if mp, ok := m.(map[any]any); ok { _, ok := mp[k]; return ok }; panic("map-has: expected map") }
func alQuasiquote(x any) any { return x }
func alUnquote(x any) any { return x }
func alUnquoteSplice(x any) any { return x }
func alValues(xs ...any) []any { return xs }
func alNarrow[T any](x any) T {
	var zero T
	if x == nil { return zero }
	if v, ok := x.(T); ok { return v }
	switch any(zero).(type) {
	case int64:
		if n, ok := x.(int); ok { return any(int64(n)).(T) }
		if p, ok := x.(*int64); ok && p != nil { return any(*p).(T) }
	case *int64:
		switch n := x.(type) {
		case int64: return any(&n).(T)
		case int: v := int64(n); return any(&v).(T)
		}
	case *string:
		if s, ok := x.(string); ok { return any(&s).(T) }
	case *bool:
		if b, ok := x.(bool); ok { return any(&b).(T) }
	case *float64:
		if f, ok := x.(float64); ok { return any(&f).(T) }
	}
	return x.(T)
}

// Construct an empty 9-slot e-graph state vector backed by dense 32-way persistent vectors.
func xaoEgEmpty() any {
	return []any{
		0,
		pvecEmpty(),
		pvecEmpty(),
		map[any]any{},
		pvecEmpty(),
		nil,
		pvecEmpty(),
		map[any]any{},
		pvecEmpty(),
	}
}

// Return the next fresh e-node ID counter from an e-graph.
func xaoEgNext(eg []any) int64 {
	return alAt(eg, 0)
}

// Return the union-find parent persistent vector from an e-graph.
func xaoEgUf(eg []any) []int64 {
	return alAt(eg, 1)
}

// Return the internal node-ID to node-data persistent vector from an e-graph.
// local
func xaoEgRawPv(eg []any) [][]any {
	return alAt(eg, 2)
}

// Return the canonical e-node hash-consing HAMT from an e-graph.
func xaoEgHcons(eg []any) XaoHconsMap {
	return alAt(eg, 3)
}

// Return the internal root class-ID to member node-ID list persistent vector from an e-graph.
// local
func xaoEgClsPv(eg []any) []XaoIntList {
	return alAt(eg, 4)
}

// Return the accumulated proof-edge list recording every union and congruence merge.
func xaoEgPedges(eg []any) [][]any {
	return alAt(eg, 5)
}

// Return the internal reduced-flag persistent vector from an e-graph.
// local
func xaoEgRedPv(eg []any) []bool {
	return alAt(eg, 6)
}

// Return the operator-indexed HAMT mapping op symbols to canonical node IDs for fast e-matching.
func xaoEgOpnids(eg []any) XaoOpnidsMap {
	return alAt(eg, 7)
}

// Return the internal union-find rank persistent vector from an e-graph.
// local
func xaoEgRankPv(eg []any) []int64 {
	return alAt(eg, 8)
}

// Materialize a HAMT raw node table from `raw-pv` on demand for external callers.
// local
// !unique: acc: (!map i64 vec)
func xaoPvToRawMap(pv [][]any, i int64, n int64, acc map[int64][]any) XaoRawTable {
	if (i >= n) {
		return acc
	} else {
		return xaoPvToRawMap(pv, alWrap((i + 1)), n, alPut(acc, i, pvecRef(pv, i)))
	}
}

// Materialize a HAMT class-membership table from `cls-pv` on demand for external callers.
// local
func xaoPvToClsMap(pv []XaoIntList, i int64, n int64, acc XaoUniqClassMap) XaoClassMap {
	if (i >= n) {
		return acc
	} else {
		xs := pvecRef(pv, i)
		return xaoPvToClsMap(
			pv,
			alWrap((i + 1)),
			n,
			func() any { if (xs == nil) { return acc }; return alPut(acc, i, xs) }(),
		)
	}
}

// Materialize a HAMT reduced-node set from `red-pv` on demand for external callers.
// local
func xaoPvToRedMap(pv []bool, i int64, n int64, acc XaoUniqIntSet) XaoIntSet {
	if (i >= n) {
		return acc
	} else {
		return xaoPvToRedMap(
			pv,
			alWrap((i + 1)),
			n,
			func() any { if alTruthy(pvecRef(pv, i)) { return alPut(acc, i, true) }; return acc }(),
		)
	}
}

// Return the node-ID to node-data HAMT from an e-graph (materialized on demand from dense `raw-pv`).
func xaoEgRaw(eg []any) XaoRawTable {
	pv := alAt(eg, 2)
	return xaoPvToRawMap(pv, 0, pvecLen(pv), map[any]any{})
}

// Return the root class-ID to member node-ID list HAMT from an e-graph (materialized on demand from dense `cls-pv`).
func xaoEgClasses(eg []any) XaoClassMap {
	pv := alAt(eg, 4)
	return xaoPvToClsMap(pv, 0, pvecLen(pv), map[any]any{})
}

// Return the HAMT of node IDs marked reduced by directional rewrites (materialized on demand from dense `red-pv`).
func xaoEgReduced(eg []any) XaoIntSet {
	pv := alAt(eg, 6)
	return xaoPvToRedMap(pv, 0, pvecLen(pv), map[any]any{})
}

// Return the (leaf ...) or (app op args) e-node shape from a node-data record.
func xaoNdEnode(nd []any) any {
	return alAt(nd, 0)
}

// Return the concrete representative S-expression stored in a node-data record.
func xaoNdExpr(nd []any) any {
	return alAt(nd, 1)
}

// Return the cached AST size stored in a node-data record.
func xaoNdSize(nd []any) int64 {
	return alAt(nd, 2)
}

// Return the cached purity flag stored in a node-data record.
func xaoNdPure(nd []any) any {
	return alAt(nd, 3)
}

// Follow union-find parent links in persistent vector `par` of length `n` to find the canonical root of `cid`.
// local
func xaoUfFindPv(cid int64, par []int64, n int64) int64 {
	if ((cid < 0) || (cid >= n)) {
		return cid
	} else {
		p := pvecRef(par, cid)
		if (p == cid) {
			return cid
		} else {
			return xaoUfFindPv(p, par, n)
		}
	}
}

// Follow union-find parent links in borrowed flat `&i64-vec` `par` of length `n` to find the canonical root of `cid`.
// local
// &borrow: par: &i64-vec
func xaoUfFindI64v(cid int64, par []int64, n int64) int64 {
	if ((cid < 0) || (cid >= n)) {
		return cid
	} else {
		p := alVecRef(par, cid)
		if (p == cid) {
			return cid
		} else {
			return xaoUfFindI64v(p, par, n)
		}
	}
}

// Follow union-find parent links in a legacy HAMT parent map (used by unit-test fallbacks).
// local
func xaoUfFindMap(cid int64, uf XaoIntMap) int64 {
	par := alGet(uf, cid)
	if (par == nil) {
		return cid
	} else {
		return xaoUfFindMap(par, uf)
	}
}

// Follow union-find parent links in `uf` (`pvec`, `i64-vec`, or legacy HAMT) to find an e-class's canonical root ID.
func xaoFind(cid int64, uf any) int64 {
	if alTruthy(pvecp(uf)) {
		return xaoUfFindPv(cid, uf, pvecLen(uf))
	} else if i64Vecp(uf) {
		return xaoUfFindI64v(cid, uf, alLen(uf))
	} else {
		return xaoUfFindMap(cid, uf)
	}
}

// Extend persistent parent vector `par` with self-parent roots so index `need` is valid.
// local
func xaoUfEnsurePar(par []int64, need int64) []int64 {
	n := pvecLen(par)
	if (need < n) {
		return par
	} else {
		return xaoUfEnsurePar(pvecPush(par, n), need)
	}
}

// Extend persistent rank vector `rk` with zero ranks so index `need` is valid.
// local
func xaoUfEnsureRank(rk []int64, need int64) []int64 {
	n := pvecLen(rk)
	if (need < n) {
		return rk
	} else {
		return xaoUfEnsureRank(pvecPush(rk, 0), need)
	}
}

// Path-compress every node along `x -> ... -> root` directly to `root` in persistent vector `par`.
// local
func xaoUfCompressPv(x int64, root int64, par []int64) []int64 {
	if (x == root) {
		return par
	} else {
		p := pvecRef(par, x)
		if (p == root) {
			return par
		} else {
			return xaoUfCompressPv(p, root, pvecSet(par, x, root))
		}
	}
}

// Path-compress every node along `x -> ... -> root` directly to `root` in place on `!i64-vec` `par`.
// local
// !unique: par: !i64-vec, -> !i64-vec
func xaoUfCompressI64v(x int64, root int64, par []int64) []int64 {
	if (x == root) {
		return par
	} else {
		p := alVecRef(par, x)
		if (p == root) {
			return par
		} else {
			return xaoUfCompressI64v(p, root, i64VecSet(par, x, root))
		}
	}
}

// Inline fast-path exact list-length check for arities 0..3 (falling back to `xao-list-len-eq`) used heavily during e-matching.
func xaoListLenEqFast(xs any, n int64) bool {
	if (n == 2) {
		return (pairp(xs) && pairp(alTail(xs)) && (alTail(alTail(xs)) == nil))
	} else if (n == 1) {
		return (pairp(xs) && (alTail(xs) == nil))
	} else if (n == 3) {
		return (pairp(xs) &&
			pairp(alTail(xs)) &&
			pairp(alTail(alTail(xs))) &&
			(alTail(alTail(alTail(xs))) == nil))
	} else if (n == 0) {
		return (xs == nil)
	} else {
		return xaoListLenEq(xs, n)
	}
}

// Return true when every e-class ID in `args` is already a union-find root in `par`.
// local
func xaoCanonArgsSamePvP(args XaoIntList, par []int64, n int64) bool {
	if (args == nil) {
		return true
	} else {
		a := alHead(args)
		if ((a >= n) || (pvecRef(par, a) == a)) {
			return xaoCanonArgsSamePvP(alTail(args), par, n)
		} else {
			panic("non-exhaustive")
		}
	}
}

// Canonicalize a list of child e-node IDs via persistent union-find lookup.
// local
func xaoCanonArgsPvLoop(args XaoIntList, par []int64, n int64, acc XaoIntList) XaoIntList {
	if (args == nil) {
		return reverse(acc)
	} else {
		return xaoCanonArgsPvLoop(alTail(args), par, n, alCons(xaoUfFindPv(alHead(args), par, n), acc))
	}
}

// Canonicalize common unary and binary nodes in one root pass over persistent `uf`; retain original key if unchanged.
func xaoCanonEnode(enode any, uf []int64) any {
	n := pvecLen(uf)
	if (alEq(alHead(enode), alSym("leaf")) || (n == 0)) {
		return enode
	} else {
		args := alHead(alTail(alTail(enode)))
		if (args == nil) {
			return enode
		} else if (alTail(args) == nil) {
			a := alHead(args)
			r := xaoUfFindPv(a, uf, n)
			if (a == r) {
				return enode
			} else {
				return []any{alSym("app"), alHead(alTail(enode)), []any{r}}
			}
		} else if (alTail(alTail(args)) == nil) {
			a := alHead(args)
			b := alHead(alTail(args))
			ra := xaoUfFindPv(a, uf, n)
			rb := xaoUfFindPv(b, uf, n)
			if ((a == ra) && (b == rb)) {
				return enode
			} else {
				return []any{alSym("app"), alHead(alTail(enode)), []any{ra, rb}}
			}
		} else if alTruthy(xaoCanonArgsSamePvP(args, uf, n)) {
			return enode
		} else {
			return []any{alSym("app"), alHead(alTail(enode)), xaoCanonArgsPvLoop(args, uf, n, nil)}
		}
	}
}

// Return true when every e-class ID in `args` is already a root in borrowed flat `&i64-vec` `par`.
// local
// &borrow: par: &i64-vec
func xaoCanonArgsSameI64vP(args XaoIntList, par []int64, n int64) bool {
	if (args == nil) {
		return true
	} else {
		a := alHead(args)
		if ((a >= n) || (alVecRef(par, a) == a)) {
			return xaoCanonArgsSameI64vP(alTail(args), par, n)
		} else {
			panic("non-exhaustive")
		}
	}
}

// Canonicalize a list of child e-node IDs via flat `&i64-vec` union-find lookup.
// local
// &borrow: par: &i64-vec
func xaoCanonArgsI64vLoop(args XaoIntList, par []int64, n int64, acc XaoIntList) XaoIntList {
	if (args == nil) {
		return reverse(acc)
	} else {
		return xaoCanonArgsI64vLoop(alTail(args), par, n, alCons(xaoUfFindI64v(alHead(args), par, n), acc))
	}
}

// Canonicalize an e-node against flat `&i64-vec` union-find `par` during congruence-closure rebuild.
// local
// &borrow: par: &i64-vec
func xaoCanonEnodeI64v(enode any, par []int64, n int64) any {
	if (alEq(alHead(enode), alSym("leaf")) || (n == 0)) {
		return enode
	} else {
		args := alHead(alTail(alTail(enode)))
		if (args == nil) {
			return enode
		} else if (alTail(args) == nil) {
			a := alHead(args)
			r := xaoUfFindI64v(a, par, n)
			if (a == r) {
				return enode
			} else {
				return []any{alSym("app"), alHead(alTail(enode)), []any{r}}
			}
		} else if (alTail(alTail(args)) == nil) {
			a := alHead(args)
			b := alHead(alTail(args))
			ra := xaoUfFindI64v(a, par, n)
			rb := xaoUfFindI64v(b, par, n)
			if ((a == ra) && (b == rb)) {
				return enode
			} else {
				return []any{alSym("app"), alHead(alTail(enode)), []any{ra, rb}}
			}
		} else if alTruthy(xaoCanonArgsSameI64vP(args, par, n)) {
			return enode
		} else {
			return []any{alSym("app"), alHead(alTail(enode)), xaoCanonArgsI64vLoop(args, par, n, nil)}
		}
	}
}

// Reconstruct argument expressions, total AST size, and combined purity from child node IDs in `raw-pv`.
func xaoBuildExprArgs(cids XaoIntList, rawPv [][]any, accExprs []any, accSz int64, allPure any) ([]any, int64, any) {
	if (cids == nil) {
		return reverse(accExprs), accSz, allPure
	} else {
		nd := pvecRef(rawPv, alHead(cids))
		nsz := xaoNdSize(nd)
		np := xaoNdPure(nd)
		nextSz := func() any { if ((accSz < 0) || (nsz < 0)) { return -1 }; return alWrap((accSz + nsz)) }()
		nextP := func() any {
			if ((allPure == nil) || (np == nil)) {
				return nil
			} else if (alEq(allPure, alSym("lazy")) || alEq(np, alSym("lazy"))) {
				return alSym("lazy")
			} else {
				return true
			}
		}()
		return xaoBuildExprArgs(alTail(cids), rawPv, alCons(xaoNdExpr(nd), accExprs), nextSz, nextP)
	}
}

// Build a node-data vector (enode, concrete expr, AST size, purity) for a newly interned e-node.
func xaoEnodeToNdata(enode any, rawPv [][]any, impureFns any, shadow XaoShadowSet) []any {
	if alEq(alHead(enode), alSym("leaf")) {
		v := alTail(enode)
		if (!pairp(v)) {
			return []any{enode, v, 1, true}
		} else {
			return []any{enode, v, -1, alSym("lazy")}
		}
	} else {
		op := nth(1, enode)
		cids := nth(2, enode)
		aexprs, asz, apure := xaoBuildExprArgs(cids, rawPv, nil, 1, true)
		expr := alCons(op, aexprs)
		opPure := alAnd(
			(!(apure == nil)),
			func() any {
				return alAnd(
					(!(alHas(shadow, op))),
					func() any {
						return alAnd(
							(!((!(impureFns == nil)) && alHas(impureFns, op))),
							func() any {
								return alOr(
									xaoPureOpP(op),
									func() any {
										return alAnd(
											(alEq(op, alSym("/")) || alEq(op, alSym("mod"))),
											func() any {
												return alAnd(
													xaoListLenEqFast(aexprs, 2),
													func() any {
														return xaoNonzeroIntLitP(alHead(alTail(aexprs)))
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
		pure := func() any { if alTruthy(opPure) { return apure }; return nil }()
		return []any{enode, expr, asz, pure}
	}
}

// Register a newly interned operator application node ID in the op-indexed HAMT.
func xaoAddOpnid(op AlSym, nid int64, opNids XaoOpnidsMap) XaoOpnidsMap {
	old := alMapGetOr(opNids, op, nil)
	return alNarrow[XaoOpnidsMap](alPut(opNids, op, alCons(nid, old)))
}

// Linear-map variant registering an operator node ID during congruence-closure rebuild.
func xaoAddOpnidLin(op AlSym, nid int64, opNids XaoUniqOpnidsMap) XaoUniqOpnidsMap {
	old := alMapGetOr(opNids, op, nil)
	return alNarrow[XaoUniqOpnidsMap](alPut(opNids, op, alCons(nid, old)))
}

// Allocate a new e-node ID and singleton e-class when hash-consing finds no canonical match.
func xaoInternFresh(enode any, cn any, eg []any, impureFns any, shadow XaoShadowSet) (int64, []any) {
	nid := alAt(eg, 0)
	par0 := alAt(eg, 1)
	rk0 := alAt(eg, 8)
	npar := func() any { if (pvecLen(par0) == nid) { return pvecPush(par0, nid) }; return par0 }()
	nrk := func() any { if (pvecLen(rk0) == nid) { return pvecPush(rk0, 0) }; return rk0 }()
	raw0 := alAt(eg, 2)
	nd := xaoEnodeToNdata(enode, raw0, impureFns, shadow)
	nraw := pvecPush(raw0, nd)
	nhc := alPut(alAt(eg, 3), cn, nid)
	ncls := pvecPush(alAt(eg, 4), []any{nid})
	nred := pvecPush(alAt(eg, 6), nil)
	nop := func() any { if alEq(alHead(enode), alSym("app")) { return xaoAddOpnid(nth(1, enode), nid, alAt(eg, 7)) }; return alAt(eg, 7) }()
	neg := []any{alWrap((nid + 1)), npar, nraw, nhc, ncls, alAt(eg, 5), nred, nop, nrk}
	return nid, neg
}

// Reuse an existing hash-consed node ID, or link a congruent concrete term with a 'cong proof edge.
func xaoInternExisting(enode any, oldnid int64, eg []any, impureFns any, shadow XaoShadowSet) (int64, []any) {
	if alEq(alHead(enode), alSym("leaf")) {
		return oldnid, eg
	} else {
		rawPv := alAt(eg, 2)
		oldnd := pvecRef(rawPv, oldnid)
		if alEqual(xaoNdEnode(oldnd), enode) {
			return oldnid, eg
		} else {
			nd := xaoEnodeToNdata(enode, rawPv, impureFns, shadow)
			if alEqual(xaoNdExpr(oldnd), xaoNdExpr(nd)) {
				return oldnid, eg
			} else {
				nid := alAt(eg, 0)
				par0 := alAt(eg, 1)
				rk0 := alAt(eg, 8)
				root := xaoUfFindPv(oldnid, par0, pvecLen(par0))
				npar := func() any { if (pvecLen(par0) == nid) { return pvecPush(par0, root) }; return pvecSet(xaoUfEnsurePar(par0, nid), nid, root) }()
				rk1 := func() any { if (pvecLen(rk0) == nid) { return pvecPush(rk0, 0) }; return xaoUfEnsureRank(rk0, nid) }()
				nrk := func() any { if (pvecRef(rk1, root) == 0) { return pvecSet(rk1, root, 1) }; return rk1 }()
				nraw := pvecPush(rawPv, nd)
				ncls := pvecPush(alAt(eg, 4), nil)
				nred := pvecPush(alAt(eg, 6), nil)
				edge := []any{nid, oldnid, alSym("cong"), nil, nil}
				npf := alCons(edge, alAt(eg, 5))
				neg := []any{alWrap((nid + 1)), npar, nraw, alAt(eg, 3), ncls, npf, nred, alAt(eg, 7), nrk}
				return nid, neg
			}
		}
	}
}

// Hash-cons an e-node into the e-graph, recording a congruence proof edge when shapes differ.
func xaoInternRaw(enode any, eg []any, impureFns any, shadow XaoShadowSet) (int64, []any) {
	cn := func() any { if (alEq(alHead(enode), alSym("leaf")) || (alAt(eg, 5) == nil)) { return enode }; return xaoCanonEnode(enode, alAt(eg, 1)) }()
	hit := alMapGetOr(alAt(eg, 3), cn, -1)
	if (hit >= 0) {
		return xaoInternExisting(enode, hit, eg, impureFns, shadow)
	} else {
		return xaoInternFresh(enode, cn, eg, impureFns, shadow)
	}
}

// Recognize scoping, control, quoting, and mutation forms kept as opaque leaves inside the e-graph.
func xaoSpecialOpaqueHeadP(sym any) any {
	__xar_case_k := sym
	switch __xar_case_k {
	case alSym("quote"):
		return true
	case alSym("quasiquote"):
		return true
	case alSym("unquote"):
		return true
	case alSym("unquote-splicing"):
		return true
	case alSym("let"):
		return true
	case alSym("par-let"):
		return true
	case alSym("let*"):
		return true
	case alSym("->>"):
		return true
	case alSym("pack-dyn"):
		return true
	case alSym("future"):
		return true
	case alSym("lambda"):
		return true
	case alSym("mv-let"):
		return true
	case alSym("bind"):
		return true
	case alSym("match"):
		return true
	case alSym("recv-match"):
		return true
	case alSym("if-some"):
		return true
	case alSym("when-some"):
		return true
	case alSym("if-match"):
		return true
	case alSym("when-match"):
		return true
	case alSym("with-arena"):
		return true
	case alSym("module"):
		return true
	case alSym("import"):
		return true
	case alSym("cond"):
		return true
	case alSym("case"):
		return true
	case alSym("progn"):
		return true
	case alSym("while"):
		return true
	case alSym("catch-return"):
		return true
	case alSym("return-val"):
		return true
	case alSym("setq"):
		return true
	case alSym("defvar"):
		return true
	default:
		return nil
	}
}

// Self-tail-recursive O(1)-stack worklist lowering an S-expression bottom-up into e-nodes without native stack growth.
// When `ret-p` is nil, `val` is an expr to lower; when `ret-p` is t, `val` is a lowered child e-node ID to deliver to `stk`.
// local
func xaoAddExprWork(retP bool, val any, stk [][]any, eg []any, impureFns any, shadow XaoShadowSet) (int64, []any) {
	if alTruthy(retP) {
		if (stk == nil) {
			return val, eg
		} else {
			fr := alHead(stk)
			rest := alTail(stk)
			op := alAt(fr, 0)
			rem := alAt(fr, 1)
			acc := alCons(val, alAt(fr, 2))
			if (rem == nil) {
				nid, eg1 := xaoInternRaw([]any{alSym("app"), op, reverse(acc)}, eg, impureFns, shadow)
				return xaoAddExprWork(true, nid, rest, eg1, impureFns, shadow)
			} else {
				return xaoAddExprWork(
					nil,
					alHead(rem),
					alCons([]any{op, alTail(rem), acc}, rest),
					eg,
					impureFns,
					shadow,
				)
			}
		}
	} else if ((!pairp(val)) ||
		(!symbolp(alHead(val))) ||
		(!alTruthy(xaoProperListP(val))) ||
		alTruthy(xaoSpecialOpaqueHeadP(alHead(val))) ||
		alHas(shadow, alHead(val))) {
		nid, eg1 := xaoInternRaw(alCons(alSym("leaf"), val), eg, impureFns, shadow)
		return xaoAddExprWork(true, nid, stk, eg1, impureFns, shadow)
	} else {
		op := alHead(val)
		args := alTail(val)
		if (args == nil) {
			nid, eg1 := xaoInternRaw([]any{alSym("app"), op, nil}, eg, impureFns, shadow)
			return xaoAddExprWork(true, nid, stk, eg1, impureFns, shadow)
		} else {
			return xaoAddExprWork(
				nil,
				alHead(args),
				alCons([]any{op, alTail(args), nil}, stk),
				eg,
				impureFns,
				shadow,
			)
		}
	}
}

// Lower a concrete S-expression bottom-up into e-nodes in O(1) call stack, stopping at opaque or shadowed heads.
func xaoAddExpr(expr any, eg any, impureFns any, shadow any) any {
	return xaoAddExprWork(nil, expr, nil, eg, impureFns, shadow)
}

// Link distinct, already resolved roots using lowest-ID root (breaking rank ties by lowest root ID).
func xaoUnionRoots(r1 int64, r2 int64, edge any, eg []any) []any {
	if (r1 == r2) {
		return eg
	} else {
		mx := func() any { if (r1 > r2) { return r1 }; return r2 }()
		par := xaoUfEnsurePar(alAt(eg, 1), mx)
		rk := xaoUfEnsureRank(alAt(eg, 8), mx)
		k1 := pvecRef(rk, r1)
		k2 := pvecRef(rk, r2)
		nr := func() any { if (r1 < r2) { return r1 }; return r2 }()
		ch := func() any { if (nr == r1) { return r2 }; return r1 }()
		npar := pvecSet(par, ch, nr)
		nrk := func() any { if (k1 == k2) { return pvecSet(rk, nr, alWrap((k1 + 1))) }; return rk }()
		return []any{
			alAt(eg, 0),
			npar,
			alAt(eg, 2),
			alAt(eg, 3),
			alAt(eg, 4),
			alCons(edge, alAt(eg, 5)),
			alAt(eg, 6),
			alAt(eg, 7),
			nrk,
		}
	}
}

// Merge congruent nodes with path compression unless already in the same class.
func xaoUnion(u int64, v int64, edge any, eg []any) []any {
	par0 := alAt(eg, 1)
	n := pvecLen(par0)
	r1 := xaoUfFindPv(u, par0, n)
	r2 := xaoUfFindPv(v, par0, n)
	if (r1 == r2) {
		return eg
	} else {
		m1 := func() any { if (u > v) { return u }; return v }()
		m2 := func() any { if (r1 > r2) { return r1 }; return r2 }()
		mx := func() any { if (m1 > m2) { return m1 }; return m2 }()
		par := xaoUfEnsurePar(par0, mx)
		rk := xaoUfEnsureRank(alAt(eg, 8), mx)
		k1 := pvecRef(rk, r1)
		k2 := pvecRef(rk, r2)
		nr := func() any { if (r1 < r2) { return r1 }; return r2 }()
		ch := func() any { if (nr == r1) { return r2 }; return r1 }()
		par1 := pvecSet(par, ch, nr)
		par2 := xaoUfCompressPv(u, nr, par1)
		par3 := xaoUfCompressPv(v, nr, par2)
		nrk := func() any { if (k1 == k2) { return pvecSet(rk, nr, alWrap((k1 + 1))) }; return rk }()
		return []any{
			alAt(eg, 0),
			par3,
			alAt(eg, 2),
			alAt(eg, 3),
			alAt(eg, 4),
			alCons(edge, alAt(eg, 5)),
			alAt(eg, 6),
			alAt(eg, 7),
			nrk,
		}
	}
}

// Copy persistent `i64` vector `pv` into a mutable flat `!i64-vec` of length `n`.
// local
// !unique: dst: !i64-vec, -> !i64-vec
func xaoPvToI64v(pv []int64, i int64, n int64, dst []int64) []int64 {
	if (i >= n) {
		return dst
	} else {
		return xaoPvToI64v(pv, alWrap((i + 1)), n, i64VecSet(dst, i, pvecRef(pv, i)))
	}
}

// Copy borrowed flat `&i64-vec` `src` of length `n` into a persistent `(pvec i64)`.
// local
// &borrow: src: &i64-vec
func xaoI64vToPv(src []int64, i int64, n int64, acc []int64) []int64 {
	if (i >= n) {
		return acc
	} else {
		return xaoI64vToPv(src, alWrap((i + 1)), n, pvecPush(acc, alVecRef(src, i)))
	}
}

// Copy persistent `vec` table `pv` into a flat `!vec` of length `n`.
// local
// !unique: dst: !vec
func xaoPvToVec(pv []any, i int64, n int64, dst []any) []any {
	if (i >= n) {
		return dst
	} else {
		return xaoPvToVec(pv, alWrap((i + 1)), n, vecSet(dst, i, pvecRef(pv, i)))
	}
}

// Copy borrowed flat `&vec` `src` of length `n` into a persistent `pvec`.
// local
// &borrow: src: &vec
func xaoVecToPv(src []any, i int64, n int64, acc []any) []any {
	if (i >= n) {
		return acc
	} else {
		return xaoVecToPv(src, alWrap((i + 1)), n, pvecPush(acc, alAt(src, i)))
	}
}

// Copy persistent `bool` vector `pv` into a flat `u8-vec` bitmap (`1` for true, `0` for nil).
// local
// !unique: dst: !u8-vec
func xaoPvToU8v(pv []bool, i int64, n int64, dst []uint8) []uint8 {
	if (i >= n) {
		return dst
	} else {
		return xaoPvToU8v(
			pv,
			alWrap((i + 1)),
			n,
			func() any { if alTruthy(pvecRef(pv, i)) { return u8VecSet(dst, i, 1) }; return dst }(),
		)
	}
}

// Compress all union-find parent pointers directly to canonical roots in place on `!i64-vec`.
// local
// !unique: par: !i64-vec, -> !i64-vec
func xaoFlattenUfI64v(i int64, n int64, par []int64) []int64 {
	if (i >= n) {
		return par
	} else {
		r := xaoUfFindI64v(i, par, n)
		return xaoFlattenUfI64v(
			alWrap((i + 1)),
			n,
			func() any { if (alVecRef(par, i) == r) { return par }; return i64VecSet(par, i, r) }(),
		)
	}
}

// Reset union-find ranks after full flattening (`1` for roots, `0` for non-roots) in place on `!i64-vec`.
// local
// !unique: rk: !i64-vec, -> !i64-vec
// &borrow: par: &i64-vec
func xaoResetRankI64v(i int64, n int64, par []int64, rk []int64) []int64 {
	if (i >= n) {
		return rk
	} else {
		return xaoResetRankI64v(
			alWrap((i + 1)),
			n,
			par,
			i64VecSet(rk, i, func() any { if (alVecRef(par, i) == i) { return 1 }; return 0 }()),
		)
	}
}

// Enqueue a congruence merge pair when two colliding canonical e-nodes belong to different classes in `par`.
// local
// &borrow: par: &i64-vec
func xaoMaybeQueueMergeI64v(kept int64, dup int64, par []int64, n int64, merges []struct{ Head int64; Tail int64 }) []struct{ Head int64; Tail int64 } {
	r1 := xaoUfFindI64v(kept, par, n)
	r2 := xaoUfFindI64v(dup, par, n)
	if (r1 == r2) {
		return merges
	} else {
		return alCons(alCons(kept, dup), merges)
	}
}

// Re-canonicalize old hash-cons keys against flat `&i64-vec` `par`, propagating reduced flags and collecting collisions.
// local
// &borrow: par: &i64-vec
func xaoRebuildScanFlat(keys []any, oldhc XaoHconsMap, par []int64, n int64, newhc XaoUniqHconsMap, merges []struct{ Head int64; Tail int64 }, red []bool) (XaoHconsMap, []struct{ Head int64; Tail int64 }, []bool) {
	if (keys == nil) {
		return newhc, merges, red
	} else {
		k := alHead(keys)
		nid := alGet(oldhc, k)
		cn := xaoCanonEnodeI64v(k, par, n)
		hit := alGet(newhc, cn)
		if (hit == nil) {
			return xaoRebuildScanFlat(alTail(keys), oldhc, par, n, alPut(newhc, cn, nid), merges, red)
		} else if (nid < hit) {
			var newhc2 XaoUniqHconsMap = alPut(newhc, cn, nid)
			nred := func() any { if alTruthy(alVecGetOr(red, hit, nil)) { return pvecSet(red, nid, true) }; return red }()
			nmerges := xaoMaybeQueueMergeI64v(nid, hit, par, n, merges)
			return xaoRebuildScanFlat(alTail(keys), oldhc, par, n, newhc2, nmerges, nred)
		} else {
			nred := func() any { if alTruthy(alVecGetOr(red, nid, nil)) { return pvecSet(red, hit, true) }; return red }()
			nmerges := xaoMaybeQueueMergeI64v(hit, nid, par, n, merges)
			return xaoRebuildScanFlat(alTail(keys), oldhc, par, n, newhc, nmerges, nred)
		}
	}
}

// Rebuild dense class buckets in place on `!vec` and operator buckets in `!map` from canonical keys.
// local
// !unique: clsV: !vec
// &borrow: par: &i64-vec
func xaoBuildClassesFlat(keys []any, hc XaoHconsMap, par []int64, clsV []any, opnids XaoUniqOpnidsMap, n int64) ([]XaoIntList, XaoOpnidsMap) {
	if (keys == nil) {
		return xaoVecToPv(clsV, 0, n, pvecEmpty()), opnids
	} else {
		k := alHead(keys)
		nid := alGet(hc, k)
		cid := alVecRef(par, nid)
		oldC := alAt(clsV, cid)
		var ncls []any = vecSet(clsV, cid, alCons(nid, oldC)) // !unique
		var nop XaoUniqOpnidsMap = func() any { if alEq(alHead(k), alSym("app")) { return xaoAddOpnidLin(alHead(alTail(k)), nid, opnids) }; return opnids }()
		return xaoBuildClassesFlat(alTail(keys), hc, par, ncls, nop, n)
	}
}

// Run the full congruence-closure rebuild fixed point in place on flat `!i64-vec` parent and rank arrays.
// local
// !unique: upar: !i64-vec, urk: !i64-vec
func xaoRebuildIter(merges []struct{ Head int64; Tail int64 }, hc XaoHconsMap, pedges [][]any, red []bool, upar []int64, urk []int64, n int64, raw [][]any, next int64) []any {
	if (!(merges == nil)) {
		mp := alHead(merges)
		u := alHead(mp)
		v := alTail(mp)
		r1 := xaoUfFindI64v(u, upar, n)
		r2 := xaoUfFindI64v(v, upar, n)
		if (r1 == r2) {
			return xaoRebuildIter(alTail(merges), hc, pedges, red, upar, urk, n, raw, next)
		} else {
			k1 := alVecRef(urk, r1)
			k2 := alVecRef(urk, r2)
			nr := func() any { if (r1 < r2) { return r1 }; return r2 }()
			ch := func() any { if (nr == r1) { return r2 }; return r1 }()
			var upar1 []int64 = i64VecSet(upar, ch, nr) // !unique
			var upar2 []int64 = xaoUfCompressI64v(u, nr, upar1) // !unique
			var upar3 []int64 = xaoUfCompressI64v(v, nr, upar2) // !unique
			var urk1 []int64 = func() any { if (k1 == k2) { return i64VecSet(urk, nr, alWrap((k1 + 1))) }; return urk }() // !unique
			return xaoRebuildIter(
				alTail(merges),
				hc,
				alCons([]any{u, v, alSym("cong"), nil, nil}, pedges),
				red,
				upar3,
				urk1,
				n,
				raw,
				next,
			)
		}
	} else {
		newhc, nmerges, nred := xaoRebuildScanFlat(mapKeys(hc), hc, upar, n, map[any]any{}, nil, red)
		if (!(nmerges == nil)) {
			return xaoRebuildIter(nmerges, newhc, pedges, nred, upar, urk, n, raw, next)
		} else {
			var fpar []int64 = xaoFlattenUfI64v(0, n, upar) // !unique
			var frk []int64 = xaoResetRankI64v(0, n, fpar, urk) // !unique
			pvPar := xaoI64vToPv(fpar, 0, n, pvecEmpty())
			pvRk := xaoI64vToPv(frk, 0, n, pvecEmpty())
			ncls, nop := xaoBuildClassesFlat(mapKeys(newhc), newhc, fpar, vecMake(n, nil), map[any]any{}, n)
			return []any{next, pvPar, raw, newhc, ncls, pedges, nred, nop, pvRk}
		}
	}
}

// Restore e-graph hash-cons and congruence invariants iteratively until no new merges occur.
func xaoRebuild(eg []any) []any {
	next := alAt(eg, 0)
	parPv := alAt(eg, 1)
	rkPv := alAt(eg, 8)
	n := pvecLen(parPv)
	var upar []int64 = xaoPvToI64v(parPv, 0, n, i64VecMake(n, 0)) // !unique
	var urk []int64 = xaoPvToI64v(rkPv, 0, n, i64VecMake(n, 0)) // !unique
	return xaoRebuildIter(nil, alAt(eg, 3), alAt(eg, 5), alAt(eg, 6), upar, urk, n, alAt(eg, 2), next)
}

// E-matching (op-indexed via HAMT op-nids!)
// Bind or unify a pattern variable against an e-class ID during e-matching.
func xaoEmatchPvar(v AlSym, cid int64, env XaoSymIntMap) []XaoSymIntMap {
	hit := alGet(env, v)
	if (hit == nil) {
		return []any{alPut(env, v, cid)}
	} else if (hit == cid) {
		return []any{env}
	} else {
		return nil
	}
}

// Match a literal leaf pattern against an e-class via hash-cons lookup.
func xaoEmatchPlit(val any, cid int64, env XaoSymIntMap, eg []any) []XaoSymIntMap {
	hit := alMapGetOr(xaoEgHcons(eg), alCons(alSym("leaf"), val), -1)
	if (hit < 0) {
		return nil
	} else if (xaoFind(hit, xaoEgUf(eg)) == cid) {
		return []any{env}
	} else {
		return nil
	}
}

// Extend a list of partial match environments against one argument pattern and child e-class.
func xaoEmatchArgEnvs(pat any, cid int64, envs []XaoSymIntMap, eg []any, acc []XaoSymIntMap) []XaoSymIntMap {
	if (envs == nil) {
		return acc
	} else {
		hits := xaoEmatchPat(pat, cid, alHead(envs), eg)
		return xaoEmatchArgEnvs(pat, cid, alTail(envs), eg, xaoRevAppend(hits, acc))
	}
}

// E-match a sequence of argument patterns against an e-node's child e-classes.
func xaoEmatchArgs(pats []any, cids XaoIntList, envs []XaoSymIntMap, eg []any) []XaoSymIntMap {
	if ((pats == nil) && (cids == nil)) {
		return envs
	} else if ((pats == nil) || (cids == nil) || (envs == nil)) {
		return nil
	} else if (alTail(envs) == nil) {
		pat := alHead(pats)
		tag := alHead(pat)
		env := alHead(envs)
		uf := xaoEgUf(eg)
		rc := xaoFind(alHead(cids), uf)
		if alEq(tag, alSym("pvar")) {
			v := alTail(pat)
			hit := alGet(env, v)
			if (hit == nil) {
				return xaoEmatchArgs(alTail(pats), alTail(cids), []any{alPut(env, v, rc)}, eg)
			} else if (hit == rc) {
				return xaoEmatchArgs(alTail(pats), alTail(cids), envs, eg)
			} else {
				return nil
			}
		} else if alEq(tag, alSym("plit")) {
			hit := alMapGetOr(xaoEgHcons(eg), alCons(alSym("leaf"), alTail(pat)), -1)
			if ((hit >= 0) && (xaoFind(hit, uf) == rc)) {
				return xaoEmatchArgs(alTail(pats), alTail(cids), envs, eg)
			} else {
				panic("non-exhaustive")
			}
		} else {
			nenvs := xaoEmatchPat(pat, rc, env, eg)
			return xaoEmatchArgs(alTail(pats), alTail(cids), nenvs, eg)
		}
	} else {
		rc := xaoFind(alHead(cids), xaoEgUf(eg))
		nenvs := xaoEmatchArgEnvs(alHead(pats), rc, envs, eg, nil)
		return xaoEmatchArgs(alTail(pats), alTail(cids), nenvs, eg)
	}
}

// Scan member e-nodes of an e-class matching a nested operator application pattern.
func xaoEmatchAppNids(op AlSym, pargs []any, parglen int64, nids XaoIntList, env XaoSymIntMap, eg []any, acc []XaoSymIntMap) []XaoSymIntMap {
	if (nids == nil) {
		return acc
	} else {
		nid := alHead(nids)
		enode := xaoNdEnode(pvecRef(xaoEgRawPv(eg), nid))
		if (alEq(alHead(enode), alSym("app")) &&
			alEq(nth(1, enode), op) &&
			alTruthy(xaoListLenEqFast(nth(2, enode), parglen))) {
			hits := xaoEmatchArgs(pargs, nth(2, enode), []any{env}, eg)
			return xaoEmatchAppNids(op, pargs, parglen, alTail(nids), env, eg, xaoRevAppend(hits, acc))
		} else {
			return xaoEmatchAppNids(op, pargs, parglen, alTail(nids), env, eg, acc)
		}
	}
}

// E-match a compiled pattern node against an e-class, returning all consistent variable bindings.
func xaoEmatchPat(pat any, cid int64, env XaoSymIntMap, eg []any) []XaoSymIntMap {
	tag := alHead(pat)
	if alEq(tag, alSym("pvar")) {
		return xaoEmatchPvar(alTail(pat), cid, env)
	} else if alEq(tag, alSym("plit")) {
		return xaoEmatchPlit(alTail(pat), cid, env, eg)
	} else if alEq(tag, alSym("papp")) {
		op := alHead(alTail(pat))
		pargs := alHead(alTail(alTail(pat)))
		nids := alVecGetOr(xaoEgClsPv(eg), cid, nil)
		if (nids == nil) {
			return nil
		} else {
			return xaoEmatchAppNids(op, pargs, xaoProperListLen(pargs), nids, env, eg, nil)
		}
	} else {
		return nil
	}
}

// Look up existing canonical e-class IDs for every argument of a candidate RHS pattern.
func xaoRhsResolveArgs(pats []any, env XaoSymIntMap, eg []any, acc XaoIntList) struct{ Head bool; Tail XaoIntList } {
	if (pats == nil) {
		return struct{ Head bool; Tail XaoIntList }{Head: true, Tail: reverse(acc)}
	} else {
		rc := xaoRhsResolve(alHead(pats), env, eg)
		if (rc == nil) {
			return struct{ Head bool; Tail XaoIntList }{Head: nil, Tail: nil}
		} else {
			return xaoRhsResolveArgs(alTail(pats), env, eg, alCons(rc, acc))
		}
	}
}

// Check whether a matched rewrite's RHS already exists in the e-graph so redundant matches are skipped.
func xaoRhsResolve(repl any, env XaoSymIntMap, eg []any) any {
	tag := alHead(repl)
	if alEq(tag, alSym("pvar")) {
		c := alMapGetOr(env, alTail(repl), -1)
		if (c < 0) {
			return nil
		} else {
			return xaoFind(c, xaoEgUf(eg))
		}
	} else if alEq(tag, alSym("plit")) {
		hit := alMapGetOr(xaoEgHcons(eg), alCons(alSym("leaf"), alTail(repl)), -1)
		if (hit < 0) {
			return nil
		} else {
			return xaoFind(hit, xaoEgUf(eg))
		}
	} else if alEq(tag, alSym("papp")) {
		ra := xaoRhsResolveArgs(nth(2, repl), env, eg, nil)
		if (alHead(ra) == nil) {
			return nil
		} else {
			hit := alMapGetOr(xaoEgHcons(eg), []any{alSym("app"), nth(1, repl), alTail(ra)}, -1)
			if (hit < 0) {
				return nil
			} else {
				return xaoFind(hit, xaoEgUf(eg))
			}
		}
	} else {
		return nil
	}
}

// Match record: (vec cid env pat repl rname dir is-bidi pure-vars int-reqs)
func xaoQueueEnvs(envs any, cid any, pat any, repl any, rname any, dir any, isBidi any, pureVars any, reqs any, eg any, acc any) any {
	if (envs == nil) {
		return acc
	} else {
		env := alHead(envs)
		rcid := xaoRhsResolve(repl, env, eg)
		if ((!(rcid == nil)) && (rcid == cid)) {
			return xaoQueueEnvs(alTail(envs), cid, pat, repl, rname, dir, isBidi, pureVars, reqs, eg, acc)
		} else {
			m := []any{cid, env, pat, repl, rname, dir, isBidi, pureVars, reqs}
			return xaoQueueEnvs(
				alTail(envs),
				cid,
				pat,
				repl,
				rname,
				dir,
				isBidi,
				pureVars,
				reqs,
				eg,
				alCons(m, acc),
			)
		}
	}
}

// Run e-matching from every op-indexed root e-node matching a law's top-level operator.
func xaoEmatchRootNids(nids any, pargs any, parglen any, pat any, repl any, rname any, dir any, isBidi any, pureVars any, reqs any, emptyEnv any, eg any, acc any) any {
	if (nids == nil) {
		return acc
	} else {
		nid := alHead(nids)
		enode := xaoNdEnode(pvecRef(xaoEgRawPv(eg), nid))
		args := alHead(alTail(alTail(enode)))
		if alTruthy(xaoListLenEqFast(args, parglen)) {
			cid := xaoFind(nid, xaoEgUf(eg))
			envs := xaoEmatchArgs(pargs, args, []any{emptyEnv}, eg)
			nacc := xaoQueueEnvs(envs, cid, pat, repl, rname, dir, isBidi, pureVars, reqs, eg, acc)
			return xaoEmatchRootNids(
				alTail(nids),
				pargs,
				parglen,
				pat,
				repl,
				rname,
				dir,
				isBidi,
				pureVars,
				reqs,
				emptyEnv,
				eg,
				nacc,
			)
		} else {
			return xaoEmatchRootNids(
				alTail(nids),
				pargs,
				parglen,
				pat,
				repl,
				rname,
				dir,
				isBidi,
				pureVars,
				reqs,
				emptyEnv,
				eg,
				acc,
			)
		}
	}
}

// Collect non-redundant matches, skipping unavailable heads or literals before scanning e-classes.
func xaoEmatchRuleDir(dr []any, emptyEnv XaoSymIntMap, eg []any, shadow XaoShadowSet) [][]any {
	pat := alAt(dr, 2)
	tag := alHead(pat)
	hc := xaoEgHcons(eg)
	repl := alAt(dr, 3)
	if alEq(tag, alSym("papp")) {
		nids := alGet(xaoEgOpnids(eg), alHead(alTail(pat)))
		if ((nids == nil) ||
			(!(alTruthy(xaoAllMatchLiteralsP(alAt(dr, 10), hc)))) ||
			(!(alTruthy(xaoMatchHeadsPresentP(alAt(dr, 11), xaoEgOpnids(eg))))) ||
			alTruthy(xaoPatUsesShadowP(pat, shadow)) ||
			alTruthy(xaoPatUsesShadowP(repl, shadow))) {
			return nil
		} else {
			return xaoEmatchRootNids(
				nids,
				alHead(alTail(alTail(pat))),
				alAt(dr, 9),
				pat,
				repl,
				alAt(dr, 4),
				alAt(dr, 5),
				alAt(dr, 6),
				alAt(dr, 7),
				alAt(dr, 8),
				emptyEnv,
				eg,
				nil,
			)
		}
	} else if alEq(tag, alSym("plit")) {
		hit := alGet(hc, alCons(alSym("leaf"), alTail(pat)))
		if ((hit == nil) ||
			alTruthy(xaoPatUsesShadowP(pat, shadow)) ||
			alTruthy(xaoPatUsesShadowP(repl, shadow))) {
			return nil
		} else {
			cid := xaoFind(hit, xaoEgUf(eg))
			return xaoQueueEnvs(
				[]any{emptyEnv},
				cid,
				pat,
				repl,
				alAt(dr, 4),
				alAt(dr, 5),
				alAt(dr, 6),
				alAt(dr, 7),
				alAt(dr, 8),
				eg,
				nil,
			)
		}
	} else {
		return nil
	}
}

// Detect symmetric binary commutativity laws (op x y) <-> (op y x) to avoid redundant backward matching.
func xaoCommSwapP(lhs any, rhs any) bool {
	if (!(alEq(alHead(lhs), alSym("papp")) &&
		alEq(alHead(rhs), alSym("papp")) &&
		alEq(nth(1, lhs), nth(1, rhs)))) {
		return nil
	} else {
		la := nth(2, lhs)
		ra := nth(2, rhs)
		return (alTruthy(xaoListLenEqFast(la, 2)) &&
			alTruthy(xaoListLenEqFast(ra, 2)) &&
			alEq(alHead(nth(0, la)), alSym("pvar")) &&
			alEq(alHead(nth(1, la)), alSym("pvar")) &&
			alEqual(nth(0, la), nth(1, ra)) &&
			alEqual(nth(1, la), nth(0, ra)))
	}
}

// Pre-indexed law bundle (vec 'law-idx op-rules lit-rules rel-ops law-map empty-map):
// eliminates O(|laws|) scans per saturation iteration while preserving exact rule order.
func xaoRuleTier(isBidi bool, lsz int64, rsz int64) int64 {
	if (!alTruthy(isBidi)) {
		return 1
	} else if (rsz <= lsz) {
		return 2
	} else {
		return 3
	}
}

// Record cheap atomic literal keys that must exist before an application pattern can match.
// Leave compound literals to the matcher so a precheck cannot force a deep structural lookup.
func xaoDirLiteralKeys(pats []any, acc []any) []any {
	if (pats == nil) {
		return acc
	} else {
		p := alHead(pats)
		__xar_case_k := alHead(p)
		switch __xar_case_k {
		case alSym("plit"):
			v := alTail(p)
			return xaoDirLiteralKeys(
				alTail(pats),
				func() any { if (symbolp(v) || numberp(v) || (v == nil) || alEq(v, true)) { return alCons(alCons(alSym("leaf"), v), acc) }; return acc }(),
			)
		case alSym("papp"):
			return xaoDirLiteralKeys(alTail(pats), xaoDirLiteralKeys(alHead(alTail(alTail(p))), acc))
		default:
			return xaoDirLiteralKeys(alTail(pats), acc)
		}
	}
}

// A missing literal prevents all matches; present literals still need the normal class and shadow checks.
func xaoAllMatchLiteralsP(keys []any, hc XaoHconsMap) bool {
	return ((keys == nil) || (alHas(hc, alHead(keys)) && alTruthy(xaoAllMatchLiteralsP(alTail(keys), hc))))
}

// Record operators required by nested application patterns, not heads from the replacement.
// local
func xaoDirMatchHeads(pats []any, acc XaoSymList) XaoSymList {
	if (pats == nil) {
		return acc
	} else {
		p := alHead(pats)
		if alEq(alHead(p), alSym("papp")) {
			return xaoDirMatchHeads(
				alTail(pats),
				xaoDirMatchHeads(alHead(alTail(alTail(p))), alCons(alHead(alTail(p)), acc)),
			)
		} else {
			return xaoDirMatchHeads(alTail(pats), acc)
		}
	}
}

// A nested application cannot match unless its head occurs in some canonical e-node.
// local
func xaoMatchHeadsPresentP(heads XaoSymList, opnids XaoOpnidsMap) bool {
	return ((heads == nil) ||
		(alHas(opnids, alHead(heads)) && alTruthy(xaoMatchHeadsPresentP(alTail(heads), opnids))))
}

// Pack one directed rewrite rule with its precomputed arity, literal keys and nested heads.
func xaoMakeDirRule(ridx int64, tier int64, pat any, repl any, rname AlSym, dir AlSym, isBidi bool, pureVars XaoSymList, reqs XaoReqList) []any {
	pargs := func() any { if alEq(alHead(pat), alSym("papp")) { return alHead(alTail(alTail(pat))) }; return nil }()
	return []any{
		ridx,
		tier,
		pat,
		repl,
		rname,
		dir,
		isBidi,
		pureVars,
		reqs,
		xaoProperListLen(pargs),
		xaoDirLiteralKeys(pargs, nil),
		xaoDirMatchHeads(pargs, nil),
	}
}

// Insert a directed rule into the operator-keyed map (for `'papp` patterns) or literal-rule list (for `'plit` patterns) and mark its head op relevant.
func xaoIndexAddDr(dr []any, opRules XaoOpRulesMap, litRules [][]any, relOps XaoSymSet) (XaoOpRulesMap, [][]any, XaoSymSet) {
	pat := alAt(dr, 2)
	tag := alHead(pat)
	if alEq(tag, alSym("papp")) {
		op := nth(1, pat)
		old := alMapGetOr(opRules, op, nil)
		return alPut(opRules, op, alCons(dr, old)), litRules, alPut(relOps, op, true)
	} else if alEq(tag, alSym("plit")) {
		return opRules, alCons(dr, litRules), relOps
	} else {
		return opRules, litRules, relOps
	}
}

// Reverse every bucket list in `src` into `dst` so indexed rules stay in original declaration order.
// !unique: dst: (!map k (list v)), -> (!map k (list v))
func xaoReverseMapLists[K any, V any](ks []K, src map[K][]V, dst map[K][]V) map[K][]V {
	if (ks == nil) {
		return dst
	} else {
		key := alHead(ks)
		return xaoReverseMapLists(alTail(ks), src, alPut(dst, key, reverse(alMapGetOr(src, key, nil))))
	}
}

// Seed the relevant-operator map with the constant-foldable fixnum ops (`fx+`, `fx-`, `fx*`) so pure fixnum
// arithmetic always enters the e-graph.
func xaoAddCfOps(m XaoSymSet) XaoSymSet {
	return alNarrow[XaoSymSet](alPut(alPut(alPut(m, alSym("fx+"), true), alSym("fx-"), true), alSym("fx*"), true))
}

// Compile parsed laws into forward and (for non-swap bidirectional laws) backward directed rules indexed by head operator and law name.
func xaoBuildLawIndexLoop(laws [][]any, ridx int64, opRules XaoOpRulesMap, litRules [][]any, relOps XaoSymSet, lawMap XaoUniqLawMap) []any {
	if (laws == nil) {
		revOp := xaoReverseMapLists(mapKeys(opRules), opRules, map[any]any{})
		return []any{alSym("law-idx"), revOp, reverse(litRules), xaoAddCfOps(relOps), lawMap, map[any]any{}}
	} else {
		law := alHead(laws)
		rname := xaoLawName(law)
		isBidi := xaoLawBidi(law)
		lhs := xaoLawLhs(law)
		rhs := xaoLawRhs(law)
		lsz := xaoLawLhsSz(law)
		rsz := xaoLawRhsSz(law)
		var lm1 XaoUniqLawMap = alPut(lawMap, rname, law)
		drFwd := xaoMakeDirRule(
			ridx,
			xaoRuleTier(isBidi, lsz, rsz),
			lhs,
			rhs,
			rname,
			alSym("fwd"),
			isBidi,
			xaoLawFwdPure(law),
			xaoLawFwdReqs(law),
		)
		or1, lr1, ro1 := xaoIndexAddDr(drFwd, opRules, litRules, relOps)
		if (alTruthy(isBidi) && (!(alTruthy(xaoCommSwapP(lhs, rhs))))) {
			drBwd := xaoMakeDirRule(
				alWrap((ridx + 1)),
				xaoRuleTier(true, rsz, lsz),
				rhs,
				lhs,
				rname,
				alSym("bwd"),
				true,
				xaoLawBwdPure(law),
				xaoLawBwdReqs(law),
			)
			or2, lr2, ro2 := xaoIndexAddDr(drBwd, or1, lr1, ro1)
			return xaoBuildLawIndexLoop(alTail(laws), alWrap((ridx + 2)), or2, lr2, ro2, lm1)
		} else {
			return xaoBuildLawIndexLoop(alTail(laws), alWrap((ridx + 2)), or1, lr1, ro1, lm1)
		}
	}
}

// Build the `'law-idx` dispatch structure indexing all active laws by head operator, literal patterns, relevant ops, and name.
func xaoBuildLawIndex(laws [][]any) []any {
	return xaoBuildLawIndexLoop(laws, 0, map[any]any{}, nil, map[any]any{}, map[any]any{})
}

// Return `laws` unchanged if already indexed as a `'law-idx` vector, otherwise build the index on demand.
func xaoEnsureLawIndex(laws any) []any {
	if (vecp(laws) && alEq(alAt(laws, 0), alSym("law-idx"))) {
		return laws
	} else {
		return xaoBuildLawIndex(laws)
	}
}

// Merge two rule-index-sorted directed-rule lists while preserving deterministic declaration order across operators.
func xaoMergeTwoDr(a [][]any, b [][]any, acc [][]any) [][]any {
	if (a == nil) {
		return xaoRevAppend(acc, b)
	} else if (b == nil) {
		return xaoRevAppend(acc, a)
	} else if (alAt(alHead(a), 0) < alAt(alHead(b), 0)) {
		return xaoMergeTwoDr(alTail(a), b, alCons(alHead(a), acc))
	} else {
		return xaoMergeTwoDr(a, alTail(b), alCons(alHead(b), acc))
	}
}

// K-way fold that merges active per-operator directed-rule lists into one index-ordered stream.
func xaoMergeDrLists(lists [][][]any, acc [][]any) [][]any {
	if (lists == nil) {
		return acc
	} else {
		return xaoMergeDrLists(alTail(lists), xaoMergeTwoDr(acc, alHead(lists), nil))
	}
}

// Gather directed-rule buckets for unshadowed operators actually present in the current e-graph.
func xaoCollectActiveDrLists(ops XaoSymList, opRules XaoOpRulesMap, shadow XaoShadowSet, acc [][][]any) [][][]any {
	if (ops == nil) {
		return acc
	} else {
		op := alHead(ops)
		if alHas(shadow, op) {
			return xaoCollectActiveDrLists(alTail(ops), opRules, shadow, acc)
		} else {
			rs := alMapGetOr(opRules, op, nil)
			if (rs == nil) {
				return xaoCollectActiveDrLists(alTail(ops), opRules, shadow, acc)
			} else {
				return xaoCollectActiveDrLists(alTail(ops), opRules, shadow, alCons(rs, acc))
			}
		}
	}
}

// Run e-matching over the active directed rules and bucket hits into shrinking (tier 1), neutral (tier 2), and expanding (tier 3) priority queues.
func xaoMatchActiveDrs(drs any, emptyEnv any, eg any, shadow any, t1 any, t2 any, t3 any) any {
	if (drs == nil) {
		if ((t1 == nil) && (t2 == nil) && (t3 == nil)) {
			return nil
		} else {
			return xaoRevAppend(t1, xaoRevAppend(t2, reverse(t3)))
		}
	} else {
		dr := alHead(drs)
		tier := alAt(dr, 1)
		hits := xaoEmatchRuleDir(dr, emptyEnv, eg, shadow)
		if (hits == nil) {
			return xaoMatchActiveDrs(alTail(drs), emptyEnv, eg, shadow, t1, t2, t3)
		} else if (tier == 1) {
			return xaoMatchActiveDrs(alTail(drs), emptyEnv, eg, shadow, xaoRevAppend(hits, t1), t2, t3)
		} else if (tier == 2) {
			return xaoMatchActiveDrs(alTail(drs), emptyEnv, eg, shadow, t1, xaoRevAppend(hits, t2), t3)
		} else {
			return xaoMatchActiveDrs(alTail(drs), emptyEnv, eg, shadow, t1, t2, xaoRevAppend(hits, t3))
		}
	}
}

// Collect all tiered e-graph rewrite matches for the current iteration using only literal rules and unshadowed operators present in `eg`.
func xaoCollectMatchesIndexed(lawIdx any, eg any, shadow any) any {
	opRules := alAt(lawIdx, 1)
	litRules := alAt(lawIdx, 2)
	emptyEnv := alAt(lawIdx, 5)
	rlists0 := func() any { if (litRules == nil) { return nil }; return []any{litRules} }()
	rlists := xaoCollectActiveDrLists(mapKeys(xaoEgOpnids(eg)), opRules, shadow, rlists0)
	if (rlists == nil) {
		return nil
	} else if (alTail(rlists) == nil) {
		return xaoMatchActiveDrs(alHead(rlists), emptyEnv, eg, shadow, nil, nil, nil)
	} else {
		merged := xaoMergeDrLists(alTail(rlists), alHead(rlists))
		return xaoMatchActiveDrs(merged, emptyEnv, eg, shadow, nil, nil, nil)
	}
}

// Concretize matched env vars -> smallest AST-size nid in each e-class
func xaoNdSizeEval(nd any) any {
	sz := xaoNdSize(nd)
	if (sz >= 0) {
		return sz
	} else {
		return xaoAstSize(xaoNdExpr(nd))
	}
}

// Select the smallest AST-size concrete node ID in an e-class (breaking ties by lower ID).
func xaoScanMinNid(nids XaoIntList, bnid int64, bsz int64, rawPv [][]any) int64 {
	if (nids == nil) {
		return bnid
	} else {
		n := alHead(nids)
		sz := xaoNdSizeEval(pvecRef(rawPv, n))
		if ((sz < bsz) || ((sz == bsz) && (n < bnid))) {
			return xaoScanMinNid(alTail(nids), n, sz, rawPv)
		} else {
			return xaoScanMinNid(alTail(nids), bnid, bsz, rawPv)
		}
	}
}

// Pick the minimal-AST concrete representative node ID from an e-class for proof-safe instantiation.
func xaoPickMinNid(cid int64, eg []any) int64 {
	rcid := xaoFind(cid, xaoEgUf(eg))
	nids := func() any { if (rcid < 0) { return nil }; return alVecGetOr(xaoEgClsPv(eg), rcid, nil) }()
	if (nids == nil) {
		return rcid
	} else if (alTail(nids) == nil) {
		return alHead(nids)
	} else {
		rawPv := xaoEgRawPv(eg)
		n0 := alHead(nids)
		return xaoScanMinNid(alTail(nids), n0, xaoNdSizeEval(pvecRef(rawPv, n0)), rawPv)
	}
}

// Map every matched pattern variable from its e-class ID to a minimal concrete node ID.
func xaoConcretizeEnvLoop(keys XaoSymList, env XaoSymIntMap, eg []any, acc XaoUniqSymIntMap) XaoUniqSymIntMap {
	if (keys == nil) {
		return acc
	} else {
		v := alHead(keys)
		cid := alGet(env, v)
		nid := xaoPickMinNid(cid, eg)
		return xaoConcretizeEnvLoop(alTail(keys), env, eg, alPut(acc, v, nid))
	}
}

// Verify cached purity of all concretized pattern variables required pure by a rewrite rule under `tctx`.
func xaoCheckCenvPureCtx(pvars XaoSymList, cenv XaoSymIntMap, rawPv [][]any, shadow XaoShadowSet, impureFns any, tctx any) bool {
	if (pvars == nil) {
		return true
	} else {
		v := alHead(pvars)
		nid := alMapGetOr(cenv, v, -1)
		if (nid < 0) {
			return nil
		} else {
			nd := pvecRef(rawPv, nid)
			p := xaoNdPure(nd)
			if alEq(p, true) {
				return xaoCheckCenvPureCtx(alTail(pvars), cenv, rawPv, shadow, impureFns, tctx)
			} else if ((p == nil) && (tctx == nil)) {
				return nil
			} else if alTruthy(xaoPureExprShCtxP(xaoNdExpr(nd), shadow, impureFns, tctx)) {
				return xaoCheckCenvPureCtx(alTail(pvars), cenv, rawPv, shadow, impureFns, tctx)
			} else {
				return nil
			}
		}
	}
}

// Verify type and totality guards on the concrete expressions chosen for a matched rewrite under `tctx`.
func xaoCheckCenvReqsCtx(reqs XaoReqList, cenv XaoSymIntMap, rawPv [][]any, shadow XaoShadowSet, intVars XaoSymAnyMap, tctx any) bool {
	if (reqs == nil) {
		return true
	} else {
		rq := alHead(reqs)
		v := alHead(rq)
		kind := alTail(rq)
		nid := alMapGetOr(cenv, v, -1)
		if (nid < 0) {
			return nil
		} else {
			nd := alVecGetOr(rawPv, nid, nil)
			if (nd == nil) {
				return nil
			} else if alTruthy(xaoExprSatisfiesReqCtxP(xaoNdExpr(nd), kind, shadow, intVars, tctx)) {
				return xaoCheckCenvReqsCtx(alTail(reqs), cenv, rawPv, shadow, intVars, tctx)
			} else {
				return nil
			}
		}
	}
}

// Concrete expression of every bound law variable of a concretized e-match.
func xaoCenvExprs(ks any, cenv XaoSymIntMap, rawPv [][]any, acc any) any {
	if (ks == nil) {
		return acc
	} else {
		nd := alVecGetOr(rawPv, alGet(cenv, alHead(ks)), nil)
		return xaoCenvExprs(
			alTail(ks),
			cenv,
			rawPv,
			func() any { if (nd == nil) { return acc }; return alPut(acc, alHead(ks), xaoNdExpr(nd)) }(),
		)
	}
}

// Return true if any concretized e-match variable maps to a potentially non-i64 expression under `shadow`, `int-vars`, and `tctx`.
func xaoCenvHasNonIntCtxP(ks any, cenv XaoSymIntMap, rawPv [][]any, shadow XaoShadowSet, intVars XaoSymAnyMap, tctx any) bool {
	if (ks == nil) {
		return nil
	} else {
		nd := alVecGetOr(rawPv, alGet(cenv, alHead(ks)), nil)
		if ((!(nd == nil)) && alTruthy(xaoExprMayBeNonIntCtxP(xaoNdExpr(nd), shadow, intVars, tctx))) {
			return true
		} else {
			return xaoCenvHasNonIntCtxP(alTail(ks), cenv, rawPv, shadow, intVars, tctx)
		}
	}
}

// Return true if any concretized e-match variable mentions an `int`- or `num`-typed value under `shadow` and `tctx`.
func xaoCenvHasNonfixTypedCtxP(ks any, cenv XaoSymIntMap, rawPv [][]any, shadow XaoShadowSet, intVars XaoSymAnyMap, tctx any) bool {
	if (ks == nil) {
		return nil
	} else {
		nd := alVecGetOr(rawPv, alGet(cenv, alHead(ks)), nil)
		if ((!(nd == nil)) && alTruthy(xaoExprHasNonfixTypedCtxP(xaoNdExpr(nd), shadow, intVars, tctx))) {
			return true
		} else {
			return xaoCenvHasNonfixTypedCtxP(alTail(ks), cenv, rawPv, shadow, intVars, tctx)
		}
	}
}

// E-graph form of xao-law-type-ok-k-ctx-p on the match's concrete expressions under `tctx`, with the same
// fail-closed T11 exact-int gate in front of the i64 guard.
func xaoMatchTypeOkCtxP(rname any, repl any, cenv XaoSymIntMap, rawPv [][]any, shadow XaoShadowSet, intVars XaoSymAnyMap, k any, tctx any) bool {
	if ((!alTruthy(xaoExactIntSafeLawP(rname))) &&
		alTruthy(xaoCenvHasNonfixTypedCtxP(mapKeys(cenv), cenv, rawPv, shadow, intVars, tctx))) {
		return nil
	} else if (alTruthy(xaoI64LawP(rname)) &&
		alTruthy(xaoCenvHasNonIntCtxP(mapKeys(cenv), cenv, rawPv, shadow, intVars, tctx))) {
		return nil
	} else if (alTruthy(xaoTypeNarrowingLawP(rname)) && (k == nil)) {
		return nil
	} else if (alTruthy(xaoTypeNarrowingLawP(rname)) ||
		alEq(rname, alSym("if-true")) ||
		alEq(rname, alSym("if-false"))) {
		xenv := xaoCenvExprs(mapKeys(cenv), cenv, rawPv, map[any]any{})
		res := xaoSubstSexp(repl, xenv)
		return (alTruthy(alHead(res)) &&
			alTruthy(xaoLawTypeOkKCtxP(rname, xenv, alTail(res), shadow, intVars, k, tctx)))
	} else {
		return true
	}
}

// Recursively intern substituted argument patterns into the e-graph.
func xaoInternSubstList(pats []any, cenv XaoSymIntMap, eg []any, impureFns any, shadow XaoShadowSet, acc XaoIntList) (XaoIntList, []any) {
	if (pats == nil) {
		return reverse(acc), eg
	} else {
		cid, eg1 := xaoInternSubst(alHead(pats), cenv, eg, impureFns, shadow)
		return xaoInternSubstList(alTail(pats), cenv, eg1, impureFns, shadow, alCons(cid, acc))
	}
}

// Instantiate and intern a compiled pattern under a concrete node-ID substitution.
func xaoInternSubst(pat any, cenv XaoSymIntMap, eg []any, impureFns any, shadow XaoShadowSet) (int64, []any) {
	tag := alHead(pat)
	if alEq(tag, alSym("pvar")) {
		return alGet(cenv, alTail(pat)), eg
	} else if alEq(tag, alSym("plit")) {
		return xaoInternRaw(alCons(alSym("leaf"), alTail(pat)), eg, impureFns, shadow)
	} else if alEq(tag, alSym("papp")) {
		cids, eg1 := xaoInternSubstList(nth(2, pat), cenv, eg, impureFns, shadow, nil)
		return xaoInternRaw([]any{alSym("app"), nth(1, pat), cids}, eg1, impureFns, shadow)
	} else {
		return 0, eg
	}
}

// Tag a node's canonical hash-cons entry as reduced so extraction prefers the simplified result on cost ties.
func xaoMarkReduced(nid int64, eg []any) []any {
	nd := pvecRef(alAt(eg, 2), nid)
	cn := xaoCanonEnode(xaoNdEnode(nd), alAt(eg, 1))
	target := alMapGetOr(alAt(eg, 3), cn, nid)
	return []any{
		alAt(eg, 0),
		alAt(eg, 1),
		alAt(eg, 2),
		alAt(eg, 3),
		alAt(eg, 4),
		alAt(eg, 5),
		pvecSet(alAt(eg, 6), target, true),
		alAt(eg, 7),
		alAt(eg, 8),
	}
}

// Guard-check, concretize, intern, and union one e-match under the node cap and effect/alias context `tctx`.
func xaoApplyOneMatchCtx(m any, nodeCap any, eg any, impureFns any, shadow any, intVars any, rctx any, tctx any) (any, any) {
	hardcap := alWrap((nodeCap * 4))
	if ((nodeCap <= 0) || (xaoEgNext(eg) >= hardcap)) {
		return nil, eg
	} else {
		cid := xaoFind(alAt(m, 0), xaoEgUf(eg))
		env := alAt(m, 1)
		pat := alAt(m, 2)
		repl := alAt(m, 3)
		rname := alAt(m, 4)
		dir := alAt(m, 5)
		isBidi := alAt(m, 6)
		pvars := alAt(m, 7)
		reqs := alAt(m, 8)
		rcid := xaoRhsResolve(repl, env, eg)
		if ((!(rcid == nil)) && (rcid == cid)) {
			return nil, eg
		} else if ((rcid == nil) && (alLen(xaoEgHcons(eg)) >= nodeCap)) {
			return nil, eg
		} else {
			cenv := xaoConcretizeEnvLoop(mapKeys(env), env, eg, map[any]any{})
			rawPv := xaoEgRawPv(eg)
			if (!(alTruthy(xaoCheckCenvPureCtx(pvars, cenv, rawPv, shadow, impureFns, tctx)) &&
				alTruthy(xaoCheckCenvReqsCtx(reqs, cenv, rawPv, shadow, intVars, tctx)) &&
				alTruthy(xaoMatchTypeOkCtxP(
					rname,
					repl,
					cenv,
					rawPv,
					shadow,
					intVars,
					func() any { if ((!(rctx == nil)) && (cid == xaoFind(alHead(rctx), xaoEgUf(eg)))) { return alTail(rctx) }; return nil }(),
					tctx,
				)))) {
				return nil, eg
			} else {
				nidl, eg1 := xaoInternSubst(pat, cenv, eg, impureFns, shadow)
				nidr, eg2 := xaoInternSubst(repl, cenv, eg1, impureFns, shadow)
				eg3 := func() any { if alTruthy(isBidi) { return eg2 }; return xaoMarkReduced(nidl, eg2) }()
				rl := xaoFind(nidl, xaoEgUf(eg3))
				rr := xaoFind(nidr, xaoEgUf(eg3))
				if (rl == rr) {
					return nil, eg3
				} else {
					edge := []any{nidl, nidr, alSym("rule"), rname, dir}
					return true, xaoUnionRoots(rl, rr, edge, eg3)
				}
			}
		}
	}
}

// Apply a batch of tiered e-matches to the e-graph under `tctx` and report whether any union occurred.
func xaoApplyMatchesLoopCtx(matches any, nodeCap any, eg any, impureFns any, shadow any, intVars any, rctx any, tctx any, chg any) (any, any) {
	if (matches == nil) {
		return chg, eg
	} else {
		schg, eg1 := xaoApplyOneMatchCtx(alHead(matches), nodeCap, eg, impureFns, shadow, intVars, rctx, tctx)
		return xaoApplyMatchesLoopCtx(
			alTail(matches),
			nodeCap,
			eg1,
			impureFns,
			shadow,
			intVars,
			rctx,
			tctx,
			alOr(chg, func() any { return schg }),
		)
	}
}

// Safe constant folding pass inside e-graph saturation
// Find an exact integer literal leaf node inside an e-class for constant folding.
func xaoFindNumNid(nids XaoIntList, rawPv [][]any) any {
	if (nids == nil) {
		return nil
	} else {
		nid := alHead(nids)
		enode := xaoNdEnode(pvecRef(rawPv, nid))
		if (alEq(alHead(enode), alSym("leaf")) && alTruthy(xaoIntLitP(alTail(enode)))) {
			return nid
		} else {
			return xaoFindNumNid(alTail(nids), rawPv)
		}
	}
}

// Constant-fold a binary arithmetic e-node when both child classes contain exact integer literals.
func xaoTryFoldNid(op AlSym, nid int64, nodeCap int64, eg []any, impureFns any, shadow XaoShadowSet) (bool, []any) {
	return xaoTryFoldNidG(op, nid, nodeCap, eg, impureFns, shadow, nil)
}

// Constant-fold one e-node; gen selects the generic + - * evaluator (root exception only) over the fixnum one.
func xaoTryFoldNidG(op AlSym, nid int64, nodeCap int64, eg []any, impureFns any, shadow XaoShadowSet, gen any) (bool, []any) {
	if ((nodeCap <= 0) || alHas(shadow, op) || (xaoEgNext(eg) >= alWrap((nodeCap * 4)))) {
		return nil, eg
	} else {
		rawPv := xaoEgRawPv(eg)
		enode := xaoNdEnode(pvecRef(rawPv, nid))
		args := nth(2, enode)
		if (!(alTruthy(xaoListLenEq(args, 2)))) {
			return nil, eg
		} else {
			uf := xaoEgUf(eg)
			cls := xaoEgClsPv(eg)
			c1 := xaoFind(nth(0, args), uf)
			c2 := xaoFind(nth(1, args), uf)
			n1 := xaoFindNumNid(alVecGetOr(cls, c1, nil), rawPv)
			n2 := xaoFindNumNid(alVecGetOr(cls, c2, nil), rawPv)
			if ((n1 == nil) || (n2 == nil)) {
				return nil, eg
			} else {
				v1 := xaoNdExpr(pvecRef(rawPv, n1))
				v2 := xaoNdExpr(pvecRef(rawPv, n2))
				ev := func() any { if alTruthy(gen) { return xaoEvalGenericFold(op, v1, v2) }; return xaoEvalConstFold(op, v1, v2) }()
				if (alHead(ev) == nil) {
					return nil, eg
				} else {
					res := alTail(ev)
					rcid := xaoFind(nid, uf)
					hit := alMapGetOr(xaoEgHcons(eg), alCons(alSym("leaf"), res), -1)
					if ((hit >= 0) && (xaoFind(hit, uf) == rcid)) {
						return nil, eg
					} else if ((hit < 0) && (alLen(xaoEgHcons(eg)) >= nodeCap)) {
						return nil, eg
					} else {
						nidl, eg1 := xaoInternRaw([]any{alSym("app"), op, []any{n1, n2}}, eg, impureFns, shadow)
						nidr, eg2 := xaoInternRaw(alCons(alSym("leaf"), res), eg1, impureFns, shadow)
						eg3 := xaoMarkReduced(nidl, eg2)
						rl := xaoFind(nidl, xaoEgUf(eg3))
						rr := xaoFind(nidr, xaoEgUf(eg3))
						if (rl == rr) {
							return nil, eg3
						} else {
							edge := []any{nidl, nidr, alSym("const-fold"), alSym("const-fold"), alSym("fwd")}
							return true, xaoUnionRoots(rl, rr, edge, eg3)
						}
					}
				}
			}
		}
	}
}

// Attempt constant folding across all e-nodes indexed under one arithmetic operator.
func xaoFoldOpNids(op AlSym, nids XaoIntList, nodeCap int64, eg []any, impureFns any, shadow XaoShadowSet, chg bool) (bool, []any) {
	if (nids == nil) {
		return chg, eg
	} else {
		schg, eg1 := xaoTryFoldNid(op, alHead(nids), nodeCap, eg, impureFns, shadow)
		return xaoFoldOpNids(
			op,
			alTail(nids),
			nodeCap,
			eg1,
			impureFns,
			shadow,
			alOr(chg, func() any { return schg }),
		)
	}
}

// Run constant folding across all foldable unshadowed arithmetic operators.
func xaoConstFoldOpsLoop(ops XaoSymList, nodeCap int64, eg []any, impureFns any, shadow XaoShadowSet, chg bool) (bool, []any) {
	if (ops == nil) {
		return chg, eg
	} else {
		op := alHead(ops)
		nids := func() any { if alHas(shadow, op) { return nil }; return alMapGetOr(xaoEgOpnids(eg), op, nil) }()
		if (nids == nil) {
			return xaoConstFoldOpsLoop(alTail(ops), nodeCap, eg, impureFns, shadow, chg)
		} else {
			schg, eg1 := xaoFoldOpNids(op, nids, nodeCap, eg, impureFns, shadow, nil)
			return xaoConstFoldOpsLoop(
				alTail(ops),
				nodeCap,
				eg1,
				impureFns,
				shadow,
				alOr(chg, func() any { return schg }),
			)
		}
	}
}

// Execute one saturation constant-folding pass over the fixnum ops fx+, fx- and fx* (see xao-const-fold-op-p).
func xaoConstFoldPass(nodeCap int64, eg []any, impureFns any, shadow XaoShadowSet) (bool, []any) {
	return xaoConstFoldOpsLoop(
		[]any{alSym("fx+"), alSym("fx-"), alSym("fx*")},
		nodeCap,
		eg,
		impureFns,
		shadow,
		nil,
	)
}

// Generic + - * folding restricted to the root e-class of a def body root whose declared return class is i64.
func xaoRootFoldPass(rctx any, nodeCap int64, eg []any, impureFns any, shadow XaoShadowSet) (bool, []any) {
	if ((rctx == nil) || (!(alEq(alTail(rctx), alSym("i64"))))) {
		return nil, eg
	} else {
		return xaoRootFoldOps(
			[]any{alSym("+"), alSym("-"), alSym("*")},
			alHead(rctx),
			nodeCap,
			eg,
			impureFns,
			shadow,
			nil,
		)
	}
}

// Fold the root-class nodes of each unshadowed generic op in turn.
func xaoRootFoldOps(ops any, rootNid int64, nodeCap int64, eg []any, impureFns any, shadow XaoShadowSet, chg bool) (bool, []any) {
	if (ops == nil) {
		return chg, eg
	} else {
		nids := func() any { if alHas(shadow, alHead(ops)) { return nil }; return alMapGetOr(xaoEgOpnids(eg), alHead(ops), nil) }()
		schg, eg1 := xaoRootFoldNids(alHead(ops), nids, rootNid, nodeCap, eg, impureFns, shadow, nil)
		return xaoRootFoldOps(
			alTail(ops),
			rootNid,
			nodeCap,
			eg1,
			impureFns,
			shadow,
			alOr(chg, func() any { return schg }),
		)
	}
}

// Fold only those nodes of one generic op that sit in the root e-class.
func xaoRootFoldNids(op AlSym, nids XaoIntList, rootNid int64, nodeCap int64, eg []any, impureFns any, shadow XaoShadowSet, chg bool) (bool, []any) {
	if (nids == nil) {
		return chg, eg
	} else if (xaoFind(alHead(nids), xaoEgUf(eg)) == xaoFind(rootNid, xaoEgUf(eg))) {
		schg, eg1 := xaoTryFoldNidG(op, alHead(nids), nodeCap, eg, impureFns, shadow, true)
		return xaoRootFoldNids(
			op,
			alTail(nids),
			rootNid,
			nodeCap,
			eg1,
			impureFns,
			shadow,
			alOr(chg, func() any { return schg }),
		)
	} else {
		return xaoRootFoldNids(op, alTail(nids), rootNid, nodeCap, eg, impureFns, shadow, chg)
	}
}

// Check if an e-class already contains an unreduced leaf node (minimum possible cost).
func xaoRootConstOptLoop(nids XaoIntList, rawPv [][]any, redPv []bool) bool {
	if (nids == nil) {
		return nil
	} else {
		nid := alHead(nids)
		enode := xaoNdEnode(pvecRef(rawPv, nid))
		if (alEq(alHead(enode), alSym("leaf")) && (!(alTruthy(alVecGetOr(redPv, nid, nil))))) {
			return true
		} else {
			return xaoRootConstOptLoop(alTail(nids), rawPv, redPv)
		}
	}
}

// Short-circuit saturation early once the root e-class contains an irreducible leaf.
func xaoRootOptimalP(rootNid int64, eg []any) bool {
	rcid := xaoFind(rootNid, xaoEgUf(eg))
	nids := alVecGetOr(xaoEgClsPv(eg), rcid, nil)
	return xaoRootConstOptLoop(nids, xaoEgRawPv(eg), xaoEgRedPv(eg))
}

// Drive equality saturation under effect/alias context `tctx` until fixed point, leaf optimality, or cap.
func xaoSatLoopCtx(eg any, rootNid any, lawIdx any, iter any, maxIters any, nodeCap any, impureFns any, shadow any, intVars any, rctx any, tctx any) any {
	if ((maxIters <= 0) || (nodeCap <= 0) || (iter >= maxIters)) {
		return alValues(iter, eg)
	} else if alTruthy(xaoRootOptimalP(rootNid, eg)) {
		return alValues(iter, eg)
	} else {
		matches := xaoCollectMatchesIndexed(lawIdx, eg, shadow)
		fchg0, eg0 := xaoConstFoldPass(nodeCap, eg, impureFns, shadow)
		gchg, eg1 := xaoRootFoldPass(rctx, nodeCap, eg0, impureFns, shadow)
		mchg, eg2 := xaoApplyMatchesLoopCtx(matches, nodeCap, eg1, impureFns, shadow, intVars, rctx, tctx, nil)
		if (!(alTruthy(fchg0) || alTruthy(gchg) || alTruthy(mchg))) {
			return alValues(iter, eg2)
		} else {
			eg3 := xaoRebuild(eg2)
			return xaoSatLoopCtx(
				eg3,
				rootNid,
				lawIdx,
				alWrap((iter + 1)),
				maxIters,
				nodeCap,
				impureFns,
				shadow,
				intVars,
				rctx,
				tctx,
			)
		}
	}
}

// Cost model (scaled x10 so directional reduced tie-break +1 never alters real costs):
//   leaf/constants: 10 (1)
//   fxshl/fxshr:    10 (1)
//   cheap ALU ops:  20 (2) (+, -, fx+, fx-, fxand, fxor, fxxor, not, car, cdr)
//   general calls:  30 (3)
//   expensive ops:  40 (4) (fx*, *, /, mod, fx/, fxmod, reverse, append)
func xaoOpCost(op any) any {
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("fxshl"), alSym("fxshr"):
		return 10
	case alSym("+"), alSym("-"), alSym("fx+"), alSym("fx-"), alSym("fxand"), alSym("fxor"), alSym("fxxor"), alSym("not"), alSym("car"), alSym("cdr"):
		return 20
	case alSym("fx*"), alSym("*"), alSym("/"), alSym("mod"), alSym("fx/"), alSym("fxmod"), alSym("reverse"), alSym("append"):
		return 40
	default:
		return 30
	}
}

// Generate packed and sparse relaxation from one class/member traversal.
// Only cost lookup and updates differ; both preserve tail calls and the node ID tie-break.
// macro
func xaoDefineCostRelax(name any, costType any, packed any) any {
	skip := alQuasiquote(alList(alUnquote(name), alSym("all-ckeys"), alSym("ckeys"), alSym("nids"), alSym("cid"), 0, nil, -1, alSym("cls"), alSym("costs"), alSym("uf"), alSym("rawtbl"), alSym("red"), alSym("chg"), alSym("lim")))
	total := func() any {
		if alTruthy(packed) {
			return []any{
				[]any{alSym("cost"), []any{alSym("at"), alSym("costs"), []any{alSym("fx*"), alSym("rc"), 2}}},
				[]any{alSym("sum"), []any{alSym("fx+"), alSym("cur-acc"), alSym("cost")}},
			}
		} else {
			return []any{
				[]any{alSym("entry"), []any{alSym("get"), alSym("costs"), alSym("rc")}},
				[]any{
					alSym("sum"),
					[]any{
						alSym("if"),
						[]any{alSym("null"), alSym("entry")},
						-1,
						[]any{alSym("fx+"), alSym("cur-acc"), []any{alSym("car"), alSym("entry")}},
					},
				},
			}
		}
	}()
	best := func() any {
		if alTruthy(packed) {
			return []any{
				[]any{alSym("slot"), []any{alSym("fx*"), alSym("cid"), 2}},
				[]any{alSym("cur"), []any{alSym("at"), alSym("costs"), alSym("slot")}},
				[]any{alSym("best-slot"), []any{alSym("fx+"), alSym("slot"), 1}},
			}
		} else {
			return []any{[]any{alSym("cur"), []any{alSym("get"), alSym("costs"), alSym("cid")}}}
		}
	}()
	return alQuasiquote(alList(alSym("def"), alUnquote(name), alList(alList(alSym("all-ckeys"), alSym("xao-int-list")), alList(alSym("ckeys"), alSym("xao-int-list")), alList(alSym("nids"), alSym("xao-int-list")), alList(alSym("cid"), alSym("i64")), alList(alSym("cur-nid"), alSym("i64")), alList(alSym("cur-args"), alSym("xao-int-list")), alList(alSym("cur-acc"), alSym("i64")), alList(alSym("cls"), alSym("xao-class-map")), alList(alSym("costs"), alUnquote(costType)), alList(alSym("uf"), alSym("xao-int-map")), alList(alSym("rawtbl"), alSym("xao-raw-table")), alList(alSym("red"), alSym("xao-int-set")), alList(alSym("chg"), alSym("bool")), alList(alSym("lim"), alSym("i64"))), alSym("->"), alUnquote(costType), alList(alSym("cond"), alList(alList(alSym("not"), alList(alSym("null"), alSym("cur-args"))), alList(alSym("let*"), alList(alList(alSym("rc"), alList(alSym("xao-find"), alList(alSym("car"), alSym("cur-args")), alSym("uf"))), alUnquoteSplice(total)), alList(alSym("if"), alUnquote(func() any { if alTruthy(packed) { return []any{alSym("or"), []any{alSym("fx<"), alSym("cost"), 0}, []any{alSym("fx<"), alSym("sum"), 0}} }; return []any{alSym("fx<"), alSym("sum"), 0} }()), alUnquote(skip), alList(alUnquote(name), alSym("all-ckeys"), alSym("ckeys"), alSym("nids"), alSym("cid"), alSym("cur-nid"), alList(alSym("cdr"), alSym("cur-args")), alSym("sum"), alSym("cls"), alSym("costs"), alSym("uf"), alSym("rawtbl"), alSym("red"), alSym("chg"), alSym("lim"))))), alList(alList(alSym("fx>="), alSym("cur-acc"), 0), alList(alSym("let*"), alUnquote(best), alList(alSym("if"), alUnquote(func() any {
		if alTruthy(packed) {
			return []any{
				alSym("or"),
				[]any{alSym("fx<"), alSym("cur"), 0},
				[]any{alSym("fx<"), alSym("cur-acc"), alSym("cur")},
				[]any{
					alSym("and"),
					[]any{alSym("fx="), alSym("cur-acc"), alSym("cur")},
					[]any{alSym("fx<"), alSym("cur-nid"), []any{alSym("at"), alSym("costs"), alSym("best-slot")}},
				},
			}
		} else {
			return []any{
				alSym("or"),
				[]any{alSym("null"), alSym("cur")},
				[]any{alSym("fx<"), alSym("cur-acc"), []any{alSym("car"), alSym("cur")}},
				[]any{
					alSym("and"),
					[]any{alSym("fx="), alSym("cur-acc"), []any{alSym("car"), alSym("cur")}},
					[]any{alSym("fx<"), alSym("cur-nid"), []any{alSym("cdr"), alSym("cur")}},
				},
			}
		}
	}()), alUnquote(func() any { if alTruthy(packed) { return alQuasiquote(alList(alSym("let"), alList(alList(alList(alSym("c1"), alSym("!i64-vec")), alList(alSym("put"), alSym("costs"), alSym("slot"), alSym("cur-acc")))), alList(alUnquote(name), alSym("all-ckeys"), alSym("ckeys"), alSym("nids"), alSym("cid"), 0, nil, -1, alSym("cls"), alList(alSym("put"), alSym("c1"), alSym("best-slot"), alSym("cur-nid")), alSym("uf"), alSym("rawtbl"), alSym("red"), true, alSym("lim")))) }; return alQuasiquote(alList(alUnquote(name), alSym("all-ckeys"), alSym("ckeys"), alSym("nids"), alSym("cid"), 0, nil, -1, alSym("cls"), alList(alSym("put"), alSym("costs"), alSym("cid"), alList(alSym("cons"), alSym("cur-acc"), alSym("cur-nid"))), alSym("uf"), alSym("rawtbl"), alSym("red"), true, alSym("lim"))) }()), alUnquote(skip)))), alList(alList(alSym("not"), alList(alSym("null"), alSym("nids"))), alList(alSym("let*"), alList(alList(alSym("nid"), alList(alSym("car"), alSym("nids"))), alList(alSym("enode"), alList(alSym("xao-nd-enode"), alList(alSym("get"), alSym("rawtbl"), alSym("nid")))), alList(alSym("pen"), alList(alSym("if"), alList(alSym("has"), alSym("red"), alSym("nid")), 1, 0))), alList(alSym("if"), alList(alSym("eq"), alList(alSym("car"), alSym("enode")), alList(alSym("quote"), alSym("leaf"))), alList(alUnquote(name), alSym("all-ckeys"), alSym("ckeys"), alList(alSym("cdr"), alSym("nids")), alSym("cid"), alSym("nid"), nil, alList(alSym("fx+"), 10, alSym("pen")), alSym("cls"), alSym("costs"), alSym("uf"), alSym("rawtbl"), alSym("red"), alSym("chg"), alSym("lim")), alList(alSym("let"), alList(alList(alSym("base"), alList(alSym("fx+"), alList(alSym("xao-op-cost"), alList(alSym("cadr"), alSym("enode"))), alSym("pen")))), alList(alUnquote(name), alSym("all-ckeys"), alSym("ckeys"), alList(alSym("cdr"), alSym("nids")), alSym("cid"), alSym("nid"), alList(alSym("car"), alList(alSym("cddr"), alSym("enode"))), alSym("base"), alSym("cls"), alSym("costs"), alSym("uf"), alSym("rawtbl"), alSym("red"), alSym("chg"), alSym("lim")))))), alList(alList(alSym("not"), alList(alSym("null"), alSym("ckeys"))), alList(alSym("let"), alList(alList(alSym("ncid"), alList(alSym("car"), alSym("ckeys")))), alList(alUnquote(name), alSym("all-ckeys"), alList(alSym("cdr"), alSym("ckeys")), alList(alSym("get"), alSym("cls"), alSym("ncid")), alSym("ncid"), 0, nil, -1, alSym("cls"), alSym("costs"), alSym("uf"), alSym("rawtbl"), alSym("red"), alSym("chg"), alSym("lim")))), alList(alList(alSym("or"), alList(alSym("null"), alSym("chg")), alList(alSym("fx<="), alSym("lim"), 1)), alSym("costs")), alList(true, alList(alUnquote(name), alSym("all-ckeys"), alSym("all-ckeys"), nil, 0, 0, nil, -1, alSym("cls"), alSym("costs"), alSym("uf"), alSym("rawtbl"), alSym("red"), nil, alList(alSym("fx-"), alSym("lim"), 1))))))
}

func init() {
	xaoDefineCostRelax(xaoCostRelaxAll, Bangi64Vec, true)
}

func init() {
	xaoDefineCostRelax(xaoCostRelaxSparse, xaoUniqSparseCosts, nil)
}

// Collect all active root class IDs from dense class-member vector `cls-v[i..n)` in descending-push (ascending) order.
// local
func xaoCollectActiveCids(clsV []any, i int64, acc XaoIntList) XaoIntList {
	if (i < 0) {
		return acc
	} else {
		return xaoCollectActiveCids(
			clsV,
			alWrap((i - 1)),
			func() any { if (alAt(clsV, i) == nil) { return acc }; return alCons(i, acc) }(),
		)
	}
}

// Flat-array Bellman-Ford cost relaxation over dense `cls-v`, `uf-v`, `raw-v`, `red-v`, and `!i64-vec` `costs`.
// local
// !unique: costs: !i64-vec, -> !i64-vec
func xaoCostRelaxFlat(allCkeys XaoIntList, ckeys XaoIntList, nids XaoIntList, cid int64, curNid int64, curArgs XaoIntList, curAcc int64, clsV []any, costs []int64, ufV []int64, n int64, rawV []any, redV []uint8, chg bool, lim int64) []int64 {
	if (!(curArgs == nil)) {
		rc := xaoUfFindI64v(alHead(curArgs), ufV, n)
		cost := alAt(costs, alWrap((rc * 2)))
		sum := alWrap((curAcc + cost))
		if ((cost < 0) || (sum < 0)) {
			return xaoCostRelaxFlat(
				allCkeys,
				ckeys,
				nids,
				cid,
				0,
				nil,
				-1,
				clsV,
				costs,
				ufV,
				n,
				rawV,
				redV,
				chg,
				lim,
			)
		} else {
			return xaoCostRelaxFlat(
				allCkeys,
				ckeys,
				nids,
				cid,
				curNid,
				alTail(curArgs),
				sum,
				clsV,
				costs,
				ufV,
				n,
				rawV,
				redV,
				chg,
				lim,
			)
		}
	} else if (curAcc >= 0) {
		slot := alWrap((cid * 2))
		cur := alAt(costs, slot)
		bestSlot := alWrap((slot + 1))
		if ((cur < 0) || (curAcc < cur) || ((curAcc == cur) && (curNid < alAt(costs, bestSlot)))) {
			var c1 []int64 = alPut(costs, slot, curAcc) // !unique
			return xaoCostRelaxFlat(
				allCkeys,
				ckeys,
				nids,
				cid,
				0,
				nil,
				-1,
				clsV,
				alPut(c1, bestSlot, curNid),
				ufV,
				n,
				rawV,
				redV,
				true,
				lim,
			)
		} else {
			return xaoCostRelaxFlat(
				allCkeys,
				ckeys,
				nids,
				cid,
				0,
				nil,
				-1,
				clsV,
				costs,
				ufV,
				n,
				rawV,
				redV,
				chg,
				lim,
			)
		}
	} else if (!(nids == nil)) {
		nid := alHead(nids)
		enode := xaoNdEnode(alAt(rawV, nid))
		pen := func() any { if (alVecRef(redV, nid) == 1) { return 1 }; return 0 }()
		if alEq(alHead(enode), alSym("leaf")) {
			return xaoCostRelaxFlat(
				allCkeys,
				ckeys,
				alTail(nids),
				cid,
				nid,
				nil,
				alWrap((10 + pen)),
				clsV,
				costs,
				ufV,
				n,
				rawV,
				redV,
				chg,
				lim,
			)
		} else {
			base := alWrap((xaoOpCost(alHead(alTail(enode))) + pen))
			return xaoCostRelaxFlat(
				allCkeys,
				ckeys,
				alTail(nids),
				cid,
				nid,
				alHead(alTail(alTail(enode))),
				base,
				clsV,
				costs,
				ufV,
				n,
				rawV,
				redV,
				chg,
				lim,
			)
		}
	} else if (!(ckeys == nil)) {
		ncid := alHead(ckeys)
		return xaoCostRelaxFlat(
			allCkeys,
			alTail(ckeys),
			alAt(clsV, ncid),
			ncid,
			0,
			nil,
			-1,
			clsV,
			costs,
			ufV,
			n,
			rawV,
			redV,
			chg,
			lim,
		)
	} else if ((chg == nil) || (lim <= 1)) {
		return costs
	} else {
		return xaoCostRelaxFlat(
			allCkeys,
			allCkeys,
			nil,
			0,
			0,
			nil,
			-1,
			clsV,
			costs,
			ufV,
			n,
			rawV,
			redV,
			nil,
			alWrap((lim - 1)),
		)
	}
}

// Use flat packed arrays for ordinary graphs (`<= 65536` nodes); keep the sparse fallback for huge graphs.
func xaoComputeCosts(eg []any) any {
	n := xaoEgNext(eg)
	if (n > 65536) {
		cls := xaoEgClasses(eg)
		ckeys := mapKeys(cls)
		lim := alWrap((alLen(cls) + 2))
		ufM := xaoPvToUfMap(alAt(eg, 1), 0, pvecLen(alAt(eg, 1)), map[any]any{})
		raw := xaoEgRaw(eg)
		red := xaoEgReduced(eg)
		return xaoCostRelaxSparse(
			ckeys,
			ckeys,
			nil,
			0,
			0,
			nil,
			-1,
			cls,
			map[any]any{},
			ufM,
			raw,
			red,
			nil,
			lim,
		)
	} else {
		parPv := alAt(eg, 1)
		np := pvecLen(parPv)
		ufV := xaoPvToI64v(parPv, 0, np, i64VecMake(np, 0))
		rawV := xaoPvToVec(alAt(eg, 2), 0, n, vecMake(n, nil))
		clsV := xaoPvToVec(alAt(eg, 4), 0, n, vecMake(n, nil))
		redV := xaoPvToU8v(alAt(eg, 6), 0, n, u8VecMake(n, 0))
		ckeys := xaoCollectActiveCids(clsV, alWrap((n - 1)), nil)
		lim := alWrap((xaoProperListLen(ckeys) + 2))
		var costs []int64 = i64VecMake(alWrap((n * 2)), -1) // !unique
		return xaoCostRelaxFlat(ckeys, ckeys, nil, 0, 0, nil, -1, clsV, costs, ufV, np, rawV, redV, nil, lim)
	}
}

// Materialize a legacy HAMT parent map from `par-pv` solely for the `> 65536` sparse cost fallback.
// local
func xaoPvToUfMap(pv []int64, i int64, n int64, acc XaoUniqIntMap) XaoIntMap {
	if (i >= n) {
		return acc
	} else {
		p := pvecRef(pv, i)
		return xaoPvToUfMap(
			pv,
			alWrap((i + 1)),
			n,
			func() any { if (p == i) { return acc }; return alPut(acc, i, p) }(),
		)
	}
}

// Read the chosen node from either representation, or -1 when no candidate resolved.
func xaoCostBestNid(costs any, cid int64) int64 {
	if i64Vecp(costs) {
		slot := alWrap((alWrap((cid * 2)) + 1))
		if (slot < alLen(costs)) {
			return alAt(costs, slot)
		} else {
			return -1
		}
	} else {
		entry := alGet(costs, cid)
		if (entry == nil) {
			return -1
		} else {
			return alTail(entry)
		}
	}
}

// Cycle-safe recursive extraction (interns best concrete node into eg for explanation)
// Recursively extract optimal concrete child node IDs for an extracted operator application.
func xaoExtractArgsLoop(args XaoIntList, costs any, eg []any, vis XaoIntSet, impureFns any, shadow XaoShadowSet, acc XaoIntList) (XaoIntList, []any) {
	if (args == nil) {
		return reverse(acc), eg
	} else {
		bcid, eg1 := xaoExtractBest(alHead(args), costs, eg, vis, impureFns, shadow)
		return xaoExtractArgsLoop(alTail(args), costs, eg1, vis, impureFns, shadow, alCons(bcid, acc))
	}
}

// Extract a cycle-safe minimum-cost concrete node from an e-class and intern it for proof explanation.
func xaoExtractBest(cid int64, costs any, eg []any, vis XaoIntSet, impureFns any, shadow XaoShadowSet) (int64, []any) {
	rcid := xaoFind(cid, xaoEgUf(eg))
	bnid := xaoCostBestNid(costs, rcid)
	if ((bnid < 0) || alHas(vis, rcid)) {
		return xaoPickMinNid(rcid, eg), eg
	} else {
		nd := alVecGetOr(xaoEgRawPv(eg), bnid, nil)
		if (nd == nil) {
			return xaoPickMinNid(rcid, eg), eg
		} else {
			enode := xaoNdEnode(nd)
			if alEq(alHead(enode), alSym("leaf")) {
				return bnid, eg
			} else {
				vis2 := alPut(vis, rcid, true)
				bcids, eg1 := xaoExtractArgsLoop(nth(2, enode), costs, eg, vis2, impureFns, shadow, nil)
				return xaoInternRaw([]any{alSym("app"), nth(1, enode), bcids}, eg1, impureFns, shadow)
			}
		}
	}
}

// Spanning-forest proof explanation (flat vec adjacency + !u8-vec/!vec BFS + general N-ary congruence lifting)
// Invert a rule direction ('fwd <-> 'bwd) when traversing a proof edge in reverse.
func xaoFlipDir(dir AlSym) AlSym {
	if alEq(dir, alSym("fwd")) {
		return alSym("bwd")
	} else {
		return alSym("fwd")
	}
}

// Build an undirected flat `vec` adjacency table from all recorded rule, const-fold, and congruence proof edges.
// local
// !unique: adj: !vec
func xaoBuildAdjFlat(pf [][]any, adj []any) []any {
	if (pf == nil) {
		return adj
	} else {
		edge := alHead(pf)
		u := alAt(edge, 0)
		v := alAt(edge, 1)
		var adj1 []any = vecSet(adj, u, alCons([]any{v, true, edge}, alAt(adj, u))) // !unique
		var adj2 []any = vecSet(adj1, v, alCons([]any{u, nil, edge}, alAt(adj1, v))) // !unique
		return xaoBuildAdjFlat(alTail(pf), adj2)
	}
}

// Reconstruct the shortest proof-edge path from flat BFS parent vector `par`.
// local
// &borrow: par: &vec
func xaoTraceBfsFlat(node int64, par []any, acc []struct{ Head bool; Tail []any }) []struct{ Head bool; Tail []any } {
	hit := alAt(par, node)
	if (hit == nil) {
		return acc
	} else {
		return xaoTraceBfsFlat(alHead(hit), par, alCons(alTail(hit), acc))
	}
}

// Two-stack BFS loop over flat adjacency `adj` using `!u8-vec` `vis` and `!vec` `par`.
// local
// !unique: vis: !u8-vec, par: !vec
func xaoBfsStepFlat(nbrs [][]any, cur int64, qfront XaoIntList, qback XaoIntList, dst int64, adj []any, vis []uint8, par []any) []struct{ Head bool; Tail []any } {
	if (!(nbrs == nil)) {
		rec := alHead(nbrs)
		nb := alAt(rec, 0)
		if (alVecRef(vis, nb) == 1) {
			return xaoBfsStepFlat(alTail(nbrs), cur, qfront, qback, dst, adj, vis, par)
		} else {
			var nvis []uint8 = u8VecSet(vis, nb, 1) // !unique
			steprec := alCons(cur, alCons(alAt(rec, 1), alAt(rec, 2)))
			var npar []any = vecSet(par, nb, steprec) // !unique
			if (nb == dst) {
				return xaoTraceBfsFlat(dst, npar, nil)
			} else {
				return xaoBfsStepFlat(alTail(nbrs), cur, qfront, alCons(nb, qback), dst, adj, nvis, npar)
			}
		}
	} else if (!(qfront == nil)) {
		ncur := alHead(qfront)
		return xaoBfsStepFlat(alAt(adj, ncur), ncur, alTail(qfront), qback, dst, adj, vis, par)
	} else if (!(qback == nil)) {
		nf := reverse(qback)
		return xaoBfsStepFlat(alAt(adj, alHead(nf)), alHead(nf), alTail(nf), nil, dst, adj, vis, par)
	} else {
		return nil
	}
}

// Find a shortest sequence of proof edges connecting two node IDs in the flat proof forest.
// local
func xaoBfsPathFlat(src int64, dst int64, adj []any, n int64) []struct{ Head bool; Tail []any } {
	if (src == dst) {
		return nil
	} else {
		var v0 []uint8 = u8VecSet(u8VecMake(n, 0), src, 1) // !unique
		return xaoBfsStepFlat(alAt(adj, src), src, nil, nil, dst, adj, v0, vecMake(n, nil))
	}
}

// Resolve a list of e-node IDs to their concrete S-expressions for congruence step lifting.
func xaoExprsOfNids(nids any, rawV []any, acc any) any {
	if (nids == nil) {
		return reverse(acc)
	} else {
		return xaoExprsOfNids(alTail(nids), rawV, alCons(xaoNdExpr(alAt(rawV, alHead(nids))), acc))
	}
}

// Lift sub-expression rewrite steps into an enclosing N-ary operator application context.
func xaoLiftArgSteps(op any, revPrefix any, suffix any, steps any, acc any) any {
	if (steps == nil) {
		return reverse(acc)
	} else {
		st := alHead(steps)
		sfrom := nth(0, st)
		sto := nth(1, st)
		srule := nth(2, st)
		sdir := nth(3, st)
		nfrom := alCons(op, xaoRevAppend(revPrefix, alCons(sfrom, suffix)))
		nto := alCons(op, xaoRevAppend(revPrefix, alCons(sto, suffix)))
		return xaoLiftArgSteps(
			op,
			revPrefix,
			suffix,
			alTail(steps),
			alCons([]any{nfrom, nto, srule, sdir}, acc),
		)
	}
}

// Lift only changed arguments, carrying a reversed output list so each lifted step is appended once.
func xaoExpandCongArgs(op any, aRem any, bRem any, revPrefix any, adj []any, rawV []any, n int64, depth any, revSteps any) any {
	if ((aRem == nil) || (bRem == nil)) {
		return reverse(revSteps)
	} else {
		ai := alHead(aRem)
		bi := alHead(bRem)
		tailA := alTail(aRem)
		tailB := alTail(bRem)
		sub := xaoExplainNodes(ai, bi, adj, rawV, n, alWrap((depth - 1)))
		next := func() any {
			if (sub == nil) {
				return revSteps
			} else {
				return xaoRevAppend(
					xaoLiftArgSteps(op, revPrefix, xaoExprsOfNids(tailA, rawV, nil), sub, nil),
					revSteps,
				)
			}
		}()
		bexpr := xaoNdExpr(alAt(rawV, bi))
		return xaoExpandCongArgs(op, tailA, tailB, alCons(bexpr, revPrefix), adj, rawV, n, depth, next)
	}
}

// Expand one proof-forest edge into concrete rewrite steps (direct rule/fold or congruence expansion).
func xaoExpandOneEdge(fwdP any, edge any, adj []any, rawV []any, n int64, depth any) any {
	kind := alAt(edge, 2)
	u := alAt(edge, 0)
	v := alAt(edge, 1)
	if (alEq(kind, alSym("rule")) || alEq(kind, alSym("const-fold"))) {
		src := func() any { if alTruthy(fwdP) { return u }; return v }()
		dst := func() any { if alTruthy(fwdP) { return v }; return u }()
		rname := alAt(edge, 3)
		dir := func() any { if alTruthy(fwdP) { return alAt(edge, 4) }; return xaoFlipDir(alAt(edge, 4)) }()
		tu := xaoNdExpr(alAt(rawV, src))
		tv := xaoNdExpr(alAt(rawV, dst))
		if alEqual(tu, tv) {
			return nil
		} else {
			return []any{[]any{tu, tv, rname, dir}}
		}
	} else {
		n1 := func() any { if alTruthy(fwdP) { return u }; return v }()
		n2 := func() any { if alTruthy(fwdP) { return v }; return u }()
		e1 := xaoNdEnode(alAt(rawV, n1))
		e2 := xaoNdEnode(alAt(rawV, n2))
		if (alEq(alHead(e1), alSym("app")) && alEq(alHead(e2), alSym("app"))) {
			return xaoExpandCongArgs(nth(1, e1), nth(2, e1), nth(2, e2), nil, adj, rawV, n, depth, nil)
		} else {
			return nil
		}
	}
}

// Flatten proof edges in order without re-copying the accumulated prefix on each edge.
func xaoExpandPath(path any, adj []any, rawV []any, n int64, depth any, revSteps any) any {
	if (path == nil) {
		return reverse(revSteps)
	} else {
		rec := alHead(path)
		sub := xaoExpandOneEdge(alHead(rec), alTail(rec), adj, rawV, n, depth)
		return xaoExpandPath(alTail(path), adj, rawV, n, depth, xaoRevAppend(sub, revSteps))
	}
}

// Generate an equational rewrite step sequence between two e-node IDs up to a recursion depth cap.
func xaoExplainNodes(u any, v any, adj []any, rawV []any, n int64, depth any) any {
	if ((u == v) || (depth <= 0)) {
		return nil
	} else {
		tu := xaoNdExpr(alAt(rawV, u))
		tv := xaoNdExpr(alAt(rawV, v))
		if alEqual(tu, tv) {
			return nil
		} else {
			path := xaoBfsPathFlat(u, v, adj, n)
			return xaoExpandPath(path, adj, rawV, n, depth, nil)
		}
	}
}

// Record each step's destination expression mapped to its latest `(index . tail)` for O(K) cycle pruning.
// local
func xaoIndexStepTails(steps any, idx int64, acc any) any {
	if (steps == nil) {
		return acc
	} else {
		st := alHead(steps)
		return xaoIndexStepTails(
			alTail(steps),
			alWrap((idx + 1)),
			alPut(acc, nth(1, st), alCons(idx, alTail(steps))),
		)
	}
}

// Single-pass O(K) loop excision jumping directly past the last step that returns to `src`.
// local
func xaoPruneStepsIndexed(steps any, idx int64, lastTail any, acc any) any {
	if (steps == nil) {
		return reverse(acc)
	} else {
		st := alHead(steps)
		hit := alMapGetOr(lastTail, nth(0, st), nil)
		if ((!(hit == nil)) && (alHead(hit) >= idx)) {
			return xaoPruneStepsIndexed(alTail(hit), alWrap((alHead(hit) + 1)), lastTail, acc)
		} else {
			return xaoPruneStepsIndexed(alTail(steps), alWrap((idx + 1)), lastTail, alCons(st, acc))
		}
	}
}

// Excise redundant rewrite loops from a generated proof step chain in O(K) time.
func xaoPruneSteps(steps any, acc any) any {
	if (steps == nil) {
		return reverse(acc)
	} else {
		return xaoPruneStepsIndexed(steps, 0, xaoIndexStepTails(steps, 0, map[any]any{}), acc)
	}
}

// Extract a pruned, shortest-path equational proof certificate between original and extracted e-nodes.
func xaoExplain(src any, dst any, eg any) any {
	n := xaoEgNext(eg)
	adj := xaoBuildAdjFlat(xaoEgPedges(eg), vecMake(n, nil))
	rawV := xaoPvToVec(alAt(eg, 2), 0, n, vecMake(n, nil))
	rawsteps := xaoExplainNodes(src, dst, adj, rawV, n, 64)
	return xaoPruneSteps(rawsteps, nil)
}

