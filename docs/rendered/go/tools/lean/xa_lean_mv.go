// [Alien pure view (go) | 46 fns, 0 structs | 1 effectful]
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
func alCat(parts ...any) string { out := ""; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }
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

// Lowercased name of a non-nil symbol, or "" for anything else.
// local
func xalMvNm(x any) string {
	if (symbolp(x) && (!(x == nil))) {
		return stringDowncase(alStr(x))
	} else {
		return ""
	}
}

// True when a symbol spells the reserved boxing prefix in any letter case.
// local
func xalMvReservedP(x any) bool {
	s := xalMvNm(x)
	return (alTruthy(xalStrStartsWithP(s, "xal-mv")) || alTruthy(xalStrStartsWithP(s, "xalmv")))
}

// Worklist scan of every atom (quoted data included) for a reserved boxing name.
// local
func xalMvAnyReserved(stk any) bool {
	if (stk == nil) {
		return nil
	} else if pairp(alHead(stk)) {
		return xalMvAnyReserved(alCons(alHead(alHead(stk)), alCons(alTail(alHead(stk)), alTail(stk))))
	} else if vecp(alHead(stk)) {
		return xalMvAnyReserved(append(xalVecToList(alHead(stk)), alTail(stk)))
	} else if alTruthy(xalMvReservedP(alHead(stk))) {
		return true
	} else {
		return xalMvAnyReserved(alTail(stk))
	}
}

// Counts every occurrence, in any letter case, of each lowercased symbol name across the whole program.
// local
func xalMvCountSyms(stk any, acc any) any {
	if (stk == nil) {
		return acc
	} else if pairp(alHead(stk)) {
		return xalMvCountSyms(alCons(alHead(alHead(stk)), alCons(alTail(alHead(stk)), alTail(stk))), acc)
	} else if vecp(alHead(stk)) {
		return xalMvCountSyms(append(xalVecToList(alHead(stk)), alTail(stk)), acc)
	} else if (symbolp(alHead(stk)) && (!(alHead(stk) == nil))) {
		k := xalMvNm(alHead(stk))
		return xalMvCountSyms(alTail(stk), alPut(acc, k, alWrap((1 + alMapGetOr(acc, k, 0)))))
	} else {
		return xalMvCountSyms(alTail(stk), acc)
	}
}

// Component types of a homogeneous fixnum product with at least two slots, or nil.
// local
func xalMvRetTypes(ty any) any {
	if (pairp(ty) &&
		alEqual(xalMvNm(alHead(ty)), "values") &&
		alTruthy(xalProperListP(ty)) &&
		(xalProperListLen(alTail(ty)) >= 2) &&
		(xalProperListLen(alTail(ty)) <= 8) &&
		alTruthy(xalMvAllI64P(alTail(ty)))) {
		return alTail(ty)
	} else {
		return nil
	}
}

// Keep the boxing bridge limited to the fixnum ABI used for limb arithmetic.
// local
func xalMvAllI64P(tys any) bool {
	return ((tys == nil) || (alEq(alHead(tys), alSym("i64")) && alTruthy(xalMvAllI64P(alTail(tys)))))
}

// Do not box before declarations that can change name resolution or produce more code.
// local
func xalMvExpandedTopP(forms any) bool {
	return ((forms == nil) ||
		(pairp(alHead(forms)) &&
			(alEq(alHead(alHead(forms)), alSym("def")) || alEq(alHead(alHead(forms)), alSym("def-"))) &&
			alTruthy(xalMvExpandedTopP(alTail(forms)))))
}

// Candidate shape `(def|def- name params -> (values ...) body)`: returns `(name . types)` or nil.
// local
func xalMvCandidate(f any) any {
	if (pairp(f) &&
		alTruthy(xalProperListP(f)) &&
		(xalProperListLen(f) == 6) &&
		(alEq(alHead(f), alSym("def")) || alEq(alHead(f), alSym("def-"))) &&
		symbolp(nth(1, f)) &&
		(!(nth(1, f) == nil)) &&
		alEqual(xalMvNm(nth(3, f)), "->")) {
		tys := xalMvRetTypes(nth(4, f))
		if (tys == nil) {
			return nil
		} else {
			return alCons(nth(1, f), tys)
		}
	} else {
		return nil
	}
}

