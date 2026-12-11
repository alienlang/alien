// [Alien pure view (go) | 12 fns, 0 structs | 0 effectful]
package alien

// Alien semantics helpers used below
type AlSym string

type AlPair struct {
	Head any
	Tail any
}

func alSym(s string) AlSym { return AlSym(s) }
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
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }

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

