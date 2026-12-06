// [Alien pure view (go) | 68 fns, 0 structs | 0 effectful]
package alien

// Alien semantics helpers used below
type AlPair struct {
	Head any
	Tail any
}

func alTruthy(x any) bool { return x != nil && x != false } // only nil is false (0, "", [] are true)
func alMod(a, b int64) int64 { m := a % b; if m != 0 && (m < 0) != (b < 0) { return m + b }; return m } // floored
func alShr(a, b int64) int64 { return a >> (uint(b) & 63) }
func alCat(parts ...any) string { out := ""; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }

// Concatenate a list of raw byte integers into a binary string for `(ascii ...)`.
// local
func xaAeadBytesLoop(bs any, acc any) any {
	if (bs == nil) {
		return bytesConcat(reverse(acc))
	} else {
		return xaAeadBytesLoop(alTail(bs), alCons(bytesByte(alHead(bs)), acc))
	}
}

// Emit raw x86-64 instruction bytes onto an xa-asm accumulator.
// local
func xaAeadEmitBytes(acc any, bs any) any {
	return xaAsm(acc, ascii(xaAeadBytesLoop(bs, nil)))
}

// Store a list of 32-bit little-endian words to `[rsp + off]` using scratch GPR `tmp`.
// local
func xaAeadStoreU32s(acc any, tmp any, off any, ws any) any {
	if (ws == nil) {
		return acc
	} else {
		return xaAeadStoreU32s(
			xaAsm(acc, movRi(tmp, alHead(ws)), movMr32(4, off, tmp)),
			tmp,
			(off + 4),
			alTail(ws),
		)
	}
}

// Materialize a 128-bit constant via instructions into `[rsp + off]` and load into `xmm` (clobbers `tmp`).
// local
func xaAeadLoadXmm128(acc any, xmm any, tmp any, off any, ws any) any {
	return xaAsm(xaAeadStoreU32s(acc, tmp, off, ws), movdquXm(xmm, 4, off))
}

// Materialize a 256-bit constant via instructions into `[rsp + off]` and load into `ymm` (clobbers `tmp`).
// local
func xaAeadLoadYmm256(acc any, ymm any, tmp any, off any, ws any) any {
	return xaAsm(xaAeadStoreU32s(acc, tmp, off, ws), vmovdquYm(ymm, 4, off))
}

// Compute optional REX prefix (0 when unnecessary) for two register indices (reg, rm).
// local
func xaAeadRex(reg any, rm any) any {
	r := func() any { if (reg >= 8) { return 4 }; return 0 }()
	b := func() any { if (rm >= 8) { return 1 }; return 0 }()
	if ((r == 0) && (b == 0)) {
		return 0
	} else {
		return (64 + r + b)
	}
}

// Compute register-to-register ModRM byte (`11 reg[2:0] rm[2:0]`).
// local
func xaAeadModrm(reg any, rm any) any {
	return (192 + (alMod(reg, 8) * 8) + alMod(rm, 8))
}

// Emit `66 [REX] 0F opc2 ModRM` (e.g., pand=0xDB, por=0xEB).
// local
func xaAeadSse2(acc any, opc2 any, dst any, src any) any {
	rex := xaAeadRex(dst, src)
	m := xaAeadModrm(dst, src)
	return xaAeadEmitBytes(
		acc,
		func() any { if (rex == 0) { return []any{102, 15, opc2, m} }; return []any{102, rex, 15, opc2, m} }(),
	)
}

// Emit `66 [REX] 0F 38 opc3 ModRM` (aesenc=0xDC, aesenclast=0xDD).
// local
func xaAeadSse38(acc any, opc3 any, dst any, src any) any {
	rex := xaAeadRex(dst, src)
	m := xaAeadModrm(dst, src)
	return xaAeadEmitBytes(
		acc,
		func() any { if (rex == 0) { return []any{102, 15, 56, opc3, m} }; return []any{102, rex, 15, 56, opc3, m} }(),
	)
}

// Emit `66 [REX] 0F 3A opc3 ModRM imm8` (aeskeygenassist=0xDF, pclmulqdq=0x44).
// local
func xaAeadSse3aImm(acc any, opc3 any, dst any, src any, imm any) any {
	rex := xaAeadRex(dst, src)
	m := xaAeadModrm(dst, src)
	return xaAeadEmitBytes(
		acc,
		func() any { if (rex == 0) { return []any{102, 15, 58, opc3, m, imm} }; return []any{102, rex, 15, 58, opc3, m, imm} }(),
	)
}

// Emit `66 [REX.B] 0F opc /ext dst, imm8` (pslldq/psrldq/psllq/psrlq/psrad).
// local
func xaAeadSseShift(acc any, opc any, ext any, dst any, imm any) any {
	rex := xaAeadRex(0, dst)
	m := xaAeadModrm(ext, dst)
	return xaAeadEmitBytes(
		acc,
		func() any { if (rex == 0) { return []any{102, 15, opc, m, imm} }; return []any{102, rex, 15, opc, m, imm} }(),
	)
}

// Emit 3-byte VEX (L=1, pp=66, W=0) instruction with optional trailing imm8 (imm < 0 omits imm8).
// local
func xaAeadVex256(acc any, mmmmm any, vvvv any, opc any, reg any, rm any, imm any) any {
	rInv := func() any { if (reg >= 8) { return 0 }; return 128 }()
	bInv := func() any { if (rm >= 8) { return 0 }; return 32 }()
	b1 := (rInv + 64 + bInv + mmmmm)
	b2 := (((15 - vvvv) * 8) + 5)
	m := xaAeadModrm(reg, rm)
	return xaAeadEmitBytes(
		acc,
		func() any { if (imm < 0) { return []any{196, b1, b2, opc, m} }; return []any{196, b1, b2, opc, m, imm} }(),
	)
}

// Emit `aesenc dst, src`.
// local
func xaAeadAesenc(acc any, dst any, src any) any {
	return xaAeadSse38(acc, 220, dst, src)
}

// Emit `aesenclast dst, src`.
// local
func xaAeadAesenclast(acc any, dst any, src any) any {
	return xaAeadSse38(acc, 221, dst, src)
}

// Emit `aeskeygenassist dst, src, imm8`.
// local
func xaAeadAeskeygen(acc any, dst any, src any, imm any) any {
	return xaAeadSse3aImm(acc, 223, dst, src, imm)
}