// Counts the top-level definitions of each lowercased name.
// local
func xalMvDefCounts(forms any, acc any) any {
	if (forms == nil) {
		return acc
	} else {
		nm := xalRootsDefName(alHead(forms))
		return xalMvDefCounts(
			alTail(forms),
			func() any { if (nm == nil) { return acc }; return xalMvHit(acc, nm) }(),
		)
	}
}

// Initial candidate map: lowercased name -> component types, for names defined exactly once.
// local
func xalMvCandidates(forms any, defs any, acc any) any {
	if (forms == nil) {
		return acc
	} else {
		c := xalMvCandidate(alHead(forms))
		return xalMvCandidates(
			alTail(forms),
			defs,
			func() any { if ((!(c == nil)) && (alMapGetOr(defs, xalMvNm(alHead(c)), 0) == 1)) { return alPut(acc, xalMvNm(alHead(c)), alTail(c)) }; return acc }(),
		)
	}
}

// Whether symbol x names a member of the candidate map s.
// local
func xalMvMem(s any, x any) any {
	return (symbolp(x) && (!(x == nil)) && alHas(s, xalMvNm(x)))
}

// Body forms of a let-like form after its header (or nil when malformed).
// local
func xalMvTailOf(e any, skip any) any {
	if (alTruthy(xalProperListP(e)) && (xalProperListLen(e) > skip)) {
		return xalMvDrop(skip, e)
	} else {
		return nil
	}
}

// Drops the first n elements of a list.
// local
func xalMvDrop(n any, xs any) any {
	if ((n <= 0) || (!pairp(xs))) {
		return xs
	} else {
		return xalMvDrop(alWrap((n - 1)), alTail(xs))
	}
}

// Last element of a non-empty list.
// local
func xalMvLast(xs any) any {
	if pairp(alTail(xs)) {
		return xalMvLast(alTail(xs))
	} else {
		return alHead(xs)
	}
}

// True when e, in tail position of a boxed definition with types tys, always yields the n boxed values.
// local
func xalMvTailOk(e any, s any, tys any) any {
	if (!(pairp(e) && alTruthy(xalProperListP(e)))) {
		return nil
	} else {
		h := xalMvNm(alHead(e))
		if alEqual(h, "values") {
			return (xalProperListLen(alTail(e)) == xalProperListLen(tys))
		} else if alTruthy(xalMvMem(s, alHead(e))) {
			return alEqual(alGet(s, xalMvNm(alHead(e))), tys)
		} else if alEqual(h, "if") {
			return alAnd(
				(xalProperListLen(e) == 4),
				func() any {
					return alAnd(xalMvTailOk(nth(2, e), s, tys), func() any { return xalMvTailOk(nth(3, e), s, tys) })
				},
			)
		} else if alEqual(h, "cond") {
			return xalMvCondOk(alTail(e), s, tys)
		} else if (alEqual(h, "let") || alEqual(h, "let*")) {
			return xalMvLastOk(xalMvTailOf(e, 2), s, tys)
		} else if (alEqual(h, "bind") || alEqual(h, "mv-let")) {
			return xalMvLastOk(xalMvTailOf(e, 3), s, tys)
		} else if alEqual(h, "progn") {
			return xalMvLastOk(alTail(e), s, tys)
		} else {
			return nil
		}
	}
}

// The last form of a non-empty body is tail-ok.
// local
func xalMvLastOk(body any, s any, tys any) any {
	return alAnd(pairp(body), func() any { return xalMvTailOk(xalMvLast(body), s, tys) })
}

// Every cond clause has a body whose last form is tail-ok and the final clause is an `else` / `t` default.
// local
func xalMvCondOk(cls any, s any, tys any) any {
	if (!pairp(cls)) {
		return nil
	} else if (!(pairp(alHead(cls)) && alTruthy(xalProperListP(alHead(cls))) && pairp(alTail(alHead(cls))))) {
		return nil
	} else if (!(alTruthy(xalMvLastOk(alTail(alHead(cls)), s, tys)))) {
		return nil
	} else if (alTail(cls) == nil) {
		return (alEq(alHead(alHead(cls)), true) || alEqual(xalMvNm(alHead(alHead(cls))), "else"))
	} else {
		return xalMvCondOk(alTail(cls), s, tys)
	}
}

