// [Alien pure view (ts) | 54 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const al_bool = (x: any): any => (x ? true : null); // Alien predicates return true or null (nil)
function al_mod(a: any, b: any): any { // integer floored modulo: result has the sign of b
  if (typeof a !== "bigint" || typeof b !== "bigint") throw new TypeError("mod expects integer operands");
  if (b === 0n) throw new Error("division by zero");
  const m = a % b;
  return (m !== 0n && (m < 0n) !== (b < 0n)) ? m + b : m;
}

/** Concatenate a list of raw byte integers into a binary string for `(ascii ...)`. */
// local
function xaAeadBytesLoop(bs: unknown, acc: unknown): unknown {
  if ((bs === null)) {
    return bytesConcat(reverse(acc));
  } else {
    return xaAeadBytesLoop(tail(bs), cons(bytesByte(head(bs)), acc));
  }
}

/** Emit raw x86-64 instruction bytes onto an xa-asm accumulator. */
// local
function xaAeadEmitBytes(acc: unknown, bs: unknown): unknown {
  return xaAsm(acc, ascii(xaAeadBytesLoop(bs, null)));
}

/** Compute optional REX prefix (0 when unnecessary) for two register indices (reg, rm). */
// local
function xaAeadRex(reg: unknown, rm: unknown): unknown {
  const r = ((reg >= 8n) ? 4n : 0n);
  const b = ((rm >= 8n) ? 1n : 0n);
  if (((r === 0n) && (b === 0n))) {
    return 0n;
  } else {
    return (64n + r + b);
  }
}

/** Compute register-to-register ModRM byte (`11 reg[2:0] rm[2:0]`). */
// local
function xaAeadModrm(reg: unknown, rm: unknown): unknown {
  return (192n + (al_mod(reg, 8n) * 8n) + al_mod(rm, 8n));
}

/** Emit `66 [REX] 0F opc2 ModRM` (e.g., pand=0xDB, por=0xEB). */
// local
function xaAeadSse2(acc: unknown, opc2: unknown, dst: unknown, src: unknown): unknown {
  const rex = xaAeadRex(dst, src);
  const m = xaAeadModrm(dst, src);
  return xaAeadEmitBytes(acc, ((rex === 0n) ? [102n, 15n, opc2, m] : [102n, rex, 15n, opc2, m]));
}

/** Emit `66 [REX] 0F 38 opc3 ModRM` (aesenc=0xDC, aesenclast=0xDD). */
// local
function xaAeadSse38(acc: unknown, opc3: unknown, dst: unknown, src: unknown): unknown {
  const rex = xaAeadRex(dst, src);
  const m = xaAeadModrm(dst, src);
  return xaAeadEmitBytes(acc, ((rex === 0n) ? [102n, 15n, 56n, opc3, m] : [102n, rex, 15n, 56n, opc3, m]));
}

/** Emit `66 [REX] 0F 3A opc3 ModRM imm8` (aeskeygenassist=0xDF, pclmulqdq=0x44). */
// local
function xaAeadSse3aImm(acc: unknown, opc3: unknown, dst: unknown, src: unknown, imm: unknown): unknown {
  const rex = xaAeadRex(dst, src);
  const m = xaAeadModrm(dst, src);
  return xaAeadEmitBytes(acc, ((rex === 0n) ? [102n, 15n, 58n, opc3, m, imm] : [102n, rex, 15n, 58n, opc3, m, imm]));
}

/** Emit `66 [REX.B] 0F opc /ext dst, imm8` (pslldq/psrldq/psllq/psrlq/psrad). */
// local
function xaAeadSseShift(acc: unknown, opc: unknown, ext: unknown, dst: unknown, imm: unknown): unknown {
  const rex = xaAeadRex(0n, dst);
  const m = xaAeadModrm(ext, dst);
  return xaAeadEmitBytes(acc, ((rex === 0n) ? [102n, 15n, opc, m, imm] : [102n, rex, 15n, opc, m, imm]));
}

/** Emit 3-byte VEX (L=1, pp=66, W=0) instruction with optional trailing imm8 (imm < 0 omits imm8). */
// local
function xaAeadVex256(acc: unknown, mmmmm: unknown, vvvv: unknown, opc: unknown, reg: unknown, rm: unknown, imm: unknown): unknown {
  const rInv = ((reg >= 8n) ? 0n : 128n);
  const bInv = ((rm >= 8n) ? 0n : 32n);
  const b1 = (rInv + 64n + bInv + mmmmm);
  const b2 = (((15n - vvvv) * 8n) + 5n);
  const m = xaAeadModrm(reg, rm);
  return xaAeadEmitBytes(acc, ((imm < 0n) ? [196n, b1, b2, opc, m] : [196n, b1, b2, opc, m, imm]));
}

/** Emit `aesenc dst, src`. */
// local
function xaAeadAesenc(acc: unknown, dst: unknown, src: unknown): unknown {
  return xaAeadSse38(acc, 220n, dst, src);
}

/** Emit `aesenclast dst, src`. */
// local
function xaAeadAesenclast(acc: unknown, dst: unknown, src: unknown): unknown {
  return xaAeadSse38(acc, 221n, dst, src);
}

/** Emit `aeskeygenassist dst, src, imm8`. */
// local
function xaAeadAeskeygen(acc: unknown, dst: unknown, src: unknown, imm: unknown): unknown {
  return xaAeadSse3aImm(acc, 223n, dst, src, imm);
}

/** Emit `pclmulqdq dst, src, imm8`. */
// local
function xaAeadPclmul(acc: unknown, dst: unknown, src: unknown, imm: unknown): unknown {
  return xaAeadSse3aImm(acc, 68n, dst, src, imm);
}

/** Emit `pslldq dst, imm8` (byte shift left). */
// local
function xaAeadPslldq(acc: unknown, dst: unknown, imm: unknown): unknown {
  return xaAeadSseShift(acc, 115n, 7n, dst, imm);
}

/** Emit `psrldq dst, imm8` (byte shift right). */
// local
function xaAeadPsrldq(acc: unknown, dst: unknown, imm: unknown): unknown {
  return xaAeadSseShift(acc, 115n, 3n, dst, imm);
}

