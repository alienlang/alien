// [Alien pure view (go) | 100 fns, 0 structs | 0 effectful]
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

// Pairs an error message with the failure convention the pass uses throughout.
// local
func xalT12Err(msg string) struct{ Head bool; Tail any } {
	return struct{ Head bool; Tail any }{Head: nil, Tail: msg}
}

// Is this top-level form a function declaration the pass must rewrite?
// local
func xalT12DefunFormP(f any) bool {
	return (pairp(f) &&
		alTruthy(xalProperListP(f)) &&
		(xalProperListLen(f) >= 4) &&
		(alTruthy(xalnTagP(f, alSym("def"))) ||
			alTruthy(xalnTagP(f, alSym("def-"))) ||
			alTruthy(xalnTagP(f, alSym("defun"))) ||
			alTruthy(xalnTagP(f, alSym("defun-local")))))
}

// Lowercased head name of a top-level form, or the empty string for anything unreadable.
// local
func xalT12HeadName(f any) string {
	if (pairp(f) &&
		alTruthy(xalProperListP(f)) &&
		symbolp(alHead(f)) &&
		(!(alHead(f) == nil)) &&
		(!(alEq(alHead(f), true)))) {
		return stringDowncase(alStr(alHead(f)))
	} else {
		return ""
	}
}

// A declaration is pure when it carries no capability spec or an explicitly pure one; only a pure
// function may ASSUME an implicit precondition, matching the existing literal length-index gate.
// local
func xalT12PureP(hascap bool, rawcap any) bool {
	if (hascap == nil) {
		return true
	} else {
		cv := xalParseFnCapSpec(rawcap)
		return ((!(cv == nil)) && alEq(alAt(cv, 0), alSym("pure")))
	}
}

// Classifies a 0-arity `(type N target)` target as a Wave-T12 declaration: a closed singleton
// symbol union, a refinement, or nil when the target belongs to the existing alias machinery.
// local
func xalT12AliasKind(target any, tmap any) *AlSym {
	if (!(xalT12SymsetKind(target) == nil)) {
		return alSym("symset")
	} else if alTruthy(xalT12RefineFormP(target, tmap)) {
		return alSym("refine")
	} else {
		return nil
	}
}

// Collects the Wave-T12 alias declarations, keyed by name, and reports the malformed spellings
// (a bad quoted datum, a one-arm union, a duplicate member, a zero-predicate refinement).
// local
func xalT12CollectAliases(forms any, tmap any, acc map[any]any) struct{ Head bool; Tail any } {
	if (!pairp(forms)) {
		return struct{ Head bool; Tail any }{Head: true, Tail: acc}
	} else {
		f := alHead(forms)
		if (!(alEqual(xalT12HeadName(f), "type") &&
			(xalProperListLen(f) == 3) &&
			symbolp(alHead(alTail(f))) &&
			(!(alHead(alTail(f)) == nil)))) {
			return xalT12CollectAliases(alTail(forms), tmap, acc)
		} else {
			nm := alHead(alTail(f))
			target := nth(2, f)
			serr := xalT12SymtypeError(target)
			oerr := func() any { if alTruthy(xalT12RefineFormP(target, tmap)) { return xalT12RefineOpenError(target) }; return nil }()
			if (!(serr == nil)) {
				return xalT12Err(serr)
			} else if alTruthy(xalT12RefineZeroPredP(target, tmap)) {
				return xalT12Err(alCat("Type error: refinement type alias ", alStr(nm), " declares a binder but no predicate: ", formatSexp(target)))
			} else if (!(oerr == nil)) {
				return xalT12Err(oerr)
			} else {
				k := xalT12AliasKind(target, tmap)
				if (k == nil) {
					return xalT12CollectAliases(alTail(forms), tmap, acc)
				} else {
					return xalT12CollectAliases(alTail(forms), tmap, alPut(acc, nm, alCons(k, target)))
				}
			}
		}
	}
}

// Forwards a plain `(type M2 M1)` alias onto M1's Wave-T12 meaning, so a value of type M2 carries
// the same implicit facts.  Without this a union reached through a second alias would be typed but
// carry no entry disjunction, which is exactly the hypothesis the `case` translation relies on.
// local
func xalT12ForwardAliases(forms any, acc map[any]any, n int64) map[any]any {
	if (n <= 0) {
		return acc
	} else {
		next := xalT12ForwardPass(forms, acc)
		if (alLen(next) == alLen(acc)) {
			return acc
		} else {
			return xalT12ForwardAliases(forms, next, alWrap((n - 1)))
		}
	}
}

// One forwarding pass over the declaration list.
// local
func xalT12ForwardPass(forms any, acc map[any]any) map[any]any {
	if (!pairp(forms)) {
		return acc
	} else {
		f := alHead(forms)
		if (alEqual(xalT12HeadName(f), "type") &&
			(xalProperListLen(f) == 3) &&
			symbolp(alHead(alTail(f))) &&
			(!(alHead(alTail(f)) == nil)) &&
			(!(alHas(acc, alHead(alTail(f))))) &&
			symbolp(nth(2, f)) &&
			(!(nth(2, f) == nil)) &&
			alHas(acc, nth(2, f))) {
			return xalT12ForwardPass(alTail(forms), alPut(acc, alHead(alTail(f)), alGet(acc, nth(2, f))))
		} else if (alEqual(xalT12HeadName(f), "type") &&
			(xalProperListLen(f) == 3) &&
			symbolp(alHead(alTail(f))) &&
			(!(alHead(alTail(f)) == nil)) &&
			(!(alHas(acc, alHead(alTail(f))))) &&
			pairp(nth(2, f)) &&
			alTruthy(xalProperListP(nth(2, f))) &&
			symbolp(alHead(nth(2, f))) &&
			alTruthy(xalT18CompoundCtrHeadP(xalUnbangTypeStr(alHead(nth(2, f))))) &&
			alTruthy(xalT18HasRefAnywhereP(nth(2, f), acc, nil, 16))) {
			return xalT12ForwardPass(alTail(forms), alPut(acc, alHead(alTail(f)), alCons(alSym("ctr"), nth(2, f))))
		} else {
			return xalT12ForwardPass(alTail(forms), acc)
		}
	}
}

// Resolves every declared refinement alias eagerly, so a direct or mutual cycle is rejected even
// when nothing in the program ever uses the alias.
// local
func xalT12ValidateAliases(ks any, amap map[any]any, tmap any) *string {
	if (!pairp(ks)) {
		return nil
	} else {
		k := alHead(ks)
		ent := alGet(amap, k)
		r := func() any { if alEq(alHead(ent), alSym("refine")) { return xalT12ResolveRefine(alTail(ent), amap, tmap, alPut(map[any]any{}, k, true), 32) }; return alCons(true, nil) }()
		if (alHead(r) == nil) {
			return alTail(r)
		} else {
			return xalT12ValidateAliases(alTail(ks), amap, tmap)
		}
	}
}

// Expands one refinement alias chain into `(base . predicates)`, substituting each outer binder
// into the inherited predicates and rejecting direct or mutual cycles with a clear message.
// local
func xalT12ResolveRefine(ty any, amap map[any]any, tmap any, active map[any]bool, depth int64) struct{ Head bool; Tail any } {
	if (depth <= 0) {
		return xalT12Err("Type error: refinement type alias expansion depth exceeded")
	} else if (!(alTruthy(xalT12RefineFormP(ty, tmap)))) {
		return xalT12Err(alCat("Type error: malformed refinement type ", formatSexp(ty)))
	} else {
		base := alHead(ty)
		binder := alHead(alTail(ty))
		own := alTail(alTail(ty))
		if alHas(active, base) {
			return xalT12Err(alCat("Type error: cyclic refinement type alias involving ", alStr(base)))
		} else if (alHas(amap, base) && alEq(alHead(alGet(amap, base)), alSym("refine"))) {
			inner := xalT12ResolveRefine(
				alTail(alGet(amap, base)),
				amap,
				tmap,
				alPut(active, base, true),
				alWrap((depth - 1)),
			)
			if (alHead(inner) == nil) {
				return inner
			} else {
				ib := alHead(alTail(inner))
				ipreds := alTail(alTail(inner))
				ibinder := alHead(alTail(alTail(alGet(amap, base))))
				lifted := xalT12SubstList(ipreds, ibinder, binder, nil)
				return struct{ Head bool; Tail any }{Head: true, Tail: alCons(ib, xalAppendFast(lifted, own))}
			}
		} else if alHas(amap, base) {
			return xalT12Err(alCat("Type error: refinement base ", alStr(base), " is a singleton symbol type, which carries no refinable value"))
		} else {
			return struct{ Head bool; Tail any }{Head: true, Tail: alCons(base, own)}
		}
	}
}

// Resolves a declared alias name used in a value position into its Wave-T12 meaning:
// `(symset . <type>)` keeps a type, `(refine base . preds)` erases to the base plus predicates.
// local
func xalT12LookupAlias(ty any, amap map[any]any, tmap any) *struct{ Head any; Tail any } {
	if (symbolp(ty) && (!(ty == nil)) && alHas(amap, ty)) {
		return alNarrow[*struct{ Head any; Tail any }](alGet(amap, ty))
	} else {
		panic("non-exhaustive")
	}
}

// Membership disjunction of a closed singleton symbol union over a subject expression; this is
// the exact fact `'ok` / `(or 'get 'post)` means, in the form the contract pipeline translates.
// local
func xalT12SymsetFact(members []string, subject any, acc []any) any {
	if (members == nil) {
		xs := reverse(acc)
		if (xs == nil) {
			return nil
		} else if (alTail(xs) == nil) {
			return alHead(xs)
		} else {
			return alCons(alSym("or"), xs)
		}
	} else {
		return xalT12SymsetFact(
			alTail(members),
			subject,
			alCons([]any{alSym("eq"), subject, []any{alSym("quote"), alSym(alHead(members))}}, acc),
		)
	}
}

// Rewrites one annotated type and returns `(vec 'ok new-type fact)`, where `fact` is the implicit
// contract the annotation contributes over `subject` (nil when it contributes none).
// local
func xalT12RwType(ty any, subject any, amap map[any]any, tmap any, srefs map[any]any) []any {
	serr := xalT12SymtypeError(ty)
	al := xalT12LookupAlias(ty, amap, tmap)
	if (!(serr == nil)) {
		return []any{nil, serr}
	} else if ((!(al == nil)) && alEq(alHead(al), alSym("symset"))) {
		return xalT12SymSubject(alTail(al), subject)
	} else if ((!(al == nil)) && alEq(alHead(al), alSym("ctr"))) {
		cr := xalT18RwContainer(alTail(al), subject, amap, tmap)
		if alEq(alAt(cr, 0), alSym("none")) {
			return []any{alSym("ok"), ty, nil}
		} else {
			return cr
		}
	} else if (!(al == nil)) {
		r := xalT12ResolveRefine(alTail(al), amap, tmap, alPut(map[any]any{}, ty, true), 32)
		if (alHead(r) == nil) {
			return []any{nil, alTail(r)}
		} else {
			return []any{
				alSym("ok"),
				alHead(alTail(r)),
				xalT12Conj(xalT12SubstList(alTail(alTail(r)), alHead(alTail(alTail(al))), subject, nil)),
			}
		}
	} else if (pairp(ty) &&
		alTruthy(xalProperListP(ty)) &&
		(xalProperListLen(ty) == 2) &&
		symbolp(alHead(ty)) &&
		alEqual(stringDowncase(alStr(alHead(ty))), "?") &&
		(!(xalT12LookupAlias(alHead(alTail(ty)), amap, tmap) == nil)) &&
		alEq(alHead(xalT12LookupAlias(alHead(alTail(ty)), amap, tmap)), alSym("refine"))) {
		inner := alHead(alTail(ty))
		ial := xalT12LookupAlias(inner, amap, tmap)
		r := xalT12ResolveRefine(alTail(ial), amap, tmap, alPut(map[any]any{}, inner, true), 32)
		if (alHead(r) == nil) {
			return []any{nil, alTail(r)}
		} else {
			return []any{
				alSym("ok"),
				[]any{alSym("?"), alHead(alTail(r))},
				[]any{
					alSym("if"),
					[]any{alSym("null"), subject},
					true,
					xalT12Conj(xalT12SubstList(alTail(alTail(r)), alHead(alTail(alTail(ial))), subject, nil)),
				},
			}
		}
	} else if (!(xalT12SymsetKind(ty) == nil)) {
		return xalT12SymSubject(ty, subject)
	} else if alTruthy(xalT12RefineFormP(ty, tmap)) {
		return []any{
			nil,
			alCat("Type error: inline refinement type ", formatSexp(ty), " is not allowed in parameter or return position; declare a (type ...) alias"),
		}
	} else if alTruthy(xalT12RefineZeroPredP(ty, tmap)) {
		return []any{
			nil,
			alCat("Type error: refinement type declares a binder but no predicate: ", formatSexp(ty)),
		}
	} else if (!(xalT12StructInvariant(ty, subject, srefs) == nil)) {
		return []any{alSym("ok"), ty, xalT12StructInvariant(ty, subject, srefs)}
	} else if (pairp(ty) &&
		alTruthy(xalProperListP(ty)) &&
		(xalProperListLen(ty) == 2) &&
		symbolp(alHead(ty)) &&
		alEqual(stringDowncase(alStr(alHead(ty))), "?") &&
		(!(xalT12StructInvariant(alHead(alTail(ty)), subject, srefs) == nil))) {
		return []any{
			alSym("ok"),
			ty,
			[]any{
				alSym("if"),
				[]any{alSym("null"), subject},
				true,
				xalT12StructInvariant(alHead(alTail(ty)), subject, srefs),
			},
		}
	} else {
		cr := xalT18RwContainer(ty, subject, amap, tmap)
		if alEq(alAt(cr, 0), alSym("none")) {
			return []any{alSym("ok"), ty, nil}
		} else {
			return cr
		}
	}
}

