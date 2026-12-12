// [Alien pure view (go) | 31 fns, 0 structs | 0 effectful]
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
func alDel(m any, k any) map[any]any {
	mp, ok := m.(map[any]any)
	if !ok { panic("map-del: expected map") }
	out := make(map[any]any, len(mp))
	for mk, mv := range mp { if mk != k { out[mk] = mv } }
	return out
}

// True for any `&`-prefixed borrow head (built-in or user type), excluding `&rest` and `&open`.
func xarT21BorHeadP(s string) bool {
	return (stringp(s) &&
		(alLen(s) > 1) &&
		(alAt(s, 0) == 38) &&
		(!(alEqual(s, "&rest"))) &&
		(!(alEqual(s, "&open"))))
}

// True when a raw Alien type expression is a read-only borrow type (`&i64-vec`, `(&vec T)`, `&Buf`, ...).
func xarT21BorTypeP(ty any) bool {
	if (symbolp(ty) && (!(ty == nil))) {
		return xarT21BorHeadP(stringDowncase(alStr(ty)))
	} else if (pairp(ty) && symbolp(alHead(ty)) && (!(alHead(ty) == nil))) {
		return xarT21BorHeadP(stringDowncase(alStr(alHead(ty))))
	} else {
		return nil
	}
}

// Lowercased base head name of a borrow type with its leading `&` removed (`(&vec i64)` -> `"vec"`).
func xarT21BorBaseHead(ty any) string {
	s := stringDowncase(alStr(func() any { if pairp(ty) { return alHead(ty) }; return ty }()))
	if alTruthy(xarT21BorHeadP(s)) {
		return alSub(s, 1, alLen(s))
	} else {
		return s
	}
}

// Strip the leading `&` from a borrow type while preserving original symbol casing (`&Buf` -> `Buf`).
func xarT21BorErase(ty any) any {
	if (symbolp(ty) && (!(ty == nil)) && alTruthy(xarT21BorHeadP(stringDowncase(alStr(ty))))) {
		s := alStr(ty)
		return alSym(alSub(s, 1, alLen(s)))
	} else if (pairp(ty) &&
		symbolp(alHead(ty)) &&
		(!(alHead(ty) == nil)) &&
		alTruthy(xarT21BorHeadP(stringDowncase(alStr(alHead(ty)))))) {
		s := alStr(alHead(ty))
		return alCons(alSym(alSub(s, 1, alLen(s))), alTail(ty))
	} else {
		return ty
	}
}

// Wrap a Python borrowed sequence type with `Annotated[..., N]` when a vector length annotation is present.
// local
func xarT21PySized(base string, vlen int64, slen string) string {
	if (alLen(slen) > 0) {
		return xarT12SymLenStr(base, "", "", slen, "py", true)
	} else if (vlen >= 0) {
		return alCat("Annotated[", base, ", ", alStr(vlen), "]")
	} else {
		return base
	}
}

