// [Alien pure view (go) | 12 fns, 0 structs | 0 effectful]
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
func alCat(parts ...any) string { out := ""; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }

// True when `t0` claims in the NEGATIVE reading: its holder must SUPPLY a value carrying a definite effect contract, so letting it flow into `any` or a bare `fn` hands that obligation to code nothing checks.
func xaGtypEffClaimNegP(t0 any, subst any) any {
	return alAnd(pairp(t0), func() any { return xaGtypEffClaimPolP([]any{alCons(t0, nil)}, subst, 0) })
}

// Worklist step of `xa-gtyp-any-claim-pair-bad-p`: pushes the paired children of two same-shaped terms.
func xaGtypAnyClaimPush(a any, b any, rem any) any {
	if ((pairp(a) == nil) || (pairp(b) == nil)) {
		return rem
	} else if (alEqual(alHead(a), "fn") &&
		alEqual(alHead(b), "fn") &&
		alEqual(xaListLen(nth(1, a)), xaListLen(nth(1, b)))) {
		return alCons(alCons(nth(2, a), nth(2, b)), xaGtypPushPairs(nth(1, a), nth(1, b), rem))
	} else if ((alEqual(alHead(a), "g") || alEqual(alHead(a), "m")) &&
		(alEqual(alHead(b), "g") || alEqual(alHead(b), "m")) &&
		alEqual(nth(1, a), nth(1, b)) &&
		alEqual(xaListLen(nth(2, a)), xaListLen(nth(2, b)))) {
		return xaGtypPushPairs(nth(2, a), nth(2, b), rem)
	} else if (alEqual(alHead(a), "?") && alEqual(alHead(b), "?")) {
		return alCons(alCons(nth(1, a), nth(1, b)), rem)
	} else if (alEqual(alHead(a), "vn") && alEqual(alHead(b), "vn")) {
		return alCons(alCons(nth(2, a), nth(2, b)), rem)
	} else if (alEqual(alHead(a), "u") && alEqual(alHead(b), "u")) {
		return alCons(alCons(nth(1, a), nth(1, b)), alCons(alCons(nth(2, a), nth(2, b)), rem))
	} else {
		return rem
	}
}

// True when some `(actual . expected)` pair in `stk` puts a gradual `any` against a claiming type ANYWHERE inside the two terms: `(Sink !e (list any))` versus `(Sink !e (list HO))` hides it one level below the top.
func xaGtypAnyClaimPairBadP(stk any, subst any, n any) any {
	if (stk == nil) {
		return nil
	} else {
		pr := alHead(stk)
		a := xaGtypDeref(alHead(pr), subst)
		b := xaGtypDeref(alTail(pr), subst)
		rem := alTail(stk)
		effp := ((pairp(a) && alEqual(alHead(a), "eff")) || (pairp(b) && alEqual(alHead(b), "eff")))
		if (n > (4 * xaGtypSizeLim())) {
			return true
		} else if alTruthy(effp) {
			return xaGtypAnyClaimPairBadP(rem, subst, (n + 1))
		} else if ((a == nil) && alTruthy(xaGtypEffCastBadAtP(alSym("strict"), b, subst))) {
			return true
		} else if ((b == nil) && alTruthy(xaGtypEffCastBadAtP(alSym("strict"), a, subst))) {
			return true
		} else if ((a == nil) || (b == nil)) {
			return xaGtypAnyClaimPairBadP(rem, subst, (n + 1))
		} else {
			return xaGtypAnyClaimPairBadP(xaGtypAnyClaimPush(a, b, rem), subst, (n + 1))
		}
	}
}

// `xa-gtyp-eff-cast-bad-p` for a type-argument position of variance `m`: an invariant or contravariant position reads both polarities, every other keeps the positive one; the bottom-slot half is unchanged.
func xaGtypEffCastBadAtP(m any, t2 any, subst any) any {
	return alAnd(
		(!(t2 == nil)),
		func() any {
			return alAnd(
				(!(alEqual(t2, "__err__"))),
				func() any {
					return alOr(
						xaGtypEffClaimP([]any{t2}, subst, 0),
						func() any {
							return alOr(
								alAnd(
									(alEq(m, alSym("strict")) || alEq(m, alSym("contra"))),
									func() any {
										return xaGtypEffClaimNegP(t2, subst)
									},
								),
								func() any {
									return xaGtypBotPosLoop(xaGtypClaimPushPol([]any{t2}, true, nil), subst, 0, nil)
								},
							)
						},
					)
				},
			)
		},
	)
}