/** Emit `psllq dst, imm8` (64-bit lane shift left). */
// local
function xaAeadPsllq(acc: unknown, dst: unknown, imm: unknown): unknown {
  return xaAeadSseShift(acc, 115n, 6n, dst, imm);
}

/** Emit `psrlq dst, imm8` (64-bit lane shift right). */
// local
function xaAeadPsrlq(acc: unknown, dst: unknown, imm: unknown): unknown {
  return xaAeadSseShift(acc, 115n, 2n, dst, imm);
}

/** Emit `psrad dst, imm8` (32-bit lane arithmetic shift right). */
// local
function xaAeadPsrad(acc: unknown, dst: unknown, imm: unknown): unknown {
  return xaAeadSseShift(acc, 114n, 4n, dst, imm);
}

/** Emit `pand dst, src`. */
// local
function xaAeadPand(acc: unknown, dst: unknown, src: unknown): unknown {
  return xaAeadSse2(acc, 219n, dst, src);
}

/** Emit `por dst, src`. */
// local
function xaAeadPor(acc: unknown, dst: unknown, src: unknown): unknown {
  return xaAeadSse2(acc, 235n, dst, src);
}

/** Emit `vpshufb dst, src1, src2` (256-bit AVX2). */
// local
function xaAeadVpshufb(acc: unknown, dst: unknown, src1: unknown, src2: unknown): unknown {
  return xaAeadVex256(acc, 2n, src1, 0n, dst, src2, -1n);
}

/** Emit `vpshufd dst, src, imm8` (256-bit AVX2). */
// local
function xaAeadVpshufd(acc: unknown, dst: unknown, src: unknown, imm: unknown): unknown {
  return xaAeadVex256(acc, 1n, 0n, 112n, dst, src, imm);
}

/** Emit `vpslld dst, src, imm8` (256-bit AVX2). */
// local
function xaAeadVpslld(acc: unknown, dst: unknown, src: unknown, imm: unknown): unknown {
  return xaAeadVex256(acc, 1n, dst, 114n, 6n, src, imm);
}

/** Emit `vpsrld dst, src, imm8` (256-bit AVX2). */
// local
function xaAeadVpsrld(acc: unknown, dst: unknown, src: unknown, imm: unknown): unknown {
  return xaAeadVex256(acc, 1n, dst, 114n, 2n, src, imm);
}

/** Emit `vpor dst, src1, src2` (256-bit AVX2). */
// local
function xaAeadVpor(acc: unknown, dst: unknown, src1: unknown, src2: unknown): unknown {
  return xaAeadVex256(acc, 1n, src1, 235n, dst, src2, -1n);
}

/** Emit `vinserti128 dst, src1, xmm_src2, imm8`. */
// local
function xaAeadVinserti128(acc: unknown, dst: unknown, src1: unknown, src2: unknown, imm: unknown): unknown {
  return xaAeadVex256(acc, 3n, src1, 56n, dst, src2, imm);
}

/** Emit `vextracti128 xmm_dst, ymm_src, imm8`. */
// local
function xaAeadVextracti128(acc: unknown, dst: unknown, src: unknown, imm: unknown): unknown {
  return xaAeadVex256(acc, 3n, 0n, 57n, src, dst, imm);
}

/**
 * Emit `rt_aead_hw_probe(rdi=dummy) -> rax=flags` (1=sw, 3=aesni+pclmul, 5=avx2, 7=both).
 * Respects `ALIEN_NO_HW_AEAD=1` so tests can verify HW vs portable bit-exact parity on one host.
 */
// local
function xaRtAeadProbeOnto(acc: unknown): unknown {
  return xaAsm(
    acc,
    label("rt_aead_hw_probe"),
    movRrip(8n, "rt_cli_envp"),
    cmpRi(8n, 0n),
    jcc("e", ".Laead_probe_cpuid"),
    label(".Laead_env_lp"),
    movRm(9n, 8n, 0n),
    cmpRi(9n, 0n),
    jcc("e", ".Laead_probe_cpuid"),
    addRi(8n, 8n),
    leaRip(10n, ".Laead_env_key"),
    movRi(11n, 17n),
    label(".Laead_env_cmp"),
    cmpRi(11n, 0n),
    jcc("e", ".Laead_env_hit"),
    movzxRm8(0n, 9n, 0n),
    movzxRm8(2n, 10n, 0n),
    cmpRr(0n, 2n),
    jcc("ne", ".Laead_env_lp"),
    addRi(9n, 1n),
    addRi(10n, 1n),
    subRi(11n, 1n),
    jmp(".Laead_env_cmp"),
    label(".Laead_env_hit"),
    movzxRm8(0n, 9n, 0n),
    cmpRi(0n, 49n),
    jcc("ne", ".Laead_env_lp"),
    movzxRm8(0n, 9n, 1n),
    cmpRi(0n, 0n),
    jcc("ne", ".Laead_env_lp"),
    movRi(0n, 1n),
    ret(),
    label(".Laead_probe_cpuid"),
    push(3n),
    movRi(8n, 1n),
    movRi(0n, 1n),
    xorRr(1n, 1n),
    cpuid(),
    movRr(9n, 1n),
    movRr(10n, 9n),
    andRi(10n, 33554946n),
    cmpRi(10n, 33554946n),
    jcc("ne", ".Laead_probe_chk_avx2"),
    orRi(8n, 2n),
    label(".Laead_probe_chk_avx2"),
    movRr(10n, 9n),
    andRi(10n, 402653184n),
    cmpRi(10n, 402653184n),
    jcc("ne", ".Laead_probe_done"),
    xorRr(1n, 1n),
    xgetbv(),
    andRi(0n, 6n),
    cmpRi(0n, 6n),
    jcc("ne", ".Laead_probe_done"),
    xorRr(0n, 0n),
    cpuid(),
    cmpRi(0n, 7n),
    jcc("b", ".Laead_probe_done"),
    movRi(0n, 7n),
    xorRr(1n, 1n),
    cpuid(),
    testRi(3n, 32n),
    jcc("e", ".Laead_probe_done"),
    orRi(8n, 4n),
    label(".Laead_probe_done"),
    pop(3n),
    movRr(0n, 8n),
    ret(),
    label(".Laead_env_key"),
    ascii("ALIEN_NO_HW_AEAD=")
  );
}

