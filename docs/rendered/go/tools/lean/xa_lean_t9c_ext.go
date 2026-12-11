// [Alien pure view (go) | 67 fns, 0 structs | 0 effectful]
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

// True when any element of `xs` satisfies `xal-t9c-dynamic-ann-p`.
// local
func xalT9cAnyCompatListP(xs any) bool {
	if (!pairp(xs)) {
		return nil
	} else if alTruthy(xalT9cDynamicAnnP(alHead(xs))) {
		return true
	} else {
		return xalT9cAnyCompatListP(alTail(xs))
	}
}

// Identifies dynamic slots for the tag-only fallback. xat9-audit checks structural compatibility first.
// local
func xalT9cDynamicAnnP(ann any) bool {
	if (symbolp(ann) && (!(ann == nil)) && alEqual(stringDowncase(alStr(ann)), "any")) {
		return true
	} else if (!(pairp(ann) && alTruthy(xalProperListP(ann)) && symbolp(alHead(ann)) && (!(alHead(ann) == nil)))) {
		return nil
	} else {
		h := stringDowncase(alStr(alHead(ann)))
		n := xalProperListLen(ann)
		if ((n == 2) && (alEqual(h, "list") || alEqual(h, "vec") || alEqual(h, "pvec") || alEqual(h, "?"))) {
			return xalT9cDynamicAnnP(nth(1, ann))
		} else if ((n == 3) && alEqual(h, "vec") && numberp(nth(2, ann))) {
			return xalT9cDynamicAnnP(nth(1, ann))
		} else if ((n == 3) && (alEqual(h, "pair") || alEqual(h, "map"))) {
			return (alTruthy(xalT9cDynamicAnnP(nth(1, ann))) && alTruthy(xalT9cDynamicAnnP(nth(2, ann))))
		} else if ((n >= 3) && (alEqual(h, "fn") || alEqual(h, "function"))) {
			return xalT9cDynamicAnnP(nth(2, ann))
		} else if alEqual(h, "or") {
			return xalT9cAnyCompatListP(alTail(ann))
		} else {
			return nil
		}
	}
}

// True when `ann` is `any` or `(map K V)` whose value type `V` is `any`-compatible.
// local
func xalT9cMapValAnyP(ann any) bool {
	if (ann == nil) {
		return true
	} else if alTruthy(xalT9cDynamicAnnP(ann)) {
		return true
	} else if (pairp(ann) &&
		alTruthy(xalProperListP(ann)) &&
		(xalProperListLen(ann) == 3) &&
		symbolp(alHead(ann)) &&
		alEqual(stringDowncase(alStr(alHead(ann))), "map")) {
		return xalT9cDynamicAnnP(nth(2, ann))
	} else {
		return nil
	}
}

// True when every non-`any`-compatible typed parameter in `ps` has a known inferred argument type in `atys`.
// local
func xalT9cPsigAllKnownP(ps []any, atys []any) bool {
	if ((!pairp(ps)) || (!pairp(atys))) {
		return true
	} else if ((!(alTail(alHead(ps)) == nil)) &&
		(!alTruthy(xalT9cDynamicAnnP(alTail(alHead(ps))))) &&
		(alHead(atys) == nil)) {
		return nil
	} else {
		return xalT9cPsigAllKnownP(alTail(ps), alTail(atys))
	}
}

// Inside a generic body, checks non-receiver parameters of a trait method call against caller type variables
// after substituting the solved receiver type `rsub`.
// local
func xalT9cCheckTraitNonrecv(tps any, atys []any, tvlow string, rsub map[string]any, ctx []any, hn string) struct{ Head bool; Tail any } {
	if ((!pairp(tps)) || (atys == nil)) {
		return struct{ Head bool; Tail any }{Head: true, Tail: true}
	} else {
		pty := nth(1, alHead(tps))
		if (symbolp(pty) && (!(pty == nil)) && alEqual(stringDowncase(alStr(pty)), tvlow)) {
			return xalT9cCheckTraitNonrecv(alTail(tps), alTail(atys), tvlow, rsub, ctx, hn)
		} else {
			spty := xalT9cSubst(pty, rsub)
			dty := xalT9cTyOf(spty, alAt(ctx, 5), alAt(ctx, 7))
			aty := alHead(atys)
			if ((!(pty == nil)) &&
				(!alTruthy(xalT9cAnyAnnP(pty))) &&
				alTruthy(xalT9cTyMentionsCallerTvP(aty, alAt(ctx, 5))) &&
				(!((!(dty == nil)) && alTruthy(xalT9cTyCompatP(dty, aty))))) {
				return struct{ Head bool; Tail any }{Head: nil, Tail: alCat("Trait error: an argument to trait method ", hn, " of a caller type variable does not have its declared type inside a constrained generic")}
			} else {
				return xalT9cCheckTraitNonrecv(alTail(tps), alTail(atys), tvlow, rsub, ctx, hn)
			}
		}
	}
}

// Inside a generic body, checks every concrete (non-type-variable) parameter of a constrained generic call so a
// caller type variable cannot be passed where the callee declares a concrete type like `i64`.
// local
func xalT9cCheckGenNonvar(ps any, atys []any, tvset map[string]any, ctx []any, hn string) struct{ Head bool; Tail any } {
	if ((!pairp(ps)) || (atys == nil)) {
		return struct{ Head bool; Tail any }{Head: true, Tail: true}
	} else {
		p := alHead(ps)
		pty := func() any {
			if (pairp(p) &&
				alTruthy(xalProperListP(p)) &&
				alTruthy(func() any {
					n := xalProperListLen(p)
					return ((n == 2) || (n == 3))
				}())) {
				return nth(1, p)
			} else {
				return nil
			}
		}()
		if ((pty == nil) ||
			alTruthy(xalT9cDynamicAnnP(xat9ExpandAnn(pty, alAt(ctx, 9), map[any]any{}))) ||
			alTruthy(xalT9cTyMentionsTvP(pty, tvset))) {
			return xalT9cCheckGenNonvar(alTail(ps), alTail(atys), tvset, ctx, hn)
		} else {
			dty := xalT9cTyOf(pty, map[any]any{}, alAt(ctx, 7))
			aty := alHead(atys)
			if (alTruthy(xalT9cTyMentionsCallerTvP(aty, alAt(ctx, 5))) &&
				(!((!(dty == nil)) && alTruthy(xalT9cTyCompatP(dty, aty))))) {
				return struct{ Head bool; Tail any }{Head: nil, Tail: alCat("Trait error: an argument to generic ", hn, " of a caller type variable does not have its declared type inside a constrained generic")}
			} else {
				return xalT9cCheckGenNonvar(alTail(ps), alTail(atys), tvset, ctx, hn)
			}
		}
	}
}

// Union of two caller-TV string lists without duplicates.
// local
func xalT9cTvsUnion(a []string, b []string) []string {
	if (a == nil) {
		return b
	} else if alTruthy(xalT9cStrMemP(alHead(a), b)) {
		return xalT9cTvsUnion(alTail(a), b)
	} else {
		return xalT9cTvsUnion(alTail(a), alCons(alHead(a), b))
	}
}

// True when every caller TV name in `xs` appears in `allowed`.
// local
func xalT9cStrSubsetP(xs []string, allowed []string) bool {
	if (xs == nil) {
		return true
	} else if (!(alTruthy(xalT9cStrMemP(alHead(xs), allowed)))) {
		return nil
	} else {
		return xalT9cStrSubsetP(alTail(xs), allowed)
	}
}

// Collects all caller type variable names from `tvmap` mentioned anywhere in type annotation `ann`.
// local
func xalT9cAnnTvs(ann any, tvmap map[string]any, acc []string) []string {
	if (symbolp(ann) && (!(ann == nil))) {
		low := stringDowncase(alStr(ann))
		if (alHas(tvmap, low) && (!(alTruthy(xalT9cStrMemP(low, acc))))) {
			return alCons(low, acc)
		} else {
			return acc
		}
	} else if pairp(ann) {
		return xalT9cAnnTvs(alTail(ann), tvmap, xalT9cAnnTvs(alHead(ann), tvmap, acc))
	} else {
		return acc
	}
}

// Extracts declared parameter annotation (or nil if untyped) from one parameter form.
// local
func xalT9cRawParamAnn(p any) any {
	if (pairp(p) &&
		alTruthy(xalProperListP(p)) &&
		alTruthy(func() any {
			n := xalProperListLen(p)
			return ((n == 2) || (n == 3))
		}()) &&
		symbolp(alHead(p)) &&
		(!(alHead(p) == nil))) {
		return nth(1, p)
	} else {
		return nil
	}
}

// Extracts the binder symbol from a plain or typed parameter/binding form, or nil.
// local
func xalT9cRawBinderSym(p any) any {
	if (pairp(p) && symbolp(alHead(p)) && (!(alHead(p) == nil))) {
		return alHead(p)
	} else if (symbolp(p) && (!(p == nil))) {
		return p
	} else {
		return nil
	}
}

// Seeds caller-TV environment from generic parameter list `ps`.
// local
func xalT9cRawParamTvenv(ps any, tvmap map[string]any, acc map[string]any) map[string]any {
	if (!pairp(ps)) {
		return acc
	} else {
		p := alHead(ps)
		ann := xalT9cRawParamAnn(p)
		tvs := func() any { if (ann == nil) { return nil }; return xalT9cAnnTvs(ann, tvmap, nil) }()
		return xalT9cRawParamTvenv(
			alTail(ps),
			tvmap,
			func() any { if ((!(tvs == nil)) && pairp(p) && symbolp(alHead(p))) { return alPut(acc, stringDowncase(alStr(alHead(p))), tvs) }; return acc }(),
		)
	}
}

// Seeds known-concrete (non-TV, non-`any`) parameter names from generic parameter list `ps`.
// local
func xalT9cRawParamCenv(ps any, tvmap map[string]any, acc map[string]bool) map[string]bool {
	if (!pairp(ps)) {
		return acc
	} else {
		p := alHead(ps)
		nm := xalT9cRawBinderSym(p)
		ann := xalT9cRawParamAnn(p)
		conc := ((!(nm == nil)) &&
			(!(ann == nil)) &&
			(!alTruthy(xalT9cDynamicAnnP(ann))) &&
			(xalT9cAnnTvs(ann, tvmap, nil) == nil))
		return xalT9cRawParamCenv(
			alTail(ps),
			tvmap,
			func() any { if alTruthy(conc) { return alPut(acc, stringDowncase(alStr(nm)), true) }; return acc }(),
		)
	}
}

// Seeds `any`-valued map parameter names from generic parameter list `ps`.
// local
func xalT9cRawParamAmaps(ps any, acc map[string]bool) map[string]bool {
	if (!pairp(ps)) {
		return acc
	} else {
		p := alHead(ps)
		nm := xalT9cRawBinderSym(p)
		ann := xalT9cRawParamAnn(p)
		return xalT9cRawParamAmaps(
			alTail(ps),
			func() any { if ((!(nm == nil)) && alTruthy(xalT9cMapValAnyP(ann))) { return alPut(acc, stringDowncase(alStr(nm)), true) }; return acc }(),
		)
	}
}

// Records lowercase local binder names from parameter list `ps` into `locs`.
// local
func xalT9cRawAddLocs(ps any, locs map[string]bool) map[string]bool {
	if (!pairp(ps)) {
		return locs
	} else {
		nm := xalT9cRawBinderSym(alHead(ps))
		return xalT9cRawAddLocs(
			alTail(ps),
			func() any { if (nm == nil) { return locs }; return alPut(locs, stringDowncase(alStr(nm)), true) }(),
		)
	}
}

// Removes parameter names in `ps` from environment map `env`.
// local
func xalT9cRawDropPs(ps any, env map[string]any) map[string]any {
	if (!pairp(ps)) {
		return env
	} else {
		nm := xalT9cRawBinderSym(alHead(ps))
		return xalT9cRawDropPs(
			alTail(ps),
			func() any { if (nm == nil) { return env }; return alDel(env, stringDowncase(alStr(nm))) }(),
		)
	}
}

// Removes parameter names in `ps` from bool map `env`.
// local
func xalT9cRawDropPsB(ps any, env map[string]bool) map[string]bool {
	if (!pairp(ps)) {
		return env
	} else {
		nm := xalT9cRawBinderSym(alHead(ps))
		return xalT9cRawDropPsB(
			alTail(ps),
			func() any { if (nm == nil) { return env }; return alDel(env, stringDowncase(alStr(nm))) }(),
		)
	}
}

// Tags pattern variables in `pat` with `stags` in `tvenv` (or removes them when `stags` is empty).
// local
func xalT9cRawTagPat(pat any, stags []string, tvenv map[string]any) map[string]any {
	if (symbolp(pat) && (!(pat == nil)) && (!(alEq(pat, true)))) {
		low := stringDowncase(alStr(pat))
		if (alEqual(low, "_") || alEqual(low, "nil")) {
			return tvenv
		} else if (stags == nil) {
			return alNarrow[map[string]any](alDel(tvenv, low))
		} else {
			return alNarrow[map[string]any](alPut(tvenv, low, stags))
		}
	} else if pairp(pat) {
		hd := alHead(pat)
		if (symbolp(hd) && (!(hd == nil)) && (alEq(hd, alSym("quote")) || alEq(hd, alSym("or")))) {
			if alEq(hd, alSym("or")) {
				return xalT9cRawTagPatList(alTail(pat), stags, tvenv)
			} else {
				return tvenv
			}
		} else {
			return xalT9cRawTagPatList(alTail(pat), stags, tvenv)
		}
	} else {
		return tvenv
	}
}

// Tags every sub-pattern in `ps` with `stags`.
// local
func xalT9cRawTagPatList(ps any, stags []string, tvenv map[string]any) map[string]any {
	if (!pairp(ps)) {
		return tvenv
	} else {
		return xalT9cRawTagPatList(alTail(ps), stags, xalT9cRawTagPat(alHead(ps), stags, tvenv))
	}
}

// Records lowercase symbol names from pattern tree `pat` into `locs`.
// local
func xalT9cRawPatLocs(pat any, locs map[string]bool) map[string]bool {
	if (symbolp(pat) && (!(pat == nil)) && (!(alEq(pat, true)))) {
		return alNarrow[map[string]bool](alPut(locs, stringDowncase(alStr(pat)), true))
	} else if pairp(pat) {
		return xalT9cRawPatLocs(alTail(pat), xalT9cRawPatLocs(alHead(pat), locs))
	} else {
		return locs
	}
}

// Clears pattern variable names in `pat` from bool map `env`.
// local
func xalT9cRawPatDropB(pat any, env map[string]bool) map[string]bool {
	if (symbolp(pat) && (!(pat == nil)) && (!(alEq(pat, true)))) {
		return alNarrow[map[string]bool](alDel(env, stringDowncase(alStr(pat))))
	} else if pairp(pat) {
		return xalT9cRawPatDropB(alTail(pat), xalT9cRawPatDropB(alHead(pat), env))
	} else {
		return env
	}
}

