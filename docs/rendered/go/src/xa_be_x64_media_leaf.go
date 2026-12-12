// [Alien pure view (go) | 47 fns, 0 structs | 0 effectful]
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
	case AlPair:
		y, ok := b.(AlPair)
		return ok && alEqual(x.Head, y.Head) && alEqual(x.Tail, y.Tail)
	default:
		return alEq(a, b)
	}
}
func alMod(a, b int64) int64 { m := a % b; if m != 0 && (m < 0) != (b < 0) { return m + b }; return m } // floored
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }

// Pack a list of byte integers into a raw byte string.
// local
func xaR4xBytes(bs any, acc any) any {
	if (bs == nil) {
		return bytesConcat(reverse(acc))
	} else {
		return xaR4xBytes(alTail(bs), alCons(bytesByte(alHead(bs)), acc))
	}
}

// Emit raw x86-64 machine-code bytes onto an `xa-asm` accumulator.
// local
func xaR4xRaw(acc any, bs any) any {
	return xaAsm(acc, ascii(xaR4xBytes(bs, nil)))
}

// Store a list of 32-bit words to `[rsp + off]` using scratch GPR `tmp`.
// local
func xaR4xSt32s(acc any, tmp any, off any, ws any) any {
	if (ws == nil) {
		return acc
	} else {
		return xaR4xSt32s(xaAsm(acc, movRi(tmp, alHead(ws)), movMr32(4, off, tmp)), tmp, (off + 4), alTail(ws))
	}
}

// Materialize a 128-bit constant on `[rsp + off]` and load into `xmm` (legacy SSE movdqu).
// local
func xaR4xLd128(acc any, xmm any, tmp any, off any, ws any) any {
	return xaAsm(xaR4xSt32s(acc, tmp, off, ws), movdquXm(xmm, 4, off))
}

// Compute optional REX prefix (0 if unneeded) for (reg, rm).
// local
func xaR4xRex(reg any, rm any) any {
	r := func() any { if (reg >= 8) { return 4 }; return 0 }()
	b := func() any { if (rm >= 8) { return 1 }; return 0 }()
	if ((r == 0) && (b == 0)) {
		return 0
	} else {
		return (64 + r + b)
	}
}

// Compute reg-reg ModRM byte.
// local
func xaR4xMrm(reg any, rm any) any {
	return (192 + (alMod(reg, 8) * 8) + alMod(rm, 8))
}

// Emit legacy `66 [REX] 0F opc dst, src`.
// local
func xaR4xSse2(acc any, opc any, dst any, src any) any {
	rex := xaR4xRex(dst, src)
	m := xaR4xMrm(dst, src)
	return xaR4xRaw(
		acc,
		func() any { if (rex == 0) { return []any{102, 15, opc, m} }; return []any{102, rex, 15, opc, m} }(),
	)
}

// Emit legacy `66 [REX] 0F 38 opc dst, src` (e.g. pshufb = 0).
// local
func xaR4xSse38(acc any, opc any, dst any, src any) any {
	rex := xaR4xRex(dst, src)
	m := xaR4xMrm(dst, src)
	return xaR4xRaw(
		acc,
		func() any { if (rex == 0) { return []any{102, 15, 56, opc, m} }; return []any{102, rex, 15, 56, opc, m} }(),
	)
}

// Emit legacy `66 [REX.B] 0F opc /ext dst, imm8`.
// local
func xaR4xSseImm(acc any, opc any, ext any, dst any, imm any) any {
	rex := xaR4xRex(0, dst)
	m := xaR4xMrm(ext, dst)
	return xaR4xRaw(
		acc,
		func() any { if (rex == 0) { return []any{102, 15, opc, m, imm} }; return []any{102, rex, 15, opc, m, imm} }(),
	)
}

// Emit 3-byte VEX reg-reg instruction (`pp=66` by default; `imm < 0` omits imm8).
// local
func xaR4xVex(acc any, mmmmm any, w any, l any, vvvv any, opc any, reg any, rm any, imm any) any {
	rInv := func() any { if (reg >= 8) { return 0 }; return 128 }()
	bInv := func() any { if (rm >= 8) { return 0 }; return 32 }()
	b1 := (rInv + 64 + bInv + mmmmm)
	b2 := ((w * 128) + ((15 - vvvv) * 8) + (l * 4) + 1)
	m := xaR4xMrm(reg, rm)
	return xaR4xRaw(
		acc,
		func() any { if (imm < 0) { return []any{196, b1, b2, opc, m} }; return []any{196, b1, b2, opc, m, imm} }(),
	)
}

// Emit 3-byte VEX `vmovdqu` load/store for XMM (`L=0, pp=F3(2)`) at `[base + disp8]` (base != rsp/r12).
// local
func xaR4xVxmmMem(acc any, storeP any, xmm any, base any, disp any) any {
	rInv := func() any { if (xmm >= 8) { return 0 }; return 128 }()
	bInv := func() any { if (base >= 8) { return 0 }; return 32 }()
	b1 := (rInv + 64 + bInv + 1)
	b2 := (120 + 2)
	opc := func() any { if alTruthy(storeP) { return 127 }; return 111 }()
	d := alMod((disp + 256), 256)
	if (alMod(base, 8) == 4) {
		return xaR4xRaw(acc, []any{196, b1, b2, opc, (64 + (alMod(xmm, 8) * 8) + 4), 36, d})
	} else {
		return xaR4xRaw(acc, []any{196, b1, b2, opc, (64 + (alMod(xmm, 8) * 8) + alMod(base, 8)), d})
	}
}

// Emit VEX `vmovd xmm, [base]` (0F 6E, pp=66, L=0, W=0, base != rsp/rbp/r12/r13).
// local
func xaR4xVmovdXm(acc any, xmm any, base any) any {
	rInv := func() any { if (xmm >= 8) { return 0 }; return 128 }()
	bInv := func() any { if (base >= 8) { return 0 }; return 32 }()
	b1 := (rInv + 64 + bInv + 1)
	return xaR4xRaw(acc, []any{196, b1, 121, 110, ((alMod(xmm, 8) * 8) + alMod(base, 8))})
}

// Emit VEX `vmovq xmm, [base]` (F3 0F 7E, L=0, W=0, base != rsp/rbp/r12/r13).
// local
func xaR4xVmovqXm(acc any, xmm any, base any) any {
	rInv := func() any { if (xmm >= 8) { return 0 }; return 128 }()
	bInv := func() any { if (base >= 8) { return 0 }; return 32 }()
	b1 := (rInv + 64 + bInv + 1)
	return xaR4xRaw(acc, []any{196, b1, 122, 126, ((alMod(xmm, 8) * 8) + alMod(base, 8))})
}

// Emit VEX `vmovq xmm, r64` (`66 W=1 0F 6E`).
// local
func xaR4xVmovqXr(acc any, xmm any, r64 any) any {
	return xaR4xVex(acc, 1, 1, 0, 0, 110, xmm, r64, -1)
}

// Emit VEX `vmovq [base], xmm` (`66 0F D6`, L=0, base != rsp/rbp/r12/r13).
// local
func xaR4xVmovqMx(acc any, base any, xmm any) any {
	rInv := func() any { if (xmm >= 8) { return 0 }; return 128 }()
	bInv := func() any { if (base >= 8) { return 0 }; return 32 }()
	b1 := (rInv + 64 + bInv + 1)
	return xaR4xRaw(acc, []any{196, b1, 121, 214, ((alMod(xmm, 8) * 8) + alMod(base, 8))})
}

// Emit legacy `movq xmm, [base]` (`F3 [REX] 0F 7E`, base != rsp/rbp/r12/r13).
// local
func xaR4xMovqXm(acc any, xmm any, base any) any {
	rex := xaR4xRex(xmm, base)
	m := ((alMod(xmm, 8) * 8) + alMod(base, 8))
	return xaR4xRaw(
		acc,
		func() any { if (rex == 0) { return []any{243, 15, 126, m} }; return []any{243, rex, 15, 126, m} }(),
	)
}

// Emit legacy `movq [base], xmm` (`66 [REX] 0F D6`, base != rsp/rbp/r12/r13).
// local
func xaR4xMovqMx(acc any, base any, xmm any) any {
	rex := xaR4xRex(xmm, base)
	m := ((alMod(xmm, 8) * 8) + alMod(base, 8))
	return xaR4xRaw(
		acc,
		func() any { if (rex == 0) { return []any{102, 15, 214, m} }; return []any{102, rex, 15, 214, m} }(),
	)
}

// Emit one AVX2 byte-op loop (32B/iter) for `op` at label `lbl`: r6=dst, r2=a, r1=b, r8=cnt32 > 0.
// local
func xaR4xByteOpAvxArm(acc any, lbl any, op any) any {
	a0 := xaAsm(acc, label(lbl), vmovdquYm(0, 2, 0), vmovdquYm(1, 1, 0))
	a1 := func() any {
		if (op == 0) {
			return xaR4xVex(a0, 1, 0, 1, 0, 252, 0, 1, -1)
		} else if (op == 1) {
			return xaR4xVex(a0, 1, 0, 1, 0, 248, 0, 1, -1)
		} else if (op == 2) {
			b0 := xaR4xVex(a0, 1, 0, 1, 0, 224, 2, 1, -1)
			b1 := xaR4xVex(b0, 1, 0, 1, 0, 239, 0, 1, -1)
			b2 := xaR4xVex(b1, 1, 0, 1, 0, 219, 0, 3, -1)
			return xaR4xVex(b2, 1, 0, 1, 2, 248, 0, 0, -1)
		} else if (op == 3) {
			b0 := xaR4xVex(a0, 1, 0, 1, 0, 216, 2, 1, -1)
			b1 := xaR4xVex(b0, 1, 0, 1, 1, 216, 1, 0, -1)
			return xaR4xVex(b1, 1, 0, 1, 2, 235, 0, 1, -1)
		} else if (op == 4) {
			return xaR4xVex(a0, 1, 0, 1, 0, 218, 0, 1, -1)
		} else {
			return xaR4xVex(a0, 1, 0, 1, 0, 222, 0, 1, -1)
		}
	}()
	return xaAsm(
		a1,
		vmovdquMy(6, 0, 0),
		addRi(6, 32),
		addRi(2, 32),
		addRi(1, 32),
		subRi(8, 32),
		jcc("ne", lbl),
		vzeroupper(),
		jmp(29),
	)
}

