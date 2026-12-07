// [Alien pure view (go) | 196 fns, 0 structs | 0 effectful]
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
// `(map k (vec k))` and `(fn (a) bool)` stay type applications; Wave-T18 borrow heads (`&vec`, `&strbuf` ...) too.
func xaRefParamHeadP(s any) any {
	return alOr(
		xaBorHeadP(s),
		func() any {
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
		},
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
	return xaStrIn(s, "let", "let*", "par-let", "lambda")
}

// Heads whose sub-expression the free-variable scan skips: `quote` and `quasiquote`, whose datum is data, not
// an expression.
func xaRefFvOpaqueHeadP(s any) any {
	return xaStrIn(s, "quote", "quasiquote")
}

// Binding forms the free-variable scan cannot read (`bind`, `mv-let`, `match`, `recv-match`, `for`): a predicate
// using one fails closed, since skipping it would let a free name inside capture a use-site binding.
func xaRefFvUnmodelledHeadP(s any) any {
	return xaStrIn(s, "bind", "mv-let", "match", "recv-match", "for")
}

// Pushes the scrutinee and every clause body of a `case` (its keys are data) onto the scan worklist.
func xaRefFvPushCase(e any, sc any, stk any) any {
	return xaRefFvPushCaseCls(
		alTail(alTail(e)),
		sc,
		func() any { if pairp(alTail(e)) { return alCons(alCons(nth(1, e), sc), stk) }; return stk }(),
	)
}

// Clause-body worker of `xa-ref-fv-push-case`.
func xaRefFvPushCaseCls(cls any, sc any, stk any) any {
	if (pairp(cls) == nil) {
		return stk
	} else {
		return xaRefFvPushCaseCls(
			alTail(cls),
			sc,
			func() any { if pairp(alHead(cls)) { return xaRefFvPushBody(alTail(alHead(cls)), sc, stk) }; return stk }(),
		)
	}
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
		} else if alTruthy(xaRefFvUnmodelledHeadP(xaRefLow(alHead(e)))) {
			panic(alCat("Type error: refinement predicate in ", alCat(ctx, alCat(" uses ", alCat(xaRefLow(alHead(e)), ", whose binders the capture check does not model")))))
		} else if alEqual(xaRefLow(alHead(e)), "case") {
			return xaRefFvScan(xaRefFvPushCase(e, sc, rem), bsym, ctx, (n + 1))
		} else if alTruthy(xaRefFvBinderHeadP(xaRefLow(alHead(e)))) {
			hs := xaRefLow(alHead(e))
			bs := nth(1, e)
			nsc := xaRefFvAddNames(bs, sc)
			if alEqual(hs, "lambda") {
				return xaRefFvScan(xaRefFvPushBody(xaRefFvLamBody(e), nsc, rem), bsym, ctx, (n + 1))
			} else if alTruthy(xaStrIn(hs, "let", "par-let")) {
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
// outward; a plain alias is followed through, a chain ending at a foreign refined alias (the `" ?foreign"` table of
// `tab`) takes its serialized levels first, and a repeated name is a cycle and fails closed.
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
			return xaAppendFast(xaSbGetVal(nm, xaSbGetVal(" ?foreign", tab)), acc)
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
			return xaRefCtrAliasPred(rawt, to, rtab, tnames, tpset, ctx)
		} else {
			return alCons(rawt, p)
		}
	} else if (!(xaRefCtrParts(rawt, tnames) == nil)) {
		return xaRefCtrTypePred(rawt, to, rtab, tnames, tpset, ctx)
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
				return alOr(
					alTail(xaRecRefinePred(
						rawret,
						alSym("result"),
						rtab,
						tnames,
						tpset,
						ctx,
						xaSbGetVal(" ?recalias", rtab),
					)),
					func() any {
						return alTail(xaRefCtrAliasPred(rawret, alSym("result"), rtab, tnames, tpset, ctx))
					},
				)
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
	wbody := xaRefWrBody(nth(4, sig), nth(2, f), rtab, tnames, tpset, ctx)
	body := func() any { if (alTruthy(isvals) && (!(alTail(vr) == nil))) { return xaAppendFast(alTail(vr), wbody) }; return wbody }()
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
		} else if (alTruthy(xaRecTypeP(tgt)) || (!(xaRefCtrParts(tgt, tnames) == nil))) {
			return []any{alHead(f), hdr, xaRecStripRef(tgt, tnames, tpset)}
		} else {
			return f
		}
	}
}

// True for the length index of a length-indexed `(vec E N)`: an integer literal or a length variable symbol.
func xaRefLenIdxP(x any) any {
	return ((numberp(x) && (!f64p(x))) || (symbolp(x) && (!(x == nil))))
}