// Render a borrowed parameter type in Python (`Sequence[T]`, `Mapping[K, V]`, `Strbuf`, record/newtype).
// local
func xarT21BorViewPy(ety any, head string, kw any, env any, stbl any) string {
	stblSub := xarStblRustDyn(stbl, "py")
	if alEqual(head, "vec") {
		if pairp(ety) {
			args := xarStripEffTypeArgs(alTail(ety), "vec", stbl, xarEnvToModCtx(env))
			elem := func() any { if pairp(args) { return xarRenderTypeIn(alHead(args), "py", kw, env, stblSub) }; return "Any" }()
			vlen := xarVecTailLen(args)
			slen := xarT12LenIdent(xarT12VecTailLenSym(args, stbl, xarEffTpset(nil, stbl)), kw)
			return xarT21PySized(alCat("Sequence[", elem, "]"), vlen, slen)
		} else {
			return "Sequence[Any]"
		}
	} else if alEqual(head, "map") {
		if pairp(ety) {
			args := xarStripEffTypeArgs(alTail(ety), "map", stbl, xarEnvToModCtx(env))
			kt := func() any { if pairp(args) { return xarRenderTypeIn(alHead(args), "py", kw, env, stblSub) }; return "Any" }()
			vt := func() any { if (pairp(args) && pairp(alTail(args))) { return xarRenderTypeIn(alHead(alTail(args)), "py", kw, env, stblSub) }; return "Any" }()
			return alCat("Mapping[", kt, ", ", vt, "]")
		} else {
			return "Mapping[Any, Any]"
		}
	} else if (alEqual(head, "i64-vec") ||
		alEqual(head, "i32-vec") ||
		alEqual(head, "u8-vec") ||
		alEqual(head, "f64-vec") ||
		alEqual(head, "f32-vec")) {
		base := func() any { if (alEqual(head, "f64-vec") || alEqual(head, "f32-vec")) { return "Sequence[float]" }; return "Sequence[int]" }()
		args := func() any { if pairp(ety) { return alTail(ety) }; return nil }()
		vlen := func() any { if pairp(ety) { return xarPrimVecLen(args) }; return -1 }()
		slen := func() any { if pairp(ety) { return xarT12LenIdent(xarT12PrimVecLenSym(args, stbl, xarEffTpset(nil, stbl)), kw) }; return "" }()
		return xarT21PySized(base, vlen, slen)
	} else {
		return xarRenderTypeIn(ety, "py", kw, env, stbl)
	}
}

// Append an optional length comment to a TypeScript borrowed packed-vector view.
// local
func xarT21TsSized(base string, ety any, kw any, stbl any) string {
	if (!pairp(ety)) {
		return base
	} else {
		args := alTail(ety)
		vlen := xarPrimVecLen(args)
		slen := xarT12LenIdent(xarT12PrimVecLenSym(args, stbl, xarEffTpset(nil, stbl)), kw)
		if (alLen(slen) > 0) {
			return xarT12SymLenStr(base, "", "", slen, "ts", true)
		} else if (vlen >= 0) {
			return alCat(base, xarLenCmt(vlen))
		} else {
			return base
		}
	}
}

// Render a borrowed parameter type in TypeScript (`readonly T[]`, `ReadonlyMap<K, V>`, `Readonly<...>`).
// local
func xarT21BorViewTs(ety any, head string, kw any, env any, stbl any) string {
	if (alEqual(head, "vec") || alEqual(head, "map")) {
		return xarRenderTypeIn(ety, "ts", kw, env, stbl)
	} else if alEqual(head, "i64-vec") {
		return xarT21TsSized("readonly bigint[]", ety, kw, stbl)
	} else if alEqual(head, "u8-vec") {
		return xarT21TsSized("Readonly<Uint8Array>", ety, kw, stbl)
	} else if alEqual(head, "i32-vec") {
		return xarT21TsSized("Readonly<Int32Array>", ety, kw, stbl)
	} else if alEqual(head, "f64-vec") {
		return xarT21TsSized("Readonly<Float64Array>", ety, kw, stbl)
	} else if alEqual(head, "f32-vec") {
		return xarT21TsSized("Readonly<Float32Array>", ety, kw, stbl)
	} else if alEqual(head, "record") {
		r := xarRenderTypeIn(ety, "ts", kw, env, stbl)
		if ((alLen(r) >= 12) && alEqual(alSub(r, 0, 12), "ReadonlyMap<")) {
			return r
		} else {
			return alCat("Readonly<", r, ">")
		}
	} else {
		return alCat("Readonly<", xarRenderTypeIn(ety, "ts", kw, env, stbl), ">")
	}
}