// Emit one SSE2 byte-op loop (16B/iter) for `op` at label `lbl`: r6=dst, r2=a, r1=b, r8=cnt16 > 0.
// local
func xaR4xByteOpSseArm(acc any, lbl any, op any) any {
	a0 := xaAsm(acc, label(lbl), movdquXm(0, 2, 0), movdquXm(1, 1, 0))
	a1 := func() any {
		if (op == 0) {
			return xaR4xSse2(a0, 252, 0, 1)
		} else if (op == 1) {
			return xaR4xSse2(a0, 248, 0, 1)
		} else if (op == 2) {
			b0 := xaAsm(a0, movdqaXx(2, 0))
			b1 := xaR4xSse2(b0, 224, 2, 1)
			b2 := xaR4xSse2(xaR4xSse2(b1, 239, 0, 1), 219, 0, 3)
			return xaAsm(xaR4xSse2(b2, 248, 2, 0), movdqaXx(0, 2))
		} else if (op == 3) {
			b0 := xaAsm(a0, movdqaXx(2, 0))
			b1 := xaR4xSse2(b0, 216, 2, 1)
			b2 := xaR4xSse2(b1, 216, 1, 0)
			return xaAsm(xaR4xSse2(b2, 235, 2, 1), movdqaXx(0, 2))
		} else if (op == 4) {
			return xaR4xSse2(a0, 218, 0, 1)
		} else {
			return xaR4xSse2(a0, 222, 0, 1)
		}
	}()
	return xaAsm(
		a1,
		movdquMx(6, 0, 0),
		addRi(6, 16),
		addRi(2, 16),
		addRi(1, 16),
		subRi(8, 16),
		jcc("ne", lbl),
		jmp(29),
	)
}

// Emit `rt_r4_byte_op_hw(rdi=op, rsi=dst, rdx=a, rcx=b, r8=cnt, r9=mode) -> rax=0`.
// local
func xaR4xByteOpIr() any {
	a0 := xaAsm(
		nil,
		label("rt_r4_byte_op_hw"),
		subRi(4, 24),
		cmpRi(9, 2),
		jcc("ne", 10),
		movRi(0, 16843009),
	)
	a1 := xaR4xVex(xaR4xVmovqXr(a0, 3, 0), 2, 0, 1, 0, 88, 3, 3, -1)
	a2 := xaAsm(
		a1,
		cmpRi(7, 0),
		jcc("e", 1),
		cmpRi(7, 1),
		jcc("e", 2),
		cmpRi(7, 2),
		jcc("e", 3),
		cmpRi(7, 3),
		jcc("e", 4),
		cmpRi(7, 4),
		jcc("e", 5),
		jmp(6),
	)
	a3 := xaR4xByteOpAvxArm(
		xaR4xByteOpAvxArm(
			xaR4xByteOpAvxArm(
				xaR4xByteOpAvxArm(xaR4xByteOpAvxArm(xaR4xByteOpAvxArm(a2, 1, 0), 2, 1), 3, 2),
				4,
				3,
			),
			5,
			4,
		),
		6,
		5,
	)
	a4 := xaR4xLd128(xaAsm(a3, label(10)), 3, 0, 0, []any{16843009, 16843009, 16843009, 16843009})
	a5 := xaAsm(
		a4,
		cmpRi(7, 0),
		jcc("e", 11),
		cmpRi(7, 1),
		jcc("e", 12),
		cmpRi(7, 2),
		jcc("e", 13),
		cmpRi(7, 3),
		jcc("e", 14),
		cmpRi(7, 4),
		jcc("e", 15),
		jmp(16),
	)
	a6 := xaR4xByteOpSseArm(
		xaR4xByteOpSseArm(
			xaR4xByteOpSseArm(
				xaR4xByteOpSseArm(xaR4xByteOpSseArm(xaR4xByteOpSseArm(a5, 11, 0), 12, 1), 13, 2),
				14,
				3,
			),
			15,
			4,
		),
		16,
		5,
	)
	return reverse(xaAsm(a6, label(29), xorRr(0, 0), addRi(4, 24), ret()))
}

// Emit `rt_r4_swizzle4_hw(rdi=dst, rsi=src, rdx=perm, rcx=cnt_px, r8=mode) -> rax=0`.
// Builds 16B shuffle + OR-0xff masks on `[rsp..rsp+31]`, then runs AVX2 8px/iter or SSSE3 4px/iter.
// local
func xaR4xSwizzle4Ir() any {
	a0 := xaAsm(
		nil,
		label("rt_r4_swizzle4_hw"),
		subRi(4, 56),
		xorRr(9, 9),
		label(1),
		movRr(10, 9),
		andRi(10, 3),
		movRr(11, 10),
		addRr(11, 11),
		addRr(11, 10),
		movRr(0, 2),
		movRr(1, 1),
		movMr(4, 32, 1),
		movRr(1, 11),
		shrRcl(0),
		andRi(0, 7),
		movRm(1, 4, 32),
		movRr(10, 9),
		andRi(10, -4),
		cmpRi(0, 4),
		jcc("ge", 2),
		addRr(0, 10),
		movMr8(4, 0, 0),
		xorRr(0, 0),
		movMr8(4, 16, 0),
		jmp(3),
		label(2),
		movRi(10, 128),
		movMr8(4, 0, 10),
		cmpRi(0, 5),
		movRi(10, 0),
		movRi(11, 255),
		cmovcc("e", 10, 11),
		movMr8(4, 16, 10),
		label(3),
		addRi(4, 1),
		addRi(9, 1),
		cmpRi(9, 16),
		jcc("b", 1),
		subRi(4, 16),
		cmpRi(8, 2),
		jcc("ne", 5),
	)
	a1 := xaR4xVxmmMem(xaR4xVxmmMem(a0, nil, 1, 4, 0), nil, 2, 4, 16)
	a2 := xaR4xVex(xaR4xVex(a1, 3, 0, 1, 1, 56, 1, 1, 1), 3, 0, 1, 2, 56, 2, 2, 1)
	a3 := xaAsm(a2, label(4), vmovdquYm(0, 6, 0))
	a4 := xaR4xVex(xaR4xVex(a3, 2, 0, 1, 0, 0, 0, 1, -1), 1, 0, 1, 0, 235, 0, 2, -1)
	a5 := xaAsm(
		a4,
		vmovdquMy(7, 0, 0),
		addRi(7, 32),
		addRi(6, 32),
		subRi(1, 8),
		jcc("ne", 4),
		vzeroupper(),
		jmp(9),
		label(5),
		movdquXm(1, 4, 0),
		movdquXm(2, 4, 16),
		label(6),
		movdquXm(0, 6, 0),
	)
	a6 := xaR4xSse2(xaR4xSse38(a5, 0, 0, 1), 235, 0, 2)
	return reverse(
		xaAsm(
			a6,
			movdquMx(7, 0, 0),
			addRi(7, 16),
			addRi(6, 16),
			subRi(1, 4),
			jcc("ne", 6),
			label(9),
			xorRr(0, 0),
			addRi(4, 56),
			ret(),
		),
	)
}

// Emit `rt_r4_deinterleave_hw(rdi=dst, rsi=dstr, rdx=src, rcx=ch, r8=cnt16, r9=mode) -> rax=0`.
// SSSE3 16 pixels/iter for ch in {2, 3, 4} (dst planes at rdi + c*rsi).
// local
func xaR4xDeinterleaveIr() any {
	a0 := xaAsm(
		nil,
		label("rt_r4_deinterleave_hw"),
		subRi(4, 104),
		movRr(10, 7),
		addRr(10, 6),
		movRr(11, 10),
		addRr(11, 6),
		movRr(9, 11),
		addRr(9, 6),
		cmpRi(1, 2),
		jcc("e", 1),
		cmpRi(1, 4),
		jcc("e", 4),
		jmp(7),
	)
	a1 := xaR4xLd128(xaAsm(a0, label(1)), 5, 0, 0, []any{100925952, 235670024, 117768961, 252513033})
	a2 := xaAsm(a1, label(2), movdquXm(0, 2, 0), movdquXm(1, 2, 16))
	a3 := xaR4xSse38(xaR4xSse38(a2, 0, 0, 5), 0, 1, 5)
	a4 := xaR4xSse2(xaR4xSse2(xaAsm(a3, movdqaXx(2, 0)), 108, 0, 1), 109, 2, 1)
	a5 := xaAsm(
		a4,
		movdquMx(7, 0, 0),
		movdquMx(10, 0, 2),
		addRi(7, 16),
		addRi(10, 16),
		addRi(2, 32),
		subRi(8, 16),
		jcc("ne", 2),
		jmp(9),
	)
	a6 := xaR4xLd128(xaAsm(a5, label(4)), 5, 0, 0, []any{201851904, 218694913, 235537922, 252380931})
	a7 := xaAsm(
		a6,
		label(5),
		movdquXm(0, 2, 0),
		movdquXm(1, 2, 16),
		movdquXm(2, 2, 32),
		movdquXm(3, 2, 48),
	)
	a8 := xaR4xSse38(xaR4xSse38(xaR4xSse38(xaR4xSse38(a7, 0, 0, 5), 0, 1, 5), 0, 2, 5), 0, 3, 5)
	a9 := xaR4xSse2(xaR4xSse2(xaAsm(a8, movdqaXx(4, 0), movdqaXx(6, 2)), 98, 0, 1), 106, 4, 1)
	aa := xaR4xSse2(xaR4xSse2(a9, 98, 2, 3), 106, 6, 3)
	ab := xaR4xSse2(xaR4xSse2(xaAsm(aa, movdqaXx(1, 0), movdqaXx(3, 4)), 108, 0, 2), 109, 1, 2)
	ac := xaR4xSse2(xaR4xSse2(ab, 108, 4, 6), 109, 3, 6)
	ad := xaAsm(
		ac,
		movdquMx(7, 0, 0),
		movdquMx(10, 0, 1),
		movdquMx(11, 0, 4),
		movdquMx(9, 0, 3),
		addRi(7, 16),
		addRi(10, 16),
		addRi(11, 16),
		addRi(9, 16),
		addRi(2, 64),
		subRi(8, 16),
		jcc("ne", 5),
		jmp(9),
	)
	am := xaAsm(
		ad,
		label(7),
		label(8),
		xorRr(0, 0),
		label(6),
		movzxRm8(1, 2, 0),
		movMr8(7, 0, 1),
		movzxRm8(1, 2, 1),
		movMr8(10, 0, 1),
		movzxRm8(1, 2, 2),
		movMr8(11, 0, 1),
		addRi(2, 3),
		addRi(7, 1),
		addRi(10, 1),
		addRi(11, 1),
		addRi(0, 1),
		cmpRi(0, 16),
		jcc("b", 6),
		subRi(8, 16),
		jcc("ne", 8),
	)
	return reverse(xaAsm(am, label(9), xorRr(0, 0), addRi(4, 104), ret()))
}

