// [Alien pure view (ts) | 68 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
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

/** Store a list of 32-bit little-endian words to `[rsp + off]` using scratch GPR `tmp`. */
// local
function xaAeadStoreU32s(acc: unknown, tmp: unknown, off: unknown, ws: unknown): unknown {
  if ((ws === null)) {
    return acc;
  } else {
    return xaAeadStoreU32s(xaAsm(acc, movRi(tmp, head(ws)), movMr32(4n, off, tmp)), tmp, (off + 4n), tail(ws));
  }
}

/** Materialize a 128-bit constant via instructions into `[rsp + off]` and load into `xmm` (clobbers `tmp`). */
// local
function xaAeadLoadXmm128(acc: unknown, xmm: unknown, tmp: unknown, off: unknown, ws: unknown): unknown {
  return xaAsm(xaAeadStoreU32s(acc, tmp, off, ws), movdquXm(xmm, 4n, off));
}

/** Materialize a 256-bit constant via instructions into `[rsp + off]` and load into `ymm` (clobbers `tmp`). */
// local
function xaAeadLoadYmm256(acc: unknown, ymm: unknown, tmp: unknown, off: unknown, ws: unknown): unknown {
  return xaAsm(xaAeadStoreU32s(acc, tmp, off, ws), vmovdquYm(ymm, 4n, off));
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
    subRi(4n, 24n),
    movRi(0n, 1162431553n),
    movMr32(4n, 0n, 0n),
    movRi(0n, 1330536270n),
    movMr32(4n, 4n, 0n),
    movRi(0n, 1599555679n),
    movMr32(4n, 8n, 0n),
    movRi(0n, 1145128257n),
    movMr32(4n, 12n, 0n),
    movRi(0n, 61n),
    movMr8(4n, 16n, 0n),
    label(".Laead_env_lp"),
    movRm(9n, 8n, 0n),
    cmpRi(9n, 0n),
    jcc("e", ".Laead_env_none"),
    addRi(8n, 8n),
    movRr(10n, 4n),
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
    addRi(4n, 24n),
    movRi(0n, 1n),
    ret(),
    label(".Laead_env_none"),
    addRi(4n, 24n),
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
    ret()
  );
}

/**
 * Expand one AES round key into xmm `dst` from lane `shuf` of aeskeygenassist(`src`, rcon) and store it to
 * `[rsp + off]` (clobbers xmm1, xmm2). AES-128 uses dst = src = xmm0 with lane 0xFF.
 */
// local
function xaAeadRkStep(acc: unknown, dst: unknown, src: unknown, rcon: unknown, shuf: unknown, off: unknown): unknown {
  const a1 = xaAeadAeskeygen(acc, 1n, src, rcon);
  const a2 = xaAsm(a1, pshufdXxi(1n, 1n, shuf), movdqaXx(2n, dst));
  const a3 = xaAeadPslldq(a2, 2n, 4n);
  const a4 = xaAsm(a3, pxorXx(dst, 2n));
  const a5 = xaAeadPslldq(a4, 2n, 4n);
  const a6 = xaAsm(a5, pxorXx(dst, 2n));
  const a7 = xaAeadPslldq(a6, 2n, 4n);
  return xaAsm(a7, pxorXx(dst, 2n), pxorXx(dst, 1n), movdquMx(4n, off, dst));
}

/** Expand AES-128 round keys 1..10 from `xmm0` (key) into `[rsp + 16..175]`. */
// local
function xaAeadAes128ExpandLoop(acc: unknown, rcons: unknown, off: unknown): unknown {
  if ((rcons === null)) {
    return acc;
  } else {
    return xaAeadAes128ExpandLoop(xaAeadRkStep(acc, 0n, 0n, head(rcons), 255n, off), tail(rcons), (off + 16n));
  }
}

/** Emit AES-128 key expansion from `[rdi]` (key_ptr) into `[rsp + 0..175]`. */
// local
function xaAeadAes128ExpandOnto(acc: unknown): unknown {
  return xaAeadAes128ExpandLoop(xaAsm(acc, movdquXm(0n, 7n, 0n), movdquMx(4n, 0n, 0n)), [1n, 2n, 4n, 8n, 16n, 32n, 64n, 128n, 27n, 54n], 16n);
}

