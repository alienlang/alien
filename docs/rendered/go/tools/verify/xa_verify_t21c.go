// [Alien pure view (go) | 56 fns, 0 structs | 0 effectful]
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

// Surface parse node cap per linear length expression (Wave-T21 Section 4.2).
func xanT21cMaxNodes() any {
	return 32
}

// Surface parse nesting depth cap per linear length expression.
func xanT21cMaxDepth() any {
	return 8
}

// Distinct length variable cap per linear length expression.
func xanT21cMaxVars() any {
	return 8
}

// Surface literal and final canonical coefficient bound ([-1048576, 1048576]).
func xanT21cMaxLit() any {
	return 1048576
}

// Intermediate exact arithmetic work bound ([-2^30, 2^30]).
func xanT21cMaxWork() any {
	return 1073741824
}

// True when a type-position length expression is a compound list rather than an atom.
func xanT21cLinShapeP(x any) any {
	return alAnd(
		pairp(x),
		func() any {
			return alAnd(
				xanProperListP(x),
				func() any {
					return (symbolp(alHead(x)) && (!(alHead(x) == nil)) && (!(alEq(alHead(x), true))))
				},
			)
		},
	)
}

// Build a C10 fail-closed diagnostic for an unmodelled linear-length obligation.
func xanT21cC10(ctx any, reason any) any {
	return alCons(nil, alCat("Unmodelled length obligation in ", ctx, ": ", reason))
}

// Test whether an exact integer lies within the symmetric bound [-lim, lim].
// local
func xanT21cInBoundP(v any, lim any) any {
	return ((v >= (0 - lim)) && (v <= lim))
}

// Compare two symbols by their lowercased string names for canonical term ordering.
// local
func xanT21cSymLtP(a any, b any) any {
	sa := stringDowncase(alStr(a))
	sb := stringDowncase(alStr(b))
	return xanStrLtLoop(sa, sb, 0, alLen(sa), alLen(sb))
}

// Merge two sorted (sym . coeff) term lists with exact addition, checking intermediate bounds.
// local
func xanT21cMergeTerms(as any, bs any, acc any) any {
	if ((as == nil) && (bs == nil)) {
		return alCons(true, reverse(acc))
	} else if (as == nil) {
		return alCons(true, xanRevAppend(acc, bs))
	} else if (bs == nil) {
		return alCons(true, xanRevAppend(acc, as))
	} else {
		a := alHead(as)
		b := alHead(bs)
		va := alHead(a)
		vb := alHead(b)
		if alEq(va, vb) {
			c := (alTail(a) + alTail(b))
			if (!(alTruthy(xanT21cInBoundP(c, xanT21cMaxWork())))) {
				return alCons(nil, "budget")
			} else {
				return xanT21cMergeTerms(
					alTail(as),
					alTail(bs),
					func() any { if (c == 0) { return acc }; return alCons(alCons(va, c), acc) }(),
				)
			}
		} else if alTruthy(xanT21cSymLtP(va, vb)) {
			return xanT21cMergeTerms(alTail(as), bs, alCons(a, acc))
		} else {
			return xanT21cMergeTerms(as, alTail(bs), alCons(b, acc))
		}
	}
}

// Scale every coefficient in a term list by a non-negative integer k, checking intermediate bounds.
// local
func xanT21cScaleTerms(ts any, k any, acc any) any {
	if (ts == nil) {
		return alCons(true, reverse(acc))
	} else if (k == 0) {
		return alCons(true, nil)
	} else {
		c := (alTail(alHead(ts)) * k)
		if (!(alTruthy(xanT21cInBoundP(c, xanT21cMaxWork())))) {
			return alCons(nil, "budget")
		} else {
			return xanT21cScaleTerms(alTail(ts), k, alCons(alCons(alHead(alHead(ts)), c), acc))
		}
	}
}

// Negate every coefficient in a term list, checking intermediate bounds.
// local
func xanT21cNegTerms(ts any, acc any) any {
	if (ts == nil) {
		return alCons(true, reverse(acc))
	} else {
		c := (0 - alTail(alHead(ts)))
		if (!(alTruthy(xanT21cInBoundP(c, xanT21cMaxWork())))) {
			return alCons(nil, "budget")
		} else {
			return xanT21cNegTerms(alTail(ts), alCons(alCons(alHead(alHead(ts)), c), acc))
		}
	}
}

// Add two canonical linear forms (c0 . terms), enforcing the intermediate work and variable caps.
// local
func xanT21cLinAdd(l1 any, l2 any) any {
	c0 := (alHead(l1) + alHead(l2))
	if (!(alTruthy(xanT21cInBoundP(c0, xanT21cMaxWork())))) {
		return alCons(nil, "budget")
	} else {
		return xanLetOk(
			(ts(xanT21cMergeTerms(alTail(l1), alTail(l2), nil)))(),
			func() any { if (xanProperListLen(ts) > xanT21cMaxVars()) { return alCons(nil, "budget") }; return alCons(true, alCons(c0, ts)) }(),
		)
	}
}

// Subtract canonical linear form l2 from l1 within intermediate work and variable caps.
// local
func xanT21cLinSub(l1 any, l2 any) any {
	c0 := (0 - alHead(l2))
	if (!(alTruthy(xanT21cInBoundP(c0, xanT21cMaxWork())))) {
		return alCons(nil, "budget")
	} else {
		return xanLetOk((nts(xanT21cNegTerms(alTail(l2), nil)))(), xanT21cLinAdd(l1, alCons(c0, nts)))
	}
}

// Scale a canonical linear form by non-negative integer k within intermediate work bounds.
// local
func xanT21cLinScale(l any, k any) any {
	c0 := (alHead(l) * k)
	if (!(alTruthy(xanT21cInBoundP(c0, xanT21cMaxWork())))) {
		return alCons(nil, "budget")
	} else {
		return xanLetOk((ts(xanT21cScaleTerms(alTail(l), k, nil)))(), alCons(true, alCons(c0, ts)))
	}
}

// Verify final canonical constant and every coefficient lie in [-1048576, 1048576].
// local
func xanT21cCanonBoundsOkP(ts any) any {
	if (ts == nil) {
		return true
	} else if (!(alTruthy(xanT21cInBoundP(alTail(alHead(ts)), xanT21cMaxLit())))) {
		return nil
	} else {
		return xanT21cCanonBoundsOkP(alTail(ts))
	}
}

