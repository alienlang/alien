// [Alien pure view (go) | 104 fns, 0 structs | 0 effectful]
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

// Lowercased print name of a symbol, the spelling every declaration table in the compiler is keyed by.
func xaRefLow(x any) any {
	return stringDowncase(alStr(x))
}

// `xa-ref-low` for a candidate binder of any shape: a non-symbol can never match a declaration name.
func xaRefLow2(x any) any {
	if symbolp(x) {
		return xaRefLow(x)
	} else {
		return ""
	}
}

// True when `s` starts with `pfx`, used for the generated `<struct>-with-<field>` updater exemption.
func xaRefPrefixP(s any, pfx any) any {
	return alAnd((alLen(s) >= alLen(pfx)), func() any { return stringEqAt(s, 0, pfx) })
}

// True when `x` can bind a refinement predicate: a plain non-reserved symbol, never a keyword, number,
// effect token, qualified name or list.
func xaRefBinderSymP(x any) any {
	return alAnd(
		symbolp(x),
		func() any {
			return alAnd(
				(!(x == nil)),
				func() any {
					return alAnd(
						(!(alEq(x, true))),
						func() any {
							return func() any {
								s := xaRefLow(x)
								return ((alLen(s) > 0) &&
									(!(alEqual(alAt(s, 0), 33))) &&
									(!(alEqual(s, "_"))) &&
									(!(alEqual(s, "nil"))) &&
									(stringFind(s, "/", 0) < 0))
							}()
						},
					)
				},
			)
		},
	)
}

// Binds a refinement predicate's binder to the value it constrains with a `let` instead of renaming the binder
// inside the predicate. That is capture-avoiding in both directions: a binding inside the predicate that
// shadows the binder keeps its own meaning, and a predicate that mentions the target name reads the target it
// always meant, so no rename can turn a predicate into a tautology.
func xaRefBindPred(pred any, bsym any, to any) any {
	if (pred == nil) {
		return nil
	} else {
		return []any{alSym("let"), []any{[]any{bsym, to}}, pred}
	}
}

// Folds a predicate list into one expression: `nil` for none, the predicate itself for one, an `and` chain
// otherwise, so a single-predicate alias keeps the exact shape the user wrote.
func xaRefConjList(ps any) any {
	if (ps == nil) {
		return nil
	} else if (alTail(ps) == nil) {
		return alHead(ps)
	} else {
		return alCons(alSym("and"), ps)
	}
}

// Conjoins an alias predicate with an inline one, dropping either side when it is absent.
func xaRefConj(a any, b any) any {
	if (a == nil) {
		return b
	} else if (b == nil) {
		return a
	} else {
		return []any{alSym("and"), a, b}
	}
}

// True when `hd` heads a type expression rather than a predicate call, so `(map k (vec k))` is never read as a
// refinement of `map` and `(> p 0)` always is.
func xaRefTypeHeadP(hd any, tnames any) any {
	return alAnd(
		symbolp(hd),
		func() any {
			return func() any {
				s := xaRefLow(hd)
				return alOr(
					xaBuiltinTypeNameP(s),
					func() any {
						return alOr(xaNumericTypeNameP(s), func() any { return (!(xaSbHasP(s, tnames) == nil)) })
					},
				)
			}()
		},
	)
}

// True when every element of `ps` is a call-shaped predicate form, the locked refinement grammar for the
// predicates of a refinement spec (several predicates mean their conjunction).
func xaRefPredsShapeP(ps any) any {
	if (ps == nil) {
		return true
	} else if (pairp(ps) == nil) {
		return nil
	} else if (pairp(alHead(ps)) && alTruthy(xaProperListP(alHead(ps))) && symbolp(alHead(alHead(ps)))) {
		return xaRefPredsShapeP(alTail(ps))
	} else {
		return nil
	}
}

// Names a type head that takes type arguments or structure, so it can never be the base of a refinement spec;
// `(map k (vec k))` and `(fn (a) bool)` stay type applications.
func xaRefParamHeadP(s any) any {
	return xaStrIn(
		s,
		"fn",
		"function",
		"values",
		"struct",
		"data",
		"type",
		"module",
		"import",
		"?",
		"tuple",
		"or",
		"opt",
		"map",
		"vec",
		"vector",
		"pvec",
		"list",
		"pair",
		"future",
		"pid",
		"t",
		"nil",
		"_",
		"any",
		"record",
		"!record",
	)
}

