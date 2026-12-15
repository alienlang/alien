// [Alien pure view (go) | 52 fns, 0 structs | 0 effectful]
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
func alWrap(x int64) int64 { return (x << 3) >> 3 } // 61-bit fixnum wrap
func alShl(a, b int64) int64 { return int64(uint64(a) << (uint(b) & 63)) }
func alShr(a, b int64) int64 { return a >> (uint(b) & 63) }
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
	__th_5 := xaSbaS(
		"v-mov 19 24;r3 1319146496 19 16 20;r3 1319146496 19 17 21;r3 1319146496 19 18 22;r2 1328546816 19 19",
		__th_4,
	)
	__th_6 := alCons(xaR4aR2(nop, 28, 19), __th_5)
	__th_7 := xaSbaS(
		"v-mov 19 25;r3 1319146496 19 16 26;r3 1319146496 19 17 27;r3 1319146496 19 18 24;r2 1328546816 19 19",
		__th_6,
	)
	__th_8 := alCons(xaR4aR2(nop, 29, 19), __th_7)
	__th_9 := xaSbaS(
		"v-mov 19 25;r3 1319146496 19 16 24;r3 1319146496 19 17 23;r3 1319146496 19 18 31;r2 1328546816 19 19",
		__th_8,
	)
	return alCons(xaR4aR2(nop, 30, 19), __th_9)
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
	__th_4 := xaSbaS("r2 773924864 3 30", __th_3)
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
	__th_2 := xaSbaS(
		"ci 0 9;bc eq .Lr5a_c9;ci 0 11;bc eq .Lr5a_c11;ci 0 10;bc ne .Lr5a_col_z;ci 5 13;bc eq .Lr5a_nv12;ci 5 3;bc eq .Lr5a_c10r;ci 5 4;bc ne .Lr5a_color;l .Lr5a_c10r;ai 8 4 1;ub 8 8 1 63;ci 8 10;bc lo .Lr5a_col_z;ci 4 20;bc lo .Lr5a_col_z;si 6 8 2;ub 6 6 3 63;ub 6 6 60 59;si 7 4 4;ub 7 7 4 63;ub 7 7 60 59;cr 7 6;bc hs .Lr5a_c10m;mr 6 7;l .Lr5a_c10m;cbz 6 .Lr5a_col_z;ar 9 3 8;ar 10 9 8;ar 11 10 8;ai 2 2 2;mr 12 6;ci 5 3;bc eq .Lr5a_c10a3;ai 1 1 8;b .Lr5a_c10h;l .Lr5a_c10a3;ai 1 1 6;l .Lr5a_c10h",
		__th_1,
	)
	__th_3 := xaR5aDupS4Full(20, 91881, __th_2)
	__th_4 := xaR5aDupS4Full(21, -22554, __th_3)
	__th_5 := xaR5aDupS4Full(22, -46802, __th_4)
	__th_6 := xaR5aDupS4Full(23, 116130, __th_5)
	__th_7 := xaR5aDupS4Full(24, 32768, __th_6)
	__th_8 := xaSbaS(
		"mz 14 128 0;r2 1308756992 26 14;mz 14 8 0;r2 1308756992 27 14;movn 13 0 0;mz 14 255 0;r2 1308691456 19 14;l .Lr5a_c10lp",
		__th_7,
	)
	__th_9 := xaR5aFancyCh(3, 9, 4, 5, true, __th_8)
	__th_10 := xaR5aFancyCh(10, 11, 6, 7, true, __th_9)
	__th_11 := xaSbaS("r2 1019282432 0 2;r2 1862837248 1 0;r2 789095424 0 0", __th_10)
	__th_12 := xaR5aJpegYcc8(0, 4, 6, __th_11)
	__th_13 := xaSbaS("r2 773924864 16 28;r2 773924864 17 29;r2 773924864 18 30", __th_12)
	__th_14 := xaR5aJpegYcc8(1, 5, 7, __th_13)
	__th_15 := xaSbaS(
		"r2 1847666688 16 28;r2 1847666688 17 29;r2 1847666688 18 30;ci 5 4;bc eq .Lr5a_c10s4;ru 1285505072;b .Lr5a_c10nx;l .Lr5a_c10s4;ru 1285488688;l .Lr5a_c10nx;ai 3 3 8;ai 9 9 8;ai 10 10 8;ai 11 11 8;si 12 12 16;cbnz 12 .Lr5a_c10lp;mr 0 6;b .Lr5a_col_r;l .Lr5a_c9;ci 5 3;bc eq .Lr5a_c9ok;ci 5 4;bc ne .Lr5a_col_z;l .Lr5a_c9ok;ub 6 4 4 63;ub 6 6 60 59;cbz 6 .Lr5a_col_z;ar 9 3 4;mr 12 6",
		__th_14,
	)
	__th_16 := xaR5aDupS4Full(20, 91881, __th_15)
	__th_17 := xaR5aDupS4Full(21, -22554, __th_16)
	__th_18 := xaR5aDupS4Full(22, -46802, __th_17)
	__th_19 := xaR5aDupS4Full(23, 116130, __th_18)
	__th_20 := xaR5aDupS4Full(24, 32768, __th_19)
	__th_21 := xaSbaS(
		"mz 14 128 0;r2 1308756992 26 14;mz 14 255 0;r2 1308691456 19 14;l .Lr5a_c9lp;r2 1019282432 0 2;r2 1862837248 1 0;r2 789095424 0 0;r2 1019282432 4 3;r2 1862837248 5 4;r2 789095424 4 4;v-sub h8 4 4 26;v-sub h8 5 5 26;r2 1019282432 6 9;r2 1862837248 7 6;r2 789095424 6 6;v-sub h8 6 6 26;v-sub h8 7 7 26",
		__th_20,
	)
	__th_22 := xaR5aJpegYcc8(0, 4, 6, __th_21)
	__th_23 := xaSbaS("r2 773924864 16 28;r2 773924864 17 29;r2 773924864 18 30", __th_22)
	__th_24 := xaR5aJpegYcc8(1, 5, 7, __th_23)
	return xaSbaS(
		"r2 1847666688 16 28;r2 1847666688 17 29;r2 1847666688 18 30;ci 5 4;bc eq .Lr5a_c9s4;ru 1285505072;b .Lr5a_c9nx;l .Lr5a_c9s4;ru 1285488688;l .Lr5a_c9nx;si 12 12 16;cbnz 12 .Lr5a_c9lp;mr 0 6;b .Lr5a_col_r",
		__th_24,
	)
}

// Emit AArch64 NEON `flt 11 bpp=11` RGB24 -> 4:2:0 YCbCr strip pair (16px/iter, exact +1/+2 chroma bias).
// Entry: x1=y0p, x2=s0p, x3=s1p, x4=rb, x5=bpp, x15=fbm>>12 (bits 0..3=cr, bits 4..27=pw_s).
// local
func xaR5aColorRgb420Onto(acc any) any {
	__th_1 := acc
	__th_2 := xaSbaS(
		"l .Lr5a_c11;ci 5 11;bc ne .Lr5a_col_z;ub 17 4 4 63;ub 17 17 60 59;cbz 17 .Lr5a_col_z;si 31 31 64;ub 7 15 0 3;ub 8 15 4 27;ar 9 1 8;mul 10 7 8;sr 10 1 10;mul 11 7 8;sr 10 10 11;al 10 10 8 4;ub 11 8 1 63;mul 11 7 11;ar 10 10 11;al 11 10 8 2",
		__th_1,
	)
	__th_3 := xaR5aHoistRgbYcc(__th_2)
	__th_4 := xaSbaS("mr 12 17;l .Lr5a_c11lp;mr 6 2;ru 1279279296", __th_3)
	__th_5 := xaR5aYccRow8(nil, 16, __th_4)
	__th_6 := xaR5aYccRow8(true, 16, __th_5)
	__th_7 := xaSbaS("str-q 6 1 0;str-q 7 31 0;mr 6 3;ru 1279279296", __th_6)
	__th_8 := xaR5aYccRow8(nil, 48, __th_7)
	__th_9 := xaR5aYccRow8(true, 48, __th_8)
	return xaSbaS(
		"str-q 6 9 0;str-q 7 31 32;mz 13 0 0;l .Lr5a_c11c;ai 14 31 0;al 14 14 13 1;lb 0 14 0;lb 15 14 1;ar 0 0 15;lb 15 14 32;ar 0 0 15;lb 15 14 33;ar 0 0 15;ub 15 13 0 0;ai 15 15 1;ar 0 0 15;ub 0 0 2 63;str-rb 0 10 13 0;lb 0 14 16;lb 15 14 17;ar 0 0 15;lb 15 14 48;ar 0 0 15;lb 15 14 49;ar 0 0 15;ub 15 13 0 0;ai 15 15 1;ar 0 0 15;ub 0 0 2 63;str-rb 0 11 13 0;ai 13 13 1;ci 13 8;bc lo .Lr5a_c11c;ai 1 1 16;ai 9 9 16;ai 2 2 48;ai 3 3 48;ai 10 10 8;ai 11 11 8;si 12 12 16;cbnz 12 .Lr5a_c11lp;ai 31 31 64;mr 0 17;b .Lr5a_col_r",
		__th_9,
	)
}

