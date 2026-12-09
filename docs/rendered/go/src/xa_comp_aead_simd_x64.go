// [Alien pure view (go) | 140 fns, 0 structs | 0 effectful]
package alien

// Alien semantics helpers used below
type AlPair struct {
	Head any
	Tail any
}

func alTruthy(x any) bool { return x != nil && x != false } // only nil is false (0, "", [] are true)
func alDiv(a, b int64) int64 { q := a / b; if a%b != 0 && (a < 0) != (b < 0) { return q - 1 }; return q } // floored
func alMod(a, b int64) int64 { m := a % b; if m != 0 && (m < 0) != (b < 0) { return m + b }; return m } // floored
func alShr(a, b int64) int64 { return a >> (uint(b) & 63) }
func alCat(parts ...any) string { out := ""; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }

// local
func xaSimdBytesLoop(bs any, acc any) any {
	if (bs == nil) {
		return bytesConcat(reverse(acc))
	} else {
		return xaSimdBytesLoop(alTail(bs), alCons(bytesByte(alHead(bs)), acc))
	}
}

// local
func xaSimdEmit(acc any, bs any) any {
	return xaAsm(acc, ascii(xaSimdBytesLoop(bs, nil)))
}

// local
func xaSimdLeLoop(v any, n any, acc any) any {
	if (n == 0) {
		return reverse(acc)
	} else {
		return xaSimdLeLoop(alShr(v, 8), (n - 1), alCons((v & 255), acc))
	}
}

// local
func xaSimdLe(v any, n any) any {
	return xaSimdLeLoop(v, n, nil)
}

// local
func xaSimdModrm(reg any, rm any) any {
	return (192 + (alMod(reg, 8) * 8) + alMod(rm, 8))
}

// local
func xaSimdMemopn(reg any, base any, disp any, sc any) any {
	r := alMod(reg, 8)
	b := alMod(base, 8)
	sib := func() any { if (b == 4) { return []any{36} }; return nil }()
	sd := alDiv(disp, sc)
	if ((disp == 0) && (!(b == 5))) {
		return alCons(((r * 8) + b), sib)
	} else if (((sd * sc) == disp) && (sd >= -128) && (sd <= 127)) {
		return alCons((64 + (r * 8) + b), append(sib, []any{(sd & 255)}))
	} else {
		return alCons((128 + (r * 8) + b), append(sib, xaSimdLe(disp, 4)))
	}
}

// local
func xaSimdMemop(reg any, base any, disp any) any {
	return xaSimdMemopn(reg, base, disp, 1)
}

// local
func xaSimdRex(reg any, rm any) any {
	return (64 + func() any { if (reg >= 8) { return 4 }; return 0 }() + func() any { if (rm >= 8) { return 1 }; return 0 }())
}

// local
func xaSimdGm(acc any, opcs any, reg any, base any, disp any, tail any) any {
	rx := (72 + func() any { if (reg >= 8) { return 4 }; return 0 }() + func() any { if (base >= 8) { return 1 }; return 0 }())
	return xaSimdEmit(acc, alCons(rx, append(opcs, append(xaSimdMemop(reg, base, disp), tail))))
}

// local
func xaSimdLdq(acc any, r any, base any, disp any) any {
	return xaSimdGm(acc, []any{139}, r, base, disp, nil)
}

// local
func xaSimdStq(acc any, base any, disp any, r any) any {
	return xaSimdGm(acc, []any{137}, r, base, disp, nil)
}

// local
func xaSimdAddqM(acc any, r any, base any, disp any) any {
	return xaSimdGm(acc, []any{3}, r, base, disp, nil)
}

// local
func xaSimdAdcqM(acc any, r any, base any, disp any) any {
	return xaSimdGm(acc, []any{19}, r, base, disp, nil)
}

// local
func xaSimdXorqM(acc any, r any, base any, disp any) any {
	return xaSimdGm(acc, []any{51}, r, base, disp, nil)
}

// local
func xaSimdImulqM(acc any, r any, base any, disp any) any {
	return xaSimdGm(acc, []any{15, 175}, r, base, disp, nil)
}

// local
func xaSimdAdcRi8(acc any, r any, imm any) any {
	return xaSimdEmit(
		acc,
		[]any{
			(72 + func() any { if (r >= 8) { return 1 }; return 0 }()),
			131,
			(208 + alMod(r, 8)),
			(imm & 255),
		},
	)
}

// local
func xaSimdStoreU32s(acc any, tmp any, off any, ws any) any {
	if (ws == nil) {
		return acc
	} else {
		return xaSimdStoreU32s(
			xaAsm(acc, movRi(tmp, alHead(ws)), movMr32(4, off, tmp)),
			tmp,
			(off + 4),
			alTail(ws),
		)
	}
}

// EVEX prefix bytes (62 P0 P1 P2, unmasked, no broadcast) for vector length `ll` (0 xmm, 1 ymm, 2 zmm).
// local
func xaSimdEvp(ll any, pp any, mm any, w any, v any, reg any, rm any, mem any) any {
	return []any{
		98,
		(func() any { if ((reg & 8) == 0) { return 128 }; return 0 }() + func() any { if (alTruthy(mem) || (rm < 16)) { return 64 }; return 0 }() + func() any { if ((rm & 8) == 0) { return 32 }; return 0 }() + func() any { if (reg < 16) { return 16 }; return 0 }() + mm),
		((w * 128) + ((15 - (v & 15)) * 8) + 4 + pp),
		((ll * 32) + func() any { if (v < 16) { return 8 }; return 0 }()),
	}
}

// local
func xaSimdEv(acc any, ll any, pp any, mm any, w any, v any, opc any, reg any, rm any, imm any) any {
	return xaSimdEmit(
		acc,
		append(
			xaSimdEvp(ll, pp, mm, w, v, reg, rm, nil),
			alCons(opc, alCons(xaSimdModrm(reg, rm), func() any { if (imm < 0) { return nil }; return []any{imm} }())),
		),
	)
}

// local
func xaSimdEvm(acc any, ll any, pp any, mm any, w any, v any, opc any, reg any, base any, disp any, n any, imm any) any {
	return xaSimdEmit(
		acc,
		append(
			xaSimdEvp(ll, pp, mm, w, v, reg, base, true),
			alCons(opc, append(
				xaSimdMemopn(reg, base, disp, n),
				func() any { if (imm < 0) { return nil }; return []any{imm} }(),
			)),
		),
	)
}

// ZMM (512-bit) EVEX helpers.
// local
func xaSimdZ3(acc any, mm any, w any, opc any, dst any, a any, b any, imm any) any {
	return xaSimdEv(acc, 2, 1, mm, w, a, opc, dst, b, imm)
}

// local
func xaSimdZld(acc any, z any, base any, disp any) any {
	return xaSimdEvm(acc, 2, 2, 1, 1, 0, 111, z, base, disp, 64, -1)
}

// local
func xaSimdZst(acc any, base any, disp any, z any) any {
	return xaSimdEvm(acc, 2, 2, 1, 1, 0, 127, z, base, disp, 64, -1)
}

// local
func xaSimdZxor(acc any, dst any, a any, b any) any {
	return xaSimdZ3(acc, 1, 0, 239, dst, a, b, -1)
}

// local
func xaSimdZxorm(acc any, dst any, a any, base any, disp any) any {
	return xaSimdEvm(acc, 2, 1, 1, 0, a, 239, dst, base, disp, 64, -1)
}

// local
func xaSimdZaddd(acc any, dst any, a any, b any) any {
	return xaSimdZ3(acc, 1, 0, 254, dst, a, b, -1)
}

// local
func xaSimdZprold(acc any, dst any, src any, imm any) any {
	return xaSimdEv(acc, 2, 1, 1, 0, dst, 114, 1, src, imm)
}

// local
func xaSimdZpshufd(acc any, dst any, src any, imm any) any {
	return xaSimdEv(acc, 2, 1, 1, 0, 0, 112, dst, src, imm)
}

// local
func xaSimdZshuf64(acc any, dst any, a any, b any, imm any) any {
	return xaSimdZ3(acc, 3, 1, 67, dst, a, b, imm)
}

// local
func xaSimdZbcast(acc any, z any, base any, disp any) any {
	return xaSimdEvm(acc, 2, 1, 2, 0, 0, 90, z, base, disp, 16, -1)
}

// local
func xaSimdZclmul(acc any, dst any, a any, b any, imm any) any {
	return xaSimdZ3(acc, 3, 0, 68, dst, a, b, imm)
}

// local
func xaSimdZtern(acc any, dst any, a any, b any, imm any) any {
	return xaSimdZ3(acc, 3, 1, 37, dst, a, b, imm)
}

// local
func xaSimdZslldq(acc any, dst any, src any, imm any) any {
	return xaSimdEv(acc, 2, 1, 1, 0, dst, 115, 7, src, imm)
}

// local
func xaSimdZsrldq(acc any, dst any, src any, imm any) any {
	return xaSimdEv(acc, 2, 1, 1, 0, dst, 115, 3, src, imm)
}

// local
func xaSimdXxor(acc any, dst any, a any, b any) any {
	return xaSimdEv(acc, 0, 1, 1, 0, a, 239, dst, b, -1)
}

// local
func xaSimdZaesenc(acc any, dst any, a any, b any, last any) any {
	return xaSimdZ3(
		acc,
		2,
		0,
		func() any { if alTruthy(last) { return 221 }; return 220 }(),
		dst,
		a,
		b,
		-1,
	)
}

// local
func xaSimdP5Unpckl(acc any, dst any, a any, b any) any {
	return xaSimdEv(acc, 2, 1, 1, 1, a, 108, dst, b, -1)
}

// local
func xaSimdP5Unpckh(acc any, dst any, a any, b any) any {
	return xaSimdEv(acc, 2, 1, 1, 1, a, 109, dst, b, -1)
}

// local
func xaSimdP5Mulq(acc any, ll any, dst any, a any, b any) any {
	return xaSimdEv(acc, ll, 1, 1, 1, a, 244, dst, b, -1)
}

// local
func xaSimdP5Addq(acc any, ll any, dst any, a any, b any) any {
	return xaSimdEv(acc, ll, 1, 1, 1, a, 212, dst, b, -1)
}

// local
func xaSimdP5Andq(acc any, ll any, dst any, a any, b any) any {
	return xaSimdEv(acc, ll, 1, 1, 1, a, 219, dst, b, -1)
}

// local
func xaSimdP5Orq(acc any, ll any, dst any, a any, b any) any {
	return xaSimdEv(acc, ll, 1, 1, 1, a, 235, dst, b, -1)
}

// local
func xaSimdP5Srlq(acc any, ll any, dst any, src any, imm any) any {
	return xaSimdEv(acc, ll, 1, 1, 1, dst, 115, 2, src, imm)
}

// local
func xaSimdP5Sllq(acc any, ll any, dst any, src any, imm any) any {
	return xaSimdEv(acc, ll, 1, 1, 1, dst, 115, 6, src, imm)
}

// local
func xaSimdXld64(acc any, x any, base any, disp any) any {
	return xaSimdEvm(acc, 0, 2, 1, 1, 0, 111, x, base, disp, 16, -1)
}

// local
func xaSimdXst64(acc any, base any, disp any, x any) any {
	return xaSimdEvm(acc, 0, 2, 1, 1, 0, 127, x, base, disp, 16, -1)
}

// YMM/XMM EVEX helpers (for 4-word AVX-512VL SHA-512).
// local
func xaSimdYld64(acc any, y any, base any, disp any) any {
	return xaSimdEvm(acc, 1, 2, 1, 1, 0, 111, y, base, disp, 32, -1)
}

