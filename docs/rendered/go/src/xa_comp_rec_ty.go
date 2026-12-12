// [Alien pure view (go) | 133 fns, 0 structs | 0 effectful]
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

// True for a reserved record term name (`" rec:<shape>"`).
func xaGtrecNameP(nm any) any {
	return alAnd(
		stringp(nm),
		func() any {
			return alAnd((alLen(nm) >= 6), func() any { return stringEqAt(nm, 0, " rec:") })
		},
	)
}

// True for a record term `("g" " rec:<shape>" args)`.
func xaGtrecTermP(t0 any) any {
	return alAnd(
		pairp(t0),
		func() any {
			return alAnd(
				alEqual(alHead(t0), "g"),
				func() any {
					return alAnd(pairp(alTail(t0)), func() any { return xaGtrecNameP(nth(1, t0)) })
				},
			)
		},
	)
}

// Mode leaf of a record built from an annotation (rigid: unknown keys are errors).
func xaGtrecRigid() any {
	return " rec-rigid"
}

// Mode leaf of a record inferred from a literal (growable by `put`).
func xaGtrecLit() any {
	return " rec-lit"
}

// Appends the `:<len>:<key>:<r|o>` segment of every sorted field to the shape string `acc`.
func xaGtrecShapeLoop(fields any, acc any) any {
	if (fields == nil) {
		return acc
	} else {
		k := alHead(alHead(fields))
		return xaGtrecShapeLoop(
			alTail(fields),
			alCat(acc, alCat(":", alCat(alStr(alLen(k)), alCat(":", alCat(k, xaGtrecReqTag(nth(1, alHead(fields)))))))),
		)
	}
}

// Shape tag of a field's requiredness: `:r` required, `:h` required only by `has` narrowing (still deletable),
// `:o` optional.
func xaGtrecReqTag(rq any) any {
	if alEq(rq, alSym("has")) {
		return ":h"
	} else if alTruthy(rq) {
		return ":r"
	} else {
		return ":o"
	}
}

// Injective shape name of a record: open flag, then each sorted key length-prefixed with its requiredness.
func xaGtrecShape(fields any, openP any) any {
	return xaGtrecShapeLoop(
		fields,
		alCat(" rec:", func() any { if alTruthy(openP) { return "o" }; return "c" }()),
	)
}

// Field types of a field list, in order.
func xaGtrecFieldTypes(fields any, acc any) any {
	if (fields == nil) {
		return reverse(acc)
	} else {
		return xaGtrecFieldTypes(alTail(fields), alCons(nth(2, alHead(fields)), acc))
	}
}

// Builds a record term from sorted fields `((key req type) ...)`, the open flag, the row (nil when none) and
// the mode leaf. A row variable makes the record open.
func xaGtrecMk(fields any, openP any, row any, mode any) any {
	return []any{
		"g",
		xaGtrecShape(fields, alOr(openP, func() any { return (!(row == nil)) })),
		xaAppendFast(
			xaGtrecFieldTypes(fields, nil),
			[]any{func() any { if (row == nil) { return " rec-nil" }; return row }(), mode},
		),
	}
}

// Parses the `:<len>:<key>:<r|o>` segments of a shape name from index `i` into `((key req) ...)`.
func xaGtrecShapeFields(nm any, i any, acc any) any {
	if (i >= alLen(nm)) {
		return reverse(acc)
	} else {
		j := stringFind(nm, ":", (i + 1))
		kl := xaParseUintStr(alSub(nm, (i + 1), j), 0, 0)
		k := alSub(nm, (j + 1), (j + (1 + kl)))
		rq := alAt(nm, (j + (2 + kl)))
		return xaGtrecShapeFields(
			nm,
			(j + (3 + kl)),
			alCons([]any{
				k,
				func() any {
					if alEqual(rq, 114) {
						return true
					} else if alEqual(rq, 104) {
						return alSym("has")
					} else {
						return nil
					}
				}(),
			}, acc),
		)
	}
}

// Zips parsed `(key req)` pairs with their argument types into fields; returns `(fields . rest-args)`.
func xaGtrecZip(krs any, args any, acc any) any {
	if (krs == nil) {
		return alCons(reverse(acc), args)
	} else {
		return xaGtrecZip(
			alTail(krs),
			alTail(args),
			alCons([]any{alHead(alHead(krs)), nth(1, alHead(krs)), alHead(args)}, acc),
		)
	}
}

// Unflattened view `(fields open-p row mode)` of a record term (`row` nil when the slot holds `" rec-nil"`).
func xaGtrecView(t0 any) any {
	nm := nth(1, t0)
	z := xaGtrecZip(xaGtrecShapeFields(nm, 6, nil), nth(2, t0), nil)
	rest := alTail(z)
	row := func() any { if pairp(rest) { return alHead(rest) }; return nil }()
	mode := func() any { if (pairp(rest) && pairp(alTail(rest))) { return nth(1, rest) }; return xaGtrecRigid() }()
	return []any{
		alHead(z),
		alEqual(alAt(nm, 5), 111),
		func() any { if alEqual(row, " rec-nil") { return nil }; return row }(),
		mode,
	}
}

// Display name of a row variable term for diagnostics.
func xaGtrecRowName(row any) any {
	if (pairp(row) && alEqual(alHead(row), "tp")) {
		return alStr(nth(1, row))
	} else {
		return "r"
	}
}

// Inserts field `f` into sorted fields `xs`, raising the row-label clash when the key is already present.
func xaGtrecMergeOne(f any, xs any, pre any, row any) any {
	if (xs == nil) {
		return xaRevPrepend(pre, []any{f})
	} else if alEqual(alHead(f), alHead(alHead(xs))) {
		panic(alCat("Type error: row ", alCat(xaGtrecRowName(row), alCat(" already lacks key ", alHead(f)))))
	} else if alTruthy(xaRecStrLt(alHead(f), alHead(alHead(xs)))) {
		return xaRevPrepend(pre, alCons(f, xs))
	} else {
		return xaGtrecMergeOne(f, alTail(xs), alCons(alHead(xs), pre), row)
	}
}

// Merges the fields a bound row contributes into the outer fields (duplicate labels rejected).
func xaGtrecMergeFields(fields any, extra any, row any) any {
	if (extra == nil) {
		return fields
	} else {
		return xaGtrecMergeFields(xaGtrecMergeOne(alHead(extra), fields, nil, row), alTail(extra), row)
	}
}

// Flattening worker: follows bound rows, merging their fields, until an unbound row variable, a rigid row, an
// anonymous open tail (`any`), or the end of a closed record.
func xaGtrecFlatLoop(fields any, openP any, row any, mode any, subst any, n any) any {
	if (row == nil) {
		return []any{fields, openP, nil, mode}
	} else {
		d := xaGtypDeref(row, subst)
		if (n > 64) {
			panic("Type error: record row chain exceeds the type size budget")
		} else if alTruthy(xaGtrecTermP(d)) {
			v := xaGtrecView(d)
			return xaGtrecFlatLoop(
				xaGtrecMergeFields(fields, nth(0, v), row),
				nth(1, v),
				nth(2, v),
				mode,
				subst,
				(n + 1),
			)
		} else if ((d == nil) || stringp(d)) {
			return []any{fields, true, nil, mode}
		} else {
			return []any{fields, true, d, mode}
		}
	}
}

// Flattened view `(fields open-p row mode)` of a record term under `subst`: bound rows are merged in, so `row` is
// nil (closed or anonymous open) or an unbound / rigid row variable.
func xaGtrecFlat(t0 any, subst any) any {
	v := xaGtrecView(t0)
	return xaGtrecFlatLoop(nth(0, v), nth(1, v), nth(2, v), nth(3, v), subst, 0)
}

// Fields of a flattened view.
func xaGtrecFFields(fv any) any {
	return nth(0, fv)
}

// True when a flattened view is open (an anonymous tail or a row variable).
func xaGtrecFOpen(fv any) any {
	return alOr(nth(1, fv), func() any { return (!(nth(2, fv) == nil)) })
}

// Row variable of a flattened view, or nil.
func xaGtrecFRow(fv any) any {
	return nth(2, fv)
}

// True when a flattened view comes from an annotation (rigid mode).
func xaGtrecFRigidP(fv any) any {
	return (!(alEqual(nth(3, fv), " rec-lit")))
}

// Rebuilds a term from a flattened view.
func xaGtrecOfFlat(fv any) any {
	return xaGtrecMk(nth(0, fv), nth(1, fv), nth(2, fv), nth(3, fv))
}

// Normalizes a resolved record term (every row already substituted) into one flat term, so `xa-gtyp-resolve-eval`
// never leaves a record nested in another's row slot; any other term is returned unchanged.
func xaGtrecResolvedFix(t0 any) any {
	if (alTruthy(xaGtrecTermP(t0)) && alTruthy(xaGtrecTermP(nth(2, xaGtrecView(t0))))) {
		return xaGtrecOfFlat(xaGtrecFlat(t0, nil))
	} else {
		return t0
	}
}

// Field of key `k` in sorted fields, or nil.
func xaGtrecField(fields any, k any) any {
	if (fields == nil) {
		return nil
	} else if alEqual(alHead(alHead(fields)), k) {
		return alHead(fields)
	} else {
		return xaGtrecField(alTail(fields), k)
	}
}

// Fields with the entry of key `k` replaced (or inserted) by `(k req tp)`.
func xaGtrecFieldPut(fields any, k any, req any, tp any, pre any) any {
	if (fields == nil) {
		return xaRevPrepend(pre, []any{[]any{k, req, tp}})
	} else if alEqual(alHead(alHead(fields)), k) {
		return xaRevPrepend(pre, alCons([]any{k, req, tp}, alTail(fields)))
	} else if alTruthy(xaRecStrLt(k, alHead(alHead(fields)))) {
		return xaRevPrepend(pre, alCons([]any{k, req, tp}, fields))
	} else {
		return xaGtrecFieldPut(alTail(fields), k, req, tp, alCons(alHead(fields), pre))
	}
}

// Fields without key `k`.
func xaGtrecFieldDel(fields any, k any, acc any) any {
	if (fields == nil) {
		return reverse(acc)
	} else if alEqual(alHead(alHead(fields)), k) {
		return xaRevPrepend(acc, alTail(fields))
	} else {
		return xaGtrecFieldDel(alTail(fields), k, alCons(alHead(fields), acc))
	}
}

// Row term of a raw row variable name: its binding in `tmap` (an instantiated variable at a call site, a skolem in
// its own body, `xa-gtyp-lr-get`), else a rigid `("tp" r)` when it is a declared type parameter, else nil (anonymous).
func xaGtrecRawRow(rv any, tmap any, st0 any) any {
	if (rv == nil) {
		return nil
	} else {
		hit := xaGtypLrGet(rv, tmap)
		if (!(hit == nil)) {
			return alTail(hit)
		} else if alTruthy(xaSbHasP(rv, xaSbGetVal(" ?all_tparams", st0))) {
			return []any{"tp", rv}
		} else {
			return nil
		}
	}
}

// Starts evaluating a raw record annotation: parses it, then evaluates each field type through the raw
// evaluator's frame kind 11 (`xa-gtrec-raw-cont`), building `("g" " rec:<shape>" ...)` in rigid mode.
func xaGtrecRawStart(rawt any, tmap any, st0 any, kstk any) any {
	pr := xaRecParse(rawt)
	fields := xaRecPFields(pr)
	row := xaGtrecRawRow(xaRecPRow(pr), tmap, st0)
	openP := xaRecPOpen(pr)
	if (fields == nil) {
		return xaGtypRawCont(xaGtrecMk(nil, openP, row, xaGtrecRigid()), tmap, st0, kstk)
	} else {
		return xaGtypRawEval(
			nth(2, alHead(fields)),
			tmap,
			st0,
			alCons([]any{11, fields, nil, alTail(fields), openP, row}, kstk),
		)
	}
}

// Frame kind 11 of `xa-gtyp-raw-cont`: records the evaluated type of the current field and either evaluates the
// next field type or assembles the record term.
func xaGtrecRawCont(val any, tmap any, st0 any, fr any, rem any) any {
	done := alCons(val, nth(2, fr))
	todo := nth(3, fr)
	if (todo == nil) {
		return xaGtypRawCont(
			xaGtrecMk(
				xaGtrecZipTypes(nth(1, fr), reverse(done), nil),
				nth(4, fr),
				nth(5, fr),
				xaGtrecRigid(),
			),
			tmap,
			st0,
			rem,
		)
	} else {
		return xaGtypRawEval(
			nth(2, alHead(todo)),
			tmap,
			st0,
			alCons([]any{11, nth(1, fr), done, alTail(todo), nth(4, fr), nth(5, fr)}, rem),
		)
	}
}

// Pairs parsed raw fields `(key req rawT)` with their evaluated types.
func xaGtrecZipTypes(fields any, ts any, acc any) any {
	if (fields == nil) {
		return reverse(acc)
	} else {
		return xaGtrecZipTypes(
			alTail(fields),
			alTail(ts),
			alCons([]any{alHead(alHead(fields)), nth(1, alHead(fields)), alHead(ts)}, acc),
		)
	}
}

// Generic term of a record mono code (`"rec:<canon>"`), for signatures the checker reads from the mono table.
func xaGtrecFromCode(c any) any {
	return xaGtypRawEval(xaRecCodeTree(c), nil, nil, nil)
}

