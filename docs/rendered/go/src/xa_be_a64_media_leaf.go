// [Alien pure view (go) | 50 fns, 0 structs | 0 effectful]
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
func alDiv(a, b int64) int64 { q := a / b; if a%b != 0 && (a < 0) != (b < 0) { return q - 1 }; return q } // floored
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

// Encode a 3-register ARMv8 instruction word `(base | rm<<16 | rn<<5 | rd)` as `(raw-u32 w)`.
// local
func xaR4aR3(base any, rd any, rn any, rm any) any {
	return []any{alSym("raw-u32"), (base | (alWrap(alShl(rm, 16)) | (alWrap(alShl(rn, 5)) | rd)))}
}

// Encode a 2-register ARMv8 instruction word `(base | rn<<5 | rd)` as `(raw-u32 w)`.
// local
func xaR4aR2(base any, rd any, rn any) any {
	return []any{alSym("raw-u32"), (base | (alWrap(alShl(rn, 5)) | rd))}
}

// Emit one NEON 16B/iter byte-op loop onto reversed accumulator `acc` (x1=dst, x2=a, x3=b, x4=cnt16).
// local
func xaR4aByteOpArm(acc any, lhead any, ins any, ldone any) any {
	__th_1 := acc
	__th_2 := alCons([]any{alSym("lbl"), lhead}, __th_1)
	__th_3 := alCons(xaR4aR2(1019282432, 0, 2), __th_2)
	__th_4 := alCons(xaR4aR2(1019282432, 1, 3), __th_3)
	__th_5 := alCons(ins, __th_4)
	__th_6 := alCons(xaR4aR2(1015088128, 0, 1), __th_5)
	__th_7 := alCons([]any{alSym("sub-i"), 4, 4, 16}, __th_6)
	__th_8 := alCons([]any{alSym("cbnz"), 4, lhead}, __th_7)
	return alCons([]any{alSym("b"), ldone}, __th_8)
}

// Emit `rt_r4_byte_op_hw(x0=op, x1=dst, x2=a, x3=b, x4=cnt16, x5=mode) -> x0=0`.
// local
func xaR4aByteOpIr(lbl any) any {
	a0 := func() any {
		__th_1 := []any{[]any{alSym("lbl"), lbl}}
		__th_2 := alCons([]any{alSym("cmp-i"), 0, 0}, __th_1)
		__th_3 := alCons([]any{alSym("bcond"), "eq", ".Lr4b_0"}, __th_2)
		__th_4 := alCons([]any{alSym("cmp-i"), 0, 1}, __th_3)
		__th_5 := alCons([]any{alSym("bcond"), "eq", ".Lr4b_1"}, __th_4)
		__th_6 := alCons([]any{alSym("cmp-i"), 0, 2}, __th_5)
		__th_7 := alCons([]any{alSym("bcond"), "eq", ".Lr4b_2"}, __th_6)
		__th_8 := alCons([]any{alSym("cmp-i"), 0, 3}, __th_7)
		__th_9 := alCons([]any{alSym("bcond"), "eq", ".Lr4b_3"}, __th_8)
		__th_10 := alCons([]any{alSym("cmp-i"), 0, 4}, __th_9)
		__th_11 := alCons([]any{alSym("bcond"), "eq", ".Lr4b_4"}, __th_10)
		return alCons([]any{alSym("b"), ".Lr4b_5"}, __th_11)
	}()
	a1 := xaR4aByteOpArm(a0, ".Lr4b_0", []any{alSym("v-add"), alSym("b16"), 0, 0, 1}, ".Lr4b_done")
	a2 := xaR4aByteOpArm(a1, ".Lr4b_1", []any{alSym("v-sub"), alSym("b16"), 0, 0, 1}, ".Lr4b_done")
	a3 := xaR4aByteOpArm(a2, ".Lr4b_2", xaR4aR3(1847591936, 0, 0, 1), ".Lr4b_done")
	a4 := xaR4aByteOpArm(a3, ".Lr4b_3", xaR4aR3(1847620608, 0, 0, 1), ".Lr4b_done")
	a5 := xaR4aByteOpArm(a4, ".Lr4b_4", xaR4aR3(1847618560, 0, 0, 1), ".Lr4b_done")
	a6 := xaR4aByteOpArm(a5, ".Lr4b_5", xaR4aR3(1847616512, 0, 0, 1), ".Lr4b_done")
	return reverse(
		func() any {
			__th_1 := a6
			__th_2 := alCons([]any{alSym("lbl"), ".Lr4b_done"}, __th_1)
			__th_3 := alCons([]any{alSym("movz"), 0, 0, 0}, __th_2)
			__th_4 := alCons([]any{alSym("str-x"), 31, 28, 224}, __th_3)
			return alCons([]any{alSym("ret")}, __th_4)
		}(),
	)
}

// Emit `rt_r4_swizzle4_hw(x0=dst, x1=src, x2=perm, x3=cnt_px4, x4=mode) -> x0=0`.
// Builds 16B TBL index mask (`[sp..sp+15]`) and OR-0xff mask (`[sp+16..sp+31]`), then runs NEON 4 px/iter.
// local
func xaR4aSwizzle4Ir(lbl any) any {
	return reverse(
		func() any {
			__th_1 := []any{[]any{alSym("lbl"), lbl}}
			__th_2 := alCons([]any{alSym("sub-i"), 31, 31, 32}, __th_1)
			__th_3 := alCons([]any{alSym("add-i"), 17, 31, 0}, __th_2)
			__th_4 := alCons([]any{alSym("movz"), 5, 0, 0}, __th_3)
			__th_5 := alCons([]any{alSym("lbl"), ".Lr4sw_m"}, __th_4)
			__th_6 := alCons([]any{alSym("ubfm"), 6, 5, 0, 1}, __th_5)
			__th_7 := alCons([]any{alSym("add-r"), 7, 6, 6}, __th_6)
			__th_8 := alCons([]any{alSym("add-r"), 7, 7, 6}, __th_7)
			__th_9 := alCons([]any{alSym("lsrv"), 8, 2, 7}, __th_8)
			__th_10 := alCons([]any{alSym("ubfm"), 8, 8, 0, 2}, __th_9)
			__th_11 := alCons([]any{alSym("ubfm"), 9, 5, 2, 63}, __th_10)
			__th_12 := alCons([]any{alSym("ubfm"), 9, 9, 62, 61}, __th_11)
			__th_13 := alCons([]any{alSym("cmp-i"), 8, 4}, __th_12)
			__th_14 := alCons([]any{alSym("bcond"), "ge", ".Lr4sw_c"}, __th_13)
			__th_15 := alCons([]any{alSym("add-r"), 8, 8, 9}, __th_14)
			__th_16 := alCons([]any{alSym("add-r"), 10, 17, 5}, __th_15)
			__th_17 := alCons([]any{alSym("str-b"), 8, 10, 0}, __th_16)
			__th_18 := alCons([]any{alSym("str-b"), 31, 10, 16}, __th_17)
			__th_19 := alCons([]any{alSym("b"), ".Lr4sw_n"}, __th_18)
			__th_20 := alCons([]any{alSym("lbl"), ".Lr4sw_c"}, __th_19)
			__th_21 := alCons([]any{alSym("movz"), 11, 255, 0}, __th_20)
			__th_22 := alCons([]any{alSym("add-r"), 10, 17, 5}, __th_21)
			__th_23 := alCons([]any{alSym("str-b"), 11, 10, 0}, __th_22)
			__th_24 := alCons([]any{alSym("cmp-i"), 8, 5}, __th_23)
			__th_25 := alCons([]any{alSym("bcond"), "eq", ".Lr4sw_ff"}, __th_24)
			__th_26 := alCons([]any{alSym("str-b"), 31, 10, 16}, __th_25)
			__th_27 := alCons([]any{alSym("b"), ".Lr4sw_n"}, __th_26)
			__th_28 := alCons([]any{alSym("lbl"), ".Lr4sw_ff"}, __th_27)
			__th_29 := alCons([]any{alSym("str-b"), 11, 10, 16}, __th_28)
			__th_30 := alCons([]any{alSym("lbl"), ".Lr4sw_n"}, __th_29)
			__th_31 := alCons([]any{alSym("add-i"), 5, 5, 1}, __th_30)
			__th_32 := alCons([]any{alSym("cmp-i"), 5, 16}, __th_31)
			__th_33 := alCons([]any{alSym("bcond"), "lo", ".Lr4sw_m"}, __th_32)
			__th_34 := alCons([]any{alSym("ldr-q"), 1, 31, 0}, __th_33)
			__th_35 := alCons([]any{alSym("ldr-q"), 2, 31, 16}, __th_34)
			__th_36 := alCons([]any{alSym("lbl"), ".Lr4sw_lp"}, __th_35)
			__th_37 := alCons(xaR4aR2(1019282432, 0, 1), __th_36)
			__th_38 := alCons(xaR4aR3(1308622848, 0, 0, 1), __th_37)
			__th_39 := alCons([]any{alSym("v-orr"), alSym("b16"), 0, 0, 2}, __th_38)
			__th_40 := alCons(xaR4aR2(1015088128, 0, 0), __th_39)
			__th_41 := alCons([]any{alSym("sub-i"), 3, 3, 4}, __th_40)
			__th_42 := alCons([]any{alSym("cbnz"), 3, ".Lr4sw_lp"}, __th_41)
			__th_43 := alCons([]any{alSym("add-i"), 31, 31, 32}, __th_42)
			__th_44 := alCons([]any{alSym("movz"), 0, 0, 0}, __th_43)
			__th_45 := alCons([]any{alSym("str-x"), 31, 28, 224}, __th_44)
			return alCons([]any{alSym("ret")}, __th_45)
		}(),
	)
}

// Emit `rt_r4_deinterleave_hw(x0=dst, x1=dstr, x2=src, x3=ch, x4=cnt16, x5=mode) -> x0=0`.
// Native ARMv8 NEON `ld2`/`ld3`/`ld4` 16 pixels/iter.
// local
func xaR4aDeinterleaveIr(lbl any) any {
	return reverse(
		func() any {
			__th_1 := []any{[]any{alSym("lbl"), lbl}}
			__th_2 := alCons([]any{alSym("add-r"), 6, 0, 1}, __th_1)
			__th_3 := alCons([]any{alSym("add-r"), 7, 6, 1}, __th_2)
			__th_4 := alCons([]any{alSym("add-r"), 8, 7, 1}, __th_3)
			__th_5 := alCons([]any{alSym("cmp-i"), 3, 2}, __th_4)
			__th_6 := alCons([]any{alSym("bcond"), "eq", ".Lr4d_2"}, __th_5)
			__th_7 := alCons([]any{alSym("cmp-i"), 3, 3}, __th_6)
			__th_8 := alCons([]any{alSym("bcond"), "eq", ".Lr4d_3"}, __th_7)
			__th_9 := alCons([]any{alSym("lbl"), ".Lr4d_4"}, __th_8)
			__th_10 := alCons(xaR4aR2(1289682944, 0, 2), __th_9)
			__th_11 := alCons(xaR4aR2(1015088128, 0, 0), __th_10)
			__th_12 := alCons(xaR4aR2(1015088128, 1, 6), __th_11)
			__th_13 := alCons(xaR4aR2(1015088128, 2, 7), __th_12)
			__th_14 := alCons(xaR4aR2(1015088128, 3, 8), __th_13)
			__th_15 := alCons([]any{alSym("sub-i"), 4, 4, 16}, __th_14)
			__th_16 := alCons([]any{alSym("cbnz"), 4, ".Lr4d_4"}, __th_15)
			__th_17 := alCons([]any{alSym("b"), ".Lr4d_ok"}, __th_16)
			__th_18 := alCons([]any{alSym("lbl"), ".Lr4d_2"}, __th_17)
			__th_19 := alCons(xaR4aR2(1289715712, 0, 2), __th_18)
			__th_20 := alCons(xaR4aR2(1015088128, 0, 0), __th_19)
			__th_21 := alCons(xaR4aR2(1015088128, 1, 6), __th_20)
			__th_22 := alCons([]any{alSym("sub-i"), 4, 4, 16}, __th_21)
			__th_23 := alCons([]any{alSym("cbnz"), 4, ".Lr4d_2"}, __th_22)
			__th_24 := alCons([]any{alSym("b"), ".Lr4d_ok"}, __th_23)
			__th_25 := alCons([]any{alSym("lbl"), ".Lr4d_3"}, __th_24)
			__th_26 := alCons(xaR4aR2(1289699328, 0, 2), __th_25)
			__th_27 := alCons(xaR4aR2(1015088128, 0, 0), __th_26)
			__th_28 := alCons(xaR4aR2(1015088128, 1, 6), __th_27)
			__th_29 := alCons(xaR4aR2(1015088128, 2, 7), __th_28)
			__th_30 := alCons([]any{alSym("sub-i"), 4, 4, 16}, __th_29)
			__th_31 := alCons([]any{alSym("cbnz"), 4, ".Lr4d_3"}, __th_30)
			__th_32 := alCons([]any{alSym("lbl"), ".Lr4d_ok"}, __th_31)
			__th_33 := alCons([]any{alSym("movz"), 0, 0, 0}, __th_32)
			__th_34 := alCons([]any{alSym("str-x"), 31, 28, 224}, __th_33)
			return alCons([]any{alSym("ret")}, __th_34)
		}(),
	)
}

// Emit `rt_r4_interleave_hw(x0=dst, x1=src, x2=sstr, x3=ch, x4=cnt16, x5=mode) -> x0=0`.
// Native ARMv8 NEON `st2`/`st3`/`st4` 16 pixels/iter.
// local
func xaR4aInterleaveIr(lbl any) any {
	return reverse(
		func() any {
			__th_1 := []any{[]any{alSym("lbl"), lbl}}
			__th_2 := alCons([]any{alSym("add-r"), 6, 1, 2}, __th_1)
			__th_3 := alCons([]any{alSym("add-r"), 7, 6, 2}, __th_2)
			__th_4 := alCons([]any{alSym("add-r"), 8, 7, 2}, __th_3)
			__th_5 := alCons([]any{alSym("cmp-i"), 3, 2}, __th_4)
			__th_6 := alCons([]any{alSym("bcond"), "eq", ".Lr4i_2"}, __th_5)
			__th_7 := alCons([]any{alSym("cmp-i"), 3, 3}, __th_6)
			__th_8 := alCons([]any{alSym("bcond"), "eq", ".Lr4i_3"}, __th_7)
			__th_9 := alCons([]any{alSym("lbl"), ".Lr4i_4"}, __th_8)
			__th_10 := alCons(xaR4aR2(1019282432, 0, 1), __th_9)
			__th_11 := alCons(xaR4aR2(1019282432, 1, 6), __th_10)
			__th_12 := alCons(xaR4aR2(1019282432, 2, 7), __th_11)
			__th_13 := alCons(xaR4aR2(1019282432, 3, 8), __th_12)
			__th_14 := alCons(xaR4aR2(1285488640, 0, 0), __th_13)
			__th_15 := alCons([]any{alSym("sub-i"), 4, 4, 16}, __th_14)
			__th_16 := alCons([]any{alSym("cbnz"), 4, ".Lr4i_4"}, __th_15)
			__th_17 := alCons([]any{alSym("b"), ".Lr4i_ok"}, __th_16)
			__th_18 := alCons([]any{alSym("lbl"), ".Lr4i_2"}, __th_17)
			__th_19 := alCons(xaR4aR2(1019282432, 0, 1), __th_18)
			__th_20 := alCons(xaR4aR2(1019282432, 1, 6), __th_19)
			__th_21 := alCons(xaR4aR2(1285521408, 0, 0), __th_20)
			__th_22 := alCons([]any{alSym("sub-i"), 4, 4, 16}, __th_21)
			__th_23 := alCons([]any{alSym("cbnz"), 4, ".Lr4i_2"}, __th_22)
			__th_24 := alCons([]any{alSym("b"), ".Lr4i_ok"}, __th_23)
			__th_25 := alCons([]any{alSym("lbl"), ".Lr4i_3"}, __th_24)
			__th_26 := alCons(xaR4aR2(1019282432, 0, 1), __th_25)
			__th_27 := alCons(xaR4aR2(1019282432, 1, 6), __th_26)
			__th_28 := alCons(xaR4aR2(1019282432, 2, 7), __th_27)
			__th_29 := alCons(xaR4aR2(1285505024, 0, 0), __th_28)
			__th_30 := alCons([]any{alSym("sub-i"), 4, 4, 16}, __th_29)
			__th_31 := alCons([]any{alSym("cbnz"), 4, ".Lr4i_3"}, __th_30)
			__th_32 := alCons([]any{alSym("lbl"), ".Lr4i_ok"}, __th_31)
			__th_33 := alCons([]any{alSym("movz"), 0, 0, 0}, __th_32)
			__th_34 := alCons([]any{alSym("str-x"), 31, 28, 224}, __th_33)
			return alCons([]any{alSym("ret")}, __th_34)
		}(),
	)
}

