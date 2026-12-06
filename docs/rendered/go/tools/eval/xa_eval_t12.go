// [Alien pure view (go) | 83 fns, 0 structs | 0 effectful]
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

// Recognizes the reader's spelling of a singleton symbol literal type: `'ok` arrives as `(quote ok)`.
func xaeT12QuoteTypeP(texpr any) bool {
	return (pairp(texpr) &&
		symbolp(alHead(texpr)) &&
		(!(alHead(texpr) == nil)) &&
		alEqual(stringDowncase(alStr(alHead(texpr))), "quote") &&
		pairp(alTail(texpr)) &&
		(alTail(alTail(texpr)) == nil))
}

// Lowercase payload name of a singleton type, or nil when the quoted payload cannot inhabit one
// (a list, string, number, or the reserved nil/t/_ spellings).
func xaeT12SingletonName(texpr any) any {
	p := alHead(alTail(texpr))
	if (symbolp(p) && (!(p == nil))) {
		low := stringDowncase(alStr(p))
		if (alEqual(low, "nil") || alEqual(low, "t") || alEqual(low, "_")) {
			return nil
		} else {
			return low
		}
	} else {
		return nil
	}
}

// Validates a singleton symbol literal type, returning its lowercase name and rejecting every other payload.
func xaeT12ChkSingleton(texpr any) any {
	low := xaeT12SingletonName(texpr)
	if (low == nil) {
		return xaeRaise(alCat("Type error: invalid singleton symbol literal type ", xaeFormatSexp(texpr), " (only a plain symbol inhabits a singleton)"))
	} else {
		return low
	}
}

// Runtime descriptor of a validated singleton symbol literal type.
func xaeT12SingletonPt(texpr any) string {
	return alCat("sym:", xaeT12ChkSingleton(texpr))
}

// Guard for a `sym:<name>` descriptor: only that one symbol inhabits it (symbols are case-insensitive).
func xaeT12SingletonOkP(pt string, v any) bool {
	return (symbolp(v) && (!(v == nil)) && alEqual(stringDowncase(alStr(v)), alSub(pt, 4, alLen(pt))))
}

// Recognizes a length-variable vector descriptor `xlen:<head>:<var>`, built for `(f64-vec N)` with a symbolic N.
func xaeT12LenvarPtP(pt any) bool {
	return (stringp(pt) && alTruthy(xaeStrPfxP(pt, "xlen:")))
}

// Container head name of a length-variable descriptor (`vec`, `f64-vec`, `u8-vec`, ...).
func xaeT12LenvarHead(pt string) string {
	return alSub(pt, 5, stringFind(pt, ":", 5))
}

// Length-variable name carried by a length-variable descriptor.
func xaeT12LenvarVar(pt string) string {
	return alSub(pt, alWrap((stringFind(pt, ":", 5) + 1)), alLen(pt))
}

// Readable spelling of a length-indexed vector type for guard diagnostics.
func xaeT12LenvarName(pt string) string {
	return alCat("(", xaeT12LenvarHead(pt), " ", xaeT12LenvarVar(pt), ")")
}

// Descriptor prefix a resolved concrete length uses, per length-indexed family.
func xaeT12LenPfx(hd string) string {
	if alEqual(hd, "vec") {
		return "vecn:"
	} else {
		return xaeTypedVecPfx(hd)
	}
}

// Builds the erased length-variable descriptor for one length-indexed container head.
func xaeT12LenvarPt(hd string, x any) string {
	return alCat("xlen:", hd, ":", stringDowncase(alStr(x)))
}

// True for a length index spelled as a header type variable rather than an integer literal: a plain symbol that
// is not a builtin type name, so `(vec i64 str)` keeps reporting its own arity error.
func xaeT12LenSymP(x any) bool {
	return (symbolp(x) &&
		(!(x == nil)) &&
		(!(alEq(x, true))) &&
		(!alTruthy(xaeSymBangP(x))) &&
		(!alTruthy(xaeKnownTypeSymP(x))))
}

// Rejects a symbolic length index that no enclosing generic header declares, so a typo never erases silently.
func xaeT12ChkLenvarScope(x any, tpset any, texpr any) any {
	if (alTruthy(xaeT12LenSymP(x)) && (!(alHas(tpset, stringDowncase(alStr(x)))))) {
		return xaeRaise(alCat("Type error: undeclared length variable ", stringDowncase(alStr(x)), " in ", xaeFormatSexp(texpr)))
	} else {
		return true
	}
}

// Element count of any length-indexed container value, or -1 when the value carries no length.
func xaeT12ValLen(v any) int64 {
	if f64Vecp(v) {
		return alLen(v)
	} else if i64Vecp(v) {
		return alLen(v)
	} else if f32Vecp(v) {
		return alLen(v)
	} else if i32Vecp(v) {
		return alLen(v)
	} else if u8Vecp(v) {
		return alLen(v)
	} else if alTruthy(xaePlainVecP(v)) {
		return alLen(v)
	} else {
		return -1
	}
}

// True when any parameter descriptor carries a length variable; the only case the entry equality check runs.
func xaeT12AnyLenvarP(pts any) bool {
	return (pairp(pts) &&
		(alTruthy(xaeT12LenvarPtP(alHead(pts))) || alTruthy(xaeT12AnyLenvarP(alTail(pts)))))
}

// Length bound to a length variable by the first parameter annotated with it, or -1 when none supplies one.
func xaeT12LookupLenvar(var_ string, pts any, vals any) int64 {
	if ((pts == nil) || (vals == nil)) {
		return -1
	} else if (alTruthy(xaeT12LenvarPtP(alHead(pts))) && alEqual(xaeT12LenvarVar(alHead(pts)), var_)) {
		return xaeT12ValLen(alHead(vals))
	} else {
		return xaeT12LookupLenvar(var_, alTail(pts), alTail(vals))
	}
}

