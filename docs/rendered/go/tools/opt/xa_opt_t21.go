// [Alien pure view (go) | 22 fns, 0 structs | 0 effectful]
package alien

// Alien semantics helpers used below
type AlSym string

type AlPair struct {
	Head any
	Tail any
}

func alSym(s string) AlSym { return AlSym(s) }
func alTruthy(x any) bool { return x != nil && x != false } // only nil is false (0, "", [] are true)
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
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }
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
func alDel(m any, k any) map[any]any {
	mp, ok := m.(map[any]any)
	if !ok { panic("map-del: expected map") }
	out := make(map[any]any, len(mp))
	for mk, mv := range mp { if mk != k { out[mk] = mv } }
	return out
}
func alValues(xs ...any) []any { return xs }

// Recognize borrowed (&-prefixed) specialized typed-vector constructors eligible for a length slot.
func xaoT21BorTypedVecCtorP(s string) bool {
	return (alEqual(s, "&i64-vec") ||
		alEqual(s, "&f64-vec") ||
		alEqual(s, "&f32-vec") ||
		alEqual(s, "&i32-vec") ||
		alEqual(s, "&u8-vec"))
}

// Recognize any plain, unique (!), or borrowed (&) specialized packed vector constructor head.
func xaoT21AnyPackedVecCtorP(s string) bool {
	return (alTruthy(xaoTypedVecCtorP(s)) ||
		alTruthy(xaoUniqTypedVecCtorP(s)) ||
		alTruthy(xaoT21BorTypedVecCtorP(s)))
}

// Check whether an integer stays within the intermediate normalization work budget [-2^30, 2^30].
// local
func xaoT21WorkOkP(n int64) bool {
	return ((n >= -1073741824) && (n <= 1073741824))
}

// Check whether a final canonical constant or variable coefficient stays within [-1048576, 1048576].
// local
func xaoT21CanonOkP(n int64) bool {
	return ((n >= -1048576) && (n <= 1048576))
}

// Check whether an atom is an exact non-negative integer literal within the surface length bound 0..1048576.
// local
func xaoT21LitOkP(x any) bool {
	return (numberp(x) && (!f64p(x)) && (x >= 0) && (x <= 1048576))
}

// Check whether a list head is one of the three linear length operators (+, -, *).
// local
func xaoT21LenOpSymP(hd any) bool {
	return (alTruthy(xaoNonNilSymP(hd)) &&
		alTruthy(func() any {
			s := stringDowncase(alStr(hd))
			return (alEqual(s, "+") || alEqual(s, "-") || alEqual(s, "*"))
		}()))
}

// Combine two canonical variable-coefficient maps with sign `sgn` (+1 or -1), enforcing the intermediate
// coefficient bound and the 16-term work cap; returns `(ok . map)`.
// local
func xaoT21MergeTerms(ks []string, m1 map[string]int64, m2 map[string]int64, sgn int64) struct{ Head bool; Tail any } {
	if (ks == nil) {
		return struct{ Head bool; Tail any }{Head: (alLen(m1) <= 16), Tail: m1}
	} else {
		k := alHead(ks)
		v2 := m2[k]
		v1 := alMapGetOr(m1, k, 0)
		nv := (v1 + (sgn * v2))
		if (!alTruthy(xaoT21WorkOkP(nv))) {
			return struct{ Head bool; Tail any }{Head: nil, Tail: nil}
		} else {
			next := func() any { if (nv == 0) { return alDel(m1, k) }; return alPut(m1, k, nv) }()
			if (alLen(next) > 16) {
				return struct{ Head bool; Tail any }{Head: nil, Tail: nil}
			} else {
				return xaoT21MergeTerms(alTail(ks), next, m2, sgn)
			}
		}
	}
}

// Scale every coefficient in `m` by non-negative literal `k`, enforcing the intermediate work bound.
// local
func xaoT21ScaleTerms(ks []string, m map[string]int64, k int64, acc map[string]int64) struct{ Head bool; Tail any } {
	if (ks == nil) {
		return struct{ Head bool; Tail any }{Head: true, Tail: acc}
	} else {
		nm := alHead(ks)
		nv := (m[nm] * k)
		if (!alTruthy(xaoT21WorkOkP(nv))) {
			return struct{ Head bool; Tail any }{Head: nil, Tail: nil}
		} else {
			return xaoT21ScaleTerms(
				alTail(ks),
				m,
				k,
				func() any { if (nv == 0) { return acc }; return alPut(acc, nm, nv) }(),
			)
		}
	}
}

