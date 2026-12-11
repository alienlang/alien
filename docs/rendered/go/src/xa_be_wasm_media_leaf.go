// [Alien pure view (go) | 39 fns, 0 structs | 1 effectful]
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
	default:
		return alEq(a, b)
	}
}
func alWrap(x int64) int64 { return (x << 3) >> 3 } // 61-bit fixnum wrap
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
func alPut(m any, k, v any) any {
	if mp, ok := m.(map[any]any); ok {
		out := make(map[any]any, len(mp)+1)
		for mk, mv := range mp { out[mk] = mv }
		out[k] = v
		return out
	}
	return m
}

// Emit a 0xFD-prefixed SIMD128 memory instruction with `(align, offset)` memarg.
// local
func xaR4wVmem(sub any, align any, off any, acc any) any {
	return xaObjWasmUleb(off, xaObjWasmUleb(align, xaObjWasmSimd(sub, acc)))
}

// Emit `v128.load align=0 offset=off`.
// local
func xaR4wVld(off any, acc any) any {
	return xaR4wVmem(0, 0, off, acc)
}

// Emit `v128.store align=0 offset=off`.
// local
func xaR4wVst(off any, acc any) any {
	return xaR4wVmem(11, 0, off, acc)
}

// Emit `i8x16.shuffle` with 16 lane-index immediate bytes.
// local
func xaR4wShuf(lanes any, acc any) any {
	return xaObjWasmSimdBytes(13, lanes, acc)
}

// Emit `v128.const` with 16 raw immediate bytes.
// local
func xaR4wVconst(bs any, acc any) any {
	return xaObjWasmSimdBytes(12, bs, acc)
}

// Emit `v128.const` all-zero vector.
// local
func xaR4wVzero(acc any) any {
	return xaR4wVconst([]any{0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0}, acc)
}

// Emit `local.set dst (i32.wrap_i64 (local.get src))`.
// local
func xaR4wWrap(src any, dst any, acc any) any {
	return xaBeWasmAsm(acc, lget(src), op(167), lset(dst))
}

// Emit `local.set loc (i32.add (local.get loc) (i32.const imm))`.
// local
func xaR4wAdd32(loc any, imm any, acc any) any {
	return xaBeWasmAsm(acc, lget(loc), i32(imm), op(106), lset(loc))
}

// Emit `if ((local.tee loc (i32.sub (local.get loc) step)) > 0) br_if 0`.
// local
func xaR4wLoopDec(loc any, step any, acc any) any {
	return xaBeWasmAsm(acc, lget(loc), i32(step), op(107), ltee(loc), i32(0), op(74), xaObjWasmBrIf(0))
}

// Emit a list of `n` repeated valtype bytes onto `acc`.
// local
func xaR4wRep(n any, vt any, acc any) any {
	if (n <= 0) {
		return acc
	} else {
		return xaR4wRep(alWrap((n - 1)), vt, alCons(vt, acc))
	}
}

// Emit one 16B/iter SIMD128 byte-op loop for `rt_r4_byte_op_hw` (locals: 6=dp, 7=ap, 8=bp, 9=rem, 11=va, 12=vb, 13=vone).
// local
func xaR4wByteOpLoop(kind any, acc any) any {
	a0 := xaBeWasmAsm(acc, xaObjWasmLoop(64), lget(6), lget(7), xaR4wVld(0), lget(8), xaR4wVld(0))
	a1 := func() any {
		if (kind == 0) {
			return xaObjWasmSimd(110, a0)
		} else if (kind == 1) {
			return xaObjWasmSimd(113, a0)
		} else if (kind == 2) {
			return xaBeWasmAsm(
				a0,
				lset(12),
				lset(11),
				lget(11),
				lget(12),
				xaObjWasmSimd(123),
				lget(11),
				lget(12),
				xaObjWasmSimd(81),
				lget(13),
				xaObjWasmSimd(78),
				xaObjWasmSimd(113),
			)
		} else if (kind == 3) {
			return xaBeWasmAsm(
				a0,
				lset(12),
				lset(11),
				lget(11),
				lget(12),
				xaObjWasmSimd(121),
				lget(11),
				lget(12),
				xaObjWasmSimd(119),
				xaObjWasmSimd(113),
			)
		} else if (kind == 4) {
			return xaObjWasmSimd(119, a0)
		} else {
			return xaObjWasmSimd(121, a0)
		}
	}()
	return xaBeWasmAsm(
		a1,
		xaR4wVst(0),
		xaR4wAdd32(6, 16),
		xaR4wAdd32(7, 16),
		xaR4wAdd32(8, 16),
		xaR4wLoopDec(9, 16),
		end(),
	)
}

// Emit `rt_r4_byte_op_hw(op, dst, a, b, cnt16, mode) -> 0` using 16B/iter SIMD128 ops 0..5.
// local
func xaR4wByteOpRec() any {
	body := xaBeWasmAsm(
		nil,
		xaR4wWrap(1, 6),
		xaR4wWrap(2, 7),
		xaR4wWrap(3, 8),
		xaR4wWrap(4, 9),
		xaR4wWrap(0, 10),
		lget(10),
		op(69),
		if_(64),
		xaR4wByteOpLoop(0),
		else_(),
		lget(10),
		i32(1),
		op(70),
		if_(64),
		xaR4wByteOpLoop(1),
		else_(),
		lget(10),
		i32(2),
		op(70),
		if_(64),
		i32(1),
		xaObjWasmSimd(15),
		lset(13),
		xaR4wByteOpLoop(2),
		else_(),
		lget(10),
		i32(3),
		op(70),
		if_(64),
		xaR4wByteOpLoop(3),
		else_(),
		lget(10),
		i32(4),
		op(70),
		if_(64),
		xaR4wByteOpLoop(4),
		else_(),
		xaR4wByteOpLoop(5),
		end(),
		end(),
		end(),
		end(),
		end(),
		i64(0),
	)
	return []any{
		"rt_r4_byte_op_hw",
		xaR4wRep(6, 126, nil),
		[]any{126},
		[]any{127, 127, 127, 127, 127, 123, 123, 123},
		body,
	}
}

// Pack one 3-bit swizzle lane `k` (0..3) from local 7 (`perm`) into locals 9 (`idx4`) and 10 (`or4`).
// local
func xaR4wSwizzleLane(k any, acc any) any {
	sh := alWrap((k * 3))
	bsh := alWrap((k * 8))
	return xaBeWasmAsm(
		acc,
		lget(7),
		i32(sh),
		op(118),
		i32(7),
		op(113),
		ltee(11),
		i32(4),
		op(72),
		if_(127),
		lget(11),
		else_(),
		i32(255),
		end(),
		i32(bsh),
		op(116),
		lget(9),
		op(114),
		lset(9),
		lget(11),
		i32(5),
		op(70),
		if_(64),
		lget(10),
		i32(255),
		i32(bsh),
		op(116),
		op(114),
		lset(10),
		end(),
	)
}

// Emit `rt_r4_swizzle4_hw(dst, src, perm, cnt_px4, mode) -> 0` using `i8x16.swizzle` + `v128.or` at 4 px/iter.
// local
func xaR4wSwizzle4Rec() any {
	body := xaBeWasmAsm(
		nil,
		xaR4wWrap(0, 5),
		xaR4wWrap(1, 6),
		xaR4wWrap(2, 7),
		xaR4wWrap(3, 8),
		xaR4wSwizzleLane(0),
		xaR4wSwizzleLane(1),
		xaR4wSwizzleLane(2),
		xaR4wSwizzleLane(3),
		lget(9),
		xaObjWasmSimd(17),
		xaR4wVconst([]any{0, 0, 0, 0, 4, 4, 4, 4, 8, 8, 8, 8, 12, 12, 12, 12}),
		xaObjWasmSimd(112),
		lset(12),
		lget(10),
		xaObjWasmSimd(17),
		lset(13),
		xaObjWasmLoop(64),
		lget(5),
		lget(6),
		xaR4wVld(0),
		lget(12),
		xaObjWasmSimd(14),
		lget(13),
		xaObjWasmSimd(80),
		xaR4wVst(0),
		xaR4wAdd32(5, 16),
		xaR4wAdd32(6, 16),
		xaR4wLoopDec(8, 4),
		end(),
		i64(0),
	)
	return []any{
		"rt_r4_swizzle4_hw",
		xaR4wRep(5, 126, nil),
		[]any{126},
		[]any{127, 127, 127, 127, 127, 127, 127, 123, 123},
		body,
	}
}

// Emit the 2-channel 16-pixel deinterleave loop onto `acc` (6=d0, 7=d1, 10=sp, 11=rem, 14=v0, 15=v1).
// local
func xaR4wDeint2Loop(acc any) any {
	return xaBeWasmAsm(
		acc,
		xaObjWasmLoop(64),
		lget(10),
		xaR4wVld(0),
		lset(14),
		lget(10),
		xaR4wVld(16),
		lset(15),
		lget(6),
		lget(14),
		lget(15),
		xaR4wShuf([]any{0, 2, 4, 6, 8, 10, 12, 14, 16, 18, 20, 22, 24, 26, 28, 30}),
		xaR4wVst(0),
		lget(7),
		lget(14),
		lget(15),
		xaR4wShuf([]any{1, 3, 5, 7, 9, 11, 13, 15, 17, 19, 21, 23, 25, 27, 29, 31}),
		xaR4wVst(0),
		xaR4wAdd32(6, 16),
		xaR4wAdd32(7, 16),
		xaR4wAdd32(10, 32),
		xaR4wLoopDec(11, 16),
		end(),
	)
}

