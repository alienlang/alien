// [Alien pure view (go) | 249 fns, 0 structs | 4 effectful]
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
func alShl(a, b int64) int64 { return int64(uint64(a) << (uint(b) & 63)) }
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
func alDel(m any, k any) map[any]any {
	mp, ok := m.(map[any]any)
	if !ok { panic("map-del: expected map") }
	out := make(map[any]any, len(mp))
	for mk, mv := range mp { if mk != k { out[mk] = mv } }
	return out
}

// Classify a hoistable stub move as `(list kind dst read-key)`: kind 'reg (GPR destination) or 'slot (8-byte
// `[rbp + off]` destination below the GC count header), read-key the GPR id or slot offset it reads (nil for an
// immediate). Only non-faulting, flag-free moves qualify; anything else is nil.
func xaBeX64ShMovInfo(ins any) any {
	op := alHead(ins)
	__xar_case_k := op
	switch __xar_case_k {
	case 1:
		d := nth(1, ins)
		s := nth(2, ins)
		if ((d == 4) || (d == 5) || (d == 12) || (d == 13) || (d == s) || (s == 4) || (s == 5)) {
			return nil
		} else {
			return []any{alSym("reg"), d, s}
		}
	case 2:
		d := nth(1, ins)
		off := nth(3, ins)
		if ((nth(2, ins) == 5) &&
			(off < -8) &&
			((off & 7) == 0) &&
			(!(d == 4)) &&
			(!(d == 5)) &&
			(!(d == 12)) &&
			(!(d == 13))) {
			return []any{alSym("reg"), d, off}
		} else {
			return nil
		}
	case 3:
		off := nth(2, ins)
		s := nth(3, ins)
		if ((nth(1, ins) == 5) && (off < -8) && ((off & 7) == 0) && (!(s == 4)) && (!(s == 5))) {
			return []any{alSym("slot"), off, s}
		} else {
			return nil
		}
	case 4:
		d := nth(1, ins)
		if ((d == 4) || (d == 5) || (d == 12) || (d == 13)) {
			return nil
		} else {
			return []any{alSym("reg"), d, nil}
		}
	case 142:
		off := nth(2, ins)
		if ((nth(1, ins) == 5) && (off < -8) && ((off & 7) == 0)) {
			return []any{alSym("slot"), off, nil}
		} else {
			return nil
		}
	default:
		return nil
	}
}

// Return `(cons moves lt)` when the instructions from index `i` are 1..2 hoistable moves then `(7 lt)` to a local
// label, else nil.
func xaBeX64ShStub(iv any, i any, n any, k any, acc any) any {
	if (i >= n) {
		return nil
	} else {
		ins := alVecRef(iv, i)
		op := alHead(ins)
		if (op == 7) {
			lt := nth(1, ins)
			if ((k > 0) && alTruthy(xaBeX64PeepLocalLblP(lt))) {
				return alCons(reverse(acc), lt)
			} else {
				return nil
			}
		} else if (k >= 2) {
			return nil
		} else if (xaBeX64ShMovInfo(ins) == nil) {
			return nil
		} else {
			return xaBeX64ShStub(iv, alWrap((i + 1)), n, alWrap((k + 1)), alCons(ins, acc))
		}
	}
}

// True when the access `[disp, disp + w)` overlaps the 8-byte slot at `off`.
func xaBeX64ShOverlapP(disp any, w any, off any) any {
	return ((disp < alWrap((off + 8))) && (alWrap((disp + w)) > off))
}

// Classify how `ins` touches the 8-byte frame slot `[rbp + off]`: 'kill (exact full overwrite, or the frame teardown
// `mov rsp, rbp` after which no slot is read), 'use (any read, partial or wide overlap, rbp-based address escape or
// copy, rbp as a SIB base or index, indirect call, arena call, or, when `groot` marks a counted GC-root slot, any
// call: every call is a GC safepoint that scans counted slots), or nil (no interaction).
func xaBeX64ShSlotTouch(ins any, off any, groot any) any {
	op := alHead(ins)
	__xar_case_k := op
	switch __xar_case_k {
	case 1:
		if (!(nth(2, ins) == 5)) {
			return nil
		} else if (nth(1, ins) == 4) {
			return alSym("kill")
		} else {
			return alSym("use")
		}
	case 3, 142:
		if (nth(1, ins) == 5) {
			d := nth(2, ins)
			if (d == off) {
				return alSym("kill")
			} else if alTruthy(xaBeX64ShOverlapP(d, 8, off)) {
				return alSym("use")
			} else {
				return nil
			}
		} else {
			return nil
		}
	case 39, 136, 144, 96, 115, 98, 151, 107, 122, 128:
		if ((nth(1, ins) == 5) && alTruthy(xaBeX64ShOverlapP(nth(2, ins), 32, off))) {
			return alSym("use")
		} else {
			return nil
		}
	case 2, 38, 135, 143, 95, 114, 81, 97, 111, 126, 134, 171, 106, 121, 127:
		if ((nth(2, ins) == 5) && alTruthy(xaBeX64ShOverlapP(nth(3, ins), 32, off))) {
			return alSym("use")
		} else {
			return nil
		}
	case 14:
		if (nth(2, ins) == 5) {
			return alSym("use")
		} else {
			return nil
		}
	case 148, 40, 42, 44, 187, 196, 197, 210, 120:
		if ((nth(2, ins) == 5) || (nth(3, ins) == 5)) {
			return alSym("use")
		} else {
			return nil
		}
	case 41, 43, 45, 188, 190, 211:
		if ((nth(1, ins) == 5) || (nth(2, ins) == 5)) {
			return alSym("use")
		} else {
			return nil
		}
	case 72, 73, 74:
		if (nth(1, ins) == 5) {
			return alSym("use")
		} else {
			return nil
		}
	case 9:
		tgt := nth(1, ins)
		if (alTruthy(groot) || (!stringp(tgt)) || (stringFind(tgt, "arena", 0) >= 0)) {
			return alSym("use")
		} else {
			return nil
		}
	case 54, 55, 59, 243, 244:
		return alSym("use")
	default:
		return nil
	}
}

// True when the `pause` at index `i` is the unreachable tail of a noreturn trap call (any other `pause`, such as a
// spin-wait hint, falls through like an ordinary instruction).
func xaBeX64ShPauseExitP(iv any, i any) any {
	return alAnd(
		(i > 0),
		func() any {
			return func() any {
				p := alVecRef(iv, alWrap((i - 1)))
				return alAnd((alHead(p) == 9), func() any { return xaBeX64GcdNoreturnLblP(nth(1, p)) })
			}()
		},
	)
}

// At a function exit or noreturn transfer reading GPR mask `mask`, a raw slot is dead and a register is dead unless
// read; a counted GC-root slot ('groot) is not, since the frame may still be scanned (only the teardown kills it).
func xaBeX64ShExitOkP(kind any, dst any, mask any) any {
	if alEq(kind, alSym("slot")) {
		return true
	} else if alEq(kind, alSym("groot")) {
		return nil
	} else {
		return ((mask & alWrap(alShl(1, dst))) == 0)
	}
}

// Pop the next unvisited path start from `wl` and walk it, or succeed when every path is proven.
// local
// !unique: seen: !map
func xaBeX64ShDeadP(iv any, n any, lblPos any, kind any, dst any, callArityM any, wl any, seen map[any]any, budget any) any {
	if (wl == nil) {
		return true
	} else if alHas(seen, alHead(wl)) {
		return xaBeX64ShDeadP(iv, n, lblPos, kind, dst, callArityM, alTail(wl), seen, budget)
	} else {
		return xaBeX64ShDeadWalk(
			iv,
			n,
			lblPos,
			kind,
			dst,
			callArityM,
			xaBeX64ShPathBody(iv, n, alHead(wl)),
			alTail(wl),
			alPut(seen, alHead(wl), true),
			budget,
		)
	}
}

// First instruction index of a path starting at `s`: a path start at a label (already marked covered) begins at the
// instruction after it.
func xaBeX64ShPathBody(iv any, n any, s any) any {
	if ((s < n) && (alHead(alVecRef(iv, s)) == 0)) {
		return alWrap((s + 1))
	} else {
		return s
	}
}

// Forward walk from index `i` proving that location `dst` ('reg GPR id or 'slot rbp offset) is overwritten before any
// read on every path or the function exits; local branch targets join the worklist `wl`. The shared instruction
// budget, unknown transfers and missing labels fail closed (nil).
// local
// !unique: seen: !map
func xaBeX64ShDeadWalk(iv any, n any, lblPos any, kind any, dst any, callArityM any, i any, wl any, seen map[any]any, budget any) any {
	if ((budget <= 0) || (i >= n)) {
		return nil
	} else {
		ins := alVecRef(iv, i)
		op := alHead(ins)
		b1 := alWrap((budget - 1))
		__xar_case_k := op
		switch __xar_case_k {
		case 0:
			if alHas(seen, i) {
				return xaBeX64ShDeadP(iv, n, lblPos, kind, dst, callArityM, wl, seen, b1)
			} else {
				return xaBeX64ShDeadWalk(
					iv,
					n,
					lblPos,
					kind,
					dst,
					callArityM,
					alWrap((i + 1)),
					wl,
					alPut(seen, i, true),
					b1,
				)
			}
		case 51, 191:
			return xaBeX64ShDeadWalk(iv, n, lblPos, kind, dst, callArityM, alWrap((i + 1)), wl, seen, b1)
		case 5, 6:
			tgt := nth(2, ins)
			ti := alGet(lblPos, tgt)
			if (!(ti == nil)) {
				return xaBeX64ShDeadWalk(
					iv,
					n,
					lblPos,
					kind,
					dst,
					callArityM,
					alWrap((i + 1)),
					alCons(ti, wl),
					seen,
					b1,
				)
			} else if alTruthy(xaBeX64PeepLocalLblP(tgt)) {
				return nil
			} else if ((alEq(kind, alSym("slot")) || alEq(kind, alSym("groot"))) &&
				(!(alEqual(tgt, "rt_sb_stack_err")))) {
				return nil
			} else if alTruthy(xaBeX64ShExitOkP(
				kind,
				dst,
				func() any { if alEqual(tgt, "rt_sb_stack_err") { return 13360 }; return 65535 }(),
			)) {
				return xaBeX64ShDeadWalk(iv, n, lblPos, kind, dst, callArityM, alWrap((i + 1)), wl, seen, b1)
			} else {
				return nil
			}
		case 7, 8:
			tgt := nth(1, ins)
			ti := alGet(lblPos, tgt)
			if (!(ti == nil)) {
				return xaBeX64ShDeadP(iv, n, lblPos, kind, dst, callArityM, alCons(ti, wl), seen, b1)
			} else if alTruthy(xaBeX64PeepLocalLblP(tgt)) {
				return nil
			} else if alTruthy(xaBeX64ShExitOkP(kind, dst, (49160 | xaBeX64LvCallUseMask(tgt, callArityM)))) {
				return xaBeX64ShDeadP(iv, n, lblPos, kind, dst, callArityM, wl, seen, b1)
			} else {
				return nil
			}
		case 21:
			if (alEq(kind, alSym("groot")) || alTruthy(xaBeX64ShExitOkP(kind, dst, 61759))) {
				return xaBeX64ShDeadP(iv, n, lblPos, kind, dst, callArityM, wl, seen, b1)
			} else {
				return nil
			}
		case 60:
			return nil
		case 75:
			if alTruthy(xaBeX64ShPauseExitP(iv, i)) {
				return xaBeX64ShDeadP(iv, n, lblPos, kind, dst, callArityM, wl, seen, b1)
			} else {
				return xaBeX64ShDeadWalk(iv, n, lblPos, kind, dst, callArityM, alWrap((i + 1)), wl, seen, b1)
			}
		default:
			if (alEq(kind, alSym("slot")) || alEq(kind, alSym("groot"))) {
				tc := xaBeX64ShSlotTouch(ins, dst, alEq(kind, alSym("groot")))
				if alEq(tc, alSym("use")) {
					return nil
				} else if alEq(tc, alSym("kill")) {
					return xaBeX64ShDeadP(iv, n, lblPos, kind, dst, callArityM, wl, seen, b1)
				} else {
					return xaBeX64ShDeadWalk(iv, n, lblPos, kind, dst, callArityM, alWrap((i + 1)), wl, seen, b1)
				}
			} else {
				bit := alWrap(alShl(1, dst))
				u := xaBeX64LvStep(ins, 0, nil, nil, callArityM, 61759)
				a := xaBeX64LvStep(ins, 131071, nil, nil, callArityM, 61759)
				if (!((u & bit) == 0)) {
					return nil
				} else if ((a & bit) == 0) {
					return xaBeX64ShDeadP(iv, n, lblPos, kind, dst, callArityM, wl, seen, b1)
				} else {
					return xaBeX64ShDeadWalk(iv, n, lblPos, kind, dst, callArityM, alWrap((i + 1)), wl, seen, b1)
				}
			}
		}
	}
}

// True when every destination of `moves` is dead at instruction index `start`; slot destinations at or above `gc-lo`
// (the counted GC-root region) are walked as 'groot.
func xaBeX64ShMovesDeadP(moves any, iv any, n any, lblPos any, start any, callArityM any, gcLo any) any {
	if (moves == nil) {
		return true
	} else {
		mi := xaBeX64ShMovInfo(alHead(moves))
		k0 := alHead(mi)
		k := func() any { if (alEq(k0, alSym("slot")) && (nth(1, mi) >= gcLo)) { return alSym("groot") }; return k0 }()
		return alAnd(
			xaBeX64ShDeadP(iv, n, lblPos, k, nth(1, mi), callArityM, []any{start}, map[any]any{}, 96),
			func() any {
				return xaBeX64ShMovesDeadP(alTail(moves), iv, n, lblPos, start, callArityM, gcLo)
			},
		)
	}
}

// Lowest offset of the counted GC-root slot region `[rbp - 8 * (count + 1), rbp - 16]` of a framed function, read from
// its prologue `push rbp; mov rbp, rsp; push count`; fail-closed (every slot counted) when no such prologue is found or
// the count header `[rbp - 8]` is ever written.
func xaBeX64ShGcLo(iv any, n any) any {
	pidx := xaBeX64ShFindPush(iv, 0, func() any { if (n < 16) { return n }; return 16 }())
	if ((pidx < 0) ||
		(alWrap((pidx + 2)) >= n) ||
		(!(alTruthy(xaBeX64RtcIns3P(alVecRef(iv, alWrap((pidx + 1))), 1, 5, 4)))) ||
		(!(alHead(alVecRef(iv, alWrap((pidx + 2)))) == 20)) ||
		(!(numberp(nth(1, alVecRef(iv, alWrap((pidx + 2))))))) ||
		(nth(1, alVecRef(iv, alWrap((pidx + 2)))) < 0) ||
		alTruthy(xaBeX64ShHdrWrittenP(iv, alWrap((pidx + 3)), n))) {
		return -1000000000
	} else {
		return alWrap((-8 - alWrap((8 * nth(1, alVecRef(iv, alWrap((pidx + 2))))))))
	}
}

// Index of the first frame push `push rbp` in `iv` before index `lim`, or -1.
func xaBeX64ShFindPush(iv any, i any, lim any) any {
	if (i >= lim) {
		return -1
	} else if alTruthy(xaBeX64GsPushRbpP(alVecRef(iv, i))) {
		return i
	} else {
		return xaBeX64ShFindPush(iv, alWrap((i + 1)), lim)
	}
}

// True when some instruction from index `i` stores to (any byte of) the count header `[rbp - 8]`.
func xaBeX64ShHdrWrittenP(iv any, i any, n any) any {
	if (i >= n) {
		return nil
	} else if alTruthy(func() any {
		ins := alVecRef(iv, i)
		__xar_case_k := alHead(ins)
		switch __xar_case_k {
		case 3, 142, 39, 136, 144, 96, 115, 98, 151, 107, 122, 128:
			return alAnd((nth(1, ins) == 5), func() any { return xaBeX64ShOverlapP(nth(2, ins), 32, -8) })
		default:
			return nil
		}
	}()) {
		return true
	} else {
		return xaBeX64ShHdrWrittenP(iv, alWrap((i + 1)), n)
	}
}

// GPR read mask of a cmp/test flag setter (ops 10/13 read one register, 22/28 two), or -1 for any other op.
func xaBeX64ShFlagSrcMask(ins any) any {
	__xar_case_k := alHead(ins)
	switch __xar_case_k {
	case 10, 13:
		return alWrap(alShl(1, nth(1, ins)))
	case 22, 28:
		return (alWrap(alShl(1, nth(1, ins))) | alWrap(alShl(1, nth(2, ins))))
	default:
		return -1
	}
}

// Static branch prediction for hoisting: true when the `jcc cc` after flag setter `fs` is predicted taken. Against a
// constant (`cmp-ri`) or zero (`test r, r`), equality is predicted false (`ne` taken) and signed orderings taken; a
// tag/bit-mask test is predicted clean (`e` taken, `ne` not); sign/overflow traps are predicted clear. Register
// pair equality/ordering and unsigned range checks have no prior and are never hoisted.
func xaBeX64ShHotArmP(fs any, cc any) any {
	op := alHead(fs)
	zeroTest := ((op == 28) && (nth(1, fs) == nth(2, fs)))
	maskTest := ((op == 13) || ((op == 28) && (!alTruthy(zeroTest))))
	vsConst := alOr((op == 10), func() any { return zeroTest })
	k := xaBeX64ShCcClass(cc)
	if (k == 4) {
		return true
	} else if alTruthy(maskTest) {
		return (k == 1)
	} else if (!alTruthy(vsConst)) {
		return nil
	} else {
		return ((k == 2) || (k == 3))
	}
}

// Classify a condition-code string by its bytes: 1 `e`, 2 `ne`, 3 signed ordering (`g`/`ge`/`l`/`le`), 4 `ns`/`no`,
// 0 anything else.
func xaBeX64ShCcClass(cc any) any {
	n := alLen(cc)
	if (n == 1) {
		c0 := alAt(cc, 0)
		if (c0 == 101) {
			return 1
		} else if ((c0 == 103) || (c0 == 108)) {
			return 3
		} else {
			return 0
		}
	} else if (n == 2) {
		c0 := alAt(cc, 0)
		c1 := alAt(cc, 1)
		if ((c0 == 110) && (c1 == 101)) {
			return 2
		} else if (((c0 == 103) || (c0 == 108)) && (c1 == 101)) {
			return 3
		} else if ((c0 == 110) && ((c1 == 115) || (c1 == 111))) {
			return 4
		} else {
			return 0
		}
	} else {
		return 0
	}
}

// GPR write mask of hoistable `moves`.
func xaBeX64ShMovesWmask(moves any, acc any) any {
	if (moves == nil) {
		return acc
	} else {
		mi := xaBeX64ShMovInfo(alHead(moves))
		return xaBeX64ShMovesWmask(
			alTail(moves),
			func() any { if alEq(alHead(mi), alSym("reg")) { return (acc | alWrap(alShl(1, nth(1, mi)))) }; return acc }(),
		)
	}
}

// Location keys (GPR ids 0..15 and negative slot offsets) that `moves` read or write, prepended onto `acc`.
func xaBeX64ShLocs(moves any, acc any) any {
	if (moves == nil) {
		return acc
	} else {
		mi := xaBeX64ShMovInfo(alHead(moves))
		a1 := alCons(nth(1, mi), acc)
		return xaBeX64ShLocs(
			alTail(moves),
			func() any { if (nth(2, mi) == nil) { return a1 }; return alCons(nth(2, mi), a1) }(),
		)
	}
}

// True when any key in `ks` is in `m`.
func xaBeX64ShAnyKeyP(ks any, m any) any {
	if (ks == nil) {
		return nil
	} else if alHas(m, alHead(ks)) {
		return true
	} else {
		return xaBeX64ShAnyKeyP(alTail(ks), m)
	}
}

// Add every key in `ks` to `m`.
func xaBeX64ShPutKeys(ks any, m any) any {
	if (ks == nil) {
		return m
	} else {
		return xaBeX64ShPutKeys(alTail(ks), alPut(m, alHead(ks), true))
	}
}

// Map each local label to its instruction index.
// local
// !unique: m: !map
func xaBeX64ShLblPos(iv any, i any, n any, m map[any]any) map[any]any {
	if (i >= n) {
		return m
	} else {
		ins := alVecRef(iv, i)
		return xaBeX64ShLblPos(
			iv,
			alWrap((i + 1)),
			n,
			func() any { if ((alHead(ins) == 0) && alTruthy(xaBeX64PeepLocalLblP(nth(1, ins)))) { return alPut(m, nth(1, ins), i) }; return m }(),
		)
	}
}

// Map every label defined in `iv` from index `i` onward (both local labels and non-local intra-function labels such as
// switch `xjta_*` / `xjtd_*` blocks) so CFG walks never mistake an internal target for an external exit.
// local
// !unique: m: !map
func xaBeX64ShBodyLblPos(iv any, i any, n any, m map[any]any) map[any]any {
	if (i >= n) {
		return m
	} else {
		ins := alVecRef(iv, i)
		return xaBeX64ShBodyLblPos(
			iv,
			alWrap((i + 1)),
			n,
			func() any { if (alHead(ins) == 0) { return alPut(m, nth(1, ins), i) }; return m }(),
		)
	}
}

// True when `iv` from index `i` contains `(140 "e" _)` (`sete`), the idiom that can seed fixnum-flag implications.
func xaBeX64ShHasSeteP(iv any, i any, n any) any {
	if (i >= n) {
		return nil
	} else if alTruthy(func() any {
		ins := alVecRef(iv, i)
		return ((alHead(ins) == 140) && alEqual(nth(1, ins), "e"))
	}()) {
		return true
	} else {
		return xaBeX64ShHasSeteP(iv, alWrap((i + 1)), n)
	}
}

// True when any move in `moves` stores a register into a frame slot (`mov [rbp + off], r`): alien-ir-verify carries
// fixnum provenance ('fx) through every aligned rbp slot, counted GC root or raw area alike, and a reload restores
// it, so such a store must stay below the fixnum-proving `test r, 7`.
func xaBeX64ShMovesRegStoreP(moves any) any {
	if (moves == nil) {
		return nil
	} else if alTruthy(func() any {
		ins := alHead(moves)
		return ((alHead(ins) == 3) && (nth(1, ins) == 5))
	}()) {
		return true
	} else {
		return xaBeX64ShMovesRegStoreP(alTail(moves))
	}
}

// True when any move in `moves` copies or stores a register (`mov-rr` / `mov-mr`): only those can read the witness
// register an implied `test f, f` guard proves, since a slot load or an immediate never reads a register.
func xaBeX64ShMovesReadRegP(moves any) any {
	if (moves == nil) {
		return nil
	} else if alTruthy(func() any {
		op := alHead(alHead(moves))
		return ((op == 1) || (op == 3))
	}()) {
		return true
	} else {
		return xaBeX64ShMovesReadRegP(alTail(moves))
	}
}

// True when the straight-line code from index `i` back toward the block start definitely writes register `r` (a
// plain move, load, lea, cmov or ALU write) or calls out before reaching any `(141 f)` that could complete a `sete`
// idiom for flag `f`: alien-ir-verify kills an implication `(f . w)` on every write of `f` or `w` and on every call,
// so with `r` = `f`, or `r` = a would-be witness `w`, no implied proof through it reaches the following `test f, f`.
// A label, a transfer or `(141 f)` ends the scan with nil (an implication may reach the test).
func xaBeX64ShRegKilledP(iv any, i any, r any, f any) any {
	if (i < 0) {
		return nil
	} else {
		ins := alVecRef(iv, i)
		op := alHead(ins)
		if ((op == 0) || (op == 5) || (op == 6) || (op == 7) || (op == 8) || (op == 21) || (op == 60)) {
			return nil
		} else if (op == 141) {
			if (nth(1, ins) == f) {
				return nil
			} else {
				return xaBeX64ShRegKilledP(iv, alWrap((i - 1)), r, f)
			}
		} else if ((op == 9) || (op == 59)) {
			return true
		} else if ((op == 76) && (nth(2, ins) == r)) {
			return true
		} else if (((op == 1) ||
				(op == 2) ||
				(op == 4) ||
				(op == 14) ||
				(op == 11) ||
				(op == 12) ||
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
				(op == 37)) &&
			(nth(1, ins) == r)) {
			return true
		} else {
			return xaBeX64ShRegKilledP(iv, alWrap((i - 1)), r, f)
		}
	}
}

// True when every register a `mov-rr` / `mov-mr` in `moves` reads is killed before the flag test at `fi`
// (xa-be-x64-sh-reg-killed-p), so none of them can be the witness of an implied proof on flag `f`.
func xaBeX64ShSrcsKilledP(moves any, iv any, fi any, f any) any {
	if (moves == nil) {
		return true
	} else if alTruthy(func() any {
		ins := alHead(moves)
		op := alHead(ins)
		return (((op == 1) || (op == 3)) &&
			(!(alTruthy(xaBeX64ShRegKilledP(
				iv,
				alWrap((fi - 1)),
				func() any { if (op == 1) { return nth(2, ins) }; return nth(3, ins) }(),
				f,
			)))))
	}()) {
		return nil
	} else {
		return xaBeX64ShSrcsKilledP(alTail(moves), iv, fi, f)
	}
}

