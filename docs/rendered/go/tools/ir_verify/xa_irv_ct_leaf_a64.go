// [Alien pure view (go) | 23 fns, 0 structs | 0 effectful]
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

// Unsigned bit field w[lo, lo + n).
func xclAb(w int64, lo int64, n int64) int64 {
	return (alShr(w, lo) & alWrap((alWrap(alShl(1, n)) - 1)))
}

// Sign extension of the n-bit value v.
func xclAsx(v int64, n int64) int64 {
	if (v >= alWrap(alShl(1, alWrap((n - 1))))) {
		return alWrap((v - alWrap(alShl(1, n))))
	} else {
		return v
	}
}

// Source key list of a zero-register-capable GPR field.
func xclAz(r int64) any {
	if (r == 31) {
		return nil
	} else {
		return []any{r}
	}
}

// Key of vector register n.
func xclAvk(n int64) int64 {
	return alWrap((32 + n))
}

// Generic 4-byte data instruction.
func xclA4(ds any, ss any, txt string) any {
	return xclIns(4, 0, ds, ss, nil, -1, txt)
}

// Decode the A64 word at p (address addr) into an instruction record.
func xclA64Dec(code string, p int64, end int64, addr int64) any {
	if (alWrap((p + 4)) > end) {
		return xclBad(0, "truncated")
	} else {
		w := bytesU32At(code, p)
		op0 := xclAb(w, 25, 4)
		if ((op0 == 8) || (op0 == 9)) {
			return xclA64Dpi(w)
		} else if ((op0 == 10) || (op0 == 11)) {
			return xclA64Br(w, addr)
		} else if ((op0 & 5) == 4) {
			return xclA64Ls(w)
		} else if ((op0 & 7) == 5) {
			return xclA64Dpr(w)
		} else if ((op0 & 7) == 7) {
			return xclA64Simd(w)
		} else {
			return xclBad(4, alCat("unknown A64 word 0x", xclHex(w)))
		}
	}
}

// Branches, returns and hints.
func xclA64Br(w int64, addr int64) any {
	if (w == 3573751839) {
		return xclIns(4, 14, nil, nil, nil, -1, "nop")
	} else if (w == 3596551104) {
		return xclIns(4, 6, nil, nil, nil, -1, "ret")
	} else if ((w & 4227858432) == 335544320) {
		return xclIns(4, 5, nil, nil, nil, alWrap((addr + alWrap((4 * xclAsx(xclAb(w, 0, 26), 26))))), "b")
	} else if ((w & 4278190096) == 1409286144) {
		cc := (w & 15)
		tgt := alWrap((addr + alWrap((4 * xclAsx(xclAb(w, 5, 19), 19)))))
		if (cc >= 14) {
			return xclIns(4, 5, nil, nil, nil, tgt, "b.al")
		} else {
			return xclJcc(
				4,
				tgt,
				func() any {
					if (cc == 3) {
						return 1
					} else if (cc == 2) {
						return 2
					} else if (cc == 9) {
						return 3
					} else if (cc == 8) {
						return 4
					} else if (cc == 0) {
						return 5
					} else if (cc == 1) {
						return 6
					} else {
						return 0
					}
				}(),
				"b.cond",
			)
		}
	} else if (((w & 2113929216) == 872415232) && (!((w & 31) == 31))) {
		return vecSet(
			xclIns(
				4,
				4,
				nil,
				[]any{(w & 31)},
				nil,
				alWrap((addr + alWrap((4 * xclAsx(xclAb(w, 5, 19), 19))))),
				"cbz/cbnz",
			),
			9,
			alWrap((alWrap((10 + xclAb(w, 24, 1))) + func() any { if (xclAb(w, 31, 1) == 1) { return 0 }; return 2 }())),
		)
	} else if (((w & 2113929216) == 905969664) && (!((w & 31) == 31))) {
		return vecSet(
			xclIns(
				4,
				4,
				nil,
				[]any{(w & 31)},
				nil,
				alWrap((addr + alWrap((4 * xclAsx(xclAb(w, 5, 14), 14))))),
				"tbz/tbnz",
			),
			9,
			alWrap((14 + xclAb(w, 24, 1))),
		)
	} else if ((w & 4227858432) == 2483027968) {
		return xclIns(4, 18, nil, nil, nil, alWrap((addr + alWrap((4 * xclAsx(xclAb(w, 0, 26), 26))))), "bl")
	} else {
		return xclBad(4, alCat("unmodeled branch/system word 0x", xclHex(w)))
	}
}

// Data processing (immediate): add/sub (stack and bound tracking), logical, move wide, bitfield, extract, adr.
func xclA64Dpi(w int64) any {
	rd := (w & 31)
	rn := xclAb(w, 5, 5)
	k := xclAb(w, 23, 3)
	s := (xclAb(w, 29, 1) == 1)
	if (k < 2) {
		return xclIns(
			4,
			12,
			xclAz(rd),
			nil,
			[]any{-2, -1, 0, 0, 0, 1},
			-1,
			func() any { if (xclAb(w, 31, 1) == 1) { return "adrp" }; return "adr" }(),
		)
	} else if (k == 2) {
		imm := alWrap(alShl(xclAb(w, 10, 12), func() any { if (xclAb(w, 22, 1) == 1) { return 12 }; return 0 }()))
		sub := (xclAb(w, 30, 1) == 1)
		sf := (xclAb(w, 31, 1) == 1)
		ds := func() any { if alTruthy(s) { return alCons(80, xclAz(rd)) }; return []any{rd} }()
		ins := func() any {
			if alTruthy(sf) {
				return vecSet(
					xclIns(
						4,
						11,
						ds,
						[]any{rn},
						nil,
						-1,
						func() any { if alTruthy(sub) { return "sub" }; return "add" }(),
					),
					9,
					func() any { if alTruthy(sub) { return alWrap((0 - imm)) }; return imm }(),
				)
			} else {
				return xclA4(ds, []any{rn}, func() any { if alTruthy(sub) { return "sub" }; return "add" }())
			}
		}()
		if (alTruthy(s) && alTruthy(sub) && (rd == 31) && (!(rn == 31)) && alTruthy(sf)) {
			return vecSet(ins, 10, []any{rn, -1, imm})
		} else {
			return ins
		}
	} else if (k == 4) {
		opc := xclAb(w, 29, 2)
		if ((opc == 1) && (rn == 31)) {
			return xclPub(4, []any{rd}, -1, "mov")
		} else if (opc == 3) {
			return xclA4(alCons(80, xclAz(rd)), xclAz(rn), "ands")
		} else {
			return xclA4([]any{rd}, xclAz(rn), "logic-imm")
		}
	} else if (k == 5) {
		opc := xclAb(w, 29, 2)
		hw := xclAb(w, 21, 2)
		i16 := xclAb(w, 5, 16)
		if (opc == 2) {
			return xclPub(
				4,
				xclAz(rd),
				func() any { if (hw < 2) { return alWrap(alShl(i16, alWrap((16 * hw)))) }; return -1 }(),
				"movz",
			)
		} else if (opc == 0) {
			return xclPub(4, xclAz(rd), -1, "movn")
		} else if (opc == 3) {
			return xclA4(xclAz(rd), xclAz(rd), "movk")
		} else {
			return xclBad(4, "unallocated move wide")
		}
	} else if (k == 3) {
		return xclBad(4, "add/sub immediate with tags")
	} else if ((k == 6) && (xclAb(w, 29, 3) == 6) && (xclAb(w, 16, 7) == 64) && (xclAb(w, 10, 6) <= 30)) {
		return vecSet(
			xclIns(4, 16, xclAz(rd), xclAz(rn), nil, -1, "ubfx lo"),
			9,
			alWrap((alWrap(alShl(2, xclAb(w, 10, 6))) - 1)),
		)
	} else if (k == 6) {
		return xclA4(
			xclAz(rd),
			xavAppendFast(
				xclAz(rn),
				func() any { if (xclAb(w, 29, 2) == 1) { return xclAz(rd) }; return nil }(),
			),
			"bitfield",
		)
	} else {
		return xclA4(xclAz(rd), xavAppendFast(xclAz(rn), xclAz(xclAb(w, 16, 5))), "extr")
	}
}

