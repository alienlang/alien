// [Alien pure view (go) | 30 fns, 0 structs | 0 effectful]
package alien

// Alien semantics helpers used below
type AlPair struct {
	Head any
	Tail any
}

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
	default:
		return alEq(a, b)
	}
}
func alWrap(x int64) int64 { return (x << 3) >> 3 } // 61-bit fixnum wrap
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }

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