// Splits a container annotation whose element types may carry refinements into `(kind key-type elem-type)`:
// `(list E)`, `(vec E)`, a length-indexed `(vec E N)` and `(pvec E)` give a nil key type and `(map K V)` gives
// both; a unique `(!vec E)` / `(!vec E N)` / `(!map K V)` reports kind `"uniq"`. Nil for every other type,
// including a head the unit declares itself.
func xaRefCtrParts(rawt any, tnames any) any {
	if (pairp(rawt) &&
		alTruthy(xaProperListP(rawt)) &&
		symbolp(alHead(rawt)) &&
		(!(alHead(rawt) == nil))) {
		h := xaRefLow(alHead(rawt))
		n := xaListLen(rawt)
		if (!(xaSbHasP(h, tnames) == nil)) {
			return nil
		} else if (alEqual(n, 2) && alTruthy(xaStrIn(h, "list", "vec", "pvec"))) {
			return []any{h, nil, nth(1, rawt)}
		} else if (alEqual(n, 2) && alEqual(h, "vector")) {
			return []any{"vec", nil, nth(1, rawt)}
		} else if (alEqual(n, 3) && alTruthy(xaStrIn(h, "vec", "vector")) && alTruthy(xaRefLenIdxP(nth(2, rawt)))) {
			return []any{"vec", nil, nth(1, rawt)}
		} else if (alEqual(n, 3) && alEqual(h, "map")) {
			return []any{"map", nth(1, rawt), nth(2, rawt)}
		} else if (alEqual(n, 2) && alEqual(h, "!vec")) {
			return []any{"uniq", nil, nth(1, rawt)}
		} else if (alEqual(n, 3) && alEqual(h, "!vec") && alTruthy(xaRefLenIdxP(nth(2, rawt)))) {
			return []any{"uniq", nil, nth(1, rawt)}
		} else if (alEqual(n, 3) && alEqual(h, "!map")) {
			return []any{"uniq", nth(1, rawt), nth(2, rawt)}
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// True for an alias target the container-alias table follows: a container form (whose head the unit does not
// redeclare), a nullable `(? T)`, or another alias name (`(type MorePorts Ports)`).
func xaRefTaliasTargetP(tgt any, tnames any) any {
	return alOr(
		(!(xaRefCtrParts(tgt, tnames) == nil)),
		func() any {
			return alOr(
				(symbolp(tgt) && (!(tgt == nil)) && (!(alEq(tgt, true)))),
				func() any {
					return alAnd(
						pairp(tgt),
						func() any {
							return alAnd(
								xaProperListP(tgt),
								func() any {
									return alAnd(alEqual(xaListLen(tgt), 2), func() any { return xaRecSymIsP(alHead(tgt), "?") })
								},
							)
						},
					)
				},
			)
		},
	)
}

// Container-alias table entry of a 0-arity `(type Name T)` whose target `xa-ref-talias-target-p` accepts.
func xaRefCtrAliasEntry(f any, tnames any, acc any) any {
	if (pairp(f) &&
		symbolp(alHead(f)) &&
		alEqual(xaRefLow(alHead(f)), "type") &&
		alTruthy(xaProperListP(f)) &&
		alEqual(xaListLen(f), 3) &&
		symbolp(nth(1, f)) &&
		(!(nth(1, f) == nil)) &&
		alTruthy(xaRefTaliasTargetP(nth(2, f), tnames))) {
		return xaAvlPut(xaRefLow(nth(1, f)), nth(2, f), acc)
	} else {
		return acc
	}
}

// Collects the unit's container-valued aliases (`(type Ports (vec Port))`) so a parameter typed by the alias
// name carries the element refinement of its target.
func xaRefCollectCtrAliases(forms any, tnames any, acc any) any {
	if (forms == nil) {
		return acc
	} else {
		return xaRefCollectCtrAliases(alTail(forms), tnames, xaRefCtrAliasEntry(alHead(forms), tnames, acc))
	}
}

// True when following container alias names from `stk` (a worklist of raw types) never revisits `seen`
// aliases, so the element-predicate recursion over container aliases is finite. Bounded by a node budget.
func xaRefCtrAcyclicP(stk any, ctab any, seen any, n any) any {
	if (stk == nil) {
		return true
	} else if (n > 4096) {
		return nil
	} else if (symbolp(alHead(stk)) && (!(alHead(stk) == nil))) {
		nm := xaRefLow(alHead(stk))
		tgt := xaSbGetVal(nm, ctab)
		if (tgt == nil) {
			return xaRefCtrAcyclicP(alTail(stk), ctab, seen, (n + 1))
		} else if (!(xaSbHasP(nm, seen) == nil)) {
			return nil
		} else {
			return xaRefCtrAcyclicP(alCons(tgt, alTail(stk)), ctab, xaAvlPut(nm, true, seen), (n + 1))
		}
	} else if (pairp(alHead(stk)) && alTruthy(xaProperListP(alHead(stk)))) {
		return xaRefCtrAcyclicP(xaAppendFast(alTail(alHead(stk)), alTail(stk)), ctab, seen, (n + 1))
	} else {
		return xaRefCtrAcyclicP(alTail(stk), ctab, seen, (n + 1))
	}
}

// Keeps only the container aliases whose expansion through other container aliases is acyclic; a cyclic one is
// left for the alias validator to reject with its own diagnostic.
func xaRefCtrPrune(names any, ctab any, acc any) any {
	if (names == nil) {
		return acc
	} else {
		return xaRefCtrPrune(
			alTail(names),
			ctab,
			func() any { if alTruthy(xaRefCtrAcyclicP([]any{alHead(names)}, ctab, nil, 0)) { return xaAvlPut(alHead(names), xaSbGetVal(alHead(names), ctab), acc) }; return acc }(),
		)
	}
}

// Element variable of the generated element-check `lambda`; each nesting level rebinds the same reserved name,
// and the reserved `__xa_` namespace keeps user code from capturing it.
func xaRefElVar() any {
	return alSym("__xa_re")
}

// `(lambda ((__xa_re any)) pred)` checking one element against `etype`, or nil when the element type is
// unrefined. The binder is typed `any` (the container's own guard already checks element kinds), so
// `--strict-types` accepts the lambda and no alias inside a generated predicate needs expanding.
func xaRefElLam(etype any, rtab any, tnames any, tpset any, ctx any) any {
	if (etype == nil) {
		return nil
	} else {
		r := xaRefTypePred(etype, xaRefElVar(), rtab, tnames, tpset, ctx)
		if (r == nil) {
			return nil
		} else {
			return []any{alSym("lambda"), []any{[]any{xaRefElVar(), alSym("any")}}, alTail(r)}
		}
	}
}

// Rejects an element refinement inside a unique `!vec` / `!map`: the generated all-elements check would read a
// linear value outside its single owner, so it fails closed rather than dropping the predicate.
func xaRefCtrUniqChk(lk any, lv any, ctx any) any {
	if ((lk == nil) && (lv == nil)) {
		return true
	} else {
		panic(alCat("Type error: refined element type in a unique container is not supported in ", alCat(ctx, "; use (vec T) / (map K V)")))
	}
}

// All-elements predicate over `to` of a container split by `xa-ref-ctr-parts`: a call of the shadow-proof,
// tail-recursive `__xa_ref_all_<kind>` loop the desugaring appends to the unit, or nil when no element (or map
// key) type is refined.
func xaRefCtrPred(parts any, to any, rtab any, tnames any, tpset any, ctx any) any {
	kind := nth(0, parts)
	lk := xaRefElLam(nth(1, parts), rtab, tnames, tpset, ctx)
	lv := xaRefElLam(nth(2, parts), rtab, tnames, tpset, ctx)
	if alEqual(kind, "uniq") {
		_u := xaRefCtrUniqChk(lk, lv, ctx)
		return nil
	} else if ((lk == nil) && (lv == nil)) {
		return nil
	} else if alEqual(kind, "list") {
		return []any{alSym("__xa_ref_all_list"), to, lv}
	} else if alEqual(kind, "vec") {
		return []any{alSym("__xa_ref_all_vec"), to, lv, 0, []any{alSym("__xa_b_len"), to}}
	} else if alEqual(kind, "pvec") {
		return []any{alSym("__xa_ref_all_pvec"), to, lv}
	} else {
		return []any{alSym("__xa_ref_all_map"), to, []any{alSym("__xa_b_map-keys"), to}, lk, lv}
	}
}

// `(base . pred)` of a container annotation with a refined element type, the base keeping its spelling with inline
// element refinements stripped (`xa-rec-strip-ref`); nil when nothing inside is refined.
func xaRefCtrTypePred(rawt any, to any, rtab any, tnames any, tpset any, ctx any) any {
	parts := xaRefCtrParts(rawt, tnames)
	if (parts == nil) {
		return nil
	} else {
		p := xaRefCtrPred(parts, to, rtab, tnames, tpset, ctx)
		if (p == nil) {
			return nil
		} else {
			return alCons(xaRecStripRef(rawt, tnames, tpset), p)
		}
	}
}

// `(Name . pred)` for an alias name of the container-alias table (`Ports` from `(type Ports (vec Port))`, a chained
// `(type MorePorts Ports)`, a nullable `(type OptPorts (? (vec Port)))`), or nil. The table is pruned acyclic, so
// the recursion through `xa-ref-type-pred` is finite.
func xaRefCtrAliasPred(rawt any, to any, rtab any, tnames any, tpset any, ctx any) any {
	tgt := xaSbGetVal(xaRefLow(rawt), xaSbGetVal(" ?ctralias", rtab))
	if (tgt == nil) {
		return nil
	} else {
		r := xaRefTypePred(tgt, to, rtab, tnames, tpset, ctx)
		if (r == nil) {
			return nil
		} else {
			return alCons(rawt, alTail(r))
		}
	}
}

// Final non-alias target of a container-alias chain from `t0` (following alias names and peeling `(? ...)`),
// bounded by 32 hops; `t0` itself when it is no alias.
func xaRefCtabFinal(t0 any, rtab any, n any) any {
	t1 := alHead(xaRefUnwrapOpt(t0, 0))
	if (symbolp(t1) && (!(t1 == nil)) && (n < 32)) {
		tgt := xaSbGetVal(xaRefLow(t1), xaSbGetVal(" ?ctralias", rtab))
		if (tgt == nil) {
			return t1
		} else {
			return xaRefCtabFinal(tgt, rtab, (n + 1))
		}
	} else {
		return t1
	}
}

// Strips inline element refinements out of a container annotation (`(vec (i64 p (> p 0)))` -> `(vec i64)`) at
// any depth, through `xa-rec-strip-ref` so records nested in elements and containers nested in record fields agree.
func xaRefCtrStrip(rawt any, tnames any, tpset any) any {
	return alCons(alHead(rawt), xaRefCtrStripItems(alTail(rawt), tnames, tpset, nil))
}

// Strips each type argument of a container annotation.
func xaRefCtrStripItems(xs any, tnames any, tpset any, acc any) any {
	if (pairp(xs) == nil) {
		return reverse(acc)
	} else {
		return xaRefCtrStripItems(
			alTail(xs),
			tnames,
			tpset,
			alCons(xaRecStripRef(alHead(xs), tnames, tpset), acc),
		)
	}
}

// True when a type nests a list of 3+ items inside a container element position (also under `(? ...)` and
// record fields), the shallow signal that an inline element refinement may be present.
func xaRefCtrScanP(typ any) any {
	return xaRefCtrScanLoop([]any{alCons(typ, nil)}, 0)
}

// Worklist worker of `xa-ref-ctr-scan-p`; each item is `(type . inside-element-p)`.
func xaRefCtrScanLoop(stk any, n any) any {
	if ((stk == nil) || (n > 4096)) {
		return nil
	} else {
		x := alHead(alHead(stk))
		inel := alTail(alHead(stk))
		rem := alTail(stk)
		parts := xaRefCtrParts(x, nil)
		if (!(parts == nil)) {
			return xaRefCtrScanLoop(
				alCons(alCons(nth(2, parts), true), alCons(alCons(nth(1, parts), true), rem)),
				(n + 1),
			)
		} else if (alAnd(pairp(x), func() any { return xaProperListP(x) }) == nil) {
			return xaRefCtrScanLoop(rem, (n + 1))
		} else if (alEqual(xaListLen(x), 2) && alTruthy(xaRecSymIsP(alHead(x), "?"))) {
			return xaRefCtrScanLoop(alCons(alCons(nth(1, x), inel), rem), (n + 1))
		} else if alTruthy(xaRecTypeP(x)) {
			return xaRefCtrScanLoop(xaRefCtrScanRec(alTail(x), rem), (n + 1))
		} else if (alTruthy(inel) && alTruthy(xaRefSpecMaybeP(x))) {
			return true
		} else {
			return xaRefCtrScanLoop(rem, (n + 1))
		}
	}
}

// Pushes the field types of a record's items onto the container scan worklist (not as element positions).
func xaRefCtrScanRec(items any, stk any) any {
	if (pairp(items) == nil) {
		return stk
	} else if (pairp(alHead(items)) &&
		alTruthy(xaProperListP(alHead(items))) &&
		(xaListLen(alHead(items)) >= 2)) {
		return xaRefCtrScanRec(alTail(items), alCons(alCons(alHead(reverse(alHead(items))), nil), stk))
	} else {
		return xaRefCtrScanRec(alTail(items), stk)
	}
}

// Collects, as a lookup set, every generated `__xa_ref_all_<kind>` loop name the worklist `stk` of rewritten forms
// mentions outside quoted data.
func xaRefCtrUsed(stk any, acc any) any {
	if (stk == nil) {
		return acc
	} else if pairp(alHead(stk)) {
		x := alHead(stk)
		if (symbolp(alHead(x)) && alTruthy(xaStrIn(xaRefLow(alHead(x)), "quote", "quasiquote"))) {
			return xaRefCtrUsed(alTail(stk), acc)
		} else {
			return xaRefCtrUsed(alCons(alHead(x), alCons(alTail(x), alTail(stk))), acc)
		}
	} else if (symbolp(alHead(stk)) &&
		(!(alHead(stk) == nil)) &&
		alTruthy(xaRefPrefixP(alStr(alHead(stk)), "__xa_ref_all_"))) {
		return xaRefCtrUsed(alTail(stk), xaAvlPut(alStr(alHead(stk)), true, acc))
	} else {
		return xaRefCtrUsed(alTail(stk), acc)
	}
}

// Generated all-elements loop of one container kind: tail recursive, element reads through the shadow-proof
// `__xa_b_` builtins (a `pvec` through the private stdlib readers `xa-pvec-len` / `xa-pvec-ref`, which no user
// definition may replace, read inside the top-level helper so no local binding can shadow them either), and a map
// checks each key and value test that is present.
func xaRefCtrHelper(nm any) any {
	if alEqual(nm, "__xa_ref_all_list") {
		return []any{
			alSym("def-"),
			alSym("__xa_ref_all_list"),
			[]any{alSym("xs"), alSym("f")},
			[]any{
				alSym("if"),
				[]any{alSym("__xa_b_pairp"), alSym("xs")},
				[]any{
					alSym("if"),
					[]any{alSym("__xa_b_funcall"), alSym("f"), []any{alSym("__xa_b_car"), alSym("xs")}},
					[]any{alSym("__xa_ref_all_list"), []any{alSym("__xa_b_cdr"), alSym("xs")}, alSym("f")},
					nil,
				},
				true,
			},
		}
	} else if alEqual(nm, "__xa_ref_all_vec") {
		return []any{
			alSym("def-"),
			alSym("__xa_ref_all_vec"),
			[]any{alSym("v"), alSym("f"), alSym("i"), alSym("n")},
			[]any{
				alSym("if"),
				[]any{alSym("__xa_b_fx<"), alSym("i"), alSym("n")},
				[]any{
					alSym("if"),
					[]any{alSym("__xa_b_funcall"), alSym("f"), []any{alSym("__xa_b_at"), alSym("v"), alSym("i")}},
					[]any{
						alSym("__xa_ref_all_vec"),
						alSym("v"),
						alSym("f"),
						[]any{alSym("__xa_b_fx+"), alSym("i"), 1},
						alSym("n"),
					},
					nil,
				},
				true,
			},
		}
	} else if alEqual(nm, "__xa_ref_all_pvec") {
		return []any{
			alSym("def-"),
			alSym("__xa_ref_all_pvec"),
			[]any{alSym("v"), alSym("f")},
			[]any{
				alSym("__xa_ref_all_pvec_l"),
				alSym("v"),
				alSym("f"),
				0,
				[]any{alSym("xa-pvec-len"), alSym("v")},
			},
		}
	} else if alEqual(nm, "__xa_ref_all_pvec_l") {
		return []any{
			alSym("def-"),
			alSym("__xa_ref_all_pvec_l"),
			[]any{alSym("v"), alSym("f"), alSym("i"), alSym("n")},
			[]any{
				alSym("if"),
				[]any{alSym("__xa_b_fx<"), alSym("i"), alSym("n")},
				[]any{
					alSym("if"),
					[]any{alSym("__xa_b_funcall"), alSym("f"), []any{alSym("xa-pvec-ref"), alSym("v"), alSym("i")}},
					[]any{
						alSym("__xa_ref_all_pvec_l"),
						alSym("v"),
						alSym("f"),
						[]any{alSym("__xa_b_fx+"), alSym("i"), 1},
						alSym("n"),
					},
					nil,
				},
				true,
			},
		}
	} else {
		return []any{
			alSym("def-"),
			alSym("__xa_ref_all_map"),
			[]any{alSym("m"), alSym("ks"), alSym("kf"), alSym("vf")},
			[]any{
				alSym("if"),
				[]any{alSym("__xa_b_pairp"), alSym("ks")},
				[]any{
					alSym("if"),
					[]any{
						alSym("if"),
						[]any{alSym("__xa_b_null"), alSym("kf")},
						true,
						[]any{alSym("__xa_b_funcall"), alSym("kf"), []any{alSym("__xa_b_car"), alSym("ks")}},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("if"),
							[]any{alSym("__xa_b_null"), alSym("vf")},
							true,
							[]any{
								alSym("__xa_b_funcall"),
								alSym("vf"),
								[]any{alSym("__xa_b_map-get"), alSym("m"), []any{alSym("__xa_b_car"), alSym("ks")}},
							},
						},
						[]any{
							alSym("__xa_ref_all_map"),
							alSym("m"),
							[]any{alSym("__xa_b_cdr"), alSym("ks")},
							alSym("kf"),
							alSym("vf"),
						},
						nil,
					},
					nil,
				},
				true,
			},
		}
	}
}

// True when the unit already defines `nm` at top level (a second desugaring run over its own output).
func xaRefDefinesP(forms any, nm any) any {
	if (forms == nil) {
		return nil
	} else if (pairp(alHead(forms)) &&
		pairp(alTail(alHead(forms))) &&
		symbolp(nth(1, alHead(forms))) &&
		alEqual(alStr(nth(1, alHead(forms))), nm)) {
		return true
	} else {
		return xaRefDefinesP(alTail(forms), nm)
	}
}

// Appends the generated loop of every container kind the rewritten unit references and does not define yet.
func xaRefCtrAddHelpers(forms any) any {
	used := xaRefCtrUsed(forms, nil)
	if (used == nil) {
		return forms
	} else {
		return xaAppendFast(
			forms,
			xaRefCtrHelpersFor(
				[]any{
					"__xa_ref_all_list",
					"__xa_ref_all_vec",
					"__xa_ref_all_pvec",
					"__xa_ref_all_pvec_l",
					"__xa_ref_all_map",
				},
				used,
				forms,
				nil,
			),
		)
	}
}

// Helper definitions for the used, not yet defined loop names of `nms`.
func xaRefCtrHelpersFor(nms any, used any, forms any, acc any) any {
	if (nms == nil) {
		return reverse(acc)
	} else if (((!(xaSbHasP(alHead(nms), used) == nil)) ||
			(alEqual(alHead(nms), "__xa_ref_all_pvec_l") && (!(xaSbHasP("__xa_ref_all_pvec", used) == nil)))) &&
		(xaRefDefinesP(forms, alHead(nms)) == nil)) {
		return xaRefCtrHelpersFor(alTail(nms), used, forms, alCons(xaRefCtrHelper(alHead(nms)), acc))
	} else {
		return xaRefCtrHelpersFor(alTail(nms), used, forms, acc)
	}
}

// Value variable of a generated write check; reserved, so user code can neither bind nor capture it.
func xaRefWrVar() any {
	return alSym("__xa_rv")
}

// Container parts `(kind key-type elem-type)` a declared binder type denotes, peeling `(? ...)` and following
// container-alias chains; nil when the type is no container.
func xaRefWrParts(rawt any, rtab any, tnames any) any {
	return xaRefCtrParts(xaRefCtabFinal(rawt, rtab, 0), tnames)
}

// Name a `let` / `let*` binding, `lambda` parameter or `bind` variable entry introduces (`x`, `(x T)`, `(x init)`,
// `((x T) init)`), with its declared type when the entry carries one: `(name . type-or-nil)`, or nil.
func xaRefWrBnd(b any, letP any) any {
	if (symbolp(b) && (!(b == nil))) {
		return alCons(b, nil)
	} else if (pairp(b) == nil) {
		return nil
	} else if (pairp(alHead(b)) && symbolp(alHead(alHead(b))) && pairp(alTail(alHead(b)))) {
		return alCons(alHead(alHead(b)), nth(1, alHead(b)))
	} else if (symbolp(alHead(b)) && alTruthy(letP)) {
		return alCons(alHead(b), nil)
	} else if (symbolp(alHead(b)) && pairp(alTail(b))) {
		return alCons(alHead(b), nth(1, b))
	} else if symbolp(alHead(b)) {
		return alCons(alHead(b), nil)
	} else {
		return nil
	}
}

// Extends the write-check scope with one binder: a typed binder records its declared type, an untyped one
// shadows any outer tracked binder of the same name.
func xaRefWrEnvAdd(env any, nb any) any {
	if ((nb == nil) || (alHead(nb) == nil)) {
		return env
	} else {
		return xaAvlPut(
			xaRefLow(alHead(nb)),
			func() any { if (alTail(nb) == nil) { return " ?sh" }; return alTail(nb) }(),
			env,
		)
	}
}

// Receiver a write or alias names, seen through `(progn ... last)` wrappers: the symbol or the original form.
func xaRefWrRecv(c any) any {
	if (pairp(c) &&
		symbolp(alHead(c)) &&
		alEqual(xaRefLow(alHead(c)), "progn") &&
		pairp(alTail(c)) &&
		alTruthy(xaProperListP(c))) {
		return xaRefWrRecv(alHead(reverse(c)))
	} else {
		return c
	}
}

// One `let` binding `(nm init)` as a scope entry: an untyped binding whose initializer names a tracked binder of
// `oenv` (directly or through `progn`) inherits that binder's declared type, so `(let ((ys xs)) ...)` keeps the
// write check; every other entry goes through `xa-ref-wr-bnd`.
func xaRefWrLetBnd(b any, oenv any) any {
	init := func() any { if (pairp(b) && symbolp(alHead(b)) && pairp(alTail(b)) && (alTail(alTail(b)) == nil)) { return xaRefWrRecv(nth(1, b)) }; return nil }()
	ty := func() any { if (symbolp(init) && (!(init == nil))) { return xaSbGetVal(xaRefLow(init), oenv) }; return nil }()
	if ((ty == nil) || alEqual(ty, " ?sh")) {
		return xaRefWrBnd(b, true)
	} else {
		return alCons(alHead(b), ty)
	}
}

// Extends `env` with every binding of a parallel `let` list, initializers read in the outer scope `oenv`.
func xaRefWrEnvLets(env any, bs any, oenv any) any {
	if (pairp(bs) == nil) {
		return env
	} else {
		return xaRefWrEnvLets(xaRefWrEnvAdd(env, xaRefWrLetBnd(alHead(bs), oenv)), alTail(bs), oenv)
	}
}

// Extends the scope with every entry of a binding or parameter list.
func xaRefWrEnvAdds(env any, bs any, letP any) any {
	if (pairp(bs) == nil) {
		return env
	} else {
		return xaRefWrEnvAdds(xaRefWrEnvAdd(env, xaRefWrBnd(alHead(bs), letP)), alTail(bs), letP)
	}
}

// Shadows every symbol of a pattern (a `match` / `recv-match` clause head or a loop spec): conservative, since
// a pattern binds names in shapes this pass does not model.
func xaRefWrEnvShadow(stk any, env any) any {
	if (stk == nil) {
		return env
	} else if pairp(alHead(stk)) {
		return xaRefWrEnvShadow(alCons(alHead(alHead(stk)), alCons(alTail(alHead(stk)), alTail(stk))), env)
	} else if (symbolp(alHead(stk)) && (!(alHead(stk) == nil))) {
		return xaRefWrEnvShadow(alTail(stk), xaAvlPut(xaRefLow(alHead(stk)), " ?sh", env))
	} else {
		return xaRefWrEnvShadow(alTail(stk), env)
	}
}

// Plan items walking every element of `xs` as an expression under `env` (an improper tail stays verbatim).
func xaRefWrItems(xs any, env any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else if (pairp(xs) == nil) {
		return xaRevPrepend(acc, []any{alCons(alSym("tail"), xs)})
	} else {
		return xaRefWrItems(alTail(xs), env, alCons([]any{alSym("e"), alHead(xs), env}, acc))
	}
}

// Plan items of a parallel `let` binding list: each initializer under the outer scope.
func xaRefWrLetItems(bs any, env any, acc any) any {
	if (bs == nil) {
		return reverse(acc)
	} else if (pairp(bs) == nil) {
		return xaRevPrepend(acc, []any{alCons(alSym("tail"), bs)})
	} else if (pairp(alHead(bs)) && alTruthy(xaProperListP(alHead(bs))) && alEqual(xaListLen(alHead(bs)), 2)) {
		return xaRefWrLetItems(
			alTail(bs),
			env,
			alCons([]any{
				alSym("s"),
				[]any{alCons(alSym("r"), alHead(alHead(bs))), []any{alSym("e"), nth(1, alHead(bs)), env}},
			}, acc),
		)
	} else {
		return xaRefWrLetItems(alTail(bs), env, alCons(alCons(alSym("r"), alHead(bs)), acc))
	}
}

// Plan items of a sequential `let*` binding list: each initializer under the scope its predecessors extend;
// returns `(items . body-env)`.
func xaRefWrLetstarItems(bs any, env any, acc any) any {
	if (bs == nil) {
		return alCons(reverse(acc), env)
	} else if (pairp(bs) == nil) {
		return alCons(xaRevPrepend(acc, []any{alCons(alSym("tail"), bs)}), env)
	} else if (pairp(alHead(bs)) && alTruthy(xaProperListP(alHead(bs))) && alEqual(xaListLen(alHead(bs)), 2)) {
		return xaRefWrLetstarItems(
			alTail(bs),
			xaRefWrEnvAdd(env, xaRefWrLetBnd(alHead(bs), env)),
			alCons([]any{
				alSym("s"),
				[]any{alCons(alSym("r"), alHead(alHead(bs))), []any{alSym("e"), nth(1, alHead(bs)), env}},
			}, acc),
		)
	} else {
		return xaRefWrLetstarItems(
			alTail(bs),
			xaRefWrEnvAdd(env, xaRefWrBnd(alHead(bs), true)),
			alCons(alCons(alSym("r"), alHead(bs)), acc),
		)
	}
}

// Plan items of `match` / `case` / `recv-match` clauses: a clause head stays verbatim and its body is walked,
// under a scope where every pattern symbol is shadowed when `pat-p`.
func xaRefWrClauseItems(cls any, env any, patP any, acc any) any {
	if (cls == nil) {
		return reverse(acc)
	} else if (pairp(cls) == nil) {
		return xaRevPrepend(acc, []any{alCons(alSym("tail"), cls)})
	} else if (pairp(alHead(cls)) && alTruthy(xaProperListP(alHead(cls)))) {
		cenv := func() any { if alTruthy(patP) { return xaRefWrEnvShadow([]any{alHead(alHead(cls))}, env) }; return env }()
		return xaRefWrClauseItems(
			alTail(cls),
			env,
			patP,
			alCons([]any{
				alSym("s"),
				alCons(alCons(alSym("r"), alHead(alHead(cls))), xaRefWrItems(alTail(alHead(cls)), cenv, nil)),
			}, acc),
		)
	} else {
		return xaRefWrClauseItems(alTail(cls), env, patP, alCons(alCons(alSym("r"), alHead(cls)), acc))
	}
}

// Plan items of `cond` clauses: every element of a clause (test and body) is walked as an expression, but the
// clause list itself is never a call, so `(cond (vec-set xs 0 0) ...)` is not mistaken for a write.
func xaRefWrCondItems(cls any, env any, acc any) any {
	if (cls == nil) {
		return reverse(acc)
	} else if (pairp(cls) == nil) {
		return xaRevPrepend(acc, []any{alCons(alSym("tail"), cls)})
	} else if pairp(alHead(cls)) {
		return xaRefWrCondItems(
			alTail(cls),
			env,
			alCons([]any{alSym("s"), xaRefWrItems(alHead(cls), env, nil)}, acc),
		)
	} else {
		return xaRefWrCondItems(alTail(cls), env, alCons(alCons(alSym("r"), alHead(cls)), acc))
	}
}

// Plan items of a `lambda`: parameters and an optional `-> T` stay verbatim, the body is walked under the
// parameters' scope (a typed refined-container parameter is tracked).
func xaRefWrLamItems(x any, env any) any {
	benv := xaRefWrEnvAdds(env, nth(1, x), nil)
	rest := alTail(alTail(x))
	arrow := (pairp(rest) &&
		symbolp(alHead(rest)) &&
		alEqual(xaRefLow(alHead(rest)), "->") &&
		pairp(alTail(rest)))
	return alCons(alCons(alSym("r"), alHead(x)), alCons(alCons(alSym("r"), nth(1, x)), func() any { if alTruthy(arrow) { return alCons(alCons(alSym("r"), alHead(rest)), alCons(alCons(alSym("r"), nth(1, rest)), xaRefWrItems(alTail(alTail(rest)), benv, nil))) }; return xaRefWrItems(rest, benv, nil) }()))
}

// Plan of the binding forms (`let`, `let*`, `par-let`, `lambda`, `bind`, `mv-let`) for the write-check walk.
func xaRefWrPlanBind(x any, hs any, env any) any {
	if alEqual(hs, "lambda") {
		return xaRefWrLamItems(x, env)
	} else if alTruthy(xaStrIn(hs, "let", "par-let")) {
		return alCons(alCons(alSym("r"), alHead(x)), alCons([]any{alSym("s"), xaRefWrLetItems(nth(1, x), env, nil)}, xaRefWrItems(alTail(alTail(x)), xaRefWrEnvLets(env, nth(1, x), env), nil)))
	} else if alEqual(hs, "let*") {
		r := xaRefWrLetstarItems(nth(1, x), env, nil)
		return alCons(alCons(alSym("r"), alHead(x)), alCons([]any{alSym("s"), alHead(r)}, xaRefWrItems(alTail(alTail(x)), alTail(r), nil)))
	} else {
		return alCons(alCons(alSym("r"), alHead(x)), alCons(alCons(alSym("r"), nth(1, x)), alCons([]any{alSym("e"), nth(2, x), env}, xaRefWrItems(alTail(alTail(alTail(x))), xaRefWrEnvAdds(env, nth(1, x), nil), nil))))
	}
}

// Plan items of one pair node: how each element is rebuilt (`r` verbatim, `e` walked under a scope, `s` a nested
// list of items, `tail` an improper tail). Quoted data is never walked; binding forms extend the scope.
func xaRefWrPlan(x any, env any) any {
	hs := func() any { if symbolp(alHead(x)) { return xaRefLow(alHead(x)) }; return "" }()
	if (xaProperListP(x) == nil) {
		return xaRefWrItems(x, env, nil)
	} else if alTruthy(xaStrIn(hs, "quote", "quasiquote")) {
		return nil
	} else if (alTruthy(xaStrIn(hs, "let", "let*", "par-let", "lambda")) &&
		pairp(alTail(x)) &&
		pairp(alTail(alTail(x)))) {
		return xaRefWrPlanBind(x, hs, env)
	} else if (alTruthy(xaStrIn(hs, "bind", "mv-let")) && (xaListLen(x) >= 3)) {
		return xaRefWrPlanBind(x, hs, env)
	} else if (alTruthy(xaStrIn(hs, "match", "case")) && pairp(alTail(x))) {
		return alCons(alCons(alSym("r"), alHead(x)), alCons([]any{alSym("e"), nth(1, x), env}, xaRefWrClauseItems(alTail(alTail(x)), env, alEqual(hs, "match"), nil)))
	} else if alEqual(hs, "recv-match") {
		return alCons(alCons(alSym("r"), alHead(x)), xaRefWrClauseItems(alTail(x), env, true, nil))
	} else if alEqual(hs, "cond") {
		return alCons(alCons(alSym("r"), alHead(x)), xaRefWrCondItems(alTail(x), env, nil))
	} else if (alTruthy(xaStrIn(hs, "for", "dolist", "dotimes", "do")) && pairp(alTail(x))) {
		benv := xaRefWrEnvShadow([]any{nth(1, x)}, env)
		return alCons(alCons(alSym("r"), alHead(x)), alCons(alCons(alSym("r"), nth(1, x)), xaRefWrItems(alTail(alTail(x)), benv, nil)))
	} else {
		return xaRefWrItems(x, env, nil)
	}
}

// Wraps a written element `expr` in the `__xa_contract_check` marker testing it against `etype` (lowered to an
// active check under `--check-contracts`, to `expr` itself otherwise); unchanged when `etype` is unrefined.
func xaRefWrWrap(expr any, etype any, cx any, hs any, nm any) any {
	p := func() any { if (etype == nil) { return nil }; return xaRefTypePred(etype, xaRefWrVar(), nth(0, cx), nth(1, cx), nth(2, cx), nth(3, cx)) }()
	if (p == nil) {
		return expr
	} else {
		return []any{
			alSym("__xa_contract_check"),
			expr,
			xaRefWrVar(),
			alTail(p),
			alCat("Contract violation: ", alCat(hs, alCat(" element written into ", alCat(alStr(nm), " failed refinement check")))),
		}
	}
}

// Rewrites one rebuilt write `(vec-set c i v)`, `(put c k v)`, `(map-put m k v)`, `(pvec-set c i v)`,
// `(pvec-push c v)` or `(map-merge m other)`, also called through `(funcall vec-set ...)`, whose container is a
// binder in scope with a refined-element container type, so the written key and element are checked; every other
// node is returned unchanged. A write through any other receiver expression is checked at the next refined boundary.
func xaRefWrFix(node any, env any, cx any) any {
	hs := func() any { if (pairp(node) && symbolp(alHead(node))) { return xaRefLow(alHead(node)) }; return "" }()
	if (alEqual(hs, "funcall") &&
		pairp(alTail(node)) &&
		symbolp(nth(1, node)) &&
		(!(nth(1, node) == nil)) &&
		(xaSbGetVal("funcall", env) == nil)) {
		return alCons(alHead(node), xaRefWrFixDirect(alTail(node), env, cx))
	} else {
		return xaRefWrFixDirect(node, env, cx)
	}
}

// `xa-ref-wr-fix` of a direct call node (also the callee-and-arguments tail of `(funcall vec-set ...)`): the
// container is a refined binder in scope, named directly or through `progn` (and an untyped `let` alias of one,
// see `xa-ref-wr-let-bnd`). `(map-merge m other)` into a refined map checks every key and value of `other`.
func xaRefWrFixDirect(node any, env any, cx any) any {
	hs := func() any { if (pairp(node) && symbolp(alHead(node))) { return xaRefLow(alHead(node)) }; return "" }()
	n := func() any { if alTruthy(xaStrIn(hs, "vec-set", "put", "map-put", "pvec-set", "pvec-push", "map-merge")) { return xaListLen(node) }; return 0 }()
	c := func() any { if (n > 2) { return nth(1, node) }; return nil }()
	rc := xaRefWrRecv(c)
	ty := func() any { if (symbolp(rc) && (!(rc == nil)) && (xaSbGetVal(hs, env) == nil)) { return xaSbGetVal(xaRefLow(rc), env) }; return nil }()
	parts := func() any { if ((ty == nil) || alEqual(ty, " ?sh")) { return nil }; return xaRefWrParts(ty, nth(0, cx), nth(1, cx)) }()
	kind := func() any { if (parts == nil) { return "" }; return nth(0, parts) }()
	if (alEqual(n, 4) && alEqual(kind, "vec") && alTruthy(xaStrIn(hs, "vec-set", "put"))) {
		return []any{alHead(node), c, nth(2, node), xaRefWrWrap(nth(3, node), nth(2, parts), cx, hs, rc)}
	} else if (alEqual(n, 4) && alEqual(kind, "map") && alTruthy(xaStrIn(hs, "put", "map-put"))) {
		return []any{
			alHead(node),
			c,
			xaRefWrWrap(nth(2, node), nth(1, parts), cx, hs, rc),
			xaRefWrWrap(nth(3, node), nth(2, parts), cx, hs, rc),
		}
	} else if (alEqual(n, 4) && alEqual(kind, "pvec") && alEqual(hs, "pvec-set")) {
		return []any{alHead(node), c, nth(2, node), xaRefWrWrap(nth(3, node), nth(2, parts), cx, hs, rc)}
	} else if (alEqual(n, 3) && alEqual(kind, "pvec") && alEqual(hs, "pvec-push")) {
		return []any{alHead(node), c, xaRefWrWrap(nth(2, node), nth(2, parts), cx, hs, rc)}
	} else if (alEqual(n, 3) && alEqual(kind, "map") && alEqual(hs, "map-merge")) {
		return []any{alHead(node), c, xaRefWrWrapAll(nth(2, node), parts, cx, hs, rc)}
	} else {
		return node
	}
}

// Wraps a whole merged-in map `expr` in a `__xa_contract_check` of the refined map's all-entries predicate.
func xaRefWrWrapAll(expr any, parts any, cx any, hs any, nm any) any {
	p := xaRefCtrPred(parts, xaRefWrVar(), nth(0, cx), nth(1, cx), nth(2, cx), nth(3, cx))
	if (p == nil) {
		return expr
	} else {
		return []any{
			alSym("__xa_contract_check"),
			expr,
			xaRefWrVar(),
			p,
			alCat("Contract violation: ", alCat(hs, alCat(" entries merged into ", alCat(alStr(nm), " failed refinement check")))),
		}
	}
}

// Starts walking expression `x` under scope `env`: a leaf or quoted datum is a finished value, a pair pushes a
// node frame `(n items acc env tail)` holding its rebuild plan.
func xaRefWrEval(x any, env any, cx any, kstk any) any {
	if (pairp(x) == nil) {
		return xaRefWrCont(x, cx, kstk)
	} else if (symbolp(alHead(x)) && alTruthy(xaStrIn(xaRefLow(alHead(x)), "quote", "quasiquote"))) {
		return xaRefWrCont(x, cx, kstk)
	} else {
		return xaRefWrStep(cx, alCons([]any{alSym("n"), xaRefWrPlan(x, env), nil, env, nil}, kstk))
	}
}

// Advances the top frame by one plan item; a finished node frame is rebuilt and passed through
// `xa-ref-wr-fix`, a finished nested list frame is rebuilt as is.
func xaRefWrStep(cx any, kstk any) any {
	fr := alHead(kstk)
	items := nth(1, fr)
	acc := nth(2, fr)
	rem := alTail(kstk)
	if (items == nil) {
		v := xaRevPrepend(acc, nth(4, fr))
		return xaRefWrCont(
			func() any { if alEq(alHead(fr), alSym("n")) { return xaRefWrFix(v, nth(3, fr), cx) }; return v }(),
			cx,
			rem,
		)
	} else {
		it := alHead(items)
		nfr := []any{alHead(fr), alTail(items), acc, nth(3, fr), nth(4, fr)}
		if alEq(alHead(it), alSym("r")) {
			return xaRefWrStep(
				cx,
				alCons([]any{alHead(fr), alTail(items), alCons(alTail(it), acc), nth(3, fr), nth(4, fr)}, rem),
			)
		} else if alEq(alHead(it), alSym("tail")) {
			return xaRefWrStep(cx, alCons([]any{alHead(fr), alTail(items), acc, nth(3, fr), alTail(it)}, rem))
		} else if alEq(alHead(it), alSym("s")) {
			return xaRefWrStep(cx, alCons([]any{alSym("s"), nth(1, it), nil, nil, nil}, alCons(nfr, rem)))
		} else {
			return xaRefWrEval(nth(1, it), nth(2, it), cx, alCons(nfr, rem))
		}
	}
}

// Hands a finished value to the frame below it (or returns it when the stack is empty).
func xaRefWrCont(v any, cx any, kstk any) any {
	if (kstk == nil) {
		return v
	} else {
		fr := alHead(kstk)
		return xaRefWrStep(
			cx,
			alCons([]any{alHead(fr), nth(1, fr), alCons(v, nth(2, fr)), nth(3, fr), nth(4, fr)}, alTail(kstk)),
		)
	}
}

// True when a definition's parameters declare a container type, the cheap gate for the write-check walk.
func xaRefWrAnyCtrP(ps any, rtab any, tnames any) any {
	if (pairp(ps) == nil) {
		return nil
	} else if (pairp(alHead(ps)) &&
		pairp(alTail(alHead(ps))) &&
		(!(xaRefWrParts(nth(1, alHead(ps)), rtab, tnames) == nil))) {
		return true
	} else {
		return xaRefWrAnyCtrP(alTail(ps), rtab, tnames)
	}
}

// True when a body mentions a lambda or typed binder that may declare a container (a cheap textual gate: any
// `lambda`, `let`, `let*`, `par-let`, `bind` or `mv-let` head outside quoted data).
func xaRefWrBindersP(stk any, n any) any {
	if ((stk == nil) || (n > 200000)) {
		return (n > 200000)
	} else if pairp(alHead(stk)) {
		x := alHead(stk)
		if (symbolp(alHead(x)) && alTruthy(xaStrIn(xaRefLow(alHead(x)), "quote", "quasiquote"))) {
			return xaRefWrBindersP(alTail(stk), (n + 1))
		} else if (symbolp(alHead(x)) &&
			alTruthy(xaStrIn(xaRefLow(alHead(x)), "lambda", "let", "let*", "par-let", "bind", "mv-let"))) {
			return true
		} else {
			return xaRefWrBindersP(alCons(alHead(x), alCons(alTail(x), alTail(stk))), (n + 1))
		}
	} else {
		return xaRefWrBindersP(alTail(stk), (n + 1))
	}
}

// Write-check walk of one definition body (a list of forms) under the scope of its raw parameter list `ps`.
func xaRefWrBody(body any, ps any, rtab any, tnames any, tpset any, ctx any) any {
	if ((xaRefWrAnyCtrP(ps, rtab, tnames) == nil) && (xaRefWrBindersP([]any{body}, 0) == nil)) {
		return body
	} else {
		return xaRefWrEval(body, xaRefWrEnvAdds(nil, ps, nil), []any{rtab, tnames, tpset, ctx}, nil)
	}
}

// Node budget of one serialized refinement mark, so a hostile interface record cannot make validation loop.
func xaRefMarkLim() any {
	return 4096
}

// True when the worklist `stk` holds no symbol in the reserved `__xa_` namespace and fits the node budget.
func xaRefMarkCleanP(stk any, n any) any {
	if (stk == nil) {
		return true
	} else if (n > xaRefMarkLim()) {
		return nil
	} else if pairp(alHead(stk)) {
		return xaRefMarkCleanP(alCons(alHead(alHead(stk)), alCons(alTail(alHead(stk)), alTail(stk))), (n + 1))
	} else if (symbolp(alHead(stk)) &&
		(!(alHead(stk) == nil)) &&
		alTruthy(xaRefPrefixP(xaRefLow(alHead(stk)), "__xa_"))) {
		return nil
	} else {
		return xaRefMarkCleanP(alTail(stk), (n + 1))
	}
}

// Fails closed on a malformed refinement mark of foreign alias `nm`.
func xaRefMarkErr(nm any) any {
	panic(alCat("Type error: malformed refinement predicate in __xa_type_meta record for ", nm))
}

// Validates one serialized chain level `(binder pred ...)` of foreign alias `nm` exactly as a local refined alias
// is validated (binder shape, predicate grammar, free variables, and the frontend's internal-op scan).
func xaRefChkLevel(lv any, nm any) any {
	if (alAnd(
		pairp(lv),
		func() any {
			return alAnd(
				xaProperListP(lv),
				func() any {
					return alAnd(
						(xaListLen(lv) >= 2),
						func() any {
							return alAnd(xaRefBinderSymP(alHead(lv)), func() any { return xaRefPredsShapeP(alTail(lv)) })
						},
					)
				},
			)
		},
	) == nil) {
		return xaRefMarkErr(nm)
	} else {
		_fv := xaRefFvChkPreds(alTail(lv), alHead(lv), alCat("type ", nm))
		_fe := xaFeScanFormsOpts(alTail(lv), nil)
		return true
	}
}

// Validates every chain level of a `(refine lv ...)` mark.
func xaRefChkLevels(lvs any, nm any) any {
	if (lvs == nil) {
		return true
	} else if (pairp(lvs) == nil) {
		return xaRefMarkErr(nm)
	} else {
		_l := xaRefChkLevel(alHead(lvs), nm)
		return xaRefChkLevels(alTail(lvs), nm)
	}
}

// Validates slot 5 of a foreign `__xa_type_meta`: `(refine lv ...)` (a refined alias with its base-first chain
// levels) or `(ctr T)` (a container alias whose raw target carries element refinements); returns the mark.
func xaRefChkMark(nm any, mark any) any {
	if (alAnd(
		pairp(mark),
		func() any {
			return alAnd(
				xaProperListP(mark),
				func() any {
					return alAnd(pairp(alTail(mark)), func() any { return xaRefMarkCleanP([]any{mark}, 0) })
				},
			)
		},
	) == nil) {
		return xaRefMarkErr(nm)
	} else if (symbolp(alHead(mark)) && alEqual(xaRefLow(alHead(mark)), "refine")) {
		_c := xaRefChkLevels(alTail(mark), nm)
		return mark
	} else if (symbolp(alHead(mark)) &&
		alEqual(xaRefLow(alHead(mark)), "ctr") &&
		(alTail(alTail(mark)) == nil) &&
		alTruthy(xaRefMarkTopTypeP(nth(1, mark)))) {
		_t := xaRefChkTypeMark([]any{nth(1, mark)}, nm, 0)
		return mark
	} else {
		return xaRefMarkErr(nm)
	}
}

// True for the top of a `(ctr T)` mark: a container, a nullable `(? container)` or `(? Name)`, or a record form.
func xaRefMarkTopTypeP(x any) any {
	uw := xaRefUnwrapOpt(x, 0)
	t0 := alHead(uw)
	return alOr(
		xaRecTypeP(t0),
		func() any {
			return (((alTail(uw) > 0) && symbolp(t0) && (!(t0 == nil)) && (!(alEq(t0, true)))) ||
				((!(xaRefCtrParts(t0, nil) == nil)) && (!(alEqual(alHead(xaRefCtrParts(t0, nil)), "uniq")))))
		},
	)
}

// Validates every type node of a `(ctr T)` mark: names, length indices, containers (never unique), `(? T)`,
// record forms and inline refinement specs, each spec's predicates checked like a `(refine ...)` level.
func xaRefChkTypeMark(stk any, nm any, n any) any {
	if (stk == nil) {
		return true
	} else {
		x := alHead(stk)
		rem := alTail(stk)
		if (n > xaRefMarkLim()) {
			return xaRefMarkErr(nm)
		} else if (symbolp(x) || alTruthy(xaRefLenIdxP(x))) {
			return xaRefChkTypeMark(rem, nm, (n + 1))
		} else if (alAnd(pairp(x), func() any { return xaProperListP(x) }) == nil) {
			return xaRefMarkErr(nm)
		} else if (!(xaRefCtrParts(x, nil) == nil)) {
			if alEqual(alHead(xaRefCtrParts(x, nil)), "uniq") {
				return xaRefMarkErr(nm)
			} else {
				return xaRefChkTypeMark(xaAppendFast(alTail(x), rem), nm, (n + 1))
			}
		} else if (alEqual(xaListLen(x), 2) && alTruthy(xaRecSymIsP(alHead(x), "?"))) {
			return xaRefChkTypeMark(alCons(nth(1, x), rem), nm, (n + 1))
		} else if alTruthy(xaRecTypeP(x)) {
			return xaRefChkTypeMark(xaRecRefScanItems(alTail(x), rem), nm, (n + 1))
		} else if alEqual(xaRefSpecKind(x, nil, nil), 2) {
			_l := xaRefChkLevel(alCons(nth(1, x), alTail(alTail(x))), nm)
			return xaRefChkTypeMark(alCons(alHead(x), rem), nm, (n + 1))
		} else {
			return xaRefMarkErr(nm)
		}
	}
}

// Shallow shape of a slot-5 refinement mark, the interface-reader check (`xa-ta-valid-meta-p`); the full
// validation runs when a unit's refinement pass seeds itself from the record (`xa-ref-chk-mark`).
func xaRefMarkShapeP(mark any) any {
	return alAnd(
		pairp(mark),
		func() any {
			return alAnd(
				xaProperListP(mark),
				func() any {
					return alAnd(
						symbolp(alHead(mark)),
						func() any {
							return alAnd(
								pairp(alTail(mark)),
								func() any {
									return xaStrIn(xaRefLow(alHead(mark)), "refine", "ctr")
								},
							)
						},
					)
				},
			)
		},
	)
}

// Raw foreign alias tables `(alias-table . container-table)` read from the sibling interface metas `ifm`: every
// `__xa_type_meta` maps to `(own-levels . target)` (own levels from a validated `(refine ...)` mark, else nil), and a
// validated `(ctr T)` mark maps the alias to its raw container target.
func xaRefForeignRaw(ifm any, at any, ct any) any {
	if (pairp(ifm) == nil) {
		return alCons(at, ct)
	} else {
		m := alHead(ifm)
		if (pairp(m) &&
			symbolp(alHead(m)) &&
			alEqual(xaRefLow(alHead(m)), "__xa_type_meta") &&
			alTruthy(xaProperListP(m)) &&
			(xaListLen(m) >= 5) &&
			stringp(nth(1, m))) {
			nm := stringDowncase(nth(1, m))
			mark := func() any { if (alEqual(xaListLen(m), 6) && pairp(nth(5, m))) { return xaRefChkMark(nm, nth(5, m)) }; return nil }()
			refp := ((!(mark == nil)) && alEqual(xaRefLow(alHead(mark)), "refine"))
			at1 := xaAvlPut(
				nm,
				alCons(func() any { if alTruthy(refp) { return alTail(mark) }; return nil }(), nth(4, m)),
				at,
			)
			ctgt := func() any {
				if alTruthy(refp) {
					return nil
				} else if (!(mark == nil)) {
					return nth(1, mark)
				} else {
					return xaRefPlainCtrTarget(nth(4, m))
				}
			}()
			return xaRefForeignRaw(
				alTail(ifm),
				at1,
				func() any { if (ctgt == nil) { return ct }; return xaAvlPut(nm, ctgt, ct) }(),
			)
		} else {
			return xaRefForeignRaw(alTail(ifm), at, ct)
		}
	}
}

// Container-alias table target an UNMARKED foreign alias contributes: its target when it is an alias name, a
// nullable, container or record form carrying no inline refinement spec (an interface written before a sibling's
// refined element alias was known keeps that name, so the importer still resolves it); else nil.
func xaRefPlainCtrTarget(tgt any) any {
	if (symbolp(tgt) && (!(tgt == nil)) && (!(alEq(tgt, true)))) {
		return tgt
	} else if ((xaRefMarkTopTypeP(tgt) == nil) ||
		alTruthy(xaRefCtrScanP(tgt)) ||
		alTruthy(xaRecRefScanP(tgt))) {
		return nil
	} else if (xaRefMarkCleanP([]any{tgt}, 0) == nil) {
		return nil
	} else {
		return tgt
	}
}

// Base-first refinement levels of foreign alias `nm`: its own serialized levels after those of the foreign alias
// its target names, followed through plain and refined foreign aliases alike (an interface written before its
// siblings were known keeps a chained base unexpanded); a cycle stops the walk for the alias validator to reject.
func xaRefForeignResolve(nm any, at any, seen any, acc any) any {
	e := xaSbGetVal(nm, at)
	if ((e == nil) || (!(xaSbHasP(nm, seen) == nil))) {
		return acc
	} else {
		acc1 := xaAppendFast(alHead(e), acc)
		tg := alTail(e)
		if (symbolp(tg) && (!(tg == nil))) {
			return xaRefForeignResolve(xaRefLow(tg), at, xaAvlPut(nm, true, seen), acc1)
		} else {
			return acc1
		}
	}
}

// Resolved foreign levels table over every name of the raw alias table, keeping the refined ones.
func xaRefForeignLevels(names any, at any, acc any) any {
	if (names == nil) {
		return acc
	} else {
		lvs := xaRefForeignResolve(alHead(names), at, nil, nil)
		return xaRefForeignLevels(
			alTail(names),
			at,
			func() any { if (lvs == nil) { return acc }; return xaAvlPut(alHead(names), lvs, acc) }(),
		)
	}
}

// Foreign refinement tables `(levels-table . container-table)` seeded from the sibling interface metas `ifm`,
// validating every serialized mark; nil tables when no sibling publishes a refinement.
func xaRefForeignTabs(ifm any, lt any, ct any) any {
	raw := xaRefForeignRaw(ifm, nil, ct)
	at := alHead(raw)
	return alCons(func() any { if (at == nil) { return lt }; return xaRefForeignLevels(xaAvlKeysStk([]any{at}, nil), at, lt) }(), alTail(raw))
}

// Copies every foreign alias's levels into the resolved table unless the unit resolved that name itself.
func xaRefAddForeign(names any, lt any, rtab any) any {
	if (names == nil) {
		return rtab
	} else {
		return xaRefAddForeign(
			alTail(names),
			lt,
			func() any { if (xaSbHasP(alHead(names), rtab) == nil) { return xaAvlPut(alHead(names), xaSbGetVal(alHead(names), lt), rtab) }; return rtab }(),
		)
	}
}

// Foreign container-alias table entries (every non-record target of the foreign table `ct`).
func xaRefForeignCtrAliases(ct any, tnames any) any {
	return xaRefForeignSplit(xaAvlKeysStk([]any{ct}, nil), ct, nil, tnames, nil)
}

// Record alias table seeded with the record-form targets of the foreign table `ct`.
func xaRefForeignRecAliases(ct any, ratab any) any {
	return xaRefForeignSplit(xaAvlKeysStk([]any{ct}, nil), ct, true, nil, ratab)
}

// Worker of the two foreign splits: copies the record-form targets when `rec-p`, every other accepted target
// otherwise, keeping an entry the unit already declares.
func xaRefForeignSplit(names any, ct any, recP any, tnames any, acc any) any {
	if (names == nil) {
		return acc
	} else {
		tg := xaSbGetVal(alHead(names), ct)
		isrec := xaRecTypeP(tg)
		take := alAnd(
			(xaSbHasP(alHead(names), acc) == nil),
			func() any {
				return func() any { if alTruthy(recP) { return isrec }; return alAnd((isrec == nil), func() any { return xaRefTaliasTargetP(tg, tnames) }) }()
			},
		)
		return xaRefForeignSplit(
			alTail(names),
			ct,
			recP,
			tnames,
			func() any { if alTruthy(take) { return xaAvlPut(alHead(names), tg, acc) }; return acc }(),
		)
	}
}

// Builds `(rtab tnames)` for a unit seeded with the foreign tables `ft`: local refined aliases (a local alias whose
// chain reaches a foreign refined alias inherits its levels), foreign refined aliases, record aliases, and local
// plus foreign container aliases.
func xaRefBuildTabs(forms any, ft any) any {
	tnames := xaRefCollectTnames(forms, nil)
	col := xaRefCollectRefs(forms, tnames, nil, nil, nil)
	lt := alHead(ft)
	tab := func() any { if (lt == nil) { return nth(0, col) }; return xaAvlPut(" ?foreign", lt, nth(0, col)) }()
	rtab00 := xaRefResolveAll(nth(2, col), tab, nth(1, col), nil)
	rtab0 := func() any { if (lt == nil) { return rtab00 }; return xaRefAddForeign(xaAvlKeysStk([]any{lt}, nil), lt, rtab00) }()
	ratab := xaRefForeignRecAliases(alTail(ft), xaRecCollectAliases(forms, nil))
	ctab0 := xaRefCollectCtrAliases(forms, tnames, xaRefForeignCtrAliases(alTail(ft), tnames))
	ctab := func() any { if (ctab0 == nil) { return nil }; return xaRefCtrPrune(xaAvlKeysStk([]any{ctab0}, nil), ctab0, nil) }()
	rtab1 := func() any { if (ratab == nil) { return rtab0 }; return xaAvlPut(" ?recalias", ratab, rtab0) }()
	rtab := func() any { if (ctab == nil) { return rtab1 }; return xaAvlPut(" ?ctralias", ctab, rtab1) }()
	_self := xaRefChkNoSelf(nth(2, col), rtab)
	_tfv := xaRefFvChkTypeForms(forms, tnames)
	return []any{rtab, tnames}
}

// Runs the free-variable check over the inline refinement specs nested inside every compound `(type Name T)` target
// (container elements, `(? ...)`, record fields): an alias is expanded at every use site, so such a predicate may
// name only its own binder and functions, exactly like a top-level refined alias.
func xaRefFvChkTypeForms(forms any, tnames any) any {
	if (forms == nil) {
		return true
	} else if (pairp(alHead(forms)) &&
		symbolp(alHead(alHead(forms))) &&
		alEqual(xaRefLow(alHead(alHead(forms))), "type") &&
		alTruthy(xaProperListP(alHead(forms))) &&
		alEqual(xaListLen(alHead(forms)), 3) &&
		pairp(nth(2, alHead(forms))) &&
		(!(alEqual(xaRefSpecKind(nth(2, alHead(forms)), tnames, nil), 2)))) {
		_c := xaRefFvChkType(
			[]any{nth(2, alHead(forms))},
			tnames,
			alCat("type ", alStr(nth(1, alHead(forms)))),
			0,
		)
		return xaRefFvChkTypeForms(alTail(forms), tnames)
	} else {
		return xaRefFvChkTypeForms(alTail(forms), tnames)
	}
}

// Worklist worker of `xa-ref-fv-chk-type-forms` over one target's type nodes, bounded by a node budget.
func xaRefFvChkType(stk any, tnames any, ctx any, n any) any {
	if ((stk == nil) || (n > 4096)) {
		return true
	} else {
		x := alHead(stk)
		rem := alTail(stk)
		if (alAnd(pairp(x), func() any { return xaProperListP(x) }) == nil) {
			return xaRefFvChkType(rem, tnames, ctx, (n + 1))
		} else if (!(xaRefCtrParts(x, tnames) == nil)) {
			return xaRefFvChkType(xaAppendFast(alTail(x), rem), tnames, ctx, (n + 1))
		} else if (alEqual(xaListLen(x), 2) && alTruthy(xaRecSymIsP(alHead(x), "?"))) {
			return xaRefFvChkType(alCons(nth(1, x), rem), tnames, ctx, (n + 1))
		} else if alTruthy(xaRecTypeP(x)) {
			return xaRefFvChkType(xaRecRefScanItems(alTail(x), rem), tnames, ctx, (n + 1))
		} else if alEqual(xaRefSpecKind(x, tnames, nil), 2) {
			_f := xaRefFvChkPreds(alTail(alTail(x)), nth(1, x), ctx)
			return xaRefFvChkType(rem, tnames, ctx, (n + 1))
		} else {
			return xaRefFvChkType(rem, tnames, ctx, (n + 1))
		}
	}
}

// Slot-5 mark the unit publishes for its own alias `nm`: `(refine lv ...)` when it resolves to refinement levels
// (refined, chained, or a plain alias of a refined one), `(ctr T)` with `T` the raw container (or `(? container)`)
// a container-alias chain ends at, or the raw record form of a record alias, when it carries a refinement; else nil.
func xaRefOwnMark(nm any, rtab any, tnames any) any {
	lvs := xaSbGetVal(nm, rtab)
	ctgt := xaSbGetVal(nm, xaSbGetVal(" ?ctralias", rtab))
	cfin := func() any { if (ctgt == nil) { return nil }; return xaRefCtrFinalForm(ctgt, rtab) }()
	rtgt := xaRecRefineTarget(alSym(nm), xaSbGetVal(" ?recalias", rtab))
	if (!(lvs == nil)) {
		return alCons(alSym("refine"), lvs)
	} else if ((!(cfin == nil)) &&
		(!(alEqual(alHead(xaRefCtrParts(alHead(xaRefUnwrapOpt(cfin, 0)), tnames)), "uniq"))) &&
		(!(xaRefTypePred(cfin, alSym("__xa_re"), rtab, tnames, nil, alCat("type ", nm)) == nil))) {
		return []any{alSym("ctr"), cfin}
	} else if ((!(rtgt == nil)) &&
		(!(xaRecRefinePred(
			rtgt,
			alSym("__xa_re"),
			rtab,
			tnames,
			nil,
			alCat("type ", nm),
			xaSbGetVal(" ?recalias", rtab),
		) == nil))) {
		return []any{alSym("ctr"), rtgt}
	} else {
		return nil
	}
}

// Raw form a container-alias chain ends at, keeping one `(? ...)` wrapper when any link is nullable: the container
// form, `(? container)` or `(? Name)` (a nullable refined alias) a `(ctr T)` mark publishes, or nil otherwise.
func xaRefCtrFinalForm(tgt any, rtab any) any {
	fin := xaRefCtabFinal(tgt, rtab, 0)
	opt := xaRefCtabOptP(tgt, rtab, 0)
	if (alTruthy(opt) && symbolp(fin) && (!(fin == nil))) {
		return []any{alSym("?"), fin}
	} else if (xaRefCtrParts(fin, nil) == nil) {
		return nil
	} else if alTruthy(opt) {
		return []any{alSym("?"), fin}
	} else {
		return fin
	}
}

// True when some link of a container-alias chain from `t0` is a nullable `(? ...)`.
func xaRefCtabOptP(t0 any, rtab any, n any) any {
	if (n > 32) {
		return nil
	} else if (alTail(xaRefUnwrapOpt(t0, 0)) > 0) {
		return true
	} else if (symbolp(t0) && (!(t0 == nil))) {
		tgt := xaSbGetVal(xaRefLow(t0), xaSbGetVal(" ?ctralias", rtab))
		if (tgt == nil) {
			return nil
		} else {
			return xaRefCtabOptP(tgt, rtab, (n + 1))
		}
	} else {
		return nil
	}
}

// Marks of the unit's own `(type Name ...)` aliases as a table name -> mark, read from the RAW forms (the
// desugaring rewrites refined aliases into plain ones) under the foreign tables of `ifm`.
func xaRefExportMarks(forms0 any, ifm any) any {
	ft := xaRefForeignTabs(ifm, nil, nil)
	if ((alHead(ft) == nil) &&
		(alTail(ft) == nil) &&
		(xaRefNeedsTopP(forms0) == nil) &&
		(xaRefCollectCtrAliases(forms0, nil, nil) == nil)) {
		return nil
	} else {
		bt := xaRefBuildTabs(forms0, ft)
		return xaRefExportLoop(forms0, nth(0, bt), nth(1, bt), nil)
	}
}

// Worker of `xa-ref-export-marks`.
func xaRefExportLoop(forms any, rtab any, tnames any, acc any) any {
	if (forms == nil) {
		return acc
	} else {
		f := alHead(forms)
		if (pairp(f) &&
			symbolp(alHead(f)) &&
			alEqual(xaRefLow(alHead(f)), "type") &&
			alTruthy(xaProperListP(f)) &&
			alEqual(xaListLen(f), 3)) {
			nm := stringDowncase(nth(0, xaParseTypeHdr(nth(1, f), "Type error")))
			mk := xaRefOwnMark(nm, rtab, tnames)
			return xaRefExportLoop(
				alTail(forms),
				rtab,
				tnames,
				func() any { if (mk == nil) { return acc }; return xaAvlPut(nm, mk, acc) }(),
			)
		} else {
			return xaRefExportLoop(alTail(forms), rtab, tnames, acc)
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
// returning `(params . guards)`. The reserved element binder of a generated element-check lambda is kept as is:
// its predicate is the lambda's whole body already.
func xaRefLamParams(ps any, rtab any, tnames any, pacc any, gacc any) any {
	if (ps == nil) {
		return alCons(reverse(pacc), reverse(gacc))
	} else if (pairp(ps) == nil) {
		return alCons(xaRevPrepend(pacc, ps), reverse(gacc))
	} else if (pairp(alHead(ps)) && alEq(alHead(alHead(ps)), xaRefElVar())) {
		return xaRefLamParams(alTail(ps), rtab, tnames, alCons(alHead(ps), pacc), gacc)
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
// reads, it accepts the two-element `(T pred)` form a `def` return already accepts (`T` a refined alias, a
// container alias or a refined container), so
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
					return (alEqual(xaListLen(rawret), 2) && (!(alHead(rawret) == nil)))
				},
			)
		},
	) == nil) {
		return nil
	} else {
		r2 := xaRefTypePred(alHead(rawret), alSym("__xa_lrr"), rtab, tnames, nil, "lambda")
		if (r2 == nil) {
			return nil
		} else {
			return alCons(alHead(r2), xaRefConj(alTail(r2), xaRefBindPred(nth(1, rawret), alSym("result"), alSym("__xa_lrr"))))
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

// True when `ty` could be a refinement spec `(Base b pred ...)` (never false-negative: matches every form for which
// `xa-ref-spec-kind` returns 1 or 2, while rejecting plain compound types like `(map K V)`, `(pair A B)` and `(fn ...)`).
func xaRefSpecMaybeP(ty any) any {
	return alAnd(
		pairp(ty),
		func() any {
			return alAnd(
				xaProperListP(ty),
				func() any {
					return alAnd(
						(xaListLen(ty) >= 3),
						func() any {
							return alAnd(
								symbolp(alHead(ty)),
								func() any {
									return alAnd(
										(!(alHead(ty) == nil)),
										func() any {
											return alAnd(
												func() any {
													s := xaRefLow(alHead(ty))
													return ((alLen(s) > 0) && (!(alEqual(alAt(s, 0), 33))) && (xaRefParamHeadP(s) == nil))
												}(),
												func() any {
													return xaRefPredsShapeP(alTail(alTail(ty)))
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

// Explicit-stack check: true when any type on `stk` may hold an inline refinement spec (directly, inside `values`,
// `?`, `or`, a record field or a container element). Conservatively returns `t` if the node budget is exceeded.
func xaRefTyRefinedLoop(stk any, n any) any {
	if (stk == nil) {
		return nil
	} else if (n > 4096) {
		return true
	} else {
		ty := alHead(stk)
		rem := alTail(stk)
		if (!(pairp(ty) && alTruthy(xaProperListP(ty)))) {
			return xaRefTyRefinedLoop(rem, (n + 1))
		} else if alTruthy(xaRefSpecMaybeP(ty)) {
			return true
		} else if (symbolp(alHead(ty)) && alTruthy(xaStrIn(xaRefLow(alHead(ty)), "values", "or", "?"))) {
			return xaRefTyRefinedLoop(xaAppendFast(alTail(ty), rem), (n + 1))
		} else if (alTruthy(xaRecRefScanP(ty)) || alTruthy(xaRefCtrScanP(ty))) {
			return true
		} else {
			return xaRefTyRefinedLoop(rem, (n + 1))
		}
	}
}

// True when raw type `ty` may hold an inline refinement spec at any depth.
func xaRefTyRefinedP(ty any) any {
	return alAnd(pairp(ty), func() any { return xaRefTyRefinedLoop([]any{ty}, 0) })
}

// True when any binder spec of `ps` nests an inline refinement spec, the shallow signal that makes a unit
// without refined aliases still need the pass.
func xaRefBindersRefinedP(ps any) any {
	if (pairp(ps) == nil) {
		return nil
	} else if (pairp(alHead(ps)) &&
		pairp(alTail(alHead(ps))) &&
		alTruthy(xaRefTyRefinedP(nth(1, alHead(ps))))) {
		return true
	} else {
		return xaRefBindersRefinedP(alTail(ps))
	}
}

// True when a `lambda` parameter list carries refinement syntax: a nested inline spec on a binder type or an
// inline predicate written directly on the binder (`(x Port (> x 1023))`, `(x i64 strict)`).
func xaRefLamBindersNeedP(ps any) any {
	if (pairp(ps) == nil) {
		return nil
	} else if (pairp(alHead(ps)) &&
		alTruthy(xaProperListP(alHead(ps))) &&
		alEqual(xaListLen(alHead(ps)), 3) &&
		symbolp(alHead(alHead(ps)))) {
		return true
	} else if alTruthy(xaRefBindersRefinedP([]any{alHead(ps)})) {
		return true
	} else {
		return xaRefLamBindersNeedP(alTail(ps))
	}
}

// Shape view of a `lambda` parameter list for the pre-macro check: an inline predicate written directly on a
// binder (`(x T pred)`) is dropped so the binder is checked like `(x T)`; the refinement pass rewrites the
// predicate into the lambda's always-on entry check later. Every other entry, and an improper tail, is kept.
func xaRefLamStripPreds(ps any) any {
	return xaRefLamStripLoop(ps, nil)
}

// Worker of `xa-ref-lam-strip-preds`.
func xaRefLamStripLoop(ps any, acc any) any {
	if (ps == nil) {
		return reverse(acc)
	} else if (pairp(ps) == nil) {
		return xaRevPrepend(acc, ps)
	} else if (pairp(alHead(ps)) &&
		alTruthy(xaProperListP(alHead(ps))) &&
		alEqual(xaListLen(alHead(ps)), 3) &&
		symbolp(alHead(alHead(ps)))) {
		return xaRefLamStripLoop(alTail(ps), alCons([]any{alHead(alHead(ps)), nth(1, alHead(ps))}, acc))
	} else {
		return xaRefLamStripLoop(alTail(ps), alCons(alHead(ps), acc))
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
	return alAnd(nth(0, sig), func() any { return xaRefTyRefinedP(nth(1, sig)) })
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
				alTruthy(xaRefTyRefinedP(nth(2, f)))) {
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

// True when a `let` / `let*` / `par-let` binding list has a typed binder `((x T) init)` whose type nests an inline
// refinement spec (directly, in a record field or in a container element).
func xaRefLetBndsRefinedP(bs any) any {
	if (pairp(bs) == nil) {
		return nil
	} else if (pairp(alHead(bs)) &&
		alTruthy(xaProperListP(alHead(bs))) &&
		alEqual(xaListLen(alHead(bs)), 2) &&
		pairp(alHead(alHead(bs))) &&
		symbolp(alHead(alHead(alHead(bs)))) &&
		alTruthy(xaRefBindersRefinedP([]any{alHead(alHead(bs))}))) {
		return true
	} else {
		return xaRefLetBndsRefinedP(alTail(bs))
	}
}

// True when string `s` contains an ASCII uppercase letter from index `i` onward.
func xaRefHasUpperP(s any, i any, n any) any {
	if (i >= n) {
		return nil
	} else if alTruthy(func() any {
		c := alAt(s, i)
		return ((c >= 65) && (c <= 90))
	}()) {
		return true
	} else {
		return xaRefHasUpperP(s, alWrap((i + 1)), n)
	}
}

// Classifies a form head symbol for `xa-ref-lam-refined-p` without allocating on common lowercase symbols:
// 1 quote/quasiquote, 2 lambda, 3 let/let*/par-let, 4 bind/mv-let, 0 other.
func xaRefLamHeadKind(c any) any {
	if ((c == nil) || (!symbolp(c))) {
		return 0
	} else if (alEq(c, alSym("quote")) || alEq(c, alSym("quasiquote"))) {
		return 1
	} else if alEq(c, alSym("lambda")) {
		return 2
	} else if (alEq(c, alSym("let")) || alEq(c, alSym("let*")) || alEq(c, alSym("par-let"))) {
		return 3
	} else if (alEq(c, alSym("bind")) || alEq(c, alSym("mv-let"))) {
		return 4
	} else {
		s := alStr(c)
		n := alLen(s)
		if ((n >= 3) && (n <= 10) && alTruthy(xaRefHasUpperP(s, 0, n))) {
			hs := stringDowncase(s)
			if alTruthy(xaStrIn(hs, "quote", "quasiquote")) {
				return 1
			} else if alEqual(hs, "lambda") {
				return 2
			} else if alTruthy(xaStrIn(hs, "let", "let*", "par-let")) {
				return 3
			} else if alTruthy(xaStrIn(hs, "bind", "mv-let")) {
				return 4
			} else {
				return 0
			}
		} else {
			return 0
		}
	}
}

// Pushes every compound element (and improper pair tail) of list spine `xs` onto `rem`, never treating spine tails
// as form heads.
func xaRefLamPushSpine(xs any, rem any) any {
	if (xs == nil) {
		return rem
	} else if (!pairp(xs)) {
		return rem
	} else if pairp(alHead(xs)) {
		return xaRefLamPushSpine(alTail(xs), alCons(alHead(xs), rem))
	} else {
		return xaRefLamPushSpine(alTail(xs), rem)
	}
}

// True when some `lambda` ANYWHERE in the unit carries an inline refinement, on a parameter or on its `->`
// return, or some typed `let` / `bind` binder carries one. A unit whose top level declares no refined alias, struct, ADT or definition can still write one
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
		hk := xaRefLamHeadKind(alHead(x))
		if (hk == 1) {
			return xaRefLamRefinedP(rem)
		} else if ((hk == 2) &&
			pairp(alTail(x)) &&
			pairp(alTail(alTail(x))) &&
			alTruthy(xaRefLamPlistP(nth(1, x))) &&
			(alTruthy(xaRefLamBindersNeedP(nth(1, x))) || alTruthy(xaRefRetRefinedP(alTail(alTail(x)))))) {
			return true
		} else if ((hk == 3) &&
			pairp(alTail(x)) &&
			pairp(alTail(alTail(x))) &&
			alTruthy(xaRefLetBndsRefinedP(nth(1, x)))) {
			return true
		} else if ((hk == 4) &&
			pairp(alTail(x)) &&
			pairp(alTail(alTail(x))) &&
			pairp(alTail(alTail(alTail(x)))) &&
			alTruthy(xaRefBindersRefinedP(nth(1, x)))) {
			return true
		} else {
			rem1 := xaRefLamPushSpine(alTail(x), rem)
			return xaRefLamRefinedP(func() any { if pairp(alHead(x)) { return alCons(alHead(x), rem1) }; return rem1 }())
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
	wbody := xaRefWrBody(nth(4, sig), nth(2, f), rtab, tnames, tpset, ctx)
	body := func() any {
		if (alTruthy(isvals) && (!(alTail(vr) == nil))) {
			return xaAppendFast(alTail(vr), wbody)
		} else if alTruthy(refined) {
			return alCons([]any{alSym("ensures"), nth(1, nr)}, wbody)
		} else {
			return wbody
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
	return xaRefDesugarIf(forms, nil)
}

// `xa-ref-desugar` seeded with the sibling interface metas `ifm`, so an alias refined in another compilation unit
// keeps its predicate here; a unit with foreign refinement marks always runs the pass, which also validates them.
func xaRefDesugarIf(forms any, ifm any) any {
	ft := xaRefForeignTabs(ifm, nil, nil)
	if ((alHead(ft) == nil) && (alTail(ft) == nil) && (xaRefNeedsP(forms) == nil)) {
		return forms
	} else {
		bt := xaRefBuildTabs(forms, ft)
		top := xaRefRwTop(forms, nth(0, bt), nth(1, bt), nil)
		return xaMpatRefMark(xaRefCtrAddHelpers(xaRefRwLams(top, nth(0, bt), nth(1, bt), nil)), nth(0, bt))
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

// Fast pre-scan checking whether an expression tree contains any `__xa_contract_assert` or `__xa_contract_check` marker.
func xaRefHasAssertP(stk any) any {
	if (stk == nil) {
		return nil
	} else if (pairp(alHead(stk)) == nil) {
		return xaRefHasAssertP(alTail(stk))
	} else {
		x := alHead(stk)
		rem := alTail(stk)
		hd := alHead(x)
		if (alEq(hd, alSym("quote")) || alEq(hd, alSym("quasiquote"))) {
			return xaRefHasAssertP(rem)
		} else if (alEq(hd, alSym("__xa_contract_assert")) || alEq(hd, alSym("__xa_contract_check"))) {
			return true
		} else if (symbolp(hd) && (!(hd == nil)) && (xaRefLamHeadKind(hd) == 1)) {
			return xaRefHasAssertP(rem)
		} else {
			rem1 := xaRefLamPushSpine(alTail(x), rem)
			return xaRefHasAssertP(func() any { if pairp(hd) { return alCons(hd, rem1) }; return rem1 }())
		}
	}
}

// Explicit-stack post-order walk lowering every `(__xa_contract_assert pred msg)` marker to an active
// `(if pred nil (__xa_contract_fail msg))` check when `check-p` is non-nil, or erasing it to `nil` otherwise, and
// every `__xa_contract_check` write-check marker through `xa-ref-lower-check`.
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
				} else if (symbolp(alHead(node)) &&
					alEqual(alStr(alHead(node)), "__xa_contract_check") &&
					alTruthy(xaProperListP(node)) &&
					alEqual(xaListLen(node), 5)) {
					return xaRefLowerCheck(node, checkP)
				} else {
					return node
				}
			}()
			return xaRefLowerAssertCont(out, checkP, rem)
		}
	}
}

// Lowers one `(__xa_contract_check expr var pred msg)` write-check marker: under `--check-contracts` the value is
// bound once to `var` and returned only when `pred` holds, otherwise the marker erases to `expr` itself.
func xaRefLowerCheck(node any, checkP any) any {
	if alTruthy(checkP) {
		return []any{
			alSym("let"),
			[]any{[]any{nth(2, node), nth(1, node)}},
			[]any{alSym("if"), nth(3, node), nth(2, node), []any{alSym("__xa_contract_fail"), nth(4, node)}},
		}
	} else {
		return nth(1, node)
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

