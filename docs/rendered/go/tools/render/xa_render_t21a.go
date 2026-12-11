// [Alien pure view (go) | 30 fns, 0 structs | 0 effectful]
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
func alValues(xs ...any) []any { return xs }

// True when `f` is a well-formed `(newtype Hdr Base [field])` declaration.
func xarT21aNewtypeFormP(f any) bool {
	return (pairp(f) &&
		symbolp(alHead(f)) &&
		alEqual(alStr(alHead(f)), "newtype") &&
		(xarProperListLen(f) >= 3) &&
		alTruthy(xarCoreMTypeHdrP(alHead(alTail(f)))))
}

// Extract the lowercased field name of a `(newtype Hdr Base [field])` form (default `"val"`).
func xarT21aFieldName(f any) string {
	if ((xarProperListLen(f) >= 4) && symbolp(nth(3, f)) && (!(nth(3, f) == nil))) {
		return stringDowncase(alStr(nth(3, f)))
	} else {
		return "val"
	}
}

// Unwrap a refinement `(Base x pred ...)` and detect `!`-prefixed affine bases, returning `(values base-clean is-affine)`.
func xarT21aUnwrapBase(base any, stbl any, modCtx any) (any, any) {
	b1 := func() any { if alTruthy(xarT12RefineP(base, stbl, modCtx)) { return xarT12RefineBase(base) }; return base }()
	isAff := func() any {
		if (symbolp(b1) && (!(b1 == nil))) {
			s := alStr(b1)
			return ((alLen(s) > 1) && (alAt(s, 0) == 33))
		} else if (pairp(b1) && symbolp(alHead(b1)) && (!(alHead(b1) == nil))) {
			s := alStr(alHead(b1))
			return ((alLen(s) > 1) && (alAt(s, 0) == 33))
		} else {
			return nil
		}
	}()
	return b1, isAff
}

// Prescan a `(newtype Hdr Base [field])` declaration into `stbl` with its type header and generated helper keys.
func xarT21aPrescanNewtype(f any, stbl any, cases any, modPfx any) any {
	_, nraw, tps := xarSplitTypeHdr(alHead(alTail(f)))
	nlow := stringDowncase(nraw)
	pbase := xarPascalBaseFor(nraw, cases)
	field := xarT21aFieldName(f)
	base := nth(2, f)
	key := func() any { if (modPfx == nil) { return nlow }; return alCat(modPfx, "/", nlow) }()
	mkKey := func() any { if (modPfx == nil) { return alCat("make-", nlow) }; return alCat(modPfx, "/make-", nlow) }()
	accKey := alCat(key, "-", field)
	updKey := alCat(key, "-with-", field)
	predKey := alCat(key, "-p")
	rec := []any{nraw, tps, base, field}
	st00 := alPut(alPut(alPut(alPut(stbl, "__has_newtype", true), alCat("__type_", key), true), alCat("__is_newtype_", key), rec), alCat("__pascal_", key), pbase)
	st0 := alPut(alPut(alPut(alPut(alPut(st00, alCat(func() any { if (modPfx == nil) { return "__top_type_" }; return "__mod_type_" }(), key), true), alCat("__nt_make_", mkKey), key), alCat("__nt_acc_", accKey), key), alCat("__nt_with_", updKey), key), alCat("__nt_pred_", predKey), key)
	st1 := func() any { if (tps == nil) { return st0 }; return xarAddTparamsMap(tps, alPut(st0, alCat("__type_tparams_", key), tps)) }()
	st2 := xarModPutDef(
		xarModPutDef(
			xarModPutDef(
				xarModPutDef(xarModPutDef(st1, modPfx, nlow), modPfx, alCat("make-", nlow)),
				modPfx,
				alCat(nlow, "-p"),
			),
			modPfx,
			alCat(nlow, "-", field),
		),
		modPfx,
		alCat(nlow, "-with-", field),
	)
	return st2
}

// Register newtype helper names in the compact-mode top-level shadow set so they are never renamed.
func xarT21aCompactAddTopfns(f any, acc any) any {
	_, nraw, _ := xarSplitTypeHdr(alHead(alTail(f)))
	if (alLen(nraw) == 0) {
		return acc
	} else {
		sn := stringDowncase(nraw)
		fn := xarT21aFieldName(f)
		return alPut(alPut(alPut(alPut(acc, alCat("make-", sn), true), alCat(sn, "-p"), true), alCat(sn, "-", fn), true), alCat(sn, "-with-", fn), true)
	}
}

