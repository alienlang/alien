// [Alien pure view (go) | 219 fns, 0 structs | 0 effectful]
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
func alVecGetOr(v any, i any, d any) any {
	xs, ok := v.([]any)
	if !ok {
		panic("vec-get-or: expected vec")
	}
	var idx int64
	switch iv := i.(type) {
	case int64:
		idx = iv
	case int:
		idx = int64(iv)
	default:
		panic("vec-get-or: expected integer index")
	}
	if idx < 0 {
		idx += int64(len(xs))
	}
	if idx < 0 || idx >= int64(len(xs)) {
		return d
	}
	return xs[idx]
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
func alListHeadOr(xs any, d any) any {
	if xs == nil {
		return d
	}
	switch v := xs.(type) {
	case AlPair:
		return v.Head
	case []any:
		if len(v) == 0 {
			return d
		}
		return v[0]
	default:
		panic("list-head-or: expected list")
	}
}
func alTail(x any) any { return x.(AlPair).Tail }
func alGet(m map[any]any, k any) any { return m[k] }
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
func alHas(m map[any]any, k any) bool { _, ok := m[k]; return ok }
func alDel(m map[any]any, k any) map[any]any {
	out := make(map[any]any, len(m))
	for mk, mv := range m { if mk != k { out[mk] = mv } }
	return out
}
func alValues(xs ...any) []any { return xs }

// Format paired `(name, optional-type)` lists as `<pfx><name>: <ty|dflt><sfx>` joined by `jsep`.
// local
func xarPjtrMFmtFields(fs any, ts any, dflt string, pfx string, sfx string, jsep string, acc XarStrlist) string {
	if (fs == nil) {
		if (alLen(jsep) == 0) {
			return bytesConcat(reverse(acc))
		} else {
			return stringJoin(reverse(acc), jsep)
		}
	} else {
		ty := func() any { if (alHead(ts) == nil) { return dflt }; return alHead(ts) }()
		return xarPjtrMFmtFields(
			alTail(fs),
			alTail(ts),
			dflt,
			pfx,
			sfx,
			jsep,
			alCons(alCat(pfx, alHead(fs), ": ", ty, sfx), acc),
		)
	}
}

// Emit rendered trait method signatures for Python, JS, TS, or Rust.
// local
func xarPjtrMTraitMethods(ms any, tyvar string, env any, stblTp any, lang string, kw any, acc XarStrlist) string {
	if (ms == nil) {
		return bytesConcat(reverse(acc))
	} else {
		d := alHead(ms)
		nm, ps, rt := xarTraitMethodSig(d, env, stblTp, lang, kw)
		line := func() any {
			if (alTruthy(xarStrEq2(lang, "py", "rust")) && alTruthy(xarTraitDfltOf(d, stblTp))) {
				return xarTraitDefaultMethodCode(d, xarTraitDfltOf(d, stblTp), nm, ps, rt, env, stblTp, lang, kw)
			} else if alEqual(lang, "py") {
				return alCat("    def ", nm, "(self", func() any { if (alLen(ps) == 0) { return "" }; return alCat(", ", ps) }(), ")", func() any { if (rt == nil) { return "" }; return alCat(" -> ", rt) }(), ": ...\n")
			} else if alEqual(lang, "js") {
				return alCat(" * @property {(", ps, ") => ", func() any { if (rt == nil) { return "any" }; return rt }(), "} ", nm, "\n")
			} else if alEqual(lang, "ts") {
				return alCat("  ", nm, "(", ps, "): ", func() any { if (rt == nil) { return "unknown" }; return rt }(), ";\n")
			} else {
				sized := func() any { if alTruthy(xarTraitMethodNeedsSizedP(d, tyvar)) { return " where Self: Sized" }; return "" }()
				return alCat("    fn ", nm, "(", ps, ") -> ", func() any { if (rt == nil) { return "Val" }; return rt }(), sized, ";\n")
			}
		}()
		return xarPjtrMTraitMethods(alTail(ms), tyvar, env, stblTp, lang, kw, alCons(line, acc))
	}
}

// Emit a rendered expression as a void statement, a `result = ...` contract binding, or a function
// return expression.
func xarEmitRetStr(s any, mode any, lvl any, lang any) any {
	pad := xarLangIndent(lang, lvl)
	s2 := xarIndentCont(s, pad)
	if alEqual(mode, "void") {
		if alEqual(lang, "py") {
			return alCat(pad, s2, "\n")
		} else {
			return alCat(pad, s2, ";\n")
		}
	} else if alEqual(mode, "result") {
		if alEqual(lang, "py") {
			return alCat(pad, "result = ", s2, "\n")
		} else {
			return alCat(pad, "let result = ", s2, ";\n")
		}
	} else if alEqual(lang, "py") {
		return alCat(pad, "return ", s2, "\n")
	} else if alTruthy(xarStrEq2(lang, "js", "ts")) {
		return alCat(pad, "return ", s2, ";\n")
	} else {
		return alCat(pad, s2, "\n")
	}
}

// Emit an empty-body fallback (`return nil` in value modes, `pass` in Python void mode, or empty
// string in brace languages).
func xarEmitPass(mode any, lvl any, lang any) any {
	pad := xarLangIndent(lang, lvl)
	if (!(alEqual(mode, "void"))) {
		return xarEmitRetStr(xarLitNil(lang), mode, lvl, lang)
	} else if alEqual(lang, "py") {
		return alCat(pad, "pass\n")
	} else {
		return ""
	}
}

// Unwrap an Alien function type `(fn (P...) R [eff])` (ignoring `!` or `(struct ...)` wrappers) into
// `(values t param-types ret-type)`, or `(values nil nil nil)` for non-function types.
func xarUnwrapFnType(ty any) (any, any, any) {
	if (pairp(ty) && symbolp(alHead(ty))) {
		_isb, hn := xarStripBang(stringDowncase(alStr(alHead(ty))))
		args := alTail(ty)
		if (alEqual(hn, "struct") && pairp(args) && (alTail(args) == nil)) {
			return xarUnwrapFnType(alHead(args))
		} else if (alTruthy(xarStrEq2(hn, "fn", "function")) &&
			pairp(args) &&
			alTruthy(xarProperListP(alHead(args))) &&
			pairp(alTail(args)) &&
			((alTail(alTail(args)) == nil) ||
				((alTail(alTail(alTail(args))) == nil) &&
					alTruthy(xarEffSpecValidP(alHead(alTail(alTail(args)))))))) {
			return true, alHead(args), alHead(alTail(args))
		} else {
			return nil, nil, nil
		}
	} else {
		return nil, nil, nil
	}
}

// Format Rust closure parameters with explicit `: Type` annotations (`p0: T0, p1: T1`).
func xarFmtRustClosureParams(ps any, ptys any, acc any) any {
	if (ps == nil) {
		return stringJoin(reverse(acc), ", ")
	} else {
		return xarFmtRustClosureParams(
			alTail(ps),
			alTail(ptys),
			alCons(alCat(alHead(ps), ": ", alHead(ptys)), acc),
		)
	}
}

// Render a Rust `(lambda ...)` bound to a local `(fn (P...) R)` type with explicit closure parameter
// and concrete return types so omitting `: impl Fn(...)` on `let` still guides `rustc` inference.
func xarRenderRustTypedLambda(params any, rest any, fnPtys any, fnRty any, env any, stbl any) any {
	_hasRet, _rawRet, body := xarSplitDefunBody(rest)
	ps, hasRest, env2 := xarBindParams(params, env, stbl, "rust")
	kw := xarEnvKw(env)
	stblDyn := xarStblRustDyn(stbl, "rust")
	rptys := xarRenderTypeListIn(fnPtys, "rust", kw, env, stblDyn, nil)
	if ((!alTruthy(hasRest)) && (xarProperListLen(ps) == xarProperListLen(rptys))) {
		rIsFn, _rp, _rr := xarUnwrapFnType(fnRty)
		pstr := xarFmtRustClosureParams(ps, rptys, nil)
		rstr := func() any { if alTruthy(rIsFn) { return "" }; return alCat(" -> ", xarRenderTypeIn(fnRty, "rust", kw, env, stblDyn)) }()
		b1 := func() any { if (body == nil) { return []any{nil} }; return body }()
		stblB := xarStblLambdaTys(stbl, params, "rust")
		bstr := xarRenderStmts(b1, "ret", 1, env2, stblB, "rust", nil)
		return alCat("(|", pstr, "|", rstr, " {\n", bstr, "})")
	} else {
		return xarRenderLambdaExpr(params, rest, env, stbl, "rust")
	}
}

// True when rendered type-parameter name `tv` appears in any trait's bounded-parameter list in `bm`.
func xarBoundsHasTvLoop(ks []string, bm any, tv string) bool {
	if (ks == nil) {
		return nil
	} else if alTruthy(xarStrInListP(tv, alGet(bm, alHead(ks)))) {
		return true
	} else {
		return xarBoundsHasTvLoop(alTail(ks), bm, tv)
	}
}

// True when `rhs` is a bare symbol bound to an enclosing Rust type parameter carrying a trait
// bound (and therefore `+ Clone`), so aliasing it in `let` clones instead of moving.
func xarRustRhsBoundedVarP(rhs any, stbl any) bool {
	if ((!(stbl == nil)) &&
		alHas(stbl, "__cur_bounds") &&
		symbolp(rhs) &&
		(!(rhs == nil)) &&
		(!(alEq(rhs, true)))) {
		aty := xarInferArgTy(rhs, stbl)
		tpset := xarEffTpset(nil, stbl)
		bm := alGet(stbl, "__cur_bounds")
		return (symbolp(aty) &&
			(!(tpset == nil)) &&
			(!(bm == nil)) &&
			alTruthy(func() any {
				_isb, nm := xarStripBang(stringDowncase(alStr(aty)))
				tv := alGet(tpset, nm)
				return alAnd((!(tv == nil)), func() any { return xarBoundsHasTvLoop(mapKeys(bm), bm, tv) })
			}()))
	} else {
		panic("non-exhaustive")
	}
}

// Render a `let`/`let*`/`par-let` RHS expression, propagating Rust `(fn ...)` binding types onto
// direct `(lambda ...)` initializers when the local `: impl Fn(...)` annotation is elided, and
// cloning bare bounded-type-parameter aliases in Rust so the source variable stays usable.
func xarRenderLetRhs(rhs any, hasTy any, ty any, env any, stbl any, lang any) any {
	if (alTruthy(hasTy) &&
		alEqual(lang, "rust") &&
		pairp(rhs) &&
		symbolp(alHead(rhs)) &&
		alEqual(alStr(alHead(rhs)), "lambda") &&
		pairp(alTail(rhs))) {
		isFn, ptys, rty := xarUnwrapFnType(ty)
		if alTruthy(isFn) {
			return xarRenderRustTypedLambda(alHead(alTail(rhs)), alTail(alTail(rhs)), ptys, rty, env, stbl)
		} else {
			return xarRenderExpr(rhs, env, stbl, lang)
		}
	} else if (alEqual(lang, "rust") && alTruthy(xarRustRhsBoundedVarP(rhs, stbl))) {
		return alCat(xarRenderExpr(rhs, env, stbl, lang), ".clone()")
	} else {
		return xarRenderExpr(rhs, env, stbl, lang)
	}
}

// Render a local `let`/`let*`/`par-let` type annotation, omitting top-level Rust `impl Fn(...)`
// types that `rustc` rejects with E0562 while preserving concrete and container types.
func xarRenderLetType(ty any, lang any, kw any, env any, stbl any) any {
	ts := xarRenderTypeIn(ty, lang, kw, env, stbl)
	if (alEqual(lang, "rust") && (alLen(ts) >= 5) && alEqual(alSub(ts, 0, 5), "impl ")) {
		return nil
	} else {
		return ts
	}
}

// Flatten `let` bindings into statements (parallel evaluation on outer-env!)
func xarLetPrepLoop(bnds any, outerEnv any, env any, stbl any, lang any, dedup any, accBnds any) (any, any) {
	if (bnds == nil) {
		return reverse(accBnds), env
	} else {
		b := alHead(bnds)
		lhs := func() any { if pairp(b) { return alHead(b) }; return b }()
		rhs := func() any { if (pairp(b) && pairp(alTail(b))) { return alHead(alTail(b)) }; return nil }()
		sym, hasTy, ty := xarSplitLetLhs(lhs)
		rstr := xarRenderLetRhs(rhs, hasTy, ty, outerEnv, stbl, lang)
		nm, env2 := xarEnvAllocWild(sym, env, lang, dedup)
		tyS := func() any { if alTruthy(hasTy) { return xarRenderLetType(ty, lang, xarEnvKw(env), outerEnv, stbl) }; return nil }()
		isU := alAnd(hasTy, func() any { return xarTyIsUniqueP(ty) })
		return xarLetPrepLoop(
			alTail(bnds),
			outerEnv,
			env2,
			stbl,
			lang,
			dedup,
			alCons([]any{nm, rstr, tyS, isU}, accBnds),
		)
	}
}

// Format a single local binding line with optional gradual type annotation and `!unique` trailing
// comment.
func xarEmitLetLine(nm any, rstr any, tyS any, isU any, pad any, lang any) any {
	r2 := xarIndentCont(rstr, pad)
	tann := func() any { if (tyS == nil) { return "" }; return alCat(": ", tyS) }()
	ucmt := func() any { if alTruthy(isU) { return func() any { if alEqual(lang, "py") { return "  # !unique" }; return " // !unique" }() }; return "" }()
	if alEqual(lang, "py") {
		return alCat(pad, nm, tann, " = ", r2, ucmt, "\n")
	} else if alEqual(lang, "js") {
		return alCat(pad, "const ", nm, " = ", r2, ";", ucmt, "\n")
	} else if alEqual(lang, "ts") {
		return alCat(pad, "const ", nm, tann, " = ", r2, ";", ucmt, "\n")
	} else {
		return alCat(pad, "let ", nm, tann, " = ", r2, ";", ucmt, "\n")
	}
}

// Render a prepared list of parallel `let` bindings into indented target-language declaration
// statements.
func xarEmitLetBnds(pbnds any, lvl any, lang any, acc any) any {
	if (pbnds == nil) {
		return bytesConcat(reverse(acc))
	} else {
		b := alHead(pbnds)
		nm := alAt(b, 0)
		rstr := alAt(b, 1)
		tyS := alAt(b, 2)
		isU := alVecGetOr(b, 3, nil)
		pad := xarLangIndent(lang, lvl)
		line := xarEmitLetLine(nm, rstr, tyS, isU, pad, lang)
		return xarEmitLetBnds(alTail(pbnds), lvl, lang, alCons(line, acc))
	}
}

// Flatten `let*` bindings sequentially (tail-recursive!)
func xarLetstarEmitLoop(bnds any, lvl any, env any, stbl any, lang any, acc any) (any, any) {
	if (bnds == nil) {
		return env, bytesConcat(reverse(acc))
	} else {
		b := alHead(bnds)
		lhs := func() any { if pairp(b) { return alHead(b) }; return b }()
		rhs := func() any { if (pairp(b) && pairp(alTail(b))) { return alHead(alTail(b)) }; return nil }()
		sym, hasTy, ty := xarSplitLetLhs(lhs)
		rstr := xarRenderLetRhs(rhs, hasTy, ty, env, stbl, lang)
		tyS := func() any { if alTruthy(hasTy) { return xarRenderLetType(ty, lang, xarEnvKw(env), env, stbl) }; return nil }()
		isU := alAnd(hasTy, func() any { return xarTyIsUniqueP(ty) })
		nm, env2 := xarEnvAllocWild(sym, env, lang, true)
		pad := xarLangIndent(lang, lvl)
		line := xarEmitLetLine(nm, rstr, tyS, isU, pad, lang)
		stbl2 := xarStblLetTys(stbl, []any{b}, nil, lang)
		return xarLetstarEmitLoop(alTail(bnds), lvl, env2, stbl2, lang, alCons(line, acc))
	}
}

// Replace nil entries in a list of optional type strings with a target fallback (e.g. `unknown` in TS, `_` in Rust).
func xarFillDefaultTys(tys any, dflt any, acc any) any {
	if (tys == nil) {
		return reverse(acc)
	} else {
		return xarFillDefaultTys(
			alTail(tys),
			dflt,
			alCons(func() any { if (alHead(tys) == nil) { return dflt }; return alHead(tys) }(), acc),
		)
	}
}

// Allocate fresh lexical binder names and optional rendered types for each target variable of an `mv-let`/`bind` destructuring.
func xarMvletBindLoop(vars any, env any, stbl any, lang any, accN any, accT any) (any, any, any) {
	if (vars == nil) {
		return reverse(accN), reverse(accT), env
	} else {
		sym, hasTy, ty := xarSplitLetLhs(alHead(vars))
		nm, env2 := xarEnvAllocWild(sym, env, lang, true)
		tyS := func() any { if alTruthy(hasTy) { return xarRenderLetType(ty, lang, xarEnvKw(env), env, stbl) }; return nil }()
		return xarMvletBindLoop(alTail(vars), env2, stbl, lang, alCons(nm, accN), alCons(tyS, accT))
	}
}

// Render a multiple-value `mv-let`/`bind` statement as Python tuple unpacking, JS/TS array
// destructuring, or Rust tuple destructuring, preserving optional gradual types where supported.
func xarEmitMvlet(vars any, prod any, lvl any, env any, stbl any, lang any) (any, any) {
	pstr := xarRenderExpr(prod, env, stbl, lang)
	pad := xarLangIndent(lang, lvl)
	if ((vars == nil) || (!alTruthy(xarProperListP(vars)))) {
		return env, xarEmitRetStr(pstr, "void", lvl, lang)
	} else {
		nms, tys, env2 := xarMvletBindLoop(vars, env, stbl, lang, nil, nil)
		hasTy := xarAnyNonnullP(tys)
		line := func() any {
			if alEqual(lang, "py") {
				if (alTail(nms) == nil) {
					if (!(alHead(tys) == nil)) {
						return alCat(pad, alHead(nms), ": ", alHead(tys), " = ", pstr, "\n")
					} else {
						return alCat(pad, alHead(nms), " = ", pstr, "\n")
					}
				} else {
					return alCat(pad, stringJoin(nms, ", "), " = ", pstr, "\n")
				}
			} else if alEqual(lang, "js") {
				if (alTail(nms) == nil) {
					return alCat(pad, "const ", alHead(nms), " = ", pstr, ";\n")
				} else {
					return alCat(pad, "const [", stringJoin(nms, ", "), "] = ", pstr, ";\n")
				}
			} else if alEqual(lang, "ts") {
				if (alTail(nms) == nil) {
					if (!(alHead(tys) == nil)) {
						return alCat(pad, "const ", alHead(nms), ": ", alHead(tys), " = ", pstr, ";\n")
					} else {
						return alCat(pad, "const ", alHead(nms), " = ", pstr, ";\n")
					}
				} else if alTruthy(hasTy) {
					return alCat(pad, "const [", stringJoin(nms, ", "), "]: [", stringJoin(xarFillDefaultTys(tys, "unknown", nil), ", "), "] = ", pstr, ";\n")
				} else {
					return alCat(pad, "const [", stringJoin(nms, ", "), "] = ", pstr, ";\n")
				}
			} else {
				if alTruthy(hasTy) {
					if (alTail(nms) == nil) {
						return alCat(pad, "let ", alHead(nms), ": ", alHead(tys), " = ", pstr, ";\n")
					} else {
						return alCat(pad, "let (", stringJoin(nms, ", "), "): (", stringJoin(xarFillDefaultTys(tys, "_", nil), ", "), ") = ", pstr, ";\n")
					}
				} else {
					return alCat(pad, "let (", stringJoin(nms, ", "), ") = ", pstr, ";\n")
				}
			}
		}()
		return env2, line
	}
}

// If / Cond statement renderer (with elif / else if flattening!)
// Render nested `(if c a (if c2 b d))` statements as flat `if`/`elif`/`else` (or `if`/`else
// if`/`else`) chains.
func xarRenderIfChain(tst any, thn any, els any, mode any, lvl any, env any, stbl any, lang any, isFirst any, acc any) any {
	pad := xarLangIndent(lang, lvl)
	cstr := xarRenderCond(tst, env, stbl, lang)
	hdr := xarFmtIfHdr(
		pad,
		func() any {
			if alTruthy(isFirst) {
				return "if"
			} else if alEqual(lang, "py") {
				return "elif"
			} else {
				return "} else if"
			}
		}(),
		cstr,
		lang,
	)
	thnS := xarRenderStmts([]any{thn}, mode, alWrap((lvl + 1)), env, stbl, lang, nil)
	acc1 := alCons(thnS, alCons(hdr, acc))
	if (pairp(els) &&
		symbolp(alHead(els)) &&
		alEq(alHead(els), alSym("if")) &&
		(xarProperListLen(alTail(els)) >= 2)) {
		ea := alTail(els)
		et := alHead(ea)
		eth := alHead(alTail(ea))
		eel := func() any { if pairp(alTail(alTail(ea))) { return alHead(alTail(alTail(ea))) }; return nil }()
		return xarRenderIfChain(et, eth, eel, mode, lvl, env, stbl, lang, nil, acc1)
	} else if ((els == nil) && alEqual(mode, "void")) {
		if alEqual(lang, "py") {
			return bytesConcat(reverse(acc1))
		} else {
			return bytesConcat(reverse(alCons(alCat(pad, "}\n"), acc1)))
		}
	} else {
		ehdr := func() any { if alEqual(lang, "py") { return alCat(pad, "else:\n") }; return alCat(pad, "} else {\n") }()
		elsS := xarRenderStmts([]any{els}, mode, alWrap((lvl + 1)), env, stbl, lang, nil)
		acc2 := alCons(elsS, alCons(ehdr, acc1))
		if alEqual(lang, "py") {
			return bytesConcat(reverse(acc2))
		} else {
			return bytesConcat(reverse(alCons(alCat(pad, "}\n"), acc2)))
		}
	}
}

// Lower a statement-position `(cond ...)` into a flat `if`/`elif`/`else` chain, treating `(t ...)` as
// the final `else` branch.
func xarRenderCondChain(clauses any, mode any, lvl any, env any, stbl any, lang any, isFirst any, acc any) any {
	if (clauses == nil) {
		if (!(alEqual(mode, "void"))) {
			pad := xarLangIndent(lang, lvl)
			retS := xarEmitRetStr(xarLitNil(lang), mode, alWrap((lvl + 1)), lang)
			tail := func() any {
				if alEqual(lang, "py") {
					if alTruthy(isFirst) {
						return xarEmitRetStr(xarLitNil(lang), mode, lvl, lang)
					} else {
						return alCat(pad, "else:\n", retS)
					}
				} else {
					if alTruthy(isFirst) {
						return xarEmitRetStr(xarLitNil(lang), mode, lvl, lang)
					} else {
						return alCat(pad, "} else {\n", retS, pad, "}\n")
					}
				}
			}()
			return bytesConcat(reverse(alCons(tail, acc)))
		} else if (alTruthy(isFirst) || alEqual(lang, "py")) {
			return bytesConcat(reverse(acc))
		} else {
			return bytesConcat(reverse(alCons(alCat(xarLangIndent(lang, lvl), "}\n"), acc)))
		}
	} else {
		cl := alHead(clauses)
		rem := alTail(clauses)
		if (!pairp(cl)) {
			return xarRenderCondChain(rem, mode, lvl, env, stbl, lang, isFirst, acc)
		} else {
			tst := alHead(cl)
			body := func() any { if (alTail(cl) == nil) { return []any{tst} }; return alTail(cl) }()
			isElse := ((alEq(tst, true) && (alGet(xarEnvRmap(env), "t") == nil)) ||
				(pairp(tst) && alEq(alHead(tst), alSym("quote")) && alEq(alHead(alTail(tst)), true)))
			pad := xarLangIndent(lang, lvl)
			if alTruthy(isElse) {
				if alTruthy(isFirst) {
					b0 := xarRenderStmts(body, mode, lvl, env, stbl, lang, nil)
					return bytesConcat(reverse(alCons(b0, acc)))
				} else {
					hdr := func() any { if alEqual(lang, "py") { return alCat(pad, "else:\n") }; return alCat(pad, "} else {\n") }()
					bstr := xarRenderStmts(body, mode, alWrap((lvl + 1)), env, stbl, lang, nil)
					acc2 := alCons(bstr, alCons(hdr, acc))
					if alEqual(lang, "py") {
						return bytesConcat(reverse(acc2))
					} else {
						return bytesConcat(reverse(alCons(alCat(pad, "}\n"), acc2)))
					}
				}
			} else {
				cstr := xarRenderCond(tst, env, stbl, lang)
				hdr := xarFmtIfHdr(
					pad,
					func() any {
						if alTruthy(isFirst) {
							return "if"
						} else if alEqual(lang, "py") {
							return "elif"
						} else {
							return "} else if"
						}
					}(),
					cstr,
					lang,
				)
				bstr := xarRenderStmts(body, mode, alWrap((lvl + 1)), env, stbl, lang, nil)
				return xarRenderCondChain(rem, mode, lvl, env, stbl, lang, nil, alCons(bstr, alCons(hdr, acc)))
			}
		}
	}
}

// `case` statement helpers
// Check whether a `case` key is a literal (`nil`, `t`, integer, finite f64, or string) directly
// expressible in Python/Rust native `match`.
func xarPyLitKeyP(k any) any {
	return alOr(
		(k == nil),
		func() any {
			return alOr(
				alEq(k, true),
				func() any {
					return alOr(numberp(k), func() any { return alOr(xarFiniteF64P(k), func() any { return stringp(k) }) })
				},
			)
		},
	)
}

// Check whether every key in a multi-key `case` clause is a native-matchable literal.
func xarPyLitKeysP(ks any) any {
	if (ks == nil) {
		return true
	} else if (pairp(ks) && alTruthy(xarPyLitKeyP(alHead(ks)))) {
		return xarPyLitKeysP(alTail(ks))
	} else {
		return nil
	}
}

// Verify that a `case` form can emit native Python/Rust `match` (all literal keys, non-empty key
// lists, default only in last position).
func xarPyCaseMatchOkP(clauses any) any {
	if (clauses == nil) {
		return true
	} else {
		cl := alHead(clauses)
		if (!pairp(cl)) {
			return nil
		} else {
			kpat := alHead(cl)
			if alTruthy(xarCaseDefaultP(kpat)) {
				return (alTail(clauses) == nil)
			} else if (kpat == nil) {
				return nil
			} else if pairp(kpat) {
				return alAnd(
					(!(kpat == nil)),
					func() any {
						return alAnd(xarPyLitKeysP(kpat), func() any { return xarPyCaseMatchOkP(alTail(clauses)) })
					},
				)
			} else {
				return alAnd(xarPyLitKeyP(kpat), func() any { return xarPyCaseMatchOkP(alTail(clauses)) })
			}
		}
	}
}

// Render a single literal `case` key into a Python `match` pattern token.
func xarPyLitPatStr(k any) any {
	if (k == nil) {
		return "None"
	} else if alEq(k, true) {
		return "True"
	} else if (numberp(k) || f64p(k)) {
		return xarNumLit(k, "py")
	} else if stringp(k) {
		return xarEscapeStr(k)
	} else {
		return "_"
	}
}

// Join multiple literal `case` keys into a Python `k1 | k2` OR-pattern.
func xarPyLitPatList(ks any, acc any) any {
	if (!pairp(ks)) {
		return stringJoin(reverse(acc), " | ")
	} else {
		return xarPyLitPatList(alTail(ks), alCons(xarPyLitPatStr(alHead(ks)), acc))
	}
}

// Emit Python 3.10+ `case` clauses for a literal-key `(case ...)`, adding a `case _: return None`
// default in value modes.
func xarRenderPyCaseMatch(clauses any, mode any, lvl any, env any, stbl any, hasElse any, acc any) any {
	if (clauses == nil) {
		acc2 := func() any { if ((!alTruthy(hasElse)) && (!(alEqual(mode, "void")))) { return alCons(alCat(xarIndent(lvl), "case _:\n", xarEmitRetStr("None", mode, alWrap((lvl + 1)), "py")), acc) }; return acc }()
		return bytesConcat(reverse(acc2))
	} else {
		cl := alHead(clauses)
		rem := alTail(clauses)
		if (!pairp(cl)) {
			return xarRenderPyCaseMatch(rem, mode, lvl, env, stbl, hasElse, acc)
		} else {
			kpat := alHead(cl)
			body := func() any { if (alTail(cl) == nil) { return []any{nil} }; return alTail(cl) }()
			isElse := xarCaseDefaultP(kpat)
			pstr := func() any { if alTruthy(isElse) { return "_" }; return xarPyLitPatList(xarCaseKeys(kpat), nil) }()
			hdr := alCat(xarIndent(lvl), "case ", pstr, ":\n")
			bstr := xarRenderStmts(body, mode, alWrap((lvl + 1)), env, stbl, "py", nil)
			return xarRenderPyCaseMatch(
				rem,
				mode,
				lvl,
				env,
				stbl,
				alOr(hasElse, func() any { return isElse }),
				alCons(bstr, alCons(hdr, acc)),
			)
		}
	}
}

// Lower `(case ...)` into an `if`/`elif`/`else` chain when keys include symbols, empty key lists, or
// a non-final default clause.
func xarRenderCaseIf(kvar any, clauses any, mode any, lvl any, env any, stbl any, lang any, first any, acc any) any {
	if (clauses == nil) {
		if (!(alEqual(mode, "void"))) {
			pad := xarLangIndent(lang, lvl)
			if alEqual(lang, "py") {
				tail := func() any { if alTruthy(first) { return xarEmitRetStr("None", mode, lvl, lang) }; return alCat(pad, "else:\n", xarEmitRetStr("None", mode, alWrap((lvl + 1)), lang)) }()
				return bytesConcat(reverse(alCons(tail, acc)))
			} else {
				tail := func() any { if alTruthy(first) { return xarEmitRetStr(xarLitNil(lang), mode, lvl, lang) }; return alCat(pad, "} else {\n", xarEmitRetStr(xarLitNil(lang), mode, alWrap((lvl + 1)), lang), pad, "}\n") }()
				return bytesConcat(reverse(alCons(tail, acc)))
			}
		} else if (alTruthy(first) || alEqual(lang, "py")) {
			return bytesConcat(reverse(acc))
		} else {
			return bytesConcat(reverse(alCons(alCat(xarLangIndent(lang, lvl), "}\n"), acc)))
		}
	} else {
		cl := alHead(clauses)
		rem := alTail(clauses)
		if (!pairp(cl)) {
			return xarRenderCaseIf(kvar, rem, mode, lvl, env, stbl, lang, first, acc)
		} else {
			kpat := alHead(cl)
			body := func() any { if (alTail(cl) == nil) { return []any{nil} }; return alTail(cl) }()
			isElse := xarCaseDefaultP(kpat)
			pad := xarLangIndent(lang, lvl)
			if alTruthy(isElse) {
				if alTruthy(first) {
					b0 := xarRenderStmts(body, mode, lvl, env, stbl, lang, nil)
					return bytesConcat(reverse(alCons(b0, acc)))
				} else {
					hdr := func() any { if alEqual(lang, "py") { return alCat(pad, "else:\n") }; return alCat(pad, "} else {\n") }()
					bstr := xarRenderStmts(body, mode, alWrap((lvl + 1)), env, stbl, lang, nil)
					acc2 := alCons(bstr, alCons(hdr, acc))
					if alEqual(lang, "py") {
						return bytesConcat(reverse(acc2))
					} else {
						return bytesConcat(reverse(alCons(alCat(pad, "}\n"), acc2)))
					}
				}
			} else {
				keys := xarCaseKeys(kpat)
				eqOp := func() any { if alTruthy(xarStrEq2(lang, "js", "ts")) { return " === " }; return " == " }()
				orOp := func() any { if alEqual(lang, "py") { return " or " }; return " || " }()
				condS := func() any { if (keys == nil) { return xarLitFalse(lang) }; return xarCaseIfCond(kvar, keys, eqOp, orOp, lang, nil) }()
				hdr := func() any {
					if alEqual(lang, "py") {
						return alCat(pad, func() any { if alTruthy(first) { return "if " }; return "elif " }(), condS, ":\n")
					} else if alTruthy(xarStrEq2(lang, "js", "ts")) {
						return alCat(pad, func() any { if alTruthy(first) { return "if (" }; return "} else if (" }(), condS, ") {\n")
					} else {
						return alCat(pad, func() any { if alTruthy(first) { return "if " }; return "} else if " }(), condS, " {\n")
					}
				}()
				bstr := xarRenderStmts(body, mode, alWrap((lvl + 1)), env, stbl, lang, nil)
				return xarRenderCaseIf(kvar, rem, mode, lvl, env, stbl, lang, nil, alCons(bstr, alCons(hdr, acc)))
			}
		}
	}
}

// Build a disjunction of equality checks (`k == key1 or k == key2`) for a `case`-as-`if` clause.
func xarCaseIfCond(kvar any, keys any, eqOp any, orOp any, lang any, acc any) any {
	if (!pairp(keys)) {
		return stringJoin(reverse(acc), orOp)
	} else {
		chk := func() any { if alEqual(lang, "py") { return alCat("al_equal(", kvar, ", ", xarRenderQuote(alHead(keys), lang), ")") }; return alCat(kvar, eqOp, xarRenderQuote(alHead(keys), lang)) }()
		return xarCaseIfCond(kvar, alTail(keys), eqOp, orOp, lang, alCons(chk, acc))
	}
}

// Emit stacked JS/TS `case <quoted-key>:` labels for a multi-key `case` branch.
func xarJsSwitchLabels(keys any, pad any, lang any, acc any) any {
	if (!pairp(keys)) {
		return bytesConcat(reverse(acc))
	} else {
		return xarJsSwitchLabels(
			alTail(keys),
			pad,
			lang,
			alCons(alCat(pad, "case ", xarRenderQuote(alHead(keys), lang), ":\n"), acc),
		)
	}
}

// Emit JS/TS `switch` cases, dropping unreachable clauses after `else`/`t` so JS `default:` semantics
// match Alien's ordered dispatch.
func xarRenderJsSwitch(clauses any, mode any, lvl any, env any, stbl any, lang any, hasDef any, acc any) any {
	if (clauses == nil) {
		acc2 := func() any { if ((!alTruthy(hasDef)) && alEqual(mode, "ret")) { return alCons(alCat(xarLangIndent(lang, lvl), "default: {\n", xarLangIndent(lang, alWrap((lvl + 1))), "return null;\n", xarLangIndent(lang, lvl), "}\n"), acc) }; return acc }()
		return bytesConcat(reverse(acc2))
	} else {
		cl := alHead(clauses)
		rem := alTail(clauses)
		if (!pairp(cl)) {
			return xarRenderJsSwitch(rem, mode, lvl, env, stbl, lang, hasDef, acc)
		} else {
			kpat := alHead(cl)
			body := func() any { if (alTail(cl) == nil) { return []any{nil} }; return alTail(cl) }()
			isElse := xarCaseDefaultP(kpat)
			pad := xarLangIndent(lang, lvl)
			keys := func() any { if alTruthy(isElse) { return nil }; return xarCaseKeys(kpat) }()
			if ((!alTruthy(isElse)) && (keys == nil)) {
				return xarRenderJsSwitch(rem, mode, lvl, env, stbl, lang, hasDef, acc)
			} else if (alTruthy(isElse) && alTruthy(hasDef)) {
				return xarRenderJsSwitch(nil, mode, lvl, env, stbl, lang, hasDef, acc)
			} else {
				lbls := func() any { if alTruthy(isElse) { return alCat(pad, "default:\n") }; return xarJsSwitchLabels(keys, pad, lang, nil) }()
				open := alCat(pad, "{\n")
				bstr := xarRenderStmts(body, mode, alWrap((lvl + 1)), env, stbl, lang, nil)
				brk := func() any { if (alEqual(mode, "void") && (!alTruthy(isElse))) { return alCat(xarLangIndent(lang, alWrap((lvl + 1))), "break;\n") }; return "" }()
				cls := alCat(pad, "}\n")
				return xarRenderJsSwitch(
					func() any { if alTruthy(isElse) { return nil }; return rem }(),
					mode,
					lvl,
					env,
					stbl,
					lang,
					alOr(hasDef, func() any { return isElse }),
					alCons(cls, alCons(brk, alCons(bstr, alCons(open, alCons(lbls, acc))))),
				)
			}
		}
	}
}

// Python PEP 634 `case 0:` / `case 1:` matches bool (`False`/`True`) and floats (`0.0`/`1.0`),
// so only use Python `match` for `case` when no numeric literal keys are present; otherwise use al_equal if-chain.
func xarPyCaseNoNumKeyP(k any) any {
	return ((k == nil) || alEq(k, true) || stringp(k))
}

func xarPyCaseNoNumKeysP(ks any) any {
	if (ks == nil) {
		return true
	} else if (pairp(ks) && alTruthy(xarPyCaseNoNumKeyP(alHead(ks)))) {
		return xarPyCaseNoNumKeysP(alTail(ks))
	} else {
		return nil
	}
}

func xarPyCaseMatchSafeP(clauses any) any {
	if (clauses == nil) {
		return true
	} else {
		cl := alHead(clauses)
		if (!pairp(cl)) {
			return nil
		} else {
			kpat := alHead(cl)
			if alTruthy(xarCaseDefaultP(kpat)) {
				return (alTail(clauses) == nil)
			} else if (kpat == nil) {
				return nil
			} else if pairp(kpat) {
				return alAnd(xarPyCaseNoNumKeysP(kpat), func() any { return xarPyCaseMatchSafeP(alTail(clauses)) })
			} else {
				return alAnd(xarPyCaseNoNumKeyP(kpat), func() any { return xarPyCaseMatchSafeP(alTail(clauses)) })
			}
		}
	}
}

// Dispatch statement-position `(case ...)` to native Python/Rust `match`, JS/TS `switch`, or an
// `if`/`elif` fallback.
func xarRenderCaseStmt(key any, clauses any, mode any, lvl any, env any, stbl any, lang any) any {
	kstr := xarRenderExpr(key, env, stbl, lang)
	pad := xarLangIndent(lang, lvl)
	if alEqual(lang, "py") {
		if alTruthy(xarPyCaseMatchSafeP(clauses)) {
			return alCat(pad, "match ", kstr, ":\n", xarRenderPyCaseMatch(clauses, mode, alWrap((lvl + 1)), env, stbl, nil, nil))
		} else {
			kv, env2 := xarEnvAlloc(alSym("__xar_case_k"), env, "py", true)
			return alCat(pad, kv, " = ", kstr, "\n", xarRenderCaseIf(kv, clauses, mode, lvl, env2, stbl, "py", true, nil))
		}
	} else if alTruthy(xarStrEq2(lang, "js", "ts")) {
		return alCat(pad, "switch (", kstr, ") {\n", xarRenderJsSwitch(clauses, mode, alWrap((lvl + 1)), env, stbl, lang, nil, nil), pad, "}\n")
	} else {
		if alTruthy(xarPyCaseMatchOkP(clauses)) {
			return alCat(pad, "match ", kstr, " {\n", xarRenderRustCaseMatch(clauses, mode, alWrap((lvl + 1)), env, stbl, nil, nil), pad, "}\n")
		} else {
			kv, env2 := xarEnvAlloc(alSym("__xar_case_k"), env, "rust", true)
			return alCat(pad, "let ", kv, " = ", kstr, ";\n", xarRenderCaseIf(kv, clauses, mode, lvl, env2, stbl, "rust", true, nil))
		}
	}
}

// Render a single literal `case` key into a Rust `match` pattern token.
func xarRustLitPatStr(k any) any {
	if (k == nil) {
		return "None"
	} else if alEq(k, true) {
		return "true"
	} else if (numberp(k) || f64p(k)) {
		return xarNumLit(k, "rust")
	} else if stringp(k) {
		return xarEscapeStr(k)
	} else {
		return "_"
	}
}

// Join multiple literal `case` keys into a Rust `k1 | k2` pattern.
func xarRustLitPatList(ks any, acc any) any {
	if (!pairp(ks)) {
		return stringJoin(reverse(acc), " | ")
	} else {
		return xarRustLitPatList(alTail(ks), alCons(xarRustLitPatStr(alHead(ks)), acc))
	}
}

// Emit Rust `match` arms for a literal-key `(case ...)`, appending an exhaustive `_ =>` arm when no
// default clause exists.
func xarRenderRustCaseMatch(clauses any, mode any, lvl any, env any, stbl any, hasElse any, acc any) any {
	if (clauses == nil) {
		acc2 := func() any { if (!alTruthy(hasElse)) { return alCons(alCat(xarIndent(lvl), "_ => ", func() any { if alEqual(mode, "ret") { return "None,\n" }; return "{},\n" }()), acc) }; return acc }()
		return bytesConcat(reverse(acc2))
	} else {
		cl := alHead(clauses)
		rem := alTail(clauses)
		if (!pairp(cl)) {
			return xarRenderRustCaseMatch(rem, mode, lvl, env, stbl, hasElse, acc)
		} else {
			kpat := alHead(cl)
			body := func() any { if (alTail(cl) == nil) { return []any{nil} }; return alTail(cl) }()
			isElse := xarCaseDefaultP(kpat)
			pstr := func() any { if alTruthy(isElse) { return "_" }; return xarRustLitPatList(xarCaseKeys(kpat), nil) }()
			pad := xarIndent(lvl)
			hdr := alCat(pad, pstr, " => {\n")
			bstr := xarRenderStmts(body, mode, alWrap((lvl + 1)), env, stbl, "rust", nil)
			cls := alCat(pad, "}\n")
			return xarRenderRustCaseMatch(
				rem,
				mode,
				lvl,
				env,
				stbl,
				alOr(hasElse, func() any { return isElse }),
				alCons(cls, alCons(bstr, alCons(hdr, acc))),
			)
		}
	}
}

// Render `match` clauses against an already-bound scrutinee variable, choosing native `match` or
// `if`-chain per target.
func xarRenderMatchClausesOnVar(mv any, clauses any, mode any, lvl any, env2 any, stbl any, lang any, isAdt any) any {
	if alEqual(lang, "py") {
		if alTruthy(xarPyMatchAllOkInP(clauses, env2, stbl)) {
			return alCat(xarLangIndent(lang, lvl), "match ", mv, ":\n", xarRenderPyMatchClauses(clauses, mode, alWrap((lvl + 1)), env2, stbl, isAdt, nil))
		} else {
			return xarRenderIfMatchClauses(mv, clauses, mode, lvl, env2, stbl, "py", true, isAdt, nil)
		}
	} else if alTruthy(xarStrEq2(lang, "js", "ts")) {
		return xarRenderIfMatchClauses(mv, clauses, mode, lvl, env2, stbl, lang, true, isAdt, nil)
	} else if alTruthy(xarRustMatchAllOkInP(clauses, env2, stbl)) {
		return alCat(xarLangIndent(lang, lvl), "match ", mv, " {\n", xarRenderRustMatchClauses(clauses, mode, alWrap((lvl + 1)), env2, stbl, isAdt, nil, nil), xarLangIndent(lang, lvl), "}\n")
	} else {
		return xarRenderIfMatchClauses(mv, clauses, mode, lvl, env2, stbl, "rust", true, isAdt, nil)
	}
}

// Evaluate a `match` scrutinee once and dispatch its clauses to Python `match`, Rust `match`, or a
// JS/TS/fallback `if`-chain.
func xarRenderMatchStmt(scrut any, clauses any, mode any, lvl any, env any, stbl any, lang any) any {
	sstr := xarRenderExpr(scrut, env, stbl, lang)
	pad := xarLangIndent(lang, lvl)
	isAdt := xarMatchAdtInP(clauses, env, stbl)
	if alEqual(lang, "py") {
		if alTruthy(xarPyMatchAllOkInP(clauses, env, stbl)) {
			return alCat(pad, "match ", sstr, ":\n", xarRenderPyMatchClauses(clauses, mode, alWrap((lvl + 1)), env, stbl, isAdt, nil))
		} else {
			mv, env2 := xarEnvAlloc(alSym("__xar_m"), env, "py", true)
			return alCat(pad, mv, " = ", sstr, "\n", xarRenderIfMatchClauses(mv, clauses, mode, lvl, env2, stbl, "py", true, isAdt, nil))
		}
	} else if alTruthy(xarStrEq2(lang, "js", "ts")) {
		mv, env2 := xarEnvAlloc(alSym("__xar_m"), env, lang, true)
		return alCat(pad, "const ", mv, " = ", sstr, ";\n", xarRenderIfMatchClauses(mv, clauses, mode, lvl, env2, stbl, lang, true, isAdt, nil))
	} else if alTruthy(xarRustMatchAllOkInP(clauses, env, stbl)) {
		stblM := func() any { if ((!(stbl == nil)) && (alHas(stbl, "__cur_bounds") || alHas(stbl, "__has_traits"))) { return alPut(stbl, "__cur_match_scrut_ty", xarInferArgTy(scrut, stbl)) }; return stbl }()
		return alCat(pad, "match ", sstr, " {\n", xarRenderRustMatchClauses(clauses, mode, alWrap((lvl + 1)), env, stblM, isAdt, nil, nil), pad, "}\n")
	} else {
		mv, env2 := xarEnvAlloc(alSym("__xar_m"), env, "rust", true)
		stblM := func() any { if ((!(stbl == nil)) && (alHas(stbl, "__cur_bounds") || alHas(stbl, "__has_traits"))) { return alPut(stbl, "__cur_match_scrut_ty", xarInferArgTy(scrut, stbl)) }; return stbl }()
		return alCat(pad, "let ", mv, " = ", sstr, ";\n", xarRenderIfMatchClauses(mv, clauses, mode, lvl, env2, stblM, "rust", true, isAdt, nil))
	}
}

// Render an actor `(recv-match ...)` statement using `recv()` or `recv_timeout(...)` with optional
// `:after` timeout handling.
func xarRenderRecvMatchStmt(clauses any, mode any, lvl any, env any, stbl any, lang any) any {
	pcls, hasAfter, toE, abody := xarSplitRecvClauses(clauses, nil)
	pad := xarLangIndent(lang, lvl)
	isAdt := xarMatchAdtInP(pcls, env, stbl)
	stblR := func() any { if alEqual(lang, "rust") { return xarStblClearMatchScrut(stbl) }; return stbl }()
	if (!alTruthy(hasAfter)) {
		mv, env2 := xarEnvAlloc(alSym("__xar_msg"), env, lang, true)
		if alEqual(lang, "py") {
			return alCat(pad, mv, " = recv()  # recv-match\n", func() any { if (pcls == nil) { return xarEmitPass(mode, lvl, lang) }; return xarRenderMatchClausesOnVar(mv, pcls, mode, lvl, env2, stbl, lang, isAdt) }())
		} else if alTruthy(xarStrEq2(lang, "js", "ts")) {
			return alCat(pad, "const ", mv, " = recv(); // recv-match\n", func() any { if (pcls == nil) { return xarEmitPass(mode, lvl, lang) }; return xarRenderMatchClausesOnVar(mv, pcls, mode, lvl, env2, stbl, lang, isAdt) }())
		} else {
			return alCat(pad, "let ", mv, " = recv(); // recv-match\n", func() any { if (pcls == nil) { return xarEmitPass(mode, lvl, lang) }; return xarRenderMatchClausesOnVar(mv, pcls, mode, lvl, env2, stblR, lang, isAdt) }())
		}
	} else {
		msgv, env1 := xarEnvAlloc(alSym("__xar_msg"), env, lang, true)
		mv, env2 := xarEnvAlloc(alSym("__xar_m"), env1, lang, true)
		tstr := xarRenderExpr(toE, env, stbl, lang)
		pad1 := xarLangIndent(lang, alWrap((lvl + 1)))
		astr := xarRenderStmts(abody, mode, alWrap((lvl + 1)), env1, stbl, lang, nil)
		mstr := func() any { if (pcls == nil) { return xarEmitPass(mode, alWrap((lvl + 1)), lang) }; return xarRenderMatchClausesOnVar(mv, pcls, mode, alWrap((lvl + 1)), env2, stblR, lang, isAdt) }()
		if alEqual(lang, "py") {
			return alCat(pad, msgv, " = recv_timeout(", tstr, ")  # recv-match\n", pad, "if ", msgv, " is None:\n", astr, pad, "else:\n", func() any { if (pcls == nil) { return "" }; return alCat(pad1, mv, " = ", msgv, "[1]\n") }(), mstr)
		} else if alTruthy(xarStrEq2(lang, "js", "ts")) {
			return alCat(pad, "const ", msgv, " = recvTimeout(", tstr, "); // recv-match\n", pad, "if (", msgv, " === null) {\n", astr, pad, "} else {\n", func() any { if (pcls == nil) { return "" }; return alCat(pad1, "const ", mv, " = ", msgv, "[1];\n") }(), mstr, pad, "}\n")
		} else {
			astr2 := xarRenderStmts(abody, mode, alWrap((lvl + 2)), env1, stbl, "rust", nil)
			mstr2 := func() any { if (pcls == nil) { return xarEmitPass(mode, alWrap((lvl + 2)), lang) }; return xarRenderMatchClausesOnVar(mv, pcls, mode, alWrap((lvl + 2)), env2, stblR, "rust", isAdt) }()
			pad2 := xarLangIndent(lang, alWrap((lvl + 2)))
			return alCat(pad, "let ", msgv, " = recv_timeout(", tstr, "); // recv-match\n", pad, "match ", msgv, " {\n", pad1, "None => {\n", astr2, pad1, "}\n", pad1, "Some(", mv, ") => {\n", func() any { if (pcls == nil) { return pad2 }; return "" }(), mstr2, pad1, "}\n", pad, "}\n")
		}
	}
}

// Return true if any statement in a sequence emits block-level local declarations.
func xarStmtsAnyNeedBlockP(xs any, wrapArena any) any {
	if (!pairp(xs)) {
		return nil
	} else if alTruthy(xarStmtNeedsBlockP(alHead(xs), wrapArena)) {
		return true
	} else {
		return xarStmtsAnyNeedBlockP(alTail(xs), wrapArena)
	}
}

// Return true when a non-tail statement emits block-level local declarations that need `{ ... }`
// scoping in brace-delimited targets (JS/TS/Rust/Go) to avoid duplicate bindings across siblings.
func xarStmtNeedsBlockP(expr any, wrapArena any) any {
	if (pairp(expr) && symbolp(alHead(expr))) {
		hn := alStr(alHead(expr))
		if (alEqual(hn, "let") ||
			alEqual(hn, "par-let") ||
			alEqual(hn, "let*") ||
			alEqual(hn, "mv-let") ||
			alEqual(hn, "bind") ||
			alEqual(hn, "->>") ||
			alEqual(hn, "match") ||
			alEqual(hn, "case") ||
			alEqual(hn, "recv-match")) {
			return true
		} else if alEqual(hn, "progn") {
			return xarStmtsAnyNeedBlockP(alTail(expr), wrapArena)
		} else if (alTruthy(wrapArena) && alEqual(hn, "with-arena")) {
			return xarStmtsAnyNeedBlockP(alTail(expr), wrapArena)
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Tail-recursive statement sequence renderer!
// Flattens tail-position `let`, `let*`, `mv-let`, `progn` in O(1) stack!
func xarRenderStmts(stmts any, mode any, lvl any, env any, stbl any, lang any, acc any) any {
	if (stmts == nil) {
		return bytesConcat(reverse(alCons(xarEmitPass(mode, lvl, lang), acc)))
	} else {
		cur := alHead(stmts)
		rem := alTail(stmts)
		if pairp(rem) {
			s1 := func() any {
				if ((!(alEqual(lang, "py"))) && alTruthy(xarStmtNeedsBlockP(cur, nil))) {
					pad := xarLangIndent(lang, lvl)
					return alCat(pad, "{\n", xarRenderStmts([]any{cur}, "void", alWrap((lvl + 1)), env, stbl, lang, nil), pad, "}\n")
				} else {
					return xarRenderStmts([]any{cur}, "void", lvl, env, stbl, lang, nil)
				}
			}()
			return xarRenderStmts(rem, mode, lvl, env, stbl, lang, alCons(s1, acc))
		} else if (pairp(cur) && symbolp(alHead(cur))) {
			hn := alStr(alHead(cur))
			args := alTail(cur)
			if alEqual(hn, "progn") {
				if (args == nil) {
					return bytesConcat(reverse(alCons(xarEmitPass(mode, lvl, lang), acc)))
				} else {
					return xarRenderStmts(args, mode, lvl, env, stbl, lang, acc)
				}
			} else if alEqual(hn, "with-arena") {
				pad := xarLangIndent(lang, lvl)
				cbody := func() any { if (args == nil) { return []any{nil} }; return args }()
				if alEqual(lang, "py") {
					return bytesConcat(reverse(alCons(alCat(pad, "# with-arena\n", xarRenderStmts(cbody, mode, lvl, env, stbl, "py", nil)), acc)))
				} else if (alTruthy(xarStrEq2(lang, "js", "ts")) && (!(alEqual(mode, "result")))) {
					pad1 := xarLangIndent(lang, alWrap((lvl + 1)))
					bstr := xarRenderStmts(cbody, mode, alWrap((lvl + 1)), env, stbl, lang, nil)
					return bytesConcat(reverse(alCons(alCat(pad, "{\n", pad1, "// with-arena\n", bstr, pad, "}\n"), acc)))
				} else if alEqual(lang, "rust") {
					pad1 := xarLangIndent(lang, alWrap((lvl + 1)))
					bstr := xarRenderStmts(cbody, mode, alWrap((lvl + 1)), env, stbl, "rust", nil)
					return bytesConcat(reverse(alCons(alCat(pad, "{\n", pad1, "// with-arena\n", bstr, pad, "}\n"), acc)))
				} else {
					return bytesConcat(reverse(alCons(alCat(pad, "// with-arena\n", xarRenderStmts(cbody, mode, lvl, env, stbl, lang, nil)), acc)))
				}
			} else if (alTruthy(xarStrEq2(hn, "let", "par-let")) && pairp(args)) {
				bnds := alHead(args)
				body := func() any { if (alTail(args) == nil) { return []any{nil} }; return alTail(args) }()
				isPar := alEqual(hn, "par-let")
				pad := xarLangIndent(lang, lvl)
				if (!alTruthy(xarProperListP(bnds))) {
					return xarRenderStmts(body, mode, lvl, env, stbl, lang, acc)
				} else {
					dedup := true
					pbnds, env2 := xarLetPrepLoop(bnds, env, env, stbl, lang, dedup, nil)
					cmt := func() any { if alTruthy(isPar) { return alCat(pad, func() any { if alEqual(lang, "py") { return "# par-let\n" }; return "// par-let\n" }()) }; return "" }()
					bstr := alCat(cmt, xarEmitLetBnds(pbnds, lvl, lang, nil))
					stbl2 := xarStblLetTys(stbl, bnds, nil, lang)
					return xarRenderStmts(body, mode, lvl, env2, stbl2, lang, alCons(bstr, acc))
				}
			} else if (alEqual(hn, "let*") && pairp(args)) {
				bnds := alHead(args)
				body := func() any { if (alTail(args) == nil) { return []any{nil} }; return alTail(args) }()
				if (!alTruthy(xarProperListP(bnds))) {
					return xarRenderStmts(body, mode, lvl, env, stbl, lang, acc)
				} else {
					env2, bstr := xarLetstarEmitLoop(bnds, lvl, env, stbl, lang, nil)
					stbl2 := xarStblLetTys(stbl, bnds, true, lang)
					return xarRenderStmts(body, mode, lvl, env2, stbl2, lang, alCons(bstr, acc))
				}
			} else if (alTruthy(xarStrEq2(hn, "mv-let", "bind")) && pairp(args) && pairp(alTail(args))) {
				vars := alHead(args)
				prod := alHead(alTail(args))
				body := func() any { if (alTail(alTail(args)) == nil) { return []any{nil} }; return alTail(alTail(args)) }()
				env2, bstr := xarEmitMvlet(vars, prod, lvl, env, stbl, lang)
				stbl2 := xarStblMvletTys(stbl, vars, prod, lang)
				return xarRenderStmts(body, mode, lvl, env2, stbl2, lang, alCons(bstr, acc))
			} else if alEqual(hn, "if") {
				n := xarProperListLen(args)
				if (n < 2) {
					return bytesConcat(reverse(alCons(xarEmitPass(mode, lvl, lang), acc)))
				} else {
					tst := alHead(args)
					thn := alHead(alTail(args))
					els := func() any { if (n >= 3) { return alHead(alTail(alTail(args))) }; return nil }()
					s := xarRenderIfChain(tst, thn, els, mode, lvl, env, stbl, lang, true, nil)
					return bytesConcat(reverse(alCons(s, acc)))
				}
			} else if alEqual(hn, "cond") {
				s := xarRenderCondChain(args, mode, lvl, env, stbl, lang, true, nil)
				return bytesConcat(reverse(alCons(s, acc)))
			} else if alEqual(hn, "->>") {
				return xarRenderStmts([]any{xarDesugarThread(args, env)}, mode, lvl, env, stbl, lang, acc)
			} else if (alEqual(hn, "case") && pairp(args)) {
				s := xarRenderCaseStmt(alHead(args), alTail(args), mode, lvl, env, stbl, lang)
				return bytesConcat(reverse(alCons(s, acc)))
			} else if (alEqual(hn, "match") && pairp(args)) {
				s := xarRenderMatchStmt(alHead(args), alTail(args), mode, lvl, env, stbl, lang)
				return bytesConcat(reverse(alCons(s, acc)))
			} else if (alEqual(hn, "recv-match") && pairp(args)) {
				s := xarRenderRecvMatchStmt(args, mode, lvl, env, stbl, lang)
				return bytesConcat(reverse(alCons(s, acc)))
			} else if alEqual(hn, "error") {
				pad := xarLangIndent(lang, lvl)
				vals := xarRenderExprList(args, env, stbl, lang, nil)
				argS := func() any { if (vals == nil) { return "\"error\"" }; return stringJoin(vals, ", ") }()
				line := func() any {
					if alEqual(lang, "py") {
						return alCat(pad, "raise RuntimeError(", argS, ")\n")
					} else if alTruthy(xarStrEq2(lang, "js", "ts")) {
						return alCat(pad, "throw new Error(", argS, ");\n")
					} else {
						return alCat(pad, "panic!(\"{}\", ", alListHeadOr(vals, "\"error\""), ");\n")
					}
				}()
				return bytesConcat(reverse(alCons(line, acc)))
			} else if alEqual(hn, "catch-return") {
				pad := xarLangIndent(lang, lvl)
				cbody := func() any { if (args == nil) { return []any{nil} }; return args }()
				bstr := xarRenderStmts(cbody, mode, alWrap((lvl + 1)), env, stbl, lang, nil)
				s := func() any {
					if alEqual(lang, "py") {
						return alCat(pad, "try:\n", bstr, pad, "except ReturnVal as _rv:\n", xarIndent(alWrap((lvl + 1))), func() any {
							if alEqual(mode, "ret") {
								return "return _rv.value\n"
							} else if alEqual(mode, "result") {
								return "result = _rv.value\n"
							} else {
								return "_rv.value\n"
							}
						}())
					} else if alTruthy(xarStrEq2(lang, "js", "ts")) {
						return alCat(pad, "try {\n", bstr, pad, "} catch (_rv) {\n", xarIndent2(alWrap((lvl + 1))), func() any { if alEqual(mode, "ret") { return "return _rv;\n" }; return "void _rv;\n" }(), pad, "}\n")
					} else {
						return alCat(pad, "catch_return(|| {\n", bstr, pad, "})\n")
					}
				}()
				return bytesConcat(reverse(alCons(s, acc)))
			} else if alEqual(hn, "return-val") {
				pad := xarLangIndent(lang, lvl)
				vstr := func() any { if (args == nil) { return xarLitNil(lang) }; return xarRenderExpr(alHead(args), env, stbl, lang) }()
				line := func() any {
					if alEqual(lang, "py") {
						return alCat(pad, "raise ReturnVal(", vstr, ")\n")
					} else if alTruthy(xarStrEq2(lang, "js", "ts")) {
						return alCat(pad, "throw ", vstr, ";\n")
					} else {
						return alCat(pad, "return ", vstr, ";\n")
					}
				}()
				return bytesConcat(reverse(alCons(line, acc)))
			} else if alEqual(hn, "values") {
				vals := xarRenderExprList(args, env, stbl, lang, nil)
				vstr := func() any {
					if (xarProperListLen(vals) == 1) {
						return alHead(vals)
					} else if alTruthy(xarStrEq2(lang, "js", "ts")) {
						return alCat("[", stringJoin(vals, ", "), "]")
					} else if (xarProperListLen(vals) == 0) {
						return "()"
					} else {
						return alCat("(", stringJoin(vals, ", "), ")")
					}
				}()
				return bytesConcat(reverse(alCons(xarEmitRetStr(vstr, mode, lvl, lang), acc)))
			} else {
				estr := xarRenderExpr(cur, env, stbl, lang)
				return bytesConcat(reverse(alCons(xarEmitRetStr(estr, mode, lvl, lang), acc)))
			}
		} else {
			estr := xarRenderExpr(cur, env, stbl, lang)
			return bytesConcat(reverse(alCons(xarEmitRetStr(estr, mode, lvl, lang), acc)))
		}
	}
}

// Unwrap a typed `&rest` annotation to the per-element type every target's variadic syntax expects:
// a bare type alias is expanded first (so `(type Ids (list i64))` yields `i64`, never `Vec<Ids>`),
// `(list T)`, `(vec T)`, and `(pvec T)` yield `T`, and a bare or empty sequence annotation yields
// `any` so the element type is never wrapped in a sequence twice.
func xarRestElemTy(ty any, env any, stbl any) any {
	ety := xarExpandTyAlias(ty, env, stbl, 8)
	if (symbolp(ety) &&
		alTruthy(func() any {
			nm := stringDowncase(alStr(ety))
			return (alEqual(nm, "list") || alEqual(nm, "vec") || alEqual(nm, "vector") || alEqual(nm, "pvec"))
		}())) {
		return alSym("any")
	} else if (pairp(ety) &&
		symbolp(alHead(ety)) &&
		alTruthy(xarProperListP(ety)) &&
		alTruthy(func() any {
			hn := stringDowncase(alStr(alHead(ety)))
			return (alEqual(hn, "list") || alEqual(hn, "vec") || alEqual(hn, "pvec"))
		}())) {
		if pairp(alTail(ety)) {
			return alHead(alTail(ety))
		} else {
			return alSym("any")
		}
	} else {
		return ty
	}
}

// Bind function parameters in lexical scope while collecting rendered types, `&rest`/dotted
// variadic flags, parameter refinement predicates, and `!unique` notes.
func xarBindTypedParamsRest(ps any, isMacro any, env any, stbl any, lang any, accN any, accT any, accP any, accU any) any {
	kw := xarEnvKw(env)
	if (ps == nil) {
		return alValues(reverse(accN), reverse(accT), nil, reverse(accP), reverse(accU), env)
	} else if (pairp(ps) && symbolp(alHead(ps)) && alEqual(stringDowncase(alStr(alHead(ps))), "&rest")) {
		if pairp(alTail(ps)) {
			sym, hasTy, ty, hasPred, pred := xarSplitTypedParam(alHead(alTail(ps)))
			nm, env2 := xarEnvAllocWild(sym, env, lang, true)
			stblR := func() any { if alEqual(lang, "rust") { return xarStblRustDyn(stbl, lang) }; return stbl }()
			tys := func() any { if alTruthy(hasTy) { return xarRenderTypeIn(xarRestElemTy(ty, env, stbl), lang, kw, env, stblR) }; return nil }()
			naccP := func() any { if alTruthy(hasPred) { return alCons(pred, accP) }; return accP }()
			naccU := func() any { if (alTruthy(hasTy) && alTruthy(xarTyIsUniqueP(ty))) { return alCons(alCat(nm, ": ", alStr(ty)), accU) }; return accU }()
			return alValues(reverse(alCons(nm, accN)), reverse(alCons(tys, accT)), true, reverse(naccP), reverse(naccU), env2)
		} else {
			return alValues(reverse(accN), reverse(accT), nil, reverse(accP), reverse(accU), env)
		}
	} else if pairp(ps) {
		sym, hasTy, ty, hasPred, pred := xarSplitTypedParam(alHead(ps))
		nm, env2 := xarEnvAllocWild(sym, env, lang, true)
		tys := func() any { if alTruthy(hasTy) { return xarRenderTypeIn(ty, lang, kw, env, stbl) }; return nil }()
		naccP := func() any { if alTruthy(hasPred) { return alCons(pred, accP) }; return accP }()
		naccU := func() any { if (alTruthy(hasTy) && alTruthy(xarTyIsUniqueP(ty))) { return alCons(alCat(nm, ": ", alStr(ty)), accU) }; return accU }()
		return xarBindTypedParamsRest(
			alTail(ps),
			isMacro,
			env2,
			stbl,
			lang,
			alCons(nm, accN),
			alCons(tys, accT),
			naccP,
			naccU,
		)
	} else if symbolp(ps) {
		nm, env2 := xarEnvAllocWild(ps, env, lang, true)
		return alValues(reverse(alCons(nm, accN)), reverse(alCons(nil, accT)), isMacro, reverse(accP), reverse(accU), env2)
	} else {
		return alValues(reverse(accN), reverse(accT), nil, reverse(accP), reverse(accU), env)
	}
}

// Bind function parameters and return `(values param-names param-types has-rest new-env)` without
// refinement or uniqueness lists (non-macro).
func xarBindTypedParamsLoop(ps any, env any, stbl any, lang any, accN any, accT any) (any, any, any, any) {
	nms, tys, hasRest, _ps, _us, env2 := xarBindTypedParamsRest(ps, nil, env, stbl, lang, accN, accT, nil, nil)
	return nms, tys, hasRest, env2
}

// Bind parameter names and variadic rest flag in lexical scope, discarding type annotations (used for
// untyped lambdas).
func xarBindParams(ps any, env any, stbl any, lang any) (any, any, any) {
	nms, _tys, hasRest, env2 := xarBindTypedParamsLoop(ps, env, stbl, lang, nil, nil)
	return nms, hasRest, env2
}

// Format Python function parameters, emitting `*name` for trailing `&rest` params and `: Type` where
// annotated.
func xarFmtPyParamsEx(pnames any, ptypes any, hasRest any, acc any) any {
	if (pnames == nil) {
		return stringJoin(reverse(acc), ", ")
	} else {
		nm := alHead(pnames)
		ty := alHead(ptypes)
		pfx := func() any { if (alTruthy(hasRest) && (alTail(pnames) == nil)) { return "*" }; return "" }()
		entry := func() any { if (ty == nil) { return alCat(pfx, nm) }; return alCat(pfx, nm, ": ", ty) }()
		return xarFmtPyParamsEx(alTail(pnames), alTail(ptypes), hasRest, alCons(entry, acc))
	}
}

// Format JavaScript function parameters, emitting `...name` for a trailing `&rest` parameter.
func xarFmtJsParams(pnames any, hasRest any, acc any) any {
	if (pnames == nil) {
		return stringJoin(reverse(acc), ", ")
	} else {
		nm := alHead(pnames)
		entry := func() any { if (alTruthy(hasRest) && (alTail(pnames) == nil)) { return alCat("...", nm) }; return nm }()
		return xarFmtJsParams(alTail(pnames), hasRest, alCons(entry, acc))
	}
}

// Format TypeScript function parameters, emitting `...name: readonly T[]` for trailing `&rest` params
// and defaulting untyped params to `unknown`.
func xarFmtTsParamsEx(pnames any, ptypes any, hasRest any, acc any) any {
	if (pnames == nil) {
		return stringJoin(reverse(acc), ", ")
	} else {
		nm := alHead(pnames)
		ty := alHead(ptypes)
		et := func() any { if (ty == nil) { return "unknown" }; return ty }()
		isRest := alAnd(hasRest, func() any { return (alTail(pnames) == nil) })
		entry := func() any {
			if alTruthy(isRest) {
				arr := func() any {
					if (alTruthy(xarStrContainsP(et, "=>")) ||
						alTruthy(xarStrContainsP(et, " | ")) ||
						((alLen(et) >= 9) && alEqual(alSub(et, 0, 9), "readonly "))) {
						return alCat("readonly (", et, ")[]")
					} else {
						return alCat("readonly ", et, "[]")
					}
				}()
				return alCat("...", nm, ": ", arr)
			} else {
				return alCat(nm, ": ", et)
			}
		}()
		return xarFmtTsParamsEx(alTail(pnames), alTail(ptypes), hasRest, alCons(entry, acc))
	}
}

// Format TypeScript function parameters, defaulting untyped parameters to `unknown`.
func xarFmtTsParams(pnames any, ptypes any, acc any) any {
	return xarFmtTsParamsEx(pnames, ptypes, nil, acc)
}

// Format Rust function parameters, wrapping typed `&rest` params in `Vec<T>` and defaulting untyped
// parameters to `Val`.
func xarFmtRustParamsEx(pnames any, ptypes any, hasRest any, acc any) any {
	if (pnames == nil) {
		return stringJoin(reverse(acc), ", ")
	} else {
		nm := alHead(pnames)
		ty := alHead(ptypes)
		isRest := alAnd(hasRest, func() any { return (alTail(pnames) == nil) })
		rt := func() any {
			if (ty == nil) {
				return "Val"
			} else if alTruthy(isRest) {
				return alCat("Vec<", ty, ">")
			} else {
				return ty
			}
		}()
		return xarFmtRustParamsEx(alTail(pnames), alTail(ptypes), hasRest, alCons(alCat(nm, ": ", rt), acc))
	}
}

// Extend a function's lexical scope with `result -> result` so `(ensures ...)` postconditions
// reference the captured return value.
func xarMakeEnsEnv(env any, lang any) any {
	rmap := xarEnvRmap(env)
	used := xarEnvUsed(env)
	kw := xarEnvKw(env)
	return []any{
		alPut(rmap, "result", "result"),
		alPut(used, "result", true),
		kw,
		xarEnvCurmod(env),
		xarEnvAliases(env),
		xarEnvUnqual(env),
	}
}

// Copy key/value entries from a map into a module-context map under a given key prefix (`__al_` or
// `__uq_`).
func xarCtxAddKvLoop(m any, pfx any, ks any, acc any) any {
	if (ks == nil) {
		return acc
	} else {
		return xarCtxAddKvLoop(m, pfx, alTail(ks), alPut(acc, alCat(pfx, alHead(ks)), alGet(m, alHead(ks))))
	}
}

// Project the module, alias, and unqualified-import fields of a render environment into the flat map
// format expected by type-context lookups.
func xarEnvToModCtx(env any) any {
	if (env == nil) {
		return map[any]any{}
	} else {
		cm := xarEnvCurmod(env)
		al := xarEnvAliases(env)
		uq := xarEnvUnqual(env)
		c0 := func() any { if (cm == nil) { return map[any]any{} }; return alPut(map[any]any{}, "__curmod", cm) }()
		c1 := func() any { if (al == nil) { return c0 }; return xarCtxAddKvLoop(al, "__al_", mapKeys(al), c0) }()
		if (uq == nil) {
			return c1
		} else {
			return xarCtxAddKvLoop(uq, "__uq_", mapKeys(uq), c1)
		}
	}
}

// Register explicitly listed `:only` symbols from an `(import ...)` in the unqualified-import lookup
// map.
func xarEnvAddOnly(uq any, tm any, xs any) any {
	if (xs == nil) {
		return uq
	} else if pairp(xs) {
		return xarEnvAddOnly(
			func() any { if symbolp(alHead(xs)) { return alPut(uq, stringDowncase(alStr(alHead(xs))), tm) }; return uq }(),
			tm,
			alTail(xs),
		)
	} else {
		return uq
	}
}

// Tail-recursively map a list of lowercased member names to their defining inline module.
func xarEnvAddKeys(uq any, tm any, ks any) any {
	if (ks == nil) {
		return uq
	} else {
		return xarEnvAddKeys(alPut(uq, alHead(ks), tm), tm, alTail(ks))
	}
}

// Reserve sanitized imported identifier names in the `used` set so local variables do not collide
// with imported symbols.
func xarAddUsedIdents(ks any, lang any, kw any, used any) any {
	if (ks == nil) {
		return used
	} else {
		return xarAddUsedIdents(
			alTail(ks),
			lang,
			kw,
			alPut(used, xarSanitizeIdent(alHead(ks), lang, kw), true),
		)
	}
}

// Bind disambiguated TypeScript external `:only` imported symbols in `rmap` when hoisted aliases
// needed a `_2` suffix to avoid colliding with another external import or inline module root.
func xarTsBindOnlyRmap(onlys any, tm any, kw any, stbl any, rmap any) any {
	if (!pairp(onlys)) {
		return rmap
	} else {
		s := alHead(onlys)
		if symbolp(s) {
			raw := alStr(s)
			san := xarSanitizeIdent(raw, "ts", kw)
			chosen := func() any { if (stbl == nil) { return san }; return alMapGetOr(stbl, alCat("__ts_ext_only_", tm, ":", san), san) }()
			rm1 := func() any { if alEqual(chosen, san) { return rmap }; return alPut(rmap, raw, chosen) }()
			return xarTsBindOnlyRmap(alTail(onlys), tm, kw, stbl, rm1)
		} else {
			return xarTsBindOnlyRmap(alTail(onlys), tm, kw, stbl, rmap)
		}
	}
}

// Apply an `(import ...)` form to the lexical scope environment, updating aliases, unqualified
// imports, disambiguated TypeScript external import bindings, and reserved `used` names.
func xarEnvApplyImport(env any, f any, stbl any, lang any) any {
	if (!(pairp(alTail(f)) && symbolp(alHead(alTail(f))))) {
		return env
	} else {
		tm := stringDowncase(alStr(alHead(alTail(f))))
		hasAl, alias, hasOn, onlys := xarParseImportOpts(alTail(alTail(f)), nil, nil, nil, nil)
		apfx := func() any { if alTruthy(hasAl) { return stringDowncase(alStr(alias)) }; return tm }()
		kw := xarEnvKw(env)
		al0 := xarEnvAliases(env)
		al1a := alPut(func() any { if (al0 == nil) { return map[any]any{} }; return al0 }(), apfx, tm)
		isTsExt := (alEqual(lang, "ts") && (!(alTruthy(xarInlineModP(tm, stbl)))))
		hasOnlyL := alAnd(
			hasOn,
			func() any {
				return alAnd(xarProperListP(onlys), func() any { return (!(onlys == nil)) })
			},
		)
		al1 := func() any {
			if (alTruthy(isTsExt) && (!alTruthy(hasOnlyL))) {
				wantId := func() any { if alTruthy(hasAl) { return xarSanitizeIdent(alStr(alias), "ts", kw) }; return xarSanitizeIdent(alStr(alHead(alTail(f))), "ts", kw) }()
				chosen := func() any { if (stbl == nil) { return wantId }; return alMapGetOr(stbl, alCat("__ts_ext_id_", tm, ":", wantId), wantId) }()
				return alPut(al1a, alCat("__ts_alias_", apfx), chosen)
			} else {
				return al1a
			}
		}()
		rm1 := func() any { if (alTruthy(isTsExt) && alTruthy(hasOnlyL)) { return xarTsBindOnlyRmap(onlys, tm, kw, stbl, xarEnvRmap(env)) }; return xarEnvRmap(env) }()
		uq0 := func() any {
			m := xarEnvUnqual(env)
			if (m == nil) {
				return map[any]any{}
			} else {
				return m
			}
		}()
		uq1 := func() any {
			if (alTruthy(hasOn) && alTruthy(xarProperListP(onlys))) {
				return xarEnvAddOnly(uq0, tm, onlys)
			} else if alTruthy(hasAl) {
				return uq0
			} else {
				expAll := func() any { if (stbl == nil) { return nil }; return alGet(stbl, alCat("__mod_exp_all_", tm)) }()
				exps := func() any { if (stbl == nil) { return nil }; return alGet(stbl, alCat("__mod_exps_", tm)) }()
				if ((!alTruthy(expAll)) && (!(exps == nil))) {
					return xarEnvAddKeys(uq0, tm, mapKeys(exps))
				} else {
					defs := func() any { if (stbl == nil) { return nil }; return alGet(stbl, alCat("__mod_defs_", tm)) }()
					if (defs == nil) {
						return uq0
					} else {
						return xarEnvAddKeys(uq0, tm, mapKeys(defs))
					}
				}
			}
		}()
		u1 := xarAddUsedIdents(mapKeys(uq1), lang, kw, xarEnvUsed(env))
		u2 := alPut(u1, xarSanitizeIdent(apfx, lang, kw), true)
		return []any{rm1, u2, kw, xarEnvCurmod(env), al1, uq1}
	}
}

// Render `(requires ...)` or `(ensures ...)` contract clauses as Python `assert` or Rust
// `debug_assert!` statements.
func xarRenderContractAsserts(exprs any, kind any, env any, stbl any, lang any, acc any) any {
	if (exprs == nil) {
		return bytesConcat(reverse(acc))
	} else {
		es := xarRenderCond(alHead(exprs), env, stbl, lang)
		line := func() any { if alEqual(lang, "py") { return alCat("    assert ", es, ", \"", kind, "\"\n") }; return alCat("    debug_assert!(", es, ");\n") }()
		return xarRenderContractAsserts(alTail(exprs), kind, env, stbl, lang, alCons(line, acc))
	}
}

// Format contract predicates as sanitized JSDoc `@requires` / `@ensures` tags for JS and TS.
func xarJsdocContractTags(exprs any, tag any, env any, stbl any, lang any, acc any) any {
	if (exprs == nil) {
		return reverse(acc)
	} else {
		es := xarSanitizeComment(xarRenderCond(alHead(exprs), env, stbl, lang), true)
		return xarJsdocContractTags(alTail(exprs), tag, env, stbl, lang, alCons(alCat("@", tag, " ", es), acc))
	}
}

// Assemble a single-line JSDoc `/** ... */` block combining `@param` (with a `...` rest marker on a
// variadic tail), `@returns`, `@caps`, `@unique`, and contract tags.
func xarJsJsdocTags(pnames any, ptypes any, hasRet any, retTy any, hasRest any, extraTags any, acc any) any {
	if (pnames == nil) {
		acc1 := xarRevAppend(extraTags, acc)
		acc2 := func() any { if alTruthy(hasRet) { return alCons(alCat("@returns {", retTy, "}"), acc1) }; return acc1 }()
		if (acc2 == nil) {
			return ""
		} else {
			return alCat("/** ", xarSanitizeComment(stringJoin(reverse(acc2), " "), true), " */\n")
		}
	} else {
		nm := alHead(pnames)
		ty := alHead(ptypes)
		dots := func() any { if (alTruthy(hasRest) && (alTail(pnames) == nil)) { return "..." }; return "" }()
		return xarJsJsdocTags(
			alTail(pnames),
			alTail(ptypes),
			hasRet,
			retTy,
			hasRest,
			extraTags,
			func() any { if (ty == nil) { return acc }; return alCons(alCat("@param {", dots, ty, "} ", nm), acc) }(),
		)
	}
}

// Render `(decreases ...)` termination measures as indented comments at the top of a function body.
func xarRenderDecreasesComments(decs any, env any, stbl any, lang any, acc any) any {
	if (decs == nil) {
		return bytesConcat(reverse(acc))
	} else {
		es := xarSanitizeComment(xarRenderExpr(alHead(decs), env, stbl, lang), nil)
		pad := xarLangIndent(lang, 1)
		cmt := func() any { if alEqual(lang, "py") { return "# decreases: " }; return "// decreases: " }()
		line := alCat(pad, cmt, es, "\n")
		return xarRenderDecreasesComments(alTail(decs), env, stbl, lang, alCons(line, acc))
	}
}

// Render a function's static capability annotation (`!caps: ...`) as a preceding header comment for
// Python and Rust.
func xarRenderCapComment(capS any, lang any) any {
	if ((capS == nil) || (alLen(capS) == 0)) {
		return ""
	} else {
		cmt := func() any { if alEqual(lang, "py") { return "# " }; return "// " }()
		clean := xarSanitizeComment(capS, nil)
		return alCat(cmt, "!caps: ", clean, "\n")
	}
}

// Render `!unique` ownership annotations on parameters and return types as a preceding header comment
// for Python and Rust.
func xarRenderUniqComment(uniqNotes any, lang any) any {
	if (uniqNotes == nil) {
		return ""
	} else {
		cmt := func() any { if alEqual(lang, "py") { return "# " }; return "// " }()
		return alCat(cmt, "!unique: ", xarSanitizeComment(stringJoin(uniqNotes, ", "), nil), "\n")
	}
}

// Allocate function parameters cleanly without colliding with top-level `used` names, then merge
// top-level `used` back for the body, keeping the parameter env's own entries (including the
// `__xar_loc_*` shadow markers) so a parameter always masks a same-named global.
func xarBindDefunParamsKeepUsed(params any, isMacro any, env0 any, stbl any, lang any) (any, any, any, any, any, any) {
	topUsed := xarEnvUsed(env0)
	paramEnv0 := xarEnvWithUsed(env0, map[any]any{})
	pnames, ptypes, hasRest, paramReqs, uniqPs, env1Raw := xarBindTypedParamsRest(params, isMacro, paramEnv0, stbl, lang, nil, nil, nil, nil)
	env1 := xarEnvWithUsed(
		env1Raw,
		xarMergeUsedLoop(pnames, xarMergeUsedLoop(xarEnvLocMarks(xarEnvUsed(env1Raw)), topUsed)),
	)
	return pnames, ptypes, hasRest, paramReqs, uniqPs, env1
}

// Render a `def`/`defun`/`def-`/`defun-local`/`defmacro` form with optional generic type parameters,
// effect parameters, gradual types, capabilities, `!unique` notes, contracts, and inline-module prefixing.
// Extend a declaration's own type-parameter map with the enclosing scope's parameters (a
// parameterized impl's `A`, or a trait's type variable spelled `Self`), own parameters winning.
func xarOuterTpset(otps any, onames any, kw any, tpset any) any {
	if (otps == nil) {
		return tpset
	} else {
		nm := alHead(otps)
		base := func() any { if (tpset == nil) { return map[any]any{} }; return tpset }()
		return xarOuterTpset(
			alTail(otps),
			onames,
			kw,
			func() any { if alHas(base, nm) { return base }; return alPut(base, nm, alMapGetOr(func() any { if (onames == nil) { return map[any]any{} }; return onames }(), nm, xarPascalIdent(nm, kw))) }(),
		)
	}
}

// Render one definition. A symbol table carrying `__outer_tparams` (and optional `__outer_tp_names`)
// scopes and bounds those enclosing type parameters without declaring them on this definition.
func xarRenderDefunEnvEx(form any, isLocal any, isMacro any, env0 any, stbl any, lang any) any {
	_fnSym, fnRaw, tparams0 := xarSplitFnHdr(alHead(alTail(form)))
	tparams, evars := xarPartitionTparams(tparams0)
	params := alHead(alTail(alTail(form)))
	rest := alTail(alTail(alTail(form)))
	kw := xarEnvKw(env0)
	cm := xarEnvCurmod(env0)
	cmap := xarHdrConstraints(alHead(alTail(form)))
	inTraitImpl := ((!(stbl == nil)) && alHas(stbl, "__in_trait_impl"))
	baseFn0 := xarSanitizeIdent(fnRaw, lang, kw)
	baseFn := func() any { if (alEqual(lang, "rust") && alEqual(baseFn0, "_")) { return "_wild" }; return baseFn0 }()
	fnName := func() any { if ((!(cm == nil)) && alTruthy(xarStrEq2(lang, "py", "js"))) { return xarFixIdentHead(alCat(xarModFlatPfx(cm, lang, kw), "__", baseFn), kw) }; return baseFn }()
	modCtx := xarEnvToModCtx(env0)
	tvars, tpset0 := xarDisambigTparams(tparams, kw, nil)
	outer := func() any { if (stbl == nil) { return nil }; return alGet(stbl, "__outer_tparams") }()
	otps := xarTparamStrs(outer, nil)
	onames := func() any { if (stbl == nil) { return nil }; return alGet(stbl, "__outer_tp_names") }()
	tpset := xarOuterTpset(otps, onames, kw, tpset0)
	stblIn := func() any { if (outer == nil) { return stbl }; return alDel(alDel(stbl, "__outer_tparams"), "__outer_tp_names") }()
	evset := func() any { if (evars == nil) { return nil }; return xarTparamStrsToSet(evars, map[any]any{}) }()
	bounds := xarTparamBounds(tparams, cmap, nil)
	hasBounds := xarAnyBoundsP(bounds)
	allTps := xarAppendFast(otps, tparams)
	allBounds := xarTparamBounds(allTps, xarHdrConstraintsLoop(outer, cmap), nil)
	hasAllBounds := xarAnyBoundsP(allBounds)
	bnote := func() any { if alTruthy(hasBounds) { return xarBoundsNoteIn(tvars, bounds, env0, stbl, kw, lang, nil) }; return "" }()
	stblTp0 := xarStblWithEvset(xarStblWithTpset(stblIn, tpset), evset)
	stblTp1 := func() any { if alTruthy(hasAllBounds) { return xarStblWithBoundsIn(stblTp0, env0, allTps, allBounds, tpset) }; return stblTp0 }()
	stblTp := func() any { if (alEqual(lang, "rust") && alTruthy(hasAllBounds)) { return xarStblWithParamTys(stblTp1, params) }; return stblTp1 }()
	tgenPy := xarPyTgen(tvars, bounds, env0, stbl, kw, nil)
	tgenTs := xarBrTgen(tvars, bounds, env0, stbl, kw, "ts", nil)
	tgenRs := xarBrTgen(tvars, bounds, env0, stbl, kw, "rust", nil)
	tgenBr := func() any { if alEqual(lang, "rust") { return tgenRs }; return tgenTs }()
	reqCmt := func() any { if (alTruthy(hasBounds) && alEqual(lang, "py") && alTruthy(xarMultiBoundP(bounds))) { return alCat("# requires: ", xarSanitizeComment(bnote, true), "\n") }; return "" }()
	tmplAcc := func() any {
		if (tvars == nil) {
			return nil
		} else {
			base := []any{alCat("@template ", stringJoin(tvars, ", "))}
			if (alLen(bnote) > 0) {
				return xarAppendFast(base, []any{alCat("@requires ", xarSanitizeComment(bnote, true))})
			} else {
				return base
			}
		}
	}()
	hasRet, rawRet, hasCap, capSpec, reqs0, ens0, decs, body := xarSplitDefunPartsEv(rest, evset)
	retTyExpr, hasRpred, rpred := func() any { if alTruthy(hasRet) { return xarSplitRetRefinementTp(rawRet, stblTp, tpset, modCtx) }; return alValues(nil, nil, nil) }()
	pnames, ptypes, hasRest, paramReqs, uniqPs, env1 := xarBindDefunParamsKeepUsed(params, isMacro, env0, stblTp, lang)
	reqs := xarAppendFast(paramReqs, reqs0)
	ens := func() any { if alTruthy(hasRpred) { return alCons(rpred, ens0) }; return ens0 }()
	retTy := func() any { if alTruthy(hasRet) { return xarRenderTypeIn(retTyExpr, lang, kw, env1, stblTp) }; return nil }()
	uniqAll := func() any { if (alTruthy(hasRet) && alTruthy(xarTyIsUniqueP(retTyExpr))) { return xarAppendFast(uniqPs, []any{alCat("-> ", alStr(retTyExpr))}) }; return uniqPs }()
	capS := func() any {
		if alTruthy(hasCap) {
			return xarFmtCapSpec(capSpec)
		} else if (!(evars == nil)) {
			return stringJoin(evars, " ")
		} else {
			return nil
		}
	}()
	capTag := func() any { if (capS == nil) { return nil }; return []any{alCat("@caps ", xarSanitizeComment(capS, true))} }()
	uniqTag := func() any { if (uniqAll == nil) { return nil }; return []any{alCat("@unique ", xarSanitizeComment(stringJoin(uniqAll, ", "), true))} }()
	ensEnv := xarMakeEnsEnv(env1, lang)
	decS := xarRenderDecreasesComments(decs, env1, stblTp, lang, nil)
	pstr := func() any {
		if alEqual(lang, "py") {
			return xarFmtPyParamsEx(pnames, ptypes, hasRest, nil)
		} else if alEqual(lang, "ts") {
			return xarFmtTsParamsEx(pnames, ptypes, hasRest, nil)
		} else if alEqual(lang, "rust") {
			return xarFmtRustParamsEx(pnames, ptypes, hasRest, nil)
		} else {
			return xarFmtJsParams(pnames, hasRest, nil)
		}
	}()
	locCmt := func() any {
		if alTruthy(inTraitImpl) {
			return ""
		} else if alTruthy(isMacro) {
			if alEqual(lang, "py") {
				return "# macro\n"
			} else {
				return "// macro\n"
			}
		} else if alTruthy(isLocal) {
			if alEqual(lang, "py") {
				return "# local\n"
			} else {
				return "// local\n"
			}
		} else {
			return ""
		}
	}()
	if alEqual(lang, "py") {
		capCmt := xarRenderCapComment(capS, "py")
		uniqCmt := xarRenderUniqComment(uniqAll, "py")
		retAnn := func() any { if alTruthy(hasRet) { return alCat(" -> ", retTy) }; return "" }()
		reqS := xarRenderContractAsserts(reqs, "requires", env1, stblTp, "py", nil)
		bstr := func() any { if (ens == nil) { return xarRenderStmts(body, "ret", 1, env1, stblTp, "py", nil) }; return alCat(xarRenderStmts(body, "result", 1, env1, stblTp, "py", nil), xarRenderContractAsserts(ens, "ensures", ensEnv, stblTp, "py", nil), "    return result\n") }()
		return alCat(locCmt, reqCmt, capCmt, uniqCmt, "def ", fnName, tgenPy, "(", pstr, ")", retAnn, ":\n", decS, reqS, bstr, "\n")
	} else if alEqual(lang, "js") {
		ctags := xarAppendFast(
			capTag,
			xarAppendFast(
				uniqTag,
				xarAppendFast(
					xarJsdocContractTags(reqs, "requires", env1, stblTp, "js", nil),
					xarJsdocContractTags(ens, "ensures", ensEnv, stblTp, "js", nil),
				),
			),
		)
		jsdoc := xarJsJsdocTags(pnames, ptypes, hasRet, retTy, hasRest, ctags, tmplAcc)
		bstr := xarRenderStmts(body, "ret", 1, env1, stblTp, lang, nil)
		return alCat(locCmt, jsdoc, "function ", fnName, "(", pstr, ") {\n", decS, bstr, "}\n\n")
	} else if alEqual(lang, "ts") {
		exp2 := func() any { if (alTruthy(isLocal) || alTruthy(inTraitImpl)) { return "" }; return "export " }()
		retAnn := func() any { if alTruthy(hasRet) { return retTy }; return "unknown" }()
		ctags := xarAppendFast(
			capTag,
			xarAppendFast(
				uniqTag,
				xarAppendFast(
					xarJsdocContractTags(reqs, "requires", env1, stblTp, "ts", nil),
					xarJsdocContractTags(ens, "ensures", ensEnv, stblTp, "ts", nil),
				),
			),
		)
		jsdoc := func() any { if (ctags == nil) { return "" }; return alCat("/** ", xarSanitizeComment(stringJoin(ctags, " "), true), " */\n") }()
		bstr := xarRenderStmts(body, "ret", 1, env1, stblTp, lang, nil)
		return alCat(locCmt, jsdoc, exp2, "function ", fnName, tgenBr, "(", pstr, "): ", retAnn, " {\n", decS, bstr, "}\n\n")
	} else {
		capCmt := xarRenderCapComment(capS, "rust")
		uniqCmt := xarRenderUniqComment(uniqAll, "rust")
		pub := func() any { if (alTruthy(isLocal) || alTruthy(inTraitImpl)) { return "" }; return "pub " }()
		retAnn := func() any { if alTruthy(hasRet) { return retTy }; return "Val" }()
		reqS := xarRenderContractAsserts(reqs, "requires", env1, stblTp, "rust", nil)
		bstr := func() any {
			if (ens == nil) {
				return xarRenderStmts(body, "ret", 1, env1, stblTp, "rust", nil)
			} else {
				resBind := func() any { if (alTail(body) == nil) { return alCat("    let result = ", xarIndentCont(xarRenderExpr(alHead(body), env1, stblTp, "rust"), "    "), ";\n") }; return alCat("    let result = {\n", xarRenderStmts(body, "ret", 2, env1, stblTp, "rust", nil), "    };\n") }()
				return alCat(resBind, xarRenderContractAsserts(ens, "ensures", ensEnv, stblTp, "rust", nil), "    result\n")
			}
		}()
		return alCat(locCmt, reqCmt, capCmt, uniqCmt, pub, "fn ", fnName, tgenBr, "(", pstr, ") -> ", retAnn, " {\n", decS, reqS, bstr, "}\n\n")
	}
}

// Render a `def`/`defun`/`def-`/`defun-local` form with optional generic type parameters, gradual
// types, capabilities, `!unique` notes, contracts, and inline-module prefixing.
func xarRenderDefunEnv(form any, isLocal any, env0 any, stbl any, lang any) any {
	return xarRenderDefunEnvEx(form, isLocal, nil, env0, stbl, lang)
}

// Sanitize struct/variant field names and render their optional gradual types within the active
// scope.
func xarPrepStructFieldsIn(fields any, env any, stbl any, lang any, kw any, accN any, accT any) (any, any) {
	if (fields == nil) {
		return reverse(accN), reverse(accT)
	} else {
		fsym, hasTy, ty := xarSplitTypedItem(alHead(fields))
		fnm := xarSanitizeIdent(alStr(fsym), lang, kw)
		fty := func() any { if alTruthy(hasTy) { return xarRenderTypeIn(ty, lang, kw, env, stbl) }; return nil }()
		return xarPrepStructFieldsIn(alTail(fields), env, stbl, lang, kw, alCons(fnm, accN), alCons(fty, accT))
	}
}

// Convert generic type-parameter names into keyword-safe PascalCase identifiers (e.g. `a` -> `A`).
func xarPascalTparams(tparams any, kw any, acc any) any {
	if (tparams == nil) {
		return reverse(acc)
	} else {
		return xarPascalTparams(alTail(tparams), kw, alCons(xarPascalIdent(alHead(tparams), kw), acc))
	}
}

// Render a `struct`/`defstruct` declaration as a frozen Python dataclass, frozen JS class, TS
// interface, or Rust struct plus its `make_*` constructor.
func xarRenderDefstructEnv(form any, env any, stbl any, lang any) any {
	_ssym, snameRaw, tparams := xarSplitTypeHdr(alHead(alTail(form)))
	kw := xarEnvKw(env)
	cname := xarLookupPascalIn(snameRaw, env, stbl, kw, lang)
	tvars, tpset := xarDisambigTparams(tparams, kw, nil)
	stblTp := xarStblRustDyn(xarStblWithHdrParams(stbl, tpset, tparams), lang)
	tgenPy := func() any { if (tvars == nil) { return "" }; return alCat("(Generic[", stringJoin(tvars, ", "), "])") }()
	tgenBr := func() any { if (tvars == nil) { return "" }; return alCat("<", stringJoin(tvars, ", "), ">") }()
	fields := xarStructFieldsCtx(
		form,
		stblTp,
		func() any { if (tpset == nil) { return map[any]any{} }; return tpset }(),
		xarEnvToModCtx(env),
	)
	fnames, ftypes := xarPrepStructFieldsIn(fields, env, stblTp, lang, kw, nil, nil)
	if alEqual(lang, "py") {
		flines := func() any { if (fnames == nil) { return "    pass\n" }; return xarPjtrMFmtFields(fnames, ftypes, "object", "    ", "\n", "", nil) }()
		return alCat("@dataclass(frozen=True)\nclass ", cname, tgenPy, ":\n", flines, "\n")
	} else if alEqual(lang, "js") {
		tmpl := func() any { if (tvars == nil) { return "" }; return alCat("/** @template ", stringJoin(tvars, ", "), " */\n") }()
		args := stringJoin(fnames, ", ")
		assigns := xarJsStructAssigns(fnames, nil)
		return alCat(tmpl, "class ", cname, " {\n  constructor(", args, ") {\n", assigns, "    Object.freeze(this);\n  }\n}\n\n")
	} else if alEqual(lang, "ts") {
		flines := xarPjtrMFmtFields(fnames, ftypes, "unknown", "  readonly ", ";\n", "", nil)
		return alCat("export interface ", cname, tgenBr, " {\n", flines, "}\n\n")
	} else {
		flines := xarPjtrMFmtFields(fnames, ftypes, "Val", "    pub ", ",\n", "", nil)
		return alCat("pub struct ", cname, tgenBr, " {\n", flines, "}\n\n", xarRustStructCtor(snameRaw, cname, tgenBr, fnames, ftypes, env, kw))
	}
}

// Emit the Rust `make_*` struct constructor (the counterpart of the Go and Erlang ones) so rendered
// `(make-X ...)` calls resolve, skipping it when the program defines that function itself.
func xarRustStructCtor(snameRaw any, cname any, tgen any, fnames any, ftypes any, env any, kw any) any {
	makeRaw := alCat("make-", snameRaw)
	if (!(alGet(xarEnvRmap(env), makeRaw) == nil)) {
		return ""
	} else {
		return alCat("pub fn ", xarSanitizeIdent(makeRaw, "rust", kw), tgen, "(", xarPjtrMFmtFields(fnames, ftypes, "Val", "", "", ", ", nil), ") -> ", cname, tgen, " {\n", "    ", cname, " {", func() any { if (fnames == nil) { return "" }; return alCat(" ", stringJoin(fnames, ", "), " ") }(), "}\n}\n\n")
	}
}

// Scoped symbol table and rendered spelling of a trait's type variable: inside a Rust trait it is
// `Self`, every other target binds it to a PascalCase type parameter. Keep top-level `(fn ...)`
// parameters as `impl Fn(...)` in Rust so trait declarations match their `impl` blocks.
func xarTraitTpStbl(tyvar any, lang any, kw any, stbl any) (any, any) {
	if alEqual(tyvar, "") {
		return stbl, ""
	} else {
		tv := func() any { if alEqual(lang, "rust") { return "Self" }; return xarPascalIdent(tyvar, kw) }()
		return xarStblWithTpset(stbl, alPut(map[any]any{}, tyvar, tv)), tv
	}
}

// Parameter type each target falls back to when a trait method header leaves a parameter untyped.
func xarTraitDfltTy(lang string) string {
	if alEqual(lang, "py") {
		return "object"
	} else if alEqual(lang, "rust") {
		return "Val"
	} else if alEqual(lang, "ts") {
		return "unknown"
	} else {
		return "any"
	}
}

// Render one trait method header into `(values name params-str ret-str)` under the trait's scoped
// type variable, so every target formats the same resolved signature.
func xarTraitMethodSig(d any, env any, stblTp any, lang any, kw any) (any, any, any) {
	mraw, params, hasRet, ret := xarTraitMethodParts(d)
	pn, pt := xarPrepStructFieldsIn(params, env, stblTp, lang, kw, nil, nil)
	return xarSanitizeIdent(mraw, lang, kw), xarPjtrMFmtFields(pn, pt, xarTraitDfltTy(lang), "", "", ", ", nil), func() any { if alTruthy(hasRet) { return xarRenderTypeIn(ret, lang, kw, env, stblTp) }; return nil }()
}

// Check whether any expression in a proper list mentions `tyvar` inside a compound type.
func xarTyListMentionsSymP(xs any, tyvar string) bool {
	if (!pairp(xs)) {
		return nil
	} else if alTruthy(xarTyMentionsSymNestedP(alHead(xs), tyvar, nil)) {
		return true
	} else {
		return xarTyListMentionsSymP(alTail(xs), tyvar)
	}
}

// Check whether a raw type expression mentions `tyvar` inside a compound type (not bare at top
// level), the case where Rust requires `where Self: Sized` on a trait method item.
func xarTyMentionsSymNestedP(ty any, tyvar string, top bool) bool {
	if alEqual(tyvar, "") {
		return nil
	} else if symbolp(ty) {
		if alTruthy(top) {
			return nil
		} else {
			_isb, nm := xarStripBang(stringDowncase(alStr(ty)))
			return alEqual(nm, tyvar)
		}
	} else if (pairp(ty) && symbolp(alHead(ty))) {
		_isb, hn := xarStripBang(stringDowncase(alStr(alHead(ty))))
		if alTruthy(xarStrEq2(hn, "fn", "function")) {
			args := alTail(ty)
			return ((pairp(args) && alTruthy(xarTyListMentionsSymP(alHead(args), tyvar))) ||
				(pairp(args) &&
					pairp(alTail(args)) &&
					alTruthy(xarTyMentionsSymNestedP(alHead(alTail(args)), tyvar, nil))))
		} else {
			return xarTyListMentionsSymP(alTail(ty), tyvar)
		}
	} else if pairp(ty) {
		return xarTyListMentionsSymP(ty, tyvar)
	} else {
		return nil
	}
}

// Check whether any parameter of a trait method header mentions `tyvar` inside a compound type.
func xarParamsMentionSymNestedP(params any, tyvar string) bool {
	if (!pairp(params)) {
		return nil
	} else {
		_ps, hasTy, ty := xarSplitTypedItem(alHead(params))
		if (alTruthy(hasTy) && alTruthy(xarTyMentionsSymNestedP(ty, tyvar, true))) {
			return true
		} else {
			return xarParamsMentionSymNestedP(alTail(params), tyvar)
		}
	}
}

// True when a Rust trait method needs `where Self: Sized` because `Self` appears inside a compound
// type such as `[Self; N]` or `impl Fn(Self, ...) -> R`.
func xarTraitMethodNeedsSizedP(d any, tyvar string) bool {
	if alEqual(tyvar, "") {
		return nil
	} else {
		_m, params, hasRet, ret := xarTraitMethodParts(d)
		return (alTruthy(xarParamsMentionSymNestedP(params, tyvar)) ||
			(alTruthy(hasRet) && alTruthy(xarTyMentionsSymNestedP(ret, tyvar, true))))
	}
}

// One-line note repeated on every rendered trait so a reviewer sees that dispatch is resolved at
// compile time and costs nothing at run time.
func xarTraitNote(tname string) string {
	return alCat("Alien trait ", tname, ": statically monomorphized, zero runtime dispatch.")
}

// Join one parameter's Wave-T9C constraints with a target separator, rendering each trait name in `env`
// the way that target spells the trait itself.
func xarBoundsJoin(cs any, env any, stbl any, kw any, lang string, sep string, acc XarStrlist) string {
	if (cs == nil) {
		return stringJoin(reverse(acc), sep)
	} else {
		return xarBoundsJoin(
			alTail(cs),
			env,
			stbl,
			kw,
			lang,
			sep,
			alCons(xarTraitPascalIn(alHead(cs), env, stbl, kw, lang), acc),
		)
	}
}

// Render a Python PEP 695 type-parameter list, carrying a single constraint as the parameter's bound
// (Python has no intersection bound, so several constraints stay in the `requires` comment).
func xarPyTgen(tvars any, bounds any, env any, stbl any, kw any, acc XarStrlist) string {
	if (tvars == nil) {
		if (acc == nil) {
			return ""
		} else {
			return alCat("[", stringJoin(reverse(acc), ", "), "]")
		}
	} else {
		cs := func() any { if (bounds == nil) { return nil }; return alHead(bounds) }()
		return xarPyTgen(
			alTail(tvars),
			func() any { if (bounds == nil) { return nil }; return alTail(bounds) }(),
			env,
			stbl,
			kw,
			alCons(func() any { if ((!(cs == nil)) && (alTail(cs) == nil)) { return alCat(alHead(tvars), ": ", xarTraitPascalIn(alHead(cs), env, stbl, kw, "py")) }; return alHead(tvars) }(), acc),
		)
	}
}

// Render a TypeScript (`A extends Ord & Eq`) or Rust (`A: Ord + Eq`) angle-bracket type-parameter
// list from the declaration's constraints.
func xarBrTgen(tvars any, bounds any, env any, stbl any, kw any, lang string, acc XarStrlist) string {
	if (tvars == nil) {
		if (acc == nil) {
			return ""
		} else {
			return alCat("<", stringJoin(reverse(acc), ", "), ">")
		}
	} else {
		cs := func() any { if (bounds == nil) { return nil }; return alHead(bounds) }()
		isTs := alEqual(lang, "ts")
		txt := func() any {
			if (cs == nil) {
				return alHead(tvars)
			} else {
				return alCat(alHead(tvars), func() any { if alTruthy(isTs) { return " extends " }; return ": " }(), xarBoundsJoin(
					cs,
					env,
					stbl,
					kw,
					lang,
					func() any { if alTruthy(isTs) { return " & " }; return " + " }(),
					nil,
				), func() any { if alTruthy(isTs) { return "" }; return " + Clone" }())
			}
		}()
		return xarBrTgen(
			alTail(tvars),
			func() any { if (bounds == nil) { return nil }; return alTail(bounds) }(),
			env,
			stbl,
			kw,
			lang,
			alCons(txt, acc),
		)
	}
}

// Spell a declaration's constraints as `A: Ord, B: Show` in `env` for comment and JSDoc tags.
func xarBoundsNoteIn(tvars any, bounds any, env any, stbl any, kw any, lang string, acc XarStrlist) string {
	if (tvars == nil) {
		return stringJoin(reverse(acc), ", ")
	} else {
		cs := func() any { if (bounds == nil) { return nil }; return alHead(bounds) }()
		return xarBoundsNoteIn(
			alTail(tvars),
			func() any { if (bounds == nil) { return nil }; return alTail(bounds) }(),
			env,
			stbl,
			kw,
			lang,
			func() any { if (cs == nil) { return acc }; return alCons(alCat(alHead(tvars), ": ", xarBoundsJoin(cs, env, stbl, kw, lang, " + ", nil)), acc) }(),
		)
	}
}

// Spell a declaration's constraints as `A: Ord, B: Show` without module scope.
func xarBoundsNote(tvars any, bounds any, stbl any, kw any, acc XarStrlist) string {
	return xarBoundsNoteIn(tvars, bounds, nil, stbl, kw, "py", acc)
}

// True when some parameter carries more than one constraint, the case Python and TypeScript explain
// in a comment instead of a single bound.
func xarMultiBoundP(bounds any) bool {
	if (bounds == nil) {
		return nil
	} else if ((!(alHead(bounds) == nil)) && (!(alTail(alHead(bounds)) == nil))) {
		return true
	} else {
		return xarMultiBoundP(alTail(bounds))
	}
}

// Emit `export let <m>: any;` stubs inside a TS trait's namespace when its forwarder will be
// assigned from another module's namespace (`(a as any).show = ...`), ensuring the namespace is
// instantiated at runtime and `<m>` is a declared member.
func xarTsExtFwdDecls(mlows any, tkey string, stbl any, kw any, acc XarStrlist) string {
	if (mlows == nil) {
		return bytesConcat(reverse(acc))
	} else {
		mlow := alHead(mlows)
		return xarTsExtFwdDecls(
			alTail(mlows),
			tkey,
			stbl,
			kw,
			func() any { if alTruthy(xarTraitOwnsMethodP(tkey, mlow, stbl)) { return alCons(alCat("export let ", xarSanitizeIdent(mlow, "ts", kw), ": any;\n"), acc) }; return acc }(),
		)
	}
}

// Render a Wave-T9C `(trait (Ord a) ...)` declaration as a Python `Protocol`, a JSDoc typedef, a
// TypeScript interface or a Rust trait, carrying Wave-T11 `:super` supertraits and default methods.
func xarRenderTraitEnv(f any, env any, stbl any, lang any) any {
	traw, tyvar := xarTraitHdr(f)
	kw := xarEnvKw(env)
	cm := xarEnvCurmod(env)
	tkey := xarResolveTraitKeyEnv(traw, env, stbl)
	tname := xarTraitPascalIn(traw, env, stbl, kw, lang)
	ms := xarTraitMethods(f)
	note := xarSanitizeComment(xarTraitNote(tname), true)
	sups := xarMapList(
		xarTraitSuperRaws(f),
		func(r any) any {
			return xarTraitPascalIn(r, env, stbl, kw, lang)
		},
	)
	stblTp0, tv := xarTraitTpStbl(tyvar, lang, kw, stbl)
	stblTp := alPut(func() any { if (stblTp0 == nil) { return map[any]any{} }; return stblTp0 }(), "__cur_trait_form", f)
	body := xarPjtrMTraitMethods(ms, tyvar, env, stblTp, lang, kw, nil)
	supApp := func(s any) any {
		if alEqual(tv, "") {
			return s
		} else {
			return alCat(s, func() any { if alEqual(lang, "py") { return "[" }; return "<" }(), tv, func() any { if alEqual(lang, "py") { return "]" }; return ">" }())
		}
	}
	dcomp := xarTraitDefaultsCompanion(f, tname, env, stbl, lang, kw)
	if alEqual(lang, "py") {
		return alCat("# ", note, "\n", "class ", tname, func() any { if alEqual(tv, "") { return "" }; return alCat("[", tv, "]") }(), "(", func() any { if (sups == nil) { return "" }; return alCat(stringJoin(xarMapList(sups, supApp), ", "), ", ") }(), "Protocol):\n", func() any { if (alLen(body) == 0) { return "    pass\n" }; return body }(), "\n")
	} else if alEqual(lang, "js") {
		return alCat("/**\n * ", note, "\n", func() any { if alEqual(tv, "") { return "" }; return alCat(" * @template ", tv, "\n") }(), " * @typedef {Object} ", tname, "\n", bytesConcat(
			xarMapList(
				sups,
				func(s any) any {
					return alCat(" * @see ", s, " supertrait: every ", tname, " impl also implements ", supApp(s), "\n")
				},
			),
		), body, " */\n\n", dcomp)
	} else if alEqual(lang, "ts") {
		recs := xarTraitImplRecs(tkey, stbl)
		lmod := func() any { if (recs == nil) { return nil }; return xarImplRecMod(xarListLast(recs)) }()
		extDecls := func() any { if ((!(cm == nil)) && (!(lmod == nil)) && (!(alEqual(lmod, cm)))) { return xarTsExtFwdDecls(xarTraitMethodLows(f, xarTraitImpls(tkey, stbl)), tkey, stbl, kw, nil) }; return "" }()
		return alCat("/** ", note, " */\n", "export interface ", tname, func() any { if alEqual(tv, "") { return "" }; return alCat("<", tv, " = unknown>") }(), func() any { if (sups == nil) { return "" }; return alCat(" extends ", stringJoin(xarMapList(sups, supApp), ", ")) }(), " {\n", body, "}\n\n", dcomp, func() any { if (alLen(extDecls) == 0) { return "" }; return alCat(extDecls, "\n") }())
	} else {
		recs := xarTraitImplRecs(tkey, stbl)
		fwd := func() any { if ((!(recs == nil)) && (!(alTruthy(xarTraitHasImplInModP(cm, recs))))) { return xarRustTraitForwarders(tkey, env, stbl) }; return "" }()
		return alCat("// ", note, "\n", "pub trait ", tname, func() any { if (sups == nil) { return "" }; return alCat(": ", stringJoin(sups, " + ")) }(), " {\n", body, "}\n\n", fwd)
	}
}

// Identifier-safe label of an impl's concrete type resolved in `env`/`stbl` (`i64`, `m_pt`, `n_pt`),
// keeping impl-record labels distinct across modules that implement one trait for same-named types.
func xarImplTyLabelIn(ty any, env any, stbl any) string {
	return xarLabelIdent(xarTyExprLabelIn(ty, env, stbl))
}

// Default method definition of trait method header `d` in the trait being rendered, or `nil`.
func xarTraitDfltOf(d any, stbl any) any {
	tf := func() any { if (stbl == nil) { return nil }; return alGet(stbl, "__cur_trait_form") }()
	if (tf == nil) {
		return nil
	} else {
		mlow := stringDowncase(alStr(alHead(d)))
		return alHead(xarFilter(
			xarTraitDefaults(tf),
			func(x any) any {
				return alEqual(stringDowncase(alStr(alHead(alTail(x)))), mlow)
			},
		))
	}
}

// Render a default method inside its trait: a Rust default trait method carrying the real body, or a
// concrete Python `Protocol` method delegating to the shared default function.
func xarTraitDefaultMethodCode(d any, dd any, nm string, ps string, rt any, env any, stbl any, lang string, kw any) string {
	tf := alGet(stbl, "__cur_trait_form")
	params := alHead(alTail(d))
	args := stringJoin(
		xarMapList(
			xarParamSyms(xarStripRestMarker(params, nil), nil),
			func(p any) any {
				return xarSanitizeIdent(alStr(p), lang, kw)
			},
		),
		", ",
	)
	traw, _tv := xarTraitHdr(tf)
	if alEqual(lang, "py") {
		return alCat("    def ", nm, "(self", func() any { if (alLen(ps) == 0) { return "" }; return alCat(", ", ps) }(), ")", func() any { if (rt == nil) { return "" }; return alCat(" -> ", rt) }(), ":\n", "        return ", xarRenderExpr(
			xarTraitDefaultRef(tf, stringDowncase(alStr(alHead(alTail(dd))))),
			env,
			stbl,
			lang,
		), "(", args, ")\n")
	} else {
		return alCat("    fn ", nm, "(", ps, ") -> ", func() any { if (rt == nil) { return "Val" }; return rt }(), " where Self: Sized + Clone {\n", xarRustDefaultBody(tf, dd, env, stbl), "    }\n")
	}
}

// Real body of a Rust default trait method: render the default itself with the trait's type
// variable scoped as `Self`, bounded by the trait and its transitive supertraits, so every trait call
// resolves through `Self::`; only the generated header line is dropped, the body is kept verbatim.
func xarRustDefaultBody(tf any, dd any, env any, stbl any) string {
	_traw, tyvar := xarTraitHdr(tf)
	lookup := func(tl any) any {
		return xarTraitFormOf(tl, stbl)
	}
	st0 := alDel(alDel(stbl, "__cur_trait_form"), "__cur_tpset")
	st1 := func() any { if alEqual(tyvar, "") { return alPut(st0, "__in_trait_impl", true) }; return alPut(alPut(alPut(st0, "__outer_tparams", []any{xarTraitSelfBound(tf, alHead(alTail(alHead(alTail(tf)))), lookup)}), "__outer_tp_names", alPut(map[any]any{}, tyvar, "Self")), "__in_trait_impl", true) }()
	code := xarRenderDefunEnv(alCons(alSym("def"), alTail(dd)), nil, env, st1, "rust")
	open := stringFind(code, " {\n", 0)
	inner := func() any { if (open < 0) { return "" }; return xarTrimTrailingBlank(alSub(code, alWrap((open + 3)), alLen(code))) }()
	n := alLen(inner)
	inner2 := func() any { if ((n >= 2) && alEqual(alSub(inner, alWrap((n - 2)), n), "}\n")) { return alSub(inner, 0, alWrap((n - 2))) }; return inner }()
	return xarIndentBlock(inner2, "    ")
}

// Companion object listing a trait's default methods in JavaScript and TypeScript, the base an impl
// that omits a method reaches through its stub (TypeScript lists only defaults homed in the trait's own
// namespace, since a module-private function in another namespace is not visible there).
func xarTraitDefaultsCompanion(f any, tname string, env any, stbl any, lang string, kw any) string {
	ds := xarFilter(
		xarTraitDefaults(f),
		func(d any) any {
			return (!(alEqual(lang, "ts") &&
				(stringFind(alStr(xarTraitDefaultRef(f, stringDowncase(alStr(alHead(alTail(d)))))), "/", 0) >= 0)))
		},
	)
	if (ds == nil) {
		return ""
	} else {
		traw, _tv := xarTraitHdr(f)
		tlow := stringDowncase(traw)
		ents := stringJoin(
			xarMapList(
				ds,
				func(d any) any {
					ml := stringDowncase(alStr(alHead(alTail(d))))
					return alCat(xarSanitizeIdent(ml, lang, kw), ": ", xarRenderExpr(xarTraitDefaultRef(f, ml), env, stbl, lang))
				},
			),
			", ",
		)
		if alEqual(lang, "ts") {
			return alCat("/** Default methods of ", tname, ": an impl omitting one forwards here. */\n", "export const ", xarT11Fresh(alCat(tname, "Defaults"), stbl), " = { ", ents, " } as const;\n\n")
		} else {
			return alCat("/** Default methods of ", tname, ": an impl omitting one forwards here. */\n", "const ", xarT11Fresh(alCat(tname, "Defaults"), stbl), " = Object.freeze({ ", ents, " });\n\n")
		}
	}
}

// Identifier-safe label of an impl's concrete type (`i64`, `point`, `list_i64`), the stem that keeps
// several impls of one trait distinct in every target namespace.
func xarImplTyLabel(ty any) string {
	return xarLabelIdent(xarTyExprLabel(ty))
}

// Name of the object, class or dictionary one impl renders to (`Ord_i64`, `M__Ord_i64`, `A__Show_m_pt`).
func xarImplLabelIn(tkey string, tname string, ty any, env any, stbl any, kw any, lang string) string {
	tmod := xarKeyMod(tkey)
	tbase := xarKeyBase(tkey)
	stem := func() any {
		if (alEqual(lang, "ts") && (!(tmod == nil)) && (!(alEqual(xarEnvCurmod(env), tmod)))) {
			hit := func() any { if (stbl == nil) { return nil }; return alGet(stbl, alCat("__trait_pascal_", tkey)) }()
			pbase := xarFixIdentHead(
				func() any { if (hit == nil) { return xarPascalLoop(tbase, 0, alLen(tbase), true, nil) }; return hit }(),
				kw,
			)
			return xarFixIdentHead(alCat(xarModPascalPfx(tmod, kw), "__", pbase), kw)
		} else {
			return tname
		}
	}()
	return xarT11Fresh(alCat(stem, "_", xarImplTyLabelIn(ty, env, stbl)), stbl)
}

// TypeScript getters exposing the supertrait methods an impl object owes its declared `extends`
// interface: each reads the same type's supertrait impl object (or factory call) lazily, so the object
// type-checks against `Sub<T>` regardless of declaration order.
func xarTsSuperGetters(f any, tf any, ty any, tpset any, env any, stbl any, kw any) XarStrlist {
	lab := xarTyExprLabel(ty)
	lookup := func(tl any) any {
		return xarTraitFormOf(tl, stbl)
	}
	return xarTsSuperGettersLoop(xarTraitSuperClosure(tf, lookup), lab, tpset, env, stbl, kw, nil)
}

// Accumulate getters per supertrait of `xar-ts-super-getters`, resolving each supertrait and its
// impl through `env` so a module-scoped supertrait is found under its canonical key.
// local
func xarTsSuperGettersLoop(raws any, lab string, tpset any, env any, stbl any, kw any, acc any) any {
	if (raws == nil) {
		return reverse(acc)
	} else {
		r := alHead(raws)
		skey := xarResolveTraitKeyEnv(r, env, stbl)
		sf := xarTraitFormOf(skey, stbl)
		hit := alHead(xarFilter(
			xarTraitImpls(skey, stbl),
			func(i any) any {
				_t, ity := xarImplHdr(i)
				return alEqual(xarTyExprLabel(ity), lab)
			},
		))
		if ((sf == nil) || (hit == nil)) {
			return xarTsSuperGettersLoop(alTail(raws), lab, tpset, env, stbl, kw, acc)
		} else {
			_t, ity := xarImplHdr(hit)
			cs := xarImplCons(hit)
			obj0 := xarImplLabelIn(skey, xarTraitPascalIn(r, env, stbl, kw, "ts"), ity, env, stbl, kw, "ts")
			obj := func() any {
				if (cs == nil) {
					return obj0
				} else {
					return alCat(obj0, "<", stringJoin(
						xarMapList(
							cs,
							func(c any) any {
								v := stringDowncase(alStr(alHead(c)))
								return alMapGetOr(tpset, v, xarPascalIdent(v, kw))
							},
						),
						", ",
					), ">()")
				}
			}()
			gets := xarMapList(
				xarTraitMethods(sf),
				func(d any) any {
					m := xarSanitizeIdent(stringDowncase(alStr(alHead(d))), "ts", kw)
					return alCat("get ", m, "() { return ", obj, ".", m, "; }")
				},
			)
			return xarTsSuperGettersLoop(alTail(raws), lab, tpset, env, stbl, kw, xarRevAppend(gets, acc))
		}
	}
}

// Render the member definitions of an impl as ordinary top-level functions under their per-impl
// names, which every target without overloading calls through.
func xarRenderImplBodies(ds any, env any, stbl any, lang any, acc XarStrlist) string {
	if (ds == nil) {
		return bytesConcat(reverse(acc))
	} else {
		return xarRenderImplBodies(
			alTail(ds),
			env,
			stbl,
			lang,
			alCons(xarRenderDefunEnv(alHead(ds), nil, env, stbl, lang), acc),
		)
	}
}

// Render the Rust `impl Trait for Type` items by emitting each member inside the block with its
// source name, so calls through the trait bound resolve to these associated functions.
func xarRenderImplRustItems(ds any, env any, stbl any, acc XarStrlist) string {
	if (ds == nil) {
		return bytesConcat(reverse(acc))
	} else {
		code := xarRenderDefunEnv(alHead(ds), nil, env, alPut(stbl, "__in_trait_impl", true), "rust")
		return xarRenderImplRustItems(alTail(ds), env, stbl, alCons(xarIndentBlock(code, "    "), acc))
	}
}

// Rendered name of one per-impl function defined in `imod`, as referenced from `emit-mod`.
func xarImplFnNameFor(raw string, imod any, emitMod any, lang string, kw any) string {
	base := xarSanitizeIdent(raw, lang, kw)
	if (alTruthy(xarStrEq2(lang, "py", "js")) && (!(imod == nil))) {
		return xarFixIdentHead(alCat(xarModFlatPfx(imod, lang, kw), "__", base), kw)
	} else if (alEqual(lang, "ts") && (!(imod == nil)) && (!(alEqual(imod, emitMod)))) {
		return alCat(xarFmtModPath(imod, "ts", kw), ".", base)
	} else {
		return base
	}
}

// Rust items of one impl: user members only (an inherited default is reached through the trait's
// own default method); a parameterized impl's type parameters are scoped and bounded around each
// member without being redeclared on it, since the `impl<...>` line declares them.
func xarRenderImplRustItemsOf(f any, env any, stbl any) string {
	cs := xarImplCons(f)
	ds := xarFilter(
		xarImplMembers(f),
		func(d any) any {
			return (!(alTruthy(xarImplMemberStubP(f, d))))
		},
	)
	st := func() any { if (cs == nil) { return stbl }; return alPut(func() any { if (stbl == nil) { return map[any]any{} }; return stbl }(), "__outer_tparams", cs) }()
	return xarRenderImplRustItems(ds, env, st, nil)
}

// Entries of a TypeScript impl object: lazy supertrait getters, then the impl's own members.
func xarTsImplEntries(f any, ty any, tbl any, tpset any, env any, stbl any, kw any) string {
	traw, _ty := xarImplHdr(f)
	tf := xarTraitFormOf(xarResolveTraitKeyEnv(traw, env, stbl), stbl)
	gets := func() any { if (tf == nil) { return nil }; return xarTsSuperGetters(f, tf, ty, tpset, env, stbl, kw) }()
	own := func() any { if (tbl == nil) { return nil }; return []any{xarImplObjEntries(tbl, nil)} }()
	return stringJoin(xarAppendFast(gets, own), ", ")
}

// Lowercased type-parameter names of a parameterized impl mapped to their rendered names.
func xarImplTpsetOf(tvars any, f any) any {
	return xarImplTpsetLoop(xarImplCons(f), tvars, map[any]any{})
}

// Rendered type-parameter names and constraint lists of a parameterized impl, plus the symbol table
// that resolves those parameters while its type and members render.
func xarImplTparams(f any, stbl any, lang string, kw any) (any, any, any) {
	cs := xarImplCons(f)
	tvars := xarMapList(
		cs,
		func(c any) any {
			return xarPascalIdent(stringDowncase(alStr(alHead(c))), kw)
		},
	)
	bounds := xarMapList(
		cs,
		func(c any) any {
			return xarMapList(
				alTail(c),
				func(b any) any {
					return stringDowncase(alStr(b))
				},
			)
		},
	)
	tpset := xarImplTpsetLoop(cs, tvars, map[any]any{})
	return tvars, bounds, func() any { if (cs == nil) { return stbl }; return xarStblWithTpset(stbl, tpset) }()
}

// Map each lowercased impl type parameter to its rendered name.
// local
func xarImplTpsetLoop(cs any, tvars any, m any) any {
	if ((cs == nil) || (tvars == nil)) {
		return m
	} else {
		return xarImplTpsetLoop(
			alTail(cs),
			alTail(tvars),
			alPut(m, stringDowncase(alStr(alHead(alHead(cs)))), alHead(tvars)),
		)
	}
}

// Rendered name of one per-impl function in a target, resolved through the active scope so a trait
// inside an inline module gets the same flattened module prefix its definitions carry.
func xarImplFnName(raw string, env any, stbl any, lang any, kw any) string {
	cm := func() any { if (env == nil) { return nil }; return xarEnvCurmod(env) }()
	return xarImplFnNameFor(raw, cm, cm, lang, kw)
}

// Pair every impl member with its canonical per-impl function name in `env` for the impl dictionary.
func xarImplMemberNamesIn(f any, tkey string, env any, lang any, kw any) XarStrlist {
	_traw, ty := xarImplHdr(f)
	cm := func() any { if (env == nil) { return nil }; return xarEnvCurmod(env) }()
	base := xarImplBaseRawIn(tkey, cm, ty)
	return xarMapList(
		xarImplMembers(f),
		func(d any) any {
			return xarImplFnNameFor(alCat(base, "-", stringDowncase(xarImplMemberName(d))), cm, cm, lang, kw)
		},
	)
}

// Format the `cmp: ord_i64_cmp` style member table one impl exposes, the shared body of the Python
// class, the frozen JavaScript object and the TypeScript dictionary.
func xarImplMemberTable(ds any, nms any, lang any, kw any, acc any) any {
	if (ds == nil) {
		return reverse(acc)
	} else {
		mn := xarSanitizeIdent(stringDowncase(xarImplMemberName(alHead(ds))), lang, kw)
		return xarImplMemberTable(alTail(ds), alTail(nms), lang, kw, alCons(alCons(mn, alHead(nms)), acc))
	}
}

// Emit Python `name = staticmethod(fn)` bindings for one impl.
func xarImplPyBinds(tbl any, acc XarStrlist) string {
	if (tbl == nil) {
		return bytesConcat(reverse(acc))
	} else {
		return xarImplPyBinds(
			alTail(tbl),
			alCons(alCat("    ", alHead(alHead(tbl)), " = staticmethod(", alTail(alHead(tbl)), ")\n"), acc),
		)
	}
}

// Emit `name: fn` object entries for one impl (JavaScript and TypeScript).
func xarImplObjEntries(tbl any, acc XarStrlist) string {
	if (tbl == nil) {
		return stringJoin(reverse(acc), ", ")
	} else {
		return xarImplObjEntries(
			alTail(tbl),
			alCons(alCat(alHead(alHead(tbl)), ": ", alTail(alHead(tbl))), acc),
		)
	}
}

// True when `f` is the last registered impl of its trait, the point at which the monomorphic
// forwarders covering every impl can be emitted.
func xarImplIsLastP(f any, impls any) bool {
	if (impls == nil) {
		return true
	} else if (alTail(impls) == nil) {
		return alEqual(f, alHead(impls))
	} else {
		return xarImplIsLastP(f, alTail(impls))
	}
}

// True when every byte of a rendered type name is identifier-safe, the condition for using it in a
// generated `isinstance` or `instanceof` test.
func xarIdentLikeP(s string) bool {
	return ((alLen(s) > 0) &&
		alEqual(s, xarLabelIdent(s)) &&
		(!((alAt(s, 0) >= 48) && (alAt(s, 0) <= 57))))
}

// Clone the identifier arguments of a Rust call that goes through a trait bound: an Alien value
// stays usable after it is passed, while Rust would move it out of the caller.
func xarRustCloneBoundArgs(vals any, acc XarStrlist) XarStrlist {
	if (vals == nil) {
		return reverse(acc)
	} else {
		return xarRustCloneBoundArgs(
			alTail(vals),
			alCons(func() any { if alTruthy(xarIdentLikeP(alHead(vals))) { return alCat(alHead(vals), ".clone()") }; return alHead(vals) }(), acc),
		)
	}
}

// Head label of a concrete impl type (`i64`, `list`, `point`), the part a runtime test keys on.
func xarTyHeadLabel(ty any) string {
	if symbolp(ty) {
		return stringDowncase(alStr(ty))
	} else if (pairp(ty) && symbolp(alHead(ty))) {
		return stringDowncase(alStr(alHead(ty)))
	} else {
		return ""
	}
}

// Extract the lowercased element type head of a parameterized container (`(vec i64 3)` -> `"i64"`),
// or `""` when untyped or not a sequence container.
func xarTyElemHead(ty any) string {
	if (pairp(ty) && symbolp(alHead(ty)) && pairp(alTail(ty))) {
		_isb, hn := xarStripBang(stringDowncase(alStr(alHead(ty))))
		if (alEqual(hn, "vec") || alEqual(hn, "pvec") || alEqual(hn, "list")) {
			return xarTyHeadLabel(alHead(alTail(ty)))
		} else {
			return ""
		}
	} else {
		return ""
	}
}

// Append a Python first-element type check for typed sequence containers so `(vec i64 4)` and
// `(f64-vec 4)` stay disjoint regardless of impl declaration order.
func xarPyElemGuard(base string, vn string, elem string) string {
	if alEqual(elem, "f64") {
		return alCat(base, " and (len(", vn, ") == 0 or isinstance(", vn, "[0], float))")
	} else if alEqual(elem, "i64") {
		return alCat(base, " and (len(", vn, ") == 0 or (isinstance(", vn, "[0], int) and not isinstance(", vn, "[0], bool)))")
	} else if alEqual(elem, "str") {
		return alCat(base, " and (len(", vn, ") == 0 or isinstance(", vn, "[0], str))")
	} else if alEqual(elem, "bool") {
		return alCat(base, " and (len(", vn, ") == 0 or ", vn, "[0] is None or isinstance(", vn, "[0], bool))")
	} else if alEqual(elem, "sym") {
		return alCat(base, " and (len(", vn, ") == 0 or isinstance(", vn, "[0], _AlSym))")
	} else {
		return base
	}
}

// Append an optional length guard for sized vector types in Python, JS, and TS dispatchers.
func xarImplLenGuard(base string, vn string, vlen int64, lang string) string {
	if (vlen < 0) {
		return base
	} else if alEqual(lang, "py") {
		return alCat(base, " and len(", vn, ") == ", alStr(vlen))
	} else {
		return alCat(base, " && ", vn, ".length === ", alStr(vlen))
	}
}

// Resolve a concrete impl type head label (`point`, `color`, `m/color`) to its canonical struct or
// ADT key in `stbl` (handling current module, import aliases, and unqualified imports), or `nil`.
func xarImplResolveTkey(tlab string, env any, stbl any) any {
	if ((stbl == nil) || (alLen(tlab) == 0)) {
		return nil
	} else {
		n := alLen(tlab)
		sl := xarLastSlashLoop(tlab, 0, n, -1)
		if ((sl > 0) && (alWrap((sl + 1)) < n)) {
			pfx := stringDowncase(alSub(tlab, 0, sl))
			meml := stringDowncase(alSub(tlab, alWrap((sl + 1)), n))
			al := func() any { if (env == nil) { return nil }; return xarEnvAliases(env) }()
			tm := func() any { if (al == nil) { return pfx }; return alMapGetOr(al, pfx, pfx) }()
			qk := alCat(tm, "/", meml)
			if (alHas(stbl, alCat("__is_struct_", qk)) || alHas(stbl, alCat("__adt_vraws_", qk))) {
				return qk
			} else {
				return nil
			}
		} else {
			cm := func() any { if (env == nil) { return nil }; return xarEnvCurmod(env) }()
			uq := func() any { if (env == nil) { return nil }; return xarEnvUnqual(env) }()
			tm := func() any { if (uq == nil) { return nil }; return alGet(uq, tlab) }()
			ck := func() any { if (cm == nil) { return nil }; return alCat(cm, "/", tlab) }()
			uk := func() any { if (tm == nil) { return nil }; return alCat(tm, "/", tlab) }()
			if ((!(ck == nil)) &&
				(alHas(stbl, alCat("__is_struct_", ck)) || alHas(stbl, alCat("__adt_vraws_", ck)))) {
				return ck
			} else if ((!(uk == nil)) &&
				(alHas(stbl, alCat("__is_struct_", uk)) || alHas(stbl, alCat("__adt_vraws_", uk)))) {
				return uk
			} else if (alHas(stbl, alCat("__is_struct_", tlab)) || alHas(stbl, alCat("__adt_vraws_", tlab))) {
				return tlab
			} else {
				return nil
			}
		}
	}
}

// Recognize primitive JS/TS type keywords that are never valid right-hand operands of `instanceof`.
func xarJsPrimTynameP(s string) bool {
	return (alEqual(s, "string") ||
		alEqual(s, "number") ||
		alEqual(s, "boolean") ||
		alEqual(s, "bigint") ||
		alEqual(s, "symbol") ||
		alEqual(s, "object") ||
		alEqual(s, "unknown") ||
		alEqual(s, "any") ||
		alEqual(s, "void") ||
		alEqual(s, "never") ||
		alEqual(s, "null") ||
		alEqual(s, "undefined"))
}

// Extract the declaring module prefix of a resolved struct/ADT key (`geo/color` -> `"geo"`),
// returning `nil` for top-level types (including bar-escaped slash names like `|V/a|`).
func xarTkeyMod(tkey string, stbl any) any {
	sl := xarLastSlashLoop(tkey, 0, alLen(tkey), -1)
	if ((sl > 0) &&
		(alWrap((sl + 1)) < alLen(tkey)) &&
		alTruthy(xarModHasTypeP(alSub(tkey, 0, sl), alSub(tkey, alWrap((sl + 1)), alLen(tkey)), stbl))) {
		return alSub(tkey, 0, sl)
	} else {
		return nil
	}
}

// Render the Python class names of one ADT's variants for an `isinstance(x, (...))` guard.
func xarPyAdtVariantNames(vraws any, tmod any, env any, stbl any, kw any, acc any) any {
	if (!pairp(vraws)) {
		return reverse(acc)
	} else {
		vraw := alHead(vraws)
		qname := func() any { if (tmod == nil) { return vraw }; return alCat(tmod, "/", vraw) }()
		nm := xarLookupPascalIn(qname, env, stbl, kw, "py")
		return xarPyAdtVariantNames(alTail(vraws), tmod, env, stbl, kw, alCons(nm, acc))
	}
}

// Build a JS/TS tag-discriminant test checking `vn.<dtag> === "<Variant>"` across every variant
// of a declared ADT, honoring flattened module tags in JS and namespace-local tags in TS.
func xarJsAdtTagChecks(vraws any, tmod any, vn string, dtag string, lang string, env any, stbl any, kw any, acc any) any {
	if (!pairp(vraws)) {
		return reverse(acc)
	} else {
		vraw := alHead(vraws)
		cname := func() any {
			if alEqual(lang, "ts") {
				qlow := func() any { if (tmod == nil) { return stringDowncase(vraw) }; return alCat(tmod, "/", stringDowncase(vraw)) }()
				hit := func() any { if (stbl == nil) { return nil }; return alGet(stbl, alCat("__pascal_", qlow)) }()
				base := func() any { if (hit == nil) { return xarPascalLoop(vraw, 0, alLen(vraw), true, nil) }; return hit }()
				return xarFixIdentHead(base, kw)
			} else {
				return xarLookupPascalIn(
					func() any { if (tmod == nil) { return vraw }; return alCat(tmod, "/", vraw) }(),
					env,
					stbl,
					kw,
					lang,
				)
			}
		}()
		return xarJsAdtTagChecks(
			alTail(vraws),
			tmod,
			vn,
			dtag,
			lang,
			env,
			stbl,
			kw,
			alCons(alCat(vn, ".", dtag, " === \"", cname, "\""), acc),
		)
	}
}

// Lexicographical byte-order less-than comparison on strings, used to canonicalize TS struct field sets.
func xarStrLtLoop(a string, b string, i int64) bool {
	if (i >= alLen(b)) {
		return nil
	} else if (i >= alLen(a)) {
		return true
	} else if (alAt(a, i) < alAt(b, i)) {
		return true
	} else if (alAt(a, i) > alAt(b, i)) {
		return nil
	} else {
		return xarStrLtLoop(a, b, alWrap((i + 1)))
	}
}

// Insert a string into an ascending-sorted list without duplicates.
func xarStrInsertSorted(s string, xs any) any {
	if (xs == nil) {
		return []any{s}
	} else if alEqual(s, alHead(xs)) {
		return xs
	} else if alTruthy(xarStrLtLoop(s, alHead(xs), 0)) {
		return alCons(s, xs)
	} else {
		return alCons(alHead(xs), xarStrInsertSorted(s, alTail(xs)))
	}
}

// Sort and deduplicate the sanitized TypeScript field names of a declared struct.
func xarTsSortFieldNames(fnames any, kw any, acc any) any {
	if (!pairp(fnames)) {
		return acc
	} else {
		raw := func() any { if symbolp(alHead(fnames)) { return alStr(alHead(fnames)) }; return alHead(fnames) }()
		fnm := xarSanitizeIdent(raw, "ts", kw)
		return xarTsSortFieldNames(alTail(fnames), kw, xarStrInsertSorted(fnm, acc))
	}
}

// Canonical sorted field-name set signature for a TypeScript struct entry (or `nil` for non-structs),
// used to detect indistinguishable structural interfaces across multi-impl trait dispatchers.
func xarTsEntryStructSig(e any, env any, stbl any) any {
	eenv := alVecGetOr(e, 5, env)
	tlab := alAt(e, 1)
	tkey := xarImplResolveTkey(tlab, eenv, stbl)
	if ((!(tkey == nil)) && alHas(stbl, alCat("__is_struct_", tkey))) {
		kw := func() any { if (eenv == nil) { return nil }; return xarEnvKw(eenv) }()
		fnames := alGet(stbl, tkey)
		sorted := xarTsSortFieldNames(fnames, kw, nil)
		return alCat("S:", stringJoin(sorted, ","))
	} else {
		return nil
	}
}

// Map each TypeScript struct field-set signature across `entries` to the list of struct type names
// sharing that exact structural shape.
func xarTsCollectStructSigs(entries any, env any, stbl any, acc any) any {
	if (!pairp(entries)) {
		return acc
	} else {
		e := alHead(entries)
		sig := xarTsEntryStructSig(e, env, stbl)
		return xarTsCollectStructSigs(
			alTail(entries),
			env,
			stbl,
			func() any { if (sig == nil) { return acc }; return alPut(acc, sig, alCons(alAt(e, 2), alMapGetOr(acc, sig, nil))) }(),
		)
	}
}

// Partition TypeScript forwarder entries into unambiguous entries and deduplicated ambiguous struct
// field-set groups `(vec representative-entry type-names)` so colliding structs never dispatch silently.
func xarTsSplitAmbigStructs(entries any, sigmap any, env any, stbl any, seen any, accOk any, accAmb any) (any, any) {
	if (!pairp(entries)) {
		return reverse(accOk), reverse(accAmb)
	} else {
		e := alHead(entries)
		sig := xarTsEntryStructSig(e, env, stbl)
		hit := func() any { if (sig == nil) { return nil }; return alGet(sigmap, sig) }()
		isAmb := (pairp(hit) && pairp(alTail(hit)))
		if (!alTruthy(isAmb)) {
			return xarTsSplitAmbigStructs(alTail(entries), sigmap, env, stbl, seen, alCons(e, accOk), accAmb)
		} else if alHas(seen, sig) {
			return xarTsSplitAmbigStructs(alTail(entries), sigmap, env, stbl, seen, accOk, accAmb)
		} else {
			return xarTsSplitAmbigStructs(
				alTail(entries),
				sigmap,
				env,
				stbl,
				alPut(seen, sig, true),
				accOk,
				alCons([]any{e, reverse(hit)}, accAmb),
			)
		}
	}
}

// Emit fail-closed TypeScript guards for struct impls sharing identical erased field-name sets.
func xarTsAmbigClauses(nm string, ambigs any, vn string, env any, stbl any, acc XarStrlist) string {
	if (!pairp(ambigs)) {
		return bytesConcat(reverse(acc))
	} else {
		g := alHead(ambigs)
		e := alAt(g, 0)
		eenv := alVecGetOr(e, 5, env)
		names := stringJoin(alAt(g, 1), ", ")
		test := xarImplTypeTestEx(alAt(e, 1), alAt(e, 3), alAt(e, 4), vn, "ts", alAt(e, 2), eenv, stbl)
		msg := xarEscapeStr(alCat("ambiguous TypeScript struct dispatch for ", nm, ": ", names, " share identical fields (Alien resolves this statically)"))
		return xarTsAmbigClauses(
			nm,
			alTail(ambigs),
			vn,
			env,
			stbl,
			alCons(alCat("  if (", test, ") {\n    throw new Error(", msg, ");\n  }\n"), acc),
		)
	}
}

// Build TypeScript `"field" in x` property checks for every field of a declared struct interface.
func xarTsStructInChecks(fnames any, vn string, kw any, acc any) any {
	if (!pairp(fnames)) {
		return reverse(acc)
	} else {
		raw := func() any { if symbolp(alHead(fnames)) { return alStr(alHead(fnames)) }; return alHead(fnames) }()
		fnm := xarSanitizeIdent(raw, "ts", kw)
		return xarTsStructInChecks(alTail(fnames), vn, kw, alCons(alCat("\"", fnm, "\" in ", vn), acc))
	}
}

// Runtime test a dispatching forwarder uses for one impl's concrete type (including primitives,
// symbols, nil-inclusive booleans, structs, ADTs, primitive vectors, maps, and length-indexed
// vectors), or `""` when the type has no cheap test and becomes the fallback clause.
func xarImplTypeTestEx(tlab string, vlen int64, elem string, vn string, lang string, tystr string, env any, stbl any) string {
	kw := func() any { if (env == nil) { return nil }; return xarEnvKw(env) }()
	tkey := xarImplResolveTkey(tlab, env, stbl)
	vraws := func() any { if (tkey == nil) { return nil }; return alGet(stbl, alCat("__adt_vraws_", tkey)) }()
	isStruct := ((!(tkey == nil)) && alHas(stbl, alCat("__is_struct_", tkey)))
	if alEqual(lang, "py") {
		if alTruthy(xarPjtrMStrIn(tlab, "int", "num", "number")) {
			if alTruthy(xarStrEq2(tlab, "num", "number")) {
				return alCat("isinstance(", vn, ", (int, float)) and not isinstance(", vn, ", bool)")
			} else {
				return alCat("isinstance(", vn, ", int) and not isinstance(", vn, ", bool)")
			}
		} else if alTruthy(xarPjtrMStrIn(tlab, "bool", "i64", "f64", "str", "sym", "map")) {
			return xarPjtrMStrCase(
				tlab,
				"bool"(alCat("(", vn, " is None or isinstance(", vn, ", bool))")),
				"i64"(alCat("isinstance(", vn, ", int) and not isinstance(", vn, ", bool)")),
				"f64"(alCat("isinstance(", vn, ", float)")),
				"str"(alCat("isinstance(", vn, ", str)")),
				"sym"(alCat("isinstance(", vn, ", _AlSym)")),
				else_(alCat("isinstance(", vn, ", dict)")),
			)
		} else if alTruthy(xarPjtrMStrIn(tlab, "f64-vec", "f32-vec")) {
			return xarPyElemGuard(xarImplLenGuard(alCat("isinstance(", vn, ", list)"), vn, vlen, "py"), vn, "f64")
		} else if alTruthy(xarPjtrMStrIn(tlab, "i64-vec", "i32-vec", "u8-vec")) {
			return xarPyElemGuard(xarImplLenGuard(alCat("isinstance(", vn, ", list)"), vn, vlen, "py"), vn, "i64")
		} else if alTruthy(xarPjtrMStrIn(tlab, "list", "vec", "pvec")) {
			return xarPyElemGuard(xarImplLenGuard(alCat("isinstance(", vn, ", list)"), vn, vlen, "py"), vn, elem)
		} else if (!(vraws == nil)) {
			tmod := xarTkeyMod(tkey, stbl)
			cls := xarPyAdtVariantNames(vraws, tmod, env, stbl, kw, nil)
			if (cls == nil) {
				return ""
			} else if (alTail(cls) == nil) {
				return alCat("isinstance(", vn, ", ", alHead(cls), ")")
			} else {
				return alCat("isinstance(", vn, ", (", stringJoin(cls, ", "), "))")
			}
		} else if alTruthy(xarIdentLikeP(tystr)) {
			return alCat("isinstance(", vn, ", ", tystr, ")")
		} else {
			return ""
		}
	} else if alTruthy(xarPjtrMStrIn(tlab, "int", "num", "number")) {
		if alTruthy(xarStrEq2(tlab, "num", "number")) {
			return alCat("(typeof ", vn, " === \"bigint\" || typeof ", vn, " === \"number\")")
		} else {
			return alCat("typeof ", vn, " === \"bigint\"")
		}
	} else if alTruthy(xarPjtrMStrIn(tlab, "bool", "i64", "f64", "str", "sym", "map")) {
		return xarPjtrMStrCase(
			tlab,
			"bool"(alCat("(", vn, " === null || typeof ", vn, " === \"boolean\")")),
			"i64"(alCat("typeof ", vn, " === \"bigint\"")),
			"f64"(alCat("typeof ", vn, " === \"number\"")),
			"str"(alCat("typeof ", vn, " === \"string\"")),
			"sym"(alCat("typeof ", vn, " === \"symbol\"")),
			else_(alCat(vn, " instanceof Map")),
		)
	} else if alTruthy(xarPjtrMStrIn(tlab, "f64-vec", "f32-vec", "i32-vec", "u8-vec")) {
		ct := xarPjtrMStrCase(
			tlab,
			"f64-vec"("Float64Array"),
			"f32-vec"("Float32Array"),
			"i32-vec"("Int32Array"),
			else_("Uint8Array"),
		)
		return xarImplLenGuard(alCat(vn, " instanceof ", ct), vn, vlen, lang)
	} else if alTruthy(xarPjtrMStrIn(tlab, "i64-vec", "list", "vec", "pvec")) {
		return xarImplLenGuard(alCat("Array.isArray(", vn, ")"), vn, vlen, lang)
	} else if (!(vraws == nil)) {
		tmod := xarTkeyMod(tkey, stbl)
		dtag := alMapGetOr(stbl, alCat("__adt_dtag_", tkey), "tag")
		chks := xarJsAdtTagChecks(vraws, tmod, vn, dtag, lang, env, stbl, kw, nil)
		if (chks == nil) {
			return ""
		} else if (alTail(chks) == nil) {
			return alCat("(", vn, " !== null && typeof ", vn, " === \"object\" && ", alHead(chks), ")")
		} else {
			return alCat("(", vn, " !== null && typeof ", vn, " === \"object\" && (", stringJoin(chks, " || "), "))")
		}
	} else if (alEqual(lang, "ts") && alTruthy(isStruct)) {
		fnames := alGet(stbl, tkey)
		inchks := xarTsStructInChecks(fnames, vn, kw, nil)
		nf := xarProperListLen(fnames)
		if (inchks == nil) {
			return alCat("(", vn, " !== null && typeof ", vn, " === \"object\" && !Array.isArray(", vn, ") && !(", vn, " instanceof Map) && Object.keys(", vn, ").length === 0)")
		} else {
			return alCat("(", vn, " !== null && typeof ", vn, " === \"object\" && !Array.isArray(", vn, ") && ", stringJoin(inchks, " && "), " && Object.keys(", vn, ").length === ", alStr(nf), ")")
		}
	} else if (alEqual(lang, "js") && alTruthy(xarIdentLikeP(tystr)) && (!alTruthy(xarJsPrimTynameP(tystr)))) {
		return alCat(vn, " instanceof ", tystr)
	} else {
		return ""
	}
}

// Split dispatcher entries into those carrying a cheap runtime test and those without one.
func xarSplitTestable(entries any, lang string, vn string, env any, stbl any, accT any, accU any) (any, any) {
	if (entries == nil) {
		return reverse(accT), reverse(accU)
	} else {
		e := alHead(entries)
		eenv := alVecGetOr(e, 5, env)
		tst := xarImplTypeTestEx(alAt(e, 1), alAt(e, 3), alAt(e, 4), vn, lang, alAt(e, 2), eenv, stbl)
		if (alLen(tst) == 0) {
			return xarSplitTestable(alTail(entries), lang, vn, env, stbl, accT, alCons(e, accU))
		} else {
			return xarSplitTestable(alTail(entries), lang, vn, env, stbl, alCons(e, accT), accU)
		}
	}
}

// Order dispatcher entries so every testable impl is checked before the single untestable impl that
// becomes the catch-all clause (a catch-all must never shadow a guarded one), with a `num` impl tested
// after the `int`/`i64`/`f64` impls whose values it also accepts.
func xarOrderEntries(entries any, lang string, vn string, env any, stbl any) any {
	tst0, unt := xarSplitTestable(entries, lang, vn, env, stbl, nil, nil)
	tst := xarNumImplsLast(
		tst0,
		func(e any) any {
			return alAt(e, 1)
		},
	)
	if (unt == nil) {
		return tst
	} else {
		return xarAppendFast(tst, []any{alHead(unt)})
	}
}

// Check whether an impl defines a given trait method.
func xarImplHasMemberP(f any, mlow string) bool {
	return (!(xarFilter(
		xarImplMembers(f),
		func(d any) any {
			return alEqual(stringDowncase(xarImplMemberName(d)), mlow)
		},
	) == nil))
}

// Collect `(function-name head-label rendered-type sized-len elem-head impl-env)` for every impl record
// defining one trait method, using each impl's own module scope for function names and type guards.
func xarImplEntriesFor(mlow string, tkey string, recs any, lang any, kw any, env any, emitMod any, stbl any, acc any) any {
	if (recs == nil) {
		return reverse(acc)
	} else {
		rec := alHead(recs)
		f := xarImplRecForm(rec)
		imod := xarImplRecMod(rec)
		ienv := xarImplRecEnv(rec, env)
		_traw, ty := xarImplHdr(f)
		return xarImplEntriesFor(
			mlow,
			tkey,
			alTail(recs),
			lang,
			kw,
			env,
			emitMod,
			stbl,
			func() any {
				if alTruthy(xarImplHasMemberP(f, mlow)) {
					return alCons([]any{
						xarImplFnNameFor(alCat(xarImplBaseRawIn(tkey, imod, ty), "-", mlow), imod, emitMod, lang, kw),
						xarTyHeadLabel(ty),
						xarRenderTypeIn(ty, lang, kw, ienv, xarStblRustDyn(stbl, lang)),
						xarTySizedLen(ty),
						xarTyElemHead(ty),
						ienv,
					}, acc)
				} else {
					return acc
				}
			}(),
		)
	}
}

// Index of the parameter a trait method dispatches on: the first one declared with the trait's own
// type variable, or -1 when the header names none (such a method cannot be dispatched on).
func xarTraitDispatchIdxLoop(params any, tyvar string, i int64) int64 {
	if (!pairp(params)) {
		return -1
	} else {
		_ps, hasTy, ty := xarSplitTypedItem(alHead(params))
		if (alTruthy(hasTy) && symbolp(ty) && alEqual(stringDowncase(alStr(ty)), tyvar)) {
			return i
		} else {
			return xarTraitDispatchIdxLoop(alTail(params), tyvar, alWrap((i + 1)))
		}
	}
}

// Dispatch parameter index of one trait method, read from the trait declaration when it is in scope.
func xarTraitDispatchIdx(mlow string, tf any) int64 {
	if (tf == nil) {
		return 0
	} else {
		_tr, tyvar := xarTraitHdr(tf)
		decls := xarFilter(
			xarTraitMethods(tf),
			func(d any) any {
				return alEqual(stringDowncase(alStr(alHead(d))), mlow)
			},
		)
		if ((decls == nil) || alEqual(tyvar, "")) {
			return -1
		} else {
			return xarTraitDispatchIdxLoop(alHead(alTail(alHead(decls))), tyvar, 0)
		}
	}
}

// Parameter names a forwarder declares, read from the trait method header when it is in scope and
// from the defining impl member otherwise.
func xarForwarderParams(mlow string, tf any, impls any, env any, stbl any, lang any, kw any) any {
	decls := func() any {
		if (tf == nil) {
			return nil
		} else {
			return xarFilter(
				xarTraitMethods(tf),
				func(d any) any {
					return alEqual(stringDowncase(alStr(alHead(d))), mlow)
				},
			)
		}
	}()
	params := func() any {
		if (!(decls == nil)) {
			return alHead(alTail(alHead(decls)))
		} else {
			ds := func() any {
				if (impls == nil) {
					return nil
				} else {
					return xarFilter(
						xarImplMembers(alHead(impls)),
						func(d any) any {
							return alEqual(stringDowncase(xarImplMemberName(d)), mlow)
						},
					)
				}
			}()
			if (ds == nil) {
				return nil
			} else {
				return alHead(alTail(alTail(alHead(ds))))
			}
		}
	}()
	pn, _pt := xarPrepStructFieldsIn(params, env, stbl, lang, kw, nil, nil)
	return pn
}

// Emit the dispatch clauses of a multi-impl forwarder; unless `force-guard` is set, the last entry
// stays unguarded so the forwarder always resolves to some impl.
func xarForwarderClauses(entries any, pstr string, vn string, lang string, forceGuard bool, env any, stbl any, acc XarStrlist) string {
	if (entries == nil) {
		return bytesConcat(reverse(acc))
	} else {
		e := alHead(entries)
		eenv := alVecGetOr(e, 5, env)
		last := ((!alTruthy(forceGuard)) && (alTail(entries) == nil))
		test := func() any { if alTruthy(last) { return "" }; return xarImplTypeTestEx(alAt(e, 1), alAt(e, 3), alAt(e, 4), vn, lang, alAt(e, 2), eenv, stbl) }()
		call := alCat(alAt(e, 0), "(", pstr, ")")
		return xarForwarderClauses(
			alTail(entries),
			pstr,
			vn,
			lang,
			forceGuard,
			env,
			stbl,
			alCons(func() any {
				if alEqual(lang, "py") {
					if (alLen(test) == 0) {
						return alCat("    return ", call, "\n")
					} else {
						return alCat("    if ", test, ":\n        return ", call, "\n")
					}
				} else {
					if (alLen(test) == 0) {
						return alCat("  return ", call, ";\n")
					} else {
						return alCat("  if (", test, ") {\n    return ", call, ";\n  }\n")
					}
				}
			}(), acc),
		)
	}
}

// Render the monomorphic forwarder for one trait method: a direct alias when a single impl provides
// it, a first-argument type dispatch when several do, and fail-closed errors in TypeScript whenever
// multiple struct impls share identical erased field-name sets; `ts-lhs` when non-empty emits an
// assignment `(mod as any).nm = ...` for cross-namespace TypeScript impls.
func xarRenderForwarderEx(nm string, entries0 any, pns XarStrlist, lang string, didx int64, tsLhs string, env any, stbl any) string {
	note := "Alien resolves this trait method statically; this view forwards to the impls."
	vn := func() any { if ((didx < 0) || (didx >= xarProperListLen(pns))) { return "" }; return nth(didx, pns) }()
	useAssign := (alEqual(lang, "ts") && (alLen(tsLhs) > 0))
	if (alEqual(lang, "ts") && (!(alEqual(vn, ""))) && pairp(alTail(entries0))) {
		sigmap := xarTsCollectStructSigs(entries0, env, stbl, map[any]any{})
		okEntries, ambigs := xarTsSplitAmbigStructs(entries0, sigmap, env, stbl, map[any]any{}, nil, nil)
		if (!(ambigs == nil)) {
			tst, unt := xarSplitTestable(okEntries, "ts", vn, env, stbl, nil, nil)
			pstr := stringJoin(pns, ", ")
			okCode := xarForwarderClauses(tst, pstr, vn, "ts", true, env, stbl, nil)
			ambCode := xarTsAmbigClauses(nm, ambigs, vn, env, stbl, nil)
			tailCode := func() any { if (unt == nil) { return alCat("  throw new Error(", xarEscapeStr(alCat("no matching impl for ", nm)), ");\n") }; return alCat("  return ", alAt(alHead(unt), 0), "(", pstr, ");\n") }()
			if alTruthy(useAssign) {
				return alCat("// ", note, "\n", tsLhs, " = function(", xarTsAnyParams(pns, nil), "): any {\n", okCode, ambCode, tailCode, "};\n\n")
			} else {
				return alCat("// ", note, "\nexport function ", nm, "(", xarTsAnyParams(pns, nil), "): any {\n", okCode, ambCode, tailCode, "}\n\n")
			}
		} else {
			entries := xarOrderEntries(entries0, lang, vn, env, stbl)
			if (alTail(entries) == nil) {
				if alTruthy(useAssign) {
					return alCat("// ", note, "\n", tsLhs, " = ", alAt(alHead(entries), 0), ";\n\n")
				} else {
					return alCat("// ", note, "\nexport const ", nm, " = ", alAt(alHead(entries), 0), ";\n\n")
				}
			} else {
				pstr := stringJoin(pns, ", ")
				body := xarForwarderClauses(entries, pstr, vn, lang, nil, env, stbl, nil)
				if alTruthy(useAssign) {
					return alCat("// ", note, "\n", tsLhs, " = function(", xarTsAnyParams(pns, nil), "): any {\n", body, "};\n\n")
				} else {
					return alCat("// ", note, "\nexport function ", nm, "(", xarTsAnyParams(pns, nil), "): any {\n", body, "}\n\n")
				}
			}
		}
	} else {
		entries := func() any { if alEqual(vn, "") { return []any{alHead(entries0)} }; return xarOrderEntries(entries0, lang, vn, env, stbl) }()
		if (alTail(entries) == nil) {
			if alEqual(lang, "py") {
				return alCat("# ", note, "\n", nm, " = ", alAt(alHead(entries), 0), "\n\n")
			} else if alTruthy(useAssign) {
				return alCat("// ", note, "\n", tsLhs, " = ", alAt(alHead(entries), 0), ";\n\n")
			} else if alEqual(lang, "ts") {
				return alCat("// ", note, "\nexport const ", nm, " = ", alAt(alHead(entries), 0), ";\n\n")
			} else {
				return alCat("// ", note, "\nconst ", nm, " = ", alAt(alHead(entries), 0), ";\n\n")
			}
		} else {
			pstr := stringJoin(pns, ", ")
			body := xarForwarderClauses(entries, pstr, vn, lang, nil, env, stbl, nil)
			if alEqual(lang, "py") {
				return alCat("# ", note, "\ndef ", nm, "(", pstr, "):\n", body, "\n")
			} else if alTruthy(useAssign) {
				return alCat("// ", note, "\n", tsLhs, " = function(", xarTsAnyParams(pns, nil), "): any {\n", body, "};\n\n")
			} else if alEqual(lang, "ts") {
				return alCat("// ", note, "\nexport function ", nm, "(", xarTsAnyParams(pns, nil), "): any {\n", body, "}\n\n")
			} else {
				return alCat("// ", note, "\nfunction ", nm, "(", pstr, ") {\n", body, "}\n\n")
			}
		}
	}
}

// Type every forwarder parameter `any` in TypeScript, since one forwarder spans several impls.
func xarTsAnyParams(pns XarStrlist, acc XarStrlist) string {
	if (pns == nil) {
		return stringJoin(reverse(acc), ", ")
	} else {
		return xarTsAnyParams(alTail(pns), alCons(alCat(alHead(pns), ": any"), acc))
	}
}

// Method names a trait exposes, read from the declaration when it is in scope and from the first
// impl otherwise.
func xarTraitMethodLows(tf any, impls any) any {
	if (tf == nil) {
		if (impls == nil) {
			return nil
		} else {
			return xarMapList(
				xarImplMembers(alHead(impls)),
				func(d any) any {
					return stringDowncase(xarImplMemberName(d))
				},
			)
		}
	} else {
		return xarMapList(
			xarTraitMethods(tf),
			func(d any) any {
				return stringDowncase(alStr(alHead(d)))
			},
		)
	}
}

// Qualified forwarder identifier for a trait method in Py/JS (`m__cmp` when declared in module `m`),
// or bare identifier in TS/Rust where the enclosing namespace qualifies it.
func xarTraitFwdIdent(mlow string, tmod any, lang string, kw any) string {
	base := xarSanitizeIdent(mlow, lang, kw)
	if ((!(tmod == nil)) && alTruthy(xarStrEq2(lang, "py", "js"))) {
		return xarFixIdentHead(alCat(xarModFlatPfx(tmod, lang, kw), "__", base), kw)
	} else {
		return base
	}
}

// Emit every monomorphic forwarder of a trait once all its impls are known, skipping any method
// name the trait's module already defines as an ordinary function.
func xarRenderTraitForwardersLoop(mlows any, tkey string, tf any, recs any, impls any, env any, emitMod any, tsAssign bool, stbl any, lang any, kw any, acc XarStrlist) string {
	if (mlows == nil) {
		return bytesConcat(reverse(acc))
	} else {
		mlow := alHead(mlows)
		tmod := xarKeyMod(tkey)
		entries := xarImplEntriesFor(mlow, tkey, recs, lang, kw, env, emitMod, stbl, nil)
		skip := ((entries == nil) || (!(alTruthy(xarTraitOwnsMethodP(tkey, mlow, stbl)))))
		nm := xarTraitFwdIdent(mlow, tmod, lang, kw)
		tsLhs := func() any { if (alTruthy(tsAssign) && (!(tmod == nil))) { return alCat("(", xarFmtModPath(tmod, "ts", kw), " as any).", nm) }; return "" }()
		code := func() any {
			if alTruthy(skip) {
				return ""
			} else {
				return xarRenderForwarderEx(
					nm,
					entries,
					xarForwarderParams(mlow, tf, impls, env, stbl, lang, kw),
					lang,
					xarTraitDispatchIdx(mlow, tf),
					tsLhs,
					env,
					stbl,
				)
			}
		}()
		return xarRenderTraitForwardersLoop(
			alTail(mlows),
			tkey,
			tf,
			recs,
			impls,
			env,
			emitMod,
			tsAssign,
			stbl,
			lang,
			kw,
			func() any { if (alLen(code) == 0) { return acc }; return alCons(code, acc) }(),
		)
	}
}

// Monomorphic forwarders for one trait, emitted beside its last impl so bare and qualified
// trait-method calls resolve in Py/JS/TS across both same-module and cross-module impls.
func xarRenderTraitForwarders(tkey string, env any, stbl any, lang any) string {
	tf := xarTraitFormOf(tkey, stbl)
	recs := xarTraitImplRecs(tkey, stbl)
	impls := xarTraitImpls(tkey, stbl)
	kw := xarEnvKw(env)
	tmod := xarKeyMod(tkey)
	cm := xarEnvCurmod(env)
	tsWrapNs := (alEqual(lang, "ts") && (cm == nil) && (!(tmod == nil)))
	tsAssign := (alEqual(lang, "ts") && (!(cm == nil)) && (!(tmod == nil)) && (!(alEqual(cm, tmod))))
	emitMod := cm
	body := xarRenderTraitForwardersLoop(
		xarTraitMethodLows(tf, impls),
		tkey,
		tf,
		recs,
		impls,
		env,
		emitMod,
		tsAssign,
		stbl,
		lang,
		kw,
		nil,
	)
	if (alTruthy(tsWrapNs) && (alLen(body) > 0)) {
		return alCat("export namespace ", xarFmtModPath(tmod, "ts", kw), " {\n", xarIndentBlock(body, "  "), "}\n\n")
	} else {
		return body
	}
}

// Render the Rust forwarders of a trait: a generic free function per declared method, bounded by the
// trait so a bare trait-method call resolves for every impl, and a concrete forwarder when only an
// impl is in scope or a single impl provides a method no argument dispatches on (nothing could infer
// the generic's type parameter at a call).
func xarRustTraitFwdLoop(mlows any, tkey string, tf any, recs any, env any, stbl any, kw any, acc XarStrlist) string {
	if (mlows == nil) {
		return bytesConcat(reverse(acc))
	} else {
		mlow := alHead(mlows)
		defs := xarFilter(
			recs,
			func(r any) any {
				return xarImplHasMemberP(xarImplRecForm(r), mlow)
			},
		)
		decls := func() any {
			if (tf == nil) {
				return nil
			} else {
				return xarFilter(
					xarTraitMethods(tf),
					func(d any) any {
						return alEqual(stringDowncase(alStr(alHead(d))), mlow)
					},
				)
			}
		}()
		return xarRustTraitFwdLoop(
			alTail(mlows),
			tkey,
			tf,
			recs,
			env,
			stbl,
			kw,
			func() any {
				if ((defs == nil) || (!(alTruthy(xarTraitOwnsMethodP(tkey, mlow, stbl))))) {
					return acc
				} else if ((!(decls == nil)) && (alTail(defs) == nil) && (xarTraitDispatchIdxs(mlow, tf) == nil)) {
					return alCons(xarRustConcreteForwarder(mlow, tkey, alHead(defs), env, stbl, kw), acc)
				} else if (!(decls == nil)) {
					return alCons(xarRustGenericForwarder(mlow, alHead(decls), tf, tkey, env, stbl, kw), acc)
				} else if (!(alTail(defs) == nil)) {
					return acc
				} else {
					return alCons(xarRustConcreteForwarder(mlow, tkey, alHead(defs), env, stbl, kw), acc)
				}
			}(),
		)
	}
}

// Emit the generic Rust forwarder of one declared trait method, taking its implementing arguments as
// a bounded type parameter and calling the method through that bound.
func xarRustGenericForwarder(mlow string, decl any, tf any, tkey string, env any, stbl any, kw any) string {
	_tr, tyvar := xarTraitHdr(tf)
	tv := func() any { if alEqual(tyvar, "") { return "A" }; return xarPascalIdent(tyvar, kw) }()
	tvlow := func() any { if alEqual(tyvar, "") { return "a" }; return tyvar }()
	stblTp := xarStblWithTpset(stbl, alPut(map[any]any{}, tvlow, tv))
	tname := xarTraitPascalIn(tkey, env, stbl, kw, "rust")
	nm := xarSanitizeIdent(mlow, "rust", kw)
	_m, params, hasRet, ret := xarTraitMethodParts(decl)
	pn, pt := xarPrepStructFieldsIn(params, env, stblTp, "rust", kw, nil, nil)
	return alCat("// ", xarSanitizeComment(
		alCat("Alien resolves trait method ", mlow, " statically; this view forwards through the trait bound."),
		true,
	), "\n", "pub fn ", nm, "<", tv, ": ", tname, func() any { if alTruthy(xarStrInListP(mlow, xarTraitDefaultLows(tf))) { return " + Clone" }; return "" }(), ">(", xarPjtrMFmtFields(pn, pt, "Val", "", "", ", ", nil), ") -> ", func() any { if alTruthy(hasRet) { return xarRenderTypeIn(ret, "rust", kw, env, stblTp) }; return "Val" }(), " {\n    ", tv, "::", nm, "(", stringJoin(pn, ", "), ")\n}\n\n")
}

// Emit a concrete Rust forwarder for a method whose trait declaration is not in scope: call the
// per-impl free function when the trait was never declared, or `<T as Trait>::m` when it was.
func xarRustConcreteForwarder(mlow string, tkey string, rec any, env any, stbl any, kw any) string {
	impl := xarImplRecForm(rec)
	imod := xarImplRecMod(rec)
	_traw, ty := xarImplHdr(impl)
	hasTrait := (!(xarTraitFormOf(tkey, stbl) == nil))
	d := alHead(xarFilter(
		xarImplMembers(impl),
		func(m any) any {
			return alEqual(stringDowncase(xarImplMemberName(m)), mlow)
		},
	))
	tystr := xarRenderTypeIn(ty, "rust", kw, env, xarStblRustDyn(stbl, "rust"))
	tname := xarTraitPascalIn(tkey, env, stbl, kw, "rust")
	nm := xarSanitizeIdent(mlow, "rust", kw)
	target := func() any { if alTruthy(hasTrait) { return alCat("<", tystr, " as ", tname, ">::", nm) }; return xarImplFnNameFor(alCat(xarImplBaseRawIn(tkey, imod, ty), "-", mlow), imod, imod, "rust", kw) }()
	params, hasRet, ret := xarDefSigParts(d)
	pn, pt := xarPrepStructFieldsIn(params, env, stbl, "rust", kw, nil, nil)
	return alCat("// ", xarSanitizeComment(
		alCat("Alien resolves trait method ", mlow, " statically; this view forwards to the single impl."),
		true,
	), "\n", "pub fn ", nm, "(", xarPjtrMFmtFields(pn, pt, "Val", "", "", ", ", nil), ") -> ", func() any { if alTruthy(hasRet) { return xarRenderTypeIn(ret, "rust", kw, env, stbl) }; return "Val" }(), " {\n    ", target, "(", stringJoin(pn, ", "), ")\n}\n\n")
}

// Monomorphic Rust forwarders for one trait, emitted in the trait's declaring module.
func xarRustTraitForwarders(tkey string, env any, stbl any) string {
	tf := xarTraitFormOf(tkey, stbl)
	recs := xarTraitImplRecs(tkey, stbl)
	impls := xarTraitImpls(tkey, stbl)
	return xarRustTraitFwdLoop(
		xarTraitMethodLows(tf, impls),
		tkey,
		tf,
		recs,
		env,
		stbl,
		xarEnvKw(env),
		nil,
	)
}

// Drop the trailing blank lines a nested rendered block carries, so an enclosing `impl` or class
// closes right after its last item.
func xarTrimTrailingBlank(s string) string {
	n := alLen(s)
	if ((n >= 2) && (alAt(s, alWrap((n - 1))) == 10) && (alAt(s, alWrap((n - 2))) == 10)) {
		return xarTrimTrailingBlank(alSub(s, 0, alWrap((n - 1))))
	} else {
		return s
	}
}

// Render a Wave-T9C `(impl (Ord i64) ...)` declaration: the member bodies plus the idiomatic impl
// bundle each target uses (Python class, frozen JS object, typed TS dictionary, Rust impl block).
// When a trait was never declared in this unit, Rust emits plain functions instead of inventing an
// `impl` block and TypeScript omits the undeclared interface annotation. Parameterized impls become
// constrained generic classes, factories or `impl<...>` blocks.
func xarRenderImplEnv(f any, env any, stbl any, lang any) any {
	traw, ty := xarImplHdr(f)
	kw := xarEnvKw(env)
	cm := xarEnvCurmod(env)
	tkey := xarResolveTraitKeyEnv(traw, env, stbl)
	tmod := xarKeyMod(tkey)
	hasTrait := (!(xarTraitFormOf(tkey, stbl) == nil))
	tname := xarTraitPascalIn(traw, env, stbl, kw, lang)
	label := xarImplLabelIn(tkey, tname, ty, env, stbl, kw, lang)
	ds := xarImplMembers(f)
	renamed := xarImplRenamedMembersIn(f, tkey, cm)
	nms := xarImplMemberNamesIn(f, tkey, env, lang, kw)
	tbl := xarImplMemberTable(ds, nms, lang, kw, nil)
	note := xarSanitizeComment(alCat("Alien impl (", tname, " ", xarTyExprLabel(ty), ")"), true)
	recs := xarTraitImplRecs(tkey, stbl)
	isLast := xarImplIsLastRecP(f, cm, recs)
	rsEmitFwd := func() any { if alTruthy(hasTrait) { return alAnd(alEqual(cm, tmod), func() any { return xarImplIsLastInModP(f, cm, tmod, recs) }) }; return isLast }()
	fwd := func() any {
		if alEqual(lang, "rust") {
			if alTruthy(rsEmitFwd) {
				return xarRustTraitForwarders(tkey, env, stbl)
			} else {
				return ""
			}
		} else if (!alTruthy(isLast)) {
			return ""
		} else {
			return xarRenderTraitForwarders(tkey, env, stbl, lang)
		}
	}()
	tvars, bounds, stblIp := xarImplTparams(f, stbl, lang, kw)
	tystr := xarRenderTypeIn(ty, lang, kw, env, xarStblRustDyn(stblIp, lang))
	cnote := func() any { if (tvars == nil) { return "" }; return alCat(" requires ", xarBoundsNoteIn(tvars, bounds, env, stbl, kw, lang, nil)) }()
	if alEqual(lang, "py") {
		bodies := xarRenderImplBodies(renamed, env, stbl, lang, nil)
		return alCat(bodies, "# ", note, cnote, "\nclass ", label, xarPyTgen(tvars, bounds, env, stbl, kw, nil), ":\n", func() any { if (tbl == nil) { return "    pass\n" }; return xarImplPyBinds(tbl, nil) }(), "\n", fwd)
	} else if alEqual(lang, "js") {
		bodies := xarRenderImplBodies(renamed, env, stbl, lang, nil)
		return alCat(bodies, "/** ", note, cnote, func() any { if (tvars == nil) { return "" }; return alCat(" @template ", stringJoin(tvars, ", ")) }(), " @type {", tname, "<", tystr, ">} */\n", "const ", label, " = Object.freeze({", func() any { if (tbl == nil) { return "" }; return alCat(" ", xarImplObjEntries(tbl, nil), " ") }(), "});\n\n", fwd)
	} else if (alEqual(lang, "ts") && (!(tvars == nil))) {
		bodies := xarRenderImplBodies(renamed, env, stbl, lang, nil)
		ents := xarTsImplEntries(f, ty, tbl, xarImplTpsetOf(tvars, f), env, stbl, kw)
		return alCat(bodies, "/** ", note, " */\n", "const ", label, " = ", xarBrTgen(tvars, bounds, env, stbl, kw, "ts", nil), "()", func() any { if alTruthy(hasTrait) { return alCat(": ", tname, "<", tystr, ">") }; return "" }(), " => ({", func() any { if (alLen(ents) == 0) { return "" }; return alCat(" ", ents, " ") }(), "});\n\n", fwd)
	} else if alEqual(lang, "ts") {
		bodies := xarRenderImplBodies(renamed, env, stbl, lang, nil)
		tann := func() any { if alTruthy(hasTrait) { return alCat(": ", tname, "<", tystr, ">") }; return "" }()
		ents := xarTsImplEntries(f, ty, tbl, map[any]any{}, env, stbl, kw)
		return alCat(bodies, "/** ", note, " */\n", "const ", label, tann, " = {", func() any { if (alLen(ents) == 0) { return "" }; return alCat(" ", ents, " ") }(), "};\n\n", fwd)
	} else if alTruthy(hasTrait) {
		return alCat("// ", note, "\nimpl", xarBrTgen(tvars, bounds, env, stbl, kw, "rust", nil), " ", tname, " for ", tystr, " {\n", xarTrimTrailingBlank(xarRenderImplRustItemsOf(f, env, stbl)), "}\n\n", fwd)
	} else {
		return alCat("// ", note, " (trait ", tname, " not declared in this unit)\n", xarRenderImplBodies(renamed, env, stbl, "rust", nil), fwd)
	}
}

// Emit `this.field = field;` constructor assignments for a frozen JS struct class.
func xarJsStructAssigns(fs any, acc any) any {
	if (fs == nil) {
		return bytesConcat(reverse(acc))
	} else {
		return xarJsStructAssigns(
			alTail(fs),
			alCons(alCat("    this.", alHead(fs), " = ", alHead(fs), ";\n"), acc),
		)
	}
}

// Render an `(export ...)` form as a sanitized target-language comment listing exported symbols.
func xarRenderExport(args any, lang any) any {
	cmt := func() any { if alEqual(lang, "py") { return "# export: " }; return "// export: " }()
	names := xarExportNames(args, nil)
	return alCat(cmt, xarSanitizeComment(stringJoin(names, ", "), nil), "\n\n")
}

// Stringify the symbol list of an `(export ...)` declaration for comment rendering, tolerating malformed dotted tails.
func xarExportNames(args any, acc XarStrlist) XarStrlist {
	if pairp(args) {
		a := alHead(args)
		s := func() any { if symbolp(a) { return alStr(a) }; return formatSexp(a) }()
		return xarExportNames(alTail(args), alCons(s, acc))
	} else if (args == nil) {
		return reverse(acc)
	} else {
		s := func() any { if symbolp(args) { return alStr(args) }; return formatSexp(args) }()
		return reverse(alCons(s, acc))
	}
}

// Prepare ADT variant fields for target emission, wrapping self-referential Rust field types in
// `Box<...>`.
func xarPrepDataFieldsIn(fields any, env any, stbl any, lang any, kw any, tlow any, accN any, accT any, accRt any) (any, any, any) {
	if (fields == nil) {
		return reverse(accN), reverse(accT), reverse(accRt)
	} else {
		fsym, hasTy, ty := xarSplitTypedItem(alHead(fields))
		fnm := xarSanitizeIdent(alStr(fsym), lang, kw)
		fty := func() any { if alTruthy(hasTy) { return xarRenderTypeIn(ty, lang, kw, env, stbl) }; return nil }()
		isSelf := alAnd(
			hasTy,
			func() any {
				return ((symbolp(ty) && alEqual(stringDowncase(alStr(ty)), tlow)) ||
					(pairp(ty) && symbolp(alHead(ty)) && alEqual(stringDowncase(alStr(alHead(ty))), tlow)))
			},
		)
		baseR := func() any { if (fty == nil) { return "Val" }; return fty }()
		rty := func() any { if alTruthy(isSelf) { return alCat("Box<", baseR, ">") }; return baseR }()
		return xarPrepDataFieldsIn(
			alTail(fields),
			env,
			stbl,
			lang,
			kw,
			tlow,
			alCons(fnm, accN),
			alCons(fty, accT),
			alCons(rty, accRt),
		)
	}
}

// Emit a JSDoc `/** ... */` signature comment for a JS ADT variant constructor function.
func xarJsDataJsdoc(fs any, ts any, retTy any, tvars any, acc any) any {
	if (fs == nil) {
		acc1 := func() any { if (tvars == nil) { return acc }; return alCons(alCat("@template ", stringJoin(tvars, ", ")), acc) }()
		acc2 := alCons(alCat("@returns {", retTy, "}"), acc1)
		return alCat("/** ", xarSanitizeComment(stringJoin(reverse(acc2), " "), true), " */\n")
	} else {
		ty := func() any { if (alHead(ts) == nil) { return "*" }; return alHead(ts) }()
		return xarJsDataJsdoc(
			alTail(fs),
			alTail(ts),
			retTy,
			tvars,
			alCons(alCat("@param {", ty, "} ", alHead(fs)), acc),
		)
	}
}

// Check whether any variant alias entry in a Python ADT shares the ADT's own class name `tname`.
func xarPyDataHasSelfP(nms any, tname any, aliasGen any) any {
	if (nms == nil) {
		return nil
	} else if (alEqual(alHead(nms), tname) || alEqual(alHead(nms), alCat(tname, aliasGen))) {
		return true
	} else {
		return xarPyDataHasSelfP(alTail(nms), tname, aliasGen)
	}
}

// Render an ADT as frozen Python dataclasses for each variant followed by a union type alias,
// avoiding runtime clobbering of `class T` whenever any variant shares the ADT's exact class name.
func xarRenderDataPyIn(variants any, env any, tname any, tlow any, tvars any, stbl any, kw any, accCls any, accNm any) any {
	clsGen := func() any { if (tvars == nil) { return "" }; return alCat("(Generic[", stringJoin(tvars, ", "), "])") }()
	aliasGen := func() any { if (tvars == nil) { return "" }; return alCat("[", stringJoin(tvars, ", "), "]") }()
	if (variants == nil) {
		hasSelf := xarPyDataHasSelfP(accNm, tname, aliasGen)
		alias := func() any {
			if (accNm == nil) {
				return alCat(tname, " = object\n\n")
			} else if ((alTail(accNm) == nil) && alTruthy(hasSelf)) {
				return ""
			} else if alTruthy(hasSelf) {
				return alCat("# union ", tname, " = ", stringJoin(reverse(accNm), " | "), "\n\n")
			} else {
				return alCat(tname, " = ", stringJoin(reverse(accNm), " | "), "\n\n")
			}
		}()
		return alCat(bytesConcat(reverse(accCls)), alias)
	} else {
		v := alHead(variants)
		vraw := func() any { if pairp(v) { return alStr(alHead(v)) }; return alStr(v) }()
		cname := xarLookupPascalIn(vraw, env, stbl, kw, "py")
		fields := func() any { if pairp(v) { return alTail(v) }; return nil }()
		fnames, ftypes, _rtypes := xarPrepDataFieldsIn(fields, env, stbl, "py", kw, tlow, nil, nil, nil)
		flines := func() any { if (fnames == nil) { return "    pass\n" }; return xarPjtrMFmtFields(fnames, ftypes, "object", "    ", "\n", "", nil) }()
		cls := alCat("@dataclass(frozen=True)\nclass ", cname, clsGen, ":\n", flines, "\n")
		return xarRenderDataPyIn(
			alTail(variants),
			env,
			tname,
			tlow,
			tvars,
			stbl,
			kw,
			alCons(cls, accCls),
			alCons(alCat(cname, aliasGen), accNm),
		)
	}
}

// Render an ADT as a `#[derive(Debug, Clone, PartialEq)] pub enum` with `Box<T>` on recursive fields.
func xarRenderDataRustIn(variants any, env any, tname any, tlow any, tvars any, stbl any, kw any, acc any) any {
	tgen := func() any { if (tvars == nil) { return "" }; return alCat("<", stringJoin(tvars, ", "), ">") }()
	if (variants == nil) {
		return alCat("#[derive(Debug, Clone, PartialEq)]\npub enum ", tname, tgen, " {\n", bytesConcat(reverse(acc)), "}\n\n")
	} else {
		v := alHead(variants)
		vraw := func() any { if pairp(v) { return alStr(alHead(v)) }; return alStr(v) }()
		cname := xarLookupPascalIn(vraw, env, stbl, kw, "rust")
		fields := func() any { if pairp(v) { return alTail(v) }; return nil }()
		_fn, _ft, rtypes := xarPrepDataFieldsIn(fields, env, stbl, "rust", kw, tlow, nil, nil, nil)
		line := func() any { if (rtypes == nil) { return alCat("    ", cname, ",\n") }; return alCat("    ", cname, "(", stringJoin(rtypes, ", "), "),\n") }()
		return xarRenderDataRustIn(alTail(variants), env, tname, tlow, tvars, stbl, kw, alCons(line, acc))
	}
}

// Render an ADT as a discriminated TypeScript union type plus exported constructor functions using
// the collision-free tag.
func xarRenderDataTsIn(variants any, env any, tname any, tlow any, tvars any, stbl any, kw any, dtag any, accTy any, accFn any) any {
	tgen := func() any { if (tvars == nil) { return "" }; return alCat("<", stringJoin(tvars, ", "), ">") }()
	if (variants == nil) {
		tline := alCat("export type ", tname, tgen, " = ", func() any { if (accTy == nil) { return "never" }; return stringJoin(reverse(accTy), " | ") }(), ";\n")
		return alCat(tline, bytesConcat(reverse(accFn)), "\n")
	} else {
		v := alHead(variants)
		vraw := func() any { if pairp(v) { return alStr(alHead(v)) }; return alStr(v) }()
		cname := xarLookupPascalIn(vraw, env, stbl, kw, "ts")
		fields := func() any { if pairp(v) { return alTail(v) }; return nil }()
		fnames, ftypes, _rt := xarPrepDataFieldsIn(fields, env, stbl, "ts", kw, tlow, nil, nil, nil)
		vty := func() any { if (fnames == nil) { return alCat("{ ", dtag, ": \"", cname, "\" }") }; return alCat("{ ", dtag, ": \"", cname, "\"; ", xarPjtrMFmtFields(fnames, ftypes, "unknown", "", "", "; ", nil), " }") }()
		fparams := xarFmtTsParams(fnames, ftypes, nil)
		retObj := func() any { if (fnames == nil) { return alCat("{ ", dtag, ": \"", cname, "\" }") }; return alCat("{ ", dtag, ": \"", cname, "\", ", stringJoin(fnames, ", "), " }") }()
		fn := alCat("export function ", cname, tgen, "(", fparams, "): ", tname, tgen, " { return ", retObj, "; }\n")
		return xarRenderDataTsIn(
			alTail(variants),
			env,
			tname,
			tlow,
			tvars,
			stbl,
			kw,
			dtag,
			alCons(vty, accTy),
			alCons(fn, accFn),
		)
	}
}

// Render an ADT as a JSDoc `@typedef` tagged union plus constructor functions using the
// collision-free discriminant tag.
func xarRenderDataJsIn(variants any, env any, tname any, tlow any, tvars any, stbl any, kw any, dtag any, accTy any, accFn any) any {
	tmpl := func() any { if (tvars == nil) { return "" }; return alCat("@template ", stringJoin(tvars, ", "), " ") }()
	retT := func() any { if (tvars == nil) { return tname }; return alCat(tname, "<", stringJoin(tvars, ", "), ">") }()
	if (variants == nil) {
		tdef := alCat("/** ", tmpl, "@typedef {", xarSanitizeComment(
			func() any { if (accTy == nil) { return "Object" }; return stringJoin(reverse(accTy), " | ") }(),
			true,
		), "} ", xarSanitizeComment(tname, true), " */\n")
		return alCat(tdef, bytesConcat(reverse(accFn)), "\n")
	} else {
		v := alHead(variants)
		vraw := func() any { if pairp(v) { return alStr(alHead(v)) }; return alStr(v) }()
		cname := xarLookupPascalIn(vraw, env, stbl, kw, "js")
		fields := func() any { if pairp(v) { return alTail(v) }; return nil }()
		fnames, ftypes, _rt := xarPrepDataFieldsIn(fields, env, stbl, "js", kw, tlow, nil, nil, nil)
		vty := func() any { if (fnames == nil) { return alCat("{ ", dtag, ": \"", cname, "\" }") }; return alCat("{ ", dtag, ": \"", cname, "\", ", xarPjtrMFmtFields(fnames, ftypes, "*", "", "", ", ", nil), " }") }()
		jsdoc := xarJsDataJsdoc(fnames, ftypes, retT, tvars, nil)
		fparams := stringJoin(fnames, ", ")
		retObj := func() any { if (fnames == nil) { return alCat("{ ", dtag, ": \"", cname, "\" }") }; return alCat("{ ", dtag, ": \"", cname, "\", ", stringJoin(fnames, ", "), " }") }()
		fn := alCat(jsdoc, "function ", cname, "(", fparams, ") { return ", retObj, "; }\n")
		return xarRenderDataJsIn(
			alTail(variants),
			env,
			tname,
			tlow,
			tvars,
			stbl,
			kw,
			dtag,
			alCons(vty, accTy),
			alCons(fn, accFn),
		)
	}
}

// Dispatch a `(data ...)` ADT declaration to Python, JS, TS, or Rust using its precomputed
// discriminant tag and type params.
func xarRenderDataEnv(form any, env any, stbl any, lang any) any {
	_tsym, tnameRaw, tparams := xarSplitTypeHdr(alHead(alTail(form)))
	tlow := stringDowncase(tnameRaw)
	kw := xarEnvKw(env)
	tname := xarLookupPascalIn(tnameRaw, env, stbl, kw, lang)
	tvars, tpset := xarDisambigTparams(tparams, kw, nil)
	stblTp := xarStblRustDyn(xarStblWithHdrParams(stbl, tpset, tparams), lang)
	variants := alTail(alTail(form))
	cm := xarEnvCurmod(env)
	dkey := func() any { if (cm == nil) { return tlow }; return alCat(cm, "/", tlow) }()
	dt := func() any { if (stbl == nil) { return nil }; return alGet(stbl, alCat("__adt_dtag_", dkey)) }()
	dtag := func() any { if (dt == nil) { return "tag" }; return dt }()
	if alEqual(lang, "py") {
		return xarRenderDataPyIn(variants, env, tname, tlow, tvars, stblTp, kw, nil, nil)
	} else if alEqual(lang, "js") {
		return xarRenderDataJsIn(variants, env, tname, tlow, tvars, stblTp, kw, dtag, nil, nil)
	} else if alEqual(lang, "ts") {
		return xarRenderDataTsIn(variants, env, tname, tlow, tvars, stblTp, kw, dtag, nil, nil)
	} else {
		return xarRenderDataRustIn(variants, env, tname, tlow, tvars, stblTp, kw, nil)
	}
}

// Render a `(type Alias Target)` or generic `(type (Alias tp1 ...) Target)` alias declaration across
// Python (PEP 695), JS (JSDoc `@typedef`), TypeScript (`export type`), and Rust (`pub type`).
func xarRenderTypeAliasEnv(form any, env any, stbl any, lang any) any {
	_tsym, tnameRaw, tparams := xarSplitTypeHdr(alHead(alTail(form)))
	targetTy := alHead(alTail(alTail(form)))
	kw := xarEnvKw(env)
	cname := xarLookupPascalIn(tnameRaw, env, stbl, kw, lang)
	tvars, tpset := xarDisambigTparams(tparams, kw, nil)
	stblTp := xarStblRustDyn(xarStblWithHdrParams(stbl, tpset, tparams), lang)
	rhs := xarRenderTypeIn(targetTy, lang, kw, env, stblTp)
	if alEqual(lang, "py") {
		tgen := func() any { if (tvars == nil) { return "" }; return alCat("[", stringJoin(tvars, ", "), "]") }()
		return alCat("type ", cname, tgen, " = ", rhs, "\n\n")
	} else if alEqual(lang, "js") {
		tmpl := func() any { if (tvars == nil) { return "" }; return alCat("@template ", stringJoin(tvars, ", "), " ") }()
		return alCat("/** ", tmpl, "@typedef {", xarSanitizeComment(rhs, true), "} ", xarSanitizeComment(cname, true), " */\n\n")
	} else if alEqual(lang, "ts") {
		tgen := func() any { if (tvars == nil) { return "" }; return alCat("<", stringJoin(tvars, ", "), ">") }()
		return alCat("export type ", cname, tgen, " = ", rhs, ";\n\n")
	} else {
		tgen := func() any { if (tvars == nil) { return "" }; return alCat("<", stringJoin(tvars, ", "), ">") }()
		return alCat("pub type ", cname, tgen, " = ", rhs, ";\n\n")
	}
}

// Tail-recursively prepend an indentation prefix to every non-empty line in a rendered multi-line
// block.
func xarIndentLinesLoop(s any, i any, n any, pad any, start any, acc any) any {
	if (i >= n) {
		if (start < n) {
			return bytesConcat(reverse(alCons(alSub(s, start, n), alCons(pad, acc))))
		} else {
			return bytesConcat(reverse(acc))
		}
	} else if (alAt(s, i) == 10) {
		line := alSub(s, start, alWrap((i + 1)))
		if (i == start) {
			return xarIndentLinesLoop(s, alWrap((i + 1)), n, pad, alWrap((i + 1)), alCons("\n", acc))
		} else {
			return xarIndentLinesLoop(s, alWrap((i + 1)), n, pad, alWrap((i + 1)), alCons(line, alCons(pad, acc)))
		}
	} else {
		return xarIndentLinesLoop(s, alWrap((i + 1)), n, pad, start, acc)
	}
}

// Indent every non-blank line of a rendered code block (used when nesting TS namespaces and Rust `pub
// mod` blocks).
func xarIndentBlock(s any, pad any) any {
	return xarIndentLinesLoop(s, 0, alLen(s), pad, 0, nil)
}

// Parse optional `:as <alias>` and `:only (<syms>)` modifiers from an `(import ...)` form.
func xarParseImportOpts(opts any, hasAl any, alias any, hasOn any, onlys any) (any, any, any, any) {
	if (opts == nil) {
		return hasAl, alias, hasOn, onlys
	} else {
		kw := alHead(opts)
		if (symbolp(kw) && pairp(alTail(opts))) {
			ks := stringDowncase(alStr(kw))
			if alEqual(ks, ":as") {
				return xarParseImportOpts(alTail(alTail(opts)), true, alHead(alTail(opts)), hasOn, onlys)
			} else if alEqual(ks, ":only") {
				return xarParseImportOpts(alTail(alTail(opts)), hasAl, alias, true, alHead(alTail(opts)))
			} else {
				return hasAl, alias, hasOn, onlys
			}
		} else {
			return hasAl, alias, hasOn, onlys
		}
	}
}

// Sanitize a list of imported symbol names into target-language identifiers.
func xarSanSymList(xs any, lang any, kw any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else if pairp(xs) {
		return xarSanSymList(alTail(xs), lang, kw, alCons(xarSanitizeIdent(alStr(alHead(xs)), lang, kw), acc))
	} else {
		return reverse(acc)
	}
}

// Format TypeScript `:only` ES import specifiers while filtering out `(module, chosen-id)` pairs
// already emitted in `seen`, adding `as <alias>` when prescan disambiguated a colliding name.
func xarTsFmtOnlySpecsSeen(onlyL any, mlow any, stbl any, seen any, acc any) (any, any) {
	if (onlyL == nil) {
		return reverse(acc), seen
	} else {
		symId := alHead(onlyL)
		chosen := func() any { if (stbl == nil) { return symId }; return alMapGetOr(stbl, alCat("__ts_ext_only_", mlow, ":", symId), symId) }()
		skey := alCat("only:", mlow, ":", chosen)
		if alHas(seen, skey) {
			return xarTsFmtOnlySpecsSeen(alTail(onlyL), mlow, stbl, seen, acc)
		} else {
			spec := func() any { if alEqual(chosen, symId) { return symId }; return alCat(symId, " as ", chosen) }()
			return xarTsFmtOnlySpecsSeen(alTail(onlyL), mlow, stbl, alPut(seen, skey, true), alCons(spec, acc))
		}
	}
}

// Format TypeScript `:only` ES import specifiers without prior-emission filtering.
func xarTsFmtOnlySpecs(onlyL any, mlow any, stbl any, acc any) any {
	specs, _seen := xarTsFmtOnlySpecsSeen(onlyL, mlow, stbl, map[any]any{}, acc)
	return stringJoin(specs, ", ")
}

// Render an external TypeScript ES `import` while deduplicating individual `:only` bindings and
// namespace aliases against `seen` so overlapping hoisted/top-level imports never redeclare bindings.
func xarTsRenderExtImportSeen(args any, stbl any, seen any) (any, any) {
	if ((args == nil) || (!symbolp(alHead(args)))) {
		return "", seen
	} else {
		mraw := alStr(alHead(args))
		mlow := stringDowncase(mraw)
		kw := xarStblKw(stbl, "ts")
		mpath := alCat("./", stringJoin(xarSplitDotLoop(mraw, 0, alLen(mraw), 0, nil), "/"))
		msan := xarSanitizeIdent(mraw, "ts", kw)
		hasAl, alias, hasOn, onlys := xarParseImportOpts(alTail(args), nil, nil, nil, nil)
		onlyL := func() any { if (alTruthy(hasOn) && alTruthy(xarProperListP(onlys))) { return xarSanSymList(onlys, "ts", kw, nil) }; return nil }()
		if (!(onlyL == nil)) {
			specs, seen2 := xarTsFmtOnlySpecsSeen(onlyL, mlow, stbl, seen, nil)
			if (specs == nil) {
				return "", seen2
			} else {
				acmt := func() any { if alTruthy(hasAl) { return alCat(" // as ", xarSanitizeComment(alStr(alias), nil)) }; return "" }()
				return alCat("import { ", stringJoin(specs, ", "), " } from ", xarEscapeStr(mpath), ";", acmt, "\n\n"), seen2
			}
		} else {
			wantId := func() any { if alTruthy(hasAl) { return xarSanitizeIdent(alStr(alias), "ts", kw) }; return msan }()
			chosen := func() any { if (stbl == nil) { return wantId }; return alMapGetOr(stbl, alCat("__ts_ext_id_", mlow, ":", wantId), wantId) }()
			skey := alCat("mod:", mlow, ":", chosen)
			if alHas(seen, skey) {
				return "", seen
			} else {
				return alCat("import * as ", chosen, " from ", xarEscapeStr(mpath), ";\n\n"), alPut(seen, skey, true)
			}
		}
	}
}

// Format `:only` import symbols for Rust, preserving PascalCase for traits declared in inline module `mlow`.
func xarRustOnlySyms(xs any, mlow string, stbl any, kw any, acc any) any {
	if (!pairp(xs)) {
		return reverse(acc)
	} else {
		raw := alStr(alHead(xs))
		low := stringDowncase(raw)
		tkey := alCat(mlow, "/", low)
		nm := func() any {
			if ((!(stbl == nil)) && alHas(stbl, alCat("__trait_", tkey))) {
				hit := alGet(stbl, alCat("__trait_pascal_", tkey))
				return xarFixIdentHead(
					func() any { if (hit == nil) { return xarPascalLoop(raw, 0, alLen(raw), true, nil) }; return hit }(),
					kw,
				)
			} else {
				return xarSanitizeIdent(raw, "rust", kw)
			}
		}()
		return xarRustOnlySyms(alTail(xs), mlow, stbl, kw, alCons(nm, acc))
	}
}

// Render an `(import ...)` form per target (eliding flattened inline-module imports in Py/JS,
// emitting `use crate::...` in Rust, and honoring disambiguated TS external import aliases).
func xarRenderImportIn(args any, lang any, stbl any) any {
	if ((args == nil) || (!symbolp(alHead(args)))) {
		return ""
	} else {
		mraw := alStr(alHead(args))
		mlow := stringDowncase(mraw)
		if (alTruthy(xarStrEq2(lang, "py", "js")) && alTruthy(xarInlineModP(mlow, stbl))) {
			return ""
		} else {
			kw := xarStblKw(stbl, lang)
			hasAl, alias, hasOn, onlys := xarParseImportOpts(alTail(args), nil, nil, nil, nil)
			onlyL := func() any { if (alTruthy(hasOn) && alTruthy(xarProperListP(onlys))) { return xarSanSymList(onlys, lang, kw, nil) }; return nil }()
			if alEqual(lang, "py") {
				mp := xarFmtModPath(mraw, "py", kw)
				if (!(onlyL == nil)) {
					acmt := func() any { if alTruthy(hasAl) { return alCat("  # as ", xarSanitizeComment(alStr(alias), nil)) }; return "" }()
					return alCat("from ", mp, " import ", stringJoin(onlyL, ", "), acmt, "\n\n")
				} else if alTruthy(hasAl) {
					return alCat("import ", mp, " as ", xarSanitizeIdent(alStr(alias), "py", kw), "\n\n")
				} else {
					return alCat("import ", mp, "\n\n")
				}
			} else if alEqual(lang, "js") {
				ap := func() any { if alTruthy(hasAl) { return alCat(" as ", alStr(alias)) }; return "" }()
				op := func() any { if (!(onlyL == nil)) { return alCat(" (", stringJoin(onlyL, ", "), ")") }; return "" }()
				return alCat("// import ", xarSanitizeComment(alCat(mraw, ap, op), nil), "\n\n")
			} else if alEqual(lang, "ts") {
				if alTruthy(xarInlineModP(mlow, stbl)) {
					mp := xarFmtModPath(mraw, "ts", kw)
					if (!(onlyL == nil)) {
						acmt := func() any { if alTruthy(hasAl) { return alCat(" // as ", xarSanitizeComment(alStr(alias), nil)) }; return "" }()
						return alCat("const { ", stringJoin(onlyL, ", "), " } = ", mp, ";", acmt, "\n\n")
					} else if alTruthy(hasAl) {
						alLow := stringDowncase(alStr(alias))
						alId := xarSanitizeIdent(alStr(alias), "ts", kw)
						if alTruthy(xarInlineModRootP(alLow, stbl)) {
							return alCat("// local namespace alias ", xarSanitizeComment(alStr(alias), nil), " -> ", mp, "\n\n")
						} else {
							return alCat("import ", alId, " = ", mp, ";\n\n")
						}
					} else {
						return alCat("// local namespace ", mp, "\n\n")
					}
				} else {
					mpath := alCat("./", stringJoin(xarSplitDotLoop(mraw, 0, alLen(mraw), 0, nil), "/"))
					msan := xarSanitizeIdent(mraw, "ts", kw)
					if (!(onlyL == nil)) {
						acmt := func() any { if alTruthy(hasAl) { return alCat(" // as ", xarSanitizeComment(alStr(alias), nil)) }; return "" }()
						return alCat("import { ", xarTsFmtOnlySpecs(onlyL, mlow, stbl, nil), " } from ", xarEscapeStr(mpath), ";", acmt, "\n\n")
					} else if alTruthy(hasAl) {
						wantId := xarSanitizeIdent(alStr(alias), "ts", kw)
						chosen := func() any { if (stbl == nil) { return wantId }; return alMapGetOr(stbl, alCat("__ts_ext_id_", mlow, ":", wantId), wantId) }()
						return alCat("import * as ", chosen, " from ", xarEscapeStr(mpath), ";\n\n")
					} else {
						chosen := func() any { if (stbl == nil) { return msan }; return alMapGetOr(stbl, alCat("__ts_ext_id_", mlow, ":", msan), msan) }()
						return alCat("import * as ", chosen, " from ", xarEscapeStr(mpath), ";\n\n")
					}
				}
			} else {
				mp0 := xarFmtModPath(mraw, "rust", kw)
				mp := func() any { if alTruthy(xarInlineModP(mlow, stbl)) { return alCat("crate::", mp0) }; return mp0 }()
				if (!(onlyL == nil)) {
					acmt := func() any { if alTruthy(hasAl) { return alCat(" // as ", xarSanitizeComment(alStr(alias), nil)) }; return "" }()
					rsOnly := func() any { if (alTruthy(xarInlineModP(mlow, stbl)) && (!(stbl == nil)) && alHas(stbl, "__has_traits")) { return xarRustOnlySyms(onlys, mlow, stbl, kw, nil) }; return onlyL }()
					return alCat("use ", mp, "::{", stringJoin(rsOnly, ", "), "};", acmt, "\n\n")
				} else if alTruthy(hasAl) {
					return alCat("use ", mp, " as ", xarSanitizeIdent(alStr(alias), "rust", kw), ";\n\n")
				} else {
					return alCat("use ", mp, "::*;\n\n")
				}
			}
		}
	}
}

// Wrap a rendered module body in nested `pub mod seg { ... }` blocks for dotted module paths in Rust.
func xarWrapRustMods(segs any, body any, kw any) any {
	if (segs == nil) {
		return body
	} else {
		inner := xarWrapRustMods(alTail(segs), body, kw)
		nm := xarSanitizeIdent(alHead(segs), "rust", kw)
		return alCat("pub mod ", nm, " {\n", xarIndentBlock(inner, "    "), "}\n")
	}
}

// Pre-register flattened `mod__fn` names of an inline module's definitions in the `used` set for
// Py/JS.
func xarCollectModFlatDefs(forms any, lang any, kw any, mlow any, used any) any {
	if (forms == nil) {
		return used
	} else {
		f := alHead(forms)
		rem := alTail(forms)
		if (pairp(f) &&
			symbolp(alHead(f)) &&
			(xarProperListLen(f) >= 3) &&
			(((alEqual(alStr(alHead(f)), "defun") ||
						alEqual(alStr(alHead(f)), "defun-local") ||
						alEqual(alStr(alHead(f)), "def") ||
						alEqual(alStr(alHead(f)), "def-")) &&
					alTruthy(xarFnHdrP(alHead(alTail(f))))) ||
				(alEqual(alStr(alHead(f)), "defmacro") && symbolp(alHead(alTail(f)))))) {
			_fsym, fraw, _tps := xarSplitFnHdr(alHead(alTail(f)))
			baseFn := xarSanitizeIdent(fraw, lang, kw)
			flatFn := xarFixIdentHead(alCat(xarModFlatPfx(mlow, lang, kw), "__", baseFn), kw)
			return xarCollectModFlatDefs(rem, lang, kw, mlow, alPut(used, flatFn, true))
		} else {
			return xarCollectModFlatDefs(rem, lang, kw, mlow, used)
		}
	}
}

// Seed the `used` set with all top-level and flattened inline-module function names to prevent local
// binder shadowing.
func xarCollectTopDefsLoop(forms any, lang any, kw any, curmod any, used any) any {
	if (forms == nil) {
		return used
	} else {
		f := alHead(forms)
		rem := alTail(forms)
		if (!(pairp(f) && symbolp(alHead(f)))) {
			return xarCollectTopDefsLoop(rem, lang, kw, curmod, used)
		} else {
			hn := alStr(alHead(f))
			flen := xarProperListLen(f)
			if ((flen >= 3) &&
				(((alEqual(hn, "defun") ||
							alEqual(hn, "defun-local") ||
							alEqual(hn, "def") ||
							alEqual(hn, "def-")) &&
						alTruthy(xarFnHdrP(alHead(alTail(f))))) ||
					(alEqual(hn, "defmacro") && symbolp(alHead(alTail(f)))))) {
				_fsym, fraw, _tps := xarSplitFnHdr(alHead(alTail(f)))
				baseFn := xarSanitizeIdent(fraw, lang, kw)
				u1 := alPut(used, baseFn, true)
				u2 := func() any { if ((!(curmod == nil)) && alTruthy(xarStrEq2(lang, "py", "js"))) { return alPut(u1, xarFixIdentHead(alCat(xarModFlatPfx(curmod, lang, kw), "__", baseFn), kw), true) }; return u1 }()
				return xarCollectTopDefsLoop(rem, lang, kw, curmod, u2)
			} else if (alEqual(hn, "module") &&
				(flen >= 2) &&
				symbolp(alHead(alTail(f))) &&
				alTruthy(xarStrEq2(lang, "py", "js"))) {
				mlow := stringDowncase(alStr(alHead(alTail(f))))
				u1 := xarCollectModFlatDefs(alTail(alTail(f)), lang, kw, mlow, used)
				return xarCollectTopDefsLoop(rem, lang, kw, curmod, u1)
			} else {
				return xarCollectTopDefsLoop(rem, lang, kw, curmod, used)
			}
		}
	}
}

// Top-level (and module-level) defs shadow same-named builtins, as in the compiler: record every def's raw name in the
// environment's rename map so heads/values with that name render as ordinary user calls, never as builtin helpers.
func xarSeedDefNamesLoop(forms any, rmap any, lang any, kw any, curmod any) any {
	if (forms == nil) {
		return rmap
	} else {
		f := alHead(forms)
		if (pairp(f) &&
			symbolp(alHead(f)) &&
			(xarProperListLen(f) >= 3) &&
			(((alEq(alHead(f), alSym("def")) ||
						alEq(alHead(f), alSym("defun")) ||
						alEq(alHead(f), alSym("def-")) ||
						alEq(alHead(f), alSym("defun-local"))) &&
					alTruthy(xarFnHdrP(alHead(alTail(f))))) ||
				(alEq(alHead(f), alSym("defmacro")) && symbolp(alHead(alTail(f)))))) {
			_fsym, raw, _tps := xarSplitFnHdr(alHead(alTail(f)))
			base := xarSanitizeIdent(raw, lang, kw)
			nm := func() any { if ((!(curmod == nil)) && (alEqual(lang, "py") || alEqual(lang, "js"))) { return xarFixIdentHead(alCat(xarModFlatPfx(curmod, lang, kw), "__", base), kw) }; return base }()
			return xarSeedDefNamesLoop(alTail(forms), alPut(rmap, raw, nm), lang, kw, curmod)
		} else {
			return xarSeedDefNamesLoop(alTail(forms), rmap, lang, kw, curmod)
		}
	}
}

// Populate a scope environment's `used` set and builtin-shadowing `rmap` from all definitions in a
// form list, using canonical module-aware impl member names when `stbl` is supplied.
func xarEnvSeedTopDefsIn(forms0 any, env any, stbl any, lang any) any {
	forms := xarExpandImplFormsIn(forms0, env, stbl, nil)
	kw := xarEnvKw(env)
	u1 := xarCollectTopDefsLoop(forms, lang, kw, xarEnvCurmod(env), xarEnvUsed(env))
	rm := xarSeedDefNamesLoop(forms, xarEnvRmap(env), lang, kw, xarEnvCurmod(env))
	return []any{rm, u1, kw, xarEnvCurmod(env), xarEnvAliases(env), xarEnvUnqual(env)}
}

// Populate a scope environment's `used` set and builtin-shadowing `rmap` without a symbol table.
func xarEnvSeedTopDefs(forms0 any, env any, lang any) any {
	return xarEnvSeedTopDefsIn(forms0, env, nil, lang)
}

// Decide whether a parsed declaration form accepts an attached docblock (`def*`, `struct`, `defstruct`, `data`, `type`, `module`, `defmacro`).
func xarDocblockFormP(f any) any {
	if (pairp(f) && symbolp(alHead(f))) {
		hn := alStr(alHead(f))
		return (alEqual(hn, "def") ||
			alEqual(hn, "def-") ||
			alEqual(hn, "defun") ||
			alEqual(hn, "defun-local") ||
			alEqual(hn, "struct") ||
			alEqual(hn, "defstruct") ||
			alEqual(hn, "data") ||
			alEqual(hn, "type") ||
			alEqual(hn, "module") ||
			alEqual(hn, "defmacro") ||
			alEqual(hn, "extern-c") ||
			alEqual(hn, "export-c") ||
			alEqual(hn, "trait") ||
			alEqual(hn, "impl"))
	} else {
		return nil
	}
}

// Format sanitized docblock lines with a line-comment prefix (`# ` or `/// `), emitting bare prefixes on blank interior lines.
func xarRenderDocPrefixLoop(lines any, pfx any, emptyLine any, acc any) any {
	if (lines == nil) {
		return bytesConcat(reverse(acc))
	} else {
		clean := xarSanitizeComment(alHead(lines), nil)
		ln := func() any { if alTruthy(xarDocBlankLineP(clean)) { return emptyLine }; return alCat(pfx, clean, "\n") }()
		return xarRenderDocPrefixLoop(alTail(lines), pfx, emptyLine, alCons(ln, acc))
	}
}

// Format interior lines of a multi-line JSDoc comment with ` * ` prefixes while escaping embedded `*/` sequences.
func xarRenderDocJsdocBody(lines any, acc any) any {
	if (lines == nil) {
		return bytesConcat(reverse(acc))
	} else {
		clean := xarSanitizeComment(alHead(lines), true)
		ln := func() any { if alTruthy(xarDocBlankLineP(clean)) { return " *\n" }; return alCat(" * ", clean, "\n") }()
		return xarRenderDocJsdocBody(alTail(lines), alCons(ln, acc))
	}
}

// Render extracted docblock lines into native comment syntax for Python (`#`), JS/TS (`/** ... */`), Rust/C++20 (`///`), Go (`//`), or Erlang (`%%`).
func xarRenderDocblockLines(lines any, lang any) any {
	if (lines == nil) {
		return ""
	} else if alEqual(lang, "py") {
		return xarRenderDocPrefixLoop(lines, "# ", "#\n", nil)
	} else if (alEqual(lang, "js") || alEqual(lang, "ts")) {
		if (alTail(lines) == nil) {
			return alCat("/** ", xarSanitizeComment(alHead(lines), true), " */\n")
		} else {
			return alCat("/**\n", xarRenderDocJsdocBody(lines, nil), " */\n")
		}
	} else if alTruthy(xarStrEq2(lang, "rust", "cpp")) {
		return xarRenderDocPrefixLoop(lines, "/// ", "///\n", nil)
	} else if alEqual(lang, "go") {
		return xarRenderDocPrefixLoop(lines, "// ", "//\n", nil)
	} else if alEqual(lang, "erl") {
		return xarRenderDocPrefixLoop(lines, "%% ", "%%\n", nil)
	} else {
		return ""
	}
}

// Look up and render the scanned docblock for an indexed top-level or module-level declaration when present.
func xarRenderDocblockFor(f any, docmap any, docPfx any, idx any, lang any) any {
	if ((docmap == nil) || (alLen(docPfx) == 0) || (!alTruthy(xarDocblockFormP(f)))) {
		return ""
	} else {
		lines := alGet(docmap, alCat(docPfx, alStr(idx)))
		if (lines == nil) {
			return ""
		} else {
			return xarRenderDocblockLines(lines, lang)
		}
	}
}

// Return true when a form is an external TypeScript `(import ...)` targeting a module not defined
// inline in the current file (and therefore emitted as a top-level ES `import ... from "..."`).
func xarTsExtImportP(f any, stbl any) any {
	return (pairp(f) &&
		symbolp(alHead(f)) &&
		alEqual(alStr(alHead(f)), "import") &&
		pairp(alTail(f)) &&
		symbolp(alHead(alTail(f))) &&
		(!(alTruthy(xarInlineModP(stringDowncase(alStr(alHead(alTail(f)))), stbl)))))
}

// Recursively hoist external ES `import` declarations out of a TypeScript `(module ...)` (including
// nested modules), deduplicating individual `:only` bindings and aliases against `seen`.
func xarTsHoistModImports(forms any, stbl any, annotate any, seen any, acc any) (any, any) {
	if (forms == nil) {
		return bytesConcat(reverse(acc)), seen
	} else {
		f := alHead(forms)
		rem := alTail(forms)
		if alTruthy(xarTsExtImportP(f, stbl)) {
			code, seen2 := xarTsRenderExtImportSeen(alTail(f), stbl, seen)
			if (alLen(code) == 0) {
				return xarTsHoistModImports(rem, stbl, annotate, seen2, acc)
			} else {
				ann := func() any { if alTruthy(annotate) { return xarAnnotateLine(f, "ts") }; return "" }()
				return xarTsHoistModImports(rem, stbl, annotate, seen2, alCons(code, alCons(ann, acc)))
			}
		} else if (pairp(f) &&
			symbolp(alHead(f)) &&
			alEqual(alStr(alHead(f)), "module") &&
			(xarProperListLen(f) >= 2) &&
			symbolp(alHead(alTail(f)))) {
			nested, seen2 := xarTsHoistModImports(alTail(alTail(f)), stbl, annotate, seen, nil)
			return xarTsHoistModImports(
				rem,
				stbl,
				annotate,
				seen2,
				func() any { if (alLen(nested) == 0) { return acc }; return alCons(nested, acc) }(),
			)
		} else {
			return xarTsHoistModImports(rem, stbl, annotate, seen, acc)
		}
	}
}

// Render a `(module ...)` block: comment-delimited flattened defs in Py/JS, `export namespace` in TS,
// nested `pub mod` in Rust.
func xarRenderModuleEnv(form any, env any, stbl any, lang any, annotate any, docmap any, docPfx any) any {
	mname := alStr(alHead(alTail(form)))
	mlow := stringDowncase(mname)
	body := alTail(alTail(form))
	menv0 := xarEnvWithMod(
		xarEnvWithUsed(xarEnvEmptyS(lang, stbl), xarEnvUsed(env)),
		mlow,
		map[any]any{},
		map[any]any{},
	)
	menv := xarEnvSeedTopDefsIn(body, menv0, stbl, lang)
	bstr := xarRenderTopLoopEnv(body, stbl, lang, annotate, menv, docmap, docPfx, 0, nil)
	if alEqual(lang, "py") {
		return alCat("# module ", xarSanitizeComment(mname, nil), "\n\n", bstr)
	} else if alEqual(lang, "js") {
		return alCat("// module ", xarSanitizeComment(mname, nil), "\n\n", bstr)
	} else if alEqual(lang, "ts") {
		return alCat("export namespace ", xarFmtModPath(mname, "ts", xarStblKw(stbl, "ts")), " {\n", xarIndentBlock(bstr, "  "), "}\n\n")
	} else {
		return alCat(xarWrapRustMods(xarSplitDotLoop(mname, 0, alLen(mname), 0, nil), bstr, xarStblKw(stbl, "rust")), "\n")
	}
}

// Pick the lowest unused `<base>_<k>` identifier for a disambiguated TypeScript external ES import.
func xarTsFreshImpId(base any, k any, taken any) any {
	cand := alCat(base, "_", alStr(k))
	if alHas(taken, cand) {
		return xarTsFreshImpId(base, alWrap((k + 1)), taken)
	} else {
		return cand
	}
}

// Seed a list of already-sanitized identifier strings into the TypeScript `taken` set.
func xarTsSeedIdList(ids any, taken any) any {
	if (ids == nil) {
		return taken
	} else {
		return xarTsSeedIdList(alTail(ids), alPut(taken, alHead(ids), true))
	}
}

// Seed all variant constructor names of a top-level `(data ...)` declaration into TypeScript `taken`.
func xarTsSeedDataVariants(vs any, kw any, stbl any, taken any) any {
	if (!pairp(vs)) {
		return taken
	} else {
		v := alHead(vs)
		vraw := func() any {
			if (symbolp(v) && (!(v == nil))) {
				return alStr(v)
			} else if (pairp(v) && symbolp(alHead(v)) && (!(alHead(v) == nil))) {
				return alStr(alHead(v))
			} else {
				return nil
			}
		}()
		t2 := func() any { if (vraw == nil) { return taken }; return alPut(taken, xarLookupPascal(vraw, stbl, kw), true) }()
		return xarTsSeedDataVariants(alTail(vs), kw, stbl, t2)
	}
}

// Seed file-level TypeScript names already claimed by inline module roots, top-level declarations,
// `data` variant constructors, and inline `(import ...)` aliases/bindings so external ES imports
// never redeclare an existing file-scope binding.
func xarTsSeedTopTaken(forms any, kw any, stbl any, taken any) any {
	if (forms == nil) {
		return taken
	} else {
		f := alHead(forms)
		rem := alTail(forms)
		if (!(pairp(f) && symbolp(alHead(f)))) {
			return xarTsSeedTopTaken(rem, kw, stbl, taken)
		} else {
			hn := alStr(alHead(f))
			flen := xarProperListLen(f)
			if (alEqual(hn, "module") && (flen >= 2) && symbolp(alHead(alTail(f)))) {
				mraw := alStr(alHead(alTail(f)))
				r0 := alHead(xarSplitDotLoop(mraw, 0, alLen(mraw), 0, nil))
				rid := xarSanitizeIdent(r0, "ts", kw)
				return xarTsSeedTopTaken(rem, kw, stbl, alPut(taken, rid, true))
			} else if (alEqual(hn, "import") &&
				(flen >= 2) &&
				symbolp(alHead(alTail(f))) &&
				alTruthy(xarInlineModP(stringDowncase(alStr(alHead(alTail(f)))), stbl))) {
				hasAl, alias, hasOn, onlys := xarParseImportOpts(alTail(alTail(f)), nil, nil, nil, nil)
				t2 := func() any {
					if (alTruthy(hasOn) && alTruthy(xarProperListP(onlys))) {
						return xarTsSeedIdList(xarSanSymList(onlys, "ts", kw, nil), taken)
					} else if alTruthy(hasAl) {
						return alPut(taken, xarSanitizeIdent(alStr(alias), "ts", kw), true)
					} else {
						return taken
					}
				}()
				return xarTsSeedTopTaken(rem, kw, stbl, t2)
			} else if ((flen >= 3) &&
				(((alEqual(hn, "defun") ||
							alEqual(hn, "defun-local") ||
							alEqual(hn, "def") ||
							alEqual(hn, "def-")) &&
						alTruthy(xarFnHdrP(alHead(alTail(f))))) ||
					(alEqual(hn, "defmacro") && symbolp(alHead(alTail(f)))))) {
				_fsym, fraw, _tps := xarSplitFnHdr(alHead(alTail(f)))
				return xarTsSeedTopTaken(rem, kw, stbl, alPut(taken, xarSanitizeIdent(fraw, "ts", kw), true))
			} else if (alTruthy(xarStrEq2(hn, "defstruct", "struct")) &&
				(flen >= 2) &&
				(symbolp(alHead(alTail(f))) || (pairp(alHead(alTail(f))) && symbolp(alHead(alHead(alTail(f))))))) {
				_ssym, sraw, _tps := xarSplitTypeHdr(alHead(alTail(f)))
				return xarTsSeedTopTaken(rem, kw, stbl, alPut(taken, xarLookupPascal(sraw, stbl, kw), true))
			} else if (alEqual(hn, "data") &&
				(flen >= 2) &&
				(symbolp(alHead(alTail(f))) || (pairp(alHead(alTail(f))) && symbolp(alHead(alHead(alTail(f))))))) {
				_dsym, draw, _tps := xarSplitTypeHdr(alHead(alTail(f)))
				t1 := alPut(taken, xarLookupPascal(draw, stbl, kw), true)
				return xarTsSeedTopTaken(rem, kw, stbl, xarTsSeedDataVariants(alTail(alTail(f)), kw, stbl, t1))
			} else if (alEqual(hn, "type") &&
				(flen >= 3) &&
				(symbolp(alHead(alTail(f))) || (pairp(alHead(alTail(f))) && symbolp(alHead(alHead(alTail(f))))))) {
				_tsym, traw, _tps := xarSplitTypeHdr(alHead(alTail(f)))
				return xarTsSeedTopTaken(rem, kw, stbl, alPut(taken, xarLookupPascal(traw, stbl, kw), true))
			} else {
				return xarTsSeedTopTaken(rem, kw, stbl, taken)
			}
		}
	}
}

// Assign unique file-level TypeScript names for each `:only` symbol of an external import, reusing
// the same name for identical `(module, symbol)` pairs.
func xarTsPrescanOnlyIds(onlyL any, mlow any, stbl any, taken any) (any, any) {
	if (onlyL == nil) {
		return stbl, taken
	} else {
		symId := alHead(onlyL)
		okey := alCat("__ts_ext_only_", mlow, ":", symId)
		if alHas(stbl, okey) {
			return xarTsPrescanOnlyIds(alTail(onlyL), mlow, stbl, taken)
		} else {
			chosen := func() any { if alHas(taken, symId) { return xarTsFreshImpId(symId, 2, taken) }; return symId }()
			return xarTsPrescanOnlyIds(alTail(onlyL), mlow, alPut(stbl, okey, chosen), alPut(taken, chosen, true))
		}
	}
}

// Walk all top-level and nested module forms to pre-assign collision-free file-scope identifiers for
// external TypeScript ES imports, preserving deduplication for identical imports.
func xarTsPrescanImportsLoop(forms any, kw any, stbl any, taken any) (any, any) {
	if (forms == nil) {
		return stbl, taken
	} else {
		f := alHead(forms)
		rem := alTail(forms)
		if alTruthy(xarTsExtImportP(f, stbl)) {
			mraw := alStr(alHead(alTail(f)))
			mlow := stringDowncase(mraw)
			hasAl, alias, hasOn, onlys := xarParseImportOpts(alTail(alTail(f)), nil, nil, nil, nil)
			onlyL := func() any { if (alTruthy(hasOn) && alTruthy(xarProperListP(onlys))) { return xarSanSymList(onlys, "ts", kw, nil) }; return nil }()
			if (!(onlyL == nil)) {
				s1, t1 := xarTsPrescanOnlyIds(onlyL, mlow, stbl, taken)
				return xarTsPrescanImportsLoop(rem, kw, s1, t1)
			} else {
				wantId := func() any { if alTruthy(hasAl) { return xarSanitizeIdent(alStr(alias), "ts", kw) }; return xarSanitizeIdent(mraw, "ts", kw) }()
				ikey := alCat("__ts_ext_id_", mlow, ":", wantId)
				if alHas(stbl, ikey) {
					return xarTsPrescanImportsLoop(rem, kw, stbl, taken)
				} else {
					chosen := func() any { if alHas(taken, wantId) { return xarTsFreshImpId(wantId, 2, taken) }; return wantId }()
					return xarTsPrescanImportsLoop(rem, kw, alPut(stbl, ikey, chosen), alPut(taken, chosen, true))
				}
			}
		} else if (pairp(f) &&
			symbolp(alHead(f)) &&
			alEqual(alStr(alHead(f)), "module") &&
			(xarProperListLen(f) >= 2) &&
			symbolp(alHead(alTail(f)))) {
			s1, t1 := xarTsPrescanImportsLoop(alTail(alTail(f)), kw, stbl, taken)
			return xarTsPrescanImportsLoop(rem, kw, s1, t1)
		} else {
			return xarTsPrescanImportsLoop(rem, kw, stbl, taken)
		}
	}
}

// Precompute file-level disambiguated identifiers for all external TypeScript ES imports into `stbl`.
func xarTsPrescanImports(forms any, stbl any) any {
	kw := xarStblKw(stbl, "ts")
	taken0 := xarTsSeedTopTaken(forms, kw, stbl, map[any]any{})
	stbl2, _t := xarTsPrescanImportsLoop(forms, kw, stbl, taken0)
	return stbl2
}

// Top-level wrapper rendering a `(module ...)` form with an empty scope environment (hoisting
// external TypeScript ES imports above `export namespace`).
func xarRenderModule(form any, stbl any, lang any, annotate any) any {
	stbl1 := func() any { if alEqual(lang, "ts") { return xarTsPrescanImports([]any{form}, stbl) }; return stbl }()
	body := xarRenderModuleEnv(form, xarEnvEmptyS(lang, stbl1), stbl1, lang, annotate, map[any]any{}, "")
	if alEqual(lang, "ts") {
		hoisted, _seen := xarTsHoistModImports(alTail(alTail(form)), stbl1, annotate, map[any]any{}, nil)
		return alCat(hoisted, body)
	} else {
		return body
	}
}

// Map an Alien FFI boundary type name to its Rust C-ABI type string.
func xarFfiRustTy(tname string) string {
	if (alEqual(tname, "i64") || alEqual(tname, "int")) {
		return "i64"
	} else if alEqual(tname, "u64") {
		return "u64"
	} else if alEqual(tname, "i32") {
		return "i32"
	} else if alEqual(tname, "u32") {
		return "u32"
	} else if alEqual(tname, "f64") {
		return "f64"
	} else if alEqual(tname, "f32") {
		return "f32"
	} else if alEqual(tname, "bool") {
		return "bool"
	} else if alEqual(tname, "c-ptr") {
		return "*mut core::ffi::c_void"
	} else if alEqual(tname, "c-str") {
		return "*const core::ffi::c_char"
	} else if alEqual(tname, "void") {
		return "()"
	} else {
		return tname
	}
}

// Format typed FFI parameter list `((p1 t1) ...)` for Rust signatures or comment declarations.
func xarFfiFmtParamsLoop(ps any, lang any, kw any, acc any) any {
	if (!pairp(ps)) {
		return stringJoin(reverse(acc), ", ")
	} else {
		p := alHead(ps)
		pn := func() any { if (pairp(p) && symbolp(alHead(p))) { return xarSanitizeIdent(alStr(alHead(p)), lang, kw) }; return xarSanitizeIdent(alStr(p), lang, kw) }()
		pty := func() any { if (pairp(p) && pairp(alTail(p))) { return alHead(alTail(p)) }; return nil }()
		ts := func() any {
			if alTruthy(xarFfiCfnTyP(pty)) {
				return xarFfiCfnText(pty, lang)
			} else if (pty == nil) {
				return "i64"
			} else if alEqual(lang, "rust") {
				return xarFfiRustTy(stringDowncase(alStr(pty)))
			} else {
				return stringDowncase(alStr(pty))
			}
		}()
		return xarFfiFmtParamsLoop(alTail(ps), lang, kw, alCons(alCat(pn, ": ", ts), acc))
	}
}

// Recognize a structured FFI v2 callback type `(c-fn ((p t) ...) -> ret)` in an extern-c parameter position.
func xarFfiCfnTyP(ty any) bool {
	return (pairp(ty) &&
		symbolp(alHead(ty)) &&
		alEqual(stringDowncase(alStr(alHead(ty))), "c-fn") &&
		pairp(alTail(ty)) &&
		pairp(alTail(alTail(ty))) &&
		pairp(alTail(alTail(alTail(ty)))))
}

// Collect the member type spellings of a `c-fn` parameter list (Rust C-ABI types for `rust`, Alien names otherwise).
func xarFfiCfnMemberTys(ps any, lang any, acc any) any {
	if (!pairp(ps)) {
		return reverse(acc)
	} else {
		p := alHead(ps)
		t0 := func() any { if (pairp(p) && pairp(alTail(p))) { return stringDowncase(alStr(alHead(alTail(p)))) }; return "i64" }()
		return xarFfiCfnMemberTys(
			alTail(ps),
			lang,
			alCons(func() any { if alEqual(lang, "rust") { return xarFfiRustTy(t0) }; return t0 }(), acc),
		)
	}
}

// Render a `c-fn` callback type: a Rust `extern "C" fn(..) -> R` pointer type, or `c-fn(..) -> R` text in comments.
func xarFfiCfnText(ty any, lang string) string {
	ps := alHead(alTail(ty))
	rty := stringDowncase(alStr(nth(3, ty)))
	mts := stringJoin(xarFfiCfnMemberTys(ps, lang, nil), ", ")
	if alEqual(lang, "rust") {
		return alCat("extern \"C\" fn(", mts, ")", func() any { if alEqual(rty, "void") { return "" }; return alCat(" -> ", xarFfiRustTy(rty)) }())
	} else {
		return alCat("c-fn(", mts, ") -> ", rty)
	}
}

// Render-side canonical callback signature text `t1,t2->ret` for an `ffi-callback` parameter list and return type.
func xarFfiCbSigText(ps any, rty any) string {
	return alCat(stringJoin(xarFfiCfnMemberTys(ps, "alien", nil), ","), "->", stringDowncase(alStr(rty)))
}

// Rewrite executable callbacks for target-language emitters, keeping syntax and data positions intact.
func xarFfiCbNormExpr(e any) any {
	if (!pairp(e)) {
		return e
	} else {
		hd := alHead(e)
		args := alTail(e)
		hn := func() any { if symbolp(hd) { return stringDowncase(alStr(hd)) }; return "" }()
		if (alEqual(hn, "quote") ||
			alEqual(hn, "__xa_vec_lit") ||
			alEqual(hn, "extern-c") ||
			alEqual(hn, "export-c")) {
			return e
		} else if (alEqual(hn, "quasiquote") && pairp(args) && (alTail(args) == nil)) {
			return []any{hd, xarFfiCbNormQq(alHead(args), 1)}
		} else if (alEqual(hn, "ffi-callback") &&
			(xarProperListLen(e) == 5) &&
			symbolp(alHead(alTail(e))) &&
			symbolp(nth(3, e)) &&
			alEqual(alStr(nth(3, e)), "->")) {
			return []any{hd, alHead(alTail(e)), xarFfiCbSigText(nth(2, e), nth(4, e))}
		} else if ((alEqual(hn, "case") || alEqual(hn, "match")) && pairp(args)) {
			return alCons(hd, alCons(xarFfiCbNormExpr(alHead(args)), xarFfiCbNormItems(alTail(args), nil)))
		} else if alEqual(hn, "recv-match") {
			return alCons(hd, xarFfiCbNormItems(args, nil))
		} else if alEqual(hn, "cond") {
			return alCons(hd, xarFfiCbNormClauses(args, nil))
		} else if ((alEqual(hn, "let") || alEqual(hn, "let*") || alEqual(hn, "par-let")) && pairp(args)) {
			return alCons(hd, alCons(xarFfiCbNormItems(alHead(args), nil), xarFfiCbNormList(alTail(args), nil)))
		} else if ((alEqual(hn, "lambda") || alEqual(hn, "bind") || alEqual(hn, "mv-let")) && pairp(args)) {
			return alCons(hd, alCons(alHead(args), xarFfiCbNormList(alTail(args), nil)))
		} else if ((alEqual(hn, "def") ||
				alEqual(hn, "def-") ||
				alEqual(hn, "defun") ||
				alEqual(hn, "defun-local") ||
				alEqual(hn, "defmacro")) &&
			pairp(args) &&
			pairp(alTail(args))) {
			return alCons(hd, alCons(alHead(args), alCons(alHead(alTail(args)), xarFfiCbNormList(alTail(alTail(args)), nil))))
		} else {
			return xarFfiCbNormList(e, nil)
		}
	}
}

// Walk quasiquoted data without rewriting it; only depth-one unquotes return to executable code.
// local
func xarFfiCbNormQq(e any, depth int64) any {
	if (!pairp(e)) {
		return e
	} else {
		hd := alHead(e)
		args := alTail(e)
		hn := func() any { if (symbolp(hd) && pairp(args) && (alTail(args) == nil)) { return stringDowncase(alStr(hd)) }; return "" }()
		if alEqual(hn, "quasiquote") {
			return []any{hd, xarFfiCbNormQq(alHead(args), alWrap((depth + 1)))}
		} else if (alEqual(hn, "unquote") || alEqual(hn, "unquote-splicing")) {
			return []any{
				hd,
				func() any { if (depth == 1) { return xarFfiCbNormExpr(alHead(args)) }; return xarFfiCbNormQq(alHead(args), alWrap((depth - 1))) }(),
			}
		} else {
			return alCons(xarFfiCbNormQq(hd, depth), xarFfiCbNormQq(args, depth))
		}
	}
}

// Keep case keys, match patterns, and let binders opaque while normalizing each executable tail.
// local
func xarFfiCbNormItems(xs any, acc any) any {
	if (!pairp(xs)) {
		return xarFfiCbRevOnto(acc, xs)
	} else {
		it := alHead(xs)
		item := func() any { if pairp(it) { return alCons(alHead(it), xarFfiCbNormList(alTail(it), nil)) }; return it }()
		return xarFfiCbNormItems(alTail(xs), alCons(item, acc))
	}
}

// Normalize each executable test and body in a cond clause, not the clause spine itself.
// local
func xarFfiCbNormClauses(xs any, acc any) any {
	if (!pairp(xs)) {
		return xarFfiCbRevOnto(acc, xs)
	} else {
		return xarFfiCbNormClauses(alTail(xs), alCons(xarFfiCbNormList(alHead(xs), nil), acc))
	}
}

// Rewrite each element of (possibly improper) list `xs` with `xar-ffi-cb-norm-expr`, preserving any dotted tail.
func xarFfiCbNormList(xs any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else if pairp(xs) {
		return xarFfiCbNormList(alTail(xs), alCons(xarFfiCbNormExpr(alHead(xs)), acc))
	} else {
		return xarFfiCbRevOnto(acc, xarFfiCbNormExpr(xs))
	}
}

// Cons reversed accumulator `racc` back onto tail `tl`, rebuilding a dotted list in original order.
func xarFfiCbRevOnto(racc any, tl any) any {
	if (racc == nil) {
		return tl
	} else {
		return xarFfiCbRevOnto(alTail(racc), alCons(alHead(racc), tl))
	}
}

// Test whether any `ffi-callback` head occurs in `stk` (iterative), so callback-free programs skip normalization.
func xarFfiCbAnyP(stk any) bool {
	if (stk == nil) {
		return nil
	} else {
		e := alHead(stk)
		if (!pairp(e)) {
			return xarFfiCbAnyP(alTail(stk))
		} else if (symbolp(alHead(e)) && alEqual(stringDowncase(alStr(alHead(e))), "ffi-callback")) {
			return true
		} else {
			return xarFfiCbAnyP(alCons(alHead(e), alCons(alTail(e), alTail(stk))))
		}
	}
}

// Normalize `ffi-callback` forms in a whole program before rendering (identity when the program has none).
func xarFfiCbNormForms(forms any) any {
	if alTruthy(xarFfiCbAnyP([]any{forms})) {
		return xarFfiCbNormList(forms, nil)
	} else {
		return forms
	}
}

// Extract sanitized argument names from an FFI parameter list for Rust `export-c` forwarding calls.
func xarFfiArgNamesLoop(ps any, lang any, kw any, acc any) any {
	if (!pairp(ps)) {
		return stringJoin(reverse(acc), ", ")
	} else {
		p := alHead(ps)
		pn := func() any { if (pairp(p) && symbolp(alHead(p))) { return xarSanitizeIdent(alStr(alHead(p)), lang, kw) }; return xarSanitizeIdent(alStr(p), lang, kw) }()
		return xarFfiArgNamesLoop(alTail(ps), lang, kw, alCons(pn, acc))
	}
}

// Extract the lowercased return type name following optional `->` in an FFI declaration tail.
func xarFfiRetName(tail any) string {
	if (pairp(tail) &&
		symbolp(alHead(tail)) &&
		alEqual(alStr(alHead(tail)), "->") &&
		pairp(alTail(tail))) {
		return stringDowncase(alStr(alHead(alTail(tail))))
	} else if pairp(tail) {
		return stringDowncase(alStr(alHead(tail)))
	} else {
		return "void"
	}
}

// Render `(extern-c alien-name "c_sym" ((p t) ...) -> ret)` across Py, JS, TS, Rust, Go, and Erlang.
func xarRenderExternC(f any, env any, lang any) string {
	kw := xarEnvKw(env)
	aname := func() any { if pairp(alTail(f)) { return alStr(alHead(alTail(f))) }; return "extern_fn" }()
	csym := func() any { if (pairp(alTail(f)) && pairp(alTail(alTail(f)))) { return alStr(nth(2, f)) }; return aname }()
	ps := func() any { if (xarProperListLen(f) >= 4) { return nth(3, f) }; return nil }()
	rtail := func() any { if (xarProperListLen(f) >= 5) { return alTail(alTail(alTail(alTail(f)))) }; return nil }()
	rname := xarFfiRetName(rtail)
	san := xarSanitizeIdent(aname, lang, kw)
	pstr := xarFfiFmtParamsLoop(ps, lang, kw, nil)
	csan := xarSanitizeComment(csym, nil)
	if alEqual(lang, "rust") {
		retS := func() any { if alEqual(rname, "void") { return "" }; return alCat(" -> ", xarFfiRustTy(rname)) }()
		lnk := func() any { if alEqual(san, csym) { return "" }; return alCat("    #[link_name = ", xarEscapeStr(csym), "]\n") }()
		return alCat("// !caps: !ffi\nextern \"C\" {\n", lnk, "    pub fn ", san, "(", pstr, ")", retS, ";\n}\n\n")
	} else if alEqual(lang, "py") {
		return alCat("# !caps: !ffi\n# extern-c: ", xarSanitizeComment(aname, nil), " -> \"", csan, "\"(", pstr, ") -> ", rname, "\n\n")
	} else if alEqual(lang, "erl") {
		return alCat("% !caps: !ffi\n% extern-c: ", xarSanitizeComment(aname, nil), " -> \"", csan, "\"(", pstr, ") -> ", rname, "\n\n")
	} else {
		return alCat("// !caps: !ffi\n// extern-c: ", xarSanitizeComment(aname, nil), " -> \"", csan, "\"(", pstr, ") -> ", rname, "\n\n")
	}
}

// Render `(export-c "c_sym" alien-fn ((p t) ...) -> ret)` across Py, JS, TS, Rust, Go, and Erlang.
func xarRenderExportC(f any, env any, lang any) string {
	kw := xarEnvKw(env)
	csym := func() any { if pairp(alTail(f)) { return alStr(alHead(alTail(f))) }; return "export_fn" }()
	afn := func() any { if (pairp(alTail(f)) && pairp(alTail(alTail(f)))) { return alStr(nth(2, f)) }; return csym }()
	ps := func() any { if (xarProperListLen(f) >= 4) { return nth(3, f) }; return nil }()
	rtail := func() any { if (xarProperListLen(f) >= 5) { return alTail(alTail(alTail(alTail(f)))) }; return nil }()
	rname := xarFfiRetName(rtail)
	pstr := xarFfiFmtParamsLoop(ps, lang, kw, nil)
	csan := xarSanitizeComment(csym, nil)
	asan := xarSanitizeComment(afn, nil)
	if alEqual(lang, "rust") {
		fnSan := xarSanitizeIdent(afn, "rust", kw)
		argsS := xarFfiArgNamesLoop(ps, "rust", kw, nil)
		isVoid := alEqual(rname, "void")
		retS := func() any { if alTruthy(isVoid) { return "" }; return alCat(" -> ", xarFfiRustTy(rname)) }()
		callS := alCat(fnSan, "(", argsS, ")", func() any { if alTruthy(isVoid) { return ";" }; return "" }())
		return alCat("#[no_mangle]\npub extern \"C\" fn ", csym, "(", pstr, ")", retS, " {\n    ", callS, "\n}\n\n")
	} else if alEqual(lang, "py") {
		return alCat("# export-c: \"", csan, "\" -> ", asan, "(", pstr, ") -> ", rname, "\n\n")
	} else if alEqual(lang, "erl") {
		return alCat("% export-c: \"", csan, "\" -> ", asan, "(", pstr, ") -> ", rname, "\n\n")
	} else {
		return alCat("// export-c: \"", csan, "\" -> ", asan, "(", pstr, ") -> ", rname, "\n\n")
	}
}

// Return true when a top-level or module form renders as a declaration item rather than a bare statement.
func xarTopDeclFormP(f any) any {
	if (pairp(f) && symbolp(alHead(f))) {
		hn := alStr(alHead(f))
		flen := xarProperListLen(f)
		return alOr(
			alAnd(
				(alEqual(hn, "defun") ||
					alEqual(hn, "defun-local") ||
					alEqual(hn, "def") ||
					alEqual(hn, "def-")),
				func() any {
					return alAnd((flen >= 3), func() any { return xarFnHdrP(alHead(alTail(f))) })
				},
			),
			func() any {
				return alOr(
					(alEqual(hn, "defmacro") && (flen >= 3) && symbolp(alHead(alTail(f)))),
					func() any {
						return alOr(
							alAnd(
								xarStrEq2(hn, "defstruct", "struct"),
								func() any {
									return ((flen >= 2) &&
										(symbolp(alHead(alTail(f))) || (pairp(alHead(alTail(f))) && symbolp(alHead(alHead(alTail(f)))))))
								},
							),
							func() any {
								return alOr(
									(alEqual(hn, "data") &&
										(flen >= 2) &&
										(symbolp(alHead(alTail(f))) || (pairp(alHead(alTail(f))) && symbolp(alHead(alHead(alTail(f))))))),
									func() any {
										return alOr(
											(alEqual(hn, "type") &&
												(flen >= 3) &&
												(symbolp(alHead(alTail(f))) || (pairp(alHead(alTail(f))) && symbolp(alHead(alHead(alTail(f))))))),
											func() any {
												return alOr(
													alEqual(hn, "export"),
													func() any {
														return alOr(
															alEqual(hn, "import"),
															func() any {
																return alOr(
																	alEqual(hn, "extern-c"),
																	func() any {
																		return alOr(
																			alEqual(hn, "export-c"),
																			func() any {
																				return alOr(
																					(alEqual(hn, "module") && (flen >= 2) && symbolp(alHead(alTail(f)))),
																					func() any {
																						return alOr(xarTraitFormP(f), func() any { return xarImplFormP(f) })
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
	} else {
		return nil
	}
}

// Dispatch a single top-level or module-level form
// (`def`/`defmacro`/`struct`/`data`/`export`/`import`/`module`/statement) to its renderer.
func xarRenderTopFormEnv(f any, env any, stbl any, lang any, annotate any, docmap any, docPfx any, idx any) any {
	if (pairp(f) && symbolp(alHead(f))) {
		hn := alStr(alHead(f))
		flen := xarProperListLen(f)
		if ((alEqual(hn, "defun") ||
				alEqual(hn, "defun-local") ||
				alEqual(hn, "def") ||
				alEqual(hn, "def-")) &&
			(flen >= 3) &&
			alTruthy(xarFnHdrP(alHead(alTail(f))))) {
			return xarRenderDefunEnv(f, xarStrEq2(hn, "defun-local", "def-"), env, stbl, lang)
		} else if (alEqual(hn, "defmacro") && (flen >= 3) && symbolp(alHead(alTail(f)))) {
			return xarRenderDefunEnvEx(f, nil, true, env, stbl, lang)
		} else if (alTruthy(xarStrEq2(hn, "defstruct", "struct")) &&
			(flen >= 2) &&
			(symbolp(alHead(alTail(f))) || (pairp(alHead(alTail(f))) && symbolp(alHead(alHead(alTail(f))))))) {
			return xarRenderDefstructEnv(f, env, stbl, lang)
		} else if (alEqual(hn, "data") &&
			(flen >= 2) &&
			(symbolp(alHead(alTail(f))) || (pairp(alHead(alTail(f))) && symbolp(alHead(alHead(alTail(f))))))) {
			return xarRenderDataEnv(f, env, stbl, lang)
		} else if (alEqual(hn, "type") &&
			(flen >= 3) &&
			(symbolp(alHead(alTail(f))) || (pairp(alHead(alTail(f))) && symbolp(alHead(alHead(alTail(f))))))) {
			return xarRenderTypeAliasEnv(f, env, stbl, lang)
		} else if alEqual(hn, "export") {
			return xarRenderExport(alTail(f), lang)
		} else if alEqual(hn, "extern-c") {
			return xarRenderExternC(f, env, lang)
		} else if alEqual(hn, "export-c") {
			return xarRenderExportC(f, env, lang)
		} else if alEqual(hn, "import") {
			if (alEqual(lang, "ts") && (!(xarEnvCurmod(env) == nil)) && alTruthy(xarTsExtImportP(f, stbl))) {
				return ""
			} else {
				return xarRenderImportIn(alTail(f), lang, stbl)
			}
		} else if (alEqual(hn, "module") && (flen >= 2) && symbolp(alHead(alTail(f)))) {
			cpfx := func() any { if alEqual(docPfx, "t:") { return alCat("m:", alStr(idx), ":") }; return "" }()
			return xarRenderModuleEnv(f, env, stbl, lang, annotate, docmap, cpfx)
		} else if alTruthy(xarTraitFormP(f)) {
			return xarRenderTraitEnv(f, env, stbl, lang)
		} else if alTruthy(xarImplFormP(f)) {
			return xarRenderImplEnv(f, env, stbl, lang)
		} else if alEqual(lang, "rust") {
			return alCat("pub fn al_toplevel() {\n", xarRenderStmts([]any{f}, "void", 1, env, stbl, "rust", nil), "}\n\n")
		} else if (alTruthy(xarStrEq2(lang, "js", "ts")) && alTruthy(xarStmtNeedsBlockP(f, nil))) {
			return alCat("{\n", xarRenderStmts([]any{f}, "void", 1, env, stbl, lang, nil), "}\n\n")
		} else {
			return alCat(xarRenderStmts([]any{f}, "void", 0, env, stbl, lang, nil), "\n")
		}
	} else if alEqual(lang, "rust") {
		return alCat("pub fn al_toplevel() {\n", xarRenderStmts([]any{f}, "void", 1, env, stbl, "rust", nil), "}\n\n")
	} else {
		return alCat(xarRenderStmts([]any{f}, "void", 0, env, stbl, lang, nil), "\n")
	}
}

// Render a sequence of top-level or module forms while threading `(import ...)` scope updates,
// TypeScript ES import hoisting/deduplication, Rust top-level statement wrapping, and `--annotate`.
func xarRenderTopLoopEnvFull(forms any, stbl any, lang any, annotate any, env any, docmap any, docPfx any, idx any, seen any, rustTops any, acc any) any {
	if (forms == nil) {
		if (rustTops == nil) {
			return bytesConcat(reverse(acc))
		} else {
			tlNm, _e := xarEnvAlloc(alSym("al_toplevel"), env, "rust", true)
			tlFn := alCat("pub fn ", tlNm, "() {\n", bytesConcat(reverse(rustTops)), "}\n\n")
			return bytesConcat(reverse(alCons(tlFn, acc)))
		}
	} else {
		f := alHead(forms)
		isImp := (pairp(f) && symbolp(alHead(f)) && alEqual(alStr(alHead(f)), "import"))
		isTopTs := (alEqual(lang, "ts") && (xarEnvCurmod(env) == nil))
		isTopTsMod := alAnd(
			isTopTs,
			func() any {
				return (pairp(f) &&
					symbolp(alHead(f)) &&
					alEqual(alStr(alHead(f)), "module") &&
					(xarProperListLen(f) >= 2) &&
					symbolp(alHead(alTail(f))))
			},
		)
		env2 := func() any { if alTruthy(isImp) { return xarEnvApplyImport(env, f, stbl, lang) }; return env }()
		if (alEqual(lang, "rust") && (!alTruthy(xarTopDeclFormP(f)))) {
			ann := func() any { if alTruthy(annotate) { return alCat("    ", xarAnnotateLine(f, "rust")) }; return "" }()
			st0 := func() any { if alTruthy(xarStmtNeedsBlockP(f, nil)) { return alCat("    {\n", xarRenderStmts([]any{f}, "void", 2, env, stbl, "rust", nil), "    }\n") }; return xarRenderStmts([]any{f}, "void", 1, env, stbl, "rust", nil) }()
			return xarRenderTopLoopEnvFull(
				alTail(forms),
				stbl,
				lang,
				annotate,
				env2,
				docmap,
				docPfx,
				alWrap((idx + 1)),
				seen,
				alCons(alCat(ann, st0), rustTops),
				acc,
			)
		} else if (alTruthy(isTopTs) && alTruthy(isImp) && alTruthy(xarTsExtImportP(f, stbl))) {
			code, seen2 := xarTsRenderExtImportSeen(alTail(f), stbl, seen)
			if (alLen(code) == 0) {
				return xarRenderTopLoopEnvFull(
					alTail(forms),
					stbl,
					lang,
					annotate,
					env2,
					docmap,
					docPfx,
					alWrap((idx + 1)),
					seen2,
					rustTops,
					acc,
				)
			} else {
				ann := func() any { if alTruthy(annotate) { return xarAnnotateLine(f, lang) }; return "" }()
				doc := xarRenderDocblockFor(f, docmap, docPfx, idx, lang)
				return xarRenderTopLoopEnvFull(
					alTail(forms),
					stbl,
					lang,
					annotate,
					env2,
					docmap,
					docPfx,
					alWrap((idx + 1)),
					seen2,
					rustTops,
					alCons(code, alCons(doc, alCons(ann, acc))),
				)
			}
		} else {
			code := xarRenderTopFormEnv(f, env, stbl, lang, annotate, docmap, docPfx, idx)
			if (alTruthy(isImp) && (alLen(code) == 0)) {
				return xarRenderTopLoopEnvFull(
					alTail(forms),
					stbl,
					lang,
					annotate,
					env2,
					docmap,
					docPfx,
					alWrap((idx + 1)),
					seen,
					rustTops,
					acc,
				)
			} else if alTruthy(isTopTsMod) {
				hoisted, seen2 := xarTsHoistModImports(alTail(alTail(f)), stbl, annotate, seen, nil)
				ann := func() any { if alTruthy(annotate) { return xarAnnotateLine(f, lang) }; return "" }()
				doc := xarRenderDocblockFor(f, docmap, docPfx, idx, lang)
				return xarRenderTopLoopEnvFull(
					alTail(forms),
					stbl,
					lang,
					annotate,
					env2,
					docmap,
					docPfx,
					alWrap((idx + 1)),
					seen2,
					rustTops,
					alCons(code, alCons(doc, alCons(ann, func() any { if (alLen(hoisted) == 0) { return acc }; return alCons(hoisted, acc) }()))),
				)
			} else {
				ann := func() any { if alTruthy(annotate) { return xarAnnotateLine(f, lang) }; return "" }()
				doc := xarRenderDocblockFor(f, docmap, docPfx, idx, lang)
				return xarRenderTopLoopEnvFull(
					alTail(forms),
					stbl,
					lang,
					annotate,
					env2,
					docmap,
					docPfx,
					alWrap((idx + 1)),
					seen,
					rustTops,
					alCons(code, alCons(doc, alCons(ann, acc))),
				)
			}
		}
	}
}

// Render a sequence of top-level or module forms while threading `(import ...)` scope updates,
// TypeScript ES import hoisting/deduplication, and optional `--annotate` comments.
func xarRenderTopLoopEnvSeen(forms any, stbl any, lang any, annotate any, env any, docmap any, docPfx any, idx any, seen any, acc any) any {
	return xarRenderTopLoopEnvFull(forms, stbl, lang, annotate, env, docmap, docPfx, idx, seen, nil, acc)
}

// Render a sequence of top-level forms while threading `(import ...)` scope updates and optional
// `--annotate` comments.
func xarRenderTopLoopEnv(forms any, stbl any, lang any, annotate any, env any, docmap any, docPfx any, idx any, acc any) any {
	return xarRenderTopLoopEnvSeen(
		forms,
		stbl,
		lang,
		annotate,
		env,
		docmap,
		docPfx,
		idx,
		map[any]any{},
		acc,
	)
}