// Adds one recognized use of name x to the counter map.
// local
func xalMvHit(acc any, x any) any {
	k := xalMvNm(x)
	return alPut(acc, k, alWrap((1 + alMapGetOr(acc, k, 0))))
}

// Walks a list of forms in non-tail position.
// local
func xalMvWalkAll(es any, s any, own any, acc any) any {
	if (!pairp(es)) {
		return acc
	} else {
		return xalMvWalkAll(alTail(es), s, own, xalMvWalk(alHead(es), s, own, nil, acc))
	}
}

// Walks a body: every form but the last in non-tail position, the last with the given tail flag.
// local
func xalMvWalkBody(es any, s any, own any, tail any, acc any) any {
	if (!pairp(es)) {
		return acc
	} else if (alTail(es) == nil) {
		return xalMvWalk(alHead(es), s, own, tail, acc)
	} else {
		return xalMvWalkBody(alTail(es), s, own, tail, xalMvWalk(alHead(es), s, own, nil, acc))
	}
}

// Walks the values of a let header in non-tail position.
// local
func xalMvWalkBinds(bs any, s any, own any, acc any) any {
	if (!pairp(bs)) {
		return acc
	} else {
		return xalMvWalkBinds(
			alTail(bs),
			s,
			own,
			func() any { if (pairp(alHead(bs)) && pairp(alTail(alHead(bs)))) { return xalMvWalk(alHead(alTail(alHead(bs))), s, own, nil, acc) }; return acc }(),
		)
	}
}

// Walks cond clauses: tests in non-tail position, clause bodies with the tail flag.
// local
func xalMvWalkCond(cls any, s any, own any, tail any, acc any) any {
	if (!pairp(cls)) {
		return acc
	} else {
		return xalMvWalkCond(
			alTail(cls),
			s,
			own,
			tail,
			func() any {
				if pairp(alHead(cls)) {
					return xalMvWalkBody(
						alTail(alHead(cls)),
						s,
						own,
						tail,
						xalMvWalk(alHead(alHead(cls)), s, own, nil, acc),
					)
				} else {
					return acc
				}
			}(),
		)
	}
}

// Only typed scalar binders are within the fixnum boxing bridge.
// local
func xalMvI64BindersP(bs any) bool {
	return ((bs == nil) ||
		alTruthy(func() any {
			b := alHead(bs)
			return alAnd(
				pairp(b),
				func() any {
					return alAnd(
						symbolp(alHead(b)),
						func() any {
							return alAnd(
								(!(alHead(b) == nil)),
								func() any {
									return alAnd(
										alEqual(alTail(b), []any{alSym("i64")}),
										func() any {
											return xalMvI64BindersP(alTail(bs))
										},
									)
								},
							)
						},
					)
				},
			)
		}()))
}