// Look up canonical key `k` across `__nt_make_`, `__nt_acc_`, `__nt_with_`, `__nt_pred_` in `stbl`.
// local
func xarT21aLookupHelperKey(k string, stbl any) any {
	if alHas(stbl, alCat("__nt_make_", k)) {
		nk := alGet(stbl, alCat("__nt_make_", k))
		return []any{alSym("make"), nk, alGet(stbl, alCat("__is_newtype_", nk))}
	} else if alHas(stbl, alCat("__nt_acc_", k)) {
		nk := alGet(stbl, alCat("__nt_acc_", k))
		return []any{alSym("acc"), nk, alGet(stbl, alCat("__is_newtype_", nk))}
	} else if alHas(stbl, alCat("__nt_with_", k)) {
		nk := alGet(stbl, alCat("__nt_with_", k))
		return []any{alSym("with"), nk, alGet(stbl, alCat("__is_newtype_", nk))}
	} else if alHas(stbl, alCat("__nt_pred_", k)) {
		nk := alGet(stbl, alCat("__nt_pred_", k))
		return []any{alSym("pred"), nk, alGet(stbl, alCat("__is_newtype_", nk))}
	} else {
		return nil
	}
}

// Resolve a call head `hn` (qualified, module-local, unqualified import, or top-level) to `#(kind nt-key nt-rec)` or nil.
func xarT21aResolveCall(hn string, env any, stbl any) any {
	if ((stbl == nil) || (!(alHas(stbl, "__has_newtype"))) || (!stringp(hn))) {
		return nil
	} else {
		n := alLen(hn)
		sl := func() any { if (alEqual(hn, "/") || alEqual(hn, "fx/") || alEqual(hn, "f64/")) { return -1 }; return xarLastSlashLoop(hn, 0, n, -1) }()
		if ((sl > 0) && (alWrap((sl + 1)) < n)) {
			pfx := stringDowncase(alSub(hn, 0, sl))
			meml := stringDowncase(alSub(hn, alWrap((sl + 1)), n))
			al := func() any { if (env == nil) { return nil }; return xarEnvAliases(env) }()
			tm := func() any { if (al == nil) { return pfx }; return alMapGetOr(al, pfx, pfx) }()
			return xarT21aLookupHelperKey(alCat(tm, "/", meml), stbl)
		} else {
			low := stringDowncase(hn)
			cm := func() any { if (env == nil) { return nil }; return xarEnvCurmod(env) }()
			h1 := func() any { if (cm == nil) { return nil }; return xarT21aLookupHelperKey(alCat(cm, "/", low), stbl) }()
			if (!(h1 == nil)) {
				return h1
			} else {
				uq := func() any { if (env == nil) { return nil }; return xarEnvUnqual(env) }()
				tm := func() any { if (uq == nil) { return nil }; return alGet(uq, low) }()
				h2 := func() any { if (tm == nil) { return nil }; return xarT21aLookupHelperKey(alCat(tm, "/", low), stbl) }()
				if (!(h2 == nil)) {
					return h2
				} else {
					return xarT21aLookupHelperKey(low, stbl)
				}
			}
		}
	}
}

// True when `hn` is an unshadowed call to a declared newtype helper (`make-<n>`, `<n>-<f>`, `<n>-with-<f>`, `<n>-p`).
func xarT21aCallP(hn string, env any, stbl any) bool {
	return ((!(stbl == nil)) &&
		alHas(stbl, "__has_newtype") &&
		(alGet(xarEnvRmap(env), hn) == nil) &&
		(!(xarT21aResolveCall(hn, env, stbl) == nil)))
}

// True when `hn` is an unshadowed Erlang call to a declared newtype helper.
func xarT21aErlCallP(hn string, env any, stbl any) bool {
	return ((!(stbl == nil)) &&
		alHas(stbl, "__has_newtype") &&
		(alGet(xarErlEnvRmap(env), hn) == nil) &&
		(!(xarT21aResolveErlCall(hn, env, stbl) == nil)))
}

// Resolve an Erlang call head `hn` against Erlang's `env` aliases/curmod/unqual to `#(kind nt-key nt-rec)` or nil.
func xarT21aResolveErlCall(hn string, env any, stbl any) any {
	if ((stbl == nil) || (!(alHas(stbl, "__has_newtype"))) || (!stringp(hn))) {
		return nil
	} else {
		n := alLen(hn)
		sl := func() any { if (alEqual(hn, "/") || alEqual(hn, "fx/") || alEqual(hn, "f64/")) { return -1 }; return xarLastSlashLoop(hn, 0, n, -1) }()
		if ((sl > 0) && (alWrap((sl + 1)) < n)) {
			pfx := stringDowncase(alSub(hn, 0, sl))
			meml := stringDowncase(alSub(hn, alWrap((sl + 1)), n))
			al := xarErlEnvAliases(env)
			tm := func() any { if (al == nil) { return pfx }; return alMapGetOr(al, pfx, pfx) }()
			return xarT21aLookupHelperKey(alCat(tm, "/", meml), stbl)
		} else {
			low := stringDowncase(hn)
			cm := xarErlEnvCurmod(env)
			h1 := func() any { if (cm == nil) { return nil }; return xarT21aLookupHelperKey(alCat(cm, "/", low), stbl) }()
			if (!(h1 == nil)) {
				return h1
			} else {
				uq := xarErlEnvUnqual(env)
				tm := func() any { if (uq == nil) { return nil }; return alGet(uq, low) }()
				h2 := func() any { if (tm == nil) { return nil }; return xarT21aLookupHelperKey(alCat(tm, "/", low), stbl) }()
				if (!(h2 == nil)) {
					return h2
				} else {
					return xarT21aLookupHelperKey(low, stbl)
				}
			}
		}
	}
}