// Emit the 3-channel 16-pixel deinterleave loop onto `acc` (6..8=d0..d2, 10=sp, 11=rem, 14..16=v0..v2).
// local
func xaR4wDeint3Loop(acc any) any {
	return xaBeWasmAsm(
		acc,
		xaObjWasmLoop(64),
		lget(10),
		xaR4wVld(0),
		lset(14),
		lget(10),
		xaR4wVld(16),
		lset(15),
		lget(10),
		xaR4wVld(32),
		lset(16),
		lget(6),
		lget(14),
		lget(15),
		xaR4wShuf([]any{0, 3, 6, 9, 12, 15, 18, 21, 24, 27, 30, 0, 0, 0, 0, 0}),
		lget(16),
		xaR4wShuf([]any{0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 17, 20, 23, 26, 29}),
		xaR4wVst(0),
		lget(7),
		lget(14),
		lget(15),
		xaR4wShuf([]any{1, 4, 7, 10, 13, 16, 19, 22, 25, 28, 31, 0, 0, 0, 0, 0}),
		lget(16),
		xaR4wShuf([]any{0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 18, 21, 24, 27, 30}),
		xaR4wVst(0),
		lget(8),
		lget(14),
		lget(15),
		xaR4wShuf([]any{2, 5, 8, 11, 14, 17, 20, 23, 26, 29, 0, 0, 0, 0, 0, 0}),
		lget(16),
		xaR4wShuf([]any{0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 16, 19, 22, 25, 28, 31}),
		xaR4wVst(0),
		xaR4wAdd32(6, 16),
		xaR4wAdd32(7, 16),
		xaR4wAdd32(8, 16),
		xaR4wAdd32(10, 48),
		xaR4wLoopDec(11, 16),
		end(),
	)
}

// Emit the 4-channel 16-pixel deinterleave loop onto `acc` (6..9=d0..d3, 10=sp, 11=rem, 14..21=v0..v3,t0..t3).
// local
func xaR4wDeint4Loop(acc any) any {
	lo8 := []any{0, 1, 2, 3, 4, 5, 6, 7, 16, 17, 18, 19, 20, 21, 22, 23}
	hi8 := []any{8, 9, 10, 11, 12, 13, 14, 15, 24, 25, 26, 27, 28, 29, 30, 31}
	g01 := []any{0, 4, 8, 12, 16, 20, 24, 28, 1, 5, 9, 13, 17, 21, 25, 29}
	g23 := []any{2, 6, 10, 14, 18, 22, 26, 30, 3, 7, 11, 15, 19, 23, 27, 31}
	return xaBeWasmAsm(
		acc,
		xaObjWasmLoop(64),
		lget(10),
		xaR4wVld(0),
		lset(14),
		lget(10),
		xaR4wVld(16),
		lset(15),
		lget(10),
		xaR4wVld(32),
		lset(16),
		lget(10),
		xaR4wVld(48),
		lset(17),
		lget(14),
		lget(15),
		xaR4wShuf(g01),
		lset(18),
		lget(16),
		lget(17),
		xaR4wShuf(g01),
		lset(19),
		lget(14),
		lget(15),
		xaR4wShuf(g23),
		lset(20),
		lget(16),
		lget(17),
		xaR4wShuf(g23),
		lset(21),
		lget(6),
		lget(18),
		lget(19),
		xaR4wShuf(lo8),
		xaR4wVst(0),
		lget(7),
		lget(18),
		lget(19),
		xaR4wShuf(hi8),
		xaR4wVst(0),
		lget(8),
		lget(20),
		lget(21),
		xaR4wShuf(lo8),
		xaR4wVst(0),
		lget(9),
		lget(20),
		lget(21),
		xaR4wShuf(hi8),
		xaR4wVst(0),
		xaR4wAdd32(6, 16),
		xaR4wAdd32(7, 16),
		xaR4wAdd32(8, 16),
		xaR4wAdd32(9, 16),
		xaR4wAdd32(10, 64),
		xaR4wLoopDec(11, 16),
		end(),
	)
}

// Emit `rt_r4_deinterleave_hw(dst, dstr, src, ch, cnt16, mode) -> 0` using `i8x16.shuffle` at 16 px/iter.
// local
func xaR4wDeinterleaveRec() any {
	body := xaBeWasmAsm(
		nil,
		xaR4wWrap(0, 6),
		xaR4wWrap(1, 13),
		xaR4wWrap(2, 10),
		xaR4wWrap(3, 12),
		xaR4wWrap(4, 11),
		lget(6),
		lget(13),
		op(106),
		ltee(7),
		lget(13),
		op(106),
		ltee(8),
		lget(13),
		op(106),
		lset(9),
		lget(12),
		i32(2),
		op(70),
		if_(64),
		xaR4wDeint2Loop(),
		else_(),
		lget(12),
		i32(3),
		op(70),
		if_(64),
		xaR4wDeint3Loop(),
		else_(),
		xaR4wDeint4Loop(),
		end(),
		end(),
		i64(0),
	)
	return []any{
		"rt_r4_deinterleave_hw",
		xaR4wRep(6, 126, nil),
		[]any{126},
		xaR4wRep(8, 127, xaR4wRep(8, 123, nil)),
		body,
	}
}

// Emit the 2-channel 16-pixel interleave loop onto `acc` (6=dp, 7=s0, 8=s1, 11=rem, 14=c0, 15=c1).
// local
func xaR4wInt2Loop(acc any) any {
	return xaBeWasmAsm(
		acc,
		xaObjWasmLoop(64),
		lget(7),
		xaR4wVld(0),
		lset(14),
		lget(8),
		xaR4wVld(0),
		lset(15),
		lget(6),
		lget(14),
		lget(15),
		xaR4wShuf([]any{0, 16, 1, 17, 2, 18, 3, 19, 4, 20, 5, 21, 6, 22, 7, 23}),
		xaR4wVst(0),
		lget(6),
		lget(14),
		lget(15),
		xaR4wShuf([]any{8, 24, 9, 25, 10, 26, 11, 27, 12, 28, 13, 29, 14, 30, 15, 31}),
		xaR4wVst(16),
		xaR4wAdd32(6, 32),
		xaR4wAdd32(7, 16),
		xaR4wAdd32(8, 16),
		xaR4wLoopDec(11, 16),
		end(),
	)
}

// Emit the 3-channel 16-pixel interleave loop onto `acc` (6=dp, 7..9=s0..s2, 11=rem, 14..16=c0..c2).
// local
func xaR4wInt3Loop(acc any) any {
	return xaBeWasmAsm(
		acc,
		xaObjWasmLoop(64),
		lget(7),
		xaR4wVld(0),
		lset(14),
		lget(8),
		xaR4wVld(0),
		lset(15),
		lget(9),
		xaR4wVld(0),
		lset(16),
		lget(6),
		lget(14),
		lget(15),
		xaR4wShuf([]any{0, 16, 0, 1, 17, 0, 2, 18, 0, 3, 19, 0, 4, 20, 0, 5}),
		lget(16),
		xaR4wShuf([]any{0, 1, 16, 3, 4, 17, 6, 7, 18, 9, 10, 19, 12, 13, 20, 15}),
		xaR4wVst(0),
		lget(6),
		lget(14),
		lget(15),
		xaR4wShuf([]any{21, 0, 6, 22, 0, 7, 23, 0, 8, 24, 0, 9, 25, 0, 10, 26}),
		lget(16),
		xaR4wShuf([]any{0, 21, 2, 3, 22, 5, 6, 23, 8, 9, 24, 11, 12, 25, 14, 15}),
		xaR4wVst(16),
		lget(6),
		lget(14),
		lget(15),
		xaR4wShuf([]any{0, 11, 27, 0, 12, 28, 0, 13, 29, 0, 14, 30, 0, 15, 31, 0}),
		lget(16),
		xaR4wShuf([]any{26, 1, 2, 27, 4, 5, 28, 7, 8, 29, 10, 11, 30, 13, 14, 31}),
		xaR4wVst(32),
		xaR4wAdd32(6, 48),
		xaR4wAdd32(7, 16),
		xaR4wAdd32(8, 16),
		xaR4wAdd32(9, 16),
		xaR4wLoopDec(11, 16),
		end(),
	)
}

// Emit the 4-channel 16-pixel interleave loop onto `acc` (6=dp, 7..10=s0..s3, 11=rem, 14..21=c0..c3,t0..t3).
// local
func xaR4wInt4Loop(acc any) any {
	z0 := []any{0, 16, 1, 17, 2, 18, 3, 19, 4, 20, 5, 21, 6, 22, 7, 23}
	z1 := []any{8, 24, 9, 25, 10, 26, 11, 27, 12, 28, 13, 29, 14, 30, 15, 31}
	w0 := []any{0, 1, 16, 17, 2, 3, 18, 19, 4, 5, 20, 21, 6, 7, 22, 23}
	w1 := []any{8, 9, 24, 25, 10, 11, 26, 27, 12, 13, 28, 29, 14, 15, 30, 31}
	return xaBeWasmAsm(
		acc,
		xaObjWasmLoop(64),
		lget(7),
		xaR4wVld(0),
		lset(14),
		lget(8),
		xaR4wVld(0),
		lset(15),
		lget(9),
		xaR4wVld(0),
		lset(16),
		lget(10),
		xaR4wVld(0),
		lset(17),
		lget(14),
		lget(15),
		xaR4wShuf(z0),
		lset(18),
		lget(14),
		lget(15),
		xaR4wShuf(z1),
		lset(19),
		lget(16),
		lget(17),
		xaR4wShuf(z0),
		lset(20),
		lget(16),
		lget(17),
		xaR4wShuf(z1),
		lset(21),
		lget(6),
		lget(18),
		lget(20),
		xaR4wShuf(w0),
		xaR4wVst(0),
		lget(6),
		lget(18),
		lget(20),
		xaR4wShuf(w1),
		xaR4wVst(16),
		lget(6),
		lget(19),
		lget(21),
		xaR4wShuf(w0),
		xaR4wVst(32),
		lget(6),
		lget(19),
		lget(21),
		xaR4wShuf(w1),
		xaR4wVst(48),
		xaR4wAdd32(6, 64),
		xaR4wAdd32(7, 16),
		xaR4wAdd32(8, 16),
		xaR4wAdd32(9, 16),
		xaR4wAdd32(10, 16),
		xaR4wLoopDec(11, 16),
		end(),
	)
}

// Emit `rt_r4_interleave_hw(dst, src, sstr, ch, cnt16, mode) -> 0` using `i8x16.shuffle` at 16 px/iter.
// local
func xaR4wInterleaveRec() any {
	body := xaBeWasmAsm(
		nil,
		xaR4wWrap(0, 6),
		xaR4wWrap(1, 7),
		xaR4wWrap(2, 13),
		xaR4wWrap(3, 12),
		xaR4wWrap(4, 11),
		lget(7),
		lget(13),
		op(106),
		ltee(8),
		lget(13),
		op(106),
		ltee(9),
		lget(13),
		op(106),
		lset(10),
		lget(12),
		i32(2),
		op(70),
		if_(64),
		xaR4wInt2Loop(),
		else_(),
		lget(12),
		i32(3),
		op(70),
		if_(64),
		xaR4wInt3Loop(),
		else_(),
		xaR4wInt4Loop(),
		end(),
		end(),
		i64(0),
	)
	return []any{
		"rt_r4_interleave_hw",
		xaR4wRep(6, 126, nil),
		[]any{126},
		xaR4wRep(8, 127, xaR4wRep(8, 123, nil)),
		body,
	}
}