// Emit `rt_r4_interleave_hw(rdi=dst, rsi=src, rdx=sstr, rcx=ch, r8=cnt16, r9=mode) -> rax=0`.
// SSSE3 16 pixels/iter for ch in {2, 3, 4} (src planes at rsi + c*rdx).
// local
func xaR4xInterleaveIr() any {
	a0 := xaAsm(
		nil,
		label("rt_r4_interleave_hw"),
		movRr(10, 6),
		addRr(10, 2),
		movRr(11, 10),
		addRr(11, 2),
		movRr(9, 11),
		addRr(9, 2),
		cmpRi(1, 2),
		jcc("e", 1),
		cmpRi(1, 4),
		jcc("e", 4),
		jmp(7),
	)
	a1 := xaAsm(a0, label(1), movdquXm(0, 6, 0), movdquXm(1, 10, 0), movdqaXx(2, 0))
	a2 := xaR4xSse2(xaR4xSse2(a1, 96, 0, 1), 104, 2, 1)
	a3 := xaAsm(
		a2,
		movdquMx(7, 0, 0),
		movdquMx(7, 16, 2),
		addRi(7, 32),
		addRi(6, 16),
		addRi(10, 16),
		subRi(8, 16),
		jcc("ne", 1),
		jmp(9),
	)
	a4 := xaAsm(
		a3,
		label(4),
		movdquXm(0, 6, 0),
		movdquXm(1, 10, 0),
		movdquXm(2, 11, 0),
		movdquXm(3, 9, 0),
		movdqaXx(4, 0),
		movdqaXx(5, 2),
	)
	a5 := xaR4xSse2(xaR4xSse2(xaR4xSse2(xaR4xSse2(a4, 96, 0, 1), 104, 4, 1), 96, 2, 3), 104, 5, 3)
	a6 := xaR4xSse2(xaR4xSse2(xaAsm(a5, movdqaXx(1, 0), movdqaXx(3, 4)), 97, 0, 2), 105, 1, 2)
	a7 := xaR4xSse2(xaR4xSse2(a6, 97, 4, 5), 105, 3, 5)
	a8 := xaAsm(
		a7,
		movdquMx(7, 0, 0),
		movdquMx(7, 16, 1),
		movdquMx(7, 32, 4),
		movdquMx(7, 48, 3),
		addRi(7, 64),
		addRi(6, 16),
		addRi(10, 16),
		addRi(11, 16),
		addRi(9, 16),
		subRi(8, 16),
		jcc("ne", 4),
		jmp(9),
	)
	a9 := xaAsm(
		a8,
		label(7),
		xorRr(0, 0),
		label(6),
		movzxRm8(1, 6, 0),
		movMr8(7, 0, 1),
		movzxRm8(1, 10, 0),
		movMr8(7, 1, 1),
		movzxRm8(1, 11, 0),
		movMr8(7, 2, 1),
		addRi(7, 3),
		addRi(6, 1),
		addRi(10, 1),
		addRi(11, 1),
		addRi(0, 1),
		cmpRi(0, 16),
		jcc("b", 6),
		subRi(8, 16),
		jcc("ne", 7),
	)
	return reverse(xaAsm(a9, label(9), xorRr(0, 0), ret()))
}

// Emit VEX lane-loader for `rt_r4_macc_u8_hw` AVX2 path: loads 16 u8s from `[r11]` with stride `r10` into `xmm2`,
// using masks in `xmm6` (even), `xmm7` (dup-even), `xmm8` (stride-4) and clobbering `rax, xmm3, xmm4, xmm5`.
// local
func xaR4xMaccLoadAvx(acc any) any {
	a0 := xaAsm(
		acc,
		cmpRi(10, 1),
		jcc("e", 11),
		cmpRi(10, -4),
		jcc("e", 12),
		cmpRi(10, -2),
		jcc("e", 13),
		cmpRi(10, 0),
		jcc("e", 14),
		cmpRi(10, 2),
		jcc("e", 15),
		cmpRi(10, 4),
		jcc("e", 16),
		jmp(17),
	)
	a1 := xaAsm(xaR4xVxmmMem(xaAsm(a0, label(11)), nil, 2, 11, 0), addRi(11, 16), jmp(18))
	a2 := xaAsm(
		xaR4xVex(xaR4xVxmmMem(xaAsm(a1, label(12)), nil, 2, 11, 0), 2, 0, 0, 2, 0, 2, 7, -1),
		addRi(11, 16),
		jmp(18),
	)
	a3 := xaAsm(
		xaR4xVex(xaR4xVmovqXm(xaAsm(a2, label(13)), 2, 11), 1, 0, 0, 2, 96, 2, 2, -1),
		addRi(11, 8),
		jmp(18),
	)
	a4 := xaAsm(
		xaR4xVex(
			xaR4xVmovqXr(xaAsm(a3, label(14), movzxRm8(0, 11, 0)), 2, 0),
			2,
			0,
			0,
			0,
			120,
			2,
			2,
			-1,
		),
		jmp(18),
	)
	a5 := xaR4xVex(
		xaR4xVex(
			xaR4xVxmmMem(xaR4xVxmmMem(xaAsm(a4, label(15)), nil, 2, 11, 0), nil, 3, 11, 16),
			2,
			0,
			0,
			2,
			0,
			2,
			6,
			-1,
		),
		2,
		0,
		0,
		3,
		0,
		3,
		6,
		-1,
	)
	a6 := xaAsm(xaR4xVex(a5, 1, 0, 0, 2, 108, 2, 3, -1), addRi(11, 32), jmp(18))
	a7 := xaR4xVxmmMem(
		xaR4xVxmmMem(
			xaR4xVxmmMem(xaR4xVxmmMem(xaAsm(a6, label(16)), nil, 2, 11, 0), nil, 3, 11, 16),
			nil,
			4,
			11,
			32,
		),
		nil,
		5,
		11,
		48,
	)
	a8 := xaR4xVex(
		xaR4xVex(
			xaR4xVex(xaR4xVex(a7, 2, 0, 0, 2, 0, 2, 8, -1), 2, 0, 0, 3, 0, 3, 8, -1),
			2,
			0,
			0,
			4,
			0,
			4,
			8,
			-1,
		),
		2,
		0,
		0,
		5,
		0,
		5,
		8,
		-1,
	)
	a9 := xaAsm(
		xaR4xVex(
			xaR4xVex(xaR4xVex(a8, 1, 0, 0, 2, 98, 2, 3, -1), 1, 0, 0, 4, 98, 4, 5, -1),
			1,
			0,
			0,
			2,
			108,
			2,
			4,
			-1,
		),
		addRi(11, 64),
		jmp(18),
	)
	aa := xaAsm(
		a9,
		label(17),
		xorRr(0, 0),
		label(19),
		movzxRm8(3, 11, 0),
		movMr8(4, 64, 3),
		addRi(4, 1),
		addRi(11, 3),
		addRi(0, 1),
		cmpRi(0, 16),
		jcc("b", 19),
		subRi(4, 16),
	)
	return xaAsm(xaR4xVxmmMem(aa, nil, 2, 4, 64), label(18))
}

// Emit one contiguous stride-1 lane accumulation for `rt_r4_macc_u8_hw` AVX2 fast path (16 u8s from [preg] * cymm).
// local
func xaR4xMaccSt1Lane(acc any, preg any, cymm any) any {
	a0 := xaAsm(xaR4xVxmmMem(acc, nil, 2, preg, 0), addRi(preg, 16))
	a1 := xaR4xVex(
		xaR4xVex(xaR4xVex(a0, 2, 0, 1, 0, 49, 3, 2, -1), 2, 0, 1, 3, 64, 3, cymm, -1),
		1,
		0,
		1,
		0,
		254,
		0,
		3,
		-1,
	)
	return xaR4xVex(
		xaR4xVex(
			xaR4xVex(xaR4xVex(a1, 1, 0, 0, 4, 115, 3, 2, 8), 2, 0, 1, 0, 49, 4, 4, -1),
			2,
			0,
			1,
			4,
			64,
			4,
			cymm,
			-1,
		),
		1,
		0,
		1,
		1,
		254,
		1,
		4,
		-1,
	)
}