// Render a borrowed parameter type in Rust (`&[T]`, `&HashMap<K, V>`, `&HashMap<Val, Val>`, `&Strbuf`, `&Buf`).
// local
func xarT21BorViewRust(ety any, head string, kw any, env any, stbl any) string {
	stblSub := xarStblRustDyn(stbl, "rust")
	if alEqual(head, "vec") {
		if pairp(ety) {
			args := xarStripEffTypeArgs(alTail(ety), "vec", stbl, xarEnvToModCtx(env))
			elem := func() any { if pairp(args) { return xarRenderTypeIn(alHead(args), "rust", kw, env, stblSub) }; return "Val" }()
			return alCat("&[", elem, "]")
		} else {
			return "&[Val]"
		}
	} else if alEqual(head, "i64-vec") {
		return "&[i64]"
	} else if alEqual(head, "u8-vec") {
		return "&[u8]"
	} else if alEqual(head, "i32-vec") {
		return "&[i32]"
	} else if alEqual(head, "f64-vec") {
		return "&[f64]"
	} else if alEqual(head, "f32-vec") {
		return "&[f32]"
	} else {
		return alCat("&", xarRenderTypeIn(ety, "rust", kw, env, stbl))
	}
}

// Render a parameter type for shared targets (`py`, `js`, `ts`, `rust`), applying idiomatic borrow views for `&T`.
func xarT21BorView(ty any, lang string, kw any, env any, stbl any) string {
	if (!alTruthy(xarT21BorTypeP(ty))) {
		return xarRenderTypeIn(ty, lang, kw, env, stbl)
	} else {
		ety := xarT21BorErase(ty)
		head := xarT21BorBaseHead(ty)
		if alEqual(lang, "py") {
			return xarT21BorViewPy(ety, head, kw, env, stbl)
		} else if alEqual(lang, "ts") {
			return xarT21BorViewTs(ety, head, kw, env, stbl)
		} else if alEqual(lang, "rust") {
			return xarT21BorViewRust(ety, head, kw, env, stbl)
		} else {
			return xarRenderTypeIn(ety, lang, kw, env, stbl)
		}
	}
}

// Index of the first ` /* ` comment outside every `<...>` and `(...)` of rendered C++ type `b` (the trailing record
// or length note that must follow the `&`), or -1. Element comments such as `std::vector<AlMap /* record */>` stay put.
// local
func xarT21CppTopCmt(b string, i int64, depth int64) int64 {
	if (alWrap((i + 1)) >= alLen(b)) {
		return -1
	} else if ((alAt(b, i) == 47) && (alAt(b, alWrap((i + 1))) == 42)) {
		if (depth == 0) {
			if ((i > 0) && (alAt(b, alWrap((i - 1))) == 32)) {
				return alWrap((i - 1))
			} else {
				return i
			}
		} else {
			e := stringFind(b, "*/", alWrap((i + 2)))
			if (e < 0) {
				return -1
			} else {
				return xarT21CppTopCmt(b, alWrap((e + 2)), depth)
			}
		}
	} else if ((alAt(b, i) == 60) || (alAt(b, i) == 40)) {
		return xarT21CppTopCmt(b, alWrap((i + 1)), alWrap((depth + 1)))
	} else if (((alAt(b, i) == 62) && (!((i > 0) && (alAt(b, alWrap((i - 1))) == 45)))) || (alAt(b, i) == 41)) {
		return xarT21CppTopCmt(b, alWrap((i + 1)), alWrap((depth - 1)))
	} else {
		return xarT21CppTopCmt(b, alWrap((i + 1)), depth)
	}
}

// Render a borrowed C++20 parameter type as `const T&`, keeping a trailing top-level block comment outside `&`.
func xarT21BorViewCpp(ty any, kw any, env any, stbl any) string {
	b := xarCppRenderType(xarT21BorErase(ty), kw, env, stbl)
	cpos := xarT21CppTopCmt(b, 0, 0)
	if (cpos >= 0) {
		return alCat("const ", alSub(b, 0, cpos), "&", alSub(b, cpos, alLen(b)))
	} else {
		return alCat("const ", b, "&")
	}
}

// Emit Python `from collections.abc import ...` line when rendered output uses `Sequence[` or `Mapping[`.
func xarT21PyBorImports(body string) string {
	hasSeq := xarStrContainsP(body, "Sequence[")
	hasMap := xarStrContainsP(body, "Mapping[")
	if (alTruthy(hasSeq) && alTruthy(hasMap)) {
		return "from collections.abc import Mapping, Sequence\n"
	} else if alTruthy(hasSeq) {
		return "from collections.abc import Sequence\n"
	} else if alTruthy(hasMap) {
		return "from collections.abc import Mapping\n"
	} else {
		return ""
	}
}

