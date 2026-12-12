// [Alien pure view (ts) | 47 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
function al_equal(a: any, b: any): any { // equal: structural (NaN != NaN even in shared containers); returns true or null
  if (a === null || typeof a !== "object") return a === b ? true : null;
  if (b === null || typeof b !== "object") return null;
  if (Array.isArray(a) !== Array.isArray(b)) return null;
  if (a instanceof Map && b instanceof Map) return (a.size === b.size && [...a].every(([k, v]) => b.has(k) && al_equal(k, k) === true && al_equal(v, b.get(k)) === true)) ? true : null;
  if (a.constructor !== b.constructor) return null;
  const ka = Object.keys(a), kb = Object.keys(b);
  return (ka.length === kb.length && ka.every((k) => Object.prototype.hasOwnProperty.call(b, k) && al_equal(a[k], b[k]) === true)) ? true : null;
}
function al_mod(a: any, b: any): any { // integer floored modulo: result has the sign of b
  if (typeof a !== "bigint" || typeof b !== "bigint") throw new TypeError("mod expects integer operands");
  if (b === 0n) throw new Error("division by zero");
  const m = a % b;
  return (m !== 0n && (m < 0n) !== (b < 0n)) ? m + b : m;
}

/** Pack a list of byte integers into a raw byte string. */
// local
function xaR4xBytes(bs: unknown, acc: unknown): unknown {
  if ((bs === null)) {
    return bytesConcat(reverse(acc));
  } else {
    return xaR4xBytes(tail(bs), cons(bytesByte(head(bs)), acc));
  }
}

/** Emit raw x86-64 machine-code bytes onto an `xa-asm` accumulator. */
// local
function xaR4xRaw(acc: unknown, bs: unknown): unknown {
  return xaAsm(acc, ascii(xaR4xBytes(bs, null)));
}

/** Store a list of 32-bit words to `[rsp + off]` using scratch GPR `tmp`. */
// local
function xaR4xSt32s(acc: unknown, tmp: unknown, off: unknown, ws: unknown): unknown {
  if ((ws === null)) {
    return acc;
  } else {
    return xaR4xSt32s(xaAsm(acc, movRi(tmp, head(ws)), movMr32(4n, off, tmp)), tmp, (off + 4n), tail(ws));
  }
}

/** Materialize a 128-bit constant on `[rsp + off]` and load into `xmm` (legacy SSE movdqu). */
// local
function xaR4xLd128(acc: unknown, xmm: unknown, tmp: unknown, off: unknown, ws: unknown): unknown {
  return xaAsm(xaR4xSt32s(acc, tmp, off, ws), movdquXm(xmm, 4n, off));
}

/** Compute optional REX prefix (0 if unneeded) for (reg, rm). */
// local
function xaR4xRex(reg: unknown, rm: unknown): unknown {
  const r = ((reg >= 8n) ? 4n : 0n);
  const b = ((rm >= 8n) ? 1n : 0n);
  if (((r === 0n) && (b === 0n))) {
    return 0n;
  } else {
    return (64n + r + b);
  }
}

/** Compute reg-reg ModRM byte. */
// local
function xaR4xMrm(reg: unknown, rm: unknown): unknown {
  return (192n + (al_mod(reg, 8n) * 8n) + al_mod(rm, 8n));
}

/** Emit legacy `66 [REX] 0F opc dst, src`. */
// local
function xaR4xSse2(acc: unknown, opc: unknown, dst: unknown, src: unknown): unknown {
  const rex = xaR4xRex(dst, src);
  const m = xaR4xMrm(dst, src);
  return xaR4xRaw(acc, ((rex === 0n) ? [102n, 15n, opc, m] : [102n, rex, 15n, opc, m]));
}

/** Emit legacy `66 [REX] 0F 38 opc dst, src` (e.g. pshufb = 0). */
// local
function xaR4xSse38(acc: unknown, opc: unknown, dst: unknown, src: unknown): unknown {
  const rex = xaR4xRex(dst, src);
  const m = xaR4xMrm(dst, src);
  return xaR4xRaw(acc, ((rex === 0n) ? [102n, 15n, 56n, opc, m] : [102n, rex, 15n, 56n, opc, m]));
}

/** Emit legacy `66 [REX.B] 0F opc /ext dst, imm8`. */
// local
function xaR4xSseImm(acc: unknown, opc: unknown, ext: unknown, dst: unknown, imm: unknown): unknown {
  const rex = xaR4xRex(0n, dst);
  const m = xaR4xMrm(ext, dst);
  return xaR4xRaw(acc, ((rex === 0n) ? [102n, 15n, opc, m, imm] : [102n, rex, 15n, opc, m, imm]));
}

/** Emit 3-byte VEX reg-reg instruction (`pp=66` by default; `imm < 0` omits imm8). */
// local
function xaR4xVex(acc: unknown, mmmmm: unknown, w: unknown, l: unknown, vvvv: unknown, opc: unknown, reg: unknown, rm: unknown, imm: unknown): unknown {
  const rInv = ((reg >= 8n) ? 0n : 128n);
  const bInv = ((rm >= 8n) ? 0n : 32n);
  const b1 = (rInv + 64n + bInv + mmmmm);
  const b2 = ((w * 128n) + ((15n - vvvv) * 8n) + (l * 4n) + 1n);
  const m = xaR4xMrm(reg, rm);
  return xaR4xRaw(acc, ((imm < 0n) ? [196n, b1, b2, opc, m] : [196n, b1, b2, opc, m, imm]));
}

/** Emit 3-byte VEX `vmovdqu` load/store for XMM (`L=0, pp=F3(2)`) at `[base + disp8]` (base != rsp/r12). */
// local
function xaR4xVxmmMem(acc: unknown, storeP: unknown, xmm: unknown, base: unknown, disp: unknown): unknown {
  const rInv = ((xmm >= 8n) ? 0n : 128n);
  const bInv = ((base >= 8n) ? 0n : 32n);
  const b1 = (rInv + 64n + bInv + 1n);
  const b2 = (120n + 2n);
  const opc = (al_truthy(storeP) ? 127n : 111n);
  const d = al_mod((disp + 256n), 256n);
  if ((al_mod(base, 8n) === 4n)) {
    return xaR4xRaw(acc, [196n, b1, b2, opc, (64n + (al_mod(xmm, 8n) * 8n) + 4n), 36n, d]);
  } else {
    return xaR4xRaw(acc, [196n, b1, b2, opc, (64n + (al_mod(xmm, 8n) * 8n) + al_mod(base, 8n)), d]);
  }
}

/** Emit VEX `vmovd xmm, [base]` (0F 6E, pp=66, L=0, W=0, base != rsp/rbp/r12/r13). */
// local
function xaR4xVmovdXm(acc: unknown, xmm: unknown, base: unknown): unknown {
  const rInv = ((xmm >= 8n) ? 0n : 128n);
  const bInv = ((base >= 8n) ? 0n : 32n);
  const b1 = (rInv + 64n + bInv + 1n);
  return xaR4xRaw(acc, [196n, b1, 121n, 110n, ((al_mod(xmm, 8n) * 8n) + al_mod(base, 8n))]);
}

/** Emit VEX `vmovq xmm, [base]` (F3 0F 7E, L=0, W=0, base != rsp/rbp/r12/r13). */
// local
function xaR4xVmovqXm(acc: unknown, xmm: unknown, base: unknown): unknown {
  const rInv = ((xmm >= 8n) ? 0n : 128n);
  const bInv = ((base >= 8n) ? 0n : 32n);
  const b1 = (rInv + 64n + bInv + 1n);
  return xaR4xRaw(acc, [196n, b1, 122n, 126n, ((al_mod(xmm, 8n) * 8n) + al_mod(base, 8n))]);
}

/** Emit VEX `vmovq xmm, r64` (`66 W=1 0F 6E`). */
// local
function xaR4xVmovqXr(acc: unknown, xmm: unknown, r64: unknown): unknown {
  return xaR4xVex(acc, 1n, 1n, 0n, 0n, 110n, xmm, r64, -1n);
}

/** Emit VEX `vmovq [base], xmm` (`66 0F D6`, L=0, base != rsp/rbp/r12/r13). */
// local
function xaR4xVmovqMx(acc: unknown, base: unknown, xmm: unknown): unknown {
  const rInv = ((xmm >= 8n) ? 0n : 128n);
  const bInv = ((base >= 8n) ? 0n : 32n);
  const b1 = (rInv + 64n + bInv + 1n);
  return xaR4xRaw(acc, [196n, b1, 121n, 214n, ((al_mod(xmm, 8n) * 8n) + al_mod(base, 8n))]);
}

/** Emit legacy `movq xmm, [base]` (`F3 [REX] 0F 7E`, base != rsp/rbp/r12/r13). */
// local
function xaR4xMovqXm(acc: unknown, xmm: unknown, base: unknown): unknown {
  const rex = xaR4xRex(xmm, base);
  const m = ((al_mod(xmm, 8n) * 8n) + al_mod(base, 8n));
  return xaR4xRaw(acc, ((rex === 0n) ? [243n, 15n, 126n, m] : [243n, rex, 15n, 126n, m]));
}

/** Emit legacy `movq [base], xmm` (`66 [REX] 0F D6`, base != rsp/rbp/r12/r13). */
// local
function xaR4xMovqMx(acc: unknown, base: unknown, xmm: unknown): unknown {
  const rex = xaR4xRex(xmm, base);
  const m = ((al_mod(xmm, 8n) * 8n) + al_mod(base, 8n));
  return xaR4xRaw(acc, ((rex === 0n) ? [102n, 15n, 214n, m] : [102n, rex, 15n, 214n, m]));
}

/** Emit one AVX2 byte-op loop (32B/iter) for `op` at label `lbl`: r6=dst, r2=a, r1=b, r8=cnt32 > 0. */
// local
function xaR4xByteOpAvxArm(acc: unknown, lbl: unknown, op: unknown): unknown {
  const a0 = xaAsm(acc, label(lbl), vmovdquYm(0n, 2n, 0n), vmovdquYm(1n, 1n, 0n));
  const a1 = ((op === 0n) ? xaR4xVex(a0, 1n, 0n, 1n, 0n, 252n, 0n, 1n, -1n) : ((op === 1n) ? xaR4xVex(a0, 1n, 0n, 1n, 0n, 248n, 0n, 1n, -1n) : ((op === 2n) ? (() => {
    const b0 = xaR4xVex(a0, 1n, 0n, 1n, 0n, 224n, 2n, 1n, -1n);
    const b1 = xaR4xVex(b0, 1n, 0n, 1n, 0n, 239n, 0n, 1n, -1n);
    const b2 = xaR4xVex(b1, 1n, 0n, 1n, 0n, 219n, 0n, 3n, -1n);
    return xaR4xVex(b2, 1n, 0n, 1n, 2n, 248n, 0n, 0n, -1n);
  })() : ((op === 3n) ? (() => {
    const b0 = xaR4xVex(a0, 1n, 0n, 1n, 0n, 216n, 2n, 1n, -1n);
    const b1 = xaR4xVex(b0, 1n, 0n, 1n, 1n, 216n, 1n, 0n, -1n);
    return xaR4xVex(b1, 1n, 0n, 1n, 2n, 235n, 0n, 1n, -1n);
  })() : ((op === 4n) ? xaR4xVex(a0, 1n, 0n, 1n, 0n, 218n, 0n, 1n, -1n) : xaR4xVex(a0, 1n, 0n, 1n, 0n, 222n, 0n, 1n, -1n))))));
  return xaAsm(
    a1,
    vmovdquMy(6n, 0n, 0n),
    addRi(6n, 32n),
    addRi(2n, 32n),
    addRi(1n, 32n),
    subRi(8n, 32n),
    jcc("ne", lbl),
    vzeroupper(),
    jmp(29n)
  );
}