// Classify a clean newtype base type into `'int`, `'bool`, `'float`, `'str`, `'fn`, `'tparam`, or `'heap`.
// local
func xarT21aBaseKind(base any, tpset any, stbl any, depth int64) AlSym {
	if (depth > 16) {
		return alSym("heap")
	} else if (symbolp(base) && (!(base == nil))) {
		raw := stringDowncase(alStr(base))
		s := func() any { if ((alLen(raw) > 1) && (alAt(raw, 0) == 33)) { return alSub(raw, 1, alLen(raw)) }; return raw }()
		if ((!(tpset == nil)) && alHas(tpset, s)) {
			return alSym("tparam")
		} else if (alEqual(s, "i64") || alEqual(s, "int") || alEqual(s, "fixnum")) {
			return alSym("int")
		} else if (alEqual(s, "bool") || alEqual(s, "boolean")) {
			return alSym("bool")
		} else if (alEqual(s, "f64") ||
			alEqual(s, "float") ||
			alEqual(s, "f32") ||
			alEqual(s, "num") ||
			alEqual(s, "number")) {
			return alSym("float")
		} else if (alEqual(s, "str") || alEqual(s, "string") || alEqual(s, "sym") || alEqual(s, "symbol")) {
			return alSym("str")
		} else if ((!(stbl == nil)) && alHas(stbl, alCat("__is_newtype_", s))) {
			nr := alGet(stbl, alCat("__is_newtype_", s))
			return xarT21aBaseKind(alAt(nr, 2), map[any]any{}, stbl, alWrap((depth + 1)))
		} else if ((!(stbl == nil)) && alHas(stbl, alCat("__type_target_", s))) {
			return xarT21aBaseKind(
				alGet(stbl, alCat("__type_target_", s)),
				map[any]any{},
				stbl,
				alWrap((depth + 1)),
			)
		} else {
			return alSym("heap")
		}
	} else if (pairp(base) && symbolp(alHead(base)) && (!(alHead(base) == nil))) {
		raw := stringDowncase(alStr(alHead(base)))
		s := func() any { if ((alLen(raw) > 1) && (alAt(raw, 0) == 33)) { return alSub(raw, 1, alLen(raw)) }; return raw }()
		if (alEqual(s, "fn") || alEqual(s, "function")) {
			return alSym("fn")
		} else if ((!(stbl == nil)) && alHas(stbl, alCat("__is_newtype_", s))) {
			nr := alGet(stbl, alCat("__is_newtype_", s))
			return xarT21aBaseKind(alAt(nr, 2), map[any]any{}, stbl, alWrap((depth + 1)))
		} else {
			return alSym("heap")
		}
	} else {
		return alSym("heap")
	}
}

// True when `tvlow` occurs as a free type symbol inside `expr`.
// local
func xarT21aSymOccursP(tvlow string, expr any) bool {
	if (symbolp(expr) && (!(expr == nil))) {
		return alEqual(stringDowncase(alStr(expr)), tvlow)
	} else if pairp(expr) {
		return (alTruthy(xarT21aSymOccursP(tvlow, alHead(expr))) ||
			alTruthy(xarT21aSymOccursP(tvlow, alTail(expr))))
	} else {
		return nil
	}
}

// Return the rendered PascalCase type vars of `tparams` that do not appear in `base` (Rust PhantomData slots).
// local
func xarT21aPhantomTvars(vtps any, tvars any, base any, acc any) any {
	if ((vtps == nil) || (tvars == nil)) {
		return reverse(acc)
	} else {
		return xarT21aPhantomTvars(
			alTail(vtps),
			alTail(tvars),
			base,
			func() any { if alTruthy(xarT21aSymOccursP(stringDowncase(alHead(vtps)), base)) { return acc }; return alCons(alHead(tvars), acc) }(),
		)
	}
}