// Collect `"name: &type"` labels for every borrowed parameter of a `def` parameter list.
// local
func xarT21BorParamNotes(params any, pnames any, acc any) any {
	if ((!pairp(params)) || (!pairp(pnames))) {
		return reverse(acc)
	} else if (symbolp(alHead(params)) && alEqual(stringDowncase(alStr(alHead(params))), "&rest")) {
		return xarT21BorParamNotes(alTail(params), pnames, acc)
	} else {
		_, hasTy, ty, _, _ := xarSplitTypedParam(alHead(params))
		return xarT21BorParamNotes(
			alTail(params),
			alTail(pnames),
			func() any { if (alTruthy(hasTy) && alTruthy(xarT21BorTypeP(ty))) { return alCons(alCat(alHead(pnames), ": ", formatSexp(ty)), acc) }; return acc }(),
		)
	}
}

// Build one comment line naming borrowed parameters for Go (`// &borrow: ...`) or Erlang (`% &borrow: ...`), or `""`.
func xarT21BorComment(params any, pnames any, pfx string) string {
	notes := xarT21BorParamNotes(params, pnames, nil)
	if (notes == nil) {
		return ""
	} else {
		return alCat(pfx, xarSanitizeComment(stringJoin(notes, ", "), nil), "\n")
	}
}

// Build the per-parameter boolean list indicating which parameter positions of a `def` are `&` borrows.
// local
func xarT21ParamBorFlags(ps any, acc any) any {
	if (!pairp(ps)) {
		return reverse(acc)
	} else if (symbolp(alHead(ps)) && alEqual(stringDowncase(alStr(alHead(ps))), "&rest")) {
		return xarT21ParamBorFlags(alTail(ps), acc)
	} else {
		_, hasTy, ty, _, _ := xarSplitTypedParam(alHead(ps))
		return xarT21ParamBorFlags(
			alTail(ps),
			alCons(alAnd(hasTy, func() any { return xarT21BorTypeP(ty) }), acc),
		)
	}
}

// True when any entry in boolean list `xs` is non-nil.
// local
func xarT21AnyTrueP(xs any) bool {
	if (xs == nil) {
		return nil
	} else if alTruthy(alHead(xs)) {
		return true
	} else {
		return xarT21AnyTrueP(alTail(xs))
	}
}

// Prescan all top-level and module definitions to record `__borfn_<key>` borrow-slot flags in `stbl`.
func xarT21PrescanBorfns(forms any, stbl any, modPfx any) any {
	if (!pairp(forms)) {
		return stbl
	} else {
		f := alHead(forms)
		rem := alTail(forms)
		if (!(pairp(f) && symbolp(alHead(f)))) {
			return xarT21PrescanBorfns(rem, stbl, modPfx)
		} else {
			hn := stringDowncase(alStr(alHead(f)))
			flen := xarProperListLen(f)
			if (alEqual(hn, "module") && (flen >= 2) && symbolp(alHead(alTail(f)))) {
				return xarT21PrescanBorfns(
					rem,
					xarT21PrescanBorfns(alTail(alTail(f)), stbl, stringDowncase(alStr(alHead(alTail(f))))),
					modPfx,
				)
			} else if ((flen >= 3) &&
				(alEqual(hn, "def") ||
					alEqual(hn, "defun") ||
					alEqual(hn, "def-") ||
					alEqual(hn, "defun-local")) &&
				alTruthy(xarFnHdrP(alHead(alTail(f)))) &&
				pairp(alHead(alTail(alTail(f))))) {
				_, fraw, _ := xarSplitFnHdr(alHead(alTail(f)))
				flags := xarT21ParamBorFlags(alHead(alTail(alTail(f))), nil)
				low := stringDowncase(fraw)
				key := func() any { if (modPfx == nil) { return low }; return alCat(modPfx, "/", low) }()
				return xarT21PrescanBorfns(
					rem,
					func() any { if alTruthy(xarT21AnyTrueP(flags)) { return alPut(stbl, alCat("__borfn_", key), flags) }; return stbl }(),
					modPfx,
				)
			} else {
				return xarT21PrescanBorfns(rem, stbl, modPfx)
			}
		}
	}
}

