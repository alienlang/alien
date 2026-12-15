// [Alien pure view (go) | 93 fns, 0 structs | 0 effectful]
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

// Build entry argument values, tagging exact boxed `(rawbuf, fix)` entry span pairs `(i, i+1)` with
// `"p:arg<i>"` and `"c:arg<i>"` in slot 13 for proven-disjoint `rt_ffi_zc_*` output span verification.
func xctEntryArgsZc(c XaiCfgMap, kinds XaiStrList, i int64, idxs []any, ovr XctAmap, prevId any, acc []any) (any, any) {
	if (kinds == nil) {
		return c, reverse(acc)
	} else {
		ki := alHead(kinds)
		oi := alGet(ovr, i)
		k := func() any { if (oi == nil) { return ki }; return oi }()
		sec := xavListAnyP(
			func(j any) bool {
				return (j == i)
			},
			idxs,
		)
		id := alCat("arg", alStr(i))
		pairP := alAnd(
			(prevId == nil),
			func() any {
				return alAnd(
					(alEqual(oi, "rawbuf-s") || alEqual(oi, "rawbuf-p")),
					func() any {
						return alAnd(
							(alEqual(ki, "fix") || alEqual(ki, "val")),
							func() any {
								return alAnd(
									pairp(alTail(kinds)),
									func() any {
										return alAnd(
											alEqual(alHead(alTail(kinds)), "fix"),
											func() any {
												return alAnd(
													func() any {
														on := alGet(ovr, alWrap((i + 1)))
														return ((on == nil) || alEqual(on, "fix"))
													}(),
													func() any {
														return (!(alTruthy(xavListAnyP(
															func(j any) bool {
																return (j == alWrap((i + 1)))
															},
															idxs,
														))))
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
		c2, av0 := xctEntryArg(c, k, i, sec)
		av := func() any {
			if alTruthy(pairP) {
				return alPut(av0, 13, alCat("p:", id))
			} else if stringp(prevId) {
				return alPut(av0, 13, alCat("c:", prevId))
			} else {
				return av0
			}
		}()
		return xctEntryArgsZc(
			c2,
			alTail(kinds),
			alWrap((i + 1)),
			idxs,
			ovr,
			func() any { if alTruthy(pairP) { return id }; return nil }(),
			alCons(av, acc),
		)
	}
}

// Return the set of functions in call graph `adj` (`fn -> (list callee)`) lying on any directed cycle (`u ->+ u`).
// local
func xctCgRecFns(adj XctAmap) XctAmap {
	return xavListFold(
		func(acc XctAmap, u string) XctAmap {
			if alTruthy(xctCgReachesP(adj, u, alGet(adj, u), map[any]any{})) {
				return alNarrow[XctAmap](alPut(acc, u, true))
			} else {
				return acc
			}
		},
		map[any]any{},
		mapKeys(adj),
	)
}

// True when `want` is reachable from worklist `wl` in call graph `adj` (BFS/DFS with visited map `vis`).
// local
func xctCgReachesP(adj XctAmap, want string, wl []any, vis XctAmap) bool {
	if (wl == nil) {
		return nil
	} else {
		v := alHead(wl)
		if alEqual(v, want) {
			return true
		} else if alHas(vis, v) {
			return xctCgReachesP(adj, want, alTail(wl), vis)
		} else {
			return xctCgReachesP(
				adj,
				want,
				xavAppendFast(alMapGetOr(adj, v, nil), alTail(wl)),
				alPut(vis, v, true),
			)
		}
	}
}

// Precompute all statically recursive AIR-L functions (direct or mutual cycles) in `fns` before memoized rounds.
func xctPrecomputeRecFns(fns XaiCfgMap, rtMode bool) XctAmap {
	adj := xavListFold(
		func(acc XctAmap, fn string) XctAmap {
			f := alGet(fns, fn)
			bs := func() any { if (pairp(f) && (xavListLen(f) >= 4)) { return alTail(alTail(alTail(f))) }; return nil }()
			return alNarrow[XctAmap](alPut(acc, fn, mapKeys(xctAirCgBlks(bs, fns, rtMode, map[any]any{}))))
		},
		map[any]any{},
		mapKeys(fns),
	)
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

// Precompute all statically recursive MIR functions (direct or mutual call/tail-branch cycles) in `mfns`.
func xcbPrecomputeRecFns(mfns XaiCfgMap, a64P bool) XctAmap {
	adj := xavListFold(
		func(acc XctAmap, lbl string) XctAmap {
			ent := alGet(mfns, lbl)
			insts := func() any { if (pairp(ent) && (xavListLen(ent) >= 5)) { return nth(4, ent) }; return nil }()
			return alNarrow[XctAmap](alPut(acc, lbl, mapKeys(xcbMirCgInsts(insts, mfns, a64P, map[any]any{}))))
		},
		map[any]any{},
		mapKeys(mfns),
	)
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
// `(air-fn NAME)` tags when AIR-L is present instead of silently falling back to raw GPR argument kinds.
func xcbMirAirFn(fns XaiCfgMap, byAir any, fe any, lbl string, allInFns bool) any {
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
	} else if (alTruthy(xcbExactLblOkP(lbl, allInFns)) && alHas(fns, lbl)) {
		return alValues(alGet(fns, lbl), nil)
	} else {
		return alValues(nil, nil)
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

// Resolve the unique highest-priority MIR label matching AIR name `by-air`: `(values lbl err)`, rejecting ties.
func xcbResolveMirLbl(mfns XaiCfgMap, mnames XaiCfgMap, labels []any, byAir string, allInFns bool) any {
	return xcbResolveMirLblLoop(mfns, mnames, labels, byAir, allInFns, 0, nil, nil)
}

// Pick the unique MIR label for `want`/`by-air`, checking AIR-name priority/ties before eligible raw MIR label fallback.
func xcbPickMirLbl(mfns XaiCfgMap, mnames XaiCfgMap, labels []any, byAir any, want string, exactP bool, allInFns bool) any {
	if (!(byAir == nil)) {
		rl, re := xcbResolveMirLbl(mfns, mnames, labels, byAir, allInFns)
		if (!(re == nil)) {
			return alValues(nil, re)
		} else if (!(rl == nil)) {
			return alValues(rl, nil)
		} else if ((!alTruthy(exactP)) &&
			alHas(mfns, want) &&
			(stringp(xcbMirAirTag(alGet(mfns, want))) ||
				(alTruthy(xcbExactLblOkP(want, allInFns)) && alEqual(alGet(mnames, want), byAir)))) {
			return alValues(want, nil)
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

// True when `mir` and `lnames` have equal length and no explicit `(air-fn NAME)` tag contradicts its positional `lnames` entry.
func xcbMirPosOrderOkP(mir []any, lnames []any) bool {
	if ((mir == nil) && (lnames == nil)) {
		return true
	} else if ((mir == nil) || (lnames == nil)) {
		return nil
	} else {
		tag := xcbMirAirTag(alHead(mir))
		if (stringp(tag) && (!(alEqual(tag, alHead(lnames))))) {
			return nil
		} else {
			return xcbMirPosOrderOkP(alTail(mir), alTail(lnames))
		}
	}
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

// Choose the recorded AIR name for MIR entry `fe`: explicit `(air-fn NAME)`, then eligible exact `fns` match
// (`all-in-fns` or non-`xfn_<digits>` label when positional order is absent or all untagged labels match), else positional `lnames`.
func xcbMirPutName(nm XaiCfgMap, lbl string, fe any, fns XaiCfgMap, lnames []any, allInFns bool) XaiCfgMap {
	tag := xcbMirAirTag(fe)
	if stringp(tag) {
		return alNarrow[XaiCfgMap](alPut(nm, lbl, tag))
	} else if (alHas(fns, lbl) &&
		(alTruthy(allInFns) || ((lnames == nil) && (!alTruthy(xcbGenMirLblP(lbl)))))) {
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

// Intersect two definite-init key maps (nil = unreached bottom; empty map = no definitely initialized slots).
func xctDiInter(a any, b any) any {
	if (a == nil) {
		return b
	} else if (b == nil) {
		return a
	} else {
		return xavListFold(
			func(acc XctAmap, k string) XctAmap {
				if alHas(b, k) {
					return alNarrow[XctAmap](alPut(acc, k, true))
				} else {
					return acc
				}
			},
			map[any]any{},
			mapKeys(a),
		)
	}
}

// Union definite-init keys from `src` into `dst` (handles nil/non-map `dst` or `src`).
func xctDiUnion(dst any, src any) XctAmap {
	d := func() any { if mapp(dst) { return dst }; return map[any]any{} }()
	if (!mapp(src)) {
		return d
	} else {
		return xavListFold(
			func(acc XctAmap, k string) XctAmap {
				return alNarrow[XctAmap](alPut(acc, k, true))
			},
			d,
			mapKeys(src),
		)
	}
}

// Extract only `"di:..."` definite-init facts from Level A `facts` map `fm` (returns empty map if `fm` is nil/non-map).
func xctDiOnly(fm any) XctAmap {
	if (!mapp(fm)) {
		return map[any]any{}
	} else {
		return xavListFold(
			func(acc XctAmap, k string) XctAmap {
				if alTruthy(xavStrStartsWithP(k, "di:")) {
					return alNarrow[XctAmap](alPut(acc, k, true))
				} else {
					return acc
				}
			},
			map[any]any{},
			mapKeys(fm),
		)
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
				nv := func() any { if (numberp(xctUub(nv0)) && (xctUub(nv0) <= 65536)) { return alPut(alPut(xctWithNn(nv0), 3, true), 4, true) }; return nv0 }()
				return xctRefineUFacts(alTail(ks), n, vn, nv)
			} else {
				return xctRefineUFacts(alTail(ks), n, vn, v)
			}
		} else {
			return xctRefineUFacts(alTail(ks), n, vn, v)
		}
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

// Join of two object positions: exact match stays unchanged; two distinct exact integers widen immediately (stopping
// `p += k` streaming pointer loops in 1 step); merging with a finite interval `(lo . hi)` up to 4096 preserves bounded
// `l.alloca` loop offsets in Level A SSA joins without climbing on streaming pointers.
func xctPoJoin(a any, b any) any {
	if ((a == nil) || (b == nil)) {
		return nil
	} else if alEqual(a, b) {
		return a
	} else {
		lo := func() any { if (xctPoLb(a) < xctPoLb(b)) { return xctPoLb(a) }; return xctPoLb(b) }()
		ua := xctPoUb(a)
		ub := xctPoUb(b)
		if (numberp(a) && numberp(b)) {
			return []any{lo}
		} else if (numberp(ua) && numberp(ub) && (lo >= 0)) {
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

// Canonical string serialization of a definite-init key map (`nil` = unreached, `'bot` = r0!=0 bottom).
func xctDiSer(m any) string {
	if (m == nil) {
		return "_"
	} else if alEq(m, alSym("bot")) {
		return "!"
	} else {
		return xavListFold(
			func(acc string, k string) string {
				return alCat(acc, ";", k)
			},
			"",
			mapKeys(m),
		)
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

// Drop all `di` and `diz` entries matching prefix `pfx` from register map `regs`.
func xcbRegsDropDiPfx(regs XctAmap, pfx string) XctAmap {
	r1 := func() any { if alHas(regs, "di") { return alPut(regs, "di", xcbDiDropPfx(alGet(regs, "di"), pfx)) }; return regs }()
	r2 := func() any { if alHas(r1, "diz") { return alPut(r1, "diz", xcbDiDropPfx(alGet(r1, "diz"), pfx)) }; return r1 }()
	return r2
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
		alTruthy(xavListAllP(
			func(id string) bool {
				return ((!(alEqual(id, "unk"))) &&
					(!(alEqual(id, "tcb"))) &&
					((alsz == nil) || (!(alHas(alsz, id)))) &&
					alEqual(alAt(xctRgGet(c, id), 3), "rawbuf"))
			},
			mapKeys(rs),
		)))
}

// True when `(pv, cv)` is an exact, unmodified boxed entry borrowed-buffer `(ptr, cap)` span pair (`"p:arg<i>"`
// paired with fixnum `"c:arg<i>"` on single `"rawbuf"` region `arg<i>` at `po == 0`), proving `rt_ffi_val_to_u64(pv)`
// and `rt_ffi_val_to_i64(cv)` decode the exact caller-borrowed span validated by `rt_zc_span_bad` before any write.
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
			return (alEqual(alSub(cz, 2, alLen(cz)), id) && (xavListLen(mapKeys(rs)) == 1) && alHas(rs, id))
		}()))
}

// True when every output `(ptr, cap)` span written by `rt_ffi_zc_*` helper `name` is an exact, unmodified boxed
// entry borrowed-buffer parameter pair (proven disjoint from saved-LR slot `entry_sp - 8` and every Alien frame).
func xcbZcFfiDisjointP(c XaiCfgMap, name string, args []any) bool {
	if alEqual(name, "rt_ffi_zc_sha256") {
		return xcbZcFfiSpanOkP(c, xctArg(args, 2), xctArg(args, 3))
	} else if alEqual(name, "rt_ffi_zc_hmac_sha256") {
		return xcbZcFfiSpanOkP(c, xctArg(args, 4), xctArg(args, 5))
	} else if alTruthy(xavStrEndsWithP(name, "_seal")) {
		return (alTruthy(xcbZcFfiSpanOkP(c, xctArg(args, 8), xctArg(args, 9))) &&
			alTruthy(xcbZcFfiSpanOkP(c, xctArg(args, 10), xctArg(args, 11))))
	} else if alTruthy(xavStrEndsWithP(name, "_open")) {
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

// Level B helper: apply conditional zero-return definite-init map `diz:<vn>` onto `st` when `vn == 0` holds.
func xcbApplyDiz(st any, vn any) any {
	if (vn == nil) {
		return st
	} else {
		diz := alGet(alAt(st, 3), alCat("diz:", alStr(vn)))
		if (mapp(diz) && (alLen(diz) > 0)) {
			return xcbSetDi(st, xctDiUnion(xcbDi(st), diz))
		} else {
			return st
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

// True when every region in `rs` is attributed (not nil, not `"unk"`, not `"tcb"`).
// local
func xctZcAttrPtrP(v any) bool {
	rs := xctRs(v)
	return ((!(rs == nil)) &&
		alTruthy(xavListAllP(
			func(id string) bool {
				return ((!(alEqual(id, "unk"))) && (!(alEqual(id, "tcb"))))
			},
			mapKeys(rs),
		)))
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

// True when `fn` is one of the 5 audited `--ct-rt` HW AEAD open wrappers whose HW leaf already discharged the
// single `--ct-leaf`-audited MAC verdict branch.
// local
func xctZcHwOpenOwnerP(fn string) bool {
	return (alEqual(fn, "rt_zc_aes_gcm_open_k") ||
		alEqual(fn, "rt_zc_aes128_gcm_open_ctx") ||
		alEqual(fn, "rt_zc_aes256_gcm_open_ctx") ||
		alEqual(fn, "rt_zc_cc_aead_hw") ||
		alEqual(fn, "rt_zc_chacha20_poly1305_open_ctx"))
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

// Exact CT summary for the `--ct-leaf`-audited GCM and ChaCha20-Poly1305 HW leaves in `--ct-rt` mode only.
// Validates `ctx`, `outp`, `tagp`, and all input spans (`kp`, `np`, `ap`, `inp`) against `l.alloca` sizes.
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
			decKnown := alAnd(xctKnownP(isdec), func() any { return ((xctKo(isdec) == 0) || (xctKo(isdec) == 1)) })
			fastOk := func() any {
				if alTruthy(gcmP) {
					return alAnd(
						xctKnownP(alGet(wm, 88)),
						func() any {
							return alAnd(
								(xctKo(alGet(wm, 88)) == 0),
								func() any {
									return alAnd(
										xctKnownP(alGet(wm, 96)),
										func() any {
											return alAnd(
												(xctKo(alGet(wm, 96)) == 0),
												func() any {
													return alAnd(xctKnownP(alGet(wm, 104)), func() any { return (xctKo(alGet(wm, 104)) == 0) })
												},
											)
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
				if alTruthy(fastOk) {
					return c4a
				} else {
					return xctViol(
						c4a,
						alCat(where, ": non-zero auxiliary ctx slot outside exact ZC fast path in ", name, " (fail closed)"),
					)
				}
			}()
			dstOk := alAnd(xctZcAttrPtrP(outp), func() any { return xctZcAttrPtrP(tagp) })
			klen := func() any { if alEqual(name, "rt_aead_aes128_gcm_hw") { return 16 }; return 32 }()
			nlen := func() any { if alTruthy(gcmP) { return func() any { if alTruthy(xctKnownP(alGet(wm, 80))) { return xctKo(alGet(wm, 80)) }; return nil }() }; return 12 }()
			an := func() any { if alTruthy(xctKnownP(alen)) { return xctKo(alen) }; return nil }()
			inN := func() any { if alTruthy(xctKnownP(ilen)) { return xctKo(ilen) }; return nil }()
			bufAe := alOr(
				xctZcBufAllocaErr(c4, outp, inN, "out", name),
				func() any {
					return alOr(
						xctZcBufAllocaErr(c4, tagp, 16, "tag", name),
						func() any {
							return alOr(
								xctZcBufAllocaErr(c4, kp, klen, "key", name),
								func() any {
									return alOr(
										xctZcBufAllocaErr(c4, np, nlen, "nonce", name),
										func() any {
											return alOr(
												xctZcBufAllocaErr(c4, ap, an, "aad", name),
												func() any {
													return xctZcBufAllocaErr(c4, inp, inN, "in", name)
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
			c5 := func() any {
				if (!alTruthy(dstOk)) {
					return xctViol(
						c4,
						alCat(where, ": unattributed out/tag pointer in ctx passed to ", name, " (fail closed)"),
					)
				} else if (!(bufAe == nil)) {
					return xctViol(c4, alCat(where, ": ", bufAe))
				} else {
					return c4
				}
			}()
			inIds := append(
				xctBaseIds(kp),
				append(xctBaseIds(np), append(xctBaseIds(ap), append(xctBaseIds(inp), xctBaseIds(tagp)))),
			)
			cs, _ := xctRgReadLoop(c5, inIds, nil, nil, true)
			c6 := xctRgWriteLoop(c5, xctBaseIds(outp), nil, cs, nil)
			openOnly := alAnd(decKnown, func() any { return (xctKo(isdec) == 1) })
			c7 := func() any { if alTruthy(openOnly) { return c6 }; return xctRgWriteLoop(c6, xctBaseIds(tagp), nil, cs, nil) }()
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
	stOk := xctZcAttrPtrP(st)
	stAe := func() any { if alTruthy(stOk) { return xctZcBufAllocaErr(c1, st, 32, "state", name) }; return nil }()
	blkAe := xctZcBufAllocaErr(
		c1,
		blk,
		func() any { if (alTruthy(xctKnownP(nblks)) && (xctKo(nblks) >= 0) && (xctKo(nblks) <= 67108864)) { return alWrap((xctKo(nblks) * 64)) }; return nil }(),
		"block",
		name,
	)
	c2 := func() any {
		if (!alTruthy(stOk)) {
			return xctViol(c1, alCat(where, ": unattributed state pointer passed to ", name, " (fail closed)"))
		} else if (!(stAe == nil)) {
			return xctViol(c1, alCat(where, ": ", stAe))
		} else if (!(blkAe == nil)) {
			return xctViol(c1, alCat(where, ": ", blkAe))
		} else {
			return c1
		}
	}()
	cs, _ := xctRgReadLoop(c2, append(xctBaseIds(st), xctBaseIds(blk)), nil, nil, true)
	return xctRgWriteLoop(c2, xctBaseIds(st), nil, cs, nil), xctSec()
}

// Conservatively record an arbitrary raw-pointer secret write from `rt_ffi_zc_*`: kills every field-tracked
// slot and taints every non-TCB heap/global/borrowed-buffer region in `c["store"]` (preserving `"rawbuf"` kind
// on external borrowed buffers) without poisoning `TCB[504]` stack guards or `TCB[512..]` extra-argument spill words.
// local
func xctZcFfiTaintMem(c XaiCfgMap) XaiCfgMap {
	c1 := xavListFold(
		func(acc XaiCfgMap, id string) XaiCfgMap {
			return xctFldKill(acc, id)
		},
		c,
		mapKeys(alGet(c, "fld")),
	)
	return xavListFold(
		func(acc XaiCfgMap, id string) XaiCfgMap {
			if alEqual(id, "tcb") {
				return acc
			} else {
				k := func() any { if alEqual(alAt(xctRgGet(acc, id), 3), "rawbuf") { return "rawbuf" }; return "obj" }()
				return xctRgPut(xctMarkDhdr(acc, id), id, true, true, nil, k)
			}
		},
		c1,
		mapKeys(alGet(c1, "store")),
	)
}

// Exact CT summary for the 8 boxed `!ffi` zero-copy crypto builtins (`rt_ffi_zc_*`):
// requires all 4 / 6 / 12 boxed `(ptr, len)` arguments public (never secret pointers or secret lengths), conservatively
// applies an unattributed secret memory write over all non-TCB heap/global/buffer regions (killing all `fld` slots),
// and returns a secret fixnum on `*_open` unless explicitly `--ct-declassify`'d.
func xctRtZcFfi(c XaiCfgMap, name string, args []any, where string) (any, any) {
	n := func() any {
		if alEqual(name, "rt_ffi_zc_sha256") {
			return 4
		} else if alEqual(name, "rt_ffi_zc_hmac_sha256") {
			return 6
		} else {
			return 12
		}
	}()
	c1 := func() any { if (xavListLen(args) < n) { return xctViol(c, alCat(where, ": missing arguments to ", name, " (fail closed)")) }; return xctRtZcFfiChk(c, args, 0, n, name, where) }()
	c2 := xctZcFfiTaintMem(c1)
	openP := xavStrEndsWithP(name, "_open")
	secRet := alAnd(openP, func() any { return (!(alTruthy(xctDeclassP(c, alGet(c, "fn"))))) })
	return c2, xctFixnumAv(secRet)
}

// Check that boxed arguments `i..n-1` of `rt_ffi_zc_*` are public values carrying no secret pointer targets or raw stack pointers.
// local
func xctRtZcFfiChk(c XaiCfgMap, args []any, i int64, n int64, name string, where string) XaiCfgMap {
	if (i >= n) {
		return c
	} else {
		v := xctArg(args, i)
		c1 := xctNeedPub(c, v, alCat("argument #", alStr(i), " passed to ", name), where)
		c2 := func() any {
			if (!(xctSo(v) == nil)) {
				return xctViol(
					c1,
					alCat(where, ": raw stack pointer argument #", alStr(i), " passed to ", name, " (fail closed)"),
				)
			} else if (alTruthy(xctReachSecretP(c1, v)) && (!(((i & 1) == 0) && alTruthy(xctZcRawbufPtrP(c1, v))))) {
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
	} else if alEqual(kind, "zc-ffi-aead") {
		return alWrap((12 - nreg))
	} else {
		return 0
	}
}

// Load `k` extra arguments from TCB `[512 + 8*i]` (`i = 0..k-1`), appending them onto `acc`: `(values c args)`.
func xcbRtLoadExtra(c XaiCfgMap, st any, i int64, k int64, where string, acc []any) (any, any) {
	if (i >= k) {
		return c, xavAppendFast(acc, nil)
	} else {
		c1, v := xcbTcPathLoad(c, st, alWrap((512 + alWrap((8 * i)))), where)
		return xcbRtLoadExtra(c1, st, alWrap((i + 1)), k, where, xavAppendFast(acc, []any{v}))
	}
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
		fname := alMapGetOr(alGet(c, "mnames"), lbl, lbl)
		afns := alGet(c, "afns")
		afn := alGet(afns, fname)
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