// Walks the parameter descriptors once, trapping as soon as two parameters sharing a length variable disagree.
func xaeT12LenvarLoop(pts any, vals any, seen any, cname string) any {
	if ((pts == nil) || (vals == nil)) {
		return true
	} else if (!alTruthy(xaeT12LenvarPtP(alHead(pts)))) {
		return xaeT12LenvarLoop(alTail(pts), alTail(vals), seen, cname)
	} else {
		var_ := xaeT12LenvarVar(alHead(pts))
		l := xaeT12ValLen(alHead(vals))
		prev := alGet(seen, var_)
		if (l < 0) {
			return xaeT12LenvarLoop(alTail(pts), alTail(vals), seen, cname)
		} else if (prev == nil) {
			return xaeT12LenvarLoop(alTail(pts), alTail(vals), alPut(seen, var_, l), cname)
		} else if alEqual(prev, l) {
			return xaeT12LenvarLoop(alTail(pts), alTail(vals), seen, cname)
		} else {
			return xaeRaise(alCat("Type error: length variable ", var_, " in ", cname, ": expected ", alStr(prev), ", got ", alStr(l)))
		}
	}
}

// Entry guard enforcing that every parameter annotated with one length variable has the same length.
func xaeT12CheckLenvars(pts any, vals any, cname string) any {
	if alTruthy(xaeT12AnyLenvarP(pts)) {
		return xaeT12LenvarLoop(pts, vals, map[any]any{}, cname)
	} else {
		return true
	}
}

// Resolves a `-> (f64-vec N)` return descriptor against the call's actual argument lengths so the exit guard
// checks exactly the length the entry guard bound; every other return descriptor passes through untouched.
func xaeT12RtLenvar(rt any, pts any, vals any) any {
	if (!alTruthy(xaeT12LenvarPtP(rt))) {
		return rt
	} else {
		hd := xaeT12LenvarHead(rt)
		l := xaeT12LookupLenvar(xaeT12LenvarVar(rt), pts, vals)
		if (l < 0) {
			return hd
		} else {
			return alCat(xaeT12LenPfx(hd), alStr(l))
		}
	}
}

// Heads that already spell a parameterized constructor or a quoted singleton, so they never base a refinement.
func xaeT12RefineBadHeadP(s string) bool {
	return (alTruthy(xaeBuiltinTypeCtorP(s)) || alTruthy(xaeTypedVecHeadP(s)) || alEqual(s, "quote"))
}

// True when every element of a proper list is a pair, the shape each refinement predicate must have.
func xaeT12AllPairsP(xs any) bool {
	if (xs == nil) {
		return true
	} else if (!pairp(xs)) {
		return nil
	} else if (!pairp(alHead(xs))) {
		return nil
	} else {
		return xaeT12AllPairsP(alTail(xs))
	}
}

// True for a usable refinement binder: a non-nil symbol that is not the reserved nil/t/_ spelling.
func xaeT12BinderP(b any) bool {
	return (symbolp(b) &&
		(!(b == nil)) &&
		alTruthy(func() any {
			s := stringDowncase(alStr(b))
			return ((!(alEqual(s, "t"))) && (!(alEqual(s, "_"))) && (!(alEqual(s, "nil"))))
		}()))
}

// Shape-only refinement test for the `!`-annotation pre-pass, which has no declaration scope to consult.
func xaeT12RefineShapeP(texpr any) bool {
	return (pairp(texpr) &&
		(xaeProperListLenLoop(texpr, 0) >= 3) &&
		symbolp(alHead(texpr)) &&
		(!(alHead(texpr) == nil)) &&
		(!alTruthy(xaeSymBangP(alHead(texpr)))) &&
		(!alTruthy(xaeT12RefineBadHeadP(stringDowncase(alStr(alHead(texpr)))))) &&
		alTruthy(xaeT12BinderP(alHead(alTail(texpr)))) &&
		alTruthy(xaeT12AllPairsP(alTail(alTail(texpr)))))
}

// True when a refinement head names a non-parameterized type: an atomic builtin, a 0-arity user type, or
// another refinement alias.  This is what tells `(i64 p (>= p 0))` apart from `(Map2 k (list v))`.
func xaeT12RefineBaseP(hd any, smap any, tpset any) bool {
	s := stringDowncase(alStr(hd))
	return ((!(alHas(tpset, s))) &&
		(alTruthy(xaeAtomicTypeSymP(hd)) ||
			alTruthy(func() any {
				ar := xaeLookupTdeclArity(s, smap)
				return ((!(ar == nil)) && (ar == 0))
			}())))
}

// Recognizes a Wave-T12 refinement type expression `(Base b p1 ...)` in a declaration scope.
func xaeT12RefineP(texpr any, smap any, tpset any) bool {
	return (alTruthy(xaeT12RefineShapeP(texpr)) && alTruthy(xaeT12RefineBaseP(alHead(texpr), smap, tpset)))
}

// Substitutes a refinement binder throughout a predicate expression, leaving quoted data untouched.
func xaeT12SubstSym(e any, from string, to_2 any) any {
	if (symbolp(e) && (!(e == nil)) && alEqual(stringDowncase(alStr(e)), from)) {
		return to_2
	} else if (pairp(e) &&
		symbolp(alHead(e)) &&
		(!(alHead(e) == nil)) &&
		alEqual(stringDowncase(alStr(alHead(e))), "quote")) {
		return e
	} else if pairp(e) {
		return alCons(xaeT12SubstSym(alHead(e), from, to_2), xaeT12SubstSym(alTail(e), from, to_2))
	} else {
		return e
	}
}

// Renames the binder of every predicate in a refinement's predicate list.
func xaeT12SubstPreds(ps any, from string, to_2 any, acc any) any {
	if (!pairp(ps)) {
		return reverse(acc)
	} else {
		return xaeT12SubstPreds(alTail(ps), from, to_2, alCons(xaeT12SubstSym(alHead(ps), from, to_2), acc))
	}
}

// Merges an expanded base into one refinement: a refined base contributes its own predicates first, renamed to
// this binder, so a chained alias reads as the conjunction of the whole chain with the outermost clause last.
func xaeT12RefineMerge(eb any, b any, preds any, smap any, tpset any) any {
	if alTruthy(xaeT12RefineP(eb, smap, tpset)) {
		return alCons(alHead(eb), alCons(b, append(
			xaeT12SubstPreds(alTail(alTail(eb)), stringDowncase(alStr(alHead(alTail(eb)))), b, nil),
			preds,
		)))
	} else {
		return alCons(eb, alCons(b, preds))
	}
}

// Validates a refinement in a type position: its base must be a legal non-parameterized type, and at least one
// predicate must be present (the shape test already requires each to be a pair).
func xaeT12ValidateRefine(texpr any, smap any, tpset any, effset any) any {
	xaeValidateTypeExpr(alHead(texpr), smap, tpset, effset, nil, nil)
	if pairp(alTail(alTail(texpr))) {
		return true
	} else {
		return xaeRaise(alCat("Type error: refinement ", xaeFormatSexp(texpr), " needs at least one predicate"))
	}
}