// Emit NEON lane-loader for `rt_r4_macc_u8_hw`: loads 16 u8s from `[x9]` with stride `x10` into `v16`.
// local
func xaR4aMaccLoad(acc any) any {
	__th_1 := acc
	__th_2 := alCons([]any{alSym("cmp-i"), 10, 1}, __th_1)
	__th_3 := alCons([]any{alSym("bcond"), "eq", ".Lr4m_s1"}, __th_2)
	__th_4 := alCons([]any{alSym("add-i"), 11, 10, 4}, __th_3)
	__th_5 := alCons([]any{alSym("cbz"), 11, ".Lr4m_sm4"}, __th_4)
	__th_6 := alCons([]any{alSym("add-i"), 11, 10, 2}, __th_5)
	__th_7 := alCons([]any{alSym("cbz"), 11, ".Lr4m_sm2"}, __th_6)
	__th_8 := alCons([]any{alSym("cmp-i"), 10, 0}, __th_7)
	__th_9 := alCons([]any{alSym("bcond"), "eq", ".Lr4m_s0"}, __th_8)
	__th_10 := alCons([]any{alSym("cmp-i"), 10, 2}, __th_9)
	__th_11 := alCons([]any{alSym("bcond"), "eq", ".Lr4m_s2"}, __th_10)
	__th_12 := alCons([]any{alSym("cmp-i"), 10, 3}, __th_11)
	__th_13 := alCons([]any{alSym("bcond"), "eq", ".Lr4m_s3"}, __th_12)
	__th_14 := alCons(xaR4aR2(1289682944, 16, 9), __th_13)
	__th_15 := alCons([]any{alSym("b"), ".Lr4m_ld"}, __th_14)
	__th_16 := alCons([]any{alSym("lbl"), ".Lr4m_s1"}, __th_15)
	__th_17 := alCons(xaR4aR2(1019282432, 16, 9), __th_16)
	__th_18 := alCons([]any{alSym("b"), ".Lr4m_ld"}, __th_17)
	__th_19 := alCons([]any{alSym("lbl"), ".Lr4m_sm4"}, __th_18)
	__th_20 := alCons(xaR4aR2(1019282432, 16, 9), __th_19)
	__th_21 := alCons(xaR4aR3(1308622848, 16, 16, 7), __th_20)
	__th_22 := alCons([]any{alSym("b"), ".Lr4m_ld"}, __th_21)
	__th_23 := alCons([]any{alSym("lbl"), ".Lr4m_sm2"}, __th_22)
	__th_24 := alCons(xaR4aR2(4232086528, 16, 9), __th_23)
	__th_25 := alCons(xaR4aR3(1308637184, 16, 16, 16), __th_24)
	__th_26 := alCons([]any{alSym("b"), ".Lr4m_ld"}, __th_25)
	__th_27 := alCons([]any{alSym("lbl"), ".Lr4m_s0"}, __th_26)
	__th_28 := alCons([]any{alSym("ldr-b"), 11, 9, 0}, __th_27)
	__th_29 := alCons(xaR4aR2(1308691456, 16, 11), __th_28)
	__th_30 := alCons([]any{alSym("b"), ".Lr4m_ld"}, __th_29)
	__th_31 := alCons([]any{alSym("lbl"), ".Lr4m_s2"}, __th_30)
	__th_32 := alCons(xaR4aR2(1289715712, 16, 9), __th_31)
	__th_33 := alCons([]any{alSym("b"), ".Lr4m_ld"}, __th_32)
	__th_34 := alCons([]any{alSym("lbl"), ".Lr4m_s3"}, __th_33)
	__th_35 := alCons(xaR4aR2(1289699328, 16, 9), __th_34)
	return alCons([]any{alSym("lbl"), ".Lr4m_ld"}, __th_35)
}

// Emit `rt_r4_macc_u8_hw(x0=dst, x1=ptrs, x2=spec, x3=cnt16, x4=mode) -> x0=0`.
// Unified 32-bit NEON `mla.4s` handling all |c_k| <= 65535 and all st_k in {0,1,2,3,4,-2,-4} at 16 B/iter.
// local
func xaR4aMaccU8Ir(lbl any) any {
	a0 := xaBeA64EmitImm64Onto(
		6,
		1012760212052510728,
		xaBeA64EmitImm64Onto(
			5,
			434038829347897344,
			alCons([]any{alSym("sub-i"), 31, 31, 48}, []any{[]any{alSym("lbl"), lbl}}),
		),
	)
	a1 := func() any {
		__th_1 := a0
		__th_2 := alCons([]any{alSym("add-i"), 17, 31, 0}, __th_1)
		__th_3 := alCons([]any{alSym("str-x"), 5, 31, 32}, __th_2)
		__th_4 := alCons([]any{alSym("str-x"), 6, 31, 40}, __th_3)
		__th_5 := alCons([]any{alSym("ldr-q"), 7, 31, 32}, __th_4)
		__th_6 := alCons([]any{alSym("ldr-x"), 5, 1, 0}, __th_5)
		__th_7 := alCons([]any{alSym("str-x"), 5, 31, 0}, __th_6)
		__th_8 := alCons([]any{alSym("ldr-x"), 5, 1, 8}, __th_7)
		__th_9 := alCons([]any{alSym("str-x"), 5, 31, 8}, __th_8)
		__th_10 := alCons([]any{alSym("ldr-x"), 5, 1, 16}, __th_9)
		__th_11 := alCons([]any{alSym("str-x"), 5, 31, 16}, __th_10)
		__th_12 := alCons([]any{alSym("ldr-x"), 5, 1, 24}, __th_11)
		__th_13 := alCons([]any{alSym("str-x"), 5, 31, 24}, __th_12)
		__th_14 := alCons([]any{alSym("ldr-x"), 5, 2, 80}, __th_13)
		__th_15 := alCons(xaR4aR2(1308888064, 5, 5), __th_14)
		__th_16 := alCons([]any{alSym("ldr-x"), 6, 2, 88}, __th_15)
		__th_17 := alCons([]any{alSym("sub-r"), 6, 31, 6}, __th_16)
		__th_18 := alCons(xaR4aR2(1308888064, 6, 6), __th_17)
		__th_19 := alCons([]any{alSym("ldr-x"), 12, 2, 0}, __th_18)
		__th_20 := alCons([]any{alSym("lbl"), ".Lr4m_out"}, __th_19)
		__th_21 := alCons([]any{alSym("v-mov"), 0, 5}, __th_20)
		__th_22 := alCons([]any{alSym("v-mov"), 1, 5}, __th_21)
		__th_23 := alCons([]any{alSym("v-mov"), 2, 5}, __th_22)
		__th_24 := alCons([]any{alSym("v-mov"), 3, 5}, __th_23)
		__th_25 := alCons([]any{alSym("movz"), 8, 0, 0}, __th_24)
		__th_26 := alCons([]any{alSym("lbl"), ".Lr4m_in"}, __th_25)
		__th_27 := alCons([]any{alSym("ubfm"), 13, 8, 61, 60}, __th_26)
		__th_28 := alCons([]any{alSym("add-r"), 14, 17, 13}, __th_27)
		__th_29 := alCons([]any{alSym("ldr-x"), 9, 14, 0}, __th_28)
		__th_30 := alCons([]any{alSym("add-r"), 15, 2, 13}, __th_29)
		return alCons([]any{alSym("ldr-x"), 10, 15, 48}, __th_30)
	}()
	a2 := xaR4aMaccLoad(a1)
	return reverse(
		func() any {
			__th_1 := a2
			__th_2 := alCons([]any{alSym("str-x"), 9, 14, 0}, __th_1)
			__th_3 := alCons([]any{alSym("ldr-x"), 11, 15, 16}, __th_2)
			__th_4 := alCons(xaR4aR2(1308888064, 4, 11), __th_3)
			__th_5 := alCons(xaR4aR2(789095424, 21, 16), __th_4)
			__th_6 := alCons(xaR4aR2(1862837248, 22, 16), __th_5)
			__th_7 := alCons(xaR4aR2(789619712, 17, 21), __th_6)
			__th_8 := alCons([]any{alSym("v-mla"), alSym("s4"), 0, 17, 4}, __th_7)
			__th_9 := alCons(xaR4aR2(1863361536, 18, 21), __th_8)
			__th_10 := alCons([]any{alSym("v-mla"), alSym("s4"), 1, 18, 4}, __th_9)
			__th_11 := alCons(xaR4aR2(789619712, 19, 22), __th_10)
			__th_12 := alCons([]any{alSym("v-mla"), alSym("s4"), 2, 19, 4}, __th_11)
			__th_13 := alCons(xaR4aR2(1863361536, 20, 22), __th_12)
			__th_14 := alCons([]any{alSym("v-mla"), alSym("s4"), 3, 20, 4}, __th_13)
			__th_15 := alCons([]any{alSym("add-i"), 8, 8, 1}, __th_14)
			__th_16 := alCons([]any{alSym("cmp-r"), 8, 12}, __th_15)
			__th_17 := alCons([]any{alSym("bcond"), "lo", ".Lr4m_in"}, __th_16)
			__th_18 := alCons(xaR4aR3(1319126016, 0, 0, 6), __th_17)
			__th_19 := alCons(xaR4aR3(1319126016, 1, 1, 6), __th_18)
			__th_20 := alCons(xaR4aR3(1319126016, 2, 2, 6), __th_19)
			__th_21 := alCons(xaR4aR3(1319126016, 3, 3, 6), __th_20)
			__th_22 := alCons(xaR4aR2(241256448, 0, 0), __th_21)
			__th_23 := alCons(xaR4aR2(1314998272, 0, 1), __th_22)
			__th_24 := alCons(xaR4aR2(241256448, 2, 2), __th_23)
			__th_25 := alCons(xaR4aR2(1314998272, 2, 3), __th_24)
			__th_26 := alCons(xaR4aR2(773924864, 0, 0), __th_25)
			__th_27 := alCons(xaR4aR2(1847666688, 0, 2), __th_26)
			__th_28 := alCons(xaR4aR2(1015088128, 0, 0), __th_27)
			__th_29 := alCons([]any{alSym("sub-i"), 3, 3, 16}, __th_28)
			__th_30 := alCons([]any{alSym("cbnz"), 3, ".Lr4m_out"}, __th_29)
			__th_31 := alCons([]any{alSym("add-i"), 31, 31, 48}, __th_30)
			__th_32 := alCons([]any{alSym("movz"), 0, 0, 0}, __th_31)
			__th_33 := alCons([]any{alSym("str-x"), 31, 28, 224}, __th_32)
			return alCons([]any{alSym("ret")}, __th_33)
		}(),
	)
}