// Parse a list of + operands and accumulate their canonical sum and AST node count.
// local
func xanT21cParseSum(args any, tpSet any, depth any, nodes any, acc any, root any) any {
	if (args == nil) {
		return alCons(true, alCons(acc, nodes))
	} else {
		return xanLetOk(
			(r(xanT21cParseRec(alHead(args), tpSet, depth, nodes, root)))(),
			func() any {
				sr := xanT21cLinAdd(acc, alHead(r))
				if (alHead(sr) == nil) {
					return alCons(nil, alCat("Type error: length ", alStr(root), " exceeds the length budget"))
				} else {
					return xanT21cParseSum(alTail(args), tpSet, depth, alTail(r), alTail(sr), root)
				}
			}(),
		)
	}
}

// Parse a (* a b) length expression: one operand must be a non-negative literal in budget.
// local
func xanT21cParseMul(a any, b any, tpSet any, depth any, nodes any, root any) any {
	aLit := (numberp(a) && (!f64p(a)))
	bLit := (numberp(b) && (!f64p(b)))
	if ((!alTruthy(aLit)) && (!alTruthy(bLit))) {
		return alCons(nil, alCat("Type error: nonlinear length ", alStr(root), ": a length may multiply a variable only by a non-negative integer literal"))
	} else if (alTruthy(aLit) && (a < 0)) {
		return alCons(nil, alCat("Type error: nonlinear length ", alStr(root), ": a length may multiply a variable only by a non-negative integer literal"))
	} else if (alTruthy(bLit) && (b < 0)) {
		return alCons(nil, alCat("Type error: nonlinear length ", alStr(root), ": a length may multiply a variable only by a non-negative integer literal"))
	} else if ((alTruthy(aLit) && (a > xanT21cMaxLit())) || (alTruthy(bLit) && (b > xanT21cMaxLit()))) {
		return alCons(nil, alCat("Type error: length ", alStr(root), " exceeds the length budget"))
	} else if alTruthy(aLit) {
		return xanLetOk(
			(r(xanT21cParseRec(b, tpSet, depth, alWrap((nodes + 1)), root)))(),
			func() any {
				sr := xanT21cLinScale(alHead(r), a)
				if (alHead(sr) == nil) {
					return alCons(nil, alCat("Type error: length ", alStr(root), " exceeds the length budget"))
				} else {
					return alCons(true, alCons(alTail(sr), alTail(r)))
				}
			}(),
		)
	} else {
		return xanLetOk(
			(r(xanT21cParseRec(a, tpSet, depth, alWrap((nodes + 1)), root)))(),
			func() any {
				sr := xanT21cLinScale(alHead(r), b)
				if (alHead(sr) == nil) {
					return alCons(nil, alCat("Type error: length ", alStr(root), " exceeds the length budget"))
				} else {
					return alCons(true, alCons(alTail(sr), alTail(r)))
				}
			}(),
		)
	}
}

// Recursively parse and fold one length expression under node and depth budgets.
// local
func xanT21cParseRec(e any, tpSet any, depth any, nodes any, root any) any {
	n1 := alWrap((nodes + 1))
	if ((depth > xanT21cMaxDepth()) || (n1 > xanT21cMaxNodes())) {
		return alCons(nil, alCat("Type error: length ", alStr(root), " exceeds the length budget"))
	} else if f64p(e) {
		return alCons(nil, alCat("Type error: length ", alStr(root), " exceeds the length budget"))
	} else if numberp(e) {
		if (e < 0) {
			return alCons(nil, alCat("Type error: length ", alStr(e), " is negative"))
		} else if (e > xanT21cMaxLit()) {
			return alCons(nil, alCat("Type error: length ", alStr(root), " exceeds the length budget"))
		} else {
			return alCons(true, alCons(alCons(e, nil), n1))
		}
	} else if alTruthy(xanNameSymP(e)) {
		if ((!(tpSet == nil)) && alHas(tpSet, e)) {
			return alCons(true, alCons(alCons(0, []any{alCons(e, 1)}), n1))
		} else {
			return alCons(nil, alCat("Type error: undeclared length parameter ", alStr(e)))
		}
	} else if (!(pairp(e) &&
		alTruthy(xanProperListP(e)) &&
		symbolp(alHead(e)) &&
		(!(alHead(e) == nil)) &&
		(!(alEq(alHead(e), true))))) {
		return alCons(nil, alCat("Type error: invalid length expression ", alStr(e)))
	} else {
		op := alHead(e)
		args := alTail(e)
		argc := xanProperListLen(args)
		d1 := alWrap((depth + 1))
		if alEq(op, alSym("+")) {
			if ((argc < 2) || (argc > 8)) {
				return alCons(nil, alCat("Type error: length ", alStr(root), " exceeds the length budget"))
			} else {
				return xanT21cParseSum(args, tpSet, d1, n1, alCons(0, nil), root)
			}
		} else if alEq(op, alSym("-")) {
			if (!(argc == 2)) {
				return alCons(nil, alCat("Type error: length ", alStr(root), " exceeds the length budget"))
			} else {
				return xanLetOk(
					(r1(xanT21cParseRec(nth(0, args), tpSet, d1, n1, root)))(r2(xanT21cParseRec(nth(1, args), tpSet, d1, alTail(r1), root))),
					func() any {
						sr := xanT21cLinSub(alHead(r1), alHead(r2))
						if (alHead(sr) == nil) {
							return alCons(nil, alCat("Type error: length ", alStr(root), " exceeds the length budget"))
						} else {
							return alCons(true, alCons(alTail(sr), alTail(r2)))
						}
					}(),
				)
			}
		} else if alEq(op, alSym("*")) {
			if (!(argc == 2)) {
				return alCons(nil, alCat("Type error: length ", alStr(root), " exceeds the length budget"))
			} else {
				return xanT21cParseMul(nth(0, args), nth(1, args), tpSet, d1, n1, root)
			}
		} else {
			return alCons(nil, alCat("Type error: ", alStr(op), " is not a length operator; lengths use +, - and * by an integer literal"))
		}
	}
}

