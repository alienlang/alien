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

// Map a known fixed call arity `k` (0..5) to the SysV GPR argument mask plus `r10`, `rsp`, `rbp`, `r12`, `r13`.
func xaBeX64LvArityUseMask(k any) any {
	__xar_case_k := k
	switch __xar_case_k {
	case 0:
		return 13360
	case 1:
		return 13488
	case 2:
		return 13552
	case 3:
		return 13556
	case 4:
		return 13558
	case 5:
		return 13814
	default:
		return 14326
	}
}

// Return the exact conservative GPR use mask read by a direct call to `tgt` (using `call-arity-m` and known RT ABIs).
func xaBeX64LvCallUseMask(tgt any, callArityM any) any {
	arity := func() any { if (callArityM == nil) { return nil }; return alGet(callArityM, tgt) }()
	if (alEqual(tgt, "rt_tail_guard_chk") || alEqual(tgt, "rt_tail_guard")) {
		return 65535
	} else if (!(arity == nil)) {
		return xaBeX64LvArityUseMask(arity)
	} else if (stringp(tgt) && (alLen(tgt) >= 4) && alTruthy(stringEqAt(tgt, 0, "rt_"))) {
		if (alEqual(tgt, "rt_prim_oob") ||
			alEqual(tgt, "rt_prim_oob_val") ||
			alEqual(tgt, "rt_gc_oom") ||
			alEqual(tgt, "rt_sandbox_fuel_err") ||
			alEqual(tgt, "rt_sb_stack_err") ||
			alEqual(tgt, "rt_err_catch_depth")) {
			return 13360
		} else if alEqual(tgt, "rt_fatal_str") {
			return 13488
		} else if alTruthy(xaBeX64RtVariadicP(tgt)) {
			return 13552
		} else if (alEqual(tgt, "rt_err_type") ||
			alEqual(tgt, "rt_err_pair") ||
			alEqual(tgt, "rt_err_not_num") ||
			alEqual(tgt, "rt_err_i64_val") ||
			alEqual(tgt, "rt_err_arity") ||
			alEqual(tgt, "rt_err_i64raw_ovf") ||
			alEqual(tgt, "rt_err_not_str") ||
			alEqual(tgt, "rt_err_not_vec") ||
			alEqual(tgt, "rt_err_not_map") ||
			alEqual(tgt, "rt_err_not_slice") ||
			alEqual(tgt, "rt_err_notfn") ||
			alEqual(tgt, "rt_err_expects")) {
			return 13552
		} else {
			rk := xaBeX64RtFixedArity1(tgt)
			if (rk >= 0) {
				return xaBeX64LvArityUseMask(rk)
			} else {
				return 14326
			}
		}
	} else if (stringp(tgt) && (alLen(tgt) >= 4) && alTruthy(stringEqAt(tgt, 0, "xfn_"))) {
		return 14326
	} else {
		return 14327
	}
}

// A lane of -1 was never written. Some cold-call root checks distinguish an absent lane from an explicit zero.
func xaBeX64LvGet(liveIn any, bid any) any {
	v := alVecRef(liveIn, bid)
	if (v < 0) {
		return nil
	} else {
		return v
	}
}

// Compute the 17-bit liveness mask (bits 0..15 = GPRs, bit 16 = RFLAGS) immediately BEFORE `ins` given `live` after.
// Conservatively over-approximates reads and under-approximates defs for every x86-64 IR opcode 0..176. A call also
// reads the GC root registers rbx/r14/r15 (49160): a callee saves them into GC-scanned slots, so the nil scrub of a
// dead arena pointer before `rt_arena_exit` (xa-be-x64-emit-arena-exit) must never be deleted as a dead def.
func xaBeX64LvStep(ins any, live any, lblToBid any, liveInM any, callArityM any, retMask any) any {
	op := alHead(ins)
	__xar_case_k := op
	switch __xar_case_k {
	case 0, 51, 191, 75, 186:
		return live
	case 5, 6:
		tgt := nth(2, ins)
		tbid := alGet(lblToBid, tgt)
		tRaw := func() any { if (tbid == nil) { return nil }; return xaBeX64LvGet(liveInM, tbid) }()
		tIn := func() any {
			if (!(tbid == nil)) {
				if (tRaw == nil) {
					return 0
				} else {
					return tRaw
				}
			} else if alEqual(tgt, "rt_sb_stack_err") {
				return 13360
			} else {
				return 65535
			}
		}()
		return (live | (65536 | tIn))
	case 7, 8:
		tgt := alHead(alTail(ins))
		tbid := alGet(lblToBid, tgt)
		if (!(tbid == nil)) {
			tr := xaBeX64LvGet(liveInM, tbid)
			if (tr == nil) {
				return 0
			} else {
				return tr
			}
		} else {
			return ((retMask & 49160) | xaBeX64LvCallUseMask(tgt, callArityM))
		}
	case 21:
		return retMask
	case 60:
		return 65535
	case 9:
		tgt := alHead(alTail(ins))
		if alEqual(tgt, "rt_tail_guard_chk") {
			return 65535
		} else {
			return ((live & 61496) | (49160 | xaBeX64LvCallUseMask(tgt, callArityM)))
		}
	case 59:
		return ((live & 61496) | (63486 | alWrap(alShl(1, alHead(alTail(ins))))))
	case 1:
		return ((live & (131071 ^ alWrap(alShl(1, alHead(alTail(ins)))))) | alWrap(alShl(1, nth(2, ins))))
	case 2, 14, 38, 135, 143, 245:
		return ((live & (131071 ^ alWrap(alShl(1, alHead(alTail(ins)))))) | alWrap(alShl(1, nth(2, ins))))
	case 3, 39, 136, 144:
		return (live | (alWrap(alShl(1, alHead(alTail(ins)))) | alWrap(alShl(1, nth(3, ins)))))
	case 4, 15, 16, 70, 80, 84, 93, 132:
		return (live & (131071 ^ alWrap(alShl(1, alHead(alTail(ins))))))
	case 10, 13:
		return ((live & 65535) | alWrap(alShl(1, alHead(alTail(ins)))))
	case 11, 12, 31, 32, 33:
		db := alWrap(alShl(1, alHead(alTail(ins))))
		if alTruthy(xaPeepNopP(ins)) {
			return (live | db)
		} else {
			return ((live & 65535) | db)
		}
	case 17, 71, 79, 92:
		return (live | alWrap(alShl(1, nth(2, ins))))
	case 18:
		return (live | (16 | alWrap(alShl(1, alHead(alTail(ins))))))
	case 19:
		return ((live & (131071 ^ alWrap(alShl(1, alHead(alTail(ins)))))) | 16)
	case 20:
		return (live | 16)
	case 22, 28:
		return ((live & 65535) | (alWrap(alShl(1, alHead(alTail(ins)))) | alWrap(alShl(1, nth(2, ins)))))
	case 23, 24, 25, 26:
		return ((live & 65535) | (alWrap(alShl(1, alHead(alTail(ins)))) | alWrap(alShl(1, nth(2, ins)))))
	case 27, 163:
		d := alHead(alTail(ins))
		s := nth(2, ins)
		if (d == s) {
			return (live & (131071 ^ (65536 | alWrap(alShl(1, d)))))
		} else {
			return ((live & 65535) | (alWrap(alShl(1, d)) | alWrap(alShl(1, s))))
		}
	case 29, 30:
		return (live | (65536 | (alWrap(alShl(1, alHead(alTail(ins)))) | alWrap(alShl(1, nth(2, ins))))))
	case 34, 35, 36, 61, 62, 137, 183, 138, 207, 141:
		return (live | alWrap(alShl(1, alHead(alTail(ins)))))
	case 37:
		return (live | (alWrap(alShl(1, alHead(alTail(ins)))) | alWrap(alShl(1, nth(2, ins)))))
	case 40, 42, 44, 187, 120, 148, 246, 247:
		return ((live & (131071 ^ alWrap(alShl(1, alHead(alTail(ins)))))) | (alWrap(alShl(1, nth(2, ins))) | alWrap(alShl(1, nth(3, ins)))))
	case 41, 43, 45, 188, 190, 248:
		return (live | (alWrap(alShl(1, alHead(alTail(ins)))) | (alWrap(alShl(1, nth(2, ins))) | alWrap(alShl(1, nth(3, ins))))))
	case 196, 197, 210:
		return (live | (alWrap(alShl(1, nth(2, ins))) | alWrap(alShl(1, nth(3, ins)))))
	case 211:
		return (live | (alWrap(alShl(1, alHead(alTail(ins)))) | alWrap(alShl(1, nth(2, ins)))))
	case 52:
		return ((live & (131071 ^ 4)) | 1)
	case 54, 55:
		return (live | 194)
	case 243, 244:
		return (live | 131)
	case 56, 77, 78, 189, 139:
		return ((live & (131071 ^ alWrap(alShl(1, alHead(alTail(ins)))))) | alWrap(alShl(1, nth(2, ins))))
	case 57, 58, 67:
		return (live | (2 | alWrap(alShl(1, alHead(alTail(ins))))))
	case 63, 64:
		return ((live & (131071 ^ 5)) | (1 | alWrap(alShl(1, alHead(alTail(ins))))))
	case 65, 66, 238:
		return (live | (5 | alWrap(alShl(1, alHead(alTail(ins))))))
	case 68:
		return (live & (131071 ^ 5))
	case 69:
		return ((live & (131071 ^ (65536 | alWrap(alShl(1, alHead(alTail(ins))))))) | alWrap(alShl(1, nth(2, ins))))
	case 72, 73:
		return (live | (alWrap(alShl(1, alHead(alTail(ins)))) | alWrap(alShl(1, nth(3, ins)))))
	case 74:
		return ((live & 65535) | (1 | (alWrap(alShl(1, alHead(alTail(ins)))) | alWrap(alShl(1, nth(3, ins))))))
	case 76:
		return (live | (65536 | (alWrap(alShl(1, nth(2, ins))) | alWrap(alShl(1, nth(3, ins))))))
	case 140:
		return (live | (65536 | alWrap(alShl(1, nth(2, ins)))))
	case 142:
		return (live | alWrap(alShl(1, alHead(alTail(ins)))))
	case 145:
		return ((live & (131071 ^ alWrap(alShl(1, nth(2, ins))))) | alWrap(alShl(1, nth(3, ins))))
	case 150:
		return live
	case 91:
		return (live & 65535)
	case 81, 95, 97, 106, 111, 114, 121, 126, 127, 134, 171:
		return (live | alWrap(alShl(1, nth(2, ins))))
	case 96, 98, 107, 115, 122, 128, 151:
		return (live | alWrap(alShl(1, alHead(alTail(ins)))))
	case 82, 83, 85, 86, 87, 88, 89, 90, 94, 99, 100, 101, 102, 105, 108, 109, 110, 112, 113, 116, 117, 118, 119, 123, 124, 125, 129, 130, 131, 133, 152, 153, 154, 155, 156, 157, 158, 159, 160, 161, 162, 164, 165, 166, 167, 168, 169, 170, 172, 173, 174, 175, 176, 179, 180, 181, 184, 185, 192, 193, 194, 195, 198, 199, 200, 201, 202, 203, 204, 205, 206, 208, 209, 212, 213, 214, 215, 216, 217, 218, 219, 220, 221, 222, 223, 224, 225, 226:
		return live
	default:
		return 131071
	}
}

// Summarize reversed straight-line IR (calls read the GC roots just as in `lv-step`).
// Return packed `(use | kill << 17)`, or pair it with the unconsumed tail at the first conditional branch.
func xaBeX64LvBodyUd(revBody any, u any, k any, callArityM any) any {
	if (revBody == nil) {
		return (u | alWrap(alShl(k, 17)))
	} else {
		ins := alHead(revBody)
		op := alHead(ins)
		rem := alTail(revBody)
		__xar_case_k := op
		switch __xar_case_k {
		case 5, 6:
			return alCons((u | alWrap(alShl(k, 17))), revBody)
		case 0, 51, 191, 75, 186, 150, 82, 83, 85, 86, 87, 88, 89, 90, 94, 99, 100, 101, 102, 105, 108, 109, 110, 112, 113, 116, 117, 118, 119, 123, 124, 125, 129, 130, 131, 133, 152, 153, 154, 155, 156, 157, 158, 159, 160, 161, 162, 164, 165, 166, 167, 168, 169, 170, 172, 173, 174, 175, 176, 179, 180, 181, 184, 185, 192, 193, 194, 195, 198, 199, 200, 201, 202, 203, 204, 205, 206, 208, 209, 212, 213, 214, 215, 216, 217, 218, 219, 220, 221, 222, 223, 224, 225, 226:
			return xaBeX64LvBodyUd(rem, u, k, callArityM)
		case 9:
			tgt := alHead(alTail(ins))
			if alEqual(tgt, "rt_tail_guard_chk") {
				return xaBeX64LvBodyUd(rem, 65535, (k | 65536), callArityM)
			} else {
				return xaBeX64LvBodyUd(
					rem,
					((u & 61496) | (49160 | xaBeX64LvCallUseMask(tgt, callArityM))),
					(k | 69575),
					callArityM,
				)
			}
		case 59:
			return xaBeX64LvBodyUd(
				rem,
				((u & 61496) | (63486 | alWrap(alShl(1, alHead(alTail(ins)))))),
				(k | 69575),
				callArityM,
			)
		case 1, 2, 14, 38, 56, 77, 78, 189, 135, 139, 143, 245:
			db := alWrap(alShl(1, alHead(alTail(ins))))
			return xaBeX64LvBodyUd(
				rem,
				((u & (131071 ^ db)) | alWrap(alShl(1, nth(2, ins)))),
				(k | db),
				callArityM,
			)
		case 3, 39, 136, 144, 72, 73:
			return xaBeX64LvBodyUd(
				rem,
				(u | (alWrap(alShl(1, alHead(alTail(ins)))) | alWrap(alShl(1, nth(3, ins))))),
				k,
				callArityM,
			)
		case 4, 15, 16, 70, 80, 84, 93, 132:
			db := alWrap(alShl(1, alHead(alTail(ins))))
			return xaBeX64LvBodyUd(rem, (u & (131071 ^ db)), (k | db), callArityM)
		case 10, 13:
			return xaBeX64LvBodyUd(
				rem,
				((u & 65535) | alWrap(alShl(1, alHead(alTail(ins))))),
				(k | 65536),
				callArityM,
			)
		case 11, 12, 31, 32, 33:
			db := alWrap(alShl(1, alHead(alTail(ins))))
			if alTruthy(xaPeepNopP(ins)) {
				return xaBeX64LvBodyUd(rem, (u | db), k, callArityM)
			} else {
				return xaBeX64LvBodyUd(rem, ((u & 65535) | db), (k | 65536), callArityM)
			}
		case 17, 71, 79, 92:
			return xaBeX64LvBodyUd(rem, (u | alWrap(alShl(1, nth(2, ins)))), k, callArityM)
		case 18:
			return xaBeX64LvBodyUd(rem, (u | (16 | alWrap(alShl(1, alHead(alTail(ins)))))), k, callArityM)
		case 19:
			db := alWrap(alShl(1, alHead(alTail(ins))))
			return xaBeX64LvBodyUd(rem, ((u & (131071 ^ db)) | 16), (k | db), callArityM)
		case 20:
			return xaBeX64LvBodyUd(rem, (u | 16), k, callArityM)
		case 22, 23, 24, 25, 26, 28:
			return xaBeX64LvBodyUd(
				rem,
				((u & 65535) | (alWrap(alShl(1, alHead(alTail(ins)))) | alWrap(alShl(1, nth(2, ins))))),
				(k | 65536),
				callArityM,
			)
		case 27, 163:
			d := alHead(alTail(ins))
			s := nth(2, ins)
			if (d == s) {
				db := (65536 | alWrap(alShl(1, d)))
				return xaBeX64LvBodyUd(rem, (u & (131071 ^ db)), (k | db), callArityM)
			} else {
				return xaBeX64LvBodyUd(
					rem,
					((u & 65535) | (alWrap(alShl(1, d)) | alWrap(alShl(1, s)))),
					(k | 65536),
					callArityM,
				)
			}
		case 29, 30:
			return xaBeX64LvBodyUd(
				rem,
				(u | (65536 | (alWrap(alShl(1, alHead(alTail(ins)))) | alWrap(alShl(1, nth(2, ins)))))),
				k,
				callArityM,
			)
		case 34, 35, 36, 61, 62, 137, 183, 138, 207:
			return xaBeX64LvBodyUd(rem, (u | alWrap(alShl(1, alHead(alTail(ins))))), k, callArityM)
		case 141:
			d := alHead(alTail(ins))
			if (pairp(rem) && (alHead(alHead(rem)) == 140) && (nth(2, alHead(rem)) == d)) {
				db := alWrap(alShl(1, d))
				return xaBeX64LvBodyUd(alTail(rem), ((u & (131071 ^ db)) | 65536), (k | db), callArityM)
			} else {
				return xaBeX64LvBodyUd(rem, (u | alWrap(alShl(1, d))), k, callArityM)
			}
		case 142, 96, 98, 107, 115, 122, 128, 151:
			return xaBeX64LvBodyUd(rem, (u | alWrap(alShl(1, alHead(alTail(ins))))), k, callArityM)
		case 37:
			return xaBeX64LvBodyUd(
				rem,
				(u | (alWrap(alShl(1, alHead(alTail(ins)))) | alWrap(alShl(1, nth(2, ins))))),
				k,
				callArityM,
			)
		case 40, 42, 44, 187, 120, 148, 246, 247:
			db := alWrap(alShl(1, alHead(alTail(ins))))
			return xaBeX64LvBodyUd(
				rem,
				((u & (131071 ^ db)) | (alWrap(alShl(1, nth(2, ins))) | alWrap(alShl(1, nth(3, ins))))),
				(k | db),
				callArityM,
			)
		case 41, 43, 45, 188, 190, 248:
			return xaBeX64LvBodyUd(
				rem,
				(u | (alWrap(alShl(1, alHead(alTail(ins)))) | (alWrap(alShl(1, nth(2, ins))) | alWrap(alShl(1, nth(3, ins)))))),
				k,
				callArityM,
			)
		case 52:
			return xaBeX64LvBodyUd(rem, ((u & (131071 ^ 4)) | 1), (k | 4), callArityM)
		case 54, 55:
			return xaBeX64LvBodyUd(rem, (u | 194), k, callArityM)
		case 243, 244:
			return xaBeX64LvBodyUd(rem, (u | 131), k, callArityM)
		case 57, 58, 67:
			return xaBeX64LvBodyUd(rem, (u | (2 | alWrap(alShl(1, alHead(alTail(ins)))))), k, callArityM)
		case 63, 64:
			return xaBeX64LvBodyUd(
				rem,
				((u & (131071 ^ 5)) | (1 | alWrap(alShl(1, alHead(alTail(ins)))))),
				(k | 5),
				callArityM,
			)
		case 65, 66, 238:
			return xaBeX64LvBodyUd(rem, (u | (5 | alWrap(alShl(1, alHead(alTail(ins)))))), k, callArityM)
		case 68:
			return xaBeX64LvBodyUd(rem, (u & (131071 ^ 5)), (k | 5), callArityM)
		case 69:
			db := (65536 | alWrap(alShl(1, alHead(alTail(ins)))))
			return xaBeX64LvBodyUd(
				rem,
				((u & (131071 ^ db)) | alWrap(alShl(1, nth(2, ins)))),
				(k | db),
				callArityM,
			)
		case 74:
			return xaBeX64LvBodyUd(
				rem,
				((u & 65535) | (1 | (alWrap(alShl(1, alHead(alTail(ins)))) | alWrap(alShl(1, nth(3, ins)))))),
				(k | 65536),
				callArityM,
			)
		case 76:
			return xaBeX64LvBodyUd(
				rem,
				(u | (65536 | (alWrap(alShl(1, nth(2, ins))) | alWrap(alShl(1, nth(3, ins)))))),
				k,
				callArityM,
			)
		case 140:
			return xaBeX64LvBodyUd(rem, (u | (65536 | alWrap(alShl(1, nth(2, ins))))), k, callArityM)
		case 145:
			db := alWrap(alShl(1, nth(2, ins)))
			return xaBeX64LvBodyUd(
				rem,
				((u & (131071 ^ db)) | alWrap(alShl(1, nth(3, ins)))),
				(k | db),
				callArityM,
			)
		case 91:
			return xaBeX64LvBodyUd(rem, (u & 65535), (k | 65536), callArityM)
		case 81, 95, 97, 106, 111, 114, 121, 126, 127, 134, 171:
			return xaBeX64LvBodyUd(rem, (u | alWrap(alShl(1, nth(2, ins)))), k, callArityM)
		case 196, 197, 210:
			return xaBeX64LvBodyUd(
				rem,
				(u | (alWrap(alShl(1, nth(2, ins))) | alWrap(alShl(1, nth(3, ins))))),
				k,
				callArityM,
			)
		case 211:
			return xaBeX64LvBodyUd(
				rem,
				(u | (alWrap(alShl(1, alHead(alTail(ins)))) | alWrap(alShl(1, nth(2, ins))))),
				k,
				callArityM,
			)
		default:
			return xaBeX64LvBodyUd(rem, 131071, k, callArityM)
		}
	}
}