// Emit register-resident all-stride-1 AVX2 fast path for `rt_r4_macc_u8_hw` (nl in 2..4, zero stack/branch loop).
// Guards ptrs[2..3]/spec[32..40] loads behind nl>=3 and nl==4 so callers need only provide active lane slots.
// local
func xaR4xMaccAvxSt1(acc any) any {
	a0 := xaAsm(
		acc,
		movRm(3, 2, 0),
		cmpRi(3, 2),
		jcc("b", 34),
		cmpRi(3, 4),
		jcc("a", 34),
		movRm(0, 2, 48),
		cmpRi(0, 1),
		jcc("ne", 34),
		movRm(0, 2, 56),
		cmpRi(0, 1),
		jcc("ne", 34),
		cmpRi(3, 3),
		jcc("b", 35),
		movRm(0, 2, 64),
		cmpRi(0, 1),
		jcc("ne", 34),
		cmpRi(3, 4),
		jcc("b", 35),
		movRm(0, 2, 72),
		cmpRi(0, 1),
		jcc("ne", 34),
		label(35),
		movRm(8, 6, 0),
		movRm(9, 6, 8),
	)
	a1 := xaR4xVex(xaR4xVmovqXr(xaAsm(a0, movRm(0, 2, 16)), 11, 0), 2, 0, 1, 0, 88, 11, 11, -1)
	a2 := xaR4xVex(xaR4xVmovqXr(xaAsm(a1, movRm(0, 2, 24)), 12, 0), 2, 0, 1, 0, 88, 12, 12, -1)
	a3 := xaR4xVex(
		xaR4xVmovqXr(xaAsm(a2, cmpRi(3, 3), jcc("b", 31), movRm(10, 6, 16), movRm(0, 2, 32)), 13, 0),
		2,
		0,
		1,
		0,
		88,
		13,
		13,
		-1,
	)
	a4 := xaR4xVex(
		xaR4xVmovqXr(xaAsm(a3, cmpRi(3, 4), jcc("b", 31), movRm(11, 6, 24), movRm(0, 2, 40)), 14, 0),
		2,
		0,
		1,
		0,
		88,
		14,
		14,
		-1,
	)
	a5 := xaR4xVex(xaR4xVex(xaAsm(a4, label(31)), 1, 0, 1, 0, 111, 0, 9, -1), 1, 0, 1, 0, 111, 1, 9, -1)
	a6 := xaR4xMaccSt1Lane(xaR4xMaccSt1Lane(a5, 8, 11), 9, 12)
	a7 := xaR4xMaccSt1Lane(xaAsm(a6, cmpRi(3, 2), jcc("e", 33)), 10, 13)
	a8 := xaR4xMaccSt1Lane(xaAsm(a7, cmpRi(3, 3), jcc("e", 33)), 11, 14)
	a9 := xaR4xVex(
		xaR4xVex(
			xaR4xVex(
				xaR4xVex(
					xaR4xVex(xaR4xVex(xaAsm(a8, label(33)), 1, 0, 1, 0, 226, 0, 10, -1), 1, 0, 1, 1, 226, 1, 10, -1),
					1,
					0,
					1,
					0,
					107,
					0,
					1,
					-1,
				),
				3,
				1,
				1,
				0,
				0,
				0,
				0,
				216,
			),
			1,
			0,
			1,
			0,
			103,
			0,
			0,
			-1,
		),
		3,
		1,
		1,
		0,
		0,
		0,
		0,
		216,
	)
	return xaAsm(
		xaR4xVxmmMem(a9, true, 0, 7, 0),
		addRi(7, 16),
		subRi(1, 16),
		jcc("ne", 31),
		vzeroupper(),
		jmp(29),
		label(34),
	)
}

// Emit `rt_r4_macc_u8_hw(rdi=dst, rsi=ptrs, rdx=spec, rcx=cnt16, r8=mode) -> rax=0`.
// AVX2 (mode==2): unified 32-bit `vpmulld` handling all |c_k| <= 65535 at 16 B/iter (plus stride-1 fast path).
// SSSE3 (mode==1): narrow |c_k| <= 32767 via 16-bit `pmaddwd` at 8 B/iter (looped 2x = 16 B/iter).
// local
func xaR4xMaccAvxBody(acc any) any {
	a3 := xaR4xVmovqXr(
		xaAsm(
			xaR4xVex(xaR4xVmovqXr(xaAsm(acc, movRm(0, 2, 80)), 9, 0), 2, 0, 1, 0, 88, 9, 9, -1),
			movRm(0, 2, 88),
		),
		10,
		0,
	)
	as := xaR4xMaccAvxSt1(a3)
	a0 := xaR4xSt32s(
		xaR4xSt32s(
			xaR4xSt32s(as, 0, 0, []any{100925952, 235670024, -2139062144, -2139062144}),
			0,
			16,
			[]any{33685504, 101057540, 168429576, 235801612},
		),
		0,
		32,
		[]any{201851904, -2139062144, -2139062144, -2139062144},
	)
	a1 := xaR4xVxmmMem(xaR4xVxmmMem(xaR4xVxmmMem(a0, nil, 6, 4, 0), nil, 7, 4, 16), nil, 8, 4, 32)
	a4 := xaAsm(
		xaR4xVex(
			xaR4xVex(
				xaAsm(
					a1,
					movRm(0, 6, 0),
					movMr(4, 80, 0),
					movRm(0, 6, 8),
					movMr(4, 88, 0),
					movRm(0, 6, 16),
					movMr(4, 96, 0),
					movRm(0, 6, 24),
					movMr(4, 104, 0),
					label(1),
				),
				1,
				0,
				1,
				0,
				111,
				0,
				9,
				-1,
			),
			1,
			0,
			1,
			0,
			111,
			1,
			9,
			-1,
		),
		xorRr(9, 9),
		label(2),
		movRr(0, 9),
		shlRi(0, 3),
		addRr(0, 4),
		movRm(11, 0, 80),
		movRr(0, 9),
		shlRi(0, 3),
		addRr(0, 2),
		movRm(10, 0, 48),
	)
	a5 := xaR4xMaccLoadAvx(a4)
	a6 := xaAsm(
		a5,
		movRr(0, 9),
		shlRi(0, 3),
		addRr(0, 4),
		movMr(0, 80, 11),
		movRr(0, 9),
		shlRi(0, 3),
		addRr(0, 2),
		movRm(0, 0, 16),
	)
	a7 := xaR4xVex(xaR4xVmovqXr(a6, 5, 0), 2, 0, 1, 0, 88, 5, 5, -1)
	a8 := xaR4xVex(
		xaR4xVex(xaR4xVex(a7, 2, 0, 1, 0, 49, 3, 2, -1), 2, 0, 1, 3, 64, 3, 5, -1),
		1,
		0,
		1,
		0,
		254,
		0,
		3,
		-1,
	)
	a9 := xaR4xVex(
		xaR4xVex(
			xaR4xVex(xaR4xVex(a8, 1, 0, 0, 4, 115, 3, 2, 8), 2, 0, 1, 0, 49, 4, 4, -1),
			2,
			0,
			1,
			4,
			64,
			4,
			5,
			-1,
		),
		1,
		0,
		1,
		1,
		254,
		1,
		4,
		-1,
	)
	aa := xaAsm(a9, addRi(9, 1), movRm(0, 2, 0), cmpRr(9, 0), jcc("b", 2))
	ab := xaR4xVex(
		xaR4xVex(
			xaR4xVex(
				xaR4xVex(
					xaR4xVex(xaR4xVex(aa, 1, 0, 1, 0, 226, 0, 10, -1), 1, 0, 1, 1, 226, 1, 10, -1),
					1,
					0,
					1,
					0,
					107,
					0,
					1,
					-1,
				),
				3,
				1,
				1,
				0,
				0,
				0,
				0,
				216,
			),
			1,
			0,
			1,
			0,
			103,
			0,
			0,
			-1,
		),
		3,
		1,
		1,
		0,
		0,
		0,
		0,
		216,
	)
	return xaAsm(
		xaR4xVxmmMem(ab, true, 0, 7, 0),
		addRi(7, 16),
		subRi(1, 16),
		jcc("ne", 1),
		vzeroupper(),
		jmp(29),
	)
}

// Emit SSSE3 narrow-coeff body for `rt_r4_macc_u8_hw` (mode==1, |c_k| <= 32767, 16 B/iter via 2x8B pmaddwd).
// local
func xaR4xMaccSseBody(acc any) any {
	a0 := xaAsm(
		acc,
		label(20),
		movRm(0, 6, 0),
		movMr(4, 80, 0),
		movRm(0, 6, 8),
		movMr(4, 88, 0),
		movRm(0, 6, 16),
		movMr(4, 96, 0),
		movRm(0, 6, 24),
		movMr(4, 104, 0),
		movRm(0, 2, 80),
		movqXr(9, 0),
		pshufdXxi(9, 9, 0),
		movRm(0, 2, 88),
		movqXr(10, 0),
		pxorXx(11, 11),
		label(21),
		movdqaXx(0, 9),
		movdqaXx(1, 9),
		xorRr(9, 9),
		label(22),
		movRr(0, 9),
		shlRi(0, 3),
		addRr(0, 4),
		movRm(11, 0, 80),
		movRr(0, 9),
		shlRi(0, 3),
		addRr(0, 2),
		movRm(10, 0, 48),
		xorRr(0, 0),
		label(23),
		cmpRi(10, 0),
		jcc("e", 24),
		cmpRi(10, 0),
		jcc("g", 25),
		movRr(3, 0),
		shrRi(3, 1),
		cmpRi(10, -4),
		jcc("ne", 26),
		addRr(3, 3),
		jmp(26),
		label(24),
		xorRr(3, 3),
		jmp(26),
		label(25),
		movRr(3, 0),
		imulRr(3, 10),
		label(26),
		addRr(3, 11),
		movzxRm8(3, 3, 0),
		movMr8(4, 64, 3),
		addRi(4, 1),
		addRi(0, 1),
		cmpRi(0, 8),
		jcc("b", 23),
		subRi(4, 8),
		cmpRi(10, 0),
		jcc("e", 27),
		cmpRi(10, 0),
		jcc("g", 28),
		movRi(3, 4),
		cmpRi(10, -4),
		jcc("ne", 30),
		movRi(3, 8),
		label(30),
		addRr(11, 3),
		jmp(27),
		label(28),
		movRr(3, 10),
		shlRi(3, 3),
		addRr(11, 3),
		label(27),
		movRr(0, 9),
		shlRi(0, 3),
		addRr(0, 4),
		movMr(0, 80, 11),
		movRr(0, 9),
		shlRi(0, 3),
		addRr(0, 2),
		movRm(0, 0, 16),
		andRi(0, 65535),
		movqXr(5, 0),
		pshufdXxi(5, 5, 0),
	)
	a2 := xaR4xSse2(xaAsm(a0, movdquXm(2, 4, 64)), 96, 2, 11)
	a3 := xaR4xSse2(xaR4xSse2(xaR4xSse2(xaAsm(a2, movdqaXx(3, 2)), 97, 3, 11), 245, 3, 5), 254, 0, 3)
	a4 := xaR4xSse2(xaR4xSse2(xaR4xSse2(a3, 105, 2, 11), 245, 2, 5), 254, 1, 2)
	a5 := xaAsm(a4, addRi(9, 1), movRm(0, 2, 0), cmpRr(9, 0), jcc("b", 22))
	a6 := xaR4xSse2(xaR4xSse2(xaR4xSse2(xaR4xSse2(a5, 226, 0, 10), 226, 1, 10), 107, 0, 1), 103, 0, 0)
	return xaAsm(xaR4xMovqMx(a6, 7, 0), addRi(7, 8), subRi(1, 8), jcc("ne", 21))
}