// Data processing (register): logical / add / sub shifted, add/sub extended, adc, csel, ccmp, 1/2/3-source.
func xclA64Dpr(w int64) any {
	rd := (w & 31)
	rn := xclAb(w, 5, 5)
	rm := xclAb(w, 16, 5)
	s := (xclAb(w, 29, 1) == 1)
	sh0 := (xclAb(w, 10, 6) == 0)
	if ((w & 520093696) == 167772160) {
		opc := xclAb(w, 29, 2)
		nb := xclAb(w, 21, 1)
		if ((opc == 2) && (nb == 0) && (rn == rm) && alTruthy(sh0) && (!(rn == 31))) {
			return xclPub(4, xclAz(rd), 0, "eor zero")
		} else if ((opc == 1) && (nb == 0) && (rn == 31) && alTruthy(sh0)) {
			if (rm == 31) {
				return xclPub(4, xclAz(rd), 0, "mov")
			} else if (xclAb(w, 31, 1) == 1) {
				return xclIns(4, 1, xclAz(rd), []any{rm}, nil, -1, "mov")
			} else {
				return xclA4(xclAz(rd), []any{rm}, "mov")
			}
		} else if (opc == 3) {
			return xclA4(alCons(80, xclAz(rd)), xavAppendFast(xclAz(rn), xclAz(rm)), "ands")
		} else if ((opc == 1) &&
			(nb == 0) &&
			alTruthy(sh0) &&
			(xclAb(w, 31, 1) == 1) &&
			(!(rn == rm)) &&
			(!(rn == 31)) &&
			(!(rm == 31))) {
			return xclVd(xclA4(xclAz(rd), []any{rn, rm}, "orr"))
		} else {
			return xclA4(xclAz(rd), xavAppendFast(xclAz(rn), xclAz(rm)), "logic")
		}
	} else if ((w & 522190848) == 184549376) {
		sub := (xclAb(w, 30, 1) == 1)
		ds := func() any { if alTruthy(s) { return alCons(80, xclAz(rd)) }; return xclAz(rd) }()
		ss := xavAppendFast(xclAz(rn), xclAz(rm))
		if (alTruthy(sub) && (!alTruthy(s)) && (rn == rm) && alTruthy(sh0) && (!(rn == 31))) {
			return xclPub(4, xclAz(rd), 0, "sub zero")
		} else if ((!alTruthy(sub)) &&
			(!alTruthy(s)) &&
			alTruthy(sh0) &&
			(!(rn == 31)) &&
			(!(rm == 31)) &&
			(xclAb(w, 31, 1) == 1)) {
			return xclIns(4, 15, ds, []any{rn, rm}, nil, -1, "add")
		} else if (alTruthy(sub) &&
			alTruthy(s) &&
			(rd == 31) &&
			alTruthy(sh0) &&
			(!(rn == 31)) &&
			(!(rm == 31)) &&
			(xclAb(w, 31, 1) == 1)) {
			return vecSet(xclA4([]any{80}, ss, "cmp"), 10, []any{rn, rm, 0})
		} else {
			return xclA4(ds, ss, func() any { if alTruthy(sub) { return "sub" }; return "add" }())
		}
	} else if ((w & 522190848) == 186646528) {
		ds := func() any { if alTruthy(s) { return alCons(80, xclAz(rd)) }; return []any{rd} }()
		if ((!alTruthy(s)) &&
			(xclAb(w, 30, 1) == 0) &&
			(xclAb(w, 10, 3) == 0) &&
			((xclAb(w, 13, 3) & 3) == 3) &&
			(!(rm == 31)) &&
			(xclAb(w, 31, 1) == 1)) {
			return xclIns(4, 15, ds, []any{rn, rm}, nil, -1, "add")
		} else {
			return xclA4(ds, alCons(rn, xclAz(rm)), "addsub-ext")
		}
	} else if ((w & 534838272) == 436207616) {
		return xclA4(
			func() any { if alTruthy(s) { return alCons(80, xclAz(rd)) }; return xclAz(rd) }(),
			alCons(80, xavAppendFast(xclAz(rn), xclAz(rm))),
			func() any { if alTruthy(s) { return "adcs/sbcs" }; return "adc/sbc" }(),
		)
	} else if ((w & 534773760) == 440401920) {
		return xclA4(
			[]any{80},
			alCons(80, xavAppendFast(
				xclAz(rn),
				func() any { if (xclAb(w, 11, 1) == 0) { return xclAz(rm) }; return nil }(),
			)),
			"ccmp",
		)
	} else if ((w & 534773760) == 444596224) {
		return xclA4(xclAz(rd), alCons(80, xavAppendFast(xclAz(rn), xclAz(rm))), "csel")
	} else {
		return xclA64Dpr2(w, rd, rn, rm)
	}
}

// Data processing (register), remaining groups: 2-source (divides forbidden), 1-source (clz/cls are bit scans;
// pointer authentication fails closed), 3-source multiplies.
func xclA64Dpr2(w int64, rd int64, rn int64, rm int64) any {
	if ((w & 1608515584) == 448790528) {
		o := xclAb(w, 10, 6)
		if ((o == 2) || (o == 3)) {
			return xclBad(
				4,
				func() any { if (o == 2) { return "udiv (variable-latency divide)" }; return "sdiv (variable-latency divide)" }(),
			)
		} else if ((o >= 8) && (o <= 11)) {
			if (rm == 31) {
				return xclA4(xclAz(rd), xclAz(rn), "shiftv")
			} else {
				return vecSet(xclIns(4, 17, xclAz(rd), xavAppendFast(xclAz(rn), []any{rm}), nil, -1, "shiftv"), 9, rm)
			}
		} else if ((o >= 16) && (o <= 23)) {
			return xclA4(xclAz(rd), xavAppendFast(xclAz(rn), xclAz(rm)), "crc32")
		} else {
			return xclBad(4, "unmodeled 2-source")
		}
	} else if ((w & 1608515584) == 1522532352) {
		o := xclAb(w, 10, 6)
		if ((!(xclAb(w, 16, 5) == 0)) || (xclAb(w, 29, 1) == 1)) {
			return xclBad(4, "unmodeled 1-source (pointer authentication)")
		} else if (o <= 3) {
			return xclA4(xclAz(rd), xclAz(rn), "rbit/rev")
		} else if (o <= 5) {
			return xclIns(4, 13, xclAz(rd), xclAz(rn), nil, -1, "clz/cls")
		} else {
			return xclBad(4, "unmodeled 1-source")
		}
	} else if ((w & 4292934656) == 2613083136) {
		return xclA4(xclAz(rd), xavAppendFast(xclAz(rn), xclAz(rm)), "umulh")
	} else if ((w & 520093696) == 452984832) {
		return xclA4(
			xclAz(rd),
			xavAppendFast(xclAz(rn), xavAppendFast(xclAz(rm), xclAz(xclAb(w, 10, 5)))),
			"mul",
		)
	} else {
		return xclBad(4, alCat("unmodeled data-processing word 0x", xclHex(w)))
	}
}