// Module-pass check that a refinement head names a non-parameterized type, given the module rewriter's own
// arity maps.  It is what keeps `(Pair2 k (list v))` on a two-parameter type from reading as a refinement.
func xaeT12ModRefineBaseArityP(hd any, typs any, aliases any, modmap any, tpset any) bool {
	s := stringDowncase(alStr(hd))
	return ((!(alHas(tpset, s))) &&
		(alTruthy(xaeAtomicTypeSymP(hd)) ||
			alTruthy(func() any {
				ar := xaeModLookupTypeArity(s, typs, aliases, modmap)
				return ((!(ar == nil)) && (ar == 0))
			}())))
}

// Same check against a module rewrite env, for the type and macro-template rewriters.  The caller gates this
// behind the cheap shape test, so the arity maps are only built for refinement-shaped nodes.
func xaeT12ModRefineBaseP(hd any, tpset any, env any) bool {
	return xaeT12ModRefineBaseArityP(hd, xaeModAllTypesMap(env), alAt(env, 5), alAt(env, 6), tpset)
}

// Cheap pre-test before any alias expansion: only a refinement expression itself, or a symbol naming a
// non-generic alias, can expand into a refinement.  Every other annotation is left alone so a malformed one
// keeps reporting its own diagnostic, in its own order.
func xaeT12MaybeRefinedP(texpr any, smap any, tpset any) bool {
	return (alTruthy(xaeT12RefineP(texpr, smap, tpset)) ||
		(symbolp(texpr) &&
			(!(texpr == nil)) &&
			(!alTruthy(xaeSymBangP(texpr))) &&
			(!(alHas(tpset, stringDowncase(alStr(texpr))))) &&
			alTruthy(func() any {
				arec := xaeLookupAlias(stringDowncase(alStr(texpr)), smap)
				return ((!(arec == nil)) && (alAt(arec, 0) == nil))
			}())))
}

// Expands a surface type and, when it refines a base type, reports (binder-name . predicates); nil otherwise.
func xaeT12RefineOf(texpr any, smap any, tpset any) any {
	if (!(alTruthy(xaeT12MaybeRefinedP(texpr, smap, tpset)))) {
		return nil
	} else {
		et := xaeExpandType(texpr, smap, tpset, map[any]any{}, map[any]any{})
		if alTruthy(xaeT12RefineP(et, smap, tpset)) {
			return alCons(stringDowncase(alStr(alHead(alTail(et)))), alTail(alTail(et)))
		} else {
			return nil
		}
	}
}

// Refinement predicates of a type annotation rewritten onto a concrete name: a parameter, a field, or `result`.
func xaeT12PredsFor(texpr any, smap any, tpset any, to_2 any) any {
	r := xaeT12RefineOf(texpr, smap, tpset)
	if (r == nil) {
		return nil
	} else {
		return xaeT12SubstPreds(alTail(r), alHead(r), to_2, nil)
	}
}

// Conjoins a refinement's predicates into one expression (implicit conjunction), or nil when there are none.
func xaeT12Conj(ps any) any {
	if (ps == nil) {
		return nil
	} else if (alTail(ps) == nil) {
		return alHead(ps)
	} else {
		return alCons(alSym("and"), ps)
	}
}

// Splits a refinement return annotation (`-> Port`, `-> (i64 r (>= r 0))`) into its base type and the
// conjunction of its predicates over `result`; nil when the annotation carries no refinement at all.
func xaeT12RetRefine(rawret any, smap any, tpset any) any {
	ps := xaeT12PredsFor(rawret, smap, tpset, alSym("result"))
	if (ps == nil) {
		return nil
	} else {
		return alCons(func() any { if alTruthy(xaeT12RefineP(rawret, smap, tpset)) { return alHead(rawret) }; return rawret }(), xaeT12Conj(ps))
	}
}

// Constructor `requires` clauses for a declaration's fields: each refined field's predicates rewritten onto that
// field's own constructor parameter, in field order.
func xaeT12FieldReqs(rawFields any, fields any, smap any, tpset any) any {
	if ((!pairp(rawFields)) || (!pairp(fields))) {
		return nil
	} else {
		return append(
			func() any { if (pairp(alHead(rawFields)) && pairp(alTail(alHead(rawFields)))) { return xaeT12PredsFor(alHead(alTail(alHead(rawFields))), smap, tpset, alHead(fields)) }; return nil }(),
			xaeT12FieldReqs(alTail(rawFields), alTail(fields), smap, tpset),
		)
	}
}

// Per-field `requires` clauses for the generated functional updaters, rewritten onto the updater's `nv` parameter.
func xaeT12FieldUpdReqs(rawFields any, smap any, tpset any) any {
	if (!pairp(rawFields)) {
		return nil
	} else {
		return alCons(func() any { if (pairp(alHead(rawFields)) && pairp(alTail(alHead(rawFields)))) { return xaeT12PredsFor(alHead(alTail(alHead(rawFields))), smap, tpset, alSym("nv")) }; return nil }(), xaeT12FieldUpdReqs(alTail(rawFields), smap, tpset))
	}
}

// True when a lowercase name is one of a closed union's singleton members.
func xaeT12MemP(s string, mems any) bool {
	return (pairp(mems) && (alEqual(alHead(mems), s) || alTruthy(xaeT12MemP(s, alTail(mems)))))
}

// Members of a closed union that no `case` arm key covers, in declaration order.
func xaeT12Missing(mems any, keys any, acc any) any {
	if (!pairp(mems)) {
		return reverse(acc)
	} else if alTruthy(xaeT12MemP(alHead(mems), keys)) {
		return xaeT12Missing(alTail(mems), keys, acc)
	} else {
		return xaeT12Missing(alTail(mems), keys, alCons(alHead(mems), acc))
	}
}

// Renders a singleton member list as the `'get | 'post` spelling used in every T12 case diagnostic.
func xaeT12MemsName(mems any, acc string) string {
	if (!pairp(mems)) {
		return acc
	} else {
		return xaeT12MemsName(
			alTail(mems),
			func() any { if alEqual(acc, "") { return alCat("'", alHead(mems)) }; return alCat(acc, " | '", alHead(mems)) }(),
		)
	}
}

