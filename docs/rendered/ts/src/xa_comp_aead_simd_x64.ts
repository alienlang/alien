// [Alien pure view (ts) | 140 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
function al_div(a: any, b: any): any { // integers (BigInt): floored division (rounds toward -infinity); f64: true division; mixing is an error
  if (typeof a === "bigint" && typeof b === "bigint") {
    if (b === 0n) throw new Error("division by zero");
    const q = a / b; return (a % b !== 0n && (a < 0n) !== (b < 0n)) ? q - 1n : q;
  }
  if (typeof a === "number" && typeof b === "number") return a / b;
  throw new TypeError("Cannot mix integer and float operands");
}
function al_mod(a: any, b: any): any { // integer floored modulo: result has the sign of b
  if (typeof a !== "bigint" || typeof b !== "bigint") throw new TypeError("mod expects integer operands");
  if (b === 0n) throw new Error("division by zero");
  const m = a % b;
  return (m !== 0n && (m < 0n) !== (b < 0n)) ? m + b : m;
}

// local
function xaSimdBytesLoop(bs: unknown, acc: unknown): unknown {
  if ((bs === null)) {
    return bytesConcat(reverse(acc));
  } else {
    return xaSimdBytesLoop(tail(bs), cons(bytesByte(head(bs)), acc));
  }
}

// local
function xaSimdEmit(acc: unknown, bs: unknown): unknown {
  return xaAsm(acc, ascii(xaSimdBytesLoop(bs, null)));
}

// local
function xaSimdLeLoop(v: unknown, n: unknown, acc: unknown): unknown {
  if ((n === 0n)) {
    return reverse(acc);
  } else {
    return xaSimdLeLoop((v >> 8n), (n - 1n), cons((v & 255n), acc));
  }
}

// local
function xaSimdLe(v: unknown, n: unknown): unknown {
  return xaSimdLeLoop(v, n, null);
}

// local
function xaSimdModrm(reg: unknown, rm: unknown): unknown {
  return (192n + (al_mod(reg, 8n) * 8n) + al_mod(rm, 8n));
}

// local
function xaSimdMemopn(reg: unknown, base: unknown, disp: unknown, sc: unknown): unknown {
  const r = al_mod(reg, 8n);
  const b = al_mod(base, 8n);
  const sib = ((b === 4n) ? [36n] : null);
  const sd = al_div(disp, sc);
  if (((disp === 0n) && (!(b === 5n)))) {
    return cons(((r * 8n) + b), sib);
  } else if ((((sd * sc) === disp) && (sd >= -128n) && (sd <= 127n))) {
    return cons((64n + (r * 8n) + b), append(sib, [(sd & 255n)]));
  } else {
    return cons((128n + (r * 8n) + b), append(sib, xaSimdLe(disp, 4n)));
  }
}

// local
function xaSimdMemop(reg: unknown, base: unknown, disp: unknown): unknown {
  return xaSimdMemopn(reg, base, disp, 1n);
}

// local
function xaSimdRex(reg: unknown, rm: unknown): unknown {
  return (64n + ((reg >= 8n) ? 4n : 0n) + ((rm >= 8n) ? 1n : 0n));
}

// local
function xaSimdGm(acc: unknown, opcs: unknown, reg: unknown, base: unknown, disp: unknown, tail_2: unknown): unknown {
  const rx = (72n + ((reg >= 8n) ? 4n : 0n) + ((base >= 8n) ? 1n : 0n));
  return xaSimdEmit(acc, cons(rx, append(opcs, append(xaSimdMemop(reg, base, disp), tail_2))));
}

// local
function xaSimdLdq(acc: unknown, r: unknown, base: unknown, disp: unknown): unknown {
  return xaSimdGm(acc, [139n], r, base, disp, null);
}

// local
function xaSimdStq(acc: unknown, base: unknown, disp: unknown, r: unknown): unknown {
  return xaSimdGm(acc, [137n], r, base, disp, null);
}

// local
function xaSimdAddqM(acc: unknown, r: unknown, base: unknown, disp: unknown): unknown {
  return xaSimdGm(acc, [3n], r, base, disp, null);
}

// local
function xaSimdAdcqM(acc: unknown, r: unknown, base: unknown, disp: unknown): unknown {
  return xaSimdGm(acc, [19n], r, base, disp, null);
}

// local
function xaSimdXorqM(acc: unknown, r: unknown, base: unknown, disp: unknown): unknown {
  return xaSimdGm(acc, [51n], r, base, disp, null);
}

// local
function xaSimdImulqM(acc: unknown, r: unknown, base: unknown, disp: unknown): unknown {
  return xaSimdGm(acc, [15n, 175n], r, base, disp, null);
}

// local
function xaSimdAdcRi8(acc: unknown, r: unknown, imm: unknown): unknown {
  return xaSimdEmit(acc, [(72n + ((r >= 8n) ? 1n : 0n)), 131n, (208n + al_mod(r, 8n)), (imm & 255n)]);
}

// local
function xaSimdStoreU32s(acc: unknown, tmp: unknown, off: unknown, ws: unknown): unknown {
  if ((ws === null)) {
    return acc;
  } else {
    return xaSimdStoreU32s(xaAsm(acc, movRi(tmp, head(ws)), movMr32(4n, off, tmp)), tmp, (off + 4n), tail(ws));
  }
}

/** EVEX prefix bytes (62 P0 P1 P2, unmasked, no broadcast) for vector length `ll` (0 xmm, 1 ymm, 2 zmm). */
// local
function xaSimdEvp(ll: unknown, pp: unknown, mm: unknown, w: unknown, v: unknown, reg: unknown, rm: unknown, mem: unknown): unknown {
  return [
    98n,
    ((((reg & 8n) === 0n) ? 128n : 0n) + ((al_truthy(mem) || (rm < 16n)) ? 64n : 0n) + (((rm & 8n) === 0n) ? 32n : 0n) + ((reg < 16n) ? 16n : 0n) + mm),
    ((w * 128n) + ((15n - (v & 15n)) * 8n) + 4n + pp),
    ((ll * 32n) + ((v < 16n) ? 8n : 0n))
  ];
}

// local
function xaSimdEv(acc: unknown, ll: unknown, pp: unknown, mm: unknown, w: unknown, v: unknown, opc: unknown, reg: unknown, rm: unknown, imm: unknown): unknown {
  return xaSimdEmit(acc, append(
    xaSimdEvp(ll, pp, mm, w, v, reg, rm, null),
    cons(opc, cons(xaSimdModrm(reg, rm), ((imm < 0n) ? null : [imm])))
  ));
}

// local
function xaSimdEvm(acc: unknown, ll: unknown, pp: unknown, mm: unknown, w: unknown, v: unknown, opc: unknown, reg: unknown, base: unknown, disp: unknown, n: unknown, imm: unknown): unknown {
  return xaSimdEmit(acc, append(
    xaSimdEvp(ll, pp, mm, w, v, reg, base, true),
    cons(opc, append(xaSimdMemopn(reg, base, disp, n), ((imm < 0n) ? null : [imm])))
  ));
}

/** ZMM (512-bit) EVEX helpers. */
// local
function xaSimdZ3(acc: unknown, mm: unknown, w: unknown, opc: unknown, dst: unknown, a: unknown, b: unknown, imm: unknown): unknown {
  return xaSimdEv(acc, 2n, 1n, mm, w, a, opc, dst, b, imm);
}

// local
function xaSimdZld(acc: unknown, z: unknown, base: unknown, disp: unknown): unknown {
  return xaSimdEvm(acc, 2n, 2n, 1n, 1n, 0n, 111n, z, base, disp, 64n, -1n);
}

// local
function xaSimdZst(acc: unknown, base: unknown, disp: unknown, z: unknown): unknown {
  return xaSimdEvm(acc, 2n, 2n, 1n, 1n, 0n, 127n, z, base, disp, 64n, -1n);
}

// local
function xaSimdZxor(acc: unknown, dst: unknown, a: unknown, b: unknown): unknown {
  return xaSimdZ3(acc, 1n, 0n, 239n, dst, a, b, -1n);
}

// local
function xaSimdZxorm(acc: unknown, dst: unknown, a: unknown, base: unknown, disp: unknown): unknown {
  return xaSimdEvm(acc, 2n, 1n, 1n, 0n, a, 239n, dst, base, disp, 64n, -1n);
}

// local
function xaSimdZaddd(acc: unknown, dst: unknown, a: unknown, b: unknown): unknown {
  return xaSimdZ3(acc, 1n, 0n, 254n, dst, a, b, -1n);
}

// local
function xaSimdZprold(acc: unknown, dst: unknown, src: unknown, imm: unknown): unknown {
  return xaSimdEv(acc, 2n, 1n, 1n, 0n, dst, 114n, 1n, src, imm);
}

// local
function xaSimdZpshufd(acc: unknown, dst: unknown, src: unknown, imm: unknown): unknown {
  return xaSimdEv(acc, 2n, 1n, 1n, 0n, 0n, 112n, dst, src, imm);
}

// local
function xaSimdZshuf64(acc: unknown, dst: unknown, a: unknown, b: unknown, imm: unknown): unknown {
  return xaSimdZ3(acc, 3n, 1n, 67n, dst, a, b, imm);
}

// local
function xaSimdZbcast(acc: unknown, z: unknown, base: unknown, disp: unknown): unknown {
  return xaSimdEvm(acc, 2n, 1n, 2n, 0n, 0n, 90n, z, base, disp, 16n, -1n);
}

// local
function xaSimdZclmul(acc: unknown, dst: unknown, a: unknown, b: unknown, imm: unknown): unknown {
  return xaSimdZ3(acc, 3n, 0n, 68n, dst, a, b, imm);
}

// local
function xaSimdZtern(acc: unknown, dst: unknown, a: unknown, b: unknown, imm: unknown): unknown {
  return xaSimdZ3(acc, 3n, 1n, 37n, dst, a, b, imm);
}

// local
function xaSimdZslldq(acc: unknown, dst: unknown, src: unknown, imm: unknown): unknown {
  return xaSimdEv(acc, 2n, 1n, 1n, 0n, dst, 115n, 7n, src, imm);
}

// local
function xaSimdZsrldq(acc: unknown, dst: unknown, src: unknown, imm: unknown): unknown {
  return xaSimdEv(acc, 2n, 1n, 1n, 0n, dst, 115n, 3n, src, imm);
}

// local
function xaSimdXxor(acc: unknown, dst: unknown, a: unknown, b: unknown): unknown {
  return xaSimdEv(acc, 0n, 1n, 1n, 0n, a, 239n, dst, b, -1n);
}

// local
function xaSimdZaesenc(acc: unknown, dst: unknown, a: unknown, b: unknown, last: unknown): unknown {
  return xaSimdZ3(acc, 2n, 0n, (al_truthy(last) ? 221n : 220n), dst, a, b, -1n);
}

// local
function xaSimdP5Unpckl(acc: unknown, dst: unknown, a: unknown, b: unknown): unknown {
  return xaSimdEv(acc, 2n, 1n, 1n, 1n, a, 108n, dst, b, -1n);
}

// local
function xaSimdP5Unpckh(acc: unknown, dst: unknown, a: unknown, b: unknown): unknown {
  return xaSimdEv(acc, 2n, 1n, 1n, 1n, a, 109n, dst, b, -1n);
}

// local
function xaSimdP5Mulq(acc: unknown, ll: unknown, dst: unknown, a: unknown, b: unknown): unknown {
  return xaSimdEv(acc, ll, 1n, 1n, 1n, a, 244n, dst, b, -1n);
}

// local
function xaSimdP5Addq(acc: unknown, ll: unknown, dst: unknown, a: unknown, b: unknown): unknown {
  return xaSimdEv(acc, ll, 1n, 1n, 1n, a, 212n, dst, b, -1n);
}

// local
function xaSimdP5Andq(acc: unknown, ll: unknown, dst: unknown, a: unknown, b: unknown): unknown {
  return xaSimdEv(acc, ll, 1n, 1n, 1n, a, 219n, dst, b, -1n);
}

// local
function xaSimdP5Orq(acc: unknown, ll: unknown, dst: unknown, a: unknown, b: unknown): unknown {
  return xaSimdEv(acc, ll, 1n, 1n, 1n, a, 235n, dst, b, -1n);
}

// local
function xaSimdP5Srlq(acc: unknown, ll: unknown, dst: unknown, src: unknown, imm: unknown): unknown {
  return xaSimdEv(acc, ll, 1n, 1n, 1n, dst, 115n, 2n, src, imm);
}

// local
function xaSimdP5Sllq(acc: unknown, ll: unknown, dst: unknown, src: unknown, imm: unknown): unknown {
  return xaSimdEv(acc, ll, 1n, 1n, 1n, dst, 115n, 6n, src, imm);
}