// A direct bind with an i64 binder for each boxed result, preserving its original annotation.
// local
func xalMvBoxedBindP(e any, s any) any {
	return alAnd(
		xalProperListP(e),
		func() any {
			return alAnd(
				(xalProperListLen(e) >= 4),
				func() any {
					return alAnd(
						(alEq(alHead(e), alSym("bind")) || alEq(alHead(e), alSym("mv-let"))),
						func() any {
							return alAnd(
								xalProperListP(nth(1, e)),
								func() any {
									return alAnd(
										xalMvI64BindersP(nth(1, e)),
										func() any {
											return alAnd(
												pairp(nth(2, e)),
												func() any {
													return alAnd(
														xalProperListP(nth(2, e)),
														func() any {
															return alAnd(
																xalMvMem(s, alHead(nth(2, e))),
																func() any {
																	return (xalProperListLen(nth(1, e)) == xalProperListLen(alGet(s, xalMvNm(alHead(nth(2, e))))))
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

// Counts the recognized uses of boxed names in e (own: the types of the enclosing boxed definition, or nil).
// local
func xalMvWalk(e any, s any, own any, tail any, acc any) any {
	if (!pairp(e)) {
		return acc
	} else {
		h := alHead(e)
		if alEq(h, alSym("quote")) {
			return acc
		} else if (!alTruthy(xalProperListP(e))) {
			return xalMvWalkAll([]any{alHead(e), alTail(e)}, s, own, acc)
		} else if alTruthy(xalMvBoxedBindP(e, s)) {
			return xalMvWalkBody(
				xalMvDrop(3, e),
				s,
				own,
				tail,
				xalMvWalkAll(alTail(nth(2, e)), s, own, xalMvHit(acc, alHead(nth(2, e)))),
			)
		} else if ((alEq(h, alSym("bind")) || alEq(h, alSym("mv-let"))) && (xalProperListLen(e) >= 4)) {
			return xalMvWalkBody(xalMvDrop(3, e), s, own, tail, xalMvWalk(nth(2, e), s, own, nil, acc))
		} else if ((alEq(h, alSym("let")) || alEq(h, alSym("let*"))) && (xalProperListLen(e) >= 3)) {
			return xalMvWalkBody(xalMvDrop(2, e), s, own, tail, xalMvWalkBinds(nth(1, e), s, own, acc))
		} else if (alEq(h, alSym("if")) && (xalProperListLen(e) == 4)) {
			return xalMvWalk(
				nth(3, e),
				s,
				own,
				tail,
				xalMvWalk(nth(2, e), s, own, tail, xalMvWalk(nth(1, e), s, own, nil, acc)),
			)
		} else if alEq(h, alSym("cond")) {
			return xalMvWalkCond(alTail(e), s, own, tail, acc)
		} else if alEq(h, alSym("progn")) {
			return xalMvWalkBody(alTail(e), s, own, tail, acc)
		} else if (alTruthy(tail) &&
			(!(own == nil)) &&
			alTruthy(xalMvMem(s, h)) &&
			alEqual(alGet(s, xalMvNm(h)), own)) {
			return xalMvWalkAll(alTail(e), s, own, xalMvHit(acc, h))
		} else if symbolp(h) {
			return xalMvWalkAll(alTail(e), s, own, acc)
		} else {
			return xalMvWalkAll(e, s, own, acc)
		}
	}
}

// Counts recognized uses across all top-level definitions; the walk only enters the body of a definition.
// local
func xalMvWalkForms(forms any, s any, acc any) any {
	if (forms == nil) {
		return acc
	} else {
		f := alHead(forms)
		c := xalMvCandidate(f)
		own := func() any { if ((!(c == nil)) && alTruthy(xalMvMem(s, alHead(c)))) { return alTail(c) }; return nil }()
		acc2 := func() any { if (pairp(f) && alTruthy(xalProperListP(f)) && (!(xalRootsDefName(f) == nil))) { return func() any { if (own == nil) { return xalMvWalkAll(alTail(alTail(f)), s, nil, acc) }; return xalMvWalk(nth(5, f), s, own, true, acc) }() }; return xalMvWalkAll([]any{f}, s, nil, acc) }()
		return xalMvWalkForms(alTail(forms), s, acc2)
	}
}

// Members whose body is tail-ok and whose every occurrence (beyond the defining name) is a recognized use.
// local
func xalMvKeep(forms any, s any, counts any, hits any, acc any) any {
	if (forms == nil) {
		return acc
	} else {
		c := xalMvCandidate(alHead(forms))
		k := func() any { if (c == nil) { return "" }; return xalMvNm(alHead(c)) }()
		ok := alAnd(
			(!(c == nil)),
			func() any {
				return alAnd(
					alHas(s, k),
					func() any {
						return alAnd(
							xalMvTailOk(nth(5, alHead(forms)), s, alTail(c)),
							func() any {
								return (alMapGetOr(counts, k, 0) == alWrap((1 + alMapGetOr(hits, k, 0))))
							},
						)
					},
				)
			},
		)
		return xalMvKeep(
			alTail(forms),
			s,
			counts,
			hits,
			func() any { if alTruthy(ok) { return alPut(acc, k, alTail(c)) }; return acc }(),
		)
	}
}

// Shrinks the candidate set to its greatest fixed point.
// local
func xalMvFix(forms any, s any, counts any) any {
	s2 := xalMvKeep(forms, s, counts, xalMvWalkForms(forms, s, map[any]any{}), map[any]any{})
	if (alLen(mapKeys(s2)) == alLen(mapKeys(s))) {
		return s
	} else {
		return xalMvFix(forms, s2, counts)
	}
}

// Assigns one struct index per distinct component type list in source order: list of (types . index).
// local
func xalMvStructs(forms any, s any, acc any) any {
	if (forms == nil) {
		return reverse(acc)
	} else {
		c := xalMvCandidate(alHead(forms))
		tys := func() any { if ((!(c == nil)) && alTruthy(xalMvMem(s, alHead(c)))) { return alTail(c) }; return nil }()
		return xalMvStructs(
			alTail(forms),
			s,
			func() any { if ((tys == nil) || (!(xalMvAssoc(tys, acc) == nil))) { return acc }; return alCons(alCons(tys, alWrap((1 + alLen(acc)))), acc) }(),
		)
	}
}

// Struct index of a component type list.
// local
func xalMvAssoc(tys any, tab any) any {
	if (tab == nil) {
		return nil
	} else if alEqual(alHead(alHead(tab)), tys) {
		return alTail(alHead(tab))
	} else {
		return xalMvAssoc(tys, alTail(tab))
	}
}

// Generated symbols: struct name, constructor, accessor and the depth-indexed temporary.
// local
func xalMvSname(k any) any {
	return alSym(alCat("XalMv", alStr(k)))
}

// local
func xalMvMake(k any) any {
	return alSym(alCat("make-xalmv", alStr(k)))
}

// local
func xalMvAcc(k any, i any) any {
	return alSym(alCat("xalmv", alStr(k), "-v", alStr(i)))
}

// local
func xalMvTmp(d any) any {
	return alSym(alCat("xal-mv-t", alStr(d)))
}

// `(struct XalMvK (v0 T1) ...)` declarations for the struct table.
// local
func xalMvStructForms(tab any, acc any) any {
	if (tab == nil) {
		return reverse(acc)
	} else {
		return xalMvStructForms(
			alTail(tab),
			alCons(alCons(alSym("struct"), alCons(xalMvSname(alTail(alHead(tab))), xalMvFields(alHead(alHead(tab)), 0, nil))), acc),
		)
	}
}

// Field list `(v0 T1) (v1 T2) ...`.
// local
func xalMvFields(tys any, i any, acc any) any {
	if (tys == nil) {
		return reverse(acc)
	} else {
		return xalMvFields(
			alTail(tys),
			alWrap((i + 1)),
			alCons([]any{alSym(alCat("v", alStr(i))), alHead(tys)}, acc),
		)
	}
}

// Accessor bindings for the binders of a rewritten bind, keeping each binder's type annotation.
// local
func xalMvAccBinds(bs any, k any, i any, tmp any, acc any) any {
	if (bs == nil) {
		return reverse(acc)
	} else {
		return xalMvAccBinds(
			alTail(bs),
			k,
			alWrap((i + 1)),
			tmp,
			alCons([]any{alHead(bs), []any{xalMvAcc(k, i), tmp}}, acc),
		)
	}
}

// Rewrites a list of forms in non-tail position.
// local
func xalMvRwAll(es any, ctx any, d any) any {
	if (!pairp(es)) {
		return es
	} else {
		return alCons(xalMvRw(alHead(es), ctx, nil, d), xalMvRwAll(alTail(es), ctx, d))
	}
}

// Rewrites a body: the last form keeps the tail flag.
// local
func xalMvRwBody(es any, ctx any, tail any, d any) any {
	if (!pairp(es)) {
		return es
	} else if (alTail(es) == nil) {
		return []any{xalMvRw(alHead(es), ctx, tail, d)}
	} else {
		return alCons(xalMvRw(alHead(es), ctx, nil, d), xalMvRwBody(alTail(es), ctx, tail, d))
	}
}

// Rewrites the values of a let header.
// local
func xalMvRwBinds(bs any, ctx any, d any) any {
	if (!pairp(bs)) {
		return bs
	} else {
		return alCons(func() any { if (pairp(alHead(bs)) && pairp(alTail(alHead(bs)))) { return []any{alHead(alHead(bs)), xalMvRw(alHead(alTail(alHead(bs))), ctx, nil, d)} }; return alHead(bs) }(), xalMvRwBinds(alTail(bs), ctx, d))
	}
}

// Rewrites cond clauses.
// local
func xalMvRwCond(cls any, ctx any, tail any, d any) any {
	if (!pairp(cls)) {
		return cls
	} else {
		return alCons(func() any { if pairp(alHead(cls)) { return alCons(xalMvRw(alHead(alHead(cls)), ctx, nil, d), xalMvRwBody(alTail(alHead(cls)), ctx, tail, d)) }; return alHead(cls) }(), xalMvRwCond(alTail(cls), ctx, tail, d))
	}
}

// Rewrites a boxed bind to `(let (((tmp XalMvK) call)) (let* ((b (xalmvK-vi tmp)) ...) body ...))`.
// local
func xalMvRwBind(e any, ctx any, tail any, d any) any {
	s := alAt(ctx, 0)
	k := xalMvAssoc(alGet(s, xalMvNm(alHead(nth(2, e)))), alAt(ctx, 1))
	tmp := xalMvTmp(d)
	call := alCons(alHead(nth(2, e)), xalMvRwAll(alTail(nth(2, e)), ctx, d))
	return []any{
		alSym("let"),
		[]any{[]any{[]any{tmp, xalMvSname(k)}, call}},
		alCons(alSym("let*"), alCons(xalMvAccBinds(nth(1, e), k, 0, tmp, nil), xalMvRwBody(xalMvDrop(3, e), ctx, tail, alWrap((d + 1))))),
	}
}

// Rewrites e; ctx is #(boxed-set struct-table own-index-or-nil), tail marks a boxed definition's tail position.
// local
func xalMvRw(e any, ctx any, tail any, d any) any {
	if (!(pairp(e) && alTruthy(xalProperListP(e)))) {
		return e
	} else {
		h := alHead(e)
		if alEq(h, alSym("quote")) {
			return e
		} else if alTruthy(xalMvBoxedBindP(e, alAt(ctx, 0))) {
			return xalMvRwBind(e, ctx, tail, d)
		} else if ((alEq(h, alSym("bind")) || alEq(h, alSym("mv-let"))) && (xalProperListLen(e) >= 4)) {
			return alCons(h, alCons(nth(1, e), alCons(xalMvRw(nth(2, e), ctx, nil, d), xalMvRwBody(xalMvDrop(3, e), ctx, tail, d))))
		} else if ((alEq(h, alSym("let")) || alEq(h, alSym("let*"))) && (xalProperListLen(e) >= 3)) {
			return alCons(h, alCons(xalMvRwBinds(nth(1, e), ctx, d), xalMvRwBody(xalMvDrop(2, e), ctx, tail, d)))
		} else if (alEq(h, alSym("if")) && (xalProperListLen(e) == 4)) {
			return []any{
				alSym("if"),
				xalMvRw(nth(1, e), ctx, nil, d),
				xalMvRw(nth(2, e), ctx, tail, d),
				xalMvRw(nth(3, e), ctx, tail, d),
			}
		} else if alEq(h, alSym("cond")) {
			return alCons(alSym("cond"), xalMvRwCond(alTail(e), ctx, tail, d))
		} else if alEq(h, alSym("progn")) {
			return alCons(alSym("progn"), xalMvRwBody(alTail(e), ctx, tail, d))
		} else if (alTruthy(tail) && (!(alAt(ctx, 2) == nil)) && alEqual(xalMvNm(h), "values")) {
			return alCons(xalMvMake(alAt(ctx, 2)), xalMvRwAll(alTail(e), ctx, d))
		} else if symbolp(h) {
			return alCons(h, xalMvRwAll(alTail(e), ctx, d))
		} else {
			return xalMvRwAll(e, ctx, d)
		}
	}
}

// Rewrites one top-level form: boxed definitions get the struct return type and boxed tails.
// local
func xalMvRwForm(f any, s any, tab any) any {
	c := xalMvCandidate(f)
	k := func() any { if ((!(c == nil)) && alTruthy(xalMvMem(s, alHead(c)))) { return xalMvAssoc(alTail(c), tab) }; return nil }()
	if (!(k == nil)) {
		return []any{
			nth(0, f),
			nth(1, f),
			nth(2, f),
			nth(3, f),
			xalMvSname(k),
			xalMvRw(nth(5, f), []any{s, tab, k}, true, 0),
		}
	} else if (pairp(f) && alTruthy(xalProperListP(f)) && (!(xalRootsDefName(f) == nil))) {
		return alCons(alHead(f), alCons(alHead(alTail(f)), xalMvRwAll(alTail(alTail(f)), []any{s, tab, nil}, 0)))
	} else {
		return f
	}
}

// Entry point: the boxed program, or forms unchanged when nothing qualifies or a reserved name is spelled.
func xalMvBoxForms(forms any) any {
	if ((!alTruthy(xalProperListP(forms))) ||
		(!alTruthy(xalMvExpandedTopP(forms))) ||
		alTruthy(xalMvAnyReserved([]any{forms}))) {
		return forms
	} else {
		s0 := xalMvCandidates(forms, xalMvDefCounts(forms, map[any]any{}), map[any]any{})
		s := func() any { if (mapKeys(s0) == nil) { return s0 }; return xalMvFix(forms, s0, xalMvCountSyms([]any{forms}, map[any]any{})) }()
		if (mapKeys(s) == nil) {
			return forms
		} else {
			tab := xalMvStructs(forms, s, nil)
			return append(
				xalMvStructForms(tab, nil),
				xalListMap(
					func(f any) any {
						return xalMvRwForm(f, s, tab)
					},
					forms,
				),
			)
		}
	}
}

// Check end-to-end lowering and parsing, including a rejected scalar use and a shadowed producer.
// !caps: !io
func xalStMvBoxing() bool {
	producer := []any{
		alSym("def-"),
		alSym("limb-pair"),
		[]any{[]any{alSym("x"), alSym("i64")}},
		alSym("->"),
		[]any{alSym("values"), alSym("i64"), alSym("i64")},
		[]any{alSym("values"), alSym("x"), []any{alSym("fx+"), alSym("x"), 1}},
	}
	tailer := []any{
		alSym("def-"),
		alSym("limb-copy"),
		[]any{[]any{alSym("x"), alSym("i64")}},
		alSym("->"),
		[]any{alSym("values"), alSym("i64"), alSym("i64")},
		[]any{alSym("limb-pair"), alSym("x")},
	}
	consumer := []any{
		alSym("def"),
		alSym("limb-sum"),
		[]any{[]any{alSym("x"), alSym("i64")}},
		alSym("->"),
		alSym("i64"),
		[]any{
			alSym("bind"),
			[]any{[]any{alSym("a"), alSym("i64")}, []any{alSym("b"), alSym("i64")}},
			[]any{alSym("limb-copy"), alSym("x")},
			[]any{alSym("fx+"), alSym("a"), alSym("b")},
		},
	}
	ok := []any{producer, tailer, consumer}
	scalar := []any{
		producer,
		[]any{
			alSym("def"),
			alSym("limb-first"),
			[]any{[]any{alSym("x"), alSym("i64")}},
			alSym("->"),
			alSym("i64"),
			[]any{alSym("limb-pair"), alSym("x")},
		},
	}
	shadow := []any{
		producer,
		[]any{
			alSym("def"),
			alSym("limb-shadow"),
			[]any{[]any{alSym("limb-pair"), alSym("i64")}},
			alSym("->"),
			alSym("i64"),
			alSym("limb-pair"),
		},
	}
	yes, code, _, _ := xalTranslateProgramRoots(ok, "BoxedLimbPair", nil, nil)
	bad, _, _, _ := xalTranslateProgramRoots(scalar, "UnboxedLimbPair", nil, nil)
	pass := alAnd(
		yes,
		func() any {
			return alAnd(
				xalStrContainsP(code, "structure Xalmv1 where"),
				func() any {
					return ((!alTruthy(bad)) && alEqual(xalMvBoxForms(shadow), shadow))
				},
			)
		},
	)
	print(alCat(func() any { if alTruthy(pass) { return "[PASS]" }; return "[FAIL]" }(), " fixnum product boxing: tail call, bind, scalar-use rejection and shadowing"))
	return pass
}