// Keeps a closed singleton symbol union as a type and pairs it with its membership disjunction.
// local
func xalT12SymSubject(ty any, subject any) []any {
	k := xalT12SymsetKind(ty)
	if (k == nil) {
		return []any{nil, alCat("Type error: not a closed singleton symbol union: ", formatSexp(ty))}
	} else {
		return []any{alSym("ok"), ty, xalT12SymsetFact(xalT12SymsetMembers(k), subject, nil)}
	}
}

// Conjoins every refined-field invariant of a declared struct or ADT, instantiated at the
// accessors of one subject value, so the invariant travels with the value through contracts.
func xalT12StructInvariant(ty any, subject any, srefs map[any]any) any {
	if (!(symbolp(ty) && (!(ty == nil)) && alHas(srefs, ty))) {
		return nil
	} else {
		return xalT12Conj(xalT12FieldFacts(alGet(srefs, ty), subject, nil))
	}
}

// Instantiates each `(accessor . predicates)` entry of a type's invariant list at `subject`.
func xalT12FieldFacts(entries any, subject any, acc []any) []any {
	if (!pairp(entries)) {
		return reverse(acc)
	} else {
		e := alHead(entries)
		accSym := alHead(e)
		binder := alHead(alTail(e))
		preds := alTail(alTail(e))
		term := []any{accSym, subject}
		return xalT12FieldFacts(
			alTail(entries),
			subject,
			xalRevAppend(reverse(xalT12SubstList(preds, binder, term, nil)), acc),
		)
	}
}

// Fresh binder for a field invariant derived from a symbol-union field type, which has no
// user-written binder of its own.
// local
func xalT12FieldBinder() AlSym {
	return alSym("__xal_t12_fv")
}

// Rewrites one field type and yields `(vec 'ok new-type binder preds)`; `binder` is nil when the
// field carries no Wave-T12 invariant.
// local
func xalT12RwFieldType(ty any, amap map[any]any, tmap any) []any {
	b := xalT12FieldBinder()
	ntHit := func() any { if alTruthy(xalT21aNtbaseP(ty)) { return nil }; return xalT21aFieldNtref(ty, amap, b) }()
	serr := xalT12SymtypeError(ty)
	al := xalT12LookupAlias(ty, amap, tmap)
	if alTruthy(xalT21aNtbaseP(ty)) {
		return xalT21aRwNtbase(ty, amap, tmap)
	} else if (!(ntHit == nil)) {
		return ntHit
	} else if (!(serr == nil)) {
		return []any{nil, serr}
	} else if ((!(al == nil)) && alEq(alHead(al), alSym("symset"))) {
		return []any{
			alSym("ok"),
			alTail(al),
			b,
			[]any{xalT12SymsetFact(xalT12SymsetMembers(xalT12SymsetKind(alTail(al))), b, nil)},
		}
	} else if ((!(al == nil)) && alEq(alHead(al), alSym("ctr"))) {
		return []any{
			nil,
			alCat("Lean verify error: refined container ", alStr(ty), " is only modelled at function parameter and return boundaries"),
		}
	} else if (!(al == nil)) {
		r := xalT12ResolveRefine(alTail(al), amap, tmap, alPut(map[any]any{}, ty, true), 32)
		if (alHead(r) == nil) {
			return []any{nil, alTail(r)}
		} else {
			return []any{alSym("ok"), alHead(alTail(r)), alHead(alTail(alTail(al))), alTail(alTail(r))}
		}
	} else if (pairp(ty) &&
		alTruthy(xalProperListP(ty)) &&
		(xalProperListLen(ty) == 2) &&
		symbolp(alHead(ty)) &&
		alEqual(stringDowncase(alStr(alHead(ty))), "?") &&
		(!(xalT12LookupAlias(alHead(alTail(ty)), amap, tmap) == nil)) &&
		alEq(alHead(xalT12LookupAlias(alHead(alTail(ty)), amap, tmap)), alSym("refine"))) {
		inner := alHead(alTail(ty))
		ial := xalT12LookupAlias(inner, amap, tmap)
		r := xalT12ResolveRefine(alTail(ial), amap, tmap, alPut(map[any]any{}, inner, true), 32)
		if (alHead(r) == nil) {
			return []any{nil, alTail(r)}
		} else {
			return []any{
				alSym("ok"),
				[]any{alSym("?"), alHead(alTail(r))},
				alHead(alTail(alTail(ial))),
				[]any{
					[]any{
						alSym("if"),
						[]any{alSym("null"), alHead(alTail(alTail(ial)))},
						true,
						xalT12Conj(alTail(alTail(r))),
					},
				},
			}
		}
	} else if (!(xalT12SymsetKind(ty) == nil)) {
		return []any{
			alSym("ok"),
			ty,
			b,
			[]any{xalT12SymsetFact(xalT12SymsetMembers(xalT12SymsetKind(ty)), b, nil)},
		}
	} else if (alTruthy(xalT12RefineFormP(ty, tmap)) &&
		(!(xalT12LookupAlias(alHead(ty), amap, tmap) == nil)) &&
		alEq(alHead(xalT12LookupAlias(alHead(ty), amap, tmap)), alSym("refine"))) {
		return []any{
			nil,
			alCat("Type error: inline refined field may not refine the refinement alias ", alStr(alHead(ty)), "; declare a named (type ...) chain instead"),
		}
	} else if (alTruthy(xalT12RefineFormP(ty, tmap)) && (!(xalT12RefineOpenError(ty) == nil))) {
		return []any{nil, xalT12RefineOpenError(ty)}
	} else if alTruthy(xalT12RefineFormP(ty, tmap)) {
		r := xalT12ResolveRefine(ty, amap, tmap, map[any]any{}, 32)
		if (alHead(r) == nil) {
			return []any{nil, alTail(r)}
		} else {
			return []any{alSym("ok"), alHead(alTail(r)), alHead(alTail(ty)), alTail(alTail(r))}
		}
	} else if alTruthy(xalT12RefineZeroPredP(ty, tmap)) {
		return []any{
			nil,
			alCat("Type error: refined field declares a binder but no predicate: ", formatSexp(ty)),
		}
	} else if (!(xalT18CheckFieldCtr(ty, amap, tmap) == nil)) {
		return []any{nil, xalT18CheckFieldCtr(ty, amap, tmap)}
	} else {
		return []any{alSym("ok"), ty, nil, nil}
	}
}

// Rewrites fields for constructor checks, retaining their proofs only in the ADT model.
// local
func xalT12RwFields(fs any, idx int64, accfn func(any) any, amap map[any]any, tmap any, adt bool, facc []any, iacc []any, cacc []any) struct{ Head bool; Tail any } {
	if (!pairp(fs)) {
		return struct{ Head bool; Tail any }{Head: true, Tail: []any{reverse(facc), reverse(iacc), reverse(cacc)}}
	} else {
		fld := alHead(fs)
		if (!(pairp(fld) &&
			alTruthy(xalProperListP(fld)) &&
			(xalProperListLen(fld) == 2) &&
			symbolp(alHead(fld)) &&
			(!(alHead(fld) == nil)))) {
			return xalT12RwFields(
				alTail(fs),
				alWrap((idx + 1)),
				accfn,
				amap,
				tmap,
				adt,
				alCons(fld, facc),
				iacc,
				cacc,
			)
		} else {
			r := xalT12RwFieldType(alHead(alTail(fld)), amap, tmap)
			if (alAt(r, 0) == nil) {
				return xalT12Err(alAt(r, 1))
			} else if (alAt(r, 2) == nil) {
				return xalT12RwFields(
					alTail(fs),
					alWrap((idx + 1)),
					accfn,
					amap,
					tmap,
					adt,
					alCons(fld, facc),
					iacc,
					cacc,
				)
			} else {
				base := alAt(r, 1)
				binder := alAt(r, 2)
				preds := alAt(r, 3)
				ty := func() any { if alTruthy(adt) { return xalT14RefType(base, binder, preds) }; return base }()
				nf := []any{alHead(fld), ty}
				ent := alCons(accfn(alHead(fld)), alCons(binder, preds))
				cent := alCons(idx, alCons(binder, preds))
				return xalT12RwFields(
					alTail(fs),
					alWrap((idx + 1)),
					accfn,
					amap,
					tmap,
					adt,
					alCons(nf, facc),
					alCons(ent, iacc),
					alCons(cent, cacc),
				)
			}
		}
	}
}

// Rewrites a `struct` declaration, recording its accessor invariants (for parameter and return
// positions) and its constructor and `-with-` obligations.
// local
func xalT12RwStruct(f any, amap map[any]any, tmap any, srefs map[any]any, crefs map[any]any) struct{ Head bool; Tail any } {
	hdr := func() any { if pairp(alTail(f)) { return xalParseTypeHeader(alHead(alTail(f))) }; return nil }()
	if (hdr == nil) {
		return struct{ Head bool; Tail any }{Head: true, Tail: []any{f, srefs, crefs}}
	} else {
		sn := alAt(hdr, 0)
		fields := xalDefstructRawFieldsWith(alTail(alTail(f)), tmap, alAt(hdr, 2))
		r := xalT12RwFields(
			fields,
			0,
			func(fn any) any {
				return xalStructOpSymGet(sn, fn)
			},
			xalT12AmapMinusTparams(amap, alAt(hdr, 1)),
			tmap,
			nil,
			nil,
			nil,
			nil,
		)
		if (alHead(r) == nil) {
			return r
		} else {
			info := alTail(r)
			nfs := alAt(info, 0)
			ents := alAt(info, 1)
			cents := alAt(info, 2)
			nf := func() any { if (pairp(nfs) && (alTail(nfs) == nil) && pairp(alHead(nfs)) && pairp(alHead(alHead(nfs)))) { return []any{alHead(f), alHead(alTail(f)), nfs} }; return alCons(alHead(f), alCons(alHead(alTail(f)), nfs)) }()
			if (ents == nil) {
				return struct{ Head bool; Tail any }{Head: true, Tail: []any{f, srefs, crefs}}
			} else {
				return struct{ Head bool; Tail any }{Head: true, Tail: []any{
					nf,
					alPut(srefs, sn, ents),
					xalT12AddSetterRefs(sn, cents, alPut(crefs, xalStructOpSymMake(sn), cents), nfs),
				}}
			}
		}
	}
}