// local
function xaSimdXld64(acc: unknown, x: unknown, base: unknown, disp: unknown): unknown {
  return xaSimdEvm(acc, 0n, 2n, 1n, 1n, 0n, 111n, x, base, disp, 16n, -1n);
}

// local
function xaSimdXst64(acc: unknown, base: unknown, disp: unknown, x: unknown): unknown {
  return xaSimdEvm(acc, 0n, 2n, 1n, 1n, 0n, 127n, x, base, disp, 16n, -1n);
}

/** YMM/XMM EVEX helpers (for 4-word AVX-512VL SHA-512). */
// local
function xaSimdYld64(acc: unknown, y: unknown, base: unknown, disp: unknown): unknown {
  return xaSimdEvm(acc, 1n, 2n, 1n, 1n, 0n, 111n, y, base, disp, 32n, -1n);
}

// local
function xaSimdYst64(acc: unknown, base: unknown, disp: unknown, y: unknown): unknown {
  return xaSimdEvm(acc, 1n, 2n, 1n, 1n, 0n, 127n, y, base, disp, 32n, -1n);
}

// local
function xaSimdYpshufb(acc: unknown, dst: unknown, a: unknown, b: unknown): unknown {
  return xaSimdEv(acc, 1n, 1n, 2n, 0n, a, 0n, dst, b, -1n);
}

// local
function xaSimdYpaddq(acc: unknown, dst: unknown, a: unknown, b: unknown): unknown {
  return xaSimdEv(acc, 1n, 1n, 1n, 1n, a, 212n, dst, b, -1n);
}

// local
function xaSimdYpaddqm(acc: unknown, dst: unknown, a: unknown, base: unknown, disp: unknown): unknown {
  return xaSimdEvm(acc, 1n, 1n, 1n, 1n, a, 212n, dst, base, disp, 32n, -1n);
}

// local
function xaSimdXpaddq(acc: unknown, dst: unknown, a: unknown, b: unknown): unknown {
  return xaSimdEv(acc, 0n, 1n, 1n, 1n, a, 212n, dst, b, -1n);
}

// local
function xaSimdYprorq(acc: unknown, ll: unknown, dst: unknown, src: unknown, imm: unknown): unknown {
  return xaSimdEv(acc, ll, 1n, 1n, 1n, dst, 114n, 0n, src, imm);
}

// local
function xaSimdYsrlq(acc: unknown, ll: unknown, dst: unknown, src: unknown, imm: unknown): unknown {
  return xaSimdEv(acc, ll, 1n, 1n, 1n, dst, 115n, 2n, src, imm);
}

// local
function xaSimdYtern(acc: unknown, ll: unknown, dst: unknown, a: unknown, b: unknown, imm: unknown): unknown {
  return xaSimdEv(acc, ll, 1n, 3n, 1n, a, 37n, dst, b, imm);
}

// local
function xaSimdYalignq(acc: unknown, dst: unknown, a: unknown, b: unknown, imm: unknown): unknown {
  return xaSimdEv(acc, 1n, 1n, 3n, 1n, a, 3n, dst, b, imm);
}

// local
function xaSimdYext128(acc: unknown, dst: unknown, src: unknown, imm: unknown): unknown {
  return xaSimdEv(acc, 1n, 1n, 3n, 1n, 0n, 57n, src, dst, imm);
}

// local
function xaSimdYins128(acc: unknown, dst: unknown, a: unknown, b: unknown, imm: unknown): unknown {
  return xaSimdEv(acc, 1n, 1n, 3n, 1n, a, 56n, dst, b, imm);
}

/** Legacy SSE AES-NI / PCLMULQDQ / BMI1 / BMI2 helpers. */
// local
function xaSimdSse2(acc: unknown, opc2: unknown, dst: unknown, src: unknown): unknown {
  const rx = xaSimdRex(dst, src);
  return xaSimdEmit(acc, append(((rx === 64n) ? [102n, 15n] : [102n, rx, 15n]), [opc2, xaSimdModrm(dst, src)]));
}

// local
function xaSimdSse38(acc: unknown, opc3: unknown, dst: unknown, src: unknown): unknown {
  const rx = xaSimdRex(dst, src);
  return xaSimdEmit(acc, append(((rx === 64n) ? [102n, 15n, 56n] : [102n, rx, 15n, 56n]), [opc3, xaSimdModrm(dst, src)]));
}

// local
function xaSimdSse3a(acc: unknown, opc3: unknown, dst: unknown, src: unknown, imm: unknown): unknown {
  const rx = xaSimdRex(dst, src);
  return xaSimdEmit(acc, append(((rx === 64n) ? [102n, 15n, 58n] : [102n, rx, 15n, 58n]), [opc3, xaSimdModrm(dst, src), imm]));
}

// local
function xaSimdAesenc(acc: unknown, dst: unknown, src: unknown): unknown {
  return xaSimdSse38(acc, 220n, dst, src);
}

// local
function xaSimdAesenclast(acc: unknown, dst: unknown, src: unknown): unknown {
  return xaSimdSse38(acc, 221n, dst, src);
}

// local
function xaSimdAeskeygen(acc: unknown, dst: unknown, src: unknown, imm: unknown): unknown {
  return xaSimdSse3a(acc, 223n, dst, src, imm);
}

// local
function xaSimdPclmul(acc: unknown, dst: unknown, src: unknown, imm: unknown): unknown {
  return xaSimdSse3a(acc, 68n, dst, src, imm);
}

// local
function xaSimdPslldq(acc: unknown, dst: unknown, imm: unknown): unknown {
  const rx = xaSimdRex(0n, dst);
  return xaSimdEmit(acc, append(((rx === 64n) ? [102n, 15n] : [102n, rx, 15n]), [115n, xaSimdModrm(7n, dst), imm]));
}

// local
function xaSimdPand(acc: unknown, dst: unknown, src: unknown): unknown {
  return xaSimdSse2(acc, 219n, dst, src);
}

// local
function xaSimdPor(acc: unknown, dst: unknown, src: unknown): unknown {
  return xaSimdSse2(acc, 235n, dst, src);
}

// local
function xaSimdPunpcklqdq(acc: unknown, dst: unknown, src: unknown): unknown {
  return xaSimdSse2(acc, 108n, dst, src);
}

// local
function xaSimdPaddd(acc: unknown, dst: unknown, src: unknown): unknown {
  return xaSimdSse2(acc, 254n, dst, src);
}

// local
function xaSimdRorx(acc: unknown, dst: unknown, src: unknown, imm: unknown): unknown {
  return xaSimdEmit(acc, [
    196n,
    (((dst >= 8n) ? 0n : 128n) + 64n + ((src >= 8n) ? 0n : 32n) + 3n),
    251n,
    240n,
    xaSimdModrm(dst, src),
    imm
  ]);
}

// local
function xaSimdAndn(acc: unknown, dst: unknown, a: unknown, b: unknown): unknown {
  return xaSimdEmit(acc, [
    196n,
    (((dst >= 8n) ? 0n : 128n) + 64n + ((b >= 8n) ? 0n : 32n) + 2n),
    (128n + ((15n - a) * 8n)),
    242n,
    xaSimdModrm(dst, b)
  ]);
}

// local
function xaSimdMulx(acc: unknown, hi: unknown, lo: unknown, src: unknown): unknown {
  return xaSimdEmit(acc, [
    196n,
    (((hi >= 8n) ? 0n : 128n) + 64n + ((src >= 8n) ? 0n : 32n) + 2n),
    (128n + ((15n - lo) * 8n) + 3n),
    246n,
    xaSimdModrm(hi, src)
  ]);
}

// local
function xaSimdMulxM(acc: unknown, hi: unknown, lo: unknown, base: unknown, disp: unknown): unknown {
  return xaSimdEmit(acc, cons(
    196n,
    cons(
      (((hi >= 8n) ? 0n : 128n) + 64n + ((base >= 8n) ? 0n : 32n) + 2n),
      cons((128n + ((15n - lo) * 8n) + 3n), cons(246n, xaSimdMemop(hi, base, disp)))
    )
  ));
}

// local
function xaSimdVzeroall(acc: unknown): unknown {
  return xaSimdEmit(acc, [197n, 252n, 119n]);
}

// local
function xaSimdVzeroupper(acc: unknown): unknown {
  return xaSimdEmit(acc, [197n, 248n, 119n]);
}

// local
function xaSimdZeroHiZmms(acc: unknown, i: unknown, end: unknown): unknown {
  if ((i > end)) {
    return acc;
  } else {
    return xaSimdZeroHiZmms(xaSimdZxor(acc, i, i, i), (i + 1n), end);
  }
}

// local
function xaSimdWipe64(acc: unknown, off: unknown, n: unknown): unknown {
  if ((n === 0n)) {
    return acc;
  } else {
    return xaSimdWipe64(xaSimdZst(acc, 4n, off, 0n), (off + 64n), (n - 1n));
  }
}

// local
function xaSimdWipe16(acc: unknown, off: unknown, n: unknown): unknown {
  if ((n === 0n)) {
    return acc;
  } else {
    return xaSimdWipe16(xaAsm(acc, movdquMx(4n, off, 1n)), (off + 16n), (n - 1n));
  }
}

// local
function xaSimdZeroXmms(acc: unknown, i: unknown): unknown {
  if ((i > 15n)) {
    return acc;
  } else {
    return xaSimdZeroXmms(xaAsm(acc, pxorXx(i, i)), (i + 1n));
  }
}

/** Accumulate 5-term Poly1305 dot product into `dst` (clobbers 29). */
// local
function xaSimdP5Dot(acc: unknown, ll: unknown, dst: unknown, b0: unknown, b1: unknown, b2: unknown, b3: unknown, b4: unknown): unknown {
  const a0 = xaSimdP5Mulq(acc, ll, dst, 0n, b0);
  const a1 = xaSimdP5Addq(xaSimdP5Mulq(a0, ll, 29n, 1n, b1), ll, dst, dst, 29n);
  const a2 = xaSimdP5Addq(xaSimdP5Mulq(a1, ll, 29n, 2n, b2), ll, dst, dst, 29n);
  const a3 = xaSimdP5Addq(xaSimdP5Mulq(a2, ll, 29n, 3n, b3), ll, dst, dst, 29n);
  return xaSimdP5Addq(xaSimdP5Mulq(a3, ll, 29n, 4n, b4), ll, dst, dst, 29n);
}

/**
 * Multiply 5-limb radix-2^26 H (regs 0..4) by R (regs 5..9) and S=5*R[1..4] (regs 10..13), mask 0x3FFFFFF in 14.
 * Works identically at ll=0 (scalar XMM r^k setup) and ll=2 (8-way ZMM bulk). Clobbers 24..29.
 */
// local
function xaSimdP5Mul(acc: unknown, ll: unknown): unknown {
  const a0 = xaSimdP5Dot(acc, ll, 24n, 5n, 13n, 12n, 11n, 10n);
  const a1 = xaSimdP5Dot(a0, ll, 25n, 6n, 5n, 13n, 12n, 11n);
  const a2 = xaSimdP5Dot(a1, ll, 26n, 7n, 6n, 5n, 13n, 12n);
  const a3 = xaSimdP5Dot(a2, ll, 27n, 8n, 7n, 6n, 5n, 13n);
  const a4 = xaSimdP5Dot(a3, ll, 28n, 9n, 8n, 7n, 6n, 5n);
  const a5 = xaSimdP5Addq(xaSimdP5Andq(xaSimdP5Srlq(a4, ll, 29n, 24n, 26n), ll, 0n, 24n, 14n), ll, 25n, 25n, 29n);
  const a6 = xaSimdP5Addq(xaSimdP5Andq(xaSimdP5Srlq(a5, ll, 29n, 25n, 26n), ll, 1n, 25n, 14n), ll, 26n, 26n, 29n);
  const a7 = xaSimdP5Addq(xaSimdP5Andq(xaSimdP5Srlq(a6, ll, 29n, 26n, 26n), ll, 2n, 26n, 14n), ll, 27n, 27n, 29n);
  const a8 = xaSimdP5Addq(xaSimdP5Andq(xaSimdP5Srlq(a7, ll, 29n, 27n, 26n), ll, 3n, 27n, 14n), ll, 28n, 28n, 29n);
  const a9 = xaSimdP5Addq(xaSimdP5Andq(xaSimdP5Srlq(a8, ll, 29n, 28n, 26n), ll, 4n, 28n, 14n), ll, 0n, 0n, 29n);
  const a10 = xaSimdP5Addq(xaSimdP5Sllq(a9, ll, 29n, 29n, 2n), ll, 0n, 0n, 29n);
  return xaSimdP5Addq(xaSimdP5Andq(xaSimdP5Srlq(a10, ll, 29n, 0n, 26n), ll, 0n, 0n, 14n), ll, 1n, 1n, 29n);
}