// local
func xaSimdYst64(acc any, base any, disp any, y any) any {
	return xaSimdEvm(acc, 1, 2, 1, 1, 0, 127, y, base, disp, 32, -1)
}

// local
func xaSimdYpshufb(acc any, dst any, a any, b any) any {
	return xaSimdEv(acc, 1, 1, 2, 0, a, 0, dst, b, -1)
}

// local
func xaSimdYpaddq(acc any, dst any, a any, b any) any {
	return xaSimdEv(acc, 1, 1, 1, 1, a, 212, dst, b, -1)
}

// local
func xaSimdYpaddqm(acc any, dst any, a any, base any, disp any) any {
	return xaSimdEvm(acc, 1, 1, 1, 1, a, 212, dst, base, disp, 32, -1)
}

// local
func xaSimdXpaddq(acc any, dst any, a any, b any) any {
	return xaSimdEv(acc, 0, 1, 1, 1, a, 212, dst, b, -1)
}

// local
func xaSimdYprorq(acc any, ll any, dst any, src any, imm any) any {
	return xaSimdEv(acc, ll, 1, 1, 1, dst, 114, 0, src, imm)
}

// local
func xaSimdYsrlq(acc any, ll any, dst any, src any, imm any) any {
	return xaSimdEv(acc, ll, 1, 1, 1, dst, 115, 2, src, imm)
}

// local
func xaSimdYtern(acc any, ll any, dst any, a any, b any, imm any) any {
	return xaSimdEv(acc, ll, 1, 3, 1, a, 37, dst, b, imm)
}

// local
func xaSimdYalignq(acc any, dst any, a any, b any, imm any) any {
	return xaSimdEv(acc, 1, 1, 3, 1, a, 3, dst, b, imm)
}

// local
func xaSimdYext128(acc any, dst any, src any, imm any) any {
	return xaSimdEv(acc, 1, 1, 3, 1, 0, 57, src, dst, imm)
}

// local
func xaSimdYins128(acc any, dst any, a any, b any, imm any) any {
	return xaSimdEv(acc, 1, 1, 3, 1, a, 56, dst, b, imm)
}

// Legacy SSE AES-NI / PCLMULQDQ / BMI1 / BMI2 helpers.
// local
func xaSimdSse2(acc any, opc2 any, dst any, src any) any {
	rx := xaSimdRex(dst, src)
	return xaSimdEmit(
		acc,
		append(
			func() any { if (rx == 64) { return []any{102, 15} }; return []any{102, rx, 15} }(),
			[]any{opc2, xaSimdModrm(dst, src)},
		),
	)
}

// local
func xaSimdSse38(acc any, opc3 any, dst any, src any) any {
	rx := xaSimdRex(dst, src)
	return xaSimdEmit(
		acc,
		append(
			func() any { if (rx == 64) { return []any{102, 15, 56} }; return []any{102, rx, 15, 56} }(),
			[]any{opc3, xaSimdModrm(dst, src)},
		),
	)
}

// local
func xaSimdSse3a(acc any, opc3 any, dst any, src any, imm any) any {
	rx := xaSimdRex(dst, src)
	return xaSimdEmit(
		acc,
		append(
			func() any { if (rx == 64) { return []any{102, 15, 58} }; return []any{102, rx, 15, 58} }(),
			[]any{opc3, xaSimdModrm(dst, src), imm},
		),
	)
}

// local
func xaSimdAesenc(acc any, dst any, src any) any {
	return xaSimdSse38(acc, 220, dst, src)
}

// local
func xaSimdAesenclast(acc any, dst any, src any) any {
	return xaSimdSse38(acc, 221, dst, src)
}

// local
func xaSimdAeskeygen(acc any, dst any, src any, imm any) any {
	return xaSimdSse3a(acc, 223, dst, src, imm)
}

// local
func xaSimdPclmul(acc any, dst any, src any, imm any) any {
	return xaSimdSse3a(acc, 68, dst, src, imm)
}

// local
func xaSimdPslldq(acc any, dst any, imm any) any {
	rx := xaSimdRex(0, dst)
	return xaSimdEmit(
		acc,
		append(
			func() any { if (rx == 64) { return []any{102, 15} }; return []any{102, rx, 15} }(),
			[]any{115, xaSimdModrm(7, dst), imm},
		),
	)
}

// local
func xaSimdPand(acc any, dst any, src any) any {
	return xaSimdSse2(acc, 219, dst, src)
}

// local
func xaSimdPor(acc any, dst any, src any) any {
	return xaSimdSse2(acc, 235, dst, src)
}

// local
func xaSimdPunpcklqdq(acc any, dst any, src any) any {
	return xaSimdSse2(acc, 108, dst, src)
}

// local
func xaSimdPaddd(acc any, dst any, src any) any {
	return xaSimdSse2(acc, 254, dst, src)
}

// local
func xaSimdRorx(acc any, dst any, src any, imm any) any {
	return xaSimdEmit(
		acc,
		[]any{
			196,
			(func() any { if (dst >= 8) { return 0 }; return 128 }() + 64 + func() any { if (src >= 8) { return 0 }; return 32 }() + 3),
			251,
			240,
			xaSimdModrm(dst, src),
			imm,
		},
	)
}

// local
func xaSimdAndn(acc any, dst any, a any, b any) any {
	return xaSimdEmit(
		acc,
		[]any{
			196,
			(func() any { if (dst >= 8) { return 0 }; return 128 }() + 64 + func() any { if (b >= 8) { return 0 }; return 32 }() + 2),
			(128 + ((15 - a) * 8)),
			242,
			xaSimdModrm(dst, b),
		},
	)
}

// local
func xaSimdMulx(acc any, hi any, lo any, src any) any {
	return xaSimdEmit(
		acc,
		[]any{
			196,
			(func() any { if (hi >= 8) { return 0 }; return 128 }() + 64 + func() any { if (src >= 8) { return 0 }; return 32 }() + 2),
			(128 + ((15 - lo) * 8) + 3),
			246,
			xaSimdModrm(hi, src),
		},
	)
}

// local
func xaSimdMulxM(acc any, hi any, lo any, base any, disp any) any {
	return xaSimdEmit(
		acc,
		alCons(196, alCons((func() any { if (hi >= 8) { return 0 }; return 128 }() + 64 + func() any { if (base >= 8) { return 0 }; return 32 }() + 2), alCons((128 + ((15 - lo) * 8) + 3), alCons(246, xaSimdMemop(hi, base, disp))))),
	)
}

// local
func xaSimdVzeroall(acc any) any {
	return xaSimdEmit(acc, []any{197, 252, 119})
}

// local
func xaSimdVzeroupper(acc any) any {
	return xaSimdEmit(acc, []any{197, 248, 119})
}

// local
func xaSimdZeroHiZmms(acc any, i any, end any) any {
	if (i > end) {
		return acc
	} else {
		return xaSimdZeroHiZmms(xaSimdZxor(acc, i, i, i), (i + 1), end)
	}
}

// local
func xaSimdWipe64(acc any, off any, n any) any {
	if (n == 0) {
		return acc
	} else {
		return xaSimdWipe64(xaSimdZst(acc, 4, off, 0), (off + 64), (n - 1))
	}
}

// local
func xaSimdWipe16(acc any, off any, n any) any {
	if (n == 0) {
		return acc
	} else {
		return xaSimdWipe16(xaAsm(acc, movdquMx(4, off, 1)), (off + 16), (n - 1))
	}
}

// local
func xaSimdZeroXmms(acc any, i any) any {
	if (i > 15) {
		return acc
	} else {
		return xaSimdZeroXmms(xaAsm(acc, pxorXx(i, i)), (i + 1))
	}
}

// Accumulate 5-term Poly1305 dot product into `dst` (clobbers 29).
// local
func xaSimdP5Dot(acc any, ll any, dst any, b0 any, b1 any, b2 any, b3 any, b4 any) any {
	a0 := xaSimdP5Mulq(acc, ll, dst, 0, b0)
	a1 := xaSimdP5Addq(xaSimdP5Mulq(a0, ll, 29, 1, b1), ll, dst, dst, 29)
	a2 := xaSimdP5Addq(xaSimdP5Mulq(a1, ll, 29, 2, b2), ll, dst, dst, 29)
	a3 := xaSimdP5Addq(xaSimdP5Mulq(a2, ll, 29, 3, b3), ll, dst, dst, 29)
	return xaSimdP5Addq(xaSimdP5Mulq(a3, ll, 29, 4, b4), ll, dst, dst, 29)
}

// Multiply 5-limb radix-2^26 H (regs 0..4) by R (regs 5..9) and S=5*R[1..4] (regs 10..13), mask 0x3FFFFFF in 14.
// Works identically at ll=0 (scalar XMM r^k setup) and ll=2 (8-way ZMM bulk). Clobbers 24..29.
// local
func xaSimdP5Mul(acc any, ll any) any {
	a0 := xaSimdP5Dot(acc, ll, 24, 5, 13, 12, 11, 10)
	a1 := xaSimdP5Dot(a0, ll, 25, 6, 5, 13, 12, 11)
	a2 := xaSimdP5Dot(a1, ll, 26, 7, 6, 5, 13, 12)
	a3 := xaSimdP5Dot(a2, ll, 27, 8, 7, 6, 5, 13)
	a4 := xaSimdP5Dot(a3, ll, 28, 9, 8, 7, 6, 5)
	a5 := xaSimdP5Addq(xaSimdP5Andq(xaSimdP5Srlq(a4, ll, 29, 24, 26), ll, 0, 24, 14), ll, 25, 25, 29)
	a6 := xaSimdP5Addq(xaSimdP5Andq(xaSimdP5Srlq(a5, ll, 29, 25, 26), ll, 1, 25, 14), ll, 26, 26, 29)
	a7 := xaSimdP5Addq(xaSimdP5Andq(xaSimdP5Srlq(a6, ll, 29, 26, 26), ll, 2, 26, 14), ll, 27, 27, 29)
	a8 := xaSimdP5Addq(xaSimdP5Andq(xaSimdP5Srlq(a7, ll, 29, 27, 26), ll, 3, 27, 14), ll, 28, 28, 29)
	a9 := xaSimdP5Addq(xaSimdP5Andq(xaSimdP5Srlq(a8, ll, 29, 28, 26), ll, 4, 28, 14), ll, 0, 0, 29)
	a10 := xaSimdP5Addq(xaSimdP5Sllq(a9, ll, 29, 29, 2), ll, 0, 0, 29)
	return xaSimdP5Addq(xaSimdP5Andq(xaSimdP5Srlq(a10, ll, 29, 0, 26), ll, 0, 0, 14), ll, 1, 1, 29)
}