// Split a flat x86-64 IR list into basic blocks at labels and unconditional terminators (keeping mid-block jccs
// inside their block to keep block counts small), dropping unreferenced local labels inline (preserving `cold-first`),
// tracking per-block `has-jcc-p` and whole-function `mv-ret-p` in a single pass.
// !unique: lblMap: !map
func xaBeX64LvSplit(xs any, refM any, coldFirst any, bid any, curLbls any, curRev any, curJcc any, mvP any, blksAcc any, lblMap map[any]any) any {
	if (xs == nil) {
		bFinal := func() any { if ((curLbls == nil) && (curRev == nil)) { return blksAcc }; return alCons([]any{bid, reverse(curLbls), curRev, nil, curJcc}, blksAcc) }()
		return []any{reverse(bFinal), lblMap, mvP}
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		if (op == 0) {
			lbl := nth(1, ins)
			if ((!(refM == nil)) &&
				alTruthy(xaBeX64PeepLocalLblP(lbl)) &&
				(!(alHas(refM, lbl))) &&
				(!(alEqual(ins, coldFirst)))) {
				return xaBeX64LvSplit(alTail(xs), refM, coldFirst, bid, curLbls, curRev, curJcc, mvP, blksAcc, lblMap)
			} else if (curRev == nil) {
				return xaBeX64LvSplit(
					alTail(xs),
					refM,
					coldFirst,
					bid,
					alCons(ins, curLbls),
					nil,
					nil,
					mvP,
					blksAcc,
					alPut(lblMap, lbl, bid),
				)
			} else {
				nbid := alWrap((bid + 1))
				return xaBeX64LvSplit(
					alTail(xs),
					refM,
					coldFirst,
					nbid,
					[]any{ins},
					nil,
					nil,
					mvP,
					alCons([]any{bid, reverse(curLbls), curRev, true, curJcc}, blksAcc),
					alPut(lblMap, lbl, nbid),
				)
			}
		} else if ((op == 7) || (op == 8) || (op == 21) || (op == 60)) {
			nbid := alWrap((bid + 1))
			return xaBeX64LvSplit(
				alTail(xs),
				refM,
				coldFirst,
				nbid,
				nil,
				nil,
				nil,
				mvP,
				alCons([]any{bid, reverse(curLbls), alCons(ins, curRev), nil, curJcc}, blksAcc),
				lblMap,
			)
		} else if ((op == 5) || (op == 6)) {
			return xaBeX64LvSplit(
				alTail(xs),
				refM,
				coldFirst,
				bid,
				curLbls,
				alCons(ins, curRev),
				true,
				mvP,
				blksAcc,
				lblMap,
			)
		} else {
			mv1 := alOr(
				mvP,
				func() any {
					return (((op == 71) && ((nth(1, ins) == 216) || (nth(1, ins) == 224))) ||
						((op == 70) && (nth(2, ins) == 224)))
				},
			)
			return xaBeX64LvSplit(
				alTail(xs),
				refM,
				coldFirst,
				bid,
				curLbls,
				alCons(ins, curRev),
				curJcc,
				mv1,
				blksAcc,
				lblMap,
			)
		}
	}
}

// Pre-resolve each mid-block conditional branch and summarize the straight-line segment after it.
// The segments are consumed backwards, in the same order as the original instruction transfers.
// local
func xaBeX64LvJccSegments(revBody any, lblToBid any, callArityM any, acc any) any {
	uk := xaBeX64LvBodyUd(revBody, 0, 0, callArityM)
	if (!pairp(uk)) {
		return alCons(uk, reverse(acc))
	} else {
		rest := alTail(uk)
		tgt := nth(2, alHead(rest))
		bid := alGet(lblToBid, tgt)
		edge := func() any { if (bid == nil) { return func() any { if alEqual(tgt, "rt_sb_stack_err") { return -13361 }; return -65536 }() }; return bid }()
		return xaBeX64LvJccSegments(alTail(rest), lblToBid, callArityM, alCons(alCons(alHead(uk), edge), acc))
	}
}

// Prepare the terminal transfer and the ordered straight-line summaries of a block with internal branches.
// local
func xaBeX64LvPrepJcc(revInsts any, lblToBid any, callArityM any, retMask any) any {
	ins := alHead(revInsts)
	op := alHead(ins)
	__xar_case_k := op
	switch __xar_case_k {
	case 7, 8:
		tgt := alHead(alTail(ins))
		bid := alGet(lblToBid, tgt)
		segs := xaBeX64LvJccSegments(alTail(revInsts), lblToBid, callArityM, nil)
		if (bid == nil) {
			return []any{
				alHead(segs),
				3,
				((retMask & 49160) | xaBeX64LvCallUseMask(tgt, callArityM)),
				alTail(segs),
			}
		} else {
			return []any{alHead(segs), 2, bid, alTail(segs)}
		}
	case 21, 60:
		segs := xaBeX64LvJccSegments(alTail(revInsts), lblToBid, callArityM, nil)
		return []any{
			alHead(segs),
			3,
			func() any { if (op == 21) { return retMask }; return 65535 }(),
			alTail(segs),
		}
	default:
		segs := xaBeX64LvJccSegments(revInsts, lblToBid, callArityM, nil)
		return []any{alHead(segs), 0, 0, alTail(segs)}
	}
}

// Precompute body and terminal transfers once so the sweeps visit only blocks and conditional edges.
func xaBeX64LvPrepBlks(blksList any, lblToBid any, callArityM any, retMask any, acc any) any {
	if (blksList == nil) {
		return xaAirListToVec(reverse(acc))
	} else {
		b := alHead(blksList)
		revInsts := alVecRef(b, 2)
		ftP := alVecRef(b, 3)
		hasJcc := alVecRef(b, 4)
		if alTruthy(hasJcc) {
			summary := xaBeX64LvPrepJcc(revInsts, lblToBid, callArityM, retMask)
			uk := alHead(summary)
			return xaBeX64LvPrepBlks(
				alTail(blksList),
				lblToBid,
				callArityM,
				retMask,
				alCons([]any{
					alVecRef(b, 0),
					alVecRef(b, 1),
					revInsts,
					ftP,
					(uk & 131071),
					alShr(uk, 17),
					4,
					alTail(summary),
				}, acc),
			)
		} else {
			lastIns := func() any { if pairp(revInsts) { return alHead(revInsts) }; return nil }()
			lop := func() any { if (lastIns == nil) { return -1 }; return alHead(lastIns) }()
			if ((lop == 7) || (lop == 8)) {
				tgt := nth(1, lastIns)
				tbid := alGet(lblToBid, tgt)
				uk := xaBeX64LvBodyUd(alTail(revInsts), 0, 0, callArityM)
				if (!(tbid == nil)) {
					return xaBeX64LvPrepBlks(
						alTail(blksList),
						lblToBid,
						callArityM,
						retMask,
						alCons([]any{alVecRef(b, 0), alVecRef(b, 1), revInsts, nil, (uk & 131071), alShr(uk, 17), 2, tbid}, acc),
					)
				} else {
					return xaBeX64LvPrepBlks(
						alTail(blksList),
						lblToBid,
						callArityM,
						retMask,
						alCons([]any{
							alVecRef(b, 0),
							alVecRef(b, 1),
							revInsts,
							nil,
							(uk & 131071),
							alShr(uk, 17),
							3,
							((retMask & 49160) | xaBeX64LvCallUseMask(tgt, callArityM)),
						}, acc),
					)
				}
			} else if (lop == 21) {
				uk := xaBeX64LvBodyUd(alTail(revInsts), 0, 0, callArityM)
				return xaBeX64LvPrepBlks(
					alTail(blksList),
					lblToBid,
					callArityM,
					retMask,
					alCons([]any{alVecRef(b, 0), alVecRef(b, 1), revInsts, nil, (uk & 131071), alShr(uk, 17), 3, retMask}, acc),
				)
			} else if (lop == 60) {
				uk := xaBeX64LvBodyUd(alTail(revInsts), 0, 0, callArityM)
				return xaBeX64LvPrepBlks(
					alTail(blksList),
					lblToBid,
					callArityM,
					retMask,
					alCons([]any{alVecRef(b, 0), alVecRef(b, 1), revInsts, nil, (uk & 131071), alShr(uk, 17), 3, 65535}, acc),
				)
			} else {
				uk := xaBeX64LvBodyUd(revInsts, 0, 0, callArityM)
				return xaBeX64LvPrepBlks(
					alTail(blksList),
					lblToBid,
					callArityM,
					retMask,
					alCons([]any{alVecRef(b, 0), alVecRef(b, 1), revInsts, ftP, (uk & 131071), alShr(uk, 17), 0, 0}, acc),
				)
			}
		}
	}
}

// Apply the precomputed straight-line transfer after the terminator or the last internal edge.
// local
func xaBeX64LvBlockIn(blk any, tailIn any) any {
	return (alVecRef(blk, 4) | (tailIn & (131071 ^ alVecRef(blk, 5))))
}

// Apply each cached conditional edge, threading ownership back to the descending block sweep.
// local
// !unique: liveIn: !i64-vec
func xaBeX64LvSweepJcc(blks any, i any, nb any, liveIn []int64, iter any, chg any, segs any, live any) any {
	if (segs == nil) {
		old := alVecRef(liveIn, i)
		newIn := xaBeX64LvBlockIn(alVecRef(blks, i), live)
		if (newIn == func() any { if (old < 0) { return 0 }; return old }()) {
			return xaBeX64LvSweep(blks, alWrap((i - 1)), nb, liveIn, iter, chg)
		} else {
			return xaBeX64LvSweep(blks, alWrap((i - 1)), nb, i64VecSet(liveIn, i, newIn), iter, true)
		}
	} else {
		seg := alHead(segs)
		uk := alHead(seg)
		edge := alTail(seg)
		edgeIn := func() any { if (edge < 0) { return alWrap((-1 - edge)) }; return alVecRef(liveIn, edge) }()
		v := ((uk & 131071) | (live & (131071 ^ alShr(uk, 17))))
		return xaBeX64LvSweepJcc(
			blks,
			i,
			nb,
			liveIn,
			iter,
			chg,
			alTail(segs),
			(65536 | (v | func() any { if (edgeIn < 0) { return 0 }; return edgeIn }())),
		)
	}
}

// Sweep backwards using dense live-in masks. Keep the original update order and 24-sweep fail-closed bound.
// local
// !unique: liveIn: !i64-vec
func xaBeX64LvSweep(blks any, i any, nb any, liveIn []int64, iter any, chg any) any {
	if (i < 0) {
		if (!alTruthy(chg)) {
			return liveIn
		} else if (iter >= 23) {
			return nil
		} else {
			return xaBeX64LvSweep(blks, alWrap((nb - 1)), nb, liveIn, alWrap((iter + 1)), nil)
		}
	} else {
		blk := alVecRef(blks, i)
		tk0 := alVecRef(blk, 6)
		ta0 := alVecRef(blk, 7)
		mixedP := (tk0 == 4)
		tk := func() any { if alTruthy(mixedP) { return alHead(ta0) }; return tk0 }()
		ta := func() any { if alTruthy(mixedP) { return nth(1, ta0) }; return ta0 }()
		next := alWrap((i + 1))
		raw := func() any {
			__xar_case_k := tk
			switch __xar_case_k {
			case 0:
				if (alTruthy(alVecRef(blk, 3)) && (next < nb)) {
					return alVecRef(liveIn, next)
				} else {
					return 0
				}
			case 2:
				return alVecRef(liveIn, ta)
			default:
				return ta
			}
		}()
		tailIn := func() any { if (raw < 0) { return 0 }; return raw }()
		if alTruthy(mixedP) {
			return xaBeX64LvSweepJcc(blks, i, nb, liveIn, iter, chg, nth(2, ta0), tailIn)
		} else {
			old := alVecRef(liveIn, i)
			newIn := xaBeX64LvBlockIn(blk, tailIn)
			if (newIn == func() any { if (old < 0) { return 0 }; return old }()) {
				return xaBeX64LvSweep(blks, alWrap((i - 1)), nb, liveIn, iter, chg)
			} else {
				return xaBeX64LvSweep(blks, alWrap((i - 1)), nb, i64VecSet(liveIn, i, newIn), iter, true)
			}
		}
	}
}

// Solve from an untouched live-in table; retain unwritten lanes for the cold-call root analysis.
func xaBeX64LvSolve(blks any, nb any) any {
	return xaBeX64LvSweep(blks, alWrap((nb - 1)), nb, i64VecMake(nb, -1), 0, nil)
}

// Check whether `ins` is a pure single-GPR-defining instruction safe to delete when its destination is dead
// (respecting stack-only loads for non-faulting safety and requiring flags dead for flag-setting ops).
func xaBeX64LvDeadDefP(ins any, live any) any {
	op := alHead(ins)
	__xar_case_k := op
	switch __xar_case_k {
	case 1, 4, 14, 15, 16, 56, 70, 141, 148:
		d := nth(1, ins)
		return ((!(d == 4)) && (!(d == 5)) && ((live & alWrap(alShl(1, d))) == 0))
	case 76, 140, 145:
		d := nth(2, ins)
		return ((!(d == 4)) && (!(d == 5)) && ((live & alWrap(alShl(1, d))) == 0))
	case 2, 38, 135, 143, 245:
		d := nth(1, ins)
		return ((nth(2, ins) == 5) && (!(d == 4)) && (!(d == 5)) && ((live & alWrap(alShl(1, d))) == 0))
	case 11, 12, 23, 24, 25, 26, 27, 31, 32, 33, 34, 35, 36, 37, 61, 62, 69, 77, 137, 183, 138, 207, 163:
		d := nth(1, ins)
		return ((!(d == 4)) && (!(d == 5)) && ((live & alWrap(alShl(1, d))) == 0) && ((live & 65536) == 0))
	default:
		return nil
	}
}

// Retarget a single-def producer instruction's destination GPR from `r` to `dst`, returning the rewritten
// instruction (or `'drop` if `(1 dst dst)`), or nil when `ins` is not a retargetable producer of `r`.
func xaBeX64LvRetargetProd(ins any, r any, dst any, flagFreeOnlyP any) any {
	op := alHead(ins)
	__xar_case_k := op
	switch __xar_case_k {
	case 1:
		if (nth(1, ins) == r) {
			if (dst == nth(2, ins)) {
				return alSym("drop")
			} else {
				return []any{1, dst, nth(2, ins)}
			}
		} else {
			return nil
		}
	case 4, 15, 16, 56, 70, 80, 84, 93, 132:
		if (nth(1, ins) == r) {
			return []any{op, dst, nth(2, ins)}
		} else {
			return nil
		}
	case 2, 14, 38, 135, 143, 245:
		if (nth(1, ins) == r) {
			return []any{op, dst, nth(2, ins), nth(3, ins)}
		} else {
			return nil
		}
	case 145:
		if (nth(2, ins) == r) {
			return []any{145, nth(1, ins), dst, nth(3, ins)}
		} else {
			return nil
		}
	case 148:
		if (nth(1, ins) == r) {
			return []any{148, dst, nth(2, ins), nth(3, ins), nth(4, ins), nth(5, ins)}
		} else {
			return nil
		}
	case 40, 42, 44, 187, 120, 246, 247:
		if (nth(1, ins) == r) {
			t4 := alTail(alTail(alTail(alTail(ins))))
			if pairp(t4) {
				return []any{op, dst, nth(2, ins), nth(3, ins), alHead(t4)}
			} else {
				return []any{op, dst, nth(2, ins), nth(3, ins)}
			}
		} else {
			return nil
		}
	case 163:
		if ((!alTruthy(flagFreeOnlyP)) && (nth(1, ins) == r) && (nth(2, ins) == r)) {
			return []any{163, dst, dst}
		} else {
			return nil
		}
	case 69, 78, 189, 139:
		if ((!alTruthy(flagFreeOnlyP)) && (nth(1, ins) == r)) {
			return []any{op, dst, nth(2, ins)}
		} else {
			return nil
		}
	case 77:
		if ((!alTruthy(flagFreeOnlyP)) && (nth(1, ins) == r)) {
			return []any{77, dst, nth(2, ins), nth(3, ins)}
		} else {
			return nil
		}
	default:
		return nil
	}
}

// Retarget a 2-op read-modify-write ALU instruction on `r` to operate on `dst` (when `dst` is not its rhs).
func xaBeX64LvRetargetRmw(ins any, r any, dst any) any {
	op := alHead(ins)
	__xar_case_k := op
	switch __xar_case_k {
	case 11, 12, 31, 32, 33, 34, 35, 36:
		if (nth(1, ins) == r) {
			return []any{op, dst, nth(2, ins)}
		} else {
			return nil
		}
	case 61, 62:
		if (nth(1, ins) == r) {
			return []any{op, dst}
		} else {
			return nil
		}
	case 23, 24, 25, 26, 27, 37:
		if ((nth(1, ins) == r) && (!(nth(2, ins) == dst))) {
			return []any{op, dst, func() any { if (nth(2, ins) == r) { return dst }; return nth(2, ins) }()}
		} else {
			return nil
		}
	default:
		return nil
	}
}

// Extract the read GPR bitmask of a flag-free producer instruction (for 1-instruction commute hazard check).
func xaBeX64LvProdUseMask(ins any) any {
	__xar_case_k := alHead(ins)
	switch __xar_case_k {
	case 1, 2, 14, 38, 56, 135, 143, 245:
		return alWrap(alShl(1, nth(2, ins)))
	case 145:
		return alWrap(alShl(1, nth(3, ins)))
	case 40, 42, 44, 187, 120, 148, 246, 247:
		return (alWrap(alShl(1, nth(2, ins))) | alWrap(alShl(1, nth(3, ins))))
	default:
		return 0
	}
}

