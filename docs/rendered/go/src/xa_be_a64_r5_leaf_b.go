// [Alien pure view (go) | 37 fns, 0 structs | 0 effectful]
package alien

// Alien semantics helpers used below
type AlSym string

type AlPair struct {
	Head any
	Tail any
}

func alSym(s string) AlSym { return AlSym(s) }
func alTruthy(x any) bool { return x != nil && x != false } // only nil is false (0, "", [] are true)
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
func alCat(parts ...any) string { out := ""; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alList(xs ...any) []any { return xs }
func alQuasiquote(x any) any { return x }
func alUnquote(x any) any { return x }

// Shared NEON BT.601 RGB->YCbCr 4-pixel helper (R=v3, G=v4, B=v5 8h -> Y=v28, Cb=v29, Cr=v30 8h).
// Hoisted constants: v20=19595, v21=38470, v22=7471, v23=-27439, v24=32768, v25=8421375, v26=-11059, v27=-21709, v31=-5329.
// local
func xaR5aYcc4Half(isHi any, a any) any {
	uop := func() any { if alTruthy(isHi) { return 1863361536 }; return 789619712 }()
	nop := func() any { if alTruthy(isHi) { return 1314998272 }; return 241256448 }()
	__th_1 := a
	__th_2 := alCons(xaR4aR2(uop, 16, 3), __th_1)
	__th_3 := alCons(xaR4aR2(uop, 17, 4), __th_2)
	__th_4 := alCons(xaR4aR2(uop, 18, 5), __th_3)
	__th_5 := alCons([]any{alSym("v-mov"), 19, 24}, __th_4)
	__th_6 := alCons(xaR4aR3(1319146496, 19, 16, 20), __th_5)
	__th_7 := alCons(xaR4aR3(1319146496, 19, 17, 21), __th_6)
	__th_8 := alCons(xaR4aR3(1319146496, 19, 18, 22), __th_7)
	__th_9 := alCons(xaR4aR2(1328546816, 19, 19), __th_8)
	__th_10 := alCons(xaR4aR2(nop, 28, 19), __th_9)
	__th_11 := alCons([]any{alSym("v-mov"), 19, 25}, __th_10)
	__th_12 := alCons(xaR4aR3(1319146496, 19, 16, 26), __th_11)
	__th_13 := alCons(xaR4aR3(1319146496, 19, 17, 27), __th_12)
	__th_14 := alCons(xaR4aR3(1319146496, 19, 18, 24), __th_13)
	__th_15 := alCons(xaR4aR2(1328546816, 19, 19), __th_14)
	__th_16 := alCons(xaR4aR2(nop, 29, 19), __th_15)
	__th_17 := alCons([]any{alSym("v-mov"), 19, 25}, __th_16)
	__th_18 := alCons(xaR4aR3(1319146496, 19, 16, 24), __th_17)
	__th_19 := alCons(xaR4aR3(1319146496, 19, 17, 23), __th_18)
	__th_20 := alCons(xaR4aR3(1319146496, 19, 18, 31), __th_19)
	__th_21 := alCons(xaR4aR2(1328546816, 19, 19), __th_20)
	return alCons(xaR4aR2(nop, 30, 19), __th_21)
}

// Shared NEON RGB->YCbCr 8-pixel half-step from (v0=R, v1=G, v2=B 16b) -> v6=Y(16b), v7=Cb(16b), [sp+cr-off]=Cr(8b).
// local
func xaR5aYccRow8(isHi any, crOff any, a any) any {
	uop := func() any { if alTruthy(isHi) { return 1862837248 }; return 789095424 }()
	qop := func() any { if alTruthy(isHi) { return 1847666688 }; return 773924864 }()
	__th_1 := xaR5aYcc4Half(
		true,
		xaR5aYcc4Half(
			nil,
			func() any {
				__th_1 := a
				__th_2 := alCons(xaR4aR2(uop, 3, 0), __th_1)
				__th_3 := alCons(xaR4aR2(uop, 4, 1), __th_2)
				return alCons(xaR4aR2(uop, 5, 2), __th_3)
			}(),
		),
	)
	__th_2 := alCons(xaR4aR2(qop, 6, 28), __th_1)
	__th_3 := alCons(xaR4aR2(qop, 7, 29), __th_2)
	__th_4 := alCons(xaR4aR2(773924864, 3, 30), __th_3)
	return alCons([]any{
		alSym("str-d"),
		3,
		31,
		func() any { if alTruthy(isHi) { return (crOff + 8) }; return crOff }(),
	}, __th_4)
}

// Hoist BT.601 RGB->YCbCr constants into v20..v27, v31.
// local
func xaR5aHoistRgbYcc(acc any) any {
	__th_1 := acc
	__th_2 := xaR5aDupS4Full(20, 19595, __th_1)
	__th_3 := xaR5aDupS4Full(21, 38470, __th_2)
	__th_4 := xaR5aDupS4Full(22, 7471, __th_3)
	__th_5 := xaR5aDupS4Full(23, -27439, __th_4)
	__th_6 := xaR5aDupS4Full(24, 32768, __th_5)
	__th_7 := xaR5aDupS4Full(25, 8421375, __th_6)
	__th_8 := xaR5aDupS4Full(26, -11059, __th_7)
	__th_9 := xaR5aDupS4Full(27, -21709, __th_8)
	return xaR5aDupS4Full(31, -5329, __th_9)
}

// Emit AArch64 NEON single-row color kernels: flt 9 bpp=3/4 (1:1 YCbCr->RGB24/RGBA32),
// flt 10 bpp=3/4 (4:2:0 fancy row YCbCr->RGB24/RGBA32), and flt 11 bpp=11 (RGB24->4:2:0 strip pair).
// Entry: x0=flt, x1=dp, x2=rp, x3=pp, x4=rb, x5=bpp, x15=fbm>>12. Uses only x0..x17, v0..v7, v16..v31!
// local
func xaR5aColorRowOnto(acc any) any {
	__th_1 := acc
	__th_2 := alCons([]any{alSym("cmp-i"), 0, 9}, __th_1)
	__th_3 := alCons([]any{alSym("bcond"), "eq", ".Lr5a_c9"}, __th_2)
	__th_4 := alCons([]any{alSym("cmp-i"), 0, 11}, __th_3)
	__th_5 := alCons([]any{alSym("bcond"), "eq", ".Lr5a_c11"}, __th_4)
	__th_6 := alCons([]any{alSym("cmp-i"), 0, 10}, __th_5)
	__th_7 := alCons([]any{alSym("bcond"), "ne", ".Lr5a_col_z"}, __th_6)
	__th_8 := alCons([]any{alSym("cmp-i"), 5, 13}, __th_7)
	__th_9 := alCons([]any{alSym("bcond"), "eq", ".Lr5a_nv12"}, __th_8)
	__th_10 := alCons([]any{alSym("cmp-i"), 5, 3}, __th_9)
	__th_11 := alCons([]any{alSym("bcond"), "eq", ".Lr5a_c10r"}, __th_10)
	__th_12 := alCons([]any{alSym("cmp-i"), 5, 4}, __th_11)
	__th_13 := alCons([]any{alSym("bcond"), "ne", ".Lr5a_color"}, __th_12)
	__th_14 := alCons([]any{alSym("lbl"), ".Lr5a_c10r"}, __th_13)
	__th_15 := alCons([]any{alSym("add-i"), 8, 4, 1}, __th_14)
	__th_16 := alCons([]any{alSym("ubfm"), 8, 8, 1, 63}, __th_15)
	__th_17 := alCons([]any{alSym("cmp-i"), 8, 10}, __th_16)
	__th_18 := alCons([]any{alSym("bcond"), "lo", ".Lr5a_col_z"}, __th_17)
	__th_19 := alCons([]any{alSym("cmp-i"), 4, 20}, __th_18)
	__th_20 := alCons([]any{alSym("bcond"), "lo", ".Lr5a_col_z"}, __th_19)
	__th_21 := alCons([]any{alSym("sub-i"), 6, 8, 2}, __th_20)
	__th_22 := alCons([]any{alSym("ubfm"), 6, 6, 3, 63}, __th_21)
	__th_23 := alCons([]any{alSym("ubfm"), 6, 6, 60, 59}, __th_22)
	__th_24 := alCons([]any{alSym("sub-i"), 7, 4, 4}, __th_23)
	__th_25 := alCons([]any{alSym("ubfm"), 7, 7, 4, 63}, __th_24)
	__th_26 := alCons([]any{alSym("ubfm"), 7, 7, 60, 59}, __th_25)
	__th_27 := alCons([]any{alSym("cmp-r"), 7, 6}, __th_26)
	__th_28 := alCons([]any{alSym("bcond"), "hs", ".Lr5a_c10m"}, __th_27)
	__th_29 := alCons([]any{alSym("mov-rr"), 6, 7}, __th_28)
	__th_30 := alCons([]any{alSym("lbl"), ".Lr5a_c10m"}, __th_29)
	__th_31 := alCons([]any{alSym("cbz"), 6, ".Lr5a_col_z"}, __th_30)
	__th_32 := alCons([]any{alSym("add-r"), 9, 3, 8}, __th_31)
	__th_33 := alCons([]any{alSym("add-r"), 10, 9, 8}, __th_32)
	__th_34 := alCons([]any{alSym("add-r"), 11, 10, 8}, __th_33)
	__th_35 := alCons([]any{alSym("add-i"), 2, 2, 2}, __th_34)
	__th_36 := alCons([]any{alSym("mov-rr"), 12, 6}, __th_35)
	__th_37 := alCons([]any{alSym("cmp-i"), 5, 3}, __th_36)
	__th_38 := alCons([]any{alSym("bcond"), "eq", ".Lr5a_c10a3"}, __th_37)
	__th_39 := alCons([]any{alSym("add-i"), 1, 1, 8}, __th_38)
	__th_40 := alCons([]any{alSym("b"), ".Lr5a_c10h"}, __th_39)
	__th_41 := alCons([]any{alSym("lbl"), ".Lr5a_c10a3"}, __th_40)
	__th_42 := alCons([]any{alSym("add-i"), 1, 1, 6}, __th_41)
	__th_43 := alCons([]any{alSym("lbl"), ".Lr5a_c10h"}, __th_42)
	__th_44 := xaR5aDupS4Full(20, 91881, __th_43)
	__th_45 := xaR5aDupS4Full(21, -22554, __th_44)
	__th_46 := xaR5aDupS4Full(22, -46802, __th_45)
	__th_47 := xaR5aDupS4Full(23, 116130, __th_46)
	__th_48 := xaR5aDupS4Full(24, 32768, __th_47)
	__th_49 := alCons([]any{alSym("movz"), 14, 128, 0}, __th_48)
	__th_50 := alCons(xaR4aR2(1308756992, 26, 14), __th_49)
	__th_51 := alCons([]any{alSym("movz"), 14, 8, 0}, __th_50)
	__th_52 := alCons(xaR4aR2(1308756992, 27, 14), __th_51)
	__th_53 := alCons([]any{alSym("movn"), 13, 0, 0}, __th_52)
	__th_54 := alCons([]any{alSym("movz"), 14, 255, 0}, __th_53)
	__th_55 := alCons(xaR4aR2(1308691456, 19, 14), __th_54)
	__th_56 := alCons([]any{alSym("lbl"), ".Lr5a_c10lp"}, __th_55)
	__th_57 := xaR5aFancyCh(3, 9, 4, 5, true, __th_56)
	__th_58 := xaR5aFancyCh(10, 11, 6, 7, true, __th_57)
	__th_59 := alCons(xaR4aR2(1019282432, 0, 2), __th_58)
	__th_60 := alCons(xaR4aR2(1862837248, 1, 0), __th_59)
	__th_61 := alCons(xaR4aR2(789095424, 0, 0), __th_60)
	__th_62 := xaR5aJpegYcc8(0, 4, 6, __th_61)
	__th_63 := alCons(xaR4aR2(773924864, 16, 28), __th_62)
	__th_64 := alCons(xaR4aR2(773924864, 17, 29), __th_63)
	__th_65 := alCons(xaR4aR2(773924864, 18, 30), __th_64)
	__th_66 := xaR5aJpegYcc8(1, 5, 7, __th_65)
	__th_67 := alCons(xaR4aR2(1847666688, 16, 28), __th_66)
	__th_68 := alCons(xaR4aR2(1847666688, 17, 29), __th_67)
	__th_69 := alCons(xaR4aR2(1847666688, 18, 30), __th_68)
	__th_70 := alCons([]any{alSym("cmp-i"), 5, 4}, __th_69)
	__th_71 := alCons([]any{alSym("bcond"), "eq", ".Lr5a_c10s4"}, __th_70)
	__th_72 := alCons([]any{alSym("raw-u32"), 1285505072}, __th_71)
	__th_73 := alCons([]any{alSym("b"), ".Lr5a_c10nx"}, __th_72)
	__th_74 := alCons([]any{alSym("lbl"), ".Lr5a_c10s4"}, __th_73)
	__th_75 := alCons([]any{alSym("raw-u32"), 1285488688}, __th_74)
	__th_76 := alCons([]any{alSym("lbl"), ".Lr5a_c10nx"}, __th_75)
	__th_77 := alCons([]any{alSym("add-i"), 3, 3, 8}, __th_76)
	__th_78 := alCons([]any{alSym("add-i"), 9, 9, 8}, __th_77)
	__th_79 := alCons([]any{alSym("add-i"), 10, 10, 8}, __th_78)
	__th_80 := alCons([]any{alSym("add-i"), 11, 11, 8}, __th_79)
	__th_81 := alCons([]any{alSym("sub-i"), 12, 12, 16}, __th_80)
	__th_82 := alCons([]any{alSym("cbnz"), 12, ".Lr5a_c10lp"}, __th_81)
	__th_83 := alCons([]any{alSym("mov-rr"), 0, 6}, __th_82)
	__th_84 := alCons([]any{alSym("b"), ".Lr5a_col_r"}, __th_83)
	__th_85 := alCons([]any{alSym("lbl"), ".Lr5a_c9"}, __th_84)
	__th_86 := alCons([]any{alSym("cmp-i"), 5, 3}, __th_85)
	__th_87 := alCons([]any{alSym("bcond"), "eq", ".Lr5a_c9ok"}, __th_86)
	__th_88 := alCons([]any{alSym("cmp-i"), 5, 4}, __th_87)
	__th_89 := alCons([]any{alSym("bcond"), "ne", ".Lr5a_col_z"}, __th_88)
	__th_90 := alCons([]any{alSym("lbl"), ".Lr5a_c9ok"}, __th_89)
	__th_91 := alCons([]any{alSym("ubfm"), 6, 4, 4, 63}, __th_90)
	__th_92 := alCons([]any{alSym("ubfm"), 6, 6, 60, 59}, __th_91)
	__th_93 := alCons([]any{alSym("cbz"), 6, ".Lr5a_col_z"}, __th_92)
	__th_94 := alCons([]any{alSym("add-r"), 9, 3, 4}, __th_93)
	__th_95 := alCons([]any{alSym("mov-rr"), 12, 6}, __th_94)
	__th_96 := xaR5aDupS4Full(20, 91881, __th_95)
	__th_97 := xaR5aDupS4Full(21, -22554, __th_96)
	__th_98 := xaR5aDupS4Full(22, -46802, __th_97)
	__th_99 := xaR5aDupS4Full(23, 116130, __th_98)
	__th_100 := xaR5aDupS4Full(24, 32768, __th_99)
	__th_101 := alCons([]any{alSym("movz"), 14, 128, 0}, __th_100)
	__th_102 := alCons(xaR4aR2(1308756992, 26, 14), __th_101)
	__th_103 := alCons([]any{alSym("movz"), 14, 255, 0}, __th_102)
	__th_104 := alCons(xaR4aR2(1308691456, 19, 14), __th_103)
	__th_105 := alCons([]any{alSym("lbl"), ".Lr5a_c9lp"}, __th_104)
	__th_106 := alCons(xaR4aR2(1019282432, 0, 2), __th_105)
	__th_107 := alCons(xaR4aR2(1862837248, 1, 0), __th_106)
	__th_108 := alCons(xaR4aR2(789095424, 0, 0), __th_107)
	__th_109 := alCons(xaR4aR2(1019282432, 4, 3), __th_108)
	__th_110 := alCons(xaR4aR2(1862837248, 5, 4), __th_109)
	__th_111 := alCons(xaR4aR2(789095424, 4, 4), __th_110)
	__th_112 := alCons([]any{alSym("v-sub"), alSym("h8"), 4, 4, 26}, __th_111)
	__th_113 := alCons([]any{alSym("v-sub"), alSym("h8"), 5, 5, 26}, __th_112)
	__th_114 := alCons(xaR4aR2(1019282432, 6, 9), __th_113)
	__th_115 := alCons(xaR4aR2(1862837248, 7, 6), __th_114)
	__th_116 := alCons(xaR4aR2(789095424, 6, 6), __th_115)
	__th_117 := alCons([]any{alSym("v-sub"), alSym("h8"), 6, 6, 26}, __th_116)
	__th_118 := alCons([]any{alSym("v-sub"), alSym("h8"), 7, 7, 26}, __th_117)
	__th_119 := xaR5aJpegYcc8(0, 4, 6, __th_118)
	__th_120 := alCons(xaR4aR2(773924864, 16, 28), __th_119)
	__th_121 := alCons(xaR4aR2(773924864, 17, 29), __th_120)
	__th_122 := alCons(xaR4aR2(773924864, 18, 30), __th_121)
	__th_123 := xaR5aJpegYcc8(1, 5, 7, __th_122)
	__th_124 := alCons(xaR4aR2(1847666688, 16, 28), __th_123)
	__th_125 := alCons(xaR4aR2(1847666688, 17, 29), __th_124)
	__th_126 := alCons(xaR4aR2(1847666688, 18, 30), __th_125)
	__th_127 := alCons([]any{alSym("cmp-i"), 5, 4}, __th_126)
	__th_128 := alCons([]any{alSym("bcond"), "eq", ".Lr5a_c9s4"}, __th_127)
	__th_129 := alCons([]any{alSym("raw-u32"), 1285505072}, __th_128)
	__th_130 := alCons([]any{alSym("b"), ".Lr5a_c9nx"}, __th_129)
	__th_131 := alCons([]any{alSym("lbl"), ".Lr5a_c9s4"}, __th_130)
	__th_132 := alCons([]any{alSym("raw-u32"), 1285488688}, __th_131)
	__th_133 := alCons([]any{alSym("lbl"), ".Lr5a_c9nx"}, __th_132)
	__th_134 := alCons([]any{alSym("sub-i"), 12, 12, 16}, __th_133)
	__th_135 := alCons([]any{alSym("cbnz"), 12, ".Lr5a_c9lp"}, __th_134)
	__th_136 := alCons([]any{alSym("mov-rr"), 0, 6}, __th_135)
	return alCons([]any{alSym("b"), ".Lr5a_col_r"}, __th_136)
}

// Emit AArch64 NEON `flt 11 bpp=11` RGB24 -> 4:2:0 YCbCr strip pair (16px/iter, exact +1/+2 chroma bias).
// Entry: x1=y0p, x2=s0p, x3=s1p, x4=rb, x5=bpp, x15=fbm>>12 (bits 0..3=cr, bits 4..27=pw_s).
// local
func xaR5aColorRgb420Onto(acc any) any {
	__th_1 := acc
	__th_2 := alCons([]any{alSym("lbl"), ".Lr5a_c11"}, __th_1)
	__th_3 := alCons([]any{alSym("cmp-i"), 5, 11}, __th_2)
	__th_4 := alCons([]any{alSym("bcond"), "ne", ".Lr5a_col_z"}, __th_3)
	__th_5 := alCons([]any{alSym("ubfm"), 17, 4, 4, 63}, __th_4)
	__th_6 := alCons([]any{alSym("ubfm"), 17, 17, 60, 59}, __th_5)
	__th_7 := alCons([]any{alSym("cbz"), 17, ".Lr5a_col_z"}, __th_6)
	__th_8 := alCons([]any{alSym("sub-i"), 31, 31, 64}, __th_7)
	__th_9 := alCons([]any{alSym("ubfm"), 7, 15, 0, 3}, __th_8)
	__th_10 := alCons([]any{alSym("ubfm"), 8, 15, 4, 27}, __th_9)
	__th_11 := alCons([]any{alSym("add-r"), 9, 1, 8}, __th_10)
	__th_12 := alCons([]any{alSym("mul"), 10, 7, 8}, __th_11)
	__th_13 := alCons([]any{alSym("sub-r"), 10, 1, 10}, __th_12)
	__th_14 := alCons([]any{alSym("mul"), 11, 7, 8}, __th_13)
	__th_15 := alCons([]any{alSym("sub-r"), 10, 10, 11}, __th_14)
	__th_16 := alCons([]any{alSym("add-r-lsl"), 10, 10, 8, 4}, __th_15)
	__th_17 := alCons([]any{alSym("ubfm"), 11, 8, 1, 63}, __th_16)
	__th_18 := alCons([]any{alSym("mul"), 11, 7, 11}, __th_17)
	__th_19 := alCons([]any{alSym("add-r"), 10, 10, 11}, __th_18)
	__th_20 := alCons([]any{alSym("add-r-lsl"), 11, 10, 8, 2}, __th_19)
	__th_21 := xaR5aHoistRgbYcc(__th_20)
	__th_22 := alCons([]any{alSym("mov-rr"), 12, 17}, __th_21)
	__th_23 := alCons([]any{alSym("lbl"), ".Lr5a_c11lp"}, __th_22)
	__th_24 := alCons([]any{alSym("mov-rr"), 6, 2}, __th_23)
	__th_25 := alCons([]any{alSym("raw-u32"), 1279279296}, __th_24)
	__th_26 := xaR5aYccRow8(nil, 16, __th_25)
	__th_27 := xaR5aYccRow8(true, 16, __th_26)
	__th_28 := alCons([]any{alSym("str-q"), 6, 1, 0}, __th_27)
	__th_29 := alCons([]any{alSym("str-q"), 7, 31, 0}, __th_28)
	__th_30 := alCons([]any{alSym("mov-rr"), 6, 3}, __th_29)
	__th_31 := alCons([]any{alSym("raw-u32"), 1279279296}, __th_30)
	__th_32 := xaR5aYccRow8(nil, 48, __th_31)
	__th_33 := xaR5aYccRow8(true, 48, __th_32)
	__th_34 := alCons([]any{alSym("str-q"), 6, 9, 0}, __th_33)
	__th_35 := alCons([]any{alSym("str-q"), 7, 31, 32}, __th_34)
	__th_36 := alCons([]any{alSym("movz"), 13, 0, 0}, __th_35)
	__th_37 := alCons([]any{alSym("lbl"), ".Lr5a_c11c"}, __th_36)
	__th_38 := alCons([]any{alSym("add-i"), 14, 31, 0}, __th_37)
	__th_39 := alCons([]any{alSym("add-r-lsl"), 14, 14, 13, 1}, __th_38)
	__th_40 := alCons([]any{alSym("ldr-b"), 0, 14, 0}, __th_39)
	__th_41 := alCons([]any{alSym("ldr-b"), 15, 14, 1}, __th_40)
	__th_42 := alCons([]any{alSym("add-r"), 0, 0, 15}, __th_41)
	__th_43 := alCons([]any{alSym("ldr-b"), 15, 14, 32}, __th_42)
	__th_44 := alCons([]any{alSym("add-r"), 0, 0, 15}, __th_43)
	__th_45 := alCons([]any{alSym("ldr-b"), 15, 14, 33}, __th_44)
	__th_46 := alCons([]any{alSym("add-r"), 0, 0, 15}, __th_45)
	__th_47 := alCons([]any{alSym("ubfm"), 15, 13, 0, 0}, __th_46)
	__th_48 := alCons([]any{alSym("add-i"), 15, 15, 1}, __th_47)
	__th_49 := alCons([]any{alSym("add-r"), 0, 0, 15}, __th_48)
	__th_50 := alCons([]any{alSym("ubfm"), 0, 0, 2, 63}, __th_49)
	__th_51 := alCons([]any{alSym("str-rb"), 0, 10, 13, 0}, __th_50)
	__th_52 := alCons([]any{alSym("ldr-b"), 0, 14, 16}, __th_51)
	__th_53 := alCons([]any{alSym("ldr-b"), 15, 14, 17}, __th_52)
	__th_54 := alCons([]any{alSym("add-r"), 0, 0, 15}, __th_53)
	__th_55 := alCons([]any{alSym("ldr-b"), 15, 14, 48}, __th_54)
	__th_56 := alCons([]any{alSym("add-r"), 0, 0, 15}, __th_55)
	__th_57 := alCons([]any{alSym("ldr-b"), 15, 14, 49}, __th_56)
	__th_58 := alCons([]any{alSym("add-r"), 0, 0, 15}, __th_57)
	__th_59 := alCons([]any{alSym("ubfm"), 15, 13, 0, 0}, __th_58)
	__th_60 := alCons([]any{alSym("add-i"), 15, 15, 1}, __th_59)
	__th_61 := alCons([]any{alSym("add-r"), 0, 0, 15}, __th_60)
	__th_62 := alCons([]any{alSym("ubfm"), 0, 0, 2, 63}, __th_61)
	__th_63 := alCons([]any{alSym("str-rb"), 0, 11, 13, 0}, __th_62)
	__th_64 := alCons([]any{alSym("add-i"), 13, 13, 1}, __th_63)
	__th_65 := alCons([]any{alSym("cmp-i"), 13, 8}, __th_64)
	__th_66 := alCons([]any{alSym("bcond"), "lo", ".Lr5a_c11c"}, __th_65)
	__th_67 := alCons([]any{alSym("add-i"), 1, 1, 16}, __th_66)
	__th_68 := alCons([]any{alSym("add-i"), 9, 9, 16}, __th_67)
	__th_69 := alCons([]any{alSym("add-i"), 2, 2, 48}, __th_68)
	__th_70 := alCons([]any{alSym("add-i"), 3, 3, 48}, __th_69)
	__th_71 := alCons([]any{alSym("add-i"), 10, 10, 8}, __th_70)
	__th_72 := alCons([]any{alSym("add-i"), 11, 11, 8}, __th_71)
	__th_73 := alCons([]any{alSym("sub-i"), 12, 12, 16}, __th_72)
	__th_74 := alCons([]any{alSym("cbnz"), 12, ".Lr5a_c11lp"}, __th_73)
	__th_75 := alCons([]any{alSym("add-i"), 31, 31, 64}, __th_74)
	__th_76 := alCons([]any{alSym("mov-rr"), 0, 17}, __th_75)
	return alCons([]any{alSym("b"), ".Lr5a_col_r"}, __th_76)
}

// Helper: emit AArch64 block address & table setup for flt=16 modes 0..3 (4:2:0), 4 (4:4:4), 5 (4:2:2), 6 (Gray), 7..9 (4:4:4 1/2..1/8).
// local
func xaR5aJdecBlkAddr(acc any) any {
	__th_1 := acc
	__th_2 := alCons([]any{alSym("lbl"), ".Lr5a_jdb_lp"}, __th_1)
	__th_3 := alCons([]any{alSym("ldr-x"), 1, 31, 512}, __th_2)
	__th_4 := alCons([]any{alSym("ldr-x"), 7, 31, 616}, __th_3)
	__th_5 := alCons([]any{alSym("ldr-x"), 9, 31, 744}, __th_4)
	__th_6 := alCons([]any{alSym("cmp-i"), 9, 4}, __th_5)
	__th_7 := alCons([]any{alSym("bcond"), "hs", ".Lr5a_jdb_ext"}, __th_6)
	__th_8 := alCons([]any{alSym("cmp-i"), 7, 4}, __th_7)
	__th_9 := alCons([]any{alSym("bcond"), "hs", ".Lr5a_jdb_c"}, __th_8)
	__th_10 := alCons([]any{alSym("movz"), 10, 4, 0}, __th_9)
	__th_11 := alCons([]any{alSym("sub-r"), 10, 10, 9}, __th_10)
	__th_12 := alCons([]any{alSym("lslv"), 0, 26, 10}, __th_11)
	__th_13 := alCons([]any{alSym("add-r"), 6, 19, 0}, __th_12)
	__th_14 := alCons([]any{alSym("sub-i"), 10, 10, 1}, __th_13)
	__th_15 := alCons([]any{alSym("movz"), 2, 1, 0}, __th_14)
	__th_16 := alCons([]any{alSym("lslv"), 2, 2, 10}, __th_15)
	__th_17 := alCons([]any{alSym("str-x"), 2, 31, 752}, __th_16)
	__th_18 := alCons([]any{alSym("ubfm"), 2, 7, 0, 0}, __th_17)
	__th_19 := alCons([]any{alSym("lslv"), 2, 2, 10}, __th_18)
	__th_20 := alCons([]any{alSym("add-r"), 6, 6, 2}, __th_19)
	__th_21 := alCons([]any{alSym("cmp-i"), 7, 2}, __th_20)
	__th_22 := alCons([]any{alSym("bcond"), "lo", ".Lr5a_jdb_y0"}, __th_21)
	__th_23 := alCons([]any{alSym("lslv"), 2, 1, 10}, __th_22)
	__th_24 := alCons([]any{alSym("add-r"), 6, 6, 2}, __th_23)
	__th_25 := alCons([]any{alSym("lbl"), ".Lr5a_jdb_y0"}, __th_24)
	__th_26 := alCons([]any{alSym("str-x"), 6, 31, 632}, __th_25)
	__th_27 := alCons([]any{alSym("str-x"), 1, 31, 640}, __th_26)
	__th_28 := alCons([]any{alSym("movz"), 2, 0, 0}, __th_27)
	__th_29 := alCons([]any{alSym("str-x"), 2, 31, 624}, __th_28)
	__th_30 := alCons([]any{alSym("add-i12"), 2, 21, 4}, __th_29)
	__th_31 := alCons([]any{alSym("str-x"), 2, 31, 648}, __th_30)
	__th_32 := alCons([]any{alSym("str-x"), 21, 31, 656}, __th_31)
	__th_33 := alCons([]any{alSym("add-i12"), 2, 21, 4}, __th_32)
	__th_34 := alCons([]any{alSym("add-i"), 2, 2, 512}, __th_33)
	__th_35 := alCons([]any{alSym("str-x"), 2, 31, 664}, __th_34)
	__th_36 := alCons([]any{alSym("b"), ".Lr5a_jdb_go"}, __th_35)
	__th_37 := alCons([]any{alSym("lbl"), ".Lr5a_jdb_ext"}, __th_36)
	__th_38 := alCons([]any{alSym("cmp-i"), 9, 5}, __th_37)
	__th_39 := alCons([]any{alSym("bcond"), "eq", ".Lr5a_jdb_m5"}, __th_38)
	__th_40 := alCons([]any{alSym("movz"), 10, 3, 0}, __th_39)
	__th_41 := alCons([]any{alSym("cmp-i"), 9, 7}, __th_40)
	__th_42 := alCons([]any{alSym("bcond"), "lo", ".Lr5a_jdb_m4"}, __th_41)
	__th_43 := alCons([]any{alSym("movz"), 10, 9, 0}, __th_42)
	__th_44 := alCons([]any{alSym("sub-r"), 10, 10, 9}, __th_43)
	__th_45 := alCons([]any{alSym("lbl"), ".Lr5a_jdb_m4"}, __th_44)
	__th_46 := alCons([]any{alSym("movz"), 2, 1, 0}, __th_45)
	__th_47 := alCons([]any{alSym("lslv"), 2, 2, 10}, __th_46)
	__th_48 := alCons([]any{alSym("str-x"), 2, 31, 752}, __th_47)
	__th_49 := alCons([]any{alSym("lslv"), 0, 26, 10}, __th_48)
	__th_50 := alCons([]any{alSym("add-r"), 6, 19, 0}, __th_49)
	__th_51 := alCons([]any{alSym("cbz"), 7, ".Lr5a_jdb_y0"}, __th_50)
	__th_52 := alCons([]any{alSym("lslv"), 2, 1, 10}, __th_51)
	__th_53 := alCons([]any{alSym("add-r"), 6, 6, 2}, __th_52)
	__th_54 := alCons([]any{alSym("cmp-i"), 7, 1}, __th_53)
	__th_55 := alCons([]any{alSym("bcond"), "eq", ".Lr5a_jdb_m41"}, __th_54)
	__th_56 := alCons([]any{alSym("add-r"), 6, 6, 1}, __th_55)
	__th_57 := alCons([]any{alSym("lbl"), ".Lr5a_jdb_m41"}, __th_56)
	__th_58 := alCons([]any{alSym("add-r"), 1, 1, 1}, __th_57)
	__th_59 := alCons([]any{alSym("add-i"), 7, 7, 3}, __th_58)
	__th_60 := alCons([]any{alSym("b"), ".Lr5a_jdb_c2"}, __th_59)
	__th_61 := alCons([]any{alSym("lbl"), ".Lr5a_jdb_m5"}, __th_60)
	__th_62 := alCons([]any{alSym("movz"), 2, 8, 0}, __th_61)
	__th_63 := alCons([]any{alSym("str-x"), 2, 31, 752}, __th_62)
	__th_64 := alCons([]any{alSym("cmp-i"), 7, 2}, __th_63)
	__th_65 := alCons([]any{alSym("bcond"), "hs", ".Lr5a_jdb_m5c"}, __th_64)
	__th_66 := alCons([]any{alSym("add-r-lsl"), 6, 19, 26, 4}, __th_65)
	__th_67 := alCons([]any{alSym("add-r-lsl"), 6, 6, 7, 3}, __th_66)
	__th_68 := alCons([]any{alSym("b"), ".Lr5a_jdb_y0"}, __th_67)
	__th_69 := alCons([]any{alSym("lbl"), ".Lr5a_jdb_m5c"}, __th_68)
	__th_70 := alCons([]any{alSym("add-r-lsl"), 6, 19, 26, 3}, __th_69)
	__th_71 := alCons([]any{alSym("add-r-lsl"), 6, 6, 1, 3}, __th_70)
	__th_72 := alCons([]any{alSym("cmp-i"), 7, 2}, __th_71)
	__th_73 := alCons([]any{alSym("bcond"), "eq", ".Lr5a_jdb_m51"}, __th_72)
	__th_74 := alCons([]any{alSym("add-r-lsl"), 6, 6, 1, 2}, __th_73)
	__th_75 := alCons([]any{alSym("lbl"), ".Lr5a_jdb_m51"}, __th_74)
	__th_76 := alCons([]any{alSym("ubfm"), 1, 1, 1, 63}, __th_75)
	__th_77 := alCons([]any{alSym("add-i"), 7, 7, 2}, __th_76)
	__th_78 := alCons([]any{alSym("b"), ".Lr5a_jdb_c2"}, __th_77)
	__th_79 := alCons([]any{alSym("lbl"), ".Lr5a_jdb_c"}, __th_78)
	__th_80 := alCons([]any{alSym("cbnz"), 9, ".Lr5a_jdb_cs"}, __th_79)
	__th_81 := alCons([]any{alSym("add-r-lsl"), 6, 19, 26, 3}, __th_80)
	__th_82 := alCons([]any{alSym("add-r-lsl"), 6, 6, 1, 4}, __th_81)
	__th_83 := alCons([]any{alSym("cmp-i"), 7, 4}, __th_82)
	__th_84 := alCons([]any{alSym("bcond"), "eq", ".Lr5a_jdb_cb"}, __th_83)
	__th_85 := alCons([]any{alSym("add-r-lsl"), 6, 6, 1, 2}, __th_84)
	__th_86 := alCons([]any{alSym("lbl"), ".Lr5a_jdb_cb"}, __th_85)
	__th_87 := alCons([]any{alSym("ubfm"), 1, 1, 1, 63}, __th_86)
	__th_88 := alCons([]any{alSym("movz"), 2, 8, 0}, __th_87)
	__th_89 := alCons([]any{alSym("str-x"), 2, 31, 752}, __th_88)
	__th_90 := alCons([]any{alSym("b"), ".Lr5a_jdb_c2"}, __th_89)
	__th_91 := alCons([]any{alSym("lbl"), ".Lr5a_jdb_cs"}, __th_90)
	__th_92 := alCons([]any{alSym("movz"), 10, 4, 0}, __th_91)
	__th_93 := alCons([]any{alSym("sub-r"), 10, 10, 9}, __th_92)
	__th_94 := alCons([]any{alSym("lslv"), 0, 26, 10}, __th_93)
	__th_95 := alCons([]any{alSym("add-r"), 6, 19, 0}, __th_94)
	__th_96 := alCons([]any{alSym("lslv"), 2, 1, 10}, __th_95)
	__th_97 := alCons([]any{alSym("add-r"), 6, 6, 2}, __th_96)
	__th_98 := alCons([]any{alSym("cmp-i"), 7, 4}, __th_97)
	__th_99 := alCons([]any{alSym("bcond"), "eq", ".Lr5a_jdb_cs1"}, __th_98)
	__th_100 := alCons([]any{alSym("add-r"), 6, 6, 1}, __th_99)
	__th_101 := alCons([]any{alSym("lbl"), ".Lr5a_jdb_cs1"}, __th_100)
	__th_102 := alCons([]any{alSym("movz"), 2, 1, 0}, __th_101)
	__th_103 := alCons([]any{alSym("lslv"), 2, 2, 10}, __th_102)
	__th_104 := alCons([]any{alSym("str-x"), 2, 31, 752}, __th_103)
	__th_105 := alCons([]any{alSym("add-r"), 1, 1, 1}, __th_104)
	__th_106 := alCons([]any{alSym("lbl"), ".Lr5a_jdb_c2"}, __th_105)
	__th_107 := alCons([]any{alSym("str-x"), 6, 31, 632}, __th_106)
	__th_108 := alCons([]any{alSym("str-x"), 1, 31, 640}, __th_107)
	__th_109 := alCons([]any{alSym("sub-i"), 7, 7, 3}, __th_108)
	__th_110 := alCons([]any{alSym("str-x"), 7, 31, 624}, __th_109)
	__th_111 := alCons([]any{alSym("add-i12"), 2, 21, 4}, __th_110)
	__th_112 := alCons([]any{alSym("add-i"), 2, 2, 256}, __th_111)
	__th_113 := alCons([]any{alSym("str-x"), 2, 31, 648}, __th_112)
	__th_114 := alCons([]any{alSym("add-i12"), 2, 21, 2}, __th_113)
	__th_115 := alCons([]any{alSym("str-x"), 2, 31, 656}, __th_114)
	__th_116 := alCons([]any{alSym("add-i12"), 2, 21, 4}, __th_115)
	__th_117 := alCons([]any{alSym("add-i"), 2, 2, 1536}, __th_116)
	__th_118 := alCons([]any{alSym("str-x"), 2, 31, 664}, __th_117)
	return alCons([]any{alSym("lbl"), ".Lr5a_jdb_go"}, __th_118)
}

// In-register 4x4 s32 NEON transpose: (va,vb,vc,vd) -> transposed in place using scratch (t0,t1,t2,t3).
// local
func xaR5aTrn4x4(acc any, a any, b any, c any, d any, t0 any, t1 any, t2 any, t3 any) any {
	__th_1 := acc
	__th_2 := alCons(xaR4aR3(1317021696, t0, a, b), __th_1)
	__th_3 := alCons(xaR4aR3(1317038080, t1, a, b), __th_2)
	__th_4 := alCons(xaR4aR3(1317021696, t2, c, d), __th_3)
	__th_5 := alCons(xaR4aR3(1317038080, t3, c, d), __th_4)
	__th_6 := alCons(xaR4aR3(1321216000, a, t0, t2), __th_5)
	__th_7 := alCons(xaR4aR3(1321216000, b, t1, t3), __th_6)
	__th_8 := alCons(xaR4aR3(1321232384, c, t0, t2), __th_7)
	return alCons(xaR4aR3(1321232384, d, t1, t3), __th_8)
}

// Load 4x4 s32 quadrant from [sp+src+0,32,64,96], transpose via NEON trn1/trn2, store to [sp+dst+0,32,64,96].
// local
func xaR5aTrnQuad(acc any, src any, dst any) any {
	__th_1 := xaR5aTrn4x4(
		func() any {
			__th_1 := acc
			__th_2 := alCons([]any{alSym("ldr-q"), 0, 31, src}, __th_1)
			__th_3 := alCons([]any{alSym("ldr-q"), 1, 31, (src + 32)}, __th_2)
			__th_4 := alCons([]any{alSym("ldr-q"), 2, 31, (src + 64)}, __th_3)
			return alCons([]any{alSym("ldr-q"), 3, 31, (src + 96)}, __th_4)
		}(),
		0,
		1,
		2,
		3,
		4,
		5,
		6,
		7,
	)
	__th_2 := alCons([]any{alSym("str-q"), 0, 31, dst}, __th_1)
	__th_3 := alCons([]any{alSym("str-q"), 1, 31, (dst + 32)}, __th_2)
	__th_4 := alCons([]any{alSym("str-q"), 2, 31, (dst + 64)}, __th_3)
	return alCons([]any{alSym("str-q"), 3, 31, (dst + 96)}, __th_4)
}

// Emit NEON 4-row clamp-and-store for 8x8 IDCT (rows from [sp+off] cols 0..3 & [sp+off+128] cols 4..7 -> [x0], stride x1).
// local
func xaR5aIdctSt8Half(acc any, off any) any {
	a0 := xaR5aTrn4x4(
		func() any {
			__th_1 := acc
			__th_2 := alCons([]any{alSym("ldr-q"), 0, 31, off}, __th_1)
			__th_3 := alCons([]any{alSym("ldr-q"), 1, 31, (off + 32)}, __th_2)
			__th_4 := alCons([]any{alSym("ldr-q"), 2, 31, (off + 64)}, __th_3)
			return alCons([]any{alSym("ldr-q"), 3, 31, (off + 96)}, __th_4)
		}(),
		0,
		1,
		2,
		3,
		4,
		5,
		6,
		7,
	)
	a1 := xaR5aTrn4x4(
		func() any {
			__th_1 := a0
			__th_2 := alCons([]any{alSym("ldr-q"), 16, 31, (off + 128)}, __th_1)
			__th_3 := alCons([]any{alSym("ldr-q"), 17, 31, (off + 160)}, __th_2)
			__th_4 := alCons([]any{alSym("ldr-q"), 18, 31, (off + 192)}, __th_3)
			return alCons([]any{alSym("ldr-q"), 19, 31, (off + 224)}, __th_4)
		}(),
		16,
		17,
		18,
		19,
		4,
		5,
		6,
		7,
	)
	row := func(a any, lo any, hi any) any {
		__th_1 := a
		__th_2 := alCons([]any{alSym("v-add"), alSym("s4"), lo, lo, 27}, __th_1)
		__th_3 := alCons([]any{alSym("v-add"), alSym("s4"), hi, hi, 27}, __th_2)
		__th_4 := alCons(xaR4aR2(241256448, 20, lo), __th_3)
		__th_5 := alCons(xaR4aR2(1314998272, 20, hi), __th_4)
		__th_6 := alCons(xaR4aR2(773924864, 20, 20), __th_5)
		__th_7 := alCons([]any{alSym("str-d"), 20, 0, 0}, __th_6)
		return alCons([]any{alSym("add-r"), 0, 0, 1}, __th_7)
	}
	return row(row(row(row(a1, 0, 16), 1, 17), 2, 18), 3, 19)
}

// Emit NEON 4x4 IDCT clamp-and-store ([sp+0,32,64,96] -> [x0], stride x1, 4x str-s).
// local
func xaR5aIdctSt4(acc any) any {
	b0 := xaR5aTrn4x4(
		func() any {
			__th_1 := acc
			__th_2 := alCons([]any{alSym("ldr-q"), 0, 31, 0}, __th_1)
			__th_3 := alCons([]any{alSym("ldr-q"), 1, 31, 32}, __th_2)
			__th_4 := alCons([]any{alSym("ldr-q"), 2, 31, 64}, __th_3)
			return alCons([]any{alSym("ldr-q"), 3, 31, 96}, __th_4)
		}(),
		0,
		1,
		2,
		3,
		4,
		5,
		6,
		7,
	)
	r4 := func(a any, vr any) any {
		__th_1 := a
		__th_2 := alCons([]any{alSym("v-add"), alSym("s4"), vr, vr, 27}, __th_1)
		__th_3 := alCons(xaR4aR2(241256448, 20, vr), __th_2)
		__th_4 := alCons(xaR4aR2(773924864, 20, 20), __th_3)
		__th_5 := alCons([]any{alSym("raw-u32"), 3170893844}, __th_4)
		return alCons([]any{alSym("add-r"), 0, 0, 1}, __th_5)
	}
	return r4(r4(r4(r4(b0, 0), 1), 2), 3)
}

// Emit NEON 8x8 u8 block load - 128 + transpose into [sp+256..511] (replaces 64-iter scalar load loop in flt 15!).
// local
func xaR5aJencLd8x8Neon(acc any) any {
	half := func(a any, dst0 any, dst4 any) any {
		a0 := func() any {
			__th_1 := a
			__th_2 := alCons([]any{alSym("ldr-d"), 0, 6, 0}, __th_1)
			__th_3 := alCons([]any{alSym("add-r"), 6, 6, 8}, __th_2)
			__th_4 := alCons([]any{alSym("ldr-d"), 1, 6, 0}, __th_3)
			__th_5 := alCons([]any{alSym("add-r"), 6, 6, 8}, __th_4)
			__th_6 := alCons([]any{alSym("ldr-d"), 2, 6, 0}, __th_5)
			__th_7 := alCons([]any{alSym("add-r"), 6, 6, 8}, __th_6)
			__th_8 := alCons([]any{alSym("ldr-d"), 3, 6, 0}, __th_7)
			__th_9 := alCons([]any{alSym("add-r"), 6, 6, 8}, __th_8)
			__th_10 := alCons(xaR4aR2(789095424, 0, 0), __th_9)
			__th_11 := alCons(xaR4aR2(789095424, 1, 1), __th_10)
			__th_12 := alCons(xaR4aR2(789095424, 2, 2), __th_11)
			__th_13 := alCons(xaR4aR2(789095424, 3, 3), __th_12)
			__th_14 := alCons([]any{alSym("v-sub"), alSym("h8"), 0, 0, 26}, __th_13)
			__th_15 := alCons([]any{alSym("v-sub"), alSym("h8"), 1, 1, 26}, __th_14)
			__th_16 := alCons([]any{alSym("v-sub"), alSym("h8"), 2, 2, 26}, __th_15)
			__th_17 := alCons([]any{alSym("v-sub"), alSym("h8"), 3, 3, 26}, __th_16)
			__th_18 := alCons(xaR4aR2(1326490624, 16, 0), __th_17)
			__th_19 := alCons(xaR4aR2(1326490624, 17, 1), __th_18)
			__th_20 := alCons(xaR4aR2(1326490624, 18, 2), __th_19)
			__th_21 := alCons(xaR4aR2(1326490624, 19, 3), __th_20)
			__th_22 := alCons(xaR4aR2(252748800, 0, 0), __th_21)
			__th_23 := alCons(xaR4aR2(252748800, 1, 1), __th_22)
			__th_24 := alCons(xaR4aR2(252748800, 2, 2), __th_23)
			return alCons(xaR4aR2(252748800, 3, 3), __th_24)
		}()
		a1 := xaR5aTrn4x4(a0, 0, 1, 2, 3, 4, 5, 6, 7)
		a2 := xaR5aTrn4x4(a1, 16, 17, 18, 19, 4, 5, 6, 7)
		__th_1 := a2
		__th_2 := alCons([]any{alSym("str-q"), 0, 31, dst0}, __th_1)
		__th_3 := alCons([]any{alSym("str-q"), 1, 31, (dst0 + 32)}, __th_2)
		__th_4 := alCons([]any{alSym("str-q"), 2, 31, (dst0 + 64)}, __th_3)
		__th_5 := alCons([]any{alSym("str-q"), 3, 31, (dst0 + 96)}, __th_4)
		__th_6 := alCons([]any{alSym("str-q"), 16, 31, dst4}, __th_5)
		__th_7 := alCons([]any{alSym("str-q"), 17, 31, (dst4 + 32)}, __th_6)
		__th_8 := alCons([]any{alSym("str-q"), 18, 31, (dst4 + 64)}, __th_7)
		return alCons([]any{alSym("str-q"), 19, 31, (dst4 + 96)}, __th_8)
	}
	return half(half(func() any {
		__th_1 := acc
		__th_2 := alCons([]any{alSym("movz"), 10, 128, 0}, __th_1)
		return alCons(xaR4aR2(1308756992, 26, 10), __th_2)
	}(), 256, 384), 272, 400)
}

// Emit AArch64 NEON `flt 16` Baseline JPEG MCU-row decoder (modes 0..3=4:2:0, 4=4:4:4, 5=4:2:2, 6=Gray, 7..9=4:4:4 scaled).
// local
func xaR5aJdecRowOnto(acc any) any {
	a0 := xaR5aJdecBlkAddr(
		func() any {
			__th_1 := acc
			__th_2 := alCons([]any{alSym("lbl"), ".Lr5a_jdec_row"}, __th_1)
			__th_3 := alCons([]any{alSym("sub-i"), 31, 31, 768}, __th_2)
			__th_4 := alCons([]any{alSym("str-x"), 19, 31, 680}, __th_3)
			__th_5 := alCons([]any{alSym("str-x"), 20, 31, 688}, __th_4)
			__th_6 := alCons([]any{alSym("str-x"), 21, 31, 696}, __th_5)
			__th_7 := alCons([]any{alSym("str-x"), 22, 31, 704}, __th_6)
			__th_8 := alCons([]any{alSym("str-x"), 23, 31, 712}, __th_7)
			__th_9 := alCons([]any{alSym("str-x"), 24, 31, 720}, __th_8)
			__th_10 := alCons([]any{alSym("str-x"), 25, 31, 728}, __th_9)
			__th_11 := alCons([]any{alSym("str-x"), 26, 31, 736}, __th_10)
			__th_12 := alCons([]any{alSym("mov-rr"), 19, 1}, __th_11)
			__th_13 := alCons([]any{alSym("mov-rr"), 20, 2}, __th_12)
			__th_14 := alCons([]any{alSym("mov-rr"), 21, 3}, __th_13)
			__th_15 := alCons([]any{alSym("ubfm"), 0, 15, 0, 3}, __th_14)
			__th_16 := alCons([]any{alSym("str-x"), 0, 31, 744}, __th_15)
			__th_17 := alCons([]any{alSym("ubfm"), 0, 15, 4, 27}, __th_16)
			__th_18 := alCons([]any{alSym("str-x"), 0, 31, 512}, __th_17)
			__th_19 := alCons([]any{alSym("ubfm"), 0, 15, 28, 51}, __th_18)
			__th_20 := alCons([]any{alSym("str-x"), 0, 31, 520}, __th_19)
			__th_21 := alCons([]any{alSym("add-r"), 8, 19, 4}, __th_20)
			__th_22 := alCons([]any{alSym("str-x"), 8, 31, 528}, __th_21)
			__th_23 := alCons([]any{alSym("ldr-x"), 22, 8, 0}, __th_22)
			__th_24 := alCons([]any{alSym("add-r"), 22, 20, 22}, __th_23)
			__th_25 := alCons([]any{alSym("ldr-x"), 24, 8, 8}, __th_24)
			__th_26 := alCons([]any{alSym("ldr-x"), 25, 8, 16}, __th_25)
			__th_27 := alCons([]any{alSym("cbnz"), 25, ".Lr5a_jdi_sh"}, __th_26)
			__th_28 := alCons([]any{alSym("movz"), 24, 0, 0}, __th_27)
			__th_29 := alCons([]any{alSym("b"), ".Lr5a_jdi_dn"}, __th_28)
			__th_30 := alCons([]any{alSym("lbl"), ".Lr5a_jdi_sh"}, __th_29)
			__th_31 := alCons([]any{alSym("movz"), 1, 64, 0}, __th_30)
			__th_32 := alCons([]any{alSym("sub-r"), 1, 1, 25}, __th_31)
			__th_33 := alCons([]any{alSym("lslv"), 24, 24, 1}, __th_32)
			__th_34 := alCons([]any{alSym("lbl"), ".Lr5a_jdi_dn"}, __th_33)
			__th_35 := alCons([]any{alSym("ldr-x"), 0, 8, 24}, __th_34)
			__th_36 := alCons([]any{alSym("str-x"), 0, 31, 592}, __th_35)
			__th_37 := alCons([]any{alSym("ldr-x"), 0, 8, 32}, __th_36)
			__th_38 := alCons([]any{alSym("str-x"), 0, 31, 600}, __th_37)
			__th_39 := alCons([]any{alSym("ldr-x"), 0, 8, 40}, __th_38)
			__th_40 := alCons([]any{alSym("str-x"), 0, 31, 608}, __th_39)
			__th_41 := alCons([]any{alSym("ldr-x"), 0, 8, 56}, __th_40)
			__th_42 := alCons([]any{alSym("add-r"), 0, 20, 0}, __th_41)
			__th_43 := alCons([]any{alSym("str-x"), 0, 31, 536}, __th_42)
			__th_44 := alCons([]any{alSym("sub-i"), 23, 0, 4}, __th_43)
			__th_45 := alCons([]any{alSym("movz"), 26, 0, 0}, __th_44)
			__th_46 := alCons([]any{alSym("lbl"), ".Lr5a_jdm_lp"}, __th_45)
			__th_47 := alCons([]any{alSym("ldr-x"), 1, 31, 520}, __th_46)
			__th_48 := alCons([]any{alSym("cmp-r"), 26, 1}, __th_47)
			__th_49 := alCons([]any{alSym("bcond"), "hs", ".Lr5a_jd_ok"}, __th_48)
			__th_50 := alCons([]any{alSym("str-x"), 22, 31, 544}, __th_49)
			__th_51 := alCons([]any{alSym("str-x"), 24, 31, 552}, __th_50)
			__th_52 := alCons([]any{alSym("str-x"), 25, 31, 560}, __th_51)
			__th_53 := alCons([]any{alSym("ldr-x"), 0, 31, 592}, __th_52)
			__th_54 := alCons([]any{alSym("str-x"), 0, 31, 568}, __th_53)
			__th_55 := alCons([]any{alSym("ldr-x"), 0, 31, 600}, __th_54)
			__th_56 := alCons([]any{alSym("str-x"), 0, 31, 576}, __th_55)
			__th_57 := alCons([]any{alSym("ldr-x"), 0, 31, 608}, __th_56)
			__th_58 := alCons([]any{alSym("str-x"), 0, 31, 584}, __th_57)
			__th_59 := alCons([]any{alSym("movz"), 0, 0, 0}, __th_58)
			return alCons([]any{alSym("str-x"), 0, 31, 616}, __th_59)
		}(),
	)
	a1 := xaR5aJdecHuff(a0)
	a2 := func() any {
		__th_1 := a1
		__th_2 := alCons([]any{alSym("cbnz"), 17, ".Lr5a_jdi_fl"}, __th_1)
		__th_3 := alCons([]any{alSym("ldr-x"), 0, 31, 672}, __th_2)
		__th_4 := alCons([]any{alSym("add-i"), 0, 0, 4}, __th_3)
		__th_5 := alCons([]any{alSym("sbfm"), 0, 0, 3, 63}, __th_4)
		__th_6 := alCons([]any{alSym("add-i"), 0, 0, 128}, __th_5)
		__th_7 := alCons([]any{alSym("cmp-i"), 0, 0}, __th_6)
		__th_8 := alCons([]any{alSym("bcond"), "ge", ".Lr5a_jdc_lo"}, __th_7)
		__th_9 := alCons([]any{alSym("movz"), 0, 0, 0}, __th_8)
		__th_10 := alCons([]any{alSym("lbl"), ".Lr5a_jdc_lo"}, __th_9)
		__th_11 := alCons([]any{alSym("cmp-i"), 0, 255}, __th_10)
		__th_12 := alCons([]any{alSym("bcond"), "le", ".Lr5a_jdc_hi"}, __th_11)
		__th_13 := alCons([]any{alSym("movz"), 0, 255, 0}, __th_12)
		__th_14 := alCons([]any{alSym("lbl"), ".Lr5a_jdc_hi"}, __th_13)
		__th_15 := alCons(xaR4aR2(1308691456, 0, 0), __th_14)
		__th_16 := alCons([]any{alSym("ldr-x"), 6, 31, 632}, __th_15)
		__th_17 := alCons([]any{alSym("ldr-x"), 1, 31, 640}, __th_16)
		__th_18 := alCons([]any{alSym("ldr-x"), 7, 31, 752}, __th_17)
		__th_19 := alCons([]any{alSym("cmp-i"), 7, 1}, __th_18)
		__th_20 := alCons([]any{alSym("bcond"), "ne", ".Lr5a_jdc_s2"}, __th_19)
		__th_21 := alCons([]any{alSym("str-b"), 0, 6, 0}, __th_20)
		__th_22 := alCons([]any{alSym("b"), ".Lr5a_jdb_nx"}, __th_21)
		__th_23 := alCons([]any{alSym("lbl"), ".Lr5a_jdc_s2"}, __th_22)
		__th_24 := alCons([]any{alSym("cmp-i"), 7, 8}, __th_23)
		__th_25 := alCons([]any{alSym("bcond"), "eq", ".Lr5a_jdc_st"}, __th_24)
		__th_26 := alCons([]any{alSym("orr-r-lsl"), 0, 0, 0, 8}, __th_25)
		__th_27 := alCons([]any{alSym("cmp-i"), 7, 2}, __th_26)
		__th_28 := alCons([]any{alSym("bcond"), "ne", ".Lr5a_jdc_s4"}, __th_27)
		__th_29 := alCons([]any{alSym("str-h"), 0, 6, 0}, __th_28)
		__th_30 := alCons([]any{alSym("add-r"), 6, 6, 1}, __th_29)
		__th_31 := alCons([]any{alSym("str-h"), 0, 6, 0}, __th_30)
		__th_32 := alCons([]any{alSym("b"), ".Lr5a_jdb_nx"}, __th_31)
		__th_33 := alCons([]any{alSym("lbl"), ".Lr5a_jdc_s4"}, __th_32)
		__th_34 := alCons([]any{alSym("orr-r-lsl"), 0, 0, 0, 16}, __th_33)
		__th_35 := alCons([]any{alSym("str-w"), 0, 6, 0}, __th_34)
		__th_36 := alCons([]any{alSym("add-r"), 6, 6, 1}, __th_35)
		__th_37 := alCons([]any{alSym("str-w"), 0, 6, 0}, __th_36)
		__th_38 := alCons([]any{alSym("add-r"), 6, 6, 1}, __th_37)
		__th_39 := alCons([]any{alSym("str-w"), 0, 6, 0}, __th_38)
		__th_40 := alCons([]any{alSym("add-r"), 6, 6, 1}, __th_39)
		__th_41 := alCons([]any{alSym("str-w"), 0, 6, 0}, __th_40)
		__th_42 := alCons([]any{alSym("b"), ".Lr5a_jdb_nx"}, __th_41)
		__th_43 := alCons([]any{alSym("lbl"), ".Lr5a_jdc_st"}, __th_42)
		__th_44 := alCons([]any{alSym("str-d"), 0, 6, 0}, __th_43)
		__th_45 := alCons([]any{alSym("add-r"), 6, 6, 1}, __th_44)
		__th_46 := alCons([]any{alSym("sub-i"), 7, 7, 1}, __th_45)
		__th_47 := alCons([]any{alSym("cbnz"), 7, ".Lr5a_jdc_st"}, __th_46)
		__th_48 := alCons([]any{alSym("b"), ".Lr5a_jdb_nx"}, __th_47)
		__th_49 := alCons([]any{alSym("lbl"), ".Lr5a_jdi_fl"}, __th_48)
		__th_50 := alCons([]any{alSym("ldr-x"), 0, 31, 672}, __th_49)
		__th_51 := alCons([]any{alSym("add-i"), 11, 0, 1024}, __th_50)
		__th_52 := alCons([]any{alSym("cmp-i"), 11, 2047}, __th_51)
		__th_53 := alCons([]any{alSym("bcond"), "hi", ".Lr5a_jd_rb"}, __th_52)
		__th_54 := alCons([]any{alSym("ldr-x"), 7, 31, 752}, __th_53)
		__th_55 := alCons([]any{alSym("cmp-i"), 7, 4}, __th_54)
		__th_56 := alCons([]any{alSym("bcond"), "eq", ".Lr5a_jdi_4"}, __th_55)
		__th_57 := alCons([]any{alSym("cmp-i"), 7, 2}, __th_56)
		return alCons([]any{alSym("bcond"), "eq", ".Lr5a_jdi_2"}, __th_57)
	}()
	a3 := xaR5aIdct2PassOnto(
		func() any {
			__th_1 := xaR5aIdct4PassOnto(
				func() any {
					__th_1 := xaR5aIdctPassOnto(a2, ".Lr5a_jip1", 256, 0, 1024, 11)
					__th_2 := alCons([]any{alSym("b"), ".Lr5a_jitr0"}, __th_1)
					return alCons([]any{alSym("lbl"), ".Lr5a_jdi_4"}, __th_2)
				}(),
				".Lr5a_j4p1",
				32,
				2048,
				12,
			)
			__th_2 := alCons([]any{alSym("b"), ".Lr5a_jitr0"}, __th_1)
			return alCons([]any{alSym("lbl"), ".Lr5a_jdi_2"}, __th_2)
		}(),
		".Lr5a_j2p1",
		32,
		4096,
		13,
	)
	a4 := xaR5aTrnQuad(
		xaR5aTrnQuad(
			func() any {
				__th_1 := xaR5aTrnQuad(
					xaR5aTrnQuad(
						func() any {
							__th_1 := a3
							__th_2 := alCons([]any{alSym("lbl"), ".Lr5a_jitr0"}, __th_1)
							return alCons([]any{alSym("ldr-x"), 14, 31, 752}, __th_2)
						}(),
						0,
						256,
					),
					16,
					384,
				)
				__th_2 := alCons([]any{alSym("cmp-i"), 14, 4}, __th_1)
				__th_3 := alCons([]any{alSym("bcond"), "eq", ".Lr5a_jdi_4b"}, __th_2)
				__th_4 := alCons([]any{alSym("cmp-i"), 14, 2}, __th_3)
				return alCons([]any{alSym("bcond"), "eq", ".Lr5a_jdi_2b"}, __th_4)
			}(),
			128,
			272,
		),
		144,
		400,
	)
	a5 := xaR5aIdct2PassOnto(
		func() any {
			__th_1 := xaR5aIdct4PassOnto(
				func() any {
					__th_1 := xaR5aIdctPassOnto(a4, ".Lr5a_jip2", 256, 0, 131072, 18)
					__th_2 := alCons([]any{alSym("b"), ".Lr5a_jist0"}, __th_1)
					return alCons([]any{alSym("lbl"), ".Lr5a_jdi_4b"}, __th_2)
				}(),
				".Lr5a_j4p2",
				16,
				262144,
				19,
			)
			__th_2 := alCons([]any{alSym("b"), ".Lr5a_jist0"}, __th_1)
			return alCons([]any{alSym("lbl"), ".Lr5a_jdi_2b"}, __th_2)
		}(),
		".Lr5a_j2p2",
		16,
		524288,
		20,
	)
	__th_1 := func() any {
		__th_1 := xaR5aIdctSt8Half(
			xaR5aIdctSt8Half(
				func() any {
					__th_1 := a5
					__th_2 := alCons([]any{alSym("lbl"), ".Lr5a_jist0"}, __th_1)
					__th_3 := xaR5aDupS4(27, 128, __th_2)
					__th_4 := alCons([]any{alSym("ldr-x"), 0, 31, 632}, __th_3)
					__th_5 := alCons([]any{alSym("ldr-x"), 1, 31, 640}, __th_4)
					__th_6 := alCons([]any{alSym("ldr-x"), 14, 31, 752}, __th_5)
					__th_7 := alCons([]any{alSym("cmp-i"), 14, 4}, __th_6)
					__th_8 := alCons([]any{alSym("bcond"), "eq", ".Lr5a_jist4"}, __th_7)
					__th_9 := alCons([]any{alSym("cmp-i"), 14, 2}, __th_8)
					return alCons([]any{alSym("bcond"), "eq", ".Lr5a_jist2"}, __th_9)
				}(),
				0,
			),
			16,
		)
		__th_2 := alCons([]any{alSym("b"), ".Lr5a_jdb_nx"}, __th_1)
		return alCons([]any{alSym("lbl"), ".Lr5a_jist4"}, __th_2)
	}()
	__th_2 := xaR5aIdctSt4(__th_1)
	__th_3 := alCons([]any{alSym("b"), ".Lr5a_jdb_nx"}, __th_2)
	__th_4 := alCons([]any{alSym("lbl"), ".Lr5a_jist2"}, __th_3)
	__th_5 := alCons([]any{alSym("ldr-q"), 0, 31, 0}, __th_4)
	__th_6 := alCons([]any{alSym("ldr-q"), 1, 31, 32}, __th_5)
	__th_7 := alCons(xaR4aR3(1317021696, 2, 0, 1), __th_6)
	__th_8 := alCons(xaR4aR3(1317038080, 3, 0, 1), __th_7)
	__th_9 := alCons([]any{alSym("v-add"), alSym("s4"), 2, 2, 27}, __th_8)
	__th_10 := alCons([]any{alSym("v-add"), alSym("s4"), 3, 3, 27}, __th_9)
	__th_11 := alCons(xaR4aR2(241256448, 20, 2), __th_10)
	__th_12 := alCons(xaR4aR2(1314998272, 20, 3), __th_11)
	__th_13 := alCons(xaR4aR2(773924864, 20, 20), __th_12)
	__th_14 := alCons([]any{alSym("str-d"), 20, 31, 0}, __th_13)
	__th_15 := alCons([]any{alSym("ldr-h"), 10, 31, 0}, __th_14)
	__th_16 := alCons([]any{alSym("str-h"), 10, 0, 0}, __th_15)
	__th_17 := alCons([]any{alSym("add-r"), 0, 0, 1}, __th_16)
	__th_18 := alCons([]any{alSym("ldr-h"), 10, 31, 4}, __th_17)
	__th_19 := alCons([]any{alSym("str-h"), 10, 0, 0}, __th_18)
	__th_20 := alCons([]any{alSym("lbl"), ".Lr5a_jdb_nx"}, __th_19)
	__th_21 := alCons([]any{alSym("ldr-x"), 9, 31, 744}, __th_20)
	__th_22 := alCons([]any{alSym("movz"), 0, 6, 0}, __th_21)
	__th_23 := alCons([]any{alSym("cmp-i"), 9, 4}, __th_22)
	__th_24 := alCons([]any{alSym("bcond"), "lo", ".Lr5a_jdb_n2"}, __th_23)
	__th_25 := alCons([]any{alSym("movz"), 0, 3, 0}, __th_24)
	__th_26 := alCons([]any{alSym("cmp-i"), 9, 5}, __th_25)
	__th_27 := alCons([]any{alSym("bcond"), "ne", ".Lr5a_jdb_n1"}, __th_26)
	__th_28 := alCons([]any{alSym("movz"), 0, 4, 0}, __th_27)
	__th_29 := alCons([]any{alSym("b"), ".Lr5a_jdb_n2"}, __th_28)
	__th_30 := alCons([]any{alSym("lbl"), ".Lr5a_jdb_n1"}, __th_29)
	__th_31 := alCons([]any{alSym("cmp-i"), 9, 6}, __th_30)
	__th_32 := alCons([]any{alSym("bcond"), "ne", ".Lr5a_jdb_n2"}, __th_31)
	__th_33 := alCons([]any{alSym("movz"), 0, 1, 0}, __th_32)
	__th_34 := alCons([]any{alSym("lbl"), ".Lr5a_jdb_n2"}, __th_33)
	__th_35 := alCons([]any{alSym("ldr-x"), 7, 31, 616}, __th_34)
	__th_36 := alCons([]any{alSym("add-i"), 7, 7, 1}, __th_35)
	__th_37 := alCons([]any{alSym("str-x"), 7, 31, 616}, __th_36)
	__th_38 := alCons([]any{alSym("cmp-r"), 7, 0}, __th_37)
	__th_39 := alCons([]any{alSym("bcond"), "lo", ".Lr5a_jdb_lp"}, __th_38)
	__th_40 := alCons([]any{alSym("add-i"), 26, 26, 1}, __th_39)
	__th_41 := alCons([]any{alSym("b"), ".Lr5a_jdm_lp"}, __th_40)
	__th_42 := alCons([]any{alSym("lbl"), ".Lr5a_jd_rb"}, __th_41)
	__th_43 := alCons([]any{alSym("ldr-x"), 22, 31, 544}, __th_42)
	__th_44 := alCons([]any{alSym("ldr-x"), 24, 31, 552}, __th_43)
	__th_45 := alCons([]any{alSym("ldr-x"), 25, 31, 560}, __th_44)
	__th_46 := alCons([]any{alSym("ldr-x"), 0, 31, 568}, __th_45)
	__th_47 := alCons([]any{alSym("str-x"), 0, 31, 592}, __th_46)
	__th_48 := alCons([]any{alSym("ldr-x"), 0, 31, 576}, __th_47)
	__th_49 := alCons([]any{alSym("str-x"), 0, 31, 600}, __th_48)
	__th_50 := alCons([]any{alSym("ldr-x"), 0, 31, 584}, __th_49)
	__th_51 := alCons([]any{alSym("str-x"), 0, 31, 608}, __th_50)
	__th_52 := alCons([]any{alSym("movz"), 7, 1, 0}, __th_51)
	__th_53 := alCons([]any{alSym("b"), ".Lr5a_jd_fn"}, __th_52)
	__th_54 := alCons([]any{alSym("lbl"), ".Lr5a_jd_ok"}, __th_53)
	__th_55 := alCons([]any{alSym("movz"), 7, 0, 0}, __th_54)
	__th_56 := alCons([]any{alSym("lbl"), ".Lr5a_jd_fn"}, __th_55)
	__th_57 := alCons([]any{alSym("cbnz"), 25, ".Lr5a_jdo_sh"}, __th_56)
	__th_58 := alCons([]any{alSym("movz"), 24, 0, 0}, __th_57)
	__th_59 := alCons([]any{alSym("b"), ".Lr5a_jdo_dn"}, __th_58)
	__th_60 := alCons([]any{alSym("lbl"), ".Lr5a_jdo_sh"}, __th_59)
	__th_61 := alCons([]any{alSym("movz"), 1, 64, 0}, __th_60)
	__th_62 := alCons([]any{alSym("sub-r"), 1, 1, 25}, __th_61)
	__th_63 := alCons([]any{alSym("lsrv"), 24, 24, 1}, __th_62)
	__th_64 := alCons([]any{alSym("lbl"), ".Lr5a_jdo_dn"}, __th_63)
	__th_65 := alCons([]any{alSym("ldr-x"), 8, 31, 528}, __th_64)
	__th_66 := alCons([]any{alSym("sub-r"), 22, 22, 20}, __th_65)
	__th_67 := alCons([]any{alSym("str-x"), 22, 8, 0}, __th_66)
	__th_68 := alCons([]any{alSym("str-x"), 24, 8, 8}, __th_67)
	__th_69 := alCons([]any{alSym("str-x"), 25, 8, 16}, __th_68)
	__th_70 := alCons([]any{alSym("ldr-x"), 0, 31, 592}, __th_69)
	__th_71 := alCons([]any{alSym("str-x"), 0, 8, 24}, __th_70)
	__th_72 := alCons([]any{alSym("ldr-x"), 0, 31, 600}, __th_71)
	__th_73 := alCons([]any{alSym("str-x"), 0, 8, 32}, __th_72)
	__th_74 := alCons([]any{alSym("ldr-x"), 0, 31, 608}, __th_73)
	__th_75 := alCons([]any{alSym("str-x"), 0, 8, 40}, __th_74)
	__th_76 := alCons([]any{alSym("str-x"), 26, 8, 48}, __th_75)
	__th_77 := alCons([]any{alSym("str-x"), 7, 8, 56}, __th_76)
	__th_78 := alCons([]any{alSym("ldr-x"), 19, 31, 680}, __th_77)
	__th_79 := alCons([]any{alSym("ldr-x"), 20, 31, 688}, __th_78)
	__th_80 := alCons([]any{alSym("ldr-x"), 21, 31, 696}, __th_79)
	__th_81 := alCons([]any{alSym("ldr-x"), 22, 31, 704}, __th_80)
	__th_82 := alCons([]any{alSym("ldr-x"), 23, 31, 712}, __th_81)
	__th_83 := alCons([]any{alSym("ldr-x"), 24, 31, 720}, __th_82)
	__th_84 := alCons([]any{alSym("ldr-x"), 25, 31, 728}, __th_83)
	__th_85 := alCons([]any{alSym("ldr-x"), 26, 31, 736}, __th_84)
	__th_86 := alCons([]any{alSym("add-i"), 31, 31, 768}, __th_85)
	__th_87 := alCons([]any{alSym("movz"), 0, 1, 0}, __th_86)
	return alCons([]any{alSym("b"), ".Lr5a_jd_r"}, __th_87)
}

// Emit inline NEON 16x16 RGB24 -> 384B L1 stack [sp+640..1023] (Y[256]|Cb[64]|Cr[64]) for flt 15 mode=11.
// local
func xaR5aJencRgb16(acc any) any {
	__th_1 := acc
	__th_2 := xaR5aHoistRgbYcc(__th_1)
	__th_3 := alCons([]any{alSym("add-r-lsl"), 6, 26, 26, 1}, __th_2)
	__th_4 := alCons([]any{alSym("add-r-lsl"), 6, 20, 6, 4}, __th_3)
	__th_5 := alCons([]any{alSym("ldr-x"), 8, 31, 1032}, __th_4)
	__th_6 := alCons([]any{alSym("add-i"), 9, 31, 640}, __th_5)
	__th_7 := alCons([]any{alSym("add-i"), 10, 31, 896}, __th_6)
	__th_8 := alCons([]any{alSym("add-i"), 11, 31, 960}, __th_7)
	__th_9 := alCons([]any{alSym("movz"), 12, 8, 0}, __th_8)
	__th_10 := alCons([]any{alSym("lbl"), ".Lr5a_r16lp"}, __th_9)
	__th_11 := alCons([]any{alSym("raw-u32"), 1279279296}, __th_10)
	__th_12 := xaR5aYccRow8(nil, 16, __th_11)
	__th_13 := xaR5aYccRow8(true, 16, __th_12)
	__th_14 := alCons([]any{alSym("str-q"), 6, 9, 0}, __th_13)
	__th_15 := alCons([]any{alSym("str-q"), 7, 31, 0}, __th_14)
	__th_16 := alCons([]any{alSym("add-r"), 6, 6, 8}, __th_15)
	__th_17 := alCons([]any{alSym("raw-u32"), 1279279296}, __th_16)
	__th_18 := xaR5aYccRow8(nil, 48, __th_17)
	__th_19 := xaR5aYccRow8(true, 48, __th_18)
	__th_20 := alCons([]any{alSym("str-q"), 6, 9, 16}, __th_19)
	__th_21 := alCons([]any{alSym("str-q"), 7, 31, 32}, __th_20)
	__th_22 := alCons([]any{alSym("add-r"), 6, 6, 8}, __th_21)
	__th_23 := alCons([]any{alSym("add-i"), 9, 9, 32}, __th_22)
	__th_24 := alCons([]any{alSym("movz"), 13, 0, 0}, __th_23)
	__th_25 := alCons([]any{alSym("lbl"), ".Lr5a_r16c"}, __th_24)
	__th_26 := alCons([]any{alSym("add-i"), 14, 31, 0}, __th_25)
	__th_27 := alCons([]any{alSym("add-r-lsl"), 14, 14, 13, 1}, __th_26)
	__th_28 := alCons([]any{alSym("ldr-b"), 0, 14, 0}, __th_27)
	__th_29 := alCons([]any{alSym("ldr-b"), 1, 14, 1}, __th_28)
	__th_30 := alCons([]any{alSym("add-r"), 0, 0, 1}, __th_29)
	__th_31 := alCons([]any{alSym("ldr-b"), 1, 14, 32}, __th_30)
	__th_32 := alCons([]any{alSym("add-r"), 0, 0, 1}, __th_31)
	__th_33 := alCons([]any{alSym("ldr-b"), 1, 14, 33}, __th_32)
	__th_34 := alCons([]any{alSym("add-r"), 0, 0, 1}, __th_33)
	__th_35 := alCons([]any{alSym("ubfm"), 1, 13, 0, 0}, __th_34)
	__th_36 := alCons([]any{alSym("add-i"), 1, 1, 1}, __th_35)
	__th_37 := alCons([]any{alSym("add-r"), 0, 0, 1}, __th_36)
	__th_38 := alCons([]any{alSym("ubfm"), 0, 0, 2, 63}, __th_37)
	__th_39 := alCons([]any{alSym("str-rb"), 0, 10, 13, 0}, __th_38)
	__th_40 := alCons([]any{alSym("ldr-b"), 0, 14, 16}, __th_39)
	__th_41 := alCons([]any{alSym("ldr-b"), 1, 14, 17}, __th_40)
	__th_42 := alCons([]any{alSym("add-r"), 0, 0, 1}, __th_41)
	__th_43 := alCons([]any{alSym("ldr-b"), 1, 14, 48}, __th_42)
	__th_44 := alCons([]any{alSym("add-r"), 0, 0, 1}, __th_43)
	__th_45 := alCons([]any{alSym("ldr-b"), 1, 14, 49}, __th_44)
	__th_46 := alCons([]any{alSym("add-r"), 0, 0, 1}, __th_45)
	__th_47 := alCons([]any{alSym("ubfm"), 1, 13, 0, 0}, __th_46)
	__th_48 := alCons([]any{alSym("add-i"), 1, 1, 1}, __th_47)
	__th_49 := alCons([]any{alSym("add-r"), 0, 0, 1}, __th_48)
	__th_50 := alCons([]any{alSym("ubfm"), 0, 0, 2, 63}, __th_49)
	__th_51 := alCons([]any{alSym("str-rb"), 0, 11, 13, 0}, __th_50)
	__th_52 := alCons([]any{alSym("add-i"), 13, 13, 1}, __th_51)
	__th_53 := alCons([]any{alSym("cmp-i"), 13, 8}, __th_52)
	__th_54 := alCons([]any{alSym("bcond"), "lo", ".Lr5a_r16c"}, __th_53)
	__th_55 := alCons([]any{alSym("add-i"), 10, 10, 8}, __th_54)
	__th_56 := alCons([]any{alSym("add-i"), 11, 11, 8}, __th_55)
	__th_57 := alCons([]any{alSym("sub-i"), 12, 12, 1}, __th_56)
	__th_58 := alCons([]any{alSym("cbnz"), 12, ".Lr5a_r16lp"}, __th_57)
	return alCons([]any{alSym("b"), ".Lr5a_je_nrgb"}, __th_58)
}

// Emit inline NEON 8x8 RGB24 -> 192B L1 stack [sp+640..831] (Y[64]|Cb[64]|Cr[64]) for flt 15 mode=13 (exact 24B/row ld3!).
// local
func xaR5aJencRgb8(acc any) any {
	__th_1 := acc
	__th_2 := alCons([]any{alSym("lbl"), ".Lr5a_je_rgb8"}, __th_1)
	__th_3 := xaR5aHoistRgbYcc(__th_2)
	__th_4 := alCons([]any{alSym("add-r-lsl"), 6, 26, 26, 1}, __th_3)
	__th_5 := alCons([]any{alSym("add-r-lsl"), 6, 20, 6, 3}, __th_4)
	__th_6 := alCons([]any{alSym("ldr-x"), 8, 31, 1032}, __th_5)
	__th_7 := alCons([]any{alSym("add-i"), 9, 31, 640}, __th_6)
	__th_8 := alCons([]any{alSym("add-i"), 10, 31, 704}, __th_7)
	__th_9 := alCons([]any{alSym("add-i"), 11, 31, 768}, __th_8)
	__th_10 := alCons([]any{alSym("movz"), 12, 8, 0}, __th_9)
	__th_11 := alCons([]any{alSym("lbl"), ".Lr5a_r8lp"}, __th_10)
	__th_12 := alCons([]any{alSym("raw-u32"), 205537472}, __th_11)
	__th_13 := alCons(xaR4aR2(789095424, 3, 0), __th_12)
	__th_14 := alCons(xaR4aR2(789095424, 4, 1), __th_13)
	__th_15 := alCons(xaR4aR2(789095424, 5, 2), __th_14)
	__th_16 := xaR5aYcc4Half(nil, __th_15)
	__th_17 := xaR5aYcc4Half(true, __th_16)
	__th_18 := alCons(xaR4aR2(773924864, 6, 28), __th_17)
	__th_19 := alCons([]any{alSym("str-d"), 6, 9, 0}, __th_18)
	__th_20 := alCons(xaR4aR2(773924864, 7, 29), __th_19)
	__th_21 := alCons([]any{alSym("str-d"), 7, 10, 0}, __th_20)
	__th_22 := alCons(xaR4aR2(773924864, 3, 30), __th_21)
	__th_23 := alCons([]any{alSym("str-d"), 3, 11, 0}, __th_22)
	__th_24 := alCons([]any{alSym("add-r"), 6, 6, 8}, __th_23)
	__th_25 := alCons([]any{alSym("add-i"), 9, 9, 8}, __th_24)
	__th_26 := alCons([]any{alSym("add-i"), 10, 10, 8}, __th_25)
	__th_27 := alCons([]any{alSym("add-i"), 11, 11, 8}, __th_26)
	__th_28 := alCons([]any{alSym("sub-i"), 12, 12, 1}, __th_27)
	__th_29 := alCons([]any{alSym("cbnz"), 12, ".Lr5a_r8lp"}, __th_28)
	return alCons([]any{alSym("b"), ".Lr5a_je_nrgb"}, __th_29)
}

// Emit 4-wide NEON quantization + early-exit zigzag scatter for 64 FDCT s32 coeffs at [sp+0..255] -> [sp+512..639] + x27.
// local
func xaR5aJencQuantNeon(acc any) any {
	__th_1 := acc
	__th_2 := alCons([]any{alSym("ldr-x"), 0, 31, 1064}, __th_1)
	__th_3 := alCons([]any{alSym("mov-rr"), 10, 21}, __th_2)
	__th_4 := alCons([]any{alSym("cbz"), 0, ".Lr5a_jeq_y"}, __th_3)
	__th_5 := alCons([]any{alSym("add-i"), 10, 10, 384}, __th_4)
	__th_6 := alCons([]any{alSym("lbl"), ".Lr5a_jeq_y"}, __th_5)
	__th_7 := alCons([]any{alSym("add-i"), 8, 21, 1600}, __th_6)
	__th_8 := alCons([]any{alSym("add-i"), 9, 31, 512}, __th_7)
	__th_9 := alCons([]any{alSym("add-i"), 7, 31, 0}, __th_8)
	__th_10 := alCons([]any{alSym("movz"), 15, 1, 0}, __th_9)
	__th_11 := alCons([]any{alSym("movz"), 27, 0, 0}, __th_10)
	__th_12 := alCons([]any{alSym("movz"), 6, 0, 0}, __th_11)
	__th_13 := alCons([]any{alSym("lbl"), ".Lr5a_jeq_lp"}, __th_12)
	__th_14 := alCons([]any{alSym("ldr-q"), 0, 7, 0}, __th_13)
	__th_15 := alCons([]any{alSym("add-r-lsl"), 11, 10, 6, 1}, __th_14)
	__th_16 := alCons([]any{alSym("ldr-d"), 2, 11, 0}, __th_15)
	__th_17 := alCons([]any{alSym("ldr-d"), 3, 11, 128}, __th_16)
	__th_18 := alCons([]any{alSym("ldr-d"), 4, 11, 256}, __th_17)
	__th_19 := alCons(xaR4aR2(789619712, 2, 2), __th_18)
	__th_20 := alCons(xaR4aR2(789619712, 3, 3), __th_19)
	__th_21 := alCons(xaR4aR2(789619712, 4, 4), __th_20)
	__th_22 := alCons([]any{alSym("v-sshr"), alSym("s4"), 5, 0, 31}, __th_21)
	__th_23 := alCons([]any{alSym("v-eor"), alSym("b16"), 1, 0, 5}, __th_22)
	__th_24 := alCons([]any{alSym("v-sub"), alSym("s4"), 1, 1, 5}, __th_23)
	__th_25 := alCons([]any{alSym("v-add"), alSym("s4"), 1, 1, 2}, __th_24)
	__th_26 := alCons([]any{alSym("v-ushr"), alSym("s4"), 1, 1, 1}, __th_25)
	__th_27 := alCons([]any{alSym("v-mul"), alSym("s4"), 1, 1, 3}, __th_26)
	__th_28 := alCons([]any{alSym("v-ushr"), alSym("s4"), 1, 1, 16}, __th_27)
	__th_29 := alCons([]any{alSym("v-mul"), alSym("s4"), 1, 1, 4}, __th_28)
	__th_30 := alCons([]any{alSym("v-ushr"), alSym("s4"), 1, 1, 16}, __th_29)
	__th_31 := alCons([]any{alSym("v-eor"), alSym("b16"), 1, 1, 5}, __th_30)
	__th_32 := alCons([]any{alSym("v-sub"), alSym("s4"), 1, 1, 5}, __th_31)
	__th_33 := alCons(xaR4aR2(241248256, 1, 1), __th_32)
	__th_34 := alCons([]any{alSym("fmov-xd"), 0, 1}, __th_33)
	__th_35 := alCons([]any{alSym("cbz"), 0, ".Lr5a_jeq_nx"}, __th_34)
	__th_36 := alCons([]any{alSym("mov-rr"), 11, 6}, __th_35)
	__th_37 := alCons([]any{alSym("lbl"), ".Lr5a_jeq_sc"}, __th_36)
	__th_38 := alCons([]any{alSym("ubfm"), 1, 0, 0, 15}, __th_37)
	__th_39 := alCons([]any{alSym("cbz"), 1, ".Lr5a_jeq_sn"}, __th_38)
	__th_40 := alCons([]any{alSym("ldr-rb"), 12, 8, 11, 0}, __th_39)
	__th_41 := alCons([]any{alSym("str-rh"), 1, 9, 12, 1}, __th_40)
	__th_42 := alCons([]any{alSym("lslv"), 14, 15, 12}, __th_41)
	__th_43 := alCons([]any{alSym("orr-r"), 27, 27, 14}, __th_42)
	__th_44 := alCons([]any{alSym("lbl"), ".Lr5a_jeq_sn"}, __th_43)
	__th_45 := alCons([]any{alSym("ubfm"), 0, 0, 16, 63}, __th_44)
	__th_46 := alCons([]any{alSym("add-i"), 11, 11, 1}, __th_45)
	__th_47 := alCons([]any{alSym("cbnz"), 0, ".Lr5a_jeq_sc"}, __th_46)
	__th_48 := alCons([]any{alSym("lbl"), ".Lr5a_jeq_nx"}, __th_47)
	__th_49 := alCons([]any{alSym("add-i"), 7, 7, 16}, __th_48)
	__th_50 := alCons([]any{alSym("add-i"), 6, 6, 4}, __th_49)
	__th_51 := alCons([]any{alSym("cmp-i"), 6, 64}, __th_50)
	return alCons([]any{alSym("bcond"), "lo", ".Lr5a_jeq_lp"}, __th_51)
}

// Emit AArch64 Pass-1 Opt-Huffman u32 tokens + histogram increments (modes 4/5/15) with branchless sign-magnitude.
// local
func xaR5aJencTok(acc any) any {
	__th_1 := acc
	__th_2 := alCons([]any{alSym("lbl"), ".Lr5a_je_tok"}, __th_1)
	__th_3 := alCons([]any{alSym("add-i"), 12, 19, 64}, __th_2)
	__th_4 := alCons([]any{alSym("movz"), 0, 0, 0}, __th_3)
	__th_5 := alCons([]any{alSym("ubfm"), 11, 27, 0, 0}, __th_4)
	__th_6 := alCons([]any{alSym("cbz"), 11, ".Lr5a_jt_dcz"}, __th_5)
	__th_7 := alCons([]any{alSym("ldr-h"), 0, 31, 512}, __th_6)
	__th_8 := alCons([]any{alSym("sbfm"), 0, 0, 0, 15}, __th_7)
	__th_9 := alCons([]any{alSym("lbl"), ".Lr5a_jt_dcz"}, __th_8)
	__th_10 := alCons([]any{alSym("ldr-x"), 7, 31, 1064}, __th_9)
	__th_11 := alCons([]any{alSym("add-i"), 11, 31, 1072}, __th_10)
	__th_12 := alCons([]any{alSym("add-r-lsl"), 11, 11, 7, 3}, __th_11)
	__th_13 := alCons([]any{alSym("ldr-x"), 2, 11, 0}, __th_12)
	__th_14 := alCons([]any{alSym("str-x"), 0, 11, 0}, __th_13)
	__th_15 := alCons([]any{alSym("sub-r"), 0, 0, 2}, __th_14)
	__th_16 := alCons([]any{alSym("add-i"), 6, 0, 2047}, __th_15)
	__th_17 := alCons([]any{alSym("cmp-i"), 6, 4094}, __th_16)
	__th_18 := alCons([]any{alSym("bcond"), "hi", ".Lr5a_je_err"}, __th_17)
	__th_19 := alCons([]any{alSym("movz"), 1, 0, 0}, __th_18)
	__th_20 := alCons([]any{alSym("movz"), 2, 0, 0}, __th_19)
	__th_21 := alCons([]any{alSym("cbz"), 0, ".Lr5a_jt_dem"}, __th_20)
	__th_22 := alCons([]any{alSym("sbfm"), 6, 0, 63, 63}, __th_21)
	__th_23 := alCons([]any{alSym("eor-r"), 2, 0, 6}, __th_22)
	__th_24 := alCons([]any{alSym("sub-r"), 2, 2, 6}, __th_23)
	__th_25 := alCons([]any{alSym("clz"), 3, 2}, __th_24)
	__th_26 := alCons([]any{alSym("movz"), 11, 64, 0}, __th_25)
	__th_27 := alCons([]any{alSym("sub-r"), 1, 11, 3}, __th_26)
	__th_28 := alCons([]any{alSym("add-r"), 2, 0, 6}, __th_27)
	__th_29 := alCons([]any{alSym("lslv"), 2, 2, 3}, __th_28)
	__th_30 := alCons([]any{alSym("lsrv"), 2, 2, 3}, __th_29)
	__th_31 := alCons([]any{alSym("lbl"), ".Lr5a_jt_dem"}, __th_30)
	__th_32 := alCons([]any{alSym("movz"), 11, 0, 0}, __th_31)
	__th_33 := alCons([]any{alSym("cbz"), 7, ".Lr5a_jt_db0"}, __th_32)
	__th_34 := alCons([]any{alSym("movz"), 11, 256, 0}, __th_33)
	__th_35 := alCons([]any{alSym("lbl"), ".Lr5a_jt_db0"}, __th_34)
	__th_36 := alCons([]any{alSym("add-r"), 11, 11, 1}, __th_35)
	__th_37 := alCons([]any{alSym("ldr-rw"), 0, 12, 11, 1}, __th_36)
	__th_38 := alCons([]any{alSym("add-i"), 0, 0, 1}, __th_37)
	__th_39 := alCons([]any{alSym("str-rw"), 0, 12, 11, 1}, __th_38)
	__th_40 := alCons([]any{alSym("orr-r-lsl"), 2, 2, 1, 12}, __th_39)
	__th_41 := alCons([]any{alSym("orr-r-lsl"), 2, 2, 11, 16}, __th_40)
	__th_42 := alCons([]any{alSym("str-w"), 2, 22, 0}, __th_41)
	__th_43 := alCons([]any{alSym("add-i"), 22, 22, 4}, __th_42)
	__th_44 := alCons([]any{alSym("movz"), 10, 512, 0}, __th_43)
	__th_45 := alCons([]any{alSym("cbz"), 7, ".Lr5a_jt_ab0"}, __th_44)
	__th_46 := alCons([]any{alSym("movz"), 10, 768, 0}, __th_45)
	__th_47 := alCons([]any{alSym("lbl"), ".Lr5a_jt_ab0"}, __th_46)
	__th_48 := alCons([]any{alSym("ubfm"), 27, 27, 1, 63}, __th_47)
	__th_49 := alCons([]any{alSym("movz"), 13, 0, 0}, __th_48)
	__th_50 := alCons([]any{alSym("cbz"), 27, ".Lr5a_jt_aend"}, __th_49)
	__th_51 := alCons([]any{alSym("lbl"), ".Lr5a_jt_alp"}, __th_50)
	__th_52 := alCons([]any{alSym("rbit"), 8, 27}, __th_51)
	__th_53 := alCons([]any{alSym("clz"), 8, 8}, __th_52)
	__th_54 := alCons([]any{alSym("sub-i"), 11, 27, 1}, __th_53)
	__th_55 := alCons([]any{alSym("and-r"), 27, 27, 11}, __th_54)
	__th_56 := alCons([]any{alSym("sub-r"), 9, 8, 13}, __th_55)
	__th_57 := alCons([]any{alSym("add-i"), 13, 8, 1}, __th_56)
	__th_58 := alCons([]any{alSym("add-i"), 11, 31, 514}, __th_57)
	__th_59 := alCons([]any{alSym("add-r-lsl"), 11, 11, 8, 1}, __th_58)
	__th_60 := alCons([]any{alSym("ldr-h"), 14, 11, 0}, __th_59)
	__th_61 := alCons([]any{alSym("sbfm"), 14, 14, 0, 15}, __th_60)
	__th_62 := alCons([]any{alSym("add-i"), 6, 14, 1023}, __th_61)
	__th_63 := alCons([]any{alSym("cmp-i"), 6, 2046}, __th_62)
	__th_64 := alCons([]any{alSym("bcond"), "hi", ".Lr5a_je_err"}, __th_63)
	__th_65 := alCons([]any{alSym("lbl"), ".Lr5a_jt_zrl"}, __th_64)
	__th_66 := alCons([]any{alSym("cmp-i"), 9, 16}, __th_65)
	__th_67 := alCons([]any{alSym("bcond"), "lo", ".Lr5a_jt_asym"}, __th_66)
	__th_68 := alCons([]any{alSym("sub-i"), 9, 9, 16}, __th_67)
	__th_69 := alCons([]any{alSym("add-i"), 11, 10, 240}, __th_68)
	__th_70 := alCons([]any{alSym("ldr-rw"), 0, 12, 11, 1}, __th_69)
	__th_71 := alCons([]any{alSym("add-i"), 0, 0, 1}, __th_70)
	__th_72 := alCons([]any{alSym("str-rw"), 0, 12, 11, 1}, __th_71)
	__th_73 := alCons([]any{alSym("orr-r-lsl"), 2, 31, 11, 16}, __th_72)
	__th_74 := alCons([]any{alSym("str-w"), 2, 22, 0}, __th_73)
	__th_75 := alCons([]any{alSym("add-i"), 22, 22, 4}, __th_74)
	__th_76 := alCons([]any{alSym("b"), ".Lr5a_jt_zrl"}, __th_75)
	__th_77 := alCons([]any{alSym("lbl"), ".Lr5a_jt_asym"}, __th_76)
	__th_78 := alCons([]any{alSym("sbfm"), 6, 14, 63, 63}, __th_77)
	__th_79 := alCons([]any{alSym("eor-r"), 2, 14, 6}, __th_78)
	__th_80 := alCons([]any{alSym("sub-r"), 2, 2, 6}, __th_79)
	__th_81 := alCons([]any{alSym("clz"), 3, 2}, __th_80)
	__th_82 := alCons([]any{alSym("movz"), 11, 64, 0}, __th_81)
	__th_83 := alCons([]any{alSym("sub-r"), 1, 11, 3}, __th_82)
	__th_84 := alCons([]any{alSym("add-r"), 2, 14, 6}, __th_83)
	__th_85 := alCons([]any{alSym("lslv"), 2, 2, 3}, __th_84)
	__th_86 := alCons([]any{alSym("lsrv"), 2, 2, 3}, __th_85)
	__th_87 := alCons([]any{alSym("orr-r-lsl"), 11, 1, 9, 4}, __th_86)
	__th_88 := alCons([]any{alSym("add-r"), 11, 11, 10}, __th_87)
	__th_89 := alCons([]any{alSym("ldr-rw"), 0, 12, 11, 1}, __th_88)
	__th_90 := alCons([]any{alSym("add-i"), 0, 0, 1}, __th_89)
	__th_91 := alCons([]any{alSym("str-rw"), 0, 12, 11, 1}, __th_90)
	__th_92 := alCons([]any{alSym("orr-r-lsl"), 2, 2, 1, 12}, __th_91)
	__th_93 := alCons([]any{alSym("orr-r-lsl"), 2, 2, 11, 16}, __th_92)
	__th_94 := alCons([]any{alSym("str-w"), 2, 22, 0}, __th_93)
	__th_95 := alCons([]any{alSym("add-i"), 22, 22, 4}, __th_94)
	__th_96 := alCons([]any{alSym("cbnz"), 27, ".Lr5a_jt_alp"}, __th_95)
	__th_97 := alCons([]any{alSym("lbl"), ".Lr5a_jt_aend"}, __th_96)
	__th_98 := alCons([]any{alSym("cmp-i"), 13, 63}, __th_97)
	__th_99 := alCons([]any{alSym("bcond"), "ge", ".Lr5a_je_bdn"}, __th_98)
	__th_100 := alCons([]any{alSym("ldr-rw"), 0, 12, 10, 1}, __th_99)
	__th_101 := alCons([]any{alSym("add-i"), 0, 0, 1}, __th_100)
	__th_102 := alCons([]any{alSym("str-rw"), 0, 12, 10, 1}, __th_101)
	__th_103 := alCons([]any{alSym("orr-r-lsl"), 2, 31, 10, 16}, __th_102)
	__th_104 := alCons([]any{alSym("str-w"), 2, 22, 0}, __th_103)
	return alCons([]any{alSym("add-i"), 22, 22, 4}, __th_104)
}

// Emit AArch64 NEON `flt 15 mode=0/1/4/5/11/12/13/15` fused JPEG fast & opt encoder (Gray8, Y420, RGB24->Y420, Y444).
// local
func xaR5aJencRowOnto(acc any) any {
	a0 := func() any {
		__th_1 := acc
		__th_2 := alCons([]any{alSym("lbl"), ".Lr5a_jenc_row"}, __th_1)
		__th_3 := alCons([]any{alSym("sub-i"), 31, 31, 1216}, __th_2)
		__th_4 := alCons([]any{alSym("str-x"), 19, 31, 1120}, __th_3)
		__th_5 := alCons([]any{alSym("str-x"), 20, 31, 1128}, __th_4)
		__th_6 := alCons([]any{alSym("str-x"), 21, 31, 1136}, __th_5)
		__th_7 := alCons([]any{alSym("str-x"), 22, 31, 1144}, __th_6)
		__th_8 := alCons([]any{alSym("str-x"), 23, 31, 1152}, __th_7)
		__th_9 := alCons([]any{alSym("str-x"), 24, 31, 1160}, __th_8)
		__th_10 := alCons([]any{alSym("str-x"), 25, 31, 1168}, __th_9)
		__th_11 := alCons([]any{alSym("str-x"), 26, 31, 1176}, __th_10)
		__th_12 := alCons([]any{alSym("str-x"), 27, 31, 1184}, __th_11)
		__th_13 := alCons([]any{alSym("mov-rr"), 19, 1}, __th_12)
		__th_14 := alCons([]any{alSym("mov-rr"), 20, 2}, __th_13)
		__th_15 := alCons([]any{alSym("mov-rr"), 21, 3}, __th_14)
		__th_16 := alCons([]any{alSym("str-x"), 5, 31, 1024}, __th_15)
		__th_17 := alCons([]any{alSym("ubfm"), 0, 15, 4, 27}, __th_16)
		__th_18 := alCons([]any{alSym("str-x"), 0, 31, 1032}, __th_17)
		__th_19 := alCons([]any{alSym("str-x"), 4, 31, 1040}, __th_18)
		__th_20 := alCons([]any{alSym("ldr-w"), 22, 19, 0}, __th_19)
		__th_21 := alCons([]any{alSym("add-r"), 22, 19, 22}, __th_20)
		__th_22 := alCons([]any{alSym("ldr-w"), 23, 19, 4}, __th_21)
		__th_23 := alCons([]any{alSym("add-r"), 23, 19, 23}, __th_22)
		__th_24 := alCons([]any{alSym("movz"), 0, 0, 0}, __th_23)
		__th_25 := alCons([]any{alSym("cmp-i"), 5, 4}, __th_24)
		__th_26 := alCons([]any{alSym("bcond"), "eq", ".Lr5a_je_io"}, __th_25)
		__th_27 := alCons([]any{alSym("cmp-i"), 5, 5}, __th_26)
		__th_28 := alCons([]any{alSym("bcond"), "eq", ".Lr5a_je_io"}, __th_27)
		__th_29 := alCons([]any{alSym("cmp-i"), 5, 15}, __th_28)
		__th_30 := alCons([]any{alSym("bcond"), "ne", ".Lr5a_je_nf"}, __th_29)
		__th_31 := alCons([]any{alSym("lbl"), ".Lr5a_je_io"}, __th_30)
		__th_32 := alCons([]any{alSym("movz"), 0, 1, 0}, __th_31)
		__th_33 := alCons([]any{alSym("sub-i"), 23, 23, 1600}, __th_32)
		__th_34 := alCons([]any{alSym("b"), ".Lr5a_je_rs"}, __th_33)
		__th_35 := alCons([]any{alSym("lbl"), ".Lr5a_je_nf"}, __th_34)
		__th_36 := alCons([]any{alSym("sub-i"), 23, 23, 3072}, __th_35)
		__th_37 := alCons([]any{alSym("lbl"), ".Lr5a_je_rs"}, __th_36)
		__th_38 := alCons([]any{alSym("str-x"), 0, 31, 1048}, __th_37)
		__th_39 := alCons([]any{alSym("ldur-x"), 24, 19, 12}, __th_38)
		__th_40 := alCons([]any{alSym("ldr-w"), 25, 19, 20}, __th_39)
		__th_41 := alCons([]any{alSym("ldr-w"), 0, 19, 28}, __th_40)
		__th_42 := alCons([]any{alSym("sub-i"), 0, 0, 2048}, __th_41)
		__th_43 := alCons([]any{alSym("str-x"), 0, 31, 1072}, __th_42)
		__th_44 := alCons([]any{alSym("ldr-w"), 0, 19, 32}, __th_43)
		__th_45 := alCons([]any{alSym("sub-i"), 0, 0, 2048}, __th_44)
		__th_46 := alCons([]any{alSym("str-x"), 0, 31, 1080}, __th_45)
		__th_47 := alCons([]any{alSym("ldr-w"), 0, 19, 36}, __th_46)
		__th_48 := alCons([]any{alSym("sub-i"), 0, 0, 2048}, __th_47)
		__th_49 := alCons([]any{alSym("str-x"), 0, 31, 1088}, __th_48)
		__th_50 := alCons([]any{alSym("movz"), 26, 0, 0}, __th_49)
		__th_51 := alCons([]any{alSym("lbl"), ".Lr5a_jem_lp"}, __th_50)
		__th_52 := alCons([]any{alSym("ldr-x"), 0, 31, 1040}, __th_51)
		__th_53 := alCons([]any{alSym("cmp-r"), 26, 0}, __th_52)
		__th_54 := alCons([]any{alSym("bcond"), "hs", ".Lr5a_je_dn"}, __th_53)
		__th_55 := alCons([]any{alSym("cmp-r"), 22, 23}, __th_54)
		__th_56 := alCons([]any{alSym("bcond"), "hi", ".Lr5a_je_dn"}, __th_55)
		__th_57 := alCons([]any{alSym("ldr-x"), 0, 31, 1024}, __th_56)
		__th_58 := alCons([]any{alSym("cmp-i"), 0, 13}, __th_57)
		__th_59 := alCons([]any{alSym("bcond"), "eq", ".Lr5a_je_rgb8"}, __th_58)
		__th_60 := alCons([]any{alSym("cmp-i"), 0, 11}, __th_59)
		__th_61 := alCons([]any{alSym("bcond"), "eq", ".Lr5a_je_r16g"}, __th_60)
		__th_62 := alCons([]any{alSym("cmp-i"), 0, 15}, __th_61)
		__th_63 := alCons([]any{alSym("bcond"), "ne", ".Lr5a_je_nrgb"}, __th_62)
		return alCons([]any{alSym("lbl"), ".Lr5a_je_r16g"}, __th_63)
	}()
	a1 := func() any {
		__th_1 := xaR5aJencRgb8(xaR5aJencRgb16(a0))
		__th_2 := alCons([]any{alSym("lbl"), ".Lr5a_je_nrgb"}, __th_1)
		__th_3 := alCons([]any{alSym("movz"), 0, 0, 0}, __th_2)
		__th_4 := alCons([]any{alSym("str-x"), 0, 31, 1056}, __th_3)
		__th_5 := alCons([]any{alSym("lbl"), ".Lr5a_jeb_lp"}, __th_4)
		__th_6 := alCons([]any{alSym("ldr-x"), 5, 31, 1024}, __th_5)
		__th_7 := alCons([]any{alSym("ldr-x"), 7, 31, 1056}, __th_6)
		__th_8 := alCons([]any{alSym("cbz"), 5, ".Lr5a_jeb_g"}, __th_7)
		__th_9 := alCons([]any{alSym("cmp-i"), 5, 4}, __th_8)
		__th_10 := alCons([]any{alSym("bcond"), "ne", ".Lr5a_jeb_y4"}, __th_9)
		__th_11 := alCons([]any{alSym("lbl"), ".Lr5a_jeb_g"}, __th_10)
		__th_12 := alCons([]any{alSym("add-r-lsl"), 6, 20, 26, 3}, __th_11)
		__th_13 := alCons([]any{alSym("ldr-x"), 8, 31, 1032}, __th_12)
		__th_14 := alCons([]any{alSym("movz"), 0, 0, 0}, __th_13)
		__th_15 := alCons([]any{alSym("str-x"), 0, 31, 1064}, __th_14)
		__th_16 := alCons([]any{alSym("b"), ".Lr5a_jeb_ld"}, __th_15)
		__th_17 := alCons([]any{alSym("lbl"), ".Lr5a_jeb_y4"}, __th_16)
		__th_18 := alCons([]any{alSym("cmp-i"), 5, 12}, __th_17)
		__th_19 := alCons([]any{alSym("bcond"), "eq", ".Lr5a_jeb_s2"}, __th_18)
		__th_20 := alCons([]any{alSym("cmp-i"), 5, 13}, __th_19)
		__th_21 := alCons([]any{alSym("bcond"), "eq", ".Lr5a_jeb_r8"}, __th_20)
		__th_22 := alCons([]any{alSym("cmp-i"), 5, 11}, __th_21)
		__th_23 := alCons([]any{alSym("bcond"), "eq", ".Lr5a_jeb_r16"}, __th_22)
		__th_24 := alCons([]any{alSym("cmp-i"), 5, 15}, __th_23)
		__th_25 := alCons([]any{alSym("bcond"), "eq", ".Lr5a_jeb_r16"}, __th_24)
		__th_26 := alCons([]any{alSym("ldr-x"), 8, 31, 1032}, __th_25)
		__th_27 := alCons([]any{alSym("cmp-i"), 7, 4}, __th_26)
		__th_28 := alCons([]any{alSym("bcond"), "hs", ".Lr5a_jeb_s1c"}, __th_27)
		__th_29 := alCons([]any{alSym("add-r-lsl"), 6, 20, 26, 4}, __th_28)
		__th_30 := alCons([]any{alSym("ubfm"), 0, 7, 0, 0}, __th_29)
		__th_31 := alCons([]any{alSym("add-r-lsl"), 6, 6, 0, 3}, __th_30)
		__th_32 := alCons([]any{alSym("cmp-i"), 7, 2}, __th_31)
		__th_33 := alCons([]any{alSym("bcond"), "lo", ".Lr5a_jeb_s1y"}, __th_32)
		__th_34 := alCons([]any{alSym("add-r-lsl"), 6, 6, 8, 3}, __th_33)
		__th_35 := alCons([]any{alSym("lbl"), ".Lr5a_jeb_s1y"}, __th_34)
		__th_36 := alCons([]any{alSym("movz"), 0, 0, 0}, __th_35)
		__th_37 := alCons([]any{alSym("str-x"), 0, 31, 1064}, __th_36)
		__th_38 := alCons([]any{alSym("b"), ".Lr5a_jeb_ld"}, __th_37)
		__th_39 := alCons([]any{alSym("lbl"), ".Lr5a_jeb_s1c"}, __th_38)
		__th_40 := alCons([]any{alSym("add-r-lsl"), 6, 20, 26, 3}, __th_39)
		__th_41 := alCons([]any{alSym("add-r-lsl"), 6, 6, 8, 4}, __th_40)
		__th_42 := alCons([]any{alSym("cmp-i"), 7, 4}, __th_41)
		__th_43 := alCons([]any{alSym("bcond"), "eq", ".Lr5a_jeb_s1cb"}, __th_42)
		__th_44 := alCons([]any{alSym("add-r-lsl"), 6, 6, 8, 2}, __th_43)
		__th_45 := alCons([]any{alSym("lbl"), ".Lr5a_jeb_s1cb"}, __th_44)
		__th_46 := alCons([]any{alSym("ubfm"), 8, 8, 1, 63}, __th_45)
		__th_47 := alCons([]any{alSym("sub-i"), 0, 7, 3}, __th_46)
		__th_48 := alCons([]any{alSym("str-x"), 0, 31, 1064}, __th_47)
		__th_49 := alCons([]any{alSym("b"), ".Lr5a_jeb_ld"}, __th_48)
		__th_50 := alCons([]any{alSym("lbl"), ".Lr5a_jeb_s2"}, __th_49)
		__th_51 := alCons([]any{alSym("ldr-x"), 8, 31, 1032}, __th_50)
		__th_52 := alCons([]any{alSym("add-r-lsl"), 6, 20, 26, 3}, __th_51)
		__th_53 := alCons([]any{alSym("cbz"), 7, ".Lr5a_jeb_s2g"}, __th_52)
		__th_54 := alCons([]any{alSym("add-r-lsl"), 6, 6, 8, 3}, __th_53)
		__th_55 := alCons([]any{alSym("cmp-i"), 7, 1}, __th_54)
		__th_56 := alCons([]any{alSym("bcond"), "eq", ".Lr5a_jeb_s2g"}, __th_55)
		__th_57 := alCons([]any{alSym("add-r-lsl"), 6, 6, 8, 3}, __th_56)
		__th_58 := alCons([]any{alSym("lbl"), ".Lr5a_jeb_s2g"}, __th_57)
		__th_59 := alCons([]any{alSym("str-x"), 7, 31, 1064}, __th_58)
		__th_60 := alCons([]any{alSym("b"), ".Lr5a_jeb_ld"}, __th_59)
		__th_61 := alCons([]any{alSym("lbl"), ".Lr5a_jeb_r8"}, __th_60)
		__th_62 := alCons([]any{alSym("add-i"), 6, 31, 640}, __th_61)
		__th_63 := alCons([]any{alSym("add-r-lsl"), 6, 6, 7, 6}, __th_62)
		__th_64 := alCons([]any{alSym("movz"), 8, 8, 0}, __th_63)
		__th_65 := alCons([]any{alSym("str-x"), 7, 31, 1064}, __th_64)
		__th_66 := alCons([]any{alSym("b"), ".Lr5a_jeb_ld"}, __th_65)
		__th_67 := alCons([]any{alSym("lbl"), ".Lr5a_jeb_r16"}, __th_66)
		__th_68 := alCons([]any{alSym("cmp-i"), 7, 4}, __th_67)
		__th_69 := alCons([]any{alSym("bcond"), "hs", ".Lr5a_jeb_r16c"}, __th_68)
		__th_70 := alCons([]any{alSym("add-i"), 6, 31, 640}, __th_69)
		__th_71 := alCons([]any{alSym("ubfm"), 0, 7, 0, 0}, __th_70)
		__th_72 := alCons([]any{alSym("add-r-lsl"), 6, 6, 0, 3}, __th_71)
		__th_73 := alCons([]any{alSym("cmp-i"), 7, 2}, __th_72)
		__th_74 := alCons([]any{alSym("bcond"), "lo", ".Lr5a_jeb_r16y"}, __th_73)
		__th_75 := alCons([]any{alSym("add-i"), 6, 6, 128}, __th_74)
		__th_76 := alCons([]any{alSym("lbl"), ".Lr5a_jeb_r16y"}, __th_75)
		__th_77 := alCons([]any{alSym("movz"), 8, 16, 0}, __th_76)
		__th_78 := alCons([]any{alSym("movz"), 0, 0, 0}, __th_77)
		__th_79 := alCons([]any{alSym("str-x"), 0, 31, 1064}, __th_78)
		__th_80 := alCons([]any{alSym("b"), ".Lr5a_jeb_ld"}, __th_79)
		__th_81 := alCons([]any{alSym("lbl"), ".Lr5a_jeb_r16c"}, __th_80)
		__th_82 := alCons([]any{alSym("add-i"), 6, 31, 896}, __th_81)
		__th_83 := alCons([]any{alSym("cmp-i"), 7, 4}, __th_82)
		__th_84 := alCons([]any{alSym("bcond"), "eq", ".Lr5a_jeb_r16cb"}, __th_83)
		__th_85 := alCons([]any{alSym("add-i"), 6, 6, 64}, __th_84)
		__th_86 := alCons([]any{alSym("lbl"), ".Lr5a_jeb_r16cb"}, __th_85)
		__th_87 := alCons([]any{alSym("movz"), 8, 8, 0}, __th_86)
		__th_88 := alCons([]any{alSym("sub-i"), 0, 7, 3}, __th_87)
		__th_89 := alCons([]any{alSym("str-x"), 0, 31, 1064}, __th_88)
		__th_90 := alCons([]any{alSym("lbl"), ".Lr5a_jeb_ld"}, __th_89)
		return xaR5aJencLd8x8Neon(__th_90)
	}()
	a2 := xaR5aFdctPassOnto(a1, ".Lr5a_jfp1", 256, 0, nil)
	a3 := xaR5aTrnQuad(xaR5aTrnQuad(xaR5aTrnQuad(xaR5aTrnQuad(a2, 0, 256), 16, 384), 128, 272), 144, 400)
	a4 := xaR5aFdctPassOnto(a3, ".Lr5a_jfp2", 256, 0, true)
	__th_1 := func() any {
		__th_1 := xaR5aJencQuantNeon(a4)
		__th_2 := alCons([]any{alSym("ldr-x"), 0, 31, 1048}, __th_1)
		return alCons([]any{alSym("cbnz"), 0, ".Lr5a_je_tok"}, __th_2)
	}()
	__th_2 := xaR5aJencHuff(__th_1)
	__th_3 := alCons([]any{alSym("b"), ".Lr5a_je_bdn"}, __th_2)
	__th_4 := xaR5aJencTok(__th_3)
	return xaR5aJencRowEpilogue(__th_4)
}

// Emit AArch64 NEON 16-pixel NV12/NV21 chroma load (`ld2 {v4.8b,v5.8b}, [x3], #16`) + 2x replicate -> v4..v7 (u16), Y -> v0..v1.
// local
func xaR5aNv12Ld(pfx any, acc any) any {
	lsw := alCat(pfx, "_sw")
	ldn := alCat(pfx, "_dn")
	__th_1 := acc
	__th_2 := alCons([]any{alSym("raw-u32"), 215973988}, __th_1)
	__th_3 := alCons([]any{alSym("tbnz"), 7, 1, lsw}, __th_2)
	__th_4 := alCons([]any{alSym("raw-u32"), 1308899460}, __th_3)
	__th_5 := alCons([]any{alSym("raw-u32"), 1308965030}, __th_4)
	__th_6 := alCons([]any{alSym("b"), ldn}, __th_5)
	__th_7 := alCons([]any{alSym("lbl"), lsw}, __th_6)
	__th_8 := alCons([]any{alSym("raw-u32"), 1308899462}, __th_7)
	__th_9 := alCons([]any{alSym("raw-u32"), 1308965028}, __th_8)
	__th_10 := alCons([]any{alSym("lbl"), ldn}, __th_9)
	__th_11 := alCons(xaR4aR2(1862837248, 5, 4), __th_10)
	__th_12 := alCons(xaR4aR2(789095424, 4, 4), __th_11)
	__th_13 := alCons(xaR4aR2(1862837248, 7, 6), __th_12)
	__th_14 := alCons(xaR4aR2(789095424, 6, 6), __th_13)
	__th_15 := alCons(xaR4aR2(1019282432, 0, 2), __th_14)
	__th_16 := alCons(xaR4aR2(1862837248, 1, 0), __th_15)
	return alCons(xaR4aR2(789095424, 0, 0), __th_16)
}

// Emit AArch64 NEON `flt 10 bpp=13` 16-pixel semi-planar NV12/NV21 -> RGBA32 (`ld2` + `st4.16b`, 64B/iter).
// Entry: x1=dp, x2=yp, x3=uvp, x4=w, x15=subm (0=NV12 studio, 1=NV12 full, 2=NV21 studio, 3=NV21 full).
// local
func xaR5aNv12Onto(acc any) any {
	__th_1 := acc
	__th_2 := alCons([]any{alSym("lbl"), ".Lr5a_nv12"}, __th_1)
	__th_3 := alCons([]any{alSym("ubfm"), 6, 4, 4, 63}, __th_2)
	__th_4 := alCons([]any{alSym("ubfm"), 6, 6, 60, 59}, __th_3)
	__th_5 := alCons([]any{alSym("cbz"), 6, ".Lr5a_col_z"}, __th_4)
	__th_6 := alCons([]any{alSym("ubfm"), 7, 15, 0, 3}, __th_5)
	__th_7 := alCons([]any{alSym("mov-rr"), 12, 6}, __th_6)
	__th_8 := alCons([]any{alSym("raw-u32"), 1325918195}, __th_7)
	__th_9 := alCons([]any{alSym("tbnz"), 7, 0, ".Lr5a_nvf"}, __th_8)
	__th_10 := xaR5aDupS4Full(20, 19077, __th_9)
	__th_11 := xaR5aDupS4Full(21, 26149, __th_10)
	__th_12 := xaR5aDupS4Full(22, 6419, __th_11)
	__th_13 := xaR5aDupS4Full(23, 13320, __th_12)
	__th_14 := xaR5aDupS4Full(24, 33050, __th_13)
	__th_15 := xaR5aDupS4Full(25, -14234, __th_14)
	__th_16 := xaR5aDupS4Full(26, 8708, __th_15)
	__th_17 := alCons([]any{alSym("lbl"), ".Lr5a_nvs_lp"}, __th_16)
	__th_18 := xaR5aNv12Ld(".Lr5a_nvs", __th_17)
	__th_19 := xaR5aDupS4Full(18, -17685, __th_18)
	__th_20 := xaR5aVp8Yuv8(0, 4, 6, __th_19)
	__th_21 := alCons([]any{alSym("v-mov"), 0, 28}, __th_20)
	__th_22 := alCons([]any{alSym("v-mov"), 4, 29}, __th_21)
	__th_23 := alCons([]any{alSym("v-mov"), 6, 30}, __th_22)
	__th_24 := xaR5aVp8Yuv8(1, 5, 7, __th_23)
	__th_25 := alCons(xaR4aR2(773924864, 16, 0), __th_24)
	__th_26 := alCons(xaR4aR2(773924864, 17, 4), __th_25)
	__th_27 := alCons(xaR4aR2(773924864, 18, 6), __th_26)
	__th_28 := alCons(xaR4aR2(1847666688, 16, 28), __th_27)
	__th_29 := alCons(xaR4aR2(1847666688, 17, 29), __th_28)
	__th_30 := alCons(xaR4aR2(1847666688, 18, 30), __th_29)
	__th_31 := alCons([]any{alSym("raw-u32"), 1285488688}, __th_30)
	__th_32 := alCons([]any{alSym("sub-i"), 12, 12, 16}, __th_31)
	__th_33 := alCons([]any{alSym("cbnz"), 12, ".Lr5a_nvs_lp"}, __th_32)
	__th_34 := alCons([]any{alSym("mov-rr"), 0, 6}, __th_33)
	__th_35 := alCons([]any{alSym("b"), ".Lr5a_col_r"}, __th_34)
	__th_36 := alCons([]any{alSym("lbl"), ".Lr5a_nvf"}, __th_35)
	__th_37 := xaR5aDupS4Full(20, 91881, __th_36)
	__th_38 := xaR5aDupS4Full(21, -22554, __th_37)
	__th_39 := xaR5aDupS4Full(22, -46802, __th_38)
	__th_40 := xaR5aDupS4Full(23, 116130, __th_39)
	__th_41 := xaR5aDupS4Full(24, 32768, __th_40)
	__th_42 := alCons([]any{alSym("movz"), 14, 128, 0}, __th_41)
	__th_43 := alCons(xaR4aR2(1308756992, 26, 14), __th_42)
	__th_44 := alCons([]any{alSym("lbl"), ".Lr5a_nvf_lp"}, __th_43)
	__th_45 := xaR5aNv12Ld(".Lr5a_nvf", __th_44)
	__th_46 := alCons([]any{alSym("v-sub"), alSym("h8"), 4, 4, 26}, __th_45)
	__th_47 := alCons([]any{alSym("v-sub"), alSym("h8"), 5, 5, 26}, __th_46)
	__th_48 := alCons([]any{alSym("v-sub"), alSym("h8"), 6, 6, 26}, __th_47)
	__th_49 := alCons([]any{alSym("v-sub"), alSym("h8"), 7, 7, 26}, __th_48)
	__th_50 := xaR5aJpegYcc8(0, 4, 6, __th_49)
	__th_51 := alCons(xaR4aR2(773924864, 16, 28), __th_50)
	__th_52 := alCons(xaR4aR2(773924864, 17, 29), __th_51)
	__th_53 := alCons(xaR4aR2(773924864, 18, 30), __th_52)
	__th_54 := xaR5aJpegYcc8(1, 5, 7, __th_53)
	__th_55 := alCons(xaR4aR2(1847666688, 16, 28), __th_54)
	__th_56 := alCons(xaR4aR2(1847666688, 17, 29), __th_55)
	__th_57 := alCons(xaR4aR2(1847666688, 18, 30), __th_56)
	__th_58 := alCons([]any{alSym("raw-u32"), 1285488688}, __th_57)
	__th_59 := alCons([]any{alSym("sub-i"), 12, 12, 16}, __th_58)
	__th_60 := alCons([]any{alSym("cbnz"), 12, ".Lr5a_nvf_lp"}, __th_59)
	__th_61 := alCons([]any{alSym("mov-rr"), 0, 6}, __th_60)
	return alCons([]any{alSym("b"), ".Lr5a_col_r"}, __th_61)
}

// Top-level AArch64 NEON color leaf (`rt_r5_color_hw`: flt 9/10/11 row & strip color kernels).
// local
func xaR5aColorIr(lbl any) any {
	return reverse(
		func() any {
			__th_1 := []any{[]any{alSym("lbl"), lbl}}
			__th_2 := alCons([]any{alSym("ubfm"), 15, 0, 12, 63}, __th_1)
			__th_3 := alCons([]any{alSym("ubfm"), 5, 0, 4, 7}, __th_2)
			__th_4 := alCons([]any{alSym("ubfm"), 0, 0, 0, 3}, __th_3)
			__th_5 := xaR5aColorRowOnto(__th_4)
			__th_6 := xaR5aColorRgb420Onto(__th_5)
			__th_7 := xaR5aColorOnto(__th_6)
			__th_8 := xaR5aNv12Onto(__th_7)
			__th_9 := alCons([]any{alSym("lbl"), ".Lr5a_col_z"}, __th_8)
			__th_10 := alCons([]any{alSym("movz"), 0, 0, 0}, __th_9)
			__th_11 := alCons([]any{alSym("lbl"), ".Lr5a_col_r"}, __th_10)
			__th_12 := alCons([]any{alSym("str-x"), 31, 28, 224}, __th_11)
			return alCons([]any{alSym("ret")}, __th_12)
		}(),
	)
}

// Emit AArch64 NEON `flt 19 mode=2` (bpp=8 on rt_r5_jdec_hw) 8x8 Progressive Strip IDCT reusing Wave M1A NEON IDCT!
// local
func xaR5aJprogIdctOnto(acc any) any {
	a0 := func() any {
		__th_1 := acc
		__th_2 := alCons([]any{alSym("lbl"), ".Lr5a_jprog_idct"}, __th_1)
		__th_3 := alCons([]any{alSym("sub-i"), 31, 31, 640}, __th_2)
		__th_4 := alCons([]any{alSym("str-x"), 19, 31, 512}, __th_3)
		__th_5 := alCons([]any{alSym("str-x"), 20, 31, 520}, __th_4)
		__th_6 := alCons([]any{alSym("str-x"), 21, 31, 528}, __th_5)
		__th_7 := alCons([]any{alSym("str-x"), 22, 31, 536}, __th_6)
		__th_8 := alCons([]any{alSym("str-x"), 23, 31, 544}, __th_7)
		__th_9 := alCons([]any{alSym("str-x"), 24, 31, 552}, __th_8)
		__th_10 := alCons([]any{alSym("str-x"), 25, 31, 560}, __th_9)
		__th_11 := alCons([]any{alSym("str-x"), 26, 31, 568}, __th_10)
		__th_12 := alCons([]any{alSym("str-x"), 27, 31, 576}, __th_11)
		__th_13 := alCons([]any{alSym("mov-rr"), 19, 1}, __th_12)
		__th_14 := alCons([]any{alSym("mov-rr"), 20, 2}, __th_13)
		__th_15 := alCons([]any{alSym("mov-rr"), 21, 3}, __th_14)
		__th_16 := alCons([]any{alSym("mov-rr"), 22, 15}, __th_15)
		__th_17 := alCons([]any{alSym("mov-rr"), 23, 4}, __th_16)
		__th_18 := alCons([]any{alSym("ubfm"), 24, 15, 61, 60}, __th_17)
		__th_19 := alCons([]any{alSym("movz"), 25, 0, 0}, __th_18)
		__th_20 := alCons([]any{alSym("lbl"), ".Lr5a_jpi_by"}, __th_19)
		__th_21 := alCons([]any{alSym("cmp-r"), 25, 23}, __th_20)
		__th_22 := alCons([]any{alSym("bcond"), "hs", ".Lr5a_jpi_dn"}, __th_21)
		__th_23 := alCons([]any{alSym("movz"), 26, 0, 0}, __th_22)
		__th_24 := alCons([]any{alSym("lbl"), ".Lr5a_jpi_bx"}, __th_23)
		__th_25 := alCons([]any{alSym("cmp-r"), 26, 22}, __th_24)
		__th_26 := alCons([]any{alSym("bcond"), "hs", ".Lr5a_jpi_byn"}, __th_25)
		__th_27 := alCons([]any{alSym("mul"), 6, 25, 22}, __th_26)
		__th_28 := alCons([]any{alSym("add-r"), 6, 6, 26}, __th_27)
		__th_29 := alCons([]any{alSym("add-r-lsl"), 6, 20, 6, 7}, __th_28)
		__th_30 := alCons([]any{alSym("ubfm"), 0, 25, 61, 60}, __th_29)
		__th_31 := alCons([]any{alSym("mul"), 27, 0, 24}, __th_30)
		__th_32 := alCons([]any{alSym("add-r-lsl"), 27, 27, 26, 3}, __th_31)
		__th_33 := alCons([]any{alSym("add-r"), 27, 27, 19}, __th_32)
		__th_34 := alCons([]any{alSym("ldr-x"), 0, 6, 0}, __th_33)
		__th_35 := alCons([]any{alSym("ubfm"), 0, 0, 16, 63}, __th_34)
		__th_36 := alCons([]any{alSym("movz"), 7, 8, 0}, __th_35)
		__th_37 := alCons([]any{alSym("lbl"), ".Lr5a_jpi_dck"}, __th_36)
		__th_38 := alCons([]any{alSym("add-r"), 1, 6, 7}, __th_37)
		__th_39 := alCons([]any{alSym("ldr-x"), 1, 1, 0}, __th_38)
		__th_40 := alCons([]any{alSym("orr-r"), 0, 0, 1}, __th_39)
		__th_41 := alCons([]any{alSym("add-i"), 7, 7, 8}, __th_40)
		__th_42 := alCons([]any{alSym("cmp-i"), 7, 128}, __th_41)
		__th_43 := alCons([]any{alSym("bcond"), "lo", ".Lr5a_jpi_dck"}, __th_42)
		__th_44 := alCons([]any{alSym("cbnz"), 0, ".Lr5a_jpi_fl"}, __th_43)
		__th_45 := alCons([]any{alSym("ldr-h"), 0, 6, 0}, __th_44)
		__th_46 := alCons([]any{alSym("sbfm"), 0, 0, 0, 15}, __th_45)
		__th_47 := alCons([]any{alSym("ldr-h"), 1, 21, 0}, __th_46)
		__th_48 := alCons([]any{alSym("sbfm"), 1, 1, 0, 15}, __th_47)
		__th_49 := alCons([]any{alSym("mul"), 0, 0, 1}, __th_48)
		__th_50 := alCons([]any{alSym("add-i"), 0, 0, 4}, __th_49)
		__th_51 := alCons([]any{alSym("sbfm"), 0, 0, 3, 63}, __th_50)
		__th_52 := alCons([]any{alSym("add-i"), 0, 0, 128}, __th_51)
		__th_53 := alCons([]any{alSym("cmp-i"), 0, 0}, __th_52)
		__th_54 := alCons([]any{alSym("bcond"), "ge", ".Lr5a_jpi_dc1"}, __th_53)
		__th_55 := alCons([]any{alSym("movz"), 0, 0, 0}, __th_54)
		__th_56 := alCons([]any{alSym("lbl"), ".Lr5a_jpi_dc1"}, __th_55)
		__th_57 := alCons([]any{alSym("cmp-i"), 0, 255}, __th_56)
		__th_58 := alCons([]any{alSym("bcond"), "le", ".Lr5a_jpi_dc2"}, __th_57)
		__th_59 := alCons([]any{alSym("movz"), 0, 255, 0}, __th_58)
		__th_60 := alCons([]any{alSym("lbl"), ".Lr5a_jpi_dc2"}, __th_59)
		__th_61 := alCons(xaR4aR2(1308691456, 0, 0), __th_60)
		__th_62 := alCons([]any{alSym("mov-rr"), 1, 27}, __th_61)
		__th_63 := alCons([]any{alSym("movz"), 2, 8, 0}, __th_62)
		__th_64 := alCons([]any{alSym("lbl"), ".Lr5a_jpi_dcl"}, __th_63)
		__th_65 := alCons([]any{alSym("str-d"), 0, 1, 0}, __th_64)
		__th_66 := alCons([]any{alSym("add-r"), 1, 1, 24}, __th_65)
		__th_67 := alCons([]any{alSym("sub-i"), 2, 2, 1}, __th_66)
		__th_68 := alCons([]any{alSym("cbnz"), 2, ".Lr5a_jpi_dcl"}, __th_67)
		__th_69 := alCons([]any{alSym("b"), ".Lr5a_jpi_bxn"}, __th_68)
		__th_70 := alCons([]any{alSym("lbl"), ".Lr5a_jpi_fl"}, __th_69)
		__th_71 := alCons([]any{alSym("movz"), 7, 0, 0}, __th_70)
		__th_72 := alCons([]any{alSym("add-i"), 8, 21, 128}, __th_71)
		__th_73 := alCons([]any{alSym("lbl"), ".Lr5a_jpi_sc"}, __th_72)
		__th_74 := alCons([]any{alSym("add-r-lsl"), 9, 6, 7, 1}, __th_73)
		__th_75 := alCons([]any{alSym("ldr-h"), 0, 9, 0}, __th_74)
		__th_76 := alCons([]any{alSym("sbfm"), 0, 0, 0, 15}, __th_75)
		__th_77 := alCons([]any{alSym("add-r-lsl"), 10, 21, 7, 1}, __th_76)
		__th_78 := alCons([]any{alSym("ldr-h"), 1, 10, 0}, __th_77)
		__th_79 := alCons([]any{alSym("sbfm"), 1, 1, 0, 15}, __th_78)
		__th_80 := alCons([]any{alSym("mul"), 0, 0, 1}, __th_79)
		__th_81 := alCons([]any{alSym("add-r"), 11, 8, 7}, __th_80)
		__th_82 := alCons([]any{alSym("ldr-b"), 2, 11, 0}, __th_81)
		__th_83 := alCons([]any{alSym("add-i"), 12, 31, 0}, __th_82)
		__th_84 := alCons([]any{alSym("add-r-lsl"), 12, 12, 2, 2}, __th_83)
		__th_85 := alCons([]any{alSym("str-w"), 0, 12, 0}, __th_84)
		__th_86 := alCons([]any{alSym("add-i"), 7, 7, 1}, __th_85)
		__th_87 := alCons([]any{alSym("cmp-i"), 7, 64}, __th_86)
		return alCons([]any{alSym("bcond"), "lo", ".Lr5a_jpi_sc"}, __th_87)
	}()
	a1 := xaR5aIdctPassOnto(a0, ".Lr5a_jpip1", 0, 0, 1024, 11)
	a2 := xaR5aTrnQuad(xaR5aTrnQuad(xaR5aTrnQuad(xaR5aTrnQuad(a1, 0, 256), 16, 384), 128, 272), 144, 400)
	a3 := xaR5aIdctPassOnto(a2, ".Lr5a_jpip2", 256, 0, 131072, 18)
	__th_1 := xaR5aIdctSt8Half(
		xaR5aIdctSt8Half(
			func() any {
				__th_1 := a3
				__th_2 := xaR5aDupS4(27, 128, __th_1)
				__th_3 := alCons([]any{alSym("mov-rr"), 0, 27}, __th_2)
				return alCons([]any{alSym("mov-rr"), 1, 24}, __th_3)
			}(),
			0,
		),
		16,
	)
	__th_2 := alCons([]any{alSym("lbl"), ".Lr5a_jpi_bxn"}, __th_1)
	__th_3 := alCons([]any{alSym("add-i"), 26, 26, 1}, __th_2)
	__th_4 := alCons([]any{alSym("b"), ".Lr5a_jpi_bx"}, __th_3)
	__th_5 := alCons([]any{alSym("lbl"), ".Lr5a_jpi_byn"}, __th_4)
	__th_6 := alCons([]any{alSym("add-i"), 25, 25, 1}, __th_5)
	__th_7 := alCons([]any{alSym("b"), ".Lr5a_jpi_by"}, __th_6)
	__th_8 := alCons([]any{alSym("lbl"), ".Lr5a_jpi_dn"}, __th_7)
	__th_9 := alCons([]any{alSym("ldr-x"), 19, 31, 512}, __th_8)
	__th_10 := alCons([]any{alSym("ldr-x"), 20, 31, 520}, __th_9)
	__th_11 := alCons([]any{alSym("ldr-x"), 21, 31, 528}, __th_10)
	__th_12 := alCons([]any{alSym("ldr-x"), 22, 31, 536}, __th_11)
	__th_13 := alCons([]any{alSym("ldr-x"), 23, 31, 544}, __th_12)
	__th_14 := alCons([]any{alSym("ldr-x"), 24, 31, 552}, __th_13)
	__th_15 := alCons([]any{alSym("ldr-x"), 25, 31, 560}, __th_14)
	__th_16 := alCons([]any{alSym("ldr-x"), 26, 31, 568}, __th_15)
	__th_17 := alCons([]any{alSym("ldr-x"), 27, 31, 576}, __th_16)
	__th_18 := alCons([]any{alSym("add-i"), 31, 31, 640}, __th_17)
	__th_19 := alCons([]any{alSym("movz"), 0, 1, 0}, __th_18)
	return alCons([]any{alSym("b"), ".Lr5a_jd_r"}, __th_19)
}

// Top-level AArch64 NEON fused JPEG decoder leaf (`rt_r5_jdec_hw`: flt 16 modes 0..9 & flt 19 bpp=8 8x8 prog IDCT).
// local
func xaR5aJdecIr(lbl any) any {
	return reverse(
		func() any {
			__th_1 := []any{[]any{alSym("lbl"), lbl}}
			__th_2 := alCons([]any{alSym("ubfm"), 15, 0, 12, 63}, __th_1)
			__th_3 := alCons([]any{alSym("ubfm"), 5, 0, 4, 7}, __th_2)
			__th_4 := alCons([]any{alSym("ubfm"), 0, 0, 0, 3}, __th_3)
			__th_5 := alCons([]any{alSym("cmp-i"), 5, 8}, __th_4)
			__th_6 := alCons([]any{alSym("bcond"), "eq", ".Lr5a_jprog_idct"}, __th_5)
			__th_7 := alCons([]any{alSym("cmp-i"), 5, 2}, __th_6)
			__th_8 := alCons([]any{alSym("bcond"), "ne", ".Lr5a_jd_z"}, __th_7)
			__th_9 := xaR5aJdecRowOnto(__th_8)
			__th_10 := xaR5aJprogIdctOnto(__th_9)
			__th_11 := alCons([]any{alSym("lbl"), ".Lr5a_jd_z"}, __th_10)
			__th_12 := alCons([]any{alSym("movz"), 0, 0, 0}, __th_11)
			__th_13 := alCons([]any{alSym("lbl"), ".Lr5a_jd_r"}, __th_12)
			__th_14 := alCons([]any{alSym("str-x"), 31, 28, 224}, __th_13)
			return alCons([]any{alSym("ret")}, __th_14)
		}(),
	)
}

// Emit AArch64 pure-GPR SWAR `flt 14` JPEG token bitstream emitter (x1=dp, x2=toks, x3=htab, x4=cnt).
// local
func xaR5aJencEmitOnto(acc any) any {
	__th_1 := acc
	__th_2 := alCons([]any{alSym("lbl"), ".Lr5a_jtok_emit"}, __th_1)
	__th_3 := alCons([]any{alSym("cbnz"), 5, ".Lr5a_je_z"}, __th_2)
	__th_4 := alCons([]any{alSym("ldr-w"), 5, 1, 0}, __th_3)
	__th_5 := alCons([]any{alSym("add-r"), 5, 1, 5}, __th_4)
	__th_6 := alCons([]any{alSym("ldr-w"), 8, 1, 4}, __th_5)
	__th_7 := alCons([]any{alSym("sub-i"), 8, 8, 16}, __th_6)
	__th_8 := alCons([]any{alSym("add-r"), 8, 1, 8}, __th_7)
	__th_9 := alCons([]any{alSym("ldur-x"), 12, 1, 12}, __th_8)
	__th_10 := alCons([]any{alSym("ldr-w"), 13, 1, 20}, __th_9)
	__th_11 := alCons([]any{alSym("movz"), 9, 0, 0}, __th_10)
	__th_12 := alCons([]any{alSym("movz"), 14, 257, 0}, __th_11)
	__th_13 := alCons([]any{alSym("movk"), 14, 257, 1}, __th_12)
	__th_14 := alCons([]any{alSym("movz"), 15, 32896, 0}, __th_13)
	__th_15 := alCons([]any{alSym("movk"), 15, 32896, 1}, __th_14)
	__th_16 := alCons([]any{alSym("lbl"), ".Lr5a_je14_lp"}, __th_15)
	__th_17 := alCons([]any{alSym("cmp-r"), 9, 4}, __th_16)
	__th_18 := alCons([]any{alSym("bcond"), "hs", ".Lr5a_je14_dr"}, __th_17)
	__th_19 := alCons([]any{alSym("cmp-r"), 5, 8}, __th_18)
	__th_20 := alCons([]any{alSym("bcond"), "hi", ".Lr5a_je14_dr"}, __th_19)
	__th_21 := alCons([]any{alSym("ldr-rw"), 7, 2, 9, 1}, __th_20)
	__th_22 := alCons([]any{alSym("ubfm"), 6, 7, 26, 31}, __th_21)
	__th_23 := alCons([]any{alSym("cbnz"), 6, ".Lr5a_je14_dr"}, __th_22)
	__th_24 := alCons([]any{alSym("ubfm"), 11, 7, 16, 25}, __th_23)
	__th_25 := alCons([]any{alSym("ldr-rw"), 0, 3, 11, 1}, __th_24)
	__th_26 := alCons([]any{alSym("ubfm"), 6, 0, 16, 31}, __th_25)
	__th_27 := alCons([]any{alSym("ubfm"), 0, 0, 0, 15}, __th_26)
	__th_28 := alCons([]any{alSym("ubfm"), 11, 7, 12, 15}, __th_27)
	__th_29 := alCons([]any{alSym("add-r"), 10, 6, 11}, __th_28)
	__th_30 := alCons([]any{alSym("cmp-i"), 10, 32}, __th_29)
	__th_31 := alCons([]any{alSym("bcond"), "hi", ".Lr5a_je14_dr"}, __th_30)
	__th_32 := alCons([]any{alSym("lslv"), 0, 0, 11}, __th_31)
	__th_33 := alCons([]any{alSym("ubfm"), 7, 7, 0, 11}, __th_32)
	__th_34 := alCons([]any{alSym("orr-r"), 0, 0, 7}, __th_33)
	__th_35 := alCons([]any{alSym("lslv"), 12, 12, 10}, __th_34)
	__th_36 := alCons([]any{alSym("orr-r"), 12, 12, 0}, __th_35)
	__th_37 := alCons([]any{alSym("add-r"), 13, 13, 10}, __th_36)
	__th_38 := alCons([]any{alSym("cmp-i"), 13, 32}, __th_37)
	__th_39 := alCons([]any{alSym("bcond"), "lo", ".Lr5a_je14_nx"}, __th_38)
	__th_40 := alCons([]any{alSym("sub-i"), 13, 13, 32}, __th_39)
	__th_41 := alCons([]any{alSym("lsrv"), 0, 12, 13}, __th_40)
	__th_42 := alCons([]any{alSym("ubfm"), 0, 0, 0, 31}, __th_41)
	__th_43 := alCons([]any{alSym("mvn-r"), 6, 0}, __th_42)
	__th_44 := alCons([]any{alSym("sub-r"), 6, 6, 14}, __th_43)
	__th_45 := alCons([]any{alSym("and-r"), 6, 6, 0}, __th_44)
	__th_46 := alCons([]any{alSym("and-r"), 6, 6, 15}, __th_45)
	__th_47 := alCons([]any{alSym("cbnz"), 6, ".Lr5a_je14_ff"}, __th_46)
	__th_48 := alCons([]any{alSym("rev32"), 0, 0}, __th_47)
	__th_49 := alCons([]any{alSym("str-w"), 0, 5, 0}, __th_48)
	__th_50 := alCons([]any{alSym("add-i"), 5, 5, 4}, __th_49)
	__th_51 := alCons([]any{alSym("b"), ".Lr5a_je14_nx"}, __th_50)
	__th_52 := alCons([]any{alSym("lbl"), ".Lr5a_je14_ff"}, __th_51)
	__th_53 := alCons([]any{alSym("rev32"), 0, 0}, __th_52)
	__th_54 := alCons([]any{alSym("movz"), 6, 4, 0}, __th_53)
	__th_55 := alCons([]any{alSym("lbl"), ".Lr5a_je14_fl"}, __th_54)
	__th_56 := alCons([]any{alSym("ubfm"), 7, 0, 0, 7}, __th_55)
	__th_57 := alCons([]any{alSym("str-b"), 7, 5, 0}, __th_56)
	__th_58 := alCons([]any{alSym("add-i"), 5, 5, 1}, __th_57)
	__th_59 := alCons([]any{alSym("cmp-i"), 7, 255}, __th_58)
	__th_60 := alCons([]any{alSym("bcond"), "ne", ".Lr5a_je14_fn"}, __th_59)
	__th_61 := alCons([]any{alSym("str-b"), 31, 5, 0}, __th_60)
	__th_62 := alCons([]any{alSym("add-i"), 5, 5, 1}, __th_61)
	__th_63 := alCons([]any{alSym("lbl"), ".Lr5a_je14_fn"}, __th_62)
	__th_64 := alCons([]any{alSym("ubfm"), 0, 0, 8, 63}, __th_63)
	__th_65 := alCons([]any{alSym("sub-i"), 6, 6, 1}, __th_64)
	__th_66 := alCons([]any{alSym("cbnz"), 6, ".Lr5a_je14_fl"}, __th_65)
	__th_67 := alCons([]any{alSym("lbl"), ".Lr5a_je14_nx"}, __th_66)
	__th_68 := alCons([]any{alSym("add-i"), 9, 9, 1}, __th_67)
	__th_69 := alCons([]any{alSym("b"), ".Lr5a_je14_lp"}, __th_68)
	__th_70 := alCons([]any{alSym("lbl"), ".Lr5a_je14_dr"}, __th_69)
	__th_71 := alCons([]any{alSym("cmp-i"), 13, 8}, __th_70)
	__th_72 := alCons([]any{alSym("bcond"), "lo", ".Lr5a_je14_ms"}, __th_71)
	__th_73 := alCons([]any{alSym("sub-i"), 13, 13, 8}, __th_72)
	__th_74 := alCons([]any{alSym("lsrv"), 6, 12, 13}, __th_73)
	__th_75 := alCons([]any{alSym("ubfm"), 6, 6, 0, 7}, __th_74)
	__th_76 := alCons([]any{alSym("str-b"), 6, 5, 0}, __th_75)
	__th_77 := alCons([]any{alSym("add-i"), 5, 5, 1}, __th_76)
	__th_78 := alCons([]any{alSym("cmp-i"), 6, 255}, __th_77)
	__th_79 := alCons([]any{alSym("bcond"), "ne", ".Lr5a_je14_dr"}, __th_78)
	__th_80 := alCons([]any{alSym("str-b"), 31, 5, 0}, __th_79)
	__th_81 := alCons([]any{alSym("add-i"), 5, 5, 1}, __th_80)
	__th_82 := alCons([]any{alSym("b"), ".Lr5a_je14_dr"}, __th_81)
	__th_83 := alCons([]any{alSym("lbl"), ".Lr5a_je14_ms"}, __th_82)
	__th_84 := alCons([]any{alSym("movz"), 6, 1, 0}, __th_83)
	__th_85 := alCons([]any{alSym("lslv"), 6, 6, 13}, __th_84)
	__th_86 := alCons([]any{alSym("sub-i"), 6, 6, 1}, __th_85)
	__th_87 := alCons([]any{alSym("and-r"), 12, 12, 6}, __th_86)
	__th_88 := alCons([]any{alSym("sub-r"), 5, 5, 1}, __th_87)
	__th_89 := alCons([]any{alSym("str-w"), 5, 1, 0}, __th_88)
	__th_90 := alCons([]any{alSym("stur-x"), 12, 1, 12}, __th_89)
	__th_91 := alCons([]any{alSym("str-w"), 13, 1, 20}, __th_90)
	__th_92 := alCons([]any{alSym("str-w"), 9, 1, 56}, __th_91)
	__th_93 := alCons([]any{alSym("movz"), 0, 1, 0}, __th_92)
	return alCons([]any{alSym("b"), ".Lr5a_je_r"}, __th_93)
}

// Top-level AArch64 NEON fused JPEG encoder leaf (`rt_r5_jenc_hw`: flt 14 SWAR emit & flt 15 modes 0/1/4/5/11/12/13/15).
// local
func xaR5aJencIr(lbl any) any {
	return reverse(
		func() any {
			__th_1 := []any{[]any{alSym("lbl"), lbl}}
			__th_2 := alCons([]any{alSym("ubfm"), 15, 0, 12, 63}, __th_1)
			__th_3 := alCons([]any{alSym("ubfm"), 5, 0, 4, 7}, __th_2)
			__th_4 := alCons([]any{alSym("ubfm"), 0, 0, 0, 3}, __th_3)
			__th_5 := alCons([]any{alSym("cmp-i"), 0, 14}, __th_4)
			__th_6 := alCons([]any{alSym("bcond"), "eq", ".Lr5a_jtok_emit"}, __th_5)
			__th_7 := alCons([]any{alSym("cmp-i"), 0, 15}, __th_6)
			__th_8 := alCons([]any{alSym("bcond"), "ne", ".Lr5a_je_z"}, __th_7)
			__th_9 := alCons([]any{alSym("cmp-i"), 5, 0}, __th_8)
			__th_10 := alCons([]any{alSym("bcond"), "eq", ".Lr5a_jenc_row"}, __th_9)
			__th_11 := alCons([]any{alSym("cmp-i"), 5, 1}, __th_10)
			__th_12 := alCons([]any{alSym("bcond"), "eq", ".Lr5a_jenc_row"}, __th_11)
			__th_13 := alCons([]any{alSym("cmp-i"), 5, 4}, __th_12)
			__th_14 := alCons([]any{alSym("bcond"), "eq", ".Lr5a_jenc_row"}, __th_13)
			__th_15 := alCons([]any{alSym("cmp-i"), 5, 5}, __th_14)
			__th_16 := alCons([]any{alSym("bcond"), "eq", ".Lr5a_jenc_row"}, __th_15)
			__th_17 := alCons([]any{alSym("cmp-i"), 5, 11}, __th_16)
			__th_18 := alCons([]any{alSym("bcond"), "eq", ".Lr5a_jenc_row"}, __th_17)
			__th_19 := alCons([]any{alSym("cmp-i"), 5, 12}, __th_18)
			__th_20 := alCons([]any{alSym("bcond"), "eq", ".Lr5a_jenc_row"}, __th_19)
			__th_21 := alCons([]any{alSym("cmp-i"), 5, 13}, __th_20)
			__th_22 := alCons([]any{alSym("bcond"), "eq", ".Lr5a_jenc_row"}, __th_21)
			__th_23 := alCons([]any{alSym("cmp-i"), 5, 15}, __th_22)
			__th_24 := alCons([]any{alSym("bcond"), "ne", ".Lr5a_je_z"}, __th_23)
			__th_25 := xaR5aJencRowOnto(__th_24)
			__th_26 := xaR5aJencEmitOnto(__th_25)
			__th_27 := alCons([]any{alSym("lbl"), ".Lr5a_je_z"}, __th_26)
			__th_28 := alCons([]any{alSym("movz"), 0, 0, 0}, __th_27)
			__th_29 := alCons([]any{alSym("lbl"), ".Lr5a_je_r"}, __th_28)
			__th_30 := alCons([]any{alSym("str-x"), 31, 28, 224}, __th_29)
			return alCons([]any{alSym("ret")}, __th_30)
		}(),
	)
}

// Dispatch R5 hand-assembled AArch64 NEON `a64-media-hw` routines by name (returns nil if not an R5 leaf).
func xaA64R5MediaLeafIr(fname any, lbl any) any {
	if alEqual(fname, "rt_r5_png_unfilter_hw") {
		return xaR5aPngUnfilterIr(lbl)
	} else if alEqual(fname, "rt_r5_media_ext_hw") {
		return xaR5aMediaExtIr(lbl)
	} else if alEqual(fname, "rt_r5_inflate_hw") {
		return xaR5aInflateIr(lbl)
	} else if alEqual(fname, "rt_r5_color_hw") {
		return xaR5aColorIr(lbl)
	} else if alEqual(fname, "rt_r5_jdec_hw") {
		return xaR5aJdecIr(lbl)
	} else if alEqual(fname, "rt_r5_jenc_hw") {
		return xaR5aJencIr(lbl)
	} else if alEqual(fname, "rt_r5_vp8l_xform_hw") {
		return xaR5aVp8lXformIr(lbl)
	} else if alEqual(fname, "rt_r5_idct8x8_hw") {
		return xaR5aIdct8x8Ir(lbl)
	} else if alEqual(fname, "rt_r5_fdct8x8_hw") {
		return xaR5aFdct8x8Ir(lbl)
	} else if alEqual(fname, "rt_r5_vp8_lpf_hw") {
		return xaR5aVp8LpfIr(lbl)
	} else {
		return nil
	}
}

// AArch64 VP8L pixel-stream decoder (`xa-r5a-vp8l-port-body`, inlined into `rt_w1r5_vp8l_dec_ext`).
// Reloads >= 57 valid LSB-first bits of the VP8L stream at bit position q into bw.
// local
func xaR5aVp8lReload() any {
	return []any{
		alSym("set!"),
		alSym("bw"),
		[]any{
			alSym("shr"),
			[]any{
				alSym("load"),
				alSym("i64"),
				[]any{alSym("i64->ptr"), alSym("rp")},
				[]any{alSym("shr"), alSym("q"), 3},
			},
			[]any{alSym("and"), alSym("q"), 7},
		},
	}
}

// Looks up the 10-bit primary entry at table offset off into e, resolving a len==15 secondary link; e=0 on miss.
// local
func xaR5aVp8lLook(off any, isB any) any {
	return alQuasiquote(alList(alSym("progn"), alList(alSym("set!"), alSym("e"), alList(alSym("zext"), alSym("i64"), alList(alSym("load"), alSym("i32"), alList(alSym("i64->ptr"), alSym("vt")), alList(alSym("+"), alUnquote(off), alList(alSym("shl"), alList(alSym("and"), alSym("bw"), 1023), 2))))), alList(alSym("if"), alList(alSym("=="), alList(alSym("and"), alUnquote(func() any { if alTruthy(isB) { return []any{alSym("shr"), alSym("e"), 8} }; return alSym("e") }()), 15), 15), alList(alSym("let*"), alList(alList(alSym("sb"), alSym("i64"), alUnquote(func() any { if alTruthy(isB) { return []any{alSym("and"), alSym("e"), 7} }; return []any{alSym("and"), []any{alSym("shr"), alSym("e"), 4}, 7} }())), alList(alSym("ix"), alSym("i64"), alList(alSym("+"), alList(alSym("and"), alList(alSym("shr"), alSym("e"), alUnquote(func() any { if alTruthy(isB) { return 12 }; return 8 }())), 65535), alList(alSym("and"), alList(alSym("shr"), alSym("bw"), 10), alList(alSym("-"), alList(alSym("shl"), 1, alSym("sb")), 1))))), alList(alSym("if"), alList(alSym("or"), alList(alSym("<"), alSym("sb"), 1), alList(alSym(">"), alSym("sb"), 5), alList(alSym("u>="), alSym("ix"), alSym("sec_len"))), alList(alSym("set!"), alSym("e"), 0), alList(alSym("set!"), alSym("e"), alList(alSym("zext"), alSym("i64"), alList(alSym("load"), alSym("i32"), alList(alSym("i64->ptr"), alSym("secp")), alList(alSym("shl"), alSym("ix"), 2)))))))))
}

// Consumes the low `ln` bits of bw (advancing q by ln).
// local
func xaR5aVp8lEat(ln any) any {
	return alQuasiquote(alList(alSym("let"), alList(alList(alSym("k"), alSym("i64"), alUnquote(ln))), alList(alSym("set!"), alSym("q"), alList(alSym("+"), alSym("q"), alSym("k"))), alList(alSym("set!"), alSym("bw"), alList(alSym("shr"), alSym("bw"), alSym("k")))))
}

// Reads RFC 9649 prefix symbol `code` (0..39) extra bits into v (unsigned < 4 guard; reloads bw at q first when rl).
// local
func xaR5aVp8lPrefix(code any, v any, rl any) any {
	return alQuasiquote(alList(alSym("if"), alList(alSym("u<"), alUnquote(code), 4), alList(alSym("set!"), alUnquote(v), alList(alSym("+"), alUnquote(code), 1)), alList(alSym("let"), alList(alList(alSym("eb"), alSym("i64"), alList(alSym("shr"), alList(alSym("-"), alUnquote(code), 2), 1))), alUnquote(func() any { if alTruthy(rl) { return xaR5aVp8lReload() }; return []any{alSym("progn")} }()), alList(alSym("set!"), alUnquote(v), alList(alSym("+"), alList(alSym("+"), alList(alSym("shl"), alList(alSym("+"), 2, alList(alSym("and"), alUnquote(code), 1)), alSym("eb")), alList(alSym("and"), alSym("bw"), alList(alSym("-"), alList(alSym("shl"), 1, alSym("eb")), 1))), 1)), alUnquote(xaR5aVp8lEat(alSym("eb"))))))
}

// Stores literal ARGB px at pixel i, updates the color cache, and commits p=q, i+=1.
// local
func xaR5aVp8lEmit() any {
	return []any{
		alSym("progn"),
		[]any{
			alSym("store"),
			alSym("i32"),
			[]any{alSym("i64->ptr"), alSym("dp")},
			[]any{alSym("shl"), alSym("i"), 2},
			[]any{alSym("trunc"), alSym("i32"), alSym("px")},
		},
		[]any{
			alSym("if"),
			[]any{alSym(">"), alSym("cb"), 0},
			[]any{
				alSym("store"),
				alSym("i32"),
				[]any{alSym("i64->ptr"), alSym("ccp")},
				[]any{
					alSym("shl"),
					[]any{
						alSym("shr"),
						[]any{alSym("and"), []any{alSym("*"), alSym("px"), 506832829}, 4294967295},
						alSym("ccsh"),
					},
					2,
				},
				[]any{alSym("trunc"), alSym("i32"), alSym("px")},
			},
		},
		[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
		[]any{alSym("set!"), alSym("p"), alSym("q")},
	}
}

// Copies ml pixels from distance dist (with color-cache inserts), or sets status -10 on invalid back-reference.
// local
func xaR5aVp8lLz77() any {
	return []any{
		alSym("if"),
		[]any{
			alSym("or"),
			[]any{alSym("u>"), alSym("dist"), alSym("i")},
			[]any{alSym("u>"), alSym("ml"), []any{alSym("-"), alSym("n"), alSym("i")}},
		},
		[]any{alSym("set!"), alSym("st"), -10},
		[]any{
			alSym("let"),
			[]any{[]any{alSym("k"), alSym("i64"), 0}},
			[]any{
				alSym("while"),
				[]any{alSym("<"), alSym("k"), alSym("ml")},
				[]any{
					alSym("set!"),
					alSym("px"),
					[]any{
						alSym("zext"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i32"),
							[]any{alSym("i64->ptr"), alSym("dp")},
							[]any{
								alSym("shl"),
								[]any{alSym("-"), []any{alSym("+"), alSym("i"), alSym("k")}, alSym("dist")},
								2,
							},
						},
					},
				},
				[]any{
					alSym("store"),
					alSym("i32"),
					[]any{alSym("i64->ptr"), alSym("dp")},
					[]any{alSym("shl"), []any{alSym("+"), alSym("i"), alSym("k")}, 2},
					[]any{alSym("trunc"), alSym("i32"), alSym("px")},
				},
				[]any{
					alSym("if"),
					[]any{alSym(">"), alSym("cb"), 0},
					[]any{
						alSym("store"),
						alSym("i32"),
						[]any{alSym("i64->ptr"), alSym("ccp")},
						[]any{
							alSym("shl"),
							[]any{
								alSym("shr"),
								[]any{alSym("and"), []any{alSym("*"), alSym("px"), 506832829}, 4294967295},
								alSym("ccsh"),
							},
							2,
						},
						[]any{alSym("trunc"), alSym("i32"), alSym("px")},
					},
				},
				[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
			},
			[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), alSym("ml")}},
			[]any{alSym("set!"), alSym("p"), alSym("q")},
		},
	}
}

// Handles G symbol sym >= 256 (bw past G code): color-cache hit (sym >= 280) or LZ77 back-reference.
// local
func xaR5aVp8lCopy() any {
	return alQuasiquote(alList(alSym("if"), alList(alSym("u>="), alSym("sym"), 280), alList(alSym("if"), alList(alSym("u>="), alList(alSym("-"), alSym("sym"), 280), alSym("cc_sz")), alList(alSym("set!"), alSym("st"), 2), alList(alSym("progn"), alList(alSym("set!"), alSym("px"), alList(alSym("zext"), alSym("i64"), alList(alSym("load"), alSym("i32"), alList(alSym("i64->ptr"), alSym("ccp")), alList(alSym("shl"), alList(alSym("-"), alSym("sym"), 280), 2)))), alUnquote(xaR5aVp8lEmit()))), alList(alSym("let"), alList(alList(alSym("lc"), alSym("i64"), alList(alSym("-"), alSym("sym"), 256)), alList(alSym("ml"), alSym("i64"), 0), alList(alSym("dc"), alSym("i64"), 0), alList(alSym("dv"), alSym("i64"), 0), alList(alSym("dist"), alSym("i64"), 0)), alUnquote(xaR5aVp8lPrefix(alSym("lc"), alSym("ml"), nil)), alUnquote(xaR5aVp8lLook(16384, nil)), alList(alSym("if"), alList(alSym("=="), alSym("e"), 0), alList(alSym("set!"), alSym("st"), 2), alList(alSym("progn"), alList(alSym("set!"), alSym("dc"), alList(alSym("and"), alList(alSym("shr"), alSym("e"), 4), 63)), alUnquote(xaR5aVp8lEat([]any{alSym("and"), alSym("e"), 15})), alList(alSym("if"), alList(alSym("u>="), alSym("dc"), 40), alList(alSym("set!"), alSym("st"), 2), alList(alSym("progn"), alUnquote(xaR5aVp8lPrefix(alSym("dc"), alSym("dv"), true)), alList(alSym("if"), alList(alSym(">"), alSym("dv"), 120), alList(alSym("set!"), alSym("dist"), alList(alSym("-"), alSym("dv"), 120)), alList(alSym("let"), alList(alList(alSym("b"), alSym("i64"), alList(alSym("zext"), alSym("i64"), alList(alSym("load"), alSym("i8"), alList(alSym("i64->ptr"), alSym("pp")), alList(alSym("-"), alSym("dv"), 1))))), alList(alSym("set!"), alSym("dist"), alList(alSym("+"), alList(alSym("*"), alList(alSym("shr"), alSym("b"), 4), alSym("w")), alList(alSym("-"), 8, alList(alSym("and"), alSym("b"), 15)))), alList(alSym("if"), alList(alSym("<"), alSym("dist"), 1), alList(alSym("set!"), alSym("dist"), 1)))), alUnquote(xaR5aVp8lLz77()))))))))
}

// Decodes R (+4096), B (+8192) and A (+12288, after one reload) following literal green g and emits the pixel.
// local
func xaR5aVp8lRba() any {
	return alQuasiquote(alList(alSym("progn"), alUnquote(xaR5aVp8lLook(4096, nil)), alList(alSym("if"), alList(alSym("=="), alSym("e"), 0), alList(alSym("set!"), alSym("st"), 2), alList(alSym("let"), alList(alList(alSym("r"), alSym("i64"), alList(alSym("and"), alList(alSym("shr"), alSym("e"), 16), 255))), alUnquote(xaR5aVp8lEat([]any{alSym("and"), alSym("e"), 15})), alUnquote(xaR5aVp8lLook(8192, true)), alList(alSym("if"), alList(alSym("=="), alSym("e"), 0), alList(alSym("set!"), alSym("st"), 2), alList(alSym("let"), alList(alList(alSym("b"), alSym("i64"), alList(alSym("and"), alSym("e"), 255))), alList(alSym("set!"), alSym("q"), alList(alSym("+"), alSym("q"), alList(alSym("and"), alList(alSym("shr"), alSym("e"), 8), 15))), alUnquote(xaR5aVp8lReload()), alUnquote(xaR5aVp8lLook(12288, nil)), alList(alSym("if"), alList(alSym("=="), alSym("e"), 0), alList(alSym("set!"), alSym("st"), 2), alList(alSym("progn"), alList(alSym("set!"), alSym("q"), alList(alSym("+"), alSym("q"), alList(alSym("and"), alSym("e"), 15))), alList(alSym("set!"), alSym("px"), alList(alSym("or"), alList(alSym("and"), alSym("e"), 4278190080), alList(alSym("or"), alList(alSym("shl"), alSym("r"), 16), alList(alSym("or"), alList(alSym("shl"), alSym("g"), 8), alSym("b"))))), alUnquote(xaR5aVp8lEmit())))))))))
}

// Mode 1 (G-only + const RBA) and mode 2 (four 10-bit channel tables) pixel body.
// local
func xaR5aVp8lM12() any {
	return alQuasiquote(alList(alSym("progn"), alUnquote(xaR5aVp8lLook(0, nil)), alList(alSym("if"), alList(alSym("=="), alSym("e"), 0), alList(alSym("set!"), alSym("st"), 2), alList(alSym("progn"), alList(alSym("set!"), alSym("sym"), alList(alSym("and"), alList(alSym("shr"), alSym("e"), 4), 4095)), alUnquote(xaR5aVp8lEat([]any{alSym("and"), alSym("e"), 15})), alList(alSym("if"), alList(alSym("u>="), alSym("sym"), 256), alUnquote(xaR5aVp8lCopy()), alList(alSym("let"), alList(alList(alSym("g"), alSym("i64"), alSym("sym"))), alList(alSym("if"), alList(alSym("=="), alSym("mode"), 1), alList(alSym("progn"), alList(alSym("set!"), alSym("px"), alList(alSym("or"), alSym("cpx"), alList(alSym("shl"), alSym("g"), 8))), alUnquote(xaR5aVp8lEmit())), alUnquote(xaR5aVp8lRba()))))))))
}

// Mode 0 (fused G+R at +0, R at +4096, B + const alpha at +8192) pixel body (guards sym >= 256 & primary-only R fusion).
// local
func xaR5aVp8lM0() any {
	return alQuasiquote(alList(alSym("progn"), alList(alSym("set!"), alSym("e"), alList(alSym("zext"), alSym("i64"), alList(alSym("load"), alSym("i32"), alList(alSym("i64->ptr"), alSym("vt")), alList(alSym("shl"), alList(alSym("and"), alSym("bw"), 1023), 2)))), alList(alSym("let"), alList(alList(alSym("g"), alSym("i64"), -1), alList(alSym("r"), alSym("i64"), -1), alList(alSym("sec"), alSym("i64"), 0)), alList(alSym("if"), alList(alSym("and"), alList(alSym("u<"), alSym("e"), 16777216), alList(alSym("=="), alList(alSym("and"), alSym("e"), 15), 15)), alList(alSym("let*"), alList(alList(alSym("sb"), alSym("i64"), alList(alSym("and"), alList(alSym("shr"), alSym("e"), 4), 7)), alList(alSym("ix"), alSym("i64"), alList(alSym("+"), alList(alSym("and"), alList(alSym("shr"), alSym("e"), 8), 65535), alList(alSym("and"), alList(alSym("shr"), alSym("bw"), 10), alList(alSym("-"), alList(alSym("shl"), 1, alSym("sb")), 1))))), alList(alSym("set!"), alSym("sec"), 1), alList(alSym("if"), alList(alSym("or"), alList(alSym("<"), alSym("sb"), 1), alList(alSym(">"), alSym("sb"), 5), alList(alSym("u>="), alSym("ix"), alSym("sec_len"))), alList(alSym("set!"), alSym("e"), 0), alList(alSym("set!"), alSym("e"), alList(alSym("zext"), alSym("i64"), alList(alSym("load"), alSym("i32"), alList(alSym("i64->ptr"), alSym("secp")), alList(alSym("shl"), alSym("ix"), 2))))))), alList(alSym("if"), alList(alSym("=="), alSym("e"), 0), alList(alSym("set!"), alSym("st"), 2), alList(alSym("if"), alList(alSym("!="), alList(alSym("and"), alSym("e"), 2147483648), 0), alList(alSym("progn"), alList(alSym("set!"), alSym("sym"), alList(alSym("and"), alList(alSym("shr"), alSym("e"), 4), 4095)), alList(alSym("if"), alList(alSym("u<"), alSym("sym"), 256), alList(alSym("set!"), alSym("st"), 2), alList(alSym("progn"), alUnquote(xaR5aVp8lEat([]any{alSym("and"), alSym("e"), 15})), alUnquote(xaR5aVp8lCopy())))), alList(alSym("progn"), alList(alSym("set!"), alSym("g"), alList(alSym("and"), alList(alSym("shr"), alSym("e"), 8), 255)), alList(alSym("if"), alList(alSym("and"), alList(alSym("=="), alSym("sec"), 0), alList(alSym("u>="), alSym("e"), 16777216)), alList(alSym("set!"), alSym("r"), alList(alSym("and"), alList(alSym("shr"), alSym("e"), 16), 255))), alUnquote(xaR5aVp8lEat([]any{alSym("and"), alSym("e"), 15})), alList(alSym("if"), alList(alSym("<"), alSym("r"), 0), alList(alSym("progn"), alUnquote(xaR5aVp8lLook(4096, nil)), alList(alSym("if"), alList(alSym("=="), alSym("e"), 0), alList(alSym("set!"), alSym("st"), 2), alList(alSym("progn"), alList(alSym("set!"), alSym("r"), alList(alSym("and"), alList(alSym("shr"), alSym("e"), 16), 255)), alUnquote(xaR5aVp8lEat([]any{alSym("and"), alSym("e"), 15})))))), alList(alSym("if"), alList(alSym(">="), alSym("r"), 0), alList(alSym("progn"), alUnquote(xaR5aVp8lLook(8192, true)), alList(alSym("if"), alList(alSym("=="), alSym("e"), 0), alList(alSym("set!"), alSym("st"), 2), alList(alSym("progn"), alList(alSym("set!"), alSym("q"), alList(alSym("+"), alSym("q"), alList(alSym("and"), alList(alSym("shr"), alSym("e"), 8), 15))), alList(alSym("set!"), alSym("px"), alList(alSym("or"), alList(alSym("and"), alSym("e"), 4278190335), alList(alSym("or"), alList(alSym("shl"), alSym("r"), 16), alList(alSym("shl"), alSym("g"), 8)))), alUnquote(xaR5aVp8lEmit())))))))))))
}

// Selects the prefix group and run end for pixel i, or sets st=1 at image end / st=2 on bad gid.
// local
func xaR5aVp8lTile() any {
	return []any{
		alSym("if"),
		[]any{alSym("u>="), alSym("i"), alSym("n")},
		[]any{alSym("set!"), alSym("st"), 1},
		[]any{
			alSym("let*"),
			[]any{
				[]any{alSym("y"), alSym("i64"), []any{alSym("udiv"), alSym("i"), alSym("w")}},
				[]any{
					alSym("x"),
					alSym("i64"),
					[]any{alSym("-"), alSym("i"), []any{alSym("*"), alSym("y"), alSym("w")}},
				},
				[]any{alSym("gid"), alSym("i64"), 0},
			},
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("sh"), 0},
				[]any{alSym("set!"), alSym("tend"), alSym("n")},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("xe"),
							alSym("i64"),
							[]any{
								alSym("shl"),
								[]any{alSym("+"), []any{alSym("shr"), alSym("x"), alSym("sh")}, 1},
								alSym("sh"),
							},
						},
					},
					[]any{
						alSym("set!"),
						alSym("gid"),
						[]any{
							alSym("zext"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i32"),
								[]any{alSym("i64->ptr"), alSym("pp")},
								[]any{
									alSym("+"),
									alSym("moff"),
									[]any{
										alSym("shl"),
										[]any{
											alSym("+"),
											[]any{alSym("*"), []any{alSym("shr"), alSym("y"), alSym("sh")}, alSym("stride")},
											[]any{alSym("shr"), alSym("x"), alSym("sh")},
										},
										2,
									},
								},
							},
						},
					},
					[]any{
						alSym("set!"),
						alSym("tend"),
						[]any{
							alSym("+"),
							[]any{alSym("-"), alSym("i"), alSym("x")},
							[]any{alSym("if"), []any{alSym("u<"), alSym("xe"), alSym("w")}, alSym("xe"), alSym("w")},
						},
					},
				},
			},
			[]any{
				alSym("if"),
				[]any{alSym("u>="), alSym("gid"), alSym("cnt")},
				[]any{alSym("set!"), alSym("st"), 2},
				[]any{
					alSym("progn"),
					[]any{
						alSym("set!"),
						alSym("mode"),
						[]any{
							alSym("zext"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i32"),
								[]any{alSym("i64->ptr"), alSym("pp")},
								[]any{alSym("+"), 128, []any{alSym("shl"), alSym("gid"), 3}},
							},
						},
					},
					[]any{
						alSym("set!"),
						alSym("cpx"),
						[]any{
							alSym("zext"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i32"),
								[]any{alSym("i64->ptr"), alSym("pp")},
								[]any{alSym("+"), 132, []any{alSym("shl"), alSym("gid"), 3}},
							},
						},
					},
					[]any{
						alSym("set!"),
						alSym("vt"),
						[]any{
							alSym("+"),
							alSym("pp"),
							[]any{alSym("+"), alSym("vtabs_off"), []any{alSym("*"), alSym("gid"), 20480}},
						},
					},
				},
			},
		},
	}
}