// Last element of proper non-empty list `xs`, or nil.
// local
func xalT9cRawLast(xs any) any {
	if (!pairp(xs)) {
		return nil
	} else if (alTail(xs) == nil) {
		return alHead(xs)
	} else {
		return xalT9cRawLast(alTail(xs))
	}
}

// Total polymorphic builtins returning a fixed scalar type independent of operand type variables.
// local
func xalT9cPolyScalarP(hn string) bool {
	return (alTruthy(xat9LengthP(hn)) || alTruthy(xat9PredicateP(hn)) || alEqual(hn, "str"))
}

// True when expression `e` evaluates to an `any`-valued map (`(map)`, `amaps` variable, or `put`/`del` over one).
// local
func xalT9cAnyMapP(e any, locs map[string]bool, amaps map[string]bool) bool {
	if (symbolp(e) && (!(e == nil))) {
		return alNarrow[bool](alMapGetOr(amaps, stringDowncase(alStr(e)), nil))
	} else if (!(pairp(e) && alTruthy(xalProperListP(e)) && symbolp(alHead(e)) && (!(alHead(e) == nil)))) {
		return nil
	} else {
		hn := stringDowncase(alStr(alHead(e)))
		if alHas(locs, hn) {
			return nil
		} else if (alEqual(hn, "map") || alEqual(hn, "make-map")) {
			return true
		} else if ((alEqual(hn, "put") || alEqual(hn, "map-put") || alEqual(hn, "del") || alEqual(hn, "map-del")) &&
			pairp(alTail(e))) {
			return xalT9cAnyMapP(alHead(alTail(e)), locs, amaps)
		} else {
			return nil
		}
	}
}

// True when `e` is a gradual map lookup (`get`/`map-get` on any map, or `get-or`/`map-get-or` on an `any`-valued map).
// local
func xalT9cAnyMapGetP(e any, locs map[string]bool, amaps map[string]bool) bool {
	if (!(pairp(e) &&
		alTruthy(xalProperListP(e)) &&
		symbolp(alHead(e)) &&
		(!(alHead(e) == nil)) &&
		pairp(alTail(e)))) {
		return nil
	} else {
		hn := stringDowncase(alStr(alHead(e)))
		return ((!(alHas(locs, hn))) &&
			(alEqual(hn, "get") ||
				alEqual(hn, "map-get") ||
				((alEqual(hn, "get-or") || alEqual(hn, "map-get-or")) &&
					alTruthy(xalT9cAnyMapP(alHead(alTail(e)), locs, amaps)))))
	}
}

// Union of caller TVs across all expressions in list `es`.
// local
func xalT9cTvsItems(es any, tvenv map[string]any, locs map[string]bool, amaps map[string]bool, ctx []any, acc []string) []string {
	if (!pairp(es)) {
		return acc
	} else {
		return xalT9cTvsItems(
			alTail(es),
			tvenv,
			locs,
			amaps,
			ctx,
			xalT9cTvsUnion(xalT9cTvsOf(alHead(es), tvenv, locs, amaps, ctx), acc),
		)
	}
}

// Union of caller TVs across every `cond` clause's result expression.
// local
func xalT9cTvsCond(cls any, tvenv map[string]any, locs map[string]bool, amaps map[string]bool, ctx []any, acc []string) []string {
	if (!pairp(cls)) {
		return acc
	} else {
		c := alHead(cls)
		r := func() any { if (pairp(c) && alTruthy(xalProperListP(c))) { return xalT9cRawLast(c) }; return nil }()
		return xalT9cTvsCond(
			alTail(cls),
			tvenv,
			locs,
			amaps,
			ctx,
			func() any { if (r == nil) { return acc }; return xalT9cTvsUnion(xalT9cTvsOf(r, tvenv, locs, amaps, ctx), acc) }(),
		)
	}
}

// Union of caller TVs across every `case` clause's body result.
// local
func xalT9cTvsCase(cls any, tvenv map[string]any, locs map[string]bool, amaps map[string]bool, ctx []any, acc []string) []string {
	if (!pairp(cls)) {
		return acc
	} else {
		c := alHead(cls)
		r := func() any { if (pairp(c) && alTruthy(xalProperListP(c)) && pairp(alTail(c))) { return xalT9cRawLast(alTail(c)) }; return nil }()
		return xalT9cTvsCase(
			alTail(cls),
			tvenv,
			locs,
			amaps,
			ctx,
			func() any { if (r == nil) { return acc }; return xalT9cTvsUnion(xalT9cTvsOf(r, tvenv, locs, amaps, ctx), acc) }(),
		)
	}
}

// Union of caller TVs across every `match` clause's body result under pattern-tagged binders.
// local
func xalT9cTvsMatch(cls any, stags []string, tvenv map[string]any, locs map[string]bool, amaps map[string]bool, ctx []any, acc []string) []string {
	if (!pairp(cls)) {
		return acc
	} else {
		sp := xalSplitMatchClause(alHead(cls))
		if (alAt(sp, 0) == nil) {
			return xalT9cTvsMatch(alTail(cls), stags, tvenv, locs, amaps, ctx, acc)
		} else {
			ntv := xalT9cRawTagPat(alAt(sp, 1), stags, tvenv)
			nloc := xalT9cRawPatLocs(alAt(sp, 1), locs)
			nam := xalT9cRawPatDropB(alAt(sp, 1), amaps)
			r := xalT9cRawLast(alAt(sp, 4))
			return xalT9cTvsMatch(
				alTail(cls),
				stags,
				tvenv,
				locs,
				amaps,
				ctx,
				func() any { if (r == nil) { return acc }; return xalT9cTvsUnion(xalT9cTvsOf(r, ntv, nloc, nam, ctx), acc) }(),
			)
		}
	}
}

// Threads caller-TV environment, locals, and `any`-maps through a `let`/`let*`/`par-let` binding list.
// local
func xalT9cTvsBinds(bs any, seq bool, itv map[string]any, ctv map[string]any, iloc map[string]bool, cloc map[string]bool, iam map[string]bool, cam map[string]bool, ctx []any) []any {
	if (!pairp(bs)) {
		return []any{ctv, cloc, cam}
	} else {
		b := alHead(bs)
		ut := func() any { if alTruthy(seq) { return ctv }; return itv }()
		ul := func() any { if alTruthy(seq) { return cloc }; return iloc }()
		ua := func() any { if alTruthy(seq) { return cam }; return iam }()
		if (!(pairp(b) && alTruthy(xalProperListP(b)) && (xalProperListLen(b) == 2))) {
			return xalT9cTvsBinds(alTail(bs), seq, itv, ctv, iloc, cloc, iam, cam, ctx)
		} else {
			bv := alHead(b)
			nm := xalT9cRawBinderSym(bv)
			ann := xalT9cRawParamAnn(bv)
			itvs := xalT9cTvsOf(nth(1, b), ut, ul, ua, ctx)
			isAm := alOr(
				alAnd((!(ann == nil)), func() any { return xalT9cMapValAnyP(ann) }),
				func() any {
					return alAnd((ann == nil), func() any { return xalT9cAnyMapP(nth(1, b), ul, ua) })
				},
			)
			ntv := func() any {
				if (nm == nil) {
					return ctv
				} else if (itvs == nil) {
					return alDel(ctv, stringDowncase(alStr(nm)))
				} else {
					return alPut(ctv, stringDowncase(alStr(nm)), itvs)
				}
			}()
			nloc := func() any { if (nm == nil) { return cloc }; return alPut(cloc, stringDowncase(alStr(nm)), true) }()
			nam := func() any {
				if (nm == nil) {
					return cam
				} else if alTruthy(isAm) {
					return alPut(cam, stringDowncase(alStr(nm)), true)
				} else {
					return alDel(cam, stringDowncase(alStr(nm)))
				}
			}()
			return xalT9cTvsBinds(alTail(bs), seq, itv, ntv, iloc, nloc, iam, nam, ctx)
		}
	}
}

// Binds every variable in `bind`/`mv-let` parameter list `ps` to `tvs` when producer is not a literal `(values ...)`.
// local
func xalT9cTvsBindAll(ps any, tvs []string, tvenv map[string]any) map[string]any {
	if (!pairp(ps)) {
		return tvenv
	} else {
		nm := xalT9cRawBinderSym(alHead(ps))
		return xalT9cTvsBindAll(
			alTail(ps),
			tvs,
			func() any {
				if (nm == nil) {
					return tvenv
				} else if (tvs == nil) {
					return alDel(tvenv, stringDowncase(alStr(nm)))
				} else {
					return alPut(tvenv, stringDowncase(alStr(nm)), tvs)
				}
			}(),
		)
	}
}

// Binds each variable in `bind`/`mv-let` parameter list `ps` to the caller TVs of its matching `(values ...)` element.
// local
func xalT9cTvsBindVals(ps any, vs any, itv map[string]any, ctv map[string]any, locs map[string]bool, amaps map[string]bool, ctx []any) map[string]any {
	if ((!pairp(ps)) || (!pairp(vs))) {
		return ctv
	} else {
		nm := xalT9cRawBinderSym(alHead(ps))
		tvs := xalT9cTvsOf(alHead(vs), itv, locs, amaps, ctx)
		return xalT9cTvsBindVals(
			alTail(ps),
			alTail(vs),
			itv,
			func() any {
				if (nm == nil) {
					return ctv
				} else if (tvs == nil) {
					return alDel(ctv, stringDowncase(alStr(nm)))
				} else {
					return alPut(ctv, stringDowncase(alStr(nm)), tvs)
				}
			}(),
			locs,
			amaps,
			ctx,
		)
	}
}

// Extracts caller TVs flowing into a constrained generic call's return type from matching arguments.
// local
func xalT9cTvsGenCall(g []any, args any, tvenv map[string]any, locs map[string]bool, amaps map[string]bool, ctx []any) []string {
	sig := alAt(g, 5)
	rawRt := func() any { if (pairp(sig) && alEq(alHead(sig), alSym("->")) && pairp(alTail(sig))) { return alHead(alTail(sig)) }; return nil }()
	tvset := xalT9cTvset(alAt(g, 2), map[any]any{})
	if (rawRt == nil) {
		return xalT9cTvsItems(args, tvenv, locs, amaps, ctx, nil)
	} else if (!(alTruthy(xalT9cTyMentionsTvP(rawRt, tvset)))) {
		return nil
	} else {
		return xalT9cTvsItems(args, tvenv, locs, amaps, ctx, nil)
	}
}

// Computes all caller type variables an expression can evaluate to inside a constrained generic body,
// unioning across `if`/`cond`/`case`/`match`/`and`/`or`/`when`/`let`/`bind` and binder flows.
// local
func xalT9cTvsOf(e any, tvenv map[string]any, locs map[string]bool, amaps map[string]bool, ctx []any) []string {
	if (alLen(tvenv) == 0) {
		return nil
	} else if (symbolp(e) && (!(e == nil))) {
		return alNarrow[[]string](alMapGetOr(tvenv, stringDowncase(alStr(e)), nil))
	} else if (!pairp(e)) {
		return nil
	} else if (!(alTruthy(xalProperListP(e)) && symbolp(alHead(e)))) {
		return xalT9cTvsItems(e, tvenv, locs, amaps, ctx, nil)
	} else if alTruthy(xalT9cAnyMapGetP(e, locs, amaps)) {
		return nil
	} else {
		hn := stringDowncase(alStr(alHead(e)))
		if (alEqual(hn, "quote") || alEqual(hn, "quasiquote") || alEqual(hn, "__xa_vec_lit")) {
			return nil
		} else if (alEqual(hn, "if") && (xalProperListLen(e) == 4)) {
			return xalT9cTvsUnion(
				xalT9cTvsOf(nth(2, e), tvenv, locs, amaps, ctx),
				xalT9cTvsOf(nth(3, e), tvenv, locs, amaps, ctx),
			)
		} else if (alEqual(hn, "if") && (xalProperListLen(e) == 3)) {
			return xalT9cTvsOf(nth(2, e), tvenv, locs, amaps, ctx)
		} else if alEqual(hn, "cond") {
			return xalT9cTvsCond(alTail(e), tvenv, locs, amaps, ctx, nil)
		} else if (alEqual(hn, "case") && (xalProperListLen(e) >= 2)) {
			return xalT9cTvsCase(alTail(alTail(e)), tvenv, locs, amaps, ctx, nil)
		} else if (alEqual(hn, "match") && (xalProperListLen(e) >= 2)) {
			return xalT9cTvsMatch(
				alTail(alTail(e)),
				xalT9cTvsOf(alHead(alTail(e)), tvenv, locs, amaps, ctx),
				tvenv,
				locs,
				amaps,
				ctx,
				nil,
			)
		} else if ((alEqual(hn, "progn") ||
				alEqual(hn, "with-arena") ||
				alEqual(hn, "when") ||
				alEqual(hn, "unless") ||
				alEqual(hn, "and")) &&
			pairp(alTail(e))) {
			return xalT9cTvsOf(xalT9cRawLast(alTail(e)), tvenv, locs, amaps, ctx)
		} else if (alEqual(hn, "or") || alEqual(hn, "values")) {
			return xalT9cTvsItems(alTail(e), tvenv, locs, amaps, ctx, nil)
		} else if ((alEqual(hn, "let") || alEqual(hn, "let*") || alEqual(hn, "par-let")) &&
			(xalProperListLen(e) >= 3) &&
			alTruthy(xalProperListP(alHead(alTail(e))))) {
			br := xalT9cTvsBinds(
				alHead(alTail(e)),
				alEqual(hn, "let*"),
				tvenv,
				tvenv,
				locs,
				locs,
				amaps,
				amaps,
				ctx,
			)
			return xalT9cTvsOf(xalT9cRawLast(alTail(alTail(e))), alAt(br, 0), alAt(br, 1), alAt(br, 2), ctx)
		} else if ((alEqual(hn, "bind") || alEqual(hn, "mv-let")) &&
			(xalProperListLen(e) >= 4) &&
			alTruthy(xalProperListP(alHead(alTail(e))))) {
			ps := alHead(alTail(e))
			prod := nth(2, e)
			vs := func() any { if (pairp(prod) && alTruthy(xalProperListP(prod)) && alEq(alHead(prod), alSym("values"))) { return alTail(prod) }; return nil }()
			base := xalT9cRawDropPs(ps, tvenv)
			ntv := func() any { if (vs == nil) { return xalT9cTvsBindAll(ps, xalT9cTvsOf(prod, tvenv, locs, amaps, ctx), base) }; return xalT9cTvsBindVals(ps, vs, tvenv, base, locs, amaps, ctx) }()
			return xalT9cTvsOf(
				xalT9cRawLast(alTail(alTail(alTail(e)))),
				ntv,
				xalT9cRawAddLocs(ps, locs),
				xalT9cRawDropPsB(ps, amaps),
				ctx,
			)
		} else if (alEqual(hn, "lambda") &&
			(xalProperListLen(e) >= 3) &&
			alTruthy(xalProperListP(alHead(alTail(e))))) {
			rest := alTail(alTail(e))
			hasRt := (pairp(rest) && alEq(alHead(rest), alSym("->")) && pairp(alTail(rest)))
			ert := func() any {
				if alTruthy(hasRt) {
					return xat9ExpandAnn(
						alHead(alTail(rest)),
						alAt(ctx, 9),
						xat9Vars(mapKeys(alAt(ctx, 5)), map[any]any{}),
					)
				} else {
					return nil
				}
			}()
			b := func() any { if alTruthy(hasRt) { return alTail(alTail(rest)) }; return rest }()
			if (alTruthy(ert) && alTruthy(xalT9cDynamicAnnP(ert))) {
				return nil
			} else {
				return xalT9cTvsOf(
					xalT9cRawLast(b),
					xalT9cRawDropPs(alHead(alTail(e)), tvenv),
					xalT9cRawAddLocs(alHead(alTail(e)), locs),
					xalT9cRawDropPsB(alHead(alTail(e)), amaps),
					ctx,
				)
			}
		} else if (alHas(alAt(ctx, 0), hn) && (!(alHas(locs, hn)))) {
			trec := alGet(alAt(ctx, 1), alGet(alAt(ctx, 0), hn))
			tm := xalT9cFindMethod(alAt(trec, 2), hn)
			tvs := alPut(map[any]any{}, stringDowncase(alStr(alAt(trec, 1))), true)
			if ((!(tm == nil)) && (!(alTruthy(xalT9cTyMentionsTvP(alAt(tm, 2), tvs))))) {
				return nil
			} else {
				return xalT9cTvsItems(alTail(e), tvenv, locs, amaps, ctx, nil)
			}
		} else if (alHas(alAt(ctx, 3), hn) && (!(alHas(locs, hn)))) {
			return xalT9cTvsGenCall(alGet(alAt(ctx, 3), hn), alTail(e), tvenv, locs, amaps, ctx)
		} else if ((!(alHas(locs, hn))) && alTruthy(xat9FixedRetP(alMapGetOr(alAt(ctx, 9), alHead(e), nil)))) {
			return nil
		} else if (alHas(alAt(ctx, 8), hn) && (!(alHas(locs, hn)))) {
			return nil
		} else if (alTruthy(xalT9cPolyScalarP(hn)) && (!(alHas(locs, hn)))) {
			return nil
		} else {
			return xalT9cTvsItems(alTail(e), tvenv, locs, amaps, ctx, nil)
		}
	}
}