// Load/store record for register(s) keys with mem (vec base index disp width dir scale); stores of one register
// keep its exact value (mov), other stores join their sources; sign-extending loads (sx) drop bounds (gen).
func xclAls(ld bool, keys any, mem any, txt string, sx bool) any {
	if (alTruthy(ld) && alTruthy(sx)) {
		return xclIns(4, 0, keys, nil, mem, -1, txt)
	} else if alTruthy(ld) {
		return xclIns(4, 1, keys, nil, mem, -1, txt)
	} else if (keys == nil) {
		return vecSet(xclIns(4, 2, nil, nil, mem, -1, txt), 9, 0)
	} else if (xavListLen(keys) == 1) {
		return xclIns(4, 1, nil, keys, mem, -1, txt)
	} else {
		return xclIns(4, 0, nil, keys, mem, -1, txt)
	}
}

// Memory width, load flag and sign-extend flag of a single-register load/store (size, V, opc):
// (vec width load-p sx-p) or nil (unmodeled); ldrsb/ldrsh/ldrsw access 1 << size bytes whatever the target width.
func xclAlsWl(size int64, v int64, opc int64) any {
	if (v == 1) {
		if ((size == 0) && (opc >= 2)) {
			return []any{16, (opc == 3), nil}
		} else if (opc < 2) {
			return []any{alWrap(alShl(1, size)), (opc == 1), nil}
		} else {
			return nil
		}
	} else if (opc == 0) {
		return []any{alWrap(alShl(1, size)), nil, nil}
	} else if (opc == 1) {
		return []any{alWrap(alShl(1, size)), true, nil}
	} else if ((opc == 2) && (size < 3)) {
		return []any{alWrap(alShl(1, size)), true, true}
	} else if ((opc == 3) && (size < 2)) {
		return []any{alWrap(alShl(1, size)), true, true}
	} else {
		return nil
	}
}

// Loads and stores: unsigned offset, unscaled immediate, and register offset single registers, signed-offset
// pairs, plus shim-restricted `ldar`/`ldarb` (op 24), `ldaxr`/`stlxr` (op 23), and 64-bit `stp-pre`/`ldp-post`
// (op 22, enforced by `xcl-shim-step-op`); literal loads, unprivileged/other writebacks, and structure loads fail closed.
func xclA64Ls(w int64) any {
	rt := (w & 31)
	rn := xclAb(w, 5, 5)
	v := xclAb(w, 26, 1)
	size := xclAb(w, 30, 2)
	opc := xclAb(w, 22, 2)
	key := func() any { if (v == 1) { return xclAvk(rt) }; return rt }()
	keys := func() any { if ((v == 0) && (rt == 31)) { return nil }; return []any{key} }()
	if (((w & 1073740800) == 148896768) && ((size == 0) || (size == 3))) {
		return xclIns(4, 24, keys, nil, []any{rn, -1, 0, alWrap(alShl(1, size)), 1, 1}, -1, "ldar")
	} else if ((w & 4294966272) == 3361733632) {
		return xclIns(4, 23, keys, []any{rn}, nil, -1, "ldaxr")
	} else if ((w & 4292934656) == 3355507712) {
		return xclIns(4, 23, xclAz(xclAb(w, 16, 5)), alCons(rn, keys), nil, -1, "stlxr")
	} else if ((w & 989855744) == 402653184) {
		return xclBad(4, "pc-relative literal load (inline data in .text)")
	} else if ((w & 989855744) == 956301312) {
		wl := xclAlsWl(size, v, opc)
		if (wl == nil) {
			return xclBad(4, "unmodeled load/store")
		} else {
			return xclAls(
				alAt(wl, 1),
				keys,
				[]any{
					rn,
					-1,
					alWrap((xclAb(w, 10, 12) * alAt(wl, 0))),
					alAt(wl, 0),
					func() any { if alTruthy(alAt(wl, 1)) { return 1 }; return 2 }(),
					1,
				},
				"ldr/str",
				alAt(wl, 2),
			)
		}
	} else if ((w & 991952896) == 939524096) {
		wl := xclAlsWl(size, v, opc)
		m := xclAb(w, 10, 2)
		if ((wl == nil) || (!(m == 0))) {
			return xclBad(4, "unmodeled load/store (writeback or unprivileged)")
		} else {
			return xclAls(
				alAt(wl, 1),
				keys,
				[]any{
					rn,
					-1,
					xclAsx(xclAb(w, 12, 9), 9),
					alAt(wl, 0),
					func() any { if alTruthy(alAt(wl, 1)) { return 1 }; return 2 }(),
					1,
				},
				"ldur/stur",
				alAt(wl, 2),
			)
		}
	} else if ((w & 991955968) == 941623296) {
		wl := xclAlsWl(size, v, opc)
		rm := xclAb(w, 16, 5)
		opt := xclAb(w, 13, 3)
		if ((wl == nil) || (rm == 31) || (!((opt == 2) || (opt == 3)))) {
			return xclBad(4, "unmodeled register-offset load/store (only uxtw/lsl index)")
		} else {
			return xclAls(
				alAt(wl, 1),
				keys,
				[]any{
					rn,
					rm,
					0,
					alAt(wl, 0),
					func() any { if alTruthy(alAt(wl, 1)) { return 1 }; return 2 }(),
					func() any { if (xclAb(w, 12, 1) == 1) { return alAt(wl, 0) }; return 1 }(),
				},
				"ldr/str reg",
				alAt(wl, 2),
			)
		}
	} else if ((w & 973078528) == 671088640) {
		m := xclAb(w, 23, 2)
		ld := (xclAb(w, 22, 1) == 1)
		o2 := xclAb(w, 30, 2)
		wd := func() any {
			if (v == 1) {
				return alWrap(alShl(4, o2))
			} else if (o2 == 2) {
				return 8
			} else {
				return 4
			}
		}()
		rt2 := xclAb(w, 10, 5)
		k2 := func() any { if (v == 1) { return xclAvk(rt2) }; return rt2 }()
		ks := xavAppendFast(
			keys,
			func() any { if ((v == 0) && (rt2 == 31)) { return nil }; return []any{k2} }(),
		)
		if ((v == 0) &&
			(o2 == 2) &&
			(((m == 3) && (!alTruthy(ld))) || ((m == 1) && alTruthy(ld))) &&
			(rn == 31)) {
			return vecSet(
				vecSet(
					xclIns(
						4,
						22,
						func() any { if alTruthy(ld) { return ks }; return nil }(),
						func() any { if alTruthy(ld) { return nil }; return ks }(),
						[]any{rn, -1, 0, 16, func() any { if alTruthy(ld) { return 1 }; return 2 }(), 1},
						-1,
						"ldp/stp-wb",
					),
					9,
					alWrap((xclAsx(xclAb(w, 15, 7), 7) * wd)),
				),
				10,
				[]any{rt, rt2},
			)
		} else if ((m == 1) || (m == 3) || (o2 == 3) || ((v == 0) && (o2 == 1))) {
			return xclBad(4, "unmodeled load/store pair (writeback)")
		} else {
			ins := xclIns(
				4,
				0,
				func() any { if alTruthy(ld) { return ks }; return nil }(),
				func() any { if alTruthy(ld) { return nil }; return ks }(),
				[]any{
					rn,
					-1,
					alWrap((xclAsx(xclAb(w, 15, 7), 7) * wd)),
					alWrap((2 * wd)),
					func() any { if alTruthy(ld) { return 1 }; return 2 }(),
					1,
				},
				-1,
				"ldp/stp",
			)
			if (wd == 8) {
				return vecSet(
					ins,
					10,
					[]any{
						func() any { if ((v == 0) && (rt == 31)) { return -1 }; return key }(),
						func() any { if ((v == 0) && (rt2 == 31)) { return -1 }; return k2 }(),
					},
				)
			} else {
				return ins
			}
		}
	} else {
		return xclBad(4, alCat("unmodeled load/store word 0x", xclHex(w)))
	}
}

