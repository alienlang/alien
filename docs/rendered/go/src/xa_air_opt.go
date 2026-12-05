// [Alien pure view (go) | 591 fns, 0 structs | 0 effectful]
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
func alDiv(a, b int64) int64 { q := a / b; if a%b != 0 && (a < 0) != (b < 0) { return q - 1 }; return q } // floored
func alMod(a, b int64) int64 { m := a % b; if m != 0 && (m < 0) != (b < 0) { return m + b }; return m } // floored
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
func alSub(s any, i, j int64) any {
	switch x := s.(type) {
	case string:
		return x[i:j]
	case []any:
		return x[i:j]
	default:
		return nil
	}
}
func alStr(x any) string { if s, ok := x.(string); ok { return s }; return "" }
func alCat(parts ...any) string { out := ""; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }
func alGet(m map[any]any, k any) any { return m[k] }
func alPut(m any, k, v any) any {
	if mp, ok := m.(map[any]any); ok {
		out := make(map[any]any, len(mp)+1)
		for mk, mv := range mp { out[mk] = mv }
		out[k] = v
		return out
	}
	return m
}
func alHas(m map[any]any, k any) bool { _, ok := m[k]; return ok }
func alDel(m map[any]any, k any) map[any]any {
	out := make(map[any]any, len(m))
	for mk, mv := range m { if mk != k { out[mk] = mv } }
	return out
}
func alBigInt(s string) any { return s } // arbitrary-precision Alien integer

// List of integer basic-block IDs (e.g., RPO orderings and CFG successor lists).
type XaAirOptIntList = []int64

// List of SSA variable names used across DCE and fact-propagation passes.
type XaAirOptStrList = []string

// SSA variable live use-count map (`vname -> refcount`) for backward DCE.
type XaAirOptUseMap = map[string]int64

// String/SSA-name membership set used by persistent-LCA join intersections.
type XaAirOptStrSet = map[string]bool

// Basic-block ID membership set used by RPO and CFG reachability traversals.
type XaAirOptIntSet = map[int64]bool

// String-to-string lookup map alias for optimizer metadata passes.
type XaAirOptStrMap = map[string]string

// Wraps an integer modulo 2^61 into the signed 61-bit fixnum range [-2^60, 2^60-1].
// Used by AIR-H constant folding to preserve wrapping h.fx.* arithmetic semantics.
func xaAirOptFxWrap(n any) int64 {
	if alTruthy(xaAirLFixnumFits(n)) {
		return n
	} else {
		m := 2305843009213693952
		r := alMod(n, m)
		if (r >= 1152921504606846976) {
			return (r - m)
		} else {
			return r
		}
	}
}

// Tail-recursive helper searching for an exact power-of-two exponent in 1..60, or -1.
func xaAirOptPow2ExpLoop(n any, p any, k int64) int64 {
	if (k > 60) {
		return -1
	} else if (n == p) {
		return k
	} else if (n < p) {
		return -1
	} else {
		return xaAirOptPow2ExpLoop(n, (p * 2), alWrap((k + 1)))
	}
}

// Returns the base-2 exponent for exact powers of two up to 2^60, or -1 otherwise.
// Used by AIR-L strength reduction to lower constant l.mul into l.shl.
func xaAirOptPow2Exp(n any) int64 {
	if ((!numberp(n)) || (n < 2)) {
		return -1
	} else {
		return xaAirOptPow2ExpLoop(n, 2, 1)
	}
}

// Computes 2^k via tail-recursive doubling for AIR-L constant left-shift folding.
func xaAirOptPow2Val(k int64, acc any) any {
	if (k <= 0) {
		return acc
	} else {
		return xaAirOptPow2Val(alWrap((k - 1)), (acc * 2))
	}
}

// Unsigned 64-bit less-than comparison on signed two's-complement integers.
// Used to constant-fold AIR-L unsigned comparisons (l.ult/l.ule/l.ugt/l.uge).
func xaAirOptU64Lt(a any, b any) bool {
	if ((a >= 0) && (b < 0)) {
		return true
	} else if ((a < 0) && (b >= 0)) {
		return nil
	} else {
		return (a < b)
	}
}

// Structural (equal) membership check over a list for fact deduplication and CFG queries.
func xaAirOptListHasEqP(xs []any, item any) bool {
	if (xs == nil) {
		return nil
	} else if alEqual(alHead(xs), item) {
		return true
	} else {
		return xaAirOptListHasEqP(alTail(xs), item)
	}
}

// Inserts a non-nil fact into a deduplicated fact list, leaving duplicates unchanged.
func xaAirOptFactsAdd(facts []any, f any) []any {
	if (f == nil) {
		return facts
	} else if alTruthy(xaAirOptListHasEqP(facts, f)) {
		return facts
	} else {
		return alCons(f, facts)
	}
}

// Unions two fact lists into a single deduplicated fact list.
func xaAirOptFactsMerge(base []any, extra []any) []any {
	if (extra == nil) {
		return base
	} else {
		return xaAirOptFactsMerge(xaAirOptFactsAdd(base, alHead(extra)), alTail(extra))
	}
}

// Tail-recursive filter removing attribute or fact entries matching a key (bare or pair).
func xaAirOptAttrsDelLoop(attrs []any, key string, acc []any) []any {
	if (attrs == nil) {
		return reverse(acc)
	} else {
		it := alHead(attrs)
		if alTruthy(func() any {
			if pairp(it) {
				return alOr(
					alEqual(alStr(alHead(it)), key),
					func() any {
						return alAnd(
							(alLen(key) > 0),
							func() any {
								return alAnd(
									func() any {
										c := alAt(key, 0)
										return ((c == 40) || (c == 39))
									}(),
									func() any {
										return alEqual(alStr(it), key)
									},
								)
							},
						)
					},
				)
			} else {
				return alEqual(alStr(it), key)
			}
		}()) {
			return xaAirOptAttrsDelLoop(alTail(attrs), key, acc)
		} else {
			return xaAirOptAttrsDelLoop(alTail(attrs), key, alCons(it, acc))
		}
	}
}

// Replaces or prepends a (key val) entry in an attribute list, dropping any prior binding.
func xaAirOptAttrsSet(attrs []any, key string, val any) []any {
	return alCons([]any{key, val}, xaAirOptAttrsDelLoop(attrs, key, nil))
}

// Deletes all entries matching a key from an instruction or block attribute list.
func xaAirOptAttrsDel(attrs []any, key string) []any {
	return xaAirOptAttrsDelLoop(attrs, key, nil)
}

// Persistent-LCA fact-map: (vec hamt log depth)
// log node: (vec key hamt-at-node prev-log) or nil when depth == 0.
// Strictly monotonic updates allow O(|delta1| + |delta2|) exact join-point intersection.
func xaAirOptFmapEmpty() []any {
	return []any{map[any]any{}, nil, 0}
}

// Looks up the proven fact list recorded for an SSA value name in a fact-map.
func xaAirOptFmapGet(fm []any, vn string) []any {
	return alGet(alVecRef(fm, 0), vn)
}

// Stores a non-empty fact list in a fact-map while maintaining deterministic key order.
func xaAirOptFmapPut(fm []any, vn string, flist []any) []any {
	if (flist == nil) {
		return fm
	} else {
		m := alVecRef(fm, 0)
		nm := alPut(m, vn, flist)
		nlog := []any{vn, nm, alVecRef(fm, 1)}
		return []any{nm, nlog, alWrap((alVecRef(fm, 2) + 1))}
	}
}

// Records a non-empty fact list for an SSA value only if no entry already exists.
func xaAirOptFmapPutOnce(fm []any, vn string, flist []any) []any {
	if ((flist == nil) || alHas(alVecRef(fm, 0), vn)) {
		return fm
	} else {
		return xaAirOptFmapPut(fm, vn, flist)
	}
}

// Adds a single fact to an SSA value's entry in a fact-map without introducing duplicates.
func xaAirOptFmapAdd(fm []any, vn any, f any) []any {
	if ((vn == nil) || (f == nil)) {
		return fm
	} else {
		cur := xaAirOptFmapGet(fm, vn)
		nfl := xaAirOptFactsAdd(cur, f)
		if alEq(nfl, cur) {
			return fm
		} else {
			return xaAirOptFmapPut(fm, vn, nfl)
		}
	}
}

// Merges every fact from a list into an SSA value's entry in a fact-map.
func xaAirOptFmapAddList(fm []any, vn any, flist []any) []any {
	if (flist == nil) {
		return fm
	} else {
		return xaAirOptFmapAddList(xaAirOptFmapAdd(fm, vn, alHead(flist)), vn, alTail(flist))
	}
}

// Computes the set intersection of two fact lists for conservative CFG join-point merging.
func xaAirOptFactsInterLoop(fl1 []any, fl2 []any, acc []any) []any {
	if (fl1 == nil) {
		return reverse(acc)
	} else {
		f := alHead(fl1)
		if alTruthy(xaAirOptListHasEqP(fl2, f)) {
			return xaAirOptFactsInterLoop(alTail(fl1), fl2, alCons(f, acc))
		} else {
			return xaAirOptFactsInterLoop(alTail(fl1), fl2, acc)
		}
	}
}

// Walks keys in deterministic order to intersect fact lists common to both predecessor maps.
func xaAirOptFmapInterLoop(keys XaAirOptStrList, m1 map[any]any, m2 map[any]any, acc []any) []any {
	if (keys == nil) {
		return acc
	} else {
		vn := alHead(keys)
		fl1 := alGet(m1, vn)
		fl2 := alGet(m2, vn)
		if ((fl1 == nil) || (fl2 == nil)) {
			return xaAirOptFmapInterLoop(alTail(keys), m1, m2, acc)
		} else {
			common := xaAirOptFactsInterLoop(fl1, fl2, nil)
			return xaAirOptFmapInterLoop(
				alTail(keys),
				m1,
				m2,
				func() any { if (common == nil) { return acc }; return xaAirOptFmapPut(acc, vn, common) }(),
			)
		}
	}
}

// Walk two persistent update logs down to their lowest common ancestor (bounded step cap).
func xaAirOptLcaWalk(l1 any, d1 int64, l2 any, d2 int64, k1s XaAirOptStrList, k2m XaAirOptStrSet, steps int64) []any {
	if alEq(l1, l2) {
		return []any{true, l1, d1, k1s, k2m}
	} else if (steps >= 512) {
		return []any{nil, nil, 0, nil, nil}
	} else if (d1 > d2) {
		return xaAirOptLcaWalk(
			alVecRef(l1, 2),
			alWrap((d1 - 1)),
			l2,
			d2,
			alCons(alVecRef(l1, 0), k1s),
			k2m,
			alWrap((steps + 1)),
		)
	} else if (d2 > d1) {
		return xaAirOptLcaWalk(
			l1,
			d1,
			alVecRef(l2, 2),
			alWrap((d2 - 1)),
			k1s,
			alPut(k2m, alVecRef(l2, 0), true),
			alWrap((steps + 1)),
		)
	} else {
		return xaAirOptLcaWalk(
			alVecRef(l1, 2),
			alWrap((d1 - 1)),
			alVecRef(l2, 2),
			alWrap((d2 - 1)),
			alCons(alVecRef(l1, 0), k1s),
			alPut(k2m, alVecRef(l2, 0), true),
			alWrap((steps + 1)),
		)
	}
}

// Intersects only the delta keys modified since the LCA of two persistent fact-maps.
func xaAirOptFmapInterDelta(k1s XaAirOptStrList, k2m XaAirOptStrSet, seen XaAirOptStrSet, m1 map[any]any, m2 map[any]any, acc []any) []any {
	if (k1s == nil) {
		return acc
	} else {
		vn := alHead(k1s)
		if ((!(alHas(k2m, vn))) || alHas(seen, vn)) {
			return xaAirOptFmapInterDelta(alTail(k1s), k2m, seen, m1, m2, acc)
		} else {
			nseen := alPut(seen, vn, true)
			fl1 := alGet(m1, vn)
			fl2 := alGet(m2, vn)
			if ((fl1 == nil) || (fl2 == nil)) {
				return xaAirOptFmapInterDelta(alTail(k1s), k2m, nseen, m1, m2, acc)
			} else {
				common := xaAirOptFactsInterLoop(fl1, fl2, nil)
				cur := xaAirOptFmapGet(acc, vn)
				if ((common == nil) || alEqual(common, cur)) {
					return xaAirOptFmapInterDelta(alTail(k1s), k2m, nseen, m1, m2, acc)
				} else {
					return xaAirOptFmapInterDelta(alTail(k1s), k2m, nseen, m1, m2, xaAirOptFmapPut(acc, vn, common))
				}
			}
		}
	}
}

// Fallback cap only when two maps share no common ancestor within 512 log steps.
func xaAirOptJoinLimit() int64 {
	return 1536
}

// Intersects two predecessor fact-maps at a CFG join, dropping all facts above xa-air-opt-join-limit.
func xaAirOptFmapInter(fm1 []any, fm2 []any) []any {
	if alEq(fm1, fm2) {
		return fm1
	} else {
		d1 := alVecRef(fm1, 2)
		d2 := alVecRef(fm2, 2)
		if ((d1 == 0) || (d2 == 0)) {
			return xaAirOptFmapEmpty()
		} else {
			m1 := alVecRef(fm1, 0)
			m2 := alVecRef(fm2, 0)
			if alEq(m1, m2) {
				return fm1
			} else {
				lca := xaAirOptLcaWalk(alVecRef(fm1, 1), d1, alVecRef(fm2, 1), d2, nil, map[any]any{}, 0)
				if alTruthy(nth(0, lca)) {
					blog := nth(1, lca)
					bd := nth(2, lca)
					k1s := nth(3, lca)
					k2m := nth(4, lca)
					base := func() any { if (blog == nil) { return xaAirOptFmapEmpty() }; return []any{alVecRef(blog, 1), blog, bd} }()
					if ((k1s == nil) || (alLen(k2m) == 0)) {
						return base
					} else {
						return xaAirOptFmapInterDelta(k1s, k2m, map[any]any{}, m1, m2, base)
					}
				} else {
					n1 := alLen(m1)
					n2 := alLen(m2)
					if ((n1 > xaAirOptJoinLimit()) || (n2 > xaAirOptJoinLimit())) {
						return xaAirOptFmapEmpty()
					} else if (n1 <= n2) {
						return xaAirOptFmapInterLoop(mapKeys(m1), m1, m2, xaAirOptFmapEmpty())
					} else {
						return xaAirOptFmapInterLoop(mapKeys(m2), m2, m1, xaAirOptFmapEmpty())
					}
				}
			}
		}
	}
}

// Persistent-LCA scalar map (for cint-m / shr1-m SSA metadata)
func xaAirOptPmapEmpty() []any {
	return []any{map[any]any{}, nil, 0}
}

// Looks up a key in a persistent-LCA scalar map, returning `(t . val)` or `nil`.
func xaAirOptPmapGet(pm []any, k string) any {
	return xaSbGet(k, alVecRef(pm, 0))
}

// Tests whether a key is bound in a persistent-LCA scalar map.
func xaAirOptPmapHasP(pm []any, k string) bool {
	return alHas(alVecRef(pm, 0), k)
}

// Inserts a key-value entry into a persistent-LCA scalar map if absent, recording a log node.
func xaAirOptPmapPut(pm []any, k string, v any) []any {
	if alHas(alVecRef(pm, 0), k) {
		return pm
	} else {
		return xaAirOptPmapAdd(pm, k, v)
	}
}

// Extends a persistent scalar map when the caller already proved the key absent.
func xaAirOptPmapAdd(pm []any, k string, v any) []any {
	nm := alPut(alVecRef(pm, 0), k, v)
	nlog := []any{k, nm, alVecRef(pm, 1)}
	return []any{nm, nlog, alWrap((alVecRef(pm, 2) + 1))}
}

// Intersects delta keys modified since the LCA of two persistent scalar maps.
func xaAirOptPmapInterDelta(k1s XaAirOptStrList, k2m XaAirOptStrSet, seen XaAirOptStrSet, m1 map[any]any, m2 map[any]any, acc []any) []any {
	if (k1s == nil) {
		return acc
	} else {
		k := alHead(k1s)
		if ((!(alHas(k2m, k))) || alHas(seen, k)) {
			return xaAirOptPmapInterDelta(alTail(k1s), k2m, seen, m1, m2, acc)
		} else {
			nseen := alPut(seen, k, true)
			h1 := xaSbGet(k, m1)
			h2 := xaSbGet(k, m2)
			if ((!(h1 == nil)) && (!(h2 == nil)) && alEqual(alTail(h1), alTail(h2))) {
				return xaAirOptPmapInterDelta(alTail(k1s), k2m, nseen, m1, m2, xaAirOptPmapPut(acc, k, alTail(h1)))
			} else {
				return xaAirOptPmapInterDelta(alTail(k1s), k2m, nseen, m1, m2, acc)
			}
		}
	}
}

// Intersects two scalar maps over an explicit key list when LCA fallback triggers.
func xaAirOptPmapInterKeys(keys XaAirOptStrList, m1 map[any]any, m2 map[any]any, acc []any) []any {
	if (keys == nil) {
		return acc
	} else {
		k := alHead(keys)
		h1 := xaSbGet(k, m1)
		h2 := xaSbGet(k, m2)
		if ((!(h1 == nil)) && (!(h2 == nil)) && alEqual(alTail(h1), alTail(h2))) {
			return xaAirOptPmapInterKeys(alTail(keys), m1, m2, xaAirOptPmapPut(acc, k, alTail(h1)))
		} else {
			return xaAirOptPmapInterKeys(alTail(keys), m1, m2, acc)
		}
	}
}

// Intersects two persistent-LCA scalar maps at a CFG join point.
func xaAirOptPmapInter(pm1 []any, pm2 []any) []any {
	if alEq(pm1, pm2) {
		return pm1
	} else {
		d1 := alVecRef(pm1, 2)
		d2 := alVecRef(pm2, 2)
		if ((d1 == 0) || (d2 == 0)) {
			return xaAirOptPmapEmpty()
		} else {
			m1 := alVecRef(pm1, 0)
			m2 := alVecRef(pm2, 0)
			if alEq(m1, m2) {
				return pm1
			} else {
				lca := xaAirOptLcaWalk(alVecRef(pm1, 1), d1, alVecRef(pm2, 1), d2, nil, map[any]any{}, 0)
				if alTruthy(nth(0, lca)) {
					blog := nth(1, lca)
					bd := nth(2, lca)
					k1s := nth(3, lca)
					k2m := nth(4, lca)
					base := func() any { if (blog == nil) { return xaAirOptPmapEmpty() }; return []any{alVecRef(blog, 1), blog, bd} }()
					if ((k1s == nil) || (alLen(k2m) == 0)) {
						return base
					} else {
						return xaAirOptPmapInterDelta(k1s, k2m, map[any]any{}, m1, m2, base)
					}
				} else {
					n1 := alLen(m1)
					n2 := alLen(m2)
					if ((n1 > xaAirOptJoinLimit()) || (n2 > xaAirOptJoinLimit())) {
						return xaAirOptPmapEmpty()
					} else if (n1 <= n2) {
						return xaAirOptPmapInterKeys(mapKeys(m1), m1, m2, xaAirOptPmapEmpty())
					} else {
						return xaAirOptPmapInterKeys(mapKeys(m2), m2, m1, xaAirOptPmapEmpty())
					}
				}
			}
		}
	}
}

// Generic operand substitution (subst maps vname -> operand)
// Transitively resolves a 'var operand through a substitution map (capped at 64 hops against cycles).
func xaAirOptSubstResolve(opnd any, subst any, steps any) any {
	if ((steps >= 64) || (!pairp(opnd)) || (!(alEq(alHead(opnd), alSym("var"))))) {
		return opnd
	} else {
		rep := alGet(subst, nth(1, opnd))
		if (rep == nil) {
			return opnd
		} else {
			return xaAirOptSubstResolve(rep, subst, alWrap((steps + 1)))
		}
	}
}

// Rewrites a target's edge arguments only when an actual copy substitution is present.
func xaAirOptSubstBlkref(opnd any, subst any) any {
	if (pairp(opnd) && alEq(alHead(opnd), alSym("blk-ref"))) {
		args := nth(2, opnd)
		nargs := xaAirOptSubstOpsIfChanged(args, args, subst)
		if alEq(args, nargs) {
			return opnd
		} else {
			return []any{alSym("blk-ref"), nth(1, opnd), nargs}
		}
	} else {
		return opnd
	}
}

// Rewrites a single operand ('var, 'blk-ref, or 'sw-arm) through a value-substitution map.
func xaAirOptSubstOp(opnd any, subst any) any {
	if (!pairp(opnd)) {
		return opnd
	} else {
		tag := alHead(opnd)
		if alEq(tag, alSym("var")) {
			return xaAirOptSubstResolve(opnd, subst, 0)
		} else if alEq(tag, alSym("blk-ref")) {
			return xaAirOptSubstBlkref(opnd, subst)
		} else if alEq(tag, alSym("sw-arm")) {
			r0 := xaAirOptSubstBlkref(nth(2, opnd), subst)
			if alEq(r0, nth(2, opnd)) {
				return opnd
			} else {
				return []any{alSym("sw-arm"), nth(1, opnd), r0}
			}
		} else {
			return opnd
		}
	}
}

// Copies the known-unchanged prefix onto a reversed operand accumulator without looking up any substitutions.
// local
func xaAirOptSubstOpsPrefixRev(ops any, until any, acc any) any {
	if alEq(ops, until) {
		return acc
	} else {
		return xaAirOptSubstOpsPrefixRev(alTail(ops), until, alCons(alHead(ops), acc))
	}
}

// Reuses unchanged operands, copying the prefix only at the first replacement.
// local
func xaAirOptSubstOpsIfChanged(ops any, orig any, subst any) any {
	if (ops == nil) {
		return orig
	} else {
		op := alHead(ops)
		next := xaAirOptSubstOp(op, subst)
		if alEq(op, next) {
			return xaAirOptSubstOpsIfChanged(alTail(ops), orig, subst)
		} else {
			return xaAirOptSubstOps(alTail(ops), subst, alCons(next, xaAirOptSubstOpsPrefixRev(orig, ops, nil)))
		}
	}
}

// Applies operand substitution across an instruction or terminator operand list in order.
func xaAirOptSubstOps(ops any, subst any, acc any) any {
	if (ops == nil) {
		return reverse(acc)
	} else {
		return xaAirOptSubstOps(alTail(ops), subst, alCons(xaAirOptSubstOp(alHead(ops), subst), acc))
	}
}

// Checks whether any fact in a list is a ("len-of" v) whose referenced variable appears in subst.
func xaAirOptSubstFactsNeedP(facts any, subst any) any {
	if (facts == nil) {
		return nil
	} else if (pairp(alHead(facts)) &&
		alEqual(alHead(alHead(facts)), "len-of") &&
		pairp(alTail(alHead(facts))) &&
		alHas(subst, nth(1, alHead(facts)))) {
		return true
	} else {
		return xaAirOptSubstFactsNeedP(alTail(facts), subst)
	}
}

// Rewrites ("len-of" v) variable references inside an instruction's fact list through subst (dropping non-var rewrites).
func xaAirOptSubstFacts(facts any, subst any, acc any) any {
	if (facts == nil) {
		return reverse(acc)
	} else {
		f := alHead(facts)
		if (pairp(f) && alEqual(alHead(f), "len-of") && pairp(alTail(f)) && alHas(subst, nth(1, f))) {
			rep := xaAirOptSubstResolve([]any{alSym("var"), nth(1, f)}, subst, 0)
			return xaAirOptSubstFacts(
				alTail(facts),
				subst,
				func() any { if (pairp(rep) && alEq(alHead(rep), alSym("var"))) { return alCons([]any{"len-of", alHead(alTail(rep))}, acc) }; return acc }(),
			)
		} else {
			return xaAirOptSubstFacts(alTail(facts), subst, alCons(f, acc))
		}
	}
}

// Rewrites an instruction's operands and ("len-of" v) facts via a substitution map, keeping h.refine's first arg a 'var
// so verifier invariants hold when a refined value folds to a constant.
func xaAirOptSubstInst(ins any, subst any) any {
	if (alLen(subst) == 0) {
		return ins
	} else {
		ia := func() any { if pairp(ins) { return alTail(ins) }; return nil }()
		ib := func() any { if pairp(ia) { return alTail(ia) }; return nil }()
		ic := func() any { if pairp(ib) { return alTail(ib) }; return nil }()
		args := func() any { if pairp(ic) { return alHead(ic) }; return nil }()
		id := func() any { if pairp(ic) { return alTail(ic) }; return nil }()
		facts := func() any { if pairp(id) { return alHead(id) }; return nil }()
		nargs := xaAirOptSubstOpsIfChanged(args, args, subst)
		nfacts := func() any { if (pairp(facts) && alTruthy(xaAirOptSubstFactsNeedP(facts, subst))) { return xaAirOptSubstFacts(facts, subst, nil) }; return facts }()
		if (alEq(nargs, args) && alEq(nfacts, facts)) {
			return ins
		} else {
			op := func() any { if pairp(ib) { return alHead(ib) }; return nil }()
			ie := func() any { if pairp(id) { return alTail(id) }; return nil }()
			ig := func() any { if pairp(ie) { return alTail(ie) }; return nil }()
			keptArgs := func() any {
				if ((!(alEq(args, nargs))) &&
					pairp(nargs) &&
					(alEqual(op, "h.refine") || alEq(op, alSym("h.refine"))) &&
					(!(alEq(xaAirVOpTag(alHead(nargs)), alSym("var"))))) {
					return alCons(alHead(args), alTail(nargs))
				} else {
					return nargs
				}
			}()
			return xaAirMkInst(
				func() any { if pairp(ia) { return alHead(ia) }; return nil }(),
				op,
				keptArgs,
				nfacts,
				func() any { if pairp(ie) { return alHead(ie) }; return nil }(),
				func() any { if pairp(ig) { return alHead(ig) }; return nil }(),
			)
		}
	}
}

// Applies operand substitution to every instruction in a block's instruction vector.
func xaAirOptSubstInstsLoop(insts any, i any, n any, subst any, acc any) any {
	if (i >= n) {
		return xaAirListToVec(reverse(acc))
	} else {
		return xaAirOptSubstInstsLoop(
			insts,
			alWrap((i + 1)),
			n,
			subst,
			alCons(xaAirOptSubstInst(alVecRef(insts, i), subst), acc),
		)
	}
}

// Applies operand substitution to all operands and block-reference args of a block terminator.
func xaAirOptSubstTerm(term any, subst any) any {
	if ((term == nil) || (alLen(subst) == 0)) {
		return term
	} else {
		args := xaAirTermArgs(term)
		nargs := xaAirOptSubstOpsIfChanged(args, args, subst)
		if alEq(nargs, args) {
			return term
		} else {
			return xaAirMkTerm(xaAirTermOp(term), nargs, xaAirTermSrc(term), xaAirTermAttrs(term))
		}
	}
}

// Reuses unchanged instruction vectors without re-analyzing the unchanged prefix when an edit is found.
// local
func xaAirOptSubstInstsIfChanged(insts []any, i int64, n int64, subst any) any {
	if (i >= n) {
		return insts
	} else {
		ins := alVecRef(insts, i)
		next := xaAirOptSubstInst(ins, subst)
		if alEq(ins, next) {
			return xaAirOptSubstInstsIfChanged(insts, alWrap((i + 1)), n, subst)
		} else {
			return xaAirOptSubstInstsLoop(
				insts,
				alWrap((i + 1)),
				n,
				subst,
				alCons(next, xaAirOptGvnPrefix(insts, 0, i, nil)),
			)
		}
	}
}

// Finalizes deferred copy/elision substitutions across every instruction and terminator in a block vector.
func xaAirOptApplySubstBlks(blocks any, b any, nb any, subst any, acc any) any {
	if (b >= nb) {
		return xaAirListToVec(reverse(acc))
	} else {
		blk := alVecRef(blocks, b)
		ba := func() any { if pairp(blk) { return alTail(blk) }; return nil }()
		bb := func() any { if pairp(ba) { return alTail(ba) }; return nil }()
		bc := func() any { if pairp(bb) { return alTail(bb) }; return nil }()
		bd := func() any { if pairp(bc) { return alTail(bc) }; return nil }()
		insts := func() any { if pairp(bd) { return alHead(bd) }; return nil }()
		be := func() any { if pairp(bd) { return alTail(bd) }; return nil }()
		term := func() any { if pairp(be) { return alHead(be) }; return nil }()
		bf := func() any { if pairp(be) { return alTail(be) }; return nil }()
		ninsts := xaAirOptSubstInstsIfChanged(insts, 0, alLen(insts), subst)
		nterm := xaAirOptSubstTerm(term, subst)
		nblk := func() any {
			if (alEq(ninsts, insts) && alEq(nterm, term)) {
				return blk
			} else {
				return xaAirMkBlk(
					func() any { if pairp(ba) { return alHead(ba) }; return nil }(),
					func() any { if pairp(bb) { return alHead(bb) }; return nil }(),
					func() any { if pairp(bc) { return alHead(bc) }; return nil }(),
					ninsts,
					nterm,
					func() any { if pairp(bf) { return alHead(bf) }; return nil }(),
				)
			}
		}()
		return xaAirOptApplySubstBlks(blocks, alWrap((b + 1)), nb, subst, alCons(nblk, acc))
	}
}

// Rebuild valtbl, valord, blkidx cleanly from blocks vector
// Registers a block's SSA parameters into the rebuilt value table and declaration-order list.
func xaAirOptRegParamsVt(params any, blkId any, valtbl any, valordRev any, vid any) any {
	if (params == nil) {
		return []any{valtbl, valordRev, vid}
	} else {
		p := alHead(params)
		pname := nth(0, p)
		pty := nth(1, p)
		pfacts := nth(2, p)
		return xaAirOptRegParamsVt(
			alTail(params),
			blkId,
			alPut(valtbl, pname, []any{vid, pty, pfacts, blkId, -1, "param"}),
			alCons(pname, valordRev),
			alWrap((vid + 1)),
		)
	}
}

// Registers an instruction's destination SSA values into the rebuilt value table with def coordinates.
func xaAirOptRegDstsVt(dsts any, op any, facts any, blkId any, idx any, valtbl any, valordRev any, vid any) any {
	if (dsts == nil) {
		return []any{valtbl, valordRev, vid}
	} else {
		d := alHead(dsts)
		dname := nth(0, d)
		dty := nth(1, d)
		return xaAirOptRegDstsVt(
			alTail(dsts),
			op,
			facts,
			blkId,
			idx,
			alPut(valtbl, dname, []any{vid, dty, facts, blkId, idx, op}),
			alCons(dname, valordRev),
			alWrap((vid + 1)),
		)
	}
}

// Scans a block's instruction vector to populate the rebuilt value table and value-order list,
// inlining the common 0-dst and 1-dst cases to avoid per-instruction helper tuple allocation and walking
// the air-inst spine once for dsts, op and facts instead of once per accessor call.
// local
func xaAirOptRegInstsVt(insts []any, i int64, n int64, blkId int64, valtbl any, valordRev any, vid any) any {
	if (i >= n) {
		return []any{valtbl, valordRev, vid}
	} else {
		ins := alVecRef(insts, i)
		ia := func() any { if pairp(ins) { return alTail(ins) }; return nil }()
		dsts := func() any { if pairp(ia) { return alHead(ia) }; return nil }()
		if (dsts == nil) {
			return xaAirOptRegInstsVt(insts, alWrap((i + 1)), n, blkId, valtbl, valordRev, vid)
		} else {
			ib := func() any { if pairp(ia) { return alTail(ia) }; return nil }()
			op := func() any { if pairp(ib) { return alHead(ib) }; return nil }()
			ic := func() any { if pairp(ib) { return alTail(ib) }; return nil }()
			id := func() any { if pairp(ic) { return alTail(ic) }; return nil }()
			facts := func() any { if pairp(id) { return alHead(id) }; return nil }()
			if (alTail(dsts) == nil) {
				d := alHead(dsts)
				dname := nth(0, d)
				dty := nth(1, d)
				return xaAirOptRegInstsVt(
					insts,
					alWrap((i + 1)),
					n,
					blkId,
					alPut(valtbl, dname, []any{vid, dty, facts, blkId, i, op}),
					alCons(dname, valordRev),
					alWrap((vid + 1)),
				)
			} else {
				st := xaAirOptRegDstsVt(dsts, op, facts, blkId, i, valtbl, valordRev, vid)
				return xaAirOptRegInstsVt(insts, alWrap((i + 1)), n, blkId, nth(0, st), nth(1, st), nth(2, st))
			}
		}
	}
}

// Renumbers blocks contiguously from 0 while rebuilding blkidx, valtbl, and valord.
func xaAirOptRebuildBlksLoop(blocks any, b any, nb any, blkAcc any, valtbl any, valordRev any, vid any, blkidx any) any {
	if (b >= nb) {
		return []any{xaAirListToVec(reverse(blkAcc)), valtbl, reverse(valordRev), blkidx}
	} else {
		blk0 := alVecRef(blocks, b)
		ba := func() any { if pairp(blk0) { return alTail(blk0) }; return nil }()
		bid := func() any { if pairp(ba) { return alHead(ba) }; return nil }()
		bb := func() any { if pairp(ba) { return alTail(ba) }; return nil }()
		bname := func() any { if pairp(bb) { return alHead(bb) }; return nil }()
		bc := func() any { if pairp(bb) { return alTail(bb) }; return nil }()
		bparams := func() any { if pairp(bc) { return alHead(bc) }; return nil }()
		bd := func() any { if pairp(bc) { return alTail(bc) }; return nil }()
		insts := func() any { if pairp(bd) { return alHead(bd) }; return nil }()
		be := func() any { if pairp(bd) { return alTail(bd) }; return nil }()
		nblk := func() any {
			if (bid == b) {
				return blk0
			} else {
				return xaAirMkBlk(
					b,
					bname,
					bparams,
					insts,
					func() any { if pairp(be) { return alHead(be) }; return nil }(),
					func() any {
						bf := func() any { if pairp(be) { return alTail(be) }; return nil }()
						if pairp(bf) {
							return alHead(bf)
						} else {
							return nil
						}
					}(),
				)
			}
		}()
		nblkidx := alPut(blkidx, bname, b)
		stp := xaAirOptRegParamsVt(bparams, b, valtbl, valordRev, vid)
		sti := xaAirOptRegInstsVt(insts, 0, alLen(insts), b, nth(0, stp), nth(1, stp), nth(2, stp))
		return xaAirOptRebuildBlksLoop(
			blocks,
			alWrap((b + 1)),
			nb,
			alCons(nblk, blkAcc),
			nth(0, sti),
			nth(1, sti),
			nth(2, sti),
			nblkidx,
		)
	}
}

// Reconstructs an AIR function record with fresh valtbl, valord, and blkidx after IR rewrites.
func xaAirOptRebuildFn(fn any, blocks any) any {
	bi := xaAirOptRebuildBlksLoop(blocks, 0, alLen(blocks), nil, map[any]any{}, nil, 0, map[any]any{})
	return xaAirMkFn(
		xaAirFnName(fn),
		xaAirFnParams(fn),
		xaAirFnRets(fn),
		xaAirFnEffects(fn),
		xaAirFnCaps(fn),
		nth(0, bi),
		nth(1, bi),
		nth(2, bi),
		nth(3, bi),
		xaAirFnAttrs(fn),
	)
}

// The valtbl and valord walk of xa-air-opt-rebuild-blks-loop for blocks already numbered by position; returns
// `(valtbl valord)`, or nil as soon as a block's id differs from its index. Walks the air-blk spine once for
// id, params and insts.
func xaAirOptRebuildVtLoop(blocks any, b int64, nb int64, valtbl any, valordRev any, vid int64) any {
	if (b >= nb) {
		return []any{valtbl, reverse(valordRev)}
	} else {
		blk := alVecRef(blocks, b)
		ba := func() any { if pairp(blk) { return alTail(blk) }; return nil }()
		if (!(alEqual(func() any { if pairp(ba) { return alHead(ba) }; return nil }(), b))) {
			return nil
		} else {
			bb := func() any { if pairp(ba) { return alTail(ba) }; return nil }()
			bc := func() any { if pairp(bb) { return alTail(bb) }; return nil }()
			bparams := func() any { if pairp(bc) { return alHead(bc) }; return nil }()
			bd := func() any { if pairp(bc) { return alTail(bc) }; return nil }()
			insts := func() any { if pairp(bd) { return alHead(bd) }; return nil }()
			stp := xaAirOptRegParamsVt(bparams, b, valtbl, valordRev, vid)
			sti := xaAirOptRegInstsVt(insts, 0, alLen(insts), b, nth(0, stp), nth(1, stp), nth(2, stp))
			return xaAirOptRebuildVtLoop(blocks, alWrap((b + 1)), nb, nth(0, sti), nth(1, sti), nth(2, sti))
		}
	}
}

// xa-air-opt-rebuild-fn for blocks whose `blkidx` (name -> index) is already known, as after pruning: rebuilds only
// valtbl and valord, falling back to the full rebuild when a block id does not match its position.
func xaAirOptRebuildFnBi(fn any, blocks any, blkidx any) any {
	vr := xaAirOptRebuildVtLoop(blocks, 0, alLen(blocks), map[any]any{}, nil, 0)
	if (vr == nil) {
		return xaAirOptRebuildFn(fn, blocks)
	} else {
		return xaAirMkFn(
			xaAirFnName(fn),
			xaAirFnParams(fn),
			xaAirFnRets(fn),
			xaAirFnEffects(fn),
			xaAirFnCaps(fn),
			blocks,
			nth(0, vr),
			nth(1, vr),
			blkidx,
			xaAirFnAttrs(fn),
		)
	}
}

// Fast RPO-only CFG helper (skips preds, in-edges, htargets, and idom)
// Fast fixnum membership check over a short list of block IDs.
func xaAirOptIntInListP(x any, xs any) any {
	if (xs == nil) {
		return nil
	} else if (alHead(xs) == x) {
		return true
	} else {
		return xaAirOptIntInListP(x, alTail(xs))
	}
}

// Populates a hash set from a list of block IDs when a block exceeds the linear dedup threshold.
func xaAirOptIntsToMap(xs any, m any) any {
	if (xs == nil) {
		return m
	} else {
		return xaAirOptIntsToMap(alTail(xs), alPut(m, alHead(xs), true))
	}
}

// Scans terminator or h.catch.enter operands for blk-ref and sw-arm targets, deduplicating in first-seen order.
func xaAirOptBlkSuccsArgs(args any, blkidx any, acc any, seen any, cnt any) any {
	if (args == nil) {
		return []any{acc, seen, cnt}
	} else {
		a := alHead(args)
		tag := func() any { if pairp(a) { return alHead(a) }; return nil }()
		bid := func() any {
			if alEq(tag, alSym("blk-ref")) {
				return alGet(blkidx, nth(1, a))
			} else if alEq(tag, alSym("sw-arm")) {
				bref := nth(2, a)
				if (pairp(bref) && alEq(alHead(bref), alSym("blk-ref"))) {
					return alGet(blkidx, nth(1, bref))
				} else {
					return nil
				}
			} else {
				return nil
			}
		}()
		if (bid == nil) {
			return xaAirOptBlkSuccsArgs(alTail(args), blkidx, acc, seen, cnt)
		} else if (seen == nil) {
			if alTruthy(xaAirOptIntInListP(bid, acc)) {
				return xaAirOptBlkSuccsArgs(alTail(args), blkidx, acc, nil, cnt)
			} else {
				nacc := alCons(bid, acc)
				ncnt := alWrap((cnt + 1))
				nseen := func() any { if (ncnt >= 8) { return xaAirOptIntsToMap(nacc, map[any]any{}) }; return nil }()
				return xaAirOptBlkSuccsArgs(alTail(args), blkidx, nacc, nseen, ncnt)
			}
		} else if alHas(seen, bid) {
			return xaAirOptBlkSuccsArgs(alTail(args), blkidx, acc, seen, cnt)
		} else {
			return xaAirOptBlkSuccsArgs(
				alTail(args),
				blkidx,
				alCons(bid, acc),
				alPut(seen, bid, true),
				alWrap((cnt + 1)),
			)
		}
	}
}

// Scans block instructions for h.catch.enter and h.case targets without allocating per-block maps.
func xaAirOptBlkSuccsInsts(insts any, i any, n any, blkidx any, acc any, seen any, cnt any) any {
	if (i >= n) {
		return acc
	} else {
		ins := alVecRef(insts, i)
		op := xaAirInstOp(ins)
		if (alEqual(op, "h.catch.enter") ||
			alEq(op, alSym("h.catch.enter")) ||
			alEqual(op, "h.case") ||
			alEq(op, alSym("h.case"))) {
			res := xaAirOptBlkSuccsArgs(xaAirInstArgs(ins), blkidx, acc, seen, cnt)
			return xaAirOptBlkSuccsInsts(insts, alWrap((i + 1)), n, blkidx, nth(0, res), nth(1, res), nth(2, res))
		} else {
			return xaAirOptBlkSuccsInsts(insts, alWrap((i + 1)), n, blkidx, acc, seen, cnt)
		}
	}
}

// Checks whether any instruction in insts[i..n) is an h.case body-level dispatch.
// local
func xaAirOptInstsHasHcaseP(insts []any, i int64, n int64) bool {
	if (i >= n) {
		return nil
	} else {
		op := xaAirInstOp(alVecRef(insts, i))
		if (alEqual(op, "h.case") || alEq(op, alSym("h.case"))) {
			return true
		} else {
			return xaAirOptInstsHasHcaseP(insts, alWrap((i + 1)), n)
		}
	}
}

// Checks whether any block in `rpo` contains an h.case instruction whose arm targets must remain live.
// local
func xaAirOptRpoHasHcaseP(rpo any, blocks []any) bool {
	if (rpo == nil) {
		return nil
	} else {
		insts := xaAirBlkInsts(alVecRef(blocks, alHead(rpo)))
		if alTruthy(xaAirOptInstsHasHcaseP(insts, 0, alLen(insts))) {
			return true
		} else {
			return xaAirOptRpoHasHcaseP(alTail(rpo), blocks)
		}
	}
}

// Checks in O(B) whether any block carries the "handler" attribute (required for h.catch.enter targets).
func xaAirOptHasHandlerP(blocks any, b any, nb any) any {
	if (b >= nb) {
		return nil
	} else {
		blk := alVecRef(blocks, b)
		ba := func() any { if pairp(blk) { return alTail(blk) }; return nil }()
		bb := func() any { if pairp(ba) { return alTail(ba) }; return nil }()
		bc := func() any { if pairp(bb) { return alTail(bb) }; return nil }()
		bd := func() any { if pairp(bc) { return alTail(bc) }; return nil }()
		be := func() any { if pairp(bd) { return alTail(bd) }; return nil }()
		bf := func() any { if pairp(be) { return alTail(be) }; return nil }()
		if alTruthy(xaAirOptTagsHasP(func() any { if pairp(bf) { return alHead(bf) }; return nil }(), "handler")) {
			return true
		} else {
			return xaAirOptHasHandlerP(blocks, alWrap((b + 1)), nb)
		}
	}
}

// Successor IDs of terminator operands with at most two distinct `blk-ref` targets (the `jump` / `br` shapes),
// exactly as xa-air-opt-blk-succs-args lists them, without its bookkeeping tuple; 'slow for a `sw-arm` or a third
// distinct target.
func xaAirOptBlkSuccs2(args any, blkidx any, s1 any, s2 any) any {
	if (args == nil) {
		if (s1 == nil) {
			return nil
		} else if (s2 == nil) {
			return []any{s1}
		} else {
			return []any{s1, s2}
		}
	} else {
		a := alHead(args)
		tag := func() any { if pairp(a) { return alHead(a) }; return nil }()
		if alEq(tag, alSym("blk-ref")) {
			bid := alGet(blkidx, nth(1, a))
			if (bid == nil) {
				return xaAirOptBlkSuccs2(alTail(args), blkidx, s1, s2)
			} else if (s1 == nil) {
				return xaAirOptBlkSuccs2(alTail(args), blkidx, bid, nil)
			} else if (bid == s1) {
				return xaAirOptBlkSuccs2(alTail(args), blkidx, s1, s2)
			} else if (s2 == nil) {
				return xaAirOptBlkSuccs2(alTail(args), blkidx, s1, bid)
			} else if (bid == s2) {
				return xaAirOptBlkSuccs2(alTail(args), blkidx, s1, s2)
			} else {
				return alSym("slow")
			}
		} else if alEq(tag, alSym("sw-arm")) {
			return alSym("slow")
		} else {
			return xaAirOptBlkSuccs2(alTail(args), blkidx, s1, s2)
		}
	}
}

// Collects a block's deduplicated successor IDs from its terminator and (only when scan-insts-p) h.catch.enter ops.
func xaAirOptBlkSuccsOpt(blk any, blkidx any, scanInstsP any) any {
	term := func() any { if alTruthy(scanInstsP) { return nil }; return xaAirBlkTerm(blk) }()
	fast := func() any { if (alTruthy(scanInstsP) || (blkidx == nil) || (term == nil)) { return alSym("slow") }; return xaAirOptBlkSuccs2(xaAirTermArgs(term), blkidx, nil, nil) }()
	if (!(alEq(fast, alSym("slow")))) {
		return fast
	} else {
		return xaAirOptBlkSuccsGen(blk, blkidx, scanInstsP)
	}
}

// General case of xa-air-opt-blk-succs-opt.
func xaAirOptBlkSuccsGen(blk any, blkidx any, scanInstsP any) any {
	if (blkidx == nil) {
		return nil
	} else {
		term := xaAirBlkTerm(blk)
		tres := func() any { if (term == nil) { return nil }; return xaAirOptBlkSuccsArgs(xaAirTermArgs(term), blkidx, nil, nil, 0) }()
		acc0 := func() any { if (tres == nil) { return nil }; return nth(0, tres) }()
		seen0 := func() any { if (tres == nil) { return nil }; return nth(1, tres) }()
		cnt0 := func() any { if (tres == nil) { return 0 }; return nth(2, tres) }()
		acc := func() any {
			if alTruthy(scanInstsP) {
				insts := xaAirBlkInsts(blk)
				return xaAirOptBlkSuccsInsts(insts, 0, alLen(insts), blkidx, acc0, seen0, cnt0)
			} else {
				return acc0
			}
		}()
		if ((acc == nil) || (alTail(acc) == nil)) {
			return acc
		} else {
			return reverse(acc)
		}
	}
}

// Collects a block's deduplicated successor IDs directly from its terminator and any h.catch.enter ops.
func xaAirOptBlkSuccs(blk any, blkidx any) any {
	return xaAirOptBlkSuccsOpt(blk, blkidx, true)
}

// Maps each reachable block ID in an RPO list to its 0-based RPO rank using direct map updates.
func xaAirOptBuildRpoNum(rpo any, idx any, m any) any {
	if (rpo == nil) {
		return m
	} else {
		return xaAirOptBuildRpoNum(alTail(rpo), alWrap((idx + 1)), alPut(m, alHead(rpo), idx))
	}
}

// Fills a dense RPO rank table in place: slot `b` holds block `b`'s rank (-1 when unreachable) and the last slot the
// number of reachable blocks.
// local
// !unique: v: !i64-vec, -> !i64-vec
func xaAirOptRnFill(rpo any, idx int64, v []int64) []int64 {
	if (rpo == nil) {
		return i64VecSet(v, alWrap((alLen(v) - 1)), idx)
	} else {
		return xaAirOptRnFill(alTail(rpo), alWrap((idx + 1)), i64VecSet(v, alHead(rpo), idx))
	}
}

// RPO rank table of the reachable blocks `rpo` of an `nb`-block CFG: the dense table of xa-air-opt-rn-fill up to the
// dense cap, else the block -> rank map. Read it only through xa-air-opt-rn-get, -has and -count.
func xaAirOptRpoRank(rpo any, nb int64) any {
	if (nb <= xaAirOptDenseCap()) {
		return xaAirOptRnFill(rpo, 0, i64VecMake(alWrap((nb + 1)), -1))
	} else {
		return xaAirOptBuildRpoNum(rpo, 0, map[any]any{})
	}
}

// RPO rank of block `b` in a rank table, or nil when `b` is unreachable or not a block of the table's CFG.
func xaAirOptRnGet(rn any, b any) any {
	if i64Vecp(rn) {
		if (numberp(b) && (b >= 0) && (b < alWrap((alLen(rn) - 1)))) {
			r := alVecRef(rn, b)
			if (r < 0) {
				return nil
			} else {
				return r
			}
		} else {
			return nil
		}
	} else {
		return alGet(rn, b)
	}
}

// True when block `b` is reachable in a rank table.
func xaAirOptRnHas(rn any, b any) any {
	if i64Vecp(rn) {
		return (!(xaAirOptRnGet(rn, b) == nil))
	} else {
		return alHas(rn, b)
	}
}

// Number of reachable blocks recorded in a rank table.
func xaAirOptRnCount(rn any) any {
	if i64Vecp(rn) {
		return alVecRef(rn, alWrap((alLen(rn) - 1)))
	} else {
		return alLen(rn)
	}
}

// The block -> rank map of a rank table, for consumers outside this module (dominator construction).
func xaAirOptRnMap(rpo any, rn any) any {
	if i64Vecp(rn) {
		return xaAirOptBuildRpoNum(rpo, 0, map[any]any{})
	} else {
		return rn
	}
}

// Successor list of block `s`: computed from the block when `succs` is nil, else read from the precomputed table (a
// vector of successor lists indexed by block id, or a block -> successors map).
func xaAirOptSuccsAt(succs any, s any, blocks any, blkidx any, scanInstsP any) any {
	if (succs == nil) {
		return xaAirOptBlkSuccsOpt(alVecRef(blocks, s), blkidx, scanInstsP)
	} else if vecp(succs) {
		return alVecRef(succs, s)
	} else {
		return alGet(succs, s)
	}
}

// Iterative postorder DFS with dense visitation marks. The current cursor stays in arguments;
// a saved frame whose last successor is being visited needs only its block ID.
// local
// !unique: seen: !i64-vec
func xaAirOptRpoDfsDense(b any, edges any, parents any, seen []int64, post any, blocks any, blkidx any, scanInstsP any, succs any) any {
	if (edges == nil) {
		next := alCons(b, post)
		if (parents == nil) {
			return next
		} else {
			frame := alHead(parents)
			if pairp(frame) {
				return xaAirOptRpoDfsDense(
					alHead(frame),
					alTail(frame),
					alTail(parents),
					seen,
					next,
					blocks,
					blkidx,
					scanInstsP,
					succs,
				)
			} else {
				return xaAirOptRpoDfsDense(frame, nil, alTail(parents), seen, next, blocks, blkidx, scanInstsP, succs)
			}
		}
	} else {
		s := alHead(edges)
		more := alTail(edges)
		if (alVecRef(seen, s) == 0) {
			ss := xaAirOptSuccsAt(succs, s, blocks, blkidx, scanInstsP)
			return xaAirOptRpoDfsDense(
				s,
				ss,
				alCons(func() any { if (more == nil) { return b }; return alCons(b, more) }(), parents),
				i64VecSet(seen, s, 1),
				post,
				blocks,
				blkidx,
				scanInstsP,
				succs,
			)
		} else {
			return xaAirOptRpoDfsDense(b, more, parents, seen, post, blocks, blkidx, scanInstsP, succs)
		}
	}
}

// For large CFGs, build a sparse successor table instead of copying a large visitation vector in Stage 0.
// local
func xaAirOptRpoSuccs(blocks any, b any, nb any, blkidx any, scanInstsP any, acc any) any {
	if (b >= nb) {
		return acc
	} else {
		ss := xaAirOptBlkSuccsOpt(alVecRef(blocks, b), blkidx, scanInstsP)
		return xaAirOptRpoSuccs(
			blocks,
			alWrap((b + 1)),
			nb,
			blkidx,
			scanInstsP,
			func() any { if (ss == nil) { return acc }; return alPut(acc, b, ss) }(),
		)
	}
}

// Largest block or value count given a dense in-place `!i64-vec` scratch table: 4000 slots (32000 bytes) stay below the
// 32 KiB young-generation object limit, and bound the whole-vector copy each `i64-vec-set` makes in the Stage-0 VM.
func xaAirOptDenseCap() int64 {
	return 4000
}

// Start RPO at entry, with bounded dense scratch space and a sparse fallback for larger CFGs.
// local
func xaAirOptRpoDense(blocks any, blkidx any, scanInstsP any, succs any) any {
	nb := alLen(blocks)
	if (nb <= 0) {
		return nil
	} else {
		s0 := xaAirOptSuccsAt(succs, 0, blocks, blkidx, scanInstsP)
		if (s0 == nil) {
			return []any{0}
		} else if (nb <= xaAirOptDenseCap()) {
			return xaAirOptRpoDfsDense(
				0,
				s0,
				nil,
				i64VecSet(i64VecMake(nb, 0), 0, 1),
				nil,
				blocks,
				blkidx,
				scanInstsP,
				succs,
			)
		} else {
			sm := func() any { if (succs == nil) { return xaAirOptRpoSuccs(blocks, 1, nb, blkidx, scanInstsP, alPut(map[any]any{}, 0, s0)) }; return succs }()
			return xaAirVDfsRpoLoop([]any{alCons(0, s0)}, alPut(map[any]any{}, 0, true), nil, sm)
		}
	}
}

// Computes reachable RPO ordering and block-to-RPO-rank map from entry block 0, skipping instruction scans when no handler exists.
func xaAirOptBlksRpoOpt(blocks any, blkidx any, hasHnd any) any {
	rpo := xaAirOptRpoDense(blocks, blkidx, hasHnd, nil)
	return alCons(rpo, xaAirOptRpoRank(rpo, alLen(blocks)))
}

// Computes reachable RPO ordering and block-to-RPO-rank map from entry block 0 without full CFG/idom.
func xaAirOptBlksRpo(blocks any, blkidx any) any {
	hasHnd := xaAirOptHasHandlerP(blocks, 0, alLen(blocks))
	return xaAirOptBlksRpoOpt(blocks, blkidx, hasHnd)
}

// Returns the reachable RPO block list and RPO rank map for an AIR function.
func xaAirOptFnRpo(fn any) any {
	return xaAirOptBlksRpo(xaAirFnBlocks(fn), xaAirFnBlkidx(fn))
}

// Builds full CFG tables (succs, preds, in-edges), reachable RPO order, and immediate dominators.
func xaAirOptBlksCfgRpo(blocks any, blkidx any) any {
	nb := alLen(blocks)
	cfg := xaAirVBuildCfgLoop(
		blocks,
		0,
		nb,
		blkidx,
		map[any]any{},
		map[any]any{},
		map[any]any{},
		map[any]any{},
		map[any]any{},
	)
	succsM := nth(1, cfg)
	predsM := nth(2, cfg)
	s0 := alGet(succsM, 0)
	rpo := xaAirVDfsRpoLoop([]any{alCons(0, s0)}, alPut(map[any]any{}, 0, true), nil, succsM)
	rpoNum := xaAirOptBuildRpoNum(rpo, 0, map[any]any{})
	idom := xaAirVComputeIdomLoop(rpo, predsM, alPut(map[any]any{}, 0, 0), rpoNum)
	return []any{cfg, rpo, rpoNum, idom}
}

// Successor-list vector and predecessor map of blocks `b` down to 0, built like xa-air-v-build-cfg-desc (terminator then
// handler edges, unique successors in first-seen order, predecessors in ascending block order).
func xaAirOptPriLoop(blocks any, b int64, blkidx any, succAcc any, predsM any) any {
	if (b < 0) {
		return alCons(xaAirListToVec(succAcc), predsM)
	} else {
		blk := alVecRef(blocks, b)
		term := xaAirBlkTerm(blk)
		tedges := func() any { if (term == nil) { return nil }; return xaAirVTermEdgesLoop(xaAirTermArgs(term), blkidx, nil) }()
		insts := xaAirBlkInsts(blk)
		cres := xaAirVCatchEdgesInsts(insts, 0, xaAirVNinsts(insts), blkidx, nil, nil)
		alledges := func() any { if (cres == nil) { return tedges }; return xaAppendFast(tedges, alHead(cres)) }()
		succs := xaAirVEdgesToSuccs(alledges, nil)
		return xaAirOptPriLoop(
			blocks,
			alWrap((b - 1)),
			blkidx,
			alCons(succs, succAcc),
			xaAirVAddPreds(b, succs, predsM),
		)
	}
}

// `(preds-m rpo idom)` of xa-air-opt-blks-cfg-rpo (its `(nth 2 (nth 0 r))`, `(nth 1 r)` and `(nth 3 r)`), without the
// edge, incoming-edge and handler-target tables, and with a dense RPO walk up to the dense cap.
func xaAirOptBlksPri(blocks any, blkidx any) any {
	nb := alLen(blocks)
	if (nb > xaAirOptDenseCap()) {
		cr := xaAirOptBlksCfgRpo(blocks, blkidx)
		return []any{nth(2, nth(0, cr)), nth(1, cr), nth(3, cr)}
	} else {
		sp := xaAirOptPriLoop(blocks, alWrap((nb - 1)), blkidx, nil, map[any]any{})
		predsM := alTail(sp)
		rpo := xaAirOptRpoDense(blocks, blkidx, true, alHead(sp))
		idom := xaAirVComputeIdomLoop(
			rpo,
			predsM,
			alPut(map[any]any{}, 0, 0),
			xaAirOptBuildRpoNum(rpo, 0, map[any]any{}),
		)
		return []any{predsM, rpo, idom}
	}
}

// Returns full CFG, RPO, and immediate-dominator tables for an AIR function.
func xaAirOptFnCfgRpo(fn any) any {
	return xaAirOptBlksCfgRpo(xaAirFnBlocks(fn), xaAirFnBlkidx(fn))
}

// Remaps an RPO list of old block IDs through an old-to-new ID table (a map, or the dense table of
// xa-air-opt-idm-fill), dropping omitted blocks in O(B).
func xaAirOptRemapRpo(rpo any, idMap any, acc any) any {
	if (rpo == nil) {
		return reverse(acc)
	} else if i64Vecp(idMap) {
		nid := alVecRef(idMap, alHead(rpo))
		return xaAirOptRemapRpo(
			alTail(rpo),
			idMap,
			func() any { if (nid < 0) { return acc }; return alCons(nid, acc) }(),
		)
	} else {
		nid := alGet(idMap, alHead(rpo))
		return xaAirOptRemapRpo(
			alTail(rpo),
			idMap,
			func() any { if (nid == nil) { return acc }; return alCons(nid, acc) }(),
		)
	}
}

// Fills the dense old -> new block ID table of a compaction that keeps block 0 and every reachable block not in
// `absorbed` (nil for none), numbering kept blocks contiguously in index order; -1 marks a dropped block.
// local
// !unique: v: !i64-vec, -> !i64-vec
func xaAirOptIdmFill(b int64, nb int64, rpoNum any, absorbed any, next int64, v []int64) []int64 {
	if (b >= nb) {
		return v
	} else if (((b == 0) || alTruthy(xaAirOptRnHas(rpoNum, b))) &&
		((absorbed == nil) || (!(alHas(absorbed, b))))) {
		return xaAirOptIdmFill(
			alWrap((b + 1)),
			nb,
			rpoNum,
			absorbed,
			alWrap((next + 1)),
			i64VecSet(v, b, next),
		)
	} else {
		return xaAirOptIdmFill(alWrap((b + 1)), nb, rpoNum, absorbed, next, v)
	}
}

// Old -> new block ID table for a compaction (see xa-air-opt-idm-fill): dense up to the dense cap, else the map the
// renumbering loop built.
func xaAirOptIdmTable(nb int64, rpoNum any, absorbed any, idMap any) any {
	if (nb <= xaAirOptDenseCap()) {
		return xaAirOptIdmFill(0, nb, rpoNum, absorbed, 0, i64VecMake(nb, -1))
	} else {
		return idMap
	}
}

// Initial old -> new ID map of a renumbering loop: none when xa-air-opt-idm-table rebuilds a dense table afterwards.
func xaAirOptIdmInit(nb int64) any {
	if (nb <= xaAirOptDenseCap()) {
		return nil
	} else {
		return map[any]any{}
	}
}

// Retains entry block 0 and reachable blocks while renumbering contiguously and recording old-to-new IDs in one pass
// (only into a non-nil `id-map`).
func xaAirOptPruneRenumLoop(blocks any, b any, nb any, rpoNum any, nextId any, blkAcc any, blkidx any, idMap any) any {
	if (b >= nb) {
		return []any{xaAirListToVec(reverse(blkAcc)), blkidx, idMap}
	} else if ((b == 0) || alTruthy(xaAirOptRnHas(rpoNum, b))) {
		blk0 := alVecRef(blocks, b)
		ba := func() any { if pairp(blk0) { return alTail(blk0) }; return nil }()
		bb := func() any { if pairp(ba) { return alTail(ba) }; return nil }()
		bname := func() any { if pairp(bb) { return alHead(bb) }; return nil }()
		nblk := func() any {
			if (b == nextId) {
				return blk0
			} else {
				bc := func() any { if pairp(bb) { return alTail(bb) }; return nil }()
				bd := func() any { if pairp(bc) { return alTail(bc) }; return nil }()
				be := func() any { if pairp(bd) { return alTail(bd) }; return nil }()
				bf := func() any { if pairp(be) { return alTail(be) }; return nil }()
				return xaAirMkBlk(
					nextId,
					bname,
					func() any { if pairp(bc) { return alHead(bc) }; return nil }(),
					func() any { if pairp(bd) { return alHead(bd) }; return nil }(),
					func() any { if pairp(be) { return alHead(be) }; return nil }(),
					func() any { if pairp(bf) { return alHead(bf) }; return nil }(),
				)
			}
		}()
		return xaAirOptPruneRenumLoop(
			blocks,
			alWrap((b + 1)),
			nb,
			rpoNum,
			alWrap((nextId + 1)),
			alCons(nblk, blkAcc),
			alPut(blkidx, bname, nextId),
			func() any { if (idMap == nil) { return nil }; return alPut(idMap, b, nextId) }(),
		)
	} else {
		return xaAirOptPruneRenumLoop(blocks, alWrap((b + 1)), nb, rpoNum, nextId, blkAcc, blkidx, idMap)
	}
}

// Drops CFG-unreachable blocks via RPO reachability and renumbers surviving blocks in-place, preserving mapped RPO.
func xaAirOptPruneUnreachableWithRpo(blocks any, blkidx any, rrOpt any) any {
	nb := alLen(blocks)
	if (nb <= 1) {
		return []any{blocks, blkidx, nil, func() any { if (nb == 1) { return []any{0} }; return nil }()}
	} else {
		rr0 := func() any { if (rrOpt == nil) { return xaAirOptBlksRpo(blocks, blkidx) }; return rrOpt }()
		rr := func() any { if ((xaAirOptRnCount(alTail(rr0)) < nb) && alTruthy(xaAirOptRpoHasHcaseP(alHead(rr0), blocks))) { return xaAirOptBlksRpoOpt(blocks, blkidx, true) }; return rr0 }()
		rpo := alHead(rr)
		rpoNum := alTail(rr)
		if (xaAirOptRnCount(rpoNum) == nb) {
			return []any{blocks, blkidx, nil, rpo}
		} else {
			pr := xaAirOptPruneRenumLoop(blocks, 0, nb, rpoNum, 0, nil, map[any]any{}, xaAirOptIdmInit(nb))
			nrpo := xaAirOptRemapRpo(rpo, xaAirOptIdmTable(nb, rpoNum, nil, nth(2, pr)), nil)
			return []any{nth(0, pr), nth(1, pr), true, nrpo}
		}
	}
}

// Prunes unreachable blocks without a precomputed RPO, returning `(blocks blkidx changed-p)`.
func xaAirOptPruneUnreachableCore(blocks any, blkidx any) any {
	pr := xaAirOptPruneUnreachableWithRpo(blocks, blkidx, nil)
	return []any{nth(0, pr), nth(1, pr), nth(2, pr)}
}

// Prunes unreachable blocks from an AIR function and rebuilds metadata when blocks are removed.
func xaAirOptPruneUnreachable(fn any) any {
	blocks := xaAirFnBlocks(fn)
	pr := xaAirOptPruneUnreachableCore(blocks, xaAirFnBlkidx(fn))
	if (nth(2, pr) == nil) {
		return fn
	} else {
		return xaAirOptRebuildFn(fn, nth(0, pr))
	}
}

// Effect-safe DCE (shared between H and L)
// Computes an instruction's effects using the descriptor already looked up by the caller.
func xaAirOptInstEffWithInfo(inst []any, info []any) int64 {
	attrs := xaAirInstAttrs(inst)
	opEff := xaAirVOpEff(info)
	if (attrs == nil) {
		return opEff
	} else {
		return (opEff | alTail(xaAirVAttrEffMask(attrs, 0, nil)))
	}
}

// Computes base and explicit effects; unknown opcodes conservatively have every effect.
func xaAirOptInstEffMask(inst []any) int64 {
	info := xaAirOpInfo(xaAirInstOp(inst))
	if (info == nil) {
		return 511
	} else {
		return xaAirOptInstEffWithInfo(inst, info)
	}
}

// Identifies scoping/tagging ops (l.tag, catch/arena enter/exit, h.fuel) that DCE must never remove.
func xaAirOptProtectedOpP(opstr string) bool {
	return (alEqual(opstr, "l.tag") ||
		alEqual(opstr, "h.catch.enter") ||
		alEqual(opstr, "h.catch.exit") ||
		alEqual(opstr, "h.arena.enter") ||
		alEqual(opstr, "h.arena.exit") ||
		alEqual(opstr, "h.fuel"))
}

// Fast-path predicate for 0-effect, non-protected AIR-H/AIR-L ops that DCE may drop when unused and unattributed.
func xaAirOptDcePureFastP(opstr any) any {
	if (alLen(opstr) < 3) {
		return nil
	} else {
		c0 := alAt(opstr, 0)
		c2 := alAt(opstr, 2)
		if (c0 == 104) {
			return (((c2 == 99) && alEqual(opstr, "h.const")) ||
				((c2 == 105) && alEqual(opstr, "h.is")) ||
				((c2 == 110) && alEqual(opstr, "h.null?")))
		} else if (!(c0 == 108)) {
			return nil
		} else if (c2 == 97) {
			return (alEqual(opstr, "l.add") || alEqual(opstr, "l.and"))
		} else if (c2 == 101) {
			return alEqual(opstr, "l.eq")
		} else if (c2 == 102) {
			return alEqual(opstr, "l.fix.word")
		} else if (c2 == 103) {
			return (alEqual(opstr, "l.gt") || alEqual(opstr, "l.ge"))
		} else if (c2 == 108) {
			return (alEqual(opstr, "l.lt") || alEqual(opstr, "l.le"))
		} else if (c2 == 109) {
			return alEqual(opstr, "l.mul")
		} else if (c2 == 110) {
			return (alEqual(opstr, "l.ne") || alEqual(opstr, "l.neg") || alEqual(opstr, "l.not"))
		} else if (c2 == 111) {
			return alEqual(opstr, "l.or")
		} else if (c2 == 115) {
			return (alEqual(opstr, "l.sub") ||
				alEqual(opstr, "l.shl") ||
				alEqual(opstr, "l.shr") ||
				alEqual(opstr, "l.sar") ||
				alEqual(opstr, "l.select") ||
				alEqual(opstr, "l.sext"))
		} else if (c2 == 117) {
			return (alEqual(opstr, "l.ult") ||
				alEqual(opstr, "l.ule") ||
				alEqual(opstr, "l.ugt") ||
				alEqual(opstr, "l.uge"))
		} else if (c2 == 118) {
			return alEqual(opstr, "l.val.bits")
		} else if (c2 == 120) {
			return alEqual(opstr, "l.xor")
		} else if (c2 == 122) {
			return alEqual(opstr, "l.zext")
		} else {
			return nil
		}
	}
}

// Tests effects only after all destinations are known dead; retain every original DCE exclusion.
// local
func xaAirOptDceDeadEffectsP(inst any, single any) any {
	op := xaAirInstOp(inst)
	opstr := func() any { if stringp(op) { return op }; return alStr(op) }()
	return alOr(
		alAnd(
			single,
			func() any {
				return alAnd((xaAirInstAttrs(inst) == nil), func() any { return xaAirOptDcePureFastP(opstr) })
			},
		),
		func() any {
			return ((!alTruthy(xaAirOptProtectedOpP(opstr))) && ((xaAirOptInstEffMask(inst) & 510) == 0))
		},
	)
}

// Checks whether an instruction is dead and effect-safe to drop: non-protected, no non-read
// effects (mask & 510 == 0), at least one destination, and zero remaining destination uses.
func xaAirOptDceDroppableP(inst []any, usesM XaAirOptUseMap) bool {
	dsts := xaAirInstDsts(inst)
	if (dsts == nil) {
		return nil
	} else if (alTail(dsts) == nil) {
		return alAnd(
			(!(alHas(usesM, alHead(alHead(dsts))))),
			func() any {
				return xaAirOptDceDeadEffectsP(inst, true)
			},
		)
	} else {
		return alAnd(
			xaAirOptAllDstsUnusedP(dsts, usesM),
			func() any {
				return xaAirOptDceDeadEffectsP(inst, nil)
			},
		)
	}
}

// Verifies that none of an instruction's destination SSA names appear in the live use-count map.
func xaAirOptAllDstsUnusedP(dsts []any, usesM XaAirOptUseMap) bool {
	if (dsts == nil) {
		return true
	} else if alHas(usesM, xaAirVDstName(alHead(dsts))) {
		return nil
	} else {
		return xaAirOptAllDstsUnusedP(alTail(dsts), usesM)
	}
}

// Counts uses directly from a worklist, without projecting a second list of SSA names.
func xaAirOptCountUsesOps(wl []any, usesM XaAirOptUseMap) XaAirOptUseMap {
	if (wl == nil) {
		return usesM
	} else {
		op := alHead(wl)
		rem := alTail(wl)
		if (!pairp(op)) {
			return xaAirOptCountUsesOps(rem, usesM)
		} else {
			tag := alHead(op)
			if alEq(tag, alSym("var")) {
				v := alHead(alTail(op))
				c0 := alGet(usesM, v)
				return xaAirOptCountUsesOps(
					rem,
					alPut(usesM, v, func() any { if (c0 == nil) { return 1 }; return alWrap((c0 + 1)) }()),
				)
			} else if alEq(tag, alSym("blk-ref")) {
				args := nth(2, op)
				return xaAirOptCountUsesOps(
					func() any { if (rem == nil) { return args }; return xaRevPrepend(args, rem) }(),
					usesM,
				)
			} else if alEq(tag, alSym("sw-arm")) {
				bref := nth(2, op)
				if (pairp(bref) && alEq(alHead(bref), alSym("blk-ref"))) {
					args := nth(2, bref)
					return xaAirOptCountUsesOps(
						func() any { if (rem == nil) { return args }; return xaRevPrepend(args, rem) }(),
						usesM,
					)
				} else {
					return xaAirOptCountUsesOps(rem, usesM)
				}
			} else {
				return xaAirOptCountUsesOps(rem, usesM)
			}
		}
	}
}

// Increments use counts in the live use-count map for each SSA variable referenced by an op.
func xaAirOptIncVarsUses(vars XaAirOptStrList, usesM XaAirOptUseMap) XaAirOptUseMap {
	if (vars == nil) {
		return usesM
	} else {
		v := alHead(vars)
		c0 := alGet(usesM, v)
		c := func() any { if (c0 == nil) { return 1 }; return alWrap((c0 + 1)) }()
		return xaAirOptIncVarsUses(alTail(vars), alPut(usesM, v, c))
	}
}

// Decrements operand use counts when DCE drops an instruction, deleting entries that hit zero
// so newly dead upstream definitions are exposed within the same backward sweep.
func xaAirOptDecVarsUses(vars XaAirOptStrList, usesM XaAirOptUseMap) XaAirOptUseMap {
	if (vars == nil) {
		return usesM
	} else {
		v := alHead(vars)
		c := alGet(usesM, v)
		if (c == nil) {
			return xaAirOptDecVarsUses(alTail(vars), usesM)
		} else {
			return xaAirOptDecVarsUses(
				alTail(vars),
				func() any { if (c <= 1) { return alDel(usesM, v) }; return alPut(usesM, v, alWrap((c - 1))) }(),
			)
		}
	}
}

// Accumulates SSA variable use counts across all instructions in a basic block without intermediate list allocation.
func xaAirOptCountUsesInsts(insts []any, i int64, n int64, usesM XaAirOptUseMap) XaAirOptUseMap {
	if (i >= n) {
		return usesM
	} else {
		return xaAirOptCountUsesInsts(
			insts,
			alWrap((i + 1)),
			n,
			xaAirOptCountUsesOps(xaAirInstArgs(alVecRef(insts, i)), usesM),
		)
	}
}

// Computes whole-function SSA variable use counts across all instructions and terminators.
func xaAirOptCountUsesBlks(blocks []any, b int64, nb int64, usesM XaAirOptUseMap) XaAirOptUseMap {
	if (b >= nb) {
		return usesM
	} else {
		blk := alVecRef(blocks, b)
		ba := func() any { if pairp(blk) { return alTail(blk) }; return nil }()
		bb := func() any { if pairp(ba) { return alTail(ba) }; return nil }()
		bc := func() any { if pairp(bb) { return alTail(bb) }; return nil }()
		bd := func() any { if pairp(bc) { return alTail(bc) }; return nil }()
		insts := func() any { if pairp(bd) { return alHead(bd) }; return nil }()
		be := func() any { if pairp(bd) { return alTail(bd) }; return nil }()
		term := func() any { if pairp(be) { return alHead(be) }; return nil }()
		u1 := xaAirOptCountUsesInsts(insts, 0, alLen(insts), usesM)
		u2 := func() any { if (term == nil) { return u1 }; return xaAirOptCountUsesOps(xaAirTermArgs(term), u1) }()
		return xaAirOptCountUsesBlks(blocks, alWrap((b + 1)), nb, u2)
	}
}

// Decrements SSA variable use counts directly from an operand worklist (descending into blk-ref and sw-arm args)
// without allocating an intermediate var list, deleting entries that hit zero to expose upstream dead ops immediately.
func xaAirOptDecUsesOps(wl []any, usesM XaAirOptUseMap) XaAirOptUseMap {
	if (wl == nil) {
		return usesM
	} else {
		op := alHead(wl)
		rem := alTail(wl)
		if (!pairp(op)) {
			return xaAirOptDecUsesOps(rem, usesM)
		} else {
			tag := alHead(op)
			if alEq(tag, alSym("var")) {
				v := alHead(alTail(op))
				c := alGet(usesM, v)
				if (c == nil) {
					return xaAirOptDecUsesOps(rem, usesM)
				} else {
					return xaAirOptDecUsesOps(
						rem,
						func() any { if (c <= 1) { return alDel(usesM, v) }; return alPut(usesM, v, alWrap((c - 1))) }(),
					)
				}
			} else if alEq(tag, alSym("blk-ref")) {
				args := nth(2, op)
				return xaAirOptDecUsesOps(
					func() any { if (rem == nil) { return args }; return xaRevPrepend(args, rem) }(),
					usesM,
				)
			} else if alEq(tag, alSym("sw-arm")) {
				bref := nth(2, op)
				if (pairp(bref) && alEq(alHead(bref), alSym("blk-ref"))) {
					args := nth(2, bref)
					return xaAirOptDecUsesOps(
						func() any { if (rem == nil) { return args }; return xaRevPrepend(args, rem) }(),
						usesM,
					)
				} else {
					return xaAirOptDecUsesOps(rem, usesM)
				}
			} else {
				return xaAirOptDecUsesOps(rem, usesM)
			}
		}
	}
}

// Sweeps a block's instructions backwards, deleting dead effect-safe ops and updating use counts.
// Skips the untouched suffix until the first deletion, then builds only the shortened vector.
func xaAirOptDceFilterRev(insts []any, i int64, usesM XaAirOptUseMap, acc []any, changed bool) []any {
	if (i < 0) {
		return []any{
			func() any { if alTruthy(changed) { return xaAirListToVec(acc) }; return insts }(),
			usesM,
			changed,
		}
	} else {
		ins := alVecRef(insts, i)
		if alTruthy(xaAirOptDceDroppableP(ins, usesM)) {
			return xaAirOptDceFilterRev(
				insts,
				alWrap((i - 1)),
				xaAirOptDecUsesOps(xaAirInstArgs(ins), usesM),
				func() any { if alTruthy(changed) { return acc }; return xaAirOptDceCopySuffix(insts, alWrap((i + 1)), alWrap((alLen(insts) - 1)), nil) }(),
				true,
			)
		} else {
			return xaAirOptDceFilterRev(
				insts,
				alWrap((i - 1)),
				usesM,
				func() any { if alTruthy(changed) { return alCons(ins, acc) }; return nil }(),
				changed,
			)
		}
	}
}

// Copies the already-checked suffix only when a DCE deletion requires a new vector.
func xaAirOptDceCopySuffix(insts []any, start int64, i int64, acc []any) []any {
	if (i < start) {
		return acc
	} else {
		return xaAirOptDceCopySuffix(insts, start, alWrap((i - 1)), alCons(alVecRef(insts, i), acc))
	}
}

// Runs one reverse-RPO backward DCE sweep over blocks so cascading dead chains collapse in one pass.
func xaAirOptDceRevRpoBlks(revRpo XaAirOptIntList, blocks []any, usesM XaAirOptUseMap, blksM map[any]any, changed bool) []any {
	if (revRpo == nil) {
		return []any{blksM, usesM, changed}
	} else {
		b := alHead(revRpo)
		blk := alVecRef(blocks, b)
		insts := xaAirBlkInsts(blk)
		n := alLen(insts)
		if (n == 0) {
			return xaAirOptDceRevRpoBlks(alTail(revRpo), blocks, usesM, blksM, changed)
		} else {
			fr := xaAirOptDceFilterRev(insts, alWrap((n - 1)), usesM, nil, nil)
			ninsts := nth(0, fr)
			uses1 := nth(1, fr)
			bchg := nth(2, fr)
			nblksM := func() any {
				if (bchg == nil) {
					return blksM
				} else {
					return alPut(blksM, b, xaAirMkBlk(
						xaAirBlkId(blk),
						xaAirBlkName(blk),
						xaAirBlkParams(blk),
						ninsts,
						xaAirBlkTerm(blk),
						xaAirBlkAttrs(blk),
					))
				}
			}()
			return xaAirOptDceRevRpoBlks(
				alTail(revRpo),
				blocks,
				uses1,
				nblksM,
				alOr(changed, func() any { return bchg }),
			)
		}
	}
}

// Runs one backward DCE sweep in reverse block-index order, rebuilding the block vector directly.
func xaAirOptDceRevIdxBlks(blocks []any, b int64, usesM XaAirOptUseMap, acc []any, changed bool) AlPair {
	if (b < 0) {
		return alCons(xaAirListToVec(acc), changed)
	} else {
		blk := alVecRef(blocks, b)
		insts := xaAirBlkInsts(blk)
		n := alLen(insts)
		if (n == 0) {
			return xaAirOptDceRevIdxBlks(blocks, alWrap((b - 1)), usesM, alCons(blk, acc), changed)
		} else {
			fr := xaAirOptDceFilterRev(insts, alWrap((n - 1)), usesM, nil, nil)
			ninsts := nth(0, fr)
			uses1 := nth(1, fr)
			bchg := nth(2, fr)
			nblk := func() any {
				if (bchg == nil) {
					return blk
				} else {
					return xaAirMkBlk(
						xaAirBlkId(blk),
						xaAirBlkName(blk),
						xaAirBlkParams(blk),
						ninsts,
						xaAirBlkTerm(blk),
						xaAirBlkAttrs(blk),
					)
				}
			}()
			return xaAirOptDceRevIdxBlks(
				blocks,
				alWrap((b - 1)),
				uses1,
				alCons(nblk, acc),
				alOr(changed, func() any { return bchg }),
			)
		}
	}
}

// Iterates reverse-index DCE up to a fixed pass limit until reaching a fixed point.
func xaAirOptDceLoopSt(blocks []any, remIters int64, anyChanged bool) AlPair {
	if (remIters <= 0) {
		return alCons(blocks, anyChanged)
	} else {
		nb := alLen(blocks)
		usesM := xaAirOptCountUsesBlks(blocks, 0, nb, map[any]any{})
		pr := xaAirOptDceRevIdxBlks(blocks, alWrap((nb - 1)), usesM, nil, nil)
		if (alTail(pr) == nil) {
			return alCons(blocks, anyChanged)
		} else {
			return xaAirOptDceLoopSt(alHead(pr), alWrap((remIters - 1)), true)
		}
	}
}

// Runs bounded reverse-index DCE and returns only the resulting block vector.
func xaAirOptDceLoop(blocks []any, remIters int64) []any {
	return alHead(xaAirOptDceLoopSt(blocks, remIters, nil))
}

// Fact matching & disjointness helpers for H
// Converts an AIR-H check kind name into its canonical fact form ("fix" or ("kind" k)).
func xaAirOptHKindToFact(k any) any {
	if alEqual(k, "fix") {
		return "fix"
	} else if (!(xaAirKindInfo(k) == nil)) {
		return []any{"kind", k}
	} else {
		return nil
	}
}

// Extracts the low-3-bit runtime value tag (0..7) implied by a single fact, or -1 if unknown.
func xaAirOptHFactTag(f any) any {
	if alEqual(f, "fix") {
		return 0
	} else if (pairp(f) && alEqual(alHead(f), "tag")) {
		return nth(1, f)
	} else if (pairp(f) && alEqual(alHead(f), "kind")) {
		ki := xaAirKindInfo(nth(1, f))
		if (ki == nil) {
			return -1
		} else {
			return nth(1, ki)
		}
	} else {
		return -1
	}
}

// Returns the first concrete runtime value tag implied by a fact list, or -1 if none.
func xaAirOptHFactsKnownTag(flist any) any {
	if (flist == nil) {
		return -1
	} else {
		tg := xaAirOptHFactTag(alHead(flist))
		if (tg >= 0) {
			return tg
		} else {
			return xaAirOptHFactsKnownTag(alTail(flist))
		}
	}
}

// Extracts the first explicit ("kind" k) entry from a fact list, or nil if absent.
func xaAirOptHFactsKnownKind(flist any) any {
	if (flist == nil) {
		return nil
	} else {
		f := alHead(flist)
		if (pairp(f) && alEqual(alHead(f), "kind")) {
			return nth(1, f)
		} else {
			return xaAirOptHFactsKnownKind(alTail(flist))
		}
	}
}

// Normalizes shorthand AIR-H kind aliases (str/sym/clo/struct) to canonical kind names.
func xaAirOptHKindNorm(k any) any {
	if alEqual(k, "str") {
		return "string"
	} else if alEqual(k, "sym") {
		return "symbol"
	} else if alEqual(k, "clo") {
		return "closure"
	} else if alEqual(k, "struct") {
		return "vec"
	} else {
		return k
	}
}

// Checks whether a kind belongs to the vec family (vec, raw-f64-struct, or raw-i64-struct).
func xaAirOptHVecSubkindP(k any) any {
	kn := xaAirOptHKindNorm(k)
	return (alEqual(kn, "vec") || alEqual(kn, "raw-f64-struct") || alEqual(kn, "raw-i64-struct"))
}

// Maps a normalized AIR-H kind name to its runtime 3-bit value tag, or -1 if union/unknown.
func xaAirOptHKindTag(k any) any {
	kn := xaAirOptHKindNorm(k)
	if alEqual(kn, "fix") {
		return 0
	} else if alEqual(kn, "nil") {
		return 7
	} else {
		ki := xaAirKindInfo(kn)
		if (ki == nil) {
			return -1
		} else {
			return nth(1, ki)
		}
	}
}

// Verifies that a kind name is recognized (concrete tag or number/list union) before claiming disjointness.
func xaAirOptHKnownKindP(k any) any {
	kn := xaAirOptHKindNorm(k)
	return (alEqual(kn, "number") || alEqual(kn, "list") || (xaAirOptHKindTag(kn) >= 0))
}

// Tests whether a proven kind satisfies a target kind check, respecting vec/list/number subkinds.
func xaAirOptHKindSatisfyP(kk any, kind any) any {
	k1 := xaAirOptHKindNorm(kk)
	k2 := xaAirOptHKindNorm(kind)
	if alEqual(k1, k2) {
		return true
	} else if alEqual(k2, "vec") {
		return xaAirOptHVecSubkindP(k1)
	} else if alEqual(k2, "list") {
		return (alEqual(k1, "pair") || alEqual(k1, "nil"))
	} else if alEqual(k2, "number") {
		return (alEqual(k1, "fix") || alEqual(k1, "bigint") || alEqual(k1, "f64"))
	} else {
		return nil
	}
}

// Tests whether a single proven fact ("fix", tag, or kind) entails a target kind check.
func xaAirOptHFactSatisfyP(f any, kind any) any {
	k2 := xaAirOptHKindNorm(kind)
	if alEqual(f, "fix") {
		return (alEqual(k2, "fix") || alEqual(k2, "number"))
	} else if (pairp(f) && alEqual(alHead(f), "tag")) {
		tg := nth(1, f)
		if (tg == 0) {
			return (alEqual(k2, "fix") || alEqual(k2, "number"))
		} else if (tg == 1) {
			return (alEqual(k2, "pair") || alEqual(k2, "list"))
		} else if (tg == 2) {
			return alEqual(k2, "string")
		} else if (tg == 3) {
			return alEqual(k2, "symbol")
		} else if (tg == 4) {
			return alEqual(k2, "closure")
		} else if (tg == 6) {
			return (alEqual(k2, "bigint") || alEqual(k2, "number"))
		} else if (tg == 7) {
			return (alEqual(k2, "list") || alEqual(k2, "nil"))
		} else {
			return nil
		}
	} else if (pairp(f) && alEqual(alHead(f), "kind")) {
		return xaAirOptHKindSatisfyP(nth(1, f), k2)
	} else {
		return nil
	}
}

// Checks if any fact on a value proves a target kind, enabling h.check elision and h.is true-folding.
func xaAirOptHFactsSatisfyP(flist any, kind any) any {
	if (flist == nil) {
		return nil
	} else if alTruthy(xaAirOptHFactSatisfyP(alHead(flist), kind)) {
		return true
	} else {
		return xaAirOptHFactsSatisfyP(alTail(flist), kind)
	}
}

// Tests whether two recognized AIR-H kinds are provably disjoint (handling union kinds and tag-5 subkinds)
// so h.is can safely fold to false.
func xaAirOptHKindDisjointP(kk any, kind any) any {
	k1 := xaAirOptHKindNorm(kk)
	k2 := xaAirOptHKindNorm(kind)
	if ((!alTruthy(xaAirOptHKnownKindP(k1))) || (!alTruthy(xaAirOptHKnownKindP(k2)))) {
		return nil
	} else if alEqual(k1, k2) {
		return nil
	} else if alEqual(k2, "vec") {
		return (!alTruthy(xaAirOptHVecSubkindP(k1)))
	} else if alEqual(k1, "vec") {
		return (!alTruthy(xaAirOptHVecSubkindP(k2)))
	} else if alEqual(k2, "number") {
		return (!(alEqual(k1, "fix") || alEqual(k1, "bigint") || alEqual(k1, "f64")))
	} else if alEqual(k1, "number") {
		return (!(alEqual(k2, "fix") || alEqual(k2, "bigint") || alEqual(k2, "f64")))
	} else if alEqual(k2, "list") {
		return (!(alEqual(k1, "pair") || alEqual(k1, "nil")))
	} else if alEqual(k1, "list") {
		return (!(alEqual(k2, "pair") || alEqual(k2, "nil")))
	} else {
		tg1 := xaAirOptHKindTag(k1)
		tg2 := xaAirOptHKindTag(k2)
		if ((tg1 < 0) || (tg2 < 0)) {
			return nil
		} else if (!(tg1 == tg2)) {
			return true
		} else if (tg1 == 5) {
			return (!(alEqual(k1, k2)))
		} else {
			return nil
		}
	}
}

// Tests whether a single fact rules out a queried kind while keeping generic tag-5 heap objects conservative.
func xaAirOptHFactDisjointP(f any, kind any) any {
	k2 := xaAirOptHKindNorm(kind)
	if alEqual(f, "fix") {
		return xaAirOptHKindDisjointP("fix", k2)
	} else if (pairp(f) && alEqual(alHead(f), "kind")) {
		return xaAirOptHKindDisjointP(nth(1, f), k2)
	} else if (pairp(f) && alEqual(alHead(f), "tag")) {
		tg := nth(1, f)
		if (tg == 0) {
			return xaAirOptHKindDisjointP("fix", k2)
		} else if (tg == 1) {
			return xaAirOptHKindDisjointP("pair", k2)
		} else if (tg == 2) {
			return xaAirOptHKindDisjointP("string", k2)
		} else if (tg == 3) {
			return xaAirOptHKindDisjointP("symbol", k2)
		} else if (tg == 4) {
			return xaAirOptHKindDisjointP("closure", k2)
		} else if (tg == 6) {
			return xaAirOptHKindDisjointP("bigint", k2)
		} else if (tg == 7) {
			return xaAirOptHKindDisjointP("nil", k2)
		} else if (tg == 5) {
			if alEqual(k2, "list") {
				return true
			} else if alEqual(k2, "number") {
				return nil
			} else {
				ktg := xaAirOptHKindTag(k2)
				return ((ktg >= 0) && (!(ktg == 5)))
			}
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Checks if any fact on a value is provably disjoint from a queried kind to fold h.is to false.
func xaAirOptHFactsDisjointP(flist any, kind any) any {
	if (flist == nil) {
		return nil
	} else if alTruthy(xaAirOptHFactDisjointP(alHead(flist), kind)) {
		return true
	} else {
		return xaAirOptHFactsDisjointP(alTail(flist), kind)
	}
}

// Checks whether a fact list proves tag 7 (nil), allowing h.null? to fold to true.
func xaAirOptHFactsIsNilP(flist any) any {
	return (xaAirOptHFactsKnownTag(flist) == 7)
}

// Checks whether a fact list proves a concrete non-7 tag or internal non-nil fact, allowing h.null? to fold to false.
func xaAirOptHFactsNonNilP(flist any) any {
	return alOr(
		xaAirOptListHasEqP(flist, "non-nil"),
		func() any {
			return func() any {
				tg := xaAirOptHFactsKnownTag(flist)
				return ((tg >= 0) && (!(tg == 7)))
			}()
		},
	)
}

// Retrieves known facts for an AIR-H operand from the fact-map or directly from immediate tags.
func xaAirOptHOpFacts(opnd any, fm any) any {
	if (!pairp(opnd)) {
		return nil
	} else {
		tag := alHead(opnd)
		if alEq(tag, alSym("var")) {
			return xaAirOptFmapGet(fm, nth(1, opnd))
		} else if alEq(tag, alSym("imm-nil")) {
			return []any{[]any{"tag", 7}}
		} else if (alEq(tag, alSym("imm-t")) || alEq(tag, alSym("imm-sym"))) {
			return []any{[]any{"kind", "symbol"}}
		} else {
			return nil
		}
	}
}

// Seeds a block's entry fact-map with facts already annotated on its SSA block parameters.
func xaAirOptHSeedParams(params any, fm any) any {
	if (params == nil) {
		return fm
	} else {
		p := alHead(params)
		nm := xaAirVParamName(p)
		pf := xaAirVParamFacts(p)
		return xaAirOptHSeedParams(alTail(params), xaAirOptFmapAddList(fm, nm, pf))
	}
}

// Filter unreachable predecessors only when the rank map is supplied. The CFG already deduplicates edges.
// local
func xaAirOptHFilterRpreds(preds any, rpoNum any, acc any) any {
	if (preds == nil) {
		return reverse(acc)
	} else {
		p := alHead(preds)
		return xaAirOptHFilterRpreds(
			alTail(preds),
			rpoNum,
			func() any { if alTruthy(xaAirOptRnHas(rpoNum, p)) { return alCons(p, acc) }; return acc }(),
		)
	}
}

// The common fully reachable CFG can share its predecessor list directly.
// local
func xaAirOptHRpreds(preds any, rpoNum any) any {
	if ((rpoNum == nil) || (preds == nil)) {
		return preds
	} else if (alTail(preds) == nil) {
		if alTruthy(xaAirOptRnHas(rpoNum, alHead(preds))) {
			return preds
		} else {
			return nil
		}
	} else {
		return xaAirOptHFilterRpreds(preds, rpoNum, nil)
	}
}

// Checks whether every reachable predecessor has finished single-pass RPO fact propagation.
func xaAirOptHAllDoneP(preds any, doneM any) any {
	if (preds == nil) {
		return true
	} else if (!(alHas(doneM, alHead(preds)))) {
		return nil
	} else {
		return xaAirOptHAllDoneP(alTail(preds), doneM)
	}
}

// Read a saved block exit or pre-catch field. An unprocessed predecessor has no snapshot.
// local
func xaAirOptHExitField(exits any, block any, field any) any {
	snapshot := alGet(exits, block)
	if (snapshot == nil) {
		return nil
	} else {
		return alVecRef(snapshot, field)
	}
}

// Intersects exit fact-maps across all reachable predecessors of a CFG merge block.
func xaAirOptHInterPredsFm(preds any, exitM any, acc any) any {
	if (preds == nil) {
		return acc
	} else {
		pf := xaAirOptHExitField(exitM, alHead(preds), 0)
		return xaAirOptHInterPredsFm(alTail(preds), exitM, xaAirOptFmapInter(acc, pf))
	}
}

// Intersects exit checked-value maps across all reachable predecessors so reused checks dominate the join.
func xaAirOptHInterPredsChk(preds any, exits any, acc any) any {
	if (preds == nil) {
		return acc
	} else {
		pc := xaAirOptHExitField(exits, alHead(preds), 1)
		return xaAirOptHInterPredsChk(alTail(preds), exits, xaAirOptFmapInter(acc, pc))
	}
}

// Projects incoming branch-argument facts from one predecessor onto the target block's parameter names.
func xaAirOptHEdgeParamFacts(argOps any, bparams any, predFm any, accM any) any {
	if ((argOps == nil) || (bparams == nil)) {
		return accM
	} else {
		bp := alHead(bparams)
		bnm := xaAirVParamName(bp)
		af := xaAirOptHOpFacts(alHead(argOps), predFm)
		return xaAirOptHEdgeParamFacts(
			alTail(argOps),
			alTail(bparams),
			predFm,
			func() any { if (af == nil) { return accM }; return alPut(accM, bnm, af) }(),
		)
	}
}

// Intersects incoming edge-argument fact maps across multiple predecessors for each block parameter.
func xaAirOptHInterParamMaps(bparams any, m1 any, m2 any, acc any) any {
	if (bparams == nil) {
		return acc
	} else {
		bnm := xaAirVParamName(alHead(bparams))
		fl1 := alGet(m1, bnm)
		fl2 := alGet(m2, bnm)
		if ((fl1 == nil) || (fl2 == nil)) {
			return xaAirOptHInterParamMaps(alTail(bparams), m1, m2, acc)
		} else {
			common := xaAirOptFactsInterLoop(fl1, fl2, nil)
			return xaAirOptHInterParamMaps(
				alTail(bparams),
				m1,
				m2,
				func() any { if (common == nil) { return acc }; return alPut(acc, bnm, common) }(),
			)
		}
	}
}

// Collects and intersects incoming branch-argument facts across all non-handler incoming edges.
func xaAirOptHCollectInParamFacts(inEdges any, bparams any, exitM any, cur any, hasAny any) any {
	if (inEdges == nil) {
		if alTruthy(hasAny) {
			return cur
		} else {
			return map[any]any{}
		}
	} else {
		ed := alHead(inEdges)
		pred := alHead(ed)
		argOps := nth(1, ed)
		handlerP := nth(2, ed)
		pfm := xaAirOptHExitField(exitM, pred, 0)
		if (alTruthy(handlerP) || (argOps == nil)) {
			return map[any]any{}
		} else if (pfm == nil) {
			return xaAirOptHCollectInParamFacts(alTail(inEdges), bparams, exitM, cur, hasAny)
		} else {
			pm := xaAirOptHEdgeParamFacts(argOps, bparams, pfm, map[any]any{})
			if (hasAny == nil) {
				return xaAirOptHCollectInParamFacts(alTail(inEdges), bparams, exitM, pm, true)
			} else {
				return xaAirOptHCollectInParamFacts(
					alTail(inEdges),
					bparams,
					exitM,
					xaAirOptHInterParamMaps(bparams, cur, pm, map[any]any{}),
					true,
				)
			}
		}
	}
}

// Installs intersected incoming edge-argument facts for a block's parameters into its entry fact-map.
func xaAirOptHApplyEdgePfacts(bparams any, pm any, fm any) any {
	if (bparams == nil) {
		return fm
	} else {
		bnm := xaAirVParamName(alHead(bparams))
		fl := alGet(pm, bnm)
		return xaAirOptHApplyEdgePfacts(
			alTail(bparams),
			pm,
			func() any { if (fl == nil) { return fm }; return xaAirOptFmapAddList(fm, bnm, fl) }(),
		)
	}
}

// Propagates (kind pair) up the h.car/h.cdr provenance chain once a child value is proven non-nil.
func xaAirOptHAddCarcdrParents(v any, carcdrM any, fm any, steps any) any {
	if ((steps >= 16) || (alLen(carcdrM) == 0)) {
		return fm
	} else {
		p := alGet(carcdrM, v)
		if (p == nil) {
			return fm
		} else {
			return xaAirOptHAddCarcdrParents(
				p,
				carcdrM,
				xaAirOptFmapAdd(fm, p, []any{"kind", "pair"}),
				alWrap((steps + 1)),
			)
		}
	}
}

// Refines a single-predecessor block's entry fact-map along the true edge of an h.is or h.null? branch,
// records internal `non-nil` along the false edge of an h.null? branch, propagates (kind pair) up any h.car/h.cdr
// provenance chain when a value is proven non-nil, and on the true edge of `h.eq a b` shares each operand's type
// facts with the other.
func xaAirOptHBranchEdgeFact(predBlk any, curBname any, condM any, carcdrM any, fm any) any {
	term := xaAirBlkTerm(predBlk)
	if ((!(term == nil)) && alEqual(alStr(xaAirTermOp(term)), "br")) {
		targs := xaAirTermArgs(term)
		cOp := nth(0, targs)
		tRef := nth(1, targs)
		fRef := nth(2, targs)
		tName := xaAirVOpArg1(tRef)
		fName := xaAirVOpArg1(fRef)
		if (alEq(xaAirVOpTag(cOp), alSym("var")) && (!(alEqual(tName, fName)))) {
			ci := alGet(condM, xaAirVOpArg1(cOp))
			if (ci == nil) {
				return fm
			} else if alEqual(curBname, tName) {
				if alEq(alHead(ci), alSym("is")) {
					kf := xaAirOptHKindToFact(nth(1, ci))
					vn := nth(2, ci)
					if (kf == nil) {
						return fm
					} else {
						fm1 := xaAirOptFmapAdd(fm, vn, kf)
						if alTruthy(xaAirOptHFactsNonNilP([]any{kf})) {
							return xaAirOptHAddCarcdrParents(vn, carcdrM, fm1, 0)
						} else {
							return fm1
						}
					}
				} else if alEq(alHead(ci), alSym("null")) {
					return xaAirOptFmapAdd(fm, nth(1, ci), []any{"tag", 7})
				} else if alEq(alHead(ci), alSym("eq")) {
					return xaAirOptHEqEdgeFacts(fm, carcdrM, nth(1, ci), nth(2, ci))
				} else {
					return fm
				}
			} else if (alEqual(curBname, fName) && alEq(alHead(ci), alSym("null"))) {
				vn := nth(1, ci)
				fm1 := xaAirOptFmapAdd(fm, vn, "non-nil")
				return xaAirOptHAddCarcdrParents(vn, carcdrM, fm1, 0)
			} else {
				return fm
			}
		} else {
			return fm
		}
	} else {
		return fm
	}
}

// Keeps only representation facts (fix, kind, tag, non-nil) that hold for every word identical to a value.
func xaAirOptHTypeFacts(flist any, acc any) any {
	if (flist == nil) {
		return acc
	} else {
		f := alHead(flist)
		return xaAirOptHTypeFacts(
			alTail(flist),
			func() any {
				if (alEqual(f, "fix") ||
					alEqual(f, "non-nil") ||
					(pairp(f) && (alEqual(alHead(f), "kind") || alEqual(alHead(f), "tag")))) {
					return alCons(f, acc)
				} else {
					return acc
				}
			}(),
		)
	}
}

// True edge of `h.eq a b`: both operands are the same word, so each var operand inherits the other's representation
// facts, and a non-nil operand proves pair sources along both operands' h.car/h.cdr provenance chains.
func xaAirOptHEqEdgeFacts(fm any, carcdrM any, aOp any, bOp any) any {
	af := xaAirOptHTypeFacts(xaAirOptHOpFacts(aOp, fm), nil)
	bf := xaAirOptHTypeFacts(xaAirOptHOpFacts(bOp, fm), nil)
	an := func() any { if alEq(xaAirVOpTag(aOp), alSym("var")) { return xaAirVOpArg1(aOp) }; return nil }()
	bn := func() any { if alEq(xaAirVOpTag(bOp), alSym("var")) { return xaAirVOpArg1(bOp) }; return nil }()
	fm1 := func() any { if (an == nil) { return fm }; return xaAirOptFmapAddList(fm, an, bf) }()
	fm2 := func() any { if (bn == nil) { return fm1 }; return xaAirOptFmapAddList(fm1, bn, af) }()
	if (alTruthy(xaAirOptHFactsNonNilP(af)) || alTruthy(xaAirOptHFactsNonNilP(bf))) {
		fm3 := func() any { if (an == nil) { return fm2 }; return xaAirOptHAddCarcdrParents(an, carcdrM, fm2, 0) }()
		if (bn == nil) {
			return fm3
		} else {
			return xaAirOptHAddCarcdrParents(bn, carcdrM, fm3, 0)
		}
	} else {
		return fm2
	}
}

// Records the branch-condition descriptor of an `h.eq` result (keyed by its own SSA name, like the h.is and h.null?
// descriptors) so its true edge can share facts between the operands.
func xaAirOptHNoteCondSrc(condM any, opstr any, d0 any, args any) any {
	if (stringp(d0) &&
		(alLen(opstr) == 4) &&
		alEqual(opstr, "h.eq") &&
		pairp(args) &&
		pairp(alTail(args)) &&
		(alEq(xaAirVOpTag(nth(0, args)), alSym("var")) || alEq(xaAirVOpTag(nth(1, args)), alSym("var")))) {
		return alPut(condM, d0, []any{alSym("eq"), nth(0, args), nth(1, args)})
	} else {
		return condM
	}
}

// Maps known call.rt runtime primitive names to their statically guaranteed return kind/fixnum fact.
func xaAirOptHRtProvenFact(rtn any) any {
	if (alEqual(rtn, "rt_b_f64") ||
		alEqual(rtn, "rt_b_f64_add") ||
		alEqual(rtn, "rt_b_f64_sub") ||
		alEqual(rtn, "rt_b_f64_mul") ||
		alEqual(rtn, "rt_b_f64_div") ||
		alEqual(rtn, "rt_b_f64_sqrt") ||
		alEqual(rtn, "rt_f64_box") ||
		alEqual(rtn, "rt_b_f64_vec_ref") ||
		alEqual(rtn, "rt_b_f64_vec_sum") ||
		alEqual(rtn, "rt_b_f64_vec_dot")) {
		return []any{"kind", "f64"}
	} else if (alEqual(rtn, "rt_b_f64_to_str") ||
		alEqual(rtn, "rt_b_number_to_string") ||
		alEqual(rtn, "rt_b_substring") ||
		alEqual(rtn, "rt_b_str") ||
		alEqual(rtn, "rt_b_string_downcase") ||
		alEqual(rtn, "rt_b_string_append") ||
		alEqual(rtn, "rt_str_append2") ||
		alEqual(rtn, "rt_b_symbol_to_string") ||
		alEqual(rtn, "rt_b_string_ref") ||
		alEqual(rtn, "rt_b_string_join") ||
		alEqual(rtn, "rt_b_slice_to_string") ||
		alEqual(rtn, "rt_b_format_sexp") ||
		alEqual(rtn, "rt_b_sha256") ||
		alEqual(rtn, "rt_str_range_to_str") ||
		alEqual(rtn, "rt_b_mmap_file") ||
		alEqual(rtn, "rt_b_read_file") ||
		alEqual(rtn, "rt_b_bytes_concat")) {
		return []any{"kind", "string"}
	} else if (alEqual(rtn, "rt_b_string_length") ||
		alEqual(rtn, "rt_b_vec_len") ||
		alEqual(rtn, "rt_b_char_code") ||
		alEqual(rtn, "rt_b_char_code_at") ||
		alEqual(rtn, "rt_b_map_len") ||
		alEqual(rtn, "rt_b_f64_vec_len") ||
		alEqual(rtn, "rt_b_len") ||
		alEqual(rtn, "rt_b_length") ||
		alEqual(rtn, "rt_b_string_find") ||
		alEqual(rtn, "rt_b_bytes_skip_ws") ||
		alEqual(rtn, "rt_b_bytes_scan_atom") ||
		alEqual(rtn, "rt_b_bytes_find_byte") ||
		alEqual(rtn, "rt_b_bytes_u32_at")) {
		return "fix"
	} else if (alEqual(rtn, "rt_b_make_map") ||
		alEqual(rtn, "rt_b_map_put") ||
		alEqual(rtn, "rt_fbip_map_put") ||
		alEqual(rtn, "rt_b_map_from_pairs") ||
		alEqual(rtn, "rt_b_map_merge") ||
		alEqual(rtn, "rt_b_map_del")) {
		return []any{"kind", "map"}
	} else if (alEqual(rtn, "rt_b_sym") ||
		alEqual(rtn, "rt_b_string_to_symbol") ||
		alEqual(rtn, "rt_str_range_to_sym") ||
		alEqual(rtn, "rt_intern_buf_ptr") ||
		alEqual(rtn, "rt_intern_buf")) {
		return []any{"kind", "symbol"}
	} else if (alEqual(rtn, "rt_b_f64_vec_from_list") ||
		alEqual(rtn, "rt_b_f64_vec_set") ||
		alEqual(rtn, "rt_fbip_f64_vec_set") ||
		alEqual(rtn, "rt_b_f64_vec_add") ||
		alEqual(rtn, "rt_b_f64_vec_mul") ||
		alEqual(rtn, "rt_b_f64_vec_scale") ||
		alEqual(rtn, "rt_b_f64_vec_axpy") ||
		alEqual(rtn, "rt_fbip_f64_vec_axpy")) {
		return []any{"kind", "f64-vec"}
	} else {
		return nil
	}
}

// Derives the proven output kind/fixnum/tag fact of an AIR-H defining instruction via prefix-char dispatch.
func xaAirOptHDefProvenFact(opstr any, args any) any {
	if (alLen(opstr) < 3) {
		return nil
	} else {
		c0 := alAt(opstr, 0)
		c2 := alAt(opstr, 2)
		if (c0 == 99) {
			if (alEqual(opstr, "call.rt") && pairp(args) && alEq(xaAirVOpTag(nth(0, args)), alSym("imm-sym"))) {
				return xaAirOptHRtProvenFact(alStr(xaAirVOpArg1(nth(0, args))))
			} else {
				return nil
			}
		} else if (!(c0 == 104)) {
			return nil
		} else if (c2 == 99) {
			if alEqual(opstr, "h.const") {
				a0 := nth(0, args)
				if (alEq(xaAirVOpTag(a0), alSym("imm-i")) && alTruthy(xaAirLFixnumFits(xaAirVOpArg1(a0)))) {
					return "fix"
				} else if alEq(xaAirVOpTag(a0), alSym("imm-nil")) {
					return []any{"tag", 7}
				} else if (alEq(xaAirVOpTag(a0), alSym("imm-t")) || alEq(xaAirVOpTag(a0), alSym("imm-sym"))) {
					return []any{"kind", "symbol"}
				} else {
					return nil
				}
			} else if alEqual(opstr, "h.cons") {
				return []any{"kind", "pair"}
			} else if alEqual(opstr, "h.clo.new") {
				return []any{"kind", "closure"}
			} else if alEqual(opstr, "h.check") {
				return xaAirOptHKindToFact(xaAirVOpArg1(nth(0, args)))
			} else {
				return nil
			}
		} else if (c2 == 102) {
			if alEqual(opstr, "h.f64.box") {
				return []any{"kind", "f64"}
			} else if (alEqual(opstr, "h.fx.add") ||
				alEqual(opstr, "h.fx.sub") ||
				alEqual(opstr, "h.fx.mul") ||
				alEqual(opstr, "h.fx.div") ||
				alEqual(opstr, "h.fx.mod") ||
				alEqual(opstr, "h.fx.and") ||
				alEqual(opstr, "h.fx.or") ||
				alEqual(opstr, "h.fx.xor") ||
				alEqual(opstr, "h.fx.shl") ||
				alEqual(opstr, "h.fx.shr")) {
				return "fix"
			} else {
				return nil
			}
		} else if (c2 == 109) {
			if (alEqual(opstr, "h.map.put") || alEqual(opstr, "h.map.put.reuse")) {
				return []any{"kind", "map"}
			} else {
				return nil
			}
		} else if (c2 == 114) {
			if alEqual(opstr, "h.refine") {
				return xaAirVOpArg1(nth(1, args))
			} else {
				return nil
			}
		} else if (c2 == 115) {
			if alEqual(opstr, "h.str.cat") {
				return []any{"kind", "string"}
			} else if (alEqual(opstr, "h.str.len") || alEqual(opstr, "h.str.byte")) {
				return "fix"
			} else {
				return nil
			}
		} else if (c2 == 118) {
			if alEqual(opstr, "h.vec.len") {
				return "fix"
			} else if (alEqual(opstr, "h.vec.new") ||
				alEqual(opstr, "h.vec.set") ||
				alEqual(opstr, "h.vec.set.reuse")) {
				return []any{"kind", "vec"}
			} else {
				return nil
			}
		} else {
			return nil
		}
	}
}

// Builds the composite "var::kind" key used to remember dominating h.check outputs for copy reuse.
func xaAirOptHChkKey(vn any, kind any) any {
	return xaCat3(vn, "::", kind)
}

// Materializes a folded AIR-H b1 constant as (h.eq nil nil) for true or (h.eq nil t) for false.
func xaAirOptHB1FoldInst(dsts any, src any, attrs any, truthP any) any {
	rhs := func() any { if alTruthy(truthP) { return []any{[]any{alSym("imm-nil")}, []any{alSym("imm-nil")}} }; return []any{[]any{alSym("imm-nil")}, []any{alSym("imm-t")}} }()
	return xaAirMkInst(dsts, "h.eq", rhs, nil, src, attrs)
}

// Extracts a known 61-bit fixnum constant from an 'imm-i operand or the propagated constant-int map.
func xaAirOptHOpIntConst(opnd any, cintM any) any {
	if (!pairp(opnd)) {
		return nil
	} else if alEq(alHead(opnd), alSym("imm-i")) {
		v := nth(1, opnd)
		if (numberp(v) && (!f64p(v)) && alTruthy(xaAirLFixnumFits(v))) {
			return alCons(true, v)
		} else {
			return nil
		}
	} else if alEq(alHead(opnd), alSym("var")) {
		return xaAirOptPmapGet(cintM, nth(1, opnd))
	} else {
		return nil
	}
}

// Checks whether an operand is a constant integer in [-2^20, 2^20] for overflow-free shr1 addition proofs.
func xaAirOptHOpSmallConstP(opnd any, cintM any) any {
	c := xaAirOptHOpIntConst(opnd, cintM)
	return ((!(c == nil)) && (alTail(c) >= -1048576) && (alTail(c) <= 1048576))
}

// Checks whether a 'var operand is known to come from a fixnum right-shift by 1..60 bits.
func xaAirOptHOpShr1P(opnd any, shr1M any) any {
	return alAnd(
		alEq(xaAirVOpTag(opnd), alSym("var")),
		func() any {
			return xaAirOptPmapHasP(shr1M, xaAirVOpArg1(opnd))
		},
	)
}

// Intersects two string-keyed maps, retaining only keys present in both with equal values.
func xaAirOptHInterSbLoop(keys any, m1 any, m2 any, acc any) any {
	if (keys == nil) {
		return acc
	} else {
		k := alHead(keys)
		h1 := xaSbGet(k, m1)
		h2 := xaSbGet(k, m2)
		if ((!(h1 == nil)) && (!(h2 == nil)) && alEqual(alTail(h1), alTail(h2))) {
			return xaAirOptHInterSbLoop(alTail(keys), m1, m2, alPut(acc, k, alTail(h1)))
		} else {
			return xaAirOptHInterSbLoop(alTail(keys), m1, m2, acc)
		}
	}
}

// Intersects two metadata maps (cint-m or shr1-m) at a CFG join, bailing out above xa-air-opt-join-limit.
func xaAirOptHInterSb(m1 any, m2 any) any {
	if ((alLen(m1) == 0) ||
		(alLen(m2) == 0) ||
		(alLen(m1) > xaAirOptJoinLimit()) ||
		(alLen(m2) > xaAirOptJoinLimit())) {
		return map[any]any{}
	} else {
		return xaAirOptHInterSbLoop(mapKeys(m1), m1, m2, map[any]any{})
	}
}

// Intersects (cint-m . shr1-m) fixnum-range metadata pairs across all reachable predecessors.
func xaAirOptHInterPredsMeta(rpreds any, exits any, cur any) any {
	if (rpreds == nil) {
		return cur
	} else {
		pm := xaAirOptHExitField(exits, alHead(rpreds), 2)
		if (pm == nil) {
			return alCons(xaAirOptPmapEmpty(), xaAirOptPmapEmpty())
		} else {
			return xaAirOptHInterPredsMeta(
				alTail(rpreds),
				exits,
				alCons(xaAirOptPmapInter(alHead(cur), alHead(pm)), xaAirOptPmapInter(alTail(cur), alTail(pm))),
			)
		}
	}
}

// Intra-block AIR-H fact propagation: elides redundant h.check, folds h.is/h.null? (recording each folded test as
// ('k truth) in cond-m, so the block loop can tell which branch edges are dead), proves shr1+small-const fixnum ops,
// tracks h.car/h.cdr provenance, and snapshots pre-h.catch.enter facts.
// local
func xaAirOptHFactsInsts(insts []any, i int64, n int64, fm any, chkM any, condM any, carcdrM any, cintM any, shr1M any, subst any, preFm any, preChk any, hasCe any, acc any, chg any) any {
	if (i >= n) {
		return []any{
			func() any { if alTruthy(chg) { return xaAirListToVec(reverse(acc)) }; return insts }(),
			fm,
			chkM,
			condM,
			cintM,
			shr1M,
			subst,
			chg,
			preFm,
			preChk,
			hasCe,
			carcdrM,
		}
	} else {
		orig := alVecRef(insts, i)
		ins0 := func() any { if (alLen(subst) == 0) { return orig }; return xaAirOptSubstInst(orig, subst) }()
		subChg := (!(alEq(ins0, orig)))
		ia := func() any { if pairp(ins0) { return alTail(ins0) }; return nil }()
		dsts := func() any { if pairp(ia) { return alHead(ia) }; return nil }()
		ib := func() any { if pairp(ia) { return alTail(ia) }; return nil }()
		op := func() any { if pairp(ib) { return alHead(ib) }; return nil }()
		ic := func() any { if pairp(ib) { return alTail(ib) }; return nil }()
		args := func() any { if pairp(ic) { return alHead(ic) }; return nil }()
		id := func() any { if pairp(ic) { return alTail(ic) }; return nil }()
		facts0 := func() any { if pairp(id) { return alHead(id) }; return nil }()
		ie := func() any { if pairp(id) { return alTail(id) }; return nil }()
		isrc := func() any { if pairp(ie) { return alHead(ie) }; return nil }()
		ig := func() any { if pairp(ie) { return alTail(ie) }; return nil }()
		attrs := func() any { if pairp(ig) { return alHead(ig) }; return nil }()
		opstr := func() any { if stringp(op) { return op }; return alStr(op) }()
		d0 := func() any { if pairp(dsts) { return xaAirVDstName(alHead(dsts)) }; return nil }()
		isCe := ((hasCe == nil) && alEqual(opstr, "h.catch.enter"))
		npreFm := func() any { if alTruthy(isCe) { return fm }; return preFm }()
		npreChk := func() any { if alTruthy(isCe) { return chkM }; return preChk }()
		nhasCe := alOr(hasCe, func() any { return isCe })
		if (alEqual(opstr, "h.check") && pairp(dsts) && pairp(args) && pairp(alTail(args))) {
			kind := xaAirVOpArg1(nth(0, args))
			xOp := nth(1, args)
			xf := xaAirOptHOpFacts(xOp, fm)
			canElide := alAnd(
				xaAirOptHFactsSatisfyP(xf, kind),
				func() any {
					return (!(alTruthy(xaAirOptTagsHasP(facts0, "unique"))))
				},
			)
			if alTruthy(canElide) {
				if alEq(xaAirVOpTag(xOp), alSym("var")) {
					xnm := xaAirVOpArg1(xOp)
					chkh := xaAirOptFmapGet(chkM, xaAirOptHChkKey(xnm, kind))
					rep := func() any { if (chkh == nil) { return xnm }; return alHead(chkh) }()
					nsubst := alPut(subst, d0, []any{alSym("var"), rep})
					return xaAirOptHFactsInsts(
						insts,
						alWrap((i + 1)),
						n,
						fm,
						chkM,
						condM,
						carcdrM,
						cintM,
						shr1M,
						nsubst,
						npreFm,
						npreChk,
						nhasCe,
						func() any { if alTruthy(chg) { return acc }; return xaAirOptGvnPrefix(insts, 0, i, nil) }(),
						true,
					)
				} else {
					kf := xaAirOptHKindToFact(kind)
					nfacts := func() any { if (kf == nil) { return facts0 }; return xaAirOptFactsAdd(facts0, kf) }()
					nins := xaAirMkInst(dsts, "h.const", []any{xOp}, nfacts, isrc, attrs)
					nfm := xaAirOptFmapAddList(fm, d0, nfacts)
					return xaAirOptHFactsInsts(
						insts,
						alWrap((i + 1)),
						n,
						nfm,
						chkM,
						condM,
						carcdrM,
						cintM,
						shr1M,
						subst,
						npreFm,
						npreChk,
						nhasCe,
						xaAirOptLSrAcc(insts, i, nins, acc, chg, true),
						true,
					)
				}
			} else {
				kf := xaAirOptHKindToFact(kind)
				nfacts := func() any { if (kf == nil) { return facts0 }; return xaAirOptFactsAdd(facts0, kf) }()
				fchg := (!(alEqual(nfacts, facts0)))
				nins := func() any { if alTruthy(fchg) { return xaAirMkInst(dsts, op, args, nfacts, isrc, attrs) }; return ins0 }()
				fm1 := xaAirOptFmapAddList(fm, d0, nfacts)
				xvar := func() any { if alEq(xaAirVOpTag(xOp), alSym("var")) { return xaAirVOpArg1(xOp) }; return nil }()
				fm2 := func() any {
					if (stringp(xvar) && (!(kf == nil))) {
						fm2a := xaAirOptFmapAdd(fm1, xvar, kf)
						if alTruthy(xaAirOptHFactsNonNilP([]any{kf})) {
							return xaAirOptHAddCarcdrParents(xvar, carcdrM, fm2a, 0)
						} else {
							return fm2a
						}
					} else {
						return fm1
					}
				}()
				nchk := func() any { if stringp(xvar) { return xaAirOptFmapPutOnce(chkM, xaAirOptHChkKey(xvar, kind), []any{d0}) }; return chkM }()
				return xaAirOptHFactsInsts(
					insts,
					alWrap((i + 1)),
					n,
					fm2,
					nchk,
					condM,
					carcdrM,
					cintM,
					shr1M,
					subst,
					npreFm,
					npreChk,
					nhasCe,
					xaAirOptLSrAcc(insts, i, nins, acc, chg, alOr(subChg, func() any { return fchg })),
					alOr(chg, func() any { return alOr(subChg, func() any { return fchg }) }),
				)
			}
		} else if (alEqual(opstr, "h.is") && pairp(dsts) && pairp(args) && pairp(alTail(args))) {
			kind := xaAirVOpArg1(nth(0, args))
			xOp := nth(1, args)
			xf := xaAirOptHOpFacts(xOp, fm)
			if alTruthy(xaAirOptHFactsSatisfyP(xf, kind)) {
				nins := xaAirOptHB1FoldInst(dsts, isrc, attrs, true)
				return xaAirOptHFactsInsts(
					insts,
					alWrap((i + 1)),
					n,
					fm,
					chkM,
					alPut(condM, d0, []any{alSym("k"), true}),
					carcdrM,
					cintM,
					shr1M,
					subst,
					npreFm,
					npreChk,
					nhasCe,
					xaAirOptLSrAcc(insts, i, nins, acc, chg, true),
					true,
				)
			} else if alTruthy(xaAirOptHFactsDisjointP(xf, kind)) {
				nins := xaAirOptHB1FoldInst(dsts, isrc, attrs, nil)
				return xaAirOptHFactsInsts(
					insts,
					alWrap((i + 1)),
					n,
					fm,
					chkM,
					alPut(condM, d0, []any{alSym("k"), nil}),
					carcdrM,
					cintM,
					shr1M,
					subst,
					npreFm,
					npreChk,
					nhasCe,
					xaAirOptLSrAcc(insts, i, nins, acc, chg, true),
					true,
				)
			} else {
				ncond := func() any { if alEq(xaAirVOpTag(xOp), alSym("var")) { return alPut(condM, d0, []any{alSym("is"), kind, xaAirVOpArg1(xOp)}) }; return condM }()
				return xaAirOptHFactsInsts(
					insts,
					alWrap((i + 1)),
					n,
					fm,
					chkM,
					ncond,
					carcdrM,
					cintM,
					shr1M,
					subst,
					npreFm,
					npreChk,
					nhasCe,
					xaAirOptLSrAcc(insts, i, ins0, acc, chg, subChg),
					alOr(chg, func() any { return subChg }),
				)
			}
		} else if (alEqual(opstr, "h.null?") && pairp(dsts) && pairp(args)) {
			xOp := nth(0, args)
			xf := xaAirOptHOpFacts(xOp, fm)
			if alTruthy(xaAirOptHFactsIsNilP(xf)) {
				nins := xaAirOptHB1FoldInst(dsts, isrc, attrs, true)
				return xaAirOptHFactsInsts(
					insts,
					alWrap((i + 1)),
					n,
					fm,
					chkM,
					alPut(condM, d0, []any{alSym("k"), true}),
					carcdrM,
					cintM,
					shr1M,
					subst,
					npreFm,
					npreChk,
					nhasCe,
					xaAirOptLSrAcc(insts, i, nins, acc, chg, true),
					true,
				)
			} else if alTruthy(xaAirOptHFactsNonNilP(xf)) {
				nins := xaAirOptHB1FoldInst(dsts, isrc, attrs, nil)
				return xaAirOptHFactsInsts(
					insts,
					alWrap((i + 1)),
					n,
					fm,
					chkM,
					alPut(condM, d0, []any{alSym("k"), nil}),
					carcdrM,
					cintM,
					shr1M,
					subst,
					npreFm,
					npreChk,
					nhasCe,
					xaAirOptLSrAcc(insts, i, nins, acc, chg, true),
					true,
				)
			} else {
				ncond := func() any { if alEq(xaAirVOpTag(xOp), alSym("var")) { return alPut(condM, d0, []any{alSym("null"), xaAirVOpArg1(xOp)}) }; return condM }()
				return xaAirOptHFactsInsts(
					insts,
					alWrap((i + 1)),
					n,
					fm,
					chkM,
					ncond,
					carcdrM,
					cintM,
					shr1M,
					subst,
					npreFm,
					npreChk,
					nhasCe,
					xaAirOptLSrAcc(insts, i, ins0, acc, chg, subChg),
					alOr(chg, func() any { return subChg }),
				)
			}
		} else {
			singleDst := (pairp(dsts) && (alTail(dsts) == nil))
			pf0 := func() any { if alTruthy(singleDst) { return xaAirOptHDefProvenFact(opstr, args) }; return nil }()
			pf := func() any {
				if ((pf0 == nil) &&
					alTruthy(singleDst) &&
					(alEqual(opstr, "h.add") || alEqual(opstr, "h.sub")) &&
					pairp(args) &&
					pairp(alTail(args))) {
					a0 := nth(0, args)
					a1 := nth(1, args)
					if ((alTruthy(xaAirOptHOpSmallConstP(a0, cintM)) && alTruthy(xaAirOptHOpShr1P(a1, shr1M))) ||
						(alTruthy(xaAirOptHOpSmallConstP(a1, cintM)) && alTruthy(xaAirOptHOpShr1P(a0, shr1M)))) {
						return "fix"
					} else {
						return nil
					}
				} else {
					return pf0
				}
			}()
			nfacts := func() any { if (pf == nil) { return facts0 }; return xaAirOptFactsAdd(facts0, pf) }()
			er := xaAirOptHEnrichConsumer(opstr, args, attrs, fm)
			nattrs := func() any { if (er == nil) { return attrs }; return alHead(er) }()
			postFact := alTail(er)
			fchg := ((!(alEqual(nfacts, facts0))) || (!(alEqual(nattrs, attrs))))
			nins := func() any { if alTruthy(fchg) { return xaAirMkInst(dsts, op, args, nfacts, isrc, nattrs) }; return ins0 }()
			fm1 := func() any { if stringp(d0) { return xaAirOptFmapAddList(fm, d0, nfacts) }; return fm }()
			fm1p := func() any {
				if (postFact == nil) {
					return fm1
				} else {
					v := alHead(postFact)
					k := alTail(postFact)
					f := xaAirOptFmapAdd(fm1, v, []any{"kind", k})
					if alEqual(k, "pair") {
						return xaAirOptHAddCarcdrParents(v, carcdrM, f, 0)
					} else {
						return f
					}
				}
			}()
			nfm := func() any {
				if (alEqual(opstr, "h.refine") &&
					stringp(d0) &&
					pairp(args) &&
					alEq(xaAirVOpTag(alHead(args)), alSym("var"))) {
					return xaAirOptFmapAddList(fm1p, d0, xaAirOptFmapGet(fm1p, xaAirVOpArg1(alHead(args))))
				} else {
					return fm1p
				}
			}()
			isAexit := alEqual(opstr, "h.arena.exit")
			nchk := func() any { if alTruthy(isAexit) { return xaAirOptFmapEmpty() }; return chkM }()
			npreChk2 := func() any { if (alTruthy(isAexit) && alTruthy(nhasCe)) { return xaAirOptFmapEmpty() }; return npreChk }()
			ncarcdr := func() any {
				if alTruthy(isAexit) {
					return map[any]any{}
				} else if (alTruthy(singleDst) &&
					stringp(d0) &&
					(alEqual(opstr, "h.car") || alEqual(opstr, "h.cdr")) &&
					pairp(args) &&
					alEq(xaAirVOpTag(nth(0, args)), alSym("var"))) {
					return alPut(carcdrM, d0, xaAirVOpArg1(nth(0, args)))
				} else if (alTruthy(singleDst) &&
					stringp(d0) &&
					alEqual(opstr, "h.refine") &&
					pairp(args) &&
					alEq(xaAirVOpTag(alHead(args)), alSym("var"))) {
					p := alGet(carcdrM, xaAirVOpArg1(alHead(args)))
					if (p == nil) {
						return carcdrM
					} else {
						return alPut(carcdrM, d0, p)
					}
				} else {
					return carcdrM
				}
			}()
			ncint := func() any {
				if (stringp(d0) && alEqual(opstr, "h.const") && pairp(args)) {
					c0 := xaAirOptHOpIntConst(nth(0, args), cintM)
					if (c0 == nil) {
						return cintM
					} else {
						return xaAirOptPmapPut(cintM, d0, alTail(c0))
					}
				} else {
					return cintM
				}
			}()
			nshr1 := func() any {
				if (stringp(d0) && alEqual(opstr, "h.fx.shr") && pairp(args) && pairp(alTail(args))) {
					sh := xaAirOptHOpIntConst(nth(1, args), cintM)
					if ((!(sh == nil)) && (alTail(sh) >= 1) && (alTail(sh) <= 60)) {
						return xaAirOptPmapPut(shr1M, d0, true)
					} else {
						return shr1M
					}
				} else if (alEqual(opstr, "h.refine") &&
					stringp(d0) &&
					pairp(args) &&
					alTruthy(xaAirOptHOpShr1P(alHead(args), shr1M))) {
					return xaAirOptPmapPut(shr1M, d0, true)
				} else {
					return shr1M
				}
			}()
			return xaAirOptHFactsInsts(
				insts,
				alWrap((i + 1)),
				n,
				nfm,
				nchk,
				xaAirOptHNoteCondSrc(condM, opstr, d0, args),
				ncarcdr,
				ncint,
				nshr1,
				subst,
				npreFm,
				npreChk2,
				nhasCe,
				xaAirOptLSrAcc(insts, i, nins, acc, chg, alOr(subChg, func() any { return fchg })),
				alOr(chg, func() any { return alOr(subChg, func() any { return fchg }) }),
			)
		}
	}
}

// Checks whether an AIR-H opcode consumes two fixnum-fast-path operands (for k0/k1 fixnum attribute hints).
func xaAirOptHFix2OpP(opstr any) any {
	if ((alLen(opstr) < 3) || (!(alAt(opstr, 0) == 104))) {
		return nil
	} else {
		c2 := alAt(opstr, 2)
		if (c2 == 102) {
			return (alEqual(opstr, "h.fx.add") ||
				alEqual(opstr, "h.fx.sub") ||
				alEqual(opstr, "h.fx.mul") ||
				alEqual(opstr, "h.fx.div") ||
				alEqual(opstr, "h.fx.mod") ||
				alEqual(opstr, "h.fx.and") ||
				alEqual(opstr, "h.fx.or") ||
				alEqual(opstr, "h.fx.xor") ||
				alEqual(opstr, "h.fx.shl") ||
				alEqual(opstr, "h.fx.shr") ||
				alEqual(opstr, "h.fx.eq") ||
				alEqual(opstr, "h.fx.lt") ||
				alEqual(opstr, "h.fx.le") ||
				alEqual(opstr, "h.fx.gt") ||
				alEqual(opstr, "h.fx.ge"))
		} else if (c2 == 97) {
			return alEqual(opstr, "h.add")
		} else if (c2 == 100) {
			return alEqual(opstr, "h.div")
		} else if (c2 == 103) {
			return (alEqual(opstr, "h.gt") || alEqual(opstr, "h.ge"))
		} else if (c2 == 108) {
			return (alEqual(opstr, "h.lt") || alEqual(opstr, "h.le"))
		} else if (c2 == 109) {
			return (alEqual(opstr, "h.mul") || alEqual(opstr, "h.mod"))
		} else if (c2 == 110) {
			return alEqual(opstr, "h.num.eq")
		} else if (c2 == 115) {
			return alEqual(opstr, "h.sub")
		} else {
			return nil
		}
	}
}

// Attaches flow-sensitive operand-kind attributes (`k0`/`k1`/`k2`/`non-nil`) from `fm` onto H-level
// consumer instructions so H-to-L lowering elides redundant tag checks; returns `(attrs . (var . kind))`,
// or nil to keep the existing attributes. The optional fact holds only after normal completion.
func xaAirOptHEnrichConsumer(opstr any, args any, attrs any, fm any) any {
	if ((args == nil) || (alLen(opstr) < 3)) {
		return nil
	} else {
		c0 := alAt(opstr, 0)
		c2 := alAt(opstr, 2)
		if (c0 == 99) {
			if (alEqual(opstr, "call.rt") &&
				alEq(xaAirVOpTag(nth(0, args)), alSym("imm-sym")) &&
				pairp(alTail(args))) {
				rtn := alStr(xaAirVOpArg1(nth(0, args)))
				if (alEqual(rtn, "rt_b_len") || alEqual(rtn, "rt_b_at")) {
					f1 := xaAirOptHOpFacts(nth(1, args), fm)
					a1 := func() any {
						if alTruthy(xaAirOptHFactsSatisfyP(f1, "string")) {
							return xaAirOptAttrsSet(attrs, "k1", "string")
						} else if alTruthy(xaAirOptHFactsSatisfyP(f1, "vec")) {
							return xaAirOptAttrsSet(attrs, "k1", "vec")
						} else {
							return attrs
						}
					}()
					a2 := func() any {
						if (alEqual(rtn, "rt_b_at") &&
							pairp(alTail(alTail(args))) &&
							alTruthy(xaAirOptHFactsSatisfyP(xaAirOptHOpFacts(nth(2, args), fm), "fix"))) {
							return xaAirOptAttrsSet(a1, "k2", "fix")
						} else {
							return a1
						}
					}()
					return alCons(a2, nil)
				} else if (alEqual(rtn, "rt_b_f64") || alEqual(rtn, "rt_b_f64_to_str")) {
					if alTruthy(xaAirOptHFactsSatisfyP(xaAirOptHOpFacts(nth(1, args), fm), "fix")) {
						return alCons(xaAirOptAttrsSet(attrs, "k1", "fix"), nil)
					} else {
						return nil
					}
				} else {
					return nil
				}
			} else {
				return nil
			}
		} else if (!(c0 == 104)) {
			return nil
		} else if (c2 == 99) {
			if (alEqual(opstr, "h.car") || alEqual(opstr, "h.cdr")) {
				a0 := alHead(args)
				f0 := xaAirOptHOpFacts(a0, fm)
				v := func() any { if alEq(xaAirVOpTag(a0), alSym("var")) { return xaAirVOpArg1(a0) }; return nil }()
				if alTruthy(xaAirOptHFactsSatisfyP(f0, "pair")) {
					return alCons(xaAirOptAttrsSet(attrs, "k0", "pair"), nil)
				} else if alTruthy(xaAirOptHFactsNonNilP(f0)) {
					return alCons(xaAirOptAttrsSet(attrs, "non-nil", true), func() any { if (v == nil) { return nil }; return alCons(v, "pair") }())
				} else if alTruthy(xaAirOptHFactsSatisfyP(f0, "list")) {
					return alCons(xaAirOptAttrsSet(attrs, "k0", "list"), nil)
				} else {
					if (v == nil) {
						return nil
					} else {
						return alCons(attrs, alCons(v, "list"))
					}
				}
			} else {
				return nil
			}
		} else if (c2 == 118) {
			if alEqual(opstr, "h.vec.len") {
				if alTruthy(xaAirOptHFactsSatisfyP(xaAirOptHOpFacts(nth(0, args), fm), "vec")) {
					return alCons(xaAirOptAttrsSet(attrs, "k0", "vec"), nil)
				} else {
					return nil
				}
			} else if (alEqual(opstr, "h.vec.ref") && pairp(alTail(args))) {
				a1 := func() any { if alTruthy(xaAirOptHFactsSatisfyP(xaAirOptHOpFacts(nth(0, args), fm), "vec")) { return xaAirOptAttrsSet(attrs, "k0", "vec") }; return attrs }()
				a2 := func() any { if alTruthy(xaAirOptHFactsSatisfyP(xaAirOptHOpFacts(nth(1, args), fm), "fix")) { return xaAirOptAttrsSet(a1, "k1", "fix") }; return a1 }()
				return alCons(a2, nil)
			} else {
				return nil
			}
		} else if (c2 == 115) {
			if alEqual(opstr, "h.str.len") {
				if alTruthy(xaAirOptHFactsSatisfyP(xaAirOptHOpFacts(nth(0, args), fm), "string")) {
					return alCons(xaAirOptAttrsSet(attrs, "k0", "string"), nil)
				} else {
					return nil
				}
			} else if (alEqual(opstr, "h.str.byte") && pairp(alTail(args))) {
				a1 := func() any { if alTruthy(xaAirOptHFactsSatisfyP(xaAirOptHOpFacts(nth(0, args), fm), "string")) { return xaAirOptAttrsSet(attrs, "k0", "string") }; return attrs }()
				a2 := func() any { if alTruthy(xaAirOptHFactsSatisfyP(xaAirOptHOpFacts(nth(1, args), fm), "fix")) { return xaAirOptAttrsSet(a1, "k1", "fix") }; return a1 }()
				return alCons(a2, nil)
			} else if (alEqual(opstr, "h.sub") && pairp(alTail(args))) {
				a1 := func() any { if alTruthy(xaAirOptHFactsSatisfyP(xaAirOptHOpFacts(nth(0, args), fm), "fix")) { return xaAirOptAttrsSet(attrs, "k0", "fix") }; return attrs }()
				a2 := func() any { if alTruthy(xaAirOptHFactsSatisfyP(xaAirOptHOpFacts(nth(1, args), fm), "fix")) { return xaAirOptAttrsSet(a1, "k1", "fix") }; return a1 }()
				return alCons(a2, nil)
			} else {
				return nil
			}
		} else if (c2 == 109) {
			if (alEqual(opstr, "h.map.get") && pairp(alTail(args))) {
				a1 := func() any { if alTruthy(xaAirOptHFactsSatisfyP(xaAirOptHOpFacts(nth(0, args), fm), "map")) { return xaAirOptAttrsSet(attrs, "k0", "map") }; return attrs }()
				a2 := func() any { if alTruthy(xaAirOptHFactsSatisfyP(xaAirOptHOpFacts(nth(1, args), fm), "symbol")) { return xaAirOptAttrsSet(a1, "k1", "symbol") }; return a1 }()
				return alCons(a2, nil)
			} else if ((alEqual(opstr, "h.mul") || alEqual(opstr, "h.mod")) && pairp(alTail(args))) {
				a1 := func() any { if alTruthy(xaAirOptHFactsSatisfyP(xaAirOptHOpFacts(nth(0, args), fm), "fix")) { return xaAirOptAttrsSet(attrs, "k0", "fix") }; return attrs }()
				a2 := func() any { if alTruthy(xaAirOptHFactsSatisfyP(xaAirOptHOpFacts(nth(1, args), fm), "fix")) { return xaAirOptAttrsSet(a1, "k1", "fix") }; return a1 }()
				return alCons(a2, nil)
			} else {
				return nil
			}
		} else if ((c2 == 102) && alEqual(opstr, "h.f64.unbox")) {
			if alTruthy(xaAirOptHFactsSatisfyP(xaAirOptHOpFacts(nth(0, args), fm), "f64")) {
				return alCons(xaAirOptAttrsSet(attrs, "k0", "f64"), nil)
			} else {
				return nil
			}
		} else if (pairp(alTail(args)) && alTruthy(xaAirOptHFix2OpP(opstr))) {
			a1 := func() any { if alTruthy(xaAirOptHFactsSatisfyP(xaAirOptHOpFacts(nth(0, args), fm), "fix")) { return xaAirOptAttrsSet(attrs, "k0", "fix") }; return attrs }()
			a2 := func() any { if alTruthy(xaAirOptHFactsSatisfyP(xaAirOptHOpFacts(nth(1, args), fm), "fix")) { return xaAirOptAttrsSet(a1, "k1", "fix") }; return a1 }()
			return alCons(a2, nil)
		} else {
			return nil
		}
	}
}

// Filters an internal fact list down to verifier-legal AIR facts (`"fix"` and `(kind K)`), dropping internal markers.
func xaAirOptHFilterIrFacts(flist any, acc any) any {
	if (flist == nil) {
		return reverse(acc)
	} else {
		f := alHead(flist)
		if (alEqual(f, "fix") ||
			(pairp(f) &&
				alEqual(alHead(f), "kind") &&
				pairp(alTail(f)) &&
				stringp(nth(1, f)) &&
				(!(xaAirKindInfo(nth(1, f)) == nil)))) {
			return xaAirOptHFilterIrFacts(alTail(flist), alCons(f, acc))
		} else {
			return xaAirOptHFilterIrFacts(alTail(flist), acc)
		}
	}
}

// Merges converged IR-valid facts from `pm` onto a block's formal parameter specs; returns `(new-params . changed)`.
func xaAirOptHAttachParamFacts(bparams any, pm any, acc any, chg any) any {
	if (bparams == nil) {
		return alCons(reverse(acc), chg)
	} else {
		p := alHead(bparams)
		nm := xaAirVParamName(p)
		ty := xaAirVParamType(p)
		pf0 := xaAirVParamFacts(p)
		add0 := alGet(pm, nm)
		add := func() any { if (add0 == nil) { return nil }; return xaAirOptHFilterIrFacts(add0, nil) }()
		pf1 := func() any { if (add == nil) { return pf0 }; return xaAirOptFactsMerge(pf0, add) }()
		pchg := (!(alEqual(pf1, pf0)))
		return xaAirOptHAttachParamFacts(
			alTail(bparams),
			pm,
			alCons(func() any { if alTruthy(pchg) { return []any{nm, ty, pf1} }; return p }(), acc),
			alOr(chg, func() any { return pchg }),
		)
	}
}

// Checks whether any reachable predecessor of block `b` has RPO rank >= `b`'s rank (indicating a back-edge).
func xaAirOptHHasBackedgeP(preds any, brank any, rpoNum any) any {
	if (preds == nil) {
		return nil
	} else {
		pr := xaAirOptRnGet(rpoNum, alHead(preds))
		if ((!(pr == nil)) && (pr >= brank)) {
			return true
		} else {
			return xaAirOptHHasBackedgeP(alTail(preds), brank, rpoNum)
		}
	}
}

// Collects all non-entry, non-handler loop headers that carry block parameters eligible for fact fixpoint.
func xaAirOptHFindLhBparams(rpo any, blocks any, predsM any, inEdgesM any, rpoNum any, acc any) any {
	if (rpo == nil) {
		return reverse(acc)
	} else {
		b := alHead(rpo)
		blk := alVecRef(blocks, b)
		if ((!(b == 0)) &&
			pairp(xaAirBlkParams(blk)) &&
			(!(alTruthy(xaAirOptTagsHasP(xaAirBlkAttrs(blk), "handler")))) &&
			(!(alTruthy(xaAirOptHHasHandlerInEdgeP(alGet(inEdgesM, b))))) &&
			alTruthy(xaAirOptHHasBackedgeP(alGet(predsM, b), xaAirOptRnGet(rpoNum, b), rpoNum))) {
			return xaAirOptHFindLhBparams(alTail(rpo), blocks, predsM, inEdgesM, rpoNum, alCons(b, acc))
		} else {
			return xaAirOptHFindLhBparams(alTail(rpo), blocks, predsM, inEdgesM, rpoNum, acc)
		}
	}
}

// Fast fact-only instruction scan (no IR mutation) used inside the loop-header parameter fact fixpoint.
func xaAirOptHLhScanInsts(insts any, i any, n any, fm any, condM any, carcdrM any, preFm any, hasCe any) any {
	if (i >= n) {
		return []any{fm, condM, preFm, hasCe, carcdrM}
	} else {
		ins := alVecRef(insts, i)
		op := xaAirInstOp(ins)
		opstr := func() any { if stringp(op) { return op }; return alStr(op) }()
		dsts := xaAirInstDsts(ins)
		args := xaAirInstArgs(ins)
		facts0 := xaAirInstFacts(ins)
		d0 := func() any { if pairp(dsts) { return xaAirVDstName(alHead(dsts)) }; return nil }()
		isCe := ((hasCe == nil) && alEqual(opstr, "h.catch.enter"))
		npre := func() any { if alTruthy(isCe) { return fm }; return preFm }()
		nce := alOr(hasCe, func() any { return isCe })
		if (alEqual(opstr, "h.check") && pairp(dsts) && pairp(args) && pairp(alTail(args))) {
			kf := xaAirOptHKindToFact(xaAirVOpArg1(nth(0, args)))
			nf := func() any { if (kf == nil) { return facts0 }; return xaAirOptFactsAdd(facts0, kf) }()
			fm1 := xaAirOptFmapAddList(fm, d0, nf)
			xop := nth(1, args)
			fm2 := func() any {
				if (alEq(xaAirVOpTag(xop), alSym("var")) && (!(kf == nil))) {
					xv := xaAirVOpArg1(xop)
					fm2a := xaAirOptFmapAdd(fm1, xv, kf)
					if alTruthy(xaAirOptHFactsNonNilP([]any{kf})) {
						return xaAirOptHAddCarcdrParents(xv, carcdrM, fm2a, 0)
					} else {
						return fm2a
					}
				} else {
					return fm1
				}
			}()
			return xaAirOptHLhScanInsts(insts, alWrap((i + 1)), n, fm2, condM, carcdrM, npre, nce)
		} else if (alEqual(opstr, "h.is") && pairp(dsts) && pairp(args) && pairp(alTail(args))) {
			xop := nth(1, args)
			nc := func() any { if alEq(xaAirVOpTag(xop), alSym("var")) { return alPut(condM, d0, []any{alSym("is"), xaAirVOpArg1(nth(0, args)), xaAirVOpArg1(xop)}) }; return condM }()
			return xaAirOptHLhScanInsts(insts, alWrap((i + 1)), n, fm, nc, carcdrM, npre, nce)
		} else if (alEqual(opstr, "h.null?") && pairp(dsts) && pairp(args)) {
			xop := nth(0, args)
			nc := func() any { if alEq(xaAirVOpTag(xop), alSym("var")) { return alPut(condM, d0, []any{alSym("null"), xaAirVOpArg1(xop)}) }; return condM }()
			return xaAirOptHLhScanInsts(insts, alWrap((i + 1)), n, fm, nc, carcdrM, npre, nce)
		} else {
			singleDst := (pairp(dsts) && (alTail(dsts) == nil))
			pf := func() any { if alTruthy(singleDst) { return xaAirOptHDefProvenFact(opstr, args) }; return nil }()
			nf := func() any { if (pf == nil) { return facts0 }; return xaAirOptFactsAdd(facts0, pf) }()
			fm1 := func() any { if stringp(d0) { return xaAirOptFmapAddList(fm, d0, nf) }; return fm }()
			fm2 := func() any {
				if (alEqual(opstr, "h.refine") &&
					stringp(d0) &&
					pairp(args) &&
					alEq(xaAirVOpTag(alHead(args)), alSym("var"))) {
					return xaAirOptFmapAddList(fm1, d0, xaAirOptFmapGet(fm1, xaAirVOpArg1(alHead(args))))
				} else {
					return fm1
				}
			}()
			fm3 := func() any {
				if ((alEqual(opstr, "h.car") || alEqual(opstr, "h.cdr")) &&
					pairp(args) &&
					alEq(xaAirVOpTag(nth(0, args)), alSym("var")) &&
					alTruthy(xaAirOptHFactsNonNilP(xaAirOptHOpFacts(nth(0, args), fm2)))) {
					xv := xaAirVOpArg1(nth(0, args))
					return xaAirOptHAddCarcdrParents(xv, carcdrM, xaAirOptFmapAdd(fm2, xv, []any{"kind", "pair"}), 0)
				} else {
					return fm2
				}
			}()
			ncarcdr := func() any {
				if (alTruthy(singleDst) &&
					stringp(d0) &&
					(alEqual(opstr, "h.car") || alEqual(opstr, "h.cdr")) &&
					pairp(args) &&
					alEq(xaAirVOpTag(nth(0, args)), alSym("var"))) {
					return alPut(carcdrM, d0, xaAirVOpArg1(nth(0, args)))
				} else if (alTruthy(singleDst) &&
					stringp(d0) &&
					alEqual(opstr, "h.refine") &&
					pairp(args) &&
					alEq(xaAirVOpTag(alHead(args)), alSym("var"))) {
					p := alGet(carcdrM, xaAirVOpArg1(alHead(args)))
					if (p == nil) {
						return carcdrM
					} else {
						return alPut(carcdrM, d0, p)
					}
				} else {
					return carcdrM
				}
			}()
			return xaAirOptHLhScanInsts(
				insts,
				alWrap((i + 1)),
				n,
				fm3,
				xaAirOptHNoteCondSrc(condM, opstr, d0, args),
				ncarcdr,
				npre,
				nce,
			)
		}
	}
}

// Single RPO pass of the loop-header fact-only fixpoint computing block exit fact maps.
func xaAirOptHLhScanRpo(rpo any, blocks any, predsM any, inEdgesM any, rpoNum any, idom any, lhPfacts any, exitM any, condM any, carcdrM any) any {
	if (rpo == nil) {
		return exitM
	} else {
		b := alHead(rpo)
		blk := alVecRef(blocks, b)
		bname := xaAirBlkName(blk)
		bparams := xaAirBlkParams(blk)
		insts := xaAirBlkInsts(blk)
		inEdges := alGet(inEdgesM, b)
		isHandler := alOr(
			xaAirOptHHasHandlerInEdgeP(inEdges),
			func() any {
				return xaAirOptTagsHasP(xaAirBlkAttrs(blk), "handler")
			},
		)
		rpreds := func() any { if ((b == 0) || alTruthy(isHandler)) { return nil }; return xaAirOptHRpreds(alGet(predsM, b), rpoNum) }()
		allDone := func() any { if (rpreds == nil) { return nil }; return xaAirOptHAllDoneP(rpreds, exitM) }()
		inFm := func() any {
			if (b == 0) {
				return xaAirOptHSeedParams(bparams, xaAirOptFmapEmpty())
			} else if alTruthy(isHandler) {
				epf := xaAirOptHCollectInParamFacts(inEdges, bparams, exitM, map[any]any{}, nil)
				pfm := xaAirOptHApplyEdgePfacts(bparams, epf, xaAirOptFmapEmpty())
				return xaAirOptHSeedParams(bparams, pfm)
			} else if (pairp(rpreds) && (alTail(rpreds) == nil) && alTruthy(allDone)) {
				p := alHead(rpreds)
				pfm := xaAirOptHExitField(exitM, p, 0)
				pfm1 := xaAirOptHBranchEdgeFact(alVecRef(blocks, p), bname, condM, carcdrM, pfm)
				epf := func() any { if (bparams == nil) { return map[any]any{} }; return xaAirOptHCollectInParamFacts(inEdges, bparams, exitM, map[any]any{}, nil) }()
				pfm2 := func() any { if (bparams == nil) { return pfm1 }; return xaAirOptHApplyEdgePfacts(bparams, epf, pfm1) }()
				if (bparams == nil) {
					return pfm2
				} else {
					return xaAirOptHSeedParams(bparams, pfm2)
				}
			} else if (pairp(rpreds) && alTruthy(allDone)) {
				p0 := alHead(rpreds)
				fm0 := xaAirOptHExitField(exitM, p0, 0)
				fm1 := xaAirOptHInterPredsFm(alTail(rpreds), exitM, fm0)
				epf := func() any { if (bparams == nil) { return map[any]any{} }; return xaAirOptHCollectInParamFacts(inEdges, bparams, exitM, map[any]any{}, nil) }()
				fm2 := func() any { if (bparams == nil) { return fm1 }; return xaAirOptHApplyEdgePfacts(bparams, epf, fm1) }()
				if (bparams == nil) {
					return fm2
				} else {
					return xaAirOptHSeedParams(bparams, fm2)
				}
			} else {
				dh := xaSbGet(b, idom)
				dom := func() any { if (dh == nil) { return 0 }; return alTail(dh) }()
				pfm := xaAirOptHExitField(exitM, dom, 3)
				fm1 := func() any { if (!(pfm == nil)) { return pfm }; return xaAirOptHExitField(exitM, dom, 0) }()
				fm0 := func() any { if (fm1 == nil) { return xaAirOptFmapEmpty() }; return fm1 }()
				lpm := alGet(lhPfacts, b)
				epf := func() any {
					if (!(lpm == nil)) {
						return lpm
					} else if (bparams == nil) {
						return map[any]any{}
					} else {
						return xaAirOptHCollectInParamFacts(inEdges, bparams, exitM, map[any]any{}, nil)
					}
				}()
				fm2 := func() any { if (bparams == nil) { return fm0 }; return xaAirOptHApplyEdgePfacts(bparams, epf, fm0) }()
				if (bparams == nil) {
					return fm2
				} else {
					return xaAirOptHSeedParams(bparams, fm2)
				}
			}
		}()
		sr := xaAirOptHLhScanInsts(insts, 0, alLen(insts), inFm, condM, carcdrM, nil, nil)
		efm := nth(0, sr)
		ncond := nth(1, sr)
		ncarcdr := nth(4, sr)
		pre := func() any { if alTruthy(nth(3, sr)) { return nth(2, sr) }; return nil }()
		return xaAirOptHLhScanRpo(
			alTail(rpo),
			blocks,
			predsM,
			inEdgesM,
			rpoNum,
			idom,
			lhPfacts,
			alPut(exitM, b, []any{efm, nil, nil, pre}),
			ncond,
			ncarcdr,
		)
	}
}

// Filters a block-param fact map down to verifier-valid IR facts for each parameter.
func xaAirOptHFilterPmLoop(bparams any, pm any, acc any) any {
	if (bparams == nil) {
		return acc
	} else {
		nm := xaAirVParamName(alHead(bparams))
		fl := alGet(pm, nm)
		vfl := func() any { if (fl == nil) { return nil }; return xaAirOptHFilterIrFacts(fl, nil) }()
		return xaAirOptHFilterPmLoop(
			alTail(bparams),
			pm,
			func() any { if (vfl == nil) { return acc }; return alPut(acc, nm, vfl) }(),
		)
	}
}

// Updates candidate loop-header parameter fact maps from all incoming edges (forward + back-edges).
func xaAirOptHLhUpdateAll(lhs any, blocks any, inEdgesM any, exitM any, prevM any, outM any, chg any) any {
	if (lhs == nil) {
		return alCons(outM, chg)
	} else {
		b := alHead(lhs)
		bparams := xaAirBlkParams(alVecRef(blocks, b))
		epf0 := xaAirOptHCollectInParamFacts(alGet(inEdgesM, b), bparams, exitM, map[any]any{}, nil)
		epf := xaAirOptHFilterPmLoop(bparams, epf0, map[any]any{})
		prev := alGet(prevM, b)
		same := ((!(prev == nil)) && alEqual(epf, prev))
		return xaAirOptHLhUpdateAll(
			alTail(lhs),
			blocks,
			inEdgesM,
			exitM,
			prevM,
			alPut(outM, b, epf),
			alOr(chg, func() any { return (!alTruthy(same)) }),
		)
	}
}

// Bounded monotonically-shrinking fixpoint proving inductive loop-header block-parameter facts.
func xaAirOptHLhFixpoint(lhs any, rpo any, blocks any, predsM any, inEdgesM any, rpoNum any, idom any, curM any, rem any) any {
	if (rem <= 0) {
		return map[any]any{}
	} else {
		exitM := xaAirOptHLhScanRpo(
			rpo,
			blocks,
			predsM,
			inEdgesM,
			rpoNum,
			idom,
			curM,
			map[any]any{},
			map[any]any{},
			map[any]any{},
		)
		ur := xaAirOptHLhUpdateAll(lhs, blocks, inEdgesM, exitM, curM, map[any]any{}, nil)
		if (alTail(ur) == nil) {
			return alHead(ur)
		} else {
			return xaAirOptHLhFixpoint(
				lhs,
				rpo,
				blocks,
				predsM,
				inEdgesM,
				rpoNum,
				idom,
				alHead(ur),
				alWrap((rem - 1)),
			)
		}
	}
}

// Checks whether any incoming CFG edge to a block is an exception-handler edge.
func xaAirOptHHasHandlerInEdgeP(inEdges any) any {
	if (inEdges == nil) {
		return nil
	} else if alTruthy(nth(2, alHead(inEdges))) {
		return true
	} else {
		return xaAirOptHHasHandlerInEdgeP(alTail(inEdges))
	}
}

// Tests whether the edge from processed predecessor `p` into block `bname` can be taken: `live-m` maps a block whose
// `br` condition this fact pass folded to its only live successor's name, and a block entered only over dead edges to
// 'none (all its out-edges are dead).
func xaAirOptHEdgeLiveP(p any, liveM any, bname any) any {
	lv := alGet(liveM, p)
	return ((lv == nil) || (stringp(lv) && alEqual(lv, bname)))
}

// Keeps the predecessors in `ps` whose edge into block `bname` can still be taken (xa-air-opt-h-edge-live-p).
func xaAirOptHLivePreds(ps any, liveM any, bname any, acc any) any {
	if (ps == nil) {
		return reverse(acc)
	} else {
		return xaAirOptHLivePreds(
			alTail(ps),
			liveM,
			bname,
			func() any { if alTruthy(xaAirOptHEdgeLiveP(alHead(ps), liveM, bname)) { return alCons(alHead(ps), acc) }; return acc }(),
		)
	}
}

// Keeps the incoming edges `(pred args handler-p)` of block `bname` that can still be taken.
func xaAirOptHLiveInEdges(eds any, liveM any, bname any, acc any) any {
	if (eds == nil) {
		return reverse(acc)
	} else {
		return xaAirOptHLiveInEdges(
			alTail(eds),
			liveM,
			bname,
			func() any { if alTruthy(xaAirOptHEdgeLiveP(alHead(alHead(eds)), liveM, bname)) { return alCons(alHead(eds), acc) }; return acc }(),
		)
	}
}

// Name of the only successor a two-way `br` can take once the fact pass folded its condition (('k truth) in
// cond-m), or nil while both edges stay live.
func xaAirOptHDecidedSucc(term any, condM any) any {
	if ((!(term == nil)) && alEqual(alStr(xaAirTermOp(term)), "br")) {
		targs := xaAirTermArgs(term)
		cOp := nth(0, targs)
		tRef := nth(1, targs)
		fRef := nth(2, targs)
		if (alEq(xaAirVOpTag(cOp), alSym("var")) &&
			alEq(xaAirVOpTag(tRef), alSym("blk-ref")) &&
			alEq(xaAirVOpTag(fRef), alSym("blk-ref")) &&
			(!(alEqual(xaAirVOpArg1(tRef), xaAirVOpArg1(fRef))))) {
			ci := alGet(condM, xaAirVOpArg1(cOp))
			if (!(pairp(ci) && alEq(alHead(ci), alSym("k")))) {
				return nil
			} else if alTruthy(nth(1, ci)) {
				return xaAirVOpArg1(tRef)
			} else {
				return xaAirVOpArg1(fRef)
			}
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Drives AIR-H forward fact propagation in RPO order, joining predecessors, isolating catch handlers,
// and falling back to pre-catch immediate-dominator facts at loop headers. Value, parameter and fixnum facts join
// only predecessors whose edge is live (`live-m`), so a cascade of joins left with one live edge folds in one walk;
// reusable check results still intersect every CFG predecessor, as they must dominate until cfold drops dead edges.
// A single snapshot per block contains exit facts, checks, integer metadata and the optional pre-catch state.
// local
func xaAirOptHFactsRpoLoop(rpo any, blocks []any, predsM any, inEdgesM any, rpoNum any, idom any, lhPfacts any, exitM any, condM any, carcdrM any, subst any, blksM any, liveM any) any {
	if (rpo == nil) {
		return []any{subst, blksM}
	} else {
		b := alHead(rpo)
		blk := alVecRef(blocks, b)
		ba := func() any { if pairp(blk) { return alTail(blk) }; return nil }()
		bb := func() any { if pairp(ba) { return alTail(ba) }; return nil }()
		bname := func() any { if pairp(bb) { return alHead(bb) }; return nil }()
		bc := func() any { if pairp(bb) { return alTail(bb) }; return nil }()
		bparams0 := func() any { if pairp(bc) { return alHead(bc) }; return nil }()
		bd := func() any { if pairp(bc) { return alTail(bc) }; return nil }()
		insts := func() any { if pairp(bd) { return alHead(bd) }; return nil }()
		be := func() any { if pairp(bd) { return alTail(bd) }; return nil }()
		term0 := func() any { if pairp(be) { return alHead(be) }; return nil }()
		bf := func() any { if pairp(be) { return alTail(be) }; return nil }()
		battrs := func() any { if pairp(bf) { return alHead(bf) }; return nil }()
		lpm := func() any { if (lhPfacts == nil) { return nil }; return alGet(lhPfacts, b) }()
		ap := func() any { if ((lpm == nil) || (bparams0 == nil)) { return alCons(bparams0, nil) }; return xaAirOptHAttachParamFacts(bparams0, lpm, nil, nil) }()
		bparams := alHead(ap)
		pchg := alTail(ap)
		inEdges0 := alGet(inEdgesM, b)
		isHandler := alOr(
			xaAirOptHHasHandlerInEdgeP(inEdges0),
			func() any {
				return xaAirOptTagsHasP(battrs, "handler")
			},
		)
		rpreds := func() any { if ((b == 0) || alTruthy(isHandler)) { return nil }; return xaAirOptHRpreds(alGet(predsM, b), rpoNum) }()
		allDone := func() any { if (rpreds == nil) { return nil }; return xaAirOptHAllDoneP(rpreds, exitM) }()
		lpreds := func() any { if (alTruthy(allDone) && (alLen(liveM) > 0)) { return xaAirOptHLivePreds(rpreds, liveM, bname, nil) }; return rpreds }()
		deadP := alAnd(allDone, func() any { return (lpreds == nil) })
		fpreds := func() any {
			if (alTruthy(deadP) || alEq(lpreds, rpreds)) {
				return rpreds
			} else if (xaListLen(lpreds) == xaListLen(rpreds)) {
				return rpreds
			} else {
				return lpreds
			}
		}()
		inEdges := func() any { if alEq(fpreds, rpreds) { return inEdges0 }; return xaAirOptHLiveInEdges(inEdges0, liveM, bname, nil) }()
		inMeta := func() any {
			if ((b == 0) || alTruthy(isHandler)) {
				return alCons(xaAirOptPmapEmpty(), xaAirOptPmapEmpty())
			} else if (pairp(fpreds) && (alTail(fpreds) == nil) && alTruthy(allDone)) {
				pm := xaAirOptHExitField(exitM, alHead(fpreds), 2)
				if (pm == nil) {
					return alCons(xaAirOptPmapEmpty(), xaAirOptPmapEmpty())
				} else {
					return pm
				}
			} else if (pairp(fpreds) && alTruthy(allDone)) {
				pm0 := xaAirOptHExitField(exitM, alHead(fpreds), 2)
				if (pm0 == nil) {
					return alCons(xaAirOptPmapEmpty(), xaAirOptPmapEmpty())
				} else {
					return xaAirOptHInterPredsMeta(alTail(fpreds), exitM, pm0)
				}
			} else {
				return alCons(xaAirOptPmapEmpty(), xaAirOptPmapEmpty())
			}
		}()
		inRes := func() any {
			if (b == 0) {
				return alCons(xaAirOptHSeedParams(bparams, xaAirOptFmapEmpty()), xaAirOptFmapEmpty())
			} else if alTruthy(isHandler) {
				epf := xaAirOptHCollectInParamFacts(inEdges, bparams, exitM, map[any]any{}, nil)
				pfm := xaAirOptHApplyEdgePfacts(bparams, epf, xaAirOptFmapEmpty())
				return alCons(xaAirOptHSeedParams(bparams, pfm), xaAirOptFmapEmpty())
			} else if (pairp(fpreds) && (alTail(fpreds) == nil) && alTruthy(allDone)) {
				p := alHead(fpreds)
				pfm := xaAirOptHExitField(exitM, p, 0)
				pchk := func() any { if (alTail(rpreds) == nil) { return xaAirOptHExitField(exitM, p, 1) }; return xaAirOptHInterPredsChk(alTail(rpreds), exitM, xaAirOptHExitField(exitM, alHead(rpreds), 1)) }()
				pfm1 := xaAirOptHBranchEdgeFact(alVecRef(blocks, p), bname, condM, carcdrM, pfm)
				epf := func() any { if (bparams == nil) { return map[any]any{} }; return xaAirOptHCollectInParamFacts(inEdges, bparams, exitM, map[any]any{}, nil) }()
				pfm2 := func() any { if (bparams == nil) { return pfm1 }; return xaAirOptHApplyEdgePfacts(bparams, epf, pfm1) }()
				return alCons(func() any { if (bparams == nil) { return pfm2 }; return xaAirOptHSeedParams(bparams, pfm2) }(), pchk)
			} else if (pairp(fpreds) && alTruthy(allDone)) {
				p0 := alHead(fpreds)
				fm0 := xaAirOptHExitField(exitM, p0, 0)
				fm1 := xaAirOptHInterPredsFm(alTail(fpreds), exitM, fm0)
				ck1 := xaAirOptHInterPredsChk(alTail(rpreds), exitM, xaAirOptHExitField(exitM, alHead(rpreds), 1))
				epf := func() any { if (bparams == nil) { return map[any]any{} }; return xaAirOptHCollectInParamFacts(inEdges, bparams, exitM, map[any]any{}, nil) }()
				fm2 := func() any { if (bparams == nil) { return fm1 }; return xaAirOptHApplyEdgePfacts(bparams, epf, fm1) }()
				return alCons(func() any { if (bparams == nil) { return fm2 }; return xaAirOptHSeedParams(bparams, fm2) }(), ck1)
			} else {
				dh := xaSbGet(b, idom)
				dom := func() any { if (dh == nil) { return 0 }; return alTail(dh) }()
				snapshot := alGet(exitM, dom)
				fm1 := func() any { if (snapshot == nil) { return nil }; return alOr(alVecRef(snapshot, 3), func() any { return alVecRef(snapshot, 0) }) }()
				ck1 := func() any { if (snapshot == nil) { return nil }; return alOr(alVecRef(snapshot, 4), func() any { return alVecRef(snapshot, 1) }) }()
				fm0 := func() any { if (fm1 == nil) { return xaAirOptFmapEmpty() }; return fm1 }()
				ck0 := func() any { if (ck1 == nil) { return xaAirOptFmapEmpty() }; return ck1 }()
				return alCons(func() any { if (bparams == nil) { return fm0 }; return xaAirOptHSeedParams(bparams, fm0) }(), ck0)
			}
		}()
		ir := xaAirOptHFactsInsts(
			insts,
			0,
			alLen(insts),
			alHead(inRes),
			alTail(inRes),
			condM,
			carcdrM,
			alHead(inMeta),
			alTail(inMeta),
			subst,
			nil,
			nil,
			nil,
			nil,
			nil,
		)
		ninsts := alHead(ir)
		ir1 := alTail(ir)
		efm := alHead(ir1)
		ir2 := alTail(ir1)
		echk := alHead(ir2)
		ir3 := alTail(ir2)
		ncond := alHead(ir3)
		ir4 := alTail(ir3)
		ecint := alHead(ir4)
		ir5 := alTail(ir4)
		eshr1 := alHead(ir5)
		ir6 := alTail(ir5)
		nsubst := alHead(ir6)
		ir7 := alTail(ir6)
		ichg := alHead(ir7)
		ir8 := alTail(ir7)
		ir9 := alTail(ir8)
		ir10 := alTail(ir9)
		hasCe := alHead(ir10)
		ncarcdr := alHead(alTail(ir10))
		nterm := xaAirOptSubstTerm(term0, nsubst)
		bchg := alOr(pchg, func() any { return alOr(ichg, func() any { return (!(alEq(nterm, term0))) }) })
		nblksM := func() any { if alTruthy(bchg) { return alPut(blksM, b, xaAirMkBlk(b, bname, bparams, ninsts, nterm, battrs)) }; return blksM }()
		nlive := func() any {
			if alTruthy(deadP) {
				return alPut(liveM, b, alSym("none"))
			} else {
				ls := xaAirOptHDecidedSucc(nterm, ncond)
				if (ls == nil) {
					return liveM
				} else {
					return alPut(liveM, b, ls)
				}
			}
		}()
		return xaAirOptHFactsRpoLoop(
			alTail(rpo),
			blocks,
			predsM,
			inEdgesM,
			rpoNum,
			idom,
			lhPfacts,
			alPut(exitM, b, []any{
				efm,
				echk,
				alCons(ecint, eshr1),
				func() any { if alTruthy(hasCe) { return alHead(ir8) }; return nil }(),
				func() any { if alTruthy(hasCe) { return alHead(ir9) }; return nil }(),
			}),
			ncond,
			ncarcdr,
			nsubst,
			nblksM,
			nlive,
		)
	}
}

// Overlays a sparse map of modified blocks onto the original block vector to build the updated vector.
func xaAirOptHMergeBlks(blocks any, b any, nb any, blksM any, acc any) any {
	if (b >= nb) {
		return xaAirListToVec(reverse(acc))
	} else {
		nb1 := alGet(blksM, b)
		return xaAirOptHMergeBlks(
			blocks,
			alWrap((b + 1)),
			nb,
			blksM,
			alCons(func() any { if (nb1 == nil) { return alVecRef(blocks, b) }; return nb1 }(), acc),
		)
	}
}

// Builds succs, preds, and in-edges for AIR-H facts, skipping instruction scans when no handler block exists.
func xaAirOptHCfgLoop(blocks any, b any, nb any, blkidx any, hasHnd any, succsM any, predsM any, inEdgesM any) any {
	if (b >= nb) {
		return []any{succsM, predsM, inEdgesM}
	} else {
		blk := alVecRef(blocks, b)
		term := xaAirBlkTerm(blk)
		tedges := func() any { if (term == nil) { return nil }; return xaAirVTermEdgesLoop(xaAirTermArgs(term), blkidx, nil) }()
		alledges := func() any {
			if alTruthy(hasHnd) {
				insts := xaAirBlkInsts(blk)
				cres := xaAirVCatchEdgesInsts(insts, 0, alLen(insts), blkidx, nil, map[any]any{})
				return xaAppendFast(tedges, alHead(cres))
			} else {
				return tedges
			}
		}()
		succs := xaAirVEdgesToSuccs(alledges, nil)
		return xaAirOptHCfgLoop(
			blocks,
			alWrap((b + 1)),
			nb,
			blkidx,
			hasHnd,
			alPut(succsM, b, succs),
			xaAirVAddPreds(b, succs, predsM),
			xaAirVAddInEdges(b, alledges, inEdgesM),
		)
	}
}

// Checks in O(B) whether any reachable block has a backedge (predecessor with RPO rank >= block's rank).
func xaAirOptHAnyBackedgeP(rpo any, predsM any, rpoNum any) any {
	if (rpo == nil) {
		return nil
	} else {
		b := alHead(rpo)
		if alTruthy(xaAirOptHHasBackedgeP(alGet(predsM, b), xaAirOptRnGet(rpoNum, b), rpoNum)) {
			return true
		} else {
			return xaAirOptHAnyBackedgeP(alTail(rpo), predsM, rpoNum)
		}
	}
}

// Single-block AIR-H needs intra-block facts and substitutions but no predecessor or exit-state tables.
// local
func xaAirOptHFactsOne(blocks any) any {
	blk := alVecRef(blocks, 0)
	params := xaAirBlkParams(blk)
	insts := xaAirBlkInsts(blk)
	term := xaAirBlkTerm(blk)
	rr := alCons([]any{0}, alPut(map[any]any{}, 0, 0))
	ir := xaAirOptHFactsInsts(
		insts,
		0,
		alLen(insts),
		xaAirOptHSeedParams(params, xaAirOptFmapEmpty()),
		xaAirOptFmapEmpty(),
		map[any]any{},
		map[any]any{},
		xaAirOptPmapEmpty(),
		xaAirOptPmapEmpty(),
		map[any]any{},
		nil,
		nil,
		nil,
		nil,
		nil,
	)
	nt := xaAirOptSubstTerm(term, nth(6, ir))
	if (alTruthy(nth(7, ir)) || (!(alEq(term, nt)))) {
		return []any{
			[]any{xaAirMkBlk(0, xaAirBlkName(blk), params, alHead(ir), nt, xaAirBlkAttrs(blk))},
			true,
			rr,
		}
	} else {
		return []any{blocks, nil, rr}
	}
}

// Executes AIR-H fact propagation and guard elimination over a block vector and applies deferred substs.
// Builds CFG without scanning instructions when no handler exists and skips idom computation on acyclic CFGs.
func xaAirOptHFactsWithRpo(blocks any, blkidx any) any {
	nb := alLen(blocks)
	if (nb <= 0) {
		return []any{blocks, nil, nil}
	} else if (nb == 1) {
		return xaAirOptHFactsOne(blocks)
	} else {
		return xaAirOptHFactsMulti(blocks, blkidx, nb)
	}
}

// Propagate facts where multiple blocks can contribute incoming facts or exceptional edges.
// local
func xaAirOptHFactsMulti(blocks any, blkidx any, nb int64) any {
	hasHnd := xaAirOptHasHandlerP(blocks, 0, nb)
	hcfg := xaAirOptHCfgLoop(blocks, 0, nb, blkidx, hasHnd, map[any]any{}, map[any]any{}, map[any]any{})
	rpo := xaAirOptRpoDense(blocks, blkidx, hasHnd, nth(0, hcfg))
	rpoNum := xaAirOptRpoRank(rpo, nb)
	rpoPair := alCons(rpo, rpoNum)
	predsM := nth(1, hcfg)
	inEdgesM := nth(2, hcfg)
	hasLoop := xaAirOptHAnyBackedgeP(rpo, predsM, rpoNum)
	idom := func() any { if alTruthy(hasLoop) { return xaAirVComputeIdomLoop(rpo, predsM, alPut(map[any]any{}, 0, 0), xaAirOptRnMap(rpo, rpoNum)) }; return map[any]any{} }()
	lhs := func() any { if alTruthy(hasLoop) { return xaAirOptHFindLhBparams(rpo, blocks, predsM, inEdgesM, rpoNum, nil) }; return nil }()
	lhPfacts := func() any { if (lhs == nil) { return nil }; return xaAirOptHLhFixpoint(lhs, rpo, blocks, predsM, inEdgesM, rpoNum, idom, map[any]any{}, 3) }()
	allVis := (xaAirOptRnCount(rpoNum) == nb)
	res := xaAirOptHFactsRpoLoop(
		rpo,
		blocks,
		predsM,
		inEdgesM,
		func() any { if alTruthy(allVis) { return nil }; return rpoNum }(),
		idom,
		lhPfacts,
		map[any]any{},
		map[any]any{},
		map[any]any{},
		map[any]any{},
		map[any]any{},
		map[any]any{},
	)
	subst := nth(0, res)
	blksM := nth(1, res)
	changed := (alLen(blksM) > 0)
	hasSubst := (alLen(subst) > 0)
	if (alTruthy(changed) || alTruthy(hasSubst)) {
		next := func() any { if alTruthy(changed) { return xaAirOptHMergeBlks(blocks, 0, nb, blksM, nil) }; return blocks }()
		return []any{
			func() any { if ((!alTruthy(hasSubst)) || alTruthy(allVis)) { return next }; return xaAirOptApplySubstBlks(next, 0, nb, subst, nil) }(),
			true,
			rpoPair,
		}
	} else {
		return []any{blocks, nil, rpoPair}
	}
}

// Runs AIR-H fact propagation over raw block arrays and returns `(blocks . changed-p)`.
func xaAirOptHFactsCore(blocks any, blkidx any) any {
	r := xaAirOptHFactsWithRpo(blocks, blkidx)
	return alCons(nth(0, r), nth(1, r))
}

// Standalone AIR-H fact-propagation and redundant-check elimination pass on a function.
func xaAirOptHFacts(fn any) any {
	r := xaAirOptHFactsCore(xaAirFnBlocks(fn), xaAirFnBlkidx(fn))
	if (alTail(r) == nil) {
		return fn
	} else {
		return xaAirOptRebuildFn(fn, alHead(r))
	}
}

// H-level Constant Folding & Branch Simplification
// Resolves an AIR-H operand to a tagged constant (nil, case-folded sym, or 61-bit fix) from immediates or cval-m.
func xaAirOptHResolveCval(opnd any, cvalM any) any {
	if (!pairp(opnd)) {
		return nil
	} else {
		tag := alHead(opnd)
		if alEq(tag, alSym("imm-nil")) {
			return alCons(nil, nil)
		} else if alEq(tag, alSym("imm-t")) {
			return alCons(alSym("sym"), "t")
		} else if alEq(tag, alSym("imm-sym")) {
			return alCons(alSym("sym"), stringDowncase(alStr(nth(1, opnd))))
		} else if alEq(tag, alSym("imm-i")) {
			n := nth(1, opnd)
			if alTruthy(xaAirLFixnumFits(n)) {
				return alCons(alSym("fix"), n)
			} else {
				return nil
			}
		} else if alEq(tag, alSym("var")) {
			return alGet(cvalM, nth(1, opnd))
		} else if alEq(tag, alSym("imm-data")) {
			literals := alGet(cvalM, alSym("literal-vecs"))
			v := func() any { if (literals == nil) { return nil }; return alGet(literals, alStr(nth(1, opnd))) }()
			if (v == nil) {
				return nil
			} else {
				return alCons(alSym("vec"), v)
			}
		} else {
			return nil
		}
	}
}

// Evaluates h.eq statically for identical SSA vars or resolved constants (folding t with sym t, case-insensitive).
func xaAirOptHEvalEq(aOp any, bOp any, cvalM any) any {
	if (alEq(xaAirVOpTag(aOp), alSym("var")) &&
		alEq(xaAirVOpTag(bOp), alSym("var")) &&
		alEqual(xaAirVOpArg1(aOp), xaAirVOpArg1(bOp))) {
		return alCons(true, true)
	} else {
		ca := xaAirOptHResolveCval(aOp, cvalM)
		cb := xaAirOptHResolveCval(bOp, cvalM)
		if ((ca == nil) || (cb == nil)) {
			return nil
		} else {
			ta := alHead(ca)
			tb := alHead(cb)
			if (!(alEq(ta, tb))) {
				return alCons(true, nil)
			} else if (alEq(ta, nil) || alEq(ta, true)) {
				return alCons(true, true)
			} else if alEq(ta, alSym("sym")) {
				return alCons(true, alEqual(alTail(ca), alTail(cb)))
			} else if alEq(ta, alSym("fix")) {
				return alCons(true, (alTail(ca) == alTail(cb)))
			} else {
				return nil
			}
		}
	}
}

// Constant-folds wrapping fixnum binary ops (h.fx.*), leaving division or modulo by zero unfolded.
func xaAirOptHEvalFxBin(opstr any, a any, b any) any {
	if alEqual(opstr, "h.fx.add") {
		return alCons(true, alWrap((a + b)))
	} else if alEqual(opstr, "h.fx.sub") {
		return alCons(true, alWrap((a - b)))
	} else if alEqual(opstr, "h.fx.mul") {
		return alCons(true, alWrap((a * b)))
	} else if alEqual(opstr, "h.fx.and") {
		return alCons(true, (a & b))
	} else if alEqual(opstr, "h.fx.or") {
		return alCons(true, (a | b))
	} else if alEqual(opstr, "h.fx.xor") {
		return alCons(true, (a ^ b))
	} else if alEqual(opstr, "h.fx.shl") {
		return alCons(true, alWrap(alShl(a, b)))
	} else if alEqual(opstr, "h.fx.shr") {
		return alCons(true, alShr(a, b))
	} else if (alEqual(opstr, "h.fx.div") && (!(b == 0))) {
		return alCons(true, alWrap(alDiv(a, b)))
	} else if (alEqual(opstr, "h.fx.mod") && (!(b == 0))) {
		return alCons(true, alMod(a, b))
	} else {
		return nil
	}
}

// Constant-folds fixnum and generic numeric comparisons on two known fixnums.
func xaAirOptHEvalFxCmp(opstr any, a any, b any) any {
	if (alEqual(opstr, "h.fx.eq") || alEqual(opstr, "h.num.eq")) {
		return alCons(true, (a == b))
	} else if (alEqual(opstr, "h.fx.lt") || alEqual(opstr, "h.lt")) {
		return alCons(true, (a < b))
	} else if (alEqual(opstr, "h.fx.le") || alEqual(opstr, "h.le")) {
		return alCons(true, (a <= b))
	} else if (alEqual(opstr, "h.fx.gt") || alEqual(opstr, "h.gt")) {
		return alCons(true, (a > b))
	} else if (alEqual(opstr, "h.fx.ge") || alEqual(opstr, "h.ge")) {
		return alCons(true, (a >= b))
	} else {
		return nil
	}
}

// Constant-folds generic h.add/h.sub/h.mul on two fixnums only when the exact result fits in 61 bits
// so BigInt-promoting arithmetic is never mis-folded.
func xaAirOptHEvalGenArith(opstr any, a any, b any) any {
	r := func() any {
		if alEqual(opstr, "h.add") {
			return (a + b)
		} else if alEqual(opstr, "h.sub") {
			return (a - b)
		} else if alEqual(opstr, "h.mul") {
			return (a * b)
		} else {
			return nil
		}
	}()
	if (numberp(r) && alTruthy(xaAirLFixnumFits(r))) {
		return alCons(true, r)
	} else {
		return nil
	}
}

// Evaluates safe scalar projections of a boxed static vector, preserving errors on other operands.
func xaAirOptHCfoldVecRead(op any, args any, cvalM any) any {
	a := xaAirOptHResolveCval(alHead(args), cvalM)
	if (!(alEq(alHead(a), alSym("vec")))) {
		return nil
	} else {
		v := alTail(a)
		n := alLen(v)
		if alEqual(op, "h.vec.len") {
			return alCons(alSym("fix"), n)
		} else {
			idx := xaAirOptHResolveCval(nth(1, args), cvalM)
			i := alTail(idx)
			if (alEq(alHead(idx), alSym("fix")) && (i >= 0) && (i < n)) {
				e := alVecRef(v, i)
				if (numberp(e) && (!f64p(e)) && alTruthy(xaAirLFixnumFits(e))) {
					return alCons(alSym("fix"), e)
				} else {
					return nil
				}
			} else {
				return nil
			}
		}
	}
}

// Intra-block AIR-H constant folding for immutable vector reads, predicates, and scalar arithmetic.
func xaAirOptHCfoldInsts(insts any, i any, n any, cvalM any, cb1M any, acc any, chg any) any {
	if (i >= n) {
		return []any{
			func() any { if alTruthy(chg) { return xaAirListToVec(reverse(acc)) }; return insts }(),
			cvalM,
			cb1M,
			chg,
		}
	} else {
		ins := alVecRef(insts, i)
		ia := func() any { if pairp(ins) { return alTail(ins) }; return nil }()
		dsts := func() any { if pairp(ia) { return alHead(ia) }; return nil }()
		ib := func() any { if pairp(ia) { return alTail(ia) }; return nil }()
		op := func() any { if pairp(ib) { return alHead(ib) }; return nil }()
		ic := func() any { if pairp(ib) { return alTail(ib) }; return nil }()
		args := func() any { if pairp(ic) { return alHead(ic) }; return nil }()
		id := func() any { if pairp(ic) { return alTail(ic) }; return nil }()
		facts := func() any { if pairp(id) { return alHead(id) }; return nil }()
		ie := func() any { if pairp(id) { return alTail(id) }; return nil }()
		src := func() any { if pairp(ie) { return alHead(ie) }; return nil }()
		ig := func() any { if pairp(ie) { return alTail(ie) }; return nil }()
		attrs := func() any { if pairp(ig) { return alHead(ig) }; return nil }()
		opstr := func() any { if stringp(op) { return op }; return alStr(op) }()
		d0 := func() any { if pairp(dsts) { return xaAirVDstName(alHead(dsts)) }; return nil }()
		if (alEqual(opstr, "h.const") && stringp(d0) && pairp(args)) {
			cv := xaAirOptHResolveCval(nth(0, args), cvalM)
			return xaAirOptHCfoldInsts(
				insts,
				alWrap((i + 1)),
				n,
				func() any { if (cv == nil) { return cvalM }; return alPut(cvalM, d0, cv) }(),
				cb1M,
				alCons(ins, acc),
				chg,
			)
		} else if (alEqual(opstr, "h.refine") && stringp(d0) && pairp(args)) {
			cv := xaAirOptHResolveCval(alHead(args), cvalM)
			return xaAirOptHCfoldInsts(
				insts,
				alWrap((i + 1)),
				n,
				func() any { if alEq(alHead(cv), alSym("vec")) { return alPut(cvalM, d0, cv) }; return cvalM }(),
				cb1M,
				alCons(ins, acc),
				chg,
			)
		} else if (stringp(d0) && pairp(args) && (alEqual(opstr, "h.vec.len") || alEqual(opstr, "h.vec.ref"))) {
			cv := xaAirOptHCfoldVecRead(opstr, args, cvalM)
			if (cv == nil) {
				return xaAirOptHCfoldInsts(insts, alWrap((i + 1)), n, cvalM, cb1M, alCons(ins, acc), chg)
			} else {
				ni := xaAirMkInst(dsts, "h.const", []any{[]any{alSym("imm-i"), alTail(cv)}}, []any{"fix"}, src, nil)
				return xaAirOptHCfoldInsts(
					insts,
					alWrap((i + 1)),
					n,
					alPut(cvalM, d0, cv),
					cb1M,
					alCons(ni, acc),
					true,
				)
			}
		} else if (alEqual(opstr, "h.is") &&
			stringp(d0) &&
			pairp(args) &&
			alEq(xaAirVOpTag(alHead(args)), alSym("imm-kind")) &&
			alEqual(xaAirVOpArg1(alHead(args)), "vec") &&
			alEq(alHead(xaAirOptHResolveCval(nth(1, args), cvalM)), alSym("vec"))) {
			ni := xaAirOptHB1FoldInst(dsts, src, attrs, true)
			return xaAirOptHCfoldInsts(
				insts,
				alWrap((i + 1)),
				n,
				cvalM,
				alPut(cb1M, d0, alSym("true")),
				alCons(ni, acc),
				true,
			)
		} else if (alEqual(opstr, "h.null?") && stringp(d0) && pairp(args)) {
			ca := xaAirOptHResolveCval(nth(0, args), cvalM)
			if (ca == nil) {
				return xaAirOptHCfoldInsts(insts, alWrap((i + 1)), n, cvalM, cb1M, alCons(ins, acc), chg)
			} else {
				truth := alEq(alHead(ca), nil)
				nins := xaAirOptHB1FoldInst(dsts, src, attrs, truth)
				return xaAirOptHCfoldInsts(
					insts,
					alWrap((i + 1)),
					n,
					cvalM,
					alPut(cb1M, d0, func() any { if alTruthy(truth) { return alSym("true") }; return alSym("false") }()),
					alCons(nins, acc),
					true,
				)
			}
		} else if ((alEqual(opstr, "h.eq") || alEqual(opstr, "h.ne")) &&
			stringp(d0) &&
			pairp(args) &&
			pairp(alTail(args))) {
			er := xaAirOptHEvalEq(nth(0, args), nth(1, args), cvalM)
			if (er == nil) {
				return xaAirOptHCfoldInsts(insts, alWrap((i + 1)), n, cvalM, cb1M, alCons(ins, acc), chg)
			} else {
				truth := func() any { if alEqual(opstr, "h.eq") { return alTail(er) }; return (!alTruthy(alTail(er))) }()
				nins := xaAirOptHB1FoldInst(dsts, src, attrs, truth)
				return xaAirOptHCfoldInsts(
					insts,
					alWrap((i + 1)),
					n,
					cvalM,
					alPut(cb1M, d0, func() any { if alTruthy(truth) { return alSym("true") }; return alSym("false") }()),
					alCons(nins, acc),
					true,
				)
			}
		} else if (stringp(d0) && pairp(args) && pairp(alTail(args))) {
			ca := xaAirOptHResolveCval(nth(0, args), cvalM)
			if ((!(ca == nil)) && alEq(alHead(ca), alSym("fix"))) {
				cb := xaAirOptHResolveCval(nth(1, args), cvalM)
				if ((!(cb == nil)) && alEq(alHead(cb), alSym("fix"))) {
					av := alTail(ca)
					bv := alTail(cb)
					fxr := xaAirOptHEvalFxBin(opstr, av, bv)
					gar := func() any { if (fxr == nil) { return xaAirOptHEvalGenArith(opstr, av, bv) }; return fxr }()
					if (!(gar == nil)) {
						rv := xaAirOptFxWrap(alTail(gar))
						nf := xaAirOptFactsAdd(xaAirOptFactsDelUnique(facts), "fix")
						nins := xaAirMkInst(dsts, "h.const", []any{[]any{alSym("imm-i"), rv}}, nf, src, attrs)
						return xaAirOptHCfoldInsts(
							insts,
							alWrap((i + 1)),
							n,
							alPut(cvalM, d0, alCons(alSym("fix"), rv)),
							cb1M,
							alCons(nins, acc),
							true,
						)
					} else {
						cmpr := xaAirOptHEvalFxCmp(opstr, av, bv)
						if (cmpr == nil) {
							return xaAirOptHCfoldInsts(insts, alWrap((i + 1)), n, cvalM, cb1M, alCons(ins, acc), chg)
						} else {
							truth := alTail(cmpr)
							nins := xaAirOptHB1FoldInst(dsts, src, attrs, truth)
							return xaAirOptHCfoldInsts(
								insts,
								alWrap((i + 1)),
								n,
								cvalM,
								alPut(cb1M, d0, func() any { if alTruthy(truth) { return alSym("true") }; return alSym("false") }()),
								alCons(nins, acc),
								true,
							)
						}
					}
				} else {
					return xaAirOptHCfoldInsts(insts, alWrap((i + 1)), n, cvalM, cb1M, alCons(ins, acc), chg)
				}
			} else {
				return xaAirOptHCfoldInsts(insts, alWrap((i + 1)), n, cvalM, cb1M, alCons(ins, acc), chg)
			}
		} else {
			return xaAirOptHCfoldInsts(insts, alWrap((i + 1)), n, cvalM, cb1M, alCons(ins, acc), chg)
		}
	}
}

// Strips "unique" and "young" ownership facts when folding a defining instruction into a constant.
func xaAirOptFactsDelUnique(facts any) any {
	return xaAirOptAttrsDelLoop(xaAirOptAttrsDelLoop(facts, "unique", nil), "young", nil)
}

// Rewrites a conditional br terminator into an unconditional jump when its b1 condition is statically known.
func xaAirOptCfoldTerm(term any, cb1M any) any {
	if ((!(term == nil)) && alEqual(alStr(xaAirTermOp(term)), "br")) {
		args := xaAirTermArgs(term)
		cOp := nth(0, args)
		if alEq(xaAirVOpTag(cOp), alSym("var")) {
			cv := alGet(cb1M, xaAirVOpArg1(cOp))
			if (cv == nil) {
				return term
			} else {
				tgt := func() any { if alEq(cv, alSym("true")) { return nth(1, args) }; return nth(2, args) }()
				return xaAirMkTerm("jump", []any{tgt}, xaAirTermSrc(term), xaAirTermAttrs(term))
			}
		} else {
			return term
		}
	} else {
		return term
	}
}

// Runs AIR-H constant folding and branch simplification across blocks in RPO order.
func xaAirOptHCfoldRpoLoop(rpo any, blocks any, cvalM any, cb1M any, blksM any) any {
	if (rpo == nil) {
		return blksM
	} else {
		b := alHead(rpo)
		blk := alVecRef(blocks, b)
		insts := xaAirBlkInsts(blk)
		ir := xaAirOptHCfoldInsts(insts, 0, alLen(insts), cvalM, cb1M, nil, nil)
		ncval := nth(1, ir)
		ncb1 := nth(2, ir)
		ichg := nth(3, ir)
		term0 := xaAirBlkTerm(blk)
		nterm := xaAirOptCfoldTerm(term0, ncb1)
		bchg := alOr(ichg, func() any { return (!(alEq(nterm, term0))) })
		nblksM := func() any { if alTruthy(bchg) { return alPut(blksM, b, xaAirMkBlk(b, xaAirBlkName(blk), xaAirBlkParams(blk), nth(0, ir), nterm, xaAirBlkAttrs(blk))) }; return blksM }()
		return xaAirOptHCfoldRpoLoop(alTail(rpo), blocks, ncval, ncb1, nblksM)
	}
}

// Executes AIR-H constant folding and branch simplification on a block vector and merges modified blocks.
func xaAirOptHCfoldWithRpo(blocks any, blkidx any, rpoOpt any, literals any) any {
	nb := alLen(blocks)
	if (nb <= 0) {
		return alCons(blocks, nil)
	} else {
		rpo := func() any {
			if (nb == 1) {
				return []any{0}
			} else if (!(rpoOpt == nil)) {
				return rpoOpt
			} else {
				return alHead(xaAirOptBlksRpo(blocks, blkidx))
			}
		}()
		cvals := func() any { if (literals == nil) { return map[any]any{} }; return alPut(map[any]any{}, alSym("literal-vecs"), literals) }()
		blksM := xaAirOptHCfoldRpoLoop(rpo, blocks, cvals, map[any]any{}, map[any]any{})
		if (alLen(blksM) == 0) {
			return alCons(blocks, nil)
		} else {
			return alCons(xaAirOptHMergeBlks(blocks, 0, nb, blksM, nil), true)
		}
	}
}

// Runs AIR-H constant folding and branch simplification without a cached RPO, returning `(blocks . changed-p)`.
func xaAirOptHCfoldCore(blocks any, blkidx any) any {
	return xaAirOptHCfoldWithRpo(blocks, blkidx, nil, nil)
}

// Standalone AIR-H constant-folding and branch-simplification pass on a function.
func xaAirOptHCfold(fn any) any {
	r := xaAirOptHCfoldCore(xaAirFnBlocks(fn), xaAirFnBlkidx(fn))
	if (alTail(r) == nil) {
		return fn
	} else {
		return xaAirOptRebuildFn(fn, alHead(r))
	}
}

// Single-pass reverse-RPO use-count DCE (max 2 passes if loop-carried; reuses updated uses-m)
func xaAirOptDceRpoLoopU(blocks any, revRpo any, usesM any, remIters any, anyChanged any) any {
	if (remIters <= 0) {
		return alCons(blocks, anyChanged)
	} else {
		nb := alLen(blocks)
		res := xaAirOptDceRevRpoBlks(revRpo, blocks, usesM, map[any]any{}, nil)
		blksM := nth(0, res)
		uses1 := nth(1, res)
		chg := nth(2, res)
		if (chg == nil) {
			return alCons(blocks, anyChanged)
		} else {
			nblocks := xaAirOptHMergeBlks(blocks, 0, nb, blksM, nil)
			if ((nb <= 1) || (remIters <= 1)) {
				return alCons(nblocks, true)
			} else {
				return xaAirOptDceRpoLoopU(nblocks, revRpo, uses1, alWrap((remIters - 1)), true)
			}
		}
	}
}

// Counts initial uses and runs the bounded reverse-RPO DCE fixpoint loop.
func xaAirOptDceRpoLoop(blocks any, revRpo any, remIters any, anyChanged any) any {
	if (remIters <= 0) {
		return alCons(blocks, anyChanged)
	} else {
		usesM := xaAirOptCountUsesBlks(blocks, 0, alLen(blocks), map[any]any{})
		return xaAirOptDceRpoLoopU(blocks, revRpo, usesM, remIters, anyChanged)
	}
}

// Runs single-pass reverse-RPO effect-safe DCE (in SSA every def dominates its uses so one reverse-RPO sweep
// with incremental use-count decrements collapses all dead instruction chains) reusing an optional RPO order.
func xaAirOptDceWithRpo(blocks any, blkidx any, rpoOpt any) any {
	nb := alLen(blocks)
	if (nb <= 0) {
		return alCons(blocks, nil)
	} else {
		revRpo := func() any {
			if (nb == 1) {
				return []any{0}
			} else if (!(rpoOpt == nil)) {
				return reverse(rpoOpt)
			} else {
				return reverse(alHead(xaAirOptBlksRpo(blocks, blkidx)))
			}
		}()
		dr := xaAirOptDceRpoLoop(blocks, revRpo, 1, nil)
		if (alTail(dr) == nil) {
			return alCons(blocks, nil)
		} else {
			return alCons(alHead(dr), true)
		}
	}
}

// Mark operands of a retained instruction or terminator in the reverse-SSA sweep. The set is local to this sweep.
// local
// !unique: live: !map, -> !map
func xaAirOptDceLiveOps(wl any, live map[any]any) map[any]any {
	if (wl == nil) {
		return live
	} else {
		op := alHead(wl)
		rem := alTail(wl)
		if (!pairp(op)) {
			return xaAirOptDceLiveOps(rem, live)
		} else {
			tag := alHead(op)
			if alEq(tag, alSym("var")) {
				return xaAirOptDceLiveOps(rem, alPut(live, alHead(alTail(op)), 1))
			} else if alEq(tag, alSym("blk-ref")) {
				args := nth(2, op)
				return xaAirOptDceLiveOps(
					func() any { if (rem == nil) { return args }; return xaRevPrepend(args, rem) }(),
					live,
				)
			} else if alEq(tag, alSym("sw-arm")) {
				bref := nth(2, op)
				if (pairp(bref) && alEq(alHead(bref), alSym("blk-ref"))) {
					args := nth(2, bref)
					return xaAirOptDceLiveOps(
						func() any { if (rem == nil) { return args }; return xaRevPrepend(args, rem) }(),
						live,
					)
				} else {
					return xaAirOptDceLiveOps(rem, live)
				}
			} else {
				return xaAirOptDceLiveOps(rem, live)
			}
		}
	}
}

// Sweep one block backwards, retaining a unique mark set across both instructions and block boundaries.
// In reverse RPO of reachable SSA, all uses of a result have already been seen at its def, including edge arguments.
// local
// !unique: live: !map
func xaAirOptDceLiveSweep(blocks any, todo any, live map[any]any, edits any, b any, insts any, i any, acc any, changed any, dstTail any) any {
	if (i >= 0) {
		ins := alVecRef(insts, i)
		first := alEq(dstTail, alSym("start"))
		ia := func() any { if pairp(ins) { return alTail(ins) }; return nil }()
		dsts := func() any { if alTruthy(first) { return func() any { if pairp(ia) { return alHead(ia) }; return nil }() }; return dstTail }()
		unused := (pairp(dsts) && (!(alHas(live, alHead(alHead(dsts))))))
		if (alTruthy(unused) && pairp(alTail(dsts))) {
			return xaAirOptDceLiveSweep(blocks, todo, live, edits, b, insts, i, acc, changed, alTail(dsts))
		} else if (alTruthy(unused) && alTruthy(xaAirOptDceDeadEffectsP(ins, first))) {
			return xaAirOptDceLiveSweep(
				blocks,
				todo,
				live,
				edits,
				b,
				insts,
				alWrap((i - 1)),
				func() any { if alTruthy(changed) { return acc }; return xaAirOptDceCopySuffix(insts, alWrap((i + 1)), alWrap((alLen(insts) - 1)), nil) }(),
				true,
				alSym("start"),
			)
		} else {
			ib := func() any { if pairp(ia) { return alTail(ia) }; return nil }()
			ic := func() any { if pairp(ib) { return alTail(ib) }; return nil }()
			return xaAirOptDceLiveSweep(
				blocks,
				todo,
				xaAirOptDceLiveOps(func() any { if pairp(ic) { return alHead(ic) }; return nil }(), live),
				edits,
				b,
				insts,
				alWrap((i - 1)),
				func() any { if alTruthy(changed) { return alCons(ins, acc) }; return nil }(),
				changed,
				alSym("start"),
			)
		}
	} else {
		nextEdits := func() any {
			if alTruthy(changed) {
				blk := alVecRef(blocks, b)
				ba := func() any { if pairp(blk) { return alTail(blk) }; return nil }()
				bb := func() any { if pairp(ba) { return alTail(ba) }; return nil }()
				bc := func() any { if pairp(bb) { return alTail(bb) }; return nil }()
				bd := func() any { if pairp(bc) { return alTail(bc) }; return nil }()
				be := func() any { if pairp(bd) { return alTail(bd) }; return nil }()
				bf := func() any { if pairp(be) { return alTail(be) }; return nil }()
				return alPut(edits, b, xaAirMkBlk(
					func() any { if pairp(ba) { return alHead(ba) }; return nil }(),
					func() any { if pairp(bb) { return alHead(bb) }; return nil }(),
					func() any { if pairp(bc) { return alHead(bc) }; return nil }(),
					xaAirListToVec(acc),
					func() any { if pairp(be) { return alHead(be) }; return nil }(),
					func() any { if pairp(bf) { return alHead(bf) }; return nil }(),
				))
			} else {
				return edits
			}
		}()
		if (todo == nil) {
			if (alLen(nextEdits) == 0) {
				return alCons(blocks, nil)
			} else {
				return alCons(xaAirOptHMergeBlks(blocks, 0, alLen(blocks), nextEdits, nil), true)
			}
		} else {
			nextB := alHead(todo)
			blk := alVecRef(blocks, nextB)
			ba := func() any { if pairp(blk) { return alTail(blk) }; return nil }()
			bb := func() any { if pairp(ba) { return alTail(ba) }; return nil }()
			bc := func() any { if pairp(bb) { return alTail(bb) }; return nil }()
			bd := func() any { if pairp(bc) { return alTail(bc) }; return nil }()
			nextInsts := func() any { if pairp(bd) { return alHead(bd) }; return nil }()
			be := func() any { if pairp(bd) { return alTail(bd) }; return nil }()
			term := func() any { if pairp(be) { return alHead(be) }; return nil }()
			return xaAirOptDceLiveSweep(
				blocks,
				alTail(todo),
				func() any { if (term == nil) { return live }; return xaAirOptDceLiveOps(xaAirTermArgs(term), live) }(),
				nextEdits,
				nextB,
				nextInsts,
				alWrap((alLen(nextInsts) - 1)),
				nil,
				nil,
				alSym("start"),
			)
		}
	}
}

// Start the reverse SSA sweep with no open block and a private mark set.
// local
func xaAirOptDceLiveBlks(revRpo any, blocks any) any {
	return xaAirOptDceLiveSweep(
		blocks,
		revRpo,
		map[any]any{},
		map[any]any{},
		-1,
		nil,
		-1,
		nil,
		nil,
		alSym("start"),
	)
}

// DCE after unreachable pruning. Keep use-count semantics on exceptional CFGs, or if no full RPO is available.
// local
func xaAirOptDceAfterPrune(pr any, exceptional any) any {
	blocks := nth(0, pr)
	nb := alLen(blocks)
	rpo := nth(3, pr)
	if ((!alTruthy(exceptional)) && (nb == 1)) {
		return xaAirOptDceLiveBlks([]any{0}, blocks)
	} else if ((!alTruthy(exceptional)) && pairp(rpo) && (xaListLen(rpo) == nb)) {
		return xaAirOptDceLiveBlks(reverse(rpo), blocks)
	} else {
		return xaAirOptDceWithRpo(blocks, nth(1, pr), rpo)
	}
}

// Runs reverse-RPO effect-safe DCE without a cached RPO, returning `(blocks . changed-p)`.
func xaAirOptDceCore(blocks any, blkidx any) any {
	return xaAirOptDceWithRpo(blocks, blkidx, nil)
}

// Standalone reverse-RPO effect-safe DCE pass on an AIR function, rebuilding metadata if modified.
func xaAirOptDceFn(fn any) any {
	dr := xaAirOptDceCore(xaAirFnBlocks(fn), xaAirFnBlkidx(fn))
	if (alTail(dr) == nil) {
		return fn
	} else {
		return xaAirOptRebuildFn(fn, alHead(dr))
	}
}

// H-level DCE & unreachable block pruning
// Prunes CFG-unreachable blocks and runs reverse-RPO effect-safe DCE on an AIR-H function.
func xaAirOptHDce(fn any) any {
	return xaAirOptDceFn(xaAirOptPruneUnreachable(fn))
}

// Bounded Leaf Inliner at AIR-H
// Rejects AIR-H candidates with instrumentation, a special entry ABI, or dynamic return arity.
func xaAirOptHInlineFnForbiddenAttrP(fn any) any {
	attrs := xaAirFnAttrs(fn)
	return alOr(
		xaAirVHasAttrP(attrs, "noinline"),
		func() any {
			return alOr(
				xaAirVHasAttrP(attrs, "entry"),
				func() any {
					return alOr(
						xaAirVHasAttrP(attrs, "noguard"),
						func() any {
							return alOr(
								xaAirVHasAttrP(attrs, "prof-fid"),
								func() any {
									return alOr(
										xaAirVHasAttrP(attrs, "trace"),
										func() any {
											return alOr(
												xaAirVHasAttrP(attrs, "noreturn"),
												func() any {
													return xaAirVHasAttrP(attrs, "var-results")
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

// Checks whether any destination SSA value carries the "unique" FBIP ownership fact (blocking inlining).
func xaAirOptHInlineDstsUniqueP(dsts any, valtbl any) any {
	if (dsts == nil) {
		return nil
	} else if alTruthy(xaAirVHasFactP(xaAirVValFacts(xaAirVDstName(alHead(dsts)), valtbl), "unique")) {
		return true
	} else {
		return xaAirOptHInlineDstsUniqueP(alTail(dsts), valtbl)
	}
}

// Verifies that none of a candidate callee's parameters carry "unique" ownership facts.
func xaAirOptHInlineParamsOkP(params any, valtbl any) any {
	if (params == nil) {
		return true
	} else {
		p := alHead(params)
		nm := xaAirVParamName(p)
		if (alTruthy(xaAirVHasFactP(xaAirVParamFacts(p), "unique")) ||
			alTruthy(xaAirVHasFactP(xaAirVValFacts(nm, valtbl), "unique"))) {
			return nil
		} else {
			return xaAirOptHInlineParamsOkP(alTail(params), valtbl)
		}
	}
}

// Ensures every imm-data operand in a candidate callee references immutable data, including boxed vector literals.
func xaAirOptHInlineDataOkP(args any, dataKinds any) any {
	if (args == nil) {
		return true
	} else {
		a := alHead(args)
		if alEq(xaAirVOpTag(a), alSym("imm-data")) {
			dk := alGet(dataKinds, alStr(xaAirVOpArg1(a)))
			if (alEqual(dk, "string") || alEqual(dk, "symbol") || alEqual(dk, "bigint") || alEqual(dk, "vec")) {
				return xaAirOptHInlineDataOkP(alTail(args), dataKinds)
			} else {
				return nil
			}
		} else {
			return xaAirOptHInlineDataOkP(alTail(args), dataKinds)
		}
	}
}

// Checks whether an instruction is safe to clone during AIR-H inlining: no calls, scoping/closure/case/low-level ops,
// consuming ops, unique facts, disallowed op flags, or mutable data references. `h.refine` is allowed only in
// multi-block DAG callees (`allow-refine-p`) and only when its input is a `val`-typed `'var` (so `bind-params`
// always preserves `'var` invariants after parameter substitution).
func xaAirOptHInlineInstOkP(ins any, valtbl any, dataKinds any, allowRefineP any) any {
	op := xaAirInstOp(ins)
	opstr := alStr(op)
	info := xaAirOpInfo(op)
	if (info == nil) {
		return nil
	} else {
		flags := xaAirVOpFlags(info)
		if alTruthy(xaAirVAnyCallOpP(opstr)) {
			return nil
		} else if alEqual(opstr, "h.refine") {
			args := xaAirInstArgs(ins)
			a0 := func() any { if pairp(args) { return alHead(args) }; return nil }()
			ty0 := func() any { if ((!(a0 == nil)) && alEq(xaAirVOpTag(a0), alSym("var"))) { return xaAirVOpType(a0, valtbl) }; return nil }()
			return alAnd(
				allowRefineP,
				func() any {
					return ((!(ty0 == nil)) &&
						alEqual(alStr(ty0), "val") &&
						(!(alTruthy(xaAirVHasFactP(xaAirInstFacts(ins), "unique")))) &&
						(!(alTruthy(xaAirOptHInlineDstsUniqueP(xaAirInstDsts(ins), valtbl)))))
				},
			)
		} else if (alEqual(opstr, "h.catch.enter") ||
			alEqual(opstr, "h.catch.exit") ||
			alEqual(opstr, "h.arena.enter") ||
			alEqual(opstr, "h.arena.exit") ||
			alEqual(opstr, "h.clo.new") ||
			alEqual(opstr, "h.case") ||
			alEqual(opstr, "l.alloca") ||
			alEqual(opstr, "l.clo.self") ||
			alEqual(opstr, "l.sys") ||
			alEqual(opstr, "l.tc.load") ||
			alEqual(opstr, "l.tc.store")) {
			return nil
		} else if (!((flags & 1510) == 0)) {
			return nil
		} else if alTruthy(xaAirVIsConsumingP(ins)) {
			return nil
		} else if alTruthy(xaAirVHasFactP(xaAirInstFacts(ins), "unique")) {
			return nil
		} else if alTruthy(xaAirOptHInlineDstsUniqueP(xaAirInstDsts(ins), valtbl)) {
			return nil
		} else if (!(alTruthy(xaAirOptHInlineDataOkP(xaAirInstArgs(ins), dataKinds)))) {
			return nil
		} else {
			return true
		}
	}
}

// Verifies that every instruction in a candidate callee block passes AIR-H inline safety checks.
func xaAirOptHInlineInstsOkP(insts any, i any, n any, valtbl any, dataKinds any, allowRefineP any) any {
	if (i >= n) {
		return true
	} else if (!(alTruthy(xaAirOptHInlineInstOkP(alVecRef(insts, i), valtbl, dataKinds, allowRefineP)))) {
		return nil
	} else {
		return xaAirOptHInlineInstsOkP(insts, alWrap((i + 1)), n, valtbl, dataKinds, allowRefineP)
	}
}

// Validates a candidate callee terminator: arity-matching ret, or jump/br/switch when multi-block inlining is enabled.
func xaAirOptHInlineTermOkP(term any, nrets any, dataKinds any, allowCtrlP any) any {
	if (term == nil) {
		return nil
	} else {
		opstr := alStr(xaAirTermOp(term))
		targs := xaAirTermArgs(term)
		return alAnd(
			xaAirOptHInlineDataOkP(targs, dataKinds),
			func() any {
				return func() any {
					if alEqual(opstr, "ret") {
						return (xaListLen(targs) == nrets)
					} else if (alTruthy(allowCtrlP) &&
						(alEqual(opstr, "jump") || alEqual(opstr, "br") || alEqual(opstr, "switch"))) {
						return true
					} else {
						return nil
					}
				}()
			},
		)
	}
}

// Verifies that every 'blk-ref and 'sw-arm target in a candidate terminator resolves in the callee's blkidx.
func xaAirOptHInlineTermRefsValidP(ops any, blkidx any) any {
	if (ops == nil) {
		return true
	} else {
		op := alHead(ops)
		tag := xaAirVOpTag(op)
		if alEq(tag, alSym("blk-ref")) {
			if (alGet(blkidx, xaAirVOpArg1(op)) == nil) {
				return nil
			} else {
				return xaAirOptHInlineTermRefsValidP(alTail(ops), blkidx)
			}
		} else if alEq(tag, alSym("sw-arm")) {
			bref := xaAirVOpArg2(op)
			if ((!(alEq(xaAirVOpTag(bref), alSym("blk-ref")))) || (alGet(blkidx, xaAirVOpArg1(bref)) == nil)) {
				return nil
			} else {
				return xaAirOptHInlineTermRefsValidP(alTail(ops), blkidx)
			}
		} else {
			return xaAirOptHInlineTermRefsValidP(alTail(ops), blkidx)
		}
	}
}

// Checks whether block 0 has any incoming CFG edge, which disqualifies entry-block splicing during multi-block inlining.
func xaAirOptHInlineEntryHasPredP(blocks any, b any, nb any, blkidx any) any {
	if (b >= nb) {
		return nil
	} else {
		succs := xaAirOptBlkSuccs(alVecRef(blocks, b), blkidx)
		if alTruthy(xaAirOptListHasEqP(succs, 0)) {
			return true
		} else {
			return xaAirOptHInlineEntryHasPredP(blocks, alWrap((b + 1)), nb, blkidx)
		}
	}
}

// Iterative three-color DFS (gray=1, black=2) detecting back-edges from one starting block in a callee CFG.
func xaAirOptHInlineDfsAcyclic(stk any, color any, blocks any, blkidx any) any {
	if (stk == nil) {
		return alCons(true, color)
	} else {
		top := alHead(stk)
		b := alHead(top)
		rem := alTail(top)
		if (rem == nil) {
			return xaAirOptHInlineDfsAcyclic(alTail(stk), alPut(color, b, 2), blocks, blkidx)
		} else {
			s := alHead(rem)
			nstk := alCons(alCons(b, alTail(rem)), alTail(stk))
			sc := alGet(color, s)
			if ((!(sc == nil)) && (sc == 1)) {
				return alCons(nil, color)
			} else if ((!(sc == nil)) && (sc == 2)) {
				return xaAirOptHInlineDfsAcyclic(nstk, color, blocks, blkidx)
			} else {
				ss := xaAirOptBlkSuccs(alVecRef(blocks, s), blkidx)
				return xaAirOptHInlineDfsAcyclic(alCons(alCons(s, ss), nstk), alPut(color, s, 1), blocks, blkidx)
			}
		}
	}
}

// Runs three-color cycle detection across all blocks of a callee to prove its CFG is a DAG.
func xaAirOptHInlineAcyclicAllP(b any, nb any, color any, blocks any, blkidx any) any {
	if (b >= nb) {
		return true
	} else if (!(alGet(color, b) == nil)) {
		return xaAirOptHInlineAcyclicAllP(alWrap((b + 1)), nb, color, blocks, blkidx)
	} else {
		ss := xaAirOptBlkSuccs(alVecRef(blocks, b), blkidx)
		dr := xaAirOptHInlineDfsAcyclic([]any{alCons(b, ss)}, alPut(color, b, 1), blocks, blkidx)
		if (alHead(dr) == nil) {
			return nil
		} else {
			return xaAirOptHInlineAcyclicAllP(alWrap((b + 1)), nb, alTail(dr), blocks, blkidx)
		}
	}
}

// Proves a multi-block callee is acyclic and has an entry block with no predecessors before splicing.
func xaAirOptHInlineAcyclicP(blocks any, blkidx any) any {
	nb := alLen(blocks)
	return alAnd(
		(!(alTruthy(xaAirOptHInlineEntryHasPredP(blocks, 0, nb, blkidx)))),
		func() any {
			return xaAirOptHInlineAcyclicAllP(0, nb, map[any]any{}, blocks, blkidx)
		},
	)
}

// Validates the instruction budget (`max-insts` whole-callee cap), presence of at least one return, and clone
// safety of a DAG candidate. Multiple `ret` blocks are allowed: `xa-air-opt-h-inline-clone-term` converts each
// into a `jump post-bname <retval>`, so all rets converge on the caller's split continuation block.
func xaAirOptHInlineMultiBlksOkP(blocks any, b any, nb any, nrets any, valtbl any, blkidx any, dataKinds any, totInsts any, retCount any, maxInsts any) any {
	if (b >= nb) {
		return (retCount >= 1)
	} else {
		blk := alVecRef(blocks, b)
		insts := xaAirBlkInsts(blk)
		ni := alLen(insts)
		ntot := alWrap((totInsts + ni))
		term := xaAirBlkTerm(blk)
		nret := func() any { if alEqual(alStr(xaAirTermOp(term)), "ret") { return alWrap((retCount + 1)) }; return retCount }()
		if ((alWrap((ntot + nb)) <= maxInsts) &&
			(!(alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(blk), "handler")))) &&
			alTruthy(xaAirOptHInlineParamsOkP(xaAirBlkParams(blk), valtbl)) &&
			alTruthy(xaAirOptHInlineInstsOkP(insts, 0, ni, valtbl, dataKinds, true)) &&
			alTruthy(xaAirOptHInlineTermOkP(term, nrets, dataKinds, true)) &&
			alTruthy(xaAirOptHInlineTermRefsValidP(xaAirTermArgs(term), blkidx))) {
			return xaAirOptHInlineMultiBlksOkP(
				blocks,
				alWrap((b + 1)),
				nb,
				nrets,
				valtbl,
				blkidx,
				dataKinds,
				ntot,
				nret,
				maxInsts,
			)
		} else {
			return nil
		}
	}
}

// Classifies a small leaf or bounded acyclic decision tree for inlining under the caller's growth budget. The raised
// `320`-inst multi-block instruction cap and the 7..48-block window apply only to pure (`caps == 0`) callees (paired
// with a 360-inst pure caller budget in `xa-air-opt-h-inline-insts`); impure callees keep the original `<= 35`
// per-callee cap and the `<= 6`-block window.
func xaAirOptHInlineCalleeOkP(fn any, dataKinds any) any {
	if alTruthy(xaAirOptHInlineFnForbiddenAttrP(fn)) {
		return nil
	} else {
		blocks := xaAirFnBlocks(fn)
		nb := alLen(blocks)
		valtbl := xaAirFnValtbl(fn)
		nrets := xaListLen(xaAirFnRets(fn))
		pureP := alEqual(xaAirFnCaps(fn), 0)
		maxInsts := func() any { if alTruthy(pureP) { return 320 }; return 35 }()
		if (nb == 1) {
			blk0 := alVecRef(blocks, 0)
			insts := xaAirBlkInsts(blk0)
			term := xaAirBlkTerm(blk0)
			return alAnd(
				(!(alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(blk0), "handler")))),
				func() any {
					return alAnd(
						(alLen(insts) <= 20),
						func() any {
							return alAnd(
								xaAirOptHInlineTermOkP(term, nrets, dataKinds, nil),
								func() any {
									return alAnd(
										(xaListLen(xaAirBlkParams(blk0)) == xaListLen(xaAirFnParams(fn))),
										func() any {
											return alAnd(
												xaAirOptHInlineParamsOkP(xaAirFnParams(fn), valtbl),
												func() any {
													return xaAirOptHInlineInstsOkP(insts, 0, alLen(insts), valtbl, dataKinds, nil)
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
		} else if ((nb >= 2) && (nrets <= 1) && ((alTruthy(pureP) && (nb <= 48)) || (nb <= 6))) {
			blk0 := alVecRef(blocks, 0)
			blkidx := xaAirFnBlkidx(fn)
			return alAnd(
				(xaListLen(xaAirBlkParams(blk0)) == xaListLen(xaAirFnParams(fn))),
				func() any {
					return alAnd(
						xaAirOptHInlineMultiBlksOkP(blocks, 0, nb, nrets, valtbl, blkidx, dataKinds, 0, 0, maxInsts),
						func() any {
							return xaAirOptHInlineAcyclicP(blocks, blkidx)
						},
					)
				},
			)
		} else {
			return nil
		}
	}
}

// Indexes static data kinds for cloning and retains boxed literal payloads for read folding.
func xaAirOptHInlineBuildDataKinds(dataList any, acc any) any {
	if (dataList == nil) {
		return acc
	} else {
		d := alHead(dataList)
		name := alStr(nth(0, d))
		kind := alStr(nth(1, d))
		payload := nth(2, d)
		next := alPut(acc, name, kind)
		return xaAirOptHInlineBuildDataKinds(
			alTail(dataList),
			func() any {
				if (alEqual(kind, "vec") && vecp(payload)) {
					old := alGet(acc, alSym("literal-vecs"))
					return alPut(next, alSym("literal-vecs"), alPut(func() any { if (old == nil) { return map[any]any{} }; return old }(), name, payload))
				} else {
					return next
				}
			}(),
		)
	}
}

// Collects all module functions passing xa-air-opt-h-inline-callee-ok-p into a callee lookup map.
func xaAirOptHInlineBuildCands(fns any, dataKinds any, acc any) any {
	if (fns == nil) {
		return acc
	} else {
		fn := alHead(fns)
		nacc := func() any { if alTruthy(xaAirOptHInlineCalleeOkP(fn, dataKinds)) { return alPut(acc, xaAirFnName(fn), fn) }; return acc }()
		return xaAirOptHInlineBuildCands(alTail(fns), dataKinds, nacc)
	}
}

// Verifies that call-site argument count and SSA types exactly match the callee's entry parameters.
func xaAirOptHInlineArgsMatchP(cargs any, cparams any, valtbl any) any {
	if ((cargs == nil) && (cparams == nil)) {
		return true
	} else if ((cargs == nil) || (cparams == nil)) {
		return nil
	} else {
		aty := xaAirVOpType(alHead(cargs), valtbl)
		pty := xaAirVParamType(alHead(cparams))
		if ((!(aty == nil)) && alTruthy(xaAirTypeEqP(aty, pty))) {
			return xaAirOptHInlineArgsMatchP(alTail(cargs), alTail(cparams), valtbl)
		} else {
			return nil
		}
	}
}

// Verifies that call-site destination count and SSA types exactly match the callee's return signature.
func xaAirOptHInlineDstsMatchP(dsts any, frets any) any {
	if ((dsts == nil) && (frets == nil)) {
		return true
	} else if ((dsts == nil) || (frets == nil)) {
		return nil
	} else {
		if alTruthy(xaAirTypeEqP(xaAirVDstType(alHead(dsts)), alHead(frets))) {
			return xaAirOptHInlineDstsMatchP(alTail(dsts), alTail(frets))
		} else {
			return nil
		}
	}
}

// Substitutes a cloned callee 'var operand through the inliner's fresh-name/argument map.
func xaAirOptHInlineSubstOp(opnd any, subst any) any {
	if (pairp(opnd) && alEq(alHead(opnd), alSym("var"))) {
		rep := alGet(subst, nth(1, opnd))
		if (rep == nil) {
			return opnd
		} else {
			return rep
		}
	} else {
		return opnd
	}
}

// Applies the inliner's variable-renaming map across a list of cloned callee operands.
func xaAirOptHInlineSubstOps(ops any, subst any, acc any) any {
	if (ops == nil) {
		return reverse(acc)
	} else {
		return xaAirOptHInlineSubstOps(
			alTail(ops),
			subst,
			alCons(xaAirOptHInlineSubstOp(alHead(ops), subst), acc),
		)
	}
}

// Rewrites variable names inside ("len-of" v) facts on cloned instructions, dropping the fact if replaced by a non-var.
func xaAirOptHInlineRenameFact(f any, subst any) any {
	if (pairp(f) && alEqual(alHead(f), "len-of") && pairp(alTail(f))) {
		rep := xaAirOptHInlineSubstOp([]any{alSym("var"), nth(1, f)}, subst)
		if alEq(xaAirVOpTag(rep), alSym("var")) {
			return []any{"len-of", xaAirVOpArg1(rep)}
		} else {
			return nil
		}
	} else {
		return f
	}
}

// Renames all variable-bearing facts on a cloned callee instruction.
func xaAirOptHInlineRenameFacts(facts any, subst any, acc any) any {
	if (facts == nil) {
		return reverse(acc)
	} else {
		nf := xaAirOptHInlineRenameFact(alHead(facts), subst)
		return xaAirOptHInlineRenameFacts(
			alTail(facts),
			subst,
			func() any { if (nf == nil) { return acc }; return alCons(nf, acc) }(),
		)
	}
}

// Binds callee parameters to call-site args, materializing h.const temps for non-var val args to keep 'var invariants.
func xaAirOptHInlineBindParams(cparams any, cargs any, src any, usedNames any, curVt any, cnt any, inlSubst any, acc any, emitted any) any {
	if (cparams == nil) {
		return []any{usedNames, curVt, cnt, inlSubst, acc, emitted}
	} else {
		p := alHead(cparams)
		pname := xaAirVParamName(p)
		pty := xaAirVParamType(p)
		carg := alHead(cargs)
		if alEq(xaAirVOpTag(carg), alSym("var")) {
			return xaAirOptHInlineBindParams(
				alTail(cparams),
				alTail(cargs),
				src,
				usedNames,
				curVt,
				cnt,
				alPut(inlSubst, pname, carg),
				acc,
				emitted,
			)
		} else if alEqual(alStr(pty), "val") {
			fr := xaAirOptFreshVar(alCat(pname, "_i"), cnt, usedNames)
			tname := alHead(fr)
			ncnt := alTail(fr)
			nused := alPut(usedNames, tname, true)
			pf := xaAirOptHDefProvenFact("h.const", []any{carg})
			nfacts := func() any { if (pf == nil) { return nil }; return []any{pf} }()
			cins := xaAirMkInst([]any{[]any{tname, "val"}}, "h.const", []any{carg}, nfacts, src, nil)
			ncurVt := alPut(curVt, tname, []any{-1, "val", nfacts, -1, -1, "h.const"})
			nsubst := alPut(inlSubst, pname, []any{alSym("var"), tname})
			return xaAirOptHInlineBindParams(
				alTail(cparams),
				alTail(cargs),
				src,
				nused,
				ncurVt,
				ncnt,
				nsubst,
				alCons(cins, acc),
				alWrap((emitted + 1)),
			)
		} else {
			return xaAirOptHInlineBindParams(
				alTail(cparams),
				alTail(cargs),
				src,
				usedNames,
				curVt,
				cnt,
				alPut(inlSubst, pname, carg),
				acc,
				emitted,
			)
		}
	}
}

// Allocates caller-unique SSA names for a cloned instruction's destinations and records them in inl-subst and valtbl.
func xaAirOptHInlineRenameDsts(cdsts any, instFacts any, op any, usedNames any, curVt any, cnt any, inlSubst any, acc any) any {
	if (cdsts == nil) {
		return []any{reverse(acc), usedNames, curVt, cnt, inlSubst}
	} else {
		d := alHead(cdsts)
		dname := xaAirVDstName(d)
		dty := xaAirVDstType(d)
		fr := xaAirOptFreshVar(alCat(dname, "_i"), cnt, usedNames)
		ndname := alHead(fr)
		ncnt := alTail(fr)
		nused := alPut(usedNames, ndname, true)
		ncurVt := alPut(curVt, ndname, []any{-1, dty, instFacts, -1, -1, op})
		nsubst := alPut(inlSubst, dname, []any{alSym("var"), ndname})
		return xaAirOptHInlineRenameDsts(
			alTail(cdsts),
			instFacts,
			op,
			nused,
			ncurVt,
			ncnt,
			nsubst,
			alCons([]any{ndname, dty}, acc),
		)
	}
}

// Clones a callee block's instructions into the caller with fresh destinations, substituted args, renamed facts, and source spans.
func xaAirOptHInlineCloneInsts(cinsts any, i any, n any, callSrc any, usedNames any, curVt any, cnt any, inlSubst any, acc any) any {
	if (i >= n) {
		return []any{usedNames, curVt, cnt, inlSubst, acc}
	} else {
		cins := alVecRef(cinsts, i)
		op := xaAirInstOp(cins)
		cfacts := xaAirInstFacts(cins)
		nargs := xaAirOptHInlineSubstOps(xaAirInstArgs(cins), inlSubst, nil)
		dr := xaAirOptHInlineRenameDsts(xaAirInstDsts(cins), cfacts, op, usedNames, curVt, cnt, inlSubst, nil)
		ndsts := nth(0, dr)
		u1 := nth(1, dr)
		vt1 := nth(2, dr)
		cnt1 := nth(3, dr)
		sub1 := nth(4, dr)
		nfacts := xaAirOptHInlineRenameFacts(cfacts, sub1, nil)
		csrc := func() any {
			s := xaAirInstSrc(cins)
			if (s == nil) {
				return callSrc
			} else {
				return s
			}
		}()
		nins := xaAirMkInst(ndsts, op, nargs, nfacts, csrc, xaAirInstAttrs(cins))
		return xaAirOptHInlineCloneInsts(
			cinsts,
			alWrap((i + 1)),
			n,
			callSrc,
			u1,
			vt1,
			cnt1,
			sub1,
			alCons(nins, acc),
		)
	}
}

// Wires single-block callee return values to call destinations via ret-subst (for vars) or materialized const ops (for immediates).
func xaAirOptHInlineBindRets(dsts any, srets any, src any, retSubst any, acc any, emitted any) any {
	if (dsts == nil) {
		return []any{retSubst, acc, emitted}
	} else {
		d := alHead(dsts)
		dname := xaAirVDstName(d)
		dty := xaAirVDstType(d)
		r := alHead(srets)
		if alEq(xaAirVOpTag(r), alSym("var")) {
			return xaAirOptHInlineBindRets(
				alTail(dsts),
				alTail(srets),
				src,
				alPut(retSubst, dname, r),
				acc,
				emitted,
			)
		} else if alEqual(alStr(dty), "val") {
			pf := xaAirOptHDefProvenFact("h.const", []any{r})
			nfacts := func() any { if (pf == nil) { return nil }; return []any{pf} }()
			cins := xaAirMkInst([]any{d}, "h.const", []any{r}, nfacts, src, nil)
			return xaAirOptHInlineBindRets(
				alTail(dsts),
				alTail(srets),
				src,
				retSubst,
				alCons(cins, acc),
				alWrap((emitted + 1)),
			)
		} else if (alEqual(alStr(dty), "i64") && alEq(xaAirVOpTag(r), alSym("imm-i"))) {
			cins := xaAirMkInst([]any{d}, "l.add", []any{r, []any{alSym("imm-i"), 0}}, nil, src, nil)
			return xaAirOptHInlineBindRets(
				alTail(dsts),
				alTail(srets),
				src,
				retSubst,
				alCons(cins, acc),
				alWrap((emitted + 1)),
			)
		} else {
			return xaAirOptHInlineBindRets(
				alTail(dsts),
				alTail(srets),
				src,
				alPut(retSubst, dname, r),
				acc,
				emitted,
			)
		}
	}
}

// Sums instruction counts across a callee's blocks to enforce the per-caller 200-inst inlining budget.
func xaAirOptHInlineCountInstsBlks(blocks any, b any, nb any, acc any) any {
	if (b >= nb) {
		return acc
	} else {
		return xaAirOptHInlineCountInstsBlks(
			blocks,
			alWrap((b + 1)),
			nb,
			alWrap((acc + alLen(xaAirBlkInsts(alVecRef(blocks, b))))),
		)
	}
}

// Seeds the caller's used-block-name set so cloned callee blocks and split continuations never collide.
func xaAirOptHInlineSeedBnames(blocks any, b any, nb any, acc any) any {
	if (b >= nb) {
		return acc
	} else {
		return xaAirOptHInlineSeedBnames(
			blocks,
			alWrap((b + 1)),
			nb,
			alPut(acc, xaAirBlkName(alVecRef(blocks, b)), true),
		)
	}
}

// Allocates fresh caller-unique block names for every block of a multi-block callee.
func xaAirOptHInlineAllocBnames(blocks any, b any, nb any, usedBnames any, bCnt any, bnameMap any) any {
	if (b >= nb) {
		return []any{usedBnames, bCnt, bnameMap}
	} else {
		oldBn := xaAirBlkName(alVecRef(blocks, b))
		fr := xaAirOptFreshVar(alCat(oldBn, "_ib"), bCnt, usedBnames)
		newBn := alHead(fr)
		ncnt := alTail(fr)
		return xaAirOptHInlineAllocBnames(
			blocks,
			alWrap((b + 1)),
			nb,
			alPut(usedBnames, newBn, true),
			ncnt,
			alPut(bnameMap, oldBn, newBn),
		)
	}
}

// Allocates fresh SSA names for a cloned non-entry callee block's parameters and updates inl-subst and valtbl.
func xaAirOptHInlineRenameBparams(bparams any, usedNames any, curVt any, cnt any, inlSubst any, acc any) any {
	if (bparams == nil) {
		return []any{reverse(acc), usedNames, curVt, cnt, inlSubst}
	} else {
		p := alHead(bparams)
		pname := xaAirVParamName(p)
		pty := xaAirVParamType(p)
		pfacts := xaAirVParamFacts(p)
		fr := xaAirOptFreshVar(alCat(pname, "_i"), cnt, usedNames)
		npname := alHead(fr)
		ncnt := alTail(fr)
		nused := alPut(usedNames, npname, true)
		ncurVt := alPut(curVt, npname, []any{-1, pty, pfacts, -1, -1, "param"})
		nsubst := alPut(inlSubst, pname, []any{alSym("var"), npname})
		return xaAirOptHInlineRenameBparams(
			alTail(bparams),
			nused,
			ncurVt,
			ncnt,
			nsubst,
			alCons([]any{npname, pty, pfacts}, acc),
		)
	}
}

// Remaps a cloned 'blk-ref target label through bname-map and substitutes its block-argument operands.
func xaAirOptHInlineRewriteBlkRef(opnd any, inlSubst any, bnameMap any) any {
	oldBn := nth(1, opnd)
	newBn := alGet(bnameMap, oldBn)
	return []any{
		alSym("blk-ref"),
		func() any { if (newBn == nil) { return oldBn }; return newBn }(),
		xaAirOptHInlineSubstOps(nth(2, opnd), inlSubst, nil),
	}
}

// Rewrites a single terminator operand ('var, 'blk-ref, or 'sw-arm) for a cloned callee block.
func xaAirOptHInlineRewriteTermOp(opnd any, inlSubst any, bnameMap any) any {
	if (!pairp(opnd)) {
		return opnd
	} else {
		tag := alHead(opnd)
		if alEq(tag, alSym("var")) {
			return xaAirOptHInlineSubstOp(opnd, inlSubst)
		} else if alEq(tag, alSym("blk-ref")) {
			return xaAirOptHInlineRewriteBlkRef(opnd, inlSubst, bnameMap)
		} else if alEq(tag, alSym("sw-arm")) {
			tgt := nth(2, opnd)
			return []any{
				alSym("sw-arm"),
				nth(1, opnd),
				func() any { if (pairp(tgt) && alEq(alHead(tgt), alSym("blk-ref"))) { return xaAirOptHInlineRewriteBlkRef(tgt, inlSubst, bnameMap) }; return tgt }(),
			}
		} else {
			return opnd
		}
	}
}

// Rewrites all operands of a cloned callee block's non-return terminator.
func xaAirOptHInlineRewriteTermOps(ops any, inlSubst any, bnameMap any, acc any) any {
	if (ops == nil) {
		return reverse(acc)
	} else {
		return xaAirOptHInlineRewriteTermOps(
			alTail(ops),
			inlSubst,
			bnameMap,
			alCons(xaAirOptHInlineRewriteTermOp(alHead(ops), inlSubst, bnameMap), acc),
		)
	}
}

// Clones a multi-block callee terminator, lowering ret into a jump to the caller's split continuation block.
func xaAirOptHInlineCloneTerm(term any, postBname any, callSrc any, inlSubst any, bnameMap any) any {
	opstr := alStr(xaAirTermOp(term))
	targs := xaAirTermArgs(term)
	tsrc := func() any {
		s := xaAirTermSrc(term)
		if (s == nil) {
			return callSrc
		} else {
			return s
		}
	}()
	if alEqual(opstr, "ret") {
		srets := xaAirOptHInlineSubstOps(targs, inlSubst, nil)
		return xaAirMkTerm("jump", []any{[]any{alSym("blk-ref"), postBname, srets}}, tsrc, nil)
	} else {
		return xaAirMkTerm(
			xaAirTermOp(term),
			xaAirOptHInlineRewriteTermOps(targs, inlSubst, bnameMap, nil),
			tsrc,
			xaAirTermAttrs(term),
		)
	}
}

// Clones a multi-block callee's blocks in RPO order into extra-blks-m so value renamings dominate all cloned uses.
func xaAirOptHInlineCloneBlksRpo(crpo any, cblocks any, bnameMap any, postBname any, callSrc any, usedNames any, curVt any, cnt any, inlSubst any, nextBid any, extraBlksM any) any {
	if (crpo == nil) {
		return []any{usedNames, curVt, cnt, inlSubst, nextBid, extraBlksM}
	} else {
		cb := alHead(crpo)
		cblk := alVecRef(cblocks, cb)
		newBn := alGet(bnameMap, xaAirBlkName(cblk))
		pr := func() any { if (cb == 0) { return []any{nil, usedNames, curVt, cnt, inlSubst} }; return xaAirOptHInlineRenameBparams(xaAirBlkParams(cblk), usedNames, curVt, cnt, inlSubst, nil) }()
		nbparams := nth(0, pr)
		cinsts := xaAirBlkInsts(cblk)
		cl := xaAirOptHInlineCloneInsts(
			cinsts,
			0,
			alLen(cinsts),
			callSrc,
			nth(1, pr),
			nth(2, pr),
			nth(3, pr),
			nth(4, pr),
			nil,
		)
		ninsts := xaAirListToVec(reverse(nth(4, cl)))
		nterm := xaAirOptHInlineCloneTerm(xaAirBlkTerm(cblk), postBname, callSrc, nth(3, cl), bnameMap)
		__th_1 := cblk
		__th_2 := xaAirBlkAttrs(__th_1)
		__th_3 := xaAirMkBlk(nextBid, newBn, nbparams, ninsts, nterm, __th_2)
		__th_4 := alPut(extraBlksM, nextBid, __th_3)
		return xaAirOptHInlineCloneBlksRpo(
			alTail(crpo),
			cblocks,
			bnameMap,
			postBname,
			callSrc,
			nth(0, cl),
			nth(1, cl),
			nth(2, cl),
			nth(3, cl),
			alWrap((nextBid + 1)),
			__th_4,
		)
	}
}

// Scans a caller block to inline eligible direct calls (enforcing caps, noinline, unique facts, types, and the 200-inst cap),
// splicing single-block leaves inline and splitting the block around cloned multi-block DAG callees.
func xaAirOptHInlineInsts(insts any, i any, n any, callerName any, callerCaps any, candMap any, curBid any, curBname any, curBparams any, curBattrs any, origNb any, usedNames any, curVt any, cnt any, usedBnames any, bCnt any, nextBid any, retSubst any, added any, blksM any, extraBlksM any, acc any, chg any) any {
	if (i >= n) {
		return []any{
			xaAirListToVec(reverse(acc)),
			curBid,
			curBname,
			curBparams,
			curBattrs,
			usedNames,
			curVt,
			cnt,
			usedBnames,
			bCnt,
			nextBid,
			retSubst,
			added,
			blksM,
			extraBlksM,
			chg,
		}
	} else {
		orig := alVecRef(insts, i)
		ins := func() any { if (alLen(retSubst) == 0) { return orig }; return xaAirOptSubstInst(orig, retSubst) }()
		subChg := (!(alEq(ins, orig)))
		op := xaAirInstOp(ins)
		opstr := func() any { if stringp(op) { return op }; return alStr(op) }()
		args := xaAirInstArgs(ins)
		dsts := xaAirInstDsts(ins)
		attrs := xaAirInstAttrs(ins)
		callee := func() any {
			if (alEqual(opstr, "call") &&
				pairp(args) &&
				alEq(xaAirVOpTag(alHead(args)), alSym("imm-sym")) &&
				(!(alTruthy(xaAirVHasAttrP(attrs, "noinline")))) &&
				(!(alTruthy(xaAirVHasAttrP(attrs, "cap")))) &&
				(!(alTruthy(xaAirVHasAttrP(attrs, "caps")))) &&
				(!(alTruthy(xaAirVHasFactP(xaAirInstFacts(ins), "unique")))) &&
				(!(alTruthy(xaAirOptHInlineDstsUniqueP(dsts, curVt))))) {
				cn := alStr(xaAirVOpArg1(alHead(args)))
				if alEqual(cn, callerName) {
					return nil
				} else {
					return alGet(candMap, cn)
				}
			} else {
				return nil
			}
		}()
		if (callee == nil) {
			return xaAirOptHInlineInsts(
				insts,
				alWrap((i + 1)),
				n,
				callerName,
				callerCaps,
				candMap,
				curBid,
				curBname,
				curBparams,
				curBattrs,
				origNb,
				usedNames,
				curVt,
				cnt,
				usedBnames,
				bCnt,
				nextBid,
				retSubst,
				added,
				blksM,
				extraBlksM,
				alCons(ins, acc),
				alOr(chg, func() any { return subChg }),
			)
		} else {
			calleeCaps := func() any {
				c := xaAirFnCaps(callee)
				if numberp(c) {
					return c
				} else {
					return 0
				}
			}()
			cargs := alTail(args)
			cblocks := xaAirFnBlocks(callee)
			cnb := alLen(cblocks)
			cblk0 := alVecRef(cblocks, 0)
			cparams := xaAirBlkParams(cblk0)
			totCni := func() any { if (cnb == 1) { return alLen(xaAirBlkInsts(cblk0)) }; return xaAirOptHInlineCountInstsBlks(cblocks, 0, cnb, 0) }()
			estMax := alWrap((totCni + alWrap((xaListLen(cargs) + alWrap((xaListLen(dsts) + cnb))))))
			retsOk := func() any { if (cnb == 1) { return (xaListLen(dsts) == xaListLen(xaAirTermArgs(xaAirBlkTerm(cblk0)))) }; return ((xaListLen(dsts) <= 1) && (xaListLen(dsts) == xaListLen(xaAirFnRets(callee)))) }()
			callerBudget := func() any { if (calleeCaps == 0) { return 360 }; return 200 }()
			canInline := alAnd(
				xaAirCapAllowedP(calleeCaps, callerCaps),
				func() any {
					return alAnd(
						(alWrap((added + estMax)) <= callerBudget),
						func() any {
							return alAnd(
								xaAirOptHInlineArgsMatchP(cargs, cparams, curVt),
								func() any {
									return alAnd(retsOk, func() any { return xaAirOptHInlineDstsMatchP(dsts, xaAirFnRets(callee)) })
								},
							)
						},
					)
				},
			)
			if (canInline == nil) {
				return xaAirOptHInlineInsts(
					insts,
					alWrap((i + 1)),
					n,
					callerName,
					callerCaps,
					candMap,
					curBid,
					curBname,
					curBparams,
					curBattrs,
					origNb,
					usedNames,
					curVt,
					cnt,
					usedBnames,
					bCnt,
					nextBid,
					retSubst,
					added,
					blksM,
					extraBlksM,
					alCons(ins, acc),
					alOr(chg, func() any { return subChg }),
				)
			} else if (cnb == 1) {
				cinsts := xaAirBlkInsts(cblk0)
				cni := alLen(cinsts)
				retArgs := xaAirTermArgs(xaAirBlkTerm(cblk0))
				csrc := xaAirInstSrc(ins)
				bp := xaAirOptHInlineBindParams(cparams, cargs, csrc, usedNames, curVt, cnt, map[any]any{}, acc, 0)
				cl := xaAirOptHInlineCloneInsts(
					cinsts,
					0,
					cni,
					csrc,
					nth(0, bp),
					nth(1, bp),
					nth(2, bp),
					nth(3, bp),
					nth(4, bp),
				)
				srets := xaAirOptHInlineSubstOps(retArgs, nth(3, cl), nil)
				br := xaAirOptHInlineBindRets(dsts, srets, csrc, retSubst, nth(4, cl), 0)
				netAdded := alWrap((alWrap((cni + alWrap((nth(5, bp) + nth(2, br))))) - 1))
				return xaAirOptHInlineInsts(
					insts,
					alWrap((i + 1)),
					n,
					callerName,
					callerCaps,
					candMap,
					curBid,
					curBname,
					curBparams,
					curBattrs,
					origNb,
					nth(0, cl),
					nth(1, cl),
					nth(2, cl),
					usedBnames,
					bCnt,
					nextBid,
					nth(0, br),
					alWrap((added + netAdded)),
					blksM,
					extraBlksM,
					nth(1, br),
					true,
				)
			} else {
				csrc := xaAirInstSrc(ins)
				bp := xaAirOptHInlineBindParams(cparams, cargs, csrc, usedNames, curVt, cnt, map[any]any{}, acc, 0)
				u1 := nth(0, bp)
				vt1 := nth(1, bp)
				cnt1 := nth(2, bp)
				inlSub1 := nth(3, bp)
				preAcc := nth(4, bp)
				bpEmit := nth(5, bp)
				abn := xaAirOptHInlineAllocBnames(cblocks, 0, cnb, usedBnames, bCnt, map[any]any{})
				ub1 := nth(0, abn)
				bc1 := nth(1, abn)
				bnameMap := nth(2, abn)
				postFr := xaAirOptFreshVar(alCat(curBname, "_post"), bc1, ub1)
				postBn := alHead(postFr)
				bc2 := alTail(postFr)
				ub2 := alPut(ub1, postBn, true)
				cb0Bn := alGet(bnameMap, xaAirBlkName(cblk0))
				preTerm := xaAirMkTerm("jump", []any{[]any{alSym("blk-ref"), cb0Bn, nil}}, csrc, nil)
				preBlk := xaAirMkBlk(curBid, curBname, curBparams, xaAirListToVec(reverse(preAcc)), preTerm, curBattrs)
				blksM1 := func() any { if (curBid < origNb) { return alPut(blksM, curBid, preBlk) }; return blksM }()
				ex1 := func() any { if (curBid >= origNb) { return alPut(extraBlksM, curBid, preBlk) }; return extraBlksM }()
				crpo := alHead(xaAirOptBlksRpo(cblocks, xaAirFnBlkidx(callee)))
				clb := xaAirOptHInlineCloneBlksRpo(
					crpo,
					cblocks,
					bnameMap,
					postBn,
					csrc,
					u1,
					vt1,
					cnt1,
					inlSub1,
					nextBid,
					ex1,
				)
				u2 := nth(0, clb)
				vt2 := nth(1, clb)
				cnt2 := nth(2, clb)
				nextBid1 := nth(4, clb)
				ex2 := nth(5, clb)
				postBid := nextBid1
				nextBid2 := alWrap((postBid + 1))
				postParams := func() any {
					if pairp(dsts) {
						d0 := alHead(dsts)
						return []any{[]any{xaAirVDstName(d0), xaAirVDstType(d0), xaAirInstFacts(ins)}}
					} else {
						return nil
					}
				}()
				netAdded := alWrap((totCni + alWrap((bpEmit + cnb))))
				return xaAirOptHInlineInsts(
					insts,
					alWrap((i + 1)),
					n,
					callerName,
					callerCaps,
					candMap,
					postBid,
					postBn,
					postParams,
					nil,
					origNb,
					u2,
					vt2,
					cnt2,
					ub2,
					bc2,
					nextBid2,
					retSubst,
					alWrap((added + netAdded)),
					blksM1,
					ex2,
					nil,
					true,
				)
			}
		}
	}
}

// Walks caller blocks in RPO order to inline calls, rewrite terminators with ret-subst, and collect split blocks.
func xaAirOptHInlineRpoLoop(rpo any, blocks any, origNb any, callerName any, callerCaps any, candMap any, usedNames any, curVt any, cnt any, usedBnames any, bCnt any, nextBid any, retSubst any, added any, blksM any, extraBlksM any) any {
	if (rpo == nil) {
		return []any{retSubst, blksM, extraBlksM, nextBid}
	} else {
		b := alHead(rpo)
		blk := alVecRef(blocks, b)
		insts := xaAirBlkInsts(blk)
		ir := xaAirOptHInlineInsts(
			insts,
			0,
			alLen(insts),
			callerName,
			callerCaps,
			candMap,
			b,
			xaAirBlkName(blk),
			xaAirBlkParams(blk),
			xaAirBlkAttrs(blk),
			origNb,
			usedNames,
			curVt,
			cnt,
			usedBnames,
			bCnt,
			nextBid,
			retSubst,
			added,
			blksM,
			extraBlksM,
			nil,
			nil,
		)
		ninsts := nth(0, ir)
		finBid := nth(1, ir)
		finBn := nth(2, ir)
		finBp := nth(3, ir)
		finBa := nth(4, ir)
		u1 := nth(5, ir)
		vt1 := nth(6, ir)
		cnt1 := nth(7, ir)
		ub1 := nth(8, ir)
		bc1 := nth(9, ir)
		nbid1 := nth(10, ir)
		rsub1 := nth(11, ir)
		add1 := nth(12, ir)
		blksM1 := nth(13, ir)
		ex1 := nth(14, ir)
		ichg := nth(15, ir)
		term0 := xaAirBlkTerm(blk)
		nterm := xaAirOptSubstTerm(term0, rsub1)
		bchg := alOr(ichg, func() any { return (!(alEq(nterm, term0))) })
		finBlk := func() any { if (alTruthy(bchg) || (finBid >= origNb)) { return xaAirMkBlk(finBid, finBn, finBp, ninsts, nterm, finBa) }; return nil }()
		nblksM := func() any { if ((finBid < origNb) && (!(finBlk == nil))) { return alPut(blksM1, finBid, finBlk) }; return blksM1 }()
		nex := func() any { if (finBid >= origNb) { return alPut(ex1, finBid, finBlk) }; return ex1 }()
		return xaAirOptHInlineRpoLoop(
			alTail(rpo),
			blocks,
			origNb,
			callerName,
			callerCaps,
			candMap,
			u1,
			vt1,
			cnt1,
			ub1,
			bc1,
			nbid1,
			rsub1,
			add1,
			nblksM,
			nex,
		)
	}
}

// Converts a block vector into a reversed list for O(N) appending of newly cloned inline blocks.
func xaAirOptVecToRevList(v any, i any, n any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		return xaAirOptVecToRevList(v, alWrap((i + 1)), n, alCons(alVecRef(v, i), acc))
	}
}

// Appends newly cloned callee and continuation blocks in ID order onto the caller's block vector.
func xaAirOptHInlineAppendExtra(b any, endB any, extraBlksM any, acc any) any {
	if (b >= endB) {
		return xaAirListToVec(reverse(acc))
	} else {
		return xaAirOptHInlineAppendExtra(alWrap((b + 1)), endB, extraBlksM, alCons(alGet(extraBlksM, b), acc))
	}
}

// Runs bounded leaf and small-DAG AIR-H inlining on one caller function and rebuilds metadata if modified.
func xaAirOptHInlineFn(fn any, candMap any) any {
	blocks := xaAirFnBlocks(fn)
	nb := alLen(blocks)
	if (nb <= 0) {
		return fn
	} else {
		valtbl := func() any {
			v := xaAirFnValtbl(fn)
			if mapp(v) {
				return v
			} else {
				return map[any]any{}
			}
		}()
		usedNames := valtbl
		usedBnames := xaAirOptHInlineSeedBnames(blocks, 0, nb, map[any]any{})
		callerCaps := func() any {
			c := xaAirFnCaps(fn)
			if numberp(c) {
				return c
			} else {
				return 0
			}
		}()
		rpo := func() any { if (nb == 1) { return []any{0} }; return alHead(xaAirOptBlksRpo(blocks, xaAirFnBlkidx(fn))) }()
		rr := xaAirOptHInlineRpoLoop(
			rpo,
			blocks,
			nb,
			xaAirFnName(fn),
			callerCaps,
			candMap,
			usedNames,
			valtbl,
			0,
			usedBnames,
			0,
			nb,
			map[any]any{},
			0,
			map[any]any{},
			map[any]any{},
		)
		retSubst := nth(0, rr)
		blksM := nth(1, rr)
		extraBlksM := nth(2, rr)
		endBid := nth(3, rr)
		if ((alLen(blksM) == 0) && (alLen(extraBlksM) == 0) && (alLen(retSubst) == 0)) {
			return fn
		} else {
			blks0 := func() any { if (alLen(blksM) == 0) { return blocks }; return xaAirOptHMergeBlks(blocks, 0, nb, blksM, nil) }()
			blks1 := func() any {
				if (alLen(extraBlksM) == 0) {
					return blks0
				} else {
					return xaAirOptHInlineAppendExtra(
						nb,
						endBid,
						extraBlksM,
						xaAirOptVecToRevList(blks0, 0, alLen(blks0), nil),
					)
				}
			}()
			blks2 := func() any { if (alLen(retSubst) == 0) { return blks1 }; return xaAirOptApplySubstBlks(blks1, 0, alLen(blks1), retSubst, nil) }()
			return xaAirOptRebuildFn(fn, blks2)
		}
	}
}

// Applies AIR-H inlining to every function in a module's function list, preserving list identity when unchanged.
func xaAirOptHInlineFnsLoop(fns any, orig any, candMap any, acc any, chg any) any {
	if (fns == nil) {
		if alTruthy(chg) {
			return reverse(acc)
		} else {
			return orig
		}
	} else {
		fn := alHead(fns)
		nfn := xaAirOptHInlineFn(fn, candMap)
		return xaAirOptHInlineFnsLoop(
			alTail(fns),
			orig,
			candMap,
			alCons(nfn, acc),
			alOr(chg, func() any { return (!(alEq(nfn, fn))) }),
		)
	}
}

// True when `callee` is a pure, single-return, non-forbidden acyclic callee whose tailcall we may devirtualize into
// a plain `call` + `ret` sequence (so the existing inliner can splice it into the caller's block). Multi-block pure
// DAG callees are allowed since `cand-map` already validates acyclicity, zero calls/tailcalls, and `<= 320` insts
// (within the 360-inst pure caller budget). Callsite additionally requires `(null attrs)` to preserve `ret-guard`.
func xaAirOptHTcDevirtOkP(callee any) any {
	return ((!(callee == nil)) &&
		(!alTruthy(xaAirOptHInlineFnForbiddenAttrP(callee))) &&
		alEqual(xaAirFnCaps(callee), 0) &&
		(xaListLen(xaAirFnRets(callee)) == 1))
}

// Rewrite one caller block whose terminator is `(tailcall (sym <leaf>) args...)` to the same block with a
// trailing `(= tcd_N val (call (sym <leaf>) args...))` instruction and a `(ret (var tcd_N))` terminator.
// Returns `(blk used-names cnt)`; unchanged when no eligible tailcall.
func xaAirOptHTcDevirtBlk(blk any, callerName any, callerRets any, candMap any, usedNames any, cnt any) any {
	term := xaAirBlkTerm(blk)
	if (term == nil) {
		return []any{blk, usedNames, cnt}
	} else {
		opstr := alStr(xaAirTermOp(term))
		isTc := (alEqual(opstr, "tailcall") || alEqual(opstr, "tailcall.u"))
		targs := func() any { if alTruthy(isTc) { return xaAirTermArgs(term) }; return nil }()
		first := func() any { if pairp(targs) { return alHead(targs) }; return nil }()
		cnm := func() any { if (alTruthy(isTc) && (!(first == nil)) && alEq(xaAirVOpTag(first), alSym("imm-sym"))) { return alStr(xaAirVOpArg1(first)) }; return nil }()
		callee := func() any { if ((cnm == nil) || alEqual(cnm, callerName)) { return nil }; return alGet(candMap, cnm) }()
		ok := alAnd(
			(!(callee == nil)),
			func() any {
				return alAnd(
					(xaAirTermAttrs(term) == nil),
					func() any {
						return alAnd(
							xaAirOptHTcDevirtOkP(callee),
							func() any {
								return (alEqual(xaListLen(callerRets), 1) && alEqual(alHead(callerRets), alHead(xaAirFnRets(callee))))
							},
						)
					},
				)
			},
		)
		if (!alTruthy(ok)) {
			return []any{blk, usedNames, cnt}
		} else {
			dty := alHead(callerRets)
			tsrc := xaAirTermSrc(term)
			fr := xaAirOptFreshVar("tcd_", cnt, usedNames)
			dname := alHead(fr)
			ncnt := alTail(fr)
			nused := alPut(usedNames, dname, true)
			dst := []any{dname, dty, nil}
			callIns := xaAirMkInst([]any{dst}, "call", targs, nil, tsrc, nil)
			oldInsts := xaAirBlkInsts(blk)
			ni := alLen(oldInsts)
			newInsts := xaAirListToVec(reverse(alCons(callIns, xaAirOptVecToRevList(oldInsts, 0, ni, nil))))
			newTerm := xaAirMkTerm("ret", []any{[]any{alSym("var"), dname}}, tsrc, nil)
			newBlk := xaAirMkBlk(
				xaAirBlkId(blk),
				xaAirBlkName(blk),
				xaAirBlkParams(blk),
				newInsts,
				newTerm,
				xaAirBlkAttrs(blk),
			)
			return []any{newBlk, nused, ncnt}
		}
	}
}

// Walk every block of `fn` running `xa-air-opt-h-tc-devirt-blk`; if any changed, rebuild the function.
func xaAirOptHTcDevirtFnLoop(blocks any, i any, n any, callerName any, callerRets any, candMap any, usedNames any, cnt any, acc any, chg any) any {
	if (i >= n) {
		return []any{xaAirListToVec(reverse(acc)), chg}
	} else {
		blk := alVecRef(blocks, i)
		dr := xaAirOptHTcDevirtBlk(blk, callerName, callerRets, candMap, usedNames, cnt)
		nb := nth(0, dr)
		nused := nth(1, dr)
		ncnt := nth(2, dr)
		return xaAirOptHTcDevirtFnLoop(
			blocks,
			alWrap((i + 1)),
			n,
			callerName,
			callerRets,
			candMap,
			nused,
			ncnt,
			alCons(nb, acc),
			alOr(chg, func() any { return (!(alEq(nb, blk))) }),
		)
	}
}

// Apply the tailcall-to-call+ret devirtualization across one caller's blocks and rebuild metadata if changed.
func xaAirOptHTcDevirtFn(fn any, candMap any) any {
	blocks := xaAirFnBlocks(fn)
	nb := alLen(blocks)
	used := func() any {
		v := xaAirFnValtbl(fn)
		if mapp(v) {
			return v
		} else {
			return map[any]any{}
		}
	}()
	dr := xaAirOptHTcDevirtFnLoop(
		blocks,
		0,
		nb,
		xaAirFnName(fn),
		xaAirFnRets(fn),
		candMap,
		used,
		0,
		nil,
		nil,
	)
	if (nth(1, dr) == nil) {
		return fn
	} else {
		return xaAirOptRebuildFn(fn, nth(0, dr))
	}
}

// Devirt every function in the module list before the main inliner runs, preserving list identity when unchanged.
func xaAirOptHTcDevirtFnsLoop(fns any, orig any, candMap any, acc any, chg any) any {
	if (fns == nil) {
		if alTruthy(chg) {
			return reverse(acc)
		} else {
			return orig
		}
	} else {
		fn := alHead(fns)
		nfn := xaAirOptHTcDevirtFn(fn, candMap)
		return xaAirOptHTcDevirtFnsLoop(
			alTail(fns),
			orig,
			candMap,
			alCons(nfn, acc),
			alOr(chg, func() any { return (!(alEq(nfn, fn))) }),
		)
	}
}

// Inline bounded calls among functions sharing the same data namespace, including a fused worker slice. Runs the
// tailcall-to-call+ret devirtualization pre-pass first so tailcalls into pure leaf / multi-block pure DAG callees
// become direct calls the inliner can splice. Rebuilds `cand-map` and runs a bounded second pass only when pass 1
// actually changed a function so 2-hop pure DAG chains (A -> B -> C) collapse cleanly without wasting compile time.
func xaAirOptHInlineLocalFns(funcs any, dataKinds any) any {
	candMap := xaAirOptHInlineBuildCands(funcs, dataKinds, map[any]any{})
	if (alLen(candMap) == 0) {
		return funcs
	} else {
		devirtFns := xaAirOptHTcDevirtFnsLoop(funcs, funcs, candMap, nil, nil)
		candMap2 := func() any { if alEq(devirtFns, funcs) { return candMap }; return xaAirOptHInlineBuildCands(devirtFns, dataKinds, map[any]any{}) }()
		pass1 := xaAirOptHInlineFnsLoop(devirtFns, devirtFns, candMap2, nil, nil)
		if alEq(pass1, devirtFns) {
			return pass1
		} else {
			candP1 := xaAirOptHInlineBuildCands(pass1, dataKinds, map[any]any{})
			devirt2 := func() any { if (alLen(candP1) == 0) { return pass1 }; return xaAirOptHTcDevirtFnsLoop(pass1, pass1, candP1, nil, nil) }()
			candMap3 := func() any { if alEq(devirt2, pass1) { return candP1 }; return xaAirOptHInlineBuildCands(devirt2, dataKinds, map[any]any{}) }()
			if (alLen(candMap3) == 0) {
				return devirt2
			} else {
				return xaAirOptHInlineFnsLoop(devirt2, devirt2, candMap3, nil, nil)
			}
		}
	}
}

// Resolve a statically made closure through the caller's SSA table, without following phi or mutable loads.
func xaAirOptHKnownCloOrigin(opnd any, caller any) any {
	if (!(alEq(xaAirVOpTag(opnd), alSym("var")))) {
		return nil
	} else {
		ve := alGet(xaAirFnValtbl(caller), xaAirVOpArg1(opnd))
		if ((ve == nil) || (!(alEqual(nth(5, ve), "h.clo.new")))) {
			return nil
		} else {
			return alVecRef(xaAirBlkInsts(alVecRef(xaAirFnBlocks(caller), nth(3, ve))), nth(4, ve))
		}
	}
}

// Recognize the fixed-arity, capture-free, scalar closure ABI that is interchangeable with a direct call.
func xaAirOptHKnownCloCall(args any, caller any, targets any) any {
	origin := xaAirOptHKnownCloOrigin(alHead(args), caller)
	ca := func() any { if (origin == nil) { return nil }; return xaAirInstArgs(origin) }()
	if ((ca == nil) || pairp(alTail(ca))) {
		return nil
	} else {
		callee := alGet(targets, xaAirVCalleeName(ca))
		if ((!(callee == nil)) &&
			alTruthy(xaAirOptHInlineArgsMatchP(alTail(args), xaAirFnParams(callee), xaAirFnValtbl(caller)))) {
			return alCons(alHead(ca), alTail(args))
		} else {
			return nil
		}
	}
}

// Keep only semantic-free dynamic call attributes; never bypass an explicit noinline or effect override.
func xaAirOptHKnownCloAttrsP(attrs any) any {
	return ((attrs == nil) ||
		((alTail(attrs) == nil) &&
			pairp(alHead(attrs)) &&
			(alEqual(alHead(alHead(attrs)), "pure") || alEqual(alHead(attrs), []any{"cap", "dyn"}))))
}

// Scan only instructions which might call a closure, avoiding operand/destination loads on other ops.
func xaAirOptHKnownCloInst(ins any, caller any, targets any) any {
	op := xaAirInstOp(ins)
	if (alEqual(op, "call.clo") ||
		(alEqual(op, "call.rt") && alEqual(xaAirVCalleeName(xaAirInstArgs(ins)), "rt_b_funcall"))) {
		args := xaAirInstArgs(ins)
		dsts := xaAirInstDsts(ins)
		cargs := func() any { if alEqual(op, "call.clo") { return args }; return alTail(args) }()
		if (pairp(cargs) &&
			pairp(dsts) &&
			(alTail(dsts) == nil) &&
			alEqual(xaAirVDstType(alHead(dsts)), "val") &&
			alTruthy(xaAirOptHKnownCloAttrsP(xaAirInstAttrs(ins)))) {
			direct := xaAirOptHKnownCloCall(cargs, caller, targets)
			if (direct == nil) {
				return ins
			} else {
				return xaAirMkInst(dsts, "call", direct, xaAirInstFacts(ins), xaAirInstSrc(ins), nil)
			}
		} else {
			return ins
		}
	} else {
		return ins
	}
}

// A scalar closure target already clears the MV marker. Keep actual type guards and their error order.
func xaAirOptHKnownCloTerm(term any, caller any, targets any) any {
	if ((!(term == nil)) && alEqual(xaAirTermOp(term), "tailcall.clo")) {
		attrs := xaAirTermAttrs(term)
		guard := xaAirVGetAttr(attrs, "ret-guard")
		rest := func() any { if (pairp(alHead(attrs)) && alEqual(alHead(alHead(attrs)), "ret-guard")) { return alTail(attrs) }; return attrs }()
		direct := func() any { if alTruthy(xaAirOptHKnownCloAttrsP(rest)) { return xaAirOptHKnownCloCall(xaAirTermArgs(term), caller, targets) }; return nil }()
		if (direct == nil) {
			return term
		} else {
			return xaAirMkTerm(
				"tailcall",
				direct,
				xaAirTermSrc(term),
				func() any { if ((guard == nil) || alEqual(alTail(guard), "any")) { return nil }; return []any{[]any{"ret-guard", alTail(guard)}} }(),
			)
		}
	} else {
		return term
	}
}

// Rewrite known closure dispatches in one block; preserve the original vector on no change.
func xaAirOptHKnownCloInsts(insts any, i any, n any, caller any, targets any, acc any, changed any) any {
	if (i >= n) {
		if alTruthy(changed) {
			return xaAirListToVec(reverse(acc))
		} else {
			return insts
		}
	} else {
		ins := alVecRef(insts, i)
		next := xaAirOptHKnownCloInst(ins, caller, targets)
		return xaAirOptHKnownCloInsts(
			insts,
			alWrap((i + 1)),
			n,
			caller,
			targets,
			alCons(next, acc),
			alOr(changed, func() any { return (!(alEq(ins, next))) }),
		)
	}
}

// Find a local scalar tail target whose ABI already clears the multiple-value marker.
func xaAirOptHScalarTailTarget(term any, targets any) any {
	op := xaAirTermOp(term)
	if (alEqual(op, "tailcall") || alEqual(op, "tailcall.u")) {
		return alGet(targets, xaAirVCalleeName(xaAirTermArgs(term)))
	} else {
		return nil
	}
}

// Drop only the truncation-only guard on a fixed scalar target; preserve all real type guards.
func xaAirOptHScalarTailTerm(term any, targets any) any {
	if ((!(term == nil)) &&
		alEqual(xaAirTermAttrs(term), []any{[]any{"ret-guard", "any"}}) &&
		alTruthy(xaAirOptHScalarTailTarget(term, targets))) {
		return xaAirMkTerm(xaAirTermOp(term), xaAirTermArgs(term), xaAirTermSrc(term), nil)
	} else {
		return term
	}
}

// Collect only changed blocks so a function with no specialized calls needs no metadata rebuild.
func xaAirOptHKnownCloBlks(blocks any, b any, nb any, caller any, targets any, changes any) any {
	if (b >= nb) {
		return changes
	} else {
		blk := alVecRef(blocks, b)
		insts := xaAirBlkInsts(blk)
		term := xaAirBlkTerm(blk)
		i1 := xaAirOptHKnownCloInsts(insts, 0, alLen(insts), caller, targets, nil, nil)
		t1 := xaAirOptHScalarTailTerm(xaAirOptHKnownCloTerm(term, caller, targets), targets)
		return xaAirOptHKnownCloBlks(
			blocks,
			alWrap((b + 1)),
			nb,
			caller,
			targets,
			func() any { if (alEq(insts, i1) && alEq(term, t1)) { return changes }; return alPut(changes, b, xaAirMkBlk(b, xaAirBlkName(blk), xaAirBlkParams(blk), i1, t1, xaAirBlkAttrs(blk))) }(),
		)
	}
}

// Drop an unused known static closure. M4b materializes it as an address, not a heap allocation.
func xaAirOptHKnownCloDeadP(ins any, uses any, targets any) any {
	return alAnd(
		alEqual(xaAirInstOp(ins), "h.clo.new"),
		func() any {
			return alAnd(
				(alTail(xaAirInstArgs(ins)) == nil),
				func() any {
					return alAnd(
						alHas(targets, xaAirVCalleeName(xaAirInstArgs(ins))),
						func() any {
							return xaAirOptAllDstsUnusedP(xaAirInstDsts(ins), uses)
						},
					)
				},
			)
		},
	)
}

// Keep every live closure and all potentially allocating captured closures in the rebuilt block.
func xaAirOptHKnownCloLiveInsts(insts any, i any, n any, uses any, targets any, acc any) any {
	if (i >= n) {
		return xaAirListToVec(reverse(acc))
	} else {
		ins := alVecRef(insts, i)
		return xaAirOptHKnownCloLiveInsts(
			insts,
			alWrap((i + 1)),
			n,
			uses,
			targets,
			func() any { if alTruthy(xaAirOptHKnownCloDeadP(ins, uses, targets)) { return acc }; return alCons(ins, acc) }(),
		)
	}
}

// Remove now-unused static closure materializations only after counting uses across the whole rewritten CFG.
func xaAirOptHKnownCloLiveBlks(blocks any, b any, nb any, uses any, targets any, acc any) any {
	if (b >= nb) {
		return xaAirListToVec(reverse(acc))
	} else {
		blk := alVecRef(blocks, b)
		insts := xaAirBlkInsts(blk)
		next := xaAirOptHKnownCloLiveInsts(insts, 0, alLen(insts), uses, targets, nil)
		return xaAirOptHKnownCloLiveBlks(
			blocks,
			alWrap((b + 1)),
			nb,
			uses,
			targets,
			alCons(xaAirMkBlk(
				b,
				xaAirBlkName(blk),
				xaAirBlkParams(blk),
				next,
				xaAirBlkTerm(blk),
				xaAirBlkAttrs(blk),
			), acc),
		)
	}
}

// Keep the original function when dispatch cannot be made direct.
func xaAirOptHKnownCloFn(fn any, targets any) any {
	blocks := xaAirFnBlocks(fn)
	nb := alLen(blocks)
	changes := xaAirOptHKnownCloBlks(blocks, 0, nb, fn, targets, map[any]any{})
	if (alLen(changes) == 0) {
		return fn
	} else {
		rewritten := xaAirOptHMergeBlks(blocks, 0, nb, changes, nil)
		uses := xaAirOptCountUsesBlks(rewritten, 0, nb, map[any]any{})
		return xaAirOptRebuildFn(fn, xaAirOptHKnownCloLiveBlks(rewritten, 0, nb, uses, targets, nil))
	}
}

// Index closure targets as well as non-variadic scalar direct callees in the current namespace.
func xaAirOptHKnownCloTargets(funcs any, targets any) any {
	if (funcs == nil) {
		return targets
	} else {
		fn := alHead(funcs)
		rets := xaAirFnRets(fn)
		return xaAirOptHKnownCloTargets(
			alTail(funcs),
			func() any {
				if (alEqual(rets, []any{"val"}) &&
					alEqual(xaAirFnCaps(fn), 0) &&
					(!alTruthy(xaAirOptHInlineFnForbiddenAttrP(fn)))) {
					return alPut(targets, xaAirFnName(fn), fn)
				} else {
					return targets
				}
			}(),
		)
	}
}

// Apply static dispatch before inlining so newly direct calls can also be spliced.
func xaAirOptHKnownCloFns(funcs any, targets any, acc any) any {
	if (funcs == nil) {
		return reverse(acc)
	} else {
		return xaAirOptHKnownCloFns(
			alTail(funcs),
			targets,
			alCons(xaAirOptHKnownCloFn(alHead(funcs), targets), acc),
		)
	}
}

// Specialize static closures among local AIR-H definitions.
func xaAirOptHKnownCloLocal(funcs any) any {
	targets := xaAirOptHKnownCloTargets(funcs, map[any]any{})
	if (alLen(targets) == 0) {
		return funcs
	} else {
		return xaAirOptHKnownCloFns(funcs, targets, nil)
	}
}

// Specialize known scalar calls before the existing sequential AIR-H inliner.
func xaAirOptHInlineM4bFns(funcs any, dataKinds any) any {
	return xaAirOptHInlineLocalFns(xaAirOptHKnownCloLocal(funcs), dataKinds)
}

// Module-level AIR-H inlining pass, sharing immutable data with every function.
func xaAirOptHInlineMod(hmod any) any {
	if (!(pairp(hmod) && alEq(alHead(hmod), alSym("air-mod")))) {
		return hmod
	} else {
		funcs := xaAirModFuncs(hmod)
		dataKinds := xaAirOptHInlineBuildDataKinds(xaAirModData(hmod), map[any]any{})
		nfuns := xaAirOptHInlineLocalFns(funcs, dataKinds)
		if alEq(nfuns, funcs) {
			return hmod
		} else {
			return xaAirMkMod(xaAirModName(hmod), xaAirModData(hmod), nfuns, xaAirModAttrs(hmod))
		}
	}
}

// Public AIR-H Entry Points
// Maps each non-entry empty passthrough block's name to its jump target, the index that drives
// passthrough-only threading of empty join wrappers (such as `els_1 -> jump ifj_3`).
func xaAirOptHBuildPtMap(blocks any, b any, nb any, ptM any) any {
	if (b >= nb) {
		return ptM
	} else {
		blk := alVecRef(blocks, b)
		pt := func() any { if (b == 0) { return nil }; return xaAirOptLPassthruTarget(blk) }()
		return xaAirOptHBuildPtMap(
			blocks,
			alWrap((b + 1)),
			nb,
			func() any { if (pt == nil) { return ptM }; return alPut(ptM, xaAirBlkName(blk), pt) }(),
		)
	}
}

// Eliminates trivial empty passthrough blocks in AIR-H before fact narrowing and GVN, so empty join
// wrappers do not destroy branch facts or GVN availability across short-circuit `(and ...)` / `(or ...)` paths.
func xaAirOptHPassthruCore(blocks any) any {
	nb := alLen(blocks)
	ptM := xaAirOptHBuildPtMap(blocks, 0, nb, map[any]any{})
	if (alLen(ptM) == 0) {
		return alCons(blocks, nil)
	} else {
		return xaAirOptLThreadBlksOpt(blocks, 0, nb, ptM, map[any]any{}, true, nil, nil)
	}
}

// Registers newly appended PRE edge-split blocks into `blkidx` without scanning unchanged blocks.
func xaAirOptHPreBlkidx(blocks any, i any, nb any, blkidx any) any {
	if (i >= nb) {
		return blkidx
	} else {
		return xaAirOptHPreBlkidx(
			blocks,
			alWrap((i + 1)),
			nb,
			alPut(blkidx, xaAirBlkName(alVecRef(blocks, i)), i),
		)
	}
}

// Runs the full AIR-H optimization pipeline on a single function (passthrough cleanup, fact narrowing,
// GVN + jump threading, read-only PRE on threaded joins, constant folding, pruning, DCE, and iterative
// refolding over any CFG whose joins lost predecessors until no further branch folds).
func xaAirOptHFnWithLiterals(fn any, literals any) any {
	blocks0 := xaAirFnBlocks(fn)
	blkidx0 := xaAirFnBlkidx(fn)
	valtbl0 := xaAirFnValtbl(fn)
	pt := xaAirOptHPassthruCore(blocks0)
	fr := xaAirOptHFactsWithRpo(alHead(pt), blkidx0)
	rr0 := nth(2, fr)
	nbh := alLen(nth(0, fr))
	hasHnd := func() any { if (nbh <= 1) { return nil }; return xaAirOptHasHandlerP(nth(0, fr), 0, nbh) }()
	gv := xaAirOptGvnJt(nth(0, fr), blkidx0, rr0, true, valtbl0, hasHnd, true)
	pre := func() any { if alTruthy(nth(2, gv)) { return xaAirOptHPreAfterJt(nth(0, gv), blkidx0, valtbl0, hasHnd) }; return alCons(nth(0, gv), nil) }()
	preChg := alTail(pre)
	preBlks := alHead(pre)
	blkidx1 := func() any { if (alTruthy(preChg) && (alLen(preBlks) > nbh)) { return xaAirOptHPreBlkidx(preBlks, nbh, alLen(preBlks), blkidx0) }; return blkidx0 }()
	gvRr := func() any { if alTruthy(preChg) { return nil }; return nth(3, gv) }()
	cr := xaAirOptHCfoldWithRpo(
		preBlks,
		blkidx1,
		func() any { if (gvRr == nil) { return nil }; return alHead(gvRr) }(),
		literals,
	)
	pr := xaAirOptPruneUnreachableWithRpo(
		alHead(cr),
		blkidx1,
		func() any { if (alTruthy(preChg) || alTruthy(alTail(cr))) { return nil }; return gvRr }(),
	)
	hasHcase := alAnd(
		(!alTruthy(hasHnd)),
		func() any {
			return alAnd(
				(alLen(nth(0, pr)) > 1),
				func() any {
					return alAnd(
						(!(alEq(nth(3, pr), func() any { if (gvRr == nil) { return nil }; return alHead(gvRr) }()))),
						func() any {
							return xaAirOptRpoHasHcaseP(nth(3, pr), nth(0, pr))
						},
					)
				},
			)
		},
	)
	dr := xaAirOptDceAfterPrune(pr, alOr(hasHnd, func() any { return hasHcase }))
	rf := func() any {
		if (alTruthy(alTail(pt)) ||
			alTruthy(nth(2, gv)) ||
			alTruthy(preChg) ||
			alTruthy(alTail(cr)) ||
			alTruthy(nth(2, pr))) {
			return xaAirOptHRefoldLoop(alHead(dr), nth(1, pr), alWrap((alLen(alHead(dr)) + 2)), nil, literals)
		} else {
			return nil
		}
	}()
	if (pairp(rf) && alTruthy(nth(1, rf))) {
		return xaAirOptRebuildFnBi(fn, nth(0, rf), nth(2, rf))
	} else if (alTruthy(alTail(pt)) ||
		alTruthy(nth(1, fr)) ||
		alTruthy(nth(1, gv)) ||
		alTruthy(preChg) ||
		alTruthy(alTail(cr)) ||
		alTruthy(nth(2, pr)) ||
		alTruthy(alTail(dr))) {
		return xaAirOptRebuildFnBi(fn, alHead(dr), nth(1, pr))
	} else {
		return fn
	}
}

// Optimizes an isolated function without information about the enclosing module's data declarations.
func xaAirOptHFn(fn any) any {
	return xaAirOptHFnWithLiterals(fn, nil)
}

// Further AIR-H fact rounds over a CFG that the first round threaded, folded or pruned: a join that lost predecessors
// gives its parameters the facts of the remaining edge arguments, so type tests that only now became decidable fold,
// and cfold, pruning and DCE drop their dead tag-dispatch blocks (whose header or field loads on a now statically known
// kind the AIR verifier rejects). Returns (blocks . changed).
func xaAirOptHRefold(blocks any, blkidx any) any {
	r := xaAirOptHRefoldLoop(blocks, blkidx, alWrap((alLen(blocks) + 2)), nil, nil)
	return alCons(nth(0, r), nth(1, r))
}

// One refold round (facts, cfold, pruning, DCE), repeated while its cfold turns a `br` into a `jump` (pruning only
// follows such a fold): a join that fold strips of a predecessor gets its new facts from the next round's fact pass.
// Each repeat removes a `br`, so the rounds stay below the block count `fuel` starts from and reach the fixed point.
// Returns (blocks changed blkidx), `chg` saying an earlier round changed them and `blkidx` indexing the result.
func xaAirOptHRefoldLoop(blocks any, blkidx any, fuel int64, chg any, literals any) any {
	fr := xaAirOptHFactsWithRpo(blocks, blkidx)
	rr := nth(2, fr)
	if (nth(1, fr) == nil) {
		return []any{blocks, chg, blkidx}
	} else {
		fb := nth(0, fr)
		cr := xaAirOptHCfoldWithRpo(
			fb,
			blkidx,
			func() any { if (rr == nil) { return nil }; return alHead(rr) }(),
			literals,
		)
		pr := xaAirOptPruneUnreachableWithRpo(
			alHead(cr),
			blkidx,
			func() any { if alTruthy(alTail(cr)) { return nil }; return rr }(),
		)
		dr := xaAirOptDceWithRpo(nth(0, pr), nth(1, pr), nth(3, pr))
		if ((fuel > 0) &&
			(alTruthy(nth(2, pr)) ||
				(alTruthy(alTail(cr)) && alTruthy(xaAirOptHTermFoldedP(fb, alHead(cr), 0, alLen(fb)))))) {
			return xaAirOptHRefoldLoop(alHead(dr), nth(1, pr), alWrap((fuel - 1)), true, literals)
		} else {
			return []any{alHead(dr), true, nth(1, pr)}
		}
	}
}

// Tests whether AIR-H constant folding turned a terminator of blocks `b`..`nb`-1 into a jump: cfold keeps every
// terminator it does not fold `eq` to the one it read, so an identity change marks a removed CFG edge.
func xaAirOptHTermFoldedP(old any, new_2 any, b int64, nb int64) any {
	if (b >= nb) {
		return nil
	} else if (!(alEq(xaAirBlkTerm(alVecRef(old, b)), xaAirBlkTerm(alVecRef(new_2, b))))) {
		return true
	} else {
		return xaAirOptHTermFoldedP(old, new_2, alWrap((b + 1)), nb)
	}
}

// Applies the per-function AIR-H optimization pipeline across a module's function list.
func xaAirOptHFnsLoop(fns any, literals any, acc any) any {
	if (fns == nil) {
		return reverse(acc)
	} else {
		return xaAirOptHFnsLoop(
			alTail(fns),
			literals,
			alCons(xaAirOptHFnWithLiterals(alHead(fns), literals), acc),
		)
	}
}

// Runs the AIR-H module optimization pipeline: optional inlining, per-function passes, a second inline+cfold
// round so freshly-folded constants (such as devirted tailcalls now returning a `h.const (data vec_N)` leaf
// through a 1-block pure ADT constructor) can further propagate, and an effect fixpoint.
func xaAirOptHModOpts(hmod any, noInlineP any) any {
	if (!(pairp(hmod) && alEq(alHead(hmod), alSym("air-mod")))) {
		return xaAirErr("xa-air-opt-h-mod: expected air-mod record")
	} else {
		kinds := xaAirOptHInlineBuildDataKinds(xaAirModData(hmod), map[any]any{})
		literals := alGet(kinds, alSym("literal-vecs"))
		hmod1 := func() any { if alTruthy(noInlineP) { return hmod }; return xaAirOptHInlineMod(hmod) }()
		fns1 := xaAirOptHFnsLoop(xaAirModFuncs(hmod1), literals, nil)
		hmod2 := func() any { if alTruthy(noInlineP) { return hmod1 }; return xaAirOptHInlineMod(xaAirMkMod(xaAirModName(hmod1), xaAirModData(hmod1), fns1, xaAirModAttrs(hmod1))) }()
		fns2 := func() any { if alTruthy(noInlineP) { return fns1 }; return xaAirOptHFnsLoop(xaAirModFuncs(hmod2), literals, nil) }()
		privP := xaAirVHasAttrP(xaAirModAttrs(hmod2), "privileged")
		fns := xaAirLFixEffectsOpts(fns2, privP)
		return xaAirOk(xaAirMkMod(xaAirModName(hmod2), xaAirModData(hmod2), fns, xaAirModAttrs(hmod2)))
	}
}

// Public AIR-H module optimizer entry point with bounded inlining enabled.
func xaAirOptHMod(hmod any) any {
	return xaAirOptHModOpts(hmod, nil)
}

// Tag-0 & constant-i64 helpers
// Checks whether an i64 operand is provably a multiple of 8 (low 3 tag bits == 0) for tag0/mask optimizations.
func xaAirOptLOpTag0P(opnd any, tag0M any) any {
	if (!pairp(opnd)) {
		return nil
	} else {
		tag := alHead(opnd)
		if alEq(tag, alSym("imm-i")) {
			return (alMod(nth(1, opnd), 8) == 0)
		} else if alEq(tag, alSym("var")) {
			return alHas(tag0M, nth(1, opnd))
		} else {
			return nil
		}
	}
}

// Tail-recursive helper searching for an unsigned 64-bit power-of-two exponent in 1..63, or -1.
func xaAirOptU64Pow2ExpLoop(n any, p any, k any) any {
	if (k > 63) {
		return -1
	} else if (n == p) {
		return k
	} else if (n < p) {
		return -1
	} else {
		return xaAirOptU64Pow2ExpLoop(n, (p * 2), alWrap((k + 1)))
	}
}

// Returns the base-2 exponent for powers of two in 2..2^63, or -1; used by constant div/rem strength reduction.
func xaAirOptU64Pow2Exp(n any) any {
	if ((!numberp(n)) || f64p(n) || (n < 2)) {
		return -1
	} else {
		return xaAirOptU64Pow2ExpLoop(n, 2, 1)
	}
}

// Computes (ceil(log2(d)) . 2^ceil(log2(d))) for Granlund-Montgomery unsigned division magic synthesis.
func xaAirOptCeilLog2Pair(d any, p any, k any) any {
	if (d < p) {
		return alCons(k, p)
	} else {
		return xaAirOptCeilLog2Pair(d, (p * 2), alWrap((k + 1)))
	}
}

// Reinterprets a signed 64-bit integer as its unsigned [0, 2^64-1] value for udiv/urem constant folding.
func xaAirOptU64Wrap(n any) any {
	if (n < 0) {
		return (n + alBigInt("18446744073709551616"))
	} else {
		return n
	}
}

// Wraps an unsigned 64-bit value [0, 2^64-1] back into signed two's-complement 64-bit range.
func xaAirOptI64Wrap(n any) any {
	if (n >= alBigInt("9223372036854775808")) {
		return (n - alBigInt("18446744073709551616"))
	} else {
		return n
	}
}

// Allocates a fresh suffixed SSA or block name that does not collide with existing keys in valtbl.
func xaAirOptFreshVar(pfx any, id any, valtbl any) any {
	cand := alCat(pfx, numberToString(id))
	if ((!(valtbl == nil)) && alHas(valtbl, cand)) {
		return xaAirOptFreshVar(pfx, alWrap((id + 1)), valtbl)
	} else {
		return alCons(cand, alWrap((id + 1)))
	}
}

// Classifies an AIR-L val operand as statically 'k-nil or 'k-non-nil to detect boolean l.select patterns.
func xaAirOptValKind(opnd any, defM any) any {
	if (!pairp(opnd)) {
		return nil
	} else {
		tag := alHead(opnd)
		if alEq(tag, alSym("imm-nil")) {
			return alSym("k-nil")
		} else if (alEq(tag, alSym("imm-t")) ||
			alEq(tag, alSym("imm-sym")) ||
			alEq(tag, alSym("imm-i")) ||
			alEq(tag, alSym("imm-f")) ||
			alEq(tag, alSym("imm-str")) ||
			alEq(tag, alSym("imm-data"))) {
			return alSym("k-non-nil")
		} else if alEq(tag, alSym("var")) {
			d := alGet(defM, nth(1, opnd))
			if (d == nil) {
				return nil
			} else if alEq(alHead(d), alSym("const-nil")) {
				return alSym("k-nil")
			} else if (alEq(alHead(d), alSym("const-fix")) ||
				alEq(alHead(d), alSym("const-non-nil")) ||
				alEq(alHead(d), alSym("fix-word"))) {
				return alSym("k-non-nil")
			} else {
				return nil
			}
		} else {
			return nil
		}
	}
}

// Matches (l.eq v 7) or (l.ne v 7) (either argument order) representing a runtime nil-tag test.
func xaAirOptMatchEq7Var(opstr any, args any) any {
	if ((alEqual(opstr, "l.eq") || alEqual(opstr, "l.ne")) &&
		pairp(args) &&
		pairp(alTail(args)) &&
		(alTail(alTail(args)) == nil)) {
		a0 := nth(0, args)
		a1 := nth(1, args)
		if (alEq(xaAirVOpTag(a0), alSym("var")) &&
			alEq(xaAirVOpTag(a1), alSym("imm-i")) &&
			(xaAirVOpArg1(a1) == 7)) {
			return xaAirVOpArg1(a0)
		} else if (alEq(xaAirVOpTag(a1), alSym("var")) &&
			alEq(xaAirVOpTag(a0), alSym("imm-i")) &&
			(xaAirVOpArg1(a0) == 7)) {
			return xaAirVOpArg1(a1)
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Resolves an AIR-L i64 operand to a known integer constant from 'imm-i or the propagated ci64-m map.
func xaAirOptLOpConstI64(opnd any, ci64M any) any {
	if (!pairp(opnd)) {
		return nil
	} else {
		tag := alHead(opnd)
		if alEq(tag, alSym("imm-i")) {
			return alCons(true, nth(1, opnd))
		} else if alEq(tag, alSym("var")) {
			return xaSbGet(nth(1, opnd), ci64M)
		} else {
			return nil
		}
	}
}

// Constant-folds AIR-L binary i64 arithmetic/bitwise/shift ops when inputs and results fit in 61-bit fixnums.
func xaAirOptLEvalBin(opstr any, a any, b any) any {
	if (!(alTruthy(xaAirLFixnumFits(a)) && alTruthy(xaAirLFixnumFits(b)))) {
		return nil
	} else if alEqual(opstr, "l.add") {
		r := (a + b)
		if alTruthy(xaAirLFixnumFits(r)) {
			return alCons(true, r)
		} else {
			return nil
		}
	} else if alEqual(opstr, "l.sub") {
		r := (a - b)
		if alTruthy(xaAirLFixnumFits(r)) {
			return alCons(true, r)
		} else {
			return nil
		}
	} else if alEqual(opstr, "l.mul") {
		r := (a * b)
		if alTruthy(xaAirLFixnumFits(r)) {
			return alCons(true, r)
		} else {
			return nil
		}
	} else if alEqual(opstr, "l.and") {
		return alCons(true, (a & b))
	} else if alEqual(opstr, "l.or") {
		return alCons(true, (a | b))
	} else if alEqual(opstr, "l.xor") {
		return alCons(true, (a ^ b))
	} else if alEqual(opstr, "l.sar") {
		return alCons(true, alShr(a, b))
	} else if alEqual(opstr, "l.shr") {
		if (a >= 0) {
			return alCons(true, alShr(a, b))
		} else {
			return nil
		}
	} else if alEqual(opstr, "l.shl") {
		s := (b & 63)
		if (s == 0) {
			return alCons(true, a)
		} else if (a == 0) {
			return alCons(true, 0)
		} else if (s > 60) {
			return nil
		} else {
			r := (a * xaAirOptPow2Val(s, 1))
			if alTruthy(xaAirLFixnumFits(r)) {
				return alCons(true, r)
			} else {
				return nil
			}
		}
	} else {
		return nil
	}
}

// Constant-folds signed and unsigned AIR-L integer comparisons (l.eq..l.uge) on two integer constants.
func xaAirOptLEvalCmp(opstr any, a any, b any) any {
	if alEqual(opstr, "l.eq") {
		return alCons(true, (a == b))
	} else if alEqual(opstr, "l.ne") {
		return alCons(true, (!(a == b)))
	} else if alEqual(opstr, "l.lt") {
		return alCons(true, (a < b))
	} else if alEqual(opstr, "l.le") {
		return alCons(true, (a <= b))
	} else if alEqual(opstr, "l.gt") {
		return alCons(true, (a > b))
	} else if alEqual(opstr, "l.ge") {
		return alCons(true, (a >= b))
	} else if alEqual(opstr, "l.ult") {
		return alCons(true, xaAirOptU64Lt(a, b))
	} else if alEqual(opstr, "l.ule") {
		return alCons(true, alOr((a == b), func() any { return xaAirOptU64Lt(a, b) }))
	} else if alEqual(opstr, "l.ugt") {
		return alCons(true, xaAirOptU64Lt(b, a))
	} else if alEqual(opstr, "l.uge") {
		return alCons(true, alOr((a == b), func() any { return xaAirOptU64Lt(b, a) }))
	} else {
		return nil
	}
}

// Returns the static boolean truth value for reflexive integer comparisons (x op x).
func xaAirOptLSameCmpTruth(opstr any) any {
	if (alEqual(opstr, "l.eq") ||
		alEqual(opstr, "l.le") ||
		alEqual(opstr, "l.ge") ||
		alEqual(opstr, "l.ule") ||
		alEqual(opstr, "l.uge")) {
		return alCons(true, true)
	} else if (alEqual(opstr, "l.ne") ||
		alEqual(opstr, "l.lt") ||
		alEqual(opstr, "l.gt") ||
		alEqual(opstr, "l.ult") ||
		alEqual(opstr, "l.ugt")) {
		return alCons(true, nil)
	} else {
		return nil
	}
}

// Materializes a folded AIR-L b1 constant as (l.eq 0 0) for true or (l.eq 0 1) for false.
func xaAirOptLB1FoldInst(dsts any, src any, attrs any, truthP any) any {
	rhs := func() any { if alTruthy(truthP) { return []any{[]any{alSym("imm-i"), 0}, []any{alSym("imm-i"), 0}} }; return []any{[]any{alSym("imm-i"), 0}, []any{alSym("imm-i"), 1}} }()
	return xaAirMkInst(dsts, "l.eq", rhs, nil, src, attrs)
}

// Checks whether a val operand carries the "fix" fact, fast-pathing direct valtbl entries without map allocation.
func xaAirOptLValHasFixP(opnd any, valtbl any, blocks any) any {
	if (!(alEq(xaAirVOpTag(opnd), alSym("var")))) {
		return nil
	} else {
		vn := xaAirVOpArg1(opnd)
		ent := xaAirVValEntry(vn, valtbl)
		if (ent == nil) {
			return nil
		} else if alTruthy(xaAirVHasFactP(nth(2, ent), "fix")) {
			return true
		} else {
			op0 := nth(5, ent)
			op := func() any { if stringp(op0) { return op0 }; return alStr(op0) }()
			if (alEqual(op, "h.refine") || alEqual(op, "h.check")) {
				return xaAirVChainHasFactLoop(vn, "fix", valtbl, blocks, map[any]any{}, 0)
			} else {
				return nil
			}
		}
	}
}

// Predicate matching the AIR-L binary i64 arithmetic, bitwise, and shift opcodes handled by strength reduction.
func xaAirOptLBinOpP(opstr any) any {
	if ((alLen(opstr) < 3) || (!(alAt(opstr, 0) == 108))) {
		return nil
	} else {
		c2 := alAt(opstr, 2)
		if (c2 == 97) {
			return (alEqual(opstr, "l.add") || alEqual(opstr, "l.and"))
		} else if (c2 == 109) {
			return alEqual(opstr, "l.mul")
		} else if (c2 == 111) {
			return alEqual(opstr, "l.or")
		} else if (c2 == 115) {
			return (alEqual(opstr, "l.sub") ||
				alEqual(opstr, "l.shl") ||
				alEqual(opstr, "l.sar") ||
				alEqual(opstr, "l.shr"))
		} else if (c2 == 120) {
			return alEqual(opstr, "l.xor")
		} else {
			return nil
		}
	}
}

// Predicate matching the ten signed and unsigned AIR-L integer comparison opcodes.
func xaAirOptLCmpOpP(opstr any) any {
	if ((alLen(opstr) < 3) || (!(alAt(opstr, 0) == 108))) {
		return nil
	} else {
		c2 := alAt(opstr, 2)
		if (c2 == 101) {
			return alEqual(opstr, "l.eq")
		} else if (c2 == 103) {
			return (alEqual(opstr, "l.gt") || alEqual(opstr, "l.ge"))
		} else if (c2 == 108) {
			return (alEqual(opstr, "l.lt") || alEqual(opstr, "l.le"))
		} else if (c2 == 110) {
			return alEqual(opstr, "l.ne")
		} else if (c2 == 117) {
			return (alEqual(opstr, "l.ult") ||
				alEqual(opstr, "l.ule") ||
				alEqual(opstr, "l.ugt") ||
				alEqual(opstr, "l.uge"))
		} else {
			return nil
		}
	}
}

// Identify comparison results that the native backends already materialize as full-width 0 or 1.
func xaAirOptLCmpResultP(op any, valtbl any) any {
	return alAnd(
		alEq(xaAirVOpTag(op), alSym("var")),
		func() any {
			return func() any {
				defOp := alStr(nth(5, xaAirVValEntry(xaAirVOpArg1(op), valtbl)))
				return alOr(xaAirOptLCmpOpP(defOp), func() any { return alEqual(defOp, "l.fcmp") })
			}()
		},
	)
}

// Bypass an SSA count mask at the shift use. AIR reduces every shift count modulo 64,
// including shifts of narrow integers. Normal DCE handles an otherwise unused mask.
func xaAirOptLUnmaskShiftCount(op any, valtbl any, blocks any) any {
	if (!(alEq(xaAirVOpTag(op), alSym("var")))) {
		return op
	} else {
		ent := xaAirVValEntry(xaAirVOpArg1(op), valtbl)
		if (!(alEqual(alStr(nth(5, ent)), "l.and"))) {
			return op
		} else {
			blk := xaAirVBlkAt(blocks, nth(3, ent))
			ins := xaAirVInstAt(xaAirBlkInsts(blk), nth(4, ent))
			args := xaAirInstArgs(ins)
			a := nth(0, args)
			b := nth(1, args)
			if alEqual(a, []any{alSym("imm-i"), 63}) {
				return b
			} else if alEqual(b, []any{alSym("imm-i"), 63}) {
				return a
			} else {
				return op
			}
		}
	}
}

// Remove a nearby block from the remaining layout, rebuilding only the short prefix scanned.
func xaAirOptRemoveNearbyBlock(ord any, bid any, budget any, prefix any) any {
	if ((ord == nil) || (budget == 0)) {
		return nil
	} else if (alHead(ord) == bid) {
		return alCons(true, xaRevPrepend(prefix, alTail(ord)))
	} else {
		return xaAirOptRemoveNearbyBlock(alTail(ord), bid, alWrap((budget - 1)), alCons(alHead(ord), prefix))
	}
}

// Recognize a hot single-block loop whose body can fall through to the condition.
// Leave the exit immediately after the condition so the only loop branch is the backedge.
func xaAirOptLoopLayoutBody(head any, ord any, blks any, bmap any) any {
	term := xaAirBlkTerm(head)
	args := xaAirTermArgs(term)
	take := nth(1, args)
	if (alEqual(alStr(xaAirTermOp(term)), "br") && (xaAirVOpArg2(take) == nil)) {
		bodyId := alGet(bmap, xaAirVOpArg1(take))
		exitId := alGet(bmap, xaAirVOpArg1(nth(2, args)))
		rest := func() any { if ((bodyId == nil) || (bodyId == 0)) { return nil }; return xaAirOptRemoveNearbyBlock(ord, bodyId, 8, nil) }()
		if (pairp(alTail(rest)) && alEqual(alHead(alTail(rest)), exitId)) {
			body := xaAirVBlkAt(blks, bodyId)
			attrs := xaAirBlkAttrs(body)
			back := xaAirBlkTerm(body)
			if ((xaAirBlkParams(body) == nil) &&
				(!(alTruthy(xaAirVHasAttrP(attrs, "cold")))) &&
				(!(alTruthy(xaAirVHasAttrP(attrs, "handler")))) &&
				(!(alTruthy(xaAirVHasAttrP(attrs, "loop-header")))) &&
				alEqual(alStr(xaAirTermOp(back)), "jump") &&
				alEqual(xaAirVOpArg1(alHead(xaAirTermArgs(back))), xaAirBlkName(head))) {
				return alCons(bodyId, alTail(rest))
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

// Rotate native block layout while leaving every CFG edge and its copies in place.
// Record new loop-body alignment in the returned map for the x86-64 emitter.
func xaAirOptLoopLayout(ord any, blks any, bmap any, acc any, alignM any) any {
	if (ord == nil) {
		return alCons(reverse(acc), alignM)
	} else {
		bid := alHead(ord)
		blk := xaAirVBlkAt(blks, bid)
		attrs := xaAirBlkAttrs(blk)
		rot := func() any {
			if ((bid > 0) &&
				pairp(attrs) &&
				alTruthy(xaAirVHasAttrP(attrs, "loop-header")) &&
				(!(alTruthy(xaAirVHasAttrP(attrs, "cold")))) &&
				(!(alTruthy(xaAirVHasAttrP(attrs, "handler"))))) {
				return xaAirOptLoopLayoutBody(blk, alTail(ord), blks, bmap)
			} else {
				return nil
			}
		}()
		if (rot == nil) {
			return xaAirOptLoopLayout(alTail(ord), blks, bmap, alCons(bid, acc), alignM)
		} else {
			m := func() any { if (alignM == nil) { return map[any]any{} }; return alignM }()
			return xaAirOptLoopLayout(
				alTail(rot),
				blks,
				bmap,
				alCons(bid, alCons(alHead(rot), acc)),
				alPut(alPut(m, bid, alSym("head")), alHead(rot), alSym("body")),
			)
		}
	}
}

// Checks whether a single fact ("fix" or fixnum-bounded range) proves an i64 value fits in signed 61 bits.
func xaAirOptLFactFit61P(f any) any {
	if alEqual(f, "fix") {
		return true
	} else if (pairp(f) && alEqual(alHead(f), "range") && pairp(alTail(f)) && pairp(alTail(alTail(f)))) {
		return alAnd(xaAirLFixnumFits(nth(1, f)), func() any { return xaAirLFixnumFits(nth(2, f)) })
	} else {
		return nil
	}
}

// Checks whether any fact in a list proves an i64 value fits in signed 61 bits.
func xaAirOptLFactsFit61P(flist any) any {
	if (flist == nil) {
		return nil
	} else if alTruthy(xaAirOptLFactFit61P(alHead(flist))) {
		return true
	} else {
		return xaAirOptLFactsFit61P(alTail(flist))
	}
}

// Tests whether an i64 operand is provably signed 61-bit so (l.sar (l.shl x 3) 3) can safely fold to x.
func xaAirOptLOpFit61P(opnd any, fit61M any, valtbl any) any {
	if (!pairp(opnd)) {
		return nil
	} else {
		tag := alHead(opnd)
		if alEq(tag, alSym("imm-i")) {
			return xaAirLFixnumFits(nth(1, opnd))
		} else if alEq(tag, alSym("var")) {
			vn := nth(1, opnd)
			return alOr(alHas(fit61M, vn), func() any { return xaAirOptLFactsFit61P(xaAirVValFacts(vn, valtbl)) })
		} else {
			return nil
		}
	}
}

// Identifies instructions that may mutate heap memory or trigger GC/calls, invalidating intra-block f64 forwarding.
func xaAirOptLSrKillsMemP(ins any) any {
	op := xaAirInstOp(ins)
	opstr := alStr(op)
	info := xaAirOpInfo(op)
	if (info == nil) {
		return true
	} else {
		eff := xaAirOptInstEffWithInfo(ins, info)
		return alOr(
			xaAirVAnyCallOpP(opstr),
			func() any {
				return (alEqual(opstr, "h.mv.call") ||
					alEqual(opstr, "l.alloc.fill") ||
					alEqual(opstr, "l.store") ||
					alEqual(opstr, "l.storex") ||
					alEqual(opstr, "l.store.wb") ||
					alEqual(opstr, "l.store.rel") ||
					alEqual(opstr, "l.store.sc") ||
					alEqual(opstr, "l.memcpy") ||
					alEqual(opstr, "l.memset") ||
					alEqual(opstr, "l.tc.store") ||
					alEqual(opstr, "v.store") ||
					alEqual(opstr, "l.cas") ||
					alEqual(opstr, "l.xchg") ||
					alEqual(opstr, "l.xadd") ||
					alEqual(opstr, "l.sys") ||
					alEqual(opstr, "h.arena.enter") ||
					alEqual(opstr, "h.arena.exit") ||
					alEqual(opstr, "h.catch.enter") ||
					alEqual(opstr, "h.catch.exit") ||
					((!(alEqual(opstr, "l.alloc"))) && (!((eff & 130) == 0))))
			},
		)
	}
}

// Matches (l.val.bits (l.tag p k)) via def-m and returns tag k so (l.and ... 7) folds to a constant.
func xaAirOptLMatchTagValbits(xOp any, defM any) any {
	if (!(alEq(xaAirVOpTag(xOp), alSym("var")))) {
		return nil
	} else {
		dx := alGet(defM, xaAirVOpArg1(xOp))
		if ((!(dx == nil)) &&
			alEq(alHead(dx), alSym("val-bits")) &&
			alEq(xaAirVOpTag(nth(1, dx)), alSym("var"))) {
			dv := alGet(defM, xaAirVOpArg1(nth(1, dx)))
			if ((!(dv == nil)) && alEq(alHead(dv), alSym("tag"))) {
				return alCons(true, nth(2, dv))
			} else {
				return nil
			}
		} else {
			return nil
		}
	}
}

// Matches chained wrapping i64 l.add/l.sub with constants via def-m, returning (base-op combined-imm) when signed 32-bit.
func xaAirOptLMatchAddImm(opstr any, a0 any, a1 any, ca any, cb any, defM any) any {
	if ((alEqual(opstr, "l.add") || alEqual(opstr, "l.sub")) &&
		alEq(xaAirVOpTag(a0), alSym("var")) &&
		(!(cb == nil)) &&
		numberp(alTail(cb)) &&
		(!f64p(alTail(cb)))) {
		da := alGet(defM, xaAirVOpArg1(a0))
		if ((!(da == nil)) && alEq(alHead(da), alSym("add-imm"))) {
			d1 := nth(2, da)
			k2 := alTail(cb)
			comb := func() any { if alEqual(opstr, "l.add") { return (d1 + k2) }; return (d1 - k2) }()
			if ((comb >= -2147483648) && (comb <= 2147483647)) {
				return []any{nth(1, da), comb}
			} else {
				return nil
			}
		} else {
			return nil
		}
	} else if (alEqual(opstr, "l.add") &&
		alEq(xaAirVOpTag(a1), alSym("var")) &&
		(!(ca == nil)) &&
		numberp(alTail(ca)) &&
		(!f64p(alTail(ca)))) {
		db := alGet(defM, xaAirVOpArg1(a1))
		if ((!(db == nil)) && alEq(alHead(db), alSym("add-imm"))) {
			comb := (nth(2, db) + alTail(ca))
			if ((comb >= -2147483648) && (comb <= 2147483647)) {
				return []any{nth(1, db), comb}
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

// Matches an f64 l.load against a tracked f64 store to a fresh l.alloc (directly or via l.tag) for box forwarding.
func xaAirOptLMatchF64Load(args any, valtbl any, defM any, fstoreM any) any {
	mops := xaAirVMemOperands(args)
	mty := nth(0, mops)
	baseOp := nth(1, mops)
	offOp := nth(2, mops)
	if (((mty == nil) || alEqual(alStr(mty), "f64")) &&
		alEq(xaAirVOpTag(baseOp), alSym("var")) &&
		alEq(xaAirVOpTag(offOp), alSym("imm-i"))) {
		bname := xaAirVOpArg1(baseOp)
		loff := xaAirVOpArg1(offOp)
		dh := alGet(fstoreM, bname)
		if ((!(dh == nil)) && (loff == alHead(dh))) {
			return alTail(dh)
		} else {
			dv := alGet(defM, bname)
			if ((!(dv == nil)) &&
				alEq(alHead(dv), alSym("tag")) &&
				alEq(xaAirVOpTag(nth(1, dv)), alSym("var"))) {
				th := alGet(fstoreM, xaAirVOpArg1(nth(1, dv)))
				if ((!(th == nil)) && ((loff + nth(2, dv)) == alHead(th))) {
					return alTail(th)
				} else {
					return nil
				}
			} else {
				return nil
			}
		}
	} else {
		return nil
	}
}

// Tracks a single-entry f64 store to a freshly allocated l.alloc base at a constant offset for load forwarding.
func xaAirOptLUpdateFstore(args any, valtbl any, allocM any) any {
	if (allocM == nil) {
		return nil
	} else {
		mops := xaAirVMemOperands(args)
		mty := nth(0, mops)
		baseOp := nth(1, mops)
		offOp := nth(2, mops)
		valOp := nth(3, mops)
		if (((mty == nil) || alEqual(alStr(mty), "f64")) &&
			(!(valOp == nil)) &&
			alEqual(alStr(xaAirVOpType(valOp, valtbl)), "f64") &&
			alEq(xaAirVOpTag(baseOp), alSym("var")) &&
			alEq(xaAirVOpTag(offOp), alSym("imm-i")) &&
			alHas(allocM, xaAirVOpArg1(baseOp))) {
			return alPut(map[any]any{}, xaAirVOpArg1(baseOp), alCons(xaAirVOpArg1(offOp), valOp))
		} else {
			return nil
		}
	}
}

// Records a type-safe copy/immediate replacement in subst and propagates tag0, ci64, def, and fit61 metadata.
func xaAirOptLCopyToOp(d0 any, repOp any, d0ty any, valtbl any, tag0M any, ci64M any, defM any, fit61M any, subst any) any {
	isVar := alEq(xaAirVOpTag(repOp), alSym("var"))
	sameTy := alAnd(isVar, func() any { return alEqual(alStr(xaAirVOpType(repOp, valtbl)), d0ty) })
	isI64Imm := (alEqual(d0ty, "i64") && alEq(xaAirVOpTag(repOp), alSym("imm-i")))
	isF64Imm := (alEqual(d0ty, "f64") && alEq(xaAirVOpTag(repOp), alSym("imm-f")))
	canSubst := alOr(sameTy, func() any { return alOr(isI64Imm, func() any { return isF64Imm }) })
	nsubst := func() any { if alTruthy(canSubst) { return alPut(subst, d0, repOp) }; return subst }()
	ntag0 := func() any { if (alEqual(d0ty, "i64") && alTruthy(xaAirOptLOpTag0P(repOp, tag0M))) { return alPut(tag0M, d0, true) }; return tag0M }()
	rc := xaAirOptLOpConstI64(repOp, ci64M)
	nci64 := func() any { if (alEqual(d0ty, "i64") && (!(rc == nil))) { return alPut(ci64M, d0, alTail(rc)) }; return ci64M }()
	ndef := func() any {
		if alTruthy(isVar) {
			d := alGet(defM, xaAirVOpArg1(repOp))
			if (d == nil) {
				return defM
			} else {
				return alPut(defM, d0, d)
			}
		} else {
			return defM
		}
	}()
	nfit := func() any { if (alEqual(d0ty, "i64") && alTruthy(xaAirOptLOpFit61P(repOp, fit61M, valtbl))) { return alPut(fit61M, d0, true) }; return fit61M }()
	return []any{nsubst, ntag0, nci64, ndef, nfit}
}

// Strength-reduces unsigned l.udiv/l.urem by constant d>1 into shift/mask (pow2) or Granlund-Montgomery
// l.umulh multiply-shift sequences (with a - q*d subtraction for remainder).
func xaAirOptLEmitUdivremSr(isRem any, dsts any, a0 any, d any, facts any, src any, attrs any, valtbl any, tmpId any, acc any) any {
	p2k := xaAirOptU64Pow2Exp(d)
	if (p2k >= 1) {
		nins := func() any { if alTruthy(isRem) { return xaAirMkInst(dsts, "l.and", []any{a0, []any{alSym("imm-i"), (d - 1)}}, facts, src, attrs) }; return xaAirMkInst(dsts, "l.shr", []any{a0, []any{alSym("imm-i"), p2k}}, facts, src, attrs) }()
		return alCons(alCons(nins, acc), tmpId)
	} else {
		lp := xaAirOptCeilLog2Pair(d, 2, 1)
		l := alHead(lp)
		pL := alTail(lp)
		s := alWrap((l - 1))
		pS := alDiv(pL, 2)
		w64 := alBigInt("18446744073709551616")
		p64s := (w64 * pS)
		r2 := (d - alMod(p64s, d))
		nworst := ((w64 - 1) - alMod(w64, d))
		use2op := ((nworst * r2) < p64s)
		qr := func() any { if alTruthy(isRem) { return xaAirOptFreshVar("_sr_q_", tmpId, valtbl) }; return alCons(nil, tmpId) }()
		qv := alHead(qr)
		id1 := alTail(qr)
		qDsts := func() any { if alTruthy(isRem) { return []any{[]any{qv, "i64"}} }; return dsts }()
		qFacts := func() any { if alTruthy(isRem) { return nil }; return facts }()
		qAttrs := func() any { if alTruthy(isRem) { return nil }; return attrs }()
		qres := func() any {
			if alTruthy(use2op) {
				m2 := (alDiv(p64s, d) + 1)
				tr1 := xaAirOptFreshVar("_sr_t_", id1, valtbl)
				t1 := alHead(tr1)
				id2 := alTail(tr1)
				i1 := xaAirMkInst(
					[]any{[]any{t1, "i64"}},
					"l.umulh",
					[]any{a0, []any{alSym("imm-i"), m2}},
					nil,
					src,
					nil,
				)
				i2 := xaAirMkInst(
					qDsts,
					"l.shr",
					[]any{[]any{alSym("var"), t1}, []any{alSym("imm-i"), s}},
					qFacts,
					src,
					qAttrs,
				)
				return alCons(alCons(i2, alCons(i1, acc)), id2)
			} else {
				m1 := (alDiv((w64 * (pL - d)), d) + 1)
				tr1 := xaAirOptFreshVar("_sr_t_", id1, valtbl)
				t1 := alHead(tr1)
				tr2 := xaAirOptFreshVar("_sr_t_", alTail(tr1), valtbl)
				t2 := alHead(tr2)
				tr3 := xaAirOptFreshVar("_sr_t_", alTail(tr2), valtbl)
				t3 := alHead(tr3)
				tr4 := xaAirOptFreshVar("_sr_t_", alTail(tr3), valtbl)
				t4 := alHead(tr4)
				id2 := alTail(tr4)
				i1 := xaAirMkInst(
					[]any{[]any{t1, "i64"}},
					"l.umulh",
					[]any{a0, []any{alSym("imm-i"), m1}},
					nil,
					src,
					nil,
				)
				i2 := xaAirMkInst([]any{[]any{t2, "i64"}}, "l.sub", []any{a0, []any{alSym("var"), t1}}, nil, src, nil)
				i3 := xaAirMkInst(
					[]any{[]any{t3, "i64"}},
					"l.shr",
					[]any{[]any{alSym("var"), t2}, []any{alSym("imm-i"), 1}},
					nil,
					src,
					nil,
				)
				i4 := xaAirMkInst(
					[]any{[]any{t4, "i64"}},
					"l.add",
					[]any{[]any{alSym("var"), t1}, []any{alSym("var"), t3}},
					nil,
					src,
					nil,
				)
				i5 := xaAirMkInst(
					qDsts,
					"l.shr",
					[]any{[]any{alSym("var"), t4}, []any{alSym("imm-i"), s}},
					qFacts,
					src,
					qAttrs,
				)
				return alCons(alCons(i5, alCons(i4, alCons(i3, alCons(i2, alCons(i1, acc))))), id2)
			}
		}()
		if (!alTruthy(isRem)) {
			return qres
		} else {
			qdr := xaAirOptFreshVar("_sr_qd_", alTail(qres), valtbl)
			qd := alHead(qdr)
			ir1 := xaAirMkInst(
				[]any{[]any{qd, "i64"}},
				"l.mul",
				[]any{[]any{alSym("var"), qv}, []any{alSym("imm-i"), d}},
				nil,
				src,
				nil,
			)
			ir2 := xaAirMkInst(dsts, "l.sub", []any{a0, []any{alSym("var"), qd}}, facts, src, attrs)
			return alCons(alCons(ir2, alCons(ir1, alHead(qres))), alTail(qdr))
		}
	}
}

// Searches for the minimal shift and magic multiplier (s . m) for signed 64-bit division by constant d.
func xaAirOptSdivMagicLoop(d any, anc any, p any, p2 any) any {
	r := alMod(p2, d)
	e := (d - r)
	if ((p >= 127) || ((e * anc) < p2)) {
		return alCons(alWrap((p - 64)), alDiv((p2 + e), d))
	} else {
		return xaAirOptSdivMagicLoop(d, anc, alWrap((p + 1)), (p2 * 2))
	}
}

// Computes Hacker's Delight signed 64-bit division magic parameters for a positive constant divisor.
func xaAirOptSdivMagic(d any) any {
	h := alBigInt("9223372036854775808")
	anc := ((h - 1) - alMod(h, d))
	return xaAirOptSdivMagicLoop(d, anc, 64, alBigInt("18446744073709551616"))
}

// Truncate-toward-zero signed integer division matching x86-64 idiv semantics for l.sdiv constant folding.
func xaAirOptTruncSdiv(a any, d any) any {
	if (a >= 0) {
		return alDiv(a, d)
	} else {
		return (0 - alDiv((0 - a), d))
	}
}

// Truncate-toward-zero signed remainder matching x86-64 idiv semantics for l.srem constant folding.
func xaAirOptTruncSrem(a any, d any) any {
	if (a >= 0) {
		return alMod(a, d)
	} else {
		return (0 - alMod((0 - a), d))
	}
}

// Strength-reduces signed l.sdiv/l.srem by constant d>1 into sign-biased shifts (pow2) or l.mulh plus
// sign-correction sequences (with a - q*d subtraction for remainder).
func xaAirOptLEmitSdivremSr(isRem any, dsts any, a0 any, d any, facts any, src any, attrs any, valtbl any, tmpId any, acc any) any {
	p2k := xaAirOptU64Pow2Exp(d)
	qr := func() any { if alTruthy(isRem) { return xaAirOptFreshVar("_sr_sq_", tmpId, valtbl) }; return alCons(nil, tmpId) }()
	qv := alHead(qr)
	id1 := alTail(qr)
	qDsts := func() any { if alTruthy(isRem) { return []any{[]any{qv, "i64"}} }; return dsts }()
	qFacts := func() any { if alTruthy(isRem) { return nil }; return facts }()
	qAttrs := func() any { if alTruthy(isRem) { return nil }; return attrs }()
	if (p2k >= 1) {
		qres := func() any {
			if (p2k == 1) {
				tr1 := xaAirOptFreshVar("_sr_st_", id1, valtbl)
				t1 := alHead(tr1)
				tr2 := xaAirOptFreshVar("_sr_st_", alTail(tr1), valtbl)
				t2 := alHead(tr2)
				id2 := alTail(tr2)
				i1 := xaAirMkInst(
					[]any{[]any{t1, "i64"}},
					"l.shr",
					[]any{a0, []any{alSym("imm-i"), 63}},
					nil,
					src,
					nil,
				)
				i2 := xaAirMkInst([]any{[]any{t2, "i64"}}, "l.add", []any{a0, []any{alSym("var"), t1}}, nil, src, nil)
				i3 := xaAirMkInst(
					qDsts,
					"l.sar",
					[]any{[]any{alSym("var"), t2}, []any{alSym("imm-i"), 1}},
					qFacts,
					src,
					qAttrs,
				)
				return alCons(alCons(i3, alCons(i2, alCons(i1, acc))), id2)
			} else {
				tr1 := xaAirOptFreshVar("_sr_st_", id1, valtbl)
				t1 := alHead(tr1)
				tr2 := xaAirOptFreshVar("_sr_st_", alTail(tr1), valtbl)
				t2 := alHead(tr2)
				tr3 := xaAirOptFreshVar("_sr_st_", alTail(tr2), valtbl)
				t3 := alHead(tr3)
				id2 := alTail(tr3)
				i1 := xaAirMkInst(
					[]any{[]any{t1, "i64"}},
					"l.sar",
					[]any{a0, []any{alSym("imm-i"), 63}},
					nil,
					src,
					nil,
				)
				i2 := xaAirMkInst(
					[]any{[]any{t2, "i64"}},
					"l.shr",
					[]any{[]any{alSym("var"), t1}, []any{alSym("imm-i"), alWrap((64 - p2k))}},
					nil,
					src,
					nil,
				)
				i3 := xaAirMkInst([]any{[]any{t3, "i64"}}, "l.add", []any{a0, []any{alSym("var"), t2}}, nil, src, nil)
				i4 := xaAirMkInst(
					qDsts,
					"l.sar",
					[]any{[]any{alSym("var"), t3}, []any{alSym("imm-i"), p2k}},
					qFacts,
					src,
					qAttrs,
				)
				return alCons(alCons(i4, alCons(i3, alCons(i2, alCons(i1, acc)))), id2)
			}
		}()
		if (!alTruthy(isRem)) {
			return qres
		} else {
			qdr := xaAirOptFreshVar("_sr_sqd_", alTail(qres), valtbl)
			qd := alHead(qdr)
			ir1 := xaAirMkInst(
				[]any{[]any{qd, "i64"}},
				"l.shl",
				[]any{[]any{alSym("var"), qv}, []any{alSym("imm-i"), p2k}},
				nil,
				src,
				nil,
			)
			ir2 := xaAirMkInst(dsts, "l.sub", []any{a0, []any{alSym("var"), qd}}, facts, src, attrs)
			return alCons(alCons(ir2, alCons(ir1, alHead(qres))), alTail(qdr))
		}
	} else {
		mg := xaAirOptSdivMagic(d)
		s := alHead(mg)
		ms := xaAirOptI64Wrap(alTail(mg))
		tr0 := xaAirOptFreshVar("_sr_sm_", id1, valtbl)
		t0 := alHead(tr0)
		id2 := alTail(tr0)
		i0 := xaAirMkInst(
			[]any{[]any{t0, "i64"}},
			"l.mulh",
			[]any{a0, []any{alSym("imm-i"), ms}},
			nil,
			src,
			nil,
		)
		acc0 := alCons(i0, acc)
		fixPair := func() any {
			if (ms < 0) {
				tr1 := xaAirOptFreshVar("_sr_sm_", id2, valtbl)
				t1 := alHead(tr1)
				ia := xaAirMkInst([]any{[]any{t1, "i64"}}, "l.add", []any{[]any{alSym("var"), t0}, a0}, nil, src, nil)
				return []any{t1, alCons(ia, acc0), alTail(tr1)}
			} else {
				return []any{t0, acc0, id2}
			}
		}()
		v1 := nth(0, fixPair)
		acc1 := nth(1, fixPair)
		id3 := nth(2, fixPair)
		shPair := func() any {
			if (s > 0) {
				tr2 := xaAirOptFreshVar("_sr_sm_", id3, valtbl)
				t2 := alHead(tr2)
				ish := xaAirMkInst(
					[]any{[]any{t2, "i64"}},
					"l.sar",
					[]any{[]any{alSym("var"), v1}, []any{alSym("imm-i"), s}},
					nil,
					src,
					nil,
				)
				return []any{t2, alCons(ish, acc1), alTail(tr2)}
			} else {
				return []any{v1, acc1, id3}
			}
		}()
		v2 := nth(0, shPair)
		acc2 := nth(1, shPair)
		id4 := nth(2, shPair)
		trs := xaAirOptFreshVar("_sr_ss_", id4, valtbl)
		ts := alHead(trs)
		id5 := alTail(trs)
		isgn := xaAirMkInst(
			[]any{[]any{ts, "i64"}},
			"l.shr",
			[]any{a0, []any{alSym("imm-i"), 63}},
			nil,
			src,
			nil,
		)
		iq := xaAirMkInst(
			qDsts,
			"l.add",
			[]any{[]any{alSym("var"), v2}, []any{alSym("var"), ts}},
			qFacts,
			src,
			qAttrs,
		)
		qres := alCons(alCons(iq, alCons(isgn, acc2)), id5)
		if (!alTruthy(isRem)) {
			return qres
		} else {
			qdr := xaAirOptFreshVar("_sr_sqd_", alTail(qres), valtbl)
			qd := alHead(qdr)
			ir1 := xaAirMkInst(
				[]any{[]any{qd, "i64"}},
				"l.mul",
				[]any{[]any{alSym("var"), qv}, []any{alSym("imm-i"), d}},
				nil,
				src,
				nil,
			)
			ir2 := xaAirMkInst(dsts, "l.sub", []any{a0, []any{alSym("var"), qd}}, facts, src, attrs)
			return alCons(alCons(ir2, alCons(ir1, alHead(qres))), alTail(qdr))
		}
	}
}

// Finds the b1 underlying an i64 zero-extension tested against a bit constant.
func xaAirOptLMatchZextB1(op any, a any, b any, ca any, cb any, defM any) any {
	if (alEqual(op, "l.eq") || alEqual(op, "l.ne")) {
		rhsConst := ((!(cb == nil)) && alEq(xaAirVOpTag(a), alSym("var")))
		lhsConst := ((!(ca == nil)) && alEq(xaAirVOpTag(b), alSym("var")))
		d := func() any {
			if alTruthy(rhsConst) {
				return alGet(defM, xaAirVOpArg1(a))
			} else if alTruthy(lhsConst) {
				return alGet(defM, xaAirVOpArg1(b))
			} else {
				return nil
			}
		}()
		k := func() any { if alTruthy(rhsConst) { return cb }; return ca }()
		if (pairp(d) &&
			alEq(alHead(d), alSym("zext-b1")) &&
			(!(k == nil)) &&
			((alTail(k) == 0) || (alTail(k) == 1))) {
			return alCons(nth(1, d), alEq(alEqual(op, "l.eq"), (alTail(k) == 1)))
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Appends an instruction into the lazy-copied block accumulator, materializing the prefix only on first edit.
func xaAirOptLSrAcc(insts any, i any, ins any, acc any, chg any, newChg any) any {
	if alTruthy(chg) {
		return alCons(ins, acc)
	} else if alTruthy(newChg) {
		return alCons(ins, xaAirOptGvnPrefix(insts, 0, i, nil))
	} else {
		return nil
	}
}

// Intra-block AIR-L strength reduction and simplification: constant folding, algebraic identities, tag0/fit61
// tracking, val.bits/fix.word and sar/shl round-trips, add/sub reassociation, f64 box forwarding, and div/rem lowering.
// local
func xaAirOptLSrInsts(insts []any, i int64, n int64, valtbl any, blocks any, tag0M any, ci64M any, cb1M any, notB1M any, defM any, subst any, ext any, tmpId any, acc any, chg any) any {
	if (i >= n) {
		return []any{
			func() any { if alTruthy(chg) { return xaAirListToVec(reverse(acc)) }; return insts }(),
			tag0M,
			ci64M,
			cb1M,
			notB1M,
			defM,
			subst,
			nth(0, ext),
			tmpId,
			chg,
			((!(nth(1, ext) == nil)) && alHas(nth(1, ext), "__hcase__")),
		}
	} else {
		orig := alVecRef(insts, i)
		ins := func() any { if (alLen(subst) == 0) { return orig }; return xaAirOptSubstInst(orig, subst) }()
		subChg := (!(alEq(ins, orig)))
		ia := func() any { if pairp(ins) { return alTail(ins) }; return nil }()
		dsts := func() any { if pairp(ia) { return alHead(ia) }; return nil }()
		ib := func() any { if pairp(ia) { return alTail(ia) }; return nil }()
		iop := func() any { if pairp(ib) { return alHead(ib) }; return nil }()
		ic := func() any { if pairp(ib) { return alTail(ib) }; return nil }()
		iargs := func() any { if pairp(ic) { return alHead(ic) }; return nil }()
		id := func() any { if pairp(ic) { return alTail(ic) }; return nil }()
		ifacts := func() any { if pairp(id) { return alHead(id) }; return nil }()
		ie := func() any { if pairp(id) { return alTail(id) }; return nil }()
		isrc := func() any { if pairp(ie) { return alHead(ie) }; return nil }()
		ig := func() any { if pairp(ie) { return alTail(ie) }; return nil }()
		iattrs := func() any { if pairp(ig) { return alHead(ig) }; return nil }()
		d0 := func() any { if pairp(dsts) { return xaAirVDstName(alHead(dsts)) }; return nil }()
		fit61M := nth(0, ext)
		allocM := nth(1, ext)
		fstoreM := nth(2, ext)
		if (!stringp(d0)) {
			op := iop
			opstr := func() any { if stringp(op) { return op }; return alStr(op) }()
			nalloc := func() any { if alEqual(opstr, "h.case") { return alPut(func() any { if (allocM == nil) { return map[any]any{} }; return allocM }(), "__hcase__", true) }; return allocM }()
			nfstore := func() any {
				if alEqual(opstr, "l.store") {
					return xaAirOptLUpdateFstore(iargs, valtbl, nalloc)
				} else if ((!(fstoreM == nil)) && alTruthy(xaAirOptLSrKillsMemP(ins))) {
					return nil
				} else {
					return fstoreM
				}
			}()
			next := func() any { if (alEq(nfstore, fstoreM) && alEq(nalloc, allocM)) { return ext }; return []any{fit61M, nalloc, nfstore} }()
			nchg := alOr(chg, func() any { return subChg })
			return xaAirOptLSrInsts(
				insts,
				alWrap((i + 1)),
				n,
				valtbl,
				blocks,
				tag0M,
				ci64M,
				cb1M,
				notB1M,
				defM,
				subst,
				next,
				tmpId,
				xaAirOptLSrAcc(insts, i, ins, acc, chg, subChg),
				nchg,
			)
		} else {
			op := iop
			opstr := func() any { if stringp(op) { return op }; return alStr(op) }()
			olen := alLen(opstr)
			c0 := func() any { if (olen >= 3) { return alAt(opstr, 0) }; return 0 }()
			c2 := func() any { if (olen >= 3) { return alAt(opstr, 2) }; return 0 }()
			args0 := iargs
			count0 := func() any {
				if ((c0 == 108) &&
					(c2 == 115) &&
					(alEqual(opstr, "l.shl") || alEqual(opstr, "l.shr") || alEqual(opstr, "l.sar"))) {
					return nth(1, args0)
				} else {
					return nil
				}
			}()
			count1 := func() any { if (count0 == nil) { return nil }; return xaAirOptLUnmaskShiftCount(count0, valtbl, blocks) }()
			args := func() any { if alEq(count0, count1) { return args0 }; return []any{alHead(args0), xaAirOptSubstOp(count1, subst)} }()
			facts := ifacts
			attrs := iattrs
			subChg_2 := alOr(subChg, func() any { return (!(alEq(args, args0))) })
			ins_2 := func() any { if alEq(args, args0) { return ins }; return xaAirMkInst(dsts, op, args, facts, isrc, attrs) }()
			fstore1 := func() any { if ((!(fstoreM == nil)) && alTruthy(xaAirOptLSrKillsMemP(ins_2))) { return nil }; return fstoreM }()
			ext1 := func() any { if alEq(fstore1, fstoreM) { return ext }; return []any{fit61M, allocM, fstore1} }()
			accKeep := xaAirOptLSrAcc(insts, i, ins_2, acc, chg, subChg_2)
			nchgKeep := alOr(chg, func() any { return subChg_2 })
			if (c0 == 104) {
				if ((c2 == 99) && alEqual(opstr, "h.const") && pairp(args)) {
					a0 := nth(0, args)
					atag := xaAirVOpTag(a0)
					if (alEq(atag, alSym("imm-i")) && alTruthy(xaAirLFixnumFits(xaAirVOpArg1(a0)))) {
						nval := xaAirVOpArg1(a0)
						nfacts := xaAirOptFactsAdd(facts, "fix")
						fchg := (!(alEqual(nfacts, facts)))
						nins := func() any { if alTruthy(fchg) { return xaAirMkInst(dsts, op, args, nfacts, isrc, attrs) }; return ins_2 }()
						ndef := alPut(defM, d0, []any{alSym("const-fix"), nval})
						return xaAirOptLSrInsts(
							insts,
							alWrap((i + 1)),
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
							xaAirOptLSrAcc(insts, i, nins, acc, chg, alOr(subChg_2, func() any { return fchg })),
							alOr(nchgKeep, func() any { return fchg }),
						)
					} else if alEq(atag, alSym("imm-nil")) {
						ndef := alPut(defM, d0, []any{alSym("const-nil")})
						return xaAirOptLSrInsts(
							insts,
							alWrap((i + 1)),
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
							accKeep,
							nchgKeep,
						)
					} else if (alEq(atag, alSym("imm-t")) ||
						alEq(atag, alSym("imm-sym")) ||
						alEq(atag, alSym("imm-i")) ||
						alEq(atag, alSym("imm-f")) ||
						alEq(atag, alSym("imm-str")) ||
						alEq(atag, alSym("imm-data"))) {
						ndef := alPut(defM, d0, []any{alSym("const-non-nil")})
						return xaAirOptLSrInsts(
							insts,
							alWrap((i + 1)),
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
							accKeep,
							nchgKeep,
						)
					} else {
						return xaAirOptLSrInsts(
							insts,
							alWrap((i + 1)),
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
							accKeep,
							nchgKeep,
						)
					}
				} else if ((c2 == 99) && alEqual(opstr, "h.case")) {
					return xaAirOptLSrInsts(
						insts,
						alWrap((i + 1)),
						n,
						valtbl,
						blocks,
						tag0M,
						ci64M,
						cb1M,
						notB1M,
						defM,
						subst,
						[]any{
							fit61M,
							alPut(func() any { if (allocM == nil) { return map[any]any{} }; return allocM }(), "__hcase__", true),
							fstore1,
						},
						tmpId,
						accKeep,
						nchgKeep,
					)
				} else {
					return xaAirOptLSrInsts(
						insts,
						alWrap((i + 1)),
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
						accKeep,
						nchgKeep,
					)
				}
			} else if (!(c0 == 108)) {
				return xaAirOptLSrInsts(
					insts,
					alWrap((i + 1)),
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
					accKeep,
					nchgKeep,
				)
			} else if ((c2 == 118) && alEqual(opstr, "l.val.bits") && pairp(args)) {
				a0 := nth(0, args)
				a0IsVar := alEq(xaAirVOpTag(a0), alSym("var"))
				d := func() any { if alTruthy(a0IsVar) { return alGet(defM, xaAirVOpArg1(a0)) }; return nil }()
				if ((!(d == nil)) && alEq(alHead(d), alSym("fix-word"))) {
					wOp := nth(1, d)
					if alTruthy(xaAirOptLOpTag0P(wOp, tag0M)) {
						cr := xaAirOptLCopyToOp(d0, wOp, "i64", valtbl, tag0M, ci64M, defM, fit61M, subst)
						next := []any{nth(4, cr), allocM, fstore1}
						return xaAirOptLSrInsts(
							insts,
							alWrap((i + 1)),
							n,
							valtbl,
							blocks,
							nth(1, cr),
							nth(2, cr),
							cb1M,
							notB1M,
							nth(3, cr),
							nth(0, cr),
							next,
							tmpId,
							xaAirOptLSrAcc(insts, i, ins_2, acc, chg, true),
							true,
						)
					} else {
						return xaAirOptLSrInsts(
							insts,
							alWrap((i + 1)),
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
							accKeep,
							nchgKeep,
						)
					}
				} else if ((!(d == nil)) && alEq(alHead(d), alSym("const-fix"))) {
					w := (nth(1, d) * 8)
					nins := xaAirMkInst(
						dsts,
						"l.add",
						[]any{[]any{alSym("imm-i"), w}, []any{alSym("imm-i"), 0}},
						facts,
						isrc,
						attrs,
					)
					nsubst := alPut(subst, d0, []any{alSym("imm-i"), w})
					nci64 := alPut(ci64M, d0, w)
					ntag0 := alPut(tag0M, d0, true)
					nfit := func() any { if alTruthy(xaAirLFixnumFits(w)) { return alPut(fit61M, d0, true) }; return fit61M }()
					return xaAirOptLSrInsts(
						insts,
						alWrap((i + 1)),
						n,
						valtbl,
						blocks,
						ntag0,
						nci64,
						cb1M,
						notB1M,
						defM,
						nsubst,
						[]any{nfit, allocM, fstore1},
						tmpId,
						xaAirOptLSrAcc(insts, i, nins, acc, chg, true),
						true,
					)
				} else if (alEq(xaAirVOpTag(a0), alSym("imm-nil")) ||
					((!(d == nil)) && alEq(alHead(d), alSym("const-nil")))) {
					nins := xaAirMkInst(
						dsts,
						"l.add",
						[]any{[]any{alSym("imm-i"), 7}, []any{alSym("imm-i"), 0}},
						facts,
						isrc,
						attrs,
					)
					nsubst := alPut(subst, d0, []any{alSym("imm-i"), 7})
					nci64 := alPut(ci64M, d0, 7)
					nfit := alPut(fit61M, d0, true)
					return xaAirOptLSrInsts(
						insts,
						alWrap((i + 1)),
						n,
						valtbl,
						blocks,
						tag0M,
						nci64,
						cb1M,
						notB1M,
						defM,
						nsubst,
						[]any{nfit, allocM, fstore1},
						tmpId,
						xaAirOptLSrAcc(insts, i, nins, acc, chg, true),
						true,
					)
				} else if alTruthy(xaAirOptLValHasFixP(a0, valtbl, blocks)) {
					ntag0 := alPut(tag0M, d0, true)
					ndef := alPut(defM, d0, []any{alSym("val-bits"), a0})
					return xaAirOptLSrInsts(
						insts,
						alWrap((i + 1)),
						n,
						valtbl,
						blocks,
						ntag0,
						ci64M,
						cb1M,
						notB1M,
						ndef,
						subst,
						ext1,
						tmpId,
						accKeep,
						nchgKeep,
					)
				} else {
					ndef := alPut(defM, d0, []any{alSym("val-bits"), a0})
					return xaAirOptLSrInsts(
						insts,
						alWrap((i + 1)),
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
						accKeep,
						nchgKeep,
					)
				}
			} else if ((c2 == 102) && alEqual(opstr, "l.fix.word") && pairp(args)) {
				a0 := nth(0, args)
				a0IsVar := alEq(xaAirVOpTag(a0), alSym("var"))
				d := func() any { if alTruthy(a0IsVar) { return alGet(defM, xaAirVOpArg1(a0)) }; return nil }()
				if ((!(d == nil)) &&
					alEq(alHead(d), alSym("val-bits")) &&
					alTruthy(xaAirOptLValHasFixP(nth(1, d), valtbl, blocks))) {
					xOp := nth(1, d)
					cr := xaAirOptLCopyToOp(d0, xOp, "val", valtbl, tag0M, ci64M, defM, fit61M, subst)
					return xaAirOptLSrInsts(
						insts,
						alWrap((i + 1)),
						n,
						valtbl,
						blocks,
						nth(1, cr),
						nth(2, cr),
						cb1M,
						notB1M,
						nth(3, cr),
						nth(0, cr),
						ext1,
						tmpId,
						xaAirOptLSrAcc(insts, i, ins_2, acc, chg, true),
						true,
					)
				} else if alTruthy(xaAirOptLOpTag0P(a0, tag0M)) {
					hasT0 := xaAirOptTagsHasP(attrs, "tag0")
					nattrs := func() any { if alTruthy(hasT0) { return attrs }; return xaAirOptAttrsSet(attrs, "tag0", true) }()
					nins := func() any { if alTruthy(hasT0) { return ins_2 }; return xaAirMkInst(dsts, op, args, facts, isrc, nattrs) }()
					ndef := alPut(defM, d0, []any{alSym("fix-word"), a0})
					return xaAirOptLSrInsts(
						insts,
						alWrap((i + 1)),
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
						xaAirOptLSrAcc(
							insts,
							i,
							nins,
							acc,
							chg,
							alOr(subChg_2, func() any { return (!alTruthy(hasT0)) }),
						),
						alOr(nchgKeep, func() any { return (!alTruthy(hasT0)) }),
					)
				} else {
					ndef := alPut(defM, d0, []any{alSym("fix-word"), a0})
					return xaAirOptLSrInsts(
						insts,
						alWrap((i + 1)),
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
						accKeep,
						nchgKeep,
					)
				}
			} else if ((c2 == 97) && alEqual(opstr, "l.alloc")) {
				return xaAirOptLSrInsts(
					insts,
					alWrap((i + 1)),
					n,
					valtbl,
					blocks,
					tag0M,
					ci64M,
					cb1M,
					notB1M,
					defM,
					subst,
					[]any{
						fit61M,
						alPut(func() any { if (allocM == nil) { return map[any]any{} }; return allocM }(), d0, true),
						fstore1,
					},
					tmpId,
					accKeep,
					nchgKeep,
				)
			} else if ((c2 == 116) &&
				alEqual(opstr, "l.tag") &&
				pairp(args) &&
				pairp(alTail(args)) &&
				alEq(xaAirVOpTag(nth(1, args)), alSym("imm-i"))) {
				ndef := alPut(defM, d0, []any{alSym("tag"), nth(0, args), xaAirVOpArg1(nth(1, args))})
				return xaAirOptLSrInsts(
					insts,
					alWrap((i + 1)),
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
					accKeep,
					nchgKeep,
				)
			} else if ((c2 == 108) &&
				alEqual(opstr, "l.load") &&
				(!(fstore1 == nil)) &&
				alEqual(alStr(xaAirVDstType(alHead(dsts))), "f64") &&
				pairp(args)) {
				fwd := xaAirOptLMatchF64Load(args, valtbl, defM, fstore1)
				if (fwd == nil) {
					return xaAirOptLSrInsts(
						insts,
						alWrap((i + 1)),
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
						accKeep,
						nchgKeep,
					)
				} else {
					cr := xaAirOptLCopyToOp(d0, fwd, "f64", valtbl, tag0M, ci64M, defM, fit61M, subst)
					return xaAirOptLSrInsts(
						insts,
						alWrap((i + 1)),
						n,
						valtbl,
						blocks,
						nth(1, cr),
						nth(2, cr),
						cb1M,
						notB1M,
						nth(3, cr),
						nth(0, cr),
						ext1,
						tmpId,
						xaAirOptLSrAcc(insts, i, ins_2, acc, chg, true),
						true,
					)
				}
			} else if ((c2 == 117) &&
				alEqual(alStr(xaAirVDstType(alHead(dsts))), "i64") &&
				(alEqual(opstr, "l.udiv") || alEqual(opstr, "l.urem")) &&
				pairp(args) &&
				pairp(alTail(args)) &&
				alEqual(alStr(xaAirVOpType(nth(0, args), valtbl)), "i64")) {
				a0 := nth(0, args)
				a1 := nth(1, args)
				ca := xaAirOptLOpConstI64(a0, ci64M)
				cb := xaAirOptLOpConstI64(a1, ci64M)
				d := func() any { if (cb == nil) { return nil }; return alTail(cb) }()
				dOk := ((!(d == nil)) && numberp(d) && (!f64p(d)) && (d > 0) && (d < alBigInt("18446744073709551616")))
				isRem := alEqual(opstr, "l.urem")
				if (!alTruthy(dOk)) {
					return xaAirOptLSrInsts(
						insts,
						alWrap((i + 1)),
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
						accKeep,
						nchgKeep,
					)
				} else if ((!(ca == nil)) &&
					numberp(alTail(ca)) &&
					(!f64p(alTail(ca))) &&
					(xaAirOptU64Wrap(alTail(ca)) >= 0) &&
					(xaAirOptU64Wrap(alTail(ca)) < alBigInt("18446744073709551616"))) {
					ua := xaAirOptU64Wrap(alTail(ca))
					urv := func() any { if alTruthy(isRem) { return alMod(ua, d) }; return alDiv(ua, d) }()
					rv := xaAirOptI64Wrap(urv)
					nins := xaAirMkInst(
						dsts,
						"l.add",
						[]any{[]any{alSym("imm-i"), rv}, []any{alSym("imm-i"), 0}},
						facts,
						isrc,
						attrs,
					)
					nsubst := alPut(subst, d0, []any{alSym("imm-i"), rv})
					nci64 := alPut(ci64M, d0, rv)
					ntag0 := func() any { if (alMod(rv, 8) == 0) { return alPut(tag0M, d0, true) }; return tag0M }()
					nfit := func() any { if alTruthy(xaAirLFixnumFits(rv)) { return alPut(fit61M, d0, true) }; return fit61M }()
					return xaAirOptLSrInsts(
						insts,
						alWrap((i + 1)),
						n,
						valtbl,
						blocks,
						ntag0,
						nci64,
						cb1M,
						notB1M,
						defM,
						nsubst,
						[]any{nfit, allocM, fstore1},
						tmpId,
						xaAirOptLSrAcc(insts, i, nins, acc, chg, true),
						true,
					)
				} else if (d == 1) {
					if alTruthy(isRem) {
						nins := xaAirMkInst(
							dsts,
							"l.add",
							[]any{[]any{alSym("imm-i"), 0}, []any{alSym("imm-i"), 0}},
							facts,
							isrc,
							attrs,
						)
						nsubst := alPut(subst, d0, []any{alSym("imm-i"), 0})
						nci64 := alPut(ci64M, d0, 0)
						ntag0 := alPut(tag0M, d0, true)
						nfit := alPut(fit61M, d0, true)
						return xaAirOptLSrInsts(
							insts,
							alWrap((i + 1)),
							n,
							valtbl,
							blocks,
							ntag0,
							nci64,
							cb1M,
							notB1M,
							defM,
							nsubst,
							[]any{nfit, allocM, fstore1},
							tmpId,
							xaAirOptLSrAcc(insts, i, nins, acc, chg, true),
							true,
						)
					} else {
						nins := xaAirMkInst(dsts, "l.add", []any{a0, []any{alSym("imm-i"), 0}}, facts, isrc, attrs)
						cr := xaAirOptLCopyToOp(d0, a0, "i64", valtbl, tag0M, ci64M, defM, fit61M, subst)
						return xaAirOptLSrInsts(
							insts,
							alWrap((i + 1)),
							n,
							valtbl,
							blocks,
							nth(1, cr),
							nth(2, cr),
							cb1M,
							notB1M,
							nth(3, cr),
							nth(0, cr),
							[]any{nth(4, cr), allocM, fstore1},
							tmpId,
							xaAirOptLSrAcc(insts, i, nins, acc, chg, true),
							true,
						)
					}
				} else {
					acc0 := func() any { if alTruthy(chg) { return acc }; return xaAirOptGvnPrefix(insts, 0, i, nil) }()
					sr := xaAirOptLEmitUdivremSr(isRem, dsts, a0, d, facts, isrc, attrs, valtbl, tmpId, acc0)
					return xaAirOptLSrInsts(
						insts,
						alWrap((i + 1)),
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
						alTail(sr),
						alHead(sr),
						true,
					)
				}
			} else if ((c2 == 115) &&
				alEqual(alStr(xaAirVDstType(alHead(dsts))), "i64") &&
				(alEqual(opstr, "l.sdiv") || alEqual(opstr, "l.srem")) &&
				pairp(args) &&
				pairp(alTail(args)) &&
				alEqual(alStr(xaAirVOpType(nth(0, args), valtbl)), "i64")) {
				a0 := nth(0, args)
				a1 := nth(1, args)
				ca := xaAirOptLOpConstI64(a0, ci64M)
				cb := xaAirOptLOpConstI64(a1, ci64M)
				d := func() any { if (cb == nil) { return nil }; return xaAirOptI64Wrap(alTail(cb)) }()
				dOk := ((!(d == nil)) && numberp(d) && (!f64p(d)) && (d > 0) && (d < alBigInt("9223372036854775808")))
				isRem := alEqual(opstr, "l.srem")
				if (!alTruthy(dOk)) {
					return xaAirOptLSrInsts(
						insts,
						alWrap((i + 1)),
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
						accKeep,
						nchgKeep,
					)
				} else if ((!(ca == nil)) && numberp(alTail(ca)) && (!f64p(alTail(ca)))) {
					sa := xaAirOptI64Wrap(alTail(ca))
					rv := func() any { if alTruthy(isRem) { return xaAirOptTruncSrem(sa, d) }; return xaAirOptTruncSdiv(sa, d) }()
					nins := xaAirMkInst(
						dsts,
						"l.add",
						[]any{[]any{alSym("imm-i"), rv}, []any{alSym("imm-i"), 0}},
						facts,
						isrc,
						attrs,
					)
					nsubst := alPut(subst, d0, []any{alSym("imm-i"), rv})
					nci64 := alPut(ci64M, d0, rv)
					ntag0 := func() any { if (alMod(rv, 8) == 0) { return alPut(tag0M, d0, true) }; return tag0M }()
					nfit := func() any { if alTruthy(xaAirLFixnumFits(rv)) { return alPut(fit61M, d0, true) }; return fit61M }()
					return xaAirOptLSrInsts(
						insts,
						alWrap((i + 1)),
						n,
						valtbl,
						blocks,
						ntag0,
						nci64,
						cb1M,
						notB1M,
						defM,
						nsubst,
						[]any{nfit, allocM, fstore1},
						tmpId,
						xaAirOptLSrAcc(insts, i, nins, acc, chg, true),
						true,
					)
				} else if (d == 1) {
					if alTruthy(isRem) {
						nins := xaAirMkInst(
							dsts,
							"l.add",
							[]any{[]any{alSym("imm-i"), 0}, []any{alSym("imm-i"), 0}},
							facts,
							isrc,
							attrs,
						)
						nsubst := alPut(subst, d0, []any{alSym("imm-i"), 0})
						nci64 := alPut(ci64M, d0, 0)
						ntag0 := alPut(tag0M, d0, true)
						nfit := alPut(fit61M, d0, true)
						return xaAirOptLSrInsts(
							insts,
							alWrap((i + 1)),
							n,
							valtbl,
							blocks,
							ntag0,
							nci64,
							cb1M,
							notB1M,
							defM,
							nsubst,
							[]any{nfit, allocM, fstore1},
							tmpId,
							xaAirOptLSrAcc(insts, i, nins, acc, chg, true),
							true,
						)
					} else {
						nins := xaAirMkInst(dsts, "l.add", []any{a0, []any{alSym("imm-i"), 0}}, facts, isrc, attrs)
						cr := xaAirOptLCopyToOp(d0, a0, "i64", valtbl, tag0M, ci64M, defM, fit61M, subst)
						return xaAirOptLSrInsts(
							insts,
							alWrap((i + 1)),
							n,
							valtbl,
							blocks,
							nth(1, cr),
							nth(2, cr),
							cb1M,
							notB1M,
							nth(3, cr),
							nth(0, cr),
							[]any{nth(4, cr), allocM, fstore1},
							tmpId,
							xaAirOptLSrAcc(insts, i, nins, acc, chg, true),
							true,
						)
					}
				} else {
					acc0 := func() any { if alTruthy(chg) { return acc }; return xaAirOptGvnPrefix(insts, 0, i, nil) }()
					sr := xaAirOptLEmitSdivremSr(isRem, dsts, a0, d, facts, isrc, attrs, valtbl, tmpId, acc0)
					return xaAirOptLSrInsts(
						insts,
						alWrap((i + 1)),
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
						alTail(sr),
						alHead(sr),
						true,
					)
				}
			} else if (alEqual(alStr(xaAirVDstType(alHead(dsts))), "i64") &&
				pairp(args) &&
				pairp(alTail(args)) &&
				alTruthy(xaAirOptLBinOpP(opstr))) {
				a0 := nth(0, args)
				a1 := nth(1, args)
				ca := xaAirOptLOpConstI64(a0, ci64M)
				cb := xaAirOptLOpConstI64(a1, ci64M)
				cfold := func() any { if ((!(ca == nil)) && (!(cb == nil))) { return xaAirOptLEvalBin(opstr, alTail(ca), alTail(cb)) }; return nil }()
				addRe := func() any { if ((cfold == nil) && (alEqual(opstr, "l.add") || alEqual(opstr, "l.sub"))) { return xaAirOptLMatchAddImm(opstr, a0, a1, ca, cb, defM) }; return nil }()
				if (!(cfold == nil)) {
					rv := alTail(cfold)
					nins := xaAirMkInst(
						dsts,
						"l.add",
						[]any{[]any{alSym("imm-i"), rv}, []any{alSym("imm-i"), 0}},
						facts,
						isrc,
						attrs,
					)
					nsubst := alPut(subst, d0, []any{alSym("imm-i"), rv})
					nci64 := alPut(ci64M, d0, rv)
					ntag0 := func() any { if (alMod(rv, 8) == 0) { return alPut(tag0M, d0, true) }; return tag0M }()
					nfit := func() any { if alTruthy(xaAirLFixnumFits(rv)) { return alPut(fit61M, d0, true) }; return fit61M }()
					return xaAirOptLSrInsts(
						insts,
						alWrap((i + 1)),
						n,
						valtbl,
						blocks,
						ntag0,
						nci64,
						cb1M,
						notB1M,
						defM,
						nsubst,
						[]any{nfit, allocM, fstore1},
						tmpId,
						xaAirOptLSrAcc(insts, i, nins, acc, chg, true),
						true,
					)
				} else if ((alEqual(opstr, "l.mul") &&
						(((!(ca == nil)) && (alTail(ca) == 0)) || ((!(cb == nil)) && (alTail(cb) == 0)))) ||
					(alEqual(opstr, "l.and") &&
						(((!(ca == nil)) && (alTail(ca) == 0)) || ((!(cb == nil)) && (alTail(cb) == 0)))) ||
					((alEqual(opstr, "l.sub") || alEqual(opstr, "l.xor")) &&
						alEq(xaAirVOpTag(a0), alSym("var")) &&
						alEq(xaAirVOpTag(a1), alSym("var")) &&
						alEqual(xaAirVOpArg1(a0), xaAirVOpArg1(a1)))) {
					nins := xaAirMkInst(
						dsts,
						"l.add",
						[]any{[]any{alSym("imm-i"), 0}, []any{alSym("imm-i"), 0}},
						facts,
						isrc,
						attrs,
					)
					nsubst := alPut(subst, d0, []any{alSym("imm-i"), 0})
					nci64 := alPut(ci64M, d0, 0)
					ntag0 := alPut(tag0M, d0, true)
					nfit := alPut(fit61M, d0, true)
					return xaAirOptLSrInsts(
						insts,
						alWrap((i + 1)),
						n,
						valtbl,
						blocks,
						ntag0,
						nci64,
						cb1M,
						notB1M,
						defM,
						nsubst,
						[]any{nfit, allocM, fstore1},
						tmpId,
						xaAirOptLSrAcc(insts, i, nins, acc, chg, true),
						true,
					)
				} else if (((alEqual(opstr, "l.add") ||
							alEqual(opstr, "l.sub") ||
							alEqual(opstr, "l.or") ||
							alEqual(opstr, "l.xor")) &&
						(!(cb == nil)) &&
						(alTail(cb) == 0)) ||
					((alEqual(opstr, "l.shl") || alEqual(opstr, "l.sar") || alEqual(opstr, "l.shr")) &&
						(!(cb == nil)) &&
						alTruthy(xaAirLFixnumFits(alTail(cb))) &&
						((alTail(cb) & 63) == 0)) ||
					(alEqual(opstr, "l.mul") && (!(cb == nil)) && (alTail(cb) == 1)) ||
					(alEqual(opstr, "l.and") && (!(cb == nil)) && (alTail(cb) == -1)) ||
					((alEqual(opstr, "l.and") || alEqual(opstr, "l.or")) &&
						alEq(xaAirVOpTag(a0), alSym("var")) &&
						alEq(xaAirVOpTag(a1), alSym("var")) &&
						alEqual(xaAirVOpArg1(a0), xaAirVOpArg1(a1)))) {
					cr := xaAirOptLCopyToOp(d0, a0, "i64", valtbl, tag0M, ci64M, defM, fit61M, subst)
					return xaAirOptLSrInsts(
						insts,
						alWrap((i + 1)),
						n,
						valtbl,
						blocks,
						nth(1, cr),
						nth(2, cr),
						cb1M,
						notB1M,
						nth(3, cr),
						nth(0, cr),
						[]any{nth(4, cr), allocM, fstore1},
						tmpId,
						xaAirOptLSrAcc(insts, i, ins_2, acc, chg, true),
						true,
					)
				} else if (((alEqual(opstr, "l.add") || alEqual(opstr, "l.or") || alEqual(opstr, "l.xor")) &&
						(!(ca == nil)) &&
						(alTail(ca) == 0)) ||
					(alEqual(opstr, "l.mul") && (!(ca == nil)) && (alTail(ca) == 1)) ||
					(alEqual(opstr, "l.and") && (!(ca == nil)) && (alTail(ca) == -1))) {
					cr := xaAirOptLCopyToOp(d0, a1, "i64", valtbl, tag0M, ci64M, defM, fit61M, subst)
					return xaAirOptLSrInsts(
						insts,
						alWrap((i + 1)),
						n,
						valtbl,
						blocks,
						nth(1, cr),
						nth(2, cr),
						cb1M,
						notB1M,
						nth(3, cr),
						nth(0, cr),
						[]any{nth(4, cr), allocM, fstore1},
						tmpId,
						xaAirOptLSrAcc(insts, i, ins_2, acc, chg, true),
						true,
					)
				} else if (!(addRe == nil)) {
					xOp := nth(0, addRe)
					comb := nth(1, addRe)
					if (comb == 0) {
						cr := xaAirOptLCopyToOp(d0, xOp, "i64", valtbl, tag0M, ci64M, defM, fit61M, subst)
						return xaAirOptLSrInsts(
							insts,
							alWrap((i + 1)),
							n,
							valtbl,
							blocks,
							nth(1, cr),
							nth(2, cr),
							cb1M,
							notB1M,
							nth(3, cr),
							nth(0, cr),
							[]any{nth(4, cr), allocM, fstore1},
							tmpId,
							xaAirOptLSrAcc(insts, i, ins_2, acc, chg, true),
							true,
						)
					} else {
						useSub := ((comb < 0) && (comb >= -2147483647))
						nins := func() any { if alTruthy(useSub) { return xaAirMkInst(dsts, "l.sub", []any{xOp, []any{alSym("imm-i"), (0 - comb)}}, facts, isrc, attrs) }; return xaAirMkInst(dsts, "l.add", []any{xOp, []any{alSym("imm-i"), comb}}, facts, isrc, attrs) }()
						isT0 := alAnd(xaAirOptLOpTag0P(xOp, tag0M), func() any { return (alMod(comb, 8) == 0) })
						ntag0 := func() any { if alTruthy(isT0) { return alPut(tag0M, d0, true) }; return tag0M }()
						ndef := alPut(defM, d0, []any{alSym("add-imm"), xOp, comb})
						return xaAirOptLSrInsts(
							insts,
							alWrap((i + 1)),
							n,
							valtbl,
							blocks,
							ntag0,
							ci64M,
							cb1M,
							notB1M,
							ndef,
							subst,
							ext1,
							tmpId,
							xaAirOptLSrAcc(insts, i, nins, acc, chg, true),
							true,
						)
					}
				} else if (alEqual(opstr, "l.and") &&
					(((!(cb == nil)) && (alTail(cb) == 7) && (!(xaAirOptLMatchTagValbits(a0, defM) == nil))) ||
						((!(ca == nil)) && (alTail(ca) == 7) && (!(xaAirOptLMatchTagValbits(a1, defM) == nil))))) {
					tv := func() any { if ((!(cb == nil)) && (alTail(cb) == 7)) { return xaAirOptLMatchTagValbits(a0, defM) }; return xaAirOptLMatchTagValbits(a1, defM) }()
					rv := alTail(tv)
					nins := xaAirMkInst(
						dsts,
						"l.add",
						[]any{[]any{alSym("imm-i"), rv}, []any{alSym("imm-i"), 0}},
						facts,
						isrc,
						attrs,
					)
					nsubst := alPut(subst, d0, []any{alSym("imm-i"), rv})
					nci64 := alPut(ci64M, d0, rv)
					nfit := alPut(fit61M, d0, true)
					return xaAirOptLSrInsts(
						insts,
						alWrap((i + 1)),
						n,
						valtbl,
						blocks,
						tag0M,
						nci64,
						cb1M,
						notB1M,
						defM,
						nsubst,
						[]any{nfit, allocM, fstore1},
						tmpId,
						xaAirOptLSrAcc(insts, i, nins, acc, chg, true),
						true,
					)
				} else if (alEqual(opstr, "l.and") &&
					(((!(cb == nil)) &&
							(alTail(cb) >= 0) &&
							(alTail(cb) <= 7) &&
							alTruthy(xaAirOptLOpTag0P(a0, tag0M))) ||
						((!(ca == nil)) &&
							(alTail(ca) >= 0) &&
							(alTail(ca) <= 7) &&
							alTruthy(xaAirOptLOpTag0P(a1, tag0M))))) {
					nins := xaAirMkInst(
						dsts,
						"l.add",
						[]any{[]any{alSym("imm-i"), 0}, []any{alSym("imm-i"), 0}},
						facts,
						isrc,
						attrs,
					)
					nsubst := alPut(subst, d0, []any{alSym("imm-i"), 0})
					nci64 := alPut(ci64M, d0, 0)
					ntag0 := alPut(tag0M, d0, true)
					nfit := alPut(fit61M, d0, true)
					return xaAirOptLSrInsts(
						insts,
						alWrap((i + 1)),
						n,
						valtbl,
						blocks,
						ntag0,
						nci64,
						cb1M,
						notB1M,
						defM,
						nsubst,
						[]any{nfit, allocM, fstore1},
						tmpId,
						xaAirOptLSrAcc(insts, i, nins, acc, chg, true),
						true,
					)
				} else if (alEqual(opstr, "l.sar") &&
					(!(cb == nil)) &&
					(alTail(cb) == 3) &&
					alEq(xaAirVOpTag(a0), alSym("var")) &&
					alTruthy(func() any {
						da0 := alGet(defM, xaAirVOpArg1(a0))
						return alAnd(
							(!(da0 == nil)),
							func() any {
								return alAnd(
									alEq(alHead(da0), alSym("shl")),
									func() any {
										return alAnd((nth(2, da0) == 3), func() any { return xaAirOptLOpFit61P(nth(1, da0), fit61M, valtbl) })
									},
								)
							},
						)
					}())) {
					xOp := nth(1, alGet(defM, xaAirVOpArg1(a0)))
					cr := xaAirOptLCopyToOp(d0, xOp, "i64", valtbl, tag0M, ci64M, defM, fit61M, subst)
					return xaAirOptLSrInsts(
						insts,
						alWrap((i + 1)),
						n,
						valtbl,
						blocks,
						nth(1, cr),
						nth(2, cr),
						cb1M,
						notB1M,
						nth(3, cr),
						nth(0, cr),
						[]any{nth(4, cr), allocM, fstore1},
						tmpId,
						xaAirOptLSrAcc(insts, i, ins_2, acc, chg, true),
						true,
					)
				} else if (alEqual(opstr, "l.mul") &&
					(((!(cb == nil)) && (xaAirOptPow2Exp(alTail(cb)) >= 1)) ||
						((!(ca == nil)) && (xaAirOptPow2Exp(alTail(ca)) >= 1)))) {
					rightP := ((!(cb == nil)) && (xaAirOptPow2Exp(alTail(cb)) >= 1))
					xOp := func() any { if alTruthy(rightP) { return a0 }; return a1 }()
					k := xaAirOptPow2Exp(func() any { if alTruthy(rightP) { return alTail(cb) }; return alTail(ca) }())
					nins := xaAirMkInst(dsts, "l.shl", []any{xOp, []any{alSym("imm-i"), k}}, facts, isrc, attrs)
					isT0 := alOr((k >= 3), func() any { return xaAirOptLOpTag0P(xOp, tag0M) })
					ntag0 := func() any { if alTruthy(isT0) { return alPut(tag0M, d0, true) }; return tag0M }()
					ndef := alPut(defM, d0, []any{alSym("shl"), xOp, k})
					return xaAirOptLSrInsts(
						insts,
						alWrap((i + 1)),
						n,
						valtbl,
						blocks,
						ntag0,
						ci64M,
						cb1M,
						notB1M,
						ndef,
						subst,
						ext1,
						tmpId,
						xaAirOptLSrAcc(insts, i, nins, acc, chg, true),
						true,
					)
				} else {
					isT0 := func() any {
						if alEqual(opstr, "l.shl") {
							return alOr(
								alAnd(
									(!(cb == nil)),
									func() any {
										return alAnd(xaAirLFixnumFits(alTail(cb)), func() any { return ((alTail(cb) & 63) >= 3) })
									},
								),
								func() any {
									return xaAirOptLOpTag0P(a0, tag0M)
								},
							)
						} else if alEqual(opstr, "l.mul") {
							return alOr(xaAirOptLOpTag0P(a0, tag0M), func() any { return xaAirOptLOpTag0P(a1, tag0M) })
						} else if alEqual(opstr, "l.and") {
							return alOr(
								((!(ca == nil)) && (alMod(alTail(ca), 8) == 0)),
								func() any {
									return alOr(
										((!(cb == nil)) && (alMod(alTail(cb), 8) == 0)),
										func() any {
											return alAnd(xaAirOptLOpTag0P(a0, tag0M), func() any { return xaAirOptLOpTag0P(a1, tag0M) })
										},
									)
								},
							)
						} else if (alEqual(opstr, "l.add") ||
							alEqual(opstr, "l.sub") ||
							alEqual(opstr, "l.or") ||
							alEqual(opstr, "l.xor")) {
							return alAnd(xaAirOptLOpTag0P(a0, tag0M), func() any { return xaAirOptLOpTag0P(a1, tag0M) })
						} else {
							return nil
						}
					}()
					ntag0 := func() any { if alTruthy(isT0) { return alPut(tag0M, d0, true) }; return tag0M }()
					ndef := func() any {
						if (alEqual(opstr, "l.shl") && (!(cb == nil)) && alTruthy(xaAirLFixnumFits(alTail(cb)))) {
							return alPut(defM, d0, []any{alSym("shl"), a0, (alTail(cb) & 63)})
						} else if (alEqual(opstr, "l.add") &&
							alEq(xaAirVOpTag(a0), alSym("var")) &&
							(!(cb == nil)) &&
							numberp(alTail(cb)) &&
							(!f64p(alTail(cb))) &&
							alEqual(alStr(xaAirVOpType(a0, valtbl)), "i64")) {
							return alPut(defM, d0, []any{alSym("add-imm"), a0, alTail(cb)})
						} else if (alEqual(opstr, "l.add") &&
							alEq(xaAirVOpTag(a1), alSym("var")) &&
							(!(ca == nil)) &&
							numberp(alTail(ca)) &&
							(!f64p(alTail(ca))) &&
							alEqual(alStr(xaAirVOpType(a1, valtbl)), "i64")) {
							return alPut(defM, d0, []any{alSym("add-imm"), a1, alTail(ca)})
						} else if (alEqual(opstr, "l.sub") &&
							alEq(xaAirVOpTag(a0), alSym("var")) &&
							(!(cb == nil)) &&
							numberp(alTail(cb)) &&
							(!f64p(alTail(cb))) &&
							alEqual(alStr(xaAirVOpType(a0, valtbl)), "i64")) {
							return alPut(defM, d0, []any{alSym("add-imm"), a0, (0 - alTail(cb))})
						} else {
							return defM
						}
					}()
					isF61 := func() any {
						if alEqual(opstr, "l.sar") {
							return alAnd(
								(!(cb == nil)),
								func() any {
									return alAnd(xaAirLFixnumFits(alTail(cb)), func() any { return ((alTail(cb) & 63) >= 3) })
								},
							)
						} else if alEqual(opstr, "l.shr") {
							return alAnd(
								(!(cb == nil)),
								func() any {
									return alAnd(xaAirLFixnumFits(alTail(cb)), func() any { return ((alTail(cb) & 63) >= 4) })
								},
							)
						} else if alEqual(opstr, "l.and") {
							return alOr(
								((!(ca == nil)) && (alTail(ca) >= 0) && (alTail(ca) <= 1152921504606846975)),
								func() any {
									return alOr(
										((!(cb == nil)) && (alTail(cb) >= 0) && (alTail(cb) <= 1152921504606846975)),
										func() any {
											return alAnd(
												xaAirOptLOpFit61P(a0, fit61M, valtbl),
												func() any {
													return xaAirOptLOpFit61P(a1, fit61M, valtbl)
												},
											)
										},
									)
								},
							)
						} else if (alEqual(opstr, "l.or") || alEqual(opstr, "l.xor")) {
							return alAnd(
								xaAirOptLOpFit61P(a0, fit61M, valtbl),
								func() any {
									return xaAirOptLOpFit61P(a1, fit61M, valtbl)
								},
							)
						} else {
							return nil
						}
					}()
					nfit := func() any { if alTruthy(isF61) { return alPut(fit61M, d0, true) }; return fit61M }()
					next := func() any { if alEq(nfit, fit61M) { return ext1 }; return []any{nfit, allocM, fstore1} }()
					return xaAirOptLSrInsts(
						insts,
						alWrap((i + 1)),
						n,
						valtbl,
						blocks,
						ntag0,
						ci64M,
						cb1M,
						notB1M,
						ndef,
						subst,
						next,
						tmpId,
						accKeep,
						nchgKeep,
					)
				}
			} else if ((alEqual(opstr, "l.add.ovf") || alEqual(opstr, "l.sub.ovf") || alEqual(opstr, "l.mul.ovf")) &&
				pairp(args) &&
				pairp(alTail(args))) {
				t0A := xaAirOptLOpTag0P(nth(0, args), tag0M)
				t0B := xaAirOptLOpTag0P(nth(1, args), tag0M)
				isT0 := func() any { if alEqual(opstr, "l.mul.ovf") { return alOr(t0A, func() any { return t0B }) }; return alAnd(t0A, func() any { return t0B }) }()
				ntag0 := func() any { if alTruthy(isT0) { return alPut(tag0M, d0, true) }; return tag0M }()
				return xaAirOptLSrInsts(
					insts,
					alWrap((i + 1)),
					n,
					valtbl,
					blocks,
					ntag0,
					ci64M,
					cb1M,
					notB1M,
					defM,
					subst,
					ext1,
					tmpId,
					accKeep,
					nchgKeep,
				)
			} else if (pairp(args) && pairp(alTail(args)) && alTruthy(xaAirOptLCmpOpP(opstr))) {
				a0 := nth(0, args)
				a1 := nth(1, args)
				ca := xaAirOptLOpConstI64(a0, ci64M)
				cb := xaAirOptLOpConstI64(a1, ci64M)
				res := func() any {
					if (alEq(xaAirVOpTag(a0), alSym("var")) &&
						alEq(xaAirVOpTag(a1), alSym("var")) &&
						alEqual(xaAirVOpArg1(a0), xaAirVOpArg1(a1))) {
						return xaAirOptLSameCmpTruth(opstr)
					} else if ((!(ca == nil)) &&
						(!(cb == nil)) &&
						alTruthy(xaAirLFixnumFits(alTail(ca))) &&
						alTruthy(xaAirLFixnumFits(alTail(cb)))) {
						return xaAirOptLEvalCmp(opstr, alTail(ca), alTail(cb))
					} else {
						return nil
					}
				}()
				if (!(res == nil)) {
					truth := alTail(res)
					nins := xaAirOptLB1FoldInst(dsts, isrc, attrs, truth)
					return xaAirOptLSrInsts(
						insts,
						alWrap((i + 1)),
						n,
						valtbl,
						blocks,
						tag0M,
						ci64M,
						alPut(cb1M, d0, func() any { if alTruthy(truth) { return alSym("true") }; return alSym("false") }()),
						notB1M,
						defM,
						subst,
						ext1,
						tmpId,
						xaAirOptLSrAcc(insts, i, nins, acc, chg, true),
						true,
					)
				} else {
					zb := xaAirOptLMatchZextB1(opstr, a0, a1, ca, cb, defM)
					eq7v := func() any { if (zb == nil) { return xaAirOptMatchEq7Var(opstr, args) }; return nil }()
					vb := func() any { if (eq7v == nil) { return nil }; return alGet(defM, eq7v) }()
					selOp := func() any {
						if ((!(vb == nil)) &&
							alEq(alHead(vb), alSym("val-bits")) &&
							alEq(xaAirVOpTag(nth(1, vb)), alSym("var"))) {
							return alGet(defM, xaAirVOpArg1(nth(1, vb)))
						} else {
							return nil
						}
					}()
					if (pairp(zb) && alTruthy(alTail(zb))) {
						return xaAirOptLSrInsts(
							insts,
							alWrap((i + 1)),
							n,
							valtbl,
							blocks,
							tag0M,
							ci64M,
							cb1M,
							notB1M,
							defM,
							alPut(subst, d0, alHead(zb)),
							ext1,
							tmpId,
							xaAirOptLSrAcc(insts, i, ins_2, acc, chg, true),
							true,
						)
					} else if pairp(zb) {
						return xaAirOptLSrInsts(
							insts,
							alWrap((i + 1)),
							n,
							valtbl,
							blocks,
							tag0M,
							ci64M,
							cb1M,
							alPut(notB1M, d0, alHead(zb)),
							defM,
							subst,
							ext1,
							tmpId,
							accKeep,
							nchgKeep,
						)
					} else if ((!(selOp == nil)) &&
						alEq(alHead(selOp), alSym("select-bool")) &&
						alEq(xaAirVOpTag(nth(1, selOp)), alSym("var"))) {
						flagOp := nth(1, selOp)
						tIsNil := nth(2, selOp)
						isEq := alEqual(opstr, "l.eq")
						if alEq(isEq, tIsNil) {
							cr := xaAirOptLCopyToOp(d0, flagOp, "b1", valtbl, tag0M, ci64M, defM, fit61M, subst)
							return xaAirOptLSrInsts(
								insts,
								alWrap((i + 1)),
								n,
								valtbl,
								blocks,
								nth(1, cr),
								nth(2, cr),
								cb1M,
								notB1M,
								nth(3, cr),
								nth(0, cr),
								ext1,
								tmpId,
								xaAirOptLSrAcc(insts, i, ins_2, acc, chg, true),
								true,
							)
						} else {
							return xaAirOptLSrInsts(
								insts,
								alWrap((i + 1)),
								n,
								valtbl,
								blocks,
								tag0M,
								ci64M,
								cb1M,
								alPut(notB1M, d0, flagOp),
								defM,
								subst,
								ext1,
								tmpId,
								accKeep,
								nchgKeep,
							)
						}
					} else {
						return xaAirOptLSrInsts(
							insts,
							alWrap((i + 1)),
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
							accKeep,
							nchgKeep,
						)
					}
				}
			} else if ((c2 == 115) &&
				alEqual(opstr, "l.select") &&
				pairp(args) &&
				pairp(alTail(args)) &&
				pairp(alTail(alTail(args)))) {
				cOp := nth(0, args)
				cv := func() any { if alEq(xaAirVOpTag(cOp), alSym("var")) { return alGet(cb1M, xaAirVOpArg1(cOp)) }; return nil }()
				if (!(cv == nil)) {
					arm := func() any { if alEq(cv, alSym("true")) { return nth(1, args) }; return nth(2, args) }()
					cr := xaAirOptLCopyToOp(
						d0,
						arm,
						alStr(xaAirVDstType(alHead(dsts))),
						valtbl,
						tag0M,
						ci64M,
						defM,
						fit61M,
						subst,
					)
					return xaAirOptLSrInsts(
						insts,
						alWrap((i + 1)),
						n,
						valtbl,
						blocks,
						nth(1, cr),
						nth(2, cr),
						cb1M,
						notB1M,
						nth(3, cr),
						nth(0, cr),
						[]any{nth(4, cr), allocM, fstore1},
						tmpId,
						xaAirOptLSrAcc(insts, i, ins_2, acc, chg, true),
						true,
					)
				} else {
					tk := xaAirOptValKind(nth(1, args), defM)
					fk := xaAirOptValKind(nth(2, args), defM)
					ndef := func() any { if ((!(tk == nil)) && (!(fk == nil)) && (!(alEq(tk, fk)))) { return alPut(defM, d0, []any{alSym("select-bool"), cOp, alEq(tk, alSym("k-nil"))}) }; return defM }()
					nfit := func() any {
						if (alEqual(alStr(xaAirVDstType(alHead(dsts))), "i64") &&
							alTruthy(xaAirOptLOpFit61P(nth(1, args), fit61M, valtbl)) &&
							alTruthy(xaAirOptLOpFit61P(nth(2, args), fit61M, valtbl))) {
							return alPut(fit61M, d0, true)
						} else {
							return fit61M
						}
					}()
					next := func() any { if alEq(nfit, fit61M) { return ext1 }; return []any{nfit, allocM, fstore1} }()
					return xaAirOptLSrInsts(
						insts,
						alWrap((i + 1)),
						n,
						valtbl,
						blocks,
						tag0M,
						ci64M,
						cb1M,
						notB1M,
						ndef,
						subst,
						next,
						tmpId,
						accKeep,
						nchgKeep,
					)
				}
			} else if ((c2 == 122) &&
				alEqual(opstr, "l.zext") &&
				alEqual(alStr(xaAirVDstType(alHead(dsts))), "i64") &&
				pairp(args)) {
				sOp := func() any { if alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")) { return nth(1, args) }; return alHead(args) }()
				cv := func() any { if ((!(sOp == nil)) && alEq(xaAirVOpTag(sOp), alSym("var"))) { return alGet(cb1M, xaAirVOpArg1(sOp)) }; return nil }()
				if (cv == nil) {
					sty := func() any { if (sOp == nil) { return nil }; return alStr(xaAirVOpType(sOp, valtbl)) }()
					isSmall := (alEqual(sty, "b1") || alEqual(sty, "i8") || alEqual(sty, "i16") || alEqual(sty, "i32"))
					nfit := func() any { if alTruthy(isSmall) { return alPut(fit61M, d0, true) }; return fit61M }()
					ndef := func() any { if (alEqual(sty, "b1") && alEq(xaAirVOpTag(sOp), alSym("var"))) { return alPut(defM, d0, []any{alSym("zext-b1"), sOp}) }; return defM }()
					next := func() any { if alEq(nfit, fit61M) { return ext1 }; return []any{nfit, allocM, fstore1} }()
					return xaAirOptLSrInsts(
						insts,
						alWrap((i + 1)),
						n,
						valtbl,
						blocks,
						tag0M,
						ci64M,
						cb1M,
						notB1M,
						ndef,
						subst,
						next,
						tmpId,
						accKeep,
						nchgKeep,
					)
				} else {
					rv := func() any { if alEq(cv, alSym("true")) { return 1 }; return 0 }()
					nins := xaAirMkInst(
						dsts,
						"l.add",
						[]any{[]any{alSym("imm-i"), rv}, []any{alSym("imm-i"), 0}},
						facts,
						isrc,
						attrs,
					)
					nsubst := alPut(subst, d0, []any{alSym("imm-i"), rv})
					nci64 := alPut(ci64M, d0, rv)
					nfit := alPut(fit61M, d0, true)
					return xaAirOptLSrInsts(
						insts,
						alWrap((i + 1)),
						n,
						valtbl,
						blocks,
						tag0M,
						nci64,
						cb1M,
						notB1M,
						defM,
						nsubst,
						[]any{nfit, allocM, fstore1},
						tmpId,
						xaAirOptLSrAcc(insts, i, nins, acc, chg, true),
						true,
					)
				}
			} else if ((c2 == 115) &&
				alEqual(opstr, "l.sext") &&
				alEqual(alStr(xaAirVDstType(alHead(dsts))), "i64") &&
				pairp(args)) {
				sOp := func() any { if alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")) { return nth(1, args) }; return alHead(args) }()
				sty := func() any { if (sOp == nil) { return nil }; return alStr(xaAirVOpType(sOp, valtbl)) }()
				isSmall := (alEqual(sty, "i8") || alEqual(sty, "i16") || alEqual(sty, "i32"))
				nfit := func() any { if alTruthy(isSmall) { return alPut(fit61M, d0, true) }; return fit61M }()
				next := func() any { if alEq(nfit, fit61M) { return ext1 }; return []any{nfit, allocM, fstore1} }()
				return xaAirOptLSrInsts(
					insts,
					alWrap((i + 1)),
					n,
					valtbl,
					blocks,
					tag0M,
					ci64M,
					cb1M,
					notB1M,
					defM,
					subst,
					next,
					tmpId,
					accKeep,
					nchgKeep,
				)
			} else {
				return xaAirOptLSrInsts(
					insts,
					alWrap((i + 1)),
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
					accKeep,
					nchgKeep,
				)
			}
		}
	}
}

// Inverts br targets when branching on a tracked negated b1, then folds constant branches into jumps.
func xaAirOptLSrTerm(term any, notB1M any, cb1M any) any {
	t1 := func() any {
		if ((!(term == nil)) && alEqual(alStr(xaAirTermOp(term)), "br") && (alLen(notB1M) > 0)) {
			args := xaAirTermArgs(term)
			cOp := nth(0, args)
			if alEq(xaAirVOpTag(cOp), alSym("var")) {
				origC := alGet(notB1M, xaAirVOpArg1(cOp))
				if (origC == nil) {
					return term
				} else {
					return xaAirMkTerm(
						"br",
						[]any{origC, nth(2, args), nth(1, args)},
						xaAirTermSrc(term),
						xaAirTermAttrs(term),
					)
				}
			} else {
				return term
			}
		} else {
			return term
		}
	}()
	return xaAirOptCfoldTerm(t1, cb1M)
}

// Drives AIR-L strength reduction across blocks in RPO order while keeping alloc/fstore tracking block-local.
func xaAirOptLSrRpoLoop(rpo any, blocks any, valtbl any, tag0M any, ci64M any, cb1M any, notB1M any, defM any, fit61M any, subst any, tmpId any, blksM any, cfgChg any, hasHcase any) any {
	if (rpo == nil) {
		return []any{subst, blksM, cfgChg, hasHcase}
	} else {
		b := alHead(rpo)
		blk := alVecRef(blocks, b)
		ba := func() any { if pairp(blk) { return alTail(blk) }; return nil }()
		bb := func() any { if pairp(ba) { return alTail(ba) }; return nil }()
		bname := func() any { if pairp(bb) { return alHead(bb) }; return nil }()
		bc := func() any { if pairp(bb) { return alTail(bb) }; return nil }()
		bparams := func() any { if pairp(bc) { return alHead(bc) }; return nil }()
		bd := func() any { if pairp(bc) { return alTail(bc) }; return nil }()
		insts := func() any { if pairp(bd) { return alHead(bd) }; return nil }()
		be := func() any { if pairp(bd) { return alTail(bd) }; return nil }()
		origTerm := func() any { if pairp(be) { return alHead(be) }; return nil }()
		bf := func() any { if pairp(be) { return alTail(be) }; return nil }()
		battrs := func() any { if pairp(bf) { return alHead(bf) }; return nil }()
		ir := xaAirOptLSrInsts(
			insts,
			0,
			alLen(insts),
			valtbl,
			blocks,
			tag0M,
			ci64M,
			cb1M,
			notB1M,
			defM,
			subst,
			[]any{fit61M, nil, nil},
			tmpId,
			nil,
			nil,
		)
		ir1 := alTail(ir)
		nt0 := alHead(ir1)
		ir2 := alTail(ir1)
		nci := alHead(ir2)
		ir3 := alTail(ir2)
		ncb1 := alHead(ir3)
		ir4 := alTail(ir3)
		nnotb1 := alHead(ir4)
		ir5 := alTail(ir4)
		ndef := alHead(ir5)
		ir6 := alTail(ir5)
		nsubst := alHead(ir6)
		ir7 := alTail(ir6)
		nfit := alHead(ir7)
		ir8 := alTail(ir7)
		ntmp := alHead(ir8)
		ir9 := alTail(ir8)
		ichg := alHead(ir9)
		nhcase := alOr(hasHcase, func() any { return alHead(alTail(ir9)) })
		term0 := func() any { if (alLen(nsubst) == 0) { return origTerm }; return xaAirOptSubstTerm(origTerm, nsubst) }()
		nterm := xaAirOptLSrTerm(term0, nnotb1, ncb1)
		tchg := (!(alEq(nterm, term0)))
		bchg := alOr(ichg, func() any { return (!(alEq(nterm, origTerm))) })
		nblksM := func() any { if alTruthy(bchg) { return alPut(blksM, b, xaAirMkBlk(b, bname, bparams, nth(0, ir), nterm, battrs)) }; return blksM }()
		return xaAirOptLSrRpoLoop(
			alTail(rpo),
			blocks,
			valtbl,
			nt0,
			nci,
			ncb1,
			nnotb1,
			ndef,
			nfit,
			nsubst,
			ntmp,
			nblksM,
			alOr(cfgChg, func() any { return tchg }),
			nhcase,
		)
	}
}

// Runs AIR-L strength reduction with a precomputed has-hnd flag so RPO avoids re-scanning handler attrs.
// Returns (blocks changed rpo-pair has-hcase).
func xaAirOptLSrWithRpoOpt(blocks any, valtbl any, blkidx any, hasHnd any) any {
	nb := alLen(blocks)
	if (nb <= 0) {
		return []any{blocks, nil, nil, nil}
	} else {
		rpoPair := func() any { if (nb == 1) { return alCons([]any{0}, alPut(map[any]any{}, 0, 0)) }; return xaAirOptBlksRpoOpt(blocks, blkidx, hasHnd) }()
		rpo := alHead(rpoPair)
		rr := xaAirOptLSrRpoLoop(
			rpo,
			blocks,
			valtbl,
			map[any]any{},
			map[any]any{},
			map[any]any{},
			map[any]any{},
			map[any]any{},
			map[any]any{},
			map[any]any{},
			0,
			map[any]any{},
			nil,
			nil,
		)
		subst := nth(0, rr)
		blksM := nth(1, rr)
		cfgChg := nth(2, rr)
		hasHcase := nth(3, rr)
		if ((alLen(blksM) == 0) && (alLen(subst) == 0)) {
			return []any{blocks, nil, rpoPair, hasHcase}
		} else {
			blks0 := func() any { if (alLen(blksM) == 0) { return blocks }; return xaAirOptHMergeBlks(blocks, 0, nb, blksM, nil) }()
			allVis := (xaAirOptRnCount(alTail(rpoPair)) == nb)
			blks1 := func() any { if ((alLen(subst) == 0) || alTruthy(allVis)) { return blks0 }; return xaAirOptApplySubstBlks(blks0, 0, alLen(blks0), subst, nil) }()
			return []any{
				blks1,
				true,
				func() any { if alTruthy(cfgChg) { return nil }; return rpoPair }(),
				hasHcase,
			}
		}
	}
}

// Runs AIR-L strength reduction over a block vector, merges edited blocks, and applies deferred substitutions.
func xaAirOptLSrWithRpo(blocks any, valtbl any, blkidx any) any {
	nb := alLen(blocks)
	return xaAirOptLSrWithRpoOpt(
		blocks,
		valtbl,
		blkidx,
		func() any { if (nb <= 1) { return nil }; return xaAirOptHasHandlerP(blocks, 0, nb) }(),
	)
}

// Runs AIR-L strength reduction and algebraic simplification over raw block arrays, returning `(blocks . changed-p)`.
func xaAirOptLSrCore(blocks any, valtbl any, blkidx any) any {
	sr := xaAirOptLSrWithRpo(blocks, valtbl, blkidx)
	return alCons(nth(0, sr), nth(1, sr))
}

// Standalone AIR-L strength-reduction and algebraic-simplification pass on a function.
func xaAirOptLSr(fn any) any {
	sr := xaAirOptLSrCore(xaAirFnBlocks(fn), xaAirFnValtbl(fn), xaAirFnBlkidx(fn))
	if (alTail(sr) == nil) {
		return fn
	} else {
		return xaAirOptRebuildFn(fn, alHead(sr))
	}
}

// Allocation Coalescing (straight-line barrier-free runs, total <= YOUNG_MAX=32768)
// Extracts the constant 8-byte-aligned size (8..YOUNG_MAX) of an l.alloc eligible for coalescing, or -1.
func xaAirOptLConstAllocSize(ins any) any {
	op := xaAirInstOp(ins)
	if alEqual(func() any { if stringp(op) { return op }; return alStr(op) }(), "l.alloc") {
		args := xaAirInstArgs(ins)
		if (pairp(args) &&
			pairp(alTail(args)) &&
			alEq(xaAirVOpTag(nth(0, args)), alSym("imm-i")) &&
			alEq(xaAirVOpTag(nth(1, args)), alSym("imm-i"))) {
			sz := xaAirVOpArg1(nth(0, args))
			if ((sz >= 8) && (sz <= xaAirYoungMax()) && (alMod(sz, 8) == 0)) {
				return sz
			} else {
				return -1
			}
		} else {
			return -1
		}
	} else {
		return -1
	}
}

// Identifies instructions that may GC, trap, call, or write-barrier, terminating an allocation-coalescing run.
func xaAirOptLCoalesceBarrierP(ins any) any {
	op := xaAirInstOp(ins)
	opstr := alStr(op)
	info := xaAirOpInfo(op)
	if (info == nil) {
		return true
	} else {
		flags := xaAirVOpFlags(info)
		eff := xaAirOptInstEffWithInfo(ins, info)
		return alOr(
			(!((eff & 508) == 0)),
			func() any {
				return alOr(
					(!((flags & 1001) == 0)),
					func() any {
						return alOr(
							xaAirVAnyCallOpP(opstr),
							func() any {
								return (alEqual(opstr, "h.mv.call") ||
									alEqual(opstr, "l.alloc") ||
									alEqual(opstr, "l.alloc.fill") ||
									alEqual(opstr, "l.store.wb") ||
									alEqual(opstr, "l.memcpy") ||
									alEqual(opstr, "l.memset") ||
									alEqual(opstr, "l.tc.store") ||
									alEqual(opstr, "l.sys") ||
									alEqual(opstr, "h.arena.enter") ||
									alEqual(opstr, "h.arena.exit") ||
									alEqual(opstr, "h.catch.enter") ||
									alEqual(opstr, "h.catch.exit") ||
									alEqual(opstr, "h.fuel"))
							},
						)
					},
				)
			},
		)
	}
}

// Strips prior alloc-batch-total and alloc-batch-member attributes so coalescing annotation stays idempotent.
func xaAirOptLStripBatchAttrs(attrs any) any {
	return xaAirOptAttrsDel(xaAirOptAttrsDel(attrs, "alloc-batch-total"), "alloc-batch-member")
}

// Clears stale allocation-coalescing attributes from an l.alloc instruction before re-marking.
func xaAirOptLClearBatchInst(ins any) any {
	if alEqual(alStr(xaAirInstOp(ins)), "l.alloc") {
		return xaAirMkInst(
			xaAirInstDsts(ins),
			xaAirInstOp(ins),
			xaAirInstArgs(ins),
			xaAirInstFacts(ins),
			xaAirInstSrc(ins),
			xaAirOptLStripBatchAttrs(xaAirInstAttrs(ins)),
		)
	} else {
		return ins
	}
}

// Rewrites a block's instructions to stamp coalesced l.alloc leaders with alloc-batch-total and followers with alloc-batch-member.
func xaAirOptLMarkBatchInsts(insts any, i any, n any, batchMap any, acc any) any {
	if (i >= n) {
		return xaAirListToVec(reverse(acc))
	} else {
		ins := xaAirOptLClearBatchInst(alVecRef(insts, i))
		bval := alGet(batchMap, i)
		nins := func() any {
			if (bval == nil) {
				return ins
			} else {
				nattrs := func() any { if alEq(bval, alSym("member")) { return xaAirOptAttrsSet(xaAirInstAttrs(ins), "alloc-batch-member", true) }; return xaAirOptAttrsSet(xaAirInstAttrs(ins), "alloc-batch-total", bval) }()
				return xaAirMkInst(
					xaAirInstDsts(ins),
					xaAirInstOp(ins),
					xaAirInstArgs(ins),
					xaAirInstFacts(ins),
					xaAirInstSrc(ins),
					nattrs,
				)
			}
		}()
		return xaAirOptLMarkBatchInsts(insts, alWrap((i + 1)), n, batchMap, alCons(nins, acc))
	}
}

// Records a completed run of 2+ barrier-free l.alloc instructions into the batch-annotation map.
func xaAirOptLFlushBatch(leaderIdx any, members any, total any, batchMap any) any {
	if ((leaderIdx < 0) || (members == nil)) {
		return batchMap
	} else {
		return xaAirOptLFlushMembers(
			members,
			alPut(func() any { if (batchMap == nil) { return map[any]any{} }; return batchMap }(), leaderIdx, total),
		)
	}
}

// Marks every follower instruction index of a coalesced allocation batch as 'member.
func xaAirOptLFlushMembers(members any, batchMap any) any {
	if (members == nil) {
		return batchMap
	} else {
		return xaAirOptLFlushMembers(alTail(members), alPut(batchMap, alHead(members), alSym("member")))
	}
}

// Scans a block linearly to partition barrier-free constant l.alloc runs whose total size fits in YOUNG_MAX.
func xaAirOptLScanCoalesce(insts any, i any, n any, leaderIdx any, members any, total any, batchMap any) any {
	if (i >= n) {
		return xaAirOptLFlushBatch(leaderIdx, members, total, batchMap)
	} else {
		ins := alVecRef(insts, i)
		sz := xaAirOptLConstAllocSize(ins)
		if (sz > 0) {
			if ((leaderIdx >= 0) && ((total + sz) <= xaAirYoungMax())) {
				return xaAirOptLScanCoalesce(
					insts,
					alWrap((i + 1)),
					n,
					leaderIdx,
					alCons(i, members),
					(total + sz),
					batchMap,
				)
			} else {
				bm1 := xaAirOptLFlushBatch(leaderIdx, members, total, batchMap)
				return xaAirOptLScanCoalesce(insts, alWrap((i + 1)), n, i, nil, sz, bm1)
			}
		} else if ((leaderIdx >= 0) && alTruthy(xaAirOptLCoalesceBarrierP(ins))) {
			bm1 := xaAirOptLFlushBatch(leaderIdx, members, total, batchMap)
			return xaAirOptLScanCoalesce(insts, alWrap((i + 1)), n, -1, nil, 0, bm1)
		} else {
			return xaAirOptLScanCoalesce(insts, alWrap((i + 1)), n, leaderIdx, members, total, batchMap)
		}
	}
}

// Annotates coalesced allocation batches within a single basic block.
func xaAirOptLCoalesceBlk(blk any) any {
	insts := xaAirBlkInsts(blk)
	n := alLen(insts)
	if (n < 2) {
		return alCons(blk, nil)
	} else {
		bm := xaAirOptLScanCoalesce(insts, 0, n, -1, nil, 0, nil)
		if (bm == nil) {
			return alCons(blk, nil)
		} else {
			ninsts := xaAirOptLMarkBatchInsts(insts, 0, n, bm, nil)
			return alCons(xaAirMkBlk(
				xaAirBlkId(blk),
				xaAirBlkName(blk),
				xaAirBlkParams(blk),
				ninsts,
				xaAirBlkTerm(blk),
				xaAirBlkAttrs(blk),
			), true)
		}
	}
}

// Runs allocation-coalescing batch annotation across every block in a block vector.
func xaAirOptLCoalesceBlks(blocks any, b any, nb any, acc any, changed any) any {
	if (b >= nb) {
		if (changed == nil) {
			return alCons(blocks, nil)
		} else {
			return alCons(xaAirListToVec(reverse(acc)), true)
		}
	} else {
		br := xaAirOptLCoalesceBlk(alVecRef(blocks, b))
		return xaAirOptLCoalesceBlks(
			blocks,
			alWrap((b + 1)),
			nb,
			alCons(alHead(br), acc),
			alOr(changed, func() any { return alTail(br) }),
		)
	}
}

// Standalone AIR-L allocation-coalescing pass on a function (preserves valtbl/valord/blkidx).
func xaAirOptLCoalesce(fn any) any {
	blocks := xaAirFnBlocks(fn)
	cr := xaAirOptLCoalesceBlks(blocks, 0, alLen(blocks), nil, nil)
	if (alTail(cr) == nil) {
		return fn
	} else {
		return xaAirMkFn(
			xaAirFnName(fn),
			xaAirFnParams(fn),
			xaAirFnRets(fn),
			xaAirFnEffects(fn),
			xaAirFnCaps(fn),
			alHead(cr),
			xaAirFnValtbl(fn),
			xaAirFnValord(fn),
			xaAirFnBlkidx(fn),
			xaAirFnAttrs(fn),
		)
	}
}

// L-level Jump Threading, Unreachable Block Pruning & Effect-Safe DCE
// Detects an empty, parameterless, non-entry/non-handler/non-loop-header jump-only block and returns its target 'blk-ref.
func xaAirOptLPassthruTarget(blk any) any {
	ba := func() any { if pairp(blk) { return alTail(blk) }; return nil }()
	bb := func() any { if pairp(ba) { return alTail(ba) }; return nil }()
	bc := func() any { if pairp(bb) { return alTail(bb) }; return nil }()
	bparams := func() any { if pairp(bc) { return alHead(bc) }; return nil }()
	bd := func() any { if pairp(bc) { return alTail(bc) }; return nil }()
	binsts := func() any { if pairp(bd) { return alHead(bd) }; return nil }()
	if ((func() any { if pairp(ba) { return alHead(ba) }; return nil }() == 0) ||
		pairp(bparams) ||
		(!(alLen(binsts) == 0))) {
		return nil
	} else {
		be := func() any { if pairp(bd) { return alTail(bd) }; return nil }()
		term := func() any { if pairp(be) { return alHead(be) }; return nil }()
		bf := func() any { if pairp(be) { return alTail(be) }; return nil }()
		battrs := func() any { if pairp(bf) { return alHead(bf) }; return nil }()
		targs := func() any { if (term == nil) { return nil }; return xaAirTermArgs(term) }()
		if ((!(term == nil)) &&
			alTruthy(func() any {
				top := xaAirTermOp(term)
				return alEqual(func() any { if stringp(top) { return top }; return alStr(top) }(), "jump")
			}()) &&
			pairp(targs) &&
			(!(alTruthy(xaAirOptTagsHasP(battrs, "handler")))) &&
			(!(alTruthy(xaAirOptTagsHasP(battrs, "loop-header"))))) {
			tgt := alHead(targs)
			if (alEq(xaAirVOpTag(tgt), alSym("blk-ref")) &&
				(!(alEqual(xaAirVOpArg1(tgt), func() any { if pairp(bb) { return alHead(bb) }; return nil }())))) {
				return tgt
			} else {
				return nil
			}
		} else {
			return nil
		}
	}
}

// Finds a branch-join shape and its required single-use names before scanning any uses.
func xaAirOptLCbrCandidate(blk any) any {
	bparams := xaAirBlkParams(blk)
	insts := xaAirBlkInsts(blk)
	if ((xaAirBlkId(blk) == 0) || (!pairp(bparams)) || pairp(alTail(bparams)) || (alLen(insts) > 2)) {
		return nil
	} else {
		bname := xaAirBlkName(blk)
		battrs := xaAirBlkAttrs(blk)
		term := xaAirBlkTerm(blk)
		if ((!(term == nil)) &&
			alTruthy(func() any {
				top := xaAirTermOp(term)
				return alEqual(func() any { if stringp(top) { return top }; return alStr(top) }(), "br")
			}()) &&
			pairp(xaAirTermArgs(term)) &&
			pairp(alTail(xaAirTermArgs(term))) &&
			pairp(alTail(alTail(xaAirTermArgs(term)))) &&
			(!(alTruthy(xaAirOptTagsHasP(battrs, "handler")))) &&
			(!(alTruthy(xaAirOptTagsHasP(battrs, "loop-header"))))) {
			targs := xaAirTermArgs(term)
			cOp := nth(0, targs)
			tRef := nth(1, targs)
			fRef := nth(2, targs)
			if (alEq(xaAirVOpTag(cOp), alSym("var")) &&
				alEq(xaAirVOpTag(tRef), alSym("blk-ref")) &&
				alEq(xaAirVOpTag(fRef), alSym("blk-ref")) &&
				(!(alEqual(xaAirVOpArg1(tRef), bname))) &&
				(!(alEqual(xaAirVOpArg1(fRef), bname)))) {
				p := xaAirVParamName(alHead(bparams))
				pty := alStr(xaAirVParamType(alHead(bparams)))
				cname := xaAirVOpArg1(cOp)
				ni := alLen(insts)
				if ((ni == 0) && alEqual(pty, "b1") && alEqual(cname, p)) {
					return alCons([]any{alSym("b1-direct"), tRef, fRef}, []any{p})
				} else if ((ni == 2) && alEqual(pty, "val")) {
					i0 := alVecRef(insts, 0)
					i1 := alVecRef(insts, 1)
					d0s := xaAirInstDsts(i0)
					d1s := xaAirInstDsts(i1)
					if (alEqual(alStr(xaAirInstOp(i0)), "l.val.bits") &&
						pairp(d0s) &&
						(alTail(d0s) == nil) &&
						alEqual(alStr(xaAirVDstType(alHead(d0s))), "i64") &&
						alEqual(xaAirInstArgs(i0), []any{[]any{alSym("var"), p}}) &&
						pairp(d1s) &&
						(alTail(d1s) == nil) &&
						alEqual(xaAirVDstName(alHead(d1s)), cname)) {
						v1 := xaAirVDstName(alHead(d0s))
						op1 := alStr(xaAirInstOp(i1))
						eq7v := xaAirOptMatchEq7Var(op1, xaAirInstArgs(i1))
						if alEqual(eq7v, v1) {
							return alCons([]any{
								func() any { if alEqual(op1, "l.eq") { return alSym("val-is-nil") }; return alSym("val-not-nil") }(),
								tRef,
								fRef,
							}, []any{p, v1, cname})
						} else {
							return nil
						}
					} else {
						return nil
					}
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

// Tests only the SSA names whose single-use status matters for a threading candidate.
func xaAirOptLCbrSingleUsesP(names any, usesM any) any {
	return alOr(
		(names == nil),
		func() any {
			return alAnd(
				alEqual(alGet(usesM, alHead(names)), 1),
				func() any {
					return xaAirOptLCbrSingleUsesP(alTail(names), usesM)
				},
			)
		},
	)
}

// Shares a whole-function use count lazily across the structurally eligible branch joins.
func xaAirOptLBuildPtCbrMaps(blocks any, b any, nb any, usesM any, ptM any, cbrM any) any {
	if (b >= nb) {
		return alCons(ptM, cbrM)
	} else {
		blk := alVecRef(blocks, b)
		bname := xaAirBlkName(blk)
		pt := xaAirOptLPassthruTarget(blk)
		npt := func() any { if (pt == nil) { return ptM }; return alPut(ptM, bname, pt) }()
		cand := func() any { if (pt == nil) { return xaAirOptLCbrCandidate(blk) }; return nil }()
		nu := func() any { if ((!(cand == nil)) && (usesM == nil)) { return xaAirOptCountUsesBlks(blocks, 0, nb, map[any]any{}) }; return usesM }()
		ncbr := func() any { if ((!(cand == nil)) && alTruthy(xaAirOptLCbrSingleUsesP(alTail(cand), nu))) { return alPut(cbrM, bname, alHead(cand)) }; return cbrM }()
		return xaAirOptLBuildPtCbrMaps(blocks, alWrap((b + 1)), nb, nu, npt, ncbr)
	}
}

// First pass of xa-air-opt-l-pt-cbr-maps: the passthrough map plus the threading candidates in block order, each
// `(bname shape . names)`, with `want` giving every candidate name a distinct counter slot below `nw`.
// Returns `(pt-m cands-rev want nw)`.
func xaAirOptLPtCbrScan(blocks any, b any, nb any, ptM any, cands any, want any, nw int64) any {
	if (b >= nb) {
		return []any{ptM, cands, want, nw}
	} else {
		blk := alVecRef(blocks, b)
		bname := xaAirBlkName(blk)
		pt := xaAirOptLPassthruTarget(blk)
		cand := func() any { if (pt == nil) { return xaAirOptLCbrCandidate(blk) }; return nil }()
		if (!(pt == nil)) {
			return xaAirOptLPtCbrScan(blocks, alWrap((b + 1)), nb, alPut(ptM, bname, pt), cands, want, nw)
		} else if (cand == nil) {
			return xaAirOptLPtCbrScan(blocks, alWrap((b + 1)), nb, ptM, cands, want, nw)
		} else {
			wr := xaAirOptLCbrWantNames(alTail(cand), want, nw)
			return xaAirOptLPtCbrScan(
				blocks,
				alWrap((b + 1)),
				nb,
				ptM,
				alCons(alCons(bname, cand), cands),
				alHead(wr),
				alTail(wr),
			)
		}
	}
}

// Gives each not yet wanted name a fresh counter slot; returns `(want . nw)`.
func xaAirOptLCbrWantNames(names any, want any, nw int64) any {
	if (names == nil) {
		return alCons(want, nw)
	} else if alHas(want, alHead(names)) {
		return xaAirOptLCbrWantNames(alTail(names), want, nw)
	} else {
		return xaAirOptLCbrWantNames(alTail(names), alPut(want, alHead(names), nw), alWrap((nw + 1)))
	}
}

// Counts the uses of wanted names into their slots of `cnt` in place, walking operands exactly like
// xa-air-opt-count-uses-ops (edge arguments of `blk-ref` and `sw-arm` operands included).
// local
// !unique: cnt: !i64-vec, -> !i64-vec
func xaAirOptLCbrCountOps(wl any, want any, cnt []int64) []int64 {
	if (wl == nil) {
		return cnt
	} else {
		op := alHead(wl)
		rem := alTail(wl)
		if (!pairp(op)) {
			return xaAirOptLCbrCountOps(rem, want, cnt)
		} else {
			tag := alHead(op)
			if alEq(tag, alSym("var")) {
				k := alGet(want, alHead(alTail(op)))
				if (k == nil) {
					return xaAirOptLCbrCountOps(rem, want, cnt)
				} else {
					return xaAirOptLCbrCountOps(rem, want, i64VecSet(cnt, k, alWrap((alVecRef(cnt, k) + 1))))
				}
			} else if alEq(tag, alSym("blk-ref")) {
				args := nth(2, op)
				return xaAirOptLCbrCountOps(
					func() any { if (rem == nil) { return args }; return xaRevPrepend(args, rem) }(),
					want,
					cnt,
				)
			} else if alEq(tag, alSym("sw-arm")) {
				bref := nth(2, op)
				if (pairp(bref) && alEq(alHead(bref), alSym("blk-ref"))) {
					args := nth(2, bref)
					return xaAirOptLCbrCountOps(
						func() any { if (rem == nil) { return args }; return xaRevPrepend(args, rem) }(),
						want,
						cnt,
					)
				} else {
					return xaAirOptLCbrCountOps(rem, want, cnt)
				}
			} else {
				return xaAirOptLCbrCountOps(rem, want, cnt)
			}
		}
	}
}

// Counts wanted-name uses over one block's instruction arguments.
// local
// !unique: cnt: !i64-vec, -> !i64-vec
func xaAirOptLCbrCountInsts(insts any, i int64, n int64, want any, cnt []int64) []int64 {
	if (i >= n) {
		return cnt
	} else {
		return xaAirOptLCbrCountInsts(
			insts,
			alWrap((i + 1)),
			n,
			want,
			xaAirOptLCbrCountOps(xaAirInstArgs(alVecRef(insts, i)), want, cnt),
		)
	}
}

// Counts wanted-name uses over every block's instructions and terminator, like xa-air-opt-count-uses-blks.
// local
// !unique: cnt: !i64-vec, -> !i64-vec
func xaAirOptLCbrCountBlks(blocks any, b int64, nb int64, want any, cnt []int64) []int64 {
	if (b >= nb) {
		return cnt
	} else {
		blk := alVecRef(blocks, b)
		insts := xaAirBlkInsts(blk)
		term := xaAirBlkTerm(blk)
		return xaAirOptLCbrCountBlks(
			blocks,
			alWrap((b + 1)),
			nb,
			want,
			xaAirOptLCbrCountOps(
				func() any { if (term == nil) { return nil }; return xaAirTermArgs(term) }(),
				want,
				xaAirOptLCbrCountInsts(insts, 0, alLen(insts), want, cnt),
			),
		)
	}
}

// True when every name of a candidate has exactly one use in the counter slots.
func xaAirOptLCbrSingleSlotsP(names any, want any, cnt any) any {
	return alOr(
		(names == nil),
		func() any {
			return alAnd(
				(alVecRef(cnt, alGet(want, alHead(names))) == 1),
				func() any {
					return xaAirOptLCbrSingleSlotsP(alTail(names), want, cnt)
				},
			)
		},
	)
}

// Records each candidate whose names are all single-use (one candidate per block, so the visiting order is free).
func xaAirOptLCbrCollect(candsRev any, want any, cnt any, cbrM any) any {
	if (candsRev == nil) {
		return cbrM
	} else {
		c := alHead(candsRev)
		return xaAirOptLCbrCollect(
			alTail(candsRev),
			want,
			cnt,
			func() any { if alTruthy(xaAirOptLCbrSingleSlotsP(alTail(alTail(c)), want, cnt)) { return alPut(cbrM, alHead(c), alHead(alTail(c))) }; return cbrM }(),
		)
	}
}

// Passthrough and boolean-select threading maps `(pt-m . cbr-m)`, equal to xa-air-opt-l-build-pt-cbr-maps' but counting
// only the uses of the candidates' single-use names (in a dense counter vector) instead of every SSA name.
func xaAirOptLPtCbrMaps(blocks any, nb int64) any {
	sc := xaAirOptLPtCbrScan(blocks, 0, nb, map[any]any{}, nil, map[any]any{}, 0)
	cands := nth(1, sc)
	nw := nth(3, sc)
	if (cands == nil) {
		return alCons(nth(0, sc), map[any]any{})
	} else if (nw > xaAirOptDenseCap()) {
		return xaAirOptLBuildPtCbrMaps(blocks, 0, nb, nil, map[any]any{}, map[any]any{})
	} else {
		cnt := xaAirOptLCbrCountBlks(
			blocks,
			0,
			nb,
			nth(2, sc),
			i64VecMake(func() any { if (nw == 0) { return 1 }; return nw }(), 0),
		)
		return alCons(nth(0, sc), xaAirOptLCbrCollect(cands, nth(2, sc), cnt, map[any]any{}))
	}
}

// Scans a predecessor for selected booleans and local constants; resolves the truth of the given edge argument.
func xaAirOptLScanPredSelects(insts any, i any, n any, defM any, selM any, argOp any) any {
	if (i >= n) {
		kind := xaAirOptValKind(argOp, defM)
		if alEq(kind, alSym("k-nil")) {
			return alSym("nil-val")
		} else if alEq(kind, alSym("k-non-nil")) {
			return alSym("non-nil-val")
		} else {
			return alGet(selM, xaAirVOpArg1(argOp))
		}
	} else {
		ins := alVecRef(insts, i)
		op := xaAirInstOp(ins)
		opstr := func() any { if stringp(op) { return op }; return alStr(op) }()
		dsts := xaAirInstDsts(ins)
		args := xaAirInstArgs(ins)
		d0 := func() any { if pairp(dsts) { return xaAirVDstName(alHead(dsts)) }; return nil }()
		if (!stringp(d0)) {
			return xaAirOptLScanPredSelects(insts, alWrap((i + 1)), n, defM, selM, argOp)
		} else if (alEqual(opstr, "h.const") && pairp(args)) {
			atag := xaAirVOpTag(nth(0, args))
			if alEq(atag, alSym("imm-nil")) {
				return xaAirOptLScanPredSelects(
					insts,
					alWrap((i + 1)),
					n,
					alPut(defM, d0, []any{alSym("const-nil")}),
					selM,
					argOp,
				)
			} else if (alEq(atag, alSym("imm-t")) ||
				alEq(atag, alSym("imm-sym")) ||
				alEq(atag, alSym("imm-i")) ||
				alEq(atag, alSym("imm-f")) ||
				alEq(atag, alSym("imm-str")) ||
				alEq(atag, alSym("imm-data"))) {
				return xaAirOptLScanPredSelects(
					insts,
					alWrap((i + 1)),
					n,
					alPut(defM, d0, []any{alSym("const-non-nil")}),
					selM,
					argOp,
				)
			} else {
				return xaAirOptLScanPredSelects(insts, alWrap((i + 1)), n, defM, selM, argOp)
			}
		} else if alEqual(opstr, "l.tag") {
			return xaAirOptLScanPredSelects(
				insts,
				alWrap((i + 1)),
				n,
				alPut(defM, d0, []any{alSym("const-non-nil")}),
				selM,
				argOp,
			)
		} else if (alEqual(opstr, "l.select") &&
			pairp(args) &&
			pairp(alTail(args)) &&
			pairp(alTail(alTail(args)))) {
			cOp := nth(0, args)
			tk := xaAirOptValKind(nth(1, args), defM)
			fk := xaAirOptValKind(nth(2, args), defM)
			nsel := func() any { if (alEq(xaAirVOpTag(cOp), alSym("var")) && (!(tk == nil)) && (!(fk == nil)) && (!(alEq(tk, fk)))) { return alPut(selM, d0, []any{cOp, alEq(tk, alSym("k-non-nil"))}) }; return selM }()
			return xaAirOptLScanPredSelects(insts, alWrap((i + 1)), n, defM, nsel, argOp)
		} else {
			return xaAirOptLScanPredSelects(insts, alWrap((i + 1)), n, defM, selM, argOp)
		}
	}
}

// Follows chains of parameterless passthrough-jump blocks (up to 32 hops, cycle-guarded) to the final 'blk-ref.
func xaAirOptLResolveBlkref(bref any, ptM any, visited any, steps any) any {
	if ((steps >= 32) || (!(pairp(bref) && alEq(alHead(bref), alSym("blk-ref"))))) {
		return bref
	} else {
		bname := nth(1, bref)
		bargs := nth(2, bref)
		if ((!(bargs == nil)) || alHas(visited, bname)) {
			return bref
		} else {
			tgt := alGet(ptM, bname)
			if (tgt == nil) {
				return bref
			} else {
				return xaAirOptLResolveBlkref(tgt, ptM, alPut(visited, bname, true), alWrap((steps + 1)))
			}
		}
	}
}

// Threads passthrough targets inside a single 'blk-ref or 'sw-arm operand.
func xaAirOptLThreadOp(opnd any, ptM any) any {
	if (!pairp(opnd)) {
		return alCons(opnd, nil)
	} else {
		tag := alHead(opnd)
		if alEq(tag, alSym("blk-ref")) {
			res := xaAirOptLResolveBlkref(opnd, ptM, map[any]any{}, 0)
			return alCons(res, (!(alEq(res, opnd))))
		} else if alEq(tag, alSym("sw-arm")) {
			bref := nth(2, opnd)
			res := xaAirOptLResolveBlkref(bref, ptM, map[any]any{}, 0)
			if alEq(res, bref) {
				return alCons(opnd, nil)
			} else {
				return alCons([]any{alSym("sw-arm"), nth(1, opnd), res}, true)
			}
		} else {
			return alCons(opnd, nil)
		}
	}
}

// Threads passthrough targets across an operand list for terminators or h.case instructions.
func xaAirOptLThreadOps(ops any, ptM any, acc any, chg any) any {
	if (ops == nil) {
		return alCons(reverse(acc), chg)
	} else {
		r := xaAirOptLThreadOp(alHead(ops), ptM)
		return xaAirOptLThreadOps(
			alTail(ops),
			ptM,
			alCons(alHead(r), acc),
			alOr(chg, func() any { return alTail(r) }),
		)
	}
}

// Threads one `br` arm passing branch condition `cname` (known `truth-p` on this arm) into a `b1-direct` cbr block.
func xaAirOptLThreadBrArm(bref any, cname any, truthP any, ptM any, cbrM any) any {
	if (!(alEq(xaAirVOpTag(bref), alSym("blk-ref")))) {
		return alCons(bref, nil)
	} else {
		bname := xaAirVOpArg1(bref)
		bargs := xaAirVOpArg2(bref)
		if (pairp(bargs) &&
			(alTail(bargs) == nil) &&
			alEq(xaAirVOpTag(alHead(bargs)), alSym("var")) &&
			alEqual(xaAirVOpArg1(alHead(bargs)), cname)) {
			cbr := alGet(cbrM, bname)
			if ((!(cbr == nil)) && alEq(nth(0, cbr), alSym("b1-direct"))) {
				raw := func() any { if alTruthy(truthP) { return nth(1, cbr) }; return nth(2, cbr) }()
				res := func() any { if (alLen(ptM) == 0) { return raw }; return xaAirOptLResolveBlkref(raw, ptM, map[any]any{}, 0) }()
				return alCons(res, true)
			} else {
				return alCons(bref, nil)
			}
		} else {
			return alCons(bref, nil)
		}
	}
}

// Rewrites a jump passing a b1 or boolean-selected val, or a br arm passing its own condition, into a cbr-m join block.
func xaAirOptLThreadCbrTerm(term any, insts any, ptM any, cbrM any) any {
	if ((term == nil) || (alLen(cbrM) == 0)) {
		return alCons(term, nil)
	} else {
		top := alStr(xaAirTermOp(term))
		targs := xaAirTermArgs(term)
		if (alEqual(top, "br") &&
			pairp(targs) &&
			pairp(alTail(targs)) &&
			pairp(alTail(alTail(targs))) &&
			alEq(xaAirVOpTag(nth(0, targs)), alSym("var"))) {
			cname := xaAirVOpArg1(nth(0, targs))
			tr := xaAirOptLThreadBrArm(nth(1, targs), cname, true, ptM, cbrM)
			fr := xaAirOptLThreadBrArm(nth(2, targs), cname, nil, ptM, cbrM)
			if (alTruthy(alTail(tr)) || alTruthy(alTail(fr))) {
				return alCons(xaAirMkTerm(
					"br",
					[]any{nth(0, targs), alHead(tr), alHead(fr)},
					xaAirTermSrc(term),
					xaAirTermAttrs(term),
				), true)
			} else {
				return alCons(term, nil)
			}
		} else if (!(alEqual(top, "jump") &&
			pairp(targs) &&
			(alTail(targs) == nil) &&
			alEq(xaAirVOpTag(alHead(targs)), alSym("blk-ref")))) {
			return alCons(term, nil)
		} else {
			bref := alHead(targs)
			bname := xaAirVOpArg1(bref)
			bargs := xaAirVOpArg2(bref)
			cbr := func() any { if (pairp(bargs) && (alTail(bargs) == nil)) { return alGet(cbrM, bname) }; return nil }()
			if (cbr == nil) {
				return alCons(term, nil)
			} else {
				argOp := alHead(bargs)
				ckind := nth(0, cbr)
				tRef0 := nth(1, cbr)
				fRef0 := nth(2, cbr)
				tRef := func() any { if (alLen(ptM) == 0) { return tRef0 }; return xaAirOptLResolveBlkref(tRef0, ptM, map[any]any{}, 0) }()
				fRef := func() any { if (alLen(ptM) == 0) { return fRef0 }; return xaAirOptLResolveBlkref(fRef0, ptM, map[any]any{}, 0) }()
				if (!(alEq(xaAirVOpTag(argOp), alSym("var")))) {
					return alCons(term, nil)
				} else if alEq(ckind, alSym("b1-direct")) {
					return alCons(xaAirMkTerm("br", []any{argOp, tRef, fRef}, xaAirTermSrc(term), xaAirTermAttrs(term)), true)
				} else {
					si := xaAirOptLScanPredSelects(insts, 0, alLen(insts), map[any]any{}, map[any]any{}, argOp)
					wantNonNilForT := alEq(ckind, alSym("val-not-nil"))
					if (si == nil) {
						return alCons(term, nil)
					} else if (alEq(si, alSym("nil-val")) || alEq(si, alSym("non-nil-val"))) {
						target := func() any { if alEq(alEq(si, alSym("non-nil-val")), wantNonNilForT) { return tRef }; return fRef }()
						return alCons(xaAirMkTerm("jump", []any{target}, xaAirTermSrc(term), xaAirTermAttrs(term)), true)
					} else {
						flagOp := nth(0, si)
						flagToT := alEq(nth(1, si), wantNonNilForT)
						return alCons(xaAirMkTerm(
							"br",
							[]any{
								flagOp,
								func() any { if alTruthy(flagToT) { return tRef }; return fRef }(),
								func() any { if alTruthy(flagToT) { return fRef }; return tRef }(),
							},
							xaAirTermSrc(term),
							xaAirTermAttrs(term),
						), true)
					}
				}
			}
		}
	}
}

// Applies conditional-branch threading first and falls back to passthrough threading on jump/br/switch terminators.
func xaAirOptLThreadTerm(term any, insts any, ptM any, cbrM any) any {
	if (term == nil) {
		return alCons(nil, nil)
	} else {
		cr := xaAirOptLThreadCbrTerm(term, insts, ptM, cbrM)
		t1 := alHead(cr)
		cchg := alTail(cr)
		if (!(cchg == nil)) {
			return cr
		} else {
			opstr := alStr(xaAirTermOp(t1))
			if ((alLen(ptM) > 0) &&
				(alEqual(opstr, "jump") || alEqual(opstr, "br") || alEqual(opstr, "switch"))) {
				r := xaAirOptLThreadOps(xaAirTermArgs(t1), ptM, nil, nil)
				if (alTail(r) == nil) {
					return alCons(t1, nil)
				} else {
					return alCons(xaAirMkTerm(xaAirTermOp(t1), alHead(r), xaAirTermSrc(t1), xaAirTermAttrs(t1)), true)
				}
			} else {
				return alCons(t1, nil)
			}
		}
	}
}

// Threads passthrough block references embedded inside h.case instructions within a block.
func xaAirOptLThreadInsts(insts any, i any, n any, ptM any, acc any, chg any) any {
	if ((i >= n) || (alLen(ptM) == 0)) {
		if ((chg == nil) || (alLen(ptM) == 0)) {
			return alCons(insts, nil)
		} else {
			return alCons(xaAirListToVec(reverse(acc)), chg)
		}
	} else {
		ins := alVecRef(insts, i)
		op := xaAirInstOp(ins)
		ir := func() any {
			if (alEqual(op, "h.case") || alEq(op, alSym("h.case"))) {
				r := xaAirOptLThreadOps(xaAirInstArgs(ins), ptM, nil, nil)
				if (alTail(r) == nil) {
					return alCons(ins, nil)
				} else {
					return alCons(xaAirMkInst(
						xaAirInstDsts(ins),
						op,
						alHead(r),
						xaAirInstFacts(ins),
						xaAirInstSrc(ins),
						xaAirInstAttrs(ins),
					), true)
				}
			} else {
				return alCons(ins, nil)
			}
		}()
		return xaAirOptLThreadInsts(
			insts,
			alWrap((i + 1)),
			n,
			ptM,
			alCons(alHead(ir), acc),
			alOr(chg, func() any { return alTail(ir) }),
		)
	}
}

// Applies instruction (optional h.case scan) and terminator jump threading across every block in a function.
func xaAirOptLThreadBlksOpt(blocks any, b any, nb any, ptM any, cbrM any, scanInstsP any, acc any, chg any) any {
	if (b >= nb) {
		return alCons(xaAirListToVec(reverse(acc)), chg)
	} else {
		blk := alVecRef(blocks, b)
		ba := func() any { if pairp(blk) { return alTail(blk) }; return nil }()
		bb := func() any { if pairp(ba) { return alTail(ba) }; return nil }()
		bc := func() any { if pairp(bb) { return alTail(bb) }; return nil }()
		bd := func() any { if pairp(bc) { return alTail(bc) }; return nil }()
		insts := func() any { if pairp(bd) { return alHead(bd) }; return nil }()
		be := func() any { if pairp(bd) { return alTail(bd) }; return nil }()
		bf := func() any { if pairp(be) { return alTail(be) }; return nil }()
		ir := func() any { if alTruthy(scanInstsP) { return xaAirOptLThreadInsts(insts, 0, alLen(insts), ptM, nil, nil) }; return alCons(insts, nil) }()
		tr := xaAirOptLThreadTerm(
			func() any { if pairp(be) { return alHead(be) }; return nil }(),
			insts,
			ptM,
			cbrM,
		)
		bchg := alOr(alTail(ir), func() any { return alTail(tr) })
		nblk := func() any {
			if (bchg == nil) {
				return blk
			} else {
				return xaAirMkBlk(
					func() any { if pairp(ba) { return alHead(ba) }; return nil }(),
					func() any { if pairp(bb) { return alHead(bb) }; return nil }(),
					func() any { if pairp(bc) { return alHead(bc) }; return nil }(),
					alHead(ir),
					alHead(tr),
					func() any { if pairp(bf) { return alHead(bf) }; return nil }(),
				)
			}
		}()
		return xaAirOptLThreadBlksOpt(
			blocks,
			alWrap((b + 1)),
			nb,
			ptM,
			cbrM,
			scanInstsP,
			alCons(nblk, acc),
			alOr(chg, func() any { return bchg }),
		)
	}
}

// Applies instruction and terminator jump threading across every block in a function.
func xaAirOptLThreadBlks(blocks any, b any, nb any, ptM any, cbrM any, acc any, chg any) any {
	return xaAirOptLThreadBlksOpt(blocks, b, nb, ptM, cbrM, true, acc, chg)
}

// Orchestrates AIR-L passthrough and boolean-select conditional jump threading, optionally skipping h.case scans.
func xaAirOptLJumpThreadCoreOpt(blocks any, scanInstsP any) any {
	nb := alLen(blocks)
	maps := xaAirOptLPtCbrMaps(blocks, nb)
	ptM := alHead(maps)
	cbrM := alTail(maps)
	if ((alLen(ptM) == 0) && (alLen(cbrM) == 0)) {
		return alCons(blocks, nil)
	} else {
		return xaAirOptLThreadBlksOpt(blocks, 0, nb, ptM, cbrM, scanInstsP, nil, nil)
	}
}

// Orchestrates AIR-L passthrough and boolean-select conditional jump threading over a block vector.
func xaAirOptLJumpThreadCore(blocks any) any {
	return xaAirOptLJumpThreadCoreOpt(blocks, true)
}

// Standalone AIR-L jump-threading pass on a function.
func xaAirOptLJumpThread(fn any) any {
	tr := xaAirOptLJumpThreadCore(xaAirFnBlocks(fn))
	if (alTail(tr) == nil) {
		return fn
	} else {
		return xaAirOptRebuildFn(fn, alHead(tr))
	}
}

// Combined AIR-L CFG cleanup pass: jump threading -> unreachable block pruning -> reverse-RPO DCE.
func xaAirOptLCfgDce(fn any) any {
	blocks0 := xaAirFnBlocks(fn)
	blkidx0 := xaAirFnBlkidx(fn)
	tr := xaAirOptLJumpThreadCore(blocks0)
	pr := xaAirOptPruneUnreachableCore(alHead(tr), blkidx0)
	dr := xaAirOptDceCore(nth(0, pr), nth(1, pr))
	if (alTruthy(alTail(tr)) || alTruthy(nth(2, pr)) || alTruthy(alTail(dr))) {
		return xaAirOptRebuildFn(fn, alHead(dr))
	} else {
		return fn
	}
}

// Fast-path predicate for common pure/read-only AIR-H and AIR-L ops that never act as GVN memory/GC barriers
// when carrying no attribute overrides, dispatching by 1st and 3rd character to avoid xa-air-op-info scans.
func xaAirOptGvnNonbarrierFastP(op any) any {
	if (alLen(op) < 3) {
		return nil
	} else {
		c0 := alAt(op, 0)
		c2 := alAt(op, 2)
		if (c0 == 104) {
			if (c2 == 99) {
				return (alEqual(op, "h.const") || alEqual(op, "h.car") || alEqual(op, "h.cdr"))
			} else if (c2 == 101) {
				return alEqual(op, "h.eq")
			} else if (c2 == 102) {
				return (alEqual(op, "h.fx.add") ||
					alEqual(op, "h.fx.sub") ||
					alEqual(op, "h.fx.mul") ||
					alEqual(op, "h.fx.and") ||
					alEqual(op, "h.fx.or") ||
					alEqual(op, "h.fx.xor") ||
					alEqual(op, "h.fx.shl") ||
					alEqual(op, "h.fx.shr") ||
					alEqual(op, "h.fx.eq") ||
					alEqual(op, "h.fx.lt") ||
					alEqual(op, "h.fx.gt") ||
					alEqual(op, "h.fx.le") ||
					alEqual(op, "h.fx.ge"))
			} else if (c2 == 105) {
				return alEqual(op, "h.is")
			} else if (c2 == 110) {
				return alEqual(op, "h.null?")
			} else if (c2 == 114) {
				return alEqual(op, "h.refine")
			} else if (c2 == 115) {
				return (alEqual(op, "h.str.len") || alEqual(op, "h.str.byte"))
			} else if (c2 == 118) {
				return (alEqual(op, "h.vec.len") || alEqual(op, "h.vec.ref"))
			} else {
				return nil
			}
		} else if (!(c0 == 108)) {
			return nil
		} else if (c2 == 97) {
			return (alEqual(op, "l.add") || alEqual(op, "l.and") || alEqual(op, "l.add.ovf"))
		} else if (c2 == 101) {
			return alEqual(op, "l.eq")
		} else if (c2 == 102) {
			return (alEqual(op, "l.fix.word") ||
				alEqual(op, "l.fadd") ||
				alEqual(op, "l.fsub") ||
				alEqual(op, "l.fmul") ||
				alEqual(op, "l.fdiv") ||
				alEqual(op, "l.fsqrt") ||
				alEqual(op, "l.fma") ||
				alEqual(op, "l.fcmp"))
		} else if (c2 == 103) {
			return (alEqual(op, "l.gt") || alEqual(op, "l.ge"))
		} else if (c2 == 108) {
			return (alEqual(op, "l.load") ||
				alEqual(op, "l.loadx") ||
				alEqual(op, "l.load.imm") ||
				alEqual(op, "l.lt") ||
				alEqual(op, "l.le"))
		} else if (c2 == 109) {
			return (alEqual(op, "l.mul") || alEqual(op, "l.mul.ovf"))
		} else if (c2 == 110) {
			return (alEqual(op, "l.ne") || alEqual(op, "l.neg") || alEqual(op, "l.not"))
		} else if (c2 == 111) {
			return alEqual(op, "l.or")
		} else if (c2 == 115) {
			return (alEqual(op, "l.sub") ||
				alEqual(op, "l.sub.ovf") ||
				alEqual(op, "l.shl") ||
				alEqual(op, "l.shr") ||
				alEqual(op, "l.sar") ||
				alEqual(op, "l.select") ||
				alEqual(op, "l.sext"))
		} else if (c2 == 116) {
			return (alEqual(op, "l.tag") || alEqual(op, "l.tc.load"))
		} else if (c2 == 117) {
			return (alEqual(op, "l.ult") || alEqual(op, "l.ule") || alEqual(op, "l.ugt") || alEqual(op, "l.uge"))
		} else if (c2 == 118) {
			return alEqual(op, "l.val.bits")
		} else if (c2 == 120) {
			return alEqual(op, "l.xor")
		} else if (c2 == 122) {
			return alEqual(op, "l.zext")
		} else {
			return nil
		}
	}
}

// Reuse is bounded by calls, allocation, mutation, synchronization and GC. In particular,
// raw l.val.bits (and raw loads from heap memory) must not be kept live across a safepoint.
func xaAirOptGvnBarrierP(op any, attrs any) any {
	if ((attrs == nil) && alTruthy(xaAirOptGvnNonbarrierFastP(op))) {
		return nil
	} else {
		info := xaAirOpInfo(op)
		return alOr(
			(info == nil),
			func() any {
				return alOr(
					(!((nth(4, info) & 158) == 0)),
					func() any {
						return alOr(
							(!((nth(5, info) & 193) == 0)),
							func() any {
								return alOr(
									alEqual(op, "l.gc.check"),
									func() any {
										return alOr(alEqual(op, "h.case"), func() any { return xaAirOptGvnSpecialAttrsP(attrs) })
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

// Explicit effects, reuse, or safepoints must not be discarded or crossed by GVN.
func xaAirOptGvnSpecialAttrsP(attrs any) any {
	if (!pairp(attrs)) {
		return nil
	} else if alTruthy(xaAirOptGvnSpecialKeyP(alHead(attrs))) {
		return true
	} else {
		return xaAirOptGvnSpecialAttrsP(alTail(attrs))
	}
}

// Tests one attribute entry (an atom, or a list headed by its key) against eff/effects/safepoint/reuse.
func xaAirOptGvnSpecialKeyP(it any) any {
	k := alStr(func() any { if pairp(it) { return alHead(it) }; return it }())
	return (alEqual(k, "eff") || alEqual(k, "effects") || alEqual(k, "safepoint") || alEqual(k, "reuse"))
}

// Tests whether an attribute or fact list has an entry keyed `key` (an atom, or a list headed by it), matching
// xa-air-v-has-tag-p without printing list entries.
func xaAirOptTagsHasP(items any, key any) any {
	if (!pairp(items)) {
		return nil
	} else if alEqual(alStr(func() any { if pairp(alHead(items)) { return alHead(alHead(items)) }; return alHead(items) }()), key) {
		return true
	} else {
		return xaAirOptTagsHasP(alTail(items), key)
	}
}

// True for AIR-H numeric comparison opcodes that are total, NaN-free, and trap-free when both operands carry fix facts.
func xaAirOptHFix2CmpP(op any) any {
	if ((alLen(op) < 4) || (!(alAt(op, 0) == 104))) {
		return nil
	} else {
		c2 := alAt(op, 2)
		if (c2 == 108) {
			return (alEqual(op, "h.lt") || alEqual(op, "h.le"))
		} else if (c2 == 103) {
			return (alEqual(op, "h.gt") || alEqual(op, "h.ge"))
		} else if (c2 == 110) {
			return alEqual(op, "h.num.eq")
		} else if (c2 == 102) {
			return (alEqual(op, "h.fx.lt") ||
				alEqual(op, "h.fx.le") ||
				alEqual(op, "h.fx.gt") ||
				alEqual(op, "h.fx.ge") ||
				alEqual(op, "h.fx.eq"))
		} else {
			return nil
		}
	}
}

// Scans `attrs` once to confirm both `(k0 "fix")` and `(k1 "fix")` are present (`bits`: 1=k0, 2=k1).
func xaAirOptHBothFixAttrsLoop(attrs any, bits any) any {
	if (bits == 3) {
		return true
	} else if (!pairp(attrs)) {
		return nil
	} else {
		it := alHead(attrs)
		if (pairp(it) && pairp(alTail(it)) && alEqual(nth(1, it), "fix")) {
			k := func() any { if stringp(alHead(it)) { return alHead(it) }; return alStr(alHead(it)) }()
			if alEqual(k, "k0") {
				return xaAirOptHBothFixAttrsLoop(alTail(attrs), (bits | 1))
			} else if alEqual(k, "k1") {
				return xaAirOptHBothFixAttrsLoop(alTail(attrs), (bits | 2))
			} else {
				return xaAirOptHBothFixAttrsLoop(alTail(attrs), bits)
			}
		} else {
			return xaAirOptHBothFixAttrsLoop(alTail(attrs), bits)
		}
	}
}

// True when `attrs` carries both `(k0 "fix")` and `(k1 "fix")` from AIR-H fact narrowing.
func xaAirOptHBothFixAttrsP(attrs any) any {
	return alAnd(pairp(attrs), func() any { return xaAirOptHBothFixAttrsLoop(attrs, 0) })
}

// Returns the logical complement predicate key for proven-fixnum AIR-H comparisons (`lt <-> ge`, `le <-> gt`), else nil.
func xaAirOptGvnNegKey(key any) any {
	if ((!stringp(key)) || (alLen(key) < 11) || (!(alAt(key, 0) == 104)) || (!(alAt(key, 2) == 102))) {
		return nil
	} else {
		p := alSub(key, 0, 11)
		if alEqual(p, "h.fxcmp.lt:") {
			return alCat("h.fxcmp.ge:", alSub(key, 11, alLen(key)))
		} else if alEqual(p, "h.fxcmp.ge:") {
			return alCat("h.fxcmp.lt:", alSub(key, 11, alLen(key)))
		} else if alEqual(p, "h.fxcmp.le:") {
			return alCat("h.fxcmp.gt:", alSub(key, 11, alLen(key)))
		} else if alEqual(p, "h.fxcmp.gt:") {
			return alCat("h.fxcmp.le:", alSub(key, 11, alLen(key)))
		} else {
			return nil
		}
	}
}

// Selects only single-result expressions whose reuse never creates an effect or hoists a trap,
// dispatching by prefix character to avoid scanning all op names on every instruction.
func xaAirOptGvnOpP(op any, hi any) any {
	if (alLen(op) < 3) {
		return nil
	} else {
		c0 := alAt(op, 0)
		c2 := alAt(op, 2)
		if alTruthy(hi) {
			return alAnd(
				(c0 == 104),
				func() any {
					return func() any {
						if (c2 == 99) {
							return (alEqual(op, "h.car") || alEqual(op, "h.cdr"))
						} else if (c2 == 102) {
							return (alEqual(op, "h.fx.lt") ||
								alEqual(op, "h.fx.le") ||
								alEqual(op, "h.fx.gt") ||
								alEqual(op, "h.fx.ge") ||
								alEqual(op, "h.fx.eq"))
						} else if (c2 == 103) {
							return (alEqual(op, "h.gt") || alEqual(op, "h.ge"))
						} else if (c2 == 105) {
							return alEqual(op, "h.is")
						} else if (c2 == 108) {
							return (alEqual(op, "h.lt") || alEqual(op, "h.le"))
						} else if (c2 == 110) {
							return (alEqual(op, "h.null?") || alEqual(op, "h.num.eq"))
						} else if (c2 == 115) {
							return (alEqual(op, "h.str.len") || alEqual(op, "h.str.byte"))
						} else if (c2 == 118) {
							return alEqual(op, "h.vec.len")
						} else {
							return nil
						}
					}()
				},
			)
		} else {
			return alAnd(
				(c0 == 108),
				func() any {
					return func() any {
						if (c2 == 97) {
							return alEqual(op, "l.and")
						} else if (c2 == 101) {
							return alEqual(op, "l.eq")
						} else if (c2 == 102) {
							return alEqual(op, "l.fix.word")
						} else if (c2 == 108) {
							return (alEqual(op, "l.load.imm") || alEqual(op, "l.load"))
						} else if (c2 == 110) {
							return alEqual(op, "l.ne")
						} else if (c2 == 117) {
							return alEqual(op, "l.ult")
						} else if (c2 == 118) {
							return alEqual(op, "l.val.bits")
						} else {
							return nil
						}
					}()
				},
			)
		}
	}
}

// Keys a proven-fixnum AIR-H comparison under canonical `h.fxcmp.<op>:` prefixes.
func xaAirOptGvnFxcmpKey(op any, a any, b any) any {
	atag := xaAirVOpTag(a)
	btag := xaAirVOpTag(b)
	ck := func() any {
		if (alEqual(op, "h.lt") || alEqual(op, "h.fx.lt")) {
			return "h.fxcmp.lt"
		} else if (alEqual(op, "h.ge") || alEqual(op, "h.fx.ge")) {
			return "h.fxcmp.ge"
		} else if (alEqual(op, "h.le") || alEqual(op, "h.fx.le")) {
			return "h.fxcmp.le"
		} else if (alEqual(op, "h.gt") || alEqual(op, "h.fx.gt")) {
			return "h.fxcmp.gt"
		} else if (alEqual(op, "h.num.eq") || alEqual(op, "h.fx.eq")) {
			return "h.fxcmp.eq"
		} else {
			return nil
		}
	}()
	if (ck == nil) {
		return nil
	} else if (alEq(atag, alSym("var")) && alEq(btag, alSym("var"))) {
		an := xaAirVOpArg1(a)
		return alCat(ck, ":v", alStr(alLen(an)), ":", an, xaAirVOpArg1(b))
	} else if (alEq(atag, alSym("var")) && alEq(btag, alSym("imm-i"))) {
		return alCat(ck, ":vi:", xaAirVOpArg1(a), ":", alStr(xaAirVOpArg1(b)))
	} else if (alEq(atag, alSym("imm-i")) && alEq(btag, alSym("var"))) {
		return alCat(ck, ":iv:", alStr(xaAirVOpArg1(a)), ":", xaAirVOpArg1(b))
	} else {
		return nil
	}
}

// Keys equality-to-immediate and unsigned bounds tests, preserving the direction of l.ult.
func xaAirOptGvnTestKey(op any, a any, b any) any {
	if (alEq(xaAirVOpTag(a), alSym("var")) && alEq(xaAirVOpTag(b), alSym("imm-i"))) {
		return alCat(op, ":i", alStr(xaAirVOpArg1(b)), ":", xaAirVOpArg1(a))
	} else if ((!(alEqual(op, "l.ult"))) &&
		alEq(xaAirVOpTag(b), alSym("var")) &&
		alEq(xaAirVOpTag(a), alSym("imm-i"))) {
		return alCat(op, ":i", alStr(xaAirVOpArg1(a)), ":", xaAirVOpArg1(b))
	} else if (alEq(xaAirVOpTag(a), alSym("var")) && alEq(xaAirVOpTag(b), alSym("var"))) {
		an := xaAirVOpArg1(a)
		return alCat(op, ":v", alStr(alLen(an)), ":", an, xaAirVOpArg1(b))
	} else {
		return nil
	}
}

// Keys an eligible expression; length-prefix the arbitrary part of a two-name key.
func xaAirOptGvnKey(op any, args any, attrs any, hi any, valtbl any) any {
	a := alHead(args)
	b := alHead(alTail(args))
	atag := xaAirVOpTag(a)
	btag := xaAirVOpTag(b)
	if (pairp(args) && (alTail(args) == nil) && alEq(atag, alSym("var"))) {
		return alCat(op, ":", xaAirVOpArg1(a))
	} else if (alTruthy(hi) &&
		alEqual(op, "h.is") &&
		alEq(atag, alSym("imm-kind")) &&
		alEq(btag, alSym("var"))) {
		return alCat(op, ":", xaAirVOpArg1(a), ":", xaAirVOpArg1(b))
	} else if (alTruthy(hi) &&
		alEqual(op, "h.str.byte") &&
		alEq(atag, alSym("var")) &&
		(alEq(btag, alSym("var")) || alEq(btag, alSym("imm-i")))) {
		an := xaAirVOpArg1(a)
		if alEq(btag, alSym("var")) {
			return alCat("h.str.byte:v", alStr(alLen(an)), ":", an, xaAirVOpArg1(b))
		} else {
			return alCat("h.str.byte:i", alStr(xaAirVOpArg1(b)), ":", an)
		}
	} else if (alTruthy(hi) && alTruthy(xaAirOptHFix2CmpP(op)) && alTruthy(xaAirOptHBothFixAttrsP(attrs))) {
		return xaAirOptGvnFxcmpKey(op, a, b)
	} else if ((!alTruthy(hi)) &&
		alEqual(op, "l.and") &&
		alEq(atag, alSym("var")) &&
		alEq(btag, alSym("imm-i"))) {
		k := xaAirVOpArg1(b)
		if alEqual(k, 7) {
			return alCat("l.and:7:", xaAirVOpArg1(a))
		} else if alEqual(k, 248) {
			return alCat("l.and:248:", xaAirVOpArg1(a))
		} else {
			return nil
		}
	} else if ((!alTruthy(hi)) && (alEqual(op, "l.eq") || alEqual(op, "l.ne") || alEqual(op, "l.ult"))) {
		return xaAirOptGvnTestKey(op, a, b)
	} else if ((!alTruthy(hi)) &&
		(alEqual(op, "l.load.imm") || alEqual(op, "l.load")) &&
		alEq(atag, alSym("imm-type")) &&
		(alEq(btag, alSym("var")) || alEq(btag, alSym("imm-data"))) &&
		alEq(xaAirVOpTag(nth(2, args)), alSym("imm-i")) &&
		(alEqual(op, "l.load.imm") ||
			alEq(btag, alSym("imm-data")) ||
			alTruthy(xaAirVTypeIsP(xaAirVValType(xaAirVOpArg1(b), valtbl), "val")) ||
			alTruthy(xaAirVHasFactP(xaAirVValFacts(xaAirVOpArg1(b), valtbl), "immutable")))) {
		ty := xaAirVOpArg1(a)
		return alCat(op, func() any { if alEq(btag, alSym("var")) { return ":var:" }; return ":data:" }(), alStr(xaAirVOpArg1(nth(2, args))), ":", func() any { if stringp(ty) { return ty }; return formatSexp(ty) }(), ":", xaAirVOpArg1(b))
	} else {
		return nil
	}
}

// Scans for at least two potentially reusable expressions before building predecessor maps.
func xaAirOptGvnCandsInsts(insts any, i any, n any, seen any, hi any) any {
	if ((i >= n) || (seen >= 2)) {
		return seen
	} else {
		op0 := xaAirInstOp(alVecRef(insts, i))
		op := func() any { if stringp(op0) { return op0 }; return alStr(op0) }()
		return xaAirOptGvnCandsInsts(
			insts,
			alWrap((i + 1)),
			n,
			func() any { if alTruthy(xaAirOptGvnOpP(op, hi)) { return alWrap((seen + 1)) }; return seen }(),
			hi,
		)
	}
}

// Avoids a dataflow pass on functions too small to have a redundant expression.
func xaAirOptGvnCandsBlksP(blocks any, b any, nb any, seen any, hi any) any {
	if (seen >= 2) {
		return true
	} else if (b >= nb) {
		return nil
	} else {
		insts := xaAirBlkInsts(alVecRef(blocks, b))
		nseen := xaAirOptGvnCandsInsts(insts, 0, alLen(insts), seen, hi)
		return xaAirOptGvnCandsBlksP(blocks, alWrap((b + 1)), nb, nseen, hi)
	}
}

// Source blocks are visited once, with all of a source's edges processed together. A duplicate can only be
// the head of the predecessor list. Do not scan the accumulated fan-in of shared traps and switch targets.
// local
func xaAirOptGvnPredAdd(s any, b int64, m any) any {
	prev := alGet(m, s)
	if alEq(prev, alSym("handler")) {
		return m
	} else if (pairp(prev) && (alHead(prev) == b)) {
		return m
	} else {
		return alPut(m, s, alCons(b, prev))
	}
}

// Records a source block's blk-ref and sw-arm targets during the single RPO visit to that source.
// local
func xaAirOptLSpredArgs(args any, b int64, blkidx any, spredM any) any {
	if (args == nil) {
		return spredM
	} else {
		a := alHead(args)
		tag := func() any { if pairp(a) { return alHead(a) }; return nil }()
		s := func() any {
			if alEq(tag, alSym("blk-ref")) {
				return alGet(blkidx, nth(1, a))
			} else if alEq(tag, alSym("sw-arm")) {
				bref := nth(2, a)
				if (pairp(bref) && alEq(alHead(bref), alSym("blk-ref"))) {
					return alGet(blkidx, nth(1, bref))
				} else {
					return nil
				}
			} else {
				return nil
			}
		}()
		return xaAirOptLSpredArgs(
			alTail(args),
			b,
			blkidx,
			func() any { if (s == nil) { return spredM }; return xaAirOptGvnPredAdd(s, b, spredM) }(),
		)
	}
}

// Marks body-level transfers because they do not execute the source block's normal exit.
func xaAirOptGvnAbnormalArgs(args any, blkidx any, preds any) any {
	if (args == nil) {
		return preds
	} else {
		a := alHead(args)
		ref := func() any { if alEq(xaAirVOpTag(a), alSym("sw-arm")) { return nth(2, a) }; return a }()
		s := func() any { if alEq(xaAirVOpTag(ref), alSym("blk-ref")) { return alGet(blkidx, nth(1, ref)) }; return nil }()
		return xaAirOptGvnAbnormalArgs(
			alTail(args),
			blkidx,
			func() any { if (s == nil) { return preds }; return alPut(preds, s, alSym("handler")) }(),
		)
	}
}

// Marks handler targets so they cannot inherit a source block's normal-exit state.
// h.case is a body-level dispatch outside the optimizer's normal RPO model; skip GVN for that function.
func xaAirOptGvnBodyPreds(insts any, i any, n any, blkidx any, preds any) any {
	if (i >= n) {
		return preds
	} else {
		ins := alVecRef(insts, i)
		op := xaAirInstOp(ins)
		if (alEqual(op, "h.case") || alEq(op, alSym("h.case"))) {
			return nil
		} else if (alEqual(op, "h.catch.enter") || alEq(op, alSym("h.catch.enter"))) {
			return xaAirOptGvnBodyPreds(
				insts,
				alWrap((i + 1)),
				n,
				blkidx,
				xaAirOptGvnAbnormalArgs(xaAirInstArgs(ins), blkidx, preds),
			)
		} else {
			return xaAirOptGvnBodyPreds(insts, alWrap((i + 1)), n, blkidx, preds)
		}
	}
}

// Builds predecessor lists from reachable blocks, rejecting unmodelled transfers in the same scan.
func xaAirOptGvnPreds(rpo any, blocks any, blkidx any, preds any) any {
	if ((preds == nil) || (rpo == nil)) {
		return preds
	} else {
		b := alHead(rpo)
		blk := alVecRef(blocks, b)
		term := xaAirBlkTerm(blk)
		p1 := func() any { if (term == nil) { return preds }; return xaAirOptLSpredArgs(xaAirTermArgs(term), b, blkidx, preds) }()
		insts := xaAirBlkInsts(blk)
		return xaAirOptGvnPreds(
			alTail(rpo),
			blocks,
			blkidx,
			xaAirOptGvnBodyPreds(insts, 0, alLen(insts), blkidx, p1),
		)
	}
}

// Records a value and its guaranteed facts so reuse cannot discard a stronger SSA fact.
func xaAirOptGvnDef(dst any, facts any) any {
	return []any{xaAirVDstName(dst), xaAirVDstType(dst), facts}
}

// Copies an unchanged prefix into a reverse accumulator once GVN first edits a block.
func xaAirOptGvnPrefix(insts any, i any, end any, acc any) any {
	if (i >= end) {
		return acc
	} else {
		return xaAirOptGvnPrefix(insts, alWrap((i + 1)), end, alCons(alVecRef(insts, i), acc))
	}
}

// Reuses an available definition or materializes a predicate whose outcome is known on this path.
// local
func xaAirOptGvnInsts(insts []any, i int64, n int64, av any, subst any, tests any, acc any, chg any, hi any, valtbl any) any {
	if (i >= n) {
		return []any{
			func() any { if alTruthy(chg) { return xaAirListToVec(reverse(acc)) }; return insts }(),
			av,
			subst,
			tests,
			chg,
		}
	} else {
		orig := alVecRef(insts, i)
		ins := func() any { if (alLen(subst) == 0) { return orig }; return xaAirOptSubstInst(orig, subst) }()
		ia := func() any { if pairp(ins) { return alTail(ins) }; return nil }()
		dsts0 := func() any { if pairp(ia) { return alHead(ia) }; return nil }()
		ib := func() any { if pairp(ia) { return alTail(ia) }; return nil }()
		op0 := func() any { if pairp(ib) { return alHead(ib) }; return nil }()
		ic := func() any { if pairp(ib) { return alTail(ib) }; return nil }()
		iargs := func() any { if pairp(ic) { return alHead(ic) }; return nil }()
		id := func() any { if pairp(ic) { return alTail(ic) }; return nil }()
		ie := func() any { if pairp(id) { return alTail(id) }; return nil }()
		op := func() any { if stringp(op0) { return op0 }; return alStr(op0) }()
		eligible := xaAirOptGvnOpP(op, hi)
		dsts := func() any { if alTruthy(eligible) { return dsts0 }; return nil }()
		one := (pairp(dsts) && (alTail(dsts) == nil))
		facts := func() any { if (alTruthy(one) && pairp(id)) { return alHead(id) }; return nil }()
		avM := alVecRef(av, 0)
		avNonempty := (alLen(avM) > 0)
		attrs := func() any {
			if (alTruthy(one) || alTruthy(avNonempty)) {
				ig := func() any { if pairp(ie) { return alTail(ie) }; return nil }()
				if pairp(ig) {
					return alHead(ig)
				} else {
					return nil
				}
			} else {
				return nil
			}
		}()
		key := func() any {
			if (alTruthy(one) &&
				((facts == nil) ||
					(!(alTruthy(xaAirOptTagsHasP(facts, "unique")) || alTruthy(xaAirOptTagsHasP(facts, "young"))))) &&
				(!alTruthy(xaAirOptGvnSpecialAttrsP(attrs)))) {
				return xaAirOptGvnKey(op, iargs, attrs, hi, valtbl)
			} else {
				return nil
			}
		}()
		subChg := alOr(chg, func() any { return (!(alEq(orig, ins))) })
		if (key == nil) {
			next := func() any { if (alTruthy(avNonempty) && alTruthy(xaAirOptGvnBarrierP(op, attrs))) { return xaAirOptPmapEmpty() }; return av }()
			nacc := func() any {
				if alTruthy(chg) {
					return alCons(ins, acc)
				} else if alTruthy(subChg) {
					return alCons(ins, xaAirOptGvnPrefix(insts, 0, i, nil))
				} else {
					return nil
				}
			}()
			return xaAirOptGvnInsts(insts, alWrap((i + 1)), n, next, subst, tests, nacc, subChg, hi, valtbl)
		} else {
			dst := alHead(dsts)
			name := xaAirVDstName(dst)
			hit := func() any { if alTruthy(avNonempty) { return alGet(avM, key) }; return nil }()
			pred := func() any {
				if alTruthy(hi) {
					return alOr(
						alEqual(op, "h.is"),
						func() any {
							return alOr(alEqual(op, "h.null?"), func() any { return xaAirOptHFix2CmpP(op) })
						},
					)
				} else {
					return (alEqual(op, "l.eq") || alEqual(op, "l.ne") || alEqual(op, "l.ult"))
				}
			}()
			known := func() any { if (alTruthy(pred) && alTruthy(avNonempty)) { return nth(3, alGet(avM, alCat("?", key))) }; return nil }()
			if (!(known == nil)) {
				src := func() any { if pairp(ie) { return alHead(ie) }; return nil }()
				truth := alEq(known, alSym("true"))
				prefix := func() any { if alTruthy(chg) { return acc }; return xaAirOptGvnPrefix(insts, 0, i, nil) }()
				return xaAirOptGvnInsts(
					insts,
					alWrap((i + 1)),
					n,
					av,
					subst,
					alPut(tests, name, known),
					alCons(func() any { if alTruthy(hi) { return xaAirOptHB1FoldInst(dsts, src, attrs, truth) }; return xaAirOptLB1FoldInst(dsts, src, attrs, truth) }(), prefix),
					true,
					hi,
					valtbl,
				)
			} else if (pairp(hit) &&
				alTruthy(xaAirTypeEqP(xaAirVDstType(dst), nth(1, hit))) &&
				((facts == nil) || alEqual(facts, nth(2, hit)))) {
				return xaAirOptGvnInsts(
					insts,
					alWrap((i + 1)),
					n,
					av,
					alPut(subst, name, []any{alSym("var"), alHead(hit)}),
					tests,
					func() any { if alTruthy(chg) { return acc }; return xaAirOptGvnPrefix(insts, 0, i, nil) }(),
					true,
					hi,
					valtbl,
				)
			} else {
				nacc := func() any {
					if alTruthy(chg) {
						return alCons(ins, acc)
					} else if alTruthy(subChg) {
						return alCons(ins, xaAirOptGvnPrefix(insts, 0, i, nil))
					} else {
						return nil
					}
				}()
				return xaAirOptGvnInsts(
					insts,
					alWrap((i + 1)),
					n,
					func() any { if (hit == nil) { return xaAirOptPmapAdd(av, key, xaAirOptGvnDef(dst, facts)) }; return av }(),
					subst,
					func() any { if alTruthy(pred) { return alPut(tests, name, key) }; return tests }(),
					nacc,
					subChg,
					hi,
					valtbl,
				)
			}
		}
	}
}

// Applies branch outcome (and logical complement for proven-fixnum AIR-H comparisons) on just the corresponding edge.
func xaAirOptGvnInEdge(state any, bname any) any {
	av := alHead(state)
	br := alTail(state)
	if (br == nil) {
		return av
	} else {
		key := nth(0, br)
		truth := func() any {
			if alEqual(bname, nth(1, br)) {
				return alSym("true")
			} else if alEqual(bname, nth(2, br)) {
				return alSym("false")
			} else {
				return nil
			}
		}()
		if (truth == nil) {
			return av
		} else {
			def := alGet(alVecRef(av, 0), key)
			av1 := xaAirOptPmapPut(av, alCat("?", key), []any{alHead(def), nth(1, def), nth(2, def), truth})
			nkey := xaAirOptGvnNegKey(key)
			if (nkey == nil) {
				return av1
			} else {
				ndef := alGet(alVecRef(av, 0), nkey)
				origin := func() any { if (ndef == nil) { return def }; return ndef }()
				return xaAirOptPmapPut(
					av1,
					alCat("?", nkey),
					[]any{
						alHead(origin),
						nth(1, origin),
						nth(2, origin),
						func() any { if alEq(truth, alSym("true")) { return alSym("false") }; return alSym("true") }(),
					},
				)
			}
		}
	}
}

// Intersects available definitions at a CFG join. An unvisited predecessor (including a backedge)
// supplies no facts. Equality of the defining SSA name ensures every retained value dominates.
func xaAirOptGvnInRest(preds any, exitM any, bname any, av any) any {
	if ((preds == nil) || (alLen(alVecRef(av, 0)) == 0)) {
		return av
	} else {
		state := alGet(exitM, alHead(preds))
		if (state == nil) {
			return xaAirOptPmapEmpty()
		} else {
			return xaAirOptGvnInRest(
				alTail(preds),
				exitM,
				bname,
				xaAirOptPmapInter(av, xaAirOptGvnInEdge(state, bname)),
			)
		}
	}
}

// Starts handler or loop-entry paths without facts not proven on each incoming edge.
func xaAirOptGvnIn(preds any, exitM any, bname any) any {
	if (!pairp(preds)) {
		return xaAirOptPmapEmpty()
	} else {
		state := alGet(exitM, alHead(preds))
		if (state == nil) {
			return xaAirOptPmapEmpty()
		} else {
			av0 := xaAirOptGvnInEdge(state, bname)
			if (alTail(preds) == nil) {
				return av0
			} else {
				return xaAirOptGvnInRest(alTail(preds), exitM, bname, av0)
			}
		}
	}
}

// Describes a branch only if its defining test is still available after walking the block.
func xaAirOptGvnBranch(term any, av any, tests any) any {
	if ((!(term == nil)) && alEqual(alStr(xaAirTermOp(term)), "br") && (alLen(alVecRef(av, 0)) > 0)) {
		args := xaAirTermArgs(term)
		c := alHead(args)
		name := func() any { if alEq(xaAirVOpTag(c), alSym("var")) { return xaAirVOpArg1(c) }; return nil }()
		key := func() any { if (name == nil) { return nil }; return alGet(tests, name) }()
		tn := xaAirVOpArg1(nth(1, args))
		fn := xaAirVOpArg1(nth(2, args))
		if (stringp(key) && (!(alEqual(tn, fn))) && alEqual(alHead(alGet(alVecRef(av, 0), key)), name)) {
			return []any{key, tn, fn}
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Folds a branch using its known predicate or collapses two identical edges.
func xaAirOptGvnTerm(term any, av any, tests any) any {
	if ((!(term == nil)) && alEqual(alStr(xaAirTermOp(term)), "br")) {
		args := xaAirTermArgs(term)
		c := alHead(args)
		name := func() any { if alEq(xaAirVOpTag(c), alSym("var")) { return xaAirVOpArg1(c) }; return nil }()
		key := func() any { if (name == nil) { return nil }; return alGet(tests, name) }()
		avM := alVecRef(av, 0)
		edge := func() any { if (stringp(key) && (alLen(avM) > 0)) { return alGet(avM, alCat("?", key)) }; return nil }()
		truth := func() any { if stringp(key) { return func() any { if alEqual(name, alHead(edge)) { return nth(3, edge) }; return nil }() }; return key }()
		a := nth(1, args)
		b := nth(2, args)
		if (alEq(truth, alSym("true")) || alEqual(a, b)) {
			return xaAirMkTerm("jump", []any{a}, xaAirTermSrc(term), xaAirTermAttrs(term))
		} else if alEq(truth, alSym("false")) {
			return xaAirMkTerm("jump", []any{b}, xaAirTermSrc(term), xaAirTermAttrs(term))
		} else {
			return term
		}
	} else {
		return term
	}
}

// True when a terminator names no successor block (`ret`, `trap`, tail calls): its block's exit state is never read.
func xaAirOptGvnNoSuccP(term any) any {
	return alOr((term == nil), func() any { return xaAirOptGvnNoBlkrefP(xaAirTermArgs(term)) })
}

// True when no operand is a `blk-ref` or `sw-arm` CFG edge.
func xaAirOptGvnNoBlkrefP(args any) any {
	if (args == nil) {
		return true
	} else if (pairp(alHead(args)) &&
		(alEq(alHead(alHead(args)), alSym("blk-ref")) || alEq(alHead(alHead(args)), alSym("sw-arm")))) {
		return nil
	} else {
		return xaAirOptGvnNoBlkrefP(alTail(args))
	}
}

// Visits reachable blocks in RPO, keeping separate availability, copy, and predicate tables. An instruction-free
// terminal (a shared trap or bare `ret`) cannot introduce a normal or exceptional successor. Rewrite any operands but
// skip its potentially quadratic predecessor intersection, instruction walk, and unused exit-state insertion.
// local
func xaAirOptGvnRpoOpt(rpo any, blocks []any, predM any, exitM any, subst any, tests any, edits any, cfgChg any, hi any, valtbl any, hasHnd any) any {
	if (rpo == nil) {
		return []any{subst, edits, cfgChg, exitM, tests}
	} else {
		b := alHead(rpo)
		blk := alVecRef(blocks, b)
		ba := func() any { if pairp(blk) { return alTail(blk) }; return nil }()
		bb := func() any { if pairp(ba) { return alTail(ba) }; return nil }()
		bname := func() any { if pairp(bb) { return alHead(bb) }; return nil }()
		bc := func() any { if pairp(bb) { return alTail(bb) }; return nil }()
		bparams := func() any { if pairp(bc) { return alHead(bc) }; return nil }()
		bd := func() any { if pairp(bc) { return alTail(bc) }; return nil }()
		insts := func() any { if pairp(bd) { return alHead(bd) }; return nil }()
		ni := alLen(insts)
		be := func() any { if pairp(bd) { return alTail(bd) }; return nil }()
		term0 := func() any { if pairp(be) { return alHead(be) }; return nil }()
		bf := func() any { if pairp(be) { return alTail(be) }; return nil }()
		battrs := func() any { if pairp(bf) { return alHead(bf) }; return nil }()
		if ((ni == 0) && alTruthy(xaAirOptGvnNoSuccP(term0))) {
			nt := func() any { if (alLen(subst) == 0) { return term0 }; return xaAirOptSubstTerm(term0, subst) }()
			ne := func() any { if alEq(nt, term0) { return edits }; return alPut(edits, b, xaAirMkBlk(b, bname, bparams, insts, nt, battrs)) }()
			return xaAirOptGvnRpoOpt(
				alTail(rpo),
				blocks,
				predM,
				exitM,
				subst,
				tests,
				ne,
				cfgChg,
				hi,
				valtbl,
				hasHnd,
			)
		} else {
			preds := func() any { if ((b == 0) || (alTruthy(hasHnd) && alTruthy(xaAirOptTagsHasP(battrs, "handler")))) { return nil }; return alGet(predM, b) }()
			in := xaAirOptGvnIn(preds, exitM, bname)
			ir := xaAirOptGvnInsts(insts, 0, ni, in, subst, tests, nil, nil, hi, valtbl)
			av := nth(1, ir)
			nsubst := nth(2, ir)
			ntests := nth(3, ir)
			term := func() any { if (alLen(nsubst) == 0) { return term0 }; return xaAirOptSubstTerm(term0, nsubst) }()
			nterm := xaAirOptGvnTerm(term, av, ntests)
			nedits := func() any { if (alTruthy(alHead(alTail(alTail(alTail(alTail(ir)))))) || (!(alEq(nterm, term0)))) { return alPut(edits, b, xaAirMkBlk(b, bname, bparams, nth(0, ir), nterm, battrs)) }; return edits }()
			br := xaAirOptGvnBranch(nterm, av, ntests)
			return xaAirOptGvnRpoOpt(
				alTail(rpo),
				blocks,
				predM,
				alPut(exitM, b, alCons(av, br)),
				nsubst,
				ntests,
				nedits,
				alOr(cfgChg, func() any { return (!(alEq(nterm, term))) }),
				hi,
				valtbl,
				hasHnd,
			)
		}
	}
}

// Compatibility wrapper running GVN RPO walk with handler checks enabled.
func xaAirOptGvnRpo(rpo any, blocks any, predM any, exitM any, subst any, tests any, edits any, cfgChg any, hi any, valtbl any) any {
	return xaAirOptGvnRpoOpt(rpo, blocks, predM, exitM, subst, tests, edits, cfgChg, hi, valtbl, true)
}

// Builds predecessor lists from reachable blocks, skipping instruction scans when no handler/h.case is possible.
func xaAirOptGvnPredsOpt(rpo any, blocks any, blkidx any, preds any, scanInstsP any) any {
	if ((preds == nil) || (rpo == nil)) {
		return preds
	} else {
		b := alHead(rpo)
		blk := alVecRef(blocks, b)
		ba := func() any { if pairp(blk) { return alTail(blk) }; return nil }()
		bb := func() any { if pairp(ba) { return alTail(ba) }; return nil }()
		bc := func() any { if pairp(bb) { return alTail(bb) }; return nil }()
		bd := func() any { if pairp(bc) { return alTail(bc) }; return nil }()
		be := func() any { if pairp(bd) { return alTail(bd) }; return nil }()
		term := func() any { if pairp(be) { return alHead(be) }; return nil }()
		p1 := func() any { if (term == nil) { return preds }; return xaAirOptLSpredArgs(xaAirTermArgs(term), b, blkidx, preds) }()
		p2 := func() any {
			if alTruthy(scanInstsP) {
				insts := func() any { if pairp(bd) { return alHead(bd) }; return nil }()
				return xaAirOptGvnBodyPreds(insts, 0, alLen(insts), blkidx, p1)
			} else {
				return p1
			}
		}()
		return xaAirOptGvnPredsOpt(alTail(rpo), blocks, blkidx, p2, scanInstsP)
	}
}

// Runs availability-driven GVN and branch folding with precomputed has-hnd and scan-body-p; returns (blocks changed
// cfg-changed rpo-pair aux), preserving any RPO rebuilt here when edges did not change. aux is the
// (exit-m tests pred-m rpo-pair cfg-changed) dataflow state for the jump threader whenever the RPO walk ran, else nil.
func xaAirOptGvnOptAux(blocks any, blkidx any, rrOpt any, hi any, valtbl any, hasHnd any, scanBodyP any) any {
	nb := alLen(blocks)
	if (!(alTruthy(xaAirOptGvnCandsBlksP(blocks, 0, nb, 0, hi)))) {
		return []any{blocks, nil, nil, rrOpt, nil}
	} else {
		rrIn := func() any { if (rrOpt == nil) { return xaAirOptBlksRpoOpt(blocks, blkidx, hasHnd) }; return rrOpt }()
		rpo := alHead(rrIn)
		predM := xaAirOptGvnPredsOpt(
			rpo,
			blocks,
			blkidx,
			map[any]any{},
			alOr(hi, func() any { return alOr(hasHnd, func() any { return scanBodyP }) }),
		)
		if (predM == nil) {
			return []any{blocks, nil, nil, rrIn, nil}
		} else {
			rr := xaAirOptGvnRpoOpt(
				rpo,
				blocks,
				predM,
				map[any]any{},
				map[any]any{},
				map[any]any{},
				map[any]any{},
				nil,
				hi,
				valtbl,
				hasHnd,
			)
			subst := nth(0, rr)
			edits := nth(1, rr)
			aux := []any{nth(3, rr), nth(4, rr), predM, rrIn, nth(2, rr)}
			if (alLen(edits) == 0) {
				return []any{blocks, nil, nil, rrIn, aux}
			} else {
				merged := xaAirOptHMergeBlks(blocks, 0, nb, edits, nil)
				allVis := (xaListLen(rpo) == nb)
				cfgChg := nth(2, rr)
				return []any{
					func() any { if ((alLen(subst) == 0) || alTruthy(allVis)) { return merged }; return xaAirOptApplySubstBlks(merged, 0, nb, subst, nil) }(),
					true,
					cfgChg,
					func() any { if alTruthy(cfgChg) { return nil }; return rrIn }(),
					aux,
				}
			}
		}
	}
}

// Runs availability-driven GVN and branch folding with precomputed has-hnd and scan-body-p;
// returns (blocks changed cfg-changed rpo-pair) preserving any RPO rebuilt here when edges did not change.
func xaAirOptGvnOpt(blocks any, blkidx any, rrOpt any, hi any, valtbl any, hasHnd any, scanBodyP any) any {
	r := xaAirOptGvnOptAux(blocks, blkidx, rrOpt, hi, valtbl, hasHnd, scanBodyP)
	return []any{nth(0, r), nth(1, r), nth(2, r), nth(3, r)}
}

// Jump threading over GVN facts (AIR-H and AIR-L)
// A join instruction can be bypassed only when it is pure: no effects, no op flags, not protected, no explicit effects.
func xaAirOptJtPureInstsP(insts any, i any, n any) any {
	if (i >= n) {
		return true
	} else {
		ins := alVecRef(insts, i)
		op0 := xaAirInstOp(ins)
		op := func() any { if stringp(op0) { return op0 }; return alStr(op0) }()
		attrs := xaAirInstAttrs(ins)
		info := xaAirOpInfo(op)
		if ((!(info == nil)) &&
			(((nth(4, info) == 0) && (nth(5, info) == 0)) ||
				(alTruthy(xaAirOptHFix2CmpP(op)) && alTruthy(xaAirOptHBothFixAttrsP(attrs)))) &&
			(!alTruthy(xaAirOptProtectedOpP(op))) &&
			(!alTruthy(xaAirOptGvnSpecialAttrsP(attrs)))) {
			return xaAirOptJtPureInstsP(insts, alWrap((i + 1)), n)
		} else {
			return nil
		}
	}
}

// Returns (cond-name t-ref f-ref) when a block is a bypassable two-way join: not a handler or a loop header, at most
// `lim` pure instructions, and a `br` on a var between two distinct blk-refs that are not the block itself.
func xaAirOptJtCand(blk any, lim int64) any {
	term := xaAirBlkTerm(blk)
	insts := xaAirBlkInsts(blk)
	battrs := xaAirBlkAttrs(blk)
	bname := xaAirBlkName(blk)
	if ((!(term == nil)) &&
		alEqual(alStr(xaAirTermOp(term)), "br") &&
		(alLen(insts) <= lim) &&
		(!(alTruthy(xaAirOptTagsHasP(battrs, "handler")))) &&
		(!(alTruthy(xaAirOptTagsHasP(battrs, "loop-header"))))) {
		targs := xaAirTermArgs(term)
		c := nth(0, targs)
		tr := nth(1, targs)
		fr := nth(2, targs)
		if (alEq(xaAirVOpTag(c), alSym("var")) &&
			alEq(xaAirVOpTag(tr), alSym("blk-ref")) &&
			alEq(xaAirVOpTag(fr), alSym("blk-ref")) &&
			(!(alEqual(xaAirVOpArg1(tr), xaAirVOpArg1(fr)))) &&
			(!(alEqual(xaAirVOpArg1(tr), bname))) &&
			(!(alEqual(xaAirVOpArg1(fr), bname))) &&
			alTruthy(xaAirOptJtPureInstsP(insts, 0, alLen(insts)))) {
			return []any{xaAirVOpArg1(c), tr, fr}
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Lists non-entry candidate joins: up to eight instructions at AIR-H, or no params or instructions at AIR-L.
// Reject CFG backedges even without a loop-header attr: incoming args and GVN facts can refer to a prior
// execution of the join, but the edge evaluator keys both executions by the same SSA names.
func xaAirOptJtFindCands(blocks any, b any, nb any, predM any, rpoNum any, hi any, acc any) any {
	if (b >= nb) {
		return acc
	} else {
		blk := alVecRef(blocks, b)
		lim := func() any { if alTruthy(hi) { return 8 }; return 0 }()
		ps := func() any {
			if ((b > 0) &&
				(alLen(xaAirBlkInsts(blk)) <= lim) &&
				(alTruthy(hi) || (xaAirBlkParams(blk) == nil))) {
				return alGet(predM, b)
			} else {
				return nil
			}
		}()
		cand := func() any {
			if (pairp(ps) &&
				pairp(alTail(ps)) &&
				(!(alTruthy(xaAirOptHHasBackedgeP(ps, xaAirOptRnGet(rpoNum, b), rpoNum))))) {
				return xaAirOptJtCand(blk, lim)
			} else {
				return nil
			}
		}()
		return xaAirOptJtFindCands(
			blocks,
			alWrap((b + 1)),
			nb,
			predM,
			rpoNum,
			hi,
			func() any { if (cand == nil) { return acc }; return alCons(alCons(b, cand), acc) }(),
		)
	}
}

// Low three bits (the tag) of an integer word, BigInt-safe so an out-of-range constant can never reach `fxand`.
func xaAirOptJtLow3(n any) any {
	if alTruthy(xaAirLFixnumFits(n)) {
		return (n & 7)
	} else {
		r := alMod(n, 8)
		if (r < 0) {
			return (r + 8)
		} else {
			return r
		}
	}
}

// Value info used by threading evaluation: ('b . n) exact word bits (always fixnum-sized), ('t . k) known low-3-bit
// tag, or nil. Reads an immediate as a raw i64 (`raw`, AIR-L ops) or as a tagged fixnum (AIR-H ops and h.const);
// a fixnum outside +-2^57 has a tagged word beyond the fixnum range, so it yields only its tag 0.
func xaAirOptJtImmInfo(o any, raw any) any {
	tg := xaAirVOpTag(o)
	if alEq(tg, alSym("imm-i")) {
		n := xaAirVOpArg1(o)
		if (!(numberp(n) && (!f64p(n)) && alTruthy(xaAirLFixnumFits(n)))) {
			return nil
		} else if alTruthy(raw) {
			return alCons(alSym("b"), n)
		} else if ((n >= -144115188075855872) && (n <= 144115188075855871)) {
			return alCons(alSym("b"), (n * 8))
		} else {
			return alCons(true, 0)
		}
	} else if alEq(tg, alSym("imm-nil")) {
		return alCons(alSym("b"), 7)
	} else if (alEq(tg, alSym("imm-t")) || alEq(tg, alSym("imm-sym"))) {
		return xaAirOptJtFactsInfo([]any{[]any{"kind", "symbol"}})
	} else {
		return nil
	}
}

// Derives value info from a fact list (fix, tag or kind facts); a tag-7 value is exactly nil.
func xaAirOptJtFactsInfo(flist any) any {
	tg := xaAirOptHFactsKnownTag(flist)
	if (tg == 7) {
		return alCons(alSym("b"), 7)
	} else if (tg >= 0) {
		return alCons(true, tg)
	} else {
		return nil
	}
}

// Value info proven by a val-producing definition: constants, pointer tagging, fixnum words, or its facts.
func xaAirOptJtDefInfo(ins any) any {
	op0 := xaAirInstOp(ins)
	op := func() any { if stringp(op0) { return op0 }; return alStr(op0) }()
	args := xaAirInstArgs(ins)
	if (alEqual(op, "h.const") && pairp(args)) {
		ci := xaAirOptJtImmInfo(alHead(args), nil)
		if (ci == nil) {
			return xaAirOptJtFactsInfo(xaAirInstFacts(ins))
		} else {
			return ci
		}
	} else if (alEqual(op, "l.tag") &&
		pairp(args) &&
		pairp(alTail(args)) &&
		alEq(xaAirVOpTag(nth(1, args)), alSym("imm-i"))) {
		tg := xaAirVOpArg1(nth(1, args))
		if (!(numberp(tg) && (tg >= 0) && (tg <= 6))) {
			return nil
		} else {
			return alCons(true, tg)
		}
	} else if alEqual(op, "l.fix.word") {
		return alCons(true, 0)
	} else {
		return xaAirOptJtFactsInfo(xaAirInstFacts(ins))
	}
}

// Records value info for val block parameters carrying fix/tag/kind facts.
func xaAirOptJtParamInfo(params any, cst any) any {
	if (params == nil) {
		return cst
	} else {
		p := alHead(params)
		inf := func() any { if alEqual(alStr(xaAirVParamType(p)), "val") { return xaAirOptJtFactsInfo(xaAirVParamFacts(p)) }; return nil }()
		return xaAirOptJtParamInfo(
			alTail(params),
			func() any { if (inf == nil) { return cst }; return alPut(cst, xaAirVParamName(p), inf) }(),
		)
	}
}

// Records value info for every single-destination val definition in a block's instructions.
func xaAirOptJtInstInfo(insts any, i any, n any, cst any) any {
	if (i >= n) {
		return cst
	} else {
		ins := alVecRef(insts, i)
		dsts := xaAirInstDsts(ins)
		inf := func() any { if (pairp(dsts) && (alTail(dsts) == nil) && alEqual(alStr(xaAirVDstType(alHead(dsts))), "val")) { return xaAirOptJtDefInfo(ins) }; return nil }()
		return xaAirOptJtInstInfo(
			insts,
			alWrap((i + 1)),
			n,
			func() any { if (inf == nil) { return cst }; return alPut(cst, xaAirVDstName(alHead(dsts)), inf) }(),
		)
	}
}

// Records value info for one block's parameters and instructions unless the block was already scanned.
func xaAirOptJtScanBlk(blocks any, b any, cst any) any {
	if (!(alGet(cst, b) == nil)) {
		return cst
	} else {
		blk := alVecRef(blocks, b)
		c1 := xaAirOptJtParamInfo(xaAirBlkParams(blk), alPut(cst, b, true))
		insts := xaAirBlkInsts(blk)
		return xaAirOptJtInstInfo(insts, 0, alLen(insts), c1)
	}
}

// Records value info for a list of block ids.
func xaAirOptJtScanBlks(blocks any, bs any, cst any) any {
	if (!pairp(bs)) {
		return cst
	} else {
		return xaAirOptJtScanBlks(blocks, alTail(bs), xaAirOptJtScanBlk(blocks, alHead(bs), cst))
	}
}

// Builds the name -> value-info map from candidate joins and their predecessors only (where edge constants are
// defined), keeping the threader linear in the size of the candidate neighbourhoods. AIR-H only: AIR-L joins have no
// parameters, so constant operands could not differ between incoming edges.
func xaAirOptJtConstScan(cands any, blocks any, predM any, cst any) any {
	if (cands == nil) {
		return cst
	} else {
		b := alHead(alHead(cands))
		return xaAirOptJtConstScan(
			alTail(cands),
			blocks,
			predM,
			xaAirOptJtScanBlks(blocks, alGet(predM, b), xaAirOptJtScanBlk(blocks, b, cst)),
		)
	}
}

// Resolves an operand to value info: evaluated join results first, then scanned definitions, declared facts, and
// immediates. `cst` is (info-map . valtbl).
func xaAirOptJtInfo(o any, raw any, kap any, cst any) any {
	if alEq(xaAirVOpTag(o), alSym("var")) {
		nm := xaAirVOpArg1(o)
		k := xaAirOptJtAget(kap, nm)
		if (!(k == nil)) {
			return k
		} else {
			c := alGet(alHead(cst), nm)
			if (c == nil) {
				return xaAirOptJtValFactsInfo(nm, alTail(cst))
			} else {
				return c
			}
		}
	} else {
		return xaAirOptJtImmInfo(o, raw)
	}
}

// Value info from the declared facts of a val-typed SSA name, or nil for any other type.
func xaAirOptJtValFactsInfo(nm any, valtbl any) any {
	e := xaAirVValEntry(nm, valtbl)
	if (pairp(e) && alTruthy(xaAirVTypeIsP(nth(1, e), "val"))) {
		return xaAirOptJtFactsInfo(nth(2, e))
	} else {
		return nil
	}
}

// Wraps a boolean as exact b1 value info.
func xaAirOptJtB1(v any) any {
	return alCons(alSym("b"), func() any { if alTruthy(v) { return 1 }; return 0 }())
}

// Equality (`eqp`) or inequality of two operands: same var, two exact words, or a word whose tag rules out the other.
func xaAirOptJtEqInfo(eqp any, a0 any, a1 any, a any, b any) any {
	same := func() any {
		if (alEq(xaAirVOpTag(a0), alSym("var")) &&
			alEq(xaAirVOpTag(a1), alSym("var")) &&
			alEqual(xaAirVOpArg1(a0), xaAirVOpArg1(a1))) {
			return alSym("yes")
		} else if ((a == nil) || (b == nil)) {
			return nil
		} else if (alEq(alHead(a), alSym("b")) && alEq(alHead(b), alSym("b"))) {
			if (alTail(a) == alTail(b)) {
				return alSym("yes")
			} else {
				return alSym("no")
			}
		} else if (alEq(alHead(a), alSym("b")) && alEq(alHead(b), true)) {
			if (xaAirOptJtLow3(alTail(a)) == alTail(b)) {
				return nil
			} else {
				return alSym("no")
			}
		} else if (alEq(alHead(a), true) && alEq(alHead(b), alSym("b"))) {
			if (xaAirOptJtLow3(alTail(b)) == alTail(a)) {
				return nil
			} else {
				return alSym("no")
			}
		} else if (!(alTail(a) == alTail(b))) {
			return alSym("no")
		} else {
			return nil
		}
	}()
	if (same == nil) {
		return nil
	} else {
		return xaAirOptJtB1(func() any { if alTruthy(eqp) { return alEq(same, alSym("yes")) }; return alEq(same, alSym("no")) }())
	}
}

// Bitwise and of two infos: fixnum-sized exact words fold, and masking a word with 7 yields its tag.
func xaAirOptJtAndInfo(a any, b any) any {
	if (alEq(alHead(a), alSym("b")) && alEq(alHead(b), alSym("b"))) {
		if (alTruthy(xaAirLFixnumFits(alTail(a))) && alTruthy(xaAirLFixnumFits(alTail(b)))) {
			return alCons(alSym("b"), (alTail(a) & alTail(b)))
		} else if (alTail(b) == 7) {
			return alCons(alSym("b"), xaAirOptJtLow3(alTail(a)))
		} else if (alTail(a) == 7) {
			return alCons(alSym("b"), xaAirOptJtLow3(alTail(b)))
		} else {
			return nil
		}
	} else if (alEq(alHead(a), true) && alEq(alHead(b), alSym("b")) && (alTail(b) == 7)) {
		return alCons(alSym("b"), alTail(a))
	} else if (alEq(alHead(a), alSym("b")) && alEq(alHead(b), true) && (alTail(a) == 7)) {
		return alCons(alSym("b"), alTail(b))
	} else {
		return nil
	}
}

// Folds `h.is kind x` from x's value info through the AIR-H fact satisfaction and disjointness rules.
func xaAirOptJtIsInfo(kind any, x any) any {
	if (x == nil) {
		return nil
	} else {
		tg := func() any { if alEq(alHead(x), alSym("b")) { return xaAirOptJtLow3(alTail(x)) }; return alTail(x) }()
		f := func() any { if (tg == 0) { return "fix" }; return []any{"tag", tg} }()
		if alTruthy(xaAirOptHFactSatisfyP(f, kind)) {
			return xaAirOptJtB1(true)
		} else if alTruthy(xaAirOptHFactDisjointP(f, kind)) {
			return xaAirOptJtB1(nil)
		} else {
			return nil
		}
	}
}

// Evaluates one pure join instruction (operands already parameter-substituted) to value info, or nil when unknown.
// `dty` is the result type and `oty` the operand type of a raw AIR-L op: arithmetic, masking and ordered comparisons
// are evaluated only at i64, since narrower integer types wrap, and exact-word equality only on i64, val or ptr words.
// `l.fix.word` clears the low three bits (as both backends do).
func xaAirOptJtEvalOp(op any, args any, kap any, cst any, dty any, oty any) any {
	raw := ((alLen(op) > 1) && (alAt(op, 0) == 108))
	a0 := func() any { if pairp(args) { return alHead(args) }; return nil }()
	a1 := func() any { if (pairp(args) && pairp(alTail(args))) { return nth(1, args) }; return nil }()
	a := func() any { if (a0 == nil) { return nil }; return xaAirOptJtInfo(a0, raw, kap, cst) }()
	b := func() any { if (a1 == nil) { return nil }; return xaAirOptJtInfo(a1, raw, kap, cst) }()
	if alEqual(op, "h.const") {
		return a
	} else if alEqual(op, "l.val.bits") {
		if alEq(xaAirVOpTag(a0), alSym("var")) {
			return a
		} else {
			return nil
		}
	} else if alEqual(op, "l.fix.word") {
		if (pairp(a) && alEq(alHead(a), alSym("b"))) {
			return alCons(alSym("b"), (alTail(a) - xaAirOptJtLow3(alTail(a))))
		} else {
			return alCons(true, 0)
		}
	} else if alEqual(op, "h.null?") {
		if (a == nil) {
			return nil
		} else if alEq(alHead(a), alSym("b")) {
			return xaAirOptJtB1((alTail(a) == 7))
		} else {
			return xaAirOptJtB1((alTail(a) == 7))
		}
	} else if alEqual(op, "h.is") {
		if alEq(xaAirVOpTag(a0), alSym("imm-kind")) {
			return xaAirOptJtIsInfo(xaAirVOpArg1(a0), b)
		} else {
			return nil
		}
	} else if (alEqual(op, "h.eq") || alEqual(op, "h.ne")) {
		return xaAirOptJtEqInfo(alEqual(op, "h.eq"), a0, a1, a, b)
	} else if (alEqual(op, "l.eq") || alEqual(op, "l.ne")) {
		ok := alOr(
			xaAirVTypeIsP(oty, "i64"),
			func() any {
				return alOr(xaAirVTypeIsP(oty, "val"), func() any { return xaAirVTypeIsP(oty, "ptr") })
			},
		)
		return xaAirOptJtEqInfo(
			alEqual(op, "l.eq"),
			a0,
			a1,
			func() any { if alTruthy(ok) { return a }; return nil }(),
			func() any { if alTruthy(ok) { return b }; return nil }(),
		)
	} else if ((a == nil) || (b == nil)) {
		return nil
	} else if alEqual(op, "l.and") {
		if alTruthy(xaAirVTypeIsP(dty, "i64")) {
			return xaAirOptJtAndInfo(a, b)
		} else {
			return nil
		}
	} else if (!(alEq(alHead(a), alSym("b")) && alEq(alHead(b), alSym("b")))) {
		return nil
	} else if alTruthy(xaAirOptLCmpOpP(op)) {
		if alTruthy(xaAirVTypeIsP(oty, "i64")) {
			return xaAirOptJtB1(alTail(xaAirOptLEvalCmp(op, alTail(a), alTail(b))))
		} else {
			return nil
		}
	} else if alTruthy(xaAirOptLBinOpP(op)) {
		if alTruthy(xaAirVTypeIsP(dty, "i64")) {
			r := xaAirOptLEvalBin(op, alTail(a), alTail(b))
			if (r == nil) {
				return nil
			} else {
				return alCons(alSym("b"), alTail(r))
			}
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Type of the first SSA var among an instruction's operands, or nil when it has none.
func xaAirOptJtOpndTy(args any, valtbl any) any {
	if (args == nil) {
		return nil
	} else if alEq(xaAirVOpTag(alHead(args)), alSym("var")) {
		return xaAirVValType(xaAirVOpArg1(alHead(args)), valtbl)
	} else {
		return xaAirOptJtOpndTy(alTail(args), valtbl)
	}
}

// Looks up a name in a small association list of (name . value) bindings, or nil.
func xaAirOptJtAget(al any, nm any) any {
	if (al == nil) {
		return nil
	} else if alEqual(alHead(alHead(al)), nm) {
		return alTail(alHead(al))
	} else {
		return xaAirOptJtAget(alTail(al), nm)
	}
}

// Tests whether an operand list mentions a var bound in `sig`.
func xaAirOptJtArgsBoundP(args any, sig any) any {
	if (args == nil) {
		return nil
	} else if (alEq(xaAirVOpTag(alHead(args)), alSym("var")) &&
		(!(xaAirOptJtAget(sig, xaAirVOpArg1(alHead(args))) == nil))) {
		return true
	} else {
		return xaAirOptJtArgsBoundP(alTail(args), sig)
	}
}

// Substitutes join parameters (and earlier reused join results) in an operand list, keeping it when none applies.
func xaAirOptJtSubstArgs(args any, sig any) any {
	if ((sig == nil) || (!(alTruthy(xaAirOptJtArgsBoundP(args, sig))))) {
		return args
	} else {
		return xaAirOptJtSubstArgsLoop(args, sig, nil)
	}
}

// Rebuilds an operand list with `sig` bindings applied.
func xaAirOptJtSubstArgsLoop(args any, sig any, acc any) any {
	if (args == nil) {
		return reverse(acc)
	} else {
		a := alHead(args)
		r := func() any { if alEq(xaAirVOpTag(a), alSym("var")) { return xaAirOptJtAget(sig, xaAirVOpArg1(a)) }; return nil }()
		return xaAirOptJtSubstArgsLoop(
			alTail(args),
			sig,
			alCons(func() any { if (r == nil) { return a }; return r }(), acc),
		)
	}
}

// Truth of GVN predicate `key` (or its logical complement) on the edge from a predecessor with exit state `st` into `bname`.
func xaAirOptJtKeyTruth(st any, bname any, key any) any {
	e := alGet(alVecRef(alHead(st), 0), alCat("?", key))
	tr := func() any { if pairp(e) { return nth(3, e) }; return nil }()
	br := alTail(st)
	if (!(tr == nil)) {
		return tr
	} else if ((br == nil) || alEqual(nth(1, br), nth(2, br))) {
		return nil
	} else if alEqual(nth(0, br), key) {
		if alEqual(bname, nth(1, br)) {
			return alSym("true")
		} else if alEqual(bname, nth(2, br)) {
			return alSym("false")
		} else {
			return nil
		}
	} else {
		nk := xaAirOptGvnNegKey(key)
		if ((!(nk == nil)) && alEqual(nth(0, br), nk)) {
			if alEqual(bname, nth(1, br)) {
				return alSym("false")
			} else if alEqual(bname, nth(2, br)) {
				return alSym("true")
			} else {
				return nil
			}
		} else {
			return nil
		}
	}
}

// Evaluates a join block's instructions along one edge: exact infos where computable, else GVN predicate truths and
// available equivalent values from the predecessor's exit state `st`. `sig` and `kap` are association lists.
// Returns (sig . kap).
func xaAirOptJtEvalInsts(insts any, i any, n any, sig any, kap any, st any, bname any, hi any, valtbl any, cst any) any {
	if (i >= n) {
		return alCons(sig, kap)
	} else {
		ins := alVecRef(insts, i)
		op0 := xaAirInstOp(ins)
		op := func() any { if stringp(op0) { return op0 }; return alStr(op0) }()
		dsts := xaAirInstDsts(ins)
		d0 := func() any { if (pairp(dsts) && (alTail(dsts) == nil)) { return xaAirVDstName(alHead(dsts)) }; return nil }()
		args0 := xaAirInstArgs(ins)
		args := xaAirOptJtSubstArgs(args0, sig)
		rawP := ((alLen(op) > 1) && (alAt(op, 0) == 108))
		info := func() any {
			if (d0 == nil) {
				return nil
			} else {
				return xaAirOptJtEvalOp(
					op,
					args,
					kap,
					cst,
					func() any { if alTruthy(rawP) { return xaAirVDstType(alHead(dsts)) }; return nil }(),
					func() any { if alTruthy(rawP) { return xaAirOptJtOpndTy(args0, valtbl) }; return nil }(),
				)
			}
		}()
		key := func() any { if (stringp(d0) && alTruthy(xaAirOptGvnOpP(op, hi))) { return xaAirOptGvnKey(op, args, xaAirInstAttrs(ins), hi, valtbl) }; return nil }()
		tr := func() any { if (key == nil) { return nil }; return xaAirOptJtKeyTruth(st, bname, key) }()
		hit := func() any { if (key == nil) { return nil }; return alGet(alVecRef(alHead(st), 0), key) }()
		return xaAirOptJtEvalInsts(
			insts,
			alWrap((i + 1)),
			n,
			func() any { if pairp(hit) { return alCons(alCons(d0, []any{alSym("var"), alHead(hit)}), sig) }; return sig }(),
			func() any {
				if ((!(info == nil)) && pairp(hit)) {
					return alCons(alCons(d0, info), alCons(alCons(alHead(hit), info), kap))
				} else if (!(info == nil)) {
					return alCons(alCons(d0, info), kap)
				} else if alEq(tr, alSym("true")) {
					return alCons(alCons(d0, xaAirOptJtB1(true)), kap)
				} else if alEq(tr, alSym("false")) {
					return alCons(alCons(d0, xaAirOptJtB1(nil)), kap)
				} else {
					return kap
				}
			}(),
			st,
			bname,
			hi,
			valtbl,
			cst,
		)
	}
}

// Decides a join's branch condition on one edge: exact evaluated info, else the GVN predicate truth of the
// (substituted) condition on the edge. Returns 'true, 'false or nil.
func xaAirOptJtCondTruth(c any, sig any, kap any, tests any, st any, bname any, cst any) any {
	r := xaAirOptJtAget(sig, c)
	cop := func() any { if (r == nil) { return []any{alSym("var"), c} }; return r }()
	inf := xaAirOptJtInfo(cop, true, kap, cst)
	if (pairp(inf) && alEq(alHead(inf), alSym("b")) && (alTail(inf) == 0)) {
		return alSym("false")
	} else if (pairp(inf) && alEq(alHead(inf), alSym("b")) && (alTail(inf) == 1)) {
		return alSym("true")
	} else if (!(alEq(xaAirVOpTag(cop), alSym("var")))) {
		return nil
	} else {
		tk := alGet(tests, xaAirVOpArg1(cop))
		if stringp(tk) {
			return xaAirOptJtKeyTruth(st, bname, tk)
		} else if (alEq(tk, alSym("true")) || alEq(tk, alSym("false"))) {
			return tk
		} else {
			return nil
		}
	}
}

// Returns a predecessor terminator's single blk-ref to block `bname` (jump or br only), or nil.
func xaAirOptJtEdgeRef(pblk any, bname any) any {
	term := xaAirBlkTerm(pblk)
	if (term == nil) {
		return nil
	} else {
		top := alStr(xaAirTermOp(term))
		if (!(alEqual(top, "jump") || alEqual(top, "br"))) {
			return nil
		} else {
			return xaAirOptJtEdgeRefLoop(xaAirTermArgs(term), bname, nil, 0)
		}
	}
}

// Scans terminator operands for blk-refs to `bname`, returning the ref only when there is exactly one.
func xaAirOptJtEdgeRefLoop(args any, bname any, found any, cnt int64) any {
	if (args == nil) {
		if (cnt == 1) {
			return found
		} else {
			return nil
		}
	} else if (alEq(xaAirVOpTag(alHead(args)), alSym("blk-ref")) &&
		alEqual(xaAirVOpArg1(alHead(args)), bname)) {
		return xaAirOptJtEdgeRefLoop(alTail(args), bname, alHead(args), alWrap((cnt + 1)))
	} else {
		return xaAirOptJtEdgeRefLoop(alTail(args), bname, found, cnt)
	}
}

// Binds join parameter names to a predecessor's edge arguments as an association list.
func xaAirOptJtBindParams(params any, args any, sig any) any {
	if ((params == nil) || (args == nil)) {
		return sig
	} else {
		return xaAirOptJtBindParams(
			alTail(params),
			alTail(args),
			alCons(alCons(xaAirVParamName(alHead(params)), alHead(args)), sig),
		)
	}
}

// Decides one predecessor edge into candidate `cand` = (b c t-ref f-ref): returns (p b s-ref o-name sig0) when the
// branch outcome is known on that edge, else nil.
func xaAirOptJtDecideEdge(p any, pref any, cand any, blk any, st any, tests any, cst any, hi any, valtbl any) any {
	bparams := xaAirBlkParams(blk)
	pargs := xaAirVOpArg2(pref)
	if (!(xaListLen(bparams) == xaListLen(pargs))) {
		return nil
	} else {
		sig0 := xaAirOptJtBindParams(bparams, pargs, nil)
		bname := xaAirBlkName(blk)
		insts := xaAirBlkInsts(blk)
		ev := xaAirOptJtEvalInsts(insts, 0, alLen(insts), sig0, nil, st, bname, hi, valtbl, cst)
		truth := xaAirOptJtCondTruth(nth(1, cand), alHead(ev), alTail(ev), tests, st, bname, cst)
		tref := nth(2, cand)
		fref := nth(3, cand)
		if alEq(truth, alSym("true")) {
			return []any{p, alHead(cand), tref, xaAirVOpArg1(fref), sig0}
		} else if alEq(truth, alSym("false")) {
			return []any{p, alHead(cand), fref, xaAirVOpArg1(tref), sig0}
		} else {
			return nil
		}
	}
}

// Collects the decided predecessor edges of one candidate join.
func xaAirOptJtDecidePreds(preds any, cand any, blk any, blocks any, exitM any, tests any, cst any, hi any, valtbl any, acc any) any {
	if (preds == nil) {
		return acc
	} else {
		p := alHead(preds)
		st := alGet(exitM, p)
		pref := func() any {
			if ((st == nil) ||
				((xaAirBlkParams(blk) == nil) && (alTail(st) == nil) && (alLen(alVecRef(alHead(st), 0)) == 0))) {
				return nil
			} else {
				return xaAirOptJtEdgeRef(alVecRef(blocks, p), xaAirBlkName(blk))
			}
		}()
		dec := func() any { if (pref == nil) { return nil }; return xaAirOptJtDecideEdge(p, pref, cand, blk, st, tests, cst, hi, valtbl) }()
		return xaAirOptJtDecidePreds(
			alTail(preds),
			cand,
			blk,
			blocks,
			exitM,
			tests,
			cst,
			hi,
			valtbl,
			func() any { if (dec == nil) { return acc }; return alCons(dec, acc) }(),
		)
	}
}

// Collects decided edges across all candidate joins.
func xaAirOptJtDecideCands(cands any, blocks any, exitM any, tests any, predM any, cst any, hi any, valtbl any, acc any) any {
	if (cands == nil) {
		return acc
	} else {
		cand := alHead(cands)
		return xaAirOptJtDecideCands(
			alTail(cands),
			blocks,
			exitM,
			tests,
			predM,
			cst,
			hi,
			valtbl,
			xaAirOptJtDecidePreds(
				alGet(predM, alHead(cand)),
				cand,
				alVecRef(blocks, alHead(cand)),
				blocks,
				exitM,
				tests,
				cst,
				hi,
				valtbl,
				acc,
			),
		)
	}
}

// Maps a block's parameter and destination names to its id.
func xaAirOptJtBlkDefs(insts any, i any, n any, b any, m any) any {
	if (i >= n) {
		return m
	} else {
		return xaAirOptJtBlkDefs(
			insts,
			alWrap((i + 1)),
			n,
			b,
			xaAirOptJtDstsPut(xaAirInstDsts(alVecRef(insts, i)), b, m),
		)
	}
}

// Maps each destination name to block id `b`.
func xaAirOptJtDstsPut(dsts any, b any, m any) any {
	if (dsts == nil) {
		return m
	} else {
		return xaAirOptJtDstsPut(alTail(dsts), b, alPut(m, xaAirVDstName(alHead(dsts)), b))
	}
}

// Maps each block parameter name to block id `b`.
func xaAirOptJtParamsPut(params any, b any, m any) any {
	if (params == nil) {
		return m
	} else {
		return xaAirOptJtParamsPut(alTail(params), b, alPut(m, xaAirVParamName(alHead(params)), b))
	}
}

// Maps every name defined by a decided join (parameters and instruction results) to the join's id.
func xaAirOptJtDefsMap(decs any, blocks any, m any) any {
	if (decs == nil) {
		return m
	} else {
		b := nth(1, alHead(decs))
		blk := alVecRef(blocks, b)
		insts := xaAirBlkInsts(blk)
		return xaAirOptJtDefsMap(
			alTail(decs),
			blocks,
			xaAirOptJtBlkDefs(insts, 0, alLen(insts), b, xaAirOptJtParamsPut(xaAirBlkParams(blk), b, m)),
		)
	}
}

// Records block `b` as a use site of the decided join defining SSA name `nm` (other than the join itself).
func xaAirOptJtUseName(nm any, b any, defsM any, acc any) any {
	d := alGet(defsM, nm)
	if ((d == nil) || (d == b)) {
		return acc
	} else {
		prev := alGet(acc, d)
		if (pairp(prev) && (alHead(prev) == b)) {
			return acc
		} else {
			return alPut(acc, d, alCons(b, prev))
		}
	}
}

// Records use sites for the SSA names among a blk-ref's edge arguments.
func xaAirOptJtUseArgs(args any, b any, defsM any, acc any) any {
	if (args == nil) {
		return acc
	} else if alEq(xaAirVOpTag(alHead(args)), alSym("var")) {
		return xaAirOptJtUseArgs(
			alTail(args),
			b,
			defsM,
			xaAirOptJtUseName(xaAirVOpArg1(alHead(args)), b, defsM, acc),
		)
	} else {
		return xaAirOptJtUseArgs(alTail(args), b, defsM, acc)
	}
}

// Records use sites for every SSA name in an operand list, including blk-ref and sw-arm edge arguments.
func xaAirOptJtUseOps(ops any, b any, defsM any, acc any) any {
	if (ops == nil) {
		return acc
	} else {
		op := alHead(ops)
		tag := func() any { if pairp(op) { return alHead(op) }; return nil }()
		return xaAirOptJtUseOps(
			alTail(ops),
			b,
			defsM,
			func() any {
				if alEq(tag, alSym("var")) {
					return xaAirOptJtUseName(nth(1, op), b, defsM, acc)
				} else if alEq(tag, alSym("blk-ref")) {
					return xaAirOptJtUseArgs(nth(2, op), b, defsM, acc)
				} else if (alEq(tag, alSym("sw-arm")) && pairp(nth(2, op)) && alEq(alHead(nth(2, op)), alSym("blk-ref"))) {
					return xaAirOptJtUseArgs(nth(2, nth(2, op)), b, defsM, acc)
				} else {
					return acc
				}
			}(),
		)
	}
}

// Records the use sites in one block's instructions.
func xaAirOptJtUseInsts(insts any, i any, n any, b any, defsM any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		return xaAirOptJtUseInsts(
			insts,
			alWrap((i + 1)),
			n,
			b,
			defsM,
			xaAirOptJtUseOps(xaAirInstArgs(alVecRef(insts, i)), b, defsM, acc),
		)
	}
}

// Records the use sites in one block's instructions and terminator.
func xaAirOptJtUseBlk(blocks any, b any, defsM any, acc any) any {
	blk := alVecRef(blocks, b)
	insts := xaAirBlkInsts(blk)
	a1 := xaAirOptJtUseInsts(insts, 0, alLen(insts), b, defsM, acc)
	term := xaAirBlkTerm(blk)
	if (term == nil) {
		return a1
	} else {
		return xaAirOptJtUseOps(xaAirTermArgs(term), b, defsM, a1)
	}
}

// Maps each decided join id to the other blocks that use one of its names, scanning every block.
func xaAirOptJtUseBlocks(blocks any, b any, nb any, defsM any, acc any) any {
	if (b >= nb) {
		return acc
	} else {
		return xaAirOptJtUseBlocks(blocks, alWrap((b + 1)), nb, defsM, xaAirOptJtUseBlk(blocks, b, defsM, acc))
	}
}

// Same map, scanning only the RPO suffix after the earliest decided join: every reachable use of a join's names
// is dominated by that join and so follows it in RPO, and unreachable blocks stay unreachable after threading.
func xaAirOptJtUseRpo(rpo any, skip int64, blocks any, defsM any, acc any) any {
	if (rpo == nil) {
		return acc
	} else if (skip > 0) {
		return xaAirOptJtUseRpo(alTail(rpo), alWrap((skip - 1)), blocks, defsM, acc)
	} else {
		return xaAirOptJtUseRpo(
			alTail(rpo),
			0,
			blocks,
			defsM,
			xaAirOptJtUseBlk(blocks, alHead(rpo), defsM, acc),
		)
	}
}

// Smallest RPO position among the decided joins.
func xaAirOptJtMinRpo(decs any, rpoNum any, m int64) any {
	if (decs == nil) {
		return m
	} else {
		r := xaAirOptRnGet(rpoNum, nth(1, alHead(decs)))
		return xaAirOptJtMinRpo(
			alTail(decs),
			rpoNum,
			func() any { if ((!(r == nil)) && (r < m)) { return r }; return m }(),
		)
	}
}

// Tests whether some decided edge bypasses a join whose names are used outside it (a dominance check is then needed).
func xaAirOptJtNeedDomP(decs any, usesM any) any {
	if (decs == nil) {
		return nil
	} else if pairp(alGet(usesM, nth(1, alHead(decs)))) {
		return true
	} else {
		return xaAirOptJtNeedDomP(alTail(decs), usesM)
	}
}

// Substitutes the bypassed join's parameters in the chosen successor's edge arguments; 'bad if an argument names
// one of the join's instruction results, which the predecessor cannot supply.
func xaAirOptJtSubstSargs(args any, sig0 any, b any, defsM any, acc any) any {
	if (args == nil) {
		return reverse(acc)
	} else {
		a := alHead(args)
		nm := func() any { if alEq(xaAirVOpTag(a), alSym("var")) { return xaAirVOpArg1(a) }; return nil }()
		r := func() any { if (nm == nil) { return nil }; return xaAirOptJtAget(sig0, nm) }()
		if (!(r == nil)) {
			return xaAirOptJtSubstSargs(alTail(args), sig0, b, defsM, alCons(r, acc))
		} else if (stringp(nm) && alEqual(alGet(defsM, nm), b)) {
			return alSym("bad")
		} else {
			return xaAirOptJtSubstSargs(alTail(args), sig0, b, defsM, alCons(a, acc))
		}
	}
}

// Intersects two dominator-tree paths (Cooper-Harvey-Kennedy) by RPO number; -1 stands for the virtual root that
// joins the entry and handler roots.
func xaAirOptJtIsect(a int64, b int64, idom any, rpoNum any, fuel int64) int64 {
	if ((a < 0) || (b < 0) || (fuel <= 0)) {
		return -1
	} else if (a == b) {
		return a
	} else if (xaAirOptRnGet(rpoNum, a) > xaAirOptRnGet(rpoNum, b)) {
		pa := alGet(idom, a)
		if ((pa == nil) || (pa == a)) {
			return -1
		} else {
			return xaAirOptJtIsect(pa, b, idom, rpoNum, alWrap((fuel - 1)))
		}
	} else {
		pb := alGet(idom, b)
		if ((pb == nil) || (pb == b)) {
			return -1
		} else {
			return xaAirOptJtIsect(a, pb, idom, rpoNum, alWrap((fuel - 1)))
		}
	}
}

// Folds the processed predecessors of a block into its immediate-dominator candidate.
func xaAirOptJtIdomPreds(ps any, cur any, idom any, rpoNum any, fuel int64) any {
	if (!pairp(ps)) {
		return cur
	} else if (alGet(idom, alHead(ps)) == nil) {
		return xaAirOptJtIdomPreds(alTail(ps), cur, idom, rpoNum, fuel)
	} else if (cur == nil) {
		return xaAirOptJtIdomPreds(alTail(ps), alHead(ps), idom, rpoNum, fuel)
	} else {
		return xaAirOptJtIdomPreds(
			alTail(ps),
			xaAirOptJtIsect(alHead(ps), cur, idom, rpoNum, fuel),
			idom,
			rpoNum,
			fuel,
		)
	}
}

// One RPO pass of the iterative dominator computation; returns (idom . changed). Roots (entry, handler targets)
// are their own immediate dominators.
func xaAirOptJtIdomPass(rpo any, predM any, idom any, rpoNum any, fuel int64, chg any) any {
	if (rpo == nil) {
		return alCons(idom, chg)
	} else {
		b := alHead(rpo)
		ps := alGet(predM, b)
		if ((b == 0) || (!pairp(ps))) {
			return xaAirOptJtIdomPass(
				alTail(rpo),
				predM,
				func() any { if (alGet(idom, b) == nil) { return alPut(idom, b, b) }; return idom }(),
				rpoNum,
				fuel,
				chg,
			)
		} else {
			nd := xaAirOptJtIdomPreds(ps, nil, idom, rpoNum, fuel)
			if ((nd == nil) || alEqual(nd, alGet(idom, b))) {
				return xaAirOptJtIdomPass(alTail(rpo), predM, idom, rpoNum, fuel, chg)
			} else {
				return xaAirOptJtIdomPass(alTail(rpo), predM, alPut(idom, b, nd), rpoNum, fuel, true)
			}
		}
	}
}

// Computes immediate dominators over GVN's RPO and predecessor map, or nil if not stable within a few passes.
func xaAirOptJtIdom(rpo any, predM any, rpoNum any, idom any, rem int64) any {
	r := xaAirOptJtIdomPass(rpo, predM, idom, rpoNum, alWrap((xaAirOptRnCount(rpoNum) + 2)), nil)
	if (alTail(r) == nil) {
		return alHead(r)
	} else if (rem <= 1) {
		return nil
	} else {
		return xaAirOptJtIdom(rpo, predM, rpoNum, alHead(r), alWrap((rem - 1)))
	}
}

// Tests whether `o` dominates block `x` by walking x's immediate-dominator chain.
func xaAirOptJtDomP(o int64, x int64, idom any, fuel int64) any {
	if (o == x) {
		return true
	} else if (fuel <= 0) {
		return nil
	} else {
		p := alGet(idom, x)
		if ((p == nil) || (p < 0) || (p == x)) {
			return nil
		} else {
			return xaAirOptJtDomP(o, p, idom, alWrap((fuel - 1)))
		}
	}
}

// Tests whether every block in `us` is dominated by `o`.
func xaAirOptJtAllDomP(us any, o any, idom any, fuel int64) any {
	if (us == nil) {
		return true
	} else if alTruthy(xaAirOptJtDomP(o, alHead(us), idom, fuel)) {
		return xaAirOptJtAllDomP(alTail(us), o, idom, fuel)
	} else {
		return nil
	}
}

// A bypass of join `b` toward `s` keeps every outside use of b's names fresh when those uses lie in the dominator
// subtree of the other successor `o`, `o` is entered only from `b`, and `s` is outside that subtree: any path from
// `s` to such a use must then pass through `b`. `dm` is (idom . pred-m) over the unthreaded CFG.
func xaAirOptJtDomOkP(b any, o any, s any, us any, dm any) any {
	idom := alHead(dm)
	ops := func() any { if (o == nil) { return nil }; return alGet(alTail(dm), o) }()
	fuel := alWrap((alLen(idom) + 2))
	return alAnd(
		(!(o == nil)),
		func() any {
			return alAnd(
				(!(o == 0)),
				func() any {
					return alAnd(
						(!(s == nil)),
						func() any {
							return alAnd(
								pairp(ops),
								func() any {
									return alAnd(
										(alTail(ops) == nil),
										func() any {
											return alAnd(
												(alHead(ops) == b),
												func() any {
													return alAnd(
														(!(alTruthy(xaAirOptJtDomP(o, s, idom, fuel)))),
														func() any {
															return xaAirOptJtAllDomP(us, o, idom, fuel)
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

// Maps only instruction-defined names (excluding block parameters) of decided joins to their join id.
func xaAirOptJtInstDefsMap(decs any, blocks any, m any) any {
	if (decs == nil) {
		return m
	} else {
		b := nth(1, alHead(decs))
		insts := xaAirBlkInsts(alVecRef(blocks, b))
		return xaAirOptJtInstDefsMap(alTail(decs), blocks, xaAirOptJtBlkDefs(insts, 0, alLen(insts), b, m))
	}
}

// Renames a join's block parameters with a fresh `__jt<bid>` suffix; returns `(renamed-params subst-map var-args)`
// or nil if any renamed name collides with `valtbl`.
func xaAirOptJtRenameParams(params any, sfx any, valtbl any, pacc any, sm any, vacc any) any {
	if (params == nil) {
		return []any{reverse(pacc), sm, reverse(vacc)}
	} else {
		p := alHead(params)
		nm := xaAirVParamName(p)
		nnm := alCat(nm, sfx)
		if (!(xaAirVValEntry(nnm, valtbl) == nil)) {
			return nil
		} else {
			np := func() any { if (xaAirVParamFacts(p) == nil) { return []any{nnm, xaAirVParamType(p)} }; return []any{nnm, xaAirVParamType(p), xaAirVParamFacts(p)} }()
			return xaAirOptJtRenameParams(
				alTail(params),
				sfx,
				valtbl,
				alCons(np, pacc),
				alPut(sm, nm, []any{alSym("var"), nnm}),
				alCons([]any{alSym("var"), nnm}, vacc),
			)
		}
	}
}

// Reconstructs the predecessor's edge argument list in the exact order of `bparams` from `sig0`.
func xaAirOptJtSigArgs(bparams any, sig0 any, acc any) any {
	if (bparams == nil) {
		return reverse(acc)
	} else {
		v := xaAirOptJtAget(sig0, xaAirVParamName(alHead(bparams)))
		if (v == nil) {
			return nil
		} else {
			return xaAirOptJtSigArgs(alTail(bparams), sig0, alCons(v, acc))
		}
	}
}

// Tests whether decided edge `p -> b -> s` qualifies for AIR-H single-pred parameter lifting:
// `b` has parameters, zero instruction defs of `b` escape `b`, `s` is a non-handler/non-loop parameter-less
// block whose sole predecessor is `b`, `s` dominates all outside uses of `b` and does not dominate `p`.
func xaAirOptJtLiftOkP(p any, b any, s any, sref any, blocks any, us any, instUsesM any, cr any, liftsM any, liftTgtsM any, valtbl any) any {
	blk := alVecRef(blocks, b)
	bparams := xaAirBlkParams(blk)
	idom := alHead(cr)
	fuel := alWrap((alLen(idom) + 2))
	prev := alGet(liftsM, b)
	if ((s == nil) || (s == 0) || (s == b) || (p == b) || (p == s)) {
		return nil
	} else if ((bparams == nil) || pairp(xaAirVOpArg2(sref))) {
		return nil
	} else if (!(alGet(instUsesM, b) == nil)) {
		return nil
	} else if (!(prev == nil)) {
		return ((nth(0, prev) == s) && (!(alTruthy(xaAirOptJtDomP(s, p, idom, fuel)))))
	} else if (alHas(liftTgtsM, b) || alHas(liftTgtsM, s) || alHas(liftsM, s)) {
		return nil
	} else {
		sblk := alVecRef(blocks, s)
		sattrs := xaAirBlkAttrs(sblk)
		sps := alGet(alTail(cr), s)
		return alAnd(
			(xaAirBlkParams(sblk) == nil),
			func() any {
				return alAnd(
					(!(alTruthy(xaAirOptTagsHasP(sattrs, "handler")))),
					func() any {
						return alAnd(
							(!(alTruthy(xaAirOptTagsHasP(sattrs, "loop-header")))),
							func() any {
								return alAnd(
									pairp(sps),
									func() any {
										return alAnd(
											(alTail(sps) == nil),
											func() any {
												return alAnd(
													(alHead(sps) == b),
													func() any {
														return alAnd(
															(!(alTruthy(xaAirOptJtDomP(s, p, idom, fuel)))),
															func() any {
																return alAnd(
																	xaAirOptJtAllDomP(us, s, idom, fuel),
																	func() any {
																		return (!(xaAirOptJtRenameParams(bparams, alCat("__jt", alStr(b)), valtbl, nil, map[any]any{}, nil) == nil))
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

// Validates decided edges, returning `(oks . lifts-m)` where `oks` are `(p join-name new-ref)` rewrites and
// `lifts-m` maps lifted join ids `b -> (list s renamed-params subst-m var-args sname orig-params)`.
func xaAirOptJtValidLoop(decs any, blocks any, blkidx any, defsM any, usesM any, instUsesM any, cr any, hi any, valtbl any, oks any, liftsM any, liftTgtsM any) any {
	if (decs == nil) {
		return alCons(oks, liftsM)
	} else {
		dec := alHead(decs)
		p := nth(0, dec)
		b := nth(1, dec)
		sRef := nth(2, dec)
		sName := xaAirVOpArg1(sRef)
		nargs := xaAirOptJtSubstSargs(xaAirVOpArg2(sRef), nth(4, dec), b, defsM, nil)
		us := alGet(usesM, b)
		ok := func() any {
			if alEq(nargs, alSym("bad")) {
				return nil
			} else if (us == nil) {
				return true
			} else if (cr == nil) {
				return nil
			} else {
				return xaAirOptJtDomOkP(b, alGet(blkidx, nth(3, dec)), alGet(blkidx, sName), us, cr)
			}
		}()
		if alTruthy(ok) {
			return xaAirOptJtValidLoop(
				alTail(decs),
				blocks,
				blkidx,
				defsM,
				usesM,
				instUsesM,
				cr,
				hi,
				valtbl,
				alCons([]any{p, xaAirBlkName(alVecRef(blocks, b)), []any{alSym("blk-ref"), sName, nargs}}, oks),
				liftsM,
				liftTgtsM,
			)
		} else {
			s := func() any { if (alTruthy(hi) && (!(cr == nil)) && (nargs == nil)) { return alGet(blkidx, sName) }; return nil }()
			if ((!(s == nil)) &&
				alTruthy(xaAirOptJtLiftOkP(p, b, s, sRef, blocks, us, instUsesM, cr, liftsM, liftTgtsM, valtbl))) {
				blk := alVecRef(blocks, b)
				bparams := xaAirBlkParams(blk)
				pargs := xaAirOptJtSigArgs(bparams, nth(4, dec), nil)
				if (pargs == nil) {
					return xaAirOptJtValidLoop(
						alTail(decs),
						blocks,
						blkidx,
						defsM,
						usesM,
						instUsesM,
						cr,
						hi,
						valtbl,
						oks,
						liftsM,
						liftTgtsM,
					)
				} else {
					prev := alGet(liftsM, b)
					nlifts := func() any {
						if (!(prev == nil)) {
							return liftsM
						} else {
							rn := xaAirOptJtRenameParams(bparams, alCat("__jt", alStr(b)), valtbl, nil, map[any]any{}, nil)
							return alPut(liftsM, b, []any{s, nth(0, rn), nth(1, rn), nth(2, rn), sName, bparams})
						}
					}()
					ntgts := func() any { if (!(prev == nil)) { return liftTgtsM }; return alPut(liftTgtsM, s, b) }()
					return xaAirOptJtValidLoop(
						alTail(decs),
						blocks,
						blkidx,
						defsM,
						usesM,
						instUsesM,
						cr,
						hi,
						valtbl,
						alCons([]any{p, xaAirBlkName(blk), []any{alSym("blk-ref"), sName, pargs}}, oks),
						nlifts,
						ntgts,
					)
				}
			} else {
				return xaAirOptJtValidLoop(
					alTail(decs),
					blocks,
					blkidx,
					defsM,
					usesM,
					instUsesM,
					cr,
					hi,
					valtbl,
					oks,
					liftsM,
					liftTgtsM,
				)
			}
		}
	}
}

// Substitutes renamed parameters across all instructions of a lifted join block.
func xaAirOptJtSubstInstsVec(insts any, i any, n any, sm any, acc any) any {
	if (i >= n) {
		return xaAirListToVec(reverse(acc))
	} else {
		return xaAirOptJtSubstInstsVec(
			insts,
			alWrap((i + 1)),
			n,
			sm,
			alCons(xaAirOptSubstInst(alVecRef(insts, i), sm), acc),
		)
	}
}

// Builds `target-id -> orig-params` from `lifts-m` so `xa-air-opt-jt-apply` installs lifted parameters in O(1).
func xaAirOptJtLiftTgtsMap(ks any, liftsM any, m any) any {
	if (ks == nil) {
		return m
	} else {
		ent := alGet(liftsM, alHead(ks))
		return xaAirOptJtLiftTgtsMap(alTail(ks), liftsM, alPut(m, nth(0, ent), nth(5, ent)))
	}
}

// Replaces terminator blk-refs to bypassed joins (assoc list name -> new ref) in one operand list.
func xaAirOptJtRewriteArgs(args any, reps any, acc any) any {
	if (args == nil) {
		return reverse(acc)
	} else {
		a := alHead(args)
		hit := func() any { if alEq(xaAirVOpTag(a), alSym("blk-ref")) { return xaAirOptJtRepGet(reps, xaAirVOpArg1(a)) }; return nil }()
		return xaAirOptJtRewriteArgs(
			alTail(args),
			reps,
			alCons(func() any { if (hit == nil) { return a }; return hit }(), acc),
		)
	}
}

// Looks up the replacement blk-ref recorded for a bypassed join name in a (name . ref) list.
func xaAirOptJtRepGet(reps any, nm any) any {
	if (reps == nil) {
		return nil
	} else if alEqual(alHead(alHead(reps)), nm) {
		return alTail(alHead(reps))
	} else {
		return xaAirOptJtRepGet(alTail(reps), nm)
	}
}

// Groups threading rewrites by predecessor id: p -> assoc list (join-name . new-ref).
func xaAirOptJtGroup(oks any, m any) any {
	if (oks == nil) {
		return m
	} else {
		ok := alHead(oks)
		p := nth(0, ok)
		return xaAirOptJtGroup(alTail(oks), alPut(m, p, alCons(alCons(nth(1, ok), nth(2, ok)), alGet(m, p))))
	}
}

// Applies grouped terminator rewrites and any single-pred lifted parameters to the block vector,
// rewriting terminator blk-refs before applying `sm` so threaded edges out of a lifted join rename cleanly.
func xaAirOptJtApply(blocks any, b any, nb any, grp any, liftsM any, ltgtM any, acc any) any {
	if (b >= nb) {
		return xaAirListToVec(reverse(acc))
	} else {
		blk := alVecRef(blocks, b)
		reps := alGet(grp, b)
		lift := func() any { if (liftsM == nil) { return nil }; return alGet(liftsM, b) }()
		lpar := func() any { if (ltgtM == nil) { return nil }; return alGet(ltgtM, b) }()
		nblk := func() any {
			if ((reps == nil) && (lift == nil) && (lpar == nil)) {
				return blk
			} else if (!(lift == nil)) {
				nparams := nth(1, lift)
				sm := nth(2, lift)
				vargs := nth(3, lift)
				sname := nth(4, lift)
				insts := xaAirBlkInsts(blk)
				ninsts := xaAirOptJtSubstInstsVec(insts, 0, alLen(insts), sm, nil)
				term0 := xaAirBlkTerm(blk)
				reps1 := alCons(alCons(sname, []any{alSym("blk-ref"), sname, vargs}), reps)
				term1 := xaAirMkTerm(
					xaAirTermOp(term0),
					xaAirOptJtRewriteArgs(xaAirTermArgs(term0), reps1, nil),
					xaAirTermSrc(term0),
					xaAirTermAttrs(term0),
				)
				nterm := xaAirOptSubstTerm(term1, sm)
				return xaAirMkBlk(xaAirBlkId(blk), xaAirBlkName(blk), nparams, ninsts, nterm, xaAirBlkAttrs(blk))
			} else {
				term := xaAirBlkTerm(blk)
				nterm := func() any {
					if (reps == nil) {
						return term
					} else {
						return xaAirMkTerm(
							xaAirTermOp(term),
							xaAirOptJtRewriteArgs(xaAirTermArgs(term), reps, nil),
							xaAirTermSrc(term),
							xaAirTermAttrs(term),
						)
					}
				}()
				nparams := func() any { if (lpar == nil) { return xaAirBlkParams(blk) }; return lpar }()
				return xaAirMkBlk(
					xaAirBlkId(blk),
					xaAirBlkName(blk),
					nparams,
					xaAirBlkInsts(blk),
					nterm,
					xaAirBlkAttrs(blk),
				)
			}
		}()
		return xaAirOptJtApply(blocks, alWrap((b + 1)), nb, grp, liftsM, ltgtM, alCons(nblk, acc))
	}
}

// Threads every predecessor edge whose target join's branch the GVN dataflow state decides, sending it straight to
// the known successor; returns the rewritten blocks, or nil when nothing was threaded. AIR-H also bypasses joins
// whose names are used later (dominance-checked on GVN's unchanged CFG, lifting parameters onto a single-pred target
// when all outside uses lie under that target).
func xaAirOptJt(blocks any, blkidx any, aux any, hi any, valtbl any) any {
	exitM := nth(0, aux)
	tests := nth(1, aux)
	predM := nth(2, aux)
	rr := nth(3, aux)
	nb := alLen(blocks)
	cands := func() any { if ((!alTruthy(hi)) && (alLen(tests) == 0)) { return nil }; return xaAirOptJtFindCands(blocks, 0, nb, predM, alTail(rr), hi, nil) }()
	if (cands == nil) {
		return nil
	} else {
		cst := alCons(func() any { if alTruthy(hi) { return xaAirOptJtConstScan(cands, blocks, predM, map[any]any{}) }; return map[any]any{} }(), valtbl)
		decs := xaAirOptJtDecideCands(cands, blocks, exitM, tests, predM, cst, hi, valtbl, nil)
		if (decs == nil) {
			return nil
		} else {
			defsM := xaAirOptJtDefsMap(decs, blocks, map[any]any{})
			rpoOk := ((!(alTruthy(nth(4, aux)))) && pairp(rr))
			minRpo := func() any { if (alTruthy(rpoOk) && (alLen(defsM) > 0)) { return alWrap((xaAirOptJtMinRpo(decs, alTail(rr), nb) + 1)) }; return 0 }()
			usesM := func() any {
				if (alLen(defsM) == 0) {
					return defsM
				} else if alTruthy(rpoOk) {
					return xaAirOptJtUseRpo(alHead(rr), minRpo, blocks, defsM, map[any]any{})
				} else {
					return xaAirOptJtUseBlocks(blocks, 0, nb, defsM, map[any]any{})
				}
			}()
			needDom := alAnd(
				hi,
				func() any {
					return alAnd(rpoOk, func() any { return xaAirOptJtNeedDomP(decs, usesM) })
				},
			)
			idom := func() any { if alTruthy(needDom) { return xaAirOptJtIdom(alHead(rr), predM, alTail(rr), map[any]any{}, 6) }; return nil }()
			cr := func() any { if (idom == nil) { return nil }; return alCons(idom, predM) }()
			idefsM := func() any { if (cr == nil) { return map[any]any{} }; return xaAirOptJtInstDefsMap(decs, blocks, map[any]any{}) }()
			iusesM := func() any {
				if (alLen(idefsM) == 0) {
					return idefsM
				} else if alTruthy(rpoOk) {
					return xaAirOptJtUseRpo(alHead(rr), minRpo, blocks, idefsM, map[any]any{})
				} else {
					return xaAirOptJtUseBlocks(blocks, 0, nb, idefsM, map[any]any{})
				}
			}()
			vr := xaAirOptJtValidLoop(
				decs,
				blocks,
				blkidx,
				defsM,
				usesM,
				iusesM,
				cr,
				hi,
				valtbl,
				nil,
				map[any]any{},
				map[any]any{},
			)
			oks := alHead(vr)
			liftsM := alTail(vr)
			if (oks == nil) {
				return nil
			} else {
				hasLifts := (alLen(liftsM) > 0)
				ltgtM := func() any { if alTruthy(hasLifts) { return xaAirOptJtLiftTgtsMap(mapKeys(liftsM), liftsM, map[any]any{}) }; return nil }()
				return xaAirOptJtApply(
					blocks,
					0,
					nb,
					xaAirOptJtGroup(oks, map[any]any{}),
					func() any { if alTruthy(hasLifts) { return liftsM }; return nil }(),
					ltgtM,
					nil,
				)
			}
		}
	}
}

// Pure read-only AIR-H opcodes eligible for first-instruction Partial Redundancy Elimination across a join.
func xaAirOptHPreOpP(op any) any {
	return (alEqual(op, "h.str.byte") ||
		alEqual(op, "h.str.len") ||
		alEqual(op, "h.vec.len") ||
		alEqual(op, "h.car") ||
		alEqual(op, "h.cdr"))
}

// Classifies every predecessor of candidate join `s` into HIT `(p . (pref . vhit))` or MISS `(p . (pref . iargs))`.
// Returns `(hits . misses)` or nil if any predecessor cannot be safely rewritten.
func xaAirOptHPreClassify(preds any, sname any, sparams any, npar any, op any, iargs0 any, dty any, f0 any, attrs any, blocks any, exitM any, valtbl any, hits any, misses any) any {
	if (preds == nil) {
		return alCons(hits, misses)
	} else {
		p := alHead(preds)
		st := alGet(exitM, p)
		pref := func() any { if (st == nil) { return nil }; return xaAirOptJtEdgeRef(alVecRef(blocks, p), sname) }()
		if (pref == nil) {
			return nil
		} else {
			pargs := xaAirVOpArg2(pref)
			if (!(xaListLen(pargs) == npar)) {
				return nil
			} else {
				sig := xaAirOptJtBindParams(sparams, pargs, nil)
				iargs := xaAirOptJtSubstArgs(iargs0, sig)
				key := xaAirOptGvnKey(op, iargs, attrs, true, valtbl)
				hit := func() any { if (key == nil) { return nil }; return alGet(alVecRef(alHead(st), 0), key) }()
				if (pairp(hit) &&
					alTruthy(xaAirTypeEqP(dty, nth(1, hit))) &&
					((f0 == nil) || alEqual(f0, nth(2, hit)))) {
					return xaAirOptHPreClassify(
						alTail(preds),
						sname,
						sparams,
						npar,
						op,
						iargs0,
						dty,
						f0,
						attrs,
						blocks,
						exitM,
						valtbl,
						alCons([]any{p, pref, alHead(hit)}, hits),
						misses,
					)
				} else {
					return xaAirOptHPreClassify(
						alTail(preds),
						sname,
						sparams,
						npar,
						op,
						iargs0,
						dty,
						f0,
						attrs,
						blocks,
						exitM,
						valtbl,
						hits,
						alCons([]any{p, pref, iargs}, misses),
					)
				}
			}
		}
	}
}

// Checks that no predecessor in `preds` is the PRE split block `s` itself or was already touched by an
// earlier insertion, which is what makes inserting into every missing predecessor safe.
func xaAirOptHPrePredsOkP(preds any, s any, touched any) any {
	if (preds == nil) {
		return true
	} else if ((alHead(preds) == s) || alHas(touched, alHead(preds))) {
		return nil
	} else {
		return xaAirOptHPrePredsOkP(alTail(preds), s, touched)
	}
}

// Marks every predecessor id in `preds` in `touched`.
func xaAirOptHPreMark(preds any, touched any) any {
	if (preds == nil) {
		return touched
	} else {
		return xaAirOptHPreMark(alTail(preds), alPut(touched, alHead(preds), true))
	}
}

// Slices instructions `i..n` of `insts` into a fresh vector (dropping instruction 0 after PRE).
func xaAirOptHPreDrop0(insts any, i any, n any, acc any) any {
	if (i >= n) {
		return xaAirListToVec(reverse(acc))
	} else {
		return xaAirOptHPreDrop0(insts, alWrap((i + 1)), n, alCons(alVecRef(insts, i), acc))
	}
}

// Records terminator rewrites for every HIT predecessor of a PRE join (appending `(var vhit)` to the edge args).
func xaAirOptHPreHitReps(hits any, sname any, grp any) any {
	if (hits == nil) {
		return grp
	} else {
		h := alHead(hits)
		ph := nth(0, h)
		nargs := xaAppendFast(xaAirVOpArg2(nth(1, h)), []any{[]any{alSym("var"), nth(2, h)}})
		nref := []any{alSym("blk-ref"), sname, nargs}
		return xaAirOptHPreHitReps(
			alTail(hits),
			sname,
			alPut(grp, ph, alCons(alCons(sname, nref), alGet(grp, ph))),
		)
	}
}

// Scans joins `b..nb` for first-instruction read-only PRE candidates with >= 1 HIT pred and exactly 1 MISS pred.
func xaAirOptHPreScan(blocks any, b any, nb any, blkidx any, valtbl any, predM any, exitM any, touched any, grp any, modS any, newBlks any, nextId any) any {
	if (b >= nb) {
		return []any{grp, modS, reverse(newBlks)}
	} else {
		blk := alVecRef(blocks, b)
		sparams := xaAirBlkParams(blk)
		insts := xaAirBlkInsts(blk)
		sattrs := xaAirBlkAttrs(blk)
		preds := func() any {
			if ((b > 0) &&
				pairp(sparams) &&
				(alLen(insts) > 0) &&
				(!(alHas(touched, b))) &&
				(!(alTruthy(xaAirOptTagsHasP(sattrs, "handler")))) &&
				(!(alTruthy(xaAirOptTagsHasP(sattrs, "loop-header"))))) {
				return alGet(predM, b)
			} else {
				return nil
			}
		}()
		if (!(pairp(preds) && pairp(alTail(preds)) && alTruthy(xaAirOptHPrePredsOkP(preds, b, touched)))) {
			return xaAirOptHPreScan(
				blocks,
				alWrap((b + 1)),
				nb,
				blkidx,
				valtbl,
				predM,
				exitM,
				touched,
				grp,
				modS,
				newBlks,
				nextId,
			)
		} else {
			ins0 := alVecRef(insts, 0)
			op0 := xaAirInstOp(ins0)
			op := func() any { if stringp(op0) { return op0 }; return alStr(op0) }()
			dsts := xaAirInstDsts(ins0)
			f0 := xaAirInstFacts(ins0)
			attrs := xaAirInstAttrs(ins0)
			iargs0 := xaAirInstArgs(ins0)
			sigChk := xaAirOptJtBindParams(sparams, sparams, nil)
			if (!(pairp(dsts) &&
				(alTail(dsts) == nil) &&
				alTruthy(xaAirOptHPreOpP(op)) &&
				alTruthy(xaAirOptJtArgsBoundP(iargs0, sigChk)) &&
				((f0 == nil) ||
					(!(alTruthy(xaAirOptTagsHasP(f0, "unique")) || alTruthy(xaAirOptTagsHasP(f0, "young"))))) &&
				(!alTruthy(xaAirOptGvnSpecialAttrsP(attrs))))) {
				return xaAirOptHPreScan(
					blocks,
					alWrap((b + 1)),
					nb,
					blkidx,
					valtbl,
					predM,
					exitM,
					touched,
					grp,
					modS,
					newBlks,
					nextId,
				)
			} else {
				dst0 := alHead(dsts)
				d0 := xaAirVDstName(dst0)
				dty := xaAirVDstType(dst0)
				sname := xaAirBlkName(blk)
				cls := xaAirOptHPreClassify(
					preds,
					sname,
					sparams,
					xaListLen(sparams),
					op,
					iargs0,
					dty,
					f0,
					attrs,
					blocks,
					exitM,
					valtbl,
					nil,
					nil,
				)
				if ((cls == nil) ||
					(alHead(cls) == nil) ||
					(alTail(cls) == nil) ||
					(!(alTail(alTail(cls)) == nil))) {
					return xaAirOptHPreScan(
						blocks,
						alWrap((b + 1)),
						nb,
						blkidx,
						valtbl,
						predM,
						exitM,
						touched,
						grp,
						modS,
						newBlks,
						nextId,
					)
				} else {
					hits := alHead(cls)
					miss := alHead(alTail(cls))
					pm := nth(0, miss)
					pmRef := nth(1, miss)
					pmIargs := nth(2, miss)
					preName := alCat("__pre_", alStr(b), "_", alStr(pm))
					nd0 := alCat(d0, "__pre_", alStr(pm))
					if (alHas(blkidx, preName) || (!(xaAirVValEntry(nd0, valtbl) == nil))) {
						return xaAirOptHPreScan(
							blocks,
							alWrap((b + 1)),
							nb,
							blkidx,
							valtbl,
							predM,
							exitM,
							touched,
							grp,
							modS,
							newBlks,
							nextId,
						)
					} else {
						preIns := xaAirMkInst([]any{[]any{nd0, dty}}, op, pmIargs, f0, xaAirInstSrc(ins0), attrs)
						preArgs := xaAppendFast(xaAirVOpArg2(pmRef), []any{[]any{alSym("var"), nd0}})
						preTerm := xaAirMkTerm("jump", []any{[]any{alSym("blk-ref"), sname, preArgs}}, xaAirInstSrc(ins0), nil)
						preBlk := xaAirMkBlk(nextId, preName, nil, []any{preIns}, preTerm, nil)
						newPar := func() any { if (f0 == nil) { return []any{d0, dty} }; return []any{d0, dty, f0} }()
						sNblk := xaAirMkBlk(
							xaAirBlkId(blk),
							sname,
							xaAppendFast(sparams, []any{newPar}),
							xaAirOptHPreDrop0(insts, 1, alLen(insts), nil),
							xaAirBlkTerm(blk),
							sattrs,
						)
						grp1 := xaAirOptHPreHitReps(hits, sname, grp)
						grp2 := alPut(grp1, pm, alCons(alCons(sname, []any{alSym("blk-ref"), preName, nil}), alGet(grp1, pm)))
						touched1 := xaAirOptHPreMark(preds, alPut(touched, b, true))
						return xaAirOptHPreScan(
							blocks,
							alWrap((b + 1)),
							nb,
							blkidx,
							valtbl,
							predM,
							exitM,
							touched1,
							grp2,
							alPut(modS, b, sNblk),
							alCons(preBlk, newBlks),
							alWrap((nextId + 1)),
						)
					}
				}
			}
		}
	}
}

// Rebuilds the block vector with PRE terminator rewrites, updated joins, and appended edge-split blocks.
func xaAirOptHPreApply(blocks any, b any, nb any, grp any, modS any, newBlks any, acc any) any {
	if (b >= nb) {
		return xaAirListToVec(xaAppendFast(reverse(acc), newBlks))
	} else {
		mblk := alGet(modS, b)
		blk := func() any { if (mblk == nil) { return alVecRef(blocks, b) }; return mblk }()
		reps := alGet(grp, b)
		nblk := func() any {
			if (reps == nil) {
				return blk
			} else {
				term := xaAirBlkTerm(blk)
				return xaAirMkBlk(
					xaAirBlkId(blk),
					xaAirBlkName(blk),
					xaAirBlkParams(blk),
					xaAirBlkInsts(blk),
					xaAirMkTerm(
						xaAirTermOp(term),
						xaAirOptJtRewriteArgs(xaAirTermArgs(term), reps, nil),
						xaAirTermSrc(term),
						xaAirTermAttrs(term),
					),
					xaAirBlkAttrs(blk),
				)
			}
		}()
		return xaAirOptHPreApply(blocks, alWrap((b + 1)), nb, grp, modS, newBlks, alCons(nblk, acc))
	}
}

// Runs a fresh GVN pass after AIR-H jump threading and hoists partially redundant first-instruction
// immutable reads (`h.str.byte`/`h.str.len`/`h.vec.len`/`h.car`/`h.cdr`) off hot paths via single-edge splits.
func xaAirOptHPreAfterJt(blocks any, blkidx any, valtbl any, hasHnd any) any {
	g := xaAirOptGvnOptAux(blocks, blkidx, nil, true, valtbl, hasHnd, true)
	gb := nth(0, g)
	aux := nth(4, g)
	if (aux == nil) {
		return alCons(gb, nth(1, g))
	} else {
		nb := alLen(gb)
		pr := xaAirOptHPreScan(
			gb,
			0,
			nb,
			blkidx,
			valtbl,
			nth(2, aux),
			nth(0, aux),
			map[any]any{},
			map[any]any{},
			map[any]any{},
			nil,
			nb,
		)
		if (nth(2, pr) == nil) {
			return alCons(gb, nth(1, g))
		} else {
			return alCons(xaAirOptHPreApply(gb, 0, nb, nth(0, pr), nth(1, pr), nth(2, pr), nil), true)
		}
	}
}

// GVN followed by one jump-threading pass over its dataflow facts; returns (blocks changed cfg-changed rpo-pair) like
// xa-air-opt-gvn-opt, with no RPO once edges were threaded. AIR-H reports the CFG change; AIR-L reports only GVN's
// own, so its callers skip re-running jump-thread cleanup (which finds nothing new there) yet still re-walk for pruning.
func xaAirOptGvnJt(blocks any, blkidx any, rrOpt any, hi any, valtbl any, hasHnd any, scanBodyP any) any {
	g := xaAirOptGvnOptAux(blocks, blkidx, rrOpt, hi, valtbl, hasHnd, scanBodyP)
	gb := nth(0, g)
	aux := nth(4, g)
	jb := func() any { if (aux == nil) { return nil }; return xaAirOptJt(gb, blkidx, aux, hi, valtbl) }()
	if (jb == nil) {
		return []any{gb, nth(1, g), nth(2, g), nth(3, g)}
	} else if alTruthy(hi) {
		return []any{jb, true, true, nil}
	} else {
		return []any{jb, true, nth(2, g), nil}
	}
}

// Runs availability-driven GVN and branch folding; returns (blocks changed cfg-changed rpo-pair).
func xaAirOptGvn(blocks any, blkidx any, rrOpt any, hi any, valtbl any) any {
	nb := alLen(blocks)
	return xaAirOptGvnOpt(
		blocks,
		blkidx,
		rrOpt,
		hi,
		valtbl,
		func() any { if (nb <= 1) { return nil }; return xaAirOptHasHandlerP(blocks, 0, nb) }(),
		true,
	)
}

// Records every incoming blk-ref edge count, and edge arguments only for blocks that declare block parameters.
func xaAirOptLScAddEdgesOps(args any, blocks any, blkidx any, inEdgesM any, inCntM any) any {
	if (args == nil) {
		return alCons(inEdgesM, inCntM)
	} else {
		a := alHead(args)
		tag := func() any { if pairp(a) { return alHead(a) }; return nil }()
		bref := func() any {
			if alEq(tag, alSym("blk-ref")) {
				return a
			} else if (alEq(tag, alSym("sw-arm")) && pairp(nth(2, a)) && alEq(alHead(nth(2, a)), alSym("blk-ref"))) {
				return nth(2, a)
			} else {
				return nil
			}
		}()
		tid := func() any { if (bref == nil) { return nil }; return alGet(blkidx, nth(1, bref)) }()
		if (tid == nil) {
			return xaAirOptLScAddEdgesOps(alTail(args), blocks, blkidx, inEdgesM, inCntM)
		} else {
			prevC := alGet(inCntM, tid)
			nc := func() any { if (prevC == nil) { return 1 }; return alWrap((prevC + 1)) }()
			ne := func() any { if pairp(xaAirBlkParams(alVecRef(blocks, tid))) { return alPut(inEdgesM, tid, alCons(nth(2, bref), alGet(inEdgesM, tid))) }; return inEdgesM }()
			return xaAirOptLScAddEdgesOps(alTail(args), blocks, blkidx, ne, alPut(inCntM, tid, nc))
		}
	}
}

// Marks abnormal targets from h.catch.enter or h.case instructions and flags blocks containing h.catch.enter.
func xaAirOptLScScanBodyInsts(insts any, i any, n any, b any, blkidx any, abnormalM any, hasCeM any) any {
	if (i >= n) {
		return alCons(abnormalM, hasCeM)
	} else {
		ins := alVecRef(insts, i)
		op := xaAirInstOp(ins)
		if (alEqual(op, "h.catch.enter") || alEq(op, alSym("h.catch.enter"))) {
			return xaAirOptLScScanBodyInsts(
				insts,
				alWrap((i + 1)),
				n,
				b,
				blkidx,
				xaAirOptGvnAbnormalArgs(xaAirInstArgs(ins), blkidx, abnormalM),
				alPut(hasCeM, b, true),
			)
		} else if (alEqual(op, "h.case") || alEq(op, alSym("h.case"))) {
			return xaAirOptLScScanBodyInsts(
				insts,
				alWrap((i + 1)),
				n,
				b,
				blkidx,
				xaAirOptGvnAbnormalArgs(xaAirInstArgs(ins), blkidx, abnormalM),
				hasCeM,
			)
		} else {
			return xaAirOptLScScanBodyInsts(insts, alWrap((i + 1)), n, b, blkidx, abnormalM, hasCeM)
		}
	}
}

// Scans reachable blocks in RPO to collect exact incoming edge lists/counts and abnormal/catch metadata.
func xaAirOptLScScanRpo(rpo any, blocks any, blkidx any, scanBodyP any, inEdgesM any, inCntM any, abnormalM any, hasCeM any) any {
	if (rpo == nil) {
		return []any{inEdgesM, inCntM, abnormalM, hasCeM}
	} else {
		b := alHead(rpo)
		blk := alVecRef(blocks, b)
		term := xaAirBlkTerm(blk)
		er := func() any { if (term == nil) { return alCons(inEdgesM, inCntM) }; return xaAirOptLScAddEdgesOps(xaAirTermArgs(term), blocks, blkidx, inEdgesM, inCntM) }()
		br := func() any {
			if alTruthy(scanBodyP) {
				insts := xaAirBlkInsts(blk)
				return xaAirOptLScScanBodyInsts(insts, 0, alLen(insts), b, blkidx, abnormalM, hasCeM)
			} else {
				return alCons(abnormalM, hasCeM)
			}
		}()
		return xaAirOptLScScanRpo(
			alTail(rpo),
			blocks,
			blkidx,
			scanBodyP,
			alHead(er),
			alTail(er),
			alHead(br),
			alTail(br),
		)
	}
}

// Checks whether a single fact on a block parameter is safely preserved when substituted with `rep-facts` at AIR-L:
// `"fix"` is always safe to drop; `("kind" K)` and `("tag" T)` require the exact fact on `rep-facts` (needed by atomic
// and offset-checked ops); all other facts (ownership, immutability, range, len-of, noescape, unknown) stay protected.
func xaAirOptLScFactCompatP(f any, repFacts any) any {
	if alEqual(f, "fix") {
		return true
	} else if (pairp(f) && (alEqual(alHead(f), "kind") || alEqual(alHead(f), "tag"))) {
		return xaAirOptListHasEqP(repFacts, f)
	} else {
		return nil
	}
}

// Checks whether every fact in `facts` is preserved by `rep-facts` during AIR-L block-parameter elimination.
func xaAirOptLScFactsCompatP(facts any, repFacts any) any {
	if (facts == nil) {
		return true
	} else if (!(alTruthy(xaAirOptLScFactCompatP(alHead(facts), repFacts)))) {
		return nil
	} else {
		return xaAirOptLScFactsCompatP(alTail(facts), repFacts)
	}
}

// Checks whether a single fact is an AIR-L candidate (safe to inspect against `rep-facts`).
func xaAirOptLScDroppableFactP(f any) any {
	return (alEqual(f, "fix") || (pairp(f) && (alEqual(alHead(f), "kind") || alEqual(alHead(f), "tag"))))
}

// Checks whether a fact list carries any ownership, immutability, range, len-of, noescape, or unknown fact
// that is not guaranteed to be preserved when replacing a block parameter at AIR-L.
func xaAirOptLScProtectedFactP(facts any) any {
	if (facts == nil) {
		return nil
	} else if (!alTruthy(xaAirOptLScDroppableFactP(alHead(facts)))) {
		return true
	} else {
		return xaAirOptLScProtectedFactP(alTail(facts))
	}
}

// Builds a membership set of a block's formal parameter names to prevent simultaneous-param substitution cycles.
func xaAirOptLScBparamSet(bparams any, acc any) any {
	if (bparams == nil) {
		return acc
	} else {
		return xaAirOptLScBparamSet(alTail(bparams), alPut(acc, xaAirVParamName(alHead(bparams)), true))
	}
}

// Checks whether every incoming edge slot j passes either self (pname) or a single agreeing 'var name; returns rep or nil.
func xaAirOptLScCheckParam(edges any, j any, pname any, rep any) any {
	if (edges == nil) {
		return rep
	} else {
		arg := nth(j, alHead(edges))
		if (!(alEq(xaAirVOpTag(arg), alSym("var")))) {
			return nil
		} else {
			aname := xaAirVOpArg1(arg)
			if alEqual(aname, pname) {
				return xaAirOptLScCheckParam(alTail(edges), j, pname, rep)
			} else if (rep == nil) {
				return xaAirOptLScCheckParam(alTail(edges), j, pname, aname)
			} else if alEqual(rep, aname) {
				return xaAirOptLScCheckParam(alTail(edges), j, pname, rep)
			} else {
				return nil
			}
		}
	}
}

// Inspects one block's parameters for trivial single-pred or loop-invariant SSA definitions; returns (kept mask subst any-drop).
// Path-compresses rep through subst so long trivial chains always resolve in 1 hop, and rejects immutable/const/unique/young reps.
func xaAirOptLScParamsLoop(bparams any, j any, edges any, bpSet any, bRpo any, rpoNum any, valtbl any, origBlocks any, keptAcc any, maskAcc any, subst any, anyDrop any) any {
	if (bparams == nil) {
		return []any{reverse(keptAcc), reverse(maskAcc), subst, anyDrop}
	} else {
		p := alHead(bparams)
		pname := xaAirVParamName(p)
		pty := xaAirVParamType(p)
		pfacts := xaAirVParamFacts(p)
		vfacts := xaAirVValFacts(pname, valtbl)
		rep := func() any { if (alTruthy(xaAirOptLScProtectedFactP(pfacts)) || alTruthy(xaAirOptLScProtectedFactP(vfacts))) { return nil }; return xaAirOptLScCheckParam(edges, j, pname, nil) }()
		rootOp := func() any { if ((!(rep == nil)) && (!(alHas(bpSet, rep)))) { return xaAirOptSubstResolve([]any{alSym("var"), rep}, subst, 0) }; return nil }()
		rootNm := func() any { if (pairp(rootOp) && alEq(alHead(rootOp), alSym("var"))) { return alHead(alTail(rootOp)) }; return nil }()
		ve := func() any { if ((!(rootNm == nil)) && (!(alHas(bpSet, rootNm)))) { return alGet(valtbl, rootNm) }; return nil }()
		defRpo := func() any { if (ve == nil) { return nil }; return xaAirOptRnGet(rpoNum, nth(3, ve)) }()
		ok := alAnd(
			(!(ve == nil)),
			func() any {
				return alAnd(
					(!(defRpo == nil)),
					func() any {
						return alAnd(
							(defRpo < bRpo),
							func() any {
								return alAnd(
									xaAirTypeEqP(pty, nth(1, ve)),
									func() any {
										return alAnd(
											xaAirOptLScFactsCompatP(pfacts, nth(2, ve)),
											func() any {
												return alAnd(
													xaAirOptLScFactsCompatP(vfacts, nth(2, ve)),
													func() any {
														return ((!(alTruthy(xaAirOptTagsHasP(nth(2, ve), "unique")))) &&
															(!(alTruthy(xaAirOptTagsHasP(nth(2, ve), "young")))) &&
															(!(alTruthy(xaAirVValImmutableP(rootNm, valtbl, origBlocks)))))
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
			return xaAirOptLScParamsLoop(
				alTail(bparams),
				alWrap((j + 1)),
				edges,
				bpSet,
				bRpo,
				rpoNum,
				valtbl,
				origBlocks,
				keptAcc,
				alCons(nil, maskAcc),
				alPut(subst, pname, rootOp),
				true,
			)
		} else {
			return xaAirOptLScParamsLoop(
				alTail(bparams),
				alWrap((j + 1)),
				edges,
				bpSet,
				bRpo,
				rpoNum,
				valtbl,
				origBlocks,
				alCons(p, keptAcc),
				alCons(true, maskAcc),
				subst,
				anyDrop,
			)
		}
	}
}

// Collects all trivial and loop-invariant block parameters across reachable non-entry, non-handler blocks.
func xaAirOptLScFindElim(rpo any, blocks any, origBlocks any, inEdgesM any, abnormalM any, rpoNum any, valtbl any, dropM any, newBpM any, subst any) any {
	if (rpo == nil) {
		return []any{dropM, newBpM, subst}
	} else {
		b := alHead(rpo)
		blk := alVecRef(blocks, b)
		bparams := xaAirBlkParams(blk)
		if ((b == 0) ||
			(bparams == nil) ||
			alHas(abnormalM, b) ||
			alTruthy(xaAirOptTagsHasP(xaAirBlkAttrs(blk), "handler"))) {
			return xaAirOptLScFindElim(
				alTail(rpo),
				blocks,
				origBlocks,
				inEdgesM,
				abnormalM,
				rpoNum,
				valtbl,
				dropM,
				newBpM,
				subst,
			)
		} else {
			edges := alGet(inEdgesM, b)
			if (edges == nil) {
				return xaAirOptLScFindElim(
					alTail(rpo),
					blocks,
					origBlocks,
					inEdgesM,
					abnormalM,
					rpoNum,
					valtbl,
					dropM,
					newBpM,
					subst,
				)
			} else {
				bpSet := xaAirOptLScBparamSet(bparams, map[any]any{})
				pr := xaAirOptLScParamsLoop(
					bparams,
					0,
					edges,
					bpSet,
					xaAirOptRnGet(rpoNum, b),
					rpoNum,
					valtbl,
					origBlocks,
					nil,
					nil,
					subst,
					nil,
				)
				if (nth(3, pr) == nil) {
					return xaAirOptLScFindElim(
						alTail(rpo),
						blocks,
						origBlocks,
						inEdgesM,
						abnormalM,
						rpoNum,
						valtbl,
						dropM,
						newBpM,
						subst,
					)
				} else {
					return xaAirOptLScFindElim(
						alTail(rpo),
						blocks,
						origBlocks,
						inEdgesM,
						abnormalM,
						rpoNum,
						valtbl,
						alPut(dropM, xaAirBlkName(blk), nth(1, pr)),
						alPut(newBpM, b, nth(0, pr)),
						nth(2, pr),
					)
				}
			}
		}
	}
}

// Filters a block-reference argument list according to a boolean keep-mask.
func xaAirOptLScFilterMask(args any, mask any, acc any) any {
	if ((args == nil) || (mask == nil)) {
		return reverse(acc)
	} else {
		return xaAirOptLScFilterMask(
			alTail(args),
			alTail(mask),
			func() any { if alTruthy(alHead(mask)) { return alCons(alHead(args), acc) }; return acc }(),
		)
	}
}

// Strips eliminated parameter slots from a single 'blk-ref operand without self-recursion.
func xaAirOptLScStripBlkref(opnd any, dropM any) any {
	if (pairp(opnd) && alEq(alHead(opnd), alSym("blk-ref"))) {
		mask := alGet(dropM, nth(1, opnd))
		if (mask == nil) {
			return opnd
		} else {
			return []any{alSym("blk-ref"), nth(1, opnd), xaAirOptLScFilterMask(nth(2, opnd), mask, nil)}
		}
	} else {
		return opnd
	}
}

// Strips eliminated parameter slots from a single 'blk-ref or 'sw-arm operand.
func xaAirOptLScStripOp(opnd any, dropM any) any {
	if (!pairp(opnd)) {
		return opnd
	} else {
		tag := alHead(opnd)
		if alEq(tag, alSym("blk-ref")) {
			return xaAirOptLScStripBlkref(opnd, dropM)
		} else if alEq(tag, alSym("sw-arm")) {
			bref := nth(2, opnd)
			nbref := xaAirOptLScStripBlkref(bref, dropM)
			if alEq(nbref, bref) {
				return opnd
			} else {
				return []any{alSym("sw-arm"), nth(1, opnd), nbref}
			}
		} else {
			return opnd
		}
	}
}

// Strips eliminated parameter slots across a terminator's operand list, preserving identity when unchanged.
func xaAirOptLScStripOps(ops any, dropM any, acc any, chg any) any {
	if (ops == nil) {
		if alTruthy(chg) {
			return reverse(acc)
		} else {
			return nil
		}
	} else {
		o0 := alHead(ops)
		o1 := xaAirOptLScStripOp(o0, dropM)
		return xaAirOptLScStripOps(
			alTail(ops),
			dropM,
			alCons(o1, acc),
			alOr(chg, func() any { return (!(alEq(o0, o1))) }),
		)
	}
}

// Rewrites a terminator's blk-ref argument lists to match stripped target block parameters.
func xaAirOptLScStripTerm(term any, dropM any) any {
	if ((term == nil) || (alLen(dropM) == 0)) {
		return term
	} else {
		args := xaAirTermArgs(term)
		nargs := xaAirOptLScStripOps(args, dropM, nil, nil)
		if (nargs == nil) {
			return term
		} else {
			return xaAirMkTerm(xaAirTermOp(term), nargs, xaAirTermSrc(term), xaAirTermAttrs(term))
		}
	}
}

// Applies eliminated block params, stripped edge args, and transitive substitutions across reachable blocks.
func xaAirOptLScApplyRpo(rpo any, blocks any, dropM any, newBpM any, subst any, blksM any) any {
	if (rpo == nil) {
		return blksM
	} else {
		b := alHead(rpo)
		blk := alVecRef(blocks, b)
		hasNbp := alHas(newBpM, b)
		bp1 := func() any { if alTruthy(hasNbp) { return alGet(newBpM, b) }; return xaAirBlkParams(blk) }()
		insts0 := xaAirBlkInsts(blk)
		insts1 := xaAirOptSubstInstsIfChanged(insts0, 0, alLen(insts0), subst)
		term0 := xaAirBlkTerm(blk)
		term1 := xaAirOptLScStripTerm(term0, dropM)
		term2 := xaAirOptSubstTerm(term1, subst)
		nblksM := func() any { if (alTruthy(hasNbp) || (!(alEq(insts1, insts0))) || (!(alEq(term2, term0)))) { return alPut(blksM, b, xaAirMkBlk(b, xaAirBlkName(blk), bp1, insts1, term2, xaAirBlkAttrs(blk))) }; return blksM }()
		return xaAirOptLScApplyRpo(alTail(rpo), blocks, dropM, newBpM, subst, nblksM)
	}
}

// Looks up a block's latest version from an edit overlay map or falls back to the original block vector.
func xaAirOptLScBlkAt(b any, blocks any, blksM any) any {
	eb := alGet(blksM, b)
	if (eb == nil) {
		return alVecRef(blocks, b)
	} else {
		return eb
	}
}

// Checks whether target block tblk has compatible attributes for merging into a predecessor with cold flag cur-cold.
func xaAirOptLScMergeAttrsOkP(tattrs any, curCold any) any {
	return alOr(
		(tattrs == nil),
		func() any {
			return alAnd(
				curCold,
				func() any {
					return alAnd(
						pairp(tattrs),
						func() any {
							return alAnd((alTail(tattrs) == nil), func() any { return xaAirOptTagsHasP(tattrs, "cold") })
						},
					)
				},
			)
		},
	)
}

// Checks whether a block's first instruction is a pinned op (such as h.refine) that must stay in the leading prefix.
func xaAirOptLScStartsPinnedP(insts any) any {
	if (alLen(insts) <= 0) {
		return nil
	} else {
		op := xaAirInstOp(alVecRef(insts, 0))
		opstr := func() any { if stringp(op) { return op }; return alStr(op) }()
		info := xaAirOpInfo(opstr)
		return ((!(info == nil)) && (!((nth(5, info) & 4) == 0)))
	}
}

// Checks if a terminator is a parameterless unconditional jump and returns its target block ID, or nil.
func xaAirOptLScJumpTargetId(term any, blkidx any) any {
	if ((!(term == nil)) && alEqual(alStr(xaAirTermOp(term)), "jump")) {
		targs := xaAirTermArgs(term)
		if (pairp(targs) &&
			(alTail(targs) == nil) &&
			alEq(xaAirVOpTag(alHead(targs)), alSym("blk-ref")) &&
			(xaAirVOpArg2(alHead(targs)) == nil)) {
			return alGet(blkidx, xaAirVOpArg1(alHead(targs)))
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Follows a chain of single-predecessor parameterless unconditional jumps from head block b, absorbing each target.
func xaAirOptLScMergeChain(b any, curTerm any, curCold any, curHasCe any, revAcc any, blocks any, blksM any, blkidx any, inCntM any, abnormalM any, hasCeM any, absorbed any, mergedAny any) any {
	tid := func() any { if alTruthy(curHasCe) { return nil }; return xaAirOptLScJumpTargetId(curTerm, blkidx) }()
	if ((tid == nil) ||
		(tid == 0) ||
		(tid == b) ||
		alHas(absorbed, tid) ||
		alHas(abnormalM, tid) ||
		(!(alEqual(alGet(inCntM, tid), 1)))) {
		return []any{revAcc, curTerm, absorbed, mergedAny}
	} else {
		tblk := xaAirOptLScBlkAt(tid, blocks, blksM)
		tparams := xaAirBlkParams(tblk)
		tattrs := xaAirBlkAttrs(tblk)
		ti := xaAirBlkInsts(tblk)
		predNonempty := func() any { if alTruthy(mergedAny) { return pairp(revAcc) }; return (alLen(xaAirBlkInsts(xaAirOptLScBlkAt(b, blocks, blksM))) > 0) }()
		if ((!(tparams == nil)) ||
			(!(alTruthy(xaAirOptLScMergeAttrsOkP(tattrs, curCold)))) ||
			(alTruthy(predNonempty) && alTruthy(xaAirOptLScStartsPinnedP(ti)))) {
			return []any{revAcc, curTerm, absorbed, mergedAny}
		} else {
			baseRev := func() any {
				if alTruthy(mergedAny) {
					return revAcc
				} else {
					bi := xaAirBlkInsts(xaAirOptLScBlkAt(b, blocks, blksM))
					return xaAirOptVecToRevList(bi, 0, alLen(bi), nil)
				}
			}()
			nrev := xaAirOptVecToRevList(ti, 0, alLen(ti), baseRev)
			return xaAirOptLScMergeChain(
				b,
				xaAirBlkTerm(tblk),
				curCold,
				alHas(hasCeM, tid),
				nrev,
				blocks,
				blksM,
				blkidx,
				inCntM,
				abnormalM,
				hasCeM,
				alPut(absorbed, tid, true),
				true,
			)
		}
	}
}

// Merges single-predecessor unconditional-jump blocks in forward RPO order (always starting at chain heads).
func xaAirOptLScMergeRpo(rpo any, blocks any, blksM any, blkidx any, inCntM any, abnormalM any, hasCeM any, mergedM any, absorbed any) any {
	if (rpo == nil) {
		return alCons(mergedM, absorbed)
	} else {
		b := alHead(rpo)
		if alHas(absorbed, b) {
			return xaAirOptLScMergeRpo(
				alTail(rpo),
				blocks,
				blksM,
				blkidx,
				inCntM,
				abnormalM,
				hasCeM,
				mergedM,
				absorbed,
			)
		} else {
			blk := xaAirOptLScBlkAt(b, blocks, blksM)
			coldP := xaAirOptTagsHasP(xaAirBlkAttrs(blk), "cold")
			mc := xaAirOptLScMergeChain(
				b,
				xaAirBlkTerm(blk),
				coldP,
				alHas(hasCeM, b),
				nil,
				blocks,
				blksM,
				blkidx,
				inCntM,
				abnormalM,
				hasCeM,
				absorbed,
				nil,
			)
			if (nth(3, mc) == nil) {
				return xaAirOptLScMergeRpo(
					alTail(rpo),
					blocks,
					blksM,
					blkidx,
					inCntM,
					abnormalM,
					hasCeM,
					mergedM,
					absorbed,
				)
			} else {
				nblk := xaAirMkBlk(
					b,
					xaAirBlkName(blk),
					xaAirBlkParams(blk),
					xaAirListToVec(reverse(nth(0, mc))),
					nth(1, mc),
					xaAirBlkAttrs(blk),
				)
				return xaAirOptLScMergeRpo(
					alTail(rpo),
					blocks,
					blksM,
					blkidx,
					inCntM,
					abnormalM,
					hasCeM,
					alPut(mergedM, b, nblk),
					nth(2, mc),
				)
			}
		}
	}
}

// Compacts surviving reachable, non-absorbed blocks contiguously from 0 while recording old-to-new IDs and blkidx.
func xaAirOptLScCompactLoop(blocks any, b any, nb any, rpoNum any, blksM any, mergedM any, absorbed any, nextId any, acc any, blkidx any, idMap any) any {
	if (b >= nb) {
		return []any{xaAirListToVec(reverse(acc)), blkidx, idMap}
	} else if (((b == 0) || alTruthy(xaAirOptRnHas(rpoNum, b))) && (!(alHas(absorbed, b)))) {
		mb := alGet(mergedM, b)
		blk0 := func() any { if (!(mb == nil)) { return mb }; return xaAirOptLScBlkAt(b, blocks, blksM) }()
		bname := xaAirBlkName(blk0)
		nblk := func() any {
			if (xaAirBlkId(blk0) == nextId) {
				return blk0
			} else {
				return xaAirMkBlk(
					nextId,
					bname,
					xaAirBlkParams(blk0),
					xaAirBlkInsts(blk0),
					xaAirBlkTerm(blk0),
					xaAirBlkAttrs(blk0),
				)
			}
		}()
		return xaAirOptLScCompactLoop(
			blocks,
			alWrap((b + 1)),
			nb,
			rpoNum,
			blksM,
			mergedM,
			absorbed,
			alWrap((nextId + 1)),
			alCons(nblk, acc),
			alPut(blkidx, bname, nextId),
			func() any { if (idMap == nil) { return nil }; return alPut(idMap, b, nextId) }(),
		)
	} else {
		return xaAirOptLScCompactLoop(
			blocks,
			alWrap((b + 1)),
			nb,
			rpoNum,
			blksM,
			mergedM,
			absorbed,
			nextId,
			acc,
			blkidx,
			idMap,
		)
	}
}

// Recognizes a plain scalar instruction whose only destination is the requested SSA name.
// local
func xaAirOptLGuardDefP(ins any, name any, op any, ty any) any {
	ds := xaAirInstDsts(ins)
	return (pairp(ds) &&
		(alTail(ds) == nil) &&
		alEqual(xaAirVDstName(alHead(ds)), name) &&
		alEqual(xaAirVDstType(alHead(ds)), ty) &&
		alEqual(xaAirInstOp(ins), op) &&
		(xaAirInstFacts(ins) == nil) &&
		(xaAirInstAttrs(ins) == nil))
}

// Visits a nil-first list loop as pair-first instead. Only the two pure tag-test instructions move;
// an exact nil test still distinguishes the normal loop exit from the original improper-list error.
// local
func xaAirOptLPairFirst(blocks any, blkidx any, inCnt any, valtbl any) any {
	p := alAt(blocks, 0)
	pi := xaAirBlkInsts(p)
	pn := alLen(pi)
	pt := xaAirBlkTerm(p)
	if ((pn >= 2) &&
		alEqual(xaAirTermOp(pt), "br") &&
		(xaAirTermAttrs(pt) == nil) &&
		alTruthy(xaAirOptTagsHasP(xaAirBlkAttrs(p), "loop-header"))) {
		pa := xaAirTermArgs(pt)
		nilTest := alAt(pi, alWrap((pn - 1)))
		n := func() any {
			if (alEq(xaAirVOpTag(alHead(pa)), alSym("var")) &&
				alTruthy(xaAirOptLGuardDefP(nilTest, xaAirVOpArg1(alHead(pa)), "l.eq", "b1"))) {
				return xaAirOptLKgfVarImm(xaAirInstArgs(nilTest))
			} else {
				return nil
			}
		}()
		second := nth(2, pa)
		sid := func() any { if (pairp(n) && alEqual(alTail(n), 7) && (xaAirVOpArg2(second) == nil)) { return alGet(blkidx, xaAirVOpArg1(second)) }; return nil }()
		if ((!(sid == nil)) && (sid > 0) && alEqual(alGet(inCnt, sid), 1)) {
			s := alAt(blocks, sid)
			si := xaAirBlkInsts(s)
			st := xaAirBlkTerm(s)
			if (((alLen(si) == 2) || (alLen(si) == 3)) &&
				(xaAirBlkParams(s) == nil) &&
				(xaAirBlkAttrs(s) == nil) &&
				alEqual(xaAirTermOp(st), "br") &&
				(xaAirTermAttrs(st) == nil)) {
				return xaAirOptLPairFirstRewrite(p, pi, pn, pa, n, s, si, st, blocks, blkidx, valtbl, nilTest)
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

// Hoist `word & 7 == 1` past `word == 7`, moving the original nil comparison
// only when its old terminator is the sole user.
// local
func xaAirOptLPairFirstRewrite(p any, pi any, pn any, pa any, n any, s any, si any, st any, blocks any, blkidx any, valtbl any, nilTest any) any {
	sn := alLen(si)
	ma := alAt(si, alWrap((sn - 2)))
	te := alAt(si, alWrap((sn - 1)))
	sa := xaAirTermArgs(st)
	m := xaAirOptLKgfVarImm(xaAirInstArgs(ma))
	c := xaAirOptLKgfVarImm(xaAirInstArgs(te))
	err := nth(2, sa)
	errId := alGet(blkidx, xaAirVOpArg1(err))
	if (pairp(m) &&
		alEqual(alTail(m), 7) &&
		pairp(c) &&
		alEqual(alTail(c), 1) &&
		alTruthy(func() any {
			if (sn == 2) {
				return alEqual(alHead(m), alHead(n))
			} else {
				v := alAt(si, 0)
				pv := alAt(pi, alWrap((pn - 2)))
				return alAnd(
					xaAirOptLGuardDefP(v, alHead(m), "l.val.bits", "i64"),
					func() any {
						return alAnd(
							xaAirOptLGuardDefP(pv, alHead(n), "l.val.bits", "i64"),
							func() any {
								return alEqual(xaAirInstArgs(v), xaAirInstArgs(pv))
							},
						)
					},
				)
			}
		}()) &&
		alEqual(xaAirVValType(alHead(n), valtbl), "i64") &&
		alTruthy(xaAirOptLGuardDefP(ma, alHead(c), "l.and", "i64")) &&
		alEq(xaAirVOpTag(alHead(sa)), alSym("var")) &&
		alTruthy(xaAirOptLGuardDefP(te, xaAirVOpArg1(alHead(sa)), "l.eq", "b1")) &&
		(!(errId == nil)) &&
		(errId > 0) &&
		alTruthy(func() any {
			b := alAt(blocks, errId)
			return ((alLen(xaAirBlkInsts(b)) == 0) &&
				alEqual(xaAirTermOp(xaAirBlkTerm(b)), "trap") &&
				alEqual(xaAirTermArgs(xaAirBlkTerm(b)), []any{[]any{alSym("imm-sym"), "pair"}}))
		}()) &&
		alTruthy(func() any {
			name := xaAirVOpArg1(alHead(pa))
			return alEqual(alGet(xaAirOptLFdCountWant(blocks, 0, alLen(blocks), alPut(map[any]any{}, name, true), map[any]any{}), name), 1)
		}())) {
		src := xaAirTermSrc(st)
		si1 := []any{nilTest}
		pi1 := xaAirListToVec(reverse(xaAirOptVecToRevList(si, 0, sn, xaAirOptVecToRevList(pi, 0, alWrap((pn - 1)), nil))))
		pt1 := xaAirMkTerm("br", []any{alHead(sa), nth(1, sa), nth(2, pa)}, src, nil)
		st1 := xaAirMkTerm("br", []any{alHead(pa), nth(1, pa), err}, src, nil)
		p1 := xaAirMkBlk(0, xaAirBlkName(p), xaAirBlkParams(p), pi1, pt1, xaAirBlkAttrs(p))
		s1 := xaAirMkBlk(xaAirBlkId(s), xaAirBlkName(s), nil, si1, st1, []any{"cold"})
		return alPut(alPut(map[any]any{}, 0, p1), xaAirBlkId(s), s1)
	} else {
		return nil
	}
}

// Runs AIR-L trivial/loop-invariant block-parameter elimination, single-predecessor jump block merging,
// and unreachable-block compaction; returns (blocks blkidx changed rpo-pair).
func xaAirOptLSimpCfgCore(blocks any, origBlocks any, blkidx any, valtbl any, rrOpt any, hasHnd any, hasHcase any) any {
	nb := alLen(blocks)
	if (nb <= 1) {
		return []any{
			blocks,
			blkidx,
			nil,
			func() any { if (nb == 1) { return alCons([]any{0}, alPut(map[any]any{}, 0, 0)) }; return nil }(),
		}
	} else {
		rr := func() any { if (rrOpt == nil) { return xaAirOptBlksRpoOpt(blocks, blkidx, hasHnd) }; return rrOpt }()
		rpo := alHead(rr)
		rpoNum := alTail(rr)
		sc := xaAirOptLScScanRpo(
			rpo,
			blocks,
			blkidx,
			alOr(hasHnd, func() any { return hasHcase }),
			map[any]any{},
			map[any]any{},
			map[any]any{},
			map[any]any{},
		)
		inEdgesM := nth(0, sc)
		inCntM := nth(1, sc)
		abnormalM := nth(2, sc)
		hasCeM := nth(3, sc)
		rw := func() any { if (alTruthy(hasHnd) || alTruthy(hasHcase)) { return nil }; return xaAirOptLPairFirst(blocks, blkidx, inCntM, valtbl) }()
		bs := func() any { if (rw == nil) { return blocks }; return xaAirOptHMergeBlks(blocks, 0, nb, rw, nil) }()
		rr1 := func() any { if (rw == nil) { return rr }; return xaAirOptBlksRpoOpt(bs, blkidx, nil) }()
		rpo1 := alHead(rr1)
		rn1 := alTail(rr1)
		el := xaAirOptLScFindElim(
			rpo1,
			bs,
			origBlocks,
			inEdgesM,
			abnormalM,
			rn1,
			valtbl,
			map[any]any{},
			map[any]any{},
			map[any]any{},
		)
		dropM := nth(0, el)
		newBpM := nth(1, el)
		subst := nth(2, el)
		blksM := func() any { if (alLen(dropM) == 0) { return map[any]any{} }; return xaAirOptLScApplyRpo(rpo1, bs, dropM, newBpM, subst, map[any]any{}) }()
		mr := xaAirOptLScMergeRpo(
			rpo1,
			bs,
			blksM,
			blkidx,
			inCntM,
			abnormalM,
			hasCeM,
			map[any]any{},
			map[any]any{},
		)
		mergedM := alHead(mr)
		absorbed := alTail(mr)
		hasUnreach := (xaAirOptRnCount(rn1) < nb)
		if ((alLen(dropM) == 0) && (alLen(mergedM) == 0) && (!alTruthy(hasUnreach))) {
			return []any{bs, blkidx, (!(rw == nil)), rr1}
		} else {
			cp := xaAirOptLScCompactLoop(
				bs,
				0,
				nb,
				rn1,
				blksM,
				mergedM,
				absorbed,
				0,
				nil,
				map[any]any{},
				xaAirOptIdmInit(nb),
			)
			nblks := nth(0, cp)
			nblkidx := nth(1, cp)
			idMap := xaAirOptIdmTable(nb, rn1, absorbed, nth(2, cp))
			nrpo := xaAirOptRemapRpo(rpo1, idMap, nil)
			nrpoNum := xaAirOptRpoRank(nrpo, alLen(nblks))
			return []any{nblks, nblkidx, true, alCons(nrpo, nrpoNum)}
		}
	}
}

// Extracts `(cond-var h-id c-id)` from a 0-arg `br` terminator between two distinct non-self blocks, else nil.
func xaAirOptLFdBr(blk any, b any, blkidx any) any {
	term := xaAirBlkTerm(blk)
	if ((term == nil) ||
		(!(alEqual(func() any {
			o := xaAirTermOp(term)
			if stringp(o) {
				return o
			} else {
				return alStr(o)
			}
		}(), "br")))) {
		return nil
	} else {
		targs := xaAirTermArgs(term)
		c := nth(0, targs)
		tr := nth(1, targs)
		fr := nth(2, targs)
		if (alEq(xaAirVOpTag(c), alSym("var")) &&
			alEq(xaAirVOpTag(tr), alSym("blk-ref")) &&
			(xaAirVOpArg2(tr) == nil) &&
			alEq(xaAirVOpTag(fr), alSym("blk-ref")) &&
			(xaAirVOpArg2(fr) == nil)) {
			hi := alGet(blkidx, xaAirVOpArg1(tr))
			ci := alGet(blkidx, xaAirVOpArg1(fr))
			if ((!(hi == nil)) &&
				(!(ci == nil)) &&
				(!(hi == ci)) &&
				(!(hi == b)) &&
				(!(ci == b)) &&
				(hi > 0) &&
				(ci > 0)) {
				return []any{xaAirVOpArg1(c), hi, ci}
			} else {
				return nil
			}
		} else {
			return nil
		}
	}
}

// Extracts `(tgt-id . edge-args)` from an unconditional `jump` terminator, else nil.
func xaAirOptLFdJump(blk any, blkidx any) any {
	term := xaAirBlkTerm(blk)
	if ((term == nil) ||
		(!(alEqual(func() any {
			o := xaAirTermOp(term)
			if stringp(o) {
				return o
			} else {
				return alStr(o)
			}
		}(), "jump")))) {
		return nil
	} else {
		r := alHead(xaAirTermArgs(term))
		if alEq(xaAirVOpTag(r), alSym("blk-ref")) {
			tid := alGet(blkidx, xaAirVOpArg1(r))
			if ((!(tid == nil)) && (tid > 0)) {
				return alCons(tid, xaAirVOpArg2(r))
			} else {
				return nil
			}
		} else {
			return nil
		}
	}
}

// Fast zero-map probe checking whether any block in `blocks` starts two consecutive diamond shapes
// `P->(h1,c1)->j1->(h2,c2)->j2` whose join `j1` has at most 3 instructions.
func xaAirOptLFdHasCandP(blocks any, b any, nb any, blkidx any) any {
	if (b >= nb) {
		return nil
	} else {
		br1 := xaAirOptLFdBr(alVecRef(blocks, b), b, blkidx)
		if (br1 == nil) {
			return xaAirOptLFdHasCandP(blocks, alWrap((b + 1)), nb, blkidx)
		} else {
			j1a := xaAirOptLFdJump(alVecRef(blocks, nth(1, br1)), blkidx)
			j1b := func() any { if (j1a == nil) { return nil }; return xaAirOptLFdJump(alVecRef(blocks, nth(2, br1)), blkidx) }()
			if ((!(j1b == nil)) && (alHead(j1a) == alHead(j1b))) {
				bj1 := alVecRef(blocks, alHead(j1a))
				br2 := func() any { if (alLen(xaAirBlkInsts(bj1)) <= 3) { return xaAirOptLFdBr(bj1, alHead(j1a), blkidx) }; return nil }()
				if (br2 == nil) {
					return xaAirOptLFdHasCandP(blocks, alWrap((b + 1)), nb, blkidx)
				} else {
					j2a := xaAirOptLFdJump(alVecRef(blocks, nth(1, br2)), blkidx)
					j2b := func() any { if (j2a == nil) { return nil }; return xaAirOptLFdJump(alVecRef(blocks, nth(2, br2)), blkidx) }()
					if ((!(j2b == nil)) && (alHead(j2a) == alHead(j2b))) {
						return true
					} else {
						return xaAirOptLFdHasCandP(blocks, alWrap((b + 1)), nb, blkidx)
					}
				}
			} else {
				return xaAirOptLFdHasCandP(blocks, alWrap((b + 1)), nb, blkidx)
			}
		}
	}
}

// Tail-recursive counting worklist: `ops` is the operand list being scanned and `rest` the stack of operand lists
// suspended at a nested blk-ref or sw-arm, keeping the nested walk free of non-tail direct self-recursion.
func xaAirOptLFdUseOpsWl(ops any, rest any, want any, um any) any {
	if (ops == nil) {
		if (rest == nil) {
			return um
		} else {
			return xaAirOptLFdUseOpsWl(alHead(rest), alTail(rest), want, um)
		}
	} else {
		o := alHead(ops)
		tg := func() any { if pairp(o) { return alHead(o) }; return nil }()
		if alEq(tg, alSym("var")) {
			nm := nth(1, o)
			if ((!(want == nil)) && (!(alHas(want, nm)))) {
				return xaAirOptLFdUseOpsWl(alTail(ops), rest, want, um)
			} else {
				c := alGet(um, nm)
				return xaAirOptLFdUseOpsWl(
					alTail(ops),
					rest,
					want,
					alPut(um, nm, func() any { if (c == nil) { return 1 }; return alWrap((c + 1)) }()),
				)
			}
		} else if alEq(tg, alSym("blk-ref")) {
			return xaAirOptLFdUseOpsWl(nth(2, o), alCons(alTail(ops), rest), want, um)
		} else if (alEq(tg, alSym("sw-arm")) && pairp(nth(2, o)) && alEq(alHead(nth(2, o)), alSym("blk-ref"))) {
			return xaAirOptLFdUseOpsWl(nth(2, nth(2, o)), alCons(alTail(ops), rest), want, um)
		} else {
			return xaAirOptLFdUseOpsWl(alTail(ops), rest, want, um)
		}
	}
}

// Increments SSA var use counts in `um` for an operand list (only for vars in `want` when `want` is non-nil).
func xaAirOptLFdUseOps(ops any, want any, um any) any {
	return xaAirOptLFdUseOpsWl(ops, nil, want, um)
}

// Records canonical unattributed `l.eq`/`l.ne` definitions in `eq-m` across one block's instructions.
func xaAirOptLFdScanEq(insts any, i any, n any, eqM any) any {
	if (i >= n) {
		return eqM
	} else {
		ins := alVecRef(insts, i)
		op0 := xaAirInstOp(ins)
		op := func() any { if stringp(op0) { return op0 }; return alStr(op0) }()
		dsts := xaAirInstDsts(ins)
		args := xaAirInstArgs(ins)
		eq1 := func() any {
			if (pairp(dsts) &&
				(alTail(dsts) == nil) &&
				(xaAirInstAttrs(ins) == nil) &&
				(alEqual(op, "l.eq") || alEqual(op, "l.ne")) &&
				pairp(args) &&
				pairp(alTail(args))) {
				k := xaAirOptGvnTestKey(op, nth(0, args), nth(1, args))
				if (k == nil) {
					return eqM
				} else {
					return alPut(eqM, xaAirVDstName(alHead(dsts)), k)
				}
			} else {
				return eqM
			}
		}()
		return xaAirOptLFdScanEq(insts, alWrap((i + 1)), n, eq1)
	}
}

// Adds single-dst names of `insts` to `want` so global use counting ignores unrelated SSA variables.
func xaAirOptLFdAddWant(insts any, i any, n any, want any) any {
	if (i >= n) {
		return want
	} else {
		dsts := xaAirInstDsts(alVecRef(insts, i))
		return xaAirOptLFdAddWant(
			insts,
			alWrap((i + 1)),
			n,
			func() any { if (pairp(dsts) && (alTail(dsts) == nil)) { return alPut(want, xaAirVDstName(alHead(dsts)), true) }; return want }(),
		)
	}
}

// Counts incoming terminator edges into each block id.
func xaAirOptLFdIncntOps(ops any, blkidx any, ic any) any {
	if (ops == nil) {
		return ic
	} else {
		o := alHead(ops)
		tg := func() any { if pairp(o) { return alHead(o) }; return nil }()
		bref := func() any {
			if alEq(tg, alSym("blk-ref")) {
				return o
			} else if (alEq(tg, alSym("sw-arm")) && pairp(nth(2, o)) && alEq(alHead(nth(2, o)), alSym("blk-ref"))) {
				return nth(2, o)
			} else {
				return nil
			}
		}()
		tid := func() any { if (bref == nil) { return nil }; return alGet(blkidx, nth(1, bref)) }()
		return xaAirOptLFdIncntOps(
			alTail(ops),
			blkidx,
			func() any {
				if (tid == nil) {
					return ic
				} else {
					c := alGet(ic, tid)
					return alPut(ic, tid, func() any { if (c == nil) { return 1 }; return alWrap((c + 1)) }())
				}
			}(),
		)
	}
}

// Pass 1: builds `in-cnt-m` and `eq-def-m` across all blocks without counting unrelated SSA variable uses.
func xaAirOptLFdAnalyze1(blocks any, b any, nb any, blkidx any, ic any, eqM any) any {
	if (b >= nb) {
		return alCons(ic, eqM)
	} else {
		blk := alVecRef(blocks, b)
		insts := xaAirBlkInsts(blk)
		term := xaAirBlkTerm(blk)
		targs := func() any { if (term == nil) { return nil }; return xaAirTermArgs(term) }()
		return xaAirOptLFdAnalyze1(
			blocks,
			alWrap((b + 1)),
			nb,
			blkidx,
			xaAirOptLFdIncntOps(targs, blkidx, ic),
			xaAirOptLFdScanEq(insts, 0, alLen(insts), eqM),
		)
	}
}

// Collects dst names of candidate diamond joins `j1` whose branch condition matches their predecessor diamond's,
// returning `(want . any-candidate)` so a 0-instruction `j1` still reports a candidate and fusion stays local.
func xaAirOptLFdCollectWant(blocks any, b any, nb any, blkidx any, ic any, eqM any, want any, cand any) any {
	if (b >= nb) {
		return alCons(want, cand)
	} else {
		br1 := xaAirOptLFdBr(alVecRef(blocks, b), b, blkidx)
		if (br1 == nil) {
			return xaAirOptLFdCollectWant(blocks, alWrap((b + 1)), nb, blkidx, ic, eqM, want, cand)
		} else {
			h1 := nth(1, br1)
			c1b := nth(2, br1)
			j1a := func() any { if (alEqual(alGet(ic, h1), 1) && alEqual(alGet(ic, c1b), 1)) { return xaAirOptLFdJump(alVecRef(blocks, h1), blkidx) }; return nil }()
			j1b := func() any { if (j1a == nil) { return nil }; return xaAirOptLFdJump(alVecRef(blocks, c1b), blkidx) }()
			if ((!(j1b == nil)) && (alHead(j1a) == alHead(j1b)) && alEqual(alGet(ic, alHead(j1a)), 2)) {
				j1 := alHead(j1a)
				bj1 := alVecRef(blocks, j1)
				j1i := xaAirBlkInsts(bj1)
				br2 := func() any { if (alLen(j1i) <= 3) { return xaAirOptLFdBr(bj1, j1, blkidx) }; return nil }()
				if ((!(br2 == nil)) && alTruthy(xaAirOptLFdSameCondP(nth(0, br1), nth(0, br2), eqM))) {
					return xaAirOptLFdCollectWant(
						blocks,
						alWrap((b + 1)),
						nb,
						blkidx,
						ic,
						eqM,
						xaAirOptLFdAddWant(j1i, 0, alLen(j1i), want),
						true,
					)
				} else {
					return xaAirOptLFdCollectWant(blocks, alWrap((b + 1)), nb, blkidx, ic, eqM, want, cand)
				}
			} else {
				return xaAirOptLFdCollectWant(blocks, alWrap((b + 1)), nb, blkidx, ic, eqM, want, cand)
			}
		}
	}
}

// Counts uses inside one block's instruction range `i..n`, restricted to the tiny `want` set of
// candidate join-block SSA values so unrelated variables never enter the count map.
func xaAirOptLFdCountWantInsts(insts any, i any, n any, want any, um any) any {
	if (i >= n) {
		return um
	} else {
		return xaAirOptLFdCountWantInsts(
			insts,
			alWrap((i + 1)),
			n,
			want,
			xaAirOptLFdUseOps(xaAirInstArgs(alVecRef(insts, i)), want, um),
		)
	}
}

// Counts uses across all blocks restricted to `want`.
func xaAirOptLFdCountWant(blocks any, b any, nb any, want any, um any) any {
	if (b >= nb) {
		return um
	} else {
		blk := alVecRef(blocks, b)
		insts := xaAirBlkInsts(blk)
		u1 := xaAirOptLFdCountWantInsts(insts, 0, alLen(insts), want, um)
		term := xaAirBlkTerm(blk)
		return xaAirOptLFdCountWant(
			blocks,
			alWrap((b + 1)),
			nb,
			want,
			func() any { if (term == nil) { return u1 }; return xaAirOptLFdUseOps(xaAirTermArgs(term), want, u1) }(),
		)
	}
}

// Counts only candidate join definitions used by an arm; unrelated SSA values need no counts.
func xaAirOptLFdBlkUses(blk any, want any) any {
	insts := xaAirBlkInsts(blk)
	u1 := xaAirOptLFdCountWantInsts(insts, 0, alLen(insts), want, map[any]any{})
	term := xaAirBlkTerm(blk)
	if (term == nil) {
		return u1
	} else {
		return xaAirOptLFdUseOps(xaAirTermArgs(term), want, u1)
	}
}

// Partitions `j1`'s instructions into `(h-insts . c-insts)` (dropping the redundant `br` condition `c2`),
// returning nil if any instruction has effects or escapes beyond a single successor arm (`h2` or `c2b`).
func xaAirOptLFdSplitJ1(insts any, i any, n any, c2 any, um any, uh2 any, uc2 any, hAcc any, cAcc any) any {
	if (i >= n) {
		return alCons(reverse(hAcc), reverse(cAcc))
	} else {
		ins := alVecRef(insts, i)
		dsts := xaAirInstDsts(ins)
		op0 := xaAirInstOp(ins)
		op := func() any { if stringp(op0) { return op0 }; return alStr(op0) }()
		d0 := func() any { if (pairp(dsts) && (alTail(dsts) == nil)) { return xaAirVDstName(alHead(dsts)) }; return nil }()
		if (d0 == nil) {
			return nil
		} else if (alEqual(d0, c2) && alEqual(alGet(um, d0), 1)) {
			return xaAirOptLFdSplitJ1(insts, alWrap((i + 1)), n, c2, um, uh2, uc2, hAcc, cAcc)
		} else if (!((xaAirInstAttrs(ins) == nil) && alTruthy(xaAirOptDcePureFastP(op)))) {
			return nil
		} else {
			tot := alGet(um, d0)
			nh := alGet(uh2, d0)
			nc := alGet(uc2, d0)
			if ((!(nc == nil)) && (nh == nil) && alEqual(tot, nc)) {
				return xaAirOptLFdSplitJ1(insts, alWrap((i + 1)), n, c2, um, uh2, uc2, hAcc, alCons(ins, cAcc))
			} else if ((!(nh == nil)) && (nc == nil) && alEqual(tot, nh)) {
				return xaAirOptLFdSplitJ1(insts, alWrap((i + 1)), n, c2, um, uh2, uc2, alCons(ins, hAcc), cAcc)
			} else {
				return nil
			}
		}
	}
}

// Builds substitution map `param-name -> arg-op` from block parameters and edge arguments.
func xaAirOptLFdSubstMap(params any, args any, sm any) any {
	if ((params == nil) || (args == nil)) {
		return sm
	} else {
		return xaAirOptLFdSubstMap(
			alTail(params),
			alTail(args),
			alPut(sm, xaAirVParamName(alHead(params)), alHead(args)),
		)
	}
}

// Appends vector `v` of instructions onto reverse accumulator `acc` (optionally substituting with `sm`).
func xaAirOptLFdAppendVec(v any, i any, n any, sm any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		ins := alVecRef(v, i)
		return xaAirOptLFdAppendVec(
			v,
			alWrap((i + 1)),
			n,
			sm,
			alCons(func() any { if (sm == nil) { return ins }; return xaAirOptSubstInst(ins, sm) }(), acc),
		)
	}
}

// Appends list `ls` of instructions onto reverse accumulator `acc` (optionally substituting with `sm`).
func xaAirOptLFdAppendList(ls any, sm any, acc any) any {
	if (ls == nil) {
		return acc
	} else {
		ins := alHead(ls)
		return xaAirOptLFdAppendList(
			alTail(ls),
			sm,
			alCons(func() any { if (sm == nil) { return ins }; return xaAirOptSubstInst(ins, sm) }(), acc),
		)
	}
}

// Substitutes an operand list with `sm` (or returns `args` unchanged when `sm` is nil).
func xaAirOptLFdSubstOps(args any, sm any, acc any) any {
	if (sm == nil) {
		return args
	} else if (args == nil) {
		return reverse(acc)
	} else {
		return xaAirOptLFdSubstOps(alTail(args), sm, alCons(xaAirOptSubstOp(alHead(args), sm), acc))
	}
}

// True when two branch condition vars `c1` and `c2` are provably identical (`eq` or same pure `l.eq`/`l.ne` key).
func xaAirOptLFdSameCondP(c1 any, c2 any, eqM any) any {
	return alOr(
		alEqual(c1, c2),
		func() any {
			return func() any {
				k1 := alGet(eqM, c1)
				return ((!(k1 == nil)) && alEqual(k1, alGet(eqM, c2)))
			}()
		},
	)
}

// True when a block has no handler or loop-header attribute.
func xaAirOptLFdPlainBlkP(blk any) any {
	a := xaAirBlkAttrs(blk)
	return ((!(alTruthy(xaAirOptTagsHasP(a, "handler")))) &&
		(!(alTruthy(xaAirOptTagsHasP(a, "loop-header")))))
}

// Looks up current version of block `id` in `blks-m` fallback `blocks`.
func xaAirOptLFdGetBlk(id any, blocks any, blksM any) any {
	b := alGet(blksM, id)
	if (b == nil) {
		return alVecRef(blocks, id)
	} else {
		return b
	}
}

// True when every edge argument in `args` is a `'var` operand (preserving var-only ops and `h.refine` dominance).
func xaAirOptLFdAllVarsP(args any) any {
	if (args == nil) {
		return true
	} else if alEq(xaAirVOpTag(alHead(args)), alSym("var")) {
		return xaAirOptLFdAllVarsP(alTail(args))
	} else {
		return nil
	}
}

// Rejects a join parameter whose value cannot be carried across the second diamond's arms once fused:
// a `ptr` param would be re-read after an intervening safepoint (Rule P1) and any non-droppable fact
// (`unique`, `young`, arena/immutable ownership) stops holding once the incoming value outlives the join.
func xaAirOptLFdParamFusableP(p any) any {
	return ((!(alTruthy(xaAirVTypeIsP(xaAirVParamType(p), "ptr")))) &&
		(!alTruthy(xaAirOptLScProtectedFactP(xaAirVParamFacts(p)))))
}

// Gates a join's whole parameter list for fusion, symmetric with `xa-air-opt-l-sc-params-loop`'s rejections.
func xaAirOptLFdParamsFusableP(ps any) any {
	if (ps == nil) {
		return true
	} else if alTruthy(xaAirOptLFdParamFusableP(alHead(ps))) {
		return xaAirOptLFdParamsFusableP(alTail(ps))
	} else {
		return nil
	}
}

// True when an instruction ends the lifetime of a value a fused arm would carry past it: `h.arena.exit`
// kills every val of the closing arena region and a consuming reuse op invalidates its unique operand.
func xaAirOptLFdKillsCarriedP(ins any) any {
	op0 := xaAirInstOp(ins)
	opstr := func() any { if stringp(op0) { return op0 }; return alStr(op0) }()
	return alOr(
		alEqual(opstr, "h.arena.exit"),
		func() any {
			return alOr(
				(!((xaAirVOpFlags(xaAirOpInfo(opstr)) & 64) == 0)),
				func() any {
					return xaAirVIsConsumingP(ins)
				},
			)
		},
	)
}

// Scans `insts[i..n)` for any instruction that would kill a join-parameter value carried into the fused terminator.
func xaAirOptLFdKillsCarriedInstsP(insts any, i any, n any) any {
	if (i >= n) {
		return nil
	} else if alTruthy(xaAirOptLFdKillsCarriedP(alVecRef(insts, i))) {
		return true
	} else {
		return xaAirOptLFdKillsCarriedInstsP(insts, alWrap((i + 1)), n)
	}
}

// True when either second-diamond arm kills a value that the join parameters would carry to the new terminator.
func xaAirOptLFdArmsKillP(h2i any, c2i any) any {
	return alOr(
		xaAirOptLFdKillsCarriedInstsP(h2i, 0, alLen(h2i)),
		func() any {
			return xaAirOptLFdKillsCarriedInstsP(c2i, 0, alLen(c2i))
		},
	)
}

// Attempts to fuse consecutive same-condition diamonds starting at header `p` (`c1`, `h1`, `c1b` -> `j1` -> ...).
// Returns `(list blks-m dead-m fused-p)`.
func xaAirOptLFdFuseFrom(p any, c1 any, h1 any, c1b any, blocks any, blkidx any, ic any, um any, eqM any, blksM any, deadM any, fused any) any {
	bh1 := xaAirOptLFdGetBlk(h1, blocks, blksM)
	bc1 := xaAirOptLFdGetBlk(c1b, blocks, blksM)
	j1a := xaAirOptLFdJump(bh1, blkidx)
	j1b := func() any { if (j1a == nil) { return nil }; return xaAirOptLFdJump(bc1, blkidx) }()
	if ((j1b == nil) || (!(alHead(j1a) == alHead(j1b)))) {
		return []any{blksM, deadM, fused}
	} else {
		j1 := alHead(j1a)
		bj1 := xaAirOptLFdGetBlk(j1, blocks, blksM)
		j1i := xaAirBlkInsts(bj1)
		br2 := func() any {
			if ((j1 == p) ||
				(j1 == h1) ||
				(j1 == c1b) ||
				alHas(deadM, j1) ||
				(alLen(j1i) > 3) ||
				(!(alEqual(alGet(ic, j1), 2))) ||
				(!alTruthy(xaAirOptLFdPlainBlkP(bj1)))) {
				return nil
			} else {
				return xaAirOptLFdBr(bj1, j1, blkidx)
			}
		}()
		if ((br2 == nil) || (!(alTruthy(xaAirOptLFdSameCondP(c1, nth(0, br2), eqM))))) {
			return []any{blksM, deadM, fused}
		} else {
			c2 := nth(0, br2)
			h2 := nth(1, br2)
			c2b := nth(2, br2)
			bh2 := xaAirOptLFdGetBlk(h2, blocks, blksM)
			bc2 := xaAirOptLFdGetBlk(c2b, blocks, blksM)
			j2a := func() any {
				if (alHas(deadM, h2) ||
					alHas(deadM, c2b) ||
					alHas(blksM, h2) ||
					alHas(blksM, c2b) ||
					(h2 == p) ||
					(h2 == h1) ||
					(h2 == c1b) ||
					(c2b == p) ||
					(c2b == h1) ||
					(c2b == c1b) ||
					(!(alEqual(alGet(ic, h2), 1))) ||
					(!(alEqual(alGet(ic, c2b), 1))) ||
					pairp(xaAirBlkParams(bh2)) ||
					pairp(xaAirBlkParams(bc2)) ||
					(!alTruthy(xaAirOptLFdPlainBlkP(bh2))) ||
					(!alTruthy(xaAirOptLFdPlainBlkP(bc2)))) {
					return nil
				} else {
					return xaAirOptLFdJump(bh2, blkidx)
				}
			}()
			j2b := func() any { if (j2a == nil) { return nil }; return xaAirOptLFdJump(bc2, blkidx) }()
			if ((j2b == nil) || (!(alHead(j2a) == alHead(j2b)))) {
				return []any{blksM, deadM, fused}
			} else {
				j2 := alHead(j2a)
				bj2 := xaAirOptLFdGetBlk(j2, blocks, blksM)
				j1p := xaAirBlkParams(bj1)
				j2p := xaAirBlkParams(bj2)
				if (alHas(deadM, j2) ||
					alHas(blksM, j2) ||
					(j2 == p) ||
					(j2 == h1) ||
					(j2 == c1b) ||
					(j2 == j1) ||
					(j2 == h2) ||
					(j2 == c2b) ||
					(!(alEqual(alGet(ic, j2), 2))) ||
					(!alTruthy(xaAirOptLFdPlainBlkP(bj2))) ||
					(!(xaListLen(j1p) == xaListLen(alTail(j1a)))) ||
					(!(xaListLen(j1p) == xaListLen(alTail(j1b)))) ||
					(!(xaListLen(j2p) == xaListLen(alTail(j2a)))) ||
					(!(xaListLen(j2p) == xaListLen(alTail(j2b)))) ||
					alTruthy(xaAirOptLScStartsPinnedP(xaAirBlkInsts(bh2))) ||
					alTruthy(xaAirOptLScStartsPinnedP(xaAirBlkInsts(bc2))) ||
					(pairp(j1p) &&
						((!alTruthy(xaAirOptLFdParamsFusableP(j1p))) ||
							alTruthy(xaAirOptLFdArmsKillP(xaAirBlkInsts(bh2), xaAirBlkInsts(bc2))) ||
							(!(alTruthy(xaAirOptLFdAllVarsP(alTail(j1a))) && alTruthy(xaAirOptLFdAllVarsP(alTail(j1b)))))))) {
					return []any{blksM, deadM, fused}
				} else {
					ni := alLen(j1i)
					sp := func() any {
						if (ni == 0) {
							return alCons(nil, nil)
						} else {
							return xaAirOptLFdSplitJ1(
								j1i,
								0,
								ni,
								c2,
								um,
								xaAirOptLFdBlkUses(bh2, um),
								xaAirOptLFdBlkUses(bc2, um),
								nil,
								nil,
							)
						}
					}()
					if (sp == nil) {
						return []any{blksM, deadM, fused}
					} else {
						smH := func() any { if (j1p == nil) { return nil }; return xaAirOptLFdSubstMap(j1p, alTail(j1a), map[any]any{}) }()
						smC := func() any { if (j1p == nil) { return nil }; return xaAirOptLFdSubstMap(j1p, alTail(j1b), map[any]any{}) }()
						h1i := xaAirBlkInsts(bh1)
						h2i := xaAirBlkInsts(bh2)
						c1i := xaAirBlkInsts(bc1)
						c2i := xaAirBlkInsts(bc2)
						nh1i := xaAirListToVec(
							reverse(
								xaAirOptLFdAppendVec(
									h2i,
									0,
									alLen(h2i),
									smH,
									xaAirOptLFdAppendList(alHead(sp), smH, xaAirOptLFdAppendVec(h1i, 0, alLen(h1i), nil, nil)),
								),
							),
						)
						nc1i := xaAirListToVec(
							reverse(
								xaAirOptLFdAppendVec(
									c2i,
									0,
									alLen(c2i),
									smC,
									xaAirOptLFdAppendList(alTail(sp), smC, xaAirOptLFdAppendVec(c1i, 0, alLen(c1i), nil, nil)),
								),
							),
						)
						j2name := xaAirBlkName(bj2)
						nh1args := xaAppendFast(alTail(j1a), xaAirOptLFdSubstOps(alTail(j2a), smH, nil))
						nc1args := xaAppendFast(alTail(j1b), xaAirOptLFdSubstOps(alTail(j2b), smC, nil))
						nh1 := xaAirMkBlk(
							xaAirBlkId(bh1),
							xaAirBlkName(bh1),
							nil,
							nh1i,
							xaAirMkTerm(
								"jump",
								[]any{[]any{alSym("blk-ref"), j2name, nh1args}},
								xaAirTermSrc(xaAirBlkTerm(bh1)),
								nil,
							),
							xaAirBlkAttrs(bh1),
						)
						nc1 := xaAirMkBlk(
							xaAirBlkId(bc1),
							xaAirBlkName(bc1),
							nil,
							nc1i,
							xaAirMkTerm(
								"jump",
								[]any{[]any{alSym("blk-ref"), j2name, nc1args}},
								xaAirTermSrc(xaAirBlkTerm(bc1)),
								nil,
							),
							xaAirBlkAttrs(bc1),
						)
						nj2 := xaAirMkBlk(
							xaAirBlkId(bj2),
							j2name,
							xaAppendFast(j1p, j2p),
							xaAirBlkInsts(bj2),
							xaAirBlkTerm(bj2),
							xaAirBlkAttrs(bj2),
						)
						bm1 := alPut(alPut(alPut(blksM, h1, nh1), c1b, nc1), j2, nj2)
						dm1 := alPut(alPut(alPut(deadM, j1, true), h2, true), c2b, true)
						return xaAirOptLFdFuseFrom(p, c1, h1, c1b, blocks, blkidx, ic, um, eqM, bm1, dm1, true)
					}
				}
			}
		}
	}
}

// Drives consecutive same-condition diamond fusion across all blocks `b..nb`.
func xaAirOptLFdLoop(blocks any, b any, nb any, blkidx any, ic any, um any, eqM any, blksM any, deadM any, chg any) any {
	if (b >= nb) {
		return alCons(blksM, chg)
	} else if alHas(deadM, b) {
		return xaAirOptLFdLoop(blocks, alWrap((b + 1)), nb, blkidx, ic, um, eqM, blksM, deadM, chg)
	} else {
		blk := xaAirOptLFdGetBlk(b, blocks, blksM)
		br := xaAirOptLFdBr(blk, b, blkidx)
		if (br == nil) {
			return xaAirOptLFdLoop(blocks, alWrap((b + 1)), nb, blkidx, ic, um, eqM, blksM, deadM, chg)
		} else {
			h1 := nth(1, br)
			c1b := nth(2, br)
			bh1 := xaAirOptLFdGetBlk(h1, blocks, blksM)
			bc1 := xaAirOptLFdGetBlk(c1b, blocks, blksM)
			if (alHas(deadM, h1) ||
				alHas(deadM, c1b) ||
				(!(alEqual(alGet(ic, h1), 1))) ||
				(!(alEqual(alGet(ic, c1b), 1))) ||
				pairp(xaAirBlkParams(bh1)) ||
				pairp(xaAirBlkParams(bc1)) ||
				(!alTruthy(xaAirOptLFdPlainBlkP(bh1))) ||
				(!alTruthy(xaAirOptLFdPlainBlkP(bc1)))) {
				return xaAirOptLFdLoop(blocks, alWrap((b + 1)), nb, blkidx, ic, um, eqM, blksM, deadM, chg)
			} else {
				fr := xaAirOptLFdFuseFrom(b, nth(0, br), h1, c1b, blocks, blkidx, ic, um, eqM, blksM, deadM, nil)
				return xaAirOptLFdLoop(
					blocks,
					alWrap((b + 1)),
					nb,
					blkidx,
					ic,
					um,
					eqM,
					nth(0, fr),
					nth(1, fr),
					alOr(chg, func() any { return nth(2, fr) }),
				)
			}
		}
	}
}

// Rebuilds the block vector applying fused diamond updates from `blks-m`.
func xaAirOptLFdRebuild(blocks any, b any, nb any, blksM any, acc any) any {
	if (b >= nb) {
		return xaAirListToVec(reverse(acc))
	} else {
		u := alGet(blksM, b)
		return xaAirOptLFdRebuild(
			blocks,
			alWrap((b + 1)),
			nb,
			blksM,
			alCons(func() any { if (u == nil) { return alVecRef(blocks, b) }; return u }(), acc),
		)
	}
}

// Fuses consecutive same-condition AIR-L diamonds (such as repeated `vec-ref` mutable-vs-immutable kind checks)
// into a single branch with straight-line hot loads and a unified cold fallback; zero-map fast exit when absent.
func xaAirOptLFuseDiamondsCore(blocks any, blkidx any, hasHnd any, hasHcase any) any {
	nb := alLen(blocks)
	if (alTruthy(hasHnd) ||
		alTruthy(hasHcase) ||
		(nb < 7) ||
		(!(alTruthy(xaAirOptLFdHasCandP(blocks, 0, nb, blkidx))))) {
		return alCons(blocks, nil)
	} else {
		an := xaAirOptLFdAnalyze1(blocks, 0, nb, blkidx, map[any]any{}, map[any]any{})
		ic := alHead(an)
		eqM := alTail(an)
		wr := xaAirOptLFdCollectWant(blocks, 0, nb, blkidx, ic, eqM, map[any]any{}, nil)
		want := alHead(wr)
		if (alTail(wr) == nil) {
			return alCons(blocks, nil)
		} else {
			um := func() any { if (alLen(want) == 0) { return map[any]any{} }; return xaAirOptLFdCountWant(blocks, 0, nb, want, map[any]any{}) }()
			lr := xaAirOptLFdLoop(blocks, 0, nb, blkidx, ic, um, eqM, map[any]any{}, map[any]any{}, nil)
			if (alTail(lr) == nil) {
				return alCons(blocks, nil)
			} else {
				return alCons(xaAirOptLFdRebuild(blocks, 0, nb, alHead(lr), nil), true)
			}
		}
	}
}

// Kind-Contradicted Guard Folding
// Defining instruction of SSA value `vname` from its valtbl block/index, or nil for params and unknown names.
func xaAirOptLKgfDef(vname any, valtbl any, blocks any) any {
	ve := xaAirVValEntry(vname, valtbl)
	if (ve == nil) {
		return nil
	} else {
		db := nth(3, ve)
		di := nth(4, ve)
		if (numberp(db) && numberp(di) && (db >= 0) && (di >= 0) && (db < alLen(blocks))) {
			insts := xaAirBlkInsts(alVecRef(blocks, db))
			if (di < xaAirVNinsts(insts)) {
				return xaAirVInstAt(insts, di)
			} else {
				return nil
			}
		} else {
			return nil
		}
	}
}

// Mnemonic string of an instruction whose op may be a string or a symbol ("" for nil).
func xaAirOptLKgfOp(ins any) any {
	if (ins == nil) {
		return ""
	} else {
		op := xaAirInstOp(ins)
		if stringp(op) {
			return op
		} else {
			return alStr(op)
		}
	}
}

// `(var-name . imm)` for a two-operand list holding one SSA var and one `imm-i` in either order, else nil.
func xaAirOptLKgfVarImm(args any) any {
	if (pairp(args) && pairp(alTail(args)) && (alTail(alTail(args)) == nil)) {
		a := alHead(args)
		b := nth(1, args)
		if (alEq(xaAirVOpTag(a), alSym("var")) && alEq(xaAirVOpTag(b), alSym("imm-i"))) {
			return alCons(xaAirVOpArg1(a), xaAirVOpArg1(b))
		} else if (alEq(xaAirVOpTag(b), alSym("var")) && alEq(xaAirVOpTag(a), alSym("imm-i"))) {
			return alCons(xaAirVOpArg1(b), xaAirVOpArg1(a))
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Base SSA name of a raw tag-5 header read `(l.load (type i64) x (i -5))`, or nil for any other load.
func xaAirOptLKgfHdrBase(args any) any {
	if (pairp(args) &&
		pairp(alTail(args)) &&
		pairp(alTail(alTail(args))) &&
		(alTail(alTail(alTail(args))) == nil) &&
		alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")) &&
		alEqual(alStr(xaAirVOpArg1(alHead(args))), "i64") &&
		alEq(xaAirVOpTag(nth(1, args)), alSym("var")) &&
		alEq(xaAirVOpTag(nth(2, args)), alSym("imm-i")) &&
		alEqual(xaAirVOpArg1(nth(2, args)), -5)) {
		return xaAirVOpArg1(nth(1, args))
	} else {
		return nil
	}
}

// True when integer `x` is one of the subtag codes in `xs`.
func xaAirOptLKgfMemq(x any, xs any) any {
	if (xs == nil) {
		return nil
	} else if alEqual(x, alHead(xs)) {
		return true
	} else {
		return xaAirOptLKgfMemq(x, alTail(xs))
	}
}

// True when every value admitted by kind spec `spec` (xa-air-h2l-kind-spec, the representation test `h.is`/`h.check`
// lower to) fails a guard comparing the masked low tag (`mask` 7) or header subtag (`mask` 248) with `want`. A family
// kind admits each of its members: "vec" and "struct" cover subtags 104, 120 and 152 (raw structs pass `vec` checks
// and keep their raw subtag through `vec-set`), so a raw-struct predicate on a `vec` value never folds.
func xaAirOptLKgfContraP(spec any, mask any, want any) any {
	if (!pairp(spec)) {
		return nil
	} else if alEqual(mask, 7) {
		if alEq(alHead(spec), alSym("tag")) {
			return (!(alEqual(alTail(spec), want)))
		} else if alEq(alHead(spec), alSym("subtags")) {
			return (!(alEqual(want, 5)))
		} else if alEq(alHead(spec), alSym("word")) {
			return (!(alEqual((alTail(spec) & 7), want)))
		} else {
			return nil
		}
	} else {
		return (alEq(alHead(spec), alSym("subtags")) && (!(alTruthy(xaAirOptLKgfMemq(want, alTail(spec))))))
	}
}

// Static value of branch condition `cname` when it is an H-to-L fast-path guard that the tested value's `kind`
// fact (the verifier's h.refine chain lookup) contradicts: `(l.eq (l.and (l.val.bits x) 7) tag)` or
// `(l.eq (l.and (l.load i64 x -5) 248) subtag)` gives 'false (`l.ne` gives 'true); nil otherwise.
func xaAirOptLKgfCond(cname any, valtbl any, blocks any) any {
	ci := xaAirOptLKgfDef(cname, valtbl, blocks)
	cop := xaAirOptLKgfOp(ci)
	isEq := alEqual(cop, "l.eq")
	if (!(alTruthy(isEq) || alEqual(cop, "l.ne"))) {
		return nil
	} else {
		vk := xaAirOptLKgfVarImm(xaAirInstArgs(ci))
		if (vk == nil) {
			return nil
		} else {
			mi := xaAirOptLKgfDef(alHead(vk), valtbl, blocks)
			mk := func() any { if alEqual(xaAirOptLKgfOp(mi), "l.and") { return xaAirOptLKgfVarImm(xaAirInstArgs(mi)) }; return nil }()
			mask := func() any { if (mk == nil) { return nil }; return alTail(mk) }()
			si := func() any { if (alEqual(mask, 7) || alEqual(mask, 248)) { return xaAirOptLKgfDef(alHead(mk), valtbl, blocks) }; return nil }()
			sop := xaAirOptLKgfOp(si)
			sargs := func() any { if (si == nil) { return nil }; return xaAirInstArgs(si) }()
			x := func() any {
				if (alEqual(mask, 7) &&
					alEqual(sop, "l.val.bits") &&
					pairp(sargs) &&
					(alTail(sargs) == nil) &&
					alEq(xaAirVOpTag(alHead(sargs)), alSym("var"))) {
					return xaAirVOpArg1(alHead(sargs))
				} else if (alEqual(mask, 248) && alEqual(sop, "l.load")) {
					return xaAirOptLKgfHdrBase(sargs)
				} else {
					return nil
				}
			}()
			kf := func() any { if (x == nil) { return nil }; return xaAirVChainGetFactLoop(x, "kind", valtbl, blocks, map[any]any{}, 0) }()
			spec := func() any { if ((kf == nil) || (!stringp(alTail(kf)))) { return nil }; return xaAirH2lKindSpec(alTail(kf)) }()
			contra := xaAirOptLKgfContraP(spec, mask, alTail(vk))
			if (!alTruthy(contra)) {
				return nil
			} else if alTruthy(isEq) {
				return alSym("false")
			} else {
				return alSym("true")
			}
		}
	}
}

// Collects `(block-index . folded-term)` for every `br` on a kind-contradicted guard (nil when none folds).
func xaAirOptLKgfScan(blocks any, b any, nb any, valtbl any, acc any) any {
	if (b >= nb) {
		return acc
	} else {
		term := xaAirBlkTerm(alVecRef(blocks, b))
		args := func() any { if ((!(term == nil)) && alEqual(alStr(xaAirTermOp(term)), "br")) { return xaAirTermArgs(term) }; return nil }()
		cOp := func() any { if pairp(args) { return alHead(args) }; return nil }()
		cv := func() any { if alEq(xaAirVOpTag(cOp), alSym("var")) { return xaAirOptLKgfCond(xaAirVOpArg1(cOp), valtbl, blocks) }; return nil }()
		return xaAirOptLKgfScan(
			blocks,
			alWrap((b + 1)),
			nb,
			valtbl,
			func() any { if (cv == nil) { return acc }; return alCons(alCons(b, xaAirOptCfoldTerm(term, alPut(map[any]any{}, xaAirVOpArg1(cOp), cv))), acc) }(),
		)
	}
}

// Copies the block vector, replacing the terminator of each block listed in `fm` (a block-index -> term map).
func xaAirOptLKgfRebuild(blocks any, b any, nb any, fm any, acc any) any {
	if (b >= nb) {
		return xaAirListToVec(reverse(acc))
	} else {
		blk := alVecRef(blocks, b)
		nt := alGet(fm, b)
		return xaAirOptLKgfRebuild(
			blocks,
			alWrap((b + 1)),
			nb,
			fm,
			alCons(func() any {
				if (nt == nil) {
					return blk
				} else {
					return xaAirMkBlk(
						xaAirBlkId(blk),
						xaAirBlkName(blk),
						xaAirBlkParams(blk),
						xaAirBlkInsts(blk),
						nt,
						xaAirBlkAttrs(blk),
					)
				}
			}(), acc),
		)
	}
}

// Converts a `(block-index . term)` list into a block-index -> term map.
func xaAirOptLKgfPairsMap(fl any, m any) any {
	if (fl == nil) {
		return m
	} else {
		return xaAirOptLKgfPairsMap(alTail(fl), alPut(m, alHead(alHead(fl)), alTail(alHead(fl))))
	}
}

// Folds fast-path guards whose tested tag or header subtag contradicts the operand's kind fact into jumps to the
// generic path, so statically dead inline fast paths (fixed-offset loads past the known kind's bounds, e.g. `at`
// on a map or a symbol-key `get` with an f64 key) are pruned before the AIR verifier sees them. Only contradicted
// guards fold, never a passing one, so every surviving path keeps its dynamic checks. A folding function is cleaned
// (xa-air-opt-l-cfg-dce) at once, so a guard block left with only its dead test empties into a pass-through the main
// pipeline threads away; a surviving empty block would reach the backend as an orphan label after its branch
// threading, which the ACR post-RA CFG check must treat as a possible landing-pad root.
func xaAirOptLKindGuardFold(fn any) any {
	blocks := xaAirFnBlocks(fn)
	nb := alLen(blocks)
	if (nb <= 1) {
		return fn
	} else {
		fl := xaAirOptLKgfScan(blocks, 0, nb, xaAirFnValtbl(fn), nil)
		if (fl == nil) {
			return fn
		} else {
			return xaAirOptLCfgDce(
				xaAirOptRebuildFn(
					fn,
					xaAirOptLKgfRebuild(blocks, 0, nb, xaAirOptLKgfPairsMap(fl, map[any]any{}), nil),
				),
			)
		}
	}
}

// Public AIR-L Entry Points
// Main AIR-L pipeline: kind-contradicted guard folding, strength reduction, jump threading, CFG/param simplification,
// availability GVN, consecutive same-condition diamond fusion, post-GVN CFG merge when edges changed, pruning, DCE,
// and alloc coalescing.
func xaAirOptLFn(fn0 any) any {
	fn := xaAirOptLKindGuardFold(fn0)
	blocks0 := xaAirFnBlocks(fn)
	valtbl0 := xaAirFnValtbl(fn)
	blkidx0 := xaAirFnBlkidx(fn)
	nb := alLen(blocks0)
	hasHnd := func() any { if (nb <= 1) { return nil }; return xaAirOptHasHandlerP(blocks0, 0, nb) }()
	sr := xaAirOptLSrWithRpoOpt(blocks0, valtbl0, blkidx0, hasHnd)
	srBlks := nth(0, sr)
	srChg := nth(1, sr)
	srRr := nth(2, sr)
	hasHcase := nth(3, sr)
	tr := func() any { if (nb <= 1) { return alCons(srBlks, nil) }; return xaAirOptLJumpThreadCoreOpt(srBlks, hasHcase) }()
	rr0 := func() any { if (alTruthy(alTail(tr)) || alTruthy(hasHcase)) { return nil }; return srRr }()
	sc := func() any {
		if (nb <= 1) {
			return []any{
				alHead(tr),
				blkidx0,
				nil,
				func() any { if (nb == 1) { return alCons([]any{0}, alPut(map[any]any{}, 0, 0)) }; return nil }(),
			}
		} else {
			return xaAirOptLSimpCfgCore(
				alHead(tr),
				blocks0,
				blkidx0,
				valtbl0,
				rr0,
				alOr(hasHnd, func() any { return hasHcase }),
				hasHcase,
			)
		}
	}()
	scBlks := nth(0, sc)
	scBlkidx := nth(1, sc)
	scChg := nth(2, sc)
	scRr := nth(3, sc)
	gv := xaAirOptGvnJt(scBlks, scBlkidx, scRr, nil, valtbl0, hasHnd, hasHcase)
	tr1 := func() any { if alTruthy(nth(2, gv)) { return xaAirOptLJumpThreadCoreOpt(alHead(gv), hasHcase) }; return alCons(alHead(gv), nil) }()
	fd := xaAirOptLFuseDiamondsCore(alHead(tr1), scBlkidx, hasHnd, hasHcase)
	pr := xaAirOptPruneUnreachableWithRpo(
		alHead(fd),
		scBlkidx,
		func() any { if (alTruthy(alTail(tr1)) || alTruthy(alTail(fd))) { return nil }; return nth(3, gv) }(),
	)
	dr := xaAirOptDceAfterPrune(pr, alOr(hasHnd, func() any { return hasHcase }))
	cr := xaAirOptLCoalesceBlks(alHead(dr), 0, alLen(alHead(dr)), nil, nil)
	if (alTruthy(srChg) ||
		alTruthy(alTail(tr)) ||
		alTruthy(scChg) ||
		alTruthy(nth(1, gv)) ||
		alTruthy(alTail(tr1)) ||
		alTruthy(alTail(fd)) ||
		alTruthy(nth(2, pr)) ||
		alTruthy(alTail(dr))) {
		return xaAirOptRebuildFnBi(fn, alHead(cr), nth(1, pr))
	} else if alTruthy(alTail(cr)) {
		return xaAirMkFn(
			xaAirFnName(fn),
			xaAirFnParams(fn),
			xaAirFnRets(fn),
			xaAirFnEffects(fn),
			xaAirFnCaps(fn),
			alHead(cr),
			valtbl0,
			xaAirFnValord(fn),
			blkidx0,
			xaAirFnAttrs(fn),
		)
	} else {
		return fn
	}
}

// Applies the per-function AIR-L optimization pipeline across a module's function list.
func xaAirOptLFnsLoop(fns any, acc any) any {
	if (fns == nil) {
		return reverse(acc)
	} else {
		return xaAirOptLFnsLoop(alTail(fns), alCons(xaAirOptLFn(alHead(fns)), acc))
	}
}

// Public AIR-L module optimizer entry point: optimizes all functions and recomputes effect fixpoints.
func xaAirOptLMod(lmod any) any {
	if (!(pairp(lmod) && alEq(alHead(lmod), alSym("air-mod")))) {
		return xaAirErr("xa-air-opt-l-mod: expected air-mod record")
	} else {
		fns1 := xaAirOptLFnsLoop(xaAirModFuncs(lmod), nil)
		privP := xaAirVHasAttrP(xaAirModAttrs(lmod), "privileged")
		fns := xaAirLFixEffectsOpts(fns1, privP)
		return xaAirOk(xaAirMkMod(xaAirModName(lmod), xaAirModData(lmod), fns, xaAirModAttrs(lmod)))
	}
}

// Self-test helper looking up an optimized function record by name in an AIR module.
func xaAirOptStFindFn(mod any, fname any) any {
	return xaAirOptStFindFnLoop(xaAirModFuncs(mod), fname)
}

// Tail-recursive function-list search backing xa-air-opt-st-find-fn.
func xaAirOptStFindFnLoop(fns any, fname any) any {
	if (fns == nil) {
		return nil
	} else if alEqual(xaAirFnName(alHead(fns)), fname) {
		return alHead(fns)
	} else {
		return xaAirOptStFindFnLoop(alTail(fns), fname)
	}
}

// Self-test helper counting instructions with a given opcode within a single block.
func xaAirOptStCountOpInsts(insts any, i any, n any, opname any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		ok := alEqual(alStr(xaAirInstOp(alVecRef(insts, i))), opname)
		return xaAirOptStCountOpInsts(
			insts,
			alWrap((i + 1)),
			n,
			opname,
			func() any { if alTruthy(ok) { return alWrap((acc + 1)) }; return acc }(),
		)
	}
}

// Self-test helper counting total occurrences of an opcode across an AIR function.
func xaAirOptStCountOp(fn any, opname any) any {
	return xaAirOptStCountOpBlks(xaAirFnBlocks(fn), 0, alLen(xaAirFnBlocks(fn)), opname, 0)
}

// Tail-recursive block loop backing xa-air-opt-st-count-op.
func xaAirOptStCountOpBlks(blocks any, b any, nb any, opname any, acc any) any {
	if (b >= nb) {
		return acc
	} else {
		insts := xaAirBlkInsts(alVecRef(blocks, b))
		return xaAirOptStCountOpBlks(
			blocks,
			alWrap((b + 1)),
			nb,
			opname,
			xaAirOptStCountOpInsts(insts, 0, alLen(insts), opname, acc),
		)
	}
}

// Self-test helper returning the first instruction matching an opcode name in a block.
func xaAirOptStFindInstOpLoop(insts any, i any, n any, opname any) any {
	if (i >= n) {
		return nil
	} else {
		ins := alVecRef(insts, i)
		if alEqual(alStr(xaAirInstOp(ins)), opname) {
			return ins
		} else {
			return xaAirOptStFindInstOpLoop(insts, alWrap((i + 1)), n, opname)
		}
	}
}

// Self-test helper returning the first instruction matching an opcode across a function.
func xaAirOptStFindInst(fn any, opname any) any {
	return xaAirOptStFindInstBlks(xaAirFnBlocks(fn), 0, alLen(xaAirFnBlocks(fn)), opname)
}

// Tail-recursive block loop backing xa-air-opt-st-find-inst.
func xaAirOptStFindInstBlks(blocks any, b any, nb any, opname any) any {
	if (b >= nb) {
		return nil
	} else {
		insts := xaAirBlkInsts(alVecRef(blocks, b))
		r := xaAirOptStFindInstOpLoop(insts, 0, alLen(insts), opname)
		if (!(r == nil)) {
			return r
		} else {
			return xaAirOptStFindInstBlks(blocks, alWrap((b + 1)), nb, opname)
		}
	}
}

// Self-test helper counting instructions in a block matching an opcode and (key . val) attribute.
func xaAirOptStCountAttrInsts(insts any, i any, n any, opname any, key any, val any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		ins := alVecRef(insts, i)
		ah := xaAirVGetAttr(xaAirInstAttrs(ins), key)
		ok := (alEqual(alStr(xaAirInstOp(ins)), opname) && (!(ah == nil)) && alEqual(alTail(ah), val))
		return xaAirOptStCountAttrInsts(
			insts,
			alWrap((i + 1)),
			n,
			opname,
			key,
			val,
			func() any { if alTruthy(ok) { return alWrap((acc + 1)) }; return acc }(),
		)
	}
}

// Self-test helper counting instructions in a function matching an opcode and attribute value (e.g., tag0, alloc-batch-*).
func xaAirOptStCountAttr(fn any, opname any, key any, val any) any {
	return xaAirOptStCountAttrBlks(xaAirFnBlocks(fn), 0, alLen(xaAirFnBlocks(fn)), opname, key, val, 0)
}

// Tail-recursive block loop backing xa-air-opt-st-count-attr.
func xaAirOptStCountAttrBlks(blocks any, b any, nb any, opname any, key any, val any, acc any) any {
	if (b >= nb) {
		return acc
	} else {
		insts := xaAirBlkInsts(alVecRef(blocks, b))
		return xaAirOptStCountAttrBlks(
			blocks,
			alWrap((b + 1)),
			nb,
			opname,
			key,
			val,
			xaAirOptStCountAttrInsts(insts, 0, alLen(insts), opname, key, val, acc),
		)
	}
}

// Self-test predicate checking whether a function contains an (h.const (i val)) matching a target integer.
func xaAirOptStHasConstIP(fn any, val any) any {
	return xaAirOptStHasConstBlks(xaAirFnBlocks(fn), 0, alLen(xaAirFnBlocks(fn)), val)
}

// Tail-recursive block loop backing xa-air-opt-st-has-const-i-p.
func xaAirOptStHasConstBlks(blocks any, b any, nb any, val any) any {
	if (b >= nb) {
		return nil
	} else {
		insts := xaAirBlkInsts(alVecRef(blocks, b))
		if alTruthy(xaAirOptStHasConstInsts(insts, 0, alLen(insts), val)) {
			return true
		} else {
			return xaAirOptStHasConstBlks(blocks, alWrap((b + 1)), nb, val)
		}
	}
}

// Tail-recursive instruction scan checking for (h.const (i val)) inside a single block.
func xaAirOptStHasConstInsts(insts any, i any, n any, val any) any {
	if (i >= n) {
		return nil
	} else {
		ins := alVecRef(insts, i)
		if (alEqual(alStr(xaAirInstOp(ins)), "h.const") &&
			pairp(xaAirInstArgs(ins)) &&
			alEq(xaAirVOpTag(alHead(xaAirInstArgs(ins))), alSym("imm-i")) &&
			(xaAirVOpArg1(alHead(xaAirInstArgs(ins))) == val)) {
			return true
		} else {
			return xaAirOptStHasConstInsts(insts, alWrap((i + 1)), n, val)
		}
	}
}

// Self-test predicate verifying that every h.eq instruction in a block folded to (h.eq nil nil).
func xaAirOptStAllHeqTrueP(insts any, i any, n any) any {
	if (i >= n) {
		return true
	} else {
		ins := alVecRef(insts, i)
		if alEqual(alStr(xaAirInstOp(ins)), "h.eq") {
			if alEqual(xaAirInstArgs(ins), []any{[]any{alSym("imm-nil")}, []any{alSym("imm-nil")}}) {
				return xaAirOptStAllHeqTrueP(insts, alWrap((i + 1)), n)
			} else {
				return nil
			}
		} else {
			return xaAirOptStAllHeqTrueP(insts, alWrap((i + 1)), n)
		}
	}
}

// Self-test helper returning the target block name of a named block's `jump` terminator, or nil.
func xaAirOptStJumpTarget(fn any, bname any) any {
	b := alGet(xaAirFnBlkidx(fn), bname)
	if (b == nil) {
		return nil
	} else {
		term := xaAirBlkTerm(alVecRef(xaAirFnBlocks(fn), b))
		if ((!(term == nil)) &&
			alEqual(alStr(xaAirTermOp(term)), "jump") &&
			alEq(xaAirVOpTag(alHead(xaAirTermArgs(term))), alSym("blk-ref"))) {
			return xaAirVOpArg1(alHead(xaAirTermArgs(term)))
		} else {
			return nil
		}
	}
}

// Self-test: tagged constants beyond +-2^57 only prove tag 0, raw words beyond the fixnum range give nothing, and
// tag extraction and masking stay BigInt-safe.
func xaAirOptStJtBigintP() any {
	return (alEqual(xaAirOptJtImmInfo([]any{alSym("imm-i"), 144115188075855872}, nil), alCons(true, 0)) &&
		alEqual(xaAirOptJtImmInfo([]any{alSym("imm-i"), -144115188075855872}, nil), alCons(alSym("b"), -1152921504606846976)) &&
		(xaAirOptJtImmInfo([]any{alSym("imm-i"), 1152921504606846976}, true) == nil) &&
		(xaAirOptJtLow3(-9223372036854775807) == 1) &&
		alEqual(xaAirOptJtAndInfo(alCons(alSym("b"), 9223372036854775807), alCons(alSym("b"), 7)), alCons(alSym("b"), 7)) &&
		(xaAirOptJtAndInfo(alCons(alSym("b"), 9223372036854775807), alCons(alSym("b"), 12)) == nil))
}

// Self-test: `l.fix.word` clears the low three bits of an exact word and proves tag 0 otherwise.
func xaAirOptStJtFixWordP() any {
	cst := alCons(map[any]any{}, map[any]any{})
	return (alEqual(xaAirOptJtEvalOp("l.fix.word", []any{[]any{alSym("imm-i"), 7}}, nil, cst, "val", nil), alCons(alSym("b"), 0)) &&
		alEqual(xaAirOptJtEvalOp("l.fix.word", []any{[]any{alSym("imm-i"), 13}}, nil, cst, "val", nil), alCons(alSym("b"), 8)) &&
		alEqual(xaAirOptJtEvalOp(
			"l.fix.word",
			[]any{[]any{alSym("var"), "w"}},
			[]any{alCons("w", alCons(true, 5))},
			cst,
			"val",
			"i64",
		), alCons(true, 0)))
}

// Self-test: raw arithmetic and ordered comparisons fold only at i64, never at a narrower wrapping width.
func xaAirOptStJtNarrowP() any {
	cst := alCons(map[any]any{}, map[any]any{})
	big := []any{[]any{alSym("imm-i"), 2147483647}, []any{alSym("imm-i"), 1}}
	cmp := []any{[]any{alSym("imm-i"), 2147483648}, []any{alSym("imm-i"), 0}}
	return ((xaAirOptJtEvalOp("l.add", big, nil, cst, "i32", "i32") == nil) &&
		alEqual(xaAirOptJtEvalOp("l.add", big, nil, cst, "i64", "i64"), alCons(alSym("b"), 2147483648)) &&
		(xaAirOptJtEvalOp("l.lt", cmp, nil, cst, "b1", "i32") == nil) &&
		alEqual(xaAirOptJtEvalOp("l.lt", cmp, nil, cst, "b1", "i64"), alCons(alSym("b"), 0)) &&
		(xaAirOptJtEvalOp("l.eq", cmp, nil, cst, "b1", "i8") == nil))
}

// Builds the test-chain blocks of the wide-join self-test: block t<i> compares x with i and on a match jumps to the
// join with y, else falls through to t<i+1>; the last block passes nil, the only edge the join's null test decides.
func xaAirOptStWideBlks(i int64, n int64, acc any) any {
	if (i > n) {
		return acc
	} else {
		si := alStr(i)
		line := func() any { if (i == n) { return alCat("    (block t", si, " ()\n      (= (nv val) (h.const nil))\n      (jump (j nv)))\n") }; return alCat("    (block t", si, " ()\n      (= (k", si, " val) (h.const (i ", si, ")))\n      (= (c", si, " b1) (h.eq x k", si, "))\n      (br c", si, " (j y) t", alStr(alWrap((i + 1))), "))\n") }()
		return xaAirOptStWideBlks(alWrap((i + 1)), n, alCat(acc, line))
	}
}

// Self-test helper running the jump-threading dominance check for bypassing join `bn` toward `sn` (other successor
// `on`, names used in block `un`) over a parsed function's own CFG; returns (ok . fuel-left).
func xaAirOptStJtDom(fn any, bn any, on any, sn any, un any, fuel int64) any {
	blocks := xaAirFnBlocks(fn)
	blkidx := xaAirFnBlkidx(fn)
	rr := xaAirOptBlksRpoOpt(blocks, blkidx, nil)
	pm := xaAirOptGvnPredsOpt(alHead(rr), blocks, blkidx, map[any]any{}, true)
	idom := xaAirOptJtIdom(alHead(rr), pm, alTail(rr), map[any]any{}, 6)
	return alCons(alAnd(
		(!(idom == nil)),
		func() any {
			return xaAirOptJtDomOkP(
				alGet(blkidx, bn),
				alGet(blkidx, on),
				alGet(blkidx, sn),
				[]any{alGet(blkidx, un)},
				alCons(idom, pm),
			)
		},
	), fuel)
}

// Self-test: a join fed by a 600-deep test chain threads its decided nil edge (the unused entry test only makes the
// function big enough for GVN), and the dominance check behind that bypass walks only the other successor's own region
// (no fuel spent) instead of the whole dominator chain.
func xaAirOptStJtWideJoinP() any {
	n := 600
	src := alCat("(air-module jt_wide\n  (func w ((x val) (y val)) -> (val)\n    (attrs (effects trap))\n", "    (block entry ((x val) (y val))\n      (= (q b1) (h.is (kind fix) x))\n      (jump t0))\n", xaAirOptStWideBlks(0, n, ""), "    (block j ((v val))\n      (= (z b1) (h.null? v))\n      (br z none some))\n", "    (block none ()\n      (= (e val) (h.const (i 0)))\n      (ret e))\n", "    (block some () (ret v))))\n")
	pr := xaAirParseStr(src)
	fn0 := func() any { if alTruthy(xaAirErrP(pr)) { return nil }; return xaAirOptStFindFn(alTail(pr), "w") }()
	dr := func() any { if (fn0 == nil) { return nil }; return xaAirOptStJtDom(fn0, "j", "some", "none", "some", 100) }()
	or1 := func() any { if alTruthy(xaAirErrP(pr)) { return pr }; return xaAirOptHMod(alTail(pr)) }()
	fn := func() any { if alTruthy(xaAirErrP(or1)) { return nil }; return xaAirOptStFindFn(alTail(or1), "w") }()
	return (pairp(dr) &&
		alEq(alHead(dr), true) &&
		(alTail(dr) == 100) &&
		(!(fn == nil)) &&
		alEqual(xaAirOptStJumpTarget(fn, alCat("t", alStr(n))), "none"))
}

// Self-test: a decided edge is not threaded past a join whose parameter is used where the other successor's path
// merges with the taken one, and a use behind a diamond inside the other successor's region still threads.
func xaAirOptStJtMergeUseP() any {
	src := alCat("(air-module jt_merge\n", "  (func m ((x val) (y val)) -> (val)\n", "    (attrs (effects read trap))\n", "    (block entry ((x val) (y val))\n", "      (= (c0 b1) (h.is (kind pair) x))\n", "      (br c0 isp notp))\n", "    (block isp ()\n      (= (hd val) (h.car x))\n      (jump (join hd)))\n", "    (block notp ()\n      (= (nv val) (h.const nil))\n      (jump (join nv)))\n", "    (block join ((v val))\n      (= (z b1) (h.null? v))\n      (br z empty full))\n", "    (block empty () (= (e0 val) (h.const (i 1))) (jump (tail e0)))\n", "    (block full () (= (e1 val) (h.const (i 2))) (jump (tail e1)))\n", "    (block tail ((k val)) (ret v)))\n", "  (func d ((x val) (y val)) -> (val)\n", "    (attrs (effects read trap))\n", "    (block entry ((x val) (y val))\n", "      (= (c0 b1) (h.is (kind pair) x))\n", "      (br c0 isp notp))\n", "    (block isp ()\n      (= (hd val) (h.car x))\n      (jump (join hd)))\n", "    (block notp ()\n      (= (nv val) (h.const nil))\n      (jump (join nv)))\n", "    (block join ((v val))\n      (= (z b1) (h.null? v))\n      (br z empty full))\n", "    (block empty ()\n      (= (e val) (h.const (i 0)))\n      (ret e))\n", "    (block full ()\n      (= (c1 b1) (h.is (kind fix) y))\n      (br c1 fa fb))\n", "    (block fa () (= (a0 val) (h.const (i 1))) (jump (fj a0)))\n", "    (block fb () (= (b0 val) (h.const (i 2))) (jump (fj b0)))\n", "    (block fj ((k val)) (ret v))))\n")
	pr := xaAirParseStr(src)
	m0 := func() any { if alTruthy(xaAirErrP(pr)) { return nil }; return xaAirOptStFindFn(alTail(pr), "m") }()
	d0 := func() any { if alTruthy(xaAirErrP(pr)) { return nil }; return xaAirOptStFindFn(alTail(pr), "d") }()
	mr := func() any { if (m0 == nil) { return nil }; return xaAirOptStJtDom(m0, "join", "full", "empty", "tail", 100) }()
	dr := func() any { if (d0 == nil) { return nil }; return xaAirOptStJtDom(d0, "join", "full", "empty", "fj", 100) }()
	or1 := func() any { if alTruthy(xaAirErrP(pr)) { return pr }; return xaAirOptHMod(alTail(pr)) }()
	vr := func() any { if alTruthy(xaAirErrP(or1)) { return []any{nil, nil} }; return xaAirVerifyMod(alTail(or1)) }()
	m1 := func() any { if alTruthy(xaAirErrP(or1)) { return nil }; return xaAirOptStFindFn(alTail(or1), "m") }()
	d1 := func() any { if alTruthy(xaAirErrP(or1)) { return nil }; return xaAirOptStFindFn(alTail(or1), "d") }()
	return (pairp(mr) &&
		(alHead(mr) == nil) &&
		pairp(dr) &&
		alEq(alHead(dr), true) &&
		(!(alHead(vr) == nil)) &&
		(!(m1 == nil)) &&
		(!(d1 == nil)) &&
		alEqual(xaAirOptStJumpTarget(m1, "notp"), "join") &&
		alEqual(xaAirOptStJumpTarget(d1, "notp"), "empty"))
}

// Self-test: after jump threading leaves a join with one predecessor, the second fact round folds the type tests on
// its parameter, so AIR-L carries no header load on the now statically known pair for the verifier to reject.
func xaAirOptStRefoldE2eP() any {
	h0 := xaAirLowerStr(
		"opt_refold",
		alCat("(def rf (x) (let ((v (if x nil (cons x x)))) (if (null v) 0 (list (i64-vecp v) (mapp v) (pairp v)))))", " (rf 1)"),
	)
	h1 := func() any { if alTruthy(xaAirErrP(h0)) { return h0 }; return xaAirOptHMod(alTail(h0)) }()
	hv := func() any { if alTruthy(xaAirErrP(h1)) { return []any{nil, nil} }; return xaAirVerifyMod(alTail(h1)) }()
	l0 := func() any { if alTruthy(xaAirErrP(h1)) { return h1 }; return xaAirH2lMod(alTail(h1)) }()
	l1 := func() any { if alTruthy(xaAirErrP(l0)) { return l0 }; return xaAirOptLMod(alTail(l0)) }()
	lv := func() any { if alTruthy(xaAirErrP(l1)) { return []any{nil, nil} }; return xaAirVerifyMod(alTail(l1)) }()
	fn := func() any { if alTruthy(xaAirErrP(h1)) { return nil }; return xaAirOptStFindFn(alTail(h1), "rf") }()
	return ((!(alHead(hv) == nil)) &&
		(!(alHead(lv) == nil)) &&
		(!(fn == nil)) &&
		(xaAirOptStCountOp(fn, "h.is") == 0))
}

// Self-test helper: lowers `src` to AIR-H, optimizes it, and reports whether AIR-H and the optimized AIR-L both
// verify and function `fname` keeps no h.is type test.
func xaAirOptStSrcFoldsP(modName any, src any, fname any) any {
	h0 := xaAirLowerStr(modName, src)
	h1 := func() any { if alTruthy(xaAirErrP(h0)) { return h0 }; return xaAirOptHMod(alTail(h0)) }()
	hv := func() any { if alTruthy(xaAirErrP(h1)) { return []any{nil, nil} }; return xaAirVerifyMod(alTail(h1)) }()
	l0 := func() any { if alTruthy(xaAirErrP(h1)) { return h1 }; return xaAirH2lMod(alTail(h1)) }()
	l1 := func() any { if alTruthy(xaAirErrP(l0)) { return l0 }; return xaAirOptLMod(alTail(l0)) }()
	lv := func() any { if alTruthy(xaAirErrP(l1)) { return []any{nil, nil} }; return xaAirVerifyMod(alTail(l1)) }()
	fn := func() any { if alTruthy(xaAirErrP(h1)) { return nil }; return xaAirOptStFindFn(alTail(h1), fname) }()
	return ((!(alHead(hv) == nil)) &&
		(!(alHead(lv) == nil)) &&
		(!(fn == nil)) &&
		(xaAirOptStCountOp(fn, "h.is") == 0))
}

// Builds stages `i`..`n` of a refold cascade: stage i joins y with (cons v<i-1> z) on (i64-vecp v<i-1>), so its join
// keeps a single live predecessor only once the previous stage's test folds.
func xaAirOptStCascadeLets(i int64, n int64, acc any) any {
	if (i > n) {
		return acc
	} else {
		pv := alCat("v", alStr(alWrap((i - 1))))
		return xaAirOptStCascadeLets(
			alWrap((i + 1)),
			n,
			alCat(acc, " (let ((v", alStr(i), " (if (i64-vecp ", pv, ") y (cons ", pv, " z))))"),
		)
	}
}

// Appends `k` copies of `s` to `acc` (the closing parentheses of a generated cascade).
func xaAirOptStRepeatStr(s any, k int64, acc any) any {
	if (k <= 0) {
		return acc
	} else {
		return xaAirOptStRepeatStr(s, alWrap((k - 1)), alCat(acc, s))
	}
}

// Source of an `n`-stage refold cascade function `casc` (threading the nil edge of v0 starts it).
func xaAirOptStCascadeSrc(n int64) any {
	vn := alCat("v", alStr(n))
	return alCat("(def casc (x y z) (let ((v0 (if x nil (cons x x)))) (if (null v0) 0", xaAirOptStCascadeLets(1, n, ""), " (if (i64-vecp ", vn, ") 1 (if (pairp ", vn, ") (car ", vn, ") 3))", xaAirOptStRepeatStr(")", n, ""), "))) (casc nil 1 2)")
}

// Self-test (rev-2 R21 HIGH-1): joins left with one predecessor in a cascade (the second only once the first one's
// type test folds and its dead arm goes) fold every type test, for the two-stage reproducer and a 24-stage chain, so
// AIR-L verifies instead of rejecting a header load on a statically known pair.
func xaAirOptStRefoldCascadeP() any {
	return alAnd(
		xaAirOptStSrcFoldsP(
			"opt_refold2",
			alCat("(def worker (x y z) (let ((v1 (if x nil (cons x x)))) (if (null v1) 0", " (let ((v2 (if (i64-vecp v1) y (cons v1 z)))) (if (i64-vecp v2) 1 (if (pairp v2) (car v2) 3))))))", " (worker nil 1 2)"),
			"worker",
		),
		func() any {
			return xaAirOptStSrcFoldsP("opt_refold24", xaAirOptStCascadeSrc(24), "casc")
		},
	)
}

// Self-test: one fact pass folds a type test that only a dead edge kept open. Entry's test on the pair `p` folds
// false, so join `j` takes `v` only from `b` and folds its own test in the same pass, the two-block dead arm `a`/`a2`
// included; `j`'s check on `z` is elided to `z` itself, not to b's check result (which does not dominate `j` while
// `a2` still enters it), so the pass output verifies. In `g` the first test stays open and nothing folds.
func xaAirOptStFactsDeadEdgeP() any {
	src := alCat("(air-module dedge\n", "  (func f ((x val) (y val) (z val)) -> (val)\n", "    (attrs (effects read alloc move hp trap))\n", "    (block entry ((x val) (y val) (z val))\n", "      (= (p val) (h.cons x y))\n", "      (= (c1 b1) (h.is (kind i64-vec) p))\n", "      (br c1 a b))\n", "    (block a () (jump a2))\n", "    (block a2 () (jump (j y)))\n", "    (block b ()\n", "      (= (k val) (h.check (kind pair) z))\n", "      (= (q val) (h.cons p k))\n", "      (jump (j q)))\n", "    (block j ((v val))\n", "      (= (k2 val) (h.check (kind pair) z))\n", "      (= (c2 b1) (h.is (kind i64-vec) v))\n", "      (br c2 t2 f2))\n", "    (block t2 () (ret k2))\n", "    (block f2 () (ret v)))\n", "  (func g ((x val) (y val) (z val)) -> (val)\n", "    (attrs (effects read alloc move hp trap))\n", "    (block entry ((x val) (y val) (z val))\n", "      (= (c1 b1) (h.is (kind i64-vec) x))\n", "      (br c1 a b))\n", "    (block a () (jump (j y)))\n", "    (block b ()\n", "      (= (q val) (h.cons x z))\n", "      (jump (j q)))\n", "    (block j ((v val))\n", "      (= (c2 b1) (h.is (kind i64-vec) v))\n", "      (br c2 t2 f2))\n", "    (block t2 () (ret y))\n", "    (block f2 () (ret v))))\n")
	pr := xaAirParseStr(src)
	m0 := func() any { if alTruthy(xaAirErrP(pr)) { return nil }; return alTail(pr) }()
	f0 := func() any { if (m0 == nil) { return nil }; return xaAirOptStFindFn(m0, "f") }()
	g0 := func() any { if (m0 == nil) { return nil }; return xaAirOptStFindFn(m0, "g") }()
	f1 := func() any { if (f0 == nil) { return nil }; return xaAirOptHFacts(f0) }()
	g1 := func() any { if (g0 == nil) { return nil }; return xaAirOptHFacts(g0) }()
	vr := func() any { if ((f1 == nil) || (g1 == nil)) { return []any{nil, nil} }; return xaAirVerifyMod(xaAirMkMod(xaAirModName(m0), xaAirModData(m0), []any{f1, g1}, xaAirModAttrs(m0))) }()
	return ((!(alHead(vr) == nil)) &&
		(xaAirOptStCountOp(f1, "h.is") == 0) &&
		(xaAirOptStCountOp(f1, "h.check") == 1) &&
		(xaAirOptStCountOp(g1, "h.is") == 2))
}

// Self-test: refold repeats its round while one folds a branch. The entry branch on `(h.eq k1 k2)` of two distinct
// constants is left to cfold (the fact pass only folds `cp`), and only the round after that fold sees join `j` with
// one predecessor and folds its test on the pair `p`; a single round left that h.is for the AIR-L verifier.
func xaAirOptStRefoldRepeatP() any {
	src := alCat("(air-module rrep\n", "  (func g ((x val) (y val)) -> (val)\n", "    (attrs (effects read alloc move hp trap))\n", "    (block entry ((x val) (y val))\n", "      (= (p val) (h.cons x y))\n", "      (= (cp b1) (h.is (kind pair) p))\n", "      (= (k1 val) (h.const (i 1)))\n", "      (= (k2 val) (h.const (i 2)))\n", "      (= (c b1) (h.eq k1 k2))\n", "      (br c a b))\n", "    (block a () (jump (j y)))\n", "    (block b () (jump (j p)))\n", "    (block j ((v val))\n", "      (= (c2 b1) (h.is (kind i64-vec) v))\n", "      (br c2 t2 f2))\n", "    (block t2 () (ret y))\n", "    (block f2 () (ret v))))\n")
	pr := xaAirParseStr(src)
	m0 := func() any { if alTruthy(xaAirErrP(pr)) { return nil }; return alTail(pr) }()
	f0 := func() any { if (m0 == nil) { return nil }; return xaAirOptStFindFn(m0, "g") }()
	rf := func() any { if (f0 == nil) { return nil }; return xaAirOptHRefold(xaAirFnBlocks(f0), xaAirFnBlkidx(f0)) }()
	f1 := func() any { if pairp(rf) { return xaAirOptRebuildFn(f0, alHead(rf)) }; return nil }()
	vr := func() any { if (f1 == nil) { return []any{nil, nil} }; return xaAirVerifyMod(xaAirMkMod(xaAirModName(m0), xaAirModData(m0), []any{f1}, xaAirModAttrs(m0))) }()
	return (pairp(rf) &&
		alEq(alTail(rf), true) &&
		(!(alHead(vr) == nil)) &&
		(xaAirOptStCountOp(f1, "h.is") == 0) &&
		(alGet(xaAirFnBlkidx(f1), "a") == nil))
}

// Self-test (rev-2 R21 CRIT-1): a decided edge is not threaded past a join whose other successor is the entry block,
// here the target of a self-TCO jump from the join. The call enters it with no CFG edge, so it dominates the taken
// successor and every use, and threading `notp` to `s` would leave u's use of `v` undominated.
func xaAirOptStJtEntryOtherP() any {
	src := alCat("(air-module ce1\n", "  (func bad_entry ((x val) (y val)) -> (val)\n", "    (attrs (effects read trap div))\n", "    (block entry ((x val) (y val)) (= (c0 b1) (h.is (kind pair) x)) (br c0 isp notp))\n", "    (block isp () (= (hd val) (h.car x)) (jump (join hd)))\n", "    (block notp () (= (nv val) (h.const nil)) (jump (join nv)))\n", "    (block join ((v val)) (= (k val) (h.car v)) (= (z b1) (h.null? v)) (br z s (entry v y)))\n", "    (block s () (= (t0 val) (h.const (i 1))) (jump u))\n", "    (block u () (ret k))))\n")
	pr := xaAirParseStr(src)
	v0 := func() any { if alTruthy(xaAirErrP(pr)) { return []any{nil, nil} }; return xaAirVerifyMod(alTail(pr)) }()
	f0 := func() any { if alTruthy(xaAirErrP(pr)) { return nil }; return xaAirOptStFindFn(alTail(pr), "bad_entry") }()
	dr := func() any { if (f0 == nil) { return nil }; return xaAirOptStJtDom(f0, "join", "entry", "s", "u", 100) }()
	or1 := func() any { if alTruthy(xaAirErrP(pr)) { return pr }; return xaAirOptHMod(alTail(pr)) }()
	v1 := func() any { if alTruthy(xaAirErrP(or1)) { return []any{nil, nil} }; return xaAirVerifyMod(alTail(or1)) }()
	f1 := func() any { if alTruthy(xaAirErrP(or1)) { return nil }; return xaAirOptStFindFn(alTail(or1), "bad_entry") }()
	return ((!(alHead(v0) == nil)) &&
		pairp(dr) &&
		(alHead(dr) == nil) &&
		(!(alHead(v1) == nil)) &&
		(!(f1 == nil)) &&
		alEqual(xaAirOptStJumpTarget(f1, "notp"), "join"))
}

// Converts a self-test boolean assertion into nil on pass or the check's name string on failure.
func xaAirOptStCheck(ok any, name any) any {
	if alTruthy(ok) {
		return nil
	} else {
		return name
	}
}

// Builds the body of an n-block trivial parameter chain to verify path-compressed subst resolution > 64 hops.
func xaAirOptStChainBlks(i any, n any, acc any) any {
	if (i > n) {
		return acc
	} else {
		si := alStr(i)
		sn := alStr(alWrap((i + 1)))
		line := func() any { if (i == n) { return alCat("    (block b", si, " ((p", si, " i64)) (ret p", si, ")))\n") }; return alCat("    (block b", si, " ((p", si, " i64)) (jump (b", sn, " p", si, ")))\n") }()
		return xaAirOptStChainBlks(alWrap((i + 1)), n, alCat(acc, line))
	}
}

// Verifies that a 68-block trivial block-param chain collapses to 1 block and passes AIR verification.
func xaAirOptStLongChainP() any {
	src := alCat("(air-module chain68\n  (func f ((x i64)) -> (i64)\n", "    (block entry ((x i64)) (jump (b1 x)))\n", xaAirOptStChainBlks(1, 68, ""), ")\n")
	pr := xaAirParseStr(src)
	or1 := func() any { if alTruthy(xaAirErrP(pr)) { return pr }; return xaAirOptLMod(alTail(pr)) }()
	vr := func() any { if alTruthy(xaAirErrP(or1)) { return []any{nil, nil} }; return xaAirVerifyMod(alTail(or1)) }()
	fn := func() any { if alTruthy(xaAirErrP(or1)) { return nil }; return xaAirOptStFindFn(alTail(or1), "f") }()
	return ((!(alHead(vr) == nil)) && (!(fn == nil)) && (alLen(xaAirFnBlocks(fn)) == 1))
}

// Exercises M4b static closure dispatch, scalar tail truncation, and dynamic-call fallbacks.
func xaAirOptStCallSpecializationP() any {
	r := xaAirLowerStr(
		"call-test",
		alCat("(def s (x) (+ 1 (funcall (lambda (a) (fx+ a 2)) x)))\n", "(def tt (x) -> any (let ((f (lambda (a) (fx+ a 2)))) (funcall f x)))\n", "(def gg (x) -> i64 (funcall (lambda (a) (fx+ a 2)) x))\n", "(def cap (x) (funcall (lambda (a) (fx+ a x)) 1))\n", "(def bad (x) (funcall (lambda (a) (fx+ a 2)) x x))\n", "(def mv (x) (bind (a b c) (funcall (lambda (a) (values a 2)) x) (list a b c)))\n", "(def keep (x) (let ((f (lambda (a) (fx+ a 2)))) (list (funcall f x) f)))\n"),
	)
	fs := func() any { if alTruthy(xaAirErrP(r)) { return nil }; return xaAirModFuncs(alTail(r)) }()
	f1 := xaAirOptHKnownCloLocal(fs)
	m := xaAirMkMod("call-test", nil, f1, nil)
	s := xaAirOptStFindFn(m, "s")
	tt := xaAirOptStFindFn(m, "tt")
	gg := xaAirOptStFindFn(m, "gg")
	cap_2 := xaAirOptStFindFn(m, "cap")
	bad := xaAirOptStFindFn(m, "bad")
	mv := xaAirOptStFindFn(m, "mv")
	keep := xaAirOptStFindFn(m, "keep")
	return alAnd(
		s,
		func() any {
			return alAnd(
				tt,
				func() any {
					return alAnd(
						gg,
						func() any {
							return alAnd(
								cap_2,
								func() any {
									return alAnd(
										bad,
										func() any {
											return alAnd(
												mv,
												func() any {
													return alAnd(
														keep,
														func() any {
															return ((xaAirOptStCountOp(s, "call") == 1) &&
																(xaAirOptStCountOp(s, "h.clo.new") == 0) &&
																alEqual(xaAirTermOp(xaAirBlkTerm(alVecRef(xaAirFnBlocks(tt), 0))), "tailcall") &&
																(xaAirTermAttrs(xaAirBlkTerm(alVecRef(xaAirFnBlocks(tt), 0))) == nil) &&
																alEqual(xaAirTermAttrs(xaAirBlkTerm(alVecRef(xaAirFnBlocks(gg), 0))), []any{[]any{"ret-guard", "fix"}}) &&
																(xaAirOptStCountOp(cap_2, "h.clo.new") == 1) &&
																(xaAirOptStCountOp(bad, "h.clo.new") == 1) &&
																(xaAirOptStCountOp(mv, "h.clo.new") == 1) &&
																(xaAirOptStCountOp(keep, "h.clo.new") == 1))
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

// Checks that DCE preserves untouched vectors and copies a retained suffix in order after a deletion.
func xaAirOptStDceVectorP() any {
	keep1 := xaAirMkInst(
		[]any{[]any{"v1", "i64"}},
		"l.add",
		[]any{[]any{alSym("imm-i"), 1}, []any{alSym("imm-i"), 2}},
		nil,
		nil,
		nil,
	)
	dead := xaAirMkInst(
		[]any{[]any{"v2", "i64"}},
		"l.add",
		[]any{[]any{alSym("imm-i"), 3}, []any{alSym("imm-i"), 4}},
		nil,
		nil,
		nil,
	)
	keep2 := xaAirMkInst(
		[]any{[]any{"v3", "i64"}},
		"l.add",
		[]any{[]any{alSym("imm-i"), 5}, []any{alSym("imm-i"), 6}},
		nil,
		nil,
		nil,
	)
	keep3 := xaAirMkInst(
		[]any{[]any{"v4", "i64"}},
		"l.add",
		[]any{[]any{alSym("imm-i"), 7}, []any{alSym("imm-i"), 8}},
		nil,
		nil,
		nil,
	)
	insts := []any{keep1, dead, keep2, keep3}
	uses := map[any]any{"v1": 1, "v3": 1, "v4": 1}
	filtered := xaAirOptDceFilterRev(insts, 3, uses, nil, nil)
	kept := xaAirOptDceFilterRev(insts, 3, alPut(uses, "v2", 1), nil, nil)
	return (alEqual(alHead(filtered), []any{keep1, keep2, keep3}) &&
		alEq(alHead(kept), insts) &&
		(nth(2, kept) == nil))
}

// Check every current shortcut member against the authoritative effects/flags, not the optimized path itself.
func xaAirOptStShortcutsP(ops any) any {
	if (ops == nil) {
		return true
	} else {
		op := alHead(ops)
		info := xaAirOpInfo(op)
		pure := xaAirOptDcePureFastP(op)
		return alAnd(
			(!(info == nil)),
			func() any {
				return alAnd(
					xaAirOptGvnNonbarrierFastP(op),
					func() any {
						return alAnd(
							(!(alTruthy(xaAirOptGvnBarrierP(op, []any{alSym("test-metadata")})))),
							func() any {
								return alAnd(
									((!alTruthy(pure)) ||
										((nth(4, info) == 0) && (nth(5, info) == 0) && (!alTruthy(xaAirOptProtectedOpP(op))))),
									func() any {
										return xaAirOptStShortcutsP(alTail(ops))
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

// Ensure shortcut opcodes keep their metadata contracts, including purity for the DCE subset.
func xaAirOptStOpShortcutsP() any {
	return xaAirOptStShortcutsP(
		[]any{
			"h.const",
			"h.car",
			"h.cdr",
			"h.eq",
			"h.fx.add",
			"h.fx.sub",
			"h.fx.mul",
			"h.fx.and",
			"h.fx.or",
			"h.fx.xor",
			"h.fx.shl",
			"h.fx.shr",
			"h.fx.eq",
			"h.fx.lt",
			"h.fx.gt",
			"h.fx.le",
			"h.fx.ge",
			"h.is",
			"h.null?",
			"h.refine",
			"h.str.len",
			"h.str.byte",
			"h.vec.len",
			"h.vec.ref",
			"l.add",
			"l.and",
			"l.add.ovf",
			"l.eq",
			"l.fix.word",
			"l.fadd",
			"l.fsub",
			"l.fmul",
			"l.fdiv",
			"l.fsqrt",
			"l.fma",
			"l.fcmp",
			"l.gt",
			"l.ge",
			"l.load",
			"l.loadx",
			"l.load.imm",
			"l.lt",
			"l.le",
			"l.mul",
			"l.mul.ovf",
			"l.ne",
			"l.neg",
			"l.not",
			"l.or",
			"l.sub",
			"l.sub.ovf",
			"l.shl",
			"l.shr",
			"l.sar",
			"l.select",
			"l.sext",
			"l.tag",
			"l.tc.load",
			"l.ult",
			"l.ule",
			"l.ugt",
			"l.uge",
			"l.val.bits",
			"l.xor",
			"l.zext",
		},
	)
}

// Exercise GVN's own branch fold, not the later jump threader, on both edges and at their merge.
func xaAirOptStGvnPrecomputedComplementP() any {
	lt := "h.fxcmp.lt:vi:x:0"
	ge := "h.fxcmp.ge:vi:x:0"
	av := xaAirOptPmapAdd(
		xaAirOptPmapAdd(xaAirOptPmapEmpty(), lt, []any{"lt", "b1", nil}),
		ge,
		[]any{"ge", "b1", nil},
	)
	state := alCons(av, []any{lt, "taken", "untaken"})
	tests := map[any]any{"lt": lt, "ge": ge}
	term := xaAirMkTerm(
		"br",
		[]any{
			[]any{alSym("var"), "ge"},
			[]any{alSym("blk-ref"), "yes", []any{[]any{alSym("var"), "x"}}},
			[]any{alSym("blk-ref"), "no", []any{[]any{alSym("var"), "y"}}},
		},
		nil,
		nil,
	)
	yes := xaAirOptGvnInEdge(state, "untaken")
	no := xaAirOptGvnInEdge(state, "taken")
	jyes := xaAirOptGvnTerm(term, yes, tests)
	jno := xaAirOptGvnTerm(term, no, tests)
	return (alEqual(xaAirTermOp(jyes), "jump") &&
		alEqual(xaAirTermArgs(jyes), []any{[]any{alSym("blk-ref"), "yes", []any{[]any{alSym("var"), "x"}}}}) &&
		alEqual(xaAirTermOp(jno), "jump") &&
		alEqual(xaAirTermArgs(jno), []any{[]any{alSym("blk-ref"), "no", []any{[]any{alSym("var"), "y"}}}}) &&
		alEq(term, xaAirOptGvnTerm(term, xaAirOptPmapInter(yes, no), tests)))
}

// Verify that two successive fusions keep all three joins' edge values in SSA order.
func xaAirOptStFdChainP() any {
	src := alCat("(air-module fd_chain\n", "  (func f ((test b1) (x i64) (y i64)) -> (i64)\n", "    (block entry ((test b1) (x i64) (y i64)) (br test h1 c1))\n", "    (block h1 () (jump j1 x))\n", "    (block c1 () (jump j1 y))\n", "    (block j1 ((a i64)) (br test h2 c2))\n", "    (block h2 () (= (xh i64) (l.add a x)) (jump j2 xh))\n", "    (block c2 () (= (yc i64) (l.sub a x)) (jump j2 yc))\n", "    (block j2 ((b i64)) (br test h3 c3))\n", "    (block h3 () (= (rh i64) (l.add a b)) (jump j3 rh))\n", "    (block c3 () (= (rc i64) (l.sub a b)) (jump j3 rc))\n", "    (block j3 ((r i64)) (= (s i64) (l.add a b)) (= (v i64) (l.add s r)) (ret v))))")
	pr := xaAirParseStr(src)
	m := func() any { if alTruthy(xaAirErrP(pr)) { return nil }; return alTail(pr) }()
	fn := func() any { if (m == nil) { return nil }; return xaAirOptStFindFn(m, "f") }()
	return alAnd(
		fn,
		func() any {
			return alAnd(
				alHead(xaAirVerifyMod(m)),
				func() any {
					return func() any {
						idx := xaAirFnBlkidx(fn)
						fd := xaAirOptLFuseDiamondsCore(xaAirFnBlocks(fn), idx, nil, nil)
						p := xaAirOptPruneUnreachableCore(alHead(fd), idx)
						f := xaAirOptRebuildFn(fn, nth(0, p))
						j := alGet(xaAirFnBlkidx(f), "j3")
						return alAnd(
							alTail(fd),
							func() any {
								return alAnd(
									(alLen(xaAirFnBlocks(f)) == 4),
									func() any {
										return alAnd(
											(!(j == nil)),
											func() any {
												return alAnd(
													alEqual(xaAirBlkParams(alVecRef(xaAirFnBlocks(f), j)), []any{[]any{"a", "i64", nil}, []any{"b", "i64", nil}, []any{"r", "i64", nil}}),
													func() any {
														return alHead(xaAirVerifyMod(xaAirMkMod("fd_chain", nil, []any{f}, nil)))
													},
												)
											},
										)
									},
								)
							},
						)
					}()
				},
			)
		},
	)
}

// End-to-end optimizer self-test suite verifying AIR-H (facts, check elision, catch isolation, subkinds, cfold,
// inlining/caps), AIR-L (strength reduction, div/rem, tag0, f64 box forwarding, jump threading, coalescing), and H->L.
func xaAirOptSelftest() any {
	hSrc := alCat("(air-module opt_h_test\n", "  (func h_facts ((a val) (b val)) -> (val)\n", "    (attrs (effects alloc trap))\n", "    (block entry ((a val) (b val))\n", "      (= (s val) (h.fx.add a b))\n", "      (= (s2 val) (h.check (kind fix) s))\n", "      (= (c0 b1) (h.is (kind fix) s2))\n", "      (br c0 ok dead))\n", "    (block ok ()\n", "      (= (p val) (h.cons s2 b))\n", "      (= (p2 val) (h.check (kind pair) p))\n", "      (= (np b1) (h.null? p2))\n", "      (br np dead ok2))\n", "    (block ok2 ()\n", "      (= (v val) (h.vec.new s2 b))\n", "      (= (v2 val) (h.check (kind vec) v))\n", "      (ret v2))\n", "    (block dead ()\n", "      (= (z val) (h.const (i 99)))\n", "      (ret z)))\n", "  (func h_refine_no_hoist ((x val)) -> (val)\n", "    (attrs (effects trap))\n", "    (block entry ((x val))\n", "      (= (c0 b1) (h.is (kind pair) x))\n", "      (br c0 then_b else_b))\n", "    (block then_b ()\n", "      (= (xr val) (h.refine x (fact (kind pair))))\n", "      (= (xc val) (h.check (kind pair) xr))\n", "      (ret xc))\n", "    (block else_b ()\n", "      (= (xe val) (h.check (kind pair) x))\n", "      (ret xe)))\n", "  (func h_caret_names ((x val)) -> (val)\n", "    (attrs (effects trap))\n", "    (block entry ((x val))\n", "      (= (^r b1) (h.null? x))\n", "      (= (r val) (h.cdr x))\n", "      (br ^r none some))\n", "    (block none ()\n", "      (= (e val) (h.const (i 0)))\n", "      (ret e))\n", "    (block some () (ret r)))\n", "  (func h_jt_join ((x val)) -> (val)\n", "    (attrs (effects trap))\n", "    (block entry ((x val))\n", "      (= (c0 b1) (h.is (kind pair) x))\n", "      (br c0 isp notp))\n", "    (block isp ()\n", "      (= (hd val) (h.car x))\n", "      (jump (join hd)))\n", "    (block notp ()\n", "      (= (nv val) (h.const nil))\n", "      (jump (join nv)))\n", "    (block join ((v val))\n", "      (= (z b1) (h.null? v))\n", "      (br z empty full))\n", "    (block empty ()\n", "      (= (e val) (h.const (i 0)))\n", "      (ret e))\n", "    (block full () (ret v)))\n", "  (func h_jt_loop ((x val)) -> (val)\n", "    (attrs (effects alloc move hp trap div))\n", "    (block entry ((x val))\n", "      (= (z val) (h.const (i 0)))\n", "      (= (one val) (h.const (i 1)))\n", "      (= (empty val) (h.const nil))\n", "      (= (start b1) (h.eq z z))\n", "      (= (gate b1) (h.null? x))\n", "      (br gate skip (head start empty z)))\n", "    (block skip () (ret z))\n", "    (block head ((prev b1) (v val) (n val))\n", "      (= (next b1) (h.null? v))\n", "      (br prev body (done n)))\n", "    (block body ()\n", "      (= (m val) (h.add n one))\n", "      (jump (head next z m)))\n", "    (block done ((total val)) (ret total)))\n", "  (func h_cc_chain ((x val)) -> (val)\n", "    (attrs (effects trap))\n", "    (block entry ((x val))\n", "      (= (r val) (h.cdr x))\n", "      (= (z b1) (h.null? r))\n", "      (br z none some))\n", "    (block none ()\n", "      (= (e val) (h.const (i 0)))\n", "      (ret e))\n", "    (block some ()\n", "      (= (a val) (h.car x))\n", "      (ret a)))\n", "  (func h_eq_facts ((x val) (y val)) -> (val)\n", "    (attrs (effects alloc trap))\n", "    (block entry ((x val) (y val))\n", "      (= (p val) (h.cons y y))\n", "      (= (e b1) (h.eq x p))\n", "      (br e same diff))\n", "    (block same ()\n", "      (= (a val) (h.car x))\n", "      (ret a))\n", "    (block diff () (ret y)))\n", "  (func h_gvn_diamond ((x val) (f b1)) -> (val val)\n", "    (block entry ((x val) (f b1))\n", "      (= (a val) (h.car x))\n", "      (br f yes no))\n", "    (block yes () (jump join))\n", "    (block no () (jump join))\n", "    (block join ()\n", "      (= (b val) (h.car x))\n", "      (ret a b)))\n", "  (func h_gvn_false ((x val)) -> (b1)\n", "    (block entry ((x val))\n", "      (= (a b1) (h.is (kind pair) x))\n", "      (br a yes no))\n", "    (block yes () (ret a))\n", "    (block no ()\n", "      (= (b b1) (h.is (kind pair) x))\n", "      (ret b)))\n", "  (func h_cfold_wrap ((x val)) -> (val)\n", "    (attrs (effects alloc trap))\n", "    (block entry ((x val))\n", "      (= (hi val) (h.const (i 1152921504606846975)))\n", "      (= (one val) (h.const (i 1)))\n", "      (= (w val) (h.fx.add hi one))\n", "      (= (big val) (h.add hi one))\n", "      (= (c0 b1) (h.fx.lt w one))\n", "      (br c0 yes_b no_b))\n", "    (block yes_b ()\n", "      (= (s val) (h.fx.add w big))\n", "      (ret s))\n", "    (block no_b ()\n", "      (ret big)))\n", "  (func h_catch_keep () -> (val)\n", "    (attrs (effects alloc move hp trap))\n", "    (block entry ()\n", "      (h.catch.enter (blk hnd))\n", "      (= (c b1) (h.eq nil nil))\n", "      (br c ok dead))\n", "    (block ok ()\n", "      (h.catch.exit)\n", "      (= (r val) (h.const (i 7)))\n", "      (ret r))\n", "    (block dead ()\n", "      (h.catch.exit)\n", "      (= (d val) (h.const (i 8)))\n", "      (ret d))\n", "    (block hnd ((hv val)) (attrs handler)\n", "      (ret hv)))\n", "  (func catch_leak ((x val)) -> (val)\n", "    (attrs (effects alloc move hp trap))\n", "    (block entry ((x val))\n", "      (h.catch.enter (blk hnd))\n", "      (= (r val) (call may_throw))\n", "      (= (xf val) (h.check (kind fix) x))\n", "      (h.catch.exit)\n", "      (ret xf))\n", "    (block hnd ((hv val)) (attrs handler)\n", "      (= (x2 val) (h.check (kind fix) x))\n", "      (ret x2)))\n", "  (func vec_subkind ((s val)) -> (b1)\n", "    (attrs (effects trap))\n", "    (block entry ((s val))\n", "      (= (v val) (h.check (kind vec) s))\n", "      (= (is_rf b1) (h.is (kind raw-f64-struct) v))\n", "      (ret is_rf)))\n", "  (func h_eq_t_sym () -> (b1 b1)\n", "    (block entry ()\n", "      (= (ct val) (h.const t))\n", "      (= (cst val) (h.const (sym t)))\n", "      (= (e1 b1) (h.eq ct cst))\n", "      (= (cfoo_u val) (h.const (sym FOO)))\n", "      (= (cfoo_l val) (h.const (sym foo)))\n", "      (= (e2 b1) (h.eq cfoo_u cfoo_l))\n", "      (ret e1 e2)))\n", "  (func h_inl_leaf ((x val)) -> (val)\n", "    (attrs (effects alloc trap))\n", "    (block entry ((x val))\n", "      (= (c1 val) (h.const (i 1)))\n", "      (= (r val) (h.fx.add x c1))\n", "      (ret r)))\n", "  (func h_inl_ret_nil ((x val)) -> (val)\n", "    (block entry ((x val))\n", "      (ret nil)))\n", "  (func h_inl_noinline ((x val)) -> (val)\n", "    (attrs noinline)\n", "    (block entry ((x val))\n", "      (ret x)))\n", "  (func h_inl_cap_io ((x val)) -> (val)\n", "    (attrs (caps io))\n", "    (block entry ((x val))\n", "      (ret x)))\n", "  (func h_inl_2blk ((x val)) -> (val)\n", "    (block entry ((x val))\n", "      (jump (done x)))\n", "    (block done ((y val))\n", "      (ret y)))\n", "  (func h_inl_diamond ((x val)) -> (val)\n", "    (block entry ((x val))\n", "      (= (c b1) (h.null? x))\n", "      (br c tb fb))\n", "    (block tb ()\n", "      (= (t0 val) (h.const (i 10)))\n", "      (jump (join t0)))\n", "    (block fb ()\n", "      (= (f0 val) (h.const (i 20)))\n", "      (jump (join f0)))\n", "    (block join ((res val))\n", "      (ret res)))\n", "  (func h_inl_loop ((x val)) -> (val)\n", "    (block entry ((x val))\n", "      (jump (hdr x)))\n", "    (block hdr ((v val))\n", "      (= (c b1) (h.null? v))\n", "      (br c done hdr_loop))\n", "    (block hdr_loop ()\n", "      (jump (hdr v)))\n", "    (block done ()\n", "      (ret x)))\n", "  (func h_inl_mv ((x val)) -> (val val)\n", "    (block entry ((x val))\n", "      (jump (done x)))\n", "    (block done ((y val))\n", "      (ret y x)))\n", "  (func h_inl_caller ((a val) (b val)) -> (val val)\n", "    (attrs (effects read write alloc move hp trap) (caps))\n", "    (block entry ((a val) (b val))\n", "      (= (r1 val) (call (sym h_inl_leaf) a))\n", "      (= (r2 val) (call (sym h_inl_ret_nil) nil))\n", "      (= (r3 val) (call (sym h_inl_noinline) r1))\n", "      (= (r4 val) (call (sym h_inl_2blk) r2))\n", "      (= (r5 val) (call (sym h_inl_diamond) r4))\n", "      (= (r6 val) (h.cons r3 r5))\n", "      (ret r6 r1)))\n", "  (func h_inl_rej_multi ((x val)) -> (val val)\n", "    (attrs (effects read write alloc move hp trap div))\n", "    (block entry ((x val))\n", "      (= (a val) (call (sym h_inl_loop) x))\n", "      (= ((b val) (c val)) (call (sym h_inl_mv) a))\n", "      (ret b c)))\n", "  (func h_fxshr_add_fix ((x val)) -> (val val)\n", "    (attrs (effects trap))\n", "    (block entry ((x val))\n", "      (= (xf val) (h.check (kind fix) x))\n", "      (= (k1 val) (h.const (i 1)))\n", "      (= (sh val) (h.fx.shr xf k1))\n", "      (= (c1 val) (h.const (i 10)))\n", "      (= (c5 val) (h.const (i 5)))\n", "      (= (s1 val) (h.add sh c1))\n", "      (= (s2 val) (h.sub c5 sh))\n", "      (= (c2 val) (h.check (kind fix) s1))\n", "      (= (c3 val) (h.check (kind fix) s2))\n", "      (ret c2 c3)))\n", "  (func h_inl_self ((n val)) -> (val)\n", "    (attrs (effects read write alloc move hp trap div))\n", "    (block entry ((n val))\n", "      (= (r val) (call (sym h_inl_self) n))\n", "      (ret r)))\n", "  (func h_inl_cap_ok ((a val)) -> (val)\n", "    (attrs (effects trap) (caps io))\n", "    (block entry ((a val))\n", "      (= (r val) (call (sym h_inl_cap_io) a))\n", "      (ret r)))\n", "  (func h_rt_facts ((a val) (b val)) -> (val val val val val)\n", "    (attrs (effects read write alloc move hp trap div sync))\n", "    (block entry ((a val) (b val))\n", "      (= (f val) (call.rt (sym rt_b_f64_add) a b))\n", "      (= (fc val) (h.check (kind f64) f))\n", "      (= (s val) (call.rt (sym rt_b_f64_to_str) fc))\n", "      (= (sc val) (h.check (kind string) s))\n", "      (= (n val) (call.rt (sym rt_b_string_length) sc))\n", "      (= (nc val) (h.check (kind fix) n))\n", "      (= (m val) (call.rt (sym rt_b_make_map)))\n", "      (= (mc val) (h.check (kind map) m))\n", "      (= (y val) (call.rt (sym rt_b_sym) sc))\n", "      (= (yc val) (h.check (kind symbol) y))\n", "      (ret fc sc nc mc yc))))\n")
	hp := xaAirParseStr(hSrc)
	hr := func() any { if alTruthy(xaAirErrP(hp)) { return hp }; return xaAirOptHMod(alTail(hp)) }()
	hmod := func() any { if alTruthy(xaAirErrP(hr)) { return nil }; return alTail(hr) }()
	hver := func() any { if (hmod == nil) { return []any{nil, []any{"parse/opt error"}} }; return xaAirVerifyMod(hmod) }()
	fnHf := func() any { if (hmod == nil) { return nil }; return xaAirOptStFindFn(hmod, "h_facts") }()
	fnHn := func() any { if (hmod == nil) { return nil }; return xaAirOptStFindFn(hmod, "h_refine_no_hoist") }()
	fnHc := func() any { if (hmod == nil) { return nil }; return xaAirOptStFindFn(hmod, "h_cfold_wrap") }()
	fnHk := func() any { if (hmod == nil) { return nil }; return xaAirOptStFindFn(hmod, "h_catch_keep") }()
	fnCl := func() any { if (hmod == nil) { return nil }; return xaAirOptStFindFn(hmod, "catch_leak") }()
	fnVs := func() any { if (hmod == nil) { return nil }; return xaAirOptStFindFn(hmod, "vec_subkind") }()
	fnEq := func() any { if (hmod == nil) { return nil }; return xaAirOptStFindFn(hmod, "h_eq_t_sym") }()
	fnInlc := func() any { if (hmod == nil) { return nil }; return xaAirOptStFindFn(hmod, "h_inl_caller") }()
	fnInls := func() any { if (hmod == nil) { return nil }; return xaAirOptStFindFn(hmod, "h_inl_self") }()
	fnInlio := func() any { if (hmod == nil) { return nil }; return xaAirOptStFindFn(hmod, "h_inl_cap_ok") }()
	fnInlrj := func() any { if (hmod == nil) { return nil }; return xaAirOptStFindFn(hmod, "h_inl_rej_multi") }()
	fnFxshr := func() any { if (hmod == nil) { return nil }; return xaAirOptStFindFn(hmod, "h_fxshr_add_fix") }()
	fnRtf := func() any { if (hmod == nil) { return nil }; return xaAirOptStFindFn(hmod, "h_rt_facts") }()
	clHndInsts := func() any { if ((!(fnCl == nil)) && (alLen(xaAirFnBlocks(fnCl)) >= 2)) { return xaAirBlkInsts(alVecRef(xaAirFnBlocks(fnCl), 1)) }; return nil }()
	clHndChkKept := ((!(clHndInsts == nil)) &&
		(xaAirOptStCountOpInsts(clHndInsts, 0, alLen(clHndInsts), "h.check", 0) == 1))
	eqInsts := func() any { if ((!(fnEq == nil)) && (alLen(xaAirFnBlocks(fnEq)) >= 1)) { return xaAirBlkInsts(alVecRef(xaAirFnBlocks(fnEq), 0)) }; return nil }()
	refinedFlist := []any{[]any{"kind", "vec"}, []any{"kind", "raw-f64-struct"}}
	fxInst := func() any { if (fnHf == nil) { return nil }; return xaAirOptStFindInst(fnHf, "h.fx.add") }()
	consInst := func() any { if (fnHf == nil) { return nil }; return xaAirOptStFindInst(fnHf, "h.cons") }()
	vecInst := func() any { if (fnHf == nil) { return nil }; return xaAirOptStFindInst(fnHf, "h.vec.new") }()
	lSrc := alCat("(air-module opt_l_test\n", "  (func l_sr_tag0 ((x i64) (fv val fix)) -> (val val i64)\n", "    (attrs (effects trap))\n", "    (block entry ((x i64) (fv val fix))\n", "      (= (w0 i64) (l.val.bits fv))\n", "      (= (w1 i64) (l.mul x (i 8)))\n", "      (= (w2 i64) (l.add w0 w1))\n", "      (= (w3 i64) (l.add w2 (i 0)))\n", "      (= (fx0 val) (l.fix.word w3))\n", "      (= (rt1 i64) (l.val.bits fx0))\n", "      (= (rt2 val) (l.fix.word w0))\n", "      (= (dead i64) (l.add (i 10) (i 20)))\n", "      (= (cmp b1) (l.lt (i 3) (i 5)))\n", "      (br cmp pt deadb))\n", "    (block pt ()\n", "      (jump (done fx0 rt2 rt1)))\n", "    (block deadb ()\n", "      (= (z i64) (l.sdiv x (i 0)))\n", "      (ret fv fv x))\n", "    (block done ((r0 val) (r1 val) (r2 i64))\n", "      (ret r0 r1 r2)))\n", "  (func l_coalesce_ok ((a val) (b val) (c val)) -> (val)\n", "    (attrs (effects alloc move hp))\n", "    (block entry ((a val) (b val) (c val))\n", "      (= (p1 ptr) (l.alloc (i 24) (i 6152)))\n", "      (l.store (type val) p1 (i 8) a)\n", "      (l.store (type val) p1 (i 16) b)\n", "      (= (v1 val) (l.tag p1 (i 1)))\n", "      (= (p2 ptr) (l.alloc (i 24) (i 6152)))\n", "      (l.store (type val) p2 (i 8) v1)\n", "      (l.store (type val) p2 (i 16) c)\n", "      (= (v2 val) (l.tag p2 (i 1)))\n", "      (ret v2)))\n", "  (func l_coalesce_barrier ((a val) (b val) (d i64) (d2 i64)) -> (val)\n", "    (attrs (effects alloc move hp trap))\n", "    (block entry ((a val) (b val) (d i64) (d2 i64))\n", "      (= (p1 ptr) (l.alloc (i 24) (i 6152)))\n", "      (l.store (type val) p1 (i 8) a)\n", "      (l.store (type val) p1 (i 16) b)\n", "      (= (v1 val) (l.tag p1 (i 1)))\n", "      (= (q i64) (l.sdiv d d2))\n", "      (= (p2 ptr) (l.alloc (i 24) (i 6152)))\n", "      (l.store (type val) p2 (i 8) v1)\n", "      (l.store (type val) p2 (i 16) b)\n", "      (= (v2 val) (l.tag p2 (i 1)))\n", "      (ret v2)))\n", "  (func l_valbits_const ((x i64)) -> (i64)\n", "    (block entry ((x i64))\n", "      (= (c8 val) (h.const (i 8)))\n", "      (= (w8 i64) (l.val.bits c8))\n", "      (= (m i64) (l.mul x w8))\n", "      (= (c0 val) (h.const (i 0)))\n", "      (= (w0 i64) (l.val.bits c0))\n", "      (= (r i64) (l.add m w0))\n", "      (= (cn val) (h.const nil))\n", "      (= (wn i64) (l.val.bits cn))\n", "      (= (rn b1) (l.eq wn (i 7)))\n", "      (br rn then_b else_b))\n", "    (block then_b ()\n", "      (ret r))\n", "    (block else_b ()\n", "      (ret x)))\n", "  (func l_udivrem_sr ((x i64) (y i32)) -> (i64 i64 i64 i64 i64 i32)\n", "    (attrs (effects trap))\n", "    (block entry ((x i64) (y i32))\n", "      (= (q8 i64) (l.udiv x (i 8)))\n", "      (= (r8 i64) (l.urem x (i 8)))\n", "      (= (q3 i64) (l.udiv x (i 3)))\n", "      (= (r7 i64) (l.urem x (i 7)))\n", "      (= (q0 i64) (l.udiv x (i 0)))\n", "      (= (q32 i32) (l.udiv y (i 3)))\n", "      (ret q8 r8 q3 r7 q0 q32)))\n", "  (func l_cbr_select ((a f64) (b f64) (flag b1)) -> (i64)\n", "    (block entry ((a f64) (b f64) (flag b1))\n", "      (br flag fast slow))\n", "    (block fast ()\n", "      (= (c b1) (l.fcmp (sym ogt) a b))\n", "      (= (vt val) (h.const t))\n", "      (= (vn val) (h.const nil))\n", "      (= (s val) (l.select c vt vn))\n", "      (jump (join s)))\n", "    (block slow ()\n", "      (= (k b1) (l.fcmp (sym olt) a b))\n", "      (= (vt2 val) (h.const t))\n", "      (= (vn2 val) (h.const nil))\n", "      (= (sv val) (l.select k vt2 vn2))\n", "      (jump (join sv)))\n", "    (block join ((r0 val))\n", "      (= (bits i64) (l.val.bits r0))\n", "      (= (is_nil b1) (l.eq bits (i 7)))\n", "      (br is_nil f_blk t_blk))\n", "    (block t_blk ()\n", "      (ret (i 1)))\n", "    (block f_blk ()\n", "      (ret (i 0))))\n", "  (func l_cbr_keep_multi ((a f64) (b f64)) -> (val)\n", "    (block entry ((a f64) (b f64))\n", "      (= (c b1) (l.fcmp (sym ogt) a b))\n", "      (= (vt val) (h.const t))\n", "      (= (vn val) (h.const nil))\n", "      (= (s val) (l.select c vt vn))\n", "      (jump (join s)))\n", "    (block join ((r0 val))\n", "      (= (bits i64) (l.val.bits r0))\n", "      (= (is_nil b1) (l.eq bits (i 7)))\n", "      (br is_nil f_blk t_blk))\n", "    (block t_blk ()\n", "      (ret r0))\n", "    (block f_blk ()\n", "      (ret r0)))\n", "  (func l_tag_valbits_and7 () -> (i64)\n", "    (attrs (effects alloc move hp))\n", "    (block entry ()\n", "      (= (p ptr) (l.alloc (i 16) (i 4312)))\n", "      (= (v val) (l.tag p (i 5)))\n", "      (= (b i64) (l.val.bits v))\n", "      (= (tg i64) (l.and b (i 7)))\n", "      (= (c b1) (l.eq tg (i 5)))\n", "      (br c ok bad))\n", "    (block ok ()\n", "      (ret tg))\n", "    (block bad ()\n", "      (ret (i 0))))\n", "  (func l_f64_box_fwd ((x f64)) -> (f64)\n", "    (attrs (effects read write alloc move hp))\n", "    (block entry ((x f64))\n", "      (= (p ptr) (l.alloc (i 16) (i 4312)))\n", "      (l.store (type f64) p (i 8) x)\n", "      (= (v val) (l.tag p (i 5)))\n", "      (= (y f64) (l.load (type f64) v (i 3)))\n", "      (= (z f64) (l.fadd y x))\n", "      (ret z)))\n", "  (func l_f64_box_barrier ((x f64) (k i64)) -> (f64 val)\n", "    (attrs (effects read write alloc move hp))\n", "    (block entry ((x f64) (k i64))\n", "      (= (p ptr) (l.alloc (i 16) (i 4312)))\n", "      (l.store (type f64) p (i 8) x)\n", "      (= (v val) (l.tag p (i 5)))\n", "      (= (p2 ptr) (l.alloc (i 16) (i 4312)))\n", "      (l.store (type i64) p2 (i 8) k)\n", "      (= (v2 val) (l.tag p2 (i 5)))\n", "      (= (y f64) (l.load (type f64) v (i 3)))\n", "      (ret y v2)))\n", "  (func l_sar_shl_61 ((b8 i8) (u i64)) -> (i64 i64)\n", "    (block entry ((b8 i8) (u i64))\n", "      (= (z i64) (l.zext (type i64) b8))\n", "      (= (s1 i64) (l.shl z (i 3)))\n", "      (= (r1 i64) (l.sar s1 (i 3)))\n", "      (= (s2 i64) (l.shl u (i 3)))\n", "      (= (r2 i64) (l.sar s2 (i 3)))\n", "      (ret r1 r2)))\n", "  (func l_masked_shifts ((x i64) (n i64) (w i32)) -> (i64 i32 i64)\n", "    (block entry ((x i64) (n i64) (w i32))\n", "      (= (m i64) (l.and (i 63) n))\n", "      (jump (shift)))\n", "    (block shift ()\n", "      (= (a i64) (l.shr x m))\n", "      (= (b i32) (l.sar w m))\n", "      (ret a b m)))\n", "  (func l_sdivrem_sr ((x i64) (fv val fix)) -> (i64 i64 i64 i64 i64 i64)\n", "    (attrs (effects trap))\n", "    (block entry ((x i64) (fv val fix))\n", "      (= (q2 i64) (l.sdiv x (i 2)))\n", "      (= (r4 i64) (l.srem x (i 4)))\n", "      (= (q3 i64) (l.sdiv x (i 3)))\n", "      (= (r7 i64) (l.srem x (i 7)))\n", "      (= (q1b i64) (l.sdiv x (i 1000000007)))\n", "      (= (wb i64) (l.val.bits fv))\n", "      (= (tg0 i64) (l.and wb (i 7)))\n", "      (ret q2 r4 q3 r7 q1b tg0)))\n", "  (func l_add_sub_reassoc ((x i64)) -> (i64 i64 i64 i64)\n", "    (block entry ((x i64))\n", "      (= (a1 i64) (l.add x (i 8)))\n", "      (= (a2 i64) (l.add a1 (i 16)))\n", "      (= (b1 i64) (l.add x (i 10)))\n", "      (= (b2 i64) (l.sub b1 (i 10)))\n", "      (= (c1 i64) (l.add x (i 5)))\n", "      (= (c2 i64) (l.sub c1 (i 12)))\n", "      (= (d1 i64) (l.add x (i 2000000000)))\n", "      (= (d2 i64) (l.add d1 (i 2000000000)))\n", "      (ret a2 b2 c2 d2)))\n", "  (func l_gvn_guard ((x i64) (n i64)) -> (i64)\n", "    (block entry ((x i64) (n i64))\n", "      (= (a b1) (l.ult x n))\n", "      (br a yes no))\n", "    (block yes ()\n", "      (= (yt b1) (l.ult x n))\n", "      (br yt (out (i 1)) wrong))\n", "    (block no ()\n", "      (= (nt b1) (l.ult x n))\n", "      (br nt wrong (out (i 2))))\n", "    (block wrong () (ret (i 3)))\n", "    (block out ((v i64)) (ret v)))\n", "  (func l_gvn_valload ((v val)) -> (i64 i64)\n", "    (block entry ((v val))\n", "      (= (a i64) (l.load (type i64) v (i -5)))\n", "      (= (b i64) (l.load (type i64) v (i -5)))\n", "      (ret a b)))\n", "  (func l_jt_noparam ((x i64)) -> (i64)\n", "    (block entry ((x i64))\n", "      (= (c b1) (l.eq x (i 7)))\n", "      (br c pa j))\n", "    (block pa ()\n", "      (= (y i64) (l.add x (i 1)))\n", "      (= (e b1) (l.eq y (i 9)))\n", "      (br e out j))\n", "    (block out () (ret y))\n", "    (block j ()\n", "      (= (d b1) (l.eq x (i 7)))\n", "      (br d yes no))\n", "    (block yes () (ret (i 1)))\n", "    (block no () (ret (i 2))))\n", "  (func l_gvn_store ((p ptr)) -> (i64 i64)\n", "    (block entry ((p ptr))\n", "      (= (a i64) (l.load (type i64) p (i 0)))\n", "      (l.store (type i64) p (i 0) (i 42))\n", "      (= (b i64) (l.load (type i64) p (i 0)))\n", "      (ret a b)))\n", "  (func l_gvn_safepoint ((v val) (flag b1)) -> (i64 i64)\n", "    (block entry ((v val) (flag b1))\n", "      (= (a i64) (l.val.bits v))\n", "      (br flag call_arm join))\n", "    (block call_arm ()\n", "      (= (w val) (call.rt (sym rt_b_cons) v v))\n", "      (jump join))\n", "    (block join ()\n", "      (= (b i64) (l.val.bits v))\n", "      (ret a b)))\n", "  (func l_gvn_immutable ((v val (immutable))) -> (i64 i64)\n", "    (block entry ((v val (immutable)))\n", "      (= (a i64) (l.load.imm (type i64) v (i 0)))\n", "      (= (b i64) (l.load.imm (type i64) v (i 0)))\n", "      (ret a b)))\n", "  (func l_zext_cmp ((f b1)) -> (b1)\n", "    (block entry ((f b1))\n", "      (= (w i64) (l.zext (type i64) f))\n", "      (= (p b1) (l.eq (i 1) w))\n", "      (ret p)))\n", "  (func l_tag_cse_spred ((v val) (flag b1)) -> (i64 i64)\n", "    (block entry ((v val) (flag b1))\n", "      (= (b0 i64) (l.val.bits v))\n", "      (= (t0 i64) (l.and b0 (i 7)))\n", "      (br flag single_p other_p))\n", "    (block single_p ()\n", "      (= (b1 i64) (l.val.bits v))\n", "      (= (t1 i64) (l.and b1 (i 7)))\n", "      (jump (join t1)))\n", "    (block other_p ()\n", "      (jump (join t0)))\n", "    (block join ((jv i64))\n", "      (= (b2 i64) (l.val.bits v))\n", "      (ret jv b2)))\n", "  (func l_inv_bparam ((x val) (n i64)) -> (val i64)\n", "    (block entry ((x val) (n i64))\n", "      (jump (hdr x n)))\n", "    (block hdr ((px val) (pn i64)) (attrs loop-header)\n", "      (= (c b1) (l.gt pn (i 0)))\n", "      (br c body done))\n", "    (block body ()\n", "      (= (n1 i64) (l.sub pn (i 1)))\n", "      (jump (hdr px n1)))\n", "    (block done ()\n", "      (ret px pn)))\n", "  (func l_merge_chain ((x i64)) -> (i64)\n", "    (block entry ((x i64))\n", "      (= (a i64) (l.add x (i 1)))\n", "      (jump (b1 a)))\n", "    (block b1 ((p1 i64))\n", "      (= (b i64) (l.add p1 (i 2)))\n", "      (jump (b2 b)))\n", "    (block b2 ((p2 i64))\n", "      (ret p2)))\n", "  (func l_merge_cold_split ((x i64) (f b1)) -> (i64)\n", "    (block entry ((x i64) (f b1))\n", "      (br f hot_b cold_pre))\n", "    (block hot_b ()\n", "      (jump cold_dst))\n", "    (block cold_pre ()\n", "      (ret x))\n", "    (block cold_dst () (attrs cold)\n", "      (ret (i 0))))\n", "  (func l_sc_imm_keep ((x val (immutable)) (v val)) -> (val)\n", "    (attrs (effects write) (caps))\n", "    (block entry ((x val (immutable)) (v val))\n", "      (jump (b1 x)))\n", "    (block b1 ((p val))\n", "      (l.store.wb p (i 8) v)\n", "      (ret p)))\n", "  (func l_sc_const_keep ((v val)) -> (val)\n", "    (attrs (effects write) (caps))\n", "    (block entry ((v val))\n", "      (= (c val) (h.const (i 0)))\n", "      (jump (b1 c)))\n", "    (block b1 ((p val))\n", "      (l.store.wb p (i 8) v)\n", "      (ret p)))\n", "  (func l_sc_hrefine_keep ((x val)) -> (val i64)\n", "    (attrs (effects) (caps))\n", "    (block entry ((x val))\n", "      (= (k i64) (l.val.bits x))\n", "      (jump b1))\n", "    (block b1 ()\n", "      (= (rx val) (h.refine x (fact fix)))\n", "      (ret rx k)))\n", "  (func l_sc_hcase_keep ((x val) (a i64) (b i64)) -> (i64)\n", "    (attrs (effects trap) (caps))\n", "    (block entry ((x val) (a i64) (b i64))\n", "      (h.case x (((i 1) (t1 b))) (default (t1 b)))\n", "      (jump (t1 a)))\n", "    (block t1 ((p i64))\n", "      (ret p)))\n", "  (func l_sc_lenof_rename ((x val) (base ptr)) -> (i64)\n", "    (attrs (effects read) (caps))\n", "    (block entry ((x val) (base ptr))\n", "      (jump (b1 x)))\n", "    (block b1 ((p val))\n", "      (= (n i64) (l.load (type i64) base (i 0)) (facts (len-of p)))\n", "      (ret n)))\n", "  (func l_sc_atomic_tag ((x val)) -> (i64)\n", "    (attrs (effects read sync) (caps))\n", "    (block entry ((x val))\n", "      (jump (b1 x)))\n", "    (block b1 ((p val (tag 1)))\n", "      (= (v i64) (l.load.acq (type i64) p (i 7)))\n", "      (ret v)))\n", "  (func l_sc_atomic_kind ((x val)) -> (i64)\n", "    (attrs (effects read sync) (caps))\n", "    (block entry ((x val))\n", "      (jump (b1 x)))\n", "    (block b1 ((p val (kind pair)))\n", "      (= (v i64) (l.load.acq (type i64) p (i 7)))\n", "      (ret v))))\n")
	lp := xaAirParseStr(lSrc)
	lr := func() any { if alTruthy(xaAirErrP(lp)) { return lp }; return xaAirOptLMod(alTail(lp)) }()
	lmod := func() any { if alTruthy(xaAirErrP(lr)) { return nil }; return alTail(lr) }()
	lver := func() any { if (lmod == nil) { return []any{nil, []any{"parse/opt error"}} }; return xaAirVerifyMod(lmod) }()
	fnLs := func() any { if (lmod == nil) { return nil }; return xaAirOptStFindFn(lmod, "l_sr_tag0") }()
	fnLc := func() any { if (lmod == nil) { return nil }; return xaAirOptStFindFn(lmod, "l_coalesce_ok") }()
	fnLb := func() any { if (lmod == nil) { return nil }; return xaAirOptStFindFn(lmod, "l_coalesce_barrier") }()
	fnLvc := func() any { if (lmod == nil) { return nil }; return xaAirOptStFindFn(lmod, "l_valbits_const") }()
	fnLud := func() any { if (lmod == nil) { return nil }; return xaAirOptStFindFn(lmod, "l_udivrem_sr") }()
	fnCbr := func() any { if (lmod == nil) { return nil }; return xaAirOptStFindFn(lmod, "l_cbr_select") }()
	fnCbk := func() any { if (lmod == nil) { return nil }; return xaAirOptStFindFn(lmod, "l_cbr_keep_multi") }()
	fnLtg := func() any { if (lmod == nil) { return nil }; return xaAirOptStFindFn(lmod, "l_tag_valbits_and7") }()
	fnLff := func() any { if (lmod == nil) { return nil }; return xaAirOptStFindFn(lmod, "l_f64_box_fwd") }()
	fnLfb := func() any { if (lmod == nil) { return nil }; return xaAirOptStFindFn(lmod, "l_f64_box_barrier") }()
	fnLss := func() any { if (lmod == nil) { return nil }; return xaAirOptStFindFn(lmod, "l_sar_shl_61") }()
	fnLsd := func() any { if (lmod == nil) { return nil }; return xaAirOptStFindFn(lmod, "l_sdivrem_sr") }()
	fnLms := func() any { if (lmod == nil) { return nil }; return xaAirOptStFindFn(lmod, "l_masked_shifts") }()
	fnLas := func() any { if (lmod == nil) { return nil }; return xaAirOptStFindFn(lmod, "l_add_sub_reassoc") }()
	fnLtc := func() any { if (lmod == nil) { return nil }; return xaAirOptStFindFn(lmod, "l_tag_cse_spred") }()
	fnGvh := func() any { if (hmod == nil) { return nil }; return xaAirOptStFindFn(hmod, "h_gvn_diamond") }()
	fnGvf := func() any { if (hmod == nil) { return nil }; return xaAirOptStFindFn(hmod, "h_gvn_false") }()
	fnGvg := func() any { if (lmod == nil) { return nil }; return xaAirOptStFindFn(lmod, "l_gvn_guard") }()
	fnGvs := func() any { if (lmod == nil) { return nil }; return xaAirOptStFindFn(lmod, "l_gvn_store") }()
	fnGva := func() any { if (lmod == nil) { return nil }; return xaAirOptStFindFn(lmod, "l_gvn_safepoint") }()
	fnGvi := func() any { if (lmod == nil) { return nil }; return xaAirOptStFindFn(lmod, "l_gvn_immutable") }()
	fnJtj := func() any { if (hmod == nil) { return nil }; return xaAirOptStFindFn(hmod, "h_jt_join") }()
	fnJtloop := func() any { if (hmod == nil) { return nil }; return xaAirOptStFindFn(hmod, "h_jt_loop") }()
	fnCrt := func() any { if (hmod == nil) { return nil }; return xaAirOptStFindFn(hmod, "h_caret_names") }()
	fnCcc := func() any { if (hmod == nil) { return nil }; return xaAirOptStFindFn(hmod, "h_cc_chain") }()
	fnEqf := func() any { if (hmod == nil) { return nil }; return xaAirOptStFindFn(hmod, "h_eq_facts") }()
	fnGvv := func() any { if (lmod == nil) { return nil }; return xaAirOptStFindFn(lmod, "l_gvn_valload") }()
	fnJtl := func() any { if (lmod == nil) { return nil }; return xaAirOptStFindFn(lmod, "l_jt_noparam") }()
	fnZb := func() any { if (lmod == nil) { return nil }; return xaAirOptStFindFn(lmod, "l_zext_cmp") }()
	fnInvp := func() any { if (lmod == nil) { return nil }; return xaAirOptStFindFn(lmod, "l_inv_bparam") }()
	fnMch := func() any { if (lmod == nil) { return nil }; return xaAirOptStFindFn(lmod, "l_merge_chain") }()
	fnMcs := func() any { if (lmod == nil) { return nil }; return xaAirOptStFindFn(lmod, "l_merge_cold_split") }()
	fnLenof := func() any { if (lmod == nil) { return nil }; return xaAirOptStFindFn(lmod, "l_sc_lenof_rename") }()
	lenofLd := func() any { if (fnLenof == nil) { return nil }; return xaAirOptStFindInst(fnLenof, "l.load") }()
	shlLvc := func() any { if (fnLvc == nil) { return nil }; return xaAirOptStFindInst(fnLvc, "l.shl") }()
	e2eSrc := "(def sum2 ((x fixnum)) (+ (fx+ x 10) 0)) (sum2 32)"
	e2eH0 := xaAirLowerStr("opt_e2e", e2eSrc)
	e2eH1 := func() any { if alTruthy(xaAirErrP(e2eH0)) { return e2eH0 }; return xaAirOptHMod(alTail(e2eH0)) }()
	e2eHv := func() any { if alTruthy(xaAirErrP(e2eH1)) { return []any{nil, nil} }; return xaAirVerifyMod(alTail(e2eH1)) }()
	e2eL0 := func() any { if alTruthy(xaAirErrP(e2eH1)) { return e2eH1 }; return xaAirH2lMod(alTail(e2eH1)) }()
	e2eL1 := func() any { if alTruthy(xaAirErrP(e2eL0)) { return e2eL0 }; return xaAirOptLMod(alTail(e2eL0)) }()
	e2eLv := func() any { if alTruthy(xaAirErrP(e2eL1)) { return []any{nil, nil} }; return xaAirVerifyMod(alTail(e2eL1)) }()
	fnSum2 := func() any { if alTruthy(xaAirErrP(e2eL1)) { return nil }; return xaAirOptStFindFn(alTail(e2eL1), "sum2") }()
	capSrc := alCat("(air-module cap_rej_test\n", "  (func cap_callee ((x val)) -> (val)\n", "    (attrs (caps io))\n", "    (block entry ((x val))\n", "      (ret x)))\n", "  (func cap_caller ((a val)) -> (val)\n", "    (attrs (effects trap) (caps))\n", "    (block entry ((a val))\n", "      (= (r val) (call (sym cap_callee) a))\n", "      (ret r))))\n")
	capP := xaAirParseStr(capSrc)
	capO := func() any { if alTruthy(xaAirErrP(capP)) { return capP }; return xaAirOptHMod(alTail(capP)) }()
	fnCapRej := func() any { if alTruthy(xaAirErrP(capO)) { return nil }; return xaAirOptStFindFn(alTail(capO), "cap_caller") }()
	effSrc := alCat("(air-module unpriv_eff_test\n", "  (func f ((a val) (b val)) -> (val)\n", "    (attrs (effects read write alloc move hp trap div) (caps))\n", "    (block entry ((a val) (b val))\n", "      (= (p val) (call.rt (sym rt_b_cons) a b) (eff read))\n", "      (ret p))))\n")
	effP := xaAirParseStr(effSrc)
	effO := func() any { if alTruthy(xaAirErrP(effP)) { return effP }; return xaAirOptLMod(alTail(effP)) }()
	effV := func() any { if alTruthy(xaAirErrP(effO)) { return []any{nil, nil} }; return xaAirVerifyMod(alTail(effO)) }()
	fnEffUnpriv := func() any { if alTruthy(xaAirErrP(effO)) { return nil }; return xaAirOptStFindFn(alTail(effO), "f") }()
	checks := []any{
		xaAirOptStCheck(xaAirOptStDceVectorP(), "dce-vector-reuse"),
		xaAirOptStCheck(xaAirOptStOpShortcutsP(), "op-shortcuts-match-metadata"),
		xaAirOptStCheck(xaAirOptStGvnPrecomputedComplementP(), "h-gvn-precomputed-complement"),
		xaAirOptStCheck(xaAirOptStFdChainP(), "l-fuse-diamond-chain"),
		xaAirOptStCheck((!(alHead(hver) == nil)), "h-verify"),
		xaAirOptStCheck(
			((!(fnHf == nil)) && (xaAirOptStCountOp(fnHf, "h.check") == 0)),
			"h-check-elided",
		),
		xaAirOptStCheck(((!(fnHf == nil)) && (alLen(xaAirFnBlocks(fnHf)) == 3)), "h-dead-blk-pruned"),
		xaAirOptStCheck(
			alAnd((!(fxInst == nil)), func() any { return xaAirVHasFactP(xaAirInstFacts(fxInst), "fix") }),
			"h-fact-fix",
		),
		xaAirOptStCheck(
			alAnd(
				(!(consInst == nil)),
				func() any {
					return xaAirOptListHasEqP(xaAirInstFacts(consInst), []any{"kind", "pair"})
				},
			),
			"h-fact-pair",
		),
		xaAirOptStCheck(
			alAnd(
				(!(vecInst == nil)),
				func() any {
					return xaAirOptListHasEqP(xaAirInstFacts(vecInst), []any{"kind", "vec"})
				},
			),
			"h-fact-vec",
		),
		xaAirOptStCheck(
			((!(fnHn == nil)) && (xaAirOptStCountOp(fnHn, "h.check") == 1)),
			"h-no-hoist-refine",
		),
		xaAirOptStCheck(
			alAnd((!(fnHc == nil)), func() any { return xaAirOptStHasConstIP(fnHc, -1152921504606846976) }),
			"h-fx-wrap-fold",
		),
		xaAirOptStCheck(((!(fnHc == nil)) && (xaAirOptStCountOp(fnHc, "h.add") == 1)), "h-bigint-kept"),
		xaAirOptStCheck(((!(fnHc == nil)) && (alLen(xaAirFnBlocks(fnHc)) == 2)), "h-br-folded"),
		xaAirOptStCheck(((!(fnHk == nil)) && (alLen(xaAirFnBlocks(fnHk)) == 3)), "h-catch-kept"),
		xaAirOptStCheck(
			alAnd(
				(!(fnCl == nil)),
				func() any {
					return alAnd(clHndChkKept, func() any { return (xaAirOptStCountOp(fnCl, "h.check") == 2) })
				},
			),
			"h-catch-no-leak",
		),
		xaAirOptStCheck(
			alAnd(
				(!(fnVs == nil)),
				func() any {
					return alAnd(
						(xaAirOptStCountOp(fnVs, "h.is") == 1),
						func() any {
							return alAnd(
								(xaAirOptHFactsDisjointP([]any{[]any{"kind", "vec"}}, "raw-f64-struct") == nil),
								func() any {
									return alAnd(
										xaAirOptHFactsSatisfyP([]any{[]any{"kind", "raw-f64-struct"}}, "vec"),
										func() any {
											return alAnd(
												xaAirOptHFactsSatisfyP(refinedFlist, "raw-f64-struct"),
												func() any {
													return xaAirOptHFactsDisjointP(refinedFlist, "raw-i64-struct")
												},
											)
										},
									)
								},
							)
						},
					)
				},
			),
			"h-vec-subkind-sym",
		),
		xaAirOptStCheck(
			alAnd(
				(!(fnEq == nil)),
				func() any {
					return alAnd(
						(!(eqInsts == nil)),
						func() any {
							return alAnd(
								(xaAirOptStCountOp(fnEq, "h.eq") == 2),
								func() any {
									return xaAirOptStAllHeqTrueP(eqInsts, 0, alLen(eqInsts))
								},
							)
						},
					)
				},
			),
			"h-eq-t-sym-fold",
		),
		xaAirOptStCheck((!(alHead(lver) == nil)), "l-verify"),
		xaAirOptStCheck(
			((!(fnLs == nil)) && (xaAirOptStCountOp(fnLs, "l.mul") == 0)),
			"l-sr-mul-to-shl",
		),
		xaAirOptStCheck(
			((!(fnLs == nil)) && (xaAirOptStCountOp(fnLs, "l.shl") == 1)),
			"l-sr-shl-emitted",
		),
		xaAirOptStCheck(
			((!(fnLs == nil)) && (xaAirOptStCountAttr(fnLs, "l.fix.word", "tag0", true) == 1)),
			"l-tag0-fixword",
		),
		xaAirOptStCheck(
			((!(fnLs == nil)) && (xaAirOptStCountOp(fnLs, "l.val.bits") == 1)),
			"l-roundtrip-valbits",
		),
		xaAirOptStCheck(
			((!(fnLs == nil)) && (xaAirOptStCountOp(fnLs, "l.fix.word") == 1)),
			"l-roundtrip-fixword",
		),
		xaAirOptStCheck(((!(fnLs == nil)) && (alLen(xaAirFnBlocks(fnLs)) == 1)), "l-jump-thread-prune"),
		xaAirOptStCheck(((!(fnLs == nil)) && ((xaAirFnEffects(fnLs) & 32) == 0)), "l-fix-effects"),
		xaAirOptStCheck(
			((!(fnLc == nil)) && (xaAirOptStCountAttr(fnLc, "l.alloc", "alloc-batch-total", 48) == 1)),
			"l-coalesce-leader",
		),
		xaAirOptStCheck(
			((!(fnLc == nil)) && (xaAirOptStCountAttr(fnLc, "l.alloc", "alloc-batch-member", true) == 1)),
			"l-coalesce-member",
		),
		xaAirOptStCheck(
			((!(fnLb == nil)) && (xaAirOptStCountAttr(fnLb, "l.alloc", "alloc-batch-member", true) == 0)),
			"l-coalesce-barrier",
		),
		xaAirOptStCheck(
			((!(fnLvc == nil)) &&
				(xaAirOptStCountOp(fnLvc, "l.val.bits") == 0) &&
				(xaAirOptStCountOp(fnLvc, "l.mul") == 0) &&
				(xaAirOptStCountOp(fnLvc, "l.add") == 0)),
			"l-valbits-const-fold",
		),
		xaAirOptStCheck(
			((!(shlLvc == nil)) && alEqual(nth(1, xaAirInstArgs(shlLvc)), []any{alSym("imm-i"), 6})),
			"l-valbits-const-shl6",
		),
		xaAirOptStCheck(
			((!(fnLms == nil)) &&
				(xaAirOptStCountOp(fnLms, "l.and") == 1) &&
				alEqual(nth(1, xaAirInstArgs(xaAirOptStFindInst(fnLms, "l.shr"))), []any{alSym("var"), "n"}) &&
				alEqual(nth(1, xaAirInstArgs(xaAirOptStFindInst(fnLms, "l.sar"))), []any{alSym("var"), "n"})),
			"l-bypass-mod64-shift-count-only",
		),
		xaAirOptStCheck(
			((!(fnLvc == nil)) && (alLen(xaAirFnBlocks(fnLvc)) == 1)),
			"l-valbits-nil-prune",
		),
		xaAirOptStCheck(
			((!(fnSum2 == nil)) && (xaAirOptStCountOp(fnSum2, "l.val.bits") == 2)),
			"e2e-sum2-const-valbits",
		),
		xaAirOptStCheck(
			((!(fnLud == nil)) &&
				(xaAirOptStCountOp(fnLud, "l.udiv") == 2) &&
				(xaAirOptStCountOp(fnLud, "l.urem") == 0) &&
				(xaAirOptStCountOp(fnLud, "l.umulh") == 2) &&
				(xaAirOptStCountOp(fnLud, "l.and") == 1)),
			"l-udivrem-sr",
		),
		xaAirOptStCheck(
			((!(fnCbr == nil)) &&
				(xaAirOptStCountOp(fnCbr, "l.select") == 0) &&
				(xaAirOptStCountOp(fnCbr, "l.val.bits") == 0)),
			"l-cbr-select-elim",
		),
		xaAirOptStCheck(
			((!(fnCbk == nil)) && (xaAirOptStCountOp(fnCbk, "l.select") == 1)),
			"l-cbr-keep-multi-use",
		),
		xaAirOptStCheck(xaAirOptStCallSpecializationP(), "h-known-call-specialization"),
		xaAirOptStCheck(
			((!(fnInlc == nil)) &&
				(xaAirOptStCountOp(fnInlc, "call") == 1) &&
				(alLen(xaAirFnBlocks(fnInlc)) >= 5) &&
				(xaAirOptStCountOp(fnInlc, "h.fx.add") == 1)),
			"h-inline-leaf-multiblk",
		),
		xaAirOptStCheck(
			((!(fnInlrj == nil)) && (xaAirOptStCountOp(fnInlrj, "call") == 2)),
			"h-inline-reject-loop-mv",
		),
		xaAirOptStCheck(
			((!(fnFxshr == nil)) && (xaAirOptStCountOp(fnFxshr, "h.check") == 1)),
			"h-fxshr-add-fix",
		),
		xaAirOptStCheck(
			((!(fnInls == nil)) && (xaAirOptStCountOp(fnInls, "call") == 1)),
			"h-inline-no-self",
		),
		xaAirOptStCheck(
			((!(fnInlio == nil)) && (xaAirOptStCountOp(fnInlio, "call") == 0)),
			"h-inline-caps-ok",
		),
		xaAirOptStCheck(
			((!(fnCapRej == nil)) && (xaAirOptStCountOp(fnCapRej, "call") == 1)),
			"h-inline-caps-reject",
		),
		xaAirOptStCheck(
			((!(fnRtf == nil)) && (xaAirOptStCountOp(fnRtf, "h.check") == 0)),
			"h-rt-proven-facts",
		),
		xaAirOptStCheck(
			((!(fnLtg == nil)) &&
				(xaAirOptStCountOp(fnLtg, "l.and") == 0) &&
				(alLen(xaAirFnBlocks(fnLtg)) == 1)),
			"l-tag-valbits-and7",
		),
		xaAirOptStCheck(
			((!(fnLff == nil)) && (xaAirOptStCountOp(fnLff, "l.load") == 0)),
			"l-f64-box-fwd",
		),
		xaAirOptStCheck(
			((!(fnLfb == nil)) && (xaAirOptStCountOp(fnLfb, "l.load") == 1)),
			"l-f64-box-barrier",
		),
		xaAirOptStCheck(
			((!(fnLss == nil)) &&
				(xaAirOptStCountOp(fnLss, "l.sar") == 1) &&
				(xaAirOptStCountOp(fnLss, "l.shl") == 1)),
			"l-sar-shl-61",
		),
		xaAirOptStCheck(
			((!(fnLsd == nil)) &&
				(xaAirOptStCountOp(fnLsd, "l.sdiv") == 0) &&
				(xaAirOptStCountOp(fnLsd, "l.srem") == 0) &&
				(xaAirOptStCountOp(fnLsd, "l.mulh") == 3) &&
				(xaAirOptStCountOp(fnLsd, "l.and") == 0)),
			"l-sdivrem-sr-tag0",
		),
		xaAirOptStCheck(
			((!(fnLas == nil)) &&
				(xaAirOptStCountOp(fnLas, "l.add") == 3) &&
				(xaAirOptStCountOp(fnLas, "l.sub") == 1)),
			"l-add-sub-reassoc",
		),
		xaAirOptStCheck(
			((!(fnLtc == nil)) &&
				(xaAirOptStCountOp(fnLtc, "l.val.bits") == 1) &&
				(xaAirOptStCountOp(fnLtc, "l.and") == 1)),
			"l-tag-cse-at-join",
		),
		xaAirOptStCheck(
			alAnd(fnGvh, func() any { return (xaAirOptStCountOp(fnGvh, "h.car") == 1) }),
			"h-gvn-diamond",
		),
		xaAirOptStCheck(
			alAnd(
				fnGvf,
				func() any {
					return ((xaAirOptStCountOp(fnGvf, "h.is") == 1) && (xaAirOptStCountOp(fnGvf, "h.eq") == 1))
				},
			),
			"h-gvn-false-edge",
		),
		xaAirOptStCheck(
			alAnd(
				fnGvg,
				func() any {
					return ((xaAirOptStCountOp(fnGvg, "l.ult") == 1) && (alGet(xaAirFnBlkidx(fnGvg), "wrong") == nil))
				},
			),
			"l-gvn-both-bounds-edges",
		),
		xaAirOptStCheck(
			alAnd(fnGvs, func() any { return (xaAirOptStCountOp(fnGvs, "l.load") == 2) }),
			"l-gvn-mutable-load",
		),
		xaAirOptStCheck(
			alAnd(fnGva, func() any { return (xaAirOptStCountOp(fnGva, "l.val.bits") == 2) }),
			"l-gvn-safepoint-arm",
		),
		xaAirOptStCheck(
			alAnd(fnGvi, func() any { return (xaAirOptStCountOp(fnGvi, "l.load.imm") == 1) }),
			"l-gvn-immutable-load",
		),
		xaAirOptStCheck(
			alAnd(
				fnJtj,
				func() any {
					return (alEqual(xaAirOptStJumpTarget(fnJtj, "notp"), "empty") &&
						(xaAirOptStCountOp(fnJtj, "h.null?") == 1))
				},
			),
			"h-jt-decided-nil-edge",
		),
		xaAirOptStCheck(
			alAnd(fnJtloop, func() any { return alEqual(xaAirOptStJumpTarget(fnJtloop, "body"), "head") }),
			"h-jt-unannotated-loop",
		),
		xaAirOptStCheck(
			alAnd(fnCcc, func() any { return (xaAirOptStCountAttr(fnCcc, "h.car", "k0", "pair") == 1) }),
			"h-cdr-non-nil-pair-src",
		),
		xaAirOptStCheck(
			alAnd(fnEqf, func() any { return (xaAirOptStCountAttr(fnEqf, "h.car", "k0", "pair") == 1) }),
			"h-eq-edge-shares-facts",
		),
		xaAirOptStCheck(
			alAnd(fnGvv, func() any { return (xaAirOptStCountOp(fnGvv, "l.load") == 1) }),
			"l-gvn-val-base-load",
		),
		xaAirOptStCheck(
			alAnd(
				fnJtl,
				func() any {
					return ((alGet(xaAirFnBlkidx(fnJtl), "j") == nil) && (xaAirOptStCountOp(fnJtl, "l.eq") == 2))
				},
			),
			"l-jt-paramless-join",
		),
		xaAirOptStCheck(
			alAnd(fnCrt, func() any { return (xaAirOptStCountOp(fnCrt, "h.cdr") == 1) }),
			"h-caret-ssa-names",
		),
		xaAirOptStCheck(xaAirOptStJtBigintP(), "jt-bigint-words"),
		xaAirOptStCheck(xaAirOptStJtFixWordP(), "jt-fix-word-masks"),
		xaAirOptStCheck(xaAirOptStJtNarrowP(), "jt-narrow-int-no-fold"),
		xaAirOptStCheck(xaAirOptStJtWideJoinP(), "jt-wide-join-region-walk"),
		xaAirOptStCheck(xaAirOptStJtMergeUseP(), "jt-merge-use-not-threaded"),
		xaAirOptStCheck(xaAirOptStRefoldE2eP(), "h-refold-single-pred-kind"),
		xaAirOptStCheck(xaAirOptStJtEntryOtherP(), "jt-entry-other-not-threaded"),
		xaAirOptStCheck(xaAirOptStRefoldCascadeP(), "h-refold-cascade-fixpoint"),
		xaAirOptStCheck(xaAirOptStRefoldRepeatP(), "h-refold-repeat-after-cfold"),
		xaAirOptStCheck(xaAirOptStFactsDeadEdgeP(), "h-facts-dead-edge-joins"),
		xaAirOptStCheck(
			alAnd(
				fnZb,
				func() any {
					return ((xaAirOptStCountOp(fnZb, "l.zext") == 0) && (xaAirOptStCountOp(fnZb, "l.eq") == 0))
				},
			),
			"l-zext-b1-cmp",
		),
		xaAirOptStCheck(
			alAnd(
				fnInvp,
				func() any {
					return (xaListLen(xaAirBlkParams(alVecRef(xaAirFnBlocks(fnInvp), 1))) == 1)
				},
			),
			"l-inv-bparam-elim",
		),
		xaAirOptStCheck(
			alAnd(fnMch, func() any { return (alLen(xaAirFnBlocks(fnMch)) == 1) }),
			"l-merge-chain-1blk",
		),
		xaAirOptStCheck(
			alAnd(fnMcs, func() any { return (!(alGet(xaAirFnBlkidx(fnMcs), "cold_dst") == nil)) }),
			"l-merge-cold-kept",
		),
		xaAirOptStCheck(
			alAnd(
				lenofLd,
				func() any {
					return xaAirOptListHasEqP(xaAirInstFacts(lenofLd), []any{"len-of", "x"})
				},
			),
			"l-sc-lenof-renamed",
		),
		xaAirOptStCheck(xaAirOptStLongChainP(), "l-sc-chain68"),
		xaAirOptStCheck(xaAirOptStW8OptP(), "w8-h-jt-pre-nan-l-fuse-dia"),
		xaAirOptStCheck(xaAirOptStW8FdGatesP(), "w8-l-fuse-dia-safety-gates"),
		xaAirOptStCheck((!(alHead(e2eHv) == nil)), "e2e-h-verify"),
		xaAirOptStCheck((!(alHead(e2eLv) == nil)), "e2e-l-verify"),
		xaAirOptStCheck(
			((!(alHead(effV) == nil)) && (!(fnEffUnpriv == nil)) && (xaAirFnEffects(fnEffUnpriv) == 127)),
			"l-unpriv-callrt-no-eff-forge",
		),
		xaAirOptStCheck(
			func() any {
				er := xaAirOptBlksRpoOpt([]any{}, nil, nil)
				return ((alHead(er) == nil) && (xaAirOptRnCount(alTail(er)) == 0))
			}(),
			"rpo-empty-blocks",
		),
		xaAirOptStCheck(xaAirOptStHcaseKeptP(), "h-l-hcase-targets-kept"),
	}
	fails := xaAirOptStCollectFails(checks, nil)
	if (fails == nil) {
		return []any{true, "xa-air-opt-selftest", xaListLen(checks)}
	} else {
		return []any{nil, "xa-air-opt-selftest", fails}
	}
}

// Self-test: both AIR-H and AIR-L optimizers preserve h.case arm target blocks and stay verifier-clean.
// local
func xaAirOptStHcaseKeptP() any {
	src := "(air-module st_hcase (func f ((x val)) -> (val) (attrs (effects trap) (caps)) (block entry ((x val)) (= (r val) (h.case x (foo (b1)) (default (b2)))) (ret r)) (block b1 () (ret x)) (block b2 () (ret x))))"
	pr := xaAirParseStr(src)
	ho := func() any { if alTruthy(xaAirErrP(pr)) { return pr }; return xaAirOptHMod(alTail(pr)) }()
	hv := func() any { if alTruthy(xaAirErrP(ho)) { return []any{nil, nil} }; return xaAirVerifyMod(alTail(ho)) }()
	hfn := func() any { if alTruthy(xaAirErrP(ho)) { return nil }; return xaAirOptStFindFn(alTail(ho), "f") }()
	lo := func() any { if alTruthy(xaAirErrP(pr)) { return pr }; return xaAirOptLMod(alTail(pr)) }()
	lv := func() any { if alTruthy(xaAirErrP(lo)) { return []any{nil, nil} }; return xaAirVerifyMod(alTail(lo)) }()
	lfn := func() any { if alTruthy(xaAirErrP(lo)) { return nil }; return xaAirOptStFindFn(alTail(lo), "f") }()
	return ((!(alHead(hv) == nil)) &&
		(!(hfn == nil)) &&
		(alLen(xaAirFnBlocks(hfn)) == 3) &&
		(!(alHead(lv) == nil)) &&
		(!(lfn == nil)) &&
		(alLen(xaAirFnBlocks(lfn)) == 3))
}

// Tests AIR-H fixnum-cmp complement + passthrough threading + first-inst read-only PRE, NaN safety for non-fixnum
// comparisons, and AIR-L consecutive same-condition diamond fusion (all verified by xa-air-verify-mod).
func xaAirOptStW8OptP() any {
	hsrc := alCat("(air-module w8_h\n", "  (func jt_pre ((s val ((kind string))) (i0 val (fix)) (n val (fix))) -> (val)\n", "    (attrs (effects read trap))\n", "    (block entry ((s val ((kind string))) (i0 val (fix)) (n val (fix)))\n", "      (= (c1 b1) (h.lt i0 n))\n", "      (br c1 and_2 els_1))\n", "    (block and_2 ()\n", "      (= (v2 val) (h.str.byte s i0))\n", "      (= (v3 val) (h.const (i 59)))\n", "      (= (c4 b1) (h.num.eq v2 v3))\n", "      (br c4 thn_0 els_1))\n", "    (block thn_0 ()\n", "      (= (v5 val) (h.const (i 1)))\n", "      (= (r5 val) (h.fx.add i0 v5))\n", "      (jump ifj_3 r5))\n", "    (block els_1 ()\n", "      (jump ifj_3 i0))\n", "    (block ifj_3 ((mr val))\n", "      (= (c7 b1) (h.ge mr n))\n", "      (br c7 thn_4 els_5))\n", "    (block thn_4 ()\n", "      (= (z val) (h.const (i 0)))\n", "      (ret z))\n", "    (block els_5 ()\n", "      (= (v9 val) (h.str.byte s mr))\n", "      (ret v9)))\n", "  (func lift_chain ((flag b1) (x val (fix)) (y val (fix)) (n val (fix))) -> (val)\n", "    (attrs (effects trap))\n", "    (block entry ((flag b1) (x val (fix)) (y val (fix)) (n val (fix)))\n", "      (br flag e1 p3))\n", "    (block p3 () (jump b2 y))\n", "    (block e1 ()\n", "      (= (c0 b1) (h.lt x n))\n", "      (br c0 p1 p2))\n", "    (block p1 () (jump b x))\n", "    (block p2 () (jump b y))\n", "    (block b ((mr val))\n", "      (= (cb b1) (h.ge mr n))\n", "      (br cb (b2 mr) s))\n", "    (block s () (ret mr))\n", "    (block b2 ((k val))\n", "      (= (c2 b1) (h.lt k n))\n", "      (br c2 t2 (o2 k)))\n", "    (block t2 () (ret x))\n", "    (block o2 ((r val)) (ret r)))\n", "  (func nan_safe ((a val) (b val)) -> (val)\n", "    (attrs (effects trap))\n", "    (block entry ((a val) (b val))\n", "      (= (c1 b1) (h.lt a b))\n", "      (br c1 t1 f1))\n", "    (block t1 ()\n", "      (= (r1 val) (h.const (i 1)))\n", "      (ret r1))\n", "    (block f1 ()\n", "      (= (c2 b1) (h.ge a b))\n", "      (br c2 t2 f2))\n", "    (block t2 ()\n", "      (= (r2 val) (h.const (i 2)))\n", "      (ret r2))\n", "    (block f2 ()\n", "      (= (r3 val) (h.const (i 3)))\n", "      (ret r3))))")
	hp := xaAirParseStr(hsrc)
	ho := func() any { if alTruthy(xaAirErrP(hp)) { return hp }; return xaAirOptHModOpts(alTail(hp), true) }()
	hv := func() any { if alTruthy(xaAirErrP(ho)) { return []any{nil, nil} }; return xaAirVerifyMod(alTail(ho)) }()
	fPre := func() any { if alTruthy(xaAirErrP(ho)) { return nil }; return xaAirOptStFindFn(alTail(ho), "jt_pre") }()
	fNan := func() any { if alTruthy(xaAirErrP(ho)) { return nil }; return xaAirOptStFindFn(alTail(ho), "nan_safe") }()
	lsrc := alCat("(air-module w8_l\n", "  (func fuse_dia ((x val) (k i64)) -> (val)\n", "    (attrs (effects read))\n", "    (block entry ((x val) (k i64))\n", "      (= (c1 b1) (l.eq k (i 104)))\n", "      (br c1 h1 c1b))\n", "    (block h1 ()\n", "      (= (a1 val) (l.load (type val) x (i 19)))\n", "      (jump j1 a1))\n", "    (block c1b () (attrs cold)\n", "      (= (b1 val) (l.load (type val) x (i 11)))\n", "      (jump j1 b1))\n", "    (block j1 ((p1 val))\n", "      (= (k2 val) (h.const (i 2)))\n", "      (= (c2 b1) (l.eq k (i 104)))\n", "      (br c2 h2 c2b))\n", "    (block h2 ()\n", "      (= (a2 val) (l.load (type val) x (i 27)))\n", "      (jump j2 a2))\n", "    (block c2b () (attrs cold)\n", "      (= (b2 val) (l.load (type val) k2 (i 0)))\n", "      (jump j2 b2))\n", "    (block j2 ((p2 val))\n", "      (ret p1))))")
	lp := xaAirParseStr(lsrc)
	lo := func() any { if alTruthy(xaAirErrP(lp)) { return lp }; return xaAirOptLMod(alTail(lp)) }()
	lv := func() any { if alTruthy(xaAirErrP(lo)) { return []any{nil, nil} }; return xaAirVerifyMod(alTail(lo)) }()
	fFd := func() any { if alTruthy(xaAirErrP(lo)) { return nil }; return xaAirOptStFindFn(alTail(lo), "fuse_dia") }()
	return ((!(hv == nil)) &&
		(!(alHead(hv) == nil)) &&
		(!(fPre == nil)) &&
		(alGet(xaAirFnBlkidx(fPre), "els_1") == nil) &&
		(xaListLen(xaAirBlkParams(alVecRef(xaAirFnBlocks(fPre), alGet(xaAirFnBlkidx(fPre), "els_5")))) == 2) &&
		(!(fNan == nil)) &&
		(xaAirOptStCountOp(fNan, "h.lt") == 1) &&
		(xaAirOptStCountOp(fNan, "h.ge") == 1) &&
		(!(lv == nil)) &&
		(!(alHead(lv) == nil)) &&
		(!(fFd == nil)) &&
		(alGet(xaAirFnBlkidx(fFd), "j1") == nil) &&
		(xaAirOptStCountOp(fFd, "l.eq") == 1))
}

// Regression gate for AIR-L diamond fusion safety: every join parameter that is `ptr`-typed or carries a
// non-droppable fact (`unique`, `young`), every arm that kills carried values (`h.arena.exit`, consuming
// reuse), and every arm whose leading instruction is pinned (`h.refine`) must block fusion, keeping `j1`
// alive and `xa-air-verify-mod` clean after `xa-air-opt-l-mod`.
func xaAirOptStW8FdGatesP() any {
	src := alCat("(air-module w8_fd_gates\n", "  (func fd_arena ((x val) (y val) (k i64)) -> (val)\n", "    (attrs (effects read write alloc move hp trap div))\n", "    (block entry ((x val) (y val) (k i64))\n", "      (h.arena.enter)\n", "      (= (c1 b1) (l.eq k (i 104)))\n", "      (br c1 h1 c1b))\n", "    (block h1 ()\n", "      (= (a1 val) (call.rt (sym rt_b_cons) x y))\n", "      (jump j1 a1))\n", "    (block c1b ()\n", "      (= (b1 val) (call.rt (sym rt_b_cons) y x))\n", "      (jump j1 b1))\n", "    (block j1 ((p1 val))\n", "      (= (k2 val) (h.const (i 2)))\n", "      (= (c2 b1) (l.eq k (i 104)))\n", "      (br c2 h2 c2b))\n", "    (block h2 ()\n", "      (= (v1 val) (l.load (type val) p1 (i 7)))\n", "      (= (r1 val) (h.arena.exit v1))\n", "      (jump j2 r1))\n", "    (block c2b ()\n", "      (= (v2 val) (l.load (type val) p1 (i 15)))\n", "      (= (r2 val) (h.arena.exit k2))\n", "      (jump j2 r2))\n", "    (block j2 ((p2 val))\n", "      (ret p2)))\n", "  (func fd_ptr ((x val) (y val) (k i64)) -> (val)\n", "    (attrs (effects read write alloc move hp trap div))\n", "    (block entry ((x val) (y val) (k i64))\n", "      (= (c1 b1) (l.eq k (i 104)))\n", "      (br c1 h1 c1b))\n", "    (block h1 ()\n", "      (= (a1 ptr) (l.addr x))\n", "      (jump j1 a1))\n", "    (block c1b ()\n", "      (= (b1 ptr) (l.addr y))\n", "      (jump j1 b1))\n", "    (block j1 ((p1 ptr))\n", "      (= (k2 val) (h.const (i 2)))\n", "      (= (c2 b1) (l.eq k (i 104)))\n", "      (br c2 h2 c2b))\n", "    (block h2 ()\n", "      (= (v1 val) (l.load (type val) p1 (i 8)))\n", "      (= (r1 val) (call.rt (sym rt_b_cons) v1 x))\n", "      (jump j2 r1))\n", "    (block c2b ()\n", "      (= (v2 val) (l.load (type val) p1 (i 8)))\n", "      (= (r2 val) (call.rt (sym rt_b_cons) v2 k2))\n", "      (jump j2 r2))\n", "    (block j2 ((p2 val))\n", "      (ret p2)))\n", "  (func fd_unique ((x val) (idx val (fix)) (k i64)) -> (val)\n", "    (attrs (effects read write alloc move hp trap div))\n", "    (block entry ((x val) (idx val (fix)) (k i64))\n", "      (= (c1 b1) (l.eq k (i 104)))\n", "      (br c1 h1 c1b))\n", "    (block h1 ()\n", "      (= (p0 ptr) (l.alloc (i 32) (i 8296)))\n", "      (l.store (type i64) p0 (i 8) (i 2))\n", "      (l.store (type val) p0 (i 16) x)\n", "      (l.store (type val) p0 (i 24) x)\n", "      (= (a1 val) (l.tag p0 (i 5)) (facts unique))\n", "      (jump j1 a1))\n", "    (block c1b ()\n", "      (= (p0b ptr) (l.alloc (i 32) (i 8296)))\n", "      (l.store (type i64) p0b (i 8) (i 2))\n", "      (l.store (type val) p0b (i 16) x)\n", "      (l.store (type val) p0b (i 24) idx)\n", "      (= (b1 val) (l.tag p0b (i 5)) (facts unique))\n", "      (jump j1 b1))\n", "    (block j1 ((p1 val (unique)))\n", "      (= (k2 val) (h.const (i 2)))\n", "      (= (c2 b1) (l.eq k (i 104)))\n", "      (br c2 h2 c2b))\n", "    (block h2 ()\n", "      (= (r1 val) (call.rt (sym rt_fbip_vec_set) p1 idx x) (reuse t))\n", "      (jump j2 r1))\n", "    (block c2b ()\n", "      (= (r2 val) (l.load (type val) k2 (i 0)))\n", "      (jump j2 r2))\n", "    (block j2 ((p2 val))\n", "      (ret p2)))\n", "  (func fd_young ((x val) (y val) (k i64)) -> (val)\n", "    (attrs (effects read write alloc move hp trap div))\n", "    (block entry ((x val) (y val) (k i64))\n", "      (= (c1 b1) (l.eq k (i 104)))\n", "      (br c1 h1 c1b))\n", "    (block h1 ()\n", "      (= (p0 ptr) (l.alloc (i 24) (i 6152)))\n", "      (l.store (type val) p0 (i 8) x)\n", "      (l.store (type val) p0 (i 16) y)\n", "      (= (a1 val) (l.tag p0 (i 1)) (facts young))\n", "      (jump j1 a1))\n", "    (block c1b ()\n", "      (= (p0b ptr) (l.alloc (i 24) (i 6152)))\n", "      (l.store (type val) p0b (i 8) y)\n", "      (l.store (type val) p0b (i 16) x)\n", "      (= (b1 val) (l.tag p0b (i 1)) (facts young))\n", "      (jump j1 b1))\n", "    (block j1 ((p1 val (young)))\n", "      (= (k2 val) (h.const (i 2)))\n", "      (= (c2 b1) (l.eq k (i 104)))\n", "      (br c2 h2 c2b))\n", "    (block h2 ()\n", "      (= (r1 val) (call.rt (sym rt_b_cons) p1 x))\n", "      (jump j2 r1))\n", "    (block c2b ()\n", "      (= (r2 val) (call.rt (sym rt_b_cons) p1 k2))\n", "      (jump j2 r2))\n", "    (block j2 ((p2 val))\n", "      (ret p1)))\n", "  (func fd_refine ((x val) (y val) (k i64)) -> (val)\n", "    (attrs (effects read))\n", "    (block entry ((x val) (y val) (k i64))\n", "      (= (c1 b1) (l.eq k (i 104)))\n", "      (br c1 h1 c1b))\n", "    (block h1 ()\n", "      (= (a1 val) (l.load (type val) x (i 19)))\n", "      (jump j1 a1))\n", "    (block c1b ()\n", "      (= (b1 val) (l.load (type val) y (i 11)))\n", "      (jump j1 b1))\n", "    (block j1 ((p1 val))\n", "      (= (k2 val) (h.const (i 2)))\n", "      (= (c2 b1) (l.eq k (i 104)))\n", "      (br c2 h2 c2b))\n", "    (block h2 ()\n", "      (= (r1 val) (h.refine p1 (tag 0)))\n", "      (jump j2 r1))\n", "    (block c2b ()\n", "      (= (r2 val) (l.load (type val) k2 (i 0)))\n", "      (jump j2 r2))\n", "    (block j2 ((p2 val))\n", "      (ret p2))))")
	pr := xaAirParseStr(src)
	pv := func() any { if alTruthy(xaAirErrP(pr)) { return []any{nil, nil} }; return xaAirVerifyMod(alTail(pr)) }()
	lo := func() any { if alTruthy(xaAirErrP(pr)) { return pr }; return xaAirOptLMod(alTail(pr)) }()
	lv := func() any { if alTruthy(xaAirErrP(lo)) { return []any{nil, nil} }; return xaAirVerifyMod(alTail(lo)) }()
	names := []any{"fd_arena", "fd_ptr", "fd_unique", "fd_young", "fd_refine"}
	return alAnd(
		(!(alHead(pv) == nil)),
		func() any {
			return alAnd(
				(!alTruthy(xaAirErrP(lo))),
				func() any {
					return alAnd((!(alHead(lv) == nil)), func() any { return xaAirOptStW8FdJoinsKeptP(alTail(lo), names) })
				},
			)
		},
	)
}

// Confirms each named function still owns its unfused `j1` join block after the AIR-L pipeline ran.
func xaAirOptStW8FdJoinsKeptP(m any, names any) any {
	if (names == nil) {
		return true
	} else {
		fn := xaAirOptStFindFn(m, alHead(names))
		if ((fn == nil) || (alGet(xaAirFnBlkidx(fn), "j1") == nil)) {
			return nil
		} else {
			return xaAirOptStW8FdJoinsKeptP(m, alTail(names))
		}
	}
}

// Filters a list of self-test check outcomes to collect only non-nil failure names.
func xaAirOptStCollectFails(xs any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		return xaAirOptStCollectFails(
			alTail(xs),
			func() any { if (alHead(xs) == nil) { return acc }; return alCons(alHead(xs), acc) }(),
		)
	}
}