// Unpack 8 x 16-byte ciphertext blocks at [rcx + 0..127] (advancing rcx += 128) in lane order (0,4,1,5,2,6,3,7)
// and add them (+2^128 pad bit in zmm15) into ZMM limbs 0..4 (clobbers 24, 25, 29, 30).
// local
func xaSimdP5Addchunk(acc any) any {
	a0 := xaSimdP5Unpckh(
		xaSimdP5Unpckl(xaSimdZld(xaSimdZld(acc, 24, 1, 0), 25, 1, 64), 29, 24, 25),
		30,
		24,
		25,
	)
	a1 := xaSimdP5Addq(xaSimdP5Andq(a0, 2, 24, 29, 14), 2, 0, 0, 24)
	a2 := xaSimdP5Addq(xaSimdP5Andq(xaSimdP5Srlq(a1, 2, 24, 29, 26), 2, 24, 24, 14), 2, 1, 1, 24)
	a3 := xaSimdP5Addq(
		xaSimdP5Andq(
			xaSimdP5Orq(xaSimdP5Sllq(xaSimdP5Srlq(a2, 2, 24, 29, 52), 2, 25, 30, 12), 2, 24, 24, 25),
			2,
			24,
			24,
			14,
		),
		2,
		2,
		2,
		24,
	)
	a4 := xaSimdP5Addq(xaSimdP5Andq(xaSimdP5Srlq(a3, 2, 24, 30, 14), 2, 24, 24, 14), 2, 3, 3, 24)
	a5 := xaSimdP5Addq(xaSimdP5Orq(xaSimdP5Srlq(a4, 2, 24, 30, 40), 2, 24, 24, 15), 2, 4, 4, 24)
	return xaAsm(a5, addRi(1, 128))
}

// Store low 64 bits of xmm(li) (li=0..4) into lane `ln` of R_comb ([rsp+1536+64*li+8*ln]) and 5x into S_comb (li>=1).
// local
func xaSimdP5Stlane(acc any, li any, ln any) any {
	if (li > 4) {
		return acc
	} else {
		a0 := xaAsm(
			xaSimdXst64(acc, 4, 2720, li),
			movRm(0, 4, 2720),
			movMr(4, (1536 + (64 * li) + (8 * ln)), 0),
		)
		a1 := func() any {
			if (li > 0) {
				return xaAsm(
					a0,
					movRr(8, 0),
					shlRi(8, 2),
					addRr(8, 0),
					movMr(4, (1856 + (64 * (li - 1)) + (8 * ln)), 8),
				)
			} else {
				return a0
			}
		}()
		return xaSimdP5Stlane(a1, (li + 1), ln)
	}
}

// Precompute r^1..r^8 into R_comb/S_comb (lanes 7,5,3,1,6,4,2,0 for k=1..8) and broadcast r^8 into R8/S8.
// local
func xaSimdP5Pows(acc any, lanes any) any {
	ln := alHead(lanes)
	a0 := xaSimdP5Stlane(acc, 0, ln)
	if (alTail(lanes) == nil) {
		b0 := xaSimdP5BcastR8(a0, 0)
		b1 := xaSimdP5BcastS8(b0, 1)
		return b1
	} else {
		return xaSimdP5Pows(xaSimdP5Mul(a0, 0), alTail(lanes))
	}
}

// local
func xaSimdP5BcastR8(acc any, li any) any {
	if (li > 4) {
		return acc
	} else {
		a0 := xaAsm(xaSimdXst64(acc, 4, 2720, li), movRm(0, 4, 2720), movMr(4, 2728, 0))
		a1 := xaSimdZst(xaSimdZbcast(a0, 24, 4, 2720), 4, (2112 + (64 * li)), 24)
		return xaSimdP5BcastR8(a1, (li + 1))
	}
}

// local
func xaSimdP5BcastS8(acc any, li any) any {
	if (li > 4) {
		return acc
	} else {
		a0 := xaAsm(
			xaSimdXst64(acc, 4, 2720, li),
			movRm(0, 4, 2720),
			movRr(8, 0),
			shlRi(8, 2),
			addRr(8, 0),
			movMr(4, 2720, 8),
			movMr(4, 2728, 8),
		)
		a1 := xaSimdZst(xaSimdZbcast(a0, 24, 4, 2720), 4, (2432 + (64 * (li - 1))), 24)
		return xaSimdP5BcastS8(a1, (li + 1))
	}
}

// Initialize 8-way Poly1305 tables (R_comb, S_comb, R8, S8) + constants M26/PAD24, unpack scalar h_aad into H lane 0.
// local
func xaSimdP5Init(acc any) any {
	a0 := xaSimdXld64(
		xaAsm(
			acc,
			movRi(10, 67108863),
			movRr(0, 11),
			andRr(0, 10),
			movMr(4, 1168, 0),
			movRr(0, 11),
			shrRi(0, 26),
			andRr(0, 10),
			movMr(4, 1176, 0),
			movRm(8, 4, 1064),
			movRr(0, 11),
			shrRi(0, 52),
			movRr(9, 8),
			shlRi(9, 12),
			orRr(0, 9),
			andRr(0, 10),
			movMr(4, 1184, 0),
			movRr(0, 8),
			shrRi(0, 14),
			andRr(0, 10),
			movMr(4, 1192, 0),
			movRr(0, 8),
			shrRi(0, 40),
			movMr(4, 1200, 0),
			movMr(4, 2688, 10),
			movMr(4, 2696, 10),
			movRi(0, 16777216),
			movMr(4, 2704, 0),
			movMr(4, 2712, 0),
		),
		14,
		4,
		2688,
	)
	a1 := xaSimdP5LdR1(a0, 0)
	a2 := xaSimdP5Pows(a1, []any{7, 5, 3, 1, 6, 4, 2, 0})
	a3 := xaSimdWipe64(xaSimdZxor(a2, 0, 0, 0), 1216, 5)
	a4 := xaAsm(
		a3,
		movRi(10, 67108863),
		movRr(0, 14),
		andRr(0, 10),
		movMr(4, 1216, 0),
		movRr(0, 14),
		shrRi(0, 26),
		andRr(0, 10),
		movMr(4, 1280, 0),
		movRr(0, 14),
		shrRi(0, 52),
		movRr(9, 3),
		shlRi(9, 12),
		orRr(0, 9),
		andRr(0, 10),
		movMr(4, 1344, 0),
		movRr(0, 3),
		shrRi(0, 14),
		andRr(0, 10),
		movMr(4, 1408, 0),
		movRr(0, 3),
		shrRi(0, 40),
		movRr(9, 5),
		shlRi(9, 24),
		orRr(0, 9),
		movMr(4, 1472, 0),
	)
	return a4
}

// local
func xaSimdP5LdR1(acc any, li any) any {
	if (li > 4) {
		return acc
	} else {
		a0 := xaSimdXld64(
			xaSimdXld64(
				xaAsm(acc, movRm(0, 4, (1168 + (8 * li))), movMr(4, 2720, 0), xorRr(8, 8), movMr(4, 2728, 8)),
				li,
				4,
				2720,
			),
			(li + 5),
			4,
			2720,
		)
		a1 := func() any { if (li > 0) { return xaSimdP5Addq(xaSimdP5Sllq(a0, 0, (li + 9), li, 2), 0, (li + 9), (li + 9), li) }; return a0 }()
		return xaSimdP5LdR1(a1, (li + 1))
	}
}

// Load ZMM Poly1305 state (H in 0..4, R in 5..9, S in 10..13, M26 in 14, PAD24 in 15) from stack offsets `roff`/`soff`.
// local
func xaSimdP5LoadState(acc any, roff any, soff any) any {
	a0 := xaSimdZld(
		xaSimdZld(xaSimdZld(xaSimdZld(xaSimdZld(acc, 0, 4, 1216), 1, 4, 1280), 2, 4, 1344), 3, 4, 1408),
		4,
		4,
		1472,
	)
	a1 := xaSimdZld(
		xaSimdZld(
			xaSimdZld(xaSimdZld(xaSimdZld(a0, 5, 4, roff), 6, 4, (roff + 64)), 7, 4, (roff + 128)),
			8,
			4,
			(roff + 192),
		),
		9,
		4,
		(roff + 256),
	)
	a2 := xaSimdZld(
		xaSimdZld(xaSimdZld(xaSimdZld(a1, 10, 4, soff), 11, 4, (soff + 64)), 12, 4, (soff + 128)),
		13,
		4,
		(soff + 192),
	)
	return xaSimdZbcast(xaSimdZbcast(a2, 14, 4, 2688), 15, 4, 2704)
}

// local
func xaSimdP5StoreH(acc any) any {
	return xaSimdZst(
		xaSimdZst(xaSimdZst(xaSimdZst(xaSimdZst(acc, 4, 1216, 0), 4, 1280, 1), 4, 1344, 2), 4, 1408, 3),
		4,
		1472,
		4,
	)
}

// Run `cnt` iterations of `H = mul5(H, R8) + chunk` (each chunk = 128 B).
// local
func xaSimdP5Steps(acc any, cnt any) any {
	if (cnt == 0) {
		return acc
	} else {
		return xaSimdP5Steps(xaSimdP5Addchunk(xaSimdP5Mul(acc, 2)), (cnt - 1))
	}
}

// Horizontally sum all 8 qwords of zmm(li) (li=0..4) and store low 64 bits to [rsp + 1168 + 8*li] (uses 24).
// local
func xaSimdP5Hsum(acc any, li any) any {
	if (li > 4) {
		return acc
	} else {
		a0 := xaSimdP5Addq(xaSimdZshuf64(acc, 24, li, li, 238), 2, li, li, 24)
		a1 := xaSimdP5Addq(xaSimdZshuf64(a0, 24, li, li, 85), 2, li, li, 24)
		a2 := xaSimdP5Addq(xaSimdZpshufd(a1, 24, li, 78), 2, li, li, 24)
		a3 := xaAsm(xaSimdXst64(a2, 4, 2720, li), movRm(0, 4, 2720), movMr(4, (1168 + (8 * li)), 0))
		return xaSimdP5Hsum(a3, (li + 1))
	}
}

// Finalize 8-way ZMM Poly1305: multiply H by R_comb, horizontal sum, carry-propagate 5 limbs -> scalar (r14, rbx=3, rbp=5).
// local
func xaSimdP5Finish(acc any) any {
	a0 := xaSimdP5Hsum(xaSimdP5Mul(xaSimdP5LoadState(acc, 1536, 1856), 2), 0)
	return xaAsm(
		a0,
		movRm(8, 4, 1168),
		movRm(9, 4, 1176),
		movRm(10, 4, 1184),
		movRm(2, 4, 1192),
		movRm(0, 4, 1200),
		movRi(14, 67108863),
		movRr(3, 8),
		shrRi(3, 26),
		andRr(8, 14),
		addRr(9, 3),
		movRr(3, 9),
		shrRi(3, 26),
		andRr(9, 14),
		addRr(10, 3),
		movRr(3, 10),
		shrRi(3, 26),
		andRr(10, 14),
		addRr(2, 3),
		movRr(3, 2),
		shrRi(3, 26),
		andRr(2, 14),
		addRr(0, 3),
		movRr(3, 0),
		shrRi(3, 26),
		andRr(0, 14),
		addRr(8, 3),
		shlRi(3, 2),
		addRr(8, 3),
		movRr(3, 8),
		shrRi(3, 26),
		andRr(8, 14),
		addRr(9, 3),
		movRr(3, 9),
		shrRi(3, 26),
		andRr(9, 14),
		addRr(10, 3),
		movRr(3, 10),
		shrRi(3, 26),
		andRr(10, 14),
		addRr(2, 3),
		movRr(3, 2),
		shrRi(3, 26),
		andRr(2, 14),
		addRr(0, 3),
		movRr(14, 9),
		shlRi(14, 26),
		orRr(14, 8),
		movRr(3, 10),
		shlRi(3, 52),
		orRr(14, 3),
		movRr(3, 10),
		shrRi(3, 12),
		shlRi(2, 14),
		orRr(3, 2),
		movRr(5, 0),
		shlRi(5, 40),
		orRr(3, 5),
		movRr(5, 0),
		shrRi(5, 24),
	)
}