/** Emit one SSE2 byte-op loop (16B/iter) for `op` at label `lbl`: r6=dst, r2=a, r1=b, r8=cnt16 > 0. */
// local
function xaR4xByteOpSseArm(acc: unknown, lbl: unknown, op: unknown): unknown {
  const a0 = xaAsm(acc, label(lbl), movdquXm(0n, 2n, 0n), movdquXm(1n, 1n, 0n));
  const a1 = ((op === 0n) ? xaR4xSse2(a0, 252n, 0n, 1n) : ((op === 1n) ? xaR4xSse2(a0, 248n, 0n, 1n) : ((op === 2n) ? (() => {
    const b0 = xaAsm(a0, movdqaXx(2n, 0n));
    const b1 = xaR4xSse2(b0, 224n, 2n, 1n);
    const b2 = xaR4xSse2(xaR4xSse2(b1, 239n, 0n, 1n), 219n, 0n, 3n);
    return xaAsm(xaR4xSse2(b2, 248n, 2n, 0n), movdqaXx(0n, 2n));
  })() : ((op === 3n) ? (() => {
    const b0 = xaAsm(a0, movdqaXx(2n, 0n));
    const b1 = xaR4xSse2(b0, 216n, 2n, 1n);
    const b2 = xaR4xSse2(b1, 216n, 1n, 0n);
    return xaAsm(xaR4xSse2(b2, 235n, 2n, 1n), movdqaXx(0n, 2n));
  })() : ((op === 4n) ? xaR4xSse2(a0, 218n, 0n, 1n) : xaR4xSse2(a0, 222n, 0n, 1n))))));
  return xaAsm(
    a1,
    movdquMx(6n, 0n, 0n),
    addRi(6n, 16n),
    addRi(2n, 16n),
    addRi(1n, 16n),
    subRi(8n, 16n),
    jcc("ne", lbl),
    jmp(29n)
  );
}

/** Emit `rt_r4_byte_op_hw(rdi=op, rsi=dst, rdx=a, rcx=b, r8=cnt, r9=mode) -> rax=0`. */
// local
function xaR4xByteOpIr(): unknown {
  const a0 = xaAsm(
    null,
    label("rt_r4_byte_op_hw"),
    subRi(4n, 24n),
    cmpRi(9n, 2n),
    jcc("ne", 10n),
    movRi(0n, 16843009n)
  );
  const a1 = xaR4xVex(xaR4xVmovqXr(a0, 3n, 0n), 2n, 0n, 1n, 0n, 88n, 3n, 3n, -1n);
  const a2 = xaAsm(
    a1,
    cmpRi(7n, 0n),
    jcc("e", 1n),
    cmpRi(7n, 1n),
    jcc("e", 2n),
    cmpRi(7n, 2n),
    jcc("e", 3n),
    cmpRi(7n, 3n),
    jcc("e", 4n),
    cmpRi(7n, 4n),
    jcc("e", 5n),
    jmp(6n)
  );
  const a3 = xaR4xByteOpAvxArm(xaR4xByteOpAvxArm(xaR4xByteOpAvxArm(xaR4xByteOpAvxArm(xaR4xByteOpAvxArm(xaR4xByteOpAvxArm(a2, 1n, 0n), 2n, 1n), 3n, 2n), 4n, 3n), 5n, 4n), 6n, 5n);
  const a4 = xaR4xLd128(xaAsm(a3, label(10n)), 3n, 0n, 0n, [16843009n, 16843009n, 16843009n, 16843009n]);
  const a5 = xaAsm(
    a4,
    cmpRi(7n, 0n),
    jcc("e", 11n),
    cmpRi(7n, 1n),
    jcc("e", 12n),
    cmpRi(7n, 2n),
    jcc("e", 13n),
    cmpRi(7n, 3n),
    jcc("e", 14n),
    cmpRi(7n, 4n),
    jcc("e", 15n),
    jmp(16n)
  );
  const a6 = xaR4xByteOpSseArm(xaR4xByteOpSseArm(xaR4xByteOpSseArm(xaR4xByteOpSseArm(xaR4xByteOpSseArm(xaR4xByteOpSseArm(a5, 11n, 0n), 12n, 1n), 13n, 2n), 14n, 3n), 15n, 4n), 16n, 5n);
  return reverse(xaAsm(a6, label(29n), xorRr(0n, 0n), addRi(4n, 24n), ret()));
}

/**
 * Emit `rt_r4_swizzle4_hw(rdi=dst, rsi=src, rdx=perm, rcx=cnt_px, r8=mode) -> rax=0`.
 * Builds 16B shuffle + OR-0xff masks on `[rsp..rsp+31]`, then runs AVX2 8px/iter or SSSE3 4px/iter.
 */
// local
function xaR4xSwizzle4Ir(): unknown {
  const a0 = xaAsm(
    null,
    label("rt_r4_swizzle4_hw"),
    subRi(4n, 56n),
    xorRr(9n, 9n),
    label(1n),
    movRr(10n, 9n),
    andRi(10n, 3n),
    movRr(11n, 10n),
    addRr(11n, 11n),
    addRr(11n, 10n),
    movRr(0n, 2n),
    movRr(1n, 1n),
    movMr(4n, 32n, 1n),
    movRr(1n, 11n),
    shrRcl(0n),
    andRi(0n, 7n),
    movRm(1n, 4n, 32n),
    movRr(10n, 9n),
    andRi(10n, -4n),
    cmpRi(0n, 4n),
    jcc("ge", 2n),
    addRr(0n, 10n),
    movMr8(4n, 0n, 0n),
    xorRr(0n, 0n),
    movMr8(4n, 16n, 0n),
    jmp(3n),
    label(2n),
    movRi(10n, 128n),
    movMr8(4n, 0n, 10n),
    cmpRi(0n, 5n),
    movRi(10n, 0n),
    movRi(11n, 255n),
    cmovcc("e", 10n, 11n),
    movMr8(4n, 16n, 10n),
    label(3n),
    addRi(4n, 1n),
    addRi(9n, 1n),
    cmpRi(9n, 16n),
    jcc("b", 1n),
    subRi(4n, 16n),
    cmpRi(8n, 2n),
    jcc("ne", 5n)
  );
  const a1 = xaR4xVxmmMem(xaR4xVxmmMem(a0, null, 1n, 4n, 0n), null, 2n, 4n, 16n);
  const a2 = xaR4xVex(xaR4xVex(a1, 3n, 0n, 1n, 1n, 56n, 1n, 1n, 1n), 3n, 0n, 1n, 2n, 56n, 2n, 2n, 1n);
  const a3 = xaAsm(a2, label(4n), vmovdquYm(0n, 6n, 0n));
  const a4 = xaR4xVex(xaR4xVex(a3, 2n, 0n, 1n, 0n, 0n, 0n, 1n, -1n), 1n, 0n, 1n, 0n, 235n, 0n, 2n, -1n);
  const a5 = xaAsm(
    a4,
    vmovdquMy(7n, 0n, 0n),
    addRi(7n, 32n),
    addRi(6n, 32n),
    subRi(1n, 8n),
    jcc("ne", 4n),
    vzeroupper(),
    jmp(9n),
    label(5n),
    movdquXm(1n, 4n, 0n),
    movdquXm(2n, 4n, 16n),
    label(6n),
    movdquXm(0n, 6n, 0n)
  );
  const a6 = xaR4xSse2(xaR4xSse38(a5, 0n, 0n, 1n), 235n, 0n, 2n);
  return reverse(
    xaAsm(
      a6,
      movdquMx(7n, 0n, 0n),
      addRi(7n, 16n),
      addRi(6n, 16n),
      subRi(1n, 4n),
      jcc("ne", 6n),
      label(9n),
      xorRr(0n, 0n),
      addRi(4n, 56n),
      ret()
    )
  );
}

/**
 * Emit `rt_r4_deinterleave_hw(rdi=dst, rsi=dstr, rdx=src, rcx=ch, r8=cnt16, r9=mode) -> rax=0`.
 * SSSE3 16 pixels/iter for ch in {2, 3, 4} (dst planes at rdi + c*rsi).
 */
// local
function xaR4xDeinterleaveIr(): unknown {
  const a0 = xaAsm(
    null,
    label("rt_r4_deinterleave_hw"),
    subRi(4n, 104n),
    movRr(10n, 7n),
    addRr(10n, 6n),
    movRr(11n, 10n),
    addRr(11n, 6n),
    movRr(9n, 11n),
    addRr(9n, 6n),
    cmpRi(1n, 2n),
    jcc("e", 1n),
    cmpRi(1n, 4n),
    jcc("e", 4n),
    jmp(7n)
  );
  const a1 = xaR4xLd128(xaAsm(a0, label(1n)), 5n, 0n, 0n, [100925952n, 235670024n, 117768961n, 252513033n]);
  const a2 = xaAsm(a1, label(2n), movdquXm(0n, 2n, 0n), movdquXm(1n, 2n, 16n));
  const a3 = xaR4xSse38(xaR4xSse38(a2, 0n, 0n, 5n), 0n, 1n, 5n);
  const a4 = xaR4xSse2(xaR4xSse2(xaAsm(a3, movdqaXx(2n, 0n)), 108n, 0n, 1n), 109n, 2n, 1n);
  const a5 = xaAsm(
    a4,
    movdquMx(7n, 0n, 0n),
    movdquMx(10n, 0n, 2n),
    addRi(7n, 16n),
    addRi(10n, 16n),
    addRi(2n, 32n),
    subRi(8n, 16n),
    jcc("ne", 2n),
    jmp(9n)
  );
  const a6 = xaR4xLd128(xaAsm(a5, label(4n)), 5n, 0n, 0n, [201851904n, 218694913n, 235537922n, 252380931n]);
  const a7 = xaAsm(
    a6,
    label(5n),
    movdquXm(0n, 2n, 0n),
    movdquXm(1n, 2n, 16n),
    movdquXm(2n, 2n, 32n),
    movdquXm(3n, 2n, 48n)
  );
  const a8 = xaR4xSse38(xaR4xSse38(xaR4xSse38(xaR4xSse38(a7, 0n, 0n, 5n), 0n, 1n, 5n), 0n, 2n, 5n), 0n, 3n, 5n);
  const a9 = xaR4xSse2(xaR4xSse2(xaAsm(a8, movdqaXx(4n, 0n), movdqaXx(6n, 2n)), 98n, 0n, 1n), 106n, 4n, 1n);
  const aa = xaR4xSse2(xaR4xSse2(a9, 98n, 2n, 3n), 106n, 6n, 3n);
  const ab = xaR4xSse2(xaR4xSse2(xaAsm(aa, movdqaXx(1n, 0n), movdqaXx(3n, 4n)), 108n, 0n, 2n), 109n, 1n, 2n);
  const ac = xaR4xSse2(xaR4xSse2(ab, 108n, 4n, 6n), 109n, 3n, 6n);
  const ad = xaAsm(
    ac,
    movdquMx(7n, 0n, 0n),
    movdquMx(10n, 0n, 1n),
    movdquMx(11n, 0n, 4n),
    movdquMx(9n, 0n, 3n),
    addRi(7n, 16n),
    addRi(10n, 16n),
    addRi(11n, 16n),
    addRi(9n, 16n),
    addRi(2n, 64n),
    subRi(8n, 16n),
    jcc("ne", 5n),
    jmp(9n)
  );
  const am = xaAsm(
    ad,
    label(7n),
    label(8n),
    xorRr(0n, 0n),
    label(6n),
    movzxRm8(1n, 2n, 0n),
    movMr8(7n, 0n, 1n),
    movzxRm8(1n, 2n, 1n),
    movMr8(10n, 0n, 1n),
    movzxRm8(1n, 2n, 2n),
    movMr8(11n, 0n, 1n),
    addRi(2n, 3n),
    addRi(7n, 1n),
    addRi(10n, 1n),
    addRi(11n, 1n),
    addRi(0n, 1n),
    cmpRi(0n, 16n),
    jcc("b", 6n),
    subRi(8n, 16n),
    jcc("ne", 8n)
  );
  return reverse(xaAsm(am, label(9n), xorRr(0n, 0n), addRi(4n, 104n), ret()));
}