// Fold `(14 r base disp)` into a directly following memory op `ins1` whose base is `r` (when `r` is dead after `ins1`,
// even when `dst != r`), returning the folded memory op or nil.
func xaBeX64LvFoldLeaMem(r any, base any, disp any, ins1 any) any {
	op1 := alHead(ins1)
	if (((op1 == 2) || (op1 == 38) || (op1 == 135) || (op1 == 143) || (op1 == 245)) &&
		(nth(2, ins1) == r)) {
		sum := (disp + nth(3, ins1))
		if (alTruthy(xaBeX64I32Fits(sum)) && (!((base == 5) && (sum < 0)))) {
			return []any{op1, nth(1, ins1), base, sum}
		} else {
			return nil
		}
	} else if (((op1 == 3) || (op1 == 39) || (op1 == 136) || (op1 == 144)) &&
		(nth(1, ins1) == r) &&
		(!(nth(3, ins1) == r))) {
		sum := (disp + nth(2, ins1))
		if (alTruthy(xaBeX64I32Fits(sum)) && (!((base == 5) && (sum < 0)))) {
			return []any{op1, base, sum, nth(3, ins1)}
		} else {
			return nil
		}
	} else if (((op1 == 40) ||
			(op1 == 42) ||
			(op1 == 44) ||
			(op1 == 187) ||
			(op1 == 120) ||
			(op1 == 246) ||
			(op1 == 247)) &&
		(nth(2, ins1) == r) &&
		(!(nth(3, ins1) == r)) &&
		alTruthy(xaBeX64SibRegsOkP(base, nth(3, ins1)))) {
		t4 := alTail(alTail(alTail(alTail(ins1))))
		disp2 := func() any { if pairp(t4) { return alHead(t4) }; return 0 }()
		sum := (disp + disp2)
		if (alTruthy(xaBeX64I32Fits(sum)) && (!((base == 5) && (sum < 0)))) {
			if (sum == 0) {
				return []any{op1, nth(1, ins1), base, nth(3, ins1)}
			} else {
				return []any{op1, nth(1, ins1), base, nth(3, ins1), sum}
			}
		} else {
			return nil
		}
	} else if (((op1 == 41) || (op1 == 43) || (op1 == 45) || (op1 == 188) || (op1 == 248)) &&
		(nth(1, ins1) == r) &&
		(!(nth(2, ins1) == r)) &&
		(!(nth(3, ins1) == r)) &&
		alTruthy(xaBeX64SibRegsOkP(base, nth(2, ins1)))) {
		t4 := alTail(alTail(alTail(alTail(ins1))))
		disp2 := func() any { if pairp(t4) { return alHead(t4) }; return 0 }()
		sum := (disp + disp2)
		if (alTruthy(xaBeX64I32Fits(sum)) && (!((base == 5) && (sum < 0)))) {
			if (sum == 0) {
				return []any{op1, base, nth(2, ins1), nth(3, ins1)}
			} else {
				return []any{op1, base, nth(2, ins1), nth(3, ins1), sum}
			}
		} else {
			return nil
		}
	} else if ((op1 == 148) &&
		(nth(2, ins1) == r) &&
		(!(nth(3, ins1) == r)) &&
		alTruthy(xaBeX64SibRegsOkP(base, nth(3, ins1)))) {
		sum := (disp + nth(5, ins1))
		if (alTruthy(xaBeX64I32Fits(sum)) && (!((base == 5) && (sum < 0)))) {
			return []any{148, nth(1, ins1), base, nth(3, ins1), nth(4, ins1), sum}
		} else {
			return nil
		}
	} else {
		return xaBeX64LvFoldLeaIdx(r, base, disp, ins1)
	}
}

// True when the value a `lea r, ...` leaves in `r` is dead after memory op `o0` (`l0` = live after `o0`): `r` is not
// live there, or `o0` is a load or `lea-sib` overwriting `r` after forming its address from it.
func xaBeX64LvLeaDiesP(r any, o0 any, l0 any) any {
	return alOr(
		((l0 & alWrap(alShl(1, r))) == 0),
		func() any {
			return alAnd(
				pairp(o0),
				func() any {
					return func() any {
						__xar_case_k := alHead(o0)
						switch __xar_case_k {
						case 2, 38, 135, 143, 245, 40, 42, 44, 187, 120, 148, 246, 247:
							return (nth(1, o0) == r)
						default:
							return nil
						}
					}()
				},
			)
		},
	)
}

// Index scale (1, 4 or 8) of indexed load or store opcode `op`, or 0 for any other opcode.
// local
func xaBeX64LvIdxScale(op any) any {
	__xar_case_k := op
	switch __xar_case_k {
	case 40, 41, 187, 188, 246, 247, 248:
		return 1
	case 42, 43, 120:
		return 4
	case 44, 45:
		return 8
	default:
		return 0
	}
}