// Advanced SIMD and crypto extension instructions.
func xclA64Simd(w int64) any {
	rd := xclAvk((w & 31))
	rn := xclAvk(xclAb(w, 5, 5))
	rm := xclAvk(xclAb(w, 16, 5))
	if (((w & 4294904832) == 1311246336) && (xclAb(w, 12, 5) >= 4) && (xclAb(w, 12, 5) <= 7)) {
		return xclA4(
			[]any{rd},
			func() any { if (xclAb(w, 12, 5) < 6) { return []any{rd, rn} }; return []any{rn} }(),
			"aes",
		)
	} else if (((w & 4292905984) == 1577058304) && (xclAb(w, 12, 3) <= 6)) {
		return xclA4([]any{rd}, []any{rd, rn, rm}, "sha 3-reg")
	} else if ((w & 4294966272) == 1579681792) {
		return xclA4([]any{rd}, []any{rn}, "sha1h")
	} else if (((w & 4294966272) == 1579685888) || ((w & 4294966272) == 1579689984)) {
		return xclA4([]any{rd}, []any{rd, rn}, "sha1su1/sha256su0")
	} else if ((w & 4292934656) == 3462433792) {
		return xclA4([]any{rd}, []any{rn, rm}, "rax1")
	} else if (((w & 4292931584) == 3462430720) && (xclAb(w, 10, 2) <= 2)) {
		return xclA4([]any{rd}, []any{rd, rn, rm}, "sha512 3-reg")
	} else if ((w & 4294963200) == 3468722176) {
		return xclA4([]any{rd}, []any{rd, rn}, "sha512su0")
	} else if ((w & 4290805760) == 3456106496) {
		return xclA4([]any{rd}, []any{rn, rm, xclAvk(xclAb(w, 10, 5))}, "eor3/bcax")
	} else if ((w & 4292870144) == 3464495104) {
		return xclA4([]any{rd}, []any{rn, rm}, "xar")
	} else if ((w & 2669675520) == 236979200) {
		return xclA643same(w, rd, rn, rm)
	} else if ((w & 2669677568) == 236978176) {
		o := xclAb(w, 12, 4)
		return xclA4(
			[]any{rd},
			func() any {
				if (alTruthy(member(o, []any{5, 8, 9, 10, 11})) ||
					(alTruthy(member(o, []any{4, 6})) && (xclAb(w, 30, 1) == 1))) {
					return []any{rd, rn, rm}
				} else {
					return []any{rn, rm}
				}
			}(),
			"simd 3-diff",
		)
	} else if (((w & 2671643648) == 236980224) &&
		(xclAb(w, 12, 5) == 31) &&
		(xclAb(w, 29, 1) == 1) &&
		(xclAb(w, 22, 2) >= 2)) {
		return xclBad(4, "fsqrt (variable latency)")
	} else if ((w & 2671643648) == 236980224) {
		o := xclAb(w, 12, 5)
		return xclA4(
			[]any{rd},
			func() any { if ((o == 3) || (o == 6) || (alTruthy(member(o, []any{18, 20, 22})) && (xclAb(w, 30, 1) == 1))) { return []any{rd, rn} }; return []any{rn} }(),
			"simd 2-misc",
		)
	} else if ((w & 2671643648) == 238028800) {
		return xclA4([]any{rd}, []any{rn}, "simd across")
	} else if ((w & 2682291200) == 234882048) {
		return xclA64Copy(w, rd, rn)
	} else if ((w & 3219162112) == 771751936) {
		return xclA4([]any{rd}, []any{rn, rm}, "ext")
	} else if ((w & 3206581248) == 234883072) {
		return xclA4([]any{rd}, []any{rn, rm}, "zip/uzp/trn")
	} else if ((w & 3206585344) == 234881024) {
		return xclA4(
			[]any{rd},
			alCons(rm, xavAppendFast(
				func() any { if (xclAb(w, 12, 1) == 1) { return []any{rd} }; return nil }(),
				xclMapl(
					func(i any) any {
						return xclAvk((alWrap((xclAb(w, 5, 5) + i)) & 31))
					},
					xclRange(0, alWrap((1 + xclAb(w, 13, 2))), nil),
				),
			)),
			"tbl/tbx",
		)
	} else if (((w & 2675966976) == 251659264) && (xclAb(w, 19, 4) == 0)) {
		return xclA64Modimm(w, rd)
	} else if ((w & 2675966976) == 251659264) {
		o := xclAb(w, 11, 5)
		u := xclAb(w, 29, 1)
		q := xclAb(w, 30, 1)
		return xclA4(
			[]any{rd},
			func() any {
				if (alTruthy(member(o, []any{2, 6, 8})) ||
					((o == 10) && (u == 1)) ||
					((o >= 16) && (o <= 19) && (q == 1))) {
					return []any{rd, rn}
				} else {
					return []any{rn}
				}
			}(),
			"simd shift-imm",
		)
	} else {
		return xclBad(4, alCat("unmodeled SIMD/FP word 0x", xclHex(w)))
	}
}

// Advanced SIMD three-same: eor v, v (same register) is a zero idiom, orr v, v a move; bsl/bit/bif, mla/mls,
// saba/uaba, fmla/fmls, fmlal/fmlsl (opcode 29, U = 0) and fmlal2/fmlsl2 also read the destination.
func xclA643same(w int64, rd int64, rn int64, rm int64) any {
	o := xclAb(w, 11, 5)
	u := xclAb(w, 29, 1)
	sz := xclAb(w, 22, 2)
	if ((o == 31) && (u == 1) && (sz < 2)) {
		return xclBad(4, "fdiv (variable-latency divide)")
	} else if ((o == 3) && (u == 1) && (sz == 0) && (rn == rm)) {
		return xclPub(4, []any{rd}, 0, "eor zero")
	} else if ((o == 3) && (u == 0) && (sz == 2) && (rn == rm)) {
		return xclIns(4, 1, []any{rd}, []any{rn}, nil, -1, "mov")
	} else if (((o == 3) && (u == 1) && (sz > 0)) ||
		(o == 15) ||
		(o == 18) ||
		(o == 25) ||
		((o == 29) && (u == 0))) {
		return xclA4([]any{rd}, []any{rd, rn, rm}, "simd 3-same acc")
	} else {
		return xclA4([]any{rd}, []any{rn, rm}, "simd 3-same")
	}
}

// Advanced SIMD copy: dup (element / general), ins (general / element), smov, umov.
func xclA64Copy(w int64, rd int64, rn int64) any {
	op := xclAb(w, 29, 1)
	i4 := xclAb(w, 11, 4)
	gd := (w & 31)
	gn := xclAb(w, 5, 5)
	if (op == 1) {
		if (xclAb(w, 30, 1) == 1) {
			return xclA4([]any{rd}, []any{rd, rn}, "ins element")
		} else {
			return xclBad(4, "unallocated copy")
		}
	} else if (i4 == 0) {
		return xclA4([]any{rd}, []any{rn}, "dup element")
	} else if (i4 == 1) {
		return xclA4([]any{rd}, xclAz(gn), "dup general")
	} else if (i4 == 3) {
		return xclA4([]any{rd}, alCons(rd, xclAz(gn)), "ins general")
	} else if ((i4 == 5) || (i4 == 7)) {
		return xclA4(xclAz(gd), []any{rn}, "umov/smov")
	} else {
		return xclBad(4, "unmodeled SIMD copy")
	}
}

