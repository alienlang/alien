// [Alien pure view (go) | 116 fns, 0 structs | 0 effectful]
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

// Parse unsigned decimal integer in `s[i..e)`.
func xaSbaDu(s any, i any, e any, acc any) any {
	if (i >= e) {
		return acc
	} else {
		return xaSbaDu(s, alWrap((i + 1)), e, alWrap((alWrap((acc * 10)) + alWrap((alAt(s, i) - 48)))))
	}
}

// Parse one AArch64 IR token (signed/unsigned int, `.label`, `:str`, quoted string, or symbol) from `s[i..nx)`.
// local
func xaSbaTok(s any, i any, nx any) any {
	b0 := alAt(s, i)
	if ((b0 >= 48) && (b0 <= 57)) {
		return xaSbaDu(s, i, nx, 0)
	} else if ((b0 == 45) &&
		(alWrap((i + 1)) < nx) &&
		(alAt(s, alWrap((i + 1))) >= 48) &&
		(alAt(s, alWrap((i + 1))) <= 57)) {
		return alWrap((0 - xaSbaDu(s, alWrap((i + 1)), nx, 0)))
	} else if (b0 == 46) {
		return alSub(s, i, nx)
	} else if (b0 == 58) {
		return alSub(s, alWrap((i + 1)), nx)
	} else if (b0 == 34) {
		return alSub(s, alWrap((i + 1)), alWrap((nx - 1)))
	} else {
		return alSym(alSub(s, i, nx))
	}
}

// Split one space-delimited AArch64 instruction in `s[i..e)` into an IR list.
// local
func xaSbaIns(s any, i any, e any, acc any) any {
	if (i >= e) {
		return reverse(acc)
	} else {
		sp := stringFind(s, " ", i)
		nx := func() any { if ((sp < 0) || (sp > e)) { return e }; return sp }()
		return xaSbaIns(s, alWrap((nx + 1)), e, alCons(xaSbaTok(s, i, nx), acc))
	}
}

// Decode semicolon-delimited AArch64 IR and compact NEON shorthands (`a/s/m/u/o/e/n/r2/r3`) onto `acc`.
// local
func xaSbaSlp(s any, i any, n any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		sc := stringFind(s, ";", i)
		e := func() any { if (sc < 0) { return n }; return sc }()
		ins := xaSbaIns(s, i, e, nil)
		op := alHead(ins)
		r := alTail(ins)
		return xaSbaSlp(
			s,
			alWrap((e + 1)),
			n,
			alCons(func() any {
				__xar_case_k := op
				switch __xar_case_k {
				case alSym("r2"):
					return xaR4aR2(alHead(r), alHead(alTail(r)), nth(2, r))
				case alSym("r3"):
					return xaR4aR3(alHead(r), alHead(alTail(r)), nth(2, r), nth(3, r))
				case alSym("a"):
					return alCons(alSym("v-add"), alCons(alSym("s4"), r))
				case alSym("s"):
					return alCons(alSym("v-sub"), alCons(alSym("s4"), r))
				case alSym("m"):
					return alCons(alSym("v-mul"), alCons(alSym("s4"), r))
				case alSym("u"):
					return alCons(alSym("v-ushr"), alCons(alSym("s4"), r))
				case alSym("o"):
					return alCons(alSym("v-orr"), alCons(alSym("b16"), r))
				case alSym("e"):
					return alCons(alSym("v-eor"), alCons(alSym("b16"), r))
				case alSym("n"):
					return alCons(alSym("v-and"), alCons(alSym("b16"), r))
				case alSym("l"):
					return alCons(alSym("lbl"), r)
				case alSym("bc"):
					return []any{alSym("bcond"), alStr(alHead(r)), alHead(alTail(r))}
				case alSym("sx"):
					return alCons(alSym("str-x"), r)
				case alSym("lx"):
					return alCons(alSym("ldr-x"), r)
				case alSym("sw"):
					return alCons(alSym("str-w"), r)
				case alSym("lw"):
					return alCons(alSym("ldr-w"), r)
				case alSym("lb"):
					return alCons(alSym("ldr-b"), r)
				case alSym("ai"):
					return alCons(alSym("add-i"), r)
				case alSym("si"):
					return alCons(alSym("sub-i"), r)
				case alSym("ar"):
					return alCons(alSym("add-r"), r)
				case alSym("sr"):
					return alCons(alSym("sub-r"), r)
				case alSym("al"):
					return alCons(alSym("add-r-lsl"), r)
				case alSym("ci"):
					return alCons(alSym("cmp-i"), r)
				case alSym("cr"):
					return alCons(alSym("cmp-r"), r)
				case alSym("mz"):
					return alCons(alSym("movz"), r)
				case alSym("mr"):
					return alCons(alSym("mov-rr"), r)
				case alSym("ub"):
					return alCons(alSym("ubfm"), r)
				case alSym("sb"):
					return alCons(alSym("sbfm"), r)
				case alSym("ru"):
					return alCons(alSym("raw-u32"), r)
				case alSym("lq"):
					return alCons(alSym("ldr-q"), r)
				case alSym("sq"):
					return alCons(alSym("str-q"), r)
				case alSym("cz"):
					return alCons(alSym("cbz"), r)
				case alSym("nz"):
					return alCons(alSym("cbnz"), r)
				case alSym("lv"):
					return alCons(alSym("lslv"), r)
				case alSym("or"):
					return alCons(alSym("orr-r"), r)
				case alSym("q0"):
					return xaR4aR2(3175088128, alHead(r), alHead(alTail(r)))
				case alSym("q1"):
					return xaR4aR2(789095424, alHead(r), alHead(alTail(r)))
				case alSym("q2"):
					return xaR4aR2(773924864, alHead(r), alHead(alTail(r)))
				case alSym("q3"):
					return xaR4aR2(1308756992, alHead(r), alHead(alTail(r)))
				case alSym("q4"):
					return xaR4aR2(4248829952, alHead(r), alHead(alTail(r)))
				case alSym("q5"):
					return xaR4aR2(1862837248, alHead(r), alHead(alTail(r)))
				case alSym("q6"):
					return xaR4aR2(1847666688, alHead(r), alHead(alTail(r)))
				case alSym("q7"):
					return xaR4aR2(1019282432, alHead(r), alHead(alTail(r)))
				case alSym("q8"):
					return xaR4aR2(1308691456, alHead(r), alHead(alTail(r)))
				case alSym("q9"):
					return xaR4aR2(1308888064, alHead(r), alHead(alTail(r)))
				case alSym("qa"):
					return xaR4aR2(1015088128, alHead(r), alHead(alTail(r)))
				case alSym("qb"):
					return xaR4aR2(252748800, alHead(r), alHead(alTail(r)))
				case alSym("qc"):
					return xaR4aR2(1326490624, alHead(r), alHead(alTail(r)))
				case alSym("qd"):
					return xaR4aR2(3170893824, alHead(r), alHead(alTail(r)))
				case alSym("qe"):
					return xaR4aR2(1309162496, alHead(r), alHead(alTail(r)))
				case alSym("qf"):
					return xaR4aR2(4244635648, alHead(r), alHead(alTail(r)))
				case alSym("p0"):
					return xaR4aR3(1319146496, alHead(r), alHead(alTail(r)), nth(2, r))
				case alSym("p1"):
					return xaR4aR3(1314954240, alHead(r), alHead(alTail(r)), nth(2, r))
				case alSym("p2"):
					return xaR4aR3(1847591936, alHead(r), alHead(alTail(r)), nth(2, r))
				case alSym("p3"):
					return xaR4aR3(1847620608, alHead(r), alHead(alTail(r)), nth(2, r))
				case alSym("p4"):
					return xaR4aR3(1317021696, alHead(r), alHead(alTail(r)), nth(2, r))
				case alSym("p5"):
					return xaR4aR3(1317038080, alHead(r), alHead(alTail(r)), nth(2, r))
				case alSym("p6"):
					return xaR4aR3(1319115776, alHead(r), alHead(alTail(r)), nth(2, r))
				case alSym("p7"):
					return xaR4aR3(1319148544, alHead(r), alHead(alTail(r)), nth(2, r))
				default:
					return ins
				}
			}(), acc),
		)
	}
}

// Emit semicolon-delimited AArch64 instruction string `s` onto `acc`.
func xaSbaS(s any, acc any) any {
	if alEqual(s, "") {
		return acc
	} else {
		return xaSbaSlp(s, 0, alLen(s), acc)
	}
}

// Emit exact 2-byte (bpp==2), 3-byte (bpp==3), or 4-byte (bpp==4) store of w12 to [x1], advance by x5 (bpp).
// local
func xaR5aPngStPx(l23 any, lnext any, lloop any, acc any) any {
	__th_1 := acc
	__th_2 := xaSbaS("ci 5 4", __th_1)
	__th_3 := alCons([]any{alSym("bcond"), "ne", l23}, __th_2)
	__th_4 := xaSbaS("sw 12 1 0", __th_3)
	__th_5 := alCons([]any{alSym("b"), lnext}, __th_4)
	__th_6 := alCons([]any{alSym("lbl"), l23}, __th_5)
	__th_7 := xaSbaS("str-h 12 1 0;ci 5 2", __th_6)
	__th_8 := alCons([]any{alSym("bcond"), "eq", lnext}, __th_7)
	__th_9 := xaSbaS("ub 13 12 16 23;str-b 13 1 2", __th_8)
	__th_10 := alCons([]any{alSym("lbl"), lnext}, __th_9)
	__th_11 := xaSbaS("ar 1 1 5;ar 2 2 5;ar 3 3 5;ar 6 6 5;ai 7 6 4;cr 7 4", __th_10)
	return alCons([]any{alSym("bcond"), "ls", lloop}, __th_11)
}

// Emit PNG bpp=1 tight register loops for Sub/FirstPaeth (1/6), Avg (3), FirstRowAvg (5, never loads pp), Paeth (4).
// local
func xaR5aPngBpp1Onto(acc any) any {
	__th_1 := acc
	return xaSbaS(
		"l .Lq0m;cz 4 .Lqc;ci 0 1;bc eq .LqC;ci 0 6;bc eq .LqC;ci 0 3;bc eq .Lq0n;ci 0 5;bc eq .Lq0o;ci 0 4;bc ne .Lqc;mz 6 0 0;mz 7 0 0;mr 8 4;l .Lq0p;lb 9 3 0;sr 10 9 7;sr 11 6 7;ar 12 10 11;ci 10 0;bc ge .Lq0q;sr 10 31 10;l .Lq0q;ci 11 0;bc ge .Lq0r;sr 11 31 11;l .Lq0r;ci 12 0;bc ge .Lq0s;sr 12 31 12;l .Lq0s;mr 13 6;cr 11 10;bc ge .Lq0t;mr 10 11;mr 13 9;l .Lq0t;cr 12 10;bc ge .Lq0u;mr 13 7;l .Lq0u;lb 14 2 0;ar 13 13 14;ub 6 13 0 7;str-b 6 1 0;mr 7 9;ai 1 1 1;ai 2 2 1;ai 3 3 1;si 8 8 1;nz 8 .Lq0p;mr 0 4;b .Lq4;l .LqC;mz 6 0 0;mr 7 4;l .Lq0v;lb 8 2 0;ar 6 6 8;ub 6 6 0 7;str-b 6 1 0;ai 1 1 1;ai 2 2 1;si 7 7 1;nz 7 .Lq0v;mr 0 4;b .Lq4;l .Lq0n;mz 6 0 0;mr 7 4;l .Lq0w;lb 8 2 0;lb 9 3 0;ar 6 6 9;ub 6 6 1 63;ar 6 6 8;ub 6 6 0 7;str-b 6 1 0;ai 1 1 1;ai 2 2 1;ai 3 3 1;si 7 7 1;nz 7 .Lq0w;mr 0 4;b .Lq4;l .Lq0o;mz 6 0 0;mr 7 4;l .Lq0x;lb 8 2 0;ub 6 6 1 63;ar 6 6 8;ub 6 6 0 7;str-b 6 1 0;ai 1 1 1;ai 2 2 1;si 7 7 1;nz 7 .Lq0x;mr 0 4;b .Lq4",
		__th_1,
	)
}

// Emit AArch64 `flt 7` (pal8 RGB24 single/multi-row, nrows=x15), `flt 8` (pal8 RGBA32), `flt 12` (i32->u8 + bpp=3 2-lit pack).
// Entry: x1=dp, x2=rp, x3=pp, x4=rb, x5=bpp, x15=nrows (for flt 7). Uses only caller-saved x0..x17 + v0..v1!
// local
func xaR5aPngExtOnto(acc any) any {
	__th_1 := acc
	return xaSbaS(
		"l .Lq0y;mz 10 0 0;l .Lq0z;cz 15 .Lq0A;lb 6 2 0;nz 6 .LqE;ai 2 2 1;l .Lq0A;mr 9 4;l .Lq0B;ci 9 5;bc lo .LqF;lb 11 2 0;ldr-rw 12 3 11 1;or 10 10 12;sw 12 1 0;lb 11 2 1;ldr-rw 12 3 11 1;or 10 10 12;ai 6 1 3;sw 12 6 0;lb 11 2 2;ldr-rw 12 3 11 1;or 10 10 12;ai 6 1 6;sw 12 6 0;lb 11 2 3;ldr-rw 12 3 11 1;or 10 10 12;ai 6 1 9;sw 12 6 0;ai 2 2 4;ai 1 1 12;si 9 9 4;b .Lq0B;l .LqF;cz 9 .Lq0C;lb 11 2 0;ldr-rw 12 3 11 1;or 10 10 12;str-h 12 1 0;ub 13 12 16 23;str-b 13 1 2;ai 2 2 1;ai 1 1 3;si 9 9 1;b .LqF;l .Lq0C;ci 15 1;bc le .Lq0D;si 15 15 1;b .Lq0z;l .Lq0D;sb 10 10 0 31;ci 10 0;bc lt .LqE;mr 0 4;b .Lqk;l .LqE;mz 0 1 0;sr 0 31 0;b .Lqk;l .Lq0E;mr 9 4;l .Lq0F;ci 9 4;bc lo .LqG;lb 11 2 0;ldr-rw 12 3 11 1;sw 12 1 0;lb 11 2 1;ldr-rw 12 3 11 1;sw 12 1 4;lb 11 2 2;ldr-rw 12 3 11 1;sw 12 1 8;lb 11 2 3;ldr-rw 12 3 11 1;sw 12 1 12;ai 2 2 4;ai 1 1 16;si 9 9 4;b .Lq0F;l .LqG;cz 9 .Lq0G;lb 11 2 0;ldr-rw 12 3 11 1;sw 12 1 0;ai 2 2 1;ai 1 1 4;si 9 9 1;b .LqG;l .Lq0G;mr 0 4;b .Lqk;l .Lq0H;ci 5 0;bc eq .Lq0I;ci 5 3;bc ne .Lq0J;l .Lq0I;mr 7 1;mr 9 4;l .Lq0K;ci 9 4;bc lo .LqH;q7 0 2;qa 0 1;si 9 9 4;b .Lq0K;l .LqH;cz 9 .Lq0L;lw 11 2 0;sw 11 1 0;ai 2 2 4;ai 1 1 4;si 9 9 1;b .LqH;l .Lq0L;ci 5 3;bc ne .LqI;mz 9 2047 0;mz 14 256 1;mz 15 512 1;l .Lq0M;ldr-rw 11 7 9 1;sr 12 11 14;cr 12 14;bc hs .Lql;ub 12 11 0 3;ci 12 10;bc hi .Lql;lsrv 13 9 12;ldr-rw 13 7 13 1;sr 16 13 14;cr 16 14;bc hs .Lql;ub 16 13 0 3;ar 12 12 16;ci 12 11;bc hi .Lql;ub 11 11 8 15;orr-r-lsl 12 12 11 8;ub 13 13 8 15;orr-r-lsl 12 12 13 16;or 12 12 15;str-rw 12 7 9 1;l .Lql;si 9 9 1;ci 9 0;bc ge .Lq0M;l .LqI;mr 0 4;b .Lqk;l .Lq0J;mr 9 4;l .Lq0N;cz 9 .LqI;lw 11 2 0;ub 12 11 0 7;ub 13 11 8 15;ub 14 11 16 23;ub 15 11 24 31;ci 5 2;bc ne .Lq0O;ar 12 12 13;ub 12 12 0 7;ar 14 14 13;ub 14 14 0 7;l .Lq0O;orr-r-lsl 14 14 13 8;orr-r-lsl 14 14 12 16;orr-r-lsl 14 14 15 24;sw 14 1 0;ai 2 2 4;ai 1 1 4;si 9 9 1;b .Lq0N",
		__th_1,
	)
}

// Emit one unrolled branchless 1-lit/2-lit 11-bit lookup step for AArch64 flt 13 (x9=bb, x10=bc, x3=lt, x7=out).
// Uses x11=entry, x12/x13 scratch, x17=0x01000000, x16=0x02000000 (hoisted once per call!).
// local
func xaR5aInfLitStep(mlbl any, acc any) any {
	__th_1 := acc
	__th_2 := xaSbaS("ub 11 9 0 10;ldr-rw 11 3 11 1;sr 12 11 17;cr 12 16", __th_1)
	__th_3 := alCons([]any{alSym("bcond"), "hs", mlbl}, __th_2)
	return xaSbaS(
		"ub 12 11 0 3;lsrv 9 9 12;sr 10 10 12;ub 12 11 8 23;str-h 12 7 0;ub 12 11 24 31;ar 7 7 12",
		__th_3,
	)
}

// Emit AArch64 `flt 13` (R5 DEFLATE fast inflate): zero stack frame (uses x0..x17 + v0), branchless 64b refill,
// 3x unrolled 1/2-lit 11-bit lt, 2-level sec, 10-bit dt, 16B NEON match copy + dup.16b/8h/4s dist=1/2/3/4 RLE!
// Entry: x1=dp, x2=rp(s_base), x3=pp(lt 16384B), x4=ocap. State at [x1+x4]: bp, olen, lb, ol.
// local
func xaR5aInflateOnto(acc any) any {
	__th_1 := acc
	__th_2 := xaSbaS(
		"l .Lq5q;ar 4 1 4;lx 11 4 0;lx 7 4 8;lx 6 4 16;lx 8 4 24;ar 7 1 7;ar 8 1 8;ub 6 6 3 63;ar 6 2 6;ub 5 11 3 63;ar 5 2 5;mz 9 0 0;mz 10 0 0;ub 12 11 0 2;cz 12 .Lq0P;lb 9 5 0;lsrv 9 9 12;mz 10 8 0;sr 10 10 12;ai 5 5 1;l .Lq0P;mz 17 256 1;mz 16 512 1;l .Lq5;cr 5 6;bc hi .Lq0;cr 7 8;bc hi .Lq0;lx 12 5 0;lv 12 12 10;or 9 9 12;mz 12 63 0;sr 12 12 10;ub 12 12 3 63;ar 5 5 12;mz 12 56 0;or 10 10 12",
		__th_1,
	)
	__th_3 := xaR5aInfLitStep(".Lq0Q", __th_2)
	__th_4 := xaR5aInfLitStep(".LqK", __th_3)
	__th_5 := xaR5aInfLitStep(".LqK", __th_4)
	return xaSbaS(
		"b .Lq5;l .LqK;mz 12 2048 1;cr 11 12;bc lo .Lq0;ci 10 44;bc hs .LqL;cr 5 6;bc hi .Lq0;lx 12 5 0;lv 12 12 10;or 9 9 12;mz 12 63 0;sr 12 12 10;ub 12 12 3 63;ar 5 5 12;mz 12 56 0;or 10 10 12;b .LqL;l .Lq0Q;mz 12 2048 1;cr 11 12;bc lo .Lq0;l .LqL;mz 12 8192 1;cr 11 12;bc lo .LqM;ub 12 11 0 3;ci 12 1;bc lo .Lq0;ci 12 4;bc hi .Lq0;ub 13 11 4 15;mz 14 1 0;lv 14 14 12;si 14 14 1;ub 15 9 11 63;and-r 15 15 14;ar 13 13 15;ci 13 3072;bc hs .Lq0;ldr-rw 11 3 13 1;mz 12 2048 1;cr 11 12;bc hs .LqM;sr 12 11 17;cr 12 17;bc hs .Lq0;ub 12 11 0 3;ci 12 12;bc lo .Lq0;ub 13 11 8 15;str-b 13 7 0;ai 7 7 1;lsrv 9 9 12;sr 10 10 12;b .Lq5;l .LqM;mz 12 4096 1;cr 11 12;bc hs .Lq0;ub 12 11 0 3;cz 12 .Lq0;ub 13 11 22 24;lsrv 14 9 12;ar 15 12 13;mz 0 1 0;lv 0 0 13;si 0 0 1;and-r 14 14 0;ub 11 11 13 21;ar 11 11 14;si 12 11 1;ci 12 257;bc hi .Lq0;lsrv 14 9 15;ub 12 14 0 9;add-i12 13 3 3;ldr-rw 12 13 12 1;si 13 12 1;mz 0 4096 1;si 0 0 1;cr 13 0;bc hs .Lq0;ub 13 12 0 3;cz 13 .Lq0;lsrv 14 14 13;ub 0 12 24 27;ar 15 15 13;ar 15 15 0;cr 15 10;bc hi .Lq0;mz 13 1 0;lv 13 13 0;si 13 13 1;and-r 14 14 13;ub 12 12 9 23;ar 12 12 14;cz 12 .Lq0;sr 13 7 1;cr 12 13;bc hi .Lq0;lsrv 9 9 15;sr 10 10 15;mr 14 7;ar 7 7 11;sr 13 14 12;ci 12 16;bc lo .Lq0R;q7 0 13;qa 0 14;ci 11 16;bc le .Lq5;l .Lq0S;si 11 11 16;q7 0 13;qa 0 14;ci 11 16;bc gt .Lq0S;b .Lq5;l .Lq0R;ci 12 1;bc ne .Lq0T;lb 15 13 0;q8 0 15;b .LqN;l .Lq0T;ci 12 2;bc ne .Lq0U;ldr-h 15 13 0;q3 0 15;b .LqN;l .Lq0U;ci 12 4;bc ne .Lq0V;lw 15 13 0;q9 0 15;l .LqN;qa 0 14;ci 11 16;bc le .Lq5;l .Lq0W;si 11 11 16;qa 0 14;ci 11 16;bc gt .Lq0W;b .Lq5;l .Lq0V;ci 12 3;bc ne .Lq0X;lw 15 13 0;ub 15 15 0 23;orr-r-lsl 15 15 15 24;l .Lq0Y;sx 15 14 0;ai 14 14 6;si 11 11 6;ci 11 0;bc gt .Lq0Y;b .Lq5;l .Lq0X;ci 12 8;bc lo .LqP;l .Lq0Z;lx 15 13 0;sx 15 14 0;ai 13 13 8;ai 14 14 8;si 11 11 8;ci 11 0;bc gt .Lq0Z;b .Lq5;l .LqP;lb 15 13 0;str-b 15 14 0;ai 13 13 1;ai 14 14 1;si 11 11 1;ci 11 0;bc gt .LqP;b .Lq5;l .Lq0;sr 5 5 2;ub 5 5 61 60;sr 5 5 10;sx 5 4 0;sr 7 7 1;sx 7 4 8;mz 0 1 0;b .Lq10",
		__th_5,
	)
}

// Broadcast 32-bit signed constant `c` into NEON `vd.4s` using x14 (`movz`/`movk` + `dup.4s`).
// local
func xaR5aDupS4Full(vd any, c any, acc any) any {
	u := (c & 4294967295)
	lo := (u & 65535)
	hi := alShr(u, 16)
	a0 := func() any { if (hi == 0) { return alCons([]any{alSym("movz"), 14, lo, 0}, acc) }; return alCons([]any{alSym("movk"), 14, hi, 1}, alCons([]any{alSym("movz"), 14, lo, 0}, acc)) }()
	return alCons(xaR4aR2(1308888064, vd, 14), a0)
}

// Hoist exact 16-bit JPEG BT.601 constants into v20..v23 (.8h): 13172 (R), -7471 (B), -22554 (G cb), 18734 (G cr).
// local
func xaR5aHoistJpegYcc(acc any) any {
	return xaSbaS(
		"mz 14 13172 0;q3 20 14;movn 14 7470 0;q3 21 14;movn 14 22553 0;q3 22 14;mz 14 18734 0;q3 23 14",
		acc,
	)
}

// Fancy 4:2:0 chroma upsample (8+2 bytes at [r0] & [r1] -> 16 u16/s16 pixels in v_lo.8h & v_hi.8h; optional -128 if sub128).
// When sub128 is true (JPEG), uses hoisted v26.8b=3, v25.8h=3, v27.8h=-2040/-2041, v24.8h=-1/+1 and post-indexes r0,r1 by +8.
// local
func xaR5aFancyCh(r0 any, r1 any, vLo any, vHi any, sub128 any, acc any) any {
	if alTruthy(sub128) {
		__th_1 := acc
		__th_2 := alCons(xaR4aR2(4232060928, 0, r0), __th_1)
		__th_3 := alCons(xaR4aR2(4232060928, 1, r1), __th_2)
		__th_4 := xaSbaS("r3 773898240 30 0 26;r3 773853184 30 30 1", __th_3)
		__th_5 := alCons(xaR4aR2(4232086528, 0, r0), __th_4)
		__th_6 := alCons(xaR4aR2(4232086528, 1, r1), __th_5)
		__th_7 := xaSbaS(
			"r3 773898240 28 0 26;r3 773853184 28 28 1;v-ext 29 28 30 2;ru 1847486429;v-mov 31 27;r3 1314952192 31 29 25;v-add h8 28 31 28;r2 1327236096 28 28;v-add h8 30 31 30;v-add h8 30 30 24;r2 1327236096 30 30",
			__th_6,
		)
		__th_8 := alCons(xaR4aR3(1312831488, vLo, 28, 30), __th_7)
		return alCons(xaR4aR3(1312847872, vHi, 28, 30), __th_8)
	} else {
		__th_1 := acc
		__th_2 := alCons([]any{alSym("ldr-d"), 0, r0, 0}, __th_1)
		__th_3 := alCons([]any{alSym("ldr-d"), 1, r1, 0}, __th_2)
		__th_4 := xaSbaS("q1 0 0;q1 1 1;v-add h8 28 0 0;v-add h8 28 28 0;v-add h8 28 28 1", __th_3)
		__th_5 := alCons([]any{alSym("add-i"), 14, r0, 2}, __th_4)
		__th_6 := alCons([]any{alSym("add-i"), 15, r1, 2}, __th_5)
		__th_7 := xaSbaS(
			"ldr-d 0 14 0;ldr-d 1 15 0;q1 0 0;q1 1 1;v-add h8 30 0 0;v-add h8 30 30 0;v-add h8 30 30 1;v-ext 29 28 30 2;ru 1847486429;v-add h8 31 29 29;v-add h8 31 31 29;v-add h8 31 31 27;v-add h8 28 31 28;r2 1864107008 28 28;v-add h8 30 31 30;r2 1864107008 30 30",
			__th_6,
		)
		__th_8 := alCons(xaR4aR3(1312831488, vLo, 28, 30), __th_7)
		return alCons(xaR4aR3(1312847872, vHi, 28, 30), __th_8)
	}
}

