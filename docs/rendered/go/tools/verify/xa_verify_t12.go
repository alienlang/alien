// [Alien pure view (go) | 114 fns, 0 structs | 0 effectful]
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

// Recognize any one-argument (quote X) form in type position so a non-symbol datum such as '3 or '(a b) is
// diagnosed as a bad singleton symbol type instead of falling through to the generic invalid-type message.
// Wave-T12 resource bounds. A closed symbol union is sorted by insertion and a refinement's predicates each
// become a contract clause, so both are quadratic in the pipeline downstream: cap them so a pathological
// annotation fails closed with a clear message instead of running the verifier out of time.
func xanT12MaxUnionArms() any {
	return 512
}

// Longest chain of refinement aliases that may be closed over, matching the depth cap alien-lean and
// alien-opt already apply to alias chains.
func xanT12MaxRefDepth() any {
	return 32
}

// Most predicates one refinement may declare, each of which becomes its own implicit contract clause.
func xanT12MaxRefPreds() any {
	return 64
}

func xanT12QuotedP(x any) any {
	return alAnd(
		pairp(x),
		func() any {
			return alAnd(
				xanProperListP(x),
				func() any {
					return (alEq(alHead(x), alSym("quote")) && (xanProperListLen(alTail(x)) == 1))
				},
			)
		},
	)
}

// A singleton symbol literal type 'ok: a quoted real symbol with a non-empty name, never nil, t, a list, a
// string or a number, matching the Wave-T12 grammar lock.
func xanT12SymlitP(x any) any {
	return alAnd(
		xanT12QuotedP(x),
		func() any {
			return alAnd(
				xanNameSymP(alHead(alTail(x))),
				func() any {
					return (alLen(alStr(alHead(alTail(x)))) > 0)
				},
			)
		},
	)
}

// Member name of a singleton symbol literal type, case-folded exactly as the reader interns symbols.
func xanT12SymlitName(x any) any {
	return stringDowncase(alStr(alHead(alTail(x))))
}

// True when at least one arm of a union is a quoted form, which switches the union onto the singleton-symbol path.
func xanT12AnyQuotedP(xs any) any {
	if (!pairp(xs)) {
		return nil
	} else if alTruthy(xanT12QuotedP(alHead(xs))) {
		return true
	} else {
		return xanT12AnyQuotedP(alTail(xs))
	}
}

// True when every quoted arm of a union is a well-formed singleton symbol literal; non-quoted arms pass through.
func xanT12QuotedArmsOkP(xs any) any {
	if (!pairp(xs)) {
		return true
	} else if (alTruthy(xanT12QuotedP(alHead(xs))) && (!alTruthy(xanT12SymlitP(alHead(xs))))) {
		return nil
	} else {
		return xanT12QuotedArmsOkP(alTail(xs))
	}
}

// Collect the sorted de-duplicated member names of a type's singleton symbol arms, failing closed on a repeat so
// a union can never silently drop an arm.
func xanT12SymlitNames(xs any, acc any) any {
	if (!pairp(xs)) {
		return alCons(true, acc)
	} else if (xanProperListLen(acc) > xanT12MaxUnionArms()) {
		return alCons(nil, alCat("Singleton symbol union exceeds the ", alStr(xanT12MaxUnionArms()), " arm cap"))
	} else if (!alTruthy(xanT12SymlitP(alHead(xs)))) {
		return xanT12SymlitNames(alTail(xs), acc)
	} else {
		nm := xanT12SymlitName(alHead(xs))
		if alTruthy(member(nm, acc)) {
			return alCons(nil, alCat("Duplicate singleton symbol union arm '", nm, "'"))
		} else {
			return xanT12SymlitNames(alTail(xs), xanInsertStrSorted(nm, acc))
		}
	}
}

// Drop the singleton symbol arms of a union so the pre-existing ordinary member validator sees only ordinary types.
func xanT12DropQuoted(xs any, acc any) any {
	if (!pairp(xs)) {
		return reverse(acc)
	} else {
		return xanT12DropQuoted(
			alTail(xs),
			func() any { if alTruthy(xanT12QuotedP(alHead(xs))) { return acc }; return alCons(alHead(xs), acc) }(),
		)
	}
}

// Gate the singleton symbol arms of a (or ...) type: every quoted arm must be a real symbol literal, the arms
// must be pairwise distinct, and they are only admitted where the caller discharges the membership fact
// (parameter, return, field and alias positions, never nested inside a container).
func xanT12OrSymlitsOkP(xs any, allowSymlit any) any {
	if (!alTruthy(xanT12AnyQuotedP(xs))) {
		return true
	} else {
		return alAnd(
			(!(allowSymlit == nil)),
			func() any {
				return alAnd(
					xanT12QuotedArmsOkP(xs),
					func() any {
						return (!(alHead(xanT12SymlitNames(xs, nil)) == nil))
					},
				)
			},
		)
	}
}

// True for a type expression that is exactly a CLOSED singleton symbol union: 'ok, or an (or ...) whose arms are
// all singleton symbol literals. Only a closed union carries a membership fact and drives case exhaustiveness.
func xanT12ClosedSymsetTypeP(ty any) any {
	if alTruthy(xanT12SymlitP(ty)) {
		return true
	} else if (pairp(ty) &&
		alTruthy(xanProperListP(ty)) &&
		symbolp(alHead(ty)) &&
		alEqual(stringDowncase(alStr(alHead(ty))), "or") &&
		(xanProperListLen(alTail(ty)) >= 2)) {
		return alAnd(
			xanT12QuotedArmsOkP(alTail(ty)),
			func() any {
				return ((xanT12DropQuoted(alTail(ty), nil) == nil) &&
					(!(alHead(xanT12SymlitNames(alTail(ty), nil)) == nil)))
			},
		)
	} else {
		return nil
	}
}

// Sorted de-duplicated member names of a closed singleton symbol type, or nil when the type is not one.
func xanT12ClosedSymsetNames(ty any) any {
	if alTruthy(xanT12SymlitP(ty)) {
		return []any{xanT12SymlitName(ty)}
	} else if alTruthy(xanT12ClosedSymsetTypeP(ty)) {
		r := xanT12SymlitNames(alTail(ty), nil)
		if (alHead(r) == nil) {
			return nil
		} else {
			return alTail(r)
		}
	} else {
		return nil
	}
}

// Build the internal singleton-symbol-union kind from an already sorted de-duplicated member-name list.
func xanT12SymsetKind(names any) any {
	if (names == nil) {
		return nil
	} else {
		return alCons(alSym("symset"), names)
	}
}

// True for a singleton-symbol-union semantic kind: declared `(symset "a" ...)` or inferred/narrowed `(symset-inf "a" ...)`.
func xanT12SymsetKP(k any) any {
	return (pairp(k) &&
		(alEq(alHead(k), alSym("symset")) || alEq(alHead(k), alSym("symset-inf"))) &&
		pairp(alTail(k)) &&
		stringp(alHead(alTail(k))))
}

// True when a singleton-symbol-union kind comes from inference or flow narrowing rather than a declared annotation.
func xanT12SymsetInfP(k any) any {
	return (pairp(k) &&
		alEq(alHead(k), alSym("symset-inf")) &&
		pairp(alTail(k)) &&
		stringp(alHead(alTail(k))))
}

// A singleton-symbol-union value is exactly a symbol at runtime, so every runtime value-shape query views one as
// a plain sym; the closed membership refinement rides on the implicit requires fact, never on the runtime shape.
func xanT12SymView(k any) any {
	if alTruthy(xanT12SymsetKP(k)) {
		return alSym("sym")
	} else {
		return k
	}
}

// Semantic kind of a quoted symbol literal VALUE: an inferred singleton set holding that symbol, so a literal
// flows into a declared singleton or closed-union type while staying open under a catch-all `case`.
func xanT12SymLitKind(qv any) any {
	if alTruthy(xanNameSymP(qv)) {
		return alCons(alSym("symset-inf"), []any{stringDowncase(alStr(qv))})
	} else {
		return alSym("sym")
	}
}

// True when every member of one sorted name list also appears in the other, the only direction along which a
// singleton symbol union flows into another.
func xanT12NamesSubsetP(as any, bs any) any {
	if (as == nil) {
		return true
	} else if alTruthy(member(alHead(as), bs)) {
		return xanT12NamesSubsetP(alTail(as), bs)
	} else {
		return nil
	}
}

// Collect the member names of every symset kind in a flattened union member list, merged and sorted.
func xanT12CollectSymsetNames(ks any, acc any) any {
	if (ks == nil) {
		return acc
	} else if alTruthy(xanT12SymsetKP(alHead(ks))) {
		return xanT12CollectSymsetNames(alTail(ks), xanT12MergeNames(alTail(alHead(ks)), acc))
	} else {
		return xanT12CollectSymsetNames(alTail(ks), acc)
	}
}

// Fold one sorted name list into another, keeping the result sorted and de-duplicated.
func xanT12MergeNames(ns any, acc any) any {
	if (ns == nil) {
		return acc
	} else {
		return xanT12MergeNames(alTail(ns), xanInsertStrSorted(alHead(ns), acc))
	}
}

// Drop every symset member from a flattened union member list, preserving the order of the ordinary members.
func xanT12DropSymsets(ks any, acc any) any {
	if (ks == nil) {
		return reverse(acc)
	} else {
		return xanT12DropSymsets(
			alTail(ks),
			func() any { if alTruthy(xanT12SymsetKP(alHead(ks))) { return acc }; return alCons(alHead(ks), acc) }(),
		)
	}
}