// Helper: emit AArch64 block address & table setup for flt=16 modes 0..3 (4:2:0), 4 (4:4:4), 5 (4:2:2), 6 (Gray), 7..9 (4:4:4 1/2..1/8).
// local
func xaR5aJdecBlkAddr(acc any) any {
	__th_1 := acc
	__th_2 := xaSbaS(
		"l .Lr5a_jdb_lp;lx 1 31 512;lx 7 31 616;lx 9 31 744;ci 9 4;bc hs .Lr5a_jdb_ext;ci 7 4;bc hs .Lr5a_jdb_c;mz 10 4 0;sr 10 10 9;lslv 0 26 10;ar 6 19 0;si 10 10 1;mz 2 1 0;lslv 2 2 10;sx 2 31 752;ub 2 7 0 0;lslv 2 2 10;ar 6 6 2;ci 7 2;bc lo .Lr5a_jdb_y0;lslv 2 1 10;ar 6 6 2;l .Lr5a_jdb_y0;sx 6 31 632;sx 1 31 640;mz 2 0 0;sx 2 31 624;add-i12 2 21 4;sx 2 31 648;sx 21 31 656;add-i12 2 21 4;ai 2 2 512;sx 2 31 664;b .Lr5a_jdb_go;l .Lr5a_jdb_ext;ci 9 5;bc eq .Lr5a_jdb_m5;mz 10 3 0;ci 9 7;bc lo .Lr5a_jdb_m4;mz 10 9 0;sr 10 10 9;l .Lr5a_jdb_m4;mz 2 1 0;lslv 2 2 10;sx 2 31 752;lslv 0 26 10;ar 6 19 0;cbz 7 .Lr5a_jdb_y0;lslv 2 1 10;ar 6 6 2;ci 7 1;bc eq .Lr5a_jdb_m41;ar 6 6 1;l .Lr5a_jdb_m41;ar 1 1 1;ai 7 7 3;b .Lr5a_jdb_c2;l .Lr5a_jdb_m5;mz 2 8 0;sx 2 31 752;ci 7 2;bc hs .Lr5a_jdb_m5c;al 6 19 26 4;al 6 6 7 3;b .Lr5a_jdb_y0;l .Lr5a_jdb_m5c;al 6 19 26 3;al 6 6 1 3;ci 7 2;bc eq .Lr5a_jdb_m51;al 6 6 1 2",
		__th_1,
	)
	return xaSbaS(
		"l .Lr5a_jdb_m51;ub 1 1 1 63;ai 7 7 2;b .Lr5a_jdb_c2;l .Lr5a_jdb_c;cbnz 9 .Lr5a_jdb_cs;al 6 19 26 3;al 6 6 1 4;ci 7 4;bc eq .Lr5a_jdb_cb;al 6 6 1 2;l .Lr5a_jdb_cb;ub 1 1 1 63;mz 2 8 0;sx 2 31 752;b .Lr5a_jdb_c2;l .Lr5a_jdb_cs;mz 10 4 0;sr 10 10 9;lslv 0 26 10;ar 6 19 0;lslv 2 1 10;ar 6 6 2;ci 7 4;bc eq .Lr5a_jdb_cs1;ar 6 6 1;l .Lr5a_jdb_cs1;mz 2 1 0;lslv 2 2 10;sx 2 31 752;ar 1 1 1;l .Lr5a_jdb_c2;sx 6 31 632;sx 1 31 640;si 7 7 3;sx 7 31 624;add-i12 2 21 4;ai 2 2 256;sx 2 31 648;add-i12 2 21 2;sx 2 31 656;add-i12 2 21 4;ai 2 2 1536;sx 2 31 664;l .Lr5a_jdb_go",
		__th_2,
	)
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
		return xaSbaS("r2 773924864 20 20;str-d 20 0 0;ar 0 0 1", __th_5)
	}
	return row(row(row(row(a1, 0, 16), 1, 17), 2, 18), 3, 19)
}

// Emit NEON 4x4 IDCT clamp-and-store ([sp+0,32,64,96] -> [x0], stride x1, 4x str-s).
// local
func xaR5aIdctSt4(acc any) any {
	b0 := xaR5aTrn4x4(
		func() any {
			__th_1 := acc
			return xaSbaS("ldr-q 0 31 0;ldr-q 1 31 32;ldr-q 2 31 64;ldr-q 3 31 96", __th_1)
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
		return xaSbaS("r2 773924864 20 20;ru 3170893844;ar 0 0 1", __th_3)
	}
	return r4(r4(r4(r4(b0, 0), 1), 2), 3)
}

// Emit NEON 8x8 u8 block load - 128 + transpose into [sp+256..511] (replaces 64-iter scalar load loop in flt 15!).
// local
func xaR5aJencLd8x8Neon(acc any) any {
	half := func(a any, dst0 any, dst4 any) any {
		a0 := func() any {
			__th_1 := a
			return xaSbaS(
				"ldr-d 0 6 0;ar 6 6 8;ldr-d 1 6 0;ar 6 6 8;ldr-d 2 6 0;ar 6 6 8;ldr-d 3 6 0;ar 6 6 8;r2 789095424 0 0;r2 789095424 1 1;r2 789095424 2 2;r2 789095424 3 3;v-sub h8 0 0 26;v-sub h8 1 1 26;v-sub h8 2 2 26;v-sub h8 3 3 26;r2 1326490624 16 0;r2 1326490624 17 1;r2 1326490624 18 2;r2 1326490624 19 3;r2 252748800 0 0;r2 252748800 1 1;r2 252748800 2 2;r2 252748800 3 3",
				__th_1,
			)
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
		return xaSbaS("mz 10 128 0;r2 1308756992 26 10", __th_1)
	}(), 256, 384), 272, 400)
}