// Inlined AArch64 VP8L pixel-stream decoder body for `rt_w1r5_vp8l_dec_ext` (zero dead x86-64 template stub).
func xaR5aVp8lPortBody() any {
	return alQuasiquote(alList(alSym("let*"), alList(alList(alSym("stp"), alSym("i64"), alList(alSym("+"), alSym("dp"), alSym("st_off"))), alList(alSym("p"), alSym("i64"), alSym("p0")), alList(alSym("i"), alSym("i64"), alSym("i0")), alList(alSym("n"), alSym("i64"), alSym("n0")), alList(alSym("cb"), alSym("i64"), alSym("cb0")), alList(alSym("w"), alSym("i64"), alSym("w0")), alList(alSym("sh"), alSym("i64"), alSym("sh0")), alList(alSym("stride"), alSym("i64"), alSym("str0")), alList(alSym("sec_len"), alSym("i64"), alList(alSym("shr"), alList(alSym("-"), alSym("plen"), alList(alSym("+"), alSym("vtabs_off"), alList(alSym("*"), alSym("cnt"), 20480))), 2)), alList(alSym("secp"), alSym("i64"), alList(alSym("+"), alSym("pp"), alList(alSym("+"), alSym("vtabs_off"), alList(alSym("*"), alSym("cnt"), 20480)))), alList(alSym("ccp"), alSym("i64"), alList(alSym("+"), alSym("dp"), alList(alSym("shl"), alSym("n"), 2))), alList(alSym("ccsh"), alSym("i64"), alList(alSym("-"), 32, alSym("cb"))), alList(alSym("safe"), alSym("i64"), alList(alSym("shl"), alList(alSym("-"), alSym("send"), 16), 3)), alList(alSym("st"), alSym("i64"), 0), alList(alSym("tend"), alSym("i64"), 0), alList(alSym("mode"), alSym("i64"), 0), alList(alSym("cpx"), alSym("i64"), 0), alList(alSym("vt"), alSym("i64"), 0), alList(alSym("q"), alSym("i64"), 0), alList(alSym("bw"), alSym("i64"), 0), alList(alSym("e"), alSym("i64"), 0), alList(alSym("sym"), alSym("i64"), 0), alList(alSym("px"), alSym("i64"), 0)), alList(alSym("while"), alList(alSym("=="), alSym("st"), 0), alList(alSym("if"), alList(alSym("u>="), alSym("i"), alSym("tend")), alUnquote(xaR5aVp8lTile()), alList(alSym("if"), alList(alSym("u>"), alSym("p"), alSym("safe")), alList(alSym("set!"), alSym("st"), 1), alList(alSym("progn"), alList(alSym("set!"), alSym("q"), alSym("p")), alUnquote(xaR5aVp8lReload()), alList(alSym("if"), alList(alSym("=="), alSym("mode"), 0), alUnquote(xaR5aVp8lM0()), alUnquote(xaR5aVp8lM12())))))), alList(alSym("let"), alList(alList(alSym("y"), alSym("i64"), alList(alSym("udiv"), alSym("i"), alSym("w")))), alList(alSym("store"), alSym("i64"), alList(alSym("i64->ptr"), alSym("stp")), 0, alSym("p")), alList(alSym("store"), alSym("i64"), alList(alSym("i64->ptr"), alSym("stp")), 8, alSym("i")), alList(alSym("store"), alSym("i64"), alList(alSym("i64->ptr"), alSym("stp")), 16, alList(alSym("-"), alSym("i"), alList(alSym("*"), alSym("y"), alSym("w")))), alList(alSym("store"), alSym("i64"), alList(alSym("i64->ptr"), alSym("stp")), 24, alSym("y")), alList(alSym("store"), alSym("i64"), alList(alSym("i64->ptr"), alSym("stp")), 72, alSym("st")))))
}