/**
 * Emit `rt_r4_interleave_hw(rdi=dst, rsi=src, rdx=sstr, rcx=ch, r8=cnt16, r9=mode) -> rax=0`.
 * SSSE3 16 pixels/iter for ch in {2, 3, 4} (src planes at rsi + c*rdx).
 */
// local
function xaR4xInterleaveIr(): unknown {
  const a0 = xaAsm(
    null,
    label("rt_r4_interleave_hw"),
    movRr(10n, 6n),
    addRr(10n, 2n),
    movRr(11n, 10n),
    addRr(11n, 2n),
    movRr(9n, 11n),
    addRr(9n, 2n),
    cmpRi(1n, 2n),
    jcc("e", 1n),
    cmpRi(1n, 4n),
    jcc("e", 4n),
    jmp(7n)
  );
  const a1 = xaAsm(a0, label(1n), movdquXm(0n, 6n, 0n), movdquXm(1n, 10n, 0n), movdqaXx(2n, 0n));
  const a2 = xaR4xSse2(xaR4xSse2(a1, 96n, 0n, 1n), 104n, 2n, 1n);
  const a3 = xaAsm(
    a2,
    movdquMx(7n, 0n, 0n),
    movdquMx(7n, 16n, 2n),
    addRi(7n, 32n),
    addRi(6n, 16n),
    addRi(10n, 16n),
    subRi(8n, 16n),
    jcc("ne", 1n),
    jmp(9n)
  );
  const a4 = xaAsm(
    a3,
    label(4n),
    movdquXm(0n, 6n, 0n),
    movdquXm(1n, 10n, 0n),
    movdquXm(2n, 11n, 0n),
    movdquXm(3n, 9n, 0n),
    movdqaXx(4n, 0n),
    movdqaXx(5n, 2n)
  );
  const a5 = xaR4xSse2(xaR4xSse2(xaR4xSse2(xaR4xSse2(a4, 96n, 0n, 1n), 104n, 4n, 1n), 96n, 2n, 3n), 104n, 5n, 3n);
  const a6 = xaR4xSse2(xaR4xSse2(xaAsm(a5, movdqaXx(1n, 0n), movdqaXx(3n, 4n)), 97n, 0n, 2n), 105n, 1n, 2n);
  const a7 = xaR4xSse2(xaR4xSse2(a6, 97n, 4n, 5n), 105n, 3n, 5n);
  const a8 = xaAsm(
    a7,
    movdquMx(7n, 0n, 0n),
    movdquMx(7n, 16n, 1n),
    movdquMx(7n, 32n, 4n),
    movdquMx(7n, 48n, 3n),
    addRi(7n, 64n),
    addRi(6n, 16n),
    addRi(10n, 16n),
    addRi(11n, 16n),
    addRi(9n, 16n),
    subRi(8n, 16n),
    jcc("ne", 4n),
    jmp(9n)
  );
  const a9 = xaAsm(
    a8,
    label(7n),
    xorRr(0n, 0n),
    label(6n),
    movzxRm8(1n, 6n, 0n),
    movMr8(7n, 0n, 1n),
    movzxRm8(1n, 10n, 0n),
    movMr8(7n, 1n, 1n),
    movzxRm8(1n, 11n, 0n),
    movMr8(7n, 2n, 1n),
    addRi(7n, 3n),
    addRi(6n, 1n),
    addRi(10n, 1n),
    addRi(11n, 1n),
    addRi(0n, 1n),
    cmpRi(0n, 16n),
    jcc("b", 6n),
    subRi(8n, 16n),
    jcc("ne", 7n)
  );
  return reverse(xaAsm(a9, label(9n), xorRr(0n, 0n), ret()));
}

/**
 * Emit VEX lane-loader for `rt_r4_macc_u8_hw` AVX2 path: loads 16 u8s from `[r11]` with stride `r10` into `xmm2`,
 * using masks in `xmm6` (even), `xmm7` (dup-even), `xmm8` (stride-4) and clobbering `rax, xmm3, xmm4, xmm5`.
 */
// local
function xaR4xMaccLoadAvx(acc: unknown): unknown {
  const a0 = xaAsm(
    acc,
    cmpRi(10n, 1n),
    jcc("e", 11n),
    cmpRi(10n, -4n),
    jcc("e", 12n),
    cmpRi(10n, -2n),
    jcc("e", 13n),
    cmpRi(10n, 0n),
    jcc("e", 14n),
    cmpRi(10n, 2n),
    jcc("e", 15n),
    cmpRi(10n, 4n),
    jcc("e", 16n),
    jmp(17n)
  );
  const a1 = xaAsm(xaR4xVxmmMem(xaAsm(a0, label(11n)), null, 2n, 11n, 0n), addRi(11n, 16n), jmp(18n));
  const a2 = xaAsm(
    xaR4xVex(xaR4xVxmmMem(xaAsm(a1, label(12n)), null, 2n, 11n, 0n), 2n, 0n, 0n, 2n, 0n, 2n, 7n, -1n),
    addRi(11n, 16n),
    jmp(18n)
  );
  const a3 = xaAsm(
    xaR4xVex(xaR4xVmovqXm(xaAsm(a2, label(13n)), 2n, 11n), 1n, 0n, 0n, 2n, 96n, 2n, 2n, -1n),
    addRi(11n, 8n),
    jmp(18n)
  );
  const a4 = xaAsm(
    xaR4xVex(xaR4xVmovqXr(xaAsm(a3, label(14n), movzxRm8(0n, 11n, 0n)), 2n, 0n), 2n, 0n, 0n, 0n, 120n, 2n, 2n, -1n),
    jmp(18n)
  );
  const a5 = xaR4xVex(xaR4xVex(xaR4xVxmmMem(xaR4xVxmmMem(xaAsm(a4, label(15n)), null, 2n, 11n, 0n), null, 3n, 11n, 16n), 2n, 0n, 0n, 2n, 0n, 2n, 6n, -1n), 2n, 0n, 0n, 3n, 0n, 3n, 6n, -1n);
  const a6 = xaAsm(xaR4xVex(a5, 1n, 0n, 0n, 2n, 108n, 2n, 3n, -1n), addRi(11n, 32n), jmp(18n));
  const a7 = xaR4xVxmmMem(xaR4xVxmmMem(xaR4xVxmmMem(xaR4xVxmmMem(xaAsm(a6, label(16n)), null, 2n, 11n, 0n), null, 3n, 11n, 16n), null, 4n, 11n, 32n), null, 5n, 11n, 48n);
  const a8 = xaR4xVex(xaR4xVex(xaR4xVex(xaR4xVex(a7, 2n, 0n, 0n, 2n, 0n, 2n, 8n, -1n), 2n, 0n, 0n, 3n, 0n, 3n, 8n, -1n), 2n, 0n, 0n, 4n, 0n, 4n, 8n, -1n), 2n, 0n, 0n, 5n, 0n, 5n, 8n, -1n);
  const a9 = xaAsm(
    xaR4xVex(xaR4xVex(xaR4xVex(a8, 1n, 0n, 0n, 2n, 98n, 2n, 3n, -1n), 1n, 0n, 0n, 4n, 98n, 4n, 5n, -1n), 1n, 0n, 0n, 2n, 108n, 2n, 4n, -1n),
    addRi(11n, 64n),
    jmp(18n)
  );
  const aa = xaAsm(
    a9,
    label(17n),
    xorRr(0n, 0n),
    label(19n),
    movzxRm8(3n, 11n, 0n),
    movMr8(4n, 64n, 3n),
    addRi(4n, 1n),
    addRi(11n, 3n),
    addRi(0n, 1n),
    cmpRi(0n, 16n),
    jcc("b", 19n),
    subRi(4n, 16n)
  );
  return xaAsm(xaR4xVxmmMem(aa, null, 2n, 4n, 64n), label(18n));
}

/** Emit one contiguous stride-1 lane accumulation for `rt_r4_macc_u8_hw` AVX2 fast path (16 u8s from [preg] * cymm). */
// local
function xaR4xMaccSt1Lane(acc: unknown, preg: unknown, cymm: unknown): unknown {
  const a0 = xaAsm(xaR4xVxmmMem(acc, null, 2n, preg, 0n), addRi(preg, 16n));
  const a1 = xaR4xVex(xaR4xVex(xaR4xVex(a0, 2n, 0n, 1n, 0n, 49n, 3n, 2n, -1n), 2n, 0n, 1n, 3n, 64n, 3n, cymm, -1n), 1n, 0n, 1n, 0n, 254n, 0n, 3n, -1n);
  return xaR4xVex(xaR4xVex(xaR4xVex(xaR4xVex(a1, 1n, 0n, 0n, 4n, 115n, 3n, 2n, 8n), 2n, 0n, 1n, 0n, 49n, 4n, 4n, -1n), 2n, 0n, 1n, 4n, 64n, 4n, cymm, -1n), 1n, 0n, 1n, 1n, 254n, 1n, 4n, -1n);
}

/**
 * Emit register-resident all-stride-1 AVX2 fast path for `rt_r4_macc_u8_hw` (nl in 2..4, zero stack/branch loop).
 * Guards ptrs[2..3]/spec[32..40] loads behind nl>=3 and nl==4 so callers need only provide active lane slots.
 */