// Convert 8 pixels (vy.8h, vcb.8h signed, vcr.8h signed) -> R/G/B in v28/v29/v30 (.8h), bit-exact across all 256^3 triples!
// Uses 8-wide sqrdmulh.8h for R/B and smull/smlal+rshrn #16 for G; hoisted .8h: v20=13172, v21=-7471, v22=-22554, v23=18734.
// local
func xaR5aJpegYcc8(vy any, vcb any, vcr any, acc any) any {
	__th_1 := acc
	__th_2 := alCons(xaR4aR3(1851831296, 28, vcr, 20), __th_1)
	__th_3 := alCons([]any{alSym("v-add"), alSym("h8"), 28, 28, vcr}, __th_2)
	__th_4 := alCons([]any{alSym("v-add"), alSym("h8"), 28, 28, vy}, __th_3)
	__th_5 := alCons(xaR4aR3(1851831296, 30, vcb, 21), __th_4)
	__th_6 := alCons([]any{alSym("v-add"), alSym("h8"), 30, 30, vcb}, __th_5)
	__th_7 := alCons([]any{alSym("v-add"), alSym("h8"), 30, 30, vcb}, __th_6)
	__th_8 := alCons([]any{alSym("v-add"), alSym("h8"), 30, 30, vy}, __th_7)
	__th_9 := alCons(xaR4aR3(241221632, 2, vcb, 22), __th_8)
	__th_10 := alCons(xaR4aR3(241205248, 2, vcr, 23), __th_9)
	__th_11 := xaSbaS("r2 252742656 29 2", __th_10)
	__th_12 := alCons(xaR4aR3(1314963456, 2, vcb, 22), __th_11)
	__th_13 := alCons(xaR4aR3(1314947072, 2, vcr, 23), __th_12)
	__th_14 := xaSbaS("r2 1326484480 29 2", __th_13)
	__th_15 := alCons([]any{alSym("v-sub"), alSym("h8"), 29, 29, vcr}, __th_14)
	return alCons([]any{alSym("v-add"), alSym("h8"), 29, 29, vy}, __th_15)
}

// Convert 8 pixels (vy.8h, vu.8h, vv.8h unsigned) -> R/G/B in v28/v29/v30 (8h) using exact 32b VP8 ITU-R BT.601!
// Hoisted constants: v20=19077, v21=26149, v22=6419, v23=13320, v24=33050, v25=-14234, v26=8708, v19=255(16b).
// local
func xaR5aVp8Yuv8(vy any, vu any, vv any, acc any) any {
	half := func(a any, isHi any) any {
		uop := func() any { if alTruthy(isHi) { return 1863361536 }; return 789619712 }()
		nop := func() any { if alTruthy(isHi) { return 1314998272 }; return 241256448 }()
		__th_1 := a
		__th_2 := alCons(xaR4aR2(uop, 2, vy), __th_1)
		__th_3 := xaSbaS("p7 2 2 20;r2 1329071104 2 2", __th_2)
		__th_4 := alCons(xaR4aR2(uop, 3, vu), __th_3)
		__th_5 := alCons(xaR4aR2(uop, 31, vv), __th_4)
		__th_6 := xaSbaS("p7 16 31 21;r2 1329071104 16 16;a 16 16 2;a 16 16 25;r2 1329202176 16 16", __th_5)
		__th_7 := alCons(xaR4aR2(nop, 28, 16), __th_6)
		__th_8 := xaSbaS(
			"p7 16 3 22;r2 1329071104 16 16;p7 17 31 23;r2 1329071104 17 17;s 16 2 16;s 16 16 17;a 16 16 26;r2 1329202176 16 16",
			__th_7,
		)
		__th_9 := alCons(xaR4aR2(nop, 29, 16), __th_8)
		__th_10 := xaSbaS("p7 16 3 24;r2 1329071104 16 16;a 16 16 2;a 16 16 18;r2 1329202176 16 16", __th_9)
		return alCons(xaR4aR2(nop, 30, 16), __th_10)
	}
	return half(half(acc, nil), true)
}

// Convert 8 pixels (vy/vu/vv in 8h) -> R/G/B u8 directly into v16/v17/v18 (lo8 if !is-hi, hi8 if is-hi) via 8-wide 16-bit sqdmulh.8h!
// Bit-exact across all 256^3 (Y,U,V) triples. Hoisted 8h: v20=19077, v21=26149, v22=6419, v23=13320, v24=282, v25=-14234, v26=8708, v2=-17685.
// local
func xaR5aVp8Yuv8H8(vy any, vu any, vv any, isHi any, acc any) any {
	qop := func() any { if alTruthy(isHi) { return 1847666688 }; return 773924864 }()
	__th_1 := acc
	__th_2 := alCons(xaR4aR2(1326928896, 28, vy), __th_1)
	__th_3 := alCons(xaR4aR2(1326928896, 29, vu), __th_2)
	__th_4 := alCons(xaR4aR2(1326928896, 30, vv), __th_3)
	__th_5 := xaSbaS(
		"r3 1314960384 28 28 20;r3 1314960384 31 30 21;v-add h8 3 28 25;v-add h8 31 3 31;r2 1327105024 31 31",
		__th_4,
	)
	__th_6 := alCons(xaR4aR2(qop, 16, 31), __th_5)
	__th_7 := xaSbaS(
		"r3 1314960384 31 29 22;r3 1314960384 3 30 23;v-sub h8 31 28 31;v-sub h8 31 31 3;v-add h8 31 31 26;r2 1327105024 31 31",
		__th_6,
	)
	__th_8 := alCons(xaR4aR2(qop, 17, 31), __th_7)
	__th_9 := xaSbaS(
		"r3 1314960384 31 29 24;v-add h8 3 28 2;v-add h8 31 3 31;r3 1314917376 31 31 29;r2 1327105024 31 31",
		__th_8,
	)
	return alCons(xaR4aR2(qop, 18, 31), __th_9)
}

// Emit AArch64 NEON `flt 10` color kernels: bpp=11/12 (JPEG 4:2:0 RGB24 st3.16b) & bpp=14/15 (VP8 fancy RGBA32 st4.16b)!
// bpp=12/14 accept a 32B pointer descriptor pp={u0p, u1p, v0p, v1p} for direct zero-copy planar I420 conversion!
// Entry: x1=dp, x2=yp, x3=c0p/pp, x4=rb, x5=bpp, x15=fbm>>12. Uses only x0..x17, v0..v7, v16..v31!
// local
func xaR5aColorOnto(acc any) any {
	__th_1 := acc
	__th_2 := xaSbaS(
		"l .Lq11;ci 4 20;bc lo .Lq2;si 6 4 4;ub 6 6 4 63;ub 6 6 60 59;cz 6 .Lq2;ub 7 15 0 3;ub 8 15 4 27;ci 5 11;bc eq .Lq12;ci 5 12;bc eq .Lq13;ci 5 15;bc eq .Lq14;ci 5 14;bc eq .Lq15;b .Lq2;l .Lq13;lx 9 3 8;lx 10 3 16;lx 11 3 24;lx 3 3 0;b .Lq16;l .Lq12;mr 9 3;ci 7 1;bc ne .Lq17;ar 9 3 8;b .LqQ;l .Lq17;ci 7 2;bc ne .LqQ;sr 9 3 8;l .LqQ;al 10 3 8 3;al 11 9 8 3;l .Lq16;ai 1 1 6;ai 2 2 2;mr 12 6",
		__th_1,
	)
	__th_3 := xaR5aHoistJpegYcc(__th_2)
	__th_4 := xaSbaS(
		"mz 14 3 0;q8 26 14;q3 25 14;movn 14 2039 0;movn 13 0 0;ci 7 3;bc ne .Lq18;movn 14 2040 0;mz 13 1 0;l .Lq18;q3 27 14;q3 24 13;l .Lq19",
		__th_3,
	)
	__th_5 := xaR5aFancyCh(3, 9, 4, 5, true, __th_4)
	__th_6 := xaR5aFancyCh(10, 11, 6, 7, true, __th_5)
	__th_7 := xaSbaS("q7 0 2;q5 1 0;q1 0 0", __th_6)
	__th_8 := xaR5aJpegYcc8(0, 4, 6, __th_7)
	__th_9 := xaSbaS("q2 16 28;q2 17 29;q2 18 30", __th_8)
	__th_10 := xaR5aJpegYcc8(1, 5, 7, __th_9)
	__th_11 := xaSbaS(
		"q6 16 28;q6 17 29;q6 18 30;ru 1285505072;si 12 12 16;nz 12 .Lq19;mr 0 6;b .Lq9;l .Lq15;lx 9 3 8;lx 10 3 16;lx 11 3 24;lx 3 3 0;b .Lq1a;l .Lq14;mr 9 3;ci 7 1;bc ne .Lq1b;ar 9 3 8;b .LqR;l .Lq1b;ci 7 2;bc ne .LqR;sr 9 3 8;l .LqR;al 14 8 8 2;ar 14 14 14;ar 10 3 14;ar 11 9 14;l .Lq1a;ai 1 1 8;ai 2 2 2;mr 12 6;mz 14 19077 0;v-dup-gpr h8 20 14;mz 14 26149 0;v-dup-gpr h8 21 14;mz 14 6419 0;v-dup-gpr h8 22 14;mz 14 13320 0;v-dup-gpr h8 23 14;mz 14 282 0;v-dup-gpr h8 24 14;mz 14 51302 0;v-dup-gpr h8 25 14;mz 14 8708 0;v-dup-gpr h8 26 14;mz 14 47851 0;v-dup-gpr h8 2 14;mz 14 8 0;v-dup-gpr h8 27 14;ru 1325918195;l .Lq1c;ci 7 3;bc eq .Lq1d",
		__th_10,
	)
	__th_12 := xaR5aFancyCh(3, 9, 4, 5, nil, __th_11)
	__th_13 := xaR5aFancyCh(10, 11, 6, 7, nil, __th_12)
	__th_14 := xaSbaS(
		"b .Lq1e;l .Lq1d;ai 14 3 1;ldr-d 4 14 0;ai 15 10 1;ldr-d 6 15 0;ru 1308899460;ru 1309030598;q5 5 4;q1 4 4;q5 7 6;q1 6 6;l .Lq1e;q7 0 2;q5 1 0;q1 0 0",
		__th_13,
	)
	__th_15 := xaR5aVp8Yuv8H8(0, 4, 6, nil, __th_14)
	__th_16 := xaR5aVp8Yuv8H8(1, 5, 7, true, __th_15)
	return xaSbaS(
		"ru 1285488688;ai 3 3 8;ai 9 9 8;ai 10 10 8;ai 11 11 8;si 12 12 16;nz 12 .Lq1c;mr 0 6;b .Lq9",
		__th_16,
	)
}

// Emit inline AArch64 MSB-aligned SWAR big-endian 32-bit JPEG refill into (x24=bb_msb, x25=bc) from x22=src (x23=safe_end).
// Uses hoisted SWAR 0xFF constants x12=0x01010101, x13=0x80808080 and calls shared `.Lqm`. Clobbers x0, x1, x2, x6 (and x30 on slow path).
// local
func xaR5aJdecRefillEx(pfx any, sendOff any, acc any) any {
	lok := alCat(pfx, "_ok")
	lsl := alCat(pfx, "_sl")
	a0 := func() any {
		__th_1 := acc
		__th_2 := xaSbaS("ci 25 29", __th_1)
		__th_3 := alCons([]any{alSym("bcond"), "hs", lok}, __th_2)
		__th_4 := xaSbaS("cr 22 23", __th_3)
		__th_5 := alCons([]any{alSym("bcond"), "hi", lsl}, __th_4)
		__th_6 := xaSbaS("lw 0 22 0;ru 1522534400;mvn-r 6 0;sr 6 6 12;and-r 6 6 0;and-r 6 6 13", __th_5)
		__th_7 := alCons([]any{alSym("cbnz"), 6, lsl}, __th_6)
		__th_8 := xaSbaS("mz 1 32 0;sr 1 1 25;lv 0 0 1;or 24 24 0;ai 25 25 32;ai 22 22 4", __th_7)
		__th_9 := alCons([]any{alSym("b"), lok}, __th_8)
		return alCons([]any{alSym("lbl"), lsl}, __th_9)
	}()
	a1 := func() any { if (sendOff >= 0) { return alCons([]any{alSym("ldr-x"), 2, 31, sendOff}, a0) }; return xaSbaS("mr 2 21", a0) }()
	__th_1 := a1
	__th_2 := xaSbaS("bl .Lqm", __th_1)
	return alCons([]any{alSym("lbl"), lok}, __th_2)
}

// Emit inline 48-bit (6-byte) 64-bit-SWAR JPEG refill for `.Lq1f` (`x23 = send - 8`, `x12 = 0x0101..01`, `x13 = 0x8080..80`).
// Callers trigger at `bc <= 12` so `bc_new <= 60` (lossless 61-bit fixnum; 6B loaded via 8B `ldr x0`, strictly within `x22 <= send - 8`).
// local
func xaR5aJdecRefill48Body(lsl any, lok any, acc any) any {
	__th_1 := acc
	__th_2 := xaSbaS("cr 22 23", __th_1)
	__th_3 := alCons([]any{alSym("bcond"), "hi", lsl}, __th_2)
	__th_4 := xaSbaS(
		"lx 0 22 0;ru 3670019072;ub 0 0 16 63;mvn-r 6 0;sr 6 6 12;and-r 6 6 0;and-r 6 6 13",
		__th_3,
	)
	__th_5 := alCons([]any{alSym("cbnz"), 6, lsl}, __th_4)
	__th_6 := xaSbaS("mz 1 16 0;sr 1 1 25;lv 0 0 1;or 24 24 0;ai 25 25 48;ai 22 22 6", __th_5)
	__th_7 := alCons([]any{alSym("b"), lok}, __th_6)
	__th_8 := alCons([]any{alSym("lbl"), lsl}, __th_7)
	return xaSbaS("lx 2 31 536;bl .Lqm", __th_8)
}

// Emit inline 48-bit SWAR JPEG refill for `.Lq1f` (send_ptr at [sp+536], triggers when `bc <= 12` so `bc_new <= 60`).
// local
func xaR5aJdecRefill(pfx any, acc any) any {
	lok := alCat(pfx, "_ok")
	lsl := alCat(pfx, "_sl")
	__th_1 := acc
	__th_2 := xaSbaS("ci 25 12", __th_1)
	__th_3 := alCons([]any{alSym("bcond"), "hi", lok}, __th_2)
	__th_4 := xaR5aJdecRefill48Body(lsl, lok, __th_3)
	return alCons([]any{alSym("lbl"), lok}, __th_4)
}

// Emit inline 1..16-bit canonical JPEG Huffman slow decode from MSB-aligned x24 (tbl-off=0 for DC, 512 for AC).
// Refills when `bc < 16` (48-bit SWAR if `bc <= 12`, byte-wise `.Lqm` otherwise, preserving `bc <= 60`) and computes `slow_ptr` from `x21` + `[sp+624]`.
// local
func xaR5aJdecSlow(tblOff any, pfx any, lgot any, acc any) any {
	llp := alCat(pfx, "_lp")
	lnx := alCat(pfx, "_nx")
	lok := alCat(pfx, "_rok")
	lsl := alCat(pfx, "_rsl")
	lcy := alCat(pfx, "_cy")
	__th_1 := acc
	__th_2 := xaSbaS("ci 25 16", __th_1)
	__th_3 := alCons([]any{alSym("bcond"), "hs", lok}, __th_2)
	__th_4 := xaSbaS("ci 25 12", __th_3)
	__th_5 := alCons([]any{alSym("bcond"), "hi", lsl}, __th_4)
	__th_6 := xaR5aJdecRefill48Body(lsl, lok, __th_5)
	__th_7 := alCons([]any{alSym("lbl"), lok}, __th_6)
	__th_8 := xaSbaS("add-i12 11 21 4;lx 2 31 624", __th_7)
	__th_9 := alCons([]any{alSym("cbz"), 2, lcy}, __th_8)
	__th_10 := xaSbaS("ai 11 11 1024", __th_9)
	__th_11 := alCons([]any{alSym("lbl"), lcy}, __th_10)
	__th_12 := alCons([]any{alSym("add-i"), 11, 11, (512 + tblOff)}, __th_11)
	__th_13 := xaSbaS("mz 6 1 0", __th_12)
	__th_14 := alCons([]any{alSym("lbl"), llp}, __th_13)
	__th_15 := xaSbaS(
		"ci 6 16;bc hi .Lq1;cr 6 25;bc hi .Lq1;si 2 6 1;al 2 11 2 2;lw 9 2 0;sb 9 9 0 31;neg-r 1 6;lsrv 0 24 1;cr 0 9",
		__th_14,
	)
	__th_16 := alCons([]any{alSym("bcond"), "ge", lnx}, __th_15)
	__th_17 := xaSbaS(
		"lv 24 24 6;sr 25 25 6;lw 9 2 64;sb 9 9 0 31;ar 0 0 9;ci 0 0;bc lt .Lq1;ci 0 255;bc hi .Lq1;ar 0 11 0;lb 0 0 128",
		__th_16,
	)
	__th_18 := alCons([]any{alSym("b"), lgot}, __th_17)
	__th_19 := alCons([]any{alSym("lbl"), lnx}, __th_18)
	__th_20 := xaSbaS("ai 6 6 1", __th_19)
	return alCons([]any{alSym("b"), llp}, __th_20)
}

// Emit compact `bs == 1` (1/8 thumbnail) AC skip loop (`x16 = k - 64`) so full/1/2/1/4 AC hot path never checks `x14 == 1`.
// local
func xaR5aJdecAcSkip1(acc any) any {
	__th_1 := acc
	__th_2 := xaSbaS("l .Lq6k", __th_1)
	__th_3 := xaR5aJdecRefill(".Lq6l", __th_2)
	__th_4 := xaSbaS(
		"ci 25 10;bc lo .Lq6m;ub 0 24 54 63;ldr-rw 0 10 0 1;ub 1 0 0 4;subs-r 25 25 1;bc lo .Lq1;lv 24 24 1;tbz 0 5 .Lq6n;ub 6 0 6 9;adds-r 16 16 6;bc ge .Lq1;b .Lq6o;l .Lq6m",
		__th_3,
	)
	__th_5 := xaR5aJdecSlow(512, ".Lq6p", ".Lq6q", __th_4)
	__th_6 := xaSbaS(
		"l .Lq6n;cz 0 .Lq6m;ub 0 0 6 31;l .Lq6q;cz 0 .Lqp;ci 0 240;bc ne .Lq6r;adds-i 16 16 16;bc gt .Lq1;bc eq .Lqp;b .Lq6k;l .Lq6r;ub 9 0 0 3;cz 9 .Lq1;ci 9 11;bc hi .Lq1;ub 6 0 4 7;adds-r 16 16 6;bc ge .Lq1",
		__th_5,
	)
	__th_7 := xaR5aJdecRefill(".Lq6s", __th_6)
	return xaSbaS(
		"cr 9 25;bc hi .Lq1;lv 24 24 9;sr 25 25 9;l .Lq6o;adds-i 16 16 1;bc lt .Lq6k;b .Lqp",
		__th_7,
	)
}

// Emit AArch64 Baseline JPEG DC + AC Huffman decode into s16[64] at [x8+0..127] (entry: x14=bs, x15=qzz, x10=htab_dc).
// Sets x17=sparsity mask (bit 6=row>=4, bit 3=col>=4, bit 0=any AC stored), x27=dc0, x16=k-64; 26-insn hot AC loop with 48-bit refill.
// local
func xaR5aJdecHuff(acc any) any {
	__th_1 := acc
	__th_2 := xaSbaS("mz 17 0 0", __th_1)
	__th_3 := xaR5aJdecRefill(".Lq5r", __th_2)
	__th_4 := xaSbaS(
		"ci 25 10;bc lo .LqS;ub 0 24 54 63;ldr-rw 0 10 0 1;ub 1 0 0 4;subs-r 25 25 1;bc lo .Lq1;lv 24 24 1;tbz 0 5 .Lq1h;ub 0 0 10 31;si 0 0 2048;b .LqT;l .LqS",
		__th_3,
	)
	__th_5 := xaR5aJdecSlow(0, ".Lq5s", ".Lq1i", __th_4)
	__th_6 := xaSbaS("l .Lq1h;cz 0 .LqS;ub 0 0 6 31;l .Lq1i;ci 0 11;bc hi .Lq1;cz 0 .LqT;mr 9 0", __th_5)
	__th_7 := xaR5aJdecRefill(".Lq5t", __th_6)
	__th_8 := xaSbaS(
		"cr 9 25;bc hi .Lq1;neg-r 1 9;lsrv 0 24 1;mvn-r 2 24;lsrv 2 2 1;ci 24 0;csneg 0 0 2 \"lt\";lv 24 24 9;sr 25 25 9;l .LqT;lx 7 31 624;ai 11 31 592;al 11 11 7 3;lx 2 11 0;ar 0 0 2;sx 0 11 0;ldr-h 2 15 2;sb 2 2 0 15;mul 27 0 2;str-h 27 8 0;ai 15 15 256;movn 16 62 0;add-i12 10 10 1;ci 14 1;bc eq .Lq6k;l .LqU;ci 25 12;bc ls .Lq6f;l .Lq6g;ub 0 24 54 63;ldr-rw 0 10 0 1;ub 1 0 0 4;subs-r 25 25 1;bc lo .Lq1;lv 24 24 1;tbz 0 5 .Lq1k;ub 6 0 6 9;adds-r 16 16 6;bc ge .Lq1;ub 0 0 10 31;si 0 0 2048;l .Lq1l;ldr-rw 2 15 16 1;ub 6 2 0 15;sb 2 2 16 31;mul 0 0 2;ai 11 0 1024;ci 11 2047;bc hi .Lq1;str-rh 0 8 6 0;or 17 17 6;orr-bm 17 17 0 0;adds-i 16 16 1;bc lt .LqU;b .Lqp;l .Lq6f",
		__th_7,
	)
	__th_9 := xaR5aJdecRefill48Body(".Lq6i", ".Lq6g", __th_8)
	__th_10 := xaSbaS("ci 25 10;bc hs .Lq6g;l .LqV", __th_9)
	__th_11 := xaR5aJdecSlow(512, ".Lq5v", ".Lq1m", __th_10)
	__th_12 := xaSbaS(
		"l .Lq1k;cz 0 .LqV;ub 0 0 6 31;l .Lq1m;cz 0 .Lqp;ci 0 240;bc ne .Lq1n;adds-i 16 16 16;bc gt .Lq1;bc eq .Lqp;b .LqU;l .Lq1n;ub 9 0 0 3;cz 9 .Lq1;ci 9 11;bc hi .Lq1;ub 6 0 4 7;adds-r 16 16 6;bc ge .Lq1",
		__th_11,
	)
	__th_13 := xaR5aJdecRefill(".Lq5w", __th_12)
	__th_14 := xaSbaS(
		"cr 9 25;bc hi .Lq1;neg-r 1 9;lsrv 0 24 1;mvn-r 2 24;lsrv 2 2 1;ci 24 0;csneg 0 0 2 \"lt\";lv 24 24 9;sr 25 25 9;b .Lq1l",
		__th_13,
	)
	__th_15 := xaR5aJdecAcSkip1(__th_14)
	return xaSbaS("l .Lqp", __th_15)
}

// Emit one NEON exact s4 4x4 scaled IDCT pass (IJG jidctred) from [sp+256] to [sp+0] (ncol_b=32 for Pass 1, 16 for Pass 2).
// local
func xaR5aIdct4PassOnto(acc any, pfx any, ncolB any, bias any, shift any) any {
	sshrBase := (1327498240 | alWrap(alShl(alWrap((32 - shift)), 16)))
	lhead := alCat(pfx, "_h")
	a0 := func() any {
		__th_1 := acc
		__th_2 := xaSbaS("mz 6 0 0", __th_1)
		__th_3 := alCons([]any{alSym("lbl"), lhead}, __th_2)
		__th_4 := xaSbaS(
			"ai 7 31 256;ar 7 7 6;lq 0 7 0;lq 1 7 32;lq 2 7 64;lq 3 7 96;lq 5 7 160;lq 6 7 192;lq 7 7 224",
			__th_3,
		)
		__th_5 := xaR5aDupS4(28, 16384, __th_4)
		__th_6 := xaSbaS("m 16 0 28", __th_5)
		__th_7 := xaR5aDupS4(28, 15137, __th_6)
		__th_8 := xaSbaS("m 18 2 28", __th_7)
		__th_9 := xaR5aDupS4(28, -6270, __th_8)
		return xaSbaS("v-mla s4 18 6 28;a 20 16 18;s 22 16 18", __th_9)
	}()
	a1 := xaR5aS4Dot4(a0, 24, 7, -1730, 5, 11893, 3, -17799, 1, 8697)
	a2 := xaR5aS4Dot4(a1, 25, 7, -4176, 5, -4926, 3, 7373, 1, 20995)
	a3 := func() any {
		b0 := func() any { if (bias <= 65535) { return alCons([]any{alSym("movz"), 14, bias, 0}, a2) }; return alCons([]any{alSym("movz"), 14, alShr(bias, 16), 1}, a2) }()
		__th_1 := b0
		return xaSbaS("q9 28 14;a 20 20 28;a 22 22 28", __th_1)
	}()
	__th_1 := a3
	__th_2 := xaSbaS("ai 7 31 0;ar 7 7 6;a 0 20 25", __th_1)
	__th_3 := alCons(xaR4aR2(sshrBase, 0, 0), __th_2)
	__th_4 := xaSbaS("sq 0 7 0;a 0 22 24", __th_3)
	__th_5 := alCons(xaR4aR2(sshrBase, 0, 0), __th_4)
	__th_6 := xaSbaS("sq 0 7 32;s 0 22 24", __th_5)
	__th_7 := alCons(xaR4aR2(sshrBase, 0, 0), __th_6)
	__th_8 := xaSbaS("sq 0 7 64;s 0 20 25", __th_7)
	__th_9 := alCons(xaR4aR2(sshrBase, 0, 0), __th_8)
	__th_10 := xaSbaS("sq 0 7 96;ai 6 6 16", __th_9)
	__th_11 := alCons([]any{alSym("cmp-i"), 6, ncolB}, __th_10)
	return alCons([]any{alSym("bcond"), "lo", lhead}, __th_11)
}

// Emit one NEON exact s4 2x2 scaled IDCT pass (IJG jidctred) from [sp+256] to [sp+0] (ncol_b=32 for Pass 1, 16 for Pass 2).
// local
func xaR5aIdct2PassOnto(acc any, pfx any, ncolB any, bias any, shift any) any {
	sshrBase := (1327498240 | alWrap(alShl(alWrap((32 - shift)), 16)))
	lhead := alCat(pfx, "_h")
	a0 := func() any {
		__th_1 := acc
		__th_2 := xaSbaS("mz 6 0 0", __th_1)
		__th_3 := alCons([]any{alSym("lbl"), lhead}, __th_2)
		__th_4 := xaSbaS("ai 7 31 256;ar 7 7 6;lq 0 7 0;lq 1 7 32;lq 3 7 96;lq 5 7 160;lq 7 7 224", __th_3)
		__th_5 := xaR5aDupS4(28, 32768, __th_4)
		return xaSbaS("m 20 0 28", __th_5)
	}()
	a1 := xaR5aS4Dot4(a0, 24, 7, -5906, 5, 6967, 3, -10426, 1, 29692)
	a2 := func() any {
		b0 := func() any { if (bias <= 65535) { return alCons([]any{alSym("movz"), 14, bias, 0}, a1) }; return alCons([]any{alSym("movz"), 14, alShr(bias, 16), 1}, a1) }()
		__th_1 := b0
		return xaSbaS("q9 28 14;a 20 20 28", __th_1)
	}()
	__th_1 := a2
	__th_2 := xaSbaS("ai 7 31 0;ar 7 7 6;a 0 20 24", __th_1)
	__th_3 := alCons(xaR4aR2(sshrBase, 0, 0), __th_2)
	__th_4 := xaSbaS("sq 0 7 0;s 0 20 24", __th_3)
	__th_5 := alCons(xaR4aR2(sshrBase, 0, 0), __th_4)
	__th_6 := xaSbaS("sq 0 7 32;ai 6 6 16", __th_5)
	__th_7 := alCons([]any{alSym("cmp-i"), 6, ncolB}, __th_6)
	return alCons([]any{alSym("bcond"), "lo", lhead}, __th_7)
}