// Checks a list of join-branch expressions `es`, returning `t` if they mix a caller-TV branch with a non-nil concrete branch.
// local
func xalT9cMixedArmsP(es any, tvenv map[string]any, locs map[string]bool, amaps map[string]bool, ctx []any, hasTv bool, hasConc bool) bool {
	if (alTruthy(hasTv) && alTruthy(hasConc)) {
		return true
	} else if (!pairp(es)) {
		return nil
	} else {
		arm := alHead(es)
		mx := xalT9cMixedJoinP(arm, tvenv, locs, amaps, ctx)
		if alTruthy(mx) {
			return true
		} else {
			tvs := xalT9cTvsOf(arm, tvenv, locs, amaps, ctx)
			nt := alOr(hasTv, func() any { return (!(tvs == nil)) })
			nc := alOr(hasConc, func() any { return ((tvs == nil) && (!(arm == nil))) })
			return xalT9cMixedArmsP(alTail(es), tvenv, locs, amaps, ctx, nt, nc)
		}
	}
}

// Extracts result expressions from `cond` clauses for gradual-join detection.
// local
func xalT9cCondResults(cls any, acc []any) []any {
	if (!pairp(cls)) {
		return reverse(acc)
	} else {
		c := alHead(cls)
		r := func() any { if (pairp(c) && alTruthy(xalProperListP(c))) { return xalT9cRawLast(c) }; return nil }()
		return xalT9cCondResults(
			alTail(cls),
			func() any { if pairp(c) { return alCons(r, acc) }; return acc }(),
		)
	}
}

// Extracts body result expressions from `case` clauses for gradual-join detection.
// local
func xalT9cCaseResults(cls any, acc []any) []any {
	if (!pairp(cls)) {
		return reverse(acc)
	} else {
		c := alHead(cls)
		r := func() any { if (pairp(c) && alTruthy(xalProperListP(c)) && pairp(alTail(c))) { return xalT9cRawLast(alTail(c)) }; return nil }()
		return xalT9cCaseResults(
			alTail(cls),
			func() any { if (pairp(c) && pairp(alTail(c))) { return alCons(r, acc) }; return acc }(),
		)
	}
}

// Detects a gradual match join using each arm's own lexical scope.
// local
func xalT9cMixedMatchP(cls any, stags []string, tvenv map[string]any, locs map[string]bool, amaps map[string]bool, ctx []any, hasTv bool, hasConc bool) bool {
	if (alTruthy(hasTv) && alTruthy(hasConc)) {
		return true
	} else if (!pairp(cls)) {
		return nil
	} else {
		sp := xalSplitMatchClause(alHead(cls))
		if (alAt(sp, 0) == nil) {
			return xalT9cMixedMatchP(alTail(cls), stags, tvenv, locs, amaps, ctx, hasTv, hasConc)
		} else {
			ntv := xalT9cRawTagPat(alAt(sp, 1), stags, tvenv)
			nloc := xalT9cRawPatLocs(alAt(sp, 1), locs)
			nam := xalT9cRawPatDropB(alAt(sp, 1), amaps)
			r := xalT9cRawLast(alAt(sp, 4))
			tagged := (!(xalT9cTvsOf(r, ntv, nloc, nam, ctx) == nil))
			return (alTruthy(xalT9cMixedJoinP(r, ntv, nloc, nam, ctx)) ||
				alTruthy(xalT9cMixedMatchP(
					alTail(cls),
					stags,
					tvenv,
					locs,
					amaps,
					ctx,
					alOr(hasTv, func() any { return tagged }),
					alOr(hasConc, func() any { return (!alTruthy(tagged)) }),
				)))
		}
	}
}

// True when a `cond` clause list includes a `t`, `else`, or `otherwise` catch-all arm.
// local
func xalT9cCondHasDefP(cls any) bool {
	if (!pairp(cls)) {
		return nil
	} else {
		c := alHead(cls)
		if (pairp(c) &&
			symbolp(alHead(c)) &&
			(alEq(alHead(c), true) || alEq(alHead(c), alSym("else")) || alEq(alHead(c), alSym("otherwise")))) {
			return true
		} else {
			return xalT9cCondHasDefP(alTail(cls))
		}
	}
}

// True when a `case` clause list includes an `else` or `t` default arm with a body.
// local
func xalT9cCaseHasDefP(cls any) bool {
	if (!pairp(cls)) {
		return nil
	} else {
		c := alHead(cls)
		if (pairp(c) &&
			pairp(alTail(c)) &&
			symbolp(alHead(c)) &&
			(alEq(alHead(c), alSym("else")) || alEq(alHead(c), true))) {
			return true
		} else {
			return xalT9cCaseHasDefP(alTail(cls))
		}
	}
}

// True when expanded parameter annotation `epty` is a function type or nullable function type.
// local
func xalT9cFnSlotP(epty any) bool {
	return (alTruthy(xat9FnTypeP(epty)) ||
		(pairp(epty) &&
			alEq(alHead(epty), alSym("?")) &&
			pairp(alTail(epty)) &&
			alTruthy(xat9FnTypeP(alHead(alTail(epty))))))
}

// True when `arg` is a gradual join that the compiler accepts at `epty` (never a tail-lambda join at a fn slot).
// local
func xalT9cArgMixedOkP(epty any, arg any, tvenv map[string]any, locs map[string]bool, amaps map[string]bool, ctx []any) bool {
	return (alTruthy(xalT9cMixedJoinP(arg, tvenv, locs, amaps, ctx)) &&
		(!(alTruthy(xalT9cFnSlotP(epty)) && alTruthy(xat9TailLambdaP(arg)))))
}

// True when `xat9-type` infers a definite, caller-TV-free type for `e` under `xenv`.
// local
func xalT9cGradualP(e any, xenv map[AlSym]any, xctx []any) bool {
	return xat9GradualFreeP(e, xenv, alAt(xctx, 1), alAt(xctx, 0))
}

// True when `arg` is a gradual-join form (`if`, `cond`, `case`, `or`, nested `if`, or wrapper) mixing a caller-TV
// branch with a non-nil concrete branch, so the compiler infers `any` at a plain callee parameter.
// local
func xalT9cMixedJoinP(arg any, tvenv map[string]any, locs map[string]bool, amaps map[string]bool, ctx []any) bool {
	if (!(pairp(arg) && alTruthy(xalProperListP(arg)) && symbolp(alHead(arg)) && (!(alHead(arg) == nil)))) {
		return nil
	} else {
		hn := stringDowncase(alStr(alHead(arg)))
		n := xalProperListLen(arg)
		if (alEqual(hn, "if") && (n == 4)) {
			a := nth(2, arg)
			b := nth(3, arg)
			if ((a == nil) || (b == nil)) {
				return (!(xalT9cTvsOf(alOr(a, func() any { return b }), tvenv, locs, amaps, ctx) == nil))
			} else {
				return xalT9cMixedArmsP([]any{a, b}, tvenv, locs, amaps, ctx, nil, nil)
			}
		} else if alEqual(hn, "cond") {
			return ((!alTruthy(xalT9cCondHasDefP(alTail(arg)))) ||
				alTruthy(xalT9cMixedArmsP(xalT9cCondResults(alTail(arg), nil), tvenv, locs, amaps, ctx, nil, nil)))
		} else if (alEqual(hn, "case") && (n >= 2)) {
			return ((!alTruthy(xalT9cCaseHasDefP(alTail(alTail(arg))))) ||
				alTruthy(xalT9cMixedArmsP(xalT9cCaseResults(alTail(alTail(arg)), nil), tvenv, locs, amaps, ctx, nil, nil)))
		} else if (alEqual(hn, "match") && (n >= 2)) {
			return xalT9cMixedMatchP(
				alTail(alTail(arg)),
				xalT9cTvsOf(alHead(alTail(arg)), tvenv, locs, amaps, ctx),
				tvenv,
				locs,
				amaps,
				ctx,
				nil,
				nil,
			)
		} else if alEqual(hn, "or") {
			return xalT9cMixedArmsP(alTail(arg), tvenv, locs, amaps, ctx, nil, nil)
		} else if ((alEqual(hn, "progn") || alEqual(hn, "with-arena")) && pairp(alTail(arg))) {
			return xalT9cMixedJoinP(xalT9cRawLast(alTail(arg)), tvenv, locs, amaps, ctx)
		} else if ((alEqual(hn, "let") || alEqual(hn, "let*") || alEqual(hn, "par-let")) &&
			(n >= 3) &&
			alTruthy(xalProperListP(alHead(alTail(arg))))) {
			br := xalT9cTvsBinds(
				alHead(alTail(arg)),
				alEqual(hn, "let*"),
				tvenv,
				tvenv,
				locs,
				locs,
				amaps,
				amaps,
				ctx,
			)
			return xalT9cMixedJoinP(xalT9cRawLast(alTail(alTail(arg))), alAt(br, 0), alAt(br, 1), alAt(br, 2), ctx)
		} else {
			return nil
		}
	}
}

// Checks arguments of a plain def / struct / data / direct lambda call against concrete parameter annotations.
// local
func xalT9cRawCheckPargs(hn string, ps []any, args any, tvenv map[string]any, locs map[string]bool, amaps map[string]bool, xenv map[AlSym]any, xctx []any, ctx []any) struct{ Head bool; Tail any } {
	if ((!pairp(ps)) || (!pairp(args))) {
		return struct{ Head bool; Tail any }{Head: true, Tail: true}
	} else {
		ann := xat9ExpandAnn(alTail(alHead(ps)), alAt(ctx, 9), map[any]any{})
		if alEq(ann, alSym("__xat9_budget_err")) {
			return struct{ Head bool; Tail any }{Head: nil, Tail: "Type alias expansion size limit exceeded"}
		} else if ((!(ann == nil)) &&
			(!alTruthy(xalT9cDynamicAnnP(ann))) &&
			(!(xalT9cTvsOf(alHead(args), tvenv, locs, amaps, ctx) == nil)) &&
			(!(alTruthy(xat9SlotOkP(ann, alHead(args), xenv, alAt(xctx, 0))) &&
				(!(alTruthy(xalT9cFnSlotP(ann)) && alTruthy(xat9TailLambdaP(alHead(args))))))) &&
			(!(alTruthy(xalT9cArgMixedOkP(ann, alHead(args), tvenv, locs, amaps, ctx))))) {
			return struct{ Head bool; Tail any }{Head: nil, Tail: alCat("Trait error: an argument to ", hn, " of a caller type variable does not have its declared type inside a constrained generic")}
		} else {
			return xalT9cRawCheckPargs(hn, alTail(ps), alTail(args), tvenv, locs, amaps, xenv, xctx, ctx)
		}
	}
}

// Checks typed binders of `bind` / `mv-let` against their producer components, refusing concrete relabeling.
// local
func xalT9cRawCheckBindPs(ps any, vs any, prod any, ptvs []string, tvmap map[string]any, tvenv map[string]any, locs map[string]bool, amaps map[string]bool, xenv map[AlSym]any, xctx []any, ctx []any) struct{ Head bool; Tail any } {
	if (!pairp(ps)) {
		return struct{ Head bool; Tail any }{Head: true, Tail: true}
	} else {
		p := alHead(ps)
		ann := xat9ExpandAnn(xalT9cRawParamAnn(p), alAt(ctx, 9), alAt(xctx, 1))
		vexpr := func() any { if pairp(vs) { return alHead(vs) }; return prod }()
		itvs := func() any {
			if (vs == nil) {
				return ptvs
			} else if pairp(vs) {
				return xalT9cTvsOf(alHead(vs), tvenv, locs, amaps, ctx)
			} else {
				return nil
			}
		}()
		if alEq(ann, alSym("__xat9_budget_err")) {
			return struct{ Head bool; Tail any }{Head: nil, Tail: "Type alias expansion size limit exceeded"}
		} else if ((!(ann == nil)) &&
			(!alTruthy(xalT9cDynamicAnnP(ann))) &&
			(!(alTruthy(xalT9cStrSubsetP(itvs, xalT9cAnnTvs(ann, tvmap, nil))))) &&
			(!(alTruthy(xat9SlotOkP(ann, vexpr, xenv, alAt(xctx, 0))) &&
				(!(alTruthy(xalT9cFnSlotP(ann)) && alTruthy(xat9TailLambdaP(vexpr))))))) {
			return struct{ Head bool; Tail any }{Head: nil, Tail: "Trait error: typed bind declares another type than its value of a caller type variable inside a constrained generic"}
		} else {
			return xalT9cRawCheckBindPs(
				alTail(ps),
				func() any { if pairp(vs) { return alTail(vs) }; return nil }(),
				prod,
				ptvs,
				tvmap,
				tvenv,
				locs,
				amaps,
				xenv,
				xctx,
				ctx,
			)
		}
	}
}