/** Expand one AES-128 round key from xmm0 -> xmm0 (clobbers xmm1, xmm2) and store to `[rsp + off]`. */
// local
function xaAeadAes128RkStep(acc: unknown, rcon: unknown, off: unknown): unknown {
  const a1 = xaAeadAeskeygen(acc, 1n, 0n, rcon);
  const a2 = xaAsm(a1, pshufdXxi(1n, 1n, 255n), movdqaXx(2n, 0n));
  const a3 = xaAeadPslldq(a2, 2n, 4n);
  const a4 = xaAsm(a3, pxorXx(0n, 2n));
  const a5 = xaAeadPslldq(a4, 2n, 4n);
  const a6 = xaAsm(a5, pxorXx(0n, 2n));
  const a7 = xaAeadPslldq(a6, 2n, 4n);
  return xaAsm(a7, pxorXx(0n, 2n), pxorXx(0n, 1n), movdquMx(4n, off, 0n));
}

/** Expand all 11 AES-128 round keys from `xmm0` (key) into `[rsp + 0..175]`. */
// local
function xaAeadAes128ExpandLoop(acc: unknown, rcons: unknown, off: unknown): unknown {
  if ((rcons === null)) {
    return acc;
  } else {
    return xaAeadAes128ExpandLoop(xaAeadAes128RkStep(acc, head(rcons), off), tail(rcons), (off + 16n));
  }
}

/** Emit AES-128 key expansion from `[rdi]` (key_ptr) into `[rsp + 0..175]`. */
// local
function xaAeadAes128ExpandOnto(acc: unknown): unknown {
  return xaAeadAes128ExpandLoop(xaAsm(acc, movdquXm(0n, 7n, 0n), movdquMx(4n, 0n, 0n)), [1n, 2n, 4n, 8n, 16n, 32n, 64n, 128n, 27n, 54n], 16n);
}

/** Apply 10 AES-128 rounds to `xmm_blk` using round keys at `[rsp + 0..175]` (clobbers xmm15). */
// local
function xaAeadAes128Enc1Loop(acc: unknown, blk: unknown, rkOff: unknown): unknown {
  if ((rkOff === 160n)) {
    return xaAeadAesenclast(xaAsm(acc, movdquXm(15n, 4n, 160n)), blk, 15n);
  } else {
    return xaAeadAes128Enc1Loop(xaAeadAesenc(xaAsm(acc, movdquXm(15n, 4n, rkOff)), blk, 15n), blk, (rkOff + 16n));
  }
}

/** Encrypt 1 block in `xmm_blk` with round keys at `[rsp + 0..175]`. */
// local
function xaAeadAes128Enc1(acc: unknown, blk: unknown): unknown {
  return xaAeadAes128Enc1Loop(xaAsm(acc, movdquXm(15n, 4n, 0n), pxorXx(blk, 15n)), blk, 16n);
}

/** Apply 10 AES-128 rounds in parallel to 4 blocks in `xmm0..xmm3` using `[rsp + 0..175]` (clobbers xmm15). */
// local
function xaAeadAes128Enc4Loop(acc: unknown, rkOff: unknown): unknown {
  if ((rkOff === 160n)) {
    const a0 = xaAsm(acc, movdquXm(15n, 4n, 160n));
    const a1 = xaAeadAesenclast(a0, 0n, 15n);
    const a2 = xaAeadAesenclast(a1, 1n, 15n);
    const a3 = xaAeadAesenclast(a2, 2n, 15n);
    return xaAeadAesenclast(a3, 3n, 15n);
  } else {
    const a0 = xaAsm(acc, movdquXm(15n, 4n, rkOff));
    const a1 = xaAeadAesenc(a0, 0n, 15n);
    const a2 = xaAeadAesenc(a1, 1n, 15n);
    const a3 = xaAeadAesenc(a2, 2n, 15n);
    const a4 = xaAeadAesenc(a3, 3n, 15n);
    return xaAeadAes128Enc4Loop(a4, (rkOff + 16n));
  }
}

/** Encrypt 4 blocks in `xmm0..xmm3` with round keys at `[rsp + 0..175]`. */
// local
function xaAeadAes128Enc4(acc: unknown): unknown {
  return xaAeadAes128Enc4Loop(xaAsm(
    acc,
    movdquXm(15n, 4n, 0n),
    pxorXx(0n, 15n),
    pxorXx(1n, 15n),
    pxorXx(2n, 15n),
    pxorXx(3n, 15n)
  ), 16n);
}

/** Emit `rt_aead_aes128_ecb_hw(rdi=ctx) -> 0`: ctx = {key_ptr, in_ptr, out_ptr}. */
// local
function xaRtAeadEcbOnto(acc: unknown): unknown {
  const a0 = xaAsm(acc, label("rt_aead_aes128_ecb_hw"), subRi(4n, 184n), movRr(8n, 7n), movRm(7n, 8n, 0n));
  const a1 = xaAeadAes128ExpandOnto(a0);
  const a2 = xaAsm(a1, movRm(6n, 8n, 8n), movdquXm(3n, 6n, 0n));
  const a3 = xaAeadAes128Enc1(a2, 3n);
  return xaAsm(a3, movRm(2n, 8n, 16n), movdquMx(2n, 0n, 3n), addRi(4n, 184n), xorRr(0n, 0n), ret());
}

/**
 * Emit reflected GF(2^128) multiply-reduce: xmm10 = GHASH_mul(xmm10, xmm8=H1, xmm9=H_mid, xmm7=poly).
 * Clobbers xmm12, xmm13, xmm14, xmm15.
 */