/**
 * Unpack 8 x 16-byte ciphertext blocks at [rcx + 0..127] (advancing rcx += 128) in lane order (0,4,1,5,2,6,3,7)
 * and add them (+2^128 pad bit in zmm15) into ZMM limbs 0..4 (clobbers 24, 25, 29, 30).
 */
// local
function xaSimdP5Addchunk(acc: unknown): unknown {
  const a0 = xaSimdP5Unpckh(xaSimdP5Unpckl(xaSimdZld(xaSimdZld(acc, 24n, 1n, 0n), 25n, 1n, 64n), 29n, 24n, 25n), 30n, 24n, 25n);
  const a1 = xaSimdP5Addq(xaSimdP5Andq(a0, 2n, 24n, 29n, 14n), 2n, 0n, 0n, 24n);
  const a2 = xaSimdP5Addq(xaSimdP5Andq(xaSimdP5Srlq(a1, 2n, 24n, 29n, 26n), 2n, 24n, 24n, 14n), 2n, 1n, 1n, 24n);
  const a3 = xaSimdP5Addq(xaSimdP5Andq(xaSimdP5Orq(xaSimdP5Sllq(xaSimdP5Srlq(a2, 2n, 24n, 29n, 52n), 2n, 25n, 30n, 12n), 2n, 24n, 24n, 25n), 2n, 24n, 24n, 14n), 2n, 2n, 2n, 24n);
  const a4 = xaSimdP5Addq(xaSimdP5Andq(xaSimdP5Srlq(a3, 2n, 24n, 30n, 14n), 2n, 24n, 24n, 14n), 2n, 3n, 3n, 24n);
  const a5 = xaSimdP5Addq(xaSimdP5Orq(xaSimdP5Srlq(a4, 2n, 24n, 30n, 40n), 2n, 24n, 24n, 15n), 2n, 4n, 4n, 24n);
  return xaAsm(a5, addRi(1n, 128n));
}

/** Store low 64 bits of xmm(li) (li=0..4) into lane `ln` of R_comb ([rsp+1536+64*li+8*ln]) and 5x into S_comb (li>=1). */
// local
function xaSimdP5Stlane(acc: unknown, li: unknown, ln: unknown): unknown {
  if ((li > 4n)) {
    return acc;
  } else {
    const a0 = xaAsm(
      xaSimdXst64(acc, 4n, 2720n, li),
      movRm(0n, 4n, 2720n),
      movMr(4n, (1536n + (64n * li) + (8n * ln)), 0n)
    );
    const a1 = (
      (li > 0n)
        ? xaAsm(
          a0,
          movRr(8n, 0n),
          shlRi(8n, 2n),
          addRr(8n, 0n),
          movMr(4n, (1856n + (64n * (li - 1n)) + (8n * ln)), 8n)
        )
        : a0
    );
    return xaSimdP5Stlane(a1, (li + 1n), ln);
  }
}

/** Precompute r^1..r^8 into R_comb/S_comb (lanes 7,5,3,1,6,4,2,0 for k=1..8) and broadcast r^8 into R8/S8. */
// local
function xaSimdP5Pows(acc: unknown, lanes: unknown): unknown {
  const ln = head(lanes);
  const a0 = xaSimdP5Stlane(acc, 0n, ln);
  if ((tail(lanes) === null)) {
    const b0 = xaSimdP5BcastR8(a0, 0n);
    const b1 = xaSimdP5BcastS8(b0, 1n);
    return b1;
  } else {
    return xaSimdP5Pows(xaSimdP5Mul(a0, 0n), tail(lanes));
  }
}

// local
function xaSimdP5BcastR8(acc: unknown, li: unknown): unknown {
  if ((li > 4n)) {
    return acc;
  } else {
    const a0 = xaAsm(xaSimdXst64(acc, 4n, 2720n, li), movRm(0n, 4n, 2720n), movMr(4n, 2728n, 0n));
    const a1 = xaSimdZst(xaSimdZbcast(a0, 24n, 4n, 2720n), 4n, (2112n + (64n * li)), 24n);
    return xaSimdP5BcastR8(a1, (li + 1n));
  }
}

// local
function xaSimdP5BcastS8(acc: unknown, li: unknown): unknown {
  if ((li > 4n)) {
    return acc;
  } else {
    const a0 = xaAsm(
      xaSimdXst64(acc, 4n, 2720n, li),
      movRm(0n, 4n, 2720n),
      movRr(8n, 0n),
      shlRi(8n, 2n),
      addRr(8n, 0n),
      movMr(4n, 2720n, 8n),
      movMr(4n, 2728n, 8n)
    );
    const a1 = xaSimdZst(xaSimdZbcast(a0, 24n, 4n, 2720n), 4n, (2432n + (64n * (li - 1n))), 24n);
    return xaSimdP5BcastS8(a1, (li + 1n));
  }
}

/** Initialize 8-way Poly1305 tables (R_comb, S_comb, R8, S8) + constants M26/PAD24, unpack scalar h_aad into H lane 0. */
// local
function xaSimdP5Init(acc: unknown): unknown {
  const a0 = xaSimdXld64(xaAsm(
    acc,
    movRi(10n, 67108863n),
    movRr(0n, 11n),
    andRr(0n, 10n),
    movMr(4n, 1168n, 0n),
    movRr(0n, 11n),
    shrRi(0n, 26n),
    andRr(0n, 10n),
    movMr(4n, 1176n, 0n),
    movRm(8n, 4n, 1064n),
    movRr(0n, 11n),
    shrRi(0n, 52n),
    movRr(9n, 8n),
    shlRi(9n, 12n),
    orRr(0n, 9n),
    andRr(0n, 10n),
    movMr(4n, 1184n, 0n),
    movRr(0n, 8n),
    shrRi(0n, 14n),
    andRr(0n, 10n),
    movMr(4n, 1192n, 0n),
    movRr(0n, 8n),
    shrRi(0n, 40n),
    movMr(4n, 1200n, 0n),
    movMr(4n, 2688n, 10n),
    movMr(4n, 2696n, 10n),
    movRi(0n, 16777216n),
    movMr(4n, 2704n, 0n),
    movMr(4n, 2712n, 0n)
  ), 14n, 4n, 2688n);
  const a1 = xaSimdP5LdR1(a0, 0n);
  const a2 = xaSimdP5Pows(a1, [7n, 5n, 3n, 1n, 6n, 4n, 2n, 0n]);
  const a3 = xaSimdWipe64(xaSimdZxor(a2, 0n, 0n, 0n), 1216n, 5n);
  const a4 = xaAsm(
    a3,
    movRi(10n, 67108863n),
    movRr(0n, 14n),
    andRr(0n, 10n),
    movMr(4n, 1216n, 0n),
    movRr(0n, 14n),
    shrRi(0n, 26n),
    andRr(0n, 10n),
    movMr(4n, 1280n, 0n),
    movRr(0n, 14n),
    shrRi(0n, 52n),
    movRr(9n, 3n),
    shlRi(9n, 12n),
    orRr(0n, 9n),
    andRr(0n, 10n),
    movMr(4n, 1344n, 0n),
    movRr(0n, 3n),
    shrRi(0n, 14n),
    andRr(0n, 10n),
    movMr(4n, 1408n, 0n),
    movRr(0n, 3n),
    shrRi(0n, 40n),
    movRr(9n, 5n),
    shlRi(9n, 24n),
    orRr(0n, 9n),
    movMr(4n, 1472n, 0n)
  );
  return a4;
}

// local
function xaSimdP5LdR1(acc: unknown, li: unknown): unknown {
  if ((li > 4n)) {
    return acc;
  } else {
    const a0 = xaSimdXld64(xaSimdXld64(xaAsm(
      acc,
      movRm(0n, 4n, (1168n + (8n * li))),
      movMr(4n, 2720n, 0n),
      xorRr(8n, 8n),
      movMr(4n, 2728n, 8n)
    ), li, 4n, 2720n), (li + 5n), 4n, 2720n);
    const a1 = (
      (li > 0n)
        ? xaSimdP5Addq(xaSimdP5Sllq(a0, 0n, (li + 9n), li, 2n), 0n, (li + 9n), (li + 9n), li)
        : a0
    );
    return xaSimdP5LdR1(a1, (li + 1n));
  }
}

/** Load ZMM Poly1305 state (H in 0..4, R in 5..9, S in 10..13, M26 in 14, PAD24 in 15) from stack offsets `roff`/`soff`. */
// local
function xaSimdP5LoadState(acc: unknown, roff: unknown, soff: unknown): unknown {
  const a0 = xaSimdZld(xaSimdZld(xaSimdZld(xaSimdZld(xaSimdZld(acc, 0n, 4n, 1216n), 1n, 4n, 1280n), 2n, 4n, 1344n), 3n, 4n, 1408n), 4n, 4n, 1472n);
  const a1 = xaSimdZld(xaSimdZld(xaSimdZld(xaSimdZld(xaSimdZld(a0, 5n, 4n, roff), 6n, 4n, (roff + 64n)), 7n, 4n, (roff + 128n)), 8n, 4n, (roff + 192n)), 9n, 4n, (roff + 256n));
  const a2 = xaSimdZld(xaSimdZld(xaSimdZld(xaSimdZld(a1, 10n, 4n, soff), 11n, 4n, (soff + 64n)), 12n, 4n, (soff + 128n)), 13n, 4n, (soff + 192n));
  return xaSimdZbcast(xaSimdZbcast(a2, 14n, 4n, 2688n), 15n, 4n, 2704n);
}

// local
function xaSimdP5StoreH(acc: unknown): unknown {
  return xaSimdZst(xaSimdZst(xaSimdZst(xaSimdZst(xaSimdZst(acc, 4n, 1216n, 0n), 4n, 1280n, 1n), 4n, 1344n, 2n), 4n, 1408n, 3n), 4n, 1472n, 4n);
}

/** Run `cnt` iterations of `H = mul5(H, R8) + chunk` (each chunk = 128 B). */
// local
function xaSimdP5Steps(acc: unknown, cnt: unknown): unknown {
  if ((cnt === 0n)) {
    return acc;
  } else {
    return xaSimdP5Steps(xaSimdP5Addchunk(xaSimdP5Mul(acc, 2n)), (cnt - 1n));
  }
}

/** Horizontally sum all 8 qwords of zmm(li) (li=0..4) and store low 64 bits to [rsp + 1168 + 8*li] (uses 24). */
// local
function xaSimdP5Hsum(acc: unknown, li: unknown): unknown {
  if ((li > 4n)) {
    return acc;
  } else {
    const a0 = xaSimdP5Addq(xaSimdZshuf64(acc, 24n, li, li, 238n), 2n, li, li, 24n);
    const a1 = xaSimdP5Addq(xaSimdZshuf64(a0, 24n, li, li, 85n), 2n, li, li, 24n);
    const a2 = xaSimdP5Addq(xaSimdZpshufd(a1, 24n, li, 78n), 2n, li, li, 24n);
    const a3 = xaAsm(xaSimdXst64(a2, 4n, 2720n, li), movRm(0n, 4n, 2720n), movMr(4n, (1168n + (8n * li)), 0n));
    return xaSimdP5Hsum(a3, (li + 1n));
  }
}

/** Finalize 8-way ZMM Poly1305: multiply H by R_comb, horizontal sum, carry-propagate 5 limbs -> scalar (r14, rbx=3, rbp=5). */
// local
function xaSimdP5Finish(acc: unknown): unknown {
  const a0 = xaSimdP5Hsum(xaSimdP5Mul(xaSimdP5LoadState(acc, 1536n, 1856n), 2n), 0n);
  return xaAsm(
    a0,
    movRm(8n, 4n, 1168n),
    movRm(9n, 4n, 1176n),
    movRm(10n, 4n, 1184n),
    movRm(2n, 4n, 1192n),
    movRm(0n, 4n, 1200n),
    movRi(14n, 67108863n),
    movRr(3n, 8n),
    shrRi(3n, 26n),
    andRr(8n, 14n),
    addRr(9n, 3n),
    movRr(3n, 9n),
    shrRi(3n, 26n),
    andRr(9n, 14n),
    addRr(10n, 3n),
    movRr(3n, 10n),
    shrRi(3n, 26n),
    andRr(10n, 14n),
    addRr(2n, 3n),
    movRr(3n, 2n),
    shrRi(3n, 26n),
    andRr(2n, 14n),
    addRr(0n, 3n),
    movRr(3n, 0n),
    shrRi(3n, 26n),
    andRr(0n, 14n),
    addRr(8n, 3n),
    shlRi(3n, 2n),
    addRr(8n, 3n),
    movRr(3n, 8n),
    shrRi(3n, 26n),
    andRr(8n, 14n),
    addRr(9n, 3n),
    movRr(3n, 9n),
    shrRi(3n, 26n),
    andRr(9n, 14n),
    addRr(10n, 3n),
    movRr(3n, 10n),
    shrRi(3n, 26n),
    andRr(10n, 14n),
    addRr(2n, 3n),
    movRr(3n, 2n),
    shrRi(3n, 26n),
    andRr(2n, 14n),
    addRr(0n, 3n),
    movRr(14n, 9n),
    shlRi(14n, 26n),
    orRr(14n, 8n),
    movRr(3n, 10n),
    shlRi(3n, 52n),
    orRr(14n, 3n),
    movRr(3n, 10n),
    shrRi(3n, 12n),
    shlRi(2n, 14n),
    orRr(3n, 2n),
    movRr(5n, 0n),
    shlRi(5n, 40n),
    orRr(3n, 5n),
    movRr(5n, 0n),
    shrRi(5n, 24n)
  );
}