// local
function xaR4xMaccAvxSt1(acc: unknown): unknown {
  const a0 = xaAsm(
    acc,
    movRm(3n, 2n, 0n),
    cmpRi(3n, 2n),
    jcc("b", 34n),
    cmpRi(3n, 4n),
    jcc("a", 34n),
    movRm(0n, 2n, 48n),
    cmpRi(0n, 1n),
    jcc("ne", 34n),
    movRm(0n, 2n, 56n),
    cmpRi(0n, 1n),
    jcc("ne", 34n),
    cmpRi(3n, 3n),
    jcc("b", 35n),
    movRm(0n, 2n, 64n),
    cmpRi(0n, 1n),
    jcc("ne", 34n),
    cmpRi(3n, 4n),
    jcc("b", 35n),
    movRm(0n, 2n, 72n),
    cmpRi(0n, 1n),
    jcc("ne", 34n),
    label(35n),
    movRm(8n, 6n, 0n),
    movRm(9n, 6n, 8n)
  );
  const a1 = xaR4xVex(xaR4xVmovqXr(xaAsm(a0, movRm(0n, 2n, 16n)), 11n, 0n), 2n, 0n, 1n, 0n, 88n, 11n, 11n, -1n);
  const a2 = xaR4xVex(xaR4xVmovqXr(xaAsm(a1, movRm(0n, 2n, 24n)), 12n, 0n), 2n, 0n, 1n, 0n, 88n, 12n, 12n, -1n);
  const a3 = xaR4xVex(xaR4xVmovqXr(xaAsm(a2, cmpRi(3n, 3n), jcc("b", 31n), movRm(10n, 6n, 16n), movRm(0n, 2n, 32n)), 13n, 0n), 2n, 0n, 1n, 0n, 88n, 13n, 13n, -1n);
  const a4 = xaR4xVex(xaR4xVmovqXr(xaAsm(a3, cmpRi(3n, 4n), jcc("b", 31n), movRm(11n, 6n, 24n), movRm(0n, 2n, 40n)), 14n, 0n), 2n, 0n, 1n, 0n, 88n, 14n, 14n, -1n);
  const a5 = xaR4xVex(xaR4xVex(xaAsm(a4, label(31n)), 1n, 0n, 1n, 0n, 111n, 0n, 9n, -1n), 1n, 0n, 1n, 0n, 111n, 1n, 9n, -1n);
  const a6 = xaR4xMaccSt1Lane(xaR4xMaccSt1Lane(a5, 8n, 11n), 9n, 12n);
  const a7 = xaR4xMaccSt1Lane(xaAsm(a6, cmpRi(3n, 2n), jcc("e", 33n)), 10n, 13n);
  const a8 = xaR4xMaccSt1Lane(xaAsm(a7, cmpRi(3n, 3n), jcc("e", 33n)), 11n, 14n);
  const a9 = xaR4xVex(xaR4xVex(xaR4xVex(xaR4xVex(xaR4xVex(xaR4xVex(xaAsm(a8, label(33n)), 1n, 0n, 1n, 0n, 226n, 0n, 10n, -1n), 1n, 0n, 1n, 1n, 226n, 1n, 10n, -1n), 1n, 0n, 1n, 0n, 107n, 0n, 1n, -1n), 3n, 1n, 1n, 0n, 0n, 0n, 0n, 216n), 1n, 0n, 1n, 0n, 103n, 0n, 0n, -1n), 3n, 1n, 1n, 0n, 0n, 0n, 0n, 216n);
  return xaAsm(
    xaR4xVxmmMem(a9, true, 0n, 7n, 0n),
    addRi(7n, 16n),
    subRi(1n, 16n),
    jcc("ne", 31n),
    vzeroupper(),
    jmp(29n),
    label(34n)
  );
}

/**
 * Emit `rt_r4_macc_u8_hw(rdi=dst, rsi=ptrs, rdx=spec, rcx=cnt16, r8=mode) -> rax=0`.
 * AVX2 (mode==2): unified 32-bit `vpmulld` handling all |c_k| <= 65535 at 16 B/iter (plus stride-1 fast path).
 * SSSE3 (mode==1): narrow |c_k| <= 32767 via 16-bit `pmaddwd` at 8 B/iter (looped 2x = 16 B/iter).
 */
// local
function xaR4xMaccAvxBody(acc: unknown): unknown {
  const a3 = xaR4xVmovqXr(xaAsm(
    xaR4xVex(xaR4xVmovqXr(xaAsm(acc, movRm(0n, 2n, 80n)), 9n, 0n), 2n, 0n, 1n, 0n, 88n, 9n, 9n, -1n),
    movRm(0n, 2n, 88n)
  ), 10n, 0n);
  const as = xaR4xMaccAvxSt1(a3);
  const a0 = xaR4xSt32s(xaR4xSt32s(xaR4xSt32s(as, 0n, 0n, [100925952n, 235670024n, -2139062144n, -2139062144n]), 0n, 16n, [33685504n, 101057540n, 168429576n, 235801612n]), 0n, 32n, [201851904n, -2139062144n, -2139062144n, -2139062144n]);
  const a1 = xaR4xVxmmMem(xaR4xVxmmMem(xaR4xVxmmMem(a0, null, 6n, 4n, 0n), null, 7n, 4n, 16n), null, 8n, 4n, 32n);
  const a4 = xaAsm(
    xaR4xVex(xaR4xVex(xaAsm(
      a1,
      movRm(0n, 6n, 0n),
      movMr(4n, 80n, 0n),
      movRm(0n, 6n, 8n),
      movMr(4n, 88n, 0n),
      movRm(0n, 6n, 16n),
      movMr(4n, 96n, 0n),
      movRm(0n, 6n, 24n),
      movMr(4n, 104n, 0n),
      label(1n)
    ), 1n, 0n, 1n, 0n, 111n, 0n, 9n, -1n), 1n, 0n, 1n, 0n, 111n, 1n, 9n, -1n),
    xorRr(9n, 9n),
    label(2n),
    movRr(0n, 9n),
    shlRi(0n, 3n),
    addRr(0n, 4n),
    movRm(11n, 0n, 80n),
    movRr(0n, 9n),
    shlRi(0n, 3n),
    addRr(0n, 2n),
    movRm(10n, 0n, 48n)
  );
  const a5 = xaR4xMaccLoadAvx(a4);
  const a6 = xaAsm(
    a5,
    movRr(0n, 9n),
    shlRi(0n, 3n),
    addRr(0n, 4n),
    movMr(0n, 80n, 11n),
    movRr(0n, 9n),
    shlRi(0n, 3n),
    addRr(0n, 2n),
    movRm(0n, 0n, 16n)
  );
  const a7 = xaR4xVex(xaR4xVmovqXr(a6, 5n, 0n), 2n, 0n, 1n, 0n, 88n, 5n, 5n, -1n);
  const a8 = xaR4xVex(xaR4xVex(xaR4xVex(a7, 2n, 0n, 1n, 0n, 49n, 3n, 2n, -1n), 2n, 0n, 1n, 3n, 64n, 3n, 5n, -1n), 1n, 0n, 1n, 0n, 254n, 0n, 3n, -1n);
  const a9 = xaR4xVex(xaR4xVex(xaR4xVex(xaR4xVex(a8, 1n, 0n, 0n, 4n, 115n, 3n, 2n, 8n), 2n, 0n, 1n, 0n, 49n, 4n, 4n, -1n), 2n, 0n, 1n, 4n, 64n, 4n, 5n, -1n), 1n, 0n, 1n, 1n, 254n, 1n, 4n, -1n);
  const aa = xaAsm(a9, addRi(9n, 1n), movRm(0n, 2n, 0n), cmpRr(9n, 0n), jcc("b", 2n));
  const ab = xaR4xVex(xaR4xVex(xaR4xVex(xaR4xVex(xaR4xVex(xaR4xVex(aa, 1n, 0n, 1n, 0n, 226n, 0n, 10n, -1n), 1n, 0n, 1n, 1n, 226n, 1n, 10n, -1n), 1n, 0n, 1n, 0n, 107n, 0n, 1n, -1n), 3n, 1n, 1n, 0n, 0n, 0n, 0n, 216n), 1n, 0n, 1n, 0n, 103n, 0n, 0n, -1n), 3n, 1n, 1n, 0n, 0n, 0n, 0n, 216n);
  return xaAsm(
    xaR4xVxmmMem(ab, true, 0n, 7n, 0n),
    addRi(7n, 16n),
    subRi(1n, 16n),
    jcc("ne", 1n),
    vzeroupper(),
    jmp(29n)
  );
}

/** Emit SSSE3 narrow-coeff body for `rt_r4_macc_u8_hw` (mode==1, |c_k| <= 32767, 16 B/iter via 2x8B pmaddwd). */
// local
function xaR4xMaccSseBody(acc: unknown): unknown {
  const a0 = xaAsm(
    acc,
    label(20n),
    movRm(0n, 6n, 0n),
    movMr(4n, 80n, 0n),
    movRm(0n, 6n, 8n),
    movMr(4n, 88n, 0n),
    movRm(0n, 6n, 16n),
    movMr(4n, 96n, 0n),
    movRm(0n, 6n, 24n),
    movMr(4n, 104n, 0n),
    movRm(0n, 2n, 80n),
    movqXr(9n, 0n),
    pshufdXxi(9n, 9n, 0n),
    movRm(0n, 2n, 88n),
    movqXr(10n, 0n),
    pxorXx(11n, 11n),
    label(21n),
    movdqaXx(0n, 9n),
    movdqaXx(1n, 9n),
    xorRr(9n, 9n),
    label(22n),
    movRr(0n, 9n),
    shlRi(0n, 3n),
    addRr(0n, 4n),
    movRm(11n, 0n, 80n),
    movRr(0n, 9n),
    shlRi(0n, 3n),
    addRr(0n, 2n),
    movRm(10n, 0n, 48n),
    xorRr(0n, 0n),
    label(23n),
    cmpRi(10n, 0n),
    jcc("e", 24n),
    cmpRi(10n, 0n),
    jcc("g", 25n),
    movRr(3n, 0n),
    shrRi(3n, 1n),
    cmpRi(10n, -4n),
    jcc("ne", 26n),
    addRr(3n, 3n),
    jmp(26n),
    label(24n),
    xorRr(3n, 3n),
    jmp(26n),
    label(25n),
    movRr(3n, 0n),
    imulRr(3n, 10n),
    label(26n),
    addRr(3n, 11n),
    movzxRm8(3n, 3n, 0n),
    movMr8(4n, 64n, 3n),
    addRi(4n, 1n),
    addRi(0n, 1n),
    cmpRi(0n, 8n),
    jcc("b", 23n),
    subRi(4n, 8n),
    cmpRi(10n, 0n),
    jcc("e", 27n),
    cmpRi(10n, 0n),
    jcc("g", 28n),
    movRi(3n, 4n),
    cmpRi(10n, -4n),
    jcc("ne", 30n),
    movRi(3n, 8n),
    label(30n),
    addRr(11n, 3n),
    jmp(27n),
    label(28n),
    movRr(3n, 10n),
    shlRi(3n, 3n),
    addRr(11n, 3n),
    label(27n),
    movRr(0n, 9n),
    shlRi(0n, 3n),
    addRr(0n, 4n),
    movMr(0n, 80n, 11n),
    movRr(0n, 9n),
    shlRi(0n, 3n),
    addRr(0n, 2n),
    movRm(0n, 0n, 16n),
    andRi(0n, 65535n),
    movqXr(5n, 0n),
    pshufdXxi(5n, 5n, 0n)
  );
  const a2 = xaR4xSse2(xaAsm(a0, movdquXm(2n, 4n, 64n)), 96n, 2n, 11n);
  const a3 = xaR4xSse2(xaR4xSse2(xaR4xSse2(xaAsm(a2, movdqaXx(3n, 2n)), 97n, 3n, 11n), 245n, 3n, 5n), 254n, 0n, 3n);
  const a4 = xaR4xSse2(xaR4xSse2(xaR4xSse2(a3, 105n, 2n, 11n), 245n, 2n, 5n), 254n, 1n, 2n);
  const a5 = xaAsm(a4, addRi(9n, 1n), movRm(0n, 2n, 0n), cmpRr(9n, 0n), jcc("b", 22n));
  const a6 = xaR4xSse2(xaR4xSse2(xaR4xSse2(xaR4xSse2(a5, 226n, 0n, 10n), 226n, 1n, 10n), 107n, 0n, 1n), 103n, 0n, 0n);
  return xaAsm(xaR4xMovqMx(a6, 7n, 0n), addRi(7n, 8n), subRi(1n, 8n), jcc("ne", 21n));
}

