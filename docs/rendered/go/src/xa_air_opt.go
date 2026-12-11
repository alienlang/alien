// [Alien pure view (go) | 241 fns, 0 structs | 0 effectful]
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
func alDiv(a, b int64) int64 { q := a / b; if a%b != 0 && (a < 0) != (b < 0) { return q - 1 }; return q } // floored
func alMod(a, b int64) int64 { m := a % b; if m != 0 && (m < 0) != (b < 0) { return m + b }; return m } // floored
func alWrap(x int64) int64 { return (x << 3) >> 3 } // 61-bit fixnum wrap
func alShl(a, b int64) int64 { return int64(uint64(a) << (uint(b) & 63)) }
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
func alHas(m any, k any) bool { if mp, ok := m.(map[any]any); ok { _, ok := mp[k]; return ok }; panic("map-has: expected map") }
func alDel(m any, k any) map[any]any {
	mp, ok := m.(map[any]any)
	if !ok { panic("map-del: expected map") }
	out := make(map[any]any, len(mp))
	for mk, mv := range mp { if mk != k { out[mk] = mv } }
	return out
}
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
	return alNarrow[[]any](alGet(alVecRef(fm, 0), vn))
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

// Walk two persistent update logs down to their lowest common ancestor (bounded step cap), collecting `l2` keys in a
// plain list to avoid HAMT allocations on ancestor or tiny-delta joins.
func xaAirOptLcaWalk(l1 any, d1 int64, l2 any, d2 int64, k1s XaAirOptStrList, k2s XaAirOptStrList, steps int64) []any {
	if alEq(l1, l2) {
		return []any{true, l1, d1, k1s, k2s}
	} else if (steps >= 512) {
		return []any{nil, nil, 0, nil, nil}
	} else if (d1 > d2) {
		return xaAirOptLcaWalk(
			alVecRef(l1, 2),
			alWrap((d1 - 1)),
			l2,
			d2,
			alCons(alVecRef(l1, 0), k1s),
			k2s,
			alWrap((steps + 1)),
		)
	} else if (d2 > d1) {
		return xaAirOptLcaWalk(
			l1,
			d1,
			alVecRef(l2, 2),
			alWrap((d2 - 1)),
			k1s,
			alCons(alVecRef(l2, 0), k2s),
			alWrap((steps + 1)),
		)
	} else {
		return xaAirOptLcaWalk(
			alVecRef(l1, 2),
			alWrap((d1 - 1)),
			alVecRef(l2, 2),
			alWrap((d2 - 1)),
			alCons(alVecRef(l1, 0), k1s),
			alCons(alVecRef(l2, 0), k2s),
			alWrap((steps + 1)),
		)
	}
}

// Linear membership test for tiny LCA delta lists (<= 4 keys), avoiding map allocation on common if/else joins.
// local
func xaAirOptLcaMemP(k string, xs any) bool {
	if (xs == nil) {
		return nil
	} else if alEqual(alHead(xs), k) {
		return true
	} else {
		return xaAirOptLcaMemP(k, alTail(xs))
	}
}

// Builds a `!map` membership set from `xs` in place when an LCA delta list exceeds the linear scan threshold.
// local
// !unique: acc: !map, -> !map
func xaAirOptLcaToSet(xs any, acc map[any]any) map[any]any {
	if (xs == nil) {
		return acc
	} else {
		return xaAirOptLcaToSet(alTail(xs), alPut(acc, alHead(xs), true))
	}
}

// Returns `k2s` unchanged for <= 4 keys (linear scan), else a `!map` set for O(1) lookup.
// local
func xaAirOptLcaK2(k2s any) any {
	t1 := func() any { if pairp(k2s) { return alTail(k2s) }; return nil }()
	t2 := func() any { if pairp(t1) { return alTail(t1) }; return nil }()
	t3 := func() any { if pairp(t2) { return alTail(t2) }; return nil }()
	t4 := func() any { if pairp(t3) { return alTail(t3) }; return nil }()
	if (t4 == nil) {
		return k2s
	} else {
		return xaAirOptLcaToSet(k2s, map[any]any{})
	}
}

// Membership test against either a tiny delta list or a hash set produced by `xa-air-opt-lca-k2`.
// local
func xaAirOptLcaHasP(k string, k2 any) bool {
	if mapp(k2) {
		return alHas(k2, k)
	} else {
		return xaAirOptLcaMemP(k, k2)
	}
}