// Emit the 7-stride 16B lane loader for `rt_r4_macc_u8_hw` (12=cur_p, 13=stk, 23=v, 27=t0, 28=t1).
// local
func xaR4wMaccLoad(acc any) any {
	return xaBeWasmAsm(
		acc,
		lget(13),
		i32(1),
		op(70),
		if_(64),
		lget(12),
		xaR4wVld(0),
		lset(23),
		xaR4wAdd32(12, 16),
		else_(),
		lget(13),
		i32(-4),
		op(70),
		if_(64),
		lget(12),
		xaR4wVld(0),
		ltee(27),
		lget(27),
		xaR4wShuf([]any{0, 0, 2, 2, 4, 4, 6, 6, 8, 8, 10, 10, 12, 12, 14, 14}),
		lset(23),
		xaR4wAdd32(12, 16),
		else_(),
		lget(13),
		i32(-2),
		op(70),
		if_(64),
		lget(12),
		xaR4wVmem(93, 0, 0),
		ltee(27),
		lget(27),
		xaR4wShuf([]any{0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7}),
		lset(23),
		xaR4wAdd32(12, 8),
		else_(),
		lget(13),
		op(69),
		if_(64),
		lget(12),
		xaR4wVmem(7, 0, 0),
		lset(23),
		else_(),
		lget(13),
		i32(2),
		op(70),
		if_(64),
		lget(12),
		xaR4wVld(0),
		lget(12),
		xaR4wVld(16),
		xaR4wShuf([]any{0, 2, 4, 6, 8, 10, 12, 14, 16, 18, 20, 22, 24, 26, 28, 30}),
		lset(23),
		xaR4wAdd32(12, 32),
		else_(),
		lget(13),
		i32(3),
		op(70),
		if_(64),
		lget(12),
		xaR4wVld(0),
		lget(12),
		xaR4wVld(16),
		xaR4wShuf([]any{0, 3, 6, 9, 12, 15, 18, 21, 24, 27, 30, 0, 0, 0, 0, 0}),
		lget(12),
		xaR4wVld(32),
		xaR4wShuf([]any{0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 17, 20, 23, 26, 29}),
		lset(23),
		xaR4wAdd32(12, 48),
		else_(),
		lget(12),
		xaR4wVld(0),
		lget(12),
		xaR4wVld(16),
		xaR4wShuf([]any{0, 4, 8, 12, 16, 20, 24, 28, 0, 0, 0, 0, 0, 0, 0, 0}),
		lset(27),
		lget(12),
		xaR4wVld(32),
		lget(12),
		xaR4wVld(48),
		xaR4wShuf([]any{0, 4, 8, 12, 16, 20, 24, 28, 0, 0, 0, 0, 0, 0, 0, 0}),
		lset(28),
		lget(27),
		lget(28),
		xaR4wShuf([]any{0, 1, 2, 3, 4, 5, 6, 7, 16, 17, 18, 19, 20, 21, 22, 23}),
		lset(23),
		xaR4wAdd32(12, 64),
		end(),
		end(),
		end(),
		end(),
		end(),
		end(),
	)
}

// Emit `acc_loc = i32x4.add(acc_loc, i32x4.mul(extend(src_loc), vc))` for one quarter of 16 bytes.
// local
func xaR4wMaccQ(accLoc any, srcLoc any, extOp any, acc any) any {
	return xaBeWasmAsm(
		acc,
		lget(accLoc),
		lget(srcLoc),
		xaObjWasmSimd(extOp),
		lget(24),
		xaObjWasmSimd(181),
		xaObjWasmSimd(174),
		lset(accLoc),
	)
}

// Emit `rt_r4_macc_u8_hw(dst, ptrs, spec, cnt16, mode) -> 0` with exact 32-bit SIMD128 accumulation at 16 B/iter.
// local
func xaR4wMaccU8Rec() any {
	body := xaBeWasmAsm(
		nil,
		xaR4wWrap(0, 5),
		xaR4wWrap(1, 6),
		xaR4wWrap(2, 7),
		xaR4wWrap(3, 8),
		lget(6),
		mem(40, 2, 0),
		lset(14),
		lget(6),
		mem(40, 2, 8),
		lset(15),
		lget(6),
		mem(40, 2, 16),
		lset(16),
		lget(6),
		mem(40, 2, 24),
		lset(17),
		lget(7),
		mem(40, 2, 0),
		lset(9),
		lget(7),
		mem(40, 2, 80),
		xaObjWasmSimd(17),
		lset(18),
		lget(7),
		mem(40, 2, 88),
		lset(10),
		xaObjWasmLoop(64),
		lget(18),
		lset(19),
		lget(18),
		lset(20),
		lget(18),
		lset(21),
		lget(18),
		lset(22),
		i32(0),
		lset(11),
		xaObjWasmLoop(64),
		lget(11),
		op(69),
		if_(127),
		lget(14),
		else_(),
		lget(11),
		i32(1),
		op(70),
		if_(127),
		lget(15),
		else_(),
		lget(11),
		i32(2),
		op(70),
		if_(127),
		lget(16),
		else_(),
		lget(17),
		end(),
		end(),
		end(),
		lset(12),
		lget(7),
		lget(11),
		i32(3),
		op(116),
		op(106),
		mem(40, 2, 48),
		lset(13),
		xaR4wMaccLoad(),
		lget(11),
		op(69),
		if_(64),
		lget(12),
		lset(14),
		else_(),
		lget(11),
		i32(1),
		op(70),
		if_(64),
		lget(12),
		lset(15),
		else_(),
		lget(11),
		i32(2),
		op(70),
		if_(64),
		lget(12),
		lset(16),
		else_(),
		lget(12),
		lset(17),
		end(),
		end(),
		end(),
		lget(7),
		lget(11),
		i32(3),
		op(116),
		op(106),
		mem(40, 2, 16),
		xaObjWasmSimd(17),
		lset(24),
		lget(23),
		xaObjWasmSimd(137),
		lset(25),
		lget(23),
		xaObjWasmSimd(138),
		lset(26),
		xaR4wMaccQ(19, 25, 169),
		xaR4wMaccQ(20, 25, 170),
		xaR4wMaccQ(21, 26, 169),
		xaR4wMaccQ(22, 26, 170),
		lget(11),
		i32(1),
		op(106),
		ltee(11),
		lget(9),
		op(72),
		xaObjWasmBrIf(0),
		end(),
		lget(5),
		lget(19),
		lget(10),
		xaObjWasmSimd(172),
		lget(20),
		lget(10),
		xaObjWasmSimd(172),
		xaObjWasmSimd(133),
		lget(21),
		lget(10),
		xaObjWasmSimd(172),
		lget(22),
		lget(10),
		xaObjWasmSimd(172),
		xaObjWasmSimd(133),
		xaObjWasmSimd(102),
		xaR4wVst(0),
		xaR4wAdd32(5, 16),
		xaR4wLoopDec(8, 16),
		end(),
		i64(0),
	)
	return []any{
		"rt_r4_macc_u8_hw",
		xaR4wRep(5, 126, nil),
		[]any{126},
		xaR4wRep(13, 127, xaR4wRep(11, 123, nil)),
		body,
	}
}

// Finalize one 64-bit accumulator lane of `rt_r4_resample_h_hw` and store clamped i32 at `[dp + off]`.
// local
func xaR4wRhStoreLane(vloc any, lane any, off any, acc any) any {
	return xaBeWasmAsm(
		acc,
		lget(6),
		lget(vloc),
		xaObjWasmSimdLane(29, lane),
		lset(19),
		lget(13),
		if_(126),
		lget(19),
		i64(8),
		op(134),
		lget(17),
		op(124),
		lget(18),
		op(128),
		else_(),
		lget(19),
		lget(17),
		op(124),
		lget(18),
		op(135),
		end(),
		ltee(19),
		i64(-2147483648),
		op(83),
		if_(126),
		i64(-2147483648),
		else_(),
		lget(19),
		i64(2147483647),
		op(85),
		if_(126),
		i64(2147483647),
		else_(),
		lget(19),
		end(),
		end(),
		op(167),
		mem(54, 2, off),
	)
}

// Emit `rt_r4_resample_h_hw(dst16, src, tidx, tw, toff, params) -> 0` using exact 64-bit `i64x2.extmul` (ch == 4).
// local
func xaR4wResampleHRec() any {
	body := xaBeWasmAsm(
		nil,
		xaR4wWrap(0, 6),
		xaR4wWrap(1, 7),
		xaR4wWrap(2, 8),
		xaR4wWrap(3, 9),
		xaR4wWrap(4, 10),
		xaR4wWrap(5, 11),
		lget(11),
		mem(40, 2, 0),
		lset(12),
		lget(11),
		mem(40, 2, 16),
		lset(13),
		lget(11),
		mem(41, 3, 24),
		lset(17),
		lget(11),
		mem(41, 3, 32),
		lset(18),
		i32(0),
		lset(14),
		xaObjWasmBlock(64),
		xaObjWasmLoop(64),
		lget(14),
		lget(12),
		op(78),
		xaObjWasmBrIf(1),
		lget(10),
		lget(14),
		i32(3),
		op(116),
		op(106),
		mem(40, 2, 0),
		lset(15),
		lget(10),
		lget(14),
		i32(3),
		op(116),
		op(106),
		mem(40, 2, 8),
		lset(16),
		xaR4wVzero(),
		lset(20),
		xaR4wVzero(),
		lset(21),
		xaObjWasmBlock(64),
		xaObjWasmLoop(64),
		lget(15),
		lget(16),
		op(78),
		xaObjWasmBrIf(1),
		lget(7),
		lget(8),
		lget(15),
		i32(3),
		op(116),
		op(106),
		mem(40, 2, 0),
		i32(2),
		op(116),
		op(106),
		xaR4wVmem(92, 0, 0),
		xaObjWasmSimd(137),
		xaObjWasmSimd(169),
		lset(22),
		lget(9),
		lget(15),
		i32(3),
		op(116),
		op(106),
		mem(40, 2, 0),
		xaObjWasmSimd(17),
		lset(23),
		lget(20),
		lget(22),
		lget(23),
		xaObjWasmSimd(220),
		xaObjWasmSimd(206),
		lset(20),
		lget(21),
		lget(22),
		lget(23),
		xaObjWasmSimd(221),
		xaObjWasmSimd(206),
		lset(21),
		xaR4wAdd32(15, 1),
		br(0),
		end(),
		end(),
		xaR4wRhStoreLane(20, 0, 0),
		xaR4wRhStoreLane(20, 1, 4),
		xaR4wRhStoreLane(21, 0, 8),
		xaR4wRhStoreLane(21, 1, 12),
		xaR4wAdd32(6, 16),
		xaR4wAdd32(14, 1),
		br(0),
		end(),
		end(),
		i64(0),
	)
	return []any{
		"rt_r4_resample_h_hw",
		xaR4wRep(6, 126, nil),
		[]any{126},
		xaR4wRep(11, 127, xaR4wRep(3, 126, xaR4wRep(4, 123, nil))),
		body,
	}
}