// True when an invariant or contravariant argument position of two same-head generic applications pairs a gradual `any` with a claiming type, which let `(Sink !e any)` forge a `(Sink !e HO)`; a nominal `("eff" ...)` argument is exempt, as in `xa-gtyp-push-g-args`.
func xaGtypClaimAnyArgsBadP(name any, mode any, as any, bs any, subst any, idx any) any {
	if ((as == nil) || (bs == nil)) {
		return nil
	} else {
		m := xaGtypInvModeAt(name, mode, idx, subst)
		a := xaGtypDeref(alHead(as), subst)
		b := xaGtypDeref(alHead(bs), subst)
		effp := ((pairp(a) && alEqual(alHead(a), "eff")) || (pairp(b) && alEqual(alHead(b), "eff")))
		if ((alEq(m, alSym("strict")) || alEq(m, alSym("contra")) || alEq(m, alSym("inv"))) &&
			(effp == nil) &&
			alTruthy(xaGtypAnyClaimPairBadP([]any{alCons(a, b)}, subst, 0))) {
			return true
		} else {
			return xaGtypClaimAnyArgsBadP(name, mode, alTail(as), alTail(bs), subst, (idx + 1))
		}
	}
}

// Per-position variance check of two same-head generic applications plus the guard above (the direct unification and its deferred re-check both apply them).
func xaGtypInvArgsClaimOkP(name any, mode any, as any, bs any, subst any) any {
	return alAnd(
		xaGtypInvArgsOkP(name, mode, as, bs, subst, 0),
		func() any {
			return (xaGtypClaimAnyArgsBadP(name, mode, as, bs, subst, 0) == nil)
		},
	)
}

// Pushes a `map` field's type arguments onto the variance worklist: the key is invariant for type parameters (`'invt` keeps a nested effect parameter covariant, Wave-T11 Feature 2), the value keeps the enclosing polarity.
func xaGtypTvarPushMap(args any, pol any, rem any) any {
	r1 := func() any { if pairp(args) { return alCons(alCons(alHead(args), alSym("invt")), rem) }; return rem }()
	if (pairp(args) && pairp(alTail(args))) {
		return alCons(alCons(alHead(alTail(args)), pol), r1)
	} else {
		return r1
	}
}

// True when `a` makes a definite effect claim in either polarity.
func xaGtypEffClaimEitherP(a any, subst any) any {
	return alOr(xaGtypEffClaimP([]any{a}, subst, 0), func() any { return xaGtypEffClaimNegP(a, subst) })
}

// True when one call argument needs no unification: an expected `any` takes any actual that owes no effect obligation, and an unknown actual meets any expected type that claims nothing.
func xaGtypArgSkipP(ta any, tk any, dyn any) any {
	return (((tk == nil) && (xaGtypEffClaimNegP(ta, alHead(dyn)) == nil)) ||
		((ta == nil) && (xaGtypEffCastBadP(tk, xaGtypAbsorbUnkDeep(tk, alHead(dyn))) == nil)))
}

// Join of a gradual `any` with the other branch's type: the claiming side when that side owes an effect obligation (widening it away would drop it), else `any` as before.
func xaGtypJoinAnyClaim(d1 any, d2 any, subst any) any {
	if ((d1 == nil) && alTruthy(xaGtypEffClaimNegP(d2, subst))) {
		return d2
	} else if ((d2 == nil) && alTruthy(xaGtypEffClaimNegP(d1, subst))) {
		return d1
	} else {
		return nil
	}
}

// Refines a surviving closed-union member under a numeric predicate outcome, matching scalar narrowing: a held
// `fixnump` makes an `int` or `num` member `i64`, a held `integerp` / `numberp` makes a `num` member `int` and a held
// `f64p` makes it `f64`, while a failed `f64p` leaves a `num` member `int` and a failed `integerp` / `numberp` `f64`.
func xaGtypOrRefineMem(bn any, m any, truth any) any {
	if (alTruthy(truth) && alEqual(bn, "fixnump") && (alEqual(m, "int") || alEqual(m, "num"))) {
		return "i64"
	} else if (!(alEqual(m, "num"))) {
		return m
	} else if alEqual(bn, "f64p") {
		if alTruthy(truth) {
			return "f64"
		} else {
			return "int"
		}
	} else if (alEqual(bn, "integerp") || alEqual(bn, "numberp")) {
		if alTruthy(truth) {
			return "int"
		} else {
			return "f64"
		}
	} else {
		return m
	}
}

// Checks call arguments passed to an all-`any` signature: every actual must owe no negative effect obligation (`xa-gtyp-eff-claim-neg-p`), matching `xa-gtyp-chk-arg-pairs` on expected `nil` slots.
func xaGtypChkAnyArgs(hn any, args any, state any, dyn any) any {
	if (args == nil) {
		return dyn
	} else {
		ta := alHead(args)
		if (pairp(ta) && alTruthy(xaGtypEffClaimNegP(ta, alHead(dyn)))) {
			panic(alCat("Type error in ", alCat(alVecRef(state, 0), alCat(": argument to ", alCat(hn, alCat(" expected any, got ", xaGtypFmtEval(ta, alHead(dyn), nil)))))))
		} else {
			return xaGtypChkAnyArgs(hn, alTail(args), state, dyn)
		}
	}
}

