// [Alien pure view (go) | 55 fns, 0 structs | 2 effectful]
package alien

// Alien semantics helpers used below
type AlSym string

type AlPair struct {
	Head any
	Tail any
}

func alSym(s string) AlSym { return AlSym(s) }
func alTruthy(x any) bool { return x != nil && x != false } // only nil is false (0, "", [] are true)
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

// Recognizes parameterized `vec` heads (bare, `!` unique, `&` borrowed) whose 3-element form carries a length slot.
func xalT21VecHeadP(hs string) bool {
	return (alEqual(hs, "vec") || alEqual(hs, "!vec") || alEqual(hs, "&vec"))
}

// Recognizes the five packed length-indexed vector heads in bare, `!` unique, and `&` borrowed spellings.
func xalT21LenvecHeadP(hs string) bool {
	return (alEqual(hs, "f64-vec") ||
		alEqual(hs, "i64-vec") ||
		alEqual(hs, "f32-vec") ||
		alEqual(hs, "i32-vec") ||
		alEqual(hs, "u8-vec") ||
		alEqual(hs, "!f64-vec") ||
		alEqual(hs, "!i64-vec") ||
		alEqual(hs, "!f32-vec") ||
		alEqual(hs, "!i32-vec") ||
		alEqual(hs, "!u8-vec") ||
		alEqual(hs, "&f64-vec") ||
		alEqual(hs, "&i64-vec") ||
		alEqual(hs, "&f32-vec") ||
		alEqual(hs, "&i32-vec") ||
		alEqual(hs, "&u8-vec"))
}

// True for an exact integer literal (non-float number).
func xalT21IntLitP(x any) bool {
	return (numberp(x) && (!f64p(x)))
}

// Checks signed integer bounds `[-lim, lim]` without overflowing on arbitrary input.
func xalT21InBoundP(x any, lim int64) bool {
	return (alTruthy(xalT21IntLitP(x)) && (x >= (0 - lim)) && (x <= lim))
}

// Builtin and numeric type names excluded from symbolic length parameter names (mirrors `xa-prim-type-name-p`).
func xalT21PrimTypeP(s string) bool {
	return xalT15MemberP(
		s,
		[]any{
			"any",
			"t",
			"nil",
			"_",
			"i64",
			"int",
			"fixnum",
			"f64",
			"float",
			"bool",
			"boolean",
			"str",
			"string",
			"sym",
			"symbol",
			"slice",
			"strbuf",
			"f64-vec",
			"i64-vec",
			"f32-vec",
			"i32-vec",
			"u8-vec",
			"vec",
			"vector",
			"pvec",
			"map",
			"pid",
			"pair",
			"list",
			"fn",
			"function",
			"values",
			"struct",
			"data",
			"type",
			"module",
			"import",
			"?",
			"tuple",
			"future",
			"or",
			"record",
			"dyn",
			"num",
			"number",
		},
	)
}

// Lowercased name of a valid symbolic length parameter, or nil (mirrors `xa-vecn-len-sym-name`).
func xalT21LenSymName(x any) *string {
	if (!symbolp(x)) {
		return nil
	} else {
		s := stringDowncase(alStr(x))
		if (alLen(s) == 0) {
			return nil
		} else if (alAt(s, 0) == 33) {
			return nil
		} else if alTruthy(xalT21PrimTypeP(s)) {
			return nil
		} else {
			return s
		}
	}
}

// Inserts `(v . c)` into sorted canonical term list `ts`, merging equal keys and enforcing the 2^30 work bound.
func xalT21Insert(v string, c any, ts any, acc any) any {
	if alEqual(c, 0) {
		return alCons(true, append(reverse(acc), ts))
	} else if (ts == nil) {
		return alCons(true, reverse(alCons(alCons(v, c), acc)))
	} else {
		e := alHead(ts)
		if alTruthy(xalT18StrLtP(v, alHead(e))) {
			return alCons(true, append(reverse(alCons(alCons(v, c), acc)), ts))
		} else if alTruthy(xalT18StrLtP(alHead(e), v)) {
			return xalT21Insert(v, c, alTail(ts), alCons(e, acc))
		} else {
			n := (c + alTail(e))
			if (!(alTruthy(xalT21InBoundP(n, 1073741824)))) {
				return nil
			} else if alEqual(n, 0) {
				return alCons(true, append(reverse(acc), alTail(ts)))
			} else {
				return alCons(true, append(reverse(alCons(alCons(v, n), acc)), alTail(ts)))
			}
		}
	}
}

// Folds a list of `(var . coeff)` terms into canonical sorted list `ts`, returning `(cons t ts)` or nil on overflow.
func xalT21InsertAll(xs any, ts any) any {
	if (xs == nil) {
		return alCons(true, ts)
	} else {
		e := alHead(xs)
		r := func() any { if alTruthy(xalT21InBoundP(alTail(e), 1073741824)) { return xalT21Insert(alHead(e), alTail(e), ts, nil) }; return nil }()
		if (r == nil) {
			return nil
		} else {
			return xalT21InsertAll(alTail(xs), alTail(r))
		}
	}
}

// Scales a canonical term list by exact integer `k` within the 2^30 work bound.
func xalT21ScaleTerms(ts any, k any, acc any) any {
	if (ts == nil) {
		return alCons(true, reverse(acc))
	} else {
		n := (k * alTail(alHead(ts)))
		if alTruthy(xalT21InBoundP(n, 1073741824)) {
			return xalT21ScaleTerms(
				alTail(ts),
				k,
				func() any { if alEqual(n, 0) { return acc }; return alCons(alCons(alHead(alHead(ts)), n), acc) }(),
			)
		} else {
			return nil
		}
	}
}

