// [Alien pure view (go) | 77 fns, 0 structs | 0 effectful]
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
func alMod(a, b int64) int64 { m := a % b; if m != 0 && (m < 0) != (b < 0) { return m + b }; return m } // floored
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
func xaR4aR3(base any, rd any, rn any, rm any) any {
	return []any{alSym("raw-u32"), (base | (alWrap(alShl(rm, 16)) | (alWrap(alShl(rn, 5)) | rd)))}
}

// Encode a 2-register ARMv8 instruction word `(base | rn<<5 | rd)` as `(raw-u32 w)`.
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

// Accumulate one 16-byte channel `src-v` multiplied by broadcasted `i32` coeff `c-v` into `v0..v3` using scratch `v21..v22,v26..v29`.
// local
func xaR4aMaccAccCh(acc any, srcV any, cV any) any {
	__th_1 := acc
	__th_2 := alCons(xaR4aR2(789095424, 21, srcV), __th_1)
	__th_3 := alCons(xaR4aR2(1862837248, 22, srcV), __th_2)
	__th_4 := alCons(xaR4aR2(789619712, 26, 21), __th_3)
	__th_5 := alCons([]any{alSym("v-mla"), alSym("s4"), 0, 26, cV}, __th_4)
	__th_6 := alCons(xaR4aR2(1863361536, 27, 21), __th_5)
	__th_7 := alCons([]any{alSym("v-mla"), alSym("s4"), 1, 27, cV}, __th_6)
	__th_8 := alCons(xaR4aR2(789619712, 28, 22), __th_7)
	__th_9 := alCons([]any{alSym("v-mla"), alSym("s4"), 2, 28, cV}, __th_8)
	__th_10 := alCons(xaR4aR2(1863361536, 29, 22), __th_9)
	return alCons([]any{alSym("v-mla"), alSym("s4"), 3, 29, cV}, __th_10)
}

// Emit single-pass packed RGB24 (`ld3`) & RGBA (`ld4`) 3-lane NEON fast path for `rt_r4_macc_u8_hw` (all |c_k| <= 65535).
// local
func xaR4aMaccRgbFast(acc any) any {
	a0 := func() any {
		__th_1 := acc
		__th_2 := alCons([]any{alSym("cmp-i"), 12, 3}, __th_1)
		__th_3 := alCons([]any{alSym("bcond"), "ne", ".Lr4m_gen"}, __th_2)
		__th_4 := alCons([]any{alSym("ldr-x"), 10, 2, 48}, __th_3)
		__th_5 := alCons([]any{alSym("ldr-x"), 11, 2, 56}, __th_4)
		__th_6 := alCons([]any{alSym("cmp-r"), 10, 11}, __th_5)
		__th_7 := alCons([]any{alSym("bcond"), "ne", ".Lr4m_gen"}, __th_6)
		__th_8 := alCons([]any{alSym("ldr-x"), 11, 2, 64}, __th_7)
		__th_9 := alCons([]any{alSym("cmp-r"), 10, 11}, __th_8)
		__th_10 := alCons([]any{alSym("bcond"), "ne", ".Lr4m_gen"}, __th_9)
		__th_11 := alCons([]any{alSym("cmp-i"), 10, 3}, __th_10)
		__th_12 := alCons([]any{alSym("bcond"), "eq", ".Lr4m_rchk"}, __th_11)
		__th_13 := alCons([]any{alSym("cmp-i"), 10, 4}, __th_12)
		__th_14 := alCons([]any{alSym("bcond"), "ne", ".Lr4m_gen"}, __th_13)
		__th_15 := alCons([]any{alSym("lbl"), ".Lr4m_rchk"}, __th_14)
		__th_16 := alCons([]any{alSym("ldr-x"), 9, 1, 0}, __th_15)
		__th_17 := alCons([]any{alSym("ldr-x"), 13, 1, 8}, __th_16)
		__th_18 := alCons([]any{alSym("ldr-x"), 14, 1, 16}, __th_17)
		__th_19 := alCons([]any{alSym("add-i"), 11, 9, 1}, __th_18)
		__th_20 := alCons([]any{alSym("cmp-r"), 13, 11}, __th_19)
		__th_21 := alCons([]any{alSym("bcond"), "ne", ".Lr4m_bgr"}, __th_20)
		__th_22 := alCons([]any{alSym("add-i"), 11, 9, 2}, __th_21)
		__th_23 := alCons([]any{alSym("cmp-r"), 14, 11}, __th_22)
		__th_24 := alCons([]any{alSym("bcond"), "ne", ".Lr4m_gen"}, __th_23)
		__th_25 := alCons([]any{alSym("ldr-x"), 11, 2, 16}, __th_24)
		__th_26 := alCons([]any{alSym("ldr-x"), 13, 2, 24}, __th_25)
		__th_27 := alCons([]any{alSym("ldr-x"), 14, 2, 32}, __th_26)
		__th_28 := alCons([]any{alSym("b"), ".Lr4m_rgo"}, __th_27)
		__th_29 := alCons([]any{alSym("lbl"), ".Lr4m_bgr"}, __th_28)
		__th_30 := alCons([]any{alSym("add-i"), 11, 14, 1}, __th_29)
		__th_31 := alCons([]any{alSym("cmp-r"), 13, 11}, __th_30)
		__th_32 := alCons([]any{alSym("bcond"), "ne", ".Lr4m_gen"}, __th_31)
		__th_33 := alCons([]any{alSym("add-i"), 11, 14, 2}, __th_32)
		__th_34 := alCons([]any{alSym("cmp-r"), 9, 11}, __th_33)
		__th_35 := alCons([]any{alSym("bcond"), "ne", ".Lr4m_gen"}, __th_34)
		__th_36 := alCons([]any{alSym("mov-rr"), 9, 14}, __th_35)
		__th_37 := alCons([]any{alSym("ldr-x"), 11, 2, 32}, __th_36)
		__th_38 := alCons([]any{alSym("ldr-x"), 13, 2, 24}, __th_37)
		__th_39 := alCons([]any{alSym("ldr-x"), 14, 2, 16}, __th_38)
		__th_40 := alCons([]any{alSym("lbl"), ".Lr4m_rgo"}, __th_39)
		__th_41 := alCons(xaR4aR2(1308888064, 23, 11), __th_40)
		__th_42 := alCons(xaR4aR2(1308888064, 24, 13), __th_41)
		__th_43 := alCons(xaR4aR2(1308888064, 25, 14), __th_42)
		__th_44 := alCons([]any{alSym("lbl"), ".Lr4m_rlp"}, __th_43)
		__th_45 := alCons([]any{alSym("v-mov"), 0, 5}, __th_44)
		__th_46 := alCons([]any{alSym("v-mov"), 1, 5}, __th_45)
		__th_47 := alCons([]any{alSym("v-mov"), 2, 5}, __th_46)
		__th_48 := alCons([]any{alSym("v-mov"), 3, 5}, __th_47)
		__th_49 := alCons([]any{alSym("cmp-i"), 10, 4}, __th_48)
		__th_50 := alCons([]any{alSym("bcond"), "eq", ".Lr4m_rld4"}, __th_49)
		__th_51 := alCons(xaR4aR2(1289699328, 16, 9), __th_50)
		__th_52 := alCons([]any{alSym("b"), ".Lr4m_racc"}, __th_51)
		__th_53 := alCons([]any{alSym("lbl"), ".Lr4m_rld4"}, __th_52)
		__th_54 := alCons(xaR4aR2(1289682944, 16, 9), __th_53)
		return alCons([]any{alSym("lbl"), ".Lr4m_racc"}, __th_54)
	}()
	a1 := xaR4aMaccAccCh(xaR4aMaccAccCh(xaR4aMaccAccCh(a0, 16, 23), 17, 24), 18, 25)
	__th_1 := a1
	__th_2 := alCons(xaR4aR3(1319126016, 0, 0, 6), __th_1)
	__th_3 := alCons(xaR4aR3(1319126016, 1, 1, 6), __th_2)
	__th_4 := alCons(xaR4aR3(1319126016, 2, 2, 6), __th_3)
	__th_5 := alCons(xaR4aR3(1319126016, 3, 3, 6), __th_4)
	__th_6 := alCons(xaR4aR2(241256448, 0, 0), __th_5)
	__th_7 := alCons(xaR4aR2(1314998272, 0, 1), __th_6)
	__th_8 := alCons(xaR4aR2(241256448, 2, 2), __th_7)
	__th_9 := alCons(xaR4aR2(1314998272, 2, 3), __th_8)
	__th_10 := alCons(xaR4aR2(773924864, 0, 0), __th_9)
	__th_11 := alCons(xaR4aR2(1847666688, 0, 2), __th_10)
	__th_12 := alCons(xaR4aR2(1015088128, 0, 0), __th_11)
	__th_13 := alCons([]any{alSym("sub-i"), 3, 3, 16}, __th_12)
	__th_14 := alCons([]any{alSym("cbnz"), 3, ".Lr4m_rlp"}, __th_13)
	__th_15 := alCons([]any{alSym("b"), ".Lr4m_done"}, __th_14)
	return alCons([]any{alSym("lbl"), ".Lr4m_gen"}, __th_15)
}