/** Emit `rt_r4_macc_u8_hw(rdi=dst, rsi=ptrs, rdx=spec, rcx=cnt16, r8=mode) -> rax=0`. */
// local
function xaR4xMaccU8Ir(): unknown {
  const a0 = xaAsm(null, label("rt_r4_macc_u8_hw"), push(3n), subRi(4n, 120n), cmpRi(8n, 2n), jcc("ne", 20n));
  const a1 = xaR4xMaccSseBody(xaR4xMaccAvxBody(a0));
  return reverse(xaAsm(a1, label(29n), xorRr(0n, 0n), addRi(4n, 120n), pop(3n), ret()));
}

/**
 * Emit `rt_r4_resample_h_hw(rdi=dst16, rsi=src, rdx=tidx, rcx=tw, r8=toff, r9=params) -> rax=0`.
 * AVX2 ch==4 horizontal resampler with exact 64-bit `vpmuldq`/`vpaddq` accumulators + deterministic clamp_i32.
 */
// local
function xaR4xResampleHIr(): unknown {
  const a0 = xaAsm(
    null,
    label("rt_r4_resample_h_hw"),
    push(3n),
    push(12n),
    push(13n),
    push(14n),
    push(15n),
    subRi(4n, 40n),
    movRr(12n, 7n),
    movRr(13n, 6n),
    movRr(14n, 2n),
    movRr(15n, 1n),
    movRr(3n, 9n),
    xorRr(10n, 10n),
    label(1n),
    movRm(0n, 3n, 0n),
    cmpRr(10n, 0n),
    jcc("ae", 9n),
    movRr(0n, 10n),
    shlRi(0n, 3n),
    addRr(0n, 8n),
    movRm(11n, 0n, 0n),
    movRm(9n, 0n, 8n)
  );
  const a1 = xaAsm(
    xaR4xVex(a0, 1n, 0n, 1n, 0n, 239n, 0n, 0n, -1n),
    label(2n),
    cmpRr(11n, 9n),
    jcc("ae", 3n),
    movRr(0n, 11n),
    shlRi(0n, 3n),
    addRr(0n, 14n),
    movRm(0n, 0n, 0n),
    shlRi(0n, 2n),
    addRr(0n, 13n)
  );
  const a2 = xaR4xVex(xaR4xVex(xaR4xVmovdXm(a1, 1n, 0n), 2n, 0n, 0n, 0n, 49n, 1n, 1n, -1n), 2n, 0n, 1n, 0n, 37n, 1n, 1n, -1n);
  const a3 = xaAsm(a2, movRr(0n, 11n), shlRi(0n, 3n), addRr(0n, 15n), movRm(0n, 0n, 0n));
  const a4 = xaR4xVex(xaR4xVex(xaR4xVex(xaR4xVmovqXr(a3, 2n, 0n), 2n, 0n, 1n, 0n, 89n, 2n, 2n, -1n), 2n, 0n, 1n, 1n, 40n, 1n, 2n, -1n), 1n, 0n, 1n, 0n, 212n, 0n, 1n, -1n);
  const a5 = xaAsm(
    a4,
    addRi(11n, 1n),
    jmp(2n),
    label(3n),
    vmovdquMy(4n, 0n, 0n),
    xorRr(11n, 11n),
    label(4n),
    movRr(0n, 11n),
    shlRi(0n, 3n),
    addRr(0n, 4n),
    movRm(0n, 0n, 0n),
    movRm(1n, 3n, 16n),
    cmpRi(1n, 0n),
    jcc("ne", 5n),
    movRm(1n, 3n, 24n),
    addRr(0n, 1n),
    movRm(1n, 3n, 32n),
    sarRcl(0n),
    jmp(6n),
    label(5n),
    shlRi(0n, 8n),
    movRm(1n, 3n, 24n),
    addRr(0n, 1n),
    xorRr(2n, 2n),
    movRm(1n, 3n, 32n),
    divR(1n),
    label(6n),
    movRi(1n, -2147483648n),
    cmpRr(0n, 1n),
    cmovcc("l", 0n, 1n),
    movRi(1n, 2147483647n),
    cmpRr(0n, 1n),
    cmovcc("g", 0n, 1n),
    movRr(1n, 10n),
    shlRi(1n, 2n),
    addRr(1n, 11n),
    shlRi(1n, 2n),
    addRr(1n, 12n),
    movMr32(1n, 0n, 0n),
    addRi(11n, 1n),
    cmpRi(11n, 4n),
    jcc("b", 4n),
    addRi(10n, 1n),
    jmp(1n)
  );
  return reverse(
    xaAsm(
      a5,
      label(9n),
      vzeroupper(),
      xorRr(0n, 0n),
      addRi(4n, 40n),
      pop(15n),
      pop(14n),
      pop(13n),
      pop(12n),
      pop(3n),
      ret()
    )
  );
}

/**
 * Emit `rt_r4_resample_v16_hw(rdi=dst, rsi=hbuf, rdx=hstr, rcx=tidx, r8=tw, r9=desc) -> rax=0`.
 * AVX2 vertical resampler with exact 64-bit `vpmovsxdq`+`vpmuldq`+`vpaddq` accumulators for all i32 hbuf values.
 */
// local
function xaR4xResampleV16Ir(): unknown {
  const a0 = xaAsm(
    null,
    label("rt_r4_resample_v16_hw"),
    push(3n),
    push(12n),
    push(13n),
    push(14n),
    push(15n),
    subRi(4n, 40n),
    movRr(12n, 7n),
    movRr(13n, 6n),
    movRr(14n, 1n),
    movRr(15n, 8n),
    movRr(3n, 9n),
    movMr(4n, 32n, 2n),
    xorRr(10n, 10n),
    label(1n),
    movRm(0n, 3n, 8n),
    cmpRr(10n, 0n),
    jcc("ae", 9n),
    movRm(11n, 3n, 16n),
    movRm(9n, 3n, 24n)
  );
  const a1 = xaAsm(
    xaR4xVex(a0, 1n, 0n, 1n, 0n, 239n, 0n, 0n, -1n),
    label(2n),
    cmpRr(11n, 9n),
    jcc("ae", 3n),
    movRr(0n, 11n),
    shlRi(0n, 3n),
    addRr(0n, 14n),
    movRm(0n, 0n, 0n),
    movRm(1n, 3n, 32n),
    subRr(0n, 1n),
    movRm(1n, 4n, 32n),
    imulRr(0n, 1n),
    addRr(0n, 10n),
    shlRi(0n, 2n),
    addRr(0n, 13n)
  );
  const a2 = xaR4xVex(xaR4xVxmmMem(a1, null, 1n, 0n, 0n), 2n, 0n, 1n, 0n, 37n, 1n, 1n, -1n);
  const a3 = xaAsm(a2, movRr(0n, 11n), shlRi(0n, 3n), addRr(0n, 15n), movRm(0n, 0n, 0n));
  const a4 = xaR4xVex(xaR4xVex(xaR4xVex(xaR4xVmovqXr(a3, 2n, 0n), 2n, 0n, 1n, 0n, 89n, 2n, 2n, -1n), 2n, 0n, 1n, 1n, 40n, 1n, 2n, -1n), 1n, 0n, 1n, 0n, 212n, 0n, 1n, -1n);
  const a5 = xaAsm(
    a4,
    addRi(11n, 1n),
    jmp(2n),
    label(3n),
    vmovdquMy(4n, 0n, 0n),
    xorRr(11n, 11n),
    label(4n),
    movRr(0n, 11n),
    shlRi(0n, 3n),
    addRr(0n, 4n),
    movRm(0n, 0n, 0n),
    movRm(1n, 3n, 48n),
    addRr(0n, 1n),
    movRm(1n, 3n, 40n),
    cmpRi(1n, 0n),
    jcc("ne", 5n),
    movRm(1n, 3n, 56n),
    sarRcl(0n),
    jmp(7n),
    label(5n),
    cmpRi(0n, 0n),
    jcc("g", 6n),
    xorRr(0n, 0n),
    jmp(7n),
    label(6n),
    xorRr(2n, 2n),
    movRm(1n, 3n, 56n),
    divR(1n),
    label(7n),
    xorRr(1n, 1n),
    cmpRi(0n, 0n),
    cmovcc("l", 0n, 1n),
    movRi(1n, 255n),
    cmpRi(0n, 255n),
    cmovcc("g", 0n, 1n),
    movRr(1n, 10n),
    addRr(1n, 11n),
    addRr(1n, 12n),
    movMr8(1n, 0n, 0n),
    addRi(11n, 1n),
    cmpRi(11n, 4n),
    jcc("b", 4n),
    addRi(10n, 4n),
    jmp(1n)
  );
  return reverse(
    xaAsm(
      a5,
      label(9n),
      vzeroupper(),
      xorRr(0n, 0n),
      addRi(4n, 40n),
      pop(15n),
      pop(14n),
      pop(13n),
      pop(12n),
      pop(3n),
      ret()
    )
  );
}