// local
func xaSimdPolyBlk(acc any, base any, disp any) any {
	a0 := xaSimdAdcRi8(xaSimdAdcqM(xaSimdAddqM(acc, 14, base, disp), 3, base, (disp + 8)), 5, 1)
	a1 := xaSimdMulxM(xaSimdMulx(xaAsm(a0, movRr(2, 14)), 8, 14, 11), 10, 9, 4, 1064)
	a2 := xaSimdMulxM(xaAsm(a1, movRr(2, 3)), 3, 0, 4, 1072)
	a3 := xaAsm(xaSimdMulx(xaAsm(a2, addRr(14, 0), adcRr(8, 3)), 3, 0, 11), addRr(9, 0), adcRr(10, 3))
	a4 := xaSimdAdcRi8(
		xaAsm(xaSimdImulqM(xaAsm(a3, movRr(3, 5)), 3, 4, 1072), addRr(9, 3), movRr(3, 8)),
		10,
		0,
	)
	return xaSimdAdcRi8(
		xaSimdAdcRi8(
			xaAsm(
				a4,
				imulRr(5, 11),
				addRr(3, 9),
				movRi(0, -4),
				adcRr(10, 5),
				andRr(0, 10),
				movRr(5, 10),
				shrRi(10, 2),
				andRi(5, 3),
				addRr(0, 10),
				addRr(14, 0),
			),
			3,
			0,
		),
		5,
		0,
	)
}

// local
func xaSimdPolyBuf(acc any, p any) any {
	a0 := xaAsm(acc, label(alCat(p, "_16")), cmpRi(6, 16), jcc("b", alCat(p, "_rem")))
	a1 := xaAsm(
		xaSimdPolyBlk(a0, 1, 0),
		addRi(1, 16),
		subRi(6, 16),
		jmp(alCat(p, "_16")),
		label(alCat(p, "_rem")),
		cmpRi(6, 0),
		jcc("e", alCat(p, "_done")),
		xorRr(0, 0),
	)
	a2 := xaAsm(
		xaSimdStq(xaSimdStq(a1, 4, 1024, 0), 4, 1032, 0),
		xorRr(7, 7),
		label(alCat(p, "_cp")),
		movzxRm8(0, 1, 0),
		movRr(8, 4),
		addRi(8, 1024),
		addRr(8, 7),
		movMr8(8, 0, 0),
		addRi(1, 1),
		addRi(7, 1),
		cmpRr(7, 6),
		jcc("b", alCat(p, "_cp")),
	)
	return xaAsm(xaSimdPolyBlk(a2, 4, 1024), label(alCat(p, "_done")))
}

// local
func xaSimdCc16Ad(acc any, rot any) any {
	a0 := xaSimdZaddd(xaSimdZaddd(xaSimdZaddd(xaSimdZaddd(acc, 0, 0, 1), 4, 4, 5), 8, 8, 9), 12, 12, 13)
	a1 := xaSimdZxor(xaSimdZxor(xaSimdZxor(xaSimdZxor(a0, 3, 3, 0), 7, 7, 4), 11, 11, 8), 15, 15, 12)
	return xaSimdZprold(
		xaSimdZprold(xaSimdZprold(xaSimdZprold(a1, 3, 3, rot), 7, 7, rot), 11, 11, rot),
		15,
		15,
		rot,
	)
}

// local
func xaSimdCc16Cb(acc any, rot any) any {
	a0 := xaSimdZaddd(
		xaSimdZaddd(xaSimdZaddd(xaSimdZaddd(acc, 2, 2, 3), 6, 6, 7), 10, 10, 11),
		14,
		14,
		15,
	)
	a1 := xaSimdZxor(xaSimdZxor(xaSimdZxor(xaSimdZxor(a0, 1, 1, 2), 5, 5, 6), 9, 9, 10), 13, 13, 14)
	return xaSimdZprold(
		xaSimdZprold(xaSimdZprold(xaSimdZprold(a1, 1, 1, rot), 5, 5, rot), 9, 9, rot),
		13,
		13,
		rot,
	)
}

// local
func xaSimdCc16Shuf(acc any, ib any, ic any, id any) any {
	a0 := xaSimdZpshufd(
		xaSimdZpshufd(xaSimdZpshufd(xaSimdZpshufd(acc, 1, 1, ib), 5, 5, ib), 9, 9, ib),
		13,
		13,
		ib,
	)
	a1 := xaSimdZpshufd(
		xaSimdZpshufd(xaSimdZpshufd(xaSimdZpshufd(a0, 2, 2, ic), 6, 6, ic), 10, 10, ic),
		14,
		14,
		ic,
	)
	return xaSimdZpshufd(
		xaSimdZpshufd(xaSimdZpshufd(xaSimdZpshufd(a1, 3, 3, id), 7, 7, id), 11, 11, id),
		15,
		15,
		id,
	)
}

// Pure 16-block ZMM ChaCha20 double round (full 4-IPC vector speed, zero scalar stalls).
// local
func xaSimdCc16Dround(acc any) any {
	a0 := xaSimdCc16Cb(xaSimdCc16Ad(acc, 16), 12)
	a1 := xaSimdCc16Cb(xaSimdCc16Ad(a0, 8), 7)
	a2 := xaSimdCc16Cb(xaSimdCc16Ad(xaSimdCc16Shuf(a1, 57, 78, 147), 16), 12)
	a3 := xaSimdCc16Cb(xaSimdCc16Ad(a2, 8), 7)
	return xaSimdCc16Shuf(a3, 147, 78, 57)
}

// Feed-forward + 4x4 128-bit transpose of group `g` (4 blocks = 256 B) using zmm24..27; XOR into [rdi] or store tail.
// local
func xaSimdCc16Out(acc any, g any, ks any) any {
	a := (4 * g)
	b := (a + 1)
	c := (a + 2)
	d := (a + 3)
	off := (256 * g)
	a0 := xaSimdZaddd(
		xaSimdZaddd(xaSimdZaddd(xaSimdZaddd(acc, a, a, 16), b, b, 17), c, c, 18),
		d,
		d,
		(19 + g),
	)
	a1 := xaSimdZshuf64(
		xaSimdZshuf64(xaSimdZshuf64(xaSimdZshuf64(a0, 24, a, b, 68), 25, a, b, 238), 26, c, d, 68),
		27,
		c,
		d,
		238,
	)
	a2 := xaSimdZshuf64(
		xaSimdZshuf64(xaSimdZshuf64(xaSimdZshuf64(a1, a, 24, 26, 136), b, 24, 26, 221), c, 25, 27, 136),
		d,
		25,
		27,
		221,
	)
	if alTruthy(ks) {
		return xaSimdZst(
			xaSimdZst(xaSimdZst(xaSimdZst(a2, 4, off, a), 4, (off + 64), b), 4, (off + 128), c),
			4,
			(off + 192),
			d,
		)
	} else {
		x0 := xaSimdZst(xaSimdZxorm(a2, a, a, 6, off), 7, off, a)
		x1 := xaSimdZst(xaSimdZxorm(x0, b, b, 6, (off + 64)), 7, (off + 64), b)
		x2 := xaSimdZst(xaSimdZxorm(x1, c, c, 6, (off + 128)), 7, (off + 128), c)
		return xaSimdZst(xaSimdZxorm(x2, d, d, 6, (off + 192)), 7, (off + 192), d)
	}
}

// Load 16 blocks from zmm16..22, run 10 double rounds, output, step zmm19..22 += zmm23.
// local
func xaSimdCc16Batch(acc any, p any, ks any) any {
	a0 := xaSimdZxor(
		xaSimdZxor(xaSimdZxor(xaSimdZxor(xaSimdZxor(acc, 27, 27, 27), 0, 16, 27), 1, 17, 27), 2, 18, 27),
		3,
		19,
		27,
	)
	a1 := xaSimdZxor(xaSimdZxor(xaSimdZxor(xaSimdZxor(a0, 4, 16, 27), 5, 17, 27), 6, 18, 27), 7, 20, 27)
	a2 := xaSimdZxor(xaSimdZxor(xaSimdZxor(xaSimdZxor(a1, 8, 16, 27), 9, 17, 27), 10, 18, 27), 11, 21, 27)
	a3 := xaSimdZxor(
		xaSimdZxor(xaSimdZxor(xaSimdZxor(a2, 12, 16, 27), 13, 17, 27), 14, 18, 27),
		15,
		22,
		27,
	)
	a4 := xaSimdCc16Dround(xaAsm(xaSimdStq(xaAsm(a3, movRi(0, 10)), 4, 1088, 0), label(alCat(p, "_r"))))
	a5 := xaSimdStq(xaAsm(xaSimdLdq(a4, 0, 4, 1088), subRi(0, 1)), 4, 1088, 0)
	a6 := xaAsm(a5, jcc("ne", alCat(p, "_r")))
	a8 := xaSimdCc16Out(xaSimdCc16Out(xaSimdCc16Out(xaSimdCc16Out(a6, 0, ks), 1, ks), 2, ks), 3, ks)
	return xaSimdZaddd(
		xaSimdZaddd(xaSimdZaddd(xaSimdZaddd(a8, 19, 19, 23), 20, 20, 23), 21, 21, 23),
		22,
		22,
		23,
	)
}

// local
func xaSimdCc16Setup(acc any) any {
	a0 := xaSimdStq(
		xaAsm(acc, label("rt_aead_chacha20_avx512"), push(3), push(5), push(14), subRi(4, 2752)),
		4,
		1056,
		7,
	)
	a1 := xaSimdZbcast(
		xaSimdStoreU32s(a0, 0, 1104, []any{1634760805, 857760878, 2036477234, 1797285236}),
		16,
		4,
		1104,
	)
	a2 := xaSimdZbcast(xaSimdZbcast(xaSimdLdq(a1, 0, 7, 0), 17, 0, 0), 18, 0, 16)
	a3 := xaAsm(
		xaSimdLdq(a2, 6, 7, 8),
		movRi(0, 1),
		movMr32(4, 1024, 0),
		movRm32(0, 6, 0),
		movMr32(4, 1028, 0),
		movRm32(0, 6, 4),
		movMr32(4, 1032, 0),
		movRm32(0, 6, 8),
		movMr32(4, 1036, 0),
	)
	a4 := xaSimdZld(
		xaSimdStoreU32s(
			xaSimdZbcast(a3, 19, 4, 1024),
			0,
			1104,
			[]any{0, 0, 0, 0, 1, 0, 0, 0, 2, 0, 0, 0, 3, 0, 0, 0},
		),
		24,
		4,
		1104,
	)
	a5 := xaSimdZbcast(
		xaSimdStoreU32s(xaSimdZaddd(a4, 19, 19, 24), 0, 1104, []any{4, 0, 0, 0}),
		24,
		4,
		1104,
	)
	a6 := xaSimdZaddd(xaSimdZaddd(xaSimdZaddd(a5, 20, 19, 24), 21, 20, 24), 22, 21, 24)
	a7 := xaSimdZxor(
		xaSimdZbcast(xaSimdStoreU32s(a6, 0, 1104, []any{16, 0, 0, 0}), 23, 4, 1104),
		27,
		27,
		27,
	)
	a8 := xaSimdLdq(xaSimdLdq(a7, 0, 7, 72), 11, 0, 0)
	a9 := xaSimdLdq(xaAsm(a8, movRi(8, 1152921487695413247), andRr(11, 8)), 9, 0, 8)
	a10 := xaSimdStq(xaAsm(a9, movRi(8, 1152921487695413244), andRr(9, 8)), 4, 1064, 9)
	a11 := xaSimdStq(xaAsm(a10, movRr(10, 9), shrRi(10, 2), addRr(10, 9)), 4, 1072, 10)
	a12 := xaSimdStq(xaSimdLdq(xaSimdStq(xaSimdLdq(a11, 8, 0, 16), 4, 1040, 8), 8, 0, 24), 4, 1048, 8)
	return xaAsm(a12, xorRr(14, 14), xorRr(3, 3), xorRr(5, 5))
}