// Build the Rust `#[derive(...)]` attribute line gated by Section 8.2 rules for `base-clean` and `is-affine`.
// local
func xarT21aRustDeriveLine(baseClean any, isAffine bool, tpset any, stbl any) string {
	bk := xarT21aBaseKind(baseClean, tpset, stbl, 0)
	if alEq(bk, alSym("fn")) {
		return ""
	} else if alTruthy(isAffine) {
		return "#[derive(Debug)]\n"
	} else if (alEq(bk, alSym("int")) || alEq(bk, alSym("bool"))) {
		return "#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash)]\n"
	} else if alEq(bk, alSym("float")) {
		return "#[derive(Clone, Copy, Debug, PartialEq)]\n"
	} else if alEq(bk, alSym("str")) {
		return "#[derive(Clone, Debug, PartialEq, Eq, Hash)]\n"
	} else {
		return "#[derive(Clone, Debug, PartialEq)]\n"
	}
}

// Format a Rust `PhantomData<...>` tuple field suffix for unused generic type parameters, or `""` when none.
// local
func xarT21aRustPhantomField(ptvs any) string {
	if (ptvs == nil) {
		return ""
	} else if (alTail(ptvs) == nil) {
		return alCat(", pub std::marker::PhantomData<", alHead(ptvs), ">")
	} else {
		return alCat(", pub std::marker::PhantomData<(", stringJoin(ptvs, ", "), ")>")
	}
}

// True when a declared newtype has any phantom value type parameters (for Rust constructor calls).
// local
func xarT21aHasPhantomP(ntRec any, stbl any, modCtx any) bool {
	vtps := xarValueTparams(alAt(ntRec, 1))
	if (vtps == nil) {
		return nil
	} else {
		bclean, _ := xarT21aUnwrapBase(alAt(ntRec, 2), stbl, modCtx)
		return (!(xarT21aPhantomTvars(vtps, vtps, bclean, nil) == nil))
	}
}

// Render `(newtype Hdr Base [field])` in Python, JavaScript, TypeScript, or Rust.
func xarT21aRenderPjtrDecl(form any, env any, stbl any, lang any) string {
	_, nraw, tparams := xarSplitTypeHdr(alHead(alTail(form)))
	bclean, isAff := xarT21aUnwrapBase(nth(2, form), stbl, xarEnvToModCtx(env))
	kw := xarEnvKw(env)
	cname := xarLookupPascalIn(nraw, env, stbl, kw, lang)
	tvars, tpset := xarDisambigTparams(tparams, kw, nil)
	stblTp := xarStblRustDyn(xarStblWithHdrParams(stbl, tpset, tparams), lang)
	rhs0 := xarRenderTypeIn(bclean, lang, kw, env, stblTp)
	tgen := func() any { if (tvars == nil) { return "" }; return alCat("<", stringJoin(tvars, ", "), ">") }()
	if alEqual(lang, "py") {
		pyRhs := func() any { if alEq(xarT21aBaseKind(bclean, tpset, stbl, 0), alSym("tparam")) { return "Any" }; return rhs0 }()
		return alCat(cname, " = NewType(\"", cname, "\", ", pyRhs, ")\n\n")
	} else if alEqual(lang, "js") {
		tmpl := func() any { if (tvars == nil) { return "" }; return alCat("@template ", stringJoin(tvars, ", "), " ") }()
		return alCat("/** ", tmpl, "@typedef {", xarSanitizeComment(rhs0, true), "} ", xarSanitizeComment(cname, true), " */\n\n")
	} else if alEqual(lang, "ts") {
		return alCat("export type ", cname, tgen, " = ", rhs0, " & { readonly __brand: \"", cname, "\" };\n\n")
	} else {
		drv := xarT21aRustDeriveLine(bclean, isAff, tpset, stbl)
		ptvs := xarT21aPhantomTvars(xarValueTparams(tparams), tvars, bclean, nil)
		ph := xarT21aRustPhantomField(ptvs)
		return alCat("#[repr(transparent)]\n", drv, "pub struct ", cname, tgen, "(pub ", rhs0, ph, ");\n\n")
	}
}

// Render `(newtype Hdr Base [field])` in Go (`type UserId int64`, or generic `type Tagged[A any] struct{ Val A }` + constructor).
func xarT21aRenderGoDecl(form any, env any, stbl any) string {
	_, nraw, tparams := xarSplitTypeHdr(alHead(alTail(form)))
	bclean, _ := xarT21aUnwrapBase(nth(2, form), stbl, xarEnvToModCtx(env))
	kw := xarEnvKw(env)
	cname := xarGoLookupPascal(nraw, env, stbl, kw)
	fraw := xarT21aFieldName(form)
	tvars, tpset := xarDisambigTparams(tparams, kw, nil)
	stblTp := xarStblWithHdrParams(stbl, tpset, tparams)
	rhs := xarStripBlkCmts(xarGoRenderTypeTp(bclean, kw, env, stblTp, tpset))
	if (tvars == nil) {
		return alCat("type ", cname, " ", rhs, "\n\n")
	} else {
		fnm := xarPascalIdent(fraw, kw)
		tdecl := alCat("[", stringJoin(
			xarMapList(
				tvars,
				func(tv any) any {
					return alCat(tv, " any")
				},
			),
			", ",
		), "]")
		targs := alCat("[", stringJoin(tvars, ", "), "]")
		mkName := xarGoSanitizeIdent(alCat("make-", nraw), kw)
		return alCat("type ", cname, tdecl, " struct{ ", fnm, " ", rhs, " }\n\n", "func ", mkName, tdecl, "(v ", rhs, ") ", cname, targs, " {\n", "\treturn ", cname, targs, "{", fnm, ": v}\n}\n\n")
	}
}