// Emit `rt_r4_macc_u8_hw(rdi=dst, rsi=ptrs, rdx=spec, rcx=cnt16, r8=mode) -> rax=0`.
// local
func xaR4xMaccU8Ir() any {
	a0 := xaAsm(nil, label("rt_r4_macc_u8_hw"), push(3), subRi(4, 120), cmpRi(8, 2), jcc("ne", 20))
	a1 := xaR4xMaccSseBody(xaR4xMaccAvxBody(a0))
	return reverse(xaAsm(a1, label(29), xorRr(0, 0), addRi(4, 120), pop(3), ret()))
}

// Emit `rt_r4_resample_h_hw(rdi=dst16, rsi=src, rdx=tidx, rcx=tw, r8=toff, r9=params) -> rax=0`.
// AVX2 ch==4 horizontal resampler with exact 64-bit `vpmuldq`/`vpaddq` accumulators + deterministic clamp_i32.
// local
func xaR4xResampleHIr() any {
	a0 := xaAsm(
		nil,
		label("rt_r4_resample_h_hw"),
		push(3),
		push(12),
		push(13),
		push(14),
		push(15),
		subRi(4, 40),
		movRr(12, 7),
		movRr(13, 6),
		movRr(14, 2),
		movRr(15, 1),
		movRr(3, 9),
		xorRr(10, 10),
		label(1),
		movRm(0, 3, 0),
		cmpRr(10, 0),
		jcc("ae", 9),
		movRr(0, 10),
		shlRi(0, 3),
		addRr(0, 8),
		movRm(11, 0, 0),
		movRm(9, 0, 8),
	)
	a1 := xaAsm(
		xaR4xVex(a0, 1, 0, 1, 0, 239, 0, 0, -1),
		label(2),
		cmpRr(11, 9),
		jcc("ae", 3),
		movRr(0, 11),
		shlRi(0, 3),
		addRr(0, 14),
		movRm(0, 0, 0),
		shlRi(0, 2),
		addRr(0, 13),
	)
	a2 := xaR4xVex(xaR4xVex(xaR4xVmovdXm(a1, 1, 0), 2, 0, 0, 0, 49, 1, 1, -1), 2, 0, 1, 0, 37, 1, 1, -1)
	a3 := xaAsm(a2, movRr(0, 11), shlRi(0, 3), addRr(0, 15), movRm(0, 0, 0))
	a4 := xaR4xVex(
		xaR4xVex(xaR4xVex(xaR4xVmovqXr(a3, 2, 0), 2, 0, 1, 0, 89, 2, 2, -1), 2, 0, 1, 1, 40, 1, 2, -1),
		1,
		0,
		1,
		0,
		212,
		0,
		1,
		-1,
	)
	a5 := xaAsm(
		a4,
		addRi(11, 1),
		jmp(2),
		label(3),
		vmovdquMy(4, 0, 0),
		xorRr(11, 11),
		label(4),
		movRr(0, 11),
		shlRi(0, 3),
		addRr(0, 4),
		movRm(0, 0, 0),
		movRm(1, 3, 16),
		cmpRi(1, 0),
		jcc("ne", 5),
		movRm(1, 3, 24),
		addRr(0, 1),
		movRm(1, 3, 32),
		sarRcl(0),
		jmp(6),
		label(5),
		shlRi(0, 8),
		movRm(1, 3, 24),
		addRr(0, 1),
		xorRr(2, 2),
		movRm(1, 3, 32),
		divR(1),
		label(6),
		movRi(1, -2147483648),
		cmpRr(0, 1),
		cmovcc("l", 0, 1),
		movRi(1, 2147483647),
		cmpRr(0, 1),
		cmovcc("g", 0, 1),
		movRr(1, 10),
		shlRi(1, 2),
		addRr(1, 11),
		shlRi(1, 2),
		addRr(1, 12),
		movMr32(1, 0, 0),
		addRi(11, 1),
		cmpRi(11, 4),
		jcc("b", 4),
		addRi(10, 1),
		jmp(1),
	)
	return reverse(
		xaAsm(
			a5,
			label(9),
			vzeroupper(),
			xorRr(0, 0),
			addRi(4, 40),
			pop(15),
			pop(14),
			pop(13),
			pop(12),
			pop(3),
			ret(),
		),
	)
}

// Emit `rt_r4_resample_v16_hw(rdi=dst, rsi=hbuf, rdx=hstr, rcx=tidx, r8=tw, r9=desc) -> rax=0`.
// AVX2 vertical resampler with exact 64-bit `vpmovsxdq`+`vpmuldq`+`vpaddq` accumulators for all i32 hbuf values.
// local
func xaR4xResampleV16Ir() any {
	a0 := xaAsm(
		nil,
		label("rt_r4_resample_v16_hw"),
		push(3),
		push(12),
		push(13),
		push(14),
		push(15),
		subRi(4, 40),
		movRr(12, 7),
		movRr(13, 6),
		movRr(14, 1),
		movRr(15, 8),
		movRr(3, 9),
		movMr(4, 32, 2),
		xorRr(10, 10),
		label(1),
		movRm(0, 3, 8),
		cmpRr(10, 0),
		jcc("ae", 9),
		movRm(11, 3, 16),
		movRm(9, 3, 24),
	)
	a1 := xaAsm(
		xaR4xVex(a0, 1, 0, 1, 0, 239, 0, 0, -1),
		label(2),
		cmpRr(11, 9),
		jcc("ae", 3),
		movRr(0, 11),
		shlRi(0, 3),
		addRr(0, 14),
		movRm(0, 0, 0),
		movRm(1, 3, 32),
		subRr(0, 1),
		movRm(1, 4, 32),
		imulRr(0, 1),
		addRr(0, 10),
		shlRi(0, 2),
		addRr(0, 13),
	)
	a2 := xaR4xVex(xaR4xVxmmMem(a1, nil, 1, 0, 0), 2, 0, 1, 0, 37, 1, 1, -1)
	a3 := xaAsm(a2, movRr(0, 11), shlRi(0, 3), addRr(0, 15), movRm(0, 0, 0))
	a4 := xaR4xVex(
		xaR4xVex(xaR4xVex(xaR4xVmovqXr(a3, 2, 0), 2, 0, 1, 0, 89, 2, 2, -1), 2, 0, 1, 1, 40, 1, 2, -1),
		1,
		0,
		1,
		0,
		212,
		0,
		1,
		-1,
	)
	a5 := xaAsm(
		a4,
		addRi(11, 1),
		jmp(2),
		label(3),
		vmovdquMy(4, 0, 0),
		xorRr(11, 11),
		label(4),
		movRr(0, 11),
		shlRi(0, 3),
		addRr(0, 4),
		movRm(0, 0, 0),
		movRm(1, 3, 48),
		addRr(0, 1),
		movRm(1, 3, 40),
		cmpRi(1, 0),
		jcc("ne", 5),
		movRm(1, 3, 56),
		sarRcl(0),
		jmp(7),
		label(5),
		cmpRi(0, 0),
		jcc("g", 6),
		xorRr(0, 0),
		jmp(7),
		label(6),
		xorRr(2, 2),
		movRm(1, 3, 56),
		divR(1),
		label(7),
		xorRr(1, 1),
		cmpRi(0, 0),
		cmovcc("l", 0, 1),
		movRi(1, 255),
		cmpRi(0, 255),
		cmovcc("g", 0, 1),
		movRr(1, 10),
		addRr(1, 11),
		addRr(1, 12),
		movMr8(1, 0, 0),
		addRi(11, 1),
		cmpRi(11, 4),
		jcc("b", 4),
		addRi(10, 4),
		jmp(1),
	)
	return reverse(
		xaAsm(
			a5,
			label(9),
			vzeroupper(),
			xorRr(0, 0),
			addRi(4, 40),
			pop(15),
			pop(14),
			pop(13),
			pop(12),
			pop(3),
			ret(),
		),
	)
}

// Dispatch R4 hand-assembled x86-64 SysV `x64-hw-leaf` routines by name (returns nil if not an R4 leaf).
func xaX64R4MediaLeafIr(fname any) any {
	if alEqual(fname, "rt_r4_byte_op_hw") {
		return xaR4xByteOpIr()
	} else if alEqual(fname, "rt_r4_swizzle4_hw") {
		return xaR4xSwizzle4Ir()
	} else if alEqual(fname, "rt_r4_deinterleave_hw") {
		return xaR4xDeinterleaveIr()
	} else if alEqual(fname, "rt_r4_interleave_hw") {
		return xaR4xInterleaveIr()
	} else if alEqual(fname, "rt_r4_macc_u8_hw") {
		return xaR4xMaccU8Ir()
	} else if alEqual(fname, "rt_r4_resample_h_hw") {
		return xaR4xResampleHIr()
	} else if alEqual(fname, "rt_r4_resample_v16_hw") {
		return xaR4xResampleV16Ir()
	} else if alEqual(fname, "rt_w1x_eq_bytes_avx_val") {
		return xaR4xEqBytesAvxValIr()
	} else {
		return xaX64R5MediaLeafIr(fname)
	}
}