// Add or subtract two canonical linear terms `(vec c0 terms)` with `sgn` (+1 or -1).
// local
func xaoT21LinCombine(t1 []any, t2 []any, sgn int64) any {
	nc0 := (alAt(t1, 0) + (sgn * alAt(t2, 0)))
	if (!alTruthy(xaoT21WorkOkP(nc0))) {
		return nil
	} else {
		mr := xaoT21MergeTerms(mapKeys(alAt(t2, 1)), alAt(t1, 1), alAt(t2, 1), sgn)
		if (alHead(mr) == nil) {
			return nil
		} else {
			return []any{nc0, alTail(mr)}
		}
	}
}

// Scale a canonical linear term `(vec c0 terms)` by a non-negative surface integer literal `k`.
// local
func xaoT21LinScale(t0 []any, k int64) any {
	nc0 := (alAt(t0, 0) * k)
	if (!alTruthy(xaoT21WorkOkP(nc0))) {
		return nil
	} else if (k == 0) {
		return []any{0, map[any]any{}}
	} else {
		sr := xaoT21ScaleTerms(mapKeys(alAt(t0, 1)), alAt(t0, 1), k, map[any]any{})
		if (alHead(sr) == nil) {
			return nil
		} else {
			return []any{nc0, alTail(sr)}
		}
	}
}

// Verify every coefficient in the final canonical term lies within [-1048576, 1048576].
// local
func xaoT21TermsCanonOkP(ks []string, m map[string]int64) bool {
	if (ks == nil) {
		return true
	} else if alTruthy(xaoT21CanonOkP(m[alHead(ks)])) {
		return xaoT21TermsCanonOkP(alTail(ks), m)
	} else {
		return nil
	}
}

// Fold the remaining operands of a `(+ l1 l2 ...)` length sum under the parse and normalization budgets.
// local
func xaoT21ParsePlusLoop(args any, acc any, tpset any, subst any, sdepth int64, depth int64, nodes int64, vars map[string]bool) (any, any, any, any) {
	if (args == nil) {
		return true, acc, nodes, vars
	} else {
		ok1, t1, n1, v1 := xaoT21ParseLen(alHead(args), tpset, subst, sdepth, depth, nodes, vars)
		if (ok1 == nil) {
			return nil, nil, n1, v1
		} else {
			comb := xaoT21LinCombine(acc, t1, 1)
			if (comb == nil) {
				return nil, nil, n1, v1
			} else {
				return xaoT21ParsePlusLoop(alTail(args), comb, tpset, subst, sdepth, depth, n1, v1)
			}
		}
	}
}

// Parse and normalize a compound `(+ ...)`, `(- ...)`, or `(* ...)` length expression against Section 4.1-4.2 rules.
// local
func xaoT21ParseLenApp(x any, tpset any, subst any, sdepth int64, depth int64, nodes int64, vars map[string]bool) any {
	hd := alHead(x)
	args := alTail(x)
	argc := xaoProperListLen(args)
	op := func() any { if alTruthy(xaoNonNilSymP(hd)) { return stringDowncase(alStr(hd)) }; return "" }()
	nd1 := alWrap((depth + 1))
	if alEqual(op, "+") {
		if ((argc < 2) || (argc > 8)) {
			return alValues(nil, nil, nodes, vars)
		} else {
			ok0, t0, n0, v0 := xaoT21ParseLen(alHead(args), tpset, subst, sdepth, nd1, nodes, vars)
			if (ok0 == nil) {
				return alValues(nil, nil, n0, v0)
			} else {
				return xaoT21ParsePlusLoop(alTail(args), t0, tpset, subst, sdepth, nd1, n0, v0)
			}
		}
	} else if alEqual(op, "-") {
		if (!(argc == 2)) {
			return alValues(nil, nil, nodes, vars)
		} else {
			ok1, t1, n1, v1 := xaoT21ParseLen(alHead(args), tpset, subst, sdepth, nd1, nodes, vars)
			if (ok1 == nil) {
				return alValues(nil, nil, n1, v1)
			} else {
				ok2, t2, n2, v2 := xaoT21ParseLen(alHead(alTail(args)), tpset, subst, sdepth, nd1, n1, v1)
				if (ok2 == nil) {
					return alValues(nil, nil, n2, v2)
				} else {
					comb := xaoT21LinCombine(t1, t2, -1)
					return alValues((!(comb == nil)), comb, n2, v2)
				}
			}
		}
	} else if alEqual(op, "*") {
		if (!(argc == 2)) {
			return alValues(nil, nil, nodes, vars)
		} else {
			a := alHead(args)
			b := alHead(alTail(args))
			if alTruthy(xaoT21LitOkP(a)) {
				if (alWrap((nodes + 1)) > 32) {
					return alValues(nil, nil, alWrap((nodes + 1)), vars)
				} else {
					okb, tb, nb, vb := xaoT21ParseLen(b, tpset, subst, sdepth, nd1, alWrap((nodes + 1)), vars)
					if (okb == nil) {
						return alValues(nil, nil, nb, vb)
					} else {
						sc := xaoT21LinScale(tb, a)
						return alValues((!(sc == nil)), sc, nb, vb)
					}
				}
			} else if alTruthy(xaoT21LitOkP(b)) {
				if (alWrap((nodes + 1)) > 32) {
					return alValues(nil, nil, alWrap((nodes + 1)), vars)
				} else {
					oka, ta, na, va := xaoT21ParseLen(a, tpset, subst, sdepth, nd1, alWrap((nodes + 1)), vars)
					if (oka == nil) {
						return alValues(nil, nil, na, va)
					} else {
						sc := xaoT21LinScale(ta, b)
						return alValues((!(sc == nil)), sc, na, va)
					}
				}
			} else {
				return alValues(nil, nil, nodes, vars)
			}
		}
	} else {
		return alValues(nil, nil, nodes, vars)
	}
}