// Emit `pclmulqdq dst, src, imm8`.
// local
func xaAeadPclmul(acc any, dst any, src any, imm any) any {
	return xaAeadSse3aImm(acc, 68, dst, src, imm)
}

// Emit `pslldq dst, imm8` (byte shift left).
// local
func xaAeadPslldq(acc any, dst any, imm any) any {
	return xaAeadSseShift(acc, 115, 7, dst, imm)
}

// Emit `psrldq dst, imm8` (byte shift right).
// local
func xaAeadPsrldq(acc any, dst any, imm any) any {
	return xaAeadSseShift(acc, 115, 3, dst, imm)
}

// Emit `psllq dst, imm8` (64-bit lane shift left).
// local
func xaAeadPsllq(acc any, dst any, imm any) any {
	return xaAeadSseShift(acc, 115, 6, dst, imm)
}

// Emit `psrlq dst, imm8` (64-bit lane shift right).
// local
func xaAeadPsrlq(acc any, dst any, imm any) any {
	return xaAeadSseShift(acc, 115, 2, dst, imm)
}

// Emit `psrad dst, imm8` (32-bit lane arithmetic shift right).
// local
func xaAeadPsrad(acc any, dst any, imm any) any {
	return xaAeadSseShift(acc, 114, 4, dst, imm)
}

// Emit `pand dst, src`.
// local
func xaAeadPand(acc any, dst any, src any) any {
	return xaAeadSse2(acc, 219, dst, src)
}

// Emit `por dst, src`.
// local
func xaAeadPor(acc any, dst any, src any) any {
	return xaAeadSse2(acc, 235, dst, src)
}

// Emit `vpshufb dst, src1, src2` (256-bit AVX2).
// local
func xaAeadVpshufb(acc any, dst any, src1 any, src2 any) any {
	return xaAeadVex256(acc, 2, src1, 0, dst, src2, -1)
}

// Emit `vpshufd dst, src, imm8` (256-bit AVX2).
// local
func xaAeadVpshufd(acc any, dst any, src any, imm any) any {
	return xaAeadVex256(acc, 1, 0, 112, dst, src, imm)
}

// Emit `vpslld dst, src, imm8` (256-bit AVX2).
// local
func xaAeadVpslld(acc any, dst any, src any, imm any) any {
	return xaAeadVex256(acc, 1, dst, 114, 6, src, imm)
}

// Emit `vpsrld dst, src, imm8` (256-bit AVX2).
// local
func xaAeadVpsrld(acc any, dst any, src any, imm any) any {
	return xaAeadVex256(acc, 1, dst, 114, 2, src, imm)
}

// Emit `vpor dst, src1, src2` (256-bit AVX2).
// local
func xaAeadVpor(acc any, dst any, src1 any, src2 any) any {
	return xaAeadVex256(acc, 1, src1, 235, dst, src2, -1)
}

// Emit `vinserti128 dst, src1, xmm_src2, imm8`.
// local
func xaAeadVinserti128(acc any, dst any, src1 any, src2 any, imm any) any {
	return xaAeadVex256(acc, 3, src1, 56, dst, src2, imm)
}

// Emit `vextracti128 xmm_dst, ymm_src, imm8`.
// local
func xaAeadVextracti128(acc any, dst any, src any, imm any) any {
	return xaAeadVex256(acc, 3, 0, 57, src, dst, imm)
}

// Emit `rt_aead_hw_probe(rdi=dummy) -> rax=flags` (1=sw, 3=aesni+pclmul, 5=avx2, 7=both).
// Respects `ALIEN_NO_HW_AEAD=1` so tests can verify HW vs portable bit-exact parity on one host.
// local
func xaRtAeadProbeOnto(acc any) any {
	return xaAsm(
		acc,
		label("rt_aead_hw_probe"),
		movRrip(8, "rt_cli_envp"),
		cmpRi(8, 0),
		jcc("e", ".Laead_probe_cpuid"),
		subRi(4, 24),
		movRi(0, 1162431553),
		movMr32(4, 0, 0),
		movRi(0, 1330536270),
		movMr32(4, 4, 0),
		movRi(0, 1599555679),
		movMr32(4, 8, 0),
		movRi(0, 1145128257),
		movMr32(4, 12, 0),
		movRi(0, 61),
		movMr8(4, 16, 0),
		label(".Laead_env_lp"),
		movRm(9, 8, 0),
		cmpRi(9, 0),
		jcc("e", ".Laead_env_none"),
		addRi(8, 8),
		movRr(10, 4),
		movRi(11, 17),
		label(".Laead_env_cmp"),
		cmpRi(11, 0),
		jcc("e", ".Laead_env_hit"),
		movzxRm8(0, 9, 0),
		movzxRm8(2, 10, 0),
		cmpRr(0, 2),
		jcc("ne", ".Laead_env_lp"),
		addRi(9, 1),
		addRi(10, 1),
		subRi(11, 1),
		jmp(".Laead_env_cmp"),
		label(".Laead_env_hit"),
		movzxRm8(0, 9, 0),
		cmpRi(0, 49),
		jcc("ne", ".Laead_env_lp"),
		movzxRm8(0, 9, 1),
		cmpRi(0, 0),
		jcc("ne", ".Laead_env_lp"),
		addRi(4, 24),
		movRi(0, 1),
		ret(),
		label(".Laead_env_none"),
		addRi(4, 24),
		label(".Laead_probe_cpuid"),
		push(3),
		movRi(8, 1),
		movRi(0, 1),
		xorRr(1, 1),
		cpuid(),
		movRr(9, 1),
		movRr(10, 9),
		andRi(10, 33554946),
		cmpRi(10, 33554946),
		jcc("ne", ".Laead_probe_chk_avx2"),
		orRi(8, 2),
		label(".Laead_probe_chk_avx2"),
		movRr(10, 9),
		andRi(10, 402653184),
		cmpRi(10, 402653184),
		jcc("ne", ".Laead_probe_done"),
		xorRr(1, 1),
		xgetbv(),
		andRi(0, 6),
		cmpRi(0, 6),
		jcc("ne", ".Laead_probe_done"),
		xorRr(0, 0),
		cpuid(),
		cmpRi(0, 7),
		jcc("b", ".Laead_probe_done"),
		movRi(0, 7),
		xorRr(1, 1),
		cpuid(),
		testRi(3, 32),
		jcc("e", ".Laead_probe_done"),
		orRi(8, 4),
		label(".Laead_probe_done"),
		pop(3),
		movRr(0, 8),
		ret(),
	)
}

