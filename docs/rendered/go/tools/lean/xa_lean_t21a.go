// [Alien pure view (go) | 57 fns, 0 structs | 0 effectful]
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

// True when `f` is a raw `(newtype ...)` or `(macros/newtype ...)` declaration (or `<alias>/newtype`).
// local
func xalT21aRawHeadP(f any, aliases any) bool {
	return (pairp(f) &&
		alTruthy(xalProperListP(f)) &&
		symbolp(alHead(f)) &&
		(!(alHead(f) == nil)) &&
		alTruthy(func() any {
			h := stringDowncase(alStr(alHead(f)))
			return (alEqual(h, "newtype") ||
				alEqual(h, "macros/newtype") ||
				((!(aliases == nil)) && alHas(aliases, h)))
		}()))
}

// True when `ty` is an internal `(__xa_ntbase <base>)` newtype carrier marker.
func xalT21aNtbaseP(ty any) bool {
	return (pairp(ty) &&
		alTruthy(xalProperListP(ty)) &&
		(xalProperListLen(ty) == 2) &&
		symbolp(alHead(ty)) &&
		(!(alHead(ty) == nil)) &&
		alEqual(stringDowncase(alStr(alHead(ty))), "__xa_ntbase"))
}

// Extracts `(cons field base)` from a carrier field spec `(field (__xa_ntbase base))`,
// `(field (__xa_ntbase base) pred ...)` (post-refinement-desugar shape), or parenthesized `((...))`.
// local
func xalT21aCarrierField(f any) any {
	if (pairp(f) &&
		alTruthy(xalProperListP(f)) &&
		(xalProperListLen(f) == 3) &&
		symbolp(alHead(f)) &&
		(alEq(alHead(f), alSym("struct")) || alEq(alHead(f), alSym("defstruct")))) {
		f2 := nth(2, f)
		fld := func() any { if (pairp(f2) && alTruthy(xalProperListP(f2)) && (xalProperListLen(f2) == 1) && pairp(alHead(f2))) { return alHead(f2) }; return f2 }()
		fln := func() any { if (pairp(fld) && alTruthy(xalProperListP(fld))) { return xalProperListLen(fld) }; return 0 }()
		if ((fln >= 2) &&
			symbolp(alHead(fld)) &&
			(!(alHead(fld) == nil)) &&
			alTruthy(xalT21aNtbaseP(alHead(alTail(fld))))) {
			inner := alHead(alTail(alHead(alTail(fld))))
			if (fln == 2) {
				return alCons(alHead(fld), inner)
			} else {
				return alCons(alHead(fld), alCons(inner, alCons(alSym("nt-b"), xalT12SubstList(alTail(alTail(fld)), alHead(fld), alSym("nt-b"), nil))))
			}
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Unwraps `(__xa_ntbase base)` (and any refinement wrapper) for trait-pass struct field scans.
func xalT21aStripNtbase(ty any) any {
	t1 := func() any { if alTruthy(xalT21aNtbaseP(ty)) { return alHead(alTail(ty)) }; return ty }()
	if alTruthy(xalT12RefineFormP(t1, nil)) {
		return alHead(t1)
	} else {
		return t1
	}
}

// Unwraps `(__xa_ntbase ...)` inside a single flattened `(field type)` struct spec for trait-pass scans.
func xalT21aFlatField(fld any) any {
	if (pairp(fld) &&
		alTruthy(xalProperListP(fld)) &&
		(xalProperListLen(fld) >= 2) &&
		alTruthy(xalT21aNtbaseP(alHead(alTail(fld))))) {
		return []any{alHead(fld), xalT21aStripNtbase(alHead(alTail(fld)))}
	} else {
		return fld
	}
}

// True when `f` is a compiler `--macroexpand` newtype carrier `(struct hdr (field (__xa_ntbase base)))`.
// local
func xalT21aCarrierP(f any) bool {
	return (!(xalT21aCarrierField(f) == nil))
}

// Collects `"<alias>/newtype"` keys from `(import macros :as <alias>)` forms in the current scope.
// local
func xalT21aMacroAliases(forms any, acc any) any {
	if (!pairp(forms)) {
		return acc
	} else {
		f := alHead(forms)
		return xalT21aMacroAliases(
			alTail(forms),
			func() any {
				if (pairp(f) &&
					alTruthy(xalProperListP(f)) &&
					(xalProperListLen(f) >= 4) &&
					symbolp(alHead(f)) &&
					alEqual(stringDowncase(alStr(alHead(f))), "import") &&
					symbolp(nth(1, f)) &&
					alEqual(stringDowncase(alStr(nth(1, f))), "macros") &&
					symbolp(nth(2, f)) &&
					alEqual(stringDowncase(alStr(nth(2, f))), ":as") &&
					symbolp(nth(3, f)) &&
					(!(nth(3, f) == nil))) {
					return alPut(acc, alCat(stringDowncase(alStr(nth(3, f))), "/newtype"), true)
				} else {
					return acc
				}
			}(),
		)
	}
}

// Fast-path scan: true when `forms` (top-level or directly inside any `(module ...)`) contains a newtype or carrier.
func xalT21aPresentP(forms any, aliases any) bool {
	if (!pairp(forms)) {
		return nil
	} else if (alTruthy(xalT21aRawHeadP(alHead(forms), aliases)) || alTruthy(xalT21aCarrierP(alHead(forms)))) {
		return true
	} else if (pairp(alHead(forms)) &&
		alTruthy(xalProperListP(alHead(forms))) &&
		alEq(alHead(alHead(forms)), alSym("module")) &&
		pairp(alTail(alHead(forms))) &&
		alTruthy(func() any {
			mb := alTail(alTail(alHead(forms)))
			return xalT21aPresentP(mb, xalT21aMacroAliases(mb, aliases))
		}())) {
		return true
	} else {
		return xalT21aPresentP(alTail(forms), aliases)
	}
}

// Reserved type names that a newtype declaration cannot shadow.
// local
func xalT21aReservedTypeP(s string) bool {
	return (alTruthy(xalReservedTypeNameP(alSym(s))) ||
		alEqual(s, "or") ||
		alEqual(s, "?") ||
		alEqual(s, "tuple") ||
		alEqual(s, "fn") ||
		alEqual(s, "function") ||
		alEqual(s, "record") ||
		alEqual(s, "!record") ||
		alEqual(s, "values") ||
		alEqual(s, "dyn") ||
		alEqual(s, "t") ||
		alEqual(s, "nil") ||
		alEqual(s, "_") ||
		alEqual(s, "newtype"))
}

// True for a valid newtype name symbol.
// local
func xalT21aValidTypeNameP(s any) bool {
	return (symbolp(s) &&
		(!(s == nil)) &&
		(!(alEq(s, true))) &&
		alTruthy(func() any {
			low := stringDowncase(alStr(s))
			return ((alLen(low) > 0) &&
				(!(alAt(low, 0) == 58)) &&
				(!(alAt(low, 0) == 33)) &&
				(!(alAt(low, 0) == 38)) &&
				(!alTruthy(xalT21aReservedTypeP(low))))
		}()))
}

// True for a packed vector base name.
// local
func xalT21aPackedVecP(s string) bool {
	return (alEqual(s, "i64-vec") ||
		alEqual(s, "f64-vec") ||
		alEqual(s, "f32-vec") ||
		alEqual(s, "i32-vec") ||
		alEqual(s, "u8-vec"))
}

// True for a `!`-prefixed FBIP container base name.
// local
func xalT21aBangBaseP(rest string) bool {
	return (alEqual(rest, "vec") ||
		alEqual(rest, "map") ||
		alEqual(rest, "strbuf") ||
		alEqual(rest, "record") ||
		alTruthy(xalT21aPackedVecP(rest)))
}

// True for a valid newtype parameter: plain type variable `a` or effect variable `!e`.
// local
func xalT21aValidTparamP(p any) bool {
	return (symbolp(p) &&
		(!(p == nil)) &&
		(!(alEq(p, true))) &&
		alTruthy(func() any {
			low := stringDowncase(alStr(p))
			if (alLen(low) == 0) {
				return nil
			} else if (alAt(low, 0) == 33) {
				rest := alSub(low, 1, alLen(low))
				return ((alLen(rest) > 0) &&
					(!(alEqual(rest, "pure"))) &&
					(!(alEqual(rest, "unique"))) &&
					(!alTruthy(xalT21aBangBaseP(rest))) &&
					(!(alTruthy(member(
						rest,
						[]any{"io", "fs", "fs-ro", "fs-rw", "net", "exec", "actors", "jit", "try", "dyn", "ffi"},
					)))))
			} else {
				return ((!(alAt(low, 0) == 58)) && (!(alAt(low, 0) == 38)) && (!alTruthy(xalT21aReservedTypeP(low))))
			}
		}()))
}

// Validates a non-empty list of newtype parameters with no duplicates.
// local
func xalT21aChkTparams(tps any, seen any) XalRespair {
	if (tps == nil) {
		return alCons(true, true)
	} else if (!pairp(tps)) {
		return alCons(nil, "newtype: invalid type header")
	} else if (!alTruthy(xalT21aValidTparamP(alHead(tps)))) {
		return alCons(nil, alCat("newtype: invalid type parameter ", alStr(alHead(tps))))
	} else if alHas(seen, stringDowncase(alStr(alHead(tps)))) {
		return alCons(nil, alCat("newtype: duplicate type parameter ", alStr(alHead(tps))))
	} else {
		return xalT21aChkTparams(alTail(tps), alPut(seen, stringDowncase(alStr(alHead(tps))), true))
	}
}

// Validates a newtype header `Name` or `(Name tparam ...)`, returning `(cons t (cons name tparams))`.
// local
func xalT21aChkHdr(hdr any) XalRespair {
	if symbolp(hdr) {
		if alTruthy(xalT21aValidTypeNameP(hdr)) {
			return alCons(true, alCons(hdr, nil))
		} else {
			return alCons(nil, alCat("newtype: invalid type name ", alStr(hdr)))
		}
	} else if (pairp(hdr) && alTruthy(xalProperListP(hdr))) {
		if (!alTruthy(xalT21aValidTypeNameP(alHead(hdr)))) {
			return alCons(nil, alCat("newtype: invalid type name ", alStr(alHead(hdr))))
		} else if (alTail(hdr) == nil) {
			return alCons(nil, alCat("newtype: generic type header expects at least 1 type parameter ", alStr(hdr)))
		} else {
			return xalLetOk(
				(_ok(xalT21aChkTparams(alTail(hdr), map[any]any{})))(),
				alCons(true, alCons(alHead(hdr), alTail(hdr))),
			)
		}
	} else {
		return alCons(nil, alCat("newtype: invalid type header ", alStr(hdr)))
	}
}

// Validates the surface base type expression of a newtype declaration.
// local
func xalT21aChkBase(base any) XalRespair {
	if (symbolp(base) && (!(base == nil)) && (!(alEq(base, true)))) {
		low := stringDowncase(alStr(base))
		if ((alAt(low, 0) == 33) &&
			(!((alLen(low) > 1) && alTruthy(xalT21aBangBaseP(alSub(low, 1, alLen(low))))))) {
			return alCons(nil, alCat("newtype: invalid base type ", alStr(base)))
		} else {
			return alCons(true, base)
		}
	} else if (pairp(base) && alTruthy(xalProperListP(base)) && (!(alHead(base) == nil))) {
		return alCons(true, base)
	} else {
		return alCons(nil, alCat("newtype: invalid base type ", alStr(base)))
	}
}

// Validates the field name of a newtype declaration (rejecting `p`, `_`, keywords, booleans).
// local
func xalT21aChkField(fld any) XalRespair {
	if (symbolp(fld) &&
		(!(fld == nil)) &&
		(!(alEq(fld, true))) &&
		alTruthy(func() any {
			low := stringDowncase(alStr(fld))
			return ((alLen(low) > 0) &&
				(!(alEqual(low, "p"))) &&
				(!(alEqual(low, "_"))) &&
				(!(alAt(low, 0) == 58)) &&
				(!(alAt(low, 0) == 33)) &&
				(!(alAt(low, 0) == 38)))
		}())) {
		return alCons(true, fld)
	} else {
		return alCons(nil, alCat("newtype: invalid field name ", alStr(fld)))
	}
}

// Rejects any newtype header type parameter used as a vector length index in `base` (message 17).
// local
func xalT21aChkNoLenParam(stk any, tpSet any) XalRespair {
	if (stk == nil) {
		return alCons(true, true)
	} else if pairp(alHead(stk)) {
		e := alHead(stk)
		if (alTruthy(xalProperListP(e)) && symbolp(alHead(e)) && (!(alHead(e) == nil))) {
			h := xalUnbangTypeStr(alHead(e))
			ln := xalProperListLen(e)
			if ((alEqual(h, "vec") || alEqual(h, "vector")) &&
				(ln == 3) &&
				symbolp(nth(2, e)) &&
				alHas(tpSet, stringDowncase(alStr(nth(2, e))))) {
				return alCons(nil, alCat("newtype: length parameter ", alStr(nth(2, e)), " is not supported in a newtype header"))
			} else if (alTruthy(xalT21aPackedVecP(h)) &&
				(ln == 2) &&
				symbolp(nth(1, e)) &&
				alHas(tpSet, stringDowncase(alStr(nth(1, e))))) {
				return alCons(nil, alCat("newtype: length parameter ", alStr(nth(1, e)), " is not supported in a newtype header"))
			} else {
				return xalT21aChkNoLenParam(xalAppendFast(alTail(e), alTail(stk)), tpSet)
			}
		} else {
			return xalT21aChkNoLenParam(alCons(alHead(e), alCons(alTail(e), alTail(stk))), tpSet)
		}
	} else {
		return xalT21aChkNoLenParam(alTail(stk), tpSet)
	}
}

// Builds a lowercase string set from a list of parameter symbols.
// local
func xalT21aSymSet(xs any, acc any) any {
	if (xs == nil) {
		return acc
	} else {
		return xalT21aSymSet(alTail(xs), alPut(acc, stringDowncase(alStr(alHead(xs))), true))
	}
}

// Strips a leading `!` uniqueness sigil from an affine newtype base type so Lean models its pure value.
// local
func xalT21aStripAffineBase(base any) any {
	if (symbolp(base) && (!(base == nil))) {
		s := stringDowncase(alStr(base))
		if ((alLen(s) > 1) && (alAt(s, 0) == 33) && alTruthy(xalT21aBangBaseP(alSub(s, 1, alLen(s))))) {
			return alSym(alSub(alStr(base), 1, alLen(alStr(base))))
		} else {
			return base
		}
	} else if (pairp(base) &&
		alTruthy(xalProperListP(base)) &&
		symbolp(alHead(base)) &&
		(!(alHead(base) == nil))) {
		s := stringDowncase(alStr(alHead(base)))
		if ((alLen(s) > 1) && (alAt(s, 0) == 33) && alTruthy(xalT21aBangBaseP(alSub(s, 1, alLen(s))))) {
			return alCons(alSym(alSub(alStr(alHead(base)), 1, alLen(alStr(alHead(base))))), alTail(base))
		} else {
			return base
		}
	} else {
		return base
	}
}

// Parses either a raw `(newtype hdr base [field])` or carrier `(struct hdr (field (__xa_ntbase base)))`
// into `(cons t (vec name tparams hdr base field))`, or `(cons nil err)`.
// local
func xalT21aParseDecl(f any) XalRespair {
	cf := xalT21aCarrierField(f)
	isCar := (!(cf == nil))
	ln := xalProperListLen(f)
	if ((!alTruthy(isCar)) && (!((ln == 3) || (ln == 4)))) {
		return alCons(nil, "newtype: expected (newtype Name BaseType [field-name])")
	} else {
		hdr := nth(1, f)
		base := func() any { if alTruthy(isCar) { return alTail(cf) }; return nth(2, f) }()
		fld := func() any {
			if alTruthy(isCar) {
				return alHead(cf)
			} else if (ln == 4) {
				return nth(3, f)
			} else {
				return alSym("val")
			}
		}()
		return xalT21aCheckDecl(hdr, base, fld)
	}
}

// Validates parsed newtype components (header, base, field, no length params) and returns `(cons t decl-vec)`.
// local
func xalT21aCheckDecl(hdr any, base any, fld any) XalRespair {
	return xalLetOk(
		hp(xalT21aChkHdr(hdr))(
			_b(xalT21aChkBase(base)),
			_f(xalT21aChkField(fld)),
			_l(xalT21aChkNoLenParam([]any{base}, xalT21aSymSet(alTail(hp), map[any]any{}))),
		),
		alCons(true, []any{alHead(hp), alTail(hp), hdr, xalT21aStripAffineBase(base), fld}),
	)
}

// Strips refinement wrapper `(Base binder pred ...)` to inspect the head type symbol.
// local
func xalT21aUnrefine(base any) any {
	if alTruthy(xalT12RefineFormP(base, nil)) {
		return alHead(base)
	} else {
		return base
	}
}

// Walks local newtype chains to detect cyclic declarations.
// local
func xalT21aCheckCycleOne(nm string, ntmap map[string]any, vis []string) XalRespair {
	if alTruthy(member(nm, vis)) {
		return alCons(nil, alCat("newtype: cyclic newtype definition ", stringJoin(reverse(alCons(nm, vis)), " -> ")))
	} else {
		d := ntmap[nm]
		base := xalT21aUnrefine(alAt(d, 3))
		bhead := func() any {
			if (symbolp(base) && (!(base == nil))) {
				return stringDowncase(alStr(base))
			} else if (pairp(base) && symbolp(alHead(base)) && (!(alHead(base) == nil))) {
				return stringDowncase(alStr(alHead(base)))
			} else {
				return ""
			}
		}()
		if ((alLen(bhead) > 0) && alHas(ntmap, bhead)) {
			return xalT21aCheckCycleOne(bhead, ntmap, alCons(nm, vis))
		} else {
			return alCons(true, base)
		}
	}
}

// Checks every declared newtype in `names` for cycles.
// local
func xalT21aCheckCycles(names any, ntmap any) XalRespair {
	if (names == nil) {
		return alCons(true, true)
	} else {
		return xalLetOk(
			(_ok(xalT21aCheckCycleOne(alHead(names), ntmap, nil)))(),
			xalT21aCheckCycles(alTail(names), ntmap),
		)
	}
}

// Strips `&` or `!` from a type naming a declared newtype in `ntmap` (parameter/return annotations).
// local
func xalT21aEraseNtType(ty any, ntmap any) any {
	if (symbolp(ty) && (!(ty == nil))) {
		s := stringDowncase(alStr(ty))
		if ((alLen(s) > 1) &&
			((alAt(s, 0) == 38) || (alAt(s, 0) == 33)) &&
			alHas(ntmap, alSub(s, 1, alLen(s)))) {
			return alSym(alSub(alStr(ty), 1, alLen(alStr(ty))))
		} else {
			return ty
		}
	} else if (pairp(ty) && alTruthy(xalProperListP(ty))) {
		hd := alHead(ty)
		if (symbolp(hd) && (!(hd == nil))) {
			s := stringDowncase(alStr(hd))
			if ((alLen(s) > 1) &&
				((alAt(s, 0) == 38) || (alAt(s, 0) == 33)) &&
				alHas(ntmap, alSub(s, 1, alLen(s)))) {
				return alCons(alSym(alSub(alStr(hd), 1, alLen(alStr(hd)))), xalT21aEraseNtTypes(alTail(ty), ntmap, nil))
			} else {
				return alCons(hd, xalT21aEraseNtTypes(alTail(ty), ntmap, nil))
			}
		} else {
			return ty
		}
	} else {
		return ty
	}
}

// Maps `xal-t21a-erase-nt-type` over a list of type expressions.
// local
func xalT21aEraseNtTypes(xs any, ntmap any, acc any) any {
	if (!pairp(xs)) {
		return reverse(acc)
	} else {
		return xalT21aEraseNtTypes(alTail(xs), ntmap, alCons(xalT21aEraseNtType(alHead(xs), ntmap), acc))
	}
}

// Erases `&N`/`!N` in a `def`/`def-` parameter list.
// local
func xalT21aEraseParams(ps any, ntmap any, acc any) any {
	if (!pairp(ps)) {
		return xalT18cLeanRevTail(acc, ps)
	} else {
		p := alHead(ps)
		return xalT21aEraseParams(
			alTail(ps),
			ntmap,
			alCons(func() any { if (pairp(p) && pairp(alTail(p))) { return alCons(alHead(p), alCons(xalT21aEraseNtType(alHead(alTail(p)), ntmap), alTail(alTail(p)))) }; return p }(), acc),
		)
	}
}

// Erases `&N`/`!N` in a `def`/`def-` return type annotation.
// local
func xalT21aEraseRet(rest any, ntmap any) any {
	if (pairp(rest) &&
		symbolp(alHead(rest)) &&
		alEqual(stringDowncase(alStr(alHead(rest))), "->") &&
		pairp(alTail(rest))) {
		return alCons(alHead(rest), alCons(xalT21aEraseNtType(alHead(alTail(rest)), ntmap), alTail(alTail(rest))))
	} else {
		return rest
	}
}

// Applies `&N`/`!N` erasure to one sibling `def`/`def-` form when newtypes exist in scope.
// local
func xalT21aEraseForm(f any, ntmap any) any {
	if (alLen(ntmap) == 0) {
		return f
	} else if (!(pairp(f) &&
		alTruthy(xalProperListP(f)) &&
		symbolp(alHead(f)) &&
		(!(alHead(f) == nil)) &&
		pairp(alTail(f)))) {
		return f
	} else {
		h := stringDowncase(alStr(alHead(f)))
		if ((alEqual(h, "def") || alEqual(h, "def-") || alEqual(h, "defun") || alEqual(h, "defun-local")) &&
			pairp(alTail(alTail(f)))) {
			return alCons(alHead(f), alCons(alHead(alTail(f)), alCons(xalT21aEraseParams(nth(2, f), ntmap, nil), xalT21aEraseRet(alTail(alTail(alTail(f))), ntmap))))
		} else {
			return f
		}
	}
}

// First pass over a scope collecting and validating every newtype / carrier declaration.
// local
func xalT21aCollectScope(forms any, aliases any, ntmap any, order any) XalRespair {
	if (!pairp(forms)) {
		return alCons(true, []any{ntmap, reverse(order)})
	} else {
		f := alHead(forms)
		if (alTruthy(xalT21aRawHeadP(f, aliases)) || alTruthy(xalT21aCarrierP(f))) {
			return xalLetOk(
				d(xalT21aParseDecl(f))(),
				func() any {
					nlow := stringDowncase(alStr(alAt(d, 0)))
					return xalT21aCollectScope(alTail(forms), aliases, alPut(ntmap, nlow, d), alCons(nlow, order))
				}(),
			)
		} else {
			return xalT21aCollectScope(alTail(forms), aliases, ntmap, order)
		}
	}
}

// Second pass over a scope rewriting each newtype into its canonical carrier `(struct hdr (fld (__xa_ntbase base)))`.
// local
func xalT21aRewriteScope(forms any, aliases any, ntmap any, acc any) XalRespair {
	if (!pairp(forms)) {
		return alCons(true, reverse(acc))
	} else {
		f := alHead(forms)
		if (alTruthy(xalT21aRawHeadP(f, aliases)) || alTruthy(xalT21aCarrierP(f))) {
			return xalLetOk(
				d(xalT21aParseDecl(f))(),
				func() any {
					carrier := []any{alSym("struct"), alAt(d, 2), []any{alAt(d, 4), []any{alSym("__xa_ntbase"), alAt(d, 3)}}}
					return xalT21aRewriteScope(alTail(forms), aliases, ntmap, alCons(carrier, acc))
				}(),
			)
		} else if (pairp(f) &&
			alTruthy(xalProperListP(f)) &&
			alEq(alHead(f), alSym("module")) &&
			pairp(alTail(f))) {
			return xalLetOk(
				(mb2(xalT21aDesugarScope(alTail(alTail(f)), xalT21aMacroAliases(alTail(alTail(f)), aliases))))(),
				xalT21aRewriteScope(
					alTail(forms),
					aliases,
					ntmap,
					alCons(alCons(alSym("module"), alCons(alHead(alTail(f)), mb2)), acc),
				),
			)
		} else if (pairp(f) &&
			alTruthy(xalProperListP(f)) &&
			symbolp(alHead(f)) &&
			alEqual(stringDowncase(alStr(alHead(f))), "__xa_newtype_meta")) {
			return xalT21aRewriteScope(alTail(forms), aliases, ntmap, acc)
		} else {
			return xalT21aRewriteScope(alTail(forms), aliases, ntmap, alCons(xalT21aEraseForm(f, ntmap), acc))
		}
	}
}

// Normalizes all newtype declarations and carriers within one scope (top-level or module body).
// local
func xalT21aDesugarScope(forms any, aliases any) XalRespair {
	return xalLetOk(
		(col(xalT21aCollectScope(forms, aliases, map[any]any{}, nil)))(_cyc(xalT21aCheckCycles(alAt(col, 1), alAt(col, 0)))),
		xalT21aRewriteScope(forms, aliases, alAt(col, 0), nil),
	)
}

// Top-level Wave-T21 Pillar A normalization pass for alien-lean: fast-paths when no newtype or carrier is present.
func xalT21aDesugar(forms any) XalRespair {
	aliases := xalT21aMacroAliases(forms, map[any]any{})
	if (!(alTruthy(xalT21aPresentP(forms, aliases)))) {
		return alCons(true, forms)
	} else {
		return xalT21aDesugarScope(forms, aliases)
	}
}

// Extracts `(vec acc-sym binder preds)` from a refined newtype carrier `(struct Name (fld (__xa_ntbase (Base b p ...))))`.
// local
func xalT21aCollectNtRefsLoop(forms any, amap any, tmap any, acc any) any {
	if (!pairp(forms)) {
		return acc
	} else {
		f := alHead(forms)
		cf := xalT21aCarrierField(f)
		if (cf == nil) {
			return xalT21aCollectNtRefsLoop(alTail(forms), amap, tmap, acc)
		} else {
			hdr := xalParseTypeHeader(alHead(alTail(f)))
			if ((hdr == nil) || (!(alAt(hdr, 1) == nil))) {
				return xalT21aCollectNtRefsLoop(alTail(forms), amap, tmap, acc)
			} else {
				sn := alAt(hdr, 0)
				fld := alHead(cf)
				base := alTail(cf)
				r := xalT12RwFieldType(base, amap, tmap)
				if ((alAt(r, 0) == nil) || (alAt(r, 2) == nil)) {
					return xalT21aCollectNtRefsLoop(alTail(forms), amap, tmap, acc)
				} else {
					accSym := xalStructOpSymGet(sn, fld)
					return xalT21aCollectNtRefsLoop(
						alTail(forms),
						amap,
						tmap,
						alPut(acc, sn, []any{accSym, alAt(r, 2), alAt(r, 3)}),
					)
				}
			}
		}
	}
}

// Attaches the map of refined newtype invariants under `'__xal_t21a_ntrefs` in `amap` for `xal-t12-pass-decls`.
func xalT21aWithNtrefs(forms any, amap any, tmap any) any {
	ntrefs := xalT21aCollectNtRefsLoop(forms, amap, tmap, map[any]any{})
	if (alLen(ntrefs) == 0) {
		return amap
	} else {
		return alPut(amap, alSym("__xal_t21a_ntrefs"), ntrefs)
	}
}

// Rewrites a carrier field type `(__xa_ntbase Base)` via `xal-t12-rw-field-type`, preserving the `__xa_ntbase` wrapper.
func xalT21aRwNtbase(ty any, amap any, tmap any) any {
	r := xalT12RwFieldType(alHead(alTail(ty)), amap, tmap)
	if (alAt(r, 0) == nil) {
		return r
	} else {
		return []any{alSym("ok"), []any{alSym("__xa_ntbase"), alAt(r, 1)}, alAt(r, 2), alAt(r, 3)}
	}
}

// Propagates a refined newtype's invariant onto a struct/ADT field typed `Port` or `(? Port)`.
// Returns `(vec 'ok ty b preds)` when `ty` names a refined newtype in `amap`, or nil otherwise.
func xalT21aFieldNtref(ty any, amap any, b any) any {
	ntrefs := func() any { if (amap == nil) { return nil }; return alMapGetOr(amap, alSym("__xal_t21a_ntrefs"), nil) }()
	if (ntrefs == nil) {
		return nil
	} else if (symbolp(ty) && alHas(ntrefs, ty)) {
		ent := alGet(ntrefs, ty)
		return []any{
			alSym("ok"),
			ty,
			b,
			xalT12SubstList(alAt(ent, 2), alAt(ent, 1), []any{alAt(ent, 0), b}, nil),
		}
	} else if (pairp(ty) &&
		alTruthy(xalProperListP(ty)) &&
		(xalProperListLen(ty) == 2) &&
		symbolp(alHead(ty)) &&
		alEqual(stringDowncase(alStr(alHead(ty))), "?") &&
		symbolp(alHead(alTail(ty))) &&
		alHas(ntrefs, alHead(alTail(ty)))) {
		ent := alGet(ntrefs, alHead(alTail(ty)))
		ps := xalT12SubstList(alAt(ent, 2), alAt(ent, 1), []any{alAt(ent, 0), b}, nil)
		return []any{
			alSym("ok"),
			ty,
			b,
			[]any{[]any{alSym("if"), []any{alSym("null"), b}, true, xalT12Conj(ps)}},
		}
	} else {
		return nil
	}
}

// Parses a 1-field newtype carrier `(struct sn (fld (__xa_ntbase base)))` into an 8-slot `srec` whose slot 7
// marks it as a newtype holding `(cons base nil)` (resolved to `(cons erased-base guard-pred)` once `smap` is built).
func xalT21aParseNtStruct(sn any, raw any, tparams any, eparams any, allParams any) any {
	if (pairp(raw) &&
		(alTail(raw) == nil) &&
		pairp(alHead(raw)) &&
		alTruthy(xalProperListP(alHead(raw))) &&
		(xalProperListLen(alHead(raw)) == 2) &&
		symbolp(alHead(alHead(raw))) &&
		(!(alHead(alHead(raw)) == nil)) &&
		alTruthy(xalT21aNtbaseP(alHead(alTail(alHead(raw)))))) {
		fld := alHead(alHead(raw))
		base := alHead(alTail(alHead(alTail(alHead(raw)))))
		return []any{sn, []any{fld}, []any{base}, true, tparams, eparams, allParams, alCons(base, nil)}
	} else {
		return nil
	}
}

// True when a parsed struct descriptor `srec` represents a Wave-T21 Pillar A newtype.
func xalT21aNtSrecP(srec any) bool {
	return (vecp(srec) && (alLen(srec) >= 8) && (!(alAt(srec, 7) == nil)))
}

// Follows a chain of newtype `srec`s in `smap` to obtain the final erased base type.
// local
func xalT21aErasedBase(ty any, smap any, depth int64) any {
	if (depth <= 0) {
		return ty
	} else if (symbolp(ty) &&
		(!(smap == nil)) &&
		alHas(smap, ty) &&
		alTruthy(xalT21aNtSrecP(alGet(smap, ty)))) {
		return xalT21aErasedBase(alHead(alAt(alGet(smap, ty), 7)), smap, alWrap((depth - 1)))
	} else if (pairp(ty) &&
		alTruthy(xalProperListP(ty)) &&
		symbolp(alHead(ty)) &&
		(!(smap == nil)) &&
		alHas(smap, alHead(ty)) &&
		alTruthy(xalT21aNtSrecP(alGet(smap, alHead(ty))))) {
		sr := alGet(smap, alHead(ty))
		bt := alHead(alAt(sr, 7))
		tps := alAt(sr, 4)
		if (symbolp(bt) && (!(member(bt, tps) == nil))) {
			return alSym("any")
		} else {
			return xalT21aErasedBase(bt, smap, alWrap((depth - 1)))
		}
	} else {
		return ty
	}
}

// Resolves one newtype `srec`'s slot 7 to `(cons erased-base guard-pred-str)` using the full `smap`/`dmap`.
// Uses `xal-aval-union-member-pred` so non-`any` bases (`bool`, `fn`, `struct`, `data`, unknown) never fall back to `true`.
// local
func xalT21aResolveSrec(srec any, smap any, dmap any) any {
	if (!alTruthy(xalT21aNtSrecP(srec))) {
		return srec
	} else {
		tparams := alAt(srec, 4)
		rawB := alHead(alAt(srec, 7))
		eb := func() any { if (symbolp(rawB) && (!(member(rawB, tparams) == nil))) { return alSym("any") }; return xalT21aErasedBase(rawB, smap, 32) }()
		tenvS := []any{smap, dmap, nil, nil, tparams}
		gpStr := xalAvalUnionMemberPred(eb, tenvS)
		return []any{
			alAt(srec, 0),
			alAt(srec, 1),
			alAt(srec, 2),
			alAt(srec, 3),
			alAt(srec, 4),
			alAt(srec, 5),
			alAt(srec, 6),
			alCons(eb, gpStr),
		}
	}
}

// Updates every newtype `srec` in `smap` with its resolved `(erased-base . guard-pred)`.
// local
func xalT21aResolveSmapLoop(ks any, smap0 any, dmap any, acc any) any {
	if (ks == nil) {
		return acc
	} else {
		k := alHead(ks)
		return xalT21aResolveSmapLoop(
			alTail(ks),
			smap0,
			dmap,
			alPut(acc, k, xalT21aResolveSrec(alGet(smap0, k), smap0, dmap)),
		)
	}
}

// Updates every newtype `(cons 'struct srec)` entry in `tdecls` to match the resolved `smap`.
// local
func xalT21aResolveTdeclsLoop(tdecls any, smap any, acc any) any {
	if (tdecls == nil) {
		return reverse(acc)
	} else {
		td := alHead(tdecls)
		return xalT21aResolveTdeclsLoop(
			alTail(tdecls),
			smap,
			alCons(func() any { if (alEq(alHead(td), alSym("struct")) && alTruthy(xalT21aNtSrecP(alTail(td)))) { return alCons(alSym("struct"), alGet(smap, alAt(alTail(td), 0))) }; return td }(), acc),
		)
	}
}

// Resolves all newtype `srec`s in `(values tdecls tenv)` after `xal-collect-parsed-loop`.
func xalT21aResolveTenv(tdecls any, tenv0 any) (any, any) {
	smap0 := alAt(tenv0, 0)
	dmap := alAt(tenv0, 1)
	smap1 := xalT21aResolveSmapLoop(mapKeys(smap0), smap0, dmap, map[any]any{})
	tdecls1 := xalT21aResolveTdeclsLoop(tdecls, smap1, nil)
	tenv1 := []any{smap1, dmap, alAt(tenv0, 2), alAt(tenv0, 3)}
	return tdecls1, tenv1
}

// Returns the erased-base `AVal -> Bool` guard predicate for a newtype `srec` (never `aIsRawStruct`/`aIsBoxedStruct`).
func xalT21aNtGuardPred(srec any) string {
	info := alAt(srec, 7)
	if (pairp(info) && stringp(alTail(info))) {
		return alTail(info)
	} else {
		return "(aIsUnmodelledTag \"unknown\")"
	}
}

// True when internal kind `k` denotes a declared Wave-T21A newtype `(list 'struct Name nil)` in `smap`.
func xalT21aNtKindP(k any, smap any) bool {
	return (pairp(k) &&
		alEq(alHead(k), alSym("struct")) &&
		pairp(alTail(k)) &&
		(!(smap == nil)) &&
		alHas(smap, alHead(alTail(k))) &&
		alTruthy(xalT21aNtSrecP(alGet(smap, alHead(alTail(k))))))
}

// Builds the type environment for translating a refined ADT variant field predicate over a newtype `base`.
func xalT21aRefTenv(base any, smap any, dmap any) any {
	return []any{
		smap,
		dmap,
		nil,
		func() any { if alTruthy(xalT21aNtKindP(base, smap)) { return xalRegStructOps(alGet(smap, alHead(alTail(base))), map[any]any{}) }; return nil }(),
	}
}

// Emits the erased untyped `AVal` helper definitions (`make_<n>`, `<n>_p`, `<n>_<field>`, `<n>_with_<field>`)
// for a newtype `srec`, using guarded identities and the erased base's representation predicate (zero `AVal.rawStruct`).
func xalT21aEmitNtAval(srec any, smap any, dmap any) string {
	sn := alAt(srec, 0)
	fld := alHead(alAt(srec, 1))
	tparams := alAt(srec, 4)
	info := alAt(srec, 7)
	eb := func() any { if pairp(info) { return alHead(info) }; return alHead(alAt(srec, 2)) }()
	tenvS := []any{smap, dmap, nil, nil, tparams}
	mkLname := xalLeanIdent(xalStructOpSymMake(sn))
	pLname := xalLeanIdent(xalStructOpSymPred(sn))
	aLname := xalLeanIdent(xalStructOpSymGet(sn, fld))
	uLname := xalLeanIdent(xalStructOpSymSet(sn, fld))
	fvar := xalLeanVar(fld)
	mkBody := xalAvalWrapValGuard(eb, fvar, fvar, tenvS, nil)
	accBody := xalAvalWrapValGuard(eb, "v", "v", tenvS, nil)
	uInner := xalAvalWrapValGuard(eb, "nv", "nv", tenvS, nil)
	uBody := xalAvalWrapValGuard(eb, "v", uInner, tenvS, nil)
	vParam := func() any { if alEqual(uBody, uInner) { return "(_v : AVal)" }; return "(v : AVal)" }()
	gpred := xalAvalUnionMemberPred(eb, tenvS)
	mkDef := alCat("@[simp] def ", mkLname, " (", fvar, " : AVal) : AVal := ", mkBody, "\n")
	pDef := func() any { if alEqual(gpred, "(fun _ => true)") { return alCat("@[simp] def ", pLname, " (_v : AVal) : AVal := aTrue\n") }; return alCat("@[simp] def ", pLname, " (v : AVal) : AVal := if ", gpred, " v then aTrue else AVal.nil\n") }()
	aDef := alCat("@[simp] def ", aLname, " (v : AVal) : AVal := ", accBody, "\n")
	uDef := alCat("@[simp] def ", uLname, " ", vParam, " (nv : AVal) : AVal := ", uBody, "\n")
	return alCat(mkDef, pDef, aDef, uDef, "\n")
}

// True when `k` is the kind of a non-generic newtype `(struct N nil)` declared in `smap`.
// local
func xalT21aNtMonoKindP(k any, smap any) bool {
	return (alTruthy(xalT21aNtKindP(k, smap)) && pairp(alTail(alTail(k))) && (nth(2, k) == nil))
}

// Peels a newtype chain (`A` over `UserId` over `i64`) down to its erased base: `(cons base-kind field-read-text)`,
// reading one field per link (`((x).val).val`); nil for a non-newtype kind or a chain deeper than `depth`.
// local
func xalT21aNtPeel(k any, s any, smap any, dmap any, depth int64) any {
	if (depth <= 0) {
		return nil
	} else if (!(alTruthy(xalT21aNtMonoKindP(k, smap)))) {
		return nil
	} else {
		sr := alGet(smap, alHead(alTail(k)))
		fk := func() any { if pairp(alAt(sr, 2)) { return xalTypeKind(alHead(alAt(sr, 2)), smap, dmap) }; return nil }()
		s1 := alCat("(", s, ").", xalLeanIdent(alHead(alAt(sr, 1))))
		if (fk == nil) {
			return nil
		} else if alTruthy(xalT21aNtMonoKindP(fk, smap)) {
			return xalT21aNtPeel(fk, s1, smap, dmap, alWrap((depth - 1)))
		} else {
			return alCons(fk, s1)
		}
	}
}

// Erased base kind of the non-generic newtype kind `k` (`'int` for `UserId` over `i64`, also through a chain), or nil.
func xalT21aNtBaseKind(k any, smap any, dmap any) any {
	r := xalT21aNtPeel(k, "x", smap, dmap, 16)
	if (r == nil) {
		return nil
	} else {
		return alHead(r)
	}
}

// True when `op` compares two values of the one newtype kind `k` faithfully: comparing the peeled erased bases is
// equality of the values, which `=` models for an `i64` base and `equal` for an `i64` or `str` base (a `bool` base
// is excluded: an erased `bool` accepts any truthy value, which Lean `Bool` cannot represent).
func xalT21aNtCmpKindP(op any, k any, tenv any) bool {
	bk := xalT21aNtBaseKind(k, xalTenvSmap(tenv), xalTenvDmap(tenv))
	if (bk == nil) {
		return nil
	} else if alEq(op, alSym("=")) {
		return alEq(bk, alSym("int"))
	} else if alEq(op, alSym("equal")) {
		return (alEq(bk, alSym("int")) || alEq(bk, alSym("str")))
	} else {
		return nil
	}
}

// True when the inner kind of a typed `(? N)` is an unrefined non-generic newtype over a symbol-named `i64`, `str`
// or `sym` base, so `Option N` models it exactly (a refined base keeps failing closed).
func xalT21aNtOptInnerP(ik any, smap any) bool {
	return (alTruthy(xalT21aNtKindP(ik, smap)) &&
		pairp(alTail(alTail(ik))) &&
		(nth(2, ik) == nil) &&
		alTruthy(func() any {
			info := alAt(alGet(smap, alHead(alTail(ik))), 7)
			return alAnd(
				pairp(info),
				func() any {
					return alAnd(
						symbolp(alHead(info)),
						func() any {
							return alAnd(
								(!(alHead(info) == nil)),
								func() any {
									return func() any {
										sk := xalScalarKind(alHead(info))
										return (alEq(sk, alSym("int")) || alEq(sk, alSym("str")) || alEq(sk, alSym("sym")))
									}()
								},
							)
						},
					)
				},
			)
		}()))
}

// Newtype name symbol whose `<n>-p` predicate is `hd`, or nil.
func xalT21aPredNt(hd any, smap any) any {
	s := func() any { if (symbolp(hd) && (!(hd == nil))) { return alStr(hd) }; return "" }()
	n := alLen(s)
	if ((n < 3) || (smap == nil) || (!(alEqual(alSub(s, alWrap((n - 2)), n), "-p")))) {
		return nil
	} else {
		nm := alSym(alSub(s, 0, alWrap((n - 2))))
		if (alHas(smap, nm) &&
			alTruthy(xalT21aNtSrecP(alGet(smap, nm))) &&
			alEqual(alStr(xalStructOpSymPred(nm)), s)) {
			return nm
		} else {
			return nil
		}
	}
}

// Typed `(<n>-p e)` with `e` statically of newtype kind `N` (never `(? N)` or a union): the erased representation
// test always holds for a guarded `N`, so the result is `true`, applied to the translated operand so Lean still
// elaborates every obligation inside `e` (a callee's `requires`); any other operand fails closed (nil).
func xalT21aTypedPred(nm any, args any, vt any, tsigs any, tenv any) any {
	if (!(pairp(args) && (alTail(args) == nil))) {
		return nil
	} else {
		r := xalTypedExpr(alHead(args), vt, tsigs, tenv, nil, nil)
		if ((!(r == nil)) &&
			alTruthy(xalT21aNtKindP(alHead(r), xalTenvSmap(tenv))) &&
			pairp(alTail(alTail(alHead(r)))) &&
			(nth(2, alHead(r)) == nil) &&
			alEqual(alStr(alHead(alTail(alHead(r)))), alStr(nm))) {
			return alCons(alSym("bool"), alCat("((fun (_ : ", xalKindLeanType(alHead(r)), ") => true) ", alTail(r), ")"))
		} else {
			return nil
		}
	}
}

// Operand text of a comparison: a newtype-kind operand is read down to its erased base through every chain link
// (`((a).val).val`), so Lean compares base values that `omega` and `simp` see directly; other kinds are unchanged.
func xalT21aNtCmpTerm(k any, s any, tenv any) string {
	r := xalT21aNtPeel(k, s, xalTenvSmap(tenv), xalTenvDmap(tenv), 16)
	if (r == nil) {
		return s
	} else {
		return alTail(r)
	}
}