// Parse one surface length node (literal, header variable, or linear compound form), tracking node, depth and var caps.
// local
func xaoT21ParseLen(x any, tpset any, subst any, sdepth int64, depth int64, nodes int64, vars map[string]bool) any {
	n1 := alWrap((nodes + 1))
	if ((depth > 8) || (n1 > 32) || alTruthy(xaoFlFormP(x))) {
		return alValues(nil, nil, n1, vars)
	} else if alTruthy(xaoT21LitOkP(x)) {
		return alValues(true, []any{x, map[any]any{}}, n1, vars)
	} else if alTruthy(xaoNonNilSymP(x)) {
		s := stringDowncase(alStr(x))
		if ((!(subst == nil)) && alHas(subst, s)) {
			if (sdepth >= 32) {
				return alValues(nil, nil, n1, vars)
			} else {
				bnd := alGet(subst, s)
				return xaoT21ParseLen(alAt(bnd, 0), tpset, alAt(bnd, 1), alWrap((sdepth + 1)), depth, nodes, vars)
			}
		} else if ((!(tpset == nil)) && alHas(tpset, s)) {
			v2 := alPut(vars, s, true)
			if (alLen(v2) > 8) {
				return alValues(nil, nil, n1, v2)
			} else {
				return alValues(true, []any{0, alPut(map[any]any{}, s, 1)}, n1, v2)
			}
		} else {
			return alValues(nil, nil, n1, vars)
		}
	} else if (pairp(x) && alTruthy(xaoProperListP(x)) && alTruthy(xaoNonNilSymP(alHead(x)))) {
		return xaoT21ParseLenApp(x, tpset, subst, sdepth, depth, n1, vars)
	} else {
		return alValues(nil, nil, n1, vars)
	}
}

// Validate a Wave-T21 linear length slot (literal, header length variable, or bounded linear arithmetic expression).
func xaoT21VecLenCtxP(x any, tpset any, subst any, depth int64) bool {
	if alTruthy(xaoT21LitOkP(x)) {
		return true
	} else if (alTruthy(xaoNonNilSymP(x)) && (depth < 32)) {
		s := stringDowncase(alStr(x))
		if ((!(subst == nil)) && alHas(subst, s)) {
			bnd := alGet(subst, s)
			return xaoT21VecLenCtxP(alAt(bnd, 0), tpset, alAt(bnd, 1), alWrap((depth + 1)))
		} else if ((!(tpset == nil)) && alHas(tpset, s)) {
			return true
		} else {
			return nil
		}
	} else if (pairp(x) && alTruthy(xaoProperListP(x)) && alTruthy(xaoNonNilSymP(alHead(x)))) {
		ok, term, _, _ := xaoT21ParseLen(x, tpset, subst, depth, 0, 0, map[any]any{})
		if ((ok == nil) || (term == nil)) {
			return nil
		} else {
			c0 := alAt(term, 0)
			tm := alAt(term, 1)
			return (alTruthy(xaoT21CanonOkP(c0)) &&
				alTruthy(xaoT21TermsCanonOkP(mapKeys(tm), tm)) &&
				((alLen(tm) > 0) || (c0 >= 0)))
		}
	} else {
		return nil
	}
}

