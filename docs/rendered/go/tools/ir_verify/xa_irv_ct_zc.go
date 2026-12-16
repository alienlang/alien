// [Alien pure view (go) | 192 fns, 0 structs | 0 effectful]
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
func alShr(a, b int64) int64 { return a >> (uint(b) & 63) }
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
func alMapFold[A any, K comparable, V any](fn func(A, K, V) A, init A, m map[K]V) A {
	acc := init
	for k, v := range m {
		acc = fn(acc, k, v)
	}
	return acc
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
func alApply(fn any, args any) any { _ = args; return fn }
func alValues(xs ...any) []any { return xs }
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

// Build a field-tracked raw C-ABI struct/array region at byte offsets 0, 8, 16, ... (untagged pointer, po = 0).
// Undeclared offsets read as secret fail-closed (`ms = t, cs = t`). Returns `(values c ptr-av)`.
func xctEntryCStruct(c XaiCfgMap, fs []any, id string) (any, any) {
	c2, m := xctEntryCFields(c, fs, id, 0, 0, map[any]any{})
	return xctFldInit(alPut(xctRgPut(c2, id, true, true, nil, "obj"), "sspec", true), id, m), xctWithPo(xctMk(nil, 0, 0, nil, nil, alPut(map[any]any{}, id, true), nil), 0)
}

// Populate field-map slots at 8-byte offsets `off` for raw C struct fields `fs`: `(values c slots)`.
// local
func xctEntryCFields(c XaiCfgMap, fs []any, id string, off int64, k int64, m XctAmap) (any, any) {
	if (fs == nil) {
		return c, m
	} else {
		c2, v := xctEntryCField(c, alHead(fs), alCat(id, ".", alStr(k)))
		return xctEntryCFields(c2, alTail(fs), id, alWrap((off + 8)), alWrap((k + 1)), alPut(m, off, v))
	}
}

// Abstract value of one raw C-struct field spec (`p` public i64, `x` secret i64, `b` borrowed secret raw buffer,
// `B` borrowed public raw buffer, integer `N` exact public constant, or nested `c[...]`): `(values c av)`.
// local
func xctEntryCField(c XaiCfgMap, f any, id string) any {
	if pairp(f) {
		return xctEntryCStruct(c, nth(1, f), id)
	} else if numberp(f) {
		return alValues(c, xctConst(f))
	} else if alEqual(f, "p") {
		return alValues(c, xctPub())
	} else if alEqual(f, "x") {
		return alValues(c, xctSec())
	} else if alEqual(f, "b") {
		return xctEntryAv(c, "rawbuf-s", id, true)
	} else if alEqual(f, "B") {
		return xctEntryAv(c, "rawbuf-p", id, nil)
	} else {
		return alValues(c, xctTop())
	}
}

// True when an override map entry is an explicit borrowed-span declaration `('span kind cap)` or `('fspan kind sz)`.
func xctSpanEntryP(v any) bool {
	return (pairp(v) && (alEq(alHead(v), alSym("span")) || alEq(alHead(v), alSym("fspan"))))
}

// Parse `<p|P>=<cap-idx>` or `<p|P>@<min-bytes>` at offset `i` of spec string `s` for pointer index `acc`:
// returns `(cons ('span kind cap) next)`, `(cons ('fspan kind sz) next)`, or `'bad`.
func xctParseSpanCap(s string, i int64, acc int64) any {
	k := xctSuffixKind(alAt(s, i))
	sep := alAt(s, alWrap((i + 1)))
	e := xctDigitsEnd(s, alWrap((i + 2)))
	nd := alWrap((e - alWrap((i + 2))))
	if ((!stringp(k)) || (nd <= 0) || (!((e == alLen(s)) || (alAt(s, e) == 44)))) {
		return alSym("bad")
	} else if (sep == 61) {
		if (nd > 6) {
			return alSym("bad")
		} else {
			cap_2 := xctDigitsVal(s, alWrap((i + 2)), e, 0)
			if (cap_2 == acc) {
				return alSym("bad")
			} else {
				return alCons([]any{alSym("span"), k, cap_2}, e)
			}
		}
	} else if (sep == 64) {
		if (nd > 10) {
			return alSym("bad")
		} else {
			sz := xctDigitsVal(s, alWrap((i + 2)), e, 0)
			if ((sz > 0) && (sz <= 1073741824)) {
				return alCons([]any{alSym("fspan"), k, sz}, e)
			} else {
				return alSym("bad")
			}
		}
	} else {
		return alSym("bad")
	}
}

// Validate explicit borrowed-span preconditions in `ovr`: each `('span kind cap)` target must be unique and not in `idxs`/`ovr`,
// and each `('fspan kind sz)` byte capacity must be in `1..1073741824`.
func xctSpanOvrOkP(idxs []any, ovr XctAmap) bool {
	return alHead(xavListFold(
		func(st struct{ Head bool; Tail XctAmap }, k int64) struct{ Head bool; Tail XctAmap } {
			if (!alTruthy(alHead(st))) {
				return st
			} else {
				v := alGet(ovr, k)
				if (pairp(v) && alEq(alHead(v), alSym("span"))) {
					cap_2 := nth(2, v)
					if ((cap_2 == k) ||
						alHas(alTail(st), cap_2) ||
						alHas(ovr, cap_2) ||
						alTruthy(xavListAnyP(
							func(j int64) bool {
								return (j == cap_2)
							},
							idxs,
						))) {
						return struct{ Head bool; Tail XctAmap }{Head: nil, Tail: alTail(st)}
					} else {
						return struct{ Head bool; Tail XctAmap }{Head: true, Tail: alPut(alTail(st), cap_2, true)}
					}
				} else if (pairp(v) && alEq(alHead(v), alSym("fspan"))) {
					if (alTruthy(fixnump(nth(2, v))) && (nth(2, v) > 0) && (nth(2, v) <= 1073741824)) {
						return st
					} else {
						return struct{ Head bool; Tail XctAmap }{Head: nil, Tail: alTail(st)}
					}
				} else {
					return st
				}
			}
		},
		alCons(true, map[any]any{}),
		mapKeys(ovr),
	))
}

// Build O(1) lookup set of secret parameter indices from `idxs`.
// local
func xctIdxSet(idxs []any) XctAmap {
	return xavListFold(
		func(m XctAmap, j int64) XctAmap {
			return alNarrow[XctAmap](alPut(m, j, true))
		},
		map[any]any{},
		idxs,
	)
}

// Validate every explicit `('span kind cap)` and `('fspan kind sz)` declaration against parameter `kinds`, `idxs`, and `ovr`.
// Returns an explicit spec error string on any out-of-range, duplicate, secret, or non-boxed/non-fixnum binding, or nil.
func xctSpanBindErr(name string, kinds XaiStrList, idxs []any, ovr XctAmap) *string {
	kv := func() any { if pairp(kinds) { return alApply(vec, kinds) }; return []any{} }()
	n := alLen(kv)
	iset := xctIdxSet(idxs)
	return alHead(xavListFold(
		func(st struct{ Head *string; Tail XctAmap }, i int64) struct{ Head *string; Tail XctAmap } {
			if (!(alHead(st) == nil)) {
				return st
			} else {
				oi := alGet(ovr, i)
				if (pairp(oi) && alEq(alHead(oi), alSym("fspan"))) {
					sz := nth(2, oi)
					ki := func() any { if ((i >= 0) && (i < n)) { return alAt(kv, i) }; return "" }()
					err := func() any {
						if ((i < 0) || (i >= n)) {
							return alCat(name, ": invalid borrowed-span pointer index ", alStr(i), " out of range (arity ", alStr(n), ")")
						} else if ((!alTruthy(fixnump(sz))) || (sz <= 0) || (sz > 1073741824)) {
							return alCat(name, ": invalid fixed context capacity ", alStr(sz), " on parameter ", alStr(i))
						} else if (!(alEqual(ki, "fix") || alEqual(ki, "val"))) {
							return alCat(name, ": invalid borrowed-span pointer parameter ", alStr(i), " (expected boxed fix/val, got ", ki, ")")
						} else {
							return nil
						}
					}()
					if (err == nil) {
						return st
					} else {
						return struct{ Head *string; Tail XctAmap }{Head: err, Tail: alTail(st)}
					}
				} else if (pairp(oi) && alEq(alHead(oi), alSym("span"))) {
					cap_2 := nth(2, oi)
					ki := func() any { if ((i >= 0) && (i < n)) { return alAt(kv, i) }; return "" }()
					kc := func() any { if ((cap_2 >= 0) && (cap_2 < n)) { return alAt(kv, cap_2) }; return "" }()
					err := func() any {
						if ((i < 0) || (i >= n)) {
							return alCat(name, ": invalid borrowed-span pointer index ", alStr(i), " out of range (arity ", alStr(n), ")")
						} else if ((cap_2 < 0) || (cap_2 >= n)) {
							return alCat(name, ": invalid borrowed-span capacity index ", alStr(cap_2), " out of range (arity ", alStr(n), ")")
						} else if (cap_2 == i) {
							return alCat(name, ": invalid borrowed-span self-capacity on parameter ", alStr(i))
						} else if alHas(alTail(st), cap_2) {
							return alCat(name, ": duplicate borrowed-span capacity parameter ", alStr(cap_2))
						} else if (alHas(ovr, cap_2) || alHas(iset, cap_2)) {
							return alCat(name, ": invalid borrowed-span capacity parameter ", alStr(cap_2), " is secret or overridden")
						} else if (!(alEqual(ki, "fix") || alEqual(ki, "val"))) {
							return alCat(name, ": invalid borrowed-span pointer parameter ", alStr(i), " (expected boxed fix/val, got ", ki, ")")
						} else if (!(alEqual(kc, "fix"))) {
							return alCat(name, ": invalid borrowed-span capacity parameter ", alStr(cap_2), " (expected boxed fixnum, got ", kc, ")")
						} else {
							return nil
						}
					}()
					if (err == nil) {
						return struct{ Head *string; Tail XctAmap }{Head: nil, Tail: alPut(alTail(st), cap_2, true)}
					} else {
						return struct{ Head *string; Tail XctAmap }{Head: err, Tail: alTail(st)}
					}
				} else {
					return st
				}
			}
		},
		alCons(nil, map[any]any{}),
		mapKeys(ovr),
	))
}

// Shared bitwise-and core: preserves pointer region attribution only when `keep-ptr` holds (exact `-8` untagging);
// every other pointer-derived mask marks the result unattributed (`"unk"` in `rs`, `po = nil`).
func xctAndRaw(a any, b any, keepPtr bool) any {
	hz := alOr(xctHz(a), func() any { return xctHz(b) })
	nfx := alOr(
		alAnd(xctNn(a), func() any { return xctFx(a) }),
		func() any {
			return alAnd(xctNn(b), func() any { return xctFx(b) })
		},
	)
	rs0 := xctRsUnion(xctMemRs(a), xctMemRs(b))
	rs := func() any { if ((rs0 == nil) || alTruthy(keepPtr)) { return rs0 }; return xctRsAddUnk(rs0) }()
	r := xctMk(
		alOr(xctS(a), func() any { return xctS(b) }),
		(xctKz(a) | xctKz(b)),
		(xctKo(a) & xctKo(b)),
		hz,
		alOr(
			hz,
			func() any {
				return alOr(nfx, func() any { return alAnd(xctFx(a), func() any { return xctFx(b) }) })
			},
		),
		rs,
		nil,
	)
	r1 := func() any { if (alTruthy(xctNn(a)) || alTruthy(xctNn(b))) { return xctWithNn(r) }; return r }()
	ua := func() any { if (alTruthy(xctNn(a)) && alTruthy(xctScalarP(a)) && alTruthy(xctScalarP(b))) { return xctUub(a) }; return nil }()
	ub := func() any { if (alTruthy(xctNn(b)) && alTruthy(xctScalarP(a)) && alTruthy(xctScalarP(b))) { return xctUub(b) }; return nil }()
	u := func() any {
		if (numberp(ua) && numberp(ub)) {
			if (ua < ub) {
				return ua
			} else {
				return ub
			}
		} else if numberp(ua) {
			return ua
		} else if numberp(ub) {
			return ub
		} else {
			return nil
		}
	}()
	if (numberp(u) && (!alTruthy(xctKnownP(r1)))) {
		return alPut(r1, 12, u)
	} else {
		return r1
	}
}

// Data-dependent scalar result whose pointer provenance is invalidated (`"unk"` added to any non-empty region set).
func xctDataUnattr(avs []any) any {
	r := xctData(avs)
	rs := xctRs(r)
	if (rs == nil) {
		return r
	} else {
		return xctWithRs(r, xctRsAddUnk(rs), nil)
	}
}

// Global address pointer for MIR `lea`/`adr-lbl`: string literals (`xstr_*`) start at byte offset 0 so `+ 2` yields `po = 2`.
func xcbGptrAv(lbl any) any {
	p := xctPtrAv(alCat("g:", alStr(lbl)), "obj")
	if (stringp(lbl) && alTruthy(xavStrStartsWithP(lbl, "xstr_"))) {
		return xctWithPo(p, 0)
	} else {
		return p
	}
}

// True when an `h.const` form is an explicit string literal or a `(data ...)` reference carrying `(facts (kind string))`.
func xctHconstStrP(x any, cls any) bool {
	return ((pairp(x) && alEqual(xavAirId(alHead(x)), "str")) ||
		(pairp(x) &&
			alEqual(xavAirId(alHead(x)), "data") &&
			pairp(cls) &&
			alTruthy(xavListAnyP(
				func(cl any) bool {
					return (pairp(cl) &&
						alEqual(xavAirId(alHead(cl)), "facts") &&
						alTruthy(xctFactsKindP(alTail(cl), "string")))
				},
				cls,
			))))
}

// Build `(vec ptr-ok cap->pid fspan-ok)` maps from explicit `('span kind cap)` and `('fspan kind sz)` preconditions.
// local
func xctSpanBindMaps(kinds XaiStrList, iset XctAmap, ovr XctAmap) any {
	kv := func() any { if pairp(kinds) { return alApply(vec, kinds) }; return []any{} }()
	n := alLen(kv)
	return alMapFold(func(st any, i int64, oi any) any {
		if (pairp(oi) && alEq(alHead(oi), alSym("span"))) {
			cap_2 := nth(2, oi)
			ki := func() any { if ((i >= 0) && (i < n)) { return alAt(kv, i) }; return "" }()
			kc := func() any { if ((cap_2 >= 0) && (cap_2 < n)) { return alAt(kv, cap_2) }; return "" }()
			ok := ((alEqual(ki, "fix") || alEqual(ki, "val")) &&
				alEqual(kc, "fix") &&
				(!(alHas(ovr, cap_2))) &&
				(!(alHas(iset, cap_2))))
			if alTruthy(ok) {
				return []any{
					alPut(alAt(st, 0), i, true),
					alPut(alAt(st, 1), cap_2, alCat("arg", alStr(i))),
					alAt(st, 2),
				}
			} else {
				return st
			}
		} else if (pairp(oi) && alEq(alHead(oi), alSym("fspan"))) {
			sz := nth(2, oi)
			ki := func() any { if ((i >= 0) && (i < n)) { return alAt(kv, i) }; return "" }()
			if ((alEqual(ki, "fix") || alEqual(ki, "val")) &&
				alTruthy(fixnump(sz)) &&
				(sz > 0) &&
				(sz <= 1073741824)) {
				return []any{alAt(st, 0), alAt(st, 1), alPut(alAt(st, 2), i, sz)}
			} else {
				return st
			}
		} else {
			return st
		}
	}, []any{map[any]any{}, map[any]any{}, map[any]any{}}, ovr)
}

// Extract concrete AIR parameter fact kind ("fix", or K from `(kind K)`), or "" when absent.
// local
func xctParamFactKind(fs any) string {
	if (!pairp(fs)) {
		return ""
	} else if alTruthy(xctFactsHasP(fs, "fix")) {
		return "fix"
	} else {
		return xavListFold(
			func(acc string, f any) string {
				if ((alLen(acc) == 0) && pairp(f) && alEqual(xavAirId(alHead(f)), "kind") && pairp(alTail(f))) {
					k := xavAirId(nth(1, f))
					if stringp(k) {
						return k
					} else {
						return ""
					}
				} else {
					return acc
				}
			},
			"",
			fs,
		)
	}
}

// Extract integer immediate `K` from AIR operand `(i K)`, or -1 when absent.
// local
func xctImmIVal(op any) int64 {
	if (pairp(op) &&
		alEqual(xavAirId(alHead(op)), "i") &&
		pairp(alTail(op)) &&
		alTruthy(fixnump(nth(1, op)))) {
		return nth(1, op)
	} else {
		return -1
	}
}

// Extract `(var-name . imm-K)` from binary `(op a (i K))` or `(op (i K) a)` operand list, or nil.
// local
func xctBinVarImm(args any) any {
	if (!(pairp(args) && pairp(alTail(args)) && (alTail(alTail(args)) == nil))) {
		return nil
	} else {
		a := nth(0, args)
		b := nth(1, args)
		if (symbolp(a) && (xctImmIVal(b) >= 0)) {
			return alCons(alStr(a), xctImmIVal(b))
		} else if (symbolp(b) && (xctImmIVal(a) >= 0)) {
			return alCons(alStr(b), xctImmIVal(a))
		} else {
			return nil
		}
	}
}

// Match an entry-dominator tag/header trap condition `cond-nm` against SSA `defs` and param aliases `pals`:
// returns `(list param-name tag-or--1 hdr-or--1)` or nil.
// local
func xctMatchGuardCond(condNm string, wantOp string, defs XctAmap, pals XctAmap) any {
	ci := alGet(defs, condNm)
	if (!(pairp(ci) && alEqual(nth(1, ci), wantOp))) {
		return nil
	} else {
		vi := xctBinVarImm(nth(2, ci))
		if (vi == nil) {
			return nil
		} else {
			ai := alGet(defs, alHead(vi))
			k := alTail(vi)
			if (!(pairp(ai) && alEqual(nth(1, ai), "l.and"))) {
				return nil
			} else {
				mi := xctBinVarImm(nth(2, ai))
				if (mi == nil) {
					return nil
				} else if ((alTail(mi) == 7) && (k >= 0) && (k <= 7)) {
					bi := alGet(defs, alHead(mi))
					if (pairp(bi) &&
						alEqual(nth(1, bi), "l.val.bits") &&
						pairp(nth(2, bi)) &&
						symbolp(alHead(nth(2, bi)))) {
						pn := alGet(pals, alStr(alHead(nth(2, bi))))
						if stringp(pn) {
							return []any{pn, k, -1}
						} else {
							return nil
						}
					} else {
						return nil
					}
				} else if ((alTail(mi) == 248) && (k >= 0) && (k <= 255)) {
					li := alGet(defs, alHead(mi))
					if (pairp(li) &&
						alEqual(nth(1, li), "l.load") &&
						(xavListLen(nth(2, li)) >= 3) &&
						symbolp(nth(1, nth(2, li))) &&
						alEqual(nth(2, nth(2, li)), []any{alSym("i"), -5})) {
						pn := alGet(pals, alStr(nth(1, nth(2, li))))
						if stringp(pn) {
							return []any{pn, 5, k}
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
		}
	}
}

// True when block `bname` in `bmap` terminates unconditionally in `(trap ...)` or `(unreachable)` (noreturn error block).
// local
func xctGuardTrapBlkP(bmap XaiCfgMap, bname string) bool {
	b := alGet(bmap, bname)
	return ((!(b == nil)) &&
		pairp(alAt(b, 3)) &&
		(alEqual(nth(1, alAt(b, 3)), "trap") || alEqual(nth(1, alAt(b, 3)), "unreachable")))
}

// Block target name of a `br`/`jump` arm operand (`blk` or `(blk args...)`).
// local
func xctGuardArmName(x any) string {
	s := xavAirId(func() any { if pairp(x) { return alHead(x) }; return x }())
	if stringp(s) {
		return s
	} else {
		return ""
	}
}

// Block argument list carried by a `br`/`jump` arm operand (`(blk args...)` -> `args`, bare `blk` -> `nil`).
// local
func xctGuardArmArgs(x any) []any {
	if pairp(x) {
		return alTail(x)
	} else {
		panic("non-exhaustive")
	}
}

// Bind parallel target block arguments `jargs` onto block `tnm` parameters in `pals` (clearing overwritten non-aliases).
// local
func xctGuardEdgePals(bmap XaiCfgMap, tnm string, jargs []any, pals XctAmap) XctAmap {
	tb := alGet(bmap, tnm)
	if ((!(tb == nil)) && (xavListLen(alAt(tb, 1)) == xavListLen(jargs))) {
		return xctGuardBindJargs(alAt(tb, 1), jargs, pals, pals)
	} else {
		return pals
	}
}

// Walk straight-line entry-dominator trap guards in parsed AIR-L function `pf` (O(|blocks|) bounded by `vis`, no arbitrary cap).
// local
func xctEntryGuardsWalk(bmap XaiCfgMap, bnm string, defs XctAmap, pals XctAmap, vis XctAmap, eg XctAmap) XctAmap {
	b := func() any { if alHas(vis, bnm) { return nil }; return alGet(bmap, bnm) }()
	if (b == nil) {
		return eg
	} else {
		vis1 := alPut(vis, bnm, true)
		dp := xavListFold(
			func(st any, ins any) any {
				ds := nth(0, ins)
				op := nth(1, ins)
				as := nth(2, ins)
				dn := func() any { if (pairp(ds) && pairp(alHead(ds))) { return alHead(alHead(ds)) }; return nil }()
				d1 := func() any { if stringp(dn) { return alPut(alHead(st), dn, ins) }; return alHead(st) }()
				p1 := func() any {
					if (stringp(dn) &&
						pairp(as) &&
						symbolp(alHead(as)) &&
						(alEqual(op, "h.refine") ||
							alEqual(op, "l.copy") ||
							alEqual(op, "h.copy") ||
							alEqual(op, "l.mov"))) {
						pn := alGet(alTail(st), alStr(alHead(as)))
						if stringp(pn) {
							return alPut(alTail(st), dn, pn)
						} else {
							return alTail(st)
						}
					} else {
						return alTail(st)
					}
				}()
				return alCons(d1, p1)
			},
			alCons(defs, pals),
			alAt(b, 2),
		)
		d1 := alHead(dp)
		p1 := alTail(dp)
		tm := alAt(b, 3)
		top := nth(1, tm)
		tas := nth(2, tm)
		if (alEqual(top, "jump") && pairp(tas)) {
			tnm := xctGuardArmName(alHead(tas))
			jargs := func() any { if pairp(alHead(tas)) { return alTail(alHead(tas)) }; return alTail(tas) }()
			return xctEntryGuardsWalk(bmap, tnm, d1, xctGuardEdgePals(bmap, tnm, jargs, p1), vis1, eg)
		} else if (alEqual(top, "br") && (xavListLen(tas) >= 3) && symbolp(nth(0, tas))) {
			cn := alStr(nth(0, tas))
			tArm := nth(1, tas)
			fArm := nth(2, tas)
			tNm := xctGuardArmName(tArm)
			fNm := xctGuardArmName(fArm)
			tTr := xctGuardTrapBlkP(bmap, tNm)
			fTr := xctGuardTrapBlkP(bmap, fNm)
			if (alTruthy(fTr) && (!alTruthy(tTr))) {
				g := xctMatchGuardCond(cn, "l.eq", d1, p1)
				return xctEntryGuardsWalk(
					bmap,
					tNm,
					d1,
					xctGuardEdgePals(bmap, tNm, xctGuardArmArgs(tArm), p1),
					vis1,
					xctGuardRec(eg, g),
				)
			} else if (alTruthy(tTr) && (!alTruthy(fTr))) {
				g := xctMatchGuardCond(cn, "l.ne", d1, p1)
				return xctEntryGuardsWalk(
					bmap,
					fNm,
					d1,
					xctGuardEdgePals(bmap, fNm, xctGuardArmArgs(fArm), p1),
					vis1,
					xctGuardRec(eg, g),
				)
			} else {
				return eg
			}
		} else {
			return eg
		}
	}
}

// Parallel bind of edge arguments `jargs` onto target block parameter aliases in `acc`, reading original aliases from `p0`.
func xctGuardBindJargs(bps []any, jargs []any, p0 XctAmap, acc XctAmap) XctAmap {
	if ((bps == nil) || (jargs == nil)) {
		return acc
	} else {
		bp := alHead(bps)
		a := alHead(jargs)
		anm := func() any { if symbolp(a) { return alStr(a) }; return nil }()
		return xctGuardBindJargs(
			alTail(bps),
			alTail(jargs),
			p0,
			func() any { if (stringp(anm) && alHas(p0, anm)) { return alPut(acc, bp, alGet(p0, anm)) }; return alDel(acc, bp) }(),
		)
	}
}

// Record matched guard `(param-name tag hdr)` into `eg` map `param-name -> (tag . hdr)`.
// local
func xctGuardRec(eg XctAmap, g any) XctAmap {
	if (g == nil) {
		return eg
	} else {
		pn := nth(0, g)
		tg := nth(1, g)
		hd := nth(2, g)
		old := alMapGetOr(eg, pn, alCons(-1, -1))
		return alNarrow[XctAmap](alPut(eg, pn, alCons(func() any { if (tg >= 0) { return tg }; return alHead(old) }(), func() any { if (hd >= 0) { return hd }; return alTail(old) }())))
	}
}

// Extract parameter identifier from either a typed formal `(name ty ...)` or bare symbol `name`.
// local
func xctFormalName(fp any) *string {
	nm := func() any { if pairp(fp) { return xavAirId(alHead(fp)) }; return xavAirId(fp) }()
	if stringp(nm) {
		return nm
	} else {
		panic("non-exhaustive")
	}
}

// Pass 1 of entry parameter seeding: map every function formal `fn-p[i] -> fn-p[i]` (handling bare-symbol formals).
// local
func xctGuardSeedFps(fps []any, acc XctAmap) XctAmap {
	if (fps == nil) {
		return acc
	} else {
		fnm := xctFormalName(alHead(fps))
		return xctGuardSeedFps(
			alTail(fps),
			func() any { if stringp(fnm) { return alPut(acc, fnm, fnm) }; return acc }(),
		)
	}
}

// Pass 2 of entry parameter seeding: overlay positional entry-block aliases `blk-p[i] -> fn-p[i]` without swapped-name clobber.
// local
func xctGuardSeedEps(fps []any, eps []any, acc XctAmap) XctAmap {
	if ((fps == nil) || (eps == nil)) {
		return acc
	} else {
		fnm := xctFormalName(alHead(fps))
		ep := alHead(eps)
		enm := func() any { if stringp(ep) { return ep }; return xctFormalName(ep) }()
		return xctGuardSeedEps(
			alTail(fps),
			alTail(eps),
			func() any { if (stringp(fnm) && stringp(enm)) { return alPut(acc, enm, fnm) }; return acc }(),
		)
	}
}

// Collect straight-line entry-dominator type guards (`param-name -> (tag . hdr)`) of AIR-L function form `f`.
func xctEntryGuards(f any) XctAmap {
	pf := xctParseFunc(f)
	if (stringp(pf) || (alAt(pf, 2) == nil)) {
		return map[any]any{}
	} else {
		eb := alHead(alAt(pf, 2))
		fps := nth(2, f)
		pals := xctGuardSeedEps(fps, alAt(eb, 1), xctGuardSeedFps(fps, map[any]any{}))
		return xctEntryGuardsWalk(alAt(pf, 3), alAt(eb, 0), map[any]any{}, pals, map[any]any{}, map[any]any{})
	}
}

// Human-readable label of an override spec entry `oi`.
// local
func xctSpecLabel(oi any) string {
	if alEqual(oi, "str") {
		return "s (str)"
	} else if alEqual(oi, "i64vec") {
		return "v (i64-vec)"
	} else if alEqual(oi, "i64fix") {
		return "n (i64-vec fixnum)"
	} else if alEqual(oi, "fix") {
		return "x (fixnum)"
	} else if alEqual(oi, "rawbuf-s") {
		return "p (rawbuf)"
	} else if alEqual(oi, "rawbuf-p") {
		return "P (rawbuf)"
	} else if (pairp(oi) && alEq(alHead(oi), alSym("span"))) {
		return alCat(func() any { if alEqual(nth(1, oi), "rawbuf-s") { return "p=" }; return "P=" }(), alStr(nth(2, oi)))
	} else if (pairp(oi) && alEq(alHead(oi), alSym("fspan"))) {
		return alCat(func() any { if alEqual(nth(1, oi), "rawbuf-s") { return "p@" }; return "P@" }(), alStr(nth(2, oi)))
	} else if (pairp(oi) && alEq(alHead(oi), alSym("c"))) {
		return "c[...] (C struct)"
	} else if (pairp(oi) && alEq(alHead(oi), true)) {
		return "r[...] (raw struct)"
	} else if pairp(oi) {
		return "[...] (boxed struct)"
	} else {
		return alStr(oi)
	}
}

// Validate one override entry `oi` on parameter `#i` (`pnm`, AIR type `pty`, fact `fkind`, entry guard `(gtag . ghdr)`).
// local
func xctSpecOneErr(name string, i int64, pnm string, pty string, fkind string, gtag int64, ghdr int64, oi any) *string {
	pfx := alCat(name, ": incompatible --ct-check spec '", xctSpecLabel(oi), "' on parameter #", alStr(i), " (", pnm, "): ")
	rawPtrP := (alEqual(pty, "ptr") || alEqual(pty, "i64"))
	valP := alEqual(pty, "val")
	tvecFactP := (alEqual(fkind, "i64-vec") || alEqual(fkind, "i32-vec") || alEqual(fkind, "u8-vec"))
	tvecHdrP := ((ghdr == 136) || (ghdr == 184) || (ghdr == 248))
	if alEqual(oi, "str") {
		if (!alTruthy(valP)) {
			return alCat(pfx, "unboxed ", pty, " parameter cannot hold a tagged string")
		} else if ((alLen(fkind) > 0) && (!(alEqual(fkind, "string")))) {
			return alCat(pfx, "AIR parameter fact is ", fkind, ", not string")
		} else if ((gtag >= 0) && (!(gtag == 2))) {
			return alCat(pfx, "entry guard requires tag ", alStr(gtag), ", not string (tag 2)")
		} else {
			return nil
		}
	} else if (alEqual(oi, "i64vec") || alEqual(oi, "i64fix")) {
		if (!alTruthy(valP)) {
			return alCat(pfx, "unboxed ", pty, " parameter cannot hold a tagged typed vector")
		} else if ((alLen(fkind) > 0) && (!alTruthy(tvecFactP))) {
			return alCat(pfx, "AIR parameter fact is ", fkind, ", not i64-vec/i32-vec/u8-vec")
		} else if ((gtag >= 0) && (!(gtag == 5))) {
			return alCat(pfx, "entry guard requires tag ", alStr(gtag), ", not typed vector (tag 5)")
		} else if ((ghdr >= 0) && (!alTruthy(tvecHdrP))) {
			return alCat(pfx, "entry guard requires header ", alStr(ghdr), ", not i64-vec/i32-vec/u8-vec")
		} else {
			return nil
		}
	} else if alEqual(oi, "fix") {
		if (!alTruthy(valP)) {
			return alCat(pfx, "unboxed ", pty, " parameter cannot use tagged fixnum suffix x (omit suffix for raw scalar)")
		} else if ((alLen(fkind) > 0) && (!(alEqual(fkind, "fix")))) {
			return alCat(pfx, "AIR parameter fact is ", fkind, ", not fix")
		} else if ((gtag >= 0) && (!(gtag == 0))) {
			return alCat(pfx, "entry guard requires tag ", alStr(gtag), ", not fixnum (tag 0)")
		} else {
			return nil
		}
	} else if (alEqual(oi, "rawbuf-s") ||
		alEqual(oi, "rawbuf-p") ||
		(pairp(oi) &&
			(alEq(alHead(oi), alSym("c")) ||
				alEq(alHead(oi), alSym("span")) ||
				alEq(alHead(oi), alSym("fspan"))))) {
		if ((!alTruthy(valP)) && (!alTruthy(rawPtrP))) {
			return alCat(pfx, "unboxed ", pty, " parameter cannot hold a raw buffer/C-struct pointer")
		} else if (alTruthy(valP) && (alLen(fkind) > 0) && (!(alEqual(fkind, "fix")))) {
			return alCat(pfx, "AIR parameter fact is ", fkind, ", not fix")
		} else if (alTruthy(valP) && (gtag >= 0) && (!(gtag == 0))) {
			return alCat(pfx, "entry guard requires tag ", alStr(gtag), ", not fixnum (tag 0)")
		} else {
			return nil
		}
	} else if (pairp(oi) && alEq(alHead(oi), true)) {
		if (!alTruthy(valP)) {
			return alCat(pfx, "unboxed ", pty, " parameter cannot hold a raw Alien struct")
		} else if ((alLen(fkind) > 0) && (!(alEqual(fkind, "raw-i64-struct") || alEqual(fkind, "vec")))) {
			return alCat(pfx, "AIR parameter fact is ", fkind, ", not raw-i64-struct/vec")
		} else if ((gtag >= 0) && (!(gtag == 5))) {
			return alCat(pfx, "entry guard requires tag ", alStr(gtag), ", not raw struct (tag 5)")
		} else if ((ghdr >= 0) && (!(ghdr == 152))) {
			return alCat(pfx, "entry guard requires header ", alStr(ghdr), ", not raw-i64-struct (152)")
		} else {
			return nil
		}
	} else if pairp(oi) {
		if (!alTruthy(valP)) {
			return alCat(pfx, "unboxed ", pty, " parameter cannot hold a boxed Alien struct")
		} else if ((alLen(fkind) > 0) && (!(alEqual(fkind, "vec")))) {
			return alCat(pfx, "AIR parameter fact is ", fkind, ", not vec (boxed struct)")
		} else if ((gtag >= 0) && (!(gtag == 5))) {
			return alCat(pfx, "entry guard requires tag ", alStr(gtag), ", not boxed struct (tag 5)")
		} else if ((ghdr >= 0) && (!(ghdr == 104))) {
			return alCat(pfx, "entry guard requires header ", alStr(ghdr), ", not boxed struct (104)")
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Fail-closed validation of all explicit parameter kind overrides `ovr` against AIR-L function form `f`
// (checking unboxed AIR parameter types, AIR `(fix)`/`(kind K)` facts, and straight-line entry-dominator trap guards).
// Iterates `ovr` in sorted parameter-index order so diagnostics are independent of HAMT hash layout.
func xctSpecCompatErr(name string, f any, ovr XctAmap) *string {
	if ((f == nil) || (alLen(ovr) == 0)) {
		return nil
	} else {
		ps := nth(2, f)
		pv := func() any { if pairp(ps) { return alApply(vec, ps) }; return []any{} }()
		n := alLen(pv)
		eg := xctEntryGuards(f)
		return xavListFold(
			func(err *string, i int64) *string {
				if (!(err == nil)) {
					return err
				} else if ((i < 0) || (i >= n)) {
					return alCat(name, ": secret parameter index ", alStr(i), " out of range (arity ", alStr(n), ")")
				} else {
					p := alAt(pv, i)
					pnm0 := xctFormalName(p)
					pnm := func() any { if stringp(pnm0) { return pnm0 }; return alCat("#", alStr(i)) }()
					pty := func() any { if (pairp(p) && pairp(alTail(p))) { return xavAirTypeStr(nth(1, p)) }; return "val" }()
					fs := func() any { if (pairp(p) && pairp(alTail(p)) && pairp(alTail(alTail(p)))) { return nth(2, p) }; return nil }()
					fkind := xctParamFactKind(fs)
					g := alMapGetOr(eg, pnm, alCons(-1, -1))
					return xctSpecOneErr(name, i, pnm, pty, fkind, alHead(g), alTail(g), alGet(ovr, i))
				}
			},
			nil,
			mapKeys(ovr),
		)
	}
}

// Build entry argument values, stamping `"p:arg<i>"`/`"c:arg<i>"` ONLY for explicit `p=<cap>`/`P=<cap>` preconditions
// and `"ctx:arg<i>:<sz>"` ONLY for validated boxed `p@<sz>`/`P@<sz>` fixed-capacity context preconditions.
// Records `"kspec" t` whenever any explicit kind override is active so trap-only non-returning runs fail closed.
func xctEntryArgsZc(c XaiCfgMap, kinds XaiStrList, i int64, idxs []any, ovr XctAmap, prevId any, acc []any) any {
	iset := xctIdxSet(idxs)
	bm := func() any { if (prevId == nil) { return xctSpanBindMaps(kinds, iset, ovr) }; return prevId }()
	c0 := func() any { if (alLen(ovr) > 0) { return alPut(c, "kspec", true) }; return c }()
	return xctEntryArgsZcLoop(c0, kinds, i, iset, ovr, alAt(bm, 0), alAt(bm, 1), alAt(bm, 2), acc)
}

// Tail loop of `xct-entry-args-zc` applying validated explicit `(pok, c2p, fpok)` borrowed-span bindings in O(P).
// Guards tagged `"fix"` override against unboxed `"raw"` parameters (defense in depth: never stamp `kz=7` on raw scalars).
// local
func xctEntryArgsZcLoop(c XaiCfgMap, kinds XaiStrList, i int64, iset XctAmap, ovr XctAmap, pok XctAmap, c2p XctAmap, fpok XctAmap, acc []any) (any, any) {
	if (kinds == nil) {
		return c, reverse(acc)
	} else {
		ki := alHead(kinds)
		oi := alGet(ovr, i)
		spanP := (pairp(oi) && alEq(alHead(oi), alSym("span")))
		fspanP := (pairp(oi) && alEq(alHead(oi), alSym("fspan")))
		k := func() any {
			if (alTruthy(spanP) || alTruthy(fspanP)) {
				return nth(1, oi)
			} else if (oi == nil) {
				return ki
			} else if (alEqual(oi, "fix") && alEqual(ki, "raw")) {
				return "raw"
			} else {
				return oi
			}
		}()
		sec := alHas(iset, i)
		c2, av0 := xctEntryArg(c, k, i, sec)
		av := func() any {
			if (alTruthy(spanP) && alHas(pok, i)) {
				return alPut(av0, 13, alCat("p:arg", alStr(i)))
			} else if (alTruthy(fspanP) && alHas(fpok, i)) {
				return alPut(av0, 13, alCat("ctx:arg", alStr(i), ":", alStr(alGet(fpok, i))))
			} else if alHas(c2p, i) {
				return alPut(av0, 13, alCat("c:", alGet(c2p, i)))
			} else {
				return av0
			}
		}()
		return xctEntryArgsZcLoop(
			c2,
			alTail(kinds),
			alWrap((i + 1)),
			iset,
			ovr,
			pok,
			c2p,
			fpok,
			alCons(av, acc),
		)
	}
}

// Pop one SCC rooted at `u` from Tarjan stack `tstk`, clearing `onstk` (`arr[2*n + x]`) in place, then tail-resuming `xct-tarjan-run`.
// local
// !unique: arr: !i64-vec
func xctTarjanPop(u int64, i int64, n int64, nbrs []any, nmv []any, self []int64, rest []any, arr []int64, tmr int64, tstk []any, rec XctAmap, comp []any, cnt int64) XctAmap {
	x := alHead(tstk)
	ts1 := alTail(tstk)
	var a1 []int64 = i64VecSet(arr, alWrap((alWrap((2 * n)) + x)), 0) // !unique
	c1 := alCons(x, comp)
	n1 := alWrap((cnt + 1))
	if (x == u) {
		rec1 := func() any {
			if ((n1 > 1) || (alAt(self, u) == 1)) {
				return xavListFold(
					func(m XctAmap, id int64) XctAmap {
						return alNarrow[XctAmap](alPut(m, alAt(nmv, id), true))
					},
					rec,
					c1,
				)
			} else {
				return rec
			}
		}()
		return xctTarjanRun(i, n, nbrs, nmv, self, rest, a1, tmr, ts1, rec1)
	} else {
		return xctTarjanPop(u, i, n, nbrs, nmv, self, rest, a1, tmr, ts1, rec, c1, n1)
	}
}

// Iterative Tarjan SCC over explicit DFS stack `cstk` using one affine `!i64-vec` (`[0..n)=disc`, `[n..2n)=low`, `[2n..3n)=onstk`), strict O(F + E).
// local
// !unique: arr: !i64-vec
func xctTarjanRun(i int64, n int64, nbrs []any, nmv []any, self []int64, cstk []any, arr []int64, tmr int64, tstk []any, rec XctAmap) XctAmap {
	if (cstk == nil) {
		if (i >= n) {
			return rec
		} else if (alAt(arr, i) >= 0) {
			return xctTarjanRun(alWrap((i + 1)), n, nbrs, nmv, self, nil, arr, tmr, tstk, rec)
		} else {
			var a1 []int64 = i64VecSet(arr, i, tmr) // !unique
			var a2 []int64 = i64VecSet(a1, alWrap((n + i)), tmr) // !unique
			var a3 []int64 = i64VecSet(a2, alWrap((alWrap((2 * n)) + i)), 1) // !unique
			return xctTarjanRun(
				alWrap((i + 1)),
				n,
				nbrs,
				nmv,
				self,
				[]any{alCons(i, alAt(nbrs, i))},
				a3,
				alWrap((tmr + 1)),
				alCons(i, tstk),
				rec,
			)
		}
	} else {
		top := alHead(cstk)
		u := alHead(top)
		rem := alTail(top)
		rest := alTail(cstk)
		if pairp(rem) {
			w := alHead(rem)
			cstk1 := alCons(alCons(u, alTail(rem)), rest)
			dw := alAt(arr, w)
			if (dw < 0) {
				var a1 []int64 = i64VecSet(arr, w, tmr) // !unique
				var a2 []int64 = i64VecSet(a1, alWrap((n + w)), tmr) // !unique
				var a3 []int64 = i64VecSet(a2, alWrap((alWrap((2 * n)) + w)), 1) // !unique
				return xctTarjanRun(
					i,
					n,
					nbrs,
					nmv,
					self,
					alCons(alCons(w, alAt(nbrs, w)), cstk1),
					a3,
					alWrap((tmr + 1)),
					alCons(w, tstk),
					rec,
				)
			} else if (alAt(arr, alWrap((alWrap((2 * n)) + w))) == 1) {
				lu := alAt(arr, alWrap((n + u)))
				return xctTarjanRun(
					i,
					n,
					nbrs,
					nmv,
					self,
					cstk1,
					func() any { if (dw < lu) { return i64VecSet(arr, alWrap((n + u)), dw) }; return arr }(),
					tmr,
					tstk,
					rec,
				)
			} else {
				return xctTarjanRun(i, n, nbrs, nmv, self, cstk1, arr, tmr, tstk, rec)
			}
		} else {
			lu := alAt(arr, alWrap((n + u)))
			du := alAt(arr, u)
			var a1 []int64 = func() any {
				if pairp(rest) {
					p := alHead(alHead(rest))
					lp := alAt(arr, alWrap((n + p)))
					if (lu < lp) {
						return i64VecSet(arr, alWrap((n + p)), lu)
					} else {
						return arr
					}
				} else {
					return arr
				}
			}() // !unique
			if (lu == du) {
				return xctTarjanPop(u, i, n, nbrs, nmv, self, rest, a1, tmr, tstk, rec, nil, 0)
			} else {
				return xctTarjanRun(i, n, nbrs, nmv, self, rest, a1, tmr, tstk, rec)
			}
		}
	}
}

// Build dense integer adjacency vector and self-loop flags from call graph `adj` (`fn -> callee-set-map`) in O(F + E).
// local
// !unique: nbrs: (!vec any), self: !i64-vec
func xctCgBuildDense(i int64, n int64, nmv []any, idM XctAmap, adj XctAmap, nbrs []any, self []int64) ([]any, []int64) {
	if (i >= n) {
		return nbrs, self
	} else {
		cs := alGet(adj, alAt(nmv, i))
		st := func() any {
			if mapp(cs) {
				return alMapFold(func(acc any, c string, _v any) any {
					if alHas(idM, c) {
						ci := alGet(idM, c)
						if (ci == i) {
							return alCons(alHead(acc), true)
						} else {
							return alCons(alCons(ci, alHead(acc)), alTail(acc))
						}
					} else {
						return acc
					}
				}, alCons(nil, nil), cs)
			} else {
				return alCons(nil, nil)
			}
		}()
		return xctCgBuildDense(
			alWrap((i + 1)),
			n,
			nmv,
			idM,
			adj,
			vecSet(nbrs, i, alHead(st)),
			func() any { if alTruthy(alTail(st)) { return i64VecSet(self, i, 1) }; return self }(),
		)
	}
}

// Return the set of functions in call graph `adj` (`fn -> callee-set-map`) lying on any directed cycle (`u ->+ u`) in O(F + E).
// local
func xctCgRecFns(adj XctAmap) XctAmap {
	n := alLen(adj)
	if (n == 0) {
		return map[any]any{}
	} else {
		st := alMapFold(func(acc any, u string, _cs any) any {
			k := alAt(acc, 0)
			return []any{alWrap((k + 1)), alPut(alAt(acc, 1), u, k), alCons(u, alAt(acc, 2))}
		}, []any{0, map[any]any{}, nil}, adj)
		idM := alAt(st, 1)
		nmv := alApply(vec, reverse(alAt(st, 2)))
		nbrs, self := xctCgBuildDense(0, n, nmv, idM, adj, vecMake(n, nil), i64VecMake(n, 0))
		return xctTarjanRun(0, n, nbrs, nmv, self, nil, i64VecMake(alWrap((3 * n)), -1), 0, nil, map[any]any{})
	}
}

// Precompute all statically recursive AIR-L functions (direct or mutual cycles) in `fns` in O(F + E).
func xctPrecomputeRecFns(fns XaiCfgMap, rtMode bool) XctAmap {
	adj := alMapFold(func(acc XctAmap, fn string, f any) XctAmap {
		bs := func() any { if (pairp(f) && (xavListLen(f) >= 4)) { return alTail(alTail(alTail(f))) }; return nil }()
		return alNarrow[XctAmap](alPut(acc, fn, xctAirCgBlks(bs, fns, rtMode, map[any]any{})))
	}, map[any]any{}, fns)
	return xctCgRecFns(adj)
}

// Collect direct module-callee names from AIR-L blocks `bs` into deduplicated set `seen`.
// local
func xctAirCgBlks(bs any, fns XaiCfgMap, rtMode bool, seen XctAmap) XctAmap {
	if (bs == nil) {
		return seen
	} else {
		b := alHead(bs)
		if (pairp(b) && alEqual(xavAirId(alHead(b)), "block") && (xavListLen(b) >= 4)) {
			return xctAirCgBlks(
				alTail(bs),
				fns,
				rtMode,
				xctAirCgForms(alTail(alTail(alTail(b))), fns, rtMode, seen),
			)
		} else {
			return xctAirCgBlks(alTail(bs), fns, rtMode, seen)
		}
	}
}

// Collect direct module-callee names from one AIR-L block's instructions and terminator into `seen`.
// local
func xctAirCgForms(forms any, fns XaiCfgMap, rtMode bool, seen XctAmap) XctAmap {
	if (!pairp(forms)) {
		return seen
	} else {
		fm := alHead(forms)
		if (pairp(fm) && alEqual(xavAirId(alHead(fm)), "attrs")) {
			return xctAirCgForms(alTail(forms), fns, rtMode, seen)
		} else {
			ok, p, _ := xavAirParseInst(fm)
			op := func() any { if alTruthy(ok) { return nth(1, p) }; return "" }()
			args := func() any { if alTruthy(ok) { return nth(2, p) }; return nil }()
			callP := alAnd(
				ok,
				func() any {
					return alOr(
						alEqual(op, "call"),
						func() any {
							return alOr(
								alEqual(op, "tailcall"),
								func() any {
									return alOr(
										alEqual(op, "call.u"),
										func() any {
											return alOr(
												alEqual(op, "tailcall.u"),
												func() any {
													return alAnd(rtMode, func() any { return (alEqual(op, "call.rt") || alEqual(op, "tailcall.rt")) })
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
			tgt := func() any { if (alTruthy(callP) && pairp(args)) { return xctSymName(alHead(args)) }; return nil }()
			seen2 := func() any { if (stringp(tgt) && alHas(fns, tgt)) { return alPut(seen, tgt, true) }; return seen }()
			return xctAirCgForms(alTail(forms), fns, rtMode, seen2)
		}
	}
}

// Precompute all statically recursive MIR functions (direct or mutual call/tail-branch cycles) in `mfns` in O(F + E).
func xcbPrecomputeRecFns(mfns XaiCfgMap, a64P bool) XctAmap {
	adj := alMapFold(func(acc XctAmap, lbl string, ent any) XctAmap {
		insts := func() any { if (pairp(ent) && (xavListLen(ent) >= 5)) { return nth(4, ent) }; return nil }()
		return alNarrow[XctAmap](alPut(acc, lbl, xcbMirCgInsts(insts, mfns, a64P, map[any]any{})))
	}, map[any]any{}, mfns)
	return xctCgRecFns(adj)
}

// Collect direct module-function call and tail-transfer targets from MIR instruction list `insts` into `seen`.
// local
func xcbMirCgInsts(insts any, mfns XaiCfgMap, a64P bool, seen XctAmap) XctAmap {
	if (!pairp(insts)) {
		return seen
	} else {
		ins := alHead(insts)
		op := func() any { if pairp(ins) { return alHead(ins) }; return nil }()
		al := func() any { if pairp(ins) { return xavListLen(ins) }; return 0 }()
		tgt := func() any {
			if (!pairp(ins)) {
				return nil
			} else if alTruthy(a64P) {
				if ((alEq(op, alSym("bl")) || alEq(op, alSym("b"))) && (al >= 2)) {
					return nth(1, ins)
				} else if ((alEq(op, alSym("bcond")) || alEq(op, alSym("cbz")) || alEq(op, alSym("cbnz"))) && (al >= 3)) {
					return nth(2, ins)
				} else if ((alEq(op, alSym("tbz")) || alEq(op, alSym("tbnz"))) && (al >= 4)) {
					return nth(3, ins)
				} else {
					return nil
				}
			} else if (numberp(op) && ((op == 9) || (op == 7)) && (al >= 2)) {
				return nth(1, ins)
			} else if (numberp(op) && ((op == 5) || (op == 6)) && (al >= 3)) {
				return nth(2, ins)
			} else {
				return nil
			}
		}()
		seen2 := func() any { if (stringp(tgt) && alHas(mfns, tgt)) { return alPut(seen, tgt, true) }; return seen }()
		return xcbMirCgInsts(alTail(insts), mfns, a64P, seen2)
	}
}

// Extract the explicit `(ev ... (air-fn NAME))` tag from MIR entry `fe`, or nil when absent.
func xcbMirAirTag(fe any) *string {
	ev := func() any { if (pairp(fe) && (xavListLen(fe) >= 7)) { return nth(6, fe) }; return nil }()
	if (pairp(ev) && alEq(alHead(ev), alSym("ev"))) {
		return xavT2FindAirFnTag(ev)
	} else {
		panic("non-exhaustive")
	}
}

// True when every byte of `s` in `[i, n)` is an ASCII digit `'0'..'9'`.
// local
func xcbDigitsP(s string, i int64, n int64) bool {
	if (i >= n) {
		return true
	} else if alTruthy(func() any {
		c := alAt(s, i)
		return ((c >= 48) && (c <= 57))
	}()) {
		return xcbDigitsP(s, alWrap((i + 1)), n)
	} else {
		return nil
	}
}

// True when `lbl` has the compiler-generated numbered MIR label form `xfn_<digits>`.
func xcbGenMirLblP(lbl string) bool {
	return ((alLen(lbl) > 4) &&
		alTruthy(xavStrStartsWithP(lbl, "xfn_")) &&
		alTruthy(xcbDigitsP(lbl, 4, alLen(lbl))))
}

// True when untagged MIR label `lbl` may bind by exact name (`all-in-fns` or non-generated symbol name).
func xcbExactLblOkP(lbl string, allInFns bool) bool {
	return (alTruthy(allInFns) || (!alTruthy(xcbGenMirLblP(lbl))))
}

// Resolve AIR-L function matching MIR entry `fe`: `(values f err)`. Rejects unresolved or conflicting explicit
// `(air-fn NAME)` tags when AIR-L is present, and consults validated `mnames[lbl]` when selecting a raw MIR label.
func xcbMirAirFn(fns XaiCfgMap, mnames XaiCfgMap, byAir any, fe any, lbl string) any {
	anm := xcbMirAirTag(fe)
	if stringp(anm) {
		if (!(alHas(fns, anm))) {
			return alValues(nil, alCat(lbl, ": MIR air-fn tag '", anm, "' names absent AIR-L function"))
		} else if ((!(byAir == nil)) && (!(alEqual(anm, byAir)))) {
			return alValues(nil, alCat(lbl, ": MIR air-fn tag '", anm, "' disagrees with AIR function '", byAir, "'"))
		} else {
			return alValues(alGet(fns, anm), nil)
		}
	} else if (!(byAir == nil)) {
		return alValues(alGet(fns, byAir), nil)
	} else {
		mair := alGet(mnames, lbl)
		if (stringp(mair) && alHas(fns, mair)) {
			return alValues(alGet(fns, mair), nil)
		} else {
			return alValues(nil, nil)
		}
	}
}

// Priority of MIR label `l` matching AIR name `by-air`: 3 = explicit `air-fn` tag, 2 = exact name matching `mnames`, 1 = positional, 0 = none.
func xcbMirBindPrio(mfns XaiCfgMap, mnames XaiCfgMap, l string, byAir string, allInFns bool) int64 {
	tag := xcbMirAirTag(alGet(mfns, l))
	if stringp(tag) {
		if alEqual(tag, byAir) {
			return 3
		} else {
			return 0
		}
	} else if (alTruthy(xcbExactLblOkP(l, allInFns)) && alEqual(l, byAir) && alEqual(alGet(mnames, l), byAir)) {
		return 2
	} else if alEqual(alGet(mnames, l), byAir) {
		return 1
	} else {
		return 0
	}
}

// Return the byte index of the last `/` in `fn` in `O(L)` time, or `-1` when `fn` contains no `/`.
// local
func xctAirLastSlash(fn string, pos int64, last int64) int64 {
	k := stringFind(fn, "/", pos)
	if (k < 0) {
		return last
	} else {
		return xctAirLastSlash(fn, alWrap((k + 1)), k)
	}
}

// Index the bare leaf name after the last `/` of `fn` into `smap` (`leaf -> list of matching full names`) in `O(L)`.
// local
func xctAirIdxOne(fn string, smap XctAmap) XctAmap {
	k := xctAirLastSlash(fn, 0, -1)
	if (k < 0) {
		return smap
	} else {
		leaf := alSub(fn, alWrap((k + 1)), alLen(fn))
		return alNarrow[XctAmap](alPut(smap, leaf, alCons(fn, alMapGetOr(smap, leaf, nil))))
	}
}

// Build O(1) bare-leaf lookup index `leaf -> list of matching full names` across AIR-L function list `names` in `O(sum L)`.
func xctBuildAirIdx(names []any) XctAmap {
	return xavListFold(
		func(m XctAmap, fn string) XctAmap {
			return xctAirIdxOne(fn, m)
		},
		map[any]any{},
		names,
	)
}

// Resolve requested AIR-L function `want` in O(1) for exact and bare-leaf names via `fns` + `aidx`, falling back to
// `xct-resolve-name-ex` only when `want` itself contains `/` (or `aidx` is nil).
func xctResolveNameIdx(fns XaiCfgMap, names []any, aidx any, want string, exactP bool) any {
	if alHas(fns, want) {
		return alValues(want, nil)
	} else if alTruthy(exactP) {
		return alValues(nil, alCat("function not found: ", want))
	} else if (mapp(aidx) && (stringFind(want, "/", 0) < 0)) {
		hits := alMapGetOr(aidx, want, nil)
		if (hits == nil) {
			return alValues(nil, alCat("function not found: ", want))
		} else if (alTail(hits) == nil) {
			return alValues(alHead(hits), nil)
		} else {
			return alValues(nil, alCat("ambiguous function name ", want, ": ", alStr(hits)))
		}
	} else {
		return xctResolveNameEx(names, want, nil)
	}
}

// Build O(1) MIR label resolution index `by-air -> (vec prio lbl tied)` once per dump in O(F).
func xcbBuildMirIdx(mfns XaiCfgMap, mnames XaiCfgMap, labels []any, allInFns bool) XctAmap {
	return xavListFold(
		func(acc XctAmap, l string) XctAmap {
			tag := xcbMirAirTag(alGet(mfns, l))
			mn := func() any { if stringp(tag) { return tag }; return alGet(mnames, l) }()
			p := func() any {
				if stringp(tag) {
					return 3
				} else if (stringp(mn) && alTruthy(xcbExactLblOkP(l, allInFns)) && alEqual(l, mn)) {
					return 2
				} else if stringp(mn) {
					return 1
				} else {
					return 0
				}
			}()
			if ((p == 0) || (!stringp(mn))) {
				return acc
			} else {
				old := alGet(acc, mn)
				if ((old == nil) || (p > alAt(old, 0))) {
					return alNarrow[XctAmap](alPut(acc, mn, []any{p, l, nil}))
				} else if (p == alAt(old, 0)) {
					return alNarrow[XctAmap](alPut(acc, mn, []any{p, alAt(old, 1), true}))
				} else {
					return acc
				}
			}
		},
		map[any]any{},
		labels,
	)
}

// Resolve the unique highest-priority MIR label matching AIR name `by-air` using precomputed `midx` (O(1)) or fallback scan.
func xcbResolveMirLbl(mfns XaiCfgMap, mnames XaiCfgMap, labels []any, midx any, byAir string, allInFns bool) any {
	if mapp(midx) {
		e := alGet(midx, byAir)
		if (e == nil) {
			return alValues(nil, nil)
		} else if alTruthy(alAt(e, 2)) {
			return alValues(nil, alCat("ambiguous MIR binding for AIR function ", byAir))
		} else {
			return alValues(alAt(e, 1), nil)
		}
	} else {
		return xcbResolveMirLblLoop(mfns, mnames, labels, byAir, allInFns, 0, nil, nil)
	}
}

// Pick the unique MIR label for `want`/`by-air` in O(1) via precomputed `midx` (`nil` falls back to scan).
func xcbPickMirLbl(fns XaiCfgMap, mfns XaiCfgMap, mnames XaiCfgMap, labels []any, midx any, byAir any, want string, exactP bool, allInFns bool) any {
	if (!(byAir == nil)) {
		rl, re := xcbResolveMirLbl(mfns, mnames, labels, midx, byAir, allInFns)
		if (!(re == nil)) {
			return alValues(nil, re)
		} else if (!(rl == nil)) {
			return alValues(rl, nil)
		} else if ((!alTruthy(exactP)) && alHas(mfns, want)) {
			anm := xcbMirAirTag(alGet(mfns, want))
			if stringp(anm) {
				return alValues(nil, func() any { if (!(alHas(fns, anm))) { return alCat(want, ": MIR air-fn tag '", anm, "' names absent AIR-L function") }; return alCat(want, ": MIR air-fn tag '", anm, "' disagrees with AIR function '", byAir, "'") }())
			} else {
				return alValues(nil, nil)
			}
		} else {
			return alValues(nil, nil)
		}
	} else if ((!alTruthy(exactP)) && alHas(mfns, want)) {
		return alValues(want, nil)
	} else {
		return alValues(nil, nil)
	}
}

// Tail loop scanning `labels` for the unique highest-priority MIR binding to `by-air`.
// local
func xcbResolveMirLblLoop(mfns XaiCfgMap, mnames XaiCfgMap, labels []any, byAir string, allInFns bool, bp int64, bl any, tied bool) (any, any) {
	if (labels == nil) {
		if alTruthy(tied) {
			return nil, alCat("ambiguous MIR binding for AIR function ", byAir)
		} else {
			return bl, nil
		}
	} else {
		l := alHead(labels)
		p := xcbMirBindPrio(mfns, mnames, l, byAir, allInFns)
		if (p > bp) {
			return xcbResolveMirLblLoop(mfns, mnames, alTail(labels), byAir, allInFns, p, l, nil)
		} else if ((p > 0) && (p == bp)) {
			return xcbResolveMirLblLoop(mfns, mnames, alTail(labels), byAir, allInFns, bp, bl, true)
		} else {
			return xcbResolveMirLblLoop(mfns, mnames, alTail(labels), byAir, allInFns, bp, bl, tied)
		}
	}
}

// Tail helper for `xcb-mir-pos-order-ok-p`: checks equal length, no contradicting `(air-fn NAME)` tag, no untagged
// `fns` label contradicting its positional `lnames` entry, and strictly increasing IDs across untagged `xfn_<digits>` labels.
// local
func xcbMirPosOrderLoop(mir []any, lnames []any, fns XaiCfgMap, prevId int64) bool {
	if ((mir == nil) && (lnames == nil)) {
		return true
	} else if ((mir == nil) || (lnames == nil)) {
		return nil
	} else {
		e := alHead(mir)
		tag := xcbMirAirTag(e)
		lbl := func() any { if pairp(e) { return nth(0, e) }; return nil }()
		if (stringp(tag) && (!(alEqual(tag, alHead(lnames))))) {
			return nil
		} else if ((tag == nil) && stringp(lbl) && alHas(fns, lbl) && (!(alEqual(lbl, alHead(lnames))))) {
			return nil
		} else if ((tag == nil) && stringp(lbl) && alTruthy(xcbGenMirLblP(lbl))) {
			id := xcbDigits(alSub(lbl, 4, alLen(lbl)), 0, 0)
			if (numberp(id) && (id > prevId)) {
				return xcbMirPosOrderLoop(alTail(mir), alTail(lnames), fns, id)
			} else {
				panic("non-exhaustive")
			}
		} else {
			return xcbMirPosOrderLoop(alTail(mir), alTail(lnames), fns, prevId)
		}
	}
}

// True when `mir` and `lnames` have equal length, no explicit `(air-fn NAME)` tag or untagged `fns` label contradicts
// its positional `lnames` entry, and untagged generated `xfn_<digits>` labels are strictly increasing.
func xcbMirPosOrderOkP(mir []any, lnames []any, fns XaiCfgMap) bool {
	return xcbMirPosOrderLoop(mir, lnames, fns, -1)
}

// True when every untagged MIR entry label in `mir` matches a function name in `fns` (pure name-matched dump).
func xcbMirAllUntaggedInFnsP(mir []any, fns XaiCfgMap) bool {
	if (mir == nil) {
		return true
	} else if alTruthy(func() any {
		e := alHead(mir)
		lbl := func() any { if pairp(e) { return nth(0, e) }; return nil }()
		return ((!stringp(lbl)) || stringp(xcbMirAirTag(e)) || alHas(fns, lbl))
	}()) {
		return xcbMirAllUntaggedInFnsP(alTail(mir), fns)
	} else {
		return nil
	}
}

// True when `mir` contains any untagged compiler-generated numbered label `xfn_<digits>`.
func xcbMirHasUntaggedGenP(mir []any) bool {
	if (mir == nil) {
		return nil
	} else if alTruthy(func() any {
		e := alHead(mir)
		lbl := func() any { if pairp(e) { return nth(0, e) }; return nil }()
		return alAnd(
			stringp(lbl),
			func() any {
				return alAnd((xcbMirAirTag(e) == nil), func() any { return xcbGenMirLblP(lbl) })
			},
		)
	}()) {
		return true
	} else {
		return xcbMirHasUntaggedGenP(alTail(mir))
	}
}

// Choose the recorded AIR name for MIR entry `fe`: explicit `(air-fn NAME)`, then eligible exact `fns` match
// (`all-in-fns` with positional order, or non-`xfn_<digits>` label in a purely symbolic untagged dump), else positional `lnames`.
func xcbMirPutName(nm XaiCfgMap, lbl string, fe any, fns XaiCfgMap, lnames []any, allInFns bool) XaiCfgMap {
	tag := xcbMirAirTag(fe)
	if stringp(tag) {
		return alNarrow[XaiCfgMap](alPut(nm, lbl, tag))
	} else if (alTruthy(allInFns) && alHas(fns, lbl) && (pairp(lnames) || (!alTruthy(xcbGenMirLblP(lbl))))) {
		return alNarrow[XaiCfgMap](alPut(nm, lbl, lbl))
	} else if pairp(lnames) {
		return alNarrow[XaiCfgMap](alPut(nm, lbl, alHead(lnames)))
	} else {
		return nm
	}
}

// True when function `fn` lies on a static or observed recursive call cycle (direct or mutual).
func xctFnRecP(c XaiCfgMap, fn string) bool {
	return alHas(alMapGetOr(c, "rec-fns", map[any]any{}), fn)
}

// True when `l.alloca` region `id` belongs to a recursive function (definite-init and `fld` must fail closed).
func xctAllocaRecP(c XaiCfgMap, id string) bool {
	ow := alGet(alMapGetOr(c, "alown", map[any]any{}), id)
	return (stringp(ow) && alTruthy(xctFnRecP(c, ow)))
}

// If `fn` is already in `c["act-stack"]`, mark `fn` and every function in the active cycle sticky in `c["rec-fns"]`.
func xctRecMark(c XaiCfgMap, fn string) XaiCfgMap {
	stk := alGet(c, "act-stack")
	if (!(alTruthy(xavListAnyP(
		func(s string) bool {
			return alEqual(s, fn)
		},
		stk,
	)))) {
		return c
	} else {
		return xctRecMarkLoop(c, stk, fn)
	}
}

// Mark active stack frames down to cycle target `stop` in `c["rec-fns"]`, bumping `sver` on any new entry.
// local
func xctRecMarkLoop(c XaiCfgMap, stk []any, stop string) XaiCfgMap {
	if (stk == nil) {
		return c
	} else {
		s := alHead(stk)
		rf := alMapGetOr(c, "rec-fns", map[any]any{})
		c1 := func() any { if alHas(rf, s) { return c }; return alPut(alPut(c, "rec-fns", alPut(rf, s, true)), "sver", alWrap((alMapGetOr(c, "sver", 0) + 1))) }()
		if alEqual(s, stop) {
			return c1
		} else {
			return xctRecMarkLoop(c1, alTail(stk), stop)
		}
	}
}

// Level A transfer for `l.alloca (i N)`: creates a fresh field-tracked stack region with exact requested byte size
// `alsz[site] = N` whose unwritten bytes read as secret (`ms = t, cs = t`, empty `fld` map, zero definite-init facts).
// Recursive functions fail closed on `fld`/`di` so concurrent live activations never share definite-init identity.
func xctEvalAlloca(c XaiCfgMap, dst string, args []any) XaiCfgMap {
	n := func() any { if pairp(args) { return xctImm(alHead(args)) }; return nil }()
	fn := alGet(c, "fn")
	site := alCat(fn, "@al@", dst)
	if ((n == nil) || (n < 1) || (n > 65536)) {
		return xctViol(c, alCat(xctWhere(c), ": invalid l.alloca size (fail closed)"))
	} else {
		c0 := xctRgPut(c, site, true, true, nil, "obj")
		c1 := func() any { if alTruthy(xctFnRecP(c0, fn)) { return xctFldKill(c0, site) }; return xctFldInit(c0, site, map[any]any{}) }()
		c2 := alPut(alPut(c1, "alsz", alPut(alMapGetOr(c1, "alsz", map[any]any{}), site, n)), "alown", alPut(alMapGetOr(c1, "alown", map[any]any{}), site, fn))
		pfx := alCat("di:", site, ":")
		f1 := xavListFold(
			func(acc XctAmap, k string) XctAmap {
				if alTruthy(xavStrStartsWithP(k, pfx)) {
					return alNarrow[XctAmap](alDel(acc, k))
				} else {
					return acc
				}
			},
			alGet(c2, "facts"),
			mapKeys(alGet(c2, "facts")),
		)
		return xctDef(
			alPut(c2, "facts", f1),
			dst,
			xctWithPo(xctMk(nil, 0, 0, nil, nil, alPut(map[any]any{}, site, true), nil), 0),
		)
	}
}

// True when `kind` is one of the trusted `--ct-leaf`-audited HW leaf summary kinds that may never be shadowed by a stub.
func xctRtHwLeafKindP(kind any) bool {
	return (stringp(kind) &&
		(alEqual(kind, "hw-probe") ||
			alEqual(kind, "zc-gcm-hw") ||
			alEqual(kind, "zc-cc-hw") ||
			alEqual(kind, "zc-cc-blk-hw") ||
			alEqual(kind, "zc-cc-xor-hw") ||
			alEqual(kind, "zc-shani")))
}

// Level A `l.alloca` span check for scalar/vector access `[base + disp (+ idx*sc)]` of width `w`: `(values oerr widen-p)`.
func xctAllocaAccessCheck(c XaiCfgMap, ids XaiStrList, base any, indexed bool, idx any, sc any, disp any, rawOrel any, w int64) any {
	alsz := alGet(c, "alsz")
	if ((alsz == nil) ||
		(!(alTruthy(xavListAnyP(
			func(id string) bool {
				return alHas(alsz, id)
			},
			ids,
		))))) {
		return alValues(nil, nil)
	} else if ((!alTruthy(fixnump(w))) || (w <= 0) || (w > 65536)) {
		return alValues("invalid access width on l.alloca region (fail closed)", true)
	} else {
		po := xctPo(base)
		d := func() any { if numberp(disp) { return disp }; return nil }()
		exactOff := func() any {
			if ((!alTruthy(indexed)) && numberp(rawOrel)) {
				return rawOrel
			} else if (alTruthy(indexed) &&
				numberp(po) &&
				numberp(d) &&
				numberp(sc) &&
				(sc >= 0) &&
				(sc <= 1024) &&
				(!(idx == nil)) &&
				alTruthy(xctKnownP(idx))) {
				k := xctKo(idx)
				p1 := xcbFxAdd(po, d)
				if ((p1 == nil) || (k < -67108864) || (k > 67108864)) {
					return nil
				} else {
					return xcbFxAdd(p1, alWrap((k * sc)))
				}
			} else {
				return nil
			}
		}()
		bndHi := func() any {
			if (!(exactOff == nil)) {
				return nil
			} else if ((!alTruthy(indexed)) && pairp(rawOrel) && numberp(alTail(rawOrel)) && (alHead(rawOrel) >= 0)) {
				return xcbFxAdd(alTail(rawOrel), w)
			} else if (alTruthy(indexed) &&
				numberp(xctPoLb(po)) &&
				numberp(xctPoUb(po)) &&
				numberp(d) &&
				numberp(sc) &&
				(sc >= 0) &&
				(sc <= 1024) &&
				(!(idx == nil)) &&
				alTruthy(xctNn(idx)) &&
				numberp(xctMaxOf(idx)) &&
				(xctMaxOf(idx) <= 67108864)) {
				lo1 := xcbFxAdd(xctPoLb(po), d)
				hi1 := xcbFxAdd(xctPoUb(po), d)
				sw := xcbFxAdd(alWrap((xctMaxOf(idx) * sc)), w)
				if ((!(lo1 == nil)) && (lo1 >= 0) && (!(hi1 == nil)) && (!(sw == nil))) {
					return xcbFxAdd(hi1, sw)
				} else {
					return nil
				}
			} else {
				return nil
			}
		}()
		return xcbAllocaChkIds(alsz, ids, exactOff, bndHi, w, nil, nil)
	}
}

// Exact set equality for `rs`, `ln`, or definite-init maps (`nil`, `'bot`, or `map -> t`) without `map-keys`.
func xctSetEqP(a any, b any) bool {
	if alEq(a, b) {
		return true
	} else if ((a == nil) || (b == nil) || alEq(a, alSym("bot")) || alEq(b, alSym("bot"))) {
		return nil
	} else if (!(alLen(a) == alLen(b))) {
		return nil
	} else {
		return alMapFold(func(ok bool, k any, _v any) bool {
			return (alTruthy(ok) && alHas(b, k))
		}, true, a)
	}
}

// Exact structural equality of two abstract values (direct O(1)/O(|rs|+|ln|) zero-alloc check).
func xctSameP(a any, b any) bool {
	if alEq(a, b) {
		return true
	} else if ((a == nil) || (b == nil)) {
		return nil
	} else {
		return (alEq((!(xctS(a) == nil)), (!(xctS(b) == nil))) &&
			(xctKz(a) == xctKz(b)) &&
			(xctKo(a) == xctKo(b)) &&
			alEq((!(xctHz(a) == nil)), (!(xctHz(b) == nil))) &&
			alEq((!(xctFx(a) == nil)), (!(xctFx(b) == nil))) &&
			alEq((!(xctNn(a) == nil)), (!(xctNn(b) == nil))) &&
			alEq((!(xctSm(a) == nil)), (!(xctSm(b) == nil))) &&
			alEqual(xctSo(a), xctSo(b)) &&
			alEqual(xctPo(a), xctPo(b)) &&
			alEqual(xctLb(a), xctLb(b)) &&
			alEqual(xctUub(a), xctUub(b)) &&
			alEqual(xctZct(a), xctZct(b)) &&
			alTruthy(xctSetEqP(xctRs(a), xctRs(b))) &&
			alTruthy(xctSetEqP(xctLn(a), xctLn(b))))
	}
}

// Push `,xct-ser(v)` for each abstract argument `v` in `avs` into `!strbuf` `sb` in O(N).
// local
// !unique: sb: !strbuf
func xctSerListPush(avs []any, sb Strbuf) string {
	if (avs == nil) {
		return strbufToStr(sb)
	} else {
		return xctSerListPush(alTail(avs), strbufPushStrBang(strbufPushByteBang(sb, 44), xctSer(alHead(avs))))
	}
}

// Serialize an argument list into a context key suffix in O(N) via affine `!strbuf`.
func xctSerList(avs []any) string {
	if (avs == nil) {
		return ""
	} else {
		return xctSerListPush(avs, strbufNew(128))
	}
}

// Exact structural equality of two Level B register/slot maps (zero serialization, zero `map-keys` sort).
func xcbMapEqP(a XctAmap, b XctAmap) bool {
	if alEq(a, b) {
		return true
	} else if (!(alLen(a) == alLen(b))) {
		return nil
	} else {
		return alMapFold(func(ok bool, k any, va any) bool {
			return (alTruthy(ok) &&
				alHas(b, k) &&
				alTruthy(func() any { if (alEqual(k, "di") || alEqual(k, "diz")) { return xctSetEqP(va, alGet(b, k)) }; return xctSameP(va, alGet(b, k)) }()))
		}, true, a)
	}
}

// Exact structural equality of two Level B machine states (matching `xcb-ser` semantics with zero allocation).
func xcbStEqP(a any, b any) bool {
	if alEq(a, b) {
		return true
	} else if ((a == nil) || (b == nil)) {
		return nil
	} else {
		fa := alAt(a, 1)
		fb := alAt(b, 1)
		return (alEqual(alAt(fa, 0), alAt(fb, 0)) &&
			alEqual(alAt(fa, 1), alAt(fb, 1)) &&
			alTruthy(xcbMapEqP(alAt(a, 0), alAt(b, 0))) &&
			alTruthy(xcbMapEqP(alAt(a, 2), alAt(b, 2))))
	}
}

// Exact structural equality of two GPR equality maps (zero serialization, zero `map-keys` sort).
func xcbEqMapEqP(a XctAmap, b XctAmap) bool {
	if alEq(a, b) {
		return true
	} else if (!(alLen(a) == alLen(b))) {
		return nil
	} else {
		return alMapFold(func(ok bool, k any, va any) bool {
			return (alTruthy(ok) && alHas(b, k) && alEqual(va, alGet(b, k)))
		}, true, a)
	}
}

// Prepend region IDs of `v` onto `acc` via `map-fold` (no `map-keys` sort, no `append`).
func xctAddBaseIds(v any, acc []any) []any {
	rs := xctRs(v)
	if (rs == nil) {
		return alCons("unk", acc)
	} else {
		return alMapFold(func(a []any, id string, _v any) []any {
			return alCons(id, a)
		}, acc, rs)
	}
}

// Pre-index one parsed dump once across all specs in `xcb-run-dump-opts` (O(M + S) instead of O(S * M)).
// Returns `#(okd lmod mir derr arch okv verr okf fns lnames errf rec-a okl lerr mlbls mfns mnames labels exact-ok rec-b aidx midx n-lnames n-labels)`.
func xcbPrepDump(form any, level string, rtMode bool) []any {
	okd, lmod, mir, derr, arch := xcbSplitDump(form)
	okv, verr, _ := func() any { if (alTruthy(okd) && (!(lmod == nil))) { return xavAirVerifyModEx(lmod, nil, rtMode) }; return alValues(true, "OK", 0) }()
	if ((!alTruthy(okd)) || (!alTruthy(okv))) {
		return []any{
			okd,
			lmod,
			mir,
			derr,
			arch,
			okv,
			verr,
			nil,
			map[any]any{},
			nil,
			nil,
			map[any]any{},
			nil,
			nil,
			map[any]any{},
			map[any]any{},
			map[any]any{},
			nil,
			nil,
			map[any]any{},
			nil,
			nil,
			0,
			0,
		}
	} else {
		okf, fns, lnames, errf := func() any {
	if (lmod == nil) {
		return alValues(nil, map[any]any{}, nil, nil)
	} else {
		return xctIndexFuncs(
			func() any { if pairp(lmod) { return alTail(lmod) }; return nil }(),
			map[any]any{},
			nil,
		)
	}
}()
		recA := func() any { if (alTruthy(okf) && (!(alEqual(level, "b")))) { return xctPrecomputeRecFns(fns, rtMode) }; return map[any]any{} }()
		aidx := func() any { if alTruthy(okf) { return xctBuildAirIdx(lnames) }; return nil }()
		nLn := func() any { if alTruthy(okf) { return xavListLen(lnames) }; return 0 }()
		if ((mir == nil) || alEqual(level, "a")) {
			return []any{
				okd,
				lmod,
				mir,
				derr,
				arch,
				okv,
				verr,
				okf,
				fns,
				lnames,
				errf,
				recA,
				true,
				nil,
				map[any]any{},
				map[any]any{},
				map[any]any{},
				nil,
				nil,
				map[any]any{},
				aidx,
				nil,
				nLn,
				0,
			}
		} else {
			okl, lerr, mlbls := xcbAdmitMirLabelsOpts(mir, arch, rtMode)
			if (okl == nil) {
				return []any{
					okd,
					lmod,
					mir,
					derr,
					arch,
					okv,
					verr,
					okf,
					fns,
					lnames,
					errf,
					recA,
					nil,
					lerr,
					mlbls,
					map[any]any{},
					map[any]any{},
					nil,
					nil,
					map[any]any{},
					aidx,
					nil,
					nLn,
					0,
				}
			} else {
				posLn := func() any { if (alTruthy(okf) && alTruthy(xcbMirPosOrderOkP(mir, lnames, fns))) { return lnames }; return nil }()
				exactOk := func() any { if (!(posLn == nil)) { return xcbMirAllUntaggedInFnsP(mir, fns) }; return (!alTruthy(xcbMirHasUntaggedGenP(mir))) }()
				mfns, mnames, labels := xcbIndexMir(
	mir,
	func() any { if alTruthy(okf) { return fns }; return map[any]any{} }(),
	posLn,
	exactOk,
	map[any]any{},
	map[any]any{},
	nil,
)
				return []any{
					okd,
					lmod,
					mir,
					derr,
					arch,
					okv,
					verr,
					okf,
					fns,
					lnames,
					errf,
					recA,
					true,
					nil,
					mlbls,
					mfns,
					mnames,
					labels,
					exactOk,
					xcbPrecomputeRecFns(mfns, alEqual(arch, "a64")),
					aidx,
					xcbBuildMirIdx(mfns, mnames, labels, exactOk),
					nLn,
					xavListLen(labels),
				}
			}
		}
	}
}

// Intersect two definite-init key maps (nil = unreached bottom; empty map = no definitely initialized slots).
func xctDiInter(a any, b any) any {
	if (a == nil) {
		return b
	} else if (b == nil) {
		return a
	} else if alEq(a, b) {
		return a
	} else if ((alLen(a) == 0) || (alLen(b) == 0)) {
		return map[any]any{}
	} else {
		return alMapFold(func(acc XctAmap, k string, _v any) XctAmap {
			if alHas(b, k) {
				return alNarrow[XctAmap](alPut(acc, k, true))
			} else {
				return acc
			}
		}, map[any]any{}, a)
	}
}

// Union definite-init keys from `src` into `dst` (handles nil/non-map `dst` or `src`).
func xctDiUnion(dst any, src any) XctAmap {
	d := func() any { if mapp(dst) { return dst }; return map[any]any{} }()
	if (!mapp(src)) {
		return d
	} else {
		return alMapFold(func(acc XctAmap, k string, _v any) XctAmap {
			return alNarrow[XctAmap](alPut(acc, k, true))
		}, d, src)
	}
}

// Extract only `"di:..."` definite-init facts from Level A `facts` map `fm` (returns empty map if `fm` is nil/non-map).
func xctDiOnly(fm any) XctAmap {
	if (!mapp(fm)) {
		return map[any]any{}
	} else {
		return alMapFold(func(acc XctAmap, k string, _v any) XctAmap {
			if alTruthy(xavStrStartsWithP(k, "di:")) {
				return alNarrow[XctAmap](alPut(acc, k, true))
			} else {
				return acc
			}
		}, map[any]any{}, fm)
	}
}

// Tighten exclusive unsigned upper bound (slot 12) on `v` from any `"u:<U>:<name>"` fact in `ks` (intersecting, never widening).
func xctRefineUFacts(ks XaiStrList, n string, vn string, v any) any {
	if (ks == nil) {
		return v
	} else {
		k := alHead(ks)
		if alTruthy(xavStrStartsWithP(k, "u:")) {
			c2 := stringFind(k, ":", 2)
			if ((c2 > 2) &&
				(alEqual(alSub(k, alWrap((c2 + 1)), alLen(k)), n) ||
					alEqual(alSub(k, alWrap((c2 + 1)), alLen(k)), vn))) {
				u := xcbDigits(alSub(k, 2, c2), 0, 0)
				old := xctUub(v)
				nv0 := func() any { if (numberp(u) && (u > 0) && ((!numberp(old)) || (u < old))) { return alPut(v, 12, u) }; return v }()
				nu := xctUub(nv0)
				nv := func() any {
					if (numberp(nu) && (nu <= 65536)) {
						return alPut(alPut(xctWithNn(nv0), 3, true), 4, true)
					} else if (numberp(nu) && (nu <= 2147483649)) {
						return alPut(xctWithNn(nv0), 4, true)
					} else {
						return nv0
					}
				}()
				return xctRefineUFacts(alTail(ks), n, vn, nv)
			} else {
				return xctRefineUFacts(alTail(ks), n, vn, v)
			}
		} else {
			return xctRefineUFacts(alTail(ks), n, vn, v)
		}
	}
}

// True when no terminator in parsed AIR-L function `pf` targets its entry block (entry parameters are immutable).
// local
func xctEntryUntargetedP(pf any) bool {
	bs := alAt(pf, 2)
	ename := alAt(alHead(bs), 0)
	return xavListAllP(
		func(b any) bool {
			tm := alAt(b, 3)
			op := nth(1, tm)
			args := nth(2, tm)
			if alEqual(op, "jump") {
				return (!(alEqual(xavAirId(alHead(args)), ename)))
			} else if alEqual(op, "br") {
				o1, r1, _ := xavAirParseBlkRef(nth(1, args))
				o2, r2, _ := xavAirParseBlkRef(nth(2, args))
				return (alTruthy(o1) &&
					alTruthy(o2) &&
					(!(alEqual(alHead(r1), ename))) &&
					(!(alEqual(alHead(r2), ename))))
			} else if alEqual(op, "switch") {
				ok, tgts, _, _ := xavAirTermInfo(tm)
				return (alTruthy(ok) &&
					alTruthy(xavListAllP(
						func(tg any) bool {
							return (!(alEqual(alHead(tg), ename)))
						},
						tgts,
					)))
			} else {
				return true
			}
		},
		bs,
	)
}

// Augment `ret == 0` definite-init map `di` with proven entry-parameter upper bounds `"au:<idx>:<U>"` for Level A.
func xctRetDizFacts(c XaiCfgMap, di XctAmap) XctAmap {
	pf := alGet(c, "pf")
	fks := func() any { if (pf == nil) { return nil }; return mapKeys(alGet(c, "facts")) }()
	if ((pf == nil) ||
		(!(alTruthy(xavListAnyP(
			func(k string) bool {
				return xavStrStartsWithP(k, "u:")
			},
			fks,
		)))) ||
		(!alTruthy(xctEntryUntargetedP(pf)))) {
		return di
	} else {
		return xctRetDizAuLoop(c, alAt(alHead(alAt(pf, 2)), 1), 0, fks, di)
	}
}

// Scan entry parameters `ps` at `ret == 0` recording all proven `"au:<j>:<U>"` bounds into `acc`.
// local
func xctRetDizAuLoop(c XaiCfgMap, ps []any, j int64, fks XaiStrList, acc XctAmap) XctAmap {
	if (ps == nil) {
		return acc
	} else {
		pn := alStr(alHead(ps))
		pv := xctTag0Refine(c, pn, alGet(alGet(c, "vals"), pn))
		if ((!(pv == nil)) && (!alTruthy(xctS(pv))) && alTruthy(xctScalarP(pv)) && alTruthy(xctNn(pv))) {
			u := xctUubOf(pv)
			a1 := func() any { if (numberp(u) && (u > 0) && (u <= 2147483649)) { return alPut(acc, alCat("au:", alStr(j), ":", alStr(u)), true) }; return acc }()
			a2 := xavListFold(
				func(m XctAmap, fk string) XctAmap {
					if alTruthy(xavStrStartsWithP(fk, "u:")) {
						c2 := stringFind(fk, ":", 2)
						if ((c2 > 2) && alEqual(alSub(fk, alWrap((c2 + 1)), alLen(fk)), pn)) {
							return alNarrow[XctAmap](alPut(m, alCat("au:", alStr(j), ":", alSub(fk, 2, c2)), true))
						} else {
							return m
						}
					} else {
						return m
					}
				},
				a1,
				fks,
			)
			return xctRetDizAuLoop(c, alTail(ps), alWrap((j + 1)), fks, a2)
		} else {
			return xctRetDizAuLoop(c, alTail(ps), alWrap((j + 1)), fks, acc)
		}
	}
}

// Translate callee `"au:<j>:<U>"` keys in `cdefs["diz:<dst>"]` into caller `"<arg>"` + `"u:<U>:<arg>"` facts.
func xctResolveDizAu(c XaiCfgMap, dst string, argExprs []any) XaiCfgMap {
	dk := alCat("diz:", dst)
	m := func() any { if (alLen(dst) > 0) { return alGet(alGet(c, "cdefs"), dk) }; return nil }()
	if (!mapp(m)) {
		return c
	} else {
		m2 := xavListFold(
			func(acc XctAmap, k string) XctAmap {
				if (!(alTruthy(xavStrStartsWithP(k, "au:")))) {
					return alNarrow[XctAmap](alPut(acc, k, true))
				} else {
					c2 := stringFind(k, ":", 3)
					j := func() any { if (c2 > 3) { return xcbDigits(alSub(k, 3, c2), 0, 0) }; return nil }()
					us := func() any { if (c2 > 3) { return alSub(k, alWrap((c2 + 1)), alLen(k)) }; return "" }()
					u := func() any { if (alLen(us) > 0) { return xcbDigits(us, 0, 0) }; return nil }()
					ae := func() any { if (numberp(j) && (j >= 0) && (j < xavListLen(argExprs))) { return nth(j, argExprs) }; return nil }()
					if (numberp(u) &&
						(u > 0) &&
						(u <= 2147483649) &&
						symbolp(ae) &&
						(!(ae == nil)) &&
						(!(alEq(ae, true)))) {
						nm := alStr(ae)
						vn := xctVn(c, ae)
						a1 := alPut(alPut(acc, nm, true), alCat("u:", us, ":", nm), true)
						if ((!(vn == nil)) && (!(alEqual(vn, nm)))) {
							return alNarrow[XctAmap](alPut(alPut(a1, vn, true), alCat("u:", us, ":", vn), true))
						} else {
							return a1
						}
					} else {
						return acc
					}
				}
			},
			map[any]any{},
			mapKeys(m),
		)
		return alNarrow[XaiCfgMap](alPut(c, "cdefs", alPut(alGet(c, "cdefs"), dk, m2)))
	}
}

// Apply a memoized callee summary `(list r rdi rdz)` back into caller `c` (updating `facts` and `cdefs["diz:<dst>"]`).
func xctApplyCallSum(c XaiCfgMap, sum any, dst string) (any, any) {
	if (sum == nil) {
		return c, nil
	} else {
		r := nth(0, sum)
		rdi := nth(1, sum)
		rdz := nth(2, sum)
		c1 := func() any { if mapp(rdi) { return alPut(c, "facts", xctDiUnion(alGet(c, "facts"), rdi)) }; return c }()
		c2 := func() any { if ((alLen(dst) > 0) && mapp(rdz) && (alLen(rdz) > 0)) { return alPut(c1, "cdefs", alPut(alGet(c1, "cdefs"), alCat("diz:", dst), rdz)) }; return c1 }()
		return c2, r
	}
}

// Exact value of an aligned word load at objrel through regions ids, requiring definite initialization on non-recursive
// `alloca` sites via `di-m` (Level B `"di"` map) or `c["facts"]` (Level A `"di:<site>:<off>"`).
func xctFldLoadDi(c XaiCfgMap, ids XaiStrList, objrel any, w int64, diM any) any {
	alsz := alGet(c, "alsz")
	if (alTruthy(xctFldWordP(objrel, w)) &&
		alTruthy(xavListAllP(
			func(id string) bool {
				return (alTruthy(xctFldLiveP(c, id)) &&
					alHas(alGet(alGet(c, "fld"), id), objrel) &&
					((alsz == nil) ||
						(!(alHas(alsz, id))) ||
						((!(alTruthy(xctAllocaRecP(c, id)))) &&
							alTruthy(func() any {
								if mapp(diM) {
									return alHas(diM, alCat(id, ":", alStr(objrel)))
								} else {
									fs := alGet(c, "facts")
									return (mapp(fs) && alHas(fs, alCat("di:", id, ":", alStr(objrel))))
								}
							}()))))
			},
			ids,
		))) {
		return xavListFold(
			func(acc any, id string) any {
				return xctJoin(acc, alGet(alGet(alGet(c, "fld"), id), objrel))
			},
			nil,
			ids,
		)
	} else {
		return nil
	}
}

// Largest ladder boundary `<= n` from `{0, 8, 16, 32, 64, 128, 256, 512, 1024, 2048, 4096}` for non-negative `n`.
// local
func xctPoFloorLad(n int64) int64 {
	if (n >= 4096) {
		return 4096
	} else if (n >= 2048) {
		return 2048
	} else if (n >= 1024) {
		return 1024
	} else if (n >= 512) {
		return 512
	} else if (n >= 256) {
		return 256
	} else if (n >= 128) {
		return 128
	} else if (n >= 64) {
		return 64
	} else if (n >= 32) {
		return 32
	} else if (n >= 16) {
		return 16
	} else if (n >= 8) {
		return 8
	} else {
		return 0
	}
}

// Smallest ladder boundary `>= n` from `{0, 8, 16, 32, 64, 128, 256, 512, 1024, 2048, 4096}`, or `-1` when `n > 4096`.
// local
func xctPoCeilLad(n int64) int64 {
	if (n <= 0) {
		return 0
	} else if (n <= 8) {
		return 8
	} else if (n <= 16) {
		return 16
	} else if (n <= 32) {
		return 32
	} else if (n <= 64) {
		return 64
	} else if (n <= 128) {
		return 128
	} else if (n <= 256) {
		return 256
	} else if (n <= 512) {
		return 512
	} else if (n <= 1024) {
		return 1024
	} else if (n <= 2048) {
		return 2048
	} else if (n <= 4096) {
		return 4096
	} else {
		return -1
	}
}

// Join two object positions as a commutative, associative, idempotent semilattice over intervals `[lo, hi]`
// (`lo < 0` widens to `nil`, non-negative finite intervals with `hi <= 4096` merge to `(lo . hi)`, else `(list lo)`).
func xctPoJoin(a any, b any) any {
	if ((a == nil) || (b == nil)) {
		return nil
	} else if alEqual(a, b) {
		return a
	} else {
		lo := func() any { if (xctPoLb(a) < xctPoLb(b)) { return xctPoLb(a) }; return xctPoLb(b) }()
		ua := xctPoUb(a)
		ub := xctPoUb(b)
		if (lo < 0) {
			return nil
		} else if (numberp(ua) && numberp(ub)) {
			hi := func() any { if (ua > ub) { return ua }; return ub }()
			if (hi <= 4096) {
				return alCons(lo, hi)
			} else {
				return []any{lo}
			}
		} else {
			return []any{lo}
		}
	}
}

// Cousot-Cousot widening of object position `old` -> `nw` along `{0, 8, 16, ..., 4096}`: untouched when an endpoint
// did not expand, snapping strictly-shrinking `lo` down and strictly-growing `hi` up so loops converge in `<= 12` steps.
func xctPoWiden(old any, nw any) any {
	if ((old == nil) || (nw == nil) || alEqual(old, nw)) {
		return nw
	} else {
		lo0 := xctPoLb(old)
		lo1 := xctPoLb(nw)
		hi0 := xctPoUb(old)
		hi1 := xctPoUb(nw)
		if (lo1 < 0) {
			return nil
		} else {
			lo := func() any { if (lo1 < lo0) { return xctPoFloorLad(lo1) }; return lo1 }()
			if (numberp(hi0) && numberp(hi1)) {
				if (hi1 > hi0) {
					ch := xctPoCeilLad(hi1)
					if (ch >= 0) {
						return alCons(lo, ch)
					} else {
						return []any{lo}
					}
				} else if ((!pairp(nw)) && (lo == lo1)) {
					return nw
				} else {
					return alCons(lo, hi1)
				}
			} else {
				return []any{lo}
			}
		}
	}
}

// Widen only the object-position slot of joined abstract value `nv` against prior `old` (no-op when `po` is unchanged).
func xctAvWidenPo(old any, nv any) any {
	if ((old == nil) || (nv == nil)) {
		return nv
	} else {
		p0 := xctPo(old)
		p1 := xctPo(nv)
		if alEqual(p0, p1) {
			return nv
		} else {
			return xctWithPo(nv, xctPoWiden(p0, p1))
		}
	}
}

// Pointwise widen object positions across Level B register/slot map `nm` against prior `om`.
func xcbWidenPoMap(om XctAmap, nm XctAmap) XctAmap {
	return alMapFold(func(acc XctAmap, k any, nv any) XctAmap {
		if (alEqual(k, "di") || alEqual(k, "diz") || (!(alHas(om, k)))) {
			return acc
		} else {
			ov := alGet(om, k)
			if ((ov == nil) || (nv == nil) || alEqual(xctPo(ov), xctPo(nv))) {
				return acc
			} else {
				return alNarrow[XctAmap](alPut(acc, k, xctAvWidenPo(ov, nv)))
			}
		}
	}, nm, nm)
}

// Pointwise widen object positions on a Level B machine state `nst` against prior `old` on repeated loop-header merges.
func xcbWidenPoSt(old any, nst any) any {
	if ((old == nil) || (nst == nil)) {
		return nst
	} else {
		return []any{
			xcbWidenPoMap(alAt(old, 0), alAt(nst, 0)),
			alAt(nst, 1),
			xcbWidenPoMap(alAt(old, 2), alAt(nst, 2)),
			alAt(nst, 3),
		}
	}
}

// Add two fixnums, returning nil if either operand or the sum leaves [-2^58, 2^58] so object positions stay below 2^63.
func xctPoSum(a int64, b int64) any {
	lim := 288230376151711744
	if ((a < alWrap((0 - lim))) || (a > lim) || (b < alWrap((0 - lim))) || (b > lim)) {
		return nil
	} else {
		s := alWrap((a + b))
		if ((s < alWrap((0 - lim))) || (s > lim)) {
			return nil
		} else {
			return s
		}
	}
}

// Shift an object position by a constant (preserving exact integers and `(lo . hi)` intervals).
func xctPoAdd(p any, k int64) any {
	if (p == nil) {
		return nil
	} else {
		s := xctPoSum(xctPoLb(p), k)
		u := xctPoUb(p)
		if (s == nil) {
			return nil
		} else if (!pairp(p)) {
			return s
		} else if numberp(u) {
			su := xctPoSum(u, k)
			if (su == nil) {
				return []any{s}
			} else {
				return alCons(s, su)
			}
		} else {
			return []any{s}
		}
	}
}

// Position of a + b (or a - b): pointer plus a known constant shifts it; a pointer with a known upper bound plus a
// bounded non-negative scalar keeps an exact `(lo . hi)` interval; an exact pointer plus an unbounded nn scalar
// keeps a lower bound `(lo)` (chaining a second unbounded nn offset fails closed against 2^64 wrap).
func xctPoAddsub(a any, b any, subP bool) any {
	pa := xctPo(a)
	pb := xctPo(b)
	if ((!(pa == nil)) && (pb == nil) && alTruthy(xctKnownP(b))) {
		return xctPoAdd(
			pa,
			func() any { if alTruthy(subP) { return alWrap((0 - xctKo(b))) }; return xctKo(b) }(),
		)
	} else if ((!(pa == nil)) && (pb == nil) && (!alTruthy(subP)) && alTruthy(xctNn(b)) && (xctRs(b) == nil)) {
		ua := xctPoUb(pa)
		mb := xctMaxOf(b)
		lbb := xctLbOf(b)
		if (numberp(ua) && numberp(mb) && (mb <= 67108864)) {
			lo0 := func() any { if (numberp(lbb) && (lbb >= 0)) { return xctPoSum(xctPoLb(pa), lbb) }; return xctPoLb(pa) }()
			lo := func() any { if (lo0 == nil) { return xctPoLb(pa) }; return lo0 }()
			hi := xctPoSum(ua, mb)
			if (hi == nil) {
				return []any{lo}
			} else {
				return alCons(lo, hi)
			}
		} else if numberp(pa) {
			return []any{pa}
		} else {
			return nil
		}
	} else if ((!alTruthy(subP)) && (!(pb == nil)) && (pa == nil) && alTruthy(xctKnownP(a))) {
		return xctPoAdd(pb, xctKo(a))
	} else if ((!alTruthy(subP)) && (!(pb == nil)) && (pa == nil) && alTruthy(xctNn(a)) && (xctRs(a) == nil)) {
		ub := xctPoUb(pb)
		ma := xctMaxOf(a)
		lba := xctLbOf(a)
		if (numberp(ub) && numberp(ma) && (ma <= 67108864)) {
			lo0 := func() any { if (numberp(lba) && (lba >= 0)) { return xctPoSum(xctPoLb(pb), lba) }; return xctPoLb(pb) }()
			lo := func() any { if (lo0 == nil) { return xctPoLb(pb) }; return lo0 }()
			hi := xctPoSum(ub, ma)
			if (hi == nil) {
				return []any{lo}
			} else {
				return alCons(lo, hi)
			}
		} else if numberp(pb) {
			return []any{pb}
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Push `;k` for each sorted key `k` of `ks` into `!strbuf` `sb` in O(N).
// local
// !unique: sb: !strbuf
func xctDiSerPush(ks []any, sb Strbuf) string {
	if (ks == nil) {
		return strbufToStr(sb)
	} else {
		return xctDiSerPush(alTail(ks), strbufPushStrBang(strbufPushByteBang(sb, 59), alHead(ks)))
	}
}

// Canonical string serialization of a definite-init key map (`nil` = unreached, `'bot` = r0!=0 bottom).
func xctDiSer(m any) string {
	if (m == nil) {
		return "_"
	} else if alEq(m, alSym("bot")) {
		return "!"
	} else if (alLen(m) == 0) {
		return ""
	} else {
		return xctDiSerPush(mapKeys(m), strbufNew(alWrap((16 * alLen(m)))))
	}
}

// Level B helper: read the definite-init map stored under `"di"` in `st`'s register map.
func xcbDi(st any) XctAmap {
	m := alGet(alAt(st, 0), "di")
	if mapp(m) {
		return m
	} else {
		return map[any]any{}
	}
}

// Level B helper: read the conditional `r0 == 0` definite-init map (`nil` when `'bot` = no `r0 == 0` path reaches `st`).
func xcbDiz(st any) any {
	m := alGet(alAt(st, 0), "diz")
	if alEq(m, alSym("bot")) {
		return nil
	} else if mapp(m) {
		return m
	} else {
		return xcbDi(st)
	}
}

// Level B helper: return `st` with `"di"` updated to `dm` (also updating `"diz"` unless `'bot`).
func xcbSetDi(st any, dm XctAmap) any {
	rm := alPut(alAt(st, 0), "di", dm)
	oz := alGet(rm, "diz")
	rm2 := func() any {
		if alEq(oz, alSym("bot")) {
			return rm
		} else if mapp(oz) {
			return alPut(rm, "diz", xctDiUnion(oz, dm))
		} else {
			return rm
		}
	}()
	return []any{rm2, alAt(st, 1), alAt(st, 2), alAt(st, 3)}
}

// Level B helper: join two `"diz"` entries across a CFG merge (`'bot` is bottom; absent defaults to sibling `"di"`).
func xcbJoinDiz(a any, b any) any {
	xa := func() any {
		if alHas(a, "diz") {
			return alGet(a, "diz")
		} else {
			d := alGet(a, "di")
			if mapp(d) {
				return d
			} else {
				return map[any]any{}
			}
		}
	}()
	xb := func() any {
		if alHas(b, "diz") {
			return alGet(b, "diz")
		} else {
			d := alGet(b, "di")
			if mapp(d) {
				return d
			} else {
				return map[any]any{}
			}
		}
	}()
	if (alEq(xa, alSym("bot")) && alEq(xb, alSym("bot"))) {
		return alSym("bot")
	} else if alEq(xa, alSym("bot")) {
		return xb
	} else if alEq(xb, alSym("bot")) {
		return xa
	} else if (mapp(xa) && mapp(xb)) {
		return xctDiInter(xa, xb)
	} else {
		return map[any]any{}
	}
}

// Level B helper: mark exact aligned word `(id, off)` definitely initialized in `st` when `id` is a non-recursive `l.alloca` region.
func xcbMarkDi(c XaiCfgMap, st any, ids XaiStrList, objrel any, w int64) any {
	alsz := alGet(c, "alsz")
	if ((!(alsz == nil)) &&
		(xavListLen(ids) == 1) &&
		alTruthy(xctFldWordP(objrel, w)) &&
		alHas(alsz, alHead(ids)) &&
		(!(alTruthy(xctAllocaRecP(c, alHead(ids)))))) {
		return xcbSetDi(st, alPut(xcbDi(st), alCat(alHead(ids), ":", alStr(objrel)), true))
	} else {
		return st
	}
}

// Remove all definite-init keys starting with prefix `pfx` from map `m` (preserving `'bot` / non-maps).
func xcbDiDropPfx(m any, pfx string) any {
	if (!mapp(m)) {
		return m
	} else {
		return xavListFold(
			func(acc XctAmap, k string) XctAmap {
				if alTruthy(xavStrStartsWithP(k, pfx)) {
					return alNarrow[XctAmap](alDel(acc, k))
				} else {
					return acc
				}
			},
			m,
			mapKeys(m),
		)
	}
}

// Drop all `di` and `diz` entries matching prefix `pfx` (and callee-private `"au:"` bounds) from register map `regs`.
func xcbRegsDropDiPfx(regs XctAmap, pfx string) XctAmap {
	r1 := func() any { if alHas(regs, "di") { return alPut(regs, "di", xcbDiDropPfx(xcbDiDropPfx(alGet(regs, "di"), pfx), "au:")) }; return regs }()
	r2 := func() any { if alHas(r1, "diz") { return alPut(r1, "diz", xcbDiDropPfx(xcbDiDropPfx(alGet(r1, "diz"), pfx), "au:")) }; return r1 }()
	return r2
}

// True when any register in `st` holding VN `vn` is a public scalar satisfying `(or (not need-nn) (xct-nn v))`.
// local
func xcbVnRefinableP(st any, vn string, needNn bool) bool {
	return xavListAnyP(
		func(k any) bool {
			return (numberp(k) &&
				alEqual(alGet(alAt(st, 3), k), vn) &&
				alTruthy(func() any {
					v := xcbReg(st, k)
					return alAnd(
						(!alTruthy(xctS(v))),
						func() any {
							return alAnd(
								xctScalarP(v),
								func() any {
									return alOr((!alTruthy(needNn)), func() any { return xctNn(v) })
								},
							)
						},
					)
				}()))
		},
		mapKeys(alAt(st, 3)),
	)
}

// Record `"au:<r>:<u>"` in `st1`'s `"di"` map when `xcb-uub-refine` refined an entry-register VN `"e0r<r>"`.
func xcbRecordAuDi(st any, st1 any, vn any, u int64, needNn bool) any {
	if (stringp(vn) &&
		alTruthy(xavStrStartsWithP(vn, "e0r")) &&
		(u > 0) &&
		(u <= 2147483649) &&
		alTruthy(xcbVnRefinableP(st, vn, needNn))) {
		r := xcbDigits(alSub(vn, 3, alLen(vn)), 0, 0)
		if (numberp(r) && (r >= 0) && (r <= 30)) {
			return xcbSetDi(st1, alPut(xcbDi(st1), alCat("au:", alStr(r), ":", alStr(u)), true))
		} else {
			return st1
		}
	} else {
		return st1
	}
}

// Scan pure-leaf MIR callee `fe` (zero stores, zero calls, zero external branches); return `(cons ok written-gprs)`.
// Returns `(cons nil nil)` fail-closed if any instruction may write memory, transfer externally, or is unrecognized.
// local
func xcbLeafWrittenGprs(insts any, a64P bool, w XctAmap) any {
	if (!pairp(insts)) {
		return alCons(true, w)
	} else {
		ins := alHead(insts)
		op := func() any { if pairp(ins) { return alHead(ins) }; return nil }()
		if (!pairp(ins)) {
			return alCons(nil, nil)
		} else if alTruthy(a64P) {
			if alTruthy(func() any {
				__xar_case_k := op
				switch __xar_case_k {
				case alSym("lbl"), alSym("cmp-i"), alSym("cmp-r"), alSym("ccmp-i"), alSym("tst-bm"), alSym("tst-r"), alSym("ret"):
					return true
				default:
					return nil
				}
			}()) {
				return xcbLeafWrittenGprs(alTail(insts), true, w)
			} else if (alTruthy(func() any {
					__xar_case_k := op
					switch __xar_case_k {
					case alSym("bcond"), alSym("cbz"), alSym("cbnz"), alSym("b"):
						return true
					default:
						return nil
					}
				}()) &&
				numberp(nth(func() any { if alEq(op, alSym("b")) { return 1 }; return 2 }(), ins))) {
				return xcbLeafWrittenGprs(alTail(insts), true, w)
			} else if ((alEq(op, alSym("tbz")) || alEq(op, alSym("tbnz"))) && numberp(nth(3, ins))) {
				return xcbLeafWrittenGprs(alTail(insts), true, w)
			} else if (alTruthy(func() any {
					__xar_case_k := op
					switch __xar_case_k {
					case alSym("movz"), alSym("movn"), alSym("movk"), alSym("mov-rr"), alSym("add-i"), alSym("add-r"), alSym("sub-i"), alSym("sub-r"), alSym("and-bm"), alSym("and-bm0"), alSym("orr-bm"), alSym("orr-bm0"), alSym("eor-bm"), alSym("eor-bm0"), alSym("and-r"), alSym("orr-r"), alSym("eor-r"), alSym("ubfm"), alSym("sbfm"), alSym("csel"):
						return true
					default:
						return nil
					}
				}()) &&
				numberp(nth(1, ins))) {
				return xcbLeafWrittenGprs(alTail(insts), true, alPut(w, nth(1, ins), true))
			} else {
				return alCons(nil, nil)
			}
		} else if (!numberp(op)) {
			return alCons(nil, nil)
		} else if ((op == 0) || (op == 10) || (op == 13) || (op == 21) || (op == 22) || (op == 28)) {
			return xcbLeafWrittenGprs(alTail(insts), nil, w)
		} else if (((op == 5) || (op == 7)) &&
			numberp(nth(func() any { if (op == 7) { return 1 }; return 2 }(), ins))) {
			return xcbLeafWrittenGprs(alTail(insts), nil, w)
		} else if ((op == 76) && numberp(nth(2, ins))) {
			return xcbLeafWrittenGprs(alTail(insts), nil, alPut(w, nth(2, ins), true))
		} else if (((op == 1) ||
				(op == 4) ||
				(op == 11) ||
				(op == 12) ||
				(op == 14) ||
				(op == 23) ||
				(op == 24) ||
				(op == 25) ||
				(op == 26) ||
				(op == 27) ||
				(op == 31) ||
				(op == 32) ||
				(op == 33) ||
				(op == 34) ||
				(op == 35) ||
				(op == 36) ||
				(op == 148) ||
				(op == 163)) &&
			numberp(nth(1, ins))) {
			return xcbLeafWrittenGprs(alTail(insts), nil, alPut(w, nth(1, ins), true))
		} else {
			return alCons(nil, nil)
		}
	}
}

// True when GPR `r` may survive across a pure-leaf call (excludes r0, SP, AArch64 x30 via `gmax`, AArch64 IP0/IP1
// linker-veneer scratch `x16`/`x17`, and any register written by the callee).
// local
func xcbAuzGprOkP(r int64, spk int64, gmax int64, a64P bool, wr XctAmap) bool {
	return ((r > 0) &&
		(r < gmax) &&
		(!(r == spk)) &&
		(!(alTruthy(a64P) && ((r == 16) || (r == 17)))) &&
		(!(alHas(wr, r))))
}

// Propagate post-call VN `cvn` to every unmodified GPR (excluding r0, sp, and AArch64 x16/x17/x30) and active aligned
// pure-public-scalar stack slot holding pre-call VN `avn`: returns `(values any-bound-p loc-add)`.
// local
func xcbCallAuzLocs(lks []any, st any, wr XctAmap, loc XctAmap, spk int64, sp any, gmax int64, a64P bool, avn string, cvn string, anyP bool, ladd XctAmap) (any, any) {
	if (lks == nil) {
		return anyP, ladd
	} else {
		lk := alHead(lks)
		if (numberp(lk) && alTruthy(xcbAuzGprOkP(lk, spk, gmax, a64P, wr)) && alEqual(alGet(loc, lk), avn)) {
			v := xcbReg(st, lk)
			if ((!alTruthy(xctS(v))) && alTruthy(xctScalarP(v))) {
				return xcbCallAuzLocs(
					alTail(lks),
					st,
					wr,
					loc,
					spk,
					sp,
					gmax,
					a64P,
					avn,
					cvn,
					true,
					alPut(ladd, lk, cvn),
				)
			} else {
				return xcbCallAuzLocs(alTail(lks), st, wr, loc, spk, sp, gmax, a64P, avn, cvn, anyP, ladd)
			}
		} else if (stringp(lk) && alTruthy(xavStrStartsWithP(lk, "sv"))) {
			e := alGet(loc, lk)
			if (pairp(e) &&
				alEqual(alTail(e), avn) &&
				numberp(alHead(e)) &&
				alTruthy(xcbActiveSlotP(sp, alHead(e)))) {
				v := xcbSlot(st, sp, alHead(e))
				if ((!alTruthy(xctS(v))) && alTruthy(xctScalarP(v))) {
					return xcbCallAuzLocs(
						alTail(lks),
						st,
						wr,
						loc,
						spk,
						sp,
						gmax,
						a64P,
						avn,
						cvn,
						true,
						alPut(ladd, lk, alCons(alHead(e), cvn)),
					)
				} else {
					return xcbCallAuzLocs(alTail(lks), st, wr, loc, spk, sp, gmax, a64P, avn, cvn, anyP, ladd)
				}
			} else {
				return xcbCallAuzLocs(alTail(lks), st, wr, loc, spk, sp, gmax, a64P, avn, cvn, anyP, ladd)
			}
		} else {
			return xcbCallAuzLocs(alTail(lks), st, wr, loc, spk, sp, gmax, a64P, avn, cvn, anyP, ladd)
		}
	}
}

// Loop over `ex-diz` keys recording `"au:<rj>:<u>"` postconditions with one compact `"auv:<idx>:<seq>"` ID per distinct incoming VN.
// local
func xcbCallAuzLoop(dks []any, st any, wr XctAmap, loc XctAmap, spk int64, sp any, gmax int64, a64P bool, lks []any, idx int64, seq int64, vmap XctAmap, auz []any, ladd XctAmap) (any, any) {
	if (dks == nil) {
		return auz, ladd
	} else {
		k := alHead(dks)
		if (!(alTruthy(xavStrStartsWithP(k, "au:")))) {
			return xcbCallAuzLoop(alTail(dks), st, wr, loc, spk, sp, gmax, a64P, lks, idx, seq, vmap, auz, ladd)
		} else {
			c2 := stringFind(k, ":", 3)
			rj := func() any { if (c2 > 3) { return xcbDigits(alSub(k, 3, c2), 0, 0) }; return nil }()
			u := func() any { if (c2 > 3) { return xcbDigits(alSub(k, alWrap((c2 + 1)), alLen(k)), 0, 0) }; return nil }()
			avn := func() any { if numberp(rj) { return xcbVn(st, rj) }; return nil }()
			if ((!numberp(rj)) ||
				(alTruthy(a64P) && ((rj == 16) || (rj == 17))) ||
				(u == nil) ||
				(u <= 0) ||
				(u > 2147483649)) {
				return xcbCallAuzLoop(alTail(dks), st, wr, loc, spk, sp, gmax, a64P, lks, idx, seq, vmap, auz, ladd)
			} else if stringp(avn) {
				ex := alGet(vmap, avn)
				if stringp(ex) {
					return xcbCallAuzLoop(
						alTail(dks),
						st,
						wr,
						loc,
						spk,
						sp,
						gmax,
						a64P,
						lks,
						idx,
						seq,
						vmap,
						func() any { if (alLen(ex) > 0) { return alCons(alCons(ex, u), auz) }; return auz }(),
						ladd,
					)
				} else {
					cvn := alCat("auv:", alStr(idx), ":", alStr(seq))
					anyP, ladd2 := xcbCallAuzLocs(lks, st, wr, loc, spk, sp, gmax, a64P, avn, cvn, nil, ladd)
					return xcbCallAuzLoop(
						alTail(dks),
						st,
						wr,
						loc,
						spk,
						sp,
						gmax,
						a64P,
						lks,
						idx,
						alWrap((seq + 1)),
						alPut(vmap, avn, func() any { if alTruthy(anyP) { return cvn }; return "" }()),
						func() any { if alTruthy(anyP) { return alCons(alCons(cvn, u), auz) }; return auz }(),
						ladd2,
					)
				}
			} else {
				rv := xcbReg(st, rj)
				if (alTruthy(xcbAuzGprOkP(rj, spk, gmax, a64P, wr)) &&
					(!alTruthy(xctS(rv))) &&
					alTruthy(xctScalarP(rv))) {
					ex := alGet(vmap, rj)
					if stringp(ex) {
						return xcbCallAuzLoop(
							alTail(dks),
							st,
							wr,
							loc,
							spk,
							sp,
							gmax,
							a64P,
							lks,
							idx,
							seq,
							vmap,
							alCons(alCons(ex, u), auz),
							ladd,
						)
					} else {
						cvn := alCat("auv:", alStr(idx), ":", alStr(seq))
						return xcbCallAuzLoop(
							alTail(dks),
							st,
							wr,
							loc,
							spk,
							sp,
							gmax,
							a64P,
							lks,
							idx,
							alWrap((seq + 1)),
							alPut(vmap, rj, cvn),
							alCons(alCons(cvn, u), auz),
							alPut(ladd, rj, cvn),
						)
					}
				} else {
					return xcbCallAuzLoop(alTail(dks), st, wr, loc, spk, sp, gmax, a64P, lks, idx, seq, vmap, auz, ladd)
				}
			}
		}
	}
}

// Collect surviving `(cvn . U)` refinements and preserved post-call `loc` VN bindings after a pure-leaf call.
// local
func xcbCallAuzBind(c XaiCfgMap, st any, lbl string, idx int64, exDiz XctAmap) (any, any) {
	dks := mapKeys(exDiz)
	hasAu := xavListAnyP(
		func(k string) bool {
			return xavStrStartsWithP(k, "au:")
		},
		dks,
	)
	a64P := alEqual(alGet(c, "arch"), "a64")
	fe := func() any { if alTruthy(hasAu) { return alGet(alGet(c, "mfns"), lbl) }; return nil }()
	insts := func() any { if (pairp(fe) && (xavListLen(fe) >= 5)) { return nth(4, fe) }; return nil }()
	lw := func() any {
		if (alTruthy(hasAu) &&
			(!(insts == nil)) &&
			(!(alTruthy(alGet(c, "unkwr")))) &&
			(!(alTruthy(alGet(c, "unkst")))) &&
			(!(alTruthy(alGet(c, "unkstk"))))) {
			return xcbLeafWrittenGprs(insts, a64P, map[any]any{})
		} else {
			return alCons(nil, nil)
		}
	}()
	if (!alTruthy(alHead(lw))) {
		return nil, map[any]any{}
	} else {
		wr := func() any { if alTruthy(a64P) { return alPut(alPut(alTail(lw), 16, true), 17, true) }; return alTail(lw) }()
		loc := alAt(st, 3)
		spk := alMapGetOr(c, "spreg", 4)
		sp := xctSo(xcbReg(st, spk))
		gmax := func() any { if alTruthy(a64P) { return 30 }; return 16 }()
		lks := mapKeys(loc)
		return xcbCallAuzLoop(
			dks,
			st,
			wr,
			loc,
			spk,
			sp,
			gmax,
			a64P,
			lks,
			idx,
			0,
			map[any]any{},
			nil,
			map[any]any{},
		)
	}
}

// Build post-call `loc0` for `xcb-user-call`, binding `diz:<rvn>` (without `"au:"`), `auz:<rvn>`, and surviving `"auv:..."` VNs.
func xcbCallLoc0(c XaiCfgMap, st any, lbl string, tailP bool, idx int64, exDiz any, cpfx string) XctAmap {
	if (alTruthy(tailP) || (!mapp(exDiz)) || (alLen(exDiz) == 0)) {
		return map[any]any{}
	} else {
		rvn := xcbFresh(idx)
		edz0 := xcbDiDropPfx(exDiz, cpfx)
		edz := xcbDiDropPfx(edz0, "au:")
		auz, ladd := xcbCallAuzBind(c, st, lbl, idx, edz0)
		m0 := func() any { if ((alLen(edz) > 0) || pairp(auz)) { return alPut(ladd, 0, rvn) }; return map[any]any{} }()
		m1 := func() any { if (alLen(edz) > 0) { return alPut(m0, alCat("diz:", rvn), edz) }; return m0 }()
		if pairp(auz) {
			return alNarrow[XctAmap](alPut(m1, alCat("auz:", rvn), auz))
		} else {
			return m1
		}
	}
}

// True when register `x30` currently holds the uncorrupted incoming return address on AArch64.
func xcbA64LrRegP(st any) bool {
	v := alGet(alAt(st, 0), "lr-reg")
	return ((!(v == nil)) && alTruthy(xctKnownP(v)) && (xctKo(v) == 1))
}

// Record explicit saved-link-register (`x30`) provenance for AArch64 stack slot `entry_sp - 8`.
func xcbA64MarkLrSlot(st any) any {
	return []any{alPut(alAt(st, 0), "lr-slot", xctConst(1)), alAt(st, 1), alAt(st, 2), alAt(st, 3)}
}

// True when AArch64 stack slot `entry_sp - 8` is active, public, and holds explicit saved-`x30` provenance.
func xcbA64LrSavedP(c XaiCfgMap, st any, sp any) bool {
	lv := alGet(alAt(st, 0), "lr-slot")
	return (alEqual(alGet(c, "arch"), "a64") &&
		numberp(sp) &&
		(sp <= -16) &&
		alHas(alAt(st, 2), -8) &&
		(!(alTruthy(xctS(alGet(alAt(st, 2), -8))))) &&
		(!(lv == nil)) &&
		alTruthy(xctKnownP(lv)) &&
		(xctKo(lv) == 1))
}

// Preserve AArch64 saved-`x30` slot `entry_sp - 8` ONLY when `disjoint-p` proves the call's write spans
// cannot overlap the saved-LR slot AND explicit `lr-slot` provenance holds.
func xcbRestoreA64Lr(c XaiCfgMap, st any, st2 any, sp any, disjointP bool) any {
	if (alTruthy(disjointP) && alTruthy(xcbA64LrSavedP(c, st, sp))) {
		return xcbA64MarkLrSlot(xcbSetSlot(st2, sp, -8, xctPub()))
	} else {
		return st2
	}
}

// True when `v` is a public, non-stack pointer attributed exclusively to external borrowed `"rawbuf"` region(s)
// at exact zero offset (`po == 0`, never a shifted/interval pointer that could escape its borrowed buffer).
func xctZcRawbufPtrP(c XaiCfgMap, v any) bool {
	rs := xctRs(v)
	alsz := alGet(c, "alsz")
	return ((!(v == nil)) &&
		(!alTruthy(xctS(v))) &&
		(xctSo(v) == nil) &&
		(!(rs == nil)) &&
		alEqual(xctPo(v), 0) &&
		alTruthy(alMapFold(func(ok bool, id string, _v any) bool {
			return (alTruthy(ok) &&
				(!(alEqual(id, "unk"))) &&
				(!(alEqual(id, "tcb"))) &&
				((alsz == nil) || (!(alHas(alsz, id)))) &&
				alEqual(alAt(xctRgGet(c, id), 3), "rawbuf"))
		}, true, rs)))
}

// True when `(pv, cv)` is an exact unmodified entry borrowed-span pair (`"p:arg<i>"` + fixnum `"c:arg<i>"` on single
// `"rawbuf"` region `arg<i>` at `po == 0`), proving `rt_ffi_val_to_{u64,i64}` decode a caller-owned disjoint span.
// local
func xcbZcFfiSpanOkP(c XaiCfgMap, pv any, cv any) bool {
	pz := func() any { if (pv == nil) { return nil }; return xctZct(pv) }()
	cz := func() any { if (cv == nil) { return nil }; return xctZct(cv) }()
	rs := func() any { if (pv == nil) { return nil }; return xctRs(pv) }()
	return (alTruthy(xctZcRawbufPtrP(c, pv)) &&
		(!(cv == nil)) &&
		(!alTruthy(xctS(cv))) &&
		(xctSo(cv) == nil) &&
		(xctRs(cv) == nil) &&
		alTruthy(xctFixnumP(cv)) &&
		stringp(pz) &&
		stringp(cz) &&
		alTruthy(xavStrStartsWithP(pz, "p:")) &&
		alTruthy(xavStrStartsWithP(cz, "c:")) &&
		alTruthy(func() any {
			id := alSub(pz, 2, alLen(pz))
			return (alEqual(alSub(cz, 2, alLen(cz)), id) && (alLen(rs) == 1) && alHas(rs, id))
		}()))
}

// Fixed byte capacity written by a context `_init` or `_wipe` `rt_ffi_zc_*` wrapper, or 0 (fail closed).
// local
func xcbZcFfiCtxNeed(name string) int64 {
	if (alEqual(name, "rt_ffi_zc_aes128_ecb_ctx_init") ||
		alEqual(name, "rt_ffi_zc_aes128_ecb_ctx_wipe")) {
		return 256
	} else if (alEqual(name, "rt_ffi_zc_aes256_ecb_ctx_init") ||
		alEqual(name, "rt_ffi_zc_aes256_ecb_ctx_wipe")) {
		return 320
	} else if (alEqual(name, "rt_ffi_zc_aes128_gcm_ctx_init") ||
		alEqual(name, "rt_ffi_zc_aes128_gcm_ctx_wipe") ||
		alEqual(name, "rt_ffi_zc_aes256_gcm_ctx_init") ||
		alEqual(name, "rt_ffi_zc_aes256_gcm_ctx_wipe")) {
		return 2048
	} else {
		return 0
	}
}

// True when `pv` is an exact, unmodified boxed entry parameter carrying validated fixed-capacity context provenance
// `"ctx:arg<i>:<sz>"` on single `"rawbuf"` region `arg<i>` at `po == 0` with attested capacity `sz >= need`.
// local
func xcbZcFfiCtxOkP(c XaiCfgMap, pv any, need int64) bool {
	pz := func() any { if (pv == nil) { return nil }; return xctZct(pv) }()
	rs := func() any { if (pv == nil) { return nil }; return xctRs(pv) }()
	return ((need > 0) &&
		alTruthy(xctZcRawbufPtrP(c, pv)) &&
		stringp(pz) &&
		alTruthy(xavStrStartsWithP(pz, "ctx:arg")) &&
		alTruthy(func() any {
			k := stringFind(pz, ":", 4)
			return alAnd(
				(k > 7),
				func() any {
					return alAnd(
						(alWrap((k + 1)) < alLen(pz)),
						func() any {
							return func() any {
								id := alSub(pz, 4, k)
								e := xctDigitsEnd(pz, alWrap((k + 1)))
								nd := alWrap((e - alWrap((k + 1))))
								return ((e == alLen(pz)) &&
									(nd > 0) &&
									(nd <= 10) &&
									(xctDigitsVal(pz, alWrap((k + 1)), e, 0) >= need) &&
									(alLen(rs) == 1) &&
									alHas(rs, id))
							}()
						},
					)
				},
			)
		}()))
}

// Exact output destination argument index list for each of the 38 `rt_ffi_zc_*` wrappers (matching `xcb-zc-ffi-disjoint-p`).
// local
func xcbZcFfiOutIdxs(name string) []int64 {
	if alEqual(name, "rt_ffi_zc_sha256") {
		return []any{2}
	} else if (alTruthy(xavStrEndsWithP(name, "_ctx_init")) || alTruthy(xavStrEndsWithP(name, "_ctx_wipe"))) {
		return []any{0}
	} else if (alTruthy(xavStrEndsWithP(name, "_ctx_encrypt_block")) ||
		alTruthy(xavStrEndsWithP(name, "_ctx_hp_mask"))) {
		return []any{3}
	} else if (alEqual(name, "rt_ffi_zc_hmac_sha256") ||
		alEqual(name, "rt_ffi_zc_hmac_sha256_trunc") ||
		alEqual(name, "rt_ffi_zc_aes128_ecb_block") ||
		alEqual(name, "rt_ffi_zc_aes256_ecb_block") ||
		alEqual(name, "rt_ffi_zc_chacha20_hp_mask") ||
		alEqual(name, "rt_ffi_zc_hkdf_sha256_extract") ||
		alEqual(name, "rt_ffi_zc_hkdf_sha256_expand")) {
		return []any{4}
	} else if alEqual(name, "rt_ffi_zc_chacha20_block") {
		return []any{5}
	} else if alEqual(name, "rt_ffi_zc_hkdf_sha256_expand_label") {
		return []any{6}
	} else if alEqual(name, "rt_ffi_zc_chacha20_xor") {
		return []any{7}
	} else if alTruthy(xavStrEndsWithP(name, "_ctx_seal")) {
		return []any{7, 9}
	} else if (alTruthy(xavStrEndsWithP(name, "_ctx_open")) ||
		alTruthy(xavStrEndsWithP(name, "_ctx_open_noclobb"))) {
		return []any{9}
	} else if alTruthy(xavStrEndsWithP(name, "_seal")) {
		return []any{8, 10}
	} else if (alTruthy(xavStrEndsWithP(name, "_open")) || alTruthy(xavStrEndsWithP(name, "_open_noclobb"))) {
		return []any{10}
	} else {
		return nil
	}
}

// True when any declared output destination pointer argument of `rt_ffi_zc_*` helper `name` carries TCB provenance
// (strictly bounded to `name`'s ABI output slots, never scanning unused argument registers).
func xcbZcFfiOutHasTcP(name string, args []any) bool {
	n := xavListLen(args)
	return xavListAnyP(
		func(idx int64) bool {
			return ((idx < n) && alTruthy(xcaTcP(xctArg(args, idx))))
		},
		xcbZcFfiOutIdxs(name),
	)
}

// Value a runtime helper writes through its first argument (an element set, a strbuf push, an in-place vector
// transform or the in-place `strbuf-to-str` retag), or nil when it writes nothing through it.
func xcbRtWriteAv(name string, args []any) any {
	kind := xctRtKind(name)
	if alEqual(kind, "vset") {
		return xctArg(args, 2)
	} else if alEqual(kind, "sbpush") {
		return xctArg(args, 1)
	} else if (alTruthy(xavStrStartsWithP(name, "rt_fbip_")) &&
		(alEqual(kind, "vntt") ||
			alEqual(kind, "vpqmul") ||
			alEqual(kind, "vecc") ||
			alEqual(kind, "sbstr") ||
			alEqual(kind, "sbpush-str") ||
			alEqual(kind, "sbpush-slice") ||
			alEqual(kind, "argon2-fill") ||
			alEqual(kind, "sslot-seal-into") ||
			alEqual(kind, "sslot-open-into") ||
			alEqual(kind, "sslot-ecb-into") ||
			alEqual(kind, "sslot-quic-seal") ||
			alEqual(kind, "sslot-quic-open"))) {
		return xctSec()
	} else {
		return nil
	}
}

// Level B write-effect transfer for `rt_ffi_zc_*`: preserves active stack-slot facts and `tcself` when every output
// span is proven disjoint; otherwise invalidates all stack slots, AArch64 saved LR, and x86-64 `tcself` (`xcb-unk-store`).
func xcbRtZcFfiUnkWrite(c XaiCfgMap, st any, name string, args []any, where string) any {
	d := xctMk(true, 0, 0, nil, nil, xctUnkRs(), nil)
	hasTc := xcbZcFfiOutHasTcP(name, args)
	disj := alAnd((!alTruthy(hasTc)), func() any { return xcbZcFfiDisjointP(c, name, args) })
	if alTruthy(disj) {
		return alValues(xcbSticky(c, "unkptr", true), xcbDropSv(st))
	} else if alTruthy(hasTc) {
		return xcbUnkStore(xcbTcStoreCheck(c, nil, 8, d, where), st, d)
	} else {
		return xcbUnkStore(c, st, d)
	}
}

// True when every output `(ptr, cap)` span written by `rt_ffi_zc_*` helper `name` is an exact, unmodified boxed
// entry borrowed-buffer parameter pair (or fixed-capacity context parameter `>= need`), proven disjoint from stack/TCB.
func xcbZcFfiDisjointP(c XaiCfgMap, name string, args []any) bool {
	if alEqual(name, "rt_ffi_zc_sha256") {
		return xcbZcFfiSpanOkP(c, xctArg(args, 2), xctArg(args, 3))
	} else if (alTruthy(xavStrEndsWithP(name, "_ctx_init")) || alTruthy(xavStrEndsWithP(name, "_ctx_wipe"))) {
		return xcbZcFfiCtxOkP(c, xctArg(args, 0), xcbZcFfiCtxNeed(name))
	} else if (alTruthy(xavStrEndsWithP(name, "_ctx_encrypt_block")) ||
		alTruthy(xavStrEndsWithP(name, "_ctx_hp_mask"))) {
		return xcbZcFfiSpanOkP(c, xctArg(args, 3), xctArg(args, 4))
	} else if (alEqual(name, "rt_ffi_zc_hmac_sha256") ||
		alEqual(name, "rt_ffi_zc_hmac_sha256_trunc") ||
		alEqual(name, "rt_ffi_zc_aes128_ecb_block") ||
		alEqual(name, "rt_ffi_zc_aes256_ecb_block") ||
		alEqual(name, "rt_ffi_zc_chacha20_hp_mask") ||
		alEqual(name, "rt_ffi_zc_hkdf_sha256_extract") ||
		alEqual(name, "rt_ffi_zc_hkdf_sha256_expand")) {
		return xcbZcFfiSpanOkP(c, xctArg(args, 4), xctArg(args, 5))
	} else if alEqual(name, "rt_ffi_zc_chacha20_block") {
		return xcbZcFfiSpanOkP(c, xctArg(args, 5), xctArg(args, 6))
	} else if alEqual(name, "rt_ffi_zc_hkdf_sha256_expand_label") {
		return xcbZcFfiSpanOkP(c, xctArg(args, 6), xctArg(args, 7))
	} else if alEqual(name, "rt_ffi_zc_chacha20_xor") {
		return xcbZcFfiSpanOkP(c, xctArg(args, 7), xctArg(args, 8))
	} else if alTruthy(xavStrEndsWithP(name, "_ctx_seal")) {
		return (alTruthy(xcbZcFfiSpanOkP(c, xctArg(args, 7), xctArg(args, 8))) &&
			alTruthy(xcbZcFfiSpanOkP(c, xctArg(args, 9), xctArg(args, 10))))
	} else if (alTruthy(xavStrEndsWithP(name, "_ctx_open")) ||
		alTruthy(xavStrEndsWithP(name, "_ctx_open_noclobb"))) {
		return xcbZcFfiSpanOkP(c, xctArg(args, 9), xctArg(args, 10))
	} else if alTruthy(xavStrEndsWithP(name, "_seal")) {
		return (alTruthy(xcbZcFfiSpanOkP(c, xctArg(args, 8), xctArg(args, 9))) &&
			alTruthy(xcbZcFfiSpanOkP(c, xctArg(args, 10), xctArg(args, 11))))
	} else if (alTruthy(xavStrEndsWithP(name, "_open")) || alTruthy(xavStrEndsWithP(name, "_open_noclobb"))) {
		return xcbZcFfiSpanOkP(c, xctArg(args, 10), xctArg(args, 11))
	} else {
		return nil
	}
}

// True when any entry in `mnames` (MIR-label -> AIR-fn-name map) has value `want`.
func xcbMnamesHasValP(m XctAmap, want string) bool {
	return (mapp(m) &&
		alTruthy(xavListAnyP(
			func(k string) bool {
				return alEqual(alGet(m, k), want)
			},
			mapKeys(m),
		)))
}

// Tighten public scalar `v` with proven non-negative exclusive upper bound `u` (never widening existing `uub`).
// local
func xcbTightenUub(v any, u int64) any {
	if ((!(v == nil)) && (!alTruthy(xctS(v))) && alTruthy(xctScalarP(v))) {
		old := xctUub(v)
		nu := func() any { if (numberp(old) && (old < u)) { return old }; return u }()
		v1 := alPut(xctWithNn(v), 12, nu)
		if (nu <= 2147483649) {
			return alPut(v1, 4, true)
		} else {
			return v1
		}
	} else {
		return v
	}
}

// Level B helper: apply conditional zero-return `diz:<vn>` definite-init and `auz:<vn>` VN-checked bounds onto `st`.
func xcbApplyDiz(st any, sp any, vn any) any {
	if (vn == nil) {
		return st
	} else {
		diz := alGet(alAt(st, 3), alCat("diz:", alStr(vn)))
		st1 := func() any { if (mapp(diz) && (alLen(diz) > 0)) { return xcbSetDi(st, xctDiUnion(xcbDi(st), diz)) }; return st }()
		auz := alGet(alAt(st1, 3), alCat("auz:", alStr(vn)))
		if (!pairp(auz)) {
			return st1
		} else {
			return xavListFold(
				func(acc any, e any) any {
					cvn := alHead(e)
					u := alTail(e)
					if (stringp(cvn) && numberp(u)) {
						return xcbVnMap(
							acc,
							sp,
							cvn,
							func(v any) any {
								return xcbTightenUub(v, u)
							},
						)
					} else {
						return acc
					}
				},
				st1,
				auz,
			)
		}
	}
}

// Byte width of a supported AIR-L vector type `(type (v T N))` or `(type (vec T N))` (8, 16, 32, or 64 bytes),
// or 0 (fail closed) on invalid element type, non-fixnum/out-of-range lane count, or unsupported vector width.
// local
func xctVtypeBytes(tform any) int64 {
	if (pairp(tform) && alEqual(xavAirId(alHead(tform)), "type") && pairp(alTail(tform))) {
		vt := alHead(alTail(tform))
		vk := func() any { if pairp(vt) { return xavAirId(alHead(vt)) }; return "" }()
		if (pairp(vt) &&
			(alEqual(vk, "v") || alEqual(vk, "vec")) &&
			(xavListLen(vt) == 3) &&
			alTruthy(fixnump(nth(2, vt))) &&
			(nth(2, vt) > 0) &&
			(nth(2, vt) <= 64)) {
			el := xavAirId(nth(1, vt))
			eb := func() any {
				if (alEqual(el, "i8") || alEqual(el, "u8")) {
					return 1
				} else if (alEqual(el, "i16") || alEqual(el, "u16")) {
					return 2
				} else if (alEqual(el, "i32") || alEqual(el, "u32") || alEqual(el, "f32")) {
					return 4
				} else if (alEqual(el, "i64") ||
					alEqual(el, "u64") ||
					alEqual(el, "f64") ||
					alEqual(el, "val") ||
					alEqual(el, "ptr")) {
					return 8
				} else {
					return 0
				}
			}()
			w := func() any { if (eb > 0) { return alWrap((eb * nth(2, vt))) }; return 0 }()
			if ((w == 8) || (w == 16) || (w == 32) || (w == 64)) {
				return w
			} else {
				return 0
			}
		} else {
			return 0
		}
	} else {
		return 0
	}
}

// Level A transfer for `v.load ((type V) base off)`: checks base, offset, and `l.alloca` span bounds, reading vector width.
func xctEvalVload(c XaiCfgMap, dsts []any, args []any) XaiCfgMap {
	if (xavListLen(args) < 3) {
		return xctViol(c, alCat(xctWhere(c), ": malformed v.load arity (fail closed)"))
	} else {
		base := xctOpnd(c, nth(1, args))
		off := xctOpnd(c, nth(2, args))
		w := xctVtypeBytes(nth(0, args))
		if (!(alTruthy(xctAllP([]any{base, off})))) {
			return c
		} else if (w <= 0) {
			return xctViol(c, alCat(xctWhere(c), ": unrecognized vector type in v.load (fail closed)"))
		} else {
			c1 := xctAddrCheck(c, "v.load", base, xctConst(0), off)
			ids0 := xctBaseIds(base)
			disp := xctDispOf(nth(2, args))
			dynD := (disp == nil)
			raw := xctObjrel(base, disp, nil, nil)
			orel := xctOrelW(raw, w)
			oerr, alw := xctAllocaAccessCheck(
	c1,
	ids0,
	base,
	dynD,
	func() any { if alTruthy(dynD) { return off }; return nil }(),
	1,
	func() any { if alTruthy(dynD) { return 0 }; return disp }(),
	raw,
	w,
)
			c1b := func() any { if (oerr == nil) { return c1 }; return xctViol(c1, alCat(xctWhere(c1), ": ", oerr)) }()
			rids := func() any { if alTruthy(alw) { return alCons("unk", xcbAllocaAllIds(c1b, ids0)) }; return ids0 }()
			s, _ := xctRgReadLoop(
	c1b,
	rids,
	func() any { if alTruthy(alw) { return nil }; return orel }(),
	nil,
	true,
)
			return xctDefDsts(c1b, dsts, xctMk(s, 0, 0, nil, nil, nil, nil))
		}
	}
}

// Level A transfer for `v.store ((type V) base off val)`: checks base, offset, and `l.alloca` span bounds, joining val taint.
func xctEvalVstore(c XaiCfgMap, args []any) XaiCfgMap {
	if (xavListLen(args) < 4) {
		return xctViol(c, alCat(xctWhere(c), ": malformed v.store arity (fail closed)"))
	} else {
		base := xctOpnd(c, nth(1, args))
		off := xctOpnd(c, nth(2, args))
		val := xctOpnd(c, nth(3, args))
		w := xctVtypeBytes(nth(0, args))
		if (!(alTruthy(xctAllP([]any{base, off, val})))) {
			return c
		} else if (w <= 0) {
			return xctViol(c, alCat(xctWhere(c), ": unrecognized vector type in v.store (fail closed)"))
		} else {
			c1 := xctAddrCheck(c, "v.store", base, xctConst(0), off)
			ids0 := xctBaseIds(base)
			disp := xctDispOf(nth(2, args))
			dynD := (disp == nil)
			raw := xctObjrel(base, disp, nil, nil)
			orel := xctOrelW(raw, w)
			oerr, alw := xctAllocaAccessCheck(
	c1,
	ids0,
	base,
	dynD,
	func() any { if alTruthy(dynD) { return off }; return nil }(),
	1,
	func() any { if alTruthy(dynD) { return 0 }; return disp }(),
	raw,
	w,
)
			c1b := func() any { if (oerr == nil) { return c1 }; return xctViol(c1, alCat(xctWhere(c1), ": ", oerr)) }()
			wids := func() any { if alTruthy(alw) { return alCons("unk", xcbAllocaAllIds(c1b, ids0)) }; return ids0 }()
			return xctRgWriteLoop(
				c1b,
				wids,
				func() any { if alTruthy(alw) { return nil }; return orel }(),
				xctStoreTaint(c1b, val),
				nil,
			)
		}
	}
}

// Exact public-only summary for OS capability probes (`getenv`, `getauxval`) in `--ct-rt` mode only:
// rejects any secret, stack, or unattributed pointer passed to `getenv`, and fails closed on every other symbol.
func xctRtExtProbeApply(c XaiCfgMap, name string, args []any, where string) any {
	if (!(alTruthy(alGet(c, "rt-mode")))) {
		return alValues(xctViol(c, alCat(where, ": external C call ", name, " forbidden outside --ct-rt (fail closed)")), xctTop(), nil)
	} else if alEqual(name, "getenv") {
		a0 := xctArg(args, 0)
		c1 := xctNeedPub(c, a0, "name pointer passed to getenv", where)
		c2 := func() any {
			if (!(xctSo(a0) == nil)) {
				return xctViol(c1, alCat(where, ": stack pointer passed to getenv (fail closed)"))
			} else if (!alTruthy(xctZcAttrPtrP(a0))) {
				return xctViol(c1, alCat(where, ": unattributed pointer passed to getenv (fail closed)"))
			} else if alTruthy(xctReachSecretP(c1, a0)) {
				return xctViol(c1, alCat(where, ": secret string content passed to getenv (fail closed)"))
			} else {
				return c1
			}
		}()
		return alValues(c2, xctPtrAv("const", "obj"), true)
	} else if alEqual(name, "getauxval") {
		a0 := xctArg(args, 0)
		c1 := xctNeedPub(c, a0, "type passed to getauxval", where)
		c2 := func() any { if alTruthy(xctReachSecretP(c1, a0)) { return xctViol(c1, alCat(where, ": secret input passed to getauxval (fail closed)")) }; return c1 }()
		return alValues(c2, xctPub(), true)
	} else {
		return alValues(xctViol(c, alCat(where, ": unaudited external C call ", name, " (fail closed)")), xctTop(), nil)
	}
}

// Level A transfer for `call.ext.raw ((sym NAME) (i nfixed) args...)` in `--ct-rt` mode.
func xctEvalExtRaw(c XaiCfgMap, dsts []any, args []any) XaiCfgMap {
	name := xctSymName(alHead(args))
	avs := xctOpnds(c, alTail(alTail(args)))
	where := xctWhere(c)
	if (!alTruthy(xctAllP(avs))) {
		return c
	} else if (name == nil) {
		return xctViol(c, alCat(where, ": indirect call.ext.raw (fail closed)"))
	} else {
		c2, r, _ := xctRtExtProbeApply(c, name, avs, where)
		return xctDefDsts(c2, dsts, r)
	}
}

// True when `v` is a non-stack pointer whose every region in `rs` is attributed (not nil, not `"unk"`, not `"tcb"`).
// local
func xctZcAttrPtrP(v any) bool {
	rs := func() any { if (v == nil) { return nil }; return xctRs(v) }()
	return ((!(v == nil)) &&
		(xctSo(v) == nil) &&
		(!(rs == nil)) &&
		alTruthy(xavListAllP(
			func(id string) bool {
				return ((!(alEqual(id, "unk"))) && (!(alEqual(id, "tcb"))))
			},
			mapKeys(rs),
		)))
}

// True when `v` is an attributed non-stack pointer whose tracked offset `po` survived address computation with finite
// non-negative bounds (`0 <= lb(po) <= ub(po)`), rejecting bitwise-mangled, negative, or unbounded pointers.
// local
func xctZcProvenPtrP(v any) bool {
	po := func() any { if (v == nil) { return nil }; return xctPo(v) }()
	lo := xctPoLb(po)
	hi := xctPoUb(po)
	return (alTruthy(xctZcAttrPtrP(v)) && numberp(lo) && (lo >= 0) && numberp(hi))
}

// Proven non-negative inclusive byte/count upper bound of scalar `v` in `[0, lim]`, or nil when unproved.
// local
func xctZcLenUb(v any, lim int64) any {
	if (v == nil) {
		return nil
	} else if (alTruthy(xctKnownP(v)) && (xctKo(v) >= 0) && (xctKo(v) <= lim)) {
		return xctKo(v)
	} else if (alTruthy(xctNn(v)) &&
		alTruthy(xctScalarP(v)) &&
		numberp(xctMaxOf(v)) &&
		(xctMaxOf(v) >= 0) &&
		(xctMaxOf(v) <= lim)) {
		return xctMaxOf(v)
	} else {
		return nil
	}
}

// True when `pv` has surviving provenance (`xct-zc-proven-ptr-p`) and `nbytes` is a proven non-negative upper bound
// whose span end `ub(po) + nbytes` does not overflow 61-bit offsets.
// local
func xctZcSpanBoundP(pv any, nbytes any) bool {
	return (alTruthy(xctZcProvenPtrP(pv)) &&
		alTruthy(fixnump(nbytes)) &&
		(nbytes >= 0) &&
		(!(xcbFxAdd(xctPoUb(xctPo(pv)), nbytes) == nil)))
}

// Read exact aligned 8-byte `ctx` slot `off` from `ids`, verifying it exists in `fld` and is public: `(values c av ok)`.
// local
func xctZcCtxWord(c XaiCfgMap, ids XaiStrList, off int64, name string, where string) any {
	fv := xctFldLoad(c, ids, off, 8)
	if (fv == nil) {
		return alValues(xctViol(
			c,
			alCat(where, ": unverified or missing ctx[", alStr(off), "] word passed to ", name, " (fail closed)"),
		), xctTop(), nil)
	} else if alTruthy(xctS(fv)) {
		return alValues(xctViol(
			c,
			alCat(where, ": secret ctx[", alStr(off), "] metadata word passed to ", name, " (fail closed)"),
		), fv, nil)
	} else {
		return alValues(c, fv, true)
	}
}

// Verify all `offs` in `ctx` are present and public, returning `(values c words-map ok)`.
// local
func xctZcCtxCheck(c XaiCfgMap, ids XaiStrList, offs []any, name string, where string, wm XctAmap, ok bool) (any, any, any) {
	if (offs == nil) {
		return c, wm, ok
	} else {
		c1, v, wok := xctZcCtxWord(c, ids, alHead(offs), name, where)
		return xctZcCtxCheck(
			c1,
			ids,
			alTail(offs),
			name,
			where,
			alPut(wm, alHead(offs), v),
			alAnd(ok, func() any { return wok }),
		)
	}
}

// True when `fn` is one of the audited `--ct-rt` HW AEAD open wrappers whose HW leaf already discharged the
// single `--ct-leaf`-audited MAC verdict branch.
// local
func xctZcHwOpenOwnerP(fn string) bool {
	return (alEqual(fn, "rt_zc_aes_gcm_open_k") ||
		alEqual(fn, "rt_zc_aes128_gcm_open_ctx") ||
		alEqual(fn, "rt_zc_aes256_gcm_open_ctx") ||
		alEqual(fn, "rt_zc_aes_gcm_open_noclobb_k") ||
		alEqual(fn, "rt_zc_aes128_gcm_open_noclobb_ctx") ||
		alEqual(fn, "rt_zc_aes256_gcm_open_noclobb_ctx") ||
		alEqual(fn, "rt_zc_aes_gcm_ctx_open_k") ||
		alEqual(fn, "rt_zc_aes128_gcm_ctx_open_ctx") ||
		alEqual(fn, "rt_zc_aes256_gcm_ctx_open_ctx") ||
		alEqual(fn, "rt_zc_aes_gcm_ctx_open_noclobb_k") ||
		alEqual(fn, "rt_zc_aes128_gcm_ctx_open_noclobb_ctx") ||
		alEqual(fn, "rt_zc_aes256_gcm_ctx_open_noclobb_ctx") ||
		alEqual(fn, "rt_zc_cc_aead_hw") ||
		alEqual(fn, "rt_zc_chacha20_poly1305_open_ctx") ||
		alEqual(fn, "rt_zc_chacha20_poly1305_open_noclobb_ctx"))
}

// Fail-closed `l.alloca` size check for a buffer pointer `pv` accessed for up to `nbytes` bytes: returns error suffix or nil.
func xctZcBufAllocaErr(c XaiCfgMap, pv any, nbytes any, role string, name string) *string {
	alsz := alGet(c, "alsz")
	if ((alsz == nil) || (xctRs(pv) == nil)) {
		return nil
	} else {
		po := xctPo(pv)
		lo := xctPoLb(po)
		hi := xctPoUb(po)
		return xavListFold(
			func(acc any, id string) any {
				if (!(acc == nil)) {
					return acc
				} else {
					sz := alGet(alsz, id)
					if (!numberp(sz)) {
						return nil
					} else {
						hiEnd := func() any { if (numberp(hi) && alTruthy(fixnump(nbytes)) && (nbytes >= 0)) { return xcbFxAdd(hi, nbytes) }; return nil }()
						if ((!numberp(lo)) || (lo < 0) || (hiEnd == nil) || (hiEnd > sz)) {
							return alCat(role, " buffer into l.alloca region ", id, " (size ", alStr(sz), ") not proven in-bounds in ", name, " (fail closed)")
						} else {
							return nil
						}
					}
				}
			},
			nil,
			mapKeys(xctRs(pv)),
		)
	}
}

// Enumerate all possible values in `0..7` of public value `cmv`, or nil if not proven strictly within `{0, 2, 3, 6}`.
// local
func xctZcEcbModes(cmv any) any {
	if (alTruthy(xctS(cmv)) || (!alTruthy(xctHz(cmv))) || (!((xctKz(cmv) & 65528) == 65528))) {
		return nil
	} else {
		kz := xctKz(cmv)
		ko := xctKo(cmv)
		poss := xavListFold(
			func(acc []any, m int64) []any {
				if (((m & kz) == 0) && ((m & ko) == ko)) {
					return alCons(m, acc)
				} else {
					return acc
				}
			},
			nil,
			[]any{7, 6, 5, 4, 3, 2, 1, 0},
		)
		if ((!(poss == nil)) &&
			alTruthy(xavListAllP(
				func(m int64) bool {
					return ((m == 0) || (m == 2) || (m == 3) || (m == 6))
				},
				poss,
			))) {
			return poss
		} else {
			return nil
		}
	}
}

// True when every target region of `pv` has a proven byte bound >= `need` (`l.alloca` with `ub(po)+need <= sz`,
// or exact unmodified fixed-capacity context parameter `ctx:arg<i>:<sz>` with `sz >= need`).
// local
func xctZcSrcSpanProvenP(c XaiCfgMap, pv any, need int64) bool {
	return (alTruthy(xctZcSpanBoundP(pv, need)) &&
		(alTruthy(xcbZcFfiCtxOkP(c, pv, need)) ||
			alTruthy(func() any {
				alsz := alGet(c, "alsz")
				hi := xctPoUb(xctPo(pv))
				return alAnd(
					(!(alsz == nil)),
					func() any {
						return alAnd(
							numberp(hi),
							func() any {
								return func() any {
									hend := xcbFxAdd(hi, need)
									return alAnd(
										(!(hend == nil)),
										func() any {
											return xavListAllP(
												func(id string) bool {
													sz := alGet(alsz, id)
													return (numberp(sz) && (hend <= sz))
												},
												mapKeys(xctRs(pv)),
											)
										},
									)
								}()
							},
						)
					},
				)
			}())))
}

// Append all `al:...` region ids in `c["alsz"]` except `excl` onto `ids` (keeps pre-call `ctx` `fld` live so
// fixpoint round 2 preserves the root-cause `l.alloca` violation while widening every other stack buffer).
// local
func xctZcWidenOtherAllocas(c XaiCfgMap, ids XaiStrList, excl XaiStrList) XaiStrList {
	alsz := alGet(c, "alsz")
	if (alsz == nil) {
		return ids
	} else {
		return xavListFold(
			func(acc XaiStrList, id string) XaiStrList {
				if (!(member(id, excl) == nil)) {
					return acc
				} else {
					return alCons(id, acc)
				}
			},
			ids,
			mapKeys(alsz),
		)
	}
}

// Exact CT summary for the `--ct-leaf`-audited AES-128/256-ECB HW leaves (`rt_aead_aes{128,256}_ecb_hw`) in `--ct-rt`.
// Supports exact or public-joined subsets of `cmode` in `{0 (uncached 16B), 2 (HIT 16B), 3 (init-only), 6 (HIT 5B HP)}`.
func xctRtZcEcbHw(c XaiCfgMap, name string, args []any, where string) (any, any) {
	ctx := xctArg(args, 0)
	c1 := xctNeedPub(c, ctx, alCat("ctx pointer passed to ", name), where)
	ctxOk := alAnd(alEqual(xctPo(ctx), 0), func() any { return xctZcAttrPtrP(ctx) })
	ctxAe := func() any { if alTruthy(ctxOk) { return xctZcBufAllocaErr(c1, ctx, 40, "ctx", name) }; return nil }()
	c2 := func() any {
		if (!alTruthy(ctxOk)) {
			return xctViol(c1, alCat(where, ": unattributed or misaligned ctx passed to ", name, " (fail closed)"))
		} else if (!(ctxAe == nil)) {
			return xctViol(c1, alCat(where, ": ", ctxAe))
		} else {
			return c1
		}
	}()
	if ((!alTruthy(ctxOk)) || (!(ctxAe == nil))) {
		return c2, xctSec()
	} else {
		c3, wm, ok := xctZcCtxCheck(c2, xctBaseIds(ctx), []any{0, 8, 16, 24, 32}, name, where, map[any]any{}, true)
		if (!alTruthy(ok)) {
			return c3, xctSec()
		} else {
			kp := alGet(wm, 0)
			ip := alGet(wm, 8)
			op := alGet(wm, 16)
			cep := alGet(wm, 24)
			cmv := alGet(wm, 32)
			ms := xctZcEcbModes(cmv)
			klen := func() any { if alEqual(name, "rt_aead_aes256_ecb_hw") { return 32 }; return 16 }()
			csz := func() any { if alEqual(name, "rt_aead_aes256_ecb_hw") { return 304 }; return 240 }()
			if (ms == nil) {
				return xctViol(
					c3,
					alCat(where, ": unsupported or non-constant cache_mode passed to ", name, " (fail closed)"),
				), xctSec()
			} else {
				has0 := (!(member(0, ms) == nil))
				has2 := (!(member(2, ms) == nil))
				has3 := (!(member(3, ms) == nil))
				has6 := (!(member(6, ms) == nil))
				hasEnc := alOr(has0, func() any { return alOr(has2, func() any { return has6 }) })
				hasC := alOr(has2, func() any { return alOr(has3, func() any { return has6 }) })
				hasK := alOr(has0, func() any { return has3 })
				outN := func() any { if (alTruthy(has0) || alTruthy(has2)) { return 16 }; return 5 }()
				oOk := alOr((!alTruthy(hasEnc)), func() any { return xctZcSpanBoundP(op, outN) })
				iOk := alOr((!alTruthy(hasEnc)), func() any { return xctZcSpanBoundP(ip, 16) })
				cOk := alOr((!alTruthy(hasC)), func() any { return xctZcSpanBoundP(cep, csz) })
				kOk := alOr((!alTruthy(hasK)), func() any { return xctZcSpanBoundP(kp, klen) })
				oAe := func() any { if alTruthy(hasEnc) { return xctZcBufAllocaErr(c3, op, outN, "out", name) }; return nil }()
				iAe := func() any { if alTruthy(hasEnc) { return xctZcBufAllocaErr(c3, ip, 16, "in", name) }; return nil }()
				cAe := func() any { if alTruthy(hasC) { return xctZcBufAllocaErr(c3, cep, csz, "cache", name) }; return nil }()
				kAe := func() any { if alTruthy(hasK) { return xctZcBufAllocaErr(c3, kp, klen, "key", name) }; return nil }()
				c4a := func() any {
					if alTruthy(oOk) {
						return c3
					} else {
						return xctViol(
							c3,
							alCat(where, ": unattributed out pointer in ctx passed to ", name, " (fail closed)"),
						)
					}
				}()
				c4b := func() any { if alTruthy(cOk) { return c4a }; return xctViol(c4a, alCat(where, ": unattributed cache_ptr in ctx passed to ", name, " (fail closed)")) }()
				c4c := func() any {
					if alTruthy(kOk) {
						return c4b
					} else {
						return xctViol(
							c4b,
							alCat(where, ": unattributed key pointer in ctx passed to ", name, " (fail closed)"),
						)
					}
				}()
				c4d := func() any {
					if alTruthy(iOk) {
						return c4c
					} else {
						return xctViol(
							c4c,
							alCat(where, ": unattributed in pointer in ctx passed to ", name, " (fail closed)"),
						)
					}
				}()
				c4e := func() any { if (oAe == nil) { return c4d }; return xctViol(c4d, alCat(where, ": ", oAe)) }()
				c4f := func() any { if (iAe == nil) { return c4e }; return xctViol(c4e, alCat(where, ": ", iAe)) }()
				c4g := func() any { if (cAe == nil) { return c4f }; return xctViol(c4f, alCat(where, ": ", cAe)) }()
				c4 := func() any { if (kAe == nil) { return c4g }; return xctViol(c4g, alCat(where, ": ", kAe)) }()
				kSpan := alAnd(
					kOk,
					func() any {
						return alAnd((kAe == nil), func() any { return xctZcSrcSpanProvenP(c4, kp, klen) })
					},
				)
				kIds := func() any { if (alTruthy(kOk) && (kAe == nil)) { return xctBaseIds(kp) }; return alCons("unk", xcbAllocaAllIds(c4, xctBaseIds(kp))) }()
				ctxIds := xctBaseIds(ctx)
				cWids := func() any {
					if (!alTruthy(cOk)) {
						return alCons("unk", xctZcWidenOtherAllocas(c4, xctBaseIds(cep), ctxIds))
					} else if (!(cAe == nil)) {
						return xctZcWidenOtherAllocas(c4, xctBaseIds(cep), ctxIds)
					} else {
						return xctBaseIds(cep)
					}
				}()
				ks0, _ := func() any { if alTruthy(has3) { return xctRgReadLoop(c4, kIds, nil, nil, true) }; return alValues(nil, nil) }()
				c5 := func() any { if alTruthy(has3) { return xctRgWriteLoop(c4, cWids, nil, alOr((!alTruthy(kSpan)), func() any { return ks0 }), nil) }; return c4 }()
				if (!alTruthy(hasEnc)) {
					return c5, xctConst(0)
				} else {
					srcOk := alAnd(
						iOk,
						func() any {
							return alAnd(
								(iAe == nil),
								func() any {
									return alAnd(
										alOr(
											(!(alTruthy(has2) || alTruthy(has6))),
											func() any {
												return alAnd(cOk, func() any { return (cAe == nil) })
											},
										),
										func() any {
											return alOr((!alTruthy(has0)), func() any { return alAnd(kOk, func() any { return (kAe == nil) }) })
										},
									)
								},
							)
						},
					)
					srcSpan := alAnd(
						srcOk,
						func() any {
							return alAnd(
								xctZcSrcSpanProvenP(c5, ip, 16),
								func() any {
									return alAnd(
										alOr(
											(!(alTruthy(has2) || alTruthy(has6))),
											func() any {
												return xctZcSrcSpanProvenP(c5, cep, csz)
											},
										),
										func() any {
											return alOr((!alTruthy(has0)), func() any { return xctZcSrcSpanProvenP(c5, kp, klen) })
										},
									)
								},
							)
						},
					)
					inIds0 := append(
						xctBaseIds(ip),
						append(
							func() any { if (alTruthy(has2) || alTruthy(has6)) { return xctBaseIds(cep) }; return nil }(),
							func() any { if alTruthy(has0) { return xctBaseIds(kp) }; return nil }(),
						),
					)
					inIds := func() any { if alTruthy(srcOk) { return inIds0 }; return alCons("unk", xcbAllocaAllIds(c5, inIds0)) }()
					oWids := func() any {
						if (!alTruthy(oOk)) {
							return alCons("unk", xctZcWidenOtherAllocas(c5, xctBaseIds(op), ctxIds))
						} else if (!(oAe == nil)) {
							return xctZcWidenOtherAllocas(c5, xctBaseIds(op), ctxIds)
						} else {
							return xctBaseIds(op)
						}
					}()
					cs0, _ := xctRgReadLoop(c5, inIds, nil, nil, true)
					return xctRgWriteLoop(c5, oWids, nil, alOr((!alTruthy(srcSpan)), func() any { return cs0 }), nil), xctConst(0)
				}
			}
		}
	}
}

// Exact CT summary for the `--ct-leaf`-audited GCM HW leaves (`rt_aead_aes{128,256}_gcm{,_fast}_hw`) and
// ChaCha20-Poly1305 HW leaves (`rt_aead_chacha20_avx{2,512}`) in `--ct-rt` mode only.
// Supports `cmode = 0` (uncached), `2` (pre-expanded HIT, required + `nlen=12` for `*_fast_hw`), and `3` (init-only).
func xctRtZcAeadHw(c XaiCfgMap, gcmP bool, name string, args []any, where string) (any, any) {
	ctx := xctArg(args, 0)
	c1 := xctNeedPub(c, ctx, alCat("ctx pointer passed to ", name), where)
	ctxOk := alAnd(alEqual(xctPo(ctx), 0), func() any { return xctZcAttrPtrP(ctx) })
	ctxSz := func() any { if alTruthy(gcmP) { return 112 }; return 88 }()
	ctxAe := func() any { if alTruthy(ctxOk) { return xctZcBufAllocaErr(c1, ctx, ctxSz, "ctx", name) }; return nil }()
	c2 := func() any {
		if (!alTruthy(ctxOk)) {
			return xctViol(c1, alCat(where, ": unattributed or misaligned ctx passed to ", name, " (fail closed)"))
		} else if (!(ctxAe == nil)) {
			return xctViol(c1, alCat(where, ": ", ctxAe))
		} else {
			return c1
		}
	}()
	offs := func() any { if alTruthy(gcmP) { return []any{0, 8, 16, 24, 32, 40, 48, 56, 64, 72, 80, 88, 96, 104} }; return []any{0, 8, 16, 24, 32, 40, 48, 56, 64, 72, 80} }()
	if ((!alTruthy(ctxOk)) || (!(ctxAe == nil))) {
		return c2, xctSec()
	} else {
		c3, wm, ok := xctZcCtxCheck(c2, xctBaseIds(ctx), offs, name, where, map[any]any{}, true)
		if (!alTruthy(ok)) {
			return c3, xctSec()
		} else {
			kp := alGet(wm, 0)
			np := alGet(wm, 8)
			ap := alGet(wm, 16)
			alen := alGet(wm, 24)
			inp := alGet(wm, 32)
			ilen := alGet(wm, 40)
			outp := alGet(wm, 48)
			tagp := alGet(wm, 56)
			isdec := alGet(wm, 64)
			cep := func() any { if alTruthy(gcmP) { return alGet(wm, 88) }; return nil }()
			cmv := func() any { if alTruthy(gcmP) { return alGet(wm, 96) }; return nil }()
			cm := func() any { if (alTruthy(gcmP) && alTruthy(xctKnownP(cmv))) { return xctKo(cmv) }; return 0 }()
			fastLeaf := (alEqual(name, "rt_aead_aes128_gcm_fast_hw") || alEqual(name, "rt_aead_aes256_gcm_fast_hw"))
			klen := func() any { if (alEqual(name, "rt_aead_aes128_gcm_hw") || alEqual(name, "rt_aead_aes128_gcm_fast_hw")) { return 16 }; return 32 }()
			decKnown := alAnd(
				xctKnownP(isdec),
				func() any {
					return alOr(
						(xctKo(isdec) == 0),
						func() any {
							return alOr(
								(xctKo(isdec) == 1),
								func() any {
									return alAnd(gcmP, func() any { return (xctKo(isdec) == 2) })
								},
							)
						},
					)
				},
			)
			auxOk := func() any {
				if alTruthy(gcmP) {
					return alAnd(
						xctKnownP(alGet(wm, 104)),
						func() any {
							return alAnd(
								(xctKo(alGet(wm, 104)) == 0),
								func() any {
									return alAnd(
										xctKnownP(cmv),
										func() any {
											return func() any {
												if alTruthy(fastLeaf) {
													return alAnd(
														(cm == 2),
														func() any {
															return alAnd(
																xctZcAttrPtrP(cep),
																func() any {
																	return alAnd(xctKnownP(alGet(wm, 80)), func() any { return (xctKo(alGet(wm, 80)) == 12) })
																},
															)
														},
													)
												} else if (cm == 0) {
													return alAnd(xctKnownP(cep), func() any { return (xctKo(cep) == 0) })
												} else if ((cm == 2) || (cm == 3)) {
													return xctZcAttrPtrP(cep)
												} else {
													return nil
												}
											}()
										},
									)
								},
							)
						},
					)
				} else {
					return alAnd(xctKnownP(alGet(wm, 72)), func() any { return (xctKo(alGet(wm, 72)) == 0) })
				}
			}()
			if (alTruthy(gcmP) && alTruthy(auxOk) && (cm == 3)) {
				cOk := xctZcSpanBoundP(cep, 1600)
				kOk := xctZcSpanBoundP(kp, klen)
				cAe := xctZcBufAllocaErr(c3, cep, 1600, "cache", name)
				kAe := xctZcBufAllocaErr(c3, kp, klen, "key", name)
				c4a := func() any {
					if alTruthy(cOk) {
						return c3
					} else {
						return xctViol(
							c3,
							alCat(where, ": unattributed cache pointer in ctx passed to ", name, " (fail closed)"),
						)
					}
				}()
				c4b := func() any {
					if alTruthy(kOk) {
						return c4a
					} else {
						return xctViol(
							c4a,
							alCat(where, ": unattributed key pointer in ctx passed to ", name, " (fail closed)"),
						)
					}
				}()
				ckAe := alOr(cAe, func() any { return kAe })
				c4 := func() any { if (ckAe == nil) { return c4b }; return xctViol(c4b, alCat(where, ": ", ckAe)) }()
				kIds := func() any { if (alTruthy(kOk) && (kAe == nil)) { return xctBaseIds(kp) }; return alCons("unk", xcbAllocaAllIds(c4, xctBaseIds(kp))) }()
				cIds := func() any {
					if (!alTruthy(cOk)) {
						return alCons("unk", xcbAllocaAllIds(c4, xctBaseIds(cep)))
					} else if (!(cAe == nil)) {
						return xcbAllocaAllIds(c4, xctBaseIds(cep))
					} else {
						return xctBaseIds(cep)
					}
				}()
				cs, _ := xctRgReadLoop(c4, kIds, nil, nil, true)
				return xctRgWriteLoop(c4, cIds, nil, cs, nil), xctConst(1)
			} else {
				c4a := func() any {
					if alTruthy(decKnown) {
						return c3
					} else {
						return xctViol(
							c3,
							alCat(where, ": non-constant or out-of-range isdec in ctx passed to ", name, " (fail closed)"),
						)
					}
				}()
				c4 := func() any {
					if alTruthy(auxOk) {
						return c4a
					} else {
						return xctViol(
							c4a,
							alCat(where, ": non-zero auxiliary ctx slot outside exact ZC fast path in ", name, " (fail closed)"),
						)
					}
				}()
				useCache := alAnd(gcmP, func() any { return (cm == 2) })
				nlen := func() any { if alTruthy(gcmP) { return xctZcLenUb(alGet(wm, 80), 1073741824) }; return 12 }()
				an := xctZcLenUb(alen, 1073741824)
				inN := xctZcLenUb(ilen, 1073741824)
				zeroA := alAnd(xctKnownP(alen), func() any { return (xctKo(alen) == 0) })
				zeroIn := alAnd(xctKnownP(ilen), func() any { return (xctKo(ilen) == 0) })
				dstOk := alAnd(xctZcSpanBoundP(outp, inN), func() any { return xctZcSpanBoundP(tagp, 16) })
				srcOk := alAnd(
					func() any { if alTruthy(useCache) { return xctZcSpanBoundP(cep, 1600) }; return xctZcSpanBoundP(kp, klen) }(),
					func() any {
						return alAnd(
							xctZcSpanBoundP(np, nlen),
							func() any {
								return alAnd(
									alOr(zeroA, func() any { return xctZcSpanBoundP(ap, an) }),
									func() any {
										return alOr(zeroIn, func() any { return xctZcSpanBoundP(inp, inN) })
									},
								)
							},
						)
					},
				)
				dstAe := alOr(
					xctZcBufAllocaErr(c4, outp, inN, "out", name),
					func() any {
						return xctZcBufAllocaErr(c4, tagp, 16, "tag", name)
					},
				)
				srcAe := alOr(
					func() any { if alTruthy(useCache) { return xctZcBufAllocaErr(c4, cep, 1600, "cache", name) }; return xctZcBufAllocaErr(c4, kp, klen, "key", name) }(),
					func() any {
						return alOr(
							xctZcBufAllocaErr(c4, np, nlen, "nonce", name),
							func() any {
								return alOr(
									func() any { if alTruthy(zeroA) { return nil }; return xctZcBufAllocaErr(c4, ap, an, "aad", name) }(),
									func() any {
										return func() any { if alTruthy(zeroIn) { return nil }; return xctZcBufAllocaErr(c4, inp, inN, "in", name) }()
									},
								)
							},
						)
					},
				)
				bufAe := alOr(dstAe, func() any { return srcAe })
				c5a := func() any {
					if alTruthy(dstOk) {
						return c4
					} else {
						return xctViol(
							c4,
							alCat(where, ": unattributed out/tag pointer in ctx passed to ", name, " (fail closed)"),
						)
					}
				}()
				c5b := func() any {
					if alTruthy(srcOk) {
						return c5a
					} else {
						return xctViol(
							c5a,
							alCat(where, ": unattributed source pointer in ctx passed to ", name, " (fail closed)"),
						)
					}
				}()
				c5 := func() any { if (bufAe == nil) { return c5b }; return xctViol(c5b, alCat(where, ": ", bufAe)) }()
				kIds := func() any { if alTruthy(useCache) { return xctBaseIds(cep) }; return xctBaseIds(kp) }()
				inIds0 := append(
					kIds,
					append(
						xctBaseIds(np),
						append(
							func() any { if alTruthy(zeroA) { return nil }; return xctBaseIds(ap) }(),
							append(
								func() any { if alTruthy(zeroIn) { return nil }; return xctBaseIds(inp) }(),
								xctBaseIds(tagp),
							),
						),
					),
				)
				inIds := func() any { if (alTruthy(srcOk) && (srcAe == nil)) { return inIds0 }; return alCons("unk", xcbAllocaAllIds(c5, inIds0)) }()
				outIds := func() any {
					if (!alTruthy(dstOk)) {
						return alCons("unk", xcbAllocaAllIds(c5, xctBaseIds(outp)))
					} else if (!(dstAe == nil)) {
						return xcbAllocaAllIds(c5, xctBaseIds(outp))
					} else {
						return xctBaseIds(outp)
					}
				}()
				tagIds := func() any {
					if (!alTruthy(dstOk)) {
						return alCons("unk", xcbAllocaAllIds(c5, xctBaseIds(tagp)))
					} else if (!(dstAe == nil)) {
						return xcbAllocaAllIds(c5, xctBaseIds(tagp))
					} else {
						return xctBaseIds(tagp)
					}
				}()
				cs, _ := xctRgReadLoop(c5, inIds, nil, nil, true)
				c6 := xctRgWriteLoop(c5, outIds, nil, cs, nil)
				openOnly := alAnd(decKnown, func() any { return ((xctKo(isdec) == 1) || (xctKo(isdec) == 2)) })
				c7 := func() any { if alTruthy(openOnly) { return c6 }; return xctRgWriteLoop(c6, tagIds, nil, cs, nil) }()
				fn := alGet(c, "fn")
				pubOpen := alAnd(
					openOnly,
					func() any {
						return alOr(
							xctDeclassP(c, fn),
							func() any {
								return alAnd(alGet(c, "rt-mode"), func() any { return xctZcHwOpenOwnerP(fn) })
							},
						)
					},
				)
				ret := func() any {
					if (alTruthy(decKnown) && (xctKo(isdec) == 0)) {
						return xctConst(1)
					} else if alTruthy(pubOpen) {
						return xctMk(nil, 65534, 0, true, true, nil, nil)
					} else {
						return xctMk(true, 65534, 0, true, true, nil, nil)
					}
				}()
				return c7, ret
			}
		}
	}
}

// Exact CT summary for `--ct-leaf`-audited void leaf `rt_sha256_blocks_shani(st, blk, nblks)` (`--ct-rt` only):
// requires all 3 args public, `st` attributed and `alloca`-bounded; joins `st` + `blk` taints into `st`.
// Returns `(xct-sec)` because the void leaf leaves `rax`/`x0` unmodified (preventing laundering and branch pruning).
func xctRtZcShani(c XaiCfgMap, name string, args []any, where string) (any, any) {
	st := xctArg(args, 0)
	blk := xctArg(args, 1)
	nblks := xctArg(args, 2)
	c1 := xctNeedPub(
		xctNeedPub(
			xctNeedPub(c, st, alCat("state pointer passed to ", name), where),
			blk,
			alCat("block pointer passed to ", name),
			where,
		),
		nblks,
		alCat("block count passed to ", name),
		where,
	)
	stOk := xctZcSpanBoundP(st, 32)
	zeroB := alAnd(xctKnownP(nblks), func() any { return (xctKo(nblks) == 0) })
	nbUb := xctZcLenUb(nblks, 16777216)
	blkN := func() any { if (nbUb == nil) { return nil }; return alWrap((nbUb * 64)) }()
	blkOk := alOr(zeroB, func() any { return xctZcSpanBoundP(blk, blkN) })
	stAe := func() any { if alTruthy(stOk) { return xctZcBufAllocaErr(c1, st, 32, "state", name) }; return nil }()
	blkAe := func() any { if alTruthy(zeroB) { return nil }; return xctZcBufAllocaErr(c1, blk, blkN, "block", name) }()
	c2a := func() any { if alTruthy(stOk) { return c1 }; return xctViol(c1, alCat(where, ": unattributed state pointer passed to ", name, " (fail closed)")) }()
	c2b := func() any { if alTruthy(blkOk) { return c2a }; return xctViol(c2a, alCat(where, ": unattributed block pointer passed to ", name, " (fail closed)")) }()
	c2 := func() any {
		if (!(stAe == nil)) {
			return xctViol(c2b, alCat(where, ": ", stAe))
		} else if (!(blkAe == nil)) {
			return xctViol(c2b, alCat(where, ": ", blkAe))
		} else {
			return c2b
		}
	}()
	rids0 := func() any { if alTruthy(zeroB) { return xctBaseIds(st) }; return append(xctBaseIds(st), xctBaseIds(blk)) }()
	rids := func() any { if (alTruthy(stOk) && alTruthy(blkOk) && (stAe == nil) && (blkAe == nil)) { return rids0 }; return alCons("unk", xcbAllocaAllIds(c2, rids0)) }()
	wids := func() any { if (alTruthy(stOk) && (stAe == nil)) { return xctBaseIds(st) }; return alCons("unk", xcbAllocaAllIds(c2, xctBaseIds(st))) }()
	cs, _ := xctRgReadLoop(c2, rids, nil, nil, true)
	return xctRgWriteLoop(c2, wids, nil, cs, nil), xctSec()
}

// True when every region targeted by `rawbuf` pointer `v` has proven public header metadata (`ms == nil`).
// local
func xctZcRawbufHdrPubP(c XaiCfgMap, v any) bool {
	return (alTruthy(xctZcRawbufPtrP(c, v)) &&
		alTruthy(xavListAllP(
			func(id string) bool {
				return (alAt(xctRgGet(c, id), 0) == nil)
			},
			mapKeys(xctRs(v)),
		)))
}

// True when `name` is one of the 4 audited context-init FFI wrappers that write public header metadata [0..24)
// and secret key material [32..) into validated `0P@<sz>` arg #0.
// local
func xctZcFfiCtxInitP(name string) bool {
	return (alEqual(name, "rt_ffi_zc_aes128_ecb_ctx_init") ||
		alEqual(name, "rt_ffi_zc_aes256_ecb_ctx_init") ||
		alEqual(name, "rt_ffi_zc_aes128_gcm_ctx_init") ||
		alEqual(name, "rt_ffi_zc_aes256_gcm_ctx_init"))
}

// Single `"rawbuf"` region id of arg #0 whose public header bit `ms == nil` survives `rt_ffi_zc_*` `name`, or nil.
// Sound against cross-parameter aliasing (`a = b + 32`): ONLY arg #0 itself is preserved, and ONLY when either
// (a) `name` is an audited `*_ctx_init` with `disj` (writes public header `[0..24)` directly into validated `0P@<sz>` arg #0),
// or (b) `name` is a read-only context consumer whose runtime kernel enforces `overlaps(out, ctx) == 0` and no declared
// output targets arg #0's region; every other `"rawbuf"` region fails closed (`ms = t`).
// local
func xctZcFfiKeepCtxId(c XaiCfgMap, name string, args []any, disj bool) *string {
	if ((!pairp(args)) ||
		(!((alTruthy(disj) && alTruthy(xctZcFfiCtxInitP(name))) || alTruthy(xctZcFfiCtxReadP(name))))) {
		return nil
	} else {
		a0 := xctArg(args, 0)
		if (!(alTruthy(xctZcRawbufHdrPubP(c, a0)))) {
			return nil
		} else {
			ks := mapKeys(xctRs(a0))
			if (!(pairp(ks) && (alTail(ks) == nil))) {
				return nil
			} else {
				cid := alHead(ks)
				if alTruthy(xctZcFfiCtxInitP(name)) {
					return cid
				} else {
					n := xavListLen(args)
					if alTruthy(xavListAnyP(
						func(idx int64) bool {
							return ((idx < n) &&
								alTruthy(func() any {
									ors := xctRs(xctArg(args, idx))
									return ((!(ors == nil)) && alHas(ors, cid))
								}()))
						},
						xcbZcFfiOutIdxs(name),
					)) {
						return nil
					} else {
						return cid
					}
				}
			}
		}
	}
}

// Record a raw-pointer secret write from `rt_ffi_zc_*`: kills `fld`, taints all regions in `store`, and ALWAYS
// invalidates unrecorded mutable globals (`"unkglb"`, `"unkdhdr"`); spares `"tcb"`/`"unkst"` only when `disj` holds,
// and preserves public header bit `ms == nil` (still tainting `cs = t`) ONLY for `keep-ctx` (arg #0 itself).
// local
func xctZcFfiTaintMem(c XaiCfgMap, disj bool, keepCtx *string) XaiCfgMap {
	c1 := xavListFold(
		func(acc XaiCfgMap, id string) XaiCfgMap {
			return xctFldKill(acc, id)
		},
		c,
		mapKeys(alGet(c, "fld")),
	)
	c2 := xavListFold(
		func(acc XaiCfgMap, id string) XaiCfgMap {
			r := xctRgGet(acc, id)
			rawP := alEqual(alAt(r, 3), "rawbuf")
			if (alTruthy(disj) && alEqual(id, "tcb")) {
				return acc
			} else if (stringp(keepCtx) && alEqual(id, keepCtx) && alTruthy(rawP) && (alAt(r, 0) == nil)) {
				return xctRgPut(xctMarkDhdr(acc, id), id, nil, true, nil, "rawbuf")
			} else {
				return xctRgPut(
					xctMarkDhdr(acc, id),
					id,
					true,
					true,
					nil,
					func() any { if alTruthy(rawP) { return "rawbuf" }; return "obj" }(),
				)
			}
		},
		c1,
		mapKeys(alGet(c1, "store")),
	)
	c2a := func() any { if alTruthy(alGet(c2, "unkdhdr")) { return c2 }; return alPut(alPut(c2, "unkdhdr", true), "sver", alWrap((alMapGetOr(c2, "sver", 0) + 1))) }()
	c2b := func() any { if alTruthy(alGet(c2a, "unkglb")) { return c2a }; return alPut(alPut(c2a, "unkglb", true), "sver", alWrap((alMapGetOr(c2a, "sver", 0) + 1))) }()
	if alTruthy(disj) {
		return c2b
	} else {
		c3 := xctRgPut(c2b, "tcb", true, true, nil, "obj")
		if alTruthy(alGet(c3, "unkst")) {
			return c3
		} else {
			return alNarrow[XaiCfgMap](alPut(alPut(c3, "unkst", true), "sver", alWrap((alMapGetOr(c3, "sver", 0) + 1))))
		}
	}
}

// True when `v` is a proven base pointer to an Alien string (`po == 2`, attributed non-stack, non-`l.alloca`,
// and every target region has proven `"str"` layout).
// local
func xctCcStrBaseP(c XaiCfgMap, v any) bool {
	alsz := alGet(c, "alsz")
	return (alTruthy(xctZcAttrPtrP(v)) &&
		alEqual(xctPo(v), 2) &&
		alTruthy(xavListAllP(
			func(id string) bool {
				return (((alsz == nil) || (!(alHas(alsz, id)))) && alEqual(alAt(xctRgGet(c, id), 3), "str"))
			},
			mapKeys(xctRs(v)),
		)))
}

// Validate one string arg of `rt_b_bytes_chacha20_*`: secret-reaching regions require proven `"str"` layout and
// `po == 2`; the public fallback requires surviving unmodified param/literal provenance (`"val0"`) or exact `po == 2`
// over string/literal regions (`"str"` / `"g:xstr_*"`), rejecting bit-mangled, offset, or unattributed pointers.
// local
func xctCcStrArg(c XaiCfgMap, v any, role string, name string, where string) any {
	c1 := xctNeedPub(c, v, alCat(role, " pointer passed to ", name), where)
	alsz := alGet(c1, "alsz")
	attrOk := alAnd(
		xctZcAttrPtrP(v),
		func() any {
			return alOr(
				(alsz == nil),
				func() any {
					return xavListAllP(
						func(id string) bool {
							return (!(alHas(alsz, id)))
						},
						mapKeys(xctRs(v)),
					)
				},
			)
		},
	)
	pubProvOk := alAnd(
		attrOk,
		func() any {
			return alOr(
				alEqual(xctZct(v), "val0"),
				func() any {
					return alAnd(
						alEqual(xctPo(v), 2),
						func() any {
							return xavListAllP(
								func(id string) bool {
									return (alEqual(alAt(xctRgGet(c1, id), 3), "str") || alTruthy(xavStrStartsWithP(id, "g:xstr_")))
								},
								mapKeys(xctRs(v)),
							)
						},
					)
				},
			)
		},
	)
	if (!alTruthy(attrOk)) {
		return alValues(xctViol(
			c1,
			alCat(where, ": unattributed or non-base ", role, " string pointer passed to ", name, " (fail closed)"),
		), true)
	} else if alTruthy(xctCcStrBaseP(c1, v)) {
		ids := xctBaseIds(v)
		ms, _ := xctRgReadMeta(c1, ids)
		cs, _ := xctRgReadLoop(c1, ids, 16, nil, true)
		return alValues(func() any { if alTruthy(ms) { return xctViol(c1, alCat(where, ": secret string length passed to ", name)) }; return c1 }(), cs)
	} else if (!alTruthy(pubProvOk)) {
		return alValues(xctViol(
			c1,
			alCat(where, ": unattributed or non-base ", role, " string pointer passed to ", name, " (fail closed)"),
		), true)
	} else {
		anyS, _ := xctRgReadLoop(c1, xctBaseIds(v), nil, nil, true)
		if alTruthy(anyS) {
			return alValues(xctViol(
				c1,
				alCat(where, ": unattributed or non-base ", role, " string pointer passed to ", name, " (fail closed)"),
			), true)
		} else {
			return alValues(c1, nil)
		}
	}
}

// CT summary for `bytes-chacha20-block(key, counter, nonce)` and `bytes-chacha20-xor(key, counter, nonce, data)`:
// requires public proven string bases (`po == 2`), public lengths and counter; joins content taints into fresh `str`.
func xctRtCcStream(c XaiCfgMap, xorP bool, name string, args []any, site string, where string) (any, any) {
	a0 := xctArg(args, 0)
	a1 := xctArg(args, 1)
	a2 := xctArg(args, 2)
	a3 := func() any { if alTruthy(xorP) { return xctArg(args, 3) }; return nil }()
	c1 := xctNeedPub(c, a1, alCat("counter passed to ", name), where)
	ln := func() any { if alTruthy(xorP) { return xctLn(a3) }; return alPut(map[any]any{}, 64, true) }()
	c2, s0 := xctCcStrArg(c1, a0, "key", name, where)
	c3, s2 := xctCcStrArg(c2, a2, "nonce", name, where)
	c4, s3 := func() any { if alTruthy(xorP) { return xctCcStrArg(c3, a3, "data", name, where) }; return alValues(c3, nil) }()
	return xctRgPut(
		c4,
		site,
		nil,
		alOr(s0, func() any { return alOr(s2, func() any { return s3 }) }),
		nil,
		"str",
	), xctWithLn(xctPtrAv(site, "str"), ln)
}

// Exact `--ct-rt` CT summary for `rt_aead_chacha20_{block,xor}_hw(ctx)` (40B/56B): verifies public attributed `ctx`,
// `outp`, `kp`, `np`, `inp`, `l.alloca` span bounds (`ilen` upper bound for XOR), secret `block_hw` `ctr`, and ret 1.
func xctRtZcCcHw(c XaiCfgMap, xorP bool, name string, args []any, where string) (any, any) {
	ctx := xctArg(args, 0)
	c1 := xctNeedPub(c, ctx, alCat("ctx pointer passed to ", name), where)
	ctxOk := alAnd(alEqual(xctPo(ctx), 0), func() any { return xctZcAttrPtrP(ctx) })
	ctxSz := func() any { if alTruthy(xorP) { return 56 }; return 40 }()
	ctxAe := func() any { if alTruthy(ctxOk) { return xctZcBufAllocaErr(c1, ctx, ctxSz, "ctx", name) }; return nil }()
	c2 := func() any {
		if (!alTruthy(ctxOk)) {
			return xctViol(c1, alCat(where, ": unattributed or misaligned ctx passed to ", name, " (fail closed)"))
		} else if (!(ctxAe == nil)) {
			return xctViol(c1, alCat(where, ": ", ctxAe))
		} else {
			return c1
		}
	}()
	pubOffs := func() any { if alTruthy(xorP) { return []any{0, 8, 16, 24, 32, 40, 48} }; return []any{0, 8, 24, 32} }()
	if ((!alTruthy(ctxOk)) || (!(ctxAe == nil))) {
		return c2, xctSec()
	} else {
		c3, wm, ok := xctZcCtxCheck(c2, xctBaseIds(ctx), pubOffs, name, where, map[any]any{}, true)
		ctrv := func() any { if alTruthy(xorP) { return alGet(wm, 16) }; return xctFldLoad(c3, xctBaseIds(ctx), 16, 8) }()
		ctrMiss := (ctrv == nil)
		c3b := func() any {
			if alTruthy(ctrMiss) {
				return xctViol(
					c3,
					alCat(where, ": unverified or missing ctx[16] word passed to ", name, " (fail closed)"),
				)
			} else {
				return c3
			}
		}()
		if ((!alTruthy(ok)) || alTruthy(ctrMiss)) {
			return c3b, xctSec()
		} else {
			kp := alGet(wm, 0)
			np := alGet(wm, 8)
			outp := alGet(wm, func() any { if alTruthy(xorP) { return 40 }; return 24 }())
			ilen := func() any { if alTruthy(xorP) { return alGet(wm, 32) }; return xctConst(64) }()
			inp := func() any { if alTruthy(xorP) { return alGet(wm, 24) }; return nil }()
			zeroIn := alAnd(
				xorP,
				func() any {
					return alAnd(xctKnownP(ilen), func() any { return (xctKo(ilen) == 0) })
				},
			)
			inN := xctZcLenUb(ilen, 1073741824)
			dstOk := xctZcSpanBoundP(outp, inN)
			srcOk := alAnd(
				xctZcSpanBoundP(kp, 32),
				func() any {
					return alAnd(
						xctZcSpanBoundP(np, 12),
						func() any {
							return alOr(
								(!alTruthy(xorP)),
								func() any {
									return alOr(zeroIn, func() any { return xctZcSpanBoundP(inp, inN) })
								},
							)
						},
					)
				},
			)
			dstAe := xctZcBufAllocaErr(c3b, outp, inN, "out", name)
			srcAe := alOr(
				xctZcBufAllocaErr(c3b, kp, 32, "key", name),
				func() any {
					return alOr(
						xctZcBufAllocaErr(c3b, np, 12, "nonce", name),
						func() any {
							return func() any { if (alTruthy(xorP) && (!alTruthy(zeroIn))) { return xctZcBufAllocaErr(c3b, inp, inN, "in", name) }; return nil }()
						},
					)
				},
			)
			bufAe := alOr(dstAe, func() any { return srcAe })
			c4a := func() any {
				if alTruthy(dstOk) {
					return c3b
				} else {
					return xctViol(
						c3b,
						alCat(where, ": unattributed out pointer in ctx passed to ", name, " (fail closed)"),
					)
				}
			}()
			c4b := func() any {
				if alTruthy(srcOk) {
					return c4a
				} else {
					return xctViol(
						c4a,
						alCat(where, ": unattributed source pointer in ctx passed to ", name, " (fail closed)"),
					)
				}
			}()
			c4 := func() any { if (bufAe == nil) { return c4b }; return xctViol(c4b, alCat(where, ": ", bufAe)) }()
			inIds0 := append(
				xctBaseIds(kp),
				func() any { if (alTruthy(xorP) && (!alTruthy(zeroIn))) { return append(xctBaseIds(np), xctBaseIds(inp)) }; return xctBaseIds(np) }(),
			)
			inIds := func() any { if (alTruthy(srcOk) && (srcAe == nil)) { return inIds0 }; return alCons("unk", xcbAllocaAllIds(c4, inIds0)) }()
			outIds := func() any {
				if (!alTruthy(dstOk)) {
					return alCons("unk", xcbAllocaAllIds(c4, xctBaseIds(outp)))
				} else if (!(dstAe == nil)) {
					return xcbAllocaAllIds(c4, xctBaseIds(outp))
				} else {
					return xctBaseIds(outp)
				}
			}()
			cs, _ := xctRgReadLoop(c4, inIds, nil, nil, true)
			ts := alOr(cs, func() any { return xctS(ctrv) })
			return xctRgWriteLoop(c4, outIds, nil, ts, nil), xctConst(1)
		}
	}
}

// Exact argument count of any `rt_ffi_zc_*` boxed `!ffi` wrapper (1..12).
// local
func xctZcFfiArity(name string) int64 {
	if alTruthy(xavStrEndsWithP(name, "_wipe")) {
		return 1
	} else if alTruthy(xavStrEndsWithP(name, "_init")) {
		return 3
	} else if alEqual(name, "rt_ffi_zc_sha256") {
		return 4
	} else if alEqual(name, "rt_ffi_zc_chacha20_hp_mask") {
		return 6
	} else if alEqual(name, "rt_ffi_zc_chacha20_block") {
		return 7
	} else if alEqual(name, "rt_ffi_zc_chacha20_xor") {
		return 9
	} else if (alTruthy(xavStrEndsWithP(name, "_ctx_encrypt_block")) ||
		alTruthy(xavStrEndsWithP(name, "_ctx_hp_mask"))) {
		return 5
	} else if (alEqual(name, "rt_ffi_zc_hmac_sha256") ||
		alEqual(name, "rt_ffi_zc_hmac_sha256_trunc") ||
		alEqual(name, "rt_ffi_zc_aes128_ecb_block") ||
		alEqual(name, "rt_ffi_zc_aes256_ecb_block") ||
		alEqual(name, "rt_ffi_zc_hkdf_sha256_extract") ||
		alEqual(name, "rt_ffi_zc_hkdf_sha256_expand")) {
		return 6
	} else if alEqual(name, "rt_ffi_zc_hkdf_sha256_expand_label") {
		return 8
	} else if (alEqual(name, "rt_ffi_zc_aes128_gcm_ctx_seal") ||
		alEqual(name, "rt_ffi_zc_aes128_gcm_ctx_open") ||
		alEqual(name, "rt_ffi_zc_aes128_gcm_ctx_open_noclobb") ||
		alEqual(name, "rt_ffi_zc_aes256_gcm_ctx_seal") ||
		alEqual(name, "rt_ffi_zc_aes256_gcm_ctx_open") ||
		alEqual(name, "rt_ffi_zc_aes256_gcm_ctx_open_noclobb")) {
		return 11
	} else {
		return 12
	}
}

// True when `kind` is one of the ZC/HW/HKDF/SecretSlot-ECB runtime helper kinds dispatched by `xct-rt-apply-zc`.
func xctRtZcKindP(kind string) bool {
	return (alEqual(kind, "hw-probe") ||
		alEqual(kind, "zc-ecb-hw") ||
		alEqual(kind, "zc-gcm-hw") ||
		alEqual(kind, "zc-cc-hw") ||
		alEqual(kind, "zc-cc-blk-hw") ||
		alEqual(kind, "zc-cc-xor-hw") ||
		alEqual(kind, "zc-shani") ||
		alEqual(kind, "zc-ffi") ||
		alEqual(kind, "hkdf") ||
		alEqual(kind, "wl-crypto") ||
		alEqual(kind, "sslot-ecb") ||
		alEqual(kind, "sslot-ecb-word") ||
		alEqual(kind, "sslot-ecb-into"))
}

// Dispatch ZC/HW/HKDF/SecretSlot-ECB/wireless-crypto runtime helper kinds from `xct-rt-apply`: `(values c result handled-p)`.
func xctRtApplyZc(c XaiCfgMap, kind string, name string, args []any, site string, where string) any {
	if alEqual(kind, "hw-probe") {
		if (!(alTruthy(alGet(c, "rt-mode")))) {
			return alValues(xctViol(
				c,
				alCat(where, ": privileged HW probe ", name, " forbidden outside --ct-rt (fail closed)"),
			), xctTop(), nil)
		} else {
			return alValues(xctNeedPub(c, xctArg(args, 0), alCat("argument passed to ", name), where), xctPub(), true)
		}
	} else if alEqual(kind, "zc-ecb-hw") {
		if (!(alTruthy(alGet(c, "rt-mode")))) {
			return alValues(xctViol(
				c,
				alCat(where, ": privileged HW crypto leaf ", name, " forbidden outside --ct-rt (fail closed)"),
			), xctSec(), nil)
		} else {
			c2, r := xctRtZcEcbHw(c, name, args, where)
			return alValues(c2, r, true)
		}
	} else if (alEqual(kind, "zc-gcm-hw") || alEqual(kind, "zc-cc-hw")) {
		if (!(alTruthy(alGet(c, "rt-mode")))) {
			return alValues(xctViol(
				c,
				alCat(where, ": privileged HW crypto leaf ", name, " forbidden outside --ct-rt (fail closed)"),
			), xctSec(), nil)
		} else {
			c2, r := xctRtZcAeadHw(c, alEqual(kind, "zc-gcm-hw"), name, args, where)
			return alValues(c2, r, true)
		}
	} else if (alEqual(kind, "zc-cc-blk-hw") || alEqual(kind, "zc-cc-xor-hw")) {
		if (!(alTruthy(alGet(c, "rt-mode")))) {
			return alValues(xctViol(
				c,
				alCat(where, ": privileged HW crypto leaf ", name, " forbidden outside --ct-rt (fail closed)"),
			), xctSec(), nil)
		} else {
			c2, r := xctRtZcCcHw(c, alEqual(kind, "zc-cc-xor-hw"), name, args, where)
			return alValues(c2, r, true)
		}
	} else if alEqual(kind, "zc-shani") {
		if (!(alTruthy(alGet(c, "rt-mode")))) {
			return alValues(xctViol(
				c,
				alCat(where, ": privileged HW crypto leaf ", name, " forbidden outside --ct-rt (fail closed)"),
			), xctSec(), nil)
		} else {
			c2, r := xctRtZcShani(c, name, args, where)
			return alValues(c2, r, true)
		}
	} else if alEqual(kind, "zc-ffi") {
		c2, r := xctRtZcFfi(c, name, args, where)
		return alValues(c2, r, true)
	} else if alEqual(kind, "hkdf") {
		c2, r := xctRtHkdf(c, name, args, site, where)
		return alValues(c2, r, true)
	} else if alEqual(kind, "wl-crypto") {
		c2, r := xctRtWlCrypto(c, name, args, site, where)
		return alValues(c2, r, true)
	} else if alEqual(kind, "sslot-ecb") {
		c2, r := xctRtSslotEcb(c, name, args, site, where)
		return alValues(c2, r, true)
	} else if alEqual(kind, "sslot-ecb-word") {
		c2, r := xctRtSslotEcbWord(c, name, args, where)
		return alValues(c2, r, true)
	} else {
		c2, r := xctRtSslotEcbInto(c, name, args, site, where)
		return alValues(c2, r, true)
	}
}

// Validate exact AIR-L operand count before Level A dispatches native HKDF, wireless crypto, SecretSlot-ECB, or `rt_ffi_zc_*`.
func xctRtAirArityErr(name string, got int64) *string {
	want := func() any {
		if alEqual(name, "rt_b_bytes_hmac_sha384_init") {
			return 1
		} else if alEqual(name, "rt_b_bytes_hmac_sha384_mac") {
			return 2
		} else if (alEqual(name, "rt_b_bytes_aes128_ccm_star_seal") ||
			alEqual(name, "rt_b_bytes_aes128_ccm_star_open")) {
			return 5
		} else if alEqual(name, "rt_b_bytes_hkdf_sha256_expand") {
			return 3
		} else if alEqual(name, "rt_b_bytes_hkdf_sha256_expand_label") {
			return 4
		} else if (alEqual(name, "rt_b_secret_slot_aes128_ecb") || alEqual(name, "rt_b_secret_slot_aes256_ecb")) {
			return 2
		} else if (alEqual(name, "rt_b_secret_slot_aes128_ecb_into") ||
			alEqual(name, "rt_fbip_secret_slot_aes128_ecb_into") ||
			alEqual(name, "rt_b_secret_slot_aes256_ecb_into") ||
			alEqual(name, "rt_fbip_secret_slot_aes256_ecb_into")) {
			return 4
		} else if alEqual(name, "rt_b_secret_slot_aes128_hp_mask5") {
			return 3
		} else if alTruthy(xavRtFfiZcPublicP(name)) {
			return xctZcFfiArity(name)
		} else {
			return -1
		}
	}()
	if ((want >= 0) && (!(got == want))) {
		return alCat("arity mismatch for ", name, " (expected ", alStr(want), ", got ", alStr(got), ", fail closed)")
	} else {
		panic("non-exhaustive")
	}
}

// CT summary for pure native `bytes-hmac-sha384-{init,mac}` (1/2 args) & `bytes-aes128-ccm-star-{seal,open}` (5 args).
// Requires all string pointers, string lengths, and tag-len public; joins content taints into the fresh output string.
func xctRtWlCrypto(c XaiCfgMap, name string, args []any, site string, where string) any {
	if alEqual(name, "rt_b_bytes_hmac_sha384_init") {
		a0 := xctArg(args, 0)
		c1 := xctNeedPub(c, a0, alCat("key pointer passed to ", name), where)
		ms, _ := xctRgReadMeta(c1, xctBaseIds(a0))
		cs, _ := xctRgReadLoop(c1, xctBaseIds(a0), 16, nil, true)
		return alValues(xctRgPut(
			func() any { if alTruthy(ms) { return xctViol(c1, alCat(where, ": secret key length passed to ", name)) }; return c1 }(),
			site,
			nil,
			cs,
			nil,
			"str",
		), xctWithLn(xctPtrAv(site, "str"), alPut(map[any]any{}, 128, true)))
	} else if alEqual(name, "rt_b_bytes_hmac_sha384_mac") {
		a0 := xctArg(args, 0)
		a1 := xctArg(args, 1)
		c1 := xctNeedPub(
			xctNeedPub(c, a0, alCat("midstate pointer passed to ", name), where),
			a1,
			alCat("message pointer passed to ", name),
			where,
		)
		ms0, _ := xctRgReadMeta(c1, xctBaseIds(a0))
		ms1, _ := xctRgReadMeta(c1, xctBaseIds(a1))
		cs0, _ := xctRgReadLoop(c1, xctBaseIds(a0), 16, nil, true)
		cs1, _ := xctRgReadLoop(c1, xctBaseIds(a1), 16, nil, true)
		c2 := func() any { if alTruthy(ms0) { return xctViol(c1, alCat(where, ": secret midstate length passed to ", name)) }; return c1 }()
		c3 := func() any { if alTruthy(ms1) { return xctViol(c2, alCat(where, ": secret message length passed to ", name)) }; return c2 }()
		return alValues(xctRgPut(c3, site, nil, alOr(cs0, func() any { return cs1 }), nil, "str"), xctWithLn(xctPtrAv(site, "str"), alPut(map[any]any{}, 48, true)))
	} else {
		opn := alEqual(name, "rt_b_bytes_aes128_ccm_star_open")
		a0 := xctArg(args, 0)
		a1 := xctArg(args, 1)
		a2 := xctArg(args, 2)
		a3 := xctArg(args, 3)
		a4 := xctArg(args, 4)
		c1 := xctNeedPub(
			xctNeedPub(
				xctNeedPub(
					xctNeedPub(
						xctNeedPub(c, a0, alCat("key pointer passed to ", name), where),
						a1,
						alCat("nonce pointer passed to ", name),
						where,
					),
					a2,
					alCat("aad pointer passed to ", name),
					where,
				),
				a3,
				alCat(func() any { if alTruthy(opn) { return "ciphertext" }; return "plaintext" }(), " pointer passed to ", name),
				where,
			),
			a4,
			alCat("tag-len passed to ", name),
			where,
		)
		i0 := xctBaseIds(a0)
		i1 := xctBaseIds(a1)
		i2 := xctBaseIds(a2)
		i3 := xctBaseIds(a3)
		tknown := alAnd(
			xctKnownP(a4),
			func() any {
				return (((xctKo(a4) & 7) == 0) && (alShr(xctKo(a4), 3) >= 0) && (alShr(xctKo(a4), 3) <= 16))
			},
		)
		tv := func() any { if alTruthy(tknown) { return alShr(xctKo(a4), 3) }; return 0 }()
		ln := func() any {
			if ((!alTruthy(opn)) && alTruthy(tknown) && (!(xctLn(a3) == nil))) {
				return alMapFold(func(m any, n int64, _v any) any {
					return alPut(m, alWrap((n + tv)), true)
				}, map[any]any{}, xctLn(a3))
			} else {
				return nil
			}
		}()
		ms0, _ := xctRgReadMeta(c1, i0)
		ms1, _ := xctRgReadMeta(c1, i1)
		ms2, _ := xctRgReadMeta(c1, i2)
		ms3, _ := xctRgReadMeta(c1, i3)
		cs0, _ := xctRgReadLoop(c1, i0, 16, nil, true)
		cs1, _ := xctRgReadLoop(c1, i1, 16, nil, true)
		cs2, _ := xctRgReadLoop(c1, i2, 16, nil, true)
		cs3, _ := xctRgReadLoop(c1, i3, 16, nil, true)
		ms := alOr(
			ms0,
			func() any {
				return alOr(ms1, func() any { return alOr(ms2, func() any { return ms3 }) })
			},
		)
		cs := alOr(
			cs0,
			func() any {
				return alOr(cs1, func() any { return alOr(cs2, func() any { return cs3 }) })
			},
		)
		c2 := xctRgPut(
			func() any { if alTruthy(ms) { return xctViol(c1, alCat(where, ": secret string length passed to ", name)) }; return c1 }(),
			site,
			nil,
			cs,
			nil,
			"str",
		)
		ret := func() any {
			if (!alTruthy(opn)) {
				return xctWithLn(xctPtrAv(site, "str"), ln)
			} else if (alTruthy(tknown) && (tv == 0)) {
				return xctWithLn(xctPtrAv(site, "str"), xctLn(a3))
			} else {
				return xctJoin(xctPtrAv(site, "str"), alPut(xctConst(7), 0, cs))
			}
		}()
		return alValues(c2, ret)
	}
}

// Exact CT summary for all 38 boxed `!ffi` zero-copy crypto builtins (`rt_ffi_zc_*`): requires all boxed arguments
// public, public context headers on context-consuming calls, and taints memory (`"tcb"` spared only when disjoint).
func xctRtZcFfi(c XaiCfgMap, name string, args []any, where string) (any, any) {
	n := xctZcFfiArity(name)
	enoughP := (xavListLen(args) >= n)
	c1 := func() any { if (!alTruthy(enoughP)) { return xctViol(c, alCat(where, ": missing arguments to ", name, " (fail closed)")) }; return xctRtZcFfiChk(c, args, 0, n, name, where) }()
	hasTc := xcbZcFfiOutHasTcP(name, args)
	disj := alAnd(
		enoughP,
		func() any {
			return alAnd((!alTruthy(hasTc)), func() any { return xcbZcFfiDisjointP(c1, name, args) })
		},
	)
	keepCtx := func() any { if alTruthy(enoughP) { return xctZcFfiKeepCtxId(c1, name, args, disj) }; return nil }()
	c2 := xctZcFfiTaintMem(c1, disj, keepCtx)
	openP := alOr(
		xavStrEndsWithP(name, "_open"),
		func() any {
			return xavStrEndsWithP(name, "_open_noclobb")
		},
	)
	secRet := alAnd(openP, func() any { return (!(alTruthy(xctDeclassP(c, alGet(c, "fn"))))) })
	return c2, xctFixnumAv(secRet)
}

// CT summary for pure native `bytes-hkdf-sha256-expand` (3 args) & `bytes-hkdf-sha256-expand-label` (4 args).
func xctRtHkdf(c XaiCfgMap, name string, args []any, site string, where string) (any, any) {
	lblP := alEqual(name, "rt_b_bytes_hkdf_sha256_expand_label")
	want := func() any { if alTruthy(lblP) { return 4 }; return 3 }()
	if (xavListLen(args) < want) {
		return xctViol(c, alCat(where, ": missing arguments to ", name, " (fail closed)")), xctTop()
	} else {
		a0 := xctArg(args, 0)
		a1 := xctArg(args, 1)
		a2 := xctArg(args, 2)
		a3 := func() any { if alTruthy(lblP) { return xctArg(args, 3) }; return nil }()
		c1 := xctNeedPub(
			xctNeedPub(
				xctNeedPub(c, a0, alCat("secret pointer passed to ", name), where),
				a1,
				alCat("info/label pointer passed to ", name),
				where,
			),
			a2,
			alCat(func() any { if alTruthy(lblP) { return "context pointer" }; return "output length" }(), " passed to ", name),
			where,
		)
		c2 := func() any { if alTruthy(lblP) { return xctNeedPub(c1, a3, alCat("output length passed to ", name), where) }; return c1 }()
		ids0 := append(xctBaseIds(a0), xctBaseIds(a1))
		ids := func() any { if alTruthy(lblP) { return append(ids0, xctBaseIds(a2)) }; return ids0 }()
		ol := func() any { if alTruthy(lblP) { return a3 }; return a2 }()
		ln := func() any {
			if (alTruthy(xctKnownP(ol)) &&
				((xctKo(ol) & 7) == 0) &&
				(alShr(xctKo(ol), 3) >= 0) &&
				(alShr(xctKo(ol), 3) <= 8160)) {
				return alPut(map[any]any{}, alShr(xctKo(ol), 3), true)
			} else {
				return nil
			}
		}()
		ms, _ := xctRgReadMeta(c2, ids)
		cs, _ := xctRgReadLoop(c2, ids, 16, nil, true)
		return xctRgPut(
			func() any { if alTruthy(ms) { return xctViol(c2, alCat(where, ": secret string length passed to ", name)) }; return c2 }(),
			site,
			nil,
			cs,
			nil,
			"str",
		), xctWithLn(xctPtrAv(site, "str"), ln)
	}
}

// CT summary for `secret-slot-aes{128,256}-ecb` (2 args: handle, blk16 -> 16B secret str).
func xctRtSslotEcb(c XaiCfgMap, name string, args []any, site string, where string) (any, any) {
	if (xavListLen(args) < 2) {
		return xctViol(c, alCat(where, ": missing arguments to ", name, " (fail closed)")), xctTop()
	} else {
		a0 := xctArg(args, 0)
		a1 := xctArg(args, 1)
		c1 := xctNeedPub(
			xctNeedPub(c, a0, alCat("handle passed to ", name), where),
			a1,
			alCat("block pointer passed to ", name),
			where,
		)
		ms, _ := xctRgReadMeta(c1, xctBaseIds(a1))
		c2 := func() any { if alTruthy(ms) { return xctViol(c1, alCat(where, ": secret block length passed to ", name)) }; return c1 }()
		return xctRgPut(c2, site, nil, true, nil, "str"), xctWithLn(xctPtrAv(site, "str"), alPut(map[any]any{}, 16, true))
	}
}

// CT summary for `secret-slot-aes{128,256}-ecb-into` (4 args: dst, handle, src, out-len -> u8-vec).
// Preserves the packed-vector `"i64vec"` layout (public length metadata, secret bytes) and destination aliases on FBIP.
func xctRtSslotEcbInto(c XaiCfgMap, name string, args []any, site string, where string) (any, any) {
	if (xavListLen(args) < 4) {
		return xctViol(c, alCat(where, ": missing arguments to ", name, " (fail closed)")), xctTop()
	} else {
		a0 := xctArg(args, 0)
		a1 := xctArg(args, 1)
		a2 := xctArg(args, 2)
		a3 := xctArg(args, 3)
		c1 := xctNeedPub(
			xctNeedPub(
				xctNeedPub(
					xctNeedPub(c, a0, alCat("dst pointer passed to ", name), where),
					a1,
					alCat("handle passed to ", name),
					where,
				),
				a2,
				alCat("src pointer passed to ", name),
				where,
			),
			a3,
			alCat("out-len passed to ", name),
			where,
		)
		dids := xctBaseIds(a0)
		ids := append(dids, xctBaseIds(a2))
		fb := xavStrStartsWithP(name, "rt_fbip_")
		c2 := func() any { if alTruthy(xctRgMetaSecP(c1, ids, nil)) { return xctViol(c1, alCat(where, ": secret length passed to ", name)) }; return c1 }()
		c3 := func() any { if alTruthy(fb) { return xctRgWriteLoop(c2, dids, 16, true, nil) }; return c2 }()
		c4 := xctRgPut(c3, site, nil, true, nil, "i64vec")
		rs := func() any { if alTruthy(fb) { return xctRsUnion(alPut(map[any]any{}, site, true), xctMemRs(a0)) }; return alPut(map[any]any{}, site, true) }()
		return c4, xctWithLn(xctWithRs(xctPtrAv(site, "i64vec"), rs, nil), xctLn(a0))
	}
}

// CT summary for `secret-slot-aes128-hp-mask5` (3 args: handle, src, off -> guaranteed non-allocating 40-bit fixnum).
// Fails closed on any other name (e.g. `rt_b_secret_slot_aes128_ecb_u64` which boxes BigInts on secret top 4 bits).
func xctRtSslotEcbWord(c XaiCfgMap, name string, args []any, where string) any {
	if (!(alEqual(name, "rt_b_secret_slot_aes128_hp_mask5"))) {
		return alValues(xctViol(
			c,
			alCat(where, ": ", name, " is not constant-time (secret-dependent boxing, fail closed)"),
		), xctTop())
	} else if (xavListLen(args) < 3) {
		return alValues(xctViol(c, alCat(where, ": missing arguments to ", name, " (fail closed)")), xctTop())
	} else {
		a0 := xctArg(args, 0)
		a1 := xctArg(args, 1)
		a2 := xctArg(args, 2)
		c1 := xctNeedPub(
			xctNeedPub(
				xctNeedPub(c, a0, alCat("handle passed to ", name), where),
				a1,
				alCat("src pointer passed to ", name),
				where,
			),
			a2,
			alCat("offset passed to ", name),
			where,
		)
		c2 := func() any { if alTruthy(xctRgMetaSecP(c1, xctBaseIds(a1), nil)) { return xctViol(c1, alCat(where, ": secret length passed to ", name)) }; return c1 }()
		return alValues(c2, xctFixnumAv(true))
	}
}

// True when `rt_ffi_zc_*` wrapper `name` reads and branches on context header words `[0..24]` of argument #0 (`ctx`).
// local
func xctZcFfiCtxReadP(name string) bool {
	return (alTruthy(xavStrEndsWithP(name, "_ctx_encrypt_block")) ||
		alTruthy(xavStrEndsWithP(name, "_ctx_hp_mask")) ||
		alTruthy(xavStrEndsWithP(name, "_ctx_seal")) ||
		alTruthy(xavStrEndsWithP(name, "_ctx_open")) ||
		alTruthy(xavStrEndsWithP(name, "_ctx_open_noclobb")))
}

// True when argument index `i` of an `n`-arg `rt_ffi_zc_*` wrapper is a borrowed raw-buffer pointer position.
// local
func xctZcFfiPtrPosP(n int64, i int64) bool {
	if ((n == 7) || (n == 9)) {
		return ((i == 0) || ((i >= 3) && ((i & 1) == 1)))
	} else if ((n & 1) == 1) {
		return ((i == 0) || ((i & 1) == 1))
	} else {
		return ((i & 1) == 0)
	}
}

// Check that boxed arguments `i..n-1` of `rt_ffi_zc_*` are public values carrying no raw stack/TCB pointers,
// no secret context header at arg #0 on context-consuming calls, and no secret heap targets outside rawbuf args.
// local
func xctRtZcFfiChk(c XaiCfgMap, args []any, i int64, n int64, name string, where string) XaiCfgMap {
	if (i >= n) {
		return c
	} else {
		v := xctArg(args, i)
		c1 := xctNeedPub(c, v, alCat("argument #", alStr(i), " passed to ", name), where)
		ctxRd := alAnd((i == 0), func() any { return xctZcFfiCtxReadP(name) })
		c2 := func() any {
			if (!(xctSo(v) == nil)) {
				return xctViol(
					c1,
					alCat(where, ": raw stack pointer argument #", alStr(i), " passed to ", name, " (fail closed)"),
				)
			} else if alTruthy(xcaTcP(v)) {
				return xctViol(
					c1,
					alCat(where, ": TCB pointer argument #", alStr(i), " passed to ", name, " (fail closed)"),
				)
			} else if (alTruthy(ctxRd) &&
				alTruthy(xctReachSecretP(c1, v)) &&
				(!(alTruthy(xctZcRawbufHdrPubP(c1, v))))) {
				return xctViol(
					c1,
					alCat(where, ": secret context header argument #0 passed to ", name, " (fail closed)"),
				)
			} else if (alTruthy(xctReachSecretP(c1, v)) &&
				(!(alTruthy(xctZcFfiPtrPosP(n, i)) && alTruthy(xctZcRawbufPtrP(c1, v))))) {
				return xctViol(
					c1,
					alCat(where, ": argument #", alStr(i), " reaching secret heap data passed to ", name, " (fail closed)"),
				)
			} else {
				return c1
			}
		}()
		return xctRtZcFfiChk(c2, args, alWrap((i + 1)), n, name, where)
	}
}

// Number of extra arguments spilled to TCB `[512 + 8*k]` for a runtime helper on `arch` ("x64": >6, "a64": >8).
func xcbRtExtraArgN(name string, arch string) int64 {
	kind := xctRtKind(name)
	nreg := xcbNreg(arch)
	if alEqual(kind, "sslot-quic-seal") {
		if (nreg < 8) {
			return alWrap((8 - nreg))
		} else {
			return 0
		}
	} else if (alEqual(kind, "argon2-fill") ||
		alEqual(kind, "sslot-seal-into") ||
		alEqual(kind, "sslot-open-into") ||
		alEqual(kind, "sslot-quic-open")) {
		if (nreg < 7) {
			return alWrap((7 - nreg))
		} else {
			return 0
		}
	} else if alEqual(kind, "zc-ffi") {
		na := xctZcFfiArity(name)
		if (na > nreg) {
			return alWrap((na - nreg))
		} else {
			return 0
		}
	} else {
		return 0
	}
}

// Accumulate `k` extra arguments from TCB `[512 + 8*i]` (`i = 0..k-1`) in reverse, then append onto `base`.
// local
func xcbRtLoadExtraRev(c XaiCfgMap, st any, i int64, k int64, where string, rev []any) (any, any) {
	if (i >= k) {
		return c, reverse(rev)
	} else {
		c1, v := xcbTcPathLoad(c, st, alWrap((512 + alWrap((8 * i)))), where)
		return xcbRtLoadExtraRev(c1, st, alWrap((i + 1)), k, where, alCons(v, rev))
	}
}

// Load `k` extra arguments from TCB `[512 + 8*i]` (`i = 0..k-1`), appending them onto `acc` in O(k): `(values c args)`.
func xcbRtLoadExtra(c XaiCfgMap, st any, i int64, k int64, where string, acc []any) (any, any) {
	c1, ex := xcbRtLoadExtraRev(c, st, i, k, where, nil)
	return c1, xavAppendFast(acc, ex)
}

// Scan AIR-L function form `f` for all `(l.alloca (i N))` sizes (16-byte aligned), in block/instruction order.
// local
func xcbScanAllocaBlks(bs any, acc any) []any {
	if (bs == nil) {
		return reverse(acc)
	} else {
		b := alHead(bs)
		if (pairp(b) && alEqual(xavAirId(alHead(b)), "block") && (xavListLen(b) >= 4)) {
			return xcbScanAllocaBlks(alTail(bs), xcbScanAllocaInsts(alTail(alTail(alTail(b))), acc))
		} else {
			return xcbScanAllocaBlks(alTail(bs), acc)
		}
	}
}

// Scan one block's forms for `l.alloca (i N)` instructions, consing `(exact-size . aligned16-stride)` onto `acc`.
// local
func xcbScanAllocaInsts(forms any, acc any) []any {
	if (!pairp(forms)) {
		return acc
	} else {
		ok, p, _ := xavAirParseInst(alHead(forms))
		if (alTruthy(ok) && alEqual(nth(1, p), "l.alloca") && pairp(nth(2, p))) {
			n := xctImm(alHead(nth(2, p)))
			if ((!(n == nil)) && (n > 0)) {
				return xcbScanAllocaInsts(alTail(forms), alCons(alCons(n, (alWrap((n + 15)) & -16)), acc))
			} else {
				return xcbScanAllocaInsts(alTail(forms), acc)
			}
		} else {
			return xcbScanAllocaInsts(alTail(forms), acc)
		}
	}
}

// True when any instruction in AIR-L blocks `bs` is a `call`/`call.u`/`tailcall`/`tailcall.u` targeting a
// `raw-f64-v2` Tier-2 layout (checked via emitted `(attr abi ...)`, call-site `(attrs ...)`, and callee attrs).
// local
func xcbHasTier2CallBlks(bs any, afns XctAmap) bool {
	if (bs == nil) {
		return nil
	} else if (pairp(alHead(bs)) &&
		alEqual(xavAirId(alHead(alHead(bs))), "block") &&
		(xavListLen(alHead(bs)) >= 4) &&
		alTruthy(func() any {
			b0 := alTail(alTail(alTail(alHead(bs))))
			body := func() any { if (pairp(b0) && pairp(alHead(b0)) && alEqual(xavAirId(alHead(alHead(b0))), "attrs")) { return alTail(b0) }; return b0 }()
			return xcbHasTier2CallInsts(body, afns)
		}())) {
		return true
	} else {
		return xcbHasTier2CallBlks(alTail(bs), afns)
	}
}

// Scan one AIR-L block's instructions for any call/tailcall carrying a `raw-f64-v2` Tier-2 ABI call layout.
// local
func xcbHasTier2CallInsts(forms any, afns XctAmap) bool {
	if (!pairp(forms)) {
		return nil
	} else {
		ok, p, _ := xavAirParseInst(alHead(forms))
		op := func() any { if alTruthy(ok) { return nth(1, p) }; return "" }()
		isC := alAnd(
			ok,
			func() any {
				return (alEqual(op, "call") ||
					alEqual(op, "call.u") ||
					alEqual(op, "tailcall") ||
					alEqual(op, "tailcall.u"))
			},
		)
		t2 := alAnd(
			isC,
			func() any {
				return alOr(
					xavListAnyP(
						func(cl any) bool {
							return (pairp(cl) &&
								((alEqual(xavAirId(alHead(cl)), "attr") &&
										(xavListLen(cl) >= 3) &&
										alEqual(xavAirId(nth(1, cl)), "abi") &&
										alTruthy(xavT2ConvHasP(nth(2, cl), "raw-f64-v2"))) ||
									(alEqual(xavAirId(alHead(cl)), "attrs") && alTruthy(xavT2ConvHasP(alTail(cl), "raw-f64-v2")))))
						},
						nth(3, p),
					),
					func() any {
						return func() any {
							nm := func() any { if pairp(nth(2, p)) { return xctSymName(alHead(nth(2, p))) }; return nil }()
							cf := func() any { if (nm == nil) { return nil }; return alGet(afns, nm) }()
							return alAnd(
								pairp(cf),
								func() any {
									return xavListAnyP(
										func(it any) bool {
											return (pairp(it) &&
												alEqual(xavAirId(alHead(it)), "attrs") &&
												alTruthy(xavT2ConvHasP(alTail(it), "raw-f64-v2")))
										},
										cf,
									)
								},
							)
						}()
					},
				)
			},
		)
		if alTruthy(t2) {
			return true
		} else {
			return xcbHasTier2CallInsts(alTail(forms), afns)
		}
	}
}

// Index of the first prologue instruction after the admitted entry label (allowing an optional leading entry
// alignment directive at index 0 matching `xcb-admit-mir-loop`, plus optional alignment directives after the label).
// local
func xcbProlStart(iv any, a64P bool) int64 {
	n := alLen(iv)
	i0 := func() any { if (n > 0) { return alAt(iv, 0) }; return nil }()
	hasAl := alAnd(
		pairp(i0),
		func() any {
			return alAnd(
				(n > 1),
				func() any {
					return func() any { if alTruthy(a64P) { return alEq(alHead(i0), alSym("align32")) }; return (numberp(alHead(i0)) && ((alHead(i0) == 191) || (alHead(i0) == 267))) }()
				},
			)
		},
	)
	eidx := func() any { if alTruthy(hasAl) { return 1 }; return 0 }()
	eins := func() any { if (eidx < n) { return alAt(iv, eidx) }; return nil }()
	eok := alAnd(
		pairp(eins),
		func() any {
			return alAnd(
				(xavListLen(eins) == 2),
				func() any {
					return func() any { if alTruthy(a64P) { return alEq(alHead(eins), alSym("lbl")) }; return (numberp(alHead(eins)) && (alHead(eins) == 0)) }()
				},
			)
		},
	)
	if (!alTruthy(eok)) {
		return -1
	} else {
		return xcbProlSkipAlign(iv, alWrap((eidx + 1)), alWrap((eidx + 6)), n, a64P)
	}
}

// Skip up to 5 optional alignment directives immediately following the admitted entry label (`lim = start + 5`).
// local
func xcbProlSkipAlign(iv any, i int64, lim int64, n int64, a64P bool) int64 {
	if ((i >= n) || (i >= lim)) {
		return i
	} else {
		ins := alAt(iv, i)
		if (pairp(ins) &&
			alTruthy(func() any {
				if alTruthy(a64P) {
					return (alEq(alHead(ins), alSym("align32")) ||
						alEq(alHead(ins), alSym("align16")) ||
						alEq(alHead(ins), alSym("align")))
				} else {
					return (numberp(alHead(ins)) && ((alHead(ins) == 51) || (alHead(ins) == 191) || (alHead(ins) == 267)))
				}
			}())) {
			return xcbProlSkipAlign(iv, alWrap((i + 1)), lim, n, a64P)
		} else {
			return i
		}
	}
}

// Verify the MIR function prologue's exact frame-record push (`stp-pre 29 30 31 -2` / `push rbp`) and stack
// reservation below `fp` relative to the admitted entry label, returning exact byte size or -1 (fail closed).
// local
func xcbProlFrameSz(iv any, a64P bool) int64 {
	n := alLen(iv)
	p := xcbProlStart(iv, a64P)
	if ((p < 0) || (alWrap((n - p)) < 2)) {
		return -1
	} else if alTruthy(a64P) {
		s1 := alAt(iv, p)
		s2 := alAt(iv, alWrap((p + 1)))
		if (pairp(s1) &&
			(xavListLen(s1) == 5) &&
			alEq(alHead(s1), alSym("stp-pre")) &&
			alEqual(nth(1, s1), 29) &&
			alEqual(nth(2, s1), 30) &&
			alEqual(nth(3, s1), 31) &&
			alEqual(nth(4, s1), -2) &&
			pairp(s2) &&
			(xavListLen(s2) == 3) &&
			alEq(alHead(s2), alSym("mov-rr")) &&
			alEqual(nth(1, s2), 29) &&
			alEqual(nth(2, s2), 31)) {
			return xcbProlA64Loop(iv, alWrap((p + 2)), alWrap((p + 8)), n, 0)
		} else {
			return -1
		}
	} else {
		s1 := alAt(iv, p)
		s2 := alAt(iv, alWrap((p + 1)))
		if (pairp(s1) &&
			(xavListLen(s1) == 2) &&
			alEqual(nth(0, s1), 18) &&
			alEqual(nth(1, s1), 5) &&
			pairp(s2) &&
			(xavListLen(s2) == 3) &&
			alEqual(nth(0, s2), 1) &&
			alEqual(nth(1, s2), 5) &&
			alEqual(nth(2, s2), 4)) {
			return xcbProlX64Loop(iv, alWrap((p + 2)), alWrap((p + 8)), n, 0)
		} else {
			return -1
		}
	}
}

// Accumulate x86-64 prologue `push imm` (`op 20`) / `sub rsp, k` (`op 12`) reservation after `mov rbp, rsp`.
// local
func xcbProlX64Loop(iv any, i int64, lim int64, n int64, acc int64) int64 {
	if ((i >= n) || (i > lim)) {
		return acc
	} else {
		ins := alAt(iv, i)
		if (pairp(ins) && alEqual(nth(0, ins), 20) && (xavListLen(ins) == 2)) {
			return xcbProlX64Loop(iv, alWrap((i + 1)), lim, n, alWrap((acc + 8)))
		} else if (pairp(ins) &&
			alEqual(nth(0, ins), 12) &&
			(xavListLen(ins) == 3) &&
			alEqual(nth(1, ins), 4) &&
			numberp(nth(2, ins)) &&
			(nth(2, ins) >= 0)) {
			return xcbProlX64Loop(iv, alWrap((i + 1)), lim, n, alWrap((acc + nth(2, ins))))
		} else {
			return acc
		}
	}
}

// Accumulate AArch64 prologue `sub-i`/`sub-i12 sp, sp, k` reservation after `mov x29, sp`.
// local
func xcbProlA64Loop(iv any, i int64, lim int64, n int64, acc int64) int64 {
	if ((i >= n) || (i > lim)) {
		return acc
	} else {
		ins := alAt(iv, i)
		if (pairp(ins) &&
			alEq(alHead(ins), alSym("sub-i")) &&
			(xavListLen(ins) == 4) &&
			alEqual(nth(1, ins), 31) &&
			alEqual(nth(2, ins), 31) &&
			numberp(nth(3, ins)) &&
			(nth(3, ins) >= 0)) {
			return xcbProlA64Loop(iv, alWrap((i + 1)), lim, n, alWrap((acc + nth(3, ins))))
		} else if (pairp(ins) &&
			alEq(alHead(ins), alSym("sub-i12")) &&
			(xavListLen(ins) == 4) &&
			alEqual(nth(1, ins), 31) &&
			alEqual(nth(2, ins), 31) &&
			numberp(nth(3, ins)) &&
			(nth(3, ins) >= 0)) {
			return xcbProlA64Loop(iv, alWrap((i + 1)), lim, n, alWrap((acc + alWrap((nth(3, ins) * 4096)))))
		} else {
			return acc
		}
	}
}

// Build per-function `l.alloca` map `entry_sp_off -> exact_req_size` and `altop` boundary for `--ct-rt` MIR function `lbl`:
// verifies the MIR prologue's actual stack reservation equals `tot`, advances slots by exact 16B stride while storing
// exact requested `n` in `almap`, and returns `(values almap altop alerr)` failing closed on prologue/Tier-2 mismatch.
func xcbBuildAllocaMap(c XaiCfgMap, lbl string, tot int64, iv any) (any, any, any) {
	if (!(alTruthy(alGet(c, "rt-mode")))) {
		return nil, nil, nil
	} else {
		fname := alGet(alGet(c, "mnames"), lbl)
		afns := alGet(c, "afns")
		afn := func() any { if stringp(fname) { return alGet(afns, fname) }; return nil }()
		sizes := func() any { if (pairp(afn) && (xavListLen(afn) >= 4)) { return xcbScanAllocaBlks(alTail(alTail(alTail(afn))), nil) }; return nil }()
		if (sizes == nil) {
			return nil, nil, nil
		} else {
			a64P := alEqual(alGet(c, "arch"), "a64")
			prol := xcbProlFrameSz(iv, a64P)
			if ((tot <= 0) || (!(prol == tot))) {
				return nil, nil, alCat("[B] ", fname, ": MIR prologue reservation (", alStr(prol), ") mismatches frame metadata (", alStr(tot), ") for l.alloca partition (fail closed)")
			} else if alTruthy(xcbHasTier2CallBlks(alTail(alTail(alTail(afn))), afns)) {
				return nil, nil, alCat("[B] ", fname, ": Tier-2 raw-f64-v2 call combined with l.alloca in --ct-rt is unsupported (fail closed)")
			} else {
				fpOff := func() any { if alTruthy(a64P) { return -16 }; return -8 }()
				base := alWrap((fpOff - tot))
				am, atop := xcbBuildAllocaLoop(sizes, base, fpOff, map[any]any{})
				if (am == nil) {
					return nil, nil, alCat("[B] ", fname, ": l.alloca total size exceeds MIR frame below fp (fail closed)")
				} else {
					return am, atop, nil
				}
			}
		}
	}
}

// Accumulate `(lo -> exact_req_size)` entries advancing `cur` by 16-byte aligned stride; fails closed (`nil`) if > `fp-off`.
// local
func xcbBuildAllocaLoop(sizes []any, cur int64, fpOff int64, m XctAmap) (any, any) {
	if (sizes == nil) {
		if (cur <= fpOff) {
			return m, cur
		} else {
			return nil, nil
		}
	} else {
		p := alHead(sizes)
		req := alHead(p)
		stride := alTail(p)
		return xcbBuildAllocaLoop(alTail(sizes), alWrap((cur + stride)), fpOff, alPut(m, cur, req))
	}
}

// Check whether computing `so + disp` into a non-SP register in `--ct-rt` mode materializes an exact `l.alloca`
// buffer base from `c["almap"]`: returns `(values c av)` when matched, else `(values c nil)`.
// Recursive functions fail closed on `fld`/`di` so concurrent live activations never share definite-init identity.
func xcbTryAllocaMat(c XaiCfgMap, base any, disp int64) (any, any) {
	almap := alGet(c, "almap")
	so := xctSo(base)
	if ((almap == nil) || (so == nil)) {
		return c, nil
	} else {
		eff := xcbFxAdd(so, disp)
		sz := func() any { if (eff == nil) { return nil }; return alGet(almap, eff) }()
		if (sz == nil) {
			return c, nil
		} else {
			fn := alGet(c, "fn")
			id := alCat("al:", fn, "@", alStr(eff))
			c0 := xctRgPut(c, id, true, true, nil, "obj")
			c1 := func() any { if alTruthy(xctFnRecP(c0, fn)) { return xctFldKill(c0, id) }; return xctFldInit(c0, id, map[any]any{}) }()
			c2 := alPut(alPut(c1, "alsz", alPut(alMapGetOr(c1, "alsz", map[any]any{}), id, sz)), "alown", alPut(alMapGetOr(c1, "alown", map[any]any{}), id, fn))
			return c2, xctWithPo(xctMk(nil, 0, 0, nil, nil, alPut(map[any]any{}, id, true), nil), 0)
		}
	}
}

// Sound bounds check on an access `[ab + disp (+ ix*sc)]` of width `w` when `ids` includes any `al:...` region.
// Evaluates raw `raw-orel` (before `xct-orel-w`) and indexed offsets: returns `(values oerr widen-p)` where `oerr`
// flags a provably out-of-bounds constant access and `widen-p` flags an unproved dynamic/indexed access that must
// conservatively widen across all `al:...` regions and active stack slots.
func xcbAllocaAccessCheck(c XaiCfgMap, ids XaiStrList, ab any, ix int64, ixv any, sc int64, disp int64, rawOrel any, w int64) any {
	alsz := alGet(c, "alsz")
	if ((alsz == nil) ||
		(!(alTruthy(xavListAnyP(
			func(id string) bool {
				return alHas(alsz, id)
			},
			ids,
		))))) {
		return alValues(nil, nil)
	} else if ((!alTruthy(fixnump(w))) || (w <= 0) || (w > 65536)) {
		return alValues("invalid access width on l.alloca region (fail closed)", true)
	} else {
		po := xctPo(ab)
		exactOff := func() any {
			if ((ix < 0) && numberp(rawOrel)) {
				return rawOrel
			} else if ((ix >= 0) &&
				numberp(po) &&
				(sc >= 0) &&
				(sc <= 1024) &&
				(!(ixv == nil)) &&
				alTruthy(xctKnownP(ixv))) {
				k := xctKo(ixv)
				p1 := xcbFxAdd(po, disp)
				if ((p1 == nil) || (k < -67108864) || (k > 67108864)) {
					return nil
				} else {
					return xcbFxAdd(p1, alWrap((k * sc)))
				}
			} else {
				return nil
			}
		}()
		bndHi := func() any {
			if (!(exactOff == nil)) {
				return nil
			} else if ((ix < 0) && pairp(rawOrel) && numberp(alTail(rawOrel)) && (alHead(rawOrel) >= 0)) {
				return xcbFxAdd(alTail(rawOrel), w)
			} else if ((ix >= 0) &&
				numberp(xctPoLb(po)) &&
				numberp(xctPoUb(po)) &&
				(sc >= 0) &&
				(sc <= 1024) &&
				(!(ixv == nil)) &&
				alTruthy(xctNn(ixv)) &&
				numberp(xctMaxOf(ixv)) &&
				(xctMaxOf(ixv) <= 67108864)) {
				lo1 := xcbFxAdd(xctPoLb(po), disp)
				hi1 := xcbFxAdd(xctPoUb(po), disp)
				sw := xcbFxAdd(alWrap((xctMaxOf(ixv) * sc)), w)
				if ((!(lo1 == nil)) && (lo1 >= 0) && (!(hi1 == nil)) && (!(sw == nil))) {
					return xcbFxAdd(hi1, sw)
				} else {
					return nil
				}
			} else {
				return nil
			}
		}()
		return xcbAllocaChkIds(alsz, ids, exactOff, bndHi, w, nil, nil)
	}
}

// Fold helper for `xcb-alloca-access-check` over `ids`: `(values oerr widen-p)`.
// local
func xcbAllocaChkIds(alsz any, ids XaiStrList, exactOff any, bndHi any, w int64, oerr any, widen bool) (any, any) {
	if (ids == nil) {
		return oerr, widen
	} else {
		id := alHead(ids)
		sz := alGet(alsz, id)
		if (!numberp(sz)) {
			return xcbAllocaChkIds(alsz, alTail(ids), exactOff, bndHi, w, oerr, widen)
		} else if numberp(exactOff) {
			eend := xcbFxAdd(exactOff, w)
			if ((exactOff < 0) || (eend == nil) || (eend > sz)) {
				return alCat("out-of-bounds access [", alStr(exactOff), "..", alStr(func() any { if (eend == nil) { return exactOff }; return eend }()), ") on l.alloca region ", id, " (size ", alStr(sz), ") (fail closed)"), true
			} else {
				return xcbAllocaChkIds(alsz, alTail(ids), exactOff, bndHi, w, oerr, widen)
			}
		} else if (numberp(bndHi) && (bndHi <= sz)) {
			return xcbAllocaChkIds(alsz, alTail(ids), exactOff, bndHi, w, oerr, widen)
		} else {
			return xcbAllocaChkIds(alsz, alTail(ids), exactOff, bndHi, w, oerr, true)
		}
	}
}

// Return all `al:...` region ids in `c["alsz"]` appended onto `ids` (for conservative dynamic-offset widening).
func xcbAllocaAllIds(c XaiCfgMap, ids XaiStrList) XaiStrList {
	alsz := alGet(c, "alsz")
	if (alsz == nil) {
		return ids
	} else {
		return append(mapKeys(alsz), ids)
	}
}

// True when any tracked active stack slot in `st` holds a secret value (used when widening an unproved dynamic `al:` load).
func xcbAnyStackSecP(st any) bool {
	return xavListAnyP(
		func(a int64) bool {
			return xctS(alGet(alAt(st, 2), a))
		},
		mapKeys(alAt(st, 2)),
	)
}

// Fail-closed disjointness check on a direct stack access `[off, off + w)` in a function with `l.alloca` buffers.
func xcbAllocaSpillErr(c XaiCfgMap, off int64, w int64) *string {
	altop := alGet(c, "altop")
	if (numberp(altop) && (off < altop)) {
		return alCat("direct stack spill [", alStr(off), "..", alStr(alWrap((off + w))), ") overlaps l.alloca area below ", alStr(altop), " (fail closed)")
	} else {
		panic("non-exhaustive")
	}
}

// Level B x86-64 MIR transfer for opcodes 54 (`rep movsb`), 55 (`rep movsq`), and 73 (`lock xchg [b+disp], r`).
func xcbStepZcOps(c XaiCfgMap, st any, ins any, idx int64) any {
	op := nth(0, ins)
	al := xavListLen(ins)
	if ((op == 54) || (op == 55)) {
		if (!(al == 1)) {
			return alValues(xctViol(c, alCat(xcbWhere(c, idx), ": malformed rep movs arity (fail closed)")), st, 3, nil)
		} else {
			dv := xcbReg(st, 7)
			sv := xcbReg(st, 6)
			cv := xcbReg(st, 1)
			step := func() any { if (op == 55) { return 8 }; return 1 }()
			nbytes := func() any {
				if (alTruthy(xctKnownP(cv)) && (xctKo(cv) >= 0) && (xctKo(cv) <= 67108864)) {
					return alWrap((xctKo(cv) * step))
				} else if (alTruthy(xctNn(cv)) && numberp(xctMaxOf(cv)) && (xctMaxOf(cv) <= 67108864)) {
					return alWrap((xctMaxOf(cv) * step))
				} else {
					return nil
				}
			}()
			where := xcbWhere(c, idx)
			c1 := xctNeedPub(
				xctNeedPub(
					xctNeedPub(c, dv, "destination pointer in rep movs", where),
					sv,
					"source pointer in rep movs",
					where,
				),
				cv,
				"count in rep movs",
				where,
			)
			tcHit := alOr(xcaTcP(dv), func() any { return xcaTcP(sv) })
			dAe := xctZcBufAllocaErr(c1, dv, nbytes, "destination", "rep movs")
			sAe := xctZcBufAllocaErr(c1, sv, nbytes, "source", "rep movs")
			c2 := func() any {
				if alTruthy(tcHit) {
					return xctViol(c1, alCat(where, ": rep movs through TCB pointer (fail closed)"))
				} else if (!(xctSo(dv) == nil)) {
					return xctViol(c1, alCat(where, ": rep movs into unpartitioned stack frame (fail closed)"))
				} else if (!(xctSo(sv) == nil)) {
					return xctViol(c1, alCat(where, ": rep movs from unpartitioned stack frame (fail closed)"))
				} else if (!(dAe == nil)) {
					return xctViol(c1, alCat(where, ": ", dAe))
				} else if (!(sAe == nil)) {
					return xctViol(c1, alCat(where, ": ", sAe))
				} else {
					return c1
				}
			}()
			rs0, _ := xctRgReadLoop(
	c2,
	func() any { if (sAe == nil) { return xctBaseIds(sv) }; return xcbAllocaAllIds(c2, xctBaseIds(sv)) }(),
	nil,
	nil,
	true,
)
			rs := alOr(
				rs0,
				func() any {
					return alAnd((!(sAe == nil)), func() any { return xcbAnyStackSecP(st) })
				},
			)
			dids0 := xctBaseIds(dv)
			unkD := alOr(
				tcHit,
				func() any {
					return alOr(
						(!(dAe == nil)),
						func() any {
							return xavListAnyP(
								func(id string) bool {
									return alEqual(id, "unk")
								},
								dids0,
							)
						},
					)
				},
			)
			dids := func() any {
				if (!(dAe == nil)) {
					return alCons("unk", xcbAllocaAllIds(c2, dids0))
				} else if alTruthy(tcHit) {
					return alCons("unk", dids0)
				} else {
					return dids0
				}
			}()
			c3 := xctRgWriteLoop(c2, dids, nil, rs, nil)
			ndv := xctMk(xctS(dv), 0, 0, nil, nil, xctMemRs(dv), nil)
			nsv := xctMk(xctS(sv), 0, 0, nil, nil, xctMemRs(sv), nil)
			st1 := xcbSet(xcbSet(xcbSet(st, 1, xctConst(0)), 7, ndv), 6, nsv)
			if alTruthy(unkD) {
				c4, st4 := xcbUnkStore(c3, st1, xctMk(rs, 0, 0, nil, nil, xctUnkRs(), nil))
				return alValues(c4, st4, 0, nil)
			} else {
				return alValues(c3, st1, 0, nil)
			}
		}
	} else if (op == 73) {
		if (!((al == 4) &&
			alTruthy(xavRegOkP(nth(1, ins))) &&
			alTruthy(xavI32OkP(nth(2, ins))) &&
			alTruthy(xavRegOkP(nth(3, ins))))) {
			return alValues(xctViol(c, alCat(xcbWhere(c, idx), ": invalid operand in lock xchg (fail closed)")), st, 3, nil)
		} else {
			b := nth(1, ins)
			disp := nth(2, ins)
			r := nth(3, ins)
			c1, old := xcbLoad(c, st, b, -1, disp, 8, nil, idx)
			c2, st2 := xcbStore(c1, st, b, -1, disp, 8, xcbReg(st, r), idx)
			return alValues(c2, xcbSetVn(st2, r, old, xcbFresh(idx)), 0, nil)
		}
	} else {
		return alValues(xctViol(c, alCat(xcbWhere(c, idx), ": unmodeled MIR opcode ", alStr(op), " (fail closed)")), st, 3, nil)
	}
}

// Level B external C probe call (`getenv`, `getauxval`) in `--ct-rt` mode only (x86-64 / AArch64): `(values c st-or-nil)`.
func xcbRtExtCall(c XaiCfgMap, st any, name string, idx int64, a64P bool) any {
	where := xcbWhere(c, idx)
	args := func() any { if alTruthy(a64P) { return xcaArgAvs(st) }; return xcbArgAvs(st) }()
	c2, r, handled := xctRtExtProbeApply(c, name, args, where)
	if (!alTruthy(handled)) {
		return alValues(c2, nil)
	} else if alTruthy(a64P) {
		return alValues(c2, xcbDropSv(
			xcbKillBelowSp(
				xcbDropTcWords(xcbSetFlags(xcbSet(xcbSet(xcaClobber(st, 0), 0, r), 30, xctPub()), true, nil)),
				xcaSp(st),
			),
		))
	} else {
		st2 := xcbClobber(xcbClobber(xcbDropTcWords(st), 4039, 0, 0), 65535, 16, 0)
		return alValues(c2, xcbDropSv(xcbKillBelowSp(xcbSetFlags(xcbSet(st2, 0, r), true, nil), xcbSp(st2))))
	}
}