// Collects the singleton member names of a closed union, or nil when any member is not a singleton (a mixed
// union such as `(or 'ok str)` is deliberately not exhaustiveness-checked).
func xaeT12SingletonMembers(ms any, acc any) any {
	if (!pairp(ms)) {
		return reverse(acc)
	} else if (!alTruthy(xaeT12QuoteTypeP(alHead(ms)))) {
		return nil
	} else {
		nm := xaeT12SingletonName(alHead(ms))
		if (nm == nil) {
			return nil
		} else {
			return xaeT12SingletonMembers(alTail(ms), alCons(nm, acc))
		}
	}
}

// Static type of one annotation for the T12 audits: a closed singleton union, a declared struct/ADT, or nil.
func xaeT12StaticTy(texpr any, smap any, tpset any, noms any) any {
	et := xaeExpandType(texpr, smap, tpset, map[any]any{}, map[any]any{})
	if alTruthy(xaeT12QuoteTypeP(et)) {
		nm := xaeT12SingletonName(et)
		if (nm == nil) {
			return nil
		} else {
			return alCons(alSym("syms"), []any{nm})
		}
	} else if (pairp(et) &&
		symbolp(alHead(et)) &&
		(!(alHead(et) == nil)) &&
		alEqual(stringDowncase(alStr(alHead(et))), "or")) {
		ms := xaeT12SingletonMembers(alTail(et), nil)
		if (ms == nil) {
			nm := xaeT12UnionNom(alTail(et), noms)
			if (nm == nil) {
				return nil
			} else {
				return alCons(alSym("nom"), nm)
			}
		} else {
			return alCons(alSym("syms"), ms)
		}
	} else if (symbolp(et) && (!(et == nil)) && alHas(noms, stringDowncase(alStr(et)))) {
		return alCons(alSym("nom"), stringDowncase(alStr(et)))
	} else {
		return nil
	}
}

// First declared struct or ADT member of a closed union, so narrowing a union away is not a back door into a
// struct value: the store seal fires on `(or Pt1 Pt2)` exactly as it does on `Pt1`.
func xaeT12UnionNom(ms any, noms any) any {
	if (!pairp(ms)) {
		return nil
	} else if (symbolp(alHead(ms)) &&
		(!(alHead(ms) == nil)) &&
		alHas(noms, stringDowncase(alStr(alHead(ms))))) {
		return stringDowncase(alStr(alHead(ms)))
	} else {
		return xaeT12UnionNom(alTail(ms), noms)
	}
}

func xaeT12CaseKeys(cls any, acc any, dflt any) (any, any) {
	if (!pairp(cls)) {
		return reverse(acc), dflt
	} else {
		cl := alHead(cls)
		if (!pairp(cl)) {
			return xaeT12CaseKeys(alTail(cls), acc, dflt)
		} else {
			chd := alHead(cl)
			if (symbolp(chd) &&
				(!(chd == nil)) &&
				alTruthy(func() any {
					s := stringDowncase(alStr(chd))
					return (alEqual(s, "else") || alEqual(s, "t"))
				}())) {
				return xaeT12CaseKeys(alTail(cls), acc, true)
			} else if pairp(chd) {
				return xaeT12CaseKeys(alTail(cls), xaeRevAppend(chd, acc), dflt)
			} else if (chd == nil) {
				return xaeT12CaseKeys(alTail(cls), acc, dflt)
			} else {
				return xaeT12CaseKeys(alTail(cls), alCons(chd, acc), dflt)
			}
		}
	}
}

// Rejects the `(quote s)` key spelling: `case` datums are unevaluated, so it compares against a two-element
// list and can never match the symbol the scrutinee holds.
func xaeT12RejectQuotedKey(k any) any {
	nm := xaeT12SingletonName(k)
	return xaeRaise(alCat("Type error: case key ", xaeFormatSexp(k), " never matches a symbol (case keys are unevaluated datums); write the bare key (", func() any { if (nm == nil) { return "sym" }; return nm }(), ")"))
}

// Checks each `case` key of a closed singleton-union scrutinee: non-members are unreachable and repeats are
// duplicates, whether they repeat across arms or inside one arm's key list. `open` (a catch-all over a lone
// singleton, matching the compiler's open dispatch) skips the reachability test but still rejects quoted
// and repeated keys.
func xaeT12ChkCaseKeys(keys any, mems any, seen any, open any) any {
	if (!pairp(keys)) {
		return true
	} else {
		k := alHead(keys)
		if alTruthy(xaeT12QuoteTypeP(k)) {
			return xaeT12RejectQuotedKey(k)
		} else if (alTruthy(open) && (!(symbolp(k) && (!(k == nil))))) {
			return xaeT12ChkCaseKeys(alTail(keys), mems, seen, open)
		} else if (!(symbolp(k) && (!(k == nil)))) {
			return xaeRaise(alCat("Type error: unreachable case arm key ", xaeFormatSexp(k), ": not a member of ", xaeT12MemsName(mems, "")))
		} else if alHas(seen, stringDowncase(alStr(k))) {
			return xaeRaise(alCat("Type error: duplicate case arm key '", stringDowncase(alStr(k))))
		} else if ((!alTruthy(open)) && (!(alTruthy(xaeT12MemP(stringDowncase(alStr(k)), mems))))) {
			return xaeRaise(alCat("Type error: unreachable case arm key '", stringDowncase(alStr(k)), ": not a member of ", xaeT12MemsName(mems, "")))
		} else {
			return xaeT12ChkCaseKeys(alTail(keys), mems, alPut(seen, stringDowncase(alStr(k)), true), open)
		}
	}
}

// Lowercase names of the collected `case` keys, for the coverage comparison against the union's members.
func xaeT12KeyNames(keys any, acc any) any {
	if (!pairp(keys)) {
		return reverse(acc)
	} else {
		return xaeT12KeyNames(alTail(keys), alCons(stringDowncase(alStr(alHead(keys))), acc))
	}
}