// Resolve the `__borfn_<key>` borrow-slot list for callee `raw` in `env`/`stbl`, or `nil` if none or locally shadowed.
func xarT21RustBorSlots(raw string, env any, stbl any) any {
	if ((stbl == nil) ||
		(!stringp(raw)) ||
		((!(env == nil)) &&
			alTruthy(func() any {
				u := xarEnvUsed(env)
				return ((!(u == nil)) && alHas(u, alCat("__xar_loc_", raw)))
			}()))) {
		return nil
	} else {
		low := stringDowncase(raw)
		sl := xarLastSlashLoop(low, 0, alLen(low), -1)
		if (sl > 0) {
			pfx := alSub(low, 0, sl)
			mem := alSub(low, alWrap((sl + 1)), alLen(low))
			al := func() any { if (env == nil) { return nil }; return xarEnvAliases(env) }()
			tm := func() any { if (al == nil) { return pfx }; return alMapGetOr(al, pfx, pfx) }()
			return alOr(
				alGet(stbl, alCat("__borfn_", tm, "/", mem)),
				func() any {
					return alGet(stbl, alCat("__borfn_", low))
				},
			)
		} else {
			cm := func() any { if (env == nil) { return nil }; return xarEnvCurmod(env) }()
			hcm := func() any { if (cm == nil) { return nil }; return alGet(stbl, alCat("__borfn_", cm, "/", low)) }()
			if (!(hcm == nil)) {
				return hcm
			} else {
				uq := func() any { if (env == nil) { return nil }; return xarEnvUnqual(env) }()
				tm := func() any { if (uq == nil) { return nil }; return alGet(uq, low) }()
				huq := func() any { if (tm == nil) { return nil }; return alGet(stbl, alCat("__borfn_", tm, "/", low)) }()
				if (!(huq == nil)) {
					return huq
				} else {
					return alGet(stbl, alCat("__borfn_", low))
				}
			}
		}
	}
}

// Build the initial `__cur_bor_vars` map (`low-name -> base-head`) from a Rust function's parameters.
// local
func xarT21BorVarsLoop(ps any, acc any) any {
	if (!pairp(ps)) {
		return acc
	} else if (symbolp(alHead(ps)) && alEqual(stringDowncase(alStr(alHead(ps))), "&rest")) {
		return xarT21BorVarsLoop(alTail(ps), acc)
	} else {
		sym, hasTy, ty, _, _ := xarSplitTypedParam(alHead(ps))
		nm := stringDowncase(alStr(sym))
		return xarT21BorVarsLoop(
			alTail(ps),
			func() any { if (alTruthy(hasTy) && alTruthy(xarT21BorTypeP(ty))) { return alPut(acc, nm, xarT21BorBaseHead(ty)) }; return acc }(),
		)
	}
}

// Attach `__cur_bor_vars` to `stbl` for a Rust function body (clearing any enclosing borrow-var map).
func xarT21RustBorVars(params any, stbl any) any {
	bm := xarT21BorVarsLoop(params, map[any]any{})
	return alPut(func() any { if (stbl == nil) { return map[any]any{} }; return stbl }(), "__cur_bor_vars", bm)
}