// A declaration's own type parameters shadow same-named aliases inside its fields, as in the compiler: `a` in
// `(data (G a) (Mk (v a)))` is the parameter even when `(type a ...)` declares a refinement.
// local
func xalT12AmapMinusTparams(amap map[any]any, tps any) map[any]any {
	if (!pairp(tps)) {
		return amap
	} else if (symbolp(alHead(tps)) && alHas(amap, alHead(tps))) {
		return xalT12AmapMinusTparams(alDel(amap, alHead(tps)), alTail(tps))
	} else {
		return xalT12AmapMinusTparams(amap, alTail(tps))
	}
}

// Registers the `-with-<field>` obligation of every refined field: the setter takes the record
// first, so the checked argument sits at index 1.
// local
func xalT12AddSetterRefs(sn any, cents any, crefs map[any]any, nfs any) map[any]any {
	if (!pairp(cents)) {
		return crefs
	} else {
		e := alHead(cents)
		fidx := alHead(e)
		fld := nth(fidx, nfs)
		setter := xalStructOpSymSet(sn, alHead(fld))
		return xalT12AddSetterRefs(sn, alTail(cents), alPut(crefs, setter, []any{alCons(1, alTail(e))}), nfs)
	}
}

// Rewrites one `data` variant, registering its constructor obligations under the variant name.
// local
func xalT12RwVariant(v any, amap map[any]any, tmap any, crefs map[any]any, acc []any) struct{ Head bool; Tail any } {
	if (!(pairp(v) && alTruthy(xalProperListP(v)) && symbolp(alHead(v)) && (!(alHead(v) == nil)))) {
		return struct{ Head bool; Tail any }{Head: true, Tail: alCons(alCons(v, acc), crefs)}
	} else {
		vn := alHead(v)
		r := xalT12RwFields(
			alTail(v),
			0,
			func(fn any) any {
				return xalSymPerm(alCat(alStr(vn), "-", alStr(fn)))
			},
			amap,
			tmap,
			true,
			nil,
			nil,
			nil,
		)
		if (alHead(r) == nil) {
			return r
		} else {
			info := alTail(r)
			cents := alAt(info, 2)
			nv := func() any { if (cents == nil) { return v }; return alCons(vn, alAt(info, 0)) }()
			return struct{ Head bool; Tail any }{Head: true, Tail: alCons(alCons(nv, acc), func() any { if (cents == nil) { return crefs }; return alPut(crefs, vn, cents) }())}
		}
	}
}

// Rewrites every variant of a `data` declaration in order.
// local
func xalT12RwVariants(vs any, amap map[any]any, tmap any, crefs map[any]any, acc []any) struct{ Head bool; Tail any } {
	if (!pairp(vs)) {
		return struct{ Head bool; Tail any }{Head: true, Tail: alCons(reverse(acc), crefs)}
	} else {
		r := xalT12RwVariant(alHead(vs), amap, tmap, crefs, acc)
		if (alHead(r) == nil) {
			return r
		} else {
			return xalT12RwVariants(alTail(vs), amap, tmap, alTail(alTail(r)), alHead(alTail(r)))
		}
	}
}

// Rewrites a `data` declaration's refined variant fields and collects the constructor obligations.
// The original form is kept untouched when no variant field carried a Wave-T12 annotation.
// local
func xalT12RwData(f any, amap map[any]any, tmap any, crefs map[any]any) struct{ Head bool; Tail any } {
	hdr := func() any { if pairp(alTail(f)) { return xalParseTypeHeader(alHead(alTail(f))) }; return nil }()
	r := xalT12RwVariants(
		alTail(alTail(f)),
		xalT12AmapMinusTparams(
			amap,
			func() any { if (hdr == nil) { return nil }; return alAt(hdr, 1) }(),
		),
		tmap,
		crefs,
		nil,
	)
	if (alHead(r) == nil) {
		return r
	} else if alEqual(alTail(alTail(r)), crefs) {
		return struct{ Head bool; Tail any }{Head: true, Tail: alCons(f, crefs)}
	} else {
		return struct{ Head bool; Tail any }{Head: true, Tail: alCons(alCons(alHead(f), alCons(alHead(alTail(f)), alHead(alTail(r)))), alTail(alTail(r)))}
	}
}

// Rewrites a raw parameter list element by element, preserving the `(x T)` / `(x T pred)` /
// bare-symbol / `&rest` spellings and accumulating one implicit fact per Wave-T12 annotation.
// local
func xalT12RwParams(ps any, amap map[any]any, tmap any, srefs map[any]any, pacc []any, facts []any) struct{ Head bool; Tail any } {
	if (ps == nil) {
		return struct{ Head bool; Tail any }{Head: true, Tail: alCons(reverse(pacc), reverse(facts))}
	} else if (!pairp(ps)) {
		return struct{ Head bool; Tail any }{Head: true, Tail: alCons(xalAppendFast(reverse(pacc), ps), reverse(facts))}
	} else if alTruthy(xalRestSymP(alHead(ps))) {
		if alTruthy(xalT12RestHasT12P(alTail(ps), amap, tmap)) {
			return xalT12Err("Type error: a Wave-T12 refinement or singleton symbol type is not allowed on a &rest parameter")
		} else {
			return struct{ Head bool; Tail any }{Head: true, Tail: alCons(xalAppendFast(reverse(pacc), ps), reverse(facts))}
		}
	} else {
		p := alHead(ps)
		if (!(pairp(p) &&
			alTruthy(xalProperListP(p)) &&
			((xalProperListLen(p) == 2) || (xalProperListLen(p) == 3)) &&
			symbolp(alHead(p)) &&
			(!(alHead(p) == nil)))) {
			return xalT12RwParams(alTail(ps), amap, tmap, srefs, alCons(p, pacc), facts)
		} else {
			r := xalT12RwType(alHead(alTail(p)), alHead(p), amap, tmap, srefs)
			if (alAt(r, 0) == nil) {
				return xalT12Err(alAt(r, 1))
			} else {
				np := func() any { if (xalProperListLen(p) == 2) { return []any{alHead(p), alAt(r, 1)} }; return []any{alHead(p), alAt(r, 1), nth(2, p)} }()
				return xalT12RwParams(
					alTail(ps),
					amap,
					tmap,
					srefs,
					alCons(np, pacc),
					func() any { if (alAt(r, 2) == nil) { return facts }; return alCons(alAt(r, 2), facts) }(),
				)
			}
		}
	}
}

// Does a `&rest` tail carry a Wave-T12 annotation the pass cannot model? Such a parameter is
// rejected rather than silently losing its refinement.
// local
func xalT12RestHasT12P(rest any, amap map[any]any, tmap any) bool {
	if (!pairp(rest)) {
		return nil
	} else if (pairp(alHead(rest)) &&
		alTruthy(xalProperListP(alHead(rest))) &&
		(xalProperListLen(alHead(rest)) == 2)) {
		ty := alHead(alTail(alHead(rest)))
		return ((!(xalT12LookupAlias(ty, amap, tmap) == nil)) ||
			(!(xalT12SymsetKind(ty) == nil)) ||
			alTruthy(xalT12RefineFormP(ty, tmap)))
	} else {
		return nil
	}
}

// Rewrites a declared return type into its base plus the implicit `ensures` obligation on `result`.
// local
func xalT12RwRet(rawret any, amap map[any]any, tmap any, srefs map[any]any) []any {
	if (rawret == nil) {
		return []any{alSym("ok"), rawret, nil}
	} else {
		return xalT12RwType(rawret, alSym("result"), amap, tmap, srefs)
	}
}

// Reports a length index that is not at the TOP LEVEL of a parameter or return type; nested
// occurrences stay rejected exactly as they are for a literal index.
// local
func xalT12NestedLenvarP(ty any, topP bool, tparams any) bool {
	if (!pairp(ty)) {
		return nil
	} else if (!alTruthy(xalProperListP(ty))) {
		return nil
	} else if ((!alTruthy(topP)) &&
		((!(xalT12TypeLenvar(ty, tparams) == nil)) ||
			alTruthy(func() any {
				p := xalT12VecTypeParts(ty)
				return alAnd((!(p == nil)), func() any { return xalT21cLinShapeP(alTail(p)) })
			}()))) {
		return true
	} else {
		return xalT12NestedLenvarList(alTail(ty), tparams)
	}
}

// Walks the type-argument list looking for a nested length index.
// local
func xalT12NestedLenvarList(xs any, tparams any) bool {
	if (!pairp(xs)) {
		return nil
	} else if alTruthy(xalT12NestedLenvarP(alHead(xs), nil, tparams)) {
		return true
	} else {
		return xalT12NestedLenvarList(alTail(xs), tparams)
	}
}

// Collects the parameters whose top-level type carries length variable `lv` on a MODELLED base,
// in declaration order; float lanes contribute nothing, so they never become an anchor.
// local
func xalT12LenvarParams(names any, types any, lv any, tparams any, acc []any) []any {
	if ((!pairp(names)) || (!pairp(types))) {
		return reverse(acc)
	} else {
		ty := alHead(types)
		return xalT12LenvarParams(
			alTail(names),
			alTail(types),
			lv,
			tparams,
			func() any { if (alEq(xalT12TypeLenvar(ty, tparams), lv) && (!(xalT12LenTerm(ty, alHead(names)) == nil))) { return alCons(alCons(alHead(names), ty), acc) }; return acc }(),
		)
	}
}

// Emits one relational entry precondition per non-anchor parameter sharing a length variable.
// Only the EQUALITY is assumed, never an absolute length, which mirrors the compiled entry guard.
// local
func xalT12LenvarReqs(ps []any, anchor any, acc []any) []any {
	if (!pairp(ps)) {
		return reverse(acc)
	} else {
		p := alHead(ps)
		lt := xalT12LenTerm(alTail(p), alHead(p))
		at0 := xalT12LenTerm(alTail(anchor), alHead(anchor))
		return xalT12LenvarReqs(alTail(ps), anchor, alCons([]any{alSym("="), lt, at0}, acc))
	}
}

// Builds the implicit length facts of one length variable: the entry preconditions for its
// parameters and, when the return type carries it, the length-preserving proof obligation.
// local
func xalT12LenvarFacts(lv any, names any, types any, rawret any, tparams any) []any {
	ps := xalT12LenvarParams(names, types, lv, tparams, nil)
	retHas := alEq(xalT12TypeLenvar(rawret, tparams), lv)
	retModelled := alAnd(retHas, func() any { return (!(xalT12LenTerm(rawret, alSym("result")) == nil)) })
	if (alTruthy(retHas) && (retModelled == nil)) {
		return []any{
			nil,
			alCat("Type error: length variable ", alStr(lv), " appears in an unmodelled float-lane return type, which carries no provable ", "length obligation"),
		}
	} else if (alTruthy(retHas) && (ps == nil)) {
		return []any{
			nil,
			alCat("Type error: length variable ", alStr(lv), " appears in the return type with no modelled anchor parameter to discharge it"),
		}
	} else if (ps == nil) {
		return []any{alSym("ok"), nil, nil}
	} else {
		anchor := alHead(ps)
		reqs := xalT12LenvarReqs(alTail(ps), anchor, nil)
		ens := func() any {
			if alTruthy(retModelled) {
				return []any{
					[]any{
						alSym("="),
						xalT12LenTerm(rawret, alSym("result")),
						xalT12LenTerm(alTail(anchor), alHead(anchor)),
					},
				}
			} else {
				return nil
			}
		}()
		return []any{alSym("ok"), reqs, ens}
	}
}

// Rejects a header parameter used as a length variable and an element type variable at once, in
// ANY position: a bare `(b N)` parameter, a nested `(vec (list N) N)` element, or a `-> N` return.
// local
func xalT12LenvarElemClash(types any, lv any, rawret any) bool {
	if (!pairp(types)) {
		return xalT12TyNonlenMentionsP(rawret, lv)
	} else if alTruthy(xalT12TyNonlenMentionsP(alHead(types), lv)) {
		return true
	} else {
		return xalT12LenvarElemClash(alTail(types), lv, rawret)
	}
}