// Expand one AES round key into xmm `dst` from lane `shuf` of aeskeygenassist(`src`, rcon) and store it to
// `[rsp + off]` (clobbers xmm1, xmm2). AES-128 uses dst = src = xmm0 with lane 0xFF.
// local
func xaAeadRkStep(acc any, dst any, src any, rcon any, shuf any, off any) any {
	a1 := xaAeadAeskeygen(acc, 1, src, rcon)
	a2 := xaAsm(a1, pshufdXxi(1, 1, shuf), movdqaXx(2, dst))
	a3 := xaAeadPslldq(a2, 2, 4)
	a4 := xaAsm(a3, pxorXx(dst, 2))
	a5 := xaAeadPslldq(a4, 2, 4)
	a6 := xaAsm(a5, pxorXx(dst, 2))
	a7 := xaAeadPslldq(a6, 2, 4)
	return xaAsm(a7, pxorXx(dst, 2), pxorXx(dst, 1), movdquMx(4, off, dst))
}

// Expand AES-128 round keys 1..10 from `xmm0` (key) into `[rsp + 16..175]`.
// local
func xaAeadAes128ExpandLoop(acc any, rcons any, off any) any {
	if (rcons == nil) {
		return acc
	} else {
		return xaAeadAes128ExpandLoop(
			xaAeadRkStep(acc, 0, 0, alHead(rcons), 255, off),
			alTail(rcons),
			(off + 16),
		)
	}
}

// Emit AES-128 key expansion from `[rdi]` (key_ptr) into `[rsp + 0..175]`.
// local
func xaAeadAes128ExpandOnto(acc any) any {
	return xaAeadAes128ExpandLoop(
		xaAsm(acc, movdquXm(0, 7, 0), movdquMx(4, 0, 0)),
		[]any{1, 2, 4, 8, 16, 32, 64, 128, 27, 54},
		16,
	)
}

// Expand AES-256 round-key pairs into `[rsp + off]`: even keys take SubWord(RotWord) + rcon of xmm3's last word,
// odd keys take SubWord of xmm0's last word (FIPS 197 section 5.2, Nk = 8).
// local
func xaAeadAes256ExpandLoop(acc any, rcons any, off any) any {
	a1 := xaAeadRkStep(acc, 0, 3, alHead(rcons), 255, off)
	if (alTail(rcons) == nil) {
		return a1
	} else {
		return xaAeadAes256ExpandLoop(xaAeadRkStep(a1, 3, 0, 0, 170, (off + 16)), alTail(rcons), (off + 32))
	}
}

// Emit AES-256 key expansion from `[rdi]` (32-byte key_ptr) into `[rsp + 0..239]`.
// local
func xaAeadAes256ExpandOnto(acc any) any {
	return xaAeadAes256ExpandLoop(
		xaAsm(acc, movdquXm(0, 7, 0), movdquXm(3, 7, 16), movdquMx(4, 0, 0), movdquMx(4, 16, 3)),
		[]any{1, 2, 4, 8, 16, 32, 64},
		32,
	)
}

// Emit the AES-128 (`nr` = 10) or AES-256 (`nr` = 14) key schedule from `[rdi]` into `[rsp + 0 .. 16 * nr + 15]`.
// local
func xaAeadExpandOnto(acc any, nr any) any {
	if (nr == 14) {
		return xaAeadAes256ExpandOnto(acc)
	} else {
		return xaAeadAes128ExpandOnto(acc)
	}
}

// Apply the remaining AES rounds to `xmm_blk` using round keys at `[rsp + rk-off .. last]` (clobbers xmm15).
// local
func xaAeadEnc1Loop(acc any, blk any, rkOff any, last any) any {
	if (rkOff == last) {
		return xaAeadAesenclast(xaAsm(acc, movdquXm(15, 4, last)), blk, 15)
	} else {
		return xaAeadEnc1Loop(
			xaAeadAesenc(xaAsm(acc, movdquXm(15, 4, rkOff)), blk, 15),
			blk,
			(rkOff + 16),
			last,
		)
	}
}

// Encrypt 1 block in `xmm_blk` with `nr` rounds using round keys at `[rsp + 0..]`.
// local
func xaAeadEnc1(acc any, blk any, nr any) any {
	return xaAeadEnc1Loop(xaAsm(acc, movdquXm(15, 4, 0), pxorXx(blk, 15)), blk, 16, (nr * 16))
}

// Apply the remaining AES rounds to 4 independent blocks in `xmm0..xmm3` (4 aesenc chains in flight, clobbers xmm15).
// local
func xaAeadEnc4Loop(acc any, rkOff any, last any) any {
	if (rkOff == last) {
		a0 := xaAsm(acc, movdquXm(15, 4, last))
		a1 := xaAeadAesenclast(a0, 0, 15)
		a2 := xaAeadAesenclast(a1, 1, 15)
		a3 := xaAeadAesenclast(a2, 2, 15)
		return xaAeadAesenclast(a3, 3, 15)
	} else {
		a0 := xaAsm(acc, movdquXm(15, 4, rkOff))
		a1 := xaAeadAesenc(a0, 0, 15)
		a2 := xaAeadAesenc(a1, 1, 15)
		a3 := xaAeadAesenc(a2, 2, 15)
		a4 := xaAeadAesenc(a3, 3, 15)
		return xaAeadEnc4Loop(a4, (rkOff + 16), last)
	}
}

// Encrypt 4 blocks in `xmm0..xmm3` with `nr` rounds using round keys at `[rsp + 0..]`.
// local
func xaAeadEnc4(acc any, nr any) any {
	return xaAeadEnc4Loop(
		xaAsm(acc, movdquXm(15, 4, 0), pxorXx(0, 15), pxorXx(1, 15), pxorXx(2, 15), pxorXx(3, 15)),
		16,
		(nr * 16),
	)
}

// Emit `rt_aead_aes128_ecb_hw(rdi=ctx) -> 0`: ctx = {key_ptr, in_ptr, out_ptr}.
// local
func xaRtAeadEcbOnto(acc any) any {
	a0 := xaAsm(acc, label("rt_aead_aes128_ecb_hw"), subRi(4, 184), movRr(8, 7), movRm(7, 8, 0))
	a1 := xaAeadAes128ExpandOnto(a0)
	a2 := xaAsm(a1, movRm(6, 8, 8), movdquXm(3, 6, 0))
	a3 := xaAeadEnc1(a2, 3, 10)
	return xaAsm(a3, movRm(2, 8, 16), movdquMx(2, 0, 3), addRi(4, 184), xorRr(0, 0), ret())
}