// Finalize one 64-bit accumulator lane of `rt_r4_resample_v16_hw` and store clamped u8 at `[dp + off]`.
// local
func xaR4wRvStoreLane(vloc any, lane any, off any, acc any) any {
	return xaBeWasmAsm(
		acc,
		lget(6),
		lget(vloc),
		xaObjWasmSimdLane(29, lane),
		lget(19),
		op(124),
		lset(21),
		lget(14),
		if_(126),
		lget(21),
		i64(0),
		op(87),
		if_(126),
		i64(0),
		else_(),
		lget(21),
		lget(20),
		op(128),
		end(),
		else_(),
		lget(21),
		lget(20),
		op(135),
		end(),
		ltee(21),
		i64(0),
		op(83),
		if_(126),
		i64(0),
		else_(),
		lget(21),
		i64(255),
		op(85),
		if_(126),
		i64(255),
		else_(),
		lget(21),
		end(),
		end(),
		op(167),
		mem(58, 0, off),
	)
}

// Emit `rt_r4_resample_v16_hw(dst, hbuf, hstr, tidx, tw, desc) -> 0` using exact 64-bit `i64x2.extmul` at 4 B/iter.
// local
func xaR4wResampleV16Rec() any {
	body := xaBeWasmAsm(
		nil,
		xaR4wWrap(0, 6),
		xaR4wWrap(1, 7),
		xaR4wWrap(2, 8),
		xaR4wWrap(3, 9),
		xaR4wWrap(4, 10),
		xaR4wWrap(5, 11),
		lget(11),
		mem(40, 2, 8),
		lset(12),
		lget(11),
		mem(40, 2, 16),
		lset(18),
		lget(11),
		mem(40, 2, 24),
		lset(17),
		lget(11),
		mem(40, 2, 32),
		lset(13),
		lget(11),
		mem(40, 2, 40),
		lset(14),
		lget(11),
		mem(41, 3, 48),
		lset(19),
		lget(11),
		mem(41, 3, 56),
		lset(20),
		i32(0),
		lset(15),
		xaObjWasmBlock(64),
		xaObjWasmLoop(64),
		lget(15),
		lget(12),
		op(78),
		xaObjWasmBrIf(1),
		lget(18),
		lset(16),
		xaR4wVzero(),
		lset(22),
		xaR4wVzero(),
		lset(23),
		xaObjWasmBlock(64),
		xaObjWasmLoop(64),
		lget(16),
		lget(17),
		op(78),
		xaObjWasmBrIf(1),
		lget(7),
		lget(9),
		lget(16),
		i32(3),
		op(116),
		op(106),
		mem(40, 2, 0),
		lget(13),
		op(107),
		lget(8),
		op(108),
		lget(15),
		op(106),
		i32(2),
		op(116),
		op(106),
		xaR4wVld(0),
		lset(24),
		lget(10),
		lget(16),
		i32(3),
		op(116),
		op(106),
		mem(40, 2, 0),
		xaObjWasmSimd(17),
		lset(25),
		lget(22),
		lget(24),
		lget(25),
		xaObjWasmSimd(220),
		xaObjWasmSimd(206),
		lset(22),
		lget(23),
		lget(24),
		lget(25),
		xaObjWasmSimd(221),
		xaObjWasmSimd(206),
		lset(23),
		xaR4wAdd32(16, 1),
		br(0),
		end(),
		end(),
		xaR4wRvStoreLane(22, 0, 0),
		xaR4wRvStoreLane(22, 1, 1),
		xaR4wRvStoreLane(23, 0, 2),
		xaR4wRvStoreLane(23, 1, 3),
		xaR4wAdd32(6, 4),
		xaR4wAdd32(15, 4),
		br(0),
		end(),
		end(),
		i64(0),
	)
	return []any{
		"rt_r4_resample_v16_hw",
		xaR4wRep(6, 126, nil),
		[]any{126},
		xaR4wRep(13, 127, xaR4wRep(3, 126, xaR4wRep(4, 123, nil))),
		body,
	}
}

// Dispatch Wasm32 SIMD128 R4 media leaf routines and `rt_media_hw_probe`; returns nil when not overridden.
func xaBeWasmMediaLeafRec(nm any, ns any) any {
	if alEqual(nm, "rt_media_hw_probe") {
		return []any{
			nm,
			[]any{126},
			[]any{126},
			nil,
			xaObjWasmI64Const(func() any { if alTruthy(ns) { return 0 }; return 1 }(), nil),
		}
	} else if alTruthy(ns) {
		return nil
	} else if alEqual(nm, "rt_r4_byte_op_hw") {
		return xaR4wByteOpRec()
	} else if alEqual(nm, "rt_r4_swizzle4_hw") {
		return xaR4wSwizzle4Rec()
	} else if alEqual(nm, "rt_r4_deinterleave_hw") {
		return xaR4wDeinterleaveRec()
	} else if alEqual(nm, "rt_r4_interleave_hw") {
		return xaR4wInterleaveRec()
	} else if alEqual(nm, "rt_r4_macc_u8_hw") {
		return xaR4wMaccU8Rec()
	} else if alEqual(nm, "rt_r4_resample_h_hw") {
		return xaR4wResampleHRec()
	} else if alEqual(nm, "rt_r4_resample_v16_hw") {
		return xaR4wResampleV16Rec()
	} else {
		return nil
	}
}