// True when inserting `moves` before flag setter `iv[fi]` would split a multi-instruction fixnum guard (`or + test 7`,
// `mov-rm + test 7`, `and 7 + test/cmp 0`), move a register store above a fixnum-proving `test r, 7`, or move a
// register copy/store above the `test f, f; jne` of a function holding the `sete` idiom when an implied fixnum proof
// may reach it through a register the move reads: only the `ne` edge carries one (alien-ir-verify
// xav-impl-guard-edge; `je` is never a hot arm of `test f, f`), and none survives an in-block write of `f` or of the
// witness (xa-be-x64-sh-reg-killed-p).
func xaBeX64ShGuardHazardP(iv any, fi any, moves any, hasSeteP any) any {
	fs := alVecRef(iv, fi)
	op := alHead(fs)
	prev := func() any { if (fi > 0) { return alVecRef(iv, alWrap((fi - 1))) }; return nil }()
	pop := func() any { if (prev == nil) { return -1 }; return alHead(prev) }()
	if ((op == 13) && alEqual(nth(2, fs), 7)) {
		return alOr(
			((pop == 25) && (nth(1, prev) == nth(1, fs))),
			func() any {
				return alOr(
					((pop == 2) && (nth(1, prev) == nth(1, fs)) && (nth(2, prev) == 5)),
					func() any {
						return xaBeX64ShMovesRegStoreP(moves)
					},
				)
			},
		)
	} else if (((op == 28) && (nth(1, fs) == nth(2, fs))) || ((op == 10) && alEqual(nth(2, fs), 0))) {
		return alOr(
			((pop == 31) && (nth(1, prev) == nth(1, fs)) && alEqual(nth(2, prev), 7)),
			func() any {
				return alAnd(
					hasSeteP,
					func() any {
						return alAnd(
							(op == 28),
							func() any {
								return alAnd(
									alEqual(nth(1, alVecRef(iv, alWrap((fi + 1)))), "ne"),
									func() any {
										return alAnd(
											xaBeX64ShMovesReadRegP(moves),
											func() any {
												return ((!(alTruthy(xaBeX64ShRegKilledP(iv, alWrap((fi - 1)), nth(1, fs), nth(1, fs))))) &&
													(!(alTruthy(xaBeX64ShSrcsKilledP(moves, iv, fi, nth(1, fs))))))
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

// Index of the first local label after the entry label (the end of the straight-line entry prefix), or `n`.
func xaBeX64ShFirstLbl(iv any, i any, n any) any {
	if (i >= n) {
		return n
	} else if ((alHead(alVecRef(iv, i)) == 0) && alTruthy(xaBeX64PeepLocalLblP(nth(1, alVecRef(iv, i))))) {
		return i
	} else {
		return xaBeX64ShFirstLbl(iv, alWrap((i + 1)), n)
	}
}

// Collect rewrites `(list flag-idx jcc-idx moves lt)` for every `cmp/test; (5 cc Ls)` past the entry prefix whose
// stub moves leave the flag setter's inputs intact, preserve fixnum-guard R1 patterns, and are dead on fall-through.
// A candidate touching a location an earlier accepted candidate touches is skipped, so rewrites stay independent.
func xaBeX64ShCollect(iv any, i any, n any, lblPos any, callArityM any, safeMin any, gcLo any, hasSeteP any, touched any, acc any) any {
	if (i >= n) {
		return reverse(acc)
	} else {
		ins := alVecRef(iv, i)
		if ((alHead(ins) == 5) && alTruthy(xaBeX64PeepLocalLblP(nth(2, ins)))) {
			fs := alVecRef(iv, alWrap((i - 1)))
			fm := func() any { if alTruthy(xaBeX64ShHotArmP(fs, nth(1, ins))) { return xaBeX64ShFlagSrcMask(fs) }; return -1 }()
			si := func() any { if (fm < 0) { return nil }; return alGet(lblPos, nth(2, ins)) }()
			sb := func() any { if (si == nil) { return nil }; return xaBeX64ShStub(iv, alWrap((si + 1)), n, 0, nil) }()
			ks := func() any { if (sb == nil) { return nil }; return xaBeX64ShLocs(alHead(sb), nil) }()
			if ((!(sb == nil)) &&
				(!(alEqual(alTail(sb), nth(2, ins)))) &&
				(!(alGet(lblPos, alTail(sb)) == nil)) &&
				((fm & xaBeX64ShMovesWmask(alHead(sb), 0)) == 0) &&
				alTruthy(xaBeX64ShMovesSafeP(alHead(sb), safeMin)) &&
				(!(alTruthy(xaBeX64ShGuardHazardP(iv, alWrap((i - 1)), alHead(sb), hasSeteP)))) &&
				(!(alTruthy(xaBeX64ShAnyKeyP(ks, touched)))) &&
				alTruthy(xaBeX64ShMovesDeadP(alHead(sb), iv, n, lblPos, alWrap((i + 1)), callArityM, gcLo))) {
				return xaBeX64ShCollect(
					iv,
					alWrap((i + 1)),
					n,
					lblPos,
					callArityM,
					safeMin,
					gcLo,
					hasSeteP,
					xaBeX64ShPutKeys(ks, touched),
					alCons([]any{alWrap((i - 1)), i, alHead(sb), alTail(sb)}, acc),
				)
			} else {
				return xaBeX64ShCollect(
					iv,
					alWrap((i + 1)),
					n,
					lblPos,
					callArityM,
					safeMin,
					gcLo,
					hasSeteP,
					touched,
					acc,
				)
			}
		} else {
			return xaBeX64ShCollect(
				iv,
				alWrap((i + 1)),
				n,
				lblPos,
				callArityM,
				safeMin,
				gcLo,
				hasSeteP,
				touched,
				acc,
			)
		}
	}
}

// Rebuild the IR inserting each candidate's moves before its flag setter (`ins-m`) and retargeting its branch (`tgt-m`).
func xaBeX64ShApply(iv any, i any, n any, insM any, tgtM any, acc any) any {
	if (i >= n) {
		return reverse(acc)
	} else {
		ins := alVecRef(iv, i)
		pre := alGet(insM, i)
		acc1 := func() any { if (pre == nil) { return acc }; return xaRevPrepend(pre, acc) }()
		nt := alGet(tgtM, i)
		return xaBeX64ShApply(
			iv,
			alWrap((i + 1)),
			n,
			insM,
			tgtM,
			alCons(func() any { if (nt == nil) { return ins }; return []any{5, nth(1, ins), nt} }(), acc1),
		)
	}
}

// Index candidate rewrites as `(cons flag-idx -> moves, jcc-idx -> lt)` maps.
func xaBeX64ShMaps(cands any, insM any, tgtM any) any {
	if (cands == nil) {
		return alCons(insM, tgtM)
	} else {
		c := alHead(cands)
		return xaBeX64ShMaps(
			alTail(cands),
			alPut(insM, nth(0, c), nth(2, c)),
			alPut(tgtM, nth(1, c), nth(3, c)),
		)
	}
}

// True when every slot destination among `moves` lies at or above `safe-min` (slots below it may be aliased).
func xaBeX64ShMovesSafeP(moves any, safeMin any) any {
	if (moves == nil) {
		return true
	} else if alTruthy(func() any {
		mi := xaBeX64ShMovInfo(alHead(moves))
		return (alEq(alHead(mi), alSym("slot")) && (nth(1, mi) < safeMin))
	}()) {
		return nil
	} else {
		return xaBeX64ShMovesSafeP(alTail(moves), safeMin)
	}
}

// True when the stub starting after a label at `xs` is 1..2 hoistable moves then a jump to a local label.
func xaBeX64ShStubListP(xs any, k any) any {
	if (xs == nil) {
		return nil
	} else if (alHead(alHead(xs)) == 7) {
		return alAnd((k > 0), func() any { return xaBeX64PeepLocalLblP(nth(1, alHead(xs))) })
	} else if (k >= 2) {
		return nil
	} else if (xaBeX64ShMovInfo(alHead(xs)) == nil) {
		return nil
	} else {
		return xaBeX64ShStubListP(alTail(xs), alWrap((k + 1)))
	}
}

// Branch-site edge-stub hoisting over one function's IR; declined when the frame pointer escapes (`l.fp.get`), when
// the function exits an arena or installs a catch handler, and for slot stores below `safe-min` (alloca region).
func xaBeX64StubHoist(ir any, hasFpGetP any, callArityM any, safeMin any) any {
	if ((ir == nil) || alTruthy(hasFpGetP)) {
		return ir
	} else {
		pf := xaBeX64SteadyPrescan(ir, nil, nil, nil, 0)
		if (((pf & 1) == 1) && ((pf & 4) == 0)) {
			return xaBeX64StubHoistRun(ir, callArityM, safeMin)
		} else {
			return ir
		}
	}
}

// Stub-hoisting machinery for a function whose prechecks passed: label map, candidate collection, rewrite and
// join-reload forwarding.
func xaBeX64StubHoistRun(ir any, callArityM any, safeMin any) any {
	if (ir == nil) {
		return ir
	} else {
		iv := xaAirListToVec(ir)
		n := alLen(iv)
		body0 := xaBeX64GsSkipLbls(iv, 0, n)
		lblPos := xaBeX64ShBodyLblPos(iv, body0, n, map[any]any{})
		start := xaBeX64ShFirstLbl(iv, 1, n)
		cands := func() any {
			if (start >= n) {
				return nil
			} else {
				return xaBeX64ShCollect(
					iv,
					alWrap((start + 1)),
					n,
					lblPos,
					callArityM,
					safeMin,
					xaBeX64ShGcLo(iv, n),
					xaBeX64ShHasSeteP(iv, body0, n),
					map[any]any{},
					nil,
				)
			}
		}()
		if (cands == nil) {
			return ir
		} else {
			ms := xaBeX64ShMaps(cands, map[any]any{}, map[any]any{})
			return xaBeX64JoinReloadFwd(xaBeX64ShApply(iv, 0, n, alHead(ms), alTail(ms), nil))
		}
	}
}

// The register `r` with `[rbp + off] == r` guaranteed on the edge leaving index `j` (a store at `j`, or a store at
// `j - 1` followed by a register-only cmp/test at `j`), or nil.
func xaBeX64JrfFact(iv any, j any, off any) any {
	if (j < 0) {
		return nil
	} else {
		ins := alVecRef(iv, j)
		if ((alHead(ins) == 3) && (nth(1, ins) == 5) && (nth(2, ins) == off)) {
			return nth(3, ins)
		} else if ((xaBeX64ShFlagSrcMask(ins) >= 0) && (j > 0)) {
			p := alVecRef(iv, alWrap((j - 1)))
			if ((alHead(p) == 3) && (nth(1, p) == 5) && (nth(2, p) == off)) {
				return nth(3, p)
			} else {
				return nil
			}
		} else {
			return nil
		}
	}
}

// Collect, per local label, the list of predecessor facts for jumps (`r`, or 'bad), and mark labels whose address
// escapes (RIP-relative use or data reference) as 'bad.
// local
// !unique: m: !map
func xaBeX64JrfPreds(iv any, i any, n any, lblPos any, m map[any]any) map[any]any {
	if (i >= n) {
		return m
	} else {
		ins := alVecRef(iv, i)
		op := alHead(ins)
		l := func() any {
			if ((op == 5) || (op == 6) || (op == 15) || (op == 16)) {
				return nth(2, ins)
			} else if ((op == 7) || (op == 8) || (op == 17) || (op == 47)) {
				return nth(1, ins)
			} else {
				return nil
			}
		}()
		if ((l == nil) || (!(alHas(lblPos, l)))) {
			return xaBeX64JrfPreds(iv, alWrap((i + 1)), n, lblPos, m)
		} else {
			tgt := alGet(lblPos, l)
			first := xaBeX64GsSkipLbls(iv, tgt, n)
			ld := func() any { if (first < n) { return alVecRef(iv, first) }; return nil }()
			off := func() any { if (pairp(ld) && (alHead(ld) == 2) && (nth(2, ld) == 5)) { return nth(3, ld) }; return nil }()
			f := func() any {
				if (off == nil) {
					return alSym("bad")
				} else if ((op == 5) || (op == 6) || (op == 7) || (op == 8)) {
					return xaBeX64JrfFact(iv, alWrap((i - 1)), off)
				} else {
					return alSym("bad")
				}
			}()
			old := alGet(m, l)
			return xaBeX64JrfPreds(
				iv,
				alWrap((i + 1)),
				n,
				lblPos,
				alPut(m, l, alCons(func() any { if (f == nil) { return alSym("bad") }; return f }(), func() any { if (old == nil) { return nil }; return old }())),
			)
		}
	}
}

// True when every element of `fs` is the register `r`.
func xaBeX64JrfAllP(fs any, r any) any {
	if (fs == nil) {
		return true
	} else if alEqual(alHead(fs), r) {
		return xaBeX64JrfAllP(alTail(fs), r)
	} else {
		return nil
	}
}

// Rewrite pass: for each label run starting a reload `(2 d 5 off)`, forward the agreed register when the fall-through
// predecessor (if any) and every jump predecessor store the same register to the slot.
func xaBeX64JrfRw(iv any, i any, n any, pm any, acc any) any {
	if (i >= n) {
		return reverse(acc)
	} else {
		ins := alVecRef(iv, i)
		if ((alHead(ins) == 2) &&
			(nth(2, ins) == 5) &&
			(i > 0) &&
			(alHead(alVecRef(iv, alWrap((i - 1)))) == 0)) {
			ls := xaBeX64JrfRunLbls(iv, alWrap((i - 1)), nil)
			lstart := alWrap((i - xaListLen(ls)))
			prev := func() any { if (lstart > 0) { return alVecRef(iv, alWrap((lstart - 1))) }; return nil }()
			falls := (pairp(prev) && (!alTruthy(xaBeX64JrfTermP(prev))))
			ff := func() any { if alTruthy(falls) { return xaBeX64JrfFact(iv, alWrap((lstart - 1)), nth(3, ins)) }; return nil }()
			jf := xaBeX64JrfLabelFacts(ls, pm, nil)
			r := func() any {
				if alEq(jf, alSym("bad")) {
					return nil
				} else if alTruthy(falls) {
					return ff
				} else if pairp(jf) {
					return alHead(jf)
				} else {
					return nil
				}
			}()
			if ((!(r == nil)) &&
				(!(alEq(jf, alSym("bad")))) &&
				alTruthy(xaBeX64JrfAllP(jf, r)) &&
				(!(r == 4)) &&
				(!(r == 5)) &&
				(!(r == 11))) {
				return xaBeX64JrfRw(
					iv,
					alWrap((i + 1)),
					n,
					pm,
					func() any { if (r == nth(1, ins)) { return acc }; return alCons([]any{1, nth(1, ins), r}, acc) }(),
				)
			} else {
				return xaBeX64JrfRw(iv, alWrap((i + 1)), n, pm, alCons(ins, acc))
			}
		} else {
			return xaBeX64JrfRw(iv, alWrap((i + 1)), n, pm, alCons(ins, acc))
		}
	}
}

// Labels of the run of consecutive label instructions ending at index `j` (scanning backwards).
func xaBeX64JrfRunLbls(iv any, j any, acc any) any {
	if ((j >= 0) && (alHead(alVecRef(iv, j)) == 0)) {
		return xaBeX64JrfRunLbls(iv, alWrap((j - 1)), alCons(nth(1, alVecRef(iv, j)), acc))
	} else {
		return acc
	}
}

// True when `ins` never falls through (unconditional jump, return or indirect jump). A `pause` is treated as
// falling through, which only forgoes forwarding after an unreachable trap tail.
func xaBeX64JrfTermP(ins any) any {
	__xar_case_k := alHead(ins)
	switch __xar_case_k {
	case 7, 8, 21, 60:
		return true
	default:
		return nil
	}
}

// Concatenate the jump-predecessor facts of labels `ls`; 'bad when any label is non-local or has a bad fact.
func xaBeX64JrfLabelFacts(ls any, pm any, acc any) any {
	if (ls == nil) {
		return acc
	} else if (!alTruthy(xaBeX64PeepLocalLblP(alHead(ls)))) {
		return alSym("bad")
	} else {
		fs := alGet(pm, alHead(ls))
		if alTruthy(xaBeX64JrfAnyBadP(fs)) {
			return alSym("bad")
		} else {
			return xaBeX64JrfLabelFacts(alTail(ls), pm, xaAppendFast(fs, acc))
		}
	}
}

// True when the fact list `fs` contains 'bad.
func xaBeX64JrfAnyBadP(fs any) any {
	if (fs == nil) {
		return nil
	} else if alEq(alHead(fs), alSym("bad")) {
		return true
	} else {
		return xaBeX64JrfAnyBadP(alTail(fs))
	}
}

// Join-reload forwarding over a function's IR.
func xaBeX64JoinReloadFwd(ir any) any {
	iv := xaAirListToVec(ir)
	n := alLen(iv)
	lblPos := xaBeX64ShLblPos(iv, 0, n, map[any]any{})
	pm := xaBeX64JrfPreds(iv, 0, n, lblPos, map[any]any{})
	return xaBeX64JrfRw(iv, 0, n, pm, nil)
}

// True when `ins` is the 3-field instruction `(op a b)` over fixnum operands (no generic list equality).
func xaBeX64RtcIns3P(ins any, op any, a any, b any) any {
	return ((alHead(ins) == op) && (nth(1, ins) == a) && (nth(2, ins) == b))
}

// True for the MV-marker clear `mov qword gs:[224], 0`.
func xaBeX64RtcMvClearP(ins any) any {
	return ((alHead(ins) == 150) && (nth(1, ins) == 224) && alEqual(nth(2, ins), 0))
}

// Return the epilogue instructions starting `xs` (callee-saved restores from rbp slots, `mov rsp, rbp; pop rbp`)
// when they end in `ret`, as `(cons epi-list rest-after-ret)`, else nil.
func xaBeX64RtcEpi(xs any, k any, acc any) any {
	if (xs == nil) {
		return nil
	} else if ((k < 5) &&
		(alHead(alHead(xs)) == 2) &&
		(nth(2, alHead(xs)) == 5) &&
		(nth(3, alHead(xs)) < 0) &&
		alTruthy(func() any {
			r := nth(1, alHead(xs))
			return ((r == 3) || (r == 12) || (r == 13) || (r == 14) || (r == 15))
		}())) {
		return xaBeX64RtcEpi(alTail(xs), alWrap((k + 1)), alCons(alHead(xs), acc))
	} else if (alTruthy(xaBeX64RtcIns3P(alHead(xs), 1, 4, 5)) &&
		pairp(alTail(xs)) &&
		(alHead(nth(1, xs)) == 19) &&
		(nth(1, nth(1, xs)) == 5) &&
		pairp(alTail(alTail(xs))) &&
		(alHead(nth(2, xs)) == 21)) {
		return alCons(reverse(alCons([]any{19, 5}, alCons([]any{1, 4, 5}, acc))), alTail(alTail(alTail(xs))))
	} else {
		return nil
	}
}

// One combined list scan deciding the steady-state peephole passes for a function, returned as a bit mask:
// 1 a stub-hoisting candidate (a predicted-taken `cmp/test; jcc` targets a hoistable stub), 2 a convertible runtime
// call-then-return, 4 an arena call or catch-frame push (stub hoisting declined), 8 a frame-address escape (rbp-based
// `lea`) or catch-frame push (tail-call conversion declined).
func xaBeX64SteadyPrescan(xs any, prev any, stubs any, jccs any, flags any) any {
	if (xs == nil) {
		if (pairp(jccs) &&
			pairp(stubs) &&
			alTruthy(xaBeX64ShAnyKeyP(jccs, xaBeX64ShPutKeys(stubs, map[any]any{})))) {
			return (flags | 1)
		} else {
			return flags
		}
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		if (op == 0) {
			return xaBeX64SteadyPrescan(
				alTail(xs),
				ins,
				func() any { if (alTruthy(xaBeX64PeepLocalLblP(nth(1, ins))) && alTruthy(xaBeX64ShStubListP(alTail(xs), 0))) { return alCons(nth(1, ins), stubs) }; return stubs }(),
				jccs,
				flags,
			)
		} else if (op == 5) {
			return xaBeX64SteadyPrescan(
				alTail(xs),
				ins,
				stubs,
				func() any {
					if (pairp(prev) &&
						(xaBeX64ShFlagSrcMask(prev) >= 0) &&
						alTruthy(xaBeX64PeepLocalLblP(nth(2, ins))) &&
						alTruthy(xaBeX64ShHotArmP(prev, nth(1, ins)))) {
						return alCons(nth(2, ins), jccs)
					} else {
						return jccs
					}
				}(),
				flags,
			)
		} else if (op == 9) {
			tgt := nth(1, ins)
			f1 := func() any { if ((!stringp(tgt)) || (!(stringFind(tgt, "arena", 0) < 0))) { return (flags | 4) }; return flags }()
			f2 := func() any {
				if (((f1 & 2) == 0) &&
					alTruthy(xaBeX64PeepRtSvP(tgt)) &&
					(!(xaBeX64RtcEpi(
						func() any { if (pairp(alTail(xs)) && alTruthy(xaBeX64RtcMvClearP(nth(1, xs)))) { return alTail(alTail(xs)) }; return alTail(xs) }(),
						0,
						nil,
					) == nil))) {
					return (f1 | 2)
				} else {
					return f1
				}
			}()
			return xaBeX64SteadyPrescan(alTail(xs), ins, stubs, jccs, f2)
		} else if ((op == 71) && (nth(1, ins) == 208)) {
			return xaBeX64SteadyPrescan(alTail(xs), ins, stubs, jccs, (flags | 12))
		} else if alTruthy(xaBeX64ShRbpEscapeP(ins)) {
			return xaBeX64SteadyPrescan(alTail(xs), ins, stubs, jccs, (flags | 12))
		} else {
			return xaBeX64SteadyPrescan(alTail(xs), ins, stubs, jccs, flags)
		}
	}
}

// True when `ins` lets the frame address escape: an rbp-based `lea` (base or SIB index), a register copy of rbp other
// than the teardown `mov rsp, rbp`, or rbp stored to memory or thread context.
func xaBeX64ShRbpEscapeP(ins any) any {
	__xar_case_k := alHead(ins)
	switch __xar_case_k {
	case 14:
		return (nth(2, ins) == 5)
	case 148:
		return ((nth(2, ins) == 5) || (nth(3, ins) == 5))
	case 1:
		return ((nth(2, ins) == 5) && (!(nth(1, ins) == 4)))
	case 3, 39, 41, 43, 45, 188, 190, 72, 73, 74, 76, 136, 144, 145:
		return (nth(3, ins) == 5)
	case 17, 56, 71, 79:
		return (nth(2, ins) == 5)
	default:
		return nil
	}
}

// Run the steady-state peephole passes a prescan mask selected: stub hoisting (with join-reload forwarding), then
// the runtime tail-call conversion. Declined wholesale when the frame pointer escapes (`l.fp.get`) and in sandbox or
// module-less builds.
func xaBeX64SteadyPeep(ir any, fr any, hasFpGetP any, callArityM any, safeMin any, cmodOut any) any {
	if ((ir == nil) || alTruthy(hasFpGetP) || (cmodOut == nil) || alTruthy(xaCmodSandboxP(cmodOut))) {
		return ir
	} else {
		pf := xaBeX64SteadyPrescan(ir, nil, nil, nil, 0)
		ir1 := func() any { if (((pf & 1) == 1) && ((pf & 4) == 0)) { return xaBeX64StubHoistRun(ir, callArityM, safeMin) }; return ir }()
		if (((pf & 2) == 2) &&
			((pf & 8) == 0) &&
			(!(xaBeX64FrAllocaBase(fr) < 0)) &&
			alTruthy(xaBeX64RtTailcallAnyP(ir1))) {
			return xaBeX64RtTailcall(ir1, nil)
		} else {
			return ir1
		}
	}
}

// True when `xa-be-x64-rt-tailcall` would rewrite some call of `xs` (its first rewrite site is the first position
// passing the same test), so a list without one is kept as is.
func xaBeX64RtTailcallAnyP(xs any) any {
	if (xs == nil) {
		return nil
	} else if alTruthy(func() any {
		ins := alHead(xs)
		return alAnd(
			(alHead(ins) == 9),
			func() any {
				return alAnd(
					xaBeX64PeepRtSvP(nth(1, ins)),
					func() any {
						return func() any {
							r1 := func() any { if (pairp(alTail(xs)) && alTruthy(xaBeX64RtcMvClearP(nth(1, xs)))) { return alTail(alTail(xs)) }; return alTail(xs) }()
							return (!(xaBeX64RtcEpi(r1, 0, nil) == nil))
						}()
					},
				)
			},
		)
	}()) {
		return true
	} else {
		return xaBeX64RtTailcallAnyP(alTail(xs))
	}
}

// Rewrite every eligible runtime call-then-return into a tail jump.
func xaBeX64RtTailcall(xs any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		ins := alHead(xs)
		if ((alHead(ins) == 9) && alTruthy(xaBeX64PeepRtSvP(nth(1, ins)))) {
			r1 := func() any { if (pairp(alTail(xs)) && alTruthy(xaBeX64RtcMvClearP(nth(1, xs)))) { return alTail(alTail(xs)) }; return alTail(xs) }()
			ep := xaBeX64RtcEpi(r1, 0, nil)
			if (ep == nil) {
				return xaBeX64RtTailcall(alTail(xs), alCons(ins, acc))
			} else {
				return xaBeX64RtTailcall(alTail(ep), alCons([]any{7, nth(1, ins)}, xaRevPrepend(alHead(ep), acc)))
			}
		} else {
			return xaBeX64RtTailcall(alTail(xs), alCons(ins, acc))
		}
	}
}

// True when `ins` may grow the stack: a call, push, push-imm, `sub rsp`, `add rsp` with a negative or unknown
// immediate, or any other instruction writing rsp (fail closed).
func xaBeX64GsGrowP(ins any) any {
	op := alHead(ins)
	__xar_case_k := op
	switch __xar_case_k {
	case 9, 59, 18, 20:
		return true
	case 12:
		return (nth(1, ins) == 4)
	case 11:
		return ((nth(1, ins) == 4) && (!(numberp(nth(2, ins)) && (nth(2, ins) >= 0))))
	case 72, 73:
		return (nth(3, ins) == 4)
	case 76, 140, 145:
		return (nth(2, ins) == 4)
	case 1, 2, 4, 14, 15, 16, 19, 23, 24, 25, 26, 27, 29, 30, 31, 32, 33, 34, 35, 36, 37, 38, 40, 42, 44, 187, 56, 57, 58, 61, 62, 67, 69, 70, 77, 78, 189, 80, 84, 93, 120, 132, 135, 137, 183, 138, 207, 139, 141, 143, 148, 163, 177:
		return (nth(1, ins) == 4)
	default:
		return nil
	}
}

// Worklist walk over instruction indices reachable from the entry without crossing a frame push `(18 5)`: true when
// none of them grows the stack and every transfer is understood (body labels, external error/tail exits, returns).
// local
// !unique: seen: !map
func xaBeX64GsReachOkP(iv any, n any, lblPos any, wl any, seen map[any]any, budget any) any {
	if (wl == nil) {
		return true
	} else if alHas(seen, alHead(wl)) {
		return xaBeX64GsReachOkP(iv, n, lblPos, alTail(wl), seen, budget)
	} else {
		return xaBeX64GsReachWalk(
			iv,
			n,
			lblPos,
			xaBeX64ShPathBody(iv, n, alHead(wl)),
			alTail(wl),
			alPut(seen, alHead(wl), true),
			budget,
		)
	}
}

// Straight-line part of `xa-be-x64-gs-reach-ok-p` from index `i`; a label already covered ends the path.
// local
// !unique: seen: !map
func xaBeX64GsReachWalk(iv any, n any, lblPos any, i any, wl any, seen map[any]any, budget any) any {
	if ((budget <= 0) || (i >= n)) {
		return nil
	} else {
		ins := alVecRef(iv, i)
		op := alHead(ins)
		b1 := alWrap((budget - 1))
		if (op == 0) {
			if alHas(seen, i) {
				return xaBeX64GsReachOkP(iv, n, lblPos, wl, seen, b1)
			} else {
				return xaBeX64GsReachWalk(iv, n, lblPos, alWrap((i + 1)), wl, alPut(seen, i, true), b1)
			}
		} else if alTruthy(xaBeX64GsPushRbpP(ins)) {
			return xaBeX64GsReachOkP(iv, n, lblPos, wl, seen, b1)
		} else if alTruthy(xaBeX64GsGrowP(ins)) {
			return nil
		} else if ((op == 5) || (op == 6)) {
			tgt := nth(2, ins)
			ti := alGet(lblPos, tgt)
			if (!(ti == nil)) {
				return xaBeX64GsReachWalk(iv, n, lblPos, alWrap((i + 1)), alCons(ti, wl), seen, b1)
			} else if alTruthy(xaBeX64PeepLocalLblP(tgt)) {
				return nil
			} else {
				return xaBeX64GsReachWalk(iv, n, lblPos, alWrap((i + 1)), wl, seen, b1)
			}
		} else if ((op == 7) || (op == 8)) {
			tgt := nth(1, ins)
			ti := alGet(lblPos, tgt)
			if (!(ti == nil)) {
				return xaBeX64GsReachOkP(iv, n, lblPos, alCons(ti, wl), seen, b1)
			} else if alTruthy(xaBeX64PeepLocalLblP(tgt)) {
				return nil
			} else {
				return xaBeX64GsReachOkP(iv, n, lblPos, wl, seen, b1)
			}
		} else if ((op == 21) || ((op == 75) && alTruthy(xaBeX64ShPauseExitP(iv, i)))) {
			return xaBeX64GsReachOkP(iv, n, lblPos, wl, seen, b1)
		} else if (op == 60) {
			return nil
		} else {
			return xaBeX64GsReachWalk(iv, n, lblPos, alWrap((i + 1)), wl, seen, b1)
		}
	}
}

// Collect the indices of every frame push `(18 5)` in `iv`, requiring each to be followed by `mov rbp, rsp`;
// returns -1 on a malformed frame push.
func xaBeX64GsPushes(iv any, i any, n any, acc any) any {
	if (i >= n) {
		return acc
	} else if alTruthy(xaBeX64GsPushRbpP(alVecRef(iv, i))) {
		if ((alWrap((i + 1)) < n) && alTruthy(xaBeX64RtcIns3P(alVecRef(iv, alWrap((i + 1))), 1, 5, 4))) {
			return xaBeX64GsPushes(iv, alWrap((i + 1)), n, alCons(i, acc))
		} else {
			return -1
		}
	} else {
		return xaBeX64GsPushes(iv, alWrap((i + 1)), n, acc)
	}
}

// True when the flags register is dead at index `i`: every forward path rewrites RFLAGS before a conditional
// branch, cmov, setcc or carry use reads them (bounded; unknown transfers fail closed).
// local
// !unique: seen: !map
func xaBeX64GsFlagsDeadP(iv any, n any, lblPos any, wl any, seen map[any]any, budget any) any {
	if (wl == nil) {
		return true
	} else if alHas(seen, alHead(wl)) {
		return xaBeX64GsFlagsDeadP(iv, n, lblPos, alTail(wl), seen, budget)
	} else {
		return xaBeX64GsFlagsWalk(
			iv,
			n,
			lblPos,
			xaBeX64ShPathBody(iv, n, alHead(wl)),
			alTail(wl),
			alPut(seen, alHead(wl), true),
			budget,
		)
	}
}

// Straight-line part of `xa-be-x64-gs-flags-dead-p` from index `i`; a label already covered ends the path.
// local
// !unique: seen: !map
func xaBeX64GsFlagsWalk(iv any, n any, lblPos any, i any, wl any, seen map[any]any, budget any) any {
	if ((budget <= 0) || (i >= n)) {
		return nil
	} else {
		ins := alVecRef(iv, i)
		op := alHead(ins)
		b1 := alWrap((budget - 1))
		if (op == 0) {
			if alHas(seen, i) {
				return xaBeX64GsFlagsDeadP(iv, n, lblPos, wl, seen, b1)
			} else {
				return xaBeX64GsFlagsWalk(iv, n, lblPos, alWrap((i + 1)), wl, alPut(seen, i, true), b1)
			}
		} else if ((op == 51) || (op == 191)) {
			return xaBeX64GsFlagsWalk(iv, n, lblPos, alWrap((i + 1)), wl, seen, b1)
		} else if ((op == 5) || (op == 6) || (op == 60)) {
			return nil
		} else if ((op == 7) || (op == 8)) {
			tgt := nth(1, ins)
			ti := alGet(lblPos, tgt)
			if (!(ti == nil)) {
				return xaBeX64GsFlagsDeadP(iv, n, lblPos, alCons(ti, wl), seen, b1)
			} else if alTruthy(xaBeX64PeepLocalLblP(tgt)) {
				return nil
			} else {
				return xaBeX64GsFlagsDeadP(iv, n, lblPos, wl, seen, b1)
			}
		} else if ((op == 21) || ((op == 75) && alTruthy(xaBeX64ShPauseExitP(iv, i)))) {
			return xaBeX64GsFlagsDeadP(iv, n, lblPos, wl, seen, b1)
		} else {
			u := xaBeX64LvStep(ins, 0, nil, nil, nil, 61759)
			a := xaBeX64LvStep(ins, 131071, nil, nil, nil, 61759)
			if (!((u & 65536) == 0)) {
				return nil
			} else if ((a & 65536) == 0) {
				return xaBeX64GsFlagsDeadP(iv, n, lblPos, wl, seen, b1)
			} else {
				return xaBeX64GsFlagsWalk(iv, n, lblPos, alWrap((i + 1)), wl, seen, b1)
			}
		}
	}
}

// True when r11 and RFLAGS are dead at every frame-push index in `ps`.
func xaBeX64GsClobberOkP(ps any, iv any, n any, lblPos any) any {
	if (ps == nil) {
		return true
	} else {
		lc := xaBeX64GsLocalClobber(iv, alHead(ps), n, nil, nil, 24)
		if alEq(lc, alSym("live")) {
			return nil
		} else if ((!(alEq(lc, alSym("dead")))) &&
			(!(alTruthy(xaBeX64ShDeadP(iv, n, lblPos, alSym("reg"), 11, nil, []any{alHead(ps)}, map[any]any{}, 512))))) {
			return nil
		} else if ((!(alEq(lc, alSym("dead")))) &&
			(!(alTruthy(xaBeX64GsFlagsDeadP(iv, n, lblPos, []any{alHead(ps)}, map[any]any{}, 512))))) {
			return nil
		} else {
			return xaBeX64GsClobberOkP(alTail(ps), iv, n, lblPos)
		}
	}
}

// Straight-line r11/RFLAGS check from frame push index `i`: 'dead once both are written before any read, 'live on a
// read first, 'unknown at control flow, a label or after `k` instructions (the caller then runs the CFG walks).
func xaBeX64GsLocalClobber(iv any, i any, n any, r11Done any, flDone any, k any) any {
	if ((i >= n) || (k <= 0)) {
		return alSym("unknown")
	} else {
		ins := alVecRef(iv, i)
		op := alHead(ins)
		if alTruthy(func() any {
			__xar_case_k := op
			switch __xar_case_k {
			case 0, 5, 6, 7, 8, 21, 51, 191, 60, 75:
				return true
			default:
				return nil
			}
		}()) {
			return alSym("unknown")
		} else {
			u := xaBeX64LvStep(ins, 0, nil, nil, nil, 61759)
			a := xaBeX64LvStep(ins, 131071, nil, nil, nil, 61759)
			if ((!alTruthy(r11Done)) && (!((u & 2048) == 0))) {
				return alSym("live")
			} else if ((!alTruthy(flDone)) && (!((u & 65536) == 0))) {
				return alSym("live")
			} else {
				r1 := alOr(r11Done, func() any { return ((a & 2048) == 0) })
				f1 := alOr(flDone, func() any { return ((a & 65536) == 0) })
				if (alTruthy(r1) && alTruthy(f1)) {
					return alSym("dead")
				} else {
					return xaBeX64GsLocalClobber(iv, alWrap((i + 1)), n, r1, f1, alWrap((k - 1)))
				}
			}
		}
	}
}

// Rebuild `iv` from index `i` (dropping the entry guard at `g0 .. g0 + 2`) with the fast guard before each frame push.
func xaBeX64GsRebuild(iv any, i any, n any, g0 any, acc any) any {
	if (i >= n) {
		return reverse(acc)
	} else if ((i >= g0) && (i < alWrap((g0 + 3)))) {
		return xaBeX64GsRebuild(iv, alWrap((i + 1)), n, g0, acc)
	} else if alTruthy(xaBeX64GsPushRbpP(alVecRef(iv, i))) {
		return xaBeX64GsRebuild(
			iv,
			alWrap((i + 1)),
			n,
			g0,
			alCons(alVecRef(iv, i), alCons([]any{5, "be", "rt_sb_stack_err"}, alCons([]any{22, 4, 11}, alCons([]any{70, 11, 504}, acc)))),
		)
	} else {
		return xaBeX64GsRebuild(iv, alWrap((i + 1)), n, g0, alCons(alVecRef(iv, i), acc))
	}
}

// Cheap list precheck for guard sinking: the entry labels are followed by the fast guard, something other than the
// frame push comes next, and some frame push exists later.
func xaBeX64GsPrecheck(xs any) any {
	if (xs == nil) {
		return nil
	} else if (alHead(alHead(xs)) == 0) {
		return xaBeX64GsPrecheck(alTail(xs))
	} else {
		return alAnd(
			pairp(alTail(xs)),
			func() any {
				return alAnd(
					pairp(alTail(alTail(xs))),
					func() any {
						return alAnd(
							pairp(alTail(alTail(alTail(xs)))),
							func() any {
								return alAnd(
									xaBeX64GsFastGuardP(alHead(xs), nth(1, xs), nth(2, xs)),
									func() any {
										return alAnd(
											(!(alTruthy(xaBeX64GsPushRbpP(nth(3, xs))))),
											func() any {
												return xaBeX64GsHasPushP(alTail(alTail(alTail(xs))))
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
}

// True when `xs` contains a frame push `(18 5)`.
func xaBeX64GsHasPushP(xs any) any {
	if (xs == nil) {
		return nil
	} else if alTruthy(xaBeX64GsPushRbpP(alHead(xs))) {
		return true
	} else {
		return xaBeX64GsHasPushP(alTail(xs))
	}
}

// True for a frame push `push rbp` `(18 5)`.
func xaBeX64GsPushRbpP(ins any) any {
	return ((alHead(ins) == 18) && (nth(1, ins) == 5))
}

// True when `a b c` are the 3-instruction fast stack guard `mov r11, gs:[504]; cmp rsp, r11; jbe rt_sb_stack_err`.
func xaBeX64GsFastGuardP(a any, b any, c any) any {
	return alAnd(
		xaBeX64RtcIns3P(a, 70, 11, 504),
		func() any {
			return alAnd(
				xaBeX64RtcIns3P(b, 22, 4, 11),
				func() any {
					return ((alHead(c) == 5) && alEqual(nth(2, c), "rt_sb_stack_err") && alEqual(nth(1, c), "be"))
				},
			)
		},
	)
}

// Index of the first non-label instruction of `iv` from `i`.
func xaBeX64GsSkipLbls(iv any, i any, n any) any {
	if ((i < n) && (alHead(alVecRef(iv, i)) == 0)) {
		return xaBeX64GsSkipLbls(iv, alWrap((i + 1)), n)
	} else {
		return i
	}
}

// Sink a function's entry fast guard onto its frame pushes when that leaves some path guard-free (outside sandbox
// builds); otherwise return `ir` unchanged.
func xaBeX64GuardSink(ir any, cmod any) any {
	if ((ir == nil) ||
		(cmod == nil) ||
		alTruthy(xaCmodSandboxP(cmod)) ||
		(!alTruthy(xaBeX64GsPrecheck(ir)))) {
		return ir
	} else if alTruthy(xaBeX64GsTrapsOnlyP(ir)) {
		return xaBeX64GsSinkList(ir, nil, nil)
	} else {
		return xaBeX64GuardSinkCfg(ir)
	}
}

// True when every stack-growing instruction of `xs` sits inside a trap frame `push rbp; mov rbp, rsp; call trap;
// pause` (a frameless function whose only growth is its noreturn trap paths): there r11 and RFLAGS are dead at the
// frame push (the trap call clobbers both and never returns), so the guard moves without any CFG walk.
func xaBeX64GsTrapsOnlyP(xs any) any {
	if (xs == nil) {
		return true
	} else if alTruthy(xaBeX64GsPushRbpP(alHead(xs))) {
		return alAnd(
			xaBeX64FgsTrapFrameP(xs),
			func() any {
				return xaBeX64GsTrapsOnlyP(alTail(alTail(alTail(alTail(xs)))))
			},
		)
	} else if alTruthy(xaBeX64GsGrowP(alHead(xs))) {
		return nil
	} else {
		return xaBeX64GsTrapsOnlyP(alTail(xs))
	}
}

// True when `xs` starts with a trap frame `(18 5) (1 5 4) (9 trap) (75)` calling a noreturn runtime trap.
func xaBeX64FgsTrapFrameP(xs any) any {
	return alAnd(
		pairp(alTail(xs)),
		func() any {
			return alAnd(
				xaBeX64RtcIns3P(nth(1, xs), 1, 5, 4),
				func() any {
					return alAnd(
						pairp(alTail(alTail(xs))),
						func() any {
							return alAnd(
								(alHead(nth(2, xs)) == 9),
								func() any {
									return alAnd(
										xaBeX64GcdNoreturnLblP(nth(1, nth(2, xs))),
										func() any {
											return (pairp(alTail(alTail(alTail(xs)))) && (alHead(nth(3, xs)) == 75))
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

// Rebuild list `xs` without its entry guard (the first one seen, after the entry labels) and with the fast guard in
// front of every frame push, onto reversed `acc`.
func xaBeX64GsSinkList(xs any, dropped any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else if ((!alTruthy(dropped)) && (alHead(alHead(xs)) == 70)) {
		return xaBeX64GsSinkList(alTail(alTail(alTail(xs))), true, acc)
	} else if alTruthy(xaBeX64GsPushRbpP(alHead(xs))) {
		return xaBeX64GsSinkList(
			alTail(xs),
			dropped,
			alCons(alHead(xs), alCons([]any{5, "be", "rt_sb_stack_err"}, alCons([]any{22, 4, 11}, alCons([]any{70, 11, 504}, acc)))),
		)
	} else {
		return xaBeX64GsSinkList(alTail(xs), dropped, alCons(alHead(xs), acc))
	}
}

// Guard sinking for functions with framed regions: CFG walks prove that no stack growth is reachable before a frame
// push and that r11 and RFLAGS are dead at every frame push.
func xaBeX64GuardSinkCfg(ir any) any {
	if (ir == nil) {
		return ir
	} else {
		iv := xaAirListToVec(ir)
		n := alLen(iv)
		g0 := xaBeX64GsSkipLbls(iv, 0, n)
		if (!((alWrap((g0 + 3)) < n) &&
			alTruthy(xaBeX64GsFastGuardP(
				alVecRef(iv, g0),
				alVecRef(iv, alWrap((g0 + 1))),
				alVecRef(iv, alWrap((g0 + 2))),
			)) &&
			(!(alTruthy(xaBeX64GsPushRbpP(alVecRef(iv, alWrap((g0 + 3))))))))) {
			return ir
		} else {
			ps := xaBeX64GsPushes(iv, alWrap((g0 + 3)), n, nil)
			if ((!pairp(ps)) || (xaListLen(ps) > 64)) {
				return ir
			} else {
				lblPos := xaBeX64ShBodyLblPos(iv, alWrap((g0 + 3)), n, map[any]any{})
				if (alTruthy(xaBeX64GsReachOkP(iv, n, lblPos, []any{alWrap((g0 + 3))}, map[any]any{}, 4096)) &&
					alTruthy(xaBeX64GsClobberOkP(ps, iv, n, lblPos))) {
					return xaBeX64GsRebuild(iv, 0, n, g0, nil)
				} else {
					return ir
				}
			}
		}
	}
}

// Counts the `(blk-ref name ...)` operands naming each block anywhere in the worklist of operand trees, so a block
// reached by any branch, switch arm or handler edge other than the one being examined is never treated as single-entry.
// local
func xaBeX64NzcRefs(stk any, m any) any {
	if (stk == nil) {
		return m
	} else if (!pairp(alHead(stk))) {
		return xaBeX64NzcRefs(alTail(stk), m)
	} else if (alEq(alHead(alHead(stk)), alSym("blk-ref")) && pairp(alTail(alHead(stk)))) {
		nm := nth(1, alHead(stk))
		return xaBeX64NzcRefs(
			alCons(alTail(alTail(alHead(stk))), alTail(stk)),
			alPut(m, nm, alWrap((func() any { if alHas(m, nm) { return alGet(m, nm) }; return 0 }() + 1))),
		)
	} else {
		return xaBeX64NzcRefs(alCons(alHead(alHead(stk)), alCons(alTail(alHead(stk)), alTail(stk))), m)
	}
}

// Pushes every instruction's and terminator's args of blocks i..n-1 onto acc, the worklist xa-be-x64-nzc-refs scans.
// local
func xaBeX64NzcAllForms(blks any, i any, n any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		b := xaAirVBlkAt(blks, i)
		insts := xaAirBlkInsts(b)
		tm := xaAirBlkTerm(b)
		return xaBeX64NzcAllForms(
			blks,
			alWrap((i + 1)),
			n,
			xaBeX64NzcInstsForms(
				insts,
				0,
				xaAirVNinsts(insts),
				func() any { if (tm == nil) { return acc }; return alCons(xaAirTermArgs(tm), acc) }(),
			),
		)
	}
}

// Pushes the operand lists of instructions i..n-1 of one block onto acc.
// local
func xaBeX64NzcInstsForms(insts any, i any, n any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		return xaBeX64NzcInstsForms(
			insts,
			alWrap((i + 1)),
			n,
			alCons(xaAirInstArgs(xaAirVInstAt(insts, i)), acc),
		)
	}
}

// Maps every single-destination instruction's SSA name to that instruction (AIR-L defines each name once).
// local
func xaBeX64NzcDefs(blks any, i any, n any, m any) any {
	if (i >= n) {
		return m
	} else {
		insts := xaAirBlkInsts(xaAirVBlkAt(blks, i))
		return xaBeX64NzcDefs(blks, alWrap((i + 1)), n, xaBeX64NzcDefsInsts(insts, 0, xaAirVNinsts(insts), m))
	}
}

// Adds the single-destination definitions of instructions i..n-1 to m.
// local
func xaBeX64NzcDefsInsts(insts any, i any, n any, m any) any {
	if (i >= n) {
		return m
	} else {
		ins := xaAirVInstAt(insts, i)
		ds := xaAirInstDsts(ins)
		return xaBeX64NzcDefsInsts(
			insts,
			alWrap((i + 1)),
			n,
			func() any { if (pairp(ds) && (alTail(ds) == nil)) { return alPut(m, xaAirVDstName(alHead(ds)), ins) }; return m }(),
		)
	}
}

// Splits an `l.ne`/`l.eq` of an i64 variable and an integer immediate (either order) into (var-name . k), else nil.
// local
func xaBeX64NzcVarImm(args any, valtbl any) any {
	a := nth(0, args)
	b := nth(1, args)
	if (alEq(xaAirVOpTag(a), alSym("var")) &&
		alEq(xaAirVOpTag(b), alSym("imm-i")) &&
		alEqual(alStr(xaAirVOpType(a, valtbl)), "i64")) {
		return alCons(xaAirVOpArg1(a), xaAirVOpArg1(b))
	} else if (alEq(xaAirVOpTag(b), alSym("var")) &&
		alEq(xaAirVOpTag(a), alSym("imm-i")) &&
		alEqual(alStr(xaAirVOpType(b, valtbl)), "i64")) {
		return alCons(xaAirVOpArg1(b), xaAirVOpArg1(a))
	} else {
		return nil
	}
}

// True when `v` is `(l.val.bits p)` of a proven fixnum `p` (low 3 bits zero, so `v != 0` iff `(v >> 3) != 0`).
// local
func xaBeX64NzcFixBitsP(v any, defs any, valtbl any) any {
	vd := alGet(defs, v)
	vargs := func() any { if ((!(vd == nil)) && alEqual(alStr(xaAirInstOp(vd)), "l.val.bits")) { return xaAirInstArgs(vd) }; return nil }()
	p := func() any { if (pairp(vargs) && alEq(xaAirVOpTag(alHead(vargs)), alSym("var"))) { return xaAirVOpArg1(alHead(vargs)) }; return nil }()
	vt := func() any { if (p == nil) { return nil }; return alGet(valtbl, p) }()
	fs := func() any { if pairp(vt) { return nth(2, vt) }; return nil }()
	pd := func() any { if (p == nil) { return nil }; return alGet(defs, p) }()
	return alAnd(
		(!(p == nil)),
		func() any {
			return alOr(
				xaAirVHasFactP(fs, "fix"),
				func() any {
					return ((!(pd == nil)) && alEqual(alStr(xaAirInstOp(pd)), "l.fix.word"))
				},
			)
		},
	)
}

// True when i64 instruction `ins` computes zero exactly when var v equals k: `v ^ k`, `v - k`, `v + (-k)`,
// `~v` for k = -1, or `(l.sar v 3)` when `v-fix-p` proves low 3 bits of `v` zero (`k = 0`).
// local
func xaBeX64NzcDiffP(ins any, v any, k any, vFixP any) any {
	op := alStr(xaAirInstOp(ins))
	args := xaAirInstArgs(ins)
	a := nth(0, args)
	b := nth(1, args)
	aV := (alEq(xaAirVOpTag(a), alSym("var")) && alEqual(xaAirVOpArg1(a), v))
	bV := (alEq(xaAirVOpTag(b), alSym("var")) && alEqual(xaAirVOpArg1(b), v))
	aK := (alEq(xaAirVOpTag(a), alSym("imm-i")) && (xaAirVOpArg1(a) == k))
	bK := (alEq(xaAirVOpTag(b), alSym("imm-i")) && (xaAirVOpArg1(b) == k))
	if (!(alEqual(alStr(xaAirVDstType(alHead(xaAirInstDsts(ins)))), "i64"))) {
		return nil
	} else if alEqual(op, "l.xor") {
		return alOr(
			alAnd(aV, func() any { return bK }),
			func() any {
				return alAnd(bV, func() any { return aK })
			},
		)
	} else if alEqual(op, "l.sub") {
		return alAnd(aV, func() any { return bK })
	} else if alEqual(op, "l.add") {
		return alOr(
			alAnd(
				aV,
				func() any {
					return (alEq(xaAirVOpTag(b), alSym("imm-i")) && ((xaAirVOpArg1(b) + k) == 0))
				},
			),
			func() any {
				return alAnd(
					bV,
					func() any {
						return (alEq(xaAirVOpTag(a), alSym("imm-i")) && ((xaAirVOpArg1(a) + k) == 0))
					},
				)
			},
		)
	} else if alEqual(op, "l.not") {
		return alAnd(aV, func() any { return (k == -1) })
	} else if alEqual(op, "l.sar") {
		return alAnd(
			vFixP,
			func() any {
				return alAnd(
					aV,
					func() any {
						return (alEq(xaAirVOpTag(b), alSym("imm-i")) && (xaAirVOpArg1(b) == 3))
					},
				)
			},
		)
	} else {
		return nil
	}
}

// Scans the instructions of a single-entry block in which v != k holds, adding to res the destination of each i64
// `l.ctz` whose operand is v (k = 0) or an earlier value of the block that is zero only when v = k.
// local
func xaBeX64NzcScan(insts any, i any, n any, v any, k any, vFixP any, nzs any, res any) any {
	if (i >= n) {
		return res
	} else {
		ins := xaAirVInstAt(insts, i)
		ds := xaAirInstDsts(ins)
		d := func() any { if (pairp(ds) && (alTail(ds) == nil)) { return alHead(ds) }; return nil }()
		args := xaAirInstArgs(ins)
		a := func() any { if pairp(args) { return alHead(args) }; return nil }()
		if (d == nil) {
			return xaBeX64NzcScan(insts, alWrap((i + 1)), n, v, k, vFixP, nzs, res)
		} else if (alEqual(alStr(xaAirInstOp(ins)), "l.ctz") &&
			alEq(xaAirVOpTag(a), alSym("var")) &&
			alEqual(alStr(xaAirVDstType(d)), "i64") &&
			alHas(nzs, xaAirVOpArg1(a))) {
			return xaBeX64NzcScan(insts, alWrap((i + 1)), n, v, k, vFixP, nzs, alPut(res, xaAirVDstName(d), true))
		} else if alTruthy(xaBeX64NzcDiffP(ins, v, k, vFixP)) {
			return xaBeX64NzcScan(insts, alWrap((i + 1)), n, v, k, vFixP, alPut(nzs, xaAirVDstName(d), true), res)
		} else {
			return xaBeX64NzcScan(insts, alWrap((i + 1)), n, v, k, vFixP, nzs, res)
		}
	}
}

// For block i ending in `br c T F` with c = `v != k` (or `v == k`), scans the arm where v != k when that arm is not
// the entry block, is not the other arm too, and has exactly one incoming reference (this branch).
// local
func xaBeX64NzcBlk(blks any, i any, defs any, refs any, valtbl any, entry any, res any) any {
	tm := xaAirBlkTerm(xaAirVBlkAt(blks, i))
	targs := func() any { if (!(tm == nil)) { return xaAirTermArgs(tm) }; return nil }()
	c := func() any { if pairp(targs) { return alHead(targs) }; return nil }()
	cdef := func() any {
		if ((!(tm == nil)) &&
			alEqual(alStr(xaAirTermOp(tm)), "br") &&
			alEq(xaAirVOpTag(c), alSym("var")) &&
			alHas(defs, xaAirVOpArg1(c))) {
			return alGet(defs, xaAirVOpArg1(c))
		} else {
			return nil
		}
	}()
	cop := func() any { if (cdef == nil) { return "" }; return alStr(xaAirInstOp(cdef)) }()
	vk := func() any { if (alEqual(cop, "l.ne") || alEqual(cop, "l.eq")) { return xaBeX64NzcVarImm(xaAirInstArgs(cdef), valtbl) }; return nil }()
	tn := func() any { if (vk == nil) { return nil }; return xaAirVOpArg1(nth(1, targs)) }()
	fn := func() any { if (vk == nil) { return nil }; return xaAirVOpArg1(nth(2, targs)) }()
	sn := func() any { if alEqual(cop, "l.ne") { return tn }; return fn }()
	if ((vk == nil) ||
		(!stringp(tn)) ||
		(!stringp(fn)) ||
		alEqual(tn, fn) ||
		alEqual(sn, entry) ||
		(!(alHas(refs, sn))) ||
		(!(alGet(refs, sn) == 1))) {
		return res
	} else {
		return xaBeX64NzcTarget(
			blks,
			0,
			xaAirVNblks(blks),
			sn,
			alHead(vk),
			alTail(vk),
			alAnd((alTail(vk) == 0), func() any { return xaBeX64NzcFixBitsP(alHead(vk), defs, valtbl) }),
			res,
		)
	}
}

// Finds block sn and scans it with v != k known (an initial nonzero set {v} when k = 0).
// local
func xaBeX64NzcTarget(blks any, j any, n any, sn any, v any, k any, vFixP any, res any) any {
	if (j >= n) {
		return res
	} else if alEqual(xaAirBlkName(xaAirVBlkAt(blks, j)), sn) {
		insts := xaAirBlkInsts(xaAirVBlkAt(blks, j))
		return xaBeX64NzcScan(
			insts,
			0,
			xaAirVNinsts(insts),
			v,
			k,
			vFixP,
			func() any { if (k == 0) { return alPut(map[any]any{}, v, true) }; return map[any]any{} }(),
			res,
		)
	} else {
		return xaBeX64NzcTarget(blks, alWrap((j + 1)), n, sn, v, k, vFixP, res)
	}
}

// Applies xa-be-x64-nzc-blk to blocks i..n-1.
// local
func xaBeX64NzcBlks(blks any, i any, n any, defs any, refs any, valtbl any, entry any, res any) any {
	if (i >= n) {
		return res
	} else {
		return xaBeX64NzcBlks(
			blks,
			alWrap((i + 1)),
			n,
			defs,
			refs,
			valtbl,
			entry,
			xaBeX64NzcBlk(blks, i, defs, refs, valtbl, entry, res),
		)
	}
}

// True when some instruction of blocks i..n-1 is an `l.ctz` (so functions without one skip the analysis).
// local
func xaBeX64NzcHasCtzP(blks any, i any, n any) any {
	if (i >= n) {
		return nil
	} else if alTruthy(xaBeX64NzcInstsCtzP(
		xaAirBlkInsts(xaAirVBlkAt(blks, i)),
		0,
		xaAirVNinsts(xaAirBlkInsts(xaAirVBlkAt(blks, i))),
	)) {
		return true
	} else {
		return xaBeX64NzcHasCtzP(blks, alWrap((i + 1)), n)
	}
}

// True when one of instructions i..n-1 is an `l.ctz`.
// local
func xaBeX64NzcInstsCtzP(insts any, i any, n any) any {
	if (i >= n) {
		return nil
	} else if alEqual(alStr(xaAirInstOp(xaAirVInstAt(insts, i))), "l.ctz") {
		return true
	} else {
		return xaBeX64NzcInstsCtzP(insts, alWrap((i + 1)), n)
	}
}

// Map of the `l.ctz` destinations whose i64 operand is nonzero on every path: the ctz sits in the sole successor
// reached when a dominating `v != k` branch holds, and its operand is v (k = 0) or a value zero only at v = k.
// Returns nil for functions without l.ctz. The x86-64 backend then emits a bare tzcnt (op 189).
func xaBeX64NzCtzMap(airFn any) any {
	blks := xaAirFnBlocks(airFn)
	n := xaAirVNblks(blks)
	if ((n == 0) || (!(alTruthy(xaBeX64NzcHasCtzP(blks, 0, n))))) {
		return nil
	} else {
		refs := xaBeX64NzcRefs(xaBeX64NzcAllForms(blks, 0, n, nil), map[any]any{})
		defs := xaBeX64NzcDefs(blks, 0, n, map[any]any{})
		return xaBeX64NzcBlks(
			blks,
			0,
			n,
			defs,
			refs,
			xaAirFnValtbl(airFn),
			xaAirBlkName(xaAirVBlkAt(blks, 0)),
			map[any]any{},
		)
	}
}

// True when ctx (slot 14, xa-be-x64-nz-ctz-map) proves the source of the `l.ctz` with destination d0 nonzero.
func xaBeX64NzCtzP(ctx any, d0 any) any {
	m := func() any { if (alLen(ctx) > 14) { return alAt(ctx, 14) }; return nil }()
	return ((!(m == nil)) && alHas(m, xaAirVDstName(d0)))
}

// MIR ALU opcode (23 add, 24 sub, 25 or, 26 and, 27 xor) of an i64 combine whose one operand is var w (the left
// one for sub), or 0.
// local
func xaBeX64RmwOp(ins any, w any) any {
	op := alStr(xaAirInstOp(ins))
	args := xaAirInstArgs(ins)
	a := nth(0, args)
	b := nth(1, args)
	aW := (alEq(xaAirVOpTag(a), alSym("var")) && alEqual(xaAirVOpArg1(a), w))
	bW := (alEq(xaAirVOpTag(b), alSym("var")) && alEqual(xaAirVOpArg1(b), w))
	code := func() any {
		if alEqual(op, "l.add") {
			return 23
		} else if alEqual(op, "l.sub") {
			return 24
		} else if alEqual(op, "l.or") {
			return 25
		} else if alEqual(op, "l.and") {
			return 26
		} else if alEqual(op, "l.xor") {
			return 27
		} else {
			return 0
		}
	}()
	if ((code == 0) || (alTruthy(aW) && alTruthy(bW))) {
		return 0
	} else if (code == 24) {
		if alTruthy(aW) {
			return 24
		} else {
			return 0
		}
	} else if (alTruthy(aW) || alTruthy(bW)) {
		return code
	} else {
		return 0
	}
}

// True for the AIR-L ops that may sit between the fused load and its combine: register-only and unable to trap,
// store or call, so delaying the load past them changes nothing.
// local
func xaBeX64RmwPureP(ins any) any {
	return xaAirRtInListP(
		alStr(xaAirInstOp(ins)),
		[]any{
			"l.add",
			"l.sub",
			"l.mul",
			"l.and",
			"l.or",
			"l.xor",
			"l.shl",
			"l.shr",
			"l.sar",
			"l.not",
			"l.neg",
			"l.ctz",
			"l.clz",
			"l.popcnt",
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
			"l.zext",
			"l.sext",
			"l.trunc",
		},
	)
}

// Index of the combine using w within the next `fuel` instructions after i (all pure until then), or -1.
// local
func xaBeX64RmwFindOp(insts any, k any, n any, w any, fuel any) any {
	if ((k >= n) || (fuel <= 0)) {
		return -1
	} else if (xaBeX64RmwOp(xaAirVInstAt(insts, k), w) > 0) {
		return k
	} else if alTruthy(xaBeX64RmwPureP(xaAirVInstAt(insts, k))) {
		return xaBeX64RmwFindOp(insts, alWrap((k + 1)), n, w, alWrap((fuel - 1)))
	} else {
		return -1
	}
}

// GPR of var operand o under the function's allocation, or -1 when it is not a register-resident var.
// local
func xaBeX64RmwGpr(o any, ctx any) any {
	if alEq(xaAirVOpTag(o), alSym("var")) {
		return xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(o), alAt(ctx, 2), alAt(ctx, 3), alAt(ctx, 4)))
	} else {
		return -1
	}
}

// True when `ins` is a plain i64 `l.load`/`l.store` whose first two non-type operands are vars named p and o.
// local
func xaBeX64RmwMemP(ins any, opname any, p any, o any) any {
	args := xaAirInstArgs(ins)
	return (alEqual(alStr(xaAirInstOp(ins)), opname) &&
		alEq(xaAirVOpTag(alHead(args)), alSym("imm-type")) &&
		alEqual(alStr(xaAirVOpArg1(alHead(args))), "i64") &&
		alEq(xaAirVOpTag(nth(1, args)), alSym("var")) &&
		alEq(xaAirVOpTag(nth(2, args)), alSym("var")) &&
		((p == nil) ||
			(alEqual(xaAirVOpArg1(nth(1, args)), p) && alEqual(xaAirVOpArg1(nth(2, args)), o))))
}

// Records one fusible triple starting at load index i of a block in m: the load and combine are skipped and the
// store becomes `(op [b+i], x)`. Requires single-use i64 results, the combine directly before the store, the same
// register-resident base/offset vars on both memory ops, and only pure ops between load and combine.
// local
func xaBeX64RmwAt(insts any, i any, n any, ctx any, m any) any {
	ld := xaAirVInstAt(insts, i)
	ds := xaAirInstDsts(ld)
	if (!(pairp(ds) &&
		(alTail(ds) == nil) &&
		alEqual(alStr(xaAirVDstType(alHead(ds))), "i64") &&
		alTruthy(xaBeX64RmwMemP(ld, "l.load", nil, nil)))) {
		return m
	} else {
		w := xaAirVDstName(alHead(ds))
		args := xaAirInstArgs(ld)
		p := xaAirVOpArg1(nth(1, args))
		o := xaAirVOpArg1(nth(2, args))
		k := func() any { if alEqual(xaBeX64UseCnt(alAt(ctx, 8), w), 1) { return xaBeX64RmwFindOp(insts, alWrap((i + 1)), n, w, 8) }; return -1 }()
		a := func() any { if (k >= 0) { return xaAirVInstAt(insts, k) }; return nil }()
		ads := func() any { if (a == nil) { return nil }; return xaAirInstDsts(a) }()
		nw := func() any { if (pairp(ads) && (alTail(ads) == nil) && alEqual(alStr(xaAirVDstType(alHead(ads))), "i64")) { return xaAirVDstName(alHead(ads)) }; return nil }()
		s := func() any { if ((!(nw == nil)) && (alWrap((k + 1)) < n)) { return xaAirVInstAt(insts, alWrap((k + 1))) }; return nil }()
		sv := func() any { if (s == nil) { return nil }; return nth(3, xaAirInstArgs(s)) }()
		bg := xaBeX64RmwGpr(nth(1, args), ctx)
		ig := xaBeX64RmwGpr(nth(2, args), ctx)
		if (!((!(s == nil)) &&
			alTruthy(xaBeX64RmwMemP(s, "l.store", p, o)) &&
			alEq(xaAirVOpTag(sv), alSym("var")) &&
			alEqual(xaAirVOpArg1(sv), nw) &&
			alEqual(xaBeX64UseCnt(alAt(ctx, 8), nw), 1) &&
			(alTruthy(xaBeX64SibRegsOkP(bg, ig)) || alTruthy(xaBeX64SibRegsOkP(ig, bg))))) {
			return m
		} else {
			aargs := xaAirInstArgs(a)
			x := func() any { if (alEq(xaAirVOpTag(alHead(aargs)), alSym("var")) && alEqual(xaAirVOpArg1(alHead(aargs)), w)) { return nth(1, aargs) }; return alHead(aargs) }()
			swap := (!(alTruthy(xaBeX64SibRegsOkP(bg, ig))))
			if (!(alEq(xaAirVOpTag(x), alSym("var")) ||
				(alEq(xaAirVOpTag(x), alSym("imm-i")) && alTruthy(xaBeX64I32Fits(xaAirVOpArg1(x)))))) {
				return m
			} else {
				return alPut(alPut(alPut(m, alCat("s:", w), true), alCat("s:", nw), true), alCat("r:", nw), []any{
					func() any { if alTruthy(swap) { return ig }; return bg }(),
					func() any { if alTruthy(swap) { return bg }; return ig }(),
					x,
					xaBeX64RmwOp(a, w),
				})
			}
		}
	}
}

// Scans instructions i..n-1 of one block for fusible read-modify-write triples.
// local
func xaBeX64RmwInsts(insts any, i any, n any, ctx any, m any) any {
	if (i >= n) {
		return m
	} else {
		return xaBeX64RmwInsts(insts, alWrap((i + 1)), n, ctx, xaBeX64RmwAt(insts, i, n, ctx, m))
	}
}

// Scans blocks i..n-1.
// local
func xaBeX64RmwBlks(blks any, i any, n any, ctx any, m any) any {
	if (i >= n) {
		return m
	} else {
		insts := xaAirBlkInsts(xaAirVBlkAt(blks, i))
		return xaBeX64RmwBlks(
			blks,
			alWrap((i + 1)),
			n,
			ctx,
			xaBeX64RmwInsts(insts, 0, xaAirVNinsts(insts), ctx, m),
		)
	}
}

// Map of the fused read-modify-write triples of a function (keys "s:<load or combine dst>" are skipped,
// "r:<combine dst>" gives the store's `(base-gpr idx-gpr x-operand alu-op)`), or nil when there is none.
func xaBeX64RmwMap(airFn any, ctx any) any {
	blks := xaAirFnBlocks(airFn)
	m := xaBeX64RmwBlks(blks, 0, xaAirVNblks(blks), ctx, map[any]any{})
	if (alLen(m) == 0) {
		return nil
	} else {
		return m
	}
}

// True for the ALU opcodes a read-modify-write (190) may name.
func xaBeX64RmwAluP(op any) any {
	return (numberp(op) && (!f64p(op)) && (op >= 23) && (op <= 27))
}

// The fusion entry of AIR instruction ins (ctx slot 15): 'skip for a fused load or combine, the store's entry for a
// fused store, else nil.
func xaBeX64RmwEntry(ctx any, ins any) any {
	m := func() any { if (alLen(ctx) > 15) { return alAt(ctx, 15) }; return nil }()
	if (m == nil) {
		return nil
	} else {
		ds := xaAirInstDsts(ins)
		if (pairp(ds) && (alTail(ds) == nil) && alHas(m, alCat("s:", xaAirVDstName(alHead(ds))))) {
			return alSym("skip")
		} else if ((ds == nil) &&
			alEqual(alStr(xaAirInstOp(ins)), "l.store") &&
			pairp(alTail(alTail(alTail(xaAirInstArgs(ins))))) &&
			alEq(xaAirVOpTag(nth(3, xaAirInstArgs(ins))), alSym("var"))) {
			return alGet(m, alCat("r:", xaAirVOpArg1(nth(3, xaAirInstArgs(ins)))))
		} else {
			return nil
		}
	}
}

// True when one of instructions i..j-1 (below n) belongs to a fused read-modify-write triple, so no lookahead
// fusion may consume it (its load or combine is skipped and its store reads the operands' registers).
func xaBeX64RmwNearP(ctx any, insts any, i any, j any, n any) any {
	if ((i >= j) || (i >= n) || (!(alLen(ctx) > 15)) || (alAt(ctx, 15) == nil)) {
		return nil
	} else if (!(xaBeX64RmwEntry(ctx, xaAirVInstAt(insts, i)) == nil)) {
		return true
	} else {
		return xaBeX64RmwNearP(ctx, insts, alWrap((i + 1)), j, n)
	}
}

// Emits a fused store `(190 b i x 0 op)`, loading an immediate or spilled combine operand into r11 first.
func xaBeX64EmitRmw(e any, ctx any, st any) any {
	x := nth(2, e)
	xg := xaBeX64RmwGpr(x, ctx)
	if (xg >= 0) {
		return xaBeX64Emit([]any{190, nth(0, e), nth(1, e), xg, 0, nth(3, e)}, st)
	} else {
		__th_1 := st
		__th_2 := xaBeX64LoadOpGpr(x, 11, alAt(ctx, 2), alAt(ctx, 3), alAt(ctx, 4), nil, alAt(ctx, 1), __th_1)
		return xaBeX64Emit([]any{190, nth(0, e), nth(1, e), 11, 0, nth(3, e)}, __th_2)
	}
}

// Map each block id to the ids of its distinct CFG predecessors (terminator and `h.catch.enter` successors).
// !unique: acc: !map, -> !map
func xaBeX64PredSets(blks any, b any, nb any, bmap any, acc map[any]any) map[any]any {
	if (b >= nb) {
		return acc
	} else {
		return xaBeX64PredSets(
			blks,
			alWrap((b + 1)),
			nb,
			bmap,
			xaBeX64PredAdd(b, xaAirOptBlkSuccs(xaAirVBlkAt(blks, b), bmap), acc),
		)
	}
}

// Record block `b` as a predecessor of every successor id in `ss`.
// !unique: acc: !map, -> !map
func xaBeX64PredAdd(b any, ss any, acc map[any]any) map[any]any {
	if (ss == nil) {
		return acc
	} else {
		return xaBeX64PredAdd(b, alTail(ss), alPut(acc, alHead(ss), alCons(b, alGet(acc, alHead(ss)))))
	}
}

// Layout align map with fallthrough-only blocks marked `'ft`; skipped when no non-entry block is a loop header.
func xaBeX64FtAlignM(ord any, blks any, bmap any, alignM any) any {
	nb := xaAirVNblks(blks)
	if ((nb <= 1) || (!(alTruthy(xaBeX64BlksHasLhP(blks, 1, nb))))) {
		return alignM
	} else {
		return xaBeX64FtAlignLoop(ord, nil, xaBeX64PredSets(blks, 0, nb, bmap, map[any]any{}), alignM)
	}
}

// Walk the layout order `ord` (previous block id `prev`) marking fallthrough-only blocks with no align record.
func xaBeX64FtAlignLoop(ord any, prev any, pc any, alignM any) any {
	if (ord == nil) {
		return alignM
	} else {
		bid := alHead(ord)
		ps := func() any { if alHas(pc, bid) { return alGet(pc, bid) }; return nil }()
		ft := ((!(prev == nil)) &&
			pairp(ps) &&
			(alTail(ps) == nil) &&
			alEqual(alHead(ps), prev) &&
			((alignM == nil) || (!(alHas(alignM, bid)))))
		return xaBeX64FtAlignLoop(
			alTail(ord),
			bid,
			pc,
			func() any { if alTruthy(ft) { return alPut(func() any { if (alignM == nil) { return map[any]any{} }; return alignM }(), bid, alSym("ft")) }; return alignM }(),
		)
	}
}

// Emit prologue, entry parameter setup, and lowered hot+cold blocks into one x86-64 IR instruction list with optional
// `sv-m` and `td`, finishing with stack-guard sinking onto the function's frame pushes.
func xaBeX64EmitFnBodySvTd(airLFn any, raRes any, locMap any, vmap any, fr any, fnLblMap any, dataMap any, fnLbl any, entryAliases any, noguardP any, blkLblMap any, bmap any, useCntM any, bjoinM any, emitOrd any, target any, cloSelfVids any, cmod1 any, svM any, td any) any {
	blks := xaAirFnBlocks(airLFn)
	fscanFl := func() any { if (alLen(fr) > 26) { return alAt(fr, 26) }; return nil }()
	hasSw := func() any { if (fscanFl == nil) { return alHead(xaBeX64FnHasJtblOrFpP(blks, 0, xaAirVNblks(blks), nil, nil)) }; return (!((fscanFl & 8) == 0)) }()
	hasFpGet := func() any { if (fscanFl == nil) { return alTail(xaBeX64FnHasJtblOrFpP(blks, 0, xaAirVNblks(blks), nil, nil)) }; return (!((fscanFl & 4) == 0)) }()
	jblRes := func() any {
		if alTruthy(hasSw) {
			return xaBeX64AllocJtblBlkLbls(
				airLFn,
				emitOrd,
				bmap,
				bjoinM,
				[]any{
					fnLblMap,
					dataMap,
					locMap,
					vmap,
					fr,
					raRes,
					blkLblMap,
					bmap,
					useCntM,
					bjoinM,
					nil,
					nil,
					nil,
					td,
				},
				cmod1,
			)
		} else {
			return alCons(nil, cmod1)
		}
	}()
	jtblBlkM := alHead(jblRes)
	cmod2 := alTail(jblRes)
	layout := xaAirOptLoopLayout(emitOrd, blks, bmap, nil, nil)
	ctx0 := []any{
		fnLblMap,
		dataMap,
		locMap,
		vmap,
		fr,
		raRes,
		blkLblMap,
		bmap,
		useCntM,
		bjoinM,
		xaBeX64FtAlignM(alHead(layout), blks, bmap, alTail(layout)),
		xaBeX64SavePlanMap(xaAirRaResSavePlan(raRes), map[any]any{}),
		jtblBlkM,
		td,
		xaBeX64NzCtzMap(airLFn),
		nil,
	}
	ctx := vecSet(ctx0, 15, xaBeX64RmwMap(airLFn, ctx0))
	st0 := []any{nil, nil, xaDwsX64Reset(cmod2)}
	st1 := xaBeX64EmitPrologueOpts(fnLbl, entryAliases, noguardP, fr, st0)
	st2 := xaBeX64EmitEntryParams(airLFn, raRes, locMap, vmap, fr, target, cloSelfVids, st1)
	st3 := xaBeX64LowerBlksLoop(alHead(layout), airLFn, ctx, st2)
	dbgM := xaDwsX64Map(st3)
	coldIr := reverse(nth(1, st3))
	irRaw := xaRevPrepend(nth(0, st3), coldIr)
	coldFirst := func() any { if (coldIr == nil) { return nil }; return alHead(coldIr) }()
	coldSet0 := xaBeX64ColdLblSet(alHead(layout), blks, bjoinM, blkLblMap, nil)
	gcdColdM := func() any { if (pairp(coldFirst) && (alHead(coldFirst) == 0)) { return alPut(func() any { if (coldSet0 == nil) { return map[any]any{} }; return coldSet0 }(), nth(1, coldFirst), true) }; return coldSet0 }()
	callArM := func() any { if ((func() any { if (fscanFl == nil) { return 17 }; return fscanFl }() & 17) == 0) { return nil }; return xaBeX64CollectFnArities(blks, 0, xaAirVNblks(blks), fnLblMap, map[any]any{}) }()
	isrP := xaAirVHasAttrP(xaAirFnAttrs(airLFn), "isr")
	mvRetP := (xaBeX64RetGprCount(xaAirFnRets(airLFn), 0) >= 2)
	irPeep := func() any {
		if alTruthy(isrP) {
			return irRaw
		} else {
			return xaBeX64PeepholeSvEx(
				irRaw,
				fr,
				hasSw,
				hasFpGet,
				cmod1,
				nth(2, st3),
				coldFirst,
				callArM,
				svM,
				mvRetP,
			)
		}
	}()
	irRcs := func() any { if alTruthy(isrP) { return irPeep }; return xaBeX64RemapCalleeSavedEx(irPeep, fr, cloSelfVids, hasFpGet, callArM, mvRetP) }()
	irGcd := func() any { if alTruthy(isrP) { return xaBeX64TrimFrame(irRcs, fr) }; return xaBeX64Gcd(xaBeX64TrimFrame(irRcs, fr), fr, cmod1, nth(2, st3), gcdColdM) }()
	ccwRes := func() any {
		if alTruthy(isrP) {
			return alCons(irGcd, nth(2, st3))
		} else {
			return xaBeX64ColdCallWrap(
				irGcd,
				airLFn,
				fr,
				gcdColdM,
				cloSelfVids,
				hasSw,
				hasFpGet,
				callArM,
				nth(2, st3),
			)
		}
	}()
	swRes := func() any { if alTruthy(isrP) { return ccwRes }; return xaBeX64ShrinkWrapEx(alHead(ccwRes), airLFn, fr, fnLbl, noguardP, svM, useCntM, alTail(ccwRes)) }()
	fxRes := xaBeX64FixExtJcc(alHead(swRes), fr, alTail(swRes), (!(alEq(irRcs, irPeep))))
	irDead := xaBeX64DropDeadBlks(alHead(fxRes), nil)
	irClean := func() any { if alTruthy(isrP) { return irDead }; return xaBeX64CompactRawFrame(irDead, airLFn, fr, noguardP, hasFpGet) }()
	return xaDwsX64FinishFn(
		xaBeX64GuardSink(irClean, alTail(fxRes)),
		dbgM,
		fnLbl,
		airLFn,
		locMap,
		vmap,
		fr,
		(!(alEq(irRcs, irPeep))),
		(!(alEq(irClean, irDead))),
		alTail(fxRes),
	)
}

// Emit prologue, entry parameter setup, and lowered hot+cold blocks into one x86-64 IR instruction list with optional `sv-m`.
func xaBeX64EmitFnBodySv(airLFn any, raRes any, locMap any, vmap any, fr any, fnLblMap any, dataMap any, fnLbl any, entryAliases any, noguardP any, blkLblMap any, bmap any, useCntM any, bjoinM any, emitOrd any, target any, cloSelfVids any, cmod1 any, svM any) any {
	return xaBeX64EmitFnBodySvTd(
		airLFn,
		raRes,
		locMap,
		vmap,
		fr,
		fnLblMap,
		dataMap,
		fnLbl,
		entryAliases,
		noguardP,
		blkLblMap,
		bmap,
		useCntM,
		bjoinM,
		emitOrd,
		target,
		cloSelfVids,
		cmod1,
		svM,
		nil,
	)
}

// Emit prologue, entry parameter setup, and lowered hot+cold blocks into one x86-64 IR instruction list.
func xaBeX64EmitFnBodyEx(airLFn any, raRes any, locMap any, vmap any, fr any, fnLblMap any, dataMap any, fnLbl any, entryAliases any, noguardP any, blkLblMap any, bmap any, useCntM any, bjoinM any, emitOrd any, target any, cloSelfVids any, cmod1 any) any {
	return xaBeX64EmitFnBodySv(
		airLFn,
		raRes,
		locMap,
		vmap,
		fr,
		fnLblMap,
		dataMap,
		fnLbl,
		entryAliases,
		noguardP,
		blkLblMap,
		bmap,
		useCntM,
		bjoinM,
		emitOrd,
		target,
		cloSelfVids,
		cmod1,
		nil,
	)
}

// Split a counted frame's IR at the end of its prologue: entry labels, optional stack guard, push rbp,
// mov rbp, rsp, push-i N-TOT, the saved-root pushes ROOTS, exactly N-TOT - |ROOTS| nil pushes, then an optional
// sub rsp. Returns (reversed-prefix-with-push-i-of-|ROOTS| raw-sub rest), or nil for any other shape.
func xaBeX64GcdSplit(xs any, nTot any, roots any, k any, phase any, acc any) any {
	if (xs == nil) {
		return nil
	} else {
		ins := alHead(xs)
		__xar_case_k := phase
		switch __xar_case_k {
		case 0:
			if (alHead(ins) == 0) {
				return xaBeX64GcdSplit(alTail(xs), nTot, roots, k, 0, alCons(ins, acc))
			} else if alEqual(ins, []any{70, 11, 504}) {
				return xaBeX64GcdSplit(alTail(xs), nTot, roots, k, 0, alCons(ins, acc))
			} else if alEqual(ins, []any{22, 4, 11}) {
				return xaBeX64GcdSplit(alTail(xs), nTot, roots, k, 0, alCons(ins, acc))
			} else if alEqual(ins, []any{5, "be", "rt_sb_stack_err"}) {
				return xaBeX64GcdSplit(alTail(xs), nTot, roots, k, 0, alCons(ins, acc))
			} else if alEqual(ins, []any{18, 5}) {
				return xaBeX64GcdSplit(alTail(xs), nTot, roots, k, 1, alCons(ins, acc))
			} else {
				return nil
			}
		case 1:
			if alEqual(ins, []any{1, 5, 4}) {
				return xaBeX64GcdSplit(alTail(xs), nTot, roots, k, 2, alCons(ins, acc))
			} else {
				return nil
			}
		case 2:
			if alEqual(ins, []any{20, nTot}) {
				return xaBeX64GcdSplit(alTail(xs), nTot, roots, k, 3, alCons([]any{20, k}, acc))
			} else {
				return nil
			}
		case 3:
			if (!(roots == nil)) {
				if alEqual(ins, []any{18, xaBeX64GprId(alHead(roots))}) {
					return xaBeX64GcdSplit(alTail(xs), nTot, alTail(roots), k, 3, alCons(ins, acc))
				} else {
					return nil
				}
			} else {
				return xaBeX64GcdSkipNils(xs, alWrap((nTot - k)), acc)
			}
		default:
			return nil
		}
	}
}

// Drop exactly n nil pushes (push-i 7) and an optional following sub rsp (see xa-be-x64-gcd-split).
func xaBeX64GcdSkipNils(xs any, n any, acc any) any {
	if (n > 0) {
		if ((!(xs == nil)) && alEqual(alHead(xs), []any{20, 7})) {
			return xaBeX64GcdSkipNils(alTail(xs), alWrap((n - 1)), acc)
		} else {
			return nil
		}
	} else if ((!(xs == nil)) &&
		(alHead(alHead(xs)) == 12) &&
		alEqual(nth(1, alHead(xs)), 4) &&
		numberp(nth(2, alHead(xs)))) {
		return []any{acc, nth(2, alHead(xs)), alTail(xs)}
	} else {
		return []any{acc, 0, xs}
	}
}

// True when `lbl` is a machine-checked fatal runtime trap emitted by `xa-be-x64-emit-trap-call*` or fuel tick
// that never returns to the instruction after `call` (so the trailing `pause` is an unreachable exit for `xa-gcd-run`).
func xaBeX64GcdNoreturnLblP(lbl any) any {
	return (stringp(lbl) &&
		(((alLen(lbl) > 7) && alEqual(alSub(lbl, 0, 7), "rt_err_")) ||
			alEqual(lbl, "rt_prim_oob") ||
			alEqual(lbl, "rt_prim_oob_val") ||
			alEqual(lbl, "rt_div_zero") ||
			alEqual(lbl, "rt_sb_cap_err") ||
			alEqual(lbl, "rt_sb_stack_err") ||
			alEqual(lbl, "rt_sandbox_fuel_err") ||
			alEqual(lbl, "rt_gc_oom") ||
			alEqual(lbl, "rt_fatal_str") ||
			alEqual(lbl, "rt_b_error")))
}

// Produce a 1-to-1 same-index shadow instruction list for `xa-gcd-run` where any `(75)` (`pause`) immediately after
// a fatal trap call becomes `(46 0)` (an unreachable exit event in `xa-gcd-fwd`), preventing GC-slot liveness from
// bleeding backward from unrelated cold blocks through `pause` to function entry.
func xaBeX64GcdMarkTraps(xs any, prevTrapP any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		if (alTruthy(prevTrapP) && (op == 75)) {
			return xaBeX64GcdMarkTraps(alTail(xs), nil, alCons([]any{46, 0}, acc))
		} else {
			return xaBeX64GcdMarkTraps(
				alTail(xs),
				alAnd((op == 9), func() any { return xaBeX64GcdNoreturnLblP(nth(1, ins)) }),
				alCons(ins, acc),
			)
		}
	}
}

// True when any planned dynamic GC count store falls inside hot code (`idx < cold-idx`).
func xaBeX64GcdHasHotPlanP(plan any, coldIdx any) any {
	if (plan == nil) {
		return nil
	} else if (alHead(alHead(plan)) < coldIdx) {
		return true
	} else {
		return xaBeX64GcdHasHotPlanP(alTail(plan), coldIdx)
	}
}

// Split the hot prefix `0 .. cold-idx - 1` into basic blocks `(vec bid max-plan succs ft-p has-ind)`
// and `lbl -> bid` map, recording the largest planned GC count store inside each hot block.
func xaBeX64GcdHotBlks(xs any, i any, coldIdx any, plan any, bid any, curMp any, curSucc any, curInd any, hasIns any, lblM any, acc any) any {
	if ((xs == nil) || (i >= coldIdx)) {
		acc1 := func() any { if alTruthy(hasIns) { return alCons([]any{bid, curMp, curSucc, nil, curInd}, acc) }; return acc }()
		return alCons(xaAirListToVec(reverse(acc1)), lblM)
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		pHit := (pairp(plan) && (alHead(alHead(plan)) == i))
		mp1 := func() any { if alTruthy(pHit) { return xaBeX64Max2(curMp, nth(2, alHead(plan))) }; return curMp }()
		plan1 := func() any { if alTruthy(pHit) { return alTail(plan) }; return plan }()
		if (op == 0) {
			if (!alTruthy(hasIns)) {
				return xaBeX64GcdHotBlks(
					alTail(xs),
					alWrap((i + 1)),
					coldIdx,
					plan1,
					bid,
					mp1,
					curSucc,
					curInd,
					nil,
					alPut(lblM, nth(1, ins), bid),
					acc,
				)
			} else {
				nbid := alWrap((bid + 1))
				return xaBeX64GcdHotBlks(
					alTail(xs),
					alWrap((i + 1)),
					coldIdx,
					plan1,
					nbid,
					0,
					nil,
					nil,
					nil,
					alPut(lblM, nth(1, ins), nbid),
					alCons([]any{bid, curMp, curSucc, true, curInd}, acc),
				)
			}
		} else if ((op == 5) || (op == 6)) {
			return xaBeX64GcdHotBlks(
				alTail(xs),
				alWrap((i + 1)),
				coldIdx,
				plan1,
				bid,
				mp1,
				alCons(nth(2, ins), curSucc),
				curInd,
				true,
				lblM,
				acc,
			)
		} else if ((op == 7) || (op == 8)) {
			return xaBeX64GcdHotBlks(
				alTail(xs),
				alWrap((i + 1)),
				coldIdx,
				plan1,
				alWrap((bid + 1)),
				0,
				nil,
				nil,
				nil,
				lblM,
				alCons([]any{bid, mp1, alCons(nth(1, ins), curSucc), nil, curInd}, acc),
			)
		} else if ((op == 21) || (op == 46)) {
			return xaBeX64GcdHotBlks(
				alTail(xs),
				alWrap((i + 1)),
				coldIdx,
				plan1,
				alWrap((bid + 1)),
				0,
				nil,
				nil,
				nil,
				lblM,
				alCons([]any{bid, mp1, curSucc, nil, curInd}, acc),
			)
		} else if (op == 60) {
			return xaBeX64GcdHotBlks(
				alTail(xs),
				alWrap((i + 1)),
				coldIdx,
				plan1,
				alWrap((bid + 1)),
				0,
				nil,
				nil,
				nil,
				lblM,
				alCons([]any{bid, mp1, curSucc, nil, true}, acc),
			)
		} else {
			return xaBeX64GcdHotBlks(
				alTail(xs),
				alWrap((i + 1)),
				coldIdx,
				plan1,
				bid,
				mp1,
				curSucc,
				curInd,
				true,
				lblM,
				acc,
			)
		}
	}
}

// Return true if any label in `succs` resolves in `lbl-m` to a hot block id `<= bid` (a hot back-edge).
func xaBeX64GcdHasBackP(succs any, bid any, lblM any) any {
	if (succs == nil) {
		return nil
	} else if alTruthy(func() any {
		tbid := alGet(lblM, alHead(succs))
		return ((!(tbid == nil)) && (tbid <= bid))
	}()) {
		return true
	} else {
		return xaBeX64GcdHasBackP(alTail(succs), bid, lblM)
	}
}

// Seed `in-loop` with every hot block containing a direct hot back-edge (`tbid <= bid`).
func xaBeX64GcdSeedBack(blks any, i any, nb any, lblM any, m any) any {
	if (i >= nb) {
		return m
	} else {
		b := alVecRef(blks, i)
		return xaBeX64GcdSeedBack(
			blks,
			alWrap((i + 1)),
			nb,
			lblM,
			func() any { if alTruthy(xaBeX64GcdHasBackP(alAt(b, 2), i, lblM)) { return alPut(m, i, true) }; return m }(),
		)
	}
}

// Return true if any label in `succs` targets a block marked in `in-loop`.
func xaBeX64GcdSuccInLoopP(succs any, lblM any, inLoop any) any {
	if (succs == nil) {
		return nil
	} else if alTruthy(func() any {
		tbid := alGet(lblM, alHead(succs))
		return ((!(tbid == nil)) && alHas(inLoop, tbid))
	}()) {
		return true
	} else {
		return xaBeX64GcdSuccInLoopP(alTail(succs), lblM, inLoop)
	}
}

// One backward sweep marking every hot block that can reach a hot back-edge (excluding indirect jump-table
// dispatch targets whose arms exit without looping).
func xaBeX64GcdLoopSweep(blks any, i any, nb any, lblM any, inLoop any, chg any) any {
	if (i < 0) {
		return alCons(inLoop, chg)
	} else if alHas(inLoop, i) {
		return xaBeX64GcdLoopSweep(blks, alWrap((i - 1)), nb, lblM, inLoop, chg)
	} else {
		b := alVecRef(blks, i)
		reach := alOr(
			alAnd(
				alAt(b, 3),
				func() any {
					return ((alWrap((i + 1)) < nb) && alHas(inLoop, alWrap((i + 1))))
				},
			),
			func() any {
				return xaBeX64GcdSuccInLoopP(alAt(b, 2), lblM, inLoop)
			},
		)
		if alTruthy(reach) {
			return xaBeX64GcdLoopSweep(blks, alWrap((i - 1)), nb, lblM, alPut(inLoop, i, true), true)
		} else {
			return xaBeX64GcdLoopSweep(blks, alWrap((i - 1)), nb, lblM, inLoop, chg)
		}
	}
}

// Iterate backward hot-loop reachability to a fixed point (capped at 24 sweeps; returns nil on non-convergence).
func xaBeX64GcdLoopFix(blks any, nb any, lblM any, inLoop any, iter any) any {
	if (iter >= 24) {
		return nil
	} else {
		r := xaBeX64GcdLoopSweep(blks, alWrap((nb - 1)), nb, lblM, inLoop, nil)
		if alTruthy(alTail(r)) {
			return xaBeX64GcdLoopFix(blks, nb, lblM, alHead(r), alWrap((iter + 1)))
		} else {
			return alHead(r)
		}
	}
}

// Raise floor `fl` to cover every planned GC count store that sits in a block reaching a hot loop back-edge.
func xaBeX64GcdMaxLoopPlan(blks any, i any, nb any, inLoop any, fl any) any {
	if (i >= nb) {
		return fl
	} else {
		b := alVecRef(blks, i)
		mp := alAt(b, 1)
		return xaBeX64GcdMaxLoopPlan(
			blks,
			alWrap((i + 1)),
			nb,
			inLoop,
			func() any { if ((mp > fl) && alHas(inLoop, i)) { return mp }; return fl }(),
		)
	}
}

// Compute a loop-safe prologue GC count floor so hot loops never execute per-iteration `[rbp-8]` count stores.
func xaBeX64GcdSafeFloor(bodyGcd any, coldIdx any, plan any, fl any, nTot any) any {
	if (!(alTruthy(xaBeX64GcdHasHotPlanP(plan, coldIdx)))) {
		return fl
	} else {
		hb := xaBeX64GcdHotBlks(bodyGcd, 0, coldIdx, plan, 0, 0, nil, nil, nil, map[any]any{}, nil)
		blks := alHead(hb)
		lblM := alTail(hb)
		nb := alLen(blks)
		seed := xaBeX64GcdSeedBack(blks, 0, nb, lblM, map[any]any{})
		if (alLen(seed) == 0) {
			return fl
		} else {
			inLoop := xaBeX64GcdLoopFix(blks, nb, lblM, seed, 0)
			if (inLoop == nil) {
				return nTot
			} else {
				return xaBeX64GcdMaxLoopPlan(blks, 0, nb, inLoop, fl)
			}
		}
	}
}

// Filter a dynamic GC count plan for a raised prologue floor `fl2`, dropping entries already covered by `fl2`
// and clearing fill bits for slots `< fl2` already nil-filled in the prologue.
func xaBeX64GcdFilterPlan(plan any, fl2 any, clearM any, acc any) any {
	if (plan == nil) {
		return reverse(acc)
	} else {
		p := alHead(plan)
		cnt := nth(2, p)
		if (cnt <= fl2) {
			return xaBeX64GcdFilterPlan(alTail(plan), fl2, clearM, acc)
		} else {
			return xaBeX64GcdFilterPlan(
				alTail(plan),
				fl2,
				clearM,
				alCons([]any{nth(0, p), (nth(1, p) & clearM), cnt}, acc),
			)
		}
	}
}

// Running GC slot counts for a counted -O2 frame (see xa-gcd-run): the prologue pushes the saved-root count instead
// of n-tot and reserves the remaining GC slots without nil-filling them; count stores and nil fills precede the
// safepoints that need them. Returns IR unchanged when the prologue has another shape or the pass declines.
func xaBeX64Gcd(ir any, fr any, cmodIn any, cmodOut any, coldFirst any) any {
	if ((!alTruthy(xaBeX64FrCountedP(fr))) ||
		alTruthy(xaBeX64FrFramelessP(fr)) ||
		(!alTruthy(xaCmodO2P(cmodOut)))) {
		return ir
	} else {
		nTot := xaBeX64FrNTot(fr)
		roots := xaBeX64FrSavedRoots(fr)
		k := xaListLen(roots)
		sp := func() any { if (k < nTot) { return xaBeX64GcdSplit(ir, nTot, roots, k, 0, nil) }; return nil }()
		bodyGcd := func() any { if (sp == nil) { return nil }; return xaBeX64GcdMarkTraps(nth(2, sp), nil, nil) }()
		coldIdx := func() any { if (sp == nil) { return 1073741824 }; return xaBeX64GcdColdIdx(nth(2, sp), coldFirst, 0) }()
		dyn := func() any {
			if (sp == nil) {
				return nil
			} else {
				return xaGcdRunEx(
					[]any{bodyGcd},
					nTot,
					k,
					xaCmodXcmdata(cmodOut),
					xaCmodXcmdata(cmodIn),
					map[any]any{},
					coldIdx,
				)
			}
		}()
		if (dyn == nil) {
			return ir
		} else {
			fl0 := nth(2, dyn)
			plan0 := nth(1, dyn)
			ekill := nth(3, dyn)
			fl := xaBeX64GcdSafeFloor(bodyGcd, coldIdx, plan0, fl0, nTot)
			init0 := alHead(dyn)
			initm := func() any { if (fl == fl0) { return init0 }; return (((xaGcdLowmask(fl) & (ekill ^ -1)) | init0) & (xaGcdLowmask(k) ^ -1)) }()
			fullm := (xaGcdLowmask(nTot) & (xaGcdLowmask(k) ^ -1))
			if ((fl >= nTot) && (initm == fullm)) {
				return ir
			} else {
				plan := func() any {
					if (fl >= nTot) {
						return nil
					} else if (fl == fl0) {
						return plan0
					} else {
						return xaBeX64GcdFilterPlan(plan0, fl, (xaGcdLowmask(fl) ^ -1), nil)
					}
				}()
				sub := alWrap((alWrap((8 * alWrap((nTot - k)))) + nth(1, sp)))
				pre := xaBeX64GcdSetCount(nth(0, sp), k, fl, nil)
				acc := func() any { if (sub > 0) { return alCons([]any{12, 4, sub}, pre) }; return pre }()
				return reverse(xaGcdRewrite(nth(2, sp), nil, 0, plan, xaGcdEmitFills(initm, 0, acc)))
			}
		}
	}
}

// Index in XS of the first label instruction matching COLD-SPEC (a single `(0 lbl)` instruction or a map of cold
// label names -> t) that starts the out-of-line cold code, or a huge index when absent.
func xaBeX64GcdColdIdx(xs any, coldSpec any, i any) any {
	if ((xs == nil) || (coldSpec == nil)) {
		return 1073741824
	} else if pairp(coldSpec) {
		if (!(alEq(alHead(coldSpec), 0))) {
			return 1073741824
		} else if (alEq(alHead(alHead(xs)), 0) && alEqual(alHead(xs), coldSpec)) {
			return i
		} else {
			return xaBeX64GcdColdIdx(alTail(xs), coldSpec, alWrap((i + 1)))
		}
	} else if (alLen(coldSpec) == 0) {
		return 1073741824
	} else if (alEq(alHead(alHead(xs)), 0) && alHas(coldSpec, nth(1, alHead(xs)))) {
		return i
	} else {
		return xaBeX64GcdColdIdx(alTail(xs), coldSpec, alWrap((i + 1)))
	}
}

// Replace the prologue header push-i of the split prefix (a reversed list holding exactly one (20 k)) by the count
// xa-gcd-run chose (k in running mode, the largest needed count in static mode).
func xaBeX64GcdSetCount(xs any, k any, c any, acc any) any {
	if (k == c) {
		return xs
	} else if (xs == nil) {
		return reverse(acc)
	} else if alEqual(alHead(xs), []any{20, k}) {
		return xaRevPrepend(acc, alCons([]any{20, c}, alTail(xs)))
	} else {
		return xaBeX64GcdSetCount(alTail(xs), k, c, alCons(alHead(xs), acc))
	}
}

// Emit a function body via `xa-be-x64-emit-fn-body-ex` with boolean-join jump threading disabled.
func xaBeX64EmitFnBody(airLFn any, raRes any, locMap any, vmap any, fr any, fnLblMap any, dataMap any, fnLbl any, entryAliases any, noguardP any, blkLblMap any, bmap any, useCntM any, emitOrd any, target any, cloSelfVids any, cmod1 any) any {
	return xaBeX64EmitFnBodyEx(
		airLFn,
		raRes,
		locMap,
		vmap,
		fr,
		fnLblMap,
		dataMap,
		fnLbl,
		entryAliases,
		noguardP,
		blkLblMap,
		bmap,
		useCntM,
		nil,
		emitOrd,
		target,
		cloSelfVids,
		cmod1,
	)
}

// Scan one AIR-L function's block terminators for single-value return eligibility, returning `(cons ok-p tail-dep-lbls)`.
func xaBeX64SvScanBlks(blks any, i any, n any, fnLblMap any, deps any) any {
	if (i >= n) {
		return alCons(true, deps)
	} else {
		blk := xaAirVBlkAt(blks, i)
		tm := xaAirBlkTerm(blk)
		if (tm == nil) {
			return xaBeX64SvScanBlks(blks, alWrap((i + 1)), n, fnLblMap, deps)
		} else {
			top0 := xaAirTermOp(tm)
			top := func() any {
				if stringp(top0) {
					return top0
				} else if symbolp(top0) {
					return alStr(top0)
				} else {
					return alStr(top0)
				}
			}()
			targs := xaAirTermArgs(tm)
			if alEqual(top, "ret") {
				if (xaListLen(targs) > 1) {
					return alCons(nil, nil)
				} else {
					return xaBeX64SvScanBlks(blks, alWrap((i + 1)), n, fnLblMap, deps)
				}
			} else if (alEqual(top, "tailcall") || alEqual(top, "tailcall.u")) {
				flbl := xaBeX64FnLbl(xaAirVCalleeName(targs), fnLblMap)
				return xaBeX64SvScanBlks(blks, alWrap((i + 1)), n, fnLblMap, alCons(flbl, deps))
			} else if alEqual(top, "tailcall.rt") {
				rnm := xaAirVCalleeName(targs)
				if alTruthy(xaBeX64PeepRtSvP(rnm)) {
					return xaBeX64SvScanBlks(blks, alWrap((i + 1)), n, fnLblMap, deps)
				} else {
					return alCons(nil, nil)
				}
			} else if (alEqual(top, "tailcall.clo") || alEqual(top, "h.catch-ret")) {
				return alCons(nil, nil)
			} else {
				return xaBeX64SvScanBlks(blks, alWrap((i + 1)), n, fnLblMap, deps)
			}
		}
	}
}

// Initial optimistic scan over `funcs`, returning `(cons sv-map dep-alist)` for greatest-fixpoint single-value pruning.
func xaBeX64SvInitLoop(funcs any, fnLblMap any, svM any, deps any) any {
	if (funcs == nil) {
		return alCons(svM, deps)
	} else {
		fn := alHead(funcs)
		blks := xaAirFnBlocks(fn)
		flbl := xaBeX64FnLbl(xaAirFnName(fn), fnLblMap)
		sr := func() any { if alTruthy(xaAirFnNoSvClearP(fn)) { return alCons(nil, nil) }; return xaBeX64SvScanBlks(blks, 0, xaAirVNblks(blks), fnLblMap, nil) }()
		if alTruthy(alHead(sr)) {
			return xaBeX64SvInitLoop(
				alTail(funcs),
				fnLblMap,
				alPut(svM, flbl, true),
				func() any { if (alTail(sr) == nil) { return deps }; return alCons(alCons(flbl, alTail(sr)), deps) }(),
			)
		} else {
			return xaBeX64SvInitLoop(alTail(funcs), fnLblMap, svM, deps)
		}
	}
}

// Check whether every tailcall dependency label in `ds` remains present in `sv-m`.
func xaBeX64SvDepsOkP(ds any, svM any) any {
	if (ds == nil) {
		return true
	} else if (!(alHas(svM, alHead(ds)))) {
		return nil
	} else {
		return xaBeX64SvDepsOkP(alTail(ds), svM)
	}
}

// One pruning pass of greatest-fixpoint single-value analysis over `deps`, returning `(list sv-m1 next-deps changed-p)`.
func xaBeX64SvPrunePass(deps any, svM any, keep any, chg any) any {
	if (deps == nil) {
		return []any{svM, keep, chg}
	} else {
		ent := alHead(deps)
		flbl := alHead(ent)
		if (!(alHas(svM, flbl))) {
			return xaBeX64SvPrunePass(alTail(deps), svM, keep, chg)
		} else if alTruthy(xaBeX64SvDepsOkP(alTail(ent), svM)) {
			return xaBeX64SvPrunePass(alTail(deps), svM, alCons(ent, keep), chg)
		} else {
			return xaBeX64SvPrunePass(alTail(deps), alDel(svM, flbl), keep, true)
		}
	}
}

// Iterate single-value tailcall pruning to a fixed point.
func xaBeX64SvFixpoint(deps any, svM any) any {
	pr := xaBeX64SvPrunePass(deps, svM, nil, nil)
	if alTruthy(nth(2, pr)) {
		return xaBeX64SvFixpoint(nth(1, pr), nth(0, pr))
	} else {
		return nth(0, pr)
	}
}

// Compute the exact set of module function labels guaranteed to return with `gs:[224] == 0`.
func xaBeX64ComputeSvLbls(funcs any, fnLblMap any) any {
	ir := xaBeX64SvInitLoop(funcs, fnLblMap, map[any]any{}, nil)
	if (alTail(ir) == nil) {
		return alHead(ir)
	} else {
		return xaBeX64SvFixpoint(alTail(ir), alHead(ir))
	}
}

// Classify a call for transitive GC analysis. Only explicit, audited runtime
// entries qualify; an instruction-level `nogc` hint is not a transitive proof.
// local
func xaBeX64NogcCallDeps(op any, args any, attrs any, deps any) any {
	callee := xaAirVCalleeName(args)
	if ((callee == nil) || alTruthy(xaAirVHasAttrP(attrs, "safepoint"))) {
		return nil
	} else if alTruthy(xaAirVCallOpP(op)) {
		return alCons(callee, func() any { if alEq(deps, true) { return nil }; return deps }())
	} else if (alTruthy(xaBeX64RtNogcP(callee)) &&
		(!(alTruthy(stringEqAt(callee, 0, "rt_arena_")))) &&
		(!(alEqual(op, "tailcall.rt") && alTruthy(xaBeX64RtVariadicP(callee))))) {
		return deps
	} else {
		return nil
	}
}

// Scan one block's instructions. Dependencies are t (none yet), a nonempty
// list of callees, or nil for a locally unproved function.
// local
func xaBeX64NogcInstDeps(insts any, i any, n any, deps any) any {
	if ((deps == nil) || (i >= n)) {
		return deps
	} else {
		ins := xaAirVInstAt(insts, i)
		op := alStr(xaAirInstOp(ins))
		d1 := func() any {
			if (alTruthy(xaAirVCallOpP(op)) || alEqual(op, "call.rt")) {
				return xaBeX64NogcCallDeps(op, xaAirInstArgs(ins), xaAirInstAttrs(ins), deps)
			} else if (alEqual(op, "h.const") || alEqual(op, "h.refine")) {
				return deps
			} else if alTruthy(stringEqAt(op, 0, "v.")) {
				return deps
			} else if (alTruthy(stringEqAt(op, 0, "l.")) &&
				(!(alEqual(op, "l.alloc") ||
					alEqual(op, "l.alloc.fill") ||
					alEqual(op, "l.gc.poll") ||
					alEqual(op, "l.sys") ||
					alEqual(op, "l.store.wb")))) {
				return deps
			} else {
				return nil
			}
		}()
		return xaBeX64NogcInstDeps(insts, alWrap((i + 1)), n, d1)
	}
}

// Scan every block, including cold overflow paths and tail jumps that leave
// no MIR safepoint in this frame but can still allocate in the destination.
// local
func xaBeX64NogcBlkDeps(blocks any, i any, n any, deps any) any {
	if ((deps == nil) || (i >= n)) {
		return deps
	} else {
		blk := xaAirVBlkAt(blocks, i)
		ins := xaAirBlkInsts(blk)
		tm := xaAirBlkTerm(blk)
		op := alStr(xaAirTermOp(tm))
		args := xaAirTermArgs(tm)
		d1 := func() any {
			if alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(blk), "handler")) {
				return nil
			} else if (alTruthy(xaAirVCallOpP(op)) || alEqual(op, "tailcall.rt")) {
				return xaBeX64NogcCallDeps(op, args, xaAirTermAttrs(tm), deps)
			} else if (alEqual(op, "ret") ||
				alEqual(op, "jump") ||
				alEqual(op, "br") ||
				alEqual(op, "switch") ||
				alEqual(op, "unreachable")) {
				return deps
			} else if (alEqual(op, "trap") && (!(alEqual(alStr(xaAirVOpArg1(alHead(args))), "user")))) {
				return deps
			} else {
				return nil
			}
		}()
		return xaBeX64NogcBlkDeps(
			blocks,
			alWrap((i + 1)),
			n,
			xaBeX64NogcInstDeps(ins, 0, xaAirVNinsts(ins), d1),
		)
	}
}

// Collect optimistic candidates and edges. Calls to missing or GC-capable
// functions are rejected by pruning, while closed recursive cycles survive.
// local
func xaBeX64NogcInit(funcs any, candidates any, edges any) any {
	if (funcs == nil) {
		return alCons(candidates, edges)
	} else {
		fn := alHead(funcs)
		nm := xaAirFnName(fn)
		blocks := xaAirFnBlocks(fn)
		deps := xaBeX64NogcBlkDeps(blocks, 0, xaAirVNblks(blocks), true)
		return xaBeX64NogcInit(
			alTail(funcs),
			func() any { if alTruthy(deps) { return alPut(candidates, nm, true) }; return candidates }(),
			func() any { if pairp(deps) { return alCons(alCons(nm, deps), edges) }; return edges }(),
		)
	}
}

// Prove transitive no-GC over the functions actually supplied to this backend
// invocation. External callees (including other XAO shards) remain unknown.
func xaBeX64ComputeNogcFns(funcs any) any {
	init := xaBeX64NogcInit(funcs, map[any]any{}, nil)
	return xaBeX64MapOrNil(xaBeX64SvFixpoint(alTail(init), alHead(init)))
}

// Whitelist non-allocating runtime entries that never read/write `r12`/`r13` (neither inline nor out-of-line)
// and never require GC-rooted argv staging.
func xaBeX64RtNhrP(callee any) any {
	return alAnd(
		xaBeX64RtNogcP(callee),
		func() any {
			return ((!(alTruthy(stringEqAt(callee, 0, "rt_arena_")))) &&
				(!alTruthy(xaBeX64RtVariadicP(callee))) &&
				(!(alEqual(callee, "rt_rem_slot"))) &&
				(!(alEqual(callee, "rt_b_recv_stash_put"))) &&
				(!(alEqual(callee, "rt_ffi_memset"))) &&
				(!(alEqual(callee, "rt_fatal_str"))) &&
				(!(alEqual(callee, "rt_w1d_in_nursery"))) &&
				(!(alEqual(callee, "rt_w1d_vec_writable"))) &&
				(!(alEqual(callee, "rt_w1d_strbuf_writable"))) &&
				(!(alEqual(callee, "rt_b_equal"))) &&
				(!(alEqual(callee, "rt_equal_bool"))) &&
				(!(alEqual(callee, "rt_b_map_get"))) &&
				(!(alEqual(callee, "rt_b_map_has"))) &&
				(!(alEqual(callee, "rt_b_map_get_raw"))) &&
				(!(alEqual(callee, "rt_b_map_has_raw"))) &&
				(!(alEqual(callee, "rt_b_map_get_sym_raw"))) &&
				(!(alEqual(callee, "rt_b_map_has_sym_raw"))) &&
				(!(alEqual(callee, "rt_map_get_str_range"))) &&
				(!(alEqual(callee, "rt_b_fx_add"))) &&
				(!(alEqual(callee, "rt_b_fx_sub"))) &&
				(!(alEqual(callee, "rt_b_fx_mul"))) &&
				(!(alEqual(callee, "rt_b_fx_div"))) &&
				(!(alEqual(callee, "rt_b_fx_mod"))))
		},
	)
}

// Names of the raw-ABI module leaves (`no-tc`, such as Alien-S `call-leaf` targets) among the functions being compiled.
func xaBeX64LeafFns(funcs any, m any) any {
	if (funcs == nil) {
		return m
	} else if alTruthy(xaAirVHasAttrP(xaAirFnAttrs(alHead(funcs)), "no-tc")) {
		return xaBeX64LeafFns(alTail(funcs), alPut(m, xaAirFnName(alHead(funcs)), true))
	} else {
		return xaBeX64LeafFns(alTail(funcs), m)
	}
}

// A non-safepoint `call.rt` (site `nogc` hint, no GC/alloc/io effects) to a `no-tc` leaf compiled in the same module:
// the callee runs without an Alien thread context, so it cannot reach the collector, and the caller's analysis may
// treat the site as an ordinary call-graph edge whose callee body is then checked transitively.
func xaBeX64LeafCallP(op any, callee any, attrs any, leafM any) any {
	return alAnd(
		(!(leafM == nil)),
		func() any {
			return alAnd(
				alEqual(op, "call.rt"),
				func() any {
					return alAnd(
						alHas(leafM, callee),
						func() any {
							return alAnd(
								pairp(attrs),
								func() any {
									return func() any {
										ng := xaAirVGetAttr(attrs, "nogc")
										return ((!(ng == nil)) &&
											(!(alTail(ng) == nil)) &&
											((alTail(xaAirVAttrEffMask(attrs, 0, nil)) & 28) == 0))
									}()
								},
							)
						},
					)
				},
			)
		},
	)
}

// Classify a call for transitive no-heap-regs analysis (strictly stronger than `nogc`: rejects heap-reg RT helpers
// and variadic staging calls so `r12`/`r13` can be unlocked as callee-saved GPRs in uncounted frames).
// local
func xaBeX64NhrCallDeps(op any, args any, attrs any, deps any, leafM any) any {
	callee := xaAirVCalleeName(args)
	if ((callee == nil) || alTruthy(xaAirVHasAttrP(attrs, "safepoint"))) {
		return nil
	} else if alTruthy(xaAirVCallOpP(op)) {
		return alCons(callee, func() any { if alEq(deps, true) { return nil }; return deps }())
	} else if alTruthy(xaBeX64RtNhrP(callee)) {
		return deps
	} else if alTruthy(xaBeX64LeafCallP(op, callee, attrs, leafM)) {
		return alCons(callee, func() any { if alEq(deps, true) { return nil }; return deps }())
	} else {
		return nil
	}
}

// Scan one block's instructions for no-heap-regs eligibility (excluding alloc, GC, WB, syscall, hp/hl, and fp.get).
// local
func xaBeX64NhrInstDeps(insts any, i any, n any, deps any, leafM any) any {
	if ((deps == nil) || (i >= n)) {
		return deps
	} else {
		ins := xaAirVInstAt(insts, i)
		op := alStr(xaAirInstOp(ins))
		d1 := func() any {
			if (alTruthy(xaAirVCallOpP(op)) || alEqual(op, "call.rt")) {
				return xaBeX64NhrCallDeps(op, xaAirInstArgs(ins), xaAirInstAttrs(ins), deps, leafM)
			} else if (alEqual(op, "h.const") || alEqual(op, "h.refine")) {
				return deps
			} else if alTruthy(stringEqAt(op, 0, "v.")) {
				return deps
			} else if (alTruthy(stringEqAt(op, 0, "l.")) &&
				(!(alEqual(op, "l.alloc") ||
					alEqual(op, "l.alloc.fill") ||
					alEqual(op, "l.gc.poll") ||
					alEqual(op, "l.sys") ||
					alEqual(op, "l.store.wb") ||
					alEqual(op, "l.fp.get") ||
					alEqual(op, "l.arena.enter") ||
					alEqual(op, "l.arena.exit") ||
					alEqual(op, "l.hp.get") ||
					alEqual(op, "l.hp.set") ||
					alEqual(op, "l.hl.get") ||
					alEqual(op, "l.hl.set")))) {
				return deps
			} else {
				return nil
			}
		}()
		return xaBeX64NhrInstDeps(insts, alWrap((i + 1)), n, d1, leafM)
	}
}

// Scan all blocks of one function for no-heap-regs eligibility (rejecting handlers, user traps, and non-nhr calls).
// local
func xaBeX64NhrBlkDeps(blocks any, i any, n any, deps any, leafM any) any {
	if ((deps == nil) || (i >= n)) {
		return deps
	} else {
		blk := xaAirVBlkAt(blocks, i)
		ins := xaAirBlkInsts(blk)
		tm := xaAirBlkTerm(blk)
		op := alStr(xaAirTermOp(tm))
		args := xaAirTermArgs(tm)
		d1 := func() any {
			if alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(blk), "handler")) {
				return nil
			} else if (alTruthy(xaAirVCallOpP(op)) || alEqual(op, "tailcall.rt")) {
				return xaBeX64NhrCallDeps(op, args, xaAirTermAttrs(tm), deps, leafM)
			} else if (alEqual(op, "ret") ||
				alEqual(op, "jump") ||
				alEqual(op, "br") ||
				alEqual(op, "switch") ||
				alEqual(op, "unreachable")) {
				return deps
			} else if (alEqual(op, "trap") && (!(alEqual(alStr(xaAirVOpArg1(alHead(args))), "user")))) {
				return deps
			} else {
				return nil
			}
		}()
		return xaBeX64NhrBlkDeps(
			blocks,
			alWrap((i + 1)),
			n,
			xaBeX64NhrInstDeps(ins, 0, xaAirVNinsts(ins), d1, leafM),
			leafM,
		)
	}
}

// Collect optimistic no-heap-regs candidates and call-graph edges across `funcs` for GFP pruning.
// local
func xaBeX64NhrInit(funcs any, candidates any, edges any, leafM any) any {
	if (funcs == nil) {
		return alCons(candidates, edges)
	} else {
		fn := alHead(funcs)
		nm := xaAirFnName(fn)
		blocks := xaAirFnBlocks(fn)
		deps := xaBeX64NhrBlkDeps(blocks, 0, xaAirVNblks(blocks), true, leafM)
		return xaBeX64NhrInit(
			alTail(funcs),
			func() any { if alTruthy(deps) { return alPut(candidates, nm, true) }; return candidates }(),
			func() any { if pairp(deps) { return alCons(alCons(nm, deps), edges) }; return edges }(),
			leafM,
		)
	}
}

// Prove transitive no-heap-regs over `funcs`: functions in the returned map never read/write `r12`/`r13`
// directly or transitively (even across mutual recursion) and can unlock `r12`/`r13` as callee-saved GPRs.
func xaBeX64ComputeNhrFns(funcs any) any {
	init := xaBeX64NhrInit(funcs, map[any]any{}, nil, xaBeX64LeafFns(funcs, map[any]any{}))
	return xaBeX64MapOrNil(xaBeX64SvFixpoint(alTail(init), alHead(init)))
}

// Build a hoisted `(nhr-fns . nhr-target)` context once per module/chunk (or nil when no function qualifies).
func xaBeX64MkNhrCtx(funcs any, target any) any {
	if ((target == nil) || (!(alEqual(xaAirRaTgtName(target), "x86-64")))) {
		return nil
	} else {
		nhr := xaBeX64ComputeNhrFns(funcs)
		if (nhr == nil) {
			return nil
		} else {
			return alCons(nhr, xaAirRaTargetX64ForNhr(target))
		}
	}
}

// True when every callee name in `deps` equals `self-nm` (for single-function self-only no-heap-regs checks).
// local
func xaBeX64NhrAllSelfP(deps any, selfNm any) any {
	if (deps == nil) {
		return true
	} else if alEqual(alHead(deps), selfNm) {
		return xaBeX64NhrAllSelfP(alTail(deps), selfNm)
	} else {
		return nil
	}
}

// Single-function no-heap-regs check for callers without module-wide facts: succeeds on leaf, RT-nhr-only,
// or purely self-recursive functions.
func xaBeX64FnLocalNhrP(airFn any) any {
	blocks := xaAirFnBlocks(airFn)
	deps := xaBeX64NhrBlkDeps(blocks, 0, xaAirVNblks(blocks), true, nil)
	if (deps == nil) {
		return nil
	} else if alEq(deps, true) {
		return true
	} else {
		return xaBeX64NhrAllSelfP(deps, xaAirFnName(airFn))
	}
}

// Initial IPRA state `(vec leaf-m name-m lbl-m callee-m)` (no-tc no-heap-regs leaves; callee name and label -> mask;
// leaves called from inside the module), or nil.
func xaBeX64IpraInit(funcs any, nhrCtx any) any {
	nhr := func() any { if pairp(nhrCtx) { return alHead(nhrCtx) }; return nil }()
	if (!alTruthy(xaCmodMapP(nhr))) {
		return nil
	} else {
		leafM := xaBeX64IpraLeafSet(funcs, nhr, map[any]any{})
		if (alLen(leafM) == 0) {
			return nil
		} else {
			return []any{leafM, map[any]any{}, map[any]any{}, xaBeX64IpraCallees(funcs, leafM, map[any]any{})}
		}
	}
}

// Leaves in `leaf-m` that some function in `funcs` reaches through a raw leaf call (xa-be-x64-leaf-call-p).
func xaBeX64IpraCallees(funcs any, leafM any, m any) any {
	if (funcs == nil) {
		return m
	} else {
		blocks := xaAirFnBlocks(alHead(funcs))
		return xaBeX64IpraCallees(
			alTail(funcs),
			leafM,
			xaBeX64IpraCalleesBlks(blocks, 0, xaAirVNblks(blocks), leafM, m),
		)
	}
}

// Block walk of xa-be-x64-ipra-callees.
func xaBeX64IpraCalleesBlks(blocks any, i any, n any, leafM any, m any) any {
	if (i >= n) {
		return m
	} else {
		insts := xaAirBlkInsts(xaAirVBlkAt(blocks, i))
		return xaBeX64IpraCalleesBlks(
			blocks,
			alWrap((i + 1)),
			n,
			leafM,
			xaBeX64IpraCalleesInsts(insts, 0, xaAirVNinsts(insts), leafM, m),
		)
	}
}

// Instruction walk of xa-be-x64-ipra-callees.
func xaBeX64IpraCalleesInsts(insts any, j any, n any, leafM any, m any) any {
	if (j >= n) {
		return m
	} else {
		ins := xaAirVInstAt(insts, j)
		args := xaAirInstArgs(ins)
		callee := func() any { if pairp(args) { return xaAirVCalleeName(args) }; return nil }()
		return xaBeX64IpraCalleesInsts(
			insts,
			alWrap((j + 1)),
			n,
			leafM,
			func() any {
				if (stringp(callee) &&
					alTruthy(xaBeX64LeafCallP(alStr(xaAirInstOp(ins)), callee, xaAirInstAttrs(ins), leafM))) {
					return alPut(m, callee, true)
				} else {
					return m
				}
			}(),
		)
	}
}

// True when `m` is a non-empty map (a module-wide fact set rather than a tag like 'local).
func xaCmodMapP(m any) any {
	return ((!(m == nil)) && (!symbolp(m)) && (!pairp(m)) && (alLen(m) > 0))
}

// Names of the `no-tc` functions in `funcs` that the no-heap-regs analysis proved (their r12/r13 are saved) and
// whose parameters and results are all integers or raw pointers (an FP/SIMD value crosses the call in XMM registers,
// which the narrowed clobbers never list).
func xaBeX64IpraLeafSet(funcs any, nhr any, m any) any {
	if (funcs == nil) {
		return m
	} else if (alTruthy(xaAirVHasAttrP(xaAirFnAttrs(alHead(funcs)), "no-tc")) &&
		alHas(nhr, xaAirFnName(alHead(funcs))) &&
		alTruthy(xaBeX64IpraIntParamsP(xaAirFnParams(alHead(funcs)))) &&
		alTruthy(xaBeX64IpraIntTysP(xaAirFnRets(alHead(funcs))))) {
		return xaBeX64IpraLeafSet(alTail(funcs), nhr, alPut(m, xaAirFnName(alHead(funcs)), true))
	} else {
		return xaBeX64IpraLeafSet(alTail(funcs), nhr, m)
	}
}

// True for the integer and raw-pointer AIR types that travel in GPRs only.
func xaBeX64IpraIntTyP(ty any) any {
	t0 := func() any { if stringp(ty) { return ty }; return alStr(ty) }()
	return (alEqual(t0, "i64") ||
		alEqual(t0, "i32") ||
		alEqual(t0, "i16") ||
		alEqual(t0, "i8") ||
		alEqual(t0, "b1") ||
		alEqual(t0, "ptr"))
}

// True when every type in the list is an integer or raw pointer type.
func xaBeX64IpraIntTysP(tys any) any {
	if (tys == nil) {
		return true
	} else if alTruthy(xaBeX64IpraIntTyP(alHead(tys))) {
		return xaBeX64IpraIntTysP(alTail(tys))
	} else {
		return nil
	}
}

// True when every `(name type)` parameter has an integer or raw pointer type.
func xaBeX64IpraIntParamsP(ps any) any {
	if (ps == nil) {
		return true
	} else if (pairp(alHead(ps)) &&
		pairp(alTail(alHead(ps))) &&
		alTruthy(xaBeX64IpraIntTyP(nth(1, alHead(ps))))) {
		return xaBeX64IpraIntParamsP(alTail(ps))
	} else {
		return nil
	}
}

// True when every call argument is an integer literal or an integer/pointer variable.
func xaBeX64IpraIntArgsP(args any, valtbl any) any {
	if (args == nil) {
		return true
	} else if alEq(xaAirVOpTag(alHead(args)), alSym("imm-i")) {
		return xaBeX64IpraIntArgsP(alTail(args), valtbl)
	} else if (alEq(xaAirVOpTag(alHead(args)), alSym("var")) &&
		alTruthy(xaBeX64IpraIntTyP(xaAirVOpType(alHead(args), valtbl)))) {
		return xaBeX64IpraIntArgsP(alTail(args), valtbl)
	} else {
		return nil
	}
}

// True when every `(name type)` destination has an integer or raw pointer type.
func xaBeX64IpraIntDstsP(ds any) any {
	if (ds == nil) {
		return true
	} else if alTruthy(xaBeX64IpraIntTyP(xaAirVDstType(alHead(ds)))) {
		return xaBeX64IpraIntDstsP(alTail(ds))
	} else {
		return nil
	}
}

// Records the clobber mask of a just-compiled leaf under its name and every entry label of its IR.
func xaBeX64IpraRecord(ipra any, fn any, ir any) any {
	if ((ipra == nil) || (!(alHas(alVecRef(ipra, 0), xaAirFnName(fn))))) {
		return ipra
	} else {
		mask := xaBeX64IpraIrMask(ir, xaBeX64IpraOwnLbls(ir, map[any]any{}), alVecRef(ipra, 2), 0)
		if (mask < 0) {
			return ipra
		} else {
			return []any{
				alVecRef(ipra, 0),
				alPut(alVecRef(ipra, 1), xaAirFnName(fn), mask),
				xaBeX64IpraPutLbls(ir, mask, alVecRef(ipra, 2)),
				alVecRef(ipra, 3),
			}
		}
	}
}

// String labels defined in a function's IR (its entry label and aliases).
func xaBeX64IpraOwnLbls(ir any, m any) any {
	if (ir == nil) {
		return m
	} else if ((alHead(alHead(ir)) == 0) && stringp(nth(1, alHead(ir)))) {
		return xaBeX64IpraOwnLbls(alTail(ir), alPut(m, nth(1, alHead(ir)), true))
	} else {
		return xaBeX64IpraOwnLbls(alTail(ir), m)
	}
}

// Maps every string label defined in `ir` to `mask`.
func xaBeX64IpraPutLbls(ir any, mask any, m any) any {
	if (ir == nil) {
		return m
	} else if ((alHead(alHead(ir)) == 0) && stringp(nth(1, alHead(ir)))) {
		return xaBeX64IpraPutLbls(alTail(ir), mask, alPut(m, nth(1, alHead(ir)), mask))
	} else {
		return xaBeX64IpraPutLbls(alTail(ir), mask, m)
	}
}

// Mask contribution of a call or jump target: local numeric labels and the function's own labels add nothing, a
// no-return runtime error entry never comes back, a recorded leaf adds its mask, anything else is unknown (-1).
func xaBeX64IpraTgtMask(tgt any, own any, lblM any) any {
	if numberp(tgt) {
		return 0
	} else if (!stringp(tgt)) {
		return -1
	} else if alHas(own, tgt) {
		return 0
	} else if alTruthy(xaBeX64NoreturnRtP(tgt)) {
		return 0
	} else if alHas(lblM, tgt) {
		return alGet(lblM, tgt)
	} else {
		return -1
	}
}

// GPRs (read or) written by one final IR instruction for IPRA, or -1 when it is outside the audited set or writes
// an FP/SIMD register.
func xaBeX64IpraInsMask(ins any, own any, lblM any) any {
	op := alHead(ins)
	__xar_case_k := op
	switch __xar_case_k {
	case 9:
		return xaBeX64IpraTgtMask(nth(1, ins), own, lblM)
	case 5, 6:
		return xaBeX64IpraTgtMask(nth(2, ins), own, lblM)
	case 7, 8:
		return xaBeX64IpraTgtMask(nth(1, ins), own, lblM)
	case 20, 21, 75:
		return 0
	case 18, 19, 57:
		return alWrap(alShl(1, nth(1, ins)))
	case 79, 92:
		return -1
	default:
		return xaBeX64CcwInsGprMask(ins)
	}
}

// Union of the instruction masks of `ir` restricted to the caller-saved GPRs (callee-saved ones are restored by
// every function's own frame), or -1 as soon as one instruction is unknown.
func xaBeX64IpraIrMask(ir any, own any, lblM any, acc any) any {
	if (ir == nil) {
		return (acc & 4039)
	} else {
		m := xaBeX64IpraInsMask(alHead(ir), own, lblM)
		if (m < 0) {
			return -1
		} else {
			return xaBeX64IpraIrMask(alTail(ir), own, lblM, (acc | m))
		}
	}
}

// Caller-saved allocatable GPR names by register number (r11 is the reserved scratch and never allocated).
func xaBeX64IpraGprName(r any) any {
	__xar_case_k := r
	switch __xar_case_k {
	case 0:
		return "rax"
	case 1:
		return "rcx"
	case 2:
		return "rdx"
	case 6:
		return "rsi"
	case 7:
		return "rdi"
	case 8:
		return "r8"
	case 9:
		return "r9"
	case 10:
		return "r10"
	default:
		return nil
	}
}

// Register names for the bits of `mask` among `regs`.
func xaBeX64IpraMaskNames(regs any, mask any, acc any) any {
	if (regs == nil) {
		return reverse(acc)
	} else if ((mask & alWrap(alShl(1, alHead(regs)))) == 0) {
		return xaBeX64IpraMaskNames(alTail(regs), mask, acc)
	} else {
		return xaBeX64IpraMaskNames(alTail(regs), mask, alCons(xaBeX64IpraGprName(alHead(regs)), acc))
	}
}

// Mask of the first `n` SysV integer argument registers (rdi rsi rdx rcx r8 r9), written by the call setup.
func xaBeX64IpraArgMask(n any) any {
	__xar_case_k := n
	switch __xar_case_k {
	case 0:
		return 0
	case 1:
		return 128
	case 2:
		return 192
	case 3:
		return 196
	case 4:
		return 198
	case 5:
		return 454
	default:
		return 966
	}
}

// Narrow the MIR clobbers of every eligible raw leaf call (see xa-be-x64-ipra-site-mask) in `mir` (the
// xa-be-x64-build-mir-nogc result). MIR block i and instruction j mirror AIR block i, instruction j.
func xaBeX64IpraApply(mir any, airFn any, ipraM any) any {
	blocks := xaAirFnBlocks(airFn)
	if ((ipraM == nil) ||
		(alLen(ipraM) == 0) ||
		alTruthy(xaAirRaBlocksHaveHandlerP(blocks, 0, xaAirVNblks(blocks)))) {
		return mir
	} else {
		mfn := nth(0, mir)
		return alCons(vecSet(
			mfn,
			3,
			xaBeX64IpraApplyBlks(
				blocks,
				0,
				xaAirVNblks(blocks),
				xaAirRaMfnBlks(mfn),
				ipraM,
				xaAirFnValtbl(airFn),
			),
		), alTail(mir))
	}
}

// Rewrites the MIR blocks for xa-be-x64-ipra-apply, returning the updated block vector.
func xaBeX64IpraApplyBlks(blocks any, i any, n any, mblks any, ipraM any, valtbl any) any {
	if (i >= n) {
		return mblks
	} else {
		insts := xaAirBlkInsts(xaAirVBlkAt(blocks, i))
		mb := alVecRef(mblks, i)
		ms := xaAirRaMblkMinsts(mb)
		ms1 := xaBeX64IpraApplyInsts(insts, 0, xaAirVNinsts(insts), ms, ipraM, valtbl)
		return xaBeX64IpraApplyBlks(
			blocks,
			alWrap((i + 1)),
			n,
			func() any { if alEq(ms1, ms) { return mblks }; return vecSet(mblks, i, vecSet(mb, 4, ms1)) }(),
			ipraM,
			valtbl,
		)
	}
}

// Replaces each eligible call minst by a plain (non-call) instruction with the narrowed explicit clobbers, returning
// the updated instruction vector.
func xaBeX64IpraApplyInsts(insts any, j any, n any, minsts any, ipraM any, valtbl any) any {
	if (j >= n) {
		return minsts
	} else {
		mi := alVecRef(minsts, j)
		mask := xaBeX64IpraSiteMask(xaAirVInstAt(insts, j), mi, ipraM, valtbl)
		return xaBeX64IpraApplyInsts(
			insts,
			alWrap((j + 1)),
			n,
			func() any {
				if (mask >= 0) {
					return vecSet(
						minsts,
						j,
						xaAirRaMkMinst(
							alVecRef(mi, 0),
							alVecRef(mi, 1),
							alVecRef(mi, 2),
							alCons("flags", xaBeX64IpraMaskNames([]any{0, 1, 2, 6, 7, 8, 9, 10}, mask, nil)),
							0,
						),
					)
				} else {
					return minsts
				}
			}(),
			ipraM,
			valtbl,
		)
	}
}

// Clobbered GPR mask of an eligible site, or -1: a `nogc` call.rt (no GC/alloc/io effects) with at most six
// integer/pointer arguments and results to a recorded leaf, whose MIR is a plain call (flag 2 only: no safepoint,
// cold-call or other bits). Clearing that flag only changes the allocator's crossing and clobber sets: frame layout,
// stack alignment and frameless decisions come from the AIR scan (xa-be-x64-scan-fn-frame), which still sees the call.
func xaBeX64IpraSiteMask(ins any, mi any, ipraM any, valtbl any) any {
	args := xaAirInstArgs(ins)
	callee := func() any { if pairp(args) { return xaAirVCalleeName(args) }; return nil }()
	if (stringp(callee) &&
		alHas(ipraM, callee) &&
		(alVecRef(mi, 4) == 2) &&
		(xaListLen(alTail(args)) <= 6) &&
		alTruthy(xaBeX64IpraIntArgsP(alTail(args), valtbl)) &&
		alTruthy(xaBeX64IpraIntDstsP(xaAirInstDsts(ins))) &&
		alTruthy(xaBeX64LeafCallP(alStr(xaAirInstOp(ins)), callee, xaAirInstAttrs(ins), ipraM))) {
		return (alGet(ipraM, callee) | (1 | xaBeX64IpraArgMask(xaListLen(alTail(args)))))
	} else {
		return -1
	}
}

// Compile one AIR-L function with optional module-wide single-value, GC, and no-heap-regs facts.
func xaBeX64CompileFnWithFactsNhr(airLFn any, fnLblMap any, dataMap any, cmod any, fastRaP any, checkP any, target any, svM any, nogcFns any, nhrCtx any) any {
	return xaBeX64CompileFnWithFactsIpra(
		airLFn,
		fnLblMap,
		dataMap,
		cmod,
		fastRaP,
		checkP,
		target,
		svM,
		nogcFns,
		nhrCtx,
		nil,
	)
}

// As xa-be-x64-compile-fn-with-facts-nhr, also narrowing the clobbers of raw leaf calls to the callee masks in `ipra-m`.
func xaBeX64CompileFnWithFactsIpra(airLFn any, fnLblMap any, dataMap any, cmod any, fastRaP any, checkP any, target any, svM any, nogcFns any, nhrCtx any, ipraM any) any {
	wideSite := xaBeX64WideAbiSite(airLFn)
	if (wideSite == nil) {
		return xaBeX64CompileFnRaSvTdIpra(
			airLFn,
			fnLblMap,
			dataMap,
			cmod,
			fastRaP,
			checkP,
			target,
			svM,
			nil,
			nogcFns,
			nhrCtx,
			ipraM,
		)
	} else {
		return xaAirErr(alCat("x64 SIMD: 256-bit vector crosses a function boundary as ", alCat(wideSite, alCat(" in ", alStr(xaAirFnName(airLFn))))))
	}
}

// Compile one AIR-L function with optional module-wide single-value and GC facts (using local no-heap-regs check).
// local
func xaBeX64CompileFnWithFacts(airLFn any, fnLblMap any, dataMap any, cmod any, fastRaP any, checkP any, target any, svM any, nogcFns any) any {
	return xaBeX64CompileFnWithFactsNhr(
		airLFn,
		fnLblMap,
		dataMap,
		cmod,
		fastRaP,
		checkP,
		target,
		svM,
		nogcFns,
		alSym("local"),
	)
}

// Compile one AIR-L function to x86-64 IR, returning an error value (fail closed) when a 256-bit vector would cross
// a function boundary, which the SysV lowering cannot carry; otherwise `xa-be-x64-compile-fn-ra` does the work.
func xaBeX64CompileFnWithTgt(airLFn any, fnLblMap any, dataMap any, cmod any, fastRaP any, checkP any, target any) any {
	return xaBeX64CompileFnWithFacts(airLFn, fnLblMap, dataMap, cmod, fastRaP, checkP, target, nil, nil)
}

// An empty map as nil, so the boolean-join consumers (all nil-guarded) skip their per-branch lookups.
func xaBeX64MapOrNil(m any) any {
	if (alLen(m) == 0) {
		return nil
	} else {
		return m
	}
}

// MIR build (with the `nogc-fns` callee set) plus allocation `(air-fn mir-res ra-res)`: small constants live across a
// safepoint are first cloned at their uses (xa-air-ra-remat-presplit); if the allocator still spills one, the function
// is re-lowered once with the spilled constants rematerialized (xa-air-ra-remat-fn) when that keeps the frame no
// larger. The O(N) fast allocator does neither.
func xaBeX64RaRemat(airFn0 any, fastRaP any, checkP any, target any, nogcFns any) any {
	return xaBeX64RaRematIpra(airFn0, fastRaP, checkP, target, nogcFns, nil)
}

// xa-be-x64-ra-remat with the raw leaf call clobbers narrowed by `ipra-m` (callee name -> clobbered GPR mask). A
// function holding a dual-width AVX2 select (xa-air-opt-lv-avx2-p) whose allocation leaves a 256-bit instruction
// without a register-resident lowering (the fast allocator, or xa-be-x64-wide-unlowered-p: a spilled vector, or a
// load / store whose base and offset both spilled) is allocated again with every select sent to its 128-bit arm
// (xa-air-opt-lv-avx2-strip-fn), so it never fails to compile.
func xaBeX64RaRematIpra(airFn00 any, fastRaP any, checkP any, target any, nogcFns any, ipraM any) any {
	dual := xaAirOptLvAvx2P(airFn00)
	r := func() any { if (alTruthy(dual) && alTruthy(fastRaP)) { return nil }; return xaBeX64RaRematCore(airFn00, fastRaP, checkP, target, nogcFns, ipraM) }()
	if (alTruthy(dual) &&
		((r == nil) ||
			alTruthy(xaBeX64WideUnloweredP(nth(0, r), nth(1, nth(1, r)), xaAirRaResLocMap(nth(2, r)))))) {
		return xaBeX64RaRematCore(xaAirOptLvAvx2StripFn(airFn00), fastRaP, checkP, target, nogcFns, ipraM)
	} else {
		return r
	}
}

// xa-be-x64-ra-remat-ipra without the AVX2 retry: the function's product tags are legalized for GC-root rule R1
// first (xa-air-l-r1w-fn), then its vector offsets fold into SIB displacements (xa-be-x64-vsib-fold-fn).
func xaBeX64RaRematCore(airFn00 any, fastRaP any, checkP any, target any, nogcFns any, ipraM any) any {
	airFn0 := xaBeX64VsibFoldFn(xaAirLR1wFn(airFn00))
	airFn := func() any { if alTruthy(fastRaP) { return airFn0 }; return xaAirRaRematPresplit(airFn0, target) }()
	mir0 := xaBeX64IpraApply(xaBeX64BuildMirNogc(airFn, target, nogcFns), airFn, ipraM)
	ra0 := func() any { if alTruthy(fastRaP) { return xaAirRaAllocateFastOpts(nth(0, mir0), target, checkP) }; return xaAirRaAllocateOpts(nth(0, mir0), target, checkP) }()
	fn1 := func() any { if alTruthy(fastRaP) { return nil }; return xaAirRaRematFn(airFn, nth(0, mir0), ra0, target) }()
	if (fn1 == nil) {
		return []any{airFn, mir0, ra0}
	} else {
		mir1 := xaBeX64IpraApply(xaBeX64BuildMirNogc(fn1, target, nogcFns), fn1, ipraM)
		ra1 := xaAirRaAllocateOpts(nth(0, mir1), target, checkP)
		if alTruthy(xaAirRaRematBetterP(ra0, ra1)) {
			return []any{fn1, mir1, ra1}
		} else {
			return []any{airFn, mir0, ra0}
		}
	}
}

// Lower one ABI-checked AIR-L function with optional module-wide `sv-m`, target descriptor `td`, `nogc-fns`, and
// `nhr-ctx` (`(nhr-fns . nhr-target)`, `('local . nhr-target)` / `'local` for self-only check, or `nil`).
func xaBeX64CompileFnRaSvTdNhr(airLFn0 any, fnLblMap any, dataMap any, cmod any, fastRaP any, checkP any, target0 any, svM any, td any, nogcFns any, nhrCtx any) any {
	return xaBeX64CompileFnRaSvTdIpra(
		airLFn0,
		fnLblMap,
		dataMap,
		cmod,
		fastRaP,
		checkP,
		target0,
		svM,
		td,
		nogcFns,
		nhrCtx,
		nil,
	)
}

// Attach internal proof metadata once per module compilation, never under a user function's string key.
func xaBeX64FpxLabelMap(labels any) any {
	m := func() any { if (labels == nil) { return map[any]any{} }; return labels }()
	if alHas(m, alSym("xa-fpx-preconditions")) {
		return m
	} else {
		return alPut(m, alSym("xa-fpx-preconditions"), xaBeX64FpxUserTable())
	}
}

// Legalize before RA. Only the private full-runtime XAO label map carries the trusted proof key.
func xaBeX64CompileFnRaSvTdIpra(airLFn0 any, fnLblMap any, dataMap any, cmod any, fastRaP any, checkP any, target0 any, svM any, td any, nogcFns any, nhrCtx any, ipraM any) any {
	rt := alAnd(fnLblMap, func() any { return alGet(fnLblMap, alSym("xa-fpx-runtime-preconditions")) })
	p := alOr(
		rt,
		func() any {
			return alAnd(fnLblMap, func() any { return alGet(fnLblMap, alSym("xa-fpx-preconditions")) })
		},
	)
	return xaBeX64CompileFnLegalized(
		xaBeX64LegalizeFpx(airLFn0, p, (!(rt == nil))),
		fnLblMap,
		dataMap,
		cmod,
		fastRaP,
		checkP,
		target0,
		svM,
		td,
		nogcFns,
		nhrCtx,
		ipraM,
	)
}

// Shared post-legalization backend. Runtime callers must apply their trusted whole-module context first.
func xaBeX64CompileFnLegalized(airLFn0 any, fnLblMap any, dataMap any, cmod any, fastRaP any, checkP any, target0 any, svM any, td any, nogcFns any, nhrCtx any, ipraM any) any {
	if (alTruthy(xaAirVHasAttrP(xaAirFnAttrs(airLFn0), "x64-hw-leaf")) &&
		((td == nil) || (!alTruthy(xaTgtWindowsP(td))))) {
		return xaX64CompileMediaLeaf(xaAirFnName(airLFn0), cmod)
	} else if (alEqual(xaAirFnName(airLFn0), "rt_sha1_blocks_shani") &&
		alTruthy(xaAirVHasAttrP(xaAirFnAttrs(airLFn0), "hw-sha1")) &&
		alTruthy(xaAirVHasAttrP(xaAirFnAttrs(airLFn0), "noguard")) &&
		((td == nil) || (!alTruthy(xaTgtWindowsP(td))))) {
		bl := xaBeX64ReserveBlkLbls(2, cmod)
		return xaAirOk(
			[]any{
				xaBeX64Sha1HwIr(
					xaBeX64FnLbl("rt_sha1_blocks_shani", fnLblMap),
					alHead(bl),
					alWrap((alHead(bl) + 1)),
				),
				alTail(bl),
				[]any{
					0,
					0,
					0,
					alSym("fast"),
					func() any { if alTruthy(checkP) { return []any{nil, 0, true, 0} }; return nil }(),
				},
			},
		)
	} else {
		fn0Name := xaAirFnName(airLFn0)
		nhrTag := func() any { if pairp(nhrCtx) { return alHead(nhrCtx) }; return nhrCtx }()
		nhrTgt := func() any { if pairp(nhrCtx) { return alTail(nhrCtx) }; return nil }()
		isNhr := alAnd(
			(!alTruthy(fastRaP)),
			func() any {
				return alAnd(
					(!alTruthy(xaCmodSandboxP(cmod))),
					func() any {
						return alAnd(
							alEqual(xaAirRaTgtName(target0), "x86-64"),
							func() any {
								return func() any {
									if alEq(nhrTag, alSym("local")) {
										return xaBeX64FnLocalNhrP(airLFn0)
									} else if (nhrTag == nil) {
										return nil
									} else {
										return alHas(nhrTag, fn0Name)
									}
								}()
							},
						)
					},
				)
			},
		)
		target := func() any { if alTruthy(isNhr) { return func() any { if (nhrTgt == nil) { return xaAirRaTargetX64ForNhr(target0) }; return nhrTgt }() }; return target0 }()
		effNogc := func() any {
			if (!alTruthy(isNhr)) {
				return nogcFns
			} else if (nogcFns == nil) {
				return alPut(map[any]any{}, fn0Name, true)
			} else if alHas(nogcFns, fn0Name) {
				return nogcFns
			} else {
				return alPut(nogcFns, fn0Name, true)
			}
		}()
		rm := xaBeX64RaRematIpra(airLFn0, fastRaP, checkP, target, effNogc, ipraM)
		airLFn := nth(0, rm)
		mirRes := nth(1, rm)
		mfn := nth(0, mirRes)
		vmap := nth(1, mirRes)
		vrepM := nth(2, mirRes)
		bmap := nth(3, mirRes)
		cloSelfVids := nth(4, mirRes)
		raRes := nth(2, rm)
		raChk := func() any { if alTruthy(checkP) { return xaAirRaCheckResult(mfn, target, raRes) }; return []any{true, nil} }()
		if (nth(0, raChk) == nil) {
			return xaAirErr(alCat("Post-RA check failed in ", alCat(xaAirFnName(airLFn), alCat(": ", xaBeX64JoinErrs(nth(1, raChk))))))
		} else {
			fname := xaAirFnName(airLFn)
			fnLbl := xaBeX64FnLbl(fname, fnLblMap)
			fattrs := xaAirFnAttrs(airLFn)
			noguardP := xaAirVHasAttrP(fattrs, "noguard")
			entryAliases := xaBeX64FnEntryAliases(fattrs, nil)
			blks := xaAirFnBlocks(airLFn)
			nblks := xaAirVNblks(blks)
			blRes := xaBeX64ReserveBlkLbls(nblks, cmod)
			blkLblMap := alHead(blRes)
			cmod1 := alTail(blRes)
			locMap := xaAirRaResLocMap(raRes)
			useCntM := xaBeX64CountFnUses(blks, nblks, vmap, alLen(xaAirRaMfnVregs(mfn)))
			bjoinM := xaBeX64MapOrNil(xaBeX64BuildBoolJoins(blks, 0, nblks, useCntM, map[any]any{}))
			emitOrd := xaBeX64PartitionColdOrderEx(xaAirRaResOrder(raRes), blks, bjoinM, nil, nil)
			fr0 := xaBeX64FrWithScratch(
				xaBeX64BuildFrameOpts(airLFn, mfn, raRes, vrepM, alSym("try-frameless")),
				target,
			)
			res0 := xaBeX64EmitFnBodySvTd(
				airLFn,
				raRes,
				locMap,
				vmap,
				fr0,
				fnLblMap,
				dataMap,
				fnLbl,
				entryAliases,
				noguardP,
				blkLblMap,
				bmap,
				useCntM,
				bjoinM,
				emitOrd,
				target,
				cloSelfVids,
				cmod1,
				svM,
				td,
			)
			needRetry := alAnd(xaBeX64FrFramelessP(fr0), func() any { return xaBeX64IrUsesNegRbpP(alHead(res0)) })
			fr := func() any {
				if alTruthy(needRetry) {
					return xaBeX64FrWithScratch(
						xaBeX64BuildFrameOpts(airLFn, mfn, raRes, vrepM, alSym("force-frame")),
						target,
					)
				} else {
					return fr0
				}
			}()
			res1 := func() any {
				if alTruthy(needRetry) {
					return xaBeX64EmitFnBodySvTd(
						airLFn,
						raRes,
						locMap,
						vmap,
						fr,
						fnLblMap,
						dataMap,
						fnLbl,
						entryAliases,
						noguardP,
						blkLblMap,
						bmap,
						useCntM,
						bjoinM,
						emitOrd,
						target,
						cloSelfVids,
						cmod1,
						svM,
						td,
					)
				} else {
					return res0
				}
			}()
			irList := alHead(res1)
			newCmod := alTail(res1)
			nVregs := alLen(xaAirRaMfnVregs(mfn))
			nGcSlots := xaBeX64FrNTot(fr)
			totBytes := xaBeX64FrTotBytes(fr)
			pushi0 := xaBeX64IrFirstPushi(irList)
			nGcMin := func() any { if (numberp(pushi0) && (pushi0 < nGcSlots) && alTruthy(xaCmodO2P(cmod1))) { return xaListLen(xaBeX64FrSavedRoots(fr)) }; return nGcSlots }()
			minGuard := func() any { if alTruthy(xaBeX64FrFramelessP(fr)) { return 0 }; return alWrap((totBytes + 16)) }()
			chk := func() any { if alTruthy(checkP) { return xaBeX64CheckIrFull(irList, xaBeX64FrCountedP(fr), nGcMin, noguardP, minGuard) }; return alCons(true, nil) }()
			if (alHead(chk) == nil) {
				return xaAirErr(alCat("Post-emission IR check failed in ", alCat(fname, alCat(": ", xaBeX64JoinErrs(alTail(chk))))))
			} else {
				return xaAirOk(
					[]any{
						irList,
						newCmod,
						[]any{
							nVregs,
							nGcSlots,
							totBytes,
							xaAirRaResMode(raRes),
							func() any { if alTruthy(checkP) { return []any{xaBeX64FrCountedP(fr), nGcMin, noguardP, minGuard} }; return nil }(),
						},
					},
				)
			}
		}
	}
}

// Re-run the post-emission check on a checked function's peepholed IR, the instructions the assembler encodes, with
// the frame facts its compile meta carries; nil when it passes, else the diagnostic (also when the facts are absent).
func xaBeX64FinalIrErr(fname any, ir any, meta any) any {
	ca := xaNthSafe(4, meta)
	chk := func() any { if pairp(ca) { return xaBeX64CheckIrFull(ir, nth(0, ca), nth(1, ca), nth(2, ca), nth(3, ca)) }; return alCons(nil, []any{"no post-emission frame facts"}) }()
	if alTruthy(alHead(chk)) {
		return nil
	} else {
		return alCat("Post-peephole IR check failed in ", alCat(fname, alCat(": ", xaBeX64JoinErrs(alTail(chk)))))
	}
}

// Lower one ABI-checked AIR-L function with optional module-wide single-value map `sv-m` and target descriptor `td`.
func xaBeX64CompileFnRaSvTd(airLFn0 any, fnLblMap any, dataMap any, cmod any, fastRaP any, checkP any, target any, svM any, td any, nogcFns any) any {
	return xaBeX64CompileFnRaSvTdNhr(
		airLFn0,
		fnLblMap,
		dataMap,
		cmod,
		fastRaP,
		checkP,
		target,
		svM,
		td,
		nogcFns,
		alSym("local"),
	)
}

// Lower one ABI-checked AIR-L function with optional module-wide single-value map `sv-m`.
func xaBeX64CompileFnRaSv(airLFn any, fnLblMap any, dataMap any, cmod any, fastRaP any, checkP any, target any, svM any) any {
	return xaBeX64CompileFnRaSvTd(airLFn, fnLblMap, dataMap, cmod, fastRaP, checkP, target, svM, nil, nil)
}

// Lower one ABI-checked AIR-L function: MIR build, full or fast RA, optional post-RA check, optimistic frameless
// emission with automatic framed retry on negative-rbp access, and IR check.
func xaBeX64CompileFnRa(airLFn any, fnLblMap any, dataMap any, cmod any, fastRaP any, checkP any, target any) any {
	return xaBeX64CompileFnRaSv(airLFn, fnLblMap, dataMap, cmod, fastRaP, checkP, target, nil)
}

// Compile one AIR-L function to x86-64 IR using the default x86-64 RA target descriptor and caller-chosen check flags.
func xaBeX64CompileFnOpts(airLFn any, fnLblMap any, dataMap any, cmod any, fastRaP any, checkP any) any {
	return xaBeX64CompileFnWithTgt(airLFn, fnLblMap, dataMap, cmod, fastRaP, checkP, xaAirRaTargetX64())
}

// Compile one AIR-L function to x86-64 IR with post-RA and post-emission checks enabled.
func xaBeX64CompileFn(airLFn any, fnLblMap any, dataMap any, cmod any, fastRaP any) any {
	return xaBeX64CompileFnOpts(airLFn, fnLblMap, dataMap, cmod, fastRaP, true)
}

// Build a lookup map from AIR module `(data name kind payload)` entries for constant lowering.
func xaBeX64BuildDataMapLoop(entries any, dm any) any {
	if (entries == nil) {
		return dm
	} else {
		d := alHead(entries)
		return xaBeX64BuildDataMapLoop(
			alTail(entries),
			alPut(dm, alStr(nth(0, d)), []any{alStr(nth(1, d)), nth(2, d)}),
		)
	}
}

// `(qid . cm)` for the quote of data label `lbl`: one shared quote per `vec` or finite `f64` label so out-of-line
// and every inlined `h.const` load the same `eq`-identical object; `pair`/`map` data get one per reference.
func xaBeX64DataQuote(kind any, lbl any, payload any, cm any) any {
	if (alEqual(kind, "vec") ||
		(alEqual(kind, "f64") && f64p(payload) && (xaBeX64FloatSpecialBits(alStr(payload)) == nil))) {
		hit := xaCmodQuoteLblGet(lbl, payload, cm)
		if (hit == nil) {
			return xaCmodAddQuoteLbl(lbl, payload, xaBeX64NormQval(payload), cm)
		} else {
			return alCons(hit, cm)
		}
	} else {
		return xaCmodAddQuote(xaBeX64NormQval(payload), cm)
	}
}

// Compile each function with the same module facts, while threading updated intern tables and, for raw-ABI leaves,
// the interprocedural clobber facts (`ipra`, see xa-be-x64-ipra-init) that later call sites in the module reuse. The
// caller peepholes the returned IR, so checked builds also check that peepholed form (xa-be-x64-final-ir-err).
// local
func xaBeX64CompileModLoopFacts(funcs any, fnLblMap any, dataMap any, cmod any, fastRaP any, checkP any, target any, svM any, nogcFns any, nhrCtx any, ipra any, acc any) any {
	if (funcs == nil) {
		return xaAirOk([]any{reverse(acc), cmod})
	} else {
		res := xaBeX64CompileFnWithFactsIpra(
			alHead(funcs),
			fnLblMap,
			dataMap,
			cmod,
			fastRaP,
			checkP,
			target,
			svM,
			nogcFns,
			nhrCtx,
			func() any { if (ipra == nil) { return nil }; return alVecRef(ipra, 1) }(),
		)
		if alTruthy(xaAirErrP(res)) {
			return res
		} else {
			payload := alTail(res)
			fnIr := nth(0, payload)
			cmod1 := nth(1, payload)
			e := func() any { if alTruthy(checkP) { return xaBeX64FinalIrErr(xaAirFnName(alHead(funcs)), xaPeepholeForMod(fnIr, cmod1), nth(2, payload)) }; return nil }()
			if alTruthy(e) {
				return xaAirErr(e)
			} else {
				return xaBeX64CompileModLoopFacts(
					alTail(funcs),
					fnLblMap,
					dataMap,
					cmod1,
					fastRaP,
					checkP,
					target,
					svM,
					nogcFns,
					nhrCtx,
					xaBeX64IpraRecord(ipra, alHead(funcs), fnIr),
					alCons(xaBeX64IpraAlign(ipra, alHead(funcs), fnIr), acc),
				)
			}
		}
	}
}

// Starts each raw module leaf that other module functions call on a 32-byte boundary (`align32`, op 191): small hot
// leaves at a 48 mod 64 start measurably starve the front end; entry points called only from outside stay packed.
func xaBeX64IpraAlign(ipra any, fn any, ir any) any {
	if ((ipra == nil) || (!(alHas(alVecRef(ipra, 3), xaAirFnName(fn))))) {
		return ir
	} else {
		return alCons([]any{191}, ir)
	}
}

// Compute the GC and no-heap-regs facts once for all functions supplied to the module backend.
func xaBeX64CompileModLoopTgtSv(funcs any, fnLblMap any, dataMap any, cmod any, fastRaP any, checkP any, target any, svM any, acc any) any {
	nhrCtx := xaBeX64MkNhrCtx(funcs, target)
	return xaBeX64CompileModLoopFacts(
		funcs,
		xaBeX64FpxLabelMap(fnLblMap),
		dataMap,
		cmod,
		fastRaP,
		checkP,
		target,
		svM,
		xaBeX64ComputeNogcFns(funcs),
		nhrCtx,
		func() any { if alTruthy(fastRaP) { return nil }; return xaBeX64IpraInit(funcs, nhrCtx) }(),
		acc,
	)
}

// Compile every function in an AIR-L module sequentially using a hoisted target descriptor.
func xaBeX64CompileModLoopTgt(funcs any, fnLblMap any, dataMap any, cmod any, fastRaP any, checkP any, target any, acc any) any {
	return xaBeX64CompileModLoopTgtSv(funcs, fnLblMap, dataMap, cmod, fastRaP, checkP, target, nil, acc)
}

// Compile every function in an AIR-L module sequentially while threading updated cmod intern tables.
func xaBeX64CompileModLoopOpts(funcs any, fnLblMap any, dataMap any, cmod any, fastRaP any, checkP any, acc any) any {
	return xaBeX64CompileModLoopTgtSv(
		funcs,
		fnLblMap,
		dataMap,
		cmod,
		fastRaP,
		checkP,
		xaAirRaTargetX64(),
		xaBeX64ComputeSvLbls(funcs, fnLblMap),
		acc,
	)
}

// Compile a module's function list with post-RA and post-emission checks enabled.
func xaBeX64CompileModLoop(funcs any, fnLblMap any, dataMap any, cmod any, fastRaP any, acc any) any {
	return xaBeX64CompileModLoopOpts(funcs, fnLblMap, dataMap, cmod, fastRaP, true, acc)
}

// Verify and compile an entire AIR-L module to x86-64 IR lists with explicit privilege and check flags.
func xaBeX64CompileModFullOpts(airLMod any, fnLblMap any, cmod any, fastRaP any, allowPrivP any, verifyP any, checkP any) any {
	vres := func() any { if alTruthy(verifyP) { return xaAirVerifyModOpts(airLMod, allowPrivP) }; return []any{true, nil} }()
	if (nth(0, vres) == nil) {
		return xaAirErr(alCat("AIR module verification failed: ", xaBeX64JoinErrs(nth(1, vres))))
	} else {
		dm := xaBeX64BuildDataMapLoop(xaAirModData(airLMod), map[any]any{})
		return xaBeX64CompileModLoopOpts(xaAirModFuncs(airLMod), fnLblMap, dm, cmod, fastRaP, checkP, nil)
	}
}

// Verify and compile an AIR-L module with checks enabled and configurable privileged-op permission.
func xaBeX64CompileModOpts(airLMod any, fnLblMap any, cmod any, fastRaP any, allowPrivP any) any {
	return xaBeX64CompileModFullOpts(airLMod, fnLblMap, cmod, fastRaP, allowPrivP, true, true)
}

// Public entry point to verify and compile a standard (non-privileged) AIR-L module to x86-64 IR.
func xaBeX64CompileMod(airLMod any, fnLblMap any, cmod any, fastRaP any) any {
	return xaBeX64CompileModOpts(airLMod, fnLblMap, cmod, fastRaP, nil)
}

// Emit a verified AIR-L fixture as ELF64 so tests can inspect the module
// backend (exercising module-wide nogc propagation).
// !caps: (!io !fs-rw)
func xaBeX64NogcFixtureCli() any {
	args := xaObjCliAfterDd(sysArgv())
	parsed := xaAirParseStr(readFile(alHead(args)))
	md := func() any { if alTruthy(xaAirErrP(parsed)) { return func() any { panic(alTail(parsed)) }() }; return alTail(parsed) }()
	cm := xaCmodNew()
	r := xaBeX64CompileModOpts(md, map[any]any{}, cm, nil, true)
	irs := func() any { if alTruthy(xaAirErrP(r)) { return func() any { panic(alTail(r)) }() }; return alHead(alTail(r)) }()
	code := xaNormInsts(xaObjFlattenIrsRev(irs, nil))
	defs := xaObjX64CollectDefs(code, map[any]any{})
	exts := xaObjX64CollectExts(code, defs, map[any]any{}, nil)
	obj := xaEmitX64ObjBundle(code, nil, 0, nil, exts, nil)
	xaObjWriteFile(alHead(alTail(args)), xaObjElfEmit(obj))
	return 0
}

// Compile an AIR-L module form + raw x86-64 driver + data forms into a standalone Linux x86-64 ELF64 binary.
func xaBeX64EmitAirRawElf(forms any) any {
	pr := xaAirParseMod(alHead(forms))
	unit := func() any { if (alTruthy(alHead(pr)) && alTruthy(nth(3, forms))) { return xaAirRtLinkFixture(alTail(pr)) }; return alCons(alTail(pr), map[any]any{}) }()
	cr := func() any { if alTruthy(alHead(pr)) { return xaBeX64CompileModOpts(alHead(unit), alTail(unit), xaCmodNew(), nil, true) }; return xaAirErr(alCat("parse: ", alStr(alTail(pr)))) }()
	if alTruthy(xaAirErrP(cr)) {
		panic(alCat("xa-be-x64-emit-air-raw-elf: ", alStr(alTail(cr))))
	} else {
		drv := xaNormInsts(alHead(alTail(forms)))
		dat := xaAppendFast(
			xaNormInsts(nth(2, forms)),
			xaNormInsts(reverse(xaCmodXcmdata(nth(1, alTail(cr))))),
		)
		code := xaAppendFast(drv, xaNormInsts(xaObjFlattenIrsRev(nth(0, alTail(cr)), nil)))
		return xaEmitElfPacked(code, dat, 0)
	}
}

// Build the external-symbol map (host runtime name -> absolute address) from the `rt_jit_symtab` alist.
func xaBeX64JitExtTbl(symalist any, tbl any) any {
	if (symalist == nil) {
		return tbl
	} else {
		ent := alHead(symalist)
		return xaBeX64JitExtTbl(alTail(symalist), alPut(tbl, alHead(ent), alTail(ent)))
	}
}

// Seed the assembler's global label table with host symbols not shadowed by a unit-local label, so a forward
// reference to a local definition can never be pre-bound to a same-named runtime address.
func xaBeX64JitSeedTbl(symalist any, localLbls any, tbl any) any {
	if (symalist == nil) {
		return tbl
	} else {
		ent := alHead(symalist)
		return xaBeX64JitSeedTbl(
			alTail(symalist),
			localLbls,
			func() any { if alHas(localLbls, alHead(ent)) { return tbl }; return xaLblPut(alHead(ent), alTail(ent), tbl) }(),
		)
	}
}

// Look up an external host symbol address, failing closed on names missing from `rt_jit_symtab`.
func xaBeX64JitLookupExt(sym any, extTbl any) any {
	hit := alGet(extTbl, sym)
	if (hit == nil) {
		panic(alCat("Unknown x86-64 JIT symbol: ", alStr(sym)))
	} else {
		return hit
	}
}

// True iff a rel32/RIP-relative reference from anywhere inside the 32 MiB (+64 KiB) JIT buffer at `jitvbase`
// reaches `addr` without signed 32-bit displacement overflow.
func xaBeX64JitRel32SafeP(addr any, jitvbase any) any {
	return (((addr - (jitvbase + 33619968)) >= -2147483648) && ((addr - jitvbase) <= 2147483647))
}

// Record every string label defined in a normalized IR/data list (numeric labels stay function-local).
func xaBeX64JitCollectLbls(insts any, tbl any) any {
	if (insts == nil) {
		return tbl
	} else {
		ins := alHead(insts)
		if (pairp(ins) && (alHead(ins) == 0) && stringp(nth(1, ins))) {
			return xaBeX64JitCollectLbls(alTail(insts), alPut(tbl, nth(1, ins), true))
		} else {
			return xaBeX64JitCollectLbls(alTail(insts), tbl)
		}
	}
}

// Record the string labels of every normalized function IR in `irs`.
func xaBeX64JitCollectIrsLbls(irs any, tbl any) any {
	if (irs == nil) {
		return tbl
	} else {
		return xaBeX64JitCollectIrsLbls(alTail(irs), xaBeX64JitCollectLbls(alHead(irs), tbl))
	}
}

// Add to `need` every string label that a label-referencing opcode in the normalized list `insts` names and the unit
// does not define: `jmp`/`jmps`/`call`/`mov-ripr`/`quad-label` keep it in slot 1, `jcc`/`jccs`/`lea-rip`/`mov-rrip`
// in slot 2 (exactly the forms `xa-be-x64-jit-rw-ins` and `xa-be-x64-jit-rewrite-data` resolve against the host).
func xaBeX64JitNeedLbls(insts any, localLbls any, need any) any {
	if (insts == nil) {
		return need
	} else {
		ins := alHead(insts)
		lbl := func() any {
			__xar_case_k := alHead(ins)
			switch __xar_case_k {
			case 7, 8, 9, 17, 47:
				return nth(1, ins)
			case 5, 6, 15, 16, 180:
				return nth(2, ins)
			default:
				return nil
			}
		}()
		return xaBeX64JitNeedLbls(
			alTail(insts),
			localLbls,
			func() any { if (stringp(lbl) && (!(alHas(localLbls, lbl))) && (!(alHas(need, lbl)))) { return alPut(need, lbl, true) }; return need }(),
		)
	}
}

// Collect the external labels referenced by every normalized function IR in `irs`.
func xaBeX64JitNeedIrs(irs any, localLbls any, need any) any {
	if (irs == nil) {
		return need
	} else {
		return xaBeX64JitNeedIrs(alTail(irs), localLbls, xaBeX64JitNeedLbls(alHead(irs), localLbls, need))
	}
}

// Bind the host symbols a unit references to their `rt_jit_symtab` addresses in one pass over the alist. Only names in
// `need` are inserted (a later duplicate wins, as in a full-table build), so a unit pays one hash probe per host
// symbol instead of two full 1,100+ entry map builds; the result is both the external table and the assembler seed.
func xaBeX64JitExtNeed(symalist any, need any, tbl any) any {
	if (symalist == nil) {
		return tbl
	} else {
		ent := alHead(symalist)
		return xaBeX64JitExtNeed(
			alTail(symalist),
			need,
			func() any { if alHas(need, alHead(ent)) { return alPut(tbl, alHead(ent), alTail(ent)) }; return tbl }(),
		)
	}
}

// Normalize every function IR in `irs` to numeric opcodes, preserving order.
func xaBeX64JitNormIrs(irs any, acc any) any {
	if (irs == nil) {
		return reverse(acc)
	} else {
		return xaBeX64JitNormIrs(alTail(irs), alCons(xaNormInsts(alHead(irs)), acc))
	}
}

// External target of a label operand: a string label not defined by the unit itself, else nil.
func xaBeX64JitExtTarget(lbl any, localLbls any) any {
	if (stringp(lbl) && (!(alHas(localLbls, lbl)))) {
		return lbl
	} else {
		return nil
	}
}

// Clear the hot and cold code accumulators of an xa-cmod. Plain functions stand in for `xa-cmod-upd` here: that
// macro is defined in a later module, which the single-pass Stage-0 VM cannot expand inside this file.
func xaBeX64CmodResetCode(mod any) any {
	return alCons(nil, alCons(nil, alTail(alTail(mod))))
}

// Clear only the hot code accumulator of an xa-cmod, keeping its cold code, id counter, and metadata.
func xaBeX64CmodResetHot(mod any) any {
	return alCons(nil, alTail(mod))
}

// Set the pure flag (metadata slot 20) and `xcmo2` (slot 21) of an xa-cmod, as for sandboxed JIT modules.
func xaBeX64CmodSetPureO2(mod any, o2val any) any {
	return xaCmodWithV(mod, alPut(alPut(alTail(alTail(alTail(mod))), 20, true), 21, o2val))
}

// First veneer id at or after `id` whose `.Ljit_ven_<id>` label collides with no unit-local or external label.
func xaBeX64JitFreeVenId(id any, localLbls any, extTbl any) any {
	vlbl := alCat(".Ljit_ven_", alStr(id))
	if (alHas(localLbls, vlbl) || alHas(extTbl, vlbl)) {
		return xaBeX64JitFreeVenId(alWrap((id + 1)), localLbls, extTbl)
	} else {
		return id
	}
}

// Return (label next-id ven-map ven-rev) for the deduplicated register-free far veneer
// `jmp qword ptr [rip + 2]; ud2; .quad addr` (`FF 25 02 00 00 00 0F 0B` = 796855659068007935 LE + 8-byte addr).
// Preserves every GPR (including r11 live into rt_tail_guard / rt_tail_guard_chk), flags, and stack.
func xaBeX64JitAddVeneer(sym any, jc any, nextId any, venMap any, venRev any) any {
	hit := alGet(venMap, sym)
	if (!(hit == nil)) {
		return []any{hit, nextId, venMap, venRev}
	} else {
		addr := xaBeX64JitLookupExt(sym, nth(1, jc))
		vid := xaBeX64JitFreeVenId(nextId, nth(0, jc), nth(1, jc))
		vlbl := alCat(".Ljit_ven_", alStr(vid))
		venRev2 := alCons([]any{46, addr}, alCons([]any{46, 796855659068007935}, alCons([]any{0, vlbl}, venRev)))
		return []any{vlbl, alWrap((vid + 1)), alPut(venMap, sym, vlbl), venRev2}
	}
}

// Rewrite one branch (`op`/`cc` prefix + external `ext`) as a rel32 form when near, else through a far veneer;
// short rel8 forms are widened since external targets are never within rel8 range.
func xaBeX64JitRwBranch(wop any, cc any, ext any, jc any, nextId any, venMap any, venRev any, acc any) any {
	addr := xaBeX64JitLookupExt(ext, nth(1, jc))
	if alTruthy(xaBeX64JitRel32SafeP(addr, nth(2, jc))) {
		return []any{
			alCons(func() any { if (cc == nil) { return []any{wop, ext} }; return []any{wop, cc, ext} }(), acc),
			nextId,
			venMap,
			venRev,
		}
	} else {
		vr := xaBeX64JitAddVeneer(ext, jc, nextId, venMap, venRev)
		vlbl := nth(0, vr)
		return []any{
			alCons(func() any { if (cc == nil) { return []any{wop, vlbl} }; return []any{wop, cc, vlbl} }(), acc),
			nth(1, vr),
			nth(2, vr),
			nth(3, vr),
		}
	}
}

// Rewrite one normalized instruction against the JIT link context `jc` = (local-lbls ext-tbl jitvbase), returning
// (acc next-id ven-map ven-rev): far `lea-rip`/`mov-rrip` become `movabs` (+ load), far `mov-ripr` stores go
// through r11, and external `quad-label` words become absolute quads.
func xaBeX64JitRwIns(ins any, jc any, nextId any, venMap any, venRev any, acc any) any {
	op := alHead(ins)
	localLbls := nth(0, jc)
	extTbl := nth(1, jc)
	jitvbase := nth(2, jc)
	if ((op == 7) || (op == 8) || (op == 9)) {
		ext := xaBeX64JitExtTarget(nth(1, ins), localLbls)
		if (ext == nil) {
			return []any{alCons(ins, acc), nextId, venMap, venRev}
		} else {
			return xaBeX64JitRwBranch(
				func() any { if (op == 9) { return 9 }; return 7 }(),
				nil,
				ext,
				jc,
				nextId,
				venMap,
				venRev,
				acc,
			)
		}
	} else if ((op == 5) || (op == 6)) {
		ext := xaBeX64JitExtTarget(nth(2, ins), localLbls)
		if (ext == nil) {
			return []any{alCons(ins, acc), nextId, venMap, venRev}
		} else {
			return xaBeX64JitRwBranch(5, nth(1, ins), ext, jc, nextId, venMap, venRev, acc)
		}
	} else if ((op == 15) || (op == 16)) {
		ext := xaBeX64JitExtTarget(nth(2, ins), localLbls)
		if (ext == nil) {
			return []any{alCons(ins, acc), nextId, venMap, venRev}
		} else {
			addr := xaBeX64JitLookupExt(ext, extTbl)
			reg := nth(1, ins)
			if alTruthy(xaBeX64JitRel32SafeP(addr, jitvbase)) {
				return []any{alCons(ins, acc), nextId, venMap, venRev}
			} else if (op == 15) {
				return []any{alCons([]any{4, reg, addr}, acc), nextId, venMap, venRev}
			} else {
				return []any{alCons([]any{2, reg, reg, 0}, alCons([]any{4, reg, addr}, acc)), nextId, venMap, venRev}
			}
		}
	} else if (op == 17) {
		ext := xaBeX64JitExtTarget(nth(1, ins), localLbls)
		if (ext == nil) {
			return []any{alCons(ins, acc), nextId, venMap, venRev}
		} else {
			addr := xaBeX64JitLookupExt(ext, extTbl)
			reg := nth(2, ins)
			if alTruthy(xaBeX64JitRel32SafeP(addr, jitvbase)) {
				return []any{alCons(ins, acc), nextId, venMap, venRev}
			} else if (reg == 11) {
				panic("x86-64 JIT far mov-ripr from r11 unsupported")
			} else {
				return []any{alCons([]any{3, 11, 0, reg}, alCons([]any{4, 11, addr}, acc)), nextId, venMap, venRev}
			}
		}
	} else if (op == 180) {
		ext := xaBeX64JitExtTarget(nth(2, ins), localLbls)
		if (ext == nil) {
			return []any{alCons(ins, acc), nextId, venMap, venRev}
		} else {
			addr := xaBeX64JitLookupExt(ext, extTbl)
			reg := nth(1, ins)
			if alTruthy(xaBeX64JitRel32SafeP(addr, jitvbase)) {
				return []any{alCons(ins, acc), nextId, venMap, venRev}
			} else {
				return []any{alCons([]any{81, reg, 11, 0}, alCons([]any{4, 11, addr}, acc)), nextId, venMap, venRev}
			}
		}
	} else if (op == 47) {
		ext := xaBeX64JitExtTarget(nth(1, ins), localLbls)
		if (ext == nil) {
			return []any{alCons(ins, acc), nextId, venMap, venRev}
		} else {
			return []any{alCons([]any{46, xaBeX64JitLookupExt(ext, extTbl)}, acc), nextId, venMap, venRev}
		}
	} else {
		return []any{alCons(ins, acc), nextId, venMap, venRev}
	}
}

// Rewrite normalized function IR, threading veneer state only for opcodes with possible external references.
func xaBeX64JitRwLoop(insts any, jc any, nextId any, venMap any, venRev any, acc any) any {
	if (insts == nil) {
		return []any{reverse(acc), nextId, venMap, venRev}
	} else {
		ins := alHead(insts)
		__xar_case_k := alHead(ins)
		switch __xar_case_k {
		case 5, 6, 7, 8, 9, 15, 16, 17, 47, 180:
			r := xaBeX64JitRwIns(ins, jc, nextId, venMap, venRev, acc)
			return xaBeX64JitRwLoop(alTail(insts), jc, nth(1, r), nth(2, r), nth(3, r), nth(0, r))
		default:
			return xaBeX64JitRwLoop(alTail(insts), jc, nextId, venMap, venRev, alCons(ins, acc))
		}
	}
}

// Resolve external `quad-label` words in JIT data to absolute host addresses (all data references are absolute).
func xaBeX64JitRewriteData(dforms any, localLbls any, extTbl any, acc any) any {
	if (dforms == nil) {
		return reverse(acc)
	} else {
		ins := alHead(dforms)
		ext := func() any { if (alHead(ins) == 47) { return xaBeX64JitExtTarget(nth(1, ins), localLbls) }; return nil }()
		return xaBeX64JitRewriteData(
			alTail(dforms),
			localLbls,
			extTbl,
			alCons(func() any { if (ext == nil) { return ins }; return []any{46, xaBeX64JitLookupExt(ext, extTbl)} }(), acc),
		)
	}
}

// Rewrite and stream each function IR into `sst` (per-function numeric label scopes), threading veneer state;
// returns (sst next-id ven-map ven-rev).
func xaBeX64JitStreamIrs(irs any, jc any, nextId any, venMap any, venRev any, sst any) any {
	if (irs == nil) {
		return []any{sst, nextId, venMap, venRev}
	} else {
		rw := xaBeX64JitRwLoop(alHead(irs), jc, nextId, venMap, venRev, nil)
		return xaBeX64JitStreamIrs(
			alTail(irs),
			jc,
			nth(1, rw),
			nth(2, rw),
			nth(3, rw),
			xaStreamAddFnIr(nth(0, rw), nth(2, jc), sst),
		)
	}
}

// Link user, init, and top-level IR plus data into a W^X JIT package at `jitvbase`: user functions precede
// `xa_init_program` (the backtrace symbolization bound), top-level code and far veneers follow it. The host-symbol
// table holds only the externals the unit references (per call, so nothing is shared or stale across threads or
// units); it doubles as the assembler seed since no referenced external is a unit-local label.
func xaBeX64EmitJit(uIrs any, initIr any, topIrs any, udata any, symalist any, jitvbase any) any {
	uN := xaBeX64JitNormIrs(uIrs, nil)
	initN := xaNormInsts(initIr)
	topN := xaBeX64JitNormIrs(topIrs, nil)
	udataN := xaNormInsts(udata)
	localLbls := func() any {
		__th_1 := map[any]any{}
		__th_2 := xaBeX64JitCollectIrsLbls(uN, __th_1)
		__th_3 := xaBeX64JitCollectLbls(initN, __th_2)
		__th_4 := xaBeX64JitCollectIrsLbls(topN, __th_3)
		return xaBeX64JitCollectLbls(udataN, __th_4)
	}()
	need := func() any {
		__th_1 := map[any]any{}
		__th_2 := xaBeX64JitNeedIrs(uN, localLbls, __th_1)
		__th_3 := xaBeX64JitNeedLbls(initN, localLbls, __th_2)
		__th_4 := xaBeX64JitNeedIrs(topN, localLbls, __th_3)
		return xaBeX64JitNeedLbls(udataN, localLbls, __th_4)
	}()
	extTbl := func() any { if (alLen(need) == 0) { return map[any]any{} }; return xaBeX64JitExtNeed(symalist, need, map[any]any{}) }()
	jc := []any{localLbls, extTbl, jitvbase}
	sst0 := xaStreamNew(0, extTbl)
	r1 := xaBeX64JitStreamIrs(uN, jc, 0, map[any]any{}, nil, sst0)
	r2 := xaBeX64JitStreamIrs([]any{initN}, jc, nth(1, r1), nth(2, r1), nth(3, r1), nth(0, r1))
	r3 := xaBeX64JitStreamIrs(topN, jc, nth(1, r2), nth(2, r2), nth(3, r2), nth(0, r2))
	venRev := nth(3, r3)
	sst4 := func() any { if (venRev == nil) { return nth(0, r3) }; return xaStreamAddIr(reverse(venRev), jitvbase, nth(0, r3)) }()
	return xaStreamFinishJit(sst4, xaBeX64JitRewriteData(udataN, localLbls, extTbl, nil), jitvbase)
}

// Synthesize the JIT unit's `xa_init_program`: frame-sized gs:[504] stack check, sandbox fuel tick, counted frame,
// symbol/bigint/quote init, the rt_w2s_jit_init_freeze hook (non-sandbox units: a multicore CLI unit's constants go
// to the perm heap before any top-level form runs), then a call to the post-init top-level function (no standalone
// const freeze or sandbox-worker skip: those belong to the host binary); returns (cmod . peepholed-ir).
func xaBeX64JitInitProgramIr(cmod any, topFn any, fnLblMap any) any {
	initregs := []any{3, 14, 15}
	ctx0 := makeXaFnctx("", "", nil, nil, 0, 0, nil, nil, nil, nil, nil, initregs, 0, nil)
	qmod0 := xaBeX64CmodResetCode(cmod)
	rq := xaInitQuotesLoop(reverse(xaCmodXcmquos(qmod0)), ctx0, qmod0)
	qmod1 := alTail(rq)
	quocode := reverse(xaCmodXcmcode(qmod1))
	smod2 := xaBeX64CmodResetHot(qmod1)
	objpfx := xaCmodXcmobjpfx(smod2)
	nslots0 := alWrap((3 + xaFnctxXfcmaxslot(alHead(rq))))
	nslots := func() any { if ((nslots0 & 1) == 0) { return alWrap((nslots0 + 1)) }; return nslots0 }()
	sbP := xaCmodSandboxP(smod2)
	_sbFchk := func() any { if (alTruthy(sbP) && (nslots > 4096)) { return func() any { panic("Sandbox frame size limit exceeded") }() }; return true }()
	sgSt := xaBeX64EmitStackGuard(
		alWrap((8 * alWrap((nslots + 4)))),
		[]any{[]any{[]any{0, "xa_init_program"}}, nil, smod2},
	)
	b0 := nth(0, sgSt)
	smod3 := nth(2, sgSt)
	b1 := func() any { if alTruthy(sbP) { return xaAsm(b0, movRgs(11, 328), subRi(11, 1), movGsr(328, 11), jcc("l", "rt_sandbox_fuel_err")) }; return b0 }()
	b2 := xaRtProWith(nslots, 0, b1)
	b3 := xaInitSymsBuf(reverse(xaCmodXcmsymord(smod3)), objpfx, b2)
	b4 := xaInitBigsBuf(reverse(xaCmodXcmbigord(smod3)), objpfx, b3)
	b5 := xaRevPrepend(quocode, b4)
	b5f := func() any { if alTruthy(sbP) { return b5 }; return xaAsm(b5, call("rt_w2s_jit_init_freeze")) }()
	b6 := func() any { if (xaCmodXcmtops(smod3) == nil) { return b5f }; return xaAsm(b5f, call(xaBeX64FnLbl(topFn, fnLblMap))) }()
	b7 := xaRtEpiOnto(b6)
	return alCons(smod3, xaPeepholeForMod(reverse(b7), smod3))
}

// Compile AIR-L functions to peepholed x86-64 IR lists one after another (`o2-peep-p`: the AOT O2 peephole used for
// non-sandbox user code, else the module peephole), threading cmod intern tables; returns (irs . cmod).
func xaBeX64JitCompileIrsSeq(funcs any, fnLblMap any, dataMap any, cmod any, fastRaP any, checkP any, o2PeepP any, target any, nogcFns any, nhrCtx any, acc any) any {
	if (funcs == nil) {
		return alCons(reverse(acc), cmod)
	} else {
		res := xaBeX64CompileFnWithFactsNhr(
			alHead(funcs),
			fnLblMap,
			dataMap,
			cmod,
			fastRaP,
			checkP,
			target,
			nil,
			nogcFns,
			nhrCtx,
		)
		if alTruthy(xaAirErrP(res)) {
			panic(alTail(res))
		} else {
			payload := alTail(res)
			cmod1 := xaBeX64CmodResetHot(nth(1, payload))
			ir := nth(0, payload)
			opt := func() any { if alTruthy(o2PeepP) { return xaPeepholeO2(ir) }; return xaPeepholeForMod(ir, cmod1) }()
			return xaBeX64JitCompileIrsSeq(
				alTail(funcs),
				fnLblMap,
				dataMap,
				cmod1,
				fastRaP,
				checkP,
				o2PeepP,
				target,
				nogcFns,
				nhrCtx,
				alCons(opt, acc),
			)
		}
	}
}

// Label-id span reserved for each parallel JIT codegen chunk (chunk k counts up from `id0 + (k+1) * span`), so worker
// labels never collide; a chunk that would outgrow it fails closed in `xa-be-x64-jit-par-merge`.
func xaBeX64JitParSpan() any {
	return 10000000
}

// Worker cmod for one chunk: the fork-time module (its intern maps resolve what earlier code interned) with empty code,
// cold code, intern order lists, quotes and data, and the chunk's private label-id base.
func xaBeX64JitParCmod(mod any, baseId any) any {
	v := alTail(alTail(alTail(mod)))
	return alCons(nil, alCons(nil, alCons(baseId, alPut(alPut(alPut(alPut(alPut(v, 7, nil), 9, nil), 11, nil), 12, nil), 13, nil))))
}

// `pmap-vec` worker: compile one contiguous chunk of functions in order, exactly as the sequential loop would from the
// fork-time module; returns #(irs symord strord bigord quos data cold base-id final-id), the lists holding only
// what the chunk added (newest first).
func xaBeX64JitParChunk(task any) any {
	r := xaBeX64JitCompileIrsSeq(
		alAt(task, 1),
		alAt(task, 3),
		alAt(task, 4),
		alAt(task, 2),
		alAt(task, 5),
		alAt(task, 6),
		alAt(task, 7),
		xaAirRaTargetX64(),
		alAt(task, 8),
		alAt(task, 9),
		nil,
	)
	cm := alTail(r)
	return []any{
		alHead(r),
		xaCmodXcmsymord(cm),
		xaCmodXcmstrord(cm),
		xaCmodXcmbigord(cm),
		xaCmodXcmquos(cm),
		xaCmodXcmdata(cm),
		xaCmodXcmcold(cm),
		alAt(task, 0),
		xaCmodXcmid(cm),
	}
}

// Build the contiguous, order-preserving chunk tasks from the chunk lists of `xa-be-x64-jit-par-split`.
func xaBeX64JitParTasks(chunks any, k any, id0 any, cmod any, fnLblMap any, dataMap any, fastRaP any, checkP any, o2PeepP any, nogcFns any, nhrCtx any, acc any) any {
	if (chunks == nil) {
		return xaAirListToVec(reverse(acc))
	} else {
		base := alWrap((id0 + alWrap((alWrap((k + 1)) * xaBeX64JitParSpan()))))
		return xaBeX64JitParTasks(
			alTail(chunks),
			alWrap((k + 1)),
			id0,
			cmod,
			fnLblMap,
			dataMap,
			fastRaP,
			checkP,
			o2PeepP,
			nogcFns,
			nhrCtx,
			alCons([]any{
				base,
				alHead(chunks),
				xaBeX64JitParCmod(cmod, base),
				fnLblMap,
				dataMap,
				fastRaP,
				checkP,
				o2PeepP,
				nogcFns,
				nhrCtx,
			}, acc),
		)
	}
}

// Codegen cost proxy of one AIR-L function: its instruction count plus one per block.
func xaBeX64JitFnWeightLoop(blks any, i any, n any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		return xaBeX64JitFnWeightLoop(
			blks,
			alWrap((i + 1)),
			n,
			alWrap((acc + alWrap((1 + xaAirVNinsts(xaAirBlkInsts(xaAirVBlkAt(blks, i))))))),
		)
	}
}

// Weights of `funcs` in order.
func xaBeX64JitFnWeights(funcs any, acc any) any {
	if (funcs == nil) {
		return reverse(acc)
	} else {
		blks := xaAirFnBlocks(alHead(funcs))
		return xaBeX64JitFnWeights(
			alTail(funcs),
			alCons(xaBeX64JitFnWeightLoop(blks, 0, xaAirVNblks(blks), 0), acc),
		)
	}
}

// Index of the first chunk boundary `j*wt/k` (j <= k) that cumulative weight `c` has not reached.
func xaBeX64JitParNextJ(c any, k any, wt any, j any) any {
	if ((j < k) && (alWrap((c * k)) >= alWrap((j * wt)))) {
		return xaBeX64JitParNextJ(c, k, wt, alWrap((j + 1)))
	} else {
		return j
	}
}

// Cut `funcs` (weights `ws`, total `wt`) into at most `k` contiguous non-empty chunks of about `wt/k` weight each,
// closing a chunk once the running weight `c` passes the next boundary; deterministic in the input alone.
func xaBeX64JitParSplit(funcs any, ws any, k any, wt any, c any, j any, cur any, acc any) any {
	if (funcs == nil) {
		return reverse(func() any { if (cur == nil) { return acc }; return alCons(reverse(cur), acc) }())
	} else {
		c1 := alWrap((c + alHead(ws)))
		cur1 := alCons(alHead(funcs), cur)
		if ((j < k) && (alWrap((c1 * k)) >= alWrap((j * wt)))) {
			return xaBeX64JitParSplit(
				alTail(funcs),
				alTail(ws),
				k,
				wt,
				c1,
				xaBeX64JitParNextJ(c1, k, wt, j),
				nil,
				alCons(reverse(cur1), acc),
			)
		} else {
			return xaBeX64JitParSplit(alTail(funcs), alTail(ws), k, wt, c1, j, cur1, acc)
		}
	}
}

// Sum of a weight list.
func xaBeX64JitSum(ws any, acc any) any {
	if (ws == nil) {
		return acc
	} else {
		return xaBeX64JitSum(alTail(ws), alWrap((acc + alHead(ws))))
	}
}

// Fold one chunk's new intern entries (`fwd`, oldest first) into the module table `tbl` and order list `mord`: a key
// that an earlier chunk already interned keeps the module's id, and the chunk's label (`pfx` + id) for it is mapped to
// the module label in `ren`, exactly the dedup a sequential compile performs; returns (tbl mord ren).
func xaBeX64JitParMergeOrd(fwd any, pfx any, mod any, tbl any, mord any, ren any) any {
	if (fwd == nil) {
		return []any{tbl, mord, ren}
	} else {
		it := alHead(fwd)
		hit := xaSbGetVal(alTail(it), tbl)
		if (hit == nil) {
			return xaBeX64JitParMergeOrd(
				alTail(fwd),
				pfx,
				mod,
				xaSbPut(alTail(it), alHead(it), tbl),
				alCons(it, mord),
				ren,
			)
		} else {
			return xaBeX64JitParMergeOrd(
				alTail(fwd),
				pfx,
				mod,
				tbl,
				mord,
				alPut(ren, xaObjSym(pfx, alHead(it), mod), xaObjSym(pfx, hit, mod)),
			)
		}
	}
}

// The renamed label operand of one IR instruction (label-bearing opcodes as in `xa-be-x64-jit-need-lbls`, symbolic or
// numeric), or nil when it carries no label from `ren`.
func xaBeX64JitParRenLbl(ins any, ren any) any {
	op := func() any { if numberp(alHead(ins)) { return alHead(ins) }; return xaOpId(alHead(ins)) }()
	__xar_case_k := op
	switch __xar_case_k {
	case 7, 8, 9, 17, 47:
		return alGet(ren, nth(1, ins))
	case 5, 6, 15, 16:
		return alGet(ren, nth(2, ins))
	default:
		return nil
	}
}

// True when some instruction of `insts` references a label renamed in `ren`.
func xaBeX64JitParRenHitP(insts any, ren any) any {
	if (insts == nil) {
		return nil
	} else if (xaBeX64JitParRenLbl(alHead(insts), ren) == nil) {
		return xaBeX64JitParRenHitP(alTail(insts), ren)
	} else {
		return true
	}
}

// Rewrite the label operands of `insts` through `ren` (renamed instructions come out in numeric-opcode form).
func xaBeX64JitParRenInsts(insts any, ren any, acc any) any {
	if (insts == nil) {
		return reverse(acc)
	} else {
		ins := alHead(insts)
		nl := xaBeX64JitParRenLbl(ins, ren)
		op := func() any { if numberp(alHead(ins)) { return alHead(ins) }; return xaOpId(alHead(ins)) }()
		return xaBeX64JitParRenInsts(
			alTail(insts),
			ren,
			alCons(func() any {
				if (nl == nil) {
					return ins
				} else if alTruthy(func() any {
					__xar_case_k := op
					switch __xar_case_k {
					case 7, 8, 9, 17, 47:
						return true
					default:
						return nil
					}
				}()) {
					return alCons(op, alCons(nl, alTail(alTail(ins))))
				} else {
					return alCons(op, alCons(nth(1, ins), alCons(nl, alTail(alTail(alTail(ins))))))
				}
			}(), acc),
		)
	}
}

// Apply `ren` to each function IR of a chunk, copying only the IRs that reference a renamed label.
func xaBeX64JitParRenIrs(irs any, ren any, acc any) any {
	if (irs == nil) {
		return reverse(acc)
	} else {
		return xaBeX64JitParRenIrs(
			alTail(irs),
			ren,
			alCons(func() any { if alTruthy(xaBeX64JitParRenHitP(alHead(irs), ren)) { return xaBeX64JitParRenInsts(alHead(irs), ren, nil) }; return alHead(irs) }(), acc),
		)
	}
}

// Merge chunk results in chunk order into the fork-time module `mod`: intern entries are deduplicated and renamed as
// above, quotes, data and cold code are prepended chunk by chunk, so the module and every IR match what the
// sequential loop produces up to label names; returns (irs . cmod) with the id counter past every chunk's span.
func xaBeX64JitParMerge(resVec any, idx any, mod any, syms any, symord any, strs any, strord any, bigs any, bigord any, quos any, data any, cold any, irsRev any) any {
	if (idx >= alLen(resVec)) {
		v := alTail(alTail(alTail(mod)))
		return alCons(reverse(irsRev), alCons(nil, alCons(cold, alCons(alWrap((xaCmodXcmid(mod) + alWrap((alWrap((idx + 1)) * xaBeX64JitParSpan())))), alPut(alPut(alPut(alPut(alPut(alPut(alPut(alPut(v, 6, syms), 7, symord), 8, strs), 9, strord), 10, bigs), 11, bigord), 12, quos), 13, data)))))
	} else {
		res := alAt(resVec, idx)
		if (alAt(res, 8) >= alWrap((alAt(res, 7) + xaBeX64JitParSpan()))) {
			panic("x86-64 JIT parallel codegen: chunk label-id span exhausted")
		} else {
			ms := xaBeX64JitParMergeOrd(reverse(alAt(res, 1)), "xsym_", mod, syms, symord, map[any]any{})
			mt := xaBeX64JitParMergeOrd(reverse(alAt(res, 2)), "xstr_", mod, strs, strord, nth(2, ms))
			mb := xaBeX64JitParMergeOrd(reverse(alAt(res, 3)), "xbig_", mod, bigs, bigord, nth(2, mt))
			ren := nth(2, mb)
			dupP := (alLen(ren) > 0)
			cirs := func() any { if alTruthy(dupP) { return xaBeX64JitParRenIrs(alAt(res, 0), ren, nil) }; return alAt(res, 0) }()
			cdata := func() any { if alTruthy(dupP) { return xaBeX64JitParRenInsts(alAt(res, 5), ren, nil) }; return alAt(res, 5) }()
			return xaBeX64JitParMerge(
				resVec,
				alWrap((idx + 1)),
				mod,
				nth(0, ms),
				nth(1, ms),
				nth(0, mt),
				nth(1, mt),
				nth(0, mb),
				nth(1, mb),
				xaAppendFast(alAt(res, 4), quos),
				xaAppendFast(cdata, data),
				xaAppendFast(alAt(res, 6), cold),
				xaRevPrepend(cirs, irsRev),
			)
		}
	}
}

// Compile `n` (>= the parallel threshold) non-sandbox functions as up to `k` weight-balanced contiguous chunks over
// `pmap-vec` (the pool claims chunks dynamically; the runtime runs them inline inside an `xa-jit-call`, a sandbox or a
// non-main thread), then merge them deterministically. Quoted data labels are registered on the parent module first,
// so chunks never build a second quote object for a label another chunk also references.
func xaBeX64JitParCompileIrs(funcs any, n any, fnLblMap any, dataMap any, cmod0 any, fastRaP any, checkP any, o2PeepP any) any {
	cmod := xaCmodPreregQuoteDm(dataMap, cmod0)
	ws := xaBeX64JitFnWeights(funcs, nil)
	k := xaBeX64JitParNchunks(n)
	chunks := xaBeX64JitParSplit(funcs, ws, k, xaBeX64JitSum(ws, 0), 0, 1, nil, nil)
	tasks := xaBeX64JitParTasks(
		chunks,
		0,
		xaCmodXcmid(cmod),
		cmod,
		fnLblMap,
		dataMap,
		fastRaP,
		checkP,
		o2PeepP,
		xaBeX64ComputeNogcFns(funcs),
		xaBeX64MkNhrCtx(funcs, xaAirRaTargetX64()),
		nil,
	)
	resVec := pmapVec(xaBeX64JitParChunk, tasks)
	return xaBeX64JitParMerge(
		resVec,
		0,
		cmod,
		xaCmodXcmsyms(cmod),
		xaCmodXcmsymord(cmod),
		xaCmodXcmstrs(cmod),
		xaCmodXcmstrord(cmod),
		xaCmodXcmbigs(cmod),
		xaCmodXcmbigord(cmod),
		xaCmodXcmquos(cmod),
		xaCmodXcmdata(cmod),
		xaCmodXcmcold(cmod),
		nil,
	)
}

// Chunk count for `n` functions: about three functions per chunk, between 8 and 24, so the 8-thread pool can balance.
func xaBeX64JitParNchunks(n any) any {
	k := alWrap(alDiv(n, 3))
	if (k < 8) {
		return 8
	} else if (k > 24) {
		return 24
	} else {
		return k
	}
}

// Compile AIR-L functions to peepholed x86-64 IR lists, returning (irs . cmod). From 24 functions, non-sandbox units
// fan out over parallel chunk workers whose deterministic merge yields the sequential loop's IRs and module tables up
// to label names (so the linked package bytes are identical); sandbox units and smaller lists stay sequential.
func xaBeX64JitCompileIrs(funcs any, fnLblMap any, dataMap any, cmod any, fastRaP any, checkP any, o2PeepP any, target any, acc any) any {
	n := func() any { if ((acc == nil) && (xaCmodSandboxP(cmod) == nil)) { return xaListLen(funcs) }; return 0 }()
	if (n >= 24) {
		return xaBeX64JitParCompileIrs(funcs, n, fnLblMap, dataMap, cmod, fastRaP, checkP, o2PeepP)
	} else {
		return xaBeX64JitCompileIrsSeq(
			funcs,
			fnLblMap,
			dataMap,
			cmod,
			fastRaP,
			checkP,
			o2PeepP,
			target,
			xaBeX64ComputeNogcFns(funcs),
			xaBeX64MkNhrCtx(funcs, target),
			acc,
		)
	}
}

// Lower a prepared cmod through AIR (full H/L optimization, or verify-only with fast RA and post-RA checks for
// sandboxes) to x86-64 and link a W^X JIT package; the top-level function and its lifted lambdas are split past
// `xa_init_program` exactly like the AOT layout so top-level quotes and backtraces behave identically.
func xaBeX64CompileJitFromCmod(cmod0 any, symalist any, jitvbase any) any {
	topFn := xaAirPickTopFn(xaCmodXcmfuns(cmod0), 0)
	fnLblMap0 := xaAirBuildFnLblMap(cmod0, topFn)
	lr := xaAirLLowerModCmodOpts(cmod0, topFn, []any{"jit", true, nil})
	hmod := func() any { if alTruthy(xaAirErrP(lr)) { return func() any { panic(alTail(lr)) }() }; return alTail(lr) }()
	dataMap := xaAirBuildDataMapLoop(xaAirModData(hmod), map[any]any{})
	sb := (!(xaCmodSandboxP(cmod0) == nil))
	lmod := func() any { if alTruthy(sb) { return xaAirOptVerifyHmod(true, hmod) }; return xaAirOptCompileHmod(nil, hmod) }()
	lfuncs := xaAirModFuncs(lmod)
	fnLblMap := xaAirRegLiftedLamsLoop(lfuncs, fnLblMap0, 0)
	cmod0b := xaAirEmitLamClos(lfuncs, fnLblMap, topFn, cmod0)
	target := xaAirRaTargetX64()
	fSp := xaAirSplitTopFn(lfuncs, topFn, xaCmodXcmfuns(cmod0b), nil, nil)
	upr := xaBeX64JitCompileIrs(
		alHead(fSp),
		fnLblMap,
		dataMap,
		cmod0b,
		sb,
		sb,
		(!alTruthy(sb)),
		target,
		nil,
	)
	tpr := xaBeX64JitCompileIrs(alTail(fSp), fnLblMap, dataMap, alTail(upr), sb, sb, nil, target, nil)
	ipr := xaBeX64JitInitProgramIr(alTail(tpr), topFn, fnLblMap)
	return xaBeX64EmitJit(
		alHead(upr),
		alTail(ipr),
		alHead(tpr),
		xaBuildUserData(alHead(ipr)),
		symalist,
		jitvbase,
	)
}

// Run the x86-64 JIT front end over raw Alien forms on the whole program (user macros, std prelude, scan, &rest
// lowering, export uniqueness, function caps, uniqueness, shake, fixparams and type inference), so every checked
// error is raised before any codegen; returns `(cmod . uforms)` with the user-macro-expanded forms.
// !caps: (!jit !io !try)
func xaBeX64JitFrontend(forms any) any {
	upm := xaExpandUserMacrosPm(forms, nil, nil)
	uforms := alHead(upm)
	mforms := xaModLocalizeGenPrivs(
		xaPrepFormsWith(
			uforms,
			alOr(xaFormsUseStdP([]any{uforms}), func() any { return xaAirRestApplyPlpP(uforms) }),
		),
		alTail(upm),
	)
	noTc := xaCliNoTypecheckP()
	strictTc := xaCliStrictTypesP()
	mod0a := xaCmodNew()
	mod0 := func() any { if (alTruthy(noTc) || alTruthy(strictTc)) { return xaCmodSetO2(mod0a, []any{nil, nil, nil, xaCflagsWithTc(nil, noTc, strictTc)}) }; return mod0a }()
	mod1r := xaScanTopLoopPre(mforms, mod0)
	_ffi := xaFfiValidateMod(mod1r)
	mod1 := xaRstlLowerCmod(mod1r)
	mod1s := xaShakeMod(xaCheckUniqueMod(xaCheckFnCapsMod(xaCheckJitExportUniq(mod1), nil)), nil)
	mod1f := xaInferFixparams(mod1s)
	mod1ty := xaInferTypesMod(mod1f)
	return alCons(mod1ty, uforms)
}

// Compile raw Alien forms (user macros, std prelude, scan, shake, fixparam and type inference) into an x86-64
// AIR W^X JIT package linked against the host runtime symbols in `symalist`.
// !caps: (!jit !io !try)
func xaBeX64CompileJit(forms any, symalist any, jitvbase any) any {
	return xaBeX64CompileJitFromCmod(alHead(xaBeX64JitFrontend(forms)), symalist, jitvbase)
}

// Hardened sandbox front end (AST shape/cost budget, purity, no defmacro, no std redefinition, static caps) that
// compiles untrusted forms into a fuel-ticked x86-64 AIR W^X JIT package. Macros expand once, under the node
// budget, and the scan takes that output as is: a second expansion would rerun trait Pass A over its own
// `__xat_` helpers and reject them. The defmacro expander's scratch unit compiles only the functions its walker and
// user macros reach (`xa-umac-scratch-shake`), and when its helpers shadow builtins its generated code calls them by
// their `__xa_b_` aliases (`xa-umac-shield-forms`).
// !caps: !io
func xaBeX64CompileJitSandbox(forms0 any, symalist any, jitvbase any, caps any) any {
	forms := xaNormVecLits(forms0)
	mscratch := xaMacroScratchCapsP(caps)
	_dchk := func() any { if alTruthy(mscratch) { return true }; return xaSbxCheckDepth(forms) }()
	_chk := xaCheckNoInternalOps(forms)
	_pchk := xaCheckPureSyntax(forms)
	_sbok := func() any { if alTruthy(mscratch) { return true }; return xaSbValidateAst(forms) }()
	_nchk := xaModChkNestedModimp(forms)
	mforms := func() any { if alTruthy(xaModHasFormsP(forms)) { return xaExpandModules(forms) }; return forms }()
	_nomac := func() any { if alTruthy(xaUmacHasDefmacroP(mforms)) { return func() any { panic("defmacro is not supported inside xa-jit-sandbox; pre-expand macros first") }() }; return true }()
	expanded := xaExpandMacrosLim(mforms, func() any { if alTruthy(mscratch) { return 0 }; return 20000 }())
	_dchk2 := func() any { if alTruthy(mscratch) { return true }; return xaSbxCheckDepth(expanded) }()
	_nstd := xaSbCheckNoStdRedef(expanded)
	snames := xaPrepShadowNames(expanded, nil)
	uforms := func() any { if (alTruthy(mscratch) && (!(snames == nil))) { return xaUmacShieldForms(expanded, snames) }; return expanded }()
	stdforms := xaPrepStdFormsSn(snames)
	pforms := xaAppendFast(stdforms, uforms)
	cspec := xaSandboxCapsSpec(caps)
	cf := xaCflagsWithTc([]any{nil, cspec, true}, xaCliNoTypecheckDirectP(), xaCliStrictTypesDirectP())
	mod0a := xaCmodNew()
	mod0 := xaBeX64CmodSetPureO2(mod0a, []any{nil, nil, nil, cf})
	mod1 := xaRstlLowerCmod(xaScanTopLoopPre(pforms, mod0))
	mod1u := xaCheckUniqueMod(xaCheckFnCapsMod(xaCheckJitExportUniq(mod1), true))
	mod1s := func() any { if alTruthy(mscratch) { return xaUmacScratchShake(mod1u, uforms, stdforms) }; return xaShakeMod(mod1u, nil) }()
	mod1c := xaCheckCapsMod(xaCheckFnCapsMod(mod1s, true))
	mod1f := xaInferFixparams(mod1c)
	mod1ty := xaInferTypesMod(mod1f)
	return xaBeX64CompileJitFromCmod(mod1ty, symalist, jitvbase)
}