// Reduce the 256-bit product [xmm13 : xmm12] modulo the reflected GCM polynomial (xmm7) into xmm10
// with two PCLMULQDQ folds (clobbers xmm12, xmm14).
// local
func xaAeadGhashReduce(acc any) any {
	a8 := xaAsm(acc, movdqaXx(14, 12))
	a9 := xaAeadPclmul(a8, 14, 7, 0)
	a10 := xaAsm(a9, pshufdXxi(12, 12, 78), pxorXx(12, 14), movdqaXx(14, 12))
	a11 := xaAeadPclmul(a10, 14, 7, 0)
	return xaAsm(a11, pshufdXxi(12, 12, 78), pxorXx(12, 14), movdqaXx(10, 13), pxorXx(10, 12))
}

// Fold the accumulated Karatsuba middle (xmm14, before the lo/hi correction) into [xmm13 : xmm12], then reduce
// into xmm10 (clobbers xmm12..xmm15). Reduction is linear, so 4 accumulated products need only one fold.
// local
func xaAeadGhashFold(acc any) any {
	a4 := xaAsm(acc, pxorXx(14, 12), pxorXx(14, 13), movdqaXx(15, 14))
	a5 := xaAeadPslldq(a4, 15, 8)
	a6 := xaAeadPsrldq(a5, 14, 8)
	return xaAeadGhashReduce(xaAsm(a6, pxorXx(12, 15), pxorXx(13, 14)))
}

// Emit reflected GF(2^128) multiply-reduce: xmm10 = GHASH_mul(xmm10, xmm8=H1, xmm9=H_mid, xmm7=poly).
// Clobbers xmm12, xmm13, xmm14, xmm15.
// local
func xaAeadGhashMul(acc any) any {
	a0 := xaAsm(acc, movdqaXx(12, 10), movdqaXx(13, 10), pshufdXxi(14, 10, 78), pxorXx(14, 10))
	a1 := xaAeadPclmul(a0, 12, 8, 0)
	a2 := xaAeadPclmul(a1, 13, 8, 17)
	a3 := xaAeadPclmul(a2, 14, 9, 0)
	return xaAeadGhashFold(a3)
}

// Emit `H1 = (H_ref << 1) mod P_r` from `xmm8 = H_ref`, and `xmm9 = pshufd(H1, 0x4E) ^ H1`.
// Clobbers xmm12, xmm13, xmm14 and the `[rsp + 256]` scratch.
// local
func xaAeadGhashInitH(acc any) any {
	a0 := xaAsm(acc, pshufdXxi(12, 8, 255))
	a1 := xaAeadPsrad(a0, 12, 31)
	a2 := xaAsm(a1, movdqaXx(13, 8), movdqaXx(14, 8))
	a3 := xaAeadPsllq(a2, 13, 1)
	a4 := xaAeadPsrlq(a3, 14, 63)
	a5 := xaAeadPslldq(a4, 14, 8)
	a6 := xaAeadPor(a5, 13, 14)
	a7 := xaAeadLoadXmm128(a6, 14, 0, 256, []any{1, 0, 0, 3254779904})
	a8 := xaAeadPand(a7, 12, 14)
	return xaAsm(a8, movdqaXx(8, 13), pxorXx(8, 12), pshufdXxi(9, 8, 78), pxorXx(9, 8))
}

// Store xmm10 as H^k' at `[rsp + hoff]` and its Karatsuba middle at `[rsp + hoff + 64]` (clobbers xmm12).
// local
func xaAeadStoreHpow(acc any, hoff any) any {
	return xaAsm(
		acc,
		movdquMx(4, hoff, 10),
		pshufdXxi(12, 10, 78),
		pxorXx(12, 10),
		movdquMx(4, (hoff + 64), 12),
	)
}

// Precompute H^1'..H^4' (H^(k+1)' = GHASH_mul(H^k', H)) and their Karatsuba middles into `[rsp + 320..447]`.
// local
func xaAeadGcmHpowersOnto(acc any) any {
	a0 := xaAsm(acc, movdquMx(4, 320, 8), movdquMx(4, 384, 9), movdqaXx(10, 8))
	a1 := xaAeadStoreHpow(xaAeadGhashMul(a0), 336)
	a2 := xaAeadStoreHpow(xaAeadGhashMul(a1), 352)
	return xaAeadStoreHpow(xaAeadGhashMul(a2), 368)
}

// Emit GHASH feed of a single 16-byte big-endian block in `xmm_blk` into `xmm10` (clobbers xmm_blk, xmm12..15).
// local
func xaAeadGhashBlock(acc any, blk any) any {
	return xaAeadGhashMul(xaAsm(acc, pshufbXx(blk, 6), pxorXx(10, blk)))
}

// Accumulate the Karatsuba partial products of byte-swapped `xmm_blk` times H^k' (`[rsp + hoff]`, middle at
// `[rsp + moff]`) into lo/hi/mid xmm12/xmm13/xmm14; `first` initializes them (clobbers xmm_blk, xmm4, xmm5, xmm15).
// local
func xaAeadGhashAcc(acc any, blk any, hoff any, moff any, first any) any {
	a0 := xaAsm(acc, movdquXm(15, 4, hoff), movdqaXx(4, blk), movdqaXx(5, blk))
	a1 := xaAeadPclmul(xaAeadPclmul(a0, 4, 15, 0), 5, 15, 17)
	a2 := xaAsm(a1, pshufdXxi(15, blk, 78), pxorXx(15, blk), movdquXm(blk, 4, moff))
	a3 := xaAeadPclmul(a2, 15, blk, 0)
	if alTruthy(first) {
		return xaAsm(a3, movdqaXx(12, 4), movdqaXx(13, 5), movdqaXx(14, 15))
	} else {
		return xaAsm(a3, pxorXx(12, 4), pxorXx(13, 5), pxorXx(14, 15))
	}
}