// Builds `(nil . ann)` parameter list from a lambda's parameter list for direct-call argument checking.
// local
func xalT9cLamPsig(ps any, acc []any) []any {
	if (!pairp(ps)) {
		return reverse(acc)
	} else {
		return xalT9cLamPsig(alTail(ps), alCons(alCons(nil, xalT9cRawParamAnn(alHead(ps))), acc))
	}
}

// Walks raw `let`/`let*`/`par-let` bindings checking initializers and typed relabeling against caller TVs.
// local
func xalT9cRawCheckBinds(bs any, seq bool, itv map[string]any, ctv map[string]any, iloc map[string]bool, cloc map[string]bool, iam map[string]bool, cam map[string]bool, ix map[AlSym]any, cx map[AlSym]any, xctx []any, tvmap map[string]any, ctx []any) struct{ Head bool; Tail any } {
	if (!pairp(bs)) {
		return struct{ Head bool; Tail any }{Head: true, Tail: []any{ctv, cloc, cam, cx}}
	} else {
		b := alHead(bs)
		ut := func() any { if alTruthy(seq) { return ctv }; return itv }()
		ul := func() any { if alTruthy(seq) { return cloc }; return iloc }()
		ua := func() any { if alTruthy(seq) { return cam }; return iam }()
		ux := func() any { if alTruthy(seq) { return cx }; return ix }()
		if (!(pairp(b) && alTruthy(xalProperListP(b)) && (xalProperListLen(b) == 2))) {
			return xalT9cRawCheckBinds(alTail(bs), seq, itv, ctv, iloc, cloc, iam, cam, ix, cx, xctx, tvmap, ctx)
		} else {
			ir := xalT9cRawCheckExpr(nth(1, b), ut, ul, ua, ux, xctx, tvmap, ctx)
			if (alHead(ir) == nil) {
				return ir
			} else {
				bv := alHead(b)
				ann := xat9ExpandAnn(xalT9cRawParamAnn(bv), alAt(ctx, 9), alAt(xctx, 1))
				nm := xalT9cRawBinderSym(bv)
				itvs := xalT9cTvsOf(nth(1, b), ut, ul, ua, ctx)
				isAm := alOr(
					alAnd((!(ann == nil)), func() any { return xalT9cMapValAnyP(ann) }),
					func() any {
						return alAnd((ann == nil), func() any { return xalT9cAnyMapP(nth(1, b), ul, ua) })
					},
				)
				if alEq(ann, alSym("__xat9_budget_err")) {
					return struct{ Head bool; Tail any }{Head: nil, Tail: "Type alias expansion size limit exceeded"}
				} else if ((!(ann == nil)) &&
					(!alTruthy(xalT9cDynamicAnnP(ann))) &&
					(!(alTruthy(xalT9cStrSubsetP(itvs, xalT9cAnnTvs(ann, tvmap, nil))))) &&
					(!(alTruthy(xat9SlotOkP(ann, nth(1, b), ux, alAt(xctx, 0))) &&
						(!(alTruthy(xalT9cFnSlotP(ann)) && alTruthy(xat9TailLambdaP(nth(1, b)))))))) {
					return struct{ Head bool; Tail any }{Head: nil, Tail: "Trait error: typed binding declares another type than its value of a caller type variable inside a constrained generic"}
				} else {
					rty := xat9Type(nth(1, b), ux, alAt(xctx, 0))
					if alTruthy(xat9BudgetErrMsg(rty)) {
						return struct{ Head bool; Tail any }{Head: nil, Tail: xat9BudgetErrMsg(rty)}
					} else {
						ntv := func() any {
							if (nm == nil) {
								return ctv
							} else if (itvs == nil) {
								return alDel(ctv, stringDowncase(alStr(nm)))
							} else {
								return alPut(ctv, stringDowncase(alStr(nm)), itvs)
							}
						}()
						nloc := func() any { if (nm == nil) { return cloc }; return alPut(cloc, stringDowncase(alStr(nm)), true) }()
						nam := func() any {
							if (nm == nil) {
								return cam
							} else if alTruthy(isAm) {
								return alPut(cam, stringDowncase(alStr(nm)), true)
							} else {
								return alDel(cam, stringDowncase(alStr(nm)))
							}
						}()
						nx := xat9LetBindOne(bv, rty, cx, alAt(xctx, 0), alAt(xctx, 1))
						return xalT9cRawCheckBinds(alTail(bs), seq, itv, ntv, iloc, nloc, iam, nam, ix, nx, xctx, tvmap, ctx)
					}
				}
			}
		}
	}
}

// Walks a list of raw expressions inside a constrained generic body.
// local
func xalT9cRawCheckItems(es any, tvenv map[string]any, locs map[string]bool, amaps map[string]bool, xenv map[AlSym]any, xctx []any, tvmap map[string]any, ctx []any) struct{ Head bool; Tail any } {
	if (!pairp(es)) {
		return struct{ Head bool; Tail any }{Head: true, Tail: true}
	} else {
		r := xalT9cRawCheckExpr(alHead(es), tvenv, locs, amaps, xenv, xctx, tvmap, ctx)
		if (alHead(r) == nil) {
			return r
		} else {
			return xalT9cRawCheckItems(alTail(es), tvenv, locs, amaps, xenv, xctx, tvmap, ctx)
		}
	}
}

// Rejects any operand carrying a caller type variable at an operand-typed builtin unless gradual.
// local
func xalT9cRawCheckOpArgs(hn string, args any, tvenv map[string]any, locs map[string]bool, amaps map[string]bool, xenv map[AlSym]any, xctx []any, ctx []any) struct{ Head bool; Tail any } {
	if (!pairp(args)) {
		return struct{ Head bool; Tail any }{Head: true, Tail: true}
	} else if ((!(xalT9cTvsOf(alHead(args), tvenv, locs, amaps, ctx) == nil)) &&
		(!(alTruthy(xalT9cGradualP(alHead(args), xenv, xctx))))) {
		return struct{ Head bool; Tail any }{Head: nil, Tail: alCat("Trait error: ", hn, " takes a value of a caller type variable inside a constrained generic")}
	} else {
		return xalT9cRawCheckOpArgs(hn, alTail(args), tvenv, locs, amaps, xenv, xctx, ctx)
	}
}

// Walks raw `match` clauses tagging pattern variables with scrutinee caller TVs.
// local
func xalT9cRawCheckMatch(cls any, stags []string, sty any, tvenv map[string]any, locs map[string]bool, amaps map[string]bool, xenv map[AlSym]any, xctx []any, tvmap map[string]any, ctx []any) struct{ Head bool; Tail any } {
	if (!pairp(cls)) {
		return struct{ Head bool; Tail any }{Head: true, Tail: true}
	} else {
		sp := xalSplitMatchClause(alHead(cls))
		if (alAt(sp, 0) == nil) {
			return xalT9cRawCheckMatch(alTail(cls), stags, sty, tvenv, locs, amaps, xenv, xctx, tvmap, ctx)
		} else {
			ntv := xalT9cRawTagPat(alAt(sp, 1), stags, tvenv)
			nloc := xalT9cRawPatLocs(alAt(sp, 1), locs)
			nam := xalT9cRawPatDropB(alAt(sp, 1), amaps)
			nx := xat9PatternTypes(alAt(sp, 1), sty, xenv, alAt(xctx, 0))
			gr := func() any { if alTruthy(alAt(sp, 2)) { return xalT9cRawCheckExpr(alAt(sp, 3), ntv, nloc, nam, nx, xctx, tvmap, ctx) }; return alCons(true, true) }()
			if (alHead(gr) == nil) {
				return gr
			} else {
				br := xalT9cRawCheckItems(alAt(sp, 4), ntv, nloc, nam, nx, xctx, tvmap, ctx)
				if (alHead(br) == nil) {
					return br
				} else {
					return xalT9cRawCheckMatch(alTail(cls), stags, sty, tvenv, locs, amaps, xenv, xctx, tvmap, ctx)
				}
			}
		}
	}
}

// Walks raw `case` clauses skipping datum key lists.
// local
func xalT9cRawCheckCase(cls any, tvenv map[string]any, locs map[string]bool, amaps map[string]bool, xenv map[AlSym]any, xctx []any, tvmap map[string]any, ctx []any) struct{ Head bool; Tail any } {
	if (!pairp(cls)) {
		return struct{ Head bool; Tail any }{Head: true, Tail: true}
	} else {
		c := alHead(cls)
		if (!(pairp(c) && alTruthy(xalProperListP(c)) && pairp(alTail(c)))) {
			return xalT9cRawCheckCase(alTail(cls), tvenv, locs, amaps, xenv, xctx, tvmap, ctx)
		} else {
			r := xalT9cRawCheckItems(alTail(c), tvenv, locs, amaps, xenv, xctx, tvmap, ctx)
			if (alHead(r) == nil) {
				return r
			} else {
				return xalT9cRawCheckCase(alTail(cls), tvenv, locs, amaps, xenv, xctx, tvmap, ctx)
			}
		}
	}
}

// Walks raw `cond` clauses checking all test and body forms while threading flow narrowing into `xenv`.
// local
func xalT9cRawCheckCond(cls any, tvenv map[string]any, locs map[string]bool, amaps map[string]bool, xenv map[AlSym]any, xctx []any, tvmap map[string]any, ctx []any) struct{ Head bool; Tail any } {
	if (!pairp(cls)) {
		return struct{ Head bool; Tail any }{Head: true, Tail: true}
	} else {
		c := alHead(cls)
		if (!(pairp(c) && alTruthy(xalProperListP(c)))) {
			return xalT9cRawCheckCond(alTail(cls), tvenv, locs, amaps, xenv, xctx, tvmap, ctx)
		} else {
			tr := xalT9cRawCheckExpr(alHead(c), tvenv, locs, amaps, xenv, xctx, tvmap, ctx)
			if (alHead(tr) == nil) {
				return tr
			} else {
				br := xalT9cRawCheckItems(
					alTail(c),
					tvenv,
					locs,
					amaps,
					xat9Narrow(alHead(c), true, xenv, alAt(xctx, 0)),
					xctx,
					tvmap,
					ctx,
				)
				if (alHead(br) == nil) {
					return br
				} else {
					return xalT9cRawCheckCond(
						alTail(cls),
						tvenv,
						locs,
						amaps,
						xat9Narrow(alHead(c), nil, xenv, alAt(xctx, 0)),
						xctx,
						tvmap,
						ctx,
					)
				}
			}
		}
	}
}

// Builds `(nil . ann)` parameter list for a constrained generic, keeping only concrete (non-callee-TV) annotations.
// local
func xalT9cGenConcPsig(ps any, tvset map[string]any, acc []any) []any {
	if (!pairp(ps)) {
		return reverse(acc)
	} else {
		ann := xalT9cRawParamAnn(alHead(ps))
		keep := func() any { if ((!(ann == nil)) && (!(alTruthy(xalT9cTyMentionsTvP(ann, tvset))))) { return ann }; return nil }()
		return xalT9cGenConcPsig(alTail(ps), tvset, alCons(alCons(nil, keep), acc))
	}
}

// Checks a non-symbol-headed call, validating direct `((lambda ps ...) args...)` parameter types.
// local
func xalT9cRawCheckNonSym(e any, tvenv map[string]any, locs map[string]bool, amaps map[string]bool, xenv map[AlSym]any, xctx []any, tvmap map[string]any, ctx []any) struct{ Head bool; Tail any } {
	hd := alHead(e)
	isLam := alAnd(
		pairp(hd),
		func() any {
			return alAnd(
				xalProperListP(hd),
				func() any {
					return alAnd(
						(xalProperListLen(hd) >= 3),
						func() any {
							return alAnd(
								alEq(alHead(hd), alSym("lambda")),
								func() any {
									return xalProperListP(alHead(alTail(hd)))
								},
							)
						},
					)
				},
			)
		},
	)
	lr := func() any {
		if alTruthy(isLam) {
			return xalT9cRawCheckPargs(
				"lambda",
				xalT9cLamPsig(alHead(alTail(hd)), nil),
				alTail(e),
				tvenv,
				locs,
				amaps,
				xenv,
				xctx,
				ctx,
			)
		} else {
			return alCons(true, true)
		}
	}()
	if (alHead(lr) == nil) {
		return lr
	} else {
		return xalT9cRawCheckItems(e, tvenv, locs, amaps, xenv, xctx, tvmap, ctx)
	}
}