// Parse and canonicalize a surface length expression, checking final bounds and negative constants.
func xanT21cParseLin(expr any, tpSet any) any {
	return xanLetOk(
		(r(xanT21cParseRec(expr, tpSet, 0, 0, expr)))(),
		func() any {
			lin := alHead(r)
			c0 := alHead(lin)
			ts := alTail(lin)
			if ((!(alTruthy(xanT21cInBoundP(c0, xanT21cMaxLit())))) ||
				(!alTruthy(xanT21cCanonBoundsOkP(ts))) ||
				(xanProperListLen(ts) > xanT21cMaxVars())) {
				return alCons(nil, alCat("Type error: length ", alStr(expr), " exceeds the length budget"))
			} else if ((ts == nil) && (c0 < 0)) {
				return alCons(nil, alCat("Type error: length ", alStr(expr), " is negative"))
			} else {
				return alCons(true, lin)
			}
		}(),
	)
}

// True when x is a valid compound linear length slot under tp-set (admitted by xan-t12-tylen-slot-p).
func xanT21cLinSlotP(x any, tpSet any) any {
	return alAnd(xanT21cLinShapeP(x), func() any { return (!(alHead(xanT21cParseLin(x, tpSet)) == nil)) })
}

// Diagnose a malformed length slot inside a vector type expression, or nil when not a bad length.
func xanT21cDiagnoseBadVecLen(ty any, tpSet any) any {
	ix := xanT12TylenIndex(ty)
	if (ix == nil) {
		return nil
	} else if (alTruthy(xanT21cLinShapeP(ix)) ||
		(numberp(ix) && (!f64p(ix)) && ((ix < 0) || (ix > xanT21cMaxLit())))) {
		r := xanT21cParseLin(ix, tpSet)
		if (alHead(r) == nil) {
			return alTail(r)
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Collect every bound variable symbol referenced by a vector type's length slot (atomic or compound).
func xanT21cTypeLenVars(ty any, tpSet any, acc any) any {
	ix := xanT12TylenIndex(ty)
	if (ix == nil) {
		return acc
	} else if (alTruthy(xanNameSymP(ix)) && (!(tpSet == nil)) && alHas(tpSet, ix)) {
		if alTruthy(member(ix, acc)) {
			return acc
		} else {
			return alCons(ix, acc)
		}
	} else if alTruthy(xanT21cLinShapeP(ix)) {
		r := xanT21cParseLin(ix, tpSet)
		if (alHead(r) == nil) {
			return acc
		} else {
			return xanT21cCollectTermVars(alTail(alTail(r)), acc)
		}
	} else {
		return acc
	}
}

// Push variable names from a canonical linear term list onto acc without duplicates.
// local
func xanT21cCollectTermVars(ts any, acc any) any {
	if (ts == nil) {
		return acc
	} else {
		v := alHead(alHead(ts))
		return xanT21cCollectTermVars(
			alTail(ts),
			func() any { if alTruthy(member(v, acc)) { return acc }; return alCons(v, acc) }(),
		)
	}
}

// True when any parameter or return type carries a compound length expression.
func xanT21cSigHasCompoundP(types any, retTy any) any {
	if pairp(types) {
		if alTruthy(xanT21cLinShapeP(xanT12TylenIndex(alHead(types)))) {
			return true
		} else {
			return xanT21cSigHasCompoundP(alTail(types), retTy)
		}
	} else {
		return xanT21cLinShapeP(xanT12TylenIndex(retTy))
	}
}

// True when canonical form c0 + sum(ci * vi) is syntactically non-negative (c0 >= 0 and all ci >= 0).
// local
func xanT21cNonnegSynP(lin any) any {
	return alAnd((alHead(lin) >= 0), func() any { return xanT21cCoeffsNonnegP(alTail(lin)) })
}

// Check that every coefficient in a canonical term list is non-negative.
// local
func xanT21cCoeffsNonnegP(ts any) any {
	if (ts == nil) {
		return true
	} else if (alTail(alHead(ts)) < 0) {
		return nil
	} else {
		return xanT21cCoeffsNonnegP(alTail(ts))
	}
}

// Build a positive Alien arithmetic term for (v . c) with c > 0 using anchor-expr.
// local
func xanT21cPosTermExpr(c any, aexpr any) any {
	if (c == 1) {
		return aexpr
	} else {
		return []any{alSym("*"), c, aexpr}
	}
}

// Partition canonical terms into positive and negated-negative Alien arithmetic operand lists.
// local
func xanT21cSplitExprTerms(ts any, amap any, pos any, neg any) any {
	if (ts == nil) {
		return alCons(reverse(pos), reverse(neg))
	} else {
		v := alHead(alHead(ts))
		c := alTail(alHead(ts))
		ae := alAt(alGet(amap, v), 2)
		if (c > 0) {
			return xanT21cSplitExprTerms(alTail(ts), amap, alCons(xanT21cPosTermExpr(c, ae), pos), neg)
		} else {
			return xanT21cSplitExprTerms(alTail(ts), amap, pos, alCons(xanT21cPosTermExpr((0 - c), ae), neg))
		}
	}
}

// Fold a non-empty list of Alien terms into binary + expressions.
// local
func xanT21cFoldPlus(xs any) any {
	if (xs == nil) {
		return 0
	} else if (alTail(xs) == nil) {
		return alHead(xs)
	} else {
		return []any{alSym("+"), alHead(xs), xanT21cFoldPlus(alTail(xs))}
	}
}

// Instantiate a canonical linear length expression over the parameter anchor map as an Alien term.
// local
func xanT21cSubstLin(lin any, amap any) any {
	c0 := alHead(lin)
	sp := xanT21cSplitExprTerms(alTail(lin), amap, nil, nil)
	pos0 := alHead(sp)
	neg0 := alTail(sp)
	pos := func() any { if (c0 > 0) { return alCons(c0, pos0) }; return pos0 }()
	neg := func() any { if (c0 < 0) { return alCons((0 - c0), neg0) }; return neg0 }()
	if ((pos == nil) && (neg == nil)) {
		return 0
	} else if (neg == nil) {
		return xanT21cFoldPlus(pos)
	} else if (pos == nil) {
		return []any{alSym("-"), 0, xanT21cFoldPlus(neg)}
	} else {
		return []any{alSym("-"), xanT21cFoldPlus(pos), xanT21cFoldPlus(neg)}
	}
}

// Parse every parameter's length slot into entries (vec pname fam op lin is-compound).
// local
func xanT21cCollectParamLens(names any, types any, tpSet any, acc any) any {
	if ((names == nil) || (types == nil)) {
		return alCons(true, reverse(acc))
	} else {
		ty := alHead(types)
		ix := xanT12TylenIndex(ty)
		if (ix == nil) {
			return xanT21cCollectParamLens(alTail(names), alTail(types), tpSet, acc)
		} else {
			return xanLetOk(
				(lin(xanT21cParseLin(ix, tpSet)))(),
				func() any {
					fam := xanUnbangTypeStr(alHead(ty))
					op := xanT12TylenOp(ty)
					return xanT21cCollectParamLens(
						alTail(names),
						alTail(types),
						tpSet,
						alCons([]any{alHead(names), fam, op, lin, xanT21cLinShapeP(ix)}, acc),
					)
				}(),
			)
		}
	}
}

// Count how many parameter length entries mention variable v.
// local
func xanT21cCountVarParams(pents any, v any, n any) any {
	if (pents == nil) {
		return n
	} else {
		hasV := (!(assoc(v, alTail(alAt(alHead(pents), 3))) == nil))
		return xanT21cCountVarParams(
			alTail(pents),
			v,
			func() any { if alTruthy(hasV) { return alWrap((n + 1)) }; return n }(),
		)
	}
}

// Find leftmost atomic parameter (c0=0, terms=((v . 1))) for v, preferring modelled families.
// local
func xanT21cFindAtomicAnchor(pents any, v any, wantModelled any) any {
	if (pents == nil) {
		return nil
	} else {
		e := alHead(pents)
		op := alAt(e, 2)
		lin := alAt(e, 3)
		ts := alTail(lin)
		isAtom := ((alHead(lin) == 0) &&
			pairp(ts) &&
			(alTail(ts) == nil) &&
			alEq(alHead(alHead(ts)), v) &&
			(alTail(alHead(ts)) == 1))
		if (alTruthy(isAtom) && ((!alTruthy(wantModelled)) || (!(op == nil)))) {
			return e
		} else {
			return xanT21cFindAtomicAnchor(alTail(pents), v, wantModelled)
		}
	}
}

// Find a unique self-anchor parameter for v: terms=((v . k)) with k >= 1 and v in no other param.
// local
func xanT21cFindSelfAnchor(pents any, v any) any {
	if (!(xanT21cCountVarParams(pents, v, 0) == 1)) {
		return nil
	} else {
		return xanT21cFindSelfAnchorLoop(pents, v)
	}
}

// Scan parameter entries for the unique single-variable linear entry mentioning v.
// local
func xanT21cFindSelfAnchorLoop(pents any, v any) any {
	if (pents == nil) {
		return nil
	} else {
		e := alHead(pents)
		ts := alTail(alAt(e, 3))
		if (pairp(ts) && (alTail(ts) == nil) && alEq(alHead(alHead(ts)), v) && (alTail(alHead(ts)) > 0)) {
			return e
		} else {
			return xanT21cFindSelfAnchorLoop(alTail(pents), v)
		}
	}
}

// Resolve the anchor for one length variable v, returning (cons t (cons anchor-entry extra-reqs)) or C10.
// local
func xanT21cResolveOneAnchor(v any, pents any, ctx any) any {
	modAt := xanT21cFindAtomicAnchor(pents, v, true)
	if (!(modAt == nil)) {
		return alCons(true, alCons([]any{alSym("atomic"), alAt(modAt, 0), []any{alAt(modAt, 2), alAt(modAt, 0)}}, nil))
	} else {
		fltAt := xanT21cFindAtomicAnchor(pents, v, nil)
		if (!(fltAt == nil)) {
			return alCons(true, alCons([]any{alSym("float"), alAt(fltAt, 0), nil}, nil))
		} else {
			sa := xanT21cFindSelfAnchor(pents, v)
			if (sa == nil) {
				return xanT21cC10(ctx, alCat("length variable ", alStr(v), " has no modelled anchor parameter"))
			} else {
				pname := alAt(sa, 0)
				op := alAt(sa, 2)
				lin := alAt(sa, 3)
				c0 := alHead(lin)
				k := alTail(alHead(alTail(lin)))
				if (k > 1) {
					return xanT21cC10(ctx, alCat("self-anchor for ", alStr(v), " requires divisibility by ", alStr(k)))
				} else if (op == nil) {
					return xanT21cC10(ctx, alCat("self-anchor for ", alStr(v), " depends on an unmodelled float lane"))
				} else {
					lt := []any{op, pname}
					aexpr := func() any {
						if (c0 == 0) {
							return lt
						} else if (c0 > 0) {
							return []any{alSym("-"), lt, c0}
						} else {
							return []any{alSym("+"), lt, (0 - c0)}
						}
					}()
					req := func() any { if (c0 > 0) { return []any{[]any{alSym(">="), lt, c0}} }; return nil }()
					return alCons(true, alCons([]any{alSym("self"), pname, aexpr}, req))
				}
			}
		}
	}
}

// Resolve anchors for all length variables in a signature, accumulating self-anchor non-negativity reqs.
// local
func xanT21cBuildAnchors(lvs any, pents any, ctx any, amap any, reqs any) any {
	if (lvs == nil) {
		return alCons(true, alCons(amap, reverse(reqs)))
	} else {
		return xanLetOk(
			(r(xanT21cResolveOneAnchor(alHead(lvs), pents, ctx)))(),
			xanT21cBuildAnchors(
				alTail(lvs),
				pents,
				ctx,
				alPut(amap, alHead(lvs), alHead(r)),
				xanRevAppend(alTail(r), reqs),
			),
		)
	}
}

// Verify no variable in a canonical term list relies on an unmodelled float-lane anchor.
// local
func xanT21cCheckNoFloatAnchor(ts any, amap any, ctx any) any {
	if (ts == nil) {
		return alCons(true, nil)
	} else {
		v := alHead(alHead(ts))
		a := alGet(amap, v)
		if ((a == nil) || alEq(alAt(a, 0), alSym("float"))) {
			return xanT21cC10(
				ctx,
				alCat("length variable ", alStr(v), " depends on an unmodelled float-lane anchor"),
			)
		} else {
			return xanT21cCheckNoFloatAnchor(alTail(ts), amap, ctx)
		}
	}
}

// True when parameter entry e is already used as the atomic or self anchor for its sole variable.
// local
func xanT21cIsAnchorParamP(e any, amap any) any {
	ts := alTail(alAt(e, 3))
	v := func() any { if (pairp(ts) && (alTail(ts) == nil)) { return alHead(alHead(ts)) }; return nil }()
	a := func() any { if (v == nil) { return nil }; return alGet(amap, v) }()
	return ((!(a == nil)) && alEq(alAt(a, 1), alAt(e, 0)))
}

// Emit implicit linear entry preconditions for every parameter length entry, failing closed on float lanes.
// local
func xanT21cEmitParamFacts(pents any, amap any, ctx any, acc any) any {
	if (pents == nil) {
		return alCons(true, reverse(acc))
	} else {
		e := alHead(pents)
		pname := alAt(e, 0)
		fam := alAt(e, 1)
		op := alAt(e, 2)
		lin := alAt(e, 3)
		isCmp := alAt(e, 4)
		if (op == nil) {
			if alTruthy(isCmp) {
				return xanT21cC10(ctx, alCat("compound length on unmodelled float lane ", fam))
			} else {
				return xanT21cEmitParamFacts(alTail(pents), amap, ctx, acc)
			}
		} else if ((alTail(lin) == nil) && (!alTruthy(isCmp))) {
			return xanT21cEmitParamFacts(alTail(pents), amap, ctx, acc)
		} else {
			return xanLetOk(
				(_f(xanT21cCheckNoFloatAnchor(alTail(lin), amap, ctx)))(),
				func() any {
					expr := xanT21cSubstLin(lin, amap)
					acc1 := func() any { if alTruthy(xanT21cIsAnchorParamP(e, amap)) { return acc }; return alCons([]any{alSym("="), []any{op, pname}, expr}, acc) }()
					acc2 := func() any { if (alTruthy(xanT21cNonnegSynP(lin)) || alTruthy(xanT21cIsAnchorParamP(e, amap))) { return acc1 }; return alCons([]any{alSym(">="), expr, 0}, acc1) }()
					return xanT21cEmitParamFacts(alTail(pents), amap, ctx, acc2)
				}(),
			)
		}
	}
}

// Emit implicit return length obligation and any return-only L >= 0 entry guard.
// local
func xanT21cEmitRetFacts(retTy any, tpSet any, amap any, ctx any) any {
	ix := xanT12TylenIndex(retTy)
	if (ix == nil) {
		return alCons(true, alCons(nil, nil))
	} else {
		return xanLetOk(
			(lin(xanT21cParseLin(ix, tpSet)))(),
			func() any {
				fam := xanUnbangTypeStr(alHead(retTy))
				op := xanT12TylenOp(retTy)
				isCmp := xanT21cLinShapeP(ix)
				if (op == nil) {
					return xanT21cC10(ctx, alCat("return length on unmodelled float lane ", fam))
				} else if ((alTail(lin) == nil) && (!alTruthy(isCmp))) {
					return alCons(true, alCons(nil, nil))
				} else {
					return xanLetOk(
						(_f(xanT21cCheckNoFloatAnchor(alTail(lin), amap, ctx)))(),
						func() any {
							expr := xanT21cSubstLin(lin, amap)
							req := func() any { if alTruthy(xanT21cNonnegSynP(lin)) { return nil }; return []any{[]any{alSym(">="), expr, 0}} }()
							ens := []any{[]any{alSym("="), []any{op, alSym("result")}, expr}}
							return alCons(true, alCons(req, ens))
						}(),
					)
				}
			}(),
		)
	}
}

// Whole-signature Pillar C length-fact builder called when a signature has any compound length.
func xanT21cVlenSigFacts(names any, types any, retTy any, tps any, tpSet any, ctx any) any {
	allTys := func() any { if (retTy == nil) { return types }; return append(types, []any{retTy}) }()
	bad := func() any { if (tps == nil) { return nil }; return xanT12VlenTvarConflict(allTys, tps, tpSet) }()
	if (!(bad == nil)) {
		return alCons(nil, alCat("Type parameter '", alStr(bad), "' of ", ctx, " is used as both a vector length index and an element type"))
	} else {
		return xanLetOk(
			(pents(xanT21cCollectParamLens(names, types, tpSet, nil)))(),
			func() any {
				lvs := xanT12LenTvars(allTys, tpSet, nil)
				return xanLetOk(
					(ar(xanT21cBuildAnchors(lvs, pents, ctx, map[any]any{}, nil)))(
						preqs(xanT21cEmitParamFacts(pents, alHead(ar), ctx, nil)),
						rres(xanT21cEmitRetFacts(retTy, tpSet, alHead(ar), ctx)),
					),
					alCons(true, alCons(xanAppendFast(alTail(ar), xanAppendFast(preqs, alHead(rres))), alTail(rres))),
				)
			}(),
		)
	}
}

// True when op is one of the six Wave-T21 Pillar C vector builtins.
func xanT21cVecxOpP(op any) any {
	return (alEq(op, alSym("vec-append")) ||
		alEq(op, alSym("vec-push")) ||
		alEq(op, alSym("vec-sub")) ||
		alEq(op, alSym("vec-take")) ||
		alEq(op, alSym("vec-drop")) ||
		alEq(op, alSym("vec-tail")))
}

// Classify a symbolic vector kind into (vec fam cap res-k elem-k ref-k st1) or an error/C10 pair.
// Unparameterized `'vec` may promote to `(vec T)` when `check-empty` proves `len(vid) == 0`, or when the caller proves
// the sliced result length is 0 (so zero unchecked elements can enter `(vec T)`).
// local
func xanT21cVecFam(vid any, k any, st any, expK any, op any, checkEmpty any) any {
	if alEq(k, alSym("i64vec")) {
		return alCons(true, []any{alSym("i64vec"), xanI64vecCap(), alSym("i64vec"), alSym("int"), nil, st})
	} else if alEq(k, alSym("i32vec")) {
		return alCons(true, []any{alSym("i32vec"), xanI32vecCap(), alSym("i32vec"), alSym("int"), nil, st})
	} else if alEq(k, alSym("u8vec")) {
		return alCons(true, []any{alSym("u8vec"), xanU8vecCap(), alSym("u8vec"), alSym("int"), nil, st})
	} else if alEq(k, alSym("f32vec")) {
		return alCons(true, []any{alSym("f32vec"), xanF32vecCap(), alSym("f32vec"), alSym("float"), nil, st})
	} else if alEq(k, alSym("f64vec")) {
		return xanT21cC10(alStr(op), "f64-vec is an unmodelled float lane")
	} else if (pairp(k) && alEq(alHead(k), alSym("vec"))) {
		return alCons(true, []any{alSym("vec"), 33554432, k, alTail(k), xanT18RefContainerElemRef(k), st})
	} else if (alTruthy(xanTupleKindP(k)) && pairp(alTail(k)) && alTruthy(xanAllKindsEqualP(alTail(k)))) {
		ek := alHead(alTail(k))
		return alCons(true, []any{alSym("vec"), 33554432, alCons(alSym("vec"), ek), ek, nil, st})
	} else if (alEq(k, alSym("vec")) && pairp(expK) && alEq(alHead(expK), alSym("vec"))) {
		if alTruthy(checkEmpty) {
			lr := xanStVlen(st, vid)
			pr := xanVcProveLe(
				alTail(lr),
				xanLinVar(alHead(lr)),
				alCat(alStr(op), " requires empty vec to promote unparameterized vec"),
			)
			if alTruthy(alHead(pr)) {
				return alCons(true, []any{alSym("vec"), 33554432, expK, alTail(expK), xanT18RefContainerElemRef(expK), alTail(pr)})
			} else {
				return alCons(nil, alCat(alStr(op), " cannot promote non-empty unparameterized vec to ", alStr(expK)))
			}
		} else {
			return alCons(true, []any{alSym("vec"), 33554432, expK, alTail(expK), xanT18RefContainerElemRef(expK), st})
		}
	} else {
		return alCons(nil, alCat(alStr(op), " requires a modelled vector family, got ", alStr(k)))
	}
}

// Prove that a slice of an unparameterized `'vec` has result length 0 before promoting it to `(vec T)`.
// local
func xanT21cCheckUnparamEmptyRes(op any, vk any, expK any, st any, resLenLin any) any {
	if alEq(vk, alSym("vec")) {
		pr := xanVcProveLe(
			st,
			resLenLin,
			alCat(alStr(op), " requires empty result to promote unparameterized vec"),
		)
		if alTruthy(alHead(pr)) {
			return pr
		} else {
			return alCons(nil, alCat(alStr(op), " cannot promote non-empty unparameterized vec to ", alStr(expK)))
		}
	} else {
		return alCons(true, st)
	}
}

// Intern the vector length of vid, pinning fixed tuple lengths when needed.
// local
func xanT21cVlenOf(st any, vid any, k any) any {
	return xanStVlen(
		func() any { if alTruthy(xanTupleKindP(k)) { return xanStAssumeTupleLen(st, vid, k) }; return st }(),
		vid,
	)
}

// Evaluate (vec-append a b) on one branch: check family/element match and sum <= max-len, then add length law.
// local
func xanT21cAppendOne(aId any, bId any, ka any, kb any, st any, expK any) any {
	return xanLetOk(
		(fa(xanT21cVecFam(aId, ka, st, expK, alSym("vec-append"), true)))(fb(xanT21cVecFam(bId, kb, alAt(fa, 5), expK, alSym("vec-append"), true))),
		func() any {
			if (!(alEq(alAt(fa, 0), alAt(fb, 0)))) {
				return alCons(nil, alCat("vec-append family mismatch: ", alStr(alAt(fa, 0)), " vs ", alStr(alAt(fb, 0))))
			} else if (alEq(alAt(fa, 0), alSym("vec")) && (!(alEqual(alAt(fa, 2), alAt(fb, 2))))) {
				return alCons(nil, alCat("vec-append element type mismatch: ", alStr(alAt(fa, 3)), " vs ", alStr(alAt(fb, 3))))
			} else {
				cap_2 := alAt(fa, 1)
				rk := alAt(fa, 2)
				la := xanT21cVlenOf(alAt(fb, 5), aId, ka)
				lb := xanT21cVlenOf(alTail(la), bId, kb)
				sumLe := xanLinAdd(xanLinAdd(xanLinVar(alHead(la)), xanLinVar(alHead(lb))), xanLinConst((0 - cap_2)))
				return xanLetOk(
					(r1(
						xanVcProveLe(
							alTail(lb),
							sumLe,
							alCat("vec-append result length <= max-len (", alStr(cap_2), ")"),
						),
					))(),
					func() any {
						ar := xanStApp(
							r1,
							alCat("vapp:", alStr(alAt(fa, 0))),
							alCons(alSym("vapp"), alAt(fa, 0)),
							[]any{aId, bId},
							rk,
						)
						nid := alHead(ar)
						nlr := xanStVlen(alTail(ar), nid)
						s2 := xanStAddEqInt(
							alTail(nlr),
							xanLinSub(xanLinVar(alHead(nlr)), xanLinAdd(xanLinVar(alHead(la)), xanLinVar(alHead(lb)))),
						)
						return alCons(true, []any{nid, rk, s2})
					}(),
				)
			}
		}(),
	)
}

// True when a symbolic kind is an exact or fixnum integer ('int or 'exint).
// local
func xanT21cIntKP(k any) any {
	return (alEq(k, alSym("int")) || alEq(k, alSym("exint")))
}

// Prove element conversion / range obligation for (vec-push v x) across all modelled families.
// local
func xanT21cPushElemVc(st any, fam any, ek any, refK any, xId any, xk any, genv any) any {
	if alEq(fam, alSym("i64vec")) {
		if (!alTruthy(xanT21cIntKP(xk))) {
			return alCons(nil, alCat("vec-push i64-vec element must be int, got ", alStr(xk)))
		} else {
			return xanVcProveRange(st, xId, xanI64RawMin(), xanI64RawMax(), "vec-push i64-vec element i64")
		}
	} else if alEq(fam, alSym("i32vec")) {
		if (!alTruthy(xanT21cIntKP(xk))) {
			return alCons(nil, alCat("vec-push i32-vec element must be int, got ", alStr(xk)))
		} else {
			return xanVcProveRange(st, xId, xanI32Min(), xanI32Max(), "vec-push i32-vec element i32")
		}
	} else if alEq(fam, alSym("u8vec")) {
		if (!alTruthy(xanT21cIntKP(xk))) {
			return alCons(nil, alCat("vec-push u8-vec element must be int, got ", alStr(xk)))
		} else {
			return xanVcProveRange(st, xId, 0, 255, "vec-push u8-vec element u8")
		}
	} else if alEq(fam, alSym("f32vec")) {
		if (alEq(xk, alSym("float")) || alTruthy(xanT21cIntKP(xk))) {
			return alCons(true, st)
		} else {
			return alCons(nil, alCat("vec-push f32-vec element must be float or int, got ", alStr(xk)))
		}
	} else if (!(refK == nil)) {
		return xanT18ProveElemRef(refK, xId, xk, st, genv, "vec-push element")
	} else if (!(alTruthy(xanKindGuardCompatP(xk, ek, true)))) {
		return alCons(nil, alCat("vec-push element type mismatch: expected ", alStr(ek), ", got ", alStr(xk)))
	} else if (alTruthy(xanT21cIntKP(xk)) &&
		(alEq(ek, alSym("int")) || alTruthy(xanKindOptOrUnionHasIntP(ek)))) {
		return xanVcProveRange(st, xId, xanFxMin(), xanFxMax(), "vec-push i64 fix61")
	} else {
		return alCons(true, st)
	}
}

// Evaluate (vec-push v x) on one branch: prove len(v)+1 <= max-len and element range before len = len(v)+1.
// local
func xanT21cPushOne(vId any, xId any, vk any, xk any, st any, expK any, genv any) any {
	return xanLetOk(
		(fv(xanT21cVecFam(vId, vk, st, expK, alSym("vec-push"), true)))(),
		func() any {
			fam := alAt(fv, 0)
			cap_2 := alAt(fv, 1)
			rk := alAt(fv, 2)
			ek := alAt(fv, 3)
			refK := alAt(fv, 4)
			lv := xanT21cVlenOf(alAt(fv, 5), vId, vk)
			szLe := xanLinAdd(xanLinVar(alHead(lv)), xanLinConst((1 - cap_2)))
			return xanLetOk(
				(r1(xanVcProveLe(alTail(lv), szLe, alCat("vec-push result length <= max-len (", alStr(cap_2), ")"))))(r2(xanT21cPushElemVc(r1, fam, ek, refK, xId, xk, genv))),
				func() any {
					r2b := func() any { if alEq(fam, alSym("vec")) { return xanT18MarkUtdElem(r2, xId, xk) }; return r2 }()
					ar := xanStApp(r2b, alCat("vpush:", alStr(fam)), alCons(alSym("vpush"), fam), []any{vId, xId}, rk)
					nid := alHead(ar)
					nlr := xanStVlen(alTail(ar), nid)
					s3 := xanStAddEqInt(
						alTail(nlr),
						xanLinSub(xanLinVar(alHead(nlr)), xanLinAdd(xanLinVar(alHead(lv)), xanLinConst(1))),
					)
					return alCons(true, []any{nid, rk, s3})
				}(),
			)
		}(),
	)
}

// Evaluate (vec-sub v lo hi) on one branch: prove 0 <= lo <= hi <= len(v) before len = hi - lo.
// local
func xanT21cSubOne(vId any, loId any, hiId any, vk any, lok any, hik any, st any, expK any) any {
	return xanLetOk(
		(fv(xanT21cVecFam(vId, vk, st, expK, alSym("vec-sub"), nil)))(),
		func() any {
			if (!(alTruthy(xanT21cIntKP(lok)) && alTruthy(xanT21cIntKP(hik)))) {
				return alCons(nil, alCat("vec-sub requires int bounds, got ", alStr(lok), " and ", alStr(hik)))
			} else {
				fam := alAt(fv, 0)
				rk := alAt(fv, 2)
				lv := xanT21cVlenOf(alAt(fv, 5), vId, vk)
				lid := alHead(lv)
				resLen := xanLinDiff(hiId, loId)
				return xanLetOk(
					(r1(xanVcProveLe(alTail(lv), xanLinVarC(loId, -1), "vec-sub lo >= 0")))(
						r2(xanVcProveLe(r1, xanLinDiff(loId, hiId), "vec-sub lo <= hi")),
						r3(xanVcProveLe(r2, xanLinDiff(hiId, lid), "vec-sub hi <= len")),
						r4(xanT21cCheckUnparamEmptyRes(alSym("vec-sub"), vk, expK, r3, resLen)),
					),
					func() any {
						ar := xanStApp(r4, alCat("vsub:", alStr(fam)), alCons(alSym("vsub"), fam), []any{vId, loId, hiId}, rk)
						nid := alHead(ar)
						nlr := xanStVlen(alTail(ar), nid)
						s4 := xanStAddEqInt(alTail(nlr), xanLinSub(xanLinVar(alHead(nlr)), resLen))
						return alCons(true, []any{nid, rk, s4})
					}(),
				)
			}
		}(),
	)
}

// Evaluate (vec-take v k) or (vec-drop v k) on one branch: prove 0 <= k <= len(v) before length law.
// local
func xanT21cTakedropOne(op any, vId any, kId any, vk any, kk any, st any, expK any) any {
	return xanLetOk(
		(fv(xanT21cVecFam(vId, vk, st, expK, op, nil)))(),
		func() any {
			if (!alTruthy(xanT21cIntKP(kk))) {
				return alCons(nil, alCat(alStr(op), " requires int count, got ", alStr(kk)))
			} else {
				fam := alAt(fv, 0)
				rk := alAt(fv, 2)
				lv := xanT21cVlenOf(alAt(fv, 5), vId, vk)
				lid := alHead(lv)
				lenRhs := func() any { if alEq(op, alSym("vec-take")) { return xanLinVar(kId) }; return xanLinDiff(lid, kId) }()
				return xanLetOk(
					(r1(xanVcProveLe(alTail(lv), xanLinVarC(kId, -1), alCat(alStr(op), " k >= 0"))))(
						r2(xanVcProveLe(r1, xanLinDiff(kId, lid), alCat(alStr(op), " k <= len"))),
						r3(xanT21cCheckUnparamEmptyRes(op, vk, expK, r2, lenRhs)),
					),
					func() any {
						ar := xanStApp(r3, alCat(alStr(op), ":", alStr(fam)), alCons(op, fam), []any{vId, kId}, rk)
						nid := alHead(ar)
						nlr := xanStVlen(alTail(ar), nid)
						s3 := xanStAddEqInt(alTail(nlr), xanLinSub(xanLinVar(alHead(nlr)), lenRhs))
						return alCons(true, []any{nid, rk, s3})
					}(),
				)
			}
		}(),
	)
}

// Evaluate (vec-tail v) on one branch: prove 1 <= len(v) before len = len(v) - 1.
// local
func xanT21cTailOne(vId any, vk any, st any, expK any) any {
	return xanLetOk(
		(fv(xanT21cVecFam(vId, vk, st, expK, alSym("vec-tail"), nil)))(),
		func() any {
			fam := alAt(fv, 0)
			rk := alAt(fv, 2)
			lv := xanT21cVlenOf(alAt(fv, 5), vId, vk)
			lid := alHead(lv)
			resLen := xanLinAdd(xanLinVar(lid), xanLinConst(-1))
			return xanLetOk(
				(r1(xanVcProveLe(alTail(lv), xanLinAdd(xanLinVarC(lid, -1), xanLinConst(1)), "vec-tail len >= 1")))(r2(xanT21cCheckUnparamEmptyRes(alSym("vec-tail"), vk, expK, r1, resLen))),
				func() any {
					ar := xanStApp(r2, alCat("vtail:", alStr(fam)), alCons(alSym("vtail"), fam), []any{vId}, rk)
					nid := alHead(ar)
					nlr := xanStVlen(alTail(ar), nid)
					s2 := xanStAddEqInt(alTail(nlr), xanLinSub(xanLinVar(alHead(nlr)), resLen))
					return alCons(true, []any{nid, rk, s2})
				}(),
			)
		}(),
	)
}

// Evaluate one Pillar C vector builtin across all argument branches.
// local
func xanT21cEvalBrs(op any, brs any, expK any, genv any, acc any) any {
	if (brs == nil) {
		return alCons(true, reverse(acc))
	} else {
		b := alHead(brs)
		ids := alAt(b, 0)
		ks := alAt(b, 1)
		st := alAt(b, 2)
		res := func() any {
			if alEq(op, alSym("vec-append")) {
				return xanT21cAppendOne(nth(0, ids), nth(1, ids), nth(0, ks), nth(1, ks), st, expK)
			} else if alEq(op, alSym("vec-push")) {
				return xanT21cPushOne(nth(0, ids), nth(1, ids), nth(0, ks), nth(1, ks), st, expK, genv)
			} else if alEq(op, alSym("vec-sub")) {
				return xanT21cSubOne(
					nth(0, ids),
					nth(1, ids),
					nth(2, ids),
					nth(0, ks),
					nth(1, ks),
					nth(2, ks),
					st,
					expK,
				)
			} else if (alEq(op, alSym("vec-take")) || alEq(op, alSym("vec-drop"))) {
				return xanT21cTakedropOne(op, nth(0, ids), nth(1, ids), nth(0, ks), nth(1, ks), st, expK)
			} else {
				return xanT21cTailOne(nth(0, ids), nth(0, ks), st, expK)
			}
		}()
		if (alHead(res) == nil) {
			return res
		} else {
			return xanT21cEvalBrs(op, alTail(brs), expK, genv, alCons(alTail(res), acc))
		}
	}
}

// Entry point invoked from xan-vc-eval-app-b for vec-append, vec-push, vec-sub, vec-take, vec-drop, vec-tail.
func xanT21cEvalVecx(hd any, args any, alen any, env any, st any, genv any, expK any) any {
	vecExp := func() any { if (pairp(expK) && alEq(alHead(expK), alSym("vec"))) { return expK }; return nil }()
	if alEq(hd, alSym("vec-append")) {
		if (!(alen == 2)) {
			return alCons(nil, "vec-append requires 2 args")
		} else {
			return xanLetOk(
				(ar(xanVcEvalArgsTyped(args, []any{vecExp, vecExp}, env, st, genv)))(),
				xanT21cEvalBrs(hd, ar, expK, genv, nil),
			)
		}
	} else if alEq(hd, alSym("vec-push")) {
		if (!(alen == 2)) {
			return alCons(nil, "vec-push requires 2 args")
		} else {
			refK := func() any { if (vecExp == nil) { return nil }; return xanT18RefContainerElemRef(vecExp) }()
			elemExp := func() any {
				if (!(refK == nil)) {
					return xanT12RefKBase(refK)
				} else if (!(vecExp == nil)) {
					return alTail(vecExp)
				} else {
					return nil
				}
			}()
			return xanLetOk(
				(ar(xanVcEvalArgsTyped(args, []any{vecExp, elemExp}, env, st, genv)))(),
				xanT21cEvalBrs(hd, ar, expK, genv, nil),
			)
		}
	} else if alEq(hd, alSym("vec-sub")) {
		if (!(alen == 3)) {
			return alCons(nil, "vec-sub requires 3 args")
		} else {
			return xanLetOk(
				(ar(xanVcEvalArgsTyped(args, []any{vecExp, alSym("int"), alSym("int")}, env, st, genv)))(),
				xanT21cEvalBrs(hd, ar, expK, genv, nil),
			)
		}
	} else if (alEq(hd, alSym("vec-take")) || alEq(hd, alSym("vec-drop"))) {
		if (!(alen == 2)) {
			return alCons(nil, alCat(alStr(hd), " requires 2 args"))
		} else {
			return xanLetOk(
				(ar(xanVcEvalArgsTyped(args, []any{vecExp, alSym("int")}, env, st, genv)))(),
				xanT21cEvalBrs(hd, ar, expK, genv, nil),
			)
		}
	} else if alEq(hd, alSym("vec-tail")) {
		if (!(alen == 1)) {
			return alCons(nil, "vec-tail requires 1 arg")
		} else {
			return xanLetOk(
				(ar(xanVcEvalArgsTyped(args, []any{vecExp}, env, st, genv)))(),
				xanT21cEvalBrs(hd, ar, expK, genv, nil),
			)
		}
	} else {
		return alCons(nil, alCat("Unsupported vector op: ", alStr(hd)))
	}
}