// Emit `rt_r4_resample_h_hw(x0=dst16, x1=src, x2=tidx, x3=tw, x4=toff, x5=params) -> x0=0`.
// NEON ch==4 horizontal resampler with exact 64-bit `smlal`/`smlal2` accumulators + deterministic clamp_i32.
// local
func xaR4aResampleHIr(lbl any) any {
	return reverse(
		func() any {
			__th_1 := []any{[]any{alSym("lbl"), lbl}}
			__th_2 := alCons([]any{alSym("sub-i"), 31, 31, 32}, __th_1)
			__th_3 := alCons([]any{alSym("add-i"), 17, 31, 0}, __th_2)
			__th_4 := alCons([]any{alSym("ldr-x"), 6, 5, 0}, __th_3)
			__th_5 := alCons([]any{alSym("ldr-x"), 7, 5, 16}, __th_4)
			__th_6 := alCons([]any{alSym("ldr-x"), 8, 5, 24}, __th_5)
			__th_7 := alCons([]any{alSym("ldr-x"), 9, 5, 32}, __th_6)
			__th_8 := alCons([]any{alSym("movz"), 10, 0, 0}, __th_7)
			__th_9 := alCons([]any{alSym("lbl"), ".Lr4rh_d"}, __th_8)
			__th_10 := alCons([]any{alSym("cmp-r"), 10, 6}, __th_9)
			__th_11 := alCons([]any{alSym("bcond"), "hs", ".Lr4rh_ok"}, __th_10)
			__th_12 := alCons([]any{alSym("ubfm"), 11, 10, 61, 60}, __th_11)
			__th_13 := alCons([]any{alSym("add-r"), 11, 4, 11}, __th_12)
			__th_14 := alCons([]any{alSym("ldr-x"), 12, 11, 0}, __th_13)
			__th_15 := alCons([]any{alSym("ldr-x"), 13, 11, 8}, __th_14)
			__th_16 := alCons([]any{alSym("v-movi0"), 0}, __th_15)
			__th_17 := alCons([]any{alSym("v-movi0"), 1}, __th_16)
			__th_18 := alCons([]any{alSym("lbl"), ".Lr4rh_t"}, __th_17)
			__th_19 := alCons([]any{alSym("cmp-r"), 12, 13}, __th_18)
			__th_20 := alCons([]any{alSym("bcond"), "hs", ".Lr4rh_fin"}, __th_19)
			__th_21 := alCons([]any{alSym("ubfm"), 14, 12, 61, 60}, __th_20)
			__th_22 := alCons([]any{alSym("add-r"), 15, 2, 14}, __th_21)
			__th_23 := alCons([]any{alSym("ldr-x"), 15, 15, 0}, __th_22)
			__th_24 := alCons([]any{alSym("ubfm"), 15, 15, 62, 61}, __th_23)
			__th_25 := alCons([]any{alSym("add-r"), 15, 1, 15}, __th_24)
			__th_26 := alCons(xaR4aR2(3175088128, 2, 15), __th_25)
			__th_27 := alCons(xaR4aR2(789095424, 2, 2), __th_26)
			__th_28 := alCons(xaR4aR2(789619712, 2, 2), __th_27)
			__th_29 := alCons([]any{alSym("add-r"), 15, 3, 14}, __th_28)
			__th_30 := alCons([]any{alSym("ldr-x"), 15, 15, 0}, __th_29)
			__th_31 := alCons(xaR4aR2(1308888064, 3, 15), __th_30)
			__th_32 := alCons(xaR4aR3(245399552, 0, 2, 3), __th_31)
			__th_33 := alCons(xaR4aR3(1319141376, 1, 2, 3), __th_32)
			__th_34 := alCons([]any{alSym("add-i"), 12, 12, 1}, __th_33)
			__th_35 := alCons([]any{alSym("b"), ".Lr4rh_t"}, __th_34)
			__th_36 := alCons([]any{alSym("lbl"), ".Lr4rh_fin"}, __th_35)
			__th_37 := alCons([]any{alSym("str-q"), 0, 31, 0}, __th_36)
			__th_38 := alCons([]any{alSym("str-q"), 1, 31, 16}, __th_37)
			__th_39 := alCons([]any{alSym("movz"), 12, 0, 0}, __th_38)
			__th_40 := alCons([]any{alSym("lbl"), ".Lr4rh_c"}, __th_39)
			__th_41 := alCons([]any{alSym("ubfm"), 14, 12, 61, 60}, __th_40)
			__th_42 := alCons([]any{alSym("add-r"), 14, 17, 14}, __th_41)
			__th_43 := alCons([]any{alSym("ldr-x"), 15, 14, 0}, __th_42)
			__th_44 := alCons([]any{alSym("cbnz"), 7, ".Lr4rh_div"}, __th_43)
			__th_45 := alCons([]any{alSym("add-r"), 15, 15, 8}, __th_44)
			__th_46 := alCons([]any{alSym("asrv"), 15, 15, 9}, __th_45)
			__th_47 := alCons([]any{alSym("b"), ".Lr4rh_cl"}, __th_46)
			__th_48 := alCons([]any{alSym("lbl"), ".Lr4rh_div"}, __th_47)
			__th_49 := alCons([]any{alSym("ubfm"), 15, 15, 56, 55}, __th_48)
			__th_50 := alCons([]any{alSym("add-r"), 15, 15, 8}, __th_49)
			__th_51 := alCons([]any{alSym("udiv"), 15, 15, 9}, __th_50)
			__th_52 := alCons([]any{alSym("lbl"), ".Lr4rh_cl"}, __th_51)
			__th_53 := alCons([]any{alSym("movn"), 16, 0, 0}, __th_52)
			__th_54 := alCons([]any{alSym("ubfm"), 16, 16, 33, 32}, __th_53)
			__th_55 := alCons([]any{alSym("cmp-r"), 15, 16}, __th_54)
			__th_56 := alCons([]any{alSym("bcond"), "ge", ".Lr4rh_hi"}, __th_55)
			__th_57 := alCons([]any{alSym("mov-rr"), 15, 16}, __th_56)
			__th_58 := alCons([]any{alSym("lbl"), ".Lr4rh_hi"}, __th_57)
			__th_59 := alCons([]any{alSym("movz"), 16, 32767, 1}, __th_58)
			__th_60 := alCons([]any{alSym("movk"), 16, 65535, 0}, __th_59)
			__th_61 := alCons([]any{alSym("cmp-r"), 15, 16}, __th_60)
			__th_62 := alCons([]any{alSym("bcond"), "le", ".Lr4rh_st"}, __th_61)
			__th_63 := alCons([]any{alSym("mov-rr"), 15, 16}, __th_62)
			__th_64 := alCons([]any{alSym("lbl"), ".Lr4rh_st"}, __th_63)
			__th_65 := alCons([]any{alSym("ubfm"), 14, 10, 62, 61}, __th_64)
			__th_66 := alCons([]any{alSym("add-r"), 14, 14, 12}, __th_65)
			__th_67 := alCons([]any{alSym("ubfm"), 14, 14, 62, 61}, __th_66)
			__th_68 := alCons([]any{alSym("add-r"), 14, 0, 14}, __th_67)
			__th_69 := alCons([]any{alSym("str-w"), 15, 14, 0}, __th_68)
			__th_70 := alCons([]any{alSym("add-i"), 12, 12, 1}, __th_69)
			__th_71 := alCons([]any{alSym("cmp-i"), 12, 4}, __th_70)
			__th_72 := alCons([]any{alSym("bcond"), "lo", ".Lr4rh_c"}, __th_71)
			__th_73 := alCons([]any{alSym("add-i"), 10, 10, 1}, __th_72)
			__th_74 := alCons([]any{alSym("b"), ".Lr4rh_d"}, __th_73)
			__th_75 := alCons([]any{alSym("lbl"), ".Lr4rh_ok"}, __th_74)
			__th_76 := alCons([]any{alSym("add-i"), 31, 31, 32}, __th_75)
			__th_77 := alCons([]any{alSym("movz"), 0, 0, 0}, __th_76)
			__th_78 := alCons([]any{alSym("str-x"), 31, 28, 224}, __th_77)
			return alCons([]any{alSym("ret")}, __th_78)
		}(),
	)
}

// Emit `rt_r4_resample_v16_hw(x0=dst, x1=hbuf, x2=hstr, x3=tidx, x4=tw, x5=desc) -> x0=0`.
// NEON vertical resampler with exact 64-bit `smlal`/`smlal2` accumulators for all i32 hbuf values.
// local
func xaR4aResampleV16Ir(lbl any) any {
	return reverse(
		func() any {
			__th_1 := []any{[]any{alSym("lbl"), lbl}}
			__th_2 := alCons([]any{alSym("sub-i"), 31, 31, 32}, __th_1)
			__th_3 := alCons([]any{alSym("add-i"), 17, 31, 0}, __th_2)
			__th_4 := alCons([]any{alSym("ldr-x"), 6, 5, 8}, __th_3)
			__th_5 := alCons([]any{alSym("ldr-x"), 7, 5, 32}, __th_4)
			__th_6 := alCons([]any{alSym("ldr-x"), 8, 5, 40}, __th_5)
			__th_7 := alCons([]any{alSym("ldr-x"), 9, 5, 48}, __th_6)
			__th_8 := alCons([]any{alSym("ldr-x"), 10, 5, 56}, __th_7)
			__th_9 := alCons([]any{alSym("movz"), 11, 0, 0}, __th_8)
			__th_10 := alCons([]any{alSym("lbl"), ".Lr4rv_k"}, __th_9)
			__th_11 := alCons([]any{alSym("cmp-r"), 11, 6}, __th_10)
			__th_12 := alCons([]any{alSym("bcond"), "hs", ".Lr4rv_ok"}, __th_11)
			__th_13 := alCons([]any{alSym("ldr-x"), 12, 5, 16}, __th_12)
			__th_14 := alCons([]any{alSym("ldr-x"), 13, 5, 24}, __th_13)
			__th_15 := alCons([]any{alSym("v-movi0"), 0}, __th_14)
			__th_16 := alCons([]any{alSym("v-movi0"), 1}, __th_15)
			__th_17 := alCons([]any{alSym("lbl"), ".Lr4rv_t"}, __th_16)
			__th_18 := alCons([]any{alSym("cmp-r"), 12, 13}, __th_17)
			__th_19 := alCons([]any{alSym("bcond"), "hs", ".Lr4rv_fin"}, __th_18)
			__th_20 := alCons([]any{alSym("ubfm"), 14, 12, 61, 60}, __th_19)
			__th_21 := alCons([]any{alSym("add-r"), 15, 3, 14}, __th_20)
			__th_22 := alCons([]any{alSym("ldr-x"), 15, 15, 0}, __th_21)
			__th_23 := alCons([]any{alSym("sub-r"), 15, 15, 7}, __th_22)
			__th_24 := alCons([]any{alSym("mul"), 15, 15, 2}, __th_23)
			__th_25 := alCons([]any{alSym("add-r"), 15, 15, 11}, __th_24)
			__th_26 := alCons([]any{alSym("ubfm"), 15, 15, 62, 61}, __th_25)
			__th_27 := alCons([]any{alSym("add-r"), 15, 1, 15}, __th_26)
			__th_28 := alCons([]any{alSym("ldr-q"), 2, 15, 0}, __th_27)
			__th_29 := alCons([]any{alSym("add-r"), 15, 4, 14}, __th_28)
			__th_30 := alCons([]any{alSym("ldr-x"), 15, 15, 0}, __th_29)
			__th_31 := alCons(xaR4aR2(1308888064, 3, 15), __th_30)
			__th_32 := alCons(xaR4aR3(245399552, 0, 2, 3), __th_31)
			__th_33 := alCons(xaR4aR3(1319141376, 1, 2, 3), __th_32)
			__th_34 := alCons([]any{alSym("add-i"), 12, 12, 1}, __th_33)
			__th_35 := alCons([]any{alSym("b"), ".Lr4rv_t"}, __th_34)
			__th_36 := alCons([]any{alSym("lbl"), ".Lr4rv_fin"}, __th_35)
			__th_37 := alCons([]any{alSym("str-q"), 0, 31, 0}, __th_36)
			__th_38 := alCons([]any{alSym("str-q"), 1, 31, 16}, __th_37)
			__th_39 := alCons([]any{alSym("movz"), 12, 0, 0}, __th_38)
			__th_40 := alCons([]any{alSym("lbl"), ".Lr4rv_c"}, __th_39)
			__th_41 := alCons([]any{alSym("ubfm"), 14, 12, 61, 60}, __th_40)
			__th_42 := alCons([]any{alSym("add-r"), 14, 17, 14}, __th_41)
			__th_43 := alCons([]any{alSym("ldr-x"), 15, 14, 0}, __th_42)
			__th_44 := alCons([]any{alSym("add-r"), 15, 15, 9}, __th_43)
			__th_45 := alCons([]any{alSym("cbnz"), 8, ".Lr4rv_div"}, __th_44)
			__th_46 := alCons([]any{alSym("asrv"), 15, 15, 10}, __th_45)
			__th_47 := alCons([]any{alSym("b"), ".Lr4rv_cl"}, __th_46)
			__th_48 := alCons([]any{alSym("lbl"), ".Lr4rv_div"}, __th_47)
			__th_49 := alCons([]any{alSym("cmp-i"), 15, 0}, __th_48)
			__th_50 := alCons([]any{alSym("bcond"), "gt", ".Lr4rv_dp"}, __th_49)
			__th_51 := alCons([]any{alSym("movz"), 15, 0, 0}, __th_50)
			__th_52 := alCons([]any{alSym("b"), ".Lr4rv_cl"}, __th_51)
			__th_53 := alCons([]any{alSym("lbl"), ".Lr4rv_dp"}, __th_52)
			__th_54 := alCons([]any{alSym("udiv"), 15, 15, 10}, __th_53)
			__th_55 := alCons([]any{alSym("lbl"), ".Lr4rv_cl"}, __th_54)
			__th_56 := alCons([]any{alSym("cmp-i"), 15, 0}, __th_55)
			__th_57 := alCons([]any{alSym("bcond"), "ge", ".Lr4rv_hi"}, __th_56)
			__th_58 := alCons([]any{alSym("movz"), 15, 0, 0}, __th_57)
			__th_59 := alCons([]any{alSym("lbl"), ".Lr4rv_hi"}, __th_58)
			__th_60 := alCons([]any{alSym("cmp-i"), 15, 255}, __th_59)
			__th_61 := alCons([]any{alSym("bcond"), "le", ".Lr4rv_st"}, __th_60)
			__th_62 := alCons([]any{alSym("movz"), 15, 255, 0}, __th_61)
			__th_63 := alCons([]any{alSym("lbl"), ".Lr4rv_st"}, __th_62)
			__th_64 := alCons([]any{alSym("add-r"), 14, 11, 12}, __th_63)
			__th_65 := alCons([]any{alSym("add-r"), 14, 0, 14}, __th_64)
			__th_66 := alCons([]any{alSym("str-b"), 15, 14, 0}, __th_65)
			__th_67 := alCons([]any{alSym("add-i"), 12, 12, 1}, __th_66)
			__th_68 := alCons([]any{alSym("cmp-i"), 12, 4}, __th_67)
			__th_69 := alCons([]any{alSym("bcond"), "lo", ".Lr4rv_c"}, __th_68)
			__th_70 := alCons([]any{alSym("add-i"), 11, 11, 4}, __th_69)
			__th_71 := alCons([]any{alSym("b"), ".Lr4rv_k"}, __th_70)
			__th_72 := alCons([]any{alSym("lbl"), ".Lr4rv_ok"}, __th_71)
			__th_73 := alCons([]any{alSym("add-i"), 31, 31, 32}, __th_72)
			__th_74 := alCons([]any{alSym("movz"), 0, 0, 0}, __th_73)
			__th_75 := alCons([]any{alSym("str-x"), 31, 28, 224}, __th_74)
			return alCons([]any{alSym("ret")}, __th_75)
		}(),
	)
}

// Dispatch R4 hand-assembled AArch64 NEON `a64-media-hw` routines by name (returns nil if not an R4 leaf).
func xaA64R4MediaLeafIr(fname any, lbl any) any {
	if alEqual(fname, "rt_r4_byte_op_hw") {
		return xaR4aByteOpIr(lbl)
	} else if alEqual(fname, "rt_r4_swizzle4_hw") {
		return xaR4aSwizzle4Ir(lbl)
	} else if alEqual(fname, "rt_r4_deinterleave_hw") {
		return xaR4aDeinterleaveIr(lbl)
	} else if alEqual(fname, "rt_r4_interleave_hw") {
		return xaR4aInterleaveIr(lbl)
	} else if alEqual(fname, "rt_r4_macc_u8_hw") {
		return xaR4aMaccU8Ir(lbl)
	} else if alEqual(fname, "rt_r4_resample_h_hw") {
		return xaR4aResampleHIr(lbl)
	} else if alEqual(fname, "rt_r4_resample_v16_hw") {
		return xaR4aResampleV16Ir(lbl)
	} else {
		return xaA64R5MediaLeafIr(fname, lbl)
	}
}

// Swap an ARMv8 relational condition code for operand-reversed `cmp b, a` (`nil` for non-relational `mi`/`pl`/`vs`/`vc`).
func xaBeA64SwapRelCc(cc any) any {
	if (alEqual(cc, "eq") || alEqual(cc, "e")) {
		return "eq"
	} else if alEqual(cc, "ne") {
		return "ne"
	} else if (alEqual(cc, "lt") || alEqual(cc, "l")) {
		return "gt"
	} else if (alEqual(cc, "gt") || alEqual(cc, "g")) {
		return "lt"
	} else if alEqual(cc, "le") {
		return "ge"
	} else if alEqual(cc, "ge") {
		return "le"
	} else if (alEqual(cc, "lo") || alEqual(cc, "cc") || alEqual(cc, "b")) {
		return "hi"
	} else if (alEqual(cc, "hi") || alEqual(cc, "a")) {
		return "lo"
	} else if (alEqual(cc, "ls") || alEqual(cc, "be")) {
		return "hs"
	} else if (alEqual(cc, "hs") || alEqual(cc, "cs") || alEqual(cc, "ae")) {
		return "ls"
	} else {
		return nil
	}
}