// AIR fixture (part A) with negative diamond/bounds/strbuf/veclen counterexamples that MUST NOT outline.
// local
func xaBeWasmDietNegFixtureA() any {
	return []any{
		alSym("air-module"),
		alSym("wasmdietnega"),
		[]any{
			alSym("func"),
			alSym("neg_stricter_bounds"),
			[]any{[]any{alSym("v"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("attrs"),
				[]any{
					alSym("effects"),
					alSym("read"),
					alSym("write"),
					alSym("alloc"),
					alSym("move"),
					alSym("hp"),
					alSym("trap"),
					alSym("div"),
					alSym("noreturn"),
				},
				[]any{alSym("caps")},
			},
			[]any{
				alSym("block"),
				alSym("entry"),
				[]any{[]any{alSym("v"), alSym("val")}},
				[]any{
					alSym("="),
					[]any{alSym("c1"), alSym("val")},
					[]any{alSym("h.const"), []any{alSym("i"), 1}},
				},
				[]any{alSym("="), []any{alSym("w"), alSym("i64")}, []any{alSym("l.val.bits"), alSym("v")}},
				[]any{
					alSym("="),
					[]any{alSym("tg"), alSym("i64")},
					[]any{alSym("l.and"), alSym("w"), []any{alSym("i"), 7}},
				},
				[]any{
					alSym("="),
					[]any{alSym("is5"), alSym("b1")},
					[]any{alSym("l.eq"), alSym("tg"), []any{alSym("i"), 5}},
				},
				[]any{alSym("br"), alSym("is5"), alSym("bsub"), alSym("bc")},
			},
			[]any{
				alSym("block"),
				alSym("bsub"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("h"), alSym("i64")},
					[]any{alSym("l.load"), []any{alSym("type"), alSym("i64")}, alSym("v"), []any{alSym("i"), -5}},
				},
				[]any{
					alSym("="),
					[]any{alSym("s"), alSym("i64")},
					[]any{alSym("l.and"), alSym("h"), []any{alSym("i"), 248}},
				},
				[]any{
					alSym("="),
					[]any{alSym("i104"), alSym("b1")},
					[]any{alSym("l.eq"), alSym("s"), []any{alSym("i"), 104}},
				},
				[]any{alSym("br"), alSym("i104"), alSym("bt"), alSym("bc")},
			},
			[]any{
				alSym("block"),
				alSym("bt"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("ln"), alSym("i64")},
					[]any{alSym("l.load"), []any{alSym("type"), alSym("i64")}, alSym("v"), []any{alSym("i"), 3}},
				},
				[]any{
					alSym("="),
					[]any{alSym("ok"), alSym("b1")},
					[]any{alSym("l.ult"), []any{alSym("i"), 2}, alSym("ln")},
				},
				[]any{alSym("br"), alSym("ok"), alSym("bld"), alSym("btr")},
			},
			[]any{
				alSym("block"),
				alSym("bld"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("r"), alSym("val")},
					[]any{alSym("l.load"), []any{alSym("type"), alSym("val")}, alSym("v"), []any{alSym("i"), 19}},
				},
				[]any{alSym("jump"), alSym("bj"), alSym("r")},
			},
			[]any{
				alSym("block"),
				alSym("btr"),
				nil,
				[]any{alSym("trap"), []any{alSym("sym"), alSym("bounds")}},
			},
			[]any{
				alSym("block"),
				alSym("bc"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("r2"), alSym("val")},
					[]any{alSym("call.rt"), []any{alSym("sym"), alSym("rt_b_vec_ref")}, alSym("v"), alSym("c1")},
				},
				[]any{alSym("jump"), alSym("bj"), alSym("r2")},
			},
			[]any{
				alSym("block"),
				alSym("bj"),
				[]any{[]any{alSym("res"), alSym("val")}},
				[]any{alSym("ret"), alSym("res")},
			},
		},
		[]any{
			alSym("func"),
			alSym("neg_k1_unrel"),
			[]any{[]any{alSym("v"), alSym("val")}, []any{alSym("p"), alSym("b1")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("attrs"),
				[]any{
					alSym("effects"),
					alSym("read"),
					alSym("write"),
					alSym("alloc"),
					alSym("move"),
					alSym("hp"),
					alSym("trap"),
					alSym("div"),
					alSym("noreturn"),
				},
				[]any{alSym("caps")},
			},
			[]any{
				alSym("block"),
				alSym("entry"),
				[]any{[]any{alSym("v"), alSym("val")}, []any{alSym("p"), alSym("b1")}},
				[]any{
					alSym("="),
					[]any{alSym("c1"), alSym("val")},
					[]any{alSym("h.const"), []any{alSym("i"), 1}},
				},
				[]any{alSym("br"), alSym("p"), alSym("bld"), alSym("bc")},
			},
			[]any{
				alSym("block"),
				alSym("bld"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("r"), alSym("val")},
					[]any{alSym("l.load"), []any{alSym("type"), alSym("val")}, alSym("v"), []any{alSym("i"), 19}},
				},
				[]any{alSym("jump"), alSym("bj"), alSym("r")},
			},
			[]any{
				alSym("block"),
				alSym("bc"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("r2"), alSym("val")},
					[]any{alSym("call.rt"), []any{alSym("sym"), alSym("rt_b_vec_ref")}, alSym("v"), alSym("c1")},
				},
				[]any{alSym("jump"), alSym("bj"), alSym("r2")},
			},
			[]any{
				alSym("block"),
				alSym("bj"),
				[]any{[]any{alSym("res"), alSym("val")}},
				[]any{alSym("ret"), alSym("res")},
			},
		},
		[]any{
			alSym("func"),
			alSym("neg_veclen_2arg"),
			[]any{[]any{alSym("v"), alSym("val")}, []any{alSym("ex"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), []any{alSym("effects"), alSym("read")}, []any{alSym("caps")}},
			[]any{
				alSym("block"),
				alSym("entry"),
				[]any{[]any{alSym("v"), alSym("val")}, []any{alSym("ex"), alSym("i64")}},
				[]any{
					alSym("="),
					[]any{alSym("h"), alSym("i64")},
					[]any{alSym("l.load"), []any{alSym("type"), alSym("i64")}, alSym("v"), []any{alSym("i"), -5}},
				},
				[]any{
					alSym("="),
					[]any{alSym("s"), alSym("i64")},
					[]any{alSym("l.and"), alSym("h"), []any{alSym("i"), 248}},
				},
				[]any{
					alSym("="),
					[]any{alSym("i104"), alSym("b1")},
					[]any{alSym("l.eq"), alSym("s"), []any{alSym("i"), 104}},
				},
				[]any{alSym("br"), alSym("i104"), alSym("b104"), alSym("braw")},
			},
			[]any{
				alSym("block"),
				alSym("b104"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("d0"), alSym("i64")},
					[]any{alSym("l.load"), []any{alSym("type"), alSym("i64")}, alSym("v"), []any{alSym("i"), 3}},
				},
				[]any{
					alSym("="),
					[]any{alSym("d1"), alSym("i64")},
					[]any{alSym("l.shl"), alSym("d0"), []any{alSym("i"), 3}},
				},
				[]any{alSym("="), []any{alSym("d2"), alSym("val")}, []any{alSym("l.fix.word"), alSym("d1")}},
				[]any{alSym("jump"), alSym("bj"), alSym("d2"), alSym("ex")},
			},
			[]any{
				alSym("block"),
				alSym("braw"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("e0"), alSym("i64")},
					[]any{alSym("l.shr"), alSym("h"), []any{alSym("i"), 8}},
				},
				[]any{
					alSym("="),
					[]any{alSym("e1"), alSym("i64")},
					[]any{alSym("l.sub"), alSym("e0"), []any{alSym("i"), 8}},
				},
				[]any{alSym("="), []any{alSym("e2"), alSym("val")}, []any{alSym("l.fix.word"), alSym("e1")}},
				[]any{alSym("jump"), alSym("bj"), alSym("e2"), alSym("ex")},
			},
			[]any{
				alSym("block"),
				alSym("bj"),
				[]any{[]any{alSym("res"), alSym("val")}, []any{alSym("y"), alSym("i64")}},
				[]any{alSym("ret"), alSym("res")},
			},
		},
		[]any{
			alSym("func"),
			alSym("neg_sb_extra"),
			[]any{[]any{alSym("sb"), alSym("val")}, []any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("attrs"),
				[]any{
					alSym("effects"),
					alSym("read"),
					alSym("write"),
					alSym("alloc"),
					alSym("move"),
					alSym("hp"),
					alSym("trap"),
					alSym("div"),
					alSym("noreturn"),
				},
				[]any{alSym("caps")},
			},
			[]any{
				alSym("block"),
				alSym("entry"),
				[]any{[]any{alSym("sb"), alSym("val")}, []any{alSym("x"), alSym("val")}},
				[]any{
					alSym("="),
					[]any{alSym("s0"), alSym("i64")},
					[]any{
						alSym("l.tc.load"),
						[]any{alSym("type"), alSym("i64")},
						[]any{alSym("sym"), alSym("sandbox")},
					},
				},
				[]any{
					alSym("="),
					[]any{alSym("c0"), alSym("b1")},
					[]any{alSym("l.ne"), alSym("s0"), []any{alSym("i"), 2}},
				},
				[]any{alSym("br"), alSym("c0"), alSym("bw"), alSym("bc")},
			},
			[]any{
				alSym("block"),
				alSym("bw"),
				nil,
				[]any{alSym("="), []any{alSym("vw"), alSym("i64")}, []any{alSym("l.val.bits"), alSym("sb")}},
				[]any{
					alSym("="),
					[]any{alSym("ob"), alSym("i64")},
					[]any{alSym("l.sub"), alSym("vw"), []any{alSym("i"), 5}},
				},
				[]any{
					alSym("="),
					[]any{alSym("ow"), alSym("i64")},
					[]any{alSym("call.rt"), []any{alSym("sym"), alSym("rt_w1d_vec_writable")}, alSym("ob")},
				},
				[]any{
					alSym("="),
					[]any{alSym("cw"), alSym("b1")},
					[]any{alSym("l.ne"), alSym("ow"), []any{alSym("i"), 0}},
				},
				[]any{alSym("br"), alSym("cw"), alSym("bcap"), alSym("bc")},
			},
			[]any{
				alSym("block"),
				alSym("bcap"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("nr"), alSym("i64")},
					[]any{alSym("l.load"), []any{alSym("type"), alSym("i64")}, alSym("sb"), []any{alSym("i"), 3}},
				},
				[]any{
					alSym("="),
					[]any{alSym("cp"), alSym("i64")},
					[]any{alSym("l.load"), []any{alSym("type"), alSym("i64")}, alSym("sb"), []any{alSym("i"), 11}},
				},
				[]any{
					alSym("="),
					[]any{alSym("cc"), alSym("b1")},
					[]any{alSym("l.ult"), alSym("nr"), alSym("cp")},
				},
				[]any{alSym("br"), alSym("cc"), alSym("bst"), alSym("bc")},
			},
			[]any{
				alSym("block"),
				alSym("bst"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("b8"), alSym("i8")},
					[]any{alSym("l.trunc"), []any{alSym("type"), alSym("i8")}, []any{alSym("i"), 99}},
				},
				[]any{
					alSym("l.storex"),
					[]any{alSym("type"), alSym("i8")},
					alSym("sb"),
					alSym("nr"),
					[]any{alSym("i"), 1},
					[]any{alSym("i"), 19},
					alSym("b8"),
				},
				[]any{
					alSym("="),
					[]any{alSym("n1"), alSym("i64")},
					[]any{alSym("l.add"), alSym("nr"), []any{alSym("i"), 1}},
				},
				[]any{
					alSym("l.store"),
					[]any{alSym("type"), alSym("i64")},
					alSym("sb"),
					[]any{alSym("i"), 3},
					alSym("n1"),
				},
				[]any{alSym("jump"), alSym("bj"), alSym("sb")},
			},
			[]any{
				alSym("block"),
				alSym("bc"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("r"), alSym("val")},
					[]any{
						alSym("call.rt"),
						[]any{alSym("sym"), alSym("rt_fbip_strbuf_push_byte")},
						alSym("sb"),
						alSym("x"),
					},
				},
				[]any{alSym("jump"), alSym("bj"), alSym("r")},
			},
			[]any{
				alSym("block"),
				alSym("bj"),
				[]any{[]any{alSym("res"), alSym("val")}},
				[]any{alSym("ret"), alSym("res")},
			},
		},
		[]any{
			alSym("func"),
			alSym("neg_sb_nonpwf"),
			[]any{[]any{alSym("sb"), alSym("val")}, []any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("attrs"),
				[]any{
					alSym("effects"),
					alSym("read"),
					alSym("write"),
					alSym("alloc"),
					alSym("move"),
					alSym("hp"),
					alSym("trap"),
					alSym("div"),
					alSym("noreturn"),
				},
				[]any{alSym("caps")},
			},
			[]any{
				alSym("block"),
				alSym("entry"),
				[]any{[]any{alSym("sb"), alSym("val")}, []any{alSym("x"), alSym("val")}},
				[]any{
					alSym("="),
					[]any{alSym("s0"), alSym("i64")},
					[]any{
						alSym("l.tc.load"),
						[]any{alSym("type"), alSym("i64")},
						[]any{alSym("sym"), alSym("sandbox")},
					},
				},
				[]any{
					alSym("="),
					[]any{alSym("c0"), alSym("b1")},
					[]any{alSym("l.ne"), alSym("s0"), []any{alSym("i"), 2}},
				},
				[]any{alSym("br"), alSym("c0"), alSym("bw"), alSym("bc")},
			},
			[]any{
				alSym("block"),
				alSym("bw"),
				nil,
				[]any{alSym("="), []any{alSym("vw"), alSym("i64")}, []any{alSym("l.val.bits"), alSym("sb")}},
				[]any{
					alSym("="),
					[]any{alSym("ob"), alSym("i64")},
					[]any{alSym("l.sub"), alSym("vw"), []any{alSym("i"), 5}},
				},
				[]any{
					alSym("="),
					[]any{alSym("ow"), alSym("i64")},
					[]any{alSym("call.rt"), []any{alSym("sym"), alSym("rt_w1d_vec_writable")}, alSym("ob")},
				},
				[]any{
					alSym("="),
					[]any{alSym("cw"), alSym("b1")},
					[]any{alSym("l.ne"), alSym("ow"), []any{alSym("i"), 0}},
				},
				[]any{alSym("br"), alSym("cw"), alSym("bcap"), alSym("bc")},
			},
			[]any{
				alSym("block"),
				alSym("bcap"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("nr"), alSym("i64")},
					[]any{alSym("l.load"), []any{alSym("type"), alSym("i64")}, alSym("sb"), []any{alSym("i"), 3}},
				},
				[]any{
					alSym("="),
					[]any{alSym("cp"), alSym("i64")},
					[]any{alSym("l.load"), []any{alSym("type"), alSym("i64")}, alSym("sb"), []any{alSym("i"), 11}},
				},
				[]any{
					alSym("="),
					[]any{alSym("cc"), alSym("b1")},
					[]any{alSym("l.ult"), alSym("nr"), alSym("cp")},
				},
				[]any{alSym("br"), alSym("cc"), alSym("bst"), alSym("bc")},
			},
			[]any{
				alSym("block"),
				alSym("bst"),
				nil,
				[]any{alSym("="), []any{alSym("xw"), alSym("i64")}, []any{alSym("l.val.bits"), alSym("x")}},
				[]any{
					alSym("="),
					[]any{alSym("rv"), alSym("i64")},
					[]any{alSym("l.sar"), alSym("xw"), []any{alSym("i"), 3}},
				},
				[]any{
					alSym("="),
					[]any{alSym("b8"), alSym("i8")},
					[]any{alSym("l.trunc"), []any{alSym("type"), alSym("i8")}, alSym("rv")},
				},
				[]any{
					alSym("l.storex"),
					[]any{alSym("type"), alSym("i8")},
					alSym("sb"),
					alSym("nr"),
					[]any{alSym("i"), 1},
					[]any{alSym("i"), 19},
					alSym("b8"),
				},
				[]any{
					alSym("="),
					[]any{alSym("n1"), alSym("i64")},
					[]any{alSym("l.add"), alSym("nr"), []any{alSym("i"), 1}},
				},
				[]any{
					alSym("l.store"),
					[]any{alSym("type"), alSym("i64")},
					alSym("sb"),
					[]any{alSym("i"), 3},
					alSym("n1"),
				},
				[]any{alSym("jump"), alSym("bj"), alSym("sb"), []any{alSym("i"), 42}},
			},
			[]any{
				alSym("block"),
				alSym("bc"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("r"), alSym("val")},
					[]any{
						alSym("call.rt"),
						[]any{alSym("sym"), alSym("rt_fbip_strbuf_push_byte")},
						alSym("sb"),
						alSym("x"),
					},
				},
				[]any{alSym("jump"), alSym("bj"), alSym("r"), []any{alSym("i"), 0}},
			},
			[]any{
				alSym("block"),
				alSym("bj"),
				[]any{[]any{alSym("res"), alSym("val")}, []any{alSym("liveflag"), alSym("i64")}},
				[]any{alSym("ret"), alSym("res")},
			},
		},
	}
}