// local
function xaAeadGhashMul(acc: unknown): unknown {
  const a0 = xaAsm(acc, movdqaXx(12n, 10n), movdqaXx(13n, 10n), pshufdXxi(14n, 10n, 78n), pxorXx(14n, 10n));
  const a1 = xaAeadPclmul(a0, 12n, 8n, 0n);
  const a2 = xaAeadPclmul(a1, 13n, 8n, 17n);
  const a3 = xaAeadPclmul(a2, 14n, 9n, 0n);
  const a4 = xaAsm(a3, pxorXx(14n, 12n), pxorXx(14n, 13n), movdqaXx(15n, 14n));
  const a5 = xaAeadPslldq(a4, 15n, 8n);
  const a6 = xaAeadPsrldq(a5, 14n, 8n);
  const a7 = xaAsm(a6, pxorXx(12n, 15n), pxorXx(13n, 14n));
  const a8 = xaAsm(a7, movdqaXx(14n, 12n));
  const a9 = xaAeadPclmul(a8, 14n, 7n, 0n);
  const a10 = xaAsm(a9, pshufdXxi(12n, 12n, 78n), pxorXx(12n, 14n), movdqaXx(14n, 12n));
  const a11 = xaAeadPclmul(a10, 14n, 7n, 0n);
  return xaAsm(a11, pshufdXxi(12n, 12n, 78n), pxorXx(12n, 14n), movdqaXx(10n, 13n), pxorXx(10n, 12n));
}

/**
 * Emit `H1 = (H_ref << 1) mod P_r` from `xmm8 = H_ref`, and `xmm9 = pshufd(H1, 0x4E) ^ H1`.
 * Clobbers xmm12, xmm13, xmm14.
 */
// local
function xaAeadGhashInitH(acc: unknown): unknown {
  const a0 = xaAsm(acc, pshufdXxi(12n, 8n, 255n));
  const a1 = xaAeadPsrad(a0, 12n, 31n);
  const a2 = xaAsm(a1, movdqaXx(13n, 8n), movdqaXx(14n, 8n));
  const a3 = xaAeadPsllq(a2, 13n, 1n);
  const a4 = xaAeadPsrlq(a3, 14n, 63n);
  const a5 = xaAeadPslldq(a4, 14n, 8n);
  const a6 = xaAeadPor(a5, 13n, 14n);
  const a7 = xaAsm(a6, movdquXrip(14n, ".Laead_ghash_pr"));
  const a8 = xaAeadPand(a7, 12n, 14n);
  return xaAsm(a8, movdqaXx(8n, 13n), pxorXx(8n, 12n), pshufdXxi(9n, 8n, 78n), pxorXx(9n, 8n));
}

/** Emit GHASH feed of a single 16-byte big-endian block in `xmm_blk` into `xmm10` (clobbers xmm_blk, xmm12..15). */
// local
function xaAeadGhashBlock(acc: unknown, blk: unknown): unknown {
  return xaAeadGhashMul(xaAsm(acc, pshufbXx(blk, 6n), pxorXx(10n, blk)));
}

/** Emit a zero-padded partial-block copy (rsi=src, rcx=rem in 1..15) into `[rsp+192..207]`, load to `xmm0`, and GHASH. */
// local
function xaAeadGhashPartial(acc: unknown, lblPfx: unknown): unknown {
  return xaAeadGhashBlock(xaAsm(
    acc,
    pxorXx(0n, 0n),
    movdquMx(4n, 192n, 0n),
    xorRr(2n, 2n),
    label((lblPfx + "_cp")),
    movzxRm8(0n, 6n, 0n),
    movRr(10n, 4n),
    addRi(10n, 192n),
    addRr(10n, 2n),
    movMr8(10n, 0n, 0n),
    addRi(6n, 1n),
    addRi(2n, 1n),
    cmpRr(2n, 1n),
    jcc("b", (lblPfx + "_cp")),
    movdquXm(0n, 4n, 192n)
  ), 0n);
}

/**
 * Emit the 4-block AES-CTR + GHASH bulk loop for `rt_aead_aes128_gcm_hw`.
 * On entry: rsi=in_ptr, rdx=out_ptr, rcx=rem_len, r9=is_decrypt.
 */
// local
function xaAeadGcmBulk4Onto(acc: unknown): unknown {
  const a0 = xaAsm(
    acc,
    label(".Lgcm_bulk4"),
    cmpRi(1n, 64n),
    jcc("b", ".Lgcm_bulk1"),
    movdquXrip(12n, ".Laead_ctr1"),
    padddXx(11n, 12n),
    movdqaXx(0n, 11n),
    pshufbXx(0n, 6n),
    padddXx(11n, 12n),
    movdqaXx(1n, 11n),
    pshufbXx(1n, 6n),
    padddXx(11n, 12n),
    movdqaXx(2n, 11n),
    pshufbXx(2n, 6n),
    padddXx(11n, 12n),
    movdqaXx(3n, 11n),
    pshufbXx(3n, 6n)
  );
  const a1 = xaAeadAes128Enc4(a0);
  const a2 = xaAsm(
    a1,
    movdquXm(4n, 6n, 0n),
    movdquXm(5n, 6n, 16n),
    pxorXx(0n, 4n),
    pxorXx(1n, 5n),
    movdquMx(2n, 0n, 0n),
    movdquMx(2n, 16n, 1n),
    movdquXm(12n, 6n, 32n),
    movdquXm(13n, 6n, 48n),
    pxorXx(2n, 12n),
    pxorXx(3n, 13n),
    movdquMx(2n, 32n, 2n),
    movdquMx(2n, 48n, 3n),
    cmpRi(9n, 0n),
    jcc("ne", ".Lgcm_bulk4_next")
  );
  const a3 = xaAeadGhashBlock(a2, 0n);
  const a4 = xaAeadGhashBlock(a3, 1n);
  const a5 = xaAeadGhashBlock(a4, 2n);
  const a6 = xaAeadGhashBlock(a5, 3n);
  return xaAsm(
    a6,
    label(".Lgcm_bulk4_next"),
    addRi(6n, 64n),
    addRi(2n, 64n),
    subRi(1n, 64n),
    jmp(".Lgcm_bulk4")
  );
}