/** Dispatch R4 hand-assembled x86-64 SysV `x64-hw-leaf` routines by name (returns nil if not an R4 leaf). */
export function xaX64R4MediaLeafIr(fname: unknown): unknown {
  if (al_equal(fname, "rt_r4_byte_op_hw")) {
    return xaR4xByteOpIr();
  } else if (al_equal(fname, "rt_r4_swizzle4_hw")) {
    return xaR4xSwizzle4Ir();
  } else if (al_equal(fname, "rt_r4_deinterleave_hw")) {
    return xaR4xDeinterleaveIr();
  } else if (al_equal(fname, "rt_r4_interleave_hw")) {
    return xaR4xInterleaveIr();
  } else if (al_equal(fname, "rt_r4_macc_u8_hw")) {
    return xaR4xMaccU8Ir();
  } else if (al_equal(fname, "rt_r4_resample_h_hw")) {
    return xaR4xResampleHIr();
  } else if (al_equal(fname, "rt_r4_resample_v16_hw")) {
    return xaR4xResampleV16Ir();
  } else if (al_equal(fname, "rt_w1x_eq_bytes_avx_val")) {
    return xaR4xEqBytesAvxValIr();
  } else {
    return xaX64R5MediaLeafIr(fname);
  }
}

/** Emit legacy `pclmulqdq dst, src, imm8` (`66 [REX] 0F 3A 44 ModRM imm8`). */
// local
function xaCrcxPclmul(acc: unknown, dst: unknown, src: unknown, imm: unknown): unknown {
  const rex = xaR4xRex(dst, src);
  const m = xaR4xMrm(dst, src);
  return xaR4xRaw(acc, ((rex === 0n) ? [102n, 15n, 58n, 68n, m, imm] : [102n, rex, 15n, 58n, 68n, m, imm]));
}

/** Emit 3-byte VEX `vpclmulqdq dst, src1, src2, imm8` (`l = 0` for XMM, `l = 1` for YMM). */
// local
function xaCrcxVpclmul(acc: unknown, l: unknown, dst: unknown, src1: unknown, src2: unknown, imm: unknown): unknown {
  return xaR4xVex(acc, 3n, 0n, l, src1, 68n, dst, src2, imm);
}

/** Emit 3-byte VEX `vpxor ymm_dst, ymm_src, [base + disp]` (`base` != rsp/rbp/r12/r13, `-128 <= disp <= 127`). */
// local
function xaCrcxVpxorYm(acc: unknown, dst: unknown, src: unknown, base: unknown, disp: unknown): unknown {
  const rInv = ((dst >= 8n) ? 0n : 128n);
  const bInv = ((base >= 8n) ? 0n : 32n);
  const b1 = (rInv + 64n + bInv + 1n);
  const b2 = (((15n - src) * 8n) + 5n);
  if ((disp === 0n)) {
    return xaR4xRaw(acc, [196n, b1, b2, 239n, ((al_mod(dst, 8n) * 8n) + al_mod(base, 8n))]);
  } else {
    return xaR4xRaw(acc, [196n, b1, b2, 239n, (64n + (al_mod(dst, 8n) * 8n) + al_mod(base, 8n)), al_mod((disp + 256n), 256n)]);
  }
}

/** Emit 3-byte VEX `vptest ymm_a, ymm_b` (`ZF=1` iff `(ymm_a & ymm_b) == 0`; `mmmmm=0F38(2), W=0, L=1, pp=66(1)`). */
// local
function xaR4xVptestYy(acc: unknown, a: unknown, b: unknown): unknown {
  return xaR4xVex(acc, 2n, 0n, 1n, 0n, 23n, a, b, -1n);
}

/**
 * Emit `rt_w1x_eq_bytes_avx_val(rdi=a, rsi=b, rdx=n >= 64) -> rax=rt_val_t/7` (SysV x86-64 `x64-hw-leaf`).
 * Zero-peel fast entry when `a` is 32B-aligned and `n >= 256` with exact-multiple early exit; otherwise checks head 32B,
 * aligns `a` to 32B, streams 256B/iter memory-fused 8x `vpxor` + `vptest`, then straight-line 128B/64B/32B + final 32B tail.
 */
// local
function xaR4xEqBytesAvxValIr(): unknown {
  const a0 = xaAsm(
    null,
    align16(),
    label("rt_w1x_eq_bytes_avx_val"),
    testRi(7n, 31n),
    jcc("ne", 9n),
    cmpRi(2n, 256n),
    jcc("b", 9n),
    addRi(7n, 128n),
    addRi(6n, 128n)
  );
  const a1 = xaAsm(cons([191n], a0), label(1n), vmovdquYm(1n, 7n, -128n));
  const a2 = xaAsm(xaCrcxVpxorYm(a1, 1n, 1n, 6n, -128n), vmovdquYm(2n, 7n, -96n));
  const a3 = xaAsm(xaCrcxVpxorYm(a2, 2n, 2n, 6n, -96n), vporYyy(1n, 1n, 2n), vmovdquYm(2n, 7n, -64n));
  const a4 = xaAsm(xaCrcxVpxorYm(a3, 2n, 2n, 6n, -64n), vmovdquYm(3n, 7n, -32n));
  const a5 = xaAsm(
    xaCrcxVpxorYm(a4, 3n, 3n, 6n, -32n),
    vporYyy(2n, 2n, 3n),
    vporYyy(1n, 1n, 2n),
    vmovdquYm(2n, 7n, 0n)
  );
  const a6 = xaAsm(xaCrcxVpxorYm(a5, 2n, 2n, 6n, 0n), vmovdquYm(3n, 7n, 32n));
  const a7 = xaAsm(xaCrcxVpxorYm(a6, 3n, 3n, 6n, 32n), vporYyy(2n, 2n, 3n), vmovdquYm(3n, 7n, 64n));
  const a8 = xaAsm(xaCrcxVpxorYm(a7, 3n, 3n, 6n, 64n), vmovdquYm(4n, 7n, 96n));
  const a9a = xaAsm(
    xaR4xVptestYy(xaAsm(
      xaCrcxVpxorYm(a8, 4n, 4n, 6n, 96n),
      vporYyy(3n, 3n, 4n),
      vporYyy(2n, 2n, 3n),
      vporYyy(1n, 1n, 2n)
    ), 1n, 1n),
    jcc("ne", 5n),
    addRi(7n, 256n),
    addRi(6n, 256n),
    subRi(2n, 256n),
    cmpRi(2n, 256n),
    jcc("ae", 1n),
    testRr(2n, 2n),
    jcc("e", 6n),
    subRi(7n, 128n),
    subRi(6n, 128n),
    jmp(3n),
    label(9n),
    vmovdquYm(1n, 7n, 0n)
  );
  const a9 = xaAsm(
    xaR4xVptestYy(xaCrcxVpxorYm(a9a, 1n, 1n, 6n, 0n), 1n, 1n),
    jcc("ne", 5n),
    movRr(1n, 7n),
    andRi(1n, 31n),
    movRi(10n, 32n),
    subRr(10n, 1n),
    addRr(7n, 10n),
    addRr(6n, 10n),
    subRr(2n, 10n),
    cmpRi(2n, 256n),
    jcc("b", 3n),
    addRi(7n, 128n),
    addRi(6n, 128n),
    jmp(1n),
    label(3n),
    movRr(8n, 7n),
    addRr(8n, 2n),
    subRi(8n, 32n),
    movRr(9n, 6n),
    addRr(9n, 2n),
    subRi(9n, 32n),
    cmpRi(2n, 128n),
    jcc("b", 7n),
    vmovdquYm(1n, 7n, 0n)
  );
  const a10 = xaAsm(xaCrcxVpxorYm(a9, 1n, 1n, 6n, 0n), vmovdquYm(2n, 7n, 32n));
  const a11 = xaAsm(xaCrcxVpxorYm(a10, 2n, 2n, 6n, 32n), vporYyy(1n, 1n, 2n), vmovdquYm(2n, 7n, 64n));
  const a12 = xaAsm(xaCrcxVpxorYm(a11, 2n, 2n, 6n, 64n), vmovdquYm(3n, 7n, 96n));
  const a13 = xaAsm(
    xaR4xVptestYy(xaAsm(xaCrcxVpxorYm(a12, 3n, 3n, 6n, 96n), vporYyy(2n, 2n, 3n), vporYyy(1n, 1n, 2n)), 1n, 1n),
    jcc("ne", 5n),
    addRi(7n, 128n),
    addRi(6n, 128n),
    subRi(2n, 128n),
    label(7n),
    cmpRi(2n, 64n),
    jcc("b", 8n),
    vmovdquYm(1n, 7n, 0n)
  );
  const a14 = xaAsm(xaCrcxVpxorYm(a13, 1n, 1n, 6n, 0n), vmovdquYm(2n, 7n, 32n));
  const a15 = xaAsm(
    xaR4xVptestYy(xaAsm(xaCrcxVpxorYm(a14, 2n, 2n, 6n, 32n), vporYyy(1n, 1n, 2n)), 1n, 1n),
    jcc("ne", 5n),
    addRi(7n, 64n),
    addRi(6n, 64n),
    subRi(2n, 64n),
    label(8n),
    cmpRi(2n, 32n),
    jcc("b", 4n),
    vmovdquYm(1n, 7n, 0n)
  );
  const aa = xaAsm(
    xaR4xVptestYy(xaCrcxVpxorYm(a15, 1n, 1n, 6n, 0n), 1n, 1n),
    jcc("ne", 5n),
    subRi(2n, 32n),
    label(4n),
    testRr(2n, 2n),
    jcc("e", 6n),
    vmovdquYm(1n, 8n, 0n)
  );
  const ab = xaAsm(
    xaR4xVptestYy(xaCrcxVpxorYm(aa, 1n, 1n, 9n, 0n), 1n, 1n),
    jcc("ne", 5n),
    label(6n),
    vzeroupper(),
    movRrip(0n, "rt_val_t"),
    movGsi64(224n, 0n),
    ret(),
    label(5n),
    vzeroupper(),
    movRi(0n, 7n),
    movGsi64(224n, 0n),
    ret()
  );
  return reverse(ab);
}

/** Load 128-bit `{lo64, hi64}` into legacy `xmm` via pure GPR moves + `punpcklqdq` (zero STLF; clobbers r9, tmp). */
// local
function xaCrcxLoadXmmQ(acc: unknown, xmm: unknown, tmp: unknown, lo64: unknown, hi64: unknown): unknown {
  return xaAsm(
    acc,
    movRi(9n, lo64),
    movqXr(xmm, 9n),
    movRi(9n, hi64),
    movqXr(tmp, 9n),
    punpcklqdqXx(xmm, tmp)
  );
}

/** Broadcast 128-bit `{lo64, hi64}` into both lanes of `ymm` via VEX `vmovq` + `vpunpcklqdq` + `vinserti128` (clobbers r9, tmp). */
// local
function xaCrcxLoadYmmBcast(acc: unknown, ymm: unknown, tmp: unknown, lo64: unknown, hi64: unknown): unknown {
  const a0 = xaR4xVmovqXr(xaAsm(acc, movRi(9n, lo64)), ymm, 9n);
  const a1 = xaR4xVmovqXr(xaAsm(a0, movRi(9n, hi64)), tmp, 9n);
  const a2 = xaR4xVex(a1, 1n, 0n, 0n, ymm, 108n, ymm, tmp, -1n);
  return xaR4xVex(a2, 3n, 0n, 1n, ymm, 56n, ymm, ymm, 1n);
}