// local
function xaSimdPolyBlk(acc: unknown, base: unknown, disp: unknown): unknown {
  const a0 = xaSimdAdcRi8(xaSimdAdcqM(xaSimdAddqM(acc, 14n, base, disp), 3n, base, (disp + 8n)), 5n, 1n);
  const a1 = xaSimdMulxM(xaSimdMulx(xaAsm(a0, movRr(2n, 14n)), 8n, 14n, 11n), 10n, 9n, 4n, 1064n);
  const a2 = xaSimdMulxM(xaAsm(a1, movRr(2n, 3n)), 3n, 0n, 4n, 1072n);
  const a3 = xaAsm(
    xaSimdMulx(xaAsm(a2, addRr(14n, 0n), adcRr(8n, 3n)), 3n, 0n, 11n),
    addRr(9n, 0n),
    adcRr(10n, 3n)
  );
  const a4 = xaSimdAdcRi8(xaAsm(xaSimdImulqM(xaAsm(a3, movRr(3n, 5n)), 3n, 4n, 1072n), addRr(9n, 3n), movRr(3n, 8n)), 10n, 0n);
  return xaSimdAdcRi8(xaSimdAdcRi8(xaAsm(
    a4,
    imulRr(5n, 11n),
    addRr(3n, 9n),
    movRi(0n, -4n),
    adcRr(10n, 5n),
    andRr(0n, 10n),
    movRr(5n, 10n),
    shrRi(10n, 2n),
    andRi(5n, 3n),
    addRr(0n, 10n),
    addRr(14n, 0n)
  ), 3n, 0n), 5n, 0n);
}

// local
function xaSimdPolyBuf(acc: unknown, p: unknown): unknown {
  const a0 = xaAsm(acc, label((p + "_16")), cmpRi(6n, 16n), jcc("b", (p + "_rem")));
  const a1 = xaAsm(
    xaSimdPolyBlk(a0, 1n, 0n),
    addRi(1n, 16n),
    subRi(6n, 16n),
    jmp((p + "_16")),
    label((p + "_rem")),
    cmpRi(6n, 0n),
    jcc("e", (p + "_done")),
    xorRr(0n, 0n)
  );
  const a2 = xaAsm(
    xaSimdStq(xaSimdStq(a1, 4n, 1024n, 0n), 4n, 1032n, 0n),
    xorRr(7n, 7n),
    label((p + "_cp")),
    movzxRm8(0n, 1n, 0n),
    movRr(8n, 4n),
    addRi(8n, 1024n),
    addRr(8n, 7n),
    movMr8(8n, 0n, 0n),
    addRi(1n, 1n),
    addRi(7n, 1n),
    cmpRr(7n, 6n),
    jcc("b", (p + "_cp"))
  );
  return xaAsm(xaSimdPolyBlk(a2, 4n, 1024n), label((p + "_done")));
}

// local
function xaSimdCc16Ad(acc: unknown, rot: unknown): unknown {
  const a0 = xaSimdZaddd(xaSimdZaddd(xaSimdZaddd(xaSimdZaddd(acc, 0n, 0n, 1n), 4n, 4n, 5n), 8n, 8n, 9n), 12n, 12n, 13n);
  const a1 = xaSimdZxor(xaSimdZxor(xaSimdZxor(xaSimdZxor(a0, 3n, 3n, 0n), 7n, 7n, 4n), 11n, 11n, 8n), 15n, 15n, 12n);
  return xaSimdZprold(xaSimdZprold(xaSimdZprold(xaSimdZprold(a1, 3n, 3n, rot), 7n, 7n, rot), 11n, 11n, rot), 15n, 15n, rot);
}

// local
function xaSimdCc16Cb(acc: unknown, rot: unknown): unknown {
  const a0 = xaSimdZaddd(xaSimdZaddd(xaSimdZaddd(xaSimdZaddd(acc, 2n, 2n, 3n), 6n, 6n, 7n), 10n, 10n, 11n), 14n, 14n, 15n);
  const a1 = xaSimdZxor(xaSimdZxor(xaSimdZxor(xaSimdZxor(a0, 1n, 1n, 2n), 5n, 5n, 6n), 9n, 9n, 10n), 13n, 13n, 14n);
  return xaSimdZprold(xaSimdZprold(xaSimdZprold(xaSimdZprold(a1, 1n, 1n, rot), 5n, 5n, rot), 9n, 9n, rot), 13n, 13n, rot);
}

// local
function xaSimdCc16Shuf(acc: unknown, ib: unknown, ic: unknown, id: unknown): unknown {
  const a0 = xaSimdZpshufd(xaSimdZpshufd(xaSimdZpshufd(xaSimdZpshufd(acc, 1n, 1n, ib), 5n, 5n, ib), 9n, 9n, ib), 13n, 13n, ib);
  const a1 = xaSimdZpshufd(xaSimdZpshufd(xaSimdZpshufd(xaSimdZpshufd(a0, 2n, 2n, ic), 6n, 6n, ic), 10n, 10n, ic), 14n, 14n, ic);
  return xaSimdZpshufd(xaSimdZpshufd(xaSimdZpshufd(xaSimdZpshufd(a1, 3n, 3n, id), 7n, 7n, id), 11n, 11n, id), 15n, 15n, id);
}

/** Pure 16-block ZMM ChaCha20 double round (full 4-IPC vector speed, zero scalar stalls). */
// local
function xaSimdCc16Dround(acc: unknown): unknown {
  const a0 = xaSimdCc16Cb(xaSimdCc16Ad(acc, 16n), 12n);
  const a1 = xaSimdCc16Cb(xaSimdCc16Ad(a0, 8n), 7n);
  const a2 = xaSimdCc16Cb(xaSimdCc16Ad(xaSimdCc16Shuf(a1, 57n, 78n, 147n), 16n), 12n);
  const a3 = xaSimdCc16Cb(xaSimdCc16Ad(a2, 8n), 7n);
  return xaSimdCc16Shuf(a3, 147n, 78n, 57n);
}

/** Feed-forward + 4x4 128-bit transpose of group `g` (4 blocks = 256 B) using zmm24..27; XOR into [rdi] or store tail. */
// local
function xaSimdCc16Out(acc: unknown, g: unknown, ks: unknown): unknown {
  const a = (4n * g);
  const b = (a + 1n);
  const c = (a + 2n);
  const d = (a + 3n);
  const off = (256n * g);
  const a0 = xaSimdZaddd(xaSimdZaddd(xaSimdZaddd(xaSimdZaddd(acc, a, a, 16n), b, b, 17n), c, c, 18n), d, d, (19n + g));
  const a1 = xaSimdZshuf64(xaSimdZshuf64(xaSimdZshuf64(xaSimdZshuf64(a0, 24n, a, b, 68n), 25n, a, b, 238n), 26n, c, d, 68n), 27n, c, d, 238n);
  const a2 = xaSimdZshuf64(xaSimdZshuf64(xaSimdZshuf64(xaSimdZshuf64(a1, a, 24n, 26n, 136n), b, 24n, 26n, 221n), c, 25n, 27n, 136n), d, 25n, 27n, 221n);
  if (al_truthy(ks)) {
    return xaSimdZst(xaSimdZst(xaSimdZst(xaSimdZst(a2, 4n, off, a), 4n, (off + 64n), b), 4n, (off + 128n), c), 4n, (off + 192n), d);
  } else {
    const x0 = xaSimdZst(xaSimdZxorm(a2, a, a, 6n, off), 7n, off, a);
    const x1 = xaSimdZst(xaSimdZxorm(x0, b, b, 6n, (off + 64n)), 7n, (off + 64n), b);
    const x2 = xaSimdZst(xaSimdZxorm(x1, c, c, 6n, (off + 128n)), 7n, (off + 128n), c);
    return xaSimdZst(xaSimdZxorm(x2, d, d, 6n, (off + 192n)), 7n, (off + 192n), d);
  }
}

/** Load 16 blocks from zmm16..22, run 10 double rounds, output, step zmm19..22 += zmm23. */
// local
function xaSimdCc16Batch(acc: unknown, p: unknown, ks: unknown): unknown {
  const a0 = xaSimdZxor(xaSimdZxor(xaSimdZxor(xaSimdZxor(xaSimdZxor(acc, 27n, 27n, 27n), 0n, 16n, 27n), 1n, 17n, 27n), 2n, 18n, 27n), 3n, 19n, 27n);
  const a1 = xaSimdZxor(xaSimdZxor(xaSimdZxor(xaSimdZxor(a0, 4n, 16n, 27n), 5n, 17n, 27n), 6n, 18n, 27n), 7n, 20n, 27n);
  const a2 = xaSimdZxor(xaSimdZxor(xaSimdZxor(xaSimdZxor(a1, 8n, 16n, 27n), 9n, 17n, 27n), 10n, 18n, 27n), 11n, 21n, 27n);
  const a3 = xaSimdZxor(xaSimdZxor(xaSimdZxor(xaSimdZxor(a2, 12n, 16n, 27n), 13n, 17n, 27n), 14n, 18n, 27n), 15n, 22n, 27n);
  const a4 = xaSimdCc16Dround(xaAsm(xaSimdStq(xaAsm(a3, movRi(0n, 10n)), 4n, 1088n, 0n), label((p + "_r"))));
  const a5 = xaSimdStq(xaAsm(xaSimdLdq(a4, 0n, 4n, 1088n), subRi(0n, 1n)), 4n, 1088n, 0n);
  const a6 = xaAsm(a5, jcc("ne", (p + "_r")));
  const a8 = xaSimdCc16Out(xaSimdCc16Out(xaSimdCc16Out(xaSimdCc16Out(a6, 0n, ks), 1n, ks), 2n, ks), 3n, ks);
  return xaSimdZaddd(xaSimdZaddd(xaSimdZaddd(xaSimdZaddd(a8, 19n, 19n, 23n), 20n, 20n, 23n), 21n, 21n, 23n), 22n, 22n, 23n);
}

// local
function xaSimdCc16Setup(acc: unknown): unknown {
  const a0 = xaSimdStq(xaAsm(acc, label("rt_aead_chacha20_avx512"), push(3n), push(5n), push(14n), subRi(4n, 2752n)), 4n, 1056n, 7n);
  const a1 = xaSimdZbcast(xaSimdStoreU32s(a0, 0n, 1104n, [1634760805n, 857760878n, 2036477234n, 1797285236n]), 16n, 4n, 1104n);
  const a2 = xaSimdZbcast(xaSimdZbcast(xaSimdLdq(a1, 0n, 7n, 0n), 17n, 0n, 0n), 18n, 0n, 16n);
  const a3 = xaAsm(
    xaSimdLdq(a2, 6n, 7n, 8n),
    movRi(0n, 1n),
    movMr32(4n, 1024n, 0n),
    movRm32(0n, 6n, 0n),
    movMr32(4n, 1028n, 0n),
    movRm32(0n, 6n, 4n),
    movMr32(4n, 1032n, 0n),
    movRm32(0n, 6n, 8n),
    movMr32(4n, 1036n, 0n)
  );
  const a4 = xaSimdZld(xaSimdStoreU32s(xaSimdZbcast(a3, 19n, 4n, 1024n), 0n, 1104n, [0n, 0n, 0n, 0n, 1n, 0n, 0n, 0n, 2n, 0n, 0n, 0n, 3n, 0n, 0n, 0n]), 24n, 4n, 1104n);
  const a5 = xaSimdZbcast(xaSimdStoreU32s(xaSimdZaddd(a4, 19n, 19n, 24n), 0n, 1104n, [4n, 0n, 0n, 0n]), 24n, 4n, 1104n);
  const a6 = xaSimdZaddd(xaSimdZaddd(xaSimdZaddd(a5, 20n, 19n, 24n), 21n, 20n, 24n), 22n, 21n, 24n);
  const a7 = xaSimdZxor(xaSimdZbcast(xaSimdStoreU32s(a6, 0n, 1104n, [16n, 0n, 0n, 0n]), 23n, 4n, 1104n), 27n, 27n, 27n);
  const a8 = xaSimdLdq(xaSimdLdq(a7, 0n, 7n, 72n), 11n, 0n, 0n);
  const a9 = xaSimdLdq(xaAsm(a8, movRi(8n, 1152921487695413247n), andRr(11n, 8n)), 9n, 0n, 8n);
  const a10 = xaSimdStq(xaAsm(a9, movRi(8n, 1152921487695413244n), andRr(9n, 8n)), 4n, 1064n, 9n);
  const a11 = xaSimdStq(xaAsm(a10, movRr(10n, 9n), shrRi(10n, 2n), addRr(10n, 9n)), 4n, 1072n, 10n);
  const a12 = xaSimdStq(xaSimdLdq(xaSimdStq(xaSimdLdq(a11, 8n, 0n, 16n), 4n, 1040n, 8n), 8n, 0n, 24n), 4n, 1048n, 8n);
  return xaAsm(a12, xorRr(14n, 14n), xorRr(3n, 3n), xorRr(5n, 5n));
}