// Render `(newtype Hdr Base [field])` in C++20 (`struct UserId { int64_t val; bool operator==(...) const = default; };`).
func xarT21aRenderCppDecl(form any, env any, stbl any) string {
	_, nraw, tparams := xarSplitTypeHdr(alHead(alTail(form)))
	bclean, _ := xarT21aUnwrapBase(nth(2, form), stbl, xarEnvToModCtx(env))
	kw := xarEnvKw(env)
	cm := xarEnvCurmod(env)
	cname := xarCppDeclPascal(nraw, cm, stbl, kw)
	fraw := xarT21aFieldName(form)
	fnm := xarCppSanitizeIdent(fraw, kw)
	tvars, tpset := xarDisambigTparams(tparams, kw, nil)
	stblTp := xarStblWithHdrParams(stbl, tpset, tparams)
	rhs := xarStripBlkCmts(xarCppRenderTypeTp(bclean, kw, env, stblTp, tpset))
	tdecl := func() any {
		if (tvars == nil) {
			return ""
		} else {
			return alCat("template <", stringJoin(
				xarMapList(
					tvars,
					func(tv any) any {
						return alCat("typename ", tv)
					},
				),
				", ",
			), ">\n")
		}
	}()
	eqOp := func() any { if alEq(xarT21aBaseKind(bclean, tpset, stbl, 0), alSym("fn")) { return "" }; return alCat(" bool operator==(const ", cname, "&) const = default;") }()
	return alCat(tdecl, "struct ", cname, " { ", rhs, " ", fnm, ";", eqOp, " };\n\n")
}

// Render `(newtype Hdr Base [field])` in Swift (`struct UserId: Hashable { var val: Int64 }`, `Equatable` for floats).
func xarT21aRenderSwDecl(form any, lvl int64, env any, stbl any) string {
	_, nraw, tparams := xarSplitTypeHdr(alHead(alTail(form)))
	bclean, _ := xarT21aUnwrapBase(nth(2, form), stbl, xarEnvToModCtx(env))
	kw := xarEnvKw(env)
	pad := xarSwIndent(lvl)
	cname := xarSwLookupPascal(nraw, env, stbl, kw)
	fraw := xarT21aFieldName(form)
	fnm := xarSwSanitizeIdent(fraw, kw)
	tvars, tpset := xarDisambigTparams(tparams, kw, nil)
	stblTp := xarStblWithHdrParams(stbl, tpset, tparams)
	rhs := xarStripBlkCmts(xarSwRenderTypeTp(bclean, kw, env, stblTp, tpset))
	tgen := func() any { if (tvars == nil) { return "" }; return alCat("<", stringJoin(tvars, ", "), ">") }()
	bk := xarT21aBaseKind(bclean, tpset, stbl, 0)
	proto := func() any {
		if (alEq(bk, alSym("fn")) || alEq(bk, alSym("tparam"))) {
			return ""
		} else if alEq(bk, alSym("float")) {
			return ": Equatable"
		} else {
			return ": Hashable"
		}
	}()
	return alCat(pad, "struct ", cname, tgen, proto, " { var ", fnm, ": ", rhs, " }\n\n")
}

// Format a Kotlin newtype property name, backtick-quoting `val` (and other Kotlin keywords) per Section 8.2.
// local
func xarT21aKtFieldIdent(fraw string, kw any) string {
	if (alEqual(fraw, "val") || alHas(kw, fraw)) {
		return alCat("`", fraw, "`")
	} else {
		return xarKtSanitizeIdent(fraw, kw)
	}
}