/**
 * Expand AES-256 round-key pairs into `[rsp + off]`: even keys take SubWord(RotWord) + rcon of xmm3's last word,
 * odd keys take SubWord of xmm0's last word (FIPS 197 section 5.2, Nk = 8).
 */
// local
function xaAeadAes256ExpandLoop(acc: unknown, rcons: unknown, off: unknown): unknown {
  const a1 = xaAeadRkStep(acc, 0n, 3n, head(rcons), 255n, off);
  if ((tail(rcons) === null)) {
    return a1;
  } else {
    return xaAeadAes256ExpandLoop(xaAeadRkStep(a1, 3n, 0n, 0n, 170n, (off + 16n)), tail(rcons), (off + 32n));
  }
}

/** Emit AES-256 key expansion from `[rdi]` (32-byte key_ptr) into `[rsp + 0..239]`. */
// local
function xaAeadAes256ExpandOnto(acc: unknown): unknown {
  return xaAeadAes256ExpandLoop(xaAsm(acc, movdquXm(0n, 7n, 0n), movdquXm(3n, 7n, 16n), movdquMx(4n, 0n, 0n), movdquMx(4n, 16n, 3n)), [1n, 2n, 4n, 8n, 16n, 32n, 64n], 32n);
}

/** Emit the AES-128 (`nr` = 10) or AES-256 (`nr` = 14) key schedule from `[rdi]` into `[rsp + 0 .. 16 * nr + 15]`. */
// local
function xaAeadExpandOnto(acc: unknown, nr: unknown): unknown {
  if ((nr === 14n)) {
    return xaAeadAes256ExpandOnto(acc);
  } else {
    return xaAeadAes128ExpandOnto(acc);
  }
}

/** Apply the remaining AES rounds to `xmm_blk` using round keys at `[rsp + rk-off .. last]` (clobbers xmm15). */
// local
function xaAeadEnc1Loop(acc: unknown, blk: unknown, rkOff: unknown, last: unknown): unknown {
  if ((rkOff === last)) {
    return xaAeadAesenclast(xaAsm(acc, movdquXm(15n, 4n, last)), blk, 15n);
  } else {
    return xaAeadEnc1Loop(xaAeadAesenc(xaAsm(acc, movdquXm(15n, 4n, rkOff)), blk, 15n), blk, (rkOff + 16n), last);
  }
}

/** Encrypt 1 block in `xmm_blk` with `nr` rounds using round keys at `[rsp + 0..]`. */
// local
function xaAeadEnc1(acc: unknown, blk: unknown, nr: unknown): unknown {
  return xaAeadEnc1Loop(xaAsm(acc, movdquXm(15n, 4n, 0n), pxorXx(blk, 15n)), blk, 16n, (nr * 16n));
}

/** Apply the remaining AES rounds to 4 independent blocks in `xmm0..xmm3` (4 aesenc chains in flight, clobbers xmm15). */
// local
function xaAeadEnc4Loop(acc: unknown, rkOff: unknown, last: unknown): unknown {
  if ((rkOff === last)) {
    const a0 = xaAsm(acc, movdquXm(15n, 4n, last));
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
    return xaAeadEnc4Loop(a4, (rkOff + 16n), last);
  }
}

/** Encrypt 4 blocks in `xmm0..xmm3` with `nr` rounds using round keys at `[rsp + 0..]`. */
// local
function xaAeadEnc4(acc: unknown, nr: unknown): unknown {
  return xaAeadEnc4Loop(xaAsm(
    acc,
    movdquXm(15n, 4n, 0n),
    pxorXx(0n, 15n),
    pxorXx(1n, 15n),
    pxorXx(2n, 15n),
    pxorXx(3n, 15n)
  ), 16n, (nr * 16n));
}

/** Emit `rt_aead_aes128_ecb_hw(rdi=ctx) -> 0`: ctx = {key_ptr, in_ptr, out_ptr}. */
// local
function xaRtAeadEcbOnto(acc: unknown): unknown {
  const a0 = xaAsm(acc, label("rt_aead_aes128_ecb_hw"), subRi(4n, 184n), movRr(8n, 7n), movRm(7n, 8n, 0n));
  const a1 = xaAeadAes128ExpandOnto(a0);
  const a2 = xaAsm(a1, movRm(6n, 8n, 8n), movdquXm(3n, 6n, 0n));
  const a3 = xaAeadEnc1(a2, 3n, 10n);
  return xaAsm(a3, movRm(2n, 8n, 16n), movdquMx(2n, 0n, 3n), addRi(4n, 184n), xorRr(0n, 0n), ret());
}