// local
function xaSimdCc16Adv(acc: unknown): unknown {
  return xaSimdStq(xaAsm(xaSimdLdq(xaAsm(acc, addRi(6n, 1024n), addRi(7n, 1024n)), 0n, 4n, 1080n), subRi(0n, 1024n)), 4n, 1080n, 0n);
}

// local
function xaSimdCc16Body(acc: unknown): unknown {
  const a0 = xaSimdLdq(xaSimdLdq(acc, 1n, 7n, 16n), 6n, 7n, 24n);
  const a1 = xaSimdLdq(xaSimdPolyBuf(a0, ".Lcz16_aad"), 0n, 4n, 1056n);
  const a2 = xaSimdLdq(xaSimdLdq(xaSimdLdq(a1, 6n, 0n, 32n), 7n, 0n, 48n), 8n, 0n, 40n);
  const a3 = xaSimdStq(xaAsm(
    xaSimdLdq(xaAsm(xaSimdStq(a2, 4n, 1080n, 8n), movRr(1n, 7n)), 8n, 0n, 64n),
    testRr(8n, 8n),
    cmovcc("ne", 1n, 6n)
  ), 4n, 1096n, 1n);
  const a4 = xaAsm(xaSimdLdq(a3, 0n, 4n, 1080n), cmpRi(0n, 1024n), jcc("b", ".Lcz16_tail"));
  const a5 = xaSimdP5StoreH(xaSimdP5Steps(xaSimdP5Addchunk(xaSimdP5LoadState(xaSimdP5Init(xaSimdCc16Adv(xaSimdCc16Batch(a4, ".Lcz16_b0", null))), 2112n, 2432n)), 7n));
  const a6 = xaAsm(
    xaSimdLdq(xaAsm(a5, label(".Lcz16_lp")), 0n, 4n, 1080n),
    cmpRi(0n, 1024n),
    jcc("b", ".Lcz16_pfin")
  );
  const a7 = xaAsm(
    xaSimdP5StoreH(xaSimdP5Steps(xaSimdP5LoadState(xaSimdCc16Adv(xaSimdCc16Batch(a6, ".Lcz16_b1", null)), 2112n, 2432n), 8n)),
    jmp(".Lcz16_lp")
  );
  const a7b = xaSimdP5Finish(xaAsm(a7, label(".Lcz16_pfin")));
  const a8 = xaAsm(
    xaSimdLdq(xaAsm(a7b, label(".Lcz16_tail")), 0n, 4n, 1080n),
    cmpRi(0n, 0n),
    jcc("e", ".Lcz16_hr")
  );
  const a9 = xaAsm(
    xaSimdLdq(xaSimdCc16Batch(a8, ".Lcz16_bt", true), 0n, 4n, 1080n),
    movRr(9n, 4n),
    label(".Lcz16_t8"),
    cmpRi(0n, 8n),
    jcc("b", ".Lcz16_t1"),
    movRm(10n, 6n, 0n)
  );
  const a10 = xaAsm(
    xaSimdXorqM(a9, 10n, 9n, 0n),
    movMr(7n, 0n, 10n),
    addRi(6n, 8n),
    addRi(7n, 8n),
    addRi(9n, 8n),
    subRi(0n, 8n),
    jmp(".Lcz16_t8"),
    label(".Lcz16_t1"),
    cmpRi(0n, 0n),
    jcc("e", ".Lcz16_hr"),
    label(".Lcz16_t1l"),
    movzxRm8(10n, 6n, 0n),
    movzxRm8(2n, 9n, 0n),
    xorRr(10n, 2n),
    movMr8(7n, 0n, 10n),
    addRi(6n, 1n),
    addRi(7n, 1n),
    addRi(9n, 1n),
    subRi(0n, 1n),
    jcc("ne", ".Lcz16_t1l"),
    label(".Lcz16_hr")
  );
  const a11 = xaSimdLdq(xaSimdAddqM(xaSimdLdq(xaSimdLdq(a10, 0n, 4n, 1056n), 6n, 0n, 40n), 6n, 4n, 1096n), 0n, 4n, 1056n);
  const a12 = xaSimdPolyBuf(xaAsm(a11, subRr(6n, 1n)), ".Lcz16_ct");
  const a13 = xaSimdLdq(xaSimdStq(xaSimdLdq(xaSimdLdq(a12, 0n, 4n, 1056n), 8n, 0n, 24n), 4n, 1024n, 8n), 8n, 0n, 40n);
  return xaSimdPolyBlk(xaSimdStq(a13, 4n, 1032n, 8n), 4n, 1024n);
}

// local
function xaRtAeadChacha20Avx512Onto(acc: unknown): unknown {
  const a0 = xaSimdCc16Body(xaSimdCc16Setup(acc));
  const a1 = xaSimdAdcRi8(xaAsm(a0, movRr(8n, 14n), addRi(8n, 5n), movRr(9n, 3n)), 9n, 0n);
  const a2 = xaAsm(xaSimdAdcRi8(a1, 5n, 0n), shrRi(5n, 2n), cmovcc("ne", 14n, 8n), cmovcc("ne", 3n, 9n));
  const a3 = xaSimdAdcqM(xaSimdAddqM(a2, 14n, 4n, 1040n), 3n, 4n, 1048n);
  const a4 = xaSimdLdq(xaSimdLdq(xaSimdLdq(a3, 0n, 4n, 1056n), 2n, 0n, 56n), 8n, 0n, 64n);
  const a5 = xaAsm(
    xaSimdStq(xaSimdStq(xaAsm(a4, testRr(8n, 8n), jcc("ne", ".Lcz16_chk")), 2n, 0n, 14n), 2n, 8n, 3n),
    movRi(8n, 1n),
    jmp(".Lcz16_ex"),
    label(".Lcz16_chk")
  );
  const a6 = xaAsm(
    xaSimdXorqM(xaSimdXorqM(a5, 14n, 2n, 0n), 3n, 2n, 8n),
    movRi(8n, 1n),
    orRr(14n, 3n),
    jcc("e", ".Lcz16_ex")
  );
  const a7 = xaAsm(xaSimdLdq(xaSimdLdq(a6, 1n, 0n, 40n), 7n, 0n, 48n), xorRr(0n, 0n));
  const a8 = xaSimdWipe64(xaSimdZxor(xaAsm(xaSimdEmit(a7, [243n, 170n]), xorRr(8n, 8n), label(".Lcz16_ex")), 0n, 0n, 0n), 0n, 43n);
  const a9 = xaSimdZeroHiZmms(xaSimdVzeroall(a8), 16n, 30n);
  return xaAsm(
    a9,
    movRr(0n, 8n),
    xorRr(11n, 11n),
    xorRr(10n, 10n),
    xorRr(9n, 9n),
    xorRr(8n, 8n),
    xorRr(2n, 2n),
    xorRr(1n, 1n),
    xorRr(6n, 6n),
    xorRr(7n, 7n),
    addRi(4n, 2752n),
    pop(14n),
    pop(5n),
    pop(3n),
    ret()
  );
}

// local
function xaSimdSha512Load(acc: unknown, i: unknown): unknown {
  if ((i > 3n)) {
    return acc;
  } else {
    const off = (32n * i);
    const a0 = xaSimdYpshufb(xaSimdYld64(acc, i, 6n, off), i, i, 15n);
    const a1 = xaSimdYst64(xaSimdYpaddqm(a0, 4n, i, 15n, off), 4n, off, 4n);
    return xaSimdSha512Load(a1, (i + 1n));
  }
}

/** Emit 4-word schedule step `s` (0..15) for words 4s+16..4s+19 into ring ymm(s mod 4), storing W+K at [rsp+128+32s]. */
// local
function xaSimdSha512Sched4(acc: unknown, s: unknown): unknown {
  const y0 = al_mod(s, 4n);
  const y1 = al_mod((s + 1n), 4n);
  const y2 = al_mod((s + 2n), 4n);
  const y3 = al_mod((s + 3n), 4n);
  const off = (128n + (32n * s));
  const a0 = xaSimdYalignq(xaSimdYalignq(acc, 4n, y1, y0, 1n), 5n, y3, y2, 1n);
  const a1 = xaSimdYtern(xaSimdYsrlq(xaSimdYprorq(xaSimdYprorq(a0, 1n, 6n, 4n, 1n), 1n, 7n, 4n, 8n), 1n, 8n, 4n, 7n), 1n, 6n, 7n, 8n, 150n);
  const a2 = xaSimdYpaddq(xaSimdYpaddq(a1, y0, y0, 5n), y0, y0, 6n);
  const a3 = xaSimdYext128(a2, 4n, y3, 1n);
  const a4 = xaSimdXpaddq(xaSimdYtern(xaSimdYsrlq(xaSimdYprorq(xaSimdYprorq(a3, 0n, 6n, 4n, 19n), 0n, 7n, 4n, 61n), 0n, 8n, 4n, 6n), 0n, 6n, 7n, 8n, 150n), 6n, 6n, y0);
  const a5 = xaSimdYext128(xaSimdYtern(xaSimdYsrlq(xaSimdYprorq(xaSimdYprorq(a4, 0n, 7n, 6n, 19n), 0n, 8n, 6n, 61n), 0n, 9n, 6n, 6n), 0n, 7n, 8n, 9n, 150n), 5n, y0, 1n);
  const a6 = xaSimdYins128(xaSimdXpaddq(a5, 7n, 7n, 5n), y0, 6n, 7n, 1n);
  return xaSimdYst64(xaSimdYpaddqm(a6, 4n, y0, 15n, off), 4n, off, 4n);
}

/**
 * Critical-path-minimal SHA-512 round: Ch(e,f,g) = ((f^g)&e)^g and T2 = Sigma0(a) + Maj(a,b,c) run in parallel
 * with Sigma1(e) so both e->new_e and a->new_a take only 5 cycles instead of 8.
 */
// local
function xaSimdSha512Rnd(acc: unknown, t: unknown, sv: unknown, bc: unknown, ab: unknown): unknown {
  const a = nth(0n, sv);
  const b = nth(1n, sv);
  const c = nth(2n, sv);
  const d = nth(3n, sv);
  const e = nth(4n, sv);
  const f = nth(5n, sv);
  const g = nth(6n, sv);
  const h = nth(7n, sv);
  const a0 = xaAsm(xaSimdAddqM(acc, h, 4n, (8n * t)), movRr(ab, f), xorRr(ab, g));
  const a1 = xaSimdRorx(xaSimdRorx(a0, 10n, e, 14n), 11n, e, 18n);
  const a2 = xaAsm(a1, andRr(ab, e), xorRr(10n, 11n));
  const a3 = xaAsm(
    xaSimdRorx(a2, 11n, e, 41n),
    xorRr(ab, g),
    xorRr(10n, 11n),
    addRr(h, ab),
    addRr(h, 10n),
    addRr(d, h)
  );
  const a4 = xaSimdRorx(xaSimdRorx(a3, 10n, a, 28n), 11n, a, 34n);
  const a5 = xaAsm(a4, movRr(ab, a), xorRr(ab, b), xorRr(10n, 11n));
  const a6 = xaAsm(
    xaSimdRorx(a5, 11n, a, 39n),
    andRr(bc, ab),
    xorRr(10n, 11n),
    xorRr(bc, b),
    addRr(10n, bc),
    addRr(h, 10n)
  );
  return a6;
}