// Pre-substitution caller-TV flow check over one raw expression inside a constrained generic body.
// local
func xalT9cRawCheckExpr(e any, tvenv map[string]any, locs map[string]bool, amaps map[string]bool, xenv map[AlSym]any, xctx []any, tvmap map[string]any, ctx []any) struct{ Head bool; Tail any } {
	if (!pairp(e)) {
		return struct{ Head bool; Tail any }{Head: true, Tail: true}
	} else if (!alTruthy(xalProperListP(e))) {
		return struct{ Head bool; Tail any }{Head: true, Tail: true}
	} else if (!symbolp(alHead(e))) {
		return xalT9cRawCheckNonSym(e, tvenv, locs, amaps, xenv, xctx, tvmap, ctx)
	} else {
		hn := stringDowncase(alStr(alHead(e)))
		if (alEqual(hn, "quote") || alEqual(hn, "quasiquote") || alEqual(hn, "__xa_vec_lit")) {
			return struct{ Head bool; Tail any }{Head: true, Tail: true}
		} else if (alEqual(hn, "if") && (xalProperListLen(e) >= 3)) {
			cr := xalT9cRawCheckExpr(alHead(alTail(e)), tvenv, locs, amaps, xenv, xctx, tvmap, ctx)
			if (alHead(cr) == nil) {
				return cr
			} else {
				tr := xalT9cRawCheckExpr(
					nth(2, e),
					tvenv,
					locs,
					amaps,
					xat9Narrow(alHead(alTail(e)), true, xenv, alAt(xctx, 0)),
					xctx,
					tvmap,
					ctx,
				)
				if ((alHead(tr) == nil) || (xalProperListLen(e) < 4)) {
					return tr
				} else {
					return xalT9cRawCheckExpr(
						nth(3, e),
						tvenv,
						locs,
						amaps,
						xat9Narrow(alHead(alTail(e)), nil, xenv, alAt(xctx, 0)),
						xctx,
						tvmap,
						ctx,
					)
				}
			}
		} else if ((alEqual(hn, "when") || alEqual(hn, "unless")) && (xalProperListLen(e) >= 2)) {
			cr := xalT9cRawCheckExpr(alHead(alTail(e)), tvenv, locs, amaps, xenv, xctx, tvmap, ctx)
			if (alHead(cr) == nil) {
				return cr
			} else {
				return xalT9cRawCheckItems(
					alTail(alTail(e)),
					tvenv,
					locs,
					amaps,
					xat9Narrow(alHead(alTail(e)), alEqual(hn, "when"), xenv, alAt(xctx, 0)),
					xctx,
					tvmap,
					ctx,
				)
			}
		} else if ((alEqual(hn, "let") || alEqual(hn, "let*") || alEqual(hn, "par-let")) &&
			(xalProperListLen(e) >= 3) &&
			alTruthy(xalProperListP(alHead(alTail(e))))) {
			br := xalT9cRawCheckBinds(
				alHead(alTail(e)),
				alEqual(hn, "let*"),
				tvenv,
				tvenv,
				locs,
				locs,
				amaps,
				amaps,
				xenv,
				xenv,
				xctx,
				tvmap,
				ctx,
			)
			if (alHead(br) == nil) {
				return br
			} else {
				return xalT9cRawCheckItems(
					alTail(alTail(e)),
					alAt(alTail(br), 0),
					alAt(alTail(br), 1),
					alAt(alTail(br), 2),
					alAt(alTail(br), 3),
					xctx,
					tvmap,
					ctx,
				)
			}
		} else if ((alEqual(hn, "bind") || alEqual(hn, "mv-let")) &&
			(xalProperListLen(e) >= 4) &&
			alTruthy(xalProperListP(alHead(alTail(e))))) {
			ps := alHead(alTail(e))
			prod := nth(2, e)
			vs := func() any { if (pairp(prod) && alTruthy(xalProperListP(prod)) && alEq(alHead(prod), alSym("values"))) { return alTail(prod) }; return nil }()
			ptvs := xalT9cTvsOf(prod, tvenv, locs, amaps, ctx)
			base := xalT9cRawDropPs(ps, tvenv)
			ntv := func() any { if (vs == nil) { return xalT9cTvsBindAll(ps, ptvs, base) }; return xalT9cTvsBindVals(ps, vs, tvenv, base, locs, amaps, ctx) }()
			nloc := xalT9cRawAddLocs(ps, locs)
			nam := xalT9cRawDropPsB(ps, amaps)
			vts := xat9ValuesTypes(prod, xenv, alAt(xctx, 0))
			pr := func() any { if alTruthy(xat9BudgetErrMsg(vts)) { return alCons(nil, xat9BudgetErrMsg(vts)) }; return xalT9cRawCheckExpr(prod, tvenv, locs, amaps, xenv, xctx, tvmap, ctx) }()
			if (alHead(pr) == nil) {
				return pr
			} else {
				cr := xalT9cRawCheckBindPs(ps, vs, prod, ptvs, tvmap, tvenv, locs, amaps, xenv, xctx, ctx)
				if (alHead(cr) == nil) {
					return cr
				} else {
					return xalT9cRawCheckItems(
						alTail(alTail(alTail(e))),
						ntv,
						nloc,
						nam,
						xat9BindTypes(ps, vts, xenv, alAt(xctx, 0), alAt(xctx, 1)),
						xctx,
						tvmap,
						ctx,
					)
				}
			}
		} else if (alEqual(hn, "lambda") &&
			(xalProperListLen(e) >= 3) &&
			alTruthy(xalProperListP(alHead(alTail(e))))) {
			rest := alTail(alTail(e))
			b := func() any { if (pairp(rest) && alEq(alHead(rest), alSym("->")) && pairp(alTail(rest))) { return alTail(alTail(rest)) }; return rest }()
			return xalT9cRawCheckItems(
				b,
				xalT9cRawDropPs(alHead(alTail(e)), tvenv),
				xalT9cRawAddLocs(alHead(alTail(e)), locs),
				xalT9cRawDropPsB(alHead(alTail(e)), amaps),
				xat9BindTypes(alHead(alTail(e)), nil, xenv, alAt(xctx, 0), alAt(xctx, 1)),
				xctx,
				tvmap,
				ctx,
			)
		} else if (alEqual(hn, "match") && (xalProperListLen(e) >= 2)) {
			sr := xalT9cRawCheckExpr(alHead(alTail(e)), tvenv, locs, amaps, xenv, xctx, tvmap, ctx)
			if (alHead(sr) == nil) {
				return sr
			} else {
				sty := xat9Type(alHead(alTail(e)), xenv, alAt(xctx, 0))
				if alTruthy(xat9BudgetErrMsg(sty)) {
					return struct{ Head bool; Tail any }{Head: nil, Tail: xat9BudgetErrMsg(sty)}
				} else {
					return xalT9cRawCheckMatch(
						alTail(alTail(e)),
						xalT9cTvsOf(alHead(alTail(e)), tvenv, locs, amaps, ctx),
						sty,
						tvenv,
						locs,
						amaps,
						xenv,
						xctx,
						tvmap,
						ctx,
					)
				}
			}
		} else if (alEqual(hn, "case") && (xalProperListLen(e) >= 2)) {
			sr := xalT9cRawCheckExpr(alHead(alTail(e)), tvenv, locs, amaps, xenv, xctx, tvmap, ctx)
			if (alHead(sr) == nil) {
				return sr
			} else {
				return xalT9cRawCheckCase(alTail(alTail(e)), tvenv, locs, amaps, xenv, xctx, tvmap, ctx)
			}
		} else if alEqual(hn, "cond") {
			return xalT9cRawCheckCond(alTail(e), tvenv, locs, amaps, xenv, xctx, tvmap, ctx)
		} else {
			pr := func() any {
				if alHas(locs, hn) {
					return alCons(true, true)
				} else if alHas(alAt(ctx, 8), hn) {
					return xalT9cRawCheckPargs(hn, alGet(alAt(ctx, 8), hn), alTail(e), tvenv, locs, amaps, xenv, xctx, ctx)
				} else if alHas(alAt(ctx, 3), hn) {
					g := alGet(alAt(ctx, 3), hn)
					return xalT9cRawCheckPargs(
						hn,
						xalT9cGenConcPsig(alAt(g, 4), xalT9cTvset(alAt(g, 2), map[any]any{}), nil),
						alTail(e),
						tvenv,
						locs,
						amaps,
						xenv,
						xctx,
						ctx,
					)
				} else if alTruthy(xalT9cOperandOpP(hn)) {
					return xalT9cRawCheckOpArgs(hn, alTail(e), tvenv, locs, amaps, xenv, xctx, ctx)
				} else {
					return alCons(true, true)
				}
			}()
			if (alHead(pr) == nil) {
				return pr
			} else {
				return xalT9cRawCheckItems(alTail(e), tvenv, locs, amaps, xenv, xctx, tvmap, ctx)
			}
		}
	}
}

// Classifies a TV-mentioning return type as `'bare`, `'opt`, `'list`, `'vec`, or nil if concrete arms are permitted.
// local
func xalT9cRetTvKind(rawRet any, tvmap map[string]any) any {
	if (symbolp(rawRet) && (!(rawRet == nil)) && alHas(tvmap, stringDowncase(alStr(rawRet)))) {
		return alSym("bare")
	} else if (!(pairp(rawRet) &&
		alTruthy(xalProperListP(rawRet)) &&
		symbolp(alHead(rawRet)) &&
		(!(alHead(rawRet) == nil)))) {
		return nil
	} else {
		h := stringDowncase(alStr(alHead(rawRet)))
		n := xalProperListLen(rawRet)
		if ((n == 2) && alEqual(h, "?")) {
			if (!(xalT9cRetTvKind(nth(1, rawRet), tvmap) == nil)) {
				return alSym("opt")
			} else {
				return nil
			}
		} else if ((n == 2) && alEqual(h, "list")) {
			if (!(xalT9cRetTvKind(nth(1, rawRet), tvmap) == nil)) {
				return alSym("list")
			} else {
				return nil
			}
		} else if (((n == 2) || (n == 3)) && (alEqual(h, "vec") || alEqual(h, "pvec"))) {
			if (!(xalT9cRetTvKind(nth(1, rawRet), tvmap) == nil)) {
				return alSym("vec")
			} else {
				return nil
			}
		} else if ((n == 3) && alEqual(h, "pair")) {
			if ((!(xalT9cRetTvKind(nth(1, rawRet), tvmap) == nil)) ||
				(!(xalT9cRetTvKind(nth(2, rawRet), tvmap) == nil))) {
				return alSym("bare")
			} else {
				return nil
			}
		} else if ((n == 2) && pairp(nth(1, rawRet))) {
			return xalT9cRetTvKind(alHead(rawRet), tvmap)
		} else {
			return nil
		}
	}
}

// True for builtins that always return a concrete scalar type (i64/bool/str), never `any` or a caller TV.
// local
func xalT9cConcBuiltinP(hn string) bool {
	return (alTruthy(xalT9cPolyScalarP(hn)) ||
		alTruthy(xalT9cOperandOpP(hn)) ||
		alEqual(hn, "/") ||
		alEqual(hn, "mod") ||
		alEqual(hn, "=") ||
		alEqual(hn, "char-code"))
}

// True when expression `e` (with no caller TVs) definitely has a concrete non-`any` static type.
// local
func xalT9cExprConcreteP(e any, tvenv map[string]any, cenv map[string]bool, locs map[string]bool, amaps map[string]bool, ctx []any) bool {
	if (e == nil) {
		return nil
	} else if (numberp(e) || stringp(e) || alEq(e, true)) {
		return true
	} else if symbolp(e) {
		return alNarrow[bool](alMapGetOr(cenv, stringDowncase(alStr(e)), nil))
	} else if (!(pairp(e) && alTruthy(xalProperListP(e)) && symbolp(alHead(e)) && (!(alHead(e) == nil)))) {
		return nil
	} else {
		hn := stringDowncase(alStr(alHead(e)))
		if (alEqual(hn, "quote") || alEqual(hn, "quasiquote") || alEqual(hn, "__xa_vec_lit")) {
			return true
		} else if (alEqual(hn, "list") || alEqual(hn, "vec")) {
			return pairp(alTail(e))
		} else if (alEqual(hn, "cons") || alEqual(hn, "tuple") || alEqual(hn, "map") || alEqual(hn, "make-map")) {
			return true
		} else if ((alEqual(hn, "car") || alEqual(hn, "cdr") || alEqual(hn, "at") || alEqual(hn, "vec-ref")) &&
			pairp(alTail(e))) {
			return xalT9cExprConcreteP(alHead(alTail(e)), tvenv, cenv, locs, amaps, ctx)
		} else if (alEqual(hn, "nth") && pairp(alTail(e)) && pairp(alTail(alTail(e)))) {
			return xalT9cExprConcreteP(nth(2, e), tvenv, cenv, locs, amaps, ctx)
		} else if ((alEqual(hn, "progn") || alEqual(hn, "with-arena")) && pairp(alTail(e))) {
			return xalT9cExprConcreteP(xalT9cRawLast(alTail(e)), tvenv, cenv, locs, amaps, ctx)
		} else if alHas(locs, hn) {
			return nil
		} else if alTruthy(xalT9cConcBuiltinP(hn)) {
			return true
		} else if alHas(alAt(ctx, 0), hn) {
			trec := alGet(alAt(ctx, 1), alGet(alAt(ctx, 0), hn))
			tm := xalT9cFindMethod(alAt(trec, 2), hn)
			tvs := alPut(map[any]any{}, stringDowncase(alStr(alAt(trec, 1))), true)
			return ((!(tm == nil)) &&
				(!(alTruthy(xalT9cDynamicAnnP(alAt(tm, 2))))) &&
				(!(alTruthy(xalT9cTyMentionsTvP(alAt(tm, 2), tvs)))))
		} else if alHas(alAt(ctx, 3), hn) {
			g := alGet(alAt(ctx, 3), hn)
			sig := alAt(g, 5)
			rt := func() any { if (pairp(sig) && alEq(alHead(sig), alSym("->")) && pairp(alTail(sig))) { return alHead(alTail(sig)) }; return nil }()
			tvset := xalT9cTvset(alAt(g, 2), map[any]any{})
			return ((!(rt == nil)) &&
				(!alTruthy(xalT9cDynamicAnnP(rt))) &&
				(!(alTruthy(xalT9cTyMentionsTvP(rt, tvset)))))
		} else if alHas(alAt(ctx, 4), hn) {
			return (!(alGet(alAt(ctx, 4), hn) == nil))
		} else {
			return nil
		}
	}
}

// Threads `tvenv`, `cenv`, `locs`, and `amaps` through `let`/`let*`/`par-let` bindings for return-position checks.
// local
func xalT9cRetBinds(bs any, seq bool, itv map[string]any, ctv map[string]any, ic map[string]bool, cc map[string]bool, iloc map[string]bool, cloc map[string]bool, iam map[string]bool, cam map[string]bool, tvmap map[string]any, ctx []any) []any {
	if (!pairp(bs)) {
		return []any{ctv, cc, cloc, cam}
	} else {
		b := alHead(bs)
		ut := func() any { if alTruthy(seq) { return ctv }; return itv }()
		uc := func() any { if alTruthy(seq) { return cc }; return ic }()
		ul := func() any { if alTruthy(seq) { return cloc }; return iloc }()
		ua := func() any { if alTruthy(seq) { return cam }; return iam }()
		if (!(pairp(b) && alTruthy(xalProperListP(b)) && (xalProperListLen(b) == 2))) {
			return xalT9cRetBinds(alTail(bs), seq, itv, ctv, ic, cc, iloc, cloc, iam, cam, tvmap, ctx)
		} else {
			bv := alHead(b)
			nm := xalT9cRawBinderSym(bv)
			ann := xat9ExpandAnn(xalT9cRawParamAnn(bv), alAt(ctx, 9), xat9Vars(mapKeys(tvmap), map[any]any{}))
			itvs := xalT9cTvsOf(nth(1, b), ut, ul, ua, ctx)
			iconc := func() any { if ((!(ann == nil)) && (!(alEq(ann, alSym("any"))))) { return ((!alTruthy(xalT9cDynamicAnnP(ann))) && (xalT9cAnnTvs(ann, tvmap, nil) == nil)) }; return alAnd((itvs == nil), func() any { return xalT9cExprConcreteP(nth(1, b), ut, uc, ul, ua, ctx) }) }()
			isAm := alOr(
				alAnd((!(ann == nil)), func() any { return xalT9cMapValAnyP(ann) }),
				func() any {
					return alAnd((ann == nil), func() any { return xalT9cAnyMapP(nth(1, b), ul, ua) })
				},
			)
			ntv := func() any {
				if (nm == nil) {
					return ctv
				} else if (itvs == nil) {
					return alDel(ctv, stringDowncase(alStr(nm)))
				} else {
					return alPut(ctv, stringDowncase(alStr(nm)), itvs)
				}
			}()
			nc := func() any {
				if (nm == nil) {
					return cc
				} else if alTruthy(iconc) {
					return alPut(cc, stringDowncase(alStr(nm)), true)
				} else {
					return alDel(cc, stringDowncase(alStr(nm)))
				}
			}()
			nloc := func() any { if (nm == nil) { return cloc }; return alPut(cloc, stringDowncase(alStr(nm)), true) }()
			nam := func() any {
				if (nm == nil) {
					return cam
				} else if alTruthy(isAm) {
					return alPut(cam, stringDowncase(alStr(nm)), true)
				} else {
					return alDel(cam, stringDowncase(alStr(nm)))
				}
			}()
			return xalT9cRetBinds(alTail(bs), seq, itv, ntv, ic, nc, iloc, nloc, iam, nam, tvmap, ctx)
		}
	}
}