/** Emit the 1-block + partial-tail AES-CTR + GHASH epilogue for `rt_aead_aes128_gcm_hw`. */
// local
function xaAeadGcmTailOnto(acc: unknown): unknown {
  const a0 = xaAsm(
    acc,
    label(".Lgcm_bulk1"),
    cmpRi(1n, 16n),
    jcc("b", ".Lgcm_rem"),
    movdquXrip(12n, ".Laead_ctr1"),
    padddXx(11n, 12n),
    movdqaXx(0n, 11n),
    pshufbXx(0n, 6n)
  );
  const a1 = xaAeadAes128Enc1(a0, 0n);
  const a2 = xaAsm(
    a1,
    movdquXm(4n, 6n, 0n),
    pxorXx(0n, 4n),
    movdquMx(2n, 0n, 0n),
    cmpRi(9n, 0n),
    jcc("ne", ".Lgcm_bulk1_next")
  );
  const a3 = xaAeadGhashBlock(a2, 0n);
  const a4 = xaAsm(
    a3,
    label(".Lgcm_bulk1_next"),
    addRi(6n, 16n),
    addRi(2n, 16n),
    subRi(1n, 16n),
    jmp(".Lgcm_bulk1"),
    label(".Lgcm_rem"),
    cmpRi(1n, 0n),
    jcc("e", ".Lgcm_payload_done"),
    movdquXrip(12n, ".Laead_ctr1"),
    padddXx(11n, 12n),
    movdqaXx(0n, 11n),
    pshufbXx(0n, 6n)
  );
  const a5 = xaAeadAes128Enc1(a4, 0n);
  const a6 = xaAsm(
    a5,
    movdquMx(4n, 192n, 0n),
    pxorXx(1n, 1n),
    movdquMx(4n, 216n, 1n),
    xorRr(10n, 10n),
    label(".Lgcm_rem_lp"),
    movzxRm8(0n, 6n, 0n),
    movRr(11n, 4n),
    addRi(11n, 192n),
    addRr(11n, 10n),
    movzxRm8(8n, 11n, 0n),
    xorRr(8n, 0n),
    movMr8(2n, 0n, 8n),
    cmpRi(9n, 0n),
    jcc("ne", ".Lgcm_rem_next"),
    movRr(11n, 4n),
    addRi(11n, 216n),
    addRr(11n, 10n),
    movMr8(11n, 0n, 8n),
    label(".Lgcm_rem_next"),
    addRi(6n, 1n),
    addRi(2n, 1n),
    addRi(10n, 1n),
    cmpRr(10n, 1n),
    jcc("b", ".Lgcm_rem_lp"),
    cmpRi(9n, 0n),
    jcc("ne", ".Lgcm_success"),
    movdquXm(0n, 4n, 216n)
  );
  return xaAeadGhashBlock(a6, 0n);
}

/** Hash the ciphertext before entering the AES-CTR loop on open. Seal jumps straight to CTR. */
// local
function xaAeadGcmAuthOnto(acc: unknown): unknown {
  const a0 = xaAsm(
    acc,
    movRm(9n, 8n, 64n),
    cmpRi(9n, 0n),
    jcc("e", ".Lgcm_ctr_setup"),
    movRm(6n, 8n, 32n),
    movRm(1n, 8n, 40n),
    label(".Lgcm_auth_lp"),
    cmpRi(1n, 16n),
    jcc("b", ".Lgcm_auth_rem"),
    movdquXm(0n, 6n, 0n)
  );
  const a1 = xaAeadGhashBlock(a0, 0n);
  const a2 = xaAsm(
    a1,
    addRi(6n, 16n),
    subRi(1n, 16n),
    jmp(".Lgcm_auth_lp"),
    label(".Lgcm_auth_rem"),
    cmpRi(1n, 0n),
    jcc("e", ".Lgcm_lenblk")
  );
  return xaAsm(xaAeadGhashPartial(a2, ".Lgcm_auth"), jmp(".Lgcm_lenblk"));
}

/** Emit AES-NI/PCLMULQDQ GCM. Seal writes the tag; open verifies it before CTR. Return 1 on success. */
// local
function xaRtAeadGcmOnto(acc: unknown): unknown {
  const a0 = xaAsm(acc, label("rt_aead_aes128_gcm_hw"), subRi(4n, 248n), movMr(4n, 208n, 7n), movRm(7n, 7n, 0n));
  const a1 = xaAeadAes128ExpandOnto(a0);
  const a2 = xaAsm(a1, movdquXrip(6n, ".Laead_bswap"), movdquXrip(7n, ".Laead_ghash_poly"), pxorXx(8n, 8n));
  const a3 = xaAeadAes128Enc1(a2, 8n);
  const a4 = xaAeadGhashInitH(xaAsm(a3, pshufbXx(8n, 6n)));
  const a5 = xaAsm(
    a4,
    movRm(8n, 4n, 208n),
    movRm(6n, 8n, 8n),
    movRm(0n, 6n, 0n),
    movMr(4n, 192n, 0n),
    movRm32(0n, 6n, 8n),
    movMr32(4n, 200n, 0n),
    movRi(0n, 16777216n),
    movMr32(4n, 204n, 0n),
    movdquXm(11n, 4n, 192n),
    movdqaXx(0n, 11n)
  );
  const a6 = xaAeadAes128Enc1(a5, 0n);
  const a7 = xaAsm(
    a6,
    movdquMx(4n, 176n, 0n),
    pshufbXx(11n, 6n),
    pxorXx(10n, 10n),
    movRm(6n, 8n, 16n),
    movRm(1n, 8n, 24n),
    label(".Lgcm_aad_lp"),
    cmpRi(1n, 16n),
    jcc("b", ".Lgcm_aad_rem"),
    movdquXm(0n, 6n, 0n)
  );
  const a8 = xaAeadGhashBlock(a7, 0n);
  const a9 = xaAsm(
    a8,
    addRi(6n, 16n),
    subRi(1n, 16n),
    jmp(".Lgcm_aad_lp"),
    label(".Lgcm_aad_rem"),
    cmpRi(1n, 0n),
    jcc("e", ".Lgcm_aad_done")
  );
  const a10 = xaAeadGhashPartial(a9, ".Lgcm_aad");
  const auth = xaAeadGcmAuthOnto(xaAsm(a10, label(".Lgcm_aad_done"), movRm(8n, 4n, 208n)));
  const a11 = xaAsm(
    auth,
    label(".Lgcm_ctr_setup"),
    movRm(8n, 4n, 208n),
    movRm(6n, 8n, 32n),
    movRm(1n, 8n, 40n),
    movRm(2n, 8n, 48n),
    movRm(9n, 8n, 64n)
  );
  const a12 = xaAeadGcmBulk4Onto(a11);
  const a13 = xaAeadGcmTailOnto(a12);
  const a14 = xaAsm(
    a13,
    label(".Lgcm_payload_done"),
    cmpRi(9n, 0n),
    jcc("ne", ".Lgcm_success"),
    label(".Lgcm_lenblk"),
    movRm(8n, 4n, 208n),
    movRm(0n, 8n, 40n),
    shlRi(0n, 3n),
    movMr(4n, 192n, 0n),
    movRm(0n, 8n, 24n),
    shlRi(0n, 3n),
    movMr(4n, 200n, 0n),
    movdquXm(0n, 4n, 192n),
    pxorXx(10n, 0n)
  );
  const a15 = xaAeadGhashMul(a14);
  return xaAsm(
    a15,
    pshufbXx(10n, 6n),
    movdquXm(0n, 4n, 176n),
    pxorXx(10n, 0n),
    movRm(2n, 8n, 56n),
    cmpRi(9n, 0n),
    jcc("e", ".Lgcm_store_tag"),
    movdquXm(0n, 2n, 0n),
    pxorXx(10n, 0n),
    movdquMx(4n, 192n, 10n),
    movRm(0n, 4n, 192n),
    movRm(2n, 4n, 200n),
    orRr(0n, 2n),
    jcc("e", ".Lgcm_ctr_setup"),
    xorRr(0n, 0n),
    addRi(4n, 248n),
    ret(),
    label(".Lgcm_store_tag"),
    movdquMx(2n, 0n, 10n),
    label(".Lgcm_success"),
    movRi(0n, 1n),
    addRi(4n, 248n),
    ret()
  );
}