// Full static audit of one `case` over a closed singleton union: key legality, then coverage when no default arm
// absorbs the remaining members. Like the compiler, a catch-all over a lone singleton is an open dispatch
// (that singleton may be a literal or an `(eq x 'a)` narrowing), so only a 2+ member union keeps reachability.
func xaeT12ChkCaseArms(mems any, cls any) any {
	keys, dflt := xaeT12CaseKeys(cls, nil, nil)
	xaeT12ChkCaseKeys(
		keys,
		mems,
		map[any]any{},
		alAnd(dflt, func() any { return (!pairp(alTail(mems))) }),
	)
	if alTruthy(dflt) {
		return true
	} else {
		miss := xaeT12Missing(mems, xaeT12KeyNames(keys, nil), nil)
		if (miss == nil) {
			return true
		} else {
			return xaeRaise(alCat("Type error: non-exhaustive case over ", xaeT12MemsName(mems, ""), ": missing ", xaeT12MemsName(miss, "")))
		}
	}
}

// Looks up the audited static type a name carries in the current scope, or nil for anything untracked.
func xaeT12EnvTy(x any, env any) any {
	if (symbolp(x) && (!(x == nil))) {
		return alGet(env, stringDowncase(alStr(x)))
	} else {
		return nil
	}
}

// Walks a list of expressions for the T12 static audits.
func xaeT12WalkList(xs any, env any, noms any, smap any) any {
	if pairp(xs) {
		xaeT12Walk(alHead(xs), env, noms, smap)
		return xaeT12WalkList(alTail(xs), env, noms, smap)
	} else {
		return true
	}
}

// Records one typed binder's audited static type, forgetting any outer name it shadows.
func xaeT12BindOne(p any, env any, noms any, smap any, tpset any) any {
	if (symbolp(p) && (!(p == nil))) {
		return alPut(env, stringDowncase(alStr(p)), nil)
	} else if (pairp(p) && symbolp(alHead(p)) && (!(alHead(p) == nil)) && pairp(alTail(p))) {
		return alPut(env, stringDowncase(alStr(alHead(p))), xaeT12StaticTy(alHead(alTail(p)), smap, tpset, noms))
	} else {
		return env
	}
}

// Extends a scope with every binder of a parameter or binder list, typed entries included.
func xaeT12BindParams(ps any, env any, noms any, smap any, tpset any) any {
	if (!pairp(ps)) {
		return env
	} else {
		return xaeT12BindParams(
			alTail(ps),
			xaeT12BindOne(alHead(ps), env, noms, smap, tpset),
			noms,
			smap,
			tpset,
		)
	}
}

// Audits a `def`/`def-`/`defun`/`defun-local` body under a scope built from its typed parameters.
func xaeT12WalkDef(args any, env any, noms any, smap any) any {
	if ((!pairp(args)) || (!pairp(alTail(args)))) {
		return true
	} else {
		hinfo := xaeParseFnHdr(alHead(args))
		tpset := alAt(hinfo, 2)
		return xaeT12WalkList(
			alTail(alTail(args)),
			xaeT12BindParams(alHead(alTail(args)), env, noms, smap, tpset),
			noms,
			smap,
		)
	}
}

// Audits a `lambda` body under a scope extended with its own binders.
func xaeT12WalkLambda(args any, env any, noms any, smap any) any {
	if (!pairp(args)) {
		return true
	} else {
		return xaeT12WalkList(
			alTail(args),
			xaeT12BindParams(alHead(args), env, noms, smap, map[any]any{}),
			noms,
			smap,
		)
	}
}

// Audits `let` / `let*` / `par-let`: initializers in the outer scope, the body under the extended one.
func xaeT12WalkLet(args any, env any, noms any, smap any) any {
	if (!pairp(args)) {
		return true
	} else {
		xaeT12WalkBndInits(alHead(args), env, noms, smap)
		return xaeT12WalkList(alTail(args), xaeT12BindBnds(alHead(args), env, noms, smap), noms, smap)
	}
}

// Walks the initializer expressions of a binding list.
func xaeT12WalkBndInits(bnds any, env any, noms any, smap any) any {
	if (!pairp(bnds)) {
		return true
	} else {
		if pairp(alHead(bnds)) {
			xaeT12WalkList(alTail(alHead(bnds)), env, noms, smap)
		} else {
			_ = true
		}
		return xaeT12WalkBndInits(alTail(bnds), env, noms, smap)
	}
}

// Extends a scope with every binding-list left-hand side, typed `(x T)` forms included.
func xaeT12BindBnds(bnds any, env any, noms any, smap any) any {
	if (!pairp(bnds)) {
		return env
	} else {
		return xaeT12BindBnds(
			alTail(bnds),
			func() any { if pairp(alHead(bnds)) { return xaeT12BindOne(alHead(alHead(bnds)), env, noms, smap, map[any]any{}) }; return env }(),
			noms,
			smap,
		)
	}
}

// Audits `bind` / `mv-let`: the producer in the outer scope, the body under the extended one.
func xaeT12WalkBind(args any, env any, noms any, smap any) any {
	if ((!pairp(args)) || (!pairp(alTail(args)))) {
		return true
	} else {
		xaeT12Walk(alHead(alTail(args)), env, noms, smap)
		return xaeT12WalkList(
			alTail(alTail(args)),
			xaeT12BindParams(alHead(args), env, noms, smap, map[any]any{}),
			noms,
			smap,
		)
	}
}

// Walks only the bodies of clause lists whose binders this audit does not model, with a cleared scope so a
// pattern variable can never be mistaken for an outer binding.
func xaeT12WalkClBodies(cls any, env any, noms any, smap any, clear_2 bool) any {
	if (!pairp(cls)) {
		return true
	} else {
		if pairp(alHead(cls)) {
			xaeT12WalkList(
				alTail(alHead(cls)),
				func() any { if alTruthy(clear_2) { return map[any]any{} }; return env }(),
				noms,
				smap,
			)
		} else {
			_ = true
		}
		return xaeT12WalkClBodies(alTail(cls), env, noms, smap, clear_2)
	}
}

// Audits one `case`: its scrutinee, the arm keys when the scrutinee has a closed singleton-union type, and
// every arm body.
func xaeT12WalkCase(args any, env any, noms any, smap any) any {
	if (!pairp(args)) {
		return true
	} else {
		ty := xaeT12EnvTy(alHead(args), env)
		xaeT12Walk(alHead(args), env, noms, smap)
		if (pairp(ty) && alEq(alHead(ty), alSym("syms"))) {
			xaeT12ChkCaseArms(alTail(ty), alTail(args))
		} else {
			_ = true
		}
		return xaeT12WalkClBodies(alTail(args), env, noms, smap, nil)
	}
}