// AIR fixture (part B) with negative match2/ADT/const-ret counterexamples and valid positive patterns.
// local
func xaBeWasmDietNegFixtureB() any {
	return []any{
		alSym("air-module"),
		alSym("wasmdietnegb"),
		[]any{alSym("data"), alSym("str_rt"), alSym("string"), "Runtime type error"},
		[]any{alSym("data"), alSym("str_ma"), alSym("string"), "corrupted ADT arity"},
		[]any{alSym("data"), alSym("str_mf"), alSym("string"), "Match failure"},
		[]any{
			alSym("func"),
			alSym("neg_match2_esc"),
			[]any{[]any{alSym("v"), alSym("val")}, []any{alSym("vl"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("attrs"),
				[]any{
					alSym("effects"),
					alSym("read"),
					alSym("write"),
					alSym("alloc"),
					alSym("move"),
					alSym("hp"),
					alSym("trap"),
					alSym("div"),
					alSym("noreturn"),
				},
				[]any{alSym("caps")},
			},
			[]any{
				alSym("block"),
				alSym("entry"),
				[]any{[]any{alSym("v"), alSym("val")}, []any{alSym("vl"), alSym("val")}},
				[]any{alSym("="), []any{alSym("lb"), alSym("i64")}, []any{alSym("l.val.bits"), alSym("vl")}},
				[]any{
					alSym("="),
					[]any{alSym("c0"), alSym("b1")},
					[]any{alSym("l.ge"), alSym("lb"), []any{alSym("i"), 8}},
				},
				[]any{alSym("br"), alSym("c0"), alSym("brt"), alSym("bmf")},
			},
			[]any{
				alSym("block"),
				alSym("brt"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("r"), alSym("val")},
					[]any{alSym("call.rt"), []any{alSym("sym"), alSym("rt_wasm_vref0")}, alSym("v")},
				},
				[]any{alSym("jump"), alSym("bt"), alSym("r")},
			},
			[]any{
				alSym("block"),
				alSym("bt"),
				[]any{[]any{alSym("tp"), alSym("val")}},
				[]any{alSym("="), []any{alSym("eb"), alSym("i64")}, []any{alSym("l.val.bits"), alSym("tp")}},
				[]any{
					alSym("="),
					[]any{alSym("ce0"), alSym("b1")},
					[]any{alSym("l.eq"), alSym("eb"), []any{alSym("i"), 80}},
				},
				[]any{alSym("br"), alSym("ce0"), alSym("ch0"), alSym("cx1")},
			},
			[]any{
				alSym("block"),
				alSym("ch0"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("ci0"), alSym("b1")},
					[]any{alSym("l.eq"), alSym("lb"), []any{alSym("i"), 16}},
				},
				[]any{alSym("br"), alSym("ci0"), alSym("a0"), alSym("bma")},
			},
			[]any{
				alSym("block"),
				alSym("cx1"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("xi1"), alSym("b1")},
					[]any{alSym("l.eq"), alSym("eb"), []any{alSym("i"), 88}},
				},
				[]any{alSym("br"), alSym("xi1"), alSym("ch1"), alSym("bmf")},
			},
			[]any{
				alSym("block"),
				alSym("ch1"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("ci1"), alSym("b1")},
					[]any{alSym("l.eq"), alSym("lb"), []any{alSym("i"), 16}},
				},
				[]any{alSym("br"), alSym("ci1"), alSym("a1"), alSym("bma")},
			},
			[]any{alSym("block"), alSym("a0"), nil, []any{alSym("ret"), alSym("tp")}},
			[]any{alSym("block"), alSym("a1"), nil, []any{alSym("ret"), alSym("v")}},
			[]any{
				alSym("block"),
				alSym("bma"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("em"), alSym("val")},
					[]any{alSym("h.const"), []any{alSym("data"), alSym("str_ma")}},
				},
				[]any{alSym("trap"), []any{alSym("sym"), alSym("user")}, alSym("em")},
			},
			[]any{
				alSym("block"),
				alSym("bmf"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("ef"), alSym("val")},
					[]any{alSym("h.const"), []any{alSym("data"), alSym("str_mf")}},
				},
				[]any{alSym("trap"), []any{alSym("sym"), alSym("user")}, alSym("ef")},
			},
		},
		[]any{
			alSym("func"),
			alSym("neg_adt_inv"),
			[]any{[]any{alSym("a"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("attrs"),
				[]any{
					alSym("effects"),
					alSym("read"),
					alSym("write"),
					alSym("alloc"),
					alSym("move"),
					alSym("hp"),
					alSym("trap"),
					alSym("div"),
					alSym("noreturn"),
				},
				[]any{alSym("caps")},
			},
			[]any{
				alSym("block"),
				alSym("entry"),
				[]any{[]any{alSym("a"), alSym("val")}},
				[]any{alSym("="), []any{alSym("l0"), alSym("i64")}, []any{alSym("l.val.bits"), alSym("a")}},
				[]any{
					alSym("="),
					[]any{alSym("l1"), alSym("i64")},
					[]any{alSym("l.and"), alSym("l0"), []any{alSym("i"), 7}},
				},
				[]any{
					alSym("="),
					[]any{alSym("l2"), alSym("b1")},
					[]any{alSym("l.eq"), alSym("l1"), []any{alSym("i"), 5}},
				},
				[]any{alSym("br"), alSym("l2"), alSym("lb0"), alSym("els1")},
			},
			[]any{
				alSym("block"),
				alSym("lb0"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("l3"), alSym("i64")},
					[]any{alSym("l.load"), []any{alSym("type"), alSym("i64")}, alSym("a"), []any{alSym("i"), -5}},
				},
				[]any{
					alSym("="),
					[]any{alSym("l4"), alSym("i64")},
					[]any{alSym("l.and"), alSym("l3"), []any{alSym("i"), 248}},
				},
				[]any{
					alSym("="),
					[]any{alSym("l5"), alSym("b1")},
					[]any{alSym("l.eq"), alSym("l4"), []any{alSym("i"), 104}},
				},
				[]any{alSym("br"), alSym("l5"), alSym("and2"), alSym("els1")},
			},
			[]any{
				alSym("block"),
				alSym("and2"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("l8"), alSym("i64")},
					[]any{alSym("l.load"), []any{alSym("type"), alSym("i64")}, alSym("a"), []any{alSym("i"), 3}},
				},
				[]any{
					alSym("="),
					[]any{alSym("c8"), alSym("b1")},
					[]any{alSym("l.ge"), alSym("l8"), []any{alSym("i"), 1}},
				},
				[]any{alSym("br"), alSym("c8"), alSym("and4"), alSym("els1")},
			},
			[]any{
				alSym("block"),
				alSym("and4"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("v10"), alSym("val")},
					[]any{alSym("l.load"), []any{alSym("type"), alSym("val")}, alSym("a"), []any{alSym("i"), 11}},
				},
				[]any{alSym("="), []any{alSym("l11"), alSym("i64")}, []any{alSym("l.val.bits"), alSym("v10")}},
				[]any{
					alSym("="),
					[]any{alSym("l12"), alSym("i64")},
					[]any{alSym("l.and"), alSym("l11"), []any{alSym("i"), 7}},
				},
				[]any{
					alSym("="),
					[]any{alSym("c11"), alSym("b1")},
					[]any{alSym("l.eq"), alSym("l12"), []any{alSym("i"), 0}},
				},
				[]any{alSym("br"), alSym("c11"), alSym("and6"), alSym("lb3")},
			},
			[]any{
				alSym("block"),
				alSym("and6"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("c14"), alSym("b1")},
					[]any{alSym("l.ge"), alSym("l11"), []any{alSym("i"), 80}},
				},
				[]any{alSym("br"), alSym("c14"), alSym("and7"), []any{alSym("lb4"), alSym("c11")}},
			},
			[]any{
				alSym("block"),
				alSym("and7"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("c16"), alSym("b1")},
					[]any{alSym("l.lt"), alSym("l11"), []any{alSym("i"), 96}},
				},
				[]any{alSym("br"), alSym("c16"), alSym("ok"), []any{alSym("lb4"), alSym("c11")}},
			},
			[]any{
				alSym("block"),
				alSym("lb3"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("l18"), alSym("b1")},
					[]any{alSym("l.eq"), alSym("l12"), []any{alSym("i"), 6}},
				},
				[]any{alSym("br"), alSym("l18"), alSym("and8"), alSym("els1")},
			},
			[]any{
				alSym("block"),
				alSym("lb4"),
				[]any{[]any{alSym("l19"), alSym("b1")}},
				[]any{alSym("br"), alSym("l19"), alSym("and8"), alSym("els1")},
			},
			[]any{
				alSym("block"),
				alSym("and8"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("v19"), alSym("val")},
					[]any{alSym("h.const"), []any{alSym("i"), 10}},
				},
				[]any{alSym("br"), alSym("c11"), alSym("lb5"), alSym("lb6")},
			},
			[]any{
				alSym("block"),
				alSym("lb5"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("l26"), alSym("b1")},
					[]any{alSym("l.ge"), alSym("l11"), []any{alSym("i"), 80}},
				},
				[]any{alSym("br"), alSym("l26"), alSym("and9"), alSym("els1")},
			},
			[]any{
				alSym("block"),
				alSym("lb6"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("l27"), alSym("val")},
					[]any{alSym("call.rt"), []any{alSym("sym"), alSym("rt_b_ge")}, alSym("v10"), alSym("v19")},
				},
				[]any{alSym("="), []any{alSym("l28"), alSym("i64")}, []any{alSym("l.val.bits"), alSym("l27")}},
				[]any{
					alSym("="),
					[]any{alSym("l29"), alSym("b1")},
					[]any{alSym("l.ne"), alSym("l28"), []any{alSym("i"), 7}},
				},
				[]any{alSym("br"), alSym("l29"), alSym("and9"), alSym("els1")},
			},
			[]any{
				alSym("block"),
				alSym("and9"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("v21"), alSym("val")},
					[]any{alSym("h.const"), []any{alSym("i"), 12}},
				},
				[]any{alSym("="), []any{alSym("l30"), alSym("i64")}, []any{alSym("l.val.bits"), alSym("v10")}},
				[]any{
					alSym("="),
					[]any{alSym("l31"), alSym("i64")},
					[]any{alSym("l.and"), alSym("l30"), []any{alSym("i"), 7}},
				},
				[]any{
					alSym("="),
					[]any{alSym("l32"), alSym("b1")},
					[]any{alSym("l.eq"), alSym("l31"), []any{alSym("i"), 0}},
				},
				[]any{alSym("br"), alSym("l32"), alSym("lb8"), alSym("lb9")},
			},
			[]any{
				alSym("block"),
				alSym("lb8"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("l33"), alSym("b1")},
					[]any{alSym("l.lt"), alSym("l30"), []any{alSym("i"), 96}},
				},
				[]any{alSym("br"), alSym("l33"), alSym("ok"), alSym("els1")},
			},
			[]any{
				alSym("block"),
				alSym("lb9"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("l34"), alSym("val")},
					[]any{alSym("call.rt"), []any{alSym("sym"), alSym("rt_b_lt")}, alSym("v10"), alSym("v21")},
				},
				[]any{alSym("="), []any{alSym("l35"), alSym("i64")}, []any{alSym("l.val.bits"), alSym("l34")}},
				[]any{
					alSym("="),
					[]any{alSym("l36"), alSym("b1")},
					[]any{alSym("l.eq"), alSym("l35"), []any{alSym("i"), 7}},
				},
				[]any{alSym("br"), alSym("l36"), alSym("ok"), alSym("els1")},
			},
			[]any{alSym("block"), alSym("ok"), nil, []any{alSym("ret"), alSym("a")}},
			[]any{
				alSym("block"),
				alSym("els1"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("er"), alSym("val")},
					[]any{alSym("h.const"), []any{alSym("data"), alSym("str_rt")}},
				},
				[]any{alSym("trap"), []any{alSym("sym"), alSym("user")}, alSym("er")},
			},
		},
		[]any{
			alSym("func"),
			alSym("neg_constret_coll"),
			[]any{[]any{alSym("p"), alSym("b1")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("attrs"),
				[]any{
					alSym("effects"),
					alSym("read"),
					alSym("write"),
					alSym("alloc"),
					alSym("move"),
					alSym("hp"),
					alSym("trap"),
					alSym("div"),
					alSym("noreturn"),
				},
				[]any{alSym("caps")},
			},
			[]any{
				alSym("block"),
				alSym("entry"),
				[]any{[]any{alSym("p"), alSym("b1")}},
				[]any{alSym("br"), alSym("p"), alSym("b0"), alSym("b1")},
			},
			[]any{
				alSym("block"),
				alSym("b0"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("x0"), alSym("val")},
					[]any{alSym("h.const"), []any{alSym("sym"), alSym("a,s:b")}},
				},
				[]any{
					alSym("="),
					[]any{alSym("x1"), alSym("val")},
					[]any{alSym("h.const"), []any{alSym("sym"), alSym("c")}},
				},
				[]any{
					alSym("="),
					[]any{alSym("r0"), alSym("val")},
					[]any{
						alSym("call.rt"),
						[]any{alSym("sym"), alSym("rt_alloc_vec2_wasm")},
						alSym("x0"),
						alSym("x1"),
					},
				},
				[]any{alSym("ret"), alSym("r0")},
			},
			[]any{
				alSym("block"),
				alSym("b1"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("y0"), alSym("val")},
					[]any{alSym("h.const"), []any{alSym("sym"), alSym("a")}},
				},
				[]any{
					alSym("="),
					[]any{alSym("y1"), alSym("val")},
					[]any{alSym("h.const"), []any{alSym("sym"), alSym("b,s:c")}},
				},
				[]any{
					alSym("="),
					[]any{alSym("r1"), alSym("val")},
					[]any{
						alSym("call.rt"),
						[]any{alSym("sym"), alSym("rt_alloc_vec2_wasm")},
						alSym("y0"),
						alSym("y1"),
					},
				},
				[]any{alSym("ret"), alSym("r1")},
			},
		},
		[]any{
			alSym("func"),
			alSym("pos_constret_same"),
			[]any{[]any{alSym("p"), alSym("b1")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), []any{alSym("effects")}, []any{alSym("caps")}},
			[]any{
				alSym("block"),
				alSym("entry"),
				[]any{[]any{alSym("p"), alSym("b1")}},
				[]any{alSym("br"), alSym("p"), alSym("b0"), alSym("b1")},
			},
			[]any{
				alSym("block"),
				alSym("b0"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("x0"), alSym("val")},
					[]any{alSym("h.const"), []any{alSym("i"), 7}},
				},
				[]any{alSym("ret"), alSym("x0")},
			},
			[]any{
				alSym("block"),
				alSym("b1"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("x1"), alSym("val")},
					[]any{alSym("h.const"), []any{alSym("i"), 7}},
				},
				[]any{alSym("ret"), alSym("x1")},
			},
		},
		[]any{
			alSym("func"),
			alSym("pos_match2_ok"),
			[]any{[]any{alSym("v"), alSym("val")}, []any{alSym("vl"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("attrs"),
				[]any{
					alSym("effects"),
					alSym("read"),
					alSym("write"),
					alSym("alloc"),
					alSym("move"),
					alSym("hp"),
					alSym("trap"),
					alSym("div"),
					alSym("noreturn"),
				},
				[]any{alSym("caps")},
			},
			[]any{
				alSym("block"),
				alSym("entry"),
				[]any{[]any{alSym("v"), alSym("val")}, []any{alSym("vl"), alSym("val")}},
				[]any{alSym("="), []any{alSym("lb"), alSym("i64")}, []any{alSym("l.val.bits"), alSym("vl")}},
				[]any{
					alSym("="),
					[]any{alSym("c0"), alSym("b1")},
					[]any{alSym("l.ge"), alSym("lb"), []any{alSym("i"), 8}},
				},
				[]any{alSym("br"), alSym("c0"), alSym("brt"), alSym("bmf")},
			},
			[]any{
				alSym("block"),
				alSym("brt"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("r"), alSym("val")},
					[]any{alSym("call.rt"), []any{alSym("sym"), alSym("rt_wasm_vref0")}, alSym("v")},
				},
				[]any{alSym("jump"), alSym("bt"), alSym("r")},
			},
			[]any{
				alSym("block"),
				alSym("bt"),
				[]any{[]any{alSym("tp"), alSym("val")}},
				[]any{alSym("="), []any{alSym("eb"), alSym("i64")}, []any{alSym("l.val.bits"), alSym("tp")}},
				[]any{
					alSym("="),
					[]any{alSym("ce0"), alSym("b1")},
					[]any{alSym("l.eq"), alSym("eb"), []any{alSym("i"), 80}},
				},
				[]any{alSym("br"), alSym("ce0"), alSym("ch0"), alSym("cx1")},
			},
			[]any{
				alSym("block"),
				alSym("ch0"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("ci0"), alSym("b1")},
					[]any{alSym("l.eq"), alSym("lb"), []any{alSym("i"), 16}},
				},
				[]any{alSym("br"), alSym("ci0"), alSym("a0"), alSym("bma")},
			},
			[]any{
				alSym("block"),
				alSym("cx1"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("xi1"), alSym("b1")},
					[]any{alSym("l.eq"), alSym("eb"), []any{alSym("i"), 88}},
				},
				[]any{alSym("br"), alSym("xi1"), alSym("ch1"), alSym("bmf")},
			},
			[]any{
				alSym("block"),
				alSym("ch1"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("ci1"), alSym("b1")},
					[]any{alSym("l.eq"), alSym("lb"), []any{alSym("i"), 16}},
				},
				[]any{alSym("br"), alSym("ci1"), alSym("a1"), alSym("bma")},
			},
			[]any{alSym("block"), alSym("a0"), nil, []any{alSym("ret"), alSym("v")}},
			[]any{alSym("block"), alSym("a1"), nil, []any{alSym("ret"), alSym("vl")}},
			[]any{
				alSym("block"),
				alSym("bma"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("em"), alSym("val")},
					[]any{alSym("h.const"), []any{alSym("data"), alSym("str_ma")}},
				},
				[]any{alSym("trap"), []any{alSym("sym"), alSym("user")}, alSym("em")},
			},
			[]any{
				alSym("block"),
				alSym("bmf"),
				nil,
				[]any{
					alSym("="),
					[]any{alSym("ef"), alSym("val")},
					[]any{alSym("h.const"), []any{alSym("data"), alSym("str_mf")}},
				},
				[]any{alSym("trap"), []any{alSym("sym"), alSym("user")}, alSym("ef")},
			},
		},
	}
}