// Emit AArch64 64-bit JPEG Huffman bit-packer `put64` (x0=bits, x1=nbits 1..27 -> x24=bb, x25=bc, x22=out_ptr).
// Uses SWAR 8-byte zero-0xFF fast path (`rev x0, x24` + 1x `str-x`), falling back to byte-stuffing on any 0xFF!
// local
func xaR5aJencPut64(pfx any, acc any) any {
	lfl := alCat(pfx, "_fl")
	lnf := alCat(pfx, "_nf")
	lsl := alCat(pfx, "_sl")
	llp := alCat(pfx, "_lp")
	lff := alCat(pfx, "_ff")
	__th_1 := acc
	__th_2 := xaSbaS("ar 2 25 1;ci 2 64", __th_1)
	__th_3 := alCons([]any{alSym("bcond"), "hs", lfl}, __th_2)
	__th_4 := xaSbaS("lv 24 24 1;or 24 24 0;mr 25 2", __th_3)
	__th_5 := alCons([]any{alSym("b"), lnf}, __th_4)
	__th_6 := alCons([]any{alSym("lbl"), lfl}, __th_5)
	__th_7 := xaSbaS(
		"si 2 2 64;mz 6 64 0;sr 6 6 25;lv 24 24 6;lsrv 6 0 2;or 24 24 6;ru 3670019840;mz 6 65535 0;movk 6 65535 1;movk 6 65535 2;movk 6 65535 3;eor-r 6 0 6;mz 7 257 0;movk 7 257 1;movk 7 257 2;movk 7 257 3;sr 6 6 7;and-r 6 6 0;mz 7 32896 0;movk 7 32896 1;movk 7 32896 2;movk 7 32896 3;and-r 6 6 7",
		__th_6,
	)
	__th_8 := alCons([]any{alSym("cbnz"), 6, lsl}, __th_7)
	__th_9 := xaSbaS("sx 0 22 0;ai 22 22 8", __th_8)
	__th_10 := alCons([]any{alSym("b"), lff}, __th_9)
	__th_11 := alCons([]any{alSym("lbl"), lsl}, __th_10)
	__th_12 := xaSbaS("mz 6 8 0", __th_11)
	__th_13 := alCons([]any{alSym("lbl"), llp}, __th_12)
	__th_14 := xaSbaS("ub 7 0 0 7;str-b 7 22 0;ai 22 22 1;ci 7 255", __th_13)
	__th_15 := alCons([]any{alSym("bcond"), "ne", alCat(pfx, "_n0")}, __th_14)
	__th_16 := xaSbaS("str-b 31 22 0;ai 22 22 1", __th_15)
	__th_17 := alCons([]any{alSym("lbl"), alCat(pfx, "_n0")}, __th_16)
	__th_18 := xaSbaS("ub 0 0 8 63;si 6 6 1", __th_17)
	__th_19 := alCons([]any{alSym("cbnz"), 6, llp}, __th_18)
	__th_20 := alCons([]any{alSym("lbl"), lff}, __th_19)
	__th_21 := xaSbaS("mr 25 2", __th_20)
	__th_22 := alCons([]any{alSym("cbz"), 2, alCat(pfx, "_zr")}, __th_21)
	__th_23 := xaSbaS("mz 6 64 0;sr 6 6 2;lv 24 15 6;lsrv 24 24 6", __th_22)
	__th_24 := alCons([]any{alSym("b"), lnf}, __th_23)
	__th_25 := alCons([]any{alSym("lbl"), alCat(pfx, "_zr")}, __th_24)
	__th_26 := xaSbaS("mz 24 0 0", __th_25)
	return alCons([]any{alSym("lbl"), lnf}, __th_26)
}

// Emit AArch64 NEON 16x16 RGB24 -> Y420 into [sp+640..1023] (Y 256B + Cb 64B + Cr 64B) using ld3.16b!
// Emit direct DC+AC Huffman encoding from zigzag s16[64] at [sp+512..639] + 64-bit nz_mask in x27.
// local
func xaR5aJencHuff(acc any) any {
	a0 := func() any {
		__th_1 := acc
		return xaSbaS(
			"mz 0 0 0;ub 11 27 0 0;cz 11 .Lq1q;ldr-h 0 31 512;sb 0 0 0 15;l .Lq1q;lx 7 31 1064;ai 11 31 1072;al 11 11 7 3;lx 2 11 0;sx 0 11 0;sr 0 0 2;ai 6 0 1023;ci 6 2046;bc hi .Lq1r;add-i12 11 21 1;ai 11 11 2052;ldr-rw 2 11 6 1;ub 1 2 16 31;ub 2 2 0 15;b .Lq1s;l .Lq1r;ai 6 0 2047;ci 6 4094;bc hi .Lqn;mz 1 11 0;sb 6 0 63 63;ar 2 0 6;ub 2 2 0 10;l .Lq1s;mz 11 0 0;cz 7 .Lq1t;mz 11 16 0;l .Lq1t;ar 11 11 1;ai 6 21 1792;al 6 6 11 3;lw 0 6 0;lw 1 6 4;or 0 0 2;mr 15 0",
			__th_1,
		)
	}()
	a1 := xaR5aJencPut64(".Lq5x", a0)
	a2 := func() any {
		__th_1 := a1
		return xaSbaS(
			"lx 7 31 1064;add-i12 10 21 3;ai 10 10 2048;cz 7 .Lq1u;ai 10 10 2048;l .Lq1u;add-i12 12 21 2;ai 12 12 2048;ub 27 27 1 63;mz 13 0 0;cz 27 .Lq1v;l .Lq1w;ru 3670016872;ru 3670020360;si 11 27 1;and-r 27 27 11;sr 9 8 13;ai 13 8 1;ai 11 31 514;al 11 11 8 1;ldr-h 14 11 0;sb 14 14 0 15;l .Lq1x;ci 9 16;bc lo .Lq1y;si 9 9 16;lw 0 10 1920;lw 1 10 1924;mr 15 0",
			__th_1,
		)
	}()
	a3 := xaR5aJencPut64(".Lq5y", a2)
	a4 := func() any {
		__th_1 := a3
		return xaSbaS(
			"b .Lq1x;l .Lq1y;ai 6 14 1023;ci 6 2046;bc hi .Lqn;al 11 12 14 2;lw 2 11 0;ub 1 2 16 31;ub 2 2 0 15;orr-r-lsl 11 1 9 4;al 11 10 11 3;lw 0 11 0;lw 1 11 4;or 0 0 2;mr 15 0",
			__th_1,
		)
	}()
	a5 := xaR5aJencPut64(".Lq5z", a4)
	a6 := func() any {
		__th_1 := a5
		return xaSbaS("nz 27 .Lq1w;l .Lq1v;ci 13 63;bc ge .Lqq;lw 0 10 0;lw 1 10 4;mr 15 0", __th_1)
	}()
	return xaR5aJencPut64(".Lq5A", a6)
}

// Emit the AArch64 JPEG encoder epilogue: MCU loop advance, fast-mode bit-buffer drain, state storeback, and restore.
// local
func xaR5aJencRowEpilogue(acc any) any {
	__th_1 := acc
	__th_2 := xaSbaS(
		"l .Lqq;lx 5 31 1024;cz 5 .LqW;ci 5 4;bc eq .LqW;mz 0 3 0;ci 5 12;bc eq .LqX;ci 5 13;bc eq .LqX;mz 0 6 0;l .LqX;lx 7 31 1056;ai 7 7 1;sx 7 31 1056;cr 7 0;bc lo .Lq1z;l .LqW;ai 26 26 1;b .Lq1A;l .Lqn;mz 0 2 0;sw 0 19 24;l .LqY;lx 0 31 1048;nz 0 .Lq1B;l .LqZ;ci 25 8;bc lo .Lq1C;si 25 25 8;lsrv 0 24 25;ub 0 0 0 7;str-b 0 22 0;ai 22 22 1;ci 0 255;bc ne .LqZ;str-b 31 22 0;ai 22 22 1;b .LqZ;l .Lq1C;mz 0 1 0;lv 0 0 25;si 0 0 1;and-r 24 24 0;l .Lq1B;sr 22 22 19;sw 22 19 0;stur-x 24 19 12;sw 25 19 20;lx 0 31 1072;ai 0 0 2048;sw 0 19 28;lx 0 31 1080;ai 0 0 2048;sw 0 19 32;lx 0 31 1088;ai 0 0 2048;sw 0 19 36;sw 26 19 56;lx 19 31 1120;lx 20 31 1128;lx 21 31 1136;lx 22 31 1144;lx 23 31 1152;lx 24 31 1160;lx 25 31 1168;lx 26 31 1176;lx 27 31 1184",
		__th_1,
	)
	__th_3 := xaR5aLdstD8(alSym("ldr-d"), 1200, 0, __th_2)
	return xaSbaS("ai 31 31 1280;mz 0 1 0;b .Lq00", __th_3)
}

// NEON Up (16B/iter), bpp=1 tight loops, bpp in {2,3,4} Sub/Avg/FirstAvg/Paeth, plus flt 7/8/10/12/13/15 ARM64 kernels!
// local
func xaR5aPngUnfilterIr(lbl any) any {
	return reverse(
		func() any {
			__th_1 := []any{[]any{alSym("lbl"), lbl}}
			__th_2 := xaSbaS(
				"ub 15 0 12 63;ub 5 0 4 7;ub 0 0 0 3;ci 0 2;bc eq .Lq1D;ci 5 1;bc eq .Lq0m;ci 4 4;bc lo .Lqc;ci 5 2;bc eq .Lq01;ci 5 3;bc eq .Lq01;ci 5 4;bc ne .Lqc;l .Lq01;ci 0 4;bc eq .Lq1E;ci 0 1;bc eq .Lq02;ci 0 6;bc eq .Lq02;ci 0 3;bc eq .Lq1F;ci 0 5;bc eq .Lq1G;b .Lqc;l .Lq1D;ci 4 16;bc lo .Lqc;ub 6 4 4 63;ub 6 6 60 59;mr 0 6;l .Lq1H;q7 0 2;q7 1 3;v-add b16 0 0 1;qa 0 1;si 6 6 16;nz 6 .Lq1H;b .Lq4;l .Lq02;v-movi0 0;mz 6 0 0;l .Lq1I;q0 1 2;v-add b16 0 0 1;v-umov-s 12 0 0",
				__th_1,
			)
			__th_3 := xaR5aPngStPx(".Lq5B", ".Lq5C", ".Lq1I", __th_2)
			__th_4 := xaSbaS(
				"mr 0 6;b .Lq4;l .Lq1F;v-movi0 0;mz 6 0 0;l .Lq1J;q0 1 2;q0 2 3;p2 0 0 2;v-add b16 0 0 1;v-umov-s 12 0 0",
				__th_3,
			)
			__th_5 := xaR5aPngStPx(".Lq5D", ".Lq5E", ".Lq1J", __th_4)
			__th_6 := xaSbaS(
				"mr 0 6;b .Lq4;l .Lq1G;v-movi0 0;v-movi0 2;mz 6 0 0;l .Lq1K;q0 1 2;p2 0 0 2;v-add b16 0 0 1;v-umov-s 12 0 0",
				__th_5,
			)
			__th_7 := xaR5aPngStPx(".Lq5F", ".Lq5G", ".Lq1K", __th_6)
			__th_8 := xaSbaS(
				"mr 0 6;b .Lq4;l .Lq1E;v-movi0 0;v-movi0 1;mz 6 0 0;l .Lq1L;q0 2 2;q0 3 3;q1 16 2;q1 17 3;v-sub h8 4 17 1;v-sub h8 5 0 1;v-add h8 6 4 5;r2 1314961408 4 4;r2 1314961408 5 5;r2 1314961408 6 6;v-smin h8 7 4 5;v-smin h8 7 7 6;v-cmeq h8 18 4 7;v-cmeq h8 19 5 7;v-bsl b16 19 17 1;v-bsl b16 18 0 19;v-add h8 18 16 18;r2 237053952 20 18;q1 0 20;v-mov 1 17;v-umov-s 12 20 0",
				__th_7,
			)
			__th_9 := xaR5aPngStPx(".Lq5H", ".Lq5I", ".Lq1L", __th_8)
			__th_10 := xaSbaS("mr 0 6;b .Lq4", __th_9)
			__th_11 := xaR5aPngBpp1Onto(__th_10)
			return xaSbaS("l .Lqc;mz 0 0 0;l .Lq4;sx 31 28 224;ret", __th_11)
		}(),
	)
}

// Split per-codec AArch64 NEON R5 leaves so single-codec mobile `.so`/`.dylib` builds only link their own NEON kernels.
// local
func xaR5aMediaExtIr(lbl any) any {
	return reverse(
		func() any {
			__th_1 := []any{[]any{alSym("lbl"), lbl}}
			__th_2 := xaSbaS(
				"ub 15 0 12 63;ub 5 0 4 7;ub 0 0 0 3;ci 0 12;bc eq .Lq0H;ci 0 7;bc eq .Lq0y;ci 0 8;bc eq .Lq0E;b .Lq1M",
				__th_1,
			)
			__th_3 := xaR5aPngExtOnto(__th_2)
			return xaSbaS("l .Lq1M;mz 0 0 0;l .Lqk;sx 31 28 224;ret", __th_3)
		}(),
	)
}

// local
func xaR5aInflateIr(lbl any) any {
	return reverse(
		func() any {
			__th_1 := []any{[]any{alSym("lbl"), lbl}}
			__th_2 := xaSbaS("ub 15 0 12 63;ub 5 0 4 7;ub 0 0 0 3", __th_1)
			__th_3 := xaR5aInflateOnto(__th_2)
			return xaSbaS("l .Lq10;sx 31 28 224;ret", __th_3)
		}(),
	)
}

// Emit NEON VP8L remaining serial modes 5, 6, 10 (uhadd) and 12, 13 (uxtl + sqxtun exact clamp).
// local
func xaR5aVp8lExtOnto(acc any) any {
	__th_1 := acc
	return xaSbaS(
		"l .Lq1N;mr 0 3;si 8 1 4;q0 0 8;l .Lq1O;ai 8 2 8;q0 1 8;ai 8 2 4;q0 2 8;q0 3 1;p2 0 0 1;p2 0 0 2;v-add b16 0 0 3;qd 0 1;ai 1 1 4;ai 2 2 4;si 3 3 1;nz 3 .Lq1O;b .Lq3;l .Lq1P;mr 0 3;si 8 1 4;q0 0 8;l .Lq1Q;q0 1 2;q0 3 1;p2 0 0 1;v-add b16 0 0 3;qd 0 1;ai 1 1 4;ai 2 2 4;si 3 3 1;nz 3 .Lq1Q;b .Lq3;l .Lq1R;mr 0 3;si 8 1 4;q0 0 8;l .Lq1S;q0 1 2;ai 8 2 4;q0 2 8;ai 8 2 8;q0 4 8;q0 3 1;p2 0 0 1;p2 2 2 4;p2 0 0 2;v-add b16 0 0 3;qd 0 1;ai 1 1 4;ai 2 2 4;si 3 3 1;nz 3 .Lq1S;b .Lq3;l .Lq1T;mr 0 3;si 8 1 4;q0 0 8;l .Lq1U;q0 1 2;ai 8 2 4;q0 2 8;q0 3 1;q1 0 0;q1 1 1;q1 2 2;v-add h8 0 0 2;v-sub h8 0 0 1;q2 0 0;v-add b16 0 0 3;qd 0 1;ai 1 1 4;ai 2 2 4;si 3 3 1;nz 3 .Lq1U;b .Lq3;l .Lq1V;mr 0 3;si 8 1 4;q0 0 8;l .Lq1W;q0 1 2;ai 8 2 4;q0 2 8;q0 3 1;p2 0 0 2;q1 0 0;q1 1 1;v-sub h8 4 0 1;v-ushr h8 5 4 15;v-add h8 4 4 5;v-sshr h8 4 4 1;v-add h8 0 0 4;q2 0 0;v-add b16 0 0 3;qd 0 1;ai 1 1 4;ai 2 2 4;si 3 3 1;nz 3 .Lq1W;b .Lq3",
		__th_1,
	)
}

// Emit `rt_r5_vp8l_xform_hw(x0=opm, x1=dp, x2=pp, x3=px) -> x0=done`.
// NEON op 0 (SubtractGreen), parallel ops 2/3/4/8/9 (4px/iter), and ALL serial ops 1,5,6,7,10,11,12,13.
// local
func xaR5aVp8lXformIr(lbl any) any {
	a0 := func() any {
		__th_1 := []any{[]any{alSym("lbl"), lbl}}
		return xaSbaS("si 31 31 16", __th_1)
	}()
	return reverse(
		func() any {
			__th_1 := a0
			__th_2 := xaSbaS(
				"ub 0 0 0 7;ci 0 0;bc eq .Lq1X;ci 0 14;bc eq .Lq1Y;ci 0 11;bc eq .Lq1Z;ci 0 1;bc eq .Lq20;ci 0 7;bc eq .Lq21;ci 0 5;bc eq .Lq1N;ci 0 6;bc eq .Lq1P;ci 0 10;bc eq .Lq1R;ci 0 12;bc eq .Lq1T;ci 0 13;bc eq .Lq1V;ci 0 2;bc eq .Lq22;ci 0 3;bc eq .Lq23;ci 0 4;bc eq .Lqr;ci 0 8;bc eq .Lq03;ci 0 9;bc eq .Lq24;b .Lqi;l .Lq22;ai 2 2 4;b .Lqr;l .Lq23;ai 2 2 8;b .Lqr;l .Lq24;ai 2 2 4;b .Lq03;l .Lq1X;ci 3 4;bc lo .Lqi;mz 5 65281 0;movk 5 65281 1;movk 5 65285 2;movk 5 65285 3;mz 6 65289 0;movk 6 65289 1;movk 6 65293 2;movk 6 65293 3;sx 5 31 0;sx 6 31 8;lq 2 31 0;ub 7 3 2 63;ub 7 7 62 61;mr 0 7;l .Lq25;lq 0 1 0;r3 1308622848 1 0 2;v-add b16 0 0 1;qa 0 1;si 7 7 4;nz 7 .Lq25;b .Lq3;l .Lq1Y;ci 3 4;bc lo .Lqi;lb 5 2 0;sb 5 5 0 7;ub 5 5 0 15;q9 3 5;lb 5 2 1;sb 5 5 0 7;ub 5 5 0 15;q9 4 5;lb 5 2 2;sb 5 5 0 7;ub 5 5 0 15;q9 5 5;mz 5 255 1;q9 6 5;mz 5 255 0;q9 7 5;ub 7 3 2 63;ub 7 7 62 61;mr 0 7;l .Lq26;lq 0 1 0;r2 1326973952 1 0;p1 2 1 3;r2 1327170560 2 2;r2 1328567296 2 2;r3 1310727168 2 2 6;v-add b16 0 0 2;p1 1 1 4;r2 1327170560 1 1;r2 1326994432 2 0;r2 1326973952 2 2;r2 1865417728 2 2;p1 2 2 5;r2 1327170560 2 2;r3 1314948096 1 1 2;r3 1310727168 1 1 7;v-add b16 0 0 1;qa 0 1;si 7 7 4;nz 7 .Lq26;b .Lq3;l .Lqr;ci 3 4;bc lo .Lqi;ub 7 3 2 63;ub 7 7 62 61;mr 0 7;l .Lq27;lq 0 1 0;q7 1 2;v-add b16 0 0 1;qa 0 1;si 7 7 4;nz 7 .Lq27;b .Lq3;l .Lq03;ci 3 4;bc lo .Lqi;ub 7 3 2 63;ub 7 7 62 61;mr 0 7;l .Lq28;lq 0 1 0;lq 1 2 0;ldur-q 2 2 4;p2 1 1 2;v-add b16 0 0 1;qa 0 1;ai 2 2 16;si 7 7 4;nz 7 .Lq28;b .Lq3;l .Lq1Z;mr 0 3;si 8 1 4;q0 0 8;l .Lq29;q0 1 2;ai 8 2 4;q0 2 8;q0 3 1;p3 4 2 1;r2 774912000 4 4;v-umov-s 9 4 0;p3 5 0 1;r2 774912000 5 5;v-umov-s 10 5 0;cr 9 10;bc lo .Lq2a;v-mov 0 2;l .Lq2a;v-add b16 0 0 3;qd 0 1;ai 1 1 4;ai 2 2 4;si 3 3 1;nz 3 .Lq29;b .Lq3;l .Lq20;mr 0 3;si 8 1 4;q0 0 8;l .Lq2b;q0 1 1;v-add b16 0 0 1;qd 0 1;ai 1 1 4;si 3 3 1;nz 3 .Lq2b;b .Lq3;l .Lq21;mr 0 3;si 8 1 4;q0 0 8;l .Lq2c;ai 8 2 4;q0 1 8;q0 2 1;p2 0 0 1;v-add b16 0 0 2;qd 0 1;ai 1 1 4;ai 2 2 4;si 3 3 1;nz 3 .Lq2c;b .Lq3",
				__th_1,
			)
			__th_3 := xaR5aVp8lExtOnto(__th_2)
			return xaSbaS("l .Lqi;mz 0 0 0;l .Lq3;ai 31 31 16;sx 31 28 224;ret", __th_3)
		}(),
	)
}

// Emit `rt_r5_idct8x8_hw(x0=dp, x1=stride4, x2=cp, x3=mode) -> x0=1` (or `x0=0` if any |c| > 1023).
// Uses 4-col NEON v-mul/v-mla in s4 (zero 16-bit pre-adds!) with exact Loeffler dot-product matrix.
// local
func xaR5aIdct8x8Ir(lbl any) any {
	a0 := func() any {
		__th_1 := []any{[]any{alSym("lbl"), lbl}}
		return xaSbaS(
			"si 31 31 512;ai 4 31 256;mr 5 2;mz 6 64 0;mz 8 0 0;l .Lq2d;lx 7 5 0;ai 9 7 1024;or 8 8 9;sw 7 4 0;ai 5 5 8;ai 4 4 4;si 6 6 1;nz 6 .Lq2d;ub 8 8 11 63;nz 8 .Lq2e",
			__th_1,
		)
	}()
	a1 := xaR5aIdctPassOnto(a0, ".Lq5J", 256, 0, 1024, 11)
	a2 := func() any {
		__th_1 := a1
		return xaSbaS(
			"mz 6 0 0;l .Lq2f;ub 7 6 3 5;ub 8 6 0 2;ub 9 6 62 61;ai 10 31 0;ar 10 10 9;lw 11 10 0;ub 12 8 61 60;ar 12 12 7;ub 12 12 62 61;ai 10 31 256;ar 10 10 12;sw 11 10 0;ai 6 6 1;ci 6 64;bc lo .Lq2f",
			__th_1,
		)
	}()
	a3 := xaR5aIdctPassOnto(a2, ".Lq5K", 256, 0, 131072, 18)
	return reverse(
		func() any {
			__th_1 := a3
			return xaSbaS(
				"ub 1 1 62 61;mz 6 0 0;l .Lq2g;mz 7 0 0;l .Lq2h;ub 8 7 61 60;ar 8 8 6;ub 8 8 62 61;ai 9 31 0;ar 9 9 8;lw 10 9 0;sb 10 10 0 31;ai 10 10 128;ci 10 0;bc ge .Lq2i;mz 10 0 0;l .Lq2i;ci 10 255;bc le .Lq2j;mz 10 255 0;l .Lq2j;ar 11 0 7;str-b 10 11 0;ai 7 7 1;ci 7 8;bc lo .Lq2h;ar 0 0 1;ai 6 6 1;ci 6 8;bc lo .Lq2g;mz 0 1 0;b .Lq2k;l .Lq2e;mz 0 0 0;l .Lq2k;ai 31 31 512;sx 31 28 224;ret",
				__th_1,
			)
		}(),
	)
}

// Helper: load signed 16-bit immediate c into GPR x14 and broadcast to NEON v28.4s.
// local
func xaR5aDupS4(vreg any, c any, acc any) any {
	a0 := func() any { if (c >= 0) { return alCons([]any{alSym("movz"), 14, c, 0}, acc) }; return alCons([]any{alSym("movn"), 14, ((0 - c) - 1), 0}, acc) }()
	return alCons(xaR4aR2(1308888064, vreg, 14), a0)
}

// Helper: compute 4-term s4 dot product dst = c0*r0 + c1*r1 + c2*r2 + c3*r3 (uses v28, x14).
// local
func xaR5aS4Dot4(acc any, dst any, r0 any, c0 any, r1 any, c1 any, r2 any, c2 any, r3 any, c3 any) any {
	__th_1 := acc
	__th_2 := xaR5aDupS4(28, c0, __th_1)
	__th_3 := alCons([]any{alSym("v-mul"), alSym("s4"), dst, r0, 28}, __th_2)
	__th_4 := xaR5aDupS4(28, c1, __th_3)
	__th_5 := alCons([]any{alSym("v-mla"), alSym("s4"), dst, r1, 28}, __th_4)
	__th_6 := xaR5aDupS4(28, c2, __th_5)
	__th_7 := alCons([]any{alSym("v-mla"), alSym("s4"), dst, r2, 28}, __th_6)
	__th_8 := xaR5aDupS4(28, c3, __th_7)
	return alCons([]any{alSym("v-mla"), alSym("s4"), dst, r3, 28}, __th_8)
}