// Walks every header type parameter, validating it and accumulating its implicit length facts.
// local
func xalT12LenvarLoop(tps any, names any, types any, rawret any, tparams any, racc []any, eacc []any) struct{ Head bool; Tail any } {
	if (!pairp(tps)) {
		return struct{ Head bool; Tail any }{Head: true, Tail: alCons(reverse(racc), reverse(eacc))}
	} else {
		lv := alHead(tps)
		if ((xalT12LenvarParams(names, types, lv, tparams, nil) == nil) &&
			(!(alEq(xalT12TypeLenvar(rawret, tparams), lv))) &&
			(xalT12LenvarAnyP(types, lv, tparams) == nil)) {
			return xalT12LenvarLoop(alTail(tps), names, types, rawret, tparams, racc, eacc)
		} else if alTruthy(xalT12LenvarElemClash(types, lv, rawret)) {
			return xalT12Err(alCat("Type error: header parameter ", alStr(lv), " is used as both a length variable and an element type variable"))
		} else {
			r := xalT12LenvarFacts(lv, names, types, rawret, tparams)
			if (alAt(r, 0) == nil) {
				return xalT12Err(alAt(r, 1))
			} else {
				return xalT12LenvarLoop(
					alTail(tps),
					names,
					types,
					rawret,
					tparams,
					xalRevAppend(reverse(alAt(r, 1)), racc),
					xalRevAppend(reverse(alAt(r, 2)), eacc),
				)
			}
		}
	}
}

// Does any parameter type mention `lv` in its top-level length slot, modelled lane or not?
// local
func xalT12LenvarAnyP(types any, lv any, tparams any) bool {
	if (!pairp(types)) {
		return nil
	} else if alEq(xalT12TypeLenvar(alHead(types), tparams), lv) {
		return true
	} else {
		return xalT12LenvarAnyP(alTail(types), lv, tparams)
	}
}

// Rejects a free (header-unbound) length symbol and a nested length index anywhere in a signature.
// local
func xalT12CheckLenShapes(types any, rawret any, tparams any) *string {
	if pairp(types) {
		fv := xalT12FreeLenvar(alHead(types), tparams)
		if (!(fv == nil)) {
			return alCat("Type error: free length variable ", alStr(fv), " is not bound by the enclosing generic header")
		} else if alTruthy(xalT12NestedLenvarP(alHead(types), true, tparams)) {
			return "Type error: a length index is only allowed at the top level of a parameter or return type"
		} else {
			return xalT12CheckLenShapes(alTail(types), rawret, tparams)
		}
	} else {
		fv := xalT12FreeLenvar(rawret, tparams)
		if (!(fv == nil)) {
			return alCat("Type error: free length variable ", alStr(fv), " is not bound by the enclosing generic header")
		} else if alTruthy(xalT12NestedLenvarP(rawret, true, tparams)) {
			return "Type error: a length index is only allowed at the top level of a parameter or return type"
		} else {
			return nil
		}
	}
}

// Is this expression a `case` form? Its key lists are DATUM lists, never calls, so the walker
// must not descend into them.
// local
func xalT12CaseFormP(e any) bool {
	return (pairp(e) &&
		alTruthy(xalProperListP(e)) &&
		(xalProperListLen(e) >= 2) &&
		alEq(alHead(e), alSym("case")))
}

// Pushes the scrutinee and every clause BODY of a `case` onto the walk stack, skipping the keys.
// local
func xalT12PushCase(cls any, stk []any) []any {
	if (!pairp(cls)) {
		return stk
	} else {
		cl := alHead(cls)
		return xalT12PushCase(
			alTail(cls),
			func() any { if (pairp(cl) && pairp(alTail(cl))) { return xalRevAppend(alTail(cl), stk) }; return stk }(),
		)
	}
}

// Is this expression a `match` form?  Its PATTERNS are binder syntax, not calls: `(Wrap m)` names a
// constructor pattern, so descending into it would read a constructor application that is not there.
// local
func xalT12MatchFormP(e any) bool {
	return (pairp(e) &&
		alTruthy(xalProperListP(e)) &&
		(xalProperListLen(e) >= 2) &&
		(alEq(alHead(e), alSym("match")) || alEq(alHead(e), alSym("recv-match"))))
}

// Pushes only the guard and body of every `match` clause, never its pattern.
// local
func xalT12PushMatch(cls any, stk []any) []any {
	if (!pairp(cls)) {
		return stk
	} else {
		sr := xalSplitMatchClause(alHead(cls))
		return xalT12PushMatch(
			alTail(cls),
			func() any {
				if (alAt(sr, 0) == nil) {
					return stk
				} else {
					return xalRevAppend(
						alAt(sr, 4),
						func() any { if alTruthy(alAt(sr, 2)) { return alCons(alAt(sr, 3), stk) }; return stk }(),
					)
				}
			}(),
		)
	}
}

// Collects every compound subexpression of a body, treating `case` key lists and `match` patterns
// as opaque data so a key or pattern named like an operator can never be mistaken for a call.
// local
func xalT12Walk(stk []any, acc []any) []any {
	if (stk == nil) {
		return acc
	} else {
		e := alHead(stk)
		rem := alTail(stk)
		if alTruthy(xalT12CaseFormP(e)) {
			return xalT12Walk(alCons(alHead(alTail(e)), xalT12PushCase(alTail(alTail(e)), rem)), alCons(e, acc))
		} else if alTruthy(xalT12MatchFormP(e)) {
			return xalT12Walk(alCons(alHead(alTail(e)), xalT12PushMatch(alTail(alTail(e)), rem)), acc)
		} else if (pairp(e) && alTruthy(xalProperListP(e)) && symbolp(alHead(e)) && (!(alHead(e) == nil))) {
			return xalT12Walk(xalRevAppend(alTail(e), rem), alCons(e, acc))
		} else if pairp(e) {
			return xalT12Walk(alCons(alHead(e), alCons(alTail(e), rem)), acc)
		} else {
			return xalT12Walk(rem, acc)
		}
	}
}

// Every compound node of a function body, in an unspecified but stable order.
// local
func xalT12BodyNodes(body any) []any {
	return xalT12Walk([]any{body}, nil)
}

// Is every symbol occurring in an argument position of this expression a function parameter?
// Only such an expression can be lifted into a contract, where no local binding is in scope.
// local
func xalT12ParamsOnlyP(e any, pset map[any]bool) bool {
	if alTruthy(xalT12QuoteFormP(e)) {
		return true
	} else if (symbolp(e) && (!(e == nil)) && (!(alEq(e, true)))) {
		return alHas(pset, e)
	} else if (!pairp(e)) {
		return true
	} else if (!alTruthy(xalProperListP(e))) {
		return nil
	} else if symbolp(alHead(e)) {
		return xalT12ParamsOnlyList(alTail(e), pset)
	} else {
		return nil
	}
}

// Applies the parameter-scope test across an argument list.
// local
func xalT12ParamsOnlyList(xs any, pset map[any]bool) bool {
	if (!pairp(xs)) {
		return true
	} else if alTruthy(xalT12ParamsOnlyP(alHead(xs), pset)) {
		return xalT12ParamsOnlyList(alTail(xs), pset)
	} else {
		return nil
	}
}

// Turns one constructor entry into the obligation its argument must satisfy, or reports that the
// argument is not expressible as a contract term in parameter scope.
// local
func xalT12CtorObls(ents any, args any, pset map[any]bool, what string, acc []any) struct{ Head bool; Tail any } {
	if (!pairp(ents)) {
		return struct{ Head bool; Tail any }{Head: true, Tail: reverse(acc)}
	} else {
		e := alHead(ents)
		idx := alHead(e)
		binder := alHead(alTail(e))
		preds := alTail(alTail(e))
		if (idx >= xalProperListLen(args)) {
			return struct{ Head bool; Tail any }{Head: true, Tail: reverse(acc)}
		} else {
			a := nth(idx, args)
			if (!(alTruthy(xalT12ParamsOnlyP(a, pset)))) {
				return xalT12Err(alCat("Lean verify error: cannot discharge the field invariant of ", what, " because argument ", formatSexp(a), " is not expressible over the function parameters"))
			} else {
				return xalT12CtorObls(
					alTail(ents),
					args,
					pset,
					what,
					xalRevAppend(reverse(xalT12SubstList(preds, binder, a, nil)), acc),
				)
			}
		}
	}
}

// Collects the field-invariant obligations of every constructor and `-with-` call in a body, so a
// value that would violate its declared invariant is refuted by the kernel instead of accepted.
// local
func xalT12CollectCtorEns(nodes []any, crefs map[any]any, pset map[any]bool, acc []any) struct{ Head bool; Tail any } {
	if (nodes == nil) {
		return struct{ Head bool; Tail any }{Head: true, Tail: reverse(acc)}
	} else {
		e := alHead(nodes)
		if (!(pairp(e) && alTruthy(xalProperListP(e)) && symbolp(alHead(e)) && alHas(crefs, alHead(e)))) {
			return xalT12CollectCtorEns(alTail(nodes), crefs, pset, acc)
		} else {
			r := xalT12CtorObls(alGet(crefs, alHead(e)), alTail(e), pset, alStr(alHead(e)), nil)
			if (alHead(r) == nil) {
				return r
			} else {
				return xalT12CollectCtorEns(alTail(nodes), crefs, pset, xalRevAppend(reverse(alTail(r)), acc))
			}
		}
	}
}

// A raw positional vector write could install a field value violating a declared invariant, so it
// is rejected on any value whose static type is a declared `struct` or `data` type.
// local
func xalT12CheckVecSet(nodes []any, tyof map[any]any, decls map[any]bool) *string {
	if (nodes == nil) {
		return nil
	} else {
		e := alHead(nodes)
		if (!(pairp(e) &&
			alTruthy(xalProperListP(e)) &&
			(xalProperListLen(e) >= 2) &&
			symbolp(alHead(e)) &&
			(alEq(alHead(e), alSym("vec-set")) ||
				alEq(alHead(e), alSym("vec-set!")) ||
				alEq(alHead(e), alSym("pvec-set")) ||
				alEq(alHead(e), alSym("put"))) &&
			symbolp(alHead(alTail(e))) &&
			alHas(tyof, alHead(alTail(e))) &&
			alHas(decls, alGet(tyof, alHead(alTail(e)))))) {
			return xalT12CheckVecSet(alTail(nodes), tyof, decls)
		} else {
			return alCat("Lean verify error: ", alStr(alHead(e)), " on a value of declared type ", alStr(alGet(tyof, alHead(alTail(e)))), " is rejected: a raw positional write could violate a field invariant")
		}
	}
}

// Validates one `case` arm key against a symbol-kinded scrutinee, returning the key's name or an
// error.  A quoted key is the two-element datum `(quote s)`, which `h.equal` never matches
// against a symbol, so it is rejected rather than silently translated.
// local
func xalT12CaseKey(k any, members any, closed bool) struct{ Head bool; Tail any } {
	if alTruthy(xalT12QuoteFormP(k)) {
		return xalT12Err(alCat("Lean verify error: quoted-symbol case key ", formatSexp(k), " can never match a symbol scrutinee; write the bare key (", formatSexp(alHead(alTail(k))), ")"))
	} else if (!alTruthy(xalT12SymOkP(k))) {
		if alTruthy(closed) {
			return xalT12Err(alCat("Lean verify error: unreachable case key ", formatSexp(k), " against a closed singleton symbol union"))
		} else {
			return struct{ Head bool; Tail any }{Head: true, Tail: nil}
		}
	} else if (alTruthy(closed) && (xalT12MemberP(alStr(k), members) == nil)) {
		return xalT12Err(alCat("Lean verify error: unreachable case key ", alStr(k), " is not a member of the closed singleton symbol union"))
	} else {
		return struct{ Head bool; Tail any }{Head: true, Tail: alStr(k)}
	}
}