// local
func xaSimdCc16Adv(acc any) any {
	return xaSimdStq(
		xaAsm(xaSimdLdq(xaAsm(acc, addRi(6, 1024), addRi(7, 1024)), 0, 4, 1080), subRi(0, 1024)),
		4,
		1080,
		0,
	)
}

// local
func xaSimdCc16Body(acc any) any {
	a0 := xaSimdLdq(xaSimdLdq(acc, 1, 7, 16), 6, 7, 24)
	a1 := xaSimdLdq(xaSimdPolyBuf(a0, ".Lcz16_aad"), 0, 4, 1056)
	a2 := xaSimdLdq(xaSimdLdq(xaSimdLdq(a1, 6, 0, 32), 7, 0, 48), 8, 0, 40)
	a3 := xaSimdStq(
		xaAsm(
			xaSimdLdq(xaAsm(xaSimdStq(a2, 4, 1080, 8), movRr(1, 7)), 8, 0, 64),
			testRr(8, 8),
			cmovcc("ne", 1, 6),
		),
		4,
		1096,
		1,
	)
	a4 := xaAsm(xaSimdLdq(a3, 0, 4, 1080), cmpRi(0, 1024), jcc("b", ".Lcz16_tail"))
	a5 := xaSimdP5StoreH(
		xaSimdP5Steps(
			xaSimdP5Addchunk(
				xaSimdP5LoadState(
					xaSimdP5Init(xaSimdCc16Adv(xaSimdCc16Batch(a4, ".Lcz16_b0", nil))),
					2112,
					2432,
				),
			),
			7,
		),
	)
	a6 := xaAsm(
		xaSimdLdq(xaAsm(a5, label(".Lcz16_lp")), 0, 4, 1080),
		cmpRi(0, 1024),
		jcc("b", ".Lcz16_pfin"),
	)
	a7 := xaAsm(
		xaSimdP5StoreH(
			xaSimdP5Steps(
				xaSimdP5LoadState(xaSimdCc16Adv(xaSimdCc16Batch(a6, ".Lcz16_b1", nil)), 2112, 2432),
				8,
			),
		),
		jmp(".Lcz16_lp"),
	)
	a7b := xaSimdP5Finish(xaAsm(a7, label(".Lcz16_pfin")))
	a8 := xaAsm(
		xaSimdLdq(xaAsm(a7b, label(".Lcz16_tail")), 0, 4, 1080),
		cmpRi(0, 0),
		jcc("e", ".Lcz16_hr"),
	)
	a9 := xaAsm(
		xaSimdLdq(xaSimdCc16Batch(a8, ".Lcz16_bt", true), 0, 4, 1080),
		movRr(9, 4),
		label(".Lcz16_t8"),
		cmpRi(0, 8),
		jcc("b", ".Lcz16_t1"),
		movRm(10, 6, 0),
	)
	a10 := xaAsm(
		xaSimdXorqM(a9, 10, 9, 0),
		movMr(7, 0, 10),
		addRi(6, 8),
		addRi(7, 8),
		addRi(9, 8),
		subRi(0, 8),
		jmp(".Lcz16_t8"),
		label(".Lcz16_t1"),
		cmpRi(0, 0),
		jcc("e", ".Lcz16_hr"),
		label(".Lcz16_t1l"),
		movzxRm8(10, 6, 0),
		movzxRm8(2, 9, 0),
		xorRr(10, 2),
		movMr8(7, 0, 10),
		addRi(6, 1),
		addRi(7, 1),
		addRi(9, 1),
		subRi(0, 1),
		jcc("ne", ".Lcz16_t1l"),
		label(".Lcz16_hr"),
	)
	a11 := xaSimdLdq(xaSimdAddqM(xaSimdLdq(xaSimdLdq(a10, 0, 4, 1056), 6, 0, 40), 6, 4, 1096), 0, 4, 1056)
	a12 := xaSimdPolyBuf(xaAsm(a11, subRr(6, 1)), ".Lcz16_ct")
	a13 := xaSimdLdq(xaSimdStq(xaSimdLdq(xaSimdLdq(a12, 0, 4, 1056), 8, 0, 24), 4, 1024, 8), 8, 0, 40)
	return xaSimdPolyBlk(xaSimdStq(a13, 4, 1032, 8), 4, 1024)
}

// local
func xaRtAeadChacha20Avx512Onto(acc any) any {
	a0 := xaSimdCc16Body(xaSimdCc16Setup(acc))
	a1 := xaSimdAdcRi8(xaAsm(a0, movRr(8, 14), addRi(8, 5), movRr(9, 3)), 9, 0)
	a2 := xaAsm(xaSimdAdcRi8(a1, 5, 0), shrRi(5, 2), cmovcc("ne", 14, 8), cmovcc("ne", 3, 9))
	a3 := xaSimdAdcqM(xaSimdAddqM(a2, 14, 4, 1040), 3, 4, 1048)
	a4 := xaSimdLdq(xaSimdLdq(xaSimdLdq(a3, 0, 4, 1056), 2, 0, 56), 8, 0, 64)
	a5 := xaAsm(
		xaSimdStq(xaSimdStq(xaAsm(a4, testRr(8, 8), jcc("ne", ".Lcz16_chk")), 2, 0, 14), 2, 8, 3),
		movRi(8, 1),
		jmp(".Lcz16_ex"),
		label(".Lcz16_chk"),
	)
	a6 := xaAsm(
		xaSimdXorqM(xaSimdXorqM(a5, 14, 2, 0), 3, 2, 8),
		movRi(8, 1),
		orRr(14, 3),
		jcc("e", ".Lcz16_ex"),
	)
	a7 := xaAsm(xaSimdLdq(xaSimdLdq(a6, 1, 0, 40), 7, 0, 48), xorRr(0, 0))
	a8 := xaSimdWipe64(
		xaSimdZxor(xaAsm(xaSimdEmit(a7, []any{243, 170}), xorRr(8, 8), label(".Lcz16_ex")), 0, 0, 0),
		0,
		43,
	)
	a9 := xaSimdZeroHiZmms(xaSimdVzeroall(a8), 16, 30)
	return xaAsm(
		a9,
		movRr(0, 8),
		xorRr(11, 11),
		xorRr(10, 10),
		xorRr(9, 9),
		xorRr(8, 8),
		xorRr(2, 2),
		xorRr(1, 1),
		xorRr(6, 6),
		xorRr(7, 7),
		addRi(4, 2752),
		pop(14),
		pop(5),
		pop(3),
		ret(),
	)
}

// local
func xaSimdSha512Load(acc any, i any) any {
	if (i > 3) {
		return acc
	} else {
		off := (32 * i)
		a0 := xaSimdYpshufb(xaSimdYld64(acc, i, 6, off), i, i, 15)
		a1 := xaSimdYst64(xaSimdYpaddqm(a0, 4, i, 15, off), 4, off, 4)
		return xaSimdSha512Load(a1, (i + 1))
	}
}

// Emit 4-word schedule step `s` (0..15) for words 4s+16..4s+19 into ring ymm(s mod 4), storing W+K at [rsp+128+32s].
// local
func xaSimdSha512Sched4(acc any, s any) any {
	y0 := alMod(s, 4)
	y1 := alMod((s + 1), 4)
	y2 := alMod((s + 2), 4)
	y3 := alMod((s + 3), 4)
	off := (128 + (32 * s))
	a0 := xaSimdYalignq(xaSimdYalignq(acc, 4, y1, y0, 1), 5, y3, y2, 1)
	a1 := xaSimdYtern(
		xaSimdYsrlq(xaSimdYprorq(xaSimdYprorq(a0, 1, 6, 4, 1), 1, 7, 4, 8), 1, 8, 4, 7),
		1,
		6,
		7,
		8,
		150,
	)
	a2 := xaSimdYpaddq(xaSimdYpaddq(a1, y0, y0, 5), y0, y0, 6)
	a3 := xaSimdYext128(a2, 4, y3, 1)
	a4 := xaSimdXpaddq(
		xaSimdYtern(
			xaSimdYsrlq(xaSimdYprorq(xaSimdYprorq(a3, 0, 6, 4, 19), 0, 7, 4, 61), 0, 8, 4, 6),
			0,
			6,
			7,
			8,
			150,
		),
		6,
		6,
		y0,
	)
	a5 := xaSimdYext128(
		xaSimdYtern(
			xaSimdYsrlq(xaSimdYprorq(xaSimdYprorq(a4, 0, 7, 6, 19), 0, 8, 6, 61), 0, 9, 6, 6),
			0,
			7,
			8,
			9,
			150,
		),
		5,
		y0,
		1,
	)
	a6 := xaSimdYins128(xaSimdXpaddq(a5, 7, 7, 5), y0, 6, 7, 1)
	return xaSimdYst64(xaSimdYpaddqm(a6, 4, y0, 15, off), 4, off, 4)
}

// Critical-path-minimal SHA-512 round: Ch(e,f,g) = ((f^g)&e)^g and T2 = Sigma0(a) + Maj(a,b,c) run in parallel
// with Sigma1(e) so both e->new_e and a->new_a take only 5 cycles instead of 8.
// local
func xaSimdSha512Rnd(acc any, t any, sv any, bc any, ab any) any {
	a := nth(0, sv)
	b := nth(1, sv)
	c := nth(2, sv)
	d := nth(3, sv)
	e := nth(4, sv)
	f := nth(5, sv)
	g := nth(6, sv)
	h := nth(7, sv)
	a0 := xaAsm(xaSimdAddqM(acc, h, 4, (8 * t)), movRr(ab, f), xorRr(ab, g))
	a1 := xaSimdRorx(xaSimdRorx(a0, 10, e, 14), 11, e, 18)
	a2 := xaAsm(a1, andRr(ab, e), xorRr(10, 11))
	a3 := xaAsm(
		xaSimdRorx(a2, 11, e, 41),
		xorRr(ab, g),
		xorRr(10, 11),
		addRr(h, ab),
		addRr(h, 10),
		addRr(d, h),
	)
	a4 := xaSimdRorx(xaSimdRorx(a3, 10, a, 28), 11, a, 34)
	a5 := xaAsm(a4, movRr(ab, a), xorRr(ab, b), xorRr(10, 11))
	a6 := xaAsm(
		xaSimdRorx(a5, 11, a, 39),
		andRr(bc, ab),
		xorRr(10, 11),
		xorRr(bc, b),
		addRr(10, bc),
		addRr(h, 10),
	)
	return a6
}

// local
func xaSimdSha512Rot(sv any) any {
	return []any{
		nth(7, sv),
		nth(0, sv),
		nth(1, sv),
		nth(2, sv),
		nth(3, sv),
		nth(4, sv),
		nth(5, sv),
		nth(6, sv),
	}
}

// local
func xaSimdPushN(acc any, xs any, n any) any {
	if ((n == 0) || (xs == nil)) {
		return alCons(acc, xs)
	} else {
		return xaSimdPushN(alCons(alHead(xs), acc), alTail(xs), (n - 1))
	}
}