// Checks every expression in `es` at a TV-typed return position.
// local
func xalT9cCheckRetList(es any, rkind any, tvenv map[string]any, cenv map[string]bool, locs map[string]bool, amaps map[string]bool, tvmap map[string]any, ctx []any, gname string) struct{ Head bool; Tail any } {
	if (!pairp(es)) {
		return struct{ Head bool; Tail any }{Head: true, Tail: true}
	} else {
		r := xalT9cCheckRetTv(alHead(es), rkind, tvenv, cenv, locs, amaps, tvmap, ctx, gname)
		if (alHead(r) == nil) {
			return r
		} else {
			return xalT9cCheckRetList(alTail(es), rkind, tvenv, cenv, locs, amaps, tvmap, ctx, gname)
		}
	}
}

// Checks every `match` clause body result at a TV-typed return position.
// local
func xalT9cCheckRetMatch(cls any, stags []string, rkind any, tvenv map[string]any, cenv map[string]bool, locs map[string]bool, amaps map[string]bool, tvmap map[string]any, ctx []any, gname string) struct{ Head bool; Tail any } {
	if (!pairp(cls)) {
		return struct{ Head bool; Tail any }{Head: true, Tail: true}
	} else {
		sp := xalSplitMatchClause(alHead(cls))
		if ((alAt(sp, 0) == nil) || alEq(alAt(sp, 1), alSym("__xt18a_end"))) {
			return xalT9cCheckRetMatch(alTail(cls), stags, rkind, tvenv, cenv, locs, amaps, tvmap, ctx, gname)
		} else {
			ntv := xalT9cRawTagPat(alAt(sp, 1), stags, tvenv)
			nc := xalT9cRawPatDropB(alAt(sp, 1), cenv)
			nloc := xalT9cRawPatLocs(alAt(sp, 1), locs)
			nam := xalT9cRawPatDropB(alAt(sp, 1), amaps)
			r := xalT9cCheckRetTv(xalT9cRawLast(alAt(sp, 4)), rkind, ntv, nc, nloc, nam, tvmap, ctx, gname)
			if (alHead(r) == nil) {
				return r
			} else {
				return xalT9cCheckRetMatch(alTail(cls), stags, rkind, tvenv, cenv, locs, amaps, tvmap, ctx, gname)
			}
		}
	}
}

// Walks every result position of `e` when a constrained generic declares a TV-typed return (`rkind`),
// rejecting concrete values (and `nil` at non-nullable returns) that cannot inhabit the caller type variable.
// local
func xalT9cCheckRetTv(e any, rkind any, tvenv map[string]any, cenv map[string]bool, locs map[string]bool, amaps map[string]bool, tvmap map[string]any, ctx []any, gname string) struct{ Head bool; Tail any } {
	err := alCons(nil, alCat("Trait error: concrete return value of generic ", gname, " does not match its declared type variable return type"))
	if (e == nil) {
		if (alEq(rkind, alSym("opt")) || alEq(rkind, alSym("list"))) {
			return struct{ Head bool; Tail any }{Head: true, Tail: true}
		} else {
			return err
		}
	} else if (!(pairp(e) && alTruthy(xalProperListP(e)) && symbolp(alHead(e)) && (!(alHead(e) == nil)))) {
		etvs := xalT9cTvsOf(e, tvenv, locs, amaps, ctx)
		if ((etvs == nil) && alTruthy(xalT9cExprConcreteP(e, tvenv, cenv, locs, amaps, ctx))) {
			return err
		} else {
			return struct{ Head bool; Tail any }{Head: true, Tail: true}
		}
	} else {
		hn := stringDowncase(alStr(alHead(e)))
		n := xalProperListLen(e)
		if (alEqual(hn, "list") && (n == 1)) {
			if alEq(rkind, alSym("list")) {
				return struct{ Head bool; Tail any }{Head: true, Tail: true}
			} else {
				return err
			}
		} else if (alEqual(hn, "vec") && (n == 1)) {
			if alEq(rkind, alSym("vec")) {
				return struct{ Head bool; Tail any }{Head: true, Tail: true}
			} else {
				return err
			}
		} else if ((alEqual(hn, "progn") || alEqual(hn, "with-arena")) && pairp(alTail(e))) {
			return xalT9cCheckRetTv(xalT9cRawLast(alTail(e)), rkind, tvenv, cenv, locs, amaps, tvmap, ctx, gname)
		} else if (alEqual(hn, "if") && (n == 4)) {
			return xalT9cCheckRetList(
				[]any{nth(2, e), nth(3, e)},
				rkind,
				tvenv,
				cenv,
				locs,
				amaps,
				tvmap,
				ctx,
				gname,
			)
		} else if (alEqual(hn, "if") && (n == 3)) {
			return xalT9cCheckRetList([]any{nth(2, e), nil}, rkind, tvenv, cenv, locs, amaps, tvmap, ctx, gname)
		} else if ((alEqual(hn, "when") || alEqual(hn, "unless")) && pairp(alTail(e))) {
			return xalT9cCheckRetList(
				[]any{xalT9cRawLast(alTail(e)), nil},
				rkind,
				tvenv,
				cenv,
				locs,
				amaps,
				tvmap,
				ctx,
				gname,
			)
		} else if alEqual(hn, "cond") {
			return xalT9cCheckRetList(
				xalT9cCondResults(alTail(e), nil),
				rkind,
				tvenv,
				cenv,
				locs,
				amaps,
				tvmap,
				ctx,
				gname,
			)
		} else if (alEqual(hn, "case") && (n >= 2)) {
			return xalT9cCheckRetList(
				xalT9cCaseResults(alTail(alTail(e)), nil),
				rkind,
				tvenv,
				cenv,
				locs,
				amaps,
				tvmap,
				ctx,
				gname,
			)
		} else if (alEqual(hn, "match") && (n >= 2)) {
			return xalT9cCheckRetMatch(
				alTail(alTail(e)),
				xalT9cTvsOf(alHead(alTail(e)), tvenv, locs, amaps, ctx),
				rkind,
				tvenv,
				cenv,
				locs,
				amaps,
				tvmap,
				ctx,
				gname,
			)
		} else if alEqual(hn, "or") {
			if (alTail(e) == nil) {
				return xalT9cCheckRetTv(nil, rkind, tvenv, cenv, locs, amaps, tvmap, ctx, gname)
			} else if (alTail(alTail(e)) == nil) {
				return xalT9cCheckRetTv(alHead(alTail(e)), rkind, tvenv, cenv, locs, amaps, tvmap, ctx, gname)
			} else {
				etvs := xalT9cTvsOf(e, tvenv, locs, amaps, ctx)
				if ((etvs == nil) &&
					alTruthy(xalT9cExprConcreteP(xalT9cRawLast(alTail(e)), tvenv, cenv, locs, amaps, ctx))) {
					return err
				} else {
					return struct{ Head bool; Tail any }{Head: true, Tail: true}
				}
			}
		} else if (alEqual(hn, "and") && pairp(alTail(e))) {
			return xalT9cCheckRetList(
				func() any { if (n > 2) { return []any{xalT9cRawLast(alTail(e)), nil} }; return alTail(e) }(),
				rkind,
				tvenv,
				cenv,
				locs,
				amaps,
				tvmap,
				ctx,
				gname,
			)
		} else if ((alEqual(hn, "let") || alEqual(hn, "let*") || alEqual(hn, "par-let")) &&
			(n >= 3) &&
			alTruthy(xalProperListP(alHead(alTail(e))))) {
			br := xalT9cRetBinds(
				alHead(alTail(e)),
				alEqual(hn, "let*"),
				tvenv,
				tvenv,
				cenv,
				cenv,
				locs,
				locs,
				amaps,
				amaps,
				tvmap,
				ctx,
			)
			return xalT9cCheckRetTv(
				xalT9cRawLast(alTail(alTail(e))),
				rkind,
				alAt(br, 0),
				alAt(br, 1),
				alAt(br, 2),
				alAt(br, 3),
				tvmap,
				ctx,
				gname,
			)
		} else if ((alEqual(hn, "bind") || alEqual(hn, "mv-let")) &&
			(n >= 4) &&
			alTruthy(xalProperListP(alHead(alTail(e))))) {
			ps := alHead(alTail(e))
			prod := nth(2, e)
			vs := func() any { if (pairp(prod) && alTruthy(xalProperListP(prod)) && alEq(alHead(prod), alSym("values"))) { return alTail(prod) }; return nil }()
			base := xalT9cRawDropPs(ps, tvenv)
			ntv := func() any { if (vs == nil) { return xalT9cTvsBindAll(ps, xalT9cTvsOf(prod, tvenv, locs, amaps, ctx), base) }; return xalT9cTvsBindVals(ps, vs, tvenv, base, locs, amaps, ctx) }()
			return xalT9cCheckRetTv(
				xalT9cRawLast(alTail(alTail(alTail(e)))),
				rkind,
				ntv,
				xalT9cRawDropPsB(ps, cenv),
				xalT9cRawAddLocs(ps, locs),
				xalT9cRawDropPsB(ps, amaps),
				tvmap,
				ctx,
				gname,
			)
		} else {
			etvs := xalT9cTvsOf(e, tvenv, locs, amaps, ctx)
			if ((etvs == nil) && alTruthy(xalT9cExprConcreteP(e, tvenv, cenv, locs, amaps, ctx))) {
				return err
			} else {
				return struct{ Head bool; Tail any }{Head: true, Tail: true}
			}
		}
	}
}

// Skips leading contract clauses (`requires`/`ensures`/`decreases`) to locate body expression forms.
// local
func xalT9cRawBodyExprs(es any) any {
	if (!pairp(es)) {
		return nil
	} else if alTruthy(func() any {
		h := xalT9cHead(alHead(es))
		return (alEqual(h, "requires") || alEqual(h, "ensures") || alEqual(h, "decreases"))
	}()) {
		return xalT9cRawBodyExprs(alTail(es))
	} else {
		return es
	}
}

// Pre-substitution caller-TV flow and return-type audit of one constrained generic body: refuses caller-TV flows
// through control/binder forms, typed relabels, direct lambdas, and concrete returns at TV-typed return positions.
// local
func xalT9cCheckGenericRaw(g []any, tvmap map[string]any, cctx []any) struct{ Head bool; Tail any } {
	tvenv := xalT9cRawParamTvenv(alAt(g, 4), tvmap, map[any]any{})
	cenv := xalT9cRawParamCenv(alAt(g, 4), tvmap, map[any]any{})
	locs := xalT9cRawAddLocs(alAt(g, 4), map[any]any{})
	amaps := xalT9cRawParamAmaps(alAt(g, 4), map[any]any{})
	sig := alAt(g, 5)
	hasRet := (pairp(sig) && alEq(alHead(sig), alSym("->")) && pairp(alTail(sig)))
	rawRet := func() any { if alTruthy(hasRet) { return alHead(alTail(sig)) }; return nil }()
	bexprs := xalT9cRawBodyExprs(alAt(g, 6))
	blast := xalT9cRawLast(bexprs)
	gname := stringDowncase(alStr(alAt(g, 1)))
	vars := xat9Vars(alAt(g, 2), map[any]any{})
	esigs := alPut(alAt(cctx, 9), alSym("__xat9_vars"), vars)
	xctx := []any{esigs, vars}
	xenv := xat9BindTypes(alAt(g, 4), nil, map[any]any{}, esigs, vars)
	shapeError := xat9Audit(gname, vars, alAt(g, 4), bexprs, rawRet, alAt(cctx, 9))
	br := func() any { if alTruthy(shapeError) { return alCons(nil, shapeError) }; return xalT9cRawCheckItems(bexprs, tvenv, locs, amaps, xenv, xctx, tvmap, cctx) }()
	if (alHead(br) == nil) {
		return br
	} else {
		expRet := func() any { if alTruthy(hasRet) { return xat9ExpandAnn(rawRet, alAt(cctx, 9), vars) }; return nil }()
		retTvs := func() any { if alTruthy(hasRet) { return xalT9cAnnTvs(expRet, tvmap, nil) }; return nil }()
		btvs := func() any { if (blast == nil) { return nil }; return xalT9cTvsOf(blast, tvenv, locs, amaps, cctx) }()
		rkind := func() any { if (alTruthy(hasRet) && (!(retTvs == nil)) && (!alTruthy(xalT9cDynamicAnnP(expRet)))) { return xalT9cRetTvKind(expRet, tvmap) }; return nil }()
		if alEq(expRet, alSym("__xat9_budget_err")) {
			return struct{ Head bool; Tail any }{Head: nil, Tail: "Type alias expansion size limit exceeded"}
		} else if (alTruthy(hasRet) &&
			(!alTruthy(xalT9cDynamicAnnP(expRet))) &&
			(!(blast == nil)) &&
			(!(alTruthy(xalT9cStrSubsetP(btvs, retTvs)))) &&
			(!(alTruthy(xat9SlotOkP(expRet, blast, xenv, alAt(xctx, 0))) &&
				(!(alTruthy(xalT9cFnSlotP(expRet)) && alTruthy(xat9TailLambdaP(blast))))))) {
			return struct{ Head bool; Tail any }{Head: nil, Tail: alCat("Trait error: return value of generic ", gname, " of a caller type variable does not match its declared return type")}
		} else if ((!(rkind == nil)) && pairp(bexprs)) {
			return xalT9cCheckRetTv(blast, rkind, tvenv, cenv, locs, amaps, tvmap, cctx, gname)
		} else {
			return struct{ Head bool; Tail any }{Head: true, Tail: true}
		}
	}
}