// Position legality for a length slot: top-level, direct `(? ...)`, and `fn` slots allow compound lengths;
// record fields (`'field`) allow only atomic lengths (C9); other nested containers allow literals only.
func xaoT21LenPosOkP(x any, intarg any) bool {
	if ((intarg == nil) || alEq(intarg, alSym("opt")) || alEq(intarg, alSym("fn"))) {
		return true
	} else if alEq(intarg, alSym("field")) {
		return (!pairp(x))
	} else {
		return xaoT21LitOkP(x)
	}
}

// Return true when symbol `elem` occurs anywhere inside length expression `lenx` (element vs length role clash).
func xaoT21LenMentionsP(elem any, lenx any) bool {
	if (!alTruthy(xaoNonNilSymP(elem))) {
		return nil
	} else {
		return xaoT21LenMentionsLoop([]any{lenx}, stringDowncase(alStr(elem)), 64)
	}
}

// Explicit-stack scan checking whether a lowercased binder name appears anywhere inside a length expression.
// local
func xaoT21LenMentionsLoop(stk any, target string, fuel int64) bool {
	if ((stk == nil) || (fuel <= 0)) {
		return nil
	} else {
		x := alHead(stk)
		rem := alTail(stk)
		if alTruthy(xaoNonNilSymP(x)) {
			if alEqual(stringDowncase(alStr(x)), target) {
				return true
			} else {
				return xaoT21LenMentionsLoop(rem, target, alWrap((fuel - 1)))
			}
		} else if (pairp(x) && alTruthy(xaoProperListP(x))) {
			return xaoT21LenMentionsLoop(xaoAppendFast(alTail(x), rem), target, alWrap((fuel - 1)))
		} else {
			return xaoT21LenMentionsLoop(rem, target, alWrap((fuel - 1)))
		}
	}
}

// Record every header binder appearing anywhere inside a (possibly compound) vector length slot into `lset`.
func xaoT21TyuseLenNote(x any, subst any, tpset any, lset any) any {
	return xaoT21TyuseLenLoop([]any{x}, subst, tpset, lset, 64)
}

// Explicit-stack walk recording all length-variable occurrences inside a linear length expression.
// local
func xaoT21TyuseLenLoop(stk any, subst any, tpset any, lset any, fuel int64) any {
	if ((stk == nil) || (fuel <= 0)) {
		return lset
	} else {
		cur := alHead(stk)
		rem := alTail(stk)
		if alTruthy(xaoNonNilSymP(cur)) {
			r := xaoTyuseResolve(cur, subst, 0)
			if alTruthy(xaoNonNilSymP(r)) {
				return xaoT21TyuseLenLoop(
					rem,
					subst,
					tpset,
					xaoTyuseNote(stringDowncase(alStr(r)), tpset, lset),
					alWrap((fuel - 1)),
				)
			} else {
				return xaoT21TyuseLenLoop(alCons(r, rem), subst, tpset, lset, alWrap((fuel - 1)))
			}
		} else if (pairp(cur) && alTruthy(xaoProperListP(cur)) && alTruthy(xaoT21LenOpSymP(alHead(cur)))) {
			return xaoT21TyuseLenLoop(xaoAppendFast(alTail(cur), rem), subst, tpset, lset, alWrap((fuel - 1)))
		} else {
			return xaoT21TyuseLenLoop(rem, subst, tpset, lset, alWrap((fuel - 1)))
		}
	}
}

// True when `p0` looks like a compound length expression (`+`/`-`/`*`) that does not mention `result`,
// so `-> (f64-vec (+ M N))` is never mis-split as a return refinement predicate.
func xaoT21LenHeadP(p0 any, tpset any, epset any) bool {
	return (pairp(p0) &&
		alTruthy(xaoProperListP(p0)) &&
		alTruthy(xaoT21LenOpSymP(alHead(p0))) &&
		(!(alTruthy(xaoRetMentionsResultWithP(p0, tpset, epset)))))
}

// Recognize a length-slot token (literal, symbol, or `+`/`-`/`*` compound length) for union-vs-predicate disambiguation.
func xaoT21LenShapeP(x any) bool {
	return (alTruthy(xaoT21LitOkP(x)) ||
		alTruthy(xaoNonNilSymP(x)) ||
		(pairp(x) && alTruthy(xaoProperListP(x)) && alTruthy(xaoT21LenOpSymP(alHead(x)))))
}