// local
func xaSimdInterleave(acc any, r any, v any) any {
	if ((r == nil) && (v == nil)) {
		return acc
	} else {
		pr := xaSimdPushN(acc, r, 3)
		pv := xaSimdPushN(alHead(pr), v, 1)
		return xaSimdInterleave(alHead(pv), alTail(pr), alTail(pv))
	}
}

// local
func xaSimdSha512Rounds(acc any, t any, sv any, bc any, ab any) any {
	if (t > 79) {
		return acc
	} else {
		sv1 := xaSimdSha512Rot(sv)
		sv2 := xaSimdSha512Rot(sv1)
		sv3 := xaSimdSha512Rot(sv2)
		sv4 := xaSimdSha512Rot(sv3)
		r := reverse(
			xaSimdSha512Rnd(
				xaSimdSha512Rnd(
					xaSimdSha512Rnd(xaSimdSha512Rnd(nil, t, sv, bc, ab), (t + 1), sv1, ab, bc),
					(t + 2),
					sv2,
					bc,
					ab,
				),
				(t + 3),
				sv3,
				ab,
				bc,
			),
		)
		v := func() any { if (t < 64) { return reverse(xaSimdSha512Sched4(nil, alDiv(t, 4))) }; return nil }()
		return xaSimdSha512Rounds(xaSimdInterleave(acc, r, v), (t + 4), sv4, bc, ab)
	}
}

// local
func xaSimdSha512Loadst(acc any, regs any, i any) any {
	if (regs == nil) {
		return acc
	} else {
		return xaSimdSha512Loadst(xaSimdLdq(acc, alHead(regs), 14, (8 * i)), alTail(regs), (i + 1))
	}
}

// local
func xaSimdSha512Addback(acc any, regs any, i any) any {
	if (regs == nil) {
		return acc
	} else {
		return xaSimdSha512Addback(
			xaSimdGm(acc, []any{1}, alHead(regs), 14, (8 * i), nil),
			alTail(regs),
			(i + 1),
		)
	}
}

// local
func xaSimdWipe32(acc any, off any, n any) any {
	if (n == 0) {
		return acc
	} else {
		return xaSimdWipe32(xaSimdYst64(acc, 4, off, 0), (off + 32), (n - 1))
	}
}

// local
func xaRtSha512Avx512Onto(acc any) any {
	sv := []any{0, 3, 1, 2, 6, 7, 8, 9}
	a0 := xaAsm(
		acc,
		label("rt_sha512_blocks_avx512"),
		push(3),
		push(5),
		push(14),
		push(15),
		subRi(4, 712),
		movRr(15, 1),
	)
	a1 := xaSimdStq(xaSimdStq(xaSimdStq(a0, 4, 672, 7), 4, 680, 6), 4, 688, 2)
	a2 := xaSimdYld64(
		xaSimdStoreU32s(
			a1,
			0,
			640,
			[]any{67438087, 66051, 202182159, 134810123, 67438087, 66051, 202182159, 134810123},
		),
		15,
		4,
		640,
	)
	a3 := xaAsm(a2, label(".Lsha512z_blk"), movRm(6, 4, 680))
	a4 := xaSimdSha512Loadst(xaAsm(xaSimdSha512Load(a3, 0), movRm(14, 4, 672)), sv, 0)
	a5 := xaSimdSha512Rounds(xaAsm(a4, movRr(5, 3), xorRr(5, 1)), 0, sv, 5, 14)
	a6 := xaSimdSha512Addback(xaAsm(a5, movRm(14, 4, 672)), sv, 0)
	a7 := xaAsm(
		a6,
		movRm(0, 4, 680),
		addRi(0, 128),
		movMr(4, 680, 0),
		movRm(0, 4, 688),
		subRi(0, 1),
		movMr(4, 688, 0),
		jcc("ne", ".Lsha512z_blk"),
		vpxorYyy(0, 0, 0),
	)
	return xaAsm(
		xaSimdVzeroall(xaSimdWipe32(a7, 0, 22)),
		xorRr(10, 10),
		xorRr(11, 11),
		xorRr(9, 9),
		xorRr(8, 8),
		xorRr(7, 7),
		xorRr(6, 6),
		xorRr(2, 2),
		xorRr(1, 1),
		movRi(0, 1),
		addRi(4, 712),
		pop(15),
		pop(14),
		pop(5),
		pop(3),
		ret(),
	)
}

// local
func xaSimdRkStep(acc any, dst any, src any, rcon any, shuf any, off any) any {
	a1 := xaSimdAeskeygen(acc, 1, src, rcon)
	a2 := xaAsm(a1, pshufdXxi(1, 1, shuf), movdqaXx(2, dst))
	a3 := xaAsm(xaSimdPslldq(a2, 2, 4), pxorXx(dst, 2))
	a4 := xaAsm(xaSimdPslldq(a3, 2, 4), pxorXx(dst, 2))
	return xaAsm(xaSimdPslldq(a4, 2, 4), pxorXx(dst, 2), pxorXx(dst, 1), movdquMx(4, off, dst))
}

// local
func xaSimdAes256ExpLp(acc any, rcons any, off any) any {
	a1 := xaSimdRkStep(acc, 0, 3, alHead(rcons), 255, off)
	if (alTail(rcons) == nil) {
		return a1
	} else {
		return xaSimdAes256ExpLp(xaSimdRkStep(a1, 3, 0, 0, 170, (off + 16)), alTail(rcons), (off + 32))
	}
}

// Expand AES-256 key at `[base + disp]` into `[rsp + 0..239]`.
// local
func xaSimdAes256Expand(acc any, base any, disp any) any {
	return xaSimdAes256ExpLp(
		xaAsm(
			acc,
			movdquXm(0, base, disp),
			movdquXm(3, base, (disp + 16)),
			movdquMx(4, 0, 0),
			movdquMx(4, 16, 3),
		),
		[]any{1, 2, 4, 8, 16, 32, 64},
		32,
	)
}

// local
func xaSimdEnc1Lp(acc any, blk any, off any) any {
	if (off == 224) {
		return xaSimdAesenclast(xaAsm(acc, movdquXm(15, 4, 224)), blk, 15)
	} else {
		return xaSimdEnc1Lp(xaSimdAesenc(xaAsm(acc, movdquXm(15, 4, off)), blk, 15), blk, (off + 16))
	}
}

// local
func xaSimdEnc1(acc any, blk any) any {
	return xaSimdEnc1Lp(xaAsm(acc, movdquXm(15, 4, 0), pxorXx(blk, 15)), blk, 16)
}

// local
func xaSimdEnc4Lp(acc any, off any) any {
	if (off == 224) {
		a0 := xaAsm(acc, movdquXm(15, 4, 224))
		a1 := xaSimdAesenclast(xaSimdAesenclast(a0, 0, 15), 1, 15)
		return xaSimdAesenclast(xaSimdAesenclast(a1, 2, 15), 3, 15)
	} else {
		a0 := xaAsm(acc, movdquXm(15, 4, off))
		a1 := xaSimdAesenc(xaSimdAesenc(a0, 0, 15), 1, 15)
		return xaSimdEnc4Lp(xaSimdAesenc(xaSimdAesenc(a1, 2, 15), 3, 15), (off + 16))
	}
}

// local
func xaSimdEnc4(acc any) any {
	return xaSimdEnc4Lp(
		xaAsm(acc, movdquXm(15, 4, 0), pxorXx(0, 15), pxorXx(1, 15), pxorXx(2, 15), pxorXx(3, 15)),
		16,
	)
}

// Two-step Montgomery POLYVAL reduction: dst = mont_red(lo, hi) with POLY at xmm7 (`low64 = 0xC200000000000000`).
// Clobbers lo, hi, t.
// local
func xaSimdPvRed(acc any, dst any, lo any, hi any, t any) any {
	a0 := xaSimdPclmul(xaAsm(acc, movdqaXx(t, lo)), t, 7, 0)
	a1 := xaAsm(a0, pshufdXxi(lo, lo, 78), pxorXx(lo, t))
	a2 := xaSimdPclmul(xaAsm(a1, movdqaXx(t, lo)), t, 7, 0)
	return xaAsm(a2, pshufdXxi(lo, lo, 78), pxorXx(hi, lo), pxorXx(hi, t), movdqaXx(dst, hi))
}

// Single-block POLYVAL multiply: dst = polyval_mul(a, b) (xmm7 = POLY, clobbers xmm0..xmm4).
// local
func xaSimdPvMul(acc any, dst any, a any, b any) any {
	a0 := xaSimdPclmul(xaAsm(acc, movdqaXx(0, a)), 0, b, 0)
	a1 := xaSimdPclmul(xaAsm(a0, movdqaXx(1, a)), 1, b, 17)
	a2 := xaSimdPclmul(
		xaAsm(a1, pshufdXxi(2, a, 78), pxorXx(2, a), pshufdXxi(3, b, 78), pxorXx(3, b)),
		2,
		3,
		0,
	)
	a3 := xaAsm(a2, pxorXx(2, 0), pxorXx(2, 1), movdqaXx(3, 2))
	a4 := xaAsm(xaSimdPslldq(a3, 3, 8), pxorXx(0, 3))
	a5 := xaAsm(xaSimdEmit(a4, []any{102, 15, 115, 218, 8}), pxorXx(1, 2))
	return xaSimdPvRed(a5, dst, 0, 1, 4)
}

// Accumulate one Karatsuba term `(blk * [rsp+hoff])` into lo=xmm12, hi=xmm13, mid=xmm14 (`first` initializes).
// local
func xaSimdPvAcc(acc any, blk any, hoff any, moff any, first any) any {
	a0 := xaSimdPclmul(xaAsm(acc, movdquXm(4, 4, hoff), movdqaXx(5, blk)), 5, 4, 0)
	a1 := xaSimdPclmul(xaAsm(a0, movdqaXx(6, blk)), 6, 4, 17)
	a2 := xaSimdPclmul(xaAsm(a1, movdquXm(4, 4, moff), pshufdXxi(15, blk, 78), pxorXx(15, blk)), 15, 4, 0)
	if alTruthy(first) {
		return xaAsm(a2, movdqaXx(12, 5), movdqaXx(13, 6), movdqaXx(14, 15))
	} else {
		return xaAsm(a2, pxorXx(12, 5), pxorXx(13, 6), pxorXx(14, 15))
	}
}

// Finish Karatsuba fold of xmm12/13/14 and 2-step Montgomery reduction into xmm10.
// local
func xaSimdPvFold4(acc any) any {
	a0 := xaAsm(acc, pxorXx(14, 12), pxorXx(14, 13), movdqaXx(4, 14))
	a1 := xaAsm(xaSimdPslldq(a0, 4, 8), pxorXx(12, 4))
	a2 := xaAsm(xaSimdEmit(a1, []any{102, 65, 15, 115, 222, 8}), pxorXx(13, 14))
	return xaSimdPvRed(a2, 10, 12, 13, 4)
}

// 4-lane ZMM POLYVAL multiply-accumulate of `src` by H-quad `qreg` into lo=zmm8, hi=zmm9, mid=zmm14 (`first` initializes).
// local
func xaSimdZpvAcc(acc any, src any, qreg any, first any) any {
	if alTruthy(first) {
		a0 := xaSimdZclmul(xaSimdZclmul(acc, 8, src, qreg, 0), 9, src, qreg, 17)
		a1 := xaSimdZclmul(xaSimdZclmul(a0, 14, src, qreg, 1), 12, src, qreg, 16)
		return xaSimdZxor(a1, 14, 14, 12)
	} else {
		a0 := xaSimdZclmul(xaSimdZclmul(acc, 11, src, qreg, 0), 12, src, qreg, 17)
		a1 := xaSimdZxor(xaSimdZxor(a0, 8, 8, 11), 9, 9, 12)
		a2 := xaSimdZclmul(xaSimdZclmul(a1, 11, src, qreg, 1), 12, src, qreg, 16)
		return xaSimdZtern(a2, 14, 11, 12, 150)
	}
}