// Emit one NEON 8-col (2 x 4-col) exact s4 IDCT pass from [sp+in-off] to [sp+out-off] with (bias, shift).
// Uses ARMv8 sshr.4s (0x4F200400 | (32-shift)<<16) for exact arithmetic right shift!
// local
func xaR5aIdctPassOnto(acc any, pfx any, inOff any, outOff any, bias any, shift any) any {
	sshrBase := (1327498240 | alWrap(alShl(alWrap((32 - shift)), 16)))
	lhead := alCat(pfx, "_h")
	a0 := func() any {
		__th_1 := acc
		__th_2 := xaSbaS("mz 6 0 0", __th_1)
		__th_3 := alCons([]any{alSym("lbl"), lhead}, __th_2)
		__th_4 := alCons([]any{alSym("add-i"), 7, 31, inOff}, __th_3)
		__th_5 := xaSbaS(
			"ar 7 7 6;lq 0 7 0;lq 1 7 32;lq 2 7 64;lq 3 7 96;lq 4 7 128;lq 5 7 160;lq 6 7 192;lq 7 7 224;a 16 0 4;s 17 0 4",
			__th_4,
		)
		__th_6 := xaR5aDupS4(28, 8192, __th_5)
		__th_7 := xaSbaS("m 16 16 28;m 17 17 28", __th_6)
		__th_8 := xaR5aDupS4(28, 4433, __th_7)
		__th_9 := xaSbaS("m 18 2 28;m 19 6 28", __th_8)
		__th_10 := xaR5aDupS4(28, -10704, __th_9)
		__th_11 := xaSbaS("v-mla s4 18 6 28", __th_10)
		__th_12 := xaR5aDupS4(28, 10703, __th_11)
		return xaSbaS("v-mla s4 19 2 28;a 20 16 19;s 21 16 19;a 22 17 18;s 23 17 18", __th_12)
	}()
	a1 := xaR5aS4Dot4(a0, 24, 7, -11363, 5, 9633, 3, -6436, 1, 2260)
	a2 := xaR5aS4Dot4(a1, 25, 7, 9633, 5, 2261, 3, -11362, 1, 6437)
	a3 := xaR5aS4Dot4(a2, 26, 7, -6436, 5, -11362, 3, -2259, 1, 9633)
	a4 := xaR5aS4Dot4(a3, 27, 7, 2260, 5, 6437, 3, 9633, 1, 11363)
	a5 := func() any {
		b0 := func() any { if (bias <= 65535) { return alCons([]any{alSym("movz"), 14, bias, 0}, a4) }; return alCons([]any{alSym("movz"), 14, alShr(bias, 16), 1}, a4) }()
		__th_1 := b0
		return xaSbaS("q9 28 14;a 20 20 28;a 21 21 28;a 22 22 28;a 23 23 28", __th_1)
	}()
	__th_1 := a5
	__th_2 := alCons([]any{alSym("add-i"), 7, 31, outOff}, __th_1)
	__th_3 := xaSbaS("ar 7 7 6;a 0 20 27", __th_2)
	__th_4 := alCons(xaR4aR2(sshrBase, 0, 0), __th_3)
	__th_5 := xaSbaS("sq 0 7 0;s 0 20 27", __th_4)
	__th_6 := alCons(xaR4aR2(sshrBase, 0, 0), __th_5)
	__th_7 := xaSbaS("sq 0 7 224;a 0 22 26", __th_6)
	__th_8 := alCons(xaR4aR2(sshrBase, 0, 0), __th_7)
	__th_9 := xaSbaS("sq 0 7 32;s 0 22 26", __th_8)
	__th_10 := alCons(xaR4aR2(sshrBase, 0, 0), __th_9)
	__th_11 := xaSbaS("sq 0 7 192;a 0 23 25", __th_10)
	__th_12 := alCons(xaR4aR2(sshrBase, 0, 0), __th_11)
	__th_13 := xaSbaS("sq 0 7 64;s 0 23 25", __th_12)
	__th_14 := alCons(xaR4aR2(sshrBase, 0, 0), __th_13)
	__th_15 := xaSbaS("sq 0 7 160;a 0 21 24", __th_14)
	__th_16 := alCons(xaR4aR2(sshrBase, 0, 0), __th_15)
	__th_17 := xaSbaS("sq 0 7 96;s 0 21 24", __th_16)
	__th_18 := alCons(xaR4aR2(sshrBase, 0, 0), __th_17)
	__th_19 := xaSbaS("sq 0 7 128;ai 6 6 16;ci 6 32", __th_18)
	return alCons([]any{alSym("bcond"), "lo", lhead}, __th_19)
}

// Emit one NEON 8-col hoisted-s4 FDCT pass using pre-hoisted constants v8..v15, v29..v31 (zero per-block dup-s4!).
// local
func xaR5aFdctHoistedOnto(acc any, pfx any, inOff any, outOff any, p2 any) any {
	bias := func() any { if alTruthy(p2) { return 16384 }; return 1024 }()
	sh := func() any { if alTruthy(p2) { return 15 }; return 11 }()
	sshrAc := (1327498240 | alWrap(alShl(alWrap((32 - sh)), 16)))
	sshr2 := (1327498240 | alWrap(alShl(30, 16)))
	shl2 := (1327518720 | alWrap(alShl(2, 16)))
	lhead := alCat(pfx, "_h")
	a0 := func() any {
		__th_1 := acc
		__th_2 := xaR5aDupS4(28, bias, __th_1)
		__th_3 := xaSbaS("mz 6 0 0", __th_2)
		__th_4 := alCons([]any{alSym("lbl"), lhead}, __th_3)
		__th_5 := alCons([]any{alSym("add-i"), 7, 31, inOff}, __th_4)
		__th_6 := xaSbaS(
			"ar 7 7 6;lq 0 7 0;lq 1 7 32;lq 2 7 64;lq 3 7 96;lq 4 7 128;lq 5 7 160;lq 6 7 192;lq 7 7 224;a 16 0 7;s 20 0 7;a 17 1 6;s 21 1 6;a 18 2 5;s 22 2 5;a 19 3 4;s 23 3 4;a 0 16 19;s 1 16 19;a 2 17 18;s 3 17 18",
			__th_5,
		)
		__th_7 := alCons([]any{alSym("add-i"), 7, 31, outOff}, __th_6)
		return xaSbaS("ar 7 7 6;a 4 0 2;s 5 0 2", __th_7)
	}()
	a1 := func() any {
		if alTruthy(p2) {
			__th_1 := a0
			__th_2 := xaR5aDupS4(27, 2, __th_1)
			__th_3 := xaSbaS("a 4 4 27;a 5 5 27", __th_2)
			__th_4 := alCons(xaR4aR2(sshr2, 4, 4), __th_3)
			return alCons(xaR4aR2(sshr2, 5, 5), __th_4)
		} else {
			__th_1 := a0
			__th_2 := alCons(xaR4aR2(shl2, 4, 4), __th_1)
			return alCons(xaR4aR2(shl2, 5, 5), __th_2)
		}
	}()
	__th_1 := a1
	__th_2 := xaSbaS(
		"sq 4 7 0;sq 5 7 128;m 4 3 8;v-mla s4 4 1 10;a 4 4 28;m 5 1 8;v-mla s4 5 3 9;a 5 5 28",
		__th_1,
	)
	__th_3 := alCons(xaR4aR2(sshrAc, 4, 4), __th_2)
	__th_4 := alCons(xaR4aR2(sshrAc, 5, 5), __th_3)
	__th_5 := xaSbaS(
		"sq 4 7 64;sq 5 7 192;m 24 23 11;v-mla s4 24 22 12;v-mla s4 24 21 13;v-mla s4 24 20 14;a 24 24 28;m 25 23 12;v-mla s4 25 22 15;v-mla s4 25 21 29;v-mla s4 25 20 30;a 25 25 28;m 26 23 13;v-mla s4 26 22 29;v-mla s4 26 21 31;v-mla s4 26 20 12;a 26 26 28;m 27 23 14;v-mla s4 27 22 30;v-mla s4 27 21 12;r3 1856017408 27 20 11;a 27 27 28",
		__th_4,
	)
	__th_6 := alCons(xaR4aR2(sshrAc, 24, 24), __th_5)
	__th_7 := xaSbaS("sq 24 7 224", __th_6)
	__th_8 := alCons(xaR4aR2(sshrAc, 25, 25), __th_7)
	__th_9 := xaSbaS("sq 25 7 160", __th_8)
	__th_10 := alCons(xaR4aR2(sshrAc, 26, 26), __th_9)
	__th_11 := xaSbaS("sq 26 7 96", __th_10)
	__th_12 := alCons(xaR4aR2(sshrAc, 27, 27), __th_11)
	__th_13 := xaSbaS("sq 27 7 32;ai 6 6 16;ci 6 32", __th_12)
	return alCons([]any{alSym("bcond"), "lo", lhead}, __th_13)
}

// Emit `rt_r5_fdct8x8_hw(x0=wsp, x1=coff, x2=sp, x3=stride, x4=qp, x5=rtab) -> x0=1` (hoisted s4 FDCT, zero divides).
// local
func xaR5aFdct8x8Ir(lbl any) any {
	a0 := func() any {
		__th_1 := []any{[]any{alSym("lbl"), lbl}}
		__th_2 := xaSbaS("si 31 31 576", __th_1)
		__th_3 := xaR5aLdstD8(alSym("str-d"), 512, 0, __th_2)
		__th_4 := xaR5aIdct8LoadK(__th_3)
		return xaSbaS(
			"mz 6 0 0;l .Lq2l;mz 7 0 0;l .Lq2m;ar 8 2 7;lb 9 8 0;si 9 9 128;ub 10 7 61 60;ar 10 10 6;ub 10 10 62 61;ai 11 31 256;ar 11 11 10;sw 9 11 0;ai 7 7 1;ci 7 8;bc lo .Lq2m;ar 2 2 3;ai 6 6 1;ci 6 8;bc lo .Lq2l",
			__th_4,
		)
	}()
	a1 := xaR5aFdctHoistedOnto(a0, ".Lq5L", 256, 0, nil)
	a2 := func() any {
		__th_1 := a1
		return xaSbaS(
			"mz 6 0 0;l .Lq2n;ub 7 6 3 5;ub 8 6 0 2;ub 9 6 62 61;ai 10 31 0;ar 10 10 9;lw 11 10 0;ub 12 8 61 60;ar 12 12 7;ub 12 12 62 61;ai 10 31 256;ar 10 10 12;sw 11 10 0;ai 6 6 1;ci 6 64;bc lo .Lq2n",
			__th_1,
		)
	}()
	a3 := xaR5aFdctHoistedOnto(a2, ".Lq5M", 256, 0, true)
	return reverse(
		func() any {
			__th_1 := a3
			__th_2 := xaSbaS(
				"ub 1 1 61 60;ar 1 0 1;mz 6 0 0;mz 15 0 0;l .Lq2o;ub 7 6 62 61;ai 8 31 0;ar 8 8 7;lw 9 8 0;sb 9 9 0 31;ub 7 6 61 60;ar 8 4 7;lx 10 8 0;mz 11 0 0;ci 9 0;bc ge .Lq2p;sr 9 31 9;mz 11 1 0;l .Lq2p;ub 12 10 62 61;ar 9 9 12;ub 9 9 3 63;ar 12 5 12;lw 12 12 0;mul 9 9 12;ub 9 9 24 63;cz 11 .Lq2q;sr 9 31 9;l .Lq2q;ub 12 6 3 5;ub 13 6 0 2;ar 14 12 13;ci 14 7;bc gt .Lq2r;ai 7 14 1;mul 7 14 7;ub 7 7 1 63;ub 10 14 0 0;nz 10 .Lq2s;ar 7 7 13;b .Lqs;l .Lq2s;ar 7 7 12;b .Lqs;l .Lq2r;mz 7 14 0;sr 7 7 14;ai 8 7 1;ai 10 7 2;mul 8 8 10;ub 8 8 1 63;mz 7 64 0;sr 7 7 8;si 10 14 7;ub 8 14 0 0;nz 8 .Lq2t;sr 13 13 10;ar 7 7 13;b .Lqs;l .Lq2t;sr 12 12 10;ar 7 7 12;l .Lqs;ub 8 7 61 60;ar 8 1 8;sx 9 8 0;cz 9 .Lq04;cr 7 15;bc le .Lq04;mr 15 7;l .Lq04;ai 6 6 1;ci 6 64;bc lo .Lq2o;sx 15 0 0",
				__th_1,
			)
			__th_3 := xaR5aLdstD8(alSym("ldr-d"), 512, 0, __th_2)
			return xaSbaS("ai 31 31 576;mz 0 1 0;sx 31 28 224;ret", __th_3)
		}(),
	)
}

// Helper: apply signed saturating delta d (v20) to u8 vector reg r (via XOR 0x80 with v29): add when add-p, else sub.
// local
func xaR5aLpfApply(r any, d any, addP any, acc any) any {
	__th_1 := acc
	__th_2 := alCons([]any{alSym("v-eor"), alSym("b16"), r, r, 29}, __th_1)
	__th_3 := alCons(xaR4aR3(func() any { if alTruthy(addP) { return 1310723072 }; return 1310731264 }(), r, r, d), __th_2)
	return alCons([]any{alSym("v-eor"), alSym("b16"), r, r, 29}, __th_3)
}

// Helper: compute MB filter delta v20 = sqxtn/2(sshr.8h(a_nh_lo/hi (v18/v19) * fac + 63 (v21), 7)).
// local
func xaR5aLpfMbDelta(fac any, acc any) any {
	__th_1 := acc
	__th_2 := alCons([]any{alSym("movz"), 14, fac, 0}, __th_1)
	return xaSbaS(
		"q3 28 14;p1 20 18 28;p1 28 19 28;v-add h8 20 20 21;v-add h8 28 28 21;r2 1327039488 20 20;r2 1327039488 28 28;r2 237062144 20 20;r2 1310803968 20 28",
		__th_2,
	)
}

// Helper: transpose 8x8 u8 in v0..v7 in-place (uses v16..v23; leaves rows 0..7 in v0..v7 low 64 bits).
// local
func xaR5aLpfTr8x8(acc any) any {
	__th_1 := acc
	return xaSbaS(
		"r3 1308633088 16 0 1;r3 1308649472 17 0 1;r3 1308633088 18 2 3;r3 1308649472 19 2 3;r3 1308633088 20 4 5;r3 1308649472 21 4 5;r3 1308633088 22 6 7;r3 1308649472 23 6 7;r3 1312827392 0 16 18;r3 1312843776 2 16 18;r3 1312827392 1 17 19;r3 1312843776 3 17 19;r3 1312827392 4 20 22;r3 1312843776 6 20 22;r3 1312827392 5 21 23;r3 1312843776 7 21 23;p4 16 0 4;p5 20 0 4;p4 17 1 5;p5 21 1 5;p4 18 2 6;p5 22 2 6;p4 19 3 7;p5 23 3 7;v-mov 0 16;v-mov 1 17;v-mov 2 18;v-mov 3 19;v-mov 4 20;v-mov 5 21;v-mov 6 22;v-mov 7 23",
		__th_1,
	)
}

// Helper: zero upper 8 bytes of v25 (fmask) unconditionally when eight-only, else when x4 != 16.
// local
func xaR5aLpfMask8(eightOnly any, l8 any, acc any) any {
	if alTruthy(eightOnly) {
		return alCons(xaR4aR3(1321216000, 25, 25, 30), acc)
	} else {
		__th_1 := acc
		__th_2 := xaSbaS("ci 4 16", __th_1)
		__th_3 := alCons([]any{alSym("bcond"), "eq", l8}, __th_2)
		__th_4 := xaSbaS("r3 1321216000 25 25 30", __th_3)
		return alCons([]any{alSym("lbl"), l8}, __th_4)
	}
}

// Core NEON RFC 6386 VP8 normal filter on 16 (or 8) parallel lanes in v0..v7 (p3..q3).
// Inputs: x5=lim, x6=thresh2, x8=hev, x10=is_mb, x4=cnt. Sets x12=nonhev_any; jumps to lskip if fmask==0.
// local
func xaR5aLpfCore(pfx any, lskip any, eightOnly any, acc any) any {
	l8 := alCat(pfx, "_8")
	lin := alCat(pfx, "_in")
	ldone := alCat(pfx, "_dn")
	__th_1 := acc
	__th_2 := xaSbaS(
		"v-movi0 30;mz 14 128 0;q8 29 14;p3 16 2 3;p3 17 4 5;r3 1847616512 18 16 17;q8 28 8;r3 1847602176 24 18 28;v-cmeq b16 24 24 30;v-cmeq b16 28 30 30;e 24 24 28;p3 16 1 2;r3 1847616512 18 18 16;p3 16 5 6;r3 1847616512 18 18 16;p3 16 0 1;r3 1847616512 18 18 16;p3 16 6 7;r3 1847616512 18 18 16;q8 28 5;r3 1847602176 25 18 28;v-cmeq b16 25 25 30;p3 16 3 4;p3 17 2 5;ai 14 6 1;q3 28 14;q1 18 16;q1 19 17;r2 1326601216 18 18;v-add h8 18 18 19;r3 1314927616 20 28 18;q5 18 16;q5 19 17;r2 1326601216 18 18;v-add h8 18 18 19;r3 1314927616 21 28 18;r2 237062144 26 20;r2 1310803968 26 21;n 25 25 26",
		__th_1,
	)
	__th_3 := xaR5aLpfMask8(eightOnly, l8, __th_2)
	__th_4 := xaSbaS("r2 1848682496 28 25;v-umov-s 14 28 0", __th_3)
	__th_5 := alCons([]any{alSym("cbz"), 14, lskip}, __th_4)
	__th_6 := xaSbaS(
		"r3 1314921472 26 25 24;r2 1848682496 28 26;v-umov-s 12 28 0;e 18 2 29;e 19 5 29;r3 1310731264 20 18 19;r2 252224512 18 20;r2 1325966336 19 20;mz 14 3 0;q3 28 14;q1 16 4;q1 20 3;v-sub h8 16 16 20;p1 16 16 28;q5 17 4;q5 20 3;v-sub h8 17 17 20;p1 17 17 28;v-add h8 18 18 16;v-add h8 19 19 17;r2 237062144 27 18;r2 1310803968 27 19;n 27 27 25;mz 14 4 0;q8 28 14;r3 1310723072 22 27 28;r2 1326253056 22 22;mz 14 3 0;q8 28 14;r3 1310723072 23 27 28;r2 1326253056 23 23",
		__th_5,
	)
	__th_7 := alCons([]any{alSym("cbz"), 10, lin}, __th_6)
	__th_8 := xaSbaS(
		"r3 1314921472 26 27 24;r2 252224512 18 26;r2 1325966336 19 26;mz 14 63 0;q3 21 14",
		__th_7,
	)
	__th_9 := xaR5aLpfMbDelta(27, __th_8)
	__th_10 := xaSbaS("v-mov 28 24;v-bsl b16 28 23 20", __th_9)
	__th_11 := xaR5aLpfApply(3, 28, true, __th_10)
	__th_12 := xaSbaS("v-mov 28 24;v-bsl b16 28 22 20", __th_11)
	__th_13 := xaR5aLpfApply(4, 28, nil, __th_12)
	__th_14 := alCons([]any{alSym("cbz"), 12, ldone}, __th_13)
	__th_15 := xaR5aLpfMbDelta(18, __th_14)
	__th_16 := xaR5aLpfApply(2, 20, true, __th_15)
	__th_17 := xaR5aLpfApply(5, 20, nil, __th_16)
	__th_18 := xaR5aLpfMbDelta(9, __th_17)
	__th_19 := xaR5aLpfApply(1, 20, true, __th_18)
	__th_20 := xaR5aLpfApply(6, 20, nil, __th_19)
	__th_21 := alCons([]any{alSym("b"), ldone}, __th_20)
	__th_22 := alCons([]any{alSym("lbl"), lin}, __th_21)
	__th_23 := xaSbaS(
		"r2 237062144 27 16;r2 1310803968 27 17;n 27 27 26;mz 14 4 0;q8 28 14;r3 1310723072 20 27 28;r2 1326253056 20 20;mz 14 3 0;q8 28 14;r3 1310723072 21 27 28;r2 1326253056 21 21;v-mov 28 24;v-bsl b16 28 23 21",
		__th_22,
	)
	__th_24 := xaR5aLpfApply(3, 28, true, __th_23)
	__th_25 := xaSbaS("v-mov 28 24;v-bsl b16 28 22 20", __th_24)
	__th_26 := xaR5aLpfApply(4, 28, nil, __th_25)
	__th_27 := alCons([]any{alSym("cbz"), 12, ldone}, __th_26)
	__th_28 := xaSbaS(
		"mz 14 1 0;q3 28 14;r2 252224512 18 20;r2 1325966336 19 20;v-add h8 18 18 28;v-add h8 19 19 28;r2 1327432704 18 18;r2 1327432704 19 19;r2 237062144 20 18;r2 1310803968 20 19",
		__th_27,
	)
	__th_29 := xaR5aLpfApply(2, 20, true, __th_28)
	__th_30 := xaR5aLpfApply(5, 20, nil, __th_29)
	return alCons([]any{alSym("lbl"), ldone}, __th_30)
}

// Store 8 transposed V-chunk rows from v0..v7 into [x7 + r*x2]: kind 0=all-HEV (2B), 1=Inner (4B), 2=MB (6B).
// local
func xaR5aLpfVstLoop(r any, kind any, acc any) any {
	if (r >= 8) {
		return acc
	} else {
		a0 := alCons(xaR4aR2(1309162496, 14, r), acc)
		return xaR5aLpfVstLoop(
			(r + 1),
			kind,
			func() any {
				if (kind == 0) {
					__th_1 := a0
					return xaSbaS("ub 14 14 24 63;si 13 7 1;str-h 14 13 0;ar 7 7 2", __th_1)
				} else if (kind == 1) {
					__th_1 := a0
					return xaSbaS("ub 14 14 16 63;si 13 7 2;sw 14 13 0;ar 7 7 2", __th_1)
				} else {
					__th_1 := a0
					return xaSbaS(
						"ub 14 14 8 63;si 13 7 3;sw 14 13 0;ub 14 14 32 63;ai 13 7 1;str-h 14 13 0;ar 7 7 2",
						__th_1,
					)
				}
			}(),
		)
	}
}

// Emit `rt_r5_vp8_lpf_hw(x0=mcm, x1=dp, x2=stride, x3=blh) -> x0=cnt` (VP8-only leaf: single-MB LPF + LPF-plane + P0!).
// local
func xaR5aVp8LpfIr(lbl any) any {
	return reverse(
		func() any {
			__th_1 := []any{[]any{alSym("lbl"), lbl}}
			__th_2 := xaSbaS(
				"ub 15 0 16 19;nz 15 .Lq2u;l .Lq5N;ub 4 0 4 11;ub 5 3 8 15;ub 6 3 16 23;ub 6 6 63 62;ai 6 6 1;ub 8 3 0 7;ub 0 0 0 3;mz 10 0 0;ci 0 2;bc hs .Lq2v;mz 10 1 0;l .Lq2v;ub 9 0 0 0;nz 9 .Lq05;sr 7 1 2;sr 7 7 2;sr 7 7 2;sr 7 7 2;ci 4 16;bc ne .Lq2w;lq 0 7 0;ar 7 7 2;lq 1 7 0;ar 7 7 2;lq 2 7 0;ar 7 7 2;lq 3 7 0;ar 7 7 2;lq 4 7 0;ar 7 7 2;lq 5 7 0;ar 7 7 2;lq 6 7 0;ar 7 7 2;lq 7 7 0;b .Lq2x;l .Lq2w;q4 0 7;ar 7 7 2;q4 1 7;ar 7 7 2;q4 2 7;ar 7 7 2;q4 3 7;ar 7 7 2;q4 4 7;ar 7 7 2;q4 5 7;ar 7 7 2;q4 6 7;ar 7 7 2;q4 7 7;l .Lq2x",
				__th_1,
			)
			__th_3 := xaR5aLpfCore(".Lq5O", ".Lq6", nil, __th_2)
			__th_4 := xaSbaS(
				"sr 7 1 2;sr 7 7 2;sr 7 7 2;ci 4 16;bc ne .Lq2y;cz 12 .Lq2z;cz 10 .Lq2A;sq 1 7 0;l .Lq2A;ar 7 7 2;sq 2 7 0;ar 7 7 2;sq 3 7 0;ar 7 7 2;sq 4 7 0;ar 7 7 2;sq 5 7 0;cz 10 .Lq6;ar 7 7 2;sq 6 7 0;b .Lq6;l .Lq2z;ar 7 7 2;ar 7 7 2;sq 3 7 0;ar 7 7 2;sq 4 7 0;b .Lq6;l .Lq2y;cz 12 .Lq2B;cz 10 .Lq2C;qf 1 7;l .Lq2C;ar 7 7 2;qf 2 7;ar 7 7 2;qf 3 7;ar 7 7 2;qf 4 7;ar 7 7 2;qf 5 7;cz 10 .Lq6;ar 7 7 2;qf 6 7;b .Lq6;l .Lq2B;ar 7 7 2;ar 7 7 2;qf 3 7;ar 7 7 2;qf 4 7;b .Lq6;l .Lq05;ub 11 4 3 63;l .Lq2D;si 7 1 4;q4 0 7;ar 7 7 2;q4 1 7;ar 7 7 2;q4 2 7;ar 7 7 2;q4 3 7;ar 7 7 2;q4 4 7;ar 7 7 2;q4 5 7;ar 7 7 2;q4 6 7;ar 7 7 2;q4 7 7",
				__th_3,
			)
			__th_5 := xaR5aLpfTr8x8(__th_4)
			__th_6 := xaR5aLpfCore(".Lq05", ".Lqt", true, __th_5)
			__th_7 := xaR5aLpfTr8x8(__th_6)
			__th_8 := xaSbaS("mr 7 1;cz 12 .Lq2E;cz 10 .Lq2F", __th_7)
			__th_9 := xaR5aLpfVstLoop(0, 2, __th_8)
			__th_10 := xaSbaS("b .Lqt;l .Lq2F", __th_9)
			__th_11 := xaR5aLpfVstLoop(0, 1, __th_10)
			__th_12 := xaSbaS("b .Lqt;l .Lq2E", __th_11)
			__th_13 := xaR5aLpfVstLoop(0, 0, __th_12)
			__th_14 := xaSbaS(
				"l .Lqt;si 11 11 1;cz 11 .Lq6;ub 14 2 61 60;ar 1 1 14;b .Lq2D;l .Lq6;mr 0 4;sx 31 28 224;ret;l .Lq2u;ci 15 1;bc eq .Lr5a_vp8_res;ci 15 9;bc eq .Lr5a_vp8_p0;ci 15 11;bc eq .Lr5a_vp8_lpfp;mz 0 0 0;b .Lr5l_exit",
				__th_13,
			)
			__th_15 := xaR5aVp8ResOnto(__th_14)
			__th_16 := xaR5aVp8P0RowOnto(__th_15)
			__th_17 := xaR5aVp8LpfPlaneOnto(__th_16)
			return xaSbaS("l .Lr5l_exit;sx 31 28 224;ret", __th_17)
		}(),
	)
}

// Load access width in bytes for simple GPR loads usable as gap-1 `x16 -> x17` middle ops, or 0.
// local
func xaBeA64G1LoadSz(op any) any {
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("ldr-x"), alSym("ldur-x"):
		return 8
	case alSym("ldr-w"), alSym("ldur-w"), alSym("ldrsw-x"), alSym("ldursw-x"):
		return 4
	case alSym("ldr-h"), alSym("ldur-h"), alSym("ldrsh-x"), alSym("ldursh-x"):
		return 2
	case alSym("ldr-b"), alSym("ldur-b"), alSym("ldrsb-x"), alSym("ldursb-x"):
		return 1
	default:
		return 0
	}
}