// Fold `(ubfm/sbfm d rn ...) + (cmp-r d other) + <single rel-CC consumer>` -> `(cmp-r-{lsl|lsr|asr} other rn k) + <swapped consumer>`.
func xaBeA64PpFoldShiftCmpL(ins any, i1 any, tail any, lblM any, linM any, flagM any, callUseM any, singleRetP any, rawMvP any) any {
	if ((tail == nil) || (flagM == nil) || (!(alEq(alHead(i1), alSym("cmp-r"))))) {
		return nil
	} else {
		d := nth(1, ins)
		rn := nth(2, ins)
		sk := xaBeA64PeepShiftKind(ins)
		if ((sk == nil) ||
			(!(d < 31)) ||
			(!(rn < 31)) ||
			(!(alEqual(nth(1, i1), d))) ||
			alEqual(nth(2, i1), d) ||
			(!(nth(2, i1) < 31))) {
			return nil
		} else {
			other := nth(2, i1)
			i2 := alHead(tail)
			tail2 := alTail(tail)
			op2 := alHead(i2)
			cop := func() any {
				__xar_case_k := alHead(sk)
				switch __xar_case_k {
				case alSym("lsl"):
					return alSym("cmp-r-lsl")
				case alSym("lsr"):
					return alSym("cmp-r-lsr")
				default:
					return alSym("cmp-r-asr")
				}
			}()
			ncmp := []any{cop, other, rn, alTail(sk)}
			if alEq(op2, alSym("bcond")) {
				scc := xaBeA64SwapRelCc(nth(1, i2))
				tgt := nth(2, i2)
				if ((!(scc == nil)) &&
					alTruthy(xaBeA64PeepFlagsDeadBothP(tail2, tgt, flagM)) &&
					alTruthy(xaBeA64PpDeadAtLblP(d, tgt, lblM, linM)) &&
					alTruthy(xaBeA64PpDeadAfterP(d, tail2, lblM, linM, callUseM, singleRetP, singleRetP, rawMvP, 32))) {
					return alCons([]any{ncmp, []any{alSym("bcond"), scc, tgt}}, tail2)
				} else {
					return nil
				}
			} else if alEq(op2, alSym("cset")) {
				scc := xaBeA64SwapRelCc(nth(2, i2))
				if ((!(scc == nil)) &&
					alTruthy(xaBeA64PeepFlagsDeadNextP(tail2, flagM, 16)) &&
					(alEqual(nth(1, i2), d) ||
						alTruthy(xaBeA64PpDeadAfterP(d, tail2, lblM, linM, callUseM, singleRetP, singleRetP, rawMvP, 32)))) {
					return alCons([]any{ncmp, []any{alSym("cset"), nth(1, i2), scc}}, tail2)
				} else {
					return nil
				}
			} else if (alEq(op2, alSym("csel")) ||
				alEq(op2, alSym("csinc")) ||
				alEq(op2, alSym("csinv")) ||
				alEq(op2, alSym("csneg")) ||
				alEq(op2, alSym("fcsel-d"))) {
				scc := xaBeA64SwapRelCc(nth(4, i2))
				isFp := alEq(op2, alSym("fcsel-d"))
				readsD := ((!alTruthy(isFp)) && (alEqual(nth(2, i2), d) || alEqual(nth(3, i2), d)))
				if ((!(scc == nil)) &&
					(!alTruthy(readsD)) &&
					alTruthy(xaBeA64PeepFlagsDeadNextP(tail2, flagM, 16)) &&
					(((!alTruthy(isFp)) && alEqual(nth(1, i2), d)) ||
						alTruthy(xaBeA64PpDeadAfterP(d, tail2, lblM, linM, callUseM, singleRetP, singleRetP, rawMvP, 32)))) {
					return alCons([]any{ncmp, []any{op2, nth(1, i2), nth(2, i2), nth(3, i2), scc}}, tail2)
				} else {
					return nil
				}
			} else {
				return nil
			}
		}
	}
}

// True when `mid` is a pure non-flag, non-store, non-branch op safe to hoist across `(shift/mul d r1 [r2])`.
// local
func xaBeA64PpG1SinkMidP(mid any, d any, r1 any, r2 any) any {
	op := alHead(mid)
	return alAnd(
		func() any {
			__xar_case_k := op
			switch __xar_case_k {
			case alSym("movz"), alSym("movn"), alSym("mov-rr"), alSym("add-i"), alSym("sub-i"), alSym("add-i12"), alSym("sub-i12"), alSym("add-r"), alSym("sub-r"), alSym("and-r"), alSym("bic-r"), alSym("orr-r"), alSym("eor-r"), alSym("orn-r"), alSym("and-bm"), alSym("and-bm0"), alSym("orr-bm"), alSym("orr-bm0"), alSym("eor-bm"), alSym("eor-bm0"), alSym("ubfm"), alSym("sbfm"), alSym("neg-r"), alSym("mvn-r"), alSym("mul"), alSym("lslv"), alSym("lsrv"), alSym("asrv"), alSym("ror-i32"), alSym("ror-i64"), alSym("ldr-x"), alSym("ldur-x"), alSym("ldr-w"), alSym("ldur-w"), alSym("ldrsw-x"), alSym("ldursw-x"), alSym("ldr-h"), alSym("ldur-h"), alSym("ldrsh-x"), alSym("ldursh-x"), alSym("ldr-b"), alSym("ldur-b"), alSym("ldrsb-x"), alSym("ldursb-x"), alSym("ldr-d"), alSym("ldur-d"), alSym("ldr-s"), alSym("ldur-s"), alSym("ldr-q"), alSym("ldur-q"), alSym("ldr-rx"), alSym("ldr-rw"), alSym("ldrsw-rx"), alSym("ldr-rh"), alSym("ldrsh-rx"), alSym("ldr-rb"), alSym("ldrsb-rx"):
				return true
			default:
				return nil
			}
		}(),
		func() any {
			return func() any {
				ud := xaBeA64PeepLiveUd(mid, 0, 0, nil)
				if (ud == 536870911) {
					return nil
				} else {
					u := (ud & 536870911)
					df := alShr(ud, 29)
					return (((u & alWrap(alShl(1, d))) == 0) &&
						((df & alWrap(alShl(1, d))) == 0) &&
						((df & alWrap(alShl(1, r1))) == 0) &&
						((r2 < 0) || ((df & alWrap(alShl(1, r2))) == 0)))
				}
			}()
		},
	)
}

// Fold `(mul d ma mb)` + `(add-r/sub-r ...)` into 1-insn `(madd/msub ...)` when `d` is overwritten or dead.
func xaBeA64PpFoldMulOne(ins any, i1 any, tail any, lblM any, linM any, callUseM any, singleRetP any, rawMvP any) any {
	if (!(alEq(alHead(ins), alSym("mul")) &&
		(alEq(alHead(i1), alSym("add-r")) || alEq(alHead(i1), alSym("sub-r"))) &&
		(nth(1, ins) < 31) &&
		(nth(2, ins) < 31) &&
		(nth(3, ins) < 31) &&
		(nth(1, i1) < 31) &&
		(nth(2, i1) < 31) &&
		(nth(3, i1) < 31) &&
		(alEqual(nth(1, i1), nth(1, ins)) ||
			alTruthy(xaBeA64PpDeadAfterP(nth(1, ins), tail, lblM, linM, callUseM, singleRetP, singleRetP, rawMvP, 32))))) {
		return nil
	} else {
		d := nth(1, ins)
		ma := nth(2, ins)
		mb := nth(3, ins)
		dst := nth(1, i1)
		x := nth(2, i1)
		y := nth(3, i1)
		if (alEq(alHead(i1), alSym("add-r")) && (x == d) && (!(y == d))) {
			return alCons([]any{alSym("madd"), dst, ma, mb, y}, tail)
		} else if (alEq(alHead(i1), alSym("add-r")) && (y == d) && (!(x == d))) {
			return alCons([]any{alSym("madd"), dst, ma, mb, x}, tail)
		} else if (alEq(alHead(i1), alSym("sub-r")) && (y == d) && (!(x == d))) {
			return alCons([]any{alSym("msub"), dst, ma, mb, x}, tail)
		} else {
			return nil
		}
	}
}