// True when `hd` can be the base of a refinement spec: a symbol naming an atomic type, a 0-arity declared type
// or another refinement alias, per the locked Wave-T12 refinement grammar (never a compound type expression).
func xaRefBaseOkP(hd any, tnames any) any {
	return alAnd(
		symbolp(hd),
		func() any {
			return alAnd(
				(!(hd == nil)),
				func() any {
					return func() any {
						s := xaRefLow(hd)
						return alAnd(
							(alLen(s) > 0),
							func() any {
								return alAnd(
									(!(alEqual(alAt(s, 0), 33))),
									func() any {
										return alAnd(
											(xaRefParamHeadP(s) == nil),
											func() any {
												return func() any {
													ar := xaSbGetVal(s, tnames)
													return ((ar == nil) || alEqual(ar, 0))
												}()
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

// True when the base of a refinement spec provably takes no type arguments: an atomic builtin or numeric
// type, or a type this unit declares with arity 0. Such a base can never head a type application, so a
// binder that merely shares a declared type's name (`(type Port (i64 p ...))`, whose own folded name is the
// binder, or a binder named after a sibling struct) is still a binder, not a type argument.
func xaRefBaseAtomicP(hd any, tnames any) any {
	return alAnd(
		symbolp(hd),
		func() any {
			return func() any {
				s := xaRefLow(hd)
				return alOr(
					xaBuiltinTypeNameP(s),
					func() any {
						return alOr(xaNumericTypeNameP(s), func() any { return alEqual(xaSbGetVal(s, tnames), 0) })
					},
				)
			}()
		},
	)
}

// Classifies a type expression: 2 for a well-formed refinement spec `(Base binder pred ...)`, 1 for an attempt
// whose binder is unusable (rejected by the caller), 0 for a plain or parameterized type.
func xaRefSpecKind(texpr any, tnames any, tpset any) any {
	if ((pairp(texpr) == nil) || (xaProperListP(texpr) == nil) || (xaListLen(texpr) < 3)) {
		return 0
	} else {
		b := nth(1, texpr)
		ps := alTail(alTail(texpr))
		atomic := xaRefBaseAtomicP(alHead(texpr), tnames)
		if (xaRefBaseOkP(alHead(texpr), tnames) == nil) {
			return 0
		} else if (xaRefPredsShapeP(ps) == nil) {
			return 0
		} else if (!(xaSbHasP(xaRefLow2(b), tpset) == nil)) {
			return 0
		} else if ((atomic == nil) && (!(xaSbHasP(xaRefLow2(b), tnames) == nil))) {
			return 0
		} else if ((atomic == nil) && symbolp(b) && alTruthy(xaRefTypeHeadP(b, tnames))) {
			return 0
		} else if (xaRefBinderSymP(b) == nil) {
			return 1
		} else {
			return 2
		}
	}
}

// Rejects a refinement spec whose binder is not a plain variable symbol, keeping a malformed alias or field
// from silently compiling as an unconstrained type.
func xaRefChkSpec(kind any, texpr any, ctx any) any {
	if alEqual(kind, 1) {
		panic(alCat("Type error: refinement binder must be a variable symbol in ", alCat(ctx, alCat(": ", formatSexp(texpr)))))
	} else {
		return true
	}
}

// Collects every declared struct, ADT and type-alias name of the unit with its arity, the vocabulary that keeps
// a refinement spec apart from a parameterized type application.
func xaRefCollectTnames(forms any, acc any) any {
	if (forms == nil) {
		return acc
	} else {
		f := alHead(forms)
		if (pairp(f) &&
			symbolp(alHead(f)) &&
			pairp(alTail(f)) &&
			alTruthy(xaStrIn(xaRefLow(alHead(f)), "type", "struct", "defstruct", "data"))) {
			h := xaParseTypeHdr(nth(1, f), "Type error")
			return xaRefCollectTnames(alTail(forms), xaAvlPut(nth(0, h), nth(1, h), acc))
		} else {
			return xaRefCollectTnames(alTail(forms), acc)
		}
	}
}

// Type parameters of a `(type (Name a) ...)` header as a lookup set, so a generic alias body never reads its own
// parameter as a refinement binder.
func xaRefHdrTpset(hdr any) any {
	return xaStrListToAvl(nth(2, xaParseTypeHdr(hdr, "Type error")), nil)
}

// Node budget of the free-variable scan of an alias predicate; a predicate past the budget is accepted, so
// the check never turns a pathological but legal predicate into a compile error.
func xaRefFvLim() any {
	return 2048
}

// Binding special forms the free-variable scan models exactly.
func xaRefFvBinderHeadP(s any) any {
	return xaStrIn(s, "let", "let*", "lambda")
}

// Heads the free-variable scan does not model: binding forms whose binders it cannot read, and `quote`,
// whose datum is not an expression at all. Only that sub-expression is skipped. Every sibling expression
// still has to pass, so meeting one of these can no longer wave a free variable through the rest of the
// predicate.
func xaRefFvOpaqueHeadP(s any) any {
	return xaStrIn(
		s,
		"bind",
		"mv-let",
		"match",
		"recv-match",
		"par-let",
		"with-arena",
		"case",
		"quote",
		"for",
	)
}

// Names that are values in their own right rather than references: `t`, `nil`, a keyword, an effect token.
func xaRefFvLiteralSymP(x any) any {
	return alOr(
		(x == nil),
		func() any {
			return alOr(
				alEq(x, true),
				func() any {
					return func() any {
						s := xaRefLow(x)
						return (alEqual(s, "t") ||
							alEqual(s, "nil") ||
							alEqual(s, "_") ||
							((alLen(s) > 0) && (alEqual(alAt(s, 0), 58) || alEqual(alAt(s, 0), 33))))
					}()
				},
			)
		},
	)
}

// Name bound by one `let` binding or `lambda` parameter entry (`x`, `(x e)`, `((x T) e)`, `(x T pred)`).
func xaRefFvBndName(b any) any {
	if symbolp(b) {
		return b
	} else if (pairp(b) == nil) {
		return nil
	} else if symbolp(alHead(b)) {
		return alHead(b)
	} else if (pairp(alHead(b)) && symbolp(alHead(alHead(b)))) {
		return alHead(alHead(b))
	} else {
		return nil
	}
}

// Adds every name a binding or parameter list introduces to the scope set.
func xaRefFvAddNames(bs any, sc any) any {
	if (pairp(bs) == nil) {
		return sc
	} else {
		nm := xaRefFvBndName(alHead(bs))
		return xaRefFvAddNames(
			alTail(bs),
			func() any { if symbolp(nm) { return xaAvlPut(xaRefLow(nm), true, sc) }; return sc }(),
		)
	}
}

// Pushes every initializer expression of a `let` binding list onto the scan worklist under scope `sc`.
func xaRefFvPushInits(bs any, sc any, stk any) any {
	if (pairp(bs) == nil) {
		return stk
	} else {
		b := alHead(bs)
		return xaRefFvPushInits(
			alTail(bs),
			sc,
			func() any { if (pairp(b) && pairp(alTail(b))) { return alCons(alCons(nth(1, b), sc), stk) }; return stk }(),
		)
	}
}

// Pushes every initializer of a `let*` binding list under the scope in effect AT that binding: the names
// earlier bindings introduce and no later one. Extending the scope with all of them upfront would let a
// later binding back-shadow a free name in an earlier initializer, so `(let* ((a y) (y 1)) (= p a))` read
// the use site's `y` while the scan called it bound.
func xaRefFvPushInitsSeq(bs any, sc any, stk any) any {
	if (pairp(bs) == nil) {
		return stk
	} else {
		b := alHead(bs)
		nm := xaRefFvBndName(b)
		nstk := func() any { if (pairp(b) && pairp(alTail(b))) { return alCons(alCons(nth(1, b), sc), stk) }; return stk }()
		return xaRefFvPushInitsSeq(
			alTail(bs),
			func() any { if symbolp(nm) { return xaAvlPut(xaRefLow(nm), true, sc) }; return sc }(),
			nstk,
		)
	}
}

// Pushes every form of a body list onto the scan worklist under scope `sc`.
func xaRefFvPushBody(es any, sc any, stk any) any {
	if (pairp(es) == nil) {
		return stk
	} else {
		return xaRefFvPushBody(alTail(es), sc, alCons(alCons(alHead(es), sc), stk))
	}
}

// Body forms of a `lambda`, skipping the parameter list and an optional `-> RetType` annotation, whose two
// tokens are types rather than expressions.
func xaRefFvLamBody(e any) any {
	rest := alTail(alTail(e))
	if (pairp(rest) && symbolp(alHead(rest)) && alEqual(xaRefLow(alHead(rest)), "->")) {
		return alTail(alTail(rest))
	} else {
		return rest
	}
}

// Worklist scan of an alias predicate rejecting any free value name: only the alias binder, a name bound
// inside the predicate and a call head (a function name) may appear. A refined alias is expanded at every
// use site, so a free name would silently capture whatever the use site happens to bind under that name
// (`(type EqY (i64 p (= p y)))` used on `(def f ((x EqY) (y i64)) ...)` would read the caller's `y`).
func xaRefFvScan(stk any, bsym any, ctx any, n any) any {
	if (stk == nil) {
		return true
	} else if (n > xaRefFvLim()) {
		return true
	} else {
		it := alHead(stk)
		e := alHead(it)
		sc := alTail(it)
		rem := alTail(stk)
		if alTruthy(xaRefFvLiteralSymP(e)) {
			return xaRefFvScan(rem, bsym, ctx, (n + 1))
		} else if symbolp(e) {
			if (alEqual(xaRefLow(e), xaRefLow(bsym)) || (!(xaSbHasP(xaRefLow(e), sc) == nil))) {
				return xaRefFvScan(rem, bsym, ctx, (n + 1))
			} else {
				panic(alCat("Type error: refinement predicate in ", alCat(ctx, alCat(" references free variable ", alCat(alStr(e), alCat("; only the binder ", alCat(alStr(bsym), " and function names may appear")))))))
			}
		} else if (pairp(e) == nil) {
			return xaRefFvScan(rem, bsym, ctx, (n + 1))
		} else if (xaProperListP(e) == nil) {
			return xaRefFvScan(rem, bsym, ctx, (n + 1))
		} else if (symbolp(alHead(e)) == nil) {
			return xaRefFvScan(xaRefFvPushBody(e, sc, rem), bsym, ctx, (n + 1))
		} else if alTruthy(xaRefFvOpaqueHeadP(xaRefLow(alHead(e)))) {
			return xaRefFvScan(rem, bsym, ctx, (n + 1))
		} else if alTruthy(xaRefFvBinderHeadP(xaRefLow(alHead(e)))) {
			hs := xaRefLow(alHead(e))
			bs := nth(1, e)
			nsc := xaRefFvAddNames(bs, sc)
			if alEqual(hs, "lambda") {
				return xaRefFvScan(xaRefFvPushBody(xaRefFvLamBody(e), nsc, rem), bsym, ctx, (n + 1))
			} else if alEqual(hs, "let") {
				return xaRefFvScan(
					xaRefFvPushInits(bs, sc, xaRefFvPushBody(alTail(alTail(e)), nsc, rem)),
					bsym,
					ctx,
					(n + 1),
				)
			} else {
				return xaRefFvScan(
					xaRefFvPushInitsSeq(bs, sc, xaRefFvPushBody(alTail(alTail(e)), nsc, rem)),
					bsym,
					ctx,
					(n + 1),
				)
			}
		} else {
			return xaRefFvScan(xaRefFvPushBody(alTail(e), sc, rem), bsym, ctx, (n + 1))
		}
	}
}

// Runs the free-variable check over every predicate of one refined alias.
func xaRefFvChkPreds(ps any, bsym any, ctx any) any {
	if (pairp(ps) == nil) {
		return true
	} else {
		_r := xaRefFvScan([]any{alCons(alHead(ps), nil)}, bsym, ctx, 0)
		return xaRefFvChkPreds(alTail(ps), bsym, ctx)
	}
}

// Collects the unit's refined `(type Name (Base b pred ...))` aliases into `(table plain-table order)`:
// each refined alias records `(binder preds base)` and each plain `(type A B)` records its target, so a plain
// alias of a refined one inherits the refinement.
func xaRefCollectRefs(forms any, tnames any, tab any, plains any, order any) any {
	if (forms == nil) {
		return []any{tab, plains, reverse(order)}
	} else {
		f := alHead(forms)
		if (pairp(f) &&
			symbolp(alHead(f)) &&
			alEqual(xaRefLow(alHead(f)), "type") &&
			alTruthy(xaProperListP(f)) &&
			alEqual(xaListLen(f), 3)) {
			hdr := nth(1, f)
			nm := nth(0, xaParseTypeHdr(hdr, "Type error"))
			tgt := nth(2, f)
			kind := xaRefSpecKind(tgt, tnames, xaRefHdrTpset(hdr))
			_chk := xaRefChkSpec(kind, tgt, alCat("type ", nm))
			if alEqual(kind, 2) {
				if (!(xaSbHasP(nm, tab) == nil)) {
					panic(alCat("Type error: duplicate type alias ", nm))
				} else {
					_fv := xaRefFvChkPreds(alTail(alTail(tgt)), nth(1, tgt), alCat("type ", nm))
					return xaRefCollectRefs(
						alTail(forms),
						tnames,
						xaAvlPut(nm, []any{nth(1, tgt), alTail(alTail(tgt)), alHead(tgt)}, tab),
						plains,
						alCons(nm, order),
					)
				}
			} else if (symbolp(tgt) && (!(tgt == nil))) {
				return xaRefCollectRefs(alTail(forms), tnames, tab, xaAvlPut(nm, tgt, plains), alCons(nm, order))
			} else {
				return xaRefCollectRefs(alTail(forms), tnames, tab, plains, order)
			}
		} else {
			return xaRefCollectRefs(alTail(forms), tnames, tab, plains, order)
		}
	}
}

// Walks an alias chain from `nm`, collecting each level as `(binder . predicates)` from the innermost base
// outward; a plain alias is followed through, and a repeated name is a cycle and fails closed.
func xaRefChainLoop(nm any, tab any, plains any, seen any, acc any) any {
	if (!(xaSbHasP(nm, seen) == nil)) {
		panic(alCat("Type error: cyclic refined type alias ", nm))
	} else {
		ent := xaSbGetVal(nm, tab)
		pl := xaSbGetVal(nm, plains)
		if (!(ent == nil)) {
			return xaRefChainLoop(
				xaRefLow(nth(2, ent)),
				tab,
				plains,
				xaAvlPut(nm, true, seen),
				alCons(alCons(nth(0, ent), nth(1, ent)), acc),
			)
		} else if (!(pl == nil)) {
			return xaRefChainLoop(xaRefLow(pl), tab, plains, xaAvlPut(nm, true, seen), acc)
		} else {
			return acc
		}
	}
}

// Resolves one alias to its base-first list of `(binder . predicates)` levels, so a chained alias such as
// `(type PrivPort (Port p (<= p 1023)))` carries `Port`'s range ahead of its own bound.
func xaRefResolveOne(nm any, tab any, plains any) any {
	return xaRefChainLoop(nm, tab, plains, nil, nil)
}

// Builds the resolved refinement table keyed by alias name; a plain alias of a refined one resolves to the
// same levels, so `(type MyPort Port)` keeps `Port`'s predicate.
func xaRefResolveAll(names any, tab any, plains any, acc any) any {
	if (names == nil) {
		return acc
	} else {
		return xaRefResolveAll(
			alTail(names),
			tab,
			plains,
			xaAvlPut(alHead(names), xaRefResolveOne(alHead(names), tab, plains), acc),
		)
	}
}

// Conjoins the predicates of one chain level under a `let` binding its own binder to `to`.
func xaRefLevelPred(lv any, to any) any {
	return xaRefBindPred(xaRefConjList(alTail(lv)), alHead(lv), to)
}

// Folds every chain level of a resolved alias into one predicate over `to`.
func xaRefLevelsPred(lvs any, to any, acc any) any {
	if (lvs == nil) {
		return acc
	} else {
		return xaRefLevelsPred(alTail(lvs), to, xaRefConj(acc, xaRefLevelPred(alHead(lvs), to)))
	}
}

// Predicate of refined alias `nm` over the value `to`, or nil when `nm` carries no refinement.
func xaRefAliasPred(nm any, to any, rtab any) any {
	lvs := xaSbGetVal(nm, rtab)
	if (lvs == nil) {
		return nil
	} else {
		return xaRefLevelsPred(lvs, to, nil)
	}
}

// Peels outer nullable `(? ...)` wrappers off `rawt`, returning `(inner . depth)` tail-recursively.
func xaRefUnwrapOpt(rawt any, depth any) any {
	if (pairp(rawt) &&
		alTruthy(xaProperListP(rawt)) &&
		alEqual(xaListLen(rawt), 2) &&
		symbolp(alHead(rawt)) &&
		alEqual(xaRefLow(alHead(rawt)), "?")) {
		return xaRefUnwrapOpt(nth(1, rawt), (depth + 1))
	} else {
		return alCons(rawt, depth)
	}
}

// Re-applies `depth` nullable `(? ...)` type wrappers around `base` tail-recursively.
func xaRefRewrapOpt(base any, depth any) any {
	if (depth <= 0) {
		return base
	} else {
		return xaRefRewrapOpt([]any{alSym("?"), base}, (depth - 1))
	}
}

// Splits a non-nullable type annotation into `(base-type . predicate-for-target)`, handling a refined alias
// name, an inline refinement spec, and an inline spec stacked on a refined alias; nil when unrefined.
func xaRefTypePredBase(rawt any, to any, rtab any, tnames any, tpset any, ctx any) any {
	if (!(xaRecRefineTarget(rawt, xaSbGetVal(" ?recalias", rtab)) == nil)) {
		return xaRecRefinePred(rawt, to, rtab, tnames, tpset, ctx, xaSbGetVal(" ?recalias", rtab))
	} else if (symbolp(rawt) && (!(rawt == nil))) {
		p := xaRefAliasPred(xaRefLow(rawt), to, rtab)
		if (p == nil) {
			return nil
		} else {
			return alCons(rawt, p)
		}
	} else {
		kind := xaRefSpecKind(rawt, tnames, tpset)
		_chk := xaRefChkSpec(kind, rawt, ctx)
		if (!(alEqual(kind, 2))) {
			return nil
		} else {
			base := alHead(rawt)
			inner := xaRefBindPred(xaRefConjList(alTail(alTail(rawt))), nth(1, rawt), to)
			outer := func() any { if symbolp(base) { return xaRefAliasPred(xaRefLow(base), to, rtab) }; return nil }()
			return alCons(base, xaRefConj(outer, inner))
		}
	}
}

// Splits a type annotation into `(base-type . predicate-for-target)`, including nullable `(? T)` wrappers
// whose predicate is guarded by `(if (null to) t <pred>)`; nil when unrefined.
func xaRefTypePred(rawt any, to any, rtab any, tnames any, tpset any, ctx any) any {
	uw := xaRefUnwrapOpt(rawt, 0)
	r := xaRefTypePredBase(alHead(uw), to, rtab, tnames, tpset, ctx)
	if (r == nil) {
		return nil
	} else if (alTail(uw) > 0) {
		return alCons(xaRefRewrapOpt(alHead(r), alTail(uw)), []any{alSym("if"), []any{alSym("null"), to}, true, alTail(r)})
	} else {
		return r
	}
}

// Rewrites one `(x T)` / `(x T pred)` binder spec so a refined type contributes its predicate to the inline
// refinement slot; every other shape is kept verbatim for the existing parameter validation.
func xaRefRwBinder(p any, rtab any, tnames any, tpset any, ctx any) any {
	if ((pairp(p) == nil) ||
		(xaProperListP(p) == nil) ||
		(symbolp(alHead(p)) == nil) ||
		(pairp(alTail(p)) == nil) ||
		(xaListLen(p) > 3)) {
		return p
	} else {
		nm := alHead(p)
		old := func() any { if pairp(alTail(alTail(p))) { return nth(2, p) }; return nil }()
		r := xaRefTypePred(nth(1, p), nm, rtab, tnames, tpset, ctx)
		if (r == nil) {
			return p
		} else {
			return []any{nm, alHead(r), xaRefConj(alTail(r), old)}
		}
	}
}

// Rewrites every parameter or field spec of a list, keeping an improper tail or `&rest` marker verbatim.
func xaRefRwBinders(ps any, rtab any, tnames any, tpset any, ctx any, acc any) any {
	if (ps == nil) {
		return reverse(acc)
	} else if (pairp(ps) == nil) {
		return xaRevPrepend(acc, ps)
	} else {
		return xaRefRwBinders(
			alTail(ps),
			rtab,
			tnames,
			tpset,
			ctx,
			alCons(xaRefRwBinder(alHead(ps), rtab, tnames, tpset, ctx), acc),
		)
	}
}

// Rewrites a `->` return annotation so a refined return type (including nullable `(? Port)`) becomes the
// `(T pred)` refinement the contract lowering already turns into an `ensures` over `result`.
func xaRefRwRet(rawret any, rtab any, tnames any, tpset any, ctx any) any {
	if (symbolp(rawret) && (!(rawret == nil))) {
		p := alOr(
			xaRefAliasPred(xaRefLow(rawret), alSym("result"), rtab),
			func() any {
				return alTail(xaRecRefinePred(
					rawret,
					alSym("result"),
					rtab,
					tnames,
					tpset,
					ctx,
					xaSbGetVal(" ?recalias", rtab),
				))
			},
		)
		if (p == nil) {
			return rawret
		} else {
			return []any{rawret, p}
		}
	} else if (pairp(rawret) && alTruthy(xaProperListP(rawret)) && alEqual(xaListLen(rawret), 2)) {
		r := xaRefTypePred(alHead(rawret), alSym("result"), rtab, tnames, tpset, ctx)
		if (r == nil) {
			return xaRefRwRetSpec(rawret, rtab, tnames, tpset, ctx)
		} else {
			return []any{alHead(r), xaRefConj(alTail(r), nth(1, rawret))}
		}
	} else {
		return xaRefRwRetSpec(rawret, rtab, tnames, tpset, ctx)
	}
}

// Return-position half of `xa-ref-type-pred`: rewrites an inline refinement spec in a `->` annotation.
func xaRefRwRetSpec(rawret any, rtab any, tnames any, tpset any, ctx any) any {
	r := xaRefTypePred(rawret, alSym("result"), rtab, tnames, tpset, ctx)
	if (r == nil) {
		return rawret
	} else {
		return []any{alHead(r), alTail(r)}
	}
}

// Rewrites each slot of a `-> (values T0 T1 ...)` return type into `(base-values . ensures-forms)`, binding
// slot `idx` to `result` / `__xa_cr<idx>` to match `xa-contract-result-names`.
func xaRefRwValuesSlots(slots any, idx any, rtab any, tnames any, tpset any, ctx any, bacc any, eacc any) any {
	if (pairp(slots) == nil) {
		return alCons(alCons(alSym("values"), reverse(bacc)), reverse(eacc))
	} else {
		rsym := func() any { if alEqual(idx, 0) { return alSym("result") }; return alSym(alCat("__xa_cr", alStr(idx))) }()
		r := xaRefTypePred(alHead(slots), rsym, rtab, tnames, tpset, ctx)
		if (r == nil) {
			return xaRefRwValuesSlots(
				alTail(slots),
				(idx + 1),
				rtab,
				tnames,
				tpset,
				ctx,
				alCons(alHead(slots), bacc),
				eacc,
			)
		} else {
			return xaRefRwValuesSlots(
				alTail(slots),
				(idx + 1),
				rtab,
				tnames,
				tpset,
				ctx,
				alCons(alHead(r), bacc),
				alCons([]any{alSym("ensures"), alTail(r)}, eacc),
			)
		}
	}
}

// True when `rawret` is a multi-value `(values T0 ...)` return annotation.
func xaRefValuesRetP(rawret any) any {
	return alAnd(
		pairp(rawret),
		func() any {
			return alAnd(
				xaProperListP(rawret),
				func() any {
					return ((xaListLen(rawret) >= 2) &&
						symbolp(alHead(rawret)) &&
						alEqual(xaRefLow(alHead(rawret)), "values"))
				},
			)
		},
	)
}

// Rewrites one `def` / `def-` / `defun` / `defun-local`: parameter refinements and the return refinement
// (including `(? Port)` and multi-value `(values Port ...)` slots), leaving capabilities and body intact.
func xaRefRwDef(f any, rtab any, tnames any) any {
	hdr := nth(1, f)
	tps := func() any { if pairp(hdr) { return nth(2, xaParseFnHdr(hdr, "Function error")) }; return nil }()
	tpset := xaStrListToAvl(tps, nil)
	ctx := alCat(xaRefLow(alHead(f)), alCat(" ", alStr(xaDefHdrName(hdr))))
	nps := xaRefRwBinders(nth(2, f), rtab, tnames, tpset, ctx, nil)
	sig := xaSplitDefunSig(alTail(alTail(alTail(f))))
	hasret := nth(0, sig)
	rawret := func() any { if alTruthy(hasret) { return nth(1, sig) }; return nil }()
	isvals := alAnd(hasret, func() any { return xaRefValuesRetP(rawret) })
	vr := func() any { if alTruthy(isvals) { return xaRefRwValuesSlots(alTail(rawret), 0, rtab, tnames, tpset, ctx, nil, nil) }; return nil }()
	nret := func() any {
		if alTruthy(isvals) {
			return alHead(vr)
		} else if alTruthy(hasret) {
			return xaRefRwRet(rawret, rtab, tnames, tpset, ctx)
		} else {
			return nil
		}
	}()
	body := func() any { if (alTruthy(isvals) && (!(alTail(vr) == nil))) { return xaAppendFast(alTail(vr), nth(4, sig)) }; return nth(4, sig) }()
	withcap := func() any { if alTruthy(nth(2, sig)) { return alCons(nth(3, sig), body) }; return body }()
	nrest := func() any { if alTruthy(hasret) { return alCons(alSym("->"), alCons(nret, withcap)) }; return withcap }()
	return alCons(alHead(f), alCons(hdr, alCons(nps, nrest)))
}

// Rewrites a `struct` / `defstruct` declaration's field specs, giving every refined field the third-element
// predicate the generated constructor, updater and accessor read.
func xaRefRwStruct(f any, rtab any, tnames any) any {
	hdr := nth(1, f)
	tpset := xaRefHdrTpset(hdr)
	ctx := alCat("struct ", nth(0, xaParseTypeHdr(hdr, "Struct error")))
	return alCons(alHead(f), alCons(hdr, xaRefRwBinders(alTail(alTail(f)), rtab, tnames, tpset, ctx, nil)))
}

// Rewrites one ADT variant's field specs; a bare variant symbol and an improper variant tail pass through.
func xaRefRwVariant(v any, rtab any, tnames any, tpset any, ctx any) any {
	if (pairp(v) == nil) {
		return v
	} else {
		return alCons(alHead(v), xaRefRwBinders(alTail(v), rtab, tnames, tpset, ctx, nil))
	}
}

// Rewrites every variant of a `data` declaration.
func xaRefRwVars(vs any, rtab any, tnames any, tpset any, ctx any, acc any) any {
	if (vs == nil) {
		return reverse(acc)
	} else if (pairp(vs) == nil) {
		return xaRevPrepend(acc, vs)
	} else {
		return xaRefRwVars(
			alTail(vs),
			rtab,
			tnames,
			tpset,
			ctx,
			alCons(xaRefRwVariant(alHead(vs), rtab, tnames, tpset, ctx), acc),
		)
	}
}

// Rewrites a `data` declaration's variant field specs so ADT constructors inherit their field invariants.
func xaRefRwData(f any, rtab any, tnames any) any {
	hdr := nth(1, f)
	tpset := xaRefHdrTpset(hdr)
	ctx := alCat("data ", nth(0, xaParseTypeHdr(hdr, "Data error")))
	return alCons(alHead(f), alCons(hdr, xaRefRwVars(alTail(alTail(f)), rtab, tnames, tpset, ctx, nil)))
}

// Replaces a refined `(type Name (Base b pred ...))` declaration with the plain `(type Name Base)` alias the
// existing expander validates and expands; the predicate lives on in the refinement table. A record-valued alias
// keeps its record with inline field refinements stripped (`xa-rec-strip-ref`); the record alias table holds them.
func xaRefRwTypeForm(f any, tnames any) any {
	if ((xaProperListP(f) == nil) || (!(alEqual(xaListLen(f), 3)))) {
		return f
	} else {
		hdr := nth(1, f)
		tgt := nth(2, f)
		tpset := xaRefHdrTpset(hdr)
		kind := xaRefSpecKind(tgt, tnames, tpset)
		if alEqual(kind, 2) {
			return []any{alHead(f), hdr, alHead(tgt)}
		} else if alTruthy(xaRecTypeP(tgt)) {
			return []any{alHead(f), hdr, xaRecStripRef(tgt, tnames, tpset)}
		} else {
			return f
		}
	}
}

// Builds the always-on parameter check a refined `lambda` binder lowers to. A lambda already validates its
// declared parameter types at run time, so its refinement is checked the same way rather than being skipped.
func xaRefLamGuard(nm any, pred any) any {
	return []any{
		alSym("if"),
		pred,
		nil,
		[]any{
			alSym("__xa_b_error"),
			alCat("Type error: lambda parameter ", alCat(alStr(nm), " failed refinement check")),
		},
	}
}

// Collects the guard statements of a refined lambda parameter list and the de-refined parameter list itself,
// returning `(params . guards)`.
func xaRefLamParams(ps any, rtab any, tnames any, pacc any, gacc any) any {
	if (ps == nil) {
		return alCons(reverse(pacc), reverse(gacc))
	} else if (pairp(ps) == nil) {
		return alCons(xaRevPrepend(pacc, ps), reverse(gacc))
	} else {
		p := alHead(ps)
		np := xaRefRwBinder(p, rtab, tnames, nil, "lambda")
		if ((pairp(np) == nil) || (pairp(alTail(np)) == nil) || (pairp(alTail(alTail(np))) == nil)) {
			return xaRefLamParams(alTail(ps), rtab, tnames, alCons(p, pacc), gacc)
		} else {
			return xaRefLamParams(
				alTail(ps),
				rtab,
				tnames,
				alCons([]any{alHead(np), nth(1, np)}, pacc),
				alCons(xaRefLamGuard(alHead(np), nth(2, np)), gacc),
			)
		}
	}
}

// True for a plausible `lambda` parameter list: every entry is a bare symbol or a `(name T [pred])` spec. It
// keeps a `case` clause keyed on the bare symbol `lambda` from being rewritten as a lambda form.
func xaRefLamPlistP(ps any) any {
	if (ps == nil) {
		return true
	} else if (pairp(ps) == nil) {
		return nil
	} else if (symbolp(alHead(ps)) && (!(alHead(ps) == nil))) {
		return xaRefLamPlistP(alTail(ps))
	} else if (pairp(alHead(ps)) &&
		alTruthy(xaProperListP(alHead(ps))) &&
		symbolp(alHead(alHead(ps))) &&
		(!(alHead(alHead(ps)) == nil)) &&
		pairp(alTail(alHead(ps))) &&
		(xaListLen(alHead(ps)) <= 3)) {
		return xaRefLamPlistP(alTail(ps))
	} else {
		return nil
	}
}

// True when `x` is a `lambda` form whose parameter list may carry a refined binder. A null parameter list
// counts: `(lambda () -> Port 0)` carries no refined binder but still declares a refined RETURN, and
// rejecting the form here left that return unenforced.
func xaRefLamFormP(x any) any {
	return alAnd(
		pairp(x),
		func() any {
			return alAnd(
				symbolp(alHead(x)),
				func() any {
					return alAnd(
						alEqual(xaRefLow(alHead(x)), "lambda"),
						func() any {
							return alAnd(
								pairp(alTail(x)),
								func() any {
									return alOr(
										(nth(1, x) == nil),
										func() any {
											return alAnd(pairp(nth(1, x)), func() any { return xaRefLamPlistP(nth(1, x)) })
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

// Wraps a refined `lambda` return in its always-on check, mirroring how a lambda already validates its
// declared return type at run time.
func xaRefLamRetGuard(body any, pred any) any {
	return []any{
		alSym("let"),
		[]any{[]any{alSym("__xa_lrr"), xaMacMkProgn(body)}},
		[]any{
			alSym("if"),
			pred,
			alSym("__xa_lrr"),
			[]any{alSym("__xa_b_error"), "Type error: lambda return failed refinement check"},
		},
	}
}

// Base type and predicate of a `lambda` return annotation. Besides the inline spec `xa-ref-type-pred`
// reads, it accepts the two-element `(Alias pred)` form a `def` return already accepts, so
// `-> (Port (>= result 80))` enforces the alias range and the inline bound together instead of dropping
// both. The inline predicate names its value `result`, exactly as on a `def`.
func xaRefLamRetPred(rawret any, rtab any, tnames any) any {
	r := xaRefTypePred(rawret, alSym("__xa_lrr"), rtab, tnames, nil, "lambda")
	if (!(r == nil)) {
		return r
	} else if (alAnd(
		pairp(rawret),
		func() any {
			return alAnd(
				xaProperListP(rawret),
				func() any {
					return (alEqual(xaListLen(rawret), 2) && symbolp(alHead(rawret)) && (!(alHead(rawret) == nil)))
				},
			)
		},
	) == nil) {
		return nil
	} else {
		p := xaRefAliasPred(xaRefLow(alHead(rawret)), alSym("__xa_lrr"), rtab)
		if (p == nil) {
			return nil
		} else {
			return alCons(alHead(rawret), xaRefConj(p, xaRefBindPred(nth(1, rawret), alSym("result"), alSym("__xa_lrr"))))
		}
	}
}

// Rewrites one `lambda`: strips refinements off its parameters and its return type and attaches their run-time
// checks, leaving the capability annotation in place.
func xaRefRwLam(x any, rtab any, tnames any) any {
	r := xaRefLamParams(nth(1, x), rtab, tnames, nil, nil)
	gs := alTail(r)
	sig := xaSplitDefunSig(alTail(alTail(x)))
	rr := func() any { if alTruthy(nth(0, sig)) { return xaRefLamRetPred(nth(1, sig), rtab, tnames) }; return nil }()
	if ((gs == nil) && (rr == nil)) {
		return x
	} else {
		body0 := func() any { if (rr == nil) { return nth(4, sig) }; return []any{xaRefLamRetGuard(nth(4, sig), alTail(rr))} }()
		body := xaAppendFast(gs, body0)
		withcap := func() any { if alTruthy(nth(2, sig)) { return alCons(nth(3, sig), body) }; return body }()
		rett := func() any { if (rr == nil) { return nth(1, sig) }; return alHead(rr) }()
		tail := func() any { if alTruthy(nth(0, sig)) { return alCons(alSym("->"), alCons(rett, withcap)) }; return withcap }()
		return alCons(alHead(x), alCons(alHead(r), tail))
	}
}

// Builds one contract-assertion marker for a refined `let`/`let*`/`bind` binder, lowered to an `if`/`__xa_contract_fail`
// check under `--check-contracts` and erased to `nil` otherwise.
func xaRefMkAssert(pred any, who any, nm any) any {
	return []any{
		alSym("__xa_contract_assert"),
		pred,
		alCat("Contract violation: ", alCat(who, alCat(" binder ", alCat(alStr(nm), " failed refinement check")))),
	}
}

// Rewrites one parallel `let`/`par-let` binding list, checking each refined binding inside its own initializer
// expression `(let (((nm Base) init)) (__xa_contract_assert ...) nm)` so parallel sibling bindings cannot
// capture top-level function calls in the refinement predicate. Returns `(rewritten-bnds . changed-p)`.
func xaRefRwLetBnds(bnds any, who any, rtab any, tnames any, bacc any, chg any) any {
	if (pairp(bnds) == nil) {
		return alCons(reverse(bacc), chg)
	} else {
		b := alHead(bnds)
		if (pairp(b) &&
			alTruthy(xaProperListP(b)) &&
			alEqual(xaListLen(b), 2) &&
			pairp(alHead(b)) &&
			alTruthy(xaProperListP(alHead(b))) &&
			alEqual(xaListLen(alHead(b)), 2) &&
			symbolp(alHead(alHead(b))) &&
			(!(alHead(alHead(b)) == nil))) {
			nm := alHead(alHead(b))
			r := xaRefTypePred(nth(1, alHead(b)), nm, rtab, tnames, nil, who)
			if (r == nil) {
				return xaRefRwLetBnds(alTail(bnds), who, rtab, tnames, alCons(b, bacc), chg)
			} else {
				wrapped := []any{
					alSym("let"),
					[]any{[]any{[]any{nm, alHead(r)}, nth(1, b)}},
					xaRefMkAssert(alTail(r), who, nm),
					nm,
				}
				return xaRefRwLetBnds(
					alTail(bnds),
					who,
					rtab,
					tnames,
					alCons([]any{[]any{nm, alHead(r)}, wrapped}, bacc),
					true,
				)
			}
		} else {
			return xaRefRwLetBnds(alTail(bnds), who, rtab, tnames, alCons(b, bacc), chg)
		}
	}
}

// Wraps sequential `let*` bindings from right to left so each refined binder's assertion runs immediately after
// its own binding, before any subsequent initializer can read it.
func xaRefFoldLetstar(rbnds any, body any, rtab any, tnames any) any {
	if (rbnds == nil) {
		return body
	} else {
		b := alHead(rbnds)
		g := func() any {
			if (pairp(b) &&
				alTruthy(xaProperListP(b)) &&
				alEqual(xaListLen(b), 2) &&
				pairp(alHead(b)) &&
				alTruthy(xaProperListP(alHead(b))) &&
				alEqual(xaListLen(alHead(b)), 2) &&
				symbolp(alHead(alHead(b))) &&
				(!(alHead(alHead(b)) == nil))) {
				nm := alHead(alHead(b))
				r := xaRefTypePred(nth(1, alHead(b)), nm, rtab, tnames, nil, "let*")
				if (r == nil) {
					return nil
				} else {
					return alCons([]any{[]any{nm, alHead(r)}, nth(1, b)}, xaRefMkAssert(alTail(r), "let*", nm))
				}
			} else {
				return nil
			}
		}()
		nb := func() any { if (g == nil) { return b }; return alHead(g) }()
		nbody := func() any { if (g == nil) { return []any{alCons(alSym("let"), alCons([]any{nb}, body))} }; return []any{alCons(alSym("let"), alCons([]any{nb}, alCons(alTail(g), body)))} }()
		return xaRefFoldLetstar(alTail(rbnds), nbody, rtab, tnames)
	}
}

// Rewrites a `let`, `let*`, or `par-let` form whose typed binders carry refinements, leaving unrefined forms verbatim.
func xaRefRwLetForm(node any, hn any, rtab any, tnames any) any {
	if ((xaProperListP(node) == nil) ||
		(xaListLen(node) < 3) ||
		(pairp(nth(1, node)) == nil) ||
		(xaProperListP(nth(1, node)) == nil)) {
		return node
	} else {
		r := xaRefRwLetBnds(nth(1, node), hn, rtab, tnames, nil, nil)
		if (alTail(r) == nil) {
			return node
		} else if alEqual(hn, "let*") {
			return alHead(xaRefFoldLetstar(reverse(nth(1, node)), alTail(alTail(node)), rtab, tnames))
		} else {
			return alCons(alHead(node), alCons(alHead(r), alTail(alTail(node))))
		}
	}
}

// Rewrites a `bind`/`mv-let` binder list, returning `(rewritten-vars . guards)`.
func xaRefRwBindVars(vars any, who any, rtab any, tnames any, vacc any, gacc any) any {
	if (pairp(vars) == nil) {
		return alCons(reverse(vacc), reverse(gacc))
	} else {
		v := alHead(vars)
		if (pairp(v) &&
			alTruthy(xaProperListP(v)) &&
			alEqual(xaListLen(v), 2) &&
			symbolp(alHead(v)) &&
			(!(alHead(v) == nil))) {
			nm := alHead(v)
			r := xaRefTypePred(nth(1, v), nm, rtab, tnames, nil, who)
			if (r == nil) {
				return xaRefRwBindVars(alTail(vars), who, rtab, tnames, alCons(v, vacc), gacc)
			} else {
				return xaRefRwBindVars(
					alTail(vars),
					who,
					rtab,
					tnames,
					alCons([]any{nm, alHead(r)}, vacc),
					alCons(xaRefMkAssert(alTail(r), who, nm), gacc),
				)
			}
		} else {
			return xaRefRwBindVars(alTail(vars), who, rtab, tnames, alCons(v, vacc), gacc)
		}
	}
}

// Rewrites a `bind` or `mv-let` form whose typed binders carry refinements, leaving unrefined forms verbatim.
func xaRefRwBindForm(node any, hn any, rtab any, tnames any) any {
	if ((xaProperListP(node) == nil) ||
		(xaListLen(node) < 4) ||
		(pairp(nth(1, node)) == nil) ||
		(xaProperListP(nth(1, node)) == nil)) {
		return node
	} else {
		r := xaRefRwBindVars(nth(1, node), hn, rtab, tnames, nil, nil)
		if (alTail(r) == nil) {
			return node
		} else {
			return alCons(alHead(node), alCons(alHead(r), alCons(nth(2, node), xaAppendFast(alTail(r), alTail(alTail(alTail(node)))))))
		}
	}
}

// Rewrites a rebuilt node when it is a `lambda` or a refined `let`/`let*`/`par-let`/`bind`/`mv-let`, after its
// own children are done, so guards this pass synthesizes are never walked again.
func xaRefLamFix(node any, rtab any, tnames any) any {
	if alTruthy(xaRefLamFormP(node)) {
		return xaRefRwLam(node, rtab, tnames)
	} else if (pairp(node) && symbolp(alHead(node))) {
		hn := xaRefLow(alHead(node))
		if alTruthy(xaStrIn(hn, "let", "let*", "par-let")) {
			return xaRefRwLetForm(node, hn, rtab, tnames)
		} else if alTruthy(xaStrIn(hn, "bind", "mv-let")) {
			return xaRefRwBindForm(node, hn, rtab, tnames)
		} else {
			return node
		}
	} else {
		return node
	}
}

// Explicit-stack post-order walk rewriting every `lambda` and refined `let`/`bind` reachable in an expression
// tree, skipping quoted and quasiquoted data/templates.
func xaRefLamEval(x any, rtab any, tnames any, kstk any) any {
	if (pairp(x) == nil) {
		return xaRefLamCont(x, rtab, tnames, kstk)
	} else if (symbolp(alHead(x)) && alTruthy(xaStrIn(xaRefLow(alHead(x)), "quote", "quasiquote"))) {
		return xaRefLamCont(x, rtab, tnames, kstk)
	} else {
		return xaRefLamEval(alHead(x), rtab, tnames, alCons([]any{0, alTail(x)}, kstk))
	}
}

// Continuation machine of `xa-ref-lam-eval` rebuilding each visited cons cell and rewriting completed lambdas.
func xaRefLamCont(val any, rtab any, tnames any, kstk any) any {
	if (kstk == nil) {
		return val
	} else {
		fr := alHead(kstk)
		rem := alTail(kstk)
		if alEqual(alHead(fr), 0) {
			return xaRefLamEval(nth(1, fr), rtab, tnames, alCons([]any{1, val}, rem))
		} else {
			return xaRefLamCont(xaRefLamFix(alCons(nth(1, fr), val), rtab, tnames), rtab, tnames, rem)
		}
	}
}

// Rewrites refined `lambda` binders across every top-level form of the unit.
func xaRefRwLams(forms any, rtab any, tnames any, acc any) any {
	if (forms == nil) {
		return reverse(acc)
	} else {
		return xaRefRwLams(
			alTail(forms),
			rtab,
			tnames,
			alCons(xaRefLamEval(alHead(forms), rtab, tnames, nil), acc),
		)
	}
}

// True for the definition heads whose signature carries refinable parameters and return types.
func xaRefDefHeadP(hn any) any {
	return xaStrIn(hn, "def", "def-", "defun", "defun-local")
}

// True when any binder spec of `ps` nests an inline refinement spec, the shallow signal that makes a unit
// without refined aliases still need the pass.
func xaRefBindersRefinedP(ps any) any {
	if (pairp(ps) == nil) {
		return nil
	} else if (pairp(alHead(ps)) &&
		pairp(alTail(alHead(ps))) &&
		pairp(nth(1, alHead(ps))) &&
		alTruthy(xaProperListP(nth(1, alHead(ps)))) &&
		((xaListLen(nth(1, alHead(ps))) >= 3) || alTruthy(xaRecRefScanP(nth(1, alHead(ps)))))) {
		return true
	} else {
		return xaRefBindersRefinedP(alTail(ps))
	}
}

// True when any variant of a `data` form nests an inline refined field spec.
func xaRefVarsRefinedP(vs any) any {
	if (pairp(vs) == nil) {
		return nil
	} else if (pairp(alHead(vs)) && alTruthy(xaRefBindersRefinedP(alTail(alHead(vs))))) {
		return true
	} else {
		return xaRefVarsRefinedP(alTail(vs))
	}
}

// True when a definition's `->` return annotation nests an inline refinement spec (also on a record field).
func xaRefRetRefinedP(rest any) any {
	sig := xaSplitDefunSig(rest)
	return alAnd(
		nth(0, sig),
		func() any {
			return alAnd(
				pairp(nth(1, sig)),
				func() any {
					return alAnd(
						xaProperListP(nth(1, sig)),
						func() any {
							return alOr((xaListLen(nth(1, sig)) >= 3), func() any { return xaRecRefScanP(nth(1, sig)) })
						},
					)
				},
			)
		},
	)
}

// Shallow scan of the unit's top-level declarations for refinement syntax: a refined alias, struct, ADT, or
// a refined parameter or return on a definition.
func xaRefNeedsTopP(forms any) any {
	if (forms == nil) {
		return nil
	} else {
		f := alHead(forms)
		if ((pairp(f) == nil) || (symbolp(alHead(f)) == nil) || (pairp(alTail(f)) == nil)) {
			return xaRefNeedsTopP(alTail(forms))
		} else {
			hn := xaRefLow(alHead(f))
			if (alEqual(hn, "type") &&
				alTruthy(xaProperListP(f)) &&
				alEqual(xaListLen(f), 3) &&
				pairp(nth(2, f)) &&
				alTruthy(xaProperListP(nth(2, f))) &&
				((xaListLen(nth(2, f)) >= 3) || alTruthy(xaRecRefScanP(nth(2, f))))) {
				return true
			} else if (alTruthy(xaStrIn(hn, "struct", "defstruct")) &&
				alTruthy(xaRefBindersRefinedP(alTail(alTail(f))))) {
				return true
			} else if (alEqual(hn, "data") && alTruthy(xaRefVarsRefinedP(alTail(alTail(f))))) {
				return true
			} else if (alTruthy(xaRefDefHeadP(hn)) &&
				pairp(alTail(alTail(f))) &&
				(alTruthy(xaRefBindersRefinedP(nth(2, f))) ||
					alTruthy(xaRefRetRefinedP(alTail(alTail(alTail(f))))))) {
				return true
			} else {
				return xaRefNeedsTopP(alTail(forms))
			}
		}
	}
}

// True when some `lambda` ANYWHERE in the unit carries an inline refinement, on a parameter or on its `->`
// return. A unit whose top level declares no refined alias, struct, ADT or definition can still write one
// inside a `lambda`, and only this deeper worklist scan sees it; without it the lambda pass never ran and
// the refinement was silently dropped. Quoted data is skipped: it is not code.
func xaRefLamRefinedP(stk any) any {
	if (stk == nil) {
		return nil
	} else if (pairp(alHead(stk)) == nil) {
		return xaRefLamRefinedP(alTail(stk))
	} else {
		x := alHead(stk)
		rem := alTail(stk)
		hs := xaRefLow2(alHead(x))
		if alTruthy(xaStrIn(hs, "quote", "quasiquote")) {
			return xaRefLamRefinedP(rem)
		} else if (alEqual(hs, "lambda") &&
			pairp(alTail(x)) &&
			(alTruthy(xaRefBindersRefinedP(nth(1, x))) ||
				(pairp(alTail(alTail(x))) && alTruthy(xaRefRetRefinedP(alTail(alTail(x))))))) {
			return true
		} else {
			return xaRefLamRefinedP(alCons(alHead(x), alCons(alTail(x), rem)))
		}
	}
}

// Decides whether a unit uses any refinement syntax at all, so an ordinary program pays one top-level pass
// and, only when that finds nothing, one read-only tree scan for inline `lambda` refinements.
func xaRefNeedsP(forms any) any {
	if (xaRefNeedsTopP(forms) == nil) {
		return xaRefLamRefinedP(forms)
	} else {
		return true
	}
}

// Rewrites all top-level declarations of the unit under the resolved refinement table.
func xaRefRwTop(forms any, rtab any, tnames any, acc any) any {
	if (forms == nil) {
		return reverse(acc)
	} else {
		f := alHead(forms)
		if ((pairp(f) == nil) || (symbolp(alHead(f)) == nil) || (pairp(alTail(f)) == nil)) {
			return xaRefRwTop(alTail(forms), rtab, tnames, alCons(f, acc))
		} else {
			hn := xaRefLow(alHead(f))
			if alEqual(hn, "type") {
				return xaRefRwTop(alTail(forms), rtab, tnames, alCons(xaRefRwTypeForm(f, tnames), acc))
			} else if alTruthy(xaStrIn(hn, "struct", "defstruct")) {
				return xaRefRwTop(alTail(forms), rtab, tnames, alCons(xaRefRwStruct(f, rtab, tnames), acc))
			} else if alEqual(hn, "data") {
				return xaRefRwTop(alTail(forms), rtab, tnames, alCons(xaRefRwData(f, rtab, tnames), acc))
			} else if (alTruthy(xaRefDefHeadP(hn)) && pairp(alTail(alTail(f)))) {
				return xaRefRwTop(alTail(forms), rtab, tnames, alCons(xaRefRwDef(f, rtab, tnames), acc))
			} else if alTruthy(xaStrIn(hn, "impl", "trait")) {
				return xaRefRwTop(alTail(forms), rtab, tnames, alCons(xaRefRwMembers(f, rtab, tnames, nil), acc))
			} else {
				return xaRefRwTop(alTail(forms), rtab, tnames, alCons(f, acc))
			}
		}
	}
}

// Scans a worklist for a symbol naming a refined alias, skipping quoted data and the level's own binder,
// whose name may legitimately coincide with a declared alias (`(type P (i64 p (>= p 1)))` folds both to `p`).
func xaRefNamesAliasLoop(stk any, rtab any, skip any) any {
	if (stk == nil) {
		return nil
	} else if pairp(alHead(stk)) {
		x := alHead(stk)
		if (symbolp(alHead(x)) && alEqual(xaRefLow(alHead(x)), "quote")) {
			return xaRefNamesAliasLoop(alTail(stk), rtab, skip)
		} else {
			return xaRefNamesAliasLoop(alCons(alHead(x), alCons(alTail(x), alTail(stk))), rtab, skip)
		}
	} else if (symbolp(alHead(stk)) &&
		(!(alHead(stk) == nil)) &&
		(alEqual(xaRefLow(alHead(stk)), skip) == nil) &&
		(!(xaSbHasP(xaRefLow(alHead(stk)), rtab) == nil))) {
		return xaRefLow(alHead(stk))
	} else {
		return xaRefNamesAliasLoop(alTail(stk), rtab, skip)
	}
}

// Scans one resolved alias level by level, so each level's predicates are checked with that level's own
// binder exempted; returns the offending alias name or nil.
func xaRefSelfHitLvs(lvs any, rtab any) any {
	if (lvs == nil) {
		return nil
	} else {
		hit := xaRefNamesAliasLoop(alTail(alHead(lvs)), rtab, xaRefLow(alHead(alHead(lvs))))
		if (hit == nil) {
			return xaRefSelfHitLvs(alTail(lvs), rtab)
		} else {
			return hit
		}
	}
}

// Rejects a refinement predicate that names a refined alias. Such a predicate is only meaningful as an
// annotation inside the predicate itself (a `lambda` binder, say), and expanding it would re-enter the very
// alias being expanded, so it fails closed instead of growing without bound.
func xaRefChkNoSelf(names any, rtab any) any {
	if (names == nil) {
		return true
	} else {
		nm := alHead(names)
		lvs := xaSbGetVal(nm, rtab)
		hit := xaRefSelfHitLvs(lvs, rtab)
		if (hit == nil) {
			return xaRefChkNoSelf(alTail(names), rtab)
		} else {
			panic(alCat("Type error: refinement predicate of ", alCat(nm, alCat(" may not name the refined type alias ", hit))))
		}
	}
}

// Rewrites one `trait` or `impl` member definition. Parameter refinements are desugared exactly as on a
// top-level definition. A refined RETURN becomes a leading `ensures` instead of the `(T pred)` return slot:
// the slot changes the member's declared return type, which both the trait/impl signature comparison and
// the type-alias expander read verbatim (`-> Port` would turn into the type application `(Port pred)`),
// while an `ensures` leaves the declared type byte-identical and reaches the same contract lowering. So
// `(impl (HasPort Svc) (def get-port ((x Svc)) -> Port ...))` enforces `Port` under `--check-contracts`
// exactly as the same definition does at top level.
func xaRefRwMemberDef(f any, rtab any, tnames any) any {
	hdr := nth(1, f)
	tps := func() any { if pairp(hdr) { return nth(2, xaParseFnHdr(hdr, "Function error")) }; return nil }()
	tpset := xaStrListToAvl(tps, nil)
	ctx := alCat(xaRefLow(alHead(f)), alCat(" ", alStr(xaDefHdrName(hdr))))
	nps := xaRefRwBinders(nth(2, f), rtab, tnames, tpset, ctx, nil)
	sig := xaSplitDefunSig(alTail(alTail(alTail(f))))
	hasret := nth(0, sig)
	rawret := func() any { if alTruthy(hasret) { return nth(1, sig) }; return nil }()
	isvals := alAnd(hasret, func() any { return xaRefValuesRetP(rawret) })
	vr := func() any { if alTruthy(isvals) { return xaRefRwValuesSlots(alTail(rawret), 0, rtab, tnames, tpset, ctx, nil, nil) }; return nil }()
	nr := func() any { if (alTruthy(hasret) && (isvals == nil)) { return xaRefRwRet(rawret, rtab, tnames, tpset, ctx) }; return nil }()
	refined := alAnd(
		hasret,
		func() any {
			return alAnd(
				(isvals == nil),
				func() any {
					return alAnd(
						(alEqual(nr, rawret) == nil),
						func() any {
							return alAnd(
								pairp(nr),
								func() any {
									return alAnd(xaProperListP(nr), func() any { return alEqual(xaListLen(nr), 2) })
								},
							)
						},
					)
				},
			)
		},
	)
	body := func() any {
		if (alTruthy(isvals) && (!(alTail(vr) == nil))) {
			return xaAppendFast(alTail(vr), nth(4, sig))
		} else if alTruthy(refined) {
			return alCons([]any{alSym("ensures"), nth(1, nr)}, nth(4, sig))
		} else {
			return nth(4, sig)
		}
	}()
	withcap := func() any { if alTruthy(nth(2, sig)) { return alCons(nth(3, sig), body) }; return body }()
	nret := func() any {
		if alTruthy(isvals) {
			return alHead(vr)
		} else if alTruthy(refined) {
			return alHead(nr)
		} else {
			return rawret
		}
	}()
	nrest := func() any { if alTruthy(hasret) { return alCons(alSym("->"), alCons(nret, withcap)) }; return withcap }()
	return alCons(alHead(f), alCons(hdr, alCons(nps, nrest)))
}

// Rewrites the member definitions of a `trait` or `impl` body, so an `impl` method and a trait default method
// carry the same synthesized contracts a top-level definition does, parameters and return alike.
func xaRefRwMembers(f any, rtab any, tnames any, acc any) any {
	if (f == nil) {
		return reverse(acc)
	} else {
		m := alHead(f)
		return xaRefRwMembers(
			alTail(f),
			rtab,
			tnames,
			alCons(func() any {
				if (pairp(m) &&
					symbolp(alHead(m)) &&
					alTruthy(xaRefDefHeadP(xaRefLow(alHead(m)))) &&
					pairp(alTail(m)) &&
					pairp(alTail(alTail(m)))) {
					return xaRefRwMemberDef(m, rtab, tnames)
				} else {
					return m
				}
			}(), acc),
		)
	}
}

// Lowercased names of the unit's own REFINED `(type Name (Base b pred ...))` aliases, read from the RAW
// forms. The desugaring rewrites each into a plain `(type Name Base)`, so the interface writer has no other
// way to tell a published refined alias apart from a plain one.
func xaRefRefinedNames(forms any) any {
	return xaRefRefinedNamesLoop(forms, xaRefCollectTnames(forms, nil), nil)
}

// Worker of `xa-ref-refined-names` with the unit's declared type names resolved once.
func xaRefRefinedNamesLoop(forms any, tnames any, acc any) any {
	if (forms == nil) {
		return reverse(acc)
	} else {
		f := alHead(forms)
		if (pairp(f) &&
			symbolp(alHead(f)) &&
			alEqual(xaRefLow(alHead(f)), "type") &&
			alTruthy(xaProperListP(f)) &&
			alEqual(xaListLen(f), 3) &&
			alEqual(xaRefSpecKind(nth(2, f), tnames, xaRefHdrTpset(nth(1, f))), 2)) {
			return xaRefRefinedNamesLoop(
				alTail(forms),
				tnames,
				alCons(stringDowncase(nth(0, xaParseTypeHdr(nth(1, f), "Type error"))), acc),
			)
		} else {
			return xaRefRefinedNamesLoop(alTail(forms), tnames, acc)
		}
	}
}

// Desugars every refinement type alias, refined parameter, return and struct/ADT field of a unit into the
// inline refinement slots the rest of the pipeline already lowers, before type-alias expansion and therefore
// before contract lowering. Idempotent: a desugared unit declares no refined alias and is returned unchanged.
func xaRefDesugar(forms any) any {
	if (xaRefNeedsP(forms) == nil) {
		return forms
	} else {
		tnames := xaRefCollectTnames(forms, nil)
		col := xaRefCollectRefs(forms, tnames, nil, nil, nil)
		rtab0 := xaRefResolveAll(nth(2, col), nth(0, col), nth(1, col), nil)
		ratab := xaRecCollectAliases(forms, nil)
		rtab := func() any { if (ratab == nil) { return rtab0 }; return xaAvlPut(" ?recalias", ratab, rtab0) }()
		_self := xaRefChkNoSelf(nth(2, col), rtab)
		top := xaRefRwTop(forms, rtab, tnames, nil)
		return xaRefRwLams(top, rtab, tnames, nil)
	}
}

// Refinement predicate carried by a field spec `(f T pred)`, or nil for a plain field.
func xaRefFieldPred(sp any) any {
	if (pairp(sp) && pairp(alTail(sp)) && pairp(alTail(alTail(sp)))) {
		return nth(2, sp)
	} else {
		return nil
	}
}

// True for the field-spec tail shapes `xa-mac-validate-fields` accepts: nothing, or exactly one refinement
// predicate.
func xaRefFieldTailOkP(tl any) any {
	return ((tl == nil) || (pairp(tl) && (alTail(tl) == nil) && pairp(alHead(tl))))
}

// Constructor parameter of one field spec, carrying the field invariant as an inline refinement so the
// generated `make-<T>` gets a `requires` for every refined field.
func xaRefMkParam(sp any) any {
	if ((pairp(sp) && pairp(alTail(sp))) == nil) {
		return xaMacFieldName(sp)
	} else if (xaRefFieldPred(sp) == nil) {
		return []any{alHead(sp), nth(1, sp)}
	} else {
		return []any{alHead(sp), nth(1, sp), xaRefFieldPred(sp)}
	}
}

// Accessor return annotation of one field spec: a refined field returns `(T pred)`, which the contract lowering
// turns into an `ensures` over `result`.
func xaRefAccRet(sp any) any {
	p := xaRefFieldPred(sp)
	if (p == nil) {
		return nth(1, sp)
	} else {
		return []any{nth(1, sp), xaRefBindPred(p, alHead(sp), alSym("result"))}
	}
}

// Updater value parameter of one field spec: a refined field gives `<T>-with-<field>` a `requires` on the new
// value under the updater's own binder name.
func xaRefUpdParam(sp any, vsym any) any {
	p := xaRefFieldPred(sp)
	if (p == nil) {
		return []any{vsym, nth(1, sp)}
	} else {
		return []any{vsym, nth(1, sp), xaRefBindPred(p, alHead(sp), vsym)}
	}
}

// Declared type name inside a `"struct:<name>"` tag, the spelling the encapsulation diagnostic names.
func xaRefTypeNm(v any) any {
	if (stringp(v) && (alLen(v) >= 7) && alTruthy(stringEqAt(v, 0, "struct:"))) {
		return alSub(v, 7, alLen(v))
	} else {
		return v
	}
}

// Rejects `vec-set` / `put` into a declared struct or ADT value, sealing the forgery hole that let a write
// build a value of a declared type that its constructor would never produce. No caller is exempt: the
// generated updater rebuilds the value through its constructor op instead of storing into it.
func xaRefVecsetSeal(hn any, name any) any {
	panic(alCat("Type error: ", alCat(hn, alCat(" cannot mutate or forge struct/ADT value of type ", alCat(name, alCat("; use constructor or ", alCat(name, "-with-<field>")))))))
}

// Declared struct or ADT name of one closed-union member, or nil when the member names no declared type.
func xaRefUnionMemNm(m any, st0 any) any {
	nm := func() any {
		if (stringp(m) && alTruthy(xaRefPrefixP(m, "struct:"))) {
			return alSub(m, 7, alLen(m))
		} else if (pairp(m) && alEqual(alHead(m), "g") && stringp(nth(1, m))) {
			return nth(1, m)
		} else {
			return nil
		}
	}()
	if ((nm == nil) || (xaSbGetVal(alCat(" ?typmeta:", nm), st0) == nil)) {
		return nil
	} else {
		return nm
	}
}

// Node budget of the write-seal type walk, so a pathological type code can never make the seal loop.
func xaRefSealLim() any {
	return 4096
}

// Direct children of a union-shaped type code: the member list of a closed union `("or" (m ...))`, both
// sides of the two-sided join `("u" t1 t2)` that `pfold` and friends build, and the inner type of a
// nullable `("?" t)`. Nil for every other type code, which the struct and ADT paths own.
func xaRefUnionParts(t0 any) any {
	if (pairp(t0) == nil) {
		return nil
	} else if (alEqual(alHead(t0), "or") && pairp(alTail(t0)) && pairp(nth(1, t0))) {
		return nth(1, t0)
	} else if (alEqual(alHead(t0), "u") && pairp(alTail(t0))) {
		return alTail(t0)
	} else if (alEqual(alHead(t0), "?") && pairp(alTail(t0))) {
		return alTail(t0)
	} else {
		return nil
	}
}

// Seals the first declared struct or ADT reachable through the union wrappers of a written type, opening
// `("or" ...)`, `("u" t1 t2)` and `("?" ...)` as it goes. A worklist rather than recursion, so a union
// nested inside a union (a `pfold` accumulator joined with an optional, say) is opened to the same depth.
func xaRefVecsetSealStk(stk any, hn any, st0 any, n any) any {
	if (stk == nil) {
		return true
	} else if (n > xaRefSealLim()) {
		return true
	} else {
		m := alHead(stk)
		nm := xaRefUnionMemNm(m, st0)
		if (nm == nil) {
			return xaRefVecsetSealStk(xaAppendFast(xaRefUnionParts(m), alTail(stk)), hn, st0, (n + 1))
		} else {
			return xaRefVecsetSeal(hn, nm)
		}
	}
}

// Union entry point of the write seal; a non-union type is left to the struct and ADT paths.
func xaRefVecsetOrSeal(hn any, t0 any, st0 any) any {
	return xaRefVecsetSealStk(xaRefUnionParts(t0), hn, st0, 0)
}

// Resolves one `!e` token of an alias body against the substitution map, returning the effect argument the
// instantiation bound to it, or the token unchanged when the alias does not parameterize it.
func xaTaSubEffTok(x any, submap any) any {
	if (symbolp(x) == nil) {
		return x
	} else {
		hit := xaAvlGet(stringDowncase(alStr(x)), submap)
		if (hit == nil) {
			return x
		} else {
			return alTail(hit)
		}
	}
}

// Substitutes effect arguments into every item of an `(!c1 !e ...)` effect list, splicing a list-valued
// argument in place and dropping `!pure` (the empty effect), which may not appear inside an effect list.
func xaTaSubEffList(xs any, submap any, acc any) any {
	if (pairp(xs) == nil) {
		return reverse(acc)
	} else {
		v := xaTaSubEffTok(alHead(xs), submap)
		if (v == nil) {
			return xaTaSubEffList(alTail(xs), submap, acc)
		} else if (symbolp(v) && alEqual(stringDowncase(alStr(v)), "!pure")) {
			return xaTaSubEffList(alTail(xs), submap, acc)
		} else if (pairp(v) && alTruthy(xaProperListP(v))) {
			return xaTaSubEffList(alTail(xs), submap, xaRevPrepend(v, acc))
		} else {
			return xaTaSubEffList(alTail(xs), submap, alCons(v, acc))
		}
	}
}

// Substitutes the instantiated effect arguments into the `eff` slot of a `(fn (A ...) R eff)` inside a type
// alias body, so `(type (Handler !e) (fn (i64) i64 !e))` expands to `(fn (i64) i64 !pure)` at `(Handler !pure)`
// and to `(fn (i64) i64 !io)` at `(Handler !io)`. Without it the alias leaves an out-of-scope `!e` behind,
// which both rejects legitimate parameters and silently casts an effectful callback to a pure one.
func xaTaSubEff(eff any, submap any) any {
	if (submap == nil) {
		return eff
	} else {
		r := func() any {
			if symbolp(eff) {
				return xaTaSubEffTok(eff, submap)
			} else if (pairp(eff) && alTruthy(xaProperListP(eff))) {
				l := xaTaSubEffList(eff, submap, nil)
				if (l == nil) {
					return alSym("!pure")
				} else {
					return l
				}
			} else {
				return eff
			}
		}()
		if alTruthy(xaFnEffSyntaxP(r)) {
			return r
		} else {
			panic("Type error: a type alias effect parameter needs an effect argument")
		}
	}
}

// Fast pre-scan checking whether an expression tree contains any `__xa_contract_assert` marker.
func xaRefHasAssertP(stk any) any {
	if (stk == nil) {
		return nil
	} else if (pairp(alHead(stk)) == nil) {
		return xaRefHasAssertP(alTail(stk))
	} else {
		x := alHead(stk)
		rem := alTail(stk)
		if (symbolp(alHead(x)) && alTruthy(xaStrIn(xaRefLow(alHead(x)), "quote", "quasiquote"))) {
			return xaRefHasAssertP(rem)
		} else if (symbolp(alHead(x)) && alEqual(alStr(alHead(x)), "__xa_contract_assert")) {
			return true
		} else {
			return xaRefHasAssertP(alCons(alHead(x), alCons(alTail(x), rem)))
		}
	}
}

// Explicit-stack post-order walk lowering every `(__xa_contract_assert pred msg)` marker to an active
// `(if pred nil (__xa_contract_fail msg))` check when `check-p` is non-nil, or erasing it to `nil` otherwise.
func xaRefLowerAssertEv(x any, checkP any, kstk any) any {
	if (pairp(x) == nil) {
		return xaRefLowerAssertCont(x, checkP, kstk)
	} else if (symbolp(alHead(x)) && alTruthy(xaStrIn(xaRefLow(alHead(x)), "quote", "quasiquote"))) {
		return xaRefLowerAssertCont(x, checkP, kstk)
	} else {
		return xaRefLowerAssertEv(alHead(x), checkP, alCons([]any{0, alTail(x)}, kstk))
	}
}

// Continuation machine of `xa-ref-lower-assert-ev`, rewriting completed `__xa_contract_assert` nodes.
func xaRefLowerAssertCont(val any, checkP any, kstk any) any {
	if (kstk == nil) {
		return val
	} else {
		fr := alHead(kstk)
		rem := alTail(kstk)
		if alEqual(alHead(fr), 0) {
			return xaRefLowerAssertEv(nth(1, fr), checkP, alCons([]any{1, val}, rem))
		} else {
			node := alCons(nth(1, fr), val)
			out := func() any {
				if (symbolp(alHead(node)) &&
					alEqual(alStr(alHead(node)), "__xa_contract_assert") &&
					pairp(alTail(node)) &&
					pairp(alTail(alTail(node)))) {
					if alTruthy(checkP) {
						return []any{alSym("if"), nth(1, node), nil, []any{alSym("__xa_contract_fail"), nth(2, node)}}
					} else {
						return nil
					}
				} else {
					return node
				}
			}()
			return xaRefLowerAssertCont(out, checkP, rem)
		}
	}
}

// Entry point lowering `__xa_contract_assert` markers inside `x` only when the fast pre-scan finds one.
func xaRefLowerAsserts(x any, checkP any) any {
	if alTruthy(xaRefHasAssertP([]any{x})) {
		return xaRefLowerAssertEv(x, checkP, nil)
	} else {
		return x
	}
}

// Parses a decimal non-negative integer string `s` starting at `idx`, returning the integer value.
func xaParseUintStr(s any, idx any, acc any) any {
	if (idx >= alLen(s)) {
		return acc
	} else {
		c := (charCode(alSub(s, idx, (idx + 1))) - 48)
		if ((c >= 0) && (c <= 9)) {
			return xaParseUintStr(s, (idx + 1), ((acc * 10) + c))
		} else {
			return acc
		}
	}
}