/**
 * Reduce the 256-bit product [xmm13 : xmm12] modulo the reflected GCM polynomial (xmm7) into xmm10
 * with two PCLMULQDQ folds (clobbers xmm12, xmm14).
 */
// local
function xaAeadGhashReduce(acc: unknown): unknown {
  const a8 = xaAsm(acc, movdqaXx(14n, 12n));
  const a9 = xaAeadPclmul(a8, 14n, 7n, 0n);
  const a10 = xaAsm(a9, pshufdXxi(12n, 12n, 78n), pxorXx(12n, 14n), movdqaXx(14n, 12n));
  const a11 = xaAeadPclmul(a10, 14n, 7n, 0n);
  return xaAsm(a11, pshufdXxi(12n, 12n, 78n), pxorXx(12n, 14n), movdqaXx(10n, 13n), pxorXx(10n, 12n));
}

/**
 * Fold the accumulated Karatsuba middle (xmm14, before the lo/hi correction) into [xmm13 : xmm12], then reduce
 * into xmm10 (clobbers xmm12..xmm15). Reduction is linear, so 4 accumulated products need only one fold.
 */
// local
function xaAeadGhashFold(acc: unknown): unknown {
  const a4 = xaAsm(acc, pxorXx(14n, 12n), pxorXx(14n, 13n), movdqaXx(15n, 14n));
  const a5 = xaAeadPslldq(a4, 15n, 8n);
  const a6 = xaAeadPsrldq(a5, 14n, 8n);
  return xaAeadGhashReduce(xaAsm(a6, pxorXx(12n, 15n), pxorXx(13n, 14n)));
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
  return xaAeadGhashFold(a3);
}

/**
 * Emit `H1 = (H_ref << 1) mod P_r` from `xmm8 = H_ref`, and `xmm9 = pshufd(H1, 0x4E) ^ H1`.
 * Clobbers xmm12, xmm13, xmm14 and the `[rsp + 256]` scratch.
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
  const a7 = xaAeadLoadXmm128(a6, 14n, 0n, 256n, [1n, 0n, 0n, 3254779904n]);
  const a8 = xaAeadPand(a7, 12n, 14n);
  return xaAsm(a8, movdqaXx(8n, 13n), pxorXx(8n, 12n), pshufdXxi(9n, 8n, 78n), pxorXx(9n, 8n));
}

/** Store xmm10 as H^k' at `[rsp + hoff]` and its Karatsuba middle at `[rsp + hoff + 64]` (clobbers xmm12). */
// local
function xaAeadStoreHpow(acc: unknown, hoff: unknown): unknown {
  return xaAsm(
    acc,
    movdquMx(4n, hoff, 10n),
    pshufdXxi(12n, 10n, 78n),
    pxorXx(12n, 10n),
    movdquMx(4n, (hoff + 64n), 12n)
  );
}

/** Precompute H^1'..H^4' (H^(k+1)' = GHASH_mul(H^k', H)) and their Karatsuba middles into `[rsp + 320..447]`. */
// local
function xaAeadGcmHpowersOnto(acc: unknown): unknown {
  const a0 = xaAsm(acc, movdquMx(4n, 320n, 8n), movdquMx(4n, 384n, 9n), movdqaXx(10n, 8n));
  const a1 = xaAeadStoreHpow(xaAeadGhashMul(a0), 336n);
  const a2 = xaAeadStoreHpow(xaAeadGhashMul(a1), 352n);
  return xaAeadStoreHpow(xaAeadGhashMul(a2), 368n);
}

/** Emit GHASH feed of a single 16-byte big-endian block in `xmm_blk` into `xmm10` (clobbers xmm_blk, xmm12..15). */
// local
function xaAeadGhashBlock(acc: unknown, blk: unknown): unknown {
  return xaAeadGhashMul(xaAsm(acc, pshufbXx(blk, 6n), pxorXx(10n, blk)));
}

/**
 * Accumulate the Karatsuba partial products of byte-swapped `xmm_blk` times H^k' (`[rsp + hoff]`, middle at
 * `[rsp + moff]`) into lo/hi/mid xmm12/xmm13/xmm14; `first` initializes them (clobbers xmm_blk, xmm4, xmm5, xmm15).
 */