/** Fold legacy XMM `reg` by `key` (`[k_lo, k_hi]`) and XOR with `[rsi + off]` (clobbers xmm4, xmm7). */
// local
function xaCrcxSseFoldMem(acc: unknown, reg: unknown, key: unknown, off: unknown): unknown {
  const a0 = xaAsm(acc, movdqaXx(4n, reg));
  const a1 = xaCrcxPclmul(xaCrcxPclmul(a0, reg, key, 0n), 4n, key, 17n);
  return xaAsm(a1, movdquXm(7n, 6n, off), pxorXx(reg, 4n), pxorXx(reg, 7n));
}

/** Fold two independent 256-bit YMM accumulators (`r0`, `r1`) by `key` (`ymm5`) and XOR with `[rsi + o0/o1]`. */
// local
function xaCrcxVfold2Mem(acc: unknown, r0: unknown, r1: unknown, o0: unknown, o1: unknown): unknown {
  const a0 = xaCrcxVpclmul(xaCrcxVpclmul(acc, 1n, 4n, r0, 5n, 0n), 1n, r0, r0, 5n, 17n);
  const a1 = xaCrcxVpclmul(xaCrcxVpclmul(a0, 1n, 6n, r1, 5n, 0n), 1n, r1, r1, 5n, 17n);
  const a2 = xaAsm(a1, vpxorYyy(r0, r0, 4n), vpxorYyy(r1, r1, 6n));
  return xaCrcxVpxorYm(xaCrcxVpxorYm(a2, r0, r0, 6n, o0), r1, r1, 6n, o1);
}

/**
 * Emit the 256-bit AVX2 + VPCLMULQDQ path (`label 1` entry when `len >= 128`, gated on bit 4 of `rcx`).
 * Runs 128 B/iter 4-YMM fold, 64B->32B->16B tree-fold, 32 B/iter tail, `vzeroupper`, then jumps to `label 3`.
 */
// local
function xaCrcxVpclmulOnto(acc: unknown): unknown {
  const a0 = xaAsm(
    acc,
    label(1n),
    testRi(1n, 16n),
    jcc("e", 6n),
    vmovdquYm(0n, 6n, 0n),
    vmovdquYm(1n, 6n, 32n),
    vmovdquYm(2n, 6n, 64n),
    vmovdquYm(3n, 6n, 96n)
  );
  const a1 = xaAsm(
    xaR4xVmovqXr(a0, 4n, 0n),
    vpxorYyy(0n, 0n, 4n),
    addRi(6n, 128n),
    subRi(2n, 128n),
    cmpRi(2n, 128n),
    jcc("b", 2n)
  );
  const a2 = xaAsm(xaCrcxLoadYmmBcast(a1, 5n, 6n, 8196649842n, 5544863872n), label(11n));
  const a3 = xaAsm(
    xaCrcxVfold2Mem(xaCrcxVfold2Mem(a2, 0n, 1n, 0n, 32n), 2n, 3n, 64n, 96n),
    addRi(6n, 128n),
    subRi(2n, 128n),
    cmpRi(2n, 128n),
    jcc("ae", 11n),
    label(2n)
  );
  const a4 = xaCrcxLoadYmmBcast(a3, 5n, 6n, 5708721108n, 7631803798n);
  const a5 = xaCrcxVpclmul(xaCrcxVpclmul(xaCrcxVpclmul(xaCrcxVpclmul(a4, 1n, 4n, 0n, 5n, 0n), 1n, 0n, 0n, 5n, 17n), 1n, 6n, 1n, 5n, 0n), 1n, 1n, 1n, 5n, 17n);
  const a6 = xaAsm(a5, vpxorYyy(2n, 2n, 4n), vpxorYyy(2n, 2n, 0n), vpxorYyy(3n, 3n, 6n), vpxorYyy(3n, 3n, 1n));
  const a7 = xaCrcxLoadYmmBcast(a6, 5n, 6n, 4057597354n, 5810447206n);
  const a8 = xaAsm(
    xaCrcxVpclmul(xaCrcxVpclmul(a7, 1n, 4n, 2n, 5n, 0n), 1n, 2n, 2n, 5n, 17n),
    vpxorYyy(3n, 3n, 4n),
    vpxorYyy(3n, 3n, 2n),
    label(12n),
    cmpRi(2n, 32n),
    jcc("b", 13n)
  );
  const a9 = xaAsm(
    xaCrcxVpxorYm(xaAsm(
      xaCrcxVpclmul(xaCrcxVpclmul(a8, 1n, 4n, 3n, 5n, 0n), 1n, 3n, 3n, 5n, 17n),
      vpxorYyy(3n, 3n, 4n)
    ), 3n, 3n, 6n, 0n),
    addRi(6n, 32n),
    subRi(2n, 32n),
    jmp(12n),
    label(13n)
  );
  const a10 = xaR4xVex(a9, 3n, 0n, 1n, 0n, 57n, 3n, 0n, 1n);
  const a11 = xaR4xVex(xaR4xVmovqXr(xaAsm(xaR4xVmovqXr(xaAsm(a10, movRi(9n, 6259578832n)), 6n, 9n), movRi(9n, 3433693342n)), 7n, 9n), 1n, 0n, 0n, 6n, 108n, 6n, 7n, -1n);
  const a12 = xaCrcxVpclmul(xaCrcxVpclmul(a11, 0n, 4n, 3n, 6n, 0n), 0n, 3n, 3n, 6n, 17n);
  return xaAsm(
    xaR4xVex(xaR4xVex(a12, 1n, 0n, 0n, 3n, 239n, 3n, 4n, -1n), 1n, 0n, 0n, 3n, 239n, 3n, 0n, -1n),
    vzeroupper(),
    jmp(3n)
  );
}

/**
 * Emit the 4-way 64B SSE PCLMULQDQ path (`label 6` entry for 64..127 B or non-VPCLMULQDQ CPUs >= 128 B).
 * Uses a 2-step parallel tree-fold (xmm0->xmm2, xmm1->xmm3 by k256; xmm2->xmm3 by k128), then jumps to `label 3`.
 */
// local
function xaCrcxSse64Onto(acc: unknown): unknown {
  const a0 = xaAsm(
    acc,
    label(6n),
    movdquXm(0n, 6n, 0n),
    movdquXm(1n, 6n, 16n),
    movdquXm(2n, 6n, 32n),
    movdquXm(3n, 6n, 48n),
    movqXr(4n, 0n),
    pxorXx(0n, 4n),
    addRi(6n, 64n),
    subRi(2n, 64n),
    cmpRi(2n, 64n),
    jcc("b", 8n)
  );
  const a1 = xaAsm(xaCrcxLoadXmmQ(a0, 5n, 6n, 5708721108n, 7631803798n), label(7n));
  const a2 = xaCrcxSseFoldMem(xaCrcxSseFoldMem(xaCrcxSseFoldMem(xaCrcxSseFoldMem(a1, 0n, 5n, 0n), 1n, 5n, 16n), 2n, 5n, 32n), 3n, 5n, 48n);
  const a3 = xaCrcxLoadXmmQ(xaAsm(a2, addRi(6n, 64n), subRi(2n, 64n), cmpRi(2n, 64n), jcc("ae", 7n), label(8n)), 5n, 7n, 4057597354n, 5810447206n);
  const a4 = xaCrcxPclmul(xaCrcxPclmul(xaAsm(a3, movdqaXx(4n, 0n)), 0n, 5n, 0n), 4n, 5n, 17n);
  const a5 = xaCrcxPclmul(xaCrcxPclmul(xaAsm(a4, movdqaXx(7n, 1n)), 1n, 5n, 0n), 7n, 5n, 17n);
  const a6 = xaCrcxLoadXmmQ(xaAsm(a5, pxorXx(2n, 0n), pxorXx(2n, 4n), pxorXx(3n, 1n), pxorXx(3n, 7n)), 6n, 7n, 6259578832n, 3433693342n);
  const a7 = xaCrcxPclmul(xaCrcxPclmul(xaAsm(a6, movdqaXx(4n, 2n)), 2n, 6n, 0n), 4n, 6n, 17n);
  return xaAsm(a7, pxorXx(3n, 2n), pxorXx(3n, 4n), jmp(3n));
}

/**
 * Emit shared 16B fold loop (`label 3`), zero-memory overlapping pshufb tail (`label 4`), and Barrett (`label 5`).
 * Expects `xmm3` = 128-bit folded state, `xmm6` = k128, `rsi` = remaining ptr, `rdx` = remaining len (`0..63`).
 */
// local
function xaCrcxTailBarrettOnto(acc: unknown): unknown {
  const a0 = xaAsm(
    xaCrcxSseFoldMem(xaAsm(acc, label(3n), cmpRi(2n, 16n), jcc("b", 4n)), 3n, 6n, 0n),
    addRi(6n, 16n),
    subRi(2n, 16n),
    jmp(3n),
    label(4n),
    cmpRi(2n, 0n),
    jcc("e", 5n),
    movRr(9n, 6n),
    addRr(9n, 2n),
    subRi(9n, 16n),
    movdquXm(7n, 9n, 0n)
  );
  const a1 = xaCrcxLoadXmmQ(a0, 5n, 4n, 506097522914230528n, 1084818905618843912n);
  const a2 = xaAsm(
    a1,
    movRr(9n, 2n),
    addRi(9n, 112n),
    movqXr(4n, 9n),
    pxorXx(0n, 0n),
    pshufbXx(4n, 0n),
    paddbXx(5n, 4n),
    movRi(9n, 2155905152n),
    movqXr(1n, 9n),
    pshufdXxi(1n, 1n, 0n),
    pxorXx(1n, 5n),
    movdqaXx(2n, 3n),
    pshufbXx(2n, 1n),
    pshufbXx(3n, 5n),
    pcmpgtbXx(0n, 1n),
    pandnXx(0n, 7n),
    pxorXx(3n, 0n),
    movdqaXx(4n, 2n)
  );
  const a3 = xaAsm(
    xaCrcxPclmul(xaCrcxPclmul(a2, 2n, 6n, 0n), 4n, 6n, 17n),
    pxorXx(3n, 2n),
    pxorXx(3n, 4n),
    label(5n),
    movdqaXx(4n, 3n)
  );
  const a4 = xaAsm(
    xaCrcxPclmul(xaR4xSseImm(a3, 115n, 3n, 4n, 8n), 3n, 6n, 16n),
    pxorXx(3n, 4n),
    movqXr(7n, 8n),
    movRi(9n, 5969371428n),
    movqXr(5n, 9n),
    movdqaXx(4n, 3n)
  );
  const a5 = xaAsm(
    xaCrcxPclmul(xaR4xSse2(xaR4xSseImm(a4, 115n, 3n, 4n, 4n), 219n, 3n, 7n), 3n, 5n, 0n),
    pxorXx(3n, 4n)
  );
  const a6 = xaCrcxLoadXmmQ(a5, 5n, 4n, 8439010881n, 7976584769n);
  const a7 = xaCrcxPclmul(xaR4xSse2(xaCrcxPclmul(xaR4xSse2(xaAsm(a6, movdqaXx(4n, 3n)), 219n, 3n, 7n), 3n, 5n, 0n), 219n, 3n, 7n), 3n, 5n, 16n);
  return xaAsm(a7, pxorXx(3n, 4n), movqRx(0n, 3n), shrRi(0n, 32n), xorRr(0n, 8n), ret());
}