/** Emit one AVX2 ChaCha20 column/diagonal quarter-round pair on (a0..d0) and (a1..d1) interleaved. */
// local
function xaAeadCcQr2(acc: unknown, a0: unknown, b0: unknown, c0: unknown, d0: unknown, a1: unknown, b1: unknown, c1: unknown, d1: unknown): unknown {
  const s0 = xaAsm(acc, vpadddYyy(a0, a0, b0), vpadddYyy(a1, a1, b1), vpxorYyy(d0, d0, a0), vpxorYyy(d1, d1, a1));
  const s1 = xaAeadVpshufb(xaAeadVpshufb(s0, d0, d0, 13n), d1, d1, 13n);
  const s2 = xaAsm(s1, vpadddYyy(c0, c0, d0), vpadddYyy(c1, c1, d1), vpxorYyy(b0, b0, c0), vpxorYyy(b1, b1, c1));
  const s3 = xaAeadVpor(xaAeadVpsrld(xaAeadVpslld(s2, 15n, b0, 12n), b0, b0, 20n), b0, b0, 15n);
  const s4 = xaAeadVpor(xaAeadVpsrld(xaAeadVpslld(s3, 15n, b1, 12n), b1, b1, 20n), b1, b1, 15n);
  const s5 = xaAsm(s4, vpadddYyy(a0, a0, b0), vpadddYyy(a1, a1, b1), vpxorYyy(d0, d0, a0), vpxorYyy(d1, d1, a1));
  const s6 = xaAeadVpshufb(xaAeadVpshufb(s5, d0, d0, 14n), d1, d1, 14n);
  const s7 = xaAsm(s6, vpadddYyy(c0, c0, d0), vpadddYyy(c1, c1, d1), vpxorYyy(b0, b0, c0), vpxorYyy(b1, b1, c1));
  const s8 = xaAeadVpor(xaAeadVpsrld(xaAeadVpslld(s7, 15n, b0, 7n), b0, b0, 25n), b0, b0, 15n);
  return xaAeadVpor(xaAeadVpsrld(xaAeadVpslld(s8, 15n, b1, 7n), b1, b1, 25n), b1, b1, 15n);
}

/** Emit one ChaCha20 double-round on 4 blocks in ymm0..ymm7. */
// local
function xaAeadCcDr4(acc: unknown): unknown {
  const a1 = xaAeadCcQr2(acc, 0n, 1n, 2n, 3n, 4n, 5n, 6n, 7n);
  const a2 = xaAeadVpshufd(xaAeadVpshufd(a1, 1n, 1n, 57n), 5n, 5n, 57n);
  const a3 = xaAeadVpshufd(xaAeadVpshufd(a2, 2n, 2n, 78n), 6n, 6n, 78n);
  const a4 = xaAeadVpshufd(xaAeadVpshufd(a3, 3n, 3n, 147n), 7n, 7n, 147n);
  const a5 = xaAeadCcQr2(a4, 0n, 1n, 2n, 3n, 4n, 5n, 6n, 7n);
  const a6 = xaAeadVpshufd(xaAeadVpshufd(a5, 1n, 1n, 147n), 5n, 5n, 147n);
  const a7 = xaAeadVpshufd(xaAeadVpshufd(a6, 2n, 2n, 78n), 6n, 6n, 78n);
  return xaAeadVpshufd(xaAeadVpshufd(a7, 3n, 3n, 57n), 7n, 7n, 57n);
}

/** Emit `vpxor xmm15, xmm_src1, [rsi + disp]` (128-bit VEX, disp >= 0). */
// local
function xaAeadVpxorRsi(acc: unknown, src1: unknown, disp: unknown): unknown {
  const b1 = 97n;
  const b2 = (((15n - src1) * 8n) + 1n);
  if ((disp < 128n)) {
    return xaAeadEmitBytes(acc, [196n, b1, b2, 239n, 126n, disp]);
  } else {
    return xaAeadEmitBytes(acc, [
      196n,
      b1,
      b2,
      239n,
      190n,
      (disp & 255n),
      ((disp >> 8n) & 255n),
      ((disp >> 16n) & 255n),
      ((disp >> 24n) & 255n)
    ]);
  }
}

/** Emit `vmovdqu [rdx + disp], xmm15` (128-bit VEX, disp >= 0). */
// local
function xaAeadVmovdquRdx15(acc: unknown, disp: unknown): unknown {
  if ((disp < 128n)) {
    return xaAeadEmitBytes(acc, [197n, 122n, 127n, 122n, disp]);
  } else {
    return xaAeadEmitBytes(acc, [
      197n,
      122n,
      127n,
      186n,
      (disp & 255n),
      ((disp >> 8n) & 255n),
      ((disp >> 16n) & 255n),
      ((disp >> 24n) & 255n)
    ]);
  }
}