// local
function xaAeadGhashAcc(acc: unknown, blk: unknown, hoff: unknown, moff: unknown, first: unknown): unknown {
  const a0 = xaAsm(acc, movdquXm(15n, 4n, hoff), movdqaXx(4n, blk), movdqaXx(5n, blk));
  const a1 = xaAeadPclmul(xaAeadPclmul(a0, 4n, 15n, 0n), 5n, 15n, 17n);
  const a2 = xaAsm(a1, pshufdXxi(15n, blk, 78n), pxorXx(15n, blk), movdquXm(blk, 4n, moff));
  const a3 = xaAeadPclmul(a2, 15n, blk, 0n);
  if (al_truthy(first)) {
    return xaAsm(a3, movdqaXx(12n, 4n), movdqaXx(13n, 5n), movdqaXx(14n, 15n));
  } else {
    return xaAsm(a3, pxorXx(12n, 4n), pxorXx(13n, 5n), pxorXx(14n, 15n));
  }
}

/**
 * Emit aggregated 4-block GHASH of big-endian blocks in `xmm0..xmm3`:
 * X = (X ^ C0) * H^4 ^ C1 * H^3 ^ C2 * H^2 ^ C3 * H with a single reduction (clobbers xmm0..xmm5, xmm12..xmm15).
 */
// local
function xaAeadGhash4(acc: unknown): unknown {
  const a0 = xaAsm(acc, pshufbXx(0n, 6n), pshufbXx(1n, 6n), pshufbXx(2n, 6n), pshufbXx(3n, 6n), pxorXx(0n, 10n));
  const a1 = xaAeadGhashAcc(a0, 0n, 368n, 432n, true);
  const a2 = xaAeadGhashAcc(a1, 1n, 352n, 416n, null);
  const a3 = xaAeadGhashAcc(a2, 2n, 336n, 400n, null);
  const a4 = xaAeadGhashAcc(a3, 3n, 320n, 384n, null);
  return xaAeadGhashFold(a4);
}

/** Emit a zero-padded partial-block copy (rsi=src, rcx=rem in 1..15) into `[rsp+256..271]`, load to `xmm0`, and GHASH. */
// local
function xaAeadGhashPartial(acc: unknown, lblPfx: unknown): unknown {
  return xaAeadGhashBlock(xaAsm(
    acc,
    pxorXx(0n, 0n),
    movdquMx(4n, 256n, 0n),
    xorRr(2n, 2n),
    label((lblPfx + "_cp")),
    movzxRm8(0n, 6n, 0n),
    movRr(10n, 4n),
    addRi(10n, 256n),
    addRr(10n, 2n),
    movMr8(10n, 0n, 0n),
    addRi(6n, 1n),
    addRi(2n, 1n),
    cmpRr(2n, 1n),
    jcc("b", (lblPfx + "_cp")),
    movdquXm(0n, 4n, 256n)
  ), 0n);
}

/**
 * Emit the 4-block (64 B per iteration) AES-CTR + aggregated GHASH bulk loop with `nr` rounds and label prefix `p`.
 * On entry: rsi=in_ptr, rdx=out_ptr, rcx=rem_len, r9=is_decrypt.
 */
// local
function xaAeadGcmBulk4Onto(acc: unknown, nr: unknown, p: unknown): unknown {
  const a0 = xaAsm(
    acc,
    label((p + "_bulk4")),
    cmpRi(1n, 64n),
    jcc("b", (p + "_bulk1")),
    movdquXm(12n, 4n, 304n),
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
  const a1 = xaAeadEnc4(a0, nr);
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
    jcc("ne", (p + "_bulk4_next"))
  );
  const a3 = xaAeadGhash4(a2);
  return xaAsm(
    a3,
    label((p + "_bulk4_next")),
    addRi(6n, 64n),
    addRi(2n, 64n),
    subRi(1n, 64n),
    jmp((p + "_bulk4"))
  );
}