/**
 * Emit the parallel 48..63 B 2-way SSE PCLMULQDQ path (`label 9`): folds block0 by k256 and block1 by k128
 * into block2 in one latency step, then jumps straight to `label 4` (`0 <= rem <= 15`).
 */
// local
function xaCrcxSse48Onto(acc: unknown): unknown {
  const a0 = xaAsm(
    acc,
    label(9n),
    movdquXm(0n, 6n, 0n),
    movdquXm(1n, 6n, 16n),
    movdquXm(3n, 6n, 32n),
    movqXr(4n, 0n),
    pxorXx(0n, 4n),
    addRi(6n, 48n),
    subRi(2n, 48n)
  );
  const a1 = xaCrcxLoadXmmQ(a0, 5n, 7n, 4057597354n, 5810447206n);
  const a2 = xaCrcxLoadXmmQ(a1, 6n, 7n, 6259578832n, 3433693342n);
  const a3 = xaCrcxPclmul(xaCrcxPclmul(xaAsm(a2, movdqaXx(4n, 0n)), 0n, 5n, 0n), 4n, 5n, 17n);
  const a4 = xaCrcxPclmul(xaCrcxPclmul(xaAsm(a3, movdqaXx(7n, 1n)), 1n, 6n, 0n), 7n, 6n, 17n);
  return xaAsm(a4, pxorXx(3n, 0n), pxorXx(3n, 4n), pxorXx(3n, 1n), pxorXx(3n, 7n), jmp(4n));
}

/**
 * Emit 256-bit AVX2+VPCLMULQDQ (`len >= 128`, gated on bit 2 of `rt_has_sse42`) and 128-bit SSE4.2+PCLMULQDQ
 * (`len >= 64`, gated on bit 1 of `rt_has_sse42`) Castagnoli CRC32C folding paths for `rt_crc32c_hw`.
 * Expects `rax` = zero-extended `~seed`, `rsi` = ptr, `rdx` = len, `r10` = `rt_has_sse42`; folds into `xmm3` and
 * reduces those 16 bytes via two `crc32q` instructions before falling into `.Lrt_crc32c_hw_1w`.
 */
export function xaRtCrc32cFastOnto(acc: unknown): unknown {
  const a0 = xaAsm(
    acc,
    cmpRi(2n, 64n),
    jcc("b", ".Lrt_crc32c_hw_1w"),
    movRrip(10n, "rt_has_sse42"),
    cmpRi(2n, 128n),
    jcc("b", ".Lrt_crc32c_hw_chk_sse"),
    testRi(10n, 4n),
    jcc("e", ".Lrt_crc32c_hw_chk_sse"),
    vmovdquYm(0n, 6n, 0n),
    vmovdquYm(1n, 6n, 32n),
    vmovdquYm(2n, 6n, 64n),
    vmovdquYm(3n, 6n, 96n)
  );
  const a1 = xaAsm(
    xaR4xVmovqXr(a0, 4n, 0n),
    vpxorYyy(0n, 0n, 4n),
    addRi(6n, 128n),
    subRi(2n, 128n),
    cmpRi(2n, 128n),
    jcc("b", ".Lrt_crc32c_vp_f64")
  );
  const a2 = xaAsm(xaCrcxLoadYmmBcast(a1, 5n, 6n, 1771228834n, 221995154n), label(".Lrt_crc32c_vp_lp"));
  const a3 = xaAsm(
    xaCrcxVfold2Mem(xaCrcxVfold2Mem(a2, 0n, 1n, 0n, 32n), 2n, 3n, 64n, 96n),
    addRi(6n, 128n),
    subRi(2n, 128n),
    cmpRi(2n, 128n),
    jcc("ae", ".Lrt_crc32c_vp_lp"),
    label(".Lrt_crc32c_vp_f64")
  );
  const a4 = xaCrcxLoadYmmBcast(a3, 5n, 6n, 1947135746n, 2655706616n);
  const a5 = xaCrcxVpclmul(xaCrcxVpclmul(xaCrcxVpclmul(xaCrcxVpclmul(a4, 1n, 4n, 0n, 5n, 0n), 1n, 0n, 0n, 5n, 17n), 1n, 6n, 1n, 5n, 0n), 1n, 1n, 1n, 5n, 17n);
  const a6 = xaAsm(a5, vpxorYyy(2n, 2n, 4n), vpxorYyy(2n, 2n, 0n), vpxorYyy(3n, 3n, 6n), vpxorYyy(3n, 3n, 1n));
  const a7 = xaCrcxLoadYmmBcast(a6, 5n, 6n, 5239383610n, 3125789326n);
  const a8 = xaAsm(
    xaCrcxVpclmul(xaCrcxVpclmul(a7, 1n, 4n, 2n, 5n, 0n), 1n, 2n, 2n, 5n, 17n),
    vpxorYyy(3n, 3n, 4n),
    vpxorYyy(3n, 3n, 2n),
    label(".Lrt_crc32c_vp_32"),
    cmpRi(2n, 32n),
    jcc("b", ".Lrt_crc32c_vp_16")
  );
  const a9 = xaAsm(
    xaCrcxVpxorYm(xaAsm(
      xaCrcxVpclmul(xaCrcxVpclmul(a8, 1n, 4n, 3n, 5n, 0n), 1n, 3n, 3n, 5n, 17n),
      vpxorYyy(3n, 3n, 4n)
    ), 3n, 3n, 6n, 0n),
    addRi(6n, 32n),
    subRi(2n, 32n),
    jmp(".Lrt_crc32c_vp_32"),
    label(".Lrt_crc32c_vp_16")
  );
  const a10 = xaR4xVex(a9, 3n, 0n, 1n, 0n, 57n, 3n, 0n, 1n);
  const a11 = xaR4xVex(xaR4xVmovqXr(xaAsm(xaR4xVmovqXr(xaAsm(a10, movRi(9n, 4060876286n)), 6n, 9n), movRi(9n, 5583670230n)), 7n, 9n), 1n, 0n, 0n, 6n, 108n, 6n, 7n, -1n);
  const a12 = xaCrcxVpclmul(xaCrcxVpclmul(a11, 0n, 4n, 3n, 6n, 0n), 0n, 3n, 3n, 6n, 17n);
  const a13 = xaAsm(
    xaR4xVex(xaR4xVex(a12, 1n, 0n, 0n, 3n, 239n, 3n, 4n, -1n), 1n, 0n, 0n, 3n, 239n, 3n, 0n, -1n),
    vzeroupper(),
    jmp(".Lrt_crc32c_hw_fin16"),
    label(".Lrt_crc32c_hw_chk_sse"),
    testRi(10n, 2n),
    jcc("e", ".Lrt_crc32c_hw_1w"),
    movdquXm(0n, 6n, 0n),
    movdquXm(1n, 6n, 16n),
    movdquXm(2n, 6n, 32n),
    movdquXm(3n, 6n, 48n),
    movqXr(4n, 0n),
    pxorXx(0n, 4n),
    addRi(6n, 64n),
    subRi(2n, 64n),
    cmpRi(2n, 64n),
    jcc("b", ".Lrt_crc32c_sse_f32")
  );
  const a14 = xaAsm(xaCrcxLoadXmmQ(a13, 5n, 6n, 1947135746n, 2655706616n), label(".Lrt_crc32c_sse_lp"));
  const a15 = xaCrcxSseFoldMem(xaCrcxSseFoldMem(xaCrcxSseFoldMem(xaCrcxSseFoldMem(a14, 0n, 5n, 0n), 1n, 5n, 16n), 2n, 5n, 32n), 3n, 5n, 48n);
  const a16 = xaCrcxLoadXmmQ(xaAsm(
    a15,
    addRi(6n, 64n),
    subRi(2n, 64n),
    cmpRi(2n, 64n),
    jcc("ae", ".Lrt_crc32c_sse_lp"),
    label(".Lrt_crc32c_sse_f32")
  ), 5n, 7n, 5239383610n, 3125789326n);
  const a17 = xaCrcxPclmul(xaCrcxPclmul(xaAsm(a16, movdqaXx(4n, 0n)), 0n, 5n, 0n), 4n, 5n, 17n);
  const a18 = xaCrcxPclmul(xaCrcxPclmul(xaAsm(a17, movdqaXx(7n, 1n)), 1n, 5n, 0n), 7n, 5n, 17n);
  const a19 = xaCrcxLoadXmmQ(xaAsm(a18, pxorXx(2n, 0n), pxorXx(2n, 4n), pxorXx(3n, 1n), pxorXx(3n, 7n)), 6n, 7n, 4060876286n, 5583670230n);
  const a20 = xaCrcxPclmul(xaCrcxPclmul(xaAsm(a19, movdqaXx(4n, 2n)), 2n, 6n, 0n), 4n, 6n, 17n);
  const a21 = xaAsm(a20, pxorXx(3n, 2n), pxorXx(3n, 4n), label(".Lrt_crc32c_hw_fin16"), movqRx(10n, 3n));
  const a22 = xaAsm(xaR4xSseImm(a21, 115n, 3n, 3n, 8n), movqRx(11n, 3n), xorRr(0n, 0n));
  return xaR4xRaw(a22, [242n, 73n, 15n, 56n, 241n, 194n, 242n, 73n, 15n, 56n, 241n, 195n]);
}

/**
 * Emit frameless `rt_crc32_ieee_hw(rdi=seed_u32, rsi=ptr, rdx=len, rcx=flags) -> rax=crc_u32` (`len >= 16`).
 * 16..47 B uses 16B PCLMULQDQ + pshufb tail; 48..63 B uses parallel 2-way fold; >= 64 B uses 4-way SSE64;
 * >= 128 B uses 256-bit AVX2 VPCLMULQDQ (128 B/iter + tree-fold + vzeroupper) when bit 4 of `flags` is set.
 */
export function xaX64Crc32IeeeIr(): unknown {
  const a0 = xaAsm(
    null,
    label("rt_crc32_ieee_hw"),
    movRr32(0n, 7n),
    movRi(8n, 4294967295n),
    xorRr(0n, 8n),
    cmpRi(2n, 128n),
    jcc("ae", 1n),
    cmpRi(2n, 64n),
    jcc("ae", 6n),
    cmpRi(2n, 48n),
    jcc("ae", 9n),
    movdquXm(3n, 6n, 0n),
    movqXr(4n, 0n),
    pxorXx(3n, 4n),
    addRi(6n, 16n),
    subRi(2n, 16n)
  );
  const __th_1 = xaCrcxLoadXmmQ(a0, 6n, 7n, 6259578832n, 3433693342n);
  const __th_2 = xaCrcxTailBarrettOnto(__th_1);
  const __th_3 = xaCrcxSse48Onto(__th_2);
  const __th_4 = xaCrcxSse64Onto(__th_3);
  const __th_5 = xaCrcxVpclmulOnto(__th_4);
  return reverse(__th_5);
}