// Emit aggregated 4-block GHASH of big-endian blocks in `xmm0..xmm3`:
// X = (X ^ C0) * H^4 ^ C1 * H^3 ^ C2 * H^2 ^ C3 * H with a single reduction (clobbers xmm0..xmm5, xmm12..xmm15).
// local
func xaAeadGhash4(acc any) any {
	a0 := xaAsm(acc, pshufbXx(0, 6), pshufbXx(1, 6), pshufbXx(2, 6), pshufbXx(3, 6), pxorXx(0, 10))
	a1 := xaAeadGhashAcc(a0, 0, 368, 432, true)
	a2 := xaAeadGhashAcc(a1, 1, 352, 416, nil)
	a3 := xaAeadGhashAcc(a2, 2, 336, 400, nil)
	a4 := xaAeadGhashAcc(a3, 3, 320, 384, nil)
	return xaAeadGhashFold(a4)
}

// Emit a zero-padded partial-block copy (rsi=src, rcx=rem in 1..15) into `[rsp+256..271]`, load to `xmm0`, and GHASH.
// local
func xaAeadGhashPartial(acc any, lblPfx any) any {
	return xaAeadGhashBlock(
		xaAsm(
			acc,
			pxorXx(0, 0),
			movdquMx(4, 256, 0),
			xorRr(2, 2),
			label(alCat(lblPfx, "_cp")),
			movzxRm8(0, 6, 0),
			movRr(10, 4),
			addRi(10, 256),
			addRr(10, 2),
			movMr8(10, 0, 0),
			addRi(6, 1),
			addRi(2, 1),
			cmpRr(2, 1),
			jcc("b", alCat(lblPfx, "_cp")),
			movdquXm(0, 4, 256),
		),
		0,
	)
}

// Emit the 4-block (64 B per iteration) AES-CTR + aggregated GHASH bulk loop with `nr` rounds and label prefix `p`.
// On entry: rsi=in_ptr, rdx=out_ptr, rcx=rem_len, r9=is_decrypt.
// local
func xaAeadGcmBulk4Onto(acc any, nr any, p any) any {
	a0 := xaAsm(
		acc,
		label(alCat(p, "_bulk4")),
		cmpRi(1, 64),
		jcc("b", alCat(p, "_bulk1")),
		movdquXm(12, 4, 304),
		padddXx(11, 12),
		movdqaXx(0, 11),
		pshufbXx(0, 6),
		padddXx(11, 12),
		movdqaXx(1, 11),
		pshufbXx(1, 6),
		padddXx(11, 12),
		movdqaXx(2, 11),
		pshufbXx(2, 6),
		padddXx(11, 12),
		movdqaXx(3, 11),
		pshufbXx(3, 6),
	)
	a1 := xaAeadEnc4(a0, nr)
	a2 := xaAsm(
		a1,
		movdquXm(4, 6, 0),
		movdquXm(5, 6, 16),
		pxorXx(0, 4),
		pxorXx(1, 5),
		movdquMx(2, 0, 0),
		movdquMx(2, 16, 1),
		movdquXm(12, 6, 32),
		movdquXm(13, 6, 48),
		pxorXx(2, 12),
		pxorXx(3, 13),
		movdquMx(2, 32, 2),
		movdquMx(2, 48, 3),
		cmpRi(9, 0),
		jcc("ne", alCat(p, "_bulk4_next")),
	)
	a3 := xaAeadGhash4(a2)
	return xaAsm(
		a3,
		label(alCat(p, "_bulk4_next")),
		addRi(6, 64),
		addRi(2, 64),
		subRi(1, 64),
		jmp(alCat(p, "_bulk4")),
	)
}

// Emit the 1-block + partial-tail AES-CTR + GHASH epilogue with `nr` rounds and label prefix `p`.
// local
func xaAeadGcmTailOnto(acc any, nr any, p any) any {
	a0 := xaAsm(
		acc,
		label(alCat(p, "_bulk1")),
		cmpRi(1, 16),
		jcc("b", alCat(p, "_rem")),
		movdquXm(12, 4, 304),
		padddXx(11, 12),
		movdqaXx(0, 11),
		pshufbXx(0, 6),
	)
	a1 := xaAeadEnc1(a0, 0, nr)
	a2 := xaAsm(
		a1,
		movdquXm(4, 6, 0),
		pxorXx(0, 4),
		movdquMx(2, 0, 0),
		cmpRi(9, 0),
		jcc("ne", alCat(p, "_bulk1_next")),
	)
	a3 := xaAeadGhashBlock(a2, 0)
	a4 := xaAsm(
		a3,
		label(alCat(p, "_bulk1_next")),
		addRi(6, 16),
		addRi(2, 16),
		subRi(1, 16),
		jmp(alCat(p, "_bulk1")),
		label(alCat(p, "_rem")),
		cmpRi(1, 0),
		jcc("e", alCat(p, "_payload_done")),
		movdquXm(12, 4, 304),
		padddXx(11, 12),
		movdqaXx(0, 11),
		pshufbXx(0, 6),
	)
	a5 := xaAeadEnc1(a4, 0, nr)
	a6 := xaAsm(
		a5,
		movdquMx(4, 256, 0),
		pxorXx(1, 1),
		movdquMx(4, 288, 1),
		xorRr(10, 10),
		label(alCat(p, "_rem_lp")),
		movzxRm8(0, 6, 0),
		movRr(11, 4),
		addRi(11, 256),
		addRr(11, 10),
		movzxRm8(8, 11, 0),
		xorRr(8, 0),
		movMr8(2, 0, 8),
		cmpRi(9, 0),
		jcc("ne", alCat(p, "_rem_next")),
		movRr(11, 4),
		addRi(11, 288),
		addRr(11, 10),
		movMr8(11, 0, 8),
		label(alCat(p, "_rem_next")),
		addRi(6, 1),
		addRi(2, 1),
		addRi(10, 1),
		cmpRr(10, 1),
		jcc("b", alCat(p, "_rem_lp")),
		cmpRi(9, 0),
		jcc("ne", alCat(p, "_success")),
		movdquXm(0, 4, 288),
	)
	return xaAeadGhashBlock(a6, 0)
}