// Merge every singleton-symbol member of a flattened union into ONE symset kind, so a closed union collapses to a
// single symset and a mixed union such as (or 'ok str) keeps exactly one symset member beside its ordinary ones.
func xanT12MergeSymsets(ks any) any {
	names := xanT12CollectSymsetNames(ks, nil)
	if (names == nil) {
		return ks
	} else {
		return alCons(alCons(alSym("symset"), names), xanT12DropSymsets(ks, nil))
	}
}

// Build the eq test one union arm contributes to a subject's membership fact.
func xanT12SymEq(subj any, nm any) any {
	return []any{alSym("eq"), subj, []any{alSym("quote"), alSym(nm)}}
}

// Build the per-arm eq tests of a closed union's membership fact, in sorted member order.
func xanT12SymEqs(subj any, names any, acc any) any {
	if (names == nil) {
		return reverse(acc)
	} else {
		return xanT12SymEqs(subj, alTail(names), alCons(xanT12SymEq(subj, alHead(names)), acc))
	}
}

// Build the membership fact a closed singleton symbol type asserts about a subject term: a single eq test, or the
// disjunction of the eq tests of the union's arms. This is the whole proof content of feature #4.
func xanT12SymsetFact(subj any, names any) any {
	if (names == nil) {
		return nil
	} else if (alTail(names) == nil) {
		return xanT12SymEq(subj, alHead(names))
	} else {
		return alCons(alSym("or"), xanT12SymEqs(subj, names, nil))
	}
}

// Membership fact contributed by one declared type when it is a closed singleton symbol type, else nil.
func xanT12SymsetTypeFact(ty any, subj any) any {
	ns := xanT12ClosedSymsetNames(ty)
	if (ns == nil) {
		return nil
	} else {
		return xanT12SymsetFact(subj, ns)
	}
}

// Collect, in parameter order, the membership facts a pure function's singleton symbol parameter types assume,
// mirroring the literal length index: the entry guard establishes them, so assuming them is sound.
func xanT12SymsetParamFacts(names any, types any, acc any) any {
	if ((names == nil) || (types == nil)) {
		return reverse(acc)
	} else {
		f := xanT12SymsetTypeFact(alHead(types), alHead(names))
		return xanT12SymsetParamFacts(
			alTail(names),
			alTail(types),
			func() any { if (f == nil) { return acc }; return alCons(f, acc) }(),
		)
	}
}

// Build the membership obligation a singleton symbol return type adds, so the result is PROVEN to be a member of
// the declared union rather than assumed.
func xanT12SymsetRetEns(ty any) any {
	f := xanT12SymsetTypeFact(ty, alSym("result"))
	if (f == nil) {
		return nil
	} else {
		return []any{f}
	}
}

// True for a case clause head that is the catch-all marker t or else, which always satisfies coverage.
func xanT12CaseDefaultP(keys any) any {
	return (alEq(keys, alSym("else")) || alEq(keys, true))
}

// Normalize one case clause head into its list of literal key datums, matching the reader's key-list form.
func xanT12CaseKeyList(keys any) any {
	if pairp(keys) {
		return keys
	} else if (keys == nil) {
		return nil
	} else {
		return []any{keys}
	}
}

// True when any clause of a case is the t/else catch-all.
func xanT12CaseHasDefaultP(cls any) any {
	if (!pairp(cls)) {
		return nil
	} else if (pairp(alHead(cls)) && alTruthy(xanT12CaseDefaultP(alHead(alHead(cls))))) {
		return true
	} else {
		return xanT12CaseHasDefaultP(alTail(cls))
	}
}

// Reject every case key that can never match a symbol-kinded scrutinee. A quoted key is the two-element LIST
// (quote s) at runtime (case keys are unevaluated datums), so it never equals a symbol: it is named explicitly so
// the author writes the bare key instead of getting a vacuously unreachable arm.
func xanT12CaseCheckKeys(ks any, names any) any {
	if (!pairp(ks)) {
		return alCons(true, nil)
	} else if alTruthy(xanT12QuotedP(alHead(ks))) {
		return alCons(nil, alCat("Quoted-symbol case key ", alStr(alHead(ks)), " can never match a symbol scrutinee (case keys are literal datums, so it is the list (quote ", alStr(alHead(alTail(alHead(ks)))), ")); write the bare key (", alStr(alHead(alTail(alHead(ks)))), " ...)"))
	} else if (!symbolp(alHead(ks))) {
		return alCons(nil, alCat("Case key ", alStr(alHead(ks)), " can never match a symbol scrutinee"))
	} else if ((!(names == nil)) && (!(alTruthy(member(stringDowncase(alStr(alHead(ks))), names))))) {
		return alCons(nil, alCat("Unreachable case arm: key '", alStr(alHead(ks)), "' is not a member of the closed symbol union of the scrutinee"))
	} else {
		return xanT12CaseCheckKeys(alTail(ks), names)
	}
}

// Validate every non-default clause of a case over a symbol-kinded scrutinee and accumulate the covered members.
func xanT12CaseScanClauses(cls any, names any, cov any) any {
	if (!pairp(cls)) {
		return alCons(true, cov)
	} else {
		cl := alHead(cls)
		if ((!pairp(cl)) || alTruthy(xanT12CaseDefaultP(alHead(cl)))) {
			return xanT12CaseScanClauses(alTail(cls), names, cov)
		} else {
			return xanLetOk(
				(_k(xanT12CaseCheckKeys(xanT12CaseKeyList(alHead(cl)), names)))(),
				xanT12CaseScanClauses(alTail(cls), names, xanT12CaseAddCov(xanT12CaseKeyList(alHead(cl)), cov)),
			)
		}
	}
}

// Record the union members one clause's key list covers.
func xanT12CaseAddCov(ks any, cov any) any {
	if (!pairp(ks)) {
		return cov
	} else {
		return xanT12CaseAddCov(
			alTail(ks),
			func() any { if symbolp(alHead(ks)) { return alCons(stringDowncase(alStr(alHead(ks))), cov) }; return cov }(),
		)
	}
}

// Name the first member of a closed union no arm covers, or nil when the case is exhaustive.
func xanT12CaseMissing(names any, cov any) any {
	if (names == nil) {
		return nil
	} else if alTruthy(member(alHead(names), cov)) {
		return xanT12CaseMissing(alTail(names), cov)
	} else {
		return alHead(names)
	}
}

// Enforce feature #4's case rules on a scrutinee of symbol kind: declared 2+ member unions keep the
// unreachable-arm check even under a `t`/`else` catch-all, while inferred/narrowed unions (`symset-inf`) and
// lone singletons stay open under a catch-all (still rejecting quoted keys and enforcing coverage without one).
func xanT12CaseSymsetCheck(cls any, sk any) any {
	k := xanStripUtd(sk)
	if alTruthy(xanT12SymsetKP(k)) {
		hasdef := xanT12CaseHasDefaultP(cls)
		isopen := alAnd(
			hasdef,
			func() any {
				return alOr(xanT12SymsetInfP(k), func() any { return (!pairp(alTail(alTail(k)))) })
			},
		)
		chkNames := func() any { if alTruthy(isopen) { return nil }; return alTail(k) }()
		return xanLetOk(
			(cv(xanT12CaseScanClauses(cls, chkNames, nil)))(),
			func() any {
				miss := func() any { if alTruthy(hasdef) { return nil }; return xanT12CaseMissing(alTail(k), cv) }()
				if (miss == nil) {
					return alCons(true, nil)
				} else {
					return alCons(nil, alCat("Non-exhaustive case over closed symbol union: no arm covers '", miss, "' and there is no t/else arm"))
				}
			}(),
		)
	} else if alEq(k, alSym("sym")) {
		return xanT12CaseScanClauses(cls, nil, nil)
	} else {
		return alCons(true, nil)
	}
}

// Drop one symbol name from a sorted symset member list, used by false-branch `(eq x 'nm)` narrowing.
func xanT12DropSymName(ms any, nm any, acc any) any {
	if (ms == nil) {
		return reverse(acc)
	} else if alEqual(alHead(ms), nm) {
		return xanT12DropSymName(alTail(ms), nm, acc)
	} else {
		return xanT12DropSymName(alTail(ms), nm, alCons(alHead(ms), acc))
	}
}

// Narrow one symbol-kinded variable binding under `(eq v 'nm)` / `(equal v 'nm)` and branch polarity.
func xanT12NarrowSymKind(k any, nm any, polarity any) any {
	utd := xanUtdP(k)
	bk := xanStripUtd(k)
	isopt := (pairp(bk) && alEq(alHead(bk), alSym("opt")))
	in := func() any { if alTruthy(isopt) { return alTail(bk) }; return bk }()
	if alTruthy(xanT12SymsetKP(in)) {
		ms := alTail(in)
		if alTruthy(polarity) {
			if alTruthy(member(nm, ms)) {
				nk := []any{alSym("symset-inf"), nm}
				if alTruthy(utd) {
					return alCons(alSym("utd"), nk)
				} else {
					return nk
				}
			} else {
				return k
			}
		} else {
			rest := xanT12DropSymName(ms, nm, nil)
			if (rest == nil) {
				return k
			} else {
				nk0 := alCons(alSym("symset-inf"), rest)
				nk1 := func() any { if alTruthy(isopt) { return alCons(alSym("opt"), nk0) }; return nk0 }()
				if alTruthy(utd) {
					return alCons(alSym("utd"), nk1)
				} else {
					return nk1
				}
			}
		}
	} else if (alTruthy(polarity) && alEq(in, alSym("sym"))) {
		nk := []any{alSym("symset-inf"), nm}
		if alTruthy(utd) {
			return alCons(alSym("utd"), nk)
		} else {
			return nk
		}
	} else {
		return k
	}
}