// Fold `(mov-rr r s)` into register-offset load OR store `(ldr/str-r* rt rn rm sb)` when `r` is overwritten or dead.
func xaBeA64PpFoldMovMemrx(r any, s any, i1 any, tail any, lblM any, linM any, callUseM any, singleRetP any, rawMvP any) any {
	op1 := alHead(i1)
	if alTruthy(func() any {
		__xar_case_k := op1
		switch __xar_case_k {
		case alSym("ldr-rx"), alSym("ldr-rw"), alSym("ldrsw-rx"), alSym("ldr-rh"), alSym("ldrsh-rx"), alSym("ldr-rb"), alSym("ldrsb-rx"):
			return true
		default:
			return nil
		}
	}()) {
		rt := nth(1, i1)
		rn := nth(2, i1)
		rm := nth(3, i1)
		sb := nth(4, i1)
		if (((rn == r) || (rm == r)) &&
			((rt == r) ||
				alTruthy(xaBeA64PpDeadAfterP(r, tail, lblM, linM, callUseM, singleRetP, singleRetP, rawMvP, 32)))) {
			return alCons([]any{
				op1,
				rt,
				func() any { if (rn == r) { return s }; return rn }(),
				func() any { if (rm == r) { return s }; return rm }(),
				sb,
			}, tail)
		} else {
			return nil
		}
	} else if alTruthy(func() any {
		__xar_case_k := op1
		switch __xar_case_k {
		case alSym("str-rx"), alSym("str-rw"), alSym("str-rh"), alSym("str-rb"):
			return true
		default:
			return nil
		}
	}()) {
		rt := nth(1, i1)
		rn := nth(2, i1)
		rm := nth(3, i1)
		sb := nth(4, i1)
		if (((rt == r) || (rn == r) || (rm == r)) &&
			alTruthy(xaBeA64PpDeadAfterP(r, tail, lblM, linM, callUseM, singleRetP, singleRetP, rawMvP, 32))) {
			return alCons([]any{
				op1,
				func() any { if (rt == r) { return s }; return rt }(),
				func() any { if (rn == r) { return s }; return rn }(),
				func() any { if (rm == r) { return s }; return rm }(),
				sb,
			}, tail)
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Single-instruction Wave-2 extensions for `xa-be-a64-pp-ext-rule`: single-bit `and-bm + cbz/cbnz -> tbz/tbnz`,
// all-width `movz 0 + str* -> str* xzr/wzr`, and `movz 0 + cmp-r/eor-bm`.
func xaBeA64PpExtRuleW2(ins any, i1 any, tail any, lblM any, linM any, callUseM any, singleRetP any, rawMvP any) any {
	op := alHead(ins)
	op1 := alHead(i1)
	if (alEq(op, alSym("and-bm")) &&
		alEqual(nth(4, ins), 0) &&
		(nth(1, ins) < 31) &&
		(nth(2, ins) < 31) &&
		(alEq(op1, alSym("cbz")) || alEq(op1, alSym("cbnz"))) &&
		alEqual(nth(1, i1), nth(1, ins)) &&
		alTruthy(xaBeA64PpDeadAtLblP(nth(1, ins), nth(2, i1), lblM, linM)) &&
		alTruthy(xaBeA64PpDeadAfterP(nth(1, ins), tail, lblM, linM, callUseM, singleRetP, singleRetP, rawMvP, 32))) {
		bit := (alWrap((64 - nth(3, ins))) & 63)
		return alCons([]any{
			func() any { if alEq(op1, alSym("cbnz")) { return alSym("tbnz") }; return alSym("tbz") }(),
			nth(2, ins),
			bit,
			nth(2, i1),
		}, tail)
	} else if (alEq(op, alSym("movz")) &&
		alEqual(nth(2, ins), 0) &&
		alEqual(nth(3, ins), 0) &&
		(nth(1, ins) < 29) &&
		alTruthy(func() any {
			__xar_case_k := op1
			switch __xar_case_k {
			case alSym("str-x"), alSym("stur-x"), alSym("str-w"), alSym("stur-w"), alSym("str-h"), alSym("stur-h"), alSym("str-b"), alSym("stur-b"):
				return true
			default:
				return nil
			}
		}()) &&
		alEqual(nth(1, i1), nth(1, ins)) &&
		(!(alEqual(nth(2, i1), nth(1, ins)))) &&
		alTruthy(xaBeA64PpDeadAfterP(nth(1, ins), tail, lblM, linM, callUseM, singleRetP, singleRetP, rawMvP, 32))) {
		return alCons([]any{op1, 31, nth(2, i1), nth(3, i1)}, tail)
	} else if (alEq(op, alSym("movz")) &&
		alEqual(nth(2, ins), 0) &&
		alEqual(nth(3, ins), 0) &&
		(nth(1, ins) < 29) &&
		alTruthy(func() any {
			__xar_case_k := op1
			switch __xar_case_k {
			case alSym("str-rx"), alSym("str-rw"), alSym("str-rh"), alSym("str-rb"):
				return true
			default:
				return nil
			}
		}()) &&
		alEqual(nth(1, i1), nth(1, ins)) &&
		(!(alEqual(nth(2, i1), nth(1, ins)))) &&
		(!(alEqual(nth(3, i1), nth(1, ins)))) &&
		alTruthy(xaBeA64PpDeadAfterP(nth(1, ins), tail, lblM, linM, callUseM, singleRetP, singleRetP, rawMvP, 32))) {
		return alCons([]any{op1, 31, nth(2, i1), nth(3, i1), nth(4, i1)}, tail)
	} else if (alEq(op, alSym("movz")) &&
		alEqual(nth(2, ins), 0) &&
		alEqual(nth(3, ins), 0) &&
		(nth(1, ins) < 29) &&
		alEq(op1, alSym("cmp-r")) &&
		alEqual(nth(2, i1), nth(1, ins)) &&
		(!(alEqual(nth(1, i1), nth(1, ins)))) &&
		(nth(1, i1) < 31) &&
		alTruthy(xaBeA64PpDeadAfterP(nth(1, ins), tail, lblM, linM, callUseM, singleRetP, singleRetP, rawMvP, 32))) {
		return alCons([]any{alSym("cmp-i"), nth(1, i1), 0}, tail)
	} else if (alEq(op, alSym("movz")) &&
		alEqual(nth(2, ins), 0) &&
		alEqual(nth(3, ins), 0) &&
		(nth(1, ins) < 29) &&
		(alEq(op1, alSym("eor-bm")) || alEq(op1, alSym("eor-bm0"))) &&
		alEqual(nth(2, i1), nth(1, ins)) &&
		(nth(1, i1) < 29) &&
		(alEqual(nth(1, i1), nth(1, ins)) ||
			alTruthy(xaBeA64PpDeadAfterP(nth(1, ins), tail, lblM, linM, callUseM, singleRetP, singleRetP, rawMvP, 32)))) {
		return alCons([]any{
			func() any { if alEq(op1, alSym("eor-bm")) { return alSym("orr-bm") }; return alSym("orr-bm0") }(),
			nth(1, i1),
			31,
			nth(3, i1),
			nth(4, i1),
		}, tail)
	} else {
		return nil
	}
}

// Fold `(cset c cc); <0..2 flag-preserving ops not touching c>; (add-r dst a b)` (where a or b == c) -> `<ops>; (csinc dst other other (inv cc))`.
// local
func xaBeA64PpFoldCsetAdd(c any, cc any, xs any, mids any, rem any, lblM any, linM any, callUseM any, singleRetP any, rawMvP any) any {
	if (xs == nil) {
		return nil
	} else {
		i0 := alHead(xs)
		tail := alTail(xs)
		if (alEq(alHead(i0), alSym("add-r")) &&
			(nth(1, i0) < 31) &&
			(nth(2, i0) < 31) &&
			(nth(3, i0) < 31) &&
			((nth(2, i0) == c) || (nth(3, i0) == c))) {
			dst := nth(1, i0)
			a := nth(2, i0)
			b := nth(3, i0)
			other := func() any {
				if ((b == c) && (!(a == c))) {
					return a
				} else if ((a == c) && (!(b == c))) {
					return b
				} else {
					return -1
				}
			}()
			if ((other >= 0) &&
				((dst == c) ||
					alTruthy(xaBeA64PpDeadAfterP(c, tail, lblM, linM, callUseM, singleRetP, singleRetP, rawMvP, 32)))) {
				return alCons(xaAppendFast(
					reverse(mids),
					[]any{[]any{alSym("csinc"), dst, other, other, xaBeA64InvertCc(cc)}},
				), tail)
			} else {
				return nil
			}
		} else if ((rem > 0) && alTruthy(xaBeA64PpG1SinkMidP(i0, c, c, -1))) {
			return xaBeA64PpFoldCsetAdd(
				c,
				cc,
				tail,
				alCons(i0, mids),
				alWrap((rem - 1)),
				lblM,
				linM,
				callUseM,
				singleRetP,
				rawMvP,
			)
		} else {
			return nil
		}
	}
}

// Multi-instruction Wave-2 post-peephole fusions: left-operand shifted `cmp`, gap-1 `shift/mul/mov-rr`, and `cset..add -> csinc`.
// Returns `(out-xs . tail)` (strictly shorter than consumed input) or nil.
func xaBeA64PpExtMulti(ins any, r1 any, lblM any, linM any, flagM any, callUseM any, singleRetP any, rawMvP any) any {
	if (r1 == nil) {
		return nil
	} else {
		op := alHead(ins)
		i1 := alHead(r1)
		tail := alTail(r1)
		if (alEq(op, alSym("cset")) && (nth(1, ins) < 29) && (xaBeA64CcCode(nth(2, ins)) < 14)) {
			return xaBeA64PpFoldCsetAdd(
				nth(1, ins),
				nth(2, ins),
				r1,
				nil,
				2,
				lblM,
				linM,
				callUseM,
				singleRetP,
				rawMvP,
			)
		} else if (alEq(op, alSym("ubfm")) || alEq(op, alSym("sbfm"))) {
			cl := xaBeA64PpFoldShiftCmpL(ins, i1, tail, lblM, linM, flagM, callUseM, singleRetP, rawMvP)
			if (!(cl == nil)) {
				return cl
			} else if (pairp(tail) &&
				(nth(1, ins) < 29) &&
				(nth(2, ins) < 29) &&
				(!(xaBeA64PeepShiftKind(ins) == nil)) &&
				alTruthy(xaBeA64PpG1SinkMidP(i1, nth(1, ins), nth(2, ins), -1))) {
				f1 := xaBeA64PpFoldShiftPub(ins, alHead(tail), alTail(tail), lblM, linM, callUseM, singleRetP, rawMvP)
				if (!(f1 == nil)) {
					return alCons([]any{i1, alHead(f1)}, alTail(f1))
				} else {
					f2 := xaBeA64PpFoldShiftCmpL(
						ins,
						alHead(tail),
						alTail(tail),
						lblM,
						linM,
						flagM,
						callUseM,
						singleRetP,
						rawMvP,
					)
					if (!(f2 == nil)) {
						return alCons(alCons(i1, alHead(f2)), alTail(f2))
					} else {
						return nil
					}
				}
			} else {
				return nil
			}
		} else if (alEq(op, alSym("mul")) &&
			pairp(tail) &&
			(nth(1, ins) < 29) &&
			(nth(2, ins) < 29) &&
			(nth(3, ins) < 29) &&
			alTruthy(xaBeA64PpG1SinkMidP(i1, nth(1, ins), nth(2, ins), nth(3, ins)))) {
			fm := xaBeA64PpFoldMulOne(ins, alHead(tail), alTail(tail), lblM, linM, callUseM, singleRetP, rawMvP)
			if (!(fm == nil)) {
				return alCons([]any{i1, alHead(fm)}, alTail(fm))
			} else {
				return nil
			}
		} else if (alEq(op, alSym("mov-rr")) &&
			pairp(tail) &&
			(nth(1, ins) < 29) &&
			(nth(2, ins) < 29) &&
			(!(nth(1, ins) == nth(2, ins))) &&
			alTruthy(xaBeA64PpG1SinkMidP(i1, nth(1, ins), nth(2, ins), -1))) {
			fm := xaBeA64PpFoldMovMemrx(
				nth(1, ins),
				nth(2, ins),
				alHead(tail),
				alTail(tail),
				lblM,
				linM,
				callUseM,
				singleRetP,
				rawMvP,
			)
			if (!(fm == nil)) {
				return alCons([]any{i1, alHead(fm)}, alTail(fm))
			} else {
				return nil
			}
		} else {
			return nil
		}
	}
}

// Fast intra-block reverse/duplicate copy cleanup (`mov A, B; mov B, A` -> `mov A, B`, `mov A, A` -> drop).
// local
func xaBeA64PpCleanRevMovLoop(xs any, prevD any, prevS any, acc any, chg any) any {
	if (xs == nil) {
		if alTruthy(chg) {
			return reverse(acc)
		} else {
			return nil
		}
	} else {
		ins := alHead(xs)
		if (alEq(alHead(ins), alSym("mov-rr")) && (nth(1, ins) < 31) && (nth(2, ins) < 31)) {
			d := nth(1, ins)
			s := nth(2, ins)
			if (d == s) {
				return xaBeA64PpCleanRevMovLoop(alTail(xs), prevD, prevS, acc, true)
			} else if ((prevD >= 0) && (((d == prevS) && (s == prevD)) || ((d == prevD) && (s == prevS)))) {
				return xaBeA64PpCleanRevMovLoop(alTail(xs), prevD, prevS, acc, true)
			} else {
				return xaBeA64PpCleanRevMovLoop(alTail(xs), d, s, alCons(ins, acc), chg)
			}
		} else {
			return xaBeA64PpCleanRevMovLoop(alTail(xs), -1, -1, alCons(ins, acc), chg)
		}
	}
}

// Clean trivial redundant/reverse `mov-rr` pairs exposed by frame-reload forwarding (returns `xs` eq-identical if unchanged).
func xaBeA64PpCleanRevMov(xs any) any {
	r := xaBeA64PpCleanRevMovLoop(xs, -1, -1, nil, nil)
	if (r == nil) {
		return xs
	} else {
		return r
	}
}

// Gap-1 `ldp` load pairing: `(ldr/ldur r0 b o0); mid; (ldr/ldur r2 b o2)` -> `(ldp-off rlo rhi b q); mid`, or nil.
func xaBeA64PpGap1Load(xs any, fpOnly any, safeMin any) any {
	if (!(pairp(xs) && pairp(alTail(xs)) && pairp(alTail(alTail(xs))))) {
		return nil
	} else {
		i0 := nth(0, xs)
		i1 := nth(1, xs)
		i2 := nth(2, xs)
		tail := alTail(alTail(alTail(xs)))
		m0 := xaBeA64PeepMemInfo(i0)
		m2 := xaBeA64PeepMemInfo(i2)
		if (!((!(m0 == nil)) &&
			(!(m2 == nil)) &&
			alEq(nth(0, m0), alSym("x")) &&
			alEq(nth(0, m2), alSym("x")) &&
			alTruthy(nth(1, m0)) &&
			alTruthy(nth(1, m2)) &&
			(nth(3, m0) == nth(3, m2)))) {
			return nil
		} else {
			r0 := nth(2, m0)
			r2 := nth(2, m2)
			b := nth(3, m0)
			o0 := nth(4, m0)
			o2 := nth(4, m2)
			fwd := (o2 == alWrap((o0 + 8)))
			rev := ((!alTruthy(fwd)) && (o0 == alWrap((o2 + 8))))
			lo := func() any { if alTruthy(fwd) { return o0 }; return o2 }()
			okAl := alAnd(alOr(fwd, func() any { return rev }), func() any { return ((lo & 7) == 0) })
			q := func() any { if alTruthy(okAl) { return alDiv(lo, 8) }; return 999 }()
			midOk := alAnd(
				okAl,
				func() any {
					return alAnd(
						(q >= -64),
						func() any {
							return alAnd(
								(q <= 63),
								func() any {
									return alAnd(
										((!alTruthy(fpOnly)) || (b == 29)),
										func() any {
											return alAnd(
												(!(r0 == r2)),
												func() any {
													return alAnd(
														(r0 < 29),
														func() any {
															return alAnd(
																(r2 < 29),
																func() any {
																	return alAnd(
																		(b < 30),
																		func() any {
																			return alAnd(
																				(!(b == 16)),
																				func() any {
																					return alAnd(
																						(!(b == 17)),
																						func() any {
																							return alAnd(
																								(!(r0 == b)),
																								func() any {
																									return alAnd(
																										(!(r2 == b)),
																										func() any {
																											return alOr(
																												xaBeA64PeepPureRegMidP(i1),
																												func() any {
																													return alAnd(
																														(b == 29),
																														func() any {
																															return alAnd(
																																(lo >= safeMin),
																																func() any {
																																	return alAnd(
																																		(lo < -16),
																																		func() any {
																																			return alAnd(
																																				func() any {
																																					__xar_case_k := alHead(i1)
																																					switch __xar_case_k {
																																					case alSym("str-x"), alSym("stur-x"), alSym("str-w"), alSym("stur-w"), alSym("str-h"), alSym("stur-h"), alSym("str-b"), alSym("stur-b"):
																																						return true
																																					default:
																																						return nil
																																					}
																																				}(),
																																				func() any {
																																					return ((nth(2, i1) < 29) && (!(nth(2, i1) == 16)) && (!(nth(2, i1) == 17)))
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
				},
			)
			if (!alTruthy(midOk)) {
				return nil
			} else {
				ud := xaBeA64PeepLiveUd(i1, 0, 0, nil)
				if (ud == 536870911) {
					return nil
				} else {
					u := (ud & 536870911)
					df0 := alShr(ud, 29)
					df := func() any { if (alEq(alHead(i1), alSym("movk")) && (nth(1, i1) < 29)) { return (df0 | alWrap(alShl(1, nth(1, i1)))) }; return df0 }()
					if (((u & alWrap(alShl(1, r2))) == 0) &&
						((df & alWrap(alShl(1, r2))) == 0) &&
						((df & alWrap(alShl(1, b))) == 0)) {
						rlo := func() any { if alTruthy(fwd) { return r0 }; return r2 }()
						rhi := func() any { if alTruthy(fwd) { return r2 }; return r0 }()
						return alCons(tail, []any{[]any{alSym("ldp-off"), rlo, rhi, b, q}, i1})
					} else {
						return nil
					}
				}
			}
		}
	}
}

// Scan up to `rem` straight-line prologue ops for an overwriting `(stur-x/str-x rNew 29 o1|o2)` after `(stp-off rA rB 29 q)`.
// local
func xaBeA64DfpScan(xs any, o1 any, o2 any, wmask any, seen any, rem any, prev any) any {
	if ((xs == nil) || (rem <= 0)) {
		return nil
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		if ((alEq(op, alSym("stur-x")) || alEq(op, alSym("str-x"))) && alEqual(nth(2, ins), 29)) {
			rv := nth(1, ins)
			off := nth(3, ins)
			if (!((off & 7) == 0)) {
				return nil
			} else if (((off == o1) || (off == o2)) &&
				(alGet(seen, off) == nil) &&
				(rv < 29) &&
				(!(rv == 16)) &&
				(!(rv == 17)) &&
				((wmask & alWrap(alShl(1, rv))) == 0)) {
				return []any{off, rv, xaRevPrepend(prev, alTail(xs))}
			} else {
				return xaBeA64DfpScan(
					alTail(xs),
					o1,
					o2,
					wmask,
					alPut(seen, off, true),
					alWrap((rem - 1)),
					alCons(ins, prev),
				)
			}
		} else if (alEq(op, alSym("stp-off")) && alEqual(nth(3, ins), 29)) {
			s1 := alWrap((nth(4, ins) * 8))
			return xaBeA64DfpScan(
				alTail(xs),
				o1,
				o2,
				wmask,
				alPut(alPut(seen, s1, true), alWrap((s1 + 8)), true),
				alWrap((rem - 1)),
				alCons(ins, prev),
			)
		} else if (alEq(op, alSym("mov-rr")) && (nth(1, ins) < 29) && (nth(2, ins) < 31)) {
			return xaBeA64DfpScan(
				alTail(xs),
				o1,
				o2,
				(wmask | alWrap(alShl(1, nth(1, ins)))),
				seen,
				alWrap((rem - 1)),
				alCons(ins, prev),
			)
		} else {
			return nil
		}
	}
}

// Fold dead prologue `nil`-slot stores strictly within the initial frame setup (after `stp-pre 29 30 31 -2; mov-rr 29 31`,
// stopping permanently at the first call/branch/label so post-call `[A-CSP]` GC-slot nil scrubs are NEVER altered).
// local
func xaBeA64DfpLoop(xs any, safeMin any, mode any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else if (mode == 2) {
		return xaRevPrepend(acc, xs)
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		if (mode == 0) {
			if (alEq(op, alSym("stp-pre")) &&
				alEqual(nth(1, ins), 29) &&
				alEqual(nth(2, ins), 30) &&
				alEqual(nth(3, ins), 31) &&
				pairp(alTail(xs)) &&
				alEqual(alHead(alTail(xs)), []any{alSym("mov-rr"), 29, 31})) {
				return xaBeA64DfpLoop(alTail(alTail(xs)), safeMin, 1, alCons(alHead(alTail(xs)), alCons(ins, acc)))
			} else {
				return xaBeA64DfpLoop(alTail(xs), safeMin, 0, alCons(ins, acc))
			}
		} else if alTruthy(func() any {
			__xar_case_k := op
			switch __xar_case_k {
			case alSym("bl"), alSym("blr"), alSym("svc"), alSym("lbl"), alSym("b"), alSym("b-far"), alSym("bcond"), alSym("bcond-far"), alSym("cbz"), alSym("cbnz"), alSym("tbz"), alSym("tbnz"), alSym("br"), alSym("ret"), alSym("brk"):
				return true
			default:
				return nil
			}
		}()) {
			return xaRevPrepend(acc, xs)
		} else if (alEq(op, alSym("stp-off")) && alEqual(nth(3, ins), 29)) {
			ra := nth(1, ins)
			rb := nth(2, ins)
			q := nth(4, ins)
			o1 := alWrap((q * 8))
			o2 := alWrap((o1 + 8))
			c1 := ((ra == 16) && (o1 >= safeMin) && (o1 < -16))
			c2 := ((rb == 16) && (o2 >= safeMin) && (o2 < -16))
			if (!(alTruthy(c1) || alTruthy(c2))) {
				return xaBeA64DfpLoop(alTail(xs), safeMin, 1, alCons(ins, acc))
			} else {
				m := xaBeA64DfpScan(
					alTail(xs),
					func() any { if alTruthy(c1) { return o1 }; return 999999 }(),
					func() any { if alTruthy(c2) { return o2 }; return 999999 }(),
					0,
					map[any]any{},
					10,
					nil,
				)
				if (m == nil) {
					return xaBeA64DfpLoop(alTail(xs), safeMin, 1, alCons(ins, acc))
				} else {
					mo := nth(0, m)
					rv := nth(1, m)
					nins := []any{
						alSym("stp-off"),
						func() any { if (mo == o1) { return rv }; return ra }(),
						func() any { if (mo == o2) { return rv }; return rb }(),
						29,
						q,
					}
					return xaBeA64DfpLoop(alCons(nins, nth(2, m)), safeMin, 1, acc)
				}
			}
		} else {
			return xaBeA64DfpLoop(alTail(xs), safeMin, 1, alCons(ins, acc))
		}
	}
}

// Run entry-prologue-only dead private frame-slot `nil`-store folding when `safe-min < -16` (preserves all post-call `[A-CSP]` scrubs).
func xaBeA64PpFoldDeadFpSt(xs any, safeMin any) any {
	if (safeMin >= -16) {
		return xs
	} else {
		return xaBeA64DfpLoop(xs, safeMin, 0, nil)
	}
}

// Build `lbl -> list-of-jump-indices` map across IR vector `v[0..n)`.
func xaBeA64CdJsrc(v any, i any, n any, m any) any {
	if (i >= n) {
		return m
	} else {
		tgt := xaBeA64LhJmpTgt(alVecRef(v, i))
		return xaBeA64CdJsrc(
			v,
			alWrap((i + 1)),
			n,
			func() any { if (tgt == nil) { return m }; return alPut(m, tgt, alCons(i, func() any { if alHas(m, tgt) { return alGet(m, tgt) }; return nil }())) }(),
		)
	}
}

// True when instruction `ins` is a pure non-call, non-store op allowed inside a cold negative-index adjustment block.
// local
func xaBeA64CdOpOkP(ins any) any {
	__xar_case_k := alHead(ins)
	switch __xar_case_k {
	case alSym("add-r"), alSym("sub-r"), alSym("add-i"), alSym("sub-i"), alSym("cmp-r"), alSym("cmp-i"), alSym("cmn-i"), alSym("mov-rr"), alSym("ubfm"), alSym("sbfm"), alSym("and-bm"), alSym("and-bm0"), alSym("orr-bm"), alSym("orr-bm0"), alSym("movz"), alSym("movn"):
		return true
	default:
		return nil
	}
}

// True when instruction `ins` is an unconditional terminator preventing fallthrough into the following label.
// local
func xaBeA64CdUncondP(ins any) any {
	__xar_case_k := alHead(ins)
	switch __xar_case_k {
	case alSym("b"), alSym("b-far"), alSym("ret"), alSym("br"), alSym("brk"):
		return true
	default:
		return nil
	}
}

// Walk backward from `k` (up to `rem` steps) to find the opening `(lbl clbl)` of a pure cold side-block, accumulating `(use . def)`.
// local
func xaBeA64CdScanBack(v any, k any, rem any, uM any, dM any) any {
	if ((k < 0) || (rem <= 0)) {
		return nil
	} else if alEq(alHead(alVecRef(v, k)), alSym("lbl")) {
		if ((k > 0) && alTruthy(xaBeA64CdUncondP(alVecRef(v, alWrap((k - 1)))))) {
			return []any{alHead(alTail(alVecRef(v, k))), uM, dM}
		} else {
			return nil
		}
	} else if alTruthy(xaBeA64CdOpOkP(alVecRef(v, k))) {
		ud := xaBeA64PeepLiveUd(alVecRef(v, k), 0, 0, nil)
		if (ud == 536870911) {
			return nil
		} else {
			return xaBeA64CdScanBack(
				v,
				alWrap((k - 1)),
				alWrap((rem - 1)),
				(uM | (ud & 536870911)),
				(dM | alShr(ud, 29)),
			)
		}
	} else {
		return nil
	}
}

// Verify external jump `j` targeting `ret-pos` in `[in-s..in-e]` is a single-entry pure cold diamond entered strictly
// from `[in-s..src-hi]`. Returns `(list use-m def-m ft-tgt)` or nil.
func xaBeA64ColdDiamInfo(v any, j any, n any, inS any, srcHi any, jcnt any, jsrc any) any {
	jins := alVecRef(v, j)
	jud := xaBeA64PeepLiveUd(jins, 0, 0, nil)
	sb := func() any { if (jud == 536870911) { return nil }; return xaBeA64CdScanBack(v, alWrap((j - 1)), 8, (jud & 536870911), alShr(jud, 29)) }()
	if (sb == nil) {
		return nil
	} else {
		clbl := nth(0, sb)
		srcs := func() any { if alHas(jsrc, clbl) { return alGet(jsrc, clbl) }; return nil }()
		if (!(alHas(jcnt, clbl) &&
			(alGet(jcnt, clbl) == 1) &&
			pairp(srcs) &&
			(alTail(srcs) == nil) &&
			(alHead(srcs) >= inS) &&
			(alHead(srcs) <= srcHi))) {
			return nil
		} else {
			jop := alHead(jins)
			if alEq(jop, alSym("b")) {
				return []any{nth(1, sb), nth(2, sb), nil}
			} else if ((alWrap((j + 1)) < n) && alEq(alHead(alVecRef(v, alWrap((j + 1)))), alSym("b"))) {
				return []any{nth(1, sb), nth(2, sb), alHead(alTail(alVecRef(v, alWrap((j + 1)))))}
			} else if ((alWrap((j + 2)) < n) &&
				alEq(alHead(alVecRef(v, alWrap((j + 1)))), alSym("bl")) &&
				alTruthy(xaBeA64AbTrapP(alHead(alTail(alVecRef(v, alWrap((j + 1))))))) &&
				alEq(alHead(alVecRef(v, alWrap((j + 2)))), alSym("brk"))) {
				return []any{nth(1, sb), nth(2, sb), nil}
			} else {
				return nil
			}
		}
	}
}

// Verify every jump in `js` targeting a label inside `[in-s..in-e]` is either internal or a valid pure cold diamond.
// Returns `(list extra-use extra-def extra-ex-m)` or nil.
func xaBeA64CdCheckJumps(v any, js any, n any, inS any, inE any, srcHi any, jcnt any, jsrc any, lblM any, linM any, eu any, ed any, ex any) any {
	if (js == nil) {
		return []any{eu, ed, ex}
	} else {
		j := alHead(js)
		if ((j >= inS) && (j <= inE)) {
			return xaBeA64CdCheckJumps(v, alTail(js), n, inS, inE, srcHi, jcnt, jsrc, lblM, linM, eu, ed, ex)
		} else {
			ci := xaBeA64ColdDiamInfo(v, j, n, inS, srcHi, jcnt, jsrc)
			if (ci == nil) {
				return nil
			} else {
				et := nth(2, ci)
				return xaBeA64CdCheckJumps(
					v,
					alTail(js),
					n,
					inS,
					inE,
					srcHi,
					jcnt,
					jsrc,
					lblM,
					linM,
					(eu | nth(0, ci)),
					(ed | nth(1, ci)),
					func() any { if (et == nil) { return ex }; return (ex | xaBeA64LhLiveAt(et, lblM, linM)) }(),
				)
			}
		}
	}
}

// Verify every label in `llist` inside `[h..be]` receives jumps ONLY from `[h..be]` or valid pure cold diamonds.
func xaBeA64LhCheckEntries(v any, llist any, n any, h any, be any, jcnt any, jsrc any, lblM any, linM any, eu any, ed any, ex any) any {
	if (llist == nil) {
		return []any{eu, ed, ex}
	} else {
		l := alHead(llist)
		js := func() any { if alHas(jsrc, l) { return alGet(jsrc, l) }; return nil }()
		r := xaBeA64CdCheckJumps(v, js, n, h, be, be, jcnt, jsrc, lblM, linM, eu, ed, ex)
		if (r == nil) {
			return nil
		} else {
			return xaBeA64LhCheckEntries(
				v,
				alTail(llist),
				n,
				h,
				be,
				jcnt,
				jsrc,
				lblM,
				linM,
				nth(0, r),
				nth(1, r),
				nth(2, r),
			)
		}
	}
}

// True when instruction `ins` terminates a call-free segment (allows `lbl` when verified as a cold diamond).
// local
func xaBeA64SbBarrierP(ins any) any {
	__xar_case_k := alHead(ins)
	switch __xar_case_k {
	case alSym("bl"), alSym("blr"), alSym("svc"), alSym("b"), alSym("b-far"), alSym("br"), alSym("ret"), alSym("brk"), alSym("stp-pre"), alSym("ldp-post"), alSym("adr-lbl"), alSym("adr-lbl-add"), alSym("adr-ldr-x"), alSym("adr-str-x"):
		return true
	default:
		return nil
	}
}

// Compute OR of all `use|def` GPR masks and non-diamond conditional-branch target live-in masks across `v[i..end]`,
// including cold-diamond `use|def|exit` masks for any verified cold-diamond `(lbl ...)` inside `[i..end]`.
// local
func xaBeA64SbBusy(v any, i any, end any, n any, segS any, jcnt any, jsrc any, lblM any, linM any, mask any) any {
	if (i > end) {
		return mask
	} else {
		ins := alVecRef(v, i)
		if alEq(alHead(ins), alSym("lbl")) {
			l := alHead(alTail(ins))
			js := func() any { if alHas(jsrc, l) { return alGet(jsrc, l) }; return nil }()
			ci := xaBeA64CdCheckJumps(v, js, n, segS, end, alWrap((i - 1)), jcnt, jsrc, lblM, linM, 0, 0, 0)
			if (ci == nil) {
				return 536870911
			} else {
				return xaBeA64SbBusy(
					v,
					alWrap((i + 1)),
					end,
					n,
					segS,
					jcnt,
					jsrc,
					lblM,
					linM,
					(mask | (nth(0, ci) | (nth(1, ci) | nth(2, ci)))),
				)
			}
		} else {
			ud := xaBeA64PeepLiveUd(ins, 0, 0, nil)
			if (ud == 536870911) {
				return 536870911
			} else {
				u := (ud & 536870911)
				d0 := alShr(ud, 29)
				d := func() any { if (alEq(alHead(ins), alSym("movk")) && (nth(1, ins) < 29)) { return (d0 | alWrap(alShl(1, nth(1, ins)))) }; return d0 }()
				tgt := xaBeA64LhJmpTgt(ins)
				tm := func() any { if (tgt == nil) { return 0 }; return xaBeA64LhLiveAt(tgt, lblM, linM) }()
				return xaBeA64SbBusy(v, alWrap((i + 1)), end, n, segS, jcnt, jsrc, lblM, linM, (mask | (u | (d | tm))))
			}
		}
	}
}

// True when `base` is never written anywhere in `v[i..end]` or in any cold diamond re-entering `v[i..end]`.
// local
func xaBeA64SbBaseInvP(v any, i any, end any, n any, segS any, jcnt any, jsrc any, lblM any, linM any, base any) any {
	if (i > end) {
		return true
	} else {
		ins := alVecRef(v, i)
		if alEq(alHead(ins), alSym("lbl")) {
			l := alHead(alTail(ins))
			js := func() any { if alHas(jsrc, l) { return alGet(jsrc, l) }; return nil }()
			ci := xaBeA64CdCheckJumps(v, js, n, segS, end, alWrap((i - 1)), jcnt, jsrc, lblM, linM, 0, 0, 0)
			if ((ci == nil) || (!((nth(1, ci) & alWrap(alShl(1, base))) == 0))) {
				return nil
			} else {
				return xaBeA64SbBaseInvP(v, alWrap((i + 1)), end, n, segS, jcnt, jsrc, lblM, linM, base)
			}
		} else {
			ud := xaBeA64PeepLiveUd(ins, 0, 0, nil)
			if (ud == 536870911) {
				return nil
			} else {
				d0 := alShr(ud, 29)
				d := func() any { if (alEq(alHead(ins), alSym("movk")) && (nth(1, ins) < 29)) { return (d0 | alWrap(alShl(1, nth(1, ins)))) }; return d0 }()
				if (!((d & alWrap(alShl(1, base))) == 0)) {
					return nil
				} else {
					return xaBeA64SbBaseInvP(v, alWrap((i + 1)), end, n, segS, jcnt, jsrc, lblM, linM, base)
				}
			}
		}
	}
}

// Flush active runs matching `def-m` (`def-m < 0` flushes all) into `done` when they have `>= 2` positions.
// local
func xaBeA64SbFlush(ks any, defM any, active any, done any) any {
	if (ks == nil) {
		return alCons(active, done)
	} else {
		k := alHead(ks)
		ent := alGet(active, k)
		base := alHead(ent)
		ps := alTail(ent)
		hit := ((defM < 0) || (!((defM & alWrap(alShl(1, base))) == 0)))
		if (!alTruthy(hit)) {
			return xaBeA64SbFlush(alTail(ks), defM, active, done)
		} else {
			done1 := func() any { if (pairp(ps) && pairp(alTail(ps))) { return alCons(alCons(base, reverse(ps)), done) }; return done }()
			return xaBeA64SbFlush(alTail(ks), defM, alDel(active, k), done1)
		}
	}
}

// Scan segment `v[i..end]` collecting candidate `(op base disp)` runs `(base . asc-pos-list)`, breaking on base writes.
// local
func xaBeA64SbCollect(v any, i any, end any, n any, lblM any, linM any, callUseM any, singleRetP any, rawMvP any, active any, done any) any {
	if (i > end) {
		return alTail(xaBeA64SbFlush(mapKeys(active), -1, active, done))
	} else {
		ins := alVecRef(v, i)
		op := alHead(ins)
		ud := xaBeA64PeepLiveUd(ins, 0, 0, nil)
		d0 := func() any { if (ud == 536870911) { return 536870911 }; return alShr(ud, 29) }()
		d := func() any { if ((!(ud == 536870911)) && alEq(op, alSym("movk")) && (nth(1, ins) < 29)) { return (d0 | alWrap(alShl(1, nth(1, ins)))) }; return d0 }()
		hit := alAnd(
			(alEq(op, alSym("add-i")) || alEq(op, alSym("sub-i"))),
			func() any {
				return alAnd(
					alEqual(nth(1, ins), 16),
					func() any {
						return alAnd(
							(nth(2, ins) < 29),
							func() any {
								return alAnd(
									(!(nth(2, ins) == 16)),
									func() any {
										return alAnd(
											(!(nth(2, ins) == 17)),
											func() any {
												return alAnd(
													(i < end),
													func() any {
														return func() any {
															nx := alVecRef(v, alWrap((i + 1)))
															return alAnd(
																xaBeA64LhRegoffOpP(alHead(nx)),
																func() any {
																	return alAnd(
																		alEqual(nth(2, nx), 16),
																		func() any {
																			return alAnd(
																				(!(alEqual(nth(3, nx), 16))),
																				func() any {
																					return alAnd(
																						((!alTruthy(xaBeA64LhRegoffStP(alHead(nx)))) || (!(alEqual(nth(1, nx), 16)))),
																						func() any {
																							return alOr(
																								alAnd(
																									func() any {
																										__xar_case_k := alHead(nx)
																										switch __xar_case_k {
																										case alSym("ldr-rx"), alSym("ldr-rw"), alSym("ldrsw-rx"), alSym("ldr-rh"), alSym("ldrsh-rx"), alSym("ldr-rb"), alSym("ldrsb-rx"):
																											return true
																										default:
																											return nil
																										}
																									}(),
																									func() any {
																										return alEqual(nth(1, nx), 16)
																									},
																								),
																								func() any {
																									return func() any {
																										p2 := alWrap((i + 2))
																										e2 := func() any { if (alWrap((p2 + 130)) < n) { return alWrap((p2 + 130)) }; return n }()
																										return xaBeA64PpDeadAfterP(
																											16,
																											xaBeA64LhVecTail(v, p2, e2, nil),
																											lblM,
																											linM,
																											callUseM,
																											singleRetP,
																											singleRetP,
																											rawMvP,
																											128,
																										)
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
		if alTruthy(hit) {
			base := nth(2, ins)
			disp := nth(3, ins)
			k := alCat(func() any { if alEq(op, alSym("add-i")) { return "+" }; return "-" }(), alCat(alStr(base), alCat(":", alStr(disp))))
			prev := alGet(active, k)
			ps1 := alCons(i, func() any { if (prev == nil) { return nil }; return alTail(prev) }())
			nx := alVecRef(v, alWrap((i + 1)))
			nxUd := xaBeA64PeepLiveUd(nx, 0, 0, nil)
			nxD := func() any { if (nxUd == 536870911) { return 536870911 }; return alShr(nxUd, 29) }()
			a1 := alPut(active, k, alCons(base, ps1))
			fl := xaBeA64SbFlush(mapKeys(a1), nxD, a1, done)
			return xaBeA64SbCollect(
				v,
				alWrap((i + 2)),
				end,
				n,
				lblM,
				linM,
				callUseM,
				singleRetP,
				rawMvP,
				alHead(fl),
				alTail(fl),
			)
		} else {
			fl := func() any { if (d == 0) { return alCons(active, done) }; return xaBeA64SbFlush(mapKeys(active), d, active, done) }()
			return xaBeA64SbCollect(
				v,
				alWrap((i + 1)),
				end,
				n,
				lblM,
				linM,
				callUseM,
				singleRetP,
				rawMvP,
				alHead(fl),
				alTail(fl),
			)
		}
	}
}

// Find first caller-saved GPR `r in [0..15]` not in `busy-m` and proven dead after non-empty `tail`.
// local
func xaBeA64SbFindFree(r any, busyM any, tail any, lblM any, linM any, callUseM any, singleRetP any, rawMvP any) any {
	if ((r >= 16) || (tail == nil)) {
		return -1
	} else if (((busyM & alWrap(alShl(1, r))) == 0) &&
		alTruthy(xaBeA64PpDeadAfterP(r, tail, lblM, linM, callUseM, singleRetP, singleRetP, rawMvP, 32))) {
		return r
	} else {
		return xaBeA64SbFindFree(alWrap((r + 1)), busyM, tail, lblM, linM, callUseM, singleRetP, rawMvP)
	}
}

// Last element of a non-empty list `xs`.
// local
func xaBeA64SbLast(xs any) any {
	if (alTail(xs) == nil) {
		return alHead(xs)
	} else {
		return xaBeA64SbLast(alTail(xs))
	}
}

// Mark all subsequent run indices `ps` into `drop-m` pointing to hoisted reg `xt`.
// local
func xaBeA64SbMarkDrops(ps any, xt any, dropM any) any {
	if (ps == nil) {
		return dropM
	} else {
		return xaBeA64SbMarkDrops(alTail(ps), xt, alPut(dropM, alHead(ps), xt))
	}
}

// Assign free caller-saved GPRs `x0..x15` to collected segment runs, returning `(list first-m drop-m seg-used)`.
// local
func xaBeA64SbAssign(runs any, v any, n any, segS any, jcnt any, jsrc any, lblM any, linM any, callUseM any, singleRetP any, rawMvP any, segUsed any, firstM any, dropM any) any {
	if (runs == nil) {
		return []any{firstM, dropM, segUsed}
	} else {
		run := alHead(runs)
		base := alHead(run)
		ps := alTail(run)
		p0 := alHead(ps)
		pl := xaBeA64SbLast(ps)
		if (!(alTruthy(xaBeA64SbBaseInvP(v, p0, pl, n, p0, jcnt, jsrc, lblM, linM, base)))) {
			return xaBeA64SbAssign(
				alTail(runs),
				v,
				n,
				segS,
				jcnt,
				jsrc,
				lblM,
				linM,
				callUseM,
				singleRetP,
				rawMvP,
				segUsed,
				firstM,
				dropM,
			)
		} else {
			busy := (segUsed | xaBeA64SbBusy(v, p0, alWrap((pl + 1)), n, p0, jcnt, jsrc, lblM, linM, 0))
			p2 := alWrap((pl + 2))
			e2 := func() any { if (alWrap((p2 + 36)) < n) { return alWrap((p2 + 36)) }; return n }()
			tail := func() any { if (p2 < n) { return xaBeA64LhVecTail(v, p2, e2, nil) }; return nil }()
			xt := xaBeA64SbFindFree(0, busy, tail, lblM, linM, callUseM, singleRetP, rawMvP)
			if (xt < 0) {
				return xaBeA64SbAssign(
					alTail(runs),
					v,
					n,
					segS,
					jcnt,
					jsrc,
					lblM,
					linM,
					callUseM,
					singleRetP,
					rawMvP,
					segUsed,
					firstM,
					dropM,
				)
			} else {
				return xaBeA64SbAssign(
					alTail(runs),
					v,
					n,
					segS,
					jcnt,
					jsrc,
					lblM,
					linM,
					callUseM,
					singleRetP,
					rawMvP,
					(segUsed | alWrap(alShl(1, xt))),
					alPut(firstM, p0, xt),
					xaBeA64SbMarkDrops(alTail(ps), xt, dropM),
				)
			}
		}
	}
}

// Find end index of the maximal barrier-free segment starting at `seg-s`, crossing only unreferenced or cold-diamond labels.
// local
func xaBeA64SbSegEnd(v any, i any, segS any, n any, jcnt any, jsrc any, lblM any, linM any) any {
	if (i >= n) {
		return alWrap((i - 1))
	} else if alTruthy(xaBeA64SbBarrierP(alVecRef(v, i))) {
		return alWrap((i - 1))
	} else if ((i > segS) && alEq(alHead(alVecRef(v, i)), alSym("lbl"))) {
		l := alHead(alTail(alVecRef(v, i)))
		js := func() any { if alHas(jsrc, l) { return alGet(jsrc, l) }; return nil }()
		if ((js == nil) ||
			(!(xaBeA64CdCheckJumps(
				v,
				js,
				n,
				segS,
				alWrap((i - 1)),
				alWrap((i - 1)),
				jcnt,
				jsrc,
				lblM,
				linM,
				0,
				0,
				0,
			) == nil))) {
			return xaBeA64SbSegEnd(v, alWrap((i + 1)), segS, n, jcnt, jsrc, lblM, linM)
		} else {
			return alWrap((i - 1))
		}
	} else {
		return xaBeA64SbSegEnd(v, alWrap((i + 1)), segS, n, jcnt, jsrc, lblM, linM)
	}
}

// Walk all call-free segments of `v[0..n)` (crossing verified cold negative-index diamonds) collecting `(first-m . drop-m)`.
// local
func xaBeA64SbWalk(v any, i any, n any, jcnt any, jsrc any, lblM any, linM any, callUseM any, singleRetP any, rawMvP any, firstM any, dropM any) any {
	if (i >= n) {
		return alCons(firstM, dropM)
	} else if alTruthy(xaBeA64SbBarrierP(alVecRef(v, i))) {
		return xaBeA64SbWalk(
			v,
			alWrap((i + 1)),
			n,
			jcnt,
			jsrc,
			lblM,
			linM,
			callUseM,
			singleRetP,
			rawMvP,
			firstM,
			dropM,
		)
	} else {
		e := xaBeA64SbSegEnd(v, i, i, n, jcnt, jsrc, lblM, linM)
		if (alWrap((e - i)) < 3) {
			return xaBeA64SbWalk(
				v,
				alWrap((e + 1)),
				n,
				jcnt,
				jsrc,
				lblM,
				linM,
				callUseM,
				singleRetP,
				rawMvP,
				firstM,
				dropM,
			)
		} else {
			runs := xaBeA64SbCollect(v, i, e, n, lblM, linM, callUseM, singleRetP, rawMvP, map[any]any{}, nil)
			if (runs == nil) {
				return xaBeA64SbWalk(
					v,
					alWrap((e + 1)),
					n,
					jcnt,
					jsrc,
					lblM,
					linM,
					callUseM,
					singleRetP,
					rawMvP,
					firstM,
					dropM,
				)
			} else {
				as := xaBeA64SbAssign(
					runs,
					v,
					n,
					i,
					jcnt,
					jsrc,
					lblM,
					linM,
					callUseM,
					singleRetP,
					rawMvP,
					0,
					firstM,
					dropM,
				)
				return xaBeA64SbWalk(
					v,
					alWrap((e + 1)),
					n,
					jcnt,
					jsrc,
					lblM,
					linM,
					callUseM,
					singleRetP,
					rawMvP,
					nth(0, as),
					nth(1, as),
				)
			}
		}
	}
}

// Emit rewritten IR from `v[0..n)` using `(first-m, drop-m)`.
// local
func xaBeA64SbEmit(v any, i any, n any, firstM any, dropM any, acc any) any {
	if (i >= n) {
		return reverse(acc)
	} else {
		ins := alVecRef(v, i)
		if (alHas(firstM, i) && (alWrap((i + 1)) < n)) {
			xt := alGet(firstM, i)
			nx := alVecRef(v, alWrap((i + 1)))
			return xaBeA64SbEmit(
				v,
				alWrap((i + 2)),
				n,
				firstM,
				dropM,
				alCons([]any{alHead(nx), nth(1, nx), xt, nth(3, nx), nth(4, nx)}, alCons([]any{alHead(ins), xt, nth(2, ins), nth(3, ins)}, acc)),
			)
		} else if (alHas(dropM, i) && (alWrap((i + 1)) < n)) {
			xt := alGet(dropM, i)
			nx := alVecRef(v, alWrap((i + 1)))
			return xaBeA64SbEmit(
				v,
				alWrap((i + 2)),
				n,
				firstM,
				dropM,
				alCons([]any{alHead(nx), nth(1, nx), xt, nth(3, nx), nth(4, nx)}, acc),
			)
		} else {
			return xaBeA64SbEmit(v, alWrap((i + 1)), n, firstM, dropM, alCons(ins, acc))
		}
	}
}

// Intra-segment call-free base-offset hoisting across verified cold negative-index diamonds (100% veneer-safe & GC-safe).
func xaBeA64PpHoistSegBase(ir any, lblM any, linM any, callUseM any, singleRetP any, rawMvP any) any {
	v := xaAirListToVec(ir)
	n := alLen(v)
	if (n < 6) {
		return ir
	} else {
		ix := xaBeA64LhIndexPub(v, 0, n, map[any]any{}, map[any]any{})
		jsrc := xaBeA64CdJsrc(v, 0, n, map[any]any{})
		rw := xaBeA64SbWalk(
			v,
			0,
			n,
			alTail(ix),
			jsrc,
			lblM,
			linM,
			callUseM,
			singleRetP,
			rawMvP,
			map[any]any{},
			map[any]any{},
		)
		if (alLen(alHead(rw)) == 0) {
			return ir
		} else {
			return xaBeA64SbEmit(v, 0, n, alHead(rw), alTail(rw), nil)
		}
	}
}

// Selftest helper: run full `xa-be-a64-post-peep-ex` on synthetic IR with `safe-min = -128` and `fp-only = nil`.
// local
func xaBeA64W2Pp(ir any) any {
	return xaBeA64PostPeepEx(ir, nil, true, nil, -128, nil)
}

// Wave-2 Track B unit selftest part 1: left-shift cmp, gap-1 mul/mov/cset-add, tbz, zero-store, gap-1 ldp, rev-mov, prologue fold.
// local
func xaBeA64Wave2SelftestA() any {
	scOk := xaBeA64W2Pp(
		[]any{
			[]any{alSym("ubfm"), 3, 1, 60, 59},
			[]any{alSym("cmp-r"), 3, 2},
			[]any{alSym("bcond"), "lt", 10},
			[]any{alSym("movz"), 0, 1, 0},
			[]any{alSym("ret")},
			[]any{alSym("lbl"), 10},
			[]any{alSym("movz"), 0, 2, 0},
			[]any{alSym("ret")},
		},
	)
	scMi := xaBeA64W2Pp(
		[]any{
			[]any{alSym("ubfm"), 3, 1, 60, 59},
			[]any{alSym("cmp-r"), 3, 2},
			[]any{alSym("bcond"), "mi", 10},
			[]any{alSym("movz"), 0, 1, 0},
			[]any{alSym("ret")},
			[]any{alSym("lbl"), 10},
			[]any{alSym("movz"), 0, 2, 0},
			[]any{alSym("ret")},
		},
	)
	scLv := xaBeA64W2Pp(
		[]any{
			[]any{alSym("ubfm"), 3, 1, 60, 59},
			[]any{alSym("cmp-r"), 3, 2},
			[]any{alSym("bcond"), "lt", 10},
			[]any{alSym("movz"), 0, 1, 0},
			[]any{alSym("ret")},
			[]any{alSym("lbl"), 10},
			[]any{alSym("mov-rr"), 0, 3},
			[]any{alSym("ret")},
		},
	)
	scCs := xaBeA64W2Pp(
		[]any{
			[]any{alSym("ubfm"), 3, 1, 60, 59},
			[]any{alSym("cmp-r"), 3, 2},
			[]any{alSym("csel"), 0, 3, 2, "lt"},
			[]any{alSym("ret")},
		},
	)
	mgOk := xaBeA64W2Pp(
		[]any{
			[]any{alSym("mul"), 3, 1, 2},
			[]any{alSym("ldr-x"), 6, 7, 8},
			[]any{alSym("sub-r"), 0, 6, 3},
			[]any{alSym("ret")},
		},
	)
	mgHz := xaBeA64W2Pp(
		[]any{
			[]any{alSym("mul"), 3, 1, 2},
			[]any{alSym("ldr-x"), 1, 7, 8},
			[]any{alSym("sub-r"), 0, 6, 3},
			[]any{alSym("ret")},
		},
	)
	mvOk := xaBeA64W2Pp(
		[]any{
			[]any{alSym("mov-rr"), 3, 4},
			[]any{alSym("movz"), 9, 5, 0},
			[]any{alSym("str-rx"), 9, 3, 5, 0},
			[]any{alSym("movz"), 0, 0, 0},
			[]any{alSym("ret")},
		},
	)
	caOk := xaBeA64W2Pp(
		[]any{
			[]any{alSym("adds-r"), 0, 0, 9},
			[]any{alSym("cset"), 9, "cs"},
			[]any{alSym("add-r"), 8, 8, 10},
			[]any{alSym("add-r"), 8, 8, 9},
			[]any{alSym("add-r"), 0, 0, 8},
			[]any{alSym("ret")},
		},
	)
	tbOk := xaBeA64W2Pp(
		[]any{
			[]any{alSym("and-bm"), 3, 1, 63, 0},
			[]any{alSym("cbz"), 3, 10},
			[]any{alSym("movz"), 0, 1, 0},
			[]any{alSym("ret")},
			[]any{alSym("lbl"), 10},
			[]any{alSym("movz"), 0, 2, 0},
			[]any{alSym("ret")},
		},
	)
	tbLv := xaBeA64W2Pp(
		[]any{
			[]any{alSym("and-bm"), 3, 1, 63, 0},
			[]any{alSym("cbz"), 3, 10},
			[]any{alSym("movz"), 0, 1, 0},
			[]any{alSym("ret")},
			[]any{alSym("lbl"), 10},
			[]any{alSym("mov-rr"), 0, 3},
			[]any{alSym("ret")},
		},
	)
	zsOk := xaBeA64W2Pp(
		[]any{
			[]any{alSym("movz"), 3, 0, 0},
			[]any{alSym("str-w"), 3, 1, 4},
			[]any{alSym("movz"), 0, 0, 0},
			[]any{alSym("ret")},
		},
	)
	zsHz := xaBeA64W2Pp(
		[]any{
			[]any{alSym("movz"), 3, 0, 0},
			[]any{alSym("str-x"), 3, 3, 8},
			[]any{alSym("movz"), 0, 0, 0},
			[]any{alSym("ret")},
		},
	)
	glOk := xaBeA64PpRePair(
		[]any{
			[]any{alSym("ldr-x"), 1, 3, 0},
			[]any{alSym("movz"), 5, 7, 0},
			[]any{alSym("ldr-x"), 2, 3, 8},
			[]any{alSym("ret")},
		},
		nil,
		-128,
	)
	glMk := xaBeA64PpRePair(
		[]any{
			[]any{alSym("ldr-x"), 1, 3, 0},
			[]any{alSym("movk"), 3, 1, 16},
			[]any{alSym("ldr-x"), 2, 3, 8},
			[]any{alSym("ret")},
		},
		nil,
		-128,
	)
	glEq := xaBeA64PpRePair(
		[]any{
			[]any{alSym("ldr-x"), 1, 3, 0},
			[]any{alSym("movz"), 5, 7, 0},
			[]any{alSym("ldr-x"), 1, 3, 8},
			[]any{alSym("ret")},
		},
		nil,
		-128,
	)
	glLr := xaBeA64PpRePair(
		[]any{
			[]any{alSym("ldr-x"), 1, 30, 0},
			[]any{alSym("add-i"), 30, 30, 8},
			[]any{alSym("ldr-x"), 2, 30, 8},
			[]any{alSym("ret")},
		},
		nil,
		-128,
	)
	gsSp := xaBeA64PpRePair(
		[]any{
			[]any{alSym("str-x"), 1, 31, 0},
			[]any{alSym("ldur-x"), 2, 29, -32},
			[]any{alSym("str-x"), 2, 31, 8},
			[]any{alSym("ret")},
		},
		nil,
		-128,
	)
	rmOk := xaBeA64PpCleanRevMov(
		[]any{
			[]any{alSym("mov-rr"), 1, 2},
			[]any{alSym("mov-rr"), 2, 1},
			[]any{alSym("mov-rr"), 3, 3},
			[]any{alSym("ret")},
		},
	)
	dfOk := xaBeA64PpFoldDeadFpSt(
		[]any{
			[]any{alSym("stp-pre"), 29, 30, 31, -2},
			[]any{alSym("mov-rr"), 29, 31},
			[]any{alSym("stp-off"), 16, 19, 29, -6},
			[]any{alSym("stur-x"), 0, 29, -48},
			[]any{alSym("ret")},
		},
		-128,
	)
	dfAc := xaBeA64PpFoldDeadFpSt(
		[]any{
			[]any{alSym("stp-pre"), 29, 30, 31, -2},
			[]any{alSym("mov-rr"), 29, 31},
			[]any{alSym("bl"), "rt_b_vec_ref"},
			[]any{alSym("stp-off"), 16, 2, 29, -4},
			[]any{alSym("stur-x"), 3, 29, -32},
			[]any{alSym("ret")},
		},
		-128,
	)
	dfUa := xaBeA64PpFoldDeadFpSt(
		[]any{
			[]any{alSym("stp-pre"), 29, 30, 31, -2},
			[]any{alSym("mov-rr"), 29, 31},
			[]any{alSym("stp-off"), 16, 19, 29, -6},
			[]any{alSym("stur-x"), 5, 29, -44},
			[]any{alSym("stur-x"), 0, 29, -48},
			[]any{alSym("ret")},
		},
		-128,
	)
	fpSp := xaBeA64PpFwdFpReloads(
		[]any{
			[]any{alSym("lbl"), "f"},
			[]any{alSym("stur-x"), 1, 29, -32},
			[]any{alSym("str-x"), 2, 31, 0},
			[]any{alSym("ldur-x"), 3, 29, -32},
			[]any{alSym("ret")},
		},
		-128,
	)
	fpSp2 := xaBeA64PpFwdFpReloads(
		[]any{
			[]any{alSym("lbl"), "f"},
			[]any{alSym("stur-x"), 1, 29, -32},
			[]any{alSym("stp-off"), 2, 4, 31, 0},
			[]any{alSym("ldur-x"), 3, 29, -32},
			[]any{alSym("ret")},
		},
		-128,
	)
	fpUa := xaBeA64PpFwdFpReloads(
		[]any{
			[]any{alSym("lbl"), "f"},
			[]any{alSym("stur-x"), 1, 29, -32},
			[]any{alSym("stur-x"), 2, 29, -28},
			[]any{alSym("ldur-x"), 3, 29, -32},
			[]any{alSym("ret")},
		},
		-128,
	)
	return alAnd(
		xaBeA64IrHasOpP(scOk, alSym("cmp-r-lsl")),
		func() any {
			return alAnd(
				(!(alTruthy(xaBeA64IrHasOpP(scMi, alSym("cmp-r-lsl"))))),
				func() any {
					return alAnd(
						(!(alTruthy(xaBeA64IrHasOpP(scLv, alSym("cmp-r-lsl"))))),
						func() any {
							return alAnd(
								(!(alTruthy(xaBeA64IrHasOpP(scCs, alSym("cmp-r-lsl"))))),
								func() any {
									return alAnd(
										xaBeA64IrHasOpP(mgOk, alSym("msub")),
										func() any {
											return alAnd(
												(!(alTruthy(xaBeA64IrHasOpP(mgHz, alSym("msub"))))),
												func() any {
													return alAnd(
														xaBeA64IrHasExactOpP(mvOk, []any{alSym("str-rx"), 9, 4, 5, 0}),
														func() any {
															return alAnd(
																xaBeA64IrHasExactOpP(caOk, []any{alSym("csinc"), 8, 8, 8, "cc"}),
																func() any {
																	return alAnd(
																		xaBeA64IrHasExactOpP(tbOk, []any{alSym("tbz"), 1, 1, 10}),
																		func() any {
																			return alAnd(
																				(!(alTruthy(xaBeA64IrHasOpP(tbLv, alSym("tbz"))))),
																				func() any {
																					return alAnd(
																						xaBeA64IrHasExactOpP(zsOk, []any{alSym("str-w"), 31, 1, 4}),
																						func() any {
																							return alAnd(
																								(!(alTruthy(xaBeA64IrHasExactOpP(zsHz, []any{alSym("str-x"), 31, 3, 8})))),
																								func() any {
																									return alAnd(
																										xaBeA64IrHasExactOpP(glOk, []any{alSym("ldp-off"), 1, 2, 3, 0}),
																										func() any {
																											return alAnd(
																												(!(alTruthy(xaBeA64IrHasOpP(glMk, alSym("ldp-off"))))),
																												func() any {
																													return alAnd(
																														(!(alTruthy(xaBeA64IrHasOpP(glEq, alSym("ldp-off"))))),
																														func() any {
																															return alAnd(
																																(!(alTruthy(xaBeA64IrHasOpP(glLr, alSym("ldp-off"))))),
																																func() any {
																																	return alAnd(
																																		(!(alTruthy(xaBeA64IrHasOpP(gsSp, alSym("stp-off"))))),
																																		func() any {
																																			return alAnd(
																																				alEqual(rmOk, []any{[]any{alSym("mov-rr"), 1, 2}, []any{alSym("ret")}}),
																																				func() any {
																																					return alAnd(
																																						xaBeA64IrHasExactOpP(dfOk, []any{alSym("stp-off"), 0, 19, 29, -6}),
																																						func() any {
																																							return alAnd(
																																								xaBeA64IrHasExactOpP(dfAc, []any{alSym("stp-off"), 16, 2, 29, -4}),
																																								func() any {
																																									return alAnd(
																																										xaBeA64IrHasExactOpP(dfUa, []any{alSym("stp-off"), 16, 19, 29, -6}),
																																										func() any {
																																											return alAnd(
																																												xaBeA64IrHasExactOpP(fpSp, []any{alSym("ldur-x"), 3, 29, -32}),
																																												func() any {
																																													return alAnd(
																																														xaBeA64IrHasExactOpP(fpSp2, []any{alSym("ldur-x"), 3, 29, -32}),
																																														func() any {
																																															return xaBeA64IrHasExactOpP(fpUa, []any{alSym("ldur-x"), 3, 29, -32})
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

// Wave-2 Track B unit selftest part 2: cold-diamond segment and loop base hoisting (positive + hostile-negative).
// local
func xaBeA64Wave2SelftestB() any {
	sbOk := xaBeA64W2Pp(
		[]any{
			[]any{alSym("add-i"), 16, 0, 11},
			[]any{alSym("ldr-rx"), 2, 16, 3, 0},
			[]any{alSym("cbz"), 2, 20},
			[]any{alSym("lbl"), 10},
			[]any{alSym("add-i"), 16, 0, 11},
			[]any{alSym("ldr-rx"), 4, 16, 5, 0},
			[]any{alSym("add-r"), 0, 2, 4},
			[]any{alSym("ret")},
			[]any{alSym("lbl"), 20},
			[]any{alSym("add-r"), 2, 2, 6},
			[]any{alSym("cbnz"), 2, 10},
			[]any{alSym("b"), 30},
			[]any{alSym("lbl"), 30},
			[]any{alSym("movz"), 0, 0, 0},
			[]any{alSym("ret")},
		},
	)
	sbSk := xaBeA64W2Pp(
		[]any{
			[]any{alSym("cbz"), 1, 10},
			[]any{alSym("add-i"), 16, 0, 11},
			[]any{alSym("ldr-rx"), 2, 16, 3, 0},
			[]any{alSym("lbl"), 10},
			[]any{alSym("add-i"), 16, 0, 11},
			[]any{alSym("ldr-rx"), 4, 16, 5, 0},
			[]any{alSym("add-r"), 0, 2, 4},
			[]any{alSym("ret")},
		},
	)
	sbWb := xaBeA64W2Pp(
		[]any{
			[]any{alSym("add-i"), 16, 0, 11},
			[]any{alSym("ldr-rx"), 2, 16, 3, 0},
			[]any{alSym("cbz"), 2, 20},
			[]any{alSym("lbl"), 10},
			[]any{alSym("add-i"), 16, 0, 11},
			[]any{alSym("ldr-rx"), 4, 16, 5, 0},
			[]any{alSym("add-r"), 0, 2, 4},
			[]any{alSym("ret")},
			[]any{alSym("lbl"), 20},
			[]any{alSym("add-i"), 0, 0, 8},
			[]any{alSym("b"), 10},
		},
	)
	sbFp := xaBeA64W2Pp(
		[]any{
			[]any{alSym("add-i"), 16, 0, 11},
			[]any{alSym("ldr-rd"), 16, 16, 3, 0},
			[]any{alSym("add-i"), 16, 0, 11},
			[]any{alSym("ldr-rd"), 17, 16, 5, 0},
			[]any{alSym("mov-rr"), 0, 16},
			[]any{alSym("ret")},
		},
	)
	lhCd := xaBeA64W2Pp(
		[]any{
			[]any{alSym("movz"), 9, 0, 0},
			[]any{alSym("lbl"), 1},
			[]any{alSym("cmp-r"), 9, 3},
			[]any{alSym("bcond"), "cs", 20},
			[]any{alSym("lbl"), 11},
			[]any{alSym("add-i"), 16, 0, 11},
			[]any{alSym("ldr-rx"), 2, 16, 9, 0},
			[]any{alSym("add-r"), 4, 4, 2},
			[]any{alSym("add-i"), 9, 9, 1},
			[]any{alSym("cmp-i"), 9, 100},
			[]any{alSym("bcond"), "lt", 1},
			[]any{alSym("mov-rr"), 0, 4},
			[]any{alSym("ret")},
			[]any{alSym("lbl"), 20},
			[]any{alSym("add-r"), 9, 9, 3},
			[]any{alSym("cmp-r"), 9, 3},
			[]any{alSym("bcond"), "lo", 11},
			[]any{alSym("bl"), "rt_prim_oob"},
			[]any{alSym("brk"), 0},
		},
	)
	return alAnd(
		(!(alTruthy(xaBeA64IrHasExactOpP(sbOk, []any{alSym("add-i"), 16, 0, 11})))),
		func() any {
			return alAnd(
				xaBeA64IrHasExactOpP(sbSk, []any{alSym("add-i"), 16, 0, 11}),
				func() any {
					return alAnd(
						xaBeA64IrHasExactOpP(sbWb, []any{alSym("add-i"), 16, 0, 11}),
						func() any {
							return alAnd(
								xaBeA64IrHasExactOpP(sbFp, []any{alSym("add-i"), 16, 0, 11}),
								func() any {
									return (!(alTruthy(xaBeA64IrHasExactOpP(lhCd, []any{alSym("add-i"), 16, 0, 11}))))
								},
							)
						},
					)
				},
			)
		},
	)
}

// Run both parts of the Wave-2 Track B AArch64 unit selftest.
func xaBeA64Wave2Selftest() any {
	return alAnd(xaBeA64Wave2SelftestA(), func() any { return xaBeA64Wave2SelftestB() })
}

