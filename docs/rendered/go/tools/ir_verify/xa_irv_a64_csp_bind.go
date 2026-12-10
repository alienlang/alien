// [Alien pure view (go) | 131 fns, 0 structs | 0 effectful]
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
func alShl(a, b int64) int64 { return int64(uint64(a) << (uint(b) & 63)) }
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
func alInt(x any) int64 {
	switch v := x.(type) {
	case int64:
		return v
	case int:
		return int64(v)
	case float64:
		return int64(v)
	case string:
		var n int64
		neg := false
		i := 0
		if i < len(v) && v[i] == '-' { neg = true; i++ }
		for ; i < len(v) && v[i] >= '0' && v[i] <= '9'; i++ { n = n*10 + int64(v[i]-'0') }
		if neg { return -n }
		return n
	default:
		return 0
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

// Key of AIR position `(bid, idx)`.
// local
func xavA64CspPk(bid int64, idx int64) int64 {
	return alWrap((alWrap((alWrap((bid + 1)) * 65536)) + alWrap((idx + 1))))
}

// True when `call.clo` instruction `pi` (val-ty `vt`) takes the two-path lowering of xa-be-a64-emit-call-clo-ex: at
// most 8 arguments after the closure, at most one destination and only GPR arguments.
// local
func xavA64CspCloTwoP(pi []any, vt map[any]any) bool {
	args := func() any { if pairp(nth(2, pi)) { return alTail(nth(2, pi)) }; return nil }()
	return ((xavListLen(args) <= 8) &&
		(xavListLen(nth(0, pi)) <= 1) &&
		alTruthy(xavListFold(
			func(ok bool, a any) bool {
				return (alTruthy(ok) &&
					alTruthy(func() any {
						ty := func() any { if symbolp(a) { return alMapGetOr(vt, alStr(a), "val") }; return "val" }()
						return (!(alTruthy(member(ty, []any{"f64", "f32", "vec"}))))
					}()))
			},
			true,
			args,
		)))
}

// Expected hot path of AIR instruction `pi`: "fast" for a two-path `call.clo`, else "main".
// local
func xavA64CspHotPath(pi any, vt map[any]any) string {
	if (pairp(pi) && alEqual(nth(1, pi), "call.clo") && alTruthy(xavA64CspCloTwoP(pi, vt))) {
		return "fast"
	} else {
		return "main"
	}
}

// Total number of AIR positions (instructions and terminators) of `af`.
// local
func xavA64CspNpos(af []any) int64 {
	return xavListFold(
		func(acc int64, b any) int64 {
			return alWrap((acc + alWrap((alLen(alAt(b, 6)) + 1))))
		},
		0,
		alAt(af, 1),
	)
}

// Walk of A-CSP-0 over the imap entries `es` in order: `(values err S0 hot-map cold-map)`. The ranges are contiguous from
// the first start to `n` (hot, cold and duplicate ranges may interleave: a pass can place out-of-line code between hot
// blocks or copy a block's code elsewhere); each AIR position has one hot range on its lowering's hot path, each
// block's hot ranges come in instruction order from 0 to its terminator as one group among the hot ranges, each cold
// range has an owner with a hot range (or the prologue, `(-1 -1)`), at most one per owner, on `slow` exactly for a
// two-path `call.clo`, and any number of duplicate ranges may name a hot position (xav-a64-csp-dup-ent-err; `dg` maps
// `(bid . K)` to the next position of copy `K`). `cur` is
// `(bid . next-idx)` of the open hot block, `seen` the finished blocks; the duplicate ranges are kept in the cold map
// under xav-a64-csp-dup-key.
// local
func xavA64CspImapWalk(es []any, af []any, n int64, cur any, seen map[any]any, s0 int64, pe int64, hm map[any]any, cm map[any]any, k int64, dg map[any]any) (*string, int64, map[any]any, map[any]any) {
	if (es == nil) {
		if (!(pe == n)) {
			return "imap ranges do not reach the end of the function", s0, hm, cm
		} else if (!(k == xavA64CspNpos(af))) {
			return "imap does not hold one hot range per AIR instruction", s0, hm, cm
		} else if (pairp(cur) &&
			(!(alTail(cur) == alWrap((alLen(alAt(alAt(alAt(af, 10), alHead(cur)), 6)) + 1))))) {
			return alCat("imap block ", alStr(alHead(cur)), " ends before its terminator"), s0, hm, cm
		} else {
			return xavA64CspColdOwnersErr(af, hm, cm, s0)
		}
	} else {
		e := alHead(es)
		path := xavA64CspPath(nth(2, e))
		cold := (alEqual(path, "slow") || alEqual(path, "rt-cold"))
		dup := alEqual(path, "dup")
		pro := alEqual(path, "pro")
		err := func() any {
			if (!((nth(3, e) <= nth(4, e)) && (nth(4, e) <= n))) {
				return alCat("imap range out of order: ", alStr(e))
			} else if ((pe >= 0) && (!(nth(3, e) == pe))) {
				return alCat("imap ranges leave a gap or overlap at ", alStr(e))
			} else if alTruthy(cold) {
				return xavA64CspColdEntErr(af, e, cm)
			} else if alTruthy(dup) {
				return xavA64CspDupEntErr(af, e, dg)
			} else if alTruthy(pro) {
				if ((nth(0, e) == -1) && (nth(1, e) == -1) && (nth(3, e) < nth(4, e))) {
					return nil
				} else {
					return alCat("malformed imap prologue range: ", alStr(e))
				}
			} else {
				return xavA64CspHotEntErr(af, e, cur, seen)
			}
		}()
		if (!(err == nil)) {
			return err, s0, hm, cm
		} else if alTruthy(pro) {
			return xavA64CspImapWalk(
				alTail(es),
				af,
				n,
				cur,
				seen,
				func() any { if (s0 < 0) { return nth(3, e) }; return s0 }(),
				nth(4, e),
				hm,
				alPut(cm, alWrap((-1099511627776 - nth(3, e))), []any{nth(3, e), nth(4, e)}),
				k,
				dg,
			)
		} else if alTruthy(cold) {
			return xavA64CspImapWalk(
				alTail(es),
				af,
				n,
				cur,
				seen,
				func() any { if (s0 < 0) { return nth(3, e) }; return s0 }(),
				nth(4, e),
				hm,
				func() any {
					ck := func() any { if ((nth(0, e) == -1) && (nth(1, e) == -1)) { return alWrap((-2199023255552 - nth(3, e))) }; return xavA64CspPk(nth(0, e), nth(1, e)) }()
					return alPut(cm, ck, []any{nth(3, e), nth(4, e), nth(2, e)})
				}(),
				k,
				dg,
			)
		} else if alTruthy(dup) {
			return xavA64CspImapWalk(
				alTail(es),
				af,
				n,
				cur,
				seen,
				func() any { if (s0 < 0) { return nth(3, e) }; return s0 }(),
				nth(4, e),
				hm,
				func() any {
					dk := xavA64CspDupKey(nth(0, e), nth(1, e))
					return alPut(cm, dk, alCons([]any{nth(3, e), nth(4, e), nth(1, nth(2, e))}, alMapGetOr(cm, dk, nil)))
				}(),
				k,
				alPut(dg, alCons(nth(0, e), nth(1, nth(2, e))), alWrap((nth(1, e) + 1))),
			)
		} else {
			newb := ((cur == nil) || (!(alHead(cur) == nth(0, e))))
			return xavA64CspImapWalk(
				alTail(es),
				af,
				n,
				alCons(nth(0, e), alWrap((nth(1, e) + 1))),
				func() any { if (alTruthy(newb) && pairp(cur)) { return alPut(seen, alHead(cur), true) }; return seen }(),
				func() any { if (s0 < 0) { return nth(3, e) }; return s0 }(),
				nth(4, e),
				alPut(hm, xavA64CspPk(nth(0, e), nth(1, e)), []any{nth(3, e), nth(4, e), nth(2, e)}),
				cm,
				alWrap((k + 1)),
				dg,
			)
		}
	}
}

// Cold-map key of the duplicate ranges `((s e K) ...)` of AIR position `(bid, idx)` (negative: no cold range key).
// local
func xavA64CspDupKey(bid int64, idx int64) int64 {
	return alWrap((-1 - xavA64CspPk(bid, idx)))
}

// Diagnostic for the duplicate imap entry `e` = `(bid idx (dup K) s e)`, or nil: an AIR position on the lowering's
// `main` hot path (no two-path `call.clo`). A duplicate carries no call (xav-a64-csp-dup-call-err) and no def anchor
// (its owner path `dup` matches none), so its code only moves and computes words; the edges leaving it rename like its
// position's (xav-a64-csp-edge-ren).
// local
func xavA64CspDupEntErr(af []any, e []any, dg map[any]any) *string {
	pi := xavA64CspAirIns(af, nth(0, e), nth(1, e))
	if (pi == nil) {
		return alCat("imap names no AIR instruction: ", alStr(e))
	} else if (!(alEqual(xavA64CspHotPath(pi, alAt(af, 3)), "main"))) {
		return alCat("imap duplicate of a two-path instruction: ", alStr(e))
	} else {
		return nil
	}
}

// Diagnostic for the hot imap entry `e` under the open block `cur` and the finished blocks `seen`, or nil.
// local
func xavA64CspHotEntErr(af []any, e []any, cur any, seen map[any]any) *string {
	bid := nth(0, e)
	idx := nth(1, e)
	pi := xavA64CspAirIns(af, bid, idx)
	newb := ((cur == nil) || (!(alHead(cur) == bid)))
	if (pi == nil) {
		return alCat("imap names no AIR instruction: ", alStr(e))
	} else if (!(alEqual(xavA64CspPath(nth(2, e)), xavA64CspHotPath(pi, alAt(af, 3))))) {
		return alCat("imap hot path of ", alStr(e), " is not the lowering path of ", nth(1, pi))
	} else if (alTruthy(newb) &&
		pairp(cur) &&
		(!(alTail(cur) == alWrap((alLen(alAt(alAt(alAt(af, 10), alHead(cur)), 6)) + 1))))) {
		return alCat("imap block ", alStr(alHead(cur)), " ends before its terminator")
	} else if (alTruthy(newb) && alHas(seen, bid)) {
		return alCat("imap block ", alStr(bid), " is not contiguous")
	} else if (!(idx == func() any { if alTruthy(newb) { return 0 }; return alTail(cur) }())) {
		return alCat("imap ranges of block ", alStr(bid), " are not in AIR order at ", alStr(e))
	} else {
		return nil
	}
}

// Diagnostic for the cold imap entry `e` (cold ranges so far `cm`), or nil: a non-empty range, at most one per owner, on
// the `slow` path exactly for a two-path `call.clo`.
// local
func xavA64CspColdEntErr(af []any, e []any, cm map[any]any) *string {
	pi := xavA64CspAirIns(af, nth(0, e), nth(1, e))
	two := alAnd(
		pairp(pi),
		func() any {
			return alAnd(alEqual(nth(1, pi), "call.clo"), func() any { return xavA64CspCloTwoP(pi, alAt(af, 3)) })
		},
	)
	if (!(nth(3, e) < nth(4, e))) {
		return alCat("imap cold range is empty: ", alStr(e))
	} else if ((!((nth(0, e) == -1) && (nth(1, e) == -1))) && alHas(cm, xavA64CspPk(nth(0, e), nth(1, e)))) {
		return alCat("imap owner has two cold ranges: ", alStr(e))
	} else if (!(alEq(alEqual(xavA64CspPath(nth(2, e)), "slow"), two))) {
		return alCat("imap cold path of ", alStr(e), " does not match its lowering")
	} else {
		return nil
	}
}

// Final A-CSP-0 walk result: every cold range's owner has a hot range (or is the prologue).
// local
func xavA64CspColdOwnersErr(af []any, hm map[any]any, cm map[any]any, s0 int64) (*string, int64, map[any]any, map[any]any) {
	bad := alMapFold(func(acc any, key int64, r any) any {
		if ((!(acc == nil)) || (key < 0) || alHas(hm, key) || (key == xavA64CspPk(-1, -1))) {
			return acc
		} else {
			return alCat("imap cold range has no owner: ", alStr(r))
		}
	}, nil, cm)
	return bad, s0, hm, cm
}

// Map `label -> defining index` of `v`.
// local
func xavA64CspLblMap(v []any, i int64, n int64, m map[any]any) map[any]any {
	if (i >= n) {
		return m
	} else if alEq(alHead(alAt(v, i)), alSym("lbl")) {
		return xavA64CspLblMap(v, alWrap((i + 1)), n, alPut(m, xavI1(alAt(v, i)), i))
	} else {
		return xavA64CspLblMap(v, alWrap((i + 1)), n, m)
	}
}

// Diagnostic for a cold range `(s e)` of owner hot range `(hs he)`: its first instruction is a label targeted from the
// owner's hot range and from nowhere outside the two ranges, and it ends in `b` back into the owner's hot range (or a
// direct AIR successor block of its owner when jump-threading folded a trivial jump), or in a noreturn trap (`brk #0`),
// or (`falls-p`) falls through into a duplicate of code after its owner.
// True when v[j, e) contains only straight-line non-branching non-label ops (and calls only to noreturn traps).
// local
func xavA64CspPureTrapP(v []any, j int64, e int64) bool {
	if (j >= e) {
		return true
	} else {
		ins := alAt(v, j)
		if (alEq(alHead(ins), alSym("lbl")) ||
			alEq(alHead(ins), alSym("ret")) ||
			alEq(alHead(ins), alSym("br")) ||
			alEq(alHead(ins), alSym("blr")) ||
			alTruthy(xavA64CspBrP(ins))) {
			return nil
		} else if (alEq(alHead(ins), alSym("bl")) && (!alTruthy(xavA64TrapLblP(xavI1(ins))))) {
			return nil
		} else {
			return xavA64CspPureTrapP(v, alWrap((j + 1)), e)
		}
	}
}

// local
func xavA64CspColdShapeErr(af []any, v []any, s int64, e int64, hs int64, he int64, lm map[any]any, fallsP bool, ok int64, hm map[any]any) *string {
	l0 := alAt(v, s)
	lbl := func() any { if alEq(alHead(l0), alSym("lbl")) { return xavI1(l0) }; return nil }()
	last := alAt(v, alWrap((e - 1)))
	tgt := xavA64CspBrTgt(last)
	ti := func() any { if (tgt == nil) { return -1 }; return alMapGetOr(lm, tgt, -1) }()
	refs := xavA64CspLblRefs(v, 0, alLen(v), lbl, nil)
	if (lbl == nil) {
		return alCat("@", alStr(s), ": cold range does not begin with a label")
	} else if (!(alTruthy(xavListFold(
		func(acc bool, j any) bool {
			return (alTruthy(acc) || ((j >= hs) && (j < he)))
		},
		nil,
		refs,
	)))) {
		return alCat("@", alStr(s), ": cold range is not entered from its owner's hot range")
	} else if ((!(alEq(alHead(last), alSym("brk")) &&
			(alWrap((e - s)) <= 7) &&
			alTruthy(xavA64CspPureTrapP(v, alWrap((s + 1)), alWrap((e - 1)))))) &&
		(!(alTruthy(xavListFold(
			func(ok2 bool, j any) bool {
				return (alTruthy(ok2) && (((j >= hs) && (j < he)) || ((j >= s) && (j < e))))
			},
			true,
			refs,
		))))) {
		return alCat("@", alStr(s), ": cold range is entered from outside its owner")
	} else if alEq(alHead(last), alSym("brk")) {
		return nil
	} else if (alTruthy(member(alHead(last), []any{alSym("b"), alSym("b-far")})) && (ti >= hs) && (ti < he)) {
		return nil
	} else if (alTruthy(member(alHead(last), []any{alSym("b"), alSym("b-far")})) &&
		(ti >= 0) &&
		alTruthy(xavA64CspColdRejoinSuccP(af, v, hm, ti, ok))) {
		return nil
	} else if (alTruthy(fallsP) && (!alTruthy(xavA64CspBrP(last)))) {
		return nil
	} else {
		return alCat("@", alStr(alWrap((e - 1))), ": cold range neither rejoins its owner's hot range nor ends in a noreturn trap")
	}
}

// True when branch target index `ti` is at the start (ignoring leading labels) of a direct AIR successor block of the
// owner block encoded in `ok`.
// local
func xavA64CspColdRejoinSuccP(af []any, v []any, hm map[any]any, ti int64, ok int64) bool {
	ob := alWrap((alShr(ok, 16) - 1))
	if ((ob < 0) || (ob >= alAt(af, 6))) {
		return nil
	} else {
		return xavListFold(
			func(hit bool, e any) bool {
				if alTruthy(hit) {
					return true
				} else {
					h := alMapGetOr(hm, xavA64CspPk(alHead(e), 0), nil)
					return (pairp(h) &&
						(ti >= nth(0, h)) &&
						(ti <= nth(1, h)) &&
						alTruthy(xavA64CspNocodeP(v, nth(0, h), ti)))
				}
			},
			nil,
			alAt(alAt(af, 7), ob),
		)
	}
}

// Diagnostic for a prologue-owned cold range v[s, e) (stack-guard, fuel and shrink-wrap stub code), or nil: it holds
// no call other than a noreturn trap.
// local
func xavA64CspStubErr(v []any, s int64, e int64) *string {
	if (s >= e) {
		return nil
	} else if (alTruthy(member(alHead(alAt(v, s)), []any{alSym("bl"), alSym("blr")})) &&
		(!(alTruthy(xavA64CspNoreturnP(xavI1(alAt(v, s)))) &&
			(alWrap((s + 1)) < e) &&
			alEq(alHead(alAt(v, alWrap((s + 1)))), alSym("brk"))))) {
		return alCat("@", alStr(s), ": call in a prologue-owned cold range")
	} else {
		return xavA64CspStubErr(v, alWrap((s + 1)), e)
	}
}

// Indices of the branches of v[i, n) targeting `lbl`, on `acc`.
// local
func xavA64CspLblRefs(v []any, i int64, n int64, lbl any, acc []any) []any {
	if ((i >= n) || (lbl == nil)) {
		return acc
	} else if alEqual(xavA64CspBrTgt(alAt(v, i)), lbl) {
		return xavA64CspLblRefs(v, alWrap((i + 1)), n, lbl, alCons(i, acc))
	} else {
		return xavA64CspLblRefs(v, alWrap((i + 1)), n, lbl, acc)
	}
}

// Owner vector of `n` instructions: `(vec bid idx path cold-p)` for every index of a hot, cold or duplicate range, nil in
// the prologue region and a `(pro)` range.
// local
func xavA64CspOwners(es []any, n int64) []any {
	return xavA64CspRangeVec(
		reverse(
			xavListFold(
				func(a []any, e any) []any {
					return alCons([]any{
						nth(3, e),
						nth(4, e),
						func() any {
							if alEqual(xavA64CspPath(nth(2, e)), "pro") {
								return nil
							} else {
								return []any{
									nth(0, e),
									nth(1, e),
									xavA64CspPath(nth(2, e)),
									member(xavA64CspPath(nth(2, e)), []any{"slow", "rt-cold"}),
								}
							}
						}(),
					}, a)
				},
				nil,
				es,
			),
		),
		n,
	)
}

// `k` nils on `acc`.
// local
func xavA64CspNils(k int64, acc []any) []any {
	if (k <= 0) {
		return acc
	} else {
		return xavA64CspNils(alWrap((k - 1)), alCons(nil, acc))
	}
}

// Vector of `n` entries holding `o` at every index of each `(s e o)` of the ascending disjoint ranges `rs`, nil
// elsewhere (built as one list, linear in `n`).
// local
func xavA64CspRangeVec(rs []any, n int64) []any {
	return alApply(vec, xavA64CspRangeList(reverse(rs), n, nil))
}

// Entries [0, p) of xav-a64-csp-range-vec for the descending ranges `rs`, onto `acc`.
// local
func xavA64CspRangeList(rs []any, p int64, acc []any) []any {
	if (rs == nil) {
		return xavA64CspReps(alWrap((p - 0)), nil, acc)
	} else {
		r := alHead(rs)
		s := nth(0, r)
		e := func() any { if (nth(1, r) < p) { return nth(1, r) }; return p }()
		return xavA64CspRangeList(
			alTail(rs),
			func() any { if (s < p) { return s }; return p }(),
			xavA64CspReps(
				alWrap((e - func() any { if (s < e) { return s }; return e }())),
				nth(2, r),
				xavA64CspReps(alWrap((p - e)), nil, acc),
			),
		)
	}
}

// `k` copies of `x` on `acc`.
// local
func xavA64CspReps(k int64, x any, acc []any) []any {
	if (k <= 0) {
		return acc
	} else {
		return xavA64CspReps(alWrap((k - 1)), x, alCons(x, acc))
	}
}

// A-CSP-0 imap check of entry ranges `es` against `af`: `(values err bind)` with
// `bind = (vec owners hot-map cold-map S0 H)` (S0 the body start, H the hot end).
// local
func xavA64CspImapCheck(es []any, af []any, v []any) (*string, any) {
	n := alLen(v)
	e1, s0, hm, cm0 := xavA64CspImapWalk(
	es,
	af,
	n,
	nil,
	map[any]any{},
	-1,
	-1,
	map[any]any{},
	map[any]any{},
	0,
	map[any]any{},
)
	if (!(e1 == nil)) {
		return e1, nil
	} else {
		cm := alMapFold(func(m map[any]any, k int64, r any) map[any]any {
			if ((k < 0) && (k > -2199023255552)) {
				return m
			} else {
				return alNarrow[map[any]any](alPut(m, k, r))
			}
		}, map[any]any{}, cm0)
		dm := alMapFold(func(m map[any]any, k int64, r any) map[any]any {
			if ((k < 0) && (k > -1099511627776)) {
				return alNarrow[map[any]any](alPut(m, alWrap((-1 - k)), r))
			} else {
				return m
			}
		}, map[any]any{}, cm0)
		pm := xavA64CspProMap(v, 0, n, nil, -1, -1)
		e5 := alMapFold(func(acc any, k int64, r any) any {
			if ((!(acc == nil)) || (k > -1099511627776) || (k <= -2199023255552)) {
				return acc
			} else {
				return xavA64CspProRngErr(v, pm, nth(0, r), nth(1, r))
			}
		}, nil, cm0)
		ds := alMapFold(func(m map[any]any, k int64, rs any) map[any]any {
			return xavListFold(
				func(m2 map[any]any, r any) map[any]any {
					return alNarrow[map[any]any](alPut(m2, nth(0, r), k))
				},
				m,
				rs,
			)
		}, map[any]any{}, dm)
		lm := xavA64CspLblMap(v, 0, n, map[any]any{})
		e3 := alMapFold(func(acc any, k int64, r any) any {
			if (!(acc == nil)) {
				return acc
			} else if ((k <= -2199023255552) || (k == xavA64CspPk(-1, -1))) {
				return xavA64CspStubErr(v, nth(0, r), nth(1, r))
			} else {
				hr := alMapGetOr(hm, k, []any{0, s0, "main"})
				return xavA64CspColdShapeErr(
					af,
					v,
					nth(0, r),
					nth(1, r),
					nth(0, hr),
					nth(1, hr),
					lm,
					xavA64CspDupFallsP(af, ds, nth(1, r), k),
					k,
					hm,
				)
			}
		}, nil, cm)
		e4 := alMapFold(func(acc any, k int64, rs any) any {
			if (acc == nil) {
				return xavListFold(
					func(a any, r any) any {
						if (!(a == nil)) {
							return a
						} else if alTruthy(xavA64CspDupCallErr(v, nth(0, r), nth(1, r))) {
							return xavA64CspDupCallErr(v, nth(0, r), nth(1, r))
						} else {
							return xavA64CspDupShapeErr(v, nth(0, r), nth(1, r), alMapGetOr(hm, k, nil))
						}
					},
					nil,
					rs,
				)
			} else {
				return acc
			}
		}, nil, dm)
		if (!(e5 == nil)) {
			return e5, nil
		} else if (!(e3 == nil)) {
			return e3, nil
		} else if (!(e4 == nil)) {
			return e4, nil
		} else if alTruthy(alMapFold(func(acc bool, k int64, r any) bool {
			return (alTruthy(acc) || (alEqual(xavA64CspPath(nth(2, r)), "fast") && (!(alHas(cm, k)))))
		}, nil, hm)) {
			return "imap: a two-path call.clo has no slow cold range", nil
		} else {
			return nil, []any{xavA64CspOwners(es, n), hm, cm, s0, n, dm}
		}
	}
}

// Diagnostic for a `(pro)` range v[s, e), or nil: code of no AIR owner (the frame push of a shrink-wrapped path into
// the body, glue a pass placed in a shrink-wrapped prefix) holding no call. It binds no def anchor and renames on no
// edge (its values are fresh words), while every token rule (stores, clobbers, frame words) still checks it.
// local
func xavA64CspProRngErr(v []any, pm []any, s int64, e int64) *string {
	if alTruthy(xavA64CspProRngOkP(v, s, e)) {
		return nil
	} else {
		return alCat("@", alStr(s), ": imap prologue range holds a call")
	}
}

// True when v[j, e) holds no call.
// local
func xavA64CspProRngOkP(v []any, j int64, e int64) bool {
	if (j >= e) {
		return true
	} else if alTruthy(member(alHead(alAt(v, j)), []any{alSym("bl"), alSym("blr")})) {
		return nil
	} else {
		return xavA64CspProRngOkP(v, alWrap((j + 1)), e)
	}
}

// True when index `e` (the end of a cold range of owner key `ok`) starts a duplicate range (`ds`: start -> position key)
// of a later position of the owner's block or of a direct AIR successor block of the owner's block.
// local
func xavA64CspDupFallsP(af []any, ds map[any]any, e int64, ok int64) bool {
	dk := alMapGetOr(ds, e, -1)
	if (dk < 0) {
		return nil
	} else {
		ob := alWrap((alShr(ok, 16) - 1))
		db := alWrap((alShr(dk, 16) - 1))
		return (((db == ob) && ((dk & 65535) > (ok & 65535))) ||
			((ob >= 0) && (ob < alAt(af, 6)) && pairp(xavA64CspAlist(db, alAt(alAt(af, 7), ob)))))
	}
}

// Diagnostic for the duplicate range v[s, e) of a position with hot range `h` = `(hs he path)`, or nil: its
// instructions but labels, branches and register moves have, in order, the opcodes of the first ones of the hot range
// (a copy of the start of the position's code: registers may be renamed and moved, branches retargeted, inverted or
// added), and a duplicate holding a branch copies some computation (its edges are its position's).
// local
func xavA64CspDupShapeErr(v []any, s int64, e int64, h any) *string {
	d := reverse(xavA64CspOpsOf(v, s, e, nil))
	m := func() any { if pairp(h) { return reverse(xavA64CspOpsOf(v, nth(0, h), nth(1, h), nil)) }; return nil }()
	if (pairp(h) &&
		alTruthy(xavA64CspPrefixP(d, m)) &&
		(pairp(d) || (!(alTruthy(xavA64CspHasBrP(v, s, e)))))) {
		return nil
	} else {
		return alCat("@", alStr(s), ": duplicate range is no copy of its instruction's hot range")
	}
}

// True when list `a` is a prefix of list `b` (`equal` elements).
// local
func xavA64CspPrefixP(a []any, b []any) bool {
	if (a == nil) {
		return true
	} else if (b == nil) {
		return nil
	} else if alEqual(alHead(a), alHead(b)) {
		return xavA64CspPrefixP(alTail(a), alTail(b))
	} else {
		return nil
	}
}

// True when v[s, e) holds a branch.
// local
func xavA64CspHasBrP(v []any, s int64, e int64) bool {
	if (s >= e) {
		return nil
	} else if alTruthy(xavA64CspBrP(alAt(v, s))) {
		return true
	} else {
		return xavA64CspHasBrP(v, alWrap((s + 1)), e)
	}
}

// Opcodes of v[s, e) but labels, branches and register moves, in order (reversed on `acc`).
// local
func xavA64CspOpsOf(v []any, s int64, e int64, acc []any) []any {
	if (s >= e) {
		return acc
	} else if (alTruthy(member(alHead(alAt(v, s)), []any{alSym("lbl"), alSym("mov-rr"), alSym("fmov-dd")})) ||
		alTruthy(xavA64CspBrP(alAt(v, s)))) {
		return xavA64CspOpsOf(v, alWrap((s + 1)), e, acc)
	} else {
		return xavA64CspOpsOf(v, alWrap((s + 1)), e, alCons(alHead(alAt(v, s)), acc))
	}
}

// Diagnostic for a call in the duplicate range v[s, e), or nil (a copy of a call would break the call bijection).
// local
func xavA64CspDupCallErr(v []any, s int64, e int64) *string {
	if (s >= e) {
		return nil
	} else if alTruthy(member(alHead(alAt(v, s)), []any{alSym("bl"), alSym("blr")})) {
		return alCat("@", alStr(s), ": call in a duplicate range")
	} else {
		return xavA64CspDupCallErr(v, alWrap((s + 1)), e)
	}
}

// Index after the stage-slot scrub that follows `bl rt_b_error` at `k - 1`: `movz x16, #7`, X stores of x16 to frame
// words (single, pair, or the far-offset `sub x17, x29, #k` address and its store).
// local
func xavA64CspScrubEnd(v []any, k int64, n int64) int64 {
	if (k >= n) {
		return k
	} else {
		ins := alAt(v, k)
		if alEqual(ins, []any{alSym("movz"), 16, 7, 0}) {
			return xavA64CspScrubEnd(v, alWrap((k + 1)), n)
		} else if (alTruthy(member(alHead(ins), []any{alSym("stur-x"), alSym("str-x")})) &&
			alEqual(xavI1(ins), 16) &&
			alEqual(xavI2(ins), 29)) {
			return xavA64CspScrubEnd(v, alWrap((k + 1)), n)
		} else if (alEq(alHead(ins), alSym("stp-off")) &&
			alEqual(xavI1(ins), 16) &&
			alEqual(xavI2(ins), 16) &&
			alEqual(xavI3(ins), 29)) {
			return xavA64CspScrubEnd(v, alWrap((k + 1)), n)
		} else if (alTruthy(member(alHead(ins), []any{alSym("sub-i"), alSym("sub-i12")})) &&
			alEqual(xavI1(ins), 17) &&
			alEqual(xavI2(ins), 29) &&
			(alWrap((k + 1)) < n) &&
			alTruthy(func() any {
				nx := alAt(v, alWrap((k + 1)))
				return alAnd(
					member(alHead(nx), []any{alSym("stur-x"), alSym("str-x")}),
					func() any {
						return (alEqual(xavI1(nx), 16) && alEqual(xavI2(nx), 17))
					},
				)
			}())) {
			return xavA64CspScrubEnd(v, alWrap((k + 2)), n)
		} else {
			return k
		}
	}
}

// True when the instructions after a `bl rt_b_error` at `k - 1` are the stage scrub and the exact forwarding epilogue
// of xa-be-a64-emit-mv-fwd-epilogue: `ldr x16, [x28, #224]`, `cmp x16, x29`, `b.ne L`, the marker forward
// `ldr x16, [x29]` / `str x16, [x28, #224]`, `L:` and straight-line code to `ret` (no call, trap, branch or label).
// local
func xavA64CspFwdP(v []any, k int64, n int64) bool {
	j := xavA64CspScrubEnd(v, k, n)
	return ((alWrap((j + 5)) < n) &&
		alEqual(alAt(v, j), []any{alSym("ldr-x"), 16, 28, 224}) &&
		alEqual(alAt(v, alWrap((j + 1))), []any{alSym("cmp-r"), 16, 29}) &&
		alEq(alHead(alAt(v, alWrap((j + 2)))), alSym("bcond")) &&
		alEqual(xavI1(alAt(v, alWrap((j + 2)))), "ne") &&
		alEqual(alAt(v, alWrap((j + 3))), []any{alSym("ldr-x"), 16, 29, 0}) &&
		alEqual(alAt(v, alWrap((j + 4))), []any{alSym("str-x"), 16, 28, 224}) &&
		alEqual(alAt(v, alWrap((j + 5))), []any{alSym("lbl"), xavI2(alAt(v, alWrap((j + 2))))}) &&
		alTruthy(xavA64CspRetAheadP(v, alWrap((j + 6)), n)))
}

// True when v[i, ...) reaches `ret` through straight-line code with no call, trap, branch or label.
// local
func xavA64CspRetAheadP(v []any, i int64, n int64) bool {
	if (i >= n) {
		return nil
	} else if alEq(alHead(alAt(v, i)), alSym("ret")) {
		return true
	} else if alTruthy(xavA64CspCutP(alAt(v, i))) {
		return nil
	} else {
		return xavA64CspRetAheadP(v, alWrap((i + 1)), n)
	}
}

// Expected `(origin-text . sp)` of the call at `k`, re-derived from its machine shape.
func xavA64CspOrigin(v []any, k int64, n int64) any {
	ins := alAt(v, k)
	tgt := xavI1(ins)
	if alEq(alHead(ins), alSym("blr")) {
		return alCons("(icall)", 1)
	} else if (alTruthy(xavA64CspNoreturnP(tgt)) &&
		(alWrap((k + 1)) < n) &&
		alEq(alHead(alAt(v, alWrap((k + 1)))), alSym("brk"))) {
		return alCons("(rt trap)", 0)
	} else if (alEqual(tgt, "rt_b_error") && alTruthy(xavA64CspFwdP(v, alWrap((k + 1)), n))) {
		return alCons("(rt trap-user)", 0)
	} else if alEqual(tgt, "rt_alloc") {
		return alCons("(rt alloc)", 1)
	} else if stringp(tgt) {
		return alCons(alCat("(call \"", tgt, "\")"), 1)
	} else {
		return alCons("(icall)", 1)
	}
}

// Canonical text of a parsed origin form.
// local
func xavA64CspOriginText(o any) string {
	h := xavA64CspHead(o)
	if (alEqual(h, "call") && (xavListLen(o) == 2) && stringp(nth(1, o))) {
		return alCat("(call \"", nth(1, o), "\")")
	} else if (alEqual(h, "rt") && (xavListLen(o) == 2)) {
		return alCat("(rt ", xavA64CspAtom(nth(1, o)), ")")
	} else if (alEqual(h, "icall") && (xavListLen(o) == 1)) {
		return "(icall)"
	} else {
		return alCat("?", alStr(o))
	}
}

// Map `idx -> record` of call records, or a diagnostic for a duplicate index.
// local
func xavA64CspCallsMap(recs any, m map[any]any) any {
	if (recs == nil) {
		return m
	} else if alHas(m, nth(0, alHead(recs))) {
		return alCat("duplicate call record at ", alStr(nth(0, alHead(recs))))
	} else {
		return xavA64CspCallsMap(alTail(recs), alPut(m, nth(0, alHead(recs)), alHead(recs)))
	}
}

// Diagnostic for the machine call `m` at `j` claimed as path `path` of AIR call `pi`, or nil: `call` / `call.u` is a
// `bl` to the callee's entry label, `call.rt` a `bl` to its runtime routine, `call.clo` `bl rt_call_clo` on its slow
// path and a `blr` or `bl rt_call_clo` on its hot path, `call.ext*` any `bl` / `blr`.
// local
func xavA64CspAirTgtErr(prep []any, pi []any, m []any, path string, j int64) *string {
	op := nth(1, pi)
	c := xavA64CspCallee(nth(2, pi))
	lbl := alMapGetOr(alAt(prep, 5), c, nil)
	ok := func() any {
		if alTruthy(member(op, []any{"call", "call.u"})) {
			return (alEq(alHead(m), alSym("bl")) &&
				stringp(xavI1(m)) &&
				((lbl == nil) || alEqual(xavI1(m), lbl)) &&
				(!(alTruthy(xavStrStartsWithP(xavI1(m), "rt_")))))
		} else if alEqual(op, "call.rt") {
			return (alEq(alHead(m), alSym("bl")) && alEqual(xavI1(m), c))
		} else if alEqual(op, "call.clo") {
			if alEqual(path, "slow") {
				return (alEq(alHead(m), alSym("bl")) && alEqual(xavI1(m), "rt_call_clo"))
			} else {
				return (alEq(alHead(m), alSym("blr")) ||
					(alEq(alHead(m), alSym("bl")) && alEqual(xavI1(m), "rt_call_clo")))
			}
		} else if alTruthy(member(op, []any{"call.ext", "call.ext.raw"})) {
			return true
		} else {
			return nil
		}
	}()
	if alTruthy(ok) {
		return nil
	} else {
		return alCat("@", alStr(j), ": ", alStr(alHead(m)), " ", alStr(xavI1(m)), " is not the ", path, " call of AIR ", op, " ", c)
	}
}

// Diagnostic for an `(air BLK IDX PATH)` record `rec` of the call at `j` (owner vector `ov`), or nil.
// local
func xavA64CspAirRecErr(prep []any, af any, v []any, j int64, rec []any, ov []any) *string {
	o := nth(1, rec)
	okShape := alAnd(
		(xavListLen(o) == 4),
		func() any {
			return alAnd(
				fixnump(nth(1, o)),
				func() any {
					return alAnd(fixnump(nth(2, o)), func() any { return (!(alEqual(xavA64CspPath(nth(3, o)), ""))) })
				},
			)
		},
	)
	path := func() any { if alTruthy(okShape) { return xavA64CspPath(nth(3, o)) }; return "" }()
	pi := func() any { if (alTruthy(okShape) && vecp(af)) { return xavA64CspAirIns(af, nth(1, o), nth(2, o)) }; return nil }()
	ow := alAt(ov, j)
	if (!vecp(af)) {
		return alCat("@", alStr(j), ": (air ...) call origin in a dump without AIR-L")
	} else if (!alTruthy(okShape)) {
		return alCat("@", alStr(j), ": malformed (air BLK IDX PATH) origin")
	} else if (pi == nil) {
		return alCat("@", alStr(j), ": call origin names no AIR instruction")
	} else if (!(alTruthy(xavA64CspCallOpP(nth(1, pi))))) {
		return alCat("@", alStr(j), ": call origin names AIR ", nth(1, pi), ", which is no call")
	} else if ((!(alEq(ow, alSym("any")))) &&
		(!(vecp(ow) &&
			(alAt(ow, 0) == nth(1, o)) &&
			(alAt(ow, 1) == nth(2, o)) &&
			alEqual(alAt(ow, 2), path)))) {
		return alCat("@", alStr(j), ": call lies outside the ", path, " range of its AIR call")
	} else if (!(xavA64CspAirTgtErr(prep, pi, alAt(v, j), path, j) == nil)) {
		return xavA64CspAirTgtErr(prep, pi, alAt(v, j), path, j)
	} else if (!(nth(2, rec) == xavA64CspAirSp(prep, pi))) {
		return alCat("@", alStr(j), ": recorded safepoint bit ", alStr(nth(2, rec)), " differs from the recomputed ", alStr(xavA64CspAirSp(prep, pi)))
	} else {
		return nil
	}
}

// True when `v[j+1, min(j+8, n))` holds `(bl "rt_tail_guard_chk")` (the slow path of a guarded `tailcall.clo`).
// local
func xavA64CspTailGuardChkP(v []any, j int64, n int64, k int64) bool {
	if ((j >= n) || (k <= 0)) {
		return nil
	} else if (alEq(alHead(alAt(v, j)), alSym("bl")) && alEqual(xavI1(alAt(v, j)), "rt_tail_guard_chk")) {
		return true
	} else {
		return xavA64CspTailGuardChkP(v, alWrap((j + 1)), n, alWrap((k - 1)))
	}
}

// Diagnostic for a backend-origin record `rec` of the call at `j`, or nil: its origin and safepoint bit are the ones
// its machine shape re-derives; with AIR-L, `(rt trap-user)` belongs to the hot range of a `trap user` terminator and
// the machine call of an AIR call may not carry a backend origin.
// local
func xavA64CspRtRecErr(prep []any, af any, v []any, j int64, n int64, rec []any, ov []any) *string {
	exp := xavA64CspOrigin(v, j, n)
	txt := xavA64CspOriginText(nth(1, rec))
	ow := func() any { if vecp(af) { return alAt(ov, j) }; return nil }()
	pi := func() any { if vecp(ow) { return xavA64CspAirIns(af, alAt(ow, 0), alAt(ow, 1)) }; return nil }()
	op := func() any { if pairp(pi) { return nth(1, pi) }; return "" }()
	if (!(alEqual(txt, alHead(exp)))) {
		return alCat("@", alStr(j), ": call origin ", txt, " does not match its machine shape ", alHead(exp))
	} else if (!(nth(2, rec) == alTail(exp))) {
		return alCat("@", alStr(j), ": recorded safepoint bit ", alStr(nth(2, rec)), " differs from the recomputed ", alStr(alTail(exp)))
	} else if (!vecp(af)) {
		return nil
	} else if (alEqual(txt, "(rt trap-user)") &&
		vecp(ow) &&
		(!(alEqual(op, "trap") &&
			alEqual(xavA64CspCallee(nth(2, pi)), "user") &&
			(!(alTruthy(alAt(ow, 3))))))) {
		return alCat("@", alStr(j), ": (rt trap-user) call outside the hot range of a trap user terminator")
	} else if (pairp(pi) &&
		alTruthy(xavA64CspCallOpP(op)) &&
		(xavA64CspAirTgtErr(prep, pi, alAt(v, j), alAt(ow, 2), j) == nil) &&
		(!(alEqual(txt, "(call \"rt_call_clo\")") &&
			alTruthy(xavA64CspTailGuardChkP(v, alWrap((j + 1)), n, 8))))) {
		return alCat("@", alStr(j), ": the machine call of AIR ", op, " carries the backend origin ", txt)
	} else if (alTruthy(xavStrStartsWithP(txt, "(call ")) &&
		(!(alTruthy(xavStrStartsWithP(txt, "(call \"rt_")))) &&
		vecp(ow)) {
		return alCat("@", alStr(j), ": direct call ", txt, " has no AIR origin")
	} else {
		return nil
	}
}

// A-CSP-1 over v[i, n): every `bl`/`blr` has its record (AIR or backend origin checked) and no record names any other
// instruction; returns `(values err bound)` with `bound` mapping an AIR position key to its `(j . path)` calls.
// local
func xavA64CspCallsLoop(prep []any, af any, v []any, i int64, n int64, cm map[any]any, ov []any, k int64, bound map[any]any) (*string, map[any]any) {
	if (i >= n) {
		return func() any { if (k == alLen(cm)) { return nil }; return "call record names an instruction that is no bl or blr" }(), bound
	} else {
		op := alHead(alAt(v, i))
		if (!(alEq(op, alSym("bl")) || alEq(op, alSym("blr")))) {
			return xavA64CspCallsLoop(prep, af, v, alWrap((i + 1)), n, cm, ov, k, bound)
		} else {
			rec := alMapGetOr(cm, i, nil)
			airP := (pairp(rec) && alEqual(xavA64CspHead(nth(1, rec)), "air"))
			err := func() any {
				if (rec == nil) {
					return alCat("@", alStr(i), ": ", alStr(op), " has no call record (expected ", alHead(xavA64CspOrigin(v, i, n)), ")")
				} else if alTruthy(airP) {
					return xavA64CspAirRecErr(prep, af, v, i, rec, ov)
				} else {
					return xavA64CspRtRecErr(prep, af, v, i, n, rec, ov)
				}
			}()
			key := func() any { if alTruthy(airP) { return xavA64CspPk(nth(1, nth(1, rec)), nth(2, nth(1, rec))) }; return 0 }()
			path := func() any { if alTruthy(airP) { return xavA64CspPath(nth(3, nth(1, rec))) }; return "" }()
			prev := alMapGetOr(bound, key, nil)
			if (!(err == nil)) {
				return err, bound
			} else if (alTruthy(airP) && pairp(xavA64CspAlistV(path, prev))) {
				return alCat("@", alStr(i), ": second ", path, " call record of one AIR call"), bound
			} else {
				return xavA64CspCallsLoop(
					prep,
					af,
					v,
					alWrap((i + 1)),
					n,
					cm,
					ov,
					alWrap((k + 1)),
					func() any { if alTruthy(airP) { return alPut(bound, key, alCons(alCons(i, path), prev)) }; return bound }(),
				)
			}
		}
	}
}

// Entry of `(j . path)` list `xs` whose path is `p`, or nil.
// local
func xavA64CspAlistV(p string, xs any) any {
	if (xs == nil) {
		return nil
	} else if alEqual(alTail(alHead(xs)), p) {
		return alHead(xs)
	} else {
		return xavA64CspAlistV(p, alTail(xs))
	}
}

// End of block `bi`'s terminator hot range (its last position `ni`), or `dflt`.
// local
func xavA64CspBlkEnd(hm map[any]any, bi int64, ni int64, dflt int64) int64 {
	h := alMapGetOr(hm, xavA64CspPk(bi, ni), nil)
	if pairp(h) {
		return nth(1, h)
	} else {
		return dflt
	}
}

// True when the hot range `(s e)` holds a sibling tail call (`b` / `b-far` to a function label).
// local
func xavA64CspTailInP(v []any, s int64, e int64) bool {
	if (s >= e) {
		return nil
	} else if (alTruthy(member(alHead(alAt(v, s)), []any{alSym("b"), alSym("b-far")})) &&
		stringp(xavI1(alAt(v, s))) &&
		(!(alTruthy(xavStrStartsWithP(xavI1(alAt(v, s)), ".L"))))) {
		return true
	} else {
		return xavA64CspTailInP(v, alWrap((s + 1)), e)
	}
}

// Bijection rest of A-CSP-1: every eligible AIR call with a non-empty hot range has its machine call on every path its
// lowering requires (a sibling tail call excused), from block `bi`.
// local
func xavA64CspMissingCalls(prep []any, af []any, v []any, hm map[any]any, cmCold map[any]any, bound map[any]any, bi int64) *string {
	if (bi >= alAt(af, 6)) {
		return nil
	} else {
		b := alAt(alAt(af, 10), bi)
		err := xavA64CspMissingBlk(prep, af, v, hm, cmCold, bound, bi, alAt(b, 6), 0)
		if (!(err == nil)) {
			return err
		} else {
			return xavA64CspMissingCalls(prep, af, v, hm, cmCold, bound, alWrap((bi + 1)))
		}
	}
}

// xav-a64-csp-missing-calls over the instructions iv[i, ...) of block `bi`.
// local
func xavA64CspMissingBlk(prep []any, af []any, v []any, hm map[any]any, cmCold map[any]any, bound map[any]any, bi int64, iv []any, i int64) *string {
	if (i >= alLen(iv)) {
		return nil
	} else {
		pi := alAt(iv, i)
		key := xavA64CspPk(bi, i)
		hr := alMapGetOr(hm, key, nil)
		bs := alMapGetOr(bound, key, nil)
		hp := xavA64CspHotPath(pi, alAt(af, 3))
		miss := func() any {
			if (!(alTruthy(xavA64CspEligibleP(prep, af, bi, i)))) {
				return nil
			} else if ((hr == nil) || (nth(0, hr) >= nth(1, hr))) {
				return nil
			} else if ((xavA64CspAlistV(hp, bs) == nil) &&
				(!(alTruthy(xavA64CspTailInP(v, nth(0, hr), xavA64CspBlkEnd(hm, bi, alLen(iv), nth(1, hr))))))) {
				return hp
			} else if (alEqual(hp, "fast") && (xavA64CspAlistV("slow", bs) == nil)) {
				return "slow"
			} else {
				return nil
			}
		}()
		if (miss == nil) {
			return xavA64CspMissingBlk(prep, af, v, hm, cmCold, bound, bi, iv, alWrap((i + 1)))
		} else {
			return alCat("AIR ", nth(1, pi), " at (", alStr(bi), " ", alStr(i), ") has no ", miss, " call record")
		}
	}
}

// True when `x` is a proven tag-000 word (`tag0`, `(f0 . ns)`, fixnum constant with low 3 bits clear, `csel` of two
// tag-000 words, or a value token whose names all map to `tag0` in `gcs`).
// local
func xavA64CspTag0P(x any, gcs map[any]any) bool {
	if alEq(x, alSym("tag0")) {
		return true
	} else if (!pairp(x)) {
		return nil
	} else if alEq(alHead(x), alSym("f0")) {
		return true
	} else if alEq(alHead(x), alSym("k")) {
		return ((alTail(x) & 7) == 0)
	} else if alEq(alHead(x), alSym("csel")) {
		return (alTruthy(xavA64CspTag0P(nth(1, x), gcs)) && alTruthy(xavA64CspTag0P(nth(2, x), gcs)))
	} else if alTruthy(member(alHead(x), []any{alSym("v"), alSym("w")})) {
		return (pairp(xavA64CspTnames(x)) &&
			alTruthy(xavListFold(
				func(acc bool, nm any) bool {
					return (alTruthy(acc) && alEq(alMapGetOr(gcs, nm, nil), alSym("tag0")))
				},
				true,
				xavA64CspTnames(x),
			)))
	} else {
		return nil
	}
}

// Step pure tag-000-preserving bitwise/multiply-add ops (`orr-r`, `eor-r`, `and-r`, `madd`, `msub`, `neg-r`, `lslv`)
// into `tag0` when operands mathematically guarantee low 3 bits == 000 and none holds a pointer-bearing token, else nil.
// local
func xavA64CspStepTag0(st []any, ins []any, d any, vt any, gcs map[any]any) any {
	op := alHead(ins)
	a := xavA64CspGtok(st, xavI2(ins), nil)
	b := func() any { if alEq(op, alSym("neg-r")) { return alCons(alSym("k"), 0) }; return xavA64CspGtok(st, xavI3(ins), nil) }()
	if (alTruthy(xavA64CspFrameTokP(a)) ||
		alTruthy(xavA64CspFrameTokP(b)) ||
		alTruthy(xavA64CspTcTokP(a)) ||
		alTruthy(xavA64CspTcTokP(b)) ||
		alTruthy(xavA64CspPtrSrcP(a, vt, gcs)) ||
		alTruthy(xavA64CspPtrSrcP(b, vt, gcs))) {
		return nil
	} else if alTruthy(member(op, []any{alSym("orr-r"), alSym("eor-r")})) {
		if (alTruthy(xavA64CspTag0P(a, gcs)) && alTruthy(xavA64CspTag0P(b, gcs))) {
			return xavA64CspGset(st, d, alSym("tag0"))
		} else {
			return nil
		}
	} else if alEq(op, alSym("and-r")) {
		if (alTruthy(xavA64CspTag0P(a, gcs)) || alTruthy(xavA64CspTag0P(b, gcs))) {
			return xavA64CspGset(st, d, alSym("tag0"))
		} else {
			return nil
		}
	} else if alTruthy(member(op, []any{alSym("neg-r"), alSym("lslv")})) {
		if alTruthy(xavA64CspTag0P(a, gcs)) {
			return xavA64CspGset(st, d, alSym("tag0"))
		} else {
			return nil
		}
	} else if alTruthy(member(op, []any{alSym("madd"), alSym("msub")})) {
		c := xavA64CspGtok(st, xavI4(ins), nil)
		if ((!alTruthy(xavA64CspFrameTokP(c))) &&
			(!alTruthy(xavA64CspTcTokP(c))) &&
			(!(alTruthy(xavA64CspPtrSrcP(c, vt, gcs)))) &&
			alTruthy(xavA64CspTag0P(c, gcs)) &&
			(alTruthy(xavA64CspTag0P(a, gcs)) || alTruthy(xavA64CspTag0P(b, gcs)))) {
			return xavA64CspGset(st, d, alSym("tag0"))
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Propagate edge-renamed SSA names from `dst` back to `src` when predecessor block `p` ends with `(mov-rr dst src)`
// (right before fallthrough or branch): both registers hold the exact same machine word on exit from `p`.
// local
func xavA64CspEdgeMovSync(st []any, v []any, cfg []any, p int64) []any {
	ps := alAt(alAt(cfg, 0), p)
	pe := alAt(alAt(cfg, 1), p)
	k := func() any { if ((pe > ps) && alTruthy(xavA64CspBrP(alAt(v, alWrap((pe - 1)))))) { return alWrap((pe - 2)) }; return alWrap((pe - 1)) }()
	ins := func() any { if (k >= ps) { return alAt(v, k) }; return nil }()
	if (pairp(ins) &&
		alEq(alHead(ins), alSym("mov-rr")) &&
		alTruthy(fixnump(xavI1(ins))) &&
		alTruthy(fixnump(xavI2(ins)))) {
		dst := xavI1(ins)
		src := xavI2(ins)
		if ((dst >= 0) && (dst < 31) && (src >= 0) && (src < 31) && (!(dst == src))) {
			dt := alAt(st, dst)
			srct := alAt(st, src)
			if (pairp(xavA64CspTnames(dt)) &&
				(!(alTruthy(xavA64CspFrameTokP(srct)) || alEq(srct, alSym("clob")) || alEq(srct, alSym("stale"))))) {
				return alNarrow[[]any](alPut(st, src, xavListFold(
					func(t1 any, nm any) any {
						return xavA64CspTokAdd(t1, nm)
					},
					srct,
					xavA64CspTnames(dt),
				)))
			} else {
				return st
			}
		} else {
			return st
		}
	} else {
		return st
	}
}

// Refine GPR `r` in `st` to a proven tag-000 word: named tokens upgrade losslessly to `(f0 . ns)` across every GPR
// holding the exact same token, unnamed non-frame non-clob/stale tokens become `tag0`.
// local
func xavA64CspRefineTag0(st []any, r int64, gcs map[any]any) []any {
	if ((r < 0) || (r >= 31)) {
		return st
	} else {
		cur := alAt(st, r)
		if (alTruthy(xavA64CspFrameTokP(cur)) || alEq(cur, alSym("clob")) || alEq(cur, alSym("stale"))) {
			return st
		} else if pairp(xavA64CspTnames(cur)) {
			nw := alCons(alSym("f0"), alTail(cur))
			return xavA64CspStMapRegs(
				st,
				0,
				func(x any) any {
					if alEqual(x, cur) {
						return nw
					} else {
						return x
					}
				},
			)
		} else if alTruthy(xavA64CspTag0P(cur, gcs)) {
			return st
		} else {
			return alNarrow[[]any](alPut(st, r, alSym("tag0")))
		}
	}
}

// True when none of the SSA names in `cur` are live-in to AIR block `bid` (checked via `ax` slot 10 `li` and slot 3 `eqv`).
// local
func xavA64CspTokDeadAtP(cur any, ax []any, bid int64) bool {
	li := alAt(ax, 10)
	eqv := alAt(ax, 3)
	ns := xavA64CspTnames(cur)
	if (ns == nil) {
		return true
	} else if ((li == nil) || (bid < 0) || (bid >= alLen(li))) {
		return nil
	} else {
		lv := alAt(li, bid)
		return (!(alTruthy(alMapFold(func(hit bool, nm string, _v any) bool {
			return (alTruthy(hit) || (!(member(xavA64CspRoot(eqv, nm, 16), ns) == nil)))
		}, nil, lv))))
	}
}

// Add in-block post-call availability watches for block `bid` instructions `iv[p, ni)` after call at `(j, idx)`:
// for every operand whose canonical root `rt` is in `want`, watch `rt` at `xav-a64-csp-use-point`.
// local
func xavA64CspBlkWatches(iv []any, p int64, ni int64, hm map[any]any, bid int64, idx int64, j int64, al map[any]any, want map[any]any, m map[any]any) map[any]any {
	if (p >= ni) {
		return m
	} else {
		hr := alMapGetOr(hm, xavA64CspPk(bid, p), nil)
		wp := func() any { if pairp(hr) { return xavA64CspUsePoint(hm, bid, p, idx, j, nth(0, hr)) }; return -1 }()
		m1 := func() any {
			if (pairp(hr) && (wp > j)) {
				return xavListFold(
					func(m2 map[any]any, nm any) map[any]any {
						rt := xavA64CspRoot(al, nm, 16)
						if alHas(want, rt) {
							return alNarrow[map[any]any](alPut(m2, wp, alCons([]any{alSym("avail"), rt}, alMapGetOr(m2, wp, nil))))
						} else {
							return m2
						}
					},
					m,
					xavA64CspUses(alAt(iv, p), nil),
				)
			} else {
				return m
			}
		}()
		return xavA64CspBlkWatches(iv, alWrap((p + 1)), ni, hm, bid, idx, j, al, want, m1)
	}
}

// Slot of a parameter location name: register `0..63` via xav-a64-csp-loc-slot, or GC frame slot `"g-OFF"` (`OFF >= 16`,
// 8-byte aligned) returning `-OFF`, else `-1`.
// local
func xavA64CspParamLocSlot(s string) int64 {
	r := xavA64CspLocSlot(s)
	if (r >= 0) {
		return r
	} else if ((alLen(s) >= 4) && alEqual(alSub(s, 0, 2), "g-")) {
		ds := alSub(s, 2, alLen(s))
		if alTruthy(xavA64CspDigitsP(ds, 0)) {
			off := alInt(ds)
			if ((off >= 16) && ((off & 7) == 0)) {
				return alWrap((0 - off))
			} else {
				return -1
			}
		} else {
			return -1
		}
	} else {
		return -1
	}
}

// True when `ins` is a closure-env capture load `(ldur-x 16 base off)` from the entry closure pointer `(e . 9)` at a
// valid GC-traced closure-env slot offset (`off >= 36` and `(off - 36) % 8 == 0`).
// local
func xavA64CspCloEnvLoadP(st []any, ins []any) bool {
	return (alEq(alHead(ins), alSym("ldur-x")) &&
		alEqual(xavI1(ins), 16) &&
		alTruthy(fixnump(xavI2(ins))) &&
		alTruthy(fixnump(xavI3(ins))) &&
		(xavI3(ins) >= 36) &&
		((alWrap((xavI3(ins) - 36)) & 7) == 0) &&
		alEqual(xavA64CspGtok(st, xavI2(ins), nil), alCons(alSym("e"), 9)))
}

// True when runtime helper `sym` is in the exact allowlist of routines whose declared return type in `src/xa_air_rt*.aln`
// is `(val)` in `x0` (excludes raw `i64`/`f64`/`ptr`/`void` helpers such as `rt_b_i64_bit_raw`, `rt_b_f64_vec_sum_u`,
// `rt_b_f64_vec_dot_u`, `rt_b_error`, and `rt_alloc`).
// local
func xavA64CspRtValRetP(sym any) bool {
	return (stringp(sym) &&
		(!(member(
			sym,
			[]any{
				"rt_add2",
				"rt_alloc_clo",
				"rt_b_add",
				"rt_b_append",
				"rt_b_append_file",
				"rt_b_apply",
				"rt_b_assoc",
				"rt_b_at",
				"rt_b_bits_to_f64",
				"rt_b_bytes_aes128_ecb_block",
				"rt_b_bytes_aes128_gcm_open",
				"rt_b_bytes_aes128_gcm_seal",
				"rt_b_bytes_aes256_gcm_open",
				"rt_b_bytes_aes256_gcm_seal",
				"rt_b_bytes_ascii_downcase",
				"rt_b_bytes_ascii_upcase",
				"rt_b_bytes_byte",
				"rt_b_bytes_chacha20_poly1305_open",
				"rt_b_bytes_chacha20_poly1305_seal",
				"rt_b_bytes_concat",
				"rt_b_bytes_crc32c",
				"rt_b_bytes_f32_at",
				"rt_b_bytes_f64_at",
				"rt_b_bytes_f64be_at",
				"rt_b_bytes_find_byte",
				"rt_b_bytes_find_byte_in",
				"rt_b_bytes_find_json_special",
				"rt_b_bytes_find_non_ascii",
				"rt_b_bytes_from_tvec",
				"rt_b_bytes_i64_at",
				"rt_b_bytes_keccak_absorb",
				"rt_b_bytes_keccak_f1600",
				"rt_b_bytes_keccak_f1600_4x",
				"rt_b_bytes_keccak_sponge",
				"rt_b_bytes_keccak_xof4x",
				"rt_b_bytes_patch_u32",
				"rt_b_bytes_scan_atom",
				"rt_b_bytes_sha384",
				"rt_b_bytes_sha512",
				"rt_b_bytes_skip_json_ws",
				"rt_b_bytes_skip_ws",
				"rt_b_bytes_to_f32_vec",
				"rt_b_bytes_to_f64_vec",
				"rt_b_bytes_to_i32_vec",
				"rt_b_bytes_to_i64_vec",
				"rt_b_bytes_u16_at",
				"rt_b_bytes_u16be_at",
				"rt_b_bytes_u32",
				"rt_b_bytes_u32_at",
				"rt_b_bytes_u32be_at",
				"rt_b_bytes_u56_at",
				"rt_b_bytes_u64",
				"rt_b_bytes_u64_at",
				"rt_b_bytes_write_file",
				"rt_b_bytes_xxh32",
				"rt_b_bytes_xxh64",
				"rt_b_bytes_xxh64_low",
				"rt_b_caar",
				"rt_b_cadr",
				"rt_b_car",
				"rt_b_cdar",
				"rt_b_cddr",
				"rt_b_cdr",
				"rt_b_char_code",
				"rt_b_char_code_at",
				"rt_b_cli_args",
				"rt_b_cons",
				"rt_b_crc32c_str",
				"rt_b_crc32c_u8_vec",
				"rt_b_elt",
				"rt_b_eq",
				"rt_b_equal",
				"rt_b_f32_beam_search",
				"rt_b_f32_beam_step",
				"rt_b_f32_vec_add",
				"rt_b_f32_vec_dot",
				"rt_b_f32_vec_dot_at",
				"rt_b_f32_vec_dot_batch",
				"rt_b_f32_vec_dot_rows",
				"rt_b_f32_vec_from_list",
				"rt_b_f32_vec_len",
				"rt_b_f32_vec_make",
				"rt_b_f32_vec_ref",
				"rt_b_f32_vec_rng_select",
				"rt_b_f32_vec_scale",
				"rt_b_f32_vec_set",
				"rt_b_f32_vec_sum",
				"rt_b_f32_vecp",
				"rt_b_f64",
				"rt_b_f64_add",
				"rt_b_f64_beam_merge",
				"rt_b_f64_beam_pop",
				"rt_b_f64_beam_reset",
				"rt_b_f64_beam_sort",
				"rt_b_f64_div",
				"rt_b_f64_eq",
				"rt_b_f64_gt",
				"rt_b_f64_lt",
				"rt_b_f64_mul",
				"rt_b_f64_sqrt",
				"rt_b_f64_sub",
				"rt_b_f64_to_bits",
				"rt_b_f64_to_int",
				"rt_b_f64_to_str",
				"rt_b_f64_vec_add",
				"rt_b_f64_vec_axpy",
				"rt_b_f64_vec_axpy_u",
				"rt_b_f64_vec_dot",
				"rt_b_f64_vec_dot_sel",
				"rt_b_f64_vec_filter_sel",
				"rt_b_f64_vec_from_list",
				"rt_b_f64_vec_len",
				"rt_b_f64_vec_make",
				"rt_b_f64_vec_mask_dot",
				"rt_b_f64_vec_mask_filter",
				"rt_b_f64_vec_mul",
				"rt_b_f64_vec_mul_add1",
				"rt_b_f64_vec_ref",
				"rt_b_f64_vec_scale",
				"rt_b_f64_vec_scale_u",
				"rt_b_f64_vec_scatter_add",
				"rt_b_f64_vec_scatter_add2",
				"rt_b_f64_vec_set",
				"rt_b_f64_vec_sum",
				"rt_b_f64_vecp",
				"rt_b_f64p",
				"rt_b_fd_close",
				"rt_b_fd_fallocate",
				"rt_b_fd_fallocate_keep_size",
				"rt_b_fd_fdatasync",
				"rt_b_fd_flock",
				"rt_b_fd_fsync_dir",
				"rt_b_fd_ftruncate",
				"rt_b_fd_mmap_len",
				"rt_b_fd_mmap_read_f32_vec",
				"rt_b_fd_mmap_read_f64_vec",
				"rt_b_fd_mmap_read_i32_vec",
				"rt_b_fd_mmap_read_i64",
				"rt_b_fd_mmap_read_i64_vec",
				"rt_b_fd_mmap_read_u8",
				"rt_b_fd_mmap_ro",
				"rt_b_fd_munmap",
				"rt_b_fd_open",
				"rt_b_fd_pread",
				"rt_b_fd_pread_u8",
				"rt_b_fd_pwrite",
				"rt_b_fd_pwrite_u8",
				"rt_b_fd_size",
				"rt_b_fd_write_append",
				"rt_b_force",
				"rt_b_format_program",
				"rt_b_format_sexp",
				"rt_b_funcall",
				"rt_b_functionp",
				"rt_b_future",
				"rt_b_futurep",
				"rt_b_fx_add",
				"rt_b_fx_div",
				"rt_b_fx_eq",
				"rt_b_fx_ge",
				"rt_b_fx_gt",
				"rt_b_fx_le",
				"rt_b_fx_lt",
				"rt_b_fx_mod",
				"rt_b_fx_mul",
				"rt_b_fx_sub",
				"rt_b_fx_sub_v",
				"rt_b_fxand",
				"rt_b_fxmulhi",
				"rt_b_fxor",
				"rt_b_fxshl",
				"rt_b_fxshr",
				"rt_b_fxxor",
				"rt_b_ge",
				"rt_b_gt",
				"rt_b_hmac_sha256",
				"rt_b_i32_vec_add",
				"rt_b_i32_vec_dot",
				"rt_b_i32_vec_filter_range",
				"rt_b_i32_vec_filter_sel",
				"rt_b_i32_vec_from_list",
				"rt_b_i32_vec_hist",
				"rt_b_i32_vec_len",
				"rt_b_i32_vec_make",
				"rt_b_i32_vec_mask_range",
				"rt_b_i32_vec_pack_cond",
				"rt_b_i32_vec_ref",
				"rt_b_i32_vec_set",
				"rt_b_i32_vec_sum",
				"rt_b_i32_vecp",
				"rt_b_i64_clz",
				"rt_b_i64_ctz",
				"rt_b_i64_popcnt",
				"rt_b_i64_vec_count_distinct_sel",
				"rt_b_i64_vec_ecc",
				"rt_b_i64_vec_from_list",
				"rt_b_i64_vec_hash_sum",
				"rt_b_i64_vec_len",
				"rt_b_i64_vec_make",
				"rt_b_i64_vec_ntt",
				"rt_b_i64_vec_pqmul",
				"rt_b_i64_vec_radix_part8",
				"rt_b_i64_vec_ref",
				"rt_b_i64_vec_set",
				"rt_b_i64_vec_sum",
				"rt_b_i64_vecp",
				"rt_b_int",
				"rt_b_le",
				"rt_b_len",
				"rt_b_length",
				"rt_b_list",
				"rt_b_list_to_vec",
				"rt_b_lt",
				"rt_b_make_map",
				"rt_b_make_pid",
				"rt_b_map_del",
				"rt_b_map_fold",
				"rt_b_map_from_pairs",
				"rt_b_map_get",
				"rt_b_map_get_raw",
				"rt_b_map_get_sym_raw",
				"rt_b_map_has",
				"rt_b_map_has_raw",
				"rt_b_map_has_sym_raw",
				"rt_b_map_keys",
				"rt_b_map_len",
				"rt_b_map_merge",
				"rt_b_map_new",
				"rt_b_map_put",
				"rt_b_mapp",
				"rt_b_member",
				"rt_b_mmap_file",
				"rt_b_monitor",
				"rt_b_mul",
				"rt_b_node_connect",
				"rt_b_node_listen",
				"rt_b_not",
				"rt_b_nth",
				"rt_b_null",
				"rt_b_num_eq",
				"rt_b_number_to_string",
				"rt_b_numberp",
				"rt_b_pairp",
				"rt_b_par_run",
				"rt_b_parse_lisp",
				"rt_b_pfold",
				"rt_b_pidp",
				"rt_b_pmap",
				"rt_b_pmap_vec",
				"rt_b_print",
				"rt_b_print_err",
				"rt_b_print_str",
				"rt_b_print_err_str",
				"rt_b_proc_read_line",
				"rt_b_proc_spawn",
				"rt_b_proc_wait",
				"rt_b_proc_write",
				"rt_b_put",
				"rt_b_read_file",
				"rt_b_read_line",
				"rt_b_recv",
				"rt_b_recv_deadline",
				"rt_b_recv_mbox_raw",
				"rt_b_recv_stash_put",
				"rt_b_recv_stash_take",
				"rt_b_recv_timeout",
				"rt_b_reverse",
				"rt_b_self",
				"rt_b_send",
				"rt_b_sha256",
				"rt_b_shm_ring_attach",
				"rt_b_shm_ring_call",
				"rt_b_shm_ring_close",
				"rt_b_slice",
				"rt_b_slice_eq",
				"rt_b_slice_len",
				"rt_b_slice_ref",
				"rt_b_slice_to_string",
				"rt_b_slice_to_symbol",
				"rt_b_slicep",
				"rt_b_spawn",
				"rt_b_str",
				"rt_b_strbuf_clear",
				"rt_b_strbuf_len",
				"rt_b_strbuf_new",
				"rt_b_strbuf_push_backref",
				"rt_b_strbuf_push_byte",
				"rt_b_strbuf_push_f32",
				"rt_b_strbuf_push_f64",
				"rt_b_strbuf_push_i64",
				"rt_b_strbuf_push_slice",
				"rt_b_strbuf_push_str",
				"rt_b_strbuf_push_u16",
				"rt_b_strbuf_push_u32",
				"rt_b_strbuf_push_u56",
				"rt_b_strbuf_push_u64",
				"rt_b_strbuf_to_str",
				"rt_b_strbufp",
				"rt_b_string_append",
				"rt_b_string_downcase",
				"rt_b_string_eq_at",
				"rt_b_string_find",
				"rt_b_string_join",
				"rt_b_string_length",
				"rt_b_string_ref",
				"rt_b_string_to_number",
				"rt_b_string_to_symbol",
				"rt_b_stringp",
				"rt_b_sub",
				"rt_b_substring",
				"rt_b_sym",
				"rt_b_symbol_to_string",
				"rt_b_symbolp",
				"rt_b_sys_argv",
				"rt_b_sys_exec",
				"rt_b_sys_fd_read_bytes",
				"rt_b_sys_fd_read_exact_ptr",
				"rt_b_sys_fd_read_ptr",
				"rt_b_sys_fd_write_bytes",
				"rt_b_sys_fd_write_ptr",
				"rt_b_sys_getcwd",
				"rt_b_sys_lstat",
				"rt_b_sys_mkdir",
				"rt_b_sys_random_bytes",
				"rt_b_sys_readdir",
				"rt_b_sys_readlink",
				"rt_b_sys_rename",
				"rt_b_sys_stat",
				"rt_b_sys_time_ns",
				"rt_b_sys_unlink",
				"rt_b_sys_wall_seconds",
				"rt_b_u8_vec_adc_rows",
				"rt_b_u8_vec_copy_str",
				"rt_b_u8_vec_find",
				"rt_b_u8_vec_from_list",
				"rt_b_u8_vec_hamming_rows",
				"rt_b_u8_vec_len",
				"rt_b_u8_vec_make",
				"rt_b_u8_vec_ref",
				"rt_b_u8_vec_set",
				"rt_b_u8_vec_sum",
				"rt_b_u8_vecp",
				"rt_b_unix_accept",
				"rt_b_unix_close",
				"rt_b_unix_connect",
				"rt_b_unix_listen",
				"rt_b_unix_read_line",
				"rt_b_unix_read_line_bounded",
				"rt_b_unix_write",
				"rt_b_unix_write_bounded",
				"rt_b_uring_batch_pread_u8",
				"rt_b_uring_batch_pwrite_sync",
				"rt_b_uring_close",
				"rt_b_uring_open",
				"rt_b_uring_probe",
				"rt_b_uring_ring_pread_u8",
				"rt_b_uring_ring_pwrite_sync",
				"rt_b_vec",
				"rt_b_vec_len",
				"rt_b_vec_make",
				"rt_b_vec_ref",
				"rt_b_vec_set",
				"rt_b_vecp",
				"rt_b_vecx_append",
				"rt_b_vecx_drop",
				"rt_b_vecx_push",
				"rt_b_vecx_sub",
				"rt_b_vecx_tail",
				"rt_b_vecx_take",
				"rt_b_write_elf_raw",
				"rt_b_write_file",
				"rt_b_write_stdout",
				"rt_b_xa_jit_call",
				"rt_b_xa_jit_sandbox",
				"rt_b_xa_jit_sandbox_isolated",
				"rt_b_xa_jit_sandbox_stats",
				"rt_b_xa_try",
				"rt_call_clo",
				"rt_div2",
				"rt_i64_to_val",
				"rt_mod2",
				"rt_mul2",
				"rt_neg",
				"rt_sub2",
			},
		) == nil)))
}

// True when `r` is caller-saved (`< 19`) and every SSA name in `ns` is also held in a root register (`x19..x22`) of `st`
// (so refining `r` to constant nil/t cannot lose any live root).
// local
func xavA64CspHeldElsewhereP(st []any, r int64, ns []any) bool {
	return ((r < 19) &&
		alTruthy(xavListFold(
			func(ok bool, nm any) bool {
				return (alTruthy(ok) && alTruthy(xavA64CspRegHasOtherP(st, 19, 23, -1, nm)))
			},
			true,
			ns,
		)))
}

// True when any GPR in `[i, e)` other than `skip` holds SSA name `nm`.
// local
func xavA64CspRegHasOtherP(st []any, i int64, e int64, skip int64, nm any) bool {
	if (i >= e) {
		return nil
	} else if ((!(i == skip)) && alTruthy(xavA64CspTokHasP(alAt(st, i), nm))) {
		return true
	} else {
		return xavA64CspRegHasOtherP(st, alWrap((i + 1)), e, skip, nm)
	}
}

// True when machine block `b` is a short edge-store/trampoline block (`<= 3` instructions ending in unconditional `b`).
// local
func xavA64CspEdgeBlkP(v []any, cfg []any, b int64) bool {
	bs := alAt(alAt(cfg, 0), b)
	be := alAt(alAt(cfg, 1), b)
	return ((be > bs) && (alWrap((be - bs)) <= 3) && alEq(alHead(alAt(v, alWrap((be - 1)))), alSym("b")))
}

// Refine GPR `r` in `st` to constant `(k . k)` along a proven equality edge when `r` is not a frame address or
// clobbered/stale, and either `r` is unnamed/non-GC-safe or (`edge-p` and `r < 19`) `k` is nil/t (`7`/`15`) and
// `r`'s SSA names are dead at `bid` or still held in a root register.
// local
func xavA64CspRefineConst(st []any, r int64, k int64, ax []any, bid int64, edgeP bool) []any {
	if ((r < 0) || (r >= 31)) {
		return st
	} else {
		cur := alAt(st, r)
		gcs := alAt(ax, 8)
		if (alTruthy(xavA64CspFrameTokP(cur)) || alEq(cur, alSym("clob")) || alEq(cur, alSym("stale"))) {
			return st
		} else if (!(alTruthy(xavA64CspGcSafeP(cur, gcs)))) {
			return alNarrow[[]any](alPut(st, r, alCons(alSym("k"), k)))
		} else if (alTruthy(edgeP) &&
			(r < 19) &&
			((k == 7) || (k == 15)) &&
			(alTruthy(xavA64CspTokDeadAtP(cur, ax, bid)) ||
				alTruthy(xavA64CspHeldElsewhereP(st, r, xavA64CspTnames(cur))))) {
			return alNarrow[[]any](alPut(st, r, alCons(alSym("k"), k)))
		} else {
			return st
		}
	}
}

// Refine a register (and both inputs of a preceding `orr-r`) on a proven zero-tag (`(r & 7) == 0`) edge.
// local
func xavA64CspRefineTag0Pair(st []any, v []any, ps int64, idx int64, r int64, gcs map[any]any) []any {
	s1 := xavA64CspRefineTag0(st, r, gcs)
	if (idx > ps) {
		p2 := alAt(v, alWrap((idx - 1)))
		if (alEq(alHead(p2), alSym("orr-r")) &&
			alEqual(xavI1(p2), r) &&
			alTruthy(fixnump(xavI2(p2))) &&
			alTruthy(fixnump(xavI3(p2)))) {
			return xavA64CspRefineTag0(xavA64CspRefineTag0(s1, xavI2(p2), gcs), xavI3(p2), gcs)
		} else {
			return s1
		}
	} else {
		return s1
	}
}

// Target AIR block id of `b` (or of its single unconditional `(b L)` target when `b` is a 1-instruction trampoline).
// local
func xavA64CspTrampBid(v []any, cfg []any, ax []any, b int64, bid int64) int64 {
	bs := alAt(alAt(cfg, 0), b)
	be := alAt(alAt(cfg, 1), b)
	su := alAt(alAt(cfg, 3), b)
	if ((alWrap((be - bs)) == 1) &&
		alEq(alHead(alAt(v, bs)), alSym("b")) &&
		pairp(su) &&
		(alTail(su) == nil)) {
		s2 := alAt(alAt(cfg, 0), alHead(su))
		tw := alAt(alAt(ax, 2), s2)
		if vecp(tw) {
			return alAt(tw, 0)
		} else {
			return bid
		}
	} else {
		return bid
	}
}

// Path-sensitive constant and tag-000 refinement on CFG edge `p -> b` from predecessor `p`'s terminating branch:
// `cbz`/`cbnz` proves `r == 0` on the zero edge (and `(src & 7) == 0` after `and-bm r src 0 2`); `cmp-i r K` +
// `bcond eq/ne` proves `r == K` on the equal edge; `tst-bm r 0 2` + `bcond eq/ne` proves `(r & 7) == 0` on the
// zero-tag edge (and both inputs of a preceding `orr-r`).
// local
func xavA64CspEdgeRefine(st []any, v []any, cfg []any, p int64, b int64, ax []any, bid int64) []any {
	ps := alAt(alAt(cfg, 0), p)
	pe := alAt(alAt(cfg, 1), p)
	bs := alAt(alAt(cfg, 0), b)
	li := func() any { if (pe > ps) { return alAt(v, alWrap((pe - 1))) }; return nil }()
	op := func() any { if pairp(li) { return alHead(li) }; return nil }()
	tgt := func() any { if pairp(li) { return xavA64CspBrTgt(li) }; return nil }()
	blbl := func() any { if alEq(alHead(alAt(v, bs)), alSym("lbl")) { return xavI1(alAt(v, bs)) }; return nil }()
	taken := ((!(tgt == nil)) && (!(blbl == nil)) && alEqual(tgt, blbl))
	fall := (b == alWrap((p + 1)))
	bid2 := xavA64CspTrampBid(v, cfg, ax, b, bid)
	gcs := alAt(ax, 8)
	if ((li == nil) || (alTruthy(taken) && alTruthy(fall))) {
		return st
	} else if (((alEq(op, alSym("cbz")) && alTruthy(taken)) || (alEq(op, alSym("cbnz")) && alTruthy(fall))) &&
		alTruthy(fixnump(xavI1(li)))) {
		r := xavI1(li)
		s1 := xavA64CspRefineConst(st, r, 0, ax, bid2, xavA64CspEdgeBlkP(v, cfg, b))
		if (alWrap((pe - 1)) > ps) {
			prev := alAt(v, alWrap((pe - 2)))
			if (alEq(alHead(prev), alSym("and-bm")) &&
				alEqual(xavI1(prev), r) &&
				alTruthy(fixnump(xavI2(prev))) &&
				alEqual(xavI3(prev), 0) &&
				alEqual(xavI4(prev), 2)) {
				return xavA64CspRefineTag0Pair(s1, v, ps, alWrap((pe - 2)), xavI2(prev), gcs)
			} else {
				return s1
			}
		} else {
			return s1
		}
	} else if (alEq(op, alSym("bcond")) && (alWrap((pe - 1)) > ps)) {
		prev := alAt(v, alWrap((pe - 2)))
		cc := xavI1(li)
		if (alEq(alHead(prev), alSym("cmp-i")) &&
			alTruthy(fixnump(xavI1(prev))) &&
			alTruthy(fixnump(xavI2(prev))) &&
			((alTruthy(taken) && alEqual(cc, "eq")) || (alTruthy(fall) && alEqual(cc, "ne")))) {
			r := xavI1(prev)
			k := xavI2(prev)
			s1 := xavA64CspRefineConst(st, r, k, ax, bid2, xavA64CspEdgeBlkP(v, cfg, b))
			if ((k == 0) && (alWrap((pe - 2)) > ps)) {
				p2 := alAt(v, alWrap((pe - 3)))
				if (alEq(alHead(p2), alSym("and-bm")) &&
					alEqual(xavI1(p2), r) &&
					alTruthy(fixnump(xavI2(p2))) &&
					alEqual(xavI3(p2), 0) &&
					alEqual(xavI4(p2), 2)) {
					return xavA64CspRefineTag0Pair(s1, v, ps, alWrap((pe - 3)), xavI2(p2), gcs)
				} else {
					return s1
				}
			} else {
				return s1
			}
		} else if (alEq(alHead(prev), alSym("tst-bm")) &&
			alTruthy(fixnump(xavI1(prev))) &&
			alEqual(xavI2(prev), 0) &&
			alEqual(xavI3(prev), 2) &&
			((alTruthy(taken) && alEqual(cc, "eq")) || (alTruthy(fall) && alEqual(cc, "ne")))) {
			return xavA64CspRefineTag0Pair(st, v, ps, alWrap((pe - 2)), xavI1(prev), gcs)
		} else {
			return st
		}
	} else {
		return st
	}
}

// True when AIR block `bid` is a pure trap block (terminator is `trap`).
// local
func xavA64CspTrapBlkP(af []any, bid int64) bool {
	b := alAt(alAt(af, 10), bid)
	term := alAt(b, 4)
	return (pairp(term) && alEqual(nth(1, term), "trap"))
}

// Find the single source variable of `(l.eq (l.and (l.val.bits X) (i 7)) (i 0))` defining `cond-nm` in block `b`, or nil.
// local
func xavA64CspFixGuardVar(b []any, condNm string, wantOp string) any {
	defs := xavListFold(
		func(m map[any]any, pi []any) map[any]any {
			if (pairp(nth(0, pi)) && pairp(alHead(nth(0, pi)))) {
				return alNarrow[map[any]any](alPut(m, alHead(alHead(nth(0, pi))), pi))
			} else {
				return m
			}
		},
		map[any]any{},
		alAt(b, 3),
	)
	p1 := alMapGetOr(defs, condNm, nil)
	if (pairp(p1) &&
		alEqual(nth(1, p1), wantOp) &&
		(xavListLen(nth(2, p1)) == 2) &&
		symbolp(nth(0, nth(2, p1))) &&
		alEqual(nth(1, nth(2, p1)), []any{alSym("i"), 0})) {
		p2 := alMapGetOr(defs, alStr(nth(0, nth(2, p1))), nil)
		if (pairp(p2) &&
			alEqual(nth(1, p2), "l.and") &&
			(xavListLen(nth(2, p2)) == 2) &&
			symbolp(nth(0, nth(2, p2))) &&
			alEqual(nth(1, nth(2, p2)), []any{alSym("i"), 7})) {
			p3 := alMapGetOr(defs, alStr(nth(0, nth(2, p2))), nil)
			if (pairp(p3) &&
				alEqual(nth(1, p3), "l.val.bits") &&
				(xavListLen(nth(2, p3)) == 1) &&
				symbolp(nth(0, nth(2, p3)))) {
				return alStr(nth(0, nth(2, p3)))
			} else {
				return alStr(nth(0, nth(2, p2)))
			}
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Walk the straight-line dominator guard chain from block `bid` (at most `fuel` steps) and mark every value proven
// `(X & 7) == 0` by a trap guard as `b1` (pointer-free fixnum) in `m`.
// local
func xavA64CspEntryFixNames(af []any, eqv map[any]any, bid int64, fuel int64, m map[any]any) map[any]any {
	if ((fuel <= 0) || (bid < 0) || (bid >= alAt(af, 6))) {
		return m
	} else {
		b := alAt(alAt(af, 10), bid)
		term := alAt(b, 4)
		es := alAt(alAt(af, 7), bid)
		if (pairp(term) &&
			alEqual(nth(1, term), "br") &&
			(xavListLen(es) == 2) &&
			pairp(nth(2, term)) &&
			symbolp(nth(0, nth(2, term)))) {
			t0 := alHead(nth(0, es))
			t1 := alHead(nth(1, es))
			cn := alStr(nth(0, nth(2, term)))
			if (alTruthy(xavA64CspTrapBlkP(af, t1)) && (!(alTruthy(xavA64CspTrapBlkP(af, t0))))) {
				v := xavA64CspFixGuardVar(b, cn, "l.eq")
				return xavA64CspEntryFixNames(
					af,
					eqv,
					t0,
					alWrap((fuel - 1)),
					func() any { if stringp(v) { return alPut(m, xavA64CspRoot(eqv, v, 16), alSym("tag0")) }; return m }(),
				)
			} else if (alTruthy(xavA64CspTrapBlkP(af, t0)) && (!(alTruthy(xavA64CspTrapBlkP(af, t1))))) {
				v := xavA64CspFixGuardVar(b, cn, "l.ne")
				return xavA64CspEntryFixNames(
					af,
					eqv,
					t1,
					alWrap((fuel - 1)),
					func() any { if stringp(v) { return alPut(m, xavA64CspRoot(eqv, v, 16), alSym("tag0")) }; return m }(),
				)
			} else {
				return m
			}
		} else {
			return m
		}
	}
}

// Token of `(csel rd rn rm cc)` from operand tokens `a` and `b` (depth-1 `csel` token only when at least one operand
// carries a value name, else `tjoin` so loop fixpoints cannot oscillate).
// local
func xavA64CspCselTok(a any, b any, gcs map[any]any) any {
	if (alTruthy(xavA64CspFrameTokP(a)) || alTruthy(xavA64CspFrameTokP(b))) {
		return alSym("fpu")
	} else if (alTruthy(xavA64CspTcTokP(a)) || alTruthy(xavA64CspTcTokP(b))) {
		return alSym("tcu")
	} else if (alEq(a, alSym("clob")) || alEq(b, alSym("clob"))) {
		return alSym("clob")
	} else if (alEq(a, alSym("stale")) || alEq(b, alSym("stale"))) {
		return alSym("stale")
	} else if alEqual(a, b) {
		return a
	} else if ((pairp(a) && alEq(alHead(a), alSym("csel"))) || (pairp(b) && alEq(alHead(b), alSym("csel")))) {
		return xavA64CspTjoin(a, b, gcs)
	} else if (pairp(xavA64CspTnames(a)) || pairp(xavA64CspTnames(b))) {
		return []any{alSym("csel"), a, b}
	} else {
		return xavA64CspTjoin(a, b, gcs)
	}
}

// Def-map entries for `dup` ranges (and shrink-wrapped loop-header copies of `[4, pp)`) that copy a single-result
// `l.load (type val)` instruction: the copied `ldur-x`/`ldr-x` defines a weak token of the AIR load's destination so
// joins with the hot path preserve GC-safety.
// local
func xavA64CspDupValDefs(af []any, v []any, ov []any, eqv map[any]any, dm map[any]any, j int64, n int64) map[any]any {
	dm1 := xavA64CspDupValDefsLoop(af, v, ov, eqv, dm, j, n)
	return xavA64CspSwValDefs(af, v, dm1, n)
}

// Loop of xav-a64-csp-dup-val-defs over `dup` ranges in v[j, n).
// local
func xavA64CspDupValDefsLoop(af []any, v []any, ov []any, eqv map[any]any, dm map[any]any, j int64, n int64) map[any]any {
	if (j >= n) {
		return dm
	} else {
		ow := alAt(ov, j)
		ins := alAt(v, j)
		pi := func() any {
			if (vecp(ow) &&
				alEqual(alAt(ow, 2), "dup") &&
				alTruthy(member(alHead(ins), []any{alSym("ldur-x"), alSym("ldr-x")}))) {
				return xavA64CspAirIns(af, alAt(ow, 0), alAt(ow, 1))
			} else {
				return nil
			}
		}()
		return xavA64CspDupValDefsLoop(
			af,
			v,
			ov,
			eqv,
			func() any {
				if (pairp(pi) &&
					alEqual(nth(1, pi), "l.load") &&
					pairp(nth(0, pi)) &&
					(alTail(nth(0, pi)) == nil) &&
					alEqual(alTail(alHead(nth(0, pi))), "val") &&
					alTruthy(fixnump(xavI1(ins))) &&
					(xavI1(ins) >= 0) &&
					(xavI1(ins) < 31) &&
					(!(alHas(dm, j)))) {
					rt := xavA64CspRoot(eqv, alHead(alHead(nth(0, pi))), 16)
					return alPut(dm, j, []any{alCons(alCons(alSym("w"), rt), alCons(xavI1(ins), nil))})
				} else {
					return dm
				}
			}(),
			alWrap((j + 1)),
			n,
		)
	}
}

// Index of the first `(stp-pre 29 30 31 -2)` in v[i, n), or -1.
// local
func xavA64CspFindPush(v []any, i int64, n int64) int64 {
	if (i >= n) {
		return -1
	} else if alEqual(alAt(v, i), []any{alSym("stp-pre"), 29, 30, 31, -2}) {
		return i
	} else {
		return xavA64CspFindPush(v, alWrap((i + 1)), n)
	}
}

// Index of the first unconditional `(b L)` in v[i, hi), or -1.
// local
func xavA64CspFindB(v []any, i int64, hi int64) int64 {
	if (i >= hi) {
		return -1
	} else if alEq(alHead(alAt(v, i)), alSym("b")) {
		return i
	} else {
		return xavA64CspFindB(v, alWrap((i + 1)), hi)
	}
}

// Index of `(lbl L)` in v[i, n), or -1.
// local
func xavA64CspFindLbl(v []any, i int64, n int64, lbl any) int64 {
	if (i >= n) {
		return -1
	} else if (alEq(alHead(alAt(v, i)), alSym("lbl")) && alEqual(xavI1(alAt(v, i)), lbl)) {
		return i
	} else {
		return xavA64CspFindLbl(v, alWrap((i + 1)), n, lbl)
	}
}

// Map `offset -> val-root-name` for every `val`-anchored `(ldur-x r base off)` in the shrink-wrap prefix v[i, pp).
// local
func xavA64CspSwPrefixLoads(af []any, v []any, dm map[any]any, i int64, pp int64, m map[any]any) map[any]any {
	if (i >= pp) {
		return m
	} else {
		ins := alAt(v, i)
		ws := alMapGetOr(dm, i, nil)
		vt := alAt(af, 3)
		return xavA64CspSwPrefixLoads(
			af,
			v,
			dm,
			alWrap((i + 1)),
			pp,
			func() any {
				if (alEq(alHead(ins), alSym("ldur-x")) &&
					alTruthy(fixnump(xavI3(ins))) &&
					pairp(ws) &&
					pairp(alHead(alHead(ws))) &&
					alEqual(alMapGetOr(vt, alTail(alHead(alHead(ws))), ""), "val")) {
					return alPut(m, xavI3(ins), alTail(alHead(alHead(ws))))
				} else {
					return m
				}
			}(),
		)
	}
}

// Bind unanchored `(ldur-x r base off)` instructions in a shrink-wrapped loop header v[i, ji) whose offset matches a
// `val`-anchored load in `[4, pp)` (the loop header is a shrink-wrap copy of `[4, pp)` jumping into `join_lbl`).
// local
func xavA64CspSwHdrLoads(v []any, om map[any]any, dm map[any]any, i int64, ji int64) map[any]any {
	if (i >= ji) {
		return dm
	} else {
		ins := alAt(v, i)
		rt := func() any {
			if (alEq(alHead(ins), alSym("ldur-x")) &&
				alTruthy(fixnump(xavI3(ins))) &&
				(!(alHas(dm, i))) &&
				alTruthy(fixnump(xavI1(ins))) &&
				(xavI1(ins) >= 0) &&
				(xavI1(ins) < 31)) {
				return alMapGetOr(om, xavI3(ins), nil)
			} else {
				return nil
			}
		}()
		return xavA64CspSwHdrLoads(
			v,
			om,
			func() any { if stringp(rt) { return alPut(dm, i, []any{alCons(alCons(alSym("w"), rt), alCons(xavI1(ins), nil))}) }; return dm }(),
			alWrap((i + 1)),
			ji,
		)
	}
}

// Add weak `val` defs symmetrically between the shrink-wrap prefix `[4, pp)` and loop-header copy `[bi+1, ji)`.
// local
func xavA64CspSwValDefs(af []any, v []any, dm map[any]any, n int64) map[any]any {
	pp := xavA64CspFindPush(v, 0, n)
	if (pp <= 4) {
		return dm
	} else {
		bi := xavA64CspFindB(
			v,
			pp,
			func() any { if (alWrap((pp + 100)) < n) { return alWrap((pp + 100)) }; return n }(),
		)
		ji := func() any { if (bi >= 0) { return xavA64CspFindLbl(v, alWrap((bi + 1)), n, xavI1(alAt(v, bi))) }; return -1 }()
		if ((bi >= 0) && (ji > alWrap((bi + 1))) && (alWrap((ji - bi)) < 256)) {
			om1 := xavA64CspSwPrefixLoads(af, v, dm, 4, pp, map[any]any{})
			om2 := xavA64CspSwPrefixLoads(af, v, dm, alWrap((bi + 1)), ji, map[any]any{})
			dm1 := func() any { if (alLen(om1) > 0) { return xavA64CspSwHdrLoads(v, om1, dm, alWrap((bi + 1)), ji) }; return dm }()
			if (alLen(om2) > 0) {
				return xavA64CspSwHdrLoads(v, om2, dm1, 4, pp)
			} else {
				return dm1
			}
		} else {
			return dm
		}
	}
}

// Collect all rename chains from block `x` to `bid` (both direct edges and paths through codeless/0-inst blocks):
// fast path when `x` has a direct edge to `bid` (instant `nil` when `bid` has no params; 1-hop codeless check else),
// else BFS up to 16 visits.
// local
func xavA64CspEdgePaths(ax []any, x int64, bid int64) any {
	af := alAt(ax, 0)
	es := alAt(alAt(af, 7), x)
	hit := xavA64CspAlist(bid, es)
	bps := alAt(alAt(alAt(af, 10), bid), 2)
	if (pairp(hit) && (bps == nil)) {
		return []any{nil}
	} else if pairp(hit) {
		d1 := []any{xavA64CspEdgesRen(ax, es, bid)}
		found := xavListFold(
			func(acc []any, e2 any) []any {
				u := alHead(e2)
				if ((u == bid) ||
					(!(alTruthy(xavA64CspCodelessP(ax, u, 0)) || (alLen(alAt(alAt(alAt(af, 10), u), 6)) == 0)))) {
					return acc
				} else {
					es2 := alAt(alAt(af, 7), u)
					if pairp(xavA64CspAlist(bid, es2)) {
						return alCons([]any{xavA64CspEdgesRen(ax, es, u), xavA64CspEdgesRen(ax, es2, bid)}, acc)
					} else {
						return acc
					}
				}
			},
			[]any{d1},
			es,
		)
		if (alTail(found) == nil) {
			return d1
		} else {
			return []any{xavA64CspMergeRenChains(found, nil)}
		}
	} else {
		found0 := xavA64CspEdgeBfsAll(
			ax,
			bid,
			[]any{x},
			nil,
			alPut(map[any]any{}, x, alCons(-1, nil)),
			0,
			nil,
			nil,
		)
		found := func() any {
			if (found0 == nil) {
				return xavA64CspEdgeBfsAll(
					ax,
					bid,
					[]any{x},
					nil,
					alPut(map[any]any{}, x, alCons(-1, nil)),
					0,
					nil,
					true,
				)
			} else {
				return found0
			}
		}()
		if (found == nil) {
			return alSym("none")
		} else if (alTail(found) == nil) {
			return alHead(found)
		} else {
			return []any{xavA64CspMergeRenChains(found, nil)}
		}
	}
}

// True when AIR block `u` is a pure branch-only block (only pure comparison/bit-test/const ops and `br`/`jump`
// terminator) that jump-threading can legally skip on an edge.
// local
func xavA64CspPureBrBlkP(af []any, u int64) bool {
	b := alAt(alAt(af, 10), u)
	term := alAt(b, 4)
	return (pairp(term) &&
		alTruthy(member(nth(1, term), []any{"br", "jump"})) &&
		alTruthy(xavListFold(
			func(ok bool, pi []any) bool {
				return (alTruthy(ok) &&
					alTruthy(member(
						nth(1, pi),
						[]any{
							"l.val.bits",
							"l.fix.word",
							"l.and",
							"l.or",
							"l.xor",
							"l.eq",
							"l.ne",
							"l.lt",
							"l.le",
							"l.gt",
							"l.ge",
							"l.ult",
							"l.ule",
							"l.ugt",
							"l.uge",
							"h.is",
							"h.const",
						},
					)))
			},
			true,
			alAt(b, 3),
		)))
}

// BFS collecting all paths from `cur` to `bid` through codeless (or when `br-ok`, pure branch-only) blocks onto `acc`.
// local
func xavA64CspEdgeBfsAll(ax []any, bid int64, cur []any, nxt []any, par map[any]any, k int64, acc []any, brOk bool) []any {
	if ((cur == nil) && (nxt == nil)) {
		return acc
	} else if (cur == nil) {
		return xavA64CspEdgeBfsAll(ax, bid, reverse(nxt), nil, par, k, acc, brOk)
	} else if (k > func() any { if alTruthy(brOk) { return 8 }; return 16 }()) {
		return acc
	} else {
		af := alAt(ax, 0)
		u := alHead(cur)
		es := alAt(alAt(af, 7), u)
		hit := xavA64CspAlist(bid, es)
		acc1 := func() any { if pairp(hit) { return alCons(xavA64CspEdgeChain(ax, par, u, []any{xavA64CspEdgesRen(ax, es, bid)}), acc) }; return acc }()
		r := xavListFold(
			func(a any, e2 any) any {
				v2 := alHead(e2)
				if ((v2 == bid) ||
					alHas(alHead(a), v2) ||
					(!(alTruthy(xavA64CspCodelessP(ax, v2, 0)) ||
						(alLen(alAt(alAt(alAt(af, 10), v2), 6)) == 0) ||
						(alTruthy(brOk) &&
							pairp(alAt(alAt(alAt(af, 10), v2), 2)) &&
							alTruthy(xavA64CspPureBrBlkP(af, v2)))))) {
					return a
				} else {
					return alCons(alPut(alHead(a), v2, alCons(u, alTail(e2))), alCons(v2, alTail(a)))
				}
			},
			alCons(par, nxt),
			es,
		)
		return xavA64CspEdgeBfsAll(ax, bid, alTail(cur), alTail(r), alHead(r), alWrap((k + 1)), acc1, brOk)
	}
}

// Merge multiple rename chains into one rename alist (keeping both slot-specific and spilled-param pairs, plus
// `(slot (sel . specs) . to)` carrying the exact edge-argument specs for each slot-bound parameter).
// local
func xavA64CspMergeRenChains(chains []any, acc []any) []any {
	if (chains == nil) {
		return xavA64CspAddSelPairs(acc)
	} else {
		lastAl := alHead(reverse(alHead(chains)))
		return xavA64CspMergeRenChains(alTail(chains), append(lastAl, acc))
	}
}

// Attach `(slot (sel . specs) . (w . tp))` to rename alist `al` for each `(slot . tp)` with slot-bound incoming edge
// arguments, where `specs` lists only the exact `(v . fa)` names and `(k . kw)` constants passed to `tp` across `al`.
// local
func xavA64CspAddSelPairs(al []any) []any {
	km := xavListFold(
		func(m map[any]any, pr any) map[any]any {
			if ((!alTruthy(fixnump(alHead(pr)))) &&
				pairp(alHead(pr)) &&
				alEq(alHead(alHead(pr)), alSym("k")) &&
				pairp(alTail(pr))) {
				tp := alTail(alTail(pr))
				return alNarrow[map[any]any](alPut(m, tp, alCons(alHead(pr), alMapGetOr(m, tp, nil))))
			} else {
				return m
			}
		},
		map[any]any{},
		al,
	)
	sm := xavListFold(
		func(m map[any]any, pr any) map[any]any {
			if (alTruthy(fixnump(alHead(pr))) &&
				pairp(alHead(alTail(pr))) &&
				alEq(alHead(alHead(alTail(pr))), alSym("v")) &&
				pairp(alTail(alTail(pr)))) {
				k := alCat(alStr(alHead(pr)), ":", alTail(alTail(alTail(pr))))
				cur := alMapGetOr(m, k, []any{alHead(pr), alTail(alTail(alTail(pr))), nil})
				return alNarrow[map[any]any](alPut(m, k, []any{nth(0, cur), nth(1, cur), alCons(alHead(alTail(pr)), nth(2, cur))}))
			} else {
				return m
			}
		},
		map[any]any{},
		al,
	)
	return alMapFold(func(acc []any, _k string, ent any) []any {
		specs := append(nth(2, ent), alMapGetOr(km, nth(1, ent), nil))
		if pairp(specs) {
			return alCons(alCons(nth(0, ent), alCons(alCons(alSym("sel"), specs), alCons(alSym("w"), nth(1, ent)))), acc)
		} else {
			return acc
		}
	}, al, sm)
}

// True when `x` is a `(csel op1 op2)` whose two operands each match an edge argument spec in `specs`
// (`(v . nm)` by token name or `(k . kw)` by exact constant).
// local
func xavA64CspSelMatchP(x any, specs []any, gcs map[any]any) bool {
	return (pairp(x) &&
		alEq(alHead(x), alSym("csel")) &&
		alTruthy(xavA64CspSelOpOkP(nth(1, x), specs, gcs)) &&
		alTruthy(xavA64CspSelOpOkP(nth(2, x), specs, gcs)))
}

// True when operand token `op` matches some `(v . nm)` or `(k . kw)` spec in `specs` (`tag0` matches only `tag0` specs).
// local
func xavA64CspSelOpOkP(op any, specs []any, gcs map[any]any) bool {
	if (specs == nil) {
		return nil
	} else if (alEq(alHead(alHead(specs)), alSym("v")) &&
		(alTruthy(xavA64CspTokHasP(op, alTail(alHead(specs)))) ||
			(alEq(op, alSym("tag0")) && alEq(alMapGetOr(gcs, alTail(alHead(specs)), nil), alSym("tag0"))))) {
		return true
	} else if (alEq(alHead(alHead(specs)), alSym("k")) && alEqual(op, alHead(specs))) {
		return true
	} else {
		return xavA64CspSelOpOkP(op, alTail(specs), gcs)
	}
}

// True when token `x` is a derived-pointer token (`dp` or `(dp . N)`).
// local
func xavA64CspDpTokP(x any) bool {
	return (alEq(x, alSym("dp")) || (pairp(x) && alEq(alHead(x), alSym("dp"))))
}

// True when token `x` can hold a GC-managed heap pointer (or a pointer derived from one).
// local
func xavA64CspPtrSrcP(x any, vt any, gcs map[any]any) bool {
	if (alEq(x, alSym("gcok")) || alEq(x, alSym("eroot")) || alTruthy(xavA64CspDpTokP(x))) {
		return true
	} else if (pairp(x) && alEq(alHead(x), alSym("e")) && (alTail(x) >= 19) && (alTail(x) <= 22)) {
		return true
	} else if (pairp(x) && alEq(alHead(x), alSym("csel"))) {
		return (alTruthy(xavA64CspPtrSrcP(nth(1, x), vt, gcs)) ||
			alTruthy(xavA64CspPtrSrcP(nth(2, x), vt, gcs)))
	} else if (pairp(xavA64CspTnames(x)) && (!(alTruthy(xavA64CspFxkP(x, gcs))))) {
		if mapp(vt) {
			return xavListFold(
				func(acc bool, nm any) bool {
					return (alTruthy(acc) || alEqual(alMapGetOr(vt, nm, "val"), "val"))
				},
				nil,
				xavA64CspTnames(x),
			)
		} else {
			return true
		}
	} else {
		return nil
	}
}

// True when joining `x` with an unknown/non-GC-safe token must preserve pointer staleness as `dp`.
// local
func xavA64CspDpJoinP(x any, gcs map[any]any) bool {
	if (alEq(x, alSym("gcok")) || alEq(x, alSym("eroot")) || alTruthy(xavA64CspDpTokP(x))) {
		return true
	} else if (pairp(x) && alEq(alHead(x), alSym("e")) && (alTail(x) >= 19) && (alTail(x) <= 22)) {
		return true
	} else if (pairp(x) && alEq(alHead(x), alSym("csel"))) {
		return (alTruthy(xavA64CspDpJoinP(nth(1, x), gcs)) || alTruthy(xavA64CspDpJoinP(nth(2, x), gcs)))
	} else if pairp(xavA64CspTnames(x)) {
		return ((!(alTruthy(xavA64CspFxkP(x, gcs)))) && alTruthy(xavA64CspGcSafeP(x, gcs)))
	} else {
		return nil
	}
}

// True when any GPR in bitmask `m` (from `r`) holds a pointer-bearing token in `st`.
// local
func xavA64CspMaskPtrP(st []any, m int64, r int64, vt any, gcs map[any]any) bool {
	if ((r >= 31) || (m == 0)) {
		return nil
	} else if ((!((m & xavBit(r)) == 0)) && alTruthy(xavA64CspPtrSrcP(alAt(st, r), vt, gcs))) {
		return true
	} else {
		return xavA64CspMaskPtrP(st, m, alWrap((r + 1)), vt, gcs)
	}
}

// True when any FP/SIMD register in bitmask `m` (from `r`) holds a pointer-bearing or stale token in `st`.
// local
func xavA64CspFpMaskPtrP(st []any, m int64, r int64, vt any, gcs map[any]any) bool {
	if ((r >= 32) || (m == 0)) {
		return nil
	} else if ((!((m & xavBit(r)) == 0)) &&
		alTruthy(func() any {
			t1 := alAt(st, alWrap((32 + r)))
			return alOr(alEq(t1, alSym("stale")), func() any { return xavA64CspPtrSrcP(t1, vt, gcs) })
		}())) {
		return true
	} else {
		return xavA64CspFpMaskPtrP(st, m, alWrap((r + 1)), vt, gcs)
	}
}

// Token a Q store writes into each word: a vector constant keeps it, stale stays stale, pointer-bearing words become
// derived pointers `(dp . N)`, else fresh.
// local
func xavA64CspQtok(q any, fr any, vt any, gcs map[any]any) any {
	if (pairp(q) && alEq(alHead(q), alSym("k"))) {
		return q
	} else if alEq(q, alSym("stale")) {
		return alSym("stale")
	} else if alTruthy(xavA64CspPtrSrcP(q, vt, gcs)) {
		return alCons(alSym("dp"), alTail(fr))
	} else {
		return fr
	}
}

// Token kind (`stale`, `dp`, or nil) for a non-8B frame load of bytes [lo, hi) overlapping tracked 8B words in `fm`.
// local
func xavA64CspLoadOvTok(fm map[any]any, lo int64, hi int64, vt any, gcs map[any]any) any {
	return alMapFold(func(acc any, k int64, t1 any) any {
		if alEq(acc, alSym("stale")) {
			return alSym("stale")
		} else if ((k < hi) && (alWrap((k + 8)) > lo)) {
			if alEq(t1, alSym("stale")) {
				return alSym("stale")
			} else if alTruthy(xavA64CspPtrSrcP(t1, vt, gcs)) {
				return alSym("dp")
			} else {
				return acc
			}
		} else {
			return acc
		}
	}, nil, fm)
}

// State after load `ins` at `j` through a frame base of offset `o`: 8-byte X and D loads copy their word's token;
// non-8B frame loads overlapping a stale or pointer-bearing tracked frame word propagate `stale` or `(dp . j)`, else fresh.
// local
func xavA64CspStepLoad(st []any, ins []any, j int64, o int64, cx []any) []any {
	op := alHead(ins)
	ls := xavA64CspLoadSpan(ins)
	w := alWrap((o + alHead(alTail(ls))))
	wt := func(k int64) any {
		return alMapGetOr(alAt(st, 64), k, func() any { if (k >= 16) { return []any{alSym("f"), j, 0} }; return alAt(st, 65) }())
	}
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("ldur-x"), alSym("ldr-x"):
		return xavA64CspGset(st, xavI1(ins), wt(w))
	case alSym("ldur-d"), alSym("ldr-d"):
		return alNarrow[[]any](alPut(st, alWrap((32 + xavI1(ins))), wt(w)))
	case alSym("ldp-off"):
		return xavA64CspGset(xavA64CspGset(st, xavI1(ins), wt(w)), xavI2(ins), wt(alWrap((w + 8))))
	case alSym("ldp-d-off"):
		return alNarrow[[]any](alPut(alPut(st, alWrap((32 + xavI1(ins))), wt(w)), alWrap((32 + xavI2(ins))), wt(alWrap((w + 8)))))
	default:
		wm := xavA64GprWriteMask(ins)
		fm := xavA64FpDestMask(ins)
		ov := xavA64CspLoadOvTok(alAt(st, 64), w, alWrap((w + alTail(alTail(ls)))), alAt(cx, 2), alAt(cx, 6))
		if alEq(ov, alSym("stale")) {
			return xavA64CspFreshLoop(
				xavA64CspFreshLoop(st, wm, 0, 31, 0, alSym("stale")),
				fm,
				0,
				32,
				32,
				alSym("stale"),
			)
		} else {
			return xavA64CspWriteFresh(st, wm, fm, j, 0, alEq(ov, alSym("dp")))
		}
	}
}

// True when `ins` provably extracts only small non-pointer scalar bits (low <=8-bit mask/bitfield, `clz`, or `crc32c*`).
// local
func xavA64CspNonPtrOpP(ins []any) bool {
	op := alHead(ins)
	if alTruthy(member(
		op,
		[]any{alSym("clz"), alSym("crc32cb"), alSym("crc32ch"), alSym("crc32cw"), alSym("crc32cx")},
	)) {
		return true
	} else if alTruthy(member(op, []any{alSym("and-bm"), alSym("and-bm0")})) {
		return (alEqual(xavI3(ins), 0) &&
			alTruthy(fixnump(xavI4(ins))) &&
			(xavI4(ins) >= 0) &&
			(xavI4(ins) <= 7))
	} else if alTruthy(member(op, []any{alSym("ubfm"), alSym("sbfm")})) {
		return (alTruthy(fixnump(xavI3(ins))) &&
			alTruthy(fixnump(xavI4(ins))) &&
			(xavI3(ins) <= xavI4(ins)) &&
			(alWrap((xavI4(ins) - xavI3(ins))) <= 7))
	} else {
		return nil
	}
}

// Stale any explicit ALU-derived pointer `(dp . N)` in root registers `[r, e)` at a safepoint.
// local
func xavA64CspStaleDpRegs(st []any, r int64, e int64) []any {
	if (r >= e) {
		return st
	} else if (pairp(alAt(st, r)) && alEq(alHead(alAt(st, r)), alSym("dp"))) {
		return xavA64CspStaleDpRegs(alPut(st, r, alSym("stale")), alWrap((r + 1)), e)
	} else {
		return xavA64CspStaleDpRegs(st, alWrap((r + 1)), e)
	}
}

// True when token `x` can hold a GC-managed heap pointer that becomes stale if kept outside roots/GC slots across a
// safepoint (`gcok`, entry root `(e . 19..22)`, a derived pointer `dp`/`(dp . N)`, a `val` token, or a `csel` with any
// such operand).
// local
func xavA64CspStaleTokP(x any, vt map[any]any, raw map[any]any) bool {
	if (alEq(x, alSym("gcok")) || alEq(x, alSym("eroot")) || alTruthy(xavA64CspDpTokP(x))) {
		return true
	} else if (pairp(x) && alEq(alHead(x), alSym("e")) && (alTail(x) >= 19) && (alTail(x) <= 22)) {
		return true
	} else if (pairp(x) && alEq(alHead(x), alSym("csel"))) {
		return (alTruthy(xavA64CspStaleTokP(nth(1, x), vt, raw)) ||
			alTruthy(xavA64CspStaleTokP(nth(2, x), vt, raw)))
	} else {
		return xavA64CspValTokP(x, vt, raw)
	}
}

// Map of label ids defined inside `v[k, ce)` to their instruction index, so cold-tail exit reachability resolves
// internal forward and backward branches.
// local
func xavA64CspColdLbls(v []any, k int64, ce int64, m map[any]any) map[any]any {
	if (k >= ce) {
		return m
	} else if alEq(alHead(alAt(v, k)), alSym("lbl")) {
		return xavA64CspColdLbls(v, alWrap((k + 1)), ce, alPut(m, xavI1(alAt(v, k)), k))
	} else {
		return xavA64CspColdLbls(v, alWrap((k + 1)), ce, m)
	}
}

// Worklist reachability over cold tail `v[j+1, ce)` after a cold safepoint: attaches an `avail` watch for `res-live`
// at every reachable exiting branch (`b`/`bcond`/`cbz`/`cbnz`/`tbz`/`tbnz` outside `[j+1, ce)`), `ret`, `br`, and on
// fallthrough past `ce - 1`, following internal branches in `il` in either direction.
// local
func xavA64CspColdExits(v []any, ce int64, il map[any]any, wl []any, vis map[any]any, resLive []any, w map[any]any) map[any]any {
	if (wl == nil) {
		return w
	} else {
		k := alHead(wl)
		rest := alTail(wl)
		if (k >= ce) {
			wk := alWrap((-2 - alWrap((ce - 1))))
			return xavA64CspColdExits(
				v,
				ce,
				il,
				rest,
				alPut(vis, ce, true),
				resLive,
				func() any { if alHas(vis, ce) { return w }; return alPut(w, wk, alCons(alCons(alSym("avail"), resLive), alMapGetOr(w, wk, nil))) }(),
			)
		} else if alHas(vis, k) {
			return xavA64CspColdExits(v, ce, il, rest, vis, resLive, w)
		} else {
			ins := alAt(v, k)
			op := alHead(ins)
			vis1 := alPut(vis, k, true)
			if alEq(op, alSym("brk")) {
				return xavA64CspColdExits(v, ce, il, rest, vis1, resLive, w)
			} else if alTruthy(member(op, []any{alSym("ret"), alSym("br")})) {
				return xavA64CspColdExits(
					v,
					ce,
					il,
					rest,
					vis1,
					resLive,
					alPut(w, k, alCons(alCons(alSym("avail"), resLive), alMapGetOr(w, k, nil))),
				)
			} else if alTruthy(xavA64CspBrP(ins)) {
				tgt := xavA64CspBrTgt(ins)
				intP := ((!(tgt == nil)) && alHas(il, tgt))
				wl1 := func() any { if alTruthy(intP) { return alCons(alGet(il, tgt), rest) }; return rest }()
				wl2 := func() any { if alTruthy(xavA64CspUncondP(ins)) { return wl1 }; return alCons(alWrap((k + 1)), wl1) }()
				w1 := func() any { if alTruthy(intP) { return w }; return alPut(w, k, alCons(alCons(alSym("avail"), resLive), alMapGetOr(w, k, nil))) }()
				return xavA64CspColdExits(v, ce, il, wl2, vis1, resLive, w1)
			} else {
				return xavA64CspColdExits(v, ce, il, alCons(alWrap((k + 1)), rest), vis1, resLive, w)
			}
		}
	}
}

// Add cold-tail rejoin `avail` watches when safepoint `j` lies inside cold range `(cs ce)` of `(bid, idx)`: every live
// value in `lc` (plus any live result of `res`) must still be held at every exit/rejoin reachable from `j` in `(j, ce)`.
// local
func xavA64CspColdWatch(v []any, cmCold map[any]any, bid int64, idx int64, j int64, lc []any, res []any, lco []any, iv []any, ni int64, al map[any]any, w map[any]any) map[any]any {
	cr := alMapGetOr(cmCold, xavA64CspPk(bid, idx), nil)
	if (!(pairp(cr) && (j >= nth(0, cr)) && (j < nth(1, cr)))) {
		return w
	} else {
		ce := nth(1, cr)
		resLive := xavListFold(
			func(acc []any, r any) []any {
				if (alTruthy(member(r, lco)) || alTruthy(xavA64CspUsedInBlkP(iv, alWrap((idx + 1)), ni, al, r))) {
					return alCons(r, acc)
				} else {
					return acc
				}
			},
			lc,
			res,
		)
		if (resLive == nil) {
			return w
		} else {
			return xavA64CspColdExits(
				v,
				ce,
				xavA64CspColdLbls(v, alWrap((j + 1)), ce, map[any]any{}),
				[]any{alWrap((j + 1))},
				map[any]any{},
				resLive,
				w,
			)
		}
	}
}

// True when canonical root `rt` is read by some AIR instruction in `iv[p, ni)`.
// local
func xavA64CspUsedInBlkP(iv []any, p int64, ni int64, al map[any]any, rt string) bool {
	if (p >= ni) {
		return nil
	} else if alTruthy(xavListFold(
		func(hit bool, nm any) bool {
			return (alTruthy(hit) || alEqual(xavA64CspRoot(al, nm, 16), rt))
		},
		nil,
		xavA64CspUses(alAt(iv, p), nil),
	)) {
		return true
	} else {
		return xavA64CspUsedInBlkP(iv, alWrap((p + 1)), ni, al, rt)
	}
}

// True when `specs` contains any `(k . _)` constant edge-argument spec.
// local
func xavA64CspSpecsHasKP(specs []any) bool {
	if (specs == nil) {
		return nil
	} else if (pairp(alHead(specs)) && alEq(alHead(alHead(specs)), alSym("k"))) {
		return true
	} else {
		return xavA64CspSpecsHasKP(alTail(specs))
	}
}

// True when `csel` operand `op` is a definite wrong operand for `specs`: a constant `(k . _)` or a non-`tag0` GC `val`
// token that does not match any spec in `specs` (ignores imprecise join tokens and `i64`/`tag0` shrink-wrap aliases).
// local
func xavA64CspDefWrongSelOpP(op any, specs []any, gcs map[any]any) bool {
	return (((pairp(op) && alEq(alHead(op), alSym("k"))) ||
			(pairp(xavA64CspTnames(op)) &&
				alTruthy(xavA64CspGcSafeP(op, gcs)) &&
				(!(alTruthy(xavA64CspTag0P(op, gcs)))))) &&
		(!(alTruthy(xavA64CspSelOpOkP(op, specs, gcs)))))
}

// True when some pure-variable `(sl (sel . specs) . _)` entry in `ch` proves `tok` = `(csel op1 op2)` has a definite
// wrong operand (constant or non-`tag0` `val` not in `specs`).
// local
func xavA64CspChainWrongSelP(sl int64, tok any, ch []any, gcs map[any]any) bool {
	if (ch == nil) {
		return nil
	} else if alTruthy(xavA64CspPairsWrongSelP(sl, tok, alHead(ch), gcs)) {
		return true
	} else {
		return xavA64CspChainWrongSelP(sl, tok, alTail(ch), gcs)
	}
}

// True when `pairs` has a pure-variable `(sl (sel . specs) . (w . tp))` entry (where `tp` is a heap-pointer `val` in
// `gcs`, not `tag0`/`b1`, and `specs` has no `(k . _)`) that proves `tok` = `(csel op1 op2)` has a definite wrong operand.
// local
func xavA64CspPairsWrongSelP(sl int64, tok any, pairs []any, gcs map[any]any) bool {
	if (pairs == nil) {
		return nil
	} else if (alTruthy(fixnump(alHead(alHead(pairs)))) &&
		(alHead(alHead(pairs)) == sl) &&
		pairp(alHead(alTail(alHead(pairs)))) &&
		alEq(alHead(alHead(alTail(alHead(pairs)))), alSym("sel")) &&
		pairp(alTail(alTail(alHead(pairs)))) &&
		alEq(alMapGetOr(gcs, alTail(alTail(alTail(alHead(pairs)))), nil), true) &&
		alTruthy(func() any {
			specs := alTail(alHead(alTail(alHead(pairs))))
			return alAnd(
				(!alTruthy(xavA64CspSpecsHasKP(specs))),
				func() any {
					return alAnd(
						(!(alTruthy(xavA64CspSelMatchP(tok, specs, gcs)))),
						func() any {
							return alOr(
								xavA64CspDefWrongSelOpP(nth(1, tok), specs, gcs),
								func() any {
									return xavA64CspDefWrongSelOpP(nth(2, tok), specs, gcs)
								},
							)
						},
					)
				},
			)
		}())) {
		return true
	} else {
		return xavA64CspPairsWrongSelP(sl, tok, alTail(pairs), gcs)
	}
}

// Clobber register `sl` in `r0` if predecessor `p`'s last non-branch instruction is `(csel sl ...)` for a pure-variable
// heap-`val` `(sl (sel . specs) . (w . tp))` merge edge in `ch` and pre-rename `o1[sl]` holds a `(csel ...)` with a
// definite wrong operand.
// local
func xavA64CspBadSelClob(o1 []any, r0 []any, v []any, cfg []any, p int64, ch []any, gcs map[any]any) []any {
	ps := alAt(alAt(cfg, 0), p)
	pe := alAt(alAt(cfg, 1), p)
	k := func() any { if ((pe > ps) && alTruthy(xavA64CspBrP(alAt(v, alWrap((pe - 1)))))) { return alWrap((pe - 2)) }; return alWrap((pe - 1)) }()
	ins := func() any { if (k >= ps) { return alAt(v, k) }; return nil }()
	if (pairp(ins) &&
		alEq(alHead(ins), alSym("csel")) &&
		alTruthy(fixnump(xavI1(ins))) &&
		(xavI1(ins) >= 0) &&
		(xavI1(ins) < 31)) {
		sl := xavI1(ins)
		tok := alAt(o1, sl)
		if (pairp(tok) &&
			alEq(alHead(tok), alSym("csel")) &&
			alTruthy(xavA64CspChainWrongSelP(sl, tok, ch, gcs))) {
			return alNarrow[[]any](alPut(r0, sl, alSym("clob")))
		} else {
			return r0
		}
	} else {
		return r0
	}
}

// Propagate known constant machine words from `cm` to block parameters whose incoming edge arguments all resolve to the
// exact same fixnum constant `K` (2 sweeps via prebuilt incoming-edge map).
// local
func xavA64CspConstPhis(af []any, cm map[any]any) map[any]any {
	pm := xavA64CspInEdgesMap(alAt(af, 7), 0, alAt(af, 6), map[any]any{})
	return xavA64CspConstPhisSweep(
		af,
		pm,
		xavA64CspConstPhisSweep(af, pm, cm, 0, alAt(af, 6)),
		0,
		alAt(af, 6),
	)
}

// One sweep of xav-a64-csp-const-phis over blocks `[bi, nb)`.
// local
func xavA64CspConstPhisSweep(af []any, pm map[any]any, cm map[any]any, bi int64, nb int64) map[any]any {
	if (bi >= nb) {
		return cm
	} else {
		ps := alAt(alAt(alAt(af, 10), bi), 2)
		ies := alMapGetOr(pm, bi, nil)
		return xavA64CspConstPhisSweep(
			af,
			pm,
			func() any { if ((ps == nil) || (ies == nil)) { return cm }; return xavA64CspConstBlkPhis(ies, cm, ps, 0) }(),
			alWrap((bi + 1)),
			nb,
		)
	}
}

// Check each block parameter of `ps` at index `pi` against incoming edge-arg lists `ies`: if all non-self incoming args
// map to the same fixnum constant `K` in `cm`, bind the parameter to `K` in `cm`.
// local
func xavA64CspConstBlkPhis(ies []any, cm map[any]any, ps []any, pi int64) map[any]any {
	if (ps == nil) {
		return cm
	} else {
		pnm := alHead(alHead(ps))
		cm1 := func() any {
			if alHas(cm, pnm) {
				return cm
			} else {
				kw := xavListFold(
					func(acc any, as any) any {
						if alEq(acc, alSym("bad")) {
							return alSym("bad")
						} else {
							a := func() any { if (pairp(as) && (pi < xavListLen(as))) { return nth(pi, as) }; return nil }()
							an := func() any { if symbolp(a) { return alStr(a) }; return "" }()
							v := func() any { if symbolp(a) { return alMapGetOr(cm, an, nil) }; return nil }()
							if alEqual(an, pnm) {
								return acc
							} else if (!alTruthy(fixnump(v))) {
								return alSym("bad")
							} else if alEq(acc, alSym("none")) {
								return v
							} else if (acc == v) {
								return acc
							} else {
								return alSym("bad")
							}
						}
					},
					alSym("none"),
					ies,
				)
				if alTruthy(fixnump(kw)) {
					return alPut(cm, pnm, kw)
				} else {
					return cm
				}
			}
		}()
		return xavA64CspConstBlkPhis(ies, cm1, alTail(ps), alWrap((pi + 1)))
	}
}

// Exact tagged machine word of a constant AIR instruction `pi` (`(h.const (i N))` -> `N << 3`, `nil` -> `7`, `t` ->
// `15`), or `t` for any other constant.
// local
func xavA64CspConstWord(pi []any) any {
	if (alEqual(nth(1, pi), "h.const") && pairp(nth(2, pi))) {
		arg := nth(0, nth(2, pi))
		if (pairp(arg) && alEqual(xavA64CspHead(arg), "i") && alTruthy(fixnump(nth(1, arg)))) {
			return alWrap(alShl(nth(1, arg), 3))
		} else if (arg == nil) {
			return 7
		} else if alEq(arg, true) {
			return 15
		} else {
			return true
		}
	} else {
		return true
	}
}

// True when AIR instruction `pi` produces a tag-000 word (`(l.shl _ (i k))` with `k >= 3`, or `(l.and _ (i -8))`).
// local
func xavA64CspAirTag0P(pi []any) bool {
	op := nth(1, pi)
	args := nth(2, pi)
	return (pairp(args) &&
		(xavListLen(args) == 2) &&
		pairp(nth(1, args)) &&
		alEqual(xavA64CspHead(nth(1, args)), "i") &&
		alTruthy(fixnump(nth(1, nth(1, args)))) &&
		((alEqual(op, "l.shl") && (nth(1, nth(1, args)) >= 3)) ||
			(alEqual(op, "l.and") && ((nth(1, nth(1, args)) & 7) == 0))))
}

// Propagate tag-000 (`b1`) through pure integer arithmetic and block parameters (phis whose non-self incoming args are
// all tag-000) in `af`, `rounds` sweeps.
// local
func xavA64CspTag0Prop(af []any, eqv map[any]any, m map[any]any, rounds int64) map[any]any {
	pm := xavA64CspInEdgesMap(alAt(af, 7), 0, alAt(af, 6), map[any]any{})
	return xavA64CspTag0PropLoop(af, eqv, pm, m, rounds)
}

// Build map `target-bid -> list of incoming edge-arg lists` in O(nb + E).
// local
func xavA64CspInEdgesMap(succs []any, u int64, nb int64, pm map[any]any) map[any]any {
	if (u >= nb) {
		return pm
	} else {
		return xavA64CspInEdgesMap(
			succs,
			alWrap((u + 1)),
			nb,
			xavListFold(
				func(m map[any]any, e any) map[any]any {
					return alNarrow[map[any]any](alPut(m, alHead(e), alCons(alTail(e), alMapGetOr(m, alHead(e), nil))))
				},
				pm,
				alAt(succs, u),
			),
		)
	}
}

// Sweep loop of xav-a64-csp-tag0-prop with prebuilt incoming-edge map `pm`.
// local
func xavA64CspTag0PropLoop(af []any, eqv map[any]any, pm map[any]any, m map[any]any, rounds int64) map[any]any {
	if (rounds <= 0) {
		return m
	} else {
		m1 := xavListFold(
			func(acc map[any]any, b any) map[any]any {
				return xavListFold(
					func(m2 map[any]any, pi []any) map[any]any {
						if (pairp(nth(0, pi)) && pairp(alHead(nth(0, pi))) && alTruthy(xavA64CspAirTag0OpP(pi, eqv, m2))) {
							return alNarrow[map[any]any](alPut(m2, xavA64CspRoot(eqv, alHead(alHead(nth(0, pi))), 16), alSym("tag0")))
						} else {
							return m2
						}
					},
					acc,
					alAt(b, 3),
				)
			},
			m,
			alAt(af, 1),
		)
		m2 := xavA64CspTag0Phis(af, eqv, pm, m1, 0, alAt(af, 6))
		return xavA64CspTag0PropLoop(af, eqv, pm, m2, alWrap((rounds - 1)))
	}
}

// Mark every block parameter of blocks `[bi, nb)` in `af` whose incoming edge arguments (ignoring self-edges) are all
// proven tag-000 under `eqv` and `m` as `b1`.
// local
func xavA64CspTag0Phis(af []any, eqv map[any]any, pm map[any]any, m map[any]any, bi int64, nb int64) map[any]any {
	if (bi >= nb) {
		return m
	} else {
		ps := alAt(alAt(alAt(af, 10), bi), 2)
		ies := alMapGetOr(pm, bi, nil)
		return xavA64CspTag0Phis(
			af,
			eqv,
			pm,
			func() any { if ((ps == nil) || (ies == nil)) { return m }; return xavA64CspTag0BlkPhis(eqv, ies, m, ps, 0) }(),
			alWrap((bi + 1)),
			nb,
		)
	}
}

// Check each block parameter at index `pi` against incoming edge-arg lists `ies` and mark its canonical root as `b1`
// when all non-self incoming args are tag-000.
// local
func xavA64CspTag0BlkPhis(eqv map[any]any, ies []any, m map[any]any, ps []any, pi int64) map[any]any {
	if (ps == nil) {
		return m
	} else {
		pnm := xavA64CspRoot(eqv, alHead(alHead(ps)), 16)
		m1 := func() any {
			if alEq(alMapGetOr(m, pnm, nil), alSym("tag0")) {
				return m
			} else {
				ok := xavListFold(
					func(acc bool, as any) bool {
						if (!alTruthy(acc)) {
							return nil
						} else {
							a := func() any { if (pairp(as) && (pi < xavListLen(as))) { return nth(pi, as) }; return nil }()
							ar := func() any { if symbolp(a) { return xavA64CspRoot(eqv, alStr(a), 16) }; return "" }()
							return ((symbolp(a) && alEqual(ar, pnm)) || alTruthy(xavA64CspArgTag0P(a, eqv, m)))
						}
					},
					true,
					ies,
				)
				if alTruthy(ok) {
					return alPut(m, pnm, alSym("tag0"))
				} else {
					return m
				}
			}
		}()
		return xavA64CspTag0BlkPhis(eqv, ies, m1, alTail(ps), alWrap((pi + 1)))
	}
}

// True when AIR operand `a` is proven tag-000 under `eqv` and `m` (an `(i k)` multiple of 8, or a `tag0`-marked var).
// local
func xavA64CspArgTag0P(a any, eqv map[any]any, m map[any]any) bool {
	if (pairp(a) && alEqual(xavA64CspHead(a), "i") && alTruthy(fixnump(nth(1, a)))) {
		return ((nth(1, a) & 7) == 0)
	} else if symbolp(a) {
		return alEq(alMapGetOr(m, xavA64CspRoot(eqv, alStr(a), 16), nil), alSym("tag0"))
	} else {
		return nil
	}
}

// True when AIR instruction `pi` produces a tag-000 word given known tag-000 map `m`.
// local
func xavA64CspAirTag0OpP(pi []any, eqv map[any]any, m map[any]any) bool {
	op := nth(1, pi)
	args := nth(2, pi)
	if alTruthy(xavA64CspAirTag0P(pi)) {
		return true
	} else if (!(pairp(args) && (xavListLen(args) == 2))) {
		return nil
	} else if alTruthy(member(op, []any{"l.add", "l.sub", "l.add.ovf", "l.sub.ovf", "l.or", "l.xor"})) {
		return (alTruthy(xavA64CspArgTag0P(nth(0, args), eqv, m)) &&
			alTruthy(xavA64CspArgTag0P(nth(1, args), eqv, m)))
	} else if alEqual(op, "l.mul") {
		return (alTruthy(xavA64CspArgTag0P(nth(0, args), eqv, m)) ||
			alTruthy(xavA64CspArgTag0P(nth(1, args), eqv, m)))
	} else {
		return nil
	}
}

// If block `b` has a single AIR predecessor `p` (from `af[7]`) that has a direct edge to `bid`, return `p -> bid`'s
// rename chain, else nil (handles a peephole hoisting an instruction from `b` ahead of `p`'s branch to `bid`).
// local
func xavA64CspPredEdgeRen(ax []any, b int64, bid int64) []any {
	if (b == bid) {
		return nil
	} else {
		af := alAt(ax, 0)
		nb := alAt(af, 6)
		ps := xavA64CspAirPreds(alAt(af, 7), b, 0, nb, nil)
		if (pairp(ps) && (alTail(ps) == nil)) {
			es := alAt(alAt(af, 7), alHead(ps))
			if pairp(xavA64CspAlist(bid, es)) {
				return []any{xavA64CspEdgesRen(ax, es, bid)}
			} else {
				panic("non-exhaustive")
			}
		} else {
			panic("non-exhaustive")
		}
	}
}

// AIR predecessor block ids of `target` in `succs[i, nb)`, onto `acc`.
// local
func xavA64CspAirPreds(succs []any, target int64, i int64, nb int64, acc []any) []any {
	if (i >= nb) {
		return acc
	} else if pairp(xavA64CspAlist(target, alAt(succs, i))) {
		return xavA64CspAirPreds(succs, target, alWrap((i + 1)), nb, alCons(i, acc))
	} else {
		return xavA64CspAirPreds(succs, target, alWrap((i + 1)), nb, acc)
	}
}

// True when `(str-x 16 31 0)` at `j` is the backend's 6-instruction far-offset scratch-save sequence
// `(sub-i 31 31 16); (str-x 16 31 0); (sub-i/sub-i12 16 29 ...); (str-x _ 16 0); (ldr-x 16 31 0); (add-i 31 31 16)`.
// local
func xavA64CspFarX16SaveP(v []any, j int64) bool {
	n := alLen(v)
	return ((j > 0) &&
		(alWrap((j + 4)) < n) &&
		alEqual(alAt(v, alWrap((j - 1))), []any{alSym("sub-i"), 31, 31, 16}) &&
		alEqual(alAt(v, j), []any{alSym("str-x"), 16, 31, 0}) &&
		alTruthy(member(alHead(alAt(v, alWrap((j + 1)))), []any{alSym("sub-i"), alSym("sub-i12")})) &&
		alEqual(xavI1(alAt(v, alWrap((j + 1)))), 16) &&
		alEqual(xavI2(alAt(v, alWrap((j + 1)))), 29) &&
		alTruthy(member(
			alHead(alAt(v, alWrap((j + 2)))),
			[]any{
				alSym("str-x"),
				alSym("stur-x"),
				alSym("str-d"),
				alSym("stur-d"),
				alSym("str-w"),
				alSym("stur-w"),
				alSym("str-b"),
				alSym("stur-b"),
				alSym("str-h"),
				alSym("stur-h"),
			},
		)) &&
		alEqual(xavI2(alAt(v, alWrap((j + 2)))), 16) &&
		alEqual(alAt(v, alWrap((j + 3))), []any{alSym("ldr-x"), 16, 31, 0}) &&
		alEqual(alAt(v, alWrap((j + 4))), []any{alSym("add-i"), 31, 31, 16}))
}

// True when `(ldr-x 16 31 0)` at `j` is the matching scratch reload of xav-a64-csp-far-x16-save-p.
// local
func xavA64CspFarX16ReloadP(v []any, j int64) bool {
	return ((j >= 3) && alTruthy(xavA64CspFarX16SaveP(v, alWrap((j - 3)))))
}

// State after a load `ins` at `j` through an unknown-offset frame base `fpu`: never propagates `fpu` to the loaded
// word; propagates `stale` if any tracked frame slot (< 1000000) is stale, `(dp . j)` if any is pointer-bearing, else fresh.
// local
func xavA64CspStepFpuLoad(st []any, ins []any, j int64, cx []any) []any {
	wm := xavA64GprWriteMask(ins)
	fmD := xavA64FpDestMask(ins)
	ov := alMapFold(func(acc any, k int64, t1 any) any {
		if (alEq(acc, alSym("stale")) || (k >= 1000000)) {
			return acc
		} else if alEq(t1, alSym("stale")) {
			return alSym("stale")
		} else if alTruthy(xavA64CspPtrSrcP(t1, alAt(cx, 2), alAt(cx, 6))) {
			return alSym("dp")
		} else {
			return acc
		}
	}, nil, alAt(st, 64))
	if alEq(ov, alSym("stale")) {
		return xavA64CspFreshLoop(
			xavA64CspFreshLoop(st, wm, 0, 31, 0, alSym("stale")),
			fmD,
			0,
			32,
			32,
			alSym("stale"),
		)
	} else {
		return xavA64CspWriteFresh(st, wm, fmD, j, 0, alEq(ov, alSym("dp")))
	}
}

// `'clob` or `'stale` if any 8-byte TC extra-argument word overlapping `[lo, hi)` holds it, else nil.
// local
func xavA64CspTcOvTok(fm map[any]any, lo int64, hi int64, def_2 any) any {
	if (lo >= hi) {
		return nil
	} else {
		k := xavA64CspTcKey((lo & -8))
		t1 := func() any { if (k >= 0) { return alMapGetOr(fm, k, def_2) }; return nil }()
		rest := xavA64CspTcOvTok(fm, alWrap(((lo & -8) + 8)), hi, def_2)
		if (alEq(t1, alSym("clob")) || alEq(rest, alSym("clob"))) {
			return alSym("clob")
		} else if (alEq(t1, alSym("stale")) || alEq(rest, alSym("stale"))) {
			return alSym("stale")
		} else {
			return nil
		}
	}
}

// State after a load `ins` at `j` from the thread-context extra-argument area `[x28 + 512 .. 8704)`: reads tracked TC
// words or the post-call TC default at key 1000000 (`stale` / `clob` after a call, `unk` before).
// local
func xavA64CspStepTcLoad(st []any, ins []any, j int64, lo int64, hi int64) []any {
	op := alHead(ins)
	fm := alAt(st, 64)
	def_2 := alMapGetOr(fm, 1000000, alSym("unk"))
	k := xavA64CspTcKey(lo)
	if (alTruthy(member(op, []any{alSym("ldr-x"), alSym("ldur-x"), alSym("ldar-x"), alSym("ldaxr-x")})) &&
		(k >= 0)) {
		return xavA64CspGset(st, xavI1(ins), alMapGetOr(fm, k, def_2))
	} else if (alTruthy(member(op, []any{alSym("ldr-d"), alSym("ldur-d")})) && (k >= 0)) {
		return alNarrow[[]any](alPut(st, alWrap((32 + xavI1(ins))), alMapGetOr(fm, k, def_2)))
	} else if (alEq(op, alSym("ldp-off")) && (k >= 0)) {
		return xavA64CspGset(
			xavA64CspGset(st, xavI1(ins), alMapGetOr(fm, k, def_2)),
			xavI2(ins),
			alMapGetOr(fm, alWrap((k + 8)), def_2),
		)
	} else if (alEq(op, alSym("ldp-d-off")) && (k >= 0)) {
		return alNarrow[[]any](alPut(alPut(st, alWrap((32 + xavI1(ins))), alMapGetOr(fm, k, def_2)), alWrap((32 + xavI2(ins))), alMapGetOr(fm, alWrap((k + 8)), def_2)))
	} else {
		wm := xavA64GprWriteMask(ins)
		fmD := xavA64FpDestMask(ins)
		ov := xavA64CspTcOvTok(fm, lo, hi, def_2)
		if alTruthy(member(ov, []any{alSym("clob"), alSym("stale")})) {
			return xavA64CspFreshLoop(xavA64CspFreshLoop(st, wm, 0, 31, 0, ov), fmD, 0, 32, 32, ov)
		} else {
			return xavA64CspWriteFresh(st, wm, fmD, j, 0, nil)
		}
	}
}

// True for a thread-context address token `(tc . OFF)` or `tcu`.
// local
func xavA64CspTcTokP(x any) bool {
	return (alEq(x, alSym("tcu")) || (pairp(x) && alEq(alHead(x), alSym("tc"))))
}

// True when a GPR of mask `m` (from `r`) holds a thread-context address token.
// local
func xavA64CspMaskTcP(st []any, m int64, r int64) bool {
	if (r >= 31) {
		return nil
	} else if ((!((m & xavBit(r)) == 0)) && alTruthy(xavA64CspTcTokP(alAt(st, r)))) {
		return true
	} else {
		return xavA64CspMaskTcP(st, m, alWrap((r + 1)))
	}
}

// True when register `r` (`sp-p`: 31 is sp, else xzr) or its token in `st` is a frame, stack, or TC address.
// local
func xavA64CspAddrRegP(st []any, r any, spP bool) bool {
	return (alTruthy(fixnump(r)) &&
		((r == 29) ||
			(r == 28) ||
			(alTruthy(spP) && (r == 31)) ||
			alTruthy(func() any {
				t1 := xavA64CspGtok(st, r, spP)
				return alOr(xavA64CspFrameTokP(t1), func() any { return xavA64CspTcTokP(t1) })
			}())))
}

// Diagnostic when a register-offset (`ldr-r*`/`str-r*`) or atomic store (`stlr-*`/`stlxr-*`/LSE) instruction uses a
// frame, stack, or thread-context address register, or nil.
// local
func xavA64CspDynAddrErr(st []any, ins []any, j int64) *string {
	di := xavA64DynIndex(ins)
	dsb := xavA64DynStoreBase(ins)
	if ((di >= 0) &&
		(alTruthy(xavA64CspAddrRegP(st, xavI2(ins), true)) || alTruthy(xavA64CspAddrRegP(st, di, nil)))) {
		return alCat("@", alStr(j), ": register-offset memory access through frame/stack/TC")
	} else if ((dsb >= 0) && (di < 0) && alTruthy(xavA64CspAddrRegP(st, dsb, true))) {
		return alCat("@", alStr(j), ": atomic store through frame/stack/TC")
	} else {
		return nil
	}
}

// Drop tracked TC extra-argument keys in `[512, 8704)` whose 8-byte word overlaps `[lo, hi)`.
// local
func xavA64CspTcDropOv(fm map[any]any, lo int64, hi int64) map[any]any {
	if (lo >= hi) {
		return fm
	} else {
		k := xavA64CspTcKey((lo & -8))
		return xavA64CspTcDropOv(
			func() any { if ((k >= 0) && alHas(fm, k)) { return alDel(fm, k) }; return fm }(),
			alWrap(((lo & -8) + 8)),
			hi,
		)
	}
}

// State after a store `ins` to the thread-context extra-argument area `[x28 + lo .. hi)` overlapping `[512, 8704)`:
// tracks 8-byte X/D words (single and pair) and drops overlapped TC keys on partial or other stores.
// local
func xavA64CspStepTcStore(st []any, ins []any, lo int64, hi int64) []any {
	op := alHead(ins)
	fm := alAt(st, 64)
	k := xavA64CspTcKey(lo)
	k2 := xavA64CspTcKey(alWrap((lo + 8)))
	return alNarrow[[]any](alPut(st, 64, func() any {
		if (alTruthy(member(op, []any{alSym("str-x"), alSym("stur-x")})) && (k >= 0)) {
			return alPut(fm, k, xavA64CspGtok(st, xavI1(ins), nil))
		} else if (alTruthy(member(op, []any{alSym("str-d"), alSym("stur-d")})) && (k >= 0)) {
			return alPut(fm, k, alAt(st, alWrap((32 + xavI1(ins)))))
		} else if (alEq(op, alSym("stp-off")) && (k >= 0)) {
			m1 := alPut(fm, k, xavA64CspGtok(st, xavI1(ins), nil))
			if (k2 >= 0) {
				return alPut(m1, k2, xavA64CspGtok(st, xavI2(ins), nil))
			} else {
				return m1
			}
		} else if (alEq(op, alSym("stp-d-off")) && (k >= 0)) {
			m1 := alPut(fm, k, alAt(st, alWrap((32 + xavI1(ins)))))
			if (k2 >= 0) {
				return alPut(m1, k2, alAt(st, alWrap((32 + xavI2(ins)))))
			} else {
				return m1
			}
		} else {
			return xavA64CspTcDropOv(fm, lo, hi)
		}
	}()))
}

// State after a load `ins` at `j` through an unknown-offset TC base `tcu`: propagates `clob`/`stale` if the post-call
// TC default or any tracked TC word (`>= 1000000`) holds it, else fresh.
// local
func xavA64CspStepTcuLoad(st []any, ins []any, j int64) []any {
	wm := xavA64GprWriteMask(ins)
	fmD := xavA64FpDestMask(ins)
	ov := alMapFold(func(acc any, k int64, t1 any) any {
		if (alEq(acc, alSym("clob")) || (k < 1000000)) {
			return acc
		} else if alEq(t1, alSym("clob")) {
			return alSym("clob")
		} else if alEq(t1, alSym("stale")) {
			return alSym("stale")
		} else {
			return acc
		}
	}, nil, alAt(st, 64))
	if alTruthy(member(ov, []any{alSym("clob"), alSym("stale")})) {
		return xavA64CspFreshLoop(xavA64CspFreshLoop(st, wm, 0, 31, 0, ov), fmD, 0, 32, 32, ov)
	} else {
		return xavA64CspWriteFresh(st, wm, fmD, j, 0, nil)
	}
}

// Memory and generic instructions of xav-a64-csp-step-raw: frame stores and loads through a frame address base, the
// 8-byte words of the thread-context extra-argument area (`[x28 + 512 ..]`, kept in the frame map under
// xav-a64-csp-tc-key until a call), register-offset and unknown-base frame/TC accesses, any other write fresh.
// local
func xavA64CspStepMem(st []any, ins []any, j int64, cx []any) []any {
	ss := xavA64CspStoreSpan(ins)
	ls := func() any { if pairp(ss) { return nil }; return xavA64CspLoadSpan(ins) }()
	bt := func() any {
		if pairp(ss) {
			return xavA64CspGtok(st, alHead(ss), true)
		} else if pairp(ls) {
			return xavA64CspGtok(st, alHead(ls), true)
		} else {
			return nil
		}
	}()
	fo := func() any { if (pairp(bt) && alEq(alHead(bt), alSym("f"))) { return alTail(bt) }; return nil }()
	tco := func() any {
		if (pairp(bt) && alEq(alHead(bt), alSym("tc"))) {
			return alTail(bt)
		} else if ((pairp(ss) && alEqual(alHead(ss), 28)) || (pairp(ls) && alEqual(alHead(ls), 28))) {
			return 0
		} else {
			return nil
		}
	}()
	di := xavA64DynIndex(ins)
	if ((di >= 0) &&
		(alTruthy(xavA64CspAddrRegP(st, xavI2(ins), true)) || alTruthy(xavA64CspAddrRegP(st, di, nil)))) {
		return xavA64CspFreshLoop(
			xavA64CspFreshLoop(st, xavA64GprWriteMask(ins), 0, 31, 0, alSym("stale")),
			xavA64FpDestMask(ins),
			0,
			32,
			32,
			alSym("stale"),
		)
	} else if (pairp(ss) && alTruthy(fixnump(fo))) {
		return xavA64CspStepStore(st, ins, j, fo, cx)
	} else if (pairp(ss) &&
		alTruthy(fixnump(tco)) &&
		(alWrap((tco + alHead(alTail(ss)))) < 8704) &&
		(alWrap((tco + alTail(alTail(ss)))) > 512)) {
		return xavA64CspStepTcStore(
			st,
			ins,
			alWrap((tco + alHead(alTail(ss)))),
			alWrap((tco + alTail(alTail(ss)))),
		)
	} else if (pairp(ls) &&
		alTruthy(fixnump(tco)) &&
		(alWrap((tco + alHead(alTail(ls)))) < 8704) &&
		(alWrap((tco + alWrap((alHead(alTail(ls)) + alTail(alTail(ls)))))) > 512)) {
		return xavA64CspStepTcLoad(
			st,
			ins,
			j,
			alWrap((tco + alHead(alTail(ls)))),
			alWrap((tco + alWrap((alHead(alTail(ls)) + alTail(alTail(ls)))))),
		)
	} else if pairp(ss) {
		if (alEq(bt, alSym("fpu")) && (!(alEqual(ins, []any{alSym("str-x"), 16, 31, 0})))) {
			return alNarrow[[]any](alPut(st, 64, map[any]any{}))
		} else {
			return st
		}
	} else if (pairp(ls) && alTruthy(fixnump(fo))) {
		return xavA64CspStepLoad(st, ins, j, fo, cx)
	} else if (pairp(ls) && alEq(bt, alSym("fpu"))) {
		return xavA64CspStepFpuLoad(st, ins, j, cx)
	} else if (pairp(ls) && alEq(bt, alSym("tcu"))) {
		return xavA64CspStepTcuLoad(st, ins, j)
	} else if alTruthy(xavA64CspCloEnvLoadP(st, ins)) {
		return xavA64CspGset(st, xavI1(ins), alSym("gcok"))
	} else {
		src := xavA64GprValReadMask(ins)
		fsrc := xavA64FpSrcMask(ins)
		return xavA64CspWriteFresh(
			st,
			xavA64GprWriteMask(ins),
			xavA64FpDestMask(ins),
			j,
			func() any { if pairp(ls) { return 0 }; return src }(),
			alAnd(
				(!alTruthy(xavA64CspNonPtrOpP(ins))),
				func() any {
					return alOr(
						xavA64CspMaskPtrP(st, src, 0, alAt(cx, 2), alAt(cx, 6)),
						func() any {
							return xavA64CspFpMaskPtrP(st, fsrc, 0, alAt(cx, 2), alAt(cx, 6))
						},
					)
				},
			),
		)
	}
}

// State after `stp-pre rt1 rt2 base imm`: canonical frame prologue `(stp-pre 29 30 31 -2)` resets the frame map,
// keeping TC words; any other `stp-pre` computes `new-base = tadd(base, imm*8)`, records the stored pair into the
// frame map (for `(f . o)`), drops the frame map on `fpu`, or tracks TC extra-arg words for `(tc . o)` / `x28`, then
// writes `new-base` back into `base`.
// local
func xavA64CspStepStpPre(st []any, ins []any) []any {
	if alEqual(ins, []any{alSym("stp-pre"), 29, 30, 31, -2}) {
		return alNarrow[[]any](alPut(alPut(alPut(st, 31, alSym("unk")), 64, xavA64CspTcWords(alAt(st, 64))), 65, alSym("undef")))
	} else {
		base := xavI3(ins)
		off := alWrap((8 * xavI4(ins)))
		nb := xavA64CspTadd(xavA64CspGtok(st, base, true), off, alSym("unk"))
		t1 := xavA64CspGtok(st, xavI1(ins), nil)
		t2 := xavA64CspGtok(st, xavI2(ins), nil)
		tco := func() any {
			if (pairp(nb) && alEq(alHead(nb), alSym("tc"))) {
				return alTail(nb)
			} else if alEqual(base, 28) {
				return off
			} else {
				return nil
			}
		}()
		s1 := func() any {
			if (pairp(nb) && alEq(alHead(nb), alSym("f"))) {
				lo := alTail(nb)
				return alPut(st, 64, xavA64CspFmStore(
					alAt(st, 64),
					lo,
					alWrap((lo + 16)),
					[]any{alCons(lo, t1), alCons(alWrap((lo + 8)), t2)},
				))
			} else if alEq(nb, alSym("fpu")) {
				return alPut(st, 64, map[any]any{})
			} else if (alTruthy(fixnump(tco)) && (tco < 8704) && (alWrap((tco + 16)) > 512)) {
				fm := alAt(st, 64)
				k1 := xavA64CspTcKey(tco)
				k2 := xavA64CspTcKey(alWrap((tco + 8)))
				m1 := func() any { if (k1 >= 0) { return alPut(fm, k1, t1) }; return fm }()
				return alPut(st, 64, func() any { if (k2 >= 0) { return alPut(m1, k2, t2) }; return m1 }())
			} else {
				return st
			}
		}()
		if alEqual(base, 31) {
			return alNarrow[[]any](alPut(s1, 31, nb))
		} else if (alTruthy(fixnump(base)) && (base >= 0) && (base < 31)) {
			return xavA64CspGset(s1, base, nb)
		} else {
			return s1
		}
	}
}

// State after `ldp-post rt1 rt2 base imm`: canonical epilogue `(ldp-post 29 30 31 2)` resets the frame map, keeping TC
// words; any other `ldp-post` reads `base` before writeback, loads `rt1`/`rt2` from the tracked frame/TC words (or via
// `fpu`/`tcu` load semantics so post-safepoint pops propagate `stale`/`clob`), and writes `tadd(base, imm*8)` to `base`.
// local
func xavA64CspStepLdpPost(st []any, ins []any, j int64, cx []any) []any {
	if alEqual(ins, []any{alSym("ldp-post"), 29, 30, 31, 2}) {
		return alNarrow[[]any](alPut(alPut(alPut(alPut(alPut(st, 29, alCons(alSym("f"), 0)), 30, alCons(alSym("i"), j)), 31, alSym("unk")), 64, xavA64CspTcWords(alAt(st, 64))), 65, alSym("unk")))
	} else {
		base := xavI3(ins)
		off := alWrap((8 * xavI4(ins)))
		b := xavA64CspGtok(st, base, true)
		nb := xavA64CspTadd(b, off, alSym("unk"))
		r1 := xavI1(ins)
		r2 := xavI2(ins)
		tco := func() any {
			if (pairp(b) && alEq(alHead(b), alSym("tc"))) {
				return alTail(b)
			} else if alEqual(base, 28) {
				return 0
			} else {
				return nil
			}
		}()
		s1 := func() any {
			if (pairp(b) && alEq(alHead(b), alSym("f"))) {
				w := alTail(b)
				fm := alAt(st, 64)
				def_2 := alAt(st, 65)
				return xavA64CspGset(
					xavA64CspGset(st, r1, alMapGetOr(fm, w, def_2)),
					r2,
					alMapGetOr(fm, alWrap((w + 8)), def_2),
				)
			} else if alEq(b, alSym("fpu")) {
				return xavA64CspStepFpuLoad(st, ins, j, cx)
			} else if (alTruthy(fixnump(tco)) && (tco < 8704) && (alWrap((tco + 16)) > 512)) {
				fm := alAt(st, 64)
				def_2 := alMapGetOr(fm, 1000000, alSym("unk"))
				k1 := xavA64CspTcKey(tco)
				k2 := xavA64CspTcKey(alWrap((tco + 8)))
				return xavA64CspGset(
					xavA64CspGset(
						st,
						r1,
						func() any { if (k1 >= 0) { return alMapGetOr(fm, k1, def_2) }; return alCons(alSym("i"), j) }(),
					),
					r2,
					func() any { if (k2 >= 0) { return alMapGetOr(fm, k2, def_2) }; return alCons(alSym("i"), j) }(),
				)
			} else if alEq(b, alSym("tcu")) {
				return xavA64CspStepTcuLoad(st, ins, j)
			} else if alEqual(base, 31) {
				return xavA64CspStepFpuLoad(st, ins, j, cx)
			} else {
				return xavA64CspWriteFresh(st, xavA64GprWriteMask(ins), 0, j, 0, nil)
			}
		}()
		if alEqual(base, 31) {
			return alNarrow[[]any](alPut(s1, 31, nb))
		} else if (alTruthy(fixnump(base)) && (base >= 0) && (base < 31)) {
			return xavA64CspGset(s1, base, nb)
		} else {
			return s1
		}
	}
}

// Diagnostic for non-canonical `stp-pre` / `ldp-post` through an unknown-offset frame (`fpu`) or TC (`tcu`) base, or
// a non-canonical `ldp-post` reading an uninitialized frame slot below `x29`, or nil.
// local
func xavA64CspPpErr(st []any, ins []any, j int64, nn int64) *string {
	op := alHead(ins)
	if (alEq(op, alSym("stp-pre")) && (!(alEqual(ins, []any{alSym("stp-pre"), 29, 30, 31, -2})))) {
		nb := xavA64CspTadd(xavA64CspGtok(st, xavI3(ins), true), alWrap((8 * xavI4(ins))), alSym("unk"))
		if alEq(nb, alSym("fpu")) {
			return alCat("@", alStr(j), ": store through an x29-derived register of unknown offset")
		} else if alEq(nb, alSym("tcu")) {
			return alCat("@", alStr(j), ": store through a thread-context register of unknown offset")
		} else {
			return nil
		}
	} else if (alEq(op, alSym("ldp-post")) && (!(alEqual(ins, []any{alSym("ldp-post"), 29, 30, 31, 2})))) {
		b := xavA64CspGtok(st, xavI3(ins), true)
		if (alEq(b, alSym("fpu")) && (!(alEqual(ins, []any{alSym("ldp-post"), 9, 30, 31, 2})))) {
			return alCat("@", alStr(j), ": load through an x29-derived register of unknown offset")
		} else if alEq(b, alSym("tcu")) {
			return alCat("@", alStr(j), ": load through a thread-context register of unknown offset")
		} else if (pairp(b) &&
			alEq(alHead(b), alSym("f")) &&
			(alTail(b) < 0) &&
			(alEq(alMapGetOr(alAt(st, 64), alTail(b), alAt(st, 65)), alSym("undef")) ||
				((alWrap((alTail(b) + 8)) < 0) &&
					alEq(alMapGetOr(alAt(st, 64), alWrap((alTail(b) + 8)), alAt(st, 65)), alSym("undef"))))) {
			return alCat("@", alStr(j), ": load of ", func() any { if alTruthy(xavA64CspInFpP(alTail(b), nn)) { return "a GC" }; return "a raw" }(), " frame slot [x29 - ", alStr(alWrap((0 - alTail(b)))), "] that no store on some path to it writes")
		} else {
			return nil
		}
	} else {
		return nil
	}
}