// Emit `rt_r4_macc_u8_hw(x0=dst, x1=ptrs, x2=spec, x3=cnt16, x4=mode) -> x0=0`.
// Unified 32-bit NEON `mla.4s` handling all |c_k| <= 65535 and all st_k in {0,1,2,3,4,-2,-4} at 16 B/iter,
// with a single-pass `ld3`/`ld4` fast path for packed 3-channel RGB24/BGR24/RGBA/BGRA.
// local
func xaR4aMaccU8Ir(lbl any) any {
	a0 := func() any {
		__th_1 := []any{[]any{alSym("lbl"), lbl}}
		__th_2 := alCons([]any{alSym("sub-i"), 31, 31, 48}, __th_1)
		__th_3 := alCons([]any{alSym("ldr-x"), 5, 2, 80}, __th_2)
		__th_4 := alCons(xaR4aR2(1308888064, 5, 5), __th_3)
		__th_5 := alCons([]any{alSym("ldr-x"), 6, 2, 88}, __th_4)
		__th_6 := alCons([]any{alSym("sub-r"), 6, 31, 6}, __th_5)
		__th_7 := alCons(xaR4aR2(1308888064, 6, 6), __th_6)
		return alCons([]any{alSym("ldr-x"), 12, 2, 0}, __th_7)
	}()
	a0b := xaBeA64EmitImm64Onto(
		6,
		1012760212052510728,
		xaBeA64EmitImm64Onto(5, 434038829347897344, xaR4aMaccRgbFast(a0)),
	)
	a1 := func() any {
		__th_1 := a0b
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
		__th_14 := alCons([]any{alSym("lbl"), ".Lr4m_out"}, __th_13)
		__th_15 := alCons([]any{alSym("v-mov"), 0, 5}, __th_14)
		__th_16 := alCons([]any{alSym("v-mov"), 1, 5}, __th_15)
		__th_17 := alCons([]any{alSym("v-mov"), 2, 5}, __th_16)
		__th_18 := alCons([]any{alSym("v-mov"), 3, 5}, __th_17)
		__th_19 := alCons([]any{alSym("movz"), 8, 0, 0}, __th_18)
		__th_20 := alCons([]any{alSym("lbl"), ".Lr4m_in"}, __th_19)
		__th_21 := alCons([]any{alSym("ubfm"), 13, 8, 61, 60}, __th_20)
		__th_22 := alCons([]any{alSym("add-r"), 14, 17, 13}, __th_21)
		__th_23 := alCons([]any{alSym("ldr-x"), 9, 14, 0}, __th_22)
		__th_24 := alCons([]any{alSym("add-r"), 15, 2, 13}, __th_23)
		return alCons([]any{alSym("ldr-x"), 10, 15, 48}, __th_24)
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
			__th_31 := alCons([]any{alSym("lbl"), ".Lr4m_done"}, __th_30)
			__th_32 := alCons([]any{alSym("add-i"), 31, 31, 48}, __th_31)
			__th_33 := alCons([]any{alSym("movz"), 0, 0, 0}, __th_32)
			__th_34 := alCons([]any{alSym("str-x"), 31, 28, 224}, __th_33)
			return alCons([]any{alSym("ret")}, __th_34)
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
				alTruthy(xaBeA64CompactExitTrapP(alHead(alTail(alVecRef(v, alWrap((j + 1))))))) &&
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
																											xaAirOptLvVecToList(v, p2, e2, nil),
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
		pl := xaWordZivLast(ps)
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
			tail := func() any { if (p2 < n) { return xaAirOptLvVecToList(v, p2, e2, nil) }; return nil }()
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
					xaAirSroaCloAliasPs(alTail(ps), xt, dropM),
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

// Emit AArch64 VP8 32-bit big-endian bool refill (`rev w0, w0`) into MSB-aligned (x24=val, x26=bits, x23=src_p, x22=s_lim).
// local
func xaR5aVp8Refill(minb any, leof any, lbl any, acc any) any {
	__th_1 := acc
	__th_2 := alCons([]any{alSym("cmp-i"), 26, minb}, __th_1)
	__th_3 := alCons([]any{alSym("bcond"), "ge", lbl}, __th_2)
	__th_4 := alCons([]any{alSym("cmp-r"), 23, 22}, __th_3)
	__th_5 := alCons([]any{alSym("bcond"), "hi", leof}, __th_4)
	__th_6 := alCons([]any{alSym("ldr-w"), 0, 23, 0}, __th_5)
	__th_7 := alCons([]any{alSym("raw-u32"), 1522534400}, __th_6)
	__th_8 := alCons([]any{alSym("movz"), 1, 24, 0}, __th_7)
	__th_9 := alCons([]any{alSym("sub-r"), 1, 1, 26}, __th_8)
	__th_10 := alCons([]any{alSym("lslv"), 0, 0, 1}, __th_9)
	__th_11 := alCons([]any{alSym("orr-r"), 24, 24, 0}, __th_10)
	__th_12 := alCons([]any{alSym("add-i"), 26, 26, 32}, __th_11)
	__th_13 := alCons([]any{alSym("add-i"), 23, 23, 4}, __th_12)
	return alCons([]any{alSym("lbl"), lbl}, __th_13)
}

// Emit cold 2-insn refill check calling shared `.Lr5a_vd_rf32` stub (saves 40B/site on rare >1/CAT/sign paths).
// local
func xaR5aVp8RefillC(minb any, lbl any, acc any) any {
	__th_1 := acc
	__th_2 := alCons([]any{alSym("cmp-i"), 26, minb}, __th_1)
	__th_3 := alCons([]any{alSym("bcond"), "ge", lbl}, __th_2)
	__th_4 := alCons([]any{alSym("bl"), ".Lr5a_vd_rf32"}, __th_3)
	return alCons([]any{alSym("lbl"), lbl}, __th_4)
}

// Emit single-branch ARMv8 VP8 bool bit decode using fused `subs x2, x24, x1, lsl #56` + 1-cycle `clz`.
// Input: x0=prob (0..255); jumps to lzero on bit=0, falls through on bit=1. Clobbers x0, x1, x2.
// local
func xaR5aVp8BitJ0(lzero any, lone any, acc any) any {
	__th_1 := acc
	__th_2 := alCons([]any{alSym("mul"), 0, 0, 25}, __th_1)
	__th_3 := alCons([]any{alSym("ubfm"), 0, 0, 8, 63}, __th_2)
	__th_4 := alCons([]any{alSym("add-i"), 1, 0, 1}, __th_3)
	__th_5 := alCons([]any{alSym("raw-u32"), 3942769410}, __th_4)
	__th_6 := alCons([]any{alSym("bcond"), "hs", lone}, __th_5)
	__th_7 := alCons([]any{alSym("raw-u32"), 1522536482}, __th_6)
	__th_8 := alCons([]any{alSym("sub-i"), 2, 2, 24}, __th_7)
	__th_9 := alCons([]any{alSym("lslv"), 25, 1, 2}, __th_8)
	__th_10 := alCons([]any{alSym("sub-i"), 25, 25, 1}, __th_9)
	__th_11 := alCons([]any{alSym("lslv"), 24, 24, 2}, __th_10)
	__th_12 := alCons([]any{alSym("sub-r"), 26, 26, 2}, __th_11)
	__th_13 := alCons([]any{alSym("b"), lzero}, __th_12)
	__th_14 := alCons([]any{alSym("lbl"), lone}, __th_13)
	__th_15 := alCons([]any{alSym("mov-rr"), 24, 2}, __th_14)
	__th_16 := alCons([]any{alSym("sub-r"), 25, 25, 0}, __th_15)
	__th_17 := alCons([]any{alSym("raw-u32"), 1522537249}, __th_16)
	__th_18 := alCons([]any{alSym("sub-i"), 1, 1, 24}, __th_17)
	__th_19 := alCons([]any{alSym("lslv"), 25, 25, 1}, __th_18)
	__th_20 := alCons([]any{alSym("sub-i"), 25, 25, 1}, __th_19)
	__th_21 := alCons([]any{alSym("lslv"), 24, 24, 1}, __th_20)
	return alCons([]any{alSym("sub-r"), 26, 26, 1}, __th_21)
}

// Emit mirror single-branch ARMv8 VP8 bool bit decode: jumps to lone on bit=1, falls through on bit=0. Clobbers x0, x1, x2.
// local
func xaR5aVp8BitJ1(lone any, lzero any, acc any) any {
	__th_1 := acc
	__th_2 := alCons([]any{alSym("mul"), 0, 0, 25}, __th_1)
	__th_3 := alCons([]any{alSym("ubfm"), 0, 0, 8, 63}, __th_2)
	__th_4 := alCons([]any{alSym("add-i"), 1, 0, 1}, __th_3)
	__th_5 := alCons([]any{alSym("raw-u32"), 3942769410}, __th_4)
	__th_6 := alCons([]any{alSym("bcond"), "lo", lzero}, __th_5)
	__th_7 := alCons([]any{alSym("mov-rr"), 24, 2}, __th_6)
	__th_8 := alCons([]any{alSym("sub-r"), 25, 25, 0}, __th_7)
	__th_9 := alCons([]any{alSym("raw-u32"), 1522537249}, __th_8)
	__th_10 := alCons([]any{alSym("sub-i"), 1, 1, 24}, __th_9)
	__th_11 := alCons([]any{alSym("lslv"), 25, 25, 1}, __th_10)
	__th_12 := alCons([]any{alSym("sub-i"), 25, 25, 1}, __th_11)
	__th_13 := alCons([]any{alSym("lslv"), 24, 24, 1}, __th_12)
	__th_14 := alCons([]any{alSym("sub-r"), 26, 26, 1}, __th_13)
	__th_15 := alCons([]any{alSym("b"), lone}, __th_14)
	__th_16 := alCons([]any{alSym("lbl"), lzero}, __th_15)
	__th_17 := alCons([]any{alSym("raw-u32"), 1522536482}, __th_16)
	__th_18 := alCons([]any{alSym("sub-i"), 2, 2, 24}, __th_17)
	__th_19 := alCons([]any{alSym("lslv"), 25, 1, 2}, __th_18)
	__th_20 := alCons([]any{alSym("sub-i"), 25, 25, 1}, __th_19)
	__th_21 := alCons([]any{alSym("lslv"), 24, 24, 2}, __th_20)
	return alCons([]any{alSym("sub-r"), 26, 26, 2}, __th_21)
}

// Helper: save or restore consecutive GP registers r0..r1 at [sp + off] (+8 each).
// local
func xaR5aLpf16SpRegs(op any, r0 any, r1 any, off any, acc any) any {
	if (r0 > r1) {
		return acc
	} else {
		return xaR5aLpf16SpRegs(op, (r0 + 1), r1, (off + 8), alCons([]any{op, r0, 31, off}, acc))
	}
}

// Emit AArch64 whole-row VP8 Partition 0 intra-mode bool decoder `.Lr5a_vp8_p0` (`rt_r5_vp8_lpf_hw` bits16..19 == 9).
// Entry: x0=0x90000|(send<<20), x1=v8tab, x2=s_base, x3=p0_off. Writes meta[mb_w*20] into v8tab[1456..], atomic top commit!
func xaR5aVp8P0RowOnto(acc any) any {
	__th_1 := acc
	__th_2 := alCons([]any{alSym("lbl"), ".Lr5a_vp8_p0"}, __th_1)
	__th_3 := alCons([]any{alSym("sub-i"), 31, 31, 144}, __th_2)
	__th_4 := xaR5aLpf16SpRegs(alSym("str-x"), 19, 27, 64, __th_3)
	__th_5 := alCons([]any{alSym("mov-rr"), 19, 1}, __th_4)
	__th_6 := alCons([]any{alSym("add-r"), 20, 1, 3}, __th_5)
	__th_7 := alCons([]any{alSym("str-x"), 2, 31, 0}, __th_6)
	__th_8 := alCons([]any{alSym("ubfm"), 0, 0, 20, 63}, __th_7)
	__th_9 := alCons([]any{alSym("add-r"), 22, 2, 0}, __th_8)
	__th_10 := alCons([]any{alSym("sub-i"), 22, 22, 4}, __th_9)
	__th_11 := alCons([]any{alSym("ldr-x"), 23, 20, 0}, __th_10)
	__th_12 := alCons([]any{alSym("add-r"), 23, 23, 2}, __th_11)
	__th_13 := alCons([]any{alSym("ldr-x"), 24, 20, 8}, __th_12)
	__th_14 := alCons([]any{alSym("ldr-x"), 25, 20, 16}, __th_13)
	__th_15 := alCons([]any{alSym("sub-i"), 25, 25, 1}, __th_14)
	__th_16 := alCons([]any{alSym("ldr-x"), 26, 20, 24}, __th_15)
	__th_17 := alCons([]any{alSym("movn"), 1, 6, 0}, __th_16)
	__th_18 := alCons([]any{alSym("cmp-r"), 26, 1}, __th_17)
	__th_19 := alCons([]any{alSym("bcond"), "ge", ".Lr5ap_shi"}, __th_18)
	__th_20 := alCons([]any{alSym("movz"), 24, 0, 0}, __th_19)
	__th_21 := alCons([]any{alSym("b"), ".Lr5ap_shd"}, __th_20)
	__th_22 := alCons([]any{alSym("lbl"), ".Lr5ap_shi"}, __th_21)
	__th_23 := alCons([]any{alSym("movz"), 1, 56, 0}, __th_22)
	__th_24 := alCons([]any{alSym("sub-r"), 1, 1, 26}, __th_23)
	__th_25 := alCons([]any{alSym("lslv"), 24, 24, 1}, __th_24)
	__th_26 := alCons([]any{alSym("lbl"), ".Lr5ap_shd"}, __th_25)
	__th_27 := alCons([]any{alSym("str-x"), 23, 31, 24}, __th_26)
	__th_28 := alCons([]any{alSym("str-x"), 24, 31, 32}, __th_27)
	__th_29 := alCons([]any{alSym("str-x"), 25, 31, 40}, __th_28)
	__th_30 := alCons([]any{alSym("str-x"), 26, 31, 48}, __th_29)
	__th_31 := alCons([]any{alSym("ldr-x"), 27, 20, 32}, __th_30)
	__th_32 := alCons([]any{alSym("ldr-x"), 0, 20, 40}, __th_31)
	__th_33 := alCons([]any{alSym("str-x"), 0, 31, 8}, __th_32)
	__th_34 := alCons([]any{alSym("str-w"), 31, 31, 60}, __th_33)
	__th_35 := alCons([]any{alSym("str-x"), 31, 31, 16}, __th_34)
	__th_36 := alCons([]any{alSym("add-i"), 21, 19, 1456}, __th_35)
	__th_37 := alCons([]any{alSym("lbl"), ".Lr5ap_mlp"}, __th_36)
	__th_38 := alCons([]any{alSym("ldr-x"), 0, 31, 16}, __th_37)
	__th_39 := alCons([]any{alSym("ldr-x"), 1, 31, 8}, __th_38)
	__th_40 := alCons([]any{alSym("cmp-r"), 0, 1}, __th_39)
	__th_41 := alCons([]any{alSym("bcond"), "hs", ".Lr5ap_ok"}, __th_40)
	__th_42 := alCons([]any{alSym("add-i"), 6, 20, 984}, __th_41)
	__th_43 := alCons([]any{alSym("ldr-rw"), 7, 6, 0, 1}, __th_42)
	__th_44 := alCons([]any{alSym("str-w"), 7, 31, 56}, __th_43)
	__th_45 := xaR5aVp8Refill(21, ".Lr5ap_eof", ".Lr5ap_rfa", __th_44)
	__th_46 := alCons([]any{alSym("movz"), 2, 0, 0}, __th_45)
	__th_47 := alCons([]any{alSym("ubfm"), 0, 27, 0, 0}, __th_46)
	__th_48 := alCons([]any{alSym("cbz"), 0, ".Lr5ap_segd"}, __th_47)
	__th_49 := alCons([]any{alSym("ubfm"), 0, 27, 16, 23}, __th_48)
	__th_50 := xaR5aVp8BoolVal(".Lr5ap_psg", __th_49)
	__th_51 := alCons([]any{alSym("ubfm"), 0, 27, 24, 31}, __th_50)
	__th_52 := alCons([]any{alSym("ubfm"), 1, 27, 32, 39}, __th_51)
	__th_53 := alCons([]any{alSym("cmp-i"), 2, 0}, __th_52)
	__th_54 := alCons([]any{alSym("csel"), 0, 1, 0, "ne"}, __th_53)
	__th_55 := alCons([]any{alSym("mov-rr"), 8, 2}, __th_54)
	__th_56 := xaR5aVp8BoolVal(".Lr5ap_psa", __th_55)
	__th_57 := alCons([]any{alSym("add-r-lsl"), 2, 2, 8, 1}, __th_56)
	__th_58 := alCons([]any{alSym("lbl"), ".Lr5ap_segd"}, __th_57)
	__th_59 := alCons([]any{alSym("str-b"), 2, 21, 0}, __th_58)
	__th_60 := alCons([]any{alSym("movz"), 2, 0, 0}, __th_59)
	__th_61 := alCons([]any{alSym("ubfm"), 0, 27, 1, 1}, __th_60)
	__th_62 := alCons([]any{alSym("cbz"), 0, ".Lr5ap_skd"}, __th_61)
	__th_63 := alCons([]any{alSym("ubfm"), 0, 27, 8, 15}, __th_62)
	__th_64 := xaR5aVp8BoolVal(".Lr5ap_psk", __th_63)
	__th_65 := alCons([]any{alSym("lbl"), ".Lr5ap_skd"}, __th_64)
	__th_66 := alCons([]any{alSym("str-b"), 2, 21, 1}, __th_65)
	__th_67 := xaR5aVp8Refill(21, ".Lr5ap_eof", ".Lr5ap_rfy", __th_66)
	__th_68 := alCons([]any{alSym("movz"), 0, 145, 0}, __th_67)
	__th_69 := xaR5aVp8BitJ0(".Lr5ap_i4", ".Lr5ap_pym", __th_68)
	__th_70 := alCons([]any{alSym("str-b"), 31, 21, 2}, __th_69)
	__th_71 := alCons([]any{alSym("movz"), 0, 156, 0}, __th_70)
	__th_72 := xaR5aVp8BoolVal(".Lr5ap_pya", __th_71)
	__th_73 := alCons([]any{alSym("movz"), 0, 163, 0}, __th_72)
	__th_74 := alCons([]any{alSym("movz"), 1, 128, 0}, __th_73)
	__th_75 := alCons([]any{alSym("cmp-i"), 2, 0}, __th_74)
	__th_76 := alCons([]any{alSym("csel"), 0, 1, 0, "ne"}, __th_75)
	__th_77 := alCons([]any{alSym("mov-rr"), 8, 2}, __th_76)
	__th_78 := xaR5aVp8BoolVal(".Lr5ap_pyb", __th_77)
	__th_79 := alCons([]any{alSym("cbnz"), 8, ".Lr5ap_ymb"}, __th_78)
	__th_80 := alCons([]any{alSym("add-r"), 2, 2, 2}, __th_79)
	__th_81 := alCons([]any{alSym("b"), ".Lr5ap_ymst"}, __th_80)
	__th_82 := alCons([]any{alSym("lbl"), ".Lr5ap_ymb"}, __th_81)
	__th_83 := alCons([]any{alSym("movz"), 0, 3, 0}, __th_82)
	__th_84 := alCons([]any{alSym("sub-r-lsl"), 2, 0, 2, 1}, __th_83)
	__th_85 := alCons([]any{alSym("lbl"), ".Lr5ap_ymst"}, __th_84)
	__th_86 := alCons([]any{alSym("str-b"), 2, 21, 4}, __th_85)
	__th_87 := alCons([]any{alSym("orr-r-lsl"), 2, 2, 2, 8}, __th_86)
	__th_88 := alCons([]any{alSym("orr-r-lsl"), 2, 2, 2, 16}, __th_87)
	__th_89 := alCons([]any{alSym("str-w"), 2, 31, 60}, __th_88)
	__th_90 := alCons([]any{alSym("b"), ".Lr5ap_uv"}, __th_89)
	__th_91 := alCons([]any{alSym("lbl"), ".Lr5ap_i4"}, __th_90)
	__th_92 := alCons([]any{alSym("movz"), 0, 1, 0}, __th_91)
	__th_93 := alCons([]any{alSym("str-b"), 0, 21, 2}, __th_92)
	__th_94 := alCons([]any{alSym("movz"), 8, 0, 0}, __th_93)
	__th_95 := alCons([]any{alSym("lbl"), ".Lr5ap_blp"}, __th_94)
	__th_96 := alCons([]any{alSym("cmp-i"), 8, 16}, __th_95)
	__th_97 := alCons([]any{alSym("bcond"), "hs", ".Lr5ap_uv"}, __th_96)
	__th_98 := alCons([]any{alSym("ubfm"), 0, 8, 0, 1}, __th_97)
	__th_99 := alCons([]any{alSym("add-i"), 6, 31, 56}, __th_98)
	__th_100 := alCons([]any{alSym("ldr-rb"), 7, 6, 0, 0}, __th_99)
	__th_101 := alCons([]any{alSym("cbnz"), 0, ".Lr5ap_lmok"}, __th_100)
	__th_102 := alCons([]any{alSym("ubfm"), 1, 8, 2, 3}, __th_101)
	__th_103 := alCons([]any{alSym("add-i"), 6, 31, 60}, __th_102)
	__th_104 := alCons([]any{alSym("ldr-rb"), 9, 6, 1, 0}, __th_103)
	__th_105 := alCons([]any{alSym("lbl"), ".Lr5ap_lmok"}, __th_104)
	__th_106 := alCons([]any{alSym("add-r-lsl"), 0, 7, 7, 2}, __th_105)
	__th_107 := alCons([]any{alSym("add-r"), 0, 0, 0}, __th_106)
	__th_108 := alCons([]any{alSym("add-r"), 0, 0, 9}, __th_107)
	__th_109 := alCons([]any{alSym("add-r-lsl"), 7, 0, 0, 3}, __th_108)
	__th_110 := alCons([]any{alSym("add-r"), 7, 7, 20}, __th_109)
	__th_111 := alCons([]any{alSym("add-i"), 7, 7, 64}, __th_110)
	__th_112 := xaR5aVp8Refill(8, ".Lr5ap_eof", ".Lr5ap_rf0", __th_111)
	__th_113 := alCons([]any{alSym("ldr-b"), 0, 7, 0}, __th_112)
	__th_114 := xaR5aVp8BitJ0(".Lr5ap_bmdc", ".Lr5ap_pb0", __th_113)
	__th_115 := alCons([]any{alSym("movz"), 10, 1, 0}, __th_114)
	__th_116 := alCons([]any{alSym("lbl"), ".Lr5ap_tlp"}, __th_115)
	__th_117 := xaR5aVp8Refill(8, ".Lr5ap_eof", ".Lr5ap_rfb", __th_116)
	__th_118 := alCons([]any{alSym("ldr-rb"), 0, 7, 10, 0}, __th_117)
	__th_119 := xaR5aVp8BitJ0(".Lr5ap_bmz", ".Lr5ap_bmo", __th_118)
	__th_120 := alCons([]any{alSym("add-i"), 6, 20, 965}, __th_119)
	__th_121 := alCons([]any{alSym("add-r-lsl"), 6, 6, 10, 1}, __th_120)
	__th_122 := alCons([]any{alSym("ldr-b"), 10, 6, 0}, __th_121)
	__th_123 := alCons([]any{alSym("b"), ".Lr5ap_bmg"}, __th_122)
	__th_124 := alCons([]any{alSym("lbl"), ".Lr5ap_bmz"}, __th_123)
	__th_125 := alCons([]any{alSym("add-i"), 6, 20, 964}, __th_124)
	__th_126 := alCons([]any{alSym("add-r-lsl"), 6, 6, 10, 1}, __th_125)
	__th_127 := alCons([]any{alSym("ldr-b"), 10, 6, 0}, __th_126)
	__th_128 := alCons([]any{alSym("lbl"), ".Lr5ap_bmg"}, __th_127)
	__th_129 := alCons([]any{alSym("sbfm"), 10, 10, 0, 7}, __th_128)
	__th_130 := alCons([]any{alSym("cmp-i"), 10, 0}, __th_129)
	__th_131 := alCons([]any{alSym("bcond"), "gt", ".Lr5ap_tlp"}, __th_130)
	__th_132 := alCons([]any{alSym("sub-r"), 9, 31, 10}, __th_131)
	__th_133 := alCons([]any{alSym("b"), ".Lr5ap_bmst"}, __th_132)
	__th_134 := alCons([]any{alSym("lbl"), ".Lr5ap_bmdc"}, __th_133)
	__th_135 := alCons([]any{alSym("movz"), 9, 0, 0}, __th_134)
	__th_136 := alCons([]any{alSym("lbl"), ".Lr5ap_bmst"}, __th_135)
	__th_137 := alCons([]any{alSym("add-i"), 6, 21, 4}, __th_136)
	__th_138 := alCons([]any{alSym("str-rb"), 9, 6, 8, 0}, __th_137)
	__th_139 := alCons([]any{alSym("ubfm"), 0, 8, 0, 1}, __th_138)
	__th_140 := alCons([]any{alSym("add-i"), 6, 31, 56}, __th_139)
	__th_141 := alCons([]any{alSym("str-rb"), 9, 6, 0, 0}, __th_140)
	__th_142 := alCons([]any{alSym("cmp-i"), 0, 3}, __th_141)
	__th_143 := alCons([]any{alSym("bcond"), "ne", ".Lr5ap_bnx"}, __th_142)
	__th_144 := alCons([]any{alSym("ubfm"), 1, 8, 2, 3}, __th_143)
	__th_145 := alCons([]any{alSym("add-i"), 6, 31, 60}, __th_144)
	__th_146 := alCons([]any{alSym("str-rb"), 9, 6, 1, 0}, __th_145)
	__th_147 := alCons([]any{alSym("lbl"), ".Lr5ap_bnx"}, __th_146)
	__th_148 := alCons([]any{alSym("add-i"), 8, 8, 1}, __th_147)
	__th_149 := alCons([]any{alSym("b"), ".Lr5ap_blp"}, __th_148)
	__th_150 := alCons([]any{alSym("lbl"), ".Lr5ap_uv"}, __th_149)
	__th_151 := xaR5aVp8Refill(21, ".Lr5ap_eof", ".Lr5ap_rfc", __th_150)
	__th_152 := alCons([]any{alSym("movz"), 0, 142, 0}, __th_151)
	__th_153 := xaR5aVp8BoolVal(".Lr5ap_pua", __th_152)
	__th_154 := alCons([]any{alSym("cbz"), 2, ".Lr5ap_uvst"}, __th_153)
	__th_155 := alCons([]any{alSym("movz"), 0, 114, 0}, __th_154)
	__th_156 := xaR5aVp8BoolVal(".Lr5ap_pub", __th_155)
	__th_157 := alCons([]any{alSym("cbnz"), 2, ".Lr5ap_uvh"}, __th_156)
	__th_158 := alCons([]any{alSym("movz"), 2, 2, 0}, __th_157)
	__th_159 := alCons([]any{alSym("b"), ".Lr5ap_uvst"}, __th_158)
	__th_160 := alCons([]any{alSym("lbl"), ".Lr5ap_uvh"}, __th_159)
	__th_161 := alCons([]any{alSym("movz"), 0, 183, 0}, __th_160)
	__th_162 := xaR5aVp8BoolVal(".Lr5ap_puc", __th_161)
	__th_163 := alCons([]any{alSym("movz"), 0, 3, 0}, __th_162)
	__th_164 := alCons([]any{alSym("sub-r-lsl"), 2, 0, 2, 1}, __th_163)
	__th_165 := alCons([]any{alSym("lbl"), ".Lr5ap_uvst"}, __th_164)
	__th_166 := alCons([]any{alSym("str-b"), 2, 21, 3}, __th_165)
	__th_167 := alCons([]any{alSym("add-i"), 21, 21, 20}, __th_166)
	__th_168 := alCons([]any{alSym("ldr-x"), 0, 31, 16}, __th_167)
	__th_169 := alCons([]any{alSym("add-i"), 0, 0, 1}, __th_168)
	__th_170 := alCons([]any{alSym("str-x"), 0, 31, 16}, __th_169)
	__th_171 := alCons([]any{alSym("b"), ".Lr5ap_mlp"}, __th_170)
	__th_172 := alCons([]any{alSym("lbl"), ".Lr5ap_eof"}, __th_171)
	__th_173 := alCons([]any{alSym("ldr-x"), 23, 31, 24}, __th_172)
	__th_174 := alCons([]any{alSym("ldr-x"), 24, 31, 32}, __th_173)
	__th_175 := alCons([]any{alSym("ldr-x"), 25, 31, 40}, __th_174)
	__th_176 := alCons([]any{alSym("ldr-x"), 26, 31, 48}, __th_175)
	__th_177 := alCons([]any{alSym("movz"), 7, 2, 0}, __th_176)
	__th_178 := alCons([]any{alSym("b"), ".Lr5ap_fin"}, __th_177)
	__th_179 := alCons([]any{alSym("lbl"), ".Lr5ap_ok"}, __th_178)
	__th_180 := alCons([]any{alSym("movz"), 0, 0, 0}, __th_179)
	__th_181 := alCons([]any{alSym("ldr-x"), 1, 31, 8}, __th_180)
	__th_182 := alCons([]any{alSym("add-i"), 6, 19, 1456}, __th_181)
	__th_183 := alCons([]any{alSym("add-i"), 8, 20, 984}, __th_182)
	__th_184 := alCons([]any{alSym("lbl"), ".Lr5ap_cmtlp"}, __th_183)
	__th_185 := alCons([]any{alSym("cmp-r"), 0, 1}, __th_184)
	__th_186 := alCons([]any{alSym("bcond"), "hs", ".Lr5ap_cmtdn"}, __th_185)
	__th_187 := alCons([]any{alSym("ldr-b"), 2, 6, 2}, __th_186)
	__th_188 := alCons([]any{alSym("cbnz"), 2, ".Lr5ap_cmti"}, __th_187)
	__th_189 := alCons([]any{alSym("ldr-b"), 2, 6, 4}, __th_188)
	__th_190 := alCons([]any{alSym("orr-r-lsl"), 2, 2, 2, 8}, __th_189)
	__th_191 := alCons([]any{alSym("orr-r-lsl"), 2, 2, 2, 16}, __th_190)
	__th_192 := alCons([]any{alSym("b"), ".Lr5ap_cmtst"}, __th_191)
	__th_193 := alCons([]any{alSym("lbl"), ".Lr5ap_cmti"}, __th_192)
	__th_194 := alCons([]any{alSym("ldr-w"), 2, 6, 16}, __th_193)
	__th_195 := alCons([]any{alSym("lbl"), ".Lr5ap_cmtst"}, __th_194)
	__th_196 := alCons([]any{alSym("str-w"), 2, 8, 0}, __th_195)
	__th_197 := alCons([]any{alSym("add-i"), 6, 6, 20}, __th_196)
	__th_198 := alCons([]any{alSym("add-i"), 8, 8, 4}, __th_197)
	__th_199 := alCons([]any{alSym("add-i"), 0, 0, 1}, __th_198)
	__th_200 := alCons([]any{alSym("b"), ".Lr5ap_cmtlp"}, __th_199)
	__th_201 := alCons([]any{alSym("lbl"), ".Lr5ap_cmtdn"}, __th_200)
	__th_202 := alCons([]any{alSym("movz"), 7, 1, 0}, __th_201)
	__th_203 := alCons([]any{alSym("lbl"), ".Lr5ap_fin"}, __th_202)
	__th_204 := alCons([]any{alSym("movn"), 1, 6, 0}, __th_203)
	__th_205 := alCons([]any{alSym("cmp-r"), 26, 1}, __th_204)
	__th_206 := alCons([]any{alSym("bcond"), "ge", ".Lr5ap_sho"}, __th_205)
	__th_207 := alCons([]any{alSym("movz"), 24, 0, 0}, __th_206)
	__th_208 := alCons([]any{alSym("b"), ".Lr5ap_shod"}, __th_207)
	__th_209 := alCons([]any{alSym("lbl"), ".Lr5ap_sho"}, __th_208)
	__th_210 := alCons([]any{alSym("movz"), 1, 56, 0}, __th_209)
	__th_211 := alCons([]any{alSym("sub-r"), 1, 1, 26}, __th_210)
	__th_212 := alCons([]any{alSym("lsrv"), 24, 24, 1}, __th_211)
	__th_213 := alCons([]any{alSym("lbl"), ".Lr5ap_shod"}, __th_212)
	__th_214 := alCons([]any{alSym("ldr-x"), 2, 31, 0}, __th_213)
	__th_215 := alCons([]any{alSym("sub-r"), 23, 23, 2}, __th_214)
	__th_216 := alCons([]any{alSym("add-i"), 25, 25, 1}, __th_215)
	__th_217 := alCons([]any{alSym("str-x"), 23, 20, 0}, __th_216)
	__th_218 := alCons([]any{alSym("str-x"), 24, 20, 8}, __th_217)
	__th_219 := alCons([]any{alSym("str-x"), 25, 20, 16}, __th_218)
	__th_220 := alCons([]any{alSym("str-x"), 26, 20, 24}, __th_219)
	__th_221 := alCons([]any{alSym("str-x"), 7, 20, 56}, __th_220)
	__th_222 := xaR5aLpf16SpRegs(alSym("ldr-x"), 19, 27, 64, __th_221)
	__th_223 := alCons([]any{alSym("add-i"), 31, 31, 144}, __th_222)
	__th_224 := alCons([]any{alSym("movz"), 0, 1, 0}, __th_223)
	return alCons([]any{alSym("b"), ".Lr5l_exit"}, __th_224)
}

// Helper: apply signed saturating delta d (v20) to u8 vector reg r (via XOR 0x80 with hoisted v29): add when add-p, else sub.
// local
func xaR5aLpf16Apply(r any, d any, addP any, acc any) any {
	__th_1 := acc
	__th_2 := alCons([]any{alSym("v-eor"), alSym("b16"), r, r, 29}, __th_1)
	__th_3 := alCons(xaR4aR3(func() any { if alTruthy(addP) { return 1310723072 }; return 1310731264 }(), r, r, d), __th_2)
	return alCons([]any{alSym("v-eor"), alSym("b16"), r, r, 29}, __th_3)
}

// Helper: compute MB filter delta v20 = sqxtn/2(sshr.8h(a_nh_lo/hi (v18/v19) * fac + 63 (v21), 7)).
// local
func xaR5aLpf16MbDelta(fac any, acc any) any {
	__th_1 := acc
	__th_2 := alCons([]any{alSym("movz"), 14, fac, 0}, __th_1)
	__th_3 := alCons(xaR4aR2(1308756992, 28, 14), __th_2)
	__th_4 := alCons(xaR4aR3(1314954240, 20, 18, 28), __th_3)
	__th_5 := alCons(xaR4aR3(1314954240, 28, 19, 28), __th_4)
	__th_6 := alCons([]any{alSym("v-add"), alSym("h8"), 20, 20, 21}, __th_5)
	__th_7 := alCons([]any{alSym("v-add"), alSym("h8"), 28, 28, 21}, __th_6)
	__th_8 := alCons(xaR4aR2(1327039488, 20, 20), __th_7)
	__th_9 := alCons(xaR4aR2(1327039488, 28, 28), __th_8)
	__th_10 := alCons(xaR4aR2(237062144, 20, 20), __th_9)
	return alCons(xaR4aR2(1310803968, 20, 28), __th_10)
}

// Helper: emit all 3 dual-8x8 transpose stages of `.Lr5alp_tr16` (st=0: 8b, st=1: 16b, st=2: 32b+vmov) with zero quoted data.
// local
func xaR5aTr16Emit(st any, k any, acc any) any {
	if (st >= 3) {
		return acc
	} else if (k >= 4) {
		return xaR5aTr16Emit((st + 1), 0, acc)
	} else if (st == 0) {
		s := (k * 2)
		return xaR5aTr16Emit(
			0,
			(k + 1),
			alCons(xaR4aR3(1308649472, (17 + s), s, (s + 1)), alCons(xaR4aR3(1308633088, (16 + s), s, (s + 1)), acc)),
		)
	} else if (st == 1) {
		d0 := ((alDiv(k, 2) * 4) + alMod(k, 2))
		s0 := (16 + d0)
		return xaR5aTr16Emit(
			1,
			(k + 1),
			alCons(xaR4aR3(1312843776, (d0 + 2), s0, (s0 + 2)), alCons(xaR4aR3(1312827392, d0, s0, (s0 + 2)), acc)),
		)
	} else {
		return xaR5aTr16Emit(
			2,
			(k + 1),
			alCons([]any{alSym("v-mov"), k, (k + 16)}, alCons(xaR4aR3(1317038080, (k + 4), k, (k + 4)), alCons(xaR4aR3(1317021696, (k + 16), k, (k + 4)), acc))),
		)
	}
}

// Helper: emit vertical LPF write-back loop body (shift sh, store op1 + optional str-h, for [x7] & [x11]) + step.
// local
func xaR5aLpf16VLoop(lbl any, sh any, op1 any, h4P any, retP any, acc any) any {
	a1 := func() any {
		__th_1 := alCons([]any{alSym("lbl"), lbl}, acc)
		__th_2 := alCons([]any{alSym("ldr-x"), 0, 9, 0}, __th_1)
		__th_3 := alCons([]any{alSym("ubfm"), 0, 0, sh, 63}, __th_2)
		return alCons([]any{op1, 0, 7, 0}, __th_3)
	}()
	a2 := func() any { if alTruthy(h4P) { return alCons([]any{alSym("str-h"), 0, 7, 4}, alCons([]any{alSym("ubfm"), 0, 0, 32, 63}, a1)) }; return a1 }()
	a3 := func() any {
		__th_1 := a2
		__th_2 := alCons([]any{alSym("ldr-x"), 0, 9, 64}, __th_1)
		__th_3 := alCons([]any{alSym("ubfm"), 0, 0, sh, 63}, __th_2)
		return alCons([]any{op1, 0, 11, 0}, __th_3)
	}()
	a4 := func() any { if alTruthy(h4P) { return alCons([]any{alSym("str-h"), 0, 11, 4}, alCons([]any{alSym("ubfm"), 0, 0, 32, 63}, a3)) }; return a3 }()
	a5 := func() any {
		__th_1 := a4
		__th_2 := alCons([]any{alSym("add-i"), 9, 9, 8}, __th_1)
		__th_3 := alCons([]any{alSym("add-r"), 7, 7, 20}, __th_2)
		__th_4 := alCons([]any{alSym("add-r"), 11, 11, 20}, __th_3)
		__th_5 := alCons([]any{alSym("sub-i"), 4, 4, 1}, __th_4)
		return alCons([]any{alSym("cbnz"), 4, lbl}, __th_5)
	}()
	if alTruthy(retP) {
		return alCons([]any{alSym("b"), ".Lr5alp_vret"}, a5)
	} else {
		return a5
	}
}

// Emit shared full-16-wide NEON LPF core `.Lr5alp_core` + dual-8x8 16B transpose `.Lr5alp_tr16`.
// Core inputs: v0..v7 (16 lanes p3..q3), v29=dup(128), x5=lim, x6=thresh2, x8=hev, x10=is_mb.
// Core outputs: x14=fmask_any (0 => unmodified), x12=nonhev_any (0 => all-HEV p0/q0 only), v1..v6 updated in-place.
// local
func xaR5aLpf16CoreAndTr(acc any) any {
	__th_1 := acc
	__th_2 := alCons([]any{alSym("lbl"), ".Lr5alp_core"}, __th_1)
	__th_3 := alCons(xaR4aR3(1847620608, 16, 2, 3), __th_2)
	__th_4 := alCons(xaR4aR3(1847620608, 17, 4, 5), __th_3)
	__th_5 := alCons(xaR4aR3(1847616512, 18, 16, 17), __th_4)
	__th_6 := alCons(xaR4aR2(1308691456, 28, 8), __th_5)
	__th_7 := alCons(xaR4aR3(1847604224, 24, 18, 28), __th_6)
	__th_8 := alCons(xaR4aR3(1847620608, 16, 1, 2), __th_7)
	__th_9 := alCons(xaR4aR3(1847616512, 18, 18, 16), __th_8)
	__th_10 := alCons(xaR4aR3(1847620608, 16, 5, 6), __th_9)
	__th_11 := alCons(xaR4aR3(1847616512, 18, 18, 16), __th_10)
	__th_12 := alCons(xaR4aR3(1847620608, 16, 0, 1), __th_11)
	__th_13 := alCons(xaR4aR3(1847616512, 18, 18, 16), __th_12)
	__th_14 := alCons(xaR4aR3(1847620608, 16, 6, 7), __th_13)
	__th_15 := alCons(xaR4aR3(1847616512, 18, 18, 16), __th_14)
	__th_16 := alCons(xaR4aR2(1308691456, 28, 5), __th_15)
	__th_17 := alCons(xaR4aR3(1847606272, 25, 28, 18), __th_16)
	__th_18 := alCons(xaR4aR3(1847620608, 16, 3, 4), __th_17)
	__th_19 := alCons(xaR4aR3(1847620608, 17, 2, 5), __th_18)
	__th_20 := alCons([]any{alSym("add-i"), 14, 6, 1}, __th_19)
	__th_21 := alCons(xaR4aR2(1308756992, 28, 14), __th_20)
	__th_22 := alCons(xaR4aR2(789095424, 18, 16), __th_21)
	__th_23 := alCons(xaR4aR2(789095424, 19, 17), __th_22)
	__th_24 := alCons(xaR4aR2(1326601216, 18, 18), __th_23)
	__th_25 := alCons([]any{alSym("v-add"), alSym("h8"), 18, 18, 19}, __th_24)
	__th_26 := alCons(xaR4aR3(1314927616, 20, 28, 18), __th_25)
	__th_27 := alCons(xaR4aR2(1862837248, 18, 16), __th_26)
	__th_28 := alCons(xaR4aR2(1862837248, 19, 17), __th_27)
	__th_29 := alCons(xaR4aR2(1326601216, 18, 18), __th_28)
	__th_30 := alCons([]any{alSym("v-add"), alSym("h8"), 18, 18, 19}, __th_29)
	__th_31 := alCons(xaR4aR3(1314927616, 21, 28, 18), __th_30)
	__th_32 := alCons(xaR4aR2(237062144, 26, 20), __th_31)
	__th_33 := alCons(xaR4aR2(1310803968, 26, 21), __th_32)
	__th_34 := alCons([]any{alSym("v-and"), alSym("b16"), 25, 25, 26}, __th_33)
	__th_35 := alCons(xaR4aR2(1848682496, 28, 25), __th_34)
	__th_36 := alCons([]any{alSym("v-umov-s"), 14, 28, 0}, __th_35)
	__th_37 := alCons([]any{alSym("cbz"), 14, ".Lr5alp_cret"}, __th_36)
	__th_38 := alCons(xaR4aR3(1314921472, 26, 25, 24), __th_37)
	__th_39 := alCons(xaR4aR2(1848682496, 28, 26), __th_38)
	__th_40 := alCons([]any{alSym("v-umov-s"), 12, 28, 0}, __th_39)
	__th_41 := alCons([]any{alSym("v-eor"), alSym("b16"), 18, 2, 29}, __th_40)
	__th_42 := alCons([]any{alSym("v-eor"), alSym("b16"), 19, 5, 29}, __th_41)
	__th_43 := alCons(xaR4aR3(1310731264, 20, 18, 19), __th_42)
	__th_44 := alCons(xaR4aR2(252224512, 18, 20), __th_43)
	__th_45 := alCons(xaR4aR2(1325966336, 19, 20), __th_44)
	__th_46 := alCons([]any{alSym("movz"), 14, 3, 0}, __th_45)
	__th_47 := alCons(xaR4aR2(1308756992, 28, 14), __th_46)
	__th_48 := alCons(xaR4aR2(789095424, 16, 4), __th_47)
	__th_49 := alCons(xaR4aR2(789095424, 20, 3), __th_48)
	__th_50 := alCons([]any{alSym("v-sub"), alSym("h8"), 16, 16, 20}, __th_49)
	__th_51 := alCons(xaR4aR3(1314954240, 16, 16, 28), __th_50)
	__th_52 := alCons(xaR4aR2(1862837248, 17, 4), __th_51)
	__th_53 := alCons(xaR4aR2(1862837248, 20, 3), __th_52)
	__th_54 := alCons([]any{alSym("v-sub"), alSym("h8"), 17, 17, 20}, __th_53)
	__th_55 := alCons(xaR4aR3(1314954240, 17, 17, 28), __th_54)
	__th_56 := alCons([]any{alSym("v-add"), alSym("h8"), 18, 18, 16}, __th_55)
	__th_57 := alCons([]any{alSym("v-add"), alSym("h8"), 19, 19, 17}, __th_56)
	__th_58 := alCons(xaR4aR2(237062144, 27, 18), __th_57)
	__th_59 := alCons(xaR4aR2(1310803968, 27, 19), __th_58)
	__th_60 := alCons([]any{alSym("v-and"), alSym("b16"), 27, 27, 25}, __th_59)
	__th_61 := alCons([]any{alSym("movz"), 14, 4, 0}, __th_60)
	__th_62 := alCons(xaR4aR2(1308691456, 28, 14), __th_61)
	__th_63 := alCons(xaR4aR3(1310723072, 22, 27, 28), __th_62)
	__th_64 := alCons(xaR4aR2(1326253056, 22, 22), __th_63)
	__th_65 := alCons([]any{alSym("movz"), 14, 3, 0}, __th_64)
	__th_66 := alCons(xaR4aR2(1308691456, 28, 14), __th_65)
	__th_67 := alCons(xaR4aR3(1310723072, 23, 27, 28), __th_66)
	__th_68 := alCons(xaR4aR2(1326253056, 23, 23), __th_67)
	__th_69 := alCons([]any{alSym("cbz"), 10, ".Lr5alp_cin"}, __th_68)
	__th_70 := alCons(xaR4aR3(1314921472, 26, 27, 24), __th_69)
	__th_71 := alCons(xaR4aR2(252224512, 18, 26), __th_70)
	__th_72 := alCons(xaR4aR2(1325966336, 19, 26), __th_71)
	__th_73 := alCons([]any{alSym("movz"), 14, 63, 0}, __th_72)
	__th_74 := alCons(xaR4aR2(1308756992, 21, 14), __th_73)
	__th_75 := xaR5aLpf16MbDelta(27, __th_74)
	__th_76 := alCons([]any{alSym("v-mov"), 28, 24}, __th_75)
	__th_77 := alCons([]any{alSym("v-bsl"), alSym("b16"), 28, 23, 20}, __th_76)
	__th_78 := xaR5aLpf16Apply(3, 28, true, __th_77)
	__th_79 := alCons([]any{alSym("v-mov"), 28, 24}, __th_78)
	__th_80 := alCons([]any{alSym("v-bsl"), alSym("b16"), 28, 22, 20}, __th_79)
	__th_81 := xaR5aLpf16Apply(4, 28, nil, __th_80)
	__th_82 := alCons([]any{alSym("cbz"), 12, ".Lr5alp_cnz"}, __th_81)
	__th_83 := xaR5aLpf16MbDelta(18, __th_82)
	__th_84 := xaR5aLpf16Apply(2, 20, true, __th_83)
	__th_85 := xaR5aLpf16Apply(5, 20, nil, __th_84)
	__th_86 := xaR5aLpf16MbDelta(9, __th_85)
	__th_87 := xaR5aLpf16Apply(1, 20, true, __th_86)
	__th_88 := xaR5aLpf16Apply(6, 20, nil, __th_87)
	__th_89 := alCons([]any{alSym("lbl"), ".Lr5alp_cnz"}, __th_88)
	__th_90 := alCons([]any{alSym("movz"), 14, 1, 0}, __th_89)
	__th_91 := alCons([]any{alSym("lbl"), ".Lr5alp_cret"}, __th_90)
	__th_92 := alCons([]any{alSym("ret")}, __th_91)
	__th_93 := alCons([]any{alSym("lbl"), ".Lr5alp_cin"}, __th_92)
	__th_94 := alCons(xaR4aR2(237062144, 27, 16), __th_93)
	__th_95 := alCons(xaR4aR2(1310803968, 27, 17), __th_94)
	__th_96 := alCons([]any{alSym("v-and"), alSym("b16"), 27, 27, 26}, __th_95)
	__th_97 := alCons([]any{alSym("movz"), 14, 4, 0}, __th_96)
	__th_98 := alCons(xaR4aR2(1308691456, 28, 14), __th_97)
	__th_99 := alCons(xaR4aR3(1310723072, 20, 27, 28), __th_98)
	__th_100 := alCons(xaR4aR2(1326253056, 20, 20), __th_99)
	__th_101 := alCons([]any{alSym("movz"), 14, 3, 0}, __th_100)
	__th_102 := alCons(xaR4aR2(1308691456, 28, 14), __th_101)
	__th_103 := alCons(xaR4aR3(1310723072, 21, 27, 28), __th_102)
	__th_104 := alCons(xaR4aR2(1326253056, 21, 21), __th_103)
	__th_105 := alCons([]any{alSym("v-mov"), 28, 24}, __th_104)
	__th_106 := alCons([]any{alSym("v-bsl"), alSym("b16"), 28, 23, 21}, __th_105)
	__th_107 := xaR5aLpf16Apply(3, 28, true, __th_106)
	__th_108 := alCons([]any{alSym("v-mov"), 28, 24}, __th_107)
	__th_109 := alCons([]any{alSym("v-bsl"), alSym("b16"), 28, 22, 20}, __th_108)
	__th_110 := xaR5aLpf16Apply(4, 28, nil, __th_109)
	__th_111 := alCons([]any{alSym("cbz"), 12, ".Lr5alp_cnz"}, __th_110)
	__th_112 := alCons([]any{alSym("movz"), 14, 1, 0}, __th_111)
	__th_113 := alCons(xaR4aR2(1308756992, 28, 14), __th_112)
	__th_114 := alCons(xaR4aR2(252224512, 18, 20), __th_113)
	__th_115 := alCons(xaR4aR2(1325966336, 19, 20), __th_114)
	__th_116 := alCons([]any{alSym("v-add"), alSym("h8"), 18, 18, 28}, __th_115)
	__th_117 := alCons([]any{alSym("v-add"), alSym("h8"), 19, 19, 28}, __th_116)
	__th_118 := alCons(xaR4aR2(1327432704, 18, 18), __th_117)
	__th_119 := alCons(xaR4aR2(1327432704, 19, 19), __th_118)
	__th_120 := alCons(xaR4aR2(237062144, 20, 18), __th_119)
	__th_121 := alCons(xaR4aR2(1310803968, 20, 19), __th_120)
	__th_122 := xaR5aLpf16Apply(2, 20, true, __th_121)
	__th_123 := xaR5aLpf16Apply(5, 20, nil, __th_122)
	__th_124 := alCons([]any{alSym("b"), ".Lr5alp_cnz"}, __th_123)
	__th_125 := alCons([]any{alSym("lbl"), ".Lr5alp_tr16"}, __th_124)
	__th_126 := xaR5aTr16Emit(0, 0, __th_125)
	return alCons([]any{alSym("ret")}, __th_126)
}

// Helper: load (ld-p=t) or store (ld-p=nil) `n` paired 8B rows v[r0..r0+n-1] at [x7]/[x11], advancing by x20.
// local
func xaR5aLpf16Pair(ldP any, r0 any, n any, acc any) any {
	if (n <= 0) {
		return acc
	} else {
		return xaR5aLpf16Pair(
			ldP,
			(r0 + 1),
			(n - 1),
			func() any {
				__th_1 := acc
				__th_2 := alCons([]any{
					func() any { if alTruthy(ldP) { return alSym("ldr-d") }; return alSym("str-d") }(),
					r0,
					7,
					0,
				}, __th_1)
				__th_3 := alCons(xaR4aR2(func() any { if alTruthy(ldP) { return 1296073728 }; return 1291879424 }(), r0, 11), __th_2)
				__th_4 := alCons([]any{alSym("add-r"), 7, 7, 20}, __th_3)
				return alCons([]any{alSym("add-r"), 11, 11, 20}, __th_4)
			}(),
		)
	}
}

// Helper: spill v0..v7 low 64b to [sp+0..63] and high 64b to [sp+64..127] (aligned 8B stores -> 0-cycle STLF!).
// local
func xaR5aLpf16SpillV8(r any, acc any) any {
	if (r >= 8) {
		return acc
	} else {
		return xaR5aLpf16SpillV8(
			(r + 1),
			func() any {
				__th_1 := acc
				__th_2 := alCons([]any{alSym("str-d"), r, 31, (r * 8)}, __th_1)
				__th_3 := alCons(xaR4aR2(1291879424, r, 9), __th_2)
				return alCons([]any{alSym("add-i"), 9, 9, 8}, __th_3)
			}(),
		)
	}
}

// Emit shared 16-wide Vertical LPF helper `.Lr5alp_v16` (handles BOTH 16-row Y AND paired 8-row U+V!).
// Inputs: x1=p_lo, x20=st, x27=v_off (8*st for Y, 24*st for U+V), x5=lim, x6=thresh2, x8=hev, x10=is_mb.
// local
func xaR5aLpf16VSub(acc any) any {
	__th_1 := acc
	__th_2 := alCons([]any{alSym("lbl"), ".Lr5alp_v16"}, __th_1)
	__th_3 := alCons([]any{alSym("mov-rr"), 15, 30}, __th_2)
	__th_4 := alCons([]any{alSym("sub-i"), 7, 1, 4}, __th_3)
	__th_5 := alCons([]any{alSym("add-r"), 11, 7, 27}, __th_4)
	__th_6 := xaR5aLpf16Pair(true, 0, 8, __th_5)
	__th_7 := alCons([]any{alSym("bl"), ".Lr5alp_tr16"}, __th_6)
	__th_8 := alCons([]any{alSym("bl"), ".Lr5alp_core"}, __th_7)
	__th_9 := alCons([]any{alSym("cbz"), 14, ".Lr5alp_vret"}, __th_8)
	__th_10 := alCons([]any{alSym("bl"), ".Lr5alp_tr16"}, __th_9)
	__th_11 := alCons([]any{alSym("add-i"), 9, 31, 64}, __th_10)
	__th_12 := xaR5aLpf16SpillV8(0, __th_11)
	__th_13 := alCons([]any{alSym("mov-rr"), 7, 1}, __th_12)
	__th_14 := alCons([]any{alSym("add-r"), 11, 1, 27}, __th_13)
	__th_15 := alCons([]any{alSym("mov-rr"), 9, 31}, __th_14)
	__th_16 := alCons([]any{alSym("movz"), 4, 8, 0}, __th_15)
	__th_17 := alCons([]any{alSym("cbz"), 12, ".Lr5alp_vhev"}, __th_16)
	__th_18 := alCons([]any{alSym("cbz"), 10, ".Lr5alp_vin"}, __th_17)
	__th_19 := alCons([]any{alSym("sub-i"), 7, 7, 3}, __th_18)
	__th_20 := alCons([]any{alSym("sub-i"), 11, 11, 3}, __th_19)
	__th_21 := xaR5aLpf16VLoop(".Lr5alp_vmblp", 8, alSym("str-w"), true, true, __th_20)
	__th_22 := alCons([]any{alSym("lbl"), ".Lr5alp_vin"}, __th_21)
	__th_23 := alCons([]any{alSym("sub-i"), 7, 7, 2}, __th_22)
	__th_24 := alCons([]any{alSym("sub-i"), 11, 11, 2}, __th_23)
	__th_25 := xaR5aLpf16VLoop(".Lr5alp_vinlp", 16, alSym("str-w"), nil, true, __th_24)
	__th_26 := alCons([]any{alSym("lbl"), ".Lr5alp_vhev"}, __th_25)
	__th_27 := alCons([]any{alSym("sub-i"), 7, 7, 1}, __th_26)
	__th_28 := alCons([]any{alSym("sub-i"), 11, 11, 1}, __th_27)
	__th_29 := xaR5aLpf16VLoop(".Lr5alp_vhlp", 24, alSym("str-h"), nil, nil, __th_28)
	__th_30 := alCons([]any{alSym("lbl"), ".Lr5alp_vret"}, __th_29)
	__th_31 := alCons([]any{alSym("mov-rr"), 30, 15}, __th_30)
	return alCons([]any{alSym("ret")}, __th_31)
}

// Helper: load/store `n` 16B Q rows at [x7] (op='ldr-q/'str-q), or shift v4..v7 -> v0..v3 when op='v-mov.
// local
func xaR5aLpf16QRows(op any, r0 any, n any, acc any) any {
	if (n <= 0) {
		return acc
	} else {
		return xaR5aLpf16QRows(
			op,
			(r0 + 1),
			(n - 1),
			func() any {
				if alEq(op, alSym("v-mov")) {
					return alCons([]any{alSym("v-mov"), r0, (r0 + 4)}, acc)
				} else if (n == 1) {
					return alCons([]any{op, r0, 7, 0}, acc)
				} else {
					return alCons([]any{alSym("add-r"), 7, 7, 20}, alCons([]any{op, r0, 7, 0}, acc))
				}
			}(),
		)
	}
}

// Emit zero-reload 4-edge Horizontal Y LPF + 2-edge Paired U+V Horizontal LPF inside `.Lr5a_vp8_lpfp`.
// local
func xaR5aLpf16HEdges(acc any) any {
	__th_1 := acc
	__th_2 := alCons([]any{alSym("lbl"), ".Lr5alp_hy"}, __th_1)
	__th_3 := alCons([]any{alSym("ldr-x"), 1, 31, 152}, __th_2)
	__th_4 := alCons([]any{alSym("ldr-x"), 6, 31, 128}, __th_3)
	__th_5 := alCons([]any{alSym("orr-r"), 6, 6, 25}, __th_4)
	__th_6 := alCons([]any{alSym("cbz"), 6, ".Lr5alp_hy_nomb"}, __th_5)
	__th_7 := alCons([]any{alSym("sub-r-lsl"), 7, 1, 20, 2}, __th_6)
	__th_8 := xaR5aLpf16QRows(alSym("ldr-q"), 0, 8, __th_7)
	__th_9 := alCons([]any{alSym("ubfm"), 6, 16, 16, 31}, __th_8)
	__th_10 := alCons([]any{alSym("movz"), 10, 1, 0}, __th_9)
	__th_11 := alCons([]any{alSym("bl"), ".Lr5alp_core"}, __th_10)
	__th_12 := alCons([]any{alSym("cbz"), 14, ".Lr5alp_hy_mbsk"}, __th_11)
	__th_13 := alCons([]any{alSym("sub-r-lsl"), 7, 1, 20, 2}, __th_12)
	__th_14 := alCons([]any{alSym("add-r"), 7, 7, 20}, __th_13)
	__th_15 := alCons([]any{alSym("cbz"), 12, ".Lr5alp_hy_mbh"}, __th_14)
	__th_16 := xaR5aLpf16QRows(alSym("str-q"), 1, 6, __th_15)
	__th_17 := alCons([]any{alSym("b"), ".Lr5alp_hy_mbsk"}, __th_16)
	__th_18 := alCons([]any{alSym("lbl"), ".Lr5alp_hy_mbh"}, __th_17)
	__th_19 := alCons([]any{alSym("add-r"), 7, 7, 20}, __th_18)
	__th_20 := alCons([]any{alSym("add-r"), 7, 7, 20}, __th_19)
	__th_21 := xaR5aLpf16QRows(alSym("str-q"), 3, 2, __th_20)
	__th_22 := alCons([]any{alSym("lbl"), ".Lr5alp_hy_mbsk"}, __th_21)
	__th_23 := alCons([]any{alSym("cbnz"), 17, ".Lr5alp_xnx"}, __th_22)
	__th_24 := xaR5aLpf16QRows(alSym("v-mov"), 0, 4, __th_23)
	__th_25 := alCons([]any{alSym("b"), ".Lr5alp_hy_in"}, __th_24)
	__th_26 := alCons([]any{alSym("lbl"), ".Lr5alp_hy_nomb"}, __th_25)
	__th_27 := alCons([]any{alSym("cbnz"), 17, ".Lr5alp_xnx"}, __th_26)
	__th_28 := alCons([]any{alSym("mov-rr"), 7, 1}, __th_27)
	__th_29 := xaR5aLpf16QRows(alSym("ldr-q"), 0, 4, __th_28)
	__th_30 := alCons([]any{alSym("lbl"), ".Lr5alp_hy_in"}, __th_29)
	__th_31 := alCons([]any{alSym("add-r-lsl"), 11, 1, 20, 2}, __th_30)
	__th_32 := alCons([]any{alSym("movz"), 9, 3, 0}, __th_31)
	__th_33 := alCons([]any{alSym("ubfm"), 6, 16, 0, 15}, __th_32)
	__th_34 := alCons([]any{alSym("movz"), 10, 0, 0}, __th_33)
	__th_35 := alCons([]any{alSym("lbl"), ".Lr5alp_hy_ilp"}, __th_34)
	__th_36 := alCons([]any{alSym("mov-rr"), 7, 11}, __th_35)
	__th_37 := xaR5aLpf16QRows(alSym("ldr-q"), 4, 4, __th_36)
	__th_38 := alCons([]any{alSym("bl"), ".Lr5alp_core"}, __th_37)
	__th_39 := alCons([]any{alSym("cbz"), 14, ".Lr5alp_hy_istd"}, __th_38)
	__th_40 := alCons([]any{alSym("sub-r-lsl"), 7, 11, 20, 1}, __th_39)
	__th_41 := alCons([]any{alSym("cbz"), 12, ".Lr5alp_hy_ih"}, __th_40)
	__th_42 := xaR5aLpf16QRows(alSym("str-q"), 2, 4, __th_41)
	__th_43 := alCons([]any{alSym("b"), ".Lr5alp_hy_istd"}, __th_42)
	__th_44 := alCons([]any{alSym("lbl"), ".Lr5alp_hy_ih"}, __th_43)
	__th_45 := alCons([]any{alSym("add-r"), 7, 7, 20}, __th_44)
	__th_46 := xaR5aLpf16QRows(alSym("str-q"), 3, 2, __th_45)
	__th_47 := alCons([]any{alSym("lbl"), ".Lr5alp_hy_istd"}, __th_46)
	__th_48 := alCons([]any{alSym("sub-i"), 9, 9, 1}, __th_47)
	__th_49 := alCons([]any{alSym("cbz"), 9, ".Lr5alp_xnx"}, __th_48)
	__th_50 := xaR5aLpf16QRows(alSym("v-mov"), 0, 4, __th_49)
	__th_51 := alCons([]any{alSym("add-r-lsl"), 11, 11, 20, 2}, __th_50)
	__th_52 := alCons([]any{alSym("b"), ".Lr5alp_hy_ilp"}, __th_51)
	__th_53 := alCons([]any{alSym("lbl"), ".Lr5alp_huv"}, __th_52)
	__th_54 := alCons([]any{alSym("ldr-x"), 1, 31, 152}, __th_53)
	__th_55 := alCons([]any{alSym("ldr-x"), 6, 31, 128}, __th_54)
	__th_56 := alCons([]any{alSym("orr-r"), 6, 6, 25}, __th_55)
	__th_57 := alCons([]any{alSym("cbz"), 6, ".Lr5alp_huv_nomb"}, __th_56)
	__th_58 := alCons([]any{alSym("sub-r-lsl"), 7, 1, 20, 2}, __th_57)
	__th_59 := alCons([]any{alSym("add-r"), 11, 7, 27}, __th_58)
	__th_60 := xaR5aLpf16Pair(true, 0, 8, __th_59)
	__th_61 := alCons([]any{alSym("ubfm"), 6, 16, 16, 31}, __th_60)
	__th_62 := alCons([]any{alSym("movz"), 10, 1, 0}, __th_61)
	__th_63 := alCons([]any{alSym("bl"), ".Lr5alp_core"}, __th_62)
	__th_64 := alCons([]any{alSym("cbz"), 14, ".Lr5alp_huv_mbsk"}, __th_63)
	__th_65 := alCons([]any{alSym("sub-r-lsl"), 7, 1, 20, 2}, __th_64)
	__th_66 := alCons([]any{alSym("add-r"), 7, 7, 20}, __th_65)
	__th_67 := alCons([]any{alSym("add-r"), 11, 7, 27}, __th_66)
	__th_68 := alCons([]any{alSym("cbz"), 12, ".Lr5alp_huv_mbh"}, __th_67)
	__th_69 := xaR5aLpf16Pair(nil, 1, 6, __th_68)
	__th_70 := alCons([]any{alSym("b"), ".Lr5alp_huv_mbsk"}, __th_69)
	__th_71 := alCons([]any{alSym("lbl"), ".Lr5alp_huv_mbh"}, __th_70)
	__th_72 := alCons([]any{alSym("add-r-lsl"), 7, 7, 20, 1}, __th_71)
	__th_73 := alCons([]any{alSym("add-r-lsl"), 11, 11, 20, 1}, __th_72)
	__th_74 := xaR5aLpf16Pair(nil, 3, 2, __th_73)
	__th_75 := alCons([]any{alSym("lbl"), ".Lr5alp_huv_mbsk"}, __th_74)
	__th_76 := alCons([]any{alSym("cbnz"), 17, ".Lr5alp_xnx"}, __th_75)
	__th_77 := xaR5aLpf16QRows(alSym("v-mov"), 0, 4, __th_76)
	__th_78 := alCons([]any{alSym("b"), ".Lr5alp_huv_in"}, __th_77)
	__th_79 := alCons([]any{alSym("lbl"), ".Lr5alp_huv_nomb"}, __th_78)
	__th_80 := alCons([]any{alSym("cbnz"), 17, ".Lr5alp_xnx"}, __th_79)
	__th_81 := alCons([]any{alSym("mov-rr"), 7, 1}, __th_80)
	__th_82 := alCons([]any{alSym("add-r"), 11, 7, 27}, __th_81)
	__th_83 := xaR5aLpf16Pair(true, 0, 4, __th_82)
	__th_84 := alCons([]any{alSym("lbl"), ".Lr5alp_huv_in"}, __th_83)
	__th_85 := alCons([]any{alSym("add-r-lsl"), 7, 1, 20, 2}, __th_84)
	__th_86 := alCons([]any{alSym("add-r"), 11, 7, 27}, __th_85)
	__th_87 := xaR5aLpf16Pair(true, 4, 4, __th_86)
	__th_88 := alCons([]any{alSym("ubfm"), 6, 16, 0, 15}, __th_87)
	__th_89 := alCons([]any{alSym("movz"), 10, 0, 0}, __th_88)
	__th_90 := alCons([]any{alSym("bl"), ".Lr5alp_core"}, __th_89)
	__th_91 := alCons([]any{alSym("cbz"), 14, ".Lr5alp_xnx"}, __th_90)
	__th_92 := alCons([]any{alSym("add-r-lsl"), 7, 1, 20, 1}, __th_91)
	__th_93 := alCons([]any{alSym("add-r"), 11, 7, 27}, __th_92)
	__th_94 := alCons([]any{alSym("cbz"), 12, ".Lr5alp_huv_ih"}, __th_93)
	__th_95 := xaR5aLpf16Pair(nil, 2, 4, __th_94)
	__th_96 := alCons([]any{alSym("b"), ".Lr5alp_xnx"}, __th_95)
	__th_97 := alCons([]any{alSym("lbl"), ".Lr5alp_huv_ih"}, __th_96)
	__th_98 := alCons([]any{alSym("add-r"), 7, 7, 20}, __th_97)
	__th_99 := alCons([]any{alSym("add-r"), 11, 11, 20}, __th_98)
	__th_100 := xaR5aLpf16Pair(nil, 3, 2, __th_99)
	return alCons([]any{alSym("b"), ".Lr5alp_xnx"}, __th_100)
}

// Emit AArch64 whole-plane / sliding-window VP8 NEON LPF `.Lr5a_vp8_lpfp` (`rt_r5_vp8_lpf_hw` bits16..19 == 11).
// Full 16-wide NEON for Y (16B V + zero-reload 4-edge H) AND paired U+V (8B U + 8B V in 16B!), plus unpaired 8x8 fallback.
// Entry: x0=0xB0000|(is_y<<20)|(mbw<<21)|(rows<<32)|(ft<<43)|(paired<<44), x1=base_p, x2=stride, x3=mp_b.
func xaR5aVp8LpfPlaneOnto(acc any) any {
	__th_1 := acc
	__th_2 := alCons([]any{alSym("lbl"), ".Lr5a_vp8_lpfp"}, __th_1)
	__th_3 := alCons([]any{alSym("sub-i"), 31, 31, 240}, __th_2)
	__th_4 := xaR5aLpf16SpRegs(alSym("str-x"), 19, 27, 160, __th_3)
	__th_5 := alCons([]any{alSym("str-x"), 30, 31, 232}, __th_4)
	__th_6 := alCons([]any{alSym("mov-rr"), 19, 1}, __th_5)
	__th_7 := alCons([]any{alSym("mov-rr"), 20, 2}, __th_6)
	__th_8 := alCons([]any{alSym("mov-rr"), 21, 3}, __th_7)
	__th_9 := alCons([]any{alSym("ubfm"), 22, 0, 20, 20}, __th_8)
	__th_10 := alCons([]any{alSym("ubfm"), 23, 0, 21, 31}, __th_9)
	__th_11 := alCons([]any{alSym("ubfm"), 24, 0, 32, 42}, __th_10)
	__th_12 := alCons([]any{alSym("ubfm"), 25, 0, 43, 43}, __th_11)
	__th_13 := alCons([]any{alSym("ubfm"), 26, 0, 44, 44}, __th_12)
	__th_14 := alCons([]any{alSym("movz"), 14, 128, 0}, __th_13)
	__th_15 := alCons(xaR4aR2(1308691456, 29, 14), __th_14)
	__th_16 := alCons([]any{alSym("movz"), 27, 0, 0}, __th_15)
	__th_17 := alCons([]any{alSym("cbnz"), 22, ".Lr5alp_vy"}, __th_16)
	__th_18 := alCons([]any{alSym("cbz"), 26, ".Lr5alp_ygo"}, __th_17)
	__th_19 := alCons([]any{alSym("ubfm"), 27, 20, 61, 60}, __th_18)
	__th_20 := alCons([]any{alSym("add-r-lsl"), 27, 27, 27, 1}, __th_19)
	__th_21 := alCons([]any{alSym("b"), ".Lr5alp_ygo"}, __th_20)
	__th_22 := alCons([]any{alSym("lbl"), ".Lr5alp_vy"}, __th_21)
	__th_23 := alCons([]any{alSym("ubfm"), 27, 20, 61, 60}, __th_22)
	__th_24 := alCons([]any{alSym("lbl"), ".Lr5alp_ygo"}, __th_23)
	__th_25 := alCons([]any{alSym("str-x"), 31, 31, 128}, __th_24)
	__th_26 := alCons([]any{alSym("lbl"), ".Lr5alp_ylp"}, __th_25)
	__th_27 := alCons([]any{alSym("ldr-x"), 6, 31, 128}, __th_26)
	__th_28 := alCons([]any{alSym("cmp-r"), 6, 24}, __th_27)
	__th_29 := alCons([]any{alSym("bcond"), "hs", ".Lr5alp_dn"}, __th_28)
	__th_30 := alCons([]any{alSym("ubfm"), 7, 20, 61, 60}, __th_29)
	__th_31 := alCons([]any{alSym("cbz"), 22, ".Lr5alp_rs8"}, __th_30)
	__th_32 := alCons([]any{alSym("add-r"), 7, 7, 7}, __th_31)
	__th_33 := alCons([]any{alSym("lbl"), ".Lr5alp_rs8"}, __th_32)
	__th_34 := alCons([]any{alSym("mul"), 7, 7, 6}, __th_33)
	__th_35 := alCons([]any{alSym("add-r"), 7, 19, 7}, __th_34)
	__th_36 := alCons([]any{alSym("str-x"), 7, 31, 144}, __th_35)
	__th_37 := alCons([]any{alSym("str-x"), 31, 31, 136}, __th_36)
	__th_38 := alCons([]any{alSym("lbl"), ".Lr5alp_xlp"}, __th_37)
	__th_39 := alCons([]any{alSym("ldr-x"), 6, 31, 136}, __th_38)
	__th_40 := alCons([]any{alSym("cmp-r"), 6, 23}, __th_39)
	__th_41 := alCons([]any{alSym("bcond"), "hs", ".Lr5alp_ynx"}, __th_40)
	__th_42 := alCons([]any{alSym("ldr-x"), 7, 31, 128}, __th_41)
	__th_43 := alCons([]any{alSym("mul"), 7, 7, 23}, __th_42)
	__th_44 := alCons([]any{alSym("add-r"), 7, 7, 6}, __th_43)
	__th_45 := alCons([]any{alSym("ubfm"), 7, 7, 62, 61}, __th_44)
	__th_46 := alCons([]any{alSym("add-r"), 7, 21, 7}, __th_45)
	__th_47 := alCons([]any{alSym("ldr-b"), 9, 7, 0}, __th_46)
	__th_48 := alCons([]any{alSym("cbz"), 9, ".Lr5alp_xnx"}, __th_47)
	__th_49 := alCons([]any{alSym("ldr-b"), 5, 7, 1}, __th_48)
	__th_50 := alCons([]any{alSym("ldr-b"), 8, 7, 2}, __th_49)
	__th_51 := alCons([]any{alSym("ldr-b"), 17, 7, 3}, __th_50)
	__th_52 := alCons([]any{alSym("add-r-lsl"), 16, 5, 9, 1}, __th_51)
	__th_53 := alCons([]any{alSym("add-i"), 7, 16, 4}, __th_52)
	__th_54 := alCons([]any{alSym("ubfm"), 16, 16, 0, 7}, __th_53)
	__th_55 := alCons([]any{alSym("ubfm"), 7, 7, 0, 7}, __th_54)
	__th_56 := alCons([]any{alSym("add-r"), 16, 16, 16}, __th_55)
	__th_57 := alCons([]any{alSym("add-i"), 16, 16, 1}, __th_56)
	__th_58 := alCons([]any{alSym("add-r"), 7, 7, 7}, __th_57)
	__th_59 := alCons([]any{alSym("add-i"), 7, 7, 1}, __th_58)
	__th_60 := alCons([]any{alSym("orr-r-lsl"), 16, 16, 7, 16}, __th_59)
	__th_61 := alCons([]any{alSym("ldr-x"), 1, 31, 144}, __th_60)
	__th_62 := alCons([]any{alSym("ubfm"), 7, 6, 61, 60}, __th_61)
	__th_63 := alCons([]any{alSym("cbz"), 22, ".Lr5alp_ps8"}, __th_62)
	__th_64 := alCons([]any{alSym("add-r"), 7, 7, 7}, __th_63)
	__th_65 := alCons([]any{alSym("lbl"), ".Lr5alp_ps8"}, __th_64)
	__th_66 := alCons([]any{alSym("add-r"), 1, 1, 7}, __th_65)
	__th_67 := alCons([]any{alSym("str-x"), 1, 31, 152}, __th_66)
	__th_68 := alCons([]any{alSym("cbz"), 6, ".Lr5alp_vi"}, __th_67)
	__th_69 := alCons([]any{alSym("ubfm"), 6, 16, 16, 31}, __th_68)
	__th_70 := alCons([]any{alSym("movz"), 10, 1, 0}, __th_69)
	__th_71 := alCons([]any{alSym("bl"), ".Lr5alp_v16"}, __th_70)
	__th_72 := alCons([]any{alSym("lbl"), ".Lr5alp_vi"}, __th_71)
	__th_73 := alCons([]any{alSym("cbnz"), 17, ".Lr5alp_hgo"}, __th_72)
	__th_74 := alCons([]any{alSym("ldr-x"), 1, 31, 152}, __th_73)
	__th_75 := alCons([]any{alSym("add-i"), 1, 1, 4}, __th_74)
	__th_76 := alCons([]any{alSym("ubfm"), 6, 16, 0, 15}, __th_75)
	__th_77 := alCons([]any{alSym("movz"), 10, 0, 0}, __th_76)
	__th_78 := alCons([]any{alSym("bl"), ".Lr5alp_v16"}, __th_77)
	__th_79 := alCons([]any{alSym("cbz"), 22, ".Lr5alp_huv"}, __th_78)
	__th_80 := alCons([]any{alSym("ldr-x"), 1, 31, 152}, __th_79)
	__th_81 := alCons([]any{alSym("add-i"), 1, 1, 8}, __th_80)
	__th_82 := alCons([]any{alSym("bl"), ".Lr5alp_v16"}, __th_81)
	__th_83 := alCons([]any{alSym("ldr-x"), 1, 31, 152}, __th_82)
	__th_84 := alCons([]any{alSym("add-i"), 1, 1, 12}, __th_83)
	__th_85 := alCons([]any{alSym("bl"), ".Lr5alp_v16"}, __th_84)
	__th_86 := alCons([]any{alSym("b"), ".Lr5alp_hy"}, __th_85)
	__th_87 := alCons([]any{alSym("lbl"), ".Lr5alp_hgo"}, __th_86)
	__th_88 := alCons([]any{alSym("cbnz"), 22, ".Lr5alp_hy"}, __th_87)
	__th_89 := alCons([]any{alSym("b"), ".Lr5alp_huv"}, __th_88)
	__th_90 := xaR5aLpf16HEdges(__th_89)
	__th_91 := alCons([]any{alSym("lbl"), ".Lr5alp_xnx"}, __th_90)
	__th_92 := alCons([]any{alSym("ldr-x"), 6, 31, 136}, __th_91)
	__th_93 := alCons([]any{alSym("add-i"), 6, 6, 1}, __th_92)
	__th_94 := alCons([]any{alSym("str-x"), 6, 31, 136}, __th_93)
	__th_95 := alCons([]any{alSym("b"), ".Lr5alp_xlp"}, __th_94)
	__th_96 := alCons([]any{alSym("lbl"), ".Lr5alp_ynx"}, __th_95)
	__th_97 := alCons([]any{alSym("ldr-x"), 6, 31, 128}, __th_96)
	__th_98 := alCons([]any{alSym("add-i"), 6, 6, 1}, __th_97)
	__th_99 := alCons([]any{alSym("str-x"), 6, 31, 128}, __th_98)
	__th_100 := alCons([]any{alSym("b"), ".Lr5alp_ylp"}, __th_99)
	__th_101 := alCons([]any{alSym("lbl"), ".Lr5alp_dn"}, __th_100)
	__th_102 := xaR5aLpf16SpRegs(alSym("ldr-x"), 19, 27, 160, __th_101)
	__th_103 := alCons([]any{alSym("ldr-x"), 30, 31, 232}, __th_102)
	__th_104 := alCons([]any{alSym("add-i"), 31, 31, 240}, __th_103)
	__th_105 := alCons([]any{alSym("movz"), 0, 1, 0}, __th_104)
	__th_106 := alCons([]any{alSym("b"), ".Lr5l_exit"}, __th_105)
	__th_107 := xaR5aLpf16CoreAndTr(__th_106)
	return xaR5aLpf16VSub(__th_107)
}

// Emit 100% branchless ARMv8 VP8 bool bit decode returning 0/1 in x2 using `subs` + `csel` + `clz`. Clobbers x0, x1, x2, x6.
// local
func xaR5aVp8BoolVal(pfx any, acc any) any {
	__th_1 := acc
	__th_2 := alCons([]any{alSym("mul"), 0, 0, 25}, __th_1)
	__th_3 := alCons([]any{alSym("ubfm"), 0, 0, 8, 63}, __th_2)
	__th_4 := alCons([]any{alSym("add-i"), 1, 0, 1}, __th_3)
	__th_5 := alCons([]any{alSym("sub-r"), 6, 25, 0}, __th_4)
	__th_6 := alCons([]any{alSym("raw-u32"), 3942769410}, __th_5)
	__th_7 := alCons([]any{alSym("csel"), 24, 2, 24, "hs"}, __th_6)
	__th_8 := alCons([]any{alSym("csel"), 25, 6, 1, "hs"}, __th_7)
	__th_9 := alCons([]any{alSym("cset"), 2, "hs"}, __th_8)
	__th_10 := alCons([]any{alSym("raw-u32"), 1522537249}, __th_9)
	__th_11 := alCons([]any{alSym("sub-i"), 1, 1, 24}, __th_10)
	__th_12 := alCons([]any{alSym("lslv"), 25, 25, 1}, __th_11)
	__th_13 := alCons([]any{alSym("sub-i"), 25, 25, 1}, __th_12)
	__th_14 := alCons([]any{alSym("lslv"), 24, 24, 1}, __th_13)
	return alCons([]any{alSym("sub-r"), 26, 26, 1}, __th_14)
}

// Emit exact RFC 6386 single-block VP8 token decoder `.Lr5a_vf_dec` (straight-line fallthrough on EOB=1 -> ZERO=1 -> ONE=0 -> sign -> cblp!).
// Inputs: x3=cptr, x4=dq_dc, x5=dq_ac, x8=first_k(0/1), x9=ctx*11, x10=probs_base, x15=bands33, x16=zz,
// x20=v8tab, x22=s_lim, x23=src_p, x24=val, x25=rng_m1, x26=bits. Returns eob in x8 via `.Lr5a_vf_bret` (or `.Lr5a_vf_eof`).
// local
func xaR5aVp8DecBlk(acc any) any {
	__th_1 := acc
	__th_2 := alCons([]any{alSym("lbl"), ".Lr5a_vf_dec"}, __th_1)
	__th_3 := xaR5aVp8Refill(22, ".Lr5a_vf_eof", ".Lr5a_vd_rff", __th_2)
	__th_4 := alCons([]any{alSym("ldr-rb"), 7, 15, 8, 0}, __th_3)
	__th_5 := alCons([]any{alSym("add-r"), 7, 7, 9}, __th_4)
	__th_6 := alCons([]any{alSym("add-r"), 7, 7, 10}, __th_5)
	__th_7 := alCons([]any{alSym("ldr-b"), 0, 7, 0}, __th_6)
	__th_8 := xaR5aVp8BitJ0(".Lr5a_vf_emp", ".Lr5a_vd_pzf", __th_7)
	__th_9 := alCons([]any{alSym("stp-off"), 31, 31, 3, 0}, __th_8)
	__th_10 := alCons([]any{alSym("stp-off"), 31, 31, 3, 2}, __th_9)
	__th_11 := alCons([]any{alSym("lbl"), ".Lr5a_vd_cbpa"}, __th_10)
	__th_12 := alCons([]any{alSym("ldr-b"), 0, 7, 1}, __th_11)
	__th_13 := xaR5aVp8BitJ0(".Lr5a_vd_cbz", ".Lr5a_vd_pzb", __th_12)
	__th_14 := alCons([]any{alSym("ldr-b"), 0, 7, 2}, __th_13)
	__th_15 := xaR5aVp8BitJ1(".Lr5a_vd_cbgea", ".Lr5a_vd_pzc", __th_14)
	__th_16 := alCons([]any{alSym("movz"), 9, 11, 0}, __th_15)
	__th_17 := alCons([]any{alSym("cmp-i"), 8, 0}, __th_16)
	__th_18 := alCons([]any{alSym("csel"), 11, 4, 5, "eq"}, __th_17)
	__th_19 := alCons([]any{alSym("lbl"), ".Lr5a_vd_rfo"}, __th_18)
	__th_20 := alCons([]any{alSym("add-i"), 6, 25, 2}, __th_19)
	__th_21 := alCons([]any{alSym("ubfm"), 6, 6, 1, 63}, __th_20)
	__th_22 := alCons([]any{alSym("sub-i"), 0, 25, 1}, __th_21)
	__th_23 := alCons([]any{alSym("raw-u32"), 3943097089}, __th_22)
	__th_24 := alCons([]any{alSym("csel"), 24, 1, 24, "hs"}, __th_23)
	__th_25 := alCons([]any{alSym("csel"), 25, 0, 25, "hs"}, __th_24)
	__th_26 := alCons([]any{alSym("orr-bm"), 25, 25, 0, 0}, __th_25)
	__th_27 := alCons([]any{alSym("csneg"), 11, 11, 11, "lo"}, __th_26)
	__th_28 := alCons([]any{alSym("add-r"), 24, 24, 24}, __th_27)
	__th_29 := alCons([]any{alSym("sub-i"), 26, 26, 1}, __th_28)
	__th_30 := alCons([]any{alSym("ldr-rb"), 6, 16, 8, 0}, __th_29)
	__th_31 := alCons([]any{alSym("add-r-lsl"), 2, 3, 6, 1}, __th_30)
	__th_32 := alCons([]any{alSym("str-h"), 11, 2, 0}, __th_31)
	__th_33 := alCons([]any{alSym("add-i"), 8, 8, 1}, __th_32)
	__th_34 := alCons([]any{alSym("lbl"), ".Lr5a_vd_cblp"}, __th_33)
	__th_35 := alCons([]any{alSym("cmp-i"), 8, 16}, __th_34)
	__th_36 := alCons([]any{alSym("bcond"), "hs", ".Lr5a_vf_bret"}, __th_35)
	__th_37 := xaR5aVp8Refill(22, ".Lr5a_vf_eof", ".Lr5a_vd_rfa", __th_36)
	__th_38 := alCons([]any{alSym("ldr-rb"), 7, 15, 8, 0}, __th_37)
	__th_39 := alCons([]any{alSym("add-r"), 7, 7, 9}, __th_38)
	__th_40 := alCons([]any{alSym("add-r"), 7, 7, 10}, __th_39)
	__th_41 := alCons([]any{alSym("ldr-b"), 0, 7, 0}, __th_40)
	__th_42 := xaR5aVp8BitJ0(".Lr5a_vf_bret", ".Lr5a_vd_pza", __th_41)
	__th_43 := alCons([]any{alSym("b"), ".Lr5a_vd_cbpa"}, __th_42)
	__th_44 := alCons([]any{alSym("lbl"), ".Lr5a_vd_cbz"}, __th_43)
	__th_45 := alCons([]any{alSym("add-i"), 8, 8, 1}, __th_44)
	__th_46 := alCons([]any{alSym("cmp-i"), 8, 16}, __th_45)
	__th_47 := alCons([]any{alSym("bcond"), "hs", ".Lr5a_vf_bret"}, __th_46)
	__th_48 := xaR5aVp8Refill(15, ".Lr5a_vf_eof", ".Lr5a_vd_rfe", __th_47)
	__th_49 := alCons([]any{alSym("ldr-rb"), 7, 15, 8, 0}, __th_48)
	__th_50 := alCons([]any{alSym("add-r"), 7, 7, 10}, __th_49)
	__th_51 := alCons([]any{alSym("b"), ".Lr5a_vd_cbpa"}, __th_50)
	__th_52 := alCons([]any{alSym("lbl"), ".Lr5a_vd_rf32"}, __th_51)
	__th_53 := alCons([]any{alSym("cmp-r"), 23, 22}, __th_52)
	__th_54 := alCons([]any{alSym("bcond"), "hi", ".Lr5a_vf_eof"}, __th_53)
	__th_55 := alCons([]any{alSym("ldr-w"), 0, 23, 0}, __th_54)
	__th_56 := alCons([]any{alSym("raw-u32"), 1522534400}, __th_55)
	__th_57 := alCons([]any{alSym("movz"), 1, 24, 0}, __th_56)
	__th_58 := alCons([]any{alSym("sub-r"), 1, 1, 26}, __th_57)
	__th_59 := alCons([]any{alSym("lslv"), 0, 0, 1}, __th_58)
	__th_60 := alCons([]any{alSym("orr-r"), 24, 24, 0}, __th_59)
	__th_61 := alCons([]any{alSym("add-i"), 26, 26, 32}, __th_60)
	__th_62 := alCons([]any{alSym("add-i"), 23, 23, 4}, __th_61)
	__th_63 := alCons([]any{alSym("ret")}, __th_62)
	__th_64 := alCons([]any{alSym("lbl"), ".Lr5a_vd_cbgea"}, __th_63)
	__th_65 := alCons([]any{alSym("movz"), 9, 22, 0}, __th_64)
	__th_66 := xaR5aVp8RefillC(22, ".Lr5a_vd_rfg", __th_65)
	__th_67 := alCons([]any{alSym("ldr-b"), 0, 7, 3}, __th_66)
	__th_68 := xaR5aVp8BitJ0(".Lr5a_vd_cbtfa", ".Lr5a_vd_pda", __th_67)
	__th_69 := alCons([]any{alSym("b"), ".Lr5a_vd_cbgeb"}, __th_68)
	__th_70 := alCons([]any{alSym("lbl"), ".Lr5a_vd_cbtfa"}, __th_69)
	__th_71 := alCons([]any{alSym("ldr-b"), 0, 7, 4}, __th_70)
	__th_72 := xaR5aVp8BitJ0(".Lr5a_vd_cbtw", ".Lr5a_vd_pdb", __th_71)
	__th_73 := alCons([]any{alSym("ldr-b"), 0, 7, 5}, __th_72)
	__th_74 := alCons([]any{alSym("b"), ".Lr5a_vd_cbtf"}, __th_73)
	__th_75 := alCons([]any{alSym("lbl"), ".Lr5a_vd_cbtw"}, __th_74)
	__th_76 := alCons([]any{alSym("movz"), 11, 2, 0}, __th_75)
	__th_77 := alCons([]any{alSym("b"), ".Lr5a_vd_sign"}, __th_76)
	__th_78 := alCons([]any{alSym("lbl"), ".Lr5a_vd_cbtf"}, __th_77)
	__th_79 := xaR5aVp8BoolVal(".Lr5a_vd_pdc", __th_78)
	__th_80 := alCons([]any{alSym("add-i"), 11, 2, 3}, __th_79)
	__th_81 := alCons([]any{alSym("b"), ".Lr5a_vd_sign"}, __th_80)
	__th_82 := alCons([]any{alSym("lbl"), ".Lr5a_vd_cbgeb"}, __th_81)
	__th_83 := xaR5aVp8RefillC(22, ".Lr5a_vd_rfb", __th_82)
	__th_84 := alCons([]any{alSym("ldr-b"), 0, 7, 6}, __th_83)
	__th_85 := xaR5aVp8BitJ0(".Lr5a_vd_cbfx", ".Lr5a_vd_pdd", __th_84)
	__th_86 := alCons([]any{alSym("b"), ".Lr5a_vd_cbcat"}, __th_85)
	__th_87 := alCons([]any{alSym("lbl"), ".Lr5a_vd_cbfx"}, __th_86)
	__th_88 := alCons([]any{alSym("ldr-b"), 0, 7, 7}, __th_87)
	__th_89 := xaR5aVp8BitJ0(".Lr5a_vd_cbfs", ".Lr5a_vd_pde", __th_88)
	__th_90 := alCons([]any{alSym("b"), ".Lr5a_vd_cbst"}, __th_89)
	__th_91 := alCons([]any{alSym("lbl"), ".Lr5a_vd_cbfs"}, __th_90)
	__th_92 := alCons([]any{alSym("movz"), 0, 159, 0}, __th_91)
	__th_93 := xaR5aVp8BoolVal(".Lr5a_vd_pdf", __th_92)
	__th_94 := alCons([]any{alSym("add-i"), 11, 2, 5}, __th_93)
	__th_95 := alCons([]any{alSym("b"), ".Lr5a_vd_sign"}, __th_94)
	__th_96 := alCons([]any{alSym("lbl"), ".Lr5a_vd_cbst"}, __th_95)
	__th_97 := xaR5aVp8RefillC(22, ".Lr5a_vd_rfh", __th_96)
	__th_98 := alCons([]any{alSym("movz"), 0, 165, 0}, __th_97)
	__th_99 := xaR5aVp8BoolVal(".Lr5a_vd_c2a", __th_98)
	__th_100 := alCons([]any{alSym("add-r"), 11, 2, 2}, __th_99)
	__th_101 := alCons([]any{alSym("add-i"), 11, 11, 7}, __th_100)
	__th_102 := alCons([]any{alSym("movz"), 0, 145, 0}, __th_101)
	__th_103 := xaR5aVp8BoolVal(".Lr5a_vd_c2b", __th_102)
	__th_104 := alCons([]any{alSym("add-r"), 11, 11, 2}, __th_103)
	__th_105 := alCons([]any{alSym("b"), ".Lr5a_vd_sign"}, __th_104)
	__th_106 := alCons([]any{alSym("lbl"), ".Lr5a_vd_cbcat"}, __th_105)
	__th_107 := alCons([]any{alSym("ldr-b"), 0, 7, 8}, __th_106)
	__th_108 := xaR5aVp8BoolVal(".Lr5a_vd_cca", __th_107)
	__th_109 := alCons([]any{alSym("mov-rr"), 12, 2}, __th_108)
	__th_110 := alCons([]any{alSym("add-r"), 7, 7, 2}, __th_109)
	__th_111 := alCons([]any{alSym("ldr-b"), 0, 7, 9}, __th_110)
	__th_112 := xaR5aVp8BoolVal(".Lr5a_vd_ccb", __th_111)
	__th_113 := alCons([]any{alSym("add-r-lsl"), 12, 2, 12, 1}, __th_112)
	__th_114 := alCons([]any{alSym("cbnz"), 12, ".Lr5a_vd_ctb"}, __th_113)
	__th_115 := alCons([]any{alSym("movz"), 7, 1376, 0}, __th_114)
	__th_116 := alCons([]any{alSym("movz"), 13, 3, 0}, __th_115)
	__th_117 := alCons([]any{alSym("movz"), 14, 11, 0}, __th_116)
	__th_118 := alCons([]any{alSym("b"), ".Lr5a_vd_ctgo"}, __th_117)
	__th_119 := alCons([]any{alSym("lbl"), ".Lr5a_vd_ctb"}, __th_118)
	__th_120 := alCons([]any{alSym("cmp-i"), 12, 1}, __th_119)
	__th_121 := alCons([]any{alSym("bcond"), "ne", ".Lr5a_vd_ctc"}, __th_120)
	__th_122 := alCons([]any{alSym("movz"), 7, 1380, 0}, __th_121)
	__th_123 := alCons([]any{alSym("movz"), 13, 4, 0}, __th_122)
	__th_124 := alCons([]any{alSym("movz"), 14, 19, 0}, __th_123)
	__th_125 := alCons([]any{alSym("b"), ".Lr5a_vd_ctgo"}, __th_124)
	__th_126 := alCons([]any{alSym("lbl"), ".Lr5a_vd_ctc"}, __th_125)
	__th_127 := alCons([]any{alSym("cmp-i"), 12, 2}, __th_126)
	__th_128 := alCons([]any{alSym("bcond"), "ne", ".Lr5a_vd_ctd"}, __th_127)
	__th_129 := alCons([]any{alSym("movz"), 7, 1384, 0}, __th_128)
	__th_130 := alCons([]any{alSym("movz"), 13, 5, 0}, __th_129)
	__th_131 := alCons([]any{alSym("movz"), 14, 35, 0}, __th_130)
	__th_132 := alCons([]any{alSym("b"), ".Lr5a_vd_ctgo"}, __th_131)
	__th_133 := alCons([]any{alSym("lbl"), ".Lr5a_vd_ctd"}, __th_132)
	__th_134 := alCons([]any{alSym("movz"), 7, 1392, 0}, __th_133)
	__th_135 := alCons([]any{alSym("movz"), 13, 11, 0}, __th_134)
	__th_136 := alCons([]any{alSym("movz"), 14, 67, 0}, __th_135)
	__th_137 := alCons([]any{alSym("lbl"), ".Lr5a_vd_ctgo"}, __th_136)
	__th_138 := alCons([]any{alSym("add-r"), 7, 7, 20}, __th_137)
	__th_139 := alCons([]any{alSym("movz"), 11, 0, 0}, __th_138)
	__th_140 := alCons([]any{alSym("lbl"), ".Lr5a_vd_ctlp"}, __th_139)
	__th_141 := alCons([]any{alSym("cbz"), 13, ".Lr5a_vd_ctdn"}, __th_140)
	__th_142 := alCons([]any{alSym("sub-i"), 13, 13, 1}, __th_141)
	__th_143 := xaR5aVp8RefillC(22, ".Lr5a_vd_rfc", __th_142)
	__th_144 := alCons([]any{alSym("ldr-b"), 0, 7, 0}, __th_143)
	__th_145 := alCons([]any{alSym("add-i"), 7, 7, 1}, __th_144)
	__th_146 := xaR5aVp8BoolVal(".Lr5a_vd_ctb1", __th_145)
	__th_147 := alCons([]any{alSym("add-r-lsl"), 11, 2, 11, 1}, __th_146)
	__th_148 := alCons([]any{alSym("b"), ".Lr5a_vd_ctlp"}, __th_147)
	__th_149 := alCons([]any{alSym("lbl"), ".Lr5a_vd_ctdn"}, __th_148)
	__th_150 := alCons([]any{alSym("add-r"), 11, 11, 14}, __th_149)
	__th_151 := alCons([]any{alSym("lbl"), ".Lr5a_vd_sign"}, __th_150)
	__th_152 := xaR5aVp8RefillC(1, ".Lr5a_vd_rfd", __th_151)
	__th_153 := alCons([]any{alSym("cmp-i"), 8, 0}, __th_152)
	__th_154 := alCons([]any{alSym("csel"), 0, 4, 5, "eq"}, __th_153)
	__th_155 := alCons([]any{alSym("mul"), 11, 11, 0}, __th_154)
	return alCons([]any{alSym("b"), ".Lr5a_vd_rfo"}, __th_155)
}

// Emit in-register 4x4 s32 NEON transpose on v0..v3 using caller-saved v4..v7 scratch.
// local
func xaR5aVp8Trn4(acc any) any {
	__th_1 := acc
	__th_2 := alCons(xaR4aR3(1317021696, 4, 0, 1), __th_1)
	__th_3 := alCons(xaR4aR3(1317038080, 5, 0, 1), __th_2)
	__th_4 := alCons(xaR4aR3(1317021696, 6, 2, 3), __th_3)
	__th_5 := alCons(xaR4aR3(1317038080, 7, 2, 3), __th_4)
	__th_6 := alCons(xaR4aR3(1321216000, 0, 4, 6), __th_5)
	__th_7 := alCons(xaR4aR3(1321216000, 1, 5, 7), __th_6)
	__th_8 := alCons(xaR4aR3(1321232384, 2, 4, 6), __th_7)
	return alCons(xaR4aR3(1321232384, 3, 5, 7), __th_8)
}

// Emit overflow-free 64-bit widening multiply-shift-right-16: `vd.4s = (vn.4s * vc.4s) >> 16` via smull/smull2 + shrn/shrn2.
// local
func xaR5aVp8Smul16(vd any, vn any, vc any, acc any) any {
	__th_1 := acc
	__th_2 := alCons(xaR4aR3(245415936, 16, vn, vc), __th_1)
	__th_3 := alCons(xaR4aR3(1319157760, 17, vn, vc), __th_2)
	__th_4 := alCons(xaR4aR2(254837760, vd, 16), __th_3)
	return alCons(xaR4aR2(1328579584, vd, 17), __th_4)
}

// Emit exact RFC 6386 4x4 VP8 IDCT add `.Lr5a_vi_sub(x0=cptr, x1=dst, x2=stride, x3=eob)`.
// Frameless NEON DC-only fast path (eob <= 1) + ZERO-STACK 4-wide NEON full IDCT (exact for all i16 [-32768..32767]!).
// local
func xaR5aVp8IdctOne(acc any) any {
	__th_1 := acc
	__th_2 := alCons([]any{alSym("lbl"), ".Lr5a_vi_sub"}, __th_1)
	__th_3 := alCons([]any{alSym("ldr-h"), 4, 0, 0}, __th_2)
	__th_4 := alCons([]any{alSym("sbfm"), 4, 4, 0, 15}, __th_3)
	__th_5 := alCons([]any{alSym("cmp-i"), 3, 1}, __th_4)
	__th_6 := alCons([]any{alSym("bcond"), "gt", ".Lr5a_vi_full"}, __th_5)
	__th_7 := alCons([]any{alSym("add-i"), 4, 4, 4}, __th_6)
	__th_8 := alCons([]any{alSym("sbfm"), 4, 4, 3, 63}, __th_7)
	__th_9 := alCons([]any{alSym("cbz"), 4, ".Lr5a_vi_zret"}, __th_8)
	__th_10 := alCons([]any{alSym("mov-rr"), 5, 1}, __th_9)
	__th_11 := alCons([]any{alSym("ldr-w"), 6, 5, 0}, __th_10)
	__th_12 := alCons([]any{alSym("add-r"), 5, 5, 2}, __th_11)
	__th_13 := alCons([]any{alSym("ldr-w"), 7, 5, 0}, __th_12)
	__th_14 := alCons([]any{alSym("orr-r-lsl"), 6, 6, 7, 32}, __th_13)
	__th_15 := alCons([]any{alSym("add-r"), 5, 5, 2}, __th_14)
	__th_16 := alCons([]any{alSym("ldr-w"), 7, 5, 0}, __th_15)
	__th_17 := alCons([]any{alSym("add-r"), 5, 5, 2}, __th_16)
	__th_18 := alCons([]any{alSym("ldr-w"), 8, 5, 0}, __th_17)
	__th_19 := alCons([]any{alSym("orr-r-lsl"), 7, 7, 8, 32}, __th_18)
	__th_20 := alCons([]any{alSym("raw-u32"), 1308757121}, __th_19)
	__th_21 := alCons([]any{alSym("raw-u32"), 2657550528}, __th_20)
	__th_22 := alCons([]any{alSym("raw-u32"), 2657550562}, __th_21)
	__th_23 := alCons([]any{alSym("raw-u32"), 789095424}, __th_22)
	__th_24 := alCons([]any{alSym("raw-u32"), 789095490}, __th_23)
	__th_25 := alCons([]any{alSym("raw-u32"), 1314982912}, __th_24)
	__th_26 := alCons([]any{alSym("raw-u32"), 1314982978}, __th_25)
	__th_27 := alCons([]any{alSym("raw-u32"), 773924864}, __th_26)
	__th_28 := alCons([]any{alSym("raw-u32"), 1847666752}, __th_27)
	__th_29 := alCons([]any{alSym("raw-u32"), 1309162502}, __th_28)
	__th_30 := alCons([]any{alSym("raw-u32"), 1310211079}, __th_29)
	__th_31 := alCons([]any{alSym("str-w"), 6, 1, 0}, __th_30)
	__th_32 := alCons([]any{alSym("ubfm"), 6, 6, 32, 63}, __th_31)
	__th_33 := alCons([]any{alSym("add-r"), 1, 1, 2}, __th_32)
	__th_34 := alCons([]any{alSym("str-w"), 6, 1, 0}, __th_33)
	__th_35 := alCons([]any{alSym("add-r"), 1, 1, 2}, __th_34)
	__th_36 := alCons([]any{alSym("str-w"), 7, 1, 0}, __th_35)
	__th_37 := alCons([]any{alSym("ubfm"), 7, 7, 32, 63}, __th_36)
	__th_38 := alCons([]any{alSym("add-r"), 1, 1, 2}, __th_37)
	__th_39 := alCons([]any{alSym("str-w"), 7, 1, 0}, __th_38)
	__th_40 := alCons([]any{alSym("lbl"), ".Lr5a_vi_zret"}, __th_39)
	__th_41 := alCons([]any{alSym("ret")}, __th_40)
	__th_42 := alCons([]any{alSym("lbl"), ".Lr5a_vi_full"}, __th_41)
	__th_43 := alCons([]any{alSym("ldr-q"), 0, 0, 0}, __th_42)
	__th_44 := alCons([]any{alSym("ldr-q"), 2, 0, 16}, __th_43)
	__th_45 := alCons(xaR4aR2(1326490624, 1, 0), __th_44)
	__th_46 := alCons(xaR4aR2(252748800, 0, 0), __th_45)
	__th_47 := alCons(xaR4aR2(1326490624, 3, 2), __th_46)
	__th_48 := alCons(xaR4aR2(252748800, 2, 2), __th_47)
	__th_49 := alCons([]any{alSym("v-add"), alSym("s4"), 4, 0, 2}, __th_48)
	__th_50 := alCons([]any{alSym("v-sub"), alSym("s4"), 5, 0, 2}, __th_49)
	__th_51 := alCons([]any{alSym("v-mul"), alSym("s4"), 6, 1, 25}, __th_50)
	__th_52 := alCons([]any{alSym("v-sshr"), alSym("s4"), 6, 6, 16}, __th_51)
	__th_53 := alCons([]any{alSym("v-mul"), alSym("s4"), 7, 3, 24}, __th_52)
	__th_54 := alCons([]any{alSym("v-sshr"), alSym("s4"), 7, 7, 16}, __th_53)
	__th_55 := alCons([]any{alSym("v-add"), alSym("s4"), 7, 7, 3}, __th_54)
	__th_56 := alCons([]any{alSym("v-sub"), alSym("s4"), 6, 6, 7}, __th_55)
	__th_57 := alCons([]any{alSym("v-mul"), alSym("s4"), 7, 1, 24}, __th_56)
	__th_58 := alCons([]any{alSym("v-sshr"), alSym("s4"), 7, 7, 16}, __th_57)
	__th_59 := alCons([]any{alSym("v-add"), alSym("s4"), 7, 7, 1}, __th_58)
	__th_60 := alCons([]any{alSym("v-mul"), alSym("s4"), 16, 3, 25}, __th_59)
	__th_61 := alCons([]any{alSym("v-sshr"), alSym("s4"), 16, 16, 16}, __th_60)
	__th_62 := alCons([]any{alSym("v-add"), alSym("s4"), 7, 7, 16}, __th_61)
	__th_63 := alCons([]any{alSym("v-add"), alSym("s4"), 0, 4, 7}, __th_62)
	__th_64 := alCons([]any{alSym("v-add"), alSym("s4"), 1, 5, 6}, __th_63)
	__th_65 := alCons([]any{alSym("v-sub"), alSym("s4"), 2, 5, 6}, __th_64)
	__th_66 := alCons([]any{alSym("v-sub"), alSym("s4"), 3, 4, 7}, __th_65)
	__th_67 := xaR5aVp8Trn4(__th_66)
	__th_68 := alCons([]any{alSym("v-add"), alSym("s4"), 0, 0, 26}, __th_67)
	__th_69 := alCons([]any{alSym("v-add"), alSym("s4"), 4, 0, 2}, __th_68)
	__th_70 := alCons([]any{alSym("v-sub"), alSym("s4"), 5, 0, 2}, __th_69)
	__th_71 := xaR5aVp8Smul16(6, 1, 25, __th_70)
	__th_72 := xaR5aVp8Smul16(7, 3, 24, __th_71)
	__th_73 := alCons([]any{alSym("v-add"), alSym("s4"), 7, 7, 3}, __th_72)
	__th_74 := alCons([]any{alSym("v-sub"), alSym("s4"), 6, 6, 7}, __th_73)
	__th_75 := xaR5aVp8Smul16(7, 1, 24, __th_74)
	__th_76 := alCons([]any{alSym("v-add"), alSym("s4"), 7, 7, 1}, __th_75)
	__th_77 := xaR5aVp8Smul16(18, 3, 25, __th_76)
	__th_78 := alCons([]any{alSym("v-add"), alSym("s4"), 7, 7, 18}, __th_77)
	__th_79 := alCons([]any{alSym("v-add"), alSym("s4"), 0, 4, 7}, __th_78)
	__th_80 := alCons([]any{alSym("v-sshr"), alSym("s4"), 0, 0, 3}, __th_79)
	__th_81 := alCons([]any{alSym("v-add"), alSym("s4"), 1, 5, 6}, __th_80)
	__th_82 := alCons([]any{alSym("v-sshr"), alSym("s4"), 1, 1, 3}, __th_81)
	__th_83 := alCons([]any{alSym("v-sub"), alSym("s4"), 2, 5, 6}, __th_82)
	__th_84 := alCons([]any{alSym("v-sshr"), alSym("s4"), 2, 2, 3}, __th_83)
	__th_85 := alCons([]any{alSym("v-sub"), alSym("s4"), 3, 4, 7}, __th_84)
	__th_86 := alCons([]any{alSym("v-sshr"), alSym("s4"), 3, 3, 3}, __th_85)
	__th_87 := xaR5aVp8Trn4(__th_86)
	__th_88 := alCons(xaR4aR2(241256448, 0, 0), __th_87)
	__th_89 := alCons(xaR4aR2(1314998272, 0, 1), __th_88)
	__th_90 := alCons(xaR4aR2(241256448, 2, 2), __th_89)
	__th_91 := alCons(xaR4aR2(1314998272, 2, 3), __th_90)
	__th_92 := alCons([]any{alSym("mov-rr"), 5, 1}, __th_91)
	__th_93 := alCons([]any{alSym("ldr-w"), 6, 5, 0}, __th_92)
	__th_94 := alCons([]any{alSym("add-r"), 5, 5, 2}, __th_93)
	__th_95 := alCons([]any{alSym("ldr-w"), 7, 5, 0}, __th_94)
	__th_96 := alCons([]any{alSym("orr-r-lsl"), 6, 6, 7, 32}, __th_95)
	__th_97 := alCons([]any{alSym("add-r"), 5, 5, 2}, __th_96)
	__th_98 := alCons([]any{alSym("ldr-w"), 7, 5, 0}, __th_97)
	__th_99 := alCons([]any{alSym("add-r"), 5, 5, 2}, __th_98)
	__th_100 := alCons([]any{alSym("ldr-w"), 8, 5, 0}, __th_99)
	__th_101 := alCons([]any{alSym("orr-r-lsl"), 7, 7, 8, 32}, __th_100)
	__th_102 := alCons(xaR4aR2(2657550336, 4, 6), __th_101)
	__th_103 := alCons(xaR4aR2(1310202880, 4, 7), __th_102)
	__th_104 := alCons(xaR4aR2(1862837248, 5, 4), __th_103)
	__th_105 := alCons(xaR4aR2(789095424, 4, 4), __th_104)
	__th_106 := alCons(xaR4aR3(1314917376, 4, 4, 0), __th_105)
	__th_107 := alCons(xaR4aR3(1314917376, 5, 5, 2), __th_106)
	__th_108 := alCons(xaR4aR2(773924864, 4, 4), __th_107)
	__th_109 := alCons(xaR4aR2(1847666688, 4, 5), __th_108)
	__th_110 := alCons([]any{alSym("v-umov-d"), 6, 4, 0}, __th_109)
	__th_111 := alCons([]any{alSym("v-umov-d"), 7, 4, 1}, __th_110)
	__th_112 := alCons([]any{alSym("str-w"), 6, 1, 0}, __th_111)
	__th_113 := alCons([]any{alSym("ubfm"), 6, 6, 32, 63}, __th_112)
	__th_114 := alCons([]any{alSym("add-r"), 1, 1, 2}, __th_113)
	__th_115 := alCons([]any{alSym("str-w"), 6, 1, 0}, __th_114)
	__th_116 := alCons([]any{alSym("add-r"), 1, 1, 2}, __th_115)
	__th_117 := alCons([]any{alSym("str-w"), 7, 1, 0}, __th_116)
	__th_118 := alCons([]any{alSym("ubfm"), 7, 7, 32, 63}, __th_117)
	__th_119 := alCons([]any{alSym("add-r"), 1, 1, 2}, __th_118)
	__th_120 := alCons([]any{alSym("str-w"), 7, 1, 0}, __th_119)
	return alCons([]any{alSym("ret")}, __th_120)
}

// Emit exact RFC 6386 16x16 & 8x8 VP8 intra predictor `.Lr5a_psq(x0=mode, x1=dst, x2=stride, x3=sz, x4=has_top, x5=has_left)`.
// Vectorized ARMv8.0 NEON DC top sum (`uaddlv`), 16B/8B fill/V/H stores, and branchless NEON `TM_PRED`!
// local
func xaR5aVp8PredSq(acc any) any {
	__th_1 := acc
	__th_2 := alCons([]any{alSym("lbl"), ".Lr5a_psq"}, __th_1)
	__th_3 := alCons([]any{alSym("cbnz"), 0, ".Lr5a_ps_nv"}, __th_2)
	__th_4 := alCons([]any{alSym("orr-r"), 6, 4, 5}, __th_3)
	__th_5 := alCons([]any{alSym("cbnz"), 6, ".Lr5a_ps_dcs"}, __th_4)
	__th_6 := alCons([]any{alSym("movz"), 0, 128, 0}, __th_5)
	__th_7 := alCons([]any{alSym("b"), ".Lr5a_ps_fill"}, __th_6)
	__th_8 := alCons([]any{alSym("lbl"), ".Lr5a_ps_dcs"}, __th_7)
	__th_9 := alCons([]any{alSym("movz"), 0, 0, 0}, __th_8)
	__th_10 := alCons([]any{alSym("cbz"), 4, ".Lr5a_ps_dcl"}, __th_9)
	__th_11 := alCons([]any{alSym("sub-r"), 6, 1, 2}, __th_10)
	__th_12 := alCons([]any{alSym("cmp-i"), 3, 16}, __th_11)
	__th_13 := alCons([]any{alSym("bcond"), "ne", ".Lr5a_ps_dct8"}, __th_12)
	__th_14 := alCons([]any{alSym("ldr-q"), 0, 6, 0}, __th_13)
	__th_15 := alCons(xaR4aR2(1848653824, 0, 0), __th_14)
	__th_16 := alCons([]any{alSym("v-umov-h"), 0, 0, 0}, __th_15)
	__th_17 := alCons([]any{alSym("b"), ".Lr5a_ps_dcl"}, __th_16)
	__th_18 := alCons([]any{alSym("lbl"), ".Lr5a_ps_dct8"}, __th_17)
	__th_19 := alCons([]any{alSym("ldr-d"), 0, 6, 0}, __th_18)
	__th_20 := alCons(xaR4aR2(774912000, 0, 0), __th_19)
	__th_21 := alCons([]any{alSym("v-umov-h"), 0, 0, 0}, __th_20)
	__th_22 := alCons([]any{alSym("lbl"), ".Lr5a_ps_dcl"}, __th_21)
	__th_23 := alCons([]any{alSym("cbz"), 5, ".Lr5a_ps_dcd"}, __th_22)
	__th_24 := alCons([]any{alSym("sub-i"), 6, 1, 1}, __th_23)
	__th_25 := alCons([]any{alSym("mov-rr"), 7, 3}, __th_24)
	__th_26 := alCons([]any{alSym("lbl"), ".Lr5a_ps_dclp"}, __th_25)
	__th_27 := alCons([]any{alSym("ldr-b"), 8, 6, 0}, __th_26)
	__th_28 := alCons([]any{alSym("add-r"), 0, 0, 8}, __th_27)
	__th_29 := alCons([]any{alSym("add-r"), 6, 6, 2}, __th_28)
	__th_30 := alCons([]any{alSym("sub-i"), 7, 7, 1}, __th_29)
	__th_31 := alCons([]any{alSym("cbnz"), 7, ".Lr5a_ps_dclp"}, __th_30)
	__th_32 := alCons([]any{alSym("lbl"), ".Lr5a_ps_dcd"}, __th_31)
	__th_33 := alCons([]any{alSym("and-r"), 6, 4, 5}, __th_32)
	__th_34 := alCons([]any{alSym("cbz"), 6, ".Lr5a_ps_dco"}, __th_33)
	__th_35 := alCons([]any{alSym("add-r"), 0, 0, 3}, __th_34)
	__th_36 := alCons([]any{alSym("movz"), 6, 4, 0}, __th_35)
	__th_37 := alCons([]any{alSym("cmp-i"), 3, 16}, __th_36)
	__th_38 := alCons([]any{alSym("bcond"), "ne", ".Lr5a_ps_sh"}, __th_37)
	__th_39 := alCons([]any{alSym("movz"), 6, 5, 0}, __th_38)
	__th_40 := alCons([]any{alSym("b"), ".Lr5a_ps_sh"}, __th_39)
	__th_41 := alCons([]any{alSym("lbl"), ".Lr5a_ps_dco"}, __th_40)
	__th_42 := alCons([]any{alSym("ubfm"), 7, 3, 1, 63}, __th_41)
	__th_43 := alCons([]any{alSym("add-r"), 0, 0, 7}, __th_42)
	__th_44 := alCons([]any{alSym("movz"), 6, 3, 0}, __th_43)
	__th_45 := alCons([]any{alSym("cmp-i"), 3, 16}, __th_44)
	__th_46 := alCons([]any{alSym("bcond"), "ne", ".Lr5a_ps_sh"}, __th_45)
	__th_47 := alCons([]any{alSym("movz"), 6, 4, 0}, __th_46)
	__th_48 := alCons([]any{alSym("lbl"), ".Lr5a_ps_sh"}, __th_47)
	__th_49 := alCons([]any{alSym("lsrv"), 0, 0, 6}, __th_48)
	__th_50 := alCons([]any{alSym("lbl"), ".Lr5a_ps_fill"}, __th_49)
	__th_51 := alCons([]any{alSym("v-dup-gpr"), alSym("b16"), 0, 0}, __th_50)
	__th_52 := alCons([]any{alSym("mov-rr"), 6, 1}, __th_51)
	__th_53 := alCons([]any{alSym("mov-rr"), 7, 3}, __th_52)
	__th_54 := alCons([]any{alSym("cmp-i"), 3, 16}, __th_53)
	__th_55 := alCons([]any{alSym("bcond"), "ne", ".Lr5a_ps_f8"}, __th_54)
	__th_56 := alCons([]any{alSym("lbl"), ".Lr5a_ps_f16"}, __th_55)
	__th_57 := alCons([]any{alSym("str-q"), 0, 6, 0}, __th_56)
	__th_58 := alCons([]any{alSym("add-r"), 6, 6, 2}, __th_57)
	__th_59 := alCons([]any{alSym("sub-i"), 7, 7, 1}, __th_58)
	__th_60 := alCons([]any{alSym("cbnz"), 7, ".Lr5a_ps_f16"}, __th_59)
	__th_61 := alCons([]any{alSym("ret")}, __th_60)
	__th_62 := alCons([]any{alSym("lbl"), ".Lr5a_ps_f8"}, __th_61)
	__th_63 := alCons([]any{alSym("str-d"), 0, 6, 0}, __th_62)
	__th_64 := alCons([]any{alSym("add-r"), 6, 6, 2}, __th_63)
	__th_65 := alCons([]any{alSym("sub-i"), 7, 7, 1}, __th_64)
	__th_66 := alCons([]any{alSym("cbnz"), 7, ".Lr5a_ps_f8"}, __th_65)
	__th_67 := alCons([]any{alSym("ret")}, __th_66)
	__th_68 := alCons([]any{alSym("lbl"), ".Lr5a_ps_nv"}, __th_67)
	__th_69 := alCons([]any{alSym("cmp-i"), 0, 2}, __th_68)
	__th_70 := alCons([]any{alSym("bcond"), "ne", ".Lr5a_ps_nh"}, __th_69)
	__th_71 := alCons([]any{alSym("cbnz"), 4, ".Lr5a_ps_vt"}, __th_70)
	__th_72 := alCons([]any{alSym("movz"), 0, 127, 0}, __th_71)
	__th_73 := alCons([]any{alSym("b"), ".Lr5a_ps_fill"}, __th_72)
	__th_74 := alCons([]any{alSym("lbl"), ".Lr5a_ps_vt"}, __th_73)
	__th_75 := alCons([]any{alSym("sub-r"), 8, 1, 2}, __th_74)
	__th_76 := alCons([]any{alSym("mov-rr"), 6, 1}, __th_75)
	__th_77 := alCons([]any{alSym("mov-rr"), 7, 3}, __th_76)
	__th_78 := alCons([]any{alSym("cmp-i"), 3, 16}, __th_77)
	__th_79 := alCons([]any{alSym("bcond"), "ne", ".Lr5a_ps_v8"}, __th_78)
	__th_80 := alCons([]any{alSym("ldr-q"), 0, 8, 0}, __th_79)
	__th_81 := alCons([]any{alSym("lbl"), ".Lr5a_ps_v16"}, __th_80)
	__th_82 := alCons([]any{alSym("str-q"), 0, 6, 0}, __th_81)
	__th_83 := alCons([]any{alSym("add-r"), 6, 6, 2}, __th_82)
	__th_84 := alCons([]any{alSym("sub-i"), 7, 7, 1}, __th_83)
	__th_85 := alCons([]any{alSym("cbnz"), 7, ".Lr5a_ps_v16"}, __th_84)
	__th_86 := alCons([]any{alSym("ret")}, __th_85)
	__th_87 := alCons([]any{alSym("lbl"), ".Lr5a_ps_v8"}, __th_86)
	__th_88 := alCons([]any{alSym("ldr-d"), 0, 8, 0}, __th_87)
	__th_89 := alCons([]any{alSym("lbl"), ".Lr5a_ps_v8l"}, __th_88)
	__th_90 := alCons([]any{alSym("str-d"), 0, 6, 0}, __th_89)
	__th_91 := alCons([]any{alSym("add-r"), 6, 6, 2}, __th_90)
	__th_92 := alCons([]any{alSym("sub-i"), 7, 7, 1}, __th_91)
	__th_93 := alCons([]any{alSym("cbnz"), 7, ".Lr5a_ps_v8l"}, __th_92)
	__th_94 := alCons([]any{alSym("ret")}, __th_93)
	__th_95 := alCons([]any{alSym("lbl"), ".Lr5a_ps_nh"}, __th_94)
	__th_96 := alCons([]any{alSym("cmp-i"), 0, 3}, __th_95)
	__th_97 := alCons([]any{alSym("bcond"), "ne", ".Lr5a_ps_tm"}, __th_96)
	__th_98 := alCons([]any{alSym("cbnz"), 5, ".Lr5a_ps_hl"}, __th_97)
	__th_99 := alCons([]any{alSym("movz"), 0, 129, 0}, __th_98)
	__th_100 := alCons([]any{alSym("b"), ".Lr5a_ps_fill"}, __th_99)
	__th_101 := alCons([]any{alSym("lbl"), ".Lr5a_ps_hl"}, __th_100)
	__th_102 := alCons([]any{alSym("mov-rr"), 6, 1}, __th_101)
	__th_103 := alCons([]any{alSym("mov-rr"), 7, 3}, __th_102)
	__th_104 := alCons([]any{alSym("cmp-i"), 3, 16}, __th_103)
	__th_105 := alCons([]any{alSym("bcond"), "ne", ".Lr5a_ps_h8"}, __th_104)
	__th_106 := alCons([]any{alSym("lbl"), ".Lr5a_ps_h16"}, __th_105)
	__th_107 := alCons([]any{alSym("sub-i"), 8, 6, 1}, __th_106)
	__th_108 := alCons([]any{alSym("ldr-b"), 0, 8, 0}, __th_107)
	__th_109 := alCons([]any{alSym("v-dup-gpr"), alSym("b16"), 0, 0}, __th_108)
	__th_110 := alCons([]any{alSym("str-q"), 0, 6, 0}, __th_109)
	__th_111 := alCons([]any{alSym("add-r"), 6, 6, 2}, __th_110)
	__th_112 := alCons([]any{alSym("sub-i"), 7, 7, 1}, __th_111)
	__th_113 := alCons([]any{alSym("cbnz"), 7, ".Lr5a_ps_h16"}, __th_112)
	__th_114 := alCons([]any{alSym("ret")}, __th_113)
	__th_115 := alCons([]any{alSym("lbl"), ".Lr5a_ps_h8"}, __th_114)
	__th_116 := alCons([]any{alSym("sub-i"), 8, 6, 1}, __th_115)
	__th_117 := alCons([]any{alSym("ldr-b"), 0, 8, 0}, __th_116)
	__th_118 := alCons([]any{alSym("v-dup-gpr"), alSym("b16"), 0, 0}, __th_117)
	__th_119 := alCons([]any{alSym("str-d"), 0, 6, 0}, __th_118)
	__th_120 := alCons([]any{alSym("add-r"), 6, 6, 2}, __th_119)
	__th_121 := alCons([]any{alSym("sub-i"), 7, 7, 1}, __th_120)
	__th_122 := alCons([]any{alSym("cbnz"), 7, ".Lr5a_ps_h8"}, __th_121)
	__th_123 := alCons([]any{alSym("ret")}, __th_122)
	__th_124 := alCons([]any{alSym("lbl"), ".Lr5a_ps_tm"}, __th_123)
	__th_125 := alCons([]any{alSym("movz"), 9, 127, 0}, __th_124)
	__th_126 := alCons([]any{alSym("cbz"), 4, ".Lr5a_ps_tmnt"}, __th_125)
	__th_127 := alCons([]any{alSym("sub-r"), 10, 1, 2}, __th_126)
	__th_128 := alCons([]any{alSym("movz"), 9, 129, 0}, __th_127)
	__th_129 := alCons([]any{alSym("cbz"), 5, ".Lr5a_ps_tmtld"}, __th_128)
	__th_130 := alCons([]any{alSym("sub-i"), 8, 10, 1}, __th_129)
	__th_131 := alCons([]any{alSym("ldr-b"), 9, 8, 0}, __th_130)
	__th_132 := alCons([]any{alSym("lbl"), ".Lr5a_ps_tmtld"}, __th_131)
	__th_133 := alCons([]any{alSym("cmp-i"), 3, 16}, __th_132)
	__th_134 := alCons([]any{alSym("bcond"), "ne", ".Lr5a_ps_tmt8"}, __th_133)
	__th_135 := alCons([]any{alSym("ldr-q"), 0, 10, 0}, __th_134)
	__th_136 := alCons(xaR4aR2(1862837248, 1, 0), __th_135)
	__th_137 := alCons(xaR4aR2(789095424, 0, 0), __th_136)
	__th_138 := alCons([]any{alSym("b"), ".Lr5a_ps_tmgo"}, __th_137)
	__th_139 := alCons([]any{alSym("lbl"), ".Lr5a_ps_tmt8"}, __th_138)
	__th_140 := alCons([]any{alSym("ldr-d"), 0, 10, 0}, __th_139)
	__th_141 := alCons(xaR4aR2(789095424, 0, 0), __th_140)
	__th_142 := alCons([]any{alSym("b"), ".Lr5a_ps_tmgo"}, __th_141)
	__th_143 := alCons([]any{alSym("lbl"), ".Lr5a_ps_tmnt"}, __th_142)
	__th_144 := alCons([]any{alSym("v-dup-gpr"), alSym("h8"), 0, 9}, __th_143)
	__th_145 := alCons([]any{alSym("v-mov"), 1, 0}, __th_144)
	__th_146 := alCons([]any{alSym("lbl"), ".Lr5a_ps_tmgo"}, __th_145)
	__th_147 := alCons([]any{alSym("v-dup-gpr"), alSym("h8"), 2, 9}, __th_146)
	__th_148 := alCons([]any{alSym("v-sub"), alSym("h8"), 0, 0, 2}, __th_147)
	__th_149 := alCons([]any{alSym("mov-rr"), 6, 1}, __th_148)
	__th_150 := alCons([]any{alSym("mov-rr"), 7, 3}, __th_149)
	__th_151 := alCons([]any{alSym("cmp-i"), 3, 16}, __th_150)
	__th_152 := alCons([]any{alSym("bcond"), "ne", ".Lr5a_ps_tm8"}, __th_151)
	__th_153 := alCons([]any{alSym("v-sub"), alSym("h8"), 1, 1, 2}, __th_152)
	__th_154 := alCons([]any{alSym("cbz"), 5, ".Lr5a_ps_tm16nl"}, __th_153)
	__th_155 := alCons([]any{alSym("lbl"), ".Lr5a_ps_tm16"}, __th_154)
	__th_156 := alCons([]any{alSym("sub-i"), 8, 6, 1}, __th_155)
	__th_157 := alCons([]any{alSym("ldr-b"), 11, 8, 0}, __th_156)
	__th_158 := alCons([]any{alSym("v-dup-gpr"), alSym("h8"), 3, 11}, __th_157)
	__th_159 := alCons([]any{alSym("v-add"), alSym("h8"), 4, 0, 3}, __th_158)
	__th_160 := alCons([]any{alSym("v-add"), alSym("h8"), 5, 1, 3}, __th_159)
	__th_161 := alCons(xaR4aR2(773924864, 4, 4), __th_160)
	__th_162 := alCons(xaR4aR2(1847666688, 4, 5), __th_161)
	__th_163 := alCons([]any{alSym("str-q"), 4, 6, 0}, __th_162)
	__th_164 := alCons([]any{alSym("add-r"), 6, 6, 2}, __th_163)
	__th_165 := alCons([]any{alSym("sub-i"), 7, 7, 1}, __th_164)
	__th_166 := alCons([]any{alSym("cbnz"), 7, ".Lr5a_ps_tm16"}, __th_165)
	__th_167 := alCons([]any{alSym("ret")}, __th_166)
	__th_168 := alCons([]any{alSym("lbl"), ".Lr5a_ps_tm16nl"}, __th_167)
	__th_169 := alCons([]any{alSym("movz"), 11, 129, 0}, __th_168)
	__th_170 := alCons([]any{alSym("v-dup-gpr"), alSym("h8"), 3, 11}, __th_169)
	__th_171 := alCons([]any{alSym("v-add"), alSym("h8"), 4, 0, 3}, __th_170)
	__th_172 := alCons([]any{alSym("v-add"), alSym("h8"), 5, 1, 3}, __th_171)
	__th_173 := alCons(xaR4aR2(773924864, 4, 4), __th_172)
	__th_174 := alCons(xaR4aR2(1847666688, 4, 5), __th_173)
	__th_175 := alCons([]any{alSym("lbl"), ".Lr5a_ps_tm16f"}, __th_174)
	__th_176 := alCons([]any{alSym("str-q"), 4, 6, 0}, __th_175)
	__th_177 := alCons([]any{alSym("add-r"), 6, 6, 2}, __th_176)
	__th_178 := alCons([]any{alSym("sub-i"), 7, 7, 1}, __th_177)
	__th_179 := alCons([]any{alSym("cbnz"), 7, ".Lr5a_ps_tm16f"}, __th_178)
	__th_180 := alCons([]any{alSym("ret")}, __th_179)
	__th_181 := alCons([]any{alSym("lbl"), ".Lr5a_ps_tm8"}, __th_180)
	__th_182 := alCons([]any{alSym("cbz"), 5, ".Lr5a_ps_tm8nl"}, __th_181)
	__th_183 := alCons([]any{alSym("lbl"), ".Lr5a_ps_tm8l"}, __th_182)
	__th_184 := alCons([]any{alSym("sub-i"), 8, 6, 1}, __th_183)
	__th_185 := alCons([]any{alSym("ldr-b"), 11, 8, 0}, __th_184)
	__th_186 := alCons([]any{alSym("v-dup-gpr"), alSym("h8"), 3, 11}, __th_185)
	__th_187 := alCons([]any{alSym("v-add"), alSym("h8"), 4, 0, 3}, __th_186)
	__th_188 := alCons(xaR4aR2(773924864, 4, 4), __th_187)
	__th_189 := alCons([]any{alSym("str-d"), 4, 6, 0}, __th_188)
	__th_190 := alCons([]any{alSym("add-r"), 6, 6, 2}, __th_189)
	__th_191 := alCons([]any{alSym("sub-i"), 7, 7, 1}, __th_190)
	__th_192 := alCons([]any{alSym("cbnz"), 7, ".Lr5a_ps_tm8l"}, __th_191)
	__th_193 := alCons([]any{alSym("ret")}, __th_192)
	__th_194 := alCons([]any{alSym("lbl"), ".Lr5a_ps_tm8nl"}, __th_193)
	__th_195 := alCons([]any{alSym("movz"), 11, 129, 0}, __th_194)
	__th_196 := alCons([]any{alSym("v-dup-gpr"), alSym("h8"), 3, 11}, __th_195)
	__th_197 := alCons([]any{alSym("v-add"), alSym("h8"), 4, 0, 3}, __th_196)
	__th_198 := alCons(xaR4aR2(773924864, 4, 4), __th_197)
	__th_199 := alCons([]any{alSym("lbl"), ".Lr5a_ps_tm8f"}, __th_198)
	__th_200 := alCons([]any{alSym("str-d"), 4, 6, 0}, __th_199)
	__th_201 := alCons([]any{alSym("add-r"), 6, 6, 2}, __th_200)
	__th_202 := alCons([]any{alSym("sub-i"), 7, 7, 1}, __th_201)
	__th_203 := alCons([]any{alSym("cbnz"), 7, ".Lr5a_ps_tm8f"}, __th_202)
	return alCons([]any{alSym("ret")}, __th_203)
}

// Helper: store 4x4 u32 rows to [x1] stride x2 (splat=t: 4x w4; splat=nil: lo/hi w6 then lo/hi w7).
// local
func xaR5aSt4x4(splatP any, acc any) any {
	if alTruthy(splatP) {
		__th_1 := acc
		__th_2 := alCons([]any{alSym("str-w"), 4, 1, 0}, __th_1)
		__th_3 := alCons([]any{alSym("add-r"), 1, 1, 2}, __th_2)
		__th_4 := alCons([]any{alSym("str-w"), 4, 1, 0}, __th_3)
		__th_5 := alCons([]any{alSym("add-r"), 1, 1, 2}, __th_4)
		__th_6 := alCons([]any{alSym("str-w"), 4, 1, 0}, __th_5)
		__th_7 := alCons([]any{alSym("add-r"), 1, 1, 2}, __th_6)
		return alCons([]any{alSym("str-w"), 4, 1, 0}, __th_7)
	} else {
		__th_1 := acc
		__th_2 := alCons([]any{alSym("str-w"), 6, 1, 0}, __th_1)
		__th_3 := alCons([]any{alSym("ubfm"), 6, 6, 32, 63}, __th_2)
		__th_4 := alCons([]any{alSym("add-r"), 1, 1, 2}, __th_3)
		__th_5 := alCons([]any{alSym("str-w"), 6, 1, 0}, __th_4)
		__th_6 := alCons([]any{alSym("add-r"), 1, 1, 2}, __th_5)
		__th_7 := alCons([]any{alSym("str-w"), 7, 1, 0}, __th_6)
		__th_8 := alCons([]any{alSym("ubfm"), 7, 7, 32, 63}, __th_7)
		__th_9 := alCons([]any{alSym("add-r"), 1, 1, 2}, __th_8)
		return alCons([]any{alSym("str-w"), 7, 1, 0}, __th_9)
	}
}

// Emit branchless NEON 4x4 TrueMotion core (`w4=[L0..L3]`, `w5=[T0..T3]`, `x6=A` -> store 4x4 to `[x1]`, stride `x2`).
// local
func xaR5aVp8Tm4(acc any) any {
	__th_1 := acc
	__th_2 := alCons([]any{alSym("fmov-sx"), 0, 5}, __th_1)
	__th_3 := alCons(xaR4aR2(789095424, 0, 0), __th_2)
	__th_4 := alCons([]any{alSym("v-dup-gpr"), alSym("h8"), 2, 6}, __th_3)
	__th_5 := alCons([]any{alSym("v-sub"), alSym("h8"), 0, 0, 2}, __th_4)
	__th_6 := alCons(xaR4aR2(1309148160, 0, 0), __th_5)
	__th_7 := alCons([]any{alSym("fmov-sx"), 1, 4}, __th_6)
	__th_8 := alCons(xaR4aR2(789095424, 1, 1), __th_7)
	__th_9 := alCons(xaR4aR3(1312831488, 1, 1, 1), __th_8)
	__th_10 := alCons(xaR4aR3(1312831488, 2, 1, 1), __th_9)
	__th_11 := alCons(xaR4aR3(1312847872, 3, 1, 1), __th_10)
	__th_12 := alCons([]any{alSym("v-add"), alSym("h8"), 2, 2, 0}, __th_11)
	__th_13 := alCons([]any{alSym("v-add"), alSym("h8"), 3, 3, 0}, __th_12)
	__th_14 := alCons(xaR4aR2(773924864, 2, 2), __th_13)
	__th_15 := alCons(xaR4aR2(1847666688, 2, 3), __th_14)
	__th_16 := alCons([]any{alSym("v-umov-d"), 6, 2, 0}, __th_15)
	__th_17 := alCons([]any{alSym("v-umov-d"), 7, 2, 1}, __th_16)
	return xaR5aSt4x4(nil, __th_17)
}

// Emit exact RFC 6386 4x4 VP8 intra predictor `.Lr5a_p4(x0=mode, x1=dst, x2=stride, x3=flags)` part A: frameless B_DC/B_TM + border!
// local
func xaR5aVp8Pred4x4A(acc any) any {
	__th_1 := acc
	__th_2 := alCons([]any{alSym("lbl"), ".Lr5a_p4"}, __th_1)
	__th_3 := alCons([]any{alSym("cmp-i"), 0, 1}, __th_2)
	__th_4 := alCons([]any{alSym("bcond"), "hi", ".Lr5a_p4_slow"}, __th_3)
	__th_5 := alCons([]any{alSym("ubfm"), 4, 3, 0, 1}, __th_4)
	__th_6 := alCons([]any{alSym("cmp-i"), 4, 3}, __th_5)
	__th_7 := alCons([]any{alSym("bcond"), "ne", ".Lr5a_p4_slow"}, __th_6)
	__th_8 := alCons([]any{alSym("sub-r"), 5, 1, 2}, __th_7)
	__th_9 := alCons([]any{alSym("sub-i"), 7, 1, 1}, __th_8)
	__th_10 := alCons([]any{alSym("ldr-b"), 4, 7, 0}, __th_9)
	__th_11 := alCons([]any{alSym("add-r"), 7, 7, 2}, __th_10)
	__th_12 := alCons([]any{alSym("ldr-b"), 8, 7, 0}, __th_11)
	__th_13 := alCons([]any{alSym("orr-r-lsl"), 4, 4, 8, 8}, __th_12)
	__th_14 := alCons([]any{alSym("add-r"), 7, 7, 2}, __th_13)
	__th_15 := alCons([]any{alSym("ldr-b"), 8, 7, 0}, __th_14)
	__th_16 := alCons([]any{alSym("orr-r-lsl"), 4, 4, 8, 16}, __th_15)
	__th_17 := alCons([]any{alSym("add-r"), 7, 7, 2}, __th_16)
	__th_18 := alCons([]any{alSym("ldr-b"), 8, 7, 0}, __th_17)
	__th_19 := alCons([]any{alSym("orr-r-lsl"), 4, 4, 8, 24}, __th_18)
	__th_20 := alCons([]any{alSym("cbnz"), 0, ".Lr5a_p4_ftm"}, __th_19)
	__th_21 := alCons([]any{alSym("ldr-w"), 5, 5, 0}, __th_20)
	__th_22 := alCons([]any{alSym("orr-r-lsl"), 4, 4, 5, 32}, __th_21)
	__th_23 := alCons(xaR4aR2(2657550336, 0, 4), __th_22)
	__th_24 := alCons(xaR4aR2(774912000, 0, 0), __th_23)
	__th_25 := alCons([]any{alSym("v-umov-h"), 4, 0, 0}, __th_24)
	__th_26 := alCons([]any{alSym("add-i"), 4, 4, 4}, __th_25)
	__th_27 := alCons([]any{alSym("ubfm"), 4, 4, 3, 63}, __th_26)
	__th_28 := alCons([]any{alSym("orr-r-lsl"), 4, 4, 4, 8}, __th_27)
	__th_29 := alCons([]any{alSym("orr-r-lsl"), 4, 4, 4, 16}, __th_28)
	__th_30 := xaR5aSt4x4(true, __th_29)
	__th_31 := alCons([]any{alSym("ret")}, __th_30)
	__th_32 := alCons([]any{alSym("lbl"), ".Lr5a_p4_ftm"}, __th_31)
	__th_33 := alCons([]any{alSym("sub-i"), 6, 5, 1}, __th_32)
	__th_34 := alCons([]any{alSym("ldr-b"), 6, 6, 0}, __th_33)
	__th_35 := alCons([]any{alSym("ldr-w"), 5, 5, 0}, __th_34)
	__th_36 := xaR5aVp8Tm4(__th_35)
	__th_37 := alCons([]any{alSym("ret")}, __th_36)
	__th_38 := alCons([]any{alSym("lbl"), ".Lr5a_p4_slow"}, __th_37)
	__th_39 := alCons([]any{alSym("sub-i"), 31, 31, 32}, __th_38)
	__th_40 := alCons([]any{alSym("ubfm"), 4, 3, 1, 1}, __th_39)
	__th_41 := alCons([]any{alSym("cbnz"), 4, ".Lr5a_p4_hl"}, __th_40)
	__th_42 := alCons([]any{alSym("movz"), 4, 33153, 0}, __th_41)
	__th_43 := alCons([]any{alSym("orr-r-lsl"), 4, 4, 4, 16}, __th_42)
	__th_44 := alCons([]any{alSym("str-w"), 4, 31, 0}, __th_43)
	__th_45 := alCons([]any{alSym("b"), ".Lr5a_p4_td"}, __th_44)
	__th_46 := alCons([]any{alSym("lbl"), ".Lr5a_p4_hl"}, __th_45)
	__th_47 := alCons([]any{alSym("sub-i"), 5, 1, 1}, __th_46)
	__th_48 := alCons([]any{alSym("ldr-b"), 6, 5, 0}, __th_47)
	__th_49 := alCons([]any{alSym("str-b"), 6, 31, 3}, __th_48)
	__th_50 := alCons([]any{alSym("add-r"), 5, 5, 2}, __th_49)
	__th_51 := alCons([]any{alSym("ldr-b"), 6, 5, 0}, __th_50)
	__th_52 := alCons([]any{alSym("str-b"), 6, 31, 2}, __th_51)
	__th_53 := alCons([]any{alSym("add-r"), 5, 5, 2}, __th_52)
	__th_54 := alCons([]any{alSym("ldr-b"), 6, 5, 0}, __th_53)
	__th_55 := alCons([]any{alSym("str-b"), 6, 31, 1}, __th_54)
	__th_56 := alCons([]any{alSym("add-r"), 5, 5, 2}, __th_55)
	__th_57 := alCons([]any{alSym("ldr-b"), 6, 5, 0}, __th_56)
	__th_58 := alCons([]any{alSym("str-b"), 6, 31, 0}, __th_57)
	__th_59 := alCons([]any{alSym("lbl"), ".Lr5a_p4_td"}, __th_58)
	__th_60 := alCons([]any{alSym("ubfm"), 4, 3, 0, 0}, __th_59)
	__th_61 := alCons([]any{alSym("cbnz"), 4, ".Lr5a_p4_ht"}, __th_60)
	__th_62 := alCons([]any{alSym("movz"), 4, 127, 0}, __th_61)
	__th_63 := alCons([]any{alSym("str-b"), 4, 31, 4}, __th_62)
	__th_64 := alCons([]any{alSym("orr-r-lsl"), 4, 4, 4, 8}, __th_63)
	__th_65 := alCons([]any{alSym("orr-r-lsl"), 4, 4, 4, 16}, __th_64)
	__th_66 := alCons([]any{alSym("stur-w"), 4, 31, 5}, __th_65)
	__th_67 := alCons([]any{alSym("stur-w"), 4, 31, 9}, __th_66)
	__th_68 := alCons([]any{alSym("b"), ".Lr5a_p4_go"}, __th_67)
	__th_69 := alCons([]any{alSym("lbl"), ".Lr5a_p4_ht"}, __th_68)
	__th_70 := alCons([]any{alSym("sub-r"), 5, 1, 2}, __th_69)
	__th_71 := alCons([]any{alSym("ldr-w"), 6, 5, 0}, __th_70)
	__th_72 := alCons([]any{alSym("stur-w"), 6, 31, 5}, __th_71)
	__th_73 := alCons([]any{alSym("movz"), 6, 129, 0}, __th_72)
	__th_74 := alCons([]any{alSym("ubfm"), 4, 3, 1, 1}, __th_73)
	__th_75 := alCons([]any{alSym("cbz"), 4, ".Lr5a_p4_ast"}, __th_74)
	__th_76 := alCons([]any{alSym("sub-i"), 7, 5, 1}, __th_75)
	__th_77 := alCons([]any{alSym("ldr-b"), 6, 7, 0}, __th_76)
	__th_78 := alCons([]any{alSym("lbl"), ".Lr5a_p4_ast"}, __th_77)
	__th_79 := alCons([]any{alSym("str-b"), 6, 31, 4}, __th_78)
	__th_80 := alCons([]any{alSym("ubfm"), 4, 3, 2, 2}, __th_79)
	__th_81 := alCons([]any{alSym("cbnz"), 4, ".Lr5a_p4_tr0"}, __th_80)
	__th_82 := alCons([]any{alSym("ubfm"), 4, 3, 3, 3}, __th_81)
	__th_83 := alCons([]any{alSym("cbnz"), 4, ".Lr5a_p4_tr1"}, __th_82)
	__th_84 := alCons([]any{alSym("movz"), 6, 127, 0}, __th_83)
	__th_85 := alCons([]any{alSym("orr-r-lsl"), 6, 6, 6, 8}, __th_84)
	__th_86 := alCons([]any{alSym("orr-r-lsl"), 6, 6, 6, 16}, __th_85)
	__th_87 := alCons([]any{alSym("stur-w"), 6, 31, 9}, __th_86)
	__th_88 := alCons([]any{alSym("b"), ".Lr5a_p4_go"}, __th_87)
	__th_89 := alCons([]any{alSym("lbl"), ".Lr5a_p4_tr1"}, __th_88)
	__th_90 := alCons([]any{alSym("ubfm"), 6, 3, 5, 6}, __th_89)
	__th_91 := alCons([]any{alSym("ubfm"), 6, 6, 62, 61}, __th_90)
	__th_92 := alCons([]any{alSym("mul"), 6, 6, 2}, __th_91)
	__th_93 := alCons([]any{alSym("sub-r"), 5, 5, 6}, __th_92)
	__th_94 := alCons([]any{alSym("ubfm"), 4, 3, 4, 4}, __th_93)
	__th_95 := alCons([]any{alSym("cbnz"), 4, ".Lr5a_p4_tr0"}, __th_94)
	__th_96 := alCons([]any{alSym("ldr-b"), 6, 5, 3}, __th_95)
	__th_97 := alCons([]any{alSym("orr-r-lsl"), 6, 6, 6, 8}, __th_96)
	__th_98 := alCons([]any{alSym("orr-r-lsl"), 6, 6, 6, 16}, __th_97)
	__th_99 := alCons([]any{alSym("stur-w"), 6, 31, 9}, __th_98)
	__th_100 := alCons([]any{alSym("b"), ".Lr5a_p4_go"}, __th_99)
	__th_101 := alCons([]any{alSym("lbl"), ".Lr5a_p4_tr0"}, __th_100)
	__th_102 := alCons([]any{alSym("ldr-w"), 6, 5, 4}, __th_101)
	__th_103 := alCons([]any{alSym("stur-w"), 6, 31, 9}, __th_102)
	__th_104 := alCons([]any{alSym("lbl"), ".Lr5a_p4_go"}, __th_103)
	__th_105 := alCons([]any{alSym("cbnz"), 0, ".Lr5a_p4_m1"}, __th_104)
	__th_106 := alCons([]any{alSym("ldr-w"), 4, 31, 0}, __th_105)
	__th_107 := alCons([]any{alSym("ldur-w"), 5, 31, 5}, __th_106)
	__th_108 := alCons([]any{alSym("orr-r-lsl"), 4, 4, 5, 32}, __th_107)
	__th_109 := alCons(xaR4aR2(2657550336, 0, 4), __th_108)
	__th_110 := alCons(xaR4aR2(774912000, 0, 0), __th_109)
	__th_111 := alCons([]any{alSym("v-umov-h"), 4, 0, 0}, __th_110)
	__th_112 := alCons([]any{alSym("add-i"), 4, 4, 4}, __th_111)
	__th_113 := alCons([]any{alSym("ubfm"), 4, 4, 3, 63}, __th_112)
	__th_114 := alCons([]any{alSym("orr-r-lsl"), 4, 4, 4, 8}, __th_113)
	__th_115 := alCons([]any{alSym("orr-r-lsl"), 4, 4, 4, 16}, __th_114)
	__th_116 := xaR5aSt4x4(true, __th_115)
	__th_117 := alCons([]any{alSym("b"), ".Lr5a_p4_dn"}, __th_116)
	__th_118 := alCons([]any{alSym("lbl"), ".Lr5a_p4_m1"}, __th_117)
	__th_119 := alCons([]any{alSym("cmp-i"), 0, 1}, __th_118)
	__th_120 := alCons([]any{alSym("bcond"), "ne", ".Lr5a_p4_m2"}, __th_119)
	__th_121 := alCons([]any{alSym("ldr-w"), 4, 31, 0}, __th_120)
	__th_122 := alCons(xaR4aR2(1522534400, 4, 4), __th_121)
	__th_123 := alCons([]any{alSym("ldur-w"), 5, 31, 5}, __th_122)
	__th_124 := alCons([]any{alSym("ldr-b"), 6, 31, 4}, __th_123)
	__th_125 := xaR5aVp8Tm4(__th_124)
	return alCons([]any{alSym("b"), ".Lr5a_p4_dn"}, __th_125)
}

// Emit exact RFC 6386 4x4 VP8 intra predictor `.Lr5a_p4` part B: 100% BRANCHLESS ARMv8.0 NEON urhadd + tbl for ALL 8 modes 2..9!
// Uses only caller-saved v0..v5; replaces 130 lines of scalar GPR loops with 11 NEON ops + 128B inline tbl mask table!
// local
func xaR5aVp8Pred4x4B(acc any) any {
	__th_1 := acc
	__th_2 := alCons([]any{alSym("lbl"), ".Lr5a_p4_m2"}, __th_1)
	__th_3 := alCons([]any{alSym("ldr-x"), 6, 31, 0}, __th_2)
	__th_4 := alCons([]any{alSym("ldr-x"), 7, 31, 8}, __th_3)
	__th_5 := alCons([]any{alSym("ldr-b"), 8, 31, 12}, __th_4)
	__th_6 := alCons([]any{alSym("ubfm"), 10, 6, 0, 7}, __th_5)
	__th_7 := alCons([]any{alSym("orr-r-lsl"), 10, 10, 6, 8}, __th_6)
	__th_8 := alCons([]any{alSym("ubfm"), 11, 6, 56, 63}, __th_7)
	__th_9 := alCons([]any{alSym("orr-r-lsl"), 11, 11, 7, 8}, __th_8)
	__th_10 := alCons([]any{alSym("ubfm"), 11, 11, 0, 47}, __th_9)
	__th_11 := alCons([]any{alSym("orr-r-lsl"), 11, 11, 8, 48}, __th_10)
	__th_12 := alCons([]any{alSym("raw-u32"), 2657550656}, __th_11)
	__th_13 := alCons([]any{alSym("raw-u32"), 1310203232}, __th_12)
	__th_14 := alCons([]any{alSym("raw-u32"), 1845495809}, __th_13)
	__th_15 := alCons([]any{alSym("raw-u32"), 1845497858}, __th_14)
	__th_16 := alCons([]any{alSym("raw-u32"), 1847661572}, __th_15)
	__th_17 := alCons([]any{alSym("raw-u32"), 1847729155}, __th_16)
	__th_18 := alCons([]any{alSym("raw-u32"), 1325458469}, __th_17)
	__th_19 := alCons([]any{alSym("raw-u32"), 1311054947}, __th_18)
	__th_20 := alCons([]any{alSym("raw-u32"), 1847727106}, __th_19)
	__th_21 := alCons([]any{alSym("raw-u32"), 1847821378}, __th_20)
	__th_22 := alCons([]any{alSym("raw-u32"), 1847661637}, __th_21)
	__th_23 := alCons([]any{alSym("movz"), 4, 9, 0}, __th_22)
	__th_24 := alCons([]any{alSym("cmp-i"), 0, 9}, __th_23)
	__th_25 := alCons([]any{alSym("csel"), 0, 4, 0, "hi"}, __th_24)
	__th_26 := alCons([]any{alSym("raw-u32"), 268436038}, __th_25)
	__th_27 := alCons([]any{alSym("sub-i"), 4, 0, 2}, __th_26)
	__th_28 := alCons([]any{alSym("add-r-lsl"), 6, 6, 4, 4}, __th_27)
	__th_29 := alCons([]any{alSym("ldr-q"), 3, 6, 0}, __th_28)
	__th_30 := alCons([]any{alSym("raw-u32"), 1308827776}, __th_29)
	__th_31 := alCons([]any{alSym("raw-u32"), 1309162502}, __th_30)
	__th_32 := alCons([]any{alSym("raw-u32"), 1310211079}, __th_31)
	__th_33 := xaR5aSt4x4(nil, __th_32)
	__th_34 := alCons([]any{alSym("lbl"), ".Lr5a_p4_dn"}, __th_33)
	__th_35 := alCons([]any{alSym("add-i"), 31, 31, 32}, __th_34)
	__th_36 := alCons([]any{alSym("ret")}, __th_35)
	__th_37 := alCons([]any{alSym("raw-u32"), 404166165}, __th_36)
	__th_38 := alCons([]any{alSym("raw-u32"), 404166165}, __th_37)
	__th_39 := alCons([]any{alSym("raw-u32"), 404166165}, __th_38)
	__th_40 := alCons([]any{alSym("raw-u32"), 404166165}, __th_39)
	__th_41 := alCons([]any{alSym("raw-u32"), 320017171}, __th_40)
	__th_42 := alCons([]any{alSym("raw-u32"), 303174162}, __th_41)
	__th_43 := alCons([]any{alSym("raw-u32"), 286331153}, __th_42)
	__th_44 := alCons([]any{alSym("raw-u32"), 269488144}, __th_43)
	__th_45 := alCons([]any{alSym("raw-u32"), 387323156}, __th_44)
	__th_46 := alCons([]any{alSym("raw-u32"), 370480147}, __th_45)
	__th_47 := alCons([]any{alSym("raw-u32"), 353637138}, __th_46)
	__th_48 := alCons([]any{alSym("raw-u32"), 336794129}, __th_47)
	__th_49 := alCons([]any{alSym("raw-u32"), 134678021}, __th_48)
	__th_50 := alCons([]any{alSym("raw-u32"), 387323156}, __th_49)
	__th_51 := alCons([]any{alSym("raw-u32"), 117835027}, __th_50)
	__th_52 := alCons([]any{alSym("raw-u32"), 370480146}, __th_51)
	__th_53 := alCons([]any{alSym("raw-u32"), 421009174}, __th_52)
	__th_54 := alCons([]any{alSym("raw-u32"), 437852183}, __th_53)
	__th_55 := alCons([]any{alSym("raw-u32"), 454695192}, __th_54)
	__th_56 := alCons([]any{alSym("raw-u32"), 471538201}, __th_55)
	__th_57 := alCons([]any{alSym("raw-u32"), 151521030}, __th_56)
	__th_58 := alCons([]any{alSym("raw-u32"), 421009174}, __th_57)
	__th_59 := alCons([]any{alSym("raw-u32"), 436799495}, __th_58)
	__th_60 := alCons([]any{alSym("raw-u32"), 454629399}, __th_59)
	__th_61 := alCons([]any{alSym("raw-u32"), 370480132}, __th_60)
	__th_62 := alCons([]any{alSym("raw-u32"), 335811331}, __th_61)
	__th_63 := alCons([]any{alSym("raw-u32"), 318968322}, __th_62)
	__th_64 := alCons([]any{alSym("raw-u32"), 302125313}, __th_63)
	__th_65 := alCons([]any{alSym("raw-u32"), 285348355}, __th_64)
	__th_66 := alCons([]any{alSym("raw-u32"), 268505346}, __th_65)
	__th_67 := alCons([]any{alSym("raw-u32"), 4097}, __th_66)
	return alCons([]any{alSym("raw-u32"), 0}, __th_67)
}

// Emit zero-stack, zero-loop exact 32-bit NEON 4x4 WHT on [sp+160..191] -> y2_dc [sp+160..191] + nz check!
// local
func xaR5aVp8Wht(acc any) any {
	__th_1 := acc
	__th_2 := alCons([]any{alSym("ldr-q"), 0, 31, 160}, __th_1)
	__th_3 := alCons([]any{alSym("ldr-q"), 2, 31, 176}, __th_2)
	__th_4 := alCons(xaR4aR2(1326490624, 1, 0), __th_3)
	__th_5 := alCons(xaR4aR2(252748800, 0, 0), __th_4)
	__th_6 := alCons(xaR4aR2(1326490624, 3, 2), __th_5)
	__th_7 := alCons(xaR4aR2(252748800, 2, 2), __th_6)
	__th_8 := alCons([]any{alSym("v-add"), alSym("s4"), 4, 0, 3}, __th_7)
	__th_9 := alCons([]any{alSym("v-sub"), alSym("s4"), 5, 0, 3}, __th_8)
	__th_10 := alCons([]any{alSym("v-add"), alSym("s4"), 6, 1, 2}, __th_9)
	__th_11 := alCons([]any{alSym("v-sub"), alSym("s4"), 7, 1, 2}, __th_10)
	__th_12 := alCons([]any{alSym("v-add"), alSym("s4"), 0, 4, 6}, __th_11)
	__th_13 := alCons([]any{alSym("v-add"), alSym("s4"), 1, 5, 7}, __th_12)
	__th_14 := alCons([]any{alSym("v-sub"), alSym("s4"), 2, 4, 6}, __th_13)
	__th_15 := alCons([]any{alSym("v-sub"), alSym("s4"), 3, 5, 7}, __th_14)
	__th_16 := xaR5aVp8Trn4(__th_15)
	__th_17 := alCons([]any{alSym("movz"), 6, 3, 0}, __th_16)
	__th_18 := alCons([]any{alSym("v-dup-gpr"), alSym("s4"), 4, 6}, __th_17)
	__th_19 := alCons([]any{alSym("v-add"), alSym("s4"), 0, 0, 4}, __th_18)
	__th_20 := alCons([]any{alSym("v-add"), alSym("s4"), 4, 0, 3}, __th_19)
	__th_21 := alCons([]any{alSym("v-sub"), alSym("s4"), 5, 0, 3}, __th_20)
	__th_22 := alCons([]any{alSym("v-add"), alSym("s4"), 6, 1, 2}, __th_21)
	__th_23 := alCons([]any{alSym("v-sub"), alSym("s4"), 7, 1, 2}, __th_22)
	__th_24 := alCons([]any{alSym("v-add"), alSym("s4"), 0, 4, 6}, __th_23)
	__th_25 := alCons([]any{alSym("v-sshr"), alSym("s4"), 0, 0, 3}, __th_24)
	__th_26 := alCons([]any{alSym("v-add"), alSym("s4"), 1, 5, 7}, __th_25)
	__th_27 := alCons([]any{alSym("v-sshr"), alSym("s4"), 1, 1, 3}, __th_26)
	__th_28 := alCons([]any{alSym("v-sub"), alSym("s4"), 2, 4, 6}, __th_27)
	__th_29 := alCons([]any{alSym("v-sshr"), alSym("s4"), 2, 2, 3}, __th_28)
	__th_30 := alCons([]any{alSym("v-sub"), alSym("s4"), 3, 5, 7}, __th_29)
	__th_31 := alCons([]any{alSym("v-sshr"), alSym("s4"), 3, 3, 3}, __th_30)
	__th_32 := xaR5aVp8Trn4(__th_31)
	__th_33 := alCons(xaR4aR2(241248256, 0, 0), __th_32)
	__th_34 := alCons(xaR4aR2(1314990080, 0, 1), __th_33)
	__th_35 := alCons(xaR4aR2(241248256, 2, 2), __th_34)
	__th_36 := alCons(xaR4aR2(1314990080, 2, 3), __th_35)
	__th_37 := alCons([]any{alSym("str-q"), 0, 31, 160}, __th_36)
	__th_38 := alCons([]any{alSym("str-q"), 2, 31, 176}, __th_37)
	__th_39 := alCons([]any{alSym("v-orr"), alSym("b16"), 0, 0, 2}, __th_38)
	__th_40 := alCons([]any{alSym("v-umov-d"), 0, 0, 0}, __th_39)
	__th_41 := alCons([]any{alSym("v-umov-d"), 1, 0, 1}, __th_40)
	__th_42 := alCons([]any{alSym("orr-r"), 0, 0, 1}, __th_41)
	__th_43 := alCons([]any{alSym("cbz"), 0, ".Lr5a_vf_ystart"}, __th_42)
	__th_44 := alCons([]any{alSym("movz"), 2, 2, 0}, __th_43)
	return alCons([]any{alSym("orr-r"), 17, 17, 2}, __th_44)
}

// Emit per-MB recon phase `.Lr5a_vf_recon` for Lr5a_vp8_res (Y I16x16 or I4x4 + U + V pred & 4x4 IDCT!).
// Register-promoted across .Lr5a_psq/.Lr5a_p4/.Lr5a_vi_sub (all preserve x12..x17 & v24..v26!): x12=y_st, x13=y_ptr, x14=has_nz, x16=eobs, x17=coeffs!
// local
func xaR5aVp8Recon(acc any) any {
	__th_1 := acc
	__th_2 := alCons([]any{alSym("lbl"), ".Lr5a_vf_recon"}, __th_1)
	__th_3 := alCons([]any{alSym("ldr-x"), 12, 31, 48}, __th_2)
	__th_4 := alCons([]any{alSym("ldr-x"), 13, 31, 64}, __th_3)
	__th_5 := alCons([]any{alSym("ldr-x"), 14, 31, 104}, __th_4)
	__th_6 := alCons([]any{alSym("add-i"), 16, 31, 192}, __th_5)
	__th_7 := alCons([]any{alSym("add-i"), 17, 31, 256}, __th_6)
	__th_8 := alCons([]any{alSym("movz"), 4, 20091, 0}, __th_7)
	__th_9 := alCons([]any{alSym("v-dup-gpr"), alSym("s4"), 24, 4}, __th_8)
	__th_10 := alCons([]any{alSym("movz"), 5, 35468, 0}, __th_9)
	__th_11 := alCons([]any{alSym("v-dup-gpr"), alSym("s4"), 25, 5}, __th_10)
	__th_12 := alCons([]any{alSym("movz"), 6, 4, 0}, __th_11)
	__th_13 := alCons([]any{alSym("v-dup-gpr"), alSym("s4"), 26, 6}, __th_12)
	__th_14 := alCons([]any{alSym("ldr-x"), 0, 31, 96}, __th_13)
	__th_15 := alCons([]any{alSym("cbnz"), 0, ".Lr5a_vf_rif"}, __th_14)
	__th_16 := alCons([]any{alSym("ldr-b"), 0, 21, 4}, __th_15)
	__th_17 := alCons([]any{alSym("mov-rr"), 1, 13}, __th_16)
	__th_18 := alCons([]any{alSym("mov-rr"), 2, 12}, __th_17)
	__th_19 := alCons([]any{alSym("movz"), 3, 16, 0}, __th_18)
	__th_20 := alCons([]any{alSym("ldr-x"), 4, 31, 32}, __th_19)
	__th_21 := alCons([]any{alSym("ldr-x"), 5, 31, 56}, __th_20)
	__th_22 := alCons([]any{alSym("cmp-i"), 5, 0}, __th_21)
	__th_23 := alCons([]any{alSym("cset"), 5, "ne"}, __th_22)
	__th_24 := alCons([]any{alSym("bl"), ".Lr5a_psq"}, __th_23)
	__th_25 := alCons([]any{alSym("ubfm"), 0, 14, 1, 1}, __th_24)
	__th_26 := alCons([]any{alSym("cbz"), 0, ".Lr5a_vf_ruv"}, __th_25)
	__th_27 := alCons([]any{alSym("add-i"), 15, 31, 160}, __th_26)
	__th_28 := alCons([]any{alSym("movz"), 27, 0, 0}, __th_27)
	__th_29 := alCons([]any{alSym("lbl"), ".Lr5a_vf_ryl"}, __th_28)
	__th_30 := alCons([]any{alSym("ldr-rb"), 3, 16, 27, 0}, __th_29)
	__th_31 := alCons([]any{alSym("add-r-lsl"), 0, 17, 27, 5}, __th_30)
	__th_32 := alCons([]any{alSym("ubfm"), 6, 14, 0, 0}, __th_31)
	__th_33 := alCons([]any{alSym("cbz"), 6, ".Lr5a_vf_ryny"}, __th_32)
	__th_34 := alCons([]any{alSym("add-r-lsl"), 7, 15, 27, 1}, __th_33)
	__th_35 := alCons([]any{alSym("ldr-h"), 8, 7, 0}, __th_34)
	__th_36 := alCons([]any{alSym("str-h"), 8, 0, 0}, __th_35)
	__th_37 := alCons([]any{alSym("cmp-i"), 3, 1}, __th_36)
	__th_38 := alCons([]any{alSym("bcond"), "gt", ".Lr5a_vf_rygo"}, __th_37)
	__th_39 := alCons([]any{alSym("cbz"), 8, ".Lr5a_vf_ryn"}, __th_38)
	__th_40 := alCons([]any{alSym("b"), ".Lr5a_vf_rygo"}, __th_39)
	__th_41 := alCons([]any{alSym("lbl"), ".Lr5a_vf_ryny"}, __th_40)
	__th_42 := alCons([]any{alSym("cmp-i"), 3, 1}, __th_41)
	__th_43 := alCons([]any{alSym("bcond"), "le", ".Lr5a_vf_ryn"}, __th_42)
	__th_44 := alCons([]any{alSym("str-h"), 31, 0, 0}, __th_43)
	__th_45 := alCons([]any{alSym("lbl"), ".Lr5a_vf_rygo"}, __th_44)
	__th_46 := alCons([]any{alSym("mov-rr"), 2, 12}, __th_45)
	__th_47 := alCons([]any{alSym("ubfm"), 6, 27, 2, 3}, __th_46)
	__th_48 := alCons([]any{alSym("ubfm"), 7, 27, 0, 1}, __th_47)
	__th_49 := alCons([]any{alSym("mul"), 6, 6, 12}, __th_48)
	__th_50 := alCons([]any{alSym("add-r-lsl"), 1, 13, 6, 2}, __th_49)
	__th_51 := alCons([]any{alSym("add-r-lsl"), 1, 1, 7, 2}, __th_50)
	__th_52 := alCons([]any{alSym("bl"), ".Lr5a_vi_sub"}, __th_51)
	__th_53 := alCons([]any{alSym("lbl"), ".Lr5a_vf_ryn"}, __th_52)
	__th_54 := alCons([]any{alSym("add-i"), 27, 27, 1}, __th_53)
	__th_55 := alCons([]any{alSym("cmp-i"), 27, 16}, __th_54)
	__th_56 := alCons([]any{alSym("bcond"), "lo", ".Lr5a_vf_ryl"}, __th_55)
	__th_57 := alCons([]any{alSym("b"), ".Lr5a_vf_ruv"}, __th_56)
	__th_58 := alCons([]any{alSym("lbl"), ".Lr5a_vf_rif"}, __th_57)
	__th_59 := alCons([]any{alSym("ldr-x"), 15, 31, 32}, __th_58)
	__th_60 := alCons([]any{alSym("ubfm"), 8, 15, 61, 60}, __th_59)
	__th_61 := alCons([]any{alSym("orr-r"), 15, 15, 8}, __th_60)
	__th_62 := alCons([]any{alSym("ldr-x"), 8, 31, 56}, __th_61)
	__th_63 := alCons([]any{alSym("cbz"), 8, ".Lr5a_vf_rfl"}, __th_62)
	__th_64 := alCons([]any{alSym("movz"), 9, 2, 0}, __th_63)
	__th_65 := alCons([]any{alSym("orr-r"), 15, 15, 9}, __th_64)
	__th_66 := alCons([]any{alSym("lbl"), ".Lr5a_vf_rfl"}, __th_65)
	__th_67 := alCons([]any{alSym("add-i"), 8, 8, 1}, __th_66)
	__th_68 := alCons([]any{alSym("ldr-x"), 9, 31, 40}, __th_67)
	__th_69 := alCons([]any{alSym("cmp-r"), 8, 9}, __th_68)
	__th_70 := alCons([]any{alSym("bcond"), "hs", ".Lr5a_vf_rfr"}, __th_69)
	__th_71 := alCons([]any{alSym("movz"), 9, 16, 0}, __th_70)
	__th_72 := alCons([]any{alSym("orr-r"), 15, 15, 9}, __th_71)
	__th_73 := alCons([]any{alSym("lbl"), ".Lr5a_vf_rfr"}, __th_72)
	__th_74 := alCons([]any{alSym("movz"), 27, 0, 0}, __th_73)
	__th_75 := alCons([]any{alSym("lbl"), ".Lr5a_vf_ril"}, __th_74)
	__th_76 := alCons([]any{alSym("ubfm"), 6, 27, 2, 3}, __th_75)
	__th_77 := alCons([]any{alSym("ubfm"), 7, 27, 0, 1}, __th_76)
	__th_78 := alCons([]any{alSym("orr-r-lsl"), 3, 15, 6, 5}, __th_77)
	__th_79 := alCons([]any{alSym("cbz"), 6, ".Lr5a_vf_rsy"}, __th_78)
	__th_80 := alCons([]any{alSym("movz"), 9, 1, 0}, __th_79)
	__th_81 := alCons([]any{alSym("orr-r"), 3, 3, 9}, __th_80)
	__th_82 := alCons([]any{alSym("lbl"), ".Lr5a_vf_rsy"}, __th_81)
	__th_83 := alCons([]any{alSym("cbz"), 7, ".Lr5a_vf_rsx"}, __th_82)
	__th_84 := alCons([]any{alSym("movz"), 9, 2, 0}, __th_83)
	__th_85 := alCons([]any{alSym("orr-r"), 3, 3, 9}, __th_84)
	__th_86 := alCons([]any{alSym("lbl"), ".Lr5a_vf_rsx"}, __th_85)
	__th_87 := alCons([]any{alSym("cmp-i"), 7, 3}, __th_86)
	__th_88 := alCons([]any{alSym("bcond"), "hs", ".Lr5a_vf_rst"}, __th_87)
	__th_89 := alCons([]any{alSym("movz"), 9, 4, 0}, __th_88)
	__th_90 := alCons([]any{alSym("orr-r"), 3, 3, 9}, __th_89)
	__th_91 := alCons([]any{alSym("lbl"), ".Lr5a_vf_rst"}, __th_90)
	__th_92 := alCons([]any{alSym("add-i"), 8, 21, 4}, __th_91)
	__th_93 := alCons([]any{alSym("ldr-rb"), 0, 8, 27, 0}, __th_92)
	__th_94 := alCons([]any{alSym("mov-rr"), 2, 12}, __th_93)
	__th_95 := alCons([]any{alSym("mul"), 8, 6, 12}, __th_94)
	__th_96 := alCons([]any{alSym("add-r-lsl"), 1, 13, 8, 2}, __th_95)
	__th_97 := alCons([]any{alSym("add-r-lsl"), 1, 1, 7, 2}, __th_96)
	__th_98 := alCons([]any{alSym("str-x"), 1, 31, 120}, __th_97)
	__th_99 := alCons([]any{alSym("bl"), ".Lr5a_p4"}, __th_98)
	__th_100 := alCons([]any{alSym("ubfm"), 8, 14, 1, 1}, __th_99)
	__th_101 := alCons([]any{alSym("cbz"), 8, ".Lr5a_vf_rin"}, __th_100)
	__th_102 := alCons([]any{alSym("ldr-rb"), 3, 16, 27, 0}, __th_101)
	__th_103 := alCons([]any{alSym("cbz"), 3, ".Lr5a_vf_rin"}, __th_102)
	__th_104 := alCons([]any{alSym("add-r-lsl"), 0, 17, 27, 5}, __th_103)
	__th_105 := alCons([]any{alSym("mov-rr"), 2, 12}, __th_104)
	__th_106 := alCons([]any{alSym("ldr-x"), 1, 31, 120}, __th_105)
	__th_107 := alCons([]any{alSym("bl"), ".Lr5a_vi_sub"}, __th_106)
	__th_108 := alCons([]any{alSym("lbl"), ".Lr5a_vf_rin"}, __th_107)
	__th_109 := alCons([]any{alSym("add-i"), 27, 27, 1}, __th_108)
	__th_110 := alCons([]any{alSym("cmp-i"), 27, 16}, __th_109)
	__th_111 := alCons([]any{alSym("bcond"), "lo", ".Lr5a_vf_ril"}, __th_110)
	__th_112 := alCons([]any{alSym("lbl"), ".Lr5a_vf_ruv"}, __th_111)
	__th_113 := alCons([]any{alSym("ubfm"), 12, 12, 1, 63}, __th_112)
	__th_114 := alCons([]any{alSym("ldr-x"), 13, 31, 72}, __th_113)
	__th_115 := alCons([]any{alSym("ldr-x"), 15, 31, 80}, __th_114)
	__th_116 := alCons([]any{alSym("ldr-b"), 0, 21, 3}, __th_115)
	__th_117 := alCons([]any{alSym("mov-rr"), 1, 13}, __th_116)
	__th_118 := alCons([]any{alSym("mov-rr"), 2, 12}, __th_117)
	__th_119 := alCons([]any{alSym("movz"), 3, 8, 0}, __th_118)
	__th_120 := alCons([]any{alSym("ldr-x"), 4, 31, 32}, __th_119)
	__th_121 := alCons([]any{alSym("ldr-x"), 5, 31, 56}, __th_120)
	__th_122 := alCons([]any{alSym("cmp-i"), 5, 0}, __th_121)
	__th_123 := alCons([]any{alSym("cset"), 5, "ne"}, __th_122)
	__th_124 := alCons([]any{alSym("bl"), ".Lr5a_psq"}, __th_123)
	__th_125 := alCons([]any{alSym("ldr-b"), 0, 21, 3}, __th_124)
	__th_126 := alCons([]any{alSym("mov-rr"), 1, 15}, __th_125)
	__th_127 := alCons([]any{alSym("mov-rr"), 2, 12}, __th_126)
	__th_128 := alCons([]any{alSym("movz"), 3, 8, 0}, __th_127)
	__th_129 := alCons([]any{alSym("ldr-x"), 4, 31, 32}, __th_128)
	__th_130 := alCons([]any{alSym("ldr-x"), 5, 31, 56}, __th_129)
	__th_131 := alCons([]any{alSym("cmp-i"), 5, 0}, __th_130)
	__th_132 := alCons([]any{alSym("cset"), 5, "ne"}, __th_131)
	__th_133 := alCons([]any{alSym("bl"), ".Lr5a_psq"}, __th_132)
	__th_134 := alCons([]any{alSym("ubfm"), 0, 14, 1, 1}, __th_133)
	__th_135 := alCons([]any{alSym("cbz"), 0, ".Lr5a_vf_mbdn"}, __th_134)
	__th_136 := alCons([]any{alSym("movz"), 27, 16, 0}, __th_135)
	__th_137 := alCons([]any{alSym("lbl"), ".Lr5a_vf_ruvl"}, __th_136)
	__th_138 := alCons([]any{alSym("ldr-rb"), 3, 16, 27, 0}, __th_137)
	__th_139 := alCons([]any{alSym("cbz"), 3, ".Lr5a_vf_ruvn"}, __th_138)
	__th_140 := alCons([]any{alSym("add-r-lsl"), 0, 17, 27, 5}, __th_139)
	__th_141 := alCons([]any{alSym("mov-rr"), 2, 12}, __th_140)
	__th_142 := alCons([]any{alSym("cmp-i"), 27, 20}, __th_141)
	__th_143 := alCons([]any{alSym("csel"), 1, 13, 15, "lo"}, __th_142)
	__th_144 := alCons([]any{alSym("ubfm"), 6, 27, 1, 1}, __th_143)
	__th_145 := alCons([]any{alSym("ubfm"), 7, 27, 0, 0}, __th_144)
	__th_146 := alCons([]any{alSym("mul"), 6, 6, 12}, __th_145)
	__th_147 := alCons([]any{alSym("add-r-lsl"), 1, 1, 6, 2}, __th_146)
	__th_148 := alCons([]any{alSym("add-r-lsl"), 1, 1, 7, 2}, __th_147)
	__th_149 := alCons([]any{alSym("bl"), ".Lr5a_vi_sub"}, __th_148)
	__th_150 := alCons([]any{alSym("lbl"), ".Lr5a_vf_ruvn"}, __th_149)
	__th_151 := alCons([]any{alSym("add-i"), 27, 27, 1}, __th_150)
	__th_152 := alCons([]any{alSym("cmp-i"), 27, 24}, __th_151)
	__th_153 := alCons([]any{alSym("bcond"), "lo", ".Lr5a_vf_ruvl"}, __th_152)
	return alCons([]any{alSym("b"), ".Lr5a_vf_mbdn"}, __th_153)
}

// Emit register-promoted Y2 + 24-block Y/U/V decode body for `.Lr5a_vp8_res` (x27=bidx, x3=cptr, x17=has_nz|(first_k<<2)).
// local
func xaR5aVp8MbBody(acc any) any {
	__th_1 := acc
	__th_2 := alCons([]any{alSym("lbl"), ".Lr5a_vf_emp"}, __th_1)
	__th_3 := alCons([]any{alSym("cmp-i"), 27, 24}, __th_2)
	__th_4 := alCons([]any{alSym("bcond"), "eq", ".Lr5a_vf_y2e"}, __th_3)
	__th_5 := alCons([]any{alSym("add-i"), 6, 31, 192}, __th_4)
	__th_6 := alCons([]any{alSym("str-rb"), 8, 6, 27, 0}, __th_5)
	__th_7 := alCons([]any{alSym("add-i"), 7, 31, 216}, __th_6)
	__th_8 := alCons([]any{alSym("str-rb"), 31, 7, 12, 0}, __th_7)
	__th_9 := alCons([]any{alSym("add-i"), 7, 31, 232}, __th_8)
	__th_10 := alCons([]any{alSym("str-rb"), 31, 7, 13, 0}, __th_9)
	__th_11 := alCons([]any{alSym("add-i"), 27, 27, 1}, __th_10)
	__th_12 := alCons([]any{alSym("add-i"), 3, 3, 32}, __th_11)
	__th_13 := alCons([]any{alSym("b"), ".Lr5a_vf_blp"}, __th_12)
	__th_14 := alCons([]any{alSym("lbl"), ".Lr5a_vf_y2e"}, __th_13)
	__th_15 := alCons([]any{alSym("str-b"), 31, 31, 224}, __th_14)
	__th_16 := alCons([]any{alSym("str-b"), 31, 31, 240}, __th_15)
	__th_17 := alCons([]any{alSym("b"), ".Lr5a_vf_ystart"}, __th_16)
	__th_18 := alCons([]any{alSym("lbl"), ".Lr5a_vf_bret"}, __th_17)
	__th_19 := alCons([]any{alSym("cmp-i"), 27, 24}, __th_18)
	__th_20 := alCons([]any{alSym("bcond"), "ne", ".Lr5a_vf_fyuv"}, __th_19)
	__th_21 := alCons([]any{alSym("movz"), 6, 11, 0}, __th_20)
	__th_22 := alCons([]any{alSym("str-b"), 6, 31, 224}, __th_21)
	__th_23 := alCons([]any{alSym("str-b"), 6, 31, 240}, __th_22)
	__th_24 := alCons([]any{alSym("movz"), 17, 1, 0}, __th_23)
	__th_25 := xaR5aVp8Wht(__th_24)
	__th_26 := alCons([]any{alSym("lbl"), ".Lr5a_vf_ystart"}, __th_25)
	__th_27 := alCons([]any{alSym("ldr-x"), 6, 31, 88}, __th_26)
	__th_28 := alCons([]any{alSym("ldr-x"), 7, 31, 96}, __th_27)
	__th_29 := alCons([]any{alSym("mov-rr"), 10, 20}, __th_28)
	__th_30 := alCons([]any{alSym("cbnz"), 7, ".Lr5a_vf_ysi4"}, __th_29)
	__th_31 := alCons([]any{alSym("add-i"), 17, 17, 4}, __th_30)
	__th_32 := alCons([]any{alSym("b"), ".Lr5a_vf_ysa"}, __th_31)
	__th_33 := alCons([]any{alSym("lbl"), ".Lr5a_vf_ysi4"}, __th_32)
	__th_34 := alCons([]any{alSym("add-i"), 10, 20, 792}, __th_33)
	__th_35 := alCons([]any{alSym("lbl"), ".Lr5a_vf_ysa"}, __th_34)
	__th_36 := alCons([]any{alSym("ldr-h"), 4, 6, 0}, __th_35)
	__th_37 := alCons([]any{alSym("ldr-h"), 5, 6, 2}, __th_36)
	__th_38 := alCons([]any{alSym("movz"), 27, 0, 0}, __th_37)
	__th_39 := alCons([]any{alSym("add-i"), 3, 31, 256}, __th_38)
	__th_40 := alCons([]any{alSym("lbl"), ".Lr5a_vf_blp"}, __th_39)
	__th_41 := alCons([]any{alSym("cmp-i"), 27, 24}, __th_40)
	__th_42 := alCons([]any{alSym("bcond"), "hs", ".Lr5a_vf_rdone"}, __th_41)
	__th_43 := alCons([]any{alSym("cmp-i"), 27, 16}, __th_42)
	__th_44 := alCons([]any{alSym("bcond"), "ne", ".Lr5a_vf_bctx"}, __th_43)
	__th_45 := alCons([]any{alSym("ldr-x"), 6, 31, 88}, __th_44)
	__th_46 := alCons([]any{alSym("ubfm"), 17, 17, 0, 1}, __th_45)
	__th_47 := alCons([]any{alSym("add-i"), 10, 20, 528}, __th_46)
	__th_48 := alCons([]any{alSym("ldr-h"), 4, 6, 8}, __th_47)
	__th_49 := alCons([]any{alSym("ldr-h"), 5, 6, 10}, __th_48)
	__th_50 := alCons([]any{alSym("lbl"), ".Lr5a_vf_bctx"}, __th_49)
	__th_51 := alCons([]any{alSym("add-i"), 6, 15, 16}, __th_50)
	__th_52 := alCons([]any{alSym("ldr-rb"), 6, 6, 27, 0}, __th_51)
	__th_53 := alCons([]any{alSym("ubfm"), 12, 6, 0, 3}, __th_52)
	__th_54 := alCons([]any{alSym("add-i"), 7, 31, 216}, __th_53)
	__th_55 := alCons([]any{alSym("ldr-rb"), 9, 7, 12, 0}, __th_54)
	__th_56 := alCons([]any{alSym("ubfm"), 13, 6, 4, 7}, __th_55)
	__th_57 := alCons([]any{alSym("add-i"), 7, 31, 232}, __th_56)
	__th_58 := alCons([]any{alSym("ldr-rb"), 7, 7, 13, 0}, __th_57)
	__th_59 := alCons([]any{alSym("add-r"), 9, 9, 7}, __th_58)
	__th_60 := alCons([]any{alSym("ubfm"), 8, 17, 2, 2}, __th_59)
	__th_61 := alCons([]any{alSym("b"), ".Lr5a_vf_dec"}, __th_60)
	__th_62 := alCons([]any{alSym("lbl"), ".Lr5a_vf_rdone"}, __th_61)
	__th_63 := alCons([]any{alSym("ubfm"), 17, 17, 0, 1}, __th_62)
	__th_64 := alCons([]any{alSym("str-x"), 17, 31, 104}, __th_63)
	__th_65 := alCons([]any{alSym("b"), ".Lr5a_vf_recon"}, __th_64)
	__th_66 := alCons([]any{alSym("lbl"), ".Lr5a_vf_fyuv"}, __th_65)
	__th_67 := alCons([]any{alSym("add-i"), 6, 31, 192}, __th_66)
	__th_68 := alCons([]any{alSym("str-rb"), 8, 6, 27, 0}, __th_67)
	__th_69 := alCons([]any{alSym("ubfm"), 7, 17, 2, 2}, __th_68)
	__th_70 := alCons([]any{alSym("movz"), 11, 0, 0}, __th_69)
	__th_71 := alCons([]any{alSym("cmp-r"), 8, 7}, __th_70)
	__th_72 := alCons([]any{alSym("bcond"), "le", ".Lr5a_vf_fn0"}, __th_71)
	__th_73 := alCons([]any{alSym("movz"), 11, 11, 0}, __th_72)
	__th_74 := alCons([]any{alSym("cmp-i"), 8, 1}, __th_73)
	__th_75 := alCons([]any{alSym("bcond"), "gt", ".Lr5a_vf_fshz"}, __th_74)
	__th_76 := alCons([]any{alSym("ldr-h"), 6, 3, 0}, __th_75)
	__th_77 := alCons([]any{alSym("cbz"), 6, ".Lr5a_vf_fn0"}, __th_76)
	__th_78 := alCons([]any{alSym("lbl"), ".Lr5a_vf_fshz"}, __th_77)
	__th_79 := alCons([]any{alSym("movz"), 6, 2, 0}, __th_78)
	__th_80 := alCons([]any{alSym("orr-r"), 17, 17, 6}, __th_79)
	__th_81 := alCons([]any{alSym("lbl"), ".Lr5a_vf_fn0"}, __th_80)
	__th_82 := alCons([]any{alSym("add-i"), 6, 15, 16}, __th_81)
	__th_83 := alCons([]any{alSym("ldr-rb"), 6, 6, 27, 0}, __th_82)
	__th_84 := alCons([]any{alSym("ubfm"), 1, 6, 0, 3}, __th_83)
	__th_85 := alCons([]any{alSym("add-i"), 7, 31, 216}, __th_84)
	__th_86 := alCons([]any{alSym("str-rb"), 11, 7, 1, 0}, __th_85)
	__th_87 := alCons([]any{alSym("ubfm"), 1, 6, 4, 7}, __th_86)
	__th_88 := alCons([]any{alSym("add-i"), 7, 31, 232}, __th_87)
	__th_89 := alCons([]any{alSym("str-rb"), 11, 7, 1, 0}, __th_88)
	__th_90 := alCons([]any{alSym("add-i"), 27, 27, 1}, __th_89)
	__th_91 := alCons([]any{alSym("add-i"), 3, 3, 32}, __th_90)
	return alCons([]any{alSym("b"), ".Lr5a_vf_blp"}, __th_91)
}

// Emit AArch64 fused whole-row VP8 decoder `.Lr5a_vp8_res` (`rt_r5_vp8_lpf_hw` bits16..19 == 1, flt=20 mode=0).
// Enables Alien's 3-slot L1/L2-hot streaming VP8 pipeline natively on Android ARM64 & Apple Silicon!
func xaR5aVp8ResOnto(acc any) any {
	__th_1 := acc
	__th_2 := alCons([]any{alSym("lbl"), ".Lr5a_vp8_res"}, __th_1)
	__th_3 := alCons([]any{alSym("sub-i"), 31, 31, 1216}, __th_2)
	__th_4 := xaR5aLpf16SpRegs(alSym("str-x"), 19, 27, 1136, __th_3)
	__th_5 := alCons([]any{alSym("str-x"), 30, 31, 1208}, __th_4)
	__th_6 := alCons([]any{alSym("mov-rr"), 19, 1}, __th_5)
	__th_7 := alCons([]any{alSym("mov-rr"), 20, 3}, __th_6)
	__th_8 := alCons([]any{alSym("str-x"), 2, 31, 0}, __th_7)
	__th_9 := alCons([]any{alSym("str-x"), 1, 31, 8}, __th_8)
	__th_10 := alCons([]any{alSym("ubfm"), 6, 0, 20, 20}, __th_9)
	__th_11 := alCons([]any{alSym("str-x"), 6, 31, 32}, __th_10)
	__th_12 := alCons([]any{alSym("ubfm"), 7, 0, 21, 31}, __th_11)
	__th_13 := alCons([]any{alSym("str-x"), 7, 31, 40}, __th_12)
	__th_14 := alCons([]any{alSym("ubfm"), 0, 0, 32, 63}, __th_13)
	__th_15 := alCons([]any{alSym("add-r"), 22, 2, 0}, __th_14)
	__th_16 := alCons([]any{alSym("sub-i"), 22, 22, 4}, __th_15)
	__th_17 := alCons([]any{alSym("ubfm"), 8, 7, 60, 59}, __th_16)
	__th_18 := alCons([]any{alSym("str-x"), 8, 31, 48}, __th_17)
	__th_19 := alCons([]any{alSym("add-r-lsl"), 9, 8, 8, 3}, __th_18)
	__th_20 := alCons([]any{alSym("ubfm"), 9, 9, 61, 60}, __th_19)
	__th_21 := alCons([]any{alSym("add-r"), 9, 19, 9}, __th_20)
	__th_22 := alCons([]any{alSym("str-x"), 9, 31, 16}, __th_21)
	__th_23 := alCons([]any{alSym("ubfm"), 10, 7, 63, 62}, __th_22)
	__th_24 := alCons([]any{alSym("add-i"), 10, 10, 103}, __th_23)
	__th_25 := alCons([]any{alSym("ubfm"), 10, 10, 3, 63}, __th_24)
	__th_26 := alCons([]any{alSym("ubfm"), 10, 10, 61, 60}, __th_25)
	__th_27 := alCons([]any{alSym("add-r"), 10, 9, 10}, __th_26)
	__th_28 := alCons([]any{alSym("str-x"), 10, 31, 24}, __th_27)
	__th_29 := alCons([]any{alSym("ldr-x"), 23, 9, 0}, __th_28)
	__th_30 := alCons([]any{alSym("add-r"), 23, 23, 2}, __th_29)
	__th_31 := alCons([]any{alSym("ldr-x"), 24, 9, 8}, __th_30)
	__th_32 := alCons([]any{alSym("ldr-x"), 25, 9, 16}, __th_31)
	__th_33 := alCons([]any{alSym("sub-i"), 25, 25, 1}, __th_32)
	__th_34 := alCons([]any{alSym("ldr-x"), 26, 9, 24}, __th_33)
	__th_35 := alCons([]any{alSym("movn"), 1, 6, 0}, __th_34)
	__th_36 := alCons([]any{alSym("cmp-r"), 26, 1}, __th_35)
	__th_37 := alCons([]any{alSym("bcond"), "ge", ".Lr5a_vf_shi"}, __th_36)
	__th_38 := alCons([]any{alSym("movz"), 24, 0, 0}, __th_37)
	__th_39 := alCons([]any{alSym("b"), ".Lr5a_vf_shd"}, __th_38)
	__th_40 := alCons([]any{alSym("lbl"), ".Lr5a_vf_shi"}, __th_39)
	__th_41 := alCons([]any{alSym("movz"), 1, 56, 0}, __th_40)
	__th_42 := alCons([]any{alSym("sub-r"), 1, 1, 26}, __th_41)
	__th_43 := alCons([]any{alSym("lslv"), 24, 24, 1}, __th_42)
	__th_44 := alCons([]any{alSym("lbl"), ".Lr5a_vf_shd"}, __th_43)
	__th_45 := alCons([]any{alSym("str-x"), 31, 31, 56}, __th_44)
	__th_46 := alCons([]any{alSym("str-x"), 31, 31, 232}, __th_45)
	__th_47 := alCons([]any{alSym("str-x"), 31, 31, 240}, __th_46)
	__th_48 := alCons([]any{alSym("lbl"), ".Lr5a_vf_mlp"}, __th_47)
	__th_49 := alCons([]any{alSym("ldr-x"), 0, 31, 56}, __th_48)
	__th_50 := alCons([]any{alSym("ldr-x"), 1, 31, 40}, __th_49)
	__th_51 := alCons([]any{alSym("cmp-r"), 0, 1}, __th_50)
	__th_52 := alCons([]any{alSym("bcond"), "hs", ".Lr5a_vf_ok"}, __th_51)
	__th_53 := alCons([]any{alSym("str-x"), 23, 31, 1088}, __th_52)
	__th_54 := alCons([]any{alSym("str-x"), 24, 31, 1096}, __th_53)
	__th_55 := alCons([]any{alSym("str-x"), 25, 31, 1104}, __th_54)
	__th_56 := alCons([]any{alSym("str-x"), 26, 31, 1112}, __th_55)
	__th_57 := alCons([]any{alSym("ldr-x"), 6, 31, 232}, __th_56)
	__th_58 := alCons([]any{alSym("str-x"), 6, 31, 1120}, __th_57)
	__th_59 := alCons([]any{alSym("ldr-b"), 6, 31, 240}, __th_58)
	__th_60 := alCons([]any{alSym("str-x"), 6, 31, 1128}, __th_59)
	__th_61 := alCons([]any{alSym("add-r-lsl"), 21, 0, 0, 2}, __th_60)
	__th_62 := alCons([]any{alSym("add-r-lsl"), 21, 20, 21, 2}, __th_61)
	__th_63 := alCons([]any{alSym("add-i"), 21, 21, 1456}, __th_62)
	__th_64 := alCons([]any{alSym("ldr-x"), 7, 31, 48}, __th_63)
	__th_65 := alCons([]any{alSym("ubfm"), 8, 7, 59, 58}, __th_64)
	__th_66 := alCons([]any{alSym("add-r-lsl"), 8, 8, 0, 4}, __th_65)
	__th_67 := alCons([]any{alSym("add-r"), 8, 8, 19}, __th_66)
	__th_68 := alCons([]any{alSym("str-x"), 8, 31, 64}, __th_67)
	__th_69 := alCons([]any{alSym("ubfm"), 8, 7, 58, 57}, __th_68)
	__th_70 := alCons([]any{alSym("ubfm"), 9, 7, 61, 60}, __th_69)
	__th_71 := alCons([]any{alSym("sub-r"), 8, 8, 9}, __th_70)
	__th_72 := alCons([]any{alSym("add-r-lsl"), 8, 8, 0, 3}, __th_71)
	__th_73 := alCons([]any{alSym("add-r"), 8, 8, 19}, __th_72)
	__th_74 := alCons([]any{alSym("str-x"), 8, 31, 72}, __th_73)
	__th_75 := alCons([]any{alSym("ubfm"), 8, 7, 58, 57}, __th_74)
	__th_76 := alCons([]any{alSym("ubfm"), 9, 7, 62, 61}, __th_75)
	__th_77 := alCons([]any{alSym("add-r"), 8, 8, 9}, __th_76)
	__th_78 := alCons([]any{alSym("add-r-lsl"), 8, 8, 0, 3}, __th_77)
	__th_79 := alCons([]any{alSym("add-r"), 8, 8, 19}, __th_78)
	__th_80 := alCons([]any{alSym("str-x"), 8, 31, 80}, __th_79)
	__th_81 := alCons([]any{alSym("ldr-x"), 11, 31, 16}, __th_80)
	__th_82 := alCons([]any{alSym("add-i"), 11, 11, 96}, __th_81)
	__th_83 := alCons([]any{alSym("add-r-lsl"), 11, 11, 0, 1}, __th_82)
	__th_84 := alCons([]any{alSym("ldr-h"), 7, 11, 0}, __th_83)
	__th_85 := alCons([]any{alSym("cbnz"), 7, ".Lr5a_vf_ntu"}, __th_84)
	__th_86 := alCons([]any{alSym("str-x"), 31, 31, 216}, __th_85)
	__th_87 := alCons([]any{alSym("str-b"), 31, 31, 224}, __th_86)
	__th_88 := alCons([]any{alSym("b"), ".Lr5a_vf_ntdn"}, __th_87)
	__th_89 := alCons([]any{alSym("lbl"), ".Lr5a_vf_ntu"}, __th_88)
	__th_90 := alCons([]any{alSym("v-dup-gpr"), alSym("b8"), 0, 7}, __th_89)
	__th_91 := alCons([]any{alSym("movz"), 8, 513, 0}, __th_90)
	__th_92 := alCons([]any{alSym("movk"), 8, 2052, 1}, __th_91)
	__th_93 := alCons([]any{alSym("movk"), 8, 8208, 2}, __th_92)
	__th_94 := alCons([]any{alSym("movk"), 8, 32832, 3}, __th_93)
	__th_95 := alCons(xaR4aR2(2657550336, 1, 8), __th_94)
	__th_96 := alCons([]any{alSym("v-and"), alSym("b8"), 0, 0, 1}, __th_95)
	__th_97 := alCons([]any{alSym("v-cmeq"), alSym("b8"), 0, 0, 1}, __th_96)
	__th_98 := alCons([]any{alSym("movz"), 6, 11, 0}, __th_97)
	__th_99 := alCons([]any{alSym("v-dup-gpr"), alSym("b8"), 2, 6}, __th_98)
	__th_100 := alCons([]any{alSym("v-and"), alSym("b8"), 0, 0, 2}, __th_99)
	__th_101 := alCons([]any{alSym("str-d"), 0, 31, 216}, __th_100)
	__th_102 := alCons([]any{alSym("ubfm"), 8, 7, 8, 8}, __th_101)
	__th_103 := alCons([]any{alSym("mul"), 8, 8, 6}, __th_102)
	__th_104 := alCons([]any{alSym("str-b"), 8, 31, 224}, __th_103)
	__th_105 := alCons([]any{alSym("lbl"), ".Lr5a_vf_ntdn"}, __th_104)
	__th_106 := alCons([]any{alSym("ldr-b"), 0, 21, 2}, __th_105)
	__th_107 := alCons([]any{alSym("str-x"), 0, 31, 96}, __th_106)
	__th_108 := alCons([]any{alSym("str-x"), 31, 31, 104}, __th_107)
	__th_109 := alCons([]any{alSym("ldr-b"), 1, 21, 1}, __th_108)
	__th_110 := alCons([]any{alSym("cbz"), 1, ".Lr5a_vf_nosk"}, __th_109)
	__th_111 := alCons([]any{alSym("str-x"), 31, 31, 216}, __th_110)
	__th_112 := alCons([]any{alSym("str-x"), 31, 31, 232}, __th_111)
	__th_113 := alCons([]any{alSym("cbnz"), 0, ".Lr5a_vf_recon"}, __th_112)
	__th_114 := alCons([]any{alSym("str-b"), 31, 31, 224}, __th_113)
	__th_115 := alCons([]any{alSym("str-b"), 31, 31, 240}, __th_114)
	__th_116 := alCons([]any{alSym("b"), ".Lr5a_vf_recon"}, __th_115)
	__th_117 := alCons([]any{alSym("lbl"), ".Lr5a_vf_nosk"}, __th_116)
	__th_118 := alCons([]any{alSym("add-i"), 15, 20, 1328}, __th_117)
	__th_119 := alCons([]any{alSym("add-i"), 16, 20, 1312}, __th_118)
	__th_120 := alCons([]any{alSym("movz"), 17, 0, 0}, __th_119)
	__th_121 := alCons([]any{alSym("ldr-b"), 0, 21, 0}, __th_120)
	__th_122 := alCons([]any{alSym("ubfm"), 0, 0, 0, 1}, __th_121)
	__th_123 := alCons([]any{alSym("add-r-lsl"), 1, 0, 0, 1}, __th_122)
	__th_124 := alCons([]any{alSym("ubfm"), 1, 1, 62, 61}, __th_123)
	__th_125 := alCons([]any{alSym("add-r"), 1, 20, 1}, __th_124)
	__th_126 := alCons([]any{alSym("add-i"), 1, 1, 1408}, __th_125)
	__th_127 := alCons([]any{alSym("str-x"), 1, 31, 88}, __th_126)
	__th_128 := alCons([]any{alSym("ldr-x"), 0, 31, 96}, __th_127)
	__th_129 := alCons([]any{alSym("cbnz"), 0, ".Lr5a_vf_ystart"}, __th_128)
	__th_130 := alCons([]any{alSym("movz"), 27, 24, 0}, __th_129)
	__th_131 := alCons([]any{alSym("movz"), 8, 0, 0}, __th_130)
	__th_132 := alCons([]any{alSym("add-i"), 10, 20, 264}, __th_131)
	__th_133 := alCons([]any{alSym("add-i"), 3, 31, 160}, __th_132)
	__th_134 := alCons([]any{alSym("ldr-h"), 4, 1, 4}, __th_133)
	__th_135 := alCons([]any{alSym("ldr-h"), 5, 1, 6}, __th_134)
	__th_136 := alCons([]any{alSym("ldr-b"), 9, 31, 224}, __th_135)
	__th_137 := alCons([]any{alSym("ldr-b"), 2, 31, 240}, __th_136)
	__th_138 := alCons([]any{alSym("add-r"), 9, 9, 2}, __th_137)
	__th_139 := alCons([]any{alSym("b"), ".Lr5a_vf_dec"}, __th_138)
	__th_140 := xaR5aVp8MbBody(__th_139)
	__th_141 := alCons([]any{alSym("lbl"), ".Lr5a_vf_mbdn"}, __th_140)
	__th_142 := alCons([]any{alSym("ldr-d"), 0, 31, 216}, __th_141)
	__th_143 := alCons([]any{alSym("v-movi0"), 2}, __th_142)
	__th_144 := alCons([]any{alSym("v-cmeq"), alSym("b8"), 0, 0, 2}, __th_143)
	__th_145 := alCons([]any{alSym("movz"), 8, 513, 0}, __th_144)
	__th_146 := alCons([]any{alSym("movk"), 8, 2052, 1}, __th_145)
	__th_147 := alCons([]any{alSym("movk"), 8, 8208, 2}, __th_146)
	__th_148 := alCons([]any{alSym("movk"), 8, 32832, 3}, __th_147)
	__th_149 := alCons(xaR4aR2(2657550336, 1, 8), __th_148)
	__th_150 := alCons([]any{alSym("v-and"), alSym("b8"), 0, 0, 1}, __th_149)
	__th_151 := alCons([]any{alSym("v-eor"), alSym("b8"), 0, 0, 1}, __th_150)
	__th_152 := alCons([]any{alSym("addv-8b"), 0, 0}, __th_151)
	__th_153 := alCons([]any{alSym("v-umov-b"), 7, 0, 0}, __th_152)
	__th_154 := alCons([]any{alSym("ldr-b"), 8, 31, 224}, __th_153)
	__th_155 := alCons([]any{alSym("cmp-i"), 8, 0}, __th_154)
	__th_156 := alCons([]any{alSym("cset"), 8, "ne"}, __th_155)
	__th_157 := alCons([]any{alSym("orr-r-lsl"), 7, 7, 8, 8}, __th_156)
	__th_158 := alCons([]any{alSym("ldr-x"), 0, 31, 56}, __th_157)
	__th_159 := alCons([]any{alSym("ldr-x"), 11, 31, 16}, __th_158)
	__th_160 := alCons([]any{alSym("add-i"), 11, 11, 96}, __th_159)
	__th_161 := alCons([]any{alSym("add-r-lsl"), 11, 11, 0, 1}, __th_160)
	__th_162 := alCons([]any{alSym("str-h"), 7, 11, 0}, __th_161)
	__th_163 := alCons([]any{alSym("ldr-b"), 2, 21, 0}, __th_162)
	__th_164 := alCons([]any{alSym("ubfm"), 2, 2, 0, 1}, __th_163)
	__th_165 := alCons([]any{alSym("ldr-x"), 6, 31, 96}, __th_164)
	__th_166 := alCons([]any{alSym("add-r-lsl"), 2, 6, 2, 1}, __th_165)
	__th_167 := alCons([]any{alSym("ldr-x"), 11, 31, 16}, __th_166)
	__th_168 := alCons([]any{alSym("add-i"), 11, 11, 64}, __th_167)
	__th_169 := alCons([]any{alSym("ldr-rw"), 2, 11, 2, 1}, __th_168)
	__th_170 := alCons([]any{alSym("cbnz"), 6, ".Lr5a_vf_lfst"}, __th_169)
	__th_171 := alCons([]any{alSym("ldr-b"), 7, 21, 1}, __th_170)
	__th_172 := alCons([]any{alSym("cbnz"), 7, ".Lr5a_vf_lfsk"}, __th_171)
	__th_173 := alCons([]any{alSym("ldr-x"), 7, 31, 104}, __th_172)
	__th_174 := alCons([]any{alSym("ubfm"), 7, 7, 1, 1}, __th_173)
	__th_175 := alCons([]any{alSym("cbnz"), 7, ".Lr5a_vf_lfst"}, __th_174)
	__th_176 := alCons([]any{alSym("lbl"), ".Lr5a_vf_lfsk"}, __th_175)
	__th_177 := alCons([]any{alSym("movz"), 7, 256, 1}, __th_176)
	__th_178 := alCons([]any{alSym("orr-r"), 2, 2, 7}, __th_177)
	__th_179 := alCons([]any{alSym("lbl"), ".Lr5a_vf_lfst"}, __th_178)
	__th_180 := alCons([]any{alSym("ldr-x"), 11, 31, 24}, __th_179)
	__th_181 := alCons([]any{alSym("str-rw"), 2, 11, 0, 1}, __th_180)
	__th_182 := alCons([]any{alSym("add-i"), 0, 0, 1}, __th_181)
	__th_183 := alCons([]any{alSym("str-x"), 0, 31, 56}, __th_182)
	__th_184 := alCons([]any{alSym("b"), ".Lr5a_vf_mlp"}, __th_183)
	__th_185 := alCons([]any{alSym("lbl"), ".Lr5a_vf_eof"}, __th_184)
	__th_186 := alCons([]any{alSym("ldr-x"), 23, 31, 1088}, __th_185)
	__th_187 := alCons([]any{alSym("ldr-x"), 24, 31, 1096}, __th_186)
	__th_188 := alCons([]any{alSym("ldr-x"), 25, 31, 1104}, __th_187)
	__th_189 := alCons([]any{alSym("ldr-x"), 26, 31, 1112}, __th_188)
	__th_190 := alCons([]any{alSym("ldr-x"), 6, 31, 1120}, __th_189)
	__th_191 := alCons([]any{alSym("str-x"), 6, 31, 232}, __th_190)
	__th_192 := alCons([]any{alSym("ldr-x"), 6, 31, 1128}, __th_191)
	__th_193 := alCons([]any{alSym("str-b"), 6, 31, 240}, __th_192)
	__th_194 := alCons([]any{alSym("movz"), 7, 2, 0}, __th_193)
	__th_195 := alCons([]any{alSym("b"), ".Lr5a_vf_fin"}, __th_194)
	__th_196 := alCons([]any{alSym("lbl"), ".Lr5a_vf_ok"}, __th_195)
	__th_197 := alCons([]any{alSym("movz"), 7, 1, 0}, __th_196)
	__th_198 := alCons([]any{alSym("lbl"), ".Lr5a_vf_fin"}, __th_197)
	__th_199 := alCons([]any{alSym("cmp-i"), 26, 52}, __th_198)
	__th_200 := alCons([]any{alSym("bcond"), "le", ".Lr5a_vf_fok"}, __th_199)
	__th_201 := alCons([]any{alSym("ldr-x"), 2, 31, 0}, __th_200)
	__th_202 := alCons([]any{alSym("cmp-r"), 23, 2}, __th_201)
	__th_203 := alCons([]any{alSym("bcond"), "ls", ".Lr5a_vf_fok"}, __th_202)
	__th_204 := alCons([]any{alSym("sub-i"), 26, 26, 8}, __th_203)
	__th_205 := alCons([]any{alSym("sub-i"), 23, 23, 1}, __th_204)
	__th_206 := alCons([]any{alSym("lbl"), ".Lr5a_vf_fok"}, __th_205)
	__th_207 := alCons([]any{alSym("movn"), 1, 6, 0}, __th_206)
	__th_208 := alCons([]any{alSym("cmp-r"), 26, 1}, __th_207)
	__th_209 := alCons([]any{alSym("bcond"), "ge", ".Lr5a_vf_sho"}, __th_208)
	__th_210 := alCons([]any{alSym("movz"), 24, 0, 0}, __th_209)
	__th_211 := alCons([]any{alSym("b"), ".Lr5a_vf_shod"}, __th_210)
	__th_212 := alCons([]any{alSym("lbl"), ".Lr5a_vf_sho"}, __th_211)
	__th_213 := alCons([]any{alSym("movz"), 1, 56, 0}, __th_212)
	__th_214 := alCons([]any{alSym("sub-r"), 1, 1, 26}, __th_213)
	__th_215 := alCons([]any{alSym("lsrv"), 24, 24, 1}, __th_214)
	__th_216 := alCons([]any{alSym("lbl"), ".Lr5a_vf_shod"}, __th_215)
	__th_217 := alCons([]any{alSym("movz"), 6, 0, 0}, __th_216)
	__th_218 := alCons([]any{alSym("movz"), 1, 0, 0}, __th_217)
	__th_219 := alCons([]any{alSym("add-i"), 8, 31, 232}, __th_218)
	__th_220 := alCons([]any{alSym("lbl"), ".Lr5a_vf_pkl"}, __th_219)
	__th_221 := alCons([]any{alSym("ldr-rb"), 9, 8, 1, 0}, __th_220)
	__th_222 := alCons([]any{alSym("cbz"), 9, ".Lr5a_vf_pkl0"}, __th_221)
	__th_223 := alCons([]any{alSym("movz"), 10, 1, 0}, __th_222)
	__th_224 := alCons([]any{alSym("lslv"), 10, 10, 1}, __th_223)
	__th_225 := alCons([]any{alSym("orr-r"), 6, 6, 10}, __th_224)
	__th_226 := alCons([]any{alSym("lbl"), ".Lr5a_vf_pkl0"}, __th_225)
	__th_227 := alCons([]any{alSym("add-i"), 1, 1, 1}, __th_226)
	__th_228 := alCons([]any{alSym("cmp-i"), 1, 9}, __th_227)
	__th_229 := alCons([]any{alSym("bcond"), "lo", ".Lr5a_vf_pkl"}, __th_228)
	__th_230 := alCons([]any{alSym("ldr-x"), 11, 31, 16}, __th_229)
	__th_231 := alCons([]any{alSym("ldr-x"), 2, 31, 0}, __th_230)
	__th_232 := alCons([]any{alSym("sub-r"), 23, 23, 2}, __th_231)
	__th_233 := alCons([]any{alSym("add-i"), 25, 25, 1}, __th_232)
	__th_234 := alCons([]any{alSym("str-x"), 23, 11, 0}, __th_233)
	__th_235 := alCons([]any{alSym("str-x"), 24, 11, 8}, __th_234)
	__th_236 := alCons([]any{alSym("str-x"), 25, 11, 16}, __th_235)
	__th_237 := alCons([]any{alSym("str-x"), 26, 11, 24}, __th_236)
	__th_238 := alCons([]any{alSym("ldr-x"), 0, 31, 56}, __th_237)
	__th_239 := alCons([]any{alSym("str-x"), 0, 11, 40}, __th_238)
	__th_240 := alCons([]any{alSym("str-x"), 6, 11, 48}, __th_239)
	__th_241 := alCons([]any{alSym("str-x"), 7, 11, 56}, __th_240)
	__th_242 := xaR5aLpf16SpRegs(alSym("ldr-x"), 19, 27, 1136, __th_241)
	__th_243 := alCons([]any{alSym("ldr-x"), 30, 31, 1208}, __th_242)
	__th_244 := alCons([]any{alSym("add-i"), 31, 31, 1216}, __th_243)
	__th_245 := alCons([]any{alSym("movz"), 0, 1, 0}, __th_244)
	__th_246 := alCons([]any{alSym("b"), ".Lr5l_exit"}, __th_245)
	__th_247 := xaR5aVp8DecBlk(__th_246)
	__th_248 := xaR5aVp8Recon(__th_247)
	__th_249 := xaR5aVp8IdctOne(__th_248)
	__th_250 := xaR5aVp8PredSq(__th_249)
	__th_251 := xaR5aVp8Pred4x4A(__th_250)
	return xaR5aVp8Pred4x4B(__th_251)
}