// Intersects only the delta keys modified since the LCA of two persistent fact-maps.
// !unique: seen: !map
func xaAirOptFmapInterDelta(k1s XaAirOptStrList, k2 any, seen map[any]any, m1 map[any]any, m2 map[any]any, acc []any) []any {
	if (k1s == nil) {
		return acc
	} else {
		vn := alHead(k1s)
		if ((!(alTruthy(xaAirOptLcaHasP(vn, k2)))) || alHas(seen, vn)) {
			return xaAirOptFmapInterDelta(alTail(k1s), k2, seen, m1, m2, acc)
		} else {
			fl1 := alGet(m1, vn)
			fl2 := alGet(m2, vn)
			if ((fl1 == nil) || (fl2 == nil)) {
				return xaAirOptFmapInterDelta(alTail(k1s), k2, alPut(seen, vn, true), m1, m2, acc)
			} else {
				common := xaAirOptFactsInterLoop(fl1, fl2, nil)
				cur := xaAirOptFmapGet(acc, vn)
				if ((common == nil) || alEqual(common, cur)) {
					return xaAirOptFmapInterDelta(alTail(k1s), k2, alPut(seen, vn, true), m1, m2, acc)
				} else {
					return xaAirOptFmapInterDelta(
						alTail(k1s),
						k2,
						alPut(seen, vn, true),
						m1,
						m2,
						xaAirOptFmapPut(acc, vn, common),
					)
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
				lca := xaAirOptLcaWalk(alVecRef(fm1, 1), d1, alVecRef(fm2, 1), d2, nil, nil, 0)
				if alTruthy(nth(0, lca)) {
					blog := nth(1, lca)
					bd := nth(2, lca)
					k1s := nth(3, lca)
					k2s := nth(4, lca)
					if ((k1s == nil) && alEq(blog, alVecRef(fm1, 1))) {
						return fm1
					} else if ((k2s == nil) && alEq(blog, alVecRef(fm2, 1))) {
						return fm2
					} else if ((k1s == nil) || (k2s == nil)) {
						if (blog == nil) {
							return xaAirOptFmapEmpty()
						} else {
							return []any{alVecRef(blog, 1), blog, bd}
						}
					} else if (alTail(k1s) == nil) {
						k := alHead(k1s)
						base := func() any { if (blog == nil) { return xaAirOptFmapEmpty() }; return []any{alVecRef(blog, 1), blog, bd} }()
						if alTruthy(xaAirOptLcaMemP(k, k2s)) {
							fl1 := alGet(m1, k)
							fl2 := alGet(m2, k)
							if ((fl1 == nil) || (fl2 == nil)) {
								return base
							} else {
								common := xaAirOptFactsInterLoop(fl1, fl2, nil)
								if ((common == nil) || alEqual(common, xaAirOptFmapGet(base, k))) {
									return base
								} else {
									return xaAirOptFmapPut(base, k, common)
								}
							}
						} else {
							return base
						}
					} else {
						return xaAirOptFmapInterDelta(
							k1s,
							xaAirOptLcaK2(k2s),
							map[any]any{},
							m1,
							m2,
							func() any { if (blog == nil) { return xaAirOptFmapEmpty() }; return []any{alVecRef(blog, 1), blog, bd} }(),
						)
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
// !unique: seen: !map
func xaAirOptPmapInterDelta(k1s XaAirOptStrList, k2 any, seen map[any]any, m1 map[any]any, m2 map[any]any, acc []any) []any {
	if (k1s == nil) {
		return acc
	} else {
		k := alHead(k1s)
		if ((!(alTruthy(xaAirOptLcaHasP(k, k2)))) || alHas(seen, k)) {
			return xaAirOptPmapInterDelta(alTail(k1s), k2, seen, m1, m2, acc)
		} else {
			h1 := xaSbGet(k, m1)
			h2 := xaSbGet(k, m2)
			if ((!(h1 == nil)) && (!(h2 == nil)) && alEqual(alTail(h1), alTail(h2))) {
				return xaAirOptPmapInterDelta(
					alTail(k1s),
					k2,
					alPut(seen, k, true),
					m1,
					m2,
					xaAirOptPmapPut(acc, k, alTail(h1)),
				)
			} else {
				return xaAirOptPmapInterDelta(alTail(k1s), k2, alPut(seen, k, true), m1, m2, acc)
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
				lca := xaAirOptLcaWalk(alVecRef(pm1, 1), d1, alVecRef(pm2, 1), d2, nil, nil, 0)
				if alTruthy(nth(0, lca)) {
					blog := nth(1, lca)
					bd := nth(2, lca)
					k1s := nth(3, lca)
					k2s := nth(4, lca)
					if ((k1s == nil) && alEq(blog, alVecRef(pm1, 1))) {
						return pm1
					} else if ((k2s == nil) && alEq(blog, alVecRef(pm2, 1))) {
						return pm2
					} else if ((k1s == nil) || (k2s == nil)) {
						if (blog == nil) {
							return xaAirOptPmapEmpty()
						} else {
							return []any{alVecRef(blog, 1), blog, bd}
						}
					} else if (alTail(k1s) == nil) {
						k := alHead(k1s)
						base := func() any { if (blog == nil) { return xaAirOptPmapEmpty() }; return []any{alVecRef(blog, 1), blog, bd} }()
						if alTruthy(xaAirOptLcaMemP(k, k2s)) {
							v1 := alGet(m1, k)
							if alEqual(v1, alGet(m2, k)) {
								return xaAirOptPmapAdd(base, k, v1)
							} else {
								return base
							}
						} else {
							return base
						}
					} else {
						return xaAirOptPmapInterDelta(
							k1s,
							xaAirOptLcaK2(k2s),
							map[any]any{},
							m1,
							m2,
							func() any { if (blog == nil) { return xaAirOptPmapEmpty() }; return []any{alVecRef(blog, 1), blog, bd} }(),
						)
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
		args := xaAirInstArgs(ins)
		facts := xaAirInstFacts(ins)
		nargs := xaAirOptSubstOpsIfChanged(args, args, subst)
		nfacts := func() any { if (pairp(facts) && alTruthy(xaAirOptSubstFactsNeedP(facts, subst))) { return xaAirOptSubstFacts(facts, subst, nil) }; return facts }()
		if (alEq(nargs, args) && alEq(nfacts, facts)) {
			return ins
		} else {
			op := xaAirInstOp(ins)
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
			return xaAirMkInst(xaAirInstDsts(ins), op, keptArgs, nfacts, xaAirInstSrc(ins), xaAirInstAttrs(ins))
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

// True when some block parameter carries a `len-of` fact naming a substituted value.
func xaAirOptSubstParamsNeedP(ps any, subst any) any {
	if (ps == nil) {
		return nil
	} else if (pairp(alHead(ps)) &&
		pairp(alTail(alHead(ps))) &&
		pairp(alTail(alTail(alHead(ps)))) &&
		alTruthy(xaAirOptSubstFactsNeedP(nth(2, alHead(ps)), subst))) {
		return true
	} else {
		return xaAirOptSubstParamsNeedP(alTail(ps), subst)
	}
}

// Block parameters with their `len-of` facts rewritten through subst (the same list when none needs it), so an
// eliminated or renamed referent never leaves a dangling parameter fact.
func xaAirOptSubstParams(ps any, subst any) any {
	if (!(alTruthy(xaAirOptSubstParamsNeedP(ps, subst)))) {
		return ps
	} else {
		return xaAirOptSubstParamsLoop(ps, subst, nil)
	}
}

// Tail-recursive list loop backing xa-air-opt-subst-params.
func xaAirOptSubstParamsLoop(ps any, subst any, acc any) any {
	if (ps == nil) {
		return reverse(acc)
	} else {
		p := alHead(ps)
		return xaAirOptSubstParamsLoop(
			alTail(ps),
			subst,
			alCons(func() any { if (pairp(p) && pairp(alTail(p)) && pairp(alTail(alTail(p)))) { return []any{nth(0, p), nth(1, p), xaAirOptSubstFacts(nth(2, p), subst, nil)} }; return p }(), acc),
		)
	}
}

// Finalizes deferred copy/elision substitutions across every instruction, terminator and block-parameter `len-of`
// fact in a block vector.
func xaAirOptApplySubstBlks(blocks any, b any, nb any, subst any, acc any) any {
	if (b >= nb) {
		return xaAirListToVec(reverse(acc))
	} else {
		blk := alVecRef(blocks, b)
		insts := xaAirBlkInsts(blk)
		term := xaAirBlkTerm(blk)
		ninsts := xaAirOptSubstInstsIfChanged(insts, 0, alLen(insts), subst)
		nterm := xaAirOptSubstTerm(term, subst)
		params := xaAirBlkParams(blk)
		nparams := xaAirOptSubstParams(params, subst)
		nblk := func() any { if (alEq(ninsts, insts) && alEq(nterm, term) && alEq(nparams, params)) { return blk }; return xaAirMkBlk(xaAirBlkId(blk), xaAirBlkName(blk), nparams, ninsts, nterm, xaAirBlkAttrs(blk)) }()
		return xaAirOptApplySubstBlks(blocks, alWrap((b + 1)), nb, subst, alCons(nblk, acc))
	}
}

// Copies all entries of `src` (key list `ks`) into a fresh unique `!map` `dst`.
// !unique: dst: !map, -> !map
func xaAirCopyToUmap(ks any, src any, dst map[any]any) map[any]any {
	if (ks == nil) {
		return dst
	} else {
		return xaAirCopyToUmap(alTail(ks), src, alPut(dst, alHead(ks), alGet(src, alHead(ks))))
	}
}

// Unified in-place `!map` builder for `xa-air-opt-rebuild-blks-loop` and `xa-air-opt-rebuild-vt-loop` (`full-p`:
// renumber blocks + build `blkidx`, else check `bid == b` and return `(valtbl valord)` or `nil`).
// local
// !unique: valtbl: !map, blkidx: !map
func xaAirOptRebuildU(blocks []any, b int64, nb int64, fullP any, blkAcc any, bparams any, curB int64, insts any, i int64, ni int64, dsts any, iop any, ifacts any, valtbl map[any]any, valordRev any, vid int64, blkidx map[any]any) any {
	if pairp(dsts) {
		d := alHead(dsts)
		return xaAirOptRebuildU(
			blocks,
			b,
			nb,
			fullP,
			blkAcc,
			nil,
			curB,
			insts,
			i,
			ni,
			alTail(dsts),
			iop,
			ifacts,
			alPut(valtbl, alHead(d), []any{vid, alHead(alTail(d)), ifacts, curB, alWrap((i - 1)), iop}),
			alCons(alHead(d), valordRev),
			alWrap((vid + 1)),
			blkidx,
		)
	} else if pairp(bparams) {
		p := alHead(bparams)
		return xaAirOptRebuildU(
			blocks,
			b,
			nb,
			fullP,
			blkAcc,
			alTail(bparams),
			curB,
			insts,
			i,
			ni,
			nil,
			nil,
			nil,
			alPut(valtbl, alHead(p), []any{vid, alHead(alTail(p)), nth(2, p), curB, -1, "param"}),
			alCons(alHead(p), valordRev),
			alWrap((vid + 1)),
			blkidx,
		)
	} else if (i < ni) {
		ins := alVecRef(insts, i)
		ds := xaAirInstDsts(ins)
		if (ds == nil) {
			return xaAirOptRebuildU(
				blocks,
				b,
				nb,
				fullP,
				blkAcc,
				nil,
				curB,
				insts,
				alWrap((i + 1)),
				ni,
				nil,
				nil,
				nil,
				valtbl,
				valordRev,
				vid,
				blkidx,
			)
		} else {
			op := xaAirInstOp(ins)
			facts := xaAirInstFacts(ins)
			d0 := alHead(ds)
			if (alTail(ds) == nil) {
				return xaAirOptRebuildU(
					blocks,
					b,
					nb,
					fullP,
					blkAcc,
					nil,
					curB,
					insts,
					alWrap((i + 1)),
					ni,
					nil,
					nil,
					nil,
					alPut(valtbl, alHead(d0), []any{vid, alHead(alTail(d0)), facts, curB, i, op}),
					alCons(alHead(d0), valordRev),
					alWrap((vid + 1)),
					blkidx,
				)
			} else {
				return xaAirOptRebuildU(
					blocks,
					b,
					nb,
					fullP,
					blkAcc,
					nil,
					curB,
					insts,
					alWrap((i + 1)),
					ni,
					ds,
					op,
					facts,
					valtbl,
					valordRev,
					vid,
					blkidx,
				)
			}
		}
	} else if (b >= nb) {
		if alTruthy(fullP) {
			return []any{xaAirListToVec(reverse(blkAcc)), valtbl, reverse(valordRev), blkidx}
		} else {
			return []any{valtbl, reverse(valordRev)}
		}
	} else {
		blk0 := alVecRef(blocks, b)
		bid := xaAirBlkId(blk0)
		if ((!alTruthy(fullP)) && (!(alEqual(bid, b)))) {
			return nil
		} else {
			bname := xaAirBlkName(blk0)
			bps := xaAirBlkParams(blk0)
			is := xaAirBlkInsts(blk0)
			nblk := func() any { if ((!alTruthy(fullP)) || (bid == b)) { return blk0 }; return xaAirMkBlk(b, bname, bps, is, xaAirBlkTerm(blk0), xaAirBlkAttrs(blk0)) }()
			return xaAirOptRebuildU(
				blocks,
				alWrap((b + 1)),
				nb,
				fullP,
				func() any { if alTruthy(fullP) { return alCons(nblk, blkAcc) }; return nil }(),
				bps,
				b,
				is,
				0,
				alLen(is),
				nil,
				nil,
				nil,
				valtbl,
				valordRev,
				vid,
				func() any { if alTruthy(fullP) { return alPut(blkidx, bname, b) }; return blkidx }(),
			)
		}
	}
}

// Renumbers blocks contiguously from 0 while rebuilding blkidx, valtbl, and valord.
func xaAirOptRebuildBlksLoop(blocks any, b any, nb any, blkAcc any, valtbl any, valordRev any, vid any, blkidx any) any {
	return xaAirOptRebuildU(
		blocks,
		b,
		nb,
		true,
		blkAcc,
		nil,
		b,
		nil,
		0,
		0,
		nil,
		nil,
		nil,
		func() any { if (alLen(valtbl) == 0) { return map[any]any{} }; return xaAirCopyToUmap(mapKeys(valtbl), valtbl, map[any]any{}) }(),
		valordRev,
		vid,
		func() any { if (alLen(blkidx) == 0) { return map[any]any{} }; return xaAirCopyToUmap(mapKeys(blkidx), blkidx, map[any]any{}) }(),
	)
}

// Reconstructs an AIR function record with fresh valtbl, valord, and blkidx after IR rewrites.
func xaAirOptRebuildFn(fn any, blocks any) any {
	bi := xaAirOptRebuildU(
		blocks,
		0,
		alLen(blocks),
		true,
		nil,
		nil,
		0,
		nil,
		0,
		0,
		nil,
		nil,
		nil,
		map[any]any{},
		nil,
		0,
		map[any]any{},
	)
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
// `(valtbl valord)`, or nil as soon as a block's id differs from its index.
func xaAirOptRebuildVtLoop(blocks any, b int64, nb int64, valtbl any, valordRev any, vid int64) any {
	return xaAirOptRebuildU(
		blocks,
		b,
		nb,
		nil,
		nil,
		nil,
		b,
		nil,
		0,
		0,
		nil,
		nil,
		nil,
		func() any { if (alLen(valtbl) == 0) { return map[any]any{} }; return xaAirCopyToUmap(mapKeys(valtbl), valtbl, map[any]any{}) }(),
		valordRev,
		vid,
		map[any]any{},
	)
}

// xa-air-opt-rebuild-fn for blocks whose `blkidx` (name -> index) is already known, as after pruning: rebuilds only
// valtbl and valord, falling back to the full rebuild when a block id does not match its position.
func xaAirOptRebuildFnBi(fn any, blocks any, blkidx any) any {
	vr := xaAirOptRebuildU(
		blocks,
		0,
		alLen(blocks),
		nil,
		nil,
		nil,
		0,
		nil,
		0,
		0,
		nil,
		nil,
		nil,
		map[any]any{},
		nil,
		0,
		map[any]any{},
	)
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

// True for a packed `f64` / `f32` vector setter routine (in place or copying): it reads only the `f64` payload of its
// lane value (the third argument) and stores it raw.
func xaAirOptFsetRtP(rtn any) any {
	return (alEqual(rtn, "rt_fbip_f64_vec_set") ||
		alEqual(rtn, "rt_b_f64_vec_set") ||
		alEqual(rtn, "rt_fbip_f32_vec_set") ||
		alEqual(rtn, "rt_b_f32_vec_set") ||
		alEqual(rtn, "rt_ffi_write_f64") ||
		alEqual(rtn, "rt_ffi_write_f32"))
}

// The set `ok` of value names plus every `val` parameter of a reachable non-entry block that each reachable incoming
// terminator edge feeds a name of the result: the greatest fixpoint over the reachable parameter graph, so a
// loop-carried parameter fed only by itself and `ok` names joins it while unreachable blocks and dead cycles never do.
// `bps` maps block names to parameter lists. A function with an `h.case` or `h.catch.enter` (whose targets take values
// outside terminator edges) or a `handler` block gets `ok` unchanged.
func xaAirOptEdgeFedParams(blocks any, nb any, bps any, ok any) any {
	if ((nb <= 1) ||
		alTruthy(xaAirOptEfpBailP(blocks, 0, nb)) ||
		alTruthy(xaAirOptHasHandlerP(blocks, 0, nb))) {
		return ok
	} else {
		rpo := xaAirOptRpoDense(blocks, xaAirOptEfpBidx(blocks, 0, nb, map[any]any{}), nil, nil)
		cs := xaAirOptEfpCands(rpo, blocks, ok, map[any]any{})
		if (alLen(cs) == 0) {
			return ok
		} else {
			inc := xaAirOptEfpIncoming(rpo, blocks, bps, map[any]any{})
			return xaAirOptEfpMerge(mapKeys(cs), xaAirOptEfpFix(mapKeys(cs), cs, inc, ok, nil), ok)
		}
	}
}

// Block-name to index map over `blocks` from `b` to `nb`.
// local
func xaAirOptEfpBidx(blocks any, b any, nb any, acc any) any {
	if (b >= nb) {
		return acc
	} else {
		return xaAirOptEfpBidx(blocks, alWrap((b + 1)), nb, alPut(acc, xaAirBlkName(alVecRef(blocks, b)), b))
	}
}

// True when a block of `blocks` from `b` holds an `h.case` or `h.catch.enter`.
// local
func xaAirOptEfpBailP(blocks any, b any, nb any) any {
	if (b >= nb) {
		return nil
	} else if alTruthy(func() any {
		ins := xaAirBlkInsts(alVecRef(blocks, b))
		return alOr(
			xaAirOptInstsHasHcaseP(ins, 0, alLen(ins)),
			func() any {
				return xaAirOptEfpCatchP(ins, 0)
			},
		)
	}()) {
		return true
	} else {
		return xaAirOptEfpBailP(blocks, alWrap((b + 1)), nb)
	}
}

// True when an instruction of `ins` from `i` is an `h.catch.enter`.
// local
func xaAirOptEfpCatchP(ins any, i any) any {
	if (i >= alLen(ins)) {
		return nil
	} else if alEqual(alStr(xaAirInstOp(alVecRef(ins, i))), "h.catch.enter") {
		return true
	} else {
		return xaAirOptEfpCatchP(ins, alWrap((i + 1)))
	}
}

// The `val` parameters of reachable non-entry blocks in `rpo` not in `ok`, as a set.
// local
func xaAirOptEfpCands(rpo any, blocks any, ok any, acc any) any {
	if (rpo == nil) {
		return acc
	} else if (alHead(rpo) == 0) {
		return xaAirOptEfpCands(alTail(rpo), blocks, ok, acc)
	} else {
		return xaAirOptEfpCands(
			alTail(rpo),
			blocks,
			ok,
			xaAirOptEfpCandPs(xaAirBlkParams(alVecRef(blocks, alHead(rpo))), ok, acc),
		)
	}
}

// xa-air-opt-efp-cands over one parameter list.
// local
func xaAirOptEfpCandPs(ps any, ok any, acc any) any {
	if (ps == nil) {
		return acc
	} else if (alEqual(alStr(nth(1, alHead(ps))), "val") && (!(alHas(ok, nth(0, alHead(ps)))))) {
		return xaAirOptEfpCandPs(alTail(ps), ok, alPut(acc, nth(0, alHead(ps)), true))
	} else {
		return xaAirOptEfpCandPs(alTail(ps), ok, acc)
	}
}

// Map of each parameter to the operands the terminator edges of reachable blocks `rpo` pass it (`bps`: block parameters).
// local
func xaAirOptEfpIncoming(rpo any, blocks any, bps any, acc any) any {
	if (rpo == nil) {
		return acc
	} else {
		term := xaAirBlkTerm(alVecRef(blocks, alHead(rpo)))
		return xaAirOptEfpIncoming(
			alTail(rpo),
			blocks,
			bps,
			func() any { if (term == nil) { return acc }; return xaAirOptEfpOps(xaAirTermArgs(term), bps, acc) }(),
		)
	}
}

// Adds the edges of a terminator operand list `ops` (`blk-ref`, also inside `sw-arm`) to the incoming map `acc`.
// local
func xaAirOptEfpOps(ops any, bps any, acc any) any {
	if (ops == nil) {
		return acc
	} else {
		o := alHead(ops)
		if (pairp(o) && alEq(alHead(o), alSym("blk-ref"))) {
			return xaAirOptEfpOps(alTail(ops), bps, xaAirOptEfpEdge(nth(2, o), alGet(bps, nth(1, o)), acc))
		} else if (pairp(o) && alEq(alHead(o), alSym("sw-arm"))) {
			return xaAirOptEfpOps(alCons(nth(2, o), alTail(ops)), bps, acc)
		} else {
			return xaAirOptEfpOps(alTail(ops), bps, acc)
		}
	}
}

// Adds each edge argument of `args` to the incoming operands of its parameter in `ps`; a parameter left without an
// argument gets a nil operand, which no name matches.
// local
func xaAirOptEfpEdge(args any, ps any, acc any) any {
	if (!pairp(ps)) {
		return acc
	} else {
		p := nth(0, alHead(ps))
		return xaAirOptEfpEdge(
			func() any { if pairp(args) { return alTail(args) }; return nil }(),
			alTail(ps),
			alPut(acc, p, alCons(func() any { if pairp(args) { return alHead(args) }; return nil }(), alGet(acc, p))),
		)
	}
}

// True when every operand of `ops` is a variable named in `ok` or in the candidate set `cs`.
// local
func xaAirOptEfpAllP(ops any, cs any, ok any) any {
	if (ops == nil) {
		return true
	} else if (pairp(alHead(ops)) &&
		alEq(alHead(alHead(ops)), alSym("var")) &&
		(alHas(ok, nth(1, alHead(ops))) || alHas(cs, nth(1, alHead(ops))))) {
		return xaAirOptEfpAllP(alTail(ops), cs, ok)
	} else {
		return nil
	}
}

// Greatest fixpoint: drops from `cs` each candidate of `ks` without incoming edges or with an incoming operand outside
// `ok` and `cs`, rescanning until a pass drops nothing (`chg`). Returns the final candidate set.
// local
func xaAirOptEfpFix(ks any, cs any, inc any, ok any, chg any) any {
	if (ks == nil) {
		if alTruthy(chg) {
			return xaAirOptEfpFix(mapKeys(cs), cs, inc, ok, nil)
		} else {
			return cs
		}
	} else if alTruthy(func() any {
		ops := alGet(inc, alHead(ks))
		return alAnd(pairp(ops), func() any { return xaAirOptEfpAllP(ops, cs, ok) })
	}()) {
		return xaAirOptEfpFix(alTail(ks), cs, inc, ok, chg)
	} else {
		return xaAirOptEfpFix(alTail(ks), alDel(cs, alHead(ks)), inc, ok, true)
	}
}

// `ok` plus the names of `ks` that the final candidate set `cs` holds.
// local
func xaAirOptEfpMerge(ks any, cs any, ok any) any {
	if (ks == nil) {
		return ok
	} else if alHas(cs, alHead(ks)) {
		return xaAirOptEfpMerge(alTail(ks), cs, alPut(ok, alHead(ks), true))
	} else {
		return xaAirOptEfpMerge(alTail(ks), cs, ok)
	}
}

// Checks in O(B) whether any block carries the "handler" attribute (required for h.catch.enter targets).
func xaAirOptHasHandlerP(blocks any, b any, nb any) any {
	if (b >= nb) {
		return nil
	} else if alTruthy(xaAirOptTagsHasP(xaAirBlkAttrs(alVecRef(blocks, b)), "handler")) {
		return true
	} else {
		return xaAirOptHasHandlerP(blocks, alWrap((b + 1)), nb)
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
// !unique: m: !map, -> !map
func xaAirOptBuildRpoNum(rpo any, idx any, m map[any]any) map[any]any {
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

// Successor-list vector and predecessor map of blocks `b` down to 0 using `!map`, skipping catch scans without handlers.
// !unique: predsM: !map
func xaAirOptPriLoop(blocks any, b int64, blkidx any, hasHnd any, succAcc any, predsM map[any]any) any {
	if (b < 0) {
		return alCons(xaAirListToVec(succAcc), predsM)
	} else {
		blk := alVecRef(blocks, b)
		term := xaAirBlkTerm(blk)
		tedges := func() any { if (term == nil) { return nil }; return xaAirVTermEdgesLoop(xaAirTermArgs(term), blkidx, nil) }()
		alledges := func() any {
			if alTruthy(hasHnd) {
				insts := xaAirBlkInsts(blk)
				cres := xaAirVCatchEdgesInsts(insts, 0, xaAirVNinsts(insts), blkidx, nil, nil)
				if (cres == nil) {
					return tedges
				} else {
					return xaAppendFast(tedges, alHead(cres))
				}
			} else {
				return tedges
			}
		}()
		succs := xaAirVEdgesToSuccs(alledges, nil)
		return xaAirOptPriLoop(
			blocks,
			alWrap((b - 1)),
			blkidx,
			hasHnd,
			alCons(succs, succAcc),
			xaAirOptAddPredsU(b, succs, predsM),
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
		hasHnd := xaAirOptHasHandlerP(blocks, 0, nb)
		sp := xaAirOptPriLoop(blocks, alWrap((nb - 1)), blkidx, hasHnd, nil, map[any]any{})
		predsM := alTail(sp)
		rpo := xaAirOptRpoDense(blocks, blkidx, hasHnd, alHead(sp))
		idom := xaAirOptIdomDense(rpo, predsM, nb, xaAirOptRpoRank(rpo, nb))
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
		bname := xaAirBlkName(blk0)
		nblk := func() any {
			if (b == nextId) {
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
func xaAirOptInstEffWithInfo(inst any, info []any) int64 {
	attrs := xaAirInstAttrs(inst)
	opEff := xaAirVOpEff(info)
	if (attrs == nil) {
		return opEff
	} else {
		return (opEff | alTail(xaAirVAttrEffMask(attrs, 0, nil)))
	}
}

// Computes base and explicit effects; unknown opcodes conservatively have every effect.
func xaAirOptInstEffMask(inst any) int64 {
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
func xaAirOptDceDroppableP(inst any, usesM XaAirOptUseMap) bool {
	dsts := xaAirInstDsts(inst)
	if (dsts == nil) {
		return nil
	} else if (alTail(dsts) == nil) {
		return ((!(alHas(usesM, alHead(alHead(dsts))))) && alTruthy(xaAirOptDceDeadEffectsP(inst, true)))
	} else {
		return (alTruthy(xaAirOptAllDstsUnusedP(dsts, usesM)) && alTruthy(xaAirOptDceDeadEffectsP(inst, nil)))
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
		insts := xaAirBlkInsts(blk)
		term := xaAirBlkTerm(blk)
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

// Fact matching & disjointness helpers shared by AIR-H, GVN and AIR-L.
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

// Records the branch-condition descriptors the AIR-H fact pass reads from `cond-m`, keyed by each result's SSA name:
// `h.eq` as `('eq a b)` (its true edge shares the operands' facts), and the raw low-tag chain of the `case` type
// dispatch, `(l.val.bits x)` as `('bits x-op)` and `(l.and bits 7)` as `('lowtag x-op)`, so a test of that tag folds.
func xaAirOptHNoteCondSrc(condM any, opstr any, d0 any, args any) any {
	if (!(stringp(d0) && pairp(args))) {
		return condM
	} else {
		n := alLen(opstr)
		if ((n == 4) &&
			alEqual(opstr, "h.eq") &&
			pairp(alTail(args)) &&
			(alEq(xaAirVOpTag(nth(0, args)), alSym("var")) || alEq(xaAirVOpTag(nth(1, args)), alSym("var")))) {
			return alPut(condM, d0, []any{alSym("eq"), nth(0, args), nth(1, args)})
		} else if ((n == 10) && alEqual(opstr, "l.val.bits") && (alTail(args) == nil)) {
			return alPut(condM, d0, []any{alSym("bits"), alHead(args)})
		} else if ((n == 5) && alEqual(opstr, "l.and")) {
			vk := xaAirOptLKgfVarImm(args)
			src := func() any { if (pairp(vk) && alEqual(alTail(vk), 7)) { return alGet(condM, alHead(vk)) }; return nil }()
			if (pairp(src) && alEq(alHead(src), alSym("bits"))) {
				return alPut(condM, d0, []any{alSym("lowtag"), nth(1, src)})
			} else {
				return condM
			}
		} else {
			return condM
		}
	}
}

// `(x-op . k)` for an `l.eq` / `l.ne` comparing the low tag recorded for `x-op` with the constant `k`, else nil.
func xaAirOptHLowtagTest(condM any, args any) any {
	vk := xaAirOptLKgfVarImm(args)
	src := func() any { if pairp(vk) { return alGet(condM, alHead(vk)) }; return nil }()
	if (pairp(src) && alEq(alHead(src), alSym("lowtag"))) {
		return alCons(nth(1, src), alTail(vk))
	} else {
		return nil
	}
}

// Classifies the tests the AIR-H fact pass can decide, only when their operand spines support the specialized
// paths: `h.check`, `h.is`, `h.null?`, and a raw low-tag `l.eq` / `l.ne` (xa-air-opt-h-lowtag-test).
func xaAirOptHFactsInstClass(opstr any, dsts any, args any, condM any) any {
	if (!(pairp(dsts) && pairp(args))) {
		return nil
	} else if (alEqual(opstr, "h.check") && pairp(alTail(args))) {
		return alSym("check")
	} else if (alEqual(opstr, "h.is") && pairp(alTail(args))) {
		return alSym("is")
	} else if alEqual(opstr, "h.null?") {
		return alSym("null")
	} else if ((alEqual(opstr, "l.eq") || alEqual(opstr, "l.ne")) && pairp(xaAirOptHLowtagTest(condM, args))) {
		return alSym("lowtag")
	} else {
		return nil
	}
}

// `(x-op . kind)` of a classified test: the tested operand with the queried kind (`h.is`), nil (`h.null?`), or for a
// raw low-tag test the pair `(k . eq-p)` of the constant compared against and whether the test is an `l.eq`.
func xaAirOptHFactsTestSpec(class any, opstr any, args any, condM any) any {
	if alEq(class, alSym("is")) {
		return alCons(nth(1, args), xaAirVOpArg1(nth(0, args)))
	} else if alEq(class, alSym("lowtag")) {
		lt := xaAirOptHLowtagTest(condM, args)
		return alCons(alHead(lt), alCons(alTail(lt), alEqual(opstr, "l.eq")))
	} else {
		return alCons(nth(0, args), nil)
	}
}

// Returns a predicate's proven boolean result, or 'unknown when the facts cannot fold it. A raw low-tag test folds
// either way once the facts name the operand's tag (xa-air-opt-h-facts-known-tag), as a decided `h.is` does.
func xaAirOptHFactsTestTruth(class any, xf any, kind any) any {
	if alEq(class, alSym("is")) {
		if alTruthy(xaAirOptHFactsSatisfyP(xf, kind)) {
			return true
		} else if alTruthy(xaAirOptHFactsDisjointP(xf, kind)) {
			return nil
		} else {
			return alSym("unknown")
		}
	} else if alEq(class, alSym("lowtag")) {
		tg := xaAirOptHFactsKnownTag(xf)
		if (tg < 0) {
			return alSym("unknown")
		} else if alTruthy(alTail(kind)) {
			return alEqual(tg, alHead(kind))
		} else {
			return (!(alEqual(tg, alHead(kind))))
		}
	} else if alTruthy(xaAirOptHFactsIsNilP(xf)) {
		return true
	} else if alTruthy(xaAirOptHFactsNonNilP(xf)) {
		return nil
	} else {
		return alSym("unknown")
	}
}

// Records the variable tested by an unfolded `h.is` or `h.null?` so its outgoing edges can learn different facts; an
// unfolded raw low-tag test records nothing.
func xaAirOptHFactsTestSource(class any, condM any, d0 any, xOp any, kind any) any {
	if (!(alEq(xaAirVOpTag(xOp), alSym("var")))) {
		return condM
	} else if alEq(class, alSym("is")) {
		return alPut(condM, d0, []any{alSym("is"), kind, xaAirVOpArg1(xOp)})
	} else if alEq(class, alSym("null")) {
		return alPut(condM, d0, []any{alSym("null"), xaAirVOpArg1(xOp)})
	} else {
		return condM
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
		dsts := func() any { if alTruthy(first) { return xaAirInstDsts(ins) }; return dstTail }()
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
			return xaAirOptDceLiveSweep(
				blocks,
				todo,
				xaAirOptDceLiveOps(xaAirInstArgs(ins), live),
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
				return alPut(edits, b, xaAirMkBlk(
					xaAirBlkId(blk),
					xaAirBlkName(blk),
					xaAirBlkParams(blk),
					xaAirListToVec(acc),
					xaAirBlkTerm(blk),
					xaAirBlkAttrs(blk),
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
			nextInsts := xaAirBlkInsts(blk)
			term := xaAirBlkTerm(blk)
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

// Canonical ordered strict predicate of an `l.fcmp` operand list, "olt" or "ogt" (aliases included), else nil.
func xaAirOptLFmmPred(args any) any {
	p := func() any { if (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("imm-sym"))) { return alStr(xaAirVOpArg1(alHead(args))) }; return "" }()
	if (alEqual(p, "olt") || alEqual(p, "lt") || alEqual(p, "<")) {
		return "olt"
	} else if (alEqual(p, "ogt") || alEqual(p, "gt") || alEqual(p, ">")) {
		return "ogt"
	} else {
		return nil
	}
}

// The `l.fcmp` instruction of `insts` that defines `c` (scanning back from index `i`), or nil.
func xaAirOptLFmmDef(insts any, i int64, c any) any {
	if (i < 0) {
		return nil
	} else {
		ins := alVecRef(insts, i)
		ds := xaAirInstDsts(ins)
		if (pairp(ds) && alEqual(alStr(alHead(alHead(ds))), alStr(c))) {
			if alEqual(alStr(xaAirInstOp(ins)), "l.fcmp") {
				return ins
			} else {
				return nil
			}
		} else {
			return xaAirOptLFmmDef(insts, alWrap((i - 1)), c)
		}
	}
}

// Index of the only position where operand lists `xs` and `ys` (equal length) differ, else -1.
func xaAirOptLFmmDiff(xs any, ys any, i int64, k int64) int64 {
	if ((xs == nil) && (ys == nil)) {
		return k
	} else if ((xs == nil) || (ys == nil)) {
		return -1
	} else if alEqual(alHead(xs), alHead(ys)) {
		return xaAirOptLFmmDiff(alTail(xs), alTail(ys), alWrap((i + 1)), k)
	} else if (k >= 0) {
		return -1
	} else {
		return xaAirOptLFmmDiff(alTail(xs), alTail(ys), alWrap((i + 1)), i)
	}
}

// `(op p q)` computing what a `br` on `l.fcmp pred x y` passes (`tv` when true, `fv` when false), or nil.
func xaAirOptLFmmSel(pred any, x any, y any, tv any, fv any) any {
	if (alEqual(tv, x) && alEqual(fv, y)) {
		return []any{func() any { if alEqual(pred, "olt") { return "l.fmin" }; return "l.fmax" }(), x, y}
	} else if (alEqual(tv, y) && alEqual(fv, x)) {
		return []any{func() any { if alEqual(pred, "olt") { return "l.fmax" }; return "l.fmin" }(), y, x}
	} else {
		return nil
	}
}

// Copy of operand list `xs` with position `k` replaced by `op`.
func xaAirOptLFmmPut(xs any, k int64, op any, i int64, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		return xaAirOptLFmmPut(
			alTail(xs),
			k,
			op,
			alWrap((i + 1)),
			alCons(func() any { if (i == k) { return op }; return alHead(xs) }(), acc),
		)
	}
}

// `(args k1 k2)` locating the one differing operand of two operand lists: top-level position k1 (k2 = -1), or
// position k2 inside the `blk-ref` both lists hold at k1 (same target). Nil unless exactly one operand differs.
func xaAirOptLFmmPath(xs any, ys any) any {
	k1 := xaAirOptLFmmDiff(xs, ys, 0, -1)
	if (k1 < 0) {
		return nil
	} else {
		a := nth(k1, xs)
		b := nth(k1, ys)
		if (alEq(xaAirVOpTag(a), alSym("blk-ref")) &&
			alEq(xaAirVOpTag(b), alSym("blk-ref")) &&
			alEqual(xaAirVOpArg1(a), xaAirVOpArg1(b))) {
			k2 := xaAirOptLFmmDiff(xaAirVOpArg2(a), xaAirVOpArg2(b), 0, -1)
			if (k2 < 0) {
				return nil
			} else {
				return []any{xs, k1, k2}
			}
		} else {
			return []any{xs, k1, -1}
		}
	}
}

// The operand at path `p` (xa-air-opt-l-fmm-path) of operand list `xs`.
func xaAirOptLFmmAt(xs any, p any) any {
	if (nth(2, p) < 0) {
		return nth(nth(1, p), xs)
	} else {
		return nth(nth(2, p), xaAirVOpArg2(nth(nth(1, p), xs)))
	}
}

// Operand list `xs` with the operand at path `p` replaced by `op`.
func xaAirOptLFmmSet(xs any, p any, op any) any {
	k1 := nth(1, p)
	k2 := nth(2, p)
	if (k2 < 0) {
		return xaAirOptLFmmPut(xs, k1, op, 0, nil)
	} else {
		r := nth(k1, xs)
		return xaAirOptLFmmPut(
			xs,
			k1,
			[]any{alSym("blk-ref"), xaAirVOpArg1(r), xaAirOptLFmmPut(xaAirVOpArg2(r), k2, op, 0, nil)},
			0,
			nil,
		)
	}
}

// The empty, parameterless and attribute-free block the argument-free target `r` names, or nil.
func xaAirOptLFmmArm(r any, blocks any, blkidx any) any {
	bi := func() any { if (xaAirVOpArg2(r) == nil) { return alGet(blkidx, xaAirVOpArg1(r)) }; return nil }()
	if (bi == nil) {
		return nil
	} else {
		b := alVecRef(blocks, bi)
		if ((xaAirBlkParams(b) == nil) &&
			(alLen(xaAirBlkInsts(b)) == 0) &&
			(xaAirBlkAttrs(b) == nil) &&
			(!(xaAirBlkTerm(b) == nil))) {
			return b
		} else {
			return nil
		}
	}
}

// `(term-op attrs src t-args f-args path)` of the select a `br` with targets `r1` / `r2` performs (see the section
// comment), or nil: one block J reached with different arguments, or two empty arms with matching terminators.
func xaAirOptLFmmShape(r1 any, r2 any, term any, blocks any, blkidx any) any {
	if alEqual(xaAirVOpArg1(r1), xaAirVOpArg1(r2)) {
		p := xaAirOptLFmmPath([]any{r1}, []any{r2})
		if (p == nil) {
			return nil
		} else {
			return []any{"jump", nil, xaAirTermSrc(term), []any{r1}, []any{r2}, p}
		}
	} else {
		b1 := xaAirOptLFmmArm(r1, blocks, blkidx)
		b2 := func() any { if (b1 == nil) { return nil }; return xaAirOptLFmmArm(r2, blocks, blkidx) }()
		t1 := func() any { if (b2 == nil) { return nil }; return xaAirBlkTerm(b1) }()
		t2 := func() any { if (b2 == nil) { return nil }; return xaAirBlkTerm(b2) }()
		op := func() any { if (b2 == nil) { return "" }; return alStr(xaAirTermOp(t1)) }()
		if ((!(b2 == nil)) &&
			alEqual(op, alStr(xaAirTermOp(t2))) &&
			(alEqual(op, "ret") ||
				alEqual(op, "jump") ||
				alEqual(op, "tailcall") ||
				alEqual(op, "tailcall.u")) &&
			alEqual(xaAirTermAttrs(t1), xaAirTermAttrs(t2))) {
			p := xaAirOptLFmmPath(xaAirTermArgs(t1), xaAirTermArgs(t2))
			if (p == nil) {
				return nil
			} else {
				return []any{op, xaAirTermAttrs(t1), xaAirTermSrc(t1), xaAirTermArgs(t1), xaAirTermArgs(t2), p}
			}
		} else {
			return nil
		}
	}
}

// Name of the block parameter receiving the selected value at path `p` of operand list `xs` (the parameter of the
// `blk-ref` target at the inner position), or nil when the value leaves through a `ret` / `tailcall` operand.
func xaAirOptLFmmDest(xs any, p any, blocks any, blkidx any) any {
	if (nth(2, p) < 0) {
		return nil
	} else {
		bi := alGet(blkidx, xaAirVOpArg1(nth(nth(1, p), xs)))
		if (bi == nil) {
			return nil
		} else {
			return xaAirVParamName(nth(nth(2, p), xaAirBlkParams(alVecRef(blocks, bi))))
		}
	}
}

// Pushes onto `acc` the names of the parameters of `tparams` that edge arguments `as` pass `(var n)` to.
func xaAirOptLFmmFlowArgs(as any, tparams any, n any, acc any) any {
	if ((!pairp(as)) || (!pairp(tparams))) {
		return acc
	} else {
		return xaAirOptLFmmFlowArgs(
			alTail(as),
			alTail(tparams),
			n,
			func() any { if (alEq(xaAirVOpTag(alHead(as)), alSym("var")) && alEqual(xaAirVOpArg1(alHead(as)), n)) { return alCons(xaAirVParamName(alHead(tparams)), acc) }; return acc }(),
		)
	}
}

// Pushes onto `acc` the parameters that the `blk-ref` operands among `ops` pass `(var n)` to.
func xaAirOptLFmmFlowRefs(ops any, n any, blocks any, blkidx any, acc any) any {
	if (!pairp(ops)) {
		return acc
	} else {
		o := alHead(ops)
		bi := func() any { if alEq(xaAirVOpTag(o), alSym("blk-ref")) { return alGet(blkidx, xaAirVOpArg1(o)) }; return nil }()
		return xaAirOptLFmmFlowRefs(
			alTail(ops),
			n,
			blocks,
			blkidx,
			func() any { if (bi == nil) { return acc }; return xaAirOptLFmmFlowArgs(xaAirVOpArg2(o), xaAirBlkParams(alVecRef(blocks, bi)), n, acc) }(),
		)
	}
}

// Pushes onto `acc` every block parameter some terminator of blocks b..nb-1 passes `(var n)` to.
func xaAirOptLFmmFlows(blocks any, b int64, nb int64, n any, blkidx any, acc any) any {
	if (b >= nb) {
		return acc
	} else {
		tm := xaAirBlkTerm(alVecRef(blocks, b))
		return xaAirOptLFmmFlows(
			blocks,
			alWrap((b + 1)),
			nb,
			n,
			blkidx,
			func() any { if (tm == nil) { return acc }; return xaAirOptLFmmFlowRefs(xaAirTermArgs(tm), n, blocks, blkidx, acc) }(),
		)
	}
}

// True when a name of worklist `wl` reaches, through block-parameter edges, operand name `xn` or `yn`: the select is
// a loop-carried reduction. A walk past `fuel` names counts as one (keeping the branch is always correct).
func xaAirOptLFmmCarriedP(wl any, seen any, blocks any, blkidx any, xn any, yn any, fuel int64) any {
	if (wl == nil) {
		return nil
	} else if alHas(seen, alHead(wl)) {
		return xaAirOptLFmmCarriedP(alTail(wl), seen, blocks, blkidx, xn, yn, fuel)
	} else if (alEqual(alHead(wl), xn) || alEqual(alHead(wl), yn) || (fuel <= 0)) {
		return true
	} else {
		return xaAirOptLFmmCarriedP(
			xaAirOptLFmmFlows(blocks, 0, alLen(blocks), alHead(wl), blkidx, alTail(wl)),
			alPut(seen, alHead(wl), true),
			blocks,
			blkidx,
			xn,
			yn,
			alWrap((fuel - 1)),
		)
	}
}

// Set of the names worklist `wl` reaches through block-parameter edges (at most `fuel` names): where the selected
// value travels once its `br` becomes a select.
func xaAirOptLFmmReach(wl any, seen any, blocks any, blkidx any, fuel int64) any {
	if ((wl == nil) || (fuel <= 0)) {
		return seen
	} else if alHas(seen, alHead(wl)) {
		return xaAirOptLFmmReach(alTail(wl), seen, blocks, blkidx, fuel)
	} else {
		return xaAirOptLFmmReach(
			xaAirOptLFmmFlows(blocks, 0, alLen(blocks), alHead(wl), blkidx, alTail(wl)),
			alPut(seen, alHead(wl), true),
			blocks,
			blkidx,
			alWrap((fuel - 1)),
		)
	}
}

// The instruction defining SSA name `n` according to `valtbl` (checked against `blocks`), or nil for a block
// parameter, an unknown name or a stale entry.
func xaAirOptLFmmDefInst(n any, blocks any, valtbl any) any {
	ve := alGet(valtbl, n)
	bi := func() any { if pairp(ve) { return nth(3, ve) }; return nil }()
	ii := func() any { if pairp(ve) { return nth(4, ve) }; return nil }()
	insts := func() any { if (numberp(bi) && numberp(ii) && (bi >= 0) && (bi < alLen(blocks)) && (ii >= 0)) { return xaAirBlkInsts(alVecRef(blocks, bi)) }; return nil }()
	ins := func() any { if ((!(insts == nil)) && (ii < alLen(insts))) { return alVecRef(insts, ii) }; return nil }()
	ds := func() any { if (ins == nil) { return nil }; return xaAirInstDsts(ins) }()
	if (pairp(ds) && alEqual(alStr(alHead(alHead(ds))), alStr(n))) {
		return ins
	} else {
		return nil
	}
}

// Base name `n` with `h.refine` / `l.copy` renamings peeled (at most `k` steps), so one vector has one name.
func xaAirOptLFmmBase(n any, blocks any, valtbl any, k int64) any {
	ins := func() any { if (k > 0) { return xaAirOptLFmmDefInst(n, blocks, valtbl) }; return nil }()
	op := func() any { if (ins == nil) { return "" }; return alStr(xaAirInstOp(ins)) }()
	a := func() any { if (ins == nil) { return nil }; return xaAirInstArgs(ins) }()
	if ((alEqual(op, "h.refine") || alEqual(op, "l.copy")) &&
		pairp(a) &&
		alEq(xaAirVOpTag(alHead(a)), alSym("var"))) {
		return xaAirOptLFmmBase(xaAirVOpArg1(alHead(a)), blocks, valtbl, alWrap((k - 1)))
	} else {
		return n
	}
}

// Integer of immediate operand `op` when its magnitude is below 2^28, or nil: with every affine coefficient and
// constant also kept below 2^28 (xa-air-opt-l-fmm-lin-ok), no product of two of them reaches the 61-bit fixnum range.
func xaAirOptLFmmImm(op any) any {
	v := func() any { if (pairp(op) && alEq(xaAirVOpTag(op), alSym("imm-i"))) { return xaAirVOpArg1(op) }; return nil }()
	if (numberp(v) && (v < 268435456) && (v > -268435456)) {
		return v
	} else {
		return nil
	}
}

// Affine form `(root k c)` of integer operand `op`: its word is `k * U(root) + c`, U(root) the integer of a fixnum val
// root (word `8 * U`) or the word of an i64 root, through `l.val.bits`, `l.fix.word`, `h.refine`, `l.add` / `l.sub`,
// constant `l.mul` / `l.shl`, exact `l.sar`, and join parameters (xa-air-opt-l-fmm-lin-param). `(nil 0 c)` is a
// constant, nil unknown (past `fuel` levels or terms beyond 2^28). One query memoizes every name it reaches
// (xa-air-opt-l-fmm-lin-m), so a shared operand DAG costs time linear in its size.
func xaAirOptLFmmLin(op any, blocks any, blkidx any, valtbl any, fuel int64) any {
	return alHead(xaAirOptLFmmLinM(op, blocks, blkidx, valtbl, fuel, map[any]any{}))
}

// xa-air-opt-l-fmm-lin as `(form . memo)`, where `memo` maps each SSA name already analyzed to its form ('none for
// unknown).
func xaAirOptLFmmLinM(op any, blocks any, blkidx any, valtbl any, fuel int64, memo any) any {
	c := xaAirOptLFmmImm(op)
	if (!(c == nil)) {
		return alCons([]any{nil, 0, c}, memo)
	} else if ((fuel <= 0) || (!pairp(op)) || (!(alEq(xaAirVOpTag(op), alSym("var"))))) {
		return alCons(nil, memo)
	} else {
		return xaAirOptLFmmLinMemo(xaAirVOpArg1(op), blocks, blkidx, valtbl, fuel, memo)
	}
}

// `(form . memo)` of SSA name `n`: its memo entry, or xa-air-opt-l-fmm-lin-name's result recorded under `n`. The name
// is marked 'none while it is being analyzed, so a cycle through join parameters reads it as unknown.
func xaAirOptLFmmLinMemo(n any, blocks any, blkidx any, valtbl any, fuel int64, memo any) any {
	hit := alGet(memo, n)
	if (!(hit == nil)) {
		return alCons(func() any { if alEq(hit, alSym("none")) { return nil }; return hit }(), memo)
	} else {
		r := xaAirOptLFmmLinName(
			n,
			blocks,
			blkidx,
			valtbl,
			alWrap((fuel - 1)),
			alPut(memo, n, alSym("none")),
		)
		return alCons(alHead(r), alPut(alTail(r), n, func() any { if (alHead(r) == nil) { return alSym("none") }; return alHead(r) }()))
	}
}

// `(form . memo)` of SSA name `n` from its defining instruction, or as a block parameter (xa-air-opt-l-fmm-lin-param).
func xaAirOptLFmmLinName(n any, blocks any, blkidx any, valtbl any, fuel int64, memo any) any {
	ins := xaAirOptLFmmDefInst(n, blocks, valtbl)
	o := func() any { if (ins == nil) { return "" }; return alStr(xaAirInstOp(ins)) }()
	a := func() any { if (ins == nil) { return nil }; return xaAirInstArgs(ins) }()
	if (ins == nil) {
		return xaAirOptLFmmLinParam(n, blocks, blkidx, valtbl, fuel, memo)
	} else if (alEqual(o, "l.val.bits") ||
		alEqual(o, "l.fix.word") ||
		alEqual(o, "h.refine") ||
		alEqual(o, "l.copy")) {
		return xaAirOptLFmmLinM(alHead(a), blocks, blkidx, valtbl, fuel, memo)
	} else if alEqual(o, "h.const") {
		k := xaAirOptLFmmImm(alHead(a))
		return alCons(func() any { if (k == nil) { return nil }; return xaAirOptLFmmLinOk([]any{nil, 0, alWrap((8 * k))}) }(), memo)
	} else if (alEqual(o, "l.add") ||
		alEqual(o, "l.sub") ||
		alEqual(o, "l.mul") ||
		alEqual(o, "l.shl") ||
		alEqual(o, "l.sar")) {
		return xaAirOptLFmmLinBin(o, a, blocks, blkidx, valtbl, fuel, memo)
	} else {
		return alCons(nil, memo)
	}
}

// `(form . memo)` of binary AIR-L integer op `o` on operand list `a` (xa-air-opt-l-fmm-lin-arith of both forms).
func xaAirOptLFmmLinBin(o any, a any, blocks any, blkidx any, valtbl any, fuel int64, memo any) any {
	p := xaAirOptLFmmLinM(alHead(a), blocks, blkidx, valtbl, fuel, memo)
	q := xaAirOptLFmmLinM(nth(1, a), blocks, blkidx, valtbl, fuel, alTail(p))
	return alCons(xaAirOptLFmmLinOk(xaAirOptLFmmLinArith(o, alHead(p), alHead(q))), alTail(q))
}

// Affine form `l` when its coefficient and constant stay below 2^28 (so a product of two terms stays below 2^56),
// else nil.
func xaAirOptLFmmLinOk(l any) any {
	if (pairp(l) &&
		(nth(1, l) < 268435456) &&
		(nth(1, l) > -268435456) &&
		(nth(2, l) < 268435456) &&
		(nth(2, l) > -268435456)) {
		return l
	} else {
		return nil
	}
}

// Affine form of AIR-L integer op `o` (l.add, l.sub, l.mul, l.shl, l.sar) of affine operands `p` and `q`, or nil:
// products and shifts need a constant factor (shifts by at most 28), and a right shift only applies when it divides
// both terms exactly.
func xaAirOptLFmmLinArith(o any, p any, q any) any {
	if ((p == nil) || (q == nil)) {
		return nil
	} else if alEqual(o, "l.add") {
		return xaAirOptLFmmLinSum(p, q, 1)
	} else if alEqual(o, "l.sub") {
		return xaAirOptLFmmLinSum(p, q, -1)
	} else if (alEqual(o, "l.mul") && (alHead(q) == nil)) {
		return []any{alHead(p), alWrap((nth(1, p) * nth(2, q))), alWrap((nth(2, p) * nth(2, q)))}
	} else if (alEqual(o, "l.mul") && (alHead(p) == nil)) {
		return []any{alHead(q), alWrap((nth(1, q) * nth(2, p))), alWrap((nth(2, q) * nth(2, p)))}
	} else if ((!(alHead(q) == nil)) || (nth(2, q) < 0) || (nth(2, q) > 28)) {
		return nil
	} else if alEqual(o, "l.shl") {
		return []any{
			alHead(p),
			alWrap((nth(1, p) * alWrap(alShl(1, nth(2, q))))),
			alWrap((nth(2, p) * alWrap(alShl(1, nth(2, q))))),
		}
	} else if (alEqual(o, "l.sar") &&
		(alMod(nth(1, p), alWrap(alShl(1, nth(2, q)))) == 0) &&
		(alMod(nth(2, p), alWrap(alShl(1, nth(2, q)))) == 0)) {
		return []any{
			alHead(p),
			alWrap(alDiv(nth(1, p), alWrap(alShl(1, nth(2, q))))),
			alWrap(alDiv(nth(2, p), alWrap(alShl(1, nth(2, q))))),
		}
	} else {
		return nil
	}
}

// Affine `p + s * q` (s = 1 or -1) when the operands share their root or one is a constant, else nil.
func xaAirOptLFmmLinSum(p any, q any, s int64) any {
	if (alHead(q) == nil) {
		return []any{alHead(p), nth(1, p), alWrap((nth(2, p) + alWrap((s * nth(2, q)))))}
	} else if (alHead(p) == nil) {
		return []any{alHead(q), alWrap((s * nth(1, q))), alWrap((nth(2, p) + alWrap((s * nth(2, q)))))}
	} else if alEqual(alHead(p), alHead(q)) {
		k := alWrap((nth(1, p) + alWrap((s * nth(1, q)))))
		return []any{
			func() any { if (k == 0) { return nil }; return alHead(p) }(),
			k,
			alWrap((nth(2, p) + alWrap((s * nth(2, q))))),
		}
	} else {
		return nil
	}
}

// `(form . memo)` of block parameter `n`: itself as a root (`k` 8 for a val, 1 for an i64) in a loop header, an entry
// block or when its incoming values disagree, else the common form of the values its non-cold predecessors pass.
func xaAirOptLFmmLinParam(n any, blocks any, blkidx any, valtbl any, fuel int64, memo any) any {
	ve := alGet(valtbl, n)
	bi := func() any { if pairp(ve) { return nth(3, ve) }; return nil }()
	root := []any{
		n,
		func() any { if (pairp(ve) && alTruthy(xaAirVTypeIsP(nth(1, ve), "val"))) { return 8 }; return 1 }(),
		0,
	}
	tb := func() any { if (numberp(bi) && (bi >= 0) && (bi < alLen(blocks))) { return alVecRef(blocks, bi) }; return nil }()
	if ((tb == nil) || alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(tb), "loop-header"))) {
		return alCons(root, memo)
	} else {
		u := xaAirOptLFmmLinIn(
			blocks,
			0,
			alLen(blocks),
			tb,
			n,
			blkidx,
			valtbl,
			fuel,
			alCons(alSym("none"), memo),
		)
		return alCons(func() any { if (alEq(alHead(u), alSym("none")) || alEq(alHead(u), alSym("mixed"))) { return root }; return alHead(u) }(), alTail(u))
	}
}

// Unifies the affine forms of the values the terminators of the non-cold blocks b..nb-1 pass to parameter `n` of
// block `tb`, from state `st` = `(acc . memo)`: `acc` is `'none` before any value, then their common form, or `'mixed`
// once one differs.
func xaAirOptLFmmLinIn(blocks any, b int64, nb int64, tb any, n any, blkidx any, valtbl any, fuel int64, st any) any {
	if ((b >= nb) || alEq(alHead(st), alSym("mixed"))) {
		return st
	} else {
		blk := alVecRef(blocks, b)
		tm := xaAirBlkTerm(blk)
		ops := func() any {
			if ((tm == nil) || alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(blk), "cold"))) {
				return nil
			} else {
				return xaAirOptLFmmEdgeArgs(
					xaAirTermArgs(tm),
					xaAirBlkName(tb),
					xaAirOptLFmmParamPos(xaAirBlkParams(tb), n, 0),
					nil,
				)
			}
		}()
		return xaAirOptLFmmLinIn(
			blocks,
			alWrap((b + 1)),
			nb,
			tb,
			n,
			blkidx,
			valtbl,
			fuel,
			xaAirOptLFmmLinJoin(ops, blocks, blkidx, valtbl, fuel, st),
		)
	}
}

// Folds the affine forms of operands `ops` into unification state `st` (see xa-air-opt-l-fmm-lin-in).
func xaAirOptLFmmLinJoin(ops any, blocks any, blkidx any, valtbl any, fuel int64, st any) any {
	if ((!pairp(ops)) || alEq(alHead(st), alSym("mixed"))) {
		return st
	} else {
		r := xaAirOptLFmmLinM(alHead(ops), blocks, blkidx, valtbl, fuel, alTail(st))
		l := alHead(r)
		acc := alHead(st)
		return xaAirOptLFmmLinJoin(
			alTail(ops),
			blocks,
			blkidx,
			valtbl,
			fuel,
			alCons(func() any {
				if (l == nil) {
					return alSym("mixed")
				} else if alEq(acc, alSym("none")) {
					return l
				} else if alEqual(acc, l) {
					return acc
				} else {
					return alSym("mixed")
				}
			}(), alTail(r)),
		)
	}
}

// Index of the parameter named `n` in block parameter list `ps` (from `i`), or -1.
func xaAirOptLFmmParamPos(ps any, n any, i int64) int64 {
	if (!pairp(ps)) {
		return -1
	} else if alEqual(xaAirVParamName(alHead(ps)), n) {
		return i
	} else {
		return xaAirOptLFmmParamPos(alTail(ps), n, alWrap((i + 1)))
	}
}

// Pushes onto `acc` the operand at position `k` of every `blk-ref` to block `name` among terminator operands `ops`.
func xaAirOptLFmmEdgeArgs(ops any, name any, k int64, acc any) any {
	if ((!pairp(ops)) || (k < 0)) {
		return acc
	} else if (alEq(xaAirVOpTag(alHead(ops)), alSym("blk-ref")) &&
		alEqual(xaAirVOpArg1(alHead(ops)), name) &&
		(k < xaListLen(xaAirVOpArg2(alHead(ops))))) {
		return xaAirOptLFmmEdgeArgs(alTail(ops), name, k, alCons(nth(k, xaAirVOpArg2(alHead(ops))), acc))
	} else {
		return xaAirOptLFmmEdgeArgs(alTail(ops), name, k, acc)
	}
}

// Per-iteration step of induction root `r` in U(r) units: the common `c / k0` of the incoming values of `r` affine in
// `r` itself (`(r k0 c)`, a latch's update), or nil when there is none, they differ or the step is 0.
func xaAirOptLFmmIvStep(r any, k0 int64, blocks any, blkidx any, valtbl any) any {
	ve := alGet(valtbl, r)
	bi := func() any { if pairp(ve) { return nth(3, ve) }; return nil }()
	tb := func() any { if (numberp(bi) && (bi >= 0) && (bi < alLen(blocks))) { return alVecRef(blocks, bi) }; return nil }()
	pos := func() any { if (tb == nil) { return -1 }; return xaAirOptLFmmParamPos(xaAirBlkParams(tb), r, 0) }()
	ins := func() any { if (pos < 0) { return nil }; return xaAirOptLFmmAllIn(blocks, 0, alLen(blocks), xaAirBlkName(tb), pos, nil) }()
	st := xaAirOptLFmmSteps(ins, r, k0, blocks, blkidx, valtbl, alSym("none"))
	if (alEq(st, alSym("none")) || alEq(st, alSym("mixed")) || (st == 0)) {
		return nil
	} else {
		return st
	}
}

// Every operand the terminators of blocks b..nb-1 pass at position `k` to block `name`.
func xaAirOptLFmmAllIn(blocks any, b int64, nb int64, name any, k int64, acc any) any {
	if (b >= nb) {
		return acc
	} else {
		tm := xaAirBlkTerm(alVecRef(blocks, b))
		return xaAirOptLFmmAllIn(
			blocks,
			alWrap((b + 1)),
			nb,
			name,
			k,
			func() any { if (tm == nil) { return acc }; return xaAirOptLFmmEdgeArgs(xaAirTermArgs(tm), name, k, acc) }(),
		)
	}
}

// Folds the steps of the incoming values `ops` of root `r` (xa-air-opt-l-fmm-iv-step) into `acc`.
func xaAirOptLFmmSteps(ops any, r any, k0 int64, blocks any, blkidx any, valtbl any, acc any) any {
	if ((!pairp(ops)) || alEq(acc, alSym("mixed"))) {
		return acc
	} else {
		l := xaAirOptLFmmLin(alHead(ops), blocks, blkidx, valtbl, 24)
		return xaAirOptLFmmSteps(
			alTail(ops),
			r,
			k0,
			blocks,
			blkidx,
			valtbl,
			func() any {
				if ((l == nil) || (!(alEqual(alHead(l), r)))) {
					return acc
				} else if ((!(nth(1, l) == k0)) || (!(alMod(nth(2, l), k0) == 0))) {
					return alSym("mixed")
				} else if (alEq(acc, alSym("none")) || (acc == alWrap(alDiv(nth(2, l), k0)))) {
					return alWrap(alDiv(nth(2, l), k0))
				} else {
					return alSym("mixed")
				}
			}(),
		)
	}
}

// Affine byte offset `(root k c)` of memory instruction `ins` (`disp` for l.load / l.store, `idx * scale + disp` for
// l.loadx / l.storex), or nil.
func xaAirOptLFmmAddr(ins any, blocks any, blkidx any, valtbl any) any {
	o := alStr(xaAirInstOp(ins))
	a := xaAirInstArgs(ins)
	if ((alEqual(o, "l.load") || alEqual(o, "l.store")) && (!(xaAirOptLFmmImm(nth(2, a)) == nil))) {
		return []any{nil, 0, xaAirOptLFmmImm(nth(2, a))}
	} else if (alEqual(o, "l.loadx") || alEqual(o, "l.storex")) {
		l := xaAirOptLFmmLin(nth(2, a), blocks, blkidx, valtbl, 24)
		s := xaAirOptLFmmImm(nth(3, a))
		d := xaAirOptLFmmImm(nth(4, a))
		if ((l == nil) || (s == nil) || (d == nil)) {
			return nil
		} else {
			return xaAirOptLFmmLinOk([]any{alHead(l), alWrap((nth(1, l) * s)), alWrap((alWrap((nth(2, l) * s)) + d))})
		}
	} else {
		return nil
	}
}

// Pushes onto `acc` `(base addr)` (canonical base, xa-air-opt-l-fmm-addr) for every `l.store` / `l.storex` of `insts`
// from index `i` whose stored value (its last operand) is a name of set `vals`.
func xaAirOptLFmmBlkStores(insts []any, i int64, blocks any, blkidx any, vals any, valtbl any, acc any) any {
	if (i >= alLen(insts)) {
		return acc
	} else {
		ins := alVecRef(insts, i)
		op := alStr(xaAirInstOp(ins))
		a := xaAirInstArgs(ins)
		v := func() any { if ((alEqual(op, "l.store") || alEqual(op, "l.storex")) && pairp(a) && pairp(alTail(a))) { return alHead(reverse(a)) }; return nil }()
		return xaAirOptLFmmBlkStores(
			insts,
			alWrap((i + 1)),
			blocks,
			blkidx,
			vals,
			valtbl,
			func() any {
				if ((!(v == nil)) &&
					alEq(xaAirVOpTag(v), alSym("var")) &&
					alHas(vals, xaAirVOpArg1(v)) &&
					alEq(xaAirVOpTag(nth(1, a)), alSym("var"))) {
					return alCons([]any{
						xaAirOptLFmmBase(xaAirVOpArg1(nth(1, a)), blocks, valtbl, 8),
						xaAirOptLFmmAddr(ins, blocks, blkidx, valtbl),
					}, acc)
				} else {
					return acc
				}
			}(),
		)
	}
}

// xa-air-opt-l-fmm-blk-stores over blocks b..nb-1.
func xaAirOptLFmmMemScan(blocks any, b int64, nb int64, blkidx any, vals any, valtbl any, acc any) any {
	if (b >= nb) {
		return acc
	} else {
		return xaAirOptLFmmMemScan(
			blocks,
			alWrap((b + 1)),
			nb,
			blkidx,
			vals,
			valtbl,
			xaAirOptLFmmBlkStores(xaAirBlkInsts(alVecRef(blocks, b)), 0, blocks, blkidx, vals, valtbl, acc),
		)
	}
}

// `(base addr)` of every `l.load` / `l.loadx` that names of worklist `wl` are, or are computed from through
// instruction operands (at most `fuel` names, block parameters ending a path), pushed onto `acc`.
func xaAirOptLFmmLoads(wl any, seen any, blocks any, blkidx any, valtbl any, fuel int64, acc any) any {
	if ((wl == nil) || (fuel <= 0)) {
		return acc
	} else if ((alHead(wl) == nil) || alHas(seen, alHead(wl))) {
		return xaAirOptLFmmLoads(alTail(wl), seen, blocks, blkidx, valtbl, fuel, acc)
	} else {
		ins := xaAirOptLFmmDefInst(alHead(wl), blocks, valtbl)
		op := func() any { if (ins == nil) { return "" }; return alStr(xaAirInstOp(ins)) }()
		a := func() any { if (ins == nil) { return nil }; return xaAirInstArgs(ins) }()
		ld := ((alEqual(op, "l.load") || alEqual(op, "l.loadx")) &&
			pairp(alTail(a)) &&
			alEq(xaAirVOpTag(nth(1, a)), alSym("var")))
		return xaAirOptLFmmLoads(
			xaAirOptLFmmVarNames(a, alTail(wl)),
			alPut(seen, alHead(wl), true),
			blocks,
			blkidx,
			valtbl,
			alWrap((fuel - 1)),
			func() any {
				if alTruthy(ld) {
					return alCons([]any{
						xaAirOptLFmmBase(xaAirVOpArg1(nth(1, a)), blocks, valtbl, 8),
						xaAirOptLFmmAddr(ins, blocks, blkidx, valtbl),
					}, acc)
				} else {
					return acc
				}
			}(),
		)
	}
}

// Pushes onto `acc` the names of the `(var n)` operands of operand list `ops`.
func xaAirOptLFmmVarNames(ops any, acc any) any {
	if (!pairp(ops)) {
		return acc
	} else if alEq(xaAirVOpTag(alHead(ops)), alSym("var")) {
		return xaAirOptLFmmVarNames(alTail(ops), alCons(xaAirVOpArg1(alHead(ops)), acc))
	} else {
		return xaAirOptLFmmVarNames(alTail(ops), acc)
	}
}

// True when load `ld` reads, a whole positive number of iterations later, the element store `st` writes (both
// `(base addr)`): one base and root, one nonzero coefficient `k`, and `(c_st - c_ld) / (k * step)` an integer >= 1.
func xaAirOptLFmmLagP(st any, ld any, blocks any, blkidx any, valtbl any) any {
	sa := nth(1, st)
	la := nth(1, ld)
	r := func() any { if pairp(sa) { return alHead(sa) }; return nil }()
	k := func() any { if pairp(sa) { return nth(1, sa) }; return 0 }()
	ve := func() any { if (r == nil) { return nil }; return alGet(valtbl, r) }()
	dlt := func() any {
		if ((!(r == nil)) &&
			alEqual(alHead(st), alHead(ld)) &&
			pairp(la) &&
			alEqual(alHead(la), r) &&
			(nth(1, la) == k) &&
			(!(k == 0))) {
			return xaAirOptLFmmIvStep(
				r,
				func() any { if (pairp(ve) && alTruthy(xaAirVTypeIsP(nth(1, ve), "val"))) { return 8 }; return 1 }(),
				blocks,
				blkidx,
				valtbl,
			)
		} else {
			return nil
		}
	}()
	u := func() any { if (dlt == nil) { return 0 }; return alWrap((k * dlt)) }()
	d := func() any { if (dlt == nil) { return 0 }; return alWrap((nth(2, sa) - nth(2, la))) }()
	return ((!(u == 0)) && (alMod(d, u) == 0) && (alWrap(alDiv(d, u)) >= 1))
}

// True when some store of `sts` and load of `lds` satisfy xa-air-opt-l-fmm-lag-p.
func xaAirOptLFmmAnyLagP(sts any, lds any, allLds any, blocks any, blkidx any, valtbl any) any {
	if (!pairp(sts)) {
		return nil
	} else if (!pairp(lds)) {
		return xaAirOptLFmmAnyLagP(alTail(sts), allLds, allLds, blocks, blkidx, valtbl)
	} else if alTruthy(xaAirOptLFmmLagP(alHead(sts), alHead(lds), blocks, blkidx, valtbl)) {
		return true
	} else {
		return xaAirOptLFmmAnyLagP(sts, alTail(lds), allLds, blocks, blkidx, valtbl)
	}
}

// True when the select is carried through memory: a value it reaches (xa-air-opt-l-fmm-reach from `dst`) is stored to
// an element that a load feeding operand `x` or `y` reads on a later iteration of the store's induction variable
// (xa-air-opt-l-fmm-lag-p: a projected Gauss-Seidel sweep reads v[i-1] after writing v[i] = max(...) on the iteration
// before). A select would put its latency on that recurrence every iteration, while a predicted branch whose taken arm
// is a fresh load breaks the chain; an in-place v[i] = min(v[i], d) or a store to other elements keeps its select.
func xaAirOptLFmmMemCarriedP(blocks any, blkidx any, valtbl any, dst any, x any, y any) any {
	vals := xaAirOptLFmmReach([]any{dst}, map[any]any{}, blocks, blkidx, 64)
	sts := xaAirOptLFmmMemScan(blocks, 0, alLen(blocks), blkidx, vals, valtbl, nil)
	lds := func() any {
		if pairp(sts) {
			return xaAirOptLFmmLoads(
				xaAirOptLFmmVarNames([]any{x, y}, nil),
				map[any]any{},
				blocks,
				blkidx,
				valtbl,
				96,
				nil,
			)
		} else {
			return nil
		}
	}()
	return xaAirOptLFmmAnyLagP(sts, lds, lds, blocks, blkidx, valtbl)
}

// `(sel shape fcmp-inst)` when block `blk` ends in a fusable min/max `br` (see the section comment), else nil.
func xaAirOptLFmmMatch(blk any, blocks any, blkidx any, valtbl any) any {
	term := xaAirBlkTerm(blk)
	targs := func() any { if ((!(term == nil)) && alEqual(alStr(xaAirTermOp(term)), "br")) { return xaAirTermArgs(term) }; return nil }()
	shp := func() any {
		if (pairp(targs) &&
			(xaListLen(targs) == 3) &&
			alEq(xaAirVOpTag(nth(0, targs)), alSym("var")) &&
			alEq(xaAirVOpTag(nth(1, targs)), alSym("blk-ref")) &&
			alEq(xaAirVOpTag(nth(2, targs)), alSym("blk-ref"))) {
			return xaAirOptLFmmShape(nth(1, targs), nth(2, targs), term, blocks, blkidx)
		} else {
			return nil
		}
	}()
	insts := xaAirBlkInsts(blk)
	ci := func() any { if (shp == nil) { return nil }; return xaAirOptLFmmDef(insts, alWrap((alLen(insts) - 1)), xaAirVOpArg1(nth(0, targs))) }()
	cargs := func() any { if (ci == nil) { return nil }; return xaAirInstArgs(ci) }()
	pred := func() any { if ((ci == nil) || (!(xaListLen(cargs) == 3))) { return nil }; return xaAirOptLFmmPred(cargs) }()
	tv := func() any { if (pred == nil) { return nil }; return xaAirOptLFmmAt(nth(3, shp), nth(5, shp)) }()
	fv := func() any { if (pred == nil) { return nil }; return xaAirOptLFmmAt(nth(4, shp), nth(5, shp)) }()
	if ((!(pred == nil)) &&
		alEq(xaAirVOpTag(tv), alSym("var")) &&
		alEq(xaAirVOpTag(fv), alSym("var")) &&
		alTruthy(xaAirVTypeIsP(xaAirVOpType(tv, valtbl), "f64")) &&
		alTruthy(xaAirVTypeIsP(xaAirVOpType(fv, valtbl), "f64"))) {
		sel := xaAirOptLFmmSel(pred, nth(1, cargs), nth(2, cargs), tv, fv)
		dst := func() any { if (sel == nil) { return nil }; return xaAirOptLFmmDest(nth(3, shp), nth(5, shp), blocks, blkidx) }()
		if (sel == nil) {
			return nil
		} else if ((!(dst == nil)) &&
			alTruthy(xaAirOptLFmmCarriedP(
				[]any{dst},
				map[any]any{},
				blocks,
				blkidx,
				xaAirVOpArg1(nth(1, cargs)),
				xaAirVOpArg1(nth(2, cargs)),
				64,
			))) {
			return nil
		} else if ((!(dst == nil)) &&
			alTruthy(xaAirOptLFmmMemCarriedP(blocks, blkidx, valtbl, dst, nth(1, cargs), nth(2, cargs)))) {
			return nil
		} else {
			return []any{sel, shp, ci}
		}
	} else {
		return nil
	}
}

// Block `blk` rewritten for match `m` (xa-air-opt-l-fmm-match): the select appended as `(= (nm f64) (op p q))` and
// the `br` replaced by the arms' common terminator taking `nm` at the differing operand.
func xaAirOptLFmmRewrite(blk any, m any, nm any) any {
	sel := nth(0, m)
	shp := nth(1, m)
	insts := xaAirBlkInsts(blk)
	si := xaAirMkInst(
		[]any{[]any{nm, "f64"}},
		nth(0, sel),
		[]any{nth(1, sel), nth(2, sel)},
		nil,
		xaAirInstSrc(nth(2, m)),
		nil,
	)
	return xaAirMkBlk(
		xaAirBlkId(blk),
		xaAirBlkName(blk),
		xaAirBlkParams(blk),
		xaAirOptLicmVecAppend(insts, 0, alLen(insts), []any{si}, nil),
		xaAirMkTerm(
			nth(0, shp),
			xaAirOptLFmmSet(nth(3, shp), nth(5, shp), []any{alSym("var"), nm}),
			nth(2, shp),
			nth(1, shp),
		),
		xaAirBlkAttrs(blk),
	)
}

// First `(name . n)` with name `fmm_<n>` (n counting up) unused by the value table and the block index.
func xaAirOptLFmmFresh(n int64, valtbl any, blkidx any) any {
	nm := alCat("fmm_", alStr(n))
	if ((!(alGet(valtbl, nm) == nil)) || (!(alGet(blkidx, nm) == nil))) {
		return xaAirOptLFmmFresh(alWrap((n + 1)), valtbl, blkidx)
	} else {
		return alCons(nm, n)
	}
}

// Rewrites every fusable block from index `b` on: `(blocks-in-order . changed)`.
func xaAirOptLFmmScan(blocks any, b int64, nb int64, valtbl any, blkidx any, n int64, acc any, changed any) any {
	if (b >= nb) {
		return alCons(reverse(acc), changed)
	} else {
		blk := alVecRef(blocks, b)
		m := xaAirOptLFmmMatch(blk, blocks, blkidx, valtbl)
		if (m == nil) {
			return xaAirOptLFmmScan(blocks, alWrap((b + 1)), nb, valtbl, blkidx, n, alCons(blk, acc), changed)
		} else {
			nr := xaAirOptLFmmFresh(n, valtbl, blkidx)
			return xaAirOptLFmmScan(
				blocks,
				alWrap((b + 1)),
				nb,
				valtbl,
				blkidx,
				alWrap((alTail(nr) + 1)),
				alCons(xaAirOptLFmmRewrite(blk, m, alHead(nr)), acc),
				true,
			)
		}
	}
}

// Fuses every branchy f64 min/max `br` of `fn` into l.fmin / l.fmax. It runs on the cleaned CFG (after
// xa-air-opt-l-fn-core: threaded joins, no dead arm code); a rewrite only drops edges (a duplicate one, or the edges to
// two arms the block replicates), so block ids stay valid. Arms left without a predecessor are pruned, and DCE drops
// each `l.fcmp` the `br` was its only use of.
func xaAirOptLFminmaxFn(fn any) any {
	blocks := xaAirFnBlocks(fn)
	if (alLen(blocks) <= 1) {
		return fn
	} else {
		r := xaAirOptLFmmScan(blocks, 0, alLen(blocks), xaAirFnValtbl(fn), xaAirFnBlkidx(fn), 0, nil, nil)
		if (alTail(r) == nil) {
			return fn
		} else {
			return xaAirOptDceFn(xaAirOptPruneUnreachable(xaAirOptRebuildFnBi(fn, xaAirListToVec(alHead(r)), xaAirFnBlkidx(fn))))
		}
	}
}

// Counts incoming edges into `!map` `pm` for every `blk-ref` operand in `args`, including the target each `sw-arm` wraps.
// !unique: pm: !map, -> !map
func xaAirOptLDpCountOps(args any, blkidx any, pm map[any]any) map[any]any {
	if (!pairp(args)) {
		return pm
	} else {
		o := alHead(args)
		tag := xaAirVOpTag(o)
		bref := func() any { if alEq(tag, alSym("sw-arm")) { return xaAirVOpArg2(o) }; return o }()
		tname := func() any { if (pairp(bref) && alEq(xaAirVOpTag(bref), alSym("blk-ref"))) { return xaAirVOpArg1(bref) }; return nil }()
		tid := func() any { if (tname == nil) { return nil }; return alGet(blkidx, tname) }()
		return xaAirOptLDpCountOps(
			alTail(args),
			blkidx,
			func() any {
				if (tid == nil) {
					return pm
				} else {
					c := alGet(pm, tid)
					return alPut(pm, tid, alWrap((func() any { if (c == nil) { return 0 }; return c }() + 1)))
				}
			}(),
		)
	}
}

// Scans instructions i..n-1 of a block to count abnormal edges (`h.case`/`h.catch.enter`) into `!map` `pm`.
// !unique: pm: !map, -> !map
func xaAirOptLDpCountInsts(insts []any, i int64, n int64, blkidx any, pm map[any]any) map[any]any {
	if (i >= n) {
		return pm
	} else {
		ins := alVecRef(insts, i)
		op0 := xaAirInstOp(ins)
		op := func() any { if stringp(op0) { return op0 }; return alStr(op0) }()
		return xaAirOptLDpCountInsts(
			insts,
			alWrap((i + 1)),
			n,
			blkidx,
			func() any {
				if ((alLen(op) > 1) &&
					(alAt(op, 0) == 104) &&
					(alEqual(op, "h.case") || alEqual(op, "h.catch.enter"))) {
					return xaAirOptLDpCountOps(xaAirInstArgs(ins), blkidx, pm)
				} else {
					return pm
				}
			}(),
		)
	}
}

// Counts all incoming CFG edges for blocks b..nb-1 into `!map` `pm`; entry (0) and handler blocks are pinned to >= 2.
// !unique: pm: !map, -> !map
func xaAirOptLDpPredCounts(blocks []any, b int64, nb int64, blkidx any, pm map[any]any) map[any]any {
	if (b >= nb) {
		return pm
	} else {
		blk := alVecRef(blocks, b)
		insts := xaAirBlkInsts(blk)
		tm := xaAirBlkTerm(blk)
		var pm1 map[any]any = xaAirOptLDpCountInsts(
			insts,
			0,
			alLen(insts),
			blkidx,
			func() any { if ((b == 0) || alTruthy(xaAirOptTagsHasP(xaAirBlkAttrs(blk), "handler"))) { return alPut(pm, b, 2) }; return pm }(),
		) // !unique
		return xaAirOptLDpPredCounts(
			blocks,
			alWrap((b + 1)),
			nb,
			blkidx,
			func() any { if (tm == nil) { return pm1 }; return xaAirOptLDpCountOps(xaAirTermArgs(tm), blkidx, pm1) }(),
		)
	}
}

// True when SSA var `vx` is defined strictly after `vy` in RPO/instruction order (so `vy` dominates `vx`).
func xaAirOptLDpAfterP(vx any, vy any, valtbl any, rpoPos any) any {
	ex := xaAirVValEntry(vx, valtbl)
	ey := xaAirVValEntry(vy, valtbl)
	if ((ex == nil) || (ey == nil)) {
		return nil
	} else {
		rx := xaAirOptRnGet(rpoPos, nth(3, ex))
		ry := xaAirOptRnGet(rpoPos, nth(3, ey))
		return ((!(rx == nil)) && (!(ry == nil)) && ((rx > ry) || ((rx == ry) && (nth(4, ex) > nth(4, ey)))))
	}
}

// True when SSA var `v` has plain `i64` type and no special refinement facts.
func xaAirOptLDpPlainI64P(v any, valtbl any) any {
	e := xaAirVValEntry(v, valtbl)
	return alAnd(
		(!(e == nil)),
		func() any {
			return alAnd(xaAirVTypeIsP(nth(1, e), "i64"), func() any { return (nth(2, e) == nil) })
		},
	)
}

// Chooses `(from-var . rep-opnd)` for an `a == b` branch predicate on plain `i64` operands, else nil.
func xaAirOptLDpEqPair(a any, b any, valtbl any, rpoPos any) any {
	ta := xaAirVOpTag(a)
	tb := xaAirVOpTag(b)
	if (alEq(ta, alSym("var")) &&
		alEq(tb, alSym("imm-i")) &&
		alTruthy(func() any {
			k := xaAirVOpArg1(b)
			return alAnd(
				numberp(k),
				func() any {
					return alAnd((!f64p(k)), func() any { return xaAirLFixnumFits(k) })
				},
			)
		}()) &&
		alTruthy(xaAirOptLDpPlainI64P(xaAirVOpArg1(a), valtbl))) {
		return alCons(xaAirVOpArg1(a), b)
	} else if (alEq(tb, alSym("var")) &&
		alEq(ta, alSym("imm-i")) &&
		alTruthy(func() any {
			k := xaAirVOpArg1(a)
			return alAnd(
				numberp(k),
				func() any {
					return alAnd((!f64p(k)), func() any { return xaAirLFixnumFits(k) })
				},
			)
		}()) &&
		alTruthy(xaAirOptLDpPlainI64P(xaAirVOpArg1(b), valtbl))) {
		return alCons(xaAirVOpArg1(b), a)
	} else if (alEq(ta, alSym("var")) &&
		alEq(tb, alSym("var")) &&
		alTruthy(func() any {
			va := xaAirVOpArg1(a)
			vb := xaAirVOpArg1(b)
			return alAnd(
				(!(alEqual(va, vb))),
				func() any {
					return alAnd(xaAirOptLDpPlainI64P(va, valtbl), func() any { return xaAirOptLDpPlainI64P(vb, valtbl) })
				},
			)
		}())) {
		va := xaAirVOpArg1(a)
		vb := xaAirVOpArg1(b)
		if alTruthy(xaAirOptLDpAfterP(va, vb, valtbl, rpoPos)) {
			return alCons(va, b)
		} else if alTruthy(xaAirOptLDpAfterP(vb, va, valtbl, rpoPos)) {
			return alCons(vb, a)
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// True when instruction `(op attrs)` is an AIR-L/SIMD non-call op that cannot trigger GC (plain ALU, load, store, etc.).
func xaAirOptLDpNoncallNogcP(op any, attrs any) any {
	return alAnd(
		(!alTruthy(xaAirOptGvnSpecialAttrsP(attrs))),
		func() any {
			return alAnd(
				(alLen(op) >= 3),
				func() any {
					return alAnd(
						((alAt(op, 0) == 108) || (alAt(op, 0) == 118)),
						func() any {
							return alAnd(
								(alAt(op, 1) == 46),
								func() any {
									return func() any {
										info := xaAirOpInfo(op)
										return ((!(info == nil)) &&
											alEqual(nth(0, info), "l") &&
											((nth(4, info) & 156) == 0) &&
											((nth(5, info) & 193) == 0) &&
											(!(alEqual(op, "l.gc.check"))) &&
											(!(alEqual(op, "l.store.wb"))) &&
											(!(alEqual(op, "l.sys"))))
									}()
								},
							)
						},
					)
				},
			)
		},
	)
}

// True when `call.rt` has explicit `("nogc" t)`, zero GC/alloc/io effects, and no safepoint attribute.
func xaAirOptLDpNogcCallP(op any, attrs any) any {
	return alAnd(
		alEqual(op, "call.rt"),
		func() any {
			return alAnd(
				pairp(attrs),
				func() any {
					return alAnd(
						func() any {
							ng := xaAirVGetAttr(attrs, "nogc")
							return ((!(ng == nil)) && (!(alTail(ng) == nil)))
						}(),
						func() any {
							return (((alTail(xaAirVAttrEffMask(attrs, 0, nil)) & 28) == 0) &&
								(!(alTruthy(xaAirVHasAttrP(attrs, "safepoint")))))
						},
					)
				},
			)
		},
	)
}

// Key for pure `l.ptr.add` (base var + offset var/imm) or nil.
func xaAirOptLDpPtrKey(args any) any {
	if (!(pairp(args) && pairp(alTail(args)))) {
		return nil
	} else {
		a := alHead(args)
		b := nth(1, args)
		if (!(alEq(xaAirVOpTag(a), alSym("var")))) {
			return nil
		} else {
			bn := xaAirVOpArg1(a)
			tb := xaAirVOpTag(b)
			if alEq(tb, alSym("var")) {
				return alCat("v", alStr(alLen(bn)), ":", bn, xaAirVOpArg1(b))
			} else if alEq(tb, alSym("imm-i")) {
				return alCat("i", alStr(xaAirVOpArg1(b)), ":", bn)
			} else {
				return nil
			}
		}
	}
}

// Key for pure `l.add` of an `i64` var and a small integer immediate, else nil.
func xaAirOptLDpAddKey(args any) any {
	if (!(pairp(args) && pairp(alTail(args)))) {
		return nil
	} else {
		a := alHead(args)
		b := nth(1, args)
		if (alEq(xaAirVOpTag(a), alSym("var")) &&
			alEq(xaAirVOpTag(b), alSym("imm-i")) &&
			numberp(xaAirVOpArg1(b)) &&
			(!f64p(xaAirVOpArg1(b)))) {
			return alCat(alStr(xaAirVOpArg1(b)), ":", xaAirVOpArg1(a))
		} else if (alEq(xaAirVOpTag(b), alSym("var")) &&
			alEq(xaAirVOpTag(a), alSym("imm-i")) &&
			numberp(xaAirVOpArg1(a)) &&
			(!f64p(xaAirVOpArg1(a)))) {
			return alCat(alStr(xaAirVOpArg1(a)), ":", xaAirVOpArg1(b))
		} else {
			return nil
		}
	}
}

// Applies both global CSE substitutions (`gsubst`) and local path-conditioned substitutions (`lsubst`) to `ins`.
func xaAirOptLDpSubstInst(ins any, gsubst any, lsubst any) any {
	i1 := func() any { if (alLen(gsubst) == 0) { return ins }; return xaAirOptSubstInst(ins, gsubst) }()
	if (alLen(lsubst) == 0) {
		return i1
	} else {
		return xaAirOptSubstInst(i1, lsubst)
	}
}

// Applies both `gsubst` and `lsubst` to terminator `term`.
func xaAirOptLDpSubstTerm(term any, gsubst any, lsubst any) any {
	t1 := func() any { if (alLen(gsubst) == 0) { return term }; return xaAirOptSubstTerm(term, gsubst) }()
	if (alLen(lsubst) == 0) {
		return t1
	} else {
		return xaAirOptSubstTerm(t1, lsubst)
	}
}

// Records `ubnd` and `add1-of-zext32` metadata for a kept `l.add` instruction on `i64`.
func xaAirOptLDpAddMeta(d0 any, args any, ubnd any, zext32 any, add1 any) any {
	a := alHead(args)
	b := nth(1, args)
	av := func() any { if alEq(xaAirVOpTag(a), alSym("var")) { return xaAirVOpArg1(a) }; return nil }()
	bv := func() any { if alEq(xaAirVOpTag(b), alSym("var")) { return xaAirVOpArg1(b) }; return nil }()
	ai := func() any { if alEq(xaAirVOpTag(a), alSym("imm-i")) { return xaAirVOpArg1(a) }; return nil }()
	bi := func() any { if alEq(xaAirVOpTag(b), alSym("imm-i")) { return xaAirVOpArg1(b) }; return nil }()
	baseV := func() any {
		if ((!(av == nil)) && numberp(bi) && (!f64p(bi))) {
			return av
		} else if ((!(bv == nil)) && numberp(ai) && (!f64p(ai))) {
			return bv
		} else {
			return nil
		}
	}()
	cImm := func() any {
		if ((!(av == nil)) && numberp(bi) && (!f64p(bi))) {
			return bi
		} else if ((!(bv == nil)) && numberp(ai) && (!f64p(ai))) {
			return ai
		} else {
			return nil
		}
	}()
	ub0 := func() any { if (baseV == nil) { return nil }; return alGet(ubnd, baseV) }()
	ubnd1 := func() any { if ((!(ub0 == nil)) && (cImm >= 0) && ((ub0 + cImm) <= 4294967295)) { return alPut(ubnd, d0, (ub0 + cImm)) }; return ubnd }()
	add11 := func() any { if ((!(baseV == nil)) && (cImm == 1) && alHas(zext32, baseV)) { return alPut(add1, d0, baseV) }; return add1 }()
	return alCons(ubnd1, add11)
}

// True when `(op args)` produces a value proven in `[0, 4294967295]` (u32-bounded).
func xaAirOptLDpU32OpP(op any, args any, valtbl any) any {
	return alOr(
		alAnd(
			alEqual(op, "l.zext"),
			func() any {
				return alAnd(
					pairp(args),
					func() any {
						return alAnd(
							pairp(alTail(args)),
							func() any {
								return func() any {
									sty := alStr(xaAirVOpType(nth(1, args), valtbl))
									return (alEqual(sty, "i32") || alEqual(sty, "i16") || alEqual(sty, "i8") || alEqual(sty, "b1"))
								}()
							},
						)
					},
				)
			},
		),
		func() any {
			return alAnd(
				alEqual(op, "l.and"),
				func() any {
					return alAnd(
						pairp(args),
						func() any {
							return alAnd(
								pairp(alTail(args)),
								func() any {
									return func() any {
										b := nth(1, args)
										return (alEq(xaAirVOpTag(b), alSym("imm-i")) &&
											numberp(xaAirVOpArg1(b)) &&
											(!f64p(xaAirVOpArg1(b))) &&
											(xaAirVOpArg1(b) >= 0) &&
											(xaAirVOpArg1(b) <= 4294967295))
									}()
								},
							)
						},
					)
				},
			)
		},
	)
}

// Empty 8-slot dom-prop state `#(lsubst ubnd zext32 add1 ptr-m add-m cmp-m srng)`.
// local
func xaAirOptLDpEmptySt() any {
	return []any{
		map[any]any{},
		map[any]any{},
		map[any]any{},
		map[any]any{},
		map[any]any{},
		map[any]any{},
		map[any]any{},
		map[any]any{},
	}
}

// True when no instruction in `insts[i..n)` can trigger GC or a safepoint (allows preserving `ptr-m` across `idom`).
// local
func xaAirOptLDpBlkNogcP(insts []any, i int64, n int64) any {
	if (i >= n) {
		return true
	} else {
		ins := alVecRef(insts, i)
		op := alStr(xaAirInstOp(ins))
		attrs := xaAirInstAttrs(ins)
		if (alTruthy(xaAirOptLDpNoncallNogcP(op, attrs)) || alTruthy(xaAirOptLDpNogcCallP(op, attrs))) {
			return xaAirOptLDpBlkNogcP(insts, alWrap((i + 1)), n)
		} else {
			return nil
		}
	}
}

// True when every block in `blocks[b..nb)` is completely GC-free (no safepoints, allocs, or GC calls).
// local
func xaAirOptLDpFnNogcP(blocks []any, b int64, nb int64) any {
	if (b >= nb) {
		return true
	} else {
		insts := xaAirBlkInsts(alVecRef(blocks, b))
		if alTruthy(xaAirOptLDpBlkNogcP(insts, 0, alLen(insts))) {
			return xaAirOptLDpFnNogcP(blocks, alWrap((b + 1)), nb)
		} else {
			return nil
		}
	}
}

// Strips mutable CSE maps from `st`; keeps pure `ptr-m`/`add-m` across `idom`/loops only in GC-free `no-tc` functions.
// local
func xaAirOptLDpPureSt(st any, nogcNotcP any) any {
	return []any{
		alAt(st, 0),
		alAt(st, 1),
		alAt(st, 2),
		alAt(st, 3),
		func() any { if alTruthy(nogcNotcP) { return alAt(st, 4) }; return map[any]any{} }(),
		func() any { if alTruthy(nogcNotcP) { return alAt(st, 5) }; return map[any]any{} }(),
		alAt(st, 6),
		alAt(st, 7),
	}
}

// True when `opnd` is an `i64` SSA variable or signed 64-bit integer immediate.
func xaAirOptLDpI64OpP(opnd any, valtbl any) any {
	tg := xaAirVOpTag(opnd)
	if alEq(tg, alSym("imm-i")) {
		return xaAirOptKbWordP(xaAirVOpArg1(opnd))
	} else if alEq(tg, alSym("var")) {
		return xaAirVTypeIsP(xaAirVValType(xaAirVOpArg1(opnd), valtbl), "i64")
	} else {
		return nil
	}
}

// Signed interval `(lo . hi)` (nil = unbounded) for an `i64` operand under `srng`, else nil.
func xaAirOptLDpOpSrng(opnd any, srng any) any {
	tg := xaAirVOpTag(opnd)
	if alEq(tg, alSym("imm-i")) {
		k := xaAirVOpArg1(opnd)
		if alTruthy(xaAirOptKbWordP(k)) {
			return alCons(k, k)
		} else {
			return nil
		}
	} else if alEq(tg, alSym("var")) {
		return alGet(srng, xaAirVOpArg1(opnd))
	} else {
		return nil
	}
}

// Intersects `[nlo, nhi]` into `srng[vn]` (ignoring contradictory intervals where `lo > hi`).
func xaAirOptLDpSrngTighten(srng any, vn any, nlo any, nhi any) any {
	if ((nlo == nil) && (nhi == nil)) {
		return srng
	} else {
		old := alGet(srng, vn)
		olo := func() any { if (old == nil) { return nil }; return alHead(old) }()
		ohi := func() any { if (old == nil) { return nil }; return alTail(old) }()
		lo := func() any {
			if (olo == nil) {
				return nlo
			} else if (nlo == nil) {
				return olo
			} else if (nlo > olo) {
				return nlo
			} else {
				return olo
			}
		}()
		hi := func() any {
			if (ohi == nil) {
				return nhi
			} else if (nhi == nil) {
				return ohi
			} else if (nhi < ohi) {
				return nhi
			} else {
				return ohi
			}
		}()
		if ((!(lo == nil)) && (!(hi == nil)) && (lo > hi)) {
			return srng
		} else {
			return alPut(srng, vn, alCons(lo, hi))
		}
	}
}

// Wrapping-safe signed interval shift by constant `delta` (`var + delta` on 64-bit signed i64).
// Pre-checks operand bounds before adding so intermediate sums never exceed signed 64-bit range.
// local
func xaAirOptLDpSrngShift(old any, delta any) any {
	if ((old == nil) || (!alTruthy(xaAirOptKbWordP(delta)))) {
		return nil
	} else {
		olo := alHead(old)
		ohi := alTail(old)
		if (((!(olo == nil)) && (!alTruthy(xaAirOptKbWordP(olo)))) ||
			((!(ohi == nil)) && (!alTruthy(xaAirOptKbWordP(ohi)))) ||
			((!(olo == nil)) && (!(ohi == nil)) && (olo > ohi))) {
			return nil
		} else if (delta == 0) {
			return old
		} else if (delta < 0) {
			if ((!(olo == nil)) && (olo >= (-9223372036854775808 - delta))) {
				lo := (olo + delta)
				hi := func() any { if (ohi == nil) { return (9223372036854775807 + delta) }; return (ohi + delta) }()
				if (lo <= hi) {
					return alCons(lo, hi)
				} else {
					return nil
				}
			} else {
				return nil
			}
		} else {
			if ((!(ohi == nil)) && (ohi <= (9223372036854775807 - delta))) {
				lo := func() any { if (olo == nil) { return (-9223372036854775808 + delta) }; return (olo + delta) }()
				hi := (ohi + delta)
				if (lo <= hi) {
					return alCons(lo, hi)
				} else {
					return nil
				}
			} else {
				return nil
			}
		}
	}
}

// Updates `srng` for one `i64`-producing instruction (`l.add`/`l.sub`/`l.and`/`l.zext`/`l.shl`/`l.shr`/`l.ctz`/`l.clz`/`l.popcnt`).
func xaAirOptLDpSrngInst(d0 any, op any, args any, valtbl any, srng any) any {
	c2 := func() any { if ((alLen(op) >= 5) && (alAt(op, 0) == 108) && (alAt(op, 1) == 46)) { return alAt(op, 2) }; return 0 }()
	if (!((c2 == 97) ||
		(c2 == 115) ||
		(c2 == 122) ||
		(c2 == 99) ||
		(c2 == 112) ||
		(c2 == 110) ||
		(c2 == 118))) {
		return srng
	} else if alEqual(op, "l.val.bits") {
		if (pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("var"))) {
			vn := xaAirVOpArg1(alHead(args))
			fs := xaAirVValFacts(vn, valtbl)
			rg := func() any { if alTruthy(xaAirVHasFactP(fs, "fix")) { return xaAirOptKbParamRng(fs) }; return nil }()
			if ((!(rg == nil)) &&
				((alHead(rg) * 8) >= -9223372036854775808) &&
				((alTail(rg) * 8) <= 9223372036854775807)) {
				return alPut(srng, d0, alCons((alHead(rg) * 8), (alTail(rg) * 8)))
			} else {
				return srng
			}
		} else {
			return srng
		}
	} else if (alEqual(op, "l.ctz") || alEqual(op, "l.clz") || alEqual(op, "l.popcnt")) {
		return alPut(srng, d0, alCons(0, 64))
	} else if (alEqual(op, "l.neg") && pairp(args)) {
		old := xaAirOptLDpOpSrng(alHead(args), srng)
		if ((!(old == nil)) &&
			(!(alHead(old) == nil)) &&
			(!(alTail(old) == nil)) &&
			(alHead(old) > -9223372036854775808)) {
			return alPut(srng, d0, alCons((0 - alTail(old)), (0 - alHead(old))))
		} else {
			return srng
		}
	} else if (!(pairp(args) && pairp(alTail(args)))) {
		return srng
	} else if (alEqual(op, "l.add") || alEqual(op, "l.sub")) {
		a := alHead(args)
		b := nth(1, args)
		subP := alEqual(op, "l.sub")
		ta := xaAirVOpTag(a)
		tb := xaAirVOpTag(b)
		if (alEq(ta, alSym("imm-i")) &&
			alEq(tb, alSym("imm-i")) &&
			alTruthy(xaAirOptKbWordP(xaAirVOpArg1(a))) &&
			alTruthy(xaAirOptKbWordP(xaAirVOpArg1(b)))) {
			v := xaAirOptKbWrap(func() any { if alTruthy(subP) { return (xaAirVOpArg1(a) - xaAirVOpArg1(b)) }; return (xaAirVOpArg1(a) + xaAirVOpArg1(b)) }())
			return alPut(srng, d0, alCons(v, v))
		} else if (alEq(ta, alSym("var")) &&
			alEq(tb, alSym("imm-i")) &&
			alTruthy(xaAirOptKbWordP(xaAirVOpArg1(b)))) {
			k := xaAirVOpArg1(b)
			r := func() any {
				if (alTruthy(subP) && (k == -9223372036854775808)) {
					return nil
				} else {
					return xaAirOptLDpSrngShift(
						alGet(srng, xaAirVOpArg1(a)),
						func() any { if alTruthy(subP) { return (0 - k) }; return k }(),
					)
				}
			}()
			if (r == nil) {
				return srng
			} else {
				return alPut(srng, d0, r)
			}
		} else if ((!alTruthy(subP)) &&
			alEq(tb, alSym("var")) &&
			alEq(ta, alSym("imm-i")) &&
			alTruthy(xaAirOptKbWordP(xaAirVOpArg1(a)))) {
			r := xaAirOptLDpSrngShift(alGet(srng, xaAirVOpArg1(b)), xaAirVOpArg1(a))
			if (r == nil) {
				return srng
			} else {
				return alPut(srng, d0, r)
			}
		} else if (alEq(ta, alSym("var")) && alEq(tb, alSym("var"))) {
			r := xaAirOptLDpSrngBinop(subP, alGet(srng, xaAirVOpArg1(a)), alGet(srng, xaAirVOpArg1(b)))
			if (r == nil) {
				return srng
			} else {
				return alPut(srng, d0, r)
			}
		} else {
			return srng
		}
	} else if alEqual(op, "l.and") {
		a := alHead(args)
		b := nth(1, args)
		k := func() any {
			if (alEq(xaAirVOpTag(b), alSym("imm-i")) &&
				alTruthy(xaAirOptKbWordP(xaAirVOpArg1(b))) &&
				(xaAirVOpArg1(b) >= 0)) {
				return xaAirVOpArg1(b)
			} else if (alEq(xaAirVOpTag(a), alSym("imm-i")) &&
				alTruthy(xaAirOptKbWordP(xaAirVOpArg1(a))) &&
				(xaAirVOpArg1(a) >= 0)) {
				return xaAirVOpArg1(a)
			} else {
				return nil
			}
		}()
		if (k == nil) {
			return srng
		} else {
			return alPut(srng, d0, alCons(0, k))
		}
	} else if alEqual(op, "l.zext") {
		w := xaAirOptKbWidth(xaAirVOpType(nth(1, args), valtbl))
		if (w > 0) {
			return alPut(srng, d0, alCons(0, (xaAirOptKbPow2(w) - 1)))
		} else {
			return srng
		}
	} else if alEqual(op, "l.sext") {
		w := xaAirOptKbWidth(xaAirVOpType(nth(1, args), valtbl))
		if (w > 0) {
			h := xaAirOptKbPow2(alWrap((w - 1)))
			return alPut(srng, d0, alCons((0 - h), (h - 1)))
		} else {
			return srng
		}
	} else if (alEqual(op, "l.shl") &&
		alEq(xaAirVOpTag(alHead(args)), alSym("var")) &&
		alEq(xaAirVOpTag(nth(1, args)), alSym("imm-i")) &&
		alTruthy(xaAirOptKbWordP(xaAirVOpArg1(nth(1, args))))) {
		k := xaAirOptKbShcount(xaAirVOpArg1(nth(1, args)))
		old := alGet(srng, xaAirVOpArg1(alHead(args)))
		if ((!(old == nil)) && (!(alHead(old) == nil)) && (!(alTail(old) == nil)) && (k <= 62)) {
			p2 := xaAirOptKbPow2(k)
			lo := (alHead(old) * p2)
			hi := (alTail(old) * p2)
			if ((lo >= -9223372036854775808) && (hi <= 9223372036854775807)) {
				return alPut(srng, d0, alCons(lo, hi))
			} else {
				return srng
			}
		} else {
			return srng
		}
	} else if (alEqual(op, "l.sar") &&
		alEq(xaAirVOpTag(nth(1, args)), alSym("imm-i")) &&
		alTruthy(xaAirOptKbWordP(xaAirVOpArg1(nth(1, args))))) {
		k := xaAirOptKbShcount(xaAirVOpArg1(nth(1, args)))
		old := xaAirOptLDpOpSrng(alHead(args), srng)
		lo0 := func() any { if ((!(old == nil)) && (!(alHead(old) == nil))) { return alHead(old) }; return -9223372036854775808 }()
		hi0 := func() any { if ((!(old == nil)) && (!(alTail(old) == nil))) { return alTail(old) }; return 9223372036854775807 }()
		return alPut(srng, d0, alCons(xaAirDpSarExact(lo0, k), xaAirDpSarExact(hi0, k)))
	} else if (alEqual(op, "l.shr") &&
		alEq(xaAirVOpTag(nth(1, args)), alSym("imm-i")) &&
		alTruthy(xaAirOptKbWordP(xaAirVOpArg1(nth(1, args))))) {
		k := xaAirOptKbShcount(xaAirVOpArg1(nth(1, args)))
		if (k >= 1) {
			old := xaAirOptLDpOpSrng(alHead(args), srng)
			nn := ((!(old == nil)) && (!(alHead(old) == nil)) && (alHead(old) >= 0))
			nlo := func() any { if alTruthy(nn) { return xaAirOptKbShr(alHead(old), k) }; return 0 }()
			nhi := func() any { if (alTruthy(nn) && (!(alTail(old) == nil))) { return xaAirOptKbShr(alTail(old), k) }; return (xaAirOptKbPow2(alWrap((64 - k))) - 1) }()
			return alPut(srng, d0, alCons(nlo, nhi))
		} else {
			return srng
		}
	} else {
		return srng
	}
}

// Evaluates an `i64` comparison `op` on intervals `ra`/`rb`; returns `'true`, `'false`, or nil.
func xaAirOptLDpEvalSrngCmp(op any, a any, b any, srng any) any {
	ra := xaAirOptLDpOpSrng(a, srng)
	rb := xaAirOptLDpOpSrng(b, srng)
	if ((ra == nil) && (rb == nil)) {
		return nil
	} else {
		alo := func() any { if (ra == nil) { return nil }; return alHead(ra) }()
		ahi := func() any { if (ra == nil) { return nil }; return alTail(ra) }()
		blo := func() any { if (rb == nil) { return nil }; return alHead(rb) }()
		bhi := func() any { if (rb == nil) { return nil }; return alTail(rb) }()
		nn := ((!(alo == nil)) && (alo >= 0) && (!(blo == nil)) && (blo >= 0))
		sop := func() any {
			if (alTruthy(nn) && alEqual(op, "l.ult")) {
				return "l.lt"
			} else if (alTruthy(nn) && alEqual(op, "l.ule")) {
				return "l.le"
			} else if (alTruthy(nn) && alEqual(op, "l.ugt")) {
				return "l.gt"
			} else if (alTruthy(nn) && alEqual(op, "l.uge")) {
				return "l.ge"
			} else {
				return op
			}
		}()
		if alEqual(sop, "l.lt") {
			if ((!(ahi == nil)) && (!(blo == nil)) && (ahi < blo)) {
				return alSym("true")
			} else if ((!(alo == nil)) && (!(bhi == nil)) && (alo >= bhi)) {
				return alSym("false")
			} else {
				return nil
			}
		} else if alEqual(sop, "l.le") {
			if ((!(ahi == nil)) && (!(blo == nil)) && (ahi <= blo)) {
				return alSym("true")
			} else if ((!(alo == nil)) && (!(bhi == nil)) && (alo > bhi)) {
				return alSym("false")
			} else {
				return nil
			}
		} else if alEqual(sop, "l.gt") {
			if ((!(alo == nil)) && (!(bhi == nil)) && (alo > bhi)) {
				return alSym("true")
			} else if ((!(ahi == nil)) && (!(blo == nil)) && (ahi <= blo)) {
				return alSym("false")
			} else {
				return nil
			}
		} else if alEqual(sop, "l.ge") {
			if ((!(alo == nil)) && (!(bhi == nil)) && (alo >= bhi)) {
				return alSym("true")
			} else if ((!(ahi == nil)) && (!(blo == nil)) && (ahi < blo)) {
				return alSym("false")
			} else {
				return nil
			}
		} else if (alEqual(sop, "l.eq") || alEqual(sop, "l.ne")) {
			eqp := alEqual(sop, "l.eq")
			if ((!(alo == nil)) &&
				(!(ahi == nil)) &&
				(!(blo == nil)) &&
				(!(bhi == nil)) &&
				(alo == ahi) &&
				(blo == bhi) &&
				(alo == blo)) {
				if alTruthy(eqp) {
					return alSym("true")
				} else {
					return alSym("false")
				}
			} else if (((!(ahi == nil)) && (!(blo == nil)) && (ahi < blo)) ||
				((!(bhi == nil)) && (!(alo == nil)) && (bhi < alo))) {
				if alTruthy(eqp) {
					return alSym("false")
				} else {
					return alSym("true")
				}
			} else {
				return nil
			}
		} else {
			return nil
		}
	}
}

// Logical negation of a comparison opcode string for false-edge refinement.
// local
func xaAirOptLDpNegCmp(op any) any {
	if alEqual(op, "l.lt") {
		return "l.ge"
	} else if alEqual(op, "l.ge") {
		return "l.lt"
	} else if alEqual(op, "l.le") {
		return "l.gt"
	} else if alEqual(op, "l.gt") {
		return "l.le"
	} else if alEqual(op, "l.ult") {
		return "l.uge"
	} else if alEqual(op, "l.uge") {
		return "l.ult"
	} else if alEqual(op, "l.ule") {
		return "l.ugt"
	} else if alEqual(op, "l.ugt") {
		return "l.ule"
	} else if alEqual(op, "l.eq") {
		return "l.ne"
	} else if alEqual(op, "l.ne") {
		return "l.eq"
	} else {
		return ""
	}
}

// Refines `srng` from an `i64` comparison `(op a b)` holding with polarity `pol`.
func xaAirOptLDpSrngEdge(cinfo any, pol any, valtbl any, srng any) any {
	op0 := alHead(cinfo)
	op := func() any { if alTruthy(pol) { return op0 }; return xaAirOptLDpNegCmp(op0) }()
	a := nth(1, cinfo)
	b := nth(2, cinfo)
	if (!(alTruthy(xaAirOptLDpI64OpP(a, valtbl)) && alTruthy(xaAirOptLDpI64OpP(b, valtbl)))) {
		return srng
	} else {
		ra := xaAirOptLDpOpSrng(a, srng)
		rb := xaAirOptLDpOpSrng(b, srng)
		av := func() any { if (alEq(xaAirVOpTag(a), alSym("var")) && alTruthy(xaAirOptLDpPlainI64P(xaAirVOpArg1(a), valtbl))) { return xaAirVOpArg1(a) }; return nil }()
		bv := func() any { if (alEq(xaAirVOpTag(b), alSym("var")) && alTruthy(xaAirOptLDpPlainI64P(xaAirVOpArg1(b), valtbl))) { return xaAirVOpArg1(b) }; return nil }()
		alo := func() any { if (ra == nil) { return nil }; return alHead(ra) }()
		ahi := func() any { if (ra == nil) { return nil }; return alTail(ra) }()
		blo := func() any { if (rb == nil) { return nil }; return alHead(rb) }()
		bhi := func() any { if (rb == nil) { return nil }; return alTail(rb) }()
		if alEqual(op, "l.lt") {
			s1 := func() any { if (alTruthy(av) && (!(bhi == nil)) && (bhi > -9223372036854775808)) { return xaAirOptLDpSrngTighten(srng, av, nil, (bhi - 1)) }; return srng }()
			if (alTruthy(bv) && (!(alo == nil)) && (alo < 9223372036854775807)) {
				return xaAirOptLDpSrngTighten(s1, bv, (alo + 1), nil)
			} else {
				return s1
			}
		} else if alEqual(op, "l.le") {
			s1 := func() any { if (alTruthy(av) && (!(bhi == nil))) { return xaAirOptLDpSrngTighten(srng, av, nil, bhi) }; return srng }()
			if (alTruthy(bv) && (!(alo == nil))) {
				return xaAirOptLDpSrngTighten(s1, bv, alo, nil)
			} else {
				return s1
			}
		} else if alEqual(op, "l.gt") {
			return xaAirOptLDpSrngEdge([]any{"l.lt", b, a}, true, valtbl, srng)
		} else if alEqual(op, "l.ge") {
			return xaAirOptLDpSrngEdge([]any{"l.le", b, a}, true, valtbl, srng)
		} else if alEqual(op, "l.ult") {
			s1 := func() any {
				if (alTruthy(av) &&
					(!(blo == nil)) &&
					(blo >= 0) &&
					(!(bhi == nil)) &&
					(bhi >= 1) &&
					(bhi <= 9223372036854775807)) {
					return xaAirOptLDpSrngTighten(srng, av, 0, (bhi - 1))
				} else {
					return srng
				}
			}()
			if (alTruthy(bv) &&
				(!(alo == nil)) &&
				(alo >= 0) &&
				(!(blo == nil)) &&
				(blo >= 0) &&
				(alo < 9223372036854775807)) {
				return xaAirOptLDpSrngTighten(s1, bv, (alo + 1), nil)
			} else {
				return s1
			}
		} else if alEqual(op, "l.ule") {
			s1 := func() any {
				if (alTruthy(av) &&
					(!(blo == nil)) &&
					(blo >= 0) &&
					(!(bhi == nil)) &&
					(bhi >= 0) &&
					(bhi <= 9223372036854775807)) {
					return xaAirOptLDpSrngTighten(srng, av, 0, bhi)
				} else {
					return srng
				}
			}()
			if (alTruthy(bv) && (!(alo == nil)) && (alo >= 0) && (!(blo == nil)) && (blo >= 0)) {
				return xaAirOptLDpSrngTighten(s1, bv, alo, nil)
			} else {
				return s1
			}
		} else if alEqual(op, "l.ugt") {
			s1 := func() any {
				if (alTruthy(bv) &&
					(!(alo == nil)) &&
					(alo >= 0) &&
					(!(ahi == nil)) &&
					(ahi >= 1) &&
					(ahi <= 9223372036854775807)) {
					return xaAirOptLDpSrngTighten(srng, bv, 0, (ahi - 1))
				} else {
					return srng
				}
			}()
			if (alTruthy(av) &&
				(!(alo == nil)) &&
				(alo >= 0) &&
				(!(blo == nil)) &&
				(blo >= 0) &&
				(blo < 9223372036854775807)) {
				return xaAirOptLDpSrngTighten(s1, av, (blo + 1), nil)
			} else {
				return s1
			}
		} else if alEqual(op, "l.uge") {
			s1 := func() any {
				if (alTruthy(bv) &&
					(!(alo == nil)) &&
					(alo >= 0) &&
					(!(ahi == nil)) &&
					(ahi >= 0) &&
					(ahi <= 9223372036854775807)) {
					return xaAirOptLDpSrngTighten(srng, bv, 0, ahi)
				} else {
					return srng
				}
			}()
			if (alTruthy(av) && (!(alo == nil)) && (alo >= 0) && (!(blo == nil)) && (blo >= 0)) {
				return xaAirOptLDpSrngTighten(s1, av, blo, nil)
			} else {
				return s1
			}
		} else if alEqual(op, "l.eq") {
			s1 := func() any { if (alTruthy(av) && (!(rb == nil))) { return xaAirOptLDpSrngTighten(srng, av, blo, bhi) }; return srng }()
			if (alTruthy(bv) && (!(ra == nil))) {
				return xaAirOptLDpSrngTighten(s1, bv, alo, ahi)
			} else {
				return s1
			}
		} else {
			return srng
		}
	}
}

// Key for pure `l.add`/`l.sub` of an `i64` var and an integer immediate, normalized to `delta:var`.
// local
func xaAirOptLDpSubKey(args any) any {
	if (pairp(args) &&
		pairp(alTail(args)) &&
		alEq(xaAirVOpTag(alHead(args)), alSym("var")) &&
		alEq(xaAirVOpTag(nth(1, args)), alSym("imm-i"))) {
		k := xaAirVOpArg1(nth(1, args))
		if (alTruthy(xaAirOptKbWordP(k)) && (k > -9223372036854775808)) {
			return alCat(alStr((0 - k)), ":", xaAirVOpArg1(alHead(args)))
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// True when every predecessor of `tid` in `ps` is either `from-b` or dominated by `tid` (backedge).
// local
func xaAirOptLDpAllEntryOrBeP(ps any, fromB any, tid any, idom any) any {
	if (ps == nil) {
		return true
	} else if ((alHead(ps) == fromB) || alTruthy(xaAirVDomP(tid, alHead(ps), idom))) {
		return xaAirOptLDpAllEntryOrBeP(alTail(ps), fromB, tid, idom)
	} else {
		return nil
	}
}

// True when `from-b -> tid` is the unique non-backedge entry into natural loop header `tid`.
func xaAirOptLDpLoopEntryP(fromB any, tid any, predsM any, idom any) any {
	ps := alGet(predsM, tid)
	return alAnd(
		pairp(ps),
		func() any {
			return alAnd(
				(!(alTruthy(xaAirVDomP(tid, fromB, idom)))),
				func() any {
					return xaAirOptLDpAllEntryOrBeP(ps, fromB, tid, idom)
				},
			)
		},
	)
}

// Walks instructions i..n-1 of one block updating local state `st = #(lsubst ubnd zext32 add1 ptr-m add-m cmp-m srng)`
// and global CSE map `gsubst`. Returns `(new-insts st1 gsubst1 chg)`.
func xaAirOptLDpInsts(insts []any, i int64, n int64, st any, gsubst any, valtbl any, noTcP any, blocks any, acc any, chg any) any {
	if (i >= n) {
		return []any{
			func() any { if alTruthy(chg) { return xaAirListToVec(reverse(acc)) }; return insts }(),
			st,
			gsubst,
			chg,
		}
	} else {
		lsubst := alAt(st, 0)
		ubnd := alAt(st, 1)
		zext32 := alAt(st, 2)
		add1 := alAt(st, 3)
		ptrM := alAt(st, 4)
		addM := alAt(st, 5)
		cmpM := alAt(st, 6)
		srng := alAt(st, 7)
		orig := alVecRef(insts, i)
		ins := xaAirOptLDpSubstInst(orig, gsubst, lsubst)
		subChg := alOr(chg, func() any { return (!(alEq(orig, ins))) })
		dsts := xaAirInstDsts(ins)
		one := (pairp(dsts) && (alTail(dsts) == nil))
		d0 := func() any { if alTruthy(one) { return xaAirVDstName(alHead(dsts)) }; return nil }()
		dty0 := func() any { if alTruthy(one) { return xaAirVDstType(alHead(dsts)) }; return "" }()
		dty := func() any { if stringp(dty0) { return dty0 }; return alStr(dty0) }()
		op0 := xaAirInstOp(ins)
		op := func() any { if stringp(op0) { return op0 }; return alStr(op0) }()
		args := xaAirInstArgs(ins)
		attrs := xaAirInstAttrs(ins)
		facts := xaAirInstFacts(ins)
		hasPtr := (alLen(ptrM) > 0)
		hasAdd := (alLen(addM) > 0)
		keepPtr := func() any { if (alTruthy(hasPtr) || alTruthy(hasAdd)) { return xaAirOptLDpNoncallNogcP(op, attrs) }; return true }()
		keepAdd := alOr(
			keepPtr,
			func() any {
				return alAnd(noTcP, func() any { return xaAirOptLDpNogcCallP(op, attrs) })
			},
		)
		ptrM0 := func() any { if ((!alTruthy(hasPtr)) || alTruthy(keepPtr)) { return ptrM }; return map[any]any{} }()
		addM0 := func() any { if ((!alTruthy(hasAdd)) || alTruthy(keepAdd)) { return addM }; return map[any]any{} }()
		srng1 := func() any { if (alTruthy(one) && alEqual(dty, "i64")) { return xaAirOptLDpSrngInst(d0, op, args, valtbl, srng) }; return srng }()
		dpEx := func() any { if (alTruthy(one) && alEqual(dty, "i64")) { return xaAirOptDpTrackI64(d0, op, args, valtbl, ptrM0, srng1) }; return nil }()
		ptrM1 := func() any { if (dpEx == nil) { return ptrM0 }; return alHead(dpEx) }()
		srng2 := func() any { if (dpEx == nil) { return srng1 }; return alTail(dpEx) }()
		keepAcc := func() any {
			if alTruthy(chg) {
				return alCons(ins, acc)
			} else if alTruthy(subChg) {
				return alCons(ins, xaAirOptGvnPrefix(insts, 0, i, nil))
			} else {
				return nil
			}
		}()
		if (alTruthy(one) &&
			alEqual(op, "l.i64.to.ptr") &&
			alEqual(dty, "ptr") &&
			(facts == nil) &&
			(attrs == nil) &&
			pairp(args) &&
			alEq(xaAirVOpTag(alHead(args)), alSym("var"))) {
			pk := alCat("pfi:", xaAirVOpArg1(alHead(args)))
			hit := alGet(ptrM1, pk)
			if (!(hit == nil)) {
				return xaAirOptLDpInsts(
					insts,
					alWrap((i + 1)),
					n,
					[]any{lsubst, ubnd, zext32, add1, ptrM1, addM0, cmpM, srng},
					alPut(gsubst, d0, []any{alSym("var"), hit}),
					valtbl,
					noTcP,
					blocks,
					func() any { if alTruthy(chg) { return acc }; return xaAirOptGvnPrefix(insts, 0, i, nil) }(),
					true,
				)
			} else {
				return xaAirOptLDpInsts(
					insts,
					alWrap((i + 1)),
					n,
					[]any{lsubst, ubnd, zext32, add1, alPut(ptrM1, pk, d0), addM0, cmpM, srng},
					gsubst,
					valtbl,
					noTcP,
					blocks,
					keepAcc,
					subChg,
				)
			}
		} else if (alTruthy(one) &&
			alEqual(op, "l.ptr.add") &&
			alEqual(dty, "ptr") &&
			(facts == nil) &&
			(attrs == nil)) {
			pk := xaAirOptLDpPtrKey(args)
			hit := func() any { if (pk == nil) { return nil }; return alGet(ptrM1, pk) }()
			if (!(hit == nil)) {
				return xaAirOptLDpInsts(
					insts,
					alWrap((i + 1)),
					n,
					[]any{lsubst, ubnd, zext32, add1, ptrM1, addM0, cmpM, srng},
					alPut(gsubst, d0, []any{alSym("var"), hit}),
					valtbl,
					noTcP,
					blocks,
					func() any { if alTruthy(chg) { return acc }; return xaAirOptGvnPrefix(insts, 0, i, nil) }(),
					true,
				)
			} else {
				return xaAirOptLDpInsts(
					insts,
					alWrap((i + 1)),
					n,
					[]any{
						lsubst,
						ubnd,
						zext32,
						add1,
						func() any { if (pk == nil) { return ptrM1 }; return alPut(ptrM1, pk, d0) }(),
						addM0,
						cmpM,
						srng,
					},
					gsubst,
					valtbl,
					noTcP,
					blocks,
					keepAcc,
					subChg,
				)
			}
		} else if (alTruthy(one) &&
			(alEqual(op, "l.add") || alEqual(op, "l.sub")) &&
			alEqual(dty, "i64") &&
			(facts == nil) &&
			(attrs == nil)) {
			ak := func() any { if alEqual(op, "l.add") { return xaAirOptLDpAddKey(args) }; return xaAirOptLDpSubKey(args) }()
			hit := func() any { if (ak == nil) { return nil }; return alGet(addM0, ak) }()
			if (!(hit == nil)) {
				return xaAirOptLDpInsts(
					insts,
					alWrap((i + 1)),
					n,
					[]any{lsubst, ubnd, zext32, add1, ptrM1, addM0, cmpM, srng2},
					alPut(gsubst, d0, []any{alSym("var"), hit}),
					valtbl,
					noTcP,
					blocks,
					func() any { if alTruthy(chg) { return acc }; return xaAirOptGvnPrefix(insts, 0, i, nil) }(),
					true,
				)
			} else {
				am := func() any { if alEqual(op, "l.add") { return xaAirOptLDpAddMeta(d0, args, ubnd, zext32, add1) }; return alCons(ubnd, add1) }()
				return xaAirOptLDpInsts(
					insts,
					alWrap((i + 1)),
					n,
					[]any{
						lsubst,
						alHead(am),
						zext32,
						alTail(am),
						ptrM1,
						func() any { if (ak == nil) { return addM0 }; return alPut(addM0, ak, d0) }(),
						cmpM,
						srng2,
					},
					gsubst,
					valtbl,
					noTcP,
					blocks,
					keepAcc,
					subChg,
				)
			}
		} else if (alTruthy(one) && alEqual(dty, "i64") && alTruthy(xaAirOptLDpU32OpP(op, args, valtbl))) {
			return xaAirOptLDpInsts(
				insts,
				alWrap((i + 1)),
				n,
				[]any{lsubst, ubnd, alPut(zext32, d0, true), add1, ptrM1, addM0, cmpM, srng2},
				gsubst,
				valtbl,
				noTcP,
				blocks,
				keepAcc,
				subChg,
			)
		} else if (alTruthy(one) && alEqual(dty, "b1") && pairp(args) && pairp(alTail(args))) {
			a0 := alHead(args)
			a1 := nth(1, args)
			ubHit := alAnd(
				(alLen(ubnd) > 0),
				func() any {
					return alAnd(
						(alEqual(op, "l.ugt") || alEqual(op, "l.ule")),
						func() any {
							return alAnd(
								alEq(xaAirVOpTag(a0), alSym("var")),
								func() any {
									return alAnd(
										alEq(xaAirVOpTag(a1), alSym("imm-i")),
										func() any {
											return func() any {
												u := alGet(ubnd, xaAirVOpArg1(a0))
												m := xaAirVOpArg1(a1)
												return ((!(u == nil)) && numberp(m) && (!f64p(m)) && (m >= u))
											}()
										},
									)
								},
							)
						},
					)
				},
			)
			i64Cmp := alAnd(
				(!alTruthy(ubHit)),
				func() any {
					return alAnd(
						(attrs == nil),
						func() any {
							return alAnd(
								xaAirOptLCmpOpP(op),
								func() any {
									return alAnd(xaAirOptLDpI64OpP(a0, valtbl), func() any { return xaAirOptLDpI64OpP(a1, valtbl) })
								},
							)
						},
					)
				},
			)
			sev0 := func() any {
				if (alTruthy(i64Cmp) &&
					((alLen(srng) > 0) ||
						(alEq(xaAirVOpTag(a0), alSym("imm-i")) && alEq(xaAirVOpTag(a1), alSym("imm-i"))))) {
					return xaAirOptLDpEvalSrngCmp(op, a0, a1, srng)
				} else {
					return nil
				}
			}()
			sev := func() any {
				if ((sev0 == nil) &&
					alTruthy(i64Cmp) &&
					alEqual(op, "l.ult") &&
					(alLen(srng) > 0) &&
					alTruthy(xaAirDpUltNonnegAddP(a0, a1, srng, blocks, valtbl))) {
					return alSym("false")
				} else {
					return sev0
				}
			}()
			shl3Rw := func() any { if (alTruthy(ubHit) || (!(sev == nil))) { return nil }; return xaAirOptDpCmpShl3(op, a0, a1, attrs, ptrM1, blocks) }()
			if alTruthy(ubHit) {
				truth := alEqual(op, "l.ule")
				nins := xaAirOptLB1FoldInst(dsts, xaAirInstSrc(ins), attrs, truth)
				return xaAirOptLDpInsts(
					insts,
					alWrap((i + 1)),
					n,
					[]any{
						lsubst,
						ubnd,
						zext32,
						add1,
						ptrM1,
						addM0,
						alPut(cmpM, d0, alCons(alSym("const"), truth)),
						srng,
					},
					gsubst,
					valtbl,
					noTcP,
					blocks,
					alCons(nins, func() any { if alTruthy(chg) { return acc }; return xaAirOptGvnPrefix(insts, 0, i, nil) }()),
					true,
				)
			} else if (!(sev == nil)) {
				truth := alEq(sev, alSym("true"))
				nins := xaAirOptLB1FoldInst(dsts, xaAirInstSrc(ins), attrs, truth)
				return xaAirOptLDpInsts(
					insts,
					alWrap((i + 1)),
					n,
					[]any{
						lsubst,
						ubnd,
						zext32,
						add1,
						ptrM1,
						addM0,
						alPut(cmpM, d0, alCons(alSym("const"), truth)),
						srng,
					},
					gsubst,
					valtbl,
					noTcP,
					blocks,
					alCons(nins, func() any { if alTruthy(chg) { return acc }; return xaAirOptGvnPrefix(insts, 0, i, nil) }()),
					true,
				)
			} else if (!(shl3Rw == nil)) {
				nins := xaAirMkInst(
					dsts,
					nth(0, shl3Rw),
					[]any{nth(1, shl3Rw), nth(2, shl3Rw)},
					facts,
					xaAirInstSrc(ins),
					nil,
				)
				return xaAirOptLDpInsts(
					insts,
					alWrap((i + 1)),
					n,
					[]any{lsubst, ubnd, zext32, add1, ptrM1, addM0, alPut(cmpM, d0, shl3Rw), srng},
					gsubst,
					valtbl,
					noTcP,
					blocks,
					alCons(nins, func() any { if alTruthy(chg) { return acc }; return xaAirOptGvnPrefix(insts, 0, i, nil) }()),
					true,
				)
			} else if ((alLen(add1) > 0) &&
				(alEqual(op, "l.ge") || alEqual(op, "l.lt")) &&
				(attrs == nil) &&
				alEq(xaAirVOpTag(a1), alSym("var")) &&
				alHas(add1, xaAirVOpArg1(a1))) {
				yv := alGet(add1, xaAirVOpArg1(a1))
				nop := func() any { if alEqual(op, "l.ge") { return "l.gt" }; return "l.le" }()
				nins := xaAirMkInst(dsts, nop, []any{a0, []any{alSym("var"), yv}}, facts, xaAirInstSrc(ins), attrs)
				return xaAirOptLDpInsts(
					insts,
					alWrap((i + 1)),
					n,
					[]any{
						lsubst,
						ubnd,
						zext32,
						add1,
						ptrM1,
						addM0,
						alPut(cmpM, d0, []any{nop, a0, []any{alSym("var"), yv}}),
						srng,
					},
					gsubst,
					valtbl,
					noTcP,
					blocks,
					alCons(nins, func() any { if alTruthy(chg) { return acc }; return xaAirOptGvnPrefix(insts, 0, i, nil) }()),
					true,
				)
			} else if alTruthy(i64Cmp) {
				return xaAirOptLDpInsts(
					insts,
					alWrap((i + 1)),
					n,
					[]any{lsubst, ubnd, zext32, add1, ptrM1, addM0, alPut(cmpM, d0, []any{op, a0, a1}), srng},
					gsubst,
					valtbl,
					noTcP,
					blocks,
					keepAcc,
					subChg,
				)
			} else {
				st1 := func() any { if (alEq(ptrM1, ptrM) && alEq(addM0, addM) && alEq(srng2, srng)) { return st }; return []any{lsubst, ubnd, zext32, add1, ptrM1, addM0, cmpM, srng2} }()
				return xaAirOptLDpInsts(insts, alWrap((i + 1)), n, st1, gsubst, valtbl, noTcP, blocks, keepAcc, subChg)
			}
		} else {
			st1 := func() any { if (alEq(ptrM1, ptrM) && alEq(addM0, addM) && alEq(srng2, srng)) { return st }; return []any{lsubst, ubnd, zext32, add1, ptrM1, addM0, cmpM, srng2} }()
			return xaAirOptLDpInsts(insts, alWrap((i + 1)), n, st1, gsubst, valtbl, noTcP, blocks, keepAcc, subChg)
		}
	}
}

// Substitutes `(var from) -> rep` inside one `blk-ref` operand's edge arguments.
func xaAirOptLDpSubstBref(bref any, from any, rep any) any {
	if ((from == nil) || (!(alEq(xaAirVOpTag(bref), alSym("blk-ref")))) || (xaAirVOpArg2(bref) == nil)) {
		return bref
	} else {
		sm := alPut(map[any]any{}, from, rep)
		oargs := xaAirVOpArg2(bref)
		nargs := xaAirOptSubstOps(oargs, sm, nil)
		if alEqual(nargs, oargs) {
			return bref
		} else {
			return []any{alSym("blk-ref"), xaAirVOpArg1(bref), nargs}
		}
	}
}

// Records edge-refined state for target `bref` when its target has 1 pred (binding param intervals from edge args),
// or is a natural loop header whose sole non-backedge pred is `from-b` (seeding proven inductive IV intervals).
func xaAirOptLDpPushEdge(fromB any, bref any, cfg any, st any, inM any) any {
	blocks := alAt(cfg, 0)
	blkidx := alAt(cfg, 1)
	predCnt := alAt(cfg, 2)
	predsM := alAt(cfg, 3)
	idom := alAt(cfg, 4)
	hasHnd := alAt(cfg, 7)
	tname := xaAirVOpArg1(bref)
	tid := alGet(blkidx, tname)
	pc := func() any { if (tid == nil) { return nil }; return alGet(predCnt, tid) }()
	if ((!(pc == nil)) && (pc == 1)) {
		ps := xaAirBlkParams(alVecRef(blocks, tid))
		ea := xaAirVOpArg2(bref)
		st1 := func() any { if (pairp(ps) && pairp(ea)) { return vecSet(st, 7, xaAirOptLDpBindParams(ps, ea, alAt(st, 7), alAt(st, 7))) }; return st }()
		return alPut(inM, tid, st1)
	} else if ((!alTruthy(hasHnd)) &&
		(!(tid == nil)) &&
		(tid > 0) &&
		(!(alTruthy(xaAirOptTagsHasP(xaAirBlkAttrs(alVecRef(blocks, tid)), "handler")))) &&
		alTruthy(xaAirOptLDpLoopEntryP(fromB, tid, predsM, idom))) {
		pst := xaAirOptLDpPureSt(st, alAt(cfg, 9))
		lsrng := xaAirOptLDpLoopSrng(fromB, tid, cfg, alAt(pst, 7), alAt(pst, 6))
		return alPut(inM, tid, vecSet(pst, 7, lsrng))
	} else {
		return inM
	}
}

// Applies branch predicate facts to `term` (folding constant branches, substituting equalities into edge args,
// and pushing refined states to single-entry successors). Returns `(nterm in-m1 term-chg)`.
func xaAirOptLDpTerm(fromB any, term0 any, st any, gsubst any, cfg any, inM any) any {
	if (term0 == nil) {
		return []any{term0, inM, nil}
	} else {
		lsubst := alAt(st, 0)
		srng := alAt(st, 7)
		valtbl := alAt(cfg, 5)
		rpoPos := alAt(cfg, 6)
		term := xaAirOptLDpSubstTerm(term0, gsubst, lsubst)
		op := alStr(xaAirTermOp(term))
		args := xaAirTermArgs(term)
		tchg0 := (!(alEq(term, term0)))
		if (alEqual(op, "jump") && pairp(args) && alEq(xaAirVOpTag(alHead(args)), alSym("blk-ref"))) {
			return []any{term, xaAirOptLDpPushEdge(fromB, alHead(args), cfg, st, inM), tchg0}
		} else if (alEqual(op, "br") &&
			pairp(args) &&
			pairp(alTail(args)) &&
			pairp(alTail(alTail(args))) &&
			alEq(xaAirVOpTag(alHead(args)), alSym("var")) &&
			alEq(xaAirVOpTag(nth(1, args)), alSym("blk-ref")) &&
			alEq(xaAirVOpTag(nth(2, args)), alSym("blk-ref"))) {
			cn := xaAirVOpArg1(alHead(args))
			cinfo := alGet(alAt(st, 6), cn)
			tref := nth(1, args)
			fref := nth(2, args)
			tn := xaAirVOpArg1(tref)
			fn := xaAirVOpArg1(fref)
			if (pairp(cinfo) && alEq(alHead(cinfo), alSym("const"))) {
				picked := func() any { if alTruthy(alTail(cinfo)) { return tref }; return fref }()
				nt := xaAirMkTerm("jump", []any{picked}, xaAirTermSrc(term), xaAirTermAttrs(term))
				return []any{nt, xaAirOptLDpPushEdge(fromB, picked, cfg, st, inM), true}
			} else if alEqual(tn, fn) {
				if alEqual(xaAirVOpArg2(tref), xaAirVOpArg2(fref)) {
					nt := xaAirMkTerm("jump", []any{tref}, xaAirTermSrc(term), xaAirTermAttrs(term))
					return []any{nt, xaAirOptLDpPushEdge(fromB, tref, cfg, st, inM), true}
				} else {
					return []any{term, xaAirOptLDpPushEdge(fromB, []any{alSym("blk-ref"), tn, nil}, cfg, st, inM), tchg0}
				}
			} else if (pairp(cinfo) && (alEqual(alHead(cinfo), "l.eq") || alEqual(alHead(cinfo), "l.ne"))) {
				eqOnTrue := alEqual(alHead(cinfo), "l.eq")
				ep := xaAirOptLDpEqPair(nth(1, cinfo), nth(2, cinfo), valtbl, rpoPos)
				srT := xaAirOptLDpSrngEdge(cinfo, true, valtbl, srng)
				srF := xaAirOptLDpSrngEdge(cinfo, nil, valtbl, srng)
				pm104 := xaAirOptDpSub104Edge(cinfo, alAt(st, 4))
				stT0 := func() any {
					s0 := vecSet(st, 7, srT)
					if (alTruthy(eqOnTrue) && (!(alEq(pm104, alAt(st, 4))))) {
						return vecSet(s0, 4, pm104)
					} else {
						return s0
					}
				}()
				stF0 := func() any {
					s0 := vecSet(st, 7, srF)
					if ((!alTruthy(eqOnTrue)) && (!(alEq(pm104, alAt(st, 4))))) {
						return vecSet(s0, 4, pm104)
					} else {
						return s0
					}
				}()
				stT := func() any { if (alTruthy(eqOnTrue) && (!(ep == nil))) { return vecSet(stT0, 0, alPut(lsubst, alHead(ep), alTail(ep))) }; return stT0 }()
				stF := func() any { if ((!alTruthy(eqOnTrue)) && (!(ep == nil))) { return vecSet(stF0, 0, alPut(lsubst, alHead(ep), alTail(ep))) }; return stF0 }()
				ntref := func() any { if (alTruthy(eqOnTrue) && (!(ep == nil))) { return xaAirOptLDpSubstBref(tref, alHead(ep), alTail(ep)) }; return tref }()
				nfref := func() any { if ((!alTruthy(eqOnTrue)) && (!(ep == nil))) { return xaAirOptLDpSubstBref(fref, alHead(ep), alTail(ep)) }; return fref }()
				nt := func() any { if (alEq(ntref, tref) && alEq(nfref, fref)) { return term }; return xaAirMkTerm("br", []any{alHead(args), ntref, nfref}, xaAirTermSrc(term), xaAirTermAttrs(term)) }()
				in1 := xaAirOptLDpPushEdge(fromB, ntref, cfg, stT, inM)
				in2 := xaAirOptLDpPushEdge(fromB, nfref, cfg, stF, in1)
				return []any{nt, in2, alOr(tchg0, func() any { return (!(alEq(nt, term))) })}
			} else if pairp(cinfo) {
				srT := xaAirOptLDpSrngEdge(cinfo, true, valtbl, srng)
				srF := xaAirOptLDpSrngEdge(cinfo, nil, valtbl, srng)
				ubT := func() any {
					if ((alEqual(alHead(cinfo), "l.ult") || alEqual(alHead(cinfo), "l.ule")) &&
						alEq(xaAirVOpTag(nth(1, cinfo)), alSym("var")) &&
						alEq(xaAirVOpTag(nth(2, cinfo)), alSym("imm-i")) &&
						alTruthy(xaAirOptLDpPlainI64P(xaAirVOpArg1(nth(1, cinfo)), valtbl))) {
						vn := xaAirVOpArg1(nth(1, cinfo))
						k := xaAirVOpArg1(nth(2, cinfo))
						u := func() any {
							if (alEqual(alHead(cinfo), "l.ult") && numberp(k) && (!f64p(k)) && (k >= 1) && (k <= 4294967295)) {
								return (k - 1)
							} else if (alEqual(alHead(cinfo), "l.ule") && numberp(k) && (!f64p(k)) && (k >= 0) && (k <= 4294967294)) {
								return k
							} else {
								return -1
							}
						}()
						if (u >= 0) {
							return alPut(alAt(st, 1), vn, u)
						} else {
							return alAt(st, 1)
						}
					} else {
						return alAt(st, 1)
					}
				}()
				stT := []any{alAt(st, 0), ubT, alAt(st, 2), alAt(st, 3), alAt(st, 4), alAt(st, 5), alAt(st, 6), srT}
				stF := vecSet(st, 7, srF)
				in1 := xaAirOptLDpPushEdge(fromB, tref, cfg, stT, inM)
				in2 := xaAirOptLDpPushEdge(fromB, fref, cfg, stF, in1)
				return []any{term, in2, tchg0}
			} else {
				in1 := xaAirOptLDpPushEdge(fromB, tref, cfg, st, inM)
				in2 := xaAirOptLDpPushEdge(fromB, fref, cfg, st, in1)
				return []any{term, in2, tchg0}
			}
		} else {
			return []any{term, inM, tchg0}
		}
	}
}

// RPO block walk for `xa-air-opt-l-dom-prop-fn` with dominator-tree (`idom`) pure-fact inheritance.
func xaAirOptLDpRpo(rpo any, cfg any, inM any, exitM any, gsubst any, edits any, cfgChg any) any {
	if (rpo == nil) {
		return []any{edits, cfgChg}
	} else {
		b := alHead(rpo)
		blocks := alAt(cfg, 0)
		idom := alAt(cfg, 4)
		valtbl := alAt(cfg, 5)
		noTcP := alAt(cfg, 8)
		blk := alVecRef(blocks, b)
		st00 := alGet(inM, b)
		st0 := func() any {
			if (!(st00 == nil)) {
				return st00
			} else if ((b > 0) &&
				(!(alTruthy(alAt(cfg, 7)))) &&
				(!(alTruthy(xaAirOptTagsHasP(xaAirBlkAttrs(blk), "handler"))))) {
				id := alGet(idom, b)
				pst := func() any { if (id == nil) { return nil }; return alGet(exitM, id) }()
				if (pst == nil) {
					return xaAirOptLDpEmptySt()
				} else {
					return xaAirOptLDpPureSt(pst, alAt(cfg, 9))
				}
			} else {
				return xaAirOptLDpEmptySt()
			}
		}()
		insts := xaAirBlkInsts(blk)
		ir := xaAirOptLDpInsts(insts, 0, alLen(insts), st0, gsubst, valtbl, noTcP, blocks, nil, nil)
		st1 := nth(1, ir)
		gsubst1 := nth(2, ir)
		tr := xaAirOptLDpTerm(b, xaAirBlkTerm(blk), st1, gsubst1, cfg, inM)
		bchg := alOr(nth(3, ir), func() any { return nth(2, tr) })
		nt := nth(0, tr)
		fc := ((!(xaAirBlkTerm(blk) == nil)) &&
			(!(alEqual(alStr(xaAirTermOp(xaAirBlkTerm(blk))), alStr(xaAirTermOp(nt))))))
		nedits := func() any { if alTruthy(bchg) { return alPut(edits, b, xaAirMkBlk(b, xaAirBlkName(blk), xaAirBlkParams(blk), nth(0, ir), nt, xaAirBlkAttrs(blk))) }; return edits }()
		return xaAirOptLDpRpo(
			alTail(rpo),
			cfg,
			nth(1, tr),
			alPut(exitM, b, st1),
			gsubst1,
			nedits,
			alOr(cfgChg, func() any { return fc }),
		)
	}
}

// AIR-L dominating predicated value propagation, signed/unsigned interval folding, and pure CSE (`-O2`/`no-tc`/`noguard`).
func xaAirOptLDomPropFn(fn any) any {
	attrs := xaAirFnAttrs(fn)
	blocks := xaAirFnBlocks(fn)
	nb := alLen(blocks)
	if ((nb == 0) ||
		((nb == 1) && (alLen(xaAirBlkInsts(alVecRef(blocks, 0))) < 2)) ||
		(!(alTruthy(xaAirVHasAttrP(attrs, "loop-opt")) ||
			alTruthy(xaAirVHasAttrP(attrs, "no-tc")) ||
			alTruthy(xaAirVHasAttrP(attrs, "noguard"))))) {
		return fn
	} else {
		blkidx := xaAirFnBlkidx(fn)
		valtbl := xaAirFnValtbl(fn)
		hasHnd := func() any { if (nb <= 1) { return nil }; return xaAirOptHasHandlerP(blocks, 0, nb) }()
		pri := func() any { if (nb <= 1) { return []any{map[any]any{}, []any{0}, alPut(map[any]any{}, 0, 0)} }; return xaAirOptBlksPri(blocks, blkidx) }()
		predsM := nth(0, pri)
		rpo := nth(1, pri)
		idom := nth(2, pri)
		rpoPos := xaAirOptBuildRpoNum(rpo, 0, map[any]any{})
		predCnt := xaAirOptLDpPredCounts(blocks, 0, nb, blkidx, map[any]any{})
		noTcP := xaAirVHasAttrP(attrs, "no-tc")
		nogcNotcP := alAnd(noTcP, func() any { return xaAirOptLDpFnNogcP(blocks, 0, nb) })
		cfg := []any{blocks, blkidx, predCnt, predsM, idom, valtbl, rpoPos, hasHnd, noTcP, nogcNotcP}
		res := xaAirOptLDpRpo(rpo, cfg, map[any]any{}, map[any]any{}, map[any]any{}, map[any]any{}, nil)
		edits := nth(0, res)
		if (alLen(edits) == 0) {
			return fn
		} else {
			nfn := xaAirOptRebuildFnBi(fn, xaAirOptHMergeBlks(blocks, 0, nb, edits, nil), blkidx)
			if alTruthy(nth(1, res)) {
				return xaAirOptLCfgDce(nfn)
			} else {
				return nfn
			}
		}
	}
}