// local
function xaSimdSha512Rot(sv: unknown): unknown {
  return [
    nth(7n, sv),
    nth(0n, sv),
    nth(1n, sv),
    nth(2n, sv),
    nth(3n, sv),
    nth(4n, sv),
    nth(5n, sv),
    nth(6n, sv)
  ];
}

// local
function xaSimdPushN(acc: unknown, xs: unknown, n: unknown): unknown {
  if (((n === 0n) || (xs === null))) {
    return cons(acc, xs);
  } else {
    return xaSimdPushN(cons(head(xs), acc), tail(xs), (n - 1n));
  }
}

// local
function xaSimdInterleave(acc: unknown, r: unknown, v: unknown): unknown {
  if (((r === null) && (v === null))) {
    return acc;
  } else {
    const pr = xaSimdPushN(acc, r, 3n);
    const pv = xaSimdPushN(head(pr), v, 1n);
    return xaSimdInterleave(head(pv), tail(pr), tail(pv));
  }
}

// local
function xaSimdSha512Rounds(acc: unknown, t: unknown, sv: unknown, bc: unknown, ab: unknown): unknown {
  if ((t > 79n)) {
    return acc;
  } else {
    const sv1 = xaSimdSha512Rot(sv);
    const sv2 = xaSimdSha512Rot(sv1);
    const sv3 = xaSimdSha512Rot(sv2);
    const sv4 = xaSimdSha512Rot(sv3);
    const r = reverse(xaSimdSha512Rnd(xaSimdSha512Rnd(xaSimdSha512Rnd(xaSimdSha512Rnd(null, t, sv, bc, ab), (t + 1n), sv1, ab, bc), (t + 2n), sv2, bc, ab), (t + 3n), sv3, ab, bc));
    const v = ((t < 64n) ? reverse(xaSimdSha512Sched4(null, al_div(t, 4n))) : null);
    return xaSimdSha512Rounds(xaSimdInterleave(acc, r, v), (t + 4n), sv4, bc, ab);
  }
}

// local
function xaSimdSha512Loadst(acc: unknown, regs: unknown, i: unknown): unknown {
  if ((regs === null)) {
    return acc;
  } else {
    return xaSimdSha512Loadst(xaSimdLdq(acc, head(regs), 14n, (8n * i)), tail(regs), (i + 1n));
  }
}

// local
function xaSimdSha512Addback(acc: unknown, regs: unknown, i: unknown): unknown {
  if ((regs === null)) {
    return acc;
  } else {
    return xaSimdSha512Addback(xaSimdGm(acc, [1n], head(regs), 14n, (8n * i), null), tail(regs), (i + 1n));
  }
}

// local
function xaSimdWipe32(acc: unknown, off: unknown, n: unknown): unknown {
  if ((n === 0n)) {
    return acc;
  } else {
    return xaSimdWipe32(xaSimdYst64(acc, 4n, off, 0n), (off + 32n), (n - 1n));
  }
}

// local
function xaRtSha512Avx512Onto(acc: unknown): unknown {
  const sv = [0n, 3n, 1n, 2n, 6n, 7n, 8n, 9n];
  const a0 = xaAsm(
    acc,
    label("rt_sha512_blocks_avx512"),
    push(3n),
    push(5n),
    push(14n),
    push(15n),
    subRi(4n, 712n),
    movRr(15n, 1n)
  );
  const a1 = xaSimdStq(xaSimdStq(xaSimdStq(a0, 4n, 672n, 7n), 4n, 680n, 6n), 4n, 688n, 2n);
  const a2 = xaSimdYld64(xaSimdStoreU32s(a1, 0n, 640n, [67438087n, 66051n, 202182159n, 134810123n, 67438087n, 66051n, 202182159n, 134810123n]), 15n, 4n, 640n);
  const a3 = xaAsm(a2, label(".Lsha512z_blk"), movRm(6n, 4n, 680n));
  const a4 = xaSimdSha512Loadst(xaAsm(xaSimdSha512Load(a3, 0n), movRm(14n, 4n, 672n)), sv, 0n);
  const a5 = xaSimdSha512Rounds(xaAsm(a4, movRr(5n, 3n), xorRr(5n, 1n)), 0n, sv, 5n, 14n);
  const a6 = xaSimdSha512Addback(xaAsm(a5, movRm(14n, 4n, 672n)), sv, 0n);
  const a7 = xaAsm(
    a6,
    movRm(0n, 4n, 680n),
    addRi(0n, 128n),
    movMr(4n, 680n, 0n),
    movRm(0n, 4n, 688n),
    subRi(0n, 1n),
    movMr(4n, 688n, 0n),
    jcc("ne", ".Lsha512z_blk"),
    vpxorYyy(0n, 0n, 0n)
  );
  return xaAsm(
    xaSimdVzeroall(xaSimdWipe32(a7, 0n, 22n)),
    xorRr(10n, 10n),
    xorRr(11n, 11n),
    xorRr(9n, 9n),
    xorRr(8n, 8n),
    xorRr(7n, 7n),
    xorRr(6n, 6n),
    xorRr(2n, 2n),
    xorRr(1n, 1n),
    movRi(0n, 1n),
    addRi(4n, 712n),
    pop(15n),
    pop(14n),
    pop(5n),
    pop(3n),
    ret()
  );
}

// local
function xaSimdRkStep(acc: unknown, dst: unknown, src: unknown, rcon: unknown, shuf: unknown, off: unknown): unknown {
  const a1 = xaSimdAeskeygen(acc, 1n, src, rcon);
  const a2 = xaAsm(a1, pshufdXxi(1n, 1n, shuf), movdqaXx(2n, dst));
  const a3 = xaAsm(xaSimdPslldq(a2, 2n, 4n), pxorXx(dst, 2n));
  const a4 = xaAsm(xaSimdPslldq(a3, 2n, 4n), pxorXx(dst, 2n));
  return xaAsm(xaSimdPslldq(a4, 2n, 4n), pxorXx(dst, 2n), pxorXx(dst, 1n), movdquMx(4n, off, dst));
}

// local
function xaSimdAes256ExpLp(acc: unknown, rcons: unknown, off: unknown): unknown {
  const a1 = xaSimdRkStep(acc, 0n, 3n, head(rcons), 255n, off);
  if ((tail(rcons) === null)) {
    return a1;
  } else {
    return xaSimdAes256ExpLp(xaSimdRkStep(a1, 3n, 0n, 0n, 170n, (off + 16n)), tail(rcons), (off + 32n));
  }
}

/** Expand AES-256 key at `[base + disp]` into `[rsp + 0..239]`. */
// local
function xaSimdAes256Expand(acc: unknown, base: unknown, disp: unknown): unknown {
  return xaSimdAes256ExpLp(xaAsm(
    acc,
    movdquXm(0n, base, disp),
    movdquXm(3n, base, (disp + 16n)),
    movdquMx(4n, 0n, 0n),
    movdquMx(4n, 16n, 3n)
  ), [1n, 2n, 4n, 8n, 16n, 32n, 64n], 32n);
}

// local
function xaSimdEnc1Lp(acc: unknown, blk: unknown, off: unknown): unknown {
  if ((off === 224n)) {
    return xaSimdAesenclast(xaAsm(acc, movdquXm(15n, 4n, 224n)), blk, 15n);
  } else {
    return xaSimdEnc1Lp(xaSimdAesenc(xaAsm(acc, movdquXm(15n, 4n, off)), blk, 15n), blk, (off + 16n));
  }
}

// local
function xaSimdEnc1(acc: unknown, blk: unknown): unknown {
  return xaSimdEnc1Lp(xaAsm(acc, movdquXm(15n, 4n, 0n), pxorXx(blk, 15n)), blk, 16n);
}

// local
function xaSimdEnc4Lp(acc: unknown, off: unknown): unknown {
  if ((off === 224n)) {
    const a0 = xaAsm(acc, movdquXm(15n, 4n, 224n));
    const a1 = xaSimdAesenclast(xaSimdAesenclast(a0, 0n, 15n), 1n, 15n);
    return xaSimdAesenclast(xaSimdAesenclast(a1, 2n, 15n), 3n, 15n);
  } else {
    const a0 = xaAsm(acc, movdquXm(15n, 4n, off));
    const a1 = xaSimdAesenc(xaSimdAesenc(a0, 0n, 15n), 1n, 15n);
    return xaSimdEnc4Lp(xaSimdAesenc(xaSimdAesenc(a1, 2n, 15n), 3n, 15n), (off + 16n));
  }
}

// local
function xaSimdEnc4(acc: unknown): unknown {
  return xaSimdEnc4Lp(xaAsm(
    acc,
    movdquXm(15n, 4n, 0n),
    pxorXx(0n, 15n),
    pxorXx(1n, 15n),
    pxorXx(2n, 15n),
    pxorXx(3n, 15n)
  ), 16n);
}

/**
 * Two-step Montgomery POLYVAL reduction: dst = mont_red(lo, hi) with POLY at xmm7 (`low64 = 0xC200000000000000`).
 * Clobbers lo, hi, t.
 */
// local
function xaSimdPvRed(acc: unknown, dst: unknown, lo: unknown, hi: unknown, t: unknown): unknown {
  const a0 = xaSimdPclmul(xaAsm(acc, movdqaXx(t, lo)), t, 7n, 0n);
  const a1 = xaAsm(a0, pshufdXxi(lo, lo, 78n), pxorXx(lo, t));
  const a2 = xaSimdPclmul(xaAsm(a1, movdqaXx(t, lo)), t, 7n, 0n);
  return xaAsm(a2, pshufdXxi(lo, lo, 78n), pxorXx(hi, lo), pxorXx(hi, t), movdqaXx(dst, hi));
}

/** Single-block POLYVAL multiply: dst = polyval_mul(a, b) (xmm7 = POLY, clobbers xmm0..xmm4). */
// local
function xaSimdPvMul(acc: unknown, dst: unknown, a: unknown, b: unknown): unknown {
  const a0 = xaSimdPclmul(xaAsm(acc, movdqaXx(0n, a)), 0n, b, 0n);
  const a1 = xaSimdPclmul(xaAsm(a0, movdqaXx(1n, a)), 1n, b, 17n);
  const a2 = xaSimdPclmul(xaAsm(a1, pshufdXxi(2n, a, 78n), pxorXx(2n, a), pshufdXxi(3n, b, 78n), pxorXx(3n, b)), 2n, 3n, 0n);
  const a3 = xaAsm(a2, pxorXx(2n, 0n), pxorXx(2n, 1n), movdqaXx(3n, 2n));
  const a4 = xaAsm(xaSimdPslldq(a3, 3n, 8n), pxorXx(0n, 3n));
  const a5 = xaAsm(xaSimdEmit(a4, [102n, 15n, 115n, 218n, 8n]), pxorXx(1n, 2n));
  return xaSimdPvRed(a5, dst, 0n, 1n, 4n);
}

/** Accumulate one Karatsuba term `(blk * [rsp+hoff])` into lo=xmm12, hi=xmm13, mid=xmm14 (`first` initializes). */
// local
function xaSimdPvAcc(acc: unknown, blk: unknown, hoff: unknown, moff: unknown, first: unknown): unknown {
  const a0 = xaSimdPclmul(xaAsm(acc, movdquXm(4n, 4n, hoff), movdqaXx(5n, blk)), 5n, 4n, 0n);
  const a1 = xaSimdPclmul(xaAsm(a0, movdqaXx(6n, blk)), 6n, 4n, 17n);
  const a2 = xaSimdPclmul(xaAsm(a1, movdquXm(4n, 4n, moff), pshufdXxi(15n, blk, 78n), pxorXx(15n, blk)), 15n, 4n, 0n);
  if (al_truthy(first)) {
    return xaAsm(a2, movdqaXx(12n, 5n), movdqaXx(13n, 6n), movdqaXx(14n, 15n));
  } else {
    return xaAsm(a2, pxorXx(12n, 5n), pxorXx(13n, 6n), pxorXx(14n, 15n));
  }
}

/** Finish Karatsuba fold of xmm12/13/14 and 2-step Montgomery reduction into xmm10. */
// local
function xaSimdPvFold4(acc: unknown): unknown {
  const a0 = xaAsm(acc, pxorXx(14n, 12n), pxorXx(14n, 13n), movdqaXx(4n, 14n));
  const a1 = xaAsm(xaSimdPslldq(a0, 4n, 8n), pxorXx(12n, 4n));
  const a2 = xaAsm(xaSimdEmit(a1, [102n, 65n, 15n, 115n, 222n, 8n]), pxorXx(13n, 14n));
  return xaSimdPvRed(a2, 10n, 12n, 13n, 4n);
}