// Render `(newtype Hdr Base [field])` in Kotlin (`@JvmInline value class UserId(val \`val\`: Long)`).
func xarT21aRenderKtDecl(form any, lvl int64, env any, stbl any) string {
	_, nraw, tparams := xarSplitTypeHdr(alHead(alTail(form)))
	bclean, _ := xarT21aUnwrapBase(nth(2, form), stbl, xarEnvToModCtx(env))
	kw := xarEnvKw(env)
	pad := xarKtIndent(lvl)
	cname := xarKtLookupPascal(nraw, env, stbl, kw)
	fraw := xarT21aFieldName(form)
	fnm := xarT21aKtFieldIdent(fraw, kw)
	tvars, tpset := xarDisambigTparams(tparams, kw, nil)
	stblTp := xarStblWithHdrParams(stbl, tpset, tparams)
	rhs := xarStripBlkCmts(xarKtRenderTypeTp(bclean, kw, env, stblTp, tpset))
	tgen := func() any { if (tvars == nil) { return "" }; return alCat("<", stringJoin(tvars, ", "), ">") }()
	return alCat(pad, "@JvmInline value class ", cname, tgen, "(val ", fnm, ": ", rhs, ")\n\n")
}

// Render `(newtype Hdr Base [field])` in Erlang (`-opaque userid() :: integer().`).
func xarT21aRenderErlDecl(form any, env any, stbl any, doc any, annotate any, posKey any) string {
	_, nraw, tparams0 := xarSplitTypeHdr(alHead(alTail(form)))
	tparams, _ := xarPartitionTparams(tparams0)
	bclean, _ := xarT21aUnwrapBase(nth(2, form), stbl, xarEnvToModCtx(env))
	kw := xarErlEnvKw(env)
	cm := xarErlEnvCurmod(env)
	tatom := xarErlFlatFnName(nraw, cm, kw, stbl)
	tpset := func() any { if (tparams == nil) { return nil }; return xarTparamStrsToSet(tparams, map[any]any{}) }()
	stblTp := xarStblWithHdrParams(stbl, tpset, tparams0)
	tvars := xarErlAliasTparamsVars(tparams, bclean, nil)
	rhs := xarErlRenderType(bclean, env, stblTp, tpset)
	ann := func() any { if alTruthy(annotate) { return xarErlAnnotateLine(form) }; return "" }()
	spos := func() any { if (stbl == nil) { return nil }; return alGet(stbl, "__erl_safe_pos") }()
	pfx := func() any { if ((!(spos == nil)) && alHas(spos, posKey)) { return "-opaque " }; return "%% -opaque " }()
	return alCat(ann, doc, pfx, tatom, "(", stringJoin(tvars, ", "), ") :: ", rhs, ".\n\n")
}

// Render a base representation predicate check in Python/JS/TS for `(<n>-p v)`.
// local
func xarT21aPjtrPred(v string, baseClean any, tpset any, stbl any, lang string) string {
	bk := xarT21aBaseKind(baseClean, tpset, stbl, 0)
	if alEqual(lang, "py") {
		if alEq(bk, alSym("int")) {
			return alCat("(isinstance(", v, ", int) and not isinstance(", v, ", bool))")
		} else if alEq(bk, alSym("float")) {
			return alCat("isinstance(", v, ", float)")
		} else if alEq(bk, alSym("bool")) {
			return alCat("isinstance(", v, ", bool)")
		} else if alEq(bk, alSym("str")) {
			return alCat("isinstance(", v, ", str)")
		} else if alEq(bk, alSym("tparam")) {
			return "True"
		} else {
			return "True"
		}
	} else if alTruthy(xarStrEq2(lang, "js", "ts")) {
		if alEq(bk, alSym("int")) {
			return alCat("(typeof ", v, " === \"bigint\")")
		} else if alEq(bk, alSym("float")) {
			return alCat("(typeof ", v, " === \"number\")")
		} else if alEq(bk, alSym("bool")) {
			return alCat("(typeof ", v, " === \"boolean\")")
		} else if alEq(bk, alSym("str")) {
			return alCat("(typeof ", v, " === \"string\")")
		} else {
			return "true"
		}
	} else {
		return "true"
	}
}