// Fold `(14 r base disp)` into a directly following indexed load, store or `lea-sib` `ins1` that uses `r` only as its
// index (the caller proves `r` dead after `ins1`): `[b + (base + disp) * sc + d2]` is `[b + base * sc + (d2 + disp * sc)]`
// in wrapping 64-bit address arithmetic. The new index is never rsp, rbp or r11 and the memory base is never rbp, so no
// frame-slot access shape changes. Returns the folded instruction or nil.
// local
func xaBeX64LvFoldLeaIdx(r any, base any, disp any, ins1 any) any {
	op1 := alHead(ins1)
	sc := func() any { if (op1 == 148) { return alWrap(alShl(1, nth(4, ins1))) }; return xaBeX64LvIdxScale(op1) }()
	if ((sc == 0) || (base == 4) || (base == 5) || (base == 11) || (!numberp(disp))) {
		return nil
	} else if (((op1 == 40) ||
			(op1 == 42) ||
			(op1 == 44) ||
			(op1 == 187) ||
			(op1 == 120) ||
			(op1 == 246) ||
			(op1 == 247)) &&
		(nth(3, ins1) == r) &&
		(!(nth(2, ins1) == r)) &&
		(!(nth(2, ins1) == 5)) &&
		alTruthy(xaBeX64SibRegsOkP(nth(2, ins1), base))) {
		sum := (xaIdxDisp(ins1) + (disp * sc))
		if (!alTruthy(xaBeX64I32Fits(sum))) {
			return nil
		} else if (sum == 0) {
			return []any{op1, nth(1, ins1), nth(2, ins1), base}
		} else {
			return []any{op1, nth(1, ins1), nth(2, ins1), base, sum}
		}
	} else if (((op1 == 41) || (op1 == 43) || (op1 == 45) || (op1 == 188) || (op1 == 248)) &&
		(nth(2, ins1) == r) &&
		(!(nth(1, ins1) == r)) &&
		(!(nth(3, ins1) == r)) &&
		(!(nth(1, ins1) == 5)) &&
		alTruthy(xaBeX64SibRegsOkP(nth(1, ins1), base))) {
		sum := (xaIdxDisp(ins1) + (disp * sc))
		if (!alTruthy(xaBeX64I32Fits(sum))) {
			return nil
		} else if (sum == 0) {
			return []any{op1, nth(1, ins1), base, nth(3, ins1)}
		} else {
			return []any{op1, nth(1, ins1), base, nth(3, ins1), sum}
		}
	} else if ((op1 == 148) &&
		(nth(3, ins1) == r) &&
		(!(nth(2, ins1) == r)) &&
		(!(nth(2, ins1) == 5)) &&
		alTruthy(xaBeX64SibRegsOkP(nth(2, ins1), base))) {
		sum := (nth(5, ins1) + (disp * sc))
		if alTruthy(xaBeX64I32Fits(sum)) {
			return []any{148, nth(1, ins1), nth(2, ins1), base, nth(4, ins1), sum}
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Check whether a flag-free instruction `ins` touches (reads or writes) register `r` (for `setcc+cmovcc` collapse).
func xaBeX64LvTranspTouchesP(ins any, r any) any {
	op := alHead(ins)
	__xar_case_k := op
	switch __xar_case_k {
	case 4, 15, 16:
		return (nth(1, ins) == r)
	case 1, 2, 14, 38, 135, 143, 245:
		return ((nth(1, ins) == r) || (nth(2, ins) == r))
	case 148:
		return ((nth(1, ins) == r) || (nth(2, ins) == r) || (nth(3, ins) == r))
	default:
		return true
	}
}

// Check whether `ins` is a pure flag-free GPR/load op safe to keep across `setcc+movzx+test+cmovcc` collapse.
func xaBeX64LvCmovTranspP(ins any) any {
	__xar_case_k := alHead(ins)
	switch __xar_case_k {
	case 1, 2, 4, 14, 15, 16, 38, 135, 143, 245, 148:
		return true
	default:
		return nil
	}
}

// Scan up to `rem` flag-transparent instructions after `test r, r` to find a `(76 "e"|"ne" dst src)` with flags dead.
func xaBeX64LvFindCmovPost(xs any, ls any, rem any, postAcc any) any {
	if (xs == nil) {
		return nil
	} else {
		x := alHead(xs)
		lx := alHead(ls)
		op := alHead(x)
		if ((op == 76) && (alEqual(nth(1, x), "e") || alEqual(nth(1, x), "ne")) && ((lx & 65536) == 0)) {
			return []any{reverse(postAcc), x, lx, alTail(xs), alTail(ls)}
		} else if ((rem > 0) && alTruthy(xaBeX64LvCmovTranspP(x))) {
			return xaBeX64LvFindCmovPost(alTail(xs), alTail(ls), alWrap((rem - 1)), alCons(x, postAcc))
		} else {
			return nil
		}
	}
}

// Scan up to `rem` flag-transparent instructions (not touching `r`) after `movzx-rb r` to find `(28 r r)` + `cmovcc`.
func xaBeX64LvFindCmovPre(r any, xs any, ls any, rem any, preAcc any) any {
	if (xs == nil) {
		return nil
	} else {
		x := alHead(xs)
		lx := alHead(ls)
		op := alHead(x)
		if ((op == 28) && (nth(1, x) == r) && (nth(2, x) == r) && ((lx & alWrap(alShl(1, r))) == 0)) {
			post := xaBeX64LvFindCmovPost(alTail(xs), alTail(ls), 2, nil)
			if (post == nil) {
				return nil
			} else {
				return alCons(reverse(preAcc), post)
			}
		} else if ((rem > 0) && alTruthy(xaBeX64LvCmovTranspP(x)) && (!(alTruthy(xaBeX64LvTranspTouchesP(x, r))))) {
			return xaBeX64LvFindCmovPre(r, alTail(xs), alTail(ls), alWrap((rem - 1)), alCons(x, preAcc))
		} else {
			return nil
		}
	}
}

// Prepend a reversed list of rewritten instructions onto `(out . out-lives)` recomputing exact live-after masks.
func xaBeX64LvPrependRewritten(revXs any, live any, out any, outLives any, lblToBid any, liveInM any, callArityM any, retMask any) any {
	if (revXs == nil) {
		return []any{live, out, outLives}
	} else {
		x := alHead(revXs)
		nl := xaBeX64LvStep(x, live, lblToBid, liveInM, callArityM, retMask)
		return xaBeX64LvPrependRewritten(
			alTail(revXs),
			nl,
			alCons(x, out),
			alCons(live, outLives),
			lblToBid,
			liveInM,
			callArityM,
			retMask,
		)
	}
}

// Return the bitmask of GPRs read or written by a straight-line instruction allowed inside spill-cache promotion, or -1 if disallowed.
func xaBeX64LvScRwMask(ins any, off any) any {
	op := alHead(ins)
	__xar_case_k := op
	switch __xar_case_k {
	case 1, 22, 23, 24, 25, 26, 27, 28, 37, 56, 77, 163:
		return (alWrap(alShl(1, nth(1, ins))) | alWrap(alShl(1, nth(2, ins))))
	case 4, 10, 11, 12, 13, 15, 16, 31, 32, 33, 34, 35, 36, 61, 62, 70, 141:
		return alWrap(alShl(1, nth(1, ins)))
	case 71:
		return alWrap(alShl(1, nth(2, ins)))
	case 150:
		return 0
	case 2, 38, 135, 143, 245:
		return (alWrap(alShl(1, nth(1, ins))) | alWrap(alShl(1, nth(2, ins))))
	case 14:
		if ((nth(2, ins) == 5) && (nth(3, ins) < 0)) {
			return -1
		} else {
			return (alWrap(alShl(1, nth(1, ins))) | alWrap(alShl(1, nth(2, ins))))
		}
	case 3, 39, 136, 144:
		if ((nth(1, ins) == 5) && (nth(2, ins) <= alWrap((off + 7))) && (nth(2, ins) >= alWrap((off - 7)))) {
			return -1
		} else {
			return (alWrap(alShl(1, nth(1, ins))) | alWrap(alShl(1, nth(3, ins))))
		}
	case 142:
		if ((nth(1, ins) == 5) && (nth(2, ins) <= alWrap((off + 7))) && (nth(2, ins) >= alWrap((off - 7)))) {
			return -1
		} else {
			return alWrap(alShl(1, nth(1, ins)))
		}
	case 40, 42, 44, 187, 120, 246, 247:
		return (alWrap(alShl(1, nth(1, ins))) | (alWrap(alShl(1, nth(2, ins))) | alWrap(alShl(1, nth(3, ins)))))
	case 196, 197, 210:
		return (alWrap(alShl(1, nth(2, ins))) | alWrap(alShl(1, nth(3, ins))))
	case 211:
		if ((nth(1, ins) == 5) || (nth(2, ins) == 5)) {
			return -1
		} else {
			return (alWrap(alShl(1, nth(1, ins))) | alWrap(alShl(1, nth(2, ins))))
		}
	case 148:
		if ((nth(2, ins) == 5) && (nth(5, ins) < 0)) {
			return -1
		} else {
			return (alWrap(alShl(1, nth(1, ins))) | (alWrap(alShl(1, nth(2, ins))) | alWrap(alShl(1, nth(3, ins)))))
		}
	case 41, 43, 45, 188, 190, 248:
		if (nth(1, ins) == 5) {
			return -1
		} else {
			return (alWrap(alShl(1, nth(1, ins))) | (alWrap(alShl(1, nth(2, ins))) | alWrap(alShl(1, nth(3, ins)))))
		}
	case 76:
		return (alWrap(alShl(1, nth(2, ins))) | alWrap(alShl(1, nth(3, ins))))
	case 140:
		return alWrap(alShl(1, nth(2, ins)))
	case 145:
		return (alWrap(alShl(1, nth(2, ins))) | alWrap(alShl(1, nth(3, ins))))
	default:
		return -1
	}
}

// Pick a free caller-saved GPR from `(10 0 1 2 6 7 8 9)` not set in `busy-m`, preferring `pref` when eligible.
func xaBeX64LvPickFreeSc(pref any, busyM any, cands any) any {
	if ((pref >= 0) &&
		((pref == 0) ||
			(pref == 1) ||
			(pref == 2) ||
			(pref == 6) ||
			(pref == 7) ||
			(pref == 8) ||
			(pref == 9) ||
			(pref == 10)) &&
		((busyM & alWrap(alShl(1, pref))) == 0)) {
		return pref
	} else if (cands == nil) {
		return -1
	} else if ((busyM & alWrap(alShl(1, alHead(cands)))) == 0) {
		return alHead(cands)
	} else {
		return xaBeX64LvPickFreeSc(-1, busyM, alTail(cands))
	}
}

// Scan up to `steps` straight-line instructions after `(3 5 off 11)` for a reload `(2 r_use 5 off)` where a free
// caller-saved GPR can cache `[rbp+off]` in place of `r11`, avoiding the store-to-load reload stall.
func xaBeX64LvScFind(xs any, ls any, off any, steps any, busyM any, midRev any) any {
	if ((xs == nil) || (steps <= 0)) {
		return nil
	} else {
		x := alHead(xs)
		lx := alHead(ls)
		xop := alHead(x)
		if ((xop == 2) &&
			(nth(2, x) == 5) &&
			(nth(3, x) == off) &&
			(!(nth(1, x) == 4)) &&
			(!(nth(1, x) == 5))) {
			rUse := nth(1, x)
			rf := xaBeX64LvPickFreeSc(rUse, busyM, []any{10, 0, 1, 2, 6, 7, 8, 9})
			if (rf < 0) {
				return nil
			} else {
				return []any{rf, rUse, midRev, lx, alTail(xs), alTail(ls)}
			}
		} else {
			rw := xaBeX64LvScRwMask(x, off)
			if (rw < 0) {
				return nil
			} else {
				return xaBeX64LvScFind(
					alTail(xs),
					alTail(ls),
					off,
					alWrap((steps - 1)),
					(busyM | (lx | rw)),
					alCons(x, midRev),
				)
			}
		}
	}
}

// Try Rule 5/5b/5c/6 when the next emitted instruction `o0` is a register move `(1 dst r)` with `r` dead in `l0`,
// returning `(list next-rem nlive new-out new-lives)` or nil.
func xaBeX64LvTryMovNext(ins any, op any, rem any, o0 any, l0 any, out any, outLives any, lblToBid any, liveInM any, callArityM any, retMask any) any {
	dst := nth(1, o0)
	r := nth(2, o0)
	if ((dst == r) ||
		(dst == 4) ||
		(dst == 5) ||
		(r == 4) ||
		(r == 5) ||
		(!((l0 & alWrap(alShl(1, r))) == 0))) {
		return nil
	} else {
		rw1 := xaBeX64LvRetargetProd(ins, r, dst, nil)
		if (!(rw1 == nil)) {
			if alEq(rw1, alSym("drop")) {
				return []any{rem, l0, alTail(out), alTail(outLives)}
			} else {
				nlive := xaBeX64LvStep(rw1, l0, lblToBid, liveInM, callArityM, retMask)
				return []any{rem, nlive, alCons(rw1, alTail(out)), alCons(l0, alTail(outLives))}
			}
		} else if (((op == 23) || (op == 25) || (op == 26) || (op == 27) || (op == 37)) &&
			(nth(1, ins) == r) &&
			(nth(2, ins) == dst)) {
			nins := []any{op, dst, r}
			nlive := xaBeX64LvStep(nins, l0, lblToBid, liveInM, callArityM, retMask)
			return []any{rem, nlive, alCons(nins, alTail(out)), alCons(l0, alTail(outLives))}
		} else if (((op == 11) || (op == 12)) &&
			(nth(1, ins) == r) &&
			((l0 & 65536) == 0) &&
			(!(pairp(rem) && (alHead(alHead(rem)) == 15) && (nth(1, alHead(rem)) == r))) &&
			alTruthy(func() any {
				disp := func() any { if (op == 11) { return nth(2, ins) }; return alWrap((0 - nth(2, ins))) }()
				return xaBeX64I32Fits(disp)
			}())) {
			disp := func() any { if (op == 11) { return nth(2, ins) }; return alWrap((0 - nth(2, ins))) }()
			nins := func() any { if (disp == 0) { return []any{1, dst, r} }; return []any{14, dst, r, disp} }()
			nlive := xaBeX64LvStep(nins, l0, lblToBid, liveInM, callArityM, retMask)
			return []any{rem, nlive, alCons(nins, alTail(out)), alCons(l0, alTail(outLives))}
		} else if ((op == 23) &&
			(nth(1, ins) == r) &&
			((l0 & 65536) == 0) &&
			alTruthy(func() any {
				s := nth(2, ins)
				return ((!(s == 4)) && (!(s == 5)) && ((!((r & 7) == 4)) || (!((s & 7) == 4))))
			}())) {
			s := nth(2, ins)
			swp := ((s & 7) == 4)
			nins := []any{
				148,
				dst,
				func() any { if alTruthy(swp) { return s }; return r }(),
				func() any { if alTruthy(swp) { return r }; return s }(),
				0,
				0,
			}
			nlive := xaBeX64LvStep(nins, l0, lblToBid, liveInM, callArityM, retMask)
			return []any{rem, nlive, alCons(nins, alTail(out)), alCons(l0, alTail(outLives))}
		} else if ((op == 4) || (op == 15) || (op == 16)) {
			return xaBeX64LvFoldConstSwap(ins, op, rem, o0, out, outLives, lblToBid, liveInM, callArityM, retMask)
		} else if pairp(rem) {
			aluRw := xaBeX64LvRetargetRmw(ins, r, dst)
			if (aluRw == nil) {
				return nil
			} else {
				prodRw := xaBeX64LvRetargetProd(alHead(rem), r, dst, nil)
				if (prodRw == nil) {
					return nil
				} else {
					lMid := xaBeX64LvStep(aluRw, l0, lblToBid, liveInM, callArityM, retMask)
					if alEq(prodRw, alSym("drop")) {
						return []any{alTail(rem), lMid, alCons(aluRw, alTail(out)), alCons(l0, alTail(outLives))}
					} else {
						lPre := xaBeX64LvStep(prodRw, lMid, lblToBid, liveInM, callArityM, retMask)
						return []any{
							alTail(rem),
							lPre,
							alCons(prodRw, alCons(aluRw, alTail(out))),
							alCons(lMid, alCons(l0, alTail(outLives))),
						}
					}
				}
			}
		} else {
			return nil
		}
	}
}

// Destination GPR written by a retargetable single-def producer instruction, or -1 otherwise.
// local
func xaBeX64LvProdDst(ins any) any {
	op := alHead(ins)
	__xar_case_k := op
	switch __xar_case_k {
	case 1, 2, 4, 14, 15, 16, 38, 40, 42, 44, 56, 69, 70, 77, 78, 80, 84, 93, 120, 132, 135, 139, 143, 148, 187, 189, 245, 246, 247:
		return nth(1, ins)
	case 163:
		if (nth(1, ins) == nth(2, ins)) {
			return nth(1, ins)
		} else {
			return -1
		}
	case 145:
		return nth(2, ins)
	default:
		return -1
	}
}

// Scan up to 3 independent straight-line ops past `ins` (producing `r`) for a terminal `(1 dst r)` with `r` dead,
// retargeting `ins` in place without reordering loads/stores. Returns `(list nlive new-out new-lives)` or nil.
// local
func xaBeX64LvRetargetScan(ins any, r any, xs any, ls any, touched any, steps any, midRev any, lblToBid any, liveInM any, callArityM any, retMask any) any {
	if (xs == nil) {
		return nil
	} else {
		x := alHead(xs)
		lx := alHead(ls)
		if (pairp(midRev) &&
			(alHead(x) == 1) &&
			(nth(2, x) == r) &&
			alTruthy(func() any {
				dst := nth(1, x)
				return ((!(dst == r)) &&
					(!(dst == 4)) &&
					(!(dst == 5)) &&
					((lx & alWrap(alShl(1, r))) == 0) &&
					((touched & (alWrap(alShl(1, r)) | alWrap(alShl(1, dst)))) == 0))
			}())) {
			rw := xaBeX64LvRetargetProd(ins, r, nth(1, x), nil)
			if (rw == nil) {
				return nil
			} else {
				allRev := func() any { if alEq(rw, alSym("drop")) { return midRev }; return xaAppendFast(midRev, []any{rw}) }()
				return xaBeX64LvPrependRewritten(
					allRev,
					lx,
					alTail(xs),
					alTail(ls),
					lblToBid,
					liveInM,
					callArityM,
					retMask,
				)
			}
		} else if (steps <= 0) {
			return nil
		} else {
			mw := xaBeX64LvStraightRwMask(x)
			if ((mw < 0) || (!((mw & alWrap(alShl(1, r))) == 0))) {
				return nil
			} else {
				return xaBeX64LvRetargetScan(
					ins,
					r,
					alTail(xs),
					alTail(ls),
					(touched | mw),
					alWrap((steps - 1)),
					alCons(x, midRev),
					lblToBid,
					liveInM,
					callArityM,
					retMask,
				)
			}
		}
	}
}

// Try Rule 5d/7 (1-op add/sub->lea commute past `o0`, or in-place producer retarget across 1..3 independent ops),
// returning `(list nlive new-out new-lives)` or nil.
func xaBeX64LvTryMovNext2(ins any, op any, rem any, o0 any, o1 any, l1 any, out any, outLives any, lblToBid any, liveInM any, callArityM any, retMask any) any {
	op0 := alHead(o0)
	dst := func() any { if pairp(o1) { return nth(1, o1) }; return -1 }()
	r := func() any { if pairp(o1) { return nth(2, o1) }; return -1 }()
	if (pairp(o1) &&
		(alHead(o1) == 1) &&
		(!(dst == r)) &&
		(!(dst == 4)) &&
		(!(dst == 5)) &&
		(!(r == 4)) &&
		(!(r == 5)) &&
		((l1 & alWrap(alShl(1, r))) == 0) &&
		((op == 11) || (op == 12)) &&
		(nth(1, ins) == r) &&
		(!(pairp(rem) && (alHead(alHead(rem)) == 15) && (nth(1, alHead(rem)) == r))) &&
		((l1 & 65536) == 0) &&
		((op0 == 1) || (op0 == 2) || (op0 == 4) || (op0 == 14)) &&
		(!(nth(1, o0) == r)) &&
		(!(nth(1, o0) == dst)) &&
		((op0 == 4) || (!(nth(2, o0) == r))) &&
		alTruthy(xaBeX64I32Fits(func() any { if (op == 11) { return nth(2, ins) }; return alWrap((0 - nth(2, ins))) }()))) {
		disp := func() any { if (op == 11) { return nth(2, ins) }; return alWrap((0 - nth(2, ins))) }()
		nins := func() any { if (disp == 0) { return []any{1, dst, r} }; return []any{14, dst, r, disp} }()
		lMid := xaBeX64LvStep(nins, l1, lblToBid, liveInM, callArityM, retMask)
		nlive := xaBeX64LvStep(o0, lMid, lblToBid, liveInM, callArityM, retMask)
		return []any{
			nlive,
			alCons(o0, alCons(nins, alTail(alTail(out)))),
			alCons(lMid, alCons(l1, alTail(alTail(outLives)))),
		}
	} else {
		pr := xaBeX64LvProdDst(ins)
		if ((pr < 0) || (pr == 4) || (pr == 5)) {
			return nil
		} else {
			return xaBeX64LvRetargetScan(ins, pr, out, outLives, 0, 3, nil, lblToBid, liveInM, callArityM, retMask)
		}
	}
}

// Return the 16-bit GPR read/write mask for a straight-line instruction with no implicit GPRs, or -1 otherwise.
func xaBeX64LvStraightRwMask(ins any) any {
	__xar_case_k := alHead(ins)
	switch __xar_case_k {
	case 1, 2, 14, 22, 23, 24, 25, 26, 27, 28, 37, 38, 56, 69, 77, 78, 189, 135, 139, 143, 245, 163:
		return (alWrap(alShl(1, nth(1, ins))) | alWrap(alShl(1, nth(2, ins))))
	case 4, 10, 11, 12, 13, 15, 16, 31, 32, 33, 34, 35, 36, 61, 62, 70, 80, 84, 93, 96, 98, 107, 115, 122, 128, 132, 137, 183, 138, 207, 141, 142, 151:
		return alWrap(alShl(1, nth(1, ins)))
	case 71, 79, 81, 92, 95, 97, 106, 111, 114, 121, 126, 127, 134, 140, 171:
		return alWrap(alShl(1, nth(2, ins)))
	case 3, 39, 136, 144:
		return (alWrap(alShl(1, nth(1, ins))) | alWrap(alShl(1, nth(3, ins))))
	case 40, 41, 42, 43, 44, 187, 45, 188, 190, 120, 148, 246, 247, 248:
		return (alWrap(alShl(1, nth(1, ins))) | (alWrap(alShl(1, nth(2, ins))) | alWrap(alShl(1, nth(3, ins)))))
	case 196, 197, 210:
		return (alWrap(alShl(1, nth(2, ins))) | alWrap(alShl(1, nth(3, ins))))
	case 211:
		return (alWrap(alShl(1, nth(1, ins))) | alWrap(alShl(1, nth(2, ins))))
	case 76, 145:
		return (alWrap(alShl(1, nth(2, ins))) | alWrap(alShl(1, nth(3, ins))))
	case 150:
		return 0
	default:
		return -1
	}
}

// True when `(145 w r r)` is followed within `steps` straight-line instructions not touching `r` by an equal-or-narrower
// store of `r` (not using `r` as base or index) after which `r` is dead in `ls`.
// local
func xaBeX64LvDeadSextP(w any, r any, xs any, ls any, steps any) any {
	if (xs == nil) {
		return nil
	} else {
		x := alHead(xs)
		lx := alHead(ls)
		xop := alHead(x)
		rbit := alWrap(alShl(1, r))
		if (((xop == 39) || ((xop == 144) && (w >= 16)) || ((xop == 136) && (w >= 32))) &&
			(nth(3, x) == r) &&
			(!(nth(1, x) == r))) {
			return ((lx & rbit) == 0)
		} else if (((xop == 41) || (((xop == 43) || (xop == 248)) && (w >= 32))) &&
			(nth(3, x) == r) &&
			(!(nth(1, x) == r)) &&
			(!(nth(2, x) == r))) {
			return ((lx & rbit) == 0)
		} else if (steps <= 0) {
			return nil
		} else {
			rw := xaBeX64LvStraightRwMask(x)
			if ((rw >= 0) && ((rw & rbit) == 0)) {
				return xaBeX64LvDeadSextP(w, r, alTail(xs), alTail(ls), alWrap((steps - 1)))
			} else {
				return nil
			}
		}
	}
}

// Return the GPR tested against zero by `(28 r r)` or `(10 r 0)`, or -1 otherwise.
// local
func xaBeX64LvNzTestReg(ins any) any {
	op := alHead(ins)
	if ((op == 28) && (nth(1, ins) == nth(2, ins))) {
		return nth(1, ins)
	} else if ((op == 10) && numberp(nth(2, ins)) && (nth(2, ins) == 0)) {
		return nth(1, ins)
	} else {
		return -1
	}
}

// True when `(xs, ls)` begins with `mov $imm, r11; bsf/bsr dst, src; cmove dst, r11` with `src/dst != r11` and `r11` dead after `cmove`.
// local
func xaBeX64LvCtzGuardMatchP(src any, xs any, ls any) any {
	if ((src >= 0) && (!(src == 11)) && pairp(xs) && pairp(alTail(xs)) && pairp(alTail(alTail(xs)))) {
		x0 := nth(0, xs)
		x1 := nth(1, xs)
		x2 := nth(2, xs)
		l2 := nth(2, ls)
		return alAnd(
			(alHead(x0) == 4),
			func() any {
				return alAnd(
					(nth(1, x0) == 11),
					func() any {
						return alAnd(
							((alHead(x1) == 78) || (alHead(x1) == 139)),
							func() any {
								return alAnd(
									(nth(2, x1) == src),
									func() any {
										return func() any {
											dst := nth(1, x1)
											return ((!(dst == 11)) &&
												(alHead(x2) == 76) &&
												alEqual(nth(1, x2), "e") &&
												(nth(2, x2) == dst) &&
												(nth(3, x2) == 11) &&
												((l2 & 2048) == 0))
										}()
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

// Drop redundant `mov $imm, r11; ...; cmove dst, r11` around `bsf`/`bsr` immediately after `test/cmp src, 0; je lbl`.
// local
func xaBeX64LvRwNzCtz(ins any, rem any, o0 any, o0Op any, out any, outLives any, lblToBid any, liveInM any, callArityM any, retMask any) any {
	src := xaBeX64LvNzTestReg(ins)
	if ((src >= 0) &&
		((o0Op == 5) || (o0Op == 6)) &&
		alEqual(nth(1, o0), "e") &&
		alTruthy(xaBeX64LvCtzGuardMatchP(src, alTail(out), alTail(outLives)))) {
		o2 := nth(2, out)
		l3 := nth(3, outLives)
		tailO := alTail(alTail(alTail(alTail(out))))
		tailL := alTail(alTail(alTail(alTail(outLives))))
		l0New := xaBeX64LvStep(o2, l3, lblToBid, liveInM, callArityM, retMask)
		lIns := xaBeX64LvStep(o0, l0New, lblToBid, liveInM, callArityM, retMask)
		nlive := xaBeX64LvStep(ins, lIns, lblToBid, liveInM, callArityM, retMask)
		return []any{
			rem,
			nlive,
			alCons(ins, alCons(o0, alCons(o2, tailO))),
			alCons(lIns, alCons(l0New, alCons(l3, tailL))),
		}
	} else {
		return nil
	}
}

// Finalize a rewritten block, stripping a leading `mov $imm, r11; ...; cmove dst, r11` when `nz-r` is proven non-zero on entry.
// local
func xaBeX64LvFinishBlk(nzR any, out any, outLives any) any {
	if alTruthy(xaBeX64LvCtzGuardMatchP(nzR, out, outLives)) {
		return alCons(nth(1, out), alTail(alTail(alTail(out))))
	} else {
		return out
	}
}

// Live-in mask of local jump target `lbl`, or -1 when it is not a block of this function or liveness is unsolved.
func xaBeX64LvTgtIn(lbl any, lblToBid any, liveInM any) any {
	tbid := func() any { if ((liveInM == nil) || (lblToBid == nil)) { return nil }; return alGet(lblToBid, lbl) }()
	if (tbid == nil) {
		return -1
	} else {
		v := xaBeX64LvGet(liveInM, tbid)
		if (v == nil) {
			return 0
		} else {
			return v
		}
	}
}

// True when RFLAGS (bit 65536) is dead at jump target `lbl` (local block or external non-local ABI/trap label).
// local
func xaBeX64LvTgtFlDeadP(lbl any, lblToBid any, liveInM any) any {
	tin := xaBeX64LvTgtIn(lbl, lblToBid, liveInM)
	if (tin >= 0) {
		return ((tin & 65536) == 0)
	} else {
		return (!alTruthy(xaBeX64PeepLocalLblP(lbl)))
	}
}

// True when flags consumer `o0` (jcc, setcc or cmovcc) reads only ZF or SF (`e`, `ne`, `s`, `ns`) and RFLAGS is dead
// after it on every path (`l0` = live after `o0`; a jcc needs a local or external target whose live-in lacks RFLAGS).
// local
func xaBeX64LvZsUseP(o0 any, l0 any, lblToBid any, liveInM any) any {
	return alAnd(
		((l0 & 65536) == 0),
		func() any {
			return alAnd(
				func() any {
					cc := nth(1, o0)
					return (alEqual(cc, "e") || alEqual(cc, "ne") || alEqual(cc, "s") || alEqual(cc, "ns"))
				}(),
				func() any {
					return func() any {
						__xar_case_k := alHead(o0)
						switch __xar_case_k {
						case 5, 6:
							return xaBeX64LvTgtFlDeadP(nth(2, o0), lblToBid, liveInM)
						case 76, 140:
							return true
						default:
							return nil
						}
					}()
				},
			)
		},
	)
}

// True when `p` leaves ZF and SF exactly as `test r, r` on its 64-bit result in `r` would: add, sub, and, or, xor, neg,
// or a shift by a count that is nonzero mod 64 (a zero count leaves RFLAGS untouched). Immediate forms with a zero
// operand are excluded because the assembler peepholes may delete them; `imul` leaves ZF and SF undefined.
// local
func xaBeX64LvZsSrcP(p any, r any) any {
	return alAnd(
		pairp(p),
		func() any {
			return func() any {
				__xar_case_k := alHead(p)
				switch __xar_case_k {
				case 23, 24, 25, 26, 27, 61:
					return (nth(1, p) == r)
				case 11, 12, 31, 32, 33:
					return ((nth(1, p) == r) && numberp(nth(2, p)) && (!(alEqual(nth(2, p), 0))))
				case 34, 35, 36:
					return ((nth(1, p) == r) && numberp(nth(2, p)) && (!((nth(2, p) & 63) == 0)))
				default:
					return nil
				}
			}()
		},
	)
}

// `shr t, 63` (after an optional `mov t, r`) right before `test t, t` whose jcc `o0` reads ZF only: when `t` is dead
// after the jcc on both paths, returns `(cons src rest)` (the register whose sign bit the jcc can test directly and the
// instructions before the idiom), else nil.
// local
func xaBeX64LvSignSrc(tr any, rem any, o0 any, l0 any, lblToBid any, liveInM any) any {
	p := alHead(rem)
	if (((alHead(o0) == 5) || (alHead(o0) == 6)) &&
		(alEqual(nth(1, o0), "e") || alEqual(nth(1, o0), "ne")) &&
		(alHead(p) == 35) &&
		(nth(1, p) == tr) &&
		alEqual(nth(2, p), 63) &&
		((l0 & alWrap(alShl(1, tr))) == 0) &&
		((xaBeX64LvTgtIn(nth(2, o0), lblToBid, liveInM) & alWrap(alShl(1, tr))) == 0)) {
		q := func() any { if pairp(alTail(rem)) { return nth(1, rem) }; return nil }()
		if (pairp(q) &&
			(alHead(q) == 1) &&
			(nth(1, q) == tr) &&
			(!(nth(2, q) == tr)) &&
			(!(nth(2, q) == 4)) &&
			(!(nth(2, q) == 5))) {
			return alCons(nth(2, q), alTail(alTail(rem)))
		} else {
			return alCons(tr, alTail(rem))
		}
	} else {
		return nil
	}
}

// Zero-test elision at `ins` = `test r, r` / `cmp r, 0` feeding only the ZF/SF consumer `o0`: the test vanishes when
// the instruction before it already set ZF and SF from `r`, and `mov t, r; shr t, 63; test t, t; jne/je L` with `t`
// dead becomes `test r, r; js/jns L`. Returns the rewrite continuation `(rem live out out-lives)` or nil.
// local
func xaBeX64LvRwTestElide(ins any, rem any, live any, o0 any, l0 any, out any, outLives any, lblToBid any, liveInM any, callArityM any, retMask any) any {
	r := xaBeX64LvNzTestReg(ins)
	if ((r < 0) ||
		(r == 4) ||
		(r == 5) ||
		(!pairp(rem)) ||
		(!(alTruthy(xaBeX64LvZsUseP(o0, l0, lblToBid, liveInM))))) {
		return nil
	} else {
		sg := xaBeX64LvSignSrc(r, rem, o0, l0, lblToBid, liveInM)
		if (!(sg == nil)) {
			nt := []any{28, alHead(sg), alHead(sg)}
			nj := []any{
				alHead(o0),
				func() any { if alEqual(nth(1, o0), "ne") { return "s" }; return "ns" }(),
				nth(2, o0),
			}
			lj := xaBeX64LvStep(nj, l0, lblToBid, liveInM, callArityM, retMask)
			return []any{
				alTail(sg),
				xaBeX64LvStep(nt, lj, lblToBid, liveInM, callArityM, retMask),
				alCons(nt, alCons(nj, alTail(out))),
				alCons(lj, alCons(l0, alTail(outLives))),
			}
		} else if alTruthy(xaBeX64LvZsSrcP(alHead(rem), r)) {
			return []any{rem, live, out, outLives}
		} else {
			return nil
		}
	}
}

// Zero-test rewrites at `ins` = `test r, r` / `cmp r, 0`: the guarded `bsf`/`bsr` cleanup, else zero-test elision.
// local
func xaBeX64LvRwTest(ins any, rem any, live any, o0 any, l0 any, out any, outLives any, lblToBid any, liveInM any, callArityM any, retMask any) any {
	h := xaBeX64LvRwNzCtz(
		ins,
		rem,
		o0,
		alHead(o0),
		out,
		outLives,
		lblToBid,
		liveInM,
		callArityM,
		retMask,
	)
	if (h == nil) {
		return xaBeX64LvRwTestElide(
			ins,
			rem,
			live,
			o0,
			l0,
			out,
			outLives,
			lblToBid,
			liveInM,
			callArityM,
			retMask,
		)
	} else {
		return h
	}
}

// Merge label `lbl`'s incoming non-zero register provenance (`r >= 0` or `-1` for mixed/poisoned) into `m`.
// local
func xaBeX64LvNzLblMerge(m any, lbl any, r any) any {
	cur := alGet(m, lbl)
	if (cur == nil) {
		return alPut(m, lbl, r)
	} else if (cur == r) {
		return m
	} else {
		return alPut(m, lbl, -1)
	}
}

// Scan one block's reversed instructions for `test/cmp r, 0; jne lbl` provenance, poisoning all other label uses;
// returns `nil` if an indirect `jmp-r` (op 60) is present.
// local
func xaBeX64LvNzScanRev(xs any, m any) any {
	if (xs == nil) {
		return m
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		rest := alTail(xs)
		__xar_case_k := op
		switch __xar_case_k {
		case 60:
			return nil
		case 5, 6:
			r := func() any { if (alEqual(nth(1, ins), "ne") && pairp(rest)) { return xaBeX64LvNzTestReg(alHead(rest)) }; return -1 }()
			return xaBeX64LvNzScanRev(rest, xaBeX64LvNzLblMerge(m, nth(2, ins), r))
		case 7, 8, 9, 17, 47:
			return xaBeX64LvNzScanRev(rest, alPut(m, nth(1, ins), -1))
		case 15, 16, 180:
			return xaBeX64LvNzScanRev(rest, alPut(m, nth(2, ins), -1))
		default:
			return xaBeX64LvNzScanRev(rest, m)
		}
	}
}

// Build a map from local labels to a GPR guaranteed non-zero on every incoming edge, or `nil` if indirect jumps exist.
// local
func xaBeX64LvNzLbls(blks any, i any, nb any, m any) any {
	if (i >= nb) {
		return m
	} else {
		m1 := xaBeX64LvNzScanRev(alVecRef(alVecRef(blks, i), 2), m)
		if (m1 == nil) {
			return nil
		} else {
			return xaBeX64LvNzLbls(blks, alWrap((i + 1)), nb, m1)
		}
	}
}

// Per-opcode backward liveness folds for `xa-be-x64-lv-rewrite-blk`, falling through to `xa-be-x64-lv-rw-extra`.
// local
func xaBeX64LvRwOp(ins any, op any, rem any, live any, o0 any, o0Op any, l0 any, out any, outLives any, lblToBid any, liveInM any, callArityM any, retMask any, localSlotM any) any {
	hit := func() any {
		__xar_case_k := op
		switch __xar_case_k {
		case 10, 28:
			return xaBeX64LvRwTest(ins, rem, live, o0, l0, out, outLives, lblToBid, liveInM, callArityM, retMask)
		case 140:
			return xaBeX64LvRwSetcc(ins, rem, o0, out, outLives, lblToBid, liveInM, callArityM, retMask)
		case 38, 40, 135, 42:
			r := nth(1, ins)
			if ((op == 42) &&
				(o0Op == 145) &&
				(nth(1, o0) == 32) &&
				(nth(3, o0) == r) &&
				((nth(2, o0) == r) || ((l0 & alWrap(alShl(1, r))) == 0))) {
				nd := nth(2, o0)
				nins := func() any { if pairp(alTail(alTail(alTail(alTail(ins))))) { return []any{120, nd, nth(2, ins), nth(3, ins), nth(4, ins)} }; return []any{120, nd, nth(2, ins), nth(3, ins)} }()
				return []any{
					rem,
					xaBeX64LvStep(nins, l0, lblToBid, liveInM, callArityM, retMask),
					alCons(nins, alTail(out)),
					alCons(l0, alTail(outLives)),
				}
			} else if ((o0Op == 34) &&
				(nth(1, o0) == r) &&
				(!(r == 4)) &&
				(!(r == 5)) &&
				numberp(nth(2, o0)) &&
				(nth(2, o0) >= 1) &&
				(nth(2, o0) <= 3)) {
				k := nth(2, o0)
				ch := xaBeX64LvShlCmpChain(
					r,
					k,
					alWrap((alWrap(alShl(1, k)) - 1)),
					alTail(out),
					alTail(outLives),
					lblToBid,
					liveInM,
					8,
					nil,
				)
				if (ch == nil) {
					return nil
				} else {
					res := xaBeX64LvPrependRewritten(
						xaAppendFast(nth(0, ch), []any{ins}),
						nth(1, ch),
						nth(2, ch),
						nth(3, ch),
						lblToBid,
						liveInM,
						callArityM,
						retMask,
					)
					return []any{rem, nth(0, res), nth(1, res), nth(2, res)}
				}
			} else {
				return nil
			}
		case 15:
			r := nth(1, ins)
			if (((l0 & alWrap(alShl(1, r))) == 0) &&
				(((o0Op == 2) && (nth(2, o0) == r) && (nth(3, o0) == 0)) ||
					((o0Op == 3) &&
						(nth(1, o0) == r) &&
						(nth(2, o0) == 0) &&
						(!(nth(3, o0) == r)) &&
						(!(nth(3, o0) == 11)) &&
						((l0 & 2048) == 0)))) {
				lbl := nth(2, ins)
				nins := func() any { if (o0Op == 2) { return []any{16, nth(1, o0), lbl} }; return []any{17, lbl, nth(3, o0)} }()
				nlive := xaBeX64LvStep(nins, l0, lblToBid, liveInM, callArityM, retMask)
				return []any{rem, nlive, alCons(nins, alTail(out)), alCons(l0, alTail(outLives))}
			} else {
				return nil
			}
		case 11, 12:
			d := nth(1, ins)
			dp := func() any { if (op == 11) { return nth(2, ins) }; return alWrap((0 - nth(2, ins))) }()
			if ((o0Op == 23) &&
				(nth(1, o0) == d) &&
				(!(d == 4)) &&
				(!(d == 5)) &&
				alTruthy(func() any {
					s := nth(2, o0)
					return ((!(s == d)) && (!(s == 4)) && (!(s == 5)))
				}()) &&
				((l0 & 65536) == 0) &&
				alTruthy(xaBeX64I32Fits(dp))) {
				f := []any{148, d, d, nth(2, o0), 0, dp}
				return []any{
					rem,
					xaBeX64LvStep(f, l0, lblToBid, liveInM, callArityM, retMask),
					alCons(f, alTail(out)),
					alCons(l0, alTail(outLives)),
				}
			} else {
				return nil
			}
		case 14:
			return xaBeX64LvRwLea(ins, rem, o0, o0Op, l0, out, outLives, lblToBid, liveInM, callArityM, retMask)
		case 23:
			f := xaBeX64LvFoldAddSib(nth(1, ins), nth(2, ins), o0, l0)
			if (f == nil) {
				return nil
			} else {
				return []any{
					rem,
					xaBeX64LvStep(f, l0, lblToBid, liveInM, callArityM, retMask),
					alCons(f, alTail(out)),
					alCons(l0, alTail(outLives)),
				}
			}
		case 34:
			f := xaBeX64LvFoldShlAdd(nth(1, ins), nth(2, ins), o0, l0)
			if (f == nil) {
				return nil
			} else {
				return []any{
					rem,
					xaBeX64LvStep(f, l0, lblToBid, liveInM, callArityM, retMask),
					alCons(f, alTail(out)),
					alCons(l0, alTail(outLives)),
				}
			}
		case 148:
			f := xaBeX64LvFoldLeasib(ins, o0, l0)
			if (f == nil) {
				return nil
			} else {
				return []any{
					rem,
					xaBeX64LvStep(f, l0, lblToBid, liveInM, callArityM, retMask),
					alCons(f, alTail(out)),
					alCons(l0, alTail(outLives)),
				}
			}
		case 1:
			return xaBeX64LvRwMov(ins, rem, o0, o0Op, l0, out, outLives, lblToBid, liveInM, callArityM, retMask)
		default:
			return nil
		}
	}()
	if (!(hit == nil)) {
		return hit
	} else {
		return xaBeX64LvRwExtra(
			ins,
			op,
			rem,
			o0,
			o0Op,
			l0,
			out,
			outLives,
			lblToBid,
			liveInM,
			callArityM,
			retMask,
			localSlotM,
		)
	}
}

// Rewrite one basic block backwards using exact 17-bit liveness (`out-lives` parallels `out`, holding the exact
// live-after mask of each instruction in `out`): dead-def deletion, zero-idiom `xor32`, dead-dst `and->test`,
// `setcc+movzx+test+jcc/cmovcc` collapse, zero-test elision, `lea`/`add`/`shl`/`lea-sib` SIB folding, multi-cmp
// `movzx/movl+shl+cmp` elision, spill-cache promotion, emergency-scratch elimination, and producer-to-copy retargeting.
func xaBeX64LvRewriteBlk(revInsts any, live any, out any, outLives any, lblToBid any, liveInM any, callArityM any, retMask any, safeSlotMin any, nzR any, localSlotM any) any {
	if (revInsts == nil) {
		return xaBeX64LvFinishBlk(nzR, out, outLives)
	} else {
		ins0 := alHead(revInsts)
		rem := alTail(revInsts)
		op0In := alHead(ins0)
		ins := func() any {
			if ((op0In == 4) && alEqual(nth(2, ins0), 0) && ((live & 65536) == 0)) {
				return []any{163, nth(1, ins0), nth(1, ins0)}
			} else if ((op0In == 31) &&
				alTruthy(func() any {
					r := nth(1, ins0)
					imm := nth(2, ins0)
					return alAnd(
						(!(r == 4)),
						func() any {
							return alAnd(
								(!(r == 5)),
								func() any {
									return alAnd(
										alOr(
											((imm >= 0) && (imm <= 127)),
											func() any {
												return alAnd((!(r == 0)), func() any { return xaBeX64I32Fits(imm) })
											},
										),
										func() any {
											return (((live & alWrap(alShl(1, r))) == 0) && (!((live & 65536) == 0)))
										},
									)
								},
							)
						},
					)
				}())) {
				return []any{13, nth(1, ins0), nth(2, ins0)}
			} else if ((op0In == 26) &&
				(!(nth(1, ins0) == 4)) &&
				(!(nth(1, ins0) == 5)) &&
				((live & alWrap(alShl(1, nth(1, ins0)))) == 0) &&
				(!((live & 65536) == 0))) {
				return []any{28, nth(1, ins0), nth(2, ins0)}
			} else if ((op0In == 77) &&
				((live & 65536) == 0) &&
				alTruthy(func() any {
					d := nth(1, ins0)
					s := nth(2, ins0)
					return ((!(d == 4)) &&
						(!(d == 5)) &&
						(!(s == 4)) &&
						(!(s == 5)) &&
						(!((s & 7) == 4)) &&
						(xaBeX64MulLeaSc(nth(3, ins0)) > 0))
				}())) {
				return []any{148, nth(1, ins0), nth(2, ins0), nth(2, ins0), xaBeX64MulLeaSc(nth(3, ins0)), 0}
			} else {
				return ins0
			}
		}()
		op := alHead(ins)
		if (alTruthy(xaBeX64LvDeadDefP(ins, live)) ||
			((op == 3) &&
				(!(localSlotM == nil)) &&
				(nth(1, ins) == 5) &&
				alHas(localSlotM, nth(2, ins)) &&
				alTruthy(xaBeX64LvLocalSlotDeadP(out, nth(2, ins)))) ||
			((op == 145) &&
				(nth(2, ins) == nth(3, ins)) &&
				alTruthy(func() any {
					w := nth(1, ins)
					return alAnd(
						((w == 8) || (w == 16) || (w == 32)),
						func() any {
							return xaBeX64LvDeadSextP(w, nth(2, ins), out, outLives, 8)
						},
					)
				}()))) {
			return xaBeX64LvRewriteBlk(
				rem,
				live,
				out,
				outLives,
				lblToBid,
				liveInM,
				callArityM,
				retMask,
				safeSlotMin,
				nzR,
				localSlotM,
			)
		} else if (out == nil) {
			nlive := xaBeX64LvStep(ins, live, lblToBid, liveInM, callArityM, retMask)
			return xaBeX64LvRewriteBlk(
				rem,
				nlive,
				alCons(ins, out),
				alCons(live, outLives),
				lblToBid,
				liveInM,
				callArityM,
				retMask,
				safeSlotMin,
				nzR,
				localSlotM,
			)
		} else {
			o0 := alHead(out)
			o0Op := alHead(o0)
			l0 := alHead(outLives)
			resSp := func() any {
				if ((o0Op == 3) &&
					(!(safeSlotMin == nil)) &&
					(nth(1, o0) == 5) &&
					(nth(3, o0) == 11) &&
					(nth(2, o0) < 0) &&
					(nth(2, o0) >= safeSlotMin) &&
					((l0 & 2048) == 0) &&
					(!(xaBeX64LvRetargetProd(ins, 11, 10, true) == nil))) {
					return xaBeX64LvScFind(alTail(out), alTail(outLives), nth(2, o0), 6, l0, nil)
				} else {
					return nil
				}
			}()
			if (!(resSp == nil)) {
				off := nth(2, o0)
				rf := nth(0, resSp)
				rUse := nth(1, resSp)
				midRev := nth(2, resSp)
				lLd := nth(3, resSp)
				tailO := nth(4, resSp)
				tailL := nth(5, resSp)
				insRw := xaBeX64LvRetargetProd(ins, 11, rf, true)
				o0Rw := []any{3, 5, off, rf}
				preRev := func() any { if (rf == rUse) { return midRev }; return alCons([]any{1, rUse, rf}, midRev) }()
				allRev := func() any {
					w0 := xaAppendFast(preRev, []any{o0Rw})
					if alEq(insRw, alSym("drop")) {
						return w0
					} else {
						return xaAppendFast(w0, []any{insRw})
					}
				}()
				res := xaBeX64LvPrependRewritten(allRev, lLd, tailO, tailL, lblToBid, liveInM, callArityM, retMask)
				return xaBeX64LvRewriteBlk(
					rem,
					nth(0, res),
					nth(1, res),
					nth(2, res),
					lblToBid,
					liveInM,
					callArityM,
					retMask,
					safeSlotMin,
					nzR,
					localSlotM,
				)
			} else {
				opHit := xaBeX64LvRwOp(
					ins,
					op,
					rem,
					live,
					o0,
					o0Op,
					l0,
					out,
					outLives,
					lblToBid,
					liveInM,
					callArityM,
					retMask,
					localSlotM,
				)
				if (!(opHit == nil)) {
					return xaBeX64LvRewriteBlk(
						nth(0, opHit),
						nth(1, opHit),
						nth(2, opHit),
						nth(3, opHit),
						lblToBid,
						liveInM,
						callArityM,
						retMask,
						safeSlotMin,
						nzR,
						localSlotM,
					)
				} else {
					mv1 := func() any { if (o0Op == 1) { return xaBeX64LvTryMovNext(ins, op, rem, o0, l0, out, outLives, lblToBid, liveInM, callArityM, retMask) }; return nil }()
					if (!(mv1 == nil)) {
						return xaBeX64LvRewriteBlk(
							nth(0, mv1),
							nth(1, mv1),
							nth(2, mv1),
							nth(3, mv1),
							lblToBid,
							liveInM,
							callArityM,
							retMask,
							safeSlotMin,
							nzR,
							localSlotM,
						)
					} else {
						mv2 := func() any {
							if pairp(alTail(out)) {
								return xaBeX64LvTryMovNext2(
									ins,
									op,
									rem,
									o0,
									nth(1, out),
									nth(1, outLives),
									out,
									outLives,
									lblToBid,
									liveInM,
									callArityM,
									retMask,
								)
							} else {
								return nil
							}
						}()
						if (!(mv2 == nil)) {
							return xaBeX64LvRewriteBlk(
								rem,
								nth(0, mv2),
								nth(1, mv2),
								nth(2, mv2),
								lblToBid,
								liveInM,
								callArityM,
								retMask,
								safeSlotMin,
								nzR,
								localSlotM,
							)
						} else {
							nlive := func() any { if ((op == 140) && (o0Op == 141) && (nth(1, o0) == nth(2, ins))) { return ((l0 & (131071 ^ alWrap(alShl(1, nth(2, ins))))) | 65536) }; return xaBeX64LvStep(ins, live, lblToBid, liveInM, callArityM, retMask) }()
							return xaBeX64LvRewriteBlk(
								rem,
								nlive,
								alCons(ins, out),
								alCons(live, outLives),
								lblToBid,
								liveInM,
								callArityM,
								retMask,
								safeSlotMin,
								nzR,
								localSlotM,
							)
						}
					}
				}
			}
		}
	}
}

// Setcc-after-movzx-rb peephole: when the current `setcc r` is followed by a `movzx r, r` and a test/jcc on r,
// collapse into a direct `jcc` (materializing fallthrough constant 0/1 after `jcc` when `r` is dead at target for
// macro-fusion, or propagating through a subsequent `cmov`).
func xaBeX64LvRwSetcc(ins any, rem any, o0 any, out any, outLives any, lblToBid any, liveInM any, callArityM any, retMask any) any {
	if ((alHead(o0) == 141) && (nth(1, o0) == nth(2, ins))) {
		r := nth(2, ins)
		if (pairp(alTail(out)) &&
			pairp(alTail(alTail(out))) &&
			alTruthy(func() any {
				o1 := nth(1, out)
				o2 := nth(2, out)
				l2 := nth(2, outLives)
				return alAnd(
					(((alHead(o1) == 28) && (nth(1, o1) == r) && (nth(2, o1) == r)) ||
						((alHead(o1) == 10) && (nth(1, o1) == r) && alEqual(nth(2, o1), 0))),
					func() any {
						return alAnd(
							((alHead(o2) == 5) || (alHead(o2) == 6)),
							func() any {
								return alAnd(
									(alEqual(nth(1, o2), "e") || alEqual(nth(1, o2), "ne")),
									func() any {
										return alAnd(
											alOr(alEqual(nth(1, o2), "ne"), func() any { return xaBeX64InvertibleCcP(nth(1, ins)) }),
											func() any {
												return alAnd(
													((l2 & 65536) == 0),
													func() any {
														return xaBeX64LvTgtFlDeadP(nth(2, o2), lblToBid, liveInM)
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
			}())) {
			o2 := nth(2, out)
			l1 := nth(1, outLives)
			l2 := nth(2, outLives)
			cc := nth(1, ins)
			effCc := func() any { if alEqual(nth(1, o2), "e") { return xaBeX64InvertCc(cc) }; return cc }()
			njcc := []any{alHead(o2), effCc, nth(2, o2)}
			tailO := alTail(alTail(alTail(out)))
			tailL := alTail(alTail(alTail(outLives)))
			tin := xaBeX64LvTgtIn(nth(2, o2), lblToBid, liveInM)
			if ((l1 & alWrap(alShl(1, r))) == 0) {
				nlive := xaBeX64LvStep(njcc, l2, lblToBid, liveInM, callArityM, retMask)
				return []any{rem, nlive, alCons(njcc, tailO), alCons(l2, tailL)}
			} else if ((tin >= 0) && ((tin & alWrap(alShl(1, r))) == 0) && (!(r == 4)) && (!(r == 5))) {
				fv := func() any { if alEqual(nth(1, o2), "e") { return 1 }; return 0 }()
				mi := func() any { if ((fv == 0) && ((l2 & 65536) == 0)) { return []any{163, r, r} }; return []any{4, r, fv} }()
				lm := xaBeX64LvStep(mi, l2, lblToBid, liveInM, callArityM, retMask)
				nlive := xaBeX64LvStep(njcc, lm, lblToBid, liveInM, callArityM, retMask)
				return []any{rem, nlive, alCons(njcc, alCons(mi, tailO)), alCons(lm, alCons(l2, tailL))}
			} else {
				lj := xaBeX64LvStep(njcc, l2, lblToBid, liveInM, callArityM, retMask)
				lzx := xaBeX64LvStep(o0, lj, lblToBid, liveInM, callArityM, retMask)
				nlive := ((lj & (131071 ^ alWrap(alShl(1, r)))) | 65536)
				return []any{
					rem,
					nlive,
					alCons(ins, alCons(o0, alCons(njcc, tailO))),
					alCons(lzx, alCons(lj, alCons(l2, tailL))),
				}
			}
		} else {
			ex := xaBeX64LvRwSetccExtra(ins, rem, o0, out, outLives, lblToBid, liveInM, callArityM, retMask)
			if (!(ex == nil)) {
				return ex
			} else {
				m := xaBeX64LvFindCmovPre(r, alTail(out), alTail(outLives), 2, nil)
				if (m == nil) {
					return nil
				} else {
					preTs := nth(0, m)
					postTs := nth(1, m)
					cmov := nth(2, m)
					lCmov := nth(3, m)
					tailO := nth(4, m)
					tailL := nth(5, m)
					effCc := func() any { if alEqual(nth(1, cmov), "e") { return xaBeX64InvertCc(nth(1, ins)) }; return nth(1, ins) }()
					cmovRw := []any{76, effCc, nth(2, cmov), nth(3, cmov)}
					revSeq := alCons(cmovRw, xaAppendFast(reverse(postTs), reverse(preTs)))
					res := xaBeX64LvPrependRewritten(revSeq, lCmov, tailO, tailL, lblToBid, liveInM, callArityM, retMask)
					return []any{rem, nth(0, res), nth(1, res), nth(2, res)}
				}
			}
		}
	} else {
		return nil
	}
}

// True when `o0` unconditionally overwrites `r` after reading it (so `mov r, s` can substitute `s` even if `r` is live).
// local
func xaBeX64LvMovOvwP(o0 any, o0Op any, r any) any {
	__xar_case_k := o0Op
	switch __xar_case_k {
	case 2, 14, 38, 135, 143, 245, 40, 42, 44, 120, 148, 187, 246, 247, 56, 69, 77, 189:
		return (nth(1, o0) == r)
	case 145:
		return (nth(2, o0) == r)
	default:
		return nil
	}
}

// `mov r, s` peephole: fold `and r,m; cmp r,k; jcc` into `test s,m; jcc` (for k=0 or single-bit k=m) or
// `lea r,[s-k]; test r,m; jcc`, and substitute source `s` into `o0` when `r` dies or `o0` overwrites `r`.
func xaBeX64LvRwMov(ins any, rem any, o0 any, o0Op any, l0 any, out any, outLives any, lblToBid any, liveInM any, callArityM any, retMask any) any {
	r := nth(1, ins)
	s := nth(2, ins)
	if ((!(r == s)) &&
		(!(r == 4)) &&
		(!(r == 5)) &&
		(!(s == 4)) &&
		(!(s == 5)) &&
		(o0Op == 31) &&
		(nth(1, o0) == r) &&
		numberp(nth(2, o0)) &&
		pairp(alTail(out)) &&
		pairp(alTail(alTail(out))) &&
		alTruthy(func() any {
			o1 := nth(1, out)
			o2 := nth(2, out)
			l1 := nth(1, outLives)
			l2 := nth(2, outLives)
			return alAnd(
				(alHead(o1) == 10),
				func() any {
					return alAnd(
						(nth(1, o1) == r),
						func() any {
							return alAnd(
								numberp(nth(2, o1)),
								func() any {
									return alAnd(
										((l1 & alWrap(alShl(1, r))) == 0),
										func() any {
											return alAnd(
												((alHead(o2) == 5) || (alHead(o2) == 6)),
												func() any {
													return alAnd(
														(alEqual(nth(1, o2), "e") || alEqual(nth(1, o2), "ne")),
														func() any {
															return alAnd(
																((l2 & 65536) == 0),
																func() any {
																	return xaBeX64LvTgtFlDeadP(nth(2, o2), lblToBid, liveInM)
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
		}())) {
		m := nth(2, o0)
		k := nth(2, nth(1, out))
		o2 := nth(2, out)
		l2 := nth(2, outLives)
		tailO := alTail(alTail(alTail(out)))
		tailL := alTail(alTail(alTail(outLives)))
		tok := alOr(
			((m >= 0) && (m <= 127)),
			func() any {
				return alAnd((!(s == 0)), func() any { return xaBeX64I32Fits(m) })
			},
		)
		if (alTruthy(tok) && (k == 0)) {
			nt := []any{13, s, m}
			lo2 := xaBeX64LvStep(o2, l2, lblToBid, liveInM, callArityM, retMask)
			nlive := xaBeX64LvStep(nt, lo2, lblToBid, liveInM, callArityM, retMask)
			return []any{rem, nlive, alCons(nt, alCons(o2, tailO)), alCons(lo2, alCons(l2, tailL))}
		} else if (alTruthy(tok) && (m > 0) && alEqual(k, m) && ((m & alWrap((m - 1))) == 0)) {
			nt := []any{13, s, m}
			nj := []any{alHead(o2), xaBeX64InvertCc(nth(1, o2)), nth(2, o2)}
			lo2 := xaBeX64LvStep(nj, l2, lblToBid, liveInM, callArityM, retMask)
			nlive := xaBeX64LvStep(nt, lo2, lblToBid, liveInM, callArityM, retMask)
			return []any{rem, nlive, alCons(nt, alCons(nj, tailO)), alCons(lo2, alCons(l2, tailL))}
		} else if ((m > 0) && (m <= 127) && ((m & alWrap((m + 1))) == 0) && (k > 0) && (k <= m)) {
			nlea := []any{14, r, s, alWrap((0 - k))}
			ntst := []any{13, r, m}
			lo2 := xaBeX64LvStep(o2, l2, lblToBid, liveInM, callArityM, retMask)
			ltst := xaBeX64LvStep(ntst, lo2, lblToBid, liveInM, callArityM, retMask)
			nlive := xaBeX64LvStep(nlea, ltst, lblToBid, liveInM, callArityM, retMask)
			return []any{
				rem,
				nlive,
				alCons(nlea, alCons(ntst, alCons(o2, tailO))),
				alCons(ltst, alCons(lo2, alCons(l2, tailL))),
			}
		} else {
			return nil
		}
	} else if ((!(r == s)) &&
		(!(r == 4)) &&
		(!(r == 5)) &&
		(!(s == 4)) &&
		(!(s == 5)) &&
		(((l0 & alWrap(alShl(1, r))) == 0) || alTruthy(xaBeX64LvMovOvwP(o0, o0Op, r)))) {
		nins := xaBeX64LvRwMovSubst(o0, o0Op, r, s, ((l0 & alWrap(alShl(1, r))) == 0))
		if (nins == nil) {
			return xaBeX64LvFoldMovRmwSt(r, s, rem, o0, out, outLives, lblToBid, liveInM, callArityM, retMask)
		} else {
			nlive := xaBeX64LvStep(nins, l0, lblToBid, liveInM, callArityM, retMask)
			return []any{rem, nlive, alCons(nins, alTail(out)), alCons(l0, alTail(outLives))}
		}
	} else {
		return xaBeX64LvFoldMovRmwSt(r, s, rem, o0, out, outLives, lblToBid, liveInM, callArityM, retMask)
	}
}

// Attempt to rewrite `o0` by substituting source `s` for `r` (when `r` is dead in `l0`, or `o0` overwrites `r`).
func xaBeX64LvRwMovSubst(o0 any, o0Op any, r any, s any, rDeadP any) any {
	__xar_case_k := o0Op
	switch __xar_case_k {
	case 10, 13:
		if (alTruthy(rDeadP) && (nth(1, o0) == r)) {
			return []any{o0Op, s, nth(2, o0)}
		} else {
			return nil
		}
	case 31:
		if (alTruthy(rDeadP) &&
			(nth(1, o0) == r) &&
			(((nth(2, o0) >= 0) && (nth(2, o0) <= 127)) ||
				((!(s == 0)) && alTruthy(xaBeX64I32Fits(nth(2, o0)))))) {
			return []any{13, s, nth(2, o0)}
		} else {
			return nil
		}
	case 22, 28:
		if (alTruthy(rDeadP) && ((nth(1, o0) == r) || (nth(2, o0) == r))) {
			return []any{
				o0Op,
				func() any { if (nth(1, o0) == r) { return s }; return nth(1, o0) }(),
				func() any { if (nth(2, o0) == r) { return s }; return nth(2, o0) }(),
			}
		} else {
			return nil
		}
	case 2, 14, 38, 135, 143, 245:
		if ((nth(2, o0) == r) && (alTruthy(rDeadP) || (nth(1, o0) == r))) {
			return []any{o0Op, nth(1, o0), s, nth(3, o0)}
		} else {
			return nil
		}
	case 40, 42, 44, 120, 187, 246, 247:
		b := nth(2, o0)
		ix := nth(3, o0)
		if (((b == r) || (ix == r)) && (alTruthy(rDeadP) || (nth(1, o0) == r))) {
			nb := func() any { if (b == r) { return s }; return b }()
			nix := func() any { if (ix == r) { return s }; return ix }()
			t4 := alTail(alTail(alTail(alTail(o0))))
			if pairp(t4) {
				return []any{o0Op, nth(1, o0), nb, nix, alHead(t4)}
			} else {
				return []any{o0Op, nth(1, o0), nb, nix}
			}
		} else {
			return nil
		}
	case 148:
		b := nth(2, o0)
		ix := nth(3, o0)
		if (((b == r) || (ix == r)) && (alTruthy(rDeadP) || (nth(1, o0) == r))) {
			return []any{
				148,
				nth(1, o0),
				func() any { if (b == r) { return s }; return b }(),
				func() any { if (ix == r) { return s }; return ix }(),
				nth(4, o0),
				nth(5, o0),
			}
		} else {
			return nil
		}
	case 41, 43, 45, 188, 248:
		b := nth(1, o0)
		ix := nth(2, o0)
		v := nth(3, o0)
		if (alTruthy(rDeadP) && ((b == r) || (ix == r) || (v == r))) {
			nb := func() any { if (b == r) { return s }; return b }()
			nix := func() any { if (ix == r) { return s }; return ix }()
			nv := func() any { if (v == r) { return s }; return v }()
			t4 := alTail(alTail(alTail(alTail(o0))))
			if pairp(t4) {
				return []any{o0Op, nb, nix, nv, alHead(t4)}
			} else {
				return []any{o0Op, nb, nix, nv}
			}
		} else {
			return nil
		}
	case 3, 39, 136, 144:
		if (alTruthy(rDeadP) && ((nth(1, o0) == r) || (nth(3, o0) == r))) {
			return []any{
				o0Op,
				func() any { if (nth(1, o0) == r) { return s }; return nth(1, o0) }(),
				nth(2, o0),
				func() any { if (nth(3, o0) == r) { return s }; return nth(3, o0) }(),
			}
		} else {
			return nil
		}
	case 142:
		if (alTruthy(rDeadP) && (nth(1, o0) == r)) {
			return []any{142, s, nth(2, o0), nth(3, o0)}
		} else {
			return nil
		}
	case 23, 24, 25, 26, 27, 37:
		if (alTruthy(rDeadP) && (nth(2, o0) == r) && (!(nth(1, o0) == r))) {
			return []any{o0Op, nth(1, o0), s}
		} else {
			return nil
		}
	case 56, 69, 189:
		if ((nth(2, o0) == r) && (alTruthy(rDeadP) || (nth(1, o0) == r))) {
			return []any{o0Op, nth(1, o0), s}
		} else {
			return nil
		}
	case 78, 139:
		if (alTruthy(rDeadP) && (nth(2, o0) == r) && (!(nth(1, o0) == r))) {
			return []any{o0Op, nth(1, o0), s}
		} else {
			return nil
		}
	case 77:
		if ((nth(2, o0) == r) && (alTruthy(rDeadP) || (nth(1, o0) == r))) {
			return []any{77, nth(1, o0), s, nth(3, o0)}
		} else {
			return nil
		}
	case 76:
		if (alTruthy(rDeadP) && (nth(3, o0) == r) && (!(nth(2, o0) == r))) {
			return []any{76, nth(1, o0), nth(2, o0), s}
		} else {
			return nil
		}
	case 145:
		if ((nth(3, o0) == r) && (alTruthy(rDeadP) || (nth(2, o0) == r))) {
			return []any{145, nth(1, o0), nth(2, o0), s}
		} else {
			return nil
		}
	case 17:
		if (alTruthy(rDeadP) && (nth(2, o0) == r) && (!(s == 11))) {
			return []any{17, nth(1, o0), s}
		} else {
			return nil
		}
	case 71, 79, 92:
		if (alTruthy(rDeadP) && (nth(2, o0) == r)) {
			return []any{o0Op, nth(1, o0), s}
		} else {
			return nil
		}
	case 81, 95, 97, 106, 111, 114, 121, 126, 127, 134, 171:
		if (alTruthy(rDeadP) && (nth(2, o0) == r)) {
			return []any{o0Op, nth(1, o0), s, nth(3, o0)}
		} else {
			return nil
		}
	case 96, 98, 107, 115, 122, 128, 151:
		if (alTruthy(rDeadP) && (nth(1, o0) == r)) {
			return []any{o0Op, s, nth(2, o0), nth(3, o0)}
		} else {
			return nil
		}
	default:
		return nil
	}
}

// Rewrite from the last block to the first, prepending each rewritten body once.
// Keep the accumulated suffix out of the block rewriter so its local folds cannot cross labels.
// local
func xaBeX64LvEmitBlks(blks any, i any, nb any, lblToBid any, liveInM any, callArityM any, retMask any, safeSlotMin any, nzM any, localSlotM any, acc any) any {
	if (i < 0) {
		return acc
	} else {
		blk := alVecRef(blks, i)
		next := alWrap((i + 1))
		ftRaw := func() any { if (alTruthy(alVecRef(blk, 3)) && (next < nb)) { return xaBeX64LvGet(liveInM, next) }; return nil }()
		liveOut := func() any { if (ftRaw == nil) { return 0 }; return ftRaw }()
		lbls := alVecRef(blk, 1)
		nzR := func() any {
			if ((!(nzM == nil)) &&
				(i > 0) &&
				(!(alTruthy(alVecRef(alVecRef(blks, alWrap((i - 1))), 3)))) &&
				pairp(lbls) &&
				(alTail(lbls) == nil) &&
				alTruthy(xaBeX64PeepLocalLblP(nth(1, alHead(lbls))))) {
				v := alGet(nzM, nth(1, alHead(lbls)))
				if (v == nil) {
					return -1
				} else {
					return v
				}
			} else {
				return -1
			}
		}()
		rwInsts := xaBeX64LvRewriteBlk(
			alVecRef(blk, 2),
			liveOut,
			nil,
			nil,
			lblToBid,
			liveInM,
			callArityM,
			retMask,
			safeSlotMin,
			nzR,
			localSlotM,
		)
		return xaBeX64LvEmitBlks(
			blks,
			alWrap((i - 1)),
			nb,
			lblToBid,
			liveInM,
			callArityM,
			retMask,
			safeSlotMin,
			nzM,
			localSlotM,
			xaAppendFast(lbls, xaAppendFast(rwInsts, acc)),
		)
	}
}

// Exact 17-bit (16 GPR + RFLAGS) backward liveness and dead-def/copy-retarget optimization over one function's IR,
// stripping unreferenced local labels inline (preserving `cold-first`), fast-pathing single-block leaf functions,
// seeding `mv-ret-p` so `raw-mv` and multi-return `no-tc` functions keep `rdx`/`rcx`/`r8` live at `ret`,
// and using pre-summarized O(1) block fixpoint sweeps for multi-block functions.
func xaBeX64LivenessOptR3(irList any, refM any, coldFirst any, callArityM any, safeSlotMin any, mvRetP any) any {
	if (irList == nil) {
		return irList
	} else {
		dcl := xaBeX64LvDupColdLoad(irList, refM, coldFirst)
		ir0 := alHead(dcl)
		ref0 := alTail(dcl)
		lslots := xaBeX64LvLocalSlots(ir0, safeSlotMin)
		sp := xaBeX64LvSplit(ir0, ref0, coldFirst, 0, nil, nil, nil, mvRetP, nil, map[any]any{})
		blksRaw := nth(0, sp)
		lblToBid := nth(1, sp)
		retMask := func() any { if alTruthy(nth(2, sp)) { return 61759 }; return 61497 }()
		if (blksRaw == nil) {
			return ir0
		} else if ((alTail(blksRaw) == nil) && (!(alTruthy(alAt(alHead(blksRaw), 4))))) {
			b0 := alHead(blksRaw)
			rev0 := alVecRef(b0, 2)
			lop := func() any { if pairp(rev0) { return alHead(alHead(rev0)) }; return -1 }()
			selfJmp := (((lop == 7) || (lop == 8)) && alHas(lblToBid, nth(1, alHead(rev0))))
			if (!alTruthy(selfJmp)) {
				rw0 := xaBeX64LvRewriteBlk(
					rev0,
					0,
					nil,
					nil,
					lblToBid,
					nil,
					callArityM,
					retMask,
					safeSlotMin,
					-1,
					lslots,
				)
				return xaAppendFast(alVecRef(b0, 1), rw0)
			} else {
				blks := xaBeX64LvPrepBlks(blksRaw, lblToBid, callArityM, retMask, nil)
				liveInM := xaBeX64LvSolve(blks, 1)
				if (liveInM == nil) {
					return ir0
				} else {
					return xaBeX64LvEmitBlks(
						blks,
						0,
						1,
						lblToBid,
						liveInM,
						callArityM,
						retMask,
						safeSlotMin,
						nil,
						lslots,
						nil,
					)
				}
			}
		} else {
			blks := xaBeX64LvPrepBlks(blksRaw, lblToBid, callArityM, retMask, nil)
			nb := alLen(blks)
			liveInM := xaBeX64LvSolve(blks, nb)
			if (liveInM == nil) {
				return ir0
			} else {
				nzM := func() any { if (nb > 1) { return xaBeX64LvNzLbls(blks, 0, nb, map[any]any{}) }; return nil }()
				outIr := xaBeX64LvEmitBlks(
					blks,
					alWrap((nb - 1)),
					nb,
					lblToBid,
					liveInM,
					callArityM,
					retMask,
					safeSlotMin,
					nzM,
					lslots,
					nil,
				)
				return xaBeX64LvSinkSetccCold(outIr, coldFirst, lblToBid, liveInM)
			}
		}
	}
}

// Backwards-compatible 5-argument liveness pass entry point (`mv-ret-p` inferred from TC ops only).
func xaBeX64LivenessOptR2(irList any, refM any, coldFirst any, callArityM any, safeSlotMin any) any {
	return xaBeX64LivenessOptR3(irList, refM, coldFirst, callArityM, safeSlotMin, nil)
}

// Backwards-compatible 4-argument liveness pass entry point (spill-cache promotion disabled).
func xaBeX64LivenessOptEx(irList any, refM any, coldFirst any, callArityM any) any {
	return xaBeX64LivenessOptR2(irList, refM, coldFirst, callArityM, nil)
}

// Backwards-compatible 1-argument liveness pass entry point.
func xaBeX64LivenessOpt(irList any) any {
	return xaBeX64LivenessOptEx(irList, nil, nil, nil)
}

// Copy the unchanged run up to `stop` onto the reversed edited prefix, only when an edit needs it.
// local
func xaBeX64BrFlush(xs any, stop any, acc any) any {
	if alEq(xs, stop) {
		return acc
	} else {
		return xaBeX64BrFlush(alTail(xs), stop, alCons(alHead(xs), acc))
	}
}

// Trim exposed fallthrough branches, sharing the untouched suffix. `prev` is the last emitted instruction,
// whether it lives in the pending original run or the already edited prefix.
// local
func xaBeX64BrCleanLoop(xs any, pending any, prev any, hasLj any, acc any) any {
	if (xs == nil) {
		return alCons(xaRevPrepend(acc, pending), hasLj)
	} else {
		ins := alHead(xs)
		r1 := alTail(xs)
		__xar_case_k := alHead(ins)
		switch __xar_case_k {
		case 5:
			dst := nth(2, ins)
			if alTruthy(xaBeX64PeepLeadingLblP(r1, dst)) {
				return xaBeX64BrCleanLoop(r1, r1, prev, hasLj, xaBeX64BrFlush(pending, xs, acc))
			} else if (pairp(r1) &&
				(caar(r1) == 7) &&
				alTruthy(xaBeX64PeepLocalLblP(alHead(alTail(alHead(r1))))) &&
				alTruthy(xaBeX64PeepLeadingLblP(alTail(r1), dst))) {
				dst2 := alHead(alTail(alHead(r1)))
				rest := alTail(r1)
				pre := xaBeX64BrFlush(pending, xs, acc)
				if alTruthy(xaBeX64PeepLeadingLblP(rest, dst2)) {
					return xaBeX64BrCleanLoop(rest, rest, prev, hasLj, pre)
				} else {
					j := []any{5, xaBeX64InvertCc(alHead(alTail(ins))), dst2}
					return xaBeX64BrCleanLoop(rest, rest, j, hasLj, alCons(j, pre))
				}
			} else {
				return xaBeX64BrCleanLoop(r1, pending, ins, hasLj, acc)
			}
		case 7:
			dst := alHead(alTail(ins))
			if alTruthy(xaBeX64PeepLeadingLblP(r1, dst)) {
				return xaBeX64BrCleanLoop(r1, r1, prev, hasLj, xaBeX64BrFlush(pending, xs, acc))
			} else if (pairp(prev) &&
				(alHead(prev) == 5) &&
				alTruthy(xaBeX64PeepLocalLblP(dst)) &&
				alTruthy(xaBeX64PeepLeadingLblP(r1, nth(2, prev)))) {
				j := []any{5, xaBeX64InvertCc(alHead(alTail(prev))), dst}
				pre := xaBeX64BrFlush(pending, xs, acc)
				return xaBeX64BrCleanLoop(r1, r1, j, hasLj, alCons(j, alTail(pre)))
			} else {
				return xaBeX64BrCleanLoop(
					r1,
					pending,
					ins,
					alOr(hasLj, func() any { return xaBeX64PeepLocalLblP(dst) }),
					acc,
				)
			}
		default:
			return xaBeX64BrCleanLoop(r1, pending, ins, hasLj, acc)
		}
	}
}

// Return `(cleaned-ir . has-local-jmp)` to let the caller skip stub analysis on straight-line code.
// local
func xaBeX64BrClean(ir any) any {
	return xaBeX64BrCleanLoop(ir, ir, nil, nil, nil)
}

// Scan IR to count direct branch refs to local labels, detect fallthrough/aliased labels, and mark indirect targets.
func xaBeX64StubScan(xs any, prevTermP any, refCnt any, fallM any, badM any) any {
	if (xs == nil) {
		return []any{refCnt, fallM, badM}
	} else {
		ins := alHead(xs)
		r1 := alTail(xs)
		op := alHead(ins)
		__xar_case_k := op
		switch __xar_case_k {
		case 0:
			l := nth(1, ins)
			nextLbl := (pairp(r1) && (alHead(alHead(r1)) == 0))
			fm1 := func() any { if ((!alTruthy(prevTermP)) || alTruthy(nextLbl)) { return alPut(fallM, l, true) }; return fallM }()
			return xaBeX64StubScan(r1, nil, refCnt, fm1, badM)
		case 5, 6:
			l := nth(2, ins)
			c := alGet(refCnt, l)
			return xaBeX64StubScan(
				r1,
				nil,
				alPut(refCnt, l, func() any { if (c == nil) { return 1 }; return alWrap((c + 1)) }()),
				fallM,
				badM,
			)
		case 7, 8:
			l := nth(1, ins)
			c := alGet(refCnt, l)
			return xaBeX64StubScan(
				r1,
				true,
				alPut(refCnt, l, func() any { if (c == nil) { return 1 }; return alWrap((c + 1)) }()),
				fallM,
				badM,
			)
		case 21, 60:
			return xaBeX64StubScan(r1, true, refCnt, fallM, badM)
		case 15, 16:
			return xaBeX64StubScan(r1, nil, refCnt, fallM, alPut(badM, nth(2, ins), true))
		case 17, 47:
			return xaBeX64StubScan(r1, nil, refCnt, fallM, alPut(badM, nth(1, ins), true))
		default:
			return xaBeX64StubScan(r1, nil, refCnt, fallM, badM)
		}
	}
}

// Run post-liveness micro-peepholes with optional `align32-p` and explicit `single-ret-p` ABI guarantee.
func xaBeX64PostPeepRawOpts(ir any, align32P any, singleRetP any) any {
	if (ir == nil) {
		return ir
	} else {
		ir1 := xaBeX64PpRawLoop(ir, xaBeX64PpLblTails(ir, map[any]any{}), align32P, singleRetP, nil)
		if alTruthy(singleRetP) {
			return xaBeX64PpExtPass(ir1)
		} else {
			return ir1
		}
	}
}

// Run post-liveness micro-peepholes conservatively without assuming single-register return ABI.
func xaBeX64PostPeepRaw(ir any) any {
	return xaBeX64PostPeepRawOpts(ir, nil, nil)
}

// True when no block in `blks` forwards multi-value returns via tailcall or `h.catch-ret`.
// local
func xaBeX64NoMvFwdBlksP(blks any, i any, n any) any {
	if (i >= n) {
		return true
	} else {
		tm := xaAirBlkTerm(xaAirVBlkAt(blks, i))
		top := func() any { if (tm == nil) { return "" }; return alStr(xaAirTermOp(tm)) }()
		if (alEqual(top, "tailcall") ||
			alEqual(top, "tailcall.u") ||
			alEqual(top, "tailcall.rt") ||
			alEqual(top, "tailcall.clo") ||
			alEqual(top, "h.catch-ret")) {
			return nil
		} else {
			return xaBeX64NoMvFwdBlksP(blks, alWrap((i + 1)), n)
		}
	}
}

// True when `air-fn` can only return at most 1 GPR value (in `rax`), never multi-value `rax:rdx:rcx:r8`.
// local
func xaBeX64SingleRetFnP(airFn any) any {
	return alAnd(
		(xaListLen(xaAirFnRets(airFn)) <= 1),
		func() any {
			return func() any {
				blks := xaAirFnBlocks(airFn)
				return xaBeX64NoMvFwdBlksP(blks, 0, xaAirVNblks(blks))
			}()
		},
	)
}

// Replace rbp-framed prologue/epilogue in spill-free uncounted functions (`no-tc`+`noguard`, or call/trap-free leaves)
// with compact push/pop, and strip redundant `gs:[224]` clears on verified `"sv-nomv"` functions.
func xaBeX64CompactRawFrame(ir any, airFn any, fr any, noguardP any, hasFpGetP any) any {
	ir0 := xaBeX64DedupLeaR11(xaBeX64StripSvNomv(ir, airFn))
	noTcP := xaAirVHasAttrP(xaAirFnAttrs(airFn), "no-tc")
	rawOk := alAnd(noguardP, func() any { return noTcP })
	fname := xaAirFnName(airFn)
	isRtFn := alAnd(
		stringp(fname),
		func() any {
			return alAnd((alLen(fname) >= 3), func() any { return stringEqAt(fname, 0, "rt_") })
		},
	)
	singleRetP := alAnd(noguardP, func() any { return xaBeX64SingleRetFnP(airFn) })
	ir1 := func() any {
		if alTruthy(singleRetP) {
			return xaBeX64PostPeepRawOpts(
				ir0,
				alAnd(
					noTcP,
					func() any {
						return ((!alTruthy(isRtFn)) && (!(alTruthy(xaAirVHasAttrP(xaAirFnAttrs(airFn), "opt-size")))))
					},
				),
				true,
			)
		} else {
			return ir0
		}
	}()
	res := func() any {
		if ((ir1 == nil) ||
			alTruthy(hasFpGetP) ||
			(xaBeX64FrTier2OutBytes(fr) > 0) ||
			alTruthy(xaBeX64Tier2InP(airFn)) ||
			alTruthy(xaBeX64FrCountedP(fr)) ||
			alTruthy(xaBeX64FrFramelessP(fr)) ||
			(alTruthy(isRtFn) && (!alTruthy(rawOk)))) {
			return ir1
		} else {
			sc := xaBeX64CrfScan(ir1, xaBeX64CrfLbls(ir1, map[any]any{}), nil, nil, nil, nil, 0)
			if ((sc == nil) ||
				((!alTruthy(rawOk)) && (alTruthy(nth(1, sc)) || alTruthy(nth(2, sc)) || alTruthy(nth(3, sc))))) {
				if alTruthy(rawOk) {
					return xaBeX64FramedRawOpt(xaBeX64TrimFramedCs(ir1), (!alTruthy(isRtFn)))
				} else {
					return ir1
				}
			} else {
				saves := nth(0, sc)
				hasRetCall := nth(1, sc)
				hasTrapCall := nth(2, sc)
				hasTrapJmp := nth(3, sc)
				usedCs := nth(4, sc)
				kept0 := xaBeX64CrfFilterSaves(saves, usedCs, nil)
				dem := xaBeX64CrfDemoteLoop(ir1, kept0, xaBeX64PpLblTails(ir1, map[any]any{}), nil)
				ir2 := alHead(dem)
				kept := alTail(dem)
				k := xaListLen(kept)
				evenK := ((k & 1) == 0)
				tailOpt := alAnd(
					(k == 0),
					func() any {
						return alAnd(hasRetCall, func() any { return xaBeX64CrfAllTailP(ir2, saves) })
					},
				)
				effRetCall := alAnd(hasRetCall, func() any { return (!alTruthy(tailOpt)) })
				pad8 := alAnd(effRetCall, func() any { return evenK })
				padTraps := alAnd(
					(!alTruthy(effRetCall)),
					func() any {
						return alAnd(hasTrapCall, func() any { return evenK })
					},
				)
				if (alTruthy(xaBeX64CrfHasHeapP(kept)) ||
					(alTruthy(hasTrapJmp) && ((!alTruthy(evenK)) || alTruthy(pad8)))) {
					if alTruthy(rawOk) {
						return xaBeX64FramedRawOpt(xaBeX64TrimFramedCs(ir1), (!alTruthy(isRtFn)))
					} else {
						return ir1
					}
				} else {
					return xaBeX64CrfRewrite(
						ir2,
						saves,
						xaBeX64CrfPushRev(kept, pad8, nil),
						xaBeX64CrfPopRev(kept, pad8),
						padTraps,
						tailOpt,
						nil,
						nil,
					)
				}
			}
		}
	}()
	return xaBeX64UarchPost(xaBeX64PpAddJccPass(res), fr, hasFpGetP)
}

// Classify an IR opcode for the scalar XMM passes: 0 touches no XMM register, 1 is an allowed scalar (low-lane) XMM
// op, 2 is a branch, call or return ending straight-line facts, 3 is a vector op that can observe or move bits 127:64
// of an XMM register (it disqualifies the whole function; unknown future opcodes count as vector ops).
func xaBeX64XsClass(op any) any {
	__xar_case_k := op
	switch __xar_case_k {
	case 79, 80, 86, 87, 88, 89, 90, 91, 92, 93, 94, 95, 96, 105, 114, 115, 116, 117, 118, 119, 152, 161, 162, 168, 180, 184, 185, 196, 197:
		return 1
	case 5, 6, 7, 8, 9, 21, 46, 47, 48, 49, 50, 53, 59, 60:
		return 2
	case 81, 82, 83, 84, 85, 97, 98, 99, 100, 101, 102, 106, 107, 108, 109, 110, 111, 112, 113, 121, 122, 123, 124, 125, 126, 127, 128, 129, 130, 131, 132, 133, 134, 151, 153, 154, 155, 156, 157, 158, 159, 160, 164, 165, 166, 167, 169, 170, 171, 172, 173, 174, 175, 176, 179, 181:
		return 3
	default:
		if (op >= 192) {
			return 3
		} else {
			return 0
		}
	}
}

// True when `xs` touches XMM registers only through scalar ops, so no instruction reads, stores or moves bits 127:64
// into a low lane, a GPR, memory or RFLAGS, and touches at least one: every XMM register is then a 64-bit scalar.
func xaBeX64XsScalarIrP(xs any, seen any) any {
	if (xs == nil) {
		return seen
	} else {
		__xar_case_k := xaBeX64XsClass(alHead(alHead(xs)))
		switch __xar_case_k {
		case 3:
			return nil
		case 1:
			return xaBeX64XsScalarIrP(alTail(xs), true)
		default:
			return xaBeX64XsScalarIrP(alTail(xs), seen)
		}
	}
}

// Packed scalar-view XMM effect of an allowed op: bits 0..15 = registers read, bits 16..31 = registers whose low lane
// is overwritten without being read. Read-modify-write ops (`addsd`, `cvtsd2ss`, `addss`, `vfmadd`) only read.
func xaBeX64XsUd(ins any) any {
	__xar_case_k := alHead(ins)
	switch __xar_case_k {
	case 79, 92, 95, 114, 180, 196, 197:
		return alWrap(alShl(1, alWrap((16 + nth(1, ins)))))
	case 80, 93:
		return alWrap(alShl(1, nth(2, ins)))
	case 96, 115:
		return alWrap(alShl(1, nth(3, ins)))
	case 90, 94, 116, 152:
		return (alWrap(alShl(1, alWrap((16 + nth(1, ins))))) | alWrap(alShl(1, nth(2, ins))))
	case 86, 87, 88, 89, 91, 117, 118, 119, 184, 185:
		return (alWrap(alShl(1, nth(1, ins))) | alWrap(alShl(1, nth(2, ins))))
	case 161, 162:
		return (alWrap(alShl(1, nth(1, ins))) | (alWrap(alShl(1, nth(2, ins))) | alWrap(alShl(1, nth(3, ins)))))
	case 168:
		if (nth(1, ins) == nth(2, ins)) {
			return alWrap(alShl(1, alWrap((16 + nth(1, ins)))))
		} else {
			return (alWrap(alShl(1, nth(1, ins))) | alWrap(alShl(1, nth(2, ins))))
		}
	default:
		return 0
	}
}

// Scalar-view XMM liveness before `ins` from the 16-bit mask `live` after it. Branches, calls and returns make every
// XMM register live (their targets and callees are not analysed); labels pass liveness through to the fallthrough.
func xaBeX64XsLiveBefore(ins any, live any) any {
	cls := xaBeX64XsClass(alHead(ins))
	if (cls == 2) {
		return 65535
	} else if (cls == 1) {
		ud := xaBeX64XsUd(ins)
		return ((live & (65535 ^ alShr(ud, 16))) | (ud & 65535))
	} else {
		return live
	}
}

// The XMM register an allowed scalar op writes, fully or partially, or -1 when it writes none.
func xaBeX64XsDst(ins any) any {
	__xar_case_k := alHead(ins)
	switch __xar_case_k {
	case 79, 86, 87, 88, 89, 90, 92, 94, 95, 114, 116, 117, 118, 119, 152, 161, 162, 168, 180, 184, 185, 196, 197:
		return nth(1, ins)
	default:
		return -1
	}
}

// True for a scalar op whose only effect is writing the low lane of its first operand without reading it (a register
// copy, a GPR move, a frame/pool load or a zero idiom), so it can be deleted once that register is dead.
func xaBeX64XsPureDefP(ins any) any {
	__xar_case_k := alHead(ins)
	switch __xar_case_k {
	case 79, 94, 152, 180:
		return true
	case 95, 114:
		return (nth(2, ins) == 5)
	case 168:
		return (nth(1, ins) == nth(2, ins))
	default:
		return nil
	}
}

// Retarget a pure low-lane producer of XMM `(nth 1 ins)` (load, SIB load, pool load, GPR move, int conversion, copy,
// `sqrtsd`, `cvtss2sd`) to write `b` instead, reading the same sources at the same point; nil for any other op.
func xaBeX64XsRetarget(ins any, b any) any {
	__xar_case_k := alHead(ins)
	switch __xar_case_k {
	case 79, 92, 90, 94, 116, 152, 180:
		return []any{alHead(ins), b, nth(2, ins)}
	case 95, 114:
		return []any{alHead(ins), b, nth(2, ins), nth(3, ins)}
	case 196, 197:
		return []any{alHead(ins), b, nth(2, ins), nth(3, ins), nth(4, ins), nth(5, ins)}
	default:
		return nil
	}
}

// Fold `ins` with the instruction `o0` emitted right after it (`l0` = XMM live after `o0`): `movsd d, s; sqrtsd d, d`
// becomes `sqrtsd d, s`, and a pure producer of `a` whose value `o0` = `movsd b, a` copies on while `a` dies is
// retargeted to write `b`. Returns the replacement for both instructions, `'drop` when both vanish, or nil.
func xaBeX64XsPairRw(ins any, o0 any, l0 any) any {
	op := alHead(ins)
	op0 := alHead(o0)
	if ((op == 94) &&
		((op0 == 90) || (op0 == 116)) &&
		(nth(1, o0) == nth(1, ins)) &&
		(nth(2, o0) == nth(1, ins))) {
		return []any{op0, nth(1, ins), nth(2, ins)}
	} else if (((op0 == 94) || (op0 == 152)) &&
		(nth(2, o0) == nth(1, ins)) &&
		(!(nth(1, o0) == nth(1, ins))) &&
		((l0 & alWrap(alShl(1, nth(1, ins)))) == 0)) {
		n := xaBeX64XsRetarget(ins, nth(1, o0))
		if (n == nil) {
			return nil
		} else if (((alHead(n) == 94) || (alHead(n) == 152)) && (nth(1, n) == nth(2, n))) {
			return alSym("drop")
		} else if (alHead(n) == 94) {
			return []any{152, nth(1, n), nth(2, n)}
		} else {
			return n
		}
	} else {
		return nil
	}
}

// Emit `ins` (a scalar `movsd d, s` register copy becomes the full-width `movdqa d, s`, which register renaming
// eliminates and which carries no false dependency on `d`) or fold it into the next emitted instruction.
func xaBeX64XsBwdPair(ins any, rem any, live any, out any, outl any) any {
	o0 := func() any { if pairp(out) { return alHead(out) }; return nil }()
	l0 := func() any { if pairp(outl) { return alHead(outl) }; return 65535 }()
	n := func() any { if (o0 == nil) { return nil }; return xaBeX64XsPairRw(ins, o0, l0) }()
	if (n == nil) {
		e := func() any { if (alHead(ins) == 94) { return []any{152, nth(1, ins), nth(2, ins)} }; return ins }()
		return xaBeX64XsBwd(rem, xaBeX64XsLiveBefore(ins, live), alCons(e, out), alCons(live, outl))
	} else if alEq(n, alSym("drop")) {
		return xaBeX64XsBwd(rem, l0, alTail(out), alTail(outl))
	} else {
		return xaBeX64XsBwd(rem, xaBeX64XsLiveBefore(n, l0), alCons(n, alTail(out)), alCons(l0, alTail(outl)))
	}
}

// Backward block-local scalar XMM liveness rewrite of reversed IR `rev` (`live` = XMM live after `(car rev)`, `outl`
// parallels `out` with each instruction's live-after mask): drops self copies and dead pure defs, then folds pairs.
func xaBeX64XsBwd(rev any, live any, out any, outl any) any {
	if (rev == nil) {
		return out
	} else {
		ins := alHead(rev)
		op := alHead(ins)
		cls := xaBeX64XsClass(op)
		if (cls == 2) {
			return xaBeX64XsBwd(alTail(rev), 65535, alCons(ins, out), alCons(live, outl))
		} else if (!(cls == 1)) {
			return xaBeX64XsBwd(alTail(rev), live, alCons(ins, out), alCons(live, outl))
		} else if (((op == 94) || (op == 152)) && (nth(1, ins) == nth(2, ins))) {
			return xaBeX64XsBwd(alTail(rev), live, out, outl)
		} else if (alTruthy(xaBeX64XsPureDefP(ins)) && ((live & alWrap(alShl(1, nth(1, ins)))) == 0)) {
			return xaBeX64XsBwd(alTail(rev), live, out, outl)
		} else {
			return xaBeX64XsBwdPair(ins, alTail(rev), live, out, outl)
		}
	}
}

// Drop every `(key . x)` fact of alist `m` whose XMM register is `x`.
func xaBeX64XsKillReg(m any, x any, acc any) any {
	if (m == nil) {
		return acc
	} else if (alTail(alHead(m)) == x) {
		return xaBeX64XsKillReg(alTail(m), x, acc)
	} else {
		return xaBeX64XsKillReg(alTail(m), x, alCons(alHead(m), acc))
	}
}

// Drop every register-equality fact `(a . b)` of alist `m` naming XMM register `x` on either side.
func xaBeX64XsKillEq(m any, x any, acc any) any {
	if (m == nil) {
		return acc
	} else if ((alHead(alHead(m)) == x) || (alTail(alHead(m)) == x)) {
		return xaBeX64XsKillEq(alTail(m), x, acc)
	} else {
		return xaBeX64XsKillEq(alTail(m), x, alCons(alHead(m), acc))
	}
}

// Drop every slot fact `(off . x)` whose 8-byte slot `[rbp + off]` overlaps the written bytes `[k, k + w)`.
func xaBeX64XsKillSlot(m any, k any, w any, acc any) any {
	if (m == nil) {
		return acc
	} else if alTruthy(func() any {
		off := alHead(alHead(m))
		return ((off < alWrap((k + w))) && (k < alWrap((off + 8))))
	}()) {
		return xaBeX64XsKillSlot(alTail(m), k, w, acc)
	} else {
		return xaBeX64XsKillSlot(alTail(m), k, w, alCons(alHead(m), acc))
	}
}

// The XMM register a slot fact records for `[rbp + off]`, or -1.
func xaBeX64XsSlotGet(m any, off any) any {
	if (m == nil) {
		return -1
	} else if (alHead(alHead(m)) == off) {
		return alTail(alHead(m))
	} else {
		return xaBeX64XsSlotGet(alTail(m), off)
	}
}

// True when equality alist `m` records that XMM registers `a` and `b` hold the same low lane.
func xaBeX64XsEqP(m any, a any, b any) any {
	if (m == nil) {
		return nil
	} else if alTruthy(func() any {
		p := alHead(m)
		return (((alHead(p) == a) && (alTail(p) == b)) || ((alHead(p) == b) && (alTail(p) == a)))
	}()) {
		return true
	} else {
		return xaBeX64XsEqP(alTail(m), a, b)
	}
}

// Collapse `(4/15/16 cr val); (1 t s); (1 s cr); (1 cr t)` (or symmetric `(1 t cr); (1 cr s); (1 s t)`) with dead `t`
// into `(1 cr s); (4/15/16 s val)`, eliminating 2-cycle parallel-copy swaps after rematerialized return constants.
func xaBeX64LvFoldConstSwap(ins any, op any, rem any, o0 any, out any, outLives any, lblToBid any, liveInM any, callArityM any, retMask any) any {
	if (((op == 4) || (op == 15) || (op == 16)) && pairp(alTail(out)) && pairp(alTail(alTail(out)))) {
		cr := nth(1, ins)
		t0 := nth(1, o0)
		s0 := nth(2, o0)
		o1 := nth(1, out)
		o2 := nth(2, out)
		l2 := nth(2, outLives)
		s := func() any {
			if ((alHead(o1) == 1) &&
				(alHead(o2) == 1) &&
				(nth(1, o1) == s0) &&
				(nth(2, o1) == cr) &&
				(nth(1, o2) == cr) &&
				(nth(2, o2) == t0)) {
				return s0
			} else if ((alHead(o1) == 1) &&
				(alHead(o2) == 1) &&
				(s0 == cr) &&
				(nth(1, o1) == cr) &&
				(nth(1, o2) == nth(2, o1)) &&
				(nth(2, o2) == t0)) {
				return nth(2, o1)
			} else {
				return -1
			}
		}()
		if ((s >= 0) &&
			(!(s == cr)) &&
			(!(t0 == cr)) &&
			(!(t0 == s)) &&
			(!(cr == 4)) &&
			(!(cr == 5)) &&
			(!(s == 4)) &&
			(!(s == 5)) &&
			(!(t0 == 4)) &&
			(!(t0 == 5)) &&
			((l2 & alWrap(alShl(1, t0))) == 0)) {
			n2 := []any{op, s, nth(2, ins)}
			n1 := []any{1, cr, s}
			lm := xaBeX64LvStep(n2, l2, lblToBid, liveInM, callArityM, retMask)
			nl := xaBeX64LvStep(n1, lm, lblToBid, liveInM, callArityM, retMask)
			return []any{
				rem,
				nl,
				alCons(n1, alCons(n2, alTail(alTail(alTail(out))))),
				alCons(lm, alCons(l2, alTail(alTail(alTail(outLives))))),
			}
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// True when `(3 5 off r)` precedes `ins` within `fuel` non-clobbering ops (proving `r` still caches `[rbp+off]`).
// local
func xaBeX64LvHasPriorSpillP(r any, off any, rem any, fuel int64) any {
	if ((rem == nil) || (fuel <= 0)) {
		return nil
	} else {
		x := alHead(rem)
		op := alHead(x)
		if ((op == 3) && (nth(1, x) == 5) && (nth(2, x) == off) && (nth(3, x) == r)) {
			return true
		} else if ((op == 5) ||
			(op == 6) ||
			(op == 10) ||
			(op == 13) ||
			(op == 22) ||
			(op == 28) ||
			(((op == 1) || (op == 2) || (op == 4) || (op == 14) || (op == 38) || (op == 135)) &&
				(!(nth(1, x) == r)))) {
			return xaBeX64LvHasPriorSpillP(r, off, alTail(rem), alWrap((fuel - 1)))
		} else {
			return nil
		}
	}
}

// Handle `(14 r base disp)` folds in `lv-rewrite-blk`: preserve cached spill reg across `lea; test; jcc; reload`,
// or fold `lea` directly into a following memory/SIB op (at distance 0 or across 1..2 independent pure/load ops).
func xaBeX64LvRwLea(ins any, rem any, o0 any, o0Op any, l0 any, out any, outLives any, lblToBid any, liveInM any, callArityM any, retMask any) any {
	r := nth(1, ins)
	base := nth(2, ins)
	disp := nth(3, ins)
	f0 := func() any { if alTruthy(xaBeX64LvLeaDiesP(r, o0, l0)) { return xaBeX64LvFoldLeaMem(r, base, disp, o0) }; return nil }()
	if (!(f0 == nil)) {
		return []any{
			rem,
			xaBeX64LvStep(f0, l0, lblToBid, liveInM, callArityM, retMask),
			alCons(f0, alTail(out)),
			alCons(l0, alTail(outLives)),
		}
	} else if ((r == base) &&
		(!(r == 4)) &&
		(!(r == 5)) &&
		(o0Op == 13) &&
		(nth(1, o0) == r) &&
		((l0 & alWrap(alShl(1, r))) == 0) &&
		pairp(alTail(out)) &&
		pairp(alTail(alTail(out))) &&
		alTruthy(func() any {
			o1 := nth(1, out)
			o2 := nth(2, out)
			return alAnd(
				((alHead(o1) == 5) || (alHead(o1) == 6)),
				func() any {
					return alAnd(
						(alHead(o2) == 2),
						func() any {
							return alAnd(
								(nth(2, o2) == 5),
								func() any {
									return alAnd(
										(nth(3, o2) < -8),
										func() any {
											return alAnd(
												(!(nth(1, o2) == 4)),
												func() any {
													return alAnd(
														(!(nth(1, o2) == 5)),
														func() any {
															return xaBeX64LvHasPriorSpillP(r, nth(3, o2), rem, 6)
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
		}())) {
		o1 := nth(1, out)
		o2 := nth(2, out)
		l2 := nth(2, outLives)
		dst := nth(1, o2)
		tin := xaBeX64LvTgtIn(nth(2, o1), lblToBid, liveInM)
		tf := func() any {
			if (tin < 0) {
				return -1
			} else {
				return xaBeX64LvPickFreeSc(
					-1,
					(l2 | (tin | (alWrap(alShl(1, r)) | alWrap(alShl(1, dst))))),
					func() any { if (numberp(nth(2, o0)) && (nth(2, o0) >= 0) && (nth(2, o0) <= 127)) { return []any{10, 0, 1, 2, 6, 7, 8, 9} }; return []any{10, 1, 2, 6, 7, 8, 9} }(),
				)
			}
		}()
		if (tf < 0) {
			return nil
		} else {
			bseq := []any{o1, []any{13, tf, nth(2, o0)}, []any{14, tf, r, disp}}
			rev := func() any { if (dst == r) { return bseq }; return alCons([]any{1, dst, r}, bseq) }()
			res := xaBeX64LvPrependRewritten(
				rev,
				l2,
				alTail(alTail(alTail(out))),
				alTail(alTail(alTail(outLives))),
				lblToBid,
				liveInM,
				callArityM,
				retMask,
			)
			return []any{rem, nth(0, res), nth(1, res), nth(2, res)}
		}
	} else if (pairp(alTail(out)) &&
		alTruthy(xaBeX64LvLeaDiesP(r, nth(1, out), nth(1, outLives))) &&
		alTruthy(func() any {
			mw := xaBeX64LvStraightRwMask(o0)
			return ((mw >= 0) &&
				((mw & (alWrap(alShl(1, r)) | alWrap(alShl(1, base)))) == 0) &&
				(!(o0Op == 3)) &&
				(!(o0Op == 39)) &&
				(!(o0Op == 136)) &&
				(!(o0Op == 144)) &&
				(!(o0Op == 142)))
		}())) {
		f1 := xaBeX64LvFoldLeaMem(r, base, disp, nth(1, out))
		if (f1 == nil) {
			return nil
		} else {
			l1 := nth(1, outLives)
			lMid := xaBeX64LvStep(f1, l1, lblToBid, liveInM, callArityM, retMask)
			return []any{
				rem,
				xaBeX64LvStep(o0, lMid, lblToBid, liveInM, callArityM, retMask),
				alCons(o0, alCons(f1, alTail(alTail(out)))),
				alCons(lMid, alCons(l1, alTail(alTail(outLives)))),
			}
		}
	} else if (pairp(alTail(out)) &&
		pairp(alTail(alTail(out))) &&
		alTruthy(xaBeX64LvLeaDiesP(r, nth(2, out), nth(2, outLives))) &&
		alTruthy(func() any {
			m0 := xaBeX64LvStraightRwMask(o0)
			m1 := xaBeX64LvStraightRwMask(nth(1, out))
			rb := (alWrap(alShl(1, r)) | alWrap(alShl(1, base)))
			return ((m0 >= 0) && (m1 >= 0) && (((m0 | m1) & rb) == 0))
		}())) {
		f2 := xaBeX64LvFoldLeaMem(r, base, disp, nth(2, out))
		if (f2 == nil) {
			return nil
		} else {
			res := xaBeX64LvPrependRewritten(
				[]any{f2, nth(1, out), o0},
				nth(2, outLives),
				alTail(alTail(alTail(out))),
				alTail(alTail(alTail(outLives))),
				lblToBid,
				liveInM,
				callArityM,
				retMask,
			)
			return []any{rem, nth(0, res), nth(1, res), nth(2, res)}
		}
	} else {
		return nil
	}
}

// The frame bytes `(off . width)` that `ins` stores at `[rbp + off]`, `'all` when it may write any frame slot
// (rbp-based indexed stores and atomics, string moves, writing rbp or letting the frame address escape), else nil.
// Stores through any other base register never reach the unescaped frame, as in the forward GPR slot cache.
func xaBeX64XsFrameWrite(ins any) any {
	__xar_case_k := alHead(ins)
	switch __xar_case_k {
	case 3, 142, 96:
		if (nth(1, ins) == 5) {
			return alCons(nth(2, ins), 8)
		} else {
			return nil
		}
	case 136, 115:
		if (nth(1, ins) == 5) {
			return alCons(nth(2, ins), 4)
		} else {
			return nil
		}
	case 144:
		if (nth(1, ins) == 5) {
			return alCons(nth(2, ins), 2)
		} else {
			return nil
		}
	case 39:
		if (nth(1, ins) == 5) {
			return alCons(nth(2, ins), 1)
		} else {
			return nil
		}
	case 41, 43, 45, 188, 190, 211, 248:
		if ((nth(1, ins) == 5) || (nth(2, ins) == 5)) {
			return alSym("all")
		} else {
			return nil
		}
	case 72, 73, 74:
		if (nth(1, ins) == 5) {
			return alSym("all")
		} else {
			return nil
		}
	case 54, 55, 243, 244:
		return alSym("all")
	default:
		if (alTruthy(xaBeX64ShRbpEscapeP(ins)) || (!((xaBeX64RcsDefMask(ins, nil) & 32) == 0))) {
			return alSym("all")
		} else {
			return nil
		}
	}
}

// Same-block XMM fact update for an instruction kept as is: kill slot facts its frame store overlaps and every fact
// about the XMM register it writes, then record a frame spill `movsd [rbp + off], x` (off within `smin..-8`).
func xaBeX64XsFwdStep(ins any, smin any, sm any, em any) any {
	w := xaBeX64XsFrameWrite(ins)
	sm1 := func() any {
		if alEq(w, alSym("all")) {
			return nil
		} else if (w == nil) {
			return sm
		} else {
			return xaBeX64XsKillSlot(sm, alHead(w), alTail(w), nil)
		}
	}()
	x := xaBeX64XsDst(ins)
	sm2 := func() any { if (x < 0) { return sm1 }; return xaBeX64XsKillReg(sm1, x, nil) }()
	em2 := func() any { if (x < 0) { return em }; return xaBeX64XsKillEq(em, x, nil) }()
	if ((alHead(ins) == 96) &&
		(nth(1, ins) == 5) &&
		(nth(2, ins) < 0) &&
		(nth(2, ins) >= smin) &&
		(!(alTruthy(xaBeX64ListLongerP(sm2, 24))))) {
		return alCons(alCons(alCons(nth(2, ins), nth(3, ins)), sm2), em2)
	} else {
		return alCons(sm2, em2)
	}
}

// Forward same-block XMM store-to-load forwarding and copy elimination over straight-line code: a reload of a frame
// slot whose spilled value still sits in an XMM register becomes a register copy (or vanishes), and a copy between
// registers already holding the same low lane vanishes. Labels, calls, jumps and returns clear every fact; frame
// slots are raw (non-GC) scalar spills, so no copying-GC update can reach them.
func xaBeX64XsFwd(xs any, smin any, sm any, em any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		r1 := alTail(xs)
		if ((op == 0) || ((xaBeX64XsClass(op) == 2) && (!(op == 5)) && (!(op == 6)))) {
			return xaBeX64XsFwd(r1, smin, nil, nil, alCons(ins, acc))
		} else if ((op == 95) && (nth(2, ins) == 5) && (nth(3, ins) < 0) && (nth(3, ins) >= smin)) {
			x := nth(1, ins)
			off := nth(3, ins)
			y := xaBeX64XsSlotGet(sm, off)
			sm1 := xaBeX64XsKillReg(sm, x, nil)
			em1 := xaBeX64XsKillEq(em, x, nil)
			if (y == x) {
				return xaBeX64XsFwd(r1, smin, sm, em, acc)
			} else if (y >= 0) {
				return xaBeX64XsFwd(
					r1,
					smin,
					alCons(alCons(off, x), sm1),
					alCons(alCons(x, y), em1),
					alCons([]any{94, x, y}, acc),
				)
			} else {
				return xaBeX64XsFwd(
					r1,
					smin,
					func() any { if alTruthy(xaBeX64ListLongerP(sm1, 24)) { return nil }; return alCons(alCons(off, x), sm1) }(),
					em1,
					alCons(ins, acc),
				)
			}
		} else if (((op == 94) || (op == 152)) &&
			((nth(1, ins) == nth(2, ins)) || alTruthy(xaBeX64XsEqP(em, nth(1, ins), nth(2, ins))))) {
			return xaBeX64XsFwd(r1, smin, sm, em, acc)
		} else if ((op == 94) || (op == 152)) {
			d := nth(1, ins)
			return xaBeX64XsFwd(
				r1,
				smin,
				xaBeX64XsKillReg(sm, d, nil),
				alCons(alCons(d, nth(2, ins)), xaBeX64XsKillEq(em, d, nil)),
				alCons(ins, acc),
			)
		} else {
			st := xaBeX64XsFwdStep(ins, smin, sm, em)
			return xaBeX64XsFwd(r1, smin, alHead(st), alTail(st), alCons(ins, acc))
		}
	}
}

// Break partial-register false XMM dependencies before `cvtsi2sd d, r` and cross-register `sqrtsd`/`cvtss2sd`/
// `cvtsd2ss` (`d != s`) by inserting a 0-latency `pxor d, d` (op 168, flag-preserving) unless `prev` already zeroed `d`.
// local
func xaBeX64XsDepBreak(xs any, prev any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		needP := ((op == 92) || (((op == 90) || (op == 116) || (op == 117)) && (!(nth(1, ins) == nth(2, ins)))))
		if (alTruthy(needP) &&
			(!(pairp(prev) &&
				(alHead(prev) == 168) &&
				(nth(1, prev) == nth(1, ins)) &&
				(nth(2, prev) == nth(1, ins))))) {
			d := nth(1, ins)
			return xaBeX64XsDepBreak(alTail(xs), ins, alCons(ins, alCons([]any{168, d, d}, acc)))
		} else {
			return xaBeX64XsDepBreak(alTail(xs), ins, alCons(ins, acc))
		}
	}
}

// Rewrite `jb Lf; je Lt; [jmp Lf]` (from ordered FP `==`) to `jne Lf; jb Lf; [jmp Lt]` (dropping `jmp Lt` when `Lt`
// follows), or to the 2-branch `jne Lf; jae Lt` when `Lf:` is the immediate fallthrough label, so `<` and `>` share
// one predictable `jne` and the carry branch only fires on NaN (0% taken on finite floats).
// local
func xaBeX64FcmpBrOpt(xs any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		i0 := alHead(xs)
		r1 := alTail(xs)
		i1 := func() any { if pairp(r1) { return alHead(r1) }; return nil }()
		r2 := func() any { if pairp(r1) { return alTail(r1) }; return nil }()
		i2 := func() any { if pairp(r2) { return alHead(r2) }; return nil }()
		if ((alHead(i0) == 5) &&
			alEqual(nth(1, i0), "b") &&
			pairp(i1) &&
			(alHead(i1) == 5) &&
			alEqual(nth(1, i1), "e") &&
			(!(alEqual(nth(2, i0), nth(2, i1)))) &&
			pairp(i2)) {
			lf := nth(2, i0)
			lt := nth(2, i1)
			if ((alHead(i2) == 7) && alEqual(nth(1, i2), lf)) {
				r3 := alTail(r2)
				fallT := (pairp(r3) && (alHead(alHead(r3)) == 0) && alEqual(nth(1, alHead(r3)), lt))
				a1 := alCons([]any{5, "b", lf}, alCons([]any{5, "ne", lf}, acc))
				return xaBeX64FcmpBrOpt(
					r3,
					func() any { if alTruthy(fallT) { return a1 }; return alCons([]any{7, lt}, a1) }(),
				)
			} else if ((alHead(i2) == 0) && alEqual(nth(1, i2), lf)) {
				return xaBeX64FcmpBrOpt(r2, alCons([]any{5, "ae", lt}, alCons([]any{5, "ne", lf}, acc)))
			} else {
				return xaBeX64FcmpBrOpt(r1, alCons(i0, acc))
			}
		} else {
			return xaBeX64FcmpBrOpt(r1, alCons(i0, acc))
		}
	}
}

// Scalar XMM machine peepholes for a function whose XMM use is purely scalar (never SIMD): same-block XMM
// store-to-load forwarding and copy elimination (framed functions with an unescaped frame), then block-local XMM
// liveness rewrites, emitting every remaining `movsd` register copy as a rename-eliminated full `movdqa`, followed by
// low-mispredict `f64=` branch ordering and partial-XMM dependency breaking (`pxor` before `cvtsi2sd`/`sqrtsd`).
func xaBeX64XsPeep(ir any, fr any, hasFpGetP any, safeSlotMin any) any {
	if (ir == nil) {
		return ir
	} else {
		s1 := func() any {
			if (alTruthy(xaBeX64FrHasSimd(fr)) || (!(alTruthy(xaBeX64XsScalarIrP(ir, nil))))) {
				return ir
			} else {
				f := func() any { if (alTruthy(hasFpGetP) || alTruthy(xaBeX64FrFramelessP(fr))) { return ir }; return xaBeX64XsFwd(ir, safeSlotMin, nil, nil, nil) }()
				return xaBeX64XsBwd(reverse(f), 65535, nil, nil)
			}
		}()
		return xaBeX64XsDepBreak(xaBeX64FcmpBrOpt(s1, nil), nil, nil)
	}
}

