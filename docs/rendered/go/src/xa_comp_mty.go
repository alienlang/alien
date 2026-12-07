// [Alien pure view (go) | 87 fns, 0 structs | 0 effectful]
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

// Marker spec heads the checker types itself.
func xaMtySpecP(q any) any {
	return alAnd(
		pairp(q),
		func() any {
			return alAnd(
				symbolp(alHead(q)),
				func() any {
					return alAnd(
						(!(alHead(q) == nil)),
						func() any {
							return xaStrIn(
								alStr(alHead(q)),
								"__xa_many",
								"__xa_mty",
								"__xa_msrc",
								"__xa_mexh",
								"__xa_nn",
								"__xa_mdflt",
								"__xa_mfld",
								"__xa_mchk",
							)
						},
					)
				},
			)
		},
	)
}

// Spec of a Wave-T18 marker `(__xa_uniq nil e nil (quote spec))` given its argument list, else nil.
func xaMtyMarkerSpec(args any) any {
	if (pairp(args) &&
		(alHead(args) == nil) &&
		pairp(alTail(args)) &&
		pairp(alTail(alTail(args))) &&
		(nth(2, args) == nil) &&
		pairp(alTail(alTail(alTail(args)))) &&
		(alTail(alTail(alTail(alTail(args)))) == nil)) {
		q := nth(3, args)
		if (pairp(q) &&
			alEqual(alHead(q), alSym("quote")) &&
			pairp(alTail(q)) &&
			alTruthy(xaMtySpecP(nth(1, q)))) {
			return nth(1, q)
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// True for a marker whose wrapped code the legacy mono pass types as written (a typed match chain or a field
// default); the other markers wrap compiler reads the legacy pass leaves unknown.
func xaMtyLegacyInnerP(args any) any {
	spec := xaMtyMarkerSpec(args)
	return alAnd(
		pairp(spec),
		func() any {
			return xaStrIn(alStr(alHead(spec)), "__xa_mexh", "__xa_mdflt")
		},
	)
}

// Explicit-stack flattening of a type into its members: `or` and `?` are spread, `?` adds `"nil"`; `any` is nil.
func xaMtyMembersLoop(stk any, subst any, acc any) any {
	if (stk == nil) {
		return reverse(acc)
	} else {
		d := xaGtypDeref(alHead(stk), subst)
		rem := alTail(stk)
		if (pairp(d) && alEqual(alHead(d), "?")) {
			return xaMtyMembersLoop(alCons(nth(1, d), alCons("nil", rem)), subst, acc)
		} else if (pairp(d) && alEqual(alHead(d), "or") && pairp(nth(1, d))) {
			return xaMtyMembersLoop(xaAppendFast(nth(1, d), rem), subst, acc)
		} else if alTruthy(xaGtypOrMemberP(d, acc)) {
			return xaMtyMembersLoop(rem, subst, acc)
		} else {
			return xaMtyMembersLoop(rem, subst, alCons(d, acc))
		}
	}
}

// Members of type `t0`.
func xaMtyMembers(t0 any, subst any) any {
	return xaMtyMembersLoop([]any{t0}, subst, nil)
}

// Nominal (struct or ADT) name a member denotes, else nil.
func xaMtyNom(m any) any {
	if (stringp(m) && alTruthy(xaTypIsStructP(m))) {
		return alSub(m, 7, alLen(m))
	} else if (pairp(m) &&
		alEqual(alHead(m), "g") &&
		stringp(nth(1, m)) &&
		(xaGtrecNameP(nth(1, m)) == nil) &&
		(xaStrIn(nth(1, m), "vec", "list", "pvec", "map", "pair", "tuple", "pid", "future") == nil)) {
		return nth(1, m)
	} else {
		return nil
	}
}

// Variant classes `"D:<variant>"` of an ADT's raw variant list.
func xaMtyVarClasses(rawvars any, acc any) any {
	if (rawvars == nil) {
		return reverse(acc)
	} else {
		v := alHead(rawvars)
		return xaMtyVarClasses(
			alTail(rawvars),
			alCons(alCat("D:", stringDowncase(alStr(func() any { if pairp(v) { return alHead(v) }; return v }()))), acc),
		)
	}
}

// Classes of a nominal: one per variant for an ADT, `"S"` for a struct.
func xaMtyNomClasses(nm any, st0 any) any {
	tm := xaSbGetVal(alCat(" ?typmeta:", nm), st0)
	if (pairp(tm) && alTruthy(nth(3, tm))) {
		return xaMtyVarClasses(nth(2, tm), nil)
	} else {
		return []any{"S"}
	}
}

// Classes a base-type string occupies.
func xaMtyBaseClasses(m any, st0 any) any {
	if alTruthy(xaNtCodeP(m)) {
		return xaMtyNtClasses(xaNtCodeName(m), st0)
	} else if alTruthy(xaStrIn(m, "i64", "fixnum")) {
		return []any{"FIX"}
	} else if alTruthy(xaStrIn(m, "int", "integer")) {
		return []any{"FIX", "BIG"}
	} else if alTruthy(xaStrIn(m, "num", "number")) {
		return []any{"FIX", "BIG", "F64"}
	} else if alEqual(m, "f64") {
		return []any{"F64"}
	} else if alEqual(m, "str") {
		return []any{"STR"}
	} else if alEqual(m, "sym") {
		return []any{"SYM", "T"}
	} else if alTruthy(xaSymLitP(m)) {
		return []any{alCat("SYM:", xaSymLitName(m))}
	} else if alEqual(m, "bool") {
		return []any{"T", "NIL"}
	} else if alEqual(m, "nil") {
		return []any{"NIL"}
	} else if alEqual(m, "list") {
		return []any{"NIL", "PAIR"}
	} else if alEqual(m, "pair") {
		return []any{"PAIR"}
	} else if alTruthy(xaStrIn(m, "vec", "tuple")) {
		return []any{"VEC"}
	} else if alEqual(m, "pvec") {
		return []any{"PVEC"}
	} else if alEqual(m, "map") {
		return []any{"MAP"}
	} else if alTruthy(xaTypIsStructP(m)) {
		return xaMtyNomClasses(alSub(m, 7, alLen(m)), st0)
	} else {
		return []any{alCat("K:", m)}
	}
}

// Classes of a newtype member: those of its erased base (a newtype has no runtime identity of its own).
func xaMtyNtClasses(n any, st0 any) any {
	c := xaNteNameCode(n, st0)
	if alEqual(c, 0) {
		return []any{"ANY"}
	} else if alEqual(c, 1) {
		return xaMtyBaseClasses("i64", st0)
	} else if stringp(c) {
		return xaMtyBaseClasses(c, st0)
	} else {
		return []any{"ANY"}
	}
}

// Whether newtype pattern member `n` may accept class `cls`: exactly when its erased base's test does.
func xaMtyNtMayP(n any, m any, cls any, cx any) any {
	c := xaNteNameCode(n, nth(1, cx))
	if alEqual(c, 0) {
		return true
	} else if alEqual(c, 1) {
		return xaMtyStrMayP("i64", m, cls, cx)
	} else if stringp(c) {
		return xaMtyStrMayP(c, m, cls, cx)
	} else {
		return true
	}
}

// Runtime classes of one member; unknown and parametric members are `"ANY"`.
func xaMtyClasses(m any, st0 any) any {
	if (m == nil) {
		return []any{"ANY"}
	} else if stringp(m) {
		return xaMtyBaseClasses(m, st0)
	} else if (pairp(m) && alEqual(alHead(m), "g")) {
		nm := nth(1, m)
		if (!(xaNtRep(nm, st0) == nil)) {
			return xaMtyNtClasses(nm, st0)
		} else if alTruthy(xaGtrecNameP(nm)) {
			return []any{"R"}
		} else if alEqual(nm, "list") {
			return []any{"NIL", "PAIR"}
		} else if alEqual(nm, "pair") {
			return []any{"PAIR"}
		} else if alTruthy(xaStrIn(nm, "vec", "tuple")) {
			return []any{"VEC"}
		} else if alEqual(nm, "pvec") {
			return []any{"PVEC"}
		} else if alEqual(nm, "map") {
			return []any{"MAP"}
		} else if alTruthy(xaStrIn(nm, "pid", "future")) {
			return []any{alCat("K:", nm)}
		} else {
			return xaMtyNomClasses(nm, st0)
		}
	} else if (pairp(m) && alEqual(alHead(m), "h")) {
		if alEqual(nth(1, m), "vec") {
			return []any{"VEC"}
		} else {
			return []any{"NIL", "PAIR"}
		}
	} else if (pairp(m) && alEqual(alHead(m), "fn")) {
		return []any{"K:fn"}
	} else {
		return []any{"ANY"}
	}
}

// Atoms `(index . class)` of members `ms`.
func xaMtyAtoms(ms any, i any, st0 any, acc any) any {
	if (ms == nil) {
		return reverse(acc)
	} else {
		return xaMtyAtoms(alTail(ms), (i + 1), st0, xaMtyAtomsOf(xaMtyClasses(alHead(ms), st0), i, acc))
	}
}

// Prepends one member's atoms.
func xaMtyAtomsOf(cs any, i any, acc any) any {
	if (cs == nil) {
		return acc
	} else {
		return xaMtyAtomsOf(alTail(cs), i, alCons(alCons(i, alHead(cs)), acc))
	}
}

// True when an atom list holds an `"ANY"` atom.
func xaMtyHasAnyP(atoms any) any {
	if (atoms == nil) {
		return nil
	} else if alEqual(alTail(alHead(atoms)), "ANY") {
		return true
	} else {
		return xaMtyHasAnyP(alTail(atoms))
	}
}

// True when string `s` starts with `pfx`.
func xaMtyPfxP(s any, pfx any) any {
	return alAnd(
		stringp(s),
		func() any {
			return alAnd((alLen(s) >= alLen(pfx)), func() any { return stringEqAt(s, 0, pfx) })
		},
	)
}

// Evaluates a raw pattern type into `(term . refined-p)`; the expander wraps types naming a refined alias in
// `(__xa_refined T)` because refinement aliases are erased to their base before this point.
func xaMtyTyTerm(rawt any, cx any) any {
	if alEqual(xaMpatHn(rawt), "__xa_refined") {
		return alCons(xaGtypRawEval(nth(1, rawt), nth(2, cx), nth(1, cx), nil), true)
	} else {
		return alCons(xaGtypRawEval(rawt, nth(2, cx), nth(1, cx), nil), nil)
	}
}

// True when member `m` is statically a subtype of `tm`. `any` is never a subtype of a narrower type, and neither is a
// member with an `any` hole (`(vec any)`, `(fn (any) i64)`) unless it equals `tm`: gradual unification would accept
// it, but the runtime test checks no element, so the pattern would launder `any` into the narrower type.
func xaMtySubP(m any, tm any, cx any) any {
	if (tm == nil) {
		return true
	} else if (m == nil) {
		return nil
	} else if alEqual(m, tm) {
		return true
	} else if alTruthy(xaMtyHolesP([]any{m}, nth(0, cx), 0)) {
		return nil
	} else {
		return (!(alHead(xaGtypUnifyOne(m, tm, nth(3, cx))) == nil))
	}
}

// True when a type term holds an `any` (nil) or unresolved variable slot below its top level, or is a bare container
// (`vec`, `list`, `map`, `fn`, ...) whose elements are unknown.
func xaMtyHolesP(stk any, subst any, n any) any {
	if ((stk == nil) || (n > 4096)) {
		return nil
	} else {
		d := xaGtypDeref(alHead(stk), subst)
		rem := alTail(stk)
		if (pairp(d) &&
			alTruthy(xaStrIn(alHead(d), "g", "h")) &&
			pairp(alTail(d)) &&
			pairp(alTail(alTail(d)))) {
			if alTruthy(xaMpatMemberEqualP(nil, nth(2, d))) {
				return true
			} else {
				return xaMtyHolesP(xaAppendFast(nth(2, d), rem), subst, (n + 1))
			}
		} else if (pairp(d) && alEqual(alHead(d), "fn")) {
			if (alTruthy(xaMpatMemberEqualP(nil, nth(1, d))) || (nth(2, d) == nil)) {
				return true
			} else {
				return xaMtyHolesP(alCons(nth(2, d), xaAppendFast(nth(1, d), rem)), subst, (n + 1))
			}
		} else if (pairp(d) && alTruthy(xaStrIn(alHead(d), "?", "or"))) {
			return xaMtyHolesP(xaAppendFast(xaMtyMembers(d, subst), rem), subst, (n + 1))
		} else if (pairp(d) && alEqual(alHead(d), "uv")) {
			return true
		} else if (stringp(d) &&
			alTruthy(xaStrIn(d, "vec", "list", "map", "pvec", "pair", "tuple", "fn", "pid", "future"))) {
			return true
		} else {
			return xaMtyHolesP(rem, subst, (n + 1))
		}
	}
}

// True when a type carries an effect claim of either polarity (what a runtime test cannot check).
func xaMtyClaimP(t0 any, subst any) any {
	return alOr(
		xaGtypEffClaimPolP([]any{alCons(t0, true)}, subst, 0),
		func() any {
			return xaGtypEffClaimPolP([]any{alCons(t0, nil)}, subst, 0)
		},
	)
}

// Explicit-stack exactness: passing the emitted test implies membership. Scalars, strict `bool`, singletons,
// `any`, bare containers and monomorphic nominals are exact; records are exact when closed or anonymously open
// with exact fields; parameterized types and row-variable records are not.
func xaMtyExactLoop(stk any, cx any) any {
	if (stk == nil) {
		return true
	} else {
		d := xaGtypDeref(alHead(stk), nth(0, cx))
		rem := alTail(stk)
		if (d == nil) {
			return xaMtyExactLoop(rem, cx)
		} else if (pairp(d) && (alEqual(alHead(d), "?") || alEqual(alHead(d), "or"))) {
			return xaMtyExactLoop(xaAppendFast(xaMtyMembers(d, nth(0, cx)), rem), cx)
		} else if alTruthy(xaNtCodeP(d)) {
			return nil
		} else if (pairp(d) && alEqual(alHead(d), "g") && (!(xaNtRep(nth(1, d), nth(1, cx)) == nil))) {
			return nil
		} else if stringp(d) {
			if alTruthy(xaTypIsStructP(d)) {
				tm := xaSbGetVal(alCat(" ?typmeta:", alSub(d, 7, alLen(d))), nth(1, cx))
				if ((tm == nil) || alEqual(nth(0, tm), 0)) {
					return xaMtyExactLoop(rem, cx)
				} else {
					return nil
				}
			} else {
				return xaMtyExactLoop(rem, cx)
			}
		} else if (pairp(d) && alEqual(alHead(d), "g") && alTruthy(xaGtrecNameP(nth(1, d)))) {
			fv := xaGtrecFlat(d, nth(0, cx))
			if (xaGtrecFRow(fv) == nil) {
				return xaMtyExactLoop(xaMtyFieldTypes(xaGtrecFFields(fv), rem), cx)
			} else {
				return nil
			}
		} else {
			return nil
		}
	}
}

// Pushes the types of record fields onto a worklist.
func xaMtyFieldTypes(fs any, rem any) any {
	if (fs == nil) {
		return rem
	} else {
		return xaMtyFieldTypes(alTail(fs), alCons(nth(2, alHead(fs)), rem))
	}
}

// Exactness of a pattern type term (claims make any type inexact).
func xaMtyExactP(tm any, refined any, cx any) any {
	return alAnd(
		(refined == nil),
		func() any {
			return alAnd((xaMtyClaimP(tm, nth(0, cx)) == nil), func() any { return xaMtyExactLoop([]any{tm}, cx) })
		},
	)
}

// Classes the plain-vector predicate `vecp` passes.
func xaMtyVecpClsP(cls any) any {
	return alOr(
		alEqual(cls, "VEC"),
		func() any {
			return alOr(
				alEqual(cls, "S"),
				func() any {
					return alOr(alEqual(cls, "PVEC"), func() any { return xaMtyPfxP(cls, "D:") })
				},
			)
		},
	)
}

// True when a vector member's slot 0 may hold a nominal header (a struct's tag symbol or an ADT's integer tag), so a
// forged nominal value may hide in it.
func xaMtyVecSymP(m any, subst any) any {
	if stringp(m) {
		return true
	} else if (pairp(m) && alEqual(alHead(m), "g") && pairp(nth(2, m))) {
		e := xaGtypDeref(alHead(nth(2, m)), subst)
		return alOr(
			(e == nil),
			func() any {
				return alOr(
					xaStrIn(e, "sym", "i64", "fixnum", "int", "integer", "num", "number"),
					func() any {
						return alOr(
							xaSymLitP(e),
							func() any {
								return alAnd(pairp(e), func() any { return xaStrIn(alHead(e), "or", "?", "tp", "uv") })
							},
						)
					},
				)
			},
		)
	} else {
		return true
	}
}

// Nominal predicate inclusion: the nominal's own atoms, plus symbol-admitting plain vectors (forgeries).
func xaMtyNomMayP(nm any, m any, cls any, cx any) any {
	return alOr(
		alAnd(alEqual(cls, "VEC"), func() any { return xaMtyVecSymP(m, nth(0, cx)) }),
		func() any {
			return alAnd(
				alEqual(xaMtyNom(m), nm),
				func() any {
					return alOr(alEqual(cls, "S"), func() any { return xaMtyPfxP(cls, "D:") })
				},
			)
		},
	)
}

// Predicate inclusion for a base-type string member `tm` of a pattern type.
func xaMtyStrMayP(tm any, m any, cls any, cx any) any {
	if alTruthy(xaNtCodeP(tm)) {
		return xaMtyNtMayP(xaNtCodeName(tm), m, cls, cx)
	} else if alTruthy(xaStrIn(tm, "i64", "fixnum")) {
		return alEqual(cls, "FIX")
	} else if alTruthy(xaStrIn(tm, "int", "integer")) {
		return xaStrIn(cls, "FIX", "BIG")
	} else if alTruthy(xaStrIn(tm, "num", "number")) {
		return xaStrIn(cls, "FIX", "BIG", "F64")
	} else if alEqual(tm, "f64") {
		return alEqual(cls, "F64")
	} else if alEqual(tm, "str") {
		return alEqual(cls, "STR")
	} else if alEqual(tm, "sym") {
		return alOr(
			alEqual(cls, "SYM"),
			func() any {
				return alOr(alEqual(cls, "T"), func() any { return xaMtyPfxP(cls, "SYM:") })
			},
		)
	} else if alTruthy(xaSymLitP(tm)) {
		return (alEqual(cls, "SYM") || alEqual(cls, alCat("SYM:", xaSymLitName(tm))))
	} else if alEqual(tm, "bool") {
		return xaStrIn(cls, "T", "NIL")
	} else if alEqual(tm, "nil") {
		return alEqual(cls, "NIL")
	} else if alEqual(tm, "list") {
		return xaStrIn(cls, "NIL", "PAIR")
	} else if alEqual(tm, "pair") {
		return alEqual(cls, "PAIR")
	} else if alTruthy(xaStrIn(tm, "vec", "tuple")) {
		return xaMtyVecpClsP(cls)
	} else if alEqual(tm, "pvec") {
		return alEqual(cls, "PVEC")
	} else if alEqual(tm, "map") {
		return xaStrIn(cls, "MAP", "R")
	} else if alTruthy(xaTypIsStructP(tm)) {
		return xaMtyNomMayP(alSub(tm, 7, alLen(tm)), m, cls, cx)
	} else {
		return alEqual(cls, alCat("K:", tm))
	}
}

// True when a record type member `tm` and a record member `m` are provably disjoint: a closed side lacks a key the
// other requires, or a shared key carries two different singleton symbol types.
func xaMtyRecsDisjointP(tm any, m any, cx any) any {
	a := xaGtrecFlat(tm, nth(0, cx))
	b := xaGtrecFlat(m, nth(0, cx))
	return alOr(
		xaMtyLacksReqP(xaGtrecFFields(a), b),
		func() any {
			return alOr(
				xaMtyLacksReqP(xaGtrecFFields(b), a),
				func() any {
					return xaMtySingClashP(xaGtrecFFields(a), xaGtrecFFields(b), nth(0, cx))
				},
			)
		},
	)
}

// True when closed record view `fv` lacks a key that field list `fs` requires.
func xaMtyLacksReqP(fs any, fv any) any {
	if alTruthy(xaGtrecFOpen(fv)) {
		return nil
	} else if (fs == nil) {
		return nil
	} else if (alTruthy(nth(1, alHead(fs))) && (xaGtrecField(xaGtrecFFields(fv), alHead(alHead(fs))) == nil)) {
		return true
	} else {
		return xaMtyLacksReqP(alTail(fs), fv)
	}
}

// True when some key of `as` and `bs` has two different singleton symbol types.
func xaMtySingClashP(as any, bs any, subst any) any {
	if (as == nil) {
		return nil
	} else {
		f := alHead(as)
		g := xaGtrecField(bs, alHead(f))
		x := xaGtypDeref(nth(2, f), subst)
		y := func() any { if (g == nil) { return nil }; return xaGtypDeref(nth(2, g), subst) }()
		if (alTruthy(xaSymLitP(x)) && alTruthy(xaSymLitP(y)) && (!(alEqual(x, y)))) {
			return true
		} else {
			return xaMtySingClashP(alTail(as), bs, subst)
		}
	}
}

// Predicate inclusion for one member `tm` of a pattern type against atom `(m . cls)`.
func xaMtyTmMayP(tm any, m any, cls any, cx any) any {
	if alTruthy(xaTrdynMtyOpaqueP(tm, m)) {
		return xaMtyErr(cx, alCat("dyn values are opaque; call a trait method of ", xaTrdynMtyTrait(m)))
	} else if (tm == nil) {
		return true
	} else if alEqual(cls, "ANY") {
		return true
	} else if stringp(tm) {
		return xaMtyStrMayP(tm, m, cls, cx)
	} else if (pairp(tm) && alEqual(alHead(tm), "g")) {
		nm := nth(1, tm)
		if alTruthy(xaGtrecNameP(nm)) {
			return (alEqual(cls, "MAP") || (alEqual(cls, "R") && (xaMtyRecsDisjointP(tm, m, cx) == nil)))
		} else if alEqual(nm, "list") {
			return xaStrIn(cls, "NIL", "PAIR")
		} else if alEqual(nm, "pair") {
			return alEqual(cls, "PAIR")
		} else if alTruthy(xaStrIn(nm, "vec", "tuple")) {
			return xaMtyVecpClsP(cls)
		} else if alEqual(nm, "pvec") {
			return alEqual(cls, "PVEC")
		} else if alEqual(nm, "map") {
			return xaStrIn(cls, "MAP", "R")
		} else if alTruthy(xaStrIn(nm, "pid", "future")) {
			return alEqual(cls, alCat("K:", nm))
		} else if (!(xaNtRep(nm, nth(1, cx)) == nil)) {
			return xaMtyNtMayP(nm, m, cls, cx)
		} else {
			return xaMtyNomMayP(nm, m, cls, cx)
		}
	} else if (pairp(tm) && alEqual(alHead(tm), "fn")) {
		return alEqual(cls, "K:fn")
	} else {
		return true
	}
}

// True when every value of atom `(m . cls)` passes member `tm`'s test and is a value of `tm` (`ex`: the whole
// pattern type is exact).
func xaMtyTmCoversP(tm any, m any, cls any, ex any, cx any) any {
	if (tm == nil) {
		return true
	} else if alEqual(cls, "ANY") {
		return nil
	} else if (xaMtyTmMayP(tm, m, cls, cx) == nil) {
		return nil
	} else if alEqual(cls, "R") {
		return xaMtySubP(m, tm, cx)
	} else if (alEqual(cls, "VEC") && (!(xaMtyNom(tm) == nil))) {
		return nil
	} else if (alEqual(cls, "MAP") &&
		pairp(tm) &&
		alEqual(alHead(tm), "g") &&
		alTruthy(xaGtrecNameP(nth(1, tm)))) {
		return nil
	} else {
		return alOr(ex, func() any { return xaMtySubP(m, tm, cx) })
	}
}

// True when some member of `tms` satisfies `xa-mty-tm-may-p`.
func xaMtyTmsMayP(tms any, m any, cls any, cx any) any {
	if (tms == nil) {
		return nil
	} else if alTruthy(xaMtyTmMayP(alHead(tms), m, cls, cx)) {
		return true
	} else {
		return xaMtyTmsMayP(alTail(tms), m, cls, cx)
	}
}

// True when some member of `tms` covers the atom.
func xaMtyTmsCoversP(tms any, m any, cls any, ex any, cx any) any {
	if (tms == nil) {
		return nil
	} else if alTruthy(xaMtyTmCoversP(alHead(tms), m, cls, ex, cx)) {
		return true
	} else {
		return xaMtyTmsCoversP(alTail(tms), m, cls, ex, cx)
	}
}

// `(members . exact-p)` of a raw pattern type.
func xaMtyTyInfo(rawt any, cx any) any {
	tr := xaMtyTyTerm(rawt, cx)
	return alCons(xaMtyMembers(alHead(tr), nth(0, cx)), xaMtyExactP(alHead(tr), alTail(tr), cx))
}

// True when a record pattern summary (fields `fs`, closed flag) can never match record member `m`.
func xaMtyPatRecDisjointP(closed any, fs any, m any, cx any) any {
	fv := xaGtrecFlat(m, nth(0, cx))
	return alOr(
		alAnd(closed, func() any { return xaMtyOmitsReqP(xaGtrecFFields(fv), fs) }),
		func() any {
			return xaMtyPatKeyClashP(fs, fv, cx)
		},
	)
}

// True when a closed pattern's field summaries `fs` omit a required key of record fields `rfs`.
func xaMtyOmitsReqP(rfs any, fs any) any {
	if (rfs == nil) {
		return nil
	} else if (alTruthy(nth(1, alHead(rfs))) && (assoc(alHead(alHead(rfs)), fs) == nil)) {
		return true
	} else {
		return xaMtyOmitsReqP(alTail(rfs), fs)
	}
}

// True when a required pattern key is missing from a closed record, or a singleton literal sub-pattern meets a
// different singleton field type.
func xaMtyPatKeyClashP(fs any, fv any, cx any) any {
	if (fs == nil) {
		return nil
	} else {
		pf := alHead(fs)
		rf := xaGtrecField(xaGtrecFFields(fv), alHead(pf))
		sub := nth(2, pf)
		ft := func() any { if (rf == nil) { return nil }; return xaGtypDeref(nth(2, rf), nth(0, cx)) }()
		if ((rf == nil) && (xaGtrecFOpen(fv) == nil) && alEqual(nth(1, pf), "req")) {
			return true
		} else if (alEqual(alHead(sub), "sym") &&
			alTruthy(xaSymLitP(ft)) &&
			(!(alEqual(ft, alCat("sym:", nth(1, sub)))))) {
			return true
		} else {
			return xaMtyPatKeyClashP(alTail(fs), fv, cx)
		}
	}
}

// Raises a checker diagnostic in the current function.
func xaMtyErr(cx any, msg any) any {
	panic(alCat("Type error in ", alCat(nth(4, cx), alCat(": ", msg))))
}

// Display of a raw pattern type (a refined alias shows its own name).
func xaMtyRawDisp(rawt any) any {
	if (alEqual(xaMpatHn(rawt), "__xa_refined") &&
		pairp(alTail(alTail(rawt))) &&
		stringp(nth(2, rawt))) {
		return nth(2, rawt)
	} else {
		return formatSexp(rawt)
	}
}

// Display of a checker type term.
func xaMtyFmt(t0 any, cx any) any {
	if (t0 == nil) {
		return "any"
	} else {
		return xaGtypFmtEval(t0, nth(0, cx), nil)
	}
}

// Predicate inclusion for a literal pattern of kind `k`.
func xaMtyLitMayP(k any, cls any) any {
	if alEqual(k, "str") {
		return alEqual(cls, "STR")
	} else if alEqual(k, "fix") {
		return alEqual(cls, "FIX")
	} else if alEqual(k, "big") {
		return alEqual(cls, "BIG")
	} else if alEqual(k, "f64") {
		return alEqual(cls, "F64")
	} else if alEqual(k, "vec") {
		return xaMtyVecpClsP(cls)
	} else {
		return true
	}
}

// True when some summary of `ss` may match the atom.
func xaMtySumsMayP(ss any, m any, cls any, cx any) any {
	if (ss == nil) {
		return nil
	} else if alTruthy(xaMtySumMayP(alHead(ss), m, cls, cx)) {
		return true
	} else {
		return xaMtySumsMayP(alTail(ss), m, cls, cx)
	}
}

// True when a value of atom `(m . cls)` may match an arm with summary `s`.
func xaMtySumMayP(s any, m any, cls any, cx any) any {
	k := alHead(s)
	if alEqual(k, "or") {
		return xaMtySumsMayP(nth(1, s), m, cls, cx)
	} else if alEqual(k, "w") {
		return true
	} else if alEqual(cls, "ANY") {
		return true
	} else if alEqual(k, "nil") {
		return alEqual(cls, "NIL")
	} else if alEqual(k, "t") {
		return alEqual(cls, "T")
	} else if alEqual(k, "sym") {
		return (alEqual(cls, "SYM") || alEqual(cls, alCat("SYM:", nth(1, s))))
	} else if alEqual(k, "lit") {
		return xaMtyLitMayP(nth(1, s), cls)
	} else if alEqual(k, "pair") {
		return alEqual(cls, "PAIR")
	} else if alEqual(k, "vec") {
		return xaMtyVecpClsP(cls)
	} else if alEqual(k, "ty") {
		return xaMtyTmsMayP(alHead(xaMtyTyInfo(nth(1, s), cx)), m, cls, cx)
	} else if alEqual(k, "rec") {
		return (alEqual(cls, "MAP") ||
			(alEqual(cls, "R") && (xaMtyPatRecDisjointP(nth(1, s), nth(2, s), m, cx) == nil)))
	} else if alEqual(k, "var") {
		return alOr(
			alAnd(alEqual(cls, "VEC"), func() any { return xaMtyVecSymP(m, nth(0, cx)) }),
			func() any {
				return (alEqual(cls, alCat("D:", nth(2, s))) && alEqual(xaMtyNom(m), nth(1, s)))
			},
		)
	} else if alEqual(k, "struct") {
		return alOr(
			alAnd(alEqual(cls, "VEC"), func() any { return xaMtyVecSymP(m, nth(0, cx)) }),
			func() any {
				return (alEqual(cls, "S") && alEqual(xaMtyNom(m), nth(1, s)))
			},
		)
	} else {
		return true
	}
}

// True when some summary of `ss` covers the atom.
func xaMtySumsCoversP(ss any, m any, cls any, cx any) any {
	if (ss == nil) {
		return nil
	} else if alTruthy(xaMtySumCoversP(alHead(ss), m, cls, cx)) {
		return true
	} else {
		return xaMtySumsCoversP(alTail(ss), m, cls, cx)
	}
}

// True when every value of atom `(m . cls)` matches an (unguarded) arm with summary `s`.
func xaMtySumCoversP(s any, m any, cls any, cx any) any {
	k := alHead(s)
	if alEqual(k, "or") {
		return xaMtySumsCoversP(nth(1, s), m, cls, cx)
	} else if alEqual(k, "w") {
		return true
	} else if alEqual(k, "nil") {
		return alEqual(cls, "NIL")
	} else if alEqual(k, "t") {
		return alEqual(cls, "T")
	} else if alEqual(k, "sym") {
		return alEqual(cls, alCat("SYM:", nth(1, s)))
	} else if alEqual(k, "pair") {
		return alAnd(nth(1, s), func() any { return alEqual(cls, "PAIR") })
	} else if alEqual(k, "ty") {
		return alAnd(
			nth(2, s),
			func() any {
				return func() any {
					ti := xaMtyTyInfo(nth(1, s), cx)
					return xaMtyTmsCoversP(alHead(ti), m, cls, alTail(ti), cx)
				}()
			},
		)
	} else if alEqual(k, "rec") {
		return xaMtyRecCoversP(nth(1, s), nth(2, s), m, cls, cx)
	} else if alEqual(k, "var") {
		return alAnd(
			nth(3, s),
			func() any {
				return (alEqual(cls, alCat("D:", nth(2, s))) && alEqual(xaMtyNom(m), nth(1, s)))
			},
		)
	} else if alEqual(k, "struct") {
		return alAnd(nth(2, s), func() any { return (alEqual(cls, "S") && alEqual(xaMtyNom(m), nth(1, s))) })
	} else {
		return nil
	}
}

// True when a record field sub-pattern summary accepts every value of field type `ft`.
func xaMtySubOkP(sub any, ft any, cx any) any {
	d := xaGtypDeref(ft, nth(0, cx))
	if alEqual(alHead(sub), "w") {
		return true
	} else if alEqual(alHead(sub), "sym") {
		return alEqual(d, alCat("sym:", nth(1, sub)))
	} else if alEqual(alHead(sub), "nil") {
		return alEqual(d, "nil")
	} else if alEqual(alHead(sub), "rec") {
		return alAnd(
			xaGtrecTermP(d),
			func() any {
				return xaMtyRecCoversP(nth(1, sub), nth(2, sub), d, "R", cx)
			},
		)
	} else if alEqual(alHead(sub), "ty") {
		return alAnd(nth(2, sub), func() any { return xaMtyTyCoversAllP(nth(1, sub), d, cx) })
	} else {
		return nil
	}
}

// True when type pattern `rawt` covers every atom of type `d` (a nested type pattern on a record field).
func xaMtyTyCoversAllP(rawt any, d any, cx any) any {
	ti := xaMtyTyInfo(rawt, cx)
	ms := xaMtyMembers(d, nth(0, cx))
	return xaMtyCoversAtomsP(xaMtyAtoms(ms, 0, nth(1, cx), nil), ms, alHead(ti), alTail(ti), cx)
}

// True when every atom is covered by some member of `tms`.
func xaMtyCoversAtomsP(atoms any, ms any, tms any, ex any, cx any) any {
	if (atoms == nil) {
		return true
	} else if alTruthy(xaMtyTmsCoversP(tms, nth(alHead(alHead(atoms)), ms), alTail(alHead(atoms)), ex, cx)) {
		return xaMtyCoversAtomsP(alTail(atoms), ms, tms, ex, cx)
	} else {
		return nil
	}
}

// True when every pattern field summary matches every value of record view `fv`.
func xaMtyRecFieldsOkP(fs any, fv any, cx any) any {
	if (fs == nil) {
		return true
	} else {
		pf := alHead(fs)
		mode := nth(1, pf)
		rf := xaGtrecField(xaGtrecFFields(fv), alHead(pf))
		ok := func() any {
			if (rf == nil) {
				return (alEqual(mode, "dflt") ||
					(alEqual(mode, "opt") &&
						(alEqual(alHead(nth(2, pf)), "w") ||
							(alEqual(alHead(nth(2, pf)), "nil") && (xaGtrecFOpen(fv) == nil)))))
			} else if alTruthy(nth(1, rf)) {
				return xaMtySubOkP(nth(2, pf), nth(2, rf), cx)
			} else if alEqual(mode, "req") {
				return nil
			} else if alEqual(mode, "dflt") {
				return true
			} else {
				return (alEqual(alHead(nth(2, pf)), "w") && true)
			}
		}()
		return alAnd(ok, func() any { return xaMtyRecFieldsOkP(alTail(fs), fv, cx) })
	}
}

// True when every key of record fields `rfs` is listed in pattern fields `fs`.
func xaMtyAllListedP(rfs any, fs any) any {
	if (rfs == nil) {
		return true
	} else if (assoc(alHead(alHead(rfs)), fs) == nil) {
		return nil
	} else {
		return xaMtyAllListedP(alTail(rfs), fs)
	}
}

// Record pattern coverage: a closed pattern listing every key of a closed record, or an open pattern listing only
// keys the record declares, with irrefutable (or the field's singleton) sub-patterns; `(record &open)` covers maps.
func xaMtyRecCoversP(closed any, fs any, m any, cls any, cx any) any {
	if alEqual(cls, "MAP") {
		return ((!alTruthy(closed)) && (fs == nil))
	} else if alEqual(cls, "R") {
		fv := xaGtrecFlat(m, nth(0, cx))
		return alAnd(
			alOr(
				(!alTruthy(closed)),
				func() any {
					return alAnd((xaGtrecFOpen(fv) == nil), func() any { return xaMtyAllListedP(xaGtrecFFields(fv), fs) })
				},
			),
			func() any {
				return xaMtyRecFieldsOkP(fs, fv, cx)
			},
		)
	} else {
		return nil
	}
}

// Atoms of `atoms` not covered by any summary of `sums`.
func xaMtyUncovered(atoms any, sums any, ms any, cx any, acc any) any {
	if (atoms == nil) {
		return reverse(acc)
	} else {
		a := alHead(atoms)
		return xaMtyUncovered(
			alTail(atoms),
			sums,
			ms,
			cx,
			func() any { if alTruthy(xaMtySumsCoversP(sums, nth(alHead(a), ms), alTail(a), cx)) { return acc }; return alCons(a, acc) }(),
		)
	}
}

// True when summary `s` may match some atom of `atoms`.
func xaMtyAnyMayP(s any, atoms any, ms any, cx any) any {
	if (atoms == nil) {
		return nil
	} else if alTruthy(xaMtySumMayP(s, nth(alHead(alHead(atoms)), ms), alTail(alHead(atoms)), cx)) {
		return true
	} else {
		return xaMtyAnyMayP(s, alTail(atoms), ms, cx)
	}
}

// Display of an atom for the exhaustiveness diagnostic.
func xaMtyAtomDisp(a any, ms any, cx any) any {
	cls := alTail(a)
	m := nth(alHead(a), ms)
	if alEqual(cls, "FIX") {
		return "i64"
	} else if alEqual(cls, "BIG") {
		return "int outside i64"
	} else if alEqual(cls, "F64") {
		return "f64"
	} else if alEqual(cls, "STR") {
		return "str"
	} else if alEqual(cls, "SYM") {
		return "sym"
	} else if alEqual(cls, "T") {
		return "t"
	} else if alEqual(cls, "NIL") {
		return "nil"
	} else if alEqual(cls, "PAIR") {
		return "non-empty list"
	} else if alTruthy(xaMtyPfxP(cls, "SYM:")) {
		return alCat("'", alSub(cls, 4, alLen(cls)))
	} else if alTruthy(xaMtyPfxP(cls, "D:")) {
		return alCat("variant ", alCat(alSub(cls, 2, alLen(cls)), alCat(" of ", xaMtyFmt(m, cx))))
	} else {
		return xaMtyFmt(m, cx)
	}
}

// Admissibility (rule 2) of a top-level type pattern against the residual atoms.
func xaMtyChkAdmissible(s any, res any, ms any, st any, cx any) any {
	tr := xaMtyTyTerm(nth(1, s), cx)
	tms := xaMtyMembers(alHead(tr), nth(0, cx))
	ex := xaMtyExactP(alHead(tr), alTail(tr), cx)
	return xaMtyAdmLoop(res, tms, alHead(tr), ex, nth(1, s), ms, st, cx)
}

// Walks the residual atoms for `xa-mty-chk-admissible`.
func xaMtyAdmLoop(res any, tms any, term any, ex any, rawt any, ms any, st any, cx any) any {
	if (res == nil) {
		return true
	} else {
		a := alHead(res)
		m := nth(alHead(a), ms)
		cls := alTail(a)
		if (alTruthy(xaMtyTmsMayP(tms, m, cls, cx)) &&
			(ex == nil) &&
			(alEqual(cls, "ANY") || (xaMtySubP(m, term, cx) == nil))) {
			return xaMtyErr(
				cx,
				alCat("type pattern ", alCat(xaMtyRawDisp(rawt), alCat(" cannot be decided against ", alCat(xaMtyFmt(st, cx), alCat(": ", alCat(xaMtyFmt(m, cx), alCat(" passes the same runtime test (match ", alCat(xaMtyFmt(m, cx), " first or test the elements)")))))))),
			)
		} else {
			return xaMtyAdmLoop(alTail(res), tms, term, ex, rawt, ms, st, cx)
		}
	}
}

// Record members of `ms`.
func xaMtyRecMembers(ms any, acc any) any {
	if (ms == nil) {
		return reverse(acc)
	} else if (pairp(alHead(ms)) &&
		alEqual(alHead(alHead(ms)), "g") &&
		alTruthy(xaGtrecNameP(nth(1, alHead(ms))))) {
		return xaMtyRecMembers(alTail(ms), alCons(alHead(ms), acc))
	} else {
		return xaMtyRecMembers(alTail(ms), acc)
	}
}

// Record pattern rules (rule 5) against a scrutinee with exactly one record member `r`: unknown keys and
// `:opt` on a required key.
func xaMtyChkRecSingle(fs any, r any, cx any) any {
	if (fs == nil) {
		return true
	} else {
		pf := alHead(fs)
		fv := xaGtrecFlat(r, nth(0, cx))
		rf := xaGtrecField(xaGtrecFFields(fv), alHead(pf))
		if ((rf == nil) && (xaGtrecFOpen(fv) == nil)) {
			return xaMtyErr(
				cx,
				alCat("record pattern key ", alCat(alHead(pf), alCat(" is not a key of ", xaMtyFmt(r, cx)))),
			)
		} else if ((!(rf == nil)) && alTruthy(nth(1, rf)) && (!(alEqual(nth(1, pf), "req")))) {
			return xaMtyErr(
				cx,
				alCat("key ", alCat(alHead(pf), alCat(" is required in ", alCat(xaMtyFmt(r, cx), "; drop :opt")))),
			)
		} else {
			return xaMtyChkRecSingle(alTail(fs), r, cx)
		}
	}
}

// Rule 5 for a top-level record arm `i`.
func xaMtyChkRecArm(s any, pat any, i any, atoms any, ms any, st any, cx any) any {
	rms := xaMtyRecMembers(ms, nil)
	if (pairp(rms) &&
		(alTail(rms) == nil) &&
		(xaMtyHasAnyP(atoms) == nil) &&
		alEqual(xaListLen(ms), 1)) {
		return xaMtyChkRecSingle(nth(2, s), alHead(rms), cx)
	} else if (pairp(rms) && (alTail(rms) == nil)) {
		return xaMtyChkRecOptOnly(nth(2, s), alHead(rms), cx)
	} else {
		return true
	}
}

// `:opt` on a key the single record member requires.
func xaMtyChkRecOptOnly(fs any, r any, cx any) any {
	if (fs == nil) {
		return true
	} else {
		pf := alHead(fs)
		rf := xaGtrecField(xaGtrecFFields(xaGtrecFlat(r, nth(0, cx))), alHead(pf))
		if ((!(rf == nil)) && alTruthy(nth(1, rf)) && (!(alEqual(nth(1, pf), "req")))) {
			return xaMtyErr(
				cx,
				alCat("key ", alCat(alHead(pf), alCat(" is required in ", alCat(xaMtyFmt(r, cx), "; drop :opt")))),
			)
		} else {
			return xaMtyChkRecOptOnly(alTail(fs), r, cx)
		}
	}
}

// Reachability (rule 8) and the never-matching arm diagnostic (rule 5).
func xaMtyChkReach(s any, pat any, i any, res any, atoms any, ms any, st any, cx any) any {
	if alTruthy(xaMtyAnyMayP(s, res, ms, cx)) {
		return true
	} else if (xaMtyAnyMayP(s, atoms, ms, cx) == nil) {
		return xaMtyErr(
			cx,
			alCat("match arm ", alCat(alStr(i), alCat(" (", alCat(formatSexp(pat), alCat(") can never match ", xaMtyFmt(st, cx)))))),
		)
	} else {
		return xaMtyErr(
			cx,
			alCat("unreachable match arm ", alCat(alStr(i), alCat(" (", alCat(formatSexp(pat), "): every value it matches is matched by an earlier arm")))),
		)
	}
}

// Missing variants recorded by the expander's matrix for data type `d`, or `'all` when `d` has no entry.
func xaMtyInfoMissing(d any, info any) any {
	if (info == nil) {
		return alSym("all")
	} else if alEqual(alHead(alHead(info)), d) {
		return nth(2, alHead(info))
	} else {
		return xaMtyInfoMissing(d, alTail(info))
	}
}

// Exhaustiveness (rule 7): every residual atom must be covered by the variant matrix, unless an `any` atom exists.
func xaMtyChkExhaust(res any, atoms any, ms any, st any, info any, cx any) any {
	if alTruthy(xaMtyHasAnyP(atoms)) {
		return true
	} else if (res == nil) {
		return true
	} else {
		a := alHead(res)
		cls := alTail(a)
		miss := func() any { if alTruthy(xaMtyPfxP(cls, "D:")) { return xaMtyInfoMissing(xaMtyNom(nth(alHead(a), ms)), info) }; return alSym("all") }()
		if ((!(alEq(miss, alSym("all")))) && (xaMpatMemberEqualP(alSub(cls, 2, alLen(cls)), miss) == nil)) {
			return xaMtyChkExhaust(alTail(res), atoms, ms, st, info, cx)
		} else {
			return xaMtyErr(
				cx,
				alCat("non-exhaustive match on ", alCat(xaMtyFmt(st, cx), alCat(": missing ", xaMtyAtomDisp(a, ms, cx)))),
			)
		}
	}
}

// Walks the arms of a typed match: admissibility, record rules, reachability, then exhaustiveness.
func xaMtyArmLoop(arms any, i any, res any, atoms any, ms any, st any, info any, cx any) any {
	if (arms == nil) {
		return xaMtyChkExhaust(res, atoms, ms, st, info, cx)
	} else {
		a := alHead(arms)
		pat := nth(0, a)
		s := nth(1, a)
		_adm := func() any { if alEqual(alHead(s), "ty") { return xaMtyChkAdmissible(s, res, ms, st, cx) }; return true }()
		_rec := func() any { if alEqual(alHead(s), "rec") { return xaMtyChkRecArm(s, pat, i, atoms, ms, st, cx) }; return true }()
		_reach := func() any { if alTruthy(nth(3, a)) { return true }; return xaMtyChkReach(s, pat, i, res, atoms, ms, st, cx) }()
		nres := func() any { if alTruthy(nth(2, a)) { return res }; return xaMtyUncovered(res, []any{s}, ms, cx, nil) }()
		return xaMtyArmLoop(alTail(arms), (i + 1), nres, atoms, ms, st, info, cx)
	}
}

// Analysis of a typed match over scrutinee type `st`.
func xaMtyAnalyze(st any, arms any, info any, cx any) any {
	ms := xaMtyMembers(st, nth(0, cx))
	atoms := xaMtyAtoms(ms, 0, nth(1, cx), nil)
	return xaMtyArmLoop(arms, 1, atoms, atoms, ms, st, info, cx)
}

// Analysis context from the checker state and the current `dyn`.
func xaMtyCx(state any, dyn any) any {
	return []any{alHead(dyn), alVecRef(state, 3), alVecRef(state, 7), dyn, alVecRef(state, 0)}
}

// Distinct member indices of `atoms` whose atom passes `pred` over `(m cls)` (`kind` selects the predicate).
func xaMtyResIdx(atoms any, ms any, tms any, cx any, acc any) any {
	if (atoms == nil) {
		return reverse(acc)
	} else {
		a := alHead(atoms)
		return xaMtyResIdx(
			alTail(atoms),
			ms,
			tms,
			cx,
			func() any {
				if ((xaMpatMemberEqualP(alHead(a), acc) == nil) &&
					alTruthy(xaMtyTmsMayP(tms, nth(alHead(a), ms), alTail(a), cx))) {
					return alCons(alHead(a), acc)
				} else {
					return acc
				}
			}(),
		)
	}
}

// Join of candidate types; a `nil` candidate makes the join of the others optional (`str` + `nil` = `(? str)`)
// rather than leaving it to the gradual join.
func xaMtyJoinAll(ts any, dflt any, dyn any) any {
	if alTruthy(xaMpatMemberEqualP("nil", ts)) {
		r := xaMtyJoinRaw(xaMtyDropNil(ts, nil), "nil", dyn)
		return alCons(func() any { if alEqual(alHead(r), "nil") { return "nil" }; return xaGtypMkOpt(alHead(r)) }(), alTail(r))
	} else {
		return xaMtyJoinRaw(ts, dflt, dyn)
	}
}

// Candidates other than `nil`.
func xaMtyDropNil(ts any, acc any) any {
	if (ts == nil) {
		return reverse(acc)
	} else if alEqual(alHead(ts), "nil") {
		return xaMtyDropNil(alTail(ts), acc)
	} else {
		return xaMtyDropNil(alTail(ts), alCons(alHead(ts), acc))
	}
}

// Joins a list of types into one `(type . dyn)`; an empty list yields `dflt`.
func xaMtyJoinRaw(ts any, dflt any, dyn any) any {
	if (ts == nil) {
		return alCons(dflt, dyn)
	} else if (alTail(ts) == nil) {
		return alCons(alHead(ts), dyn)
	} else {
		r := xaGtypJoin2(alHead(ts), nth(1, ts), dyn)
		return xaMtyJoinRaw(alCons(alHead(r), alTail(alTail(ts))), dflt, alTail(r))
	}
}

// Clips each candidate member to the pattern type: a member already a subtype keeps its type, else the type.
func xaMtyClip(idxs any, ms any, term any, cx any, acc any) any {
	if (idxs == nil) {
		return reverse(acc)
	} else {
		m := nth(alHead(idxs), ms)
		return xaMtyClip(
			alTail(idxs),
			ms,
			term,
			cx,
			alCons(func() any { if (alTruthy(xaMtySubP(m, term, cx)) || alTruthy(xaMtySameAdtP(m, term, cx))) { return m }; return term }(), acc),
		)
	}
}

// True when member `m` applies the parameterized nominal that a bare `"struct:<n>"` pattern type names (the variant
// arm of a `(D T)` member): the bare name unifies with no instance, so the member keeps its own type arguments.
func xaMtySameAdtP(m any, term any, cx any) any {
	d := xaGtypDeref(m, nth(0, cx))
	return (stringp(term) &&
		pairp(d) &&
		alEqual(alHead(d), "g") &&
		pairp(alTail(d)) &&
		stringp(nth(1, d)) &&
		alEqual(term, alCat("struct:", nth(1, d))))
}

// Residual atoms of type `st` after the prior unguarded arm summaries `pri`, with its members: `(atoms . ms)`.
func xaMtyResidual(st any, pri any, cx any) any {
	ms := xaMtyMembers(st, nth(0, cx))
	atoms := xaMtyAtoms(ms, 0, nth(1, cx), nil)
	return alCons(func() any { if (pri == nil) { return atoms }; return xaMtyUncovered(atoms, pri, ms, cx, nil) }(), ms)
}

// Admissibility (rule 2) of a type-pattern marker over the static type `st` of the value it reads (the residual
// after `priors` at the top of an arm, the projection's type when nested); variant narrowing markers carry a fourth
// element and are exempt, since their arm's header test decides them.
func xaMtyChkAdmAt(st any, spec any, cx any) any {
	rs := xaMtyResidual(st, nth(2, spec), cx)
	return xaMtyChkAdmissible([]any{"ty", nth(1, spec), true}, alHead(rs), alTail(rs), st, cx)
}

// Rule 4 binder type under `(: x T)`: the join of the residual members whose atoms may pass `T`, each clipped to
// `T`; returns `(type . dyn)`.
func xaMtyBinderType(st any, rawt any, pri any, cx any) any {
	tr := xaMtyTyTerm(rawt, cx)
	term := xaMtyOpenAdt(alHead(tr), cx)
	rs := xaMtyResidual(st, pri, cx)
	tms := xaMtyMembers(term, nth(0, cx))
	idxs := xaMtyResIdx(alHead(rs), alTail(rs), tms, cx, nil)
	return xaMtyJoinAll(xaMtyClip(idxs, alTail(rs), term, cx, nil), term, nth(3, cx))
}

// A bare `"struct:<n>"` naming a parameterized ADT with no effect parameter becomes `(n ? ...)`, so an `any` member
// clipped to a variant arm's type still reaches that ADT's accessors; any other type is returned unchanged.
func xaMtyOpenAdt(term any, cx any) any {
	n := func() any { if (stringp(term) && (alLen(term) > 7) && alEqual(alSub(term, 0, 7), "struct:")) { return alSub(term, 7, alLen(term)) }; return "" }()
	tm := func() any { if alEqual(n, "") { return nil }; return xaSbGetVal(alCat(" ?typmeta:", n), nth(1, cx)) }()
	if (pairp(tm) && (nth(0, tm) > 0) && alTruthy(xaMtyNoEffParamsP(nth(1, tm)))) {
		return []any{"g", n, xaMtyNils(nth(0, tm), nil)}
	} else {
		return term
	}
}

// True when no declared parameter name carries the effect `!` prefix.
func xaMtyNoEffParamsP(ps any) any {
	if (ps == nil) {
		return true
	} else if (stringp(alHead(ps)) && (alLen(alHead(ps)) > 0) && alEqual(alAt(alHead(ps), 0), 33)) {
		return nil
	} else {
		return xaMtyNoEffParamsP(alTail(ps))
	}
}

// A list of `n` gradual (`nil`) type arguments.
func xaMtyNils(n any, acc any) any {
	if (n > 0) {
		return xaMtyNils((n - 1), alCons(nil, acc))
	} else {
		return acc
	}
}

// Field type of key `k` (mode `req`, `opt`, `dflt`) contributed by one member, or `'none` when it contributes
// nothing (a closed record lacking the key under `req`/`dflt`, a non-map member); under `opt` such a record
// contributes `nil`, the value an absent key binds.
func xaMtyMemberField(m any, k any, mode any, cx any) any {
	if (m == nil) {
		return nil
	} else if (pairp(m) && alEqual(alHead(m), "g") && alTruthy(xaGtrecNameP(nth(1, m)))) {
		fv := xaGtrecFlat(m, nth(0, cx))
		rf := xaGtrecField(xaGtrecFFields(fv), k)
		if (rf == nil) {
			if alTruthy(xaGtrecFOpen(fv)) {
				return nil
			} else if alEqual(mode, "opt") {
				return "nil"
			} else {
				return alSym("none")
			}
		} else if (alEqual(mode, "opt") && (nth(1, rf) == nil)) {
			return xaGtypMkOpt(nth(2, rf))
		} else {
			return nth(2, rf)
		}
	} else if (pairp(m) && alEqual(alHead(m), "g") && alEqual(nth(1, m), "map") && pairp(alTail(nth(2, m)))) {
		v := nth(1, nth(2, m))
		if alEqual(mode, "opt") {
			return xaGtypMkOpt(v)
		} else {
			return v
		}
	} else if alEqual(m, "map") {
		return nil
	} else {
		return alSym("none")
	}
}

// Field types of the residual members (distinct indices) of a record position.
func xaMtyFieldCands(atoms any, ms any, k any, mode any, cx any, seen any, acc any) any {
	if (atoms == nil) {
		return reverse(acc)
	} else {
		i := alHead(alHead(atoms))
		if alTruthy(xaMpatMemberEqualP(i, seen)) {
			return xaMtyFieldCands(alTail(atoms), ms, k, mode, cx, seen, acc)
		} else {
			ft := xaMtyMemberField(nth(i, ms), k, mode, cx)
			return xaMtyFieldCands(
				alTail(atoms),
				ms,
				k,
				mode,
				cx,
				alCons(i, seen),
				func() any { if alEq(ft, alSym("none")) { return acc }; return alCons(ft, acc) }(),
			)
		}
	}
}

// Rule 4 field type over every record, map and `any` member the position may hold; returns `(type . dyn)`.
func xaMtyFieldType(st any, k any, mode any, pri any, cx any) any {
	rs := xaMtyResidual(st, pri, cx)
	return xaMtyJoinAll(
		xaMtyFieldCands(alHead(rs), alTail(rs), alStr(k), stringDowncase(alStr(mode)), cx, nil, nil),
		nil,
		nth(3, cx),
	)
}

// Non-`nil` part of a type (for `__xa_nn`).
func xaMtyNonnil(t0 any, subst any) any {
	d := xaGtypDeref(t0, subst)
	if (pairp(d) && alEqual(alHead(d), "?")) {
		return nth(1, d)
	} else {
		return d
	}
}

// Synchronously types expression `e` in `env`; returns `(type . dyn)`.
func xaMtySync(e any, env any, state any, dyn any) any {
	return xaGtypEval(e, env, nil, state, dyn)
}

// Joins the types of several static descriptors (one per `or` alternative); returns `(type . dyn)`.
func xaMtyMsrc(sdxs any, env any, state any, dyn any, acc any) any {
	if (sdxs == nil) {
		return xaMtyJoinAll(reverse(acc), nil, dyn)
	} else {
		r := xaMtySync(alHead(sdxs), env, state, dyn)
		return xaMtyMsrc(alTail(sdxs), env, state, alTail(r), alCons(alHead(r), acc))
	}
}

// Types a defaulted field's default against the field type (rule 5 default diagnostic); returns `(type . dyn)`.
func xaMtyEvalDflt(spec any, e any, env any, state any, dyn any) any {
	mr := xaMtySync(nth(1, spec), env, state, dyn)
	fr := xaMtyFieldType(
		alHead(mr),
		nth(2, spec),
		alSym("dflt"),
		nth(3, spec),
		xaMtyCx(state, alTail(mr)),
	)
	exp := alHead(fr)
	dr := xaMtySync(e, env, state, alTail(fr))
	if (exp == nil) {
		return dr
	} else if alTruthy(alHead(xaGtypUnifyOne(alHead(dr), exp, alTail(dr)))) {
		return alCons(exp, alTail(dr))
	} else {
		return xaMtyErr(
			xaMtyCx(state, alTail(dr)),
			alCat("record pattern default for ", alCat(alStr(nth(2, spec)), alCat(" expected ", alCat(xaMtyFmt(exp, xaMtyCx(state, alTail(dr))), alCat(", got ", xaMtyFmt(alHead(dr), xaMtyCx(state, alTail(dr)))))))),
		)
	}
}

// Evaluates a Wave-T18 marker for the generic checker (dispatched from `xa-gtyp-eval-uniq` before any ADT field
// marker): binder types come from the spec, never from the wrapped probe read.
func xaMtyEval(spec any, args any, env any, kstk any, state any, dyn any) any {
	hd := alStr(alHead(spec))
	e := nth(1, args)
	if alEqual(hd, "__xa_many") {
		return xaGtypCont(nil, env, kstk, state, dyn)
	} else if alEqual(hd, "__xa_nn") {
		r := xaMtySync(e, env, state, dyn)
		return xaGtypCont(xaMtyNonnil(alHead(r), alHead(alTail(r))), env, kstk, state, alTail(r))
	} else if alEqual(hd, "__xa_mty") {
		r := xaMtySync(e, env, state, dyn)
		cx := xaMtyCx(state, alTail(r))
		_adm := func() any { if pairp(alTail(alTail(alTail(spec)))) { return true }; return xaMtyChkAdmAt(alHead(r), spec, cx) }()
		bt := xaMtyBinderType(alHead(r), nth(1, spec), nth(2, spec), cx)
		return xaGtypCont(alHead(bt), env, kstk, state, alTail(bt))
	} else if alEqual(hd, "__xa_msrc") {
		r := xaMtyMsrc(alTail(spec), env, state, dyn, nil)
		return xaGtypCont(alHead(r), env, kstk, state, alTail(r))
	} else if alEqual(hd, "__xa_mfld") {
		r := xaMtySync(nth(1, spec), env, state, dyn)
		ft := xaMtyFieldType(alHead(r), nth(2, spec), nth(3, spec), nth(4, spec), xaMtyCx(state, alTail(r)))
		return xaGtypCont(alHead(ft), env, kstk, state, alTail(ft))
	} else if alEqual(hd, "__xa_mdflt") {
		r := xaMtyEvalDflt(spec, e, env, state, dyn)
		return xaGtypCont(alHead(r), env, kstk, state, alTail(r))
	} else if alEqual(hd, "__xa_mchk") {
		r := xaMtySync(nth(1, spec), env, state, dyn)
		return xaGtypCont("bool", env, kstk, state, alTail(r))
	} else {
		r := xaMtySync(nth(1, spec), env, state, dyn)
		_a := xaMtyAnalyze(alHead(r), nth(2, spec), nth(3, spec), xaMtyCx(state, alTail(r)))
		return xaGtypEval(e, env, kstk, state, alTail(r))
	}
}