// Fold zmm14 into zmm8/zmm9, 2-step ZMM Montgomery reduce by zmm26 (POLY), horizontal XOR 4 lanes into xmm10.
// local
func xaSimdZpvFold(acc any) any {
	a0 := xaSimdZsrldq(xaSimdZslldq(acc, 12, 14, 8), 14, 14, 8)
	a1 := xaSimdZxor(xaSimdZxor(a0, 8, 8, 12), 9, 9, 14)
	a2 := xaSimdZxor(xaSimdZpshufd(xaSimdZclmul(a1, 12, 8, 26, 0), 8, 8, 78), 8, 8, 12)
	a3 := xaSimdZtern(xaSimdZpshufd(xaSimdZclmul(a2, 12, 8, 26, 0), 8, 8, 78), 9, 8, 12, 150)
	a4 := xaSimdZxor(xaSimdZshuf64(a3, 12, 9, 9, 238), 9, 9, 12)
	a5 := xaSimdZxor(xaSimdZshuf64(a4, 12, 9, 9, 85), 9, 9, 12)
	a6 := xaSimdZxor(a5, 14, 14, 14)
	return xaSimdXxor(a6, 10, 9, 14)
}

// ZMM lane-wise `dst = a * h` (dst != a, h; h in all lanes, POLY in zmm26; clobbers zmm11, zmm12, zmm14).
// local
func xaSimdZpvMul(acc any, dst any, a any, h any) any {
	a0 := xaSimdZclmul(xaSimdZclmul(acc, 11, a, h, 0), dst, a, h, 17)
	a1 := xaSimdZxor(xaSimdZclmul(xaSimdZclmul(a0, 14, a, h, 1), 12, a, h, 16), 14, 14, 12)
	a2 := xaSimdZxor(
		xaSimdZxor(xaSimdZsrldq(xaSimdZslldq(a1, 12, 14, 8), 14, 14, 8), 11, 11, 12),
		dst,
		dst,
		14,
	)
	a3 := xaSimdZxor(xaSimdZpshufd(xaSimdZclmul(a2, 12, 11, 26, 0), 11, 11, 78), 11, 11, 12)
	return xaSimdZtern(xaSimdZpshufd(xaSimdZclmul(a3, 12, 11, 26, 0), 11, 11, 78), dst, 11, 12, 150)
}

// Emit POLYVAL pass over `rcx` bytes at `rsi` into `xmm10`: 16-block ZMM VPCLMULQDQ when flags&64 and len>=256,
// then 4-block XMM PCLMULQDQ, 1-block XMM, and 1..15 zero-padded tail.
// local
func xaSimdPvBuf(acc any, p any) any {
	z0 := xaAsm(
		xaSimdLdq(xaSimdLdq(acc, 0, 4, 464), 0, 0, 72),
		testRi(0, 64),
		jcc("e", alCat(p, "_64")),
		cmpRi(1, 256),
		jcc("b", alCat(p, "_64")),
		movdquXm(0, 4, 368),
		movdquMx(4, 736, 0),
		movdquXm(0, 4, 352),
		movdquMx(4, 752, 0),
		movdquXm(0, 4, 336),
		movdquMx(4, 768, 0),
		movdquXm(0, 4, 320),
		movdquMx(4, 784, 0),
	)
	z1 := xaSimdZld(xaSimdZbcast(xaSimdZbcast(z0, 26, 4, 304), 25, 4, 368), 30, 4, 736)
	z2 := xaSimdZpvMul(xaSimdZpvMul(xaSimdZpvMul(z1, 29, 30, 25), 28, 29, 25), 27, 28, 25)
	z3 := xaSimdXxor(xaSimdZxor(z2, 14, 14, 14), 10, 10, 14)
	z4 := xaAsm(z3, label(alCat(p, "_z256")), cmpRi(1, 256), jcc("b", alCat(p, "_zdn")))
	z5 := xaSimdZld(
		xaSimdZld(xaSimdZld(xaSimdZxor(xaSimdZld(z4, 0, 6, 0), 0, 0, 10), 1, 6, 64), 2, 6, 128),
		3,
		6,
		192,
	)
	z6 := xaSimdZpvFold(
		xaSimdZpvAcc(
			xaSimdZpvAcc(xaSimdZpvAcc(xaSimdZpvAcc(z5, 0, 27, true), 1, 28, nil), 2, 29, nil),
			3,
			30,
			nil,
		),
	)
	z7 := xaAsm(
		xaSimdVzeroupper(
			xaSimdZeroHiZmms(
				xaAsm(z6, addRi(6, 256), subRi(1, 256), jmp(alCat(p, "_z256")), label(alCat(p, "_zdn"))),
				25,
				30,
			),
		),
		movdquXm(7, 4, 304),
		movdquXm(8, 4, 240),
	)
	a0 := xaAsm(
		z7,
		label(alCat(p, "_64")),
		cmpRi(1, 64),
		jcc("b", alCat(p, "_16")),
		movdquXm(0, 6, 0),
		pxorXx(0, 10),
		movdquXm(1, 6, 16),
		movdquXm(2, 6, 32),
		movdquXm(3, 6, 48),
	)
	a1 := xaSimdPvAcc(
		xaSimdPvAcc(xaSimdPvAcc(xaSimdPvAcc(a0, 0, 368, 432, true), 1, 352, 416, nil), 2, 336, 400, nil),
		3,
		320,
		384,
		nil,
	)
	a2 := xaAsm(
		xaSimdPvFold4(a1),
		addRi(6, 64),
		subRi(1, 64),
		jmp(alCat(p, "_64")),
		label(alCat(p, "_16")),
		cmpRi(1, 16),
		jcc("b", alCat(p, "_rem")),
		movdquXm(0, 6, 0),
		pxorXx(10, 0),
	)
	a3 := xaAsm(
		xaSimdPvMul(a2, 10, 10, 8),
		addRi(6, 16),
		subRi(1, 16),
		jmp(alCat(p, "_16")),
		label(alCat(p, "_rem")),
		cmpRi(1, 0),
		jcc("e", alCat(p, "_done")),
		xorRr(0, 0),
	)
	a4 := xaAsm(
		xaSimdStq(xaSimdStq(a3, 4, 288, 0), 4, 296, 0),
		xorRr(9, 9),
		label(alCat(p, "_cp")),
		movzxRm8(0, 6, 0),
		movRr(10, 4),
		addRi(10, 288),
		addRr(10, 9),
		movMr8(10, 0, 0),
		addRi(6, 1),
		addRi(9, 1),
		cmpRr(9, 1),
		jcc("b", alCat(p, "_cp")),
		movdquXm(0, 4, 288),
		pxorXx(10, 0),
	)
	return xaAsm(xaSimdPvMul(a4, 10, 10, 8), label(alCat(p, "_done")))
}

// Broadcast AES-256 round keys [rsp + 0..239] into zmm16..zmm30 (15 round keys).
// local
func xaSimdZLoadRks(acc any, r any) any {
	if (r > 14) {
		return acc
	} else {
		return xaSimdZLoadRks(xaSimdZbcast(acc, (16 + r), 4, (16 * r)), (r + 1))
	}
}

// Emit 14 AES-256 rounds on zmm0..zmm3 using zmm16..zmm30.
// local
func xaSimdZEnc16Lp(acc any, r any) any {
	if (r == 14) {
		return xaSimdZaesenc(
			xaSimdZaesenc(xaSimdZaesenc(xaSimdZaesenc(acc, 0, 0, 30, true), 1, 1, 30, true), 2, 2, 30, true),
			3,
			3,
			30,
			true,
		)
	} else {
		return xaSimdZEnc16Lp(
			xaSimdZaesenc(
				xaSimdZaesenc(
					xaSimdZaesenc(xaSimdZaesenc(acc, 0, 0, (16 + r), nil), 1, 1, (16 + r), nil),
					2,
					2,
					(16 + r),
					nil,
				),
				3,
				3,
				(16 + r),
				nil,
			),
			(r + 1),
		)
	}
}

// local
func xaSimdZEnc16(acc any) any {
	return xaSimdZEnc16Lp(
		xaSimdZxor(xaSimdZxor(xaSimdZxor(xaSimdZxor(acc, 0, 0, 16), 1, 1, 16), 2, 2, 16), 3, 3, 16),
		1,
	)
}

// Emit CTR-LE pass over `rcx` bytes from `rsi` -> `rdi` using counter in `xmm11` (ZMM 16-block when flags&64, else 4-block AES-NI).
// local
func xaSimdSivCtr(acc any, p any) any {
	a0 := xaAsm(
		xaSimdLdq(xaSimdLdq(acc, 0, 4, 464), 0, 0, 72),
		testRi(0, 64),
		jcc("e", alCat(p, "_a4")),
		cmpRi(1, 256),
		jcc("b", alCat(p, "_a4")),
		movdquMx(4, 288, 11),
	)
	a1 := xaSimdZLoadRks(a0, 0)
	a2 := xaSimdZld(
		xaSimdStoreU32s(
			xaSimdZbcast(a1, 13, 4, 288),
			0,
			480,
			[]any{0, 0, 0, 0, 1, 0, 0, 0, 2, 0, 0, 0, 3, 0, 0, 0},
		),
		14,
		4,
		480,
	)
	a3 := xaSimdZbcast(
		xaSimdStoreU32s(xaSimdZaddd(a2, 13, 13, 14), 0, 480, []any{4, 0, 0, 0}),
		15,
		4,
		480,
	)
	a4 := xaAsm(a3, label(alCat(p, "_z16")), cmpRi(1, 256), jcc("b", alCat(p, "_zdn")))
	a5 := xaSimdZaddd(
		xaSimdZaddd(
			xaSimdZaddd(xaSimdZaddd(xaSimdZxor(xaSimdZxor(a4, 14, 14, 14), 0, 13, 14), 1, 0, 15), 2, 1, 15),
			3,
			2,
			15,
		),
		13,
		3,
		15,
	)
	a6 := xaSimdZEnc16(a5)
	a7 := xaSimdZst(
		xaSimdZxorm(
			xaSimdZst(
				xaSimdZxorm(
					xaSimdZst(xaSimdZxorm(xaSimdZst(xaSimdZxorm(a6, 0, 0, 6, 0), 7, 0, 0), 1, 1, 6, 64), 7, 64, 1),
					2,
					2,
					6,
					128,
				),
				7,
				128,
				2,
			),
			3,
			3,
			6,
			192,
		),
		7,
		192,
		3,
	)
	a8 := xaAsm(
		xaSimdVzeroupper(
			xaSimdZeroHiZmms(
				xaAsm(
					a7,
					addRi(6, 256),
					addRi(7, 256),
					subRi(1, 256),
					jmp(alCat(p, "_z16")),
					label(alCat(p, "_zdn")),
				),
				16,
				30,
			),
		),
		movdqaXx(11, 13),
	)
	a9 := xaAsm(
		a8,
		label(alCat(p, "_a4")),
		movdquXm(5, 4, 448),
		label(alCat(p, "_64")),
		cmpRi(1, 64),
		jcc("b", alCat(p, "_16")),
		movdqaXx(0, 11),
	)
	a10 := xaSimdPaddd(
		xaAsm(
			xaSimdPaddd(
				xaAsm(xaSimdPaddd(xaAsm(xaSimdPaddd(a9, 11, 5), movdqaXx(1, 11)), 11, 5), movdqaXx(2, 11)),
				11,
				5,
			),
			movdqaXx(3, 11),
		),
		11,
		5,
	)
	a11 := xaAsm(
		xaSimdEnc4(a10),
		movdquXm(4, 6, 0),
		pxorXx(0, 4),
		movdquMx(7, 0, 0),
		movdquXm(4, 6, 16),
		pxorXx(1, 4),
		movdquMx(7, 16, 1),
		movdquXm(4, 6, 32),
		pxorXx(2, 4),
		movdquMx(7, 32, 2),
		movdquXm(4, 6, 48),
		pxorXx(3, 4),
		movdquMx(7, 48, 3),
		addRi(6, 64),
		addRi(7, 64),
		subRi(1, 64),
		jmp(alCat(p, "_64")),
		label(alCat(p, "_16")),
		cmpRi(1, 16),
		jcc("b", alCat(p, "_rem")),
		movdqaXx(0, 11),
	)
	a12 := xaAsm(
		xaSimdEnc1(xaSimdPaddd(a11, 11, 5), 0),
		movdquXm(4, 6, 0),
		pxorXx(0, 4),
		movdquMx(7, 0, 0),
		addRi(6, 16),
		addRi(7, 16),
		subRi(1, 16),
		jmp(alCat(p, "_16")),
		label(alCat(p, "_rem")),
		cmpRi(1, 0),
		jcc("e", alCat(p, "_done")),
		movdqaXx(0, 11),
	)
	a13 := xaAsm(
		xaSimdEnc1(a12, 0),
		movdquMx(4, 288, 0),
		xorRr(9, 9),
		label(alCat(p, "_cp")),
		movzxRm8(0, 6, 0),
		movRr(10, 4),
		addRi(10, 288),
		addRr(10, 9),
		movzxRm8(2, 10, 0),
		xorRr(0, 2),
		movMr8(7, 0, 0),
		addRi(6, 1),
		addRi(7, 1),
		addRi(9, 1),
		cmpRr(9, 1),
		jcc("b", alCat(p, "_cp")),
		label(alCat(p, "_done")),
	)
	return a13
}