// Advanced SIMD modified immediate: orr/bic immediate read the destination; movi/mvni/fmov write a public constant
// (zero when every immediate bit is clear and the form is movi).
func xclA64Modimm(w int64, rd int64) any {
	op := xclAb(w, 29, 1)
	cm := xclAb(w, 12, 4)
	imm := (alWrap(alShl(xclAb(w, 16, 3), 5)) | xclAb(w, 5, 5))
	if (((cm & 1) == 1) && (cm < 12)) {
		return xclA4([]any{rd}, []any{rd}, "orr/bic imm")
	} else {
		return xclPub(
			4,
			[]any{rd},
			func() any { if ((imm == 0) && ((op == 0) || (cm == 14))) { return 0 }; return -1 }(),
			"movi",
		)
	}
}

// Synthetic machine-code units (arch hex expect-pass needle): secret branches, secret addresses, divides, missing
// register / stack zeroization, unknown opcodes, calls, literal pools, partial-width writes, verdict loops and their
// zeroized or public twins (an optional fifth element names the leaf policy).
func xclUnitCases() any {
	return []any{
		[]any{"x86-64", "488b07 4885c0 7400 c3", nil, "conditional branch on secret data"},
		[]any{"x86-64", "488b07 488b1c06 c3", nil, "secret-indexed memory access"},
		[]any{"x86-64", "48f7f9 c3", nil, "variable-latency divide"},
		[]any{"x86-64", "f30f6f07 c3", nil, "secret left in xmm0"},
		[]any{
			"x86-64",
			"4883ec10 f30f6f07 f30f7f0424 660fefc0 4883c410 c3",
			nil,
			"stack cells hold secret",
		},
		[]any{"x86-64", "4883ec10 f30f6f07 f30f7f0424 660fefc0 f30f7f0424 4883c410 c3", true, ""},
		[]any{"x86-64", "c5fe6f07 660fefc0 c3", nil, "ymm0.hi"},
		[]any{"x86-64", "c5fe6f07 c5f877 660fefc0 c3", true, ""},
		[]any{"x86-64", "0f0b c3", nil, "unknown opcode"},
		[]any{"x86-64", "488b07 b005 4885c0 7400 c3", nil, "conditional branch on secret data"},
		[]any{"x86-64", "c3 0000", nil, "possible inline data"},
		[]any{
			"aarch64",
			"010040f9 410000b4 c0035fd6 c0035fd6",
			nil,
			"conditional branch on secret data",
		},
		[]any{"aarch64", "010040f9 626861f8 c0035fd6", nil, "secret-indexed memory access"},
		[]any{"aarch64", "2008c29a c0035fd6", nil, "variable-latency divide"},
		[]any{"aarch64", "0000c03d c0035fd6", nil, "secret left in v0"},
		[]any{
			"aarch64",
			"ff4300d1 0000c03d e003803d 00e4006f ff430091 c0035fd6",
			nil,
			"stack cells hold secret",
		},
		[]any{"aarch64", "ff4300d1 0000c03d e003803d 00e4006f e003803d ff430091 c0035fd6", true, ""},
		[]any{"aarch64", "41000058 c0035fd6", nil, "literal load"},
		[]any{"x86-64", "488b07 30c0 4885c0 7400 c3", nil, "conditional branch on secret data"},
		[]any{"x86-64", "488b07 30e4 4885c0 7400 c3", nil, "conditional branch on secret data"},
		[]any{"x86-64", "488b07 6631c0 4885c0 7400 c3", nil, "conditional branch on secret data"},
		[]any{"x86-64", "488b07 28c0 4885c0 7400 c3", nil, "conditional branch on secret data"},
		[]any{"x86-64", "488b07 31c0 4885c0 7400 c3", true, ""},
		[]any{
			"x86-64",
			"4881ec00010000 31c9 6681c18000 f30f6f07 f30f7f040c 660fefc0 f30f7f0424 4881c400010000 c3",
			nil,
			"unbounded offset",
		},
		[]any{"x86-64", "488b07 660fb6c1 4885c0 7400 c3", nil, "conditional branch on secret data"},
		[]any{"x86-64", "488b07 668d4101 4885c0 7400 c3", nil, "conditional branch on secret data"},
		[]any{
			"x86-64",
			"4883ec10 48896740 488b4740 488b7708 f30f6f06 f30f7f00 660fefc0 4883c410 c3",
			nil,
			"stack pointer stored outside",
			"rt_aead_aes128_gcm_hw",
		},
		[]any{
			"x86-64",
			"4883ec20 c7042405000000 c744240405000000 488b0c24 f30f6f07 f30f7f040c 660fefc0 f30f7f0424 f30f7f442410 4883c420 c3",
			nil,
			"unbounded offset",
		},
		[]any{
			"x86-64",
			"4883ec20 48c7042405000000 488b0c24 f30f6f07 f30f7f040c 660fefc0 f30f7f0424 f30f7f442410 4883c420 c3",
			true,
			"",
		},
		[]any{
			"x86-64",
			"488b7708 488b5710 31c9 4531c9 0fb6040e 440fb6040a 4431c0 4c09c8 750d 4883c101 4883f910 72e5 31c0 c3 b801000000 c3",
			nil,
			"verdict branch inside a loop",
			"rt_aead_aes128_gcm_hw",
		},
		[]any{"x86-64", "488b7708 488b06 488b4e08 4809c8 7400 c3", true, "", "rt_aead_aes128_gcm_hw"},
		[]any{"x86-64", "488b442408 4885c0 7400 c3", nil, "stack load above the entry stack pointer"},
		[]any{"x86-64", "488b4424c0 4885c0 7400 c3", nil, "conditional branch on secret data"},
		[]any{
			"aarch64",
			"ff4300d1 e10340f9 610000b4 ff430091 c0035fd6 ff430091 c0035fd6",
			nil,
			"conditional branch on secret data",
		},
		[]any{
			"x86-64",
			"488b7708 488b06 488b4e08 08c8 7a00 c3",
			nil,
			"conditional branch on secret data",
			"rt_aead_aes128_gcm_hw",
		},
		[]any{
			"x86-64",
			"488b7708 488b06 488b4e08 09c8 7800 c3",
			nil,
			"conditional branch on secret data",
			"rt_aead_aes128_gcm_hw",
		},
		[]any{
			"x86-64",
			"4883ec10 4885ff 740a 48c7042400000000 eb02 eb00 488b0424 4885c0 7400 4883c410 c3",
			nil,
			"conditional branch on secret data",
		},
		[]any{
			"x86-64",
			"4883ec10 4885ff 7408 48c7042400000000 488b0424 4885c0 7400 4883c410 c3",
			nil,
			"conditional branch on secret data",
		},
		[]any{
			"x86-64",
			"4883ec10 4885ff 7416 48c7042400000000 488b0424 4885c0 7400 4883c410 c3 48c7042401000000 ebe8",
			true,
			"",
		},
		[]any{
			"aarch64",
			"ff4300d1 610000b4 ff0300f9 02000014 01000014 e20340f9 220000b4 ff430091 c0035fd6",
			nil,
			"conditional branch on secret data",
		},
		[]any{
			"x86-64",
			"4883ec10 4885ff 740d f30f6f07 f30f7f0424 660fefc0 eb00 4883c410 c3",
			nil,
			"stack cells hold secret",
		},
		[]any{
			"aarch64",
			"010440f9 020840f9 030080d2 24686338 45686338 8400054a 840007aa a40000b5 63040091 7f4000f1 23ffff54 c0035fd6 c0035fd6",
			nil,
			"verdict branch inside a loop",
			"rt_aead_aes128_gcm_hw",
		},
		[]any{
			"aarch64",
			"010440f9 240040f9 250440f9 840005aa 240000b4 c0035fd6",
			true,
			"",
			"rt_aead_aes128_gcm_hw",
		},
		[]any{
			"aarch64",
			"010440f9 240040f9 250440f9 8400052a 240000b4 c0035fd6",
			nil,
			"conditional branch on secret data",
			"rt_aead_aes128_gcm_hw",
		},
		[]any{
			"aarch64",
			"010440f9 240040f9 250440f9 84fc45aa 240000b4 c0035fd6",
			nil,
			"conditional branch on secret data",
			"rt_aead_aes128_gcm_hw",
		},
		[]any{
			"aarch64",
			"010440f9 240040f9 250440f9 840005aa 24000034 c0035fd6",
			nil,
			"conditional branch on secret data",
			"rt_aead_aes128_gcm_hw",
		},
		[]any{
			"aarch64",
			"010440f9 240040f9 250440f9 840005aa 24000036 c0035fd6",
			nil,
			"conditional branch on secret data",
			"rt_aead_aes128_gcm_hw",
		},
		[]any{
			"aarch64",
			"010440f9 240040f9 250440f9 400000b4 840005aa 240000b4 c0035fd6",
			nil,
			"conditional branch on secret data",
			"rt_aead_aes128_gcm_hw",
		},
		[]any{"aarch64", "0000c03d 2028a14e c0035fd6", nil, "secret left in v0"},
		[]any{"aarch64", "0000c03d 2040a14e c0035fd6", nil, "secret left in v0"},
		[]any{"aarch64", "0000c03d 038c65ce 00e4006f c0035fd6", nil, "secret left in v3"},
		[]any{"aarch64", "0000c03d 038c65ce 00e4006f 03e4006f c0035fd6", true, ""},
		[]any{"aarch64", "0000c03d 808c65ce c0035fd6", true, ""},
		[]any{"aarch64", "ff831ff8 c0035fd6", nil, "outside the allocated frame"},
		[]any{"aarch64", "e10340f9 c0035fd6", nil, "outside the allocated frame"},
		[]any{"aarch64", "ff4308d1 212040d3 e06ba13c 00e4006f ff430891 c0035fd6", true, ""},
		[]any{
			"aarch64",
			"010040f9 212040d3 410000b4 c0035fd6 c0035fd6",
			nil,
			"conditional branch on secret data",
		},
		[]any{
			"aarch64",
			"0b0040f9 610140b9 c0035fd6",
			nil,
			"secret left in x1",
			"rt_aead_aes128_ecb_hw",
		},
		[]any{"aarch64", "0b0040f9 610140b9 010080d2 c0035fd6", true, "", "rt_aead_aes128_ecb_hw"},
		[]any{
			"aarch64",
			"ef0300aa ee1d40f9 c60140f9 c70540f9 080106ca 290107ca 080109aa 280000b4 c0035fd6",
			true,
			"",
			"rt_aead_chacha20_avx2",
		},
		[]any{
			"aarch64",
			"ef0300aa ee1d40f9 c60140f9 c70540f9 080106ca 1f2003d5 080109aa 280000b4 c0035fd6",
			nil,
			"conditional branch on secret data",
			"rt_aead_chacha20_avx2",
		},
		[]any{
			"aarch64",
			"ff8300d1 0000c03d e003803d e10b8039 00e4006f e003803d ff830091 410000b4 c0035fd6 c0035fd6",
			nil,
			"conditional branch on secret data",
		},
		[]any{
			"aarch64",
			"ff0304d1 021080d2 e20300f9 e1038039 0000c03d e06ba13c 00e4006f e003803d e007803d e00b803d e00f803d e013803d e017803d e01b803d e01f803d e023803d ff030491 c0035fd6",
			nil,
			"unbounded offset",
		},
		[]any{
			"aarch64",
			"ff4300d1 0000c03d e003803d 00e4006f e003803d e10b8039 ff430091 410000b4 c0035fd6 c0035fd6",
			true,
			"",
		},
		[]any{
			"x86-64",
			"4883ec20 48c744240200001000 8b4c2404 f30f6f07 f30f7f040c 660fefc0 f30f7f0424 4883c420 c3",
			nil,
			"unbounded offset",
		},
		[]any{
			"x86-64",
			"4883ec20 488b4f08 31c0 4889f7 aa f30f6f07 f30f7f040c 660fefc0 f30f7f0424 4883c420 c3",
			nil,
			"stos without rep",
			"rt_aead_aes128_gcm_hw",
		},
		[]any{"x86-64", "488b07 6651 6658 4885c0 7400 c3", nil, "16-bit push"},
		[]any{"x86-64", "488b07 51 6658 4885c0 7400 c3", nil, "16-bit pop"},
		[]any{"x86-64", "488b07 50 5c c3", nil, "unbalanced stack pointer"},
		[]any{"x86-64", "62e1fe486f07 c5f877 c3", nil, "secret left in xmm16"},
		[]any{"x86-64", "62e1fe486f07 62a17d40efc0 c3", true, ""},
		[]any{"x86-64", "62e1fe496f07 c3", nil, "unmodeled EVEX"},
		[]any{
			"x86-64",
			"4881ec80000000 62f1fe486f07 62f1fe487f442401 c5fc77 4881c480000000 c3",
			nil,
			"stack cells hold secret",
		},
		[]any{
			"x86-64",
			"4881ec80000000 62f1fe486f07 62f1fe487f442401 c5fc77 62f1fe487f842440000000 4881c480000000 c3",
			true,
			"",
		},
		[]any{"aarch64", "010040f9 20005fd6", nil, "unmodeled branch"},
		[]any{"aarch64", "1e0040f9 c0035fd6", nil, "secret link register x30"},
		[]any{
			"x86-64",
			"4883ec10 f30f6f07 f30f7f0424 660fefc0 89e0 f30f7f00 4883c410 c3",
			nil,
			"missing zeroization",
		},
		[]any{
			"aarch64",
			"ff4300d1 0000c03d e003803d 00e4006f e1030011 2000803d ff430091 c0035fd6",
			nil,
			"missing zeroization",
		},
		[]any{
			"x86-64",
			"4883ec20 4889642410 4889642418 488b442414 f30f6f07 f30f7f0424 660fefc0 f30f7f00 4883c420 c3",
			nil,
			"missing zeroization",
		},
		[]any{
			"aarch64",
			"ff8300d1 e1030091 e10b00f9 e2434039 0000c03d e003803d 00e4006f 4000803d ff830091 c0035fd6",
			nil,
			"missing zeroization",
		},
		[]any{
			"aarch64",
			"ff8300d1 e1030091 e17f01a9 e20f40f9 0000c03d e003803d 00e4006f 4000803d ff830091 c0035fd6",
			nil,
			"missing zeroization",
		},
		[]any{"aarch64", "200040f9 4000c1da 400000b4 c0035fd6 c0035fd6", nil, "pointer authentication"},
		[]any{"aarch64", "200040f9 4010c1da 400000b4 c0035fd6 c0035fd6", nil, "pointer authentication"},
		[]any{"aarch64", "0000c03d 01e4006f 2068204e 01e4006f c0035fd6", nil, "secret left in v0"},
		[]any{"aarch64", "0000c03d 01e4006f 2068204e 00e4006f 01e4006f c0035fd6", true, ""},
		[]any{
			"aarch64",
			"0000c03d 01e4006f 02e4006f 20ec220e 01e4006f 02e4006f c0035fd6",
			nil,
			"secret left in v0",
		},
		[]any{
			"aarch64",
			"0000c03d 01e4006f 02e4006f 20eca20e 01e4006f 02e4006f c0035fd6",
			nil,
			"secret left in v0",
		},
		[]any{"x86-64", "488b07 31c9 660f8500000000 c3", nil, "operand-size prefixed"},
		[]any{"x86-64", "66eb00 c3", nil, "operand-size prefixed"},
		[]any{"x86-64", "66c3", nil, "operand-size prefixed"},
		[]any{"x86-64", "f3c3", true, ""},
		[]any{"x86-64", "31c9 480f8500000000 c3", true, ""},
		[]any{"x86-64", "488b0f 48d3e0 c3", nil, "secret variable shift count"},
		[]any{"x86-64", "b903000000 488b07 48d3e0 c3", true, ""},
		[]any{"aarch64", "020040f9 2020c29a c0035fd6", nil, "secret variable shift count"},
		[]any{"aarch64", "010040f9 620080d2 2020c29a c0035fd6", true, ""},
	}
}