/** Emit the 1-block + partial-tail AES-CTR + GHASH epilogue with `nr` rounds and label prefix `p`. */
// local
function xaAeadGcmTailOnto(acc: unknown, nr: unknown, p: unknown): unknown {
  const a0 = xaAsm(
    acc,
    label((p + "_bulk1")),
    cmpRi(1n, 16n),
    jcc("b", (p + "_rem")),
    movdquXm(12n, 4n, 304n),
    padddXx(11n, 12n),
    movdqaXx(0n, 11n),
    pshufbXx(0n, 6n)
  );
  const a1 = xaAeadEnc1(a0, 0n, nr);
  const a2 = xaAsm(
    a1,
    movdquXm(4n, 6n, 0n),
    pxorXx(0n, 4n),
    movdquMx(2n, 0n, 0n),
    cmpRi(9n, 0n),
    jcc("ne", (p + "_bulk1_next"))
  );
  const a3 = xaAeadGhashBlock(a2, 0n);
  const a4 = xaAsm(
    a3,
    label((p + "_bulk1_next")),
    addRi(6n, 16n),
    addRi(2n, 16n),
    subRi(1n, 16n),
    jmp((p + "_bulk1")),
    label((p + "_rem")),
    cmpRi(1n, 0n),
    jcc("e", (p + "_payload_done")),
    movdquXm(12n, 4n, 304n),
    padddXx(11n, 12n),
    movdqaXx(0n, 11n),
    pshufbXx(0n, 6n)
  );
  const a5 = xaAeadEnc1(a4, 0n, nr);
  const a6 = xaAsm(
    a5,
    movdquMx(4n, 256n, 0n),
    pxorXx(1n, 1n),
    movdquMx(4n, 288n, 1n),
    xorRr(10n, 10n),
    label((p + "_rem_lp")),
    movzxRm8(0n, 6n, 0n),
    movRr(11n, 4n),
    addRi(11n, 256n),
    addRr(11n, 10n),
    movzxRm8(8n, 11n, 0n),
    xorRr(8n, 0n),
    movMr8(2n, 0n, 8n),
    cmpRi(9n, 0n),
    jcc("ne", (p + "_rem_next")),
    movRr(11n, 4n),
    addRi(11n, 288n),
    addRr(11n, 10n),
    movMr8(11n, 0n, 8n),
    label((p + "_rem_next")),
    addRi(6n, 1n),
    addRi(2n, 1n),
    addRi(10n, 1n),
    cmpRr(10n, 1n),
    jcc("b", (p + "_rem_lp")),
    cmpRi(9n, 0n),
    jcc("ne", (p + "_success")),
    movdquXm(0n, 4n, 288n)
  );
  return xaAeadGhashBlock(a6, 0n);
}

/**
 * Hash the ciphertext (4-block aggregated, then 1-block and partial) before entering the AES-CTR loop on open.
 * Seal jumps straight to CTR.
 */
// local
function xaAeadGcmAuthOnto(acc: unknown, p: unknown): unknown {
  const a0 = xaAsm(
    acc,
    movRm(9n, 8n, 64n),
    cmpRi(9n, 0n),
    jcc("e", (p + "_ctr_setup")),
    movRm(6n, 8n, 32n),
    movRm(1n, 8n, 40n),
    label((p + "_auth4")),
    cmpRi(1n, 64n),
    jcc("b", (p + "_auth_lp")),
    movdquXm(0n, 6n, 0n),
    movdquXm(1n, 6n, 16n),
    movdquXm(2n, 6n, 32n),
    movdquXm(3n, 6n, 48n)
  );
  const a1 = xaAeadGhash4(a0);
  const a2 = xaAsm(
    a1,
    addRi(6n, 64n),
    subRi(1n, 64n),
    jmp((p + "_auth4")),
    label((p + "_auth_lp")),
    cmpRi(1n, 16n),
    jcc("b", (p + "_auth_rem")),
    movdquXm(0n, 6n, 0n)
  );
  const a3 = xaAeadGhashBlock(a2, 0n);
  const a4 = xaAsm(
    a3,
    addRi(6n, 16n),
    subRi(1n, 16n),
    jmp((p + "_auth_lp")),
    label((p + "_auth_rem")),
    cmpRi(1n, 0n),
    jcc("e", (p + "_lenblk"))
  );
  return xaAsm(xaAeadGhashPartial(a4, (p + "_auth")), jmp((p + "_lenblk")));
}

/**
 * Emit GCM setup for `nr` rounds: key schedule, constants, H^1..H^4, J0 and E(K, J0), zero X, then GHASH the AAD.
 * Leaves r8 = ctx.
 */