// Round 53/55/57 T9C negative extraction parity cases (kept in shard so `xal-st-t9c-extract-negs` stays under cap).
// local
func xalStT9cR55Negs() []string {
	s := xalStT9cR16Sink()
	return []any{
		alCat(s, "(impl (Ord bool) (def cmp ((x bool) (y bool)) -> i64 (if x 1 0))) (def (bad (b Sh)) ((x b)) -> i64 (cmp (fx= (car (list x)) 0) t)) (def top () -> i64 (bad 5))"),
		alCat(s, "(impl (Ord bool) (def cmp ((x bool) (y bool)) -> i64 (if x 1 0))) (def (bad (b Sh)) ((x b)) -> i64 (cmp (< (car (list x)) 1) t)) (def top () -> i64 (bad 5))"),
		alCat(s, "(impl (Ord str) (def cmp ((x str) (y str)) -> i64 0)) (def (bad (b Sh)) ((x b)) -> i64 (cmp (cat (car (list x)) \"a\") \"a\")) (def top () -> i64 (bad 5))"),
		alCat(s, "(def h ((v i64)) -> i64 v) (def (bad (b Sh)) ((x b)) -> i64 (cmp (h (car (list x))) 0)) (def top () -> i64 (bad 5))"),
		alCat(s, "(struct Box (v i64)) (def (bad (b Sh)) ((x b)) -> i64 (cmp (Box-v (make-Box (car (list x)))) 0)) (def top () -> i64 (bad 5))"),
		alCat(s, "(struct Box (v i64)) (def (bad (b Sh)) ((x b) (bx Box)) -> i64 (cmp (Box-v (Box-with-v bx (car (list x)))) 0)) (def top ((bx Box)) -> i64 (bad 5 bx))"),
		alCat(s, "(trait (Ord2 a) (cmp2 ((x a) (k i64)) -> i64)) (impl (Ord2 i64) (def cmp2 ((x i64) (k i64)) -> i64 k)) (def (bad (b Sh)) ((x b)) -> i64 (cmp2 1 x)) (def top () -> i64 (bad 5))"),
		alCat(s, "(def (gk (a Ord)) ((x a) (k i64)) -> i64 (cmp x x)) (def (bad (b Sh)) ((x b)) -> i64 (gk 1 x)) (def top () -> i64 (bad 5))"),
		alCat(s, "(def (bad (b Sh)) ((x b)) -> i64 x) (def top () -> i64 (bad 5))"),
		alCat(s, "(def (bad (b Sh)) ((x b) (c bool)) -> i64 (if c x 0)) (def top () -> i64 (bad 5 t))"),
		alCat(s, "(def (bad (b Sh)) ((x b) (c bool)) -> i64 (cond (c x) (t 0))) (def top () -> i64 (bad 5 t))"),
		alCat(s, "(def (bad (b Sh)) ((x b) (k i64)) -> i64 (case k (1 x) (else 0))) (def top () -> i64 (bad 5 1))"),
		alCat(s, "(def (bad (b Sh)) ((x b)) -> i64 (and t x)) (def top () -> i64 (bad 5))"),
		alCat(s, "(def (bad (b Sh)) ((x b)) -> i64 (or nil x)) (def top () -> i64 (bad 5))"),
		alCat(s, "(def (bad (b Sh)) ((x b) (c bool)) -> i64 (if c (progn x) 0)) (def top () -> i64 (bad 5 t))"),
		alCat(s, "(def (bad (b Sh)) ((x b)) -> i64 ((lambda ((v i64)) v) x)) (def top () -> i64 (bad 5))"),
		alCat(s, "(def (bad (b Sh)) ((x b)) -> i64 (bind ((u i64) (w i64)) (values x x) u)) (def top () -> i64 (bad 5))"),
		alCat(s, "(def (bad (b Sh)) ((x b)) -> i64 (mv-let ((u i64) (w i64)) (values x x) u)) (def top () -> i64 (bad 5))"),
		alCat(s, "(def h ((v i64)) -> i64 v) (def (bad (b Sh)) ((x b)) -> i64 (h (or nil x))) (def top () -> i64 (bad 5))"),
		alCat(s, "(def h ((v i64)) -> i64 v) (def (bad (b Sh)) ((x b)) -> i64 (bind (u) (values x) (h u))) (def top () -> i64 (bad 5))"),
		alCat(s, "(def h ((v i64)) -> i64 v) (data (Opt a) (Som (v a)) (Non)) (def (bad (b Sh)) ((x b)) -> i64 (match (Som x) ((Som y) (h y)) (Non 0))) (def top () -> i64 (bad 5))"),
		alCat(s, "(def h ((v i64)) -> i64 v) (def (bad (b Sh)) ((x b)) -> i64 (h (at (vec x) 0))) (def top () -> i64 (bad 5))"),
		alCat(s, "(def h ((v i64)) -> i64 v) (def (bad (b Sh)) ((x b)) -> i64 (h (nth 0 (list x)))) (def top () -> i64 (bad 5))"),
		alCat(s, "(def h ((v i64)) -> i64 v) (def (bad (b Sh)) ((x b)) -> i64 (h (cdr (cons 1 x)))) (def top () -> i64 (bad 5))"),
		alCat(s, "(def (bad (b Sh)) ((x b)) -> b 0) (def top () -> i64 (bad 5))"),
		alCat(s, "(def (bad (b Sh)) ((x b)) -> b (progn 0)) (def top () -> i64 (bad 5))"),
		alCat(s, "(def (bad (b Sh)) ((x b)) -> b (fx+ 0 0)) (def top () -> i64 (bad 5))"),
		alCat(s, "(def (bad (b Sh)) ((x b)) -> (list b) (list 0)) (def top () -> i64 (len (bad 5)))"),
		alCat(s, "(def (bad (b Sh)) ((x b) (c bool)) -> b (if c x 0)) (def top () -> i64 (bad 5 t))"),
		alCat(s, "(module mm (export h) (def h ((v i64)) -> i64 v)) (import mm) (def (bad (b Sh)) ((x b)) -> i64 (progn (mm/h x) 0)) (def top () -> i64 (bad 5))"),
		alCat(s, "(module mm (export Pt make-Pt Pt-x) (struct Pt (x i64))) (import mm) (def (bad (b Sh)) ((x b)) -> i64 (progn (mm/make-Pt x) 0)) (def top () -> i64 (bad 5))"),
		alCat(s, "(trait (Ord3 a) (cmp3 ((x a) (k (list any))) -> i64)) (impl (Ord3 i64) (def cmp3 ((x i64) (k (list any))) -> i64 0)) (def (bad (b Sh)) ((x b)) -> i64 (cmp3 1 (list x))) (def top () -> i64 (bad 5))"),
		alCat(s, "(def hf ((f (fn () i64))) -> i64 0) (def (bad (b Sh)) ((x b) (c bool)) -> i64 (hf (if c (lambda () x) (lambda () 0)))) (def top () -> i64 (bad 5 t))"),
		alCat(s, "(def (bad (b Sh)) ((x b) (c bool)) -> (fn () b) (lambda () (if c x 0))) (def top () -> i64 (progn (bad 5 t) 0))"),
		alCat(s, "(def (bad (b Sh)) ((x b) (k i64)) -> b (case k (1 x))) (def top () -> i64 (bad 5 1))"),
		alCat(s, "(def (bad (b Sh)) ((x b)) -> i64 (progn (list-head-or x 0) 0)) (def top () -> i64 (bad 5))"),
		alCat(s, "(type (D0 a) (pair a a)) (type (D1 a) (D0 (D0 a))) (type (D2 a) (D1 (D1 a))) (type (D3 a) (D2 (D2 a))) (type (D4 a) (D3 (D3 a))) (type (D5 a) (D4 (D4 a))) (def (bad (b Sh)) ((x b) (y (D5 i64))) -> i64 0) (def top () -> i64 0)"),
		alCat(s, "(def h ((v i64)) -> i64 v) (def (bad (b Sh)) ((x b)) -> i64 (let (((u any) x)) (h u))) (def top () -> i64 (bad 5))"),
		alCat(s, "(def h ((v i64)) -> i64 v) (def (bad (b Sh)) ((x b)) -> i64 (let (((u (? any)) x)) (h u))) (def top () -> i64 (bad 5))"),
		alCat(s, "(type AnyT any) (def h ((v i64)) -> i64 v) (def (bad (b Sh)) ((x b)) -> i64 (let (((u AnyT) x)) (h u))) (def top () -> i64 (bad 5))"),
		alCat(s, "(def (bad (b Sh)) ((x b)) -> b (let (((u any) 0)) u)) (def top () -> i64 (bad 5))"),
		alCat(s, "(def hlf ((fs (list (fn () i64)))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (hlf (list (lambda () x) (lambda () 0)))) (def top () -> i64 (bad 5))"),
		alCat(s, "(def hvf ((fs (vec (fn () i64)))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (hvf (vec (lambda () x) (lambda () 0)))) (def top () -> i64 (bad 5))"),
		alCat(s, "(def hlf ((fs (list (fn () i64)))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (hlf (reverse (list (lambda () x) (lambda () 0))))) (def top () -> i64 (bad 5))"),
		alCat(s, "(def (dup a) ((v a)) -> (pair a a) (cons v v)) (def h ((v i64)) -> i64 v) (def (bad (b Sh)) ((x b)) -> i64 (h (dup (dup (dup (dup (dup (dup (dup (dup (dup (dup (dup (dup (dup (dup 1)))))))))))))))) (def top () -> i64 0)"),
		alCat(s, "(def hli ((xs (list i64))) -> i64 0) (def (bad (b Sh)) ((x b) (m (map str any))) -> i64 (hli (append (list x) (get m \"k\")))) (def top ((m (map str any))) -> i64 (bad 5 m))"),
		alCat(s, "(def hli ((xs (list i64))) -> i64 0) (def (bad (b Sh)) ((x b) (ys list)) -> i64 (hli (append (list x) ys))) (def top ((ys list)) -> i64 (bad 5 ys))"),
		alCat(s, "(def hli ((xs (list i64))) -> i64 0) (def (bad (b Sh)) ((x b) (m (map str any))) -> i64 (hli (append (list 0) (get m \"k\") (list x)))) (def top ((m (map str any))) -> i64 (bad 5 m))"),
		alCat(s, "(def hli ((xs (list i64))) -> i64 0) (def (bad (b Sh)) ((x b) (ws (list any))) -> i64 (hli (append (list x) ws))) (def top ((ws (list any))) -> i64 (bad 5 ws))"),
		alCat(s, "(def hli ((xs (list i64))) -> i64 0) (def (bad (b Sh)) ((x b) (tp (tuple i64 str))) -> i64 (hli (list x (vec-ref tp 0)))) (def top ((tp (tuple i64 str))) -> i64 (bad 5 tp))"),
		alCat(s, "(def (bad (b Sh)) ((x b) (tp (tuple i64 str))) -> (list i64) (list x (vec-ref tp 0))) (def top ((tp (tuple i64 str))) -> i64 (len (bad 5 tp)))"),
		alCat(s, "(def hlf ((fs (list (fn () i64)))) -> i64 0) (def (bad (b Sh)) ((x b) (tp (tuple (fn () i64) str))) -> i64 (hlf (list (lambda () x) (vec-ref tp 0)))) (def top ((tp (tuple (fn () i64) str))) -> i64 (bad 5 tp))"),
		alCat(s, "(def hli ((xs (list i64))) -> i64 0) (def (bad (b Sh)) ((x b) (pl (pair i64 (list i64)))) -> i64 (hli (list x (nth 1 pl)))) (def top ((pl (pair i64 (list i64)))) -> i64 (bad 5 pl))"),
		alCat(s, "(def hli ((xs (list i64))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (hli (append (append (append (append (append (append (append (append (append (append (append (append (append (append (append (append (append (append (append (append (append (append (append (append (list x) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)))) (def top () -> i64 (bad 5))"),
		alCat(s, "(def h ((v i64)) -> i64 v) (def (bad (b Sh)) ((x b)) -> i64 (let (((tp (tuple b i64)) (vec x 0))) (h (vec-get-or tp 0 0)))) (def top () -> i64 (bad 5))"),
		alCat(s, "(def h ((v i64)) -> i64 v) (def (bad (b Sh)) ((x b)) -> i64 (let (((tp (tuple b i64)) (vec x 0))) (h (vec-get-or tp -2 \"s\")))) (def top () -> i64 (bad 5))"),
		alCat(s, "(def hli ((xs (list i64))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (hli (cons ((lambda (z) z) x) (list 0)))) (def top () -> i64 (bad 5))"),
		alCat(s, "(def hm ((m (map str i64))) -> i64 0) (def (bad (b Sh)) ((x b) (m (map str i64))) -> i64 (hm (put m \"k\" ((lambda (z) z) x)))) (def top ((m (map str i64))) -> i64 (bad 5 m))"),
		alCat(s, "(def (bad (b Sh)) ((x b)) -> (list i64) (append (list 0) (list ((lambda (z) z) x)))) (def top () -> i64 (len (bad 5)))"),
		alCat(s, "(def hv ((v (vec i64))) -> i64 0) (def (bad (b Sh)) ((x b) (v (vec i64))) -> i64 (hv (vec-set v 0 ((lambda (z) z) x)))) (def top ((v (vec i64))) -> i64 (bad 5 v))"),
		alCat(s, "(def hm ((m (map str i64))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let* ((m (map)) (m2 (put m \"k\" x))) (hm m))) (def top () -> i64 (bad 5))"),
		alCat(s, "(def (pk a) ((m (map str a)) (v a)) -> (map str a) (put m \"k\" v)) (def hm ((m (map str i64))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let ((m (map))) (progn (pk m x) (hm m)))) (def top () -> i64 (bad 5))"),
		alCat(s, "(def hvf ((fs (vec (fn (i64) i64)))) -> i64 0) (def (bad (b Sh)) ((x b) d) -> i64 (let (((v (vec (fn (b) i64))) (vec (lambda ((q b)) 0)))) (hvf (vec-set v 0 d)))) (def top () -> i64 (bad 5 0))"),
		alCat(s, "(def hmf ((m (map str (fn (i64) i64)))) -> i64 0) (def (bad (b Sh)) ((x b) d) -> i64 (let (((m (map str (fn (b) i64))) (put (map) \"a\" (lambda ((q b)) 0)))) (hmf (put m \"k\" d)))) (def top () -> i64 (bad 5 0))"),
		alCat(s, "(def hf ((f (fn (i64) i64))) -> i64 0) (def (bad (b Sh)) ((x b) d) -> i64 (let (((tp (tuple (fn (b) i64) i64)) (vec (lambda ((q b)) 0) 0))) (hf (vec-get-or tp 0 d)))) (def top () -> i64 (bad 5 0))"),
		alCat(s, "(def hf ((f (fn (i64) i64))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let (((tp (tuple (fn (b) i64) i64)) (vec (lambda ((q b)) 0) 0))) (hf (vec-get-or tp 0 (lambda (q) q))))) (def top () -> i64 (bad 5))"),
		alCat(s, "(def (g (b Sh)) ((x b) (xs (list i64))) -> i64 (let ((y (car xs))) (if (functionp y) 1 0))) (def top ((xs (list i64))) -> i64 (g 5 xs))"),
		alCat(s, "(def (g (b Sh)) ((x b) (xs (list i64))) -> i64 (let (((y i64) (car xs))) (if (functionp y) 1 0))) (def top ((xs (list i64))) -> i64 (g 5 xs))"),
		alCat(s, "(def (g (b Sh)) ((x b) (xs (list i64))) -> i64 (let ((x (car xs))) (if (functionp x) 1 0))) (def top ((xs (list i64))) -> i64 (g 5 xs))"),
		alCat(s, "(impl (Sh bool) (def shw ((x bool)) -> i64 (if x 1 0))) (def (g (b Sh)) ((x b)) -> bool (functionp x)) (def top () -> i64 (if (g t) 1 0))"),
		alCat(s, "(def hm ((m (map str i64))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let ((m (map))) (let ((m2 (put m \"k\" x))) (hm m)))) (def top () -> i64 (bad 5))"),
		alCat(s, "(def hm ((m (map str i64))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let ((m (map))) (let ((f (lambda () (put m \"k\" x)))) (hm m)))) (def top () -> i64 (bad 5))"),
		alCat(s, "(def hm ((m (map str i64))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let ((m (map))) (hm m) (put m \"k\" x) 0)) (def top () -> i64 (bad 5))"),
		alCat(s, "(def hm ((m (map str i64))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let* ((m (map)) (m2 (if t (put m \"k\" x) m))) (hm m))) (def top () -> i64 (bad 5))"),
		alCat(s, "(data (D a) (functionp (v a)) (Nn)) (def h ((n i64)) -> i64 (ensures (= result 0)) (if (functionp n) 1 0)) (def top () -> i64 (h 3))"),
		alCat(s, "(def (functionp a) ((v a)) -> bool t) (def h ((n i64)) -> i64 (ensures (= result 0)) (if (functionp n) 1 0)) (def top () -> i64 (h 3))"),
		alCat(s, "(def- (functionp a) ((v a)) -> bool t) (def h ((n i64)) -> i64 (ensures (= result 0)) (if (functionp n) 1 0)) (def top () -> i64 (h 3))"),
		alCat(s, "(defun-local (functionp a) ((v a)) -> bool t) (def h ((n i64)) -> i64 (ensures (= result 0)) (if (functionp n) 1 0)) (def top () -> i64 (h 3))"),
		alCat(s, "(data (D a) (functionp (v a)) (Nn)) (def (g (b Sh)) ((x b) (n i64)) -> i64 (ensures (= result 0)) (if (functionp n) 1 0)) (def top () -> i64 (g 5 3))"),
		alCat(s, "(def hm ((m (map str i64))) -> i64 0) (def (pk a) ((m (map str a)) (v a)) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let* ((m (map)) (m2 (if (null x) m m))) (progn (pk m2 x) (hm m)))) (def top () -> i64 (bad 5))"),
		alCat(s, "(def hm ((m (map str i64))) -> i64 0) (def (pk a) ((m (map str a)) (v a)) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let* ((m (map)) (m2 (if (null x) m (map)))) (progn (pk m2 x) (hm m)))) (def top () -> i64 (bad 5))"),
		alCat(s, "(def hm ((m (map str i64))) -> i64 0) (def (pk a) ((m (map str a)) (v a)) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let* ((m (map)) (m2 (or m m))) (progn (pk m2 x) (hm m)))) (def top () -> i64 (bad 5))"),
		alCat(s, "(def hm ((m (map str i64))) -> i64 0) (def (pk a) ((m (map str a)) (v a)) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let* ((m (map)) (m2 (cond ((null x) m) (t m)))) (progn (pk m2 x) (hm m)))) (def top () -> i64 (bad 5))"),
		alCat(s, "(def hm ((m (map str i64))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let* ((m (map)) (vv (vec m))) (let (((mb (map str b)) (vec-ref vv 0))) (hm m)))) (def top () -> i64 (bad 5))"),
		alCat(s, "(def hm ((m (map str i64))) -> i64 0) (def (pk a) ((m (map str a)) (v a)) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let* ((m (map)) (ll (list m))) (progn (pk (car ll) x) (hm m)))) (def top () -> i64 (bad 5))"),
		alCat(s, "(def hm ((m (map str i64))) -> i64 0) (def (pk a) ((m (map str a)) (v a)) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let* ((m (map)) (vv (vec m))) (progn (pk (vec-get-or vv 0 m) x) (hm m)))) (def top () -> i64 (bad 5))"),
		alCat(s, "(def hm ((m (map str i64))) -> i64 0) (def (pk a) ((m (map str a)) (v a)) -> i64 0) (struct (Bx a) (v a)) (def (bad (b Sh)) ((x b)) -> i64 (let* ((m (map)) (bx (make-Bx m))) (progn (pk (Bx-v bx) x) (hm m)))) (def top () -> i64 (bad 5))"),
		alCat(s, "(def hm ((m (map str i64))) -> i64 0) (def (pk a) ((m (map str a)) (v a)) -> i64 0) (data (Op a) (Sm (v a)) (Nn)) (def (bad (b Sh)) ((x b)) -> i64 (let* ((m (map)) (o (Sm m))) (progn (match o ((Sm mm) (pk mm x)) (Nn 0)) (hm m)))) (def top () -> i64 (bad 5))"),
		alCat(s, "(def hm ((m (map str i64))) -> i64 0) (def (pk a) ((m (map str a)) (v a)) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let ((m (if (null x) (map) (map)))) (progn (pk m x) (hm m)))) (def top () -> i64 (bad 5))"),
		alCat(s, "(def hm ((m (map str i64))) -> i64 0) (def (pk a) ((m (map str a)) (v a)) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let ((m (or nil (map)))) (progn (pk m x) (hm m)))) (def top () -> i64 (bad 5))"),
		alCat(s, "(def hm ((m (map str i64))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let ((m (map))) (progn (vec (hm m) (put m \"k\" x)) 0))) (def top () -> i64 (bad 5))"),
	}
}