// Return true iff AIR function `fn` contains a `call.rt` to `callee`.
// local
func xaBeWasmDietFnCallsP(fn any, callee any) any {
	blks := xaAirFnBlocks(fn)
	nb := xaAirVNblks(blks)
	return xaBeWasmDietBlksCallP(blks, 0, nb, callee)
}

// Scan `blks[bi..nb-1]` for a `call.rt` to `callee`.
// local
func xaBeWasmDietBlksCallP(blks any, bi any, nb any, callee any) any {
	if (bi >= nb) {
		return nil
	} else {
		is := xaAirBlkInsts(xaAirVBlkAt(blks, bi))
		ni := xaAirVNinsts(is)
		if alTruthy(xaBeWasmDietInstsCallP(is, 0, ni, callee)) {
			return true
		} else {
			return xaBeWasmDietBlksCallP(blks, alWrap((bi + 1)), nb, callee)
		}
	}
}

// Scan `insts[i..ni-1]` for a `call.rt` to `callee`.
// local
func xaBeWasmDietInstsCallP(insts any, i any, ni any, callee any) any {
	if (i >= ni) {
		return nil
	} else {
		ins := xaAirVInstAt(insts, i)
		a := xaAirInstArgs(ins)
		if (alEqual(alStr(xaAirInstOp(ins)), "call.rt") &&
			pairp(a) &&
			alEq(xaAirVOpTag(alHead(a)), alSym("imm-sym")) &&
			alEqual(alStr(xaAirVOpArg1(alHead(a))), callee)) {
			return true
		} else {
			return xaBeWasmDietInstsCallP(insts, alWrap((i + 1)), ni, callee)
		}
	}
}