// local
function xaAeadGcmSetupOnto(acc: unknown, nr: unknown, p: unknown): unknown {
  const a1 = xaAeadExpandOnto(acc, nr);
  const a1b = xaAeadStoreU32s(a1, 0n, 304n, [1n, 0n, 0n, 0n]);
  const a1c = xaAeadLoadXmm128(a1b, 6n, 0n, 256n, [202182159n, 134810123n, 67438087n, 66051n]);
  const a1d = xaAeadLoadXmm128(a1c, 7n, 0n, 256n, [0n, 3254779904n, 0n, 0n]);
  const a3 = xaAeadEnc1(xaAsm(a1d, pxorXx(8n, 8n)), 8n, nr);
  const a4 = xaAeadGcmHpowersOnto(xaAeadGhashInitH(xaAsm(a3, pshufbXx(8n, 6n))));
  const a5 = xaAsm(
    a4,
    movRm(8n, 4n, 272n),
    movRm(6n, 8n, 8n),
    movRm(0n, 6n, 0n),
    movMr(4n, 256n, 0n),
    movRm32(0n, 6n, 8n),
    movMr32(4n, 264n, 0n),
    movRi(0n, 16777216n),
    movMr32(4n, 268n, 0n),
    movdquXm(11n, 4n, 256n),
    movdqaXx(0n, 11n)
  );
  const a6 = xaAeadEnc1(a5, 0n, nr);
  const a7 = xaAsm(
    a6,
    movdquMx(4n, 240n, 0n),
    pshufbXx(11n, 6n),
    pxorXx(10n, 10n),
    movRm(6n, 8n, 16n),
    movRm(1n, 8n, 24n),
    label((p + "_aad_lp")),
    cmpRi(1n, 16n),
    jcc("b", (p + "_aad_rem")),
    movdquXm(0n, 6n, 0n)
  );
  const a8 = xaAeadGhashBlock(a7, 0n);
  const a9 = xaAsm(
    a8,
    addRi(6n, 16n),
    subRi(1n, 16n),
    jmp((p + "_aad_lp")),
    label((p + "_aad_rem")),
    cmpRi(1n, 0n),
    jcc("e", (p + "_aad_done"))
  );
  return xaAsm(xaAeadGhashPartial(a9, (p + "_aad")), label((p + "_aad_done")), movRm(8n, 4n, 272n));
}

/**
 * Emit AES-NI/PCLMULQDQ GCM `name` with `nr` rounds and local label prefix `p`. Seal writes the tag; open
 * verifies it before CTR. Return 1 on success, 0 on tag mismatch.
 */
// local
function xaRtAeadGcmOnto(acc: unknown, nr: unknown, name: unknown, p: unknown): unknown {
  const a0 = xaAsm(acc, label(name), subRi(4n, 448n), movMr(4n, 272n, 7n), movRm(7n, 7n, 0n));
  const auth = xaAeadGcmAuthOnto(xaAeadGcmSetupOnto(a0, nr, p), p);
  const a11 = xaAsm(
    auth,
    label((p + "_ctr_setup")),
    movRm(8n, 4n, 272n),
    movRm(6n, 8n, 32n),
    movRm(1n, 8n, 40n),
    movRm(2n, 8n, 48n),
    movRm(9n, 8n, 64n)
  );
  const a13 = xaAeadGcmTailOnto(xaAeadGcmBulk4Onto(a11, nr, p), nr, p);
  const a14 = xaAsm(
    a13,
    label((p + "_payload_done")),
    cmpRi(9n, 0n),
    jcc("ne", (p + "_success")),
    label((p + "_lenblk")),
    movRm(8n, 4n, 272n),
    movRm(0n, 8n, 40n),
    shlRi(0n, 3n),
    movMr(4n, 256n, 0n),
    movRm(0n, 8n, 24n),
    shlRi(0n, 3n),
    movMr(4n, 264n, 0n),
    movdquXm(0n, 4n, 256n),
    pxorXx(10n, 0n)
  );
  const a15 = xaAeadGhashMul(a14);
  return xaAsm(
    a15,
    pshufbXx(10n, 6n),
    movdquXm(0n, 4n, 240n),
    pxorXx(10n, 0n),
    movRm(2n, 8n, 56n),
    cmpRi(9n, 0n),
    jcc("e", (p + "_store_tag")),
    movdquXm(0n, 2n, 0n),
    pxorXx(10n, 0n),
    movdquMx(4n, 256n, 10n),
    movRm(0n, 4n, 256n),
    movRm(2n, 4n, 264n),
    orRr(0n, 2n),
    jcc("e", (p + "_ctr_setup")),
    xorRr(0n, 0n),
    addRi(4n, 448n),
    ret(),
    label((p + "_store_tag")),
    movdquMx(2n, 0n, 10n),
    label((p + "_success")),
    movRi(0n, 1n),
    addRi(4n, 448n),
    ret()
  );
}