// Statically rejects `(vec-set s i v)` / `(put s i v)` on a value whose static type is a declared struct or
// ADT (a closed union with such a member included): structs are vectors at run time, so the write would reach
// a field slot past its declared type and its invariant.  The seal is unconditional, matching the compiler,
// `alien-verify` and `alien-lean`.
func xaeT12WalkStore(op any, args any, env any, noms any, smap any) any {
	ty := func() any { if pairp(args) { return xaeT12EnvTy(alHead(args), env) }; return nil }()
	if (pairp(ty) && alEq(alHead(ty), alSym("nom"))) {
		xaeRaise(alCat("Type error: ", alCat(op, alCat(" on a value of struct or ADT type ", alCat(alTail(ty), " is not allowed (it would bypass that type's declared field invariants)")))))
	} else {
		_ = true
	}
	return xaeT12WalkList(args, env, noms, smap)
}

// Walks one expression for the Wave-T12 static audits, threading the scope of names whose static type is a
// closed singleton union or a declared struct/ADT.
func xaeT12Walk(e any, env any, noms any, smap any) any {
	if (!pairp(e)) {
		return true
	} else if (!(symbolp(alHead(e)) && (!(alHead(e) == nil)))) {
		return xaeT12WalkList(e, env, noms, smap)
	} else {
		hn := stringDowncase(alStr(alHead(e)))
		args := alTail(e)
		if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit") || alEqual(hn, "quasiquote")) {
			return true
		} else if (alEqual(hn, "def") ||
			alEqual(hn, "def-") ||
			alEqual(hn, "defun") ||
			alEqual(hn, "defun-local")) {
			return xaeT12WalkDef(args, env, noms, smap)
		} else if alEqual(hn, "lambda") {
			return xaeT12WalkLambda(args, env, noms, smap)
		} else if (alEqual(hn, "let") || alEqual(hn, "let*") || alEqual(hn, "par-let")) {
			return xaeT12WalkLet(args, env, noms, smap)
		} else if (alEqual(hn, "bind") || alEqual(hn, "mv-let")) {
			return xaeT12WalkBind(args, env, noms, smap)
		} else if alEqual(hn, "case") {
			return xaeT12WalkCase(args, env, noms, smap)
		} else if alEqual(hn, "vec-set") {
			return xaeT12WalkStore("vec-set", args, env, noms, smap)
		} else if alEqual(hn, "put") {
			return xaeT12WalkStore("put", args, env, noms, smap)
		} else if alEqual(hn, "match") {
			if pairp(args) {
				xaeT12Walk(alHead(args), env, noms, smap)
			} else {
				_ = true
			}
			return xaeT12WalkClBodies(alTail(args), env, noms, smap, true)
		} else if alEqual(hn, "recv-match") {
			return xaeT12WalkClBodies(args, env, noms, smap, true)
		} else if (alEqual(hn, "struct") ||
			alEqual(hn, "defstruct") ||
			alEqual(hn, "data") ||
			alEqual(hn, "type") ||
			alEqual(hn, "trait") ||
			alEqual(hn, "export") ||
			alEqual(hn, "import") ||
			alEqual(hn, "defmacro")) {
			return true
		} else {
			return xaeT12WalkList(args, env, noms, smap)
		}
	}
}

// True when one field spec declares a refinement invariant, descending through grouped field lists and `data`
// variant specs.
func xaeT12FieldRefinedP(sp any, smap any) any {
	if (!pairp(sp)) {
		return nil
	} else if (symbolp(alHead(sp)) &&
		(!(alHead(sp) == nil)) &&
		pairp(alTail(sp)) &&
		(alTail(alTail(sp)) == nil)) {
		return (!(xaeT12RefineOf(alHead(alTail(sp)), smap, map[any]any{}) == nil))
	} else {
		return xaeT12AnyRefinedFieldP(sp, smap)
	}
}

// True when any element of a field or variant list declares a refinement invariant.
func xaeT12AnyRefinedFieldP(xs any, smap any) bool {
	if (!pairp(xs)) {
		return nil
	} else if alTruthy(xaeT12FieldRefinedP(alHead(xs), smap)) {
		return true
	} else {
		return xaeT12AnyRefinedFieldP(alTail(xs), smap)
	}
}

// Collects the lowercase names of every declared struct and ADT: the Wave-T12 struct-write seal is
// unconditional, so a `vec-set` into any value whose static type is a declared `struct` or `data` type is
// rejected here exactly as the compiler, `alien-verify` and `alien-lean` reject it, whether or not the
// declaration carries a refinement field invariant.
func xaeT12CollectNoms(forms any, acc any, smap any) any {
	if (!pairp(forms)) {
		return acc
	} else {
		f := alHead(forms)
		if (!(pairp(f) && symbolp(alHead(f)) && (!(alHead(f) == nil)))) {
			return xaeT12CollectNoms(alTail(forms), acc, smap)
		} else {
			hn := stringDowncase(alStr(alHead(f)))
			if ((alEqual(hn, "progn") || alEqual(hn, "module")) && alTruthy(xaeProperListP(f))) {
				return xaeT12CollectNoms(alTail(forms), xaeT12CollectNoms(alTail(f), acc, smap), smap)
			} else if (alEqual(hn, "__xa_mod_top") && (xaeProperListLenLoop(f, 0) >= 3)) {
				return xaeT12CollectNoms(alTail(forms), xaeT12CollectNoms([]any{nth(2, f)}, acc, smap), smap)
			} else if ((alEqual(hn, "struct") || alEqual(hn, "defstruct") || alEqual(hn, "data")) && pairp(alTail(f))) {
				return xaeT12CollectNoms(alTail(forms), xaeT12AddNom(alHead(alTail(f)), acc), smap)
			} else {
				return xaeT12CollectNoms(alTail(forms), acc, smap)
			}
		}
	}
}

// Records one declaration header's lowercase type name, accepting both plain and generic `(Name T ...)` headers.
func xaeT12AddNom(hdr any, acc any) any {
	if (symbolp(hdr) && (!(hdr == nil))) {
		return alPut(acc, stringDowncase(alStr(hdr)), true)
	} else if (pairp(hdr) && symbolp(alHead(hdr)) && (!(alHead(hdr) == nil))) {
		return alPut(acc, stringDowncase(alStr(alHead(hdr))), true)
	} else {
		return acc
	}
}