// Narrow a local variable in `(env . state)` pairs through an `(eq v 's)` / `(equal 's v)` test.
func xanT12NarrowSymEqEsts(a any, b any, polarity any, ests any, acc any) any {
	v := func() any {
		if (symbolp(a) && alTruthy(xanT12SymlitP(b))) {
			return a
		} else if (symbolp(b) && alTruthy(xanT12SymlitP(a))) {
			return b
		} else {
			return nil
		}
	}()
	nm := func() any {
		if (symbolp(a) && alTruthy(xanT12SymlitP(b))) {
			return xanT12SymlitName(b)
		} else if (symbolp(b) && alTruthy(xanT12SymlitP(a))) {
			return xanT12SymlitName(a)
		} else {
			return nil
		}
	}()
	if ((v == nil) || (nm == nil)) {
		return ests
	} else {
		return xanT12NarrowSymEqLoop(v, nm, polarity, ests, acc)
	}
}

// Worker rewriting `v`'s kind in each `(env . state)` pair.
func xanT12NarrowSymEqLoop(v any, nm any, polarity any, ests any, acc any) any {
	if (ests == nil) {
		return reverse(acc)
	} else {
		es := alHead(ests)
		env := alHead(es)
		st := alTail(es)
		if (!(alHas(env, v))) {
			return xanT12NarrowSymEqLoop(v, nm, polarity, alTail(ests), alCons(es, acc))
		} else {
			bk := alGet(env, v)
			nk := xanT12NarrowSymKind(alTail(bk), nm, polarity)
			return xanT12NarrowSymEqLoop(
				v,
				nm,
				polarity,
				alTail(ests),
				alCons(alCons(alPut(env, v, alCons(alHead(bk), nk)), st), acc),
			)
		}
	}
}

// Every implicit entry assumption a pure function's parameter types contribute, in declaration order: the
// Wave-T9B literal length indexes first, then the Wave-T12 singleton symbol memberships.
func xanT12ImplicitParamFacts(names any, types any) any {
	return xanAppendFast(xanTylenParamFacts(names, types, nil), xanT12SymsetParamFacts(names, types, nil))
}

// Every implicit return obligation a function's return type contributes, so each is PROVEN, never assumed.
func xanT12ImplicitRetEns(ty any) any {
	return xanAppendFast(xanTylenRetEns(ty), xanT12SymsetRetEns(ty))
}

// Term kinds the kernel compares structurally must never distinguish a closed singleton symbol union from the
// symbol kind it refines: the membership refinement lives in the path hypotheses, never in a term's runtime
// kind, so a symbol literal and a union-typed variable stay congruent.
func xanT12TermKindView(k any) any {
	if alTruthy(xanT12SymsetKP(k)) {
		return alSym("sym")
	} else if (!pairp(k)) {
		return k
	} else {
		return alCons(xanT12TermKindView(alHead(k)), xanT12TermKindView(alTail(k)))
	}
}

// A length slot the verifier admits in a validated type: today's literal index, or a Wave-T12 length VARIABLE
// bound by the enclosing generic def/def- header. A free symbol is rejected, so no length is ever unanchored.
func xanT12TylenSlotP(x any, tpSet any) any {
	return alOr(
		xanTylenLitP(x),
		func() any {
			return alAnd(xanNameSymP(x), func() any { return ((!(tpSet == nil)) && alHas(tpSet, x)) })
		},
	)
}

// Length slot as seen when canonicalizing an ALREADY VALIDATED type into a kind, where the binding scope is no
// longer available: the length never enters the kind, so admitting any bound name here loses nothing.
func xanT12TylenSlotKP(x any) any {
	return alOr(xanTylenLitP(x), func() any { return xanNameSymP(x) })
}

// The top-level length index expression of a length-indexed vector type, or nil when the type carries none.
func xanT12TylenIndex(ty any) any {
	if (!(pairp(ty) && alTruthy(xanProperListP(ty)) && symbolp(alHead(ty)))) {
		return nil
	} else {
		bs := xanUnbangTypeStr(alHead(ty))
		n := xanProperListLen(alTail(ty))
		if (alEqual(bs, "vec") && (n == 2)) {
			return nth(2, ty)
		} else if (alTruthy(xanPackedVecBaseP(bs)) && (n == 1)) {
			return alHead(alTail(ty))
		} else {
			return nil
		}
	}
}

// True when a type's top-level length index is a literal, which keeps today's exact Wave-T9B behaviour and
// today's exact error messages (including the hard float-lane rejection).
func xanT12TylenLiteralIndexP(ty any) any {
	return xanTylenLitP(xanT12TylenIndex(ty))
}

// The length VARIABLE a type's top-level index names, or nil when the index is literal, absent or unbound.
func xanT12TylenVar(ty any, tpSet any) any {
	ix := xanT12TylenIndex(ty)
	if (alTruthy(xanNameSymP(ix)) && (!(tpSet == nil)) && alHas(tpSet, ix)) {
		return ix
	} else {
		return nil
	}
}

// The length builtin modelling a length-indexed type's base, or nil for the unmodelled float lanes.
func xanT12TylenOp(ty any) any {
	if (pairp(ty) && symbolp(alHead(ty))) {
		return xanTylenLenOp(xanUnbangTypeStr(alHead(ty)))
	} else {
		return nil
	}
}

// Drop the top-level length index from a type so the remaining positions can be scanned for ordinary type
// parameter uses; this is how a header symbol used as BOTH a length and an element type is caught.
func xanT12StripLenIndex(ty any) any {
	if (!(pairp(ty) && alTruthy(xanProperListP(ty)) && symbolp(alHead(ty)))) {
		return ty
	} else {
		bs := xanUnbangTypeStr(alHead(ty))
		n := xanProperListLen(alTail(ty))
		if (alEqual(bs, "vec") && (n == 2)) {
			return []any{alHead(ty), alHead(alTail(ty))}
		} else if (alTruthy(xanPackedVecBaseP(bs)) && (n == 1)) {
			return []any{alHead(ty)}
		} else {
			return ty
		}
	}
}

// Collect every bound type parameter a type expression mentions, with an explicit stack so deep types are safe.
func xanT12TvarsLoop(stk any, tps any, acc any) any {
	if (stk == nil) {
		return acc
	} else {
		e := alHead(stk)
		rem := alTail(stk)
		if (symbolp(e) && (!(member(e, tps) == nil))) {
			return xanT12TvarsLoop(rem, tps, alCons(e, acc))
		} else if pairp(e) {
			return xanT12TvarsLoop(alCons(alHead(e), alCons(alTail(e), rem)), tps, acc)
		} else {
			return xanT12TvarsLoop(rem, tps, acc)
		}
	}
}

// Collect the type parameters a signature uses in ordinary (non length-slot) positions.
func xanT12ElemTvars(tys any, tps any, acc any) any {
	if (tys == nil) {
		return acc
	} else {
		return xanT12ElemTvars(
			alTail(tys),
			tps,
			xanT12TvarsLoop([]any{xanT12StripLenIndex(alHead(tys))}, tps, acc),
		)
	}
}

// Name the first header parameter used BOTH as a vector length index and as an ordinary type parameter, which
// the Wave-T12 grammar forbids outright, or nil when the signature is clean.
func xanT12VlenTvarConflict(tys any, tps any, tpSet any) any {
	return xanT12FirstMember(xanT12LenTvars(tys, tpSet, nil), xanT12ElemTvars(tys, tps, nil))
}

// Collect the type parameters a signature uses as top-level vector length indexes.
func xanT12LenTvars(tys any, tpSet any, acc any) any {
	if (tys == nil) {
		return acc
	} else {
		v := xanT12TylenVar(alHead(tys), tpSet)
		return xanT12LenTvars(
			alTail(tys),
			tpSet,
			func() any { if (v == nil) { return acc }; return alCons(v, acc) }(),
		)
	}
}

// First element of one list that also occurs in the other, or nil when the two are disjoint.
func xanT12FirstMember(xs any, ys any) any {
	if (xs == nil) {
		return nil
	} else if (!(member(alHead(xs), ys) == nil)) {
		return alHead(xs)
	} else {
		return xanT12FirstMember(alTail(xs), ys)
	}
}

// Collect, in declaration order, the (name . len-op) pairs of the parameters a length variable indexes on a base
// whose length the verifier models; float lanes are skipped because no fact about them could ever be discharged.
func xanT12VlenAnchors(names any, types any, nv any, tpSet any, acc any) any {
	if ((names == nil) || (types == nil)) {
		return reverse(acc)
	} else {
		v := xanT12TylenVar(alHead(types), tpSet)
		op := xanT12TylenOp(alHead(types))
		return xanT12VlenAnchors(
			alTail(names),
			alTail(types),
			nv,
			tpSet,
			func() any { if ((!(v == nil)) && alEq(v, nv) && (!(op == nil))) { return alCons(alCons(alHead(names), op), acc) }; return acc }(),
		)
	}
}