// Hash the ciphertext (4-block aggregated, then 1-block and partial) before entering the AES-CTR loop on open.
// Seal jumps straight to CTR.
// local
func xaAeadGcmAuthOnto(acc any, p any) any {
	a0 := xaAsm(
		acc,
		movRm(9, 8, 64),
		cmpRi(9, 0),
		jcc("e", alCat(p, "_ctr_setup")),
		movRm(6, 8, 32),
		movRm(1, 8, 40),
		label(alCat(p, "_auth4")),
		cmpRi(1, 64),
		jcc("b", alCat(p, "_auth_lp")),
		movdquXm(0, 6, 0),
		movdquXm(1, 6, 16),
		movdquXm(2, 6, 32),
		movdquXm(3, 6, 48),
	)
	a1 := xaAeadGhash4(a0)
	a2 := xaAsm(
		a1,
		addRi(6, 64),
		subRi(1, 64),
		jmp(alCat(p, "_auth4")),
		label(alCat(p, "_auth_lp")),
		cmpRi(1, 16),
		jcc("b", alCat(p, "_auth_rem")),
		movdquXm(0, 6, 0),
	)
	a3 := xaAeadGhashBlock(a2, 0)
	a4 := xaAsm(
		a3,
		addRi(6, 16),
		subRi(1, 16),
		jmp(alCat(p, "_auth_lp")),
		label(alCat(p, "_auth_rem")),
		cmpRi(1, 0),
		jcc("e", alCat(p, "_lenblk")),
	)
	return xaAsm(xaAeadGhashPartial(a4, alCat(p, "_auth")), jmp(alCat(p, "_lenblk")))
}

// Emit GCM setup for `nr` rounds: key schedule, constants, H^1..H^4, J0 and E(K, J0), zero X, then GHASH the AAD.
// Leaves r8 = ctx.
// local
func xaAeadGcmSetupOnto(acc any, nr any, p any) any {
	a1 := xaAeadExpandOnto(acc, nr)
	a1b := xaAeadStoreU32s(a1, 0, 304, []any{1, 0, 0, 0})
	a1c := xaAeadLoadXmm128(a1b, 6, 0, 256, []any{202182159, 134810123, 67438087, 66051})
	a1d := xaAeadLoadXmm128(a1c, 7, 0, 256, []any{0, 3254779904, 0, 0})
	a3 := xaAeadEnc1(xaAsm(a1d, pxorXx(8, 8)), 8, nr)
	a4 := xaAeadGcmHpowersOnto(xaAeadGhashInitH(xaAsm(a3, pshufbXx(8, 6))))
	a5 := xaAsm(
		a4,
		movRm(8, 4, 272),
		movRm(6, 8, 8),
		movRm(0, 6, 0),
		movMr(4, 256, 0),
		movRm32(0, 6, 8),
		movMr32(4, 264, 0),
		movRi(0, 16777216),
		movMr32(4, 268, 0),
		movdquXm(11, 4, 256),
		movdqaXx(0, 11),
	)
	a6 := xaAeadEnc1(a5, 0, nr)
	a7 := xaAsm(
		a6,
		movdquMx(4, 240, 0),
		pshufbXx(11, 6),
		pxorXx(10, 10),
		movRm(6, 8, 16),
		movRm(1, 8, 24),
		label(alCat(p, "_aad_lp")),
		cmpRi(1, 16),
		jcc("b", alCat(p, "_aad_rem")),
		movdquXm(0, 6, 0),
	)
	a8 := xaAeadGhashBlock(a7, 0)
	a9 := xaAsm(
		a8,
		addRi(6, 16),
		subRi(1, 16),
		jmp(alCat(p, "_aad_lp")),
		label(alCat(p, "_aad_rem")),
		cmpRi(1, 0),
		jcc("e", alCat(p, "_aad_done")),
	)
	return xaAsm(xaAeadGhashPartial(a9, alCat(p, "_aad")), label(alCat(p, "_aad_done")), movRm(8, 4, 272))
}

// Emit AES-NI/PCLMULQDQ GCM `name` with `nr` rounds and local label prefix `p`. Seal writes the tag; open
// verifies it before CTR. Return 1 on success, 0 on tag mismatch.
// local
func xaRtAeadGcmOnto(acc any, nr any, name any, p any) any {
	a0 := xaAsm(acc, label(name), subRi(4, 448), movMr(4, 272, 7), movRm(7, 7, 0))
	auth := xaAeadGcmAuthOnto(xaAeadGcmSetupOnto(a0, nr, p), p)
	a11 := xaAsm(
		auth,
		label(alCat(p, "_ctr_setup")),
		movRm(8, 4, 272),
		movRm(6, 8, 32),
		movRm(1, 8, 40),
		movRm(2, 8, 48),
		movRm(9, 8, 64),
	)
	a13 := xaAeadGcmTailOnto(xaAeadGcmBulk4Onto(a11, nr, p), nr, p)
	a14 := xaAsm(
		a13,
		label(alCat(p, "_payload_done")),
		cmpRi(9, 0),
		jcc("ne", alCat(p, "_success")),
		label(alCat(p, "_lenblk")),
		movRm(8, 4, 272),
		movRm(0, 8, 40),
		shlRi(0, 3),
		movMr(4, 256, 0),
		movRm(0, 8, 24),
		shlRi(0, 3),
		movMr(4, 264, 0),
		movdquXm(0, 4, 256),
		pxorXx(10, 0),
	)
	a15 := xaAeadGhashMul(a14)
	return xaAsm(
		a15,
		pshufbXx(10, 6),
		movdquXm(0, 4, 240),
		pxorXx(10, 0),
		movRm(2, 8, 56),
		cmpRi(9, 0),
		jcc("e", alCat(p, "_store_tag")),
		movdquXm(0, 2, 0),
		pxorXx(10, 0),
		movdquMx(4, 256, 10),
		movRm(0, 4, 256),
		movRm(2, 4, 264),
		orRr(0, 2),
		jcc("e", alCat(p, "_ctr_setup")),
		xorRr(0, 0),
		addRi(4, 448),
		ret(),
		label(alCat(p, "_store_tag")),
		movdquMx(2, 0, 10),
		label(alCat(p, "_success")),
		movRi(0, 1),
		addRi(4, 448),
		ret(),
	)
}

// Emit the AES-128-GCM leaf `rt_aead_aes128_gcm_hw` (10 rounds).
// local
func xaRtAeadGcm128Onto(acc any) any {
	return xaRtAeadGcmOnto(acc, 10, "rt_aead_aes128_gcm_hw", ".Lgcm")
}

// Emit the AES-256-GCM leaf `rt_aead_aes256_gcm_hw` (14 rounds).
// local
func xaRtAeadGcm256Onto(acc any) any {
	return xaRtAeadGcmOnto(acc, 14, "rt_aead_aes256_gcm_hw", ".Lg256")
}

