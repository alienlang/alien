// [Alien pure view (go) | 84 fns, 0 structs | 2 effectful]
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
func alShr(a, b int64) int64 { return a >> (uint(b) & 63) }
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
		[]any{
			alSym("func"),
			alSym("neg_veclen_shared_braw"),
			[]any{[]any{alSym("v"), alSym("val")}, []any{alSym("p"), alSym("b1")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("attrs"),
				[]any{alSym("effects"), alSym("read"), alSym("div")},
				[]any{alSym("caps")},
			},
			[]any{
				alSym("block"),
				alSym("entry"),
				[]any{[]any{alSym("v"), alSym("val")}, []any{alSym("p"), alSym("b1")}},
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
				[]any{alSym("jump"), alSym("bj"), alSym("d2")},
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
				[]any{alSym("jump"), alSym("bj"), alSym("e2")},
			},
			[]any{
				alSym("block"),
				alSym("bj"),
				[]any{[]any{alSym("res"), alSym("val")}},
				[]any{alSym("br"), alSym("p"), alSym("bret"), alSym("braw")},
			},
			[]any{alSym("block"), alSym("bret"), nil, []any{alSym("ret"), alSym("res")}},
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
		[]any{
			alSym("func"),
			alSym("neg_match2_shared_ch0"),
			[]any{
				[]any{alSym("v"), alSym("val")},
				[]any{alSym("vl"), alSym("val")},
				[]any{alSym("p"), alSym("b1")},
			},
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
				[]any{
					[]any{alSym("v"), alSym("val")},
					[]any{alSym("vl"), alSym("val")},
					[]any{alSym("p"), alSym("b1")},
				},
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
			[]any{
				alSym("block"),
				alSym("a0"),
				nil,
				[]any{alSym("br"), alSym("p"), alSym("a1"), alSym("ch0")},
			},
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
		[]any{
			alSym("func"),
			alSym("pos_match2_coll"),
			[]any{
				[]any{alSym("v"), alSym("val")},
				[]any{alSym("vl"), alSym("val")},
				[]any{alSym("__wm2a_0"), alSym("val")},
				[]any{alSym("__wm2f_0"), alSym("val")},
				[]any{alSym("__wm2r_0"), alSym("val")},
				[]any{alSym("__wm2c_0"), alSym("val")},
			},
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
				[]any{
					[]any{alSym("v"), alSym("val")},
					[]any{alSym("vl"), alSym("val")},
					[]any{alSym("__wm2a_0"), alSym("val")},
					[]any{alSym("__wm2f_0"), alSym("val")},
					[]any{alSym("__wm2r_0"), alSym("val")},
					[]any{alSym("__wm2c_0"), alSym("val")},
				},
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
			[]any{alSym("block"), alSym("a0"), nil, []any{alSym("ret"), alSym("__wm2a_0")}},
			[]any{alSym("block"), alSym("a1"), nil, []any{alSym("ret"), alSym("__wm2r_0")}},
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
												(!(alTruthy(xaBeWasmDietFnCallsP(nth(5, fa), "rt_b_vec_len")))),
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
																							return alAnd(
																								xaBeWasmDietFnCallsP(nth(4, fb), "rt_wasm_match_adt2"),
																								func() any {
																									return alAnd(
																										(!(alTruthy(xaBeWasmDietFnCallsP(nth(5, fb), "rt_wasm_match_adt2")))),
																										func() any {
																											return xaBeWasmDietFnCallsP(nth(6, fb), "rt_wasm_match_adt2")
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
	if alTruthy(ok) {
		print("[PASS] wasm compact diet negative/positive + post-diet AIR verify self-test")
		return 0
	} else {
		panic("wasm compact diet negative/positive assertion failed")
	}
}

// Verify a 0-param non-handler 1-inst compare-and-branch block `(= (c b1) (op (var lhs) (imm-i imm))) ; (br c ok err)`.
// local
func xaBeWasmGdAdtCmpBrP(blk any, op any, lhs any, imm any, ok any, err any, uc any) any {
	if ((blk == nil) ||
		pairp(xaAirBlkParams(blk)) ||
		alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(blk), "handler")) ||
		(!(xaAirVNinsts(xaAirBlkInsts(blk)) == 1))) {
		return nil
	} else {
		i0 := xaAirVInstAt(xaAirBlkInsts(blk), 0)
		c := xaBeWasmGdDst(i0)
		a0 := xaAirInstArgs(i0)
		tm := xaAirBlkTerm(blk)
		ta := func() any { if ((!(tm == nil)) && alEqual(alStr(xaAirTermOp(tm)), "br")) { return xaAirTermArgs(tm) }; return nil }()
		return alAnd(
			c,
			func() any {
				return (alEqual(alGet(uc, c), 1) &&
					alEqual(alStr(xaAirInstOp(i0)), op) &&
					(xaListLen(a0) == 2) &&
					alEq(xaAirVOpTag(nth(0, a0)), alSym("var")) &&
					alEqual(xaAirVOpArg1(nth(0, a0)), lhs) &&
					alEq(xaAirVOpTag(nth(1, a0)), alSym("imm-i")) &&
					alEqual(xaAirVOpArg1(nth(1, a0)), imm) &&
					(xaListLen(ta) == 3) &&
					alEq(xaAirVOpTag(nth(0, ta)), alSym("var")) &&
					alEqual(xaAirVOpArg1(nth(0, ta)), c) &&
					alEqual(nth(1, nth(1, ta)), ok) &&
					(nth(2, nth(1, ta)) == nil) &&
					alEqual(nth(1, nth(2, ta)), err) &&
					(nth(2, nth(2, ta)) == nil))
			},
		)
	}
}

// Verify a 0-param non-handler 3-inst BigInt compare block (`call.rt rnm a0 a1; l.val.bits; l.ne 7; br ok err`).
// local
func xaBeWasmGdAdtRtBrP(blk any, rnm any, a0 any, a1 any, ok any, err any, uc any) any {
	if ((blk == nil) ||
		pairp(xaAirBlkParams(blk)) ||
		alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(blk), "handler")) ||
		(!(xaAirVNinsts(xaAirBlkInsts(blk)) == 3))) {
		return nil
	} else {
		is := xaAirBlkInsts(blk)
		i0 := xaAirVInstAt(is, 0)
		i1 := xaAirVInstAt(is, 1)
		i2 := xaAirVInstAt(is, 2)
		r := xaBeWasmGdDst(i0)
		w := xaBeWasmGdDst(i1)
		c := xaBeWasmGdDst(i2)
		g0 := xaAirInstArgs(i0)
		g1 := xaAirInstArgs(i1)
		g2 := xaAirInstArgs(i2)
		tm := xaAirBlkTerm(blk)
		ta := func() any { if ((!(tm == nil)) && alEqual(alStr(xaAirTermOp(tm)), "br")) { return xaAirTermArgs(tm) }; return nil }()
		return alAnd(
			r,
			func() any {
				return alAnd(
					w,
					func() any {
						return alAnd(
							c,
							func() any {
								return (alEqual(alGet(uc, r), 1) &&
									alEqual(alGet(uc, w), 1) &&
									alEqual(alGet(uc, c), 1) &&
									alEqual(alStr(xaAirInstOp(i0)), "call.rt") &&
									(xaListLen(g0) == 3) &&
									alEq(xaAirVOpTag(nth(0, g0)), alSym("imm-sym")) &&
									alEqual(alStr(xaAirVOpArg1(nth(0, g0))), rnm) &&
									alEq(xaAirVOpTag(nth(1, g0)), alSym("var")) &&
									alEqual(xaAirVOpArg1(nth(1, g0)), a0) &&
									alEq(xaAirVOpTag(nth(2, g0)), alSym("var")) &&
									alEqual(xaAirVOpArg1(nth(2, g0)), a1) &&
									alEqual(alStr(xaAirInstOp(i1)), "l.val.bits") &&
									(xaListLen(g1) == 1) &&
									alEq(xaAirVOpTag(alHead(g1)), alSym("var")) &&
									alEqual(xaAirVOpArg1(alHead(g1)), r) &&
									alEqual(alStr(xaAirInstOp(i2)), "l.ne") &&
									(xaListLen(g2) == 2) &&
									alEq(xaAirVOpTag(nth(0, g2)), alSym("var")) &&
									alEqual(xaAirVOpArg1(nth(0, g2)), w) &&
									alEq(xaAirVOpTag(nth(1, g2)), alSym("imm-i")) &&
									alEqual(xaAirVOpArg1(nth(1, g2)), 7) &&
									(xaListLen(ta) == 3) &&
									alEq(xaAirVOpTag(nth(0, ta)), alSym("var")) &&
									alEqual(xaAirVOpArg1(nth(0, ta)), c) &&
									alEqual(nth(1, nth(1, ta)), ok) &&
									(nth(2, nth(1, ta)) == nil) &&
									alEqual(nth(1, nth(2, ta)), err) &&
									(nth(2, nth(2, ta)) == nil))
							},
						)
					},
				)
			},
		)
	}
}

// Verify upper-bound tail `b14 -> {b15, blt} -> {ok, err}` of the ADT slow BigInt range check.
// local
func xaBeWasmGdAdtHiOkP(b14 any, tv any, hi_w any, ok any, err any, bmap any, uc any) any {
	if ((b14 == nil) ||
		pairp(xaAirBlkParams(b14)) ||
		alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(b14), "handler")) ||
		(!(xaAirVNinsts(xaAirBlkInsts(b14)) == 4))) {
		return nil
	} else {
		is := xaAirBlkInsts(b14)
		n0 := xaAirVInstAt(is, 0)
		n1 := xaAirVInstAt(is, 1)
		n2 := xaAirVInstAt(is, 2)
		n3 := xaAirVInstAt(is, 3)
		v21 := xaBeWasmGdDst(n0)
		w14 := xaBeWasmGdDst(n1)
		t14 := xaBeWasmGdDst(n2)
		c14 := xaBeWasmGdDst(n3)
		a0 := xaAirInstArgs(n0)
		a1 := xaAirInstArgs(n1)
		a2 := xaAirInstArgs(n2)
		a3 := xaAirInstArgs(n3)
		tm := xaAirBlkTerm(b14)
		ta := func() any { if ((!(tm == nil)) && alEqual(alStr(xaAirTermOp(tm)), "br")) { return xaAirTermArgs(tm) }; return nil }()
		return alAnd(
			v21,
			func() any {
				return alAnd(
					w14,
					func() any {
						return alAnd(
							t14,
							func() any {
								return alAnd(
									c14,
									func() any {
										return alAnd(
											alEqual(alGet(uc, v21), 1),
											func() any {
												return alAnd(
													alEqual(alGet(uc, w14), 2),
													func() any {
														return alAnd(
															alEqual(alGet(uc, t14), 1),
															func() any {
																return alAnd(
																	alEqual(alGet(uc, c14), 1),
																	func() any {
																		return alAnd(
																			alEqual(alStr(xaAirInstOp(n0)), "h.const"),
																			func() any {
																				return alAnd(
																					(xaListLen(a0) == 1),
																					func() any {
																						return alAnd(
																							alEq(xaAirVOpTag(alHead(a0)), alSym("imm-i")),
																							func() any {
																								return alAnd(
																									alEqual(xaAirVOpArg1(alHead(a0)), alShr(hi_w, 3)),
																									func() any {
																										return alAnd(
																											alEqual(alStr(xaAirInstOp(n1)), "l.val.bits"),
																											func() any {
																												return alAnd(
																													(xaListLen(a1) == 1),
																													func() any {
																														return alAnd(
																															alEq(xaAirVOpTag(alHead(a1)), alSym("var")),
																															func() any {
																																return alAnd(
																																	alEqual(xaAirVOpArg1(alHead(a1)), tv),
																																	func() any {
																																		return alAnd(
																																			alEqual(alStr(xaAirInstOp(n2)), "l.and"),
																																			func() any {
																																				return alAnd(
																																					(xaListLen(a2) == 2),
																																					func() any {
																																						return alAnd(
																																							alEq(xaAirVOpTag(nth(0, a2)), alSym("var")),
																																							func() any {
																																								return alAnd(
																																									alEqual(xaAirVOpArg1(nth(0, a2)), w14),
																																									func() any {
																																										return alAnd(
																																											alEq(xaAirVOpTag(nth(1, a2)), alSym("imm-i")),
																																											func() any {
																																												return alAnd(
																																													alEqual(xaAirVOpArg1(nth(1, a2)), 7),
																																													func() any {
																																														return alAnd(
																																															alEqual(alStr(xaAirInstOp(n3)), "l.eq"),
																																															func() any {
																																																return alAnd(
																																																	(xaListLen(a3) == 2),
																																																	func() any {
																																																		return alAnd(
																																																			alEq(xaAirVOpTag(nth(0, a3)), alSym("var")),
																																																			func() any {
																																																				return alAnd(
																																																					alEqual(xaAirVOpArg1(nth(0, a3)), t14),
																																																					func() any {
																																																						return alAnd(
																																																							alEq(xaAirVOpTag(nth(1, a3)), alSym("imm-i")),
																																																							func() any {
																																																								return alAnd(
																																																									alEqual(xaAirVOpArg1(nth(1, a3)), 0),
																																																									func() any {
																																																										return alAnd(
																																																											(xaListLen(ta) == 3),
																																																											func() any {
																																																												return alAnd(
																																																													alEq(xaAirVOpTag(nth(0, ta)), alSym("var")),
																																																													func() any {
																																																														return alAnd(
																																																															alEqual(xaAirVOpArg1(nth(0, ta)), c14),
																																																															func() any {
																																																																return alAnd(
																																																																	(nth(2, nth(1, ta)) == nil),
																																																																	func() any {
																																																																		return alAnd(
																																																																			(nth(2, nth(2, ta)) == nil),
																																																																			func() any {
																																																																				return alAnd(
																																																																					xaBeWasmGdAdtCmpBrP(alGet(bmap, nth(1, nth(1, ta))), "l.lt", w14, hi_w, ok, err, uc),
																																																																					func() any {
																																																																						return xaBeWasmGdAdtRtBrP(alGet(bmap, nth(1, nth(2, ta))), "rt_b_lt", tv, v21, ok, err, uc)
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
}

// Verify every block, operand, truth conversion, and use-count in the ADT slow BigInt range check
// (`b_big -> b_j -> b_a13 -> {b12, bge} -> b14 -> {b15, blt}`) so tag-6 BigInts are provably rejected.
func xaBeWasmGdAdtSlowOkP(b_big any, b_j any, bj_nm any, tv any, tb any, ta any, ct0 any, lo_w any, hi_w any, ok any, err any, bmap any, uc any) any {
	if ((b_big == nil) ||
		(b_j == nil) ||
		pairp(xaAirBlkParams(b_big)) ||
		alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(b_big), "handler")) ||
		alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(b_j), "handler")) ||
		(!(xaAirVNinsts(xaAirBlkInsts(b_big)) == 1)) ||
		(!(xaListLen(xaAirBlkParams(b_j)) == 1)) ||
		(!(xaAirVNinsts(xaAirBlkInsts(b_j)) == 0))) {
		return nil
	} else {
		j0 := xaAirVInstAt(xaAirBlkInsts(b_big), 0)
		j0d := xaBeWasmGdDst(j0)
		ja0 := xaAirInstArgs(j0)
		jp := alHead(alHead(xaAirBlkParams(b_j)))
		tm1 := xaAirBlkTerm(b_big)
		tm2 := xaAirBlkTerm(b_j)
		t2a := func() any { if ((!(tm2 == nil)) && alEqual(alStr(xaAirTermOp(tm2)), "br")) { return xaAirTermArgs(tm2) }; return nil }()
		tm2Ok := (alEqual(alGet(uc, jp), 1) &&
			(xaListLen(t2a) == 3) &&
			alEq(xaAirVOpTag(nth(0, t2a)), alSym("var")) &&
			alEqual(xaAirVOpArg1(nth(0, t2a)), jp) &&
			(nth(2, nth(1, t2a)) == nil) &&
			alEqual(nth(1, nth(2, t2a)), err) &&
			(nth(2, nth(2, t2a)) == nil))
		a13Nm := func() any { if alTruthy(tm2Ok) { return nth(1, nth(1, t2a)) }; return nil }()
		tm1Op := func() any { if (tm1 == nil) { return "" }; return alStr(xaAirTermOp(tm1)) }()
		t1a := func() any { if (tm1 == nil) { return nil }; return xaAirTermArgs(tm1) }()
		tm1Ok := alAnd(
			j0d,
			func() any {
				return (alEqual(alGet(uc, j0d), 1) &&
					((alEqual(tm1Op, "jump") &&
							(xaListLen(t1a) == 1) &&
							alEq(alHead(alHead(t1a)), alSym("blk-ref")) &&
							alEqual(nth(1, alHead(t1a)), bj_nm) &&
							(xaListLen(nth(2, alHead(t1a))) == 1) &&
							alEq(xaAirVOpTag(alHead(nth(2, alHead(t1a)))), alSym("var")) &&
							alEqual(xaAirVOpArg1(alHead(nth(2, alHead(t1a)))), j0d)) ||
						(alEqual(tm1Op, "br") &&
							(xaListLen(t1a) == 3) &&
							alEq(xaAirVOpTag(nth(0, t1a)), alSym("var")) &&
							alEqual(xaAirVOpArg1(nth(0, t1a)), j0d) &&
							alEqual(nth(1, nth(1, t1a)), a13Nm) &&
							(nth(2, nth(1, t1a)) == nil) &&
							alEqual(nth(1, nth(2, t1a)), err) &&
							(nth(2, nth(2, t1a)) == nil))))
			},
		)
		b_a13 := func() any {
			if (alTruthy(tm1Ok) &&
				alTruthy(tm2Ok) &&
				alEqual(alStr(xaAirInstOp(j0)), "l.eq") &&
				(xaListLen(ja0) == 2) &&
				alEq(xaAirVOpTag(nth(0, ja0)), alSym("var")) &&
				alEqual(xaAirVOpArg1(nth(0, ja0)), ta) &&
				alEq(xaAirVOpTag(nth(1, ja0)), alSym("imm-i")) &&
				alEqual(xaAirVOpArg1(nth(1, ja0)), 6)) {
				return alGet(bmap, a13Nm)
			} else {
				return nil
			}
		}()
		if ((!(b_a13 == nil)) &&
			(xaAirBlkParams(b_a13) == nil) &&
			(!(alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(b_a13), "handler")))) &&
			(xaAirVNinsts(xaAirBlkInsts(b_a13)) == 1)) {
			k0 := xaAirVInstAt(xaAirBlkInsts(b_a13), 0)
			v19 := xaBeWasmGdDst(k0)
			ka0 := xaAirInstArgs(k0)
			tm3 := xaAirBlkTerm(b_a13)
			t3a := func() any { if ((!(tm3 == nil)) && alEqual(alStr(xaAirTermOp(tm3)), "br")) { return xaAirTermArgs(tm3) }; return nil }()
			if (alTruthy(v19) &&
				alEqual(alGet(uc, v19), 1) &&
				alEqual(alStr(xaAirInstOp(k0)), "h.const") &&
				(xaListLen(ka0) == 1) &&
				alEq(xaAirVOpTag(alHead(ka0)), alSym("imm-i")) &&
				alEqual(xaAirVOpArg1(alHead(ka0)), alShr(lo_w, 3)) &&
				(xaListLen(t3a) == 3) &&
				alEq(xaAirVOpTag(nth(0, t3a)), alSym("var")) &&
				alEqual(xaAirVOpArg1(nth(0, t3a)), ct0) &&
				(nth(2, nth(1, t3a)) == nil) &&
				(nth(2, nth(2, t3a)) == nil)) {
				b12 := alGet(bmap, nth(1, nth(1, t3a)))
				bge := alGet(bmap, nth(1, nth(2, t3a)))
				t12 := func() any {
					if ((!(b12 == nil)) &&
						(!(xaAirBlkTerm(b12) == nil)) &&
						alEqual(alStr(xaAirTermOp(xaAirBlkTerm(b12))), "br")) {
						return xaAirTermArgs(xaAirBlkTerm(b12))
					} else {
						return nil
					}
				}()
				b14Nm := func() any { if (xaListLen(t12) == 3) { return nth(1, nth(1, t12)) }; return nil }()
				return alAnd(
					(!(b14Nm == nil)),
					func() any {
						return alAnd(
							xaBeWasmGdAdtCmpBrP(b12, "l.ge", tb, lo_w, b14Nm, err, uc),
							func() any {
								return alAnd(
									xaBeWasmGdAdtRtBrP(bge, "rt_b_ge", tv, v19, b14Nm, err, uc),
									func() any {
										return xaBeWasmGdAdtHiOkP(alGet(bmap, b14Nm), tv, hi_w, ok, err, bmap, uc)
									},
								)
							},
						)
					},
				)
			} else {
				return nil
			}
		} else {
			return nil
		}
	}
}

// Increment incoming edge counts in `m` for every `(blk-ref tgt ...)` operand in terminator args `ops`.
// local
func xaBeWasmGdPredOps(ops any, m any) any {
	if (ops == nil) {
		return m
	} else {
		x := alHead(ops)
		if (pairp(x) && alEq(alHead(x), alSym("blk-ref"))) {
			tn := nth(1, x)
			c := alGet(m, tn)
			return xaBeWasmGdPredOps(
				alTail(ops),
				alPut(m, tn, func() any { if (c == nil) { return 1 }; return alWrap((c + 1)) }()),
			)
		} else if (pairp(x) &&
			alEq(alHead(x), alSym("sw-arm")) &&
			pairp(nth(2, x)) &&
			alEq(alHead(nth(2, x)), alSym("blk-ref"))) {
			tn := nth(1, nth(2, x))
			c := alGet(m, tn)
			return xaBeWasmGdPredOps(
				alTail(ops),
				alPut(m, tn, func() any { if (c == nil) { return 1 }; return alWrap((c + 1)) }()),
			)
		} else {
			return xaBeWasmGdPredOps(alTail(ops), m)
		}
	}
}

// Count incoming terminator edge references for every block across `blks[bi..nb-1]`.
func xaBeWasmGdPredCounts(blks any, bi any, nb any, m any) any {
	if (bi >= nb) {
		return m
	} else {
		tm := xaAirBlkTerm(xaAirVBlkAt(blks, bi))
		return xaBeWasmGdPredCounts(
			blks,
			alWrap((bi + 1)),
			nb,
			func() any { if (tm == nil) { return m }; return xaBeWasmGdPredOps(xaAirTermArgs(tm), m) }(),
		)
	}
}

// Match a 0-param 1-inst non-handler jump block `(= (r val) (l.load (type val) v (i off))) ; (jump j r)` with `uc[r]==1`.
func xaBeWasmDmLoadJump(blk any, uc any) any {
	if ((blk == nil) ||
		pairp(xaAirBlkParams(blk)) ||
		alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(blk), "handler")) ||
		(!(xaAirVNinsts(xaAirBlkInsts(blk)) == 1))) {
		return nil
	} else {
		i0 := xaAirVInstAt(xaAirBlkInsts(blk), 0)
		dn := xaBeWasmGdDst(i0)
		a0 := xaAirInstArgs(i0)
		tm := xaAirBlkTerm(blk)
		ta := func() any { if ((!(tm == nil)) && alEqual(alStr(xaAirTermOp(tm)), "jump")) { return xaAirTermArgs(tm) }; return nil }()
		if (alTruthy(dn) &&
			alEqual(alGet(uc, dn), 1) &&
			alEqual(alStr(xaAirInstOp(i0)), "l.load") &&
			(xaListLen(a0) == 3) &&
			alEqual(xaAirVOpArg1(nth(0, a0)), "val") &&
			alEq(xaAirVOpTag(nth(1, a0)), alSym("var")) &&
			alEq(xaAirVOpTag(nth(2, a0)), alSym("imm-i")) &&
			(xaListLen(ta) == 1) &&
			alEq(alHead(alHead(ta)), alSym("blk-ref")) &&
			(xaListLen(nth(2, alHead(ta))) == 1) &&
			alEq(xaAirVOpTag(alHead(nth(2, alHead(ta)))), alSym("var")) &&
			alEqual(xaAirVOpArg1(alHead(nth(2, alHead(ta)))), dn)) {
			return []any{xaAirVOpArg1(nth(1, a0)), xaAirVOpArg1(nth(2, a0)), nth(1, alHead(ta))}
		} else {
			return nil
		}
	}
}

// Match a 0-param 1-inst non-handler jump block `(= (r val) (call.rt (sym rnm) args...)) ; (jump j r [(i 0)])` with `uc[r]==1`.
func xaBeWasmDmRtJump(blk any, uc any) any {
	if ((blk == nil) ||
		pairp(xaAirBlkParams(blk)) ||
		alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(blk), "handler")) ||
		(!(xaAirVNinsts(xaAirBlkInsts(blk)) == 1))) {
		return nil
	} else {
		i0 := xaAirVInstAt(xaAirBlkInsts(blk), 0)
		dn := xaBeWasmGdDst(i0)
		a0 := xaAirInstArgs(i0)
		tm := xaAirBlkTerm(blk)
		ta := func() any { if ((!(tm == nil)) && alEqual(alStr(xaAirTermOp(tm)), "jump")) { return xaAirTermArgs(tm) }; return nil }()
		ja := func() any { if ((xaListLen(ta) == 1) && alEq(alHead(alHead(ta)), alSym("blk-ref"))) { return nth(2, alHead(ta)) }; return nil }()
		ex := func() any { if pairp(ja) { return alTail(ja) }; return nil }()
		if (alTruthy(dn) &&
			alEqual(alGet(uc, dn), 1) &&
			alEqual(alStr(xaAirInstOp(i0)), "call.rt") &&
			pairp(a0) &&
			alEq(xaAirVOpTag(alHead(a0)), alSym("imm-sym")) &&
			pairp(ja) &&
			alEq(xaAirVOpTag(alHead(ja)), alSym("var")) &&
			alEqual(xaAirVOpArg1(alHead(ja)), dn) &&
			((ex == nil) ||
				((alTail(ex) == nil) &&
					alEq(xaAirVOpTag(alHead(ex)), alSym("imm-i")) &&
					alEqual(xaAirVOpArg1(alHead(ex)), 0)))) {
			return []any{alStr(xaAirVOpArg1(alHead(a0))), alTail(a0), nth(1, alHead(ta)), ex}
		} else {
			return nil
		}
	}
}

// Match a 0-param non-handler 1-inst `l.eq` branch block `(= (c b1) (l.eq (var lhs) (imm-i imm))) ; (br c t f)` with `uc[c]==1`.
// local
func xaBeWasmDmEqBr(blk any, lhs any, imm any, uc any) any {
	if ((blk == nil) ||
		pairp(xaAirBlkParams(blk)) ||
		alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(blk), "handler")) ||
		(!(xaAirVNinsts(xaAirBlkInsts(blk)) == 1))) {
		return nil
	} else {
		i0 := xaAirVInstAt(xaAirBlkInsts(blk), 0)
		c := xaBeWasmGdDst(i0)
		a0 := xaAirInstArgs(i0)
		tm := xaAirBlkTerm(blk)
		ta := func() any { if ((!(tm == nil)) && alEqual(alStr(xaAirTermOp(tm)), "br")) { return xaAirTermArgs(tm) }; return nil }()
		if (alTruthy(c) &&
			alEqual(alGet(uc, c), 1) &&
			alEqual(alStr(xaAirInstOp(i0)), "l.eq") &&
			(xaListLen(a0) == 2) &&
			alEq(xaAirVOpTag(nth(0, a0)), alSym("var")) &&
			alEqual(xaAirVOpArg1(nth(0, a0)), lhs) &&
			alEq(xaAirVOpTag(nth(1, a0)), alSym("imm-i")) &&
			((imm == nil) || alEqual(xaAirVOpArg1(nth(1, a0)), imm)) &&
			(xaListLen(ta) == 3) &&
			alEq(xaAirVOpTag(nth(0, ta)), alSym("var")) &&
			alEqual(xaAirVOpArg1(nth(0, ta)), c) &&
			(nth(2, nth(1, ta)) == nil) &&
			(nth(2, nth(2, ta)) == nil)) {
			return []any{xaAirVOpArg1(nth(1, a0)), nth(1, nth(1, ta)), nth(1, nth(2, ta))}
		} else {
			return nil
		}
	}
}

// Match a 2-arm 1-field ADT dispatch starting at `b` with zero escaping defs and single-predecessor `bt`.
// Returns `(list v-op vlen-op t0-imm t1-imm ma-str mf-str arm0 arm1)` or nil.
// local
func xaBeWasmGdMatch2Check(is any, ni any, ta any, entry any, bmap any, uc any, inCnt any) any {
	if ((ni < 2) ||
		(!(xaListLen(ta) == 3)) ||
		(!(alEq(xaAirVOpTag(nth(0, ta)), alSym("var")))) ||
		(!(nth(2, nth(1, ta)) == nil)) ||
		(!(nth(2, nth(2, ta)) == nil))) {
		return nil
	} else {
		i0 := xaAirVInstAt(is, alWrap((ni - 2)))
		i1 := xaAirVInstAt(is, alWrap((ni - 1)))
		lb := xaBeWasmGdDst(i0)
		c0 := xaBeWasmGdDst(i1)
		a0 := xaAirInstArgs(i0)
		a1 := xaAirInstArgs(i1)
		rt0Nm := nth(1, nth(1, ta))
		errNm := nth(1, nth(2, ta))
		rt0 := xaBeWasmDmRtJump(alGet(bmap, rt0Nm), uc)
		mf := xaBeWasmGdErrStr(alGet(bmap, errNm))
		btNm := func() any { if (rt0 == nil) { return nil }; return nth(2, rt0) }()
		bt := func() any {
			if (alTruthy(lb) &&
				alTruthy(c0) &&
				alTruthy(rt0) &&
				alTruthy(mf) &&
				alEqual(alGet(uc, lb), 3) &&
				alEqual(alGet(uc, c0), 1) &&
				alEqual(alStr(xaAirInstOp(i0)), "l.val.bits") &&
				(xaListLen(a0) == 1) &&
				alEq(xaAirVOpTag(alHead(a0)), alSym("var")) &&
				alEqual(alStr(xaAirInstOp(i1)), "l.ge") &&
				(xaListLen(a1) == 2) &&
				alEq(xaAirVOpTag(nth(0, a1)), alSym("var")) &&
				alEqual(xaAirVOpArg1(nth(0, a1)), lb) &&
				alEq(xaAirVOpTag(nth(1, a1)), alSym("imm-i")) &&
				alEqual(xaAirVOpArg1(nth(1, a1)), 8) &&
				alEqual(xaAirVOpArg1(nth(0, ta)), c0) &&
				alEqual(nth(0, rt0), "rt_wasm_vref0") &&
				(xaListLen(nth(1, rt0)) == 1) &&
				alEq(xaAirVOpTag(alHead(nth(1, rt0))), alSym("var")) &&
				(nth(3, rt0) == nil) &&
				(!(alEqual(rt0Nm, entry))) &&
				alEqual(alGet(inCnt, rt0Nm), 1) &&
				(!(alEqual(btNm, entry))) &&
				alEqual(alGet(inCnt, btNm), 1)) {
				return alGet(bmap, btNm)
			} else {
				return nil
			}
		}()
		if ((!(bt == nil)) &&
			(!(alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(bt), "handler")))) &&
			(xaListLen(xaAirBlkParams(bt)) == 1) &&
			(xaAirVNinsts(xaAirBlkInsts(bt)) == 2) &&
			(!(xaAirBlkTerm(bt) == nil)) &&
			alEqual(alStr(xaAirTermOp(xaAirBlkTerm(bt))), "br")) {
			tp := alHead(alHead(xaAirBlkParams(bt)))
			tis := xaAirBlkInsts(bt)
			tta := xaAirTermArgs(xaAirBlkTerm(bt))
			t0 := xaAirVInstAt(tis, 0)
			t1 := xaAirVInstAt(tis, 1)
			eb := xaBeWasmGdDst(t0)
			ce0 := xaBeWasmGdDst(t1)
			ta0 := xaAirInstArgs(t0)
			ta1 := xaAirInstArgs(t1)
			btOk := alAnd(
				eb,
				func() any {
					return alAnd(
						ce0,
						func() any {
							return (alEqual(alGet(uc, tp), 1) &&
								alEqual(alGet(uc, eb), 2) &&
								alEqual(alGet(uc, ce0), 1) &&
								alEqual(alStr(xaAirInstOp(t0)), "l.val.bits") &&
								(xaListLen(ta0) == 1) &&
								alEq(xaAirVOpTag(alHead(ta0)), alSym("var")) &&
								alEqual(xaAirVOpArg1(alHead(ta0)), tp) &&
								alEqual(alStr(xaAirInstOp(t1)), "l.eq") &&
								(xaListLen(ta1) == 2) &&
								alEq(xaAirVOpTag(nth(0, ta1)), alSym("var")) &&
								alEqual(xaAirVOpArg1(nth(0, ta1)), eb) &&
								alEq(xaAirVOpTag(nth(1, ta1)), alSym("imm-i")) &&
								(xaListLen(tta) == 3) &&
								alEq(xaAirVOpTag(nth(0, tta)), alSym("var")) &&
								alEqual(xaAirVOpArg1(nth(0, tta)), ce0) &&
								(nth(2, nth(1, tta)) == nil) &&
								(nth(2, nth(2, tta)) == nil))
						},
					)
				},
			)
			ch0Nm := func() any { if alTruthy(btOk) { return nth(1, nth(1, tta)) }; return nil }()
			cx1Nm := func() any { if alTruthy(btOk) { return nth(1, nth(2, tta)) }; return nil }()
			mCh0 := func() any { if (alTruthy(btOk) && (!(alEqual(ch0Nm, entry))) && alEqual(alGet(inCnt, ch0Nm), 1)) { return xaBeWasmDmEqBr(alGet(bmap, ch0Nm), lb, 16, uc) }; return nil }()
			mCx1 := func() any { if ((!(mCh0 == nil)) && (!(alEqual(cx1Nm, entry))) && alEqual(alGet(inCnt, cx1Nm), 1)) { return xaBeWasmDmEqBr(alGet(bmap, cx1Nm), eb, nil, uc) }; return nil }()
			ch1Nm := func() any { if ((!(mCx1 == nil)) && alEqual(nth(2, mCx1), errNm)) { return nth(1, mCx1) }; return nil }()
			mCh1 := func() any { if ((!(ch1Nm == nil)) && (!(alEqual(ch1Nm, entry))) && alEqual(alGet(inCnt, ch1Nm), 1)) { return xaBeWasmDmEqBr(alGet(bmap, ch1Nm), lb, 16, uc) }; return nil }()
			ma0 := func() any { if (mCh0 == nil) { return nil }; return xaBeWasmGdErrStr(alGet(bmap, nth(2, mCh0))) }()
			ma1 := func() any { if (mCh1 == nil) { return nil }; return xaBeWasmGdErrStr(alGet(bmap, nth(2, mCh1))) }()
			if (alTruthy(ma0) && alEqual(ma1, ma0)) {
				arm0 := nth(1, mCh0)
				arm1 := nth(1, mCh1)
				if (alEqual(arm0, rt0Nm) ||
					alEqual(arm0, btNm) ||
					alEqual(arm0, ch0Nm) ||
					alEqual(arm0, cx1Nm) ||
					alEqual(arm0, ch1Nm) ||
					alEqual(arm1, rt0Nm) ||
					alEqual(arm1, btNm) ||
					alEqual(arm1, ch0Nm) ||
					alEqual(arm1, cx1Nm) ||
					alEqual(arm1, ch1Nm)) {
					return nil
				} else {
					return []any{
						alHead(nth(1, rt0)),
						alHead(a0),
						xaAirVOpArg1(nth(1, ta1)),
						nth(0, mCx1),
						ma0,
						mf,
						arm0,
						arm1,
					}
				}
			} else {
				return nil
			}
		} else {
			return nil
		}
	}
}

// Collapse 2-arm 1-field ADT `match` (`l.val.bits vlen; l.ge 8 -> rt_wasm_vref0 -> ==t0/==16 | ==t1/==16`)
// into one `rt_wasm_match_adt2` call across `blks[bi..nb-1]`.
func xaBeWasmGdMatch2Blks(blks any, bi any, nb any, entry any, bmap any, uc any, inCnt any, vt any, nid any, acc any) any {
	if (bi >= nb) {
		return []any{xaAirListToVec(reverse(acc)), vt, nid}
	} else {
		b := xaAirVBlkAt(blks, bi)
		is := xaAirBlkInsts(b)
		ni := xaAirVNinsts(is)
		tm := xaAirBlkTerm(b)
		ta := func() any { if ((!(tm == nil)) && alEqual(alStr(xaAirTermOp(tm)), "br")) { return xaAirTermArgs(tm) }; return nil }()
		m2 := func() any { if (ta == nil) { return nil }; return xaBeWasmGdMatch2Check(is, ni, ta, entry, bmap, uc, inCnt) }()
		if (m2 == nil) {
			return xaBeWasmGdMatch2Blks(
				blks,
				alWrap((bi + 1)),
				nb,
				entry,
				bmap,
				uc,
				inCnt,
				vt,
				nid,
				alCons(b, acc),
			)
		} else {
			tsrc := xaAirTermSrc(tm)
			vma := alHead(xaBeWasmGdFresh("__wm2a_", vt, uc, nid))
			vmf := alHead(xaBeWasmGdFresh("__wm2f_", vt, uc, nid))
			vr := alHead(xaBeWasmGdFresh("__wm2r_", vt, uc, nid))
			vc := alHead(xaBeWasmGdFresh("__wm2c_", vt, uc, nid))
			p0 := xaBeWasmGdPrefixRev(is, 0, alWrap((ni - 2)), nil)
			p1 := alCons(xaAirMkInst(
				[]any{[]any{vc, "b1"}},
				"l.ne",
				[]any{[]any{alSym("var"), vr}, []any{alSym("imm-i"), 0}},
				nil,
				tsrc,
				nil,
			), alCons(xaAirMkInst(
				[]any{[]any{vr, "i64"}},
				"call.rt",
				[]any{
					[]any{alSym("imm-sym"), "rt_wasm_match_adt2"},
					nth(0, m2),
					nth(1, m2),
					[]any{alSym("imm-i"), nth(2, m2)},
					[]any{alSym("imm-i"), nth(3, m2)},
					[]any{alSym("var"), vma},
					[]any{alSym("var"), vmf},
				},
				nil,
				tsrc,
				nil,
			), alCons(xaAirMkInst(
				[]any{[]any{vmf, "val"}},
				"h.const",
				[]any{[]any{alSym("imm-data"), nth(5, m2)}},
				nil,
				tsrc,
				nil,
			), alCons(xaAirMkInst(
				[]any{[]any{vma, "val"}},
				"h.const",
				[]any{[]any{alSym("imm-data"), nth(4, m2)}},
				nil,
				tsrc,
				nil,
			), p0))))
			vt1 := alPut(alPut(alPut(alPut(vt, vma, []any{vma, "val", nil}), vmf, []any{vmf, "val", nil}), vr, []any{vr, "i64", nil}), vc, []any{vc, "b1", nil})
			return xaBeWasmGdMatch2Blks(
				blks,
				alWrap((bi + 1)),
				nb,
				entry,
				bmap,
				uc,
				inCnt,
				vt1,
				alWrap((nid + 1)),
				alCons(xaAirMkBlk(
					xaAirBlkId(b),
					xaAirBlkName(b),
					xaAirBlkParams(b),
					xaAirListToVec(reverse(p1)),
					xaAirMkTerm(
						"br",
						[]any{
							[]any{alSym("var"), vc},
							[]any{alSym("blk-ref"), nth(6, m2), nil},
							[]any{alSym("blk-ref"), nth(7, m2), nil},
						},
						tsrc,
						nil,
					),
					xaAirBlkAttrs(b),
				), acc),
			)
		}
	}
}

// Scan `insts[i..n-1]` collecting `h.const (i k)` (`icm`), `l.load -5` (`hdrm`), `l.and 248` (`subm`),
// `l.eq 104` (`s104m`), `l.val.bits` (`vbitsm`), `l.sar 3` of `val.bits` (`usarm`), and `l.fix.word` (`fixm`).
// local
func xaBeWasmDmScanInsts(insts any, i any, n any, icm any, hdrm any, subm any, s104m any, vbitsm any, usarm any, fixm any) any {
	if (i >= n) {
		return []any{icm, hdrm, subm, s104m, vbitsm, usarm, fixm}
	} else {
		ins := xaAirVInstAt(insts, i)
		op := alStr(xaAirInstOp(ins))
		dn := xaBeWasmGdDst(ins)
		a := xaAirInstArgs(ins)
		icm1 := func() any {
			if (alTruthy(dn) &&
				alEqual(op, "h.const") &&
				(xaListLen(a) == 1) &&
				alEq(xaAirVOpTag(alHead(a)), alSym("imm-i")) &&
				numberp(xaAirVOpArg1(alHead(a)))) {
				return alPut(icm, dn, xaAirVOpArg1(alHead(a)))
			} else {
				return icm
			}
		}()
		hdrm1 := func() any {
			if (alTruthy(dn) &&
				alEqual(op, "l.load") &&
				(xaListLen(a) == 3) &&
				alEqual(xaAirVOpArg1(nth(0, a)), "i64") &&
				alEq(xaAirVOpTag(nth(1, a)), alSym("var")) &&
				alEq(xaAirVOpTag(nth(2, a)), alSym("imm-i")) &&
				alEqual(xaAirVOpArg1(nth(2, a)), -5)) {
				return alPut(hdrm, dn, xaAirVOpArg1(nth(1, a)))
			} else {
				return hdrm
			}
		}()
		subm1 := func() any {
			if (alTruthy(dn) &&
				alEqual(op, "l.and") &&
				(xaListLen(a) == 2) &&
				alEq(xaAirVOpTag(nth(0, a)), alSym("var")) &&
				alEq(xaAirVOpTag(nth(1, a)), alSym("imm-i")) &&
				alEqual(xaAirVOpArg1(nth(1, a)), 248)) {
				v := alGet(hdrm1, xaAirVOpArg1(nth(0, a)))
				if (v == nil) {
					return subm
				} else {
					return alPut(subm, dn, v)
				}
			} else {
				return subm
			}
		}()
		s104m1 := func() any {
			if (alTruthy(dn) &&
				alEqual(op, "l.eq") &&
				(xaListLen(a) == 2) &&
				alEq(xaAirVOpTag(nth(0, a)), alSym("var")) &&
				alEq(xaAirVOpTag(nth(1, a)), alSym("imm-i")) &&
				alEqual(xaAirVOpArg1(nth(1, a)), 104)) {
				v := alGet(subm1, xaAirVOpArg1(nth(0, a)))
				if (v == nil) {
					return s104m
				} else {
					return alPut(s104m, dn, v)
				}
			} else {
				return s104m
			}
		}()
		vbitsm1 := func() any {
			if (alTruthy(dn) &&
				alEqual(op, "l.val.bits") &&
				(xaListLen(a) == 1) &&
				alEq(xaAirVOpTag(alHead(a)), alSym("var"))) {
				return alPut(vbitsm, dn, xaAirVOpArg1(alHead(a)))
			} else {
				return vbitsm
			}
		}()
		usarm1 := func() any {
			if (alTruthy(dn) &&
				alEqual(op, "l.sar") &&
				(xaListLen(a) == 2) &&
				alEq(xaAirVOpTag(nth(0, a)), alSym("var")) &&
				alEq(xaAirVOpTag(nth(1, a)), alSym("imm-i")) &&
				alEqual(xaAirVOpArg1(nth(1, a)), 3)) {
				v := alGet(vbitsm1, xaAirVOpArg1(nth(0, a)))
				if (v == nil) {
					return usarm
				} else {
					return alPut(usarm, dn, v)
				}
			} else {
				return usarm
			}
		}()
		fixm1 := func() any {
			if (alTruthy(dn) &&
				alEqual(op, "l.fix.word") &&
				(xaListLen(a) == 1) &&
				alEq(xaAirVOpTag(alHead(a)), alSym("var"))) {
				return alPut(fixm, dn, xaAirVOpArg1(alHead(a)))
			} else {
				return fixm
			}
		}()
		return xaBeWasmDmScanInsts(
			insts,
			alWrap((i + 1)),
			n,
			icm1,
			hdrm1,
			subm1,
			s104m1,
			vbitsm1,
			usarm1,
			fixm1,
		)
	}
}

// Collect `(list icm hdrm subm s104m vbitsm usarm fixm)` across blocks `blks[bi..nb-1]`.
// local
func xaBeWasmDmScanBlks(blks any, bi any, nb any, icm any, hdrm any, subm any, s104m any, vbitsm any, usarm any, fixm any) any {
	if (bi >= nb) {
		return []any{icm, hdrm, subm, s104m, vbitsm, usarm, fixm}
	} else {
		is := xaAirBlkInsts(xaAirVBlkAt(blks, bi))
		r := xaBeWasmDmScanInsts(is, 0, xaAirVNinsts(is), icm, hdrm, subm, s104m, vbitsm, usarm, fixm)
		return xaBeWasmDmScanBlks(
			blks,
			alWrap((bi + 1)),
			nb,
			nth(0, r),
			nth(1, r),
			nth(2, r),
			nth(3, r),
			nth(4, r),
			nth(5, r),
			nth(6, r),
		)
	}
}

// Match `b_104` / `b_raw` blocks of a `vec-len` diamond for `v` -> `j` with exact 1-arg joins and no escaping defs.
// local
func xaBeWasmDmVeclenArmsP(b104 any, braw any, v any, hv any, j any, uc any) any {
	if ((b104 == nil) ||
		(braw == nil) ||
		pairp(xaAirBlkParams(b104)) ||
		pairp(xaAirBlkParams(braw)) ||
		alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(b104), "handler")) ||
		alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(braw), "handler")) ||
		(!(xaAirVNinsts(xaAirBlkInsts(b104)) == 3)) ||
		(!(xaAirVNinsts(xaAirBlkInsts(braw)) == 3))) {
		return nil
	} else {
		is1 := xaAirBlkInsts(b104)
		tm1 := xaAirBlkTerm(b104)
		is2 := xaAirBlkInsts(braw)
		tm2 := xaAirBlkTerm(braw)
		p0 := xaAirVInstAt(is1, 0)
		p1 := xaAirVInstAt(is1, 1)
		p2 := xaAirVInstAt(is1, 2)
		q0 := xaAirVInstAt(is2, 0)
		q1 := xaAirVInstAt(is2, 1)
		q2 := xaAirVInstAt(is2, 2)
		d0 := xaBeWasmGdDst(p0)
		d1 := xaBeWasmGdDst(p1)
		d2 := xaBeWasmGdDst(p2)
		e0 := xaBeWasmGdDst(q0)
		e1 := xaBeWasmGdDst(q1)
		e2 := xaBeWasmGdDst(q2)
		t1a := func() any { if ((!(tm1 == nil)) && alEqual(alStr(xaAirTermOp(tm1)), "jump")) { return xaAirTermArgs(tm1) }; return nil }()
		t2a := func() any { if ((!(tm2 == nil)) && alEqual(alStr(xaAirTermOp(tm2)), "jump")) { return xaAirTermArgs(tm2) }; return nil }()
		return alAnd(
			d0,
			func() any {
				return alAnd(
					d1,
					func() any {
						return alAnd(
							d2,
							func() any {
								return alAnd(
									e0,
									func() any {
										return alAnd(
											e1,
											func() any {
												return alAnd(
													e2,
													func() any {
														return (alEqual(alGet(uc, d0), 1) &&
															alEqual(alGet(uc, d1), 1) &&
															alEqual(alGet(uc, d2), 1) &&
															alEqual(alGet(uc, e0), 1) &&
															alEqual(alGet(uc, e1), 1) &&
															alEqual(alGet(uc, e2), 1) &&
															alEqual(alStr(xaAirInstOp(p0)), "l.load") &&
															(xaListLen(xaAirInstArgs(p0)) == 3) &&
															alEqual(xaAirVOpArg1(nth(0, xaAirInstArgs(p0))), "i64") &&
															alEq(xaAirVOpTag(nth(1, xaAirInstArgs(p0))), alSym("var")) &&
															alEqual(xaAirVOpArg1(nth(1, xaAirInstArgs(p0))), v) &&
															alEq(xaAirVOpTag(nth(2, xaAirInstArgs(p0))), alSym("imm-i")) &&
															alEqual(xaAirVOpArg1(nth(2, xaAirInstArgs(p0))), 3) &&
															alEqual(alStr(xaAirInstOp(p1)), "l.shl") &&
															(xaListLen(xaAirInstArgs(p1)) == 2) &&
															alEq(xaAirVOpTag(nth(0, xaAirInstArgs(p1))), alSym("var")) &&
															alEqual(xaAirVOpArg1(nth(0, xaAirInstArgs(p1))), d0) &&
															alEq(xaAirVOpTag(nth(1, xaAirInstArgs(p1))), alSym("imm-i")) &&
															alEqual(xaAirVOpArg1(nth(1, xaAirInstArgs(p1))), 3) &&
															alEqual(alStr(xaAirInstOp(p2)), "l.fix.word") &&
															(xaListLen(xaAirInstArgs(p2)) == 1) &&
															alEq(xaAirVOpTag(alHead(xaAirInstArgs(p2))), alSym("var")) &&
															alEqual(xaAirVOpArg1(alHead(xaAirInstArgs(p2))), d1) &&
															(xaListLen(t1a) == 1) &&
															alEq(alHead(alHead(t1a)), alSym("blk-ref")) &&
															alEqual(nth(1, alHead(t1a)), j) &&
															(xaListLen(nth(2, alHead(t1a))) == 1) &&
															alEq(xaAirVOpTag(alHead(nth(2, alHead(t1a)))), alSym("var")) &&
															alEqual(xaAirVOpArg1(alHead(nth(2, alHead(t1a)))), d2) &&
															alEqual(alStr(xaAirInstOp(q0)), "l.shr") &&
															(xaListLen(xaAirInstArgs(q0)) == 2) &&
															alEq(xaAirVOpTag(nth(0, xaAirInstArgs(q0))), alSym("var")) &&
															alEqual(xaAirVOpArg1(nth(0, xaAirInstArgs(q0))), hv) &&
															alEq(xaAirVOpTag(nth(1, xaAirInstArgs(q0))), alSym("imm-i")) &&
															alEqual(xaAirVOpArg1(nth(1, xaAirInstArgs(q0))), 8) &&
															alEqual(alStr(xaAirInstOp(q1)), "l.sub") &&
															(xaListLen(xaAirInstArgs(q1)) == 2) &&
															alEq(xaAirVOpTag(nth(0, xaAirInstArgs(q1))), alSym("var")) &&
															alEqual(xaAirVOpArg1(nth(0, xaAirInstArgs(q1))), e0) &&
															alEq(xaAirVOpTag(nth(1, xaAirInstArgs(q1))), alSym("imm-i")) &&
															alEqual(xaAirVOpArg1(nth(1, xaAirInstArgs(q1))), 8) &&
															alEqual(alStr(xaAirInstOp(q2)), "l.fix.word") &&
															(xaListLen(xaAirInstArgs(q2)) == 1) &&
															alEq(xaAirVOpTag(alHead(xaAirInstArgs(q2))), alSym("var")) &&
															alEqual(xaAirVOpArg1(alHead(xaAirInstArgs(q2))), e1) &&
															(xaListLen(t2a) == 1) &&
															alEq(alHead(alHead(t2a)), alSym("blk-ref")) &&
															alEqual(nth(1, alHead(t2a)), j) &&
															(xaListLen(nth(2, alHead(t2a))) == 1) &&
															alEq(xaAirVOpTag(alHead(nth(2, alHead(t2a)))), alSym("var")) &&
															alEqual(xaAirVOpArg1(alHead(nth(2, alHead(t2a)))), e2))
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
}

// Return byte width (`1`/`2`/`4`/`8`) for the 4 FBIP strbuf scalar push runtime helpers, else 0.
// local
func xaBeWasmDmSbpushWidth(rnm any) any {
	if alEqual(rnm, "rt_fbip_strbuf_push_byte") {
		return 1
	} else if alEqual(rnm, "rt_fbip_strbuf_push_u16") {
		return 2
	} else if alEqual(rnm, "rt_fbip_strbuf_push_u32") {
		return 4
	} else if alEqual(rnm, "rt_fbip_strbuf_push_u64") {
		return 8
	} else {
		return 0
	}
}

// Verify `sis[0..r-end-1]` computes `raw-op == sar(val.bits(xv), 3)` with zero extra instructions or escaping defs.
// local
func xaBeWasmDmSbpushRawP(sis any, rEnd any, rawOp any, xv any, xc any, uc any, vbitsm any, usarm any, fixm any) any {
	if (rEnd == 0) {
		return ((alEq(xaAirVOpTag(rawOp), alSym("imm-i")) && (!(xc == nil)) && alEqual(xaAirVOpArg1(rawOp), xc)) ||
			(alEq(xaAirVOpTag(rawOp), alSym("var")) && alEqual(alGet(usarm, xaAirVOpArg1(rawOp)), xv)))
	} else if (rEnd == 1) {
		i0 := xaAirVInstAt(sis, 0)
		rv := xaBeWasmGdDst(i0)
		a0 := xaAirInstArgs(i0)
		return alAnd(
			rv,
			func() any {
				return alAnd(
					alEqual(alGet(uc, rv), 1),
					func() any {
						return alAnd(
							alEq(xaAirVOpTag(rawOp), alSym("var")),
							func() any {
								return alAnd(
									alEqual(xaAirVOpArg1(rawOp), rv),
									func() any {
										return alAnd(
											alEqual(alStr(xaAirInstOp(i0)), "l.sar"),
											func() any {
												return alAnd(
													(xaListLen(a0) == 2),
													func() any {
														return alAnd(
															alEq(xaAirVOpTag(nth(0, a0)), alSym("var")),
															func() any {
																return alAnd(
																	func() any {
																		xw := xaAirVOpArg1(nth(0, a0))
																		return (alEqual(alGet(vbitsm, xw), xv) || alEqual(alGet(fixm, xv), xw))
																	}(),
																	func() any {
																		return (alEq(xaAirVOpTag(nth(1, a0)), alSym("imm-i")) && alEqual(xaAirVOpArg1(nth(1, a0)), 3))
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
	} else if (rEnd == 2) {
		i0 := xaAirVInstAt(sis, 0)
		i1 := xaAirVInstAt(sis, 1)
		xw := xaBeWasmGdDst(i0)
		rv := xaBeWasmGdDst(i1)
		a0 := xaAirInstArgs(i0)
		a1 := xaAirInstArgs(i1)
		return alAnd(
			xw,
			func() any {
				return alAnd(
					rv,
					func() any {
						return (alEqual(alGet(uc, xw), 1) &&
							alEqual(alGet(uc, rv), 1) &&
							alEq(xaAirVOpTag(rawOp), alSym("var")) &&
							alEqual(xaAirVOpArg1(rawOp), rv) &&
							alEqual(alStr(xaAirInstOp(i0)), "l.val.bits") &&
							(xaListLen(a0) == 1) &&
							alEq(xaAirVOpTag(alHead(a0)), alSym("var")) &&
							alEqual(xaAirVOpArg1(alHead(a0)), xv) &&
							alEqual(alStr(xaAirInstOp(i1)), "l.sar") &&
							(xaListLen(a1) == 2) &&
							alEq(xaAirVOpTag(nth(0, a1)), alSym("var")) &&
							alEqual(xaAirVOpArg1(nth(0, a1)), xw) &&
							alEq(xaAirVOpTag(nth(1, a1)), alSym("imm-i")) &&
							alEqual(xaAirVOpArg1(nth(1, a1)), 3))
					},
				)
			},
		)
	} else {
		return nil
	}
}

// Verify every instruction, store width/address/payload, length bump, and join edge of fast strbuf store block `bst`.
// local
func xaBeWasmDmSbpushStoreP(bst any, sb any, xv any, nr any, endr any, k any, j any, ex any, uc any, icm any, vbitsm any, usarm any, fixm any) any {
	if ((bst == nil) ||
		pairp(xaAirBlkParams(bst)) ||
		alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(bst), "handler"))) {
		return nil
	} else {
		sis := xaAirBlkInsts(bst)
		sni := xaAirVNinsts(sis)
		stm := xaAirBlkTerm(bst)
		sta := func() any { if ((!(stm == nil)) && alEqual(alStr(xaAirTermOp(stm)), "jump")) { return xaAirTermArgs(stm) }; return nil }()
		ja := func() any {
			if ((xaListLen(sta) == 1) &&
				alEq(alHead(alHead(sta)), alSym("blk-ref")) &&
				alEqual(nth(1, alHead(sta)), j)) {
				return nth(2, alHead(sta))
			} else {
				return nil
			}
		}()
		jaOk := alAnd(
			pairp(ja),
			func() any {
				return alAnd(
					alEq(xaAirVOpTag(alHead(ja)), alSym("var")),
					func() any {
						return alAnd(
							alEqual(xaAirVOpArg1(alHead(ja)), sb),
							func() any {
								return func() any {
									if (ex == nil) {
										return (alTail(ja) == nil)
									} else {
										return ((xaListLen(ja) == 2) &&
											alEq(xaAirVOpTag(nth(1, ja)), alSym("imm-i")) &&
											alEqual(xaAirVOpArg1(nth(1, ja)), 1))
									}
								}()
							},
						)
					},
				)
			},
		)
		stLen := func() any { if (alTruthy(jaOk) && (sni >= 2)) { return xaAirVInstAt(sis, alWrap((sni - 1))) }; return nil }()
		la := func() any { if (stLen == nil) { return nil }; return xaAirInstArgs(stLen) }()
		n1 := func() any {
			if ((!(stLen == nil)) &&
				(xaAirInstDsts(stLen) == nil) &&
				alEqual(alStr(xaAirInstOp(stLen)), "l.store") &&
				(xaListLen(la) == 4) &&
				alEqual(xaAirVOpArg1(nth(0, la)), "i64") &&
				alEq(xaAirVOpTag(nth(1, la)), alSym("var")) &&
				alEqual(xaAirVOpArg1(nth(1, la)), sb) &&
				alEq(xaAirVOpTag(nth(2, la)), alSym("imm-i")) &&
				alEqual(xaAirVOpArg1(nth(2, la)), 3) &&
				alEq(xaAirVOpTag(nth(3, la)), alSym("var"))) {
				return xaAirVOpArg1(nth(3, la))
			} else {
				return nil
			}
		}()
		si := func() any {
			if (n1 == nil) {
				return -1
			} else if ((!(endr == nil)) &&
				alEqual(n1, endr) &&
				alEqual(alGet(uc, nr), 2) &&
				alEqual(alGet(uc, endr), 2)) {
				return alWrap((sni - 2))
			} else if ((sni >= 3) && alEqual(alGet(uc, nr), 3) && ((endr == nil) || alEqual(alGet(uc, endr), 1))) {
				ai := xaAirVInstAt(sis, alWrap((sni - 2)))
				aa := xaAirInstArgs(ai)
				if (alEqual(xaBeWasmGdDst(ai), n1) &&
					alEqual(alGet(uc, n1), 1) &&
					alEqual(alStr(xaAirInstOp(ai)), "l.add") &&
					(xaListLen(aa) == 2) &&
					alEq(xaAirVOpTag(nth(0, aa)), alSym("var")) &&
					alEqual(xaAirVOpArg1(nth(0, aa)), nr) &&
					alEq(xaAirVOpTag(nth(1, aa)), alSym("imm-i")) &&
					alEqual(xaAirVOpArg1(nth(1, aa)), k)) {
					return alWrap((sni - 3))
				} else {
					return -1
				}
			} else {
				return -1
			}
		}()
		sty := func() any {
			if (k == 1) {
				return "i8"
			} else if (k == 2) {
				return "i16"
			} else if (k == 4) {
				return "i32"
			} else {
				return "i64"
			}
		}()
		stV := func() any { if (si >= 0) { return xaAirVInstAt(sis, si) }; return nil }()
		va := func() any { if (stV == nil) { return nil }; return xaAirInstArgs(stV) }()
		if ((!(stV == nil)) &&
			(xaAirInstDsts(stV) == nil) &&
			alEqual(alStr(xaAirInstOp(stV)), "l.storex") &&
			(xaListLen(va) == 6) &&
			alEqual(xaAirVOpArg1(nth(0, va)), sty) &&
			alEq(xaAirVOpTag(nth(1, va)), alSym("var")) &&
			alEqual(xaAirVOpArg1(nth(1, va)), sb) &&
			alEq(xaAirVOpTag(nth(2, va)), alSym("var")) &&
			alEqual(xaAirVOpArg1(nth(2, va)), nr) &&
			alEq(xaAirVOpTag(nth(3, va)), alSym("imm-i")) &&
			alEqual(xaAirVOpArg1(nth(3, va)), 1) &&
			alEq(xaAirVOpTag(nth(4, va)), alSym("imm-i")) &&
			alEqual(xaAirVOpArg1(nth(4, va)), 19)) {
			vop := nth(5, va)
			xc := alGet(icm, xv)
			if (k == 8) {
				return xaBeWasmDmSbpushRawP(sis, si, vop, xv, xc, uc, vbitsm, usarm, fixm)
			} else if ((si == 0) && alEq(xaAirVOpTag(vop), alSym("imm-i")) && (!(xc == nil))) {
				mask := func() any {
					if (k == 1) {
						return 255
					} else if (k == 2) {
						return 65535
					} else {
						return 4294967295
					}
				}()
				return alEqual((xaAirVOpArg1(vop) & mask), (xc & mask))
			} else if (si >= 1) {
				ti := xaAirVInstAt(sis, alWrap((si - 1)))
				tr := xaBeWasmGdDst(ti)
				ta := xaAirInstArgs(ti)
				return alAnd(
					tr,
					func() any {
						return alAnd(
							alEqual(alGet(uc, tr), 1),
							func() any {
								return alAnd(
									alEq(xaAirVOpTag(vop), alSym("var")),
									func() any {
										return alAnd(
											alEqual(xaAirVOpArg1(vop), tr),
											func() any {
												return alAnd(
													alEqual(alStr(xaAirInstOp(ti)), "l.trunc"),
													func() any {
														return alAnd(
															(xaListLen(ta) == 2),
															func() any {
																return alAnd(
																	alEqual(xaAirVOpArg1(nth(0, ta)), sty),
																	func() any {
																		return xaBeWasmDmSbpushRawP(sis, alWrap((si - 1)), nth(1, ta), xv, xc, uc, vbitsm, usarm, fixm)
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
			} else {
				return nil
			}
		} else {
			return nil
		}
	}
}

// Verify ownership probe block `bw` (`[val.bits sb;] sub 5; rt_w1d_vec_writable; ne 0; br bcap bc`); return `bcap-nm` or nil.
// local
func xaBeWasmDmSbpushOwn(bw any, bcNm any, sb any, uc any, vbitsm any) any {
	wni := func() any {
		if ((bw == nil) ||
			pairp(xaAirBlkParams(bw)) ||
			alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(bw), "handler"))) {
			return -1
		} else {
			return xaAirVNinsts(xaAirBlkInsts(bw))
		}
	}()
	if ((!(wni == 3)) && (!(wni == 4))) {
		return nil
	} else {
		wis := xaAirBlkInsts(bw)
		o := alWrap((wni - 3))
		w0 := xaAirVInstAt(wis, 0)
		wsub := xaAirVInstAt(wis, o)
		wcall := xaAirVInstAt(wis, alWrap((o + 1)))
		wne := xaAirVInstAt(wis, alWrap((o + 2)))
		dsub := xaBeWasmGdDst(wsub)
		dcall := xaBeWasmGdDst(wcall)
		dne := xaBeWasmGdDst(wne)
		asub := xaAirInstArgs(wsub)
		acall := xaAirInstArgs(wcall)
		ane := xaAirInstArgs(wne)
		wtm := xaAirBlkTerm(bw)
		wta := func() any { if ((!(wtm == nil)) && alEqual(alStr(xaAirTermOp(wtm)), "br")) { return xaAirTermArgs(wtm) }; return nil }()
		vwOk := func() any {
			if (wni == 4) {
				d0 := xaBeWasmGdDst(w0)
				a0 := xaAirInstArgs(w0)
				return alAnd(
					d0,
					func() any {
						return (alEqual(alGet(uc, d0), 1) &&
							alEqual(alStr(xaAirInstOp(w0)), "l.val.bits") &&
							(xaListLen(a0) == 1) &&
							alEq(xaAirVOpTag(alHead(a0)), alSym("var")) &&
							alEqual(xaAirVOpArg1(alHead(a0)), sb) &&
							alEq(xaAirVOpTag(nth(0, asub)), alSym("var")) &&
							alEqual(xaAirVOpArg1(nth(0, asub)), d0))
					},
				)
			} else {
				return (alEq(xaAirVOpTag(nth(0, asub)), alSym("var")) &&
					alEqual(alGet(vbitsm, xaAirVOpArg1(nth(0, asub))), sb))
			}
		}()
		if (alTruthy(vwOk) &&
			alTruthy(dsub) &&
			alTruthy(dcall) &&
			alTruthy(dne) &&
			alEqual(alGet(uc, dsub), 1) &&
			alEqual(alGet(uc, dcall), 1) &&
			alEqual(alGet(uc, dne), 1) &&
			alEqual(alStr(xaAirInstOp(wsub)), "l.sub") &&
			(xaListLen(asub) == 2) &&
			alEq(xaAirVOpTag(nth(1, asub)), alSym("imm-i")) &&
			alEqual(xaAirVOpArg1(nth(1, asub)), 5) &&
			alEqual(alStr(xaAirInstOp(wcall)), "call.rt") &&
			(xaListLen(acall) == 2) &&
			alEq(xaAirVOpTag(nth(0, acall)), alSym("imm-sym")) &&
			alEqual(alStr(xaAirVOpArg1(nth(0, acall))), "rt_w1d_vec_writable") &&
			alEq(xaAirVOpTag(nth(1, acall)), alSym("var")) &&
			alEqual(xaAirVOpArg1(nth(1, acall)), dsub) &&
			alEqual(alStr(xaAirInstOp(wne)), "l.ne") &&
			(xaListLen(ane) == 2) &&
			alEq(xaAirVOpTag(nth(0, ane)), alSym("var")) &&
			alEqual(xaAirVOpArg1(nth(0, ane)), dcall) &&
			alEq(xaAirVOpTag(nth(1, ane)), alSym("imm-i")) &&
			alEqual(xaAirVOpArg1(nth(1, ane)), 0) &&
			(xaListLen(wta) == 3) &&
			alEq(xaAirVOpTag(nth(0, wta)), alSym("var")) &&
			alEqual(xaAirVOpArg1(nth(0, wta)), dne) &&
			(nth(2, nth(1, wta)) == nil) &&
			alEqual(nth(1, nth(2, wta)), bcNm) &&
			(nth(2, nth(2, wta)) == nil)) {
			return nth(1, nth(1, wta))
		} else {
			return nil
		}
	}
}

// Verify full `bw -> bcap -> bst -> jump j (sb [1])` body of a `strbuf-push-{byte,u16,u32,u64}` diamond; return `bcap-nm` or nil.
// local
func xaBeWasmDmSbpushBody(bwNm any, bcNm any, k any, sb any, xv any, j any, ex any, bmap any, uc any, icm any, vbitsm any, usarm any, fixm any) any {
	jb := alGet(bmap, j)
	jps := func() any { if (jb == nil) { return nil }; return xaAirBlkParams(jb) }()
	jpOk := alAnd(
		(!(jb == nil)),
		func() any {
			return func() any {
				if (ex == nil) {
					return (xaListLen(jps) == 1)
				} else {
					return alAnd(
						(xaListLen(jps) == 2),
						func() any {
							return alAnd(
								alEqual(nth(1, nth(1, jps)), "i64"),
								func() any {
									return stringEqAt(alHead(nth(1, jps)), 0, "pwf_")
								},
							)
						},
					)
				}
			}()
		},
	)
	bcapNm := func() any { if alTruthy(jpOk) { return xaBeWasmDmSbpushOwn(alGet(bmap, bwNm), bcNm, sb, uc, vbitsm) }; return nil }()
	bc := func() any { if (bcapNm == nil) { return nil }; return alGet(bmap, bcapNm) }()
	cni := func() any {
		if ((bc == nil) ||
			pairp(xaAirBlkParams(bc)) ||
			alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(bc), "handler"))) {
			return -1
		} else {
			return xaAirVNinsts(xaAirBlkInsts(bc))
		}
	}()
	wantCni := func() any { if (k == 1) { return 3 }; return 4 }()
	if (!(cni == wantCni)) {
		return nil
	} else {
		cis := xaAirBlkInsts(bc)
		c0 := xaAirVInstAt(cis, 0)
		c1 := xaAirVInstAt(cis, 1)
		nr := xaBeWasmGdDst(c0)
		cap_2 := xaBeWasmGdDst(c1)
		a0 := xaAirInstArgs(c0)
		a1 := xaAirInstArgs(c1)
		ctm := xaAirBlkTerm(bc)
		cta := func() any { if ((!(ctm == nil)) && alEqual(alStr(xaAirTermOp(ctm)), "br")) { return xaAirTermArgs(ctm) }; return nil }()
		hdrOk := alAnd(
			nr,
			func() any {
				return alAnd(
					cap_2,
					func() any {
						return (alEqual(alGet(uc, cap_2), 1) &&
							alEqual(alStr(xaAirInstOp(c0)), "l.load") &&
							(xaListLen(a0) == 3) &&
							alEqual(xaAirVOpArg1(nth(0, a0)), "i64") &&
							alEq(xaAirVOpTag(nth(1, a0)), alSym("var")) &&
							alEqual(xaAirVOpArg1(nth(1, a0)), sb) &&
							alEq(xaAirVOpTag(nth(2, a0)), alSym("imm-i")) &&
							alEqual(xaAirVOpArg1(nth(2, a0)), 3) &&
							alEqual(alStr(xaAirInstOp(c1)), "l.load") &&
							(xaListLen(a1) == 3) &&
							alEqual(xaAirVOpArg1(nth(0, a1)), "i64") &&
							alEq(xaAirVOpTag(nth(1, a1)), alSym("var")) &&
							alEqual(xaAirVOpArg1(nth(1, a1)), sb) &&
							alEq(xaAirVOpTag(nth(2, a1)), alSym("imm-i")) &&
							alEqual(xaAirVOpArg1(nth(2, a1)), 11) &&
							(xaListLen(cta) == 3) &&
							alEq(xaAirVOpTag(nth(0, cta)), alSym("var")) &&
							(nth(2, nth(1, cta)) == nil) &&
							alEqual(nth(1, nth(2, cta)), bcNm) &&
							(nth(2, nth(2, cta)) == nil))
					},
				)
			},
		)
		capRes := func() any {
			if (!alTruthy(hdrOk)) {
				return nil
			} else if (k == 1) {
				c2 := xaAirVInstAt(cis, 2)
				cc := xaBeWasmGdDst(c2)
				a2 := xaAirInstArgs(c2)
				if (alTruthy(cc) &&
					alEqual(alGet(uc, cc), 1) &&
					alEqual(xaAirVOpArg1(nth(0, cta)), cc) &&
					alEqual(alStr(xaAirInstOp(c2)), "l.ult") &&
					(xaListLen(a2) == 2) &&
					alEq(xaAirVOpTag(nth(0, a2)), alSym("var")) &&
					alEqual(xaAirVOpArg1(nth(0, a2)), nr) &&
					alEq(xaAirVOpTag(nth(1, a2)), alSym("var")) &&
					alEqual(xaAirVOpArg1(nth(1, a2)), cap_2)) {
					return alCons(true, nil)
				} else {
					return nil
				}
			} else {
				c2 := xaAirVInstAt(cis, 2)
				c3 := xaAirVInstAt(cis, 3)
				endr := xaBeWasmGdDst(c2)
				cc := xaBeWasmGdDst(c3)
				a2 := xaAirInstArgs(c2)
				a3 := xaAirInstArgs(c3)
				if (alTruthy(endr) &&
					alTruthy(cc) &&
					alEqual(alGet(uc, cc), 1) &&
					alEqual(xaAirVOpArg1(nth(0, cta)), cc) &&
					alEqual(alStr(xaAirInstOp(c2)), "l.add") &&
					(xaListLen(a2) == 2) &&
					alEq(xaAirVOpTag(nth(0, a2)), alSym("var")) &&
					alEqual(xaAirVOpArg1(nth(0, a2)), nr) &&
					alEq(xaAirVOpTag(nth(1, a2)), alSym("imm-i")) &&
					alEqual(xaAirVOpArg1(nth(1, a2)), k) &&
					alEqual(alStr(xaAirInstOp(c3)), "l.ule") &&
					(xaListLen(a3) == 2) &&
					alEq(xaAirVOpTag(nth(0, a3)), alSym("var")) &&
					alEqual(xaAirVOpArg1(nth(0, a3)), endr) &&
					alEq(xaAirVOpTag(nth(1, a3)), alSym("var")) &&
					alEqual(xaAirVOpArg1(nth(1, a3)), cap_2)) {
					return alCons(true, endr)
				} else {
					return nil
				}
			}
		}()
		if ((!(capRes == nil)) &&
			alTruthy(xaBeWasmDmSbpushStoreP(
				alGet(bmap, nth(1, nth(1, cta))),
				sb,
				xv,
				nr,
				alTail(capRes),
				k,
				j,
				ex,
				uc,
				icm,
				vbitsm,
				usarm,
				fixm,
			))) {
			return bcapNm
		} else {
			return nil
		}
	}
}

// True when `i0`/`i1` are `sv = l.tc.load sandbox; cv = l.ne sv 2` with `cv == cn` and single uses.
// local
func xaBeWasmDmSandboxPairP(i0 any, i1 any, cn any, uc any) any {
	sv := xaBeWasmGdDst(i0)
	cv := xaBeWasmGdDst(i1)
	a0 := xaAirInstArgs(i0)
	a1 := xaAirInstArgs(i1)
	return alAnd(
		sv,
		func() any {
			return alAnd(
				cv,
				func() any {
					return (alEqual(cv, cn) &&
						alEqual(alGet(uc, sv), 1) &&
						alEqual(alGet(uc, cv), 1) &&
						alEqual(alStr(xaAirInstOp(i0)), "l.tc.load") &&
						(xaListLen(a0) == 2) &&
						alEqual(xaAirVOpArg1(nth(0, a0)), "i64") &&
						alEq(xaAirVOpTag(nth(1, a0)), alSym("imm-sym")) &&
						alEqual(alStr(xaAirVOpArg1(nth(1, a0))), "sandbox") &&
						alEqual(alStr(xaAirInstOp(i1)), "l.ne") &&
						(xaListLen(a1) == 2) &&
						alEq(xaAirVOpTag(nth(0, a1)), alSym("var")) &&
						alEqual(xaAirVOpArg1(nth(0, a1)), sv) &&
						alEq(xaAirVOpTag(nth(1, a1)), alSym("imm-i")) &&
						alEqual(xaAirVOpArg1(nth(1, a1)), 2))
				},
			)
		},
	)
}

// Match direct `(l.tc.load sandbox; l.ne 2; br bw bc)` or `pwf` `(l.eq pwf_* 0; br pwfb bcap)` strbuf-push diamond.
// local
func xaBeWasmDmMatchSbpush(insts any, ni any, cn any, t1 any, f1 any, bmap any, uc any, icm any, vbitsm any, usarm any, fixm any) any {
	rtj := xaBeWasmDmRtJump(alGet(bmap, f1), uc)
	k1 := func() any { if (rtj == nil) { return 0 }; return xaBeWasmDmSbpushWidth(nth(0, rtj)) }()
	if ((ni >= 2) &&
		(k1 > 0) &&
		(xaListLen(nth(1, rtj)) == 2) &&
		alEq(xaAirVOpTag(nth(0, nth(1, rtj))), alSym("var")) &&
		alEq(xaAirVOpTag(nth(1, nth(1, rtj))), alSym("var")) &&
		alTruthy(xaBeWasmDmSandboxPairP(
			xaAirVInstAt(insts, alWrap((ni - 2))),
			xaAirVInstAt(insts, alWrap((ni - 1))),
			cn,
			uc,
		)) &&
		(!(xaBeWasmDmSbpushBody(
			t1,
			f1,
			k1,
			xaAirVOpArg1(nth(0, nth(1, rtj))),
			xaAirVOpArg1(nth(1, nth(1, rtj))),
			nth(2, rtj),
			nth(3, rtj),
			bmap,
			uc,
			icm,
			vbitsm,
			usarm,
			fixm,
		) == nil))) {
		return alCons(2, rtj)
	} else if ((ni >= 1) &&
		alTruthy(func() any {
			i0 := xaAirVInstAt(insts, alWrap((ni - 1)))
			pv := xaBeWasmGdDst(i0)
			a0 := xaAirInstArgs(i0)
			pwfb := alGet(bmap, t1)
			return alAnd(
				pv,
				func() any {
					return alAnd(
						alEqual(pv, cn),
						func() any {
							return alAnd(
								alEqual(alGet(uc, pv), 1),
								func() any {
									return alAnd(
										alEqual(alStr(xaAirInstOp(i0)), "l.eq"),
										func() any {
											return alAnd(
												(xaListLen(a0) == 2),
												func() any {
													return alAnd(
														alEq(xaAirVOpTag(nth(0, a0)), alSym("var")),
														func() any {
															return alAnd(
																stringEqAt(xaAirVOpArg1(nth(0, a0)), 0, "pwf_"),
																func() any {
																	return (alEq(xaAirVOpTag(nth(1, a0)), alSym("imm-i")) &&
																		alEqual(xaAirVOpArg1(nth(1, a0)), 0) &&
																		(!(pwfb == nil)) &&
																		(xaAirBlkParams(pwfb) == nil) &&
																		(!(alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(pwfb), "handler")))) &&
																		(xaAirVNinsts(xaAirBlkInsts(pwfb)) == 2) &&
																		(!(xaAirBlkTerm(pwfb) == nil)) &&
																		alEqual(alStr(xaAirTermOp(xaAirBlkTerm(pwfb))), "br"))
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
		pwfb := alGet(bmap, t1)
		pta := xaAirTermArgs(xaAirBlkTerm(pwfb))
		p0 := xaAirVInstAt(xaAirBlkInsts(pwfb), 0)
		p1 := xaAirVInstAt(xaAirBlkInsts(pwfb), 1)
		pcn := func() any {
			if ((xaListLen(pta) == 3) &&
				alEq(xaAirVOpTag(nth(0, pta)), alSym("var")) &&
				(nth(2, nth(1, pta)) == nil) &&
				(nth(2, nth(2, pta)) == nil)) {
				return xaAirVOpArg1(nth(0, pta))
			} else {
				return nil
			}
		}()
		rtj2 := func() any { if (pcn == nil) { return nil }; return xaBeWasmDmRtJump(alGet(bmap, nth(1, nth(2, pta))), uc) }()
		k2 := func() any { if (rtj2 == nil) { return 0 }; return xaBeWasmDmSbpushWidth(nth(0, rtj2)) }()
		if ((k2 > 0) &&
			(xaListLen(nth(1, rtj2)) == 2) &&
			alEq(xaAirVOpTag(nth(0, nth(1, rtj2))), alSym("var")) &&
			alEq(xaAirVOpTag(nth(1, nth(1, rtj2))), alSym("var")) &&
			alTruthy(xaBeWasmDmSandboxPairP(p0, p1, pcn, uc)) &&
			alEqual(xaBeWasmDmSbpushBody(
				nth(1, nth(1, pta)),
				nth(1, nth(2, pta)),
				k2,
				xaAirVOpArg1(nth(0, nth(1, rtj2))),
				xaAirVOpArg1(nth(1, nth(1, rtj2))),
				nth(2, rtj2),
				nth(3, rtj2),
				bmap,
				uc,
				icm,
				vbitsm,
				usarm,
				fixm,
			), f1)) {
			return alCons(1, rtj2)
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Verify bounds-check block `bt` (`lr = l.load i64 v 3; bc = (k < lr); br bc load_blk trap_bounds`) for exact index `k >= 0`.
// local
func xaBeWasmDmBoundsBlkP(bt any, v any, k any, j any, bmap any, uc any) any {
	if ((bt == nil) ||
		pairp(xaAirBlkParams(bt)) ||
		alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(bt), "handler")) ||
		(!(xaAirVNinsts(xaAirBlkInsts(bt)) == 2))) {
		return nil
	} else {
		bis := xaAirBlkInsts(bt)
		b0 := xaAirVInstAt(bis, 0)
		b1 := xaAirVInstAt(bis, 1)
		lr := xaBeWasmGdDst(b0)
		bc := xaBeWasmGdDst(b1)
		a0 := xaAirInstArgs(b0)
		a1 := xaAirInstArgs(b1)
		op1 := alStr(xaAirInstOp(b1))
		cmpOk := ((xaListLen(a1) == 2) &&
			(((alEqual(op1, "l.ult") || alEqual(op1, "l.lt")) &&
					alEq(xaAirVOpTag(nth(0, a1)), alSym("imm-i")) &&
					alEqual(xaAirVOpArg1(nth(0, a1)), k) &&
					alEq(xaAirVOpTag(nth(1, a1)), alSym("var")) &&
					alEqual(xaAirVOpArg1(nth(1, a1)), lr)) ||
				((alEqual(op1, "l.ugt") || alEqual(op1, "l.gt")) &&
					alEq(xaAirVOpTag(nth(0, a1)), alSym("var")) &&
					alEqual(xaAirVOpArg1(nth(0, a1)), lr) &&
					alEq(xaAirVOpTag(nth(1, a1)), alSym("imm-i")) &&
					alEqual(xaAirVOpArg1(nth(1, a1)), k))))
		btm := xaAirBlkTerm(bt)
		bta := func() any { if ((!(btm == nil)) && alEqual(alStr(xaAirTermOp(btm)), "br")) { return xaAirTermArgs(btm) }; return nil }()
		lj1 := func() any { if ((xaListLen(bta) == 3) && (nth(2, nth(1, bta)) == nil) && (nth(2, nth(2, bta)) == nil)) { return xaBeWasmDmLoadJump(alGet(bmap, nth(1, nth(1, bta))), uc) }; return nil }()
		eb := func() any { if (lj1 == nil) { return nil }; return alGet(bmap, nth(1, nth(2, bta))) }()
		return alAnd(
			lr,
			func() any {
				return alAnd(
					bc,
					func() any {
						return alAnd(
							cmpOk,
							func() any {
								return (alEqual(alGet(uc, lr), 1) &&
									alEqual(alGet(uc, bc), 1) &&
									alEqual(alStr(xaAirInstOp(b0)), "l.load") &&
									(xaListLen(a0) == 3) &&
									alEqual(xaAirVOpArg1(nth(0, a0)), "i64") &&
									alEq(xaAirVOpTag(nth(1, a0)), alSym("var")) &&
									alEqual(xaAirVOpArg1(nth(1, a0)), v) &&
									alEq(xaAirVOpTag(nth(2, a0)), alSym("imm-i")) &&
									alEqual(xaAirVOpArg1(nth(2, a0)), 3) &&
									alEq(xaAirVOpTag(nth(0, bta)), alSym("var")) &&
									alEqual(xaAirVOpArg1(nth(0, bta)), bc) &&
									(!(lj1 == nil)) &&
									alEqual(nth(0, lj1), v) &&
									alEqual(nth(1, lj1), alWrap((11 + alWrap((8 * k))))) &&
									alEqual(nth(2, lj1), j) &&
									(!(eb == nil)) &&
									(xaAirBlkParams(eb) == nil) &&
									(!(alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(eb), "handler")))) &&
									(xaAirVNinsts(xaAirBlkInsts(eb)) == 0) &&
									(!(xaAirBlkTerm(eb) == nil)) &&
									alEqual(alStr(xaAirTermOp(xaAirBlkTerm(eb))), "trap") &&
									(xaListLen(xaAirTermArgs(xaAirBlkTerm(eb))) == 1) &&
									alEqual(alStr(xaAirVOpArg1(alHead(xaAirTermArgs(xaAirBlkTerm(eb))))), "bounds"))
							},
						)
					},
				)
			},
		)
	}
}

// Verify `b120 -> b152 -> {braw-nm, bc-nm}` raw-struct subtag dispatch on `sv`; return `braw-nm` or nil.
// local
func xaBeWasmDmRawSubChain(f1 any, sv any, bcNm any, bmap any, uc any) any {
	m120 := xaBeWasmDmEqBr(alGet(bmap, f1), sv, 120, uc)
	if (m120 == nil) {
		return nil
	} else {
		brawNm := nth(1, m120)
		m152 := xaBeWasmDmEqBr(alGet(bmap, nth(2, m120)), sv, 152, uc)
		if ((!(m152 == nil)) && alEqual(nth(1, m152), brawNm) && alEqual(nth(2, m152), bcNm)) {
			return brawNm
		} else {
			return nil
		}
	}
}

// Match full `tag==5 -> sub==104[/120/152] -> [bounds] -> load` vs `cold rt_b_vec_ref` / `rt_b_vec_len`; return `(list rnm args j nil)` or nil.
// local
func xaBeWasmDmMatchTag5Vec(v any, bsubNm any, bcNm any, bmap any, uc any, icm any) any {
	rtj := xaBeWasmDmRtJump(alGet(bmap, bcNm), uc)
	rnm := func() any { if (rtj == nil) { return "" }; return nth(0, rtj) }()
	ra := func() any { if (rtj == nil) { return nil }; return nth(1, rtj) }()
	j := func() any { if (rtj == nil) { return nil }; return nth(2, rtj) }()
	bsub := alGet(bmap, bsubNm)
	if ((rtj == nil) ||
		(!(nth(3, rtj) == nil)) ||
		(bsub == nil) ||
		pairp(xaAirBlkParams(bsub)) ||
		alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(bsub), "handler")) ||
		(!(xaAirVNinsts(xaAirBlkInsts(bsub)) == 3)) ||
		(xaAirBlkTerm(bsub) == nil) ||
		(!(alEqual(alStr(xaAirTermOp(xaAirBlkTerm(bsub))), "br"))) ||
		(!pairp(ra)) ||
		(!(alEq(xaAirVOpTag(alHead(ra)), alSym("var")))) ||
		(!(alEqual(xaAirVOpArg1(alHead(ra)), v)))) {
		return nil
	} else {
		is := xaAirBlkInsts(bsub)
		ta := xaAirTermArgs(xaAirBlkTerm(bsub))
		i0 := xaAirVInstAt(is, 0)
		i1 := xaAirVInstAt(is, 1)
		i2 := xaAirVInstAt(is, 2)
		hv := xaBeWasmGdDst(i0)
		sv := xaBeWasmGdDst(i1)
		c1 := xaBeWasmGdDst(i2)
		a0 := xaAirInstArgs(i0)
		a1 := xaAirInstArgs(i1)
		a2 := xaAirInstArgs(i2)
		okHdr := alAnd(
			hv,
			func() any {
				return alAnd(
					sv,
					func() any {
						return alAnd(
							c1,
							func() any {
								return (alEqual(alGet(uc, c1), 1) &&
									alEqual(alStr(xaAirInstOp(i0)), "l.load") &&
									(xaListLen(a0) == 3) &&
									alEqual(xaAirVOpArg1(nth(0, a0)), "i64") &&
									alEq(xaAirVOpTag(nth(1, a0)), alSym("var")) &&
									alEqual(xaAirVOpArg1(nth(1, a0)), v) &&
									alEq(xaAirVOpTag(nth(2, a0)), alSym("imm-i")) &&
									alEqual(xaAirVOpArg1(nth(2, a0)), -5) &&
									alEqual(alStr(xaAirInstOp(i1)), "l.and") &&
									(xaListLen(a1) == 2) &&
									alEq(xaAirVOpTag(nth(0, a1)), alSym("var")) &&
									alEqual(xaAirVOpArg1(nth(0, a1)), hv) &&
									alEq(xaAirVOpTag(nth(1, a1)), alSym("imm-i")) &&
									alEqual(xaAirVOpArg1(nth(1, a1)), 248) &&
									alEqual(alStr(xaAirInstOp(i2)), "l.eq") &&
									(xaListLen(a2) == 2) &&
									alEq(xaAirVOpTag(nth(0, a2)), alSym("var")) &&
									alEqual(xaAirVOpArg1(nth(0, a2)), sv) &&
									alEq(xaAirVOpTag(nth(1, a2)), alSym("imm-i")) &&
									alEqual(xaAirVOpArg1(nth(1, a2)), 104) &&
									(xaListLen(ta) == 3) &&
									alEq(xaAirVOpTag(nth(0, ta)), alSym("var")) &&
									alEqual(xaAirVOpArg1(nth(0, ta)), c1) &&
									(nth(2, nth(1, ta)) == nil) &&
									(nth(2, nth(2, ta)) == nil))
							},
						)
					},
				)
			},
		)
		t1 := func() any { if alTruthy(okHdr) { return nth(1, nth(1, ta)) }; return nil }()
		f1 := func() any { if alTruthy(okHdr) { return nth(1, nth(2, ta)) }; return nil }()
		if (!alTruthy(okHdr)) {
			return nil
		} else if (alEqual(rnm, "rt_b_vec_len") &&
			(xaListLen(ra) == 1) &&
			alEqual(alGet(uc, hv), 2) &&
			alEqual(alGet(uc, sv), 3)) {
			brawNm := xaBeWasmDmRawSubChain(f1, sv, bcNm, bmap, uc)
			if ((!(brawNm == nil)) &&
				alTruthy(xaBeWasmDmVeclenArmsP(alGet(bmap, t1), alGet(bmap, brawNm), v, hv, j, uc))) {
				return rtj
			} else {
				return nil
			}
		} else if (alEqual(rnm, "rt_b_vec_ref") &&
			(xaListLen(ra) == 2) &&
			alEq(xaAirVOpTag(nth(1, ra)), alSym("var"))) {
			k0 := alGet(icm, xaAirVOpArg1(nth(1, ra)))
			k := func() any { if ((!(k0 == nil)) && (k0 >= 0)) { return k0 }; return nil }()
			bt := alGet(bmap, t1)
			lj0 := func() any { if (k == nil) { return nil }; return xaBeWasmDmLoadJump(bt, uc) }()
			tOk := alAnd(
				(!(k == nil)),
				func() any {
					return alOr(
						((!(lj0 == nil)) &&
							alEqual(nth(0, lj0), v) &&
							alEqual(nth(1, lj0), alWrap((11 + alWrap((8 * k))))) &&
							alEqual(nth(2, lj0), j)),
						func() any {
							return xaBeWasmDmBoundsBlkP(bt, v, k, j, bmap, uc)
						},
					)
				},
			)
			if (!alTruthy(tOk)) {
				return nil
			} else if (alEqual(f1, bcNm) && alEqual(alGet(uc, hv), 1) && alEqual(alGet(uc, sv), 1)) {
				if (k == 1) {
					return []any{"rt_wasm_vref1", []any{alHead(ra)}, j, nil}
				} else {
					return rtj
				}
			} else if ((k == 0) && alEqual(alGet(uc, hv), 1) && alEqual(alGet(uc, sv), 3)) {
				brawNm := xaBeWasmDmRawSubChain(f1, sv, bcNm, bmap, uc)
				ljr := func() any { if (brawNm == nil) { return nil }; return xaBeWasmDmLoadJump(alGet(bmap, brawNm), uc) }()
				if ((!(ljr == nil)) &&
					alEqual(nth(0, ljr), v) &&
					alEqual(nth(1, ljr), 3) &&
					alEqual(nth(2, ljr), j)) {
					return rtj
				} else {
					return nil
				}
			} else {
				return nil
			}
		} else {
			return nil
		}
	}
}

// Construct rewritten block ending with `(= (rv val) (call.rt (sym rnm) args...))` and `(jump (blk-ref j (rv . extra)))`.
// local
func xaBeWasmDmMkBlk(b any, p0 any, rv any, rnm any, args any, j any, ex any, tsrc any) any {
	p1 := alCons(xaAirMkInst(
		[]any{[]any{rv, "val"}},
		"call.rt",
		alCons([]any{alSym("imm-sym"), rnm}, args),
		nil,
		tsrc,
		nil,
	), p0)
	return xaAirMkBlk(
		xaAirBlkId(b),
		xaAirBlkName(b),
		xaAirBlkParams(b),
		xaAirListToVec(reverse(p1)),
		xaAirMkTerm(
			"jump",
			[]any{[]any{alSym("blk-ref"), j, alCons([]any{alSym("var"), rv}, ex)}},
			tsrc,
			nil,
		),
		xaAirBlkAttrs(b),
	)
}

// Pass 1 of diamond outlining: collapse fast `vref`/`vref0`, full `vec-ref`/`vec-len`, and `strbuf-push-*` diamonds.
// local
func xaBeWasmDmPass1(blks any, bi any, nb any, bmap any, uc any, icm any, s104m any, vbitsm any, usarm any, fixm any, vt any, nid any, acc any) any {
	if (bi >= nb) {
		return []any{xaAirListToVec(reverse(acc)), vt, nid}
	} else {
		b := xaAirVBlkAt(blks, bi)
		insts := xaAirBlkInsts(b)
		ni := xaAirVNinsts(insts)
		tm := xaAirBlkTerm(b)
		ta := func() any { if ((!(tm == nil)) && alEqual(alStr(xaAirTermOp(tm)), "br")) { return xaAirTermArgs(tm) }; return nil }()
		brOk := ((xaListLen(ta) == 3) &&
			alEq(xaAirVOpTag(nth(0, ta)), alSym("var")) &&
			(nth(2, nth(1, ta)) == nil) &&
			(nth(2, nth(2, ta)) == nil))
		cn := func() any { if alTruthy(brOk) { return xaAirVOpArg1(nth(0, ta)) }; return nil }()
		t1 := func() any { if alTruthy(brOk) { return nth(1, nth(1, ta)) }; return nil }()
		f1 := func() any { if alTruthy(brOk) { return nth(1, nth(2, ta)) }; return nil }()
		tsrc := func() any { if (tm == nil) { return nil }; return xaAirTermSrc(tm) }()
		sbm := func() any { if alTruthy(brOk) { return xaBeWasmDmMatchSbpush(insts, ni, cn, t1, f1, bmap, uc, icm, vbitsm, usarm, fixm) }; return nil }()
		tt := func() any { if (alTruthy(brOk) && (sbm == nil)) { return xaBeWasmGdTagTail(insts, ni) }; return nil }()
		t5m := func() any { if ((!(tt == nil)) && alEqual(nth(3, tt), cn) && (nth(4, tt) == 5)) { return xaBeWasmDmMatchTag5Vec(nth(0, tt), t1, f1, bmap, uc, icm) }; return nil }()
		lj1 := func() any { if (alTruthy(brOk) && (sbm == nil) && (t5m == nil)) { return xaBeWasmDmLoadJump(alGet(bmap, t1), uc) }; return nil }()
		rtj := func() any { if (!(lj1 == nil)) { return xaBeWasmDmRtJump(alGet(bmap, f1), uc) }; return nil }()
		lj2 := func() any { if ((!(lj1 == nil)) && (rtj == nil)) { return xaBeWasmDmLoadJump(alGet(bmap, f1), uc) }; return nil }()
		fr := xaBeWasmGdFresh("__wdm_", vt, uc, nid)
		rv := alHead(fr)
		nid1 := alTail(fr)
		if (!(sbm == nil)) {
			return xaBeWasmDmPass1(
				blks,
				alWrap((bi + 1)),
				nb,
				bmap,
				uc,
				icm,
				s104m,
				vbitsm,
				usarm,
				fixm,
				alPut(vt, rv, []any{rv, "val", nil}),
				nid1,
				alCons(xaBeWasmDmMkBlk(
					b,
					xaBeWasmGdPrefixRev(insts, 0, alWrap((ni - nth(0, sbm))), nil),
					rv,
					nth(1, sbm),
					nth(2, sbm),
					nth(3, sbm),
					nth(4, sbm),
					tsrc,
				), acc),
			)
		} else if (!(t5m == nil)) {
			p0 := xaBeWasmGdKeepTail(
				insts,
				ni,
				nth(1, tt),
				nth(2, tt),
				nth(3, tt),
				uc,
				xaBeWasmGdPrefixRev(insts, 0, alWrap((ni - 3)), nil),
			)
			return xaBeWasmDmPass1(
				blks,
				alWrap((bi + 1)),
				nb,
				bmap,
				uc,
				icm,
				s104m,
				vbitsm,
				usarm,
				fixm,
				alPut(vt, rv, []any{rv, "val", nil}),
				nid1,
				alCons(xaBeWasmDmMkBlk(b, p0, rv, nth(0, t5m), nth(1, t5m), nth(2, t5m), nil, tsrc), acc),
			)
		} else if ((!(lj1 == nil)) &&
			(!(rtj == nil)) &&
			(nth(3, rtj) == nil) &&
			alEqual(alGet(s104m, cn), nth(0, lj1)) &&
			alEqual(nth(0, rtj), "rt_b_vec_ref") &&
			(xaListLen(nth(1, rtj)) == 2) &&
			alEq(xaAirVOpTag(alHead(nth(1, rtj))), alSym("var")) &&
			alEqual(xaAirVOpArg1(alHead(nth(1, rtj))), nth(0, lj1)) &&
			alEqual(nth(2, rtj), nth(2, lj1)) &&
			alEq(xaAirVOpTag(nth(1, nth(1, rtj))), alSym("var")) &&
			alTruthy(func() any {
				k := alGet(icm, xaAirVOpArg1(nth(1, nth(1, rtj))))
				return ((!(k == nil)) && (k >= 1) && alEqual(nth(1, lj1), alWrap((11 + alWrap((8 * k))))))
			}())) {
			k := alGet(icm, xaAirVOpArg1(nth(1, nth(1, rtj))))
			return xaBeWasmDmPass1(
				blks,
				alWrap((bi + 1)),
				nb,
				bmap,
				uc,
				icm,
				s104m,
				vbitsm,
				usarm,
				fixm,
				alPut(vt, rv, []any{rv, "val", nil}),
				nid1,
				alCons(xaBeWasmDmMkBlk(
					b,
					xaBeWasmGdPrefixRev(insts, 0, ni, nil),
					rv,
					func() any { if (k == 1) { return "rt_wasm_vref1" }; return "rt_b_vec_ref" }(),
					func() any { if (k == 1) { return []any{alHead(nth(1, rtj))} }; return nth(1, rtj) }(),
					nth(2, lj1),
					nil,
					tsrc,
				), acc),
			)
		} else if ((!(lj1 == nil)) &&
			(!(lj2 == nil)) &&
			alEqual(nth(0, lj1), alGet(s104m, cn)) &&
			alEqual(nth(0, lj2), nth(0, lj1)) &&
			alEqual(nth(2, lj1), nth(2, lj2)) &&
			alEqual(nth(1, lj1), 11) &&
			alEqual(nth(1, lj2), 3)) {
			return xaBeWasmDmPass1(
				blks,
				alWrap((bi + 1)),
				nb,
				bmap,
				uc,
				icm,
				s104m,
				vbitsm,
				usarm,
				fixm,
				alPut(vt, rv, []any{rv, "val", nil}),
				nid1,
				alCons(xaBeWasmDmMkBlk(
					b,
					xaBeWasmGdPrefixRev(insts, 0, ni, nil),
					rv,
					"rt_wasm_vref0",
					[]any{[]any{alSym("var"), nth(0, lj1)}},
					nth(2, lj1),
					nil,
					tsrc,
				), acc),
			)
		} else {
			return xaBeWasmDmPass1(
				blks,
				alWrap((bi + 1)),
				nb,
				bmap,
				uc,
				icm,
				s104m,
				vbitsm,
				usarm,
				fixm,
				vt,
				nid,
				alCons(b, acc),
			)
		}
	}
}

// Pass 2 of diamond outlining: collapse known-vec `sub == 104` `vec-len` diamonds once `is104` has no external uses.
// local
func xaBeWasmDmPass2(blks any, bi any, nb any, entry any, bmap any, uc any, inCnt any, vt any, nid any, acc any) any {
	if (bi >= nb) {
		return []any{xaAirListToVec(reverse(acc)), vt, nid}
	} else {
		b := xaAirVBlkAt(blks, bi)
		insts := xaAirBlkInsts(b)
		ni := xaAirVNinsts(insts)
		tm := xaAirBlkTerm(b)
		ta := func() any { if ((!(tm == nil)) && alEqual(alStr(xaAirTermOp(tm)), "br")) { return xaAirTermArgs(tm) }; return nil }()
		hit := func() any {
			if ((ni >= 3) &&
				(xaListLen(ta) == 3) &&
				alEq(xaAirVOpTag(nth(0, ta)), alSym("var")) &&
				(nth(2, nth(1, ta)) == nil) &&
				(nth(2, nth(2, ta)) == nil)) {
				i0 := xaAirVInstAt(insts, alWrap((ni - 3)))
				i1 := xaAirVInstAt(insts, alWrap((ni - 2)))
				i2 := xaAirVInstAt(insts, alWrap((ni - 1)))
				hv := xaBeWasmGdDst(i0)
				sv := xaBeWasmGdDst(i1)
				c1 := xaBeWasmGdDst(i2)
				a0 := xaAirInstArgs(i0)
				a1 := xaAirInstArgs(i1)
				a2 := xaAirInstArgs(i2)
				brawNm := nth(1, nth(2, ta))
				b104 := alGet(bmap, nth(1, nth(1, ta)))
				braw := alGet(bmap, brawNm)
				j := func() any {
					if ((!(b104 == nil)) &&
						(!(xaAirBlkTerm(b104) == nil)) &&
						alEqual(alStr(xaAirTermOp(xaAirBlkTerm(b104))), "jump")) {
						return nth(1, alHead(xaAirTermArgs(xaAirBlkTerm(b104))))
					} else {
						return nil
					}
				}()
				if (alTruthy(hv) &&
					alTruthy(sv) &&
					alTruthy(c1) &&
					alTruthy(j) &&
					alEqual(xaAirVOpArg1(nth(0, ta)), c1) &&
					(!(alEqual(brawNm, entry))) &&
					alEqual(alGet(inCnt, brawNm), 1) &&
					alEqual(alGet(uc, hv), 2) &&
					alEqual(alGet(uc, sv), 1) &&
					alEqual(alGet(uc, c1), 1) &&
					alEqual(alStr(xaAirInstOp(i0)), "l.load") &&
					(xaListLen(a0) == 3) &&
					alEqual(xaAirVOpArg1(nth(0, a0)), "i64") &&
					alEq(xaAirVOpTag(nth(1, a0)), alSym("var")) &&
					alEq(xaAirVOpTag(nth(2, a0)), alSym("imm-i")) &&
					alEqual(xaAirVOpArg1(nth(2, a0)), -5) &&
					alEqual(alStr(xaAirInstOp(i1)), "l.and") &&
					(xaListLen(a1) == 2) &&
					alEq(xaAirVOpTag(nth(0, a1)), alSym("var")) &&
					alEqual(xaAirVOpArg1(nth(0, a1)), hv) &&
					alEq(xaAirVOpTag(nth(1, a1)), alSym("imm-i")) &&
					alEqual(xaAirVOpArg1(nth(1, a1)), 248) &&
					alEqual(alStr(xaAirInstOp(i2)), "l.eq") &&
					(xaListLen(a2) == 2) &&
					alEq(xaAirVOpTag(nth(0, a2)), alSym("var")) &&
					alEqual(xaAirVOpArg1(nth(0, a2)), sv) &&
					alEq(xaAirVOpTag(nth(1, a2)), alSym("imm-i")) &&
					alEqual(xaAirVOpArg1(nth(1, a2)), 104) &&
					alTruthy(xaBeWasmDmVeclenArmsP(b104, braw, xaAirVOpArg1(nth(1, a0)), hv, j, uc))) {
					return alCons(xaAirVOpArg1(nth(1, a0)), j)
				} else {
					return nil
				}
			} else {
				return nil
			}
		}()
		if (!(hit == nil)) {
			fr := xaBeWasmGdFresh("__wdm_", vt, uc, nid)
			rv := alHead(fr)
			return xaBeWasmDmPass2(
				blks,
				alWrap((bi + 1)),
				nb,
				entry,
				bmap,
				uc,
				inCnt,
				alPut(vt, rv, []any{rv, "val", nil}),
				alTail(fr),
				alCons(xaBeWasmDmMkBlk(
					b,
					xaBeWasmGdPrefixRev(insts, 0, alWrap((ni - 3)), nil),
					rv,
					"rt_b_vec_len",
					[]any{[]any{alSym("var"), alHead(hit)}},
					alTail(hit),
					nil,
					xaAirTermSrc(tm),
				), acc),
			)
		} else {
			return xaBeWasmDmPass2(blks, alWrap((bi + 1)), nb, entry, bmap, uc, inCnt, vt, nid, alCons(b, acc))
		}
	}
}

// Apply compact Wasm32 fast/slow diamond outlining across all functions in `fns`.
func xaBeWasmDietDiamondsFns(fns any, acc any) any {
	if (fns == nil) {
		return reverse(acc)
	} else {
		fn := alHead(fns)
		blks0 := xaAirFnBlocks(fn)
		nb := xaAirVNblks(blks0)
		return xaBeWasmDietDiamondsFns(
			alTail(fns),
			alCons(func() any {
				if (nb <= 1) {
					return fn
				} else {
					sc0 := xaBeWasmGdScanBlks(blks0, 0, nb, map[any]any{}, map[any]any{})
					dm0 := xaBeWasmDmScanBlks(
						blks0,
						0,
						nb,
						map[any]any{},
						map[any]any{},
						map[any]any{},
						map[any]any{},
						map[any]any{},
						map[any]any{},
						map[any]any{},
					)
					vt0 := func() any {
						v := xaAirFnValtbl(fn)
						if (v == nil) {
							return map[any]any{}
						} else {
							return v
						}
					}()
					r1 := xaBeWasmDmPass1(
						blks0,
						0,
						nb,
						alHead(sc0),
						alTail(sc0),
						nth(0, dm0),
						nth(3, dm0),
						nth(4, dm0),
						nth(5, dm0),
						nth(6, dm0),
						vt0,
						0,
						nil,
					)
					blks1 := nth(0, r1)
					sc1 := xaBeWasmGdScanBlks(blks1, 0, nb, map[any]any{}, map[any]any{})
					in1 := xaBeWasmGdPredCounts(blks1, 0, nb, map[any]any{})
					entry := xaAirBlkName(xaAirVBlkAt(blks1, 0))
					r2 := xaBeWasmDmPass2(blks1, 0, nb, entry, alHead(sc1), alTail(sc1), in1, nth(1, r1), nth(2, r1), nil)
					return xaAirMkFn(
						xaAirFnName(fn),
						xaAirFnParams(fn),
						xaAirFnRets(fn),
						xaAirFnEffects(fn),
						xaAirFnCaps(fn),
						nth(0, r2),
						nth(1, r2),
						xaAirFnValord(fn),
						xaAirFnBlkidx(fn),
						xaAirFnAttrs(fn),
					)
				}
			}(), acc),
		)
	}
}

// Merge linear jump chain starting from `head-b` (currently at `cur-b`) into `(cons merged-blk consumed-set)`.
// local
func xaBeWasmGdMergeChain(headB any, curB any, entry any, bmap any, inCnt any, emitted any, consumed any, irev any) any {
	tm := xaAirBlkTerm(curB)
	ta := func() any { if ((!(tm == nil)) && alEqual(alStr(xaAirTermOp(tm)), "jump")) { return xaAirTermArgs(tm) }; return nil }()
	tn := func() any {
		if ((xaListLen(ta) == 1) &&
			alEq(alHead(alHead(ta)), alSym("blk-ref")) &&
			(nth(2, alHead(ta)) == nil)) {
			return nth(1, alHead(ta))
		} else {
			return nil
		}
	}()
	tb := func() any {
		if ((!(tn == nil)) &&
			(!(alEqual(tn, entry))) &&
			(!(alEqual(tn, xaAirBlkName(curB)))) &&
			(!(alEqual(tn, xaAirBlkName(headB)))) &&
			(alGet(emitted, tn) == nil) &&
			(alGet(consumed, tn) == nil) &&
			alEqual(alGet(inCnt, tn), 1)) {
			return alGet(bmap, tn)
		} else {
			return nil
		}
	}()
	if ((!(tb == nil)) &&
		(xaAirBlkParams(tb) == nil) &&
		(!(alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(tb), "handler"))))) {
		tis := xaAirBlkInsts(tb)
		irev1 := xaBeWasmGdPrefixRev(tis, 0, xaAirVNinsts(tis), irev)
		return xaBeWasmGdMergeChain(headB, tb, entry, bmap, inCnt, emitted, alPut(consumed, tn, true), irev1)
	} else {
		return alCons(xaAirMkBlk(
			xaAirBlkId(headB),
			xaAirBlkName(headB),
			xaAirBlkParams(headB),
			xaAirListToVec(reverse(irev)),
			tm,
			xaAirBlkAttrs(headB),
		), consumed)
	}
}

// Filter `blks[bi..nb-1]` to reachable non-consumed blocks and merge single-predecessor jump chains.
func xaBeWasmGdPruneMerge(blks any, bi any, nb any, entry any, reach any, bmap any, inCnt any, emitted any, consumed any, acc any) any {
	if (bi >= nb) {
		return xaAirListToVec(reverse(acc))
	} else {
		b := xaAirVBlkAt(blks, bi)
		bn := xaAirBlkName(b)
		if ((alGet(reach, bn) == nil) || (!(alGet(consumed, bn) == nil))) {
			return xaBeWasmGdPruneMerge(
				blks,
				alWrap((bi + 1)),
				nb,
				entry,
				reach,
				bmap,
				inCnt,
				emitted,
				consumed,
				acc,
			)
		} else {
			is := xaAirBlkInsts(b)
			pr := xaBeWasmGdMergeChain(
				b,
				b,
				entry,
				bmap,
				inCnt,
				alPut(emitted, bn, true),
				consumed,
				xaBeWasmGdPrefixRev(is, 0, xaAirVNinsts(is), nil),
			)
			return xaBeWasmGdPruneMerge(
				blks,
				alWrap((bi + 1)),
				nb,
				entry,
				reach,
				bmap,
				inCnt,
				alPut(emitted, bn, true),
				alTail(pr),
				alCons(alHead(pr), acc),
			)
		}
	}
}

// True when no other loop header in `hs` lies strictly inside `(lh, le]`.
func xaBeWasmLhInnermostP(hs any, lh any, le any) any {
	if (hs == nil) {
		return true
	} else if ((alHead(hs) > lh) && (alHead(hs) <= le)) {
		return nil
	} else {
		return xaBeWasmLhInnermostP(alTail(hs), lh, le)
	}
}

// Try to match adjacent 2x128-bit `v.load`/`v.store` pair at `ii, ii+1` against loop counter `iv-nm`, updating `cands`.
func xaBeWasmLhMatchVpair(insts any, ii any, n any, bi any, isBody any, ivNm any, defs any, hpm any, invMap any, valtbl any, aff any, sar3 any, cands any) any {
	if (alWrap((ii + 1)) >= n) {
		return nil
	} else {
		ins0 := xaAirVInstAt(insts, ii)
		ins1 := xaAirVInstAt(insts, alWrap((ii + 1)))
		op0 := alStr(xaAirInstOp(ins0))
		op1 := alStr(xaAirInstOp(ins1))
		if (!(alEqual(op0, op1) && (alEqual(op0, "v.load") || alEqual(op0, "v.store")))) {
			return nil
		} else {
			a0 := xaAirInstArgs(ins0)
			a1 := xaAirInstArgs(ins1)
			bop0 := nth(1, a0)
			oop0 := nth(2, a0)
			bop1 := nth(1, a1)
			oop1 := nth(2, a1)
			v128Ok := func() any {
				if alEqual(op0, "v.load") {
					return alAnd(
						xaBeWasmV128TyP(xaAirVDstType(alHead(xaAirInstDsts(ins0)))),
						func() any {
							return xaBeWasmV128TyP(xaAirVDstType(alHead(xaAirInstDsts(ins1))))
						},
					)
				} else {
					return alAnd(
						xaBeWasmV128TyP(xaAirVOpType(nth(3, a0), valtbl)),
						func() any {
							return xaBeWasmV128TyP(xaAirVOpType(nth(3, a1), valtbl))
						},
					)
				}
			}()
			if (!(alTruthy(v128Ok) &&
				alEqual(bop0, bop1) &&
				alEq(xaAirVOpTag(bop0), alSym("var")) &&
				alEq(xaAirVOpTag(oop0), alSym("var")) &&
				alEq(xaAirVOpTag(oop1), alSym("var")))) {
				return nil
			} else {
				bsym := xaAirVOpArg1(bop0)
				bnm := alStr(bsym)
				onm0 := alStr(xaAirVOpArg1(oop0))
				onm1 := alStr(xaAirVOpArg1(oop1))
				m0 := xaBeWasmLhMatchIdx(onm0, 1, 0, ivNm, aff, sar3)
				m1 := xaBeWasmLhMatchIdx(onm1, 1, 0, ivNm, aff, sar3)
				if ((!(m0 == nil)) &&
					(!(m1 == nil)) &&
					(alHead(m0) == alHead(m1)) &&
					(alTail(m1) == (alTail(m0) + 16)) &&
					alTruthy(xaBeWasmLhInvP(bnm, defs, hpm, invMap))) {
					sh := alHead(m0)
					k := alTail(m0)
					e := (k + 32)
					ck := alCat(bnm, alCat(bytesByte(0), alCat("1:", alStr(sh))))
					prev := alGet(cands, ck)
					vk := alCat(alStr(bi), alCat(":", alCat(bnm, alCat(":", onm0))))
					ent := func() any {
						if (prev == nil) {
							return []any{bsym, 1, sh, k, e, nil, isBody, []any{vk}}
						} else {
							return []any{
								bsym,
								1,
								sh,
								func() any { if (k < nth(3, prev)) { return k }; return nth(3, prev) }(),
								func() any { if (e > nth(4, prev)) { return e }; return nth(4, prev) }(),
								nth(5, prev),
								alOr(nth(6, prev), func() any { return isBody }),
								alCons(vk, nth(7, prev)),
							}
						}
					}()
					return alPut(cands, ck, ent)
				} else {
					return nil
				}
			}
		}
	}
}

// Collect all eligible `l.loadx`/`l.storex`/32B-`vpair` candidates across blocks `bi..le` for guarded hoisting.
func xaBeWasmLhCollectAllBlks(blks any, bi any, le any, ivNm any, defs any, hpm any, invMap any, valtbl any, aff any, sar3 any, cands any) any {
	if (bi > le) {
		return cands
	} else {
		insts := xaAirBlkInsts(xaAirVBlkAt(blks, bi))
		c2 := xaBeWasmLhCollectInsts(
			insts,
			0,
			xaAirVNinsts(insts),
			bi,
			true,
			ivNm,
			defs,
			hpm,
			invMap,
			valtbl,
			aff,
			sar3,
			cands,
		)
		return xaBeWasmLhCollectAllBlks(
			blks,
			alWrap((bi + 1)),
			le,
			ivNm,
			defs,
			hpm,
			invMap,
			valtbl,
			aff,
			sar3,
			c2,
		)
	}
}

// Commit valid candidate spans from `cands` into `(list skip vp-skip hoist-list)` for a loop.
func xaBeWasmLhCommitV(cks any, cands any, ivSym any, limOp any, step any, leP any, skip any, vpSkip any, hacc any) any {
	if (cks == nil) {
		return []any{skip, vpSkip, hacc}
	} else {
		e := alGet(cands, alHead(cks))
		lo := nth(3, e)
		hi := nth(4, e)
		if (alTruthy(nth(6, e)) &&
			(lo >= -2147483648) &&
			(hi <= 2147483647) &&
			((hi - lo) <= 4096) &&
			(hi > lo)) {
			return xaBeWasmLhCommitV(
				alTail(cks),
				cands,
				ivSym,
				limOp,
				step,
				leP,
				xaBeWasmLhMarkSkip(nth(5, e), skip),
				xaBeWasmLhMarkSkip(nth(7, e), vpSkip),
				alCons([]any{nth(0, e), ivSym, limOp, nth(1, e), nth(2, e), step, lo, hi, leP}, hacc),
			)
		} else {
			return xaBeWasmLhCommitV(alTail(cks), cands, ivSym, limOp, step, leP, skip, vpSkip, hacc)
		}
	}
}

// Plan Mode 1 (trapping preheader) or Mode 2 (non-trapping guarded fast/slow split) hoisting for one validated loop.
func xaBeWasmLhPlanLoop(blks any, lh any, le any, bodyBi any, bidx any, allHs any, ivSym any, ivNm any, limNorm any, step any, leP any, trapOk any, ninsts any, defs any, hpm any, invMap any, valtbl any, aff any, sar3 any, skip any, vpSkip any, lhoist any, ghoist any) any {
	cm1 := func() any {
		if alTruthy(trapOk) {
			c1 := xaBeWasmLhCollectChain(
				blks,
				bodyBi,
				lh,
				le,
				bidx,
				ivNm,
				defs,
				hpm,
				invMap,
				valtbl,
				aff,
				sar3,
				map[any]any{},
			)
			return xaBeWasmLhCommitV(mapKeys(c1), c1, ivSym, limNorm, step, leP, skip, vpSkip, nil)
		} else {
			return nil
		}
	}()
	if ((!(cm1 == nil)) && (!(nth(2, cm1) == nil))) {
		return []any{nth(0, cm1), nth(1, cm1), alPut(lhoist, lh, nth(2, cm1)), ghoist}
	} else if (alTruthy(xaBeWasmLhInnermostP(allHs, lh, le)) && (ninsts <= 80)) {
		c2 := xaBeWasmLhCollectAllBlks(
			blks,
			alWrap((lh + 1)),
			le,
			ivNm,
			defs,
			hpm,
			invMap,
			valtbl,
			aff,
			sar3,
			map[any]any{},
		)
		cm2 := xaBeWasmLhCommitV(mapKeys(c2), c2, ivSym, limNorm, step, leP, map[any]any{}, map[any]any{}, nil)
		if (nth(2, cm2) == nil) {
			return []any{skip, vpSkip, lhoist, ghoist}
		} else {
			return []any{skip, vpSkip, lhoist, alPut(ghoist, lh, []any{nth(2, cm2), nth(0, cm2), nth(1, cm2)})}
		}
	} else {
		return []any{skip, vpSkip, lhoist, ghoist}
	}
}

// Merge all keys `ks` from map `src` into map `dst` (with value `t`).
func xaBeWasmLhMergeMap(ks any, src any, dst any) any {
	if (ks == nil) {
		return dst
	} else {
		k := alHead(ks)
		return xaBeWasmLhMergeMap(
			alTail(ks),
			src,
			func() any { if (alGet(src, k) == nil) { return dst }; return alPut(dst, k, true) }(),
		)
	}
}

// Emit non-trapping `oob_lo | oob_hi` check for one entry in `hlst` (`tb` holds precomputed `iv_max`).
// local
func xaBeWasmGhoistEmitOneChk(ent any, ivOp any, tb any, fx_2 any, mc any, acc any, firstP any) any {
	baseOp := []any{alSym("var"), nth(0, ent)}
	sc := nth(3, ent)
	sh := nth(4, ent)
	lo := nth(6, ent)
	span := (nth(7, ent) - lo)
	r0 := xaBeWasmOp(baseOp, 126, nil, fx_2, mc, acc)
	r1 := xaBeWasmOp(ivOp, 126, nil, fx_2, alTail(r0), alHead(r0))
	a1 := func() any {
		__th_1 := xaBeWasmLhoistScale(sc, sh, alHead(r1))
		__th_2 := xaObjWasmOp(124, __th_1)
		__th_3 := xaObjWasmI64Const((lo - 4096), __th_2)
		__th_4 := xaObjWasmOp(124, __th_3)
		return xaBeWasmChkLimitFx(span, fx_2, __th_4)
	}()
	a1b := func() any { if alTruthy(firstP) { return a1 }; return xaObjWasmOp(114, a1) }()
	r2 := xaBeWasmOp(baseOp, 126, nil, fx_2, alTail(r1), a1b)
	a2 := func() any {
		__th_1 := xaObjWasmLocalGet(tb, alHead(r2))
		__th_2 := xaBeWasmLhoistScale(sc, sh, __th_1)
		__th_3 := xaObjWasmOp(124, __th_2)
		__th_4 := xaObjWasmI64Const((lo - 4096), __th_3)
		__th_5 := xaObjWasmOp(124, __th_4)
		__th_6 := xaBeWasmChkLimitFx(span, fx_2, __th_5)
		return xaObjWasmOp(114, __th_6)
	}()
	return alCons(a2, alTail(r2))
}

// Emit OR-ed OOB checks for every hoisted span in `hlst`, leaving `0` iff all spans are in `[4096, g_memlim)`.
// local
func xaBeWasmGhoistEmitChks(hlst any, ivOp any, tb any, fx_2 any, mc any, acc any, firstP any) any {
	if (hlst == nil) {
		return alCons(acc, mc)
	} else {
		r := xaBeWasmGhoistEmitOneChk(alHead(hlst), ivOp, tb, fx_2, mc, acc, firstP)
		return xaBeWasmGhoistEmitChks(alTail(hlst), ivOp, tb, fx_2, alTail(r), alHead(r), nil)
	}
}

// Emit non-trapping preheader boolean guard (`i32` 1 = all hoisted spans safe for fast loop, 0 = run slow fallback).
func xaBeWasmGhoistEmitGuard(hlst any, fx_2 any, mc any, acc any) any {
	e0 := alHead(hlst)
	ivOp := []any{alSym("var"), nth(1, e0)}
	limOp := nth(2, e0)
	step := nth(5, e0)
	leP := nth(8, e0)
	isImm := alEq(xaAirVOpTag(limOp), alSym("imm-i"))
	tb := alGet(fx_2, "tb")
	r0 := xaBeWasmOp(ivOp, 126, nil, fx_2, mc, acc)
	r1 := xaBeWasmOp(limOp, 126, nil, fx_2, alTail(r0), alHead(r0))
	a1 := xaObjWasmOp(func() any { if alTruthy(leP) { return 87 }; return 83 }(), alHead(r1))
	r2 := xaBeWasmOp(ivOp, 126, nil, fx_2, alTail(r1), a1)
	a2 := func() any {
		__th_1 := alHead(r2)
		__th_2 := xaObjWasmI64Const(-34359738368, __th_1)
		__th_3 := xaObjWasmOp(89, __th_2)
		return xaObjWasmOp(113, __th_3)
	}()
	r3 := func() any {
		if alTruthy(isImm) {
			return alCons(a2, alTail(r2))
		} else {
			rl := xaBeWasmOp(limOp, 126, nil, fx_2, alTail(r2), a2)
			return alCons(func() any {
				__th_1 := alHead(rl)
				__th_2 := xaObjWasmI64Const(34359738368, __th_1)
				__th_3 := xaObjWasmOp(87, __th_2)
				return xaObjWasmOp(113, __th_3)
			}(), alTail(rl))
		}
	}()
	aIf := xaObjWasmIf(127, alHead(r3))
	rmx := xaBeWasmLhoistPushIvmax(ivOp, limOp, step, leP, fx_2, alTail(r3), aIf)
	amx := xaObjWasmLocalSet(tb, alHead(rmx))
	rc := xaBeWasmGhoistEmitChks(hlst, ivOp, tb, fx_2, alTail(rmx), amx, true)
	aEnd := func() any {
		__th_1 := alHead(rc)
		__th_2 := xaObjWasmOp(69, __th_1)
		__th_3 := xaObjWasmElse(__th_2)
		__th_4 := xaObjWasmI32Const(0, __th_3)
		return xaObjWasmEnd(__th_4)
	}()
	return alCons(aEnd, alTail(rc))
}

// Emit blocks `cur..end-bi` inside an already-opened innermost `(loop 64)`, preserving `lstack` and `inlif`.
// local
func xaBeWasmScfgEmitRange(blks any, cur any, hdrBi any, endBi any, nlbl any, inlif any, iskip any, lstack any, fx_2 any, mc any, acc any) any {
	if (cur > endBi) {
		return []any{lstack, acc, mc}
	} else if (!(alGet(iskip, cur) == nil)) {
		return xaBeWasmScfgEmitRange(
			blks,
			alWrap((cur + 1)),
			hdrBi,
			endBi,
			nlbl,
			inlif,
			iskip,
			lstack,
			fx_2,
			mc,
			acc,
		)
	} else {
		closeB := ((cur > hdrBi) &&
			pairp(lstack) &&
			alEq(alHead(alHead(lstack)), alSym("blk")) &&
			(alTail(alHead(lstack)) == cur))
		_chk := func() any { if ((cur > hdrBi) && (!(alGet(nlbl, cur) == nil)) && (!alTruthy(closeB))) { return func() any { panic("xa-be-wasm: misaligned structured block label in guarded loop") }() }; return true }()
		ls1 := func() any { if alTruthy(closeB) { return alTail(lstack) }; return lstack }()
		a1 := func() any { if alTruthy(closeB) { return xaObjWasmEnd(acc) }; return acc }()
		fx1 := alPut(alPut(fx_2, "lstack", ls1), "cur-bi", cur)
		il := alGet(inlif, cur)
		r := func() any { if (il == nil) { return xaBeWasmEmitBlk(xaAirVBlkAt(blks, cur), cur, fx1, mc, a1) }; return xaBeWasmScfgEmitInlif(blks, cur, il, fx1, mc, a1) }()
		return xaBeWasmScfgEmitRange(
			blks,
			alWrap((cur + 1)),
			hdrBi,
			endBi,
			nlbl,
			inlif,
			iskip,
			ls1,
			fx_2,
			alTail(r),
			alHead(r),
		)
	}
}

// Emit one innermost `(loop 64 ... end)` for `bi..le` with label stack `ls-base` and function context `fx`.
// local
func xaBeWasmScfgEmitInnerLoop(blks any, bi any, le any, nlbl any, stgts any, inlif any, iskip any, lsBase any, fx_2 any, mc any, acc any) any {
	ls2 := alCons(alCons(alSym("loop"), bi), lsBase)
	a2 := xaObjWasmLoop(64, acc)
	opn := xaBeWasmScfgOpenBlks(alGet(stgts, bi), ls2, a2)
	rr := xaBeWasmScfgEmitRange(blks, bi, bi, le, nlbl, inlif, iskip, alHead(opn), fx_2, mc, alTail(opn))
	lsEnd := nth(0, rr)
	if (pairp(lsEnd) && alEq(alHead(alHead(lsEnd)), alSym("loop")) && (alTail(alHead(lsEnd)) == bi)) {
		return alCons(xaObjWasmEnd(nth(1, rr)), nth(2, rr))
	} else {
		panic("xa-be-wasm: misaligned inner loop close in guarded split")
	}
}

// Emit a Mode 2 non-trapping guarded fast/slow loop split for innermost loop `bi..le` and close any outer loops at `le`.
func xaBeWasmScfgEmitGuardedLoop(blks any, bi any, le any, lend any, nlbl any, stgts any, inlif any, iskip any, gh any, ls1 any, fx_2 any, mc any, acc any) any {
	hlst := nth(0, gh)
	fskip := nth(1, gh)
	fvp := nth(2, gh)
	gr := xaBeWasmGhoistEmitGuard(hlst, fx_2, mc, acc)
	lsIf := alCons(alCons(alSym("guard"), bi), ls1)
	aIf := xaObjWasmIf(64, alHead(gr))
	sk0 := func() any {
		s := alGet(fx_2, "mchk-skip")
		if (s == nil) {
			return map[any]any{}
		} else {
			return s
		}
	}()
	skFast := xaBeWasmLhMergeMap(mapKeys(fskip), fskip, sk0)
	vp0 := func() any {
		sp := alGet(fx_2, "mchk-span")
		v := func() any { if (sp == nil) { return nil }; return alGet(sp, "vp-skip") }()
		if (v == nil) {
			return map[any]any{}
		} else {
			return v
		}
	}()
	vpFast := xaBeWasmLhMergeMap(mapKeys(fvp), fvp, vp0)
	fxFast := alPut(alPut(fx_2, "mchk-skip", skFast), "vp-skip", vpFast)
	rf := xaBeWasmScfgEmitInnerLoop(
		blks,
		bi,
		le,
		nlbl,
		stgts,
		inlif,
		iskip,
		lsIf,
		fxFast,
		alTail(gr),
		aIf,
	)
	rs := xaBeWasmScfgEmitInnerLoop(
		blks,
		bi,
		le,
		nlbl,
		stgts,
		inlif,
		iskip,
		lsIf,
		fx_2,
		alTail(rf),
		xaObjWasmElse(alHead(rf)),
	)
	aEnd := xaObjWasmEnd(alHead(rs))
	cl := xaBeWasmScfgCloseLoops(le, lend, ls1, aEnd)
	return []any{alHead(cl), alTail(cl), alTail(rs)}
}

// Compile one AIR-L fixture function with `mc` and type index `ti`, returning `(list ti locals body)`.
// local
func xaBeWasmAirlFxFn(fn any, ti any, mc any) any {
	fx_2 := xaBeWasmMkFx(fn, nil, nil, nil, mc)
	r := xaBeWasmEmitBody(fn, fx_2, mc)
	pv := xaBeWasmParamVts(xaAirFnParams(fn), nil)
	rv := xaBeWasmResVts(xaAirFnRets(fn))
	pp := xaObjWasmPpBody(reverse(alHead(r)), xaListLen(pv), reverse(alGet(fx_2, "ltypes")), rv, 0)
	rm := alPut(alPut(map[any]any{}, 0, 0), 1, 1)
	return []any{ti, nth(2, pp), xaObjWasmPpFix(nth(0, pp), rm, nth(3, pp), nil)}
}

// Compile all AIR-L fixture functions `fs` starting at type `ti` / func `fi`, collecting types, bodies, exports, names.
// local
func xaBeWasmAirlFxLoop(fs any, ti any, fi any, mc any, tys any, fns any, exps any, nms any) any {
	if (fs == nil) {
		return []any{reverse(tys), reverse(fns), reverse(exps), reverse(nms)}
	} else {
		fn := alHead(fs)
		nm := alStr(xaAirFnName(fn))
		pv := xaBeWasmParamVts(xaAirFnParams(fn), nil)
		rv := xaBeWasmResVts(xaAirFnRets(fn))
		return xaBeWasmAirlFxLoop(
			alTail(fs),
			alWrap((ti + 1)),
			alWrap((fi + 1)),
			mc,
			alCons([]any{pv, rv}, tys),
			alCons(xaBeWasmAirlFxFn(fn, ti, mc), fns),
			alCons([]any{nm, 0, fi}, exps),
			alCons(nm, nms),
		)
	}
}

// CLI entry (`--call xa-be-wasm-airl-fixture-cli -- IN.air OUT.wasm`) lowering an AIR-L module to a runnable `.wasm`.
// !caps: (!io !fs)
func xaBeWasmAirlFixtureCli() any {
	av := xaObjCliAfterDd(sysArgv())
	pr := xaAirParseStr(readFile(nth(0, av)))
	m := func() any { if alTruthy(xaAirErrP(pr)) { return func() any { panic(alTail(pr)) }() }; return alTail(pr) }()
	chk := xaAirVerifyModOpts(m, true)
	fs := func() any { if alTruthy(alHead(chk)) { return xaAirModFuncs(m) }; return func() any { panic(xaAirDrvJoinErrs(nth(1, chk), "")) }() }()
	infos := alPut(alPut(map[any]any{}, "rt_wasm_oob_trap", []any{0}), "rt_div_zero", []any{1})
	mc := alPut(alPut(alPut(map[any]any{}, "nogc", map[any]any{}), "fns", infos), "wo", map[any]any{})
	r := xaBeWasmAirlFxLoop(
		fs,
		1,
		2,
		mc,
		[]any{[]any{nil, nil}},
		nil,
		[]any{[]any{"memory", 2, 0}},
		[]any{"host:div0", "host:trap"},
	)
	bytes := xaObjWasmEmit(
		[]any{
			alCons(alSym("types"), nth(0, r)),
			alCons(alSym("imports"), []any{[]any{"host", "trap", 0}, []any{"host", "div0", 0}}),
			alCons(alSym("funcs"), nth(1, r)),
			alCons(alSym("memory"), []any{2, 2}),
			alCons(alSym("globals"), xaBeWasmGlobals(126976, 0, 0, map[any]any{})),
			alCons(alSym("exports"), nth(2, r)),
			alCons(alSym("names"), nth(3, r)),
		},
	)
	xaObjWriteFile(nth(1, av), bytes)
	return 0
}