// Build the entry length-equality preconditions one length variable contributes: every later indexed parameter
// must have the same modelled length as the anchor. Only the RELATION is assumed, never an absolute length,
// which is exactly what the compiler's runtime entry guard establishes.
func xanT12VlenEqs(anchor any, rest any, acc any) any {
	if (rest == nil) {
		return reverse(acc)
	} else {
		return xanT12VlenEqs(
			anchor,
			alTail(rest),
			alCons([]any{
				alSym("="),
				[]any{alTail(alHead(rest)), alHead(alHead(rest))},
				[]any{alTail(anchor), alHead(anchor)},
			}, acc),
		)
	}
}

// Build the implicit requires and ensures one length variable of a signature contributes, failing closed when the
// variable reaches the return type with no modelled anchor parameter to discharge it against.
func xanT12VlenOne(names any, types any, retTy any, nv any, tpSet any, ctx any) any {
	anchors := xanT12VlenAnchors(names, types, nv, tpSet, nil)
	retV := xanT12TylenVar(retTy, tpSet)
	retOp := xanT12TylenOp(retTy)
	retHas := ((!(retV == nil)) && alEq(retV, nv))
	if (alTruthy(retHas) && (anchors == nil)) {
		return alCons(nil, alCat("Length variable '", alStr(nv), "' appears in the return type of ", ctx, " with no modelled anchor parameter to discharge it"))
	} else if (alTruthy(retHas) && (retOp == nil)) {
		return alCons(nil, alCat("Length variable '", alStr(nv), "' appears in the return type of ", ctx, " on an unmodelled float lane, where no length obligation can be discharged"))
	} else {
		return alCons(true, alCons(xanT12VlenEqs(alHead(anchors), alTail(anchors), nil), func() any {
			if (alTruthy(retHas) && (!(retOp == nil))) {
				return []any{
					[]any{
						alSym("="),
						[]any{retOp, alSym("result")},
						[]any{alTail(alHead(anchors)), alHead(alHead(anchors))},
					},
				}
			} else {
				return nil
			}
		}()))
	}
}

// Fold the implicit length contracts of every length variable of a signature into one (requires . ensures) pair.
func xanT12VlenFold(names any, types any, retTy any, tps any, tpSet any, ctx any, reqs any, ens any) any {
	if (tps == nil) {
		return alCons(true, alCons(reverse(reqs), reverse(ens)))
	} else {
		return xanLetOk(
			(r(xanT12VlenOne(names, types, retTy, alHead(tps), tpSet, ctx)))(),
			xanT12VlenFold(
				names,
				types,
				retTy,
				alTail(tps),
				tpSet,
				ctx,
				xanRevAppend(alHead(r), reqs),
				xanRevAppend(alTail(r), ens),
			),
		)
	}
}

// Whole-signature entry point for feature #5: reject a header symbol used as both a length index and an element
// type, then return the implicit length preconditions and the implicit length return obligation.
func xanT12VlenSigFacts(names any, types any, retTy any, tps any, ctx any) any {
	if (tps == nil) {
		return alCons(true, alCons(nil, nil))
	} else {
		tpSet := xanModBindSyms(tps, map[any]any{})
		allTys := func() any { if (retTy == nil) { return types }; return append(types, []any{retTy}) }()
		bad := xanT12VlenTvarConflict(allTys, tps, tpSet)
		if (!(bad == nil)) {
			return alCons(nil, alCat("Type parameter '", alStr(bad), "' of ", ctx, " is used as both a vector length index and an element type"))
		} else {
			return xanT12VlenFold(names, types, retTy, tps, tpSet, ctx, nil, nil)
		}
	}
}

// Bind every length-only type parameter of a callee to a placeholder kind so signature instantiation resolves
// each formal: a length carries no value kind, and its agreement is enforced by the implicit entry precondition
// plus the static call-site length check, never by kind inference.
func xanT12BindLengthTps(ptypes any, retTy any, tps any, bind any) any {
	tpSet := xanModBindSyms(tps, map[any]any{})
	return xanT12BindLenLoop(
		xanT12LenTvars(
			func() any { if (retTy == nil) { return ptypes }; return append(ptypes, []any{retTy}) }(),
			tpSet,
			nil,
		),
		bind,
	)
}

// Seed one placeholder binding per length variable that unification left unconstrained.
func xanT12BindLenLoop(lvs any, bind any) any {
	if (lvs == nil) {
		return bind
	} else {
		return xanT12BindLenLoop(
			alTail(lvs),
			func() any { if alHas(bind, alHead(lvs)) { return bind }; return alPut(bind, alHead(lvs), alSym("int")) }(),
		)
	}
}

// Static length descriptor of one caller parameter: a literal length taken from its declared type, or a rigid
// length variable the caller's own header binds. Anything else stays UNKNOWN and is simply left to the ordinary
// proof obligation, so an unknown never makes a call pass vacuously.
func xanT12CallerDescrs(names any, types any, tpSet any, acc any) any {
	if ((names == nil) || (types == nil)) {
		return acc
	} else {
		ix := xanT12TylenIndex(alHead(types))
		d := func() any {
			if alTruthy(xanTylenLitP(ix)) {
				return alCons(alSym("lit"), ix)
			} else if (alTruthy(xanNameSymP(ix)) && (!(tpSet == nil)) && alHas(tpSet, ix)) {
				return alCons(alSym("rigid"), ix)
			} else {
				return nil
			}
		}()
		return xanT12CallerDescrs(
			alTail(names),
			alTail(types),
			tpSet,
			func() any { if (d == nil) { return acc }; return alPut(acc, alHead(names), d) }(),
		)
	}
}

// Render a static length descriptor for a call-site mismatch message.
func xanT12DescrStr(d any) any {
	if alEq(alHead(d), alSym("lit")) {
		return alStr(alTail(d))
	} else {
		return alCat("rigid ", alStr(alTail(d)))
	}
}

// Collect the known static descriptors a call site binds to one callee length variable, in argument order.
func xanT12CallDescrs(ptypes any, args any, nv any, tpSet any, denv any, acc any) any {
	if ((ptypes == nil) || (args == nil)) {
		return reverse(acc)
	} else {
		v := xanT12TylenVar(alHead(ptypes), tpSet)
		d := func() any { if (symbolp(alHead(args)) && (!(denv == nil)) && alHas(denv, alHead(args))) { return alGet(denv, alHead(args)) }; return nil }()
		return xanT12CallDescrs(
			alTail(ptypes),
			alTail(args),
			nv,
			tpSet,
			denv,
			func() any { if ((!(v == nil)) && alEq(v, nv) && (!(d == nil))) { return alCons(d, acc) }; return acc }(),
		)
	}
}

// Reject a call that would instantiate one length variable two different ways; equality is transitive, so
// comparing consecutive descriptors is enough to force the whole list to agree.
func xanT12DescrsAgree(ds any, nv any, fname any) any {
	if ((ds == nil) || (alTail(ds) == nil)) {
		return alCons(true, nil)
	} else if alEqual(alHead(ds), alHead(alTail(ds))) {
		return xanT12DescrsAgree(alTail(ds), nv, fname)
	} else {
		return alCons(nil, alCat("Call to ", alStr(fname), " instantiates length variable '", alStr(nv), "' two different ways: ", xanT12DescrStr(alHead(ds)), " and ", xanT12DescrStr(alHead(alTail(ds)))))
	}
}

// Check every length variable one call instantiates.
func xanT12CallCheckTps(tps any, ptypes any, args any, tpSet any, denv any, fname any) any {
	if (tps == nil) {
		return alCons(true, nil)
	} else {
		return xanLetOk(
			(_u(xanT12CallFloatCheck(alHead(tps), ptypes, args, tpSet, denv, fname)))(
				_r(
					xanT12DescrsAgree(
						xanT12CallDescrs(ptypes, args, alHead(tps), tpSet, denv, nil),
						alHead(tps),
						fname,
					),
				),
			),
			xanT12CallCheckTps(alTail(tps), ptypes, args, tpSet, denv, fname),
		)
	}
}

// Count, for one callee length variable, how many argument positions it binds, how many of those sit on a base
// whose length the verifier models, and how many arguments have no statically known length descriptor.
func xanT12CallLaneStats(ptypes any, args any, nv any, tpSet any, denv any, total any, modelled any, unknown any) any {
	if ((ptypes == nil) || (args == nil)) {
		return []any{total, modelled, unknown}
	} else {
		v := xanT12TylenVar(alHead(ptypes), tpSet)
		if ((v == nil) || (!(alEq(v, nv)))) {
			return xanT12CallLaneStats(alTail(ptypes), alTail(args), nv, tpSet, denv, total, modelled, unknown)
		} else {
			return xanT12CallLaneStats(
				alTail(ptypes),
				alTail(args),
				nv,
				tpSet,
				denv,
				alWrap((total + 1)),
				func() any { if (xanT12TylenOp(alHead(ptypes)) == nil) { return modelled }; return alWrap((modelled + 1)) }(),
				func() any { if (symbolp(alHead(args)) && (!(denv == nil)) && alHas(denv, alHead(args))) { return unknown }; return alWrap((unknown + 1)) }(),
			)
		}
	}
}

// A length variable carried ONLY by unmodelled float lanes contributes no implicit precondition, so no proof
// obligation would catch a disagreement the static descriptors cannot see. Such a call therefore fails closed
// unless every argument bound to that variable has a statically known length.
func xanT12CallFloatCheck(nv any, ptypes any, args any, tpSet any, denv any, fname any) any {
	st := xanT12CallLaneStats(ptypes, args, nv, tpSet, denv, 0, 0, 0)
	if ((alAt(st, 0) >= 2) && (alAt(st, 1) == 0) && (alAt(st, 2) > 0)) {
		return alCons(nil, alCat("Call to ", alStr(fname), " binds length variable '", alStr(nv), "' only to unmodelled float lanes, where no length obligation exists, and cannot tell the", " argument lengths apart statically"))
	} else {
		return alCons(true, nil)
	}
}