// Adds two work forms `(c0 terms)` within the 2^30 intermediate bound and 16-term work cap.
func xalT21WorkAdd(a any, b any) any {
	if (alTruthy(a) && alTruthy(b)) {
		c := (alHead(a) + alHead(b))
		r := xalT21InsertAll(nth(1, b), nth(1, a))
		if (alTruthy(r) && alTruthy(xalT21InBoundP(c, 1073741824)) && (xalListLen(alTail(r)) <= 16)) {
			return []any{c, alTail(r)}
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Scales one work form by exact integer `k` within the 2^30 work bound.
func xalT21WorkScale(a any, k any) any {
	if (alTruthy(a) && alTruthy(xalT21InBoundP(k, 1073741824))) {
		c := (alHead(a) * k)
		r := xalT21ScaleTerms(nth(1, a), k, nil)
		if (alTruthy(r) && alTruthy(xalT21InBoundP(c, 1073741824))) {
			return []any{c, alTail(r)}
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Checks that every final canonical coefficient lies within `[-lim, lim]`.
func xalT21CoeffsInBoundP(ts any, lim int64) bool {
	if (ts == nil) {
		return true
	} else if alTruthy(xalT21InBoundP(alTail(alHead(ts)), lim)) {
		return xalT21CoeffsInBoundP(alTail(ts), lim)
	} else {
		return nil
	}
}

// Pushes child operands of a length application onto the parser budget worklist at `depth`.
func xalT21PushNodes(xs any, depth int64, acc any) any {
	if (xs == nil) {
		return acc
	} else {
		return xalT21PushNodes(alTail(xs), depth, alCons(alCons(alHead(xs), depth), acc))
	}
}

// Enforces parse budgets (<= 32 nodes, depth <= 8, <= 8 distinct source vars, non-negative literals unless `signed`).
func xalT21Scan(pending any, count int64, names XalStrset, signed bool) bool {
	if (pending == nil) {
		return (xalListLen(mapKeys(names)) <= 8)
	} else if ((count >= 32) || (alTail(alHead(pending)) > 8)) {
		return nil
	} else {
		node := alHead(alHead(pending))
		depth := alTail(alHead(pending))
		rem := alTail(pending)
		if pairp(node) {
			if alTruthy(xalXifProperListP(node)) {
				return xalT21Scan(
					xalT21PushNodes(alTail(node), alWrap((depth + 1)), rem),
					alWrap((count + 1)),
					names,
					signed,
				)
			} else {
				panic("non-exhaustive")
			}
		} else if (alTruthy(xalT21IntLitP(node)) && (!alTruthy(signed)) && (node < 0)) {
			return nil
		} else {
			nm := xalT21LenSymName(node)
			return xalT21Scan(
				rem,
				alWrap((count + 1)),
				func() any { if alTruthy(nm) { return alPut(names, nm, true) }; return names }(),
				signed,
			)
		}
	}
}

// Evaluates a bounded linear length expression into `(c0 terms)` or nil when malformed or over budget.
func xalT21ParseWork(x any, signed bool) any {
	nm := xalT21LenSymName(x)
	if alTruthy(xalT21InBoundP(x, 1048576)) {
		return []any{x, nil}
	} else if alTruthy(xalT21IntLitP(x)) {
		return nil
	} else if alTruthy(nm) {
		return []any{0, []any{alCons(nm, 1)}}
	} else if (pairp(x) && alTruthy(xalXifProperListP(x)) && symbolp(alHead(x)) && (!(alHead(x) == nil))) {
		return xalT21ParseOp(x, signed)
	} else {
		return nil
	}
}

// Folds a validated `+` operand list left to right within work bounds.
func xalT21ParseSum(xs any, w any, signed bool) any {
	if ((xs == nil) || (w == nil)) {
		return w
	} else {
		return xalT21ParseSum(alTail(xs), xalT21WorkAdd(w, xalT21ParseWork(alHead(xs), signed)), signed)
	}
}

// Validates and folds one `+` (2..8 args), `-` (2 args), or `*` (2 args, one literal multiplier) application.
func xalT21ParseOp(x any, signed bool) any {
	op := alStr(alHead(x))
	xs := alTail(x)
	n := xalListLen(xs)
	if alEqual(op, "+") {
		if ((n >= 2) && (n <= 8)) {
			return xalT21ParseSum(xs, []any{0, nil}, signed)
		} else {
			return nil
		}
	} else if alEqual(op, "-") {
		if (n == 2) {
			return xalT21WorkAdd(
				xalT21ParseWork(alHead(xs), signed),
				xalT21WorkScale(xalT21ParseWork(nth(1, xs), signed), -1),
			)
		} else {
			return nil
		}
	} else if alEqual(op, "*") {
		if (!(n == 2)) {
			return nil
		} else if alTruthy(xalT21InBoundP(alHead(xs), 1048576)) {
			if (alTruthy(signed) || (alHead(xs) >= 0)) {
				return xalT21WorkScale(xalT21ParseWork(nth(1, xs), signed), alHead(xs))
			} else {
				return nil
			}
		} else if alTruthy(xalT21InBoundP(nth(1, xs), 1048576)) {
			if (alTruthy(signed) || (nth(1, xs) >= 0)) {
				return xalT21WorkScale(xalT21ParseWork(alHead(xs), signed), nth(1, xs))
			} else {
				return nil
			}
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Validates a compound linear length AST against the grammar, parse/work/canonical bounds, and non-negative constants.
func xalT21VlinOkP(expr any, signed bool) bool {
	if (!(alTruthy(xalT21Scan([]any{alCons(expr, 1)}, 0, map[any]any{}, signed)))) {
		return nil
	} else {
		w := xalT21ParseWork(expr, signed)
		return ((!(w == nil)) &&
			alTruthy(xalT21InBoundP(alHead(w), 1048576)) &&
			alTruthy(xalT21CoeffsInBoundP(nth(1, w), 1048576)) &&
			(alTruthy(signed) || (!(nth(1, w) == nil)) || (alHead(w) >= 0)))
	}
}

// True when `x` is a length-indexed vector type `(vec T L)` / `(!vec T L)` / `(&vec T L)` or packed `(f64-vec L)` etc.
func xalT21VecFormP(x any) bool {
	if (pairp(x) && alTruthy(xalXifProperListP(x)) && symbolp(alHead(x)) && (!(alHead(x) == nil))) {
		hs := stringDowncase(alStr(alHead(x)))
		n := xalListLen(x)
		return ((alTruthy(xalT21VecHeadP(hs)) && (n == 3)) || (alTruthy(xalT21LenvecHeadP(hs)) && (n == 2)))
	} else {
		panic("non-exhaustive")
	}
}

// Length slot of a validated `xal-t21-vec-form-p` vector type.
func xalT21VecLenOf(x any) any {
	if (xalListLen(x) == 3) {
		return nth(2, x)
	} else {
		return nth(1, x)
	}
}

// Validates the length slot of a length-indexed vector type (bounded literal, valid length var, or linear expression).
func xalT21VecTypeOkP(x any) bool {
	l := xalT21VecLenOf(x)
	if alTruthy(xalT21IntLitP(l)) {
		return ((l >= 0) && (l <= 1048576))
	} else if symbolp(l) {
		return (!(xalT21LenSymName(l) == nil))
	} else if pairp(l) {
		return xalT21VlinOkP(l, nil)
	} else {
		return nil
	}
}

// Pushes the element type of a 3-element `(vec T L)` form onto `rem` for nested stub validation.
func xalT21VecPushTypes(x any, rem any) any {
	if (xalListLen(x) == 3) {
		return alCons(nth(1, x), rem)
	} else {
		return rem
	}
}

// Enforces C9 on record items in XIF1 stubs: no direct record field may carry a compound length vector type.
func xalT21RecFieldsOkP(items any) bool {
	if (!pairp(items)) {
		return true
	} else if (symbolp(alHead(items)) &&
		(!(alHead(items) == nil)) &&
		alEqual(stringDowncase(alStr(alHead(items))), "&open")) {
		return true
	} else {
		it := alHead(items)
		fty := func() any {
			if (!(pairp(it) && pairp(alTail(it)))) {
				return nil
			} else if pairp(alTail(alTail(it))) {
				return nth(2, it)
			} else {
				return nth(1, it)
			}
		}()
		if (alTruthy(xalT21VecFormP(fty)) && pairp(xalT21VecLenOf(fty))) {
			return nil
		} else {
			return xalT21RecFieldsOkP(alTail(items))
		}
	}
}

// Canonical XIF1 feature marker string for Wave-T21.
func xalT21MarkerStr() string {
	return "(__xa_xif_feat \"t21\")"
}

// Validates and reports whether a descriptor string carries an internal `#L:` compound length suffix.
func xalT21DescStrP(s string) bool {
	idx := stringFind(s, "#L:", 0)
	if (idx < 0) {
		return nil
	} else {
		r := tryParseLisp(alSub(s, alWrap((idx + 3)), alLen(s)))
		return (alEq(alAt(r, 0), alSym("ok")) &&
			pairp(alAt(r, 1)) &&
			(alTail(alAt(r, 1)) == nil) &&
			alTruthy(xalT21VlinOkP(alHead(alAt(r, 1)), true)))
	}
}

// Walks a type worklist, returning true when any Pillar C compound length or `#L:` descriptor appears.
func xalT21TypesNeedP(stk any, n int64) bool {
	if (stk == nil) {
		return nil
	} else if (n > 100000) {
		panic("XIF1: length feature scan exceeds the type budget")
	} else if stringp(alHead(stk)) {
		if (stringFind(alHead(stk), "#L:", 0) >= 0) {
			return true
		} else {
			return xalT21TypesNeedP(alTail(stk), alWrap((n + 1)))
		}
	} else if (!(pairp(alHead(stk)) && alTruthy(xalXifProperListP(alHead(stk))))) {
		return xalT21TypesNeedP(alTail(stk), alWrap((n + 1)))
	} else if (!(symbolp(alHead(alHead(stk))) && (!(alHead(alHead(stk)) == nil)))) {
		return xalT21TypesNeedP(xalXifPushElems(alHead(stk), alTail(stk)), alWrap((n + 1)))
	} else {
		x := alHead(stk)
		rem := alTail(stk)
		hs := stringDowncase(alStr(alHead(x)))
		if alEqual(hs, "quote") {
			return xalT21TypesNeedP(rem, alWrap((n + 1)))
		} else if alTruthy(xalT21VecFormP(x)) {
			if pairp(xalT21VecLenOf(x)) {
				return true
			} else {
				return xalT21TypesNeedP(xalT21VecPushTypes(x, rem), alWrap((n + 1)))
			}
		} else if (alEqual(hs, "record") || alEqual(hs, "!record") || alEqual(hs, "&record")) {
			return xalT21TypesNeedP(xalXifRecPushTypes(alTail(x), rem), alWrap((n + 1)))
		} else if (alEqual(hs, "fn") && pairp(alTail(x)) && pairp(alTail(alTail(x)))) {
			rem1 := alCons(nth(2, x), rem)
			return xalT21TypesNeedP(
				func() any { if alTruthy(xalXifProperListP(nth(1, x))) { return append(nth(1, x), rem1) }; return rem1 }(),
				alWrap((n + 1)),
			)
		} else if (alEqual(hs, "dyn") && pairp(alTail(x)) && pairp(nth(1, x))) {
			return xalT21TypesNeedP(xalT18DynPushTypes(x, rem), alWrap((n + 1)))
		} else {
			return xalT21TypesNeedP(xalXifPushElems(alTail(x), rem), alWrap((n + 1)))
		}
	}
}

// Collects `:where` constraint type arguments from a generic `def` header tail onto `acc`.
func xalT21WhereTypes(xs any, acc any) any {
	if (!pairp(xs)) {
		return acc
	} else if (symbolp(alHead(xs)) &&
		(!(alHead(xs) == nil)) &&
		alEqual(stringDowncase(alStr(alHead(xs))), ":where")) {
		return append(alTail(xs), acc)
	} else {
		return xalT21WhereTypes(alTail(xs), acc)
	}
}

// Extracts declared parameter types, return type, and `:where` constraint types from one `def`/`defun` form.
func xalT21DefTypes(f any, acc any) any {
	if (!(pairp(f) && pairp(alTail(f)) && pairp(alTail(alTail(f))))) {
		return acc
	} else {
		hdr := nth(1, f)
		a1 := func() any { if pairp(hdr) { return xalT21WhereTypes(alTail(hdr), acc) }; return acc }()
		a2 := xalXifStubParamTypes(nth(2, f), a1)
		tail := alTail(alTail(alTail(f)))
		if (pairp(tail) &&
			symbolp(alHead(tail)) &&
			alEqual(alStr(alHead(tail)), "->") &&
			pairp(alTail(tail))) {
			return alCons(nth(1, tail), a2)
		} else {
			return a2
		}
	}
}

// Collects parameter and return types from `__xa_trait_meta` / `__xa_trait_meta2` method tuples.
func xalT21TmethodsTypes(ms any, acc any) any {
	if (!pairp(ms)) {
		return acc
	} else {
		m := alHead(ms)
		return xalT21TmethodsTypes(
			alTail(ms),
			func() any { if (pairp(m) && pairp(alTail(m)) && pairp(alTail(alTail(m)))) { return xalXifStubParamTypes(nth(1, m), alCons(nth(2, m), acc)) }; return acc }(),
		)
	}
}

// Collects associated-type RHS types from `__xa_impl_meta2` bindings.
func xalT21BindsTypes(bs any, acc any) any {
	if (!pairp(bs)) {
		return acc
	} else {
		return xalT21BindsTypes(
			alTail(bs),
			func() any { if (pairp(alHead(bs)) && pairp(alTail(alHead(bs)))) { return alCons(nth(1, alHead(bs)), acc) }; return acc }(),
		)
	}
}

// Collects descriptor codes and raw field types from `__xa_data_meta` variants.
func xalT21DataTypes(vmeta any, rawvars any, acc any) any {
	if pairp(vmeta) {
		v := alHead(vmeta)
		return xalT21DataTypes(
			alTail(vmeta),
			rawvars,
			func() any { if (pairp(v) && (xalListLen(v) >= 4) && pairp(nth(3, v))) { return append(nth(3, v), acc) }; return acc }(),
		)
	} else if pairp(rawvars) {
		v := alHead(rawvars)
		return xalT21DataTypes(
			nil,
			alTail(rawvars),
			func() any { if (pairp(v) && pairp(alTail(v))) { return append(alTail(v), acc) }; return acc }(),
		)
	} else {
		return acc
	}
}

// Collects signature types from a template's `def` forms and `links` stubs.
func xalT21DefsLinksTypes(defs any, links any, acc any) any {
	if pairp(defs) {
		return xalT21DefsLinksTypes(alTail(defs), links, xalT21DefTypes(alHead(defs), acc))
	} else if pairp(links) {
		e := alHead(links)
		return xalT21DefsLinksTypes(
			nil,
			alTail(links),
			func() any { if (pairp(e) && (xalListLen(e) >= 6) && pairp(nth(5, e))) { return xalT21DefTypes(nth(5, e), acc) }; return acc }(),
		)
	} else {
		return acc
	}
}

// Extracts the type-position worklist of a parsed XIF1 metadata record `f`.
func xalT21MetaFormTypes(f any) any {
	h := stringDowncase(alStr(alHead(f)))
	ml := xalListLen(f)
	if alEqual(h, "__xa_type_meta") {
		a0 := func() any { if (ml >= 5) { return []any{nth(4, f)} }; return nil }()
		if ((ml == 6) &&
			pairp(nth(5, f)) &&
			symbolp(alHead(nth(5, f))) &&
			alEqual(stringDowncase(alStr(alHead(nth(5, f)))), "ctr") &&
			pairp(alTail(nth(5, f)))) {
			return alCons(nth(1, nth(5, f)), a0)
		} else {
			return a0
		}
	} else if alEqual(h, "__xa_struct_meta") {
		a0 := func() any { if ((ml >= 4) && pairp(nth(3, f))) { return nth(3, f) }; return nil }()
		if ((ml >= 6) && pairp(nth(5, f))) {
			return append(nth(5, f), a0)
		} else {
			return a0
		}
	} else if alEqual(h, "__xa_data_meta") {
		return xalT21DataTypes(
			func() any { if (ml >= 4) { return nth(3, f) }; return nil }(),
			func() any { if (ml >= 7) { return nth(6, f) }; return nil }(),
			nil,
		)
	} else if (alEqual(h, "__xa_trait_meta") || alEqual(h, "__xa_trait_meta2")) {
		if (ml >= 5) {
			return xalT21TmethodsTypes(nth(4, f), nil)
		} else {
			return nil
		}
	} else if alEqual(h, "__xa_impl_meta2") {
		if (ml >= 6) {
			return xalT21BindsTypes(nth(5, f), nil)
		} else {
			return nil
		}
	} else if alEqual(h, "__xa_tgen_meta") {
		return xalT21DefsLinksTypes(
			func() any { if (ml >= 4) { return []any{nth(3, f)} }; return nil }(),
			func() any { if (ml >= 5) { return nth(4, f) }; return nil }(),
			nil,
		)
	} else if alEqual(h, "__xa_pimpl_meta") {
		return xalT21DefsLinksTypes(
			func() any { if (ml >= 7) { return nth(6, f) }; return nil }(),
			func() any { if (ml >= 8) { return nth(7, f) }; return nil }(),
			nil,
		)
	} else if alEqual(h, "__xa_tdef_meta") {
		return xalT21DefsLinksTypes(
			func() any { if (ml >= 5) { return []any{nth(4, f)} }; return nil }(),
			func() any { if (ml >= 6) { return nth(5, f) }; return nil }(),
			nil,
		)
	} else {
		return nil
	}
}

// True when one XIF1 `M` metadata text requires the `t21` marker (compound length or `#L:` descriptor).
func xalT21MetaNeedsMarkerP(m string) bool {
	if ((stringFind(m, "vec", 0) < 0) && (stringFind(m, "#L:", 0) < 0)) {
		return nil
	} else {
		r := tryParseLisp(m)
		if (!(alEq(alAt(r, 0), alSym("ok")) && pairp(alAt(r, 1)) && pairp(alHead(alAt(r, 1))))) {
			return nil
		} else {
			return xalT21TypesNeedP(xalT21MetaFormTypes(alHead(alAt(r, 1))), 0)
		}
	}
}

// True when one XIF1 `S` stub text requires the `t21` marker (compound length in parameter, return, or `:where` types).
func xalT21StubNeedsMarkerP(stub string) bool {
	if (stringFind(stub, "vec", 0) < 0) {
		return nil
	} else {
		r := tryParseLisp(stub)
		if (!(alEq(alAt(r, 0), alSym("ok")) && pairp(alAt(r, 1)) && pairp(alHead(alAt(r, 1))))) {
			return nil
		} else {
			return xalT21TypesNeedP(xalT21DefTypes(alHead(alAt(r, 1)), nil), 0)
		}
	}
}

// Scans an interface's metadata list for any record requiring the `t21` marker.
func xalT21MetasNeedMarkerP(ms XalStrlist) bool {
	if (ms == nil) {
		return nil
	} else if alTruthy(xalT21MetaNeedsMarkerP(alHead(ms))) {
		return true
	} else {
		return xalT21MetasNeedMarkerP(alTail(ms))
	}
}

// Scans an interface's parsed signature vector list for any stub requiring the `t21` marker.
func xalT21SigsNeedMarkerP(sigs XalVeclist) bool {
	if (sigs == nil) {
		return nil
	} else if alTruthy(xalT21StubNeedsMarkerP(alAt(alHead(sigs), 2))) {
		return true
	} else {
		return xalT21SigsNeedMarkerP(alTail(sigs))
	}
}

// Validates every compound length and `#L:` descriptor string in a metadata type worklist.
func xalT21TypesValidP(stk any, n int64) bool {
	if (stk == nil) {
		return true
	} else if (n > 100000) {
		return nil
	} else if stringp(alHead(stk)) {
		if (stringFind(alHead(stk), "#L:", 0) >= 0) {
			return (alTruthy(xalT21DescStrP(alHead(stk))) &&
				alTruthy(xalT21TypesValidP(alTail(stk), alWrap((n + 1)))))
		} else {
			return xalT21TypesValidP(alTail(stk), alWrap((n + 1)))
		}
	} else if (!(pairp(alHead(stk)) && alTruthy(xalXifProperListP(alHead(stk))))) {
		return xalT21TypesValidP(alTail(stk), alWrap((n + 1)))
	} else if (!(symbolp(alHead(alHead(stk))) && (!(alHead(alHead(stk)) == nil)))) {
		return xalT21TypesValidP(xalXifPushElems(alHead(stk), alTail(stk)), alWrap((n + 1)))
	} else {
		x := alHead(stk)
		rem := alTail(stk)
		hs := stringDowncase(alStr(alHead(x)))
		if alEqual(hs, "quote") {
			return xalT21TypesValidP(rem, alWrap((n + 1)))
		} else if alTruthy(xalT21VecFormP(x)) {
			return (alTruthy(xalT21VecTypeOkP(x)) &&
				alTruthy(xalT21TypesValidP(xalT21VecPushTypes(x, rem), alWrap((n + 1)))))
		} else if (alEqual(hs, "record") || alEqual(hs, "!record") || alEqual(hs, "&record")) {
			return (alTruthy(xalT21RecFieldsOkP(alTail(x))) &&
				alTruthy(xalT21TypesValidP(xalXifRecPushTypes(alTail(x), rem), alWrap((n + 1)))))
		} else if (alEqual(hs, "fn") && pairp(alTail(x)) && pairp(alTail(alTail(x)))) {
			rem1 := alCons(nth(2, x), rem)
			return xalT21TypesValidP(
				func() any { if alTruthy(xalXifProperListP(nth(1, x))) { return append(nth(1, x), rem1) }; return rem1 }(),
				alWrap((n + 1)),
			)
		} else if (alEqual(hs, "dyn") && pairp(alTail(x)) && pairp(nth(1, x))) {
			return xalT21TypesValidP(xalT18DynPushTypes(x, rem), alWrap((n + 1)))
		} else {
			return xalT21TypesValidP(xalXifPushElems(alTail(x), rem), alWrap((n + 1)))
		}
	}
}

// Validates Pillar C compound lengths and `#L:` descriptors across every metadata text in `ms`.
func xalT21MetasVlinOkP(ms XalStrlist) bool {
	if (ms == nil) {
		return true
	} else if ((stringFind(alHead(ms), "vec", 0) < 0) && (stringFind(alHead(ms), "#L:", 0) < 0)) {
		return xalT21MetasVlinOkP(alTail(ms))
	} else {
		r := tryParseLisp(alHead(ms))
		return (alEq(alAt(r, 0), alSym("ok")) &&
			pairp(alAt(r, 1)) &&
			pairp(alHead(alAt(r, 1))) &&
			alTruthy(xalT21TypesValidP(xalT21MetaFormTypes(alHead(alAt(r, 1))), 0)) &&
			alTruthy(xalT21MetasVlinOkP(alTail(ms))))
	}
}

// Interface-level Wave-T21 gate: validates Pillar C metadata grammar and enforces `(__xa_xif_feat "t21")` when needed.
func xalT21IfaceOkP(metas XalStrlist, sigs XalVeclist) bool {
	return (alTruthy(xalT21MetasVlinOkP(metas)) &&
		alTruthy(func() any { if alTruthy(xalT15MemberP(xalT21MarkerStr(), metas)) { return true }; return (!(alTruthy(xalT21MetasNeedMarkerP(metas)) || alTruthy(xalT21SigsNeedMarkerP(sigs)))) }()))
}

// Classifies one producer interface record: `2` (has `t21` marker), `1` (valid without `t21`), or `-1` (missing `t21`).
func xalT21ProducerStatus(rec []any) int64 {
	metas := alAt(rec, 1)
	sigs := alAt(rec, 2)
	if alTruthy(xalT15MemberP(xalT21MarkerStr(), metas)) {
		return 2
	} else if (alTruthy(xalT21MetasNeedMarkerP(metas)) || alTruthy(xalT21SigsNeedMarkerP(sigs))) {
		return -1
	} else {
		return 1
	}
}

// Builds the per-producer Wave-T21 status cache (`idx -> 1|2|-1`) stored in `ictx` slot 6.
func xalT21StatusMap(imap XalIdxvecmap, ks XalIntlist, acc XalIdxintmap) XalIdxintmap {
	if (ks == nil) {
		return acc
	} else {
		u := alHead(ks)
		rec := alGet(imap, u)
		return xalT21StatusMap(
			imap,
			alTail(ks),
			alPut(acc, u, func() any { if alTruthy(rec) { return xalT21ProducerStatus(rec) }; return 1 }()),
		)
	}
}

// Formats the exact Section 7.1 missing-marker diagnostic for producer unit `u`.
func xalT21MissingErr(u int64) string {
	return alCat("cross-unit interface of ", alStr(u), " uses Wave-T21 records without the t21 marker")
}

// Validates producer `u` directly against `imap` before flattening metadata, raising on a missing `t21` marker.
func xalT21ChkProducer(u int64, imap XalIdxvecmap) bool {
	rec := alGet(imap, u)
	if (alTruthy(rec) && (xalT21ProducerStatus(rec) == -1)) {
		panic(xalT21MissingErr(u))
	} else {
		return true
	}
}

// Validates producer `u` using the cached status map in `ictx` slot 6 (or `imap`), raising on a missing `t21` marker.
func xalT21ChkProducerCtx(u int64, ictx []any) bool {
	stmap := alVecGetOr(ictx, 6, nil)
	if (stmap == nil) {
		return xalT21ChkProducer(u, alAt(ictx, 0))
	} else if (alMapGetOr(stmap, u, 1) == -1) {
		panic(xalT21MissingErr(u))
	} else {
		return true
	}
}

// True when producer `u`'s interface carries `(__xa_xif_feat "t21")`.
func xalT21ProducerHasMarkerP(u int64, ictx []any) bool {
	stmap := alVecGetOr(ictx, 6, nil)
	if (stmap == nil) {
		rec := alGet(alAt(ictx, 0), u)
		return ((!(rec == nil)) && alTruthy(xalT15MemberP(xalT21MarkerStr(), alAt(rec, 1))))
	} else {
		return (alMapGetOr(stmap, u, 1) == 2)
	}
}

// Partitions sorted signature names by their producing unit index, adding every signature producer to `pset`.
func xalT21GroupSigs(snames XalStrlist, smap XalVecmap, pset XalIdxset, psigs map[int64]XalStrlist) any {
	if (snames == nil) {
		return alCons(pset, psigs)
	} else {
		nm := alHead(snames)
		rec := alGet(smap, nm)
		u := alAt(rec, 0)
		return xalT21GroupSigs(
			alTail(snames),
			smap,
			alPut(pset, u, true),
			alPut(psigs, u, alCons(nm, alMapGetOr(psigs, u, nil))),
		)
	}
}

// Emits `(xif-unit <idx> <t21-p>)` followed by that producer's metadata and sorted signatures for each producer in `pids`.
func xalT21EmitGroups(pids XalIntlist, mset XalIdxset, psigs map[int64]XalStrlist, ictx []any, acc XalStrlist) XalStrlist {
	if (pids == nil) {
		return acc
	} else {
		u := alHead(pids)
		_chk := xalT21ChkProducerCtx(u, ictx)
		imap := alAt(ictx, 0)
		smap := alAt(ictx, 2)
		umRev := func() any { if alHas(mset, u) { return xalXifMetaItemsOne(alAt(alGet(imap, u), 1), nil) }; return nil }()
		usRev := xalXifSigItems(reverse(alMapGetOr(psigs, u, nil)), smap, nil)
		if ((umRev == nil) && (usRev == nil)) {
			return xalT21EmitGroups(alTail(pids), mset, psigs, ictx, acc)
		} else {
			hdr := alCat("(xif-unit ", alStr(u), func() any { if alTruthy(xalT21ProducerHasMarkerP(u, ictx)) { return " t)\n" }; return " nil)\n" }())
			return xalT21EmitGroups(
				alTail(pids),
				mset,
				psigs,
				ictx,
				append(usRev, append(umRev, alCons(hdr, acc))),
			)
		}
	}
}

// Shared producer-grouped serializer for `xal-xif-meta-text-for` (phase-2 metadata imports; pins stay outside groups).
func xalT21MetaTextFor(mods XalIdxset, ictx []any) string {
	pids := xalXifSortFx(mapKeys(mods))
	items := func() any { if (pids == nil) { return nil }; return xalT21EmitGroups(pids, mods, map[any]any{}, ictx, nil) }()
	if (items == nil) {
		return ""
	} else {
		return bytesConcat(alCons("(", append(reverse(items), []any{")\n"})))
	}
}

// Shared producer-grouped serializer for `xal-xif-text-of` (both metadata and signatures grouped per producer; `xif-ustd` outside).
func xalT21TextOf(mods XalIdxset, snames XalStrlist, uItems XalStrlist, ictx []any) string {
	sg := xalT21GroupSigs(snames, alAt(ictx, 2), mods, map[any]any{})
	pids := xalXifSortFx(mapKeys(alHead(sg)))
	gItems := func() any { if (pids == nil) { return nil }; return xalT21EmitGroups(pids, mods, alTail(sg), ictx, nil) }()
	if ((gItems == nil) && (uItems == nil)) {
		return ""
	} else {
		return bytesConcat(alCons("(", append(reverse(gItems), append(reverse(uItems), []any{")\n"}))))
	}
}

// Verifies linear-length grammar, budgets, canonical bounds, record C9 rejection, and `t21` marker validation.
func xalT21StGrammar() *string {
	okStubs := []any{
		"(def (f n) ((v (vec i64 (+ 1 n)))) -> (vec i64 (+ 1 n)) nil)",
		"(def (f m n) ((a (vec i64 m)) (b (vec i64 n))) -> (vec i64 (- (+ m n) 1)) nil)",
		"(def (f n) ((v (f64-vec (* 1048576 n)))) -> (f64-vec (- (+ 1048576 n) 1048576)) nil)",
		"(def (f a b c d e f g h) ((v (vec i64 (+ 1 a b c d e f (+ g h))))) -> i64 nil)",
		"(def (f n) ((a (&vec i64 (+ 1 n))) (b (!i64-vec (+ 1 (* 2 n))))) -> (i64-vec (- 0 n)) nil)",
	}
	badStubs := []any{
		"(def (f m n) ((v (vec i64 (* m n)))) -> i64 nil)",
		"(def (f n) ((v (vec i64 (/ n 2)))) -> i64 nil)",
		"(def (f n) ((v (vec i64 (- 1 2)))) -> i64 nil)",
		"(def (f n) ((v (vec i64 (+ -1 n)))) -> i64 nil)",
		"(def (f n) ((v (f64-vec (* 1048576 (* 2 n))))) -> i64 nil)",
		"(def (f a b c d e f g h) ((v (vec i64 (+ 1 a b c d e f g h)))) -> i64 nil)",
		"(def (f a b c d e f g h i) ((v (vec i64 (+ a b c d e f g (+ h i))))) -> i64 nil)",
		"(def (f n) ((v (vec i64 (+ 1 (+ 1 (+ 1 (+ 1 (+ 1 (+ 1 (+ 1 (+ 1 n))))))))))) -> i64 nil)",
		"(def (f n) ((r (record (:v (vec i64 (+ 1 n)))))) -> i64 nil)",
	}
	if (!(alTruthy(xalXifValidMetaP("(__xa_xif_feat \"t21\")")) &&
		(!(alTruthy(xalXifValidMetaP("(__xa_xif_feat \"t99\")")))) &&
		(xalXifMetaDupKey("(__xa_xif_feat \"t21\")") == nil))) {
		return "Self-test failed: Wave-T21 feature marker validation or dup key"
	} else if (!(alTruthy(xalT21StAllStubsP(okStubs, true)))) {
		return "Self-test failed: XIF1 rejected a valid Pillar C linear-length stub"
	} else if (!(alTruthy(xalT21StAllStubsP(badStubs, nil)))) {
		return "Self-test failed: XIF1 accepted an invalid Pillar C linear-length stub"
	} else {
		return nil
	}
}

// Checks that every stub in `xs` matches expected validity `want`.
func xalT21StAllStubsP(xs XalStrlist, want bool) bool {
	if (xs == nil) {
		return true
	} else if alEq(xalXifValidStubP("f", alHead(xs)), want) {
		return xalT21StAllStubsP(alTail(xs), want)
	} else {
		return nil
	}
}

// True when an `xa-try` result trapped with an error message containing `needle`.
func xalT21StErrHasP(res any, needle string) bool {
	return ((!(alEq(alAt(res, 0), alSym("ok")))) &&
		stringp(alAt(res, 1)) &&
		(stringFind(alAt(res, 1), needle, 0) >= 0))
}

// Verifies `xal-xif-parse`, per-producer selection/flattening checks, `xif-unit` grouping, and pins outside groups.
// !caps: !try
func xalT21StProvenance() *string {
	stT21 := "(def (grow n) ((v (f64-vec n))) -> (f64-vec (+ 1 n)) nil)"
	stPlain := "(def (idv n) ((v (f64-vec n))) -> (f64-vec n) nil)"
	mT21 := "(__xa_type_meta \"vplus\" 1 (\"n\") (f64-vec (+ 1 n)))"
	mT21Feat := xalT21MarkerStr()
	xifOk := bytesConcat([]any{"XIF1\nT\nM ", mT21Feat, "\nS grow 1 ", stT21, "\n"})
	xifNoS := bytesConcat([]any{"XIF1\nT\nS grow 1 ", stT21, "\n"})
	xifNoM := bytesConcat([]any{"XIF1\nT vplus\nM ", mT21, "\n"})
	xifBadM := bytesConcat(
		[]any{
			"XIF1\nT vplus\nM ",
			mT21Feat,
			"\nM (__xa_type_meta \"vplus\" 1 (\"n\") (f64-vec (* 1048576 (* 2 n))))\n",
		},
	)
	rA := []any{nil, []any{mT21Feat}, []any{[]any{"grow", 1, stT21}}}
	rBBad := []any{
		nil,
		nil,
		[]any{[]any{"grow2", 1, "(def (grow2 n) ((v (f64-vec n))) -> (f64-vec (+ 1 n)) nil)"}},
	}
	rBOk := []any{nil, nil, []any{[]any{"idv", 1, stPlain}}}
	rMOk := []any{[]any{"vplus"}, []any{mT21Feat, mT21}, nil}
	rMBad := []any{[]any{"vplus"}, []any{mT21}, nil}
	imapAb := alPut(alPut(alPut(map[any]any{}, 0, rA), 1, rBOk), 2, []any{nil, nil, nil})
	imapBa := alPut(alPut(alPut(map[any]any{}, 0, rBOk), 1, rA), 2, []any{nil, nil, nil})
	imapBadAb := alPut(alPut(alPut(map[any]any{}, 0, rA), 1, rBBad), 2, []any{nil, nil, nil})
	imapBadBa := alPut(alPut(alPut(map[any]any{}, 0, rBBad), 1, rA), 2, []any{nil, nil, nil})
	imapMOk := alPut(alPut(map[any]any{}, 0, rMOk), 1, []any{nil, nil, nil})
	imapMBad := alPut(alPut(map[any]any{}, 0, rMBad), 1, []any{nil, nil, nil})
	ictxAb := xalXifContext(imapAb, 3, alPut(map[any]any{}, "vec-get-or", true))
	ictxBa := xalXifContext(imapBa, 3, alPut(map[any]any{}, "vec-get-or", true))
	ictxBadAb := xalXifContext(imapBadAb, 3, map[any]any{})
	ictxBadBa := xalXifContext(imapBadBa, 3, map[any]any{})
	ictxMOk := xalXifContext(imapMOk, 2, map[any]any{})
	ictxMBad := xalXifContext(imapMBad, 2, map[any]any{})
	cbin := bytesConcat([]any{bytesU32(4), "grow", bytesU32(3), "idv", bytesU32(10), "vec-get-or"})
	cbinBad := bytesConcat([]any{bytesU32(4), "grow", bytesU32(5), "grow2"})
	cbinM := bytesConcat([]any{bytesU32(5), "vplus"})
	txtAb := xalXifTextFor(2, cbin, "", "", ictxAb)
	txtBa := xalXifTextFor(2, cbin, "", "", ictxBa)
	mtxtOk := xalXifItemsWithPins(
		xalXifMetaTextFor(1, cbinM, "", "", ictxMOk),
		"(xif-meta (__xa_data_base \"d\" 1000))",
	)
	want := "uses Wave-T21 records without the t21 marker"
	errBadAb := xaTry(
		func() any {
			return xalXifTextFor(2, cbinBad, "", "", ictxBadAb)
		},
	)
	errBadBa := xaTry(
		func() any {
			return xalXifTextFor(2, cbinBad, "", "", ictxBadBa)
		},
	)
	errMBad := xaTry(
		func() any {
			return xalXifMetaTextFor(1, cbinM, "", "", ictxMBad)
		},
	)
	errMiBad := xaTry(
		func() any {
			return xalXifMetaItems([]any{0}, imapMBad, nil)
		},
	)
	errSelBad := xaTry(
		func() any {
			return xalXifAddSig("grow2", 2, ictxBadAb, map[any]any{})
		},
	)
	if alTruthy(xalErrOf(xalXifParse(xifOk))) {
		return "Self-test failed: XIF1 rejected valid Pillar C interface with t21 marker"
	} else if (!(alTruthy(xalErrOf(xalXifParse(xifNoS))) &&
		alTruthy(xalErrOf(xalXifParse(xifNoM))) &&
		alTruthy(xalErrOf(xalXifParse(xifBadM))))) {
		return "Self-test failed: XIF1 accepted missing t21 marker or malformed Pillar C metadata"
	} else if ((stringFind(txtAb, "(xif-unit 0 t)\n(xif-sig \"grow\" 1 ", 0) < 0) ||
		(stringFind(txtAb, "(xif-unit 1 nil)\n(xif-sig \"idv\" 1 ", 0) < 0) ||
		(stringFind(txtAb, "(xif-ustd \"vec-get-or\")", 0) < 0) ||
		(stringFind(txtBa, "(xif-unit 0 nil)\n(xif-sig \"idv\" 1 ", 0) < 0) ||
		(stringFind(txtBa, "(xif-unit 1 t)\n(xif-sig \"grow\" 1 ", 0) < 0)) {
		return "Self-test failed: producer-grouped xif-unit serialization mismatch in AB/BA order"
	} else if ((stringFind(mtxtOk, "(xif-unit 0 t)\n", 0) < 0) ||
		(stringFind(mtxtOk, "(xif-meta (__xa_data_base \"d\" 1000)))", 0) < 0)) {
		return "Self-test failed: phase-2 xal-xif-meta-text-for missing xif-unit boundary or trailing pin"
	} else if (!(alTruthy(xalT21StErrHasP(errBadAb, want)) &&
		alTruthy(xalT21StErrHasP(errBadBa, want)) &&
		alTruthy(xalT21StErrHasP(errMBad, want)) &&
		alTruthy(xalT21StErrHasP(errMiBad, want)) &&
		alTruthy(xalT21StErrHasP(errSelBad, want)))) {
		return "Self-test failed: missing per-producer t21 marker was not rejected before selection/flattening"
	} else {
		return nil
	}
}

// Runs all Wave-T21 Pillar C linker self-tests, returning the first failure message or nil.
// !caps: !try
func xalRunSelfTestT21() *string {
	return alOr(
		xalT21StGrammar(),
		func() any {
			return alOr(
				xalT21StProvenance(),
				func() any {
					return func() any {
						r := xaTry(
							func() any {
								return xalT21TypesNeedP(
									[]any{[]any{alSym("vec"), alSym("i64"), []any{alSym("+"), alSym("n"), 1}}},
									100001,
								)
							},
						)
						if (alEq(alAt(r, 0), alSym("err")) &&
							(stringFind(alStr(alAt(r, 1)), "exceeds the type budget", 0) >= 0)) {
							return nil
						} else {
							return "T21 XIF type walk must fail closed on budget exhaustion"
						}
					}()
				},
			)
		},
	)
}