// Node budget of the free-variable scan of an alias predicate; a predicate past the budget is accepted, so
// the check never turns a pathological but legal predicate into an evaluation error.  Mirrors
// `xa-ref-fv-lim` in `src/xa_comp_refine.aln`.
func xaeT12FvLim() any {
	return 2048
}

// Binding special forms the free-variable scan models exactly.
func xaeT12FvBinderHeadP(s string) bool {
	return (alEqual(s, "let") || alEqual(s, "let*") || alEqual(s, "lambda"))
}

// Binding forms the scan does not model; meeting one makes the whole predicate pass unchecked rather than
// risk rejecting a name those forms bind.
func xaeT12FvOpaqueHeadP(s string) bool {
	return (alEqual(s, "bind") ||
		alEqual(s, "mv-let") ||
		alEqual(s, "match") ||
		alEqual(s, "recv-match") ||
		alEqual(s, "par-let") ||
		alEqual(s, "with-arena") ||
		alEqual(s, "case") ||
		alEqual(s, "quote") ||
		alEqual(s, "for"))
}

// Names that are values in their own right rather than references: `t`, `nil`, `_`, a keyword, an effect token.
func xaeT12FvLiteralSymP(x any) bool {
	return ((x == nil) ||
		alEq(x, true) ||
		alTruthy(func() any {
			s := stringDowncase(alStr(x))
			return (alEqual(s, "t") ||
				alEqual(s, "nil") ||
				alEqual(s, "_") ||
				((alLen(s) > 0) && ((alAt(s, 0) == 58) || (alAt(s, 0) == 33))))
		}()))
}

// Name bound by one `let` binding or `lambda` parameter entry (`x`, `(x e)`, `((x T) e)`, `(x T pred)`).
func xaeT12FvBndName(b any) any {
	if symbolp(b) {
		return b
	} else if (!pairp(b)) {
		return nil
	} else if symbolp(alHead(b)) {
		return alHead(b)
	} else if (pairp(alHead(b)) && symbolp(alHead(alHead(b)))) {
		return alHead(alHead(b))
	} else {
		return nil
	}
}

// Adds every name a binding or parameter list introduces to the scope map.
func xaeT12FvAddNames(bs any, sc any) any {
	if (!pairp(bs)) {
		return sc
	} else {
		nm := xaeT12FvBndName(alHead(bs))
		return xaeT12FvAddNames(
			alTail(bs),
			func() any { if (symbolp(nm) && (!(nm == nil))) { return alPut(sc, stringDowncase(alStr(nm)), true) }; return sc }(),
		)
	}
}

// Pushes every initializer expression of a `let` binding list onto the scan worklist under scope `sc`.
func xaeT12FvPushInits(bs any, sc any, stk any) any {
	if (!pairp(bs)) {
		return stk
	} else {
		b := alHead(bs)
		return xaeT12FvPushInits(
			alTail(bs),
			sc,
			func() any { if (pairp(b) && pairp(alTail(b))) { return alCons(alCons(nth(1, b), sc), stk) }; return stk }(),
		)
	}
}

// Pushes every form of a body list onto the scan worklist under scope `sc`.
func xaeT12FvPushBody(es any, sc any, stk any) any {
	if (!pairp(es)) {
		return stk
	} else {
		return xaeT12FvPushBody(alTail(es), sc, alCons(alCons(alHead(es), sc), stk))
	}
}

// Body forms of a `lambda`, skipping the parameter list and an optional `-> RetType` annotation, whose two
// tokens are types rather than expressions.
func xaeT12FvLamBody(e any) any {
	rest := alTail(alTail(e))
	if (pairp(rest) &&
		symbolp(alHead(rest)) &&
		(!(alHead(rest) == nil)) &&
		alEqual(stringDowncase(alStr(alHead(rest))), "->")) {
		return alTail(alTail(rest))
	} else {
		return rest
	}
}

// Worklist scan of an alias predicate rejecting any free value name: only the alias binder, a name bound
// inside the predicate and a call head (a function name) may appear.  A refined alias is expanded at every
// use site, so a free name would silently capture whatever the use site happens to bind under that name
// (`(type EqY (i64 p (= p y)))` used on `(def f ((x EqY) (y i64)) ...)` would read the caller's `y`).
func xaeT12FvScan(stk any, bsym any, ctx string, n int64) any {
	if (!pairp(stk)) {
		return true
	} else if (n > xaeT12FvLim()) {
		return true
	} else {
		it := alHead(stk)
		e := alHead(it)
		sc := alTail(it)
		rem := alTail(stk)
		if alTruthy(xaeT12FvLiteralSymP(e)) {
			return xaeT12FvScan(rem, bsym, ctx, alWrap((n + 1)))
		} else if symbolp(e) {
			if (alEqual(stringDowncase(alStr(e)), stringDowncase(alStr(bsym))) ||
				alHas(sc, stringDowncase(alStr(e)))) {
				return xaeT12FvScan(rem, bsym, ctx, alWrap((n + 1)))
			} else {
				return xaeRaise(alCat("Type error: refinement predicate in ", alCat(ctx, alCat(" references free variable ", alCat(alStr(e), alCat("; only the binder ", alCat(alStr(bsym), " and function names may appear")))))))
			}
		} else if (!pairp(e)) {
			return xaeT12FvScan(rem, bsym, ctx, alWrap((n + 1)))
		} else if (!alTruthy(xaeProperListP(e))) {
			return xaeT12FvScan(rem, bsym, ctx, alWrap((n + 1)))
		} else if (!symbolp(alHead(e))) {
			return xaeT12FvScan(xaeT12FvPushBody(e, sc, rem), bsym, ctx, alWrap((n + 1)))
		} else if alTruthy(xaeT12FvOpaqueHeadP(stringDowncase(alStr(alHead(e))))) {
			return true
		} else if alTruthy(xaeT12FvBinderHeadP(stringDowncase(alStr(alHead(e))))) {
			hs := stringDowncase(alStr(alHead(e)))
			bs := nth(1, e)
			nsc := xaeT12FvAddNames(bs, sc)
			if alEqual(hs, "lambda") {
				return xaeT12FvScan(xaeT12FvPushBody(xaeT12FvLamBody(e), nsc, rem), bsym, ctx, alWrap((n + 1)))
			} else {
				return xaeT12FvScan(
					xaeT12FvPushInits(
						bs,
						func() any { if alEqual(hs, "let") { return sc }; return nsc }(),
						xaeT12FvPushBody(alTail(alTail(e)), nsc, rem),
					),
					bsym,
					ctx,
					alWrap((n + 1)),
				)
			}
		} else {
			return xaeT12FvScan(xaeT12FvPushBody(alTail(e), sc, rem), bsym, ctx, alWrap((n + 1)))
		}
	}
}