// Update `__cur_bor_vars` across a Rust `let` or `par-let` binding list (propagating borrow aliases, clearing shadows).
// local
func xarT21BorLetLoop(bnds any, outerBm any, acc any) any {
	if (!pairp(bnds)) {
		return acc
	} else {
		b := alHead(bnds)
		lhs := func() any { if pairp(b) { return alHead(b) }; return b }()
		rhs := func() any { if (pairp(b) && pairp(alTail(b))) { return alHead(alTail(b)) }; return nil }()
		sym, _, _ := xarSplitLetLhs(lhs)
		nm := stringDowncase(alStr(sym))
		rtag := func() any { if (symbolp(rhs) && (!(rhs == nil))) { return alGet(outerBm, stringDowncase(alStr(rhs))) }; return nil }()
		return xarT21BorLetLoop(
			alTail(bnds),
			outerBm,
			func() any { if stringp(rtag) { return alPut(acc, nm, rtag) }; return alDel(acc, nm) }(),
		)
	}
}

// Update `__cur_bor_vars` sequentially across a Rust `let*` binding list.
// local
func xarT21BorLetstarLoop(bnds any, bm any) any {
	if (!pairp(bnds)) {
		return bm
	} else {
		b := alHead(bnds)
		lhs := func() any { if pairp(b) { return alHead(b) }; return b }()
		rhs := func() any { if (pairp(b) && pairp(alTail(b))) { return alHead(alTail(b)) }; return nil }()
		sym, _, _ := xarSplitLetLhs(lhs)
		nm := stringDowncase(alStr(sym))
		rtag := func() any { if (symbolp(rhs) && (!(rhs == nil))) { return alGet(bm, stringDowncase(alStr(rhs))) }; return nil }()
		return xarT21BorLetstarLoop(
			alTail(bnds),
			func() any { if stringp(rtag) { return alPut(bm, nm, rtag) }; return alDel(bm, nm) }(),
		)
	}
}

// Propagate or shadow `__cur_bor_vars` in `stbl` for Rust `let` / `par-let` / `let*` scopes.
func xarT21RustBorLetVars(stbl any, bnds any, isStar bool) any {
	if ((stbl == nil) || (!(alHas(stbl, "__cur_bor_vars")))) {
		return stbl
	} else {
		bm := alGet(stbl, "__cur_bor_vars")
		if ((bm == nil) || (alLen(bm) == 0)) {
			return stbl
		} else {
			return alPut(stbl, "__cur_bor_vars", func() any { if alTruthy(isStar) { return xarT21BorLetstarLoop(bnds, bm) }; return xarT21BorLetLoop(bnds, bm, bm) }())
		}
	}
}

// Clear shadowed parameter names from `__cur_bor_vars` inside a Rust `lambda` or `mv-let`.
// local
func xarT21BorDelParams(ps any, bm any) any {
	if (!pairp(ps)) {
		return bm
	} else if (symbolp(alHead(ps)) && alEqual(stringDowncase(alStr(alHead(ps))), "&rest")) {
		return xarT21BorDelParams(alTail(ps), bm)
	} else {
		sym, _, _ := xarSplitTypedItem(alHead(ps))
		return xarT21BorDelParams(alTail(ps), alDel(bm, stringDowncase(alStr(sym))))
	}
}

// Remove shadowed binder names from `__cur_bor_vars` in `stbl`.
func xarT21RustBorShadow(stbl any, ps any) any {
	if ((stbl == nil) || (!(alHas(stbl, "__cur_bor_vars")))) {
		return stbl
	} else {
		bm := alGet(stbl, "__cur_bor_vars")
		if ((bm == nil) || (alLen(bm) == 0)) {
			return stbl
		} else {
			return alPut(stbl, "__cur_bor_vars", xarT21BorDelParams(ps, bm))
		}
	}
}

// Collect binder variable symbols from a list of match sub-patterns.
// local
func xarT21PatBindersList(ps any, acc any) any {
	if (!pairp(ps)) {
		return acc
	} else {
		return xarT21PatBindersList(alTail(ps), xarT21PatBinders(alHead(ps), acc))
	}
}