// Emit one AVX2 ChaCha20 column/diagonal quarter-round pair on (a0..d0) and (a1..d1) interleaved.
// local
func xaAeadCcQr2(acc any, a0 any, b0 any, c0 any, d0 any, a1 any, b1 any, c1 any, d1 any) any {
	s0 := xaAsm(
		acc,
		vpadddYyy(a0, a0, b0),
		vpadddYyy(a1, a1, b1),
		vpxorYyy(d0, d0, a0),
		vpxorYyy(d1, d1, a1),
	)
	s1 := xaAeadVpshufb(xaAeadVpshufb(s0, d0, d0, 13), d1, d1, 13)
	s2 := xaAsm(
		s1,
		vpadddYyy(c0, c0, d0),
		vpadddYyy(c1, c1, d1),
		vpxorYyy(b0, b0, c0),
		vpxorYyy(b1, b1, c1),
	)
	s3 := xaAeadVpor(xaAeadVpsrld(xaAeadVpslld(s2, 15, b0, 12), b0, b0, 20), b0, b0, 15)
	s4 := xaAeadVpor(xaAeadVpsrld(xaAeadVpslld(s3, 15, b1, 12), b1, b1, 20), b1, b1, 15)
	s5 := xaAsm(
		s4,
		vpadddYyy(a0, a0, b0),
		vpadddYyy(a1, a1, b1),
		vpxorYyy(d0, d0, a0),
		vpxorYyy(d1, d1, a1),
	)
	s6 := xaAeadVpshufb(xaAeadVpshufb(s5, d0, d0, 14), d1, d1, 14)
	s7 := xaAsm(
		s6,
		vpadddYyy(c0, c0, d0),
		vpadddYyy(c1, c1, d1),
		vpxorYyy(b0, b0, c0),
		vpxorYyy(b1, b1, c1),
	)
	s8 := xaAeadVpor(xaAeadVpsrld(xaAeadVpslld(s7, 15, b0, 7), b0, b0, 25), b0, b0, 15)
	return xaAeadVpor(xaAeadVpsrld(xaAeadVpslld(s8, 15, b1, 7), b1, b1, 25), b1, b1, 15)
}

// Emit one ChaCha20 double-round on 4 blocks in ymm0..ymm7.
// local
func xaAeadCcDr4(acc any) any {
	a1 := xaAeadCcQr2(acc, 0, 1, 2, 3, 4, 5, 6, 7)
	a2 := xaAeadVpshufd(xaAeadVpshufd(a1, 1, 1, 57), 5, 5, 57)
	a3 := xaAeadVpshufd(xaAeadVpshufd(a2, 2, 2, 78), 6, 6, 78)
	a4 := xaAeadVpshufd(xaAeadVpshufd(a3, 3, 3, 147), 7, 7, 147)
	a5 := xaAeadCcQr2(a4, 0, 1, 2, 3, 4, 5, 6, 7)
	a6 := xaAeadVpshufd(xaAeadVpshufd(a5, 1, 1, 147), 5, 5, 147)
	a7 := xaAeadVpshufd(xaAeadVpshufd(a6, 2, 2, 78), 6, 6, 78)
	return xaAeadVpshufd(xaAeadVpshufd(a7, 3, 3, 57), 7, 7, 57)
}

// Emit `vpxor xmm15, xmm_src1, [rsi + disp]` (128-bit VEX, disp >= 0).
// local
func xaAeadVpxorRsi(acc any, src1 any, disp any) any {
	b1 := 97
	b2 := (((15 - src1) * 8) + 1)
	if (disp < 128) {
		return xaAeadEmitBytes(acc, []any{196, b1, b2, 239, 126, disp})
	} else {
		return xaAeadEmitBytes(
			acc,
			[]any{
				196,
				b1,
				b2,
				239,
				190,
				(disp & 255),
				(alShr(disp, 8) & 255),
				(alShr(disp, 16) & 255),
				(alShr(disp, 24) & 255),
			},
		)
	}
}

// Emit `vmovdqu [rdx + disp], xmm15` (128-bit VEX, disp >= 0).
// local
func xaAeadVmovdquRdx15(acc any, disp any) any {
	if (disp < 128) {
		return xaAeadEmitBytes(acc, []any{197, 122, 127, 122, disp})
	} else {
		return xaAeadEmitBytes(
			acc,
			[]any{
				197,
				122,
				127,
				186,
				(disp & 255),
				(alShr(disp, 8) & 255),
				(alShr(disp, 16) & 255),
				(alShr(disp, 24) & 255),
			},
		)
	}
}

// Emit XOR+store of one 64-byte block from low 128-bit lanes of (r0..r3) into [rdx+off] from [rsi+off].
// local
func xaAeadCcXorLo(acc any, r0 any, r1 any, r2 any, r3 any, off any) any {
	a0 := xaAeadVmovdquRdx15(xaAeadVpxorRsi(acc, r0, off), off)
	a1 := xaAeadVmovdquRdx15(xaAeadVpxorRsi(a0, r1, (off + 16)), (off + 16))
	a2 := xaAeadVmovdquRdx15(xaAeadVpxorRsi(a1, r2, (off + 32)), (off + 32))
	return xaAeadVmovdquRdx15(xaAeadVpxorRsi(a2, r3, (off + 48)), (off + 48))
}

// Emit XOR+store of one 64-byte block from high 128-bit lanes of (r0..r3) into [rdx+off] from [rsi+off].
// local
func xaAeadCcXorHi(acc any, r0 any, r1 any, r2 any, r3 any, off any) any {
	a0 := xaAeadVmovdquRdx15(xaAeadVpxorRsi(xaAeadVextracti128(acc, 15, r0, 1), 15, off), off)
	a1 := xaAeadVmovdquRdx15(
		xaAeadVpxorRsi(xaAeadVextracti128(a0, 15, r1, 1), 15, (off + 16)),
		(off + 16),
	)
	a2 := xaAeadVmovdquRdx15(
		xaAeadVpxorRsi(xaAeadVextracti128(a1, 15, r2, 1), 15, (off + 32)),
		(off + 32),
	)
	return xaAeadVmovdquRdx15(
		xaAeadVpxorRsi(xaAeadVextracti128(a2, 15, r3, 1), 15, (off + 48)),
		(off + 48),
	)
}