// True when `ins` is a safe middle op writing `x16` that can be retargeted to `x17` and hoisted across `(str/stur 16 B o0)`.
// local
func xaBeA64G1X16MidOkP(ins any, b any, o0 any) any {
	op := alHead(ins)
	if (!(alEqual(nth(1, ins), 16))) {
		return nil
	} else {
		ud := xaBeA64PeepLiveUd(ins, 0, 0, nil)
		use := (ud & 536870911)
		if (!((use & 131072) == 0)) {
			return nil
		} else {
			lsz := xaBeA64G1LoadSz(op)
			if (lsz > 0) {
				lb := nth(2, ins)
				lo := nth(3, ins)
				return (((lb == 29) && (b == 28)) ||
					((lb == 28) && (b == 29)) ||
					((lb == b) && ((alWrap((lo + lsz)) <= o0) || (alWrap((o0 + 8)) <= lo))))
			} else if alTruthy(func() any {
				__xar_case_k := op
				switch __xar_case_k {
				case alSym("movz"), alSym("movn"), alSym("mov-rr"), alSym("add-i"), alSym("sub-i"), alSym("add-i12"), alSym("sub-i12"), alSym("add-r"), alSym("sub-r"), alSym("and-r"), alSym("bic-r"), alSym("orr-r"), alSym("eor-r"), alSym("orn-r"), alSym("and-bm"), alSym("and-bm0"), alSym("orr-bm"), alSym("orr-bm0"), alSym("eor-bm"), alSym("eor-bm0"), alSym("ubfm"), alSym("sbfm"), alSym("neg-r"), alSym("mvn-r"), alSym("mul"), alSym("madd"), alSym("msub"), alSym("lslv"), alSym("lsrv"), alSym("asrv"), alSym("ror-i32"), alSym("ror-i64"), alSym("adr-lbl"), alSym("adr-lbl-add"), alSym("adr-ldr-x"):
					return true
				default:
					return nil
				}
			}()) {
				return true
			} else {
				return nil
			}
		}
	}
}

// Pair `(str/stur r0 B o0); mid; (str/stur r2 B o2)` via either gap-1 `x16 -> x17` rename or pure-op hoist, or nil.
func xaBeA64PairGap1Store(xs any, x17Ok any) any {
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
			(!(alTruthy(nth(1, m0)))) &&
			(!(alTruthy(nth(1, m2)))) &&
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
			okAlign := alAnd(alOr(fwd, func() any { return rev }), func() any { return ((lo & 7) == 0) })
			q := func() any { if alTruthy(okAlign) { return alDiv(lo, 8) }; return 999 }()
			okBase := alAnd(
				okAlign,
				func() any {
					return ((q >= -64) &&
						(q <= 63) &&
						(!(b == 16)) &&
						(!(b == 17)) &&
						((!(b == 28)) || (lo >= 232)) &&
						(!((b == 29) && (lo >= -16) && (lo <= 8))))
				},
			)
			if (!alTruthy(okBase)) {
				return nil
			} else if ((r0 == 16) &&
				(r2 == 16) &&
				alTruthy(xaBeA64G1X16MidOkP(i1, b, o0)) &&
				((alTruthy(x17Ok) && alTruthy(xaBeA64PeepGprDeadInP(tail, 17, 24))) ||
					(pairp(tail) && alTruthy(xaBeA64PeepGprDeadInP(tail, 17, 24)))) &&
				alTruthy(xaBeA64PeepGprDeadInP(tail, 16, 24))) {
				i1n := alCons(alHead(i1), alCons(17, alTail(alTail(i1))))
				rlo := func() any { if alTruthy(fwd) { return 16 }; return 17 }()
				rhi := func() any { if alTruthy(fwd) { return 17 }; return 16 }()
				return alCons(tail, []any{i1n, []any{alSym("stp-off"), rlo, rhi, b, q}})
			} else if ((!(r0 == r2)) &&
				(r2 < 29) &&
				(!(r2 == b)) &&
				alEqual(nth(1, i1), r2) &&
				(alTruthy(xaBeA64PeepPureRegMidP(i1)) ||
					alTruthy(func() any {
						lsz := xaBeA64G1LoadSz(alHead(i1))
						return alAnd(
							(lsz > 0),
							func() any {
								return func() any {
									lb := nth(2, i1)
									lo1 := nth(3, i1)
									return (((lb == 29) && (b == 28)) ||
										((lb == 28) && (b == 29)) ||
										((lb == b) && ((alWrap((lo1 + lsz)) <= o0) || (alWrap((o0 + 8)) <= lo1))))
								}()
							},
						)
					}()))) {
				rlo := func() any { if alTruthy(fwd) { return r0 }; return r2 }()
				rhi := func() any { if alTruthy(fwd) { return r2 }; return r0 }()
				return alCons(tail, []any{i1, []any{alSym("stp-off"), rlo, rhi, b, q}})
			} else if ((b == 29) &&
				alEq(alHead(i1), alSym("ldp-off")) &&
				(nth(3, i1) == 29) &&
				alTruthy(func() any {
					ra := nth(1, i1)
					rb := nth(2, i1)
					lo1 := alWrap((nth(4, i1) * 8))
					return ((!(ra == 29)) &&
						(!(rb == 29)) &&
						(!(ra == r2)) &&
						(!(rb == r2)) &&
						((alWrap((lo1 + 16)) <= lo) || (alWrap((lo + 16)) <= lo1)))
				}())) {
				rlo := func() any { if alTruthy(fwd) { return r0 }; return r2 }()
				rhi := func() any { if alTruthy(fwd) { return r2 }; return r0 }()
				return alCons(tail, []any{[]any{alSym("stp-off"), rlo, rhi, 29, q}, i1})
			} else {
				return nil
			}
		}
	}
}

// Adjacent + safe-slot gap-1 `ldp`/`stp` pairing pass run after `post-peep` to fuse newly exposed `xzr`, spill-reload, and CSE-cleared pairs.
// local
func xaBeA64PpRePairLoop(xs any, fpOnly any, safeMin any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else if (alTail(xs) == nil) {
		return reverse(alCons(alHead(xs), acc))
	} else {
		i0 := alHead(xs)
		i1 := alHead(alTail(xs))
		m0 := func() any { if alTruthy(fpOnly) { return xaBeA64PeepMemInfo(i0) }; return nil }()
		p := func() any { if (alTruthy(fpOnly) && ((m0 == nil) || (!(nth(3, m0) == 29)))) { return nil }; return xaBeA64PeepTryPairLdst(i0, i1) }()
		if (!(p == nil)) {
			return xaBeA64PpRePairLoop(alTail(alTail(xs)), fpOnly, safeMin, alCons(p, acc))
		} else {
			g1 := func() any {
				if (alTail(alTail(xs)) == nil) {
					return nil
				} else {
					return alOr(
						func() any { if alTruthy(fpOnly) { return nil }; return xaBeA64PpGap1Safe(xs, safeMin) }(),
						func() any {
							return xaBeA64PpGap1Load(xs, fpOnly, safeMin)
						},
					)
				}
			}()
			if (!(g1 == nil)) {
				return xaBeA64PpRePairLoop(alHead(g1), fpOnly, safeMin, xaRevPrepend(alTail(g1), acc))
			} else {
				return xaBeA64PpRePairLoop(alTail(xs), fpOnly, safeMin, alCons(i0, acc))
			}
		}
	}
}

// Safe gap-1 store pairing after `post-peep`: either middle op loads a private `[x29, safe-min..-16]` slot while
// storing to heap `b != 29`, OR stores target private `[x29, safe-min..-16]` slots while middle op loads heap `lb < 29`.
// local
func xaBeA64PpGap1Safe(xs any, safeMin any) any {
	i0 := nth(0, xs)
	i1 := nth(1, xs)
	i2 := nth(2, xs)
	tail := alTail(alTail(alTail(xs)))
	m0 := xaBeA64PeepMemInfo(i0)
	m2 := xaBeA64PeepMemInfo(i2)
	lsz := xaBeA64G1LoadSz(alHead(i1))
	if (!((!(m0 == nil)) &&
		(!(m2 == nil)) &&
		(lsz > 0) &&
		alEq(nth(0, m0), alSym("x")) &&
		alEq(nth(0, m2), alSym("x")) &&
		(!(alTruthy(nth(1, m0)))) &&
		(!(alTruthy(nth(1, m2)))) &&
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
		okAlign := alAnd(alOr(fwd, func() any { return rev }), func() any { return ((lo & 7) == 0) })
		q := func() any { if alTruthy(okAlign) { return alDiv(lo, 8) }; return 999 }()
		lb := nth(2, i1)
		lo1 := nth(3, i1)
		disjA := ((b < 29) && (lb == 29) && (lo1 >= safeMin) && (lo1 < -8) && ((!(b == 28)) || (lo >= 232)))
		disjB := ((b == 29) && (lo >= safeMin) && (lo < -16) && (lb < 29) && (!(lb == 16)) && (!(lb == 17)))
		okBase := alAnd(
			okAlign,
			func() any {
				return alAnd(
					(q >= -64),
					func() any {
						return alAnd(
							(q <= 63),
							func() any {
								return alAnd(
									(!(b == 16)),
									func() any {
										return alAnd((!(b == 17)), func() any { return alOr(disjA, func() any { return disjB }) })
									},
								)
							},
						)
					},
				)
			},
		)
		if (!alTruthy(okBase)) {
			return nil
		} else if ((r0 == 16) &&
			(r2 == 16) &&
			alEqual(nth(1, i1), 16) &&
			(!(lb == 17)) &&
			pairp(tail) &&
			alTruthy(xaBeA64PeepGprDeadInP(tail, 17, 24)) &&
			alTruthy(xaBeA64PeepGprDeadInP(tail, 16, 24))) {
			i1n := alCons(alHead(i1), alCons(17, alTail(alTail(i1))))
			rlo := func() any { if alTruthy(fwd) { return 16 }; return 17 }()
			rhi := func() any { if alTruthy(fwd) { return 17 }; return 16 }()
			return alCons(tail, []any{i1n, []any{alSym("stp-off"), rlo, rhi, b, q}})
		} else if ((!(r0 == r2)) && (r2 < 29) && (!(r2 == b)) && alEqual(nth(1, i1), r2)) {
			rlo := func() any { if alTruthy(fwd) { return r0 }; return r2 }()
			rhi := func() any { if alTruthy(fwd) { return r2 }; return r0 }()
			return alCons(tail, []any{i1, []any{alSym("stp-off"), rlo, rhi, b, q}})
		} else {
			return nil
		}
	}
}

// Run lightweight adjacent + safe-slot gap-1 `ldp`/`stp` pairing after `post-peep` rules.
func xaBeA64PpRePair(xs any, fpOnly any, safeMin any) any {
	return xaBeA64PpRePairLoop(xs, fpOnly, safeMin, nil)
}

// True when opcode `op` is a pure single-GPR-def whose operand 1 can be retargeted to an immediately following `mov-rr`.
// local
func xaBeA64PpRetgtOkOpP(op any) any {
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("movz"), alSym("movn"), alSym("add-i"), alSym("add-i12"), alSym("sub-i"), alSym("sub-i12"), alSym("add-r"), alSym("sub-r"), alSym("add-r-lsl"), alSym("add-r-lsr"), alSym("add-r-asr"), alSym("sub-r-lsl"), alSym("sub-r-lsr"), alSym("sub-r-asr"), alSym("and-r"), alSym("bic-r"), alSym("orr-r"), alSym("eor-r"), alSym("orn-r"), alSym("and-r-lsl"), alSym("and-r-lsr"), alSym("and-r-asr"), alSym("orr-r-lsl"), alSym("orr-r-lsr"), alSym("orr-r-asr"), alSym("eor-r-lsl"), alSym("eor-r-lsr"), alSym("eor-r-asr"), alSym("mul"), alSym("smulh"), alSym("umulh"), alSym("sdiv"), alSym("udiv"), alSym("udiv32"), alSym("madd"), alSym("msub"), alSym("and-bm"), alSym("and-bm0"), alSym("orr-bm"), alSym("orr-bm0"), alSym("eor-bm"), alSym("eor-bm0"), alSym("lslv"), alSym("lsrv"), alSym("asrv"), alSym("rorv"), alSym("rorv32"), alSym("ror-i32"), alSym("ror-i64"), alSym("ubfm"), alSym("sbfm"), alSym("rbit"), alSym("clz"), alSym("rev"), alSym("rev32"), alSym("neg-r"), alSym("mvn-r"), alSym("cset"), alSym("csel"), alSym("csinc"), alSym("csinv"), alSym("csneg"), alSym("adr-lbl"), alSym("adr-lbl-add"), alSym("fmov-xd"), alSym("fmov-xs"), alSym("fcvtzs-xd"), alSym("v-umov-b"), alSym("v-umov-h"), alSym("v-umov-s"), alSym("v-umov-d"), alSym("v-smov-b"), alSym("v-smov-h"), alSym("v-smov-s"), alSym("ldr-x"), alSym("ldur-x"), alSym("ldr-w"), alSym("ldur-w"), alSym("ldrsw-x"), alSym("ldursw-x"), alSym("ldr-h"), alSym("ldur-h"), alSym("ldrsh-x"), alSym("ldursh-x"), alSym("ldr-b"), alSym("ldur-b"), alSym("ldrsb-x"), alSym("ldursb-x"), alSym("ldr-rx"), alSym("ldr-rw"), alSym("ldrsw-rx"), alSym("ldr-rh"), alSym("ldrsh-rx"), alSym("ldr-rb"), alSym("ldrsb-rx"):
		return true
	default:
		return nil
	}
}