// Last element of a non-empty proper list, which is a let binding's right-hand side under every spelling.
func xanT12LastOf(xs any) any {
	if (alTail(xs) == nil) {
		return alHead(xs)
	} else {
		return xanT12LastOf(alTail(xs))
	}
}

// Right-hand sides of a let binding list, which are still scanned for calls under the OUTER environment.
func xanT12LetRhss(bnds any, acc any) any {
	if (!pairp(bnds)) {
		return reverse(acc)
	} else {
		b := alHead(bnds)
		return xanT12LetRhss(
			alTail(bnds),
			func() any { if (pairp(b) && alTruthy(xanProperListP(b)) && (xanProperListLen(b) >= 2)) { return alCons(xanT12LastOf(b), acc) }; return acc }(),
		)
	}
}

// Extend the call-site descriptor environment with let-bound aliases of a parameter, so renaming a vector
// cannot hide a length disagreement from the static check. Every binding resolves against the OUTER
// environment, which is exact for `let` and conservative (more UNKNOWN, never less) for `let*`.
func xanT12LetDenv(bnds any, denv any, acc any) any {
	if (!pairp(bnds)) {
		return acc
	} else {
		b := alHead(bnds)
		return xanT12LetDenv(
			alTail(bnds),
			denv,
			func() any {
				if (pairp(b) &&
					alTruthy(xanProperListP(b)) &&
					(xanProperListLen(b) >= 2) &&
					alTruthy(xanNameSymP(alHead(b))) &&
					symbolp(xanT12LastOf(b)) &&
					(!(denv == nil)) &&
					alHas(denv, xanT12LastOf(b))) {
					return alPut(acc, alHead(b), alGet(denv, xanT12LastOf(b)))
				} else {
					return acc
				}
			}(),
		)
	}
}

// Check one call form against the callee's length variables.
func xanT12CheckOneCall(hd any, args any, fnmap any, denv any) any {
	d := alGet(fnmap, hd)
	tps := alAt(d, 10)
	if (tps == nil) {
		return alCons(true, nil)
	} else {
		return xanT12CallCheckTps(tps, alAt(d, 2), args, xanModBindSyms(tps, map[any]any{}), denv, hd)
	}
}

// Walk a caller's expressions for calls whose length variables the call site would instantiate two different
// ways. Quoted data is skipped so a datum never looks like a call.
func xanT12WalkCalls(stk any, fnmap any, denv any) any {
	if (stk == nil) {
		return alCons(true, nil)
	} else {
		e := alHead(stk)
		rem := alTail(stk)
		if ((!pairp(e)) || (!alTruthy(xanProperListP(e)))) {
			return xanT12WalkCalls(rem, fnmap, denv)
		} else if alEq(alHead(e), alSym("quote")) {
			return xanT12WalkCalls(rem, fnmap, denv)
		} else if (symbolp(alHead(e)) &&
			(alEq(alHead(e), alSym("let")) ||
				alEq(alHead(e), alSym("let*")) ||
				alEq(alHead(e), alSym("par-let"))) &&
			(xanProperListLen(e) >= 2) &&
			alTruthy(xanProperListP(alHead(alTail(e))))) {
			return xanLetOk(
				(_r(xanT12WalkCalls(xanT12LetRhss(alHead(alTail(e)), nil), fnmap, denv)))(_b(xanT12WalkCalls(alTail(alTail(e)), fnmap, xanT12LetDenv(alHead(alTail(e)), denv, denv)))),
				xanT12WalkCalls(rem, fnmap, denv),
			)
		} else if (symbolp(alHead(e)) && (!(fnmap == nil)) && alHas(fnmap, alHead(e))) {
			return xanLetOk(
				(_c(xanT12CheckOneCall(alHead(e), alTail(e), fnmap, denv)))(),
				xanT12WalkCalls(xanAppendFast(alTail(e), rem), fnmap, denv),
			)
		} else {
			return xanT12WalkCalls(xanAppendFast(e, rem), fnmap, denv)
		}
	}
}

// Program-wide entry point for the static call-site length-agreement rule of feature #5.
func xanT12CheckCallVlens(defuns any, fnmap any) any {
	if (defuns == nil) {
		return alCons(true, nil)
	} else {
		d := alHead(defuns)
		denv := xanT12CallerDescrs(
			alAt(d, 1),
			alAt(d, 2),
			xanModBindSyms(alAt(d, 10), map[any]any{}),
			map[any]any{},
		)
		return xanLetOk(
			(_b(xanT12WalkCalls(alAt(d, 9), fnmap, denv)))(),
			xanT12CheckCallVlens(alTail(defuns), fnmap),
		)
	}
}