// True when some message of errs contains needle.
func xclErrsHas(errs any, needle string) bool {
	if (errs == nil) {
		return nil
	} else if (stringFind(alHead(errs), needle, 0) >= 0) {
		return true
	} else {
		return xclErrsHas(alTail(errs), needle)
	}
}

// Run the units using precomputed single-source `(emap, smap)`: (pair ok-p "<passed>/<total>" or the failing unit).
func xclSelftestLoop(cases any, n int64, emap any, smap any) any {
	if (cases == nil) {
		return alCons(true, alCat(alStr(n), "/", alStr(n)))
	} else {
		c := alHead(cases)
		code := xclUnhex(nth(1, c), 0, nil)
		pol := func() any { if (xavListLen(c) > 4) { return xclPolicyWith(nth(0, c), nth(4, c), emap, smap) }; return []any{2, 0} }()
		r := xclAudit(code, 0, alLen(code), 4194304, nth(0, c), "unit", pol)
		ok := func() any { if alTruthy(nth(2, c)) { return alAt(r, 0) }; return alAnd((!(alTruthy(alAt(r, 0)))), func() any { return xclErrsHas(alAt(r, 1), nth(3, c)) }) }()
		if alTruthy(ok) {
			return xclSelftestLoop(alTail(cases), alWrap((n + 1)), emap, smap)
		} else {
			return alCons(nil, alCat(nth(0, c), " ", nth(1, c)))
		}
	}
}