/** Emit XOR+store of one 64-byte block from low 128-bit lanes of (r0..r3) into [rdx+off] from [rsi+off]. */
// local
function xaAeadCcXorLo(acc: unknown, r0: unknown, r1: unknown, r2: unknown, r3: unknown, off: unknown): unknown {
  const a0 = xaAeadVmovdquRdx15(xaAeadVpxorRsi(acc, r0, off), off);
  const a1 = xaAeadVmovdquRdx15(xaAeadVpxorRsi(a0, r1, (off + 16n)), (off + 16n));
  const a2 = xaAeadVmovdquRdx15(xaAeadVpxorRsi(a1, r2, (off + 32n)), (off + 32n));
  return xaAeadVmovdquRdx15(xaAeadVpxorRsi(a2, r3, (off + 48n)), (off + 48n));
}

/** Emit XOR+store of one 64-byte block from high 128-bit lanes of (r0..r3) into [rdx+off] from [rsi+off]. */
// local
function xaAeadCcXorHi(acc: unknown, r0: unknown, r1: unknown, r2: unknown, r3: unknown, off: unknown): unknown {
  const a0 = xaAeadVmovdquRdx15(xaAeadVpxorRsi(xaAeadVextracti128(acc, 15n, r0, 1n), 15n, off), off);
  const a1 = xaAeadVmovdquRdx15(xaAeadVpxorRsi(xaAeadVextracti128(a0, 15n, r1, 1n), 15n, (off + 16n)), (off + 16n));
  const a2 = xaAeadVmovdquRdx15(xaAeadVpxorRsi(xaAeadVextracti128(a1, 15n, r2, 1n), 15n, (off + 32n)), (off + 32n));
  return xaAeadVmovdquRdx15(xaAeadVpxorRsi(xaAeadVextracti128(a2, 15n, r3, 1n), 15n, (off + 48n)), (off + 48n));
}

/**
 * Emit `rt_aead_chacha20_avx2(rdi=ctx) -> rax=bytes_done` (multiple of 256).
 * ctx = {key_ptr, nonce_ptr, ctr_u32, in_ptr, in_len, out_ptr}. Return 0 without
 * writing if the requested stream (including its scalar tail) would wrap the counter.
 */
// local
function xaRtAeadChacha20Onto(acc: unknown): unknown {
  const a0 = xaAsm(
    acc,
    label("rt_aead_chacha20_avx2"),
    movRm(1n, 7n, 32n),
    cmpRi(1n, 256n),
    jcc("b", ".Lcc_zero"),
    movRm(9n, 7n, 16n),
    movRi(8n, 4294967296n),
    cmpRr(9n, 8n),
    jcc("ae", ".Lcc_zero"),
    subRr(8n, 9n),
    shlRi(8n, 6n),
    cmpRr(1n, 8n),
    jcc("a", ".Lcc_zero"),
    subRi(4n, 56n),
    movdquXrip(8n, ".Laead_cc_sigma"),
    movRm(6n, 7n, 0n),
    movdquXm(9n, 6n, 0n),
    movdquXm(10n, 6n, 16n),
    movRm(6n, 7n, 8n),
    movRm32(0n, 7n, 16n),
    movMr32(4n, 0n, 0n),
    movRm32(0n, 6n, 0n),
    movMr32(4n, 4n, 0n),
    movRm32(0n, 6n, 4n),
    movMr32(4n, 8n, 0n),
    movRm32(0n, 6n, 8n),
    movMr32(4n, 12n, 0n),
    movdquXm(11n, 4n, 0n)
  );
  const a1 = xaAeadVinserti128(a0, 8n, 8n, 8n, 1n);
  const a2 = xaAeadVinserti128(a1, 9n, 9n, 9n, 1n);
  const a3 = xaAeadVinserti128(a2, 10n, 10n, 10n, 1n);
  const a4 = xaAeadVinserti128(a3, 11n, 11n, 11n, 1n);
  const a5 = xaAsm(
    a4,
    leaRip(8n, ".Laead_cc_inc01"),
    vmovdquYm(15n, 8n, 0n),
    vpadddYyy(11n, 11n, 15n),
    leaRip(8n, ".Laead_cc_inc22"),
    vmovdquYm(15n, 8n, 0n),
    vpadddYyy(12n, 11n, 15n),
    leaRip(8n, ".Laead_cc_rot16"),
    vmovdquYm(13n, 8n, 0n),
    leaRip(8n, ".Laead_cc_rot8"),
    vmovdquYm(14n, 8n, 0n),
    movRm(6n, 7n, 24n),
    movRm(2n, 7n, 40n),
    xorRr(9n, 9n),
    label(".Lcc_lp"),
    cmpRi(1n, 256n),
    jcc("b", ".Lcc_done"),
    vpxorYyy(15n, 15n, 15n),
    vpadddYyy(0n, 8n, 15n),
    vpadddYyy(1n, 9n, 15n),
    vpadddYyy(2n, 10n, 15n),
    vpadddYyy(3n, 11n, 15n),
    vpadddYyy(4n, 8n, 15n),
    vpadddYyy(5n, 9n, 15n),
    vpadddYyy(6n, 10n, 15n),
    vpadddYyy(7n, 12n, 15n),
    movRi(10n, 10n),
    label(".Lcc_rnd")
  );
  const a6 = xaAeadCcDr4(a5);
  const a7 = xaAsm(
    a6,
    subRi(10n, 1n),
    jcc("ne", ".Lcc_rnd"),
    vpadddYyy(0n, 0n, 8n),
    vpadddYyy(1n, 1n, 9n),
    vpadddYyy(2n, 2n, 10n),
    vpadddYyy(3n, 3n, 11n),
    vpadddYyy(4n, 4n, 8n),
    vpadddYyy(5n, 5n, 9n),
    vpadddYyy(6n, 6n, 10n),
    vpadddYyy(7n, 7n, 12n)
  );
  const a8 = xaAeadCcXorLo(a7, 0n, 1n, 2n, 3n, 0n);
  const a9 = xaAeadCcXorHi(a8, 0n, 1n, 2n, 3n, 64n);
  const a10 = xaAeadCcXorLo(a9, 4n, 5n, 6n, 7n, 128n);
  const a11 = xaAeadCcXorHi(a10, 4n, 5n, 6n, 7n, 192n);
  return xaAsm(
    a11,
    leaRip(8n, ".Laead_cc_inc44"),
    vmovdquYm(15n, 8n, 0n),
    vpadddYyy(11n, 11n, 15n),
    vpadddYyy(12n, 12n, 15n),
    addRi(6n, 256n),
    addRi(2n, 256n),
    addRi(9n, 256n),
    subRi(1n, 256n),
    jmp(".Lcc_lp"),
    label(".Lcc_done"),
    vzeroupper(),
    addRi(4n, 56n),
    movRr(0n, 9n),
    ret(),
    label(".Lcc_zero"),
    xorRr(0n, 0n),
    ret()
  );
}