// Round 53/55/57/63/65/67 T9C positive extraction parity controls: gradual joins, map get, narrowing, T12 refinements.
// local
func xalStT9cR55Poss() []string {
	s := xalStT9cR16Sink()
	return []any{
		alCat(s, "(impl (Ord bool) (def cmp ((x bool) (y bool)) -> i64 (if x 1 0))) (def (good (b Sh)) ((xs (list b))) -> i64 (cmp (null xs) nil)) (def top ((w (list i64))) -> i64 (good w))"),
		alCat(s, "(def (gk (a Ord)) ((x a) (k (list any))) -> i64 (cmp x x)) (def (good (b Sh)) ((x b)) -> i64 (gk 1 (list x))) (def top () -> i64 (good 5))"),
		alCat(s, "(def h ((v i64)) -> i64 v) (def (good (b Sh)) ((x b)) -> i64 (h (get (put (map) \"k\" x) \"k\"))) (def top () -> i64 (good 5))"),
		alCat(s, "(def h ((v i64)) -> i64 v) (def (good (b Sh)) ((x b) (c bool)) -> i64 (h (cond (c x) (t 0)))) (def top () -> i64 (good 5 t))"),
		alCat(s, "(def h ((v i64)) -> i64 v) (def (good (b Sh)) ((x b)) -> i64 (h (or x 0))) (def top () -> i64 (good 5))"),
		alCat(s, "(def ap ((f (fn () any))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (ap (lambda () x))) (def top () -> i64 (good 5))"),
		alCat(s, "(def hf ((f (fn () i64))) -> i64 0) (def (good (b Sh)) ((x b) (c bool)) -> i64 (let ((f (if c (lambda () x) (lambda () 0)))) (hf f))) (def top () -> i64 (good 5 t))"),
		alCat(s, "(def (good (b Sh)) ((x b) (c bool)) -> b (let (((u (or b str)) (if c x \"s\"))) (if (stringp u) x u))) (def top () -> i64 (good 5 t))"),
		alCat(s, "(def (good (b Sh)) ((x b) (a any)) -> b (if a x a)) (def top () -> i64 (good 5 1))"),
		alCat(s, "(def (good (b Sh)) ((m (map str b))) -> i64 (get m \"k\")) (def top ((m (map str i64))) -> i64 (good m))"),
		alCat(s, "(type Pz (i64 b (> b 0))) (def h ((v Pz)) -> i64 v) (def (good (b Sh)) ((x b)) -> i64 (h 1)) (def top () -> i64 (good 5))"),
		alCat(s, "(def h ((v i64)) -> i64 v) (def (good (b Sh)) ((x b) (c bool)) -> i64 (let (((u any) (if c x 0))) (h u))) (def top () -> i64 (good 5 t))"),
		alCat(s, "(def hli ((xs (list i64))) -> i64 0) (def (good (b Sh)) ((x b) (m (map str (list i64)))) -> i64 (hli (append (get m \"k\") (list x)))) (def top ((m (map str (list i64)))) -> i64 (good 5 m))"),
		alCat(s, "(trait (Ap a) (apf ((x a) (f (fn () i64))) -> i64)) (impl (Ap i64) (def apf ((x i64) (f (fn () i64))) -> i64 0)) (def (good (b Sh) (c2 Ap)) ((x b) (y c2) (c bool)) -> i64 (apf y (if c (lambda () x) (lambda () 0)))) (def top () -> i64 (good 5 1 t))"),
		alCat(s, "(def hf ((f (fn () i64))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (hf (lambda () -> any x))) (def top () -> i64 (good 5))"),
		alCat(s, "(def hf ((f (fn () i64))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (hf (car (list (lambda () x) (lambda () 0))))) (def top () -> i64 (good 5))"),
		alCat(s, "(def hf ((f (fn () i64))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (hf (cadr (list (lambda () 0) (lambda () x))))) (def top () -> i64 (good 5))"),
		alCat(s, "(def hf ((f (fn () i64))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (hf (nth 1 (list (lambda () 0) (lambda () x))))) (def top () -> i64 (good 5))"),
		alCat(s, "(def hf ((f (fn () i64))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (hf (at (vec (lambda () 0) (lambda () x)) 1))) (def top () -> i64 (good 5))"),
		alCat(s, "(def hlf ((fs (list (fn () i64)))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (hlf (cdr (list (lambda () 0) (lambda () x))))) (def top () -> i64 (good 5))"),
		alCat(s, "(def hli ((xs (list i64))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (hli (list x (mod 5 2)))) (def top () -> i64 (good 5))"),
		alCat(s, "(def hli ((xs (list i64))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (hli (list x 9223372036854775807))) (def top () -> i64 (good 5))"),
		alCat(s, "(def hm ((m (map str any))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (hm (put (put (map) \"k\" x) \"j\" 0))) (def top () -> i64 (good 5))"),
		alCat(s, "(def hf ((f (fn () (list i64)))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (hf (lambda () -> (list any) (list x)))) (def top () -> i64 (good 5))"),
		alCat(s, "(def hf ((f (fn () i64))) -> i64 0) (def (good (b Sh)) ((x b) (m (map str any))) -> i64 (hf (car (append (list (lambda () x)) (get m \"k\"))))) (def top ((m (map str any))) -> i64 (good 5 m))"),
		alCat(s, "(def h ((v i64)) -> i64 v) (def (good (b Sh)) ((x b)) -> i64 (let (((tp (tuple b i64)) (vec x 0))) (h (vec-get-or tp 1 0)))) (def top () -> i64 (good 5))"),
		alCat(s, "(data (Op a) (Sm a) (Nn)) (def ho ((o (Op any))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (ho (Sm x))) (def top () -> i64 (good 5))"),
		alCat(s, "(data (Op a) (Sm a) (Nn)) (def ho ((o (Op i64))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (ho (Sm x))) (def top () -> i64 (good 5))"),
		alCat(s, "(struct (Box a) (v a)) (def (good (b Sh)) ((x b)) -> (Box any) (make-Box x)) (def top () -> i64 (progn (good 5) 0))"),
		alCat(s, "(def h ((v i64)) -> i64 v) (def (good (b Sh)) ((x b)) -> i64 (h (car (cdr (list x 0))))) (def top () -> i64 (good 5))"),
		alCat(s, "(def h ((v i64)) -> i64 v) (def (good (b Sh)) ((x b)) -> i64 (h (vec-ref (vec-set (vec x 0) 1 0) 0))) (def top () -> i64 (good 5))"),
		alCat(s, "(def hlf ((fs (list (fn (i64) i64)))) -> i64 0) (def (good (b Sh)) ((x b) d) -> i64 (let (((l (list (fn (b) i64))) (list (lambda ((q b)) 0)))) (hlf (append (list d) l)))) (def top () -> i64 (good 5 0))"),
		alCat(s, "(def hmf ((m (map str (fn (i64) i64)))) -> i64 0) (def (good (b Sh)) ((x b) d) -> i64 (let* ((m (map)) (m2 (put m \"b\" d)) (m3 (put m2 \"a\" (lambda ((q b)) 0)))) (hmf m3))) (def top () -> i64 (good 5 0))"),
		alCat(s, "(def hm ((m (map str i64))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (let ((m (map))) (put m \"k\" x) (hm m))) (def top () -> i64 (good 5))"),
		alCat(s, "(impl (Sh str) (def shw ((x str)) -> i64 2)) (def (good (b Sh)) ((x b)) -> bool (functionp x)) (def top () -> i64 (if (good \"a\") 1 0))"),
		alCat(s, "(def hm ((m (map str i64))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (let ((m (map))) (progn (vec (put m \"k\" x) (hm m)) 0))) (def top () -> i64 (good 5))"),
		alCat(s, "(def hm ((m (map str i64))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (let ((m (map))) (progn (list (put m \"k\" x) (hm m)) 0))) (def top () -> i64 (good 5))"),
		alCat(s, "(def hm ((m (map str i64))) -> i64 0) (def (pk a) ((m (map str a)) (v a)) -> i64 0) (def (idm a) ((m (map str a))) -> (map str a) m) (def (good (b Sh)) ((x b)) -> i64 (let* ((m (map)) (m2 (idm m))) (progn (pk m2 x) (hm m)))) (def top () -> i64 (good 5))"),
		alCat(s, "(data (D a) (functionp (v a)) (Nn)) (def h ((n i64)) -> i64 (if (functionp n) 1 0)) (def top () -> i64 (h 3))"),
	}
}

