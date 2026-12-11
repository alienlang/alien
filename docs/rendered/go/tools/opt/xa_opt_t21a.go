// [Alien pure view (go) | 6 fns, 0 structs | 0 effectful]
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
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }
func alGet(m any, k any) any { if mp, ok := m.(map[any]any); ok { return mp[k] }; panic("get: expected map[any]any") }
func alHas(m any, k any) bool { if mp, ok := m.(map[any]any); ok { _, ok := mp[k]; return ok }; panic("map-has: expected map") }

// Extract the lowercased field name of a `(newtype Hdr Base [field])` form (default `"val"`), or nil if invalid.
func xaoT21aFieldName(f any) any {
	n := xaoProperListLen(f)
	if (n == 3) {
		return "val"
	} else if ((n == 4) && alTruthy(xaoNonNilSymP(nth(3, f)))) {
		fn := stringDowncase(alStr(nth(3, f)))
		if ((alLen(fn) == 0) || alEqual(fn, "_") || alEqual(fn, "p") || alTruthy(xaoStrHasSlash(fn))) {
			return nil
		} else {
			return fn
		}
	} else {
		return nil
	}
}

// Validate the syntactic shape of a `(newtype Hdr Base [field])` declaration and return `#(ok name entry)`.
func xaoT21aCollectEntry(f any, seen any) []any {
	fn := xaoT21aFieldName(f)
	if ((fn == nil) || (!alTruthy(xaoTypeHdrValidP(alHead(alTail(f)))))) {
		return []any{nil, "", nil}
	} else {
		hdr := alHead(alTail(f))
		name := stringDowncase(alStr(xaoTypeHdrName(hdr)))
		aps := xaoLowerSymsLoop(xaoTypeHdrParams(hdr), nil)
		ent := []any{alSym("nominal"), aps, nth(2, f), alSym("newtype")}
		if (alTruthy(xaoReservedTypeAliasNameP(name)) ||
			alTruthy(xaoStrHasSlash(name)) ||
			alHas(seen, name)) {
			return []any{nil, "", nil}
		} else {
			return []any{true, name, ent}
		}
	}
}

// True when `s` is `!<name>` naming a declared 0-arity newtype in `cur-al` (for affine newtype params like `!Buf`).
func xaoT21aBangNewtypeP(s string, curAl any) bool {
	return ((!(curAl == nil)) &&
		(alLen(s) > 1) &&
		(alAt(s, 0) == 33) &&
		alTruthy(func() any {
			tail := alSub(s, 1, alLen(s))
			return alAnd(
				alHas(curAl, tail),
				func() any {
					return func() any {
						ent := alGet(curAl, tail)
						return (vecp(ent) &&
							(alLen(ent) >= 4) &&
							alEq(alAt(ent, 0), alSym("nominal")) &&
							alEq(alAt(ent, 3), alSym("newtype")) &&
							(alAt(ent, 1) == nil))
					}()
				},
			)
		}()))
}

// Validate a newtype's base type expression under its header's `(tpset, epset)` and `aliases` scope.
func xaoT21aValidateBase(base any, tpset any, epset any, aliases any) bool {
	return xaoTypeExprLoopEffCtx(
		[]any{[]any{base, nil, nil, map[any]any{}, 0, nil}},
		tpset,
		epset,
		true,
		aliases,
	)
}

// Record the type name and generated helpers (`make-<n>`, `<n>-p`, `<n>-<field>`, `<n>-with-<field>`) in the shadow set.
func xaoT21aShadowNewtype(f any, acc XaoUniqShadowSet) XaoUniqShadowSet {
	snSym := xaoTypeHdrName(alHead(alTail(f)))
	fn := xaoT21aFieldName(f)
	if ((snSym == nil) || (fn == nil)) {
		return acc
	} else {
		sn := alStr(snSym)
		var m1 XaoUniqShadowSet = xaoPutSymType(acc, snSym)
		var m2 XaoUniqShadowSet = xaoPutSymBoth(m1, alSym(alCat("make-", sn)))
		var m3 XaoUniqShadowSet = xaoPutSymBoth(m2, alSym(alCat(sn, "-p")))
		var m4 XaoUniqShadowSet = xaoPutSymBoth(m3, alSym(alCat(sn, "-", fn)))
		return xaoPutSymBoth(m4, alSym(alCat(sn, "-with-", fn)))
	}
}

// Record fail-closed taint on `<n>-<field>` when a newtype's base resolves to `int` or `num`.
func xaoT21aTaintNewtype(f any, acc XaoSymAnyMap, aliases any) XaoSymAnyMap {
	snSym := xaoTypeHdrName(alHead(alTail(f)))
	fn := xaoT21aFieldName(f)
	if ((snSym == nil) || (fn == nil)) {
		return acc
	} else {
		sn := stringDowncase(alStr(snSym))
		kind := xaoDeclResultTaintKindAl(nth(2, f), aliases)
		if (kind == nil) {
			return acc
		} else {
			return xaoTaintsPutSym(acc, alSym(alCat(sn, "-", fn)), kind)
		}
	}
}