/** 4-lane ZMM POLYVAL multiply-accumulate of `src` by H-quad `qreg` into lo=zmm8, hi=zmm9, mid=zmm14 (`first` initializes). */
// local
function xaSimdZpvAcc(acc: unknown, src: unknown, qreg: unknown, first: unknown): unknown {
  if (al_truthy(first)) {
    const a0 = xaSimdZclmul(xaSimdZclmul(acc, 8n, src, qreg, 0n), 9n, src, qreg, 17n);
    const a1 = xaSimdZclmul(xaSimdZclmul(a0, 14n, src, qreg, 1n), 12n, src, qreg, 16n);
    return xaSimdZxor(a1, 14n, 14n, 12n);
  } else {
    const a0 = xaSimdZclmul(xaSimdZclmul(acc, 11n, src, qreg, 0n), 12n, src, qreg, 17n);
    const a1 = xaSimdZxor(xaSimdZxor(a0, 8n, 8n, 11n), 9n, 9n, 12n);
    const a2 = xaSimdZclmul(xaSimdZclmul(a1, 11n, src, qreg, 1n), 12n, src, qreg, 16n);
    return xaSimdZtern(a2, 14n, 11n, 12n, 150n);
  }
}

/** Fold zmm14 into zmm8/zmm9, 2-step ZMM Montgomery reduce by zmm26 (POLY), horizontal XOR 4 lanes into xmm10. */
// local
function xaSimdZpvFold(acc: unknown): unknown {
  const a0 = xaSimdZsrldq(xaSimdZslldq(acc, 12n, 14n, 8n), 14n, 14n, 8n);
  const a1 = xaSimdZxor(xaSimdZxor(a0, 8n, 8n, 12n), 9n, 9n, 14n);
  const a2 = xaSimdZxor(xaSimdZpshufd(xaSimdZclmul(a1, 12n, 8n, 26n, 0n), 8n, 8n, 78n), 8n, 8n, 12n);
  const a3 = xaSimdZtern(xaSimdZpshufd(xaSimdZclmul(a2, 12n, 8n, 26n, 0n), 8n, 8n, 78n), 9n, 8n, 12n, 150n);
  const a4 = xaSimdZxor(xaSimdZshuf64(a3, 12n, 9n, 9n, 238n), 9n, 9n, 12n);
  const a5 = xaSimdZxor(xaSimdZshuf64(a4, 12n, 9n, 9n, 85n), 9n, 9n, 12n);
  const a6 = xaSimdZxor(a5, 14n, 14n, 14n);
  return xaSimdXxor(a6, 10n, 9n, 14n);
}

/** ZMM lane-wise `dst = a * h` (dst != a, h; h in all lanes, POLY in zmm26; clobbers zmm11, zmm12, zmm14). */
// local
function xaSimdZpvMul(acc: unknown, dst: unknown, a: unknown, h: unknown): unknown {
  const a0 = xaSimdZclmul(xaSimdZclmul(acc, 11n, a, h, 0n), dst, a, h, 17n);
  const a1 = xaSimdZxor(xaSimdZclmul(xaSimdZclmul(a0, 14n, a, h, 1n), 12n, a, h, 16n), 14n, 14n, 12n);
  const a2 = xaSimdZxor(xaSimdZxor(xaSimdZsrldq(xaSimdZslldq(a1, 12n, 14n, 8n), 14n, 14n, 8n), 11n, 11n, 12n), dst, dst, 14n);
  const a3 = xaSimdZxor(xaSimdZpshufd(xaSimdZclmul(a2, 12n, 11n, 26n, 0n), 11n, 11n, 78n), 11n, 11n, 12n);
  return xaSimdZtern(xaSimdZpshufd(xaSimdZclmul(a3, 12n, 11n, 26n, 0n), 11n, 11n, 78n), dst, 11n, 12n, 150n);
}

/**
 * Emit POLYVAL pass over `rcx` bytes at `rsi` into `xmm10`: 16-block ZMM VPCLMULQDQ when flags&64 and len>=256,
 * then 4-block XMM PCLMULQDQ, 1-block XMM, and 1..15 zero-padded tail.
 */
// local
function xaSimdPvBuf(acc: unknown, p: unknown): unknown {
  const z0 = xaAsm(
    xaSimdLdq(xaSimdLdq(acc, 0n, 4n, 464n), 0n, 0n, 72n),
    testRi(0n, 64n),
    jcc("e", (p + "_64")),
    cmpRi(1n, 256n),
    jcc("b", (p + "_64")),
    movdquXm(0n, 4n, 368n),
    movdquMx(4n, 736n, 0n),
    movdquXm(0n, 4n, 352n),
    movdquMx(4n, 752n, 0n),
    movdquXm(0n, 4n, 336n),
    movdquMx(4n, 768n, 0n),
    movdquXm(0n, 4n, 320n),
    movdquMx(4n, 784n, 0n)
  );
  const z1 = xaSimdZld(xaSimdZbcast(xaSimdZbcast(z0, 26n, 4n, 304n), 25n, 4n, 368n), 30n, 4n, 736n);
  const z2 = xaSimdZpvMul(xaSimdZpvMul(xaSimdZpvMul(z1, 29n, 30n, 25n), 28n, 29n, 25n), 27n, 28n, 25n);
  const z3 = xaSimdXxor(xaSimdZxor(z2, 14n, 14n, 14n), 10n, 10n, 14n);
  const z4 = xaAsm(z3, label((p + "_z256")), cmpRi(1n, 256n), jcc("b", (p + "_zdn")));
  const z5 = xaSimdZld(xaSimdZld(xaSimdZld(xaSimdZxor(xaSimdZld(z4, 0n, 6n, 0n), 0n, 0n, 10n), 1n, 6n, 64n), 2n, 6n, 128n), 3n, 6n, 192n);
  const z6 = xaSimdZpvFold(xaSimdZpvAcc(xaSimdZpvAcc(xaSimdZpvAcc(xaSimdZpvAcc(z5, 0n, 27n, true), 1n, 28n, null), 2n, 29n, null), 3n, 30n, null));
  const z7 = xaAsm(
    xaSimdVzeroupper(xaSimdZeroHiZmms(xaAsm(z6, addRi(6n, 256n), subRi(1n, 256n), jmp((p + "_z256")), label((p + "_zdn"))), 25n, 30n)),
    movdquXm(7n, 4n, 304n),
    movdquXm(8n, 4n, 240n)
  );
  const a0 = xaAsm(
    z7,
    label((p + "_64")),
    cmpRi(1n, 64n),
    jcc("b", (p + "_16")),
    movdquXm(0n, 6n, 0n),
    pxorXx(0n, 10n),
    movdquXm(1n, 6n, 16n),
    movdquXm(2n, 6n, 32n),
    movdquXm(3n, 6n, 48n)
  );
  const a1 = xaSimdPvAcc(xaSimdPvAcc(xaSimdPvAcc(xaSimdPvAcc(a0, 0n, 368n, 432n, true), 1n, 352n, 416n, null), 2n, 336n, 400n, null), 3n, 320n, 384n, null);
  const a2 = xaAsm(
    xaSimdPvFold4(a1),
    addRi(6n, 64n),
    subRi(1n, 64n),
    jmp((p + "_64")),
    label((p + "_16")),
    cmpRi(1n, 16n),
    jcc("b", (p + "_rem")),
    movdquXm(0n, 6n, 0n),
    pxorXx(10n, 0n)
  );
  const a3 = xaAsm(
    xaSimdPvMul(a2, 10n, 10n, 8n),
    addRi(6n, 16n),
    subRi(1n, 16n),
    jmp((p + "_16")),
    label((p + "_rem")),
    cmpRi(1n, 0n),
    jcc("e", (p + "_done")),
    xorRr(0n, 0n)
  );
  const a4 = xaAsm(
    xaSimdStq(xaSimdStq(a3, 4n, 288n, 0n), 4n, 296n, 0n),
    xorRr(9n, 9n),
    label((p + "_cp")),
    movzxRm8(0n, 6n, 0n),
    movRr(10n, 4n),
    addRi(10n, 288n),
    addRr(10n, 9n),
    movMr8(10n, 0n, 0n),
    addRi(6n, 1n),
    addRi(9n, 1n),
    cmpRr(9n, 1n),
    jcc("b", (p + "_cp")),
    movdquXm(0n, 4n, 288n),
    pxorXx(10n, 0n)
  );
  return xaAsm(xaSimdPvMul(a4, 10n, 10n, 8n), label((p + "_done")));
}

/** Broadcast AES-256 round keys [rsp + 0..239] into zmm16..zmm30 (15 round keys). */
// local
function xaSimdZLoadRks(acc: unknown, r: unknown): unknown {
  if ((r > 14n)) {
    return acc;
  } else {
    return xaSimdZLoadRks(xaSimdZbcast(acc, (16n + r), 4n, (16n * r)), (r + 1n));
  }
}

/** Emit 14 AES-256 rounds on zmm0..zmm3 using zmm16..zmm30. */
// local
function xaSimdZEnc16Lp(acc: unknown, r: unknown): unknown {
  if ((r === 14n)) {
    return xaSimdZaesenc(xaSimdZaesenc(xaSimdZaesenc(xaSimdZaesenc(acc, 0n, 0n, 30n, true), 1n, 1n, 30n, true), 2n, 2n, 30n, true), 3n, 3n, 30n, true);
  } else {
    return xaSimdZEnc16Lp(xaSimdZaesenc(xaSimdZaesenc(xaSimdZaesenc(xaSimdZaesenc(acc, 0n, 0n, (16n + r), null), 1n, 1n, (16n + r), null), 2n, 2n, (16n + r), null), 3n, 3n, (16n + r), null), (r + 1n));
  }
}

// local
function xaSimdZEnc16(acc: unknown): unknown {
  return xaSimdZEnc16Lp(xaSimdZxor(xaSimdZxor(xaSimdZxor(xaSimdZxor(acc, 0n, 0n, 16n), 1n, 1n, 16n), 2n, 2n, 16n), 3n, 3n, 16n), 1n);
}

/** Emit CTR-LE pass over `rcx` bytes from `rsi` -> `rdi` using counter in `xmm11` (ZMM 16-block when flags&64, else 4-block AES-NI). */
// local
function xaSimdSivCtr(acc: unknown, p: unknown): unknown {
  const a0 = xaAsm(
    xaSimdLdq(xaSimdLdq(acc, 0n, 4n, 464n), 0n, 0n, 72n),
    testRi(0n, 64n),
    jcc("e", (p + "_a4")),
    cmpRi(1n, 256n),
    jcc("b", (p + "_a4")),
    movdquMx(4n, 288n, 11n)
  );
  const a1 = xaSimdZLoadRks(a0, 0n);
  const a2 = xaSimdZld(xaSimdStoreU32s(xaSimdZbcast(a1, 13n, 4n, 288n), 0n, 480n, [0n, 0n, 0n, 0n, 1n, 0n, 0n, 0n, 2n, 0n, 0n, 0n, 3n, 0n, 0n, 0n]), 14n, 4n, 480n);
  const a3 = xaSimdZbcast(xaSimdStoreU32s(xaSimdZaddd(a2, 13n, 13n, 14n), 0n, 480n, [4n, 0n, 0n, 0n]), 15n, 4n, 480n);
  const a4 = xaAsm(a3, label((p + "_z16")), cmpRi(1n, 256n), jcc("b", (p + "_zdn")));
  const a5 = xaSimdZaddd(xaSimdZaddd(xaSimdZaddd(xaSimdZaddd(xaSimdZxor(xaSimdZxor(a4, 14n, 14n, 14n), 0n, 13n, 14n), 1n, 0n, 15n), 2n, 1n, 15n), 3n, 2n, 15n), 13n, 3n, 15n);
  const a6 = xaSimdZEnc16(a5);
  const a7 = xaSimdZst(xaSimdZxorm(xaSimdZst(xaSimdZxorm(xaSimdZst(xaSimdZxorm(xaSimdZst(xaSimdZxorm(a6, 0n, 0n, 6n, 0n), 7n, 0n, 0n), 1n, 1n, 6n, 64n), 7n, 64n, 1n), 2n, 2n, 6n, 128n), 7n, 128n, 2n), 3n, 3n, 6n, 192n), 7n, 192n, 3n);
  const a8 = xaAsm(
    xaSimdVzeroupper(xaSimdZeroHiZmms(xaAsm(a7, addRi(6n, 256n), addRi(7n, 256n), subRi(1n, 256n), jmp((p + "_z16")), label((p + "_zdn"))), 16n, 30n)),
    movdqaXx(11n, 13n)
  );
  const a9 = xaAsm(
    a8,
    label((p + "_a4")),
    movdquXm(5n, 4n, 448n),
    label((p + "_64")),
    cmpRi(1n, 64n),
    jcc("b", (p + "_16")),
    movdqaXx(0n, 11n)
  );
  const a10 = xaSimdPaddd(xaAsm(
    xaSimdPaddd(xaAsm(xaSimdPaddd(xaAsm(xaSimdPaddd(a9, 11n, 5n), movdqaXx(1n, 11n)), 11n, 5n), movdqaXx(2n, 11n)), 11n, 5n),
    movdqaXx(3n, 11n)
  ), 11n, 5n);
  const a11 = xaAsm(
    xaSimdEnc4(a10),
    movdquXm(4n, 6n, 0n),
    pxorXx(0n, 4n),
    movdquMx(7n, 0n, 0n),
    movdquXm(4n, 6n, 16n),
    pxorXx(1n, 4n),
    movdquMx(7n, 16n, 1n),
    movdquXm(4n, 6n, 32n),
    pxorXx(2n, 4n),
    movdquMx(7n, 32n, 2n),
    movdquXm(4n, 6n, 48n),
    pxorXx(3n, 4n),
    movdquMx(7n, 48n, 3n),
    addRi(6n, 64n),
    addRi(7n, 64n),
    subRi(1n, 64n),
    jmp((p + "_64")),
    label((p + "_16")),
    cmpRi(1n, 16n),
    jcc("b", (p + "_rem")),
    movdqaXx(0n, 11n)
  );
  const a12 = xaAsm(
    xaSimdEnc1(xaSimdPaddd(a11, 11n, 5n), 0n),
    movdquXm(4n, 6n, 0n),
    pxorXx(0n, 4n),
    movdquMx(7n, 0n, 0n),
    addRi(6n, 16n),
    addRi(7n, 16n),
    subRi(1n, 16n),
    jmp((p + "_16")),
    label((p + "_rem")),
    cmpRi(1n, 0n),
    jcc("e", (p + "_done")),
    movdqaXx(0n, 11n)
  );
  const a13 = xaAsm(
    xaSimdEnc1(a12, 0n),
    movdquMx(4n, 288n, 0n),
    xorRr(9n, 9n),
    label((p + "_cp")),
    movzxRm8(0n, 6n, 0n),
    movRr(10n, 4n),
    addRi(10n, 288n),
    addRr(10n, 9n),
    movzxRm8(2n, 10n, 0n),
    xorRr(0n, 2n),
    movMr8(7n, 0n, 0n),
    addRi(6n, 1n),
    addRi(7n, 1n),
    addRi(9n, 1n),
    cmpRr(9n, 1n),
    jcc("b", (p + "_cp")),
    label((p + "_done"))
  );
  return a13;
}