// Fold `(orr-bm/orr-bm0 r 31 immr imms)` + `(and-r/orr-r/eor-r/tst-r ...)` using `r` into 1-insn `*-bm`/`*-bm0`.
// local
func xaBeA64PpFoldBm(ins any, i1 any, tail any, lblM any, linM any, callUseM any, singleRetP any, rawMvP any) any {
	op := alHead(ins)
	r := nth(1, ins)
	immr := nth(3, ins)
	imms := nth(4, ins)
	bm0 := alEq(op, alSym("orr-bm0"))
	op1 := alHead(i1)
	if ((alEq(op1, alSym("and-r")) || alEq(op1, alSym("orr-r")) || alEq(op1, alSym("eor-r"))) &&
		(nth(1, i1) < 31) &&
		(nth(2, i1) < 31) &&
		(nth(3, i1) < 31)) {
		d := nth(1, i1)
		a := nth(2, i1)
		b := nth(3, i1)
		other := func() any {
			if ((b == r) && (!(a == r))) {
				return a
			} else if ((a == r) && (!(b == r))) {
				return b
			} else {
				return -1
			}
		}()
		if ((other >= 0) &&
			((d == r) ||
				alTruthy(xaBeA64PpDeadAfterP(r, tail, lblM, linM, callUseM, singleRetP, singleRetP, rawMvP, 32)))) {
			nop := func() any {
				__xar_case_k := op1
				switch __xar_case_k {
				case alSym("and-r"):
					if alTruthy(bm0) {
						return alSym("and-bm0")
					} else {
						return alSym("and-bm")
					}
				case alSym("orr-r"):
					if alTruthy(bm0) {
						return alSym("orr-bm0")
					} else {
						return alSym("orr-bm")
					}
				default:
					if alTruthy(bm0) {
						return alSym("eor-bm0")
					} else {
						return alSym("eor-bm")
					}
				}
			}()
			return alCons([]any{nop, d, other, immr, imms}, tail)
		} else {
			return nil
		}
	} else if (alEq(op1, alSym("tst-r")) && (nth(1, i1) < 31) && (nth(2, i1) < 31)) {
		a := nth(1, i1)
		b := nth(2, i1)
		other := func() any {
			if ((b == r) && (!(a == r))) {
				return a
			} else if ((a == r) && (!(b == r))) {
				return b
			} else {
				return -1
			}
		}()
		if ((other >= 0) &&
			alTruthy(xaBeA64PpDeadAfterP(r, tail, lblM, linM, callUseM, singleRetP, singleRetP, rawMvP, 32))) {
			return alCons([]any{
				func() any { if alTruthy(bm0) { return alSym("tst-bm0") }; return alSym("tst-bm") }(),
				other,
				immr,
				imms,
			}, tail)
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Fold CFG-dead `ubfm`/`sbfm` shift + ALU/cmp/tst/`and-bm`/`sbfm` or 3-insn `lsr+lsl+orr` -> `ror-i64`.
// local
func xaBeA64PpFoldShift(ins any, i1 any, tail any, lblM any, linM any, callUseM any, singleRetP any, rawMvP any) any {
	d := nth(1, ins)
	rn := nth(2, ins)
	op1 := alHead(i1)
	sk := xaBeA64PeepShiftKind(ins)
	if ((sk == nil) || (!(rn < 31)) || (!(d < 31))) {
		return nil
	} else if (alEq(alHead(ins), alSym("ubfm")) &&
		alEq(op1, alSym("ubfm")) &&
		pairp(tail) &&
		alEq(alHead(alHead(tail)), alSym("orr-r")) &&
		(nth(2, i1) == rn) &&
		(!(d == rn)) &&
		(!(nth(1, i1) == rn)) &&
		(!(d == nth(1, i1)))) {
		t2 := nth(1, i1)
		i2 := alHead(tail)
		tail2 := alTail(tail)
		dst := nth(1, i2)
		a := nth(2, i2)
		b := nth(3, i2)
		s := func() any {
			if ((nth(4, ins) == 63) &&
				(nth(3, ins) > 0) &&
				(nth(3, i1) == nth(3, ins)) &&
				(nth(4, i1) == alWrap((nth(3, ins) - 1)))) {
				return nth(3, ins)
			} else if ((nth(4, i1) == 63) &&
				(nth(3, i1) > 0) &&
				(nth(3, ins) == nth(3, i1)) &&
				(nth(4, ins) == alWrap((nth(3, i1) - 1)))) {
				return nth(3, i1)
			} else {
				return 0
			}
		}()
		if ((s > 0) &&
			(dst < 31) &&
			(((a == d) && (b == t2)) || ((a == t2) && (b == d))) &&
			((dst == d) ||
				alTruthy(xaBeA64PpDeadAfterP(d, tail2, lblM, linM, callUseM, singleRetP, singleRetP, rawMvP, 32))) &&
			((dst == t2) ||
				alTruthy(xaBeA64PpDeadAfterP(t2, tail2, lblM, linM, callUseM, singleRetP, singleRetP, rawMvP, 32)))) {
			return alCons([]any{alSym("ror-i64"), dst, rn, s}, tail2)
		} else {
			return nil
		}
	} else if ((alEq(alHead(sk), alSym("lsr")) || alEq(alHead(sk), alSym("asr"))) &&
		alEq(op1, alSym("and-bm")) &&
		alEqual(nth(2, i1), d) &&
		alEqual(nth(3, i1), 0) &&
		(alWrap((alTail(sk) + nth(4, i1))) <= 63) &&
		(nth(1, i1) < 31) &&
		(alEqual(nth(1, i1), d) ||
			alTruthy(xaBeA64PpDeadAfterP(d, tail, lblM, linM, callUseM, singleRetP, singleRetP, rawMvP, 32)))) {
		return alCons([]any{alSym("ubfm"), nth(1, i1), rn, alTail(sk), alWrap((alTail(sk) + nth(4, i1)))}, tail)
	} else if (alEq(alHead(sk), alSym("asr")) &&
		alEq(op1, alSym("sbfm")) &&
		alEqual(nth(2, i1), d) &&
		alEqual(nth(3, i1), 0) &&
		(alWrap((alTail(sk) + nth(4, i1))) <= 63) &&
		(nth(1, i1) < 31) &&
		(alEqual(nth(1, i1), d) ||
			alTruthy(xaBeA64PpDeadAfterP(d, tail, lblM, linM, callUseM, singleRetP, singleRetP, rawMvP, 32)))) {
		return alCons([]any{alSym("sbfm"), nth(1, i1), rn, alTail(sk), alWrap((alTail(sk) + nth(4, i1)))}, tail)
	} else if (alEq(op1, alSym("cmp-r")) &&
		alEqual(nth(2, i1), d) &&
		(!(alEqual(nth(1, i1), d))) &&
		(nth(1, i1) < 31) &&
		alTruthy(xaBeA64PpDeadAfterP(d, tail, lblM, linM, callUseM, singleRetP, singleRetP, rawMvP, 32))) {
		return alCons([]any{
			func() any {
				__xar_case_k := alHead(sk)
				switch __xar_case_k {
				case alSym("lsl"):
					return alSym("cmp-r-lsl")
				case alSym("lsr"):
					return alSym("cmp-r-lsr")
				default:
					return alSym("cmp-r-asr")
				}
			}(),
			nth(1, i1),
			rn,
			alTail(sk),
		}, tail)
	} else if (alEq(op1, alSym("tst-r")) &&
		alTruthy(xaBeA64PpDeadAfterP(d, tail, lblM, linM, callUseM, singleRetP, singleRetP, rawMvP, 32))) {
		a := nth(1, i1)
		b := nth(2, i1)
		top := func() any {
			__xar_case_k := alHead(sk)
			switch __xar_case_k {
			case alSym("lsl"):
				return alSym("tst-r-lsl")
			case alSym("lsr"):
				return alSym("tst-r-lsr")
			default:
				return alSym("tst-r-asr")
			}
		}()
		if (alEqual(b, d) && (!(alEqual(a, d))) && (a < 31)) {
			return alCons([]any{top, a, rn, alTail(sk)}, tail)
		} else if (alEqual(a, d) && (!(alEqual(b, d))) && (b < 31)) {
			return alCons([]any{top, b, rn, alTail(sk)}, tail)
		} else {
			return nil
		}
	} else {
		mop := xaBeA64PeepShOp(op1, alHead(sk))
		if ((mop == nil) ||
			(!(nth(1, i1) < 31)) ||
			(!(alEqual(nth(1, i1), d) ||
				alTruthy(xaBeA64PpDeadAfterP(d, tail, lblM, linM, callUseM, singleRetP, singleRetP, rawMvP, 32))))) {
			return nil
		} else {
			dst := nth(1, i1)
			a := nth(2, i1)
			b := nth(3, i1)
			if (alEqual(b, d) && (!(alEqual(a, d))) && (a < 31)) {
				return alCons([]any{mop, dst, a, rn, alTail(sk)}, tail)
			} else if ((!(alEq(op1, alSym("sub-r")))) && alEqual(a, d) && (!(alEqual(b, d))) && (b < 31)) {
				return alCons([]any{mop, dst, b, rn, alTail(sk)}, tail)
			} else {
				return nil
			}
		}
	}
}

// True when `ins` is a pure non-flag-touching op safe to cross for `cset r cc; <1..3 ops>; cmp-i r 0; csel`.
// local
func xaBeA64PpNoflagMidP(ins any, r any) any {
	op := alHead(ins)
	return alAnd(
		func() any {
			__xar_case_k := op
			switch __xar_case_k {
			case alSym("ldr-x"), alSym("ldur-x"), alSym("ldr-w"), alSym("ldur-w"), alSym("ldrsw-x"), alSym("ldursw-x"), alSym("ldr-h"), alSym("ldur-h"), alSym("ldrsh-x"), alSym("ldursh-x"), alSym("ldr-b"), alSym("ldur-b"), alSym("ldrsb-x"), alSym("ldursb-x"), alSym("ldr-d"), alSym("ldur-d"), alSym("ldr-s"), alSym("ldur-s"), alSym("ldr-q"), alSym("ldur-q"), alSym("movz"), alSym("movn"), alSym("movk"), alSym("mov-rr"), alSym("orr-bm"), alSym("orr-bm0"), alSym("and-bm"), alSym("and-bm0"), alSym("eor-bm"), alSym("eor-bm0"), alSym("add-i"), alSym("sub-i"), alSym("add-i12"), alSym("sub-i12"), alSym("add-r"), alSym("sub-r"), alSym("ubfm"), alSym("sbfm"), alSym("neg-r"), alSym("mvn-r"):
				return true
			default:
				return nil
			}
		}(),
		func() any {
			return func() any {
				ud := xaBeA64PeepLiveUd(ins, 0, 0, nil)
				rb := alWrap(alShl(1, r))
				return (((ud & rb) == 0) &&
					((alShr(ud, 29) & rb) == 0) &&
					(!(alEq(op, alSym("movk")) && alEqual(nth(1, ins), r))))
			}()
		},
	)
}

// Scan across 1..3 flag-preserving ops after `(cset r cc)` for `(cmp-i r 0); (csel dst a b ne/eq)`, returning `(out-xs . tail)` or nil.
// local
func xaBeA64PpFoldCsetGap(r any, cc any, xs any, mids any, rem int64, lblM any, linM any, flagM any, callUseM any, singleRetP any, rawMvP any) any {
	if ((xs == nil) || (alTail(xs) == nil)) {
		return nil
	} else {
		i0 := alHead(xs)
		i1 := alHead(alTail(xs))
		tail := alTail(alTail(xs))
		if (pairp(mids) &&
			alEq(alHead(i0), alSym("cmp-i")) &&
			alEqual(nth(1, i0), r) &&
			alEqual(nth(2, i0), 0) &&
			alEq(alHead(i1), alSym("csel")) &&
			(!(alEqual(nth(2, i1), r))) &&
			(!(alEqual(nth(3, i1), r))) &&
			(alEqual(nth(4, i1), "ne") || alEqual(nth(4, i1), "eq") || alEqual(nth(4, i1), "e")) &&
			(alEqual(nth(1, i1), r) ||
				alTruthy(xaBeA64PpDeadAfterP(r, tail, lblM, linM, callUseM, singleRetP, singleRetP, rawMvP, 32))) &&
			(!(flagM == nil)) &&
			alTruthy(xaBeA64PeepFlagsDeadNextP(tail, flagM, 16))) {
			eff := func() any { if alEqual(nth(4, i1), "ne") { return cc }; return xaBeA64InvertCc(cc) }()
			return alCons(xaAppendFast(
				reverse(mids),
				[]any{[]any{alSym("csel"), nth(1, i1), nth(2, i1), nth(3, i1), eff}},
			), tail)
		} else if ((rem > 0) && alTruthy(xaBeA64PpNoflagMidP(i0, r))) {
			return xaBeA64PpFoldCsetGap(
				r,
				cc,
				alTail(xs),
				alCons(i0, mids),
				alWrap((rem - 1)),
				lblM,
				linM,
				flagM,
				callUseM,
				singleRetP,
				rawMvP,
			)
		} else {
			return nil
		}
	}
}

// Public entry to `xa-be-a64-pp-fold-shift` for gap-1 shift fusion in `xa_be_a64_media_leaf.aln`.
func xaBeA64PpFoldShiftPub(ins any, i1 any, tail any, lblM any, linM any, callUseM any, singleRetP any, rawMvP any) any {
	return xaBeA64PpFoldShift(ins, i1, tail, lblM, linM, callUseM, singleRetP, rawMvP)
}

// Fold `(mov-rr r s)` into immediately following register-offset load/store `(ldr/str-r* rt rn rm sbit)`.
// local
func xaBeA64PpFoldMovLdrx(r any, s any, i1 any, tail any, lblM any, linM any, callUseM any, singleRetP any, rawMvP any) any {
	return xaBeA64PpFoldMovMemrx(r, s, i1, tail, lblM, linM, callUseM, singleRetP, rawMvP)
}

// CFG-liveness post-peephole extension: bitmask fold, shift-ALU/ubfx/sbfx/ror, mul->madd/msub, tst->tbz/tbnz, mov retarget/ldrx.
func xaBeA64PpExtRule(ins any, r1 any, lblM any, linM any, flagM any, callUseM any, singleRetP any, rawMvP any) any {
	if (r1 == nil) {
		return nil
	} else {
		op := alHead(ins)
		i1 := alHead(r1)
		tail := alTail(r1)
		if ((alEq(op, alSym("orr-bm")) || alEq(op, alSym("orr-bm0"))) &&
			alEqual(nth(2, ins), 31) &&
			(nth(1, ins) < 31) &&
			(!(xaBeA64PpFoldBm(ins, i1, tail, lblM, linM, callUseM, singleRetP, rawMvP) == nil))) {
			return xaBeA64PpFoldBm(ins, i1, tail, lblM, linM, callUseM, singleRetP, rawMvP)
		} else if ((alEq(op, alSym("ubfm")) || alEq(op, alSym("sbfm"))) &&
			(!(xaBeA64PpFoldShift(ins, i1, tail, lblM, linM, callUseM, singleRetP, rawMvP) == nil))) {
			return xaBeA64PpFoldShift(ins, i1, tail, lblM, linM, callUseM, singleRetP, rawMvP)
		} else if (alEq(op, alSym("mul")) &&
			(alEq(alHead(i1), alSym("add-r")) || alEq(alHead(i1), alSym("sub-r"))) &&
			(nth(1, ins) < 31) &&
			(nth(2, ins) < 31) &&
			(nth(3, ins) < 31) &&
			(nth(1, i1) < 31) &&
			(nth(2, i1) < 31) &&
			(nth(3, i1) < 31) &&
			(alEqual(nth(1, i1), nth(1, ins)) ||
				alTruthy(xaBeA64PpDeadAfterP(nth(1, ins), tail, lblM, linM, callUseM, singleRetP, singleRetP, rawMvP, 32)))) {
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
		} else if (alEq(op, alSym("tst-bm")) &&
			alEqual(nth(3, ins), 0) &&
			(nth(1, ins) < 31) &&
			alEq(alHead(i1), alSym("bcond")) &&
			(alEqual(nth(1, i1), "eq") || alEqual(nth(1, i1), "e") || alEqual(nth(1, i1), "ne")) &&
			(!(flagM == nil)) &&
			alTruthy(xaBeA64PeepFlagsDeadBothP(tail, nth(2, i1), flagM))) {
			bit := (alWrap((64 - nth(2, ins))) & 63)
			return alCons([]any{
				func() any { if alEqual(nth(1, i1), "ne") { return alSym("tbnz") }; return alSym("tbz") }(),
				nth(1, ins),
				bit,
				nth(2, i1),
			}, tail)
		} else if (alEq(alHead(i1), alSym("mov-rr")) &&
			alTruthy(xaBeA64PpRetgtOkOpP(op)) &&
			(nth(1, ins) < 29) &&
			(nth(1, i1) < 29) &&
			(nth(2, i1) == nth(1, ins)) &&
			(!(nth(1, i1) == nth(1, ins))) &&
			alTruthy(xaBeA64PpDeadAfterP(nth(1, ins), tail, lblM, linM, callUseM, singleRetP, singleRetP, rawMvP, 32))) {
			return alCons(alCons(op, alCons(nth(1, i1), alTail(alTail(ins)))), tail)
		} else if (alEq(op, alSym("mov-rr")) &&
			(nth(1, ins) < 29) &&
			(nth(2, ins) < 29) &&
			(!(nth(1, ins) == nth(2, ins))) &&
			(!(xaBeA64PpFoldMovLdrx(
				nth(1, ins),
				nth(2, ins),
				i1,
				tail,
				lblM,
				linM,
				callUseM,
				singleRetP,
				rawMvP,
			) == nil))) {
			return xaBeA64PpFoldMovLdrx(
				nth(1, ins),
				nth(2, ins),
				i1,
				tail,
				lblM,
				linM,
				callUseM,
				singleRetP,
				rawMvP,
			)
		} else {
			return xaBeA64PpExtRuleW2(ins, i1, tail, lblM, linM, callUseM, singleRetP, rawMvP)
		}
	}
}

// Try non-adjacent `cset r cc; <1..3 non-flag ops>; cmp-i r 0; csel` fold, returning `(out-xs . tail)` or nil.
func xaBeA64PpTryCsetGap(ins any, r1 any, lblM any, linM any, flagM any, callUseM any, singleRetP any, rawMvP any) any {
	if (alEq(alHead(ins), alSym("cset")) && (nth(1, ins) < 29) && (xaBeA64CcCode(nth(2, ins)) < 14)) {
		return xaBeA64PpFoldCsetGap(
			nth(1, ins),
			nth(2, ins),
			r1,
			nil,
			3,
			lblM,
			linM,
			flagM,
			callUseM,
			singleRetP,
			rawMvP,
		)
	} else {
		return nil
	}
}

// Remove every entry `(k -> expr)` in `vm` where `k` or `expr`'s source reg is overwritten by bitmask `dm`.
// local
func xaBeA64VcseKill(ks any, dm any, vm any) any {
	if (ks == nil) {
		return vm
	} else {
		k := alHead(ks)
		e := alGet(vm, k)
		hit := alOr(
			(!((dm & alWrap(alShl(1, k))) == 0)),
			func() any {
				return alAnd(
					pairp(e),
					func() any {
						return func() any {
							t0 := alHead(e)
							return ((alEq(t0, alSym("add-i")) ||
									alEq(t0, alSym("sub-i")) ||
									alEq(t0, alSym("sbfm")) ||
									alEq(t0, alSym("ubfm"))) &&
								(!((dm & alWrap(alShl(1, nth(1, e)))) == 0)))
						}()
					},
				)
			},
		)
		return xaBeA64VcseKill(
			alTail(ks),
			dm,
			func() any { if alTruthy(hit) { return alDel(vm, k) }; return vm }(),
		)
	}
}

// Extract trackable pure value-number expression `(tag ...)` for GPR def `ins`, or nil.
// local
func xaBeA64VcseExpr(ins any) any {
	op := alHead(ins)
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("add-i"), alSym("sub-i"):
		if ((nth(1, ins) < 29) && (nth(2, ins) < 29) && (!(nth(1, ins) == nth(2, ins)))) {
			return []any{op, nth(2, ins), nth(3, ins)}
		} else {
			return nil
		}
	case alSym("movz"), alSym("movn"):
		if (nth(1, ins) < 29) {
			return []any{op, nth(2, ins), nth(3, ins)}
		} else {
			return nil
		}
	case alSym("orr-bm"), alSym("orr-bm0"):
		if ((nth(1, ins) < 29) && alEqual(nth(2, ins), 31)) {
			return []any{op, nth(3, ins), nth(4, ins)}
		} else {
			return nil
		}
	case alSym("sbfm"), alSym("ubfm"):
		if ((nth(1, ins) < 29) && (nth(2, ins) < 29) && (!(nth(1, ins) == nth(2, ins)))) {
			return []any{op, nth(2, ins), nth(3, ins), nth(4, ins)}
		} else {
			return nil
		}
	default:
		return nil
	}
}

// Fold `and-r`/`orr-r`/`eor-r`/`tst-r` when one operand is tracked in `vm` as an `orr-bm`/`orr-bm0` bitmask constant.
// local
func xaBeA64VcseBmFold(ins any, vm any) any {
	op := alHead(ins)
	if ((alEq(op, alSym("and-r")) || alEq(op, alSym("orr-r")) || alEq(op, alSym("eor-r"))) &&
		(nth(1, ins) < 31) &&
		(nth(2, ins) < 31) &&
		(nth(3, ins) < 31)) {
		d := nth(1, ins)
		a := nth(2, ins)
		b := nth(3, ins)
		eb := func() any { if alHas(vm, b) { return alGet(vm, b) }; return nil }()
		ea := func() any {
			if (((eb == nil) || (!(alEq(alHead(eb), alSym("orr-bm")) || alEq(alHead(eb), alSym("orr-bm0"))))) &&
				alHas(vm, a)) {
				return alGet(vm, a)
			} else {
				return nil
			}
		}()
		useB := (pairp(eb) &&
			(alEq(alHead(eb), alSym("orr-bm")) || alEq(alHead(eb), alSym("orr-bm0"))) &&
			(!(a == b)))
		useA := ((!alTruthy(useB)) &&
			pairp(ea) &&
			(alEq(alHead(ea), alSym("orr-bm")) || alEq(alHead(ea), alSym("orr-bm0"))) &&
			(!(a == b)))
		if alTruthy(useB) {
			bm0 := alEq(alHead(eb), alSym("orr-bm0"))
			return []any{
				func() any {
					__xar_case_k := op
					switch __xar_case_k {
					case alSym("and-r"):
						if alTruthy(bm0) {
							return alSym("and-bm0")
						} else {
							return alSym("and-bm")
						}
					case alSym("orr-r"):
						if alTruthy(bm0) {
							return alSym("orr-bm0")
						} else {
							return alSym("orr-bm")
						}
					default:
						if alTruthy(bm0) {
							return alSym("eor-bm0")
						} else {
							return alSym("eor-bm")
						}
					}
				}(),
				d,
				a,
				nth(1, eb),
				nth(2, eb),
			}
		} else if alTruthy(useA) {
			bm0 := alEq(alHead(ea), alSym("orr-bm0"))
			return []any{
				func() any {
					__xar_case_k := op
					switch __xar_case_k {
					case alSym("and-r"):
						if alTruthy(bm0) {
							return alSym("and-bm0")
						} else {
							return alSym("and-bm")
						}
					case alSym("orr-r"):
						if alTruthy(bm0) {
							return alSym("orr-bm0")
						} else {
							return alSym("orr-bm")
						}
					default:
						if alTruthy(bm0) {
							return alSym("eor-bm0")
						} else {
							return alSym("eor-bm")
						}
					}
				}(),
				d,
				b,
				nth(1, ea),
				nth(2, ea),
			}
		} else {
			return nil
		}
	} else if (alEq(op, alSym("tst-r")) && (nth(1, ins) < 31) && (nth(2, ins) < 31)) {
		a := nth(1, ins)
		b := nth(2, ins)
		eb := func() any { if alHas(vm, b) { return alGet(vm, b) }; return nil }()
		ea := func() any {
			if (((eb == nil) || (!(alEq(alHead(eb), alSym("orr-bm")) || alEq(alHead(eb), alSym("orr-bm0"))))) &&
				alHas(vm, a)) {
				return alGet(vm, a)
			} else {
				return nil
			}
		}()
		if (pairp(eb) &&
			(alEq(alHead(eb), alSym("orr-bm")) || alEq(alHead(eb), alSym("orr-bm0"))) &&
			(!(a == b))) {
			return []any{
				func() any { if alEq(alHead(eb), alSym("orr-bm0")) { return alSym("tst-bm0") }; return alSym("tst-bm") }(),
				a,
				nth(1, eb),
				nth(2, eb),
			}
		} else if (pairp(ea) &&
			(alEq(alHead(ea), alSym("orr-bm")) || alEq(alHead(ea), alSym("orr-bm0"))) &&
			(!(a == b))) {
			return []any{
				func() any { if alEq(alHead(ea), alSym("orr-bm0")) { return alSym("tst-bm0") }; return alSym("tst-bm") }(),
				b,
				nth(1, ea),
				nth(2, ea),
			}
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Intersect two available-expression maps (`'top` is the lattice identity element).
// local
func xaBeA64AcseMeetKeys(ks any, m1 any, m2 any, acc any) any {
	if (ks == nil) {
		return acc
	} else {
		k := alHead(ks)
		v := alGet(m1, k)
		return xaBeA64AcseMeetKeys(
			alTail(ks),
			m1,
			m2,
			func() any { if (alHas(m2, k) && alEqual(alGet(m2, k), v)) { return alPut(acc, k, v) }; return acc }(),
		)
	}
}

// Lattice meet `m1 ^ m2` for forward available-expression dataflow.
// local
func xaBeA64AcseMeet(m1 any, m2 any) any {
	if alEq(m1, alSym("top")) {
		return m2
	} else if alEq(m2, alSym("top")) {
		return m1
	} else if ((alLen(m1) == 0) || (alLen(m2) == 0)) {
		return map[any]any{}
	} else {
		return xaBeA64AcseMeetKeys(mapKeys(m1), m1, m2, map[any]any{})
	}
}

// True when two available-expression maps have identical key/value bindings.
// local
func xaBeA64AcseEqKeys(ks any, m1 any, m2 any) any {
	if (ks == nil) {
		return true
	} else if (alHas(m2, alHead(ks)) && alEqual(alGet(m1, alHead(ks)), alGet(m2, alHead(ks)))) {
		return xaBeA64AcseEqKeys(alTail(ks), m1, m2)
	} else {
		return nil
	}
}

// Compare two available-expression states (`'top` or map) for fixpoint convergence.
// local
func xaBeA64AcseStateEqP(a any, b any) any {
	if alEq(a, b) {
		return true
	} else if (alEq(a, alSym("top")) || alEq(b, alSym("top"))) {
		return nil
	} else if (!(alLen(a) == alLen(b))) {
		return nil
	} else {
		return xaBeA64AcseEqKeys(mapKeys(a), a, b)
	}
}

// Split AArch64 IR list `xs` into basic blocks `(vec-of (list insns-list succ-lbls ft-p))` + `lbl -> bid` map, or nil if `br`.
// local
func xaBeA64AcseSplit(xs any, bid int64, curRev any, lblM any, blksRev any) any {
	if (xs == nil) {
		all := func() any { if pairp(curRev) { return alCons([]any{reverse(curRev), nil, nil}, blksRev) }; return blksRev }()
		return alCons(xaAirListToVec(reverse(all)), lblM)
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		r1 := alTail(xs)
		if alEq(op, alSym("br")) {
			return nil
		} else if alEq(op, alSym("lbl")) {
			if (curRev == nil) {
				return xaBeA64AcseSplit(r1, bid, []any{ins}, alPut(lblM, alHead(alTail(ins)), bid), blksRev)
			} else {
				nb := alWrap((bid + 1))
				return xaBeA64AcseSplit(
					r1,
					nb,
					[]any{ins},
					alPut(lblM, alHead(alTail(ins)), nb),
					alCons([]any{reverse(curRev), nil, true}, blksRev),
				)
			}
		} else if (alEq(op, alSym("b")) || alEq(op, alSym("b-far"))) {
			return xaBeA64AcseSplit(
				r1,
				alWrap((bid + 1)),
				nil,
				lblM,
				alCons([]any{reverse(alCons(ins, curRev)), []any{alHead(alTail(ins))}, nil}, blksRev),
			)
		} else if (alEq(op, alSym("ret")) || alEq(op, alSym("brk"))) {
			return xaBeA64AcseSplit(
				r1,
				alWrap((bid + 1)),
				nil,
				lblM,
				alCons([]any{reverse(alCons(ins, curRev)), nil, nil}, blksRev),
			)
		} else if alTruthy(func() any {
			tgt := xaBeA64LhJmpTgt(ins)
			return (!(tgt == nil))
		}()) {
			return xaBeA64AcseSplit(
				r1,
				alWrap((bid + 1)),
				nil,
				lblM,
				alCons([]any{reverse(alCons(ins, curRev)), []any{xaBeA64LhJmpTgt(ins)}, true}, blksRev),
			)
		} else {
			return xaBeA64AcseSplit(r1, bid, alCons(ins, curRev), lblM, blksRev)
		}
	}
}

// Transfer one basic block's instruction list `insns` through available-expression map `vm`, returning `out-vm`.
// local
func xaBeA64AcseXfer(insns any, vm any) any {
	if (insns == nil) {
		return vm
	} else {
		ins := alHead(insns)
		op := alHead(ins)
		r1 := alTail(insns)
		if (alEq(op, alSym("bl")) || alEq(op, alSym("blr")) || alEq(op, alSym("svc"))) {
			return xaBeA64AcseXfer(r1, map[any]any{})
		} else if alTruthy(func() any {
			e := xaBeA64VcseExpr(ins)
			return (!(e == nil))
		}()) {
			e := xaBeA64VcseExpr(ins)
			d := nth(1, ins)
			if (alHas(vm, d) && alEqual(alGet(vm, d), e)) {
				return xaBeA64AcseXfer(r1, vm)
			} else {
				return xaBeA64AcseXfer(r1, alPut(xaBeA64VcseKill(mapKeys(vm), alWrap(alShl(1, d)), vm), d, e))
			}
		} else {
			ud := xaBeA64PeepLiveUd(ins, 0, 0, nil)
			dm0 := alShr(ud, 29)
			dm := func() any { if (alEq(op, alSym("movk")) && (nth(1, ins) < 29)) { return (dm0 | alWrap(alShl(1, nth(1, ins)))) }; return dm0 }()
			vm1 := func() any {
				if (ud == 536870911) {
					return map[any]any{}
				} else if (dm == 0) {
					return vm
				} else {
					return xaBeA64VcseKill(mapKeys(vm), dm, vm)
				}
			}()
			return xaBeA64AcseXfer(r1, vm1)
		}
	}
}

// Propagate `out-vm` across a basic-block boundary into `tbid`, stripping `x16`/`x17` (AArch64 veneer/A-CSP discipline).
// local
func xaBeA64AcsePropEdge(tbid int64, nb int64, outVm any, inM any, chg any) any {
	if ((tbid < 0) || (tbid >= nb)) {
		return alCons(chg, inM)
	} else {
		safeVm := func() any { if (alLen(outVm) == 0) { return outVm }; return xaBeA64VcseKill(mapKeys(outVm), 196608, outVm) }()
		old := func() any { if alHas(inM, tbid) { return alGet(inM, tbid) }; return alSym("top") }()
		nw := xaBeA64AcseMeet(old, safeVm)
		if alTruthy(xaBeA64AcseStateEqP(old, nw)) {
			return alCons(chg, inM)
		} else {
			return alCons(true, alPut(inM, tbid, nw))
		}
	}
}

// One forward sweep of Kildall available-expression dataflow over `bvec[0..nb)`.
// local
func xaBeA64AcseSweep(bvec any, i int64, nb int64, lblM any, inM any, chg any) any {
	if (i >= nb) {
		return alCons(chg, inM)
	} else {
		st := func() any { if alHas(inM, i) { return alGet(inM, i) }; return alSym("top") }()
		if alEq(st, alSym("top")) {
			return xaBeA64AcseSweep(bvec, alWrap((i + 1)), nb, lblM, inM, chg)
		} else {
			blk := alVecRef(bvec, i)
			outVm := xaBeA64AcseXfer(nth(0, blk), st)
			succs := nth(1, blk)
			ftP := nth(2, blk)
			r1 := func() any { if (pairp(succs) && alHas(lblM, alHead(succs))) { return xaBeA64AcsePropEdge(alGet(lblM, alHead(succs)), nb, outVm, inM, chg) }; return alCons(chg, inM) }()
			r2 := func() any { if alTruthy(ftP) { return xaBeA64AcsePropEdge(alWrap((i + 1)), nb, outVm, alTail(r1), alHead(r1)) }; return r1 }()
			return xaBeA64AcseSweep(bvec, alWrap((i + 1)), nb, lblM, alTail(r2), alHead(r2))
		}
	}
}

// Iterate available-expression dataflow to exact fixpoint (`<= rem` sweeps), returning `in-m` or nil if unconverged.
// local
func xaBeA64AcseSolve(bvec any, nb int64, lblM any, inM any, rem int64) any {
	if (rem <= 0) {
		return nil
	} else {
		r := xaBeA64AcseSweep(bvec, 0, nb, lblM, inM, nil)
		if (!alTruthy(alHead(r))) {
			return alTail(r)
		} else {
			return xaBeA64AcseSolve(bvec, nb, lblM, alTail(r), alWrap((rem - 1)))
		}
	}
}

// Rewrite one basic block using converged entry available-expression map `vm`, appending reversed output onto `acc`.
// local
func xaBeA64AcseRwBlk(insns any, vm any, acc any) any {
	if (insns == nil) {
		return acc
	} else {
		ins := alHead(insns)
		op := alHead(ins)
		r1 := alTail(insns)
		if (alEq(op, alSym("bl")) || alEq(op, alSym("blr")) || alEq(op, alSym("svc"))) {
			return xaBeA64AcseRwBlk(r1, map[any]any{}, alCons(ins, acc))
		} else if alTruthy(func() any {
			e := xaBeA64VcseExpr(ins)
			return (!(e == nil))
		}()) {
			e := xaBeA64VcseExpr(ins)
			d := nth(1, ins)
			if (alHas(vm, d) && alEqual(alGet(vm, d), e)) {
				return xaBeA64AcseRwBlk(r1, vm, acc)
			} else {
				return xaBeA64AcseRwBlk(
					r1,
					alPut(xaBeA64VcseKill(mapKeys(vm), alWrap(alShl(1, d)), vm), d, e),
					alCons(ins, acc),
				)
			}
		} else if alTruthy(func() any {
			bf := xaBeA64VcseBmFold(ins, vm)
			return (!(bf == nil))
		}()) {
			bf := xaBeA64VcseBmFold(ins, vm)
			dm := alShr(xaBeA64PeepLiveUd(bf, 0, 0, nil), 29)
			vm1 := func() any { if (dm == 0) { return vm }; return xaBeA64VcseKill(mapKeys(vm), dm, vm) }()
			return xaBeA64AcseRwBlk(r1, vm1, alCons(bf, acc))
		} else {
			ud := xaBeA64PeepLiveUd(ins, 0, 0, nil)
			dm0 := alShr(ud, 29)
			dm := func() any { if (alEq(op, alSym("movk")) && (nth(1, ins) < 29)) { return (dm0 | alWrap(alShl(1, nth(1, ins)))) }; return dm0 }()
			vm1 := func() any {
				if (ud == 536870911) {
					return map[any]any{}
				} else if (dm == 0) {
					return vm
				} else {
					return xaBeA64VcseKill(mapKeys(vm), dm, vm)
				}
			}()
			return xaBeA64AcseRwBlk(r1, vm1, alCons(ins, acc))
		}
	}
}

// Emit rewritten IR across all blocks `bvec[0..nb)` using converged `in-m`.
// local
func xaBeA64AcseRwAll(bvec any, i int64, nb int64, inM any, acc any) any {
	if (i >= nb) {
		return reverse(acc)
	} else {
		blk := alVecRef(bvec, i)
		st := func() any { if alHas(inM, i) { return alGet(inM, i) }; return alSym("top") }()
		vm := func() any { if alEq(st, alSym("top")) { return map[any]any{} }; return st }()
		return xaBeA64AcseRwAll(bvec, alWrap((i + 1)), nb, inM, xaBeA64AcseRwBlk(nth(0, blk), vm, acc))
	}
}

// Seed `in-m` with empty `(map)` for every local label whose address is taken via `adr-lbl`/`adr-lbl-add` (e.g. catch handlers).
// local
func xaBeA64AcseSeedAdr(xs any, lblM any, inM any) any {
	if (xs == nil) {
		return inM
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		in1 := func() any { if ((alEq(op, alSym("adr-lbl")) || alEq(op, alSym("adr-lbl-add"))) && alHas(lblM, nth(2, ins))) { return alPut(inM, alGet(lblM, nth(2, ins)), map[any]any{}) }; return inM }()
		return xaBeA64AcseSeedAdr(alTail(xs), lblM, in1)
	}
}

// CFG-wide Kildall available-expression CSE (`add-i`/`sub-i`/`movz`/`orr-bm`/`sbfm`/`ubfm`) + bitmask immediate folding.
// Eliminates redundant `add x16, base, #disp` across negative-index cold diamonds and loops, failing closed if unconverged.
func xaBeA64PpValCse(xs any) any {
	sp := xaBeA64AcseSplit(xs, 0, nil, map[any]any{}, nil)
	if (sp == nil) {
		return xs
	} else {
		bvec := alHead(sp)
		lblM := alTail(sp)
		nb := alLen(bvec)
		if ((nb == 0) || (nb > 800)) {
			return xs
		} else {
			in0 := xaBeA64AcseSeedAdr(xs, lblM, alPut(map[any]any{}, 0, map[any]any{}))
			inM := xaBeA64AcseSolve(bvec, nb, lblM, in0, 8)
			if (inM == nil) {
				return xs
			} else {
				return xaBeA64AcseRwAll(bvec, 0, nb, inM, nil)
			}
		}
	}
}

// Collect referenced branch/address-target labels into a map, or return `nil` if indirect `br` exists.
// local
func xaBeA64PpRefLbls(xs any, m any) any {
	if (xs == nil) {
		return m
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		if alEq(op, alSym("br")) {
			return nil
		} else {
			tgt := func() any {
				__xar_case_k := op
				switch __xar_case_k {
				case alSym("b"), alSym("b-far"):
					return alHead(alTail(ins))
				case alSym("adr-lbl"), alSym("adr-lbl-add"), alSym("adr-ldr-x"):
					return nth(2, ins)
				case alSym("adr-str-x"):
					return nth(3, ins)
				default:
					return xaBeA64LhJmpTgt(ins)
				}
			}()
			return xaBeA64PpRefLbls(
				alTail(xs),
				func() any { if (tgt == nil) { return m }; return alPut(m, tgt, true) }(),
			)
		}
	}
}

// Delete every `[x29, off]` entry in `fm` whose current mapped register equals `r`.
// local
func xaBeA64FpKillOffs(offs any, r int64, fm any) any {
	if (offs == nil) {
		return fm
	} else {
		o := alHead(offs)
		cur := alGet(fm, o)
		return xaBeA64FpKillOffs(
			alTail(offs),
			r,
			func() any { if (numberp(cur) && (cur == r)) { return alDel(fm, o) }; return fm }(),
		)
	}
}

// Remove all `[x29, off] -> r` entries from state `st` (`st[0..28]` reverse lists, `st[29]` forward map) in O(k).
// local
// !unique: st: !vec, -> !vec
func xaBeA64FpKillReg(r int64, st []any) []any {
	offs := alVecRef(st, r)
	if (offs == nil) {
		return st
	} else {
		fm1 := xaBeA64FpKillOffs(offs, r, alVecRef(st, 29))
		return vecSet(vecSet(st, r, nil), 29, fm1)
	}
}

// Kill all `[x29, off] -> reg` entries whose reg bit is set in `mask`, clearing only matching reverse buckets.
// local
// !unique: st: !vec, -> !vec
func xaBeA64FpKillMask(mask int64, r int64, st []any) []any {
	if (mask == 0) {
		return st
	} else if ((mask & 1) == 0) {
		return xaBeA64FpKillMask(alShr(mask, 1), alWrap((r + 1)), st)
	} else {
		return xaBeA64FpKillMask(alShr(mask, 1), alWrap((r + 1)), xaBeA64FpKillReg(r, st))
	}
}

// Reset active reverse-index buckets indicated by `mask` and clear forward map `st[29]` in place.
// local
// !unique: st: !vec, -> !vec
func xaBeA64FpClearSt(mask int64, r int64, st []any) []any {
	if (mask == 0) {
		if (alLen(alVecRef(st, 29)) == 0) {
			return st
		} else {
			return vecSet(st, 29, map[any]any{})
		}
	} else if ((mask & 1) == 0) {
		return xaBeA64FpClearSt(alShr(mask, 1), alWrap((r + 1)), st)
	} else {
		return xaBeA64FpClearSt(alShr(mask, 1), alWrap((r + 1)), vecSet(st, r, nil))
	}
}

// Record `[x29, off] -> r` in forward map `st[29]` and reverse bucket `st[r]` unless already mapped to `r`.
// local
// !unique: st: !vec, -> !vec
func xaBeA64FpPut(off int64, r int64, st []any) []any {
	fm := alVecRef(st, 29)
	cur := alGet(fm, off)
	if (numberp(cur) && (cur == r)) {
		return st
	} else {
		offs := alVecRef(st, r)
		return vecSet(vecSet(st, r, alCons(off, offs)), 29, alPut(fm, off, r))
	}
}

// Delete `[x29, off]` from forward map `st[29]` (stale reverse entries self-clean on register kill).
// local
// !unique: st: !vec, -> !vec
func xaBeA64FpDel(off int64, st []any) []any {
	fm := alVecRef(st, 29)
	if alHas(fm, off) {
		return vecSet(st, 29, alDel(fm, off))
	} else {
		return st
	}
}

// Intra-block `[x29, off]` spill/root slot reload forwarding across conditional branches and unreferenced labels (`safe-min <= off < -8`).
// local
// !unique: st: !vec
func xaBeA64PpFwdFpLoop(xs any, refl any, safeMin any, st []any, rmMask int64, acc any, chg any) any {
	if (xs == nil) {
		if alTruthy(chg) {
			return reverse(acc)
		} else {
			return nil
		}
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		r1 := alTail(xs)
		if (alEq(op, alSym("lbl")) && (!(refl == nil)) && (!(alHas(refl, alHead(alTail(ins)))))) {
			return xaBeA64PpFwdFpLoop(r1, refl, safeMin, st, rmMask, alCons(ins, acc), chg)
		} else if (alEq(op, alSym("lbl")) ||
			alEq(op, alSym("bl")) ||
			alEq(op, alSym("blr")) ||
			alEq(op, alSym("svc")) ||
			alEq(op, alSym("b")) ||
			alEq(op, alSym("b-far")) ||
			alEq(op, alSym("ret")) ||
			alEq(op, alSym("br")) ||
			alEq(op, alSym("brk"))) {
			return xaBeA64PpFwdFpLoop(r1, refl, safeMin, xaBeA64FpClearSt(rmMask, 0, st), 0, alCons(ins, acc), chg)
		} else if ((alEq(op, alSym("ldur-x")) || alEq(op, alSym("ldr-x"))) &&
			(nth(2, ins) == 29) &&
			(nth(3, ins) >= safeMin) &&
			(nth(3, ins) < -8) &&
			(nth(1, ins) < 29)) {
			rd := nth(1, ins)
			off := nth(3, ins)
			fm := alVecRef(st, 29)
			hit := func() any { if alHas(fm, off) { return alGet(fm, off) }; return -1 }()
			if (hit == rd) {
				return xaBeA64PpFwdFpLoop(r1, refl, safeMin, st, rmMask, acc, true)
			} else if (hit >= 0) {
				bit := alWrap(alShl(1, rd))
				var st1 []any = func() any { if ((rmMask & bit) == 0) { return st }; return xaBeA64FpKillReg(rd, st) }() // !unique
				rm1 := (rmMask & (-1 ^ bit))
				return xaBeA64PpFwdFpLoop(
					r1,
					refl,
					safeMin,
					st1,
					rm1,
					alCons([]any{alSym("mov-rr"), rd, hit}, acc),
					true,
				)
			} else {
				bit := alWrap(alShl(1, rd))
				var st1 []any = func() any { if ((rmMask & bit) == 0) { return st }; return xaBeA64FpKillReg(rd, st) }() // !unique
				rm1 := (rmMask & (-1 ^ bit))
				keep := ((!(rd == 16)) && (!(rd == 17)))
				return xaBeA64PpFwdFpLoop(
					r1,
					refl,
					safeMin,
					func() any { if alTruthy(keep) { return xaBeA64FpPut(off, rd, st1) }; return st1 }(),
					func() any { if alTruthy(keep) { return (rm1 | bit) }; return rm1 }(),
					alCons(ins, acc),
					chg,
				)
			}
		} else if ((alEq(op, alSym("stur-x")) || alEq(op, alSym("str-x"))) && (nth(2, ins) == 29)) {
			rv := nth(1, ins)
			off := nth(3, ins)
			if (!((off & 7) == 0)) {
				return xaBeA64PpFwdFpLoop(r1, refl, safeMin, xaBeA64FpClearSt(rmMask, 0, st), 0, alCons(ins, acc), chg)
			} else {
				var st1 []any = xaBeA64FpDel(off, st) // !unique
				ok := ((off >= safeMin) && (off < -8) && (rv < 29) && (!(rv == 16)) && (!(rv == 17)))
				return xaBeA64PpFwdFpLoop(
					r1,
					refl,
					safeMin,
					func() any { if alTruthy(ok) { return xaBeA64FpPut(off, rv, st1) }; return st1 }(),
					func() any { if alTruthy(ok) { return (rmMask | alWrap(alShl(1, rv))) }; return rmMask }(),
					alCons(ins, acc),
					chg,
				)
			}
		} else if (alEq(op, alSym("stp-off")) && (nth(3, ins) == 29)) {
			rt1 := nth(1, ins)
			rt2 := nth(2, ins)
			o1 := alWrap((nth(4, ins) * 8))
			o2 := alWrap((o1 + 8))
			var st1 []any = xaBeA64FpDel(o2, xaBeA64FpDel(o1, st)) // !unique
			ok1 := ((o1 >= safeMin) && (o1 < -8) && (rt1 < 29) && (!(rt1 == 16)) && (!(rt1 == 17)))
			ok2 := ((o2 >= safeMin) && (o2 < -8) && (rt2 < 29) && (!(rt2 == 16)) && (!(rt2 == 17)))
			var st2 []any = func() any { if alTruthy(ok1) { return xaBeA64FpPut(o1, rt1, st1) }; return st1 }() // !unique
			rm2 := func() any { if alTruthy(ok1) { return (rmMask | alWrap(alShl(1, rt1))) }; return rmMask }()
			return xaBeA64PpFwdFpLoop(
				r1,
				refl,
				safeMin,
				func() any { if alTruthy(ok2) { return xaBeA64FpPut(o2, rt2, st2) }; return st2 }(),
				func() any { if alTruthy(ok2) { return (rm2 | alWrap(alShl(1, rt2))) }; return rm2 }(),
				alCons(ins, acc),
				chg,
			)
		} else if (alEq(op, alSym("ldp-off")) && (nth(3, ins) == 29)) {
			rt1 := nth(1, ins)
			rt2 := nth(2, ins)
			o1 := alWrap((nth(4, ins) * 8))
			o2 := alWrap((o1 + 8))
			dm := (func() any { if (rt1 < 29) { return alWrap(alShl(1, rt1)) }; return 0 }() | func() any { if (rt2 < 29) { return alWrap(alShl(1, rt2)) }; return 0 }())
			clr := ((rt1 == 29) || (rt2 == 29))
			hit := func() any { if alTruthy(clr) { return 0 }; return (rmMask & dm) }()
			var st1 []any = func() any {
				if alTruthy(clr) {
					return xaBeA64FpClearSt(rmMask, 0, st)
				} else if (hit == 0) {
					return st
				} else {
					return xaBeA64FpKillMask(hit, 0, st)
				}
			}() // !unique
			rm1 := func() any { if alTruthy(clr) { return 0 }; return (rmMask & (-1 ^ hit)) }()
			ok1 := ((o1 >= safeMin) && (o1 < -8) && (rt1 < 29) && (!(rt1 == 16)) && (!(rt1 == 17)))
			ok2 := ((o2 >= safeMin) && (o2 < -8) && (rt2 < 29) && (!(rt2 == 16)) && (!(rt2 == 17)))
			var st2 []any = func() any { if alTruthy(ok1) { return xaBeA64FpPut(o1, rt1, st1) }; return st1 }() // !unique
			rm2 := func() any { if alTruthy(ok1) { return (rm1 | alWrap(alShl(1, rt1))) }; return rm1 }()
			return xaBeA64PpFwdFpLoop(
				r1,
				refl,
				safeMin,
				func() any { if alTruthy(ok2) { return xaBeA64FpPut(o2, rt2, st2) }; return st2 }(),
				func() any { if alTruthy(ok2) { return (rm2 | alWrap(alShl(1, rt2))) }; return rm2 }(),
				alCons(ins, acc),
				chg,
			)
		} else if (rmMask == 0) {
			return xaBeA64PpFwdFpLoop(r1, refl, safeMin, st, 0, alCons(ins, acc), chg)
		} else if ((alTruthy(func() any {
					__xar_case_k := op
					switch __xar_case_k {
					case alSym("stur-x"), alSym("str-x"), alSym("stur-w"), alSym("str-w"), alSym("stur-h"), alSym("str-h"), alSym("stur-b"), alSym("str-b"), alSym("stur-d"), alSym("str-d"), alSym("stur-s"), alSym("str-s"), alSym("stur-q"), alSym("str-q"), alSym("str-rx"), alSym("str-rw"), alSym("str-rh"), alSym("str-rb"), alSym("str-rd"), alSym("str-rs"), alSym("str-rq"), alSym("stlr-x"), alSym("stlr-w"), alSym("stlr-h"), alSym("stlr-b"):
						return true
					default:
						return nil
					}
				}()) &&
				((nth(2, ins) == 29) || (nth(2, ins) == 31))) ||
			(alTruthy(func() any {
					__xar_case_k := op
					switch __xar_case_k {
					case alSym("stp-off"), alSym("stp-d-off"), alSym("stp-q-off"), alSym("stp-pre"), alSym("ldp-post"):
						return true
					default:
						return nil
					}
				}()) &&
				((nth(3, ins) == 29) || (nth(3, ins) == 31))) ||
			alTruthy(func() any {
				__xar_case_k := op
				switch __xar_case_k {
				case alSym("stlxr-x"), alSym("stlxr-w"), alSym("stlxr-h"), alSym("stlxr-b"), alSym("casal-x"), alSym("casal-w"), alSym("casal-h"), alSym("casal-b"), alSym("ldaddal-x"), alSym("ldaddal-w"), alSym("ldaddal-h"), alSym("ldaddal-b"), alSym("swpal-x"), alSym("swpal-w"), alSym("swpal-h"), alSym("swpal-b"), alSym("ldsetal-x"), alSym("ldsetal-w"), alSym("ldclral-x"), alSym("ldclral-w"), alSym("adr-str-x"):
					return true
				default:
					return nil
				}
			}())) {
			return xaBeA64PpFwdFpLoop(r1, refl, safeMin, xaBeA64FpClearSt(rmMask, 0, st), 0, alCons(ins, acc), chg)
		} else {
			ud := xaBeA64PeepLiveUd(ins, 0, 0, nil)
			dm0 := alShr(ud, 29)
			dm := func() any { if (alEq(op, alSym("movk")) && (nth(1, ins) < 29)) { return (dm0 | alWrap(alShl(1, nth(1, ins)))) }; return dm0 }()
			clr := alOr(
				(ud == 536870911),
				func() any {
					return alAnd(
						alOr(alEq(op, alSym("movk")), func() any { return xaBeA64PeepSingleGprDefP(op) }),
						func() any {
							return alEqual(nth(1, ins), 29)
						},
					)
				},
			)
			hit := func() any { if alTruthy(clr) { return 0 }; return (rmMask & dm) }()
			var st1 []any = func() any {
				if alTruthy(clr) {
					return xaBeA64FpClearSt(rmMask, 0, st)
				} else if (hit == 0) {
					return st
				} else {
					return xaBeA64FpKillMask(hit, 0, st)
				}
			}() // !unique
			rm1 := func() any { if alTruthy(clr) { return 0 }; return (rmMask & (-1 ^ hit)) }()
			return xaBeA64PpFwdFpLoop(r1, refl, safeMin, st1, rm1, alCons(ins, acc), chg)
		}
	}
}

// Run intra-block `[x29, off]` frame reload forwarding when `safe-min < -8` (returns `xs` eq-identical if unchanged).
func xaBeA64PpFwdFpReloads(xs any, safeMin any) any {
	if (safeMin >= -8) {
		return xs
	} else {
		r := xaBeA64PpFwdFpLoop(
			xs,
			xaBeA64PpRefLbls(xs, map[any]any{}),
			safeMin,
			vecSet(xaAirMkVecFill(30, nil), 29, map[any]any{}),
			0,
			nil,
			nil,
		)
		if (r == nil) {
			return xs
		} else {
			return r
		}
	}
}

// True when `op` is an AArch64 register-offset load or store `(op rt rn rm sbit)`.
func xaBeA64LhRegoffOpP(op any) any {
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("ldr-rx"), alSym("ldr-rw"), alSym("ldrsw-rx"), alSym("ldr-rh"), alSym("ldrsh-rx"), alSym("ldr-rb"), alSym("ldrsb-rx"), alSym("ldr-rd"), alSym("ldr-rs"), alSym("ldr-rq"), alSym("str-rx"), alSym("str-rw"), alSym("str-rh"), alSym("str-rb"), alSym("str-rd"), alSym("str-rs"), alSym("str-rq"):
		return true
	default:
		return nil
	}
}

// True when `op` is a register-offset store (reads `rt` as well as `rn` and `rm`).
func xaBeA64LhRegoffStP(op any) any {
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("str-rx"), alSym("str-rw"), alSym("str-rh"), alSym("str-rb"), alSym("str-rd"), alSym("str-rs"), alSym("str-rq"):
		return true
	default:
		return nil
	}
}

// Local jump target of any direct branch (`b`/`b-far` and every conditional or `-far` form), or nil.
// Unlike `xa-be-a64-peep-br-tgt`, unconditional jumps count, so a cold path re-entering a loop is seen.
func xaBeA64LhJmpTgt(ins any) any {
	__xar_case_k := alHead(ins)
	switch __xar_case_k {
	case alSym("b"), alSym("b-far"):
		return alHead(alTail(ins))
	case alSym("bcond"), alSym("bcond-far"), alSym("cbz"), alSym("cbnz"), alSym("cbz-far"), alSym("cbnz-far"):
		return nth(2, ins)
	case alSym("tbz"), alSym("tbnz"), alSym("tbz-far"), alSym("tbnz-far"):
		return nth(3, ins)
	default:
		return nil
	}
}

// Index labels (`lbl -> idx`) and jump target counts (`lbl -> count`) across IR vector `v`.
// local
func xaBeA64LhIndex(v any, i int64, n int64, lpos any, jcnt any) any {
	if (i >= n) {
		return alCons(lpos, jcnt)
	} else {
		ins := alVecRef(v, i)
		op := alHead(ins)
		if alEq(op, alSym("lbl")) {
			return xaBeA64LhIndex(v, alWrap((i + 1)), n, alPut(lpos, alHead(alTail(ins)), i), jcnt)
		} else {
			tgt := xaBeA64LhJmpTgt(ins)
			if (!(tgt == nil)) {
				return xaBeA64LhIndex(
					v,
					alWrap((i + 1)),
					n,
					lpos,
					alPut(jcnt, tgt, alWrap((func() any { if alHas(jcnt, tgt) { return alGet(jcnt, tgt) }; return 0 }() + 1))),
				)
			} else {
				return xaBeA64LhIndex(v, alWrap((i + 1)), n, lpos, jcnt)
			}
		}
	}
}

// Return live-in GPR bitmask at label `lbl` using `lbl-m` and `lin-m` (dense `i64-vec` or map), failing closed to all-live.
func xaBeA64LhLiveAt(lbl any, lblM any, linM any) any {
	if (!(alHas(lblM, lbl))) {
		return 536870911
	} else {
		bid := alGet(lblM, lbl)
		if (!mapp(linM)) {
			if ((bid >= 0) && (bid < alLen(linM))) {
				return alVecRef(linM, bid)
			} else {
				return 536870911
			}
		} else if alHas(linM, bid) {
			return alGet(linM, bid)
		} else {
			return 536870911
		}
	}
}

// Public entry to `xa-be-a64-lh-index` for cold-diamond segment base hoisting.
func xaBeA64LhIndexPub(v any, i any, n any, lpos any, jcnt any) any {
	return xaBeA64LhIndex(v, i, n, lpos, jcnt)
}

// Partition `[h..be]` into basic blocks and return `(cons p2b cyc-blks)` where `cyc-blks` is the set of block ids
// in `[h..be]` that can reach any branch targeting `hlbl`, or nil if `[h..be]` exceeds 64 blocks.
// local
func xaBeA64LhSplitSlice(v any, i int64, be int64, bid int64, bstart int64, p2b any, bends any) any {
	if (bid > 64) {
		return nil
	} else if (i > be) {
		if (bstart <= be) {
			return alCons(p2b, alPut(bends, bid, alCons(bstart, be)))
		} else {
			return alCons(p2b, bends)
		}
	} else {
		op := alHead(alVecRef(v, i))
		isLbl := alEq(op, alSym("lbl"))
		isEnd := func() any {
			__xar_case_k := op
			switch __xar_case_k {
			case alSym("b"), alSym("b-far"), alSym("bcond"), alSym("bcond-far"), alSym("cbz"), alSym("cbz-far"), alSym("cbnz"), alSym("cbnz-far"), alSym("tbz"), alSym("tbz-far"), alSym("tbnz"), alSym("tbnz-far"), alSym("ret"), alSym("br"), alSym("brk"):
				return true
			default:
				return nil
			}
		}()
		if (alTruthy(isLbl) && (i > bstart)) {
			return xaBeA64LhSplitSlice(
				v,
				i,
				be,
				alWrap((bid + 1)),
				i,
				p2b,
				alPut(bends, bid, alCons(bstart, alWrap((i - 1)))),
			)
		} else if alTruthy(isEnd) {
			return xaBeA64LhSplitSlice(
				v,
				alWrap((i + 1)),
				be,
				alWrap((bid + 1)),
				alWrap((i + 1)),
				alPut(p2b, i, bid),
				alPut(bends, bid, alCons(bstart, i)),
			)
		} else {
			return xaBeA64LhSplitSlice(v, alWrap((i + 1)), be, bid, bstart, alPut(p2b, i, bid), bends)
		}
	}
}

// Build reverse intra-slice CFG edges `preds-m` (`tbid -> list of pred bids`) and seed worklist of blocks targeting `hlbl`.
// local
func xaBeA64LhSlicePreds(v any, bid int64, nb int64, h int64, be int64, hlbl any, lpos any, p2b any, bends any, predsM any, wl any) any {
	if (bid >= nb) {
		return alCons(predsM, wl)
	} else {
		rg := alGet(bends, bid)
		e := alTail(rg)
		ins := alVecRef(v, e)
		op := alHead(ins)
		uncond := func() any {
			__xar_case_k := op
			switch __xar_case_k {
			case alSym("b"), alSym("b-far"), alSym("ret"), alSym("br"), alSym("brk"):
				return true
			default:
				return nil
			}
		}()
		p1 := func() any { if ((!alTruthy(uncond)) && (alWrap((bid + 1)) < nb)) { return alPut(predsM, alWrap((bid + 1)), alCons(bid, func() any { if alHas(predsM, alWrap((bid + 1))) { return alGet(predsM, alWrap((bid + 1))) }; return nil }())) }; return predsM }()
		tgt := xaBeA64LhJmpTgt(ins)
		tpos := func() any { if ((!(tgt == nil)) && alHas(lpos, tgt)) { return alGet(lpos, tgt) }; return -1 }()
		inT := ((tpos >= h) && (tpos <= be))
		p2 := func() any {
			if alTruthy(inT) {
				tb := alGet(p2b, tpos)
				return alPut(p1, tb, alCons(bid, func() any { if alHas(p1, tb) { return alGet(p1, tb) }; return nil }()))
			} else {
				return p1
			}
		}()
		wl1 := func() any { if alEqual(tgt, hlbl) { return alCons(bid, wl) }; return wl }()
		return xaBeA64LhSlicePreds(v, alWrap((bid + 1)), nb, h, be, hlbl, lpos, p2b, bends, p2, wl1)
	}
}

// Backward BFS over intra-slice predecessors returning set of block ids that can reach a backedge to `hlbl`.
// local
func xaBeA64LhCycBfs(wl any, predsM any, seen any) any {
	if (wl == nil) {
		return seen
	} else {
		b := alHead(wl)
		if alHas(seen, b) {
			return xaBeA64LhCycBfs(alTail(wl), predsM, seen)
		} else {
			return xaBeA64LhCycBfs(
				xaAppendFast(
					func() any { if alHas(predsM, b) { return alGet(predsM, b) }; return nil }(),
					alTail(wl),
				),
				predsM,
				alPut(seen, b, true),
			)
		}
	}
}

// Compute `(cons p2b cyc-blks)` for `[h..be]` so early-exit-only `ret` blocks do not poison loop-cycle `def-m`.
// local
func xaBeA64LhCycleInfo(v any, h int64, be int64, hlbl any, lpos any) any {
	sp := xaBeA64LhSplitSlice(v, h, be, 0, h, map[any]any{}, map[any]any{})
	if (sp == nil) {
		return nil
	} else {
		p2b := alHead(sp)
		bends := alTail(sp)
		nb := alLen(bends)
		pr := xaBeA64LhSlicePreds(v, 0, nb, h, be, hlbl, lpos, p2b, bends, map[any]any{}, nil)
		return alCons(p2b, xaBeA64LhCycBfs(alTail(pr), alHead(pr), map[any]any{}))
	}
}

// True when every label in `llist` receives 100% of its jumps from inside `[h..be]`, except optional `ex-lbl` which has +1.
// local
func xaBeA64LhEntriesOkP(llist any, jcnt any, inJcnt any, exLbl any) any {
	if (llist == nil) {
		return true
	} else if alTruthy(func() any {
		l := alHead(llist)
		tot := func() any { if alHas(jcnt, l) { return alGet(jcnt, l) }; return 0 }()
		in := func() any { if alHas(inJcnt, l) { return alGet(inJcnt, l) }; return 0 }()
		want := func() any { if ((!(exLbl == nil)) && alEqual(l, exLbl)) { return alWrap((in + 1)) }; return in }()
		return (tot == want)
	}()) {
		return xaBeA64LhEntriesOkP(alTail(llist), jcnt, inJcnt, exLbl)
	} else {
		return nil
	}
}

// Find the unique jump index in `xs` outside `[h..be]`, or -1.
// local
func xaBeA64LhFindOutJsrc(xs any, h int64, be int64, found int64) any {
	if (xs == nil) {
		return found
	} else {
		p := alHead(xs)
		if ((p >= h) && (p <= be)) {
			return xaBeA64LhFindOutJsrc(alTail(xs), h, be, found)
		} else if (found >= 0) {
			return -1
		} else {
			return xaBeA64LhFindOutJsrc(alTail(xs), h, be, p)
		}
	}
}

// Scan natural loop slice `v[h..be]`: verify call-free, allow early-exit `ret` blocks outside the cycle,
// verify single-entry (fallthrough, rotated `b L_test`, single outside jump, or pure cold diamonds),
// and return `(list def-m touch-m exit-live cands)` (using `all-def-m` whenever the cold-diamond fallback is taken).
// local
func xaBeA64LhScanLoop(v any, i int64, h int64, be int64, n int64, lpos any, jcnt any, jsrc any, lblM any, linM any, callUseM any, singleRetP any, rawMvP any, p2b any, cycM any, exLbl any, allowCd any, defM int64, allDefM int64, tchM int64, exM int64, inJcnt any, llist any, cands any) any {
	if (i > be) {
		if (!pairp(cands)) {
			return nil
		} else if alTruthy(xaBeA64LhEntriesOkP(llist, jcnt, inJcnt, exLbl)) {
			return []any{defM, tchM, exM, cands}
		} else if alTruthy(allowCd) {
			cd := xaBeA64LhCheckEntries(v, llist, n, h, be, jcnt, jsrc, lblM, linM, 0, 0, 0)
			if (cd == nil) {
				return nil
			} else {
				return []any{(allDefM | nth(1, cd)), (tchM | (nth(0, cd) | nth(1, cd))), (exM | nth(2, cd)), cands}
			}
		} else {
			return nil
		}
	} else {
		ins := alVecRef(v, i)
		op := alHead(ins)
		inCyc := alHas(cycM, alGet(p2b, i))
		if alTruthy(func() any {
			__xar_case_k := op
			switch __xar_case_k {
			case alSym("bl"), alSym("blr"), alSym("svc"), alSym("brk"), alSym("br"), alSym("adr-lbl"), alSym("adr-lbl-add"), alSym("adr-ldr-x"), alSym("adr-str-x"), alSym("b-far"):
				return true
			default:
				return nil
			}
		}()) {
			return nil
		} else if alEq(op, alSym("ret")) {
			if alTruthy(inCyc) {
				return nil
			} else {
				rl := func() any { if (alTruthy(singleRetP) && (!alTruthy(rawMvP))) { return 1 }; return 255 }()
				return xaBeA64LhScanLoop(
					v,
					alWrap((i + 1)),
					h,
					be,
					n,
					lpos,
					jcnt,
					jsrc,
					lblM,
					linM,
					callUseM,
					singleRetP,
					rawMvP,
					p2b,
					cycM,
					exLbl,
					allowCd,
					defM,
					allDefM,
					tchM,
					(exM | rl),
					inJcnt,
					llist,
					cands,
				)
			}
		} else {
			ud := xaBeA64PeepLiveUd(ins, 0, 0, nil)
			u := (ud & 536870911)
			d0 := alShr(ud, 29)
			d := func() any { if (alEq(op, alSym("movk")) && (nth(1, ins) < 29)) { return (d0 | alWrap(alShl(1, nth(1, ins)))) }; return d0 }()
			if (ud == 536870911) {
				return nil
			} else {
				dm1 := func() any { if alTruthy(inCyc) { return (defM | d) }; return defM }()
				adm1 := (allDefM | d)
				tm1 := (tchM | (u | d))
				ll1 := func() any { if alEq(op, alSym("lbl")) { return alCons(alHead(alTail(ins)), llist) }; return llist }()
				tgt := xaBeA64LhJmpTgt(ins)
				tpos := func() any { if ((!(tgt == nil)) && alHas(lpos, tgt)) { return alGet(lpos, tgt) }; return -1 }()
				inTgt := ((tpos >= h) && (tpos <= be))
				ij1 := func() any { if alTruthy(inTgt) { return alPut(inJcnt, tgt, alWrap((func() any { if alHas(inJcnt, tgt) { return alGet(inJcnt, tgt) }; return 0 }() + 1))) }; return inJcnt }()
				ex1 := func() any { if ((!(tgt == nil)) && (!alTruthy(inTgt))) { return (exM | xaBeA64LhLiveAt(tgt, lblM, linM)) }; return exM }()
				c1 := func() any {
					if (alTruthy(inCyc) &&
						(alEq(op, alSym("add-i")) || alEq(op, alSym("sub-i"))) &&
						alEqual(nth(1, ins), 16) &&
						(nth(2, ins) < 29) &&
						(!(nth(2, ins) == 16)) &&
						(!(nth(2, ins) == 17)) &&
						(i < be) &&
						alTruthy(func() any {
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
																		t16 := xaAirOptLvVecToList(v, p2, e2, nil)
																		return xaBeA64PpDeadAfterP(16, t16, lblM, linM, callUseM, singleRetP, singleRetP, rawMvP, 128)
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
						}())) {
						return alCons([]any{i, op, nth(2, ins), nth(3, ins)}, cands)
					} else {
						return cands
					}
				}()
				return xaBeA64LhScanLoop(
					v,
					alWrap((i + 1)),
					h,
					be,
					n,
					lpos,
					jcnt,
					jsrc,
					lblM,
					linM,
					callUseM,
					singleRetP,
					rawMvP,
					p2b,
					cycM,
					exLbl,
					allowCd,
					dm1,
					adm1,
					tm1,
					ex1,
					ij1,
					ll1,
					c1,
				)
			}
		}
	}
}

// Build `(key -> reg)` and preheader insns for loop-invariant `(op base disp)` pairs using dead caller-saved GPRs.
// local
func xaBeA64LhAssign(cands any, defM any, hLin any, busyM any, tail any, jtail any, lblM any, linM any, callUseM any, singleRetP any, rawMvP any, r int64, lim int64, km any, pins any) any {
	if ((cands == nil) || (lim <= 0) || (r >= 16)) {
		return alCons(km, reverse(pins))
	} else {
		c := alHead(cands)
		op := nth(1, c)
		base := nth(2, c)
		disp := nth(3, c)
		k := alCat(func() any { if alEq(op, alSym("add-i")) { return "+" }; return "-" }(), alCat(alStr(base), alCat(":", alStr(disp))))
		if ((!((defM & alWrap(alShl(1, base))) == 0)) ||
			((hLin & alWrap(alShl(1, base))) == 0) ||
			alHas(km, k)) {
			return xaBeA64LhAssign(
				alTail(cands),
				defM,
				hLin,
				busyM,
				tail,
				jtail,
				lblM,
				linM,
				callUseM,
				singleRetP,
				rawMvP,
				r,
				lim,
				km,
				pins,
			)
		} else {
			fr := xaBeA64LhFindFree(r, busyM, tail, jtail, lblM, linM, callUseM, singleRetP, rawMvP)
			if (fr < 0) {
				return alCons(km, reverse(pins))
			} else {
				return xaBeA64LhAssign(
					alTail(cands),
					defM,
					hLin,
					(busyM | alWrap(alShl(1, fr))),
					tail,
					jtail,
					lblM,
					linM,
					callUseM,
					singleRetP,
					rawMvP,
					alWrap((fr + 1)),
					alWrap((lim - 1)),
					alPut(km, k, fr),
					alCons([]any{op, fr, base, disp}, pins),
				)
			}
		}
	}
}

// Find next free caller-saved GPR `r in [r0..15]` not in `busy-m` and proven dead at loop fallthrough `tail` and `jtail`.
// local
func xaBeA64LhFindFree(r int64, busyM int64, tail any, jtail any, lblM any, linM any, callUseM any, singleRetP any, rawMvP any) any {
	if (r >= 16) {
		return -1
	} else if (((busyM & alWrap(alShl(1, r))) == 0) &&
		((tail == nil) ||
			alTruthy(xaBeA64PpDeadAfterP(r, tail, lblM, linM, callUseM, singleRetP, singleRetP, rawMvP, 32))) &&
		((jtail == nil) ||
			alTruthy(xaBeA64PpDeadAfterP(r, jtail, lblM, linM, callUseM, singleRetP, singleRetP, rawMvP, 32)))) {
		return r
	} else {
		return xaBeA64LhFindFree(alWrap((r + 1)), busyM, tail, jtail, lblM, linM, callUseM, singleRetP, rawMvP)
	}
}

// Record `(cand-pos -> hoisted-reg)` entries in `rw-m` for all candidates whose key was assigned in `km`.
// local
func xaBeA64LhRecordRw(cands any, km any, rwM any) any {
	if (cands == nil) {
		return rwM
	} else {
		c := alHead(cands)
		k := alCat(func() any { if alEq(nth(1, c), alSym("add-i")) { return "+" }; return "-" }(), alCat(alStr(nth(2, c)), alCat(":", alStr(nth(3, c)))))
		return xaBeA64LhRecordRw(
			alTail(cands),
			km,
			func() any { if alHas(km, k) { return alPut(rwM, nth(0, c), alGet(km, k)) }; return rwM }(),
		)
	}
}

// Classify loop entry shape for header `i` (`(lbl lbl)`) with backedge `be`: returns `(list ins-pos entry-lbl ex-lbl allow-cd jpos)` or nil.
// local
func xaBeA64LhEntryPlan(v any, i int64, be int64, minPos int64, lbl any, lpos any, jsrc any) any {
	prev := alVecRef(v, alWrap((i - 1)))
	pop := alHead(prev)
	prevUncond := func() any {
		__xar_case_k := pop
		switch __xar_case_k {
		case alSym("b"), alSym("b-far"), alSym("ret"), alSym("br"), alSym("brk"):
			return true
		default:
			return nil
		}
	}()
	if (!alTruthy(prevUncond)) {
		return []any{i, lbl, nil, true, -1}
	} else if (alEq(pop, alSym("b")) &&
		alHas(lpos, alHead(alTail(prev))) &&
		alTruthy(func() any {
			tp := alGet(lpos, alHead(alTail(prev)))
			return ((tp > i) && (tp <= be))
		}()) &&
		(alWrap((i - 1)) >= minPos)) {
		return []any{alWrap((i - 1)), alHead(alTail(prev)), alHead(alTail(prev)), nil, -1}
	} else {
		jp := func() any { if alHas(jsrc, lbl) { return xaBeA64LhFindOutJsrc(alGet(jsrc, lbl), i, be, -1) }; return -1 }()
		if ((jp >= minPos) && (jp < i)) {
			return []any{jp, lbl, lbl, nil, jp}
		} else {
			return nil
		}
	}
}

// Find the maximum backedge jump index `p > h` from pre-indexed jump source list `xs`, or -1 in O(deg(lbl)).
// local
func xaBeA64LhMaxBe(xs any, h int64, best int64) any {
	if (xs == nil) {
		return best
	} else {
		p := alHead(xs)
		return xaBeA64LhMaxBe(
			alTail(xs),
			h,
			func() any { if ((p > h) && (p > best)) { return p }; return best }(),
		)
	}
}

// Walk AArch64 IR vector `v`, planning hoisted `(ins-pos -> pins)` and `(cand-pos -> reg)` rewrites for single-entry loops.
// local
func xaBeA64LhWalk(v any, i int64, n int64, minPos int64, lpos any, jcnt any, jsrc any, lblM any, linM any, callUseM any, singleRetP any, rawMvP any, preM any, rwM any) any {
	if (i >= n) {
		return alCons(preM, rwM)
	} else {
		ins := alVecRef(v, i)
		op := alHead(ins)
		if (alEq(op, alSym("lbl")) && (i > 0) && alHas(jcnt, alHead(alTail(ins)))) {
			lbl := alHead(alTail(ins))
			be := func() any { if alHas(jsrc, lbl) { return xaBeA64LhMaxBe(alGet(jsrc, lbl), i, -1) }; return -1 }()
			ep := func() any { if (be > i) { return xaBeA64LhEntryPlan(v, i, be, minPos, lbl, lpos, jsrc) }; return nil }()
			ci := func() any { if (ep == nil) { return nil }; return xaBeA64LhCycleInfo(v, i, be, lbl, lpos) }()
			sc := func() any {
				if (ci == nil) {
					return nil
				} else {
					return xaBeA64LhScanLoop(
						v,
						i,
						i,
						be,
						n,
						lpos,
						jcnt,
						jsrc,
						lblM,
						linM,
						callUseM,
						singleRetP,
						rawMvP,
						alHead(ci),
						alTail(ci),
						nth(2, ep),
						nth(3, ep),
						0,
						0,
						0,
						0,
						map[any]any{},
						nil,
						nil,
					)
				}
			}()
			if (sc == nil) {
				return xaBeA64LhWalk(
					v,
					alWrap((i + 1)),
					n,
					minPos,
					lpos,
					jcnt,
					jsrc,
					lblM,
					linM,
					callUseM,
					singleRetP,
					rawMvP,
					preM,
					rwM,
				)
			} else {
				insPos := nth(0, ep)
				entryLbl := nth(1, ep)
				jpos := nth(4, ep)
				defM := nth(0, sc)
				tchM := nth(1, sc)
				exM := nth(2, sc)
				cands := nth(3, sc)
				hLin := xaBeA64LhLiveAt(entryLbl, lblM, linM)
				ju := func() any { if (jpos >= 0) { return (xaBeA64PeepLiveUd(alVecRef(v, jpos), 0, 0, nil) & 536870911) }; return 0 }()
				busyM := (hLin | (tchM | (exM | ju)))
				ftP := (!(alEq(alHead(alVecRef(v, be)), alSym("b"))))
				tail := func() any {
					if (alTruthy(ftP) && (alWrap((be + 1)) < n)) {
						return xaAirOptLvVecToList(
							v,
							alWrap((be + 1)),
							func() any { if (alWrap((be + 36)) < n) { return alWrap((be + 36)) }; return n }(),
							nil,
						)
					} else {
						return nil
					}
				}()
				jtail := func() any {
					if ((jpos >= 0) && (!(alEq(alHead(alVecRef(v, jpos)), alSym("b")))) && (alWrap((jpos + 1)) < n)) {
						return xaAirOptLvVecToList(
							v,
							alWrap((jpos + 1)),
							func() any { if (alWrap((jpos + 36)) < n) { return alWrap((jpos + 36)) }; return n }(),
							nil,
						)
					} else {
						return nil
					}
				}()
				as := xaBeA64LhAssign(
					reverse(cands),
					defM,
					hLin,
					busyM,
					tail,
					jtail,
					lblM,
					linM,
					callUseM,
					singleRetP,
					rawMvP,
					0,
					4,
					map[any]any{},
					nil,
				)
				km := alHead(as)
				pins := alTail(as)
				if ((pins == nil) || alHas(preM, insPos)) {
					return xaBeA64LhWalk(
						v,
						alWrap((i + 1)),
						n,
						minPos,
						lpos,
						jcnt,
						jsrc,
						lblM,
						linM,
						callUseM,
						singleRetP,
						rawMvP,
						preM,
						rwM,
					)
				} else {
					return xaBeA64LhWalk(
						v,
						alWrap((be + 1)),
						n,
						alWrap((be + 1)),
						lpos,
						jcnt,
						jsrc,
						lblM,
						linM,
						callUseM,
						singleRetP,
						rawMvP,
						alPut(preM, insPos, pins),
						xaBeA64LhRecordRw(cands, km, rwM),
					)
				}
			}
		} else {
			return xaBeA64LhWalk(
				v,
				alWrap((i + 1)),
				n,
				minPos,
				lpos,
				jcnt,
				jsrc,
				lblM,
				linM,
				callUseM,
				singleRetP,
				rawMvP,
				preM,
				rwM,
			)
		}
	}
}

// Emit rewritten AArch64 IR inserting hoisted `pre-m[i]` insns before `v[i]` and rewriting `rw-m[i]` loads/stores.
// local
func xaBeA64LhApply(v any, i int64, n int64, preM any, rwM any, acc any) any {
	if (i >= n) {
		return reverse(acc)
	} else {
		acc1 := func() any { if alHas(preM, i) { return xaRevPrepend(alGet(preM, i), acc) }; return acc }()
		if (alHas(rwM, i) && (alWrap((i + 1)) < n)) {
			nx := alVecRef(v, alWrap((i + 1)))
			return xaBeA64LhApply(
				v,
				alWrap((i + 2)),
				n,
				preM,
				rwM,
				alCons([]any{alHead(nx), nth(1, nx), alGet(rwM, i), nth(3, nx), nth(4, nx)}, acc1),
			)
		} else {
			return xaBeA64LhApply(v, alWrap((i + 1)), n, preM, rwM, alCons(alVecRef(v, i), acc1))
		}
	}
}

// Hoist loop-invariant `(add-i/sub-i 16 base disp)` out of call-free single-entry AArch64 loops into dead caller-saved GPRs.
func xaBeA64PpHoistBaseOff(ir any, lblM any, linM any, callUseM any, singleRetP any, rawMvP any) any {
	v := xaAirListToVec(ir)
	n := alLen(v)
	if (n < 6) {
		return ir
	} else {
		ix := xaBeA64LhIndex(v, 0, n, map[any]any{}, map[any]any{})
		jsrc := xaBeA64CdJsrc(v, 0, n, map[any]any{})
		pl := xaBeA64LhWalk(
			v,
			0,
			n,
			0,
			alHead(ix),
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
		if (alLen(alHead(pl)) == 0) {
			return ir
		} else {
			return xaBeA64LhApply(v, 0, n, alHead(pl), alTail(pl), nil)
		}
	}
}

// Scan call-free function `v[0..n)` for `(add-i/sub-i 16 base disp); (ldr/str-r* ... 16 ...)` on incoming arg `base < 8`.
// Returns `(list tch-m first-def-m last-use-m cnt-m pos-m cands)` or nil if any non-trap call/indirect-branch exists.
// local
func xaBeA64AbScan(v any, i int64, n int64, lblM any, linM any, callUseM any, singleRetP any, rawMvP any, tchM int64, fdef any, luse any, cntM any, posM any, cands any) any {
	if (i >= n) {
		if pairp(cands) {
			return []any{tchM, fdef, luse, cntM, posM, cands}
		} else {
			return nil
		}
	} else {
		ins := alVecRef(v, i)
		op := alHead(ins)
		if (alEq(op, alSym("blr")) ||
			alEq(op, alSym("svc")) ||
			alEq(op, alSym("br")) ||
			(alEq(op, alSym("bl")) && (!alTruthy(xaBeA64CompactExitTrapP(alHead(alTail(ins))))))) {
			return nil
		} else {
			ud := xaBeA64PeepLiveUd(ins, 0, 0, nil)
			u := (ud & 536870911)
			d0 := alShr(ud, 29)
			d := func() any { if (alEq(op, alSym("movk")) && (nth(1, ins) < 29)) { return (d0 | alWrap(alShl(1, nth(1, ins)))) }; return d0 }()
			if (ud == 536870911) {
				return nil
			} else {
				tm1 := (tchM | (u | d))
				fd1 := xaBeA64AbRecFdef(0, d, i, fdef)
				hit := alAnd(
					(alEq(op, alSym("add-i")) || alEq(op, alSym("sub-i"))),
					func() any {
						return alAnd(
							alEqual(nth(1, ins), 16),
							func() any {
								return alAnd(
									(nth(2, ins) >= 0),
									func() any {
										return alAnd(
											(nth(2, ins) < 8),
											func() any {
												return alAnd(
													(alWrap((i + 1)) < n),
													func() any {
														return alAnd(
															func() any {
																nx := alVecRef(v, alWrap((i + 1)))
																return alAnd(
																	xaBeA64LhRegoffOpP(alHead(nx)),
																	func() any {
																		return (alEqual(nth(2, nx), 16) &&
																			(!(alEqual(nth(3, nx), 16))) &&
																			((!alTruthy(xaBeA64LhRegoffStP(alHead(nx)))) || (!(alEqual(nth(1, nx), 16)))))
																	},
																)
															}(),
															func() any {
																return func() any {
																	p2 := alWrap((i + 2))
																	e2 := func() any { if (alWrap((p2 + 130)) < n) { return alWrap((p2 + 130)) }; return n }()
																	t16 := xaAirOptLvVecToList(v, p2, e2, nil)
																	return xaBeA64PpDeadAfterP(16, t16, lblM, linM, callUseM, singleRetP, singleRetP, rawMvP, 128)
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
				k := func() any { if alTruthy(hit) { return alCat(func() any { if alEq(op, alSym("add-i")) { return "+" }; return "-" }(), alCat(alStr(nth(2, ins)), alCat(":", alStr(nth(3, ins))))) }; return nil }()
				lu1 := func() any { if alTruthy(hit) { return alPut(luse, nth(2, ins), i) }; return luse }()
				cm1 := func() any { if alTruthy(hit) { return alPut(cntM, k, alWrap((func() any { if alHas(cntM, k) { return alGet(cntM, k) }; return 0 }() + 1))) }; return cntM }()
				pm1 := func() any { if alTruthy(hit) { return alPut(posM, i, k) }; return posM }()
				c1 := func() any { if (alTruthy(hit) && (alGet(cm1, k) == 2)) { return alCons([]any{k, op, nth(2, ins), nth(3, ins)}, cands) }; return cands }()
				return xaBeA64AbScan(
					v,
					alWrap((i + 1)),
					n,
					lblM,
					linM,
					callUseM,
					singleRetP,
					rawMvP,
					tm1,
					fd1,
					lu1,
					cm1,
					pm1,
					c1,
				)
			}
		}
	}
}

// Record first write index `i` for every arg register `0..7` present in def-mask `d`.
// local
func xaBeA64AbRecFdef(r int64, d int64, i int64, fdef any) any {
	if (r >= 8) {
		return fdef
	} else if ((!((d & alWrap(alShl(1, r))) == 0)) && (!(alHas(fdef, r)))) {
		return xaBeA64AbRecFdef(alWrap((r + 1)), d, i, alPut(fdef, r, i))
	} else {
		return xaBeA64AbRecFdef(alWrap((r + 1)), d, i, fdef)
	}
}

// True when no branch at index `>= cut` in `v[cut..n)` targets any label at index `< cut`.
// local
func xaBeA64AbNoBackedgeP(v any, i int64, n int64, cut int64, lpos any) any {
	if (i >= n) {
		return true
	} else {
		tgt := xaBeA64LhJmpTgt(alVecRef(v, i))
		if ((!(tgt == nil)) && alHas(lpos, tgt) && (alGet(lpos, tgt) < cut)) {
			return nil
		} else {
			return xaBeA64AbNoBackedgeP(v, alWrap((i + 1)), n, cut, lpos)
		}
	}
}

// Insertion index right after entry label (and optional 3-insn stack-check prologue), only for frameless entries.
// local
func xaBeA64AbInsPos(v any, n int64) any {
	p := func() any {
		if ((n >= 5) &&
			alEq(alHead(alVecRef(v, 0)), alSym("lbl")) &&
			alEq(alHead(alVecRef(v, 1)), alSym("ldr-x")) &&
			alEqual(nth(1, alVecRef(v, 1)), 16) &&
			alEqual(nth(2, alVecRef(v, 1)), 28) &&
			alEq(alHead(alVecRef(v, 2)), alSym("cmp-sp")) &&
			alEq(alHead(alVecRef(v, 3)), alSym("bcond"))) {
			return 4
		} else if ((n >= 2) && alEq(alHead(alVecRef(v, 0)), alSym("lbl"))) {
			return 1
		} else {
			return -1
		}
	}()
	if ((p >= 0) &&
		(!(alEq(alHead(alVecRef(v, p)), alSym("stp-pre")))) &&
		(!(alEq(alHead(alVecRef(v, p)), alSym("sub-i"))))) {
		return p
	} else {
		return -1
	}
}

// Assign free AAPCS64 temporary GPRs `x9..x15` to repeated unmodified arg-base pairs `(op base disp)`.
// local
func xaBeA64AbAssign(cands any, tchM int64, fdef any, luse any, v any, n int64, lpos any, r int64, km any, pins any) any {
	if ((cands == nil) || (r >= 16)) {
		return alCons(km, reverse(pins))
	} else if (!((tchM & alWrap(alShl(1, r))) == 0)) {
		return xaBeA64AbAssign(cands, tchM, fdef, luse, v, n, lpos, alWrap((r + 1)), km, pins)
	} else {
		c := alHead(cands)
		k := nth(0, c)
		op := nth(1, c)
		base := nth(2, c)
		disp := nth(3, c)
		fd := func() any { if alHas(fdef, base) { return alGet(fdef, base) }; return n }()
		lu := func() any { if alHas(luse, base) { return alGet(luse, base) }; return -1 }()
		ok := alAnd(
			(fd > lu),
			func() any {
				return alOr((fd >= n), func() any { return xaBeA64AbNoBackedgeP(v, fd, n, fd, lpos) })
			},
		)
		if (!alTruthy(ok)) {
			return xaBeA64AbAssign(alTail(cands), tchM, fdef, luse, v, n, lpos, r, km, pins)
		} else {
			return xaBeA64AbAssign(
				alTail(cands),
				(tchM | alWrap(alShl(1, r))),
				fdef,
				luse,
				v,
				n,
				lpos,
				alWrap((r + 1)),
				alPut(km, k, r),
				alCons([]any{op, r, base, disp}, pins),
			)
		}
	}
}

// Emit rewritten call-free function `v[0..n)` inserting hoisted `pins` at `ins-pos` and replacing `pos-m` uses.
// local
func xaBeA64AbEmit(v any, i int64, n int64, insPos int64, pins any, km any, posM any, acc any) any {
	if (i >= n) {
		return reverse(acc)
	} else {
		a0 := func() any { if (i == insPos) { return xaRevPrepend(pins, acc) }; return acc }()
		if (alHas(posM, i) && alHas(km, alGet(posM, i)) && (alWrap((i + 1)) < n)) {
			nx := alVecRef(v, alWrap((i + 1)))
			rt := alGet(km, alGet(posM, i))
			return xaBeA64AbEmit(
				v,
				alWrap((i + 2)),
				n,
				insPos,
				pins,
				km,
				posM,
				alCons([]any{alHead(nx), nth(1, nx), rt, nth(3, nx), nth(4, nx)}, a0),
			)
		} else {
			return xaBeA64AbEmit(v, alWrap((i + 1)), n, insPos, pins, km, posM, alCons(alVecRef(v, i), a0))
		}
	}
}

// Hoist repeated `add/sub x16, arg, #disp` in frameless call-free functions into unused caller-saved `x9..x15` (100% veneer-safe).
func xaBeA64PpHoistArgBase(ir any, lblM any, linM any, callUseM any, singleRetP any, rawMvP any) any {
	v := xaAirListToVec(ir)
	n := alLen(v)
	ipos := xaBeA64AbInsPos(v, n)
	if ((n < 8) || (ipos < 0)) {
		return ir
	} else {
		sc := xaBeA64AbScan(
			v,
			0,
			n,
			lblM,
			linM,
			callUseM,
			singleRetP,
			rawMvP,
			0,
			map[any]any{},
			map[any]any{},
			map[any]any{},
			map[any]any{},
			nil,
		)
		if (sc == nil) {
			return ir
		} else {
			ix := xaBeA64LhIndex(v, 0, n, map[any]any{}, map[any]any{})
			as := xaBeA64AbAssign(
				reverse(nth(5, sc)),
				nth(0, sc),
				nth(1, sc),
				nth(2, sc),
				v,
				n,
				alHead(ix),
				9,
				map[any]any{},
				nil,
			)
			km := alHead(as)
			pins := alTail(as)
			if (pins == nil) {
				return ir
			} else {
				return xaBeA64AbEmit(v, 0, n, ipos, pins, km, nth(4, sc), nil)
			}
		}
	}
}

// Fold paired `movz`/`movn` constants (`a`, `b` differing by `-a`, `~a`, or `a+1`) + `csel` into `csneg`/`csinv`/`csinc`, or nil.
// local
func xaBeA64PeepFoldCselImmOp(ins any, o0 any, csel any) any {
	op0 := alHead(ins)
	op1 := alHead(o0)
	a := nth(1, ins)
	v := nth(2, ins)
	sh0 := nth(3, ins)
	b := nth(1, o0)
	v2 := nth(2, o0)
	sh1 := nth(3, o0)
	dst := nth(1, csel)
	r1 := nth(2, csel)
	r2 := nth(3, csel)
	cc := nth(4, csel)
	if (!((a >= 0) &&
		(a <= 25) &&
		(b >= 0) &&
		(b <= 25) &&
		(!(a == b)) &&
		alEqual(sh0, 0) &&
		alEqual(sh1, 0) &&
		(xaBeA64CcCode(cc) < 14))) {
		return nil
	} else {
		cop := func() any {
			if (alEq(op0, alSym("movz")) && alEq(op1, alSym("movn")) && (v > 0) && (v2 == alWrap((v - 1)))) {
				return alSym("csneg")
			} else if (alEq(op0, alSym("movz")) && alEq(op1, alSym("movn")) && (v2 == v)) {
				return alSym("csinv")
			} else if (alEq(op0, alSym("movz")) && alEq(op1, alSym("movz")) && (v2 == alWrap((v + 1)))) {
				return alSym("csinc")
			} else if (alEq(op0, alSym("movn")) && alEq(op1, alSym("movz")) && (v2 == alWrap((v + 1)))) {
				return alSym("csneg")
			} else if (alEq(op0, alSym("movn")) && alEq(op1, alSym("movz")) && (v2 == v)) {
				return alSym("csinv")
			} else if (alEq(op0, alSym("movn")) && alEq(op1, alSym("movn")) && (v > 0) && (v2 == alWrap((v - 1)))) {
				return alSym("csinc")
			} else {
				return nil
			}
		}()
		if (cop == nil) {
			return nil
		} else if (alEqual(r1, a) && alEqual(r2, b)) {
			return []any{cop, dst, a, a, cc}
		} else if (alEqual(r1, b) && alEqual(r2, a)) {
			return []any{cop, dst, a, a, xaBeA64InvertCc(cc)}
		} else {
			return nil
		}
	}
}

// Fold 3/4-insn `neg-r`/`mvn-r`/`add-i 1` + pure `cmp` + `csel` and paired `movz`/`movn` + `[pure cmp]` + `csel` into `csneg`/`csinv`/`csinc`.
func xaBeA64PeepFoldCselFuse3(ins any, out any, lout any) any {
	op := alHead(ins)
	o0 := alHead(out)
	o1 := alHead(alTail(out))
	tailOut := alTail(alTail(out))
	tailLout := alTail(alTail(lout))
	laft := alHead(alTail(lout))
	if (alEq(op, alSym("neg-r")) || alEq(op, alSym("mvn-r")) || alEq(op, alSym("add-i"))) {
		d := nth(1, ins)
		if ((d >= 0) &&
			(d <= 25) &&
			alTruthy(xaBeA64PeepPureCmpP(alHead(o0))) &&
			alEq(alHead(o1), alSym("csel")) &&
			((xaBeA64PeepLiveUd(o0, 0, 0, nil) & xaBeA64PeepGbit(d)) == 0) &&
			(alEqual(nth(1, o1), d) || ((laft & xaBeA64PeepGbit(d)) == 0))) {
			fused := xaBeA64PeepFoldCselOp(ins, o1)
			if (fused == nil) {
				return nil
			} else {
				return []any{alSym("cselcmp"), o0, fused, tailOut, tailLout, laft}
			}
		} else {
			return nil
		}
	} else if ((alEq(op, alSym("movz")) || alEq(op, alSym("movn"))) &&
		(alEq(alHead(o0), alSym("movz")) || alEq(alHead(o0), alSym("movn")))) {
		b := nth(1, o0)
		if ((b >= 0) &&
			(b <= 25) &&
			alEq(alHead(o1), alSym("csel")) &&
			(alEqual(nth(1, o1), b) || ((laft & xaBeA64PeepGbit(b)) == 0))) {
			fused := xaBeA64PeepFoldCselImmOp(ins, o0, o1)
			if (fused == nil) {
				return nil
			} else {
				return []any{alSym("cselimm"), ins, fused, tailOut, tailLout, laft}
			}
		} else if ((b >= 0) &&
			(b <= 25) &&
			alTruthy(xaBeA64PeepPureCmpP(alHead(o1))) &&
			pairp(tailOut) &&
			alEq(alHead(alHead(tailOut)), alSym("csel")) &&
			((xaBeA64PeepLiveUd(o1, 0, 0, nil) & xaBeA64PeepGbit(b)) == 0) &&
			alTruthy(func() any {
				o2 := alHead(tailOut)
				lAft2 := alHead(tailLout)
				return (alEqual(nth(1, o2), b) || ((lAft2 & xaBeA64PeepGbit(b)) == 0))
			}())) {
			o2 := alHead(tailOut)
			fused := xaBeA64PeepFoldCselImmOp(ins, o0, o2)
			if (fused == nil) {
				return nil
			} else {
				lAft2 := alHead(tailLout)
				ud2 := xaBeA64PeepLiveUd(fused, 0, 0, nil)
				lBef2 := ((lAft2 & (536870911 ^ alShr(ud2, 29))) | (ud2 & 536870911))
				return []any{alSym("cselimm4"), ins, o1, alCons(fused, alTail(tailOut)), tailLout, lBef2}
			}
		} else {
			return nil
		}
	} else {
		return nil
	}
}