// Walks one arm's key list, rejecting duplicates within the arm and across arms.
// local
func xalT12CaseKeys(ks any, members any, closed bool, seen map[string]bool) struct{ Head bool; Tail any } {
	if (!pairp(ks)) {
		return struct{ Head bool; Tail any }{Head: true, Tail: seen}
	} else {
		r := xalT12CaseKey(alHead(ks), members, closed)
		if (alHead(r) == nil) {
			return r
		} else if (alTail(r) == nil) {
			return xalT12CaseKeys(alTail(ks), members, closed, seen)
		} else if alHas(seen, alTail(r)) {
			return xalT12Err(alCat("Lean verify error: duplicate case key ", alTail(r), " in a case over a symbol scrutinee"))
		} else {
			return xalT12CaseKeys(alTail(ks), members, closed, alPut(seen, alTail(r), true))
		}
	}
}

// Validates every arm of one `case`, returning the set of covered members and whether a `t`/`else`
// catch-all arm is present.  A catch-all always satisfies coverage and is never redundant.
// local
func xalT12CaseArms(cls any, members any, closed bool, seen map[string]bool, catchAll bool) struct{ Head bool; Tail any } {
	if (!pairp(cls)) {
		return struct{ Head bool; Tail any }{Head: true, Tail: alCons(seen, catchAll)}
	} else {
		cl := alHead(cls)
		if (!(pairp(cl) && pairp(alTail(cl)))) {
			return xalT12CaseArms(alTail(cls), members, closed, seen, catchAll)
		} else {
			keys := alHead(cl)
			if (alEq(keys, true) || alEq(keys, alSym("else"))) {
				return xalT12CaseArms(alTail(cls), members, closed, seen, true)
			} else {
				r := xalT12CaseKeys(
					func() any { if (pairp(keys) && alTruthy(xalProperListP(keys))) { return keys }; return []any{keys} }(),
					members,
					closed,
					seen,
				)
				if (alHead(r) == nil) {
					return r
				} else {
					return xalT12CaseArms(alTail(cls), members, closed, alTail(r), catchAll)
				}
			}
		}
	}
}

// Names the first union member no arm covers, so the diagnostic points at the missing arm.
// local
func xalT12FirstUncovered(members any, seen map[string]bool) *string {
	if (!pairp(members)) {
		return nil
	} else if alHas(seen, alHead(members)) {
		return xalT12FirstUncovered(alTail(members), seen)
	} else {
		return alHead(members)
	}
}

// Checks one `case` whose scrutinee is a symbol-kinded local: a closed union must be covered by its arms
// or by a catch-all, and a plain `sym` scrutinee always needs a catch-all. A narrowed closed union (`inf` = t)
// stays open under a catch-all while enforcing exact coverage without one.
// local
func xalT12CheckOneCase(e any, members any, closed bool, inf bool) *string {
	hasdef := xalT12CaseHasDefaultP(alTail(alTail(e)))
	strictKeys := alAnd(closed, func() any { return (!(alTruthy(hasdef) && alTruthy(inf))) })
	r := xalT12CaseArms(alTail(alTail(e)), members, strictKeys, map[any]any{}, nil)
	if (alHead(r) == nil) {
		return alTail(r)
	} else if alTruthy(alTail(alTail(r))) {
		return nil
	} else if (!alTruthy(closed)) {
		return alCat("Lean verify error: case on the plain sym scrutinee ", formatSexp(alHead(alTail(e))), " needs a t/else arm; a bare sym is not a closed union")
	} else {
		miss := xalT12FirstUncovered(members, alHead(alTail(r)))
		if (miss == nil) {
			return nil
		} else {
			return alCat("Lean verify error: case over a closed singleton symbol union does not cover member ", miss, " and has no t/else arm")
		}
	}
}

// True when any clause of a `case` form is a `t`/`else` catch-all.
// local
func xalT12CaseHasDefaultP(cls any) bool {
	if (!pairp(cls)) {
		return nil
	} else if (pairp(alHead(cls)) &&
		(alEq(alHead(alHead(cls)), true) || alEq(alHead(alHead(cls)), alSym("else")))) {
		return true
	} else {
		return xalT12CaseHasDefaultP(alTail(cls))
	}
}

// Narrows `symof` (mapping local -> `(vec closed-p members inf-p)`) under a branch condition and polarity.
// local
func xalT12NarrowSymof(condE any, pol bool, symof map[any]any) map[any]any {
	if (!(pairp(condE) && alTruthy(xalProperListP(condE)) && symbolp(alHead(condE)))) {
		return symof
	} else {
		hd := alHead(condE)
		args := alTail(condE)
		n := xalProperListLen(alTail(condE))
		if (alEq(hd, alSym("not")) && (n == 1)) {
			return xalT12NarrowSymof(alHead(args), (!alTruthy(pol)), symof)
		} else if (alEq(hd, alSym("and")) && alTruthy(pol)) {
			return xalT12NarrowSymofList(args, true, symof)
		} else if (alEq(hd, alSym("or")) && (!alTruthy(pol))) {
			return xalT12NarrowSymofList(args, nil, symof)
		} else if ((alEq(hd, alSym("eq")) || alEq(hd, alSym("equal"))) && (n == 2)) {
			a := nth(0, args)
			b := nth(1, args)
			an := xalT12SymlitName(a)
			bn := xalT12SymlitName(b)
			v := func() any {
				if (symbolp(a) && (!(bn == nil))) {
					return a
				} else if (symbolp(b) && (!(an == nil))) {
					return b
				} else {
					return nil
				}
			}()
			nm := func() any { if (an == nil) { return bn }; return an }()
			if ((v == nil) || (nm == nil) || (!(alHas(symof, v)))) {
				return symof
			} else {
				ent := alGet(symof, v)
				if (alAt(ent, 0) == nil) {
					if alTruthy(pol) {
						return alNarrow[map[any]any](alPut(symof, v, []any{true, []any{nm}, true}))
					} else {
						return symof
					}
				} else {
					ms := alAt(ent, 1)
					if alTruthy(pol) {
						if alTruthy(xalT12MemberP(nm, ms)) {
							return alNarrow[map[any]any](alPut(symof, v, []any{true, []any{nm}, true}))
						} else {
							return symof
						}
					} else {
						rest := xalT12DropMember(nm, ms, nil)
						if (rest == nil) {
							return symof
						} else {
							return alNarrow[map[any]any](alPut(symof, v, []any{true, rest, true}))
						}
					}
				}
			}
		} else {
			return symof
		}
	}
}

// Folds `xal-t12-narrow-symof` across a list of conjuncts or negated disjuncts.
// local
func xalT12NarrowSymofList(cs any, pol bool, symof map[any]any) map[any]any {
	if (!pairp(cs)) {
		return symof
	} else {
		return xalT12NarrowSymofList(alTail(cs), pol, xalT12NarrowSymof(alHead(cs), pol, symof))
	}
}

// Walks an expression list validating every `case` with flow-sensitive `symof` narrowing.
// local
func xalT12CheckCasesList(es any, symof map[any]any) *string {
	if (!pairp(es)) {
		return nil
	} else {
		m := xalT12CheckCasesExpr(alHead(es), symof)
		if (m == nil) {
			return xalT12CheckCasesList(alTail(es), symof)
		} else {
			return m
		}
	}
}

// Walks `cond` clauses sequentially, propagating negated test narrowings to subsequent clauses.
// local
func xalT12CheckCasesCond(cls any, symof map[any]any) *string {
	if (!pairp(cls)) {
		return nil
	} else {
		cl := alHead(cls)
		if (!pairp(cl)) {
			return xalT12CheckCasesCond(alTail(cls), symof)
		} else {
			test := alHead(cl)
			m1 := xalT12CheckCasesExpr(test, symof)
			if (!(m1 == nil)) {
				return m1
			} else {
				m2 := xalT12CheckCasesList(alTail(cl), xalT12NarrowSymof(test, true, symof))
				if (!(m2 == nil)) {
					return m2
				} else {
					return xalT12CheckCasesCond(alTail(cls), xalT12NarrowSymof(test, nil, symof))
				}
			}
		}
	}
}

// Walks `case` clause bodies without descending into datum key lists.
// local
func xalT12CheckCasesCls(cls any, symof map[any]any) *string {
	if (!pairp(cls)) {
		return nil
	} else {
		cl := alHead(cls)
		if (pairp(cl) && pairp(alTail(cl))) {
			m := xalT12CheckCasesList(alTail(cl), symof)
			if (m == nil) {
				return xalT12CheckCasesCls(alTail(cls), symof)
			} else {
				return m
			}
		} else {
			return xalT12CheckCasesCls(alTail(cls), symof)
		}
	}
}

// Walks `match` clause guards and bodies, skipping patterns.
// local
func xalT12CheckCasesMatch(cls any, symof map[any]any) *string {
	if (!pairp(cls)) {
		return nil
	} else {
		sr := xalSplitMatchClause(alHead(cls))
		if (alAt(sr, 0) == nil) {
			return xalT12CheckCasesMatch(alTail(cls), symof)
		} else {
			m1 := func() any { if alTruthy(alAt(sr, 2)) { return xalT12CheckCasesExpr(alAt(sr, 3), symof) }; return nil }()
			if (!(m1 == nil)) {
				return m1
			} else {
				m2 := xalT12CheckCasesList(alAt(sr, 4), symof)
				if (m2 == nil) {
					return xalT12CheckCasesMatch(alTail(cls), symof)
				} else {
					return m2
				}
			}
		}
	}
}

// Flow-sensitive `case` audit over one expression, narrowing `symof` across `if`, `cond`, `and` and `or`.
// local
func xalT12CheckCasesExpr(e any, symof map[any]any) *string {
	if (!(pairp(e) && alTruthy(xalProperListP(e)))) {
		return nil
	} else {
		hd := alHead(e)
		args := alTail(e)
		if (!symbolp(hd)) {
			return xalT12CheckCasesList(e, symof)
		} else if alEq(hd, alSym("quote")) {
			return nil
		} else if (alEq(hd, alSym("if")) && (xalProperListLen(args) >= 2)) {
			c := nth(0, args)
			m1 := xalT12CheckCasesExpr(c, symof)
			if (!(m1 == nil)) {
				return m1
			} else {
				m2 := xalT12CheckCasesExpr(nth(1, args), xalT12NarrowSymof(c, true, symof))
				if (!(m2 == nil)) {
					return m2
				} else if (xalProperListLen(args) >= 3) {
					return xalT12CheckCasesExpr(nth(2, args), xalT12NarrowSymof(c, nil, symof))
				} else {
					return nil
				}
			}
		} else if alEq(hd, alSym("cond")) {
			return xalT12CheckCasesCond(args, symof)
		} else if alTruthy(xalT12CaseFormP(e)) {
			m1 := xalT12CheckCasesExpr(alHead(alTail(e)), symof)
			if (!(m1 == nil)) {
				return m1
			} else {
				m2 := func() any {
					if (symbolp(alHead(alTail(e))) && alHas(symof, alHead(alTail(e)))) {
						ent := alGet(symof, alHead(alTail(e)))
						return xalT12CheckOneCase(e, alAt(ent, 1), alAt(ent, 0), alAt(ent, 2))
					} else {
						return nil
					}
				}()
				if (!(m2 == nil)) {
					return m2
				} else {
					return xalT12CheckCasesCls(alTail(alTail(e)), symof)
				}
			}
		} else if alTruthy(xalT12MatchFormP(e)) {
			m1 := xalT12CheckCasesExpr(alHead(alTail(e)), symof)
			if (m1 == nil) {
				return xalT12CheckCasesMatch(alTail(alTail(e)), symof)
			} else {
				return m1
			}
		} else {
			return xalT12CheckCasesList(args, symof)
		}
	}
}

// Statically known length descriptor of one argument: `(lit . k)` when the caller's declared type
// carries a literal length, `(var . M)` for a rigid caller length variable, nil when unknown.
// local
func xalT12ArgLenDesc(a any, tyof map[any]any, tparams any) any {
	if (!(symbolp(a) && alHas(tyof, a))) {
		return nil
	} else {
		ty := alGet(tyof, a)
		parts := xalT12VecTypeParts(ty)
		if (parts == nil) {
			return nil
		} else if (!(xalVecLenLitP(alTail(parts)) == nil)) {
			return alCons(alSym("lit"), alTail(parts))
		} else if (!(xalT12TypeLenvar(ty, tparams) == nil)) {
			return alCons(alSym("var"), alTail(parts))
		} else {
			return nil
		}
	}
}