// Render a newtype helper call (`make-<n>`, `<n>-<field>`, `<n>-with-<field>`, `<n>-p`) in Python, JS, TS, or Rust.
func xarT21aPjtrCall(hn string, args any, env any, stbl any, lang string) string {
	hit := xarT21aResolveCall(hn, env, stbl)
	kind := alAt(hit, 0)
	nkey := alAt(hit, 1)
	rec := alAt(hit, 2)
	kw := xarEnvKw(env)
	cname := xarLookupPascalIn(nkey, env, stbl, kw, lang)
	tparams := alAt(rec, 1)
	tpset := xarTparamStrsToSet(xarValueTparams(tparams), map[any]any{})
	vals := xarRenderExprList(args, env, stbl, lang, nil)
	a0 := func() any { if pairp(vals) { return alHead(vals) }; return "" }()
	a1 := func() any { if (pairp(vals) && pairp(alTail(vals))) { return alHead(alTail(vals)) }; return a0 }()
	bclean, _ := xarT21aUnwrapBase(alAt(rec, 2), stbl, xarEnvToModCtx(env))
	if (alEq(kind, alSym("make")) || alEq(kind, alSym("with"))) {
		v := func() any { if alEq(kind, alSym("make")) { return a0 }; return a1 }()
		if alEqual(lang, "py") {
			return alCat(cname, "(", v, ")")
		} else if alEqual(lang, "js") {
			return v
		} else if alEqual(lang, "ts") {
			vtps := xarValueTparams(tparams)
			targs := func() any {
				if (vtps == nil) {
					return ""
				} else {
					return alCat("<", stringJoin(
						xarMapList(
							vtps,
							func(_t any) any {
								return "any"
							},
						),
						", ",
					), ">")
				}
			}()
			return alCat("(", v, " as ", cname, targs, ")")
		} else {
			if alTruthy(xarT21aHasPhantomP(rec, stbl, xarEnvToModCtx(env))) {
				return alCat(cname, "(", v, ", std::marker::PhantomData)")
			} else {
				return alCat(cname, "(", v, ")")
			}
		}
	} else if alEq(kind, alSym("acc")) {
		if (alEqual(lang, "py") || alEqual(lang, "js")) {
			return a0
		} else if alEqual(lang, "ts") {
			bstr := func() any { if alEq(xarT21aBaseKind(bclean, tpset, stbl, 0), alSym("tparam")) { return "any" }; return xarRenderTypeIn(bclean, "ts", kw, env, stbl) }()
			return alCat("(", a0, " as ", bstr, ")")
		} else {
			return alCat(xarWrapRecv(a0), ".0")
		}
	} else {
		return xarT21aPjtrPred(a0, bclean, tpset, stbl, lang)
	}
}

// Render a newtype helper call in Go (`UserId(x)` / `int64(u)` for non-generic; `makeTagged(x)` / `u.Val` for generic).
func xarT21aGoCall(hn string, args any, env any, stbl any) string {
	hit := xarT21aResolveCall(hn, env, stbl)
	kind := alAt(hit, 0)
	nkey := alAt(hit, 1)
	rec := alAt(hit, 2)
	kw := xarEnvKw(env)
	cname := xarGoLookupPascal(nkey, env, stbl, kw)
	vtps := xarValueTparams(alAt(rec, 1))
	isGen := (!(vtps == nil))
	fnm := xarPascalIdent(alAt(rec, 3), kw)
	vals := xarGoRenderExprList(args, env, stbl, nil)
	a0 := func() any { if pairp(vals) { return alHead(vals) }; return "" }()
	a1 := func() any { if (pairp(vals) && pairp(alTail(vals))) { return alHead(alTail(vals)) }; return a0 }()
	bclean, _ := xarT21aUnwrapBase(alAt(rec, 2), stbl, xarEnvToModCtx(env))
	if (alEq(kind, alSym("make")) || alEq(kind, alSym("with"))) {
		rawA := func() any {
			if alEq(kind, alSym("make")) {
				if pairp(args) {
					return alHead(args)
				} else {
					return nil
				}
			} else if (pairp(args) && pairp(alTail(args))) {
				return alHead(alTail(args))
			} else {
				return nil
			}
		}()
		v0 := func() any { if alEq(kind, alSym("make")) { return a0 }; return a1 }()
		v := func() any { if (alTruthy(isGen) && numberp(rawA)) { return alCat("int64(", v0, ")") }; return v0 }()
		if alTruthy(isGen) {
			return alCat(xarGoSanitizeIdent(alCat("make-", alAt(rec, 0)), kw), "(", v, ")")
		} else {
			return alCat(cname, "(", v, ")")
		}
	} else if alEq(kind, alSym("acc")) {
		if alTruthy(isGen) {
			return alCat(xarGoWrapRecv(a0), ".", fnm)
		} else {
			bstr := xarStripBlkCmts(xarGoRenderType(bclean, kw, env, stbl))
			return alCat(bstr, "(", a0, ")")
		}
	} else {
		return "true"
	}
}

// Render a newtype helper call in C++20 (`UserId{x}` / `u.val`).
func xarT21aCppCall(hn string, args any, env any, stbl any) string {
	hit := xarT21aResolveCall(hn, env, stbl)
	kind := alAt(hit, 0)
	nkey := alAt(hit, 1)
	rec := alAt(hit, 2)
	kw := xarEnvKw(env)
	cname := xarCppLookupPascal(nkey, env, stbl, kw)
	fnm := xarCppSanitizeIdent(alAt(rec, 3), kw)
	vals := xarCppRenderExprList(args, env, stbl, nil)
	a0 := func() any { if pairp(vals) { return alHead(vals) }; return "" }()
	a1 := func() any { if (pairp(vals) && pairp(alTail(vals))) { return alHead(alTail(vals)) }; return a0 }()
	if (alEq(kind, alSym("make")) || alEq(kind, alSym("with"))) {
		v := func() any { if alEq(kind, alSym("make")) { return a0 }; return a1 }()
		hasPh := xarT21aHasPhantomP(rec, stbl, xarEnvToModCtx(env))
		targs := func() any {
			if alTruthy(hasPh) {
				return alCat("<", stringJoin(
					xarMapList(
						xarValueTparams(alAt(rec, 1)),
						func(_t any) any {
							return "AlVal"
						},
					),
					", ",
				), ">")
			} else {
				return ""
			}
		}()
		return alCat(cname, targs, "{", v, "}")
	} else if alEq(kind, alSym("acc")) {
		return alCat(xarCppWrapRecv(a0), ".", fnm)
	} else {
		return "true"
	}
}