/** Emit the AES-128-GCM leaf `rt_aead_aes128_gcm_hw` (10 rounds). */
// local
function xaRtAeadGcm128Onto(acc: unknown): unknown {
  return xaRtAeadGcmOnto(acc, 10n, "rt_aead_aes128_gcm_hw", ".Lgcm");
}

/** Emit the AES-256-GCM leaf `rt_aead_aes256_gcm_hw` (14 rounds). */
// local
function xaRtAeadGcm256Onto(acc: unknown): unknown {
  return xaRtAeadGcmOnto(acc, 14n, "rt_aead_aes256_gcm_hw", ".Lg256");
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
    subRi(4n, 88n),
    movRi(0n, 1634760805n),
    movMr32(4n, 16n, 0n),
    movRi(0n, 857760878n),
    movMr32(4n, 20n, 0n),
    movRi(0n, 2036477234n),
    movMr32(4n, 24n, 0n),
    movRi(0n, 1797285236n),
    movMr32(4n, 28n, 0n),
    movdquXm(8n, 4n, 16n),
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
  const a4a = xaAeadLoadYmm256(a4, 15n, 0n, 16n, [0n, 0n, 0n, 0n, 1n, 0n, 0n, 0n]);
  const a4b = xaAeadLoadYmm256(xaAsm(a4a, vpadddYyy(11n, 11n, 15n)), 15n, 0n, 16n, [2n, 0n, 0n, 0n, 2n, 0n, 0n, 0n]);
  const a4c = xaAeadLoadYmm256(xaAsm(a4b, vpadddYyy(12n, 11n, 15n)), 13n, 0n, 16n, [16777986n, 84150022n, 151522058n, 218894094n, 16777986n, 84150022n, 151522058n, 218894094n]);
  const a4d = xaAeadLoadYmm256(a4c, 14n, 0n, 16n, [33619971n, 100992007n, 168364043n, 235736079n, 33619971n, 100992007n, 168364043n, 235736079n]);
  const a4e = xaAeadStoreU32s(a4d, 0n, 48n, [4n, 0n, 0n, 0n, 4n, 0n, 0n, 0n]);
  const a5 = xaAsm(
    a4e,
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
    vmovdquYm(15n, 4n, 48n),
    vpadddYyy(11n, 11n, 15n),
    vpadddYyy(12n, 12n, 15n),
    addRi(6n, 256n),
    addRi(2n, 256n),
    addRi(9n, 256n),
    subRi(1n, 256n),
    jmp(".Lcc_lp"),
    label(".Lcc_done"),
    vzeroupper(),
    addRi(4n, 88n),
    movRr(0n, 9n),
    ret(),
    label(".Lcc_zero"),
    xorRr(0n, 0n),
    ret()
  );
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
          al_bool((!(xaSbHasP("rt_b_bytes_aes256_gcm_seal", rtNames) === null))) ||
          (
            al_bool((!(xaSbHasP("rt_b_bytes_aes256_gcm_open", rtNames) === null))) ||
            (
              al_bool((!(xaSbHasP("rt_b_bytes_chacha20_poly1305_seal", rtNames) === null))) ||
              al_bool((!(xaSbHasP("rt_b_bytes_chacha20_poly1305_open", rtNames) === null)))
            )
          )
        )
      )
    )
  );
}

/** Emit all x86-64 hardware AEAD leaves as an xa-asm IR list (constants materialized via instructions). */
export function xaRtAeadX64Ir(): unknown {
  return reverse(
    (() => {
      const __th_1 = null;
      const __th_2 = xaRtAeadProbeOnto(__th_1);
      const __th_3 = xaRtAeadEcbOnto(__th_2);
      const __th_4 = xaRtAeadGcm128Onto(__th_3);
      const __th_5 = xaRtAeadGcm256Onto(__th_4);
      return xaRtAeadChacha20Onto(__th_5);
    })()
  );
}