// Collect binder variable symbols from `(record ...)` pattern fields (supporting `:k`, `(:k)`, `(:k pat)`, and `:opt`).
// local
func xarT21PatRecBinders(fs any, acc any) any {
	if (!pairp(fs)) {
		return acc
	} else {
		f := alHead(fs)
		return xarT21PatRecBinders(
			alTail(fs),
			func() any {
				if alEq(f, alSym("&open")) {
					return acc
				} else if (symbolp(f) && (alLen(alStr(f)) > 1) && (alAt(alStr(f), 0) == 58)) {
					return alCons(alSym(alSub(alStr(f), 1, alLen(alStr(f)))), acc)
				} else if pairp(f) {
					n := xarProperListLen(f)
					k := alHead(f)
					ks := func() any { if symbolp(k) { return alStr(k) }; return "" }()
					opt := (pairp(alTail(f)) && alEq(alHead(alTail(f)), alSym(":opt")))
					if ((n == 1) && (alLen(ks) > 1) && (alAt(ks, 0) == 58)) {
						return alCons(alSym(alSub(ks, 1, alLen(ks))), acc)
					} else if (alTruthy(opt) && pairp(alTail(alTail(f)))) {
						return xarT21PatBinders(nth(2, f), acc)
					} else if ((!alTruthy(opt)) && pairp(alTail(f))) {
						return xarT21PatBinders(alHead(alTail(f)), acc)
					} else {
						return acc
					}
				} else {
					return acc
				}
			}(),
		)
	}
}

// Collect all binder variable symbols introduced by a `match`/`recv-match` pattern so shadowed Rust borrows are cleared.
func xarT21PatBinders(pat any, acc any) any {
	if ((pat == nil) || alEq(pat, true) || numberp(pat) || stringp(pat)) {
		return acc
	} else if symbolp(pat) {
		s := alStr(pat)
		if (alEqual(s, "_") ||
			alEqual(s, "else") ||
			alEqual(s, "nil") ||
			alEqual(s, "t") ||
			((alLen(s) > 0) && (alAt(s, 0) == 58))) {
			return acc
		} else {
			return alCons(pat, acc)
		}
	} else if (pairp(pat) && symbolp(alHead(pat))) {
		hn := stringDowncase(alStr(alHead(pat)))
		args := alTail(pat)
		if (alEqual(hn, "quote") || alEqual(hn, "quasiquote")) {
			return acc
		} else if alEqual(hn, ":") {
			if pairp(args) {
				return xarT21PatBinders(alHead(args), acc)
			} else {
				return acc
			}
		} else if alEqual(hn, "record") {
			return xarT21PatRecBinders(args, acc)
		} else {
			return xarT21PatBindersList(args, acc)
		}
	} else if pairp(pat) {
		return xarT21PatBindersList(pat, acc)
	} else {
		return acc
	}
}

// True when raw expression `arg` is a borrowed variable in the current Rust function (`__cur_bor_vars`).
func xarT21RustIsBorVarP(arg any, stbl any) bool {
	return (symbolp(arg) &&
		(!(arg == nil)) &&
		(!(stbl == nil)) &&
		alTruthy(func() any {
			bm := alGet(stbl, "__cur_bor_vars")
			return ((!(bm == nil)) && stringp(alGet(bm, stringDowncase(alStr(arg)))))
		}()))
}

// Wrap Rust call arguments in `&arg` for `&` borrow slots, leaving re-lent borrowed variables bare.
func xarT21RustBorCallArgs(rawArgs any, vals any, slots any, stbl any, acc any) any {
	if (vals == nil) {
		return reverse(acc)
	} else {
		raw := func() any { if pairp(rawArgs) { return alHead(rawArgs) }; return nil }()
		v := alHead(vals)
		isBor := alAnd(pairp(slots), func() any { return alHead(slots) })
		nv := func() any { if (alTruthy(isBor) && (!(alTruthy(xarT21RustIsBorVarP(raw, stbl))))) { return alCat("&", xarWrapRecv(v)) }; return v }()
		return xarT21RustBorCallArgs(
			func() any { if pairp(rawArgs) { return alTail(rawArgs) }; return nil }(),
			alTail(vals),
			func() any { if pairp(slots) { return alTail(slots) }; return nil }(),
			stbl,
			alCons(nv, acc),
		)
	}
}