// Render a newtype helper call in Swift (`UserId(val: x)` / `u.val`).
func xarT21aSwCall(hn string, args any, env any, stbl any) string {
	hit := xarT21aResolveCall(hn, env, stbl)
	kind := alAt(hit, 0)
	nkey := alAt(hit, 1)
	rec := alAt(hit, 2)
	kw := xarEnvKw(env)
	cname := xarSwLookupPascal(nkey, env, stbl, kw)
	fnm := xarSwSanitizeIdent(alAt(rec, 3), kw)
	vals := xarSwRenderExprList(args, env, stbl, nil)
	a0 := func() any { if pairp(vals) { return alHead(vals) }; return "" }()
	a1 := func() any { if (pairp(vals) && pairp(alTail(vals))) { return alHead(alTail(vals)) }; return a0 }()
	if (alEq(kind, alSym("make")) || alEq(kind, alSym("with"))) {
		v := func() any { if alEq(kind, alSym("make")) { return a0 }; return a1 }()
		return alCat(cname, "(", fnm, ": ", v, ")")
	} else if alEq(kind, alSym("acc")) {
		return alCat(xarSwWrapRecv(a0), ".", fnm)
	} else {
		return "true"
	}
}

// Render a newtype helper call in Kotlin (`UserId(x)` / ``u.`val` ``).
func xarT21aKtCall(hn string, args any, env any, stbl any) string {
	hit := xarT21aResolveCall(hn, env, stbl)
	kind := alAt(hit, 0)
	nkey := alAt(hit, 1)
	rec := alAt(hit, 2)
	kw := xarEnvKw(env)
	cname := xarKtLookupPascal(nkey, env, stbl, kw)
	fnm := xarT21aKtFieldIdent(alAt(rec, 3), kw)
	vals := xarKtRenderExprList(args, env, stbl, nil)
	a0 := func() any { if pairp(vals) { return alHead(vals) }; return "" }()
	a1 := func() any { if (pairp(vals) && pairp(alTail(vals))) { return alHead(alTail(vals)) }; return a0 }()
	if (alEq(kind, alSym("make")) || alEq(kind, alSym("with"))) {
		v := func() any { if alEq(kind, alSym("make")) { return a0 }; return a1 }()
		return alCat(cname, "(", v, ")")
	} else if alEq(kind, alSym("acc")) {
		return alCat(xarKtWrapRecv(a0), ".", fnm)
	} else {
		return "true"
	}
}

// Render a newtype helper call in Erlang (`make`/`acc`/`with` erase to identity, `pred` to base guard).
func xarT21aErlCall(hn string, args any, env any, stbl any) any {
	hit := xarT21aResolveErlCall(hn, env, stbl)
	kind := alAt(hit, 0)
	rec := alAt(hit, 2)
	tpset := xarTparamStrsToSet(xarValueTparams(alAt(rec, 1)), map[any]any{})
	avals, u1 := xarErlExprList(args, env, stbl, nil)
	a0 := func() any { if pairp(avals) { return alHead(avals) }; return "nil" }()
	a1 := func() any { if (pairp(avals) && pairp(alTail(avals))) { return alHead(alTail(avals)) }; return "nil" }()
	bclean, _ := xarT21aUnwrapBase(alAt(rec, 2), stbl, xarEnvToModCtx(env))
	if (alEq(kind, alSym("make")) || alEq(kind, alSym("acc"))) {
		return alValues(a0, u1)
	} else if alEq(kind, alSym("with")) {
		return alValues(a1, u1)
	} else {
		bk := xarT21aBaseKind(bclean, tpset, stbl, 0)
		return alValues(func() any {
			if alEq(bk, alSym("int")) {
				return alCat("is_integer(", a0, ")")
			} else if alEq(bk, alSym("float")) {
				return alCat("is_float(", a0, ")")
			} else if alEq(bk, alSym("bool")) {
				return alCat("is_boolean(", a0, ")")
			} else if alEq(bk, alSym("str")) {
				return alCat("is_list(", a0, ")")
			} else {
				return "true"
			}
		}(), u1)
	}
}