// Emit `rt_aead_chacha20_avx2(rdi=ctx) -> rax=bytes_done` (multiple of 256).
// ctx = {key_ptr, nonce_ptr, ctr_u32, in_ptr, in_len, out_ptr}. Return 0 without
// writing if the requested stream (including its scalar tail) would wrap the counter.
// local
func xaRtAeadChacha20Onto(acc any) any {
	a0 := xaAsm(
		acc,
		label("rt_aead_chacha20_avx2"),
		movRm(1, 7, 32),
		cmpRi(1, 256),
		jcc("b", ".Lcc_zero"),
		movRm(9, 7, 16),
		movRi(8, 4294967296),
		cmpRr(9, 8),
		jcc("ae", ".Lcc_zero"),
		subRr(8, 9),
		shlRi(8, 6),
		cmpRr(1, 8),
		jcc("a", ".Lcc_zero"),
		subRi(4, 88),
		movRi(0, 1634760805),
		movMr32(4, 16, 0),
		movRi(0, 857760878),
		movMr32(4, 20, 0),
		movRi(0, 2036477234),
		movMr32(4, 24, 0),
		movRi(0, 1797285236),
		movMr32(4, 28, 0),
		movdquXm(8, 4, 16),
		movRm(6, 7, 0),
		movdquXm(9, 6, 0),
		movdquXm(10, 6, 16),
		movRm(6, 7, 8),
		movRm32(0, 7, 16),
		movMr32(4, 0, 0),
		movRm32(0, 6, 0),
		movMr32(4, 4, 0),
		movRm32(0, 6, 4),
		movMr32(4, 8, 0),
		movRm32(0, 6, 8),
		movMr32(4, 12, 0),
		movdquXm(11, 4, 0),
	)
	a1 := xaAeadVinserti128(a0, 8, 8, 8, 1)
	a2 := xaAeadVinserti128(a1, 9, 9, 9, 1)
	a3 := xaAeadVinserti128(a2, 10, 10, 10, 1)
	a4 := xaAeadVinserti128(a3, 11, 11, 11, 1)
	a4a := xaAeadLoadYmm256(a4, 15, 0, 16, []any{0, 0, 0, 0, 1, 0, 0, 0})
	a4b := xaAeadLoadYmm256(xaAsm(a4a, vpadddYyy(11, 11, 15)), 15, 0, 16, []any{2, 0, 0, 0, 2, 0, 0, 0})
	a4c := xaAeadLoadYmm256(
		xaAsm(a4b, vpadddYyy(12, 11, 15)),
		13,
		0,
		16,
		[]any{16777986, 84150022, 151522058, 218894094, 16777986, 84150022, 151522058, 218894094},
	)
	a4d := xaAeadLoadYmm256(
		a4c,
		14,
		0,
		16,
		[]any{33619971, 100992007, 168364043, 235736079, 33619971, 100992007, 168364043, 235736079},
	)
	a4e := xaAeadStoreU32s(a4d, 0, 48, []any{4, 0, 0, 0, 4, 0, 0, 0})
	a5 := xaAsm(
		a4e,
		movRm(6, 7, 24),
		movRm(2, 7, 40),
		xorRr(9, 9),
		label(".Lcc_lp"),
		cmpRi(1, 256),
		jcc("b", ".Lcc_done"),
		vpxorYyy(15, 15, 15),
		vpadddYyy(0, 8, 15),
		vpadddYyy(1, 9, 15),
		vpadddYyy(2, 10, 15),
		vpadddYyy(3, 11, 15),
		vpadddYyy(4, 8, 15),
		vpadddYyy(5, 9, 15),
		vpadddYyy(6, 10, 15),
		vpadddYyy(7, 12, 15),
		movRi(10, 10),
		label(".Lcc_rnd"),
	)
	a6 := xaAeadCcDr4(a5)
	a7 := xaAsm(
		a6,
		subRi(10, 1),
		jcc("ne", ".Lcc_rnd"),
		vpadddYyy(0, 0, 8),
		vpadddYyy(1, 1, 9),
		vpadddYyy(2, 2, 10),
		vpadddYyy(3, 3, 11),
		vpadddYyy(4, 4, 8),
		vpadddYyy(5, 5, 9),
		vpadddYyy(6, 6, 10),
		vpadddYyy(7, 7, 12),
	)
	a8 := xaAeadCcXorLo(a7, 0, 1, 2, 3, 0)
	a9 := xaAeadCcXorHi(a8, 0, 1, 2, 3, 64)
	a10 := xaAeadCcXorLo(a9, 4, 5, 6, 7, 128)
	a11 := xaAeadCcXorHi(a10, 4, 5, 6, 7, 192)
	return xaAsm(
		a11,
		vmovdquYm(15, 4, 48),
		vpadddYyy(11, 11, 15),
		vpadddYyy(12, 12, 15),
		addRi(6, 256),
		addRi(2, 256),
		addRi(9, 256),
		subRi(1, 256),
		jmp(".Lcc_lp"),
		label(".Lcc_done"),
		vzeroupper(),
		addRi(4, 88),
		movRr(0, 9),
		ret(),
		label(".Lcc_zero"),
		xorRr(0, 0),
		ret(),
	)
}

// True when any AEAD runtime entry is present in the shaken runtime routine set `rt-names`.
func xaRtAeadNeededP(rtNames any) any {
	return ((!(xaSbHasP("rt_b_bytes_aes128_ecb_block", rtNames) == nil)) ||
		(!(xaSbHasP("rt_b_bytes_aes128_gcm_seal", rtNames) == nil)) ||
		(!(xaSbHasP("rt_b_bytes_aes128_gcm_open", rtNames) == nil)) ||
		(!(xaSbHasP("rt_b_bytes_aes256_gcm_seal", rtNames) == nil)) ||
		(!(xaSbHasP("rt_b_bytes_aes256_gcm_open", rtNames) == nil)) ||
		(!(xaSbHasP("rt_b_bytes_chacha20_poly1305_seal", rtNames) == nil)) ||
		(!(xaSbHasP("rt_b_bytes_chacha20_poly1305_open", rtNames) == nil)))
}

// Emit all x86-64 hardware AEAD leaves as an xa-asm IR list (constants materialized via instructions).
func xaRtAeadX64Ir() any {
	return reverse(
		func() any {
			__th_1 := nil
			__th_2 := xaRtAeadProbeOnto(__th_1)
			__th_3 := xaRtAeadEcbOnto(__th_2)
			__th_4 := xaRtAeadGcm128Onto(__th_3)
			__th_5 := xaRtAeadGcm256Onto(__th_4)
			return xaRtAeadChacha20Onto(__th_5)
		}(),
	)
}