// Emit legacy `pclmulqdq dst, src, imm8` (`66 [REX] 0F 3A 44 ModRM imm8`).
// local
func xaCrcxPclmul(acc any, dst any, src any, imm any) any {
	rex := xaR4xRex(dst, src)
	m := xaR4xMrm(dst, src)
	return xaR4xRaw(
		acc,
		func() any { if (rex == 0) { return []any{102, 15, 58, 68, m, imm} }; return []any{102, rex, 15, 58, 68, m, imm} }(),
	)
}

// Emit 3-byte VEX `vpclmulqdq dst, src1, src2, imm8` (`l = 0` for XMM, `l = 1` for YMM).
// local
func xaCrcxVpclmul(acc any, l any, dst any, src1 any, src2 any, imm any) any {
	return xaR4xVex(acc, 3, 0, l, src1, 68, dst, src2, imm)
}

// Emit 3-byte VEX `vpxor ymm_dst, ymm_src, [base + disp]` (`base` != rsp/rbp/r12/r13, `-128 <= disp <= 127`).
// local
func xaCrcxVpxorYm(acc any, dst any, src any, base any, disp any) any {
	rInv := func() any { if (dst >= 8) { return 0 }; return 128 }()
	bInv := func() any { if (base >= 8) { return 0 }; return 32 }()
	b1 := (rInv + 64 + bInv + 1)
	b2 := (((15 - src) * 8) + 5)
	if (disp == 0) {
		return xaR4xRaw(acc, []any{196, b1, b2, 239, ((alMod(dst, 8) * 8) + alMod(base, 8))})
	} else {
		return xaR4xRaw(
			acc,
			[]any{196, b1, b2, 239, (64 + (alMod(dst, 8) * 8) + alMod(base, 8)), alMod((disp + 256), 256)},
		)
	}
}

// Emit 3-byte VEX `vptest ymm_a, ymm_b` (`ZF=1` iff `(ymm_a & ymm_b) == 0`; `mmmmm=0F38(2), W=0, L=1, pp=66(1)`).
// local
func xaR4xVptestYy(acc any, a any, b any) any {
	return xaR4xVex(acc, 2, 0, 1, 0, 23, a, b, -1)
}

// Emit `rt_w1x_eq_bytes_avx_val(rdi=a, rsi=b, rdx=n >= 64) -> rax=rt_val_t/7` (SysV x86-64 `x64-hw-leaf`).
// Zero-peel fast entry when `a` is 32B-aligned and `n >= 256` with exact-multiple early exit; otherwise checks head 32B,
// aligns `a` to 32B, streams 256B/iter memory-fused 8x `vpxor` + `vptest`, then straight-line 128B/64B/32B + final 32B tail.
// local
func xaR4xEqBytesAvxValIr() any {
	a0 := xaAsm(
		nil,
		align16(),
		label("rt_w1x_eq_bytes_avx_val"),
		testRi(7, 31),
		jcc("ne", 9),
		cmpRi(2, 256),
		jcc("b", 9),
		addRi(7, 128),
		addRi(6, 128),
	)
	a1 := xaAsm(alCons([]any{191}, a0), label(1), vmovdquYm(1, 7, -128))
	a2 := xaAsm(xaCrcxVpxorYm(a1, 1, 1, 6, -128), vmovdquYm(2, 7, -96))
	a3 := xaAsm(xaCrcxVpxorYm(a2, 2, 2, 6, -96), vporYyy(1, 1, 2), vmovdquYm(2, 7, -64))
	a4 := xaAsm(xaCrcxVpxorYm(a3, 2, 2, 6, -64), vmovdquYm(3, 7, -32))
	a5 := xaAsm(xaCrcxVpxorYm(a4, 3, 3, 6, -32), vporYyy(2, 2, 3), vporYyy(1, 1, 2), vmovdquYm(2, 7, 0))
	a6 := xaAsm(xaCrcxVpxorYm(a5, 2, 2, 6, 0), vmovdquYm(3, 7, 32))
	a7 := xaAsm(xaCrcxVpxorYm(a6, 3, 3, 6, 32), vporYyy(2, 2, 3), vmovdquYm(3, 7, 64))
	a8 := xaAsm(xaCrcxVpxorYm(a7, 3, 3, 6, 64), vmovdquYm(4, 7, 96))
	a9a := xaAsm(
		xaR4xVptestYy(
			xaAsm(xaCrcxVpxorYm(a8, 4, 4, 6, 96), vporYyy(3, 3, 4), vporYyy(2, 2, 3), vporYyy(1, 1, 2)),
			1,
			1,
		),
		jcc("ne", 5),
		addRi(7, 256),
		addRi(6, 256),
		subRi(2, 256),
		cmpRi(2, 256),
		jcc("ae", 1),
		testRr(2, 2),
		jcc("e", 6),
		subRi(7, 128),
		subRi(6, 128),
		jmp(3),
		label(9),
		vmovdquYm(1, 7, 0),
	)
	a9 := xaAsm(
		xaR4xVptestYy(xaCrcxVpxorYm(a9a, 1, 1, 6, 0), 1, 1),
		jcc("ne", 5),
		movRr(1, 7),
		andRi(1, 31),
		movRi(10, 32),
		subRr(10, 1),
		addRr(7, 10),
		addRr(6, 10),
		subRr(2, 10),
		cmpRi(2, 256),
		jcc("b", 3),
		addRi(7, 128),
		addRi(6, 128),
		jmp(1),
		label(3),
		movRr(8, 7),
		addRr(8, 2),
		subRi(8, 32),
		movRr(9, 6),
		addRr(9, 2),
		subRi(9, 32),
		cmpRi(2, 128),
		jcc("b", 7),
		vmovdquYm(1, 7, 0),
	)
	a10 := xaAsm(xaCrcxVpxorYm(a9, 1, 1, 6, 0), vmovdquYm(2, 7, 32))
	a11 := xaAsm(xaCrcxVpxorYm(a10, 2, 2, 6, 32), vporYyy(1, 1, 2), vmovdquYm(2, 7, 64))
	a12 := xaAsm(xaCrcxVpxorYm(a11, 2, 2, 6, 64), vmovdquYm(3, 7, 96))
	a13 := xaAsm(
		xaR4xVptestYy(xaAsm(xaCrcxVpxorYm(a12, 3, 3, 6, 96), vporYyy(2, 2, 3), vporYyy(1, 1, 2)), 1, 1),
		jcc("ne", 5),
		addRi(7, 128),
		addRi(6, 128),
		subRi(2, 128),
		label(7),
		cmpRi(2, 64),
		jcc("b", 8),
		vmovdquYm(1, 7, 0),
	)
	a14 := xaAsm(xaCrcxVpxorYm(a13, 1, 1, 6, 0), vmovdquYm(2, 7, 32))
	a15 := xaAsm(
		xaR4xVptestYy(xaAsm(xaCrcxVpxorYm(a14, 2, 2, 6, 32), vporYyy(1, 1, 2)), 1, 1),
		jcc("ne", 5),
		addRi(7, 64),
		addRi(6, 64),
		subRi(2, 64),
		label(8),
		cmpRi(2, 32),
		jcc("b", 4),
		vmovdquYm(1, 7, 0),
	)
	aa := xaAsm(
		xaR4xVptestYy(xaCrcxVpxorYm(a15, 1, 1, 6, 0), 1, 1),
		jcc("ne", 5),
		subRi(2, 32),
		label(4),
		testRr(2, 2),
		jcc("e", 6),
		vmovdquYm(1, 8, 0),
	)
	ab := xaAsm(
		xaR4xVptestYy(xaCrcxVpxorYm(aa, 1, 1, 9, 0), 1, 1),
		jcc("ne", 5),
		label(6),
		vzeroupper(),
		movRrip(0, "rt_val_t"),
		movGsi64(224, 0),
		ret(),
		label(5),
		vzeroupper(),
		movRi(0, 7),
		movGsi64(224, 0),
		ret(),
	)
	return reverse(ab)
}

// Load 128-bit `{lo64, hi64}` into legacy `xmm` via pure GPR moves + `punpcklqdq` (zero STLF; clobbers r9, tmp).
// local
func xaCrcxLoadXmmQ(acc any, xmm any, tmp any, lo64 any, hi64 any) any {
	return xaAsm(
		acc,
		movRi(9, lo64),
		movqXr(xmm, 9),
		movRi(9, hi64),
		movqXr(tmp, 9),
		punpcklqdqXx(xmm, tmp),
	)
}

// Broadcast 128-bit `{lo64, hi64}` into both lanes of `ymm` via VEX `vmovq` + `vpunpcklqdq` + `vinserti128` (clobbers r9, tmp).
// local
func xaCrcxLoadYmmBcast(acc any, ymm any, tmp any, lo64 any, hi64 any) any {
	a0 := xaR4xVmovqXr(xaAsm(acc, movRi(9, lo64)), ymm, 9)
	a1 := xaR4xVmovqXr(xaAsm(a0, movRi(9, hi64)), tmp, 9)
	a2 := xaR4xVex(a1, 1, 0, 0, ymm, 108, ymm, tmp, -1)
	return xaR4xVex(a2, 3, 0, 1, ymm, 56, ymm, ymm, 1)
}