/** Emit 16-byte / 32-byte aligned constant tables shared by AES-GCM and AVX2 ChaCha20. */
// local
function xaRtAeadConstsOnto(acc: unknown): unknown {
  const a0 = xaAsm(acc, align16(), label(".Laead_bswap"));
  const a1 = xaAeadEmitBytes(a0, [15n, 14n, 13n, 12n, 11n, 10n, 9n, 8n, 7n, 6n, 5n, 4n, 3n, 2n, 1n, 0n]);
  const a2 = xaAsm(a1, label(".Laead_ghash_poly"));
  const a3 = xaAeadEmitBytes(a2, [0n, 0n, 0n, 0n, 0n, 0n, 0n, 194n, 0n, 0n, 0n, 0n, 0n, 0n, 0n, 0n]);
  const a4 = xaAsm(a3, label(".Laead_ghash_pr"));
  const a5 = xaAeadEmitBytes(a4, [1n, 0n, 0n, 0n, 0n, 0n, 0n, 0n, 0n, 0n, 0n, 0n, 0n, 0n, 0n, 194n]);
  const a6 = xaAsm(a5, label(".Laead_ctr1"));
  const a7 = xaAeadEmitBytes(a6, [1n, 0n, 0n, 0n, 0n, 0n, 0n, 0n, 0n, 0n, 0n, 0n, 0n, 0n, 0n, 0n]);
  const a8 = xaAsm(a7, label(".Laead_cc_sigma"), ascii("expand 32-byte k"));
  const a9 = xaAsm(a8, label(".Laead_cc_inc01"));
  const a10 = xaAeadEmitBytes(a9, [
    0n,
    0n,
    0n,
    0n,
    0n,
    0n,
    0n,
    0n,
    0n,
    0n,
    0n,
    0n,
    0n,
    0n,
    0n,
    0n,
    1n,
    0n,
    0n,
    0n,
    0n,
    0n,
    0n,
    0n,
    0n,
    0n,
    0n,
    0n,
    0n,
    0n,
    0n,
    0n
  ]);
  const a11 = xaAsm(a10, label(".Laead_cc_inc22"));
  const a12 = xaAeadEmitBytes(a11, [
    2n,
    0n,
    0n,
    0n,
    0n,
    0n,
    0n,
    0n,
    0n,
    0n,
    0n,
    0n,
    0n,
    0n,
    0n,
    0n,
    2n,
    0n,
    0n,
    0n,
    0n,
    0n,
    0n,
    0n,
    0n,
    0n,
    0n,
    0n,
    0n,
    0n,
    0n,
    0n
  ]);
  const a13 = xaAsm(a12, label(".Laead_cc_inc44"));
  const a14 = xaAeadEmitBytes(a13, [
    4n,
    0n,
    0n,
    0n,
    0n,
    0n,
    0n,
    0n,
    0n,
    0n,
    0n,
    0n,
    0n,
    0n,
    0n,
    0n,
    4n,
    0n,
    0n,
    0n,
    0n,
    0n,
    0n,
    0n,
    0n,
    0n,
    0n,
    0n,
    0n,
    0n,
    0n,
    0n
  ]);
  const a15 = xaAsm(a14, label(".Laead_cc_rot16"));
  const a16 = xaAeadEmitBytes(a15, [
    2n,
    3n,
    0n,
    1n,
    6n,
    7n,
    4n,
    5n,
    10n,
    11n,
    8n,
    9n,
    14n,
    15n,
    12n,
    13n,
    2n,
    3n,
    0n,
    1n,
    6n,
    7n,
    4n,
    5n,
    10n,
    11n,
    8n,
    9n,
    14n,
    15n,
    12n,
    13n
  ]);
  const a17 = xaAsm(a16, label(".Laead_cc_rot8"));
  return xaAeadEmitBytes(a17, [
    3n,
    0n,
    1n,
    2n,
    7n,
    4n,
    5n,
    6n,
    11n,
    8n,
    9n,
    10n,
    15n,
    12n,
    13n,
    14n,
    3n,
    0n,
    1n,
    2n,
    7n,
    4n,
    5n,
    6n,
    11n,
    8n,
    9n,
    10n,
    15n,
    12n,
    13n,
    14n
  ]);
}

/** True when any AEAD runtime entry is present in the shaken runtime routine set `rt-names`. */
export function xaRtAeadNeededP(rtNames: unknown): unknown {
  return (
    al_bool((!(xaSbHasP("rt_b_bytes_aes128_ecb_block", rtNames) === null))) ||
    (
      al_bool((!(xaSbHasP("rt_b_bytes_aes128_gcm_seal", rtNames) === null))) ||
      (
        al_bool((!(xaSbHasP("rt_b_bytes_aes128_gcm_open", rtNames) === null))) ||
        (
          al_bool((!(xaSbHasP("rt_b_bytes_chacha20_poly1305_seal", rtNames) === null))) ||
          al_bool((!(xaSbHasP("rt_b_bytes_chacha20_poly1305_open", rtNames) === null)))
        )
      )
    )
  );
}

/** Emit all x86-64 hardware AEAD leaves and their aligned constants as an xa-asm IR list. */
export function xaRtAeadX64Ir(): unknown {
  return reverse(
    (() => {
      const __th_1 = null;
      const __th_2 = xaRtAeadProbeOnto(__th_1);
      const __th_3 = xaRtAeadEcbOnto(__th_2);
      const __th_4 = xaRtAeadGcmOnto(__th_3);
      const __th_5 = xaRtAeadChacha20Onto(__th_4);
      return xaRtAeadConstsOnto(__th_5);
    })()
  );
}