// Prints a length descriptor for the rejection message.
// local
func xalT12DescStr(d any) string {
	if alEq(alHead(d), alSym("lit")) {
		return alStr(alTail(d))
	} else {
		return alCat("rigid ", alStr(alTail(d)))
	}
}

// Compares the caller-side descriptors bound to ONE callee length variable, rejecting a call that
// would instantiate it two different ways.
// local
func xalT12CheckOneLv(descs any, args any, lv any, callee any, tyof map[any]any, tparams any, known any, modelled bool, unknown bool) *string {
	if (!pairp(descs)) {
		if (alTruthy(unknown) && (modelled == nil)) {
			return alCat("Type error: call to ", alStr(callee), " cannot pin length variable ", alStr(lv), " on an unmodelled float lane; no proof obligation would check it")
		} else {
			panic("non-exhaustive")
		}
	} else {
		d := alHead(descs)
		a := func() any { if pairp(args) { return alHead(args) }; return nil }()
		hit := (pairp(d) && alEq(alHead(d), lv))
		cur := func() any { if alTruthy(hit) { return xalT12ArgLenDesc(a, tyof, tparams) }; return nil }()
		rest := func() any { if pairp(args) { return alTail(args) }; return nil }()
		mod2 := alOr(modelled, func() any { return alAnd(hit, func() any { return alTail(d) }) })
		unk2 := alOr(unknown, func() any { return alAnd(hit, func() any { return (cur == nil) }) })
		if (cur == nil) {
			return xalT12CheckOneLv(alTail(descs), rest, lv, callee, tyof, tparams, known, mod2, unk2)
		} else if (known == nil) {
			return xalT12CheckOneLv(alTail(descs), rest, lv, callee, tyof, tparams, cur, mod2, unk2)
		} else if alEqual(known, cur) {
			return xalT12CheckOneLv(alTail(descs), rest, lv, callee, tyof, tparams, known, mod2, unk2)
		} else {
			return alCat("Type error: call to ", alStr(callee), " instantiates length variable ", alStr(lv), " as both ", xalT12DescStr(known), " and ", xalT12DescStr(cur))
		}
	}
}

// Checks every length variable a callee binds, at one call site.
// local
func xalT12CheckCallLvs(lvs any, descs any, args any, callee any, tyof map[any]any, tparams any) *string {
	if (!pairp(lvs)) {
		return nil
	} else {
		msg := xalT12CheckOneLv(descs, args, alHead(lvs), callee, tyof, tparams, nil, nil, nil)
		if (msg == nil) {
			return xalT12CheckCallLvs(alTail(lvs), descs, args, callee, tyof, tparams)
		} else {
			return msg
		}
	}
}

// Validates length agreement at every call to a length-indexed callee inside one body.
// local
func xalT12CheckCalls(nodes []any, lvsigs map[any]any, tyof map[any]any, tparams any) *string {
	if (nodes == nil) {
		return nil
	} else {
		e := alHead(nodes)
		if (!(pairp(e) && alTruthy(xalProperListP(e)) && symbolp(alHead(e)) && alHas(lvsigs, alHead(e)))) {
			return xalT12CheckCalls(alTail(nodes), lvsigs, tyof, tparams)
		} else {
			sig := alGet(lvsigs, alHead(e))
			msg := xalT12CheckCallLvs(alHead(sig), alTail(sig), alTail(e), alHead(e), tyof, tparams)
			if (msg == nil) {
				return xalT12CheckCalls(alTail(nodes), lvsigs, tyof, tparams)
			} else {
				return msg
			}
		}
	}
}

// Builds `name -> declared type` for the fixed parameters, used by the length-descriptor and
// raw-positional-write checks.
// local
func xalT12TypeEnv(names any, types any, acc map[any]any) map[any]any {
	if ((!pairp(names)) || (!pairp(types))) {
		return acc
	} else {
		return xalT12TypeEnv(
			alTail(names),
			alTail(types),
			func() any { if (alHead(types) == nil) { return acc }; return alPut(acc, alHead(names), alHead(types)) }(),
		)
	}
}

// Resolves one parameter's symbol-kind entry: `(vec t members nil)` for a closed singleton symbol
// union, `(vec nil nil nil)` for a plain `sym`, nil when the parameter is not symbol-kinded.
// local
func xalT12SymEntry(ty any, amap map[any]any, tmap any) any {
	al := xalT12LookupAlias(ty, amap, tmap)
	eff := func() any { if ((!(al == nil)) && alEq(alHead(al), alSym("symset"))) { return alTail(al) }; return ty }()
	k := xalT12SymsetKind(eff)
	if (!(k == nil)) {
		return []any{true, xalT12SymsetMembers(k), nil}
	} else if (symbolp(ty) &&
		(!(ty == nil)) &&
		alTruthy(func() any {
			s := xalUnbangTypeStr(ty)
			return (alEqual(s, "sym") || alEqual(s, "symbol"))
		}())) {
		return []any{nil, nil, nil}
	} else {
		return nil
	}
}

// Builds the symbol-scrutinee environment the `case` audit consults.
// local
func xalT12SymEnv(names any, types any, amap map[any]any, tmap any, acc map[any]any) map[any]any {
	if ((!pairp(names)) || (!pairp(types))) {
		return acc
	} else {
		e := xalT12SymEntry(alHead(types), amap, tmap)
		return xalT12SymEnv(
			alTail(names),
			alTail(types),
			amap,
			tmap,
			func() any { if (e == nil) { return acc }; return alPut(acc, alHead(names), e) }(),
		)
	}
}

// Maps a parameter name to its declared type SYMBOL, for the declared-struct/ADT write guard.
// local
func xalT12DeclEnv(names any, types any, acc map[any]any) map[any]any {
	if ((!pairp(names)) || (!pairp(types))) {
		return acc
	} else {
		return xalT12DeclEnv(
			alTail(names),
			alTail(types),
			func() any { if (symbolp(alHead(types)) && (!(alHead(types) == nil))) { return alPut(acc, alHead(names), alHead(types)) }; return acc }(),
		)
	}
}

// Wraps a list of contract expressions as `(requires ...)` or `(ensures ...)` forms.
// local
func xalT12ContractForms(kw AlSym, xs any, acc []any) []any {
	if (!pairp(xs)) {
		return reverse(acc)
	} else {
		return xalT12ContractForms(kw, alTail(xs), alCons([]any{kw, alHead(xs)}, acc))
	}
}

// Runs the three body audits of one function: flow-sensitive `case` well-formedness over symbol scrutinees,
// the raw positional write guard, and static call-site length agreement.
// local
func xalT12BodyAudits(bforms any, nodes []any, symof map[any]any, tyof map[any]any, decls map[any]bool, lvsigs map[any]any, tparams any, denv map[any]any) *string {
	m1 := xalT12CheckCasesList(bforms, symof)
	if (!(m1 == nil)) {
		return m1
	} else {
		m2 := xalT12CheckVecSet(nodes, denv, decls)
		if (!(m2 == nil)) {
			return m2
		} else {
			return xalT12CheckCalls(nodes, lvsigs, tyof, tparams)
		}
	}
}

// Rewrites one `def`/`def-`/`defun`/`defun-local`: erases Wave-T12 annotations to their base
// types and prepends the implicit `requires` (pure functions only) and `ensures` they denote.
// local
func xalT12RwDefun(f any, amap map[any]any, tmap any, srefs map[any]any, crefs map[any]any, decls map[any]bool, lvsigs map[any]any) struct{ Head bool; Tail any } {
	hres := xalParseDefunHeaderChecked(alHead(alTail(f)))
	praw := nth(2, f)
	if ((alHead(hres) == nil) || (!alTruthy(xalProperListP(praw)))) {
		return struct{ Head bool; Tail any }{Head: true, Tail: f}
	} else {
		hr := alTail(hres)
		tparams := alAt(hr, 1)
		sig := xalModSplitDefunSig(alTail(alTail(alTail(f))))
		hasret := alAt(sig, 0)
		rawret := alAt(sig, 1)
		hascap := alAt(sig, 2)
		rawcap := alAt(sig, 3)
		bforms := alAt(sig, 4)
		pinfo := xalParseParamListWith(praw, true)
		if (alHead(pinfo) == nil) {
			return struct{ Head bool; Tail any }{Head: true, Tail: f}
		} else {
			info := alTail(pinfo)
			names := alAt(info, 0)
			types := alAt(info, 1)
			hasCmp := xalT21cSigHasCompoundP(
				types,
				func() any { if alTruthy(hasret) { return rawret }; return nil }(),
			)
			shapeMsg := func() any {
				if alTruthy(hasCmp) {
					return nil
				} else {
					return xalT12CheckLenShapes(
						types,
						func() any { if alTruthy(hasret) { return rawret }; return nil }(),
						tparams,
					)
				}
			}()
			if (!(shapeMsg == nil)) {
				return xalT12Err(shapeMsg)
			} else {
				return xalT12RwDefunIn(
					f,
					hr,
					praw,
					tparams,
					hasret,
					rawret,
					hascap,
					rawcap,
					bforms,
					names,
					types,
					amap,
					tmap,
					srefs,
					crefs,
					decls,
					lvsigs,
				)
			}
		}
	}
}

// Second half of the function rewrite: fact generation, body audits and reassembly.
// local
func xalT12RwDefunIn(f any, hr any, praw any, tparams any, hasret bool, rawret any, hascap bool, rawcap any, bforms any, names any, types any, amap map[any]any, tmap any, srefs map[any]any, crefs map[any]any, decls map[any]bool, lvsigs map[any]any) struct{ Head bool; Tail any } {
	lvr := func() any {
		if alTruthy(xalT21cSigHasCompoundP(
			types,
			func() any { if alTruthy(hasret) { return rawret }; return nil }(),
		)) {
			return xalT21cVlenSigFacts(
				names,
				types,
				func() any { if alTruthy(hasret) { return rawret }; return nil }(),
				tparams,
				alStr(alAt(hr, 0)),
			)
		} else {
			return xalT12LenvarLoop(
				tparams,
				names,
				types,
				func() any { if alTruthy(hasret) { return rawret }; return nil }(),
				tparams,
				nil,
				nil,
			)
		}
	}()
	pr := xalT12RwParams(praw, amap, tmap, srefs, nil, nil)
	rr := xalT12RwRet(
		func() any { if alTruthy(hasret) { return rawret }; return nil }(),
		amap,
		tmap,
		srefs,
	)
	if (alHead(lvr) == nil) {
		return lvr
	} else if (alHead(pr) == nil) {
		return pr
	} else if (alAt(rr, 0) == nil) {
		return xalT12Err(alAt(rr, 1))
	} else {
		scope := xalT12ScopeInfo(bforms)
		counts := alHead(scope)
		als := alTail(scope)
		pset := xalT12DropShadowed(mapKeys(counts), xalT12SymsLoop([]any{names}, map[any]any{}), counts)
		nodes := xalT12BodyNodes(bforms)
		tyof := xalT12ScopeEnv(xalT12TypeEnv(names, types, map[any]any{}), counts, als, 4)
		denv := xalT12ScopeEnv(xalT12DeclEnv(names, types, map[any]any{}), counts, als, 4)
		symof := xalT12ScopeEnv(xalT12SymEnv(names, types, amap, tmap, map[any]any{}), counts, als, 4)
		audit := xalT12BodyAudits(bforms, nodes, symof, tyof, decls, lvsigs, tparams, denv)
		ctor := func() any { if (audit == nil) { return xalT12CollectCtorEns(nodes, crefs, pset, nil) }; return alCons(true, nil) }()
		if (!(audit == nil)) {
			return xalT12Err(audit)
		} else if (alHead(ctor) == nil) {
			return ctor
		} else {
			pureP := xalT12PureP(hascap, rawcap)
			reqs := func() any { if alTruthy(pureP) { return xalAppendFast(alTail(alTail(pr)), alHead(alTail(lvr))) }; return nil }()
			ens := xalAppendFast(
				func() any { if (alAt(rr, 2) == nil) { return nil }; return []any{alAt(rr, 2)} }(),
				xalAppendFast(alTail(alTail(lvr)), alTail(ctor)),
			)
			cforms := xalAppendFast(
				xalT12ContractForms(alSym("requires"), reqs, nil),
				xalT12ContractForms(alSym("ensures"), ens, nil),
			)
			tail := xalAppendFast(cforms, bforms)
			withcap := func() any { if alTruthy(hascap) { return alCons(rawcap, tail) }; return tail }()
			nrest := func() any { if alTruthy(hasret) { return alCons(alSym("->"), alCons(alAt(rr, 1), withcap)) }; return withcap }()
			return struct{ Head bool; Tail any }{Head: true, Tail: alCons(alHead(f), alCons(alHead(alTail(f)), alCons(alHead(alTail(pr)), nrest)))}
		}
	}
}