// Fold legacy XMM `reg` by `key` (`[k_lo, k_hi]`) and XOR with `[rsi + off]` (clobbers xmm4, xmm7).
// local
func xaCrcxSseFoldMem(acc any, reg any, key any, off any) any {
	a0 := xaAsm(acc, movdqaXx(4, reg))
	a1 := xaCrcxPclmul(xaCrcxPclmul(a0, reg, key, 0), 4, key, 17)
	return xaAsm(a1, movdquXm(7, 6, off), pxorXx(reg, 4), pxorXx(reg, 7))
}

// Fold two independent 256-bit YMM accumulators (`r0`, `r1`) by `key` (`ymm5`) and XOR with `[rsi + o0/o1]`.
// local
func xaCrcxVfold2Mem(acc any, r0 any, r1 any, o0 any, o1 any) any {
	a0 := xaCrcxVpclmul(xaCrcxVpclmul(acc, 1, 4, r0, 5, 0), 1, r0, r0, 5, 17)
	a1 := xaCrcxVpclmul(xaCrcxVpclmul(a0, 1, 6, r1, 5, 0), 1, r1, r1, 5, 17)
	a2 := xaAsm(a1, vpxorYyy(r0, r0, 4), vpxorYyy(r1, r1, 6))
	return xaCrcxVpxorYm(xaCrcxVpxorYm(a2, r0, r0, 6, o0), r1, r1, 6, o1)
}

// Emit the 256-bit AVX2 + VPCLMULQDQ path (`label 1` entry when `len >= 128`, gated on bit 4 of `rcx`).
// Runs 128 B/iter 4-YMM fold, 64B->32B->16B tree-fold, 32 B/iter tail, `vzeroupper`, then jumps to `label 3`.
// local
func xaCrcxVpclmulOnto(acc any) any {
	a0 := xaAsm(
		acc,
		label(1),
		testRi(1, 16),
		jcc("e", 6),
		vmovdquYm(0, 6, 0),
		vmovdquYm(1, 6, 32),
		vmovdquYm(2, 6, 64),
		vmovdquYm(3, 6, 96),
	)
	a1 := xaAsm(
		xaR4xVmovqXr(a0, 4, 0),
		vpxorYyy(0, 0, 4),
		addRi(6, 128),
		subRi(2, 128),
		cmpRi(2, 128),
		jcc("b", 2),
	)
	a2 := xaAsm(xaCrcxLoadYmmBcast(a1, 5, 6, 8196649842, 5544863872), label(11))
	a3 := xaAsm(
		xaCrcxVfold2Mem(xaCrcxVfold2Mem(a2, 0, 1, 0, 32), 2, 3, 64, 96),
		addRi(6, 128),
		subRi(2, 128),
		cmpRi(2, 128),
		jcc("ae", 11),
		label(2),
	)
	a4 := xaCrcxLoadYmmBcast(a3, 5, 6, 5708721108, 7631803798)
	a5 := xaCrcxVpclmul(
		xaCrcxVpclmul(xaCrcxVpclmul(xaCrcxVpclmul(a4, 1, 4, 0, 5, 0), 1, 0, 0, 5, 17), 1, 6, 1, 5, 0),
		1,
		1,
		1,
		5,
		17,
	)
	a6 := xaAsm(a5, vpxorYyy(2, 2, 4), vpxorYyy(2, 2, 0), vpxorYyy(3, 3, 6), vpxorYyy(3, 3, 1))
	a7 := xaCrcxLoadYmmBcast(a6, 5, 6, 4057597354, 5810447206)
	a8 := xaAsm(
		xaCrcxVpclmul(xaCrcxVpclmul(a7, 1, 4, 2, 5, 0), 1, 2, 2, 5, 17),
		vpxorYyy(3, 3, 4),
		vpxorYyy(3, 3, 2),
		label(12),
		cmpRi(2, 32),
		jcc("b", 13),
	)
	a9 := xaAsm(
		xaCrcxVpxorYm(
			xaAsm(xaCrcxVpclmul(xaCrcxVpclmul(a8, 1, 4, 3, 5, 0), 1, 3, 3, 5, 17), vpxorYyy(3, 3, 4)),
			3,
			3,
			6,
			0,
		),
		addRi(6, 32),
		subRi(2, 32),
		jmp(12),
		label(13),
	)
	a10 := xaR4xVex(a9, 3, 0, 1, 0, 57, 3, 0, 1)
	a11 := xaR4xVex(
		xaR4xVmovqXr(
			xaAsm(xaR4xVmovqXr(xaAsm(a10, movRi(9, 6259578832)), 6, 9), movRi(9, 3433693342)),
			7,
			9,
		),
		1,
		0,
		0,
		6,
		108,
		6,
		7,
		-1,
	)
	a12 := xaCrcxVpclmul(xaCrcxVpclmul(a11, 0, 4, 3, 6, 0), 0, 3, 3, 6, 17)
	return xaAsm(
		xaR4xVex(xaR4xVex(a12, 1, 0, 0, 3, 239, 3, 4, -1), 1, 0, 0, 3, 239, 3, 0, -1),
		vzeroupper(),
		jmp(3),
	)
}

// Emit the 4-way 64B SSE PCLMULQDQ path (`label 6` entry for 64..127 B or non-VPCLMULQDQ CPUs >= 128 B).
// Uses a 2-step parallel tree-fold (xmm0->xmm2, xmm1->xmm3 by k256; xmm2->xmm3 by k128), then jumps to `label 3`.
// local
func xaCrcxSse64Onto(acc any) any {
	a0 := xaAsm(
		acc,
		label(6),
		movdquXm(0, 6, 0),
		movdquXm(1, 6, 16),
		movdquXm(2, 6, 32),
		movdquXm(3, 6, 48),
		movqXr(4, 0),
		pxorXx(0, 4),
		addRi(6, 64),
		subRi(2, 64),
		cmpRi(2, 64),
		jcc("b", 8),
	)
	a1 := xaAsm(xaCrcxLoadXmmQ(a0, 5, 6, 5708721108, 7631803798), label(7))
	a2 := xaCrcxSseFoldMem(
		xaCrcxSseFoldMem(xaCrcxSseFoldMem(xaCrcxSseFoldMem(a1, 0, 5, 0), 1, 5, 16), 2, 5, 32),
		3,
		5,
		48,
	)
	a3 := xaCrcxLoadXmmQ(
		xaAsm(a2, addRi(6, 64), subRi(2, 64), cmpRi(2, 64), jcc("ae", 7), label(8)),
		5,
		7,
		4057597354,
		5810447206,
	)
	a4 := xaCrcxPclmul(xaCrcxPclmul(xaAsm(a3, movdqaXx(4, 0)), 0, 5, 0), 4, 5, 17)
	a5 := xaCrcxPclmul(xaCrcxPclmul(xaAsm(a4, movdqaXx(7, 1)), 1, 5, 0), 7, 5, 17)
	a6 := xaCrcxLoadXmmQ(
		xaAsm(a5, pxorXx(2, 0), pxorXx(2, 4), pxorXx(3, 1), pxorXx(3, 7)),
		6,
		7,
		6259578832,
		3433693342,
	)
	a7 := xaCrcxPclmul(xaCrcxPclmul(xaAsm(a6, movdqaXx(4, 2)), 2, 6, 0), 4, 6, 17)
	return xaAsm(a7, pxorXx(3, 2), pxorXx(3, 4), jmp(3))
}

// Emit shared 16B fold loop (`label 3`), zero-memory overlapping pshufb tail (`label 4`), and Barrett (`label 5`).
// Expects `xmm3` = 128-bit folded state, `xmm6` = k128, `rsi` = remaining ptr, `rdx` = remaining len (`0..63`).
// local
func xaCrcxTailBarrettOnto(acc any) any {
	a0 := xaAsm(
		xaCrcxSseFoldMem(xaAsm(acc, label(3), cmpRi(2, 16), jcc("b", 4)), 3, 6, 0),
		addRi(6, 16),
		subRi(2, 16),
		jmp(3),
		label(4),
		cmpRi(2, 0),
		jcc("e", 5),
		movRr(9, 6),
		addRr(9, 2),
		subRi(9, 16),
		movdquXm(7, 9, 0),
	)
	a1 := xaCrcxLoadXmmQ(a0, 5, 4, 506097522914230528, 1084818905618843912)
	a2 := xaAsm(
		a1,
		movRr(9, 2),
		addRi(9, 112),
		movqXr(4, 9),
		pxorXx(0, 0),
		pshufbXx(4, 0),
		paddbXx(5, 4),
		movRi(9, 2155905152),
		movqXr(1, 9),
		pshufdXxi(1, 1, 0),
		pxorXx(1, 5),
		movdqaXx(2, 3),
		pshufbXx(2, 1),
		pshufbXx(3, 5),
		pcmpgtbXx(0, 1),
		pandnXx(0, 7),
		pxorXx(3, 0),
		movdqaXx(4, 2),
	)
	a3 := xaAsm(
		xaCrcxPclmul(xaCrcxPclmul(a2, 2, 6, 0), 4, 6, 17),
		pxorXx(3, 2),
		pxorXx(3, 4),
		label(5),
		movdqaXx(4, 3),
	)
	a4 := xaAsm(
		xaCrcxPclmul(xaR4xSseImm(a3, 115, 3, 4, 8), 3, 6, 16),
		pxorXx(3, 4),
		movqXr(7, 8),
		movRi(9, 5969371428),
		movqXr(5, 9),
		movdqaXx(4, 3),
	)
	a5 := xaAsm(xaCrcxPclmul(xaR4xSse2(xaR4xSseImm(a4, 115, 3, 4, 4), 219, 3, 7), 3, 5, 0), pxorXx(3, 4))
	a6 := xaCrcxLoadXmmQ(a5, 5, 4, 8439010881, 7976584769)
	a7 := xaCrcxPclmul(
		xaR4xSse2(xaCrcxPclmul(xaR4xSse2(xaAsm(a6, movdqaXx(4, 3)), 219, 3, 7), 3, 5, 0), 219, 3, 7),
		3,
		5,
		16,
	)
	return xaAsm(a7, pxorXx(3, 4), movqRx(0, 3), shrRi(0, 32), xorRr(0, 8), ret())
}