// Walks two sorted field lists (actual `as`, expected `es`) into `(ok pairs extra-actual missing-expected)`;
// `ok` turns nil when an expected required key is only optional in the actual.
func xaGtrecCmp(as any, es any, ok any, pairs any, extra any, missing any) any {
	if ((as == nil) && (es == nil)) {
		return []any{ok, pairs, reverse(extra), reverse(missing)}
	} else if ((es == nil) ||
		((!(as == nil)) && alTruthy(xaRecStrLt(alHead(alHead(as)), alHead(alHead(es)))))) {
		return xaGtrecCmp(alTail(as), es, ok, pairs, alCons(alHead(as), extra), missing)
	} else if ((as == nil) || alTruthy(xaRecStrLt(alHead(alHead(es)), alHead(alHead(as))))) {
		return xaGtrecCmp(as, alTail(es), ok, pairs, extra, alCons(alHead(es), missing))
	} else {
		a := alHead(as)
		e := alHead(es)
		return xaGtrecCmp(
			alTail(as),
			alTail(es),
			alAnd(ok, func() any { return alOr((nth(1, e) == nil), func() any { return nth(1, a) }) }),
			alCons(alCons(nth(2, a), nth(2, e)), pairs),
			extra,
			missing,
		)
	}
}

// True when every field of `fs` is optional.
func xaGtrecAllOptP(fs any) any {
	if (fs == nil) {
		return true
	} else if alTruthy(nth(1, alHead(fs))) {
		return nil
	} else {
		return xaGtrecAllOptP(alTail(fs))
	}
}

// Pushes every `(actual . expected)` pair onto the unifier worklist.
func xaGtrecPushPairs(ps any, rem any) any {
	if (ps == nil) {
		return rem
	} else {
		return xaGtrecPushPairs(alTail(ps), alCons(alHead(ps), rem))
	}
}

// True when unbound row variable `rv` occurs in the actual's field types or row.
func xaGtrecRowOccursP(rv any, fa any, subst any) any {
	return alAnd(
		pairp(rv),
		func() any {
			return alAnd(
				alEqual(alHead(rv), "uv"),
				func() any {
					return xaGtypOccursP(
						nth(1, rv),
						alCons(func() any { if (xaGtrecFRow(fa) == nil) { return " rec-nil" }; return xaGtrecFRow(fa) }(), xaGtrecFieldTypes(xaGtrecFFields(fa), nil)),
						subst,
					)
				},
			)
		},
	)
}

// Record-against-record subtyping (Section 4.3): width rules for closed / open / row-polymorphic expected
// records, optional-key rules, row binding (a rigid row absorbs no label), then covariant field pairs. An extra
// actual field owing a negative effect claim is never forgotten: neither an anonymous `&open` tail nor a row
// variable (whose generic body may widen it to a map) may absorb it, so the tail of every open record owes none.
func xaGtrecUnifyRr(fa any, fe any, rem any, subst any, n any) any {
	c := xaGtrecCmp(xaGtrecFFields(fa), xaGtrecFFields(fe), true, nil, nil, nil)
	extra := nth(2, c)
	missing := nth(3, c)
	aOpen := xaGtrecFOpen(fa)
	erow := xaGtrecFRow(fe)
	arow := xaGtrecFRow(fa)
	if (nth(0, c) == nil) {
		return alCons(nil, subst)
	} else if (xaGtrecAllOptP(missing) == nil) {
		return alCons(nil, subst)
	} else if ((!(missing == nil)) && alTruthy(aOpen)) {
		return alCons(nil, subst)
	} else if ((xaGtrecFOpen(fe) == nil) && (alTruthy(aOpen) || (!(extra == nil)))) {
		return alCons(nil, subst)
	} else if alTruthy(xaGtrecNegClaimP(extra, subst)) {
		return alCons(nil, subst)
	} else if (erow == nil) {
		return xaGtypUnifyLoopN(xaGtrecPushPairs(nth(1, c), rem), subst, n)
	} else if alEqual(alHead(erow), "uv") {
		if alTruthy(xaGtrecRowOccursP(erow, fa, subst)) {
			return alCons(nil, subst)
		} else {
			return xaGtypUnifyLoopN(
				xaGtrecPushPairs(nth(1, c), rem),
				xaAvlPut(xaGtypUvKey(nth(1, erow)), xaGtrecMk(extra, nth(1, fa), arow, nth(3, fa)), subst),
				n,
			)
		}
	} else if ((extra == nil) && (!(arow == nil)) && alEqual(xaGtypDeref(arow, subst), erow)) {
		return xaGtypUnifyLoopN(xaGtrecPushPairs(nth(1, c), rem), subst, n)
	} else {
		return alCons(nil, subst)
	}
}

// True when some field type of a record makes a NEGATIVE effect claim, which widening to a map would erase.
func xaGtrecNegClaimP(fields any, subst any) any {
	if (fields == nil) {
		return nil
	} else if alTruthy(xaGtypEffClaimNegP(nth(2, alHead(fields)), subst)) {
		return true
	} else {
		return xaGtrecNegClaimP(alTail(fields), subst)
	}
}

// Common type of all field types when they are equal, else nil (gradual `any`); the value type a closed record
// binds an open `(map K V)` value variable to.
func xaGtrecCommonType(fields any, subst any, acc any) any {
	if (fields == nil) {
		return acc
	} else if alEq(acc, alSym("none")) {
		return xaGtrecCommonType(alTail(fields), subst, xaGtypResolveEval(nth(2, alHead(fields)), subst, nil))
	} else if alEqual(xaGtypResolveEval(nth(2, alHead(fields)), subst, nil), acc) {
		return xaGtrecCommonType(alTail(fields), subst, acc)
	} else {
		return nil
	}
}

// Pushes `(field-type . v)` for every field.
func xaGtrecPushToOne(fields any, v any, rem any) any {
	if (fields == nil) {
		return rem
	} else {
		return xaGtrecPushToOne(alTail(fields), v, alCons(alCons(nth(2, alHead(fields)), v), rem))
	}
}

// True when a type is unknown or an unbound unification variable.
func xaGtrecOpenOrAnyP(d any) any {
	return ((d == nil) || (pairp(d) && alEqual(alHead(d), "uv")))
}

// Record actual against a non-record expected type: widening to bare `map` (and `any`), to `(map K V)` for closed
// records (`sym <: K`, fields `<: V`), to `(map any any)` only for open ones, never when a field makes a negative
// effect claim.
func xaGtrecUnifyRm(t1 any, t2 any, rem any, subst any, n any) any {
	fa := xaGtrecFlat(t1, subst)
	fs := xaGtrecFFields(fa)
	if alTruthy(xaGtrecNegClaimP(fs, subst)) {
		return alCons(nil, subst)
	} else if alEqual(t2, "map") {
		return xaGtypUnifyLoopN(rem, subst, n)
	} else if (pairp(t2) &&
		(alEqual(alHead(t2), "g") || alEqual(alHead(t2), "m")) &&
		alEqual(nth(1, t2), "map") &&
		alEqual(xaListLen(nth(2, t2)), 2)) {
		dk := xaGtypDeref(nth(0, nth(2, t2)), subst)
		dv := xaGtypDeref(nth(1, nth(2, t2)), subst)
		if alTruthy(xaGtrecFOpen(fa)) {
			if (alTruthy(xaGtrecOpenOrAnyP(dk)) && alTruthy(xaGtrecOpenOrAnyP(dv))) {
				return xaGtypUnifyLoopN(alCons(alCons(nil, dk), alCons(alCons(nil, dv), rem)), subst, n)
			} else {
				return alCons(nil, subst)
			}
		} else if (pairp(dv) && alEqual(alHead(dv), "uv")) {
			ct := xaGtrecCommonType(fs, subst, alSym("none"))
			return xaGtypUnifyLoopN(
				alCons(alCons("sym", dk), rem),
				xaAvlPut(
					xaGtypUvKey(nth(1, dv)),
					func() any { if alEq(ct, alSym("none")) { return nil }; return ct }(),
					subst,
				),
				n,
			)
		} else {
			return xaGtypUnifyLoopN(alCons(alCons("sym", dk), xaGtrecPushToOne(fs, dv, rem)), subst, n)
		}
	} else {
		return alCons(nil, subst)
	}
}