// `xal-collect-type-names-loop` pre-scans only `struct` and `data`, so the pass adds the 0-arity
// `(type ...)` alias names itself: a refinement may chain on another refined alias, and a binder
// may not shadow a declared type name.
// local
func xalT12AddAliasNames(forms any, tmap any) any {
	if (!pairp(forms)) {
		return tmap
	} else {
		f := alHead(forms)
		if (alEqual(xalT12HeadName(f), "type") &&
			(xalProperListLen(f) >= 3) &&
			symbolp(alHead(alTail(f))) &&
			(!(alHead(alTail(f)) == nil)) &&
			(!(alEq(alHead(alTail(f)), true)))) {
			return xalT12AddAliasNames(alTail(forms), alPut(tmap, alHead(alTail(f)), 0))
		} else {
			return xalT12AddAliasNames(alTail(forms), tmap)
		}
	}
}

// Collects the names of every declared `struct` and `data` type, whose values may only be built
// through their generated constructors.
// local
func xalT12CollectDecls(forms any, acc map[any]bool) map[any]bool {
	if (!pairp(forms)) {
		return acc
	} else {
		f := alHead(forms)
		hn := xalT12HeadName(f)
		if ((alEqual(hn, "struct") || alEqual(hn, "defstruct") || alEqual(hn, "data")) &&
			(xalProperListLen(f) >= 2)) {
			hdr := xalParseTypeHeader(alHead(alTail(f)))
			return xalT12CollectDecls(
				alTail(forms),
				func() any { if (hdr == nil) { return acc }; return alPut(acc, alAt(hdr, 0), true) }(),
			)
		} else {
			return xalT12CollectDecls(alTail(forms), acc)
		}
	}
}

// Per-parameter length-variable descriptor list of one signature (nil where a parameter carries
// no length variable), paired with the distinct length variables the signature binds.
// local
func xalT12SigDescs(types any, tparams any, acc []any, lvs []any) struct{ Head any; Tail any } {
	if (!pairp(types)) {
		return struct{ Head any; Tail any }{Head: reverse(lvs), Tail: reverse(acc)}
	} else {
		lv := xalT12TypeLenvar(alHead(types), tparams)
		return xalT12SigDescs(
			alTail(types),
			tparams,
			alCons(func() any { if (lv == nil) { return nil }; return alCons(lv, (!(xalT12LenTerm(alHead(types), alSym("x")) == nil))) }(), acc),
			func() any { if ((lv == nil) || (!(member(lv, lvs) == nil))) { return lvs }; return alCons(lv, lvs) }(),
		)
	}
}

// Builds the table of length-indexed callee signatures the call-site agreement check consults.
// local
func xalT12CollectLvsigs(forms any, acc map[any]any) map[any]any {
	if (!pairp(forms)) {
		return acc
	} else {
		f := alHead(forms)
		if (!alTruthy(xalT12DefunFormP(f))) {
			return xalT12CollectLvsigs(alTail(forms), acc)
		} else {
			hres := xalParseDefunHeaderChecked(alHead(alTail(f)))
			pinfo := func() any { if alTruthy(xalProperListP(nth(2, f))) { return xalParseParamListWith(nth(2, f), true) }; return alCons(nil, nil) }()
			if ((alHead(hres) == nil) || (alHead(pinfo) == nil) || (alAt(alTail(hres), 1) == nil)) {
				return xalT12CollectLvsigs(alTail(forms), acc)
			} else {
				hr := alTail(hres)
				sd := xalT12SigDescs(alAt(alTail(pinfo), 1), alAt(hr, 1), nil, nil)
				return xalT12CollectLvsigs(
					alTail(forms),
					func() any { if (alHead(sd) == nil) { return acc }; return alPut(acc, alAt(hr, 0), sd) }(),
				)
			}
		}
	}
}

// First rewriting pass: `struct` and `data` declarations, which must be known before any function
// can reference their field invariants.
// local
func xalT12PassDecls(forms any, amap map[any]any, tmap any, acc []any, srefs map[any]any, crefs map[any]any) struct{ Head bool; Tail any } {
	if (!pairp(forms)) {
		return struct{ Head bool; Tail any }{Head: true, Tail: []any{reverse(acc), srefs, crefs}}
	} else {
		f := alHead(forms)
		hn := xalT12HeadName(f)
		if ((alEqual(hn, "struct") || alEqual(hn, "defstruct")) && (xalProperListLen(f) >= 2)) {
			r := xalT12RwStruct(f, amap, tmap, srefs, crefs)
			if (alHead(r) == nil) {
				return r
			} else {
				return xalT12PassDecls(
					alTail(forms),
					amap,
					tmap,
					alCons(alAt(alTail(r), 0), acc),
					alAt(alTail(r), 1),
					alAt(alTail(r), 2),
				)
			}
		} else if (alEqual(hn, "data") && (xalProperListLen(f) >= 2)) {
			r := xalT12RwData(f, amap, tmap, crefs)
			if (alHead(r) == nil) {
				return r
			} else {
				return xalT12PassDecls(
					alTail(forms),
					amap,
					tmap,
					alCons(alHead(alTail(r)), acc),
					srefs,
					alTail(alTail(r)),
				)
			}
		} else {
			return xalT12PassDecls(alTail(forms), amap, tmap, alCons(f, acc), srefs, crefs)
		}
	}
}

// Second rewriting pass: every function declaration, plus removal of the consumed Wave-T12
// `(type ...)` alias forms, which have no meaning left once their targets are inlined.
// local
func xalT12PassDefuns(forms any, amap map[any]any, tmap any, srefs map[any]any, crefs map[any]any, decls map[any]bool, lvsigs map[any]any, acc []any) struct{ Head bool; Tail any } {
	if (!pairp(forms)) {
		return struct{ Head bool; Tail any }{Head: true, Tail: reverse(acc)}
	} else {
		f := alHead(forms)
		if (alEqual(xalT12HeadName(f), "type") &&
			(xalProperListLen(f) == 3) &&
			symbolp(alHead(alTail(f))) &&
			alHas(amap, alHead(alTail(f))) &&
			alEq(alHead(alGet(amap, alHead(alTail(f)))), alSym("refine"))) {
			r := xalT12RwFieldType(alHead(alTail(f)), amap, tmap)
			if (alAt(r, 0) == nil) {
				return xalT12Err(alAt(r, 1))
			} else {
				return xalT12PassDefuns(
					alTail(forms),
					amap,
					tmap,
					srefs,
					crefs,
					decls,
					lvsigs,
					alCons([]any{alSym("type"), alHead(alTail(f)), xalT14RefType(alAt(r, 1), alAt(r, 2), alAt(r, 3))}, acc),
				)
			}
		} else if (alEqual(xalT12HeadName(f), "type") &&
			(xalProperListLen(f) == 3) &&
			symbolp(alHead(alTail(f))) &&
			alHas(amap, alHead(alTail(f))) &&
			alEq(alHead(alGet(amap, alHead(alTail(f)))), alSym("ctr"))) {
			cr := xalT18RwContainer(alTail(alGet(amap, alHead(alTail(f)))), alSym("__xal_a"), amap, tmap)
			if alEq(alAt(cr, 0), alSym("ok")) {
				return xalT12PassDefuns(
					alTail(forms),
					amap,
					tmap,
					srefs,
					crefs,
					decls,
					lvsigs,
					alCons([]any{alSym("type"), alHead(alTail(f)), alAt(cr, 1)}, acc),
				)
			} else {
				return xalT12Err(alAt(cr, 1))
			}
		} else if alTruthy(xalT12DefunFormP(f)) {
			r := xalT12RwDefun(f, amap, tmap, srefs, crefs, decls, lvsigs)
			if (alHead(r) == nil) {
				return r
			} else {
				return xalT12PassDefuns(alTail(forms), amap, tmap, srefs, crefs, decls, lvsigs, alCons(alTail(r), acc))
			}
		} else {
			return xalT12PassDefuns(alTail(forms), amap, tmap, srefs, crefs, decls, lvsigs, alCons(f, acc))
		}
	}
}

// Rejects a singleton symbol literal left in a container, map, option or any other nested type
// position, where nothing can discharge its membership fact.
// local
func xalT12CheckNested(forms any) *string {
	if (!pairp(forms)) {
		return nil
	} else {
		f := alHead(forms)
		if (alEqual(xalT12HeadName(f), "type") &&
			(xalProperListLen(f) == 3) &&
			alTruthy(xalT12NestedSymlitP(nth(2, f), true))) {
			return alCat("Type error: singleton symbol type is only valid in parameter, return, field and ", "alias positions, not nested in ", formatSexp(nth(2, f)))
		} else {
			return xalT12CheckNested(alTail(forms))
		}
	}
}

// Entry point: desugars Wave-T12 features #4, #5 and #6 into the existing implicit-contract
// pipeline, leaving every other form untouched.  Runs before type-alias expansion, so the rest of
// the extractor only ever sees syntax it already models.
func xalT12DesugarForms(forms any) struct{ Head bool; Tail any } {
	tmap := xalT12AddAliasNames(forms, xalCollectTypeNamesLoop(forms, map[any]any{}))
	return xalLetOk(
		(amap0(xalT12CollectAliases(forms, tmap, map[any]any{})))(),
		func() any {
			amap := xalT12ForwardAliases(forms, amap0, 8)
			nested := xalT12CheckNested(forms)
			cyc := xalT12ValidateAliases(mapKeys(amap), amap, tmap)
			hyg := func() any { if (nested == nil) { return xalT12CheckBinders(forms, tmap, xalT12CollectBlocked(forms, map[any]any{})) }; return nil }()
			pre := func() any {
				if (!(nested == nil)) {
					return nested
				} else if (!(cyc == nil)) {
					return cyc
				} else {
					return hyg
				}
			}()
			if (!(pre == nil)) {
				return xalT12Err(pre)
			} else {
				return xalLetOk(
					(d1(
						xalT12PassDecls(
							forms,
							xalT21aWithNtrefs(forms, amap, tmap),
							tmap,
							nil,
							map[any]any{},
							map[any]any{},
						),
					))(),
					func() any {
						forms1 := alAt(d1, 0)
						srefs := alAt(d1, 1)
						crefs := alAt(d1, 2)
						return xalT12PassDefuns(
							forms1,
							amap,
							tmap,
							srefs,
							crefs,
							xalT12CollectDecls(forms1, map[any]any{}),
							xalT12CollectLvsigs(forms1, map[any]any{}),
							nil,
						)
					}(),
				)
			}
		}(),
	)
}