// Emit the parallel 48..63 B 2-way SSE PCLMULQDQ path (`label 9`): folds block0 by k256 and block1 by k128
// into block2 in one latency step, then jumps straight to `label 4` (`0 <= rem <= 15`).
// local
func xaCrcxSse48Onto(acc any) any {
	a0 := xaAsm(
		acc,
		label(9),
		movdquXm(0, 6, 0),
		movdquXm(1, 6, 16),
		movdquXm(3, 6, 32),
		movqXr(4, 0),
		pxorXx(0, 4),
		addRi(6, 48),
		subRi(2, 48),
	)
	a1 := xaCrcxLoadXmmQ(a0, 5, 7, 4057597354, 5810447206)
	a2 := xaCrcxLoadXmmQ(a1, 6, 7, 6259578832, 3433693342)
	a3 := xaCrcxPclmul(xaCrcxPclmul(xaAsm(a2, movdqaXx(4, 0)), 0, 5, 0), 4, 5, 17)
	a4 := xaCrcxPclmul(xaCrcxPclmul(xaAsm(a3, movdqaXx(7, 1)), 1, 6, 0), 7, 6, 17)
	return xaAsm(a4, pxorXx(3, 0), pxorXx(3, 4), pxorXx(3, 1), pxorXx(3, 7), jmp(4))
}

// Emit 256-bit AVX2+VPCLMULQDQ (`len >= 128`, gated on bit 2 of `rt_has_sse42`) and 128-bit SSE4.2+PCLMULQDQ
// (`len >= 64`, gated on bit 1 of `rt_has_sse42`) Castagnoli CRC32C folding paths for `rt_crc32c_hw`.
// Expects `rax` = zero-extended `~seed`, `rsi` = ptr, `rdx` = len, `r10` = `rt_has_sse42`; folds into `xmm3` and
// reduces those 16 bytes via two `crc32q` instructions before falling into `.Lrt_crc32c_hw_1w`.
func xaRtCrc32cFastOnto(acc any) any {
	a0 := xaAsm(
		acc,
		cmpRi(2, 64),
		jcc("b", ".Lrt_crc32c_hw_1w"),
		movRrip(10, "rt_has_sse42"),
		cmpRi(2, 128),
		jcc("b", ".Lrt_crc32c_hw_chk_sse"),
		testRi(10, 4),
		jcc("e", ".Lrt_crc32c_hw_chk_sse"),
		vmovdquYm(0, 6, 0),
		vmovdquYm(1, 6, 32),
		vmovdquYm(2, 6, 64),
		vmovdquYm(3, 6, 96),
	)
	a1 := xaAsm(
		xaR4xVmovqXr(a0, 4, 0),
		vpxorYyy(0, 0, 4),
		addRi(6, 128),
		subRi(2, 128),
		cmpRi(2, 128),
		jcc("b", ".Lrt_crc32c_vp_f64"),
	)
	a2 := xaAsm(xaCrcxLoadYmmBcast(a1, 5, 6, 1771228834, 221995154), label(".Lrt_crc32c_vp_lp"))
	a3 := xaAsm(
		xaCrcxVfold2Mem(xaCrcxVfold2Mem(a2, 0, 1, 0, 32), 2, 3, 64, 96),
		addRi(6, 128),
		subRi(2, 128),
		cmpRi(2, 128),
		jcc("ae", ".Lrt_crc32c_vp_lp"),
		label(".Lrt_crc32c_vp_f64"),
	)
	a4 := xaCrcxLoadYmmBcast(a3, 5, 6, 1947135746, 2655706616)
	a5 := xaCrcxVpclmul(
		xaCrcxVpclmul(xaCrcxVpclmul(xaCrcxVpclmul(a4, 1, 4, 0, 5, 0), 1, 0, 0, 5, 17), 1, 6, 1, 5, 0),
		1,
		1,
		1,
		5,
		17,
	)
	a6 := xaAsm(a5, vpxorYyy(2, 2, 4), vpxorYyy(2, 2, 0), vpxorYyy(3, 3, 6), vpxorYyy(3, 3, 1))
	a7 := xaCrcxLoadYmmBcast(a6, 5, 6, 5239383610, 3125789326)
	a8 := xaAsm(
		xaCrcxVpclmul(xaCrcxVpclmul(a7, 1, 4, 2, 5, 0), 1, 2, 2, 5, 17),
		vpxorYyy(3, 3, 4),
		vpxorYyy(3, 3, 2),
		label(".Lrt_crc32c_vp_32"),
		cmpRi(2, 32),
		jcc("b", ".Lrt_crc32c_vp_16"),
	)
	a9 := xaAsm(
		xaCrcxVpxorYm(
			xaAsm(xaCrcxVpclmul(xaCrcxVpclmul(a8, 1, 4, 3, 5, 0), 1, 3, 3, 5, 17), vpxorYyy(3, 3, 4)),
			3,
			3,
			6,
			0,
		),
		addRi(6, 32),
		subRi(2, 32),
		jmp(".Lrt_crc32c_vp_32"),
		label(".Lrt_crc32c_vp_16"),
	)
	a10 := xaR4xVex(a9, 3, 0, 1, 0, 57, 3, 0, 1)
	a11 := xaR4xVex(
		xaR4xVmovqXr(
			xaAsm(xaR4xVmovqXr(xaAsm(a10, movRi(9, 4060876286)), 6, 9), movRi(9, 5583670230)),
			7,
			9,
		),
		1,
		0,
		0,
		6,
		108,
		6,
		7,
		-1,
	)
	a12 := xaCrcxVpclmul(xaCrcxVpclmul(a11, 0, 4, 3, 6, 0), 0, 3, 3, 6, 17)
	a13 := xaAsm(
		xaR4xVex(xaR4xVex(a12, 1, 0, 0, 3, 239, 3, 4, -1), 1, 0, 0, 3, 239, 3, 0, -1),
		vzeroupper(),
		jmp(".Lrt_crc32c_hw_fin16"),
		label(".Lrt_crc32c_hw_chk_sse"),
		testRi(10, 2),
		jcc("e", ".Lrt_crc32c_hw_1w"),
		movdquXm(0, 6, 0),
		movdquXm(1, 6, 16),
		movdquXm(2, 6, 32),
		movdquXm(3, 6, 48),
		movqXr(4, 0),
		pxorXx(0, 4),
		addRi(6, 64),
		subRi(2, 64),
		cmpRi(2, 64),
		jcc("b", ".Lrt_crc32c_sse_f32"),
	)
	a14 := xaAsm(xaCrcxLoadXmmQ(a13, 5, 6, 1947135746, 2655706616), label(".Lrt_crc32c_sse_lp"))
	a15 := xaCrcxSseFoldMem(
		xaCrcxSseFoldMem(xaCrcxSseFoldMem(xaCrcxSseFoldMem(a14, 0, 5, 0), 1, 5, 16), 2, 5, 32),
		3,
		5,
		48,
	)
	a16 := xaCrcxLoadXmmQ(
		xaAsm(
			a15,
			addRi(6, 64),
			subRi(2, 64),
			cmpRi(2, 64),
			jcc("ae", ".Lrt_crc32c_sse_lp"),
			label(".Lrt_crc32c_sse_f32"),
		),
		5,
		7,
		5239383610,
		3125789326,
	)
	a17 := xaCrcxPclmul(xaCrcxPclmul(xaAsm(a16, movdqaXx(4, 0)), 0, 5, 0), 4, 5, 17)
	a18 := xaCrcxPclmul(xaCrcxPclmul(xaAsm(a17, movdqaXx(7, 1)), 1, 5, 0), 7, 5, 17)
	a19 := xaCrcxLoadXmmQ(
		xaAsm(a18, pxorXx(2, 0), pxorXx(2, 4), pxorXx(3, 1), pxorXx(3, 7)),
		6,
		7,
		4060876286,
		5583670230,
	)
	a20 := xaCrcxPclmul(xaCrcxPclmul(xaAsm(a19, movdqaXx(4, 2)), 2, 6, 0), 4, 6, 17)
	a21 := xaAsm(a20, pxorXx(3, 2), pxorXx(3, 4), label(".Lrt_crc32c_hw_fin16"), movqRx(10, 3))
	a22 := xaAsm(xaR4xSseImm(a21, 115, 3, 3, 8), movqRx(11, 3), xorRr(0, 0))
	return xaR4xRaw(a22, []any{242, 73, 15, 56, 241, 194, 242, 73, 15, 56, 241, 195})
}

// Emit frameless `rt_crc32_ieee_hw(rdi=seed_u32, rsi=ptr, rdx=len, rcx=flags) -> rax=crc_u32` (`len >= 16`).
// 16..47 B uses 16B PCLMULQDQ + pshufb tail; 48..63 B uses parallel 2-way fold; >= 64 B uses 4-way SSE64;
// >= 128 B uses 256-bit AVX2 VPCLMULQDQ (128 B/iter + tree-fold + vzeroupper) when bit 4 of `flags` is set.
func xaX64Crc32IeeeIr() any {
	a0 := xaAsm(
		nil,
		label("rt_crc32_ieee_hw"),
		movRr32(0, 7),
		movRi(8, 4294967295),
		xorRr(0, 8),
		cmpRi(2, 128),
		jcc("ae", 1),
		cmpRi(2, 64),
		jcc("ae", 6),
		cmpRi(2, 48),
		jcc("ae", 9),
		movdquXm(3, 6, 0),
		movqXr(4, 0),
		pxorXx(3, 4),
		addRi(6, 16),
		subRi(2, 16),
	)
	__th_1 := xaCrcxLoadXmmQ(a0, 6, 7, 6259578832, 3433693342)
	__th_2 := xaCrcxTailBarrettOnto(__th_1)
	__th_3 := xaCrcxSse48Onto(__th_2)
	__th_4 := xaCrcxSse64Onto(__th_3)
	__th_5 := xaCrcxVpclmulOnto(__th_4)
	return reverse(__th_5)
}