// Runs the free-variable check over every predicate of one refined alias.
func xaeT12FvChkPreds(ps any, bsym any, ctx string) any {
	if (!pairp(ps)) {
		return true
	} else {
		_r := xaeT12FvScan([]any{alCons(alHead(ps), map[any]any{})}, bsym, ctx, 0)
		return xaeT12FvChkPreds(alTail(ps), bsym, ctx)
	}
}

// Checks one `(type Name Target)` form: a refined target may only constrain its own binder, so a predicate
// naming anything else is rejected before the alias can capture it at a use site, and a predicate that names
// a refined alias (its own or another's) is refused rather than re-entering the alias being expanded.
func xaeT12ChkAliasFv(f any, smap any, rtab any) any {
	if (!(pairp(f) && (xaeProperListLenLoop(f, 0) == 3) && alTruthy(xaeT12RefineShapeP(nth(2, f))))) {
		return true
	} else {
		tgt := nth(2, f)
		hdr := nth(1, f)
		nm := func() any {
			if (symbolp(hdr) && (!(hdr == nil))) {
				return stringDowncase(alStr(hdr))
			} else if (pairp(hdr) && symbolp(alHead(hdr)) && (!(alHead(hdr) == nil))) {
				return stringDowncase(alStr(alHead(hdr)))
			} else {
				return ""
			}
		}()
		tpset := func() any { if (pairp(hdr) && alTruthy(xaeProperListP(hdr))) { return xaeTparamSet(alTail(hdr), map[any]any{}) }; return map[any]any{} }()
		if (!(alTruthy(xaeT12RefineBaseP(alHead(tgt), smap, tpset)))) {
			return true
		} else {
			hit := xaeT12NamesAlias(alTail(alTail(tgt)), rtab, stringDowncase(alStr(alHead(alTail(tgt)))))
			if (hit == nil) {
				return xaeT12FvChkPreds(alTail(alTail(tgt)), alHead(alTail(tgt)), alCat("type ", nm))
			} else {
				return xaeRaise(alCat("Type error: refinement predicate of ", alCat(nm, alCat(" may not name the refined type alias ", hit))))
			}
		}
	}
}

// First refined-alias name mentioned anywhere inside a predicate, in a value or a type position alike; such a
// predicate would re-enter the alias being expanded, so it fails closed instead of growing without bound.
// The refinement's own binder is exempt: it is a local binding that may legally share an alias's spelling.
func xaeT12NamesAlias(e any, rtab any, bnd string) any {
	if (symbolp(e) &&
		(!(e == nil)) &&
		(!(alEqual(stringDowncase(alStr(e)), bnd))) &&
		alHas(rtab, stringDowncase(alStr(e)))) {
		return stringDowncase(alStr(e))
	} else if (!pairp(e)) {
		return nil
	} else {
		hd := xaeT12NamesAlias(alHead(e), rtab, bnd)
		if (hd == nil) {
			return xaeT12NamesAlias(alTail(e), rtab, bnd)
		} else {
			return hd
		}
	}
}

// Collects the lowercase name of every refined `(type Name (Base b pred ...))` alias in a program, so the
// self-reference check knows which names re-enter a refinement.
func xaeT12CollectRefAliases(forms any, smap any, acc any) any {
	if (!pairp(forms)) {
		return acc
	} else {
		f := alHead(forms)
		if (!(pairp(f) && symbolp(alHead(f)) && (!(alHead(f) == nil)))) {
			return xaeT12CollectRefAliases(alTail(forms), smap, acc)
		} else {
			hn := stringDowncase(alStr(alHead(f)))
			if ((alEqual(hn, "progn") || alEqual(hn, "module")) && alTruthy(xaeProperListP(f))) {
				return xaeT12CollectRefAliases(alTail(forms), smap, xaeT12CollectRefAliases(alTail(f), smap, acc))
			} else if (alEqual(hn, "__xa_mod_top") && (xaeProperListLenLoop(f, 0) >= 3)) {
				return xaeT12CollectRefAliases(
					alTail(forms),
					smap,
					xaeT12CollectRefAliases([]any{nth(2, f)}, smap, acc),
				)
			} else if (alEqual(hn, "type") &&
				(xaeProperListLenLoop(f, 0) == 3) &&
				alTruthy(xaeT12RefineShapeP(nth(2, f)))) {
				return xaeT12CollectRefAliases(alTail(forms), smap, xaeT12AddNom(nth(1, f), acc))
			} else {
				return xaeT12CollectRefAliases(alTail(forms), smap, acc)
			}
		}
	}
}

// Walks a whole expanded program applying the alias capture check to every `(type ...)` declaration, inside
// `progn`, `module` and rewritten `__xa_mod_top` wrappers alike.
func xaeT12ChkAliases(forms any, smap any, rtab any) any {
	if (!pairp(forms)) {
		return true
	} else {
		f := alHead(forms)
		if (pairp(f) && symbolp(alHead(f)) && (!(alHead(f) == nil))) {
			hn := stringDowncase(alStr(alHead(f)))
			if ((alEqual(hn, "progn") || alEqual(hn, "module")) && alTruthy(xaeProperListP(f))) {
				xaeT12ChkAliases(alTail(f), smap, rtab)
			} else if (alEqual(hn, "__xa_mod_top") && (xaeProperListLenLoop(f, 0) >= 3)) {
				xaeT12ChkAliases([]any{nth(2, f)}, smap, rtab)
			} else if alEqual(hn, "type") {
				xaeT12ChkAliasFv(f, smap, rtab)
			} else {
				_ = true
			}
		} else {
			_ = true
		}
		return xaeT12ChkAliases(alTail(forms), smap, rtab)
	}
}

// Runs the Wave-T12 static audits over a whole expanded program, after type declarations are prescanned and
// every annotation has already been validated.
func xaeT12StaticProgram(forms any, smap any) any {
	xaeT12ChkAliases(forms, smap, xaeT12CollectRefAliases(forms, smap, map[any]any{}))
	return xaeT12WalkList(forms, map[any]any{}, xaeT12CollectNoms(forms, map[any]any{}, smap), smap)
}