// True for an empty inferred map builder `("m" "map" (uv uv))` (a fresh `(make-map)`), which is exactly the
// closed empty record.
func xaGtrecEmptyBuilderP(t1 any, subst any) any {
	return alAnd(
		pairp(t1),
		func() any {
			return alAnd(
				alEqual(alHead(t1), "m"),
				func() any {
					return alAnd(
						alEqual(nth(1, t1), "map"),
						func() any {
							return alAnd(
								alEqual(xaListLen(nth(2, t1)), 2),
								func() any {
									return alAnd(
										xaGtrecOpenOrAnyP(xaGtypDeref(nth(0, nth(2, t1)), subst)),
										func() any {
											return xaGtrecOpenOrAnyP(xaGtypDeref(nth(1, nth(2, t1)), subst))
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

// Non-record actual against an expected record nested inside a type: an empty builder is the closed empty record;
// anything else (a bare or typed map) proves no key and is rejected. A bare `map` is accepted only at a top-level
// guarded boundary (`xa-gtrec-map-boundary-p`, from `xa-gtyp-unify-one`).
func xaGtrecUnifyMr(t1 any, t2 any, rem any, subst any, n any) any {
	if alTruthy(xaGtrecEmptyBuilderP(t1, subst)) {
		return xaGtrecUnifyRr([]any{nil, nil, nil, " rec-lit"}, xaGtrecFlat(t2, subst), rem, subst, n)
	} else {
		return alCons(nil, subst)
	}
}

// Entry of `xa-gtyp-unify-loop-n` when either side is a record (`t1` actual, `t2` expected, both dereferenced).
func xaGtrecUnify(t1 any, t2 any, rem any, subst any, n any) any {
	if (alTruthy(xaGtrecTermP(t1)) && alTruthy(xaGtrecTermP(t2))) {
		return xaGtrecUnifyRr(xaGtrecFlat(t1, subst), xaGtrecFlat(t2, subst), rem, subst, n)
	} else if alTruthy(xaGtrecTermP(t1)) {
		return xaGtrecUnifyRm(t1, t2, rem, subst, n)
	} else {
		return xaGtrecUnifyMr(t1, t2, rem, subst, n)
	}
}

// Key-paired children of two record terms for the any-against-claim walk (`xa-gtyp-any-claim-push`): records of
// different shapes pair field types by key, never by position, and share their row slots.
func xaGtrecClaimPairs(a any, b any, rem any) any {
	va := xaGtrecView(a)
	vb := xaGtrecView(b)
	c := xaGtrecCmp(nth(0, va), nth(0, vb), true, nil, nil, nil)
	rows := func() any { if ((!(nth(2, va) == nil)) && (!(nth(2, vb) == nil))) { return alCons(alCons(nth(2, va), nth(2, vb)), rem) }; return rem }()
	return xaGtrecPushPairs(nth(1, c), rows)
}

// Invariant (`(pid ...)`) equality of two records: same keys, requiredness and openness, identical row, field
// types compared pairwise; returns the extended worklist or `'fail`. The mode leaf is ignored, so a literal record
// meets the same declared record.
func xaGtrecInvEqPush(a any, b any, subst any, rem any) any {
	fa := xaGtrecFlat(a, subst)
	fb := xaGtrecFlat(b, subst)
	c := xaGtrecCmp(xaGtrecFFields(fa), xaGtrecFFields(fb), true, nil, nil, nil)
	ra := xaGtrecFRow(fa)
	rb := xaGtrecFRow(fb)
	if (alTruthy(nth(0, c)) &&
		(nth(2, c) == nil) &&
		(nth(3, c) == nil) &&
		alEqual(xaGtrecFOpen(fa), xaGtrecFOpen(fb)) &&
		alTruthy(xaGtrecReqEqP(xaGtrecFFields(fa), xaGtrecFFields(fb))) &&
		(alEqual(ra, rb) ||
			(pairp(ra) && alEqual(alHead(ra), "uv")) ||
			(pairp(rb) && alEqual(alHead(rb), "uv")))) {
		return xaGtrecPushPairs(nth(1, c), rem)
	} else {
		return alSym("fail")
	}
}

// True when two key-equal sorted field lists agree on requiredness.
func xaGtrecReqEqP(as any, bs any) any {
	if ((as == nil) || (bs == nil)) {
		return true
	} else if (!(alEqual((nth(1, alHead(as)) == nil), (nth(1, alHead(bs)) == nil)))) {
		return nil
	} else {
		return xaGtrecReqEqP(alTail(as), alTail(bs))
	}
}

// Explicit-stack test that a type holds a record somewhere an unchecked value would forge it: a record with a
// named row (at any depth, even directly at a guarded boundary), or any record nested inside a container (whose
// shallow guard never checks elements, length-indexed vectors included) or returned by a function type (a `functionp`
// guard never checks results). `(? record)` at the top keeps the boundary guard and is allowed, and a `(pid M)` holds
// no message value (its senders are checked), so it is not a container here.
func xaGtrecCastBadLoop(stk any, subst any, n any) any {
	if ((stk == nil) || (n > 4096)) {
		return nil
	} else {
		t0 := xaGtypDeref(alHead(alHead(stk)), subst)
		inside := alTail(alHead(stk))
		rem := alTail(stk)
		if alTruthy(xaGtrecTermP(t0)) {
			fv := xaGtrecFlat(t0, subst)
			if (alTruthy(inside) ||
				alTruthy(xaGtrecRowVarP(nth(2, xaGtrecView(t0)))) ||
				(!(xaGtrecFRow(fv) == nil))) {
				return true
			} else {
				return xaGtrecCastBadLoop(
					xaGtrecPushInside(xaGtrecFieldTypes(xaGtrecFFields(fv), nil), nil, rem),
					subst,
					(n + 1),
				)
			}
		} else if (pairp(t0) && alEqual(alHead(t0), "?")) {
			return xaGtrecCastBadLoop(alCons(alCons(nth(1, t0), inside), rem), subst, (n + 1))
		} else if (pairp(t0) && alEqual(alHead(t0), "g") && alEqual(nth(1, t0), "pid")) {
			return xaGtrecCastBadLoop(rem, subst, (n + 1))
		} else if (pairp(t0) && alEqual(alHead(t0), "vn")) {
			return xaGtrecCastBadLoop(alCons(alCons(nth(2, t0), true), rem), subst, (n + 1))
		} else if (pairp(t0) && alEqual(alHead(t0), "fn")) {
			return xaGtrecCastBadLoop(alCons(alCons(nth(2, t0), true), rem), subst, (n + 1))
		} else if (pairp(t0) &&
			(alEqual(alHead(t0), "g") || alEqual(alHead(t0), "m") || alEqual(alHead(t0), "h"))) {
			return xaGtrecCastBadLoop(
				xaGtrecPushInside(
					func() any { if alEqual(alHead(t0), "h") { return xaGtypHetElems(t0) }; return nth(2, t0) }(),
					true,
					rem,
				),
				subst,
				(n + 1),
			)
		} else if (pairp(t0) && (alEqual(alHead(t0), "or") || alEqual(alHead(t0), "values"))) {
			return xaGtrecCastBadLoop(xaGtrecPushInside(nth(1, t0), inside, rem), subst, (n + 1))
		} else {
			return xaGtrecCastBadLoop(rem, subst, (n + 1))
		}
	}
}

// True when a record's row slot holds a row variable term (instantiated or rigid), whatever it is bound to: the
// cast checks run after an unknown actual already bound open variables to `any`.
func xaGtrecRowVarP(row any) any {
	return (pairp(row) && (alEqual(alHead(row), "uv") || alEqual(alHead(row), "tp")))
}

// Pushes each type of `xs` with the inside-container flag.
func xaGtrecPushInside(xs any, inside any, rem any) any {
	if (pairp(xs) == nil) {
		return rem
	} else {
		return xaGtrecPushInside(alTail(xs), inside, alCons(alCons(alHead(xs), inside), rem))
	}
}

// True when no unknown value may be cast to `t2` even at a guarded boundary (a named row, or a record nested in
// a container); joined into `xa-gtyp-eff-cast-bad-p`.
func xaGtrecCastBadP(t2 any, subst any) any {
	return xaGtrecCastBadLoop([]any{alCons(t2, nil)}, subst, 0)
}

// True when a declared type holds a record at the top (directly, nullable, or as a union member), the binder
// positions that reject an implicit cast.
func xaGtrecTopRecP(declt any, subst any) any {
	return xaGtrecTopAnyP([]any{declt}, subst, alSym("rec"), 0)
}

// Explicit-stack test that some member of the types in `stk`, looking through `?` and `or`, is a record (`what`
// `'rec`) or an unchecked map-like actual (`'unchecked`: unknown, bare `map`, or a typed/inferred map).
func xaGtrecTopAnyP(stk any, subst any, what any, n any) any {
	if ((stk == nil) || (n > 256)) {
		return nil
	} else {
		d := xaGtypDeref(alHead(stk), subst)
		if (alEq(what, alSym("rec")) && alTruthy(xaGtrecTermP(d))) {
			return true
		} else if (alEq(what, alSym("unchecked")) &&
			((d == nil) ||
				alEqual(d, "map") ||
				(pairp(d) && (alEqual(alHead(d), "g") || alEqual(alHead(d), "m")) && alEqual(nth(1, d), "map")))) {
			return true
		} else if (pairp(d) && alEqual(alHead(d), "?")) {
			return xaGtrecTopAnyP(alCons(nth(1, d), alTail(stk)), subst, what, (n + 1))
		} else if alTruthy(xaGtypOrP(d)) {
			return xaGtrecTopAnyP(xaAppendFast(nth(1, d), alTail(stk)), subst, what, (n + 1))
		} else {
			return xaGtrecTopAnyP(alTail(stk), subst, what, (n + 1))
		}
	}
}

// True when a bare `map` (or `(? map)`) actual meets a record (or `(? record)`) at a top-level guarded boundary
// (parameter, return or struct field): the runtime predicate checks it, so the gradual cast is allowed there.
func xaGtrecMapBoundaryP(t1 any, t2 any, subst any) any {
	d1 := xaGtypDeref(t1, subst)
	d2 := xaGtypDeref(t2, subst)
	return alAnd(
		(alEqual(d1, "map") ||
			(pairp(d1) && alEqual(alHead(d1), "?") && alEqual(xaGtypDeref(nth(1, d1), subst), "map"))),
		func() any {
			return alAnd(
				alOr(
					xaGtrecTermP(d2),
					func() any {
						return alAnd(
							pairp(d2),
							func() any {
								return alAnd(
									alEqual(alHead(d2), "?"),
									func() any {
										return xaGtrecTermP(xaGtypDeref(nth(1, d2), subst))
									},
								)
							},
						)
					},
				),
				func() any {
					return (xaGtypEffCastBadP(d2, subst) == nil)
				},
			)
		},
	)
}

// True for an actual a record binder cannot accept without a runtime guard: unknown, a bare `map`, or a typed or
// inferred non-record map, also as a nullable or union member.
func xaGtrecUncheckActualP(cval any, subst any) any {
	return alOr(
		(xaGtypDeref(cval, subst) == nil),
		func() any {
			return xaGtrecTopAnyP([]any{cval}, subst, alSym("unchecked"), 0)
		},
	)
}

// Rejects an implicit cast of an unchecked value into a record at an unguarded binder (`let`, `bind`, `setq`):
// only parameters, returns and struct fields carry the runtime guard a cast needs.
func xaGtrecChkBinderCast(cval any, declt any, subst any, what any) any {
	if (alTruthy(xaGtrecTopRecP(declt, subst)) && alTruthy(xaGtrecUncheckActualP(cval, subst))) {
		panic(alCat("Type error: cannot cast an untyped value into (record ...) at a ", alCat(what, "; pass it through a typed function parameter")))
	} else {
		return true
	}
}

// Joins the fields of two closed records: union of keys, a key on one side only (or optional on either) optional,
// field types joined. Returns `(fields . dyn)`.
func xaGtrecJoinClosed(as any, bs any, dyn any, strictP any, acc any) any {
	if ((as == nil) && (bs == nil)) {
		return alCons(reverse(acc), dyn)
	} else if ((bs == nil) ||
		((!(as == nil)) && alTruthy(xaRecStrLt(alHead(alHead(as)), alHead(alHead(bs)))))) {
		return xaGtrecJoinClosed(
			alTail(as),
			bs,
			dyn,
			strictP,
			alCons([]any{alHead(alHead(as)), nil, nth(2, alHead(as))}, acc),
		)
	} else if ((as == nil) || alTruthy(xaRecStrLt(alHead(alHead(bs)), alHead(alHead(as))))) {
		return xaGtrecJoinClosed(
			as,
			alTail(bs),
			dyn,
			strictP,
			alCons([]any{alHead(alHead(bs)), nil, nth(2, alHead(bs))}, acc),
		)
	} else {
		jr := xaGtypJoin2Strict(nth(2, alHead(as)), nth(2, alHead(bs)), dyn, strictP)
		return xaGtrecJoinClosed(
			alTail(as),
			alTail(bs),
			alTail(jr),
			strictP,
			alCons([]any{
				alHead(alHead(as)),
				func() any { if (alTruthy(nth(1, alHead(as))) && alTruthy(nth(1, alHead(bs)))) { return true }; return nil }(),
				alHead(jr),
			}, acc),
		)
	}
}

// Joins the common explicit keys of two records with an open side (keys on one side only drop into the open tail).
func xaGtrecJoinCommon(as any, bs any, dyn any, strictP any, acc any) any {
	if ((as == nil) || (bs == nil)) {
		return alCons(reverse(acc), dyn)
	} else if alTruthy(xaRecStrLt(alHead(alHead(as)), alHead(alHead(bs)))) {
		return xaGtrecJoinCommon(alTail(as), bs, dyn, strictP, acc)
	} else if alTruthy(xaRecStrLt(alHead(alHead(bs)), alHead(alHead(as)))) {
		return xaGtrecJoinCommon(as, alTail(bs), dyn, strictP, acc)
	} else {
		jr := xaGtypJoin2Strict(nth(2, alHead(as)), nth(2, alHead(bs)), dyn, strictP)
		return xaGtrecJoinCommon(
			alTail(as),
			alTail(bs),
			alTail(jr),
			strictP,
			alCons([]any{
				alHead(alHead(as)),
				func() any { if (alTruthy(nth(1, alHead(as))) && alTruthy(nth(1, alHead(bs)))) { return true }; return nil }(),
				alHead(jr),
			}, acc),
		)
	}
}

// Join of two records (Section 4.3): closed with closed over the union of keys; with an open side over the common
// keys, keeping a row only when both rows are the same variable and no key was dropped (a dropped key would let the
// shared row later claim it at another type). Mode is rigid iff both are rigid. Never fails.
func xaGtrecJoinRr(d1 any, d2 any, dyn any, strictP any) any {
	f1 := xaGtrecFlat(d1, alHead(dyn))
	f2 := xaGtrecFlat(d2, alHead(dyn))
	mode := func() any { if (alTruthy(xaGtrecFRigidP(f1)) && alTruthy(xaGtrecFRigidP(f2))) { return xaGtrecRigid() }; return xaGtrecLit() }()
	if ((xaGtrecFOpen(f1) == nil) && (xaGtrecFOpen(f2) == nil)) {
		jr := xaGtrecJoinClosed(xaGtrecFFields(f1), xaGtrecFFields(f2), dyn, strictP, nil)
		return alCons(xaGtrecMk(alHead(jr), nil, nil, mode), alTail(jr))
	} else {
		jr := xaGtrecJoinCommon(xaGtrecFFields(f1), xaGtrecFFields(f2), dyn, strictP, nil)
		r1 := xaGtrecFRow(f1)
		nj := xaListLen(alHead(jr))
		row := func() any {
			if ((!(r1 == nil)) &&
				alEqual(r1, xaGtrecFRow(f2)) &&
				alEqual(nj, xaListLen(xaGtrecFFields(f1))) &&
				alEqual(nj, xaListLen(xaGtrecFFields(f2)))) {
				return r1
			} else {
				return nil
			}
		}()
		return alCons(xaGtrecMk(alHead(jr), true, row, mode), alTail(jr))
	}
}

// Join of a record with any other type: two records join structurally; a record with a map widens to bare `map`;
// with a closed union it joins into the union (as does a record whose fields make a negative effect claim, which
// widening would erase); anything else is gradual `any`, exactly as the map literal a record
// literal replaces joined before Wave-T15 (so `(if c 'streamed (map ':streamed t))` keeps compiling).
func xaGtrecJoin(d1 any, d2 any, dyn any, strictP any) any {
	if (alTruthy(xaGtrecTermP(d1)) && alTruthy(xaGtrecTermP(d2))) {
		return xaGtrecJoinRr(d1, d2, dyn, strictP)
	} else if alTruthy(xaGtrecNegClaimP(
		xaGtrecFFields(
			xaGtrecFlat(
				func() any { if alTruthy(xaGtrecTermP(d1)) { return d1 }; return d2 }(),
				alHead(dyn),
			),
		),
		alHead(dyn),
	)) {
		return alCons(xaGtypMkOrIn([]any{d1, d2}, alHead(dyn)), dyn)
	} else if (alEqual(d1, "map") || alEqual(d2, "map")) {
		return alCons("map", dyn)
	} else if ((pairp(d1) &&
			(alEqual(alHead(d1), "g") || alEqual(alHead(d1), "m")) &&
			alEqual(nth(1, d1), "map")) ||
		(pairp(d2) &&
			(alEqual(alHead(d2), "g") || alEqual(alHead(d2), "m")) &&
			alEqual(nth(1, d2), "map"))) {
		return alCons("map", dyn)
	} else if (alTruthy(xaGtypOrP(d1)) || alTruthy(xaGtypOrP(d2))) {
		return alCons(xaGtypMkOrIn([]any{d1, d2}, alHead(dyn)), dyn)
	} else {
		return alCons(nil, dyn)
	}
}

// Record operation a (builtin-resolved) call name denotes, or nil.
func xaGtrecOpName(hn any) any {
	if alTruthy(xaStrIn(hn, "get", "map-get")) {
		return "get"
	} else if alTruthy(xaStrIn(hn, "get-or", "map-get-or")) {
		return "get-or"
	} else if alTruthy(xaStrIn(hn, "has", "map-has")) {
		return "has"
	} else if alTruthy(xaStrIn(hn, "put", "map-put")) {
		return "put"
	} else if alTruthy(xaStrIn(hn, "del", "map-del")) {
		return "del"
	} else if alTruthy(xaStrIn(hn, "len", "map-len")) {
		return "len"
	} else if alEqual(hn, "map-keys") {
		return "keys"
	} else if alEqual(hn, "map-merge") {
		return "merge"
	} else {
		return nil
	}
}

// Arity each record operation takes.
func xaGtrecOpArity(op any) any {
	if alTruthy(xaStrIn(op, "get", "has", "del", "merge")) {
		return 2
	} else if alTruthy(xaStrIn(op, "get-or", "put")) {
		return 3
	} else {
		return 1
	}
}

// Keyword name a key's type pins (`"sym::host"` -> `":host"`), else nil.
func xaGtrecKeyLit(kt any, subst any) any {
	d := xaGtypDeref(kt, subst)
	if (alTruthy(xaSymLitP(d)) &&
		(alLen(xaSymLitName(d)) > 1) &&
		alEqual(alAt(xaSymLitName(d), 0), 58)) {
		return xaSymLitName(d)
	} else {
		return nil
	}
}

// True for an empty map literal `(make-map)` / `(map)` (unshadowed spelling), the start of a literal chain.
func xaGtrecEmptyMapExprP(e any) any {
	return alAnd(
		pairp(e),
		func() any {
			return alAnd(
				(alTail(e) == nil),
				func() any {
					return alAnd(
						symbolp(alHead(e)),
						func() any {
							return xaStrIn(xaBiName(alStr(alHead(e))), "make-map", "map")
						},
					)
				},
			)
		},
	)
}

// True when a call is a record operation site: a record operation of the right arity whose map argument is a
// record, or the first `put` of a keyword-key literal chain. `user-p` marks a user definition of the name.
func xaGtrecOpSiteP(hn any, argc any, args_orig any, arg_vals any, userP any, subst any) any {
	op := xaGtrecOpName(xaBiName(hn))
	return alAnd(
		(!(op == nil)),
		func() any {
			return alAnd(
				(userP == nil),
				func() any {
					return alAnd(
						alEqual(argc, xaGtrecOpArity(op)),
						func() any {
							return alOr(
								xaGtrecTermP(xaGtypDeref(alHead(arg_vals), subst)),
								func() any {
									return alOr(
										alAnd(
											alEqual(op, "merge"),
											func() any {
												return xaGtrecTermP(xaGtypDeref(nth(1, arg_vals), subst))
											},
										),
										func() any {
											return alAnd(
												alEqual(op, "put"),
												func() any {
													return alAnd(
														pairp(args_orig),
														func() any {
															return alAnd(
																xaGtrecEmptyMapExprP(alHead(args_orig)),
																func() any {
																	return (!(xaGtrecKeyLit(nth(1, arg_vals), subst) == nil))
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

// Raises a record diagnostic inside function `fn`.
func xaGtrecErr(state any, msg any) any {
	panic(alCat("Type error in ", alCat(alVecRef(state, 0), alCat(": ", msg))))
}

// `record has no key :k (declared keys: ...)`.
func xaGtrecNoKey(state any, k any, fields any) any {
	return xaGtrecErr(
		state,
		alCat("record has no key ", alCat(k, alCat(" (declared keys: ", alCat(xaRecJoinKeys(xaRecFieldKeys(fields, nil), ""), ")")))),
	)
}

// Value type of a field read: the field type, nullable when the key is optional.
func xaGtrecReadType(f any) any {
	if alTruthy(nth(1, f)) {
		return nth(2, f)
	} else {
		return xaGtypMkOpt(nth(2, f))
	}
}

// Join of every field's read type plus `acc` (`'none` when nothing joined yet); returns `(type . dyn)`.
func xaGtrecJoinAll(fields any, acc any, dyn any, strictP any) any {
	if (fields == nil) {
		return alCons(func() any { if alEq(acc, alSym("none")) { return "nil" }; return acc }(), dyn)
	} else if alEq(acc, alSym("none")) {
		return xaGtrecJoinAll(alTail(fields), nth(2, alHead(fields)), dyn, strictP)
	} else {
		jr := xaGtypJoin2Strict(acc, nth(2, alHead(fields)), dyn, strictP)
		return xaGtrecJoinAll(alTail(fields), alHead(jr), alTail(jr), strictP)
	}
}

// Keyword names of a closed union of keyword singletons (`(or ':a ':b)`), else nil.
func xaGtrecKeyUnion(kt any, subst any) any {
	d := xaGtypDeref(kt, subst)
	ms := xaSymMembersGen(d)
	if (alTruthy(xaGtypOrP(d)) && pairp(ms)) {
		return xaGtrecLitNames(ms, nil)
	} else {
		return nil
	}
}

// Names of singleton members.
func xaGtrecLitNames(ms any, acc any) any {
	if (ms == nil) {
		return reverse(acc)
	} else {
		return xaGtrecLitNames(alTail(ms), alCons(xaSymLitName(alHead(ms)), acc))
	}
}

// `get` over a union of keys: the join of the named fields' read types; an undeclared member is an error on a
// rigid record and contributes `nil` on a literal one.
func xaGtrecGetUnion(ks any, fv any, acc any, state any, dyn any) any {
	if (ks == nil) {
		return alCons(func() any { if alEq(acc, alSym("none")) { return "nil" }; return acc }(), dyn)
	} else {
		f := xaGtrecField(xaGtrecFFields(fv), alHead(ks))
		tp := func() any {
			if (!(f == nil)) {
				return xaGtrecReadType(f)
			} else if alTruthy(xaGtrecFRigidP(fv)) {
				return xaGtrecNoKey(state, alHead(ks), xaGtrecFFields(fv))
			} else {
				return "nil"
			}
		}()
		jr := func() any { if alEq(acc, alSym("none")) { return alCons(tp, dyn) }; return xaGtypJoin2Strict(acc, tp, dyn, true) }()
		return xaGtrecGetUnion(alTail(ks), fv, alHead(jr), state, alTail(jr))
	}
}

// Types `(get r k)` (Section 4.4).
func xaGtrecOpGet(fv any, kt any, state any, dyn any) any {
	k := xaGtrecKeyLit(kt, alHead(dyn))
	ks := func() any { if (k == nil) { return xaGtrecKeyUnion(kt, alHead(dyn)) }; return nil }()
	fs := xaGtrecFFields(fv)
	if (!(k == nil)) {
		f := xaGtrecField(fs, k)
		if (!(f == nil)) {
			return alCons(xaGtrecReadType(f), dyn)
		} else if alTruthy(xaGtrecFRigidP(fv)) {
			return xaGtrecNoKey(state, k, fs)
		} else {
			return alCons("nil", dyn)
		}
	} else if (!(ks == nil)) {
		return xaGtrecGetUnion(ks, fv, alSym("none"), state, dyn)
	} else if (alTruthy(xaGtrecFOpen(fv)) && alTruthy(alVecRef(state, 10))) {
		return xaGtrecErr(state, "dynamic-key read of an open record is any, rejected under --strict-types")
	} else if alTruthy(xaGtrecFOpen(fv)) {
		return alCons(nil, dyn)
	} else {
		jr := xaGtrecJoinAll(fs, alSym("none"), dyn, alVecRef(state, 10))
		return alCons(xaGtypMkOpt(alHead(jr)), alTail(jr))
	}
}

// Checks that a value of type `vt` fits field type `ft`, returning the updated dyn or nil. `put` and `get-or` carry
// no runtime guard, so an unchecked value never fits a record-typed field, and an unknown one never fits a type
// making an effect claim, a named row or a record inside a container (`xa-gtyp-eff-cast-bad-p`).
func xaGtrecFits(vt any, ft any, dyn any) any {
	d := xaGtypDeref(vt, alHead(dyn))
	if alEqual(d, "__err__") {
		return dyn
	} else if (alTruthy(xaGtrecTopRecP(ft, alHead(dyn))) && alTruthy(xaGtrecUncheckActualP(vt, alHead(dyn)))) {
		return nil
	} else if (d == nil) {
		if alTruthy(xaGtypEffCastBadP(ft, alHead(dyn))) {
			return nil
		} else {
			return dyn
		}
	} else {
		ur := xaGtypCompatOne(vt, ft, dyn)
		if alTruthy(alHead(ur)) {
			return alTail(ur)
		} else {
			return nil
		}
	}
}

// Types `(get-or r k d)` (Section 4.4): presence-based, the default must fit the field's type on a declared record;
// on an inferred literal record (pre-Wave-T15 map code such as a `'not-found` sentinel) the two types join.
func xaGtrecOpGetOr(fv any, kt any, dt any, state any, dyn any) any {
	k := xaGtrecKeyLit(kt, alHead(dyn))
	fs := xaGtrecFFields(fv)
	dd := xaGtypDeref(dt, alHead(dyn))
	sp := alVecRef(state, 10)
	if ((k == nil) && alTruthy(xaGtrecFOpen(fv)) && alTruthy(sp)) {
		return xaGtrecErr(state, "dynamic-key read of an open record is any, rejected under --strict-types")
	} else if (k == nil) {
		if alTruthy(xaGtrecFOpen(fv)) {
			return alCons(nil, dyn)
		} else {
			return xaGtrecJoinAll(fs, dt, dyn, sp)
		}
	} else if (xaGtrecField(fs, k) == nil) {
		if alTruthy(xaGtrecFRigidP(fv)) {
			return xaGtrecNoKey(state, k, fs)
		} else {
			return alCons(dt, dyn)
		}
	} else {
		f := xaGtrecField(fs, k)
		ft := nth(2, f)
		fit := func() any { if alEqual(dd, "nil") { return dyn }; return xaGtrecFits(dt, ft, dyn) }()
		if ((nth(1, f) == nil) && alTruthy(xaGtypJaWashP(dt, ft, alHead(dyn)))) {
			return xaGtypJoin2Strict(xaGtrecReadType(f), dt, dyn, sp)
		} else if ((fit == nil) && (xaGtrecFRigidP(fv) == nil) && (xaGtypEffCastBadP(ft, alHead(dyn)) == nil)) {
			return xaGtypJoin2Strict(xaGtrecReadType(f), dt, dyn, sp)
		} else if (fit == nil) {
			return xaGtrecErr(
				state,
				alCat("default for record key ", alCat(k, alCat(" expects ", alCat(xaGtypFmtEval(ft, alHead(dyn), nil), alCat(", got ", xaGtypFmtEval(dt, alHead(dyn), nil)))))),
			)
		} else if (alEqual(dd, "nil") && (nth(1, f) == nil)) {
			return alCons(xaGtypMkOpt(ft), fit)
		} else {
			return alCons(ft, fit)
		}
	}
}

// `record key :k expects T, got V`.
func xaGtrecBadVal(state any, k any, ft any, vt any, subst any) any {
	return xaGtrecErr(
		state,
		alCat("record key ", alCat(k, alCat(" expects ", alCat(xaGtypFmtEval(ft, subst, nil), alCat(", got ", xaGtypFmtEval(vt, subst, nil)))))),
	)
}

// Checks `put` of value type `vt` into every named key of a rigid record (a literal or a union key).
func xaGtrecPutRigidKeys(ks any, fv any, vt any, state any, dyn any) any {
	if (ks == nil) {
		return dyn
	} else {
		f := xaGtrecField(xaGtrecFFields(fv), alHead(ks))
		if (f == nil) {
			return xaGtrecNoKey(state, alHead(ks), xaGtrecFFields(fv))
		} else {
			d1 := xaGtrecFits(vt, nth(2, f), dyn)
			if (d1 == nil) {
				return xaGtrecBadVal(state, alHead(ks), nth(2, f), vt, alHead(dyn))
			} else {
				return xaGtrecPutRigidKeys(alTail(ks), fv, vt, state, d1)
			}
		}
	}
}

// Map type a literal record widens to once a non-literal key is written: `(map (K join sym) (V join fields))`.
func xaGtrecWidenMap(fs any, kt any, vt any, dyn any, strictP any) any {
	if alTruthy(xaGtrecNegClaimP(fs, alHead(dyn))) {
		panic("Type error: a record whose fields make a negative effect claim cannot widen to a map")
	} else {
		jk := xaGtypJoin2Strict(kt, "sym", dyn, strictP)
		jv := func() any { if alEq(vt, alSym("none")) { return xaGtrecJoinAll(fs, alSym("none"), alTail(jk), strictP) }; return xaGtrecJoinAll(fs, vt, alTail(jk), strictP) }()
		return alCons([]any{"g", "map", []any{alHead(jk), alHead(jv)}}, alTail(jv))
	}
}

// Types `(put r k v)` (Section 4.4): rigid records keep their type and check the value; literal records grow or
// replace the field; a non-literal key widens a literal record to a map.
func xaGtrecOpPut(t0 any, fv any, kt any, vt any, state any, dyn any) any {
	k := xaGtrecKeyLit(kt, alHead(dyn))
	ks := func() any { if (k == nil) { return xaGtrecKeyUnion(kt, alHead(dyn)) }; return []any{k} }()
	pv := xaGtypPrimaryType(vt, alHead(dyn))
	if alTruthy(xaGtrecFRigidP(fv)) {
		if (ks == nil) {
			return xaGtrecErr(
				state,
				alCat("put on a record needs a declared key, got ", xaGtypFmtEval(kt, alHead(dyn), nil)),
			)
		} else {
			return alCons(xaGtypResolveEval(t0, alHead(dyn), nil), xaGtrecPutRigidKeys(ks, fv, pv, state, dyn))
		}
	} else if (!(k == nil)) {
		return alCons(xaGtrecMk(
			xaGtrecFieldPut(xaGtrecFFields(fv), k, true, pv, nil),
			nth(1, fv),
			nth(2, fv),
			nth(3, fv),
		), dyn)
	} else {
		return xaGtrecWidenMap(xaGtrecFFields(fv), kt, pv, dyn, alVecRef(state, 10))
	}
}

// Types `(del r k)` (Section 4.4): a rigid record may drop only an optional declared key; a literal record removes
// the field functionally.
func xaGtrecOpDel(t0 any, fv any, kt any, state any, dyn any) any {
	k := xaGtrecKeyLit(kt, alHead(dyn))
	fs := xaGtrecFFields(fv)
	f := func() any { if (k == nil) { return nil }; return xaGtrecField(fs, k) }()
	if ((k == nil) && alTruthy(xaGtrecFRigidP(fv))) {
		return xaGtrecErr(
			state,
			alCat("del on a record needs a declared key, got ", xaGtypFmtEval(kt, alHead(dyn), nil)),
		)
	} else if (k == nil) {
		return xaGtrecWidenMap(fs, kt, alSym("none"), dyn, alVecRef(state, 10))
	} else if ((f == nil) && alTruthy(xaGtrecFRigidP(fv))) {
		return xaGtrecNoKey(state, k, fs)
	} else if (f == nil) {
		return alCons(t0, dyn)
	} else if (alTruthy(xaGtrecFRigidP(fv)) && alEq(nth(1, f), alSym("has"))) {
		return alCons(xaGtrecMk(xaGtrecFieldPut(fs, k, nil, nth(2, f), nil), nth(1, fv), nth(2, fv), nth(3, fv)), dyn)
	} else if alTruthy(xaGtrecFRigidP(fv)) {
		if alTruthy(nth(1, f)) {
			return xaGtrecErr(state, alCat("cannot delete required record key ", k))
		} else {
			return alCons(xaGtypResolveEval(t0, alHead(dyn), nil), dyn)
		}
	} else {
		return alCons(xaGtrecMk(xaGtrecFieldDel(fs, k, nil), nth(1, fv), nth(2, fv), nth(3, fv)), dyn)
	}
}

// Singleton key types of a field list.
func xaGtrecKeyTypes(fields any, acc any) any {
	if (fields == nil) {
		return reverse(acc)
	} else {
		return xaGtrecKeyTypes(alTail(fields), alCons(xaSymMk(alHead(alHead(fields))), acc))
	}
}

// Types `(map-keys r)`: a closed record lists the closed union of its keys (marked inferred for a literal record,
// so the Wave-T12 open-dispatch rule applies under a catch-all); an open record lists `any`.
func xaGtrecOpKeys(fv any, dyn any) any {
	if alTruthy(xaGtrecFOpen(fv)) {
		return alCons([]any{"g", "list", []any{nil}}, dyn)
	} else if (xaGtrecFFields(fv) == nil) {
		return alCons("nil", dyn)
	} else {
		return alCons([]any{
			"g",
			"list",
			[]any{
				xaGtypMkOrK(
					xaGtrecKeyTypes(xaGtrecFFields(fv), nil),
					func() any { if alTruthy(xaGtrecFRigidP(fv)) { return nil }; return alSym("inf") }(),
				),
			},
		}, dyn)
	}
}

// Merges two closed records' fields (Section 4.4): a key in one side keeps that side's field; in both with a
// required right field takes the right field; with an optional right field joins both value types and is
// required iff it is required in either input.
func xaGtrecMergeClosed(as any, bs any, dyn any, acc any) any {
	if ((as == nil) && (bs == nil)) {
		return alCons(reverse(acc), dyn)
	} else if ((bs == nil) ||
		((!(as == nil)) && alTruthy(xaRecStrLt(alHead(alHead(as)), alHead(alHead(bs)))))) {
		return xaGtrecMergeClosed(alTail(as), bs, dyn, alCons(alHead(as), acc))
	} else if ((as == nil) || alTruthy(xaRecStrLt(alHead(alHead(bs)), alHead(alHead(as))))) {
		return xaGtrecMergeClosed(as, alTail(bs), dyn, alCons(alHead(bs), acc))
	} else if alTruthy(nth(1, alHead(bs))) {
		return xaGtrecMergeClosed(alTail(as), alTail(bs), dyn, alCons(alHead(bs), acc))
	} else {
		jr := xaGtypJoin2Strict(nth(2, alHead(as)), nth(2, alHead(bs)), dyn, true)
		return xaGtrecMergeClosed(
			alTail(as),
			alTail(bs),
			alTail(jr),
			alCons([]any{alHead(alHead(as)), nth(1, alHead(as)), alHead(jr)}, acc),
		)
	}
}

// Types `(map-merge r1 r2)`: two closed records merge per key; anything else widens to `map`.
func xaGtrecOpMerge(t1 any, t2 any, dyn any) any {
	d1 := xaGtypDeref(t1, alHead(dyn))
	d2 := xaGtypDeref(t2, alHead(dyn))
	if (alTruthy(xaGtrecTermP(d1)) &&
		alTruthy(xaGtrecTermP(d2)) &&
		(xaGtrecFOpen(xaGtrecFlat(d1, alHead(dyn))) == nil) &&
		(xaGtrecFOpen(xaGtrecFlat(d2, alHead(dyn))) == nil)) {
		f1 := xaGtrecFlat(d1, alHead(dyn))
		f2 := xaGtrecFlat(d2, alHead(dyn))
		mr := xaGtrecMergeClosed(xaGtrecFFields(f1), xaGtrecFFields(f2), dyn, nil)
		return alCons(xaGtrecMk(
			alHead(mr),
			nil,
			nil,
			func() any { if (alTruthy(xaGtrecFRigidP(f1)) && alTruthy(xaGtrecFRigidP(f2))) { return xaGtrecRigid() }; return xaGtrecLit() }(),
		), alTail(mr))
	} else {
		return xaGtrecMergeWiden(d1, d2, dyn)
	}
}

// `map-merge` result that widens to `map`; a record operand whose fields make a negative effect claim refuses.
func xaGtrecMergeWiden(d1 any, d2 any, dyn any) any {
	if ((alTruthy(xaGtrecTermP(d1)) &&
			alTruthy(xaGtrecNegClaimP(xaGtrecFFields(xaGtrecFlat(d1, alHead(dyn))), alHead(dyn)))) ||
		(alTruthy(xaGtrecTermP(d2)) &&
			alTruthy(xaGtrecNegClaimP(xaGtrecFFields(xaGtrecFlat(d2, alHead(dyn))), alHead(dyn))))) {
		panic("Type error: a record whose fields make a negative effect claim cannot widen to a map")
	} else {
		return alCons("map", dyn)
	}
}

// Type a unification variable binds to for actual `t1`: a closed literal record (inferred from `(map ':k v ...)`)
// widens to `(map sym V)` like the map literal it replaces, so generic code over keyword maps (`(pick (map ':a 1)
// (map ':b 2))`, a fold accumulator) keeps typing as before Wave-T15; declared records and negative claims stay.
func xaGtrecBindWiden(t1 any, subst any) any {
	if (xaGtrecTermP(t1) == nil) {
		return t1
	} else {
		fv := xaGtrecFlat(t1, subst)
		if (alTruthy(xaGtrecFRigidP(fv)) ||
			alTruthy(xaGtrecFOpen(fv)) ||
			alTruthy(xaGtrecNegClaimP(xaGtrecFFields(fv), subst))) {
			return t1
		} else {
			ct := xaGtrecCommonType(xaGtrecFFields(fv), subst, alSym("none"))
			return []any{
				"g",
				"map",
				[]any{"sym", func() any { if alEq(ct, alSym("none")) { return nil }; return ct }()},
			}
		}
	}
}

// Types a record operation site (`xa-gtrec-op-site-p`); returns `(type . dyn)`. The first `put` of a literal
// chain `(map ':k v ...)` starts a closed literal record.
func xaGtrecOp(hn any, args_orig any, arg_vals any, state any, dyn any) any {
	op := xaGtrecOpName(xaBiName(hn))
	t0 := xaGtypDeref(alHead(arg_vals), alHead(dyn))
	if alEqual(op, "merge") {
		return xaGtrecOpMerge(nth(0, arg_vals), nth(1, arg_vals), dyn)
	} else if (alEqual(op, "put") && (xaGtrecTermP(t0) == nil)) {
		return alCons(xaGtrecMk(
			[]any{
				[]any{
					xaGtrecKeyLit(nth(1, arg_vals), alHead(dyn)),
					true,
					xaGtypPrimaryType(nth(2, arg_vals), alHead(dyn)),
				},
			},
			nil,
			nil,
			xaGtrecLit(),
		), dyn)
	} else {
		fv := xaGtrecFlat(t0, alHead(dyn))
		if alEqual(op, "get") {
			return xaGtrecOpGet(fv, nth(1, arg_vals), state, dyn)
		} else if alEqual(op, "get-or") {
			return xaGtrecOpGetOr(fv, nth(1, arg_vals), nth(2, arg_vals), state, dyn)
		} else if alEqual(op, "has") {
			return alCons("bool", dyn)
		} else if alEqual(op, "put") {
			return xaGtrecOpPut(t0, fv, nth(1, arg_vals), nth(2, arg_vals), state, dyn)
		} else if alEqual(op, "del") {
			return xaGtrecOpDel(t0, fv, nth(1, arg_vals), state, dyn)
		} else if alEqual(op, "len") {
			return alCons("i64", dyn)
		} else {
			return xaGtrecOpKeys(fv, dyn)
		}
	}
}

// `has` narrowing (Section 4.4.1): in the true branch of `(has r ':k)` on a local record `r`, an optional `:k`
// becomes required (tagged `'has`, so `del` may still drop it). Returns the narrowed type, or nil when nothing narrows.
func xaGtrecNarrowHas(cur any, k any, subst any) any {
	d := xaGtypDeref(cur, subst)
	if (xaGtrecTermP(d) == nil) {
		return nil
	} else {
		fv := xaGtrecFlat(d, subst)
		f := xaGtrecField(xaGtrecFFields(fv), k)
		if ((f == nil) || alTruthy(nth(1, f))) {
			return nil
		} else {
			return xaGtrecMk(
				xaGtrecFieldPut(xaGtrecFFields(fv), k, alSym("has"), nth(2, f), nil),
				nth(1, fv),
				nth(2, fv),
				nth(3, fv),
			)
		}
	}
}

// Formats the fields of a record for diagnostics (`(:host str) (:timeout :opt i64)`).
func xaGtrecFmtFields(fields any, subst any, acc any) any {
	if (fields == nil) {
		return acc
	} else {
		f := alHead(fields)
		s := alCat("(", alCat(alHead(f), alCat(func() any { if alTruthy(nth(1, f)) { return " " }; return " :opt " }(), alCat(xaGtypFmtEval(nth(2, f), subst, nil), ")"))))
		return xaGtrecFmtFields(
			alTail(fields),
			subst,
			func() any { if alEqual(acc, "") { return s }; return alCat(acc, alCat(" ", s)) }(),
		)
	}
}

// Surface spelling of a record term (`(record (:host str) (:port i64) &open)`).
func xaGtrecFmt(t0 any, subst any) any {
	fv := xaGtrecFlat(t0, subst)
	body := xaGtrecFmtFields(xaGtrecFFields(fv), subst, "")
	tail := func() any {
		if (!(xaGtrecFRow(fv) == nil)) {
			return alCat("&open ", xaGtrecRowName(xaGtrecFRow(fv)))
		} else if alTruthy(xaGtrecFOpen(fv)) {
			return "&open"
		} else {
			return ""
		}
	}()
	return alCat("(record", alCat(func() any { if alEqual(body, "") { return "" }; return alCat(" ", body) }(), alCat(func() any { if alEqual(tail, "") { return "" }; return alCat(" ", tail) }(), ")")))
}

// First field type mismatch between paired actual/expected field types, as a `record key :k expects ...` message.
func xaGtrecWhyPairs(as any, es any, subst any) any {
	if ((as == nil) || (es == nil)) {
		return nil
	} else if alTruthy(xaRecStrLt(alHead(alHead(as)), alHead(alHead(es)))) {
		return xaGtrecWhyPairs(alTail(as), es, subst)
	} else if alTruthy(xaRecStrLt(alHead(alHead(es)), alHead(alHead(as)))) {
		return xaGtrecWhyPairs(as, alTail(es), subst)
	} else if (alHead(xaGtypUnifyLoop([]any{alCons(nth(2, alHead(as)), nth(2, alHead(es)))}, subst)) == nil) {
		return alOr(
			xaGtrecWhy(nth(2, alHead(as)), nth(2, alHead(es)), subst),
			func() any {
				return alCat("record key ", alCat(alHead(alHead(es)), alCat(" expects ", alCat(xaGtypFmtEval(nth(2, alHead(es)), subst, nil), alCat(", got ", xaGtypFmtEval(nth(2, alHead(as)), subst, nil))))))
			},
		)
	} else {
		return xaGtrecWhyPairs(alTail(as), alTail(es), subst)
	}
}

// First required expected field missing from the actual, or an optional one an open actual cannot rule out.
func xaGtrecWhyMissing(missing any, aOpen any) any {
	if (missing == nil) {
		return nil
	} else if alTruthy(nth(1, alHead(missing))) {
		return alCat("record is missing required key ", alHead(alHead(missing)))
	} else if alTruthy(aOpen) {
		return alCat("open record may hold key ", alCat(alHead(alHead(missing)), " at another type"))
	} else {
		return xaGtrecWhyMissing(alTail(missing), aOpen)
	}
}

// First expected required key that is only optional in the actual.
func xaGtrecWhyOptreq(as any, es any) any {
	if ((as == nil) || (es == nil)) {
		return nil
	} else if alTruthy(xaRecStrLt(alHead(alHead(as)), alHead(alHead(es)))) {
		return xaGtrecWhyOptreq(alTail(as), es)
	} else if alTruthy(xaRecStrLt(alHead(alHead(es)), alHead(alHead(as)))) {
		return xaGtrecWhyOptreq(as, alTail(es))
	} else if (alTruthy(nth(1, alHead(es))) && (nth(1, alHead(as)) == nil)) {
		return alCat("optional record key ", alCat(alHead(alHead(as)), alCat(" cannot satisfy required key ", alHead(alHead(es)))))
	} else {
		return xaGtrecWhyOptreq(alTail(as), alTail(es))
	}
}

// Explanation of why actual record `fa` does not fit expected record `fe`, or nil.
func xaGtrecWhyRr(fa any, fe any, subst any) any {
	c := xaGtrecCmp(xaGtrecFFields(fa), xaGtrecFFields(fe), true, nil, nil, nil)
	aOpen := xaGtrecFOpen(fa)
	return alOr(
		xaGtrecWhyOptreq(xaGtrecFFields(fa), xaGtrecFFields(fe)),
		func() any {
			return alOr(
				xaGtrecWhyMissing(nth(3, c), aOpen),
				func() any {
					return alOr(
						func() any { if ((xaGtrecFOpen(fe) == nil) && pairp(nth(2, c))) { return alCat("closed record does not accept key ", alHead(alHead(nth(2, c)))) }; return nil }(),
						func() any {
							return alOr(
								func() any { if ((xaGtrecFOpen(fe) == nil) && alTruthy(aOpen)) { return alCat("open record ", alCat(xaGtrecFmt(xaGtrecOfFlat(fa), subst), " does not fit a closed record")) }; return nil }(),
								func() any {
									return alOr(
										func() any { if (pairp(xaGtrecFRow(fe)) && alEqual(alHead(xaGtrecFRow(fe)), "tp") && pairp(nth(2, c))) { return alCat("row ", alCat(xaGtrecRowName(xaGtrecFRow(fe)), alCat(" is rigid and absorbs no key; got ", alHead(alHead(nth(2, c)))))) }; return nil }(),
										func() any {
											return alOr(
												xaGtrecWhyNegExtra(nth(2, c), subst),
												func() any {
													return xaGtrecWhyPairs(xaGtrecFFields(fa), xaGtrecFFields(fe), subst)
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

// First extra actual field owing a negative effect claim, which an open expected record or row would forget.
func xaGtrecWhyNegExtra(extra any, subst any) any {
	if (extra == nil) {
		return nil
	} else if alTruthy(xaGtypEffClaimNegP(nth(2, alHead(extra)), subst)) {
		return alCat("record key ", alCat(alHead(alHead(extra)), " carries a negative effect claim and cannot be forgotten by an open record or row"))
	} else {
		return xaGtrecWhyNegExtra(alTail(extra), subst)
	}
}

// Explanation of a record-related mismatch between an actual and an expected type (or nil when neither side is a
// record): missing / extra / optional keys, wrong field types, and maps that prove no record key.
func xaGtrecWhy(ta any, te any, subst any) any {
	a := xaGtypDeref(ta, subst)
	e := xaGtypDeref(te, subst)
	if (pairp(e) && alEqual(alHead(e), "?") && alTruthy(xaGtrecTermP(xaGtypDeref(nth(1, e), subst)))) {
		return xaGtrecWhy(a, nth(1, e), subst)
	} else if (alTruthy(xaGtrecTermP(a)) && alTruthy(xaGtrecTermP(e))) {
		return xaGtrecWhyRr(xaGtrecFlat(a, subst), xaGtrecFlat(e, subst), subst)
	} else if (alTruthy(xaGtrecTermP(e)) &&
		pairp(a) &&
		(alEqual(alHead(a), "g") || alEqual(alHead(a), "m")) &&
		alEqual(nth(1, a), "map")) {
		return alCat(xaGtypFmtEval(a, subst, nil), alCat(" does not prove the keys of ", xaGtrecFmt(e, subst)))
	} else if (alTruthy(xaGtrecTermP(a)) &&
		alTruthy(xaGtrecNegClaimP(xaGtrecFFields(xaGtrecFlat(a, subst)), subst))) {
		return alCat("record ", alCat(xaGtrecFmt(a, subst), " carries a negative effect claim and cannot widen to a map"))
	} else {
		return nil
	}
}

// Raises the precise record mismatch message for an actual/expected pair when one applies (prefixed by the
// checker's usual `Type error in <fn>:`), else returns nil so the caller raises its generic mismatch.
func xaGtrecRaiseWhy(state any, ta any, te any, subst any) any {
	w := xaGtrecWhy(ta, te, subst)
	if (w == nil) {
		return nil
	} else {
		return xaGtrecErr(state, w)
	}
}

// Rebinds local `vnm` to its `has`-narrowed record type in `env` (unchanged when nothing narrows).
func xaGtrecNarrowHasEnv(vnm any, k any, env any, dyn any) any {
	hit := xaAvlGet(vnm, alHead(env))
	if (hit == nil) {
		return env
	} else {
		nt := xaGtrecNarrowHas(alTail(hit), k, alHead(dyn))
		if (nt == nil) {
			return env
		} else {
			return xaGtypEnvPut(vnm, nt, env)
		}
	}
}

// True when `fs` does not statically rule out a tag-5 PTW packed-vector / strbuf container.
// local
func xaAirPtwParamFactsOkP(fs any) any {
	if (fs == nil) {
		return true
	} else {
		f := alHead(fs)
		if (alEqual(alStr(f), "fix") || alEqual(alStr(f), "non-ptr")) {
			return nil
		} else if (pairp(f) && alEqual(alStr(alHead(f)), "tag") && pairp(alTail(f)) && (!(nth(1, f) == 5))) {
			return nil
		} else if (pairp(f) && alEqual(alStr(alHead(f)), "kind") && pairp(alTail(f))) {
			k := alStr(nth(1, f))
			if (alEqual(k, "f64-vec") ||
				alEqual(k, "f32-vec") ||
				alEqual(k, "i64-vec") ||
				alEqual(k, "i32-vec") ||
				alEqual(k, "u8-vec") ||
				alEqual(k, "strbuf")) {
				return xaAirPtwParamFactsOkP(alTail(fs))
			} else {
				return nil
			}
		} else {
			return xaAirPtwParamFactsOkP(alTail(fs))
		}
	}
}

// Multi-param PTW helpers shared with `xa_comp_rec.aln`.
func xaAirPtwPickParams(params any, idx any, limit any, acc any) any {
	if ((params == nil) || (limit <= 0)) {
		return reverse(acc)
	} else {
		p := alHead(params)
		if (alEqual(alStr(xaAirVParamType(p)), "val") &&
			alTruthy(xaAirPtwParamFactsOkP(xaAirVParamFacts(p)))) {
			return xaAirPtwPickParams(
				alTail(params),
				alWrap((idx + 1)),
				alWrap((limit - 1)),
				alCons(alCons(idx, xaAirVParamName(p)), acc),
			)
		} else {
			return xaAirPtwPickParams(alTail(params), alWrap((idx + 1)), limit, acc)
		}
	}
}

func xaAirPtwSeedEst(plist any, sk any, acc any) any {
	if (plist == nil) {
		return acc
	} else {
		return xaAirPtwSeedEst(alTail(plist), sk, alPut(acc, alTail(alHead(plist)), sk))
	}
}

// local
func xaAirPtwLocalXfer(insts any, i any, n any, st any) any {
	if (i >= n) {
		return st
	} else {
		ins := xaAirVInstAt(insts, i)
		op := xaAirPwfOp(ins)
		args := xaAirInstArgs(ins)
		dst := xaAirPwfDst(ins)
		if (alEqual(op, "l.copy") || alEqual(op, "h.refine")) {
			v := func() any { if pairp(args) { return xaAirPwfVar(alHead(args)) }; return nil }()
			vk := func() any { if (v == nil) { return nil }; return alGet(st, v) }()
			st1 := func() any {
				if (dst == nil) {
					return st
				} else if (vk == nil) {
					return xaAirPwfKill(st, dst)
				} else {
					return alPut(st, dst, vk)
				}
			}()
			return xaAirPtwLocalXfer(insts, alWrap((i + 1)), n, st1)
		} else if (alEqual(op, "call.rt") && alTruthy(xaAirPtwFbipRtP(xaAirVCalleeName(args)))) {
			fk := xaAirPwfRtKind(xaAirVCalleeName(args))
			v := func() any { if (pairp(args) && pairp(alTail(args))) { return xaAirPwfVar(nth(1, args)) }; return nil }()
			st1 := func() any { if ((!(v == nil)) && alEq(alGet(st, v), fk) && (!(dst == nil))) { return alPut(st, dst, fk) }; return xaAirPtwKillDsts(xaAirInstDsts(ins), st) }()
			return xaAirPtwLocalXfer(insts, alWrap((i + 1)), n, st1)
		} else {
			return xaAirPtwLocalXfer(insts, alWrap((i + 1)), n, xaAirPtwKillDsts(xaAirInstDsts(ins), st))
		}
	}
}

// local
func xaAirPtwLocalPass(rpo any, blocks any, preds any, deadf any, exits any, entrySt any, strictP any) any {
	if (rpo == nil) {
		return exits
	} else {
		b := alHead(rpo)
		if alHas(deadf, b) {
			return xaAirPtwLocalPass(alTail(rpo), blocks, preds, deadf, exits, entrySt, strictP)
		} else {
			blk := alVecRef(blocks, b)
			es := alGet(preds, b)
			bps := xaAirBlkParams(blk)
			st0 := func() any {
				if ((b == 0) && (es == nil)) {
					return entrySt
				} else if (b == 0) {
					return alTail(xaAirPtwJoinEdges(es, exits, bps, entrySt, map[any]any{}, nil, strictP, deadf))
				} else {
					jr := xaAirPtwJoinEdges(es, exits, bps, map[any]any{}, map[any]any{}, true, strictP, deadf)
					return xaAirPtwMergeParams(mapKeys(alTail(jr)), alTail(jr), xaAirPtwKillParams(bps, alHead(jr)))
				}
			}()
			insts := xaAirBlkInsts(blk)
			st1 := xaAirPtwLocalXfer(insts, 0, xaAirVNinsts(insts), st0)
			return xaAirPtwLocalPass(alTail(rpo), blocks, preds, deadf, alPut(exits, b, st1), entrySt, strictP)
		}
	}
}

// local
func xaAirPtwLocalFp(rpo any, blocks any, preds any, deadf any, est any, exits any, prev any, rounds any) any {
	if (rounds <= 0) {
		return nil
	} else {
		nex := xaAirPtwLocalPass(rpo, blocks, preds, deadf, exits, est, (!(prev == nil)))
		if ((!(prev == nil)) && alEqual(nex, prev)) {
			return nex
		} else {
			return xaAirPtwLocalFp(rpo, blocks, preds, deadf, est, nex, nex, alWrap((rounds - 1)))
		}
	}
}

func xaAirPtwLocalSitesOkP(rpo any, blocks any, preds any, deadf any, sites any, plist any, sk any) any {
	est := xaAirPtwSeedEst(plist, sk, map[any]any{})
	ex := xaAirPtwLocalFp(rpo, blocks, preds, deadf, est, map[any]any{}, nil, 8)
	return alAnd((!(ex == nil)), func() any { return xaAirPtwSitesOkP(sites, ex) })
}

// Emit chained `(tag==5, subtag==sub, rt_w1d_vec_writable)` guard blocks for each `(pidx . _)` in `plist`.
func xaAirPtwWrapChecks(plist any, k any, bid any, wvs any, sub any, fbref any, acc any) any {
	if (plist == nil) {
		return reverse(acc)
	} else {
		vp := nth(alHead(alHead(plist)), wvs)
		ks := func() any { if (k == 0) { return "" }; return alCat("_", alStr(k)) }()
		nxt := func() any { if (alTail(plist) == nil) { return "ptw_go" }; return alCat("ptw_tg_", alStr(alWrap((k + 1)))) }()
		vVb := alCat("ptw_vb", ks)
		vT := alCat("ptw_t", ks)
		vTc := alCat("ptw_tc", ks)
		vH := alCat("ptw_h", ks)
		vSt := alCat("ptw_st", ks)
		vHc := alCat("ptw_hc", ks)
		vOb := alCat("ptw_ob", ks)
		vOw := alCat("ptw_ow", ks)
		vOc := alCat("ptw_oc", ks)
		bTg := xaAirMkBlk(
			bid,
			alCat("ptw_tg", ks),
			nil,
			xaAirListToVec(
				[]any{
					xaAirMkInst([]any{[]any{vVb, "i64"}}, "l.val.bits", []any{vp}, nil, nil, nil),
					xaAirMkInst(
						[]any{[]any{vT, "i64"}},
						"l.and",
						[]any{[]any{alSym("var"), vVb}, []any{alSym("imm-i"), 7}},
						nil,
						nil,
						nil,
					),
					xaAirMkInst(
						[]any{[]any{vTc, "b1"}},
						"l.eq",
						[]any{[]any{alSym("var"), vT}, []any{alSym("imm-i"), 5}},
						nil,
						nil,
						nil,
					),
				},
			),
			xaAirMkTerm(
				"br",
				[]any{[]any{alSym("var"), vTc}, []any{alSym("blk-ref"), alCat("ptw_hd", ks), nil}, fbref},
				nil,
				nil,
			),
			nil,
		)
		bHd := xaAirMkBlk(
			alWrap((bid + 1)),
			alCat("ptw_hd", ks),
			nil,
			xaAirListToVec(
				[]any{
					xaAirMkInst(
						[]any{[]any{vH, "i64"}},
						"l.load",
						[]any{[]any{alSym("imm-type"), "i64"}, vp, []any{alSym("imm-i"), -5}},
						nil,
						nil,
						nil,
					),
					xaAirMkInst(
						[]any{[]any{vSt, "i64"}},
						"l.and",
						[]any{[]any{alSym("var"), vH}, []any{alSym("imm-i"), 248}},
						nil,
						nil,
						nil,
					),
					xaAirMkInst(
						[]any{[]any{vHc, "b1"}},
						"l.eq",
						[]any{[]any{alSym("var"), vSt}, []any{alSym("imm-i"), sub}},
						nil,
						nil,
						nil,
					),
				},
			),
			xaAirMkTerm(
				"br",
				[]any{[]any{alSym("var"), vHc}, []any{alSym("blk-ref"), alCat("ptw_ow", ks), nil}, fbref},
				nil,
				nil,
			),
			nil,
		)
		bOw := xaAirMkBlk(
			alWrap((bid + 2)),
			alCat("ptw_ow", ks),
			nil,
			xaAirListToVec(
				[]any{
					xaAirMkInst(
						[]any{[]any{vOb, "i64"}},
						"l.sub",
						[]any{[]any{alSym("var"), vVb}, []any{alSym("imm-i"), 5}},
						nil,
						nil,
						nil,
					),
					xaAirMkInst(
						[]any{[]any{vOw, "i64"}},
						"call.rt",
						[]any{[]any{alSym("imm-sym"), "rt_w1d_vec_writable"}, []any{alSym("var"), vOb}},
						nil,
						nil,
						nil,
					),
					xaAirMkInst(
						[]any{[]any{vOc, "b1"}},
						"l.ne",
						[]any{[]any{alSym("var"), vOw}, []any{alSym("imm-i"), 0}},
						nil,
						nil,
						nil,
					),
				},
			),
			xaAirMkTerm(
				"br",
				[]any{[]any{alSym("var"), vOc}, []any{alSym("blk-ref"), nxt, nil}, fbref},
				nil,
				nil,
			),
			nil,
		)
		return xaAirPtwWrapChecks(
			alTail(plist),
			alWrap((k + 1)),
			alWrap((bid + 3)),
			wvs,
			sub,
			fbref,
			alCons(bOw, alCons(bHd, alCons(bTg, acc))),
		)
	}
}

// True when any callee in `cs` is an external tailcall or reaches a candidate already in `ext-tc`.
// local
func xaAirPtwHasExtTcP(cs any, cands any, roFns any, extTc any) any {
	if (cs == nil) {
		return nil
	} else {
		c := alHead(cs)
		tag := alHead(c)
		cn := alHead(alTail(c))
		if (alHas(extTc, cn) || (alEq(tag, alSym("tc")) && (!(alHas(cands, cn))) && (!(alHas(roFns, cn))))) {
			return true
		} else {
			return xaAirPtwHasExtTcP(alTail(cs), cands, roFns, extTc)
		}
	}
}

// One fixpoint pass marking candidates in `ks` that can exit via an external `tailcall`.
// local
func xaAirPtwExtTcStep(ks any, cands any, roFns any, extTc any, chg any) any {
	if (ks == nil) {
		return alCons(extTc, chg)
	} else {
		nm := alHead(ks)
		if alHas(extTc, nm) {
			return xaAirPtwExtTcStep(alTail(ks), cands, roFns, extTc, chg)
		} else {
			r := alGet(cands, nm)
			if alTruthy(xaAirPtwHasExtTcP(alVecRef(r, 5), cands, roFns, extTc)) {
				return xaAirPtwExtTcStep(alTail(ks), cands, roFns, alPut(extTc, nm, true), true)
			} else {
				return xaAirPtwExtTcStep(alTail(ks), cands, roFns, extTc, chg)
			}
		}
	}
}

// Compute the closed set of candidates in `cands` that may transitively exit via an external `tailcall` (fails closed).
func xaAirPtwExtTcSet(cands any, roFns any, extTc any, rounds any) any {
	if (rounds <= 0) {
		return cands
	} else {
		pr := xaAirPtwExtTcStep(mapKeys(cands), cands, roFns, extTc, nil)
		if alTruthy(alTail(pr)) {
			return xaAirPtwExtTcSet(cands, roFns, alHead(pr), alWrap((rounds - 1)))
		} else {
			return alHead(pr)
		}
	}
}

// Collect all parameter and instruction destination names in `blocks` into map `taken` for fresh SSA naming.
// local
func xaAirBrsTakenInsts(insts any, i int64, n int64, taken any) any {
	if (i >= n) {
		return taken
	} else {
		ds := xaAirInstDsts(xaAirVInstAt(insts, i))
		return xaAirBrsTakenInsts(
			insts,
			alWrap((i + 1)),
			n,
			func() any { if pairp(ds) { return xaAirBrsTakenParams(ds, taken) }; return taken }(),
		)
	}
}

// Collect all block parameter and instruction destination names across `blocks[i..nb-1]`.
// local
func xaAirBrsTakenBlks(blocks any, i int64, nb int64, taken any) any {
	if (i >= nb) {
		return taken
	} else {
		blk := alVecRef(blocks, i)
		t1 := xaAirBrsTakenParams(xaAirBlkParams(blk), taken)
		insts := xaAirBlkInsts(blk)
		return xaAirBrsTakenBlks(
			blocks,
			alWrap((i + 1)),
			nb,
			xaAirBrsTakenInsts(insts, 0, xaAirVNinsts(insts), t1),
		)
	}
}

// Insert block parameter names into `taken`.
// local
func xaAirBrsTakenParams(ps any, taken any) any {
	if (ps == nil) {
		return taken
	} else {
		return xaAirBrsTakenParams(alTail(ps), alPut(taken, xaAirVDstName(alHead(ps)), true))
	}
}

// Build a map from block name to block vector for `blocks[i..nb-1]`.
// local
func xaAirBrsBlkMap(blocks any, i int64, nb int64, m any) any {
	if (i >= nb) {
		return m
	} else {
		blk := alVecRef(blocks, i)
		return xaAirBrsBlkMap(blocks, alWrap((i + 1)), nb, alPut(m, xaAirBlkName(blk), blk))
	}
}

// Pick a fresh SSA name `brc_<k>` not in `taken`: returns `(name k1 taken1)`.
// local
func xaAirBrsFresh(k int64, taken any) any {
	nm := alCat("brc_", alStr(k))
	if alHas(taken, nm) {
		return xaAirBrsFresh(alWrap((k + 1)), taken)
	} else {
		return []any{nm, alWrap((k + 1)), alPut(taken, nm, true)}
	}
}

// True when `op` is a valid typed operand for an `l.select` arm of type `ty` (`val` or `i64`).
// local
func xaAirBrsArmOkP(op any, ty any) any {
	tag := xaAirVOpTag(op)
	if alEq(tag, alSym("var")) {
		return true
	} else if alEqual(ty, "i64") {
		return alEq(tag, alSym("imm-i"))
	} else if alEqual(ty, "val") {
		return (alEq(tag, alSym("imm-nil")) || alEq(tag, alSym("imm-t")))
	} else {
		return nil
	}
}

// True when `ins` is a pure zero-effect scalar `h.const` (`(i N)`, `nil`, or `t`) safe to hoist into a dominating `br`.
// local
func xaAirBrsSimpleConstP(ins any) any {
	op := xaAirOptLicmOpstr(xaAirInstOp(ins))
	dsts := xaAirInstDsts(ins)
	args := xaAirInstArgs(ins)
	return alAnd(
		alEqual(op, "h.const"),
		func() any {
			return alAnd(
				(xaAirInstAttrs(ins) == nil),
				func() any {
					return alAnd(
						pairp(dsts),
						func() any {
							return alAnd(
								(alTail(dsts) == nil),
								func() any {
									return alAnd(
										pairp(args),
										func() any {
											return alAnd(
												(alTail(args) == nil),
												func() any {
													return func() any {
														tag := xaAirVOpTag(alHead(args))
														return (alEq(tag, alSym("imm-i")) || alEq(tag, alSym("imm-nil")) || alEq(tag, alSym("imm-t")))
													}()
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

// Replace occurrences of `(var old-nm)` with `(var new-nm)` across jump argument list `args`.
// local
func xaAirBrsSubstArgs(args any, oldNm any, newNm any, acc any) any {
	if (args == nil) {
		return reverse(acc)
	} else {
		a := alHead(args)
		return xaAirBrsSubstArgs(
			alTail(args),
			oldNm,
			newNm,
			alCons(func() any { if (alTruthy(xaAirOptLicmVarP(a)) && alEqual(xaAirVOpArg1(a), oldNm)) { return []any{alSym("var"), newNm} }; return a }(), acc),
		)
	}
}

// Count occurrences of `(var nm)` inside operand list `ops` (Stage-0 tail-only worklist).
// local
func xaAirBrsCountInOps(ops any, nm any, acc int64) int64 {
	if (ops == nil) {
		return acc
	} else {
		a := alHead(ops)
		t0 := xaAirVOpTag(a)
		if (alEq(t0, alSym("var")) && alEqual(xaAirVOpArg1(a), nm)) {
			return xaAirBrsCountInOps(alTail(ops), nm, alWrap((acc + 1)))
		} else if alEq(t0, alSym("blk-ref")) {
			return xaAirBrsCountInOps(xaAppendFast(nth(2, a), alTail(ops)), nm, acc)
		} else if alEq(t0, alSym("sw-arm")) {
			return xaAirBrsCountInOps(alCons(nth(2, a), alTail(ops)), nm, acc)
		} else {
			return xaAirBrsCountInOps(alTail(ops), nm, acc)
		}
	}
}

// Accumulate total SSA variable use counts across operand list `ops` into `uses-m` (Stage-0 tail-only worklist).
// local
func xaAirBrsAddUsesOps(ops any, usesM any) any {
	if (ops == nil) {
		return usesM
	} else {
		a := alHead(ops)
		t0 := xaAirVOpTag(a)
		if alEq(t0, alSym("var")) {
			nm := xaAirVOpArg1(a)
			c := alGet(usesM, nm)
			return xaAirBrsAddUsesOps(
				alTail(ops),
				alPut(usesM, nm, func() any { if (c == nil) { return 1 }; return alWrap((c + 1)) }()),
			)
		} else if alEq(t0, alSym("blk-ref")) {
			return xaAirBrsAddUsesOps(xaAppendFast(nth(2, a), alTail(ops)), usesM)
		} else if alEq(t0, alSym("sw-arm")) {
			return xaAirBrsAddUsesOps(alCons(nth(2, a), alTail(ops)), usesM)
		} else {
			return xaAirBrsAddUsesOps(alTail(ops), usesM)
		}
	}
}

// Accumulate SSA variable uses across instructions `insts[i..n-1]`.
// local
func xaAirBrsAddUsesInsts(insts any, i int64, n int64, usesM any) any {
	if (i >= n) {
		return usesM
	} else {
		return xaAirBrsAddUsesInsts(
			insts,
			alWrap((i + 1)),
			n,
			xaAirBrsAddUsesOps(xaAirInstArgs(xaAirVInstAt(insts, i)), usesM),
		)
	}
}

// Build a function-wide map from SSA variable name to total use count across `blocks[i..nb-1]`.
// local
func xaAirBrsCountUsesBlks(blocks any, i int64, nb int64, usesM any) any {
	if (i >= nb) {
		return usesM
	} else {
		blk := alVecRef(blocks, i)
		insts := xaAirBlkInsts(blk)
		u1 := xaAirBrsAddUsesInsts(insts, 0, xaAirVNinsts(insts), usesM)
		tm := xaAirBlkTerm(blk)
		return xaAirBrsCountUsesBlks(
			blocks,
			alWrap((i + 1)),
			nb,
			func() any { if (tm == nil) { return u1 }; return xaAirBrsAddUsesOps(xaAirTermArgs(tm), u1) }(),
		)
	}
}

// Resolve branch target `bref` through at most one 0-param non-handler empty or 1-const `(jump J ...)` block,
// refusing to bypass any 1-const block whose defined SSA value is referenced outside its own jump args.
// Returns `(target-name hoisted-insts jump-args k1 taken1)`.
// local
func xaAirBrsResolveArm(bref any, blkName any, bmap any, usesM any, k int64, taken any) any {
	tgt := nth(1, bref)
	args := nth(2, bref)
	b := func() any { if ((args == nil) && (!(alEqual(tgt, blkName)))) { return alGet(bmap, tgt) }; return nil }()
	tm := func() any { if (b == nil) { return nil }; return xaAirBlkTerm(b) }()
	tas := func() any { if (tm == nil) { return nil }; return xaAirTermArgs(tm) }()
	if ((!(b == nil)) &&
		(xaAirBlkParams(b) == nil) &&
		(!(alTruthy(xaAirOptTagsHasP(xaAirBlkAttrs(b), "handler")))) &&
		(!(tm == nil)) &&
		alEqual(xaAirOptLicmOpstr(xaAirTermOp(tm)), "jump") &&
		pairp(tas) &&
		(alTail(tas) == nil) &&
		pairp(alHead(tas)) &&
		alEq(alHead(alHead(tas)), alSym("blk-ref")) &&
		(!(alEqual(nth(1, alHead(tas)), tgt))) &&
		(!(alEqual(nth(1, alHead(tas)), blkName)))) {
		jref := alHead(tas)
		jnm := nth(1, jref)
		jargs := nth(2, jref)
		insts := xaAirBlkInsts(b)
		ni := xaAirVNinsts(insts)
		if (ni == 0) {
			return []any{jnm, nil, jargs, k, taken}
		} else if ((ni == 1) && alTruthy(xaAirBrsSimpleConstP(xaAirVInstAt(insts, 0)))) {
			ins0 := xaAirVInstAt(insts, 0)
			d0 := alHead(xaAirInstDsts(ins0))
			oldNm := xaAirVDstName(d0)
			totU := func() any {
				u := alGet(usesM, oldNm)
				if (u == nil) {
					return 0
				} else {
					return u
				}
			}()
			jU := xaAirBrsCountInOps(jargs, oldNm, 0)
			if (!(totU == jU)) {
				return []any{tgt, nil, args, k, taken}
			} else {
				fr := xaAirBrsFresh(k, taken)
				nm := nth(0, fr)
				cins := xaAirMkInst(
					[]any{alCons(nm, alTail(d0))},
					"h.const",
					xaAirInstArgs(ins0),
					xaAirInstFacts(ins0),
					xaAirInstSrc(ins0),
					nil,
				)
				nargs := xaAirBrsSubstArgs(jargs, oldNm, nm, nil)
				return []any{jnm, []any{cins}, nargs, nth(1, fr), nth(2, fr)}
			}
		} else {
			return []any{tgt, nil, args, k, taken}
		}
	} else {
		return []any{tgt, nil, args, k, taken}
	}
}

// True when `fs` is a single `fix` fact list (`'(fix)` or `'("fix")`).
// local
func xaAirBrsFixOnlyP(fs any) any {
	return (pairp(fs) && (alTail(fs) == nil) && alEqual(alStr(alHead(fs)), "fix"))
}

// True when `op` is a `var` in `fix-m` (freshly hoisted `h.const (i N)` with `fix` fact).
// local
func xaAirBrsIsFixOpP(op any, fixM any) any {
	return alAnd(xaAirOptLicmVarP(op), func() any { return alHas(fixM, xaAirVOpArg1(op)) })
}

// Record hoisted `(h.const (i N))` var names into `fix-m` so `l.select` safely preserves `(facts fix)`.
// local
func xaAirBrsMarkFix(cinsts any, fixM any) any {
	if (cinsts == nil) {
		return fixM
	} else {
		ins := alHead(cinsts)
		a0 := alHead(xaAirInstArgs(ins))
		nm := xaAirVDstName(alHead(xaAirInstDsts(ins)))
		return xaAirBrsMarkFix(
			alTail(cinsts),
			func() any { if (alEq(xaAirVOpTag(a0), alSym("imm-i")) && alTruthy(xaAirVHasFactP(xaAirInstFacts(ins), "fix"))) { return alPut(fixM, nm, true) }; return fixM }(),
		)
	}
}

// Match `(tps, targs, fargs)` of a same-target `br cond (T targs) (T fargs)` into `(sels rargs k taken)` or nil.
// local
func xaAirBrsMatch(condOp any, tps any, targs any, fargs any, ndiff int64, k int64, taken any, fixM any, sels any, rargs any) any {
	if ((tps == nil) && (targs == nil) && (fargs == nil)) {
		return []any{reverse(sels), reverse(rargs), k, taken}
	} else if ((tps == nil) || (targs == nil) || (fargs == nil)) {
		return nil
	} else if alEqual(alHead(targs), alHead(fargs)) {
		return xaAirBrsMatch(
			condOp,
			alTail(tps),
			alTail(targs),
			alTail(fargs),
			ndiff,
			k,
			taken,
			fixM,
			sels,
			alCons(alHead(targs), rargs),
		)
	} else if (ndiff >= 2) {
		return nil
	} else {
		p := alHead(tps)
		ty := xaAirOptLicmOpstr(nth(1, p))
		pfs := func() any { if (xaListLen(p) >= 3) { return nth(2, p) }; return nil }()
		ta := alHead(targs)
		fa := alHead(fargs)
		bothFix := alAnd(
			alEqual(ty, "val"),
			func() any {
				return alAnd(xaAirBrsIsFixOpP(ta, fixM), func() any { return xaAirBrsIsFixOpP(fa, fixM) })
			},
		)
		factsOk := alOr(
			(pfs == nil),
			func() any {
				return alAnd(bothFix, func() any { return xaAirBrsFixOnlyP(pfs) })
			},
		)
		if (alTruthy(factsOk) &&
			(alEqual(ty, "val") || alEqual(ty, "i64")) &&
			alTruthy(xaAirBrsArmOkP(ta, ty)) &&
			alTruthy(xaAirBrsArmOkP(fa, ty))) {
			fr := xaAirBrsFresh(k, taken)
			nm := nth(0, fr)
			sfs := func() any { if alTruthy(bothFix) { return []any{"fix"} }; return nil }()
			ins := xaAirMkInst([]any{[]any{nm, ty}}, "l.select", []any{condOp, ta, fa}, sfs, nil, nil)
			return xaAirBrsMatch(
				condOp,
				alTail(tps),
				alTail(targs),
				alTail(fargs),
				alWrap((ndiff + 1)),
				nth(1, fr),
				nth(2, fr),
				fixM,
				alCons(ins, sels),
				alCons([]any{alSym("var"), nm}, rargs),
			)
		} else {
			return nil
		}
	}
}

// Append a small list of `h.const`/`l.select` instructions onto `insts` (vector).
// local
func xaAirBrsAppendInsts(insts any, extra any) any {
	if (extra == nil) {
		return insts
	} else {
		n := xaAirVNinsts(insts)
		lst := xaAirBrsInstsToList(insts, 0, n, nil)
		return xaAirListToVec(xaAppendFast(lst, extra))
	}
}

// Convert instruction vector `insts[i..n-1]` into a list.
// local
func xaAirBrsInstsToList(insts any, i int64, n int64, acc any) any {
	if (i >= n) {
		return reverse(acc)
	} else {
		return xaAirBrsInstsToList(insts, alWrap((i + 1)), n, alCons(xaAirVInstAt(insts, i), acc))
	}
}

// Rewrite same-target and 1-const-diamond `(br c T E)` blocks in `blocks[i..nb-1]` to `l.select` + `(jump (J r...))`.
// Same-target `(br c T T)` folds directly to `T` without bypassing `T` (preserving SSA defs inside `T`).
// local
func xaAirBrsRewriteBlks(blocks any, i int64, nb int64, bmap any, usesM any, k int64, taken any, acc any, changed any) any {
	if (i >= nb) {
		return alCons(changed, xaAirListToVec(reverse(acc)))
	} else {
		blk := alVecRef(blocks, i)
		bnm := xaAirBlkName(blk)
		term := xaAirBlkTerm(blk)
		targs := func() any { if (term == nil) { return nil }; return xaAirTermArgs(term) }()
		isBr := alAnd(
			(!(term == nil)),
			func() any {
				return alAnd(
					alEqual(xaAirOptLicmOpstr(xaAirTermOp(term)), "br"),
					func() any {
						return alAnd(
							(xaListLen(targs) == 3),
							func() any {
								return alAnd(
									xaAirOptLicmVarP(nth(0, targs)),
									func() any {
										return (pairp(nth(1, targs)) &&
											alEq(alHead(nth(1, targs)), alSym("blk-ref")) &&
											pairp(nth(2, targs)) &&
											alEq(alHead(nth(2, targs)), alSym("blk-ref")))
									},
								)
							},
						)
					},
				)
			},
		)
		rawSame := alAnd(isBr, func() any { return alEqual(nth(1, nth(1, targs)), nth(1, nth(2, targs))) })
		r1 := func() any {
			if (!alTruthy(isBr)) {
				return nil
			} else if alTruthy(rawSame) {
				return []any{nth(1, nth(1, targs)), nil, nth(2, nth(1, targs)), k, taken}
			} else {
				return xaAirBrsResolveArm(nth(1, targs), bnm, bmap, usesM, k, taken)
			}
		}()
		r2 := func() any {
			if (!alTruthy(isBr)) {
				return nil
			} else if alTruthy(rawSame) {
				return []any{nth(1, nth(2, targs)), nil, nth(2, nth(2, targs)), k, taken}
			} else {
				return xaAirBrsResolveArm(nth(2, targs), bnm, bmap, usesM, nth(3, r1), nth(4, r1))
			}
		}()
		sameJ := alAnd(
			isBr,
			func() any {
				return (alEqual(nth(0, r1), nth(0, r2)) && (!(alEqual(nth(0, r1), bnm))))
			},
		)
		tblk := func() any { if alTruthy(sameJ) { return alGet(bmap, nth(0, r1)) }; return nil }()
		tblkOk := ((!(tblk == nil)) && (!(alTruthy(xaAirOptTagsHasP(xaAirBlkAttrs(tblk), "handler")))))
		fixM := func() any { if (!alTruthy(tblkOk)) { return map[any]any{} }; return xaAirBrsMarkFix(nth(1, r2), xaAirBrsMarkFix(nth(1, r1), map[any]any{})) }()
		m := func() any {
			if (!alTruthy(tblkOk)) {
				return nil
			} else {
				return xaAirBrsMatch(
					nth(0, targs),
					xaAirBlkParams(tblk),
					nth(2, r1),
					nth(2, r2),
					0,
					nth(3, r2),
					nth(4, r2),
					fixM,
					nil,
					nil,
				)
			}
		}()
		if (m == nil) {
			return xaAirBrsRewriteBlks(
				blocks,
				alWrap((i + 1)),
				nb,
				bmap,
				usesM,
				k,
				taken,
				alCons(blk, acc),
				changed,
			)
		} else {
			extra := xaAppendFast(nth(1, r1), xaAppendFast(nth(1, r2), nth(0, m)))
			ninsts := xaAirBrsAppendInsts(xaAirBlkInsts(blk), extra)
			nterm := xaAirOptLoopJump([]any{alSym("blk-ref"), nth(0, r1), nth(1, m)})
			nblk := xaAirMkBlk(xaAirBlkId(blk), bnm, xaAirBlkParams(blk), ninsts, nterm, xaAirBlkAttrs(blk))
			return xaAirBrsRewriteBlks(
				blocks,
				alWrap((i + 1)),
				nb,
				bmap,
				usesM,
				nth(2, m),
				nth(3, m),
				alCons(nblk, acc),
				true,
			)
		}
	}
}

// Fast O(nb) zero-allocation pre-check: true iff `blocks[i..nb-1]` contains at least one `br` terminator.
// local
func xaAirBrsHasBrP(blocks any, i int64, nb int64) bool {
	if (i >= nb) {
		return nil
	} else {
		tm := xaAirBlkTerm(alVecRef(blocks, i))
		if ((!(tm == nil)) && alEqual(xaAirOptLicmOpstr(xaAirTermOp(tm)), "br")) {
			return true
		} else {
			return xaAirBrsHasBrP(blocks, alWrap((i + 1)), nb)
		}
	}
}

// Bounded fixpoint driver collapsing cascading same-target and 1-const-diamond branches to `l.select` + `jump`.
// local
func xaAirOptBrSelectLoop(fn any, rem int64, anyChg any) any {
	blocks := xaAirFnBlocks(fn)
	nb := alLen(blocks)
	if ((rem <= 0) || (nb < 2) || (!(alTruthy(xaAirBrsHasBrP(blocks, 0, nb))))) {
		return alCons(anyChg, fn)
	} else {
		bmap := xaAirBrsBlkMap(blocks, 0, nb, map[any]any{})
		usesM := xaAirBrsCountUsesBlks(blocks, 0, nb, map[any]any{})
		taken := xaAirBrsTakenBlks(blocks, 0, nb, xaAirBrsTakenParams(xaAirFnParams(fn), map[any]any{}))
		res := xaAirBrsRewriteBlks(blocks, 0, nb, bmap, usesM, 0, taken, nil, nil)
		if alTruthy(alHead(res)) {
			return xaAirOptBrSelectLoop(
				xaAirOptLCfgDce(xaAirOptRebuildFn(fn, alTail(res))),
				alWrap((rem - 1)),
				true,
			)
		} else {
			return alCons(anyChg, fn)
		}
	}
}

// Same-target and 1-const-diamond `br` -> `l.select` + `jump` if-conversion so `cmp + l.select` fuses to `cmovcc`/`csel`/`select`.
func xaAirOptBrSelectFn(fn any) any {
	r1 := xaAirOptBrSelectLoop(fn, 6, nil)
	if (!alTruthy(alHead(r1))) {
		return alTail(r1)
	} else {
		return alTail(xaAirOptBrSelectLoop(xaAirOptLFnCore(alTail(r1)), 2, nil))
	}
}

// Regression test for `xa-air-opt-br-select-fn` 1-const-diamond if-conversion, `(facts fix)` preservation,
// and SSA dominance preservation on same-target `(br c arm arm)` where `arm` defines a value used in `join`.
func xaAirOptStR1BrsCheck() any {
	src := alCat("(air-module r1_brs_st\n", "  (func f_brs ((b i64)) -> (val)\n", "    (block entry ((b i64)) (= (c b1) (l.eq b (i 0))) (br c thn els))\n", "    (block thn () (= (v1 val) (h.const (i 1000)) (facts fix)) (jump join v1))\n", "    (block els () (= (v2 val) (h.const (i 1800)) (facts fix)) (jump join v2))\n", "    (block join ((r val (fix))) (ret r)))\n", "  (func f_brs_dom ((b i64)) -> (val)\n", "    (block entry ((b i64)) (= (c b1) (l.eq b (i 0))) (br c arm arm))\n", "    (block arm () (= (x val) (h.const (i 1000)) (facts fix)) (jump join))\n", "    (block join () (ret x))))\n")
	pr := xaAirParseStr(src)
	m0 := func() any { if alTruthy(xaAirErrP(pr)) { return nil }; return alTail(pr) }()
	fn0 := func() any { if (m0 == nil) { return nil }; return xaAirOptStFindFn(m0, "f_brs") }()
	fn1 := func() any { if (fn0 == nil) { return nil }; return xaAirOptBrSelectFn(fn0) }()
	fd0 := func() any { if (m0 == nil) { return nil }; return xaAirOptStFindFn(m0, "f_brs_dom") }()
	fd1 := func() any { if (fd0 == nil) { return nil }; return xaAirOptBrSelectFn(fd0) }()
	m1 := func() any { if ((fn1 == nil) || (fd1 == nil)) { return nil }; return xaAirMkMod(xaAirModName(m0), xaAirModData(m0), []any{fn1, fd1}, xaAirModAttrs(m0)) }()
	return xaAirOptStCheck(
		alAnd(
			(!(m1 == nil)),
			func() any {
				return alAnd(
					alHead(xaAirVerifyModOpts(m1, true)),
					func() any {
						return ((xaAirOptStCountOp(fn1, "l.select") == 1) &&
							(alLen(xaAirFnBlocks(fn1)) == 1) &&
							(xaAirOptStCountOp(fd1, "h.const") == 1))
					},
				)
			},
		),
		"r1-brs-const-diamond-fix",
	)
}