// Derive auth_key ([rsp+240], xmm8) and enc_key ([rsp+256..287]) from key_gen_key + nonce, then expand enc_key and H^1..H^4.
// local
func xaSimdSivSetup(acc any) any {
	a0 := xaSimdStq(
		xaAsm(acc, label("rt_aead_aes256_gcm_siv_hw"), push(3), push(5), push(14), subRi(4, 1120)),
		4,
		464,
		7,
	)
	a1 := xaSimdAes256Expand(xaSimdLdq(a0, 7, 7, 0), 7, 0)
	a2 := xaAsm(
		xaSimdLdq(xaSimdLdq(a1, 0, 4, 464), 6, 0, 8),
		xorRr(0, 0),
		movMr32(4, 288, 0),
		movRm32(0, 6, 0),
		movMr32(4, 292, 0),
		movRm32(0, 6, 4),
		movMr32(4, 296, 0),
		movRm32(0, 6, 8),
		movMr32(4, 300, 0),
	)
	a3 := xaAsm(
		xaSimdStoreU32s(a2, 0, 448, []any{1, 0, 0, 0}),
		movdquXm(5, 4, 448),
		movdquXm(0, 4, 288),
		movdqaXx(1, 0),
	)
	a4 := xaSimdPaddd(
		xaAsm(xaSimdPaddd(xaAsm(xaSimdPaddd(a3, 1, 5), movdqaXx(2, 1)), 2, 5), movdqaXx(3, 2)),
		3,
		5,
	)
	a5 := xaSimdPaddd(xaAsm(xaSimdPaddd(xaAsm(a4, movdqaXx(8, 3)), 8, 5), movdqaXx(9, 8)), 9, 5)
	a6 := xaSimdEnc1(xaSimdEnc1(xaSimdEnc4(a5), 8), 9)
	a7 := xaAsm(
		xaSimdPunpcklqdq(xaSimdPunpcklqdq(xaSimdPunpcklqdq(a6, 0, 1), 2, 3), 8, 9),
		movdquMx(4, 240, 0),
		movdquMx(4, 256, 2),
		movdquMx(4, 272, 8),
	)
	a8 := xaSimdAes256Expand(a7, 4, 256)
	a9 := xaAsm(
		xaSimdStoreU32s(a8, 0, 304, []any{0, -1040187392, 0, 0}),
		movdquXm(7, 4, 304),
		movdquXm(8, 4, 240),
		movdquMx(4, 320, 8),
		pshufdXxi(0, 8, 78),
		pxorXx(0, 8),
		movdquMx(4, 384, 0),
	)
	a10 := xaAsm(
		xaSimdPvMul(a9, 9, 8, 8),
		movdquMx(4, 336, 9),
		pshufdXxi(0, 9, 78),
		pxorXx(0, 9),
		movdquMx(4, 400, 0),
	)
	a11 := xaAsm(
		xaSimdPvMul(a10, 9, 9, 8),
		movdquMx(4, 352, 9),
		pshufdXxi(0, 9, 78),
		pxorXx(0, 9),
		movdquMx(4, 416, 0),
	)
	a12 := xaAsm(
		xaSimdPvMul(a11, 9, 9, 8),
		movdquMx(4, 368, 9),
		pshufdXxi(0, 9, 78),
		pxorXx(0, 9),
		movdquMx(4, 432, 0),
	)
	return xaAsm(a12, pxorXx(10, 10))
}

// Finalize POLYVAL length block, XOR nonce, mask bit 127, and encrypt under rk_enc into xmm10.
// local
func xaSimdSivTag(acc any) any {
	a0 := xaSimdLdq(xaSimdLdq(xaSimdLdq(acc, 0, 4, 464), 8, 0, 24), 9, 0, 40)
	a1 := xaAsm(a0, shlRi(8, 3), shlRi(9, 3))
	a2 := xaAsm(xaSimdStq(xaSimdStq(a1, 4, 288, 8), 4, 296, 9), movdquXm(0, 4, 288), pxorXx(10, 0))
	a3 := xaSimdPvMul(a2, 10, 10, 8)
	a4 := xaAsm(
		xaSimdLdq(xaSimdLdq(a3, 0, 4, 464), 6, 0, 8),
		movRm(8, 6, 0),
		movMr(4, 288, 8),
		movRm32(8, 6, 8),
		movMr(4, 296, 8),
		movdquXm(0, 4, 288),
		pxorXx(10, 0),
	)
	a5 := xaSimdPand(
		xaAsm(xaSimdStoreU32s(a4, 0, 288, []any{-1, -1, -1, 2147483647}), movdquXm(0, 4, 288)),
		10,
		0,
	)
	return xaSimdEnc1(a5, 10)
}

// Emit `rt_aead_aes256_gcm_siv_hw(rdi = ctx) -> rax = 1 ok / 0 tag mismatch`.
// local
func xaRtAeadSivOnto(acc any) any {
	a0 := xaSimdSivSetup(acc)
	a1 := xaAsm(xaSimdLdq(xaSimdLdq(a0, 0, 4, 464), 8, 0, 64), testRr(8, 8), jcc("ne", ".Lsiv_open"))
	a2 := xaSimdPvBuf(xaSimdLdq(xaSimdLdq(xaSimdLdq(a1, 0, 4, 464), 6, 0, 16), 1, 0, 24), ".Lsiv_sa")
	a3 := xaSimdPvBuf(xaSimdLdq(xaSimdLdq(xaSimdLdq(a2, 0, 4, 464), 6, 0, 32), 1, 0, 40), ".Lsiv_sp")
	a4 := xaAsm(xaSimdSivTag(a3), movRm(0, 4, 464), movRm(2, 0, 56), movdquMx(2, 0, 10))
	a5 := xaSimdPor(
		xaAsm(
			xaSimdStoreU32s(a4, 0, 288, []any{0, 0, 0, -2147483648}),
			movdqaXx(11, 10),
			movdquXm(0, 4, 288),
		),
		11,
		0,
	)
	a6 := xaSimdSivCtr(
		xaSimdLdq(xaSimdLdq(xaSimdLdq(xaSimdLdq(a5, 0, 4, 464), 6, 0, 32), 1, 0, 40), 7, 0, 48),
		".Lsiv_sc",
	)
	a7 := xaAsm(a6, movRi(8, 1), jmp(".Lsiv_exit"))
	a8 := xaAsm(
		xaSimdLdq(xaSimdLdq(xaAsm(a7, label(".Lsiv_open")), 0, 4, 464), 2, 0, 56),
		movdquXm(11, 2, 0),
	)
	a9 := xaSimdPor(
		xaAsm(xaSimdStoreU32s(a8, 0, 288, []any{0, 0, 0, -2147483648}), movdquXm(0, 4, 288)),
		11,
		0,
	)
	a10 := xaSimdSivCtr(
		xaSimdLdq(xaSimdLdq(xaSimdLdq(xaSimdLdq(a9, 0, 4, 464), 6, 0, 32), 1, 0, 40), 7, 0, 48),
		".Lsiv_oc",
	)
	a11 := xaSimdPvBuf(
		xaAsm(xaSimdLdq(xaSimdLdq(xaSimdLdq(a10, 0, 4, 464), 6, 0, 16), 1, 0, 24), pxorXx(10, 10)),
		".Lsiv_oa",
	)
	a12 := xaSimdPvBuf(xaSimdLdq(xaSimdLdq(xaSimdLdq(a11, 0, 4, 464), 6, 0, 48), 1, 0, 40), ".Lsiv_op")
	a13 := xaAsm(
		xaSimdSivTag(a12),
		movdquMx(4, 288, 10),
		movRm(0, 4, 464),
		movRm(2, 0, 56),
		movRm(14, 4, 288),
		movRm(3, 4, 296),
	)
	a14 := xaAsm(
		xaSimdXorqM(xaSimdXorqM(a13, 14, 2, 0), 3, 2, 8),
		movRi(8, 1),
		orRr(14, 3),
		jcc("e", ".Lsiv_exit"),
	)
	a15 := xaAsm(xaSimdLdq(xaSimdLdq(a14, 1, 0, 40), 7, 0, 48), xorRr(0, 0))
	a16 := xaAsm(xaSimdEmit(a15, []any{243, 170}), xorRr(8, 8), label(".Lsiv_exit"))
	a17 := xaSimdZeroXmms(xaSimdWipe16(xaAsm(a16, pxorXx(1, 1)), 0, 70), 0)
	return xaAsm(
		a17,
		movRr(0, 8),
		xorRr(11, 11),
		xorRr(10, 10),
		xorRr(9, 9),
		xorRr(8, 8),
		xorRr(2, 2),
		xorRr(1, 1),
		xorRr(6, 6),
		xorRr(7, 7),
		addRi(4, 1120),
		pop(14),
		pop(5),
		pop(3),
		ret(),
	)
}

func xaRtAeadSimdX64Ir() any {
	return reverse(
		func() any {
			__th_1 := nil
			__th_2 := xaRtAeadChacha20Avx512Onto(__th_1)
			__th_3 := xaRtSha512Avx512Onto(__th_2)
			return xaRtAeadSivOnto(__th_3)
		}(),
	)
}