// Emit AArch64 NEON `flt 16` Baseline JPEG MCU-row decoder (modes 0..3=4:2:0, 4=4:4:4, 5=4:2:2, 6=Gray, 7..9=4:4:4 scaled).
// local
func xaR5aJdecRowOnto(acc any) any {
	a0 := xaR5aJdecBlkAddr(
		func() any {
			__th_1 := acc
			return xaSbaS(
				"l .Lr5a_jdec_row;si 31 31 768;sx 19 31 680;sx 20 31 688;sx 21 31 696;sx 22 31 704;sx 23 31 712;sx 24 31 720;sx 25 31 728;sx 26 31 736;mr 19 1;mr 20 2;mr 21 3;ub 0 15 0 3;sx 0 31 744;ub 0 15 4 27;sx 0 31 512;ub 0 15 28 51;sx 0 31 520;ar 8 19 4;sx 8 31 528;lx 22 8 0;ar 22 20 22;lx 24 8 8;lx 25 8 16;cbnz 25 .Lr5a_jdi_sh;mz 24 0 0;b .Lr5a_jdi_dn;l .Lr5a_jdi_sh;mz 1 64 0;sr 1 1 25;lslv 24 24 1;l .Lr5a_jdi_dn;lx 0 8 24;sx 0 31 592;lx 0 8 32;sx 0 31 600;lx 0 8 40;sx 0 31 608;lx 0 8 56;ar 0 20 0;sx 0 31 536;si 23 0 4;mz 26 0 0;l .Lr5a_jdm_lp;lx 1 31 520;cr 26 1;bc hs .Lr5a_jd_ok;sx 22 31 544;sx 24 31 552;sx 25 31 560;lx 0 31 592;sx 0 31 568;lx 0 31 600;sx 0 31 576;lx 0 31 608;sx 0 31 584;mz 0 0 0;sx 0 31 616",
				__th_1,
			)
		}(),
	)
	a1 := xaR5aJdecHuff(a0)
	a2 := func() any {
		__th_1 := a1
		return xaSbaS(
			"cbnz 17 .Lr5a_jdi_fl;lx 0 31 672;ai 0 0 4;sb 0 0 3 63;ai 0 0 128;ci 0 0;bc ge .Lr5a_jdc_lo;mz 0 0 0;l .Lr5a_jdc_lo;ci 0 255;bc le .Lr5a_jdc_hi;mz 0 255 0;l .Lr5a_jdc_hi;r2 1308691456 0 0;lx 6 31 632;lx 1 31 640;lx 7 31 752;ci 7 1;bc ne .Lr5a_jdc_s2;str-b 0 6 0;b .Lr5a_jdb_nx;l .Lr5a_jdc_s2;ci 7 8;bc eq .Lr5a_jdc_st;orr-r-lsl 0 0 0 8;ci 7 2;bc ne .Lr5a_jdc_s4;str-h 0 6 0;ar 6 6 1;str-h 0 6 0;b .Lr5a_jdb_nx;l .Lr5a_jdc_s4;orr-r-lsl 0 0 0 16;sw 0 6 0;ar 6 6 1;sw 0 6 0;ar 6 6 1;sw 0 6 0;ar 6 6 1;sw 0 6 0;b .Lr5a_jdb_nx;l .Lr5a_jdc_st;str-d 0 6 0;ar 6 6 1;si 7 7 1;cbnz 7 .Lr5a_jdc_st;b .Lr5a_jdb_nx;l .Lr5a_jdi_fl;lx 0 31 672;ai 11 0 1024;ci 11 2047;bc hi .Lr5a_jd_rb;lx 7 31 752;ci 7 4;bc eq .Lr5a_jdi_4;ci 7 2;bc eq .Lr5a_jdi_2",
			__th_1,
		)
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
			return xaSbaS("b .Lr5a_jitr0;l .Lr5a_jdi_2", __th_1)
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
			return xaSbaS("b .Lr5a_jist0;l .Lr5a_jdi_2b", __th_1)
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
		return xaSbaS("b .Lr5a_jdb_nx;l .Lr5a_jist4", __th_1)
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
	__th_3 := xaSbaS(
		"al 6 26 26 1;al 6 20 6 4;lx 8 31 1032;ai 9 31 640;ai 10 31 896;ai 11 31 960;mz 12 8 0;l .Lr5a_r16lp;ru 1279279296",
		__th_2,
	)
	__th_4 := xaR5aYccRow8(nil, 16, __th_3)
	__th_5 := xaR5aYccRow8(true, 16, __th_4)
	__th_6 := xaSbaS("str-q 6 9 0;str-q 7 31 0;ar 6 6 8;ru 1279279296", __th_5)
	__th_7 := xaR5aYccRow8(nil, 48, __th_6)
	__th_8 := xaR5aYccRow8(true, 48, __th_7)
	return xaSbaS(
		"str-q 6 9 16;str-q 7 31 32;ar 6 6 8;ai 9 9 32;mz 13 0 0;l .Lr5a_r16c;ai 14 31 0;al 14 14 13 1;lb 0 14 0;lb 1 14 1;ar 0 0 1;lb 1 14 32;ar 0 0 1;lb 1 14 33;ar 0 0 1;ub 1 13 0 0;ai 1 1 1;ar 0 0 1;ub 0 0 2 63;str-rb 0 10 13 0;lb 0 14 16;lb 1 14 17;ar 0 0 1;lb 1 14 48;ar 0 0 1;lb 1 14 49;ar 0 0 1;ub 1 13 0 0;ai 1 1 1;ar 0 0 1;ub 0 0 2 63;str-rb 0 11 13 0;ai 13 13 1;ci 13 8;bc lo .Lr5a_r16c;ai 10 10 8;ai 11 11 8;si 12 12 1;cbnz 12 .Lr5a_r16lp;b .Lr5a_je_nrgb",
		__th_8,
	)
}

// Emit inline NEON 8x8 RGB24 -> 192B L1 stack [sp+640..831] (Y[64]|Cb[64]|Cr[64]) for flt 15 mode=13 (exact 24B/row ld3!).
// local
func xaR5aJencRgb8(acc any) any {
	__th_1 := acc
	__th_2 := xaSbaS("l .Lr5a_je_rgb8", __th_1)
	__th_3 := xaR5aHoistRgbYcc(__th_2)
	__th_4 := xaSbaS(
		"al 6 26 26 1;al 6 20 6 3;lx 8 31 1032;ai 9 31 640;ai 10 31 704;ai 11 31 768;mz 12 8 0;l .Lr5a_r8lp;ru 205537472;r2 789095424 3 0;r2 789095424 4 1;r2 789095424 5 2",
		__th_3,
	)
	__th_5 := xaR5aYcc4Half(nil, __th_4)
	__th_6 := xaR5aYcc4Half(true, __th_5)
	return xaSbaS(
		"r2 773924864 6 28;str-d 6 9 0;r2 773924864 7 29;str-d 7 10 0;r2 773924864 3 30;str-d 3 11 0;ar 6 6 8;ai 9 9 8;ai 10 10 8;ai 11 11 8;si 12 12 1;cbnz 12 .Lr5a_r8lp;b .Lr5a_je_nrgb",
		__th_6,
	)
}

// Emit 4-wide NEON quantization + early-exit zigzag scatter for 64 FDCT s32 coeffs at [sp+0..255] -> [sp+512..639] + x27.
// local
func xaR5aJencQuantNeon(acc any) any {
	__th_1 := acc
	return xaSbaS(
		"lx 0 31 1064;mr 10 21;cbz 0 .Lr5a_jeq_y;ai 10 10 384;l .Lr5a_jeq_y;ai 8 21 1600;ai 9 31 512;ai 7 31 0;mz 15 1 0;mz 27 0 0;mz 6 0 0;l .Lr5a_jeq_lp;ldr-q 0 7 0;al 11 10 6 1;ldr-d 2 11 0;ldr-d 3 11 128;ldr-d 4 11 256;r2 789619712 2 2;r2 789619712 3 3;r2 789619712 4 4;v-sshr s4 5 0 31;e 1 0 5;s 1 1 5;a 1 1 2;u 1 1 1;m 1 1 3;u 1 1 16;m 1 1 4;u 1 1 16;e 1 1 5;s 1 1 5;r2 241248256 1 1;fmov-xd 0 1;cbz 0 .Lr5a_jeq_nx;mr 11 6;l .Lr5a_jeq_sc;ub 1 0 0 15;cbz 1 .Lr5a_jeq_sn;ldr-rb 12 8 11 0;str-rh 1 9 12 1;lslv 14 15 12;orr-r 27 27 14;l .Lr5a_jeq_sn;ub 0 0 16 63;ai 11 11 1;cbnz 0 .Lr5a_jeq_sc;l .Lr5a_jeq_nx;ai 7 7 16;ai 6 6 4;ci 6 64;bc lo .Lr5a_jeq_lp",
		__th_1,
	)
}

// Emit AArch64 Pass-1 Opt-Huffman u32 tokens + histogram increments (modes 4/5/15) with branchless sign-magnitude.
// local
func xaR5aJencTok(acc any) any {
	__th_1 := acc
	__th_2 := xaSbaS(
		"l .Lr5a_je_tok;ai 12 19 64;mz 0 0 0;ub 11 27 0 0;cbz 11 .Lr5a_jt_dcz;ldr-h 0 31 512;sb 0 0 0 15;l .Lr5a_jt_dcz;lx 7 31 1064;ai 11 31 1072;al 11 11 7 3;lx 2 11 0;sx 0 11 0;sr 0 0 2;ai 6 0 2047;ci 6 4094;bc hi .Lr5a_je_err;mz 1 0 0;mz 2 0 0;cbz 0 .Lr5a_jt_dem;sb 6 0 63 63;eor-r 2 0 6;sr 2 2 6;clz 3 2;mz 11 64 0;sr 1 11 3;ar 2 0 6;lslv 2 2 3;lsrv 2 2 3;l .Lr5a_jt_dem;mz 11 0 0;cbz 7 .Lr5a_jt_db0;mz 11 256 0;l .Lr5a_jt_db0;ar 11 11 1;ldr-rw 0 12 11 1;ai 0 0 1;str-rw 0 12 11 1;orr-r-lsl 2 2 1 12;orr-r-lsl 2 2 11 16;sw 2 22 0;ai 22 22 4;mz 10 512 0;cbz 7 .Lr5a_jt_ab0;mz 10 768 0;l .Lr5a_jt_ab0;ub 27 27 1 63;mz 13 0 0;cbz 27 .Lr5a_jt_aend;l .Lr5a_jt_alp;rbit 8 27;clz 8 8;si 11 27 1;and-r 27 27 11;sr 9 8 13;ai 13 8 1;ai 11 31 514;al 11 11 8 1;ldr-h 14 11 0;sb 14 14 0 15;ai 6 14 1023;ci 6 2046;bc hi .Lr5a_je_err;l .Lr5a_jt_zrl;ci 9 16;bc lo .Lr5a_jt_asym;si 9 9 16;ai 11 10 240;ldr-rw 0 12 11 1",
		__th_1,
	)
	return xaSbaS(
		"ai 0 0 1;str-rw 0 12 11 1;orr-r-lsl 2 31 11 16;sw 2 22 0;ai 22 22 4;b .Lr5a_jt_zrl;l .Lr5a_jt_asym;sb 6 14 63 63;eor-r 2 14 6;sr 2 2 6;clz 3 2;mz 11 64 0;sr 1 11 3;ar 2 14 6;lslv 2 2 3;lsrv 2 2 3;orr-r-lsl 11 1 9 4;ar 11 11 10;ldr-rw 0 12 11 1;ai 0 0 1;str-rw 0 12 11 1;orr-r-lsl 2 2 1 12;orr-r-lsl 2 2 11 16;sw 2 22 0;ai 22 22 4;cbnz 27 .Lr5a_jt_alp;l .Lr5a_jt_aend;ci 13 63;bc ge .Lr5a_je_bdn;ldr-rw 0 12 10 1;ai 0 0 1;str-rw 0 12 10 1;orr-r-lsl 2 31 10 16;sw 2 22 0;ai 22 22 4",
		__th_2,
	)
}

// Emit AArch64 NEON `flt 15 mode=0/1/4/5/11/12/13/15` fused JPEG fast & opt encoder (Gray8, Y420, RGB24->Y420, Y444).
// local
func xaR5aJencRowOnto(acc any) any {
	a0 := func() any {
		__th_1 := acc
		return xaSbaS(
			"l .Lr5a_jenc_row;si 31 31 1216;sx 19 31 1120;sx 20 31 1128;sx 21 31 1136;sx 22 31 1144;sx 23 31 1152;sx 24 31 1160;sx 25 31 1168;sx 26 31 1176;sx 27 31 1184;mr 19 1;mr 20 2;mr 21 3;sx 5 31 1024;ub 0 15 4 27;sx 0 31 1032;sx 4 31 1040;lw 22 19 0;ar 22 19 22;lw 23 19 4;ar 23 19 23;mz 0 0 0;ci 5 4;bc eq .Lr5a_je_io;ci 5 5;bc eq .Lr5a_je_io;ci 5 15;bc ne .Lr5a_je_nf;l .Lr5a_je_io;mz 0 1 0;si 23 23 1600;b .Lr5a_je_rs;l .Lr5a_je_nf;si 23 23 3072;l .Lr5a_je_rs;sx 0 31 1048;ldur-x 24 19 12;lw 25 19 20;lw 0 19 28;si 0 0 2048;sx 0 31 1072;lw 0 19 32;si 0 0 2048;sx 0 31 1080;lw 0 19 36;si 0 0 2048;sx 0 31 1088;mz 26 0 0;l .Lr5a_jem_lp;lx 0 31 1040;cr 26 0;bc hs .Lr5a_je_dn;cr 22 23;bc hi .Lr5a_je_dn;lx 0 31 1024;ci 0 13;bc eq .Lr5a_je_rgb8;ci 0 11;bc eq .Lr5a_je_r16g;ci 0 15;bc ne .Lr5a_je_nrgb;l .Lr5a_je_r16g",
			__th_1,
		)
	}()
	a1 := func() any {
		__th_1 := xaR5aJencRgb8(xaR5aJencRgb16(a0))
		__th_2 := xaSbaS(
			"l .Lr5a_je_nrgb;mz 0 0 0;sx 0 31 1056;l .Lr5a_jeb_lp;lx 5 31 1024;lx 7 31 1056;cbz 5 .Lr5a_jeb_g;ci 5 4;bc ne .Lr5a_jeb_y4;l .Lr5a_jeb_g;al 6 20 26 3;lx 8 31 1032;mz 0 0 0;sx 0 31 1064;b .Lr5a_jeb_ld;l .Lr5a_jeb_y4;ci 5 12;bc eq .Lr5a_jeb_s2;ci 5 13;bc eq .Lr5a_jeb_r8;ci 5 11;bc eq .Lr5a_jeb_r16;ci 5 15;bc eq .Lr5a_jeb_r16;lx 8 31 1032;ci 7 4;bc hs .Lr5a_jeb_s1c;al 6 20 26 4;ub 0 7 0 0;al 6 6 0 3;ci 7 2;bc lo .Lr5a_jeb_s1y;al 6 6 8 3;l .Lr5a_jeb_s1y;mz 0 0 0;sx 0 31 1064;b .Lr5a_jeb_ld;l .Lr5a_jeb_s1c;al 6 20 26 3;al 6 6 8 4;ci 7 4;bc eq .Lr5a_jeb_s1cb;al 6 6 8 2;l .Lr5a_jeb_s1cb;ub 8 8 1 63;si 0 7 3;sx 0 31 1064;b .Lr5a_jeb_ld;l .Lr5a_jeb_s2;lx 8 31 1032;al 6 20 26 3;cbz 7 .Lr5a_jeb_s2g;al 6 6 8 3;ci 7 1;bc eq .Lr5a_jeb_s2g;al 6 6 8 3;l .Lr5a_jeb_s2g;sx 7 31 1064;b .Lr5a_jeb_ld;l .Lr5a_jeb_r8;ai 6 31 640;al 6 6 7 6;mz 8 8 0;sx 7 31 1064;b .Lr5a_jeb_ld;l .Lr5a_jeb_r16;ci 7 4",
			__th_1,
		)
		__th_3 := xaSbaS(
			"bc hs .Lr5a_jeb_r16c;ai 6 31 640;ub 0 7 0 0;al 6 6 0 3;ci 7 2;bc lo .Lr5a_jeb_r16y;ai 6 6 128;l .Lr5a_jeb_r16y;mz 8 16 0;mz 0 0 0;sx 0 31 1064;b .Lr5a_jeb_ld;l .Lr5a_jeb_r16c;ai 6 31 896;ci 7 4;bc eq .Lr5a_jeb_r16cb;ai 6 6 64;l .Lr5a_jeb_r16cb;mz 8 8 0;si 0 7 3;sx 0 31 1064;l .Lr5a_jeb_ld",
			__th_2,
		)
		return xaR5aJencLd8x8Neon(__th_3)
	}()
	a2 := xaR5aFdctPassOnto(a1, ".Lr5a_jfp1", 256, 0, nil)
	a3 := xaR5aTrnQuad(xaR5aTrnQuad(xaR5aTrnQuad(xaR5aTrnQuad(a2, 0, 256), 16, 384), 128, 272), 144, 400)
	a4 := xaR5aFdctPassOnto(a3, ".Lr5a_jfp2", 256, 0, true)
	__th_1 := func() any {
		__th_1 := xaR5aJencQuantNeon(a4)
		return xaSbaS("lx 0 31 1048;cbnz 0 .Lr5a_je_tok", __th_1)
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
	__th_2 := xaSbaS("ru 215973988", __th_1)
	__th_3 := alCons([]any{alSym("tbnz"), 7, 1, lsw}, __th_2)
	__th_4 := xaSbaS("ru 1308899460;ru 1308965030", __th_3)
	__th_5 := alCons([]any{alSym("b"), ldn}, __th_4)
	__th_6 := alCons([]any{alSym("lbl"), lsw}, __th_5)
	__th_7 := xaSbaS("ru 1308899462;ru 1308965028", __th_6)
	__th_8 := alCons([]any{alSym("lbl"), ldn}, __th_7)
	return xaSbaS(
		"r2 1862837248 5 4;r2 789095424 4 4;r2 1862837248 7 6;r2 789095424 6 6;r2 1019282432 0 2;r2 1862837248 1 0;r2 789095424 0 0",
		__th_8,
	)
}

// Emit AArch64 NEON `flt 10 bpp=13` 16-pixel semi-planar NV12/NV21 -> RGBA32 (`ld2` + `st4.16b`, 64B/iter).
// Entry: x1=dp, x2=yp, x3=uvp, x4=w, x15=subm (0=NV12 studio, 1=NV12 full, 2=NV21 studio, 3=NV21 full).
// local
func xaR5aNv12Onto(acc any) any {
	__th_1 := acc
	__th_2 := xaSbaS(
		"l .Lr5a_nv12;ub 6 4 4 63;ub 6 6 60 59;cbz 6 .Lr5a_col_z;ub 7 15 0 3;mr 12 6;ru 1325918195;tbnz 7 0 .Lr5a_nvf",
		__th_1,
	)
	__th_3 := xaR5aDupS4Full(20, 19077, __th_2)
	__th_4 := xaR5aDupS4Full(21, 26149, __th_3)
	__th_5 := xaR5aDupS4Full(22, 6419, __th_4)
	__th_6 := xaR5aDupS4Full(23, 13320, __th_5)
	__th_7 := xaR5aDupS4Full(24, 33050, __th_6)
	__th_8 := xaR5aDupS4Full(25, -14234, __th_7)
	__th_9 := xaR5aDupS4Full(26, 8708, __th_8)
	__th_10 := xaSbaS("l .Lr5a_nvs_lp", __th_9)
	__th_11 := xaR5aNv12Ld(".Lr5a_nvs", __th_10)
	__th_12 := xaR5aDupS4Full(18, -17685, __th_11)
	__th_13 := xaR5aVp8Yuv8(0, 4, 6, __th_12)
	__th_14 := xaSbaS("v-mov 0 28;v-mov 4 29;v-mov 6 30", __th_13)
	__th_15 := xaR5aVp8Yuv8(1, 5, 7, __th_14)
	__th_16 := xaSbaS(
		"r2 773924864 16 0;r2 773924864 17 4;r2 773924864 18 6;r2 1847666688 16 28;r2 1847666688 17 29;r2 1847666688 18 30;ru 1285488688;si 12 12 16;cbnz 12 .Lr5a_nvs_lp;mr 0 6;b .Lr5a_col_r;l .Lr5a_nvf",
		__th_15,
	)
	__th_17 := xaR5aDupS4Full(20, 91881, __th_16)
	__th_18 := xaR5aDupS4Full(21, -22554, __th_17)
	__th_19 := xaR5aDupS4Full(22, -46802, __th_18)
	__th_20 := xaR5aDupS4Full(23, 116130, __th_19)
	__th_21 := xaR5aDupS4Full(24, 32768, __th_20)
	__th_22 := xaSbaS("mz 14 128 0;r2 1308756992 26 14;l .Lr5a_nvf_lp", __th_21)
	__th_23 := xaR5aNv12Ld(".Lr5a_nvf", __th_22)
	__th_24 := xaSbaS("v-sub h8 4 4 26;v-sub h8 5 5 26;v-sub h8 6 6 26;v-sub h8 7 7 26", __th_23)
	__th_25 := xaR5aJpegYcc8(0, 4, 6, __th_24)
	__th_26 := xaSbaS("r2 773924864 16 28;r2 773924864 17 29;r2 773924864 18 30", __th_25)
	__th_27 := xaR5aJpegYcc8(1, 5, 7, __th_26)
	return xaSbaS(
		"r2 1847666688 16 28;r2 1847666688 17 29;r2 1847666688 18 30;ru 1285488688;si 12 12 16;cbnz 12 .Lr5a_nvf_lp;mr 0 6;b .Lr5a_col_r",
		__th_27,
	)
}

// Top-level AArch64 NEON color leaf (`rt_r5_color_hw`: flt 9/10/11 row & strip color kernels).
// local
func xaR5aColorIr(lbl any) any {
	return reverse(
		func() any {
			__th_1 := []any{[]any{alSym("lbl"), lbl}}
			__th_2 := xaSbaS("ub 15 0 12 63;ub 5 0 4 7;ub 0 0 0 3", __th_1)
			__th_3 := xaR5aColorRowOnto(__th_2)
			__th_4 := xaR5aColorRgb420Onto(__th_3)
			__th_5 := xaR5aColorOnto(__th_4)
			__th_6 := xaR5aNv12Onto(__th_5)
			return xaSbaS("l .Lr5a_col_z;mz 0 0 0;l .Lr5a_col_r;sx 31 28 224;ret", __th_6)
		}(),
	)
}

// Emit AArch64 NEON `flt 19 mode=2` (bpp=8 on rt_r5_jdec_hw) 8x8 Progressive Strip IDCT reusing Wave M1A NEON IDCT!
// local
func xaR5aJprogIdctOnto(acc any) any {
	a0 := func() any {
		__th_1 := acc
		__th_2 := xaSbaS(
			"l .Lr5a_jprog_idct;si 31 31 640;sx 19 31 512;sx 20 31 520;sx 21 31 528;sx 22 31 536;sx 23 31 544;sx 24 31 552;sx 25 31 560;sx 26 31 568;sx 27 31 576;mr 19 1;mr 20 2;mr 21 3;mr 22 15;mr 23 4;ub 24 15 61 60;mz 25 0 0;l .Lr5a_jpi_by;cr 25 23;bc hs .Lr5a_jpi_dn;mz 26 0 0;l .Lr5a_jpi_bx;cr 26 22;bc hs .Lr5a_jpi_byn;mul 6 25 22;ar 6 6 26;al 6 20 6 7;ub 0 25 61 60;mul 27 0 24;al 27 27 26 3;ar 27 27 19;lx 0 6 0;ub 0 0 16 63;mz 7 8 0;l .Lr5a_jpi_dck;ar 1 6 7;lx 1 1 0;orr-r 0 0 1;ai 7 7 8;ci 7 128;bc lo .Lr5a_jpi_dck;cbnz 0 .Lr5a_jpi_fl;ldr-h 0 6 0;sb 0 0 0 15;ldr-h 1 21 0;sb 1 1 0 15;mul 0 0 1;ai 0 0 4;sb 0 0 3 63;ai 0 0 128;ci 0 0;bc ge .Lr5a_jpi_dc1;mz 0 0 0;l .Lr5a_jpi_dc1;ci 0 255;bc le .Lr5a_jpi_dc2;mz 0 255 0;l .Lr5a_jpi_dc2;r2 1308691456 0 0;mr 1 27;mz 2 8 0;l .Lr5a_jpi_dcl;str-d 0 1 0;ar 1 1 24;si 2 2 1;cbnz 2 .Lr5a_jpi_dcl;b .Lr5a_jpi_bxn;l .Lr5a_jpi_fl;mz 7 0 0;ai 8 21 128",
			__th_1,
		)
		return xaSbaS(
			"l .Lr5a_jpi_sc;al 9 6 7 1;ldr-h 0 9 0;sb 0 0 0 15;al 10 21 7 1;ldr-h 1 10 0;sb 1 1 0 15;mul 0 0 1;ar 11 8 7;lb 2 11 0;ai 12 31 0;al 12 12 2 2;sw 0 12 0;ai 7 7 1;ci 7 64;bc lo .Lr5a_jpi_sc",
			__th_2,
		)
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
	return xaSbaS(
		"l .Lr5a_jpi_bxn;ai 26 26 1;b .Lr5a_jpi_bx;l .Lr5a_jpi_byn;ai 25 25 1;b .Lr5a_jpi_by;l .Lr5a_jpi_dn;lx 19 31 512;lx 20 31 520;lx 21 31 528;lx 22 31 536;lx 23 31 544;lx 24 31 552;lx 25 31 560;lx 26 31 568;lx 27 31 576;ai 31 31 640;mz 0 1 0;b .Lr5a_jd_r",
		__th_1,
	)
}

// Top-level AArch64 NEON fused JPEG decoder leaf (`rt_r5_jdec_hw`: flt 16 modes 0..9 & flt 19 bpp=8 8x8 prog IDCT).
// local
func xaR5aJdecIr(lbl any) any {
	return reverse(
		func() any {
			__th_1 := []any{[]any{alSym("lbl"), lbl}}
			__th_2 := xaSbaS(
				"ub 15 0 12 63;ub 5 0 4 7;ub 0 0 0 3;ci 5 8;bc eq .Lr5a_jprog_idct;ci 5 2;bc ne .Lr5a_jd_z",
				__th_1,
			)
			__th_3 := xaR5aJdecRowOnto(__th_2)
			__th_4 := xaR5aJprogIdctOnto(__th_3)
			return xaSbaS("l .Lr5a_jd_z;mz 0 0 0;l .Lr5a_jd_r;sx 31 28 224;ret", __th_4)
		}(),
	)
}

// Emit AArch64 pure-GPR SWAR `flt 14` JPEG token bitstream emitter (x1=dp, x2=toks, x3=htab, x4=cnt).
// local
func xaR5aJencEmitOnto(acc any) any {
	__th_1 := acc
	__th_2 := xaSbaS(
		"l .Lr5a_jtok_emit;cbnz 5 .Lr5a_je_z;lw 5 1 0;ar 5 1 5;lw 8 1 4;si 8 8 16;ar 8 1 8;ldur-x 12 1 12;lw 13 1 20;mz 9 0 0;mz 14 257 0;movk 14 257 1;mz 15 32896 0;movk 15 32896 1;l .Lr5a_je14_lp;cr 9 4;bc hs .Lr5a_je14_dr;cr 5 8;bc hi .Lr5a_je14_dr;ldr-rw 7 2 9 1;ub 6 7 26 31;cbnz 6 .Lr5a_je14_dr;ub 11 7 16 25;ldr-rw 0 3 11 1;ub 6 0 16 31;ub 0 0 0 15;ub 11 7 12 15;ar 10 6 11;ci 10 32;bc hi .Lr5a_je14_dr;lslv 0 0 11;ub 7 7 0 11;orr-r 0 0 7;lslv 12 12 10;orr-r 12 12 0;ar 13 13 10;ci 13 32;bc lo .Lr5a_je14_nx;si 13 13 32;lsrv 0 12 13;ub 0 0 0 31;mvn-r 6 0;sr 6 6 14;and-r 6 6 0;and-r 6 6 15;cbnz 6 .Lr5a_je14_ff;rev32 0 0;sw 0 5 0;ai 5 5 4;b .Lr5a_je14_nx;l .Lr5a_je14_ff;rev32 0 0;mz 6 4 0;l .Lr5a_je14_fl;ub 7 0 0 7;str-b 7 5 0;ai 5 5 1;ci 7 255;bc ne .Lr5a_je14_fn;str-b 31 5 0;ai 5 5 1;l .Lr5a_je14_fn;ub 0 0 8 63;si 6 6 1;cbnz 6 .Lr5a_je14_fl;l .Lr5a_je14_nx;ai 9 9 1;b .Lr5a_je14_lp",
		__th_1,
	)
	return xaSbaS(
		"l .Lr5a_je14_dr;ci 13 8;bc lo .Lr5a_je14_ms;si 13 13 8;lsrv 6 12 13;ub 6 6 0 7;str-b 6 5 0;ai 5 5 1;ci 6 255;bc ne .Lr5a_je14_dr;str-b 31 5 0;ai 5 5 1;b .Lr5a_je14_dr;l .Lr5a_je14_ms;mz 6 1 0;lslv 6 6 13;si 6 6 1;and-r 12 12 6;sr 5 5 1;sw 5 1 0;stur-x 12 1 12;sw 13 1 20;sw 9 1 56;mz 0 1 0;b .Lr5a_je_r",
		__th_2,
	)
}

// Top-level AArch64 NEON fused JPEG encoder leaf (`rt_r5_jenc_hw`: flt 14 SWAR emit & flt 15 modes 0/1/4/5/11/12/13/15).
// local
func xaR5aJencIr(lbl any) any {
	return reverse(
		func() any {
			__th_1 := []any{[]any{alSym("lbl"), lbl}}
			__th_2 := xaSbaS(
				"ub 15 0 12 63;ub 5 0 4 7;ub 0 0 0 3;ci 0 14;bc eq .Lr5a_jtok_emit;ci 0 15;bc ne .Lr5a_je_z;ci 5 0;bc eq .Lr5a_jenc_row;ci 5 1;bc eq .Lr5a_jenc_row;ci 5 4;bc eq .Lr5a_jenc_row;ci 5 5;bc eq .Lr5a_jenc_row;ci 5 11;bc eq .Lr5a_jenc_row;ci 5 12;bc eq .Lr5a_jenc_row;ci 5 13;bc eq .Lr5a_jenc_row;ci 5 15;bc ne .Lr5a_je_z",
				__th_1,
			)
			__th_3 := xaR5aJencRowOnto(__th_2)
			__th_4 := xaR5aJencEmitOnto(__th_3)
			return xaSbaS("l .Lr5a_je_z;mz 0 0 0;l .Lr5a_je_r;sx 31 28 224;ret", __th_4)
		}(),
	)
}

// --- Hand-assembled AArch64 ARMv8.0 NEON SIMD Batch Leaf (`rt_simd_batch_hw`) ---
// Materialize 32-bit unsigned constant `v` into AArch64 GPR `r`.
// local
func xaSbaLi32(r any, v any, acc any) any {
	lo := (v & 65535)
	hi := (alShr(v, 16) & 65535)
	if (hi == 0) {
		return alCons([]any{alSym("movz"), r, lo, 0}, acc)
	} else {
		return alCons([]any{alSym("movk"), r, hi, 1}, alCons([]any{alSym("movz"), r, lo, 0}, acc))
	}
}

// Broadcast 32-bit constant `v` into NEON `s4` vector register `vd` via `x14`.
// local
func xaSbaDup(vd any, v any, acc any) any {
	return alCons([]any{alSym("v-dup-gpr"), alSym("s4"), vd, 14}, xaSbaLi32(14, v, acc))
}

// Broadcast space-separated `vd val` pairs from string `s[i..n)`.
// local
func xaSbaDupsLp(s any, i any, n any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		s1 := stringFind(s, " ", i)
		s2 := stringFind(s, " ", alWrap((s1 + 1)))
		e := func() any { if (s2 < 0) { return n }; return s2 }()
		return xaSbaDupsLp(
			s,
			alWrap((e + 1)),
			n,
			xaSbaDup(xaSbaDu(s, i, s1, 0), xaSbaDu(s, alWrap((s1 + 1)), e, 0), acc),
		)
	}
}

// Broadcast space-separated `vd val` pairs from string `s` onto `acc`.
// local
func xaSbaDups(s any, acc any) any {
	if alEqual(s, "") {
		return acc
	} else {
		return xaSbaDupsLp(s, 0, alLen(s), acc)
	}
}

// Emit NEON `shl.4s vd, vn, #s`.
// local
func xaSbaShl(vd any, vn any, s any, acc any) any {
	return alCons(xaR4aR2((1327518720 | alWrap(alShl(s, 16))), vd, vn), acc)
}

// Emit NEON `sshr.4s vd, vn, #s`.
// local
func xaSbaSshr(vd any, vn any, s any, acc any) any {
	return alCons(xaR4aR2((1327498240 | alWrap(alShl(alWrap((32 - s)), 16))), vd, vn), acc)
}

// Emit NEON unsigned 32x32->64 high-multiply `(vn * vm) >> sh` into `vd` using scratch `t0, t1`.
// local
func xaSbaMulhi(vd any, vn any, vm any, sh any, t0 any, t1 any, acc any) any {
	a0 := alCons(xaR4aR3(1856028672, t1, vn, vm), alCons(xaR4aR3(782286848, t0, vn, vm), acc))
	if (sh == 32) {
		return alCons(xaR4aR3(1317033984, vd, t0, t1), a0)
	} else {
		shw := (1866466304 | alWrap(alShl(alWrap((64 - sh)), 16)))
		return alCons(xaR4aR3(1317017600, vd, t0, t1), alCons(xaR4aR2(shw, t1, t1), alCons(xaR4aR2(shw, t0, t0), a0)))
	}
}

// Emit branchless lane-wise `vx == 0 ? 1 : 0` into `vd` (`vz = 0`, `v1 = 1`).
// local
func xaSbaIsz(vd any, vx any, vz any, v1 any, vt any, acc any) any {
	return alCons([]any{alSym("v-eor"), alSym("b16"), vd, vd, v1}, alCons([]any{alSym("v-ushr"), alSym("s4"), vd, vd, 31}, alCons([]any{alSym("v-orr"), alSym("b16"), vd, vx, vt}, alCons([]any{alSym("v-sub"), alSym("s4"), vt, vz, vx}, acc))))
}

// Emit 4-key scalar `fmix64` spilling lo32 / (hi32 | 1) to `[sp + 0..31]`.
// local
func xaSbaFmix4(k any, acc any) any {
	if (k >= 4) {
		return acc
	} else {
		return xaSbaFmix4(
			(k + 1),
			alCons([]any{alSym("str-w"), 6, 31, (16 + (k * 4))}, xaSbaS(
				"ubfm 6 6 32 63;movz 7 1 0;orr-r 6 6 7",
				alCons([]any{alSym("str-w"), 6, 31, (k * 4)}, xaSbaS(
					"eor-r 6 6 14;ubfm 7 6 33 63;eor-r 6 6 7;mul 6 6 12;ubfm 7 6 33 63;eor-r 6 6 7;mul 6 6 13;ubfm 7 6 33 63;eor-r 6 6 7",
					alCons([]any{alSym("ldr-x"), 6, 2, (k * 8)}, acc),
				)),
			)),
		)
	}
}

// Emit 4-lane NEON Murmur3 finalizer + Lemire fast-range column index into `vd`.
// local
func xaSbaCol4(vd any, vn any, acc any) any {
	return xaSbaMulhi(
		vd,
		vd,
		22,
		32,
		4,
		5,
		func() any {
			__th_1 := acc
			__th_2 := alCons([]any{alSym("v-ushr"), alSym("s4"), 4, vn, 16}, __th_1)
			__th_3 := alCons([]any{alSym("v-eor"), alSym("b16"), vd, vn, 4}, __th_2)
			__th_4 := alCons([]any{alSym("v-mul"), alSym("s4"), vd, vd, 20}, __th_3)
			__th_5 := alCons([]any{alSym("v-ushr"), alSym("s4"), 4, vd, 13}, __th_4)
			__th_6 := alCons([]any{alSym("v-eor"), alSym("b16"), vd, vd, 4}, __th_5)
			__th_7 := alCons([]any{alSym("v-mul"), alSym("s4"), vd, vd, 21}, __th_6)
			__th_8 := alCons([]any{alSym("v-ushr"), alSym("s4"), 4, vd, 16}, __th_7)
			return alCons([]any{alSym("v-eor"), alSym("b16"), vd, vd, 4}, __th_8)
		}(),
	)
}

// Emit one CMS3 row saturating-add (`add-p`) or running-min lookup for lane offset `o`.
// local
func xaSbaCmsRow(r any, o any, base any, addP any, acc any) any {
	return xaSbaS(
		func() any {
			if alTruthy(addP) {
				return "ldr-w 7 6 0;sbfm 7 7 0 31;add-r 7 7 15;cmp-r 7 16;csel 7 16 7 \"gt\";str-w 7 6 0"
			} else if (r == 0) {
				return "ldr-w 7 6 0;sbfm 7 7 0 31"
			} else {
				return "ldr-w 8 6 0;sbfm 8 8 0 31;cmp-r 8 7;csel 7 8 7 \"lt\""
			}
		}(),
		alCons([]any{alSym("add-r"), 6, base, 6}, alCons([]any{alSym("ubfm"), 6, 6, 62, 61}, alCons([]any{alSym("ldr-w"), 6, 31, ((r * 16) + o)}, acc))),
	)
}

// Apply 4-key CMS3 row updates or unbiased min-sum accumulation across all 3 rows.
// local
func xaSbaCmsApply4(j any, addP any, acc any) any {
	if (j >= 4) {
		return acc
	} else {
		o := (j * 4)
		a1 := func() any {
			__th_1 := acc
			__th_2 := xaSbaCmsRow(0, o, 1, addP, __th_1)
			__th_3 := xaSbaCmsRow(1, o, 10, addP, __th_2)
			return xaSbaCmsRow(2, o, 11, addP, __th_3)
		}()
		return xaSbaCmsApply4(
			(j + 1),
			addP,
			func() any { if alTruthy(addP) { return a1 }; return xaSbaS("add-r 7 7 16;add-r 15 15 7", a1) }(),
		)
	}
}

// Emit 4-key NEON CMS3 add (`add-p = t`) or query-sum (`add-p = nil`) loop body.
// local
func xaSbaCmsLoop(lblL any, addP any, acc any) any {
	__th_1 := alCons([]any{alSym("lbl"), lblL}, acc)
	__th_2 := xaSbaFmix4(0, __th_1)
	__th_3 := xaSbaS("add-i 2 2 32;ldr-q 0 31 0;ldr-q 1 31 16;v-add s4 2 0 1;v-add s4 3 2 1", __th_2)
	__th_4 := xaSbaCol4(0, 0, __th_3)
	__th_5 := xaSbaCol4(2, 2, __th_4)
	__th_6 := xaSbaCol4(3, 3, __th_5)
	__th_7 := xaSbaS("str-q 0 31 0;str-q 2 31 16;str-q 3 31 32", __th_6)
	__th_8 := xaSbaCmsApply4(0, addP, __th_7)
	__th_9 := alCons([]any{alSym("sub-i"), 17, 17, 4}, __th_8)
	__th_10 := alCons([]any{alSym("cbnz"), 17, lblL}, __th_9)
	return xaSbaS(
		func() any { if alTruthy(addP) { return "add-i 31 31 64;mov-rr 0 4;b .Lsba_ret" }; return "add-i 31 31 64;mov-rr 0 15;b .Lsba_ret" }(),
		__th_10,
	)
}

// Emit one unary or binary 4-lane NEON vector loop arm (`op` in `2..6`).
// local
func xaSbaOpLoop(le any, ll any, twoP any, pre any, body any, acc any) any {
	__th_1 := alCons([]any{alSym("lbl"), le}, acc)
	__th_2 := xaSbaS(
		func() any { if alTruthy(twoP) { return "mov-rr 6 2;mov-rr 7 3;mov-rr 8 1;mov-rr 9 4" }; return "mov-rr 6 2;mov-rr 7 1;mov-rr 8 4" }(),
		__th_1,
	)
	__th_3 := xaSbaDups(pre, __th_2)
	__th_4 := alCons([]any{alSym("lbl"), ll}, __th_3)
	__th_5 := xaSbaS(
		func() any { if alTruthy(twoP) { return "ldr-q 0 6 0;ldr-q 1 7 0" }; return "ldr-q 0 6 0" }(),
		__th_4,
	)
	__th_6 := xaSbaS(body, __th_5)
	__th_7 := xaSbaS(
		func() any { if alTruthy(twoP) { return "str-q 0 8 0;add-i 6 6 16;add-i 7 7 16;add-i 8 8 16;sub-i 9 9 4" }; return "str-q 0 7 0;add-i 6 6 16;add-i 7 7 16;sub-i 8 8 4" }(),
		__th_6,
	)
	__th_8 := alCons([]any{alSym("cbnz"), func() any { if alTruthy(twoP) { return 9 }; return 8 }(), ll}, __th_7)
	return xaSbaS("mov-rr 0 4;b .Lsba_ret", __th_8)
}

// Emit AArch64 NEON `rt_simd_batch_hw(x0=opm, x1=p0, x2=p1, x3=p2, x4=p3, x5=p4) -> x0`.
// local
func xaA64SimdBatchIr(lbl any) any {
	return reverse(
		func() any {
			__th_1 := []any{[]any{alSym("lbl"), lbl}}
			__th_2 := xaSbaS(
				"ubfm 0 0 0 7;cmp-i 0 0;bcond \"eq\" .Lsba_0;cmp-i 0 1;bcond \"eq\" .Lsba_1;cmp-i 0 2;bcond \"eq\" .Lsba_2;cmp-i 0 3;bcond \"eq\" .Lsba_3;cmp-i 0 4;bcond \"eq\" .Lsba_4;cmp-i 0 5;bcond \"eq\" .Lsba_5;cmp-i 0 6;bcond \"eq\" .Lsba_6;cmp-i 0 7;bcond \"eq\" .Lsba_7;cmp-i 0 8;bcond \"eq\" .Lsba_8;movz 0 0 0;b .Lsba_ret;lbl .Lsba_0;mov-rr 6 2;mov-rr 7 4",
				__th_1,
			)
			__th_3 := xaSbaDups("16 1887938 17 0", __th_2)
			__th_4 := xaSbaS(
				"lbl .Lsba_0c;ldr-q 0 6 0;a 0 0 16;r3 1856005120 17 17 0;add-i 6 6 16;sub-i 7 7 4;cbnz 7 .Lsba_0c;r2 1857071104 0 17;r2 505806848 8 0",
				__th_3,
			)
			__th_5 := xaSbaLi32(9, 74217275, __th_4)
			__th_6 := xaSbaS("cmp-r 8 9;bcond \"hi\" .Lsba_err;mov-rr 6 2;mov-rr 7 1;mov-rr 8 4", __th_5)
			__th_7 := xaSbaDups(
				"16 1888244 17 30103606 18 146097 19 2939745 20 1461 21 2141 22 197913 23 31345 24 3 25 100 26 3200 27 12 28 1",
				__th_6,
			)
			__th_8 := xaSbaS("lbl .Lsba_0l;ldr-q 0 6 0;a 0 0 16", __th_7)
			__th_9 := xaSbaShl(0, 0, 2, __th_8)
			__th_10 := xaSbaS("a 0 0 24", __th_9)
			__th_11 := xaSbaMulhi(1, 0, 17, 42, 2, 3, __th_10)
			__th_12 := xaSbaS("m 2 1 18;s 0 0 2;u 0 0 2", __th_11)
			__th_13 := xaSbaShl(0, 0, 2, __th_12)
			__th_14 := xaSbaS("a 0 0 24", __th_13)
			__th_15 := xaSbaMulhi(2, 0, 19, 32, 3, 4, __th_14)
			__th_16 := xaSbaS("m 3 2 20;s 0 0 3;u 0 0 2;m 0 0 21;a 0 0 22;u 3 0 16", __th_15)
			__th_17 := xaSbaShl(0, 0, 16, __th_16)
			__th_18 := xaSbaS(
				"u 0 0 16;m 0 0 23;u 0 0 26;a 0 0 28;a 4 3 24;u 4 4 4;m 5 1 25;a 5 5 2;a 5 5 4;s 5 5 26;m 1 4 27;s 3 3 1",
				__th_17,
			)
			__th_19 := xaSbaShl(5, 5, 9, __th_18)
			__th_20 := xaSbaShl(3, 3, 5, __th_19)
			__th_21 := xaSbaS(
				"o 5 5 3;o 0 5 0;str-q 0 7 0;add-i 6 6 16;add-i 7 7 16;sub-i 8 8 4;cbnz 8 .Lsba_0l;mov-rr 0 4;b .Lsba_ret;lbl .Lsba_1;mov-rr 6 2;mov-rr 7 4",
				__th_20,
			)
			__th_22 := xaSbaDups("16 0 17 0 18 3199 19 83887 20 100 21 3 22 1 23 0 24 2 25 14", __th_21)
			__th_23 := xaSbaS("lbl .Lsba_1c;ldr-q 0 6 0", __th_22)
			__th_24 := xaSbaSshr(1, 0, 9, __th_23)
			__th_25 := xaSbaShl(2, 0, 23, __th_24)
			__th_26 := xaSbaS("u 2 2 28", __th_25)
			__th_27 := xaSbaShl(0, 0, 27, __th_26)
			__th_28 := xaSbaS("u 0 0 27;a 3 1 18;r3 1856005120 16 16 3;s 4 2 22", __th_27)
			__th_29 := xaSbaShl(4, 4, 2, __th_28)
			__th_30 := xaSbaS(
				"r3 1856005120 17 17 4;s 4 0 22;r3 1856005120 17 17 4;a 3 3 22;u 4 3 2;m 5 4 19;u 5 5 21;n 1 3 21",
				__th_29,
			)
			__th_31 := xaSbaIsz(1, 1, 23, 22, 4, __th_30)
			__th_32 := xaSbaS("m 4 5 20;s 3 3 4;s 4 23 3;o 3 3 4;u 3 3 31;n 5 5 21", __th_31)
			__th_33 := xaSbaIsz(5, 5, 23, 22, 4, __th_32)
			__th_34 := xaSbaS("o 3 3 5;n 1 1 3;s 3 2 24", __th_33)
			__th_35 := xaSbaIsz(3, 3, 23, 22, 4, __th_34)
			__th_36 := xaSbaS("u 4 2 3;a 4 2 4;n 4 4 22;a 0 0 25;s 0 0 4", __th_35)
			__th_37 := xaSbaShl(5, 3, 1, __th_36)
			__th_38 := xaSbaS(
				"n 3 3 1;s 5 5 3;a 0 0 5;r3 1856005120 17 17 0;add-i 6 6 16;sub-i 7 7 4;cbnz 7 .Lsba_1c;r2 1857071104 0 16;r2 505806848 8 0",
				__th_37,
			)
			__th_39 := xaSbaLi32(9, 203199, __th_38)
			__th_40 := xaSbaS(
				"cmp-r 8 9;bcond \"hi\" .Lsba_err;r2 1857071104 0 17;r2 505806848 8 0;cmp-i 8 44;bcond \"hi\" .Lsba_err;mov-rr 6 2;mov-rr 7 1;mov-rr 8 4",
				__th_39,
			)
			__th_41 := xaSbaDups("16 3200 20 153 22 13108 23 365 25 1888245 26 12", __th_40)
			__th_42 := xaSbaS("lbl .Lsba_1l;ldr-q 0 6 0", __th_41)
			__th_43 := xaSbaSshr(1, 0, 9, __th_42)
			__th_44 := xaSbaShl(2, 0, 23, __th_43)
			__th_45 := xaSbaS("u 2 2 28", __th_44)
			__th_46 := xaSbaShl(0, 0, 27, __th_45)
			__th_47 := xaSbaS(
				"u 0 0 27;s 3 2 21;u 3 3 31;s 1 1 3;a 1 1 16;u 4 1 2;m 5 4 19;u 5 5 21;s 4 4 5;u 5 5 2;a 4 4 5;s 2 2 21;m 5 3 26;a 2 2 5;m 2 2 20;a 2 2 24;m 2 2 22;u 2 2 16;m 1 1 23;a 1 1 4;a 2 2 0;a 0 1 2;s 0 0 25;str-q 0 7 0;add-i 6 6 16;add-i 7 7 16;sub-i 8 8 4;cbnz 8 .Lsba_1l;mov-rr 0 4;b .Lsba_ret",
				__th_46,
			)
			__th_48 := xaSbaOpLoop(
				".Lsba_2",
				".Lsba_2l",
				true,
				"16 2147483648",
				"e 0 0 16;e 1 1 16;r3 1855982592 0 0 1;e 0 0 16",
				__th_47,
			)
			__th_49 := xaSbaOpLoop(".Lsba_3", ".Lsba_3l", true, "", "v-smin s4 0 0 1", __th_48)
			__th_50 := xaSbaOpLoop(".Lsba_4", ".Lsba_4l", nil, "", "r2 1329005568 0 0", __th_49)
			__th_51 := xaSbaOpLoop(".Lsba_5", ".Lsba_5l", nil, "", "r2 1329026048 0 0;u 0 0 28", __th_50)
			__th_52 := xaSbaOpLoop(".Lsba_6", ".Lsba_6l", nil, "", "r2 1329288192 0 0;u 0 0 27", __th_51)
			__th_53 := xaSbaS(
				"lbl .Lsba_7;b .Lsba_cms;lbl .Lsba_8;lbl .Lsba_cms;sub-i 31 31 64;ubfm 10 3 62 61;add-r 10 1 10;ubfm 11 3 61 60;add-r 11 1 11;movz 12 36045 0;movk 12 60757 1;movk 12 45015 2;movk 12 65361 3;movz 13 60499 0;movk 13 6789 1;movk 13 47614 2;movk 13 50382 3;mov-rr 17 4",
				__th_52,
			)
			__th_54 := xaSbaDups("20 2246822507 21 3266489909", __th_53)
			__th_55 := xaSbaS("v-dup-gpr s4 22 3;cmp-i 0 8;bcond \"eq\" .Lsba_8p;ldr-x 14 5 0;ldr-x 15 5 8", __th_54)
			__th_56 := xaSbaLi32(16, 2147483647, __th_55)
			__th_57 := xaSbaCmsLoop(".Lsba_7l", true, __th_56)
			__th_58 := xaSbaS("lbl .Lsba_8p;mov-rr 14 5;movz 15 0 0", __th_57)
			__th_59 := xaSbaLi32(16, 2147483648, __th_58)
			__th_60 := xaSbaCmsLoop(".Lsba_8l", nil, __th_59)
			return xaSbaS("lbl .Lsba_err;movn 0 0 0;lbl .Lsba_ret;str-x 31 28 224;ret", __th_60)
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
	} else if alEqual(fname, "rt_simd_batch_hw") {
		return xaA64SimdBatchIr(lbl)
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