// Normalize internal `"user_str"` traps back to `"user"` across `blks[bi..nb-1]` for post-diet AIR verification.
// local
func xaBeWasmDietNormUstrBlks(blks any, bi any, nb any, acc any) any {
	if (bi >= nb) {
		return xaAirListToVec(reverse(acc))
	} else {
		b := xaAirVBlkAt(blks, bi)
		tm := xaAirBlkTerm(b)
		ta := func() any { if ((!(tm == nil)) && alEqual(alStr(xaAirTermOp(tm)), "trap")) { return xaAirTermArgs(tm) }; return nil }()
		ntm := func() any {
			if ((xaListLen(ta) == 2) && alEqual(alStr(xaAirVOpArg1(alHead(ta))), "user_str")) {
				return xaAirMkTerm(
					"trap",
					[]any{[]any{alSym("imm-sym"), "user"}, nth(1, ta)},
					xaAirTermSrc(tm),
					xaAirTermAttrs(tm),
				)
			} else {
				return tm
			}
		}()
		return xaBeWasmDietNormUstrBlks(
			blks,
			alWrap((bi + 1)),
			nb,
			alCons(xaAirMkBlk(
				xaAirBlkId(b),
				xaAirBlkName(b),
				xaAirBlkParams(b),
				xaAirBlkInsts(b),
				ntm,
				xaAirBlkAttrs(b),
			), acc),
		)
	}
}

// Normalize `"user_str"` traps across all functions in `fns` for post-diet AIR verification.
// local
func xaBeWasmDietNormUstrFns(fns any, acc any) any {
	if (fns == nil) {
		return reverse(acc)
	} else {
		fn := alHead(fns)
		bs := xaAirFnBlocks(fn)
		return xaBeWasmDietNormUstrFns(
			alTail(fns),
			alCons(xaAirMkFn(
				xaAirFnName(fn),
				xaAirFnParams(fn),
				xaAirFnRets(fn),
				xaAirFnEffects(fn),
				xaAirFnCaps(fn),
				xaBeWasmDietNormUstrBlks(bs, 0, xaAirVNblks(bs), nil),
				xaAirFnValtbl(fn),
				xaAirFnValord(fn),
				xaAirFnBlkidx(fn),
				xaAirFnAttrs(fn),
			), acc),
		)
	}
}

// Verify post-diet AIR module `m` with `xa-air-verify-mod-opts` after normalizing internal `user_str` traps.
// local
func xaBeWasmDietVerifyPost(m any) any {
	m1 := xaAirMkMod(
		xaAirModName(m),
		xaAirModData(m),
		xaBeWasmDietNormUstrFns(xaAirModFuncs(m), nil),
		xaAirModAttrs(m),
	)
	chk := xaAirVerifyModOpts(m1, true)
	if alTruthy(alHead(chk)) {
		return true
	} else {
		panic(alCat("post-diet AIR verify failed: ", xaAirDrvJoinErrs(nth(1, chk), "")))
	}
}

// CLI self-test (`alien-compiler --call xa-be-wasm-diet-neg-selftest-cli`) verifying all negative diamond/guard/dedup
// counterexamples stay un-rewritten and positive rewrites pass `xa-air-verify-mod-opts` post-diet.
// !caps: (!io !try)
func xaBeWasmDietNegSelftestCli() any {
	pa := xaAirParseMod(xaBeWasmDietNegFixtureA())
	ma := func() any { if alTruthy(xaAirErrP(pa)) { return func() any { panic(alTail(pa)) }() }; return alTail(pa) }()
	ca := xaAirVerifyModOpts(ma, true)
	_a0 := func() any { if alTruthy(alHead(ca)) { return true }; return func() any { panic(xaAirDrvJoinErrs(nth(1, ca), "")) }() }()
	pb := xaAirParseMod(xaBeWasmDietNegFixtureB())
	mb0 := func() any { if alTruthy(xaAirErrP(pb)) { return func() any { panic(alTail(pb)) }() }; return alTail(pb) }()
	cb := xaAirVerifyModOpts(mb0, true)
	_b0 := func() any { if alTruthy(alHead(cb)) { return true }; return func() any { panic(xaAirDrvJoinErrs(nth(1, cb), "")) }() }()
	dmb := xaAirBuildDataMapLoop(xaAirModData(mb0), map[any]any{})
	mb := xaBeWasmSpecPrintMod(mb0, dmb)
	tdCmp := []any{nil, nil, nil, nil, nil, nil, nil, nil, alPut(map[any]any{}, "compact", true)}
	tdDbg := []any{
		nil,
		nil,
		nil,
		nil,
		nil,
		nil,
		nil,
		nil,
		alPut(alPut(map[any]any{}, "compact", true), "dbg", true),
	}
	oa := xaBeWasmSpecF64Mod(ma, nil, tdCmp)
	ob := xaBeWasmSpecF64Mod(mb, nil, tdCmp)
	obd := xaBeWasmSpecF64Mod(mb, nil, tdDbg)
	_v1 := xaBeWasmDietVerifyPost(oa)
	_v2 := xaBeWasmDietVerifyPost(ob)
	_v3 := xaBeWasmDietVerifyPost(obd)
	fa := xaAirModFuncs(oa)
	fb := xaAirModFuncs(ob)
	fbd := xaAirModFuncs(obd)
	ok := alAnd(
		(!(alTruthy(xaBeWasmDietFnCallsP(nth(0, fa), "rt_wasm_vref1")))),
		func() any {
			return alAnd(
				(!(alTruthy(xaBeWasmDietFnCallsP(nth(1, fa), "rt_wasm_vref1")))),
				func() any {
					return alAnd(
						(!(alTruthy(xaBeWasmDietFnCallsP(nth(2, fa), "rt_b_vec_len")))),
						func() any {
							return alAnd(
								(xaAirVNblks(xaAirFnBlocks(nth(3, fa))) == 6),
								func() any {
									return alAnd(
										(xaAirVNblks(xaAirFnBlocks(nth(4, fa))) == 6),
										func() any {
											return alAnd(
												(!(alTruthy(xaBeWasmDietFnCallsP(nth(0, fb), "rt_wasm_match_adt2")))),
												func() any {
													return alAnd(
														(!(alTruthy(xaBeWasmDietFnCallsP(nth(1, fb), "rt_wasm_chk_adt")))),
														func() any {
															return alAnd(
																(xaAirVNblks(xaAirFnBlocks(nth(2, fb))) == 3),
																func() any {
																	return alAnd(
																		(xaAirVNblks(xaAirFnBlocks(nth(3, fb))) == 2),
																		func() any {
																			return alAnd(
																				(xaAirVNblks(xaAirFnBlocks(nth(3, fbd))) == 3),
																				func() any {
																					return xaBeWasmDietFnCallsP(nth(4, fb), "rt_wasm_match_adt2")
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
	if alTruthy(ok) {
		print("[PASS] wasm compact diet negative/positive + post-diet AIR verify self-test")
		return 0
	} else {
		panic("wasm compact diet negative/positive assertion failed")
	}
}