// Unit regression checks for `xcl-find-ins-at-off` binary search (exact, interior, boundary, and out-of-range offsets)
// and single-source map coverage for `xcl-shim-ops` and `xcl-x64-ecc-leaves`.
// local
func xclBsearchAndMapsOkP(emap any, smap any) bool {
	i0 := vecSet(xclIns(4, 0, nil, nil, nil, 0, "a"), 11, 0)
	i1 := vecSet(xclIns(6, 0, nil, nil, nil, 0, "b"), 11, 4)
	i2 := vecSet(xclIns(5, 0, nil, nil, nil, 0, "c"), 11, 10)
	im := alPut(alPut(alPut(map[any]any{}, 0, i0), 1, i1), 2, i2)
	om := alPut(alPut(alPut(map[any]any{}, 0, 0), 4, 1), 10, 2)
	bsOk := ((xclFindInsAtOff(im, om, 3, 0) == 0) &&
		(xclFindInsAtOff(im, om, 3, 3) == 0) &&
		(xclFindInsAtOff(im, om, 3, 4) == 1) &&
		(xclFindInsAtOff(im, om, 3, 7) == 1) &&
		(xclFindInsAtOff(im, om, 3, 9) == 1) &&
		(xclFindInsAtOff(im, om, 3, 10) == 2) &&
		(xclFindInsAtOff(im, om, 3, 14) == 2) &&
		(xclFindInsAtOff(im, om, 3, -1) == -1) &&
		(xclFindInsAtOff(im, om, 3, 15) == -1) &&
		(xclFindInsAtOff(map[any]any{}, map[any]any{}, 0, 0) == -1))
	eOk := alAnd(
		(alLen(emap) == xavListLen(xclX64EccLeaves())),
		func() any {
			return xavListFold(
				func(ok bool, s string) bool {
					return (alTruthy(ok) && alEqual(xclPolicyWith("x86-64", s, emap, smap), []any{3, 0}))
				},
				true,
				xclX64EccLeaves(),
			)
		},
	)
	sOk := alAnd(
		(alLen(smap) == xavListLen(xclShimOps())),
		func() any {
			return xavListFold(
				func(ok bool, row any) bool {
					return (alTruthy(ok) && alEqual(xclShimPolicyWith("x86-64", alHead(row), smap), []any{4, 0, row}))
				},
				true,
				xclShimOps(),
			)
		},
	)
	iv := alCons(16, 24)
	poOk := (alEqual(xctPoJoin(xctPoJoin(0, 8), iv), alCons(0, 24)) &&
		alEqual(xctPoJoin(0, xctPoJoin(8, iv)), alCons(0, 24)) &&
		alEqual(xctPoJoin(iv, xctPoJoin(0, 8)), alCons(0, 24)) &&
		alEqual(xctPoJoin(xctPoJoin(iv, 8), 0), alCons(0, 24)) &&
		alEqual(xctPoJoin(8, xctPoJoin(iv, 0)), alCons(0, 24)) &&
		alEqual(xctPoJoin(xctPoJoin(0, iv), 8), alCons(0, 24)) &&
		alEqual(xctPoJoin(xctPoJoin(9, 10), []any{12}), []any{9}) &&
		alEqual(xctPoJoin(9, xctPoJoin(10, []any{12})), []any{9}) &&
		alEqual(xctPoJoin(xctPoJoin(0, 5000), 10), []any{0}) &&
		alEqual(xctPoJoin(0, xctPoJoin(5000, 10)), []any{0}) &&
		alEqual(xctPoWiden(alCons(0, 5), alCons(0, 6)), alCons(0, 8)) &&
		alEqual(xctPoWiden(alCons(0, 8), alCons(0, 9)), alCons(0, 16)) &&
		alEqual(xctPoWiden(alCons(0, 4096), alCons(0, 4097)), []any{0}) &&
		alEqual(xctPoWiden(alCons(16, 4096), alCons(15, 4096)), alCons(8, 4096)))
	rs1 := alPut(map[any]any{}, "r1", true)
	av5 := xctWithPo(xctMk(nil, 0, 0, nil, nil, rs1, nil), alCons(0, 5))
	av6 := xctWithPo(xctMk(nil, 0, 0, nil, nil, rs1, nil), 6)
	ca5 := xctDef(alPut(alPut(map[any]any{}, "vals", alPut(map[any]any{}, "p", av5)), "pass", 5), "p", av6)
	ca6 := xctDef(alPut(alPut(map[any]any{}, "vals", alPut(map[any]any{}, "p", av5)), "pass", 6), "p", av6)
	va5 := alGet(alGet(ca5, "vals"), "p")
	va6 := alGet(alGet(ca6, "vals"), "p")
	sb5 := []any{alPut(map[any]any{}, 7, av5), []any{nil, nil, nil}, map[any]any{}, map[any]any{}}
	sb6 := []any{alPut(map[any]any{}, 7, av6), []any{nil, nil, nil}, map[any]any{}, map[any]any{}}
	cb0 := alPut(alPut(alPut(alPut(alPut(alPut(map[any]any{}, "arch", "x64"), "spreg", 4), "states", alPut(map[any]any{}, 1, sb5)), "leq", alPut(map[any]any{}, 1, map[any]any{})), "work", nil), "lcnt", alPut(map[any]any{}, 1, 5))
	cb5 := xcbPropagate(cb0, 1, sb6)
	cb6 := xcbPropagate(alPut(cb0, "lcnt", alPut(map[any]any{}, 1, 6)), 1, sb6)
	vb5 := alGet(alAt(alGet(alGet(cb5, "states"), 1), 0), 7)
	vb6 := alGet(alAt(alGet(alGet(cb6, "states"), 1), 0), 7)
	wdOk := (alEqual(xctPo(va5), alCons(0, 6)) &&
		alEqual(xctRs(va5), rs1) &&
		alEqual(xctPo(va6), alCons(0, 8)) &&
		alEqual(xctRs(va6), rs1) &&
		alEqual(xctPo(vb5), alCons(0, 6)) &&
		alEqual(xctRs(vb5), rs1) &&
		alEqual(xctPo(vb6), alCons(0, 8)) &&
		alEqual(xctRs(vb6), rs1))
	egSw := xctEntryGuards(
		[]any{
			alSym("func"),
			alSym("g_sw_entry"),
			[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("block"),
				alSym("entry"),
				[]any{[]any{alSym("b"), alSym("val")}, []any{alSym("a"), alSym("val")}},
				[]any{alSym("="), []any{alSym("b0"), alSym("i64")}, []any{alSym("l.val.bits"), alSym("b")}},
				[]any{
					alSym("="),
					[]any{alSym("t0"), alSym("i64")},
					[]any{alSym("l.and"), alSym("b0"), []any{alSym("i"), 7}},
				},
				[]any{
					alSym("="),
					[]any{alSym("c0"), alSym("b1")},
					[]any{alSym("l.ne"), alSym("t0"), []any{alSym("i"), 2}},
				},
				[]any{alSym("br"), alSym("c0"), []any{alSym("bad")}, []any{alSym("ok")}},
			},
			[]any{
				alSym("block"),
				alSym("bad"),
				nil,
				[]any{alSym("trap"), []any{alSym("sym"), alSym("type")}},
			},
			[]any{
				alSym("block"),
				alSym("ok"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("z"), alSym("val")},
					[]any{alSym("h.const"), []any{alSym("i"), 0}},
				},
				[]any{alSym("ret"), alSym("z")},
			},
		},
	)
	egBare := xctEntryGuards(
		[]any{
			alSym("func"),
			alSym("g_bare"),
			[]any{alSym("a"), alSym("b")},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("block"),
				alSym("entry"),
				[]any{alSym("b"), alSym("a")},
				[]any{alSym("="), []any{alSym("b0"), alSym("i64")}, []any{alSym("l.val.bits"), alSym("b")}},
				[]any{
					alSym("="),
					[]any{alSym("t0"), alSym("i64")},
					[]any{alSym("l.and"), alSym("b0"), []any{alSym("i"), 7}},
				},
				[]any{
					alSym("="),
					[]any{alSym("c0"), alSym("b1")},
					[]any{alSym("l.ne"), alSym("t0"), []any{alSym("i"), 2}},
				},
				[]any{alSym("br"), alSym("c0"), []any{alSym("bad")}, []any{alSym("ok")}},
			},
			[]any{
				alSym("block"),
				alSym("bad"),
				nil,
				[]any{alSym("trap"), []any{alSym("sym"), alSym("type")}},
			},
			[]any{
				alSym("block"),
				alSym("ok"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("z"), alSym("val")},
					[]any{alSym("h.const"), []any{alSym("i"), 0}},
				},
				[]any{alSym("ret"), alSym("z")},
			},
		},
	)
	p0 := alPut(alPut(map[any]any{}, "a", "pa"), "b", "pb")
	pPar := xctGuardBindJargs([]any{"a", "b"}, []any{alSym("b"), alSym("a")}, p0, p0)
	egOk := (alEqual(alGet(egSw, "a"), alCons(2, -1)) &&
		(!(alHas(egSw, "b"))) &&
		alEqual(alGet(egBare, "a"), alCons(2, -1)) &&
		(!(alHas(egBare, "b"))) &&
		alEqual(alGet(pPar, "a"), "pb") &&
		alEqual(alGet(pPar, "b"), "pa"))
	return (alTruthy(bsOk) &&
		alTruthy(eOk) &&
		alTruthy(sOk) &&
		alTruthy(poOk) &&
		alTruthy(wdOk) &&
		alTruthy(egOk))
}

