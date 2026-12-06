// [Alien pure view (go) | 541 fns, 0 structs | 0 effectful]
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
func alDiv(a, b int64) int64 { q := a / b; if a%b != 0 && (a < 0) != (b < 0) { return q - 1 }; return q } // floored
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
func alVecRef(v any, i int64) any { return alAt(v, i) }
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
func alPut(m any, k, v any) any {
	if mp, ok := m.(map[any]any); ok {
		out := make(map[any]any, len(mp)+1)
		for mk, mv := range mp { out[mk] = mv }
		out[k] = v
		return out
	}
	return m
}
func alDel(m map[any]any, k any) map[any]any {
	out := make(map[any]any, len(m))
	for mk, mv := range m { if mk != k { out[mk] = mv } }
	return out
}

// Caps the monomorphization chain so mutually instantiating constrained generics fail closed instead of
// specializing forever.
func xaTrDepthCap() any {
	return 16
}

// Tests whether a character code is ASCII lowercase or a digit, the bytes a z-encoded component keeps verbatim
// (`z` itself excepted, which `xa-tr-zenc-loop` doubles).
func xaTrMangleOkP(c any) any {
	return (((c >= 97) && (c <= 122)) || ((c >= 48) && (c <= 57)))
}

// Lowercase hex digit of one nibble, the alphabet of the `z<hh>` byte escape.
func xaTrHexDigit(v any) any {
	return alSub("0123456789abcdef", v, (v + 1))
}

// Z-encodes a lowercased component byte by byte: `z` doubles to `zz`, `[a-y0-9]` is kept and any other byte
// becomes `z` plus its two hex digits. Decoding is left to right and unambiguous (a `z` is followed by `z` or by
// a hex digit), and the result never contains `_`, the separator of every generated name.
func xaTrZencLoop(s any, i any, n any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		c := alAt(s, i)
		return xaTrZencLoop(
			s,
			(i + 1),
			n,
			alCat(acc, func() any {
				if alEqual(c, 122) {
					return "zz"
				} else if alTruthy(xaTrMangleOkP(c)) {
					return alSub(s, i, (i + 1))
				} else {
					return alCat("z", alCat(xaTrHexDigit(alDiv(c, 16)), xaTrHexDigit((c - (16 * alDiv(c, 16))))))
				}
			}()),
		)
	}
}

// Lowercases a trait, type or method name and z-encodes it into one component of a generated name.
func xaTrZenc(s any) any {
	low := stringDowncase(s)
	return xaTrZencLoop(low, 0, alLen(low), "")
}

// Value of one lowercase hex digit of a `z<hh>` escape, or -1 for any other byte.
func xaTrHexVal(c any) any {
	if ((c >= 48) && (c <= 57)) {
		return (c - 48)
	} else if ((c >= 97) && (c <= 102)) {
		return (c - 87)
	} else {
		return -1
	}
}

// Decodes one z-encoded component left to right, the inverse of `xa-tr-zenc-loop` (`zz` is `z`, `z<hh>` the byte
// with those hex digits, any other byte itself); nil when the component is not a well-formed encoding.
func xaTrZdecLoop(s any, i any, n any, acc any) any {
	if (i >= n) {
		return acc
	} else if (!(alEqual(alAt(s, i), 122))) {
		return xaTrZdecLoop(s, (i + 1), n, alCat(acc, alSub(s, i, (i + 1))))
	} else if (((i + 1) < n) && alEqual(alAt(s, (i + 1)), 122)) {
		return xaTrZdecLoop(s, (i + 2), n, alCat(acc, "z"))
	} else if ((i + 2) >= n) {
		return nil
	} else {
		hi := xaTrHexVal(alAt(s, (i + 1)))
		lo := xaTrHexVal(alAt(s, (i + 2)))
		if ((hi < 0) || (lo < 0)) {
			return nil
		} else {
			return xaTrZdecLoop(s, (i + 3), n, alCat(acc, bytesByte(((hi * 16) + lo))))
		}
	}
}

// Trait an impl helper `__xat_impl_<trait>_<type>_<method>` implements a method of, decoded from the first component
// (`mz2ford` -> `m/ord`), or nil for any other name: a z-encoded component never contains `_`, so the first `_` after
// the prefix ends it. Module privacy checks a helper reference as this trait (`xa-mod-priv-fail`).
func xaTrHelperTrait(nm any) any {
	if ((alLen(nm) > 11) &&
		alEqual(alAt(nm, 0), 95) &&
		alEqual(alAt(nm, 4), 116) &&
		alEqual(alSub(nm, 0, 11), "__xat_impl_")) {
		e := stringFind(nm, "_", 11)
		if (e < 12) {
			return nil
		} else {
			return xaTrZdecLoop(alSub(nm, 11, e), 0, (e - 11), "")
		}
	} else {
		return nil
	}
}

// Base name of a possibly module-qualified lowercase name: everything after the last `/`, the name itself when
// it carries no module prefix.
func xaTrBaseName(nm any) any {
	sl := xaModLastSlash(nm, 0, -1)
	if (sl < 0) {
		return nm
	} else {
		return alSub(nm, (sl + 1), alLen(nm))
	}
}

// Module a qualified lowercase name belongs to, or nil for an unqualified one.
func xaTrNameMod(nm any) any {
	sl := xaModLastSlash(nm, 0, -1)
	if (sl <= 0) {
		return nil
	} else {
		return alSub(nm, 0, sl)
	}
}

// Tests whether a declared trait or trait-method name is a plain name, or the `mod/name` form module flattening
// gives a declaration written inside `(module ...)`: one `/`, a valid module name before it and a non-empty base
// name after it. User source can spell neither (`xa-mod-rw-mem-name` rejects a `/` in a declared name), so this
// keeps a forged qualified name out of the trait table.
func xaTrQualNameOkP(nm any) any {
	sl := xaModLastSlash(nm, 0, -1)
	if alEqual(alLen(nm), 0) {
		return nil
	} else if (sl < 0) {
		return true
	} else if (alEqual(sl, 0) || alEqual(sl, (alLen(nm) - 1))) {
		return nil
	} else if (stringFind(alSub(nm, 0, sl), "/", 0) >= 0) {
		return nil
	} else {
		return xaModValidNameP(alSub(nm, 0, sl))
	}
}

// Builds the impl helper name `__xat_impl_<trait>_<type>_<method>` of the shared naming contract from an
// already-mangled type component, which is one z-encoded name for a named target and the `_`-joined components
// of the constructor and its arguments for a structured one (`list_i64`).
func xaTrImplNameC(tr any, comp any, m any) any {
	return alCat("__xat_impl_", alCat(xaTrZenc(tr), alCat("_", alCat(comp, alCat("_", xaTrZenc(xaTrBaseName(m)))))))
}

// Builds the impl helper name `__xat_impl_<trait>_<type>_<method>` of the shared naming contract. The method
// component is the trait's own base name: a trait declared inside `(module m ...)` names its methods `m/cmp`
// and an impl written inside another module defines them under its own prefix, while both describe the one
// method `cmp` of the one trait `m/Ord`, whose qualified name already keeps the helper apart from every other
// trait's.
func xaTrImplName(tr any, ty any, m any) any {
	return xaTrImplNameC(tr, xaTrZenc(ty), m)
}

// Name of the template definition one method of a parameterized impl lowers to. The template is an ordinary
// constrained generic over the impl's own type parameters, from which Pass B monomorphizes the
// `__xat_impl_<trait>_<target>_<method>` helper of each concrete target type it is asked for.
func xaTrBimplName(tr any, hcomp any, m any) any {
	return alCat("__xat_bimpl_", alCat(xaTrZenc(tr), alCat("_", alCat(hcomp, alCat("_", xaTrZenc(xaTrBaseName(m)))))))
}

// Tests whether a lowered name is a parameterized impl's method template. Pass B registers one as a
// constrained generic even when the impl constrains none of its type parameters, so an unconstrained blanket
// impl is monomorphized through the same worklist as a constrained one.
func xaTrBimplNameP(nm any) any {
	return ((!(nm == nil)) && (alLen(nm) > 12) && alEqual(alSub(nm, 0, 12), "__xat_bimpl_"))
}

// Appends one `_<component>` per concrete type argument of a monomorphized instance.
func xaTrSpecSfx(comps any, acc any) any {
	if (comps == nil) {
		return acc
	} else {
		return xaTrSpecSfx(alTail(comps), alCat(acc, alCat("_", alHead(comps))))
	}
}

// Builds the specialization name `<fn>__xat_<type>...` of the shared naming contract from the mangled
// components of its concrete type arguments.
func xaTrSpecName(fn any, comps any) any {
	return alCat(stringDowncase(fn), alCat("__xat", xaTrSpecSfx(comps, "")))
}

// Builds the name `<fn>__xat__chk` of a template's abstract check copy. Its empty first type component sets it
// apart from every specialization, whose components are never empty.
func xaTrChkName(fn any) any {
	return alCat(stringDowncase(fn), "__xat__chk")
}

// Primitive types a trait may be implemented for, alongside named struct and ADT types. `int` and `num` are the
// long-form spellings of the numeric builtins: an impl may target either, and a trait method signature or a
// specialization may name either. Each keys as itself, so `int` and `i64` never share one impl.
func xaTrPrimTypeP(s any) any {
	return xaStrIn(s, "i64", "f64", "str", "sym", "bool", "int", "num")
}

// Tests whether a type expression is a `(struct X)` reference, the spelling the alias expander gives a bare struct
// or ADT name inside an alias body.
func xaTrStructRefP(ty any) any {
	return (pairp(ty) &&
		symbolp(alHead(ty)) &&
		(!(alHead(ty) == nil)) &&
		alEqual(stringDowncase(alStr(alHead(ty))), "struct") &&
		pairp(alTail(ty)) &&
		(alTail(alTail(ty)) == nil) &&
		symbolp(alHead(alTail(ty))) &&
		(!(alHead(alTail(ty)) == nil)))
}

// Returns the lowercase name of a named type expression (a `(struct X)` reference names `x`), or nil for compound
// and non-type shapes.
func xaTrTyname(ty any) any {
	if (ty == nil) {
		return nil
	} else if symbolp(ty) {
		return stringDowncase(alStr(ty))
	} else if alTruthy(xaTrStructRefP(ty)) {
		return stringDowncase(alStr(alHead(alTail(ty))))
	} else {
		return nil
	}
}

// Renders a type expression for an error message or for structural type comparison.
func xaTrTyShow(ty any) any {
	if (ty == nil) {
		return "?"
	} else if symbolp(ty) {
		return alStr(ty)
	} else if stringp(ty) {
		return ty
	} else {
		return formatSexp(ty)
	}
}

// Case-insensitive structural key of a type expression, the comparison used by every signature check. A
// `(struct X)` reference left by alias expansion keys as `x`, the type it names.
func xaTrTyKey(ty any) any {
	return stringDowncase(xaTrTyShow(xaTrUnstruct(ty, nil)))
}

// Replaces every `(struct X)` reference inside a type expression with `X` itself, unless `X` is one of the type
// variables `tvs` in scope (there the reference is what keeps the struct apart from the variable).
func xaTrUnstruct(ty any, tvs any) any {
	if (pairp(ty) == nil) {
		return ty
	} else if alTruthy(xaTrStructRefP(ty)) {
		if alTruthy(xaStrInListP(stringDowncase(alStr(alHead(alTail(ty)))), tvs)) {
			return ty
		} else {
			return alHead(alTail(ty))
		}
	} else {
		return xaTrUnstructList(ty, tvs, nil)
	}
}

// Spine walk of `xa-tr-unstruct`, preserving a dotted tail.
func xaTrUnstructList(xs any, tvs any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else if (pairp(xs) == nil) {
		return xaTrRevOnto(acc, xs)
	} else {
		return xaTrUnstructList(alTail(xs), tvs, alCons(xaTrUnstruct(alHead(xs), tvs), acc))
	}
}

// Canonical identity of an impl target type: the lowercase name of a named type, or the structural key of a
// constructor application such as `(list i64)`. It keys the `i:` impl table and the `im:` method table, so a
// concrete impl and the call site that dispatches to it always agree on one spelling for one type.
func xaTrTyIdent(ty any) any {
	nm := xaTrTyname(ty)
	if (!(nm == nil)) {
		return nm
	} else if pairp(ty) {
		return xaTrTyKey(ty)
	} else {
		return nil
	}
}

// Mangled name component of a type expression: a named type gives its own z-encoding, and a constructor
// application joins the z-encoded head and arguments with `_`, so `(list i64)` reads `list_i64` and
// `(pair i64 str)` reads `pair_i64_str`. A `_` separator is the one byte a component may contain that a
// z-encoded name may not, so two types of different nesting could in principle share a component;
// `xa-tr-chk-impl-name-uniq` and `xa-tr-enqueue` compare the canonical owner key and reject that fail-closed,
// which keeps one generated helper from silently answering two targets. nil for a non-type shape.
func xaTrTyComp(ty any) any {
	nm := xaTrTyname(ty)
	if (!(nm == nil)) {
		return xaTrZenc(nm)
	} else if (pairp(ty) &&
		alTruthy(xaProperListP(ty)) &&
		symbolp(alHead(ty)) &&
		(!(alHead(ty) == nil)) &&
		pairp(alTail(ty))) {
		return xaTrTyCompArgs(alTail(ty), xaTrZenc(alStr(alHead(ty))))
	} else {
		return nil
	}
}

// Appends one `_<component>` per type argument of a constructor application, nil when any argument has none.
func xaTrTyCompArgs(xs any, acc any) any {
	if (xs == nil) {
		return acc
	} else if ((pairp(xs) == nil) || (acc == nil)) {
		return nil
	} else {
		return xaTrTyCompArgs(alTail(xs), xaTrTyCompJoin(acc, xaTrTyComp(alHead(xs))))
	}
}

// Joins one more mangled component onto a constructor's, propagating the nil of an unmangleable argument.
func xaTrTyCompJoin(acc any, c any) any {
	if (c == nil) {
		return nil
	} else {
		return alCat(acc, alCat("_", c))
	}
}

// Arity of a built-in impl target constructor, or -1 when the head names no built-in container. These are the
// container types a parameterized or structured impl may target besides the program's own generic types.
func xaTrCtorArity(h any) any {
	if alTruthy(xaStrIn(h, "list", "vec", "pvec", "?")) {
		return 1
	} else if alEqual(h, "pair") {
		return 2
	} else {
		return -1
	}
}

// Diagnostic for a structured impl target whose constructor is applied to the wrong number of arguments.
func xaTrCtorArityErr(h any, n any, tdisp any, tydisp any) any {
	panic(alCat("Impl error: target ", alCat(tydisp, alCat(" of trait ", alCat(tdisp, alCat(" applies ", alCat(h, alCat(" to ", alCat(alStr(n), " type arguments")))))))))
}

// Validates the constructor of a structured impl target: one of the built-in containers at its own arity, or a
// declared generic struct or ADT at its declared arity. A type seeded from a sibling interface publishes no
// arity, so any non-empty one is accepted there and the typechecker reports a wrong one.
func xaTrChkCtor(h any, n any, tdisp any, tydisp any, ctx any) any {
	a := xaTrCtorArity(h)
	hit := xaAvlGet(alCat("tyn:", h), ctx)
	if (a >= 0) {
		if alEqual(a, n) {
			return true
		} else {
			return xaTrCtorArityErr(h, n, tdisp, tydisp)
		}
	} else if (xaSbHasP(alCat("ty:", h), ctx) == nil) {
		panic(alCat("Impl error: unknown target constructor ", alCat(h, alCat(" in ", alCat(tydisp, alCat(" for trait ", tdisp))))))
	} else if ((hit == nil) || alEqual(alTail(hit), n)) {
		return true
	} else {
		return xaTrCtorArityErr(h, n, tdisp, tydisp)
	}
}

// Records the program's type aliases in the trait table when it has any: its own `(type ...)` declarations and the
// `__xa_type_meta` records of the sibling interface `xa-tr-seed-ctx` stashed, with the struct and ADT names they
// may not shadow. Pass A runs before the alias pass, so it expands trait signatures, impl signatures and field
// types with the same tables the alias pass then applies to the rest of the program.
func xaTrAliasEnv(forms any, ctx any) any {
	hit := xaAvlGet(" ?ifm", ctx)
	ifm := func() any { if (hit == nil) { return nil }; return alTail(hit) }()
	if (xaTaHasAliasP(forms, ifm) == nil) {
		return ctx
	} else {
		sdmap := xaTaCollectSdLoop(ifm, xaTaCollectSdLoop(forms, nil))
		tamap := alHead(xaTaCollectAliases(forms, sdmap, xaTaSeedMetas(ifm, sdmap, nil), nil))
		ctx1 := xaAvlPut(" ?ta", alCons(sdmap, tamap), ctx)
		return xaTrExpSeeded(xaAvlKeysStk([]any{ctx1}, nil), ctx1)
	}
}

// Re-reads every trait seeded from a sibling interface through the alias tables, so a sibling's signature written
// against an alias it exports compares like this unit's own (expansion is idempotent on expanded types).
func xaTrExpSeeded(ks any, ctx any) any {
	if (ks == nil) {
		return ctx
	} else {
		k := alHead(ks)
		hit := func() any { if (stringp(k) && (alLen(k) > 2) && alEqual(alSub(k, 0, 2), "t:")) { return xaAvlGet(k, ctx) }; return nil }()
		return xaTrExpSeeded(
			alTail(ks),
			func() any {
				if (hit == nil) {
					return ctx
				} else {
					rec := alTail(hit)
					return xaAvlPut(
						k,
						[]any{nth(0, rec), nth(1, rec), xaTrExpRecs(nth(2, rec), nth(1, rec), ctx, nil)},
						ctx,
					)
				}
			}(),
		)
	}
}

// Expands the type aliases of one type expression the trait passes compare, the type variables `tvs` in scope
// shadowing aliases of the same name, and unwraps the `(struct X)` references expansion writes. The identity
// when the program declares no alias.
func xaTrExpTy(ty any, tvs any, ctx any) any {
	ta := xaAvlGet(" ?ta", ctx)
	if ((ta == nil) || (ty == nil)) {
		return ty
	} else {
		return xaTrUnstruct(
			xaTaRwType(
				ty,
				xaTaTpsetSubmap(tvs, nil),
				alHead(alTail(ta)),
				alTail(alTail(ta)),
				xaTaTypeLim(0),
			),
			tvs,
		)
	}
}

// Expands the declared type of every `(name . type)` parameter pair.
func xaTrExpParams(ps any, tvs any, ctx any, acc any) any {
	if (pairp(ps) == nil) {
		return reverse(acc)
	} else {
		return xaTrExpParams(
			alTail(ps),
			tvs,
			ctx,
			alCons(alCons(alHead(alHead(ps)), xaTrExpTy(alTail(alHead(ps)), tvs, ctx)), acc),
		)
	}
}

// Re-reads a trait's method signatures after alias expansion (the trait parameter shadowing any alias of the same
// name), so call sites, impl checks and interface metadata all see the types the alias pass gives the program: a
// `(k Num)` parameter under `(type Num i64)` then accepts an `i64` argument as an ordinary function does. A
// defaulted method keeps its body in the eighth slot untouched: only its signature is expanded.
func xaTrExpRecs(recs any, tp any, ctx any, acc any) any {
	if (xaAvlGet(" ?ta", ctx) == nil) {
		return recs
	} else if (recs == nil) {
		return reverse(acc)
	} else {
		r := alHead(recs)
		return xaTrExpRecs(
			alTail(recs),
			tp,
			ctx,
			alCons([]any{
				nth(0, r),
				nth(1, r),
				xaTrExpParams(nth(2, r), []any{tp}, ctx, nil),
				xaTrExpTy(nth(3, r), []any{tp}, ctx),
				nth(4, r),
				nth(5, r),
				xaNthSafe(6, r),
				xaNthSafe(7, r),
			}, acc),
		)
	}
}

// Lowercase names of the type parameters of a struct or ADT header `(Name a ...)`, nil for a plain name.
func xaTrHdrTvs(hdr any, acc any) any {
	if (pairp(hdr) == nil) {
		return reverse(acc)
	} else if (symbolp(alHead(hdr)) && (!(alHead(hdr) == nil))) {
		return xaTrHdrTvs(alTail(hdr), alCons(stringDowncase(alStr(alHead(hdr))), acc))
	} else {
		return xaTrHdrTvs(alTail(hdr), acc)
	}
}

// Tests whether any `!`-prefixed uniqueness or effect token appears inside a type expression.
func xaTrHasBangLoop(stk any) any {
	if (stk == nil) {
		return nil
	} else {
		x := alHead(stk)
		rem := alTail(stk)
		if (x == nil) {
			return xaTrHasBangLoop(rem)
		} else if symbolp(x) {
			if alTruthy(xaSymBangP(x)) {
				return true
			} else {
				return xaTrHasBangLoop(rem)
			}
		} else if pairp(x) {
			return xaTrHasBangLoop(alCons(alHead(x), alCons(alTail(x), rem)))
		} else {
			return xaTrHasBangLoop(rem)
		}
	}
}

// Entry point of the `!unique` / `!effect` ban inside trait method parameter and return types.
func xaTrHasBangP(x any) any {
	return xaTrHasBangLoop([]any{x})
}

// Substitutes one type-parameter name with a concrete type inside a declared type expression.
func xaTrSubstTp(ty any, tp any, tysym any) any {
	if (ty == nil) {
		return ty
	} else if symbolp(ty) {
		if alEqual(stringDowncase(alStr(ty)), tp) {
			return tysym
		} else {
			return ty
		}
	} else if pairp(ty) {
		return alCons(xaTrSubstTp1(alHead(ty), tp, tysym), xaTrSubstTp1(alTail(ty), tp, tysym))
	} else {
		return ty
	}
}

// Indirection keeping `xa-tr-subst-tp` free of non-tail direct self-recursion.
func xaTrSubstTp1(ty any, tp any, tysym any) any {
	return xaTrSubstTp(ty, tp, tysym)
}

// Substitutes a whole type-parameter environment inside a declared type expression.
func xaTrSubstEnv(ty any, tyenv any) any {
	if (ty == nil) {
		return ty
	} else if symbolp(ty) {
		hit := xaAvlGet(stringDowncase(alStr(ty)), tyenv)
		if (hit == nil) {
			return ty
		} else {
			return alTail(hit)
		}
	} else if pairp(ty) {
		return alCons(xaTrSubstOne(alHead(ty), tyenv), xaTrSubstOne(alTail(ty), tyenv))
	} else {
		return ty
	}
}

// Indirection keeping `xa-tr-subst-env` free of non-tail direct self-recursion.
func xaTrSubstOne(ty any, tyenv any) any {
	return xaTrSubstEnv(ty, tyenv)
}

// Flattens a `(!io !fs)` capability list into lowercase names for order-insensitive comparison.
func xaTrNormEffsLoop(xs any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else if pairp(xs) {
		return xaTrNormEffsLoop(alTail(xs), alCons(stringDowncase(alStr(alHead(xs))), acc))
	} else {
		return reverse(acc)
	}
}

// Normalizes the optional effect clause of a trait or impl method into a comparable name list.
func xaTrNormEffs(has any, raw any) any {
	if (has == nil) {
		return nil
	} else if symbolp(raw) {
		return []any{stringDowncase(alStr(raw))}
	} else {
		return xaTrNormEffsLoop(raw, nil)
	}
}

// Tests membership of one effect name inside a normalized clause.
func xaTrEffMemberP(e any, xs any) any {
	if (xs == nil) {
		return nil
	} else if alEqual(e, alHead(xs)) {
		return true
	} else {
		return xaTrEffMemberP(e, alTail(xs))
	}
}

// Tests that every effect of the first clause appears in the second.
func xaTrEffSubsetP(as any, bs any) any {
	if (as == nil) {
		return true
	} else if alTruthy(xaTrEffMemberP(alHead(as), bs)) {
		return xaTrEffSubsetP(alTail(as), bs)
	} else {
		return nil
	}
}

// Compares two effect clauses as sets so declaration order never changes acceptance.
func xaTrEffSameP(as any, bs any) any {
	return alAnd(xaTrEffSubsetP(as, bs), func() any { return xaTrEffSubsetP(bs, as) })
}

// Validates one typed trait method parameter, returning `(name . type)`. A parameter may not be named `result`,
// the name a contract gives the return value: carried onto an impl, an `ensures` clause would read the argument.
func xaTrParseParam(p any, mdisp any, tdisp any) any {
	if (pairp(p) &&
		alTruthy(xaProperListP(p)) &&
		symbolp(alHead(p)) &&
		pairp(alTail(p)) &&
		(alTail(alTail(p)) == nil)) {
		if alEqual(stringDowncase(alStr(alHead(p))), "result") {
			panic(alCat("Trait error: method ", alCat(mdisp, alCat(" of trait ", alCat(tdisp, " may not name a parameter result (result names the return value in contracts)")))))
		} else {
			return alCons(stringDowncase(alStr(alHead(p))), nth(1, p))
		}
	} else {
		panic(alCat("Trait error: method ", alCat(mdisp, alCat(" of trait ", alCat(tdisp, " requires typed parameters ((x a) ...)")))))
	}
}

// Tests whether a parameter list binds the name `result`.
func xaTrParamsBindResultP(ps any) any {
	if (pairp(ps) == nil) {
		return nil
	} else if (symbolp(alHead(ps)) && alEqual(stringDowncase(alStr(alHead(ps))), "result")) {
		return true
	} else if (pairp(alHead(ps)) &&
		symbolp(alHead(alHead(ps))) &&
		alEqual(stringDowncase(alStr(alHead(alHead(ps)))), "result")) {
		return true
	} else {
		return xaTrParamsBindResultP(alTail(ps))
	}
}

// Collects and validates the typed parameter list of one trait method.
func xaTrParseParams(ps any, mdisp any, tdisp any, seen any, acc any) any {
	if (ps == nil) {
		return reverse(acc)
	} else if (pairp(ps) == nil) {
		panic(alCat("Trait error: method ", alCat(mdisp, alCat(" of trait ", alCat(tdisp, " has a malformed parameter list")))))
	} else {
		pr := xaTrParseParam(alHead(ps), mdisp, tdisp)
		_dup := func() any { if alTruthy(xaSbHasP(alHead(pr), seen)) { return func() any { panic(alCat("Trait error: duplicate parameter ", alCat(alHead(pr), alCat(" in method ", alCat(mdisp, alCat(" of trait ", tdisp)))))) }() }; return true }()
		return xaTrParseParams(alTail(ps), mdisp, tdisp, xaAvlPut(alHead(pr), true, seen), alCons(pr, acc))
	}
}

// Index of the first parameter declared with the trait's own type parameter: the dispatch position.
func xaTrDispIdx(ps any, tp any, i any) any {
	if (ps == nil) {
		return -1
	} else if alEqual(xaTrTyname(alTail(alHead(ps))), tp) {
		return i
	} else {
		return xaTrDispIdx(alTail(ps), tp, (i + 1))
	}
}

// Tests whether a lowercase name belongs to the language itself: a runtime builtin, a special form or definition
// keyword, a builtin type, a public embedded-stdlib helper, or a contract or declaration keyword. Calls resolve
// by head name, so a trait method so named would redirect every ordinary call of the builtin (in this unit and in
// every sibling seeded with the trait) to an impl of the trait author's choosing.
func xaTrBuiltinNameP(nm any) any {
	return alOr(
		(!(xaBuiltinInfo(nm) == nil)),
		func() any {
			return alOr(
				xaMacThreadBadHeadP(nm),
				func() any {
					return alOr(
						xaChkShapeSpecialP(nm),
						func() any {
							return alOr(
								xaBuiltinTypeNameP(nm),
								func() any {
									return alOr(
										xaPubStdNameP(nm),
										func() any {
											return xaStrIn(
												nm,
												"t",
												"nil",
												"result",
												"requires",
												"ensures",
												"decreases",
												"trait",
												"impl",
												"type",
												"extern-c",
												"export-c",
												"law",
												"bidi-law",
												"verify-theorem",
												"->",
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

// Tests whether a datum is a capability clause: a `!cap` symbol or a list headed by one.
func xaTrCapSpecP(x any) any {
	return alOr(
		xaSymBangP(x),
		func() any {
			return alAnd(pairp(x), func() any { return xaSymBangP(alHead(x)) })
		},
	)
}

// Validates the contract clauses that may follow a trait method's return type and effect clause: each must be a
// `(requires e)`, `(ensures e)` or `(decreases e ...)` form; anything else is a malformed effect clause.
func xaTrChkContracts(cs any, mdisp any, tdisp any) any {
	if (cs == nil) {
		return true
	} else if (pairp(cs) &&
		pairp(alHead(cs)) &&
		alTruthy(xaProperListP(alHead(cs))) &&
		symbolp(alHead(alHead(cs))) &&
		pairp(alTail(alHead(cs))) &&
		alTruthy(xaStrIn(stringDowncase(alStr(alHead(alHead(cs)))), "requires", "ensures", "decreases"))) {
		return xaTrChkContracts(alTail(cs), mdisp, tdisp)
	} else {
		panic(alCat("Trait error: method ", alCat(mdisp, alCat(" of trait ", alCat(tdisp, " has a malformed effect clause")))))
	}
}

// Validates one trait method form `(m ((x a) ...) -> R [!eff] [(requires ...) (ensures ...) ...])` into
// `(mlow mdisp params ret effs dispatch-index contracts)`. The method name may not contain `/`, take a reserved
// `__xat_` name, or name a builtin, so a trait can never capture a module helper or a builtin call.
func xaTrParseMethod(m any, tdisp any, tp any) any {
	_sh := func() any {
		if (pairp(m) &&
			alTruthy(xaProperListP(m)) &&
			symbolp(alHead(m)) &&
			(!(alHead(m) == nil)) &&
			pairp(alTail(m))) {
			return true
		} else {
			panic(alCat("Trait error: malformed method in trait ", tdisp))
		}
	}()
	mdisp := alStr(alHead(m))
	mlow := stringDowncase(mdisp)
	_nm := func() any {
		if (alEqual(alLen(mdisp), 0) || (xaTrQualNameOkP(mlow) == nil) || alTruthy(xaSymBangP(alHead(m)))) {
			panic(alCat("Trait error: invalid method name ", alCat(mdisp, alCat(" in trait ", tdisp))))
		} else if alTruthy(xaTrReservedNameP(mlow)) {
			panic(alCat("Trait error: forbidden internal compiler name ", alCat(mlow, ": the __xat_ prefix is reserved for trait lowering")))
		} else if alTruthy(xaTrBuiltinNameP(xaTrBaseName(mlow))) {
			panic(alCat("Trait error: method ", alCat(mdisp, alCat(" of trait ", alCat(tdisp, " may not take the name of a builtin, special form or keyword")))))
		} else {
			return true
		}
	}()
	ps := nth(1, m)
	rest := alTail(alTail(m))
	_ret := func() any {
		if (pairp(rest) &&
			symbolp(alHead(rest)) &&
			alEqual(alStr(alHead(rest)), "->") &&
			pairp(alTail(rest))) {
			return true
		} else {
			panic(alCat("Trait error: method ", alCat(mdisp, alCat(" of trait ", alCat(tdisp, " must declare a return type")))))
		}
	}()
	ret := nth(1, rest)
	tail := alTail(alTail(rest))
	has := alAnd(pairp(tail), func() any { return xaTrCapSpecP(alHead(tail)) })
	ctrs := func() any { if alTruthy(has) { return alTail(tail) }; return tail }()
	_eok := xaTrChkContracts(ctrs, mdisp, tdisp)
	effs := xaTrNormEffs(has, func() any { if alTruthy(has) { return alHead(tail) }; return nil }())
	_bang := func() any { if (alTruthy(xaTrHasBangP(ps)) || alTruthy(xaTrHasBangP(ret))) { return func() any { panic(alCat("Trait error: uniqueness annotation ! is not supported in the signature of method ", alCat(mdisp, alCat(" of trait ", tdisp)))) }() }; return true }()
	params := xaTrParseParams(ps, mdisp, tdisp, nil, nil)
	idx := xaTrDispIdx(params, tp, 0)
	_idx := func() any { if (idx < 0) { return func() any { panic(alCat("Trait error: method ", alCat(mdisp, alCat(" of trait ", alCat(tdisp, alCat(" must take a parameter of type ", tp)))))) }() }; return true }()
	return []any{mlow, mdisp, params, ret, effs, idx, ctrs}
}

// Tests whether a trait body entry is a default method definition rather than a body-less method header. The
// head is matched by base name: module flattening qualifies the method name (`m/le`) and leaves the `def`
// keyword bare, but a lowered form carrying an older qualified head (`m/def`) still reads as a default.
func xaTrDmethodP(m any) any {
	return alAnd(
		pairp(m),
		func() any {
			return alAnd(
				xaProperListP(m),
				func() any {
					return alAnd(
						symbolp(alHead(m)),
						func() any {
							return alAnd(
								(!(alHead(m) == nil)),
								func() any {
									return alAnd(
										xaStrIn(xaTrBaseName(stringDowncase(alStr(alHead(m)))), "def", "defun"),
										func() any {
											return (pairp(alTail(m)) && symbolp(nth(1, m)) && (!(nth(1, m) == nil)) && pairp(alTail(alTail(m))))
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

// Splits the leading `requires` / `ensures` / `decreases` clauses off a default method body, returning
// `(contract-clauses . remaining-body)`.
func xaTrSplitCtrs(body any, acc any) any {
	if (pairp(body) &&
		pairp(alHead(body)) &&
		symbolp(alHead(alHead(body))) &&
		(!(alHead(alHead(body)) == nil)) &&
		alTruthy(xaStrIn(stringDowncase(alStr(alHead(alHead(body)))), "requires", "ensures", "decreases"))) {
		return xaTrSplitCtrs(alTail(body), alCons(alHead(body), acc))
	} else {
		return alCons(reverse(acc), body)
	}
}

// Validates one default method `(def m ((x a) ...) -> R [!eff] [contracts] body ...)` written inside a trait.
// Its signature is rebuilt into the body-less header shape and validated by `xa-tr-parse-method`, so a default
// is held to the same rules as a required method (declared return type, typed parameters, no `!unique`, a
// parameter at the trait's own type parameter). The record's eighth slot keeps the body, which an impl that
// omits the method inherits at its own target type.
func xaTrParseDmethod(m any, tdisp any, tp any) any {
	mdisp := alStr(nth(1, m))
	sig := xaSplitDefunSig(alTail(alTail(alTail(m))))
	_r := func() any { if alTruthy(nth(0, sig)) { return true }; return func() any { panic(alCat("Trait error: default method ", alCat(mdisp, alCat(" of trait ", alCat(tdisp, " must declare a return type"))))) }() }()
	sp := xaTrSplitCtrs(nth(4, sig), nil)
	body := alTail(sp)
	_b := func() any { if pairp(body) { return true }; return func() any { panic(alCat("Trait error: default method ", alCat(mdisp, alCat(" of trait ", alCat(tdisp, " has no body"))))) }() }()
	hdr := xaAppendFast(
		[]any{nth(1, m), nth(2, m), alSym("->"), nth(1, sig)},
		xaAppendFast(
			func() any { if alTruthy(nth(2, sig)) { return []any{nth(3, sig)} }; return nil }(),
			alHead(sp),
		),
	)
	return xaAppendFast(xaTrParseMethod(hdr, tdisp, tp), []any{body})
}

// Validates every method of one trait, rejecting duplicates and collisions with other traits in scope. A
// `(def m ...)` entry declares a default method, a bare `(m ((x a) ...) -> R)` entry a required one.
// True for the two definition heads a `(trait ...)` body may use to introduce a default method. A trait method
// is always a member of the trait, so the private `def-` and `defun-local` heads are not among them. Module
// flattening, the interface scanner, the CLI scanners, the self-test audit and Stage-0 all answer this same
// question, so none of them ever reads an entry as a default method that Pass A then rejects.
func xaTrTraitDefHeadP(hn any) any {
	return xaStrIn(xaTrBaseName(hn), "def", "defun")
}

// Rejects a `def-` or `defun-local` entry in a trait body by name, instead of letting it fall through to the
// bare-signature parser and be reported as a method called `def-`.
func xaTrChkTraitEntry(m any, tdisp any) any {
	if (pairp(m) &&
		symbolp(alHead(m)) &&
		(!(alHead(m) == nil)) &&
		alTruthy(xaStrIn(xaTrBaseName(stringDowncase(alStr(alHead(m)))), "def-", "defun-local"))) {
		panic(alCat("Trait error: trait ", alCat(tdisp, alCat(" may not declare a private ", alCat(alStr(alHead(m)), " method; every method of a trait is a member of it, so a default method is written (def ...)")))))
	} else {
		return true
	}
}

func xaTrParseMethods(ms any, tdisp any, tp any, ctx any, seen any, acc any) any {
	if (ms == nil) {
		return reverse(acc)
	} else if (pairp(ms) == nil) {
		panic(alCat("Trait error: malformed trait ", tdisp))
	} else {
		_pv := xaTrChkTraitEntry(alHead(ms), tdisp)
		rec := func() any { if alTruthy(xaTrDmethodP(alHead(ms))) { return xaTrParseDmethod(alHead(ms), tdisp, tp) }; return xaTrParseMethod(alHead(ms), tdisp, tp) }()
		mlow := nth(0, rec)
		_dup := func() any { if alTruthy(xaSbHasP(mlow, seen)) { return func() any { panic(alCat("Trait error: duplicate method ", alCat(nth(1, rec), alCat(" in trait ", tdisp)))) }() }; return true }()
		hit := xaAvlGet(alCat("m:", mlow), ctx)
		_col := func() any { if (hit == nil) { return true }; return func() any { panic(alCat("Trait error: method ", alCat(nth(1, rec), alCat(" of trait ", alCat(tdisp, alCat(" collides with trait ", alTail(hit))))))) }() }()
		return xaTrParseMethods(alTail(ms), tdisp, tp, ctx, xaAvlPut(mlow, true, seen), alCons(rec, acc))
	}
}

// Registers each method of a trait in the global method-to-trait index.
func xaTrAddMethods(recs any, tlow any, ctx any) any {
	if (recs == nil) {
		return ctx
	} else {
		return xaTrAddMethods(alTail(recs), tlow, xaAvlPut(alCat("m:", nth(0, alHead(recs))), tlow, ctx))
	}
}

// Fails closed when a trait method is not owned by the trait's own module: module flattening qualifies every
// method of a trait declared inside `(module m ...)` with that module, so a record naming another module (or a
// qualified method on an unqualified trait) could only come from a forged lowered form. A default method is
// the one exception: module flattening puts the module prefix on the `def` keyword that heads its entry
// rather than on the method name, so its name arrives unqualified and stays a plain global call name.
func xaTrChkMethodMods(recs any, tmod any, tdisp any) any {
	if (recs == nil) {
		return true
	} else if alEqual(xaTrNameMod(nth(0, alHead(recs))), tmod) {
		return xaTrChkMethodMods(alTail(recs), tmod, tdisp)
	} else if ((!(xaNthSafe(7, alHead(recs)) == nil)) && (xaTrNameMod(nth(0, alHead(recs))) == nil)) {
		return xaTrChkMethodMods(alTail(recs), tmod, tdisp)
	} else {
		panic(alCat("Trait error: method ", alCat(nth(1, alHead(recs)), alCat(" of trait ", alCat(tdisp, " is not owned by the module declaring the trait")))))
	}
}

// Bound on the supertrait closure walk, so a forged or future cyclic trait table stops instead of looping.
func xaTrSuperCap() any {
	return 256
}

// Tests whether a trait body entry is the `:super` keyword introducing the supertrait clause.
func xaTrSuperKwP(x any) any {
	return (symbolp(x) && (!(x == nil)) && alEqual(stringDowncase(alStr(x)), ":super"))
}

// Splits an optional `:super <spec>` clause off a trait body, returning `(spec-entries . remaining-methods)`.
// A single supertrait may be written `(Eq a)` and several `((Eq a) (Show a))`; the two are told apart by
// whether the first element of the spec is the trait name or a nested clause.
func xaTrSplitSuper(xs any, disp any) any {
	if (alAnd(pairp(xs), func() any { return xaTrSuperKwP(alHead(xs)) }) == nil) {
		return alCons(nil, xs)
	} else {
		_p := func() any { if pairp(alTail(xs)) { return true }; return func() any { panic(alCat("Trait error: trait ", alCat(disp, " declares :super with no supertrait"))) }() }()
		spec := nth(1, xs)
		_s := func() any { if (pairp(spec) && alTruthy(xaProperListP(spec))) { return true }; return func() any { panic(alCat("Trait error: trait ", alCat(disp, " has a malformed :super clause"))) }() }()
		entries := func() any { if symbolp(alHead(spec)) { return []any{spec} }; return spec }()
		return alCons(entries, alTail(alTail(xs)))
	}
}

// Validates one `(Super a)` entry of a `:super` clause into the supertrait's lowercase name: the name must be
// a trait already declared (a module-qualified `m/Eq` included) and must be applied to the declaring trait's
// own type parameter, so a supertrait can never constrain an unrelated type.
func xaTrSuperName(e any, disp any, tp any, low any, ctx any) any {
	_sh := func() any {
		if (pairp(e) &&
			alTruthy(xaProperListP(e)) &&
			symbolp(alHead(e)) &&
			(!(alHead(e) == nil)) &&
			pairp(alTail(e)) &&
			(alTail(alTail(e)) == nil) &&
			symbolp(nth(1, e)) &&
			(!(nth(1, e) == nil))) {
			return true
		} else {
			panic(alCat("Trait error: trait ", alCat(disp, " has a malformed :super clause")))
		}
	}()
	sdisp := alStr(alHead(e))
	slow := stringDowncase(sdisp)
	_tv := func() any { if alEqual(stringDowncase(alStr(nth(1, e))), tp) { return true }; return func() any { panic(alCat("Trait error: supertrait ", alCat(sdisp, alCat(" of trait ", alCat(disp, alCat(" must be applied to the type parameter ", tp)))))) }() }()
	_self := func() any { if alEqual(slow, low) { return func() any { panic(alCat("Trait error: trait ", alCat(disp, " is its own supertrait"))) }() }; return true }()
	_k := func() any { if alTruthy(xaSbHasP(alCat("t:", slow), ctx)) { return true }; return func() any { panic(alCat("Trait error: unknown supertrait ", alCat(sdisp, alCat(" of trait ", disp)))) }() }()
	_cy := func() any { if alTruthy(xaTrEffMemberP(low, xaTrAllSupers(slow, ctx))) { return func() any { panic(alCat("Trait error: supertrait cycle between ", alCat(disp, alCat(" and ", sdisp)))) }() }; return true }()
	return slow
}

// Validates every entry of a `:super` clause, dropping a repeated supertrait.
func xaTrSuperNames(es any, disp any, tp any, low any, ctx any, acc any) any {
	if (pairp(es) == nil) {
		return reverse(acc)
	} else {
		s := xaTrSuperName(alHead(es), disp, tp, low, ctx)
		return xaTrSuperNames(
			alTail(es),
			disp,
			tp,
			low,
			ctx,
			func() any { if alTruthy(xaTrEffMemberP(s, acc)) { return acc }; return alCons(s, acc) }(),
		)
	}
}

// Direct supertraits recorded for one trait, nil for a trait with none and for one seeded from a sibling
// interface (the XIF1 metadata carries no supertrait slot, so a seeded trait is read as having none).
func xaTrSupersOf(tlow any, ctx any) any {
	h := xaAvlGet(alCat("t:", tlow), ctx)
	if (h == nil) {
		return nil
	} else {
		return xaNthSafe(3, alTail(h))
	}
}

// Breadth-first supertrait closure of a work list, each trait visited once and the walk bounded.
func xaTrSuperClose(work any, ctx any, seen any, acc any, n any) any {
	if ((pairp(work) == nil) || (n > xaTrSuperCap())) {
		return reverse(acc)
	} else if alTruthy(xaSbHasP(alHead(work), seen)) {
		return xaTrSuperClose(alTail(work), ctx, seen, acc, (n + 1))
	} else {
		return xaTrSuperClose(
			xaAppendFast(alTail(work), xaTrSupersOf(alHead(work), ctx)),
			ctx,
			xaAvlPut(alHead(work), true, seen),
			alCons(alHead(work), acc),
			(n + 1),
		)
	}
}

// Every supertrait of one trait, transitively and without the trait itself: the constraints a `(a Ord)` bound
// implies and the impls an `(impl (Ord T) ...)` must find for `T`.
func xaTrAllSupers(tlow any, ctx any) any {
	return xaTrSuperClose(xaTrSupersOf(tlow, ctx), ctx, xaAvlPut(tlow, true, nil), nil, 0)
}

// Display name of a declared trait, falling back to its lowercase name for one seeded without a record.
func xaTrTraitDisp(tlow any, ctx any) any {
	h := xaAvlGet(alCat("t:", tlow), ctx)
	if (h == nil) {
		return tlow
	} else {
		return nth(0, alTail(h))
	}
}

// Validates one `(trait (Name a) [:super ...] (method ...) ...)` declaration into the shared trait table.
func xaTrAddTrait(f any, ctx any) any {
	hdr := func() any { if pairp(alTail(f)) { return nth(1, f) }; return nil }()
	_sh := func() any {
		if (alTruthy(xaProperListP(f)) &&
			pairp(hdr) &&
			alTruthy(xaProperListP(hdr)) &&
			symbolp(alHead(hdr))) {
			return true
		} else {
			panic("Trait error: expected (trait (Name a) (method ((x a) ...) -> R) ...)")
		}
	}()
	disp := alStr(alHead(hdr))
	low := stringDowncase(disp)
	tps := alTail(hdr)
	_np := func() any { if (pairp(tps) && (alTail(tps) == nil) && symbolp(alHead(tps))) { return true }; return func() any { panic(alCat("Trait error: trait ", alCat(disp, " expects exactly 1 type parameter"))) }() }()
	_eff := func() any { if alTruthy(xaSymBangP(alHead(tps))) { return func() any { panic(alCat("Trait error: effect parameters are not supported in the header of trait ", disp)) }() }; return true }()
	tpraw := alStr(alHead(tps))
	tp := stringDowncase(tpraw)
	_tpok := func() any { if (alTruthy(xaPrimTypeNameP(tp)) || (stringFind(tpraw, "/", 0) >= 0)) { return func() any { panic(alCat("Trait error: invalid type parameter ", alCat(tpraw, alCat(" in trait ", disp)))) }() }; return true }()
	_nmok := func() any { if (alTruthy(xaBuiltinTypeNameP(xaTrBaseName(low))) || (xaTrQualNameOkP(low) == nil)) { return func() any { panic(alCat("Trait error: invalid trait name ", disp)) }() }; return true }()
	_dup := func() any { if alTruthy(xaSbHasP(alCat("t:", low), ctx)) { return func() any { panic(alCat("Trait error: duplicate trait ", disp)) }() }; return true }()
	sp := xaTrSplitSuper(alTail(alTail(f)), disp)
	supers := xaTrSuperNames(alHead(sp), disp, tp, low, ctx, nil)
	ms := alTail(sp)
	_m0 := func() any { if pairp(ms) { return true }; return func() any { panic(alCat("Trait error: trait ", alCat(disp, " declares no methods"))) }() }()
	recs := xaTrExpRecs(xaTrParseMethods(ms, disp, tp, ctx, nil, nil), tp, ctx, nil)
	_mm := xaTrChkMethodMods(recs, xaTrNameMod(low), disp)
	ctx1 := xaAvlPut(alCat("t:", low), []any{disp, tp, recs, supers}, ctx)
	return xaTrAddMethods(recs, low, ctx1)
}

// Records a struct or variant field accessor so monomorphization can infer the type it reads back (after alias
// expansion, the owner's type parameters `tvs` shadowing aliases of the same name).
func xaTrAddFields(owner any, fields any, tvs any, ctx any) any {
	if (pairp(fields) == nil) {
		return ctx
	} else {
		fl := alHead(fields)
		fname := func() any {
			if symbolp(fl) {
				return stringDowncase(alStr(fl))
			} else if (pairp(fl) && symbolp(alHead(fl))) {
				return stringDowncase(alStr(alHead(fl)))
			} else {
				return nil
			}
		}()
		fty := func() any { if (pairp(fl) && pairp(alTail(fl))) { return xaTrExpTy(nth(1, fl), tvs, ctx) }; return nil }()
		ctx1 := func() any { if (fname == nil) { return ctx }; return xaAvlPut(alCat("acc:", alCat(owner, alCat("-", fname))), fty, ctx) }()
		return xaTrAddFields(owner, alTail(fields), tvs, ctx1)
	}
}

// Records every ADT variant constructor and its accessors under the owning data type.
func xaTrAddVariants(tlow any, vars any, tvs any, ctx any) any {
	if (pairp(vars) == nil) {
		return ctx
	} else {
		v := alHead(vars)
		vlow := func() any {
			if symbolp(v) {
				return stringDowncase(alStr(v))
			} else if (pairp(v) && symbolp(alHead(v))) {
				return stringDowncase(alStr(alHead(v)))
			} else {
				return nil
			}
		}()
		ctx1 := func() any { if (vlow == nil) { return ctx }; return xaAvlPut(alCat("var:", vlow), tlow, ctx) }()
		ctx2 := func() any { if (alTruthy(vlow) && pairp(v)) { return xaTrAddFields(vlow, alTail(v), tvs, ctx1) }; return ctx1 }()
		return xaTrAddVariants(tlow, alTail(vars), tvs, ctx2)
	}
}

// Display name of a user type header, or nil when the header is malformed.
func xaTrHdrDisp(hdr any) any {
	if (hdr == nil) {
		return nil
	} else if symbolp(hdr) {
		return alStr(hdr)
	} else if (pairp(hdr) && symbolp(alHead(hdr))) {
		return alStr(alHead(hdr))
	} else {
		return nil
	}
}

// Collects every user type name, constructor and accessor a trait impl or type inference may name.
func xaTrCollectTypes(forms any, ctx any) any {
	if (forms == nil) {
		return ctx
	} else {
		f := alHead(forms)
		if (pairp(f) && symbolp(alHead(f)) && pairp(alTail(f))) {
			hn := stringDowncase(alStr(alHead(f)))
			disp := xaTrHdrDisp(nth(1, f))
			if (alTruthy(disp) && (alEqual(hn, "struct") || alEqual(hn, "defstruct"))) {
				low := stringDowncase(disp)
				tvs := xaTrHdrTvs(func() any { if pairp(nth(1, f)) { return alTail(nth(1, f)) }; return nil }(), nil)
				c1 := xaAvlPut(alCat("ty:", low), disp, ctx)
				c2 := xaAvlPut(alCat("tyn:", low), xaListLen(tvs), xaAvlPut(alCat("mk:make-", low), low, c1))
				return xaTrCollectTypes(alTail(forms), xaTrAddFields(low, alTail(alTail(f)), tvs, c2))
			} else if (alTruthy(disp) && alEqual(hn, "data")) {
				low := stringDowncase(disp)
				tvs := xaTrHdrTvs(func() any { if pairp(nth(1, f)) { return alTail(nth(1, f)) }; return nil }(), nil)
				c1 := xaAvlPut(alCat("tyn:", low), xaListLen(tvs), xaAvlPut(alCat("ty:", low), disp, ctx))
				return xaTrCollectTypes(alTail(forms), xaTrAddVariants(low, alTail(alTail(f)), tvs, c1))
			} else if (alEqual(hn, "__xa_struct_meta") && stringp(nth(1, f))) {
				low := stringDowncase(nth(1, f))
				return xaTrCollectTypes(
					alTail(forms),
					xaAvlPut(alCat("mk:make-", low), low, xaAvlPut(alCat("ty:", low), low, ctx)),
				)
			} else if (alEqual(hn, "__xa_data_meta") && stringp(nth(1, f))) {
				low := stringDowncase(nth(1, f))
				return xaTrCollectTypes(alTail(forms), xaAvlPut(alCat("ty:", low), low, ctx))
			} else {
				return xaTrCollectTypes(alTail(forms), ctx)
			}
		} else {
			return xaTrCollectTypes(alTail(forms), ctx)
		}
	}
}

// Collects and validates every `(trait ...)` declaration of the program.
func xaTrCollectTraits(forms any, ctx any) any {
	if (forms == nil) {
		return ctx
	} else {
		f := alHead(forms)
		if (pairp(f) && symbolp(alHead(f)) && alEqual(stringDowncase(alStr(alHead(f))), "trait")) {
			return xaTrCollectTraits(alTail(forms), xaTrAddTrait(f, ctx))
		} else {
			return xaTrCollectTraits(alTail(forms), ctx)
		}
	}
}

// Display name of an impl target type, falling back to the lowercase name for primitives.
func xaTrTypeDisp(tylow any, ctx any) any {
	hit := func() any { if (tylow == nil) { return nil }; return xaAvlGet(alCat("ty:", tylow), ctx) }()
	if (hit == nil) {
		if (tylow == nil) {
			return "?"
		} else {
			return tylow
		}
	} else {
		return alTail(hit)
	}
}

// Looks up one declared method of a trait by its lowercase name.
func xaTrFindMethod(recs any, mlow any) any {
	if (recs == nil) {
		return nil
	} else if alEqual(nth(0, alHead(recs)), mlow) {
		return alHead(recs)
	} else if alEqual(xaTrBaseName(nth(0, alHead(recs))), xaTrBaseName(mlow)) {
		return alHead(recs)
	} else {
		return xaTrFindMethod(alTail(recs), mlow)
	}
}

// Validates that an impl method's declared parameters match the trait signature at the target type, both sides
// compared after type alias expansion.
func xaTrChkParams(ips any, tps any, tp any, tysym any, mdisp any, tdisp any, tydisp any, i any, ctx any) any {
	if ((ips == nil) && (tps == nil)) {
		return true
	} else if ((ips == nil) || (tps == nil)) {
		panic(alCat("Impl error: method ", alCat(mdisp, alCat(" of trait ", alCat(tdisp, alCat(" for ", alCat(tydisp, " has the wrong parameter count")))))))
	} else {
		ip := alHead(ips)
		want := xaTrSubstTp(alTail(alHead(tps)), tp, tysym)
		_sh := func() any { if (pairp(ip) && alTruthy(xaProperListP(ip)) && symbolp(alHead(ip)) && pairp(alTail(ip))) { return true }; return func() any { panic(alCat("Impl error: method ", alCat(mdisp, alCat(" of trait ", alCat(tdisp, alCat(" for ", alCat(tydisp, " requires typed parameters"))))))) }() }()
		_ty := func() any { if alEqual(xaTrTyKey(xaTrExpTy(nth(1, ip), nil, ctx)), xaTrTyKey(want)) { return true }; return func() any { panic(alCat("Impl error: parameter ", alCat(alStr(alHead(ip)), alCat(" of method ", alCat(mdisp, alCat(" of trait ", alCat(tdisp, alCat(" for ", alCat(tydisp, alCat(" must have type ", xaTrTyShow(want))))))))))) }() }()
		return xaTrChkParams(alTail(ips), alTail(tps), tp, tysym, mdisp, tdisp, tydisp, (i + 1), ctx)
	}
}

// Generated name of one lowered impl method: the shared `__xat_impl_` contract for a concrete target, or the
// `__xat_bimpl_` template name when `hps` names the type parameters of a parameterized impl.
func xaTrMethodSym(tlow any, tycomp any, mlow any, hps any) any {
	return alSym(func() any { if (hps == nil) { return xaTrImplNameC(tlow, tycomp, mlow) }; return xaTrBimplName(tlow, tycomp, mlow) }())
}

// Header of one lowered impl method: the bare helper name, or a constrained generic header over the type
// parameters of a parameterized impl.
func xaTrMethodHdr(nm any, hps any) any {
	if (hps == nil) {
		return nm
	} else {
		return alCons(nm, hps)
	}
}

// Lowers one impl method `def` to its mangled definition after checking it against the trait signature.
func xaTrLowerMethod(d any, trec any, tlow any, tdisp any, tycomp any, tydisp any, tysym any, hps any, seen any, ctx any) any {
	_sh := func() any {
		if (pairp(d) &&
			symbolp(alHead(d)) &&
			alTruthy(xaProperListP(d)) &&
			alTruthy(xaStrIn(stringDowncase(alStr(alHead(d))), "def", "defun")) &&
			pairp(alTail(d)) &&
			symbolp(nth(1, d)) &&
			pairp(alTail(alTail(d)))) {
			return true
		} else {
			panic(alCat("Impl error: expected (def method ((x T) ...) -> R body) in impl of trait ", alCat(tdisp, alCat(" for ", tydisp))))
		}
	}()
	mdisp := alStr(nth(1, d))
	mlow0 := stringDowncase(mdisp)
	tp := nth(1, trec)
	mrec := xaTrFindMethod(nth(2, trec), mlow0)
	mlow := func() any { if (mrec == nil) { return mlow0 }; return nth(0, mrec) }()
	_known := func() any { if (mrec == nil) { return func() any { panic(alCat("Impl error: trait ", alCat(tdisp, alCat(" has no method ", mdisp)))) }() }; return true }()
	_dup := func() any { if alTruthy(xaSbHasP(mlow, seen)) { return func() any { panic(alCat("Impl error: duplicate method ", alCat(mdisp, alCat(" in impl of trait ", alCat(tdisp, alCat(" for ", tydisp)))))) }() }; return true }()
	ips := nth(2, d)
	sig := xaSplitDefunSig(alTail(alTail(alTail(d))))
	hasret := nth(0, sig)
	rawret := nth(1, sig)
	hascap := nth(2, sig)
	rawcap := nth(3, sig)
	body := nth(4, sig)
	_r := func() any { if alTruthy(hasret) { return true }; return func() any { panic(alCat("Impl error: method ", alCat(mdisp, alCat(" of trait ", alCat(tdisp, alCat(" for ", alCat(tydisp, " must declare a return type"))))))) }() }()
	_b := func() any { if pairp(body) { return true }; return func() any { panic(alCat("Impl error: method ", alCat(mdisp, alCat(" of trait ", alCat(tdisp, alCat(" for ", alCat(tydisp, " has no body"))))))) }() }()
	_res := func() any { if alTruthy(xaTrParamsBindResultP(ips)) { return func() any { panic(alCat("Impl error: method ", alCat(mdisp, alCat(" of trait ", alCat(tdisp, alCat(" for ", alCat(tydisp, " may not name a parameter result (result names the return value in contracts)"))))))) }() }; return true }()
	_p := xaTrChkParams(ips, nth(2, mrec), tp, tysym, mdisp, tdisp, tydisp, 0, ctx)
	want := xaTrSubstTp(nth(3, mrec), tp, tysym)
	_rt := func() any { if alEqual(xaTrTyKey(xaTrExpTy(rawret, nil, ctx)), xaTrTyKey(want)) { return true }; return func() any { panic(alCat("Impl error: method ", alCat(mdisp, alCat(" of trait ", alCat(tdisp, alCat(" for ", alCat(tydisp, alCat(" must return ", xaTrTyShow(want))))))))) }() }()
	_ef := func() any { if alTruthy(xaTrEffSameP(xaTrNormEffs(hascap, rawcap), nth(4, mrec))) { return true }; return func() any { panic(alCat("Impl error: method ", alCat(mdisp, alCat(" of trait ", alCat(tdisp, alCat(" for ", alCat(tydisp, " declares effects that differ from the trait"))))))) }() }()
	nm := xaTrMethodSym(tlow, tycomp, mlow, hps)
	tctr := xaTrCarryCtrs(xaNthSafe(6, mrec), xaTrCtrBinds(nth(2, mrec), ips, nil), nil)
	body2 := xaAppendFast(tctr, body)
	tail := func() any { if alTruthy(hascap) { return alCons(rawcap, body2) }; return body2 }()
	return alCons(mlow, alCons(alSym("def"), alCons(xaTrMethodHdr(nm, hps), alCons(ips, alCons(alSym("->"), alCons(rawret, tail))))))
}

// Positional `let` bindings carrying a trait method's parameters onto one impl's: `(x n)` binds the trait's name
// `x` to the impl parameter `n` in the same slot. Slots whose names agree, and `result`, need no binding.
func xaTrCtrBinds(tps any, ips any, acc any) any {
	if ((pairp(tps) == nil) || (pairp(ips) == nil)) {
		return reverse(acc)
	} else {
		tn := alHead(alHead(tps))
		ip := alHead(ips)
		in := func() any { if (pairp(ip) && symbolp(alHead(ip)) && (!(alHead(ip) == nil))) { return alHead(ip) }; return nil }()
		return xaTrCtrBinds(
			alTail(tps),
			alTail(ips),
			func() any { if ((in == nil) || (tn == nil) || alEqual(tn, stringDowncase(alStr(in))) || alEqual(tn, "result")) { return acc }; return alCons([]any{alSym(tn), in}, acc) }(),
		)
	}
}

// Pushes the reversed prefix back onto a list tail, rebuilding a list in source order.
func xaTrRevOnto(acc any, tail any) any {
	if (acc == nil) {
		return tail
	} else {
		return xaTrRevOnto(alTail(acc), alCons(alHead(acc), tail))
	}
}

// Wraps every predicate of one contract clause in the `let` of `binds`.
func xaTrWrapPreds(ps any, binds any, acc any) any {
	if (pairp(ps) == nil) {
		return reverse(acc)
	} else {
		return xaTrWrapPreds(alTail(ps), binds, alCons([]any{alSym("let"), binds, alHead(ps)}, acc))
	}
}

// The `requires`/`ensures` clauses of a trait method carried onto one impl, in declaration order, every predicate
// in scope of the trait's parameter names bound to the impl's: capture-free by construction (a local binder of the
// contract shadows nothing it should not), the meaning alien-lean's capture-avoiding substitution gives the same
// contract. They precede the impl's own contracts in its lowered body, so `--check-contracts` checks every impl
// against the trait; a `decreases` clause only describes the trait and is skipped.
func xaTrCarryCtrs(cs any, binds any, acc any) any {
	if (pairp(cs) == nil) {
		return reverse(acc)
	} else if alTruthy(xaStrIn(stringDowncase(alStr(alHead(alHead(cs)))), "requires", "ensures")) {
		return xaTrCarryCtrs(
			alTail(cs),
			binds,
			alCons(func() any { if (binds == nil) { return alHead(cs) }; return alCons(alHead(alHead(cs)), xaTrWrapPreds(alTail(alHead(cs)), binds, nil)) }(), acc),
		)
	} else {
		return xaTrCarryCtrs(alTail(cs), binds, acc)
	}
}

// Lowers each method of one impl, returning `(lowered-defs . implemented-method-set)`.
func xaTrLowerMethods(ds any, trec any, tlow any, tdisp any, tycomp any, tydisp any, tysym any, hps any, seen any, acc any, ctx any) any {
	if (ds == nil) {
		return alCons(reverse(acc), seen)
	} else {
		r := xaTrLowerMethod(alHead(ds), trec, tlow, tdisp, tycomp, tydisp, tysym, hps, seen, ctx)
		return xaTrLowerMethods(
			alTail(ds),
			trec,
			tlow,
			tdisp,
			tycomp,
			tydisp,
			tysym,
			hps,
			xaAvlPut(alHead(r), true, seen),
			alCons(alTail(r), acc),
			ctx,
		)
	}
}

// Typed parameters of an inherited default method at one impl's target type: the trait's own parameter names
// keep their spelling, so the default body binds exactly the names it was written against.
func xaTrDefaultParams(ps any, tp any, tysym any, acc any) any {
	if (pairp(ps) == nil) {
		return reverse(acc)
	} else {
		return xaTrDefaultParams(
			alTail(ps),
			tp,
			tysym,
			alCons([]any{alSym(alHead(alHead(ps))), xaTrSubstTp(alTail(alHead(ps)), tp, tysym)}, acc),
		)
	}
}

// Substitutes the trait's type parameter `tp` with one impl's target type inside every type annotation of an
// inherited default method body. Module flattening already qualified the body's member references when the
// trait was declared inside `(module m ...)` (`xa-mod-rw-trait-method` rewrites a default entry exactly as an
// impl method), so nothing here touches a call head, a binder name or quoted data: re-qualifying them here
// renamed the `cmp` of `(let ((cmp ...)) ...)` into a module member and unbound the body's own local.
func xaTrDmSubst(xs any, tp any, tysym any) any {
	if (pairp(xs) == nil) {
		return xs
	} else {
		return xaTrDmList(xs, tp, tysym, nil)
	}
}

// Rewrites each element of a form's spine, preserving a dotted tail.
func xaTrDmList(xs any, tp any, tysym any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else if (pairp(xs) == nil) {
		return xaTrRevOnto(acc, xs)
	} else {
		return xaTrDmList(alTail(xs), tp, tysym, alCons(xaTrDmExpr(alHead(xs), tp, tysym), acc))
	}
}

// Rewrites one expression, descending into the binding forms that carry type annotations and stopping at
// quoted data.
func xaTrDmExpr(x any, tp any, tysym any) any {
	if (pairp(x) == nil) {
		return x
	} else {
		hn := func() any { if symbolp(alHead(x)) { return stringDowncase(alStr(alHead(x))) }; return nil }()
		if (hn == nil) {
			return xaTrDmList(x, tp, tysym, nil)
		} else if alTruthy(xaStrIn(hn, "quote", "quasiquote", "__xa_vec_lit")) {
			return x
		} else if (alTruthy(xaStrIn(hn, "let", "let*", "par-let")) && pairp(alTail(x)) && pairp(nth(1, x))) {
			return alCons(alHead(x), alCons(xaTrDmBnds(nth(1, x), tp, tysym, nil), xaTrDmList(alTail(alTail(x)), tp, tysym, nil)))
		} else if (alEqual(hn, "lambda") && pairp(alTail(x))) {
			return xaTrDmLambda(x, tp, tysym)
		} else if (alTruthy(xaStrIn(hn, "bind", "mv-let")) && pairp(alTail(x)) && pairp(alTail(alTail(x)))) {
			return alCons(alHead(x), alCons(xaTrDmBinders(nth(1, x), tp, tysym, nil), xaTrDmList(alTail(alTail(x)), tp, tysym, nil)))
		} else {
			return xaTrDmList(x, tp, tysym, nil)
		}
	}
}

// Rewrites one `let`/`let*`/`par-let` binding list: a typed `((x T) init)` binder substitutes `T` and every
// initializer is rewritten, while the binder's own name is left exactly as written.
func xaTrDmBnds(bs any, tp any, tysym any, acc any) any {
	if (pairp(bs) == nil) {
		return reverse(acc)
	} else {
		return xaTrDmBnds(alTail(bs), tp, tysym, alCons(xaTrDmBnd(alHead(bs), tp, tysym), acc))
	}
}

// Rewrites one binding entry's binder and initializer.
func xaTrDmBnd(b any, tp any, tysym any) any {
	if (pairp(b) == nil) {
		return b
	} else {
		return alCons(xaTrDmBinder(alHead(b), tp, tysym), xaTrDmList(alTail(b), tp, tysym, nil))
	}
}

// Rewrites one binder: `(x T)` and `(x T pred)` substitute `T` (and rewrite the refinement predicate); a bare
// `x` is a value name and is never substituted, so a local spelled like the type parameter keeps its name.
func xaTrDmBinder(v any, tp any, tysym any) any {
	if (pairp(v) && pairp(alTail(v))) {
		return alCons(alHead(v), alCons(xaTrSubstTp(nth(1, v), tp, tysym), xaTrDmList(alTail(alTail(v)), tp, tysym, nil)))
	} else {
		return v
	}
}

// Rewrites a typed binder list (`lambda` parameters, `bind` and `mv-let` binders).
func xaTrDmBinders(ps any, tp any, tysym any, acc any) any {
	if (ps == nil) {
		return reverse(acc)
	} else if (pairp(ps) == nil) {
		return xaTrRevOnto(acc, ps)
	} else {
		return xaTrDmBinders(alTail(ps), tp, tysym, alCons(xaTrDmBinder(alHead(ps), tp, tysym), acc))
	}
}

// Rewrites a nested `lambda`: its typed parameters, then its optional `-> R` return annotation and body.
func xaTrDmLambda(x any, tp any, tysym any) any {
	return alCons(alHead(x), alCons(xaTrDmBinders(nth(1, x), tp, tysym, nil), xaTrDmLamRest(alTail(alTail(x)), tp, tysym)))
}

// Rewrites a lambda's optional `-> R` return annotation and then everything after it.
func xaTrDmLamRest(rest any, tp any, tysym any) any {
	if (pairp(rest) &&
		symbolp(alHead(rest)) &&
		alEqual(alStr(alHead(rest)), "->") &&
		pairp(alTail(rest))) {
		return alCons(alHead(rest), alCons(xaTrSubstTp(nth(1, rest), tp, tysym), xaTrDmList(alTail(alTail(rest)), tp, tysym, nil)))
	} else {
		return xaTrDmList(rest, tp, tysym, nil)
	}
}

// Capability clause of an inherited default method, or nil when the trait declares it pure: the clause a `def`
// takes, which names no capability at all for a pure method.
func xaTrDefaultCaps(effs any) any {
	if (effs == nil) {
		return nil
	} else if (alTail(effs) == nil) {
		return alSym(alHead(effs))
	} else {
		return xaTrSyms(effs, nil)
	}
}

// Builds the lowered definition one impl inherits for a defaulted trait method it omits: the trait's own
// parameter names, signature, contracts and body at the impl's target type, under the impl helper name of the
// shared naming contract. Every parameter is concrete there, so Pass B resolves the sibling and supertrait
// method calls of the body to the target's own impls and the inherited method dispatches no more than a
// written one. The trait's `requires`/`ensures`/`decreases` clauses travel with the body, exactly as
// `xa-tr-lower-method` carries them onto a written impl method, and the trait's type parameter is substituted
// through every type annotation the body declares.
func xaTrDefaultDef(mrec any, tlow any, tp any, tycomp any, tysym any, hps any, ctx any) any {
	nm := xaTrMethodSym(tlow, tycomp, nth(0, mrec), hps)
	ps := xaTrDefaultParams(nth(2, mrec), tp, tysym, nil)
	ret := xaTrSubstTp(nth(3, mrec), tp, tysym)
	cap_2 := xaTrDefaultCaps(nth(4, mrec))
	ctrs := xaTrDmSubst(xaTrCarryCtrs(xaNthSafe(6, mrec), nil, nil), tp, tysym)
	body := xaTrDmSubst(nth(7, mrec), tp, tysym)
	body2 := xaAppendFast(ctrs, body)
	tail := func() any { if (cap_2 == nil) { return body2 }; return alCons(cap_2, body2) }()
	return alCons(alSym("def"), alCons(xaTrMethodHdr(nm, hps), alCons(ps, alCons(alSym("->"), alCons(ret, tail)))))
}

// Fails closed when an impl leaves a required trait method unimplemented, and generates the inherited
// definition of every defaulted method it omits.
func xaTrInheritMethods(recs any, seen any, tlow any, tp any, tdisp any, tycomp any, tydisp any, tysym any, hps any, ctx any, acc any) any {
	if (recs == nil) {
		return reverse(acc)
	} else if alTruthy(xaSbHasP(nth(0, alHead(recs)), seen)) {
		return xaTrInheritMethods(alTail(recs), seen, tlow, tp, tdisp, tycomp, tydisp, tysym, hps, ctx, acc)
	} else if (xaNthSafe(7, alHead(recs)) == nil) {
		panic(alCat("Impl error: impl of trait ", alCat(tdisp, alCat(" for ", alCat(tydisp, alCat(" is missing method ", nth(1, alHead(recs))))))))
	} else {
		return xaTrInheritMethods(
			alTail(recs),
			seen,
			tlow,
			tp,
			tdisp,
			tycomp,
			tydisp,
			tysym,
			hps,
			ctx,
			alCons(xaTrDefaultDef(alHead(recs), tlow, tp, tycomp, tysym, hps, ctx), acc),
		)
	}
}

// Fail-closed backstop for the naming contract: rejects two distinct `(trait, type, method)` triples that would
// generate one `__xat_impl_` name. The z-encoding of `xa-tr-zenc` is injective, so `(impl (Ord A-B) ...)` and
// `(impl (Ord A_B) ...)` lower to `__xat_impl_ord_az2db_cmp` and `__xat_impl_ord_az5fb_cmp` and this never fires;
// it keeps a later generated `def` from silently answering both dispatch sites should the encoding ever regress.
func xaTrChkImplNameUniq(mangled any, owner any, ctx any) any {
	prev := xaAvlGet(alCat("mn:", mangled), ctx)
	if ((prev == nil) || alEqual(alTail(prev), owner)) {
		return xaAvlPut(alCat("mn:", mangled), owner, ctx)
	} else {
		panic(alCat("Impl error: trait impl methods ", alCat(alTail(prev), alCat(" and ", alCat(owner, alCat(" both generate ", alCat(mangled, "; rename one so the generated names stay distinct")))))))
	}
}

// Binds each of a trait's methods for one impl target to its generated helper name, checking first that no
// other impl method already claims that name.
func xaTrRegImplMethods(recs any, tlow any, tyident any, tycomp any, ctx any) any {
	if (recs == nil) {
		return ctx
	} else {
		m := nth(0, alHead(recs))
		owner := alCat(tlow, alCat("|", alCat(tyident, alCat("|", m))))
		mangled := xaTrImplNameC(tlow, tycomp, m)
		ctx1 := xaTrChkImplNameUniq(mangled, owner, ctx)
		return xaTrRegImplMethods(
			alTail(recs),
			tlow,
			tyident,
			tycomp,
			xaAvlPut(alCat("im:", owner), mangled, ctx1),
		)
	}
}

// Records one impl of the program for the supertrait check that runs once the whole top level is lowered.
func xaTrNoteImpl(tlow any, tdisp any, tysym any, tydisp any, pat any, ctx any) any {
	return xaAvlPut(" ?impls", alCons([]any{tlow, tdisp, tysym, tydisp, pat}, xaTrImplNotes(ctx)), ctx)
}

// The impl records noted so far, in reverse declaration order.
func xaTrImplNotes(ctx any) any {
	h := xaAvlGet(" ?impls", ctx)
	if (h == nil) {
		return nil
	} else {
		return alTail(h)
	}
}

// Validates one `(impl (Trait Type) (def method ...) ...)` and returns `(lowered-defs . ctx)`. The target is a
// named type: a structured one such as `(list i64)` is implemented through a parameterized impl of its
// constructor (`xa-tr-lower-pimpl`), which keeps one impl per trait and constructor and so keeps coherence
// decidable without an overlap search.
func xaTrLowerImpl(f any, ctx any) any {
	hdr := func() any { if pairp(alTail(f)) { return nth(1, f) }; return nil }()
	_sh := func() any {
		if (alTruthy(xaProperListP(f)) &&
			pairp(hdr) &&
			alTruthy(xaProperListP(hdr)) &&
			symbolp(alHead(hdr)) &&
			pairp(alTail(hdr)) &&
			(alTail(alTail(hdr)) == nil)) {
			return true
		} else {
			panic("Impl error: expected (impl (Trait Type) (def method ((x T) ...) -> R body) ...)")
		}
	}()
	tdisp := alStr(alHead(hdr))
	tlow := stringDowncase(tdisp)
	trhit := xaAvlGet(alCat("t:", tlow), ctx)
	_tk := func() any { if (trhit == nil) { return func() any { panic(alCat("Impl error: unknown trait ", tdisp)) }() }; return true }()
	trec := alTail(trhit)
	tysym := nth(1, hdr)
	tydisp := xaTrTyShow(tysym)
	tylow := xaTrTyname(tysym)
	tyhit := func() any { if (tylow == nil) { return nil }; return xaAvlGet(alCat("ty:", tylow), ctx) }()
	_tyk := func() any { if ((alTruthy(tylow) && alTruthy(xaTrPrimTypeP(tylow))) || (!(tyhit == nil))) { return true }; return func() any { panic(alCat("Impl error: invalid target type ", alCat(tydisp, alCat(" for trait ", alCat(tdisp, "; a structured target is implemented by (impl ((a Trait) ...) (Trait (C a ...)) ...)"))))) }() }()
	tycomp := xaTrZenc(tylow)
	ikey := alCat("i:", alCat(tlow, alCat("|", tylow)))
	_dup := func() any { if alTruthy(xaSbHasP(ikey, ctx)) { return func() any { panic(alCat("Impl error: duplicate impl of trait ", alCat(tdisp, alCat(" for ", tydisp)))) }() }; return true }()
	ds := alTail(alTail(f))
	_d0 := func() any { if pairp(ds) { return true }; return func() any { panic(alCat("Impl error: impl of trait ", alCat(tdisp, alCat(" for ", alCat(tydisp, " has no methods"))))) }() }()
	lr := xaTrLowerMethods(ds, trec, tlow, tdisp, tycomp, tydisp, tysym, nil, nil, nil, ctx)
	inh := xaTrInheritMethods(
		nth(2, trec),
		alTail(lr),
		tlow,
		nth(1, trec),
		tdisp,
		tycomp,
		tydisp,
		tysym,
		nil,
		ctx,
		nil,
	)
	ctx1 := xaAvlPut(ikey, tydisp, ctx)
	return alCons(xaAppendFast(alHead(lr), inh), xaTrRegImplMethods(
		nth(2, trec),
		tlow,
		tylow,
		tycomp,
		xaTrNoteImpl(tlow, tdisp, tysym, tydisp, nil, xaTrNoteInherited(inh, xaTrNameMod(tlow), ctx1)),
	))
}

// Tests whether an `(impl ...)` form is parameterized: its second element is the trait application and its
// first the type-parameter list, where a concrete impl already holds a method definition.
func xaTrPimplFormP(f any) any {
	return (pairp(alTail(f)) &&
		pairp(alTail(alTail(f))) &&
		pairp(nth(1, f)) &&
		pairp(nth(2, f)) &&
		symbolp(alHead(nth(2, f))) &&
		(!(alHead(nth(2, f)) == nil)) &&
		(xaStrIn(stringDowncase(alStr(alHead(nth(2, f)))), "def", "defun") == nil))
}

// Parses the type-parameter list of a parameterized impl into `((name Trait ...) ...)` in declaration order,
// accepting a bare `a` for an unconstrained parameter and `(a Ord ...)` for a constrained one.
func xaTrPimplTps(xs any, disp any, seen any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else if (pairp(xs) == nil) {
		panic(alCat("Impl error: malformed type parameter list of impl of trait ", disp))
	} else {
		p := alHead(xs)
		s := func() any {
			if (symbolp(p) && (!(p == nil))) {
				return p
			} else if (pairp(p) && alTruthy(xaProperListP(p)) && symbolp(alHead(p)) && (!(alHead(p) == nil))) {
				return alHead(p)
			} else {
				panic(alCat("Impl error: malformed type parameter list of impl of trait ", disp))
			}
		}()
		nm := stringDowncase(alStr(s))
		_v := func() any {
			if (alTruthy(xaPrimTypeNameP(nm)) ||
				alTruthy(xaSymBangP(s)) ||
				(stringFind(alStr(s), "/", 0) >= 0) ||
				alTruthy(xaSbHasP(nm, seen))) {
				panic(alCat("Impl error: invalid type parameter ", alCat(alStr(s), alCat(" of impl of trait ", disp))))
			} else {
				return true
			}
		}()
		ts := func() any { if pairp(p) { return xaTrCnames(alTail(p), alCat("impl of trait ", disp), alStr(s), nil) }; return nil }()
		return xaTrPimplTps(alTail(xs), disp, xaAvlPut(nm, true, seen), alCons(alCons(nm, ts), acc))
	}
}

// Header type parameters of the templates one parameterized impl lowers to, mirroring its own declaration.
func xaTrPimplHps(tps any, acc any) any {
	if (tps == nil) {
		return reverse(acc)
	} else {
		p := alHead(tps)
		return xaTrPimplHps(
			alTail(tps),
			alCons(func() any { if (alTail(p) == nil) { return alSym(alHead(p)) }; return alCons(alSym(alHead(p)), xaTrSyms(alTail(p), nil)) }(), acc),
		)
	}
}

// Lowercase names of the target arguments of a parameterized impl `(C a b)`, or nil when any argument is not a
// distinct type parameter the impl declares: a blanket impl abstracts over its whole target, never over part.
func xaTrTargNames(xs any, tps any, seen any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else if (pairp(xs) == nil) {
		return nil
	} else if ((symbolp(alHead(xs)) && (!(alHead(xs) == nil))) == nil) {
		return nil
	} else {
		nm := stringDowncase(alStr(alHead(xs)))
		if ((xaTrCpMemberP(nm, tps) == nil) || alTruthy(xaSbHasP(nm, seen))) {
			return nil
		} else {
			return xaTrTargNames(alTail(xs), tps, xaAvlPut(nm, true, seen), alCons(nm, acc))
		}
	}
}

// Validates every constraint of a parameterized impl's type parameters against the declared traits.
func xaTrChkPimplTps(tps any, disp any, ctx any) any {
	if (tps == nil) {
		return true
	} else {
		_c := xaTrChkTraits(alTail(alHead(tps)), alHead(alHead(tps)), alCat("impl of trait ", disp), ctx)
		return xaTrChkPimplTps(alTail(tps), disp, ctx)
	}
}

// Validates one `(impl ((a Trait) ...) (Trait (C a ...)) (def method ...) ...)` and returns
// `(method-templates . ctx)`. Coherence is enforced here: one parameterized impl per trait and constructor,
// and never alongside a concrete impl of the same trait for a target of that constructor.
func xaTrLowerPimpl(f any, ctx any) any {
	tpsraw := nth(1, f)
	hdr := nth(2, f)
	_sh := func() any {
		if (alTruthy(xaProperListP(f)) &&
			alTruthy(xaProperListP(hdr)) &&
			symbolp(alHead(hdr)) &&
			pairp(alTail(hdr)) &&
			(alTail(alTail(hdr)) == nil)) {
			return true
		} else {
			panic("Impl error: expected (impl ((a Trait) ...) (Trait (C a ...)) (def method ...) ...)")
		}
	}()
	tdisp := alStr(alHead(hdr))
	tlow := stringDowncase(tdisp)
	trhit := xaAvlGet(alCat("t:", tlow), ctx)
	_tk := func() any { if (trhit == nil) { return func() any { panic(alCat("Impl error: unknown trait ", tdisp)) }() }; return true }()
	trec := alTail(trhit)
	tps := xaTrPimplTps(tpsraw, tdisp, nil, nil)
	_ct := xaTrChkPimplTps(tps, tdisp, ctx)
	tysym := nth(1, hdr)
	tydisp := xaTrTyShow(tysym)
	_tc := func() any {
		if (pairp(tysym) &&
			alTruthy(xaProperListP(tysym)) &&
			symbolp(alHead(tysym)) &&
			(!(alHead(tysym) == nil)) &&
			pairp(alTail(tysym))) {
			return true
		} else {
			panic(alCat("Impl error: invalid target type ", alCat(tydisp, alCat(" for trait ", tdisp))))
		}
	}()
	chead := stringDowncase(alStr(alHead(tysym)))
	targs := xaTrTargNames(alTail(tysym), tps, nil, nil)
	_ta := func() any { if (alTruthy(targs) && alEqual(xaListLen(targs), xaListLen(tps))) { return true }; return func() any { panic(alCat("Impl error: target ", alCat(tydisp, alCat(" of trait ", alCat(tdisp, " must apply its constructor to each declared type parameter exactly once"))))) }() }()
	_ca := xaTrChkCtor(chead, xaListLen(targs), tdisp, tydisp, ctx)
	pkey := alCat("p:", alCat(tlow, alCat("|", chead)))
	_dup := func() any { if alTruthy(xaSbHasP(pkey, ctx)) { return func() any { panic(alCat("Impl error: overlapping impls of trait ", alCat(tdisp, alCat(" for ", alCat(tydisp, " and for an earlier target of the same constructor"))))) }() }; return true }()
	hps := xaTrPimplHps(tps, nil)
	hcomp := xaTrZenc(chead)
	ds := alTail(alTail(alTail(f)))
	_d0 := func() any { if pairp(ds) { return true }; return func() any { panic(alCat("Impl error: impl of trait ", alCat(tdisp, alCat(" for ", alCat(tydisp, " has no methods"))))) }() }()
	lr := xaTrLowerMethods(ds, trec, tlow, tdisp, hcomp, tydisp, tysym, hps, nil, nil, ctx)
	inh := xaTrInheritMethods(
		nth(2, trec),
		alTail(lr),
		tlow,
		nth(1, trec),
		tdisp,
		hcomp,
		tydisp,
		tysym,
		hps,
		ctx,
		nil,
	)
	ctx1 := xaAvlPut(pkey, []any{tps, targs, tysym, tydisp}, ctx)
	return alCons(xaAppendFast(alHead(lr), inh), xaTrNoteImpl(tlow, tdisp, tysym, tydisp, tps, xaTrNoteInherited(inh, xaTrNameMod(tlow), ctx1)))
}

// Tests whether any header parameter carries a `(a Trait ...)` constraint list.
func xaTrCparamListP(ps any) any {
	if (ps == nil) {
		return nil
	} else if (pairp(ps) == nil) {
		return nil
	} else if pairp(alHead(ps)) {
		return true
	} else {
		return xaTrCparamListP(alTail(ps))
	}
}

// Tests whether a `def` header declares at least one trait-constrained type parameter.
func xaTrCparamHdrP(hdr any) any {
	if (pairp(hdr) && alTruthy(xaProperListP(hdr))) {
		return xaTrCparamListP(alTail(hdr))
	} else {
		return nil
	}
}

// Lowercase name a `def`/`def-`/`defun`/`defun-local` header declares, or nil for a malformed header; both the
// plain `(def f ...)` and the generic `(def (f a) ...)` spellings are accepted without validating them yet.
func xaTrDefName(f any) any {
	nm := xaDefHdrName(nth(1, f))
	if ((nm == nil) || (symbolp(nm) == nil)) {
		return nil
	} else {
		return stringDowncase(alStr(nm))
	}
}

// Tests whether a name intrudes on the `__xat_` namespace the trait lowering owns (impl helpers
// `__xat_impl_<trait>_<type>_<method>`, specializations `<fn>__xat_<type>...` and template checks).
func xaTrReservedNameP(nm any) any {
	if (nm == nil) {
		return nil
	} else {
		return (stringFind(nm, "__xat_", 0) >= 0)
	}
}

// Lowercase names of the fields of a struct or of one ADT variant (`f` or `(f T)` entries): every generated
// accessor and updater name is derived from one of them.
func xaTrFieldNames(fields any, acc any) any {
	if (pairp(fields) == nil) {
		return acc
	} else {
		fl := alHead(fields)
		nm := func() any {
			if (symbolp(fl) && (!(fl == nil))) {
				return stringDowncase(alStr(fl))
			} else if (pairp(fl) && symbolp(alHead(fl)) && (!(alHead(fl) == nil))) {
				return stringDowncase(alStr(alHead(fl)))
			} else {
				return nil
			}
		}()
		return xaTrFieldNames(
			alTail(fields),
			func() any { if (nm == nil) { return acc }; return alCons(nm, acc) }(),
		)
	}
}

// Lowercase names the variants of one `data` declaration bind: each constructor and its field names.
func xaTrVariantNames(vars any, acc any) any {
	if (pairp(vars) == nil) {
		return acc
	} else {
		v := alHead(vars)
		return xaTrVariantNames(
			alTail(vars),
			func() any {
				if (symbolp(v) && (!(v == nil))) {
					return alCons(stringDowncase(alStr(v)), acc)
				} else if (pairp(v) && symbolp(alHead(v)) && (!(alHead(v) == nil))) {
					return xaTrFieldNames(alTail(v), alCons(stringDowncase(alStr(alHead(v))), acc))
				} else {
					return acc
				}
			}(),
		)
	}
}

// Lowercase names of the methods a trait declaration introduces as global call names, a default method's own
// name included (its entry is headed by the `def` keyword, not by the method name).
func xaTrMethodNames(ms any, acc any) any {
	if (pairp(ms) == nil) {
		return acc
	} else {
		return xaTrMethodNames(alTail(ms), xaTrConsMethodName(alHead(ms), acc))
	}
}

// Name one trait body entry binds as a global call name, or the accumulator unchanged for an entry that binds
// none (the `:super` keyword and the supertrait clauses that follow it).
func xaTrConsMethodName(m any, acc any) any {
	if alTruthy(xaTrDmethodP(m)) {
		return alCons(stringDowncase(alStr(nth(1, m))), acc)
	} else if (pairp(m) && symbolp(alHead(m)) && (!(alHead(m) == nil))) {
		return alCons(stringDowncase(alStr(alHead(m))), acc)
	} else {
		return acc
	}
}

// Lowercase names one top-level form binds: a definition, macro, FFI import or `defvar` name, a struct or ADT
// with its fields, variants and variant fields, a type alias, or a trait with its methods. A form left wrapped
// by module flattening is read through its `__xa_mod_top` wrapper. Every name a generated helper (`make-`, `-p`,
// accessor, updater, constructor) can be derived from is included.
func xaTrBinderNames(f any) any {
	if ((pairp(f) && symbolp(alHead(f)) && pairp(alTail(f))) == nil) {
		return nil
	} else {
		hn := stringDowncase(alStr(alHead(f)))
		disp := xaTrHdrDisp(nth(1, f))
		if alEqual(hn, "__xa_mod_top") {
			if pairp(alTail(alTail(f))) {
				return xaTrBinderNames(nth(2, f))
			} else {
				return nil
			}
		} else if alTruthy(xaStrIn(hn, "def", "def-", "defun", "defun-local")) {
			nm := xaTrDefName(f)
			if (nm == nil) {
				return nil
			} else {
				return []any{nm}
			}
		} else if alTruthy(xaStrIn(hn, "defmacro", "extern-c", "defvar")) {
			if (symbolp(nth(1, f)) && (!(nth(1, f) == nil))) {
				return []any{stringDowncase(alStr(nth(1, f)))}
			} else {
				return nil
			}
		} else if (disp == nil) {
			return nil
		} else if alTruthy(xaStrIn(hn, "struct", "defstruct")) {
			return xaTrFieldNames(alTail(alTail(f)), []any{stringDowncase(disp)})
		} else if alEqual(hn, "data") {
			return xaTrVariantNames(alTail(alTail(f)), []any{stringDowncase(disp)})
		} else if alEqual(hn, "type") {
			return []any{stringDowncase(disp)}
		} else if alEqual(hn, "trait") {
			return xaTrMethodNames(alTail(alTail(f)), []any{stringDowncase(disp)})
		} else {
			return nil
		}
	}
}

// First name of a list that intrudes on the reserved `__xat_` namespace, or nil.
func xaTrFirstReserved(nms any) any {
	if (nms == nil) {
		return nil
	} else if alTruthy(xaTrReservedNameP(alHead(nms))) {
		return alHead(nms)
	} else {
		return xaTrFirstReserved(alTail(nms))
	}
}

// Fails closed before the trait passes lower anything when user source binds a `__xat_` name at the top level:
// a definition, an ADT constructor or field, a struct, macro, FFI import or alias so named would otherwise
// silently take the place of a generated impl helper or specialization. Only binders are rejected, so a program
// may still call a generated name by the shared naming contract.
func xaTrChkReserved(forms any) any {
	if (forms == nil) {
		return true
	} else {
		bad := xaTrFirstReserved(xaTrBinderNames(alHead(forms)))
		if (bad == nil) {
			return xaTrChkReserved(alTail(forms))
		} else {
			panic(alCat("Trait error: forbidden internal compiler name ", alCat(bad, ": the __xat_ prefix is reserved for trait lowering")))
		}
	}
}

// Detects forms the compiler itself prepared: the embedded stdlib region `(__xa_std_begin)` is only added by
// `xa-prep-std-forms` after a full expansion, and user source can never spell an `__xa_` form. The sandbox and
// JIT front ends re-scan their own expansion through `xa-scan-top-loop`, so this marks a second run in which
// every `__xat_` definition is a helper the first run generated.
func xaTrPreparedP(forms any) any {
	if (forms == nil) {
		return nil
	} else if (pairp(alHead(forms)) && alEqual(alHead(alHead(forms)), alSym("__xa_std_begin"))) {
		return true
	} else {
		return xaTrPreparedP(alTail(forms))
	}
}

// Scans the top level for trait syntax, constrained generic headers, or a binder taking a reserved name.
func xaTrNeedsLoop(forms any) any {
	if (forms == nil) {
		return nil
	} else {
		f := alHead(forms)
		if (pairp(f) && symbolp(alHead(f)) && pairp(alTail(f))) {
			hn := stringDowncase(alStr(alHead(f)))
			if (alEqual(hn, "trait") || alEqual(hn, "impl")) {
				return true
			} else if (alTruthy(xaStrIn(hn, "def", "def-", "defun", "defun-local")) &&
				alTruthy(xaTrCparamHdrP(nth(1, f)))) {
				return true
			} else if (!(xaTrFirstReserved(xaTrBinderNames(f)) == nil)) {
				return true
			} else {
				return xaTrNeedsLoop(alTail(forms))
			}
		} else {
			return xaTrNeedsLoop(alTail(forms))
		}
	}
}

// Whole-program gate: both trait passes are skipped unless the program uses the feature at all. A binder taking
// a reserved `__xat_` name counts, so Pass A reaches it and rejects it even in a trait-free program. Forms the
// compiler already expanded (`xa-tr-prepared-p`) never need the passes again: re-running Pass A there would
// reject the impl helpers and specializations the first run generated, so the passes are idempotent.
func xaTrNeedsP(forms any) any {
	if alTruthy(xaTrPreparedP(forms)) {
		return nil
	} else {
		return xaTrNeedsLoop(forms)
	}
}

// Separate-compilation gate: a unit with no trait syntax of its own still needs both passes when a sibling's
// XIF1 preamble carries trait or impl metadata, which is the only way its trait-method calls resolve.
func xaTrIfmNeedsP(ifm any) any {
	if (ifm == nil) {
		return nil
	} else {
		f := alHead(ifm)
		if (pairp(f) &&
			symbolp(alHead(f)) &&
			alTruthy(xaStrIn(stringDowncase(alStr(alHead(f))), "__xa_trait_meta", "__xa_impl_meta"))) {
			return true
		} else {
			return xaTrIfmNeedsP(alTail(ifm))
		}
	}
}

// Module a surface `(impl ...)` block was written in: the prefix module flattening gave its method definitions,
// or nil for an impl written at the top level. The lowered helpers of a module's impl keep that module's
// privacy, so its methods may call the module's own private helpers exactly as its functions do.
func xaTrImplOwner(f any) any {
	return xaTrImplOwnerLoop(alTail(f))
}

// First module prefix a method definition inside an impl block carries, skipping the header forms that
// precede it (a parameterized impl writes its type parameters and target before the first `def`).
func xaTrImplOwnerLoop(xs any) any {
	if (pairp(xs) == nil) {
		return nil
	} else if (pairp(alHead(xs)) &&
		symbolp(alHead(alHead(xs))) &&
		(!(alHead(alHead(xs)) == nil)) &&
		alTruthy(xaStrIn(stringDowncase(alStr(alHead(alHead(xs)))), "def", "defun")) &&
		pairp(alTail(alHead(xs))) &&
		symbolp(nth(1, alHead(xs))) &&
		(!(nth(1, alHead(xs)) == nil))) {
		return xaTrNameMod(stringDowncase(alStr(nth(1, alHead(xs)))))
	} else {
		return xaTrImplOwnerLoop(alTail(xs))
	}
}

// Records the module that wrote one impl against each helper its methods lowered to, under the `io:` keys
// `xa-tr-own-privs` reads back. The helpers carry the shared global naming contract, so their own names cannot
// say which module's private helpers their bodies may call.
func xaTrNoteOwners(ds any, owner any, ctx any) any {
	if (ds == nil) {
		return ctx
	} else {
		nm := xaTrDefName(alHead(ds))
		return xaTrNoteOwners(
			alTail(ds),
			owner,
			func() any { if ((nm == nil) || alTruthy(xaSbHasP(alCat("io:", nm), ctx))) { return ctx }; return xaAvlPut(alCat("io:", nm), owner, ctx) }(),
		)
	}
}

// Records the trait's own module as the owner of every default method body an impl inherits. That body is the
// trait declaration's code, copied verbatim from inside `(module m ...)`, so it keeps the privacy of the
// module that wrote it and may call that module's `def-` helpers even when the impl itself is written outside
// `m`. A written impl method records the module that wrote the impl instead, which `xa-tr-lower-loop` does
// afterwards and which never overwrites an owner recorded here.
func xaTrNoteInherited(ds any, tmod any, ctx any) any {
	if (tmod == nil) {
		return ctx
	} else {
		return xaTrNoteOwners(ds, tmod, ctx)
	}
}

// Rewrites the program, dropping trait declarations and replacing each impl with its lowered methods.
func xaTrLowerLoop(forms any, ctx any, acc any) any {
	if (forms == nil) {
		return alCons(reverse(acc), ctx)
	} else {
		f := alHead(forms)
		if (pairp(f) && symbolp(alHead(f))) {
			hn := stringDowncase(alStr(alHead(f)))
			if alEqual(hn, "trait") {
				return xaTrLowerLoop(alTail(forms), ctx, acc)
			} else if alEqual(hn, "impl") {
				r := func() any { if alTruthy(xaTrPimplFormP(f)) { return xaTrLowerPimpl(f, ctx) }; return xaTrLowerImpl(f, ctx) }()
				own := xaTrImplOwner(f)
				ctx1 := func() any { if (own == nil) { return alTail(r) }; return xaTrNoteOwners(alHead(r), own, alTail(r)) }()
				return xaTrLowerLoop(alTail(forms), ctx1, xaAppendFast(reverse(alHead(r)), acc))
			} else {
				return xaTrLowerLoop(alTail(forms), ctx, alCons(f, acc))
			}
		} else {
			return xaTrLowerLoop(alTail(forms), ctx, alCons(f, acc))
		}
	}
}

// Tests whether a type implements a trait through a registered impl of its exact shape, or through the
// parameterized impl of its constructor: the structural coherence question a supertrait obligation asks.
func xaTrHasAnyImplP(tlow any, ty any, ctx any) any {
	ident := xaTrTyIdent(ty)
	head := xaTrTyHead(ty)
	return alOr(
		alAnd(ident, func() any { return xaSbHasP(alCat("i:", alCat(tlow, alCat("|", ident))), ctx) }),
		func() any {
			return alAnd(
				pairp(ty),
				func() any {
					return alAnd(head, func() any { return xaSbHasP(alCat("p:", alCat(tlow, alCat("|", head))), ctx) })
				},
			)
		},
	)
}

// Fails closed when one impl's target type implements the trait but not every supertrait the trait requires.
func xaTrChkSuperList(ss any, rec any, ctx any) any {
	if (ss == nil) {
		return true
	} else if alTruthy(xaTrSuperOkP(alHead(ss), rec, ctx)) {
		return xaTrChkSuperList(alTail(ss), rec, ctx)
	} else {
		panic(alCat("Impl error: type ", alCat(nth(3, rec), alCat(" must implement supertrait ", alCat(xaTrTraitDisp(alHead(ss), ctx), alCat(" required by ", nth(1, rec)))))))
	}
}

// Tests one supertrait obligation of one impl. A concrete impl asks only whether its target implements the
// supertrait; a parameterized impl is held to the same obligation structurally, over its whole constructor.
func xaTrSuperOkP(slow any, rec any, ctx any) any {
	ty := nth(2, rec)
	cps := xaNthSafe(4, rec)
	if (cps == nil) {
		return xaTrHasAnyImplP(slow, ty, ctx)
	} else {
		return xaTrPsuperOkP(slow, ty, cps, ctx)
	}
}

// Tests the supertrait obligation of a parameterized impl `(impl ((a Bounds) ...) (Trait (C a ...)) ...)`.
// A concrete impl of the exact target satisfies it; otherwise the supertrait needs a parameterized impl of
// the same constructor whose own element constraints this impl's bounds already entail. That is what rejects
// `(impl (a) (Ord (list a)) ...)` beside `(impl ((a Eq)) (Eq (list a)) ...)`: the unconstrained `a` cannot
// promise the `Eq a` the supertrait's impl demands, so no `Eq (list a)` exists for every `a`.
func xaTrPsuperOkP(slow any, ty any, cps any, ctx any) any {
	ident := xaTrTyIdent(ty)
	head := func() any { if (pairp(ty) && alTruthy(xaProperListP(ty))) { return xaTrTyHead(ty) }; return nil }()
	hit := func() any { if (head == nil) { return nil }; return xaAvlGet(alCat("p:", alCat(slow, alCat("|", head))), ctx) }()
	if (alTruthy(ident) && alTruthy(xaSbHasP(alCat("i:", alCat(slow, alCat("|", ident))), ctx))) {
		return true
	} else if (hit == nil) {
		return nil
	} else {
		return xaTrEntailArgs(nth(0, alTail(hit)), alTail(ty), cps, ctx)
	}
}

// Tests that every element constraint the supertrait's parameterized impl places on its type argument in one
// position is already carried by the bound this impl declares on the parameter in that position.
func xaTrEntailArgs(stps any, targs any, cps any, ctx any) any {
	if (stps == nil) {
		return true
	} else if (pairp(targs) == nil) {
		return nil
	} else if alTruthy(xaTrEntailOne(alTail(alHead(stps)), alHead(targs), cps, ctx)) {
		return xaTrEntailArgs(alTail(stps), alTail(targs), cps, ctx)
	} else {
		return nil
	}
}

// Tests that the bounds this impl declares on one of its type parameters cover every trait `need` lists, the
// supertrait closure of those bounds included.
func xaTrEntailOne(need any, a any, cps any, ctx any) any {
	nm := func() any { if (symbolp(a) && (!(a == nil))) { return stringDowncase(alStr(a)) }; return nil }()
	hit := func() any { if (nm == nil) { return nil }; return xaTrCpAssoc(nm, cps) }()
	have := func() any { if (hit == nil) { return nil }; return xaTrLowList(xaTrCloseBounds(alTail(hit), ctx), nil) }()
	return xaTrTraitsCoverP(xaTrLowList(need, nil), have)
}

// The `(name . bounds)` entry one type parameter has in a constraint list, or nil when it is not there.
func xaTrCpAssoc(nm any, cps any) any {
	if (cps == nil) {
		return nil
	} else if alEqual(nm, alHead(alHead(cps))) {
		return alHead(cps)
	} else {
		return xaTrCpAssoc(nm, alTail(cps))
	}
}

// Tests that every lowercase trait name of `need` occurs in `have`.
func xaTrTraitsCoverP(need any, have any) any {
	if (need == nil) {
		return true
	} else if alTruthy(xaTrEffMemberP(alHead(need), have)) {
		return xaTrTraitsCoverP(alTail(need), have)
	} else {
		return nil
	}
}

// Checks the supertrait obligation of every impl the unit lowered, concrete and parameterized alike. It runs
// once the whole top level is lowered, so an `(impl (Eq T) ...)` may be written after the `(impl (Ord T) ...)`
// whose supertrait it satisfies, and a parameterized target is satisfied by a parameterized supertrait impl of
// the same constructor.
func xaTrChkSupers(notes any, ctx any) any {
	if (notes == nil) {
		return true
	} else {
		_c := xaTrChkSuperList(xaTrAllSupers(nth(0, alHead(notes)), ctx), alHead(notes), ctx)
		return xaTrChkSupers(alTail(notes), ctx)
	}
}

// Pass A entry point: `(forms . ctx)` with traits validated, impls lowered and declarations removed.
func xaTrPassA(forms any, seedctx any) any {
	_rsv := xaTrChkReserved(forms)
	ctx0 := xaTrAliasEnv(forms, seedctx)
	r := xaTrLowerLoop(forms, xaTrCollectTraits(forms, xaTrCollectTypes(forms, ctx0)), nil)
	_sup := xaTrChkSupers(xaTrImplNotes(alTail(r)), alTail(r))
	return r
}

// Renders one trait method as its metadata tuple `(<method> ((<param> <type>) ...) <ret> (<effect> ...))`, with a
// fifth `((requires ...) (ensures ...) ...)` slot when the method declares contracts, so an impl in a sibling
// unit carries the trait's contracts exactly as an impl in the declaring unit does.
func xaTrMetaMethods(recs any, acc any) any {
	if (recs == nil) {
		return reverse(acc)
	} else {
		r := alHead(recs)
		ctrs := xaNthSafe(6, r)
		base := []any{nth(1, r), xaTrMetaParams(nth(2, r), nil), nth(3, r), nth(4, r)}
		return xaTrMetaMethods(
			alTail(recs),
			alCons(func() any { if (ctrs == nil) { return base }; return xaAppendFast(base, []any{ctrs}) }(), acc),
		)
	}
}

// Renders a trait method's parameters as `(<name> <type>)` lists, the one shape the XIF1 line protocol, the
// linker's validator and `xa-tr-seed-params` all agree on (the trait table's own `(name . type)` pairs never
// cross a unit boundary).
func xaTrMetaParams(ps any, acc any) any {
	if (pairp(ps) == nil) {
		return reverse(acc)
	} else {
		return xaTrMetaParams(alTail(ps), alCons([]any{alHead(alHead(ps)), alTail(alHead(ps))}, acc))
	}
}

// Rebuilds the `(name . type)` parameter pairs of a seeded trait method from its metadata tuple.
func xaTrSeedParams(ps any, acc any) any {
	if (pairp(ps) == nil) {
		return reverse(acc)
	} else {
		return xaTrSeedParams(alTail(ps), alCons(alCons(nth(0, alHead(ps)), nth(1, alHead(ps))), acc))
	}
}

// Metadata record of one trait the unit declares itself, read back from the validated trait table. A trait
// with supertraits carries them in a sixth slot, so a sibling unit's `(impl (Ord T) ...)` is held to the same
// supertrait obligation as one written beside the declaration; a trait with none keeps the five-slot record.
func xaTrTraitMeta(tlow any, ctx any) any {
	hit := xaAvlGet(alCat("t:", tlow), ctx)
	if (hit == nil) {
		return nil
	} else {
		v := alTail(hit)
		sup := xaNthSafe(3, v)
		base := []any{alSym("__xa_trait_meta"), tlow, nth(0, v), nth(1, v), xaTrMetaMethods(nth(2, v), nil)}
		if (sup == nil) {
			return base
		} else {
			return xaAppendFast(base, []any{sup})
		}
	}
}

// Metadata record of one impl the unit provides, naming each method it defines under the shared mangling contract,
// read from the impl block itself rather than the trait table. A parameterized impl passes its type-parameter list as `bp`: its record names the target CONSTRUCTOR, lists the `__xat_bimpl_` templates and carries a fifth constraint slot, so the linker rejects two units implementing one trait for one whole constructor.
func xaTrImplMeta(f any, tlow any, tylow any, bp any) any {
	ms := func() any {
		if (tylow == nil) {
			return nil
		} else {
			return xaTrImplMetaMethods(
				func() any { if alTruthy(bp) { return alTail(alTail(alTail(f))) }; return alTail(alTail(f)) }(),
				tlow,
				tylow,
				bp,
				nil,
			)
		}
	}()
	if (ms == nil) {
		return nil
	} else if alTruthy(bp) {
		return []any{alSym("__xa_impl_meta"), tlow, tylow, ms, xaTrBimplCons(bp, nil)}
	} else {
		return []any{alSym("__xa_impl_meta"), tlow, tylow, ms}
	}
}

// Collects the `(<method> <mangled>)` pairs of the methods one impl block defines.
func xaTrImplMetaMethods(ds any, tlow any, tylow any, bp any, acc any) any {
	if (pairp(ds) == nil) {
		return reverse(acc)
	} else {
		d := alHead(ds)
		nm := func() any {
			if (pairp(d) &&
				symbolp(alHead(d)) &&
				pairp(alTail(d)) &&
				symbolp(nth(1, d)) &&
				alTruthy(xaStrIn(stringDowncase(alStr(alHead(d))), "def", "defun"))) {
				return xaTrBaseName(stringDowncase(alStr(nth(1, d))))
			} else {
				return nil
			}
		}()
		return xaTrImplMetaMethods(
			alTail(ds),
			tlow,
			tylow,
			bp,
			func() any {
				if (nm == nil) {
					return acc
				} else {
					return alCons([]any{
						nm,
						func() any { if alTruthy(bp) { return xaTrBimplName(tlow, xaTrZenc(tylow), nm) }; return xaTrImplName(tlow, tylow, nm) }(),
					}, acc)
				}
			}(),
		)
	}
}

// Walks the unit's own top level, emitting one metadata record per `trait` and per `impl` it declares. A trait
// or impl seeded from a sibling's interface is deliberately not re-emitted: exactly one unit owns each, which
// is what lets the linker reject a duplicate across units.
func xaTrMetasLoop(forms any, ctx any, acc any) any {
	if (forms == nil) {
		return reverse(acc)
	} else {
		f := alHead(forms)
		if (pairp(f) && symbolp(alHead(f)) && pairp(alTail(f))) {
			hn := stringDowncase(alStr(alHead(f)))
			hdr := nth(1, f)
			hok := (pairp(hdr) && symbolp(alHead(hdr)))
			if (alEqual(hn, "trait") && alTruthy(hok)) {
				return xaTrMetasLoop(
					alTail(forms),
					ctx,
					xaTrConsMeta(xaTrTraitMeta(stringDowncase(alStr(alHead(hdr))), ctx), acc),
				)
			} else if alEqual(hn, "impl") {
				return xaTrMetasLoop(alTail(forms), ctx, xaTrConsMeta(xaTrImplAnyMeta(f, hdr), acc))
			} else {
				return xaTrMetasLoop(alTail(forms), ctx, acc)
			}
		} else {
			return xaTrMetasLoop(alTail(forms), ctx, acc)
		}
	}
}

// Accumulates one metadata record, dropping the nil a malformed declaration yields (the unit's own compile
// reports it; interface derivation never turns a diagnostic into a crash).
func xaTrConsMeta(m any, acc any) any {
	if (m == nil) {
		return acc
	} else {
		return alCons(m, acc)
	}
}

// Exposes a unit's own trait and impl metadata for cross-unit seeding, nil for the common unit that declares
// neither. `xa-xao-iface` emits each record as an XIF1 `M` line.
func xaTrMetas(forms any) any {
	if (xaTrDeclP(forms) == nil) {
		return nil
	} else {
		return xaTrMetasLoop(forms, xaTrCollectTraits(forms, xaTrAliasEnv(forms, nil)), nil)
	}
}

// Cheap gate: does the unit declare any `trait` or `impl` of its own?
func xaTrDeclP(forms any) any {
	if (forms == nil) {
		return nil
	} else if (pairp(alHead(forms)) &&
		symbolp(alHead(alHead(forms))) &&
		pairp(alTail(alHead(forms))) &&
		alTruthy(xaStrIn(stringDowncase(alStr(alHead(alHead(forms)))), "trait", "impl"))) {
		return true
	} else {
		return xaTrDeclP(alTail(forms))
	}
}

// Rebuilds the trait table of a sibling unit from its `__xa_trait_meta` records, the supertraits of its
// optional sixth slot included, so a supertrait obligation a sibling unit declared is enforced on an impl
// written here exactly as on one written beside the declaration.
func xaTrSeedTrait(f any, ctx any) any {
	tlow := nth(1, f)
	recs := xaTrSeedMethods(nth(4, f), nth(3, f), nil)
	sup := xaTrSeedSupers(xaNthSafe(5, f), nil)
	ctx1 := xaAvlPut(alCat("t:", tlow), []any{nth(2, f), nth(3, f), recs, sup}, ctx)
	return xaTrAddMethods(recs, tlow, ctx1)
}

// Lowercases the supertrait names of a seeded trait record; the trait table holds every trait name lowercased.
func xaTrSeedSupers(ss any, acc any) any {
	if (pairp(ss) == nil) {
		return reverse(acc)
	} else if stringp(alHead(ss)) {
		return xaTrSeedSupers(alTail(ss), alCons(stringDowncase(alHead(ss)), acc))
	} else {
		return xaTrSeedSupers(alTail(ss), acc)
	}
}

// Rebuilds the method records of a seeded trait, recomputing each dispatch index and keeping the contracts its
// optional fifth slot carries.
func xaTrSeedMethods(ms any, tp any, acc any) any {
	if (ms == nil) {
		return reverse(acc)
	} else {
		m := alHead(ms)
		ps := xaTrSeedParams(nth(1, m), nil)
		return xaTrSeedMethods(
			alTail(ms),
			tp,
			alCons([]any{
				stringDowncase(nth(0, m)),
				nth(0, m),
				ps,
				nth(2, m),
				nth(3, m),
				xaTrDispIdx(ps, tp, 0),
				xaNthSafe(4, m),
			}, acc),
		)
	}
}

// Registers one seeded `__xa_impl_meta` record so its methods dispatch like a local impl. Seeded impls always name a
// plain type, so the mangled component is that name's own z-encoding; a 5-slot blanket-impl coherence record names a constructor, not a type, and seeds nothing (the linker alone enforces it).
func xaTrSeedImpl(f any, ctx any) any {
	trhit := xaAvlGet(alCat("t:", nth(1, f)), ctx)
	if ((trhit == nil) || alEqual(xaListLen(f), 5)) {
		return ctx
	} else {
		return xaTrRegImplMethods(
			nth(2, alTail(trhit)),
			nth(1, f),
			nth(2, f),
			xaTrZenc(nth(2, f)),
			xaAvlPut(alCat("i:", alCat(nth(1, f), alCat("|", nth(2, f)))), nth(2, f), ctx),
		)
	}
}

// Tests whether a metadata slot holds a non-empty string, the shape every name slot of a trait or impl record
// must take before it may seed this unit's trait table.
func xaTrMetaStrP(x any) any {
	return (stringp(x) && (alLen(x) > 0))
}

// Validates the `(("<param>" <type>) ...)` parameter list of one seeded trait method.
func xaTrValidParamsP(ps any) any {
	if (ps == nil) {
		return true
	} else if (pairp(ps) == nil) {
		return nil
	} else if (pairp(alHead(ps)) &&
		alTruthy(xaProperListP(alHead(ps))) &&
		alEqual(xaListLen(alHead(ps)), 2) &&
		alTruthy(xaTrMetaStrP(alHead(alHead(ps))))) {
		return xaTrValidParamsP(alTail(ps))
	} else {
		return nil
	}
}

// Validates the effect clause of one seeded trait method: a list of lowercase effect names.
func xaTrValidEffsP(es any) any {
	if (es == nil) {
		return true
	} else if (pairp(es) == nil) {
		return nil
	} else if alTruthy(xaTrMetaStrP(alHead(es))) {
		return xaTrValidEffsP(alTail(es))
	} else {
		return nil
	}
}

// Validates the optional contract slot of a seeded trait method: a non-empty proper list of `requires` / `ensures`
// / `decreases` clauses, each a proper list with at least one predicate.
func xaTrValidCtrsP(cs any) any {
	if (cs == nil) {
		return true
	} else if (pairp(cs) == nil) {
		return nil
	} else if (pairp(alHead(cs)) &&
		alTruthy(xaProperListP(alHead(cs))) &&
		symbolp(alHead(alHead(cs))) &&
		pairp(alTail(alHead(cs))) &&
		alTruthy(xaStrIn(stringDowncase(alStr(alHead(alHead(cs)))), "requires", "ensures", "decreases"))) {
		return xaTrValidCtrsP(alTail(cs))
	} else {
		return nil
	}
}

// Validates the optional supertrait slot of a seeded `__xa_trait_meta` record: a proper list of non-empty
// trait names. It mirrors `xal-xif-trait-supers-p` in `tools/xa_xao_linker.aln` exactly, so both ends of the
// XIF1 interface accept the same records.
func xaTrValidSupersP(ss any) any {
	if (ss == nil) {
		return true
	} else if (pairp(ss) == nil) {
		return nil
	} else if alTruthy(xaTrMetaStrP(alHead(ss))) {
		return xaTrValidSupersP(alTail(ss))
	} else {
		return nil
	}
}

// Validates the method list of a seeded `__xa_trait_meta` record (four slots, or five with contracts).
func xaTrValidMethodsP(ms any) any {
	if (ms == nil) {
		return true
	} else if (pairp(ms) == nil) {
		return nil
	} else if (pairp(alHead(ms)) &&
		alTruthy(xaProperListP(alHead(ms))) &&
		(alEqual(xaListLen(alHead(ms)), 4) ||
			(alEqual(xaListLen(alHead(ms)), 5) &&
				pairp(nth(4, alHead(ms))) &&
				alTruthy(xaTrValidCtrsP(nth(4, alHead(ms)))))) &&
		alTruthy(xaTrMetaStrP(nth(0, alHead(ms)))) &&
		alTruthy(xaTrValidParamsP(nth(1, alHead(ms)))) &&
		(!(nth(2, alHead(ms)) == nil)) &&
		alTruthy(xaTrValidEffsP(nth(3, alHead(ms))))) {
		return xaTrValidMethodsP(alTail(ms))
	} else {
		return nil
	}
}

// Validates the `(("<method>" "<mangled>") ...)` list of a seeded `__xa_impl_meta` record.
func xaTrValidImplMethodsP(ms any) any {
	if (ms == nil) {
		return true
	} else if (pairp(ms) == nil) {
		return nil
	} else if (pairp(alHead(ms)) &&
		alTruthy(xaProperListP(alHead(ms))) &&
		alEqual(xaListLen(alHead(ms)), 2) &&
		alTruthy(xaTrMetaStrP(nth(0, alHead(ms)))) &&
		alTruthy(xaTrMetaStrP(nth(1, alHead(ms))))) {
		return xaTrValidImplMethodsP(alTail(ms))
	} else {
		return nil
	}
}

// Tests whether a sibling unit's interface record is a well-formed trait or impl record; `xa-xao-chk-ifitems`
// fails closed on anything else, so `xa-tr-seed-ctx` only ever walks shapes it can trust. The checks mirror
// `xal-xif-valid-meta-p` in `tools/xa_xao_linker.aln` exactly, so both ends accept the same records.
func xaTrValidMetaP(m any) any {
	h := stringDowncase(alStr(alHead(m)))
	if alEqual(h, "__xa_trait_meta") {
		return alAnd(
			xaProperListP(m),
			func() any {
				return alAnd(
					(xaListLen(m) >= 5),
					func() any {
						return alAnd(
							(xaListLen(m) <= 6),
							func() any {
								return alAnd(
									xaTrMetaStrP(nth(1, m)),
									func() any {
										return alAnd(
											xaTrMetaStrP(nth(2, m)),
											func() any {
												return alAnd(
													xaTrMetaStrP(nth(3, m)),
													func() any {
														return alAnd(
															pairp(nth(4, m)),
															func() any {
																return alAnd(
																	xaProperListP(nth(4, m)),
																	func() any {
																		return alAnd(
																			xaTrValidMethodsP(nth(4, m)),
																			func() any {
																				return alOr(
																					alEqual(xaListLen(m), 5),
																					func() any {
																						return alAnd(xaProperListP(nth(5, m)), func() any { return xaTrValidSupersP(nth(5, m)) })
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
	} else if alEqual(h, "__xa_impl_meta") {
		return alAnd(
			xaProperListP(m),
			func() any {
				return alAnd(
					(xaListLen(m) >= 4),
					func() any {
						return alAnd(
							(xaListLen(m) <= 5),
							func() any {
								return alAnd(
									xaTrMetaStrP(nth(1, m)),
									func() any {
										return alAnd(
											xaTrMetaStrP(nth(2, m)),
											func() any {
												return alAnd(
													pairp(nth(3, m)),
													func() any {
														return alAnd(
															xaProperListP(nth(3, m)),
															func() any {
																return alAnd(
																	xaTrValidImplMethodsP(nth(3, m)),
																	func() any {
																		return alOr(alEqual(xaListLen(m), 4), func() any { return xaTrValidImplConsP(nth(4, m)) })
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

// Seeds the trait table from a sibling unit's interface metadata before Pass A validates this unit, stashing the
// interface forms themselves so `xa-tr-alias-env` can read the type aliases they export.
func xaTrSeedCtx(forms any, ctx any) any {
	return xaTrSeedLoop(forms, xaAvlPut(" ?ifm", forms, ctx))
}

// Records the variant constructors of a sibling ADT (`(("<variant>" tag (field ...) ...) ...)` of its
// `__xa_data_meta`) so a constructor call there infers the data type, as for a local `data` declaration.
func xaTrSeedVariants(vs any, tlow any, ctx any) any {
	if (pairp(vs) == nil) {
		return ctx
	} else if (pairp(alHead(vs)) && stringp(alHead(alHead(vs)))) {
		return xaTrSeedVariants(
			alTail(vs),
			tlow,
			xaAvlPut(alCat("var:", stringDowncase(alHead(alHead(vs)))), tlow, ctx),
		)
	} else {
		return xaTrSeedVariants(alTail(vs), tlow, ctx)
	}
}

// Seeds the trait table with every trait and impl the sibling interface exports, and with the struct and ADT types
// its `__xa_struct_meta` / `__xa_data_meta` records declare, so this unit may implement a trait for a sibling's type.
func xaTrSeedLoop(forms any, ctx any) any {
	if (forms == nil) {
		return ctx
	} else {
		f := alHead(forms)
		if (pairp(f) && symbolp(alHead(f)) && pairp(alTail(f))) {
			hn := stringDowncase(alStr(alHead(f)))
			if alEqual(hn, "__xa_trait_meta") {
				return xaTrSeedLoop(alTail(forms), xaTrSeedTrait(f, ctx))
			} else if alEqual(hn, "__xa_impl_meta") {
				return xaTrSeedLoop(alTail(forms), xaTrSeedImpl(f, ctx))
			} else if (alEqual(hn, "__xa_struct_meta") && stringp(nth(1, f))) {
				low := stringDowncase(nth(1, f))
				return xaTrSeedLoop(
					alTail(forms),
					xaAvlPut(alCat("mk:make-", low), low, xaAvlPut(alCat("ty:", low), low, ctx)),
				)
			} else if (alEqual(hn, "__xa_data_meta") && stringp(nth(1, f))) {
				low := stringDowncase(nth(1, f))
				return xaTrSeedLoop(
					alTail(forms),
					xaTrSeedVariants(
						func() any { if pairp(alTail(alTail(alTail(f)))) { return nth(3, f) }; return nil }(),
						low,
						xaAvlPut(alCat("ty:", low), low, ctx),
					),
				)
			} else {
				return xaTrSeedLoop(alTail(forms), ctx)
			}
		} else {
			return xaTrSeedLoop(alTail(forms), ctx)
		}
	}
}

// Returns the recorded gradual type of a local binding, or nil when it is unknown.
func xaTrEnvTy(nm any, env any) any {
	hit := xaAvlGet(nm, env)
	if (hit == nil) {
		return nil
	} else {
		return alTail(hit)
	}
}

// Tests whether a name is bound by an enclosing parameter, `let` or `lambda` binder, which shadows
// both trait methods and constrained generics in head position.
func xaTrEnvHasP(nm any, env any) any {
	return (!(xaAvlGet(nm, env) == nil))
}

// Rejects a local binder taking a reserved `__xat_` name: locals shadow globals in head position, so such a
// binder would capture the impl helper or specialization calls Pass B writes inside its scope.
func xaTrChkLocal(nm any) any {
	if alTruthy(xaTrReservedNameP(nm)) {
		panic(alCat("Trait error: forbidden internal compiler name ", alCat(nm, ": the __xat_ prefix is reserved for trait lowering")))
	} else {
		return nm
	}
}

// Binds every parameter of a definition or lambda to its declared type for call-site inference.
func xaTrParamsEnv(ps any, env any) any {
	if (pairp(ps) == nil) {
		return env
	} else {
		p := alHead(ps)
		nm := func() any {
			if symbolp(p) {
				return xaTrChkLocal(stringDowncase(alStr(p)))
			} else if (pairp(p) && symbolp(alHead(p))) {
				return xaTrChkLocal(stringDowncase(alStr(alHead(p))))
			} else {
				return nil
			}
		}()
		ty := func() any { if (pairp(p) && pairp(alTail(p))) { return nth(1, p) }; return nil }()
		return xaTrParamsEnv(
			alTail(ps),
			func() any { if (nm == nil) { return env }; return xaAvlPut(nm, ty, env) }(),
		)
	}
}

// Binds every symbol of a `match` pattern as an unknown local so pattern binders shadow trait methods.
func xaTrPatEnv(stk any, env any) any {
	if (stk == nil) {
		return env
	} else {
		x := alHead(stk)
		rem := alTail(stk)
		if (x == nil) {
			return xaTrPatEnv(rem, env)
		} else if symbolp(x) {
			return xaTrPatEnv(rem, xaAvlPut(xaTrChkLocal(stringDowncase(alStr(x))), nil, env))
		} else if pairp(x) {
			return xaTrPatEnv(alCons(alHead(x), alCons(alTail(x), rem)), env)
		} else {
			return xaTrPatEnv(rem, env)
		}
	}
}

// Type arguments a scrutinee type supplies to its own declared type parameters: `(Box i64)` at owner `box`
// yields `(i64)`, a bare `Box` or an unrelated type yields nil, leaving every parameter unbound.
func xaTrTyArgs(ty any, owner any) any {
	if (pairp(ty) &&
		alTruthy(xaProperListP(ty)) &&
		symbolp(alHead(ty)) &&
		alEqual(stringDowncase(alStr(alHead(ty))), owner)) {
		return alTail(ty)
	} else {
		return nil
	}
}

// Binds a user type's declared parameters to the scrutinee's type arguments, stopping at the shorter list.
func xaTrBindTyArgs(tps any, tys any, acc any) any {
	if ((pairp(tps) == nil) || (pairp(tys) == nil)) {
		return acc
	} else {
		return xaTrBindTyArgs(alTail(tps), alTail(tys), xaAvlPut(alHead(tps), alHead(tys), acc))
	}
}

// Tests whether a call head reads a vector slot, the shape the ADT `match` expansion emits for a field.
func xaTrVecrefHeadP(hn any) any {
	return xaStrIn(hn, "vec-ref", "__xa_b_vec-ref")
}

// Lowercase name of the variable a constant-index vector read targets, or nil for any other expression.
func xaTrVecrefVar(e any) any {
	if (pairp(e) &&
		symbolp(alHead(e)) &&
		alTruthy(xaProperListP(e)) &&
		alTruthy(xaTrVecrefHeadP(stringDowncase(alStr(alHead(e))))) &&
		pairp(alTail(e)) &&
		symbolp(nth(1, e)) &&
		(!(nth(1, e) == nil)) &&
		pairp(alTail(alTail(e))) &&
		numberp(nth(2, e)) &&
		(f64p(nth(2, e)) == nil)) {
		return stringDowncase(alStr(nth(1, e)))
	} else {
		return nil
	}
}

// Scrutinee variable of the tag-extraction expression the ADT `match` expansion puts in `case` key position
// (`(if (and (vecp v) ...) (vec-ref v 0) -1)`), or nil for an ordinary `case`.
func xaTrCaseTagVar(e any) any {
	if (pairp(e) &&
		symbolp(alHead(e)) &&
		alEqual(stringDowncase(alStr(alHead(e))), "if") &&
		pairp(alTail(e)) &&
		pairp(alTail(alTail(e)))) {
		v := xaTrVecrefVar(nth(2, e))
		if (alTruthy(v) && alEqual(nth(2, nth(2, e)), 0)) {
			return v
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Extends a `case` arm's environment with the single ADT tag it selects, under a key no source name can take.
func xaTrCaseArmEnv(sv any, keys any, env any) any {
	if (alTruthy(sv) &&
		pairp(keys) &&
		alTruthy(xaProperListP(keys)) &&
		numberp(alHead(keys)) &&
		(f64p(alHead(keys)) == nil) &&
		(alTail(keys) == nil)) {
		return xaAvlPut(alCat(" ?tag:", sv), alHead(keys), env)
	} else {
		return env
	}
}

// Lowercase name of a metadata entry's variant, which arrives as a string or a symbol.
func xaTrNameLow(x any) any {
	if (x == nil) {
		return nil
	} else if stringp(x) {
		return stringDowncase(x)
	} else if symbolp(x) {
		return stringDowncase(alStr(x))
	} else {
		return nil
	}
}

// Declared field types of one variant of an expanded `__xa_data_meta`, by variant name.
func xaTrRawvarTys(vname any, rvs any) any {
	if (pairp(rvs) == nil) {
		return nil
	} else if (pairp(alHead(rvs)) && alEqual(xaTrNameLow(alHead(alHead(rvs))), vname)) {
		return alTail(alHead(rvs))
	} else {
		return xaTrRawvarTys(vname, alTail(rvs))
	}
}

// Normalizes a metadata type-parameter list into lowercase names.
func xaTrMetaTps(xs any, acc any) any {
	if (pairp(xs) == nil) {
		return reverse(acc)
	} else {
		return xaTrMetaTps(alTail(xs), alCons(xaTrNameLow(alHead(xs)), acc))
	}
}

// Records `(owner tparams field-types)` under each variant's runtime tag.
func xaTrAddVtags(vm any, rvs any, owner any, tps any, ctx any) any {
	if (pairp(vm) == nil) {
		return ctx
	} else {
		ve := alHead(vm)
		vname := func() any { if pairp(ve) { return xaTrNameLow(nth(0, ve)) }; return nil }()
		tag := func() any { if (pairp(ve) && pairp(alTail(ve)) && numberp(nth(1, ve)) && (f64p(nth(1, ve)) == nil)) { return nth(1, ve) }; return nil }()
		return xaTrAddVtags(
			alTail(vm),
			rvs,
			owner,
			tps,
			func() any { if ((vname == nil) || (tag == nil)) { return ctx }; return xaAvlPut(alCat("vtag:", alStr(tag)), []any{owner, tps, xaTrRawvarTys(vname, rvs)}, ctx) }(),
		)
	}
}

// Indexes one expanded `__xa_data_meta` by variant tag, the only handle Pass B has on a lowered ADT pattern,
// and by owning type so a field read the arm's tag does not cover can still resolve when every variant
// declares the same type there (always so for the single-variant ADTs a nested pattern leaves untagged).
func xaTrCollectDmeta(f any, ctx any) any {
	owner := xaTrNameLow(nth(1, f))
	tps := xaTrMetaTps(
		func() any { if pairp(alTail(alTail(alTail(alTail(alTail(f)))))) { return nth(5, f) }; return nil }(),
		nil,
	)
	rvs := func() any { if pairp(alTail(alTail(alTail(alTail(alTail(alTail(f))))))) { return nth(6, f) }; return nil }()
	if (owner == nil) {
		return ctx
	} else {
		return xaTrAddVtags(
			nth(3, f),
			rvs,
			owner,
			tps,
			xaAvlPut(alCat("dv:", owner), []any{tps, xaTrRawvarList(rvs, nil)}, ctx),
		)
	}
}

// Field-type lists of every variant of an expanded `__xa_data_meta`, in declaration order.
func xaTrRawvarList(rvs any, acc any) any {
	if (pairp(rvs) == nil) {
		return reverse(acc)
	} else {
		return xaTrRawvarList(
			alTail(rvs),
			alCons(func() any { if pairp(alHead(rvs)) { return alTail(alHead(rvs)) }; return nil }(), acc),
		)
	}
}

// Collects every expanded ADT's variant tags before Pass B rewrites the program.
func xaTrCollectDmetas(forms any, ctx any) any {
	if (forms == nil) {
		return ctx
	} else {
		f := alHead(forms)
		if (pairp(f) &&
			symbolp(alHead(f)) &&
			pairp(alTail(f)) &&
			stringp(nth(1, f)) &&
			alEqual(stringDowncase(alStr(alHead(f))), "__xa_data_meta") &&
			pairp(alTail(alTail(alTail(f))))) {
			return xaTrCollectDmetas(alTail(forms), xaTrCollectDmeta(f, ctx))
		} else {
			return xaTrCollectDmetas(alTail(forms), ctx)
		}
	}
}

// Lowercase head name of a type expression: `box` for both `Box` and `(Box i64)`.
func xaTrTyHead(ty any) any {
	if (ty == nil) {
		return nil
	} else if symbolp(ty) {
		return stringDowncase(alStr(ty))
	} else if (pairp(ty) && symbolp(alHead(ty)) && (!(alHead(ty) == nil))) {
		return stringDowncase(alStr(alHead(ty)))
	} else {
		return nil
	}
}

// Field type every variant declares at index `i`, or nil when one lacks that field or they disagree.
func xaTrCommonFieldTy(vs any, i any, cur any, first any) any {
	if (pairp(vs) == nil) {
		if alTruthy(first) {
			return nil
		} else {
			return cur
		}
	} else {
		fty := xaNthSafe(i, alHead(vs))
		if (fty == nil) {
			return nil
		} else if ((first == nil) && (alEqual(xaTrTyKey(fty), xaTrTyKey(cur)) == nil)) {
			return nil
		} else {
			return xaTrCommonFieldTy(alTail(vs), i, fty, nil)
		}
	}
}

// `(owner tparams field-type)` of the field at index `i` of the variant the arm's tag selected.
func xaTrVtagField(vt any, i any) any {
	fty := xaNthSafe(i, nth(2, vt))
	if (fty == nil) {
		return nil
	} else {
		return []any{nth(0, vt), nth(1, vt), fty}
	}
}

// The same, resolved from the scrutinee's own ADT type when every variant agrees at index `i`.
func xaTrDvField(owner any, i any, ctx any) any {
	h := func() any { if (owner == nil) { return nil }; return xaAvlGet(alCat("dv:", owner), ctx) }()
	if (h == nil) {
		return nil
	} else {
		fty := xaTrCommonFieldTy(nth(1, alTail(h)), i, nil, true)
		if (fty == nil) {
			return nil
		} else {
			return []any{owner, nth(0, alTail(h)), fty}
		}
	}
}

// Type of the ADT field a lowered `match` arm reads with `(vec-ref <scrutinee> <k>)`: the arm's tag names the
// variant and the scrutinee's own type supplies its type arguments. nil whenever the shape, the variant or
// the instantiation is unknown, which leaves the binding untyped exactly as before.
func xaTrAdtFieldTy(e any, env any, ctx any) any {
	v := xaTrVecrefVar(e)
	i := func() any { if (v == nil) { return -1 }; return (nth(2, e) - 1) }()
	if (i < 0) {
		return nil
	} else {
		vty := xaTrEnvTy(v, env)
		th := xaAvlGet(alCat(" ?tag:", v), env)
		vt := func() any { if (th == nil) { return nil }; return xaAvlGet(alCat("vtag:", alStr(alTail(th))), ctx) }()
		fr := func() any { if (vt == nil) { return xaTrDvField(xaTrTyHead(vty), i, ctx) }; return xaTrVtagField(alTail(vt), i) }()
		if (fr == nil) {
			return nil
		} else {
			tps := nth(1, fr)
			return xaTrInstTy(
				nth(2, fr),
				xaTrBindTyArgs(tps, xaTrTyArgs(vty, nth(0, fr)), nil),
				xaStrListToAvl(tps, nil),
			)
		}
	}
}

// Keeps the type parameters of `tpset` that `tyenv` leaves unbound.
func xaTrUnboundLoop(ks any, tyenv any, acc any) any {
	if (ks == nil) {
		return acc
	} else if (xaAvlGet(alHead(ks), tyenv) == nil) {
		return xaTrUnboundLoop(alTail(ks), tyenv, xaAvlPut(alHead(ks), true, acc))
	} else {
		return xaTrUnboundLoop(alTail(ks), tyenv, acc)
	}
}

// Instantiates a declared type over its own type parameters `tpset` bound by `tyenv`, or nil when it mentions a
// parameter that stays unbound. Openness is decided before substitution, so an argument type that is one of
// the caller's own type variables (a constrained generic's template check, where `a` may meet an ADT's `a`) is
// never mistaken for an unbound parameter of the callee.
func xaTrInstTy(raw any, tyenv any, tpset any) any {
	if alTruthy(xaTrTyOpenP(raw, xaTrUnboundLoop(xaAvlKeysStk([]any{tpset}, nil), tyenv, nil))) {
		return nil
	} else {
		return xaTrSubstEnv(raw, tyenv)
	}
}

// Joins the result types of two branches: identical types survive, anything else widens to unknown.
func xaTrJoinTy(a any, b any) any {
	if (a == nil) {
		return nil
	} else if (b == nil) {
		return nil
	} else if alEqual(xaTrTyKey(a), xaTrTyKey(b)) {
		return a
	} else {
		return nil
	}
}

// Type of a quoted datum, so dispatch resolves on quoted literal arguments too. `'t` is the boolean `t` and types
// as `bool`, exactly as the typechecker (`xa-gtyp-quote-eval`) and the evaluator see it, never as `sym`.
func xaTrQuoteTy(args any) any {
	if (pairp(args) == nil) {
		return nil
	} else {
		q := alHead(args)
		if (q == nil) {
			return nil
		} else if alEq(q, true) {
			return alSym("bool")
		} else if stringp(q) {
			return alSym("str")
		} else if f64p(q) {
			return alSym("f64")
		} else if numberp(q) {
			if alTruthy(xaFixnumFits(q)) {
				return alSym("i64")
			} else {
				return nil
			}
		} else if symbolp(q) {
			return alSym("sym")
		} else {
			return nil
		}
	}
}

// Element type of a `(list T)`, `(vec T)`, `(vec T N)` or `(pvec T)` container, used to see through `car` and
// every constant-index element read. A fixed-size `(vec T N)` carries the same element type as `(vec T)`.
func xaTrElemTy(ty any) any {
	if (pairp(ty) &&
		alTruthy(xaProperListP(ty)) &&
		symbolp(alHead(ty)) &&
		alTruthy(xaStrIn(stringDowncase(alStr(alHead(ty))), "list", "vec", "pvec")) &&
		(alEqual(xaListLen(ty), 2) ||
			(alEqual(xaListLen(ty), 3) && alEqual(stringDowncase(alStr(alHead(ty))), "vec")))) {
		return nth(1, ty)
	} else {
		return nil
	}
}

// Component types of a positionally typed container: the two sides of a `(pair A B)` or the slots of a
// `(tuple T0 T1 ...)`. nil for every other type expression, element containers included.
func xaTrSlotTys(ty any) any {
	if (pairp(ty) &&
		alTruthy(xaProperListP(ty)) &&
		symbolp(alHead(ty)) &&
		(!(alHead(ty) == nil)) &&
		alTruthy(xaStrIn(stringDowncase(alStr(alHead(ty))), "pair", "tuple")) &&
		pairp(alTail(ty))) {
		return alTail(ty)
	} else {
		return nil
	}
}

// The two component types of a `(pair A B)`, nil for anything else: the shape `car` and `cdr` take apart.
func xaTrPairTys(ty any) any {
	if (pairp(ty) &&
		alTruthy(xaProperListP(ty)) &&
		symbolp(alHead(ty)) &&
		(!(alHead(ty) == nil)) &&
		alEqual(stringDowncase(alStr(alHead(ty))), "pair") &&
		alEqual(xaListLen(ty), 3)) {
		return alTail(ty)
	} else {
		return nil
	}
}

// Literal index of a constant-index element read `(at v 0)`, or -1 when the second argument is not a
// non-negative fixnum literal; only a literal index can name a slot of a `pair` or `tuple`.
func xaTrLitIdx(args any) any {
	i := xaNthSafe(1, args)
	if (numberp(i) && (f64p(i) == nil) && (i >= 0)) {
		return i
	} else {
		return -1
	}
}

// Call heads that read one element of a typed container: the slot readers `alien-verify` sees through, so a
// receiver inferred here matches the one the verifier infers for the same call. `pvec-ref` is the persistent
// vector's own reader, which `at` is statically rejected on.
func xaTrElemReadHeadP(hn any) any {
	return xaStrIn(
		hn,
		"vec-ref",
		"at",
		"vec-get-or",
		"pvec-ref",
		"pvec-get",
		"pvec-get-or",
		"list-head-or",
	)
}

// Type one element read yields: the element type of a `(list T)` / `(vec T)` / `(vec T N)` / `(pvec T)`, or the
// component a literal index selects inside a `(pair A B)` or `(tuple T0 ...)`. nil when the container type, or
// the index into a positional one, is unknown, which leaves the call untyped exactly as before.
func xaTrElemReadTy(cty any, args any) any {
	e := xaTrElemTy(cty)
	if (!(e == nil)) {
		return e
	} else {
		slots := xaTrSlotTys(cty)
		i := xaTrLitIdx(args)
		if ((slots == nil) || (i < 0)) {
			return nil
		} else {
			return xaNthSafe(i, slots)
		}
	}
}

// Type `car` reads: the element type of a container, or the left side of a `(pair A B)`.
func xaTrCarTy(cty any) any {
	e := xaTrElemTy(cty)
	if (!(e == nil)) {
		return e
	} else {
		p := xaTrPairTys(cty)
		if (p == nil) {
			return nil
		} else {
			return nth(0, p)
		}
	}
}

// Type `cdr` reads: a `(list T)` spine keeps its own type and a `(pair A B)` yields `B`. A vector or tuple tail
// has no type expression of its own, so it stays unknown.
func xaTrCdrTy(cty any) any {
	if alTruthy(xaTrListTyP(cty)) {
		return cty
	} else {
		p := xaTrPairTys(cty)
		if (p == nil) {
			return nil
		} else {
			return nth(1, p)
		}
	}
}

// Tests whether a type expression is a `(list T)` spine that `cdr` preserves.
func xaTrListTyP(ty any) any {
	return (pairp(ty) && symbolp(alHead(ty)) && alEqual(stringDowncase(alStr(alHead(ty))), "list"))
}

// Tests whether every type of a list equals `want`, used by the numeric builtin rules.
func xaTrAllTyP(tys any, want any) any {
	if (tys == nil) {
		return true
	} else if (alTruthy(alHead(tys)) && alEqual(xaTrTyKey(alHead(tys)), want)) {
		return xaTrAllTyP(alTail(tys), want)
	} else {
		return nil
	}
}

// The one type every element of an argument list shares, or nil when any is unknown or two disagree.
func xaTrUniformTy(tys any, first any) any {
	if (tys == nil) {
		return first
	} else if (alHead(tys) == nil) {
		return nil
	} else if (first == nil) {
		return xaTrUniformTy(alTail(tys), alHead(tys))
	} else if alEqual(xaTrTyKey(alHead(tys)), xaTrTyKey(first)) {
		return xaTrUniformTy(alTail(tys), first)
	} else {
		return nil
	}
}

// Conservative result types of the builtins monomorphization must see through to resolve dispatch.
func xaTrBuiltinTy(hn any, tys any) any {
	if alTruthy(xaStrIn(hn, "len", "fx+", "fx-", "fx*", "fx/", "string-find", "int", "byte")) {
		return alSym("i64")
	} else if alTruthy(xaStrIn(hn, "cat", "str", "sub", "string-downcase", "string-upcase", "format-sexp")) {
		return alSym("str")
	} else if alEqual(hn, "sym") {
		return alSym("sym")
	} else if alTruthy(xaStrIn(
		hn,
		"null",
		"pairp",
		"vecp",
		"mapp",
		"numberp",
		"stringp",
		"symbolp",
		"f64p",
		"not",
		"equal",
		"eq",
		"<",
		">",
		"<=",
		">=",
		"=",
		"fx<",
		"fx>",
		"fx<=",
		"fx>=",
		"fx=",
		"f64<",
		"f64>",
		"f64=",
	)) {
		return alSym("bool")
	} else if alTruthy(xaStrIn(hn, "f64+", "f64-", "f64*", "f64/", "float")) {
		return alSym("f64")
	} else if alEqual(hn, "list") {
		u := xaTrUniformTy(tys, nil)
		if (u == nil) {
			return nil
		} else {
			return []any{alSym("list"), u}
		}
	} else if alTruthy(xaStrIn(hn, "+", "-", "*")) {
		if alTruthy(xaTrAllTyP(tys, "i64")) {
			return alSym("i64")
		} else if alTruthy(xaTrAllTyP(tys, "f64")) {
			return alSym("f64")
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Result type of an ordinary call: a declared return type, a constructor, an accessor, a container element read
// or a builtin. A plain generic's open return type (an ADT accessor's `a`) is instantiated from the argument
// types at this call site, so reading a field of a `(Box i64)` yields `i64` and a trait method can dispatch on
// it. `args` carries the call's own arguments, the only place a literal slot index can be read from.
func xaTrCallTy(hn0 any, tys any, args any, ctx any) any {
	hn := xaBiName(hn0)
	fh := xaAvlGet(alCat("f:", hn0), ctx)
	mk := xaAvlGet(alCat("mk:", hn0), ctx)
	vr := xaAvlGet(alCat("var:", hn0), ctx)
	ac := xaAvlGet(alCat("acc:", hn0), ctx)
	if (!(fh == nil)) {
		rec := alTail(fh)
		if (nth(2, rec) == nil) {
			return nth(1, rec)
		} else {
			return xaTrInstRet(nth(3, rec), nth(0, rec), tys, nth(2, rec))
		}
	} else if (!(mk == nil)) {
		return alSym(alTail(mk))
	} else if (!(vr == nil)) {
		return alSym(alTail(vr))
	} else if (!(ac == nil)) {
		return alTail(ac)
	} else if (alEqual(hn, "car") && pairp(tys)) {
		return xaTrCarTy(alHead(tys))
	} else if (alEqual(hn, "cdr") && pairp(tys)) {
		return xaTrCdrTy(alHead(tys))
	} else if (alTruthy(xaTrElemReadHeadP(hn)) && pairp(tys)) {
		return xaTrElemReadTy(alHead(tys), args)
	} else {
		return xaTrBuiltinTy(hn, tys)
	}
}

// Instantiates a generic function's declared return type from one call site's argument types; nil when the
// result still mentions an unbound type parameter, exactly as an unannotated return does.
func xaTrInstRet(rawret any, ps any, tys any, tpset any) any {
	if (rawret == nil) {
		return nil
	} else {
		return xaTrInstTy(rawret, xaTrUnifyParams(ps, tys, tpset, nil), tpset)
	}
}

// Binds a type parameter to the first concrete argument type that reaches its declared position.
func xaTrUnify(pat any, ty any, tpset any, tyenv any) any {
	if (pat == nil) {
		return tyenv
	} else if (ty == nil) {
		return tyenv
	} else if symbolp(pat) {
		s := stringDowncase(alStr(pat))
		if (alTruthy(xaSbHasP(s, tpset)) && (xaAvlGet(s, tyenv) == nil)) {
			return xaAvlPut(s, ty, tyenv)
		} else {
			return tyenv
		}
	} else if (pairp(pat) && pairp(ty)) {
		return xaTrUnifyL(alTail(pat), alTail(ty), tpset, xaTrUnify1(alHead(pat), alHead(ty), tpset, tyenv))
	} else {
		return tyenv
	}
}

// Indirection keeping `xa-tr-unify` free of non-tail direct self-recursion.
func xaTrUnify1(pat any, ty any, tpset any, tyenv any) any {
	return xaTrUnify(pat, ty, tpset, tyenv)
}

// Unifies the tails of two type expressions position by position.
func xaTrUnifyL(ps any, ts any, tpset any, tyenv any) any {
	if (pairp(ps) && pairp(ts)) {
		return xaTrUnifyL(alTail(ps), alTail(ts), tpset, xaTrUnify1(alHead(ps), alHead(ts), tpset, tyenv))
	} else {
		return tyenv
	}
}

// Unifies every declared parameter type of a constrained generic with its inferred argument type.
func xaTrUnifyParams(ps any, tys any, tpset any, tyenv any) any {
	if (pairp(ps) == nil) {
		return tyenv
	} else {
		pty := func() any { if (pairp(alHead(ps)) && pairp(alTail(alHead(ps)))) { return nth(1, alHead(ps)) }; return nil }()
		aty := func() any { if pairp(tys) { return alHead(tys) }; return nil }()
		return xaTrUnifyParams(
			alTail(ps),
			func() any { if pairp(tys) { return alTail(tys) }; return nil }(),
			tpset,
			xaTrUnify(pty, aty, tpset, tyenv),
		)
	}
}

// Resolves each constrained type parameter to the concrete type the call site inferred.
func xaTrCpTypes(cps any, tyenv any, fname any, acc any) any {
	if (cps == nil) {
		return reverse(acc)
	} else {
		nm := alHead(alHead(cps))
		hit := xaAvlGet(nm, tyenv)
		if (hit == nil) {
			panic(alCat("Type error: cannot infer type argument ", alCat(nm, alCat(" of constrained generic ", fname))))
		} else {
			return xaTrCpTypes(alTail(cps), tyenv, fname, alCons(alTail(hit), acc))
		}
	}
}

// Rejects a type argument that cannot key one generated specialization, and returns the canonical identity of
// each: a named type's own name, or the structural key of a constructor application such as `(list i64)`.
func xaTrCpIdents(tys any, cps any, fname any, acc any) any {
	if (tys == nil) {
		return reverse(acc)
	} else {
		nm := xaTrTyIdent(alHead(tys))
		if (nm == nil) {
			panic(alCat("Type error: type ", alCat(xaTrTyShow(alHead(tys)), alCat(" cannot instantiate type parameter ", alCat(alHead(alHead(cps)), alCat(" of ", fname))))))
		} else {
			return xaTrCpIdents(alTail(tys), alTail(cps), fname, alCons(nm, acc))
		}
	}
}

// The mangled name component of each type argument of one instantiation, in declaration order.
func xaTrCpComps(tys any, cps any, fname any, acc any) any {
	if (tys == nil) {
		return reverse(acc)
	} else {
		c := xaTrTyComp(alHead(tys))
		if (c == nil) {
			panic(alCat("Type error: type ", alCat(xaTrTyShow(alHead(tys)), alCat(" cannot instantiate type parameter ", alCat(alHead(alHead(cps)), alCat(" of ", fname))))))
		} else {
			return xaTrCpComps(alTail(tys), alTail(cps), fname, alCons(c, acc))
		}
	}
}

// Binds the type parameters of a parameterized impl to the type arguments of one concrete target.
func xaTrZipEnv(ns any, tys any, acc any) any {
	if ((ns == nil) || (pairp(tys) == nil)) {
		return acc
	} else {
		return xaTrZipEnv(alTail(ns), alTail(tys), xaAvlPut(alHead(ns), alHead(tys), acc))
	}
}

// The concrete type bound to each type parameter of a parameterized impl, in declaration order.
func xaTrEnvTys(tps any, tyenv any, acc any) any {
	if (tps == nil) {
		return reverse(acc)
	} else {
		h := xaAvlGet(alHead(alHead(tps)), tyenv)
		return xaTrEnvTys(
			alTail(tps),
			tyenv,
			alCons(func() any { if (h == nil) { return nil }; return alTail(h) }(), acc),
		)
	}
}

// Tests whether `ty` implements trait `tlow`: directly, through a registered impl of its own shape, or through
// the parameterized impl of its constructor once every element constraint that impl declares holds in turn.
// The recursion is bounded by the monomorphization depth cap, so a constraint chain that never bottoms out
// fails closed here exactly as the instantiation it would have driven does.
func xaTrHasImplP(tlow any, ty any, ctx any, d any) any {
	ident := xaTrTyIdent(ty)
	if (d > xaTrDepthCap()) {
		return nil
	} else if (alTruthy(ident) && alTruthy(xaSbHasP(alCat("i:", alCat(tlow, alCat("|", ident))), ctx))) {
		return true
	} else {
		return xaTrHasPimplP(tlow, ty, ctx, d)
	}
}

// Resolution of one trait obligation through the parameterized impl of the type's own constructor.
func xaTrHasPimplP(tlow any, ty any, ctx any, d any) any {
	head := func() any { if (pairp(ty) && alTruthy(xaProperListP(ty))) { return xaTrTyHead(ty) }; return nil }()
	pr := func() any { if (head == nil) { return nil }; return xaAvlGet(alCat("p:", alCat(tlow, alCat("|", head))), ctx) }()
	if (pr == nil) {
		return nil
	} else {
		rec := alTail(pr)
		args := alTail(ty)
		if (alEqual(xaListLen(nth(1, rec)), xaListLen(args)) == nil) {
			return nil
		} else {
			return xaTrHasCpsP(
				nth(0, rec),
				xaTrEnvTys(nth(0, rec), xaTrZipEnv(nth(1, rec), args, nil), nil),
				ctx,
				(d + 1),
			)
		}
	}
}

// Tests every element constraint of a parameterized impl against the types one target binds to it.
func xaTrHasCpsP(tps any, tys any, ctx any, d any) any {
	if (tps == nil) {
		return true
	} else if alTruthy(xaTrHasTraitsP(alTail(alHead(tps)), alHead(tys), ctx, d)) {
		return xaTrHasCpsP(alTail(tps), alTail(tys), ctx, d)
	} else {
		return nil
	}
}

// Tests every trait of one bound against a concrete element type; an element whose type stayed unknown
// satisfies nothing.
func xaTrHasTraitsP(traits any, ty any, ctx any, d any) any {
	if (traits == nil) {
		return true
	} else if (ty == nil) {
		return nil
	} else if alTruthy(xaTrHasImplP(stringDowncase(alHead(traits)), ty, ctx, d)) {
		return xaTrHasTraitsP(alTail(traits), ty, ctx, d)
	} else {
		return nil
	}
}

// Display name of a type in a diagnostic: a declared type's own spelling, or the type expression itself.
func xaTrTyDispOf(ty any, ctx any) any {
	nm := xaTrTyname(ty)
	if (nm == nil) {
		return xaTrTyShow(ty)
	} else {
		return xaTrTypeDisp(nm, ctx)
	}
}

// Enforces every trait constraint of one type parameter against the registered impls, resolving a structured
// type argument through the parameterized impl of its constructor.
func xaTrChkOneImpl(traits any, ty any, ctx any) any {
	if (traits == nil) {
		return true
	} else if alTruthy(xaTrHasImplP(stringDowncase(alHead(traits)), ty, ctx, 0)) {
		return xaTrChkOneImpl(alTail(traits), ty, ctx)
	} else {
		panic(alCat("Type error: type ", alCat(xaTrTyDispOf(ty, ctx), alCat(" does not implement trait ", alHead(traits)))))
	}
}

// Enforces the trait constraints of every type parameter of one instantiation.
func xaTrChkImpls(cps any, tys any, ctx any) any {
	if (cps == nil) {
		return true
	} else {
		_c := xaTrChkOneImpl(alTail(alHead(cps)), alHead(tys), ctx)
		return xaTrChkImpls(alTail(cps), alTail(tys), ctx)
	}
}

// Binds the constrained type parameters of a specialization to their concrete type arguments.
func xaTrBindCps(cps any, tys any, tyenv any) any {
	if (cps == nil) {
		return tyenv
	} else {
		return xaTrBindCps(alTail(cps), alTail(tys), xaAvlPut(alHead(alHead(cps)), alHead(tys), tyenv))
	}
}

// Tests whether one type parameter carries a trait constraint on this generic.
func xaTrCpMemberP(nm any, cps any) any {
	if (cps == nil) {
		return nil
	} else if alEqual(nm, alHead(alHead(cps))) {
		return true
	} else {
		return xaTrCpMemberP(nm, alTail(cps))
	}
}

// Keeps the unconstrained type parameters of a generic, which survive into the specialized header.
func xaTrFreeTps(alltp any, cps any, acc any) any {
	if (alltp == nil) {
		return reverse(acc)
	} else if alTruthy(xaTrCpMemberP(alHead(alltp), cps)) {
		return xaTrFreeTps(alTail(alltp), cps, acc)
	} else {
		return xaTrFreeTps(alTail(alltp), cps, alCons(alHead(alltp), acc))
	}
}

// Converts a list of type-parameter names back into header symbols.
func xaTrSyms(xs any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		return xaTrSyms(alTail(xs), alCons(alSym(alHead(xs)), acc))
	}
}

// Converts effect-parameter names back into `!e` header symbols, so a specialization re-declares every effect
// parameter its inherited capability spec still mentions.
func xaTrEffSyms(xs any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		return xaTrEffSyms(alTail(xs), alCons(alSym(alCat("!", alHead(xs))), acc))
	}
}

// Substitutes the concrete type arguments into the declared parameter list of a specialization.
func xaTrSubstParams(ps any, tyenv any, acc any) any {
	if (pairp(ps) == nil) {
		return reverse(acc)
	} else {
		p := alHead(ps)
		return xaTrSubstParams(
			alTail(ps),
			tyenv,
			alCons(func() any { if (pairp(p) && pairp(alTail(p))) { return alCons(alHead(p), alCons(xaTrSubstEnv(nth(1, p), tyenv), alTail(alTail(p)))) }; return p }(), acc),
		)
	}
}

// Builds the canonical owner key `<fn>|<t1>|<t2>...` of a monomorphized instance so two distinct concrete
// type-argument tuples whose z-encoded `<fn>__xat_...` symbols ever collide are detected as defense in depth.
func xaTrSpecOwnerLoop(names any, acc any) any {
	if (names == nil) {
		return acc
	} else {
		return xaTrSpecOwnerLoop(alTail(names), alCat(acc, alCat("|", alHead(names))))
	}
}

// Queues one monomorphized instance, rejecting z-encoded specialization name collisions and depth cap
// overflow. `benv` carries the complete type substitution of a parameterized impl's instance, which binds
// every type parameter of its template rather than only the constrained ones; `owner` names the module that
// wrote such an impl, so the generated helper keeps that module's privacy.
func xaTrEnqueue(fnlow any, spec any, names any, tyargs any, benv any, owner any, st any) any {
	okey := xaTrSpecOwnerLoop(names, fnlow)
	prev := xaAvlGet(alCat("s:", spec), nth(0, st))
	if ((!(prev == nil)) && alEqual(alTail(prev), okey)) {
		return st
	} else if (!(prev == nil)) {
		panic(alCat("Impl error: trait specializations ", alCat(alTail(prev), alCat(" and ", alCat(okey, alCat(" both generate ", alCat(spec, "; rename one so the generated names stay distinct")))))))
	} else {
		d := (nth(2, st) + 1)
		if (d > xaTrDepthCap()) {
			panic(alCat("Type error: trait specialization depth exceeded while instantiating ", fnlow))
		} else {
			return []any{
				xaAvlPut(
					alCat("s:", spec),
					okey,
					func() any { if (owner == nil) { return nth(0, st) }; return xaAvlPut(alCat("so:", spec), owner, nth(0, st)) }(),
				),
				alCons([]any{fnlow, spec, tyargs, d, benv}, nth(1, st)),
				nth(2, st),
			}
		}
	}
}

// Concrete type-parameter substitution of the specialization being rewritten, or nil outside one.
func xaTrSubOf(tps any) any {
	h := xaAvlGet(" ?sub", tps)
	if (h == nil) {
		return nil
	} else {
		return alTail(h)
	}
}

// Tests whether the rewriter is walking a template's abstract check copy.
func xaTrAbsP(tps any) any {
	return xaSbHasP(" ?abs", tps)
}

// Tests whether a template type variable carries a given trait among its declared bounds (abstract mode only).
func xaTrTvBoundP(nm any, tlow any, tps any) any {
	h := xaAvlGet(nm, tps)
	return alAnd(
		(!(h == nil)),
		func() any {
			return alAnd(pairp(alTail(h)), func() any { return xaTrEffMemberP(tlow, alTail(h)) })
		},
	)
}

// Rewrites the declared type of one `(name T)` / `(name . T)` binder under a specialization's substitution.
func xaTrSubstBinder(v any, sub any) any {
	if ((sub == nil) || (pairp(v) == nil)) {
		return v
	} else if pairp(alTail(v)) {
		return alCons(alHead(v), alCons(xaTrSubstEnv(nth(1, v), sub), alTail(alTail(v))))
	} else if (alTail(v) == nil) {
		return v
	} else {
		return alCons(alHead(v), xaTrSubstEnv(alTail(v), sub))
	}
}

// Rewrites the declared types of a proper binder list (lambda parameters, `bind` binders) under a substitution.
func xaTrSubstPlist(ps any, sub any) any {
	if (alTruthy(sub) && pairp(ps) && alTruthy(xaProperListP(ps))) {
		return xaTrSubstParams(ps, sub, nil)
	} else {
		return ps
	}
}

// Rewrites a list of argument expressions, returning `(arguments types state)`.
func xaTrRwArgs(xs any, env any, tps any, ctx any, st any, acc any, tacc any) any {
	if (pairp(xs) == nil) {
		return []any{reverse(acc), reverse(tacc), st}
	} else {
		r := xaTrRwExpr(alHead(xs), env, tps, ctx, st)
		return xaTrRwArgs(
			alTail(xs),
			env,
			tps,
			ctx,
			nth(2, r),
			alCons(nth(0, r), acc),
			alCons(nth(1, r), tacc),
		)
	}
}

// Rewrites a body form list, returning `(forms type-of-last state)`.
func xaTrRwBody(xs any, env any, tps any, ctx any, st any, acc any) any {
	if (pairp(xs) == nil) {
		return []any{reverse(acc), nil, st}
	} else {
		r := xaTrRwExpr(alHead(xs), env, tps, ctx, st)
		if pairp(alTail(xs)) {
			return xaTrRwBody(alTail(xs), env, tps, ctx, nth(2, r), alCons(nth(0, r), acc))
		} else {
			return []any{reverse(alCons(nth(0, r), acc)), nth(1, r), nth(2, r)}
		}
	}
}

// Rewrites `let` / `let*` / `par-let` bindings, extending the inference environment as it goes. Inside a
// specialization each binder's declared type is instantiated, so `((tmp a) x)` binds `tmp` at the concrete type.
func xaTrRwBnds(bnds any, ienv any, benv any, seq any, tps any, ctx any, st any, acc any) any {
	if (pairp(bnds) == nil) {
		return []any{reverse(acc), benv, st}
	} else {
		b := alHead(bnds)
		v := xaTrSubstBinder(func() any { if pairp(b) { return alHead(b) }; return b }(), xaTrSubOf(tps))
		init := func() any { if (pairp(b) && pairp(alTail(b))) { return nth(1, b) }; return nil }()
		nm := func() any {
			if symbolp(v) {
				return xaTrChkLocal(stringDowncase(alStr(v)))
			} else if (pairp(v) && symbolp(alHead(v))) {
				return xaTrChkLocal(stringDowncase(alStr(alHead(v))))
			} else {
				return nil
			}
		}()
		dty := func() any {
			if (pairp(v) == nil) {
				return nil
			} else if pairp(alTail(v)) {
				return nth(1, v)
			} else if (alTail(v) == nil) {
				return nil
			} else {
				return alTail(v)
			}
		}()
		r := xaTrRwExpr(init, ienv, tps, ctx, st)
		ity := func() any { if (nth(1, r) == nil) { return xaTrAdtFieldTy(init, ienv, ctx) }; return nth(1, r) }()
		ty := func() any { if (dty == nil) { return ity }; return dty }()
		benv2 := func() any { if (nm == nil) { return benv }; return xaAvlPut(nm, ty, benv) }()
		nb := func() any { if pairp(b) { return alCons(v, alCons(nth(0, r), alTail(alTail(b)))) }; return b }()
		return xaTrRwBnds(
			alTail(bnds),
			func() any { if alTruthy(seq) { return benv2 }; return ienv }(),
			benv2,
			seq,
			tps,
			ctx,
			nth(2, r),
			alCons(nb, acc),
		)
	}
}

// Rewrites `cond` clauses, joining the result types of every arm.
func xaTrRwCls(cls any, env any, tps any, ctx any, st any, acc any, ty any, first any) any {
	if (pairp(cls) == nil) {
		return []any{reverse(acc), ty, st}
	} else {
		c := alHead(cls)
		r := xaTrRwBody(func() any { if pairp(c) { return c }; return nil }(), env, tps, ctx, st, nil)
		return xaTrRwCls(
			alTail(cls),
			env,
			tps,
			ctx,
			nth(2, r),
			alCons(func() any { if pairp(c) { return nth(0, r) }; return c }(), acc),
			func() any { if alTruthy(first) { return nth(1, r) }; return xaTrJoinTy(ty, nth(1, r)) }(),
			nil,
		)
	}
}

// Rewrites `case` clause bodies while leaving the key datums of each clause intact; `sv` names the scrutinee
// variable when this `case` is a lowered ADT `match`, so each arm knows the variant its tag selects.
func xaTrRwCaseCls(cls any, sv any, env any, tps any, ctx any, st any, acc any) any {
	if (pairp(cls) == nil) {
		return []any{reverse(acc), st}
	} else {
		c := alHead(cls)
		benv := func() any { if pairp(c) { return xaTrCaseArmEnv(sv, alHead(c), env) }; return env }()
		r := xaTrRwBody(
			func() any { if pairp(c) { return alTail(c) }; return nil }(),
			benv,
			tps,
			ctx,
			st,
			nil,
		)
		return xaTrRwCaseCls(
			alTail(cls),
			sv,
			env,
			tps,
			ctx,
			nth(2, r),
			alCons(func() any { if pairp(c) { return alCons(alHead(c), nth(0, r)) }; return c }(), acc),
		)
	}
}

// Rewrites `match` clause bodies with every pattern binder bound as an unknown local.
func xaTrRwMatchCls(cls any, env any, tps any, ctx any, st any, acc any) any {
	if (pairp(cls) == nil) {
		return []any{reverse(acc), st}
	} else {
		c := alHead(cls)
		benv := func() any { if pairp(c) { return xaTrPatEnv([]any{alHead(c)}, env) }; return env }()
		r := xaTrRwBody(
			func() any { if pairp(c) { return alTail(c) }; return nil }(),
			benv,
			tps,
			ctx,
			st,
			nil,
		)
		return xaTrRwMatchCls(
			alTail(cls),
			env,
			tps,
			ctx,
			nth(2, r),
			alCons(func() any { if pairp(c) { return alCons(alHead(c), nth(0, r)) }; return c }(), acc),
		)
	}
}

// Checks every argument of a resolved trait method call against the instantiated signature.
func xaTrChkArgs(ps any, tys any, tp any, dty any, mdisp any, i any) any {
	if (ps == nil) {
		return true
	} else {
		want := xaTrSubstTp(alTail(alHead(ps)), tp, dty)
		got := func() any { if pairp(tys) { return alHead(tys) }; return nil }()
		if ((got == nil) || alEqual(xaTrTyKey(want), "any") || alEqual(xaTrTyKey(got), xaTrTyKey(want))) {
			return xaTrChkArgs(
				alTail(ps),
				func() any { if pairp(tys) { return alTail(tys) }; return nil }(),
				tp,
				dty,
				mdisp,
				(i + 1),
			)
		} else {
			panic(alCat("Type error: argument ", alCat(alStr((i + 1)), alCat(" of trait method ", alCat(mdisp, alCat(" expects ", alCat(xaTrTyShow(want), alCat(" but got ", xaTrTyShow(got)))))))))
		}
	}
}

// Declared parameter types of a trait method instantiated at the receiver type.
func xaTrStubPtys(ps any, tp any, dty any, acc any) any {
	if (pairp(ps) == nil) {
		return reverse(acc)
	} else {
		return xaTrStubPtys(alTail(ps), tp, dty, alCons(xaTrSubstTp(alTail(alHead(ps)), tp, dty), acc))
	}
}

// Typed stub parameters `((p0 T0) (p1 T1) ...)` over a list of parameter types.
func xaTrStubParams(ptys any, i any, acc any) any {
	if (pairp(ptys) == nil) {
		return reverse(acc)
	} else {
		return xaTrStubParams(
			alTail(ptys),
			(i + 1),
			alCons([]any{alSym(alCat("p", alStr(i))), alHead(ptys)}, acc),
		)
	}
}

// Binds each argument of a stubbed call to a fresh `__xat_a<i>` temporary, returning the `let` binding list.
func xaTrStubTmps(args any, i any, acc any) any {
	if (pairp(args) == nil) {
		return reverse(acc)
	} else {
		return xaTrStubTmps(
			alTail(args),
			(i + 1),
			alCons([]any{alSym(alCat("__xat_a", alStr(i))), alHead(args)}, acc),
		)
	}
}

// Capability clause re-declaring a trait method's normalized effects (lowercase `!cap` names) on its stub type, or
// `!pure` when it is pure (omitting the 3rd `fn` slot would leave the stub unannotated and require `!dyn` in any
// module that also has escaping effectful closures).
func xaTrStubCaps(effs any) any {
	if (effs == nil) {
		return alSym("!pure")
	} else if (alTail(effs) == nil) {
		return alSym(alHead(effs))
	} else {
		return xaTrSyms(effs, nil)
	}
}

// Stands in for a trait method call on a template type variable inside the template's abstract check copy:
//   (let ((__xat_a0 arg0) ...)
//     (let ((__xat_stub (__xa_uniq nil (lambda ((p0 T0) ...) -> R (error ...)) '(fn (T0 ...) R !eff))))
//       (funcall __xat_stub __xat_a0 ...)))
// (the typed binder in the shape macro expansion gives every annotated `let`). The arguments are evaluated first,
// outside every generated binder, and the declared function type carries the method's exact signature and
// effects (`!pure` when pure) at that type variable, so the typechecker and capability checker see the call the
// trait declares while no impl is chosen. The copy is never called, so the stub body never runs.
func xaTrStubCall(mrec any, tp any, dty any, args any) any {
	ptys := xaTrStubPtys(nth(2, mrec), tp, dty, nil)
	rty := xaTrSubstTp(nth(3, mrec), tp, dty)
	fty := []any{alSym("fn"), ptys, rty, xaTrStubCaps(nth(4, mrec))}
	lam := []any{
		alSym("lambda"),
		xaTrStubParams(ptys, 0, nil),
		alSym("->"),
		rty,
		[]any{alSym("error"), alCat("unreachable trait method stub ", nth(1, mrec))},
	}
	tmps := xaTrStubTmps(args, 0, nil)
	return []any{
		alSym("let"),
		tmps,
		[]any{
			alSym("let"),
			[]any{[]any{alSym("__xat_stub"), []any{alSym("__xa_uniq"), nil, lam, []any{alSym("quote"), fty}}}},
			alCons(alSym("funcall"), alCons(alSym("__xat_stub"), xaTrBinderSyms(tmps, nil))),
		},
	}
}

// The binder symbols of a `let` binding list, in order.
func xaTrBinderSyms(bnds any, acc any) any {
	if (pairp(bnds) == nil) {
		return reverse(acc)
	} else {
		return xaTrBinderSyms(alTail(bnds), alCons(alHead(alHead(bnds)), acc))
	}
}

// Looks up the generated helper of one trait method at a concrete receiver type, named or structured.
func xaTrImplHit(tlow any, dty any, hn any, ctx any) any {
	ident := xaTrTyIdent(dty)
	if (ident == nil) {
		return nil
	} else {
		return xaAvlGet(alCat("im:", alCat(tlow, alCat("|", alCat(ident, alCat("|", hn))))), ctx)
	}
}

// Resolves a concrete trait-method call directly to its impl helper, with zero runtime dispatch. A receiver
// typed by a type parameter is only legal inside a template's abstract check copy, and only when the trait is
// among that variable's declared bounds; it becomes a typed stub there (`xa-tr-stub-call`). A structured
// receiver with no impl of its own shape goes to the parameterized impl of its constructor.
func xaTrRwMethod(hn any, args any, tys any, tps any, ctx any, st any) any {
	tlow := alTail(xaAvlGet(alCat("m:", hn), ctx))
	trec := alTail(xaAvlGet(alCat("t:", tlow), ctx))
	tdisp := nth(0, trec)
	tp := nth(1, trec)
	mrec := xaTrFindMethod(nth(2, trec), hn)
	ps := nth(2, mrec)
	mdisp := nth(1, mrec)
	_ar := func() any { if alEqual(xaListLen(args), xaListLen(ps)) { return true }; return func() any { panic(alCat("Type error: trait method ", alCat(mdisp, alCat(" expects ", alCat(alStr(xaListLen(ps)), " arguments"))))) }() }()
	dty := nth(nth(5, mrec), tys)
	dname := xaTrTyname(dty)
	_u := func() any { if (dty == nil) { return func() any { panic(alCat("Type error: cannot infer the receiver type of trait method ", mdisp)) }() }; return true }()
	tvar := alAnd(dname, func() any { return xaSbHasP(dname, tps) })
	_tv := func() any { if (alTruthy(tvar) && (xaTrTvBoundP(dname, tlow, tps) == nil)) { return func() any { panic(alCat("Type error: type parameter ", alCat(dname, alCat(" lacks required trait constraint ", tdisp)))) }() }; return true }()
	rty := xaTrSubstTp(nth(3, mrec), tp, dty)
	_ck := xaTrChkArgs(ps, tys, tp, dty, mdisp, 0)
	impl := func() any { if alTruthy(tvar) { return nil }; return xaTrImplHit(tlow, dty, hn, ctx) }()
	if alTruthy(tvar) {
		return []any{xaTrStubCall(mrec, tp, dty, args), rty, st}
	} else if (!(impl == nil)) {
		return []any{alCons(alSym(alTail(impl)), args), rty, st}
	} else {
		return xaTrRwBmethod(hn, args, tps, ctx, st, tlow, tdisp, tp, mrec, dty, rty)
	}
}

// Resolves a trait-method call whose receiver is a structured type through the parameterized impl of its
// constructor: the impl's type parameters are bound from the receiver, every element constraint is enforced,
// and the method template is monomorphized once per receiver type under the impl helper name of the shared
// naming contract (`(Ord (list i64))` reaches `__xat_impl_ord_list_i64_cmp`). A recursive call on the same
// receiver type finds that instance already queued, so the specialized body keeps its own tail recursion.
// Inside a template's abstract check copy the call becomes a typed stub instead, once the bounds of the
// template's own type variables are shown to cover the impl's element constraints.
func xaTrRwBmethod(hn any, args any, tps any, ctx any, st any, tlow any, tdisp any, tp any, mrec any, dty any, rty any) any {
	head := func() any { if (pairp(dty) && alTruthy(xaProperListP(dty))) { return xaTrTyHead(dty) }; return nil }()
	pr := func() any { if (head == nil) { return nil }; return xaAvlGet(alCat("p:", alCat(tlow, alCat("|", head))), ctx) }()
	_im := func() any { if (pr == nil) { return func() any { panic(alCat("Type error: type ", alCat(xaTrTyDispOf(dty, ctx), alCat(" does not implement trait ", tdisp)))) }() }; return true }()
	rec := alTail(pr)
	targs := nth(1, rec)
	tas := alTail(dty)
	_ar := func() any { if alEqual(xaListLen(targs), xaListLen(tas)) { return true }; return func() any { panic(alCat("Type error: type ", alCat(xaTrTyShow(dty), alCat(" does not implement trait ", tdisp)))) }() }()
	tyenv := xaTrZipEnv(targs, tas, nil)
	itps := nth(0, rec)
	itys := xaTrEnvTys(itps, tyenv, nil)
	if alTruthy(xaTrAbsP(tps)) {
		_en := xaTrChkEntail(itps, itys, tps, ctx, tdisp)
		return []any{xaTrStubCall(mrec, tp, dty, args), rty, st}
	} else {
		_el := xaTrChkImpls(itps, itys, ctx)
		_sp := xaTrChkConcSupers(xaTrAllSupers(tlow, ctx), dty, tdisp, ctx)
		comp := xaTrTyComp(dty)
		_c := func() any { if (comp == nil) { return func() any { panic(alCat("Type error: type ", alCat(xaTrTyShow(dty), alCat(" cannot instantiate trait ", tdisp)))) }() }; return true }()
		tmpl := xaTrBimplName(tlow, xaTrZenc(head), hn)
		own := xaAvlGet(alCat("io:", tmpl), ctx)
		spec := xaTrImplNameC(tlow, comp, hn)
		st1 := xaTrEnqueue(
			tmpl,
			spec,
			[]any{xaTrTyIdent(dty)},
			itys,
			tyenv,
			func() any { if (own == nil) { return nil }; return alTail(own) }(),
			st,
		)
		return []any{alCons(alSym(spec), args), rty, st1}
	}
}

// Re-checks every supertrait obligation at the concrete type one parameterized impl is instantiated for. Pass
// A proves the obligation structurally over the whole constructor; this proves it again for the exact element
// types the call supplies, so `(cmp (list (make-NoEq 1)) ...)` is rejected when `NoEq` has no `Eq` impl even
// though `(list a)` does have one for every `a` that is `Eq`.
func xaTrChkConcSupers(ss any, dty any, tdisp any, ctx any) any {
	if (ss == nil) {
		return true
	} else if alTruthy(xaTrHasImplP(alHead(ss), dty, ctx, 0)) {
		return xaTrChkConcSupers(alTail(ss), dty, tdisp, ctx)
	} else {
		panic(alCat("Type error: type ", alCat(xaTrTyShow(dty), alCat(" must implement supertrait ", alCat(xaTrTraitDisp(alHead(ss), ctx), alCat(" required by ", tdisp))))))
	}
}

// Requires every trait of a callee constraint among the bounds of the template type variable bound to it.
func xaTrChkTvTraits(traits any, nm any, tps any) any {
	if (traits == nil) {
		return true
	} else if alTruthy(xaTrTvBoundP(nm, stringDowncase(alHead(traits)), tps)) {
		return xaTrChkTvTraits(alTail(traits), nm, tps)
	} else {
		panic(alCat("Type error: type parameter ", alCat(nm, alCat(" lacks required trait constraint ", alHead(traits)))))
	}
}

// Entailment of one constraint by an open type argument inside a template's abstract check copy: the type's
// constructor must carry a parameterized impl of the trait. The impl's own element constraints are enforced
// when an instance is built, at the concrete types the caller supplies there.
func xaTrChkAbsTraits(traits any, ty any, ctx any) any {
	h := func() any { if (pairp(ty) && alTruthy(xaProperListP(ty))) { return xaTrTyHead(ty) }; return nil }()
	if (h == nil) {
		panic(alCat("Type error: type ", alCat(xaTrTyShow(ty), " cannot instantiate a trait-constrained type parameter")))
	} else {
		return xaTrChkAbsLoop(traits, ty, h, ctx)
	}
}

// Checks one open type argument against each trait of a bound, by the parameterized impls of its constructor.
func xaTrChkAbsLoop(traits any, ty any, h any, ctx any) any {
	if (traits == nil) {
		return true
	} else if alTruthy(xaSbHasP(alCat("p:", alCat(stringDowncase(alHead(traits)), alCat("|", h))), ctx)) {
		return xaTrChkAbsLoop(alTail(traits), ty, h, ctx)
	} else {
		panic(alCat("Type error: type ", alCat(xaTrTyShow(ty), alCat(" does not implement trait ", alHead(traits)))))
	}
}

// Checks the trait constraints of one constrained generic call made inside a template's abstract check copy: a
// type argument that is one of the template's own type variables must carry every trait the callee requires
// (bounded polymorphism), a concrete one must be a named type implementing each of them, and a structured one
// must have a parameterized impl of each.
func xaTrChkEntail(cps any, tys any, tps any, ctx any, fname any) any {
	if (cps == nil) {
		return true
	} else {
		ty := alHead(tys)
		nm := xaTrTyname(ty)
		_c := func() any {
			if (alTruthy(nm) && alTruthy(xaSbHasP(nm, tps))) {
				return xaTrChkTvTraits(alTail(alHead(cps)), nm, tps)
			} else if (!(nm == nil)) {
				return xaTrChkOneImpl(alTail(alHead(cps)), ty, ctx)
			} else if pairp(ty) {
				return xaTrChkAbsTraits(alTail(alHead(cps)), ty, ctx)
			} else {
				panic(alCat("Type error: type ", alCat(xaTrTyShow(ty), alCat(" cannot instantiate type parameter ", alCat(alHead(alHead(cps)), alCat(" of ", fname))))))
			}
		}()
		return xaTrChkEntail(alTail(cps), alTail(tys), tps, ctx, fname)
	}
}

// Rewrites a call of a constrained generic to its monomorphized instance, queueing the instance. Inside a
// template's abstract check copy the call goes to the callee's own check copy instead, once the bounds of the
// template's type variables are shown to cover the callee's constraints; no instance is queued from there.
func xaTrRwGeneric(hn any, args any, tys any, tps any, ctx any, st any) any {
	g := alTail(xaAvlGet(alCat("g:", hn), ctx))
	ps := nth(2, g)
	cps := nth(8, g)
	tpset := nth(9, g)
	_ar := func() any { if alEqual(xaListLen(args), xaListLen(ps)) { return true }; return func() any { panic(alCat("Type error: constrained generic ", alCat(hn, alCat(" expects ", alCat(alStr(xaListLen(ps)), " arguments"))))) }() }()
	tyenv := xaTrUnifyParams(ps, tys, tpset, nil)
	tyargs := xaTrCpTypes(cps, tyenv, hn, nil)
	rty := func() any { if alTruthy(nth(3, g)) { return xaTrInstTy(nth(4, g), tyenv, tpset) }; return nil }()
	if alTruthy(xaTrAbsP(tps)) {
		_en := xaTrChkEntail(cps, tyargs, tps, ctx, hn)
		return []any{alCons(alSym(xaTrChkName(hn)), args), rty, st}
	} else {
		idents := xaTrCpIdents(tyargs, cps, hn, nil)
		_im := xaTrChkImpls(cps, tyargs, ctx)
		spec := xaTrSpecName(hn, xaTrCpComps(tyargs, cps, hn, nil))
		st1 := xaTrEnqueue(hn, spec, idents, tyargs, nil, nil, st)
		return []any{alCons(alSym(spec), args), rty, st1}
	}
}

// Tests whether a substituted type still mentions an unbound type parameter, making it unusable.
func xaTrTyOpenP(ty any, tpset any) any {
	return xaTrTyOpenLoop([]any{ty}, tpset)
}

// Explicit-stack scan for leftover type parameters inside a substituted type expression.
func xaTrTyOpenLoop(stk any, tpset any) any {
	if (stk == nil) {
		return nil
	} else {
		x := alHead(stk)
		rem := alTail(stk)
		if (x == nil) {
			return xaTrTyOpenLoop(rem, tpset)
		} else if symbolp(x) {
			if alTruthy(xaSbHasP(stringDowncase(alStr(x)), tpset)) {
				return true
			} else {
				return xaTrTyOpenLoop(rem, tpset)
			}
		} else if pairp(x) {
			return xaTrTyOpenLoop(alCons(alHead(x), alCons(alTail(x), rem)), tpset)
		} else {
			return xaTrTyOpenLoop(rem, tpset)
		}
	}
}

// Rewrites one call form, resolving trait methods and constrained generics by their argument types.
func xaTrRwCall(hn any, e any, env any, tps any, ctx any, st any) any {
	r := xaTrRwArgs(alTail(e), env, tps, ctx, st, nil, nil)
	if alTruthy(xaTrEnvHasP(hn, env)) {
		return []any{alCons(alHead(e), nth(0, r)), nil, nth(2, r)}
	} else if alTruthy(xaSbHasP(alCat("f:", hn), ctx)) {
		return []any{alCons(alHead(e), nth(0, r)), xaTrCallTy(hn, nth(1, r), nth(0, r), ctx), nth(2, r)}
	} else if alTruthy(xaSbHasP(alCat("m:", hn), ctx)) {
		return xaTrRwMethod(hn, nth(0, r), nth(1, r), tps, ctx, nth(2, r))
	} else if alTruthy(xaSbHasP(alCat("g:", hn), ctx)) {
		return xaTrRwGeneric(hn, nth(0, r), nth(1, r), tps, ctx, nth(2, r))
	} else if (stringFind(hn, "__xat__chk", 0) >= 0) {
		panic(alCat("Trait error: forbidden internal compiler name ", alCat(hn, ": a template check copy is never callable")))
	} else {
		return []any{alCons(alHead(e), nth(0, r)), xaTrCallTy(hn, nth(1, r), nth(0, r), ctx), nth(2, r)}
	}
}

// Rewrites a `lambda`, binding its parameters before walking the body. Inside a specialization the parameter and
// return annotations are instantiated at the concrete types.
func xaTrRwLambda(hd any, args any, env any, tps any, ctx any, st any) any {
	lh := xaParseLambdaHdr(args)
	sub := xaTrSubOf(tps)
	lps := xaTrSubstPlist(nth(0, lh), sub)
	lret := func() any { if (sub == nil) { return nth(3, lh) }; return xaTrSubstEnv(nth(3, lh), sub) }()
	benv := xaTrParamsEnv(lps, env)
	r := xaTrRwBody(nth(4, lh), benv, tps, ctx, st, nil)
	pfx := func() any { if alTruthy(nth(2, lh)) { return []any{hd, lps, alSym("->"), lret} }; return []any{hd, lps} }()
	return []any{xaAppendFast(pfx, nth(0, r)), nil, nth(2, r)}
}

// Rewrites `bind` / `mv-let`: the producer under the enclosing scope, the body with every bare or typed `(x T)`
// binder in scope at its declared type (instantiated inside a specialization); the form takes the body's type.
func xaTrRwBind(hd any, args any, e any, env any, tps any, ctx any, st any) any {
	if ((pairp(args) && pairp(alTail(args))) == nil) {
		return []any{e, nil, st}
	} else {
		bnds := xaTrSubstPlist(alHead(args), xaTrSubOf(tps))
		rp := xaTrRwExpr(nth(1, args), env, tps, ctx, st)
		benv := func() any { if alTruthy(xaProperListP(bnds)) { return xaTrParamsEnv(bnds, env) }; return xaTrPatEnv([]any{bnds}, env) }()
		r := xaTrRwBody(alTail(alTail(args)), benv, tps, ctx, nth(2, rp), nil)
		return []any{alCons(hd, alCons(bnds, alCons(nth(0, rp), nth(0, r)))), nth(1, r), nth(2, r)}
	}
}

// Rewrites `__xa_uniq`, instantiating its quoted type annotation inside a specialization.
func xaTrRwUniq(hd any, args any, env any, tps any, ctx any, st any) any {
	r := xaTrRwArgs(args, env, tps, ctx, st, nil, nil)
	q0 := xaNthSafe(2, args)
	qq := (pairp(q0) && symbolp(alHead(q0)) && alEqual(alStr(alHead(q0)), "quote") && pairp(alTail(q0)))
	sub := xaTrSubOf(tps)
	q := func() any { if (alTruthy(qq) && alTruthy(sub)) { return []any{alSym("quote"), xaTrSubstEnv(nth(1, q0), sub)} }; return q0 }()
	ra := nth(0, r)
	na := func() any { if (alTruthy(qq) && alTruthy(sub)) { return alCons(alHead(ra), alCons(nth(1, ra), alCons(q, alTail(alTail(alTail(ra)))))) }; return ra }()
	return []any{
		alCons(hd, na),
		func() any { if alTruthy(qq) { return nth(1, q) }; return xaNthSafe(1, nth(1, r)) }(),
		nth(2, r),
	}
}

// Rewrites one compound form, dispatching the binding forms before ordinary calls.
func xaTrRwForm(hd any, hn any, args any, e any, env any, tps any, ctx any, st any) any {
	if alTruthy(xaStrIn(hn, "quote", "__xa_vec_lit")) {
		return []any{
			e,
			func() any { if alEqual(hn, "quote") { return xaTrQuoteTy(args) }; return alSym("vec") }(),
			st,
		}
	} else if alTruthy(xaStrIn(hn, "let", "let*", "par-let")) {
		seq := alEqual(hn, "let*")
		rb := xaTrRwBnds(alHead(args), env, env, seq, tps, ctx, st, nil)
		r := xaTrRwBody(alTail(args), nth(1, rb), tps, ctx, nth(2, rb), nil)
		return []any{alCons(hd, alCons(nth(0, rb), nth(0, r))), nth(1, r), nth(2, r)}
	} else if alEqual(hn, "lambda") {
		return xaTrRwLambda(hd, args, env, tps, ctx, st)
	} else if alTruthy(xaStrIn(hn, "mv-let", "bind")) {
		return xaTrRwBind(hd, args, e, env, tps, ctx, st)
	} else if alEqual(hn, "if") {
		r := xaTrRwArgs(args, env, tps, ctx, st, nil, nil)
		return []any{
			alCons(hd, nth(0, r)),
			func() any { if alEqual(xaListLen(args), 3) { return xaTrJoinTy(nth(1, nth(1, r)), nth(2, nth(1, r))) }; return nil }(),
			nth(2, r),
		}
	} else if alEqual(hn, "cond") {
		r := xaTrRwCls(args, env, tps, ctx, st, nil, nil, true)
		return []any{alCons(hd, nth(0, r)), nth(1, r), nth(2, r)}
	} else if alEqual(hn, "case") {
		rk := xaTrRwExpr(alHead(args), env, tps, ctx, st)
		r := xaTrRwCaseCls(alTail(args), xaTrCaseTagVar(alHead(args)), env, tps, ctx, nth(2, rk), nil)
		return []any{alCons(hd, alCons(nth(0, rk), nth(0, r))), nil, nth(1, r)}
	} else if alEqual(hn, "match") {
		rk := xaTrRwExpr(alHead(args), env, tps, ctx, st)
		r := xaTrRwMatchCls(alTail(args), env, tps, ctx, nth(2, rk), nil)
		return []any{alCons(hd, alCons(nth(0, rk), nth(0, r))), nil, nth(1, r)}
	} else if alEqual(hn, "recv-match") {
		r := xaTrRwMatchCls(args, env, tps, ctx, st, nil)
		return []any{alCons(hd, nth(0, r)), nil, nth(1, r)}
	} else if alTruthy(xaStrIn(hn, "progn", "with-arena", "catch-return")) {
		r := xaTrRwBody(args, env, tps, ctx, st, nil)
		return []any{alCons(hd, nth(0, r)), nth(1, r), nth(2, r)}
	} else if alEqual(hn, "__xa_uniq") {
		return xaTrRwUniq(hd, args, env, tps, ctx, st)
	} else {
		return xaTrRwCall(hn, e, env, tps, ctx, st)
	}
}

// Receiver type of an integer literal during trait dispatch, matching `xa-typ-int-lit-type` exactly: a 61-bit
// fixnum is `i64`; a BigInt literal still inside the signed 64-bit window stays unknown, because the
// `allowbig` codegen path legitimately takes one where an `i64` is declared; anything wider is the exact
// `int`, so `(sq 1000000000000000000000000)` dispatches to `(impl (Dbl int) ...)` instead of failing to infer
// a receiver at all.
func xaTrLitTy(e any) any {
	if alTruthy(xaFixnumFits(e)) {
		return alSym("i64")
	} else if ((e >= -9223372036854775808) && (e <= 9223372036854775807)) {
		return nil
	} else {
		return alSym("int")
	}
}

// Rewrites one expression, returning `(rewritten-form inferred-type state)`.
func xaTrRwExpr(e any, env any, tps any, ctx any, st any) any {
	if (e == nil) {
		return []any{e, nil, st}
	} else if stringp(e) {
		return []any{e, alSym("str"), st}
	} else if f64p(e) {
		return []any{e, alSym("f64"), st}
	} else if numberp(e) {
		return []any{e, xaTrLitTy(e), st}
	} else if symbolp(e) {
		s := stringDowncase(alStr(e))
		if (alTruthy(xaSbHasP(alCat("m:", s), ctx)) && (xaTrEnvHasP(s, env) == nil)) {
			panic(alCat("Unbound variable: ", s))
		} else {
			return []any{
				e,
				func() any { if alEqual(s, "t") { return alSym("bool") }; return xaTrEnvTy(s, env) }(),
				st,
			}
		}
	} else if (pairp(e) == nil) {
		return []any{e, nil, st}
	} else if (symbolp(alHead(e)) == nil) {
		r := xaTrRwArgs(e, env, tps, ctx, st, nil, nil)
		return []any{nth(0, r), nil, nth(2, r)}
	} else {
		return xaTrRwForm(alHead(e), stringDowncase(alStr(alHead(e))), alTail(e), e, env, tps, ctx, st)
	}
}

// Validates a `(a Trait ...)` constraint list and returns its trait names.
func xaTrCnames(xs any, fname any, nm any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else if (pairp(xs) && symbolp(alHead(xs)) && ((alHead(xs) == nil) == nil)) {
		return xaTrCnames(alTail(xs), fname, nm, alCons(alStr(alHead(xs)), acc))
	} else {
		panic(alCat("Type error: invalid trait constraint on type parameter ", alCat(nm, alCat(" of ", fname))))
	}
}

// Collects the trait-constrained type parameters of one `def` header in declaration order.
func xaTrHdrCparams(ps any, fname any, acc any) any {
	if (pairp(ps) == nil) {
		return reverse(acc)
	} else if pairp(alHead(ps)) {
		return xaTrHdrCparams(
			alTail(ps),
			fname,
			alCons(alCons(stringDowncase(alStr(alHead(alHead(ps)))), xaTrCnames(alTail(alHead(ps)), fname, alStr(alHead(alHead(ps))), nil)), acc),
		)
	} else {
		return xaTrHdrCparams(alTail(ps), fname, acc)
	}
}

// Fails closed when a constraint names a trait the program never declared.
func xaTrChkTraits(traits any, nm any, fname any, ctx any) any {
	if (traits == nil) {
		return true
	} else if alTruthy(xaSbHasP(alCat("t:", stringDowncase(alHead(traits))), ctx)) {
		return xaTrChkTraits(alTail(traits), nm, fname, ctx)
	} else {
		panic(alCat("Type error: unknown trait ", alCat(alHead(traits), alCat(" in constraint on type parameter ", alCat(nm, alCat(" of ", fname))))))
	}
}

// Validates every constraint of one constrained generic header.
func xaTrChkCparams(cps any, fname any, ctx any) any {
	if (cps == nil) {
		return true
	} else {
		_c := xaTrChkTraits(alTail(alHead(cps)), alHead(alHead(cps)), fname, ctx)
		return xaTrChkCparams(alTail(cps), fname, ctx)
	}
}

// Bounds of one constrained type parameter with the transitive supertraits of each declared bound appended, so
// a `(a Ord)` parameter of a generic whose trait declares `:super (Eq a)` also carries `Eq`: its body may call
// a supertrait method on `a` directly and pass `a` on to a generic constrained by the supertrait alone.
func xaTrCloseBounds(traits any, ctx any) any {
	return xaTrCloseBoundsLoop(traits, ctx, reverse(traits))
}

// Appends the supertrait closure of each declared bound onto the reversed bound list.
func xaTrCloseBoundsLoop(todo any, ctx any, acc any) any {
	if (todo == nil) {
		return reverse(acc)
	} else {
		return xaTrCloseBoundsLoop(
			alTail(todo),
			ctx,
			xaTrPushSupers(xaTrAllSupers(stringDowncase(alHead(todo)), ctx), ctx, acc),
		)
	}
}

// Pushes one supertrait closure onto a reversed bound list, skipping the traits it already names.
func xaTrPushSupers(ss any, ctx any, acc any) any {
	if (ss == nil) {
		return acc
	} else {
		return xaTrPushSupers(
			alTail(ss),
			ctx,
			func() any { if alTruthy(xaTrEffMemberP(alHead(ss), xaTrLowList(acc, nil))) { return acc }; return alCons(xaTrTraitDisp(alHead(ss), ctx), acc) }(),
		)
	}
}

// Closes the bounds of every constrained type parameter of one generic header under supertraits.
func xaTrCpsWithSupers(cps any, ctx any, acc any) any {
	if (cps == nil) {
		return reverse(acc)
	} else {
		return xaTrCpsWithSupers(
			alTail(cps),
			ctx,
			alCons(alCons(alHead(alHead(cps)), xaTrCloseBounds(alTail(alHead(cps)), ctx)), acc),
		)
	}
}

// Records one definition as either a constrained generic template or a plain callable signature. Slot 11 keeps
// the header's effect parameters, which `xa-parse-fn-hdr` reports apart from the type parameters of slot 10 and
// which every specialization must re-declare for its own `!e` capability spec to parse. A method template of a
// parameterized impl is always recorded as a template, even when the impl constrains none of its type
// parameters, so one worklist monomorphizes constrained and unconstrained blanket impls alike.
func xaTrAddSig(f any, ctx any) any {
	hdr := nth(1, f)
	hi := xaParseFnHdr(hdr, "Function error")
	fname := nth(0, hi)
	alltp := nth(2, hi)
	eps := nth(3, hi)
	tpset := xaStrListToAvl(alltp, nil)
	cps0 := func() any { if pairp(hdr) { return xaTrHdrCparams(alTail(hdr), fname, nil) }; return nil }()
	sig := xaSplitDefunSig(alTail(alTail(alTail(f))))
	ret := func() any { if alTruthy(nth(0, sig)) { return nth(1, sig) }; return nil }()
	if ((cps0 == nil) && (xaTrBimplNameP(fname) == nil)) {
		return xaAvlPut(
			alCat("f:", fname),
			[]any{
				nth(2, f),
				func() any { if alTruthy(xaTrTyOpenP(ret, tpset)) { return nil }; return ret }(),
				tpset,
				ret,
			},
			ctx,
		)
	} else {
		_c := xaTrChkCparams(cps0, fname, ctx)
		return xaAvlPut(
			alCat("g:", fname),
			[]any{
				alHead(f),
				hdr,
				nth(2, f),
				nth(0, sig),
				nth(1, sig),
				nth(2, sig),
				nth(3, sig),
				nth(4, sig),
				xaTrCpsWithSupers(cps0, ctx, nil),
				tpset,
				alltp,
				eps,
			},
			ctx,
		)
	}
}

// Collects every definition signature of the expanded program before monomorphization runs, reading a definition
// left wrapped by module flattening through its `__xa_mod_top` wrapper, and records macro and FFI import names
// (`x:`) so no trait method can take one.
func xaTrCollectSigs(forms any, ctx any) any {
	if (forms == nil) {
		return ctx
	} else {
		f0 := alHead(forms)
		f := func() any {
			if (pairp(f0) &&
				alEqual(alHead(f0), alSym("__xa_mod_top")) &&
				pairp(alTail(f0)) &&
				pairp(alTail(alTail(f0)))) {
				return nth(2, f0)
			} else {
				return f0
			}
		}()
		hn := func() any { if (pairp(f) && symbolp(alHead(f))) { return stringDowncase(alStr(alHead(f))) }; return "" }()
		if (alTruthy(xaStrIn(hn, "defun", "defun-local", "def", "def-")) &&
			pairp(alTail(f)) &&
			pairp(alTail(alTail(f)))) {
			return xaTrCollectSigs(alTail(forms), xaTrAddSig(f, ctx))
		} else if (alTruthy(xaStrIn(hn, "defmacro", "extern-c")) &&
			pairp(alTail(f)) &&
			symbolp(nth(1, f)) &&
			(!(nth(1, f) == nil))) {
			return xaTrCollectSigs(
				alTail(forms),
				xaAvlPut(alCat("x:", stringDowncase(alStr(nth(1, f)))), true, ctx),
			)
		} else {
			return xaTrCollectSigs(alTail(forms), ctx)
		}
	}
}

// Lowercase names of the top-level `defmacro` forms of a program.
func xaTrMacroNames(forms any, acc any) any {
	if (forms == nil) {
		return acc
	} else if (pairp(alHead(forms)) &&
		symbolp(alHead(alHead(forms))) &&
		pairp(alTail(alHead(forms))) &&
		alEqual(stringDowncase(alStr(alHead(alHead(forms)))), "defmacro") &&
		symbolp(nth(1, alHead(forms))) &&
		(!(nth(1, alHead(forms)) == nil))) {
		return xaTrMacroNames(alTail(forms), xaAvlPut(stringDowncase(alStr(nth(1, alHead(forms)))), true, acc))
	} else {
		return xaTrMacroNames(alTail(forms), acc)
	}
}

// First `(method . trait)` of the top-level `trait` forms (and of the `__xa_trait_meta` records seeded from sibling
// interfaces) whose method name is a user macro, or nil.
func xaTrMacroHit(forms any, mset any) any {
	if (forms == nil) {
		return nil
	} else if (pairp(alHead(forms)) && symbolp(alHead(alHead(forms))) && pairp(alTail(alHead(forms)))) {
		f := alHead(forms)
		hn := stringDowncase(alStr(alHead(f)))
		hit := func() any {
			if (alEqual(hn, "trait") && pairp(nth(1, f)) && symbolp(alHead(nth(1, f)))) {
				return xaTrMacroHitMs(alTail(alTail(f)), stringDowncase(alStr(alHead(nth(1, f)))), mset, nil)
			} else if (alEqual(hn, "__xa_trait_meta") &&
				pairp(alTail(alTail(alTail(alTail(f))))) &&
				stringp(nth(1, f))) {
				return xaTrMacroHitMs(nth(4, f), nth(1, f), mset, true)
			} else {
				return nil
			}
		}()
		if (hit == nil) {
			return xaTrMacroHit(alTail(forms), mset)
		} else {
			return hit
		}
	} else {
		return xaTrMacroHit(alTail(forms), mset)
	}
}

// First method of one trait's method list (source signatures, or metadata tuples when `meta`) named like a macro.
func xaTrMacroHitMs(ms any, tlow any, mset any, meta any) any {
	if (pairp(ms) == nil) {
		return nil
	} else {
		m := alHead(ms)
		nm := func() any {
			if (alTruthy(meta) && pairp(m) && stringp(alHead(m))) {
				return stringDowncase(alHead(m))
			} else if ((meta == nil) && pairp(m) && symbolp(alHead(m)) && (!(alHead(m) == nil))) {
				return stringDowncase(alStr(alHead(m)))
			} else {
				return nil
			}
		}()
		if (alTruthy(nm) && alTruthy(xaSbHasP(nm, mset))) {
			return alCons(nm, tlow)
		} else {
			return xaTrMacroHitMs(alTail(ms), tlow, mset, meta)
		}
	}
}

// Rejects any top-level `trait` in `forms` or seeded `__xa_trait_meta` in `ifm` whose method name is in `mset`.
func xaTrChkMacroSet(forms any, ifm any, mset any) any {
	if (mset == nil) {
		return true
	} else {
		hit := xaTrMacroHit(
			func() any { if (ifm == nil) { return forms }; return xaAppendFast(forms, ifm) }(),
			mset,
		)
		if (hit == nil) {
			return true
		} else {
			panic(alCat("Trait error: method ", alCat(alHead(hit), alCat(" of trait ", alCat(alTail(hit), alCat(" collides with the definition of ", alCat(alHead(hit), " in this unit")))))))
		}
	}
}

// Rejects a trait method named like a user macro before user macros are expanded and stripped: the macro would
// silently rewrite every call of the method (and, through a seeded trait, a sibling unit's method) into its
// expansion. Runs on the forms `xa-expand-user-macros-if` receives, with the sibling interface's metadata.
func xaTrChkMacroCollide(forms any, ifm any) any {
	return xaTrChkMacroSet(forms, ifm, xaTrMacroNames(forms, nil))
}

// Rejects any top-level `trait` in `forms` or seeded `__xa_trait_meta` in `ifm` whose method name is bound by an
// unqualified top-level `(import ...)` in `unqual` (`name -> (mod . "mod/name")`).
func xaTrChkUnqualImports(forms any, ifm any, unqual any) any {
	if (unqual == nil) {
		return true
	} else {
		hit := xaTrMacroHit(
			func() any { if (ifm == nil) { return forms }; return xaAppendFast(forms, ifm) }(),
			unqual,
		)
		if (hit == nil) {
			return true
		} else {
			uhit := xaAvlGet(alHead(hit), unqual)
			qn := func() any { if (uhit == nil) { return alHead(hit) }; return alTail(alTail(uhit)) }()
			panic(alCat("Trait error: method ", alCat(alHead(hit), alCat(" of trait ", alCat(alTail(hit), alCat(" collides with imported ", alCat(qn, " in this unit")))))))
		}
	}
}

// Fails closed when a trait method takes the name of a definition, macro or FFI import of this unit (generated
// struct and ADT helpers included), or a builtin, module-qualified or reserved name. A trait seeded from a
// sibling unit's interface is checked as well: calls resolve by head name, so such a method would silently
// capture every call of the existing function in this unit, a private `def-` helper or a builtin alike.
func xaTrChkCollisions(ks any, ctx any) any {
	if (ks == nil) {
		return true
	} else if ((alLen(alHead(ks)) > 2) && alEqual(alSub(alHead(ks), 0, 2), "m:")) {
		nm := alSub(alHead(ks), 2, alLen(alHead(ks)))
		tlow := alTail(xaAvlGet(alHead(ks), ctx))
		if ((xaTrQualNameOkP(nm) == nil) ||
			alTruthy(xaTrReservedNameP(nm)) ||
			alTruthy(xaTrBuiltinNameP(xaTrBaseName(nm)))) {
			panic(alCat("Trait error: invalid method name ", alCat(nm, alCat(" in trait ", tlow))))
		} else if (alTruthy(xaSbHasP(alCat("f:", nm), ctx)) ||
			alTruthy(xaSbHasP(alCat("g:", nm), ctx)) ||
			alTruthy(xaSbHasP(alCat("x:", nm), ctx))) {
			panic(alCat("Trait error: method ", alCat(nm, alCat(" of trait ", alCat(tlow, alCat(" collides with the definition of ", alCat(nm, " in this unit")))))))
		} else {
			return xaTrChkCollisions(alTail(ks), ctx)
		}
	} else {
		return xaTrChkCollisions(alTail(ks), ctx)
	}
}

// Splits a declared return spec into `(type . refinement-predicate)`: a two-element `(T pred)` whose predicate
// mentions `result` or starts with a comparison or type predicate (the shapes `xa-split-ret-refinement-tp` reads as
// refinements) yields its predicate; any other spec yields `(spec . nil)`.
func xaTrSplitRet(rawret any) any {
	if (pairp(rawret) &&
		alTruthy(xaProperListP(rawret)) &&
		pairp(alTail(rawret)) &&
		(alTail(alTail(rawret)) == nil) &&
		pairp(nth(1, rawret)) &&
		symbolp(alHead(rawret)) &&
		(!(alHead(rawret) == nil)) &&
		(xaStrIn(stringDowncase(alStr(alHead(rawret))), "values", "fn", "struct", "?", "tuple") == nil) &&
		(alTruthy(xaRetMentionsResultP(nth(1, rawret))) || alTruthy(xaRetPredHeadP(nth(1, rawret))))) {
		return alCons(alHead(rawret), nth(1, rawret))
	} else {
		return alCons(rawret, nil)
	}
}

// Rewrites the refinement predicate of every `(x T pred)` parameter under the parameter environment, so a trait
// call inside an inline refinement resolves like one in the body.
func xaTrRwPrefs(ps any, env any, tps any, ctx any, st any, acc any) any {
	if (pairp(ps) == nil) {
		return []any{reverse(acc), st}
	} else {
		p := alHead(ps)
		if (pairp(p) && alTruthy(xaProperListP(p)) && pairp(alTail(p)) && pairp(alTail(alTail(p)))) {
			r := xaTrRwExpr(nth(2, p), env, tps, ctx, st)
			return xaTrRwPrefs(
				alTail(ps),
				env,
				tps,
				ctx,
				nth(2, r),
				alCons(alCons(alHead(p), alCons(nth(1, p), alCons(nth(0, r), alTail(alTail(alTail(p)))))), acc),
			)
		} else {
			return xaTrRwPrefs(alTail(ps), env, tps, ctx, st, alCons(p, acc))
		}
	}
}

// Rewrites the leading `requires` / `ensures` / `decreases` clauses of a definition body, an `ensures` clause seeing
// `result` at the declared return type through `renv`; returns `(clauses remaining-body state)`.
func xaTrRwCtrs(body any, env any, renv any, tps any, ctx any, st any, acc any) any {
	if (pairp(body) &&
		pairp(alHead(body)) &&
		symbolp(alHead(alHead(body))) &&
		(!(alHead(alHead(body)) == nil)) &&
		alTruthy(xaStrIn(stringDowncase(alStr(alHead(alHead(body)))), "requires", "ensures", "decreases"))) {
		c := alHead(body)
		r := xaTrRwArgs(
			alTail(c),
			func() any { if alEqual(stringDowncase(alStr(alHead(c))), "ensures") { return renv }; return env }(),
			tps,
			ctx,
			st,
			nil,
			nil,
		)
		return xaTrRwCtrs(
			alTail(body),
			env,
			renv,
			tps,
			ctx,
			nth(2, r),
			alCons(alCons(alHead(c), nth(0, r)), acc),
		)
	} else {
		return []any{reverse(acc), body, st}
	}
}

// Rewrites a definition's signature and body: parameter refinements, the return refinement `rpred` and the leading
// contract clauses (both seeing `result` at the declared return type `rty`), then the body. Returns
// `(params return-predicate body state)`.
func xaTrRwSigBody(ps any, body any, env any, rty any, rpred any, tps any, ctx any, st any) any {
	pr := xaTrRwPrefs(ps, env, tps, ctx, st, nil)
	renv := xaAvlPut("result", rty, env)
	rr := func() any { if (rpred == nil) { return []any{nil, nil, nth(1, pr)} }; return xaTrRwExpr(rpred, renv, tps, ctx, nth(1, pr)) }()
	cr := xaTrRwCtrs(body, env, renv, tps, ctx, nth(2, rr), nil)
	br := xaTrRwBody(nth(1, cr), env, tps, ctx, nth(2, cr), nil)
	return []any{nth(0, pr), nth(0, rr), xaAppendFast(nth(0, cr), nth(0, br)), nth(2, br)}
}

// Rewrites one ordinary definition under its parameter environment: inline refinements, contracts and body.
func xaTrRwDef(f any, hi any, ctx any, st any) any {
	ps := nth(2, f)
	sig := xaSplitDefunSig(alTail(alTail(alTail(f))))
	spl := func() any { if alTruthy(nth(0, sig)) { return xaTrSplitRet(nth(1, sig)) }; return alCons(nil, nil) }()
	r := xaTrRwSigBody(
		ps,
		nth(4, sig),
		xaTrParamsEnv(ps, nil),
		alHead(spl),
		alTail(spl),
		xaStrListToAvl(nth(2, hi), nil),
		ctx,
		st,
	)
	ret := func() any { if (alTail(spl) == nil) { return nth(1, sig) }; return []any{alHead(spl), nth(1, r)} }()
	tail := func() any { if alTruthy(nth(2, sig)) { return alCons(nth(3, sig), nth(2, r)) }; return nth(2, r) }()
	full := func() any { if alTruthy(nth(0, sig)) { return alCons(alSym("->"), alCons(ret, tail)) }; return tail }()
	return []any{alCons(alHead(f), alCons(nth(1, f), alCons(nth(0, r), full))), nth(3, r)}
}

// Builds one monomorphized instance of a constrained generic, rewriting its body at the bound types. The
// specialized header keeps the unconstrained type parameters and every effect parameter of the template, so a
// `!e` capability spec carried over from the template still names a declared effect variable. The body is
// walked with the concrete substitution in `tps`, so its local `let`, `lambda`, `bind` and `__xa_uniq`
// annotations are instantiated as well as its header. An instance of a parameterized impl's method template
// carries its own complete substitution, which binds every type parameter of the template and leaves none
// abstract in the generated helper.
func xaTrMakeSpec(it any, ctx any, st any) any {
	fnlow := nth(0, it)
	g := alTail(xaAvlGet(alCat("g:", fnlow), ctx))
	cps := nth(8, g)
	benv := xaNthSafe(4, it)
	tyenv := func() any { if (benv == nil) { return xaTrBindCps(cps, nth(2, it), nil) }; return benv }()
	rest := func() any { if (benv == nil) { return xaTrFreeTps(nth(10, g), cps, nil) }; return nil }()
	hps := xaAppendFast(xaTrSyms(rest, nil), xaTrEffSyms(nth(11, g), nil))
	nps := xaTrSubstParams(nth(2, g), tyenv, nil)
	nhdr := func() any { if (hps == nil) { return alSym(nth(1, it)) }; return alCons(alSym(nth(1, it)), hps) }()
	spl := func() any { if alTruthy(nth(3, g)) { return xaTrSplitRet(nth(4, g)) }; return alCons(nil, nil) }()
	rty := xaTrSubstEnv(alHead(spl), tyenv)
	r := xaTrRwSigBody(
		nps,
		nth(7, g),
		xaTrParamsEnv(nps, nil),
		rty,
		alTail(spl),
		xaAvlPut(" ?sub", tyenv, xaStrListToAvl(rest, nil)),
		ctx,
		[]any{nth(0, st), nth(1, st), nth(3, it)},
	)
	ret := func() any { if (alTail(spl) == nil) { return rty }; return []any{rty, nth(1, r)} }()
	tail := func() any { if alTruthy(nth(5, g)) { return alCons(nth(6, g), nth(2, r)) }; return nth(2, r) }()
	full := func() any { if alTruthy(nth(3, g)) { return alCons(alSym("->"), alCons(ret, tail)) }; return tail }()
	st2 := nth(3, r)
	return alCons(alCons(nth(0, g), alCons(nhdr, alCons(nth(0, r), full))), []any{nth(0, st2), nth(1, st2), nth(2, st)})
}

// Lowercase trait bounds of one type parameter of a template, or `t` when the template leaves it unconstrained.
func xaTrBoundsOf(nm any, cps any) any {
	if (cps == nil) {
		return true
	} else if alEqual(nm, alHead(alHead(cps))) {
		return xaTrLowList(alTail(alHead(cps)), nil)
	} else {
		return xaTrBoundsOf(nm, alTail(cps))
	}
}

// Lowercases every name of a list.
func xaTrLowList(xs any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		return xaTrLowList(alTail(xs), alCons(stringDowncase(alHead(xs)), acc))
	}
}

// Maps every type parameter of a template to its bounds for the abstract-mode rewriter.
func xaTrAbsTps(alltp any, cps any, acc any) any {
	if (alltp == nil) {
		return acc
	} else {
		return xaTrAbsTps(alTail(alltp), cps, xaAvlPut(alHead(alltp), xaTrBoundsOf(alHead(alltp), cps), acc))
	}
}

// Builds the abstract check copy `<fn>__xat__chk` of a constrained generic template: the template with its type
// variables kept abstract (constraints dropped) and its body rewritten in abstract mode, where a trait call on a
// type variable must be covered by that variable's bounds and becomes a typed stub, and a constrained generic
// call checks its constraints and calls the callee's own check copy. Emitted as a private definition, the copy
// is typechecked and capability-checked like any dead code, so a template is checked even when nothing calls
// it, while the tree shaker drops the copy from the binary; nothing ever calls it.
func xaTrMakeChk(fnlow any, ctx any, st any) any {
	g := alTail(xaAvlGet(alCat("g:", fnlow), ctx))
	alltp := nth(10, g)
	tps := xaAvlPut(" ?abs", true, xaTrAbsTps(alltp, nth(8, g), nil))
	hps := xaAppendFast(xaTrSyms(alltp, nil), xaTrEffSyms(nth(11, g), nil))
	nhdr := alCons(alSym(xaTrChkName(fnlow)), hps)
	spl := func() any { if alTruthy(nth(3, g)) { return xaTrSplitRet(nth(4, g)) }; return alCons(nil, nil) }()
	r := xaTrRwSigBody(
		nth(2, g),
		nth(7, g),
		xaTrParamsEnv(nth(2, g), nil),
		alHead(spl),
		alTail(spl),
		tps,
		ctx,
		st,
	)
	ret := func() any { if (alTail(spl) == nil) { return nth(4, g) }; return []any{alHead(spl), nth(1, r)} }()
	tail := func() any { if alTruthy(nth(5, g)) { return alCons(nth(6, g), nth(2, r)) }; return nth(2, r) }()
	full := func() any { if alTruthy(nth(3, g)) { return alCons(alSym("->"), alCons(ret, tail)) }; return tail }()
	return []any{alCons(alSym("defun-local"), alCons(nhdr, alCons(nth(0, r), full))), nth(3, r)}
}

// Drains the specialization worklist, emitting each instance and queueing the ones it reaches.
func xaTrDrain(st any, ctx any, acc any) any {
	if (nth(1, st) == nil) {
		return alCons(reverse(acc), st)
	} else {
		it := alHead(nth(1, st))
		r := xaTrMakeSpec(it, ctx, []any{nth(0, st), alTail(nth(1, st)), nth(2, st)})
		return xaTrDrain(alTail(r), ctx, alCons(alHead(r), acc))
	}
}

// Walks the top level, replacing each constrained generic template by its abstract check copy and rewriting
// every other definition and expression; a form left wrapped by module flattening is rewritten inside its
// `__xa_mod_top` wrapper the same way.
func xaTrRwTop(forms any, ctx any, st any, acc any) any {
	if (forms == nil) {
		return []any{reverse(acc), st}
	} else {
		f := alHead(forms)
		if (pairp(f) && symbolp(alHead(f)) && pairp(alTail(f))) {
			hn := stringDowncase(alStr(alHead(f)))
			if (alTruthy(xaStrIn(hn, "defun", "defun-local", "def", "def-")) && pairp(alTail(alTail(f)))) {
				hi := xaParseFnHdr(nth(1, f), "Function error")
				r := func() any { if alTruthy(xaSbHasP(alCat("g:", nth(0, hi)), ctx)) { return xaTrMakeChk(nth(0, hi), ctx, st) }; return xaTrRwDef(f, hi, ctx, st) }()
				return xaTrRwTop(alTail(forms), ctx, nth(1, r), alCons(nth(0, r), acc))
			} else if alTruthy(xaStrIn(
				hn,
				"export",
				"extern-c",
				"export-c",
				"defmacro",
				"__xa_mod_priv_meta",
				"__xa_type_meta",
				"__xa_struct_meta",
				"__xa_data_meta",
			)) {
				return xaTrRwTop(alTail(forms), ctx, st, alCons(f, acc))
			} else if (alEqual(hn, "__xa_mod_top") && pairp(alTail(alTail(f)))) {
				r := xaTrRwTop1([]any{nth(2, f)}, ctx, st)
				return xaTrRwTop(
					alTail(forms),
					ctx,
					nth(1, r),
					alCons([]any{alSym("__xa_mod_top"), nth(1, f), alHead(nth(0, r))}, acc),
				)
			} else {
				r := xaTrRwExpr(f, nil, nil, ctx, st)
				return xaTrRwTop(alTail(forms), ctx, nth(2, r), alCons(nth(0, r), acc))
			}
		} else {
			return xaTrRwTop(alTail(forms), ctx, st, alCons(f, acc))
		}
	}
}

// Indirection keeping `xa-tr-rw-top` free of non-tail direct self-recursion.
func xaTrRwTop1(forms any, ctx any, st any) any {
	return xaTrRwTop(forms, ctx, st, nil)
}

// Start index of the last `__xat_` marker of a generated name: the split point between `<fn>` and its suffix.
func xaTrLastXat(s any, i any, best any) any {
	j := stringFind(s, "__xat_", i)
	if (j < 0) {
		return best
	} else {
		return xaTrLastXat(s, (j + 1), j)
	}
}

// Lowercase names of the module-qualified definitions the trait passes generated (the specializations and check
// copy of a module's constrained generic): exactly the `__xat_` names containing `/`, since user code can bind
// no `__xat_` name and an impl helper name never contains `/`.
func xaTrGenQualNames(forms any, acc any) any {
	if (forms == nil) {
		return acc
	} else {
		f := alHead(forms)
		nm := func() any {
			if (pairp(f) &&
				symbolp(alHead(f)) &&
				pairp(alTail(f)) &&
				alTruthy(xaStrIn(stringDowncase(alStr(alHead(f))), "defun", "defun-local", "def", "def-"))) {
				return xaTrDefName(f)
			} else {
				return nil
			}
		}()
		return xaTrGenQualNames(
			alTail(forms),
			func() any { if (alTruthy(nm) && alTruthy(xaTrReservedNameP(nm)) && (stringFind(nm, "/", 0) >= 0)) { return alCons(nm, acc) }; return acc }(),
		)
	}
}

// Grants one module authorization slot per generated module-qualified name.
func xaTrAuthCounts(names any, ac any) any {
	if (names == nil) {
		return ac
	} else {
		return xaTrAuthCounts(alTail(names), xaModAcInc(alCat("fn:", alHead(names)), ac))
	}
}

// Gives each generated module-qualified name the privacy of its template: a specialization or check copy of a
// module-private generic stays private to that module.
func xaTrAuthPriv(names any, pm any) any {
	if (names == nil) {
		return pm
	} else {
		nm := alHead(names)
		tm := xaAvlGet(alSub(nm, 0, xaTrLastXat(nm, 0, 0)), pm)
		return xaTrAuthPriv(
			alTail(names),
			func() any { if (tm == nil) { return pm }; return xaAvlPut(nm, alTail(tm), pm) }(),
		)
	}
}

// Carries the owning module of every impl helper Pass A lowered into the module privacy map, under the
// `__xat_own:<helper>` keys the enforcement pass reads. A key of that shape names no symbol a program can
// reference, so it extends the map without changing what it says about any name.
func xaTrOwnPrivs(owners any, pm any) any {
	if (owners == nil) {
		return pm
	} else {
		return xaTrOwnPrivs(
			alTail(owners),
			xaAvlPut(alCat("__xat_own:", alHead(alHead(owners))), alTail(alHead(owners)), pm),
		)
	}
}

// Rewrites the first module privacy record with the generated names authorized and every module impl helper's
// owning module recorded.
func xaTrAuthModLoop(forms any, names any, owners any, done any, acc any) any {
	if (forms == nil) {
		return reverse(acc)
	} else {
		f := alHead(forms)
		if ((done == nil) &&
			pairp(f) &&
			alEqual(alHead(f), alSym("__xa_mod_priv_meta")) &&
			pairp(alTail(f))) {
			return xaTrAuthModLoop(
				alTail(forms),
				names,
				owners,
				true,
				alCons([]any{
					alSym("__xa_mod_priv_meta"),
					xaTrAuthPriv(names, xaTrOwnPrivs(owners, nth(1, f))),
					xaTrAuthCounts(names, xaNthSafe(2, f)),
				}, acc),
			)
		} else {
			return xaTrAuthModLoop(alTail(forms), names, owners, done, alCons(f, acc))
		}
	}
}

// Module flattening authorizes every `mod/name` definition it emits, and the enforcement pass rejects any other
// one as forged. A constrained generic declared inside a `(module ...)` is specialized under its qualified
// name, so the generated names are authorized here, keeping each owned by its module for privacy; the impl
// helpers of a module's `(impl ...)` keep that module's privacy through their recorded owner, and `extra`
// carries the same record for the helpers a module's parameterized impl was monomorphized into.
func xaTrAuthMod(forms any, ctx any, extra any) any {
	names := xaTrGenQualNames(forms, nil)
	owners := xaAppendFast(xaTrOwnKs(xaAvlKeysStk([]any{ctx}, nil), ctx, nil), extra)
	if ((names == nil) && (owners == nil)) {
		return forms
	} else {
		return xaTrAuthModLoop(forms, names, owners, nil, nil)
	}
}

// The owning module of every specialization Pass B built from a module's parameterized impl, read back from
// the `so:` keys of the worklist state. Such a helper is named only when its instance is queued, so its owner
// is carried through the worklist rather than through the trait table.
func xaTrSpecOwnerKs(ks any, seen any, acc any) any {
	if (ks == nil) {
		return reverse(acc)
	} else {
		k := alHead(ks)
		return xaTrSpecOwnerKs(
			alTail(ks),
			seen,
			func() any { if ((alLen(k) > 3) && alEqual(alSub(k, 0, 3), "so:")) { return alCons(alCons(alSub(k, 3, alLen(k)), alTail(xaAvlGet(k, seen))), acc) }; return acc }(),
		)
	}
}

// The impl helpers a module's impl lowered to, each paired with the module that wrote it, read back from the
// `io:` keys of the trait table.
func xaTrOwnKs(ks any, ctx any, acc any) any {
	if (ks == nil) {
		return reverse(acc)
	} else {
		k := alHead(ks)
		return xaTrOwnKs(
			alTail(ks),
			ctx,
			func() any { if ((alLen(k) > 3) && alEqual(alSub(k, 0, 3), "io:")) { return alCons(alCons(alSub(k, 3, alLen(k)), alTail(xaAvlGet(k, ctx))), acc) }; return acc }(),
		)
	}
}

// Pass B entry point: rejects trait methods that would capture an existing name, then direct dispatch, one
// abstract check copy per template, and every reachable monomorphized instance, appended in order.
func xaTrPassB(forms any, ctx0 any) any {
	ctx := xaTrCollectSigs(forms, xaTrCollectDmetas(forms, ctx0))
	_col := xaTrChkCollisions(xaAvlKeysStk([]any{ctx}, nil), ctx)
	r := xaTrRwTop(forms, ctx, []any{nil, nil, 0}, nil)
	d := xaTrDrain(nth(1, r), ctx, nil)
	seen := nth(0, alTail(d))
	return xaTrAuthMod(
		xaAppendFast(nth(0, r), alHead(d)),
		ctx,
		xaTrSpecOwnerKs(xaAvlKeysStk([]any{seen}, nil), seen, nil),
	)
}

// Seeds the macro table with a sibling module's `__xa_struct_meta` declaration for separate `.xao` compilation.
func xaMacSeedStructMeta(f any, stbl any) any {
	nstr := nth(1, f)
	nf := nth(2, f)
	ftypes := func() any { if pairp(alTail(alTail(alTail(f)))) { return nth(3, f) }; return nil }()
	ntparams := func() any { if (pairp(alTail(alTail(alTail(alTail(f))))) && numberp(nth(4, f))) { return nth(4, f) }; return 0 }()
	tparams := func() any { if pairp(alTail(alTail(alTail(alTail(alTail(alTail(f))))))) { return nth(6, f) }; return nil }()
	isf64raw := alAnd(alEqual(ntparams, 0), func() any { return xaTypAllF64FieldsP(ftypes) })
	isi64raw := func() any { if alTruthy(isf64raw) { return nil }; return alAnd(alEqual(ntparams, 0), func() any { return xaTypAllI64FieldsP(ftypes) }) }()
	rk := func() any {
		if alTruthy(isf64raw) {
			return alSym("f64")
		} else if alTruthy(isi64raw) {
			return alSym("i64")
		} else {
			return nil
		}
	}()
	st1 := xaAvlPut(alCat("__typ_decl:", nstr), []any{nil, ntparams, tparams}, stbl)
	st2 := func() any { if (rk == nil) { return st1 }; return xaAvlPut(alCat("__struct_raw:", nstr), rk, st1) }()
	return xaAvlPut(nstr, alCons(alSym(alCat("__struct_", nstr)), nf), st2)
}

// Seeds the macro table with a sibling module's `__xa_data_meta` ADT tags and variants for separate `.xao` compilation,
// failing closed when a different type already owns the same tag base (two units must never share a discriminant range).
func xaMacSeedDataMeta(f any, stbl any) any {
	tname := nth(1, f)
	base := nth(2, f)
	owner := xaAvlGet(alCat("__data_base:", alStr(base)), stbl)
	_bchk := func() any { if ((owner == nil) || alEqual(alTail(owner), tname)) { return true }; return func() any { panic(alCat("Data error: ADT tag base ", alCat(alStr(base), alCat(" is shared by ", alCat(alTail(owner), alCat(" and ", tname)))))) }() }()
	vmeta := nth(3, f)
	ntparams := func() any { if (pairp(alTail(alTail(alTail(alTail(f))))) && numberp(nth(4, f))) { return nth(4, f) }; return 0 }()
	tparams := func() any { if pairp(alTail(alTail(alTail(alTail(alTail(f)))))) { return nth(5, f) }; return nil }()
	rawvars := func() any { if pairp(alTail(alTail(alTail(alTail(alTail(alTail(f))))))) { return nth(6, f) }; return nil }()
	__th_1 := stbl
	__th_2 := xaAvlPut(alCat("__data_base:", alStr(base)), tname, __th_1)
	__th_3 := xaAvlPut(
		alCat("__data_type:", tname),
		[]any{tname, base, vmeta, ntparams, tparams, rawvars},
		__th_2,
	)
	__th_4 := xaAvlPut(alCat("__typ_decl:", tname), []any{true, ntparams, tparams}, __th_3)
	return xaMacDataPutVars(vmeta, tname, base, vmeta, __th_4)
}

// Extracts the generic type-parameter list from either `__xa_struct_meta` or `__xa_data_meta`.
func xaMacMetaTparams(f any) any {
	if alEqual(alHead(f), alSym("__xa_struct_meta")) {
		if pairp(alTail(alTail(alTail(alTail(alTail(alTail(f))))))) {
			return nth(6, f)
		} else {
			return nil
		}
	} else if pairp(alTail(alTail(alTail(alTail(alTail(f)))))) {
		return nth(5, f)
	} else {
		return nil
	}
}

// Checks whether a qualified name `mod/base` belongs to a sibling module in `seed-mods` that does NOT export `base`.
func xaMacSeedIsPrivP(nm any, seedMods any) any {
	if (seedMods == nil) {
		return nil
	} else {
		sl := xaModLastSlash(nm, 0, -1)
		if (sl <= 0) {
			return nil
		} else {
			mhit := xaAvlGet(alSub(nm, 0, sl), seedMods)
			if (mhit == nil) {
				return nil
			} else {
				return (xaSbHasP(alSub(nm, (sl + 1), alLen(nm)), nth(0, alTail(mhit))) == nil)
			}
		}
	}
}

// Filters a sibling `__xa_data_meta` variant list to exclude module-private variants before registering `__data_var:` pattern heads.
func xaMacSeedPubVmeta(vmeta any, seedMods any, acc any) any {
	if (vmeta == nil) {
		return reverse(acc)
	} else {
		ent := alHead(vmeta)
		vname := stringDowncase(alHead(ent))
		return xaMacSeedPubVmeta(
			alTail(vmeta),
			seedMods,
			func() any { if alTruthy(xaMacSeedIsPrivP(vname, seedMods)) { return acc }; return alCons(ent, acc) }(),
		)
	}
}

// Registers a sibling `__xa_data_meta` into `stbl` while omitting module-private variants from pattern matching,
// failing closed when a different type already owns the same tag base.
func xaMacSeedDataMetaVis(f any, seedMods any, stbl any) any {
	tname := stringDowncase(nth(1, f))
	base := nth(2, f)
	owner := xaAvlGet(alCat("__data_base:", alStr(base)), stbl)
	_bchk := func() any { if ((owner == nil) || alEqual(alTail(owner), tname)) { return true }; return func() any { panic(alCat("Data error: ADT tag base ", alCat(alStr(base), alCat(" is shared by ", alCat(alTail(owner), alCat(" and ", tname)))))) }() }()
	vmeta := nth(3, f)
	ntparams := func() any { if (pairp(alTail(alTail(alTail(alTail(f))))) && numberp(nth(4, f))) { return nth(4, f) }; return 0 }()
	tparams := func() any { if pairp(alTail(alTail(alTail(alTail(alTail(f)))))) { return nth(5, f) }; return nil }()
	rawvars := func() any { if pairp(alTail(alTail(alTail(alTail(alTail(alTail(f))))))) { return nth(6, f) }; return nil }()
	pubVmeta := func() any { if (seedMods == nil) { return vmeta }; return xaMacSeedPubVmeta(vmeta, seedMods, nil) }()
	s0 := xaAvlPut(
		alCat("__data_base:", alStr(base)),
		tname,
		xaAvlPut(
			alCat("__data_type:", tname),
			[]any{tname, base, vmeta, ntparams, tparams, rawvars},
			xaAvlPut(alCat("__typ_decl:", tname), []any{true, ntparams, tparams}, stbl),
		),
	)
	return xaMacDataPutVars(pubVmeta, tname, base, vmeta, s0)
}

// Tail-recursive worker for `xa-mac-seed-metas` respecting sibling module export privacy from `seed-mods`.
func xaMacSeedMetasLoop(ms any, seedMods any, stbl any, alltp any) any {
	if (ms == nil) {
		return xaAvlPut("__all_tparams", alltp, stbl)
	} else {
		f := alHead(ms)
		if (pairp(f) && alEqual(alHead(f), alSym("__xa_struct_meta"))) {
			nm := stringDowncase(nth(1, f))
			s1 := func() any {
				if alTruthy(xaMacSeedIsPrivP(nm, seedMods)) {
					return xaAvlPut(
						alCat("__typ_decl:", nm),
						[]any{
							true,
							func() any { if (pairp(alTail(alTail(alTail(alTail(f))))) && numberp(nth(4, f))) { return nth(4, f) }; return 0 }(),
							xaMacMetaTparams(f),
						},
						stbl,
					)
				} else {
					return xaMacSeedStructMeta(f, stbl)
				}
			}()
			return xaMacSeedMetasLoop(alTail(ms), seedMods, s1, xaStrListToAvl(xaMacMetaTparams(f), alltp))
		} else if (pairp(f) && alEqual(alHead(f), alSym("__xa_data_meta"))) {
			return xaMacSeedMetasLoop(
				alTail(ms),
				seedMods,
				xaMacSeedDataMetaVis(f, seedMods, stbl),
				xaStrListToAvl(xaMacMetaTparams(f), alltp),
			)
		} else if (pairp(f) && alEqual(alHead(f), alSym("__xa_data_base"))) {
			return xaMacSeedMetasLoop(
				alTail(ms),
				seedMods,
				xaAvlPut(alCat("__data_base_pin:", stringDowncase(nth(1, f))), nth(2, f), stbl),
				alltp,
			)
		} else {
			return xaMacSeedMetasLoop(alTail(ms), seedMods, stbl, alltp)
		}
	}
}

// Populates an initial macro table and `__all_tparams` set from cross-module interface metadata forms. A linker
// `(__xa_data_base "name" base)` pin records the whole-program tag base the unit's own `data name` must take.
func xaMacSeedMetas(ms any, stbl any, alltp any) any {
	return xaMacSeedMetasLoop(ms, xaModIfmMods(ms, nil), stbl, alltp)
}

// Runs macro expansion seeded with sibling-module `__xa_struct_meta`/`__xa_data_meta`/`__xa_type_meta` interfaces for
// incremental `.xao` builds.
func xaExpandMacrosSeeded(forms0 any, ifm any) any {
	if (ifm == nil) {
		return xaExpandMacros(forms0)
	} else if ((xaMacTopNeedsP(forms0) == nil) &&
		(xaTaHasAliasP(forms0, ifm) == nil) &&
		(xaTrNeedsP(forms0) == nil) &&
		(xaTrIfmNeedsP(ifm) == nil)) {
		return forms0
	} else {
		_pre := xaModChkPrivsPre(forms0)
		need := alOr(xaTrNeedsP(forms0), func() any { return xaTrIfmNeedsP(ifm) })
		pa := func() any { if alTruthy(need) { return xaTrPassA(forms0, xaTrSeedCtx(ifm, nil)) }; return nil }()
		forms := xaExpandTypeAliasesIf(
			func() any { if alTruthy(need) { return alHead(pa) }; return forms0 }(),
			ifm,
		)
		seed := xaMacSeedMetas(ifm, nil, nil)
		alltp := func() any {
			h := xaAvlGet("__all_tparams", seed)
			if (h == nil) {
				return nil
			} else {
				return alTail(h)
			}
		}()
		st1 := xaMacCollectHdrs(forms, seed, alltp)
		stbl := xaMacCollectBodies(forms, st1)
		res0 := xaMacExpandTopLoop(forms, stbl, alCons(1, xaMacUsedNames(forms, nil)), nil)
		return xaModEnforcePrivsOpts(
			func() any { if alTruthy(need) { return xaTrPassB(res0, alTail(pa)) }; return res0 }(),
			nil,
		)
	}
}

// Reserved stdlib names: a program may define xa-std-* only when it carries the
// complete genuine stdlib itself (the compiler compiling its own sources).
// Predicate testing whether a symbol name starts with the reserved `xa-std-` embedded-stdlib prefix.
func xaPrepStdNameP(s any) any {
	low := stringDowncase(s)
	return ((alLen(low) >= 7) && alEqual(alSub(low, 0, 7), "xa-std-"))
}

// Private embedded-stdlib entry points that library code (`lib/result.aln`) calls directly so a user override of the
// public name (`pvec-len`, `pvec-ref`, `try-parse-lisp`) cannot hijack it; any reference embeds the stdlib.
func xaStdTwinNameP(nm any) any {
	return (alEqual(nm, "xa-pvec-ok-p") ||
		alEqual(nm, "xa-pvec-len") ||
		alEqual(nm, "xa-pvec-ref") ||
		alEqual(nm, "xa-std-parse-lisp-try"))
}

// Collects (as an AVL set) the lowercase names the embedded stdlib defines that are neither public API (users may
// override `pvec-len`, `get-or`, ...) nor `xa-std-*` (guarded by the complete-stdlib rule): every private `xa-pvec-*`.
func xaPrepStdPrivateNames(std any, acc any) any {
	if (std == nil) {
		return acc
	} else {
		f := alHead(std)
		if (pairp(f) &&
			symbolp(alHead(f)) &&
			pairp(alTail(f)) &&
			symbolp(nth(1, f)) &&
			alTruthy(xaPrepDefHeadP(stringDowncase(alStr(alHead(f)))))) {
			nm := stringDowncase(alStr(nth(1, f)))
			return xaPrepStdPrivateNames(
				alTail(std),
				func() any { if (alTruthy(xaPubStdNameP(nm)) || alTruthy(xaPrepStdNameP(nm))) { return acc }; return xaAvlPut(nm, true, acc) }(),
			)
		} else {
			return xaPrepStdPrivateNames(alTail(std), acc)
		}
	}
}

// Returns the first user top-level definition whose name is a private embedded-stdlib helper (which would replace
// it for every stdlib caller, e.g. `xa-pvec-empty-node` hijacking `pvec-empty`), or nil.
func xaPrepFirstPrivateDef(forms any, priv any) any {
	if (forms == nil) {
		return nil
	} else {
		f0 := alHead(forms)
		f := func() any { if (pairp(f0) && alEqual(alHead(f0), alSym("__xa_mod_top")) && pairp(alTail(alTail(f0)))) { return nth(2, f0) }; return f0 }()
		nm := func() any { if (pairp(f) && symbolp(alHead(f)) && pairp(alTail(f))) { return xaDefHdrName(nth(1, f)) }; return nil }()
		if ((!(nm == nil)) &&
			alTruthy(xaPrepDefHeadP(stringDowncase(alStr(alHead(f))))) &&
			(!(xaSbHasP(stringDowncase(alStr(nm)), priv) == nil))) {
			return alStr(nm)
		} else {
			return xaPrepFirstPrivateDef(alTail(forms), priv)
		}
	}
}

// Recognizes top-level value/function definition heads (`defun`, `defun-local`, `def`, `def-`, `defvar`).
func xaPrepDefHeadP(hn any) any {
	return (alEqual(hn, "defun") ||
		alEqual(hn, "defun-local") ||
		alEqual(hn, "def") ||
		alEqual(hn, "def-") ||
		alEqual(hn, "defvar"))
}

// Collects all `xa-std-*` definitions written by user code into an AVL set for complete-stdlib verification.
func xaPrepUserStdDefs(forms any, acc any) any {
	if (forms == nil) {
		return acc
	} else {
		f0 := alHead(forms)
		f := func() any { if (pairp(f0) && alEqual(alHead(f0), alSym("__xa_mod_top")) && pairp(alTail(alTail(f0)))) { return nth(2, f0) }; return f0 }()
		if (pairp(f) && symbolp(alHead(f))) {
			if (alTruthy(xaPrepDefHeadP(stringDowncase(alStr(alHead(f))))) &&
				pairp(alTail(f)) &&
				(!(xaDefHdrName(nth(1, f)) == nil)) &&
				alTruthy(xaPrepStdNameP(alStr(xaDefHdrName(nth(1, f)))))) {
				return xaPrepUserStdDefs(
					alTail(forms),
					xaAvlPut(stringDowncase(alStr(xaDefHdrName(nth(1, f)))), true, acc),
				)
			} else {
				return xaPrepUserStdDefs(alTail(forms), acc)
			}
		} else {
			return xaPrepUserStdDefs(alTail(forms), acc)
		}
	}
}

// Returns the first embedded-stdlib `xa-std-*` function missing from user code, or nil if the full stdlib is present.
func xaPrepStdMissing(std any, defs any) any {
	if (std == nil) {
		return nil
	} else {
		f := alHead(std)
		if (pairp(f) && symbolp(nth(1, f)) && alTruthy(xaPrepStdNameP(alStr(nth(1, f))))) {
			if (xaSbHasP(stringDowncase(alStr(nth(1, f))), defs) == nil) {
				return alStr(nth(1, f))
			} else {
				return xaPrepStdMissing(alTail(std), defs)
			}
		} else {
			return xaPrepStdMissing(alTail(std), defs)
		}
	}
}

// Finds the first user-defined `xa-std-*` symbol name to report in reserved-name diagnostics.
func xaPrepFirstStdDef(forms any) any {
	if (forms == nil) {
		return "xa-std-"
	} else {
		f0 := alHead(forms)
		f := func() any { if (pairp(f0) && alEqual(alHead(f0), alSym("__xa_mod_top")) && pairp(alTail(alTail(f0)))) { return nth(2, f0) }; return f0 }()
		nm := func() any { if (pairp(f) && symbolp(alHead(f)) && pairp(alTail(f))) { return xaDefHdrName(nth(1, f)) }; return nil }()
		if ((!(nm == nil)) &&
			alTruthy(xaPrepDefHeadP(stringDowncase(alStr(alHead(f))))) &&
			alTruthy(xaPrepStdNameP(alStr(nm)))) {
			return alStr(nm)
		} else {
			return xaPrepFirstStdDef(alTail(forms))
		}
	}
}

// User programs may redefine builtin names (reverse, get, str, ...), including via generic headers
// `(def (name tv...) ...)`. The embedded stdlib is compiled in the same namespace, so its calls to such
// builtins are respelled __xa_b_<name> (always the real builtin) before it is parsed.
// Collects builtin names redefined by user code so embedded-stdlib calls to them can be respelled `__xa_b_<name>`.
func xaPrepShadowNames(forms any, acc any) any {
	if (forms == nil) {
		return acc
	} else {
		f0 := alHead(forms)
		f := func() any { if (pairp(f0) && alEqual(alHead(f0), alSym("__xa_mod_top")) && pairp(alTail(alTail(f0)))) { return nth(2, f0) }; return f0 }()
		nm := func() any { if (pairp(f) && symbolp(alHead(f)) && pairp(alTail(f))) { return xaDefHdrName(nth(1, f)) }; return nil }()
		if ((!(nm == nil)) &&
			alTruthy(xaPrepDefHeadP(stringDowncase(alStr(alHead(f))))) &&
			((xaBuiltinInfo(stringDowncase(alStr(nm))) == nil) == nil)) {
			return xaPrepShadowNames(alTail(forms), alCons(stringDowncase(alStr(nm)), acc))
		} else {
			return xaPrepShadowNames(alTail(forms), acc)
		}
	}
}

// Tests whether the byte following a candidate builtin name in stdlib source text is a Lisp token delimiter.
func xaPrepDelimP(txt any, e any) any {
	if (e >= alLen(txt)) {
		return true
	} else {
		c := alAt(txt, e)
		return (alEqual(c, 32) || alEqual(c, 10) || alEqual(c, 41) || alEqual(c, 9))
	}
}

// Rewrites all call-position occurrences of `(<builtin>` in embedded-stdlib source text to `(__xa_b_<builtin>`.
func xaPrepRenameLoop(txt any, pat any, pos any, acc any) any {
	p := stringFind(txt, pat, pos)
	if (p < 0) {
		return xaJoinRev(alCons(alSub(txt, pos, alLen(txt)), acc))
	} else {
		e := (p + alLen(pat))
		if alTruthy(xaPrepDelimP(txt, e)) {
			return xaPrepRenameLoop(
				txt,
				pat,
				e,
				alCons(alCat("(__xa_b_", alSub(pat, 1, alLen(pat))), alCons(alSub(txt, pos, p), acc)),
			)
		} else {
			return xaPrepRenameLoop(txt, pat, e, alCons(alSub(txt, pos, e), acc))
		}
	}
}

// Applies `__xa_b_` call-site renaming across embedded-stdlib source text for every user-shadowed builtin.
func xaPrepRenameAll(txt any, names any) any {
	if (names == nil) {
		return txt
	} else {
		return xaPrepRenameAll(xaPrepRenameLoop(txt, alCat("(", alHead(names)), 0, nil), alTail(names))
	}
}

// Embedded-stdlib call sites (and value refs like (apply vec ...)) that a user definition would otherwise
// hijack are spelled __xa_b_<builtin>; they always resolve to the real builtin, never a user def.
func xaBiAliasP(hname any) any {
	return ((alLen(hname) > 7) &&
		(alAt(hname, 0) == 95) &&
		(alAt(hname, 1) == 95) &&
		alEqual(alSub(hname, 0, 7), "__xa_b_"))
}

// Strips the internal `__xa_b_` builtin-alias prefix when present to recover the canonical builtin name.
func xaBiName(hname any) any {
	if alTruthy(xaBiAliasP(hname)) {
		return alSub(hname, 7, alLen(hname))
	} else {
		return hname
	}
}

// True when `nm` is bound by a top-level `(extern-c ...)` of this module (` ?extern_c:<name>` in the struct table
// `st`). Lowering resolves such a name before any builtin of the same name (xa-air-l-plan-call-opts), as a call and
// as a value, so every effect, capability and purity check must read it as a foreign function (`!ffi`), never as the
// builtin it shadows. A `__xa_b_` alias is never an `extern-c` name, so it keeps the builtin, exactly as in lowering.
func xaExternCP(nm any, st any) any {
	return alAnd(
		(!(st == nil)),
		func() any {
			return alAnd(
				xaSbHasP(" ?has_extern_c", st),
				func() any {
					return xaSbHasP(alCat(" ?extern_c:", nm), st)
				},
			)
		},
	)
}

// Literal substring replacement loop used to rewrite `(apply vec ` to `(apply __xa_b_vec ` in embedded stdlib text.
func xaPrepRenameSubLoop(txt any, pat any, rep any, pos any, acc any) any {
	p := stringFind(txt, pat, pos)
	if (p < 0) {
		return xaJoinRev(alCons(alSub(txt, pos, alLen(txt)), acc))
	} else {
		e := (p + alLen(pat))
		return xaPrepRenameSubLoop(txt, pat, rep, e, alCons(rep, alCons(alSub(txt, pos, p), acc)))
	}
}

// Returns parsed embedded-stdlib forms, reparsing with `__xa_b_` aliases only when user code shadows a builtin.
func xaPrepStdForms(expanded any) any {
	names := xaPrepShadowNames(expanded, nil)
	std0 := func() any {
		if (names == nil) {
			return xaStdEmbeddedForms()
		} else {
			txt0 := xaStdEmbeddedText()
			txt1 := func() any { if alTruthy(xaStrInListP("vec", names)) { return xaPrepRenameSubLoop(txt0, "(apply vec ", "(apply __xa_b_vec ", 0, nil) }; return txt0 }()
			return xaStdParseLisp(xaPrepRenameAll(txt1, names))
		}
	}()
	return alCons([]any{alSym("__xa_std_begin")}, xaAppendFast(std0, []any{[]any{alSym("__xa_std_end")}}))
}

// Cheap pre-filter for `xa-prep-check-reserved-std`: does any expanded top-level def name start with `xa-`?
func xaPrepHasXaDefP(forms any) any {
	if (forms == nil) {
		return nil
	} else {
		f0 := alHead(forms)
		f := func() any { if (pairp(f0) && alEqual(alHead(f0), alSym("__xa_mod_top")) && pairp(alTail(alTail(f0)))) { return nth(2, f0) }; return f0 }()
		nm := func() any {
			if (pairp(f) &&
				symbolp(alHead(f)) &&
				pairp(alTail(f)) &&
				alTruthy(xaPrepDefHeadP(stringDowncase(alStr(alHead(f)))))) {
				return xaDefHdrName(nth(1, f))
			} else {
				return nil
			}
		}()
		ns := func() any { if (nm == nil) { return "" }; return stringDowncase(alStr(nm)) }()
		if ((alLen(ns) >= 3) && alEqual(alSub(ns, 0, 3), "xa-") && (!(alEqual(ns, "xa-cli-main")))) {
			return true
		} else {
			return xaPrepHasXaDefP(alTail(forms))
		}
	}
}

// Enforces the same private-stdlib and partial-`xa-std-*` reservation as `xa-prep-embed-std` even when
// `embed` is nil (e.g. `air-m4b` / JIT fast paths that skip stdlib prepending).
func xaPrepCheckReservedStd(expanded any) any {
	if (xaPrepHasXaDefP(expanded) == nil) {
		return expanded
	} else {
		defs := xaPrepUserStdDefs(expanded, nil)
		std := xaStdEmbeddedForms()
		if (defs == nil) {
			pdef := xaPrepFirstPrivateDef(expanded, xaPrepStdPrivateNames(std, nil))
			if (pdef == nil) {
				return expanded
			} else {
				panic(alCat("Reserved internal name: ", alCat(pdef, " (private embedded stdlib helpers such as xa-pvec-* cannot be redefined)")))
			}
		} else {
			miss := xaPrepStdMissing(std, defs)
			if (miss == nil) {
				return expanded
			} else {
				panic(alCat("Reserved internal name: ", alCat(xaPrepFirstStdDef(expanded), alCat(" (xa-std-* names belong to the embedded stdlib; a program may only define them when it defines the complete stdlib, missing ", alCat(miss, ")")))))
			}
		}
	}
}

// Prepends the embedded stdlib to expanded user forms (rejecting user redefinitions of its private helpers), or
// validates a complete self-hosted stdlib when user defines `xa-std-*`.
func xaPrepEmbedStd(expanded any) any {
	defs := xaPrepUserStdDefs(expanded, nil)
	std := xaPrepStdForms(expanded)
	if (defs == nil) {
		pdef := xaPrepFirstPrivateDef(expanded, xaPrepStdPrivateNames(std, nil))
		if (pdef == nil) {
			return xaAppendFast(std, expanded)
		} else {
			panic(alCat("Reserved internal name: ", alCat(pdef, " (private embedded stdlib helpers such as xa-pvec-* cannot be redefined)")))
		}
	} else {
		miss := xaPrepStdMissing(std, defs)
		if (miss == nil) {
			return expanded
		} else {
			panic(alCat("Reserved internal name: ", alCat(xaPrepFirstStdDef(expanded), alCat(" (xa-std-* names belong to the embedded stdlib; a program may only define them when it defines the complete stdlib, missing ", alCat(miss, ")")))))
		}
	}
}

// Code handed to the compiler as DATA (xa-jit-sandbox / --eval-fast / daemon compile / --jit-aln forms parsed with the
// stdlib parse-lisp) carries `#(...)` literals as real vector objects, whereas the file reader produces
// (__xa_vec_lit ...) forms. Normalise them so a vector literal means the same thing on every path (quoted or not).
// The same pass gives f64 literals (the readers return boxed f64 atoms for 1.5, -0.0, 1e5, ...) their meaning:
// an f64 atom in code position becomes (quote <f64>) -- a boxed constant built once at init and typed "f64" -- an
// f64 atom inside quoted data stays as is, and an f64 case key is a compile error (case keys compare with eq/equal
// semantics that do not exist for floats; use if with f64= instead).
// Visit kinds: 1 = code, 4 = quoted data, 5 = case clause, 6 = case key; frame kinds 2 / 3 rebuild a list / vec literal.
func xaNvlHasVecList(xs any, rem any) any {
	if pairp(xs) {
		hd := alHead(xs)
		tl := alTail(xs)
		if (vecp(hd) || f64p(hd)) {
			return true
		} else if pairp(hd) {
			return xaNvlHasVecList(tl, alCons(hd, rem))
		} else {
			return xaNvlHasVecList(tl, rem)
		}
	} else if (vecp(xs) || f64p(xs)) {
		return true
	} else {
		return xaNvlHasVec(rem)
	}
}

// Fast-path scan detecting whether an AST contains any raw vector or f64 literal atoms needing normalization.
func xaNvlHasVec(stk any) any {
	if (stk == nil) {
		return nil
	} else if (!pairp(stk)) {
		return (vecp(stk) || f64p(stk))
	} else {
		x := alHead(stk)
		rem := alTail(stk)
		if pairp(x) {
			return xaNvlHasVecList(x, rem)
		} else if (vecp(x) || f64p(x)) {
			return true
		} else {
			return xaNvlHasVec(rem)
		}
	}
}

// Pushes raw vector literal elements onto the normalization worklist in index order.
func xaNvlPushVecElems(v any, i any, mode any, acc any) any {
	if (i < 0) {
		return acc
	} else {
		return xaNvlPushVecElems(v, (i - 1), mode, alCons(alCons(mode, alVecRef(v, i)), acc))
	}
}

// Collects proper list spine elements in reverse order for `xa-nvl-pk3` worklist pushing.
func xaNvlRevKids(x any, acc any) any {
	if pairp(x) {
		return xaNvlRevKids(alTail(x), alCons(alHead(x), acc))
	} else {
		return acc
	}
}

// push the kids of list x (first kid ends on top); kid 0 gets visit kind ma, kid 1 mb, the rest mc
func xaNvlPk3(rev any, i any, ma any, mb any, mc any, stk any) any {
	if (rev == nil) {
		return stk
	} else {
		m := func() any {
			if alEqual(i, 0) {
				return ma
			} else if alEqual(i, 1) {
				return mb
			} else {
				return mc
			}
		}()
		return xaNvlPk3(alTail(rev), (i - 1), ma, mb, mc, alCons(alCons(m, alHead(rev)), stk))
	}
}

// Counts the proper prefix length of a possibly dotted list during literal normalization.
func xaNvlListLen(x any, n any) any {
	if pairp(x) {
		return xaNvlListLen(alTail(x), (n + 1))
	} else {
		return n
	}
}

// Returns the terminal cdr (nil or dotted atom) of a list during literal normalization.
func xaNvlListTail(x any) any {
	if pairp(x) {
		return xaNvlListTail(alTail(x))
	} else {
		return x
	}
}

// Pops `n` normalized values off the value stack and conses them onto `acc` to rebuild a list or vector literal.
func xaNvlPopN(n any, vals any, acc any) any {
	if alEqual(n, 0) {
		return alCons(acc, vals)
	} else {
		return xaNvlPopN((n - 1), alTail(vals), alCons(alHead(vals), acc))
	}
}

// True when rebuilt spine `a` has every element and its terminal tail `eq` to `b` (for O(n) copy-on-write).
func xaNvlSameP(a any, b any) any {
	if alEq(a, b) {
		return true
	} else if (pairp(a) && pairp(b) && alEq(alHead(a), alHead(b))) {
		return xaNvlSameP(alTail(a), alTail(b))
	} else {
		return nil
	}
}

// Normalizes an f64 atom: stays bare inside quotes and quasiquote templates, errors as a `case` key,
// and wraps in `(quote <f64>)` in code.
func xaNvlF64Atom(kind any, x any) any {
	if (alEqual(kind, 4) || (kind >= 10)) {
		return x
	} else if alEqual(kind, 6) {
		panic("Float literal not allowed as a case key (case keys are symbols, integers and strings; compare floats with f64= in an if)")
	} else {
		return []any{alSym("quote"), x}
	}
}

// Chooses element visit mode for a raw vector literal (`6` inside `case` keys, same depth inside quasiquote, `4` otherwise).
func xaNvlVecMode(kind any) any {
	if alEqual(kind, 6) {
		return kind
	} else if (kind >= 10) {
		return kind
	} else {
		return 4
	}
}

// visit modes of (kid0 kid1 kid2+) for a list visited with `kind` whose head symbol is hn
func xaNvlModes(kind any, hn any) any {
	if alEqual(kind, 4) {
		return []any{4, 4, 4}
	} else if alEqual(kind, 6) {
		return []any{6, 6, 6}
	} else if alEqual(kind, 5) {
		return []any{6, 1, 1}
	} else if alEqual(hn, "quote") {
		return []any{1, 4, 4}
	} else if alEqual(hn, "quasiquote") {
		return []any{1, 10, 10}
	} else if alEqual(hn, "case") {
		return []any{1, 1, 5}
	} else if alEqual(hn, "__xa_vec_lit") {
		return []any{4, 4, 4}
	} else {
		return []any{1, 1, 1}
	}
}

// Schedules child normalization for a cons pair inside a quasiquote template (kind >= 10), keeping
// `__xa_vec_lit` elements at `kind`, stepping depth on 1-arg `unquote`/`unquote-splicing`/`quasiquote`,
// and walking ordinary pairs cons-by-cons so dotted tails and tail unquotes normalize accurately.
func xaNvlVisitQqPair(kind any, x any, stk any, vals any) any {
	hd := alHead(x)
	tl := alTail(x)
	hn := func() any { if symbolp(hd) { return stringDowncase(alStr(hd)) }; return "" }()
	if alEqual(hn, "__xa_vec_lit") {
		n := xaNvlListLen(x, 0)
		dtl := xaNvlListTail(x)
		stk1 := func() any { if (!(dtl == nil)) { return alCons(alCons(kind, dtl), alCons(alCons(7, alCons(n, x)), stk)) }; return alCons(alCons(2, []any{n, nil, x}), stk) }()
		return xaNvlLoop(xaNvlPk3(xaNvlRevKids(x, nil), (n - 1), kind, kind, kind, stk1), vals)
	} else if ((alEqual(hn, "unquote") || alEqual(hn, "unquote-splicing")) &&
		pairp(tl) &&
		(alTail(tl) == nil)) {
		nk := func() any { if alEqual(kind, 10) { return 1 }; return (kind - 1) }()
		return xaNvlLoop(
			alCons(alCons(1, hd), alCons(alCons(nk, alHead(tl)), alCons(alCons(2, []any{2, nil, x}), stk))),
			vals,
		)
	} else if (alEqual(hn, "quasiquote") && pairp(tl) && (alTail(tl) == nil)) {
		return xaNvlLoop(
			alCons(alCons(1, hd), alCons(alCons((kind + 1), alHead(tl)), alCons(alCons(2, []any{2, nil, x}), stk))),
			vals,
		)
	} else {
		return xaNvlLoop(alCons(alCons(kind, hd), alCons(alCons(kind, tl), alCons(alCons(8, x), stk))), vals)
	}
}

// Schedules child normalization for a cons list according to `xa-nvl-modes` and handles improper dotted tails.
func xaNvlVisitPair(kind any, x any, stk any, vals any) any {
	if (kind >= 10) {
		return xaNvlVisitQqPair(kind, x, stk, vals)
	} else {
		n := xaNvlListLen(x, 0)
		tl := xaNvlListTail(x)
		hn := func() any { if symbolp(alHead(x)) { return stringDowncase(alStr(alHead(x))) }; return "" }()
		md := xaNvlModes(kind, hn)
		stk1 := func() any { if ((!(tl == nil)) && (alEqual(kind, 4) || (alEqual(kind, 6) && f64p(tl)))) { return alCons(alCons(nth(2, md), tl), alCons(alCons(7, alCons(n, x)), stk)) }; return alCons(alCons(2, []any{n, tl, x}), stk) }()
		return xaNvlLoop(
			xaNvlPk3(xaNvlRevKids(x, nil), (n - 1), alHead(md), nth(1, md), nth(2, md), stk1),
			vals,
		)
	}
}

// Dispatches literal normalization on pairs, raw vectors (to `__xa_vec_lit`), f64 atoms, and pass-through atoms.
func xaNvlVisit(kind any, x any, stk any, vals any) any {
	if pairp(x) {
		return xaNvlVisitPair(kind, x, stk, vals)
	} else if vecp(x) {
		n := alLen(x)
		return xaNvlLoop(xaNvlPushVecElems(x, (n - 1), xaNvlVecMode(kind), alCons(alCons(3, n), stk)), vals)
	} else if f64p(x) {
		return xaNvlLoop(stk, alCons(xaNvlF64Atom(kind, x), vals))
	} else {
		return xaNvlLoop(stk, alCons(x, vals))
	}
}

// Explicit-stack driver normalizing raw `#(...)` vectors and f64 literals identically across file and
// data-reader paths, reusing unchanged pairs by identity (`eq`) so shared datums never split.
func xaNvlLoop(stk any, vals any) any {
	if (stk == nil) {
		return alHead(vals)
	} else {
		fr := alHead(stk)
		kind := alHead(fr)
		x := alTail(fr)
		if alEqual(kind, 2) {
			pr := xaNvlPopN(alHead(x), vals, nth(1, x))
			return xaNvlLoop(
				alTail(stk),
				alCons(func() any { if alTruthy(xaNvlSameP(alHead(pr), nth(2, x))) { return nth(2, x) }; return alHead(pr) }(), alTail(pr)),
			)
		} else if alEqual(kind, 3) {
			pr := xaNvlPopN(x, vals, nil)
			return xaNvlLoop(alTail(stk), alCons(alCons(alSym("__xa_vec_lit"), alHead(pr)), alTail(pr)))
		} else if alEqual(kind, 7) {
			pr := xaNvlPopN(alHead(x), alTail(vals), alHead(vals))
			return xaNvlLoop(
				alTail(stk),
				alCons(func() any { if alTruthy(xaNvlSameP(alHead(pr), alTail(x))) { return alTail(x) }; return alHead(pr) }(), alTail(pr)),
			)
		} else if alEqual(kind, 8) {
			a := alHead(alTail(vals))
			d := alHead(vals)
			return xaNvlLoop(
				alTail(stk),
				alCons(func() any { if (alEq(a, alHead(x)) && alEq(d, alTail(x))) { return x }; return alCons(a, d) }(), alTail(alTail(vals))),
			)
		} else {
			return xaNvlVisit(kind, x, alTail(stk), vals)
		}
	}
}

// Entry point normalizing raw vector and f64 literals per top-level form only when `xa-nvl-has-vec` detects them.
func xaNormVecLits(forms any) any {
	if alTruthy(xaNvlHasVec([]any{forms})) {
		return xaNvlForms(forms)
	} else {
		return forms
	}
}

// Public embedded-stdlib functions (the only stdlib names user code may call; everything else in the stdlib is
// xa-std-* internals). --jit-aln / xa-jit-call compile only embeds the stdlib when the program mentions one of them,
// so an in-process JIT call stays a sub-millisecond operation.
func xaPubStdNameP(nm any) any {
	return (alEqual(nm, "pvec-empty") ||
		alEqual(nm, "pvecp") ||
		alEqual(nm, "pvec-len") ||
		alEqual(nm, "pvec-ref") ||
		alEqual(nm, "pvec-set") ||
		alEqual(nm, "pvec-push") ||
		alEqual(nm, "map-get-or") ||
		alEqual(nm, "get-or") ||
		alEqual(nm, "vec-get-or") ||
		alEqual(nm, "pvec-get-or") ||
		alEqual(nm, "list-head-or") ||
		alEqual(nm, "try-parse-lisp"))
}

// Fast scan testing whether JIT user forms reference public stdlib (`pvec-*`), its private library entry points
// (`xa-std-twin-name-p`), or `unquote-splicing`, avoiding unneeded stdlib embedding. Raw `#(...)` vectors in
// data-built forms (`xa-jit-call` input, not yet normalized) are searched too, since a quasiquoted vector
// template evaluates its `,`/`,@` elements.
func xaFormsUseStdP(stk any) any {
	if (stk == nil) {
		return nil
	} else {
		x := alHead(stk)
		if pairp(x) {
			return xaFormsUseStdP(alCons(alHead(x), alCons(alTail(x), alTail(stk))))
		} else if vecp(x) {
			return xaFormsUseStdP(alCons(xaQqVecToList(x, (alLen(x) - 1), nil), alTail(stk)))
		} else if (symbolp(x) && alTruthy(xaPubStdNameP(stringDowncase(alStr(x))))) {
			return true
		} else if (symbolp(x) && alTruthy(xaStdTwinNameP(stringDowncase(alStr(x))))) {
			return true
		} else if (symbolp(x) && alEqual(stringDowncase(alStr(x)), "unquote-splicing")) {
			return true
		} else {
			return xaFormsUseStdP(alTail(stk))
		}
	}
}

// Fused single-pass frontend scan flags: 1=has_vec/f64, 2=has_mod, 4=needs_mac, 8=has_uniq.
// Sets a feature bit in the fused frontend scan bitmask when `condp` holds.
func xaFeFlagSet(flags any, bit any, condp any) any {
	if (alTruthy(condp) && alEqual((flags & bit), 0)) {
		return (flags | bit)
	} else {
		return flags
	}
}

// Checks `case` datum key lists for raw vector/f64 literals to set frontend bit 1.
func xaFeCaseKeysHasVec(cls any, flags any) any {
	if (!(alEqual((flags & 1), 0))) {
		return flags
	} else if (pairp(cls) == nil) {
		return flags
	} else {
		cl := alHead(cls)
		if (pairp(cl) && alTruthy(xaNvlHasVec([]any{alHead(cl)}))) {
			return (flags | 1)
		} else {
			return xaFeCaseKeysHasVec(alTail(cls), flags)
		}
	}
}

// Checks `match`/`recv-match` patterns for raw vector/f64 literals to set frontend bit 1.
func xaFeMatchPatsHasVec(cls any, flags any) any {
	if (!(alEqual((flags & 1), 0))) {
		return flags
	} else if (pairp(cls) == nil) {
		return flags
	} else {
		cl := alHead(cls)
		if (pairp(cl) && alTruthy(xaNvlHasVec([]any{alHead(cl)}))) {
			return (flags | 1)
		} else {
			return xaFeMatchPatsHasVec(alTail(cls), flags)
		}
	}
}

// Validates `let`/`let*` binding names and type annotations against forbidden internal ops while pushing
// binding RHS expressions onto the frontend scan stack.
func xaChkLetBndsRaw(bnds any, acc any) any {
	if (bnds == nil) {
		return acc
	} else if (pairp(bnds) == nil) {
		return alCons(bnds, acc)
	} else {
		b := alHead(bnds)
		if pairp(b) {
			v := alHead(b)
			_ok := func() any {
				if symbolp(v) {
					if alTruthy(xaChkBadBindP(alStr(v), true)) {
						panic(alCat("Forbidden internal compiler op in user code: ", alStr(v)))
					} else {
						return true
					}
				} else if pairp(v) {
					vn := alHead(v)
					if symbolp(vn) {
						_vok := func() any { if alTruthy(xaChkBadBindP(alStr(vn), true)) { return func() any { panic(alCat("Forbidden internal compiler op in user code: ", alStr(vn))) }() }; return true }()
						return xaChkDeclLoop(xaChkPushList(alTail(v), nil))
					} else {
						return xaChkDeclLoop([]any{v})
					}
				} else {
					return true
				}
			}()
			return xaChkLetBndsRaw(alTail(bnds), xaChkPushList(alTail(b), acc))
		} else {
			_ok := func() any { if (symbolp(b) && alTruthy(xaChkBadBindP(alStr(b), true))) { return func() any { panic(alCat("Forbidden internal compiler op in user code: ", alStr(b))) }() }; return true }()
			return xaChkLetBndsRaw(alTail(bnds), acc)
		}
	}
}

// Flattens `cond` clause test and body expressions onto the frontend scan stack so `xa-fe-scan-expr` validates every subform.
func xaChkCondClsRaw(cls any, acc any) any {
	if (cls == nil) {
		return acc
	} else if (pairp(cls) == nil) {
		return alCons(cls, acc)
	} else {
		cl := alHead(cls)
		if pairp(cl) {
			return xaChkCondClsRaw(alTail(cls), xaChkPushList(cl, acc))
		} else {
			return xaChkCondClsRaw(alTail(cls), alCons(cl, acc))
		}
	}
}

// Pushes `case` clause body expressions (skipping literal key datums) onto the frontend scan stack for `xa-fe-scan-expr`.
func xaChkCaseClsRaw(cls any, acc any) any {
	if (cls == nil) {
		return acc
	} else if (pairp(cls) == nil) {
		return alCons(cls, acc)
	} else {
		cl := alHead(cls)
		if pairp(cl) {
			return xaChkCaseClsRaw(alTail(cls), xaChkPushList(alTail(cl), acc))
		} else {
			return xaChkCaseClsRaw(alTail(cls), alCons(cl, acc))
		}
	}
}

// Explicit-stack expression validator and feature-flag scanner for non-top-level forms; checks special-form
// shapes/forbidden symbols and tracks literal-normalization (bit 1) and macro-expansion (bit 4) flags.
func xaFeScanExpr(stk any, flags any) any {
	if (stk == nil) {
		return flags
	} else {
		expr := alHead(stk)
		rem := alTail(stk)
		if symbolp(expr) {
			sn := alStr(expr)
			if alTruthy(xaChkBadValSymP(sn)) {
				panic(alCat("Forbidden internal compiler op in user code: ", sn))
			} else {
				return xaFeScanExpr(rem, flags)
			}
		} else if (pairp(expr) == nil) {
			return xaFeScanExpr(rem, xaFeFlagSet(flags, 1, (vecp(expr) || f64p(expr))))
		} else {
			hd := alHead(expr)
			args := alTail(expr)
			if symbolp(hd) {
				__xar_case_k := hd
				switch __xar_case_k {
				case alSym("if"):
					n := xaChkPlen(args, 0)
					if ((n < 2) || (n > 3)) {
						if (n < 0) {
							panic("Malformed if: improper argument list")
						} else {
							panic("Malformed if")
						}
					} else {
						return xaFeScanExpr(xaChkPushList(args, rem), flags)
					}
				case alSym("let"):
					n := xaChkPlen(args, 0)
					if (n < 0) {
						panic("Malformed let: improper argument list")
					} else if (n < 2) {
						panic("Malformed let")
					} else {
						bnds := alHead(args)
						_sh := xaChkShapeLetBnds(bnds, "let")
						_dp := xaChkDupLetBnds(bnds, nil, "let")
						f1 := xaFeFlagSet(flags, 4, xaMacBndsTypedP(bnds))
						f2 := xaFeFlagSet(f1, 1, alAnd(((f1 & 1) == 0), func() any { return xaNvlHasVec(bnds) }))
						return xaFeScanExpr(xaChkPushList(alTail(args), xaChkLetBndsRaw(bnds, rem)), f2)
					}
				case alSym("let*"):
					n := xaChkPlen(args, 0)
					if (n < 0) {
						panic("Malformed let*: improper argument list")
					} else if (n < 2) {
						panic("Malformed let*")
					} else {
						bnds := alHead(args)
						_sh := xaChkShapeLetBnds(bnds, "let*")
						f1 := xaFeFlagSet(flags, 4, xaMacBndsTypedP(bnds))
						f2 := xaFeFlagSet(f1, 1, alAnd(((f1 & 1) == 0), func() any { return xaNvlHasVec(bnds) }))
						return xaFeScanExpr(xaChkPushList(alTail(args), xaChkLetBndsRaw(bnds, rem)), f2)
					}
				case alSym("cond"):
					if (xaChkPlen(args, 0) < 0) {
						panic("Malformed cond: improper argument list")
					} else {
						_sh := xaChkShapeCondCls(args)
						return xaFeScanExpr(xaChkCondClsRaw(args, rem), flags)
					}
				case alSym("case"):
					n := xaChkPlen(args, 0)
					if (n < 0) {
						panic("Malformed case: improper argument list")
					} else if (n < 1) {
						panic("case requires a key expression")
					} else {
						_sh := xaChkShapeCaseCls(alTail(args), nil)
						_dp := xaChkCaseDups(alTail(args), nil)
						f1 := xaFeCaseKeysHasVec(alTail(args), flags)
						return xaFeScanExpr(alCons(alHead(args), xaChkCaseClsRaw(alTail(args), rem)), f1)
					}
				case alSym("quote"):
					n := xaChkPlen(args, 0)
					if (n < 0) {
						panic("Malformed quote: improper argument list")
					} else if (!(n == 1)) {
						panic("quote expects 1 arg")
					} else {
						f1 := xaFeFlagSet(flags, 1, alAnd(((flags & 1) == 0), func() any { return xaNvlHasVec(args) }))
						return xaFeScanExpr(rem, f1)
					}
				case alSym("and"), alSym("or"), alSym("progn"), alSym("values"), alSym("catch-return"):
					if (xaChkPlen(args, 0) < 0) {
						panic(alCat("Malformed ", alCat(alStr(hd), ": improper argument list")))
					} else {
						return xaFeScanExpr(xaChkPushList(args, rem), flags)
					}
				case alSym("->>"):
					n := xaChkPlen(args, 0)
					if (n < 0) {
						panic("Malformed ->>: improper argument list")
					} else if (n < 1) {
						panic("Syntax error: ->> requires at least 1 argument")
					} else {
						_sh := xaChkShapeThreadSteps(alTail(args))
						return xaFeScanExpr(xaChkPushList(args, rem), xaFeFlagSet(flags, 4, true))
					}
				case alSym("quasiquote"), alSym("defmacro"), alSym("defvar"), alSym("setq"), alSym("while"), alSym("module"), alSym("import"), alSym("defstruct"), alSym("struct"), alSym("data"), alSym("type"), alSym("export"), alSym("defun"), alSym("defun-local"), alSym("def"), alSym("def-"), alSym("par-let"), alSym("match"), alSym("recv-match"), alSym("lambda"), alSym("mv-let"), alSym("bind"), alSym("future"), alSym("unquote"), alSym("unquote-splicing"), alSym("map"), alSym("with-arena"), alSym("return-val"):
					return xaFeScanExpr(rem, xaFeScanForm(hd, alStr(hd), args, nil, nil, flags))
				default:
					raw := alStr(hd)
					n := alLen(raw)
					if (n == 0) {
						return xaFeScanExpr(xaChkPushProperList(args, rem), flags)
					} else if (alAt(raw, 0) == 95) {
						return xaFeScanExpr(rem, xaFeScanForm(hd, stringDowncase(raw), args, nil, nil, flags))
					} else if ((n < 2) || (n > 16)) {
						return xaFeScanExpr(xaChkPushProperList(args, rem), flags)
					} else {
						__xar_case_k_2 := alAt(raw, 0)
						switch __xar_case_k_2 {
						case 65, 66, 67, 68, 69, 70, 73, 76, 77, 79, 80, 81, 82, 83, 85, 86, 87:
							return xaFeScanExpr(rem, xaFeScanForm(hd, stringDowncase(raw), args, nil, nil, flags))
						case 97, 98, 99, 100, 101, 102, 105, 108, 109, 111, 112, 113, 114, 115, 117, 118, 119:
							if alTruthy(xaStrHasUpperP(raw, 1, n)) {
								return xaFeScanExpr(rem, xaFeScanForm(hd, stringDowncase(raw), args, nil, nil, flags))
							} else {
								return xaFeScanExpr(xaChkPushProperList(args, rem), flags)
							}
						default:
							return xaFeScanExpr(xaChkPushProperList(args, rem), flags)
						}
					}
				}
			} else {
				return xaFeScanExpr(xaChkPushProperList(expr, rem), flags)
			}
		}
	}
}

// Fused frontend validator/scanner for top-level `def`/`defun` forms checking internal ops, types, and pass-need flags.
func xaFeScanDefun(hn any, args any, rem any, flags any) any {
	isgen := (pairp(args) && pairp(alHead(args)))
	fn := func() any { if pairp(args) { return xaDefHdrName(alHead(args)) }; return nil }()
	f0 := xaFeFlagSet(
		flags,
		4,
		alOr(isgen, func() any { return (alEqual(hn, "def") || alEqual(hn, "def-")) }),
	)
	if ((!(fn == nil)) && pairp(alTail(args)) && alTruthy(xaChkParamListP(nth(1, args)))) {
		_fnok := func() any { if alTruthy(xaChkBadBindP(alStr(fn), nil)) { return func() any { panic(alCat("Forbidden internal compiler op in user code: ", alStr(fn))) }() }; return true }()
		_hdok := func() any { if alTruthy(isgen) { return xaChkDeclLoop([]any{alHead(args)}) }; return true }()
		_pok := xaChkTypedParams(nth(1, args))
		rest := alTail(alTail(args))
		_rok := func() any { if alTruthy(xaDefunHasRetP(rest)) { return xaChkDeclLoop([]any{nth(1, rest)}) }; return true }()
		sig := xaSplitDefunSig(rest)
		_cok := func() any { if (nth(3, sig) == nil) { return true }; return xaChkDeclLoop([]any{nth(3, sig)}) }()
		f1 := xaFeFlagSet(
			f0,
			4,
			alOr(nth(2, sig), func() any { return xaMacRetNeedsP(alHead(sig), nth(1, sig)) }),
		)
		f2 := xaFeFlagSet(
			f1,
			1,
			alAnd(alEqual((f1 & 1), 0), func() any { return xaNvlHasVec([]any{nth(1, args), nth(1, sig)}) }),
		)
		fntps := func() any { if alTruthy(isgen) { return xaStrListToAvl(nth(2, xaParseFnHdr(alHead(args), "Function error")), nil) }; return nil }()
		sp := func() any { if (alTruthy(alHead(sig)) && pairp(nth(1, sig))) { return xaSplitRetRefinementTp(nth(1, sig), nil, nil, fntps) }; return alCons(nil, nil) }()
		s1 := xaChkPushList(nth(4, sig), nil)
		s2 := func() any { if (alTail(sp) == nil) { return s1 }; return alCons(alTail(sp), s1) }()
		return xaFeScanLoop(rem, xaFeScanExpr(s2, f2))
	} else {
		f1 := func() any {
			if ((!(fn == nil)) && pairp(alTail(args)) && pairp(alTail(alTail(args)))) {
				sig := xaSplitDefunSig(alTail(alTail(args)))
				return xaFeFlagSet(
					f0,
					4,
					alOr(
						nth(2, sig),
						func() any {
							return alOr(
								xaMacParamsNeedP(nth(1, args)),
								func() any {
									return xaMacRetNeedsP(alHead(sig), nth(1, sig))
								},
							)
						},
					),
				)
			} else {
				return f0
			}
		}()
		return xaFeScanLoop(rem, xaFeScanExpr(xaChkPushList(args, nil), f1))
	}
}

// Fused single-pass dispatcher combining internal-op checks, `--pure` bans, module nesting checks, and pass-need flags.
func xaFeScanFormB(hd any, hn any, args any, istop any, rem any, flags any) any {
	if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit")) {
		f1 := xaFeFlagSet(flags, 1, alAnd(alEqual((flags & 1), 0), func() any { return xaNvlHasVec(args) }))
		return xaFeScanLoop(rem, f1)
	} else if alEqual(hn, "quasiquote") {
		f1 := xaFeFlagSet(flags, 4, true)
		f2 := xaFeFlagSet(f1, 1, alAnd(alEqual((f1 & 1), 0), func() any { return xaNvlHasVec(args) }))
		if (pairp(args) && (alTail(args) == nil)) {
			return xaFeScanLoop(xaChkPushQqUnq([]any{alCons(alHead(args), 0)}, rem), f2)
		} else {
			return xaFeScanLoop(rem, f2)
		}
	} else if (alTruthy(istop) && alEqual(hn, "defmacro")) {
		if (pairp(args) && pairp(alTail(args)) && pairp(alTail(alTail(args)))) {
			_mok := func() any { if (symbolp(alHead(args)) && alTruthy(xaChkBadBindP(alStr(alHead(args)), nil))) { return func() any { panic(alCat("Forbidden internal compiler op in user code: ", alStr(alHead(args)))) }() }; return true }()
			_pok := xaChkDefmacroParamsBad(nth(1, args))
			f1 := xaFeFlagSet(
				flags,
				1,
				alAnd(
					alEqual((flags & 1), 0),
					func() any {
						return xaNvlHasVec([]any{alHead(args), nth(1, args)})
					},
				),
			)
			return xaFeScanLoop(xaChkPushExprs(alTail(alTail(args)), nil, rem), f1)
		} else {
			return xaFeScanLoop(rem, flags)
		}
	} else if alTruthy(xaChkBadOpHeadOpts(hn, (!(alEqual((flags & 16), 0))))) {
		panic(alCat("Forbidden internal compiler op in user code: ", alStr(hd)))
	} else if alEqual(hn, "defvar") {
		_ok := func() any { if (pairp(args) && symbolp(alHead(args)) && alTruthy(xaChkBadBindP(alStr(alHead(args)), nil))) { return func() any { panic(alCat("Forbidden internal compiler op in user code: ", alStr(alHead(args)))) }() }; return true }()
		panic("Pure error: Alien is strictly pure; defvar is not supported")
	} else if alEqual(hn, "setq") {
		_ok := func() any { if (pairp(args) && symbolp(alHead(args)) && alTruthy(xaChkBadBindP(alStr(alHead(args)), true))) { return func() any { panic(alCat("Forbidden internal compiler op in user code: ", alStr(alHead(args)))) }() }; return true }()
		panic("Pure error: Alien is strictly pure; setq is not supported")
	} else if alEqual(hn, "while") {
		panic("Pure error: Alien is strictly pure; while is not supported")
	} else if alEqual(hn, "module") {
		if (istop == nil) {
			panic("Module error: module must be at top level")
		} else {
			f1 := xaFeFlagSet(flags, 2, true)
			if pairp(args) {
				return xaFeScanLoop(alCons(alCons(alHead(args), nil), xaChkPushExprs(alTail(args), true, rem)), f1)
			} else {
				return xaFeScanLoop(rem, f1)
			}
		}
	} else if alEqual(hn, "import") {
		if (istop == nil) {
			panic("Module error: (import ...) is only allowed at top level or inside (module ...)")
		} else {
			_ok := xaChkDeclLoop(xaChkPushList(args, nil))
			f1 := xaFeFlagSet(flags, 2, true)
			f2 := xaFeFlagSet(f1, 1, alAnd(alEqual((f1 & 1), 0), func() any { return xaNvlHasVec(args) }))
			return xaFeScanLoop(rem, f2)
		}
	} else if (alTruthy(istop) &&
		(alEqual(hn, "defstruct") ||
			alEqual(hn, "struct") ||
			alEqual(hn, "data") ||
			alEqual(hn, "type"))) {
		_dok := xaChkDeclLoop(xaChkPushList(args, nil))
		f1 := xaFeFlagSet(flags, 4, true)
		f2 := xaFeFlagSet(f1, 1, alAnd(alEqual((f1 & 1), 0), func() any { return xaNvlHasVec(args) }))
		return xaFeScanLoop(rem, f2)
	} else if (alTruthy(istop) && alEqual(hn, "trait")) {
		f1 := xaFeFlagSet(flags, 4, true)
		f2 := xaFeFlagSet(f1, 1, alAnd(alEqual((f1 & 1), 0), func() any { return xaNvlHasVec(args) }))
		return xaFeScanLoop(xaChkTraitArgs(args, rem), f2)
	} else if (alTruthy(istop) && alEqual(hn, "impl")) {
		if pairp(args) {
			_dok := xaChkDeclLoop([]any{alHead(args)})
			f1 := xaFeFlagSet(flags, 4, true)
			f2 := xaFeFlagSet(f1, 1, alAnd(alEqual((f1 & 1), 0), func() any { return xaNvlHasVec(args) }))
			return xaFeScanLoop(xaChkPushExprs(alTail(args), true, rem), f2)
		} else {
			panic("Impl error: expected (impl (Trait Type) (def method ((x T) ...) -> R body) ...)")
		}
	} else if (alTruthy(istop) && alEqual(hn, "export")) {
		f1 := xaFeFlagSet(flags, 1, alAnd(alEqual((flags & 1), 0), func() any { return xaNvlHasVec(args) }))
		return xaFeScanLoop(xaChkSymsOrExprs(args, nil, rem), f1)
	} else if (alTruthy(istop) && (alEqual(hn, "extern-c") || alEqual(hn, "export-c"))) {
		_dok := xaChkDeclLoop(xaChkPushList(args, nil))
		return xaFeScanLoop(rem, flags)
	} else if (alTruthy(istop) &&
		(alEqual(hn, "defun") ||
			alEqual(hn, "defun-local") ||
			alEqual(hn, "def") ||
			alEqual(hn, "def-"))) {
		return xaFeScanDefun(hn, args, rem, flags)
	} else if (alEqual(hn, "let") || alEqual(hn, "par-let") || alEqual(hn, "let*")) {
		if pairp(args) {
			f1 := xaFeFlagSet(
				flags,
				4,
				alOr(alEqual(hn, "par-let"), func() any { return xaMacBndsTypedP(alHead(args)) }),
			)
			f2 := xaFeFlagSet(f1, 1, alAnd(alEqual((f1 & 1), 0), func() any { return xaNvlHasVec(alHead(args)) }))
			return xaFeScanLoop(xaChkPushExprs(alTail(args), nil, xaChkLetBnds(alHead(args), rem)), f2)
		} else {
			return xaFeScanLoop(xaChkPushExprs(args, nil, rem), xaFeFlagSet(flags, 4, alEqual(hn, "par-let")))
		}
	} else if alEqual(hn, "cond") {
		return xaFeScanLoop(xaChkCondCls(args, rem), flags)
	} else if alEqual(hn, "case") {
		if pairp(args) {
			f1 := xaFeCaseKeysHasVec(alTail(args), flags)
			return xaFeScanLoop(alCons(alCons(alHead(args), nil), xaChkCaseCls(alTail(args), rem)), f1)
		} else {
			return xaFeScanLoop(xaChkPushExprs(args, nil, rem), flags)
		}
	} else if alEqual(hn, "match") {
		f1 := xaFeFlagSet(flags, 4, true)
		if pairp(args) {
			f2 := xaFeMatchPatsHasVec(alTail(args), f1)
			return xaFeScanLoop(alCons(alCons(alHead(args), nil), xaChkMatchCls(alTail(args), rem)), f2)
		} else {
			return xaFeScanLoop(xaChkPushExprs(args, nil, rem), f1)
		}
	} else if alEqual(hn, "recv-match") {
		__th_1 := true
		__th_2 := xaFeFlagSet(flags, 4, __th_1)
		__th_3 := xaFeMatchPatsHasVec(args, __th_2)
		return xaFeScanLoop(xaChkRecvCls(args, rem), __th_3)
	} else if alEqual(hn, "lambda") {
		if pairp(args) {
			_idok := xaPureIdChk(alHead(args))
			_pok := xaChkTypedParams(alHead(args))
			lh := xaParseLambdaHdr(args)
			_rok := func() any { if alTruthy(nth(2, lh)) { return xaChkDeclLoop([]any{nth(3, lh)}) }; return true }()
			f1 := xaFeFlagSet(
				flags,
				1,
				alAnd(alEqual((flags & 1), 0), func() any { return xaNvlHasVec([]any{nth(0, lh), nth(3, lh)}) }),
			)
			return xaFeScanLoop(xaChkPushExprs(nth(4, lh), nil, rem), f1)
		} else {
			return xaFeScanLoop(xaChkPushExprs(args, nil, rem), flags)
		}
	} else if (alEqual(hn, "mv-let") || alEqual(hn, "bind")) {
		f1 := xaFeFlagSet(flags, 4, alEqual(hn, "bind"))
		if pairp(args) {
			_idok := xaPureIdChk(alHead(args))
			_pok := xaChkTypedParams(alHead(args))
			f2 := xaFeFlagSet(
				f1,
				1,
				alAnd(alEqual((f1 & 1), 0), func() any { return xaNvlHasVec([]any{alHead(args)}) }),
			)
			return xaFeScanLoop(xaChkPushExprs(alTail(args), nil, rem), f2)
		} else {
			return xaFeScanLoop(xaChkPushExprs(args, nil, rem), f1)
		}
	} else if (alEqual(hn, "future") ||
		alEqual(hn, "->>") ||
		alEqual(hn, "unquote") ||
		alEqual(hn, "unquote-splicing") ||
		(alEqual(hn, "map") && alTruthy(xaMacEvenLenP(args)))) {
		return xaFeScanLoop(xaChkPushProperExprs(args, nil, rem), xaFeFlagSet(flags, 4, true))
	} else if alEqual(hn, "with-arena") {
		return xaFeScanLoop(xaChkPushProperExprs(args, nil, rem), xaFeFlagSet(flags, 8, true))
	} else {
		return xaFeScanLoop(xaChkPushProperExprs(args, nil, rem), flags)
	}
}

// Runs shape, duplicate-binder, and fused frontend checks on one compound form.
func xaFeScanForm(hd any, hn any, args any, istop any, rem any, flags any) any {
	_shape := xaChkShapeForm(hn, args)
	if alEqual(hn, "quote") {
		f1 := xaFeFlagSet(flags, 1, alAnd(alEqual((flags & 1), 0), func() any { return xaNvlHasVec(args) }))
		return xaFeScanLoop(rem, f1)
	} else if alEqual(hn, "__xa_vec_lit") {
		if (xaChkPlen(args, 0) < 0) {
			panic("Malformed vector literal: improper argument list")
		} else {
			f1 := xaFeFlagSet(flags, 1, alAnd(alEqual((flags & 1), 0), func() any { return xaNvlHasVec(args) }))
			return xaFeScanLoop(rem, f1)
		}
	} else {
		_dup := xaChkDupForm(hn, args)
		return xaFeScanFormB(hd, hn, args, istop, rem, flags)
	}
}

// Selectively normalizes vector/f64 literals per top-level form via `xa-nvl-loop`, skipping forms that
// contain none and falling back on improper lists.
func xaNvlFormsLoop(xs any, orig any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else if pairp(xs) {
		f := alHead(xs)
		nf := func() any { if alTruthy(xaNvlHasVec([]any{f})) { return xaNvlLoop([]any{alCons(1, f)}, nil) }; return f }()
		return xaNvlFormsLoop(alTail(xs), orig, alCons(nf, acc))
	} else {
		return xaNvlLoop([]any{alCons(1, orig)}, nil)
	}
}

// Entry point for vector/f64 literal normalization, dispatching single symbol-headed forms directly to
// `xa-nvl-loop` and form lists through `xa-nvl-forms-loop`.
func xaNvlForms(forms0 any) any {
	if (pairp(forms0) && symbolp(alHead(forms0))) {
		return xaNvlLoop([]any{alCons(1, forms0)}, nil)
	} else {
		return xaNvlFormsLoop(forms0, forms0, nil)
	}
}

// Explicit-stack single-pass frontend scan validating user forms and computing `(vec|mod|mac|uniq)` feature flags.
func xaFeScanLoop(stk any, flags any) any {
	if (stk == nil) {
		return flags
	} else {
		top := alHead(stk)
		rem := alTail(stk)
		expr := alHead(top)
		istop := alTail(top)
		if symbolp(expr) {
			sn := alStr(expr)
			if alTruthy(xaChkBadValSymP(sn)) {
				panic(alCat("Forbidden internal compiler op in user code: ", sn))
			} else {
				return xaFeScanLoop(rem, flags)
			}
		} else if (pairp(expr) == nil) {
			f1 := xaFeFlagSet(flags, 1, (vecp(expr) || f64p(expr)))
			return xaFeScanLoop(rem, f1)
		} else {
			hd := alHead(expr)
			args := alTail(expr)
			if symbolp(hd) {
				__xar_case_k := hd
				switch __xar_case_k {
				case alSym("if"):
					n := xaChkPlen(args, 0)
					if ((n < 2) || (n > 3)) {
						if (n < 0) {
							panic("Malformed if: improper argument list")
						} else {
							panic("Malformed if")
						}
					} else {
						return xaFeScanLoop(xaChkPushExprs(args, nil, rem), flags)
					}
				case alSym("and"), alSym("or"), alSym("progn"), alSym("values"), alSym("catch-return"):
					if (xaChkPlen(args, 0) < 0) {
						panic(alCat("Malformed ", alCat(alStr(hd), ": improper argument list")))
					} else {
						return xaFeScanLoop(xaChkPushExprs(args, nil, rem), flags)
					}
				case alSym("quote"), alSym("quasiquote"), alSym("defmacro"), alSym("defvar"), alSym("setq"), alSym("while"), alSym("module"), alSym("import"), alSym("defstruct"), alSym("struct"), alSym("data"), alSym("type"), alSym("export"), alSym("defun"), alSym("defun-local"), alSym("def"), alSym("def-"), alSym("trait"), alSym("impl"), alSym("let"), alSym("par-let"), alSym("let*"), alSym("cond"), alSym("case"), alSym("match"), alSym("recv-match"), alSym("lambda"), alSym("mv-let"), alSym("bind"), alSym("future"), alSym("->>"), alSym("unquote"), alSym("unquote-splicing"), alSym("map"), alSym("with-arena"), alSym("return-val"):
					return xaFeScanForm(hd, alStr(hd), args, istop, rem, flags)
				default:
					raw := alStr(hd)
					n := alLen(raw)
					if ((n > 0) && (!(alAt(raw, 0) == 95)) && (xaStrHasUpperP(raw, 0, n) == nil)) {
						return xaFeScanLoop(xaChkPushProperExprs(args, nil, rem), flags)
					} else {
						return xaFeScanForm(hd, stringDowncase(raw), args, istop, rem, flags)
					}
				}
			} else {
				return xaFeScanLoop(xaChkPushProperExprs(expr, nil, rem), flags)
			}
		}
	}
}

// Entry point executing the fused frontend validation and feature-flag scan (flag bit 16 allows host stash ops).
func xaFeScanFormsOpts(forms any, allowStash any) any {
	return xaFeScanLoop(
		xaChkPushExprs(forms, true, nil),
		func() any { if alTruthy(allowStash) { return 16 }; return 0 }(),
	)
}

// Scans reversed top-level forms one by one in the exact order `xa-chk-push-exprs` pops them, recording which
// individual forms set flag bit 1 (vector/f64 literal) so `xa-nvl-loop` skips all remaining forms.
func xaFeScanRevForms(rforms any, baseFlags any, allFlags any, tagged any) any {
	if (rforms == nil) {
		return alCons(allFlags, tagged)
	} else {
		f := alHead(rforms)
		ff := xaFeScanLoop([]any{alCons(f, true)}, baseFlags)
		return xaFeScanRevForms(
			alTail(rforms),
			baseFlags,
			(allFlags | ff),
			alCons(alCons(f, (!((ff & 1) == 0))), tagged),
		)
	}
}

// Rebuilds top-level forms from `(form . has-vec)` tags, normalizing only forms that flagged bit 1.
func xaNvlApplyTagged(tagged any, acc any) any {
	if (tagged == nil) {
		return reverse(acc)
	} else {
		it := alHead(tagged)
		f := alHead(it)
		return xaNvlApplyTagged(
			alTail(tagged),
			alCons(func() any { if alTruthy(alTail(it)) { return xaNvlLoop([]any{alCons(1, f)}, nil) }; return f }(), acc),
		)
	}
}

// Frontend pipeline running only the passes flagged by `xa-fe-scan-forms-opts`, optionally embedding stdlib
// and allowing host stash ops in trusted evaluator builds. A program the scan finds nothing to expand in still
// runs the expansion when `xa-tr-needs-p` sees trait syntax or a binder taking the reserved `__xat_` namespace, so
// Pass A's reserved-name check covers a program of plain `defun` / `defun-local` / `extern-c` forms too.
func xaPrepFormsOpts(forms0 any, embed any, allowStash any) any {
	properTop := alAnd(
		pairp(forms0),
		func() any {
			return alAnd(
				pairp(alTail(forms0)),
				func() any {
					return alAnd((!symbolp(alHead(forms0))), func() any { return xaProperListP(forms0) })
				},
			)
		},
	)
	sr := func() any {
		if alTruthy(properTop) {
			return xaFeScanRevForms(
				reverse(forms0),
				func() any { if alTruthy(allowStash) { return 16 }; return 0 }(),
				func() any { if alTruthy(allowStash) { return 16 }; return 0 }(),
				nil,
			)
		} else {
			return nil
		}
	}()
	flags := func() any { if alTruthy(properTop) { return alHead(sr) }; return xaFeScanFormsOpts(forms0, allowStash) }()
	forms := func() any {
		if ((flags & 1) == 0) {
			return forms0
		} else if alTruthy(properTop) {
			return xaNvlApplyTagged(alTail(sr), nil)
		} else {
			return xaNvlForms(forms0)
		}
	}()
	hasmod := (!(alEqual((flags & 2), 0)))
	modded := func() any { if alTruthy(hasmod) { return xaExpandModules(forms) }; return forms }()
	expanded := func() any {
		if alTruthy(hasmod) {
			return xaExpandMacros(modded)
		} else if (!(alEqual((flags & 4), 0))) {
			return xaExpandMacrosBody(modded, 0)
		} else if alTruthy(xaTrNeedsP(modded)) {
			return xaExpandMacrosBody(modded, 0)
		} else {
			return modded
		}
	}()
	if alTruthy(embed) {
		return xaPrepEmbedStd(expanded)
	} else {
		return xaPrepCheckReservedStd(expanded)
	}
}

// Standard frontend pipeline running only the passes flagged by `xa-fe-scan-forms-opts`, optionally embedding the stdlib.
func xaPrepFormsWith(forms0 any, embed any) any {
	return xaPrepFormsOpts(forms0, embed, nil)
}

// Recognizes an applied packed vector head (`(f64-vec N)`, `(!u8-vec N)`), the only shape in which a packed
// vector carries a compile-time length index and therefore needs its raw signature kept.
func xaVecnPackedHeadP(hs any) any {
	if ((alLen(hs) > 1) && alEqual(alAt(hs, 0), 33)) {
		return xaVecnPackedKindP(alSub(hs, 1, alLen(hs)))
	} else {
		return xaVecnPackedKindP(hs)
	}
}

// Explicit-stack scan testing whether a raw type expression tree contains any parameterized container
// constructor (`vec`, `list`, `pvec`, `map`, `pair`, `!vec`, `!map`) that requires `xa-gtyp-check-mod-lim`.
func xaRawTypeHasParamLoop(stk any) any {
	if (stk == nil) {
		return nil
	} else {
		x := alHead(stk)
		rem := alTail(stk)
		if (pairp(x) && symbolp(alHead(x))) {
			hs := stringDowncase(alStr(alHead(x)))
			if (alEqual(hs, "vec") ||
				alEqual(hs, "list") ||
				alEqual(hs, "pvec") ||
				alEqual(hs, "map") ||
				alEqual(hs, "pair") ||
				alEqual(hs, "!vec") ||
				alEqual(hs, "!map") ||
				alEqual(hs, "fn") ||
				alEqual(hs, "values") ||
				alEqual(hs, "?") ||
				alEqual(hs, "tuple") ||
				alEqual(hs, "pid") ||
				alEqual(hs, "or") ||
				alTruthy(xaVecnPackedHeadP(hs)) ||
				alEqual(hs, "future")) {
				return true
			} else {
				return xaRawTypeHasParamLoop(xaRevPrependSafe(alTail(x), rem))
			}
		} else if pairp(x) {
			return xaRawTypeHasParamLoop(alCons(alHead(x), alCons(alTail(x), rem)))
		} else {
			return xaRawTypeHasParamLoop(rem)
		}
	}
}

// Predicate checking whether a single raw type expression mentions a parameterized container type.
func xaRawTypeHasParamP(rawt any) any {
	return xaRawTypeHasParamLoop([]any{rawt})
}

// Checks whether any ADT variant's raw field type list uses a parameterized container type.
func xaRawDataVarsHasParamP(rawvars any) any {
	if (rawvars == nil) {
		return nil
	} else if (pairp(alHead(rawvars)) && alTruthy(xaRawTypeHasParamLoop(alTail(alHead(rawvars))))) {
		return true
	} else {
		return xaRawDataVarsHasParamP(alTail(rawvars))
	}
}

// Checks whether any parameter in a `defun` parameter list carries a parameterized container annotation.
func xaScanPreParamsHasParamP(ps any) any {
	if (pairp(ps) == nil) {
		return nil
	} else {
		p := alHead(ps)
		if (pairp(p) && pairp(alTail(p)) && alTruthy(xaRawTypeHasParamP(nth(1, p)))) {
			return true
		} else {
			return xaScanPreParamsHasParamP(alTail(ps))
		}
	}
}

// Checks whether a `defun`/`defun-local` signature uses function-level type parameters or any parameterized
// container/function type so `" ?has_gen"` can be set before `xa-scan-top-raw` scans any function.
func xaScanPreDefunHasParamP(f any, stypes any) any {
	if (!(pairp(alTail(f)) && pairp(alTail(alTail(f))))) {
		return nil
	} else if pairp(nth(1, f)) {
		return true
	} else if alTruthy(xaScanPreParamsHasParamP(nth(2, f))) {
		return true
	} else {
		sig := xaSplitDefunSig(alTail(alTail(alTail(f))))
		if (alTruthy(alHead(sig)) && pairp(nth(1, sig))) {
			retsp := xaSplitRetRefinementIn(nth(1, sig), stypes, true)
			return xaRawTypeHasParamP(alHead(retsp))
		} else {
			return nil
		}
	}
}

// Idempotently sets the `" ?has_gen"` flag in `mod`'s `stypes` table to enable `xa-gtyp-check-mod-lim`.
func xaScanPreMarkGen(mod any) any {
	tt := xaCmodTyptbl(mod)
	ft := func() any { if (tt == nil) { return nil }; return alHead(tt) }()
	st := func() any { if (tt == nil) { return nil }; return alHead(alTail(tt)) }()
	if ((!(st == nil)) && alTruthy(xaSbHasP(" ?has_gen", st))) {
		return mod
	} else {
		return xaCmodSetTyptbl(mod, []any{ft, xaSbPut(" ?has_gen", true, st)})
	}
}

// Registers a `__xa_struct_meta` form into `xa-cmod`'s `stypes` table, interning its tag symbol and generic metadata.
func xaScanPreStructMeta(f any, mod any) any {
	nstr := nth(1, f)
	nf := nth(2, f)
	ftypes := nth(3, f)
	ntparams := func() any { if (pairp(alTail(alTail(alTail(alTail(f))))) && numberp(nth(4, f))) { return nth(4, f) }; return 0 }()
	rawftypes := func() any { if pairp(alTail(alTail(alTail(alTail(alTail(f)))))) { return nth(5, f) }; return nil }()
	tparams := func() any { if pairp(alTail(alTail(alTail(alTail(alTail(alTail(f))))))) { return nth(6, f) }; return nil }()
	sname := alCat("struct:", nstr)
	sp := xaCmodInternSym(alCat("__struct_", nstr), mod)
	mod1 := alTail(sp)
	tt := xaCmodTyptbl(mod1)
	ft := func() any { if (tt == nil) { return nil }; return alHead(tt) }()
	st := func() any { if (tt == nil) { return nil }; return alHead(alTail(tt)) }()
	st1 := xaSbPut(sname, alCons(nf, ftypes), st)
	_effok := xaValidateTdeclEffs(rawftypes, xaHdrEffparamsOnly(tparams, nil))
	hasgen := alOr((ntparams > 0), func() any { return xaRawTypeHasParamLoop(rawftypes) })
	st2a := xaSbPut(alCat(" ?typmeta:", nstr), []any{ntparams, tparams, rawftypes, nil}, st1)
	st2 := func() any { if alTruthy(hasgen) { return xaSbPut(" ?has_gen", true, st2a) }; return st2a }()
	oldall := func() any {
		ah := xaSbGet(" ?all_tparams", st2)
		if (ah == nil) {
			return nil
		} else {
			return alTail(ah)
		}
	}()
	newall := xaStrListToAvl(tparams, oldall)
	st3 := xaSbPut(" ?all_tparams", newall, st2)
	return xaCmodSetTyptbl(mod1, []any{ft, st3})
}

// Flattens an ADT's `(VariantName FieldType ...)` list into one list of raw field type expressions.
func xaDataVarsRawTypes(rawvars any, acc any) any {
	if (rawvars == nil) {
		return acc
	} else {
		return xaDataVarsRawTypes(
			alTail(rawvars),
			func() any { if pairp(alHead(rawvars)) { return xaRevPrepend(alTail(alHead(rawvars)), acc) }; return acc }(),
		)
	}
}

// Registers a `__xa_data_meta` ADT into `stypes` (data record, negative-arity struct entry, variant tags,
// and generic metadata).
func xaScanPreDataMeta(f any, mod any) any {
	tname := nth(1, f)
	base := nth(2, f)
	vmeta := nth(3, f)
	ntparams := func() any { if (pairp(alTail(alTail(alTail(alTail(f))))) && numberp(nth(4, f))) { return nth(4, f) }; return 0 }()
	tparams := func() any { if pairp(alTail(alTail(alTail(alTail(alTail(f)))))) { return nth(5, f) }; return nil }()
	rawvars := func() any { if pairp(alTail(alTail(alTail(alTail(alTail(alTail(f))))))) { return nth(6, f) }; return nil }()
	dkey := alCat("data:", tname)
	skey := alCat("struct:", tname)
	tt := xaCmodTyptbl(mod)
	ft := func() any { if (tt == nil) { return nil }; return alHead(tt) }()
	st := func() any { if (tt == nil) { return nil }; return alHead(alTail(tt)) }()
	rec := []any{base, vmeta}
	st1 := xaSbPut(dkey, rec, st)
	st2 := xaSbPut(skey, alCons(-1, rec), st1)
	st3 := xaScanDataPutTags(vmeta, skey, st2)
	_effok := xaValidateTdeclEffs(xaDataVarsRawTypes(rawvars, nil), xaHdrEffparamsOnly(tparams, nil))
	hasgen := alOr((ntparams > 0), func() any { return xaRawDataVarsHasParamP(rawvars) })
	st4a := xaSbPut(alCat(" ?typmeta:", tname), []any{ntparams, tparams, rawvars, true}, st3)
	st4 := func() any { if alTruthy(hasgen) { return xaSbPut(" ?has_gen", true, st4a) }; return st4a }()
	oldall := func() any {
		ah := xaSbGet(" ?all_tparams", st4)
		if (ah == nil) {
			return nil
		} else {
			return alTail(ah)
		}
	}()
	newall := xaStrListToAvl(tparams, oldall)
	st5 := xaSbPut(" ?all_tparams", newall, st4)
	return xaCmodSetTyptbl(mod, []any{ft, st5})
}

// Records that user code defined a function shadowing a public stdlib name so polymorphic stdlib typing
// does not override the user's definition.
func xaScanPreMarkUserStd(fname any, mod any) any {
	tt := xaCmodTyptbl(mod)
	ft := func() any { if (tt == nil) { return nil }; return alHead(tt) }()
	st := func() any { if (tt == nil) { return nil }; return alHead(alTail(tt)) }()
	return xaCmodSetTyptbl(mod, []any{ft, xaSbPut(alCat(" ?user_std:", fname), true, st)})
}

// Explicit-stack scan testing whether any nested expression (e.g. inside `xa-try`) contains a typed
// `lambda` or typed `mv-let` binder without triggering `has_ho` / `has_ho_strong` on untyped `xa-try` thunks.
func xaScanPreHasTypedP(stk any) any {
	if (stk == nil) {
		return nil
	} else {
		e := alHead(stk)
		rem := alTail(stk)
		if (pairp(e) == nil) {
			return xaScanPreHasTypedP(rem)
		} else {
			hd := alHead(e)
			args := alTail(e)
			if (symbolp(hd) == nil) {
				return xaScanPreHasTypedP(xaRevPrepend(e, rem))
			} else {
				hn := xaBiName(alStr(hd))
				if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit")) {
					return xaScanPreHasTypedP(rem)
				} else if (alEqual(hn, "lambda") && pairp(args)) {
					lh := xaParseLambdaHdr(args)
					if (alTruthy(xaPureTypedBinderP(nth(0, lh))) || alTruthy(nth(2, lh))) {
						return true
					} else {
						return xaScanPreHasTypedP(xaRevPrepend(nth(4, lh), rem))
					}
				} else if (alEqual(hn, "mv-let") && pairp(args) && pairp(alTail(args))) {
					if alTruthy(xaPureTypedBinderP(alHead(args))) {
						return true
					} else {
						return xaScanPreHasTypedP(alCons(nth(1, args), xaRevPrepend(alTail(alTail(args)), rem)))
					}
				} else {
					return xaScanPreHasTypedP(xaRevPrepend(args, rem))
				}
			}
		}
	}
}

// Explicit-stack scan classifying user higher-order constructs: `3` for typed lambda/mv-let, `2` for strong HO,
// `1` for soft HO, `0` for none; keeps scanning past `2` so nested typed binders still trigger `" ?has_gen"`.
func xaScanPreHoLoop(stk any, best any) any {
	if (stk == nil) {
		return best
	} else {
		it := alHead(stk)
		rem := alTail(stk)
		e := alHead(it)
		lex := alTail(it)
		if (pairp(e) == nil) {
			return xaScanPreHoLoop(rem, best)
		} else {
			hd := alHead(e)
			args := alTail(e)
			if (symbolp(hd) == nil) {
				nb := func() any {
					if (pairp(hd) && symbolp(alHead(hd)) && alEqual(alStr(alHead(hd)), "lambda")) {
						if (best < 2) {
							return 2
						} else {
							return best
						}
					} else if (best < 1) {
						return 1
					} else {
						return best
					}
				}()
				return xaScanPreHoLoop(alCons(alCons(hd, lex), xaScanPrePushLex(args, lex, rem)), nb)
			} else {
				hn := xaBiName(alStr(hd))
				if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit")) {
					return xaScanPreHoLoop(rem, best)
				} else if alEqual(hn, "xa-try") {
					if alTruthy(xaScanPreHasTypedP(args)) {
						return 3
					} else {
						return xaScanPreHoLoop(rem, best)
					}
				} else if (alEqual(hn, "funcall") ||
					alEqual(hn, "pfold") ||
					alEqual(hn, "pmap") ||
					alEqual(hn, "pmap-vec")) {
					return xaScanPreHoLoop(
						xaScanPrePushLex(args, lex, rem),
						func() any { if (best < 2) { return 2 }; return best }(),
					)
				} else if (!(xaSbHasP(alStr(hd), lex) == nil)) {
					return xaScanPreHoLoop(
						xaScanPrePushLex(args, lex, rem),
						func() any { if (best < 2) { return 2 }; return best }(),
					)
				} else if alEqual(hn, "lambda") {
					if pairp(args) {
						lh := xaParseLambdaHdr(args)
						if (alTruthy(xaPureTypedBinderP(nth(0, lh))) || alTruthy(nth(2, lh))) {
							return 3
						} else {
							nlex := xaScanPreAddSyms(nth(1, lh), lex)
							return xaScanPreHoLoop(
								xaScanPrePushLex(nth(4, lh), nlex, rem),
								func() any { if (best < 1) { return 1 }; return best }(),
							)
						}
					} else {
						return xaScanPreHoLoop(rem, func() any { if (best < 1) { return 1 }; return best }())
					}
				} else if (alEqual(hn, "let") || alEqual(hn, "let*")) {
					if (pairp(args) == nil) {
						return xaScanPreHoLoop(rem, best)
					} else {
						return xaScanPreHoLet(alHead(args), alEqual(hn, "let*"), lex, lex, alTail(args), rem, best)
					}
				} else if alEqual(hn, "mv-let") {
					if ((pairp(args) == nil) || (pairp(alTail(args)) == nil)) {
						return xaScanPreHoLoop(rem, best)
					} else if alTruthy(xaPureTypedBinderP(alHead(args))) {
						return 3
					} else {
						nlex := xaScanPreAddSyms(alHead(args), lex)
						return xaScanPreHoLoop(
							alCons(alCons(nth(1, args), lex), xaScanPrePushLex(alTail(alTail(args)), nlex, rem)),
							best,
						)
					}
				} else if alEqual(hn, "case") {
					if (pairp(args) == nil) {
						return xaScanPreHoLoop(rem, best)
					} else {
						return xaScanPreHoLoop(
							alCons(alCons(alHead(args), lex), xaScanPrePushCase(alTail(args), lex, rem)),
							best,
						)
					}
				} else if alEqual(hn, "cond") {
					return xaScanPreHoLoop(xaScanPrePushCond(args, lex, rem), best)
				} else if (alEqual(hn, "if") && pairp(args) && pairp(alTail(args)) && (alTail(alTail(args)) == nil)) {
					return xaScanPreHoLoop(
						xaScanPrePushLex(args, lex, rem),
						func() any { if (best < 1) { return 1 }; return best }(),
					)
				} else if alEqual(hn, "__xa_uniq") {
					if pairp(alTail(args)) {
						return xaScanPreHoLoop(alCons(alCons(nth(1, args), lex), rem), best)
					} else {
						return xaScanPreHoLoop(rem, best)
					}
				} else if alEqual(hn, "__xa_setq") {
					if pairp(alTail(args)) {
						return xaScanPreHoLoop(alCons(alCons(nth(1, args), lex), rem), best)
					} else {
						return xaScanPreHoLoop(rem, best)
					}
				} else {
					return xaScanPreHoLoop(xaScanPrePushLex(args, lex, rem), best)
				}
			}
		}
	}
}

// Adds bare or typed parameter names into an AVL lexical set for `xa-scan-pre-ho-loop`.
func xaScanPreAddSyms(ps any, lex any) any {
	if (pairp(ps) == nil) {
		return lex
	} else {
		p := alHead(ps)
		s := func() any { if pairp(p) { return alHead(p) }; return p }()
		return xaScanPreAddSyms(
			alTail(ps),
			func() any { if symbolp(s) { return xaAvlPut(alStr(s), true, lex) }; return lex }(),
		)
	}
}

// Pushes a list of expressions paired with `lex` onto the higher-order pre-scan stack.
func xaScanPrePushLex(xs any, lex any, stk any) any {
	if (pairp(xs) == nil) {
		return stk
	} else {
		return xaScanPrePushLex(alTail(xs), lex, alCons(alCons(alHead(xs), lex), stk))
	}
}

// Pushes `case` clause bodies (skipping key datums) onto the higher-order pre-scan stack.
func xaScanPrePushCase(cls any, lex any, stk any) any {
	if (pairp(cls) == nil) {
		return stk
	} else {
		cl := alHead(cls)
		return xaScanPrePushCase(
			alTail(cls),
			lex,
			func() any { if pairp(cl) { return xaScanPrePushLex(alTail(cl), lex, stk) }; return stk }(),
		)
	}
}

// Pushes `cond` clause tests and bodies onto the higher-order pre-scan stack.
func xaScanPrePushCond(cls any, lex any, stk any) any {
	if (pairp(cls) == nil) {
		return stk
	} else {
		cl := alHead(cls)
		return xaScanPrePushCond(
			alTail(cls),
			lex,
			func() any { if pairp(cl) { return xaScanPrePushLex(cl, lex, stk) }; return stk }(),
		)
	}
}

// Pushes `let`/`let*` initializers and body onto the higher-order pre-scan stack with accurate local scoping.
func xaScanPreHoLet(bnds any, isstar any, olex any, clex any, body any, stk any, best any) any {
	if (pairp(bnds) == nil) {
		return xaScanPreHoLoop(xaScanPrePushLex(body, clex, stk), best)
	} else {
		b := alHead(bnds)
		vn := func() any { if pairp(b) { return xaMacBndVar(b) }; return nil }()
		nlex := func() any { if symbolp(vn) { return xaAvlPut(alStr(vn), true, clex) }; return clex }()
		evallex := func() any { if alTruthy(isstar) { return clex }; return olex }()
		nstk := func() any { if (pairp(b) && pairp(alTail(b))) { return alCons(alCons(nth(1, b), evallex), stk) }; return stk }()
		return xaScanPreHoLet(alTail(bnds), isstar, olex, nlex, body, nstk, best)
	}
}

// Classifies higher-order constructs inside a `defun`/`defun-local` body (`2` strong, `1` soft, `0` none).
func xaScanPreDefunHo(f any) any {
	if (!(pairp(alTail(f)) && pairp(alTail(alTail(f))) && pairp(alTail(alTail(alTail(f)))))) {
		return 0
	} else {
		sig := xaSplitDefunSig(alTail(alTail(alTail(f))))
		lex0 := xaScanPreAddSyms(nth(2, f), nil)
		return xaScanPreHoLoop(xaScanPrePushLex(nth(4, sig), lex0, nil), 0)
	}
}

// Records `" ?has_ho"` in the module's struct table so typed modules with lambdas/non-sym calls run `xa-gtyp-check-mod-lim`.
func xaScanPreMarkHo(mod any) any {
	tt := xaCmodTyptbl(mod)
	ft := func() any { if (tt == nil) { return nil }; return alHead(tt) }()
	st := func() any { if (tt == nil) { return nil }; return alHead(alTail(tt)) }()
	if ((!(st == nil)) && (alTruthy(xaSbHasP(" ?has_gen", st)) || alTruthy(xaSbHasP(" ?has_ho", st)))) {
		return mod
	} else {
		return xaCmodSetTyptbl(mod, []any{ft, xaSbPut(" ?has_ho", true, st)})
	}
}

// Records `" ?has_ho_strong"` (without setting `" ?has_gen"`) for modules using `funcall`, `pmap`, `pfold`, or local-var calls.
func xaScanPreMarkHoStrong(mod any) any {
	tt := xaCmodTyptbl(mod)
	ft := func() any { if (tt == nil) { return nil }; return alHead(tt) }()
	st := func() any { if (tt == nil) { return nil }; return alHead(alTail(tt)) }()
	if ((!(st == nil)) &&
		(alTruthy(xaSbHasP(" ?has_gen", st)) || alTruthy(xaSbHasP(" ?has_ho_strong", st)))) {
		return mod
	} else {
		return xaCmodSetTyptbl(mod, []any{ft, xaSbPut(" ?has_ho_strong", true, st)})
	}
}

// Records `" ?has_gen"` and `" ?has_let_ann"` in `stypes` so typed `lambda`/`bind`/`mv-let` always run generic checking and stripping.
func xaScanPreMarkLetAnn(mod any) any {
	tt := xaCmodTyptbl(mod)
	ft := func() any { if (tt == nil) { return nil }; return alHead(tt) }()
	st := func() any { if (tt == nil) { return nil }; return alHead(alTail(tt)) }()
	return xaCmodSetTyptbl(mod, []any{ft, xaSbPut(" ?has_let_ann", true, xaSbPut(" ?has_gen", true, st))})
}

// Records one key->val metadata flag in `mod`'s `stypes` table during pre-scanning.
func xaScanPreStPut(k any, v any, mod any) any {
	tt := xaCmodTyptbl(mod)
	ft := func() any { if (tt == nil) { return nil }; return alHead(tt) }()
	st := func() any { if (tt == nil) { return nil }; return alHead(alTail(tt)) }()
	return xaCmodSetTyptbl(mod, []any{ft, xaSbPut(k, v, st)})
}

// Appends one entry onto a list-valued metadata key in `mod`'s `stypes` table.
func xaScanPreStCons(k any, item any, mod any) any {
	tt := xaCmodTyptbl(mod)
	ft := func() any { if (tt == nil) { return nil }; return alHead(tt) }()
	st := func() any { if (tt == nil) { return nil }; return alHead(alTail(tt)) }()
	old := func() any { if (st == nil) { return nil }; return xaSbGetVal(k, st) }()
	return xaCmodSetTyptbl(mod, []any{ft, xaSbPut(k, alCons(item, old), st)})
}

// Counts the total compiler-generated `defun`s emitted after a `__xa_data_meta` (type predicate plus per-variant ctors/preds/accessors).
func xaDataGenfnCount(vmeta any, acc any) any {
	if (vmeta == nil) {
		return acc
	} else {
		return xaDataGenfnCount(alTail(vmeta), (acc + (2 + xaListLen(nth(2, alHead(vmeta))))))
	}
}

// Tail-recursive pre-pass registering `__xa_struct_meta`/`__xa_data_meta`/`__xa_type_meta`, tracking stdlib/generated defs
// under `--strict-types`, and setting `" ?has_gen"` / `" ?has_let_ann"` / `" ?has_ho"` / `" ?has_ho_strong"`.
func xaScanPreMetasLoop(forms any, mod any, instd any, genleft any, strictP any) any {
	if (forms == nil) {
		return mod
	} else {
		f0 := alHead(forms)
		f := func() any { if (pairp(f0) && alEqual(alHead(f0), alSym("__xa_mod_top")) && pairp(alTail(alTail(f0)))) { return nth(2, f0) }; return f0 }()
		if (pairp(f) && alEqual(alHead(f), alSym("__xa_std_begin"))) {
			return xaScanPreMetasLoop(alTail(forms), mod, true, 0, strictP)
		} else if (pairp(f) && alEqual(alHead(f), alSym("__xa_std_end"))) {
			return xaScanPreMetasLoop(alTail(forms), mod, nil, 0, strictP)
		} else if (pairp(f) && alEqual(alHead(f), alSym("__xa_type_meta"))) {
			m1 := func() any { if (alTruthy(strictP) && (instd == nil) && pairp(alTail(alTail(alTail(alTail(f)))))) { return xaScanPreStCons(" ?user_taliases", alCons(nth(1, f), nth(4, f)), mod) }; return mod }()
			return xaScanPreMetasLoop(alTail(forms), m1, instd, 0, strictP)
		} else if (pairp(f) && alEqual(alHead(f), alSym("__xa_struct_meta"))) {
			m1 := xaScanPreStructMeta(f, mod)
			m2 := func() any { if (alTruthy(strictP) && (instd == nil)) { return xaScanPreStCons(" ?user_types", nth(1, f), m1) }; return m1 }()
			nf := func() any { if (pairp(alTail(alTail(f))) && numberp(nth(2, f))) { return nth(2, f) }; return 0 }()
			return xaScanPreMetasLoop(
				alTail(forms),
				m2,
				instd,
				func() any { if alTruthy(strictP) { return (2 + (2 * nf)) }; return 0 }(),
				strictP,
			)
		} else if (pairp(f) && alEqual(alHead(f), alSym("__xa_data_meta"))) {
			m1 := xaScanPreDataMeta(f, mod)
			m2 := func() any { if (alTruthy(strictP) && (instd == nil)) { return xaScanPreStCons(" ?user_types", nth(1, f), m1) }; return m1 }()
			vm := func() any { if pairp(alTail(alTail(alTail(f)))) { return nth(3, f) }; return nil }()
			return xaScanPreMetasLoop(
				alTail(forms),
				m2,
				instd,
				func() any { if alTruthy(strictP) { return (1 + xaDataGenfnCount(vm, 0)) }; return 0 }(),
				strictP,
			)
		} else if (pairp(f) && (alEqual(alHead(f), alSym("defun")) || alEqual(alHead(f), alSym("defun-local")))) {
			fn0 := func() any { if pairp(alTail(f)) { return xaDefHdrName(nth(1, f)) }; return nil }()
			mod0a := func() any {
				if (alTruthy(strictP) && alTruthy(instd) && (!(fn0 == nil))) {
					return xaScanPreStPut(alCat(" ?std_fn:", alStr(fn0)), true, mod)
				} else if (alTruthy(strictP) && (instd == nil) && alEqual(genleft, 0) && (!(fn0 == nil))) {
					return xaScanPreStPut(alCat(" ?std_fn:", alStr(fn0)), nil, mod)
				} else {
					return mod
				}
			}()
			mod0b := func() any {
				if (alTruthy(strictP) && (genleft > 0) && (!(fn0 == nil))) {
					return xaScanPreStPut(alCat(" ?genfn:", alStr(fn0)), true, mod0a)
				} else if (alTruthy(strictP) && (instd == nil) && alEqual(genleft, 0) && (!(fn0 == nil))) {
					return xaScanPreStPut(alCat(" ?genfn:", alStr(fn0)), nil, mod0a)
				} else {
					return mod0a
				}
			}()
			ngl := func() any { if (genleft > 0) { return (genleft - 1) }; return 0 }()
			mod1 := func() any { if ((instd == nil) && (!(fn0 == nil)) && alTruthy(xaPubStdNameP(alStr(fn0)))) { return xaScanPreMarkUserStd(alStr(fn0), mod0b) }; return mod0b }()
			tt := xaCmodTyptbl(mod1)
			st := func() any { if (tt == nil) { return nil }; return alHead(alTail(tt)) }()
			hasg := alAnd((!(st == nil)), func() any { return xaSbHasP(" ?has_gen", st) })
			hasla := alAnd((!(st == nil)), func() any { return xaSbHasP(" ?has_let_ann", st) })
			if (alTruthy(hasg) && alTruthy(hasla)) {
				return xaScanPreMetasLoop(alTail(forms), mod1, instd, ngl, strictP)
			} else if ((hasg == nil) && alTruthy(xaScanPreDefunHasParamP(f, st))) {
				mod2 := xaScanPreMarkGen(mod1)
				mod3 := func() any { if ((instd == nil) && (hasla == nil) && alEqual(xaScanPreDefunHo(f), 3)) { return xaScanPreMarkLetAnn(mod2) }; return mod2 }()
				return xaScanPreMetasLoop(alTail(forms), mod3, instd, ngl, strictP)
			} else if (instd == nil) {
				hk := xaScanPreDefunHo(f)
				if alEqual(hk, 3) {
					return xaScanPreMetasLoop(alTail(forms), xaScanPreMarkLetAnn(mod1), instd, ngl, strictP)
				} else if alTruthy(hasg) {
					return xaScanPreMetasLoop(alTail(forms), mod1, instd, ngl, strictP)
				} else if alEqual(hk, 2) {
					return xaScanPreMetasLoop(alTail(forms), xaScanPreMarkHoStrong(mod1), instd, ngl, strictP)
				} else if alEqual(hk, 1) {
					return xaScanPreMetasLoop(alTail(forms), xaScanPreMarkHo(mod1), instd, ngl, strictP)
				} else {
					return xaScanPreMetasLoop(alTail(forms), mod1, instd, ngl, strictP)
				}
			} else {
				return xaScanPreMetasLoop(alTail(forms), mod1, instd, ngl, strictP)
			}
		} else {
			tt := xaCmodTyptbl(mod)
			st := func() any { if (tt == nil) { return nil }; return alHead(alTail(tt)) }()
			hasg := alAnd((!(st == nil)), func() any { return xaSbHasP(" ?has_gen", st) })
			hasla := alAnd((!(st == nil)), func() any { return xaSbHasP(" ?has_let_ann", st) })
			if ((instd == nil) && ((hasg == nil) || (hasla == nil))) {
				hk := xaScanPreHoLoop([]any{alCons(f, nil)}, 0)
				if alEqual(hk, 3) {
					return xaScanPreMetasLoop(alTail(forms), xaScanPreMarkLetAnn(mod), instd, 0, strictP)
				} else if alTruthy(hasg) {
					return xaScanPreMetasLoop(alTail(forms), mod, instd, 0, strictP)
				} else if alEqual(hk, 2) {
					return xaScanPreMetasLoop(alTail(forms), xaScanPreMarkHoStrong(mod), instd, 0, strictP)
				} else if alEqual(hk, 1) {
					return xaScanPreMetasLoop(alTail(forms), xaScanPreMarkHo(mod), instd, 0, strictP)
				} else {
					return xaScanPreMetasLoop(alTail(forms), mod, instd, 0, strictP)
				}
			} else {
				return xaScanPreMetasLoop(alTail(forms), mod, instd, 0, strictP)
			}
		}
	}
}

// Pre-pass populating struct/data metas, user-shadowed stdlib names, and `" ?has_gen"` before scanning signatures; the
// defmacro expander's scratch sandbox compile (`xa-macro-scratch-caps`) drops the host's `--strict-types`.
func xaScanPreMetas(forms any, mod00 any) any {
	_chk := xaCheckStrictNotcConflict(mod00)
	cspec := xaCmodCaps(mod00)
	mod := func() any {
		if (alTruthy(xaCmodStrictTypesP(mod00)) &&
			alTruthy(xaCmodSandboxP(mod00)) &&
			pairp(cspec) &&
			alEq(alHead(cspec), alSym("xa-macro-scratch"))) {
			return xaCmodSetCflags(mod00, xaCflagsDropStrict(xaCmodCflags(mod00)))
		} else {
			return mod00
		}
	}()
	strictP := xaCmodStrictTypesP(mod)
	mod0 := func() any { if alTruthy(strictP) { return xaScanPreMarkGen(mod) }; return mod }()
	return xaScanPreMetasLoop(forms, mod0, nil, 0, strictP)
}

// Returns `cflags` with slot 8 (`strict-tc`) cleared, preserving slots 0..7 (`no-tc` and `pend` included).
func xaCflagsDropStrict(cf any) any {
	return []any{
		xaNthSafe(0, cf),
		xaNthSafe(1, cf),
		xaNthSafe(2, cf),
		xaNthSafe(3, cf),
		xaNthSafe(4, cf),
		xaNthSafe(5, cf),
		xaNthSafe(6, cf),
		xaNthSafe(7, cf),
	}
}

// Full compiler scan entry point running pure/module/seeded-macro expansion before collecting functions and metadata.
func xaScanTopLoopIf(forms any, mod any, ifm any) any {
	_pchk := xaCheckPureSyntax(forms)
	_nchk := xaModChkNestedModimp(forms)
	mforms := func() any { if alTruthy(xaModHasFormsP(forms)) { return xaExpandModulesIf(forms, ifm) }; return forms }()
	xforms := xaExpandMacrosSeeded(mforms, ifm)
	return xaScanTopRaw(xforms, xaScanPreMetas(xforms, mod))
}

// Whole-program compiler scan entry point expanding modules/macros and building the `xa-cmod` symbol/function tables.
func xaScanTopLoop(forms any, mod any) any {
	return xaScanTopLoopIf(forms, mod, nil)
}

// Fast entry when FORMS is already the exact output of xa-prep-forms-opts /
// xa-prep-forms-with (pure-syntax, nested-modimp,
// module expansion, and macro expansion have already run).
func xaScanTopLoopPre(forms any, mod any) any {
	return xaScanTopRaw(forms, xaScanPreMetas(forms, mod))
}

// Walks already-expanded top-level forms to register functions, exports, FFI declarations, and top-level expressions in `xa-cmod`.
func xaScanTopRaw(forms any, mod any) any {
	if (forms == nil) {
		v := alTail(alTail(alTail(mod)))
		ffi0 := xaCmodFfi(mod)
		mod0 := xaCmodWithV(
			mod,
			alPut(alPut(alPut(v, 1, reverse(alAt(v, 1))), 4, reverse(alAt(v, 4))), 16, reverse(alAt(v, 16))),
		)
		mod1 := func() any { if pairp(ffi0) { return xaCmodSetFfi(mod0, alCons(reverse(alHead(ffi0)), reverse(alTail(ffi0)))) }; return mod0 }()
		return xaScanFinishPendingContracts(mod1)
	} else {
		rw := xaScanCbRewriteTop(alHead(forms))
		if (!(alTail(rw) == nil)) {
			return xaScanTopRaw(alCons(alHead(rw), alTail(forms)), xaScanCbNote(alTail(rw), mod))
		} else {
			f := alHead(forms)
			rem := alTail(forms)
			if (pairp(f) &&
				(alEqual(alHead(f), alSym("__xa_struct_meta")) ||
					alEqual(alHead(f), alSym("__xa_type_meta")) ||
					alEqual(alHead(f), alSym("__xa_mod_priv_meta")) ||
					alEqual(alHead(f), alSym("__xa_std_begin")) ||
					alEqual(alHead(f), alSym("__xa_std_end")))) {
				return xaScanTopRaw(rem, mod)
			} else if (pairp(f) && alEqual(alHead(f), alSym("__xa_data_meta"))) {
				return xaScanTopRaw(rem, mod)
			} else if (pairp(f) && alEqual(alHead(f), alSym("__xa_mod_top"))) {
				return xaScanTopRaw(alCons(nth(2, f), rem), mod)
			} else if (pairp(f) && alEqual(alHead(f), alSym("defun"))) {
				return xaScanDefun(f, nil, rem, mod)
			} else if (pairp(f) && alEqual(alHead(f), alSym("defun-local"))) {
				return xaScanDefun(f, true, rem, mod)
			} else if (pairp(f) && alEqual(alHead(f), alSym("export"))) {
				return xaScanExport(alTail(f), rem, mod)
			} else if (pairp(f) && alEqual(alHead(f), alSym("extern-c"))) {
				return xaScanExternC(f, rem, mod)
			} else if (pairp(f) && alEqual(alHead(f), alSym("export-c"))) {
				return xaScanExportC(f, rem, mod)
			} else if (pairp(f) && alEqual(alHead(f), alSym("defvar"))) {
				return xaScanDefvar(f, rem, mod)
			} else {
				v := alTail(alTail(alTail(mod)))
				mod2 := xaCmodWithV(mod, alPut(v, 4, alCons(f, alAt(v, 4))))
				return xaScanTopRaw(rem, mod2)
			}
		}
	}
}

// Zero-allocation spine-walking step for `xa-scan-has-ffi-cb-p`, pushing only nested compound subforms.
func xaScanFfiCbSpine(e any, stk any) any {
	if pairp(e) {
		a := alHead(e)
		return xaScanFfiCbSpine(alTail(e), func() any { if pairp(a) { return alCons(a, stk) }; return stk }())
	} else {
		return xaScanHasFfiCbP(stk)
	}
}

// Fast explicit-stack predicate testing whether any raw `(ffi-callback ...)` form occurs outside quoted data.
func xaScanHasFfiCbP(stk any) any {
	if (stk == nil) {
		return nil
	} else {
		e := alHead(stk)
		rem := alTail(stk)
		if (pairp(e) == nil) {
			return xaScanHasFfiCbP(rem)
		} else {
			hd := alHead(e)
			if symbolp(hd) {
				if (alEq(hd, alSym("quote")) || alEq(hd, alSym("__xa_vec_lit"))) {
					return xaScanHasFfiCbP(rem)
				} else if alEq(hd, alSym("ffi-callback")) {
					return true
				} else {
					s := alStr(hd)
					n := alLen(s)
					if ((n > 0) && alTruthy(xaStrHasUpperP(s, 0, n))) {
						low := stringDowncase(s)
						if (alEqual(low, "quote") || alEqual(low, "__xa_vec_lit")) {
							return xaScanHasFfiCbP(rem)
						} else if alEqual(low, "ffi-callback") {
							return true
						} else {
							return xaScanFfiCbSpine(alTail(e), rem)
						}
					} else {
						return xaScanFfiCbSpine(alTail(e), rem)
					}
				}
			} else if pairp(hd) {
				return xaScanFfiCbSpine(alTail(e), alCons(hd, rem))
			} else {
				return xaScanFfiCbSpine(alTail(e), rem)
			}
		}
	}
}

// Rewrites raw `(ffi-callback ...)` forms in the code of top-level form `f` into opaque `__xa_ffi_cb` forms,
// returning `(new-form . callback-target-names)` (names nil when nothing was rewritten).
func xaScanCbRewriteTop(f any) any {
	if (pairp(f) == nil) {
		return alCons(f, nil)
	} else if ((alEq(alHead(f), alSym("defun")) || alEq(alHead(f), alSym("defun-local"))) &&
		pairp(alTail(f)) &&
		pairp(alTail(alTail(f)))) {
		bd := alTail(alTail(alTail(f)))
		if (xaScanHasFfiCbP(bd) == nil) {
			return alCons(f, nil)
		} else {
			r := xaFfiCbRewriteBody(bd)
			if (alTail(r) == nil) {
				return alCons(f, nil)
			} else {
				return alCons(alCons(alHead(f), alCons(nth(1, f), alCons(nth(2, f), alHead(r)))), alTail(r))
			}
		}
	} else if (alEq(alHead(f), alSym("extern-c")) ||
		alEq(alHead(f), alSym("export-c")) ||
		alEq(alHead(f), alSym("export")) ||
		alEq(alHead(f), alSym("__xa_struct_meta")) ||
		alEq(alHead(f), alSym("__xa_type_meta")) ||
		alEq(alHead(f), alSym("__xa_data_meta")) ||
		alEq(alHead(f), alSym("__xa_mod_priv_meta")) ||
		alEq(alHead(f), alSym("__xa_std_begin")) ||
		alEq(alHead(f), alSym("__xa_std_end"))) {
		return alCons(f, nil)
	} else if alEq(alHead(f), alSym("__xa_mod_top")) {
		return alCons(f, nil)
	} else {
		if (xaScanHasFfiCbP([]any{f}) == nil) {
			return alCons(f, nil)
		} else {
			r := xaFfiCbRewriteBody([]any{f})
			if (alTail(r) == nil) {
				return alCons(f, nil)
			} else {
				return alCons(alHead(alHead(r)), alTail(r))
			}
		}
	}
}

// Records callback target functions as export roots (kept by tree shaking, excluded from closed-world rewrites)
// and sets the `" ?ffi_cb_used"` marker in `stypes` so callback collection can skip callback-free modules.
func xaScanCbNote(afns any, mod any) any {
	v := alTail(alTail(alTail(mod)))
	mod1 := xaCmodWithV(mod, alPut(v, 16, xaRevPrepend(afns, alAt(v, 16))))
	tt := xaCmodTyptbl(mod1)
	ft := func() any { if (tt == nil) { return nil }; return alHead(tt) }()
	st := func() any { if (tt == nil) { return nil }; return alHead(alTail(tt)) }()
	return xaCmodSetTyptbl(mod1, []any{ft, xaSbPut(" ?ffi_cb_used", true, st)})
}

// Maps FFI parameter descriptors `((name . ffi-ty) ...)` into normalized gradual parameter types for `ftypes`.
func xaScanFfiParamNorms(ps any, acc any) any {
	if (ps == nil) {
		return reverse(acc)
	} else {
		return xaScanFfiParamNorms(alTail(ps), alCons(xaFfiTypeToAlienNorm(alTail(alHead(ps))), acc))
	}
}

// Parses and registers a top-level `(extern-c ...)` declaration in `xa-cmod`'s FFI list, `ftypes`, and `stypes`.
func xaScanExternC(f any, rem any, mod any) any {
	decl := xaFfiParseExtern(f)
	anm := xaFfiExtAlienName(decl)
	ps := xaFfiExtParams(decl)
	rty := xaFfiExtRet(decl)
	ffi0 := xaCmodFfi(mod)
	exts0 := func() any { if pairp(ffi0) { return alHead(ffi0) }; return nil }()
	exps0 := func() any { if pairp(ffi0) { return alTail(ffi0) }; return nil }()
	mod1 := xaCmodSetFfi(mod, alCons(alCons(decl, exts0), exps0))
	pnorms := xaScanFfiParamNorms(ps, nil)
	rnorm := xaFfiTypeToAlienNorm(rty)
	mod2 := xaScanRecordFntype(anm, pnorms, rnorm, true, mod1)
	tt := xaCmodTyptbl(mod2)
	ft := func() any { if (tt == nil) { return nil }; return alHead(tt) }()
	__th_1 := func() any { if (tt == nil) { return nil }; return alHead(alTail(tt)) }()
	__th_2 := xaSbPut(" ?has_extern_c", true, __th_1)
	__th_3 := xaSbPut(alCat(" ?extern_c:", anm), true, __th_2)
	__th_4 := []any{ft, __th_3}
	__th_5 := xaCmodSetTyptbl(mod2, __th_4)
	return xaScanTopRaw(rem, __th_5)
}

// Parses and registers a top-level `(export-c ...)` declaration in `xa-cmod`'s FFI list and export roots.
func xaScanExportC(f any, rem any, mod any) any {
	decl := xaFfiParseExport(f)
	afn := xaFfiExpAlienFn(decl)
	ffi0 := xaCmodFfi(mod)
	exts0 := func() any { if pairp(ffi0) { return alHead(ffi0) }; return nil }()
	exps0 := func() any { if pairp(ffi0) { return alTail(ffi0) }; return nil }()
	mod1 := xaCmodSetFfi(mod, alCons(exts0, alCons(decl, exps0)))
	v := alTail(alTail(alTail(mod1)))
	mod2 := xaCmodWithV(mod1, alPut(v, 16, alCons(afn, alAt(v, 16))))
	return xaScanTopRaw(rem, mod2)
}

// Maps each ADT variant's integer discriminant tag under `"datatag:<tag>"` in `stypes` for type inference.
func xaScanDataPutTags(vmeta any, tkey any, st any) any {
	if (vmeta == nil) {
		return st
	} else {
		tagk := nth(1, alHead(vmeta))
		return xaScanDataPutTags(alTail(vmeta), tkey, xaSbPut(alCat("datatag:", alStr(tagk)), tkey, st))
	}
}

// Appends symbols from an `(export ...)` form into `xa-cmod`'s export list (slot 16).
func xaScanExport(syms any, rem any, mod any) any {
	if (syms == nil) {
		return xaScanTopRaw(rem, mod)
	} else {
		sname := alStr(alHead(syms))
		v := alTail(alTail(alTail(mod)))
		mod2 := xaCmodWithV(mod, alPut(v, 16, alCons(sname, alAt(v, 16))))
		return xaScanExport(alTail(syms), rem, mod2)
	}
}

// Parses bare, typed `(x T)`, and refined `(x T pred)` `defun` parameters under an optional function `tpset`
// into names, normalized types, preds, and raw types.
func xaParseTypedParamsTp(ps any, stypes any, tpset any, nacc any, tacc any, reqacc any, rawacc any, hastyp any) any {
	if (ps == nil) {
		return []any{reverse(nacc), reverse(tacc), hastyp, reverse(reqacc), reverse(rawacc)}
	} else {
		p := alHead(ps)
		if pairp(p) {
			if ((xaProperListP(p) == nil) || (symbolp(alHead(p)) == nil) || (pairp(alTail(p)) == nil)) {
				panic("Invalid parameter specification")
			} else {
				nm := alHead(p)
				rawt := nth(1, p)
				_vchk := xaChkNotValuesType(rawt)
				tp := xaNormTypeValIn(rawt, stypes, true, tpset, true)
				tl2 := alTail(alTail(p))
				if (tl2 == nil) {
					return xaParseTypedParamsTp(
						alTail(ps),
						stypes,
						tpset,
						alCons(nm, nacc),
						alCons(tp, tacc),
						reqacc,
						alCons(rawt, rawacc),
						alOr(hastyp, func() any { return (!(alEqual(tp, 0))) }),
					)
				} else if (pairp(tl2) && (alTail(tl2) == nil)) {
					return xaParseTypedParamsTp(
						alTail(ps),
						stypes,
						tpset,
						alCons(nm, nacc),
						alCons(tp, tacc),
						alCons(alHead(tl2), reqacc),
						alCons(rawt, rawacc),
						alOr(hastyp, func() any { return (!(alEqual(tp, 0))) }),
					)
				} else {
					panic("Invalid parameter specification")
				}
			}
		} else if alTruthy(xaRestMarkerP(p)) {
			_rok := xaChkRestTailType(alTail(ps))
			return xaParseTypedParamsTp(alTail(ps), stypes, tpset, nacc, tacc, reqacc, rawacc, hastyp)
		} else {
			return xaParseTypedParamsTp(
				alTail(ps),
				stypes,
				tpset,
				alCons(p, nacc),
				alCons(0, tacc),
				reqacc,
				alCons(nil, rawacc),
				hastyp,
			)
		}
	}
}

// Stores or clears a function's normalized `(param-types . ret-type)` signature in `xa-cmod`'s gradual type table.
func xaScanRecordFntype(fname any, ptypes any, rtype any, hastyp any, mod any) any {
	tt := xaCmodTyptbl(mod)
	ft := func() any { if (tt == nil) { return nil }; return alHead(tt) }()
	st := func() any { if (tt == nil) { return nil }; return alHead(alTail(tt)) }()
	if (alTruthy(hastyp) || (!(alEqual(rtype, 0)))) {
		return xaCmodSetTyptbl(mod, []any{xaSbPut(fname, alCons(ptypes, rtype), ft), st})
	} else if ((!(ft == nil)) && (!(xaSbGet(fname, ft) == nil))) {
		return xaCmodSetTyptbl(mod, []any{xaSbPut(fname, alCons(ptypes, 0), ft), st})
	} else {
		return mod
	}
}

// Records the 0-based `&rest` marker position of a variadic function under `" ?rest:<name>"` and marks
// `" ?has_gen"` so its raw signature is kept and the precise checker drives its call sites, plus
// `" ?has_rest"` so `xa-rest-any-p` lets every later `&rest` lookup run. A later non-variadic
// redefinition of the same name clears the entry instead of leaving the stale one behind, so the
// redefinition's call sites stop packing a rest list the new parameter list has no slot for.
func xaScanRecordRest(fname any, rawps any, mod any) any {
	ridx := xaRestMarkerIdx(rawps, 0)
	tt := xaCmodTyptbl(mod)
	ft := func() any { if (tt == nil) { return nil }; return alHead(tt) }()
	st := func() any { if (tt == nil) { return nil }; return alHead(alTail(tt)) }()
	if (ridx >= 0) {
		__th_1 := st
		__th_2 := xaSbPut(alCat(" ?rest:", fname), ridx, __th_1)
		__th_3 := xaSbPut(" ?has_gen", true, __th_2)
		__th_4 := xaSbPut(" ?has_rest", true, __th_3)
		__th_5 := []any{ft, __th_4}
		return xaCmodSetTyptbl(mod, __th_5)
	} else if (alTruthy(xaRestAnyP(st)) && alTruthy(xaSbHasP(alCat(" ?rest:", fname), st))) {
		return xaCmodSetTyptbl(mod, []any{ft, alDel(st, alCat(" ?rest:", fname))})
	} else {
		return mod
	}
}

// True when a module's struct table may hold a `" ?rest:<name>"` entry: the scanner recorded a variadic
// definition (`" ?has_rest"`) or an imported variadic sibling was registered (`" ?rest_ext"`). Without either,
// the `&rest` lookups are skipped, so a module without `&rest` builds no `" ?rest:"` key strings at all.
func xaRestAnyP(st any) any {
	return alOr(xaSbHasP(" ?has_rest", st), func() any { return xaSbHasP(" ?rest_ext", st) })
}

// Records un-erased raw parameter/return types under `" ?gfn:<name>"` when the module defines generic structs, ADTs, or functions.
func xaScanRecordRawFntype(fname any, rawptypes any, rawrtype any, hasret any, mod any) any {
	tt := xaCmodTyptbl(mod)
	ft := func() any { if (tt == nil) { return nil }; return alHead(tt) }()
	st := func() any { if (tt == nil) { return nil }; return alHead(alTail(tt)) }()
	if ((st == nil) || (xaSbGet(" ?has_gen", st) == nil)) {
		return mod
	} else {
		nst := xaSbPut(
			alCat(" ?gfn:", fname),
			alCons(rawptypes, func() any { if alTruthy(hasret) { return rawrtype }; return nil }()),
			st,
		)
		return xaCmodSetTyptbl(mod, []any{ft, nst})
	}
}

// Records explicit function-level type parameters under `" ?gfntp:<name>"` and marks `" ?has_gen"` in `stypes`.
func xaScanRecordFntparams(fname any, fntparams any, mod any) any {
	if (fntparams == nil) {
		return mod
	} else {
		tt := xaCmodTyptbl(mod)
		ft := func() any { if (tt == nil) { return nil }; return alHead(tt) }()
		__th_1 := func() any { if (tt == nil) { return nil }; return alHead(alTail(tt)) }()
		__th_2 := xaSbPut(alCat(" ?gfntp:", fname), fntparams, __th_1)
		__th_3 := xaSbPut(" ?has_gen", true, __th_2)
		__th_4 := []any{ft, __th_3}
		return xaCmodSetTyptbl(mod, __th_4)
	}
}

// Extracts per-parameter `!T` uniqueness base types from a `defun` parameter list for affine ownership checking.
func xaParseParamUniques(ps any, uacc any, hasu any) any {
	if (ps == nil) {
		return alCons(reverse(uacc), hasu)
	} else {
		p := alHead(ps)
		if (pairp(p) && pairp(alTail(p))) {
			rawt := nth(1, p)
			if alTruthy(xaTypeIsUniqueP(rawt)) {
				return xaParseParamUniques(alTail(ps), alCons(xaTypeUniqueBase(rawt), uacc), true)
			} else {
				return xaParseParamUniques(alTail(ps), alCons(nil, uacc), hasu)
			}
		} else {
			return xaParseParamUniques(alTail(ps), alCons(nil, uacc), hasu)
		}
	}
}

// Records a function's uniqueness signature in `utbl` (marking `?has_uniq` when used) and its capability
// spec in `fncaps`.
func xaScanRecordFnmeta(fname any, paramu any, runiq any, cspec any, mod any) any {
	haspu := alHead(paramu)
	hasu := alOr(haspu, func() any { return (!(runiq == nil)) })
	uval := func() any { if alTruthy(hasu) { return alCons(alTail(paramu), runiq) }; return nil }()
	ut0 := xaSbPut(fname, uval, xaCmodUtbl(mod))
	low := stringDowncase(fname)
	ut1 := func() any { if alEqual(low, fname) { return ut0 }; return xaSbPut(low, uval, ut0) }()
	ut2 := func() any { if alTruthy(xaSbHasP(" ?saw_fnmeta", ut1)) { return ut1 }; return xaSbPut(" ?saw_fnmeta", true, ut1) }()
	ut3 := func() any { if (alTruthy(hasu) && (xaSbHasP(" ?has_uniq", ut2) == nil)) { return xaSbPut(" ?has_uniq", true, ut2) }; return ut2 }()
	ut4 := func() any { if alTruthy(haspu) { return xaSbPut(" ?uq_pfns", alCons(fname, xaSbGetVal(" ?uq_pfns", ut3)), ut3) }; return ut3 }()
	mod1 := xaCmodSetUtbl(mod, ut4)
	return xaCmodSetFncaps(mod1, xaSbPut(fname, cspec, xaCmodFncaps(mod1)))
}

// The inferred type describes the primary value independently of its arity.
// Returns the declared multi-value return count for a function from `cflags` slot 5, or nil if single/undeclared.
func xaCmodDeclaredRetcnt(fname any, mod any) any {
	return xaSbGetVal(fname, xaNthSafe(5, xaCmodCflags(mod)))
}

// Explicit-stack validator checking that every `(fn (A ...) R eff)` and effect-list type argument inside `stk`
// only references effect variables declared in `effset`.
func xaValidateFnTypeEffs(stk any, effset any) any {
	if (stk == nil) {
		return true
	} else {
		x := alHead(stk)
		rem := alTail(stk)
		if (pairp(x) && alTruthy(xaProperListP(x)) && symbolp(alHead(x))) {
			hs := stringDowncase(alStr(alHead(x)))
			args := alTail(x)
			if (alEqual(hs, "fn") && alEqual(xaListLen(args), 3) && alTruthy(xaProperListP(alHead(args)))) {
				_eok := xaParseFnTypeEff(nth(2, args), effset, true)
				return xaValidateFnTypeEffs(xaRevPrepend(alHead(args), alCons(nth(1, args), rem)), effset)
			} else if (alEqual(hs, "fn") && alEqual(xaListLen(args), 2) && alTruthy(xaProperListP(alHead(args)))) {
				return xaValidateFnTypeEffs(xaRevPrepend(alHead(args), alCons(nth(1, args), rem)), effset)
			} else if alTruthy(xaEffListTargP(x)) {
				_eok := xaParseFnTypeEff(x, effset, true)
				return xaValidateFnTypeEffs(rem, effset)
			} else {
				return xaValidateFnTypeEffs(xaRevPrepend(args, rem), effset)
			}
		} else {
			ev := xaEffTokenName(x)
			if (stringp(ev) && ((effset == nil) || (xaSbHasP(ev, effset) == nil))) {
				panic(alCat("Capability error: undeclared effect variable !", ev))
			} else {
				return xaValidateFnTypeEffs(rem, effset)
			}
		}
	}
}

// Validates that a `struct`/`data`/`type` body only mentions effect variables its header declares,
// rejecting a stray `!e` in a field, variant, or alias type with the same error a `def` signature raises.
func xaValidateTdeclEffs(rawts any, effparams any) any {
	return xaValidateFnTypeEffs(
		rawts,
		func() any { if (effparams == nil) { return nil }; return xaStrListToAvl(effparams, nil) }(),
	)
}

// Records function-level effect parameters (` ?gfneff:`) and declared effect-var caps (` ?fneffdecl:`) in `stypes`.
func xaScanRecordFneff(fname any, fneffparams any, fneffdecl any, mod any) any {
	if ((fneffparams == nil) && (fneffdecl == nil)) {
		return mod
	} else {
		tt := xaCmodTyptbl(mod)
		ft := func() any { if (tt == nil) { return nil }; return alHead(tt) }()
		st0 := func() any { if (tt == nil) { return nil }; return alHead(alTail(tt)) }()
		st1 := func() any { if (fneffparams == nil) { return st0 }; return xaSbPut(" ?has_gen", true, xaSbPut(alCat(" ?gfneff:", fname), fneffparams, st0)) }()
		st2 := func() any { if (fneffdecl == nil) { return st1 }; return xaSbPut(" ?has_fneffdecl", true, xaSbPut(alCat(" ?fneffdecl:", fname), fneffdecl, st1)) }()
		return xaCmodSetTyptbl(mod, []any{ft, st2})
	}
}

// Records raw parameter and return type annotations under `" ?ffi_raw:<name>"` in `stypes` for exact `export-c` checking.
func xaScanRecordFfiRawFntype(fname any, rawptypes any, rawrtype any, hasret any, mod any) any {
	tt := xaCmodTyptbl(mod)
	ft := func() any { if (tt == nil) { return nil }; return alHead(tt) }()
	__th_1 := func() any { if (tt == nil) { return nil }; return alHead(alTail(tt)) }()
	__th_2 := xaSbPut(
		alCat(" ?ffi_raw:", fname),
		alCons(rawptypes, func() any { if alTruthy(hasret) { return rawrtype }; return nil }()),
		__th_1,
	)
	__th_3 := []any{ft, __th_2}
	return xaCmodSetTyptbl(mod, __th_3)
}

// Records a function's declared `values` return arity in `cflags` slot 5 while preserving slots 6..9 (`no-tc`, `pend`, `strict-tc`, `mt-opts`).
func xaScanRecordDeclaredRetcnt(fname any, hasret any, rawret any, mod any) any {
	cf := xaCmodCflags(mod)
	declared := xaNthSafe(5, cf)
	pend := xaNthSafe(7, cf)
	strict := xaNthSafe(8, cf)
	mt := xaNthSafe(9, cf)
	if ((hasret == nil) && (!(alTruthy(xaSbHasP(fname, declared))))) {
		return mod
	} else {
		arity := func() any { if alTruthy(hasret) { return xaAirLRetCountFromType(rawret) }; return nil }()
		updated := xaSbPut(fname, arity, declared)
		ncf := func() any {
			if (!(mt == nil)) {
				return []any{
					xaNthSafe(0, cf),
					xaNthSafe(1, cf),
					xaNthSafe(2, cf),
					xaNthSafe(3, cf),
					nil,
					updated,
					xaNthSafe(6, cf),
					pend,
					strict,
					mt,
				}
			} else if (!(strict == nil)) {
				return []any{
					xaNthSafe(0, cf),
					xaNthSafe(1, cf),
					xaNthSafe(2, cf),
					xaNthSafe(3, cf),
					nil,
					updated,
					xaNthSafe(6, cf),
					pend,
					strict,
				}
			} else if (!(pend == nil)) {
				return []any{
					xaNthSafe(0, cf),
					xaNthSafe(1, cf),
					xaNthSafe(2, cf),
					xaNthSafe(3, cf),
					nil,
					updated,
					xaNthSafe(6, cf),
					pend,
				}
			} else {
				return []any{
					xaNthSafe(0, cf),
					xaNthSafe(1, cf),
					xaNthSafe(2, cf),
					xaNthSafe(3, cf),
					nil,
					updated,
					xaNthSafe(6, cf),
				}
			}
		}()
		return xaCmodSetCflags(mod, ncf)
	}
}

// Records or clears a deferred multi-value `ensures` contract spec in `cflags` slot 7 while preserving slots 8..9 (`strict-tc`, `mt-opts`).
func xaScanRecordPendingContract(fname any, spec any, mod any) any {
	cf := xaCmodCflags(mod)
	pend := xaNthSafe(7, cf)
	strict := xaNthSafe(8, cf)
	mt := xaNthSafe(9, cf)
	if ((spec == nil) && ((pend == nil) || (!(alTruthy(xaSbHasP(fname, pend)))))) {
		return mod
	} else {
		updated := xaSbPut(fname, spec, pend)
		return xaCmodSetCflags(
			mod,
			func() any {
				if (!(mt == nil)) {
					return []any{
						xaNthSafe(0, cf),
						xaNthSafe(1, cf),
						xaNthSafe(2, cf),
						xaNthSafe(3, cf),
						xaNthSafe(4, cf),
						xaNthSafe(5, cf),
						xaNthSafe(6, cf),
						updated,
						strict,
						mt,
					}
				} else if (!(strict == nil)) {
					return []any{
						xaNthSafe(0, cf),
						xaNthSafe(1, cf),
						xaNthSafe(2, cf),
						xaNthSafe(3, cf),
						xaNthSafe(4, cf),
						xaNthSafe(5, cf),
						xaNthSafe(6, cf),
						updated,
						strict,
					}
				} else {
					return []any{
						xaNthSafe(0, cf),
						xaNthSafe(1, cf),
						xaNthSafe(2, cf),
						xaNthSafe(3, cf),
						xaNthSafe(4, cf),
						xaNthSafe(5, cf),
						xaNthSafe(6, cf),
						updated,
					}
				}
			}(),
		)
	}
}

// Builds AIR return-arity definition records from scanned module functions for deferred multi-value contract wrapping.
func xaContractRetcntDefs(names any, funs any, declarations any, acc any) any {
	if (names == nil) {
		return acc
	} else {
		name := alHead(names)
		fn := xaSbGetVal(name, funs)
		body := nth(3, fn)
		externP := (body == nil)
		params := xaParamNamesList(nth(2, fn), nil)
		scalarP := alEqual(xaSbGetVal(name, declarations), 1)
		arity := func() any { if (alTruthy(externP) && (!alTruthy(scalarP))) { return -1 }; return 1 }()
		item := []any{
			name,
			nil,
			arity,
			0,
			body,
			nil,
			nil,
			nil,
			alOr(externP, func() any { return scalarP }),
			params,
		}
		return xaContractRetcntDefs(alTail(names), funs, declarations, alCons(item, acc))
	}
}

// Wrap deferred `ensures` after all ownership signatures and return counts are known.
func xaWrapPendingContractsLoop(names any, pend any, counts any, declarations any, state any, funs any) any {
	if (names == nil) {
		return funs
	} else {
		fname := alHead(names)
		spec := xaSbGetVal(fname, pend)
		if (spec == nil) {
			return xaWrapPendingContractsLoop(alTail(names), pend, counts, declarations, state, funs)
		} else {
			frec := xaSbGetVal(fname, funs)
			params := nth(2, frec)
			realBody := nth(3, frec)
			decl := xaSbGetVal(fname, declarations)
			infRc := xaAirLRetcntCapacity(xaAirLInferFnRetcnt(realBody, xaParamNamesList(params, nil), counts))
			retcnt := func() any {
				if alEqual(decl, 1) {
					return 1
				} else if ((!(decl == nil)) && (decl > infRc)) {
					return decl
				} else {
					return infRc
				}
			}()
			enss := nth(1, spec)
			results := xaContractResultNames(func() any { if (retcnt > 8) { return 8 }; return retcnt }(), 0, nil)
			copies := xaCcCopyBinds(fname, params, nth(3, spec), enss, realBody, results, state)
			wbody := xaWrapContractsMvUq(
				fname,
				nth(0, spec),
				enss,
				nth(2, spec),
				realBody,
				retcnt,
				copies,
				nth(4, spec),
			)
			nfrec := []any{nth(0, frec), nth(1, frec), params, wbody}
			return xaWrapPendingContractsLoop(
				alTail(names),
				pend,
				counts,
				declarations,
				state,
				xaSbPut(fname, nfrec, funs),
			)
		}
	}
}

// Wraps deferred `ensures` contracts once all module functions and return declarations are scanned, clearing slot 7 and preserving slot 8 (`strict-tc`).
func xaScanFinishPendingContracts(mod any) any {
	cf := xaCmodCflags(mod)
	pend := xaNthSafe(7, cf)
	strict := xaNthSafe(8, cf)
	if (pend == nil) {
		return mod
	} else {
		funs := xaCmodXcmfuns(mod)
		names := xaCmodXcmfunord(mod)
		declarations := xaNthSafe(5, cf)
		defs := xaContractRetcntDefs(names, funs, declarations, nil)
		seed := xaAirLFnsigsToRetmapDefs(defs, map[any]any{})
		counts := xaAirLRetcntFpLoop(defs, seed, alWrap((xaListLen(defs) + 2)))
		globs := xaCmodXcmglobs(mod)
		utbl := xaUqBuildTbl(funs, xaCmodUtbl(mod), globs)
		stypes := nth(1, xaCmodTyptbl(mod))
		nfuns := xaWrapPendingContractsLoop(
			names,
			pend,
			counts,
			declarations,
			[]any{funs, utbl, globs, stypes},
			funs,
		)
		v := alTail(alTail(alTail(mod)))
		mod1 := xaCmodWithV(mod, alPut(v, 0, nfuns))
		return xaCmodSetCflags(
			mod1,
			func() any {
				if (!(strict == nil)) {
					return []any{
						xaNthSafe(0, cf),
						xaNthSafe(1, cf),
						xaNthSafe(2, cf),
						xaNthSafe(3, cf),
						xaNthSafe(4, cf),
						declarations,
						xaNthSafe(6, cf),
						nil,
						strict,
					}
				} else {
					return []any{
						xaNthSafe(0, cf),
						xaNthSafe(1, cf),
						xaNthSafe(2, cf),
						xaNthSafe(3, cf),
						xaNthSafe(4, cf),
						declarations,
						xaNthSafe(6, cf),
					}
				}
			}(),
		)
	}
}

// Records pre-`-O2` compiler-generated raw-i64 struct accessors and constructors/updaters in `stypes` so
// downstream `-O2` body rewrites on user wrapper functions never drop 61-bit `i64` runtime guards.
func xaScanRecordRawI64Fn(fname any, body any, rtype any, mod any) any {
	isref := xaTypBodyIsRawI64RefP(body)
	isctor := alAnd(
		(!alTruthy(isref)),
		func() any {
			return alAnd(xaTypStructAllI64P(rtype, mod), func() any { return xaTypBodyIsRawI64CtorP(body) })
		},
	)
	tt := xaCmodTyptbl(mod)
	ft := func() any { if (tt == nil) { return nil }; return alHead(tt) }()
	st0 := func() any { if (tt == nil) { return nil }; return alHead(alTail(tt)) }()
	rk := alCat(" ?ri64ref:", fname)
	ck := alCat(" ?ri64ctor:", fname)
	if (alTruthy(isref) || alTruthy(isctor)) {
		__th_1 := st0
		__th_2 := xaSbPut(" ?ri64_tracked", true, __th_1)
		__th_3 := xaSbPut(rk, func() any { if alTruthy(isref) { return true }; return nil }(), __th_2)
		__th_4 := xaSbPut(ck, func() any { if alTruthy(isctor) { return true }; return nil }(), __th_3)
		__th_5 := []any{ft, __th_4}
		return xaCmodSetTyptbl(mod, __th_5)
	} else if ((!(st0 == nil)) && (alTruthy(xaSbHasP(rk, st0)) || alTruthy(xaSbHasP(ck, st0)))) {
		st1 := func() any { if alTruthy(xaSbHasP(rk, st0)) { return xaSbPut(rk, nil, st0) }; return st0 }()
		st2 := func() any { if alTruthy(xaSbHasP(ck, st1)) { return xaSbPut(ck, nil, st1) }; return st1 }()
		return xaCmodSetTyptbl(mod, []any{ft, st2})
	} else {
		return mod
	}
}

// True when list `xs` contains at least one non-nil element (e.g. a raw parameter type normalizing to `any`).
func xaListHasNonnilP(xs any) any {
	if (xs == nil) {
		return nil
	} else if (!(alHead(xs) == nil)) {
		return true
	} else {
		return xaListHasNonnilP(alTail(xs))
	}
}

// Register a function after validating its name, parameters, contracts, and capabilities.
func xaScanDefun(f any, isloc any, rem any, mod any) any {
	hdr := nth(1, f)
	isgenfn := pairp(hdr)
	hinfo := func() any { if alTruthy(isgenfn) { return xaParseFnHdr(hdr, "Function error") }; return nil }()
	fname := func() any { if alTruthy(isgenfn) { return alStr(alHead(hdr)) }; return alStr(hdr) }()
	_fok := func() any { if ((alLen(fname) == 12) && alEqual(stringDowncase(fname), "ffi-callback")) { return func() any { panic("Cannot define ffi-callback: it is a reserved form") }() }; return true }()
	fntparams := func() any { if alTruthy(isgenfn) { return nth(2, hinfo) }; return nil }()
	fneffparams := func() any { if alTruthy(isgenfn) { return nth(3, hinfo) }; return nil }()
	fntpset := func() any { if (fntparams == nil) { return nil }; return xaStrListToAvl(fntparams, nil) }()
	fneffset := func() any { if (fneffparams == nil) { return nil }; return xaStrListToAvl(fneffparams, nil) }()
	_sbok := func() any {
		if alTruthy(xaCmodSandboxP(mod)) {
			low := stringDowncase(fname)
			if ((alLen(low) >= 5) && alEqual(alSub(low, 0, 5), "__xa_")) {
				panic("Sandbox forbids redefining stdlib/internal functions")
			} else if ((alLen(low) >= 7) &&
				(alEqual(alSub(low, 0, 7), "xa-std-") ||
					((alLen(low) >= 8) && alEqual(alSub(low, 0, 8), "xa-pvec-"))) &&
				(!(xaSbGet(fname, xaCmodXcmfuns(mod)) == nil))) {
				panic("Sandbox forbids redefining stdlib/internal functions")
			} else {
				return true
			}
		} else {
			return true
		}
	}()
	tt0 := xaCmodTyptbl(mod)
	stypes := func() any { if (tt0 == nil) { return nil }; return alHead(alTail(tt0)) }()
	pr := xaParseTypedParamsTp(nth(2, f), stypes, fntpset, nil, nil, nil, nil, nil)
	pu := xaParseParamUniques(nth(2, f), nil, nil)
	params := alHead(pr)
	ptypes := nth(1, pr)
	hastyp := nth(2, pr)
	preqs := nth(3, pr)
	rawptypes := nth(4, pr)
	sig := xaSplitDefunSig(alTail(alTail(alTail(f))))
	retsp := func() any { if alTruthy(alHead(sig)) { return xaSplitRetRefinementTp(nth(1, sig), stypes, true, fntpset) }; return alCons(nil, nil) }()
	rawret := alHead(retsp)
	retpred := alTail(retsp)
	rtype := func() any { if alTruthy(alHead(sig)) { return xaNormTypeValIn(rawret, stypes, true, fntpset, true) }; return 0 }()
	_effok := func() any {
		if (alTruthy(hastyp) || alTruthy(alHead(sig)) || alTruthy(xaListHasNonnilP(rawptypes))) {
			return xaValidateFnTypeEffs(
				func() any { if alTruthy(alHead(sig)) { return alCons(rawret, rawptypes) }; return rawptypes }(),
				fneffset,
			)
		} else {
			return true
		}
	}()
	runiq := func() any { if (alTruthy(alHead(sig)) && alTruthy(xaTypeIsUniqueP(rawret))) { return xaTypeUniqueBase(rawret) }; return nil }()
	cres := func() any { if alTruthy(nth(2, sig)) { return xaParseFnCapSpecIn(nth(3, sig), fneffset) }; return nil }()
	cspec := func() any { if (cres == nil) { return nil }; return nth(0, cres) }()
	fneffdecl := func() any { if (cres == nil) { return nil }; return nth(1, cres) }()
	cr := xaSplitDefunContracts(nth(4, sig), nil, nil, nil)
	reqs := xaAppendFast(preqs, alHead(cr))
	enss := func() any { if (retpred == nil) { return nth(1, cr) }; return alCons(retpred, nth(1, cr)) }()
	decs := nth(2, cr)
	realBody := nth(3, cr)
	hascon := ((!(reqs == nil)) || (!(enss == nil)) || (!(decs == nil)))
	declRc := func() any { if alTruthy(alHead(sig)) { return xaAirLRetCountFromType(rawret) }; return nil }()
	puniq := func() any { if alTruthy(alTail(pu)) { return alHead(pu) }; return nil }()
	deferEns := alAnd(
		xaCmodContractsP(mod),
		func() any {
			return alAnd(
				(!(enss == nil)),
				func() any {
					return alOr(puniq, func() any { return (!(alEqual(declRc, 1))) })
				},
			)
		},
	)
	body := func() any { if (alTruthy(xaCmodContractsP(mod)) && alTruthy(hascon) && (deferEns == nil)) { return xaWrapContractsMvUq(fname, reqs, enss, decs, realBody, 1, nil, runiq) }; return realBody }()
	arity := func() any { if (xaRestMarkerIdx(params, 0) < 0) { return xaListLen(params) }; return -1 }()
	v0 := alTail(alTail(alTail(mod)))
	isnew := (xaSbGet(fname, alAt(v0, 0)) == nil)
	nlocs := xaScanDefunLocflag(fname, isloc, alAt(v0, 15))
	mod0a0 := xaCmodWithV(mod, alPut(v0, 15, nlocs))
	mod0a := func() any { if ((isnew == nil) || alTruthy(hastyp) || (!(alEqual(rtype, 0)))) { return xaScanRecordFntype(fname, ptypes, rtype, hastyp, mod0a0) }; return mod0a0 }()
	mod0r := func() any { if (alTruthy(isnew) && alEqual(rtype, 0)) { return mod0a }; return xaScanRecordRawI64Fn(fname, realBody, rtype, mod0a) }()
	mod0gt := func() any { if (alTruthy(isnew) && (fntparams == nil)) { return mod0r }; return xaScanRecordFntparams(fname, fntparams, mod0r) }()
	mod0g := func() any { if (alTruthy(isnew) && (fneffparams == nil) && (fneffdecl == nil)) { return mod0gt }; return xaScanRecordFneff(fname, fneffparams, fneffdecl, mod0gt) }()
	mod0gr := xaScanRecordRest(fname, nth(2, f), mod0g)
	mod0b := xaScanRecordRawFntype(fname, rawptypes, rawret, alHead(sig), mod0gr)
	mod0f := func() any { if (alTruthy(hastyp) || alTruthy(alHead(sig))) { return xaScanRecordFfiRawFntype(fname, rawptypes, rawret, alHead(sig), mod0b) }; return mod0b }()
	mod0t := func() any { if (alTruthy(isnew) && (alHead(sig) == nil)) { return mod0f }; return xaScanRecordDeclaredRetcnt(fname, alHead(sig), rawret, mod0f) }()
	mod0p := func() any {
		if (alTruthy(isnew) && (deferEns == nil)) {
			return mod0t
		} else {
			return xaScanRecordPendingContract(
				fname,
				func() any { if alTruthy(deferEns) { return []any{reqs, enss, decs, puniq, runiq} }; return nil }(),
				mod0t,
			)
		}
	}()
	mod0 := xaScanRecordFnmeta(fname, alCons(alTail(pu), alHead(pu)), runiq, cspec, mod0p)
	hit := xaSbGet(fname, xaCmodXcmfuns(mod0))
	if ((hit == nil) == nil) {
		return xaScanDefunUpdate(fname, alTail(hit), arity, params, body, rem, mod0)
	} else {
		pair := xaCmodNextId(mod0)
		fid := alHead(pair)
		mod2 := alTail(pair)
		rec := []any{fid, arity, params, body}
		v2 := alTail(alTail(alTail(mod2)))
		nfuns := xaSbPut(fname, rec, alAt(v2, 0))
		__th_1 := 1
		__th_2 := alAt(v2, __th_1)
		__th_3 := alCons(fname, __th_2)
		__th_4 := alPut(alPut(v2, 0, nfuns), 1, __th_3)
		__th_5 := xaCmodWithV(mod2, __th_4)
		return xaScanTopRaw(rem, __th_5)
	}
}

// Updates the module's local-function visibility table (`xcmlocals`) for `defun` vs `defun-local`.
func xaScanDefunLocflag(fname any, isloc any, locs any) any {
	if alTruthy(isloc) {
		return xaSbPut(fname, true, locs)
	} else {
		return xaSbPut(fname, nil, locs)
	}
}

// Updates an already-registered function's arity, params, and body in place while preserving its assigned function id.
func xaScanDefunUpdate(fname any, oldrec any, arity any, params any, body any, rem any, mod any) any {
	fid := alHead(oldrec)
	rec := []any{fid, arity, params, body}
	v := alTail(alTail(alTail(mod)))
	__th_1 := 0
	__th_2 := alAt(v, __th_1)
	__th_3 := xaSbPut(fname, rec, __th_2)
	__th_4 := alPut(v, 0, __th_3)
	__th_5 := xaCmodWithV(mod, __th_4)
	return xaScanTopRaw(rem, __th_5)
}

// Rejects `defvar` during top-level scanning because Alien enforces strict purity.
func xaScanDefvar(f any, rem any, mod any) any {
	panic("Pure error: Alien is strictly pure; defvar is not supported")
}

// Inserts a list of symbols (by string name) into a lexical-binding AVL set.
func xaSymSetAddList(syms any, set any) any {
	if (syms == nil) {
		return set
	} else {
		nm := alStr(alHead(syms))
		return xaSymSetAddList(alTail(syms), xaAvlPut(nm, true, set))
	}
}

// Extracts the ordered list of variable symbols from a `let`/`let*` binding list.
func xaLetBindNames(bnds any, acc any) any {
	if (bnds == nil) {
		return reverse(acc)
	} else {
		b := alHead(bnds)
		return xaLetBindNames(alTail(bnds), alCons(alHead(b), acc))
	}
}

// Pushes expressions paired with their active lexical bound-var set onto an explicit analysis stack.
func xaPushExprsWith(bnd any, stk any, xs any) any {
	if (xs == nil) {
		return stk
	} else {
		item := alCons(alHead(xs), bnd)
		return xaPushExprsWith(bnd, alCons(item, stk), alTail(xs))
	}
}

// Pushes `let` initializer RHS expressions paired with the outer lexical scope onto an analysis stack.
func xaPushLetRhss(bnds any, bnd any, stk any) any {
	if (bnds == nil) {
		return stk
	} else {
		b := alHead(bnds)
		item := alCons(nth(1, b), bnd)
		return xaPushLetRhss(alTail(bnds), bnd, alCons(item, stk))
	}
}

// Pushes `let*` initializer RHSs with incrementally extended lexical scope and returns `(final-bnd . stack)`.
func xaPushLetstar(bnds any, bnd any, stk any) any {
	if (bnds == nil) {
		return alCons(bnd, stk)
	} else {
		b := alHead(bnds)
		item := alCons(nth(1, b), bnd)
		nbnd := xaAvlPut(alStr(alHead(b)), true, bnd)
		return xaPushLetstar(alTail(bnds), nbnd, alCons(item, stk))
	}
}

// Pushes all test and body expressions of `cond` clauses onto an analysis stack under `bnd`.
func xaPushCondClauses(cls any, bnd any, stk any) any {
	if (cls == nil) {
		return stk
	} else {
		__th_1 := cls
		__th_2 := alHead(__th_1)
		__th_3 := xaPushExprsWith(bnd, stk, __th_2)
		return xaPushCondClauses(alTail(cls), bnd, __th_3)
	}
}

// Explicit-stack free-variable collector returning `(free-set . ordered-free-names)` for closure capture analysis.
func xaFreeVarsLoop(stk any, outer any, fset any, forder any) any {
	if (stk == nil) {
		return alCons(fset, reverse(forder))
	} else {
		top := alHead(stk)
		rem := alTail(stk)
		expr := alHead(top)
		bnd := alTail(top)
		if symbolp(expr) {
			return xaFreeVarSym(alStr(expr), bnd, rem, outer, fset, forder)
		} else if (pairp(expr) == nil) {
			return xaFreeVarsLoop(rem, outer, fset, forder)
		} else {
			hd := alHead(expr)
			args := alTail(expr)
			if symbolp(hd) {
				return xaFreeVarForm(alStr(hd), args, bnd, rem, outer, fset, forder)
			} else {
				s1 := xaPushExprsWith(bnd, rem, expr)
				return xaFreeVarsLoop(s1, outer, fset, forder)
			}
		}
	}
}

// Records a symbol as free if unbound locally (ignoring unshadowed `t`/`nil` constants) and not yet collected.
func xaFreeVarSym(nm any, bnd any, rem any, outer any, fset any, forder any) any {
	if ((xaSbHasP(nm, bnd) == nil) == nil) {
		return xaFreeVarsLoop(rem, outer, fset, forder)
	} else if ((alEqual(nm, "t") || alEqual(nm, "nil")) && (xaSbHasP(nm, outer) == nil)) {
		return xaFreeVarsLoop(rem, outer, fset, forder)
	} else if ((xaSbHasP(nm, fset) == nil) == nil) {
		return xaFreeVarsLoop(rem, outer, fset, forder)
	} else {
		nfset := xaAvlPut(nm, true, fset)
		return xaFreeVarsLoop(rem, outer, nfset, alCons(nm, forder))
	}
}

// Pushes `case` clause bodies onto the free-variable analysis stack while skipping literal keys.
func xaPushCaseClauses(cls any, bnd any, stk any) any {
	if (cls == nil) {
		return stk
	} else {
		__th_1 := cls
		__th_2 := alHead(__th_1)
		__th_3 := alTail(__th_2)
		__th_4 := xaPushExprsWith(bnd, stk, __th_3)
		return xaPushCaseClauses(alTail(cls), bnd, __th_4)
	}
}

// Special-form dispatcher for explicit-stack free-variable analysis across `let*`, `mv-let`, `lambda`,
// `case`, and calls.
func xaFreeVarForm(hname any, args any, bnd any, rem any, outer any, fset any, forder any) any {
	if (alEqual(hname, "quote") || alEqual(hname, "__xa_vec_lit")) {
		return xaFreeVarsLoop(rem, outer, fset, forder)
	} else if alEqual(hname, "let") {
		return xaFreeVarLet(args, bnd, rem, outer, fset, forder)
	} else if alEqual(hname, "let*") {
		return xaFreeVarLetstar(args, bnd, rem, outer, fset, forder)
	} else if alEqual(hname, "mv-let") {
		return xaFreeVarMvlet(args, bnd, rem, outer, fset, forder)
	} else if alEqual(hname, "lambda") {
		return xaFreeVarLambda(args, bnd, rem, outer, fset, forder)
	} else if alEqual(hname, "cond") {
		return xaFreeVarsLoop(xaPushCondClauses(args, bnd, rem), outer, fset, forder)
	} else if alEqual(hname, "case") {
		return xaFreeVarCase(args, bnd, rem, outer, fset, forder)
	} else if alEqual(hname, "__xa_setq") {
		return xaFreeVarSetq(args, bnd, rem, outer, fset, forder)
	} else if alEqual(hname, "__xa_uniq") {
		return xaFreeVarsLoop(
			xaPushExprsWith(
				bnd,
				rem,
				func() any { if pairp(alTail(args)) { return []any{nth(1, args)} }; return nil }(),
			),
			outer,
			fset,
			forder,
		)
	} else if (alEqual(hname, "if") ||
		alEqual(hname, "and") ||
		alEqual(hname, "or") ||
		alEqual(hname, "progn") ||
		alEqual(hname, "__xa_while") ||
		alEqual(hname, "catch-return") ||
		alEqual(hname, "return-val") ||
		alEqual(hname, "values") ||
		alEqual(hname, "with-arena")) {
		return xaFreeVarsLoop(xaPushExprsWith(bnd, rem, args), outer, fset, forder)
	} else {
		s1 := xaPushExprsWith(bnd, rem, args)
		hsym := alSym(hname)
		hpair := alCons(hsym, bnd)
		s2 := alCons(hpair, s1)
		return xaFreeVarsLoop(s2, outer, fset, forder)
	}
}

// Free-variable step for `mv-let`: analyzes producer in outer scope and body with bound multi-value vars added.
func xaFreeVarMvlet(args any, bnd any, rem any, outer any, fset any, forder any) any {
	vars := xaPureParamNames(alHead(args), nil)
	prod := nth(1, args)
	body := alTail(alTail(args))
	s1 := alCons(alCons(prod, bnd), rem)
	nbnd := xaSymSetAddList(vars, bnd)
	s2 := xaPushExprsWith(nbnd, s1, body)
	return xaFreeVarsLoop(s2, outer, fset, forder)
}

// Free-variable step for `case`: queues scrutinee and all clause bodies under `bnd`.
func xaFreeVarCase(args any, bnd any, rem any, outer any, fset any, forder any) any {
	keye := alHead(args)
	cls := alTail(args)
	s1 := alCons(alCons(keye, bnd), rem)
	s2 := xaPushCaseClauses(cls, bnd, s1)
	return xaFreeVarsLoop(s2, outer, fset, forder)
}

// Free-variable step for `let`: analyzes initializers in outer scope and body with all bound names added.
func xaFreeVarLet(args any, bnd any, rem any, outer any, fset any, forder any) any {
	bnds := alHead(args)
	body := alTail(args)
	s1 := xaPushLetRhss(bnds, bnd, rem)
	bnames := xaLetBindNames(bnds, nil)
	nbnd := xaSymSetAddList(bnames, bnd)
	s2 := xaPushExprsWith(nbnd, s1, body)
	return xaFreeVarsLoop(s2, outer, fset, forder)
}

// Free-variable step for `let*`: analyzes initializers sequentially and body in the final extended scope.
func xaFreeVarLetstar(args any, bnd any, rem any, outer any, fset any, forder any) any {
	bnds := alHead(args)
	body := alTail(args)
	res := xaPushLetstar(bnds, bnd, rem)
	nbnd := alHead(res)
	s1 := alTail(res)
	s2 := xaPushExprsWith(nbnd, s1, body)
	return xaFreeVarsLoop(s2, outer, fset, forder)
}

// Free-variable step for nested `lambda`: extends `bnd` with its parameters before queueing its body.
func xaFreeVarLambda(args any, bnd any, rem any, outer any, fset any, forder any) any {
	lh := xaParseLambdaHdr(args)
	ps := nth(1, lh)
	body := nth(4, lh)
	nbnd := xaSymSetAddList(ps, bnd)
	s1 := xaPushExprsWith(nbnd, rem, body)
	return xaFreeVarsLoop(s1, outer, fset, forder)
}

// Free-variable step for `__xa_setq`: treats both target variable and RHS expression as variable references.
func xaFreeVarSetq(args any, bnd any, rem any, outer any, fset any, forder any) any {
	v := alHead(args)
	rhs := nth(1, args)
	s1 := alCons(alCons(rhs, bnd), rem)
	s2 := alCons(alCons(v, bnd), s1)
	return xaFreeVarsLoop(s2, outer, fset, forder)
}

// Explicit-stack scan collecting mutated (`__xa_setq`) and closure-captured variable sets within a function body.
func xaScanMutcapLoop(stk any, mset any, cset any) any {
	if (stk == nil) {
		return alCons(mset, cset)
	} else {
		top := alHead(stk)
		rem := alTail(stk)
		expr := alHead(top)
		outer := alTail(top)
		if (pairp(expr) == nil) {
			return xaScanMutcapLoop(rem, mset, cset)
		} else {
			hd := alHead(expr)
			args := alTail(expr)
			if (symbolp(hd) == nil) {
				return xaScanMutcapLoop(xaPushExprsWith(outer, rem, expr), mset, cset)
			} else {
				__xar_case_k := hd
				switch __xar_case_k {
				case alSym("quote"):
					return xaScanMutcapLoop(rem, mset, cset)
				case alSym("lambda"):
					return xaScanMcLam(args, outer, rem, mset, cset)
				case alSym("let"):
					return xaScanMcLet(args, outer, rem, mset, cset)
				case alSym("let*"):
					return xaScanMcLetstar(args, outer, rem, mset, cset)
				case alSym("mv-let"):
					nouter := xaSymSetAddList(xaPureParamNames(alHead(args), nil), outer)
					s1 := xaPushExprsWith(nouter, rem, alTail(alTail(args)))
					return xaScanMutcapLoop(alCons(alCons(nth(1, args), outer), s1), mset, cset)
				case alSym("cond"):
					return xaScanMcCond(args, outer, rem, mset, cset)
				case alSym("case"):
					return xaScanMcCase(args, outer, rem, mset, cset)
				default:
					hname := alStr(hd)
					if ((alLen(hname) > 0) && (alAt(hname, 0) == 95)) {
						if alEqual(hname, "__xa_vec_lit") {
							return xaScanMutcapLoop(rem, mset, cset)
						} else if alEqual(hname, "__xa_setq") {
							return xaScanMcSetq(args, outer, rem, mset, cset)
						} else {
							return xaScanMutcapLoop(xaPushExprsWith(outer, rem, args), mset, cset)
						}
					} else {
						return xaScanMutcapLoop(xaPushExprsWith(outer, rem, args), mset, cset)
					}
				}
			}
		}
	}
}

// Mutated/captured scan step for `case`, queueing scrutinee and clause bodies.
func xaScanMcCase(args any, outer any, rem any, mset any, cset any) any {
	s1 := alCons(alCons(alHead(args), outer), rem)
	return xaScanMcCaseCls(alTail(args), outer, s1, mset, cset)
}

// Queues every `case` clause body onto the mutated/captured scan worklist.
func xaScanMcCaseCls(cls any, outer any, rem any, mset any, cset any) any {
	if (cls == nil) {
		return xaScanMutcapLoop(rem, mset, cset)
	} else {
		cl := alHead(cls)
		s1 := xaPushExprsWith(outer, rem, alTail(cl))
		return xaScanMcCaseCls(alTail(cls), outer, s1, mset, cset)
	}
}

// Records an `__xa_setq` target variable in the mutated-variables set and queues its RHS.
func xaScanMcSetq(args any, outer any, rem any, mset any, cset any) any {
	vname := alStr(alHead(args))
	nmset := xaAvlPut(vname, true, mset)
	return xaScanMutcapLoop(alCons(alCons(nth(1, args), outer), rem), nmset, cset)
}

// Records a nested `lambda`'s outer free variables in the captured set and continues scanning its body.
func xaScanMcLam(args any, outer any, rem any, mset any, cset any) any {
	lh := xaParseLambdaHdr(args)
	ps := nth(1, lh)
	body := nth(4, lh)
	bnd := xaSymSetAddList(ps, nil)
	fstk := xaPushExprsWith(bnd, nil, body)
	fres := xaFreeVarsLoop(fstk, outer, nil, nil)
	ncset := xaAddNamesToSet(alTail(fres), cset)
	nouter := xaSymSetAddList(ps, outer)
	return xaScanMutcapLoop(xaPushExprsWith(nouter, rem, body), mset, ncset)
}

// Inserts a list of variable-name strings into an AVL set.
func xaAddNamesToSet(names any, set any) any {
	if (names == nil) {
		return set
	} else {
		return xaAddNamesToSet(alTail(names), xaAvlPut(alHead(names), true, set))
	}
}

// Mutated/captured scan step for `let` tracking outer lexical scope across RHSs and body.
func xaScanMcLet(args any, outer any, rem any, mset any, cset any) any {
	bnds := alHead(args)
	body := alTail(args)
	s1 := xaPushLetRhss(bnds, outer, rem)
	nouter := xaSymSetAddList(xaLetBindNames(bnds, nil), outer)
	return xaScanMutcapLoop(xaPushExprsWith(nouter, s1, body), mset, cset)
}

// Mutated/captured scan step for `let*` extending outer scope sequentially across bindings.
func xaScanMcLetstar(args any, outer any, rem any, mset any, cset any) any {
	bnds := alHead(args)
	body := alTail(args)
	res := xaPushLetstar(bnds, outer, rem)
	return xaScanMutcapLoop(xaPushExprsWith(alHead(res), alTail(res), body), mset, cset)
}

// Pushes all binding RHS expressions of a well-formed `let` onto a flat analysis stack.
func xaPushMcRhss(bnds any, stk any) any {
	if (bnds == nil) {
		return stk
	} else {
		b := alHead(bnds)
		return xaPushMcRhss(alTail(bnds), alCons(nth(1, b), stk))
	}
}

// Malformed-tolerant helper pushing binding RHSs of `(var init)` pairs onto a flat analysis stack.
func xaPushMcRhssSafe(bnds any, stk any) any {
	if (pairp(bnds) == nil) {
		return stk
	} else {
		b := alHead(bnds)
		ns := func() any { if (pairp(b) && pairp(alTail(b))) { return alCons(nth(1, b), stk) }; return stk }()
		return xaPushMcRhssSafe(alTail(bnds), ns)
	}
}

// Queues all expressions in `cond` clauses onto the mutated/captured scan stack.
func xaScanMcCond(cls any, outer any, rem any, mset any, cset any) any {
	if (cls == nil) {
		return xaScanMutcapLoop(rem, mset, cset)
	} else {
		cl := alHead(cls)
		s1 := xaPushExprsWith(outer, rem, cl)
		return xaScanMcCond(alTail(cls), outer, s1, mset, cset)
	}
}

// Computes the AVL intersection of a key list against a second AVL set (used to detect mutated captures).
func xaIntersectSets(names any, s2 any, acc any) any {
	if (names == nil) {
		return acc
	} else {
		nm := alHead(names)
		if ((xaSbHasP(nm, s2) == nil) == nil) {
			return xaIntersectSets(alTail(names), s2, xaAvlPut(nm, true, acc))
		} else {
			return xaIntersectSets(alTail(names), s2, acc)
		}
	}
}

// Explicit-stack traversal collecting all keys from an AVL tree without recursion depth risk.
func xaAvlKeysStk(stk any, acc any) any {
	if (stk == nil) {
		return acc
	} else {
		tr := alHead(stk)
		rem := alTail(stk)
		if (tr == nil) {
			return xaAvlKeysStk(rem, acc)
		} else {
			return xaAvlKeysStk(rem, xaRevPrepend(mapKeys(tr), acc))
		}
	}
}

// Analyzes a function body for mutations and captures, rejecting any mutated-and-captured variable
// (`TAG_CELL` forbidden).
func xaAnalyzeFnBodyWith(params any, body any) any {
	outer0 := xaSymSetAddList(params, nil)
	res := xaScanMutcapLoop(xaPushExprsWith(outer0, nil, body), nil, nil)
	mset := alHead(res)
	cset := alTail(res)
	if ((mset == nil) || (cset == nil)) {
		return []any{nil, cset, mset}
	} else {
		ckeys := mapKeys(cset)
		boxed := xaIntersectSets(ckeys, mset, nil)
		if (boxed == nil) {
			return []any{nil, cset, mset}
		} else {
			panic("Pure error: TAG_CELL mutable closure box is not supported")
		}
	}
}

// Converts a list of formal parameter symbols into an ordered list of parameter name strings.
func xaParamNamesList(params any, acc any) any {
	if (params == nil) {
		return reverse(acc)
	} else {
		return xaParamNamesList(alTail(params), alCons(alStr(alHead(params)), acc))
	}
}

// Linear string membership test used by capability allowlists and stdlib shadow detection.
func xaStrInListP(s string, xs XaCompAnaStrList) bool {
	if (xs == nil) {
		return nil
	} else if alEqual(s, alHead(xs)) {
		return true
	} else {
		return xaStrInListP(s, alTail(xs))
	}
}

// Maps a builtin (or `__xa_b_` alias) to its required static capability (`io`, `fs-ro`, `fs-rw`, `net`,
// `exec`, `actors`, `jit`, `try`).
func xaOpRequiredCap(hname0 any) any {
	nm := xaBiName(hname0)
	n := alLen(nm)
	if (n < 4) {
		return nil
	} else {
		__xar_case_k := alAt(nm, 0)
		switch __xar_case_k {
		case 95:
			if (alEqual(nm, "__xa_recv_stash_take") ||
				alEqual(nm, "__xa_recv_stash_put") ||
				alEqual(nm, "__xa_recv_deadline") ||
				alEqual(nm, "__xa_recv_mbox_raw")) {
				return "actors"
			} else if alEqual(nm, "__xa_ffi_cb") {
				return "ffi"
			} else {
				return nil
			}
		case 97:
			if alEqual(nm, "append-file") {
				return "fs-rw"
			} else {
				return nil
			}
		case 98:
			if alEqual(nm, "bytes-write-file") {
				return "fs-rw"
			} else {
				return nil
			}
		case 99:
			if alEqual(nm, "cli-args") {
				return "io"
			} else {
				return nil
			}
		case 102:
			if (alEqual(nm, "ffi-ptr-add") ||
				alEqual(nm, "ffi-read-bytes") ||
				alEqual(nm, "ffi-write-bytes") ||
				alEqual(nm, "ffi-read-str") ||
				alEqual(nm, "ffi-read-cstr") ||
				alEqual(nm, "ffi-read-i64") ||
				alEqual(nm, "ffi-write-i64") ||
				alEqual(nm, "ffi-read-f64") ||
				alEqual(nm, "ffi-write-f64") ||
				alEqual(nm, "ffi-alloc-buf") ||
				alEqual(nm, "ffi-free-buf") ||
				alEqual(nm, "ffi-read-u8") ||
				alEqual(nm, "ffi-write-u8") ||
				alEqual(nm, "ffi-memcpy") ||
				alEqual(nm, "ffi-copy-at") ||
				alEqual(nm, "ffi-memset") ||
				alEqual(nm, "ffi-find-json-special") ||
				alEqual(nm, "ffi-skip-json-ws") ||
				alEqual(nm, "ffi-span-eq") ||
				alEqual(nm, "ffi-scan-copy-json-str") ||
				alEqual(nm, "ffi-parse-i64-to") ||
				alEqual(nm, "ffi-parse-f64-to") ||
				alEqual(nm, "ffi-read-f64-vec") ||
				alEqual(nm, "ffi-read-f64-vec-into!") ||
				alEqual(nm, "ffi-write-f64-vec") ||
				alEqual(nm, "ffi-read-i64-vec") ||
				alEqual(nm, "ffi-write-i64-vec") ||
				alEqual(nm, "ffi-f64-dot-ptr") ||
				alEqual(nm, "ffi-f64-dot-norm-ptr")) {
				return "ffi"
			} else if (alEqual(nm, "fd-pread") ||
				alEqual(nm, "fd-pread-u8") ||
				alEqual(nm, "fd-size") ||
				alEqual(nm, "fd-mmap-ro") ||
				alEqual(nm, "fd-munmap") ||
				alEqual(nm, "fd-mmap-len") ||
				alEqual(nm, "fd-mmap-read-u8") ||
				alEqual(nm, "fd-mmap-read-i64") ||
				alEqual(nm, "fd-mmap-read-i64-vec") ||
				alEqual(nm, "fd-mmap-read-f64-vec")) {
				return "fs-ro"
			} else if (alEqual(nm, "fd-open") ||
				alEqual(nm, "fd-close") ||
				alEqual(nm, "fd-pwrite") ||
				alEqual(nm, "fd-write-append") ||
				alEqual(nm, "fd-pwrite-u8") ||
				alEqual(nm, "fd-fdatasync") ||
				alEqual(nm, "fd-ftruncate") ||
				alEqual(nm, "fd-fsync-dir") ||
				alEqual(nm, "fd-flock")) {
				return "fs-rw"
			} else {
				return nil
			}
		case 109:
			if alEqual(nm, "mmap-file") {
				return "fs-ro"
			} else if alEqual(nm, "make-pid") {
				return "net"
			} else if alEqual(nm, "monitor") {
				return "actors"
			} else {
				return nil
			}
		case 110:
			if (alEqual(nm, "node-listen") || alEqual(nm, "node-connect")) {
				return "net"
			} else {
				return nil
			}
		case 112:
			if (alEqual(nm, "print") || alEqual(nm, "print-err")) {
				return "io"
			} else if alEqual(nm, "pmap") {
				return "actors"
			} else if (alEqual(nm, "proc-spawn") ||
				alEqual(nm, "proc-write") ||
				alEqual(nm, "proc-read-line") ||
				alEqual(nm, "proc-wait")) {
				return "exec"
			} else {
				return nil
			}
		case 114:
			if alEqual(nm, "read-line") {
				return "io"
			} else if alEqual(nm, "read-file") {
				return "fs-ro"
			} else if (alEqual(nm, "recv") || alEqual(nm, "recv-timeout")) {
				return "actors"
			} else {
				return nil
			}
		case 115:
			if (alEqual(nm, "sys-argv") || alEqual(nm, "sys-time-ns")) {
				return "io"
			} else if alEqual(nm, "sys-fd-read-bytes") {
				return "io+fs-ro"
			} else if alEqual(nm, "sys-fd-write-bytes") {
				return "io+fs-rw"
			} else if (alEqual(nm, "sys-fd-read-ptr") ||
				alEqual(nm, "sys-fd-read-exact-ptr") ||
				alEqual(nm, "sys-fd-write-ptr")) {
				return "io+ffi"
			} else if (alEqual(nm, "sys-stat") ||
				alEqual(nm, "sys-readdir") ||
				alEqual(nm, "sys-lstat") ||
				alEqual(nm, "sys-readlink") ||
				alEqual(nm, "sys-getcwd") ||
				alEqual(nm, "sys-random-bytes")) {
				return "fs-ro"
			} else if (alEqual(nm, "sys-mkdir") || alEqual(nm, "sys-rename") || alEqual(nm, "sys-unlink")) {
				return "fs-rw"
			} else if alEqual(nm, "sys-exec") {
				return "exec"
			} else if (alEqual(nm, "spawn") || alEqual(nm, "self") || alEqual(nm, "send")) {
				return "actors"
			} else if (alEqual(nm, "shm-ring-attach") ||
				alEqual(nm, "shm-ring-call") ||
				alEqual(nm, "shm-ring-close")) {
				return "net"
			} else {
				return nil
			}
		case 117:
			if (alEqual(nm, "unix-listen") ||
				alEqual(nm, "unix-accept") ||
				alEqual(nm, "unix-connect") ||
				alEqual(nm, "unix-read-line") ||
				alEqual(nm, "unix-read-line-bounded") ||
				alEqual(nm, "unix-write") ||
				alEqual(nm, "unix-write-bounded") ||
				alEqual(nm, "unix-close")) {
				return "net"
			} else if (alEqual(nm, "uring-probe") || alEqual(nm, "uring-batch-pread-u8")) {
				return "fs-ro"
			} else if alEqual(nm, "uring-batch-pwrite-sync") {
				return "fs-rw"
			} else {
				return nil
			}
		case 119:
			if alEqual(nm, "write-file") {
				return "fs-rw"
			} else if alEqual(nm, "write-stdout") {
				return "io"
			} else {
				return nil
			}
		case 120:
			if alEqual(nm, "xa-try") {
				return "try"
			} else if alEqual(nm, "xa-write-elf-raw") {
				return "fs-rw"
			} else if (alEqual(nm, "xa-jit-call") ||
				alEqual(nm, "xa-jit-sandbox") ||
				alEqual(nm, "xa-jit-sandbox-stats") ||
				alEqual(nm, "xa-jit-sandbox-isolated")) {
				return "jit"
			} else {
				return nil
			}
		default:
			return nil
		}
	}
}

// Literal stdio fd test for a raw-fd byte builtin call: the first argument is the fixnum 0, 1 or 2.
func xaOpStdioFdLitP(args any) any {
	return alAnd(
		pairp(args),
		func() any {
			return func() any {
				a := alHead(args)
				return (numberp(a) && (!f64p(a)) && (alEqual(a, 0) || alEqual(a, 1) || alEqual(a, 2)))
			}()
		},
	)
}

// Whether `(nm . args)` is a `sys-fd-read-bytes` / `sys-fd-write-bytes` call on a literal stdin, stdout or stderr fd.
func xaOpStdioFdCallP(nm any, args any) any {
	return alAnd(
		(alEqual(nm, "sys-fd-read-bytes") || alEqual(nm, "sys-fd-write-bytes")),
		func() any {
			return xaOpStdioFdLitP(args)
		},
	)
}

// Call-site capability of builtin `hname0` on `args`: a raw-fd byte call on a literal stdio fd needs only `io`; any other
// call or first-class reference keeps `xa-op-required-cap` (`io+fs-ro` / `io+fs-rw` contain `io`, so -O2 only weakens it).
func xaOpCallRequiredCap(hname0 any, args any) any {
	if alTruthy(xaOpStdioFdCallP(xaBiName(hname0), args)) {
		return "io"
	} else {
		return xaOpRequiredCap(hname0)
	}
}

// A sandbox can never be granted "jit" or "ffi" (both escape sandbox containment), nor an unknown or internal composite
// token (`io+ffi`): only the single capability names the Tier-1 runtime parser (rt_sb_parse_cap_tok) grants survive.
func xaCapsDropJit(xs XaCompAnaStrList, acc XaCompAnaStrList) XaCompAnaStrList {
	if (xs == nil) {
		return reverse(acc)
	} else if (alEqual(alHead(xs), "jit") ||
		alEqual(alHead(xs), "ffi") ||
		(!alTruthy(xaCapNameValidP(alHead(xs))))) {
		return xaCapsDropJit(alTail(xs), acc)
	} else {
		return xaCapsDropJit(alTail(xs), alCons(alHead(xs), acc))
	}
}

// Checks whether a required capability is granted by an allowlist, including hierarchy rules (`fs` implies
// `fs-ro`/`fs-rw`). A composite requirement (`io+ffi`, `io+fs-ro`, `io+fs-rw`) is always split into its parts first, so a
// literal composite token in a caller-supplied allowlist (an `xa-jit-sandbox` caps string) never grants it.
func xaCapAllowedP(reqcap string, allowedList XaCompAnaStrList) bool {
	if alEqual(reqcap, "io+ffi") {
		return (alTruthy(xaStrInListP("io", allowedList)) && alTruthy(xaStrInListP("ffi", allowedList)))
	} else if alEqual(reqcap, "io+fs-ro") {
		return (alTruthy(xaStrInListP("io", allowedList)) &&
			(alTruthy(xaStrInListP("fs-ro", allowedList)) ||
				alTruthy(xaStrInListP("fs", allowedList)) ||
				alTruthy(xaStrInListP("fs-rw", allowedList))))
	} else if alEqual(reqcap, "io+fs-rw") {
		return (alTruthy(xaStrInListP("io", allowedList)) &&
			(alTruthy(xaStrInListP("fs-rw", allowedList)) || alTruthy(xaStrInListP("fs", allowedList))))
	} else if alTruthy(xaStrInListP(reqcap, allowedList)) {
		return true
	} else if alEqual(reqcap, "fs-ro") {
		return (alTruthy(xaStrInListP("fs", allowedList)) || alTruthy(xaStrInListP("fs-rw", allowedList)))
	} else if alEqual(reqcap, "fs-rw") {
		return xaStrInListP("fs", allowedList)
	} else {
		return (alEqual(reqcap, "fs") &&
			alTruthy(xaStrInListP("fs-ro", allowedList)) &&
			alTruthy(xaStrInListP("fs-rw", allowedList)))
	}
}

// Tail-recursive splitter breaking a comma-delimited `--caps` string into non-empty capability tokens.
func xaSplitCommaLoop(s string, n int64, start int64, i int64, acc XaCompAnaStrList) XaCompAnaStrList {
	if (i >= n) {
		part := alSub(s, start, n)
		if (alLen(part) > 0) {
			return reverse(alCons(part, acc))
		} else {
			return reverse(acc)
		}
	} else if (alAt(s, i) == 44) {
		part := alSub(s, start, i)
		nacc := func() any { if (alLen(part) > 0) { return alCons(part, acc) }; return acc }()
		return xaSplitCommaLoop(s, n, (i + 1), (i + 1), nacc)
	} else {
		return xaSplitCommaLoop(s, n, start, (i + 1), acc)
	}
}

// Splits a comma-separated capability specification string into a list of capability names.
func xaSplitComma(s string) XaCompAnaStrList {
	return xaSplitCommaLoop(s, alLen(s), 0, 0, nil)
}

// Converts a list of capability symbols or strings into plain strings.
func xaCapsToStrs(xs any, acc XaCompAnaStrList) XaCompAnaStrList {
	if (xs == nil) {
		return reverse(acc)
	} else {
		x := alHead(xs)
		s := func() any { if stringp(x) { return x }; return alStr(x) }()
		return xaCapsToStrs(alTail(xs), alCons(s, acc))
	}
}

// Parses a `--caps` flag (`all`/`*` -> nil unchecked, `none`/`""` -> `(t)`, or allowlist `(t . caps)`).
func xaParseCapsSpec(caps any) any {
	if (caps == nil) {
		return alCons(true, nil)
	} else if (stringp(caps) || symbolp(caps)) {
		s := func() any { if stringp(caps) { return caps }; return alStr(caps) }()
		if (alEqual(s, "all") || alEqual(s, "*")) {
			return nil
		} else if (alEqual(s, "") || alEqual(s, "none")) {
			return alCons(true, nil)
		} else {
			return alCons(true, xaSplitComma(s))
		}
	} else if pairp(caps) {
		lst := xaCapsToStrs(caps, nil)
		if (pairp(lst) && (alTail(lst) == nil)) {
			s0 := alHead(lst)
			if (alEqual(s0, "all") || alEqual(s0, "*")) {
				return nil
			} else if (alEqual(s0, "") || alEqual(s0, "none")) {
				return alCons(true, nil)
			} else {
				return alCons(true, lst)
			}
		} else {
			return alCons(true, lst)
		}
	} else {
		return alCons(true, nil)
	}
}

// "all" / "*" parse to nil (= no static checks); for a sandbox they become an explicit allow-list that
// still omits "jit", so the static check rejects xa-jit-call / xa-jit-sandbox(-stats) under every caps value.
// The defmacro expander's `xa-macro-scratch-caps` also grants nothing but tags the spec (car `'xa-macro-scratch`).
func xaSandboxCapsSpec(caps any) any {
	if alTruthy(xaMacroScratchCapsP(caps)) {
		return []any{alSym("xa-macro-scratch")}
	} else {
		cspec := xaParseCapsSpec(caps)
		if (cspec == nil) {
			return alCons(true, []any{"io", "fs-ro", "fs", "net", "exec", "actors", "try"})
		} else {
			return alCons(true, xaCapsDropJit(alTail(cspec), nil))
		}
	}
}

// Unforgeable compiler-private sentinel closure for defmacro scratch sandbox compiles (never exported).
// local
func xaMacroScratchSentinel() any {
	return nil
}

// Returns the unforgeable compiler-private sentinel closure for defmacro scratch sandboxes: the runtime treats
// non-string/non-list caps as "none" (zero capabilities), and untrusted callers cannot forge `eq` identity with it.
func xaMacroScratchCaps() any {
	return xaMacroScratchSentinel
}

// Recognizes `xa-macro-scratch-caps` by exact static closure pointer identity (`eq`).
func xaMacroScratchCapsP(caps any) any {
	return alEq(caps, xaMacroScratchSentinel)
}

// Extracts bound variable symbols from `let` bindings for lexical shadowing during static capability checking.
func xaCapLetNames(bnds any, acc any) any {
	if (bnds == nil) {
		return reverse(acc)
	} else {
		return xaCapLetNames(alTail(bnds), alCons(xaMacBndVar(alHead(bnds)), acc))
	}
}

// Queues `let*` initializer RHSs with incrementally shadowed lexical scope for static capability checking.
func xaCapPushLetstar(bnds any, bnd any, stk any) any {
	if (bnds == nil) {
		return alCons(bnd, stk)
	} else {
		b := alHead(bnds)
		item := alCons(nth(1, b), bnd)
		nbnd := xaAvlPut(alStr(xaMacBndVar(b)), true, bnd)
		return xaCapPushLetstar(alTail(bnds), nbnd, alCons(item, stk))
	}
}

// Static `--caps` checker step for `let`: checks RHSs in outer scope and body with bound names shadowing builtins.
func xaCapCheckLet(args any, bnd any, rem any, allowed any, exts any, fnname any) any {
	if (pairp(args) == nil) {
		return xaCapCheckLoop(rem, allowed, exts, fnname)
	} else {
		bnds := alHead(args)
		body := alTail(args)
		s1 := xaPushLetRhss(bnds, bnd, rem)
		bnames := xaCapLetNames(bnds, nil)
		nbnd := xaSymSetAddList(bnames, bnd)
		s2 := xaPushExprsWith(nbnd, s1, body)
		return xaCapCheckLoop(s2, allowed, exts, fnname)
	}
}

// Static `--caps` checker step for `let*` propagating lexical shadowing across sequential bindings.
func xaCapCheckLetstar(args any, bnd any, rem any, allowed any, exts any, fnname any) any {
	if (pairp(args) == nil) {
		return xaCapCheckLoop(rem, allowed, exts, fnname)
	} else {
		bnds := alHead(args)
		body := alTail(args)
		res := xaCapPushLetstar(bnds, bnd, rem)
		nbnd := alHead(res)
		s1 := alTail(res)
		s2 := xaPushExprsWith(nbnd, s1, body)
		return xaCapCheckLoop(s2, allowed, exts, fnname)
	}
}

// Static `--caps` checker step for `mv-let`, shadowing bound variables inside the body.
func xaCapCheckMvlet(args any, bnd any, rem any, allowed any, exts any, fnname any) any {
	if ((pairp(args) == nil) || (pairp(alTail(args)) == nil)) {
		return xaCapCheckLoop(rem, allowed, exts, fnname)
	} else {
		vars := xaPureParamNames(alHead(args), nil)
		prod := nth(1, args)
		body := alTail(alTail(args))
		s1 := alCons(alCons(prod, bnd), rem)
		nbnd := xaSymSetAddList(vars, bnd)
		s2 := xaPushExprsWith(nbnd, s1, body)
		return xaCapCheckLoop(s2, allowed, exts, fnname)
	}
}

// Static `--caps` checker step for `lambda`, shadowing parameter names inside the body.
func xaCapCheckLambda(args any, bnd any, rem any, allowed any, exts any, fnname any) any {
	if (pairp(args) == nil) {
		return xaCapCheckLoop(rem, allowed, exts, fnname)
	} else {
		lh := xaParseLambdaHdr(args)
		ps := nth(1, lh)
		body := nth(4, lh)
		nbnd := xaSymSetAddList(ps, bnd)
		s1 := xaPushExprsWith(nbnd, rem, body)
		return xaCapCheckLoop(s1, allowed, exts, fnname)
	}
}

// Per-special-form dispatcher for static `--caps` verification; checks call heads as value/op references.
func xaCapCheckForm(hd any, hname any, args any, bnd any, rem any, allowed any, exts any, fnname any) any {
	if (alEqual(hname, "quote") || alEqual(hname, "__xa_vec_lit")) {
		return xaCapCheckLoop(rem, allowed, exts, fnname)
	} else if alEqual(hname, "let") {
		return xaCapCheckLet(args, bnd, rem, allowed, exts, fnname)
	} else if alEqual(hname, "let*") {
		return xaCapCheckLetstar(args, bnd, rem, allowed, exts, fnname)
	} else if alEqual(hname, "mv-let") {
		return xaCapCheckMvlet(args, bnd, rem, allowed, exts, fnname)
	} else if alEqual(hname, "lambda") {
		return xaCapCheckLambda(args, bnd, rem, allowed, exts, fnname)
	} else if alEqual(hname, "cond") {
		return xaCapCheckLoop(xaPushCondClauses(args, bnd, rem), allowed, exts, fnname)
	} else if alEqual(hname, "case") {
		if (pairp(args) == nil) {
			return xaCapCheckLoop(rem, allowed, exts, fnname)
		} else {
			s1 := alCons(alCons(alHead(args), bnd), rem)
			return xaCapCheckLoop(xaPushCaseClauses(alTail(args), bnd, s1), allowed, exts, fnname)
		}
	} else if alEqual(hname, "__xa_setq") {
		if pairp(alTail(args)) {
			return xaCapCheckLoop(alCons(alCons(nth(1, args), bnd), rem), allowed, exts, fnname)
		} else {
			return xaCapCheckLoop(rem, allowed, exts, fnname)
		}
	} else if alEqual(hname, "__xa_uniq") {
		return xaCapCheckLoop(
			xaPushExprsWith(
				bnd,
				rem,
				func() any { if pairp(alTail(args)) { return []any{nth(1, args)} }; return nil }(),
			),
			allowed,
			exts,
			fnname,
		)
	} else if (alEqual(hname, "if") ||
		alEqual(hname, "and") ||
		alEqual(hname, "or") ||
		alEqual(hname, "progn") ||
		alEqual(hname, "__xa_while") ||
		alEqual(hname, "catch-return") ||
		alEqual(hname, "return-val") ||
		alEqual(hname, "values") ||
		alEqual(hname, "with-arena")) {
		return xaCapCheckLoop(xaPushExprsWith(bnd, rem, args), allowed, exts, fnname)
	} else if (alTruthy(xaOpStdioFdCallP(xaBiName(hname), args)) &&
		(alTruthy(xaBiAliasP(hname)) ||
			((xaSbHasP(hname, bnd) == nil) && (xaExternCP(hname, exts) == nil)))) {
		if alTruthy(xaCapAllowedP("io", allowed)) {
			return xaCapCheckLoop(xaPushExprsWith(bnd, rem, args), allowed, exts, fnname)
		} else {
			panic(alCat("Capability error in ", alCat(fnname, alCat(": ", alCat(hname, " requires capability io")))))
		}
	} else {
		s1 := xaPushExprsWith(bnd, rem, args)
		return xaCapCheckLoop(alCons(alCons(hd, bnd), s1), allowed, exts, fnname)
	}
}

// Explicit-stack static `--caps` verifier rejecting any unshadowed reference to a builtin lacking its capability.
// A name bound by an `(extern-c ...)` of this module (`exts`) is a foreign function, not the builtin it shadows, so
// it carries no builtin capability here: `xa-check-caps-mod` already gates every `extern-c` module on `ffi`.
func xaCapCheckLoop(stk any, allowed any, exts any, fnname any) any {
	if (stk == nil) {
		return true
	} else {
		top := alHead(stk)
		rem := alTail(stk)
		expr := alHead(top)
		bnd := alTail(top)
		if symbolp(expr) {
			nm := alStr(expr)
			if ((xaSbHasP(nm, bnd) == nil) && (xaExternCP(nm, exts) == nil)) {
				rc := xaOpRequiredCap(nm)
				if ((!(rc == nil)) && (xaCapAllowedP(rc, allowed) == nil)) {
					panic(alCat("Capability error in ", alCat(fnname, alCat(": ", alCat(nm, alCat(" requires capability ", rc))))))
				} else {
					return xaCapCheckLoop(rem, allowed, exts, fnname)
				}
			} else {
				return xaCapCheckLoop(rem, allowed, exts, fnname)
			}
		} else if (pairp(expr) == nil) {
			return xaCapCheckLoop(rem, allowed, exts, fnname)
		} else {
			hd := alHead(expr)
			args := alTail(expr)
			if symbolp(hd) {
				return xaCapCheckForm(hd, alStr(hd), args, bnd, rem, allowed, exts, fnname)
			} else {
				return xaCapCheckLoop(xaPushExprsWith(bnd, rem, expr), allowed, exts, fnname)
			}
		}
	}
}

// Runs static `--caps` verification across every compiled function body in the module.
func xaCapCheckFuns(names any, funs any, allowed any, exts any) any {
	if (names == nil) {
		return true
	} else {
		fname := alHead(names)
		hit := xaSbGet(fname, funs)
		if (hit == nil) {
			return xaCapCheckFuns(alTail(names), funs, allowed, exts)
		} else {
			frec := alTail(hit)
			params := nth(2, frec)
			body := nth(3, frec)
			bnd0 := xaSymSetAddList(params, nil)
			stk0 := xaPushExprsWith(bnd0, nil, body)
			ok := xaCapCheckLoop(stk0, allowed, exts, fname)
			if alTruthy(ok) {
				return xaCapCheckFuns(alTail(names), funs, allowed, exts)
			} else {
				return nil
			}
		}
	}
}

// Compute an allowlist of all non-denied capabilities from a target `deny-mask` (10-bit mask 0..1023).
func xaCapsFromDenyMask(denyMask any) any {
	return xaMaskToCaps((1023 & (1023 ^ denyMask)))
}

// Return the target-level capability deny mask enforced on mod. Static zero-libc ELF builds allow PAL-backed
// `!ffi` raw-buffer/FD builtins (while `extern-c` / `export-c` remain strictly gated on `--out-obj` / `--lib`).
func xaCapsEffDenyMask(mod any) any {
	return xaTgtCapsDeny(xaCmodTargetDesc(mod))
}

// Module-level static `--caps`, target-denied capability, and FFI validation gate. Target denial walks every function
// body and the top-level forms for builtin references the target denies: declared capabilities alone are not enough,
// since a denied builtin passed as a value to a callee that never invokes it (an effect-polymorphic `!e` or typed
// `!ffi` callback parameter) adds no capability to the caller yet still links its runtime closure.
func xaCheckCapsMod(mod any) any {
	_fok := xaFfiValidateMod(mod)
	effDeny := xaCapsEffDenyMask(mod)
	tt0 := xaCmodTyptbl(mod)
	exts := func() any { if (tt0 == nil) { return nil }; return alHead(alTail(tt0)) }()
	_tok := func() any {
		if (effDeny == 0) {
			return true
		} else {
			tallow := xaCapsFromDenyMask(effDeny)
			_t1 := xaCapCheckFuns(xaCmodXcmfunord(mod), xaCmodXcmfuns(mod), tallow, exts)
			_t2 := xaCapCheckLoop(xaPushExprsWith(nil, nil, xaCmodXcmtops(mod)), tallow, exts, "<top-level>")
			return true
		}
	}()
	cspec := xaCmodCaps(mod)
	if (cspec == nil) {
		return mod
	} else {
		allowed := alTail(cspec)
		tfn := xaCmodTraceFn(mod)
		ffi := xaCmodFfi(mod)
		hasExts := (pairp(ffi) && (!(alHead(ffi) == nil)))
		if ((!(tfn == nil)) && (xaCapAllowedP("io", allowed) == nil)) {
			panic("Capability error: --trace requires capability io")
		} else if (alTruthy(hasExts) && (xaCapAllowedP("ffi", allowed) == nil)) {
			panic("Capability error: extern-c requires capability ffi")
		} else {
			ok1 := xaCapCheckFuns(xaCmodXcmfunord(mod), xaCmodXcmfuns(mod), allowed, exts)
			ok2 := xaCapCheckLoop(xaPushExprsWith(nil, nil, xaCmodXcmtops(mod)), allowed, exts, "<top-level>")
			if (alTruthy(ok1) && alTruthy(ok2)) {
				return mod
			} else {
				return mod
			}
		}
	}
}

// Pushes all test and body forms of `cond` clauses onto a flat analysis stack.
func xaLeafCondPush(cls any, stk any) any {
	if (cls == nil) {
		return stk
	} else {
		cl := alHead(cls)
		return xaLeafCondPush(alTail(cls), xaRevPrepend(cl, stk))
	}
}

// Detects quoted pairs/vectors/maps whose static construction disqualifies a function from simple AST inlining.
func xaInlineCompoundQuoteP(args any) any {
	return (pairp(args) && (pairp(alHead(args)) || vecp(alHead(args)) || mapp(alHead(args))))
}

// Pushes `case` clause bodies onto the reachability/reference scan stack while skipping datum keys.
func xaRefScanPushCase(cls any, stk any) any {
	if (cls == nil) {
		return stk
	} else {
		cl := alHead(cls)
		return xaRefScanPushCase(alTail(cls), xaRevPrepend(alTail(cl), stk))
	}
}

// Explicit-stack reachability scanner finding all defined functions referenced by an expression or function body.
func xaRefScanLoop(stk any, funs any, vis any, work any) any {
	if (stk == nil) {
		return alCons(vis, work)
	} else {
		expr := alHead(stk)
		rem := alTail(stk)
		if symbolp(expr) {
			return xaRefScanSym(alStr(expr), rem, funs, vis, work)
		} else if (pairp(expr) == nil) {
			return xaRefScanLoop(rem, funs, vis, work)
		} else {
			hd := alHead(expr)
			args := alTail(expr)
			if (symbolp(hd) == nil) {
				return xaRefScanLoop(xaRevPrepend(expr, rem), funs, vis, work)
			} else {
				hname := alStr(hd)
				if (alEqual(hname, "quote") || alEqual(hname, "__xa_vec_lit")) {
					return xaRefScanLoop(rem, funs, vis, work)
				} else if (alEqual(hname, "__xa_ffi_cb") && pairp(args) && stringp(alHead(args))) {
					return xaRefScanSym(alHead(args), rem, funs, vis, work)
				} else if alEqual(hname, "__xa_uniq") {
					return xaRefScanLoop(
						func() any { if pairp(alTail(args)) { return alCons(nth(1, args), rem) }; return rem }(),
						funs,
						vis,
						work,
					)
				} else if alEqual(hname, "case") {
					return xaRefScanLoop(alCons(alHead(args), xaRefScanPushCase(alTail(args), rem)), funs, vis, work)
				} else if (alEqual(hname, "let") || alEqual(hname, "let*")) {
					return xaRefScanLet(args, rem, funs, vis, work)
				} else if alEqual(hname, "mv-let") {
					return xaRefScanLoop(xaRevPrepend(alTail(args), rem), funs, vis, work)
				} else if alEqual(hname, "lambda") {
					return xaRefScanLoop(xaRevPrepend(nth(4, xaParseLambdaHdr(args)), rem), funs, vis, work)
				} else if alEqual(hname, "cond") {
					return xaRefScanLoop(xaLeafCondPush(args, rem), funs, vis, work)
				} else {
					s1 := xaRevPrepend(args, rem)
					return xaRefScanSym(hname, s1, funs, vis, work)
				}
			}
		}
	}
}

// Queues `let`/`let*` RHSs and body forms during tree-shaking reference scanning.
func xaRefScanLet(args any, rem any, funs any, vis any, work any) any {
	bnds := alHead(args)
	body := alTail(args)
	s1 := xaPushMcRhss(bnds, rem)
	return xaRefScanLoop(xaRevPrepend(body, s1), funs, vis, work)
}

// Marks a referenced defined function visited and enqueues it onto the tree-shaking BFS worklist.
func xaRefScanSym(nm any, rem any, funs any, vis any, work any) any {
	if (xaSbHasP(nm, funs) == nil) {
		return xaRefScanLoop(rem, funs, vis, work)
	} else if alTruthy(xaSbHasP(nm, vis)) {
		return xaRefScanLoop(rem, funs, vis, work)
	} else {
		nvis := xaSbPut(nm, true, vis)
		return xaRefScanLoop(rem, funs, nvis, alCons(nm, work))
	}
}

// BFS reachability closure over the module call graph for dead-function elimination (tree shaking).
func xaShakeBfsLoop(work any, funs any, vis any) any {
	if (work == nil) {
		return vis
	} else {
		fname := alHead(work)
		rem := alTail(work)
		frec := xaSbGetVal(fname, funs)
		if (frec == nil) {
			return xaShakeBfsLoop(rem, funs, vis)
		} else {
			body := nth(3, frec)
			res := xaRefScanLoop(body, funs, vis, rem)
			return xaShakeBfsLoop(alTail(res), funs, alHead(res))
		}
	}
}

// Seeds the tree-shaking visited set and BFS queue with root function names present in `funs`.
func xaShakeSeedNames(names any, funs any, vis any, work any) any {
	if (names == nil) {
		return alCons(vis, work)
	} else {
		nm := alHead(names)
		if (xaSbHasP(nm, funs) == nil) {
			return xaShakeSeedNames(alTail(names), funs, vis, work)
		} else if alTruthy(xaSbHasP(nm, vis)) {
			return xaShakeSeedNames(alTail(names), funs, vis, work)
		} else {
			nvis := xaSbPut(nm, true, vis)
			return xaShakeSeedNames(alTail(names), funs, nvis, alCons(nm, work))
		}
	}
}

// Collects all non-`defun-local` functions as default roots when no explicit `(export ...)` list is given.
func xaShakeCollectPub(names any, locs any, acc any) any {
	if (names == nil) {
		return reverse(acc)
	} else {
		nm := alHead(names)
		hit := xaSbGet(nm, locs)
		if (((hit == nil) == nil) && alTruthy(alTail(hit))) {
			return xaShakeCollectPub(alTail(names), locs, acc)
		} else {
			return xaShakeCollectPub(alTail(names), locs, alCons(nm, acc))
		}
	}
}

// Filters `xcmfunord` down to reachable functions while preserving original deterministic emission order.
func xaShakeFilterOrd(names any, vis any, acc any) any {
	if (names == nil) {
		return reverse(acc)
	} else {
		nm := alHead(names)
		if alTruthy(xaSbHasP(nm, vis)) {
			return xaShakeFilterOrd(alTail(names), vis, alCons(nm, acc))
		} else {
			return xaShakeFilterOrd(alTail(names), vis, acc)
		}
	}
}

// Tree-shaking pass pruning unreachable functions from `xcmfunord` while keeping exports, top-levels, and
// runtime/trace stdlib hooks.
func xaShakeModOpts(mod any, force any, includeStdRoots any) any {
	exps := xaCmodXcmexports(mod)
	if ((exps == nil) && (force == nil)) {
		return mod
	} else {
		funs := xaCmodXcmfuns(mod)
		stds0 := func() any {
			if alTruthy(includeStdRoots) {
				return []any{
					"xa-std-parse-lisp",
					"xa-std-format-sexp",
					"xa-std-format-program",
					"xa-std-sort-keys",
					"xa-std-f64-parse",
				}
			} else {
				return nil
			}
		}()
		tfn := xaCmodTraceFn(mod)
		stds := func() any { if ((!(tfn == nil)) && (alLen(tfn) > 0)) { return alCons("xa-std-json-str", stds0) }; return stds0 }()
		r0 := xaShakeSeedNames(stds, funs, nil, nil)
		roots := exps
		if (roots == nil) {
			return xaShakeModPub(mod, r0)
		} else {
			return xaShakeModFinish(mod, roots, r0)
		}
	}
}

// Default tree-shaking entry point including mandatory stdlib runtime hooks (`parse-lisp`, `format-*`,
// `sort-keys`, `f64-parse`).
func xaShakeMod(mod any, force any) any {
	return xaShakeModOpts(mod, force, true)
}

// Finishes tree shaking using all public (non-local) functions as roots when no explicit exports exist.
func xaShakeModPub(mod any, r0 any) any {
	pubs := xaShakeCollectPub(xaCmodXcmfunord(mod), xaCmodXcmlocals(mod), nil)
	return xaShakeModFinish(mod, pubs, r0)
}

// Runs BFS reachability from root names plus top-level forms and installs the pruned `xcmfunord` in `xa-cmod`.
func xaShakeModFinish(mod any, roots any, r0 any) any {
	funs := xaCmodXcmfuns(mod)
	r1 := xaShakeSeedNames(roots, funs, alHead(r0), alTail(r0))
	r2 := xaRefScanLoop(xaCmodXcmtops(mod), funs, alHead(r1), alTail(r1))
	vis := xaShakeBfsLoop(alTail(r2), funs, alHead(r2))
	kept := xaShakeFilterOrd(xaCmodXcmfunord(mod), vis, nil)
	v := alTail(alTail(alTail(mod)))
	return xaCmodWithV(mod, alPut(v, 1, kept))
}

// Identifies expressions statically guaranteed to evaluate to a 61-bit tagged fixnum (literals and
// unshadowed fixnum builtins).
func xaStaticFixExprP(expr any, pfix any, funs any) any {
	if numberp(expr) {
		return xaFixnumFits(expr)
	} else if (pairp(expr) == nil) {
		return nil
	} else {
		hd := alHead(expr)
		if (symbolp(hd) == nil) {
			return nil
		} else {
			hn := alStr(hd)
			if ((!(xaSbHasP(hn, pfix) == nil)) || alTruthy(xaSbHasP(hn, funs))) {
				return nil
			} else {
				return xaStrIn(
					hn,
					"fx+",
					"fx-",
					"fx*",
					"fx/",
					"fxmod",
					"fxand",
					"fxor",
					"fxxor",
					"fxshl",
					"fxshr",
					"string-length",
					"char-code",
					"char-code-at",
					"byte",
					"length",
					"len",
					"vec-len",
					"map-len",
					"string-find",
					"bytes-skip-ws",
					"bytes-scan-atom",
					"bytes-find-byte",
					"slice-len",
					"slice-ref",
					"f64-vec-len",
					"i64-vec-len",
					"f32-vec-len",
					"i32-vec-len",
					"i32-vec-ref",
					"u8-vec-len",
					"u8-vec-ref",
					"u8-vec-sum",
				)
			}
		}
	}
}

// Identifies runtime-invoked stdlib hook functions excluded from internal fixnum-parameter specialization.
func xaFpStdHookP(fn any) any {
	return (alEqual(fn, "xa-std-parse-lisp") ||
		alEqual(fn, "xa-std-format-sexp") ||
		alEqual(fn, "xa-std-sort-keys") ||
		alEqual(fn, "xa-std-format-program") ||
		alEqual(fn, "xa-std-f64-parse"))
}

// Builds an AVL set of exported function names whose calling conventions must stay polymorphic.
func xaFpBuildExpSet(exps any, set any) any {
	if (exps == nil) {
		return set
	} else {
		return xaFpBuildExpSet(alTail(exps), xaAvlPut(alHead(exps), true, set))
	}
}

// Decides whether a function has closed call sites (local or unexported in whole-program build) eligible
// for fixparam inference.
func xaFpCanSeedP(fn any, mod any, hasexps any, expset any) any {
	if (alTruthy(hasexps) && ((xaSbHasP(fn, expset) == nil) == nil)) {
		return nil
	} else {
		lhit := xaSbGet(fn, xaCmodXcmlocals(mod))
		if (((lhit == nil) == nil) && alTruthy(alTail(lhit))) {
			return true
		} else if (alTruthy(hasexps) && alEqual(alLen(xaCmodXcmobjpfx(mod)), 0)) {
			if alTruthy(xaFpStdHookP(fn)) {
				return nil
			} else {
				return true
			}
		} else {
			return nil
		}
	}
}

// Seeds candidate internal functions into the fixparam table with initial per-parameter flags (1 if
// unmutated, 0 if mutated).
func xaFpSeedLocals(names any, mod any, hasexps any, expset any, tbl any) any {
	if (names == nil) {
		return tbl
	} else {
		fn := alHead(names)
		if (xaFpCanSeedP(fn, mod, hasexps, expset) == nil) {
			return xaFpSeedLocals(alTail(names), mod, hasexps, expset, tbl)
		} else {
			frec := xaSbGetVal(fn, xaCmodXcmfuns(mod))
			arity := nth(1, frec)
			if alEqual(arity, 0) {
				return xaFpSeedLocals(alTail(names), mod, hasexps, expset, tbl)
			} else {
				body := nth(3, frec)
				mres := xaAnalyzeFnBodyWith(nth(2, frec), body)
				mset := nth(2, mres)
				flags := xaFpInitFlags(nth(2, frec), mset, nil)
				ent := []any{0, 0, flags}
				return xaFpSeedLocals(alTail(names), mod, hasexps, expset, xaSbPut(fn, ent, tbl))
			}
		}
	}
}

// Initializes per-parameter fixnum candidate flags to `1` for unmutated parameters and `0` for mutated ones.
func xaFpInitFlags(params any, mset any, acc any) any {
	if (params == nil) {
		return reverse(acc)
	} else {
		pn := alStr(alHead(params))
		if (xaSbHasP(pn, mset) == nil) {
			return xaFpInitFlags(alTail(params), mset, alCons(1, acc))
		} else {
			return xaFpInitFlags(alTail(params), mset, alCons(0, acc))
		}
	}
}

// Checks whether a variable name is currently proven fixnum in the local `pfix` AVL map.
func xaFpPfixHasP(nm any, pfix any) any {
	hit := xaAvlGet(nm, pfix)
	return alAnd(((hit == nil) == nil), func() any { return alTail(hit) })
}

// Tests whether a call argument is statically a fixnum expression or a known fixnum local variable.
func xaFpArgFixP(expr any, pfix any, funs any) any {
	if alTruthy(xaStaticFixExprP(expr, pfix, funs)) {
		return true
	} else if symbolp(expr) {
		return xaFpPfixHasP(alStr(expr), pfix)
	} else {
		return nil
	}
}

// Intersects a call site's argument fixnum-ness with the callee's parameter flags (preserving self-passing
// params in self-recursion).
func xaFpMergeArgs(args any, pnames any, flags any, isself any, pfix any, funs any, acc any) any {
	if (flags == nil) {
		return reverse(acc)
	} else {
		flg := alHead(flags)
		if alEqual(flg, 0) {
			return xaFpMergeArgs(alTail(args), alTail(pnames), alTail(flags), isself, pfix, funs, alCons(0, acc))
		} else {
			a0 := alHead(args)
			pn := alHead(pnames)
			if (alTruthy(isself) && symbolp(a0) && alEqual(alStr(a0), pn)) {
				return xaFpMergeArgs(alTail(args), alTail(pnames), alTail(flags), isself, pfix, funs, alCons(1, acc))
			} else if alTruthy(xaFpArgFixP(a0, pfix, funs)) {
				return xaFpMergeArgs(alTail(args), alTail(pnames), alTail(flags), isself, pfix, funs, alCons(1, acc))
			} else {
				return xaFpMergeArgs(alTail(args), alTail(pnames), alTail(flags), isself, pfix, funs, alCons(0, acc))
			}
		}
	}
}

// Marks a function as escaped (first-class value or arity mismatch) so none of its parameters are assumed fixnum.
func xaFpMarkEscape(nm any, tbl any) any {
	ent := xaSbGetVal(nm, tbl)
	if (ent == nil) {
		return tbl
	} else {
		nent := []any{alHead(ent), 1, nth(2, ent)}
		return xaSbPut(nm, nent, tbl)
	}
}

// Records a direct call site against the fixparam table, intersecting argument fixnum proofs or marking
// escape on arity mismatch.
func xaFpRecordCall(hname any, args any, curfn any, pfix any, mod any, tbl any) any {
	ent := xaSbGetVal(hname, tbl)
	if (ent == nil) {
		return tbl
	} else if alEqual(nth(1, ent), 1) {
		return tbl
	} else {
		funs := xaCmodXcmfuns(mod)
		frec := xaSbGetVal(hname, funs)
		if (!(alEqual(xaListLen(args), nth(1, frec)))) {
			return xaFpMarkEscape(hname, tbl)
		} else {
			pnames := xaParamNamesList(nth(2, frec), nil)
			isself := alEqual(hname, curfn)
			nflags := xaFpMergeArgs(args, pnames, nth(2, ent), isself, pfix, funs, nil)
			if (alEqual(alHead(ent), 1) && alEqual(nflags, nth(2, ent))) {
				return tbl
			} else {
				return xaSbPut(hname, []any{1, 0, nflags}, tbl)
			}
		}
	}
}

// Clears fixnum knowledge for newly bound local variables (`mv-let`/`lambda`) that shadow outer bindings.
func xaFpShadowSyms(syms any, pfix any) any {
	if (syms == nil) {
		return pfix
	} else {
		return xaFpShadowSyms(alTail(syms), xaAvlPut(alStr(alHead(syms)), nil, pfix))
	}
}

// Seeds a function's local `pfix` map from the previous pass's proven fixnum-parameter flags.
func xaFpSeedPfix(params any, flags any, acc any) any {
	if (params == nil) {
		return acc
	} else {
		pn := alStr(alHead(params))
		is1 := (pairp(flags) && alEqual(alHead(flags), 1))
		rflags := func() any { if pairp(flags) { return alTail(flags) }; return nil }()
		return xaFpSeedPfix(alTail(params), rflags, xaAvlPut(pn, is1, acc))
	}
}

// Extends `pfix` for a `let` body with unmutated bindings whose RHS expressions are proven fixnums.
func xaFpLetBodyPfix(bnds any, outerpfix any, mset any, funs any, npfix any) any {
	if (bnds == nil) {
		return npfix
	} else {
		b := alHead(bnds)
		vn := alStr(alHead(b))
		rhs := nth(1, b)
		if ((xaSbHasP(vn, mset) == nil) && alTruthy(xaFpArgFixP(rhs, outerpfix, funs))) {
			return xaFpLetBodyPfix(alTail(bnds), outerpfix, mset, funs, xaAvlPut(vn, true, npfix))
		} else {
			return xaFpLetBodyPfix(alTail(bnds), outerpfix, mset, funs, xaAvlPut(vn, nil, npfix))
		}
	}
}

// Queues `let*` RHSs and incrementally propagates proven fixnum bindings into `pfix`.
func xaFpPushLetstar(bnds any, curpfix any, mset any, funs any, stk any) any {
	if (bnds == nil) {
		return alCons(curpfix, stk)
	} else {
		b := alHead(bnds)
		vn := alStr(alHead(b))
		rhs := nth(1, b)
		s1 := alCons(alCons(rhs, curpfix), stk)
		npfix := func() any { if ((xaSbHasP(vn, mset) == nil) && alTruthy(xaFpArgFixP(rhs, curpfix, funs))) { return xaAvlPut(vn, true, curpfix) }; return xaAvlPut(vn, nil, curpfix) }()
		return xaFpPushLetstar(alTail(bnds), npfix, mset, funs, s1)
	}
}

// Pushes only compound forms and symbols present in `tbl` paired with `pfix` onto the fixparam scan stack.
func xaFpPushExprsTbl(pfix any, tbl any, acc any, xs any) any {
	if (xs == nil) {
		return acc
	} else {
		x := alHead(xs)
		return xaFpPushExprsTbl(
			pfix,
			tbl,
			func() any { if (pairp(x) || (symbolp(x) && alTruthy(xaSbHasP(alStr(x), tbl)))) { return alCons(alCons(x, pfix), acc) }; return acc }(),
			alTail(xs),
		)
	}
}

// Explicit-stack call-site and escape scanner driving inter-procedural fixnum-parameter inference.
func xaFpScanLoop(stk any, curfn any, mset any, mod any, tbl any) any {
	if (stk == nil) {
		return tbl
	} else {
		top := alHead(stk)
		rem := alTail(stk)
		expr := alHead(top)
		pfix := alTail(top)
		if symbolp(expr) {
			nm := alStr(expr)
			return xaFpScanLoop(
				rem,
				curfn,
				mset,
				mod,
				func() any { if alTruthy(xaSbHasP(nm, tbl)) { return xaFpMarkEscape(nm, tbl) }; return tbl }(),
			)
		} else if (pairp(expr) == nil) {
			return xaFpScanLoop(rem, curfn, mset, mod, tbl)
		} else {
			hd := alHead(expr)
			args := alTail(expr)
			if (symbolp(hd) == nil) {
				return xaFpScanLoop(xaFpPushExprsTbl(pfix, tbl, rem, expr), curfn, mset, mod, tbl)
			} else {
				__xar_case_k := hd
				switch __xar_case_k {
				case alSym("quote"):
					return xaFpScanLoop(rem, curfn, mset, mod, tbl)
				case alSym("case"):
					return xaFpScanLoop(
						alCons(alCons(alHead(args), pfix), xaPushCaseClauses(alTail(args), pfix, rem)),
						curfn,
						mset,
						mod,
						tbl,
					)
				case alSym("let"):
					return xaFpScanLet(args, pfix, rem, curfn, mset, mod, tbl)
				case alSym("let*"):
					return xaFpScanLetstar(args, pfix, rem, curfn, mset, mod, tbl)
				case alSym("mv-let"):
					return xaFpScanMvlet(args, pfix, rem, curfn, mset, mod, tbl)
				case alSym("lambda"):
					return xaFpScanLam(args, pfix, rem, curfn, mset, mod, tbl)
				case alSym("cond"):
					return xaFpScanLoop(xaPushCondClauses(args, pfix, rem), curfn, mset, mod, tbl)
				default:
					hname := alStr(hd)
					if ((alLen(hname) > 0) && (alAt(hname, 0) == 95)) {
						if alEqual(hname, "__xa_vec_lit") {
							return xaFpScanLoop(rem, curfn, mset, mod, tbl)
						} else if alEqual(hname, "__xa_uniq") {
							return xaFpScanLoop(
								func() any { if pairp(alTail(args)) { return alCons(alCons(nth(1, args), pfix), rem) }; return rem }(),
								curfn,
								mset,
								mod,
								tbl,
							)
						} else {
							tbl2 := func() any { if (alTruthy(xaSbHasP(hname, tbl)) && (xaSbHasP(hname, pfix) == nil)) { return xaFpRecordCall(hname, args, curfn, pfix, mod, tbl) }; return tbl }()
							return xaFpScanLoop(xaFpPushExprsTbl(pfix, tbl2, rem, args), curfn, mset, mod, tbl2)
						}
					} else {
						tbl2 := func() any { if (alTruthy(xaSbHasP(hname, tbl)) && (xaSbHasP(hname, pfix) == nil)) { return xaFpRecordCall(hname, args, curfn, pfix, mod, tbl) }; return tbl }()
						return xaFpScanLoop(xaFpPushExprsTbl(pfix, tbl2, rem, args), curfn, mset, mod, tbl2)
					}
				}
			}
		}
	}
}

// Fixparam scan step for `let`: scans RHSs in outer `pfix` and body with inferred fixnum bindings.
func xaFpScanLet(args any, pfix any, rem any, curfn any, mset any, mod any, tbl any) any {
	bnds := alHead(args)
	body := alTail(args)
	s1 := xaPushLetRhss(bnds, pfix, rem)
	bpfix := xaFpLetBodyPfix(bnds, pfix, mset, xaCmodXcmfuns(mod), pfix)
	return xaFpScanLoop(xaPushExprsWith(bpfix, s1, body), curfn, mset, mod, tbl)
}

// Fixparam scan step for `let*` threading sequential fixnum binding facts through RHSs and body.
func xaFpScanLetstar(args any, pfix any, rem any, curfn any, mset any, mod any, tbl any) any {
	bnds := alHead(args)
	body := alTail(args)
	res := xaFpPushLetstar(bnds, pfix, mset, xaCmodXcmfuns(mod), rem)
	return xaFpScanLoop(xaPushExprsWith(alHead(res), alTail(res), body), curfn, mset, mod, tbl)
}

// Fixparam scan step for `mv-let`, shadowing multi-value bound names to unknown in the body.
func xaFpScanMvlet(args any, pfix any, rem any, curfn any, mset any, mod any, tbl any) any {
	vars := xaPureParamNames(alHead(args), nil)
	prod := nth(1, args)
	body := alTail(alTail(args))
	s1 := alCons(alCons(prod, pfix), rem)
	npfix := xaFpShadowSyms(vars, pfix)
	return xaFpScanLoop(xaPushExprsWith(npfix, s1, body), curfn, mset, mod, tbl)
}

// Fixparam scan step for `lambda`, shadowing parameter names to unknown in the body.
func xaFpScanLam(args any, pfix any, rem any, curfn any, mset any, mod any, tbl any) any {
	lh := xaParseLambdaHdr(args)
	ps := nth(1, lh)
	body := nth(4, lh)
	npfix := xaFpShadowSyms(ps, pfix)
	return xaFpScanLoop(xaPushExprsWith(npfix, rem, body), curfn, mset, mod, tbl)
}

// Precomputes `(fn params body mset)` records for functions mentioning any candidate in `raw0`, reusing `mres-tbl`.
func xaFpPrepareDefunsWith(names any, funs any, raw0 any, mresTbl any, acc any) any {
	if (names == nil) {
		return reverse(acc)
	} else {
		fn := alHead(names)
		frec := xaSbGetVal(fn, funs)
		body := nth(3, frec)
		if ((body == nil) || (xaO2BodyMentionsTblLoop(body, raw0) == nil)) {
			return xaFpPrepareDefunsWith(alTail(names), funs, raw0, mresTbl, acc)
		} else {
			params := nth(2, frec)
			mhit := xaSbGetVal(fn, mresTbl)
			mset := func() any { if (!(mhit == nil)) { return nth(2, mhit) }; return nth(2, xaAnalyzeFnBodyWith(params, body)) }()
			return xaFpPrepareDefunsWith(
				alTail(names),
				funs,
				raw0,
				mresTbl,
				alCons([]any{fn, params, body, mset}, acc),
			)
		}
	}
}

// Scans all prepared function bodies using the current known fixparam table to refine callee parameter flags.
func xaFpScanDefuns(defs any, known any, mod any, tbl any) any {
	if (defs == nil) {
		return tbl
	} else {
		rec := alHead(defs)
		fn := alHead(rec)
		params := nth(1, rec)
		body := nth(2, rec)
		mset := nth(3, rec)
		pfix0 := xaFpSeedPfix(params, xaSbGetVal(fn, known), nil)
		stk0 := xaPushExprsWith(pfix0, nil, body)
		return xaFpScanDefuns(alTail(defs), known, mod, xaFpScanLoop(stk0, fn, mset, mod, tbl))
	}
}

// Extracts proven fixparam flag lists for non-escaped functions that were called at least once.
func xaFpFinalize(names any, rawtbl any, out any) any {
	if (names == nil) {
		return out
	} else {
		fn := alHead(names)
		ent := xaSbGetVal(fn, rawtbl)
		if (ent == nil) {
			return xaFpFinalize(alTail(names), rawtbl, out)
		} else if (alEqual(alHead(ent), 1) && alEqual(nth(1, ent), 0)) {
			return xaFpFinalize(alTail(names), rawtbl, xaSbPut(fn, nth(2, ent), out))
		} else {
			return xaFpFinalize(alTail(names), rawtbl, out)
		}
	}
}

// Executes one full fixparam analysis sweep over all functions and top-level forms and finalizes proven flags.
func xaFpRunPass(names any, defs any, tops any, known any, mod any, raw0 any) any {
	r1 := xaFpScanDefuns(defs, known, mod, raw0)
	r2 := func() any { if ((tops == nil) || (xaO2BodyMentionsTblLoop(tops, r1) == nil)) { return r1 }; return xaFpScanLoop(xaPushExprsWith(nil, nil, tops), "", nil, mod, r1) }()
	return xaFpFinalize(names, r2, nil)
}

// Up-to-3-pass inter-procedural fixnum-parameter inference reusing precomputed `mres-tbl` entries.
func xaInferFixparamsWith(mod any, mresTbl any) any {
	exps := xaCmodXcmexports(mod)
	hasexps := ((exps == nil) == nil)
	expset := xaFpBuildExpSet(exps, nil)
	names := xaCmodXcmfunord(mod)
	raw0 := xaFpSeedLocals(names, mod, hasexps, expset, nil)
	if (raw0 == nil) {
		return mod
	} else {
		tops := xaCmodXcmtops(mod)
		defs := xaFpPrepareDefunsWith(names, xaCmodXcmfuns(mod), raw0, mresTbl, nil)
		fix1 := xaFpRunPass(names, defs, tops, nil, mod, raw0)
		fix2 := func() any { if (fix1 == nil) { return nil }; return xaFpRunPass(names, defs, tops, fix1, mod, raw0) }()
		fix3 := func() any { if alEqual(fix1, fix2) { return fix2 }; return xaFpRunPass(names, defs, tops, fix2, mod, raw0) }()
		v := alTail(alTail(alTail(mod)))
		return xaCmodWithV(mod, alPut(v, 17, fix3))
	}
}

// Up-to-3-pass inter-procedural fixnum-parameter inference populating `xcmfixparams` (slot 17) to skip
// fixnum tag checks.
func xaInferFixparams(mod any) any {
	return xaInferFixparamsWith(mod, nil)
}