// Binder names introduced by one `let`-style binding list, paired with the bare symbol each is
// bound to when there is one, which is what makes an alias resolvable.
// local
func xalT12LetBinders(binds any, counts map[any]int64, als map[any]any) struct{ Head any; Tail any } {
	if (!pairp(binds)) {
		return struct{ Head any; Tail any }{Head: counts, Tail: als}
	} else {
		b := alHead(binds)
		lp := func() any { if (pairp(b) && (xalProperListLen(b) == 2)) { return xalLetLhsParts(alHead(b)) }; return nil }()
		if (lp == nil) {
			return xalT12LetBinders(
				alTail(binds),
				func() any { if pairp(b) { return xalT12Bump(counts, xalLetLhsSym(alHead(b))) }; return counts }(),
				als,
			)
		} else {
			v := alAt(lp, 0)
			rhs := alHead(alTail(b))
			return xalT12LetBinders(
				alTail(binds),
				xalT12Bump(counts, v),
				func() any { if (symbolp(rhs) && (!(rhs == nil)) && (!(alEq(rhs, true)))) { return alPut(als, v, rhs) }; return als }(),
			)
		}
	}
}

// Counts one more lexical binding of a name; a name bound more than once never yields an alias.
// local
func xalT12Bump(counts map[any]int64, v any) map[any]int64 {
	if (!(symbolp(v) && (!(v == nil)) && (!(alEq(v, true))))) {
		return counts
	} else {
		return alNarrow[map[any]int64](alPut(counts, v, alWrap((1 + alMapGetOr(counts, v, 0)))))
	}
}

// Counts every symbol appearing in a binder region (a `bind` variable list, a lambda parameter
// list or a `match` pattern), deliberately over-collecting so shadowing is never missed.
// local
func xalT12BumpAll(e any, counts map[any]int64) map[any]int64 {
	return xalT12BumpKeys(mapKeys(xalT12SymsLoop([]any{e}, map[any]any{})), counts)
}

// Folds a collected symbol set into the shadowing counts.
// local
func xalT12BumpKeys(ks any, counts map[any]int64) map[any]int64 {
	if (!pairp(ks)) {
		return counts
	} else {
		return xalT12BumpKeys(alTail(ks), xalT12Bump(counts, alHead(ks)))
	}
}

// Walks a body recording every lexically bound name and every single-binding `let` alias of a
// bare symbol.  The constructor, `case` and call-site audits all read this, so a parameter whose
// name is shadowed anywhere loses its meaning and an alias of a parameter gains it.
// local
func xalT12ScopeLoop(stk []any, counts map[any]int64, als map[any]any) struct{ Head any; Tail any } {
	if (stk == nil) {
		return struct{ Head any; Tail any }{Head: counts, Tail: als}
	} else {
		e := alHead(stk)
		rem := alTail(stk)
		if (!pairp(e)) {
			return xalT12ScopeLoop(rem, counts, als)
		} else if (!alTruthy(xalProperListP(e))) {
			return xalT12ScopeLoop(alCons(alHead(e), alCons(alTail(e), rem)), counts, als)
		} else if (symbolp(alHead(e)) &&
			(xalProperListLen(e) >= 2) &&
			(alEq(alHead(e), alSym("let")) ||
				alEq(alHead(e), alSym("let*")) ||
				alEq(alHead(e), alSym("par-let"))) &&
			alTruthy(xalProperListP(alHead(alTail(e))))) {
			r := xalT12LetBinders(alHead(alTail(e)), counts, als)
			return xalT12ScopeLoop(xalRevAppend(alTail(e), rem), alHead(r), alTail(r))
		} else if (symbolp(alHead(e)) &&
			(xalProperListLen(e) >= 2) &&
			(alEq(alHead(e), alSym("bind")) ||
				alEq(alHead(e), alSym("mv-let")) ||
				alEq(alHead(e), alSym("lambda")))) {
			return xalT12ScopeLoop(
				xalRevAppend(alTail(alTail(e)), rem),
				xalT12BumpAll(alHead(alTail(e)), counts),
				als,
			)
		} else if alTruthy(xalT12MatchFormP(e)) {
			return xalT12ScopeLoop(
				xalRevAppend(alTail(alTail(e)), alCons(alHead(alTail(e)), rem)),
				xalT12BumpAll(xalT12MatchPats(alTail(alTail(e)), nil), counts),
				als,
			)
		} else {
			return xalT12ScopeLoop(
				func() any { if pairp(alHead(e)) { return alCons(alHead(e), xalRevAppend(alTail(e), rem)) }; return xalRevAppend(alTail(e), rem) }(),
				counts,
				als,
			)
		}
	}
}

// Collects every `match` clause pattern of one form, for the shadowing count.
// local
func xalT12MatchPats(cls any, acc []any) []any {
	if (!pairp(cls)) {
		return reverse(acc)
	} else {
		sr := xalSplitMatchClause(alHead(cls))
		return xalT12MatchPats(
			alTail(cls),
			func() any { if alTruthy(alAt(sr, 0)) { return alCons(alAt(sr, 1), acc) }; return acc }(),
		)
	}
}

// Scope summary of one function body.
// local
func xalT12ScopeInfo(body any) struct{ Head any; Tail any } {
	return xalT12ScopeLoop([]any{body}, map[any]any{}, map[any]any{})
}

// Drops every shadowed name from an environment: inside the body that name no longer denotes the
// parameter, so no fact about the parameter may be attached to it.
// local
func xalT12DropShadowed(ks any, env map[any]any, counts map[any]int64) map[any]any {
	if (!pairp(ks)) {
		return env
	} else {
		return xalT12DropShadowed(
			alTail(ks),
			func() any { if alHas(counts, alHead(ks)) { return alDel(env, alHead(ks)) }; return env }(),
			counts,
		)
	}
}

// Extends an environment with the `let` aliases that resolve to an entry already in it, so a
// `(let ((x m)) ...)` alias of a parameter is audited exactly as the parameter is.
// local
func xalT12AddAliases(ks any, env map[any]any, als map[any]any, counts map[any]int64) map[any]any {
	if (!pairp(ks)) {
		return env
	} else {
		k := alHead(ks)
		src := alGet(als, k)
		return xalT12AddAliases(
			alTail(ks),
			func() any { if ((alMapGetOr(counts, k, 0) == 1) && alHas(env, src)) { return alPut(env, k, alGet(env, src)) }; return env }(),
			als,
			counts,
		)
	}
}

// Applies shadowing and aliasing to one environment, repeated so a chain of aliases resolves.
// local
func xalT12ScopeEnv(env map[any]any, counts map[any]int64, als map[any]any, n int64) map[any]any {
	e0 := xalT12DropShadowed(mapKeys(counts), env, counts)
	return xalT12ScopeEnvLoop(e0, als, counts, n)
}

// Iterates alias resolution to a fixed depth so `(let ((x m) (y x)) ...)` resolves `y` too.
// local
func xalT12ScopeEnvLoop(env map[any]any, als map[any]any, counts map[any]int64, n int64) map[any]any {
	if (n <= 0) {
		return env
	} else {
		return xalT12ScopeEnvLoop(
			xalT12AddAliases(mapKeys(als), env, als, counts),
			als,
			counts,
			alWrap((n - 1)),
		)
	}
}

// Names a refinement binder may not shadow: declared nominal `struct`/`data` names plus every
// `data` variant name. Type aliases are per-declaration and do not block binders in sibling aliases.
// local
func xalT12CollectBlocked(forms any, acc map[any]bool) map[any]bool {
	if (!pairp(forms)) {
		return acc
	} else {
		f := alHead(forms)
		hn := xalT12HeadName(f)
		if (!((xalProperListLen(f) >= 2) &&
			(alEqual(hn, "struct") || alEqual(hn, "defstruct") || alEqual(hn, "data")))) {
			return xalT12CollectBlocked(alTail(forms), acc)
		} else {
			hdr := xalParseTypeHeader(alHead(alTail(f)))
			a1 := func() any { if (hdr == nil) { return acc }; return alPut(acc, alAt(hdr, 0), true) }()
			return xalT12CollectBlocked(
				alTail(forms),
				func() any { if alEqual(hn, "data") { return xalT12AddVariantNames(alTail(alTail(f)), a1) }; return a1 }(),
			)
		}
	}
}

// Adds every `data` variant name to the blocked-binder set.
// local
func xalT12AddVariantNames(vs any, acc map[any]bool) map[any]bool {
	if (!pairp(vs)) {
		return acc
	} else {
		v := alHead(vs)
		return xalT12AddVariantNames(
			alTail(vs),
			func() any {
				if (symbolp(v) && (!(v == nil)) && (!(alEq(v, true)))) {
					return alPut(acc, v, true)
				} else if (pairp(v) && symbolp(alHead(v)) && (!(alHead(v) == nil))) {
					return alPut(acc, alHead(v), true)
				} else {
					return acc
				}
			}(),
		)
	}
}

// Walks one declaration for refinement shapes, checking binder hygiene and the predicate cap.
// `self` is the enclosing alias name, the one name a binder is allowed to shadow.
// local
func xalT12BinderScan(stk []any, tmap any, blocked map[any]bool, self any) *string {
	if (stk == nil) {
		return nil
	} else {
		e := alHead(stk)
		rem := alTail(stk)
		if (!pairp(e)) {
			return xalT12BinderScan(rem, tmap, blocked, self)
		} else if (!alTruthy(xalProperListP(e))) {
			return xalT12BinderScan(alCons(alHead(e), alCons(alTail(e), rem)), tmap, blocked, self)
		} else if alTruthy(xalT12RefineFormP(e, tmap)) {
			msg := xalT12BinderScanOne(e, tmap, blocked, self)
			if (msg == nil) {
				return xalT12BinderScan(rem, tmap, blocked, self)
			} else {
				return msg
			}
		} else {
			return xalT12BinderScan(xalRevAppend(e, rem), tmap, blocked, self)
		}
	}
}

// Hygiene and cap verdict for one refinement shape.
// local
func xalT12BinderScanOne(e any, tmap any, blocked map[any]bool, self any) *string {
	hyg := xalT12BinderHygieneError(alHead(alTail(e)), blocked, self)
	cap_2 := xalT12PredCapError(e)
	if (hyg == nil) {
		return cap_2
	} else {
		return hyg
	}
}

// Checks every alias target and every struct or ADT field of the program for binder hygiene and
// the shared predicate cap, before any rewriting happens.
// local
func xalT12CheckBinders(forms any, tmap any, blocked map[any]bool) *string {
	if (!pairp(forms)) {
		return nil
	} else {
		f := alHead(forms)
		hn := xalT12HeadName(f)
		self := func() any { if (alEqual(hn, "type") && (xalProperListLen(f) >= 3) && symbolp(alHead(alTail(f)))) { return alHead(alTail(f)) }; return nil }()
		msg := func() any { if ((!(self == nil)) || alEqual(hn, "struct") || alEqual(hn, "defstruct") || alEqual(hn, "data")) { return xalT12BinderScan([]any{alTail(alTail(f))}, tmap, blocked, self) }; return nil }()
		if (msg == nil) {
			return xalT12CheckBinders(alTail(forms), tmap, blocked)
		} else {
			return msg
		}
	}
}

// Constructor, struct maker and `-with-` updater names whose arguments carry a Wave-T12 field obligation, keyed for
// the Wave-T14-1 fail-closed scan of code the Lean model never extracts. Malformed declarations yield an empty set;
// the main pass reports them.
func xalT12CtorRefNames(forms any) map[any]bool {
	tmap := xalT12AddAliasNames(forms, xalCollectTypeNamesLoop(forms, map[any]any{}))
	ar := xalT12CollectAliases(forms, tmap, map[any]any{})
	if (alHead(ar) == nil) {
		return map[any]bool{}
	} else {
		d1 := xalT12PassDecls(
			forms,
			xalT21aWithNtrefs(forms, xalT12ForwardAliases(forms, alTail(ar), 8), tmap),
			tmap,
			nil,
			map[any]any{},
			map[any]any{},
		)
		if (alHead(d1) == nil) {
			return map[any]bool{}
		} else {
			return xalT12KeysSet(mapKeys(alAt(alTail(d1), 2)), map[any]any{})
		}
	}
}

// Folds a key list into a name set.
// local
func xalT12KeysSet(ks []any, acc map[any]bool) map[any]bool {
	if (ks == nil) {
		return acc
	} else {
		return xalT12KeysSet(alTail(ks), alPut(acc, alHead(ks), true))
	}
}