// Type heads that build a container, function or union type: a refinement's Base is never one of them, so this
// list is what keeps `(pair i64 (vec i64))` from being mistaken for `(Base binder pred)`.
func xanT12CtorHeadP(s any) any {
	return alOr(
		alEqual(s, "vec"),
		func() any {
			return alOr(
				alEqual(s, "vector"),
				func() any {
					return alOr(
						alEqual(s, "list"),
						func() any {
							return alOr(
								alEqual(s, "pvec"),
								func() any {
									return alOr(
										alEqual(s, "map"),
										func() any {
											return alOr(
												alEqual(s, "pair"),
												func() any {
													return alOr(
														alEqual(s, "fn"),
														func() any {
															return alOr(
																alEqual(s, "function"),
																func() any {
																	return alOr(
																		alEqual(s, "?"),
																		func() any {
																			return alOr(
																				alEqual(s, "or"),
																				func() any {
																					return alOr(
																						alEqual(s, "tuple"),
																						func() any {
																							return alOr(
																								alEqual(s, "values"),
																								func() any {
																									return alOr(
																										alEqual(s, "future"),
																										func() any {
																											return alOr(
																												alEqual(s, "pid"),
																												func() any {
																													return alOr(
																														alEqual(s, "struct"),
																														func() any {
																															return alOr(
																																alEqual(s, "quote"),
																																func() any {
																																	return alOr(alEqual(s, "__xan_nom"), func() any { return xanPackedVecBaseP(s) })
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

// True when every element of a list is a pair, which is what a refinement's predicate tail must be.
func xanT12AllPairsP(xs any) any {
	if (xs == nil) {
		return true
	} else if (!pairp(xs)) {
		return nil
	} else if (!pairp(alHead(xs))) {
		return nil
	} else {
		return xanT12AllPairsP(alTail(xs))
	}
}

// Recognize the Wave-T12 refinement shape `(Base binder pred1 pred2 ...)`: a proper list of length >= 3 whose
// head names an atomic or 0-arity type (never a container head and never a parameterized declared type), whose
// second element is a fresh binder symbol, and whose tail is one or more predicate pairs.
func xanT12RefineShapeP(ty any, tmap any) any {
	return alAnd(
		pairp(ty),
		func() any {
			return alAnd(
				xanProperListP(ty),
				func() any {
					return alAnd(
						(xanProperListLen(ty) >= 3),
						func() any {
							return alAnd(
								symbolp(alHead(ty)),
								func() any {
									return alAnd(
										(!(alHead(ty) == nil)),
										func() any {
											return alAnd(
												(!(alEq(alHead(ty), true))),
												func() any {
													return alAnd(
														(!alTruthy(xanSymBangP(alHead(ty)))),
														func() any {
															return alAnd(
																(!alTruthy(xanT12CtorHeadP(xanUnbangTypeStr(alHead(ty))))),
																func() any {
																	return alAnd(
																		(!((!(tmap == nil)) && alHas(tmap, alHead(ty)) && (xanTmapArity(tmap, alHead(ty)) > 0))),
																		func() any {
																			return alAnd(
																				xanNameSymP(alHead(alTail(ty))),
																				func() any {
																					return alAnd(
																						(!alTruthy(xanBuiltinTypeNameP(stringDowncase(alStr(alHead(alTail(ty))))))),
																						func() any {
																							return xanT12AllPairsP(alTail(alTail(ty)))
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

// Validate and split one refined alias target into its base type, binder and predicate list, rejecting the
// parameterized and zero-predicate forms the grammar lock excludes.
func xanT12SplitRefine(an any, tps any, ty any, tmap any, amap any) any {
	bad := xanT12PredFreeBad(alTail(alTail(ty)), alHead(alTail(ty)))
	if (!(tps == nil)) {
		return alCons(nil, alCat("Refinement type alias '", alStr(an), "' cannot take type parameters"))
	} else if (alTail(alTail(ty)) == nil) {
		return alCons(nil, alCat("Refinement type alias '", alStr(an), "' declares no predicate"))
	} else if (xanProperListLen(alTail(alTail(ty))) > xanT12MaxRefPreds()) {
		return alCons(nil, alCat("Refinement type alias '", alStr(an), "' declares more than ", alStr(xanT12MaxRefPreds()), " predicates"))
	} else if alTruthy(xanT12BadBinderP(alHead(alTail(ty)), tmap, amap, an)) {
		return alCons(nil, alCat("Refinement binder '", alStr(alHead(alTail(ty))), "' of type alias '", alStr(an), "' shadows a declared type or a builtin operation"))
	} else if (!(bad == nil)) {
		return alCons(nil, alCat("Refinement type alias '", alStr(an), "' uses the free name '", alStr(bad), "' in its predicate; a refinement may only constrain its own binder '", alStr(alHead(alTail(ty))), "'"))
	} else {
		return alCons(true, []any{alHead(alTail(ty)), alTail(alTail(ty)), alHead(ty)})
	}
}

// Name the first symbol a predicate list uses as a VALUE (an argument position, never a call head, never inside
// quoted data) other than its own binder. Such a name would mean different things at different use sites, so a
// refinement carrying one is refused rather than silently captured.
func xanT12PredFreeBad(stk any, binder any) any {
	if (stk == nil) {
		return nil
	} else {
		e := alHead(stk)
		rem := alTail(stk)
		if (pairp(e) && alTruthy(xanProperListP(e)) && alEq(alHead(e), alSym("quote"))) {
			return xanT12PredFreeBad(rem, binder)
		} else if pairp(e) {
			return xanT12PredFreeBad(xanAppendFast(alTail(e), rem), binder)
		} else if (!symbolp(e)) {
			return xanT12PredFreeBad(rem, binder)
		} else if ((e == nil) || alEq(e, true) || alEq(e, binder)) {
			return xanT12PredFreeBad(rem, binder)
		} else {
			return e
		}
	}
}

// Walk every alias target, splitting the refined ones out into a raw refinement map and rewriting their alias
// entry to its plain base type, so the pre-existing alias normalizer, cycle detector and size cap still run.
func xanT12CollectRefines(anames any, tmap any, amap any, rawmap any) any {
	if (anames == nil) {
		return alCons(true, alCons(rawmap, amap))
	} else {
		an := alHead(anames)
		arec := alGet(amap, an)
		tps := alAt(arec, 0)
		tgt := alAt(arec, 1)
		if (!(alTruthy(xanT12RefineShapeP(tgt, tmap)))) {
			return xanT12CollectRefines(alTail(anames), tmap, amap, rawmap)
		} else {
			return xanLetOk(
				(sp(xanT12SplitRefine(an, tps, tgt, tmap, amap)))(),
				xanT12CollectRefines(
					alTail(anames),
					tmap,
					alPut(amap, an, []any{tps, alAt(sp, 2)}),
					alPut(rawmap, an, sp),
				),
			)
		}
	}
}

// A plain alias whose target is a bare refined alias must INHERIT that refinement, or the predicate would be
// silently dropped: `(type A Port)` makes `A` an unprotected base type and `(type B (A q ...))` would then
// conjoin only its own predicate. The synthetic record carries no predicate of its own and chains through its
// base, so the closure in xan-t12-ref-close supplies the inherited ones.
func xanT12InheritOne(anames any, amap any, rawmap any, changed any) any {
	if (anames == nil) {
		return alCons(changed, rawmap)
	} else {
		an := alHead(anames)
		arec := alGet(amap, an)
		tgt := func() any { if (arec == nil) { return nil }; return alAt(arec, 1) }()
		if (alHas(rawmap, an) ||
			(arec == nil) ||
			(!(alAt(arec, 0) == nil)) ||
			(!symbolp(tgt)) ||
			(!(alHas(rawmap, tgt)))) {
			return xanT12InheritOne(alTail(anames), amap, rawmap, changed)
		} else {
			return xanT12InheritOne(
				alTail(anames),
				amap,
				alPut(rawmap, an, []any{alSym("__xan_refv"), nil, tgt}),
				true,
			)
		}
	}
}

// Repeat the inheritance pass until it reaches a fixpoint, so a chain of plain aliases over a refined one keeps
// its predicate at every link. One sweep adds at least one record, so the alias count bounds the iteration.
func xanT12InheritRefines(anames any, fuel any, amap any, rawmap any) any {
	r := xanT12InheritOne(anames, amap, rawmap, nil)
	if (alHead(r) == nil) {
		return alCons(true, alTail(r))
	} else if (fuel <= 0) {
		return alCons(nil, alCat("Plain alias chain over a refinement type alias is deeper than ", alStr(xanT12MaxRefDepth()), " links"))
	} else {
		return xanT12InheritRefines(anames, alWrap((fuel - 1)), amap, alTail(r))
	}
}

// Does a predicate mention a symbol anywhere outside a quoted datum? Used both to find the binder and to refuse
// a substitution that would capture a name the predicate already uses.
func xanT12PredMentionsLoop(stk any, s any) any {
	if (stk == nil) {
		return nil
	} else {
		e := alHead(stk)
		rem := alTail(stk)
		if alEq(e, s) {
			return true
		} else if (pairp(e) && alTruthy(xanProperListP(e)) && alEq(alHead(e), alSym("quote"))) {
			return xanT12PredMentionsLoop(rem, s)
		} else if pairp(e) {
			return xanT12PredMentionsLoop(alCons(alHead(e), alCons(alTail(e), rem)), s)
		} else {
			return xanT12PredMentionsLoop(rem, s)
		}
	}
}

// Rewrite a refinement predicate's binder to the concrete subject, leaving quoted data untouched.
func xanT12SubstPred(p any, binder any, subj any) any {
	if alEq(p, binder) {
		return subj
	} else if (pairp(p) && alTruthy(xanProperListP(p)) && alEq(alHead(p), alSym("quote"))) {
		return p
	} else if pairp(p) {
		return alCons(xanT12SubstPred(alHead(p), binder, subj), xanT12SubstPred(alTail(p), binder, subj))
	} else {
		return p
	}
}

// Instantiate every predicate of a refinement on a concrete subject. Substitution is capture-AVOIDING by
// refusing to capture: when the subject name already occurs in the predicate the contract would silently change
// meaning, so the whole annotation fails closed instead.
func xanT12RefineFacts(ref any, subj any, ctx any, acc any) any {
	binder := alAt(ref, 0)
	preds := alAt(ref, 1)
	if ((!(alEq(subj, binder))) && alTruthy(xanT12PredMentionsLoop(preds, subj))) {
		return alCons(nil, alCat("Refinement predicate of ", ctx, " already mentions '", alStr(subj), "', so binding it would capture that name (rename the parameter or the predicate)"))
	} else {
		return alCons(true, xanT12SubstPredList(preds, binder, subj, acc))
	}
}

// Substitute a refinement's binder across its whole predicate list.
func xanT12SubstPredList(preds any, binder any, subj any, acc any) any {
	if (preds == nil) {
		return reverse(acc)
	} else {
		return xanT12SubstPredList(
			alTail(preds),
			binder,
			subj,
			alCons(xanT12SubstPred(alHead(preds), binder, subj), acc),
		)
	}
}

// Close one refined alias over its base chain: a chained alias such as (type PrivPort (Port p (<= p 1023)))
// carries the CONJUNCTION of the base alias's predicates and its own, both expressed over its own binder. The
// visiting set rejects a refinement cycle exactly as the alias cycle detector does for ordinary aliases.
func xanT12RefClose(an any, rawmap any, visiting any, memo any, depth any) any {
	if (depth > xanT12MaxRefDepth()) {
		return alCons(nil, alCat("Refinement type alias chain deeper than ", alStr(xanT12MaxRefDepth()), " at '", alStr(an), "'"))
	} else if alHas(visiting, an) {
		return alCons(nil, alCat("Cyclic refinement type alias involving '", alStr(an), "'"))
	} else if alHas(memo, an) {
		return alCons(true, memo)
	} else if (!(alHas(rawmap, an))) {
		return alCons(true, memo)
	} else {
		rec := alGet(rawmap, an)
		binder := alAt(rec, 0)
		preds := alAt(rec, 1)
		base := alAt(rec, 2)
		if (!(alHas(rawmap, base))) {
			return alCons(true, alPut(memo, an, []any{binder, preds}))
		} else {
			return xanLetOk(
				(m1(xanT12RefClose(base, rawmap, alPut(visiting, an, true), memo, alWrap((depth + 1)))))(),
				func() any {
					brec := alGet(m1, base)
					if (brec == nil) {
						return alCons(true, alPut(m1, an, []any{binder, preds}))
					} else {
						return xanLetOk(
							(bf(xanT12RefineFacts(brec, binder, alCat("type alias '", alStr(an), "'"), nil)))(),
							alCons(true, alPut(m1, an, []any{binder, xanAppendFast(bf, preds)})),
						)
					}
				}(),
			)
		}
	}
}

// Close every refined alias over its base chain and attach the result to the normalized alias record, so the
// type resolver can find a refinement by alias name without changing any existing signature.
func xanT12AttachRefines(anames any, rawmap any, normAmap any, memo any) any {
	if (anames == nil) {
		return alCons(true, normAmap)
	} else {
		an := alHead(anames)
		if (!(alHas(rawmap, an))) {
			return xanT12AttachRefines(alTail(anames), rawmap, normAmap, memo)
		} else {
			return xanLetOk(
				(m1(xanT12RefClose(an, rawmap, map[any]any{}, memo, 0)))(),
				func() any {
					rec := alGet(m1, an)
					narec := alGet(normAmap, an)
					if ((rec == nil) || (narec == nil)) {
						return xanT12AttachRefines(alTail(anames), rawmap, normAmap, m1)
					} else {
						return xanT12AttachRefines(
							alTail(anames),
							rawmap,
							alPut(normAmap, an, []any{alAt(narec, 0), alAt(narec, 1), rec}),
							m1,
						)
					}
				}(),
			)
		}
	}
}

// The refinement a raw type expression carries, or nil: today exactly a bare reference to a refined alias.
func xanT12TypeRefine(ty any, normAmap any) any {
	if (symbolp(ty) && (!(normAmap == nil)) && alHas(normAmap, ty)) {
		rec := alGet(normAmap, ty)
		if (alLen(rec) >= 3) {
			return alAt(rec, 2)
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Does a raw type expression mention a refined alias anywhere at all?
func xanT12MentionsRefineLoop(stk any, normAmap any) any {
	if (stk == nil) {
		return nil
	} else {
		e := alHead(stk)
		rem := alTail(stk)
		if (symbolp(e) && (!(xanT12TypeRefine(e, normAmap) == nil))) {
			return true
		} else if pairp(e) {
			return xanT12MentionsRefineLoop(alCons(alHead(e), alCons(alTail(e), rem)), normAmap)
		} else {
			return xanT12MentionsRefineLoop(rem, normAmap)
		}
	}
}

// The refinement a nullable `(? Alias)` type expression carries, or nil when `ty` is not one.
func xanT12OptTypeRefine(ty any, normAmap any) any {
	if (pairp(ty) &&
		alTruthy(xanProperListP(ty)) &&
		(xanProperListLen(ty) == 2) &&
		symbolp(alHead(ty)) &&
		alEqual(stringDowncase(alStr(alHead(ty))), "?")) {
		return xanT12TypeRefine(alHead(alTail(ty)), normAmap)
	} else {
		return nil
	}
}

// Wrap instantiated refinement predicates in a null guard `(or (null subj) ...)` for nullable `(? Alias)`.
func xanT12OptWrapFacts(fs any, subj any) any {
	if (fs == nil) {
		return nil
	} else if (alTail(fs) == nil) {
		return []any{[]any{alSym("or"), []any{alSym("null"), subj}, alHead(fs)}}
	} else {
		return []any{[]any{alSym("or"), []any{alSym("null"), subj}, alCons(alSym("and"), fs)}}
	}
}

// A refined alias is admitted where the caller discharges its predicate: the whole type (or nullable `(? Alias)`)
// of a parameter or of a def return type. Anywhere else the predicate would be silently dropped, so it fails closed.
func xanT12CheckRefinePos(ty any, normAmap any, ctx any, allowTop any) any {
	top := alAnd(
		allowTop,
		func() any {
			return ((!(xanT12TypeRefine(ty, normAmap) == nil)) || (!(xanT12OptTypeRefine(ty, normAmap) == nil)))
		},
	)
	if (alTruthy(top) || (!(alTruthy(xanT12MentionsRefineLoop([]any{ty}, normAmap))))) {
		return alCons(true, ty)
	} else {
		return alCons(nil, alCat("Refinement type alias in ", ctx, " where nothing discharges its predicate: ", alStr(ty)))
	}
}

// Collect the implicit requires a function's refined parameter types contribute (including nullable `(? Alias)`),
// reading the RAW parameter specs so the alias name, and therefore its predicate, is visible before alias expansion.
func xanT12RefineParamFacts(ps any, normAmap any, ctx any, acc any) any {
	if (!pairp(ps)) {
		return alCons(true, reverse(acc))
	} else {
		p := alHead(ps)
		if (symbolp(p) && alEqual(stringDowncase(alStr(p)), "&rest")) {
			return alCons(true, reverse(acc))
		} else if (pairp(p) &&
			alTruthy(xanProperListP(p)) &&
			(xanProperListLen(p) >= 2) &&
			alTruthy(xanNameSymP(alHead(p)))) {
			ref := xanT12TypeRefine(alHead(alTail(p)), normAmap)
			oref := xanT12OptTypeRefine(alHead(alTail(p)), normAmap)
			if (!(ref == nil)) {
				return xanLetOk(
					(fs(xanT12RefineFacts(ref, alHead(p), ctx, nil)))(),
					xanT12RefineParamFacts(alTail(ps), normAmap, ctx, xanRevAppend(fs, acc)),
				)
			} else if (!(oref == nil)) {
				return xanLetOk(
					(fs(xanT12RefineFacts(oref, alHead(p), ctx, nil)))(),
					xanT12RefineParamFacts(
						alTail(ps),
						normAmap,
						ctx,
						xanRevAppend(xanT12OptWrapFacts(fs, alHead(p)), acc),
					),
				)
			} else {
				return xanT12RefineParamFacts(alTail(ps), normAmap, ctx, acc)
			}
		} else {
			return xanT12RefineParamFacts(alTail(ps), normAmap, ctx, acc)
		}
	}
}

// The implicit ensures a refined def return type (or nullable `(? Alias)`) contributes, so the result is PROVEN
// to satisfy the predicate instead of being assumed to.
func xanT12RefineRetEns(ty any, normAmap any, ctx any) any {
	ref := xanT12TypeRefine(ty, normAmap)
	oref := xanT12OptTypeRefine(ty, normAmap)
	if (!(ref == nil)) {
		return xanT12RefineFacts(ref, alSym("result"), ctx, nil)
	} else if (!(oref == nil)) {
		return xanLetOk(
			(fs(xanT12RefineFacts(oref, alSym("result"), ctx, nil)))(),
			alCons(true, xanT12OptWrapFacts(fs, alSym("result"))),
		)
	} else {
		return alCons(true, nil)
	}
}

// A raw positional write to a declared struct or ADT value could install a field violating a refinement
// invariant, so it is named explicitly rather than falling through to the generic unmodelled-op message.
func xanT12StructValuedP(a any, env any, smap any, dmap any) any {
	return alAnd(
		symbolp(a),
		func() any {
			return alAnd(
				(!(env == nil)),
				func() any {
					return alAnd(alHas(env, a), func() any { return xanT12KindHasInvP(alTail(alGet(env, a)), smap, dmap) })
				},
			)
		},
	)
}

// Validate a refined field's base type and build its canonical internal form `(__xan_ref base binder pred ...)`.
// The distinguished head keeps a refined field unambiguous everywhere a field type is inspected.
func xanT12MkRefinedField(base any, binder any, preds any, tmap any, amap any, tpSet any, ctx any) any {
	if (preds == nil) {
		return alCons(nil, alCat("Refined field in ", ctx, " declares no predicate"))
	} else if (xanProperListLen(preds) > xanT12MaxRefPreds()) {
		return alCons(nil, alCat("Refined field in ", ctx, " declares more than ", alStr(xanT12MaxRefPreds()), " predicates"))
	} else if alTruthy(xanT12BadBinderP(binder, tmap, amap, nil)) {
		return alCons(nil, alCat("Refinement binder '", alStr(binder), "' in ", ctx, " shadows a declared type or a builtin operation"))
	} else if (!(xanT12PredFreeBad(preds, binder) == nil)) {
		return alCons(nil, alCat("Refined field in ", ctx, " uses the free name '", alStr(xanT12PredFreeBad(preds, binder)), "' in its predicate; a refinement may only constrain its own binder '", alStr(binder), "'"))
	} else if (!(alTruthy(xanTypeExprExpandedP(base, tmap, tpSet, tpSet, nil)))) {
		return alCons(nil, alCat("Invalid base type of refined field in ", ctx, ": ", alStr(base)))
	} else if (!(alTruthy(xanTylenFreeLoop([]any{base}, tpSet)))) {
		return alCons(nil, alCat("Refined field in ", ctx, " may not carry a vector length index: ", alStr(base)))
	} else {
		return alCons(true, alCons(alSym("__xan_ref"), alCons(base, alCons(binder, preds))))
	}
}

// Resolve a struct or ADT field type, keeping any refinement attached so the constructor can PROVE it and the
// accessor may ASSUME it. Refined aliases, nullable `(? Alias)`, and inline `(Base binder pred ...)` are admitted.
func xanT12ResolveFieldType(fty any, tmap any, normAmap any, tpSet any, ctx any) any {
	ref := xanT12TypeRefine(fty, normAmap)
	oref := xanT12OptTypeRefine(fty, normAmap)
	if (!(ref == nil)) {
		return xanT12MkRefinedField(
			alAt(alGet(normAmap, fty), 1),
			alAt(ref, 0),
			alAt(ref, 1),
			tmap,
			normAmap,
			tpSet,
			ctx,
		)
	} else if (!(oref == nil)) {
		return xanT12MkRefinedField(
			[]any{alSym("?"), alAt(alGet(normAmap, alHead(alTail(fty))), 1)},
			alAt(oref, 0),
			xanT12OptWrapFacts(alAt(oref, 1), alAt(oref, 0)),
			tmap,
			normAmap,
			tpSet,
			ctx,
		)
	} else if alTruthy(xanT12RefineShapeP(fty, tmap)) {
		if (!(xanT12TypeRefine(alHead(fty), normAmap) == nil)) {
			return alCons(nil, alCat("Inline refined field in ", ctx, " may not refine another refinement alias; name the chained refinement with (type ...)"))
		} else {
			return xanLetOk(
				(base(xanResolveTypeExpr(alHead(fty), tmap, normAmap, tpSet, tpSet, ctx)))(),
				xanT12MkRefinedField(base, alHead(alTail(fty)), alTail(alTail(fty)), tmap, normAmap, tpSet, ctx),
			)
		}
	} else {
		return xanLetOk(
			(ef(xanResolveTypeExpr(fty, tmap, normAmap, tpSet, tpSet, ctx)))(),
			alCons(true, xanT12WrapSymsetField(ef)),
		)
	}
}

// A struct or ADT field whose type is a CLOSED singleton symbol union carries its membership exactly like a
// feature #6 refinement: the constructor proves it and the accessor hands it downstream (SPEC feature #4).
func xanT12WrapSymsetField(ef any) any {
	ns := xanT12ClosedSymsetNames(ef)
	if (ns == nil) {
		return ef
	} else {
		return alCons(alSym("__xan_ref"), alCons(ef, alCons(alSym("__xan_symv"), []any{xanT12SymsetFact(alSym("__xan_symv"), ns)})))
	}
}

// The (binder preds) refinement a canonical field type carries, or nil for an ordinary field.
func xanT12FtyRef(fty any) any {
	if (pairp(fty) &&
		alTruthy(xanProperListP(fty)) &&
		alEq(alHead(fty), alSym("__xan_ref")) &&
		(xanProperListLen(alTail(fty)) >= 3)) {
		return []any{nth(2, fty), alTail(alTail(alTail(fty)))}
	} else {
		return nil
	}
}

// Strip the refinement wrapper from a field type, leaving the plain base every ordinary type query wants.
func xanT12FtyBase(fty any) any {
	if (xanT12FtyRef(fty) == nil) {
		return fty
	} else {
		return alHead(alTail(fty))
	}
}

// Prove the field invariants a constructor's or updater's arguments must satisfy. The field binder is the
// predicate's only free name, so the argument term is bound to it directly and no substitution can capture.
func xanT12ProveFieldInvs(fspecs any, aids any, aks any, st any, genv any, ctx any) any {
	if ((fspecs == nil) || (aids == nil) || (aks == nil)) {
		return alCons(true, st)
	} else {
		ref := xanT12FtyRef(alTail(alHead(fspecs)))
		if (ref == nil) {
			return xanT12ProveFieldInvs(alTail(fspecs), alTail(aids), alTail(aks), st, genv, ctx)
		} else {
			return xanLetOk(
				(s1(
					xanVcProvePredsOnSt(
						alAt(ref, 1),
						alPut(map[any]any{}, alAt(ref, 0), alCons(alHead(aids), alHead(aks))),
						xanStEvOff(st),
						genv,
						alCat("field invariant of ", ctx),
					),
				))(),
				xanT12ProveFieldInvs(
					alTail(fspecs),
					alTail(aids),
					alTail(aks),
					xanStEvRestore(s1, st),
					genv,
					ctx,
				),
			)
		}
	}
}

// Assume a refined field's invariant on an accessor result, so downstream code may USE it. This is sound only
// because every constructor of the type proved the same predicate for that field.
func xanT12AccessorSts(fty any, gid any, rk any, st any, genv any) any {
	ref := xanT12FtyRef(fty)
	if (ref == nil) {
		return alCons(true, []any{st})
	} else {
		return xanLetOk(
			(sts(
				xanVcAssumePreds(
					alAt(ref, 1),
					alPut(map[any]any{}, alAt(ref, 0), alCons(gid, xanStripUtd(rk))),
					[]any{xanStEvOff(st)},
					genv,
				),
			))(),
			alCons(true, xanStEvRestoreList(sts, st, nil)),
		)
	}
}

// True when any field spec of a struct or ADT variant carries a refinement invariant.
func xanT12FspecsRefinedP(fspecs any) any {
	if (fspecs == nil) {
		return nil
	} else if (!(xanT12FtyRef(alTail(alHead(fspecs))) == nil)) {
		return true
	} else {
		return xanT12FspecsRefinedP(alTail(fspecs))
	}
}

// True when any variant of an ADT carries a refined field.
func xanT12VariantsRefinedP(vs any) any {
	if (vs == nil) {
		return nil
	} else if alTruthy(xanT12FspecsRefinedP(alTail(alHead(vs)))) {
		return true
	} else {
		return xanT12VariantsRefinedP(alTail(vs))
	}
}

// True when a semantic kind names a declared struct or ADT that carries at least one field invariant, which is
// exactly when a raw positional write could forge a value no constructor would have been allowed to build.
func xanT12KindHasInvP(k any, smap any, dmap any) any {
	kk := xanStripUtd(k)
	if (!pairp(kk)) {
		return nil
	} else if (alEq(alHead(kk), alSym("struct")) && (!(smap == nil)) && alHas(smap, alHead(alTail(kk)))) {
		return xanT12FspecsRefinedP(alAt(alGet(smap, alHead(alTail(kk))), 1))
	} else if (alEq(alHead(kk), alSym("data")) && (!(dmap == nil)) && alHas(dmap, alHead(alTail(kk)))) {
		return xanT12VariantsRefinedP(alAt(alGet(dmap, alHead(alTail(kk))), 1))
	} else {
		return nil
	}
}

// Does a call head construct or functionally update a value whose type declares a field invariant?
func xanT12InvCtorP(hd any, sopmap any, vmap any) any {
	if ((!(sopmap == nil)) && alHas(sopmap, hd)) {
		d := alGet(sopmap, hd)
		return alAnd(
			(alEq(alAt(d, 0), alSym("make")) || alEq(alAt(d, 0), alSym("with"))),
			func() any {
				return xanT12FspecsRefinedP(alAt(alAt(d, 2), 1))
			},
		)
	} else if ((!(vmap == nil)) && alHas(vmap, hd)) {
		return xanT12FspecsRefinedP(alAt(alGet(vmap, hd), 2))
	} else {
		return nil
	}
}

// Walk an effectful body for a construction the pure kernel never checks. An effectful body raises no proof
// obligations at all, so a field invariant built there would be ASSUMED later by every accessor without ever
// having been established: SPEC feature #6 requires every other forging path to fail closed, and this is one.
func xanT12WalkEffCtors(stk any, sopmap any, vmap any, fname any) any {
	if (stk == nil) {
		return alCons(true, nil)
	} else {
		e := alHead(stk)
		rem := alTail(stk)
		if ((!pairp(e)) || (!alTruthy(xanProperListP(e)))) {
			return xanT12WalkEffCtors(rem, sopmap, vmap, fname)
		} else if alEq(alHead(e), alSym("quote")) {
			return xanT12WalkEffCtors(rem, sopmap, vmap, fname)
		} else if (symbolp(alHead(e)) && alTruthy(xanT12InvCtorP(alHead(e), sopmap, vmap))) {
			return alCons(nil, alCat("Effectful function '", alStr(fname), "' builds a value with '", alStr(alHead(e)), "', whose type declares a field invariant: an effectful body raises no proof", " obligations, so nothing could establish it (construct the value in a pure function)"))
		} else {
			return xanT12WalkEffCtors(xanAppendFast(e, rem), sopmap, vmap, fname)
		}
	}
}

// Program-wide guard: a declared field invariant may only be established where the kernel checks it.
func xanT12CheckEffCtors(defuns any, sopmap any, vmap any) any {
	if (defuns == nil) {
		return alCons(true, nil)
	} else {
		d := alHead(defuns)
		if alEq(alAt(d, 4), alSym("pure")) {
			return xanT12CheckEffCtors(alTail(defuns), sopmap, vmap)
		} else {
			return xanLetOk(
				(_r(xanT12WalkEffCtors(alAt(d, 9), sopmap, vmap, alAt(d, 0))))(),
				xanT12CheckEffCtors(alTail(defuns), sopmap, vmap),
			)
		}
	}
}

// Does a raw alias target mention any refinement alias name anywhere inside it?
func xanT12RawRefLoop(stk any, rawmap any) any {
	if (stk == nil) {
		return nil
	} else {
		e := alHead(stk)
		rem := alTail(stk)
		if (symbolp(e) && (!(rawmap == nil)) && alHas(rawmap, e)) {
			return true
		} else if pairp(e) {
			return xanT12RawRefLoop(alCons(alHead(e), alCons(alTail(e), rem)), rawmap)
		} else {
			return xanT12RawRefLoop(rem, rawmap)
		}
	}
}

// An alias target that MENTIONS a refinement without being one would expand to the bare base and erase the
// predicate at every use of the alias, so it fails closed here beside the existing alias cycle and size checks.
// A bare alias to a refined alias is not caught: the inheritance pass already gave it its own refinement.
func xanT12CheckAliasRefines(anames any, amap any, rawmap any) any {
	if (anames == nil) {
		return alCons(true, nil)
	} else {
		an := alHead(anames)
		arec := alGet(amap, an)
		tgt := func() any { if (arec == nil) { return nil }; return alAt(arec, 1) }()
		if (alHas(rawmap, an) || (arec == nil) || (!(alTruthy(xanT12RawRefLoop([]any{tgt}, rawmap))))) {
			return xanT12CheckAliasRefines(alTail(anames), amap, rawmap)
		} else {
			return alCons(nil, alCat("Type alias '", alStr(an), "' mentions a refinement type alias where its predicate would be erased: ", alStr(tgt)))
		}
	}
}

// Reject a refinement binder that shadows a declared nominal struct/ADT name or a builtin operation: the
// predicate would then read as if it constrained that declaration rather than the refined value. Type aliases
// (`amap`) are scoped per declaration and do not block binders in other aliases.
func xanT12BadBinderP(b any, tmap any, amap any, own any) any {
	return alAnd(
		(!(alEq(b, own))),
		func() any {
			return alOr(
				((!(tmap == nil)) && alHas(tmap, b) && ((amap == nil) || (!(alHas(amap, b))))),
				func() any {
					return xanReservedOpP(b)
				},
			)
		},
	)
}

