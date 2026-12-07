// [Alien pure view (go) | 47 fns, 0 structs | 0 effectful]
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

// SysV GPR argument mask for a fixed arity `n` (rdi, rsi, rdx, rcx, r8, r9 in order; 6 or more means all six).
// local
func xavAmirArityMask(n int64) int64 {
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

// GPRs a direct `rt_*` call or jump reads as arguments (the registers xav-amir-call-prov-err checks), or 0 for a trap.
// local
func xavAmirRtUseMask(tgt string) int64 {
	if alEqual(tgt, "rt_call_clo") {
		return 196
	} else if alTruthy(xavRtVariadicNameP(tgt)) {
		return 192
	} else if alEqual(tgt, "rt_unwind_return") {
		return 128
	} else if alTruthy(xavTrapLabelP(tgt)) {
		return 0
	} else if alEqual(tgt, "rt_tail_guard_chk") {
		return 2049
	} else if alEqual(tgt, "rt_alloc_clo") {
		return 198
	} else {
		return xavAmirArityMask(xavAmirRtArity(tgt))
	}
}

// Locate the `lea-rip r11, lbl` target of a `rt_tail_guard` transfer within the preceding `rem` instructions of
// the same straight-line code, or nil.
// local
func xavAmirTgTarget(imap XaiInstVec, i int64, rem int64) any {
	if ((i < 0) || (rem < 0)) {
		return nil
	} else {
		ins := alAt(imap, i)
		op := alHead(ins)
		if ((op == 15) && alEqual(xavI1(ins), 11) && stringp(xavI2(ins))) {
			return xavI2(ins)
		} else if ((op == 0) || (op == 9) || (op == 59)) {
			return nil
		} else if (!((xavGprWriteSuperset(ins) & 2048) == 0)) {
			return nil
		} else {
			return xavAmirTgTarget(imap, alWrap((i - 1)), alWrap((rem - 1)))
		}
	}
}

// Proven SysV argument mask of the dynamic closure dispatch through `treg` at `i + 1`: scanning backward within
// straight-line code, `treg` must be last written by the code-pointer load `(2 treg clo 4)`, and `clo` (followed back
// through plain `mov` copies, never otherwise rewritten) must have passed the exact arity guard
// `(2 r clo 12) (10 r K) (5|6 "ne" ...)` whose fallthrough reaches the dispatch, proving `K` (0..6) arguments.
// Anything else (no guard, no branch, another register, a call or label on the way) fails closed to all six (966).
// local
func xavAmirCloArityMask(imap XaiInstVec, i int64, treg int64) int64 {
	return xavAmirCloTgtScan(imap, i, 24, treg)
}

// Find the code-pointer load `(2 treg clo 4)` that last wrote `treg`, then look for `clo`'s arity guard.
// local
func xavAmirCloTgtScan(imap XaiInstVec, i int64, rem int64, treg int64) int64 {
	if ((i < 0) || (rem < 0)) {
		return 966
	} else {
		ins := alAt(imap, i)
		op := alHead(ins)
		if ((op == 0) || (op == 9) || (op == 59)) {
			return 966
		} else if ((xavGprWriteSuperset(ins) & xavBitm(treg)) == 0) {
			return xavAmirCloTgtScan(imap, alWrap((i - 1)), alWrap((rem - 1)), treg)
		} else if ((op == 2) &&
			alEqual(xavI1(ins), treg) &&
			alEqual(xavI3(ins), 4) &&
			alTruthy(fixnump(xavI2(ins))) &&
			(!(xavI2(ins) == treg))) {
			return xavAmirCloChkScan(imap, alWrap((i - 1)), alWrap((rem - 1)), xavI2(ins))
		} else {
			return 966
		}
	}
}

// Look backward for the arity guard `(2 r clo 12) (10 r K) (5|6 "ne" ...)` of closure register `clo`, following plain
// `mov clo, src` copies to `src`; any other write to `clo`, a call or a label fails closed (966).
// local
func xavAmirCloChkScan(imap XaiInstVec, i int64, rem int64, clo int64) int64 {
	if ((i < 2) || (rem < 0)) {
		return 966
	} else {
		ins := alAt(imap, i)
		op := alHead(ins)
		if ((op == 0) || (op == 9) || (op == 59)) {
			return 966
		} else if (((op == 5) || (op == 6)) && alEqual(xavI1(ins), "ne")) {
			cmp := alAt(imap, alWrap((i - 1)))
			ld := alAt(imap, alWrap((i - 2)))
			if ((alHead(cmp) == 10) &&
				(alHead(ld) == 2) &&
				alEqual(xavI1(cmp), xavI1(ld)) &&
				alEqual(xavI2(ld), clo) &&
				alEqual(xavI3(ld), 12) &&
				(!(alEqual(xavI1(ld), clo))) &&
				alTruthy(fixnump(xavI2(cmp))) &&
				(xavI2(cmp) >= 0) &&
				(xavI2(cmp) <= 6)) {
				return xavAmirArityMask(xavI2(cmp))
			} else {
				return xavAmirCloChkScan(imap, alWrap((i - 1)), alWrap((rem - 1)), clo)
			}
		} else if ((xavGprWriteSuperset(ins) & xavBitm(clo)) == 0) {
			return xavAmirCloChkScan(imap, alWrap((i - 1)), alWrap((rem - 1)), clo)
		} else if ((op == 1) && alEqual(xavI1(ins), clo) && alTruthy(fixnump(xavI2(ins)))) {
			return xavAmirCloChkScan(imap, alWrap((i - 1)), alWrap((rem - 1)), xavI2(ins))
		} else {
			return 966
		}
	}
}

// True when block `[idx, end)` is a trap-only leaf: it touches no memory and no stack (no load, store, lea, push,
// pop or string move) and ends in a non-returning trap transfer, so frame spills feeding only it are dead.
// local
func xavAmirTrapLeafBlkP(imap XaiInstVec, idx int64, end int64, sawTrap bool) bool {
	if (idx >= end) {
		return sawTrap
	} else {
		ins := alAt(imap, idx)
		op := alHead(ins)
		if (((op == 9) || (op == 7) || (op == 8)) && alTruthy(xavTrapLabelP(xavI1(ins)))) {
			return xavAmirTrapLeafBlkP(imap, alWrap((idx + 1)), end, true)
		} else if ((op == 9) ||
			(op == 59) ||
			(op == 60) ||
			(op == 21) ||
			(op == 5) ||
			(op == 6) ||
			(op == 7) ||
			(op == 8) ||
			(op == 14) ||
			(op == 18) ||
			(op == 19) ||
			(op == 20) ||
			(op == 53) ||
			(op == 54) ||
			(op == 55) ||
			(op == 148)) {
			return nil
		} else if ((op == 1) && (alEqual(xavI2(ins), 4) || alEqual(xavI2(ins), 5))) {
			return nil
		} else if alTruthy(func() any {
			mk, _, _, _ := xavAmirMemInfo(ins)
			return (!(mk == 0))
		}()) {
			return nil
		} else {
			return xavAmirTrapLeafBlkP(imap, alWrap((idx + 1)), end, sawTrap)
		}
	}
}

// Scan backward before a `ret` at `i + 1` within straight-line code for the explicit publication `(4 11 K)
// (71 216 11)` or `(150 216 K)` plus a `(71 224 r)` marker with no intervening call, label, branch, syscall or
// `(150 224 0)`: the proven count 2..4, or 1 when unproven. The count must come from the gs:[216] write closest to
// the `ret`, so any other gs:[216] or gs:[224] immediate write, a second gs:[216] write, or an r11 rewrite between
// `(4 11 K)` and `(71 216 11)` fails closed to 1.
// local
func xavAmirRetMvKLoop(imap XaiInstVec, i int64, rem int64, has224 bool, saw216 bool, k int64) int64 {
	if ((i < 0) || (rem < 0) || (alTruthy(has224) && (k >= 2))) {
		if (alTruthy(has224) && (k >= 2)) {
			if (k > 4) {
				return 4
			} else {
				return k
			}
		} else {
			return 1
		}
	} else {
		ins := alAt(imap, i)
		op := alHead(ins)
		gsOff := func() any { if ((op == 71) || (op == 150)) { return xavI1(ins) }; return -1 }()
		if ((op == 0) ||
			(op == 9) ||
			(op == 59) ||
			(op == 53) ||
			(op == 5) ||
			(op == 6) ||
			(op == 7) ||
			(op == 8) ||
			(op == 21) ||
			(op == 60)) {
			return 1
		} else if ((op == 71) && alEqual(gsOff, 224)) {
			return xavAmirRetMvKLoop(imap, alWrap((i - 1)), alWrap((rem - 1)), true, saw216, k)
		} else if (((op == 150) && alEqual(gsOff, 224)) ||
			(alEqual(gsOff, 216) && (alTruthy(saw216) || (k >= 2)))) {
			return 1
		} else if ((op == 71) && alEqual(gsOff, 216)) {
			if alEqual(xavI2(ins), 11) {
				return xavAmirRetMvKLoop(imap, alWrap((i - 1)), alWrap((rem - 1)), has224, true, k)
			} else {
				return 1
			}
		} else if ((op == 150) && alEqual(gsOff, 216)) {
			iv := xavI2(ins)
			if (alTruthy(fixnump(iv)) && (iv >= 2) && (iv <= 8)) {
				return xavAmirRetMvKLoop(imap, alWrap((i - 1)), alWrap((rem - 1)), has224, nil, iv)
			} else {
				return 1
			}
		} else if (alTruthy(saw216) && (op == 4) && alEqual(xavI1(ins), 11)) {
			iv := xavI2(ins)
			if (alTruthy(fixnump(iv)) && (iv >= 2) && (iv <= 8)) {
				return xavAmirRetMvKLoop(imap, alWrap((i - 1)), alWrap((rem - 1)), has224, nil, iv)
			} else {
				return 1
			}
		} else if (alTruthy(saw216) && (!((xavGprWriteSuperset(ins) & 2048) == 0))) {
			return 1
		} else {
			return xavAmirRetMvKLoop(imap, alWrap((i - 1)), alWrap((rem - 1)), has224, saw216, k)
		}
	}
}

// Uses of a direct, conditional or indirect transfer `ins` at `idx` for xav-amir-blk-arg-sum:
// `(values use-mask def-mask callee)`, `callee` a user target string whose live-on-entry mask also flows in, or nil.
// local
func xavAmirXferArgUse(imap XaiInstVec, ins []any, idx int64, isJtbl bool) (int64, int64, any) {
	op := alHead(ins)
	tgt := func() any { if ((op == 5) || (op == 6)) { return xavI2(ins) }; return xavI1(ins) }()
	callP := ((op == 9) || (op == 59))
	if ((op == 59) || (op == 60)) {
		return (xavBitm(tgt) | func() any { if ((op == 60) && alTruthy(isJtbl)) { return 0 }; return (1024 | xavAmirCloArityMask(imap, alWrap((idx - 1)), tgt)) }()), func() any { if alTruthy(callP) { return 263 }; return 0 }(), nil
	} else if alEqual(tgt, "rt_tail_guard") {
		rtgt := xavAmirTgTarget(imap, alWrap((idx - 1)), 12)
		if (alEqual(rtgt, "rt_b_apply") || alEqual(rtgt, "rt_b_funcall")) {
			return 2241, 0, nil
		} else if (stringp(rtgt) && (!(alTruthy(stringEqAt(rtgt, 0, "rt_"))))) {
			return 2049, 0, rtgt
		} else {
			return (3073 | xavAmirCloArityMask(imap, alWrap((idx - 1)), 11)), 0, nil
		}
	} else if (stringp(tgt) && alTruthy(stringEqAt(tgt, 0, "rt_"))) {
		return xavAmirRtUseMask(tgt), func() any {
			if (!alTruthy(callP)) {
				return 0
			} else if (alEqual(tgt, "rt_b_funcall") || alEqual(tgt, "rt_b_apply") || alEqual(tgt, "rt_call_clo")) {
				return 263
			} else {
				return 1
			}
		}(), nil
	} else if stringp(tgt) {
		return 0, func() any { if alTruthy(callP) { return 263 }; return 0 }(), tgt
	} else {
		return 966, func() any { if alTruthy(callP) { return 263 }; return 0 }(), nil
	}
}

// Summarize block `[idx, end)` for conservative live-on-entry GPR reads (mask 53199: every GPR but rsp/rbp/r12/r13):
// `(values use-mask def-mask user-callees)` where each user callee is `(tgt . avail)`, `avail` the registers the
// block has not yet defined at the transfer. Only full writes define a register (cmov, setcc, partial and implicit
// writes never do); a frame spill feeding a trap-only leaf successor (`trap-succ`) is no use. A multi-value count store
// `(71 216 r)` or `(150 216 K)` uses the rdx/rcx/r8 registers its count returns (all three when the count is not an
// adjacent constant), since a caller reads them as values after the call.
// local
func xavAmirBlkArgSum(imap XaiInstVec, idx int64, end int64, l2b XaiStrIntMap, isJtbl bool, trapSucc bool, used int64, defd int64, callees []any) (any, any, any) {
	if (idx >= end) {
		return used, defd, callees
	} else {
		ins := alAt(imap, idx)
		op := alHead(ins)
		avail := (53199 & (defd ^ 65535))
		__xar_case_k := op
		switch __xar_case_k {
		case 5, 6, 7, 8:
			if alHas(l2b, xavLblKey(func() any { if ((op == 5) || (op == 6)) { return xavI2(ins) }; return xavI1(ins) }())) {
				return xavAmirBlkArgSum(imap, alWrap((idx + 1)), end, l2b, isJtbl, trapSucc, used, defd, callees)
			} else {
				return xavAmirBlkArgXfer(imap, ins, idx, end, l2b, isJtbl, trapSucc, used, defd, callees, avail)
			}
		case 9, 59, 60:
			return xavAmirBlkArgXfer(imap, ins, idx, end, l2b, isJtbl, trapSucc, used, defd, callees, avail)
		case 21:
			return xavAmirBlkArgSum(
				imap,
				alWrap((idx + 1)),
				end,
				l2b,
				isJtbl,
				trapSucc,
				(used | (1 & avail)),
				defd,
				callees,
			)
		case 18:
			if ((alWrap((idx + 20)) == end) && alTruthy(xavAmirCatchArenaUnwindP(imap, idx, end))) {
				return (used | (512 & avail)), defd, callees
			} else {
				return xavAmirBlkArgPlain(imap, ins, op, idx, end, l2b, isJtbl, trapSucc, used, defd, callees, avail)
			}
		case 4:
			if ((alWrap((idx + 11)) == end) && alTruthy(xavAmirCatchRetTailP(imap, idx, end))) {
				k := xavI2(ins)
				rm := func() any {
					if (k >= 4) {
						return 902
					} else if (k == 3) {
						return 646
					} else {
						return 644
					}
				}()
				return (used | (rm & avail)), defd, callees
			} else {
				return xavAmirBlkArgPlain(imap, ins, op, idx, end, l2b, isJtbl, trapSucc, used, defd, callees, avail)
			}
		case 71:
			if alEqual(xavI1(ins), 216) {
				r := xavI2(ins)
				prv := func() any { if (idx > 0) { return alAt(imap, alWrap((idx - 1))) }; return nil }()
				k := func() any { if (pairp(prv) && (alHead(prv) == 4) && alEqual(xavI1(prv), r) && alTruthy(fixnump(xavI2(prv)))) { return xavI2(prv) }; return 4 }()
				rm := (xavBitm(r) | xavAmirMvNeedMask(k))
				return xavAmirBlkArgSum(
					imap,
					alWrap((idx + 1)),
					end,
					l2b,
					isJtbl,
					trapSucc,
					(used | (rm & avail)),
					defd,
					callees,
				)
			} else {
				return xavAmirBlkArgPlain(imap, ins, op, idx, end, l2b, isJtbl, trapSucc, used, defd, callees, avail)
			}
		case 150:
			if alEqual(xavI1(ins), 216) {
				iv := xavI2(ins)
				rm := xavAmirMvNeedMask(func() any { if alTruthy(fixnump(iv)) { return iv }; return 4 }())
				return xavAmirBlkArgSum(
					imap,
					alWrap((idx + 1)),
					end,
					l2b,
					isJtbl,
					trapSucc,
					(used | (rm & avail)),
					defd,
					callees,
				)
			} else {
				return xavAmirBlkArgPlain(imap, ins, op, idx, end, l2b, isJtbl, trapSucc, used, defd, callees, avail)
			}
		case 140:
			if ((alWrap((idx + 1)) < end) && alTruthy(xavAmirSetccZextP(alAt(imap, alWrap((idx + 1))), ins))) {
				return xavAmirBlkArgSum(
					imap,
					alWrap((idx + 2)),
					end,
					l2b,
					isJtbl,
					trapSucc,
					used,
					(defd | (xavBitm(xavI2(ins)) & 53199)),
					callees,
				)
			} else {
				return xavAmirBlkArgPlain(imap, ins, op, idx, end, l2b, isJtbl, trapSucc, used, defd, callees, avail)
			}
		case 3:
			if (alTruthy(trapSucc) && alEqual(xavI1(ins), 5)) {
				return xavAmirBlkArgSum(imap, alWrap((idx + 1)), end, l2b, isJtbl, trapSucc, used, defd, callees)
			} else {
				return xavAmirBlkArgPlain(imap, ins, op, idx, end, l2b, isJtbl, trapSucc, used, defd, callees, avail)
			}
		default:
			return xavAmirBlkArgPlain(imap, ins, op, idx, end, l2b, isJtbl, trapSucc, used, defd, callees, avail)
		}
	}
}

// xav-amir-blk-arg-sum step for a non-local transfer (xav-amir-xfer-arg-use): its argument uses, return-register
// definitions and user callee edge.
// local
func xavAmirBlkArgXfer(imap XaiInstVec, ins []any, idx int64, end int64, l2b XaiStrIntMap, isJtbl bool, trapSucc bool, used int64, defd int64, callees []any, avail int64) any {
	rm, dm, callee := xavAmirXferArgUse(imap, ins, idx, isJtbl)
	return xavAmirBlkArgSum(
		imap,
		alWrap((idx + 1)),
		end,
		l2b,
		isJtbl,
		trapSucc,
		(used | (rm & avail)),
		(defd | (dm & 53199)),
		func() any { if (callee == nil) { return callees }; return alCons(alCons(callee, avail), callees) }(),
	)
}

// xav-amir-blk-arg-sum step for any other instruction: its GPR reads are uses, and only a full write (never cmov,
// setcc, bsf/bsr or syscall) defines its destination.
// local
func xavAmirBlkArgPlain(imap XaiInstVec, ins []any, op int64, idx int64, end int64, l2b XaiStrIntMap, isJtbl bool, trapSucc bool, used int64, defd int64, callees []any, avail int64) any {
	rm, wm, _, _ := xavAmirRwMasks(ins)
	fullW := (!((op == 76) || (op == 140) || (op == 78) || (op == 139) || (op == 53)))
	return xavAmirBlkArgSum(
		imap,
		alWrap((idx + 1)),
		end,
		l2b,
		isJtbl,
		trapSucc,
		(used | (rm & avail)),
		func() any { if alTruthy(fullW) { return (defd | (wm & 53199)) }; return defd }(),
		callees,
	)
}

// Summarize every block `b` in `[b, nb)` of one MIR function into `(vec use-mask def-mask succs callees)`; a block
// whose successors cannot be resolved reads every GPR (53199): unreachable it adds nothing, reachable the verifier
// rejects its function anyway. Returns (values t acc acyclic), `acyclic` when every successor follows its block
// (one backward pass then reaches the liveness fixed point).
// local
func xavAmirFnArgBlks(b int64, nb int64, bmap XaiBlkVec, imap XaiInstVec, llist []any, l2b XaiStrIntMap, fnName string, hasJtbl bool, jtblMap XaiJtblMap, acc map[int64]any, acyc bool) (any, any, any) {
	if (b >= nb) {
		return true, acc, acyc
	} else {
		succs, isJtbl, err, _ := xavAmirBlockSuccs(b, nb, bmap, imap, llist, l2b, fnName, hasJtbl, jtblMap)
		if (!(err == nil)) {
			return xavAmirFnArgBlks(
				alWrap((b + 1)),
				nb,
				bmap,
				imap,
				llist,
				l2b,
				fnName,
				hasJtbl,
				jtblMap,
				alPut(acc, b, []any{53199, 0, nil, nil}),
				acyc,
			)
		} else {
			br := alAt(bmap, b)
			trapSucc := alAnd(
				pairp(succs),
				func() any {
					return alAnd(
						(alTail(succs) == nil),
						func() any {
							return func() any {
								sbr := alAt(bmap, alHead(succs))
								return xavAmirTrapLeafBlkP(imap, alHead(sbr), alTail(sbr), nil)
							}()
						},
					)
				},
			)
			u, d, cs := xavAmirBlkArgSum(imap, alHead(br), alTail(br), l2b, isJtbl, trapSucc, 0, 0, nil)
			return xavAmirFnArgBlks(
				alWrap((b + 1)),
				nb,
				bmap,
				imap,
				llist,
				l2b,
				fnName,
				hasJtbl,
				jtblMap,
				alPut(acc, b, []any{u, d, succs, cs}),
				alAnd(acyc, func() any { return xavAmirSuccsAfterP(succs, b) }),
			)
		}
	}
}

// True when every successor block id in `succs` is greater than `b` (no back edge or self loop).
// local
func xavAmirSuccsAfterP(succs XaiIntList, b int64) bool {
	if (succs == nil) {
		return true
	} else if (alHead(succs) <= b) {
		return nil
	} else {
		return xavAmirSuccsAfterP(alTail(succs), b)
	}
}

// Live-on-entry mask of block 0 under the current callee masks: one backward pass for an acyclic CFG, else the
// iterated fixed point (xav-amir-fn-liveness-fix).
// local
func xavAmirFnLiveIn(nb int64, bsum map[int64]any, masks XaiStrIntMap, acyc bool) int64 {
	if alTruthy(acyc) {
		lin2, _ := xavAmirFnLivenessPass(alWrap((nb - 1)), bsum, masks, map[any]any{}, nil)
		return alNarrow[int64](alMapGetOr(lin2, 0, 0))
	} else {
		return xavAmirFnLivenessFix(nb, bsum, masks, map[any]any{}, alWrap((24 + nb)))
	}
}

// Union the live-in masks `lin` of successor blocks `succs`.
// local
func xavAmirSuccLiveOr(succs XaiIntList, lin XaiIntIntMap, acc int64) int64 {
	if (succs == nil) {
		return acc
	} else {
		return xavAmirSuccLiveOr(alTail(succs), lin, (acc | alMapGetOr(lin, alHead(succs), 0)))
	}
}

// Fold the current callee masks `masks` over one block's `(tgt . avail)` callee list.
// local
func xavAmirArgEdgesOr(cs []any, masks XaiStrIntMap, acc int64) int64 {
	if (cs == nil) {
		return acc
	} else {
		c := alHead(cs)
		return xavAmirArgEdgesOr(alTail(cs), masks, (acc | (alMapGetOr(masks, alHead(c), 53199) & alTail(c))))
	}
}

// One backward liveness pass over blocks `b` down to 0: (values lin changed).
// local
func xavAmirFnLivenessPass(b int64, bsum map[int64]any, masks XaiStrIntMap, lin XaiIntIntMap, chg bool) (any, any) {
	if (b < 0) {
		return lin, chg
	} else {
		v := bsum[b]
		cs := alAt(v, 3)
		u := func() any { if (cs == nil) { return alAt(v, 0) }; return xavAmirArgEdgesOr(cs, masks, alAt(v, 0)) }()
		nv := (u | (xavAmirSuccLiveOr(alAt(v, 2), lin, 0) & (53199 & (alAt(v, 1) ^ 65535))))
		ov := alMapGetOr(lin, b, 0)
		if (nv == ov) {
			return xavAmirFnLivenessPass(alWrap((b - 1)), bsum, masks, lin, chg)
		} else {
			return xavAmirFnLivenessPass(alWrap((b - 1)), bsum, masks, alPut(lin, b, nv), true)
		}
	}
}

// Iterate intra-procedural liveness to its fixed point and return block 0's live-in mask (53199 if not converged).
// local
func xavAmirFnLivenessFix(nb int64, bsum map[int64]any, masks XaiStrIntMap, lin XaiIntIntMap, steps int64) int64 {
	if (steps <= 0) {
		return 53199
	} else {
		lin2, chg := xavAmirFnLivenessPass(alWrap((nb - 1)), bsum, masks, lin, nil)
		if alTruthy(chg) {
			return xavAmirFnLivenessFix(nb, bsum, masks, lin2, alWrap((steps - 1)))
		} else {
			return alNarrow[int64](alMapGetOr(lin2, 0, 0))
		}
	}
}

// True when some block in `[b, nb)` has a user callee.
// local
func xavAmirFnHasCalleesP(b int64, nb int64, bsum map[int64]any) bool {
	if (b >= nb) {
		return nil
	} else if (!(alAt(bsum[b], 3) == nil)) {
		return true
	} else {
		return xavAmirFnHasCalleesP(alWrap((b + 1)), nb, bsum)
	}
}

// Minimum straight-line MV count over every `ret` of a function and its non-local tail callees: (values k callees);
// an indirect tail jump that is no verified jump-table dispatch, or a tail transfer into the runtime, proves only 1.
// local
func xavAmirFnMvScan(imap XaiInstVec, i int64, n int64, l2b XaiStrIntMap, mink int64, tcallees []any) (any, any) {
	if ((i >= n) || (mink <= 1)) {
		return mink, tcallees
	} else {
		ins := alAt(imap, i)
		op := alHead(ins)
		if (op == 21) {
			k := xavAmirRetMvKLoop(imap, alWrap((i - 1)), 16, nil, nil, 0)
			return xavAmirFnMvScan(
				imap,
				alWrap((i + 1)),
				n,
				l2b,
				func() any { if (k < mink) { return k }; return mink }(),
				tcallees,
			)
		} else if ((op == 7) || (op == 8) || (op == 5) || (op == 6)) {
			tgt := func() any { if ((op == 5) || (op == 6)) { return xavI2(ins) }; return xavI1(ins) }()
			if (alHas(l2b, xavLblKey(tgt)) || alTruthy(xavTrapLabelP(tgt))) {
				return xavAmirFnMvScan(imap, alWrap((i + 1)), n, l2b, mink, tcallees)
			} else if (stringp(tgt) && (!(alTruthy(stringEqAt(tgt, 0, "rt_"))))) {
				return xavAmirFnMvScan(imap, alWrap((i + 1)), n, l2b, mink, alCons(tgt, tcallees))
			} else {
				return 1, nil
			}
		} else if (op == 60) {
			_, tlbl := xavAmirJtblLoadSite(imap, 0, alWrap((i - 1)), xavI1(ins), 3)
			if (tlbl == nil) {
				return 1, nil
			} else {
				return xavAmirFnMvScan(imap, alWrap((i + 1)), n, l2b, mink, tcallees)
			}
		} else {
			return xavAmirFnMvScan(imap, alWrap((i + 1)), n, l2b, mink, tcallees)
		}
	}
}

// Per-function pre-pass: index one well-formed MIR function entry (kept in `icache` for xav-amir-verify-fn) and fold
// its argument-liveness block summaries, local live-in mask and MV-count scan into `(masks cfgs mvmap edges)`.
// local
func xavAmirInterprocFn(fe any, masks XaiStrIntMap, cfgs []any, mvmap XaiStrIntMap, edges []any, icache map[any]any) (any, any, any, any, any) {
	fnName := alStr(nth(0, fe))
	idxRes := xavIndexFn(nth(4, fe))
	n := nth(0, idxRes)
	imap := nth(1, idxRes)
	bmap := nth(2, idxRes)
	nb := nth(3, idxRes)
	l2b := nth(4, idxRes)
	llist := nth(5, idxRes)
	hasJtbl := (xavListLen(fe) == 6)
	jmap := func() any {
		if alTruthy(hasJtbl) {
			jok, _, jm, _ := xavAmirBuildJtblMap(nth(5, fe), l2b, fnName, map[any]any{}, map[any]any{})
			if alTruthy(jok) {
				return jm
			} else {
				return map[any]any{}
			}
		} else {
			return map[any]any{}
		}
	}()
	okS, bsum, acyc := xavAmirFnArgBlks(0, nb, bmap, imap, llist, l2b, fnName, hasJtbl, jmap, map[any]any{}, true)
	mk, tcs := xavAmirFnMvScan(imap, 0, n, l2b, 5, nil)
	m0 := func() any { if alTruthy(okS) { return xavAmirFnLiveIn(nb, bsum, masks, acyc) }; return 53199 }()
	initK := func() any {
		if (mk <= 1) {
			return 1
		} else if (mk > 4) {
			if (tcs == nil) {
				return 1
			} else {
				return 4
			}
		} else {
			return mk
		}
	}()
	return alPut(masks, fnName, m0), func() any { if (alTruthy(okS) && alTruthy(xavAmirFnHasCalleesP(0, nb, bsum))) { return alCons([]any{fnName, nb, bsum, acyc}, cfgs) }; return cfgs }(), func() any { if (initK > 1) { return alPut(mvmap, fnName, initK) }; return mvmap }(), func() any { if ((initK > 1) && (!(tcs == nil))) { return alCons(alCons(fnName, tcs), edges) }; return edges }(), alPut(icache, fnName, idxRes)
}

// Run xav-amir-interproc-fn over every function entry: (values masks cfgs mvmap edges icache).
// local
func xavAmirInterprocInit(fents []any, masks XaiStrIntMap, cfgs []any, mvmap XaiStrIntMap, edges []any, icache map[any]any) (any, any, any, any, any) {
	if (fents == nil) {
		return masks, cfgs, mvmap, edges, icache
	} else {
		m1, c1, v1, e1, i1 := xavAmirInterprocFn(alHead(fents), masks, cfgs, mvmap, edges, icache)
		return xavAmirInterprocInit(alTail(fents), m1, c1, v1, e1, i1)
	}
}

// One inter-procedural least-fixed-point pass of the argument masks over the summaries `cfgs`: (values masks chg).
// local
func xavAmirArgMasksPass(cfgs []any, masks XaiStrIntMap, chg bool) (any, any) {
	if (cfgs == nil) {
		return masks, chg
	} else {
		e := alHead(cfgs)
		fn := nth(0, e)
		ov := alMapGetOr(masks, fn, 0)
		nv := (ov | xavAmirFnLiveIn(nth(1, e), nth(2, e), masks, nth(3, e)))
		if (nv == ov) {
			return xavAmirArgMasksPass(alTail(cfgs), masks, chg)
		} else {
			return xavAmirArgMasksPass(alTail(cfgs), alPut(masks, fn, nv), true)
		}
	}
}

// Set every function of `cfgs` to the all-GPR mask 53199 (fail closed when the fixed point is not reached).
// local
func xavAmirArgMasksTop(cfgs []any, masks XaiStrIntMap) XaiStrIntMap {
	if (cfgs == nil) {
		return masks
	} else {
		return xavAmirArgMasksTop(alTail(cfgs), alPut(masks, nth(0, alHead(cfgs)), 53199))
	}
}

// Iterate the argument masks to their least fixed point; each pass grows some mask by a bit, so 16 bits per function
// plus one bound it, and an unconverged result fails closed to 53199 for every function with callees.
// local
func xavAmirArgMasksFix(cfgs []any, masks XaiStrIntMap, steps int64) XaiStrIntMap {
	if (steps <= 0) {
		return xavAmirArgMasksTop(cfgs, masks)
	} else {
		m2, chg := xavAmirArgMasksPass(cfgs, masks, nil)
		if alTruthy(chg) {
			return xavAmirArgMasksFix(cfgs, m2, alWrap((steps - 1)))
		} else {
			return m2
		}
	}
}

// Minimum MV count over the tail callees `tcs` (an unknown callee counts as 1).
// local
func xavAmirMvMinTcs(tcs []any, mvmap XaiStrIntMap, acc int64) int64 {
	if ((tcs == nil) || (acc <= 1)) {
		return acc
	} else {
		ck := alMapGetOr(mvmap, alHead(tcs), 1)
		return xavAmirMvMinTcs(alTail(tcs), mvmap, func() any { if (ck < acc) { return ck }; return acc }())
	}
}

// One greatest-fixed-point pruning pass of `fn-mv-min` over the tail-call edges: (values mvmap chg).
// local
func xavAmirMvMinPass(edges []any, mvmap XaiStrIntMap, chg bool) (any, any) {
	if (edges == nil) {
		return mvmap, chg
	} else {
		e := alHead(edges)
		fn := alHead(e)
		ov := alMapGetOr(mvmap, fn, 1)
		nv := xavAmirMvMinTcs(alTail(e), mvmap, ov)
		if (nv == ov) {
			return xavAmirMvMinPass(alTail(edges), mvmap, chg)
		} else {
			return xavAmirMvMinPass(
				alTail(edges),
				func() any { if (nv <= 1) { return alDel(mvmap, fn) }; return alPut(mvmap, fn, nv) }(),
				true,
			)
		}
	}
}

// Iterate `fn-mv-min` pruning to convergence; an unconverged result fails closed to the empty map (every count 1).
// local
func xavAmirMvMinFix(edges []any, mvmap XaiStrIntMap, steps int64) XaiStrIntMap {
	if (steps <= 0) {
		return map[any]any{}
	} else {
		m2, chg := xavAmirMvMinPass(edges, mvmap, nil)
		if alTruthy(chg) {
			return xavAmirMvMinFix(edges, m2, alWrap((steps - 1)))
		} else {
			return m2
		}
	}
}

// Seed every function of the dump with mask 0 (the least-fixed-point bottom); callees outside the dump default to 53199.
// local
func xavAmirArgMasksSeed(fents []any, masks XaiStrIntMap) XaiStrIntMap {
	if (fents == nil) {
		return masks
	} else {
		return xavAmirArgMasksSeed(alTail(fents), alPut(masks, alStr(nth(0, alHead(fents))), 0))
	}
}

// Compute the inter-procedural summaries of a well-formed dump: (values fn-amasks fn-mv-min icache), `icache` each
// function's xav-index-fn result, reused by xav-amir-verify-fn instead of indexing the function twice.
func xavAmirComputeInterproc(fents []any) (XaiStrIntMap, XaiStrIntMap, map[any]any) {
	masks, cfgs, mvmap, edges, icache := xavAmirInterprocInit(
	fents,
	xavAmirArgMasksSeed(fents, map[any]any{}),
	nil,
	map[any]any{},
	nil,
	map[any]any{},
)
	nf := xavListLen(fents)
	return func() any { if (cfgs == nil) { return masks }; return xavAmirArgMasksFix(cfgs, masks, alWrap((2 + alWrap((16 * nf))))) }(), func() any { if (edges == nil) { return mvmap }; return xavAmirMvMinFix(edges, mvmap, alWrap((2 + alWrap((3 * nf))))) }(), icache
}

// True when transfer target `lbl` is a function of the dump that reads x9 on entry: fn-entries holds the key
// newline + `lbl` (xav-a64-env-fix; no function label starts with a newline, and a stray key could only add checks).
// local
func xavA64EnvFnP(lbl any, env XaiStrSet) bool {
	return (stringp(lbl) && alHas(env, alCat("\n", lbl)))
}

// True when `ins` may read GPR x9: as a value operand (xav-a64-gpr-val-read-mask), a memory base or index register, or
// by a direct transfer to a function of `env` that reads x9 on entry.
// local
func xavA64X9ReadP(ins []any, env XaiStrSet) bool {
	op := alHead(ins)
	return ((!((xavA64GprValReadMask(ins) & 512) == 0)) ||
		alTruthy(func() any {
			__xar_case_k := op
			switch __xar_case_k {
			case alSym("ldr-x"), alSym("ldr-w"), alSym("ldrsw-x"), alSym("ldr-h"), alSym("ldrsh-x"), alSym("ldr-b"), alSym("ldrsb-x"), alSym("ldr-d"), alSym("ldr-s"), alSym("ldr-q"), alSym("ldur-x"), alSym("ldur-w"), alSym("ldursw-x"), alSym("ldur-h"), alSym("ldursh-x"), alSym("ldur-b"), alSym("ldursb-x"), alSym("ldur-d"), alSym("ldur-s"), alSym("ldur-q"), alSym("ldar-x"), alSym("ldar-w"), alSym("ldar-h"), alSym("ldar-b"), alSym("ldaxr-x"), alSym("ldaxr-w"), alSym("ldaxr-h"), alSym("ldaxr-b"), alSym("str-x"), alSym("str-w"), alSym("str-h"), alSym("str-b"), alSym("str-d"), alSym("str-s"), alSym("str-q"), alSym("stur-x"), alSym("stur-w"), alSym("stur-h"), alSym("stur-b"), alSym("stur-d"), alSym("stur-s"), alSym("stur-q"), alSym("stlr-x"), alSym("stlr-w"), alSym("stlr-h"), alSym("stlr-b"):
				return alEqual(nth(2, ins), 9)
			case alSym("ldr-rx"), alSym("ldr-rw"), alSym("ldrsw-rx"), alSym("ldr-rh"), alSym("ldrsh-rx"), alSym("ldr-rb"), alSym("ldrsb-rx"), alSym("ldr-rd"), alSym("ldr-rs"), alSym("ldr-rq"), alSym("str-rx"), alSym("str-rw"), alSym("str-rh"), alSym("str-rb"), alSym("str-rd"), alSym("str-rs"), alSym("str-rq"):
				return (alEqual(nth(2, ins), 9) || alEqual(nth(3, ins), 9))
			case alSym("stp-pre"), alSym("stp-off"), alSym("stp-d-off"), alSym("stp-q-off"), alSym("ldp-post"), alSym("ldp-off"), alSym("ldp-d-off"), alSym("ldp-q-off"), alSym("stlxr-x"), alSym("stlxr-w"), alSym("stlxr-h"), alSym("stlxr-b"), alSym("casal-x"), alSym("casal-w"), alSym("casal-h"), alSym("casal-b"), alSym("ldaddal-x"), alSym("ldaddal-w"), alSym("ldaddal-h"), alSym("ldaddal-b"), alSym("swpal-x"), alSym("swpal-w"), alSym("swpal-h"), alSym("swpal-b"), alSym("ldsetal-x"), alSym("ldsetal-w"), alSym("ldclral-x"), alSym("ldclral-w"):
				return alEqual(nth(3, ins), 9)
			case alSym("b"), alSym("bl"):
				return xavA64EnvFnP(nth(1, ins), env)
			case alSym("bcond"), alSym("cbz"), alSym("cbnz"):
				return xavA64EnvFnP(nth(2, ins), env)
			case alSym("tbz"), alSym("tbnz"):
				return xavA64EnvFnP(nth(3, ins), env)
			default:
				return nil
			}
		}()))
}

// Frame slot (x29-relative byte offset, at least -4096) a store `ins` spills x9 into (`stur-x 9 29 off`, or x9 in an
// `stp-off` pair through x29), else -1000000: a spill the same block restores untouched (xav-a64-x9-restored-p) only
// saves x9 around a call (the compiler's slow-path allocation spills) and reads no environment.
// local
func xavA64X9SpillSlot(ins []any) int64 {
	op := alHead(ins)
	if ((alEq(op, alSym("stur-x")) || alEq(op, alSym("str-x"))) &&
		alEqual(nth(1, ins), 9) &&
		alEqual(nth(2, ins), 29) &&
		alTruthy(fixnump(nth(3, ins)))) {
		return nth(3, ins)
	} else if (alEq(op, alSym("stp-off")) &&
		alEqual(nth(3, ins), 29) &&
		alTruthy(fixnump(nth(4, ins))) &&
		(!(alEqual(nth(1, ins), nth(2, ins))))) {
		if alEqual(nth(1, ins), 9) {
			return alWrap((8 * nth(4, ins)))
		} else if alEqual(nth(2, ins), 9) {
			return alWrap((alWrap((8 * nth(4, ins))) + 8))
		} else {
			return -1000000
		}
	} else {
		return -1000000
	}
}

// Frame byte range `(lo . hi)` accessed through x29 by a 64-bit or pair load/store `ins` (`nil` for any other op):
// used by xav-a64-x9-restore-idx to verify that nothing between an x9 save and its reload aliases or reads `slot`.
// local
func xavA64X29SlotRange(ins []any) any {
	op := alHead(ins)
	if ((alEq(op, alSym("ldur-x")) ||
			alEq(op, alSym("ldr-x")) ||
			alEq(op, alSym("ldur-d")) ||
			alEq(op, alSym("ldr-d")) ||
			alEq(op, alSym("stur-x")) ||
			alEq(op, alSym("str-x")) ||
			alEq(op, alSym("stur-d")) ||
			alEq(op, alSym("str-d"))) &&
		alEqual(nth(2, ins), 29) &&
		alTruthy(fixnump(nth(3, ins)))) {
		return alCons(nth(3, ins), alWrap((nth(3, ins) + 8)))
	} else if ((alEq(op, alSym("ldp-off")) ||
			alEq(op, alSym("ldp-d-off")) ||
			alEq(op, alSym("stp-off")) ||
			alEq(op, alSym("stp-d-off"))) &&
		alEqual(nth(3, ins), 29) &&
		alTruthy(fixnump(nth(4, ins)))) {
		lo := alWrap((8 * nth(4, ins)))
		return alCons(lo, alWrap((lo + 16)))
	} else {
		return nil
	}
}

// True when `ins` is any AArch64 memory load or store instruction (other than the safe x29 64-bit/pair forms checked
// separately): rejecting all other memory ops inside an x9 save/reload window blocks partial-width loads/stores and
// pre-aliased-base reads of `slot`.
// local
func xavA64AnyMemP(ins []any) bool {
	__xar_case_k := alHead(ins)
	switch __xar_case_k {
	case alSym("ldr-x"), alSym("ldr-w"), alSym("ldrsw-x"), alSym("ldr-h"), alSym("ldrsh-x"), alSym("ldr-b"), alSym("ldrsb-x"), alSym("ldr-d"), alSym("ldr-s"), alSym("ldr-q"), alSym("ldur-x"), alSym("ldur-w"), alSym("ldursw-x"), alSym("ldur-h"), alSym("ldursh-x"), alSym("ldur-b"), alSym("ldursb-x"), alSym("ldur-d"), alSym("ldur-s"), alSym("ldur-q"), alSym("ldr-rx"), alSym("ldr-rw"), alSym("ldrsw-rx"), alSym("ldr-rh"), alSym("ldrsh-rx"), alSym("ldr-rb"), alSym("ldrsb-rx"), alSym("ldr-rd"), alSym("ldr-rs"), alSym("ldr-rq"), alSym("ldp-post"), alSym("ldp-off"), alSym("ldp-d-off"), alSym("ldp-q-off"), alSym("str-x"), alSym("str-w"), alSym("str-h"), alSym("str-b"), alSym("str-d"), alSym("str-s"), alSym("str-q"), alSym("stur-x"), alSym("stur-w"), alSym("stur-h"), alSym("stur-b"), alSym("stur-d"), alSym("stur-s"), alSym("stur-q"), alSym("str-rx"), alSym("str-rw"), alSym("str-rh"), alSym("str-rb"), alSym("str-rd"), alSym("str-rs"), alSym("str-rq"), alSym("stp-pre"), alSym("stp-off"), alSym("stp-d-off"), alSym("stp-q-off"), alSym("ldar-x"), alSym("ldar-w"), alSym("ldar-h"), alSym("ldar-b"), alSym("ldaxr-x"), alSym("ldaxr-w"), alSym("ldaxr-h"), alSym("ldaxr-b"), alSym("stlr-x"), alSym("stlr-w"), alSym("stlr-h"), alSym("stlr-b"), alSym("stlxr-x"), alSym("stlxr-w"), alSym("stlxr-h"), alSym("stlxr-b"), alSym("casal-x"), alSym("casal-w"), alSym("casal-h"), alSym("casal-b"), alSym("ldaddal-x"), alSym("ldaddal-w"), alSym("ldaddal-h"), alSym("ldaddal-b"), alSym("swpal-x"), alSym("swpal-w"), alSym("swpal-h"), alSym("swpal-b"), alSym("ldsetal-x"), alSym("ldsetal-w"), alSym("ldclral-x"), alSym("ldclral-w"):
		return true
	default:
		return nil
	}
}

// Instruction index in `imap[i..e)` of the matching reload of x9 from frame slot `slot` (x29-relative), or -1 when
// not cleanly restored: rejects any overlapping x29 load/store, any other memory op (blocking partial-width and
// aliased-x29 accesses to `slot`), any x9 read, any x29 write/alias, rt_tail_guard, or control-flow op in between.
// local
func xavA64X9RestoreIdx(imap []any, i int64, e int64, slot int64, env XaiStrSet) int64 {
	if (i >= e) {
		return -1
	} else {
		ins := alAt(imap, i)
		op := alHead(ins)
		rng := xavA64X29SlotRange(ins)
		lo := func() any { if pairp(rng) { return alHead(rng) }; return -1000000 }()
		hi := func() any { if pairp(rng) { return alTail(rng) }; return -1000000 }()
		if ((alEq(op, alSym("ldur-x")) || alEq(op, alSym("ldr-x"))) &&
			alEqual(nth(1, ins), 9) &&
			(lo == slot)) {
			return i
		} else if (alEq(op, alSym("ldp-off")) &&
			alEqual(nth(1, ins), 9) &&
			(!(alEqual(nth(2, ins), 9))) &&
			(lo == slot)) {
			return i
		} else if (alEq(op, alSym("ldp-off")) &&
			alEqual(nth(2, ins), 9) &&
			(!(alEqual(nth(1, ins), 9))) &&
			(alWrap((lo + 8)) == slot)) {
			return i
		} else if (pairp(rng) && (lo < alWrap((slot + 8))) && (hi > slot)) {
			return -1
		} else if ((!pairp(rng)) && alTruthy(xavA64AnyMemP(ins))) {
			return -1
		} else if ((!pairp(rng)) && (!((xavA64GprValReadMask(ins) & xavBit(29)) == 0))) {
			return -1
		} else if alTruthy(xavA64X9ReadP(ins, env)) {
			return -1
		} else if (alEq(op, alSym("adr-lbl")) && alEqual(nth(1, ins), 10)) {
			return -1
		} else if ((alEq(op, alSym("b")) || alEq(op, alSym("bl"))) && alEqual(nth(1, ins), "rt_tail_guard")) {
			return -1
		} else if (!((xavA64GprWriteMask(ins) & xavBit(29)) == 0)) {
			return -1
		} else if (alEq(op, alSym("lbl")) ||
			alEq(op, alSym("b")) ||
			alEq(op, alSym("br")) ||
			alEq(op, alSym("ret")) ||
			alEq(op, alSym("bcond")) ||
			alEq(op, alSym("cbz")) ||
			alEq(op, alSym("cbnz")) ||
			alEq(op, alSym("tbz")) ||
			alEq(op, alSym("tbnz"))) {
			return -1
		} else {
			return xavA64X9RestoreIdx(imap, alWrap((i + 1)), e, slot, env)
		}
	}
}

// x9 effect of the instructions `imap[i..e)` of a block: 1 when one may read the x9 the block was entered with
// (xav-a64-x9-read-p, or a rt_tail_guard transfer while x10 holds a same-block `adr-lbl` of an x9 reader, `x10e`),
// 2 when x9 is overwritten first, 0 when neither; a frame spill of x9 cleanly restored in the same block is treated
// as a pass-through (jumping past the matching reload so any subsequent read of x9 is still detected).
// local
func xavA64X9BlkEff(imap []any, i int64, e int64, env XaiStrSet, x10e bool) int64 {
	if (i >= e) {
		return 0
	} else {
		ins := alAt(imap, i)
		op := alHead(ins)
		wm := xavA64GprWriteMask(ins)
		sl := xavA64X9SpillSlot(ins)
		ri := func() any { if (sl >= -4096) { return xavA64X9RestoreIdx(imap, alWrap((i + 1)), e, sl, env) }; return -1 }()
		if (ri >= 0) {
			return xavA64X9BlkEff(imap, alWrap((ri + 1)), e, env, x10e)
		} else if (alTruthy(xavA64X9ReadP(ins, env)) ||
			(alTruthy(x10e) &&
				(alEq(op, alSym("b")) || alEq(op, alSym("bl"))) &&
				alEqual(nth(1, ins), "rt_tail_guard"))) {
			return 1
		} else if (!((wm & 512) == 0)) {
			return 2
		} else {
			return xavA64X9BlkEff(
				imap,
				alWrap((i + 1)),
				e,
				env,
				func() any {
					if (alEq(op, alSym("adr-lbl")) && alEqual(nth(1, ins), 10)) {
						return xavA64EnvFnP(nth(2, ins), env)
					} else if (!((wm & 1024) == 0)) {
						return nil
					} else {
						return x10e
					}
				}(),
			)
		}
	}
}

// CFG successors of block `b` (of `nb`, `bmap` holding `(s . e)` ranges) for the x9 liveness pre-pass: its local branch
// targets and fallthrough, the jump-table arms `jt` after a `br` (a `br` outside a verified dispatch leaves the
// function), and the address-taken blocks `addr` (catch handlers, entered by the unwinder from any throw point).
// local
func xavA64X9Succs(imap []any, bmap []any, b int64, nb int64, l2b XaiStrIntMap, addr []any, jt []any) []any {
	ins := alAt(imap, alWrap((alTail(alAt(bmap, b)) - 1)))
	op := alHead(ins)
	tl := func() any {
		__xar_case_k := op
		switch __xar_case_k {
		case alSym("b"):
			return nth(1, ins)
		case alSym("bcond"), alSym("cbz"), alSym("cbnz"):
			return nth(2, ins)
		case alSym("tbz"), alSym("tbnz"):
			return nth(3, ins)
		default:
			return nil
		}
	}()
	tb := func() any { if ((!(tl == nil)) && alHas(l2b, xavLblKey(tl))) { return []any{alGet(l2b, xavLblKey(tl))} }; return nil }()
	fall := func() any { if (alWrap((b + 1)) < nb) { return []any{alWrap((b + 1))} }; return nil }()
	return append(
		addr,
		func() any {
			__xar_case_k := op
			switch __xar_case_k {
			case alSym("b"):
				return tb
			case alSym("bcond"), alSym("cbz"), alSym("cbnz"), alSym("tbz"), alSym("tbnz"):
				return append(tb, fall)
			case alSym("br"):
				return jt
			case alSym("ret"), alSym("brk"):
				return nil
			default:
				return fall
			}
		}(),
	)
}

// Blocks of the jump-table arm labels of the function's table metadata `jtbls` (`(xjtbl_* lbl ...)` lists).
// local
func xavA64JtBlks(jtbls any, l2b XaiStrIntMap, acc []any) []any {
	if (!pairp(jtbls)) {
		return acc
	} else {
		return xavA64JtBlks(
			alTail(jtbls),
			l2b,
			func() any {
				if pairp(alHead(jtbls)) {
					return xavListFold(
						func(a []any, l any) []any {
							if alHas(l2b, xavLblKey(l)) {
								return alCons(alGet(l2b, xavLblKey(l)), a)
							} else {
								return a
							}
						},
						acc,
						alTail(alHead(jtbls)),
					)
				} else {
					return acc
				}
			}(),
		)
	}
}

// Blocks of the local labels that `adr-lbl` / `adr-lbl-add` in `imap[i..n)` take the address of.
// local
func xavA64AddrBlks(imap []any, i int64, n int64, l2b XaiStrIntMap, acc []any) []any {
	if (i >= n) {
		return acc
	} else {
		ins := alAt(imap, i)
		return xavA64AddrBlks(
			imap,
			alWrap((i + 1)),
			n,
			l2b,
			func() any {
				if ((alEq(alHead(ins), alSym("adr-lbl")) || alEq(alHead(ins), alSym("adr-lbl-add"))) &&
					alHas(l2b, xavLblKey(nth(2, ins)))) {
					return alCons(alGet(l2b, xavLblKey(nth(2, ins))), acc)
				} else {
					return acc
				}
			}(),
		)
	}
}

// One backward pass of the x9 liveness of a function: the blocks from `b` down to 0 joining `live` (a set), returning
// `(values live changed)`.
// local
func xavA64X9Pass(cfg []any, b int64, env XaiStrSet, live XaiIntSet, changed bool) (XaiIntSet, bool) {
	if (b < 0) {
		return live, changed
	} else {
		imap := nth(0, cfg)
		bmap := nth(1, cfg)
		nb := nth(2, cfg)
		l2b := nth(3, cfg)
		addr := nth(4, cfg)
		jt := nth(5, cfg)
		eff := func() any { if alHas(live, b) { return 3 }; return xavA64X9BlkEff(imap, alHead(alAt(bmap, b)), alTail(alAt(bmap, b)), env, nil) }()
		on := alOr(
			(eff == 1),
			func() any {
				return alAnd(
					(eff == 0),
					func() any {
						return xavListFold(
							func(acc bool, sb int64) bool {
								return (alTruthy(acc) || alHas(live, sb))
							},
							nil,
							xavA64X9Succs(imap, bmap, b, nb, l2b, addr, jt),
						)
					},
				)
			},
		)
		if ((!(eff == 3)) && alTruthy(on)) {
			return xavA64X9Pass(cfg, alWrap((b - 1)), env, alPut(live, b, true), true)
		} else {
			return xavA64X9Pass(cfg, alWrap((b - 1)), env, live, changed)
		}
	}
}

// True when the function of `cfg` (xav-a64-x9-cfg) may read the x9 it was entered with on some path (backward passes
// until no block changes; a pass budget `k` that runs out answers t, fail closed).
// local
func xavA64X9LiveInP(cfg []any, env XaiStrSet, live XaiIntSet, k int64) bool {
	nlive, ch := xavA64X9Pass(cfg, alWrap((nth(2, cfg) - 1)), env, live, nil)
	if alHas(nlive, 0) {
		return true
	} else if (!alTruthy(ch)) {
		return nil
	} else if (k > 0) {
		return xavA64X9LiveInP(cfg, env, nlive, alWrap((k - 1)))
	} else {
		return true
	}
}

// Liveness CFG `(imap bmap nb l2b addr jt)` of the function entry `fe`, or nil when it is malformed or fails the
// operand pre-check (xav-a64-verify-fn rejects it then).
// local
func xavA64X9Cfg(fe any) []any {
	if (!(pairp(fe) && (xavListLen(fe) >= 5) && stringp(nth(0, fe)) && pairp(nth(4, fe)))) {
		return nil
	} else {
		insts := nth(4, fe)
		imap := alApply(vec, insts)
		n := alLen(imap)
		if (!(alEqual(xavA64PrecheckLoop(imap, 0, n, nil, nth(0, fe)), ""))) {
			return nil
		} else {
			ix := xavA64IndexLoop(insts, 0, 0, 0, nil, nil, map[any]any{}, map[any]any{})
			bmap := alApply(vec, nth(0, ix))
			l2b := nth(1, ix)
			return []any{
				imap,
				bmap,
				alLen(bmap),
				l2b,
				xavA64AddrBlks(imap, 0, n, l2b, nil),
				xavA64JtBlks(
					func() any { if (xavListLen(fe) >= 6) { return nth(5, fe) }; return nil }(),
					l2b,
					nil,
				),
			}
		}
	}
}

// One round of the inter-procedural x9 summary: mark in `env` (xav-a64-env-fn-p) every function of `cfgs` (`(name . cfg)` pairs)
// that reads x9 on entry, transfers to such a function included; `(values env changed)`.
// local
func xavA64EnvRound(cfgs []any, env XaiStrSet, changed bool) (XaiStrSet, bool) {
	if (cfgs == nil) {
		return env, changed
	} else {
		nm := alHead(alHead(cfgs))
		cfg := alTail(alHead(cfgs))
		if ((cfg == nil) ||
			alTruthy(xavA64EnvFnP(nm, env)) ||
			(!(alTruthy(xavA64X9LiveInP(cfg, env, map[any]any{}, alWrap((nth(2, cfg) + 2))))))) {
			return xavA64EnvRound(alTail(cfgs), env, changed)
		} else {
			return xavA64EnvRound(alTail(cfgs), alPut(env, alCat("\n", nm), true), true)
		}
	}
}

// Function entries `entries` of dump functions `fents` marked (xav-a64-env-fn-p) for each function that reads x9 (its closure
// environment) on entry, a least fixed point over direct and tail transfers bounded by `k` rounds. A function that
// loads through or computes from its entry x9 is found in the first round; a summary that has not converged can only
// miss functions that merely forward x9 to a reader, whose own forwarding transfer then fails xav-a64-sink-err, so it
// never accepts more.
// local
func xavA64EnvFix(fents any, entries XaiStrSet, k int64) XaiStrSet {
	return xavA64EnvFixLoop(
		xavListFold(
			func(acc []any, fe any) []any {
				return alCons(alCons(alHead(fe), xavA64X9Cfg(fe)), acc)
			},
			nil,
			func() any { if pairp(fents) { return fents }; return nil }(),
		),
		entries,
		k,
	)
}

// Iterate xav-a64-env-round from `env` until no function changes or `k` rounds ran.
// local
func xavA64EnvFixLoop(cfgs []any, env XaiStrSet, k int64) XaiStrSet {
	env2, ch := xavA64EnvRound(cfgs, env, nil)
	if (alTruthy(ch) && (k > 0)) {
		return xavA64EnvFixLoop(cfgs, env2, alWrap((k - 1)))
	} else {
		return env2
	}
}