// Pure regression checks for `'tc-save` token invalidation (LOW 1) and exact `CATCH_REC` offsets (LOW 2).
// local
func xclShimR3SelftestOkP() bool {
	st0 := xclCput(
		xclInitSt(
			31,
			[]any{alCons(28, 11), alCons(9, xclSpv(-256, -256)), alCons(31, xclSpv(-512, -512))},
		),
		-3,
		xclSpv(-256, -256),
	)
	stNo := xclCput(st0, -3, xclSpv(-448, -448))
	cx := alPut(alPut(alPut(map[any]any{}, "arch", "aarch64"), "pol", []any{6, 0, nil}), "av", xclAv("aarch64", 6))
	insTc := vecSet(xclIns(4, 18, nil, nil, nil, 0, "bl"), 10, alSym("tc-save"))
	rOv := xclShimStepCall(st0, insTc, cx)
	rNo := xclShimStepCall(stNo, insTc, cx)
	return ((alTail(rOv) == nil) &&
		(!(alHas(alAt(alHead(rOv), 1), -3))) &&
		(alTail(rNo) == nil) &&
		(alMapGetOr(alAt(alHead(rNo), 1), -3, -1) == xclSpv(-448, -448)) &&
		(xclAddiVEx(xclTcbHiWithOff(8192), 512, 8) == 19) &&
		(xclAddiVEx(xclTcbHiWithOff(65536), 1088, 8) == 19) &&
		(!(xclAddiVEx(xclTcbHiWithOff(4096), 512, 8) == 19)) &&
		(!(xclAddiVEx(xclTcbHiWithOff(8192), 1088, 8) == 19)) &&
		(!(xclAddiVEx(51, 512, 8) == 19)))
}

// Leaf auditor and CT jump-table overflow regression self-test entry used by `alien-ir-verify --self-test`.
func xclSelftest() any {
	emap := xclX64EccMap()
	smap := xclShimOpsMap()
	jtblOk := (alEqual(xcbDigits("1152921504606846975", 0, 0), 1152921504606846975) &&
		(xcbDigits("1152921504606846976", 0, 0) == nil) &&
		(xcbDigits("2305843009213693953", 0, 0) == nil) &&
		alEq(xcbJtblIdxs(alPut(alPut(map[any]any{}, "lmap", alPut(map[any]any{}, 1, 10)), "jtbls", []any{alCons("t", []any{"2305843009213693953"})})), alSym("bad")))
	if (!alTruthy(jtblOk)) {
		return alCons(nil, "xcb-digits 61-bit overflow wraparound regression")
	} else if (!alTruthy(xcbCoordSelftestOkP())) {
		return alCons(nil, "xcb 61-bit checked stack-coordinate regression")
	} else if (!alTruthy(xclShimR3SelftestOkP())) {
		return alCons(nil, "xcl shim R3 tc-save token / CATCH_REC offset regression")
	} else if (!(alTruthy(xclBsearchAndMapsOkP(emap, smap)))) {
		return alCons(nil, "xcl bsearch / single-source map coverage regression")
	} else {
		return xclSelftestLoop(xclUnitCases(), 0, emap, smap)
	}
}