/** Derive auth_key ([rsp+240], xmm8) and enc_key ([rsp+256..287]) from key_gen_key + nonce, then expand enc_key and H^1..H^4. */
// local
function xaSimdSivSetup(acc: unknown): unknown {
  const a0 = xaSimdStq(xaAsm(acc, label("rt_aead_aes256_gcm_siv_hw"), push(3n), push(5n), push(14n), subRi(4n, 1120n)), 4n, 464n, 7n);
  const a1 = xaSimdAes256Expand(xaSimdLdq(a0, 7n, 7n, 0n), 7n, 0n);
  const a2 = xaAsm(
    xaSimdLdq(xaSimdLdq(a1, 0n, 4n, 464n), 6n, 0n, 8n),
    xorRr(0n, 0n),
    movMr32(4n, 288n, 0n),
    movRm32(0n, 6n, 0n),
    movMr32(4n, 292n, 0n),
    movRm32(0n, 6n, 4n),
    movMr32(4n, 296n, 0n),
    movRm32(0n, 6n, 8n),
    movMr32(4n, 300n, 0n)
  );
  const a3 = xaAsm(
    xaSimdStoreU32s(a2, 0n, 448n, [1n, 0n, 0n, 0n]),
    movdquXm(5n, 4n, 448n),
    movdquXm(0n, 4n, 288n),
    movdqaXx(1n, 0n)
  );
  const a4 = xaSimdPaddd(xaAsm(xaSimdPaddd(xaAsm(xaSimdPaddd(a3, 1n, 5n), movdqaXx(2n, 1n)), 2n, 5n), movdqaXx(3n, 2n)), 3n, 5n);
  const a5 = xaSimdPaddd(xaAsm(xaSimdPaddd(xaAsm(a4, movdqaXx(8n, 3n)), 8n, 5n), movdqaXx(9n, 8n)), 9n, 5n);
  const a6 = xaSimdEnc1(xaSimdEnc1(xaSimdEnc4(a5), 8n), 9n);
  const a7 = xaAsm(
    xaSimdPunpcklqdq(xaSimdPunpcklqdq(xaSimdPunpcklqdq(a6, 0n, 1n), 2n, 3n), 8n, 9n),
    movdquMx(4n, 240n, 0n),
    movdquMx(4n, 256n, 2n),
    movdquMx(4n, 272n, 8n)
  );
  const a8 = xaSimdAes256Expand(a7, 4n, 256n);
  const a9 = xaAsm(
    xaSimdStoreU32s(a8, 0n, 304n, [0n, -1040187392n, 0n, 0n]),
    movdquXm(7n, 4n, 304n),
    movdquXm(8n, 4n, 240n),
    movdquMx(4n, 320n, 8n),
    pshufdXxi(0n, 8n, 78n),
    pxorXx(0n, 8n),
    movdquMx(4n, 384n, 0n)
  );
  const a10 = xaAsm(
    xaSimdPvMul(a9, 9n, 8n, 8n),
    movdquMx(4n, 336n, 9n),
    pshufdXxi(0n, 9n, 78n),
    pxorXx(0n, 9n),
    movdquMx(4n, 400n, 0n)
  );
  const a11 = xaAsm(
    xaSimdPvMul(a10, 9n, 9n, 8n),
    movdquMx(4n, 352n, 9n),
    pshufdXxi(0n, 9n, 78n),
    pxorXx(0n, 9n),
    movdquMx(4n, 416n, 0n)
  );
  const a12 = xaAsm(
    xaSimdPvMul(a11, 9n, 9n, 8n),
    movdquMx(4n, 368n, 9n),
    pshufdXxi(0n, 9n, 78n),
    pxorXx(0n, 9n),
    movdquMx(4n, 432n, 0n)
  );
  return xaAsm(a12, pxorXx(10n, 10n));
}

/** Finalize POLYVAL length block, XOR nonce, mask bit 127, and encrypt under rk_enc into xmm10. */
// local
function xaSimdSivTag(acc: unknown): unknown {
  const a0 = xaSimdLdq(xaSimdLdq(xaSimdLdq(acc, 0n, 4n, 464n), 8n, 0n, 24n), 9n, 0n, 40n);
  const a1 = xaAsm(a0, shlRi(8n, 3n), shlRi(9n, 3n));
  const a2 = xaAsm(xaSimdStq(xaSimdStq(a1, 4n, 288n, 8n), 4n, 296n, 9n), movdquXm(0n, 4n, 288n), pxorXx(10n, 0n));
  const a3 = xaSimdPvMul(a2, 10n, 10n, 8n);
  const a4 = xaAsm(
    xaSimdLdq(xaSimdLdq(a3, 0n, 4n, 464n), 6n, 0n, 8n),
    movRm(8n, 6n, 0n),
    movMr(4n, 288n, 8n),
    movRm32(8n, 6n, 8n),
    movMr(4n, 296n, 8n),
    movdquXm(0n, 4n, 288n),
    pxorXx(10n, 0n)
  );
  const a5 = xaSimdPand(xaAsm(xaSimdStoreU32s(a4, 0n, 288n, [-1n, -1n, -1n, 2147483647n]), movdquXm(0n, 4n, 288n)), 10n, 0n);
  return xaSimdEnc1(a5, 10n);
}

/** Emit `rt_aead_aes256_gcm_siv_hw(rdi = ctx) -> rax = 1 ok / 0 tag mismatch`. */
// local
function xaRtAeadSivOnto(acc: unknown): unknown {
  const a0 = xaSimdSivSetup(acc);
  const a1 = xaAsm(xaSimdLdq(xaSimdLdq(a0, 0n, 4n, 464n), 8n, 0n, 64n), testRr(8n, 8n), jcc("ne", ".Lsiv_open"));
  const a2 = xaSimdPvBuf(xaSimdLdq(xaSimdLdq(xaSimdLdq(a1, 0n, 4n, 464n), 6n, 0n, 16n), 1n, 0n, 24n), ".Lsiv_sa");
  const a3 = xaSimdPvBuf(xaSimdLdq(xaSimdLdq(xaSimdLdq(a2, 0n, 4n, 464n), 6n, 0n, 32n), 1n, 0n, 40n), ".Lsiv_sp");
  const a4 = xaAsm(xaSimdSivTag(a3), movRm(0n, 4n, 464n), movRm(2n, 0n, 56n), movdquMx(2n, 0n, 10n));
  const a5 = xaSimdPor(xaAsm(
    xaSimdStoreU32s(a4, 0n, 288n, [0n, 0n, 0n, -2147483648n]),
    movdqaXx(11n, 10n),
    movdquXm(0n, 4n, 288n)
  ), 11n, 0n);
  const a6 = xaSimdSivCtr(xaSimdLdq(xaSimdLdq(xaSimdLdq(xaSimdLdq(a5, 0n, 4n, 464n), 6n, 0n, 32n), 1n, 0n, 40n), 7n, 0n, 48n), ".Lsiv_sc");
  const a7 = xaAsm(a6, movRi(8n, 1n), jmp(".Lsiv_exit"));
  const a8 = xaAsm(
    xaSimdLdq(xaSimdLdq(xaAsm(a7, label(".Lsiv_open")), 0n, 4n, 464n), 2n, 0n, 56n),
    movdquXm(11n, 2n, 0n)
  );
  const a9 = xaSimdPor(xaAsm(xaSimdStoreU32s(a8, 0n, 288n, [0n, 0n, 0n, -2147483648n]), movdquXm(0n, 4n, 288n)), 11n, 0n);
  const a10 = xaSimdSivCtr(xaSimdLdq(xaSimdLdq(xaSimdLdq(xaSimdLdq(a9, 0n, 4n, 464n), 6n, 0n, 32n), 1n, 0n, 40n), 7n, 0n, 48n), ".Lsiv_oc");
  const a11 = xaSimdPvBuf(xaAsm(
    xaSimdLdq(xaSimdLdq(xaSimdLdq(a10, 0n, 4n, 464n), 6n, 0n, 16n), 1n, 0n, 24n),
    pxorXx(10n, 10n)
  ), ".Lsiv_oa");
  const a12 = xaSimdPvBuf(xaSimdLdq(xaSimdLdq(xaSimdLdq(a11, 0n, 4n, 464n), 6n, 0n, 48n), 1n, 0n, 40n), ".Lsiv_op");
  const a13 = xaAsm(
    xaSimdSivTag(a12),
    movdquMx(4n, 288n, 10n),
    movRm(0n, 4n, 464n),
    movRm(2n, 0n, 56n),
    movRm(14n, 4n, 288n),
    movRm(3n, 4n, 296n)
  );
  const a14 = xaAsm(
    xaSimdXorqM(xaSimdXorqM(a13, 14n, 2n, 0n), 3n, 2n, 8n),
    movRi(8n, 1n),
    orRr(14n, 3n),
    jcc("e", ".Lsiv_exit")
  );
  const a15 = xaAsm(xaSimdLdq(xaSimdLdq(a14, 1n, 0n, 40n), 7n, 0n, 48n), xorRr(0n, 0n));
  const a16 = xaAsm(xaSimdEmit(a15, [243n, 170n]), xorRr(8n, 8n), label(".Lsiv_exit"));
  const a17 = xaSimdZeroXmms(xaSimdWipe16(xaAsm(a16, pxorXx(1n, 1n)), 0n, 70n), 0n);
  return xaAsm(
    a17,
    movRr(0n, 8n),
    xorRr(11n, 11n),
    xorRr(10n, 10n),
    xorRr(9n, 9n),
    xorRr(8n, 8n),
    xorRr(2n, 2n),
    xorRr(1n, 1n),
    xorRr(6n, 6n),
    xorRr(7n, 7n),
    addRi(4n, 1120n),
    pop(14n),
    pop(5n),
    pop(3n),
    ret()
  );
}

export function xaRtAeadSimdX64Ir(): unknown {
  return reverse(
    (() => {
      const __th_1 = null;
      const __th_2 = xaRtAeadChacha20Avx512Onto(__th_1);
      const __th_3 = xaRtSha512Avx512Onto(__th_2);
      return xaRtAeadSivOnto(__th_3);
    })()
  );
}

