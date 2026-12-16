// [Alien pure view (ts) | 89 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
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
function al_bytes(s: any): any { // UTF-8 bytes of a string; a lone surrogate U+DC80..U+DCFF stands for the raw byte 0x80..0xFF
  const out: number[] = [];
  for (const ch of s) {
    const c = ch.codePointAt(0)!;
    if (c >= 0xDC80 && c <= 0xDCFF) out.push(c - 0xDC00);
    else for (const b of new TextEncoder().encode(ch)) out.push(b);
  }
  return Uint8Array.from(out);
}
function al_len(v: any): any { // len: nil -> 0n, strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  if (v === null) return 0n;
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/**
 * Shared NEON BT.601 RGB->YCbCr 4-pixel helper (R=v3, G=v4, B=v5 8h -> Y=v28, Cb=v29, Cr=v30 8h).
 * Hoisted constants: v20=19595, v21=38470, v22=7471, v23=-27439, v24=32768, v25=8421375, v26=-11059, v27=-21709, v31=-5329.
 */
// local
function xaR5aYcc4Half(isHi: unknown, a: unknown): unknown {
  const uop = (al_truthy(isHi) ? 1863361536n : 789619712n);
  const nop = (al_truthy(isHi) ? 1314998272n : 241256448n);
  const __th_1 = a;
  const __th_2 = cons(xaR4aR2(uop, 16n, 3n), __th_1);
  const __th_3 = cons(xaR4aR2(uop, 17n, 4n), __th_2);
  const __th_4 = cons(xaR4aR2(uop, 18n, 5n), __th_3);
  const __th_5 = xaSbaS("v-mov 19 24;p0 19 16 20;p0 19 17 21;p0 19 18 22;r2 1328546816 19 19", __th_4);
  const __th_6 = cons(xaR4aR2(nop, 28n, 19n), __th_5);
  const __th_7 = xaSbaS("v-mov 19 25;p0 19 16 26;p0 19 17 27;p0 19 18 24;r2 1328546816 19 19", __th_6);
  const __th_8 = cons(xaR4aR2(nop, 29n, 19n), __th_7);
  const __th_9 = xaSbaS("v-mov 19 25;p0 19 16 24;p0 19 17 23;p0 19 18 31;r2 1328546816 19 19", __th_8);
  return cons(xaR4aR2(nop, 30n, 19n), __th_9);
}

/** Shared NEON RGB->YCbCr 8-pixel half-step from (v0=R, v1=G, v2=B 16b) -> v6=Y(16b), v7=Cb(16b), [sp+cr-off]=Cr(8b). */
// local
function xaR5aYccRow8(isHi: unknown, crOff: unknown, a: unknown): unknown {
  const uop = (al_truthy(isHi) ? 1862837248n : 789095424n);
  const qop = (al_truthy(isHi) ? 1847666688n : 773924864n);
  const __th_1 = xaR5aYcc4Half(true, xaR5aYcc4Half(null, (() => {
    const __th_1 = a;
    const __th_2 = cons(xaR4aR2(uop, 3n, 0n), __th_1);
    const __th_3 = cons(xaR4aR2(uop, 4n, 1n), __th_2);
    return cons(xaR4aR2(uop, 5n, 2n), __th_3);
  })()));
  const __th_2 = cons(xaR4aR2(qop, 6n, 28n), __th_1);
  const __th_3 = cons(xaR4aR2(qop, 7n, 29n), __th_2);
  const __th_4 = xaSbaS("q2 3 30", __th_3);
  return cons([sym("str-d"), 3n, 31n, (al_truthy(isHi) ? (crOff + 8n) : crOff)], __th_4);
}

/** Hoist BT.601 RGB->YCbCr constants into v20..v27, v31. */
// local
function xaR5aHoistRgbYcc(acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaR5aDupS4Full(20n, 19595n, __th_1);
  const __th_3 = xaR5aDupS4Full(21n, 38470n, __th_2);
  const __th_4 = xaR5aDupS4Full(22n, 7471n, __th_3);
  const __th_5 = xaR5aDupS4Full(23n, -27439n, __th_4);
  const __th_6 = xaR5aDupS4Full(24n, 32768n, __th_5);
  const __th_7 = xaR5aDupS4Full(25n, 8421375n, __th_6);
  const __th_8 = xaR5aDupS4Full(26n, -11059n, __th_7);
  const __th_9 = xaR5aDupS4Full(27n, -21709n, __th_8);
  return xaR5aDupS4Full(31n, -5329n, __th_9);
}

/**
 * Emit AArch64 NEON single-row color kernels: flt 9 bpp=3/4 (1:1 YCbCr->RGB24/RGBA32),
 * flt 10 bpp=3/4 (4:2:0 fancy row YCbCr->RGB24/RGBA32), and flt 11 bpp=11 (RGB24->4:2:0 strip pair).
 * Entry: x0=flt, x1=dp, x2=rp, x3=pp, x4=rb, x5=bpp, x15=fbm>>12. Uses only x0..x17, v0..v7, v16..v31!
 */
// local
function xaR5aColorRowOnto(acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaSbaS(
    "ci 0 9;bc eq .Lq2G;ci 0 11;bc eq .Lq2H;ci 0 10;bc ne .Lq2;ci 5 13;bc eq .Lq2I;ci 5 3;bc eq .Lq2J;ci 5 4;bc ne .Lq11;l .Lq2J;ai 8 4 1;ub 8 8 1 63;ci 8 10;bc lo .Lq2;ci 4 20;bc lo .Lq2;si 6 8 2;ub 6 6 3 63;ub 6 6 60 59;si 7 4 4;ub 7 7 4 63;ub 7 7 60 59;cr 7 6;bc hs .Lq2K;mr 6 7;l .Lq2K;cz 6 .Lq2;ar 9 3 8;ar 10 9 8;ar 11 10 8;ai 2 2 2;mr 12 6;ci 5 3;bc eq .Lq2L;ai 1 1 8;b .Lq2M;l .Lq2L;ai 1 1 6;l .Lq2M",
    __th_1
  );
  const __th_3 = xaR5aHoistJpegYcc(__th_2);
  const __th_4 = xaSbaS(
    "mz 14 3 0;q8 26 14;q3 25 14;movn 14 2039 0;q3 27 14;movn 13 0 0;q3 24 13;mz 14 255 0;q8 19 14;l .Lq2N",
    __th_3
  );
  const __th_5 = xaR5aFancyCh(3n, 9n, 4n, 5n, true, __th_4);
  const __th_6 = xaR5aFancyCh(10n, 11n, 6n, 7n, true, __th_5);
  const __th_7 = xaSbaS("q7 0 2;q5 1 0;q1 0 0", __th_6);
  const __th_8 = xaR5aJpegYcc8(0n, 4n, 6n, __th_7);
  const __th_9 = xaSbaS("q2 16 28;q2 17 29;q2 18 30", __th_8);
  const __th_10 = xaR5aJpegYcc8(1n, 5n, 7n, __th_9);
  const __th_11 = xaSbaS(
    "q6 16 28;q6 17 29;q6 18 30;ci 5 4;bc eq .Lq2O;ru 1285505072;b .Lq2P;l .Lq2O;ru 1285488688;l .Lq2P;si 12 12 16;nz 12 .Lq2N;mr 0 6;b .Lq9;l .Lq2G;ci 5 3;bc eq .Lq2Q;ci 5 4;bc ne .Lq2;l .Lq2Q;ub 6 4 4 63;ub 6 6 60 59;cz 6 .Lq2;ar 9 3 4;mr 12 6",
    __th_10
  );
  const __th_12 = xaR5aHoistJpegYcc(__th_11);
  const __th_13 = xaSbaS(
    "mz 14 128 0;q3 26 14;mz 14 255 0;q8 19 14;l .Lq2R;q7 0 2;q5 1 0;q1 0 0;q7 4 3;q5 5 4;q1 4 4;v-sub h8 4 4 26;v-sub h8 5 5 26;q7 6 9;q5 7 6;q1 6 6;v-sub h8 6 6 26;v-sub h8 7 7 26",
    __th_12
  );
  const __th_14 = xaR5aJpegYcc8(0n, 4n, 6n, __th_13);
  const __th_15 = xaSbaS("q2 16 28;q2 17 29;q2 18 30", __th_14);
  const __th_16 = xaR5aJpegYcc8(1n, 5n, 7n, __th_15);
  return xaSbaS(
    "q6 16 28;q6 17 29;q6 18 30;ci 5 4;bc eq .Lq2S;ru 1285505072;b .Lq2T;l .Lq2S;ru 1285488688;l .Lq2T;si 12 12 16;nz 12 .Lq2R;mr 0 6;b .Lq9",
    __th_16
  );
}

/**
 * Emit AArch64 NEON `flt 11 bpp=11` RGB24 -> 4:2:0 YCbCr strip pair (16px/iter, exact +1/+2 chroma bias).
 * Entry: x1=y0p, x2=s0p, x3=s1p, x4=rb, x5=bpp, x15=fbm>>12 (bits 0..3=cr, bits 4..27=pw_s).
 */
// local
function xaR5aColorRgb420Onto(acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaSbaS(
    "l .Lq2H;ci 5 11;bc ne .Lq2;ub 17 4 4 63;ub 17 17 60 59;cz 17 .Lq2;si 31 31 64;ub 7 15 0 3;ub 8 15 4 27;ar 9 1 8;mul 10 7 8;sr 10 1 10;mul 11 7 8;sr 10 10 11;al 10 10 8 4;ub 11 8 1 63;mul 11 7 11;ar 10 10 11;al 11 10 8 2",
    __th_1
  );
  const __th_3 = xaR5aHoistRgbYcc(__th_2);
  const __th_4 = xaSbaS("mr 12 17;l .Lq2U;mr 6 2;ru 1279279296", __th_3);
  const __th_5 = xaR5aYccRow8(null, 16n, __th_4);
  const __th_6 = xaR5aYccRow8(true, 16n, __th_5);
  const __th_7 = xaSbaS("sq 6 1 0;sq 7 31 0;mr 6 3;ru 1279279296", __th_6);
  const __th_8 = xaR5aYccRow8(null, 48n, __th_7);
  const __th_9 = xaR5aYccRow8(true, 48n, __th_8);
  return xaSbaS(
    "sq 6 9 0;mz 14 1 0;movk 14 2 1;q9 19 14;lq 0 31 0;lq 1 31 16;lq 3 31 48;r2 1847601152 0 0;r2 1847601152 2 7;r3 1314948096 0 0 2;r3 1314948096 0 0 19;r2 252609536 0 0;str-d 0 10 0;r2 1847601152 1 1;r2 1847601152 3 3;r3 1314948096 1 1 3;r3 1314948096 1 1 19;r2 252609536 1 1;str-d 1 11 0;ai 1 1 16;ai 9 9 16;ai 2 2 48;ai 3 3 48;ai 10 10 8;ai 11 11 8;si 12 12 16;nz 12 .Lq2U;ai 31 31 64;mr 0 17;b .Lq9",
    __th_9
  );
}

/**
 * Helper: emit AArch64 block address & table setup for flt=16 modes 0..9 with fast `mode == 0` (4:2:0) branch.
 * Leaves x14=bs, x15=qzz, x10=htab_dc directly in registers (zero per-block [sp+648/656/664/752] spills!).
 */
// local
function xaR5aJdecBlkAddr(acc: unknown): unknown {
  const __th_1 = acc;
  return xaSbaS(
    "l .Lq2W;lx 1 31 512;lx 7 31 616;lx 9 31 744;nz 9 .Lq6y;mz 14 8 0;ci 7 4;bc hs .Lq6z;al 6 19 26 4;ub 2 7 0 0;al 6 6 2 3;tbz 7 1 .Lqu;al 6 6 1 3;b .Lqu;l .Lq6z;al 6 19 26 3;al 6 6 1 4;ci 7 4;bc eq .Lq36;al 6 6 1 2;b .Lq36;l .Lq6y;ci 9 4;bc hs .Lq2X;ci 7 4;bc hs .Lq2Y;mz 10 4 0;sr 10 10 9;lv 0 26 10;ar 6 19 0;si 10 10 1;mz 14 1 0;lv 14 14 10;ub 2 7 0 0;lv 2 2 10;ar 6 6 2;ci 7 2;bc lo .Lqu;lv 2 1 10;ar 6 6 2;l .Lqu;sx 6 31 632;sx 1 31 640;sx 31 31 624;add-i12 15 21 4;mr 10 21;b .Lq2Z;l .Lq2X;ci 9 5;bc eq .Lq30;mz 10 3 0;ci 9 7;bc lo .Lq31;mz 10 9 0;sr 10 10 9;l .Lq31;mz 14 1 0;lv 14 14 10;lv 0 26 10;ar 6 19 0;cz 7 .Lqu;lv 2 1 10;ar 6 6 2;ci 7 1;bc eq .Lq32;ar 6 6 1;l .Lq32;ar 1 1 1;ai 7 7 3;b .Lqv;l .Lq30;mz 14 8 0;ci 7 2;bc hs .Lq33;al 6 19 26 4;al 6 6 7 3;b .Lqu;l .Lq33;al 6 19 26 3;al 6 6 1 3;ci 7 2;bc eq .Lq34;al 6 6 1 2;l .Lq34;ub 1 1 1 63;ai 7 7 2;b .Lqv;l .Lq2Y;mz 10 4 0;sr 10 10 9;lv 0 26 10;ar 6 19 0;lv 2 1 10;ar 6 6 2;ci 7 4;bc eq .Lq37;ar 6 6 1;l .Lq37;mz 14 1 0;lv 14 14 10;ar 1 1 1;b .Lqv;l .Lq36;ub 1 1 1 63;l .Lqv;sx 6 31 632;sx 1 31 640;si 7 7 3;sx 7 31 624;add-i12 15 21 4;ai 15 15 256;add-i12 10 21 2;l .Lq2Z",
    __th_1
  );
}

/** In-register 4x4 s32 NEON transpose: (va,vb,vc,vd) -> transposed in place using scratch (t0,t1,t2,t3). */
// local
function xaR5aTrn4x4(acc: unknown, a: unknown, b: unknown, c: unknown, d: unknown, t0: unknown, t1: unknown, t2: unknown, t3: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = cons(xaR4aR3(1317021696n, t0, a, b), __th_1);
  const __th_3 = cons(xaR4aR3(1317038080n, t1, a, b), __th_2);
  const __th_4 = cons(xaR4aR3(1317021696n, t2, c, d), __th_3);
  const __th_5 = cons(xaR4aR3(1317038080n, t3, c, d), __th_4);
  const __th_6 = cons(xaR4aR3(1321216000n, a, t0, t2), __th_5);
  const __th_7 = cons(xaR4aR3(1321216000n, b, t1, t3), __th_6);
  const __th_8 = cons(xaR4aR3(1321232384n, c, t0, t2), __th_7);
  return cons(xaR4aR3(1321232384n, d, t1, t3), __th_8);
}

/** Load 4x4 s32 quadrant from [sp+src+0,32,64,96], transpose via NEON trn1/trn2, store to [sp+dst+0,32,64,96]. */
// local
function xaR5aTrnQuad(acc: unknown, src: unknown, dst: unknown): unknown {
  const __th_1 = xaR5aTrn4x4((() => {
    const __th_1 = acc;
    const __th_2 = cons([sym("ldr-q"), 0n, 31n, src], __th_1);
    const __th_3 = cons([sym("ldr-q"), 1n, 31n, (src + 32n)], __th_2);
    const __th_4 = cons([sym("ldr-q"), 2n, 31n, (src + 64n)], __th_3);
    return cons([sym("ldr-q"), 3n, 31n, (src + 96n)], __th_4);
  })(), 0n, 1n, 2n, 3n, 4n, 5n, 6n, 7n);
  const __th_2 = cons([sym("str-q"), 0n, 31n, dst], __th_1);
  const __th_3 = cons([sym("str-q"), 1n, 31n, (dst + 32n)], __th_2);
  const __th_4 = cons([sym("str-q"), 2n, 31n, (dst + 64n)], __th_3);
  return cons([sym("str-q"), 3n, 31n, (dst + 96n)], __th_4);
}

/** Encode ARMv8 unaligned 128-bit load `ldur qVt, [xRn, #imm9]` (-256 <= imm9 <= 255). */
// local
function xaR5aLdurQ(vt: unknown, rn: unknown, imm9: unknown, acc: unknown): unknown {
  return cons(
    [sym("raw-u32"), (1019215872n | (al_wrap(((imm9 & 511n) << 12n)) | (al_wrap((rn << 5n)) | vt)))],
    acc
  );
}

/** Hoist 32-bit SWAR 0xFF constants into x12 (0x01010101) and x13 (0x80808080). */
// local
function xaR5aHoistSwarFf(acc: unknown): unknown {
  return xaSbaS("mz 12 257 0;movk 12 257 1;mz 13 32896 0;movk 13 32896 1", acc);
}

/** Hoist 64-bit SWAR 0xFF constants into x12 (0x0101010101010101) and x13 (0x8080808080808080) for 48-bit baseline refill. */
// local
function xaR5aHoistSwarFf64(acc: unknown): unknown {
  return xaSbaS(
    "mz 12 257 0;movk 12 257 1;movk 12 257 2;movk 12 257 3;mz 13 32896 0;movk 13 32896 1;movk 13 32896 2;movk 13 32896 3",
    acc
  );
}

/** Save or restore callee-saved NEON d8..d15 at [sp+off .. off+56] (`op` = 'str-d or 'ldr-d). */
// local
function xaR5aLdstD8(op: unknown, off: unknown, k: unknown, acc: unknown): unknown {
  if ((k >= 8n)) {
    return acc;
  } else {
    return xaR5aLdstD8(op, off, (k + 1n), cons([op, (8n + k), 31n, (off + (k * 8n))], acc));
  }
}

/** Hoist all 11 IJG 8x8 FDCT .4s constants into v8..v15, v29..v31 ONCE per call (used by fdct8x8 and jenc). */
// local
function xaR5aIdct8LoadK(acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaR5aDupS4(8n, 4433n, __th_1);
  const __th_3 = xaR5aDupS4(9n, -10704n, __th_2);
  const __th_4 = xaR5aDupS4(10n, 10703n, __th_3);
  const __th_5 = xaR5aDupS4(11n, -11363n, __th_4);
  const __th_6 = xaR5aDupS4(12n, 9633n, __th_5);
  const __th_7 = xaR5aDupS4(13n, -6436n, __th_6);
  const __th_8 = xaR5aDupS4(14n, 2260n, __th_7);
  const __th_9 = xaR5aDupS4(15n, 2261n, __th_8);
  const __th_10 = xaR5aDupS4(29n, -11362n, __th_9);
  const __th_11 = xaR5aDupS4(30n, 6437n, __th_10);
  return xaR5aDupS4(31n, -2259n, __th_11);
}

/** Pack all 11 signed 16-bit IJG 8x8 IDCT constants into just TWO NEON regs v8.8h and v9.8h (uses [sp+0..31] scratch). */
// local
function xaR5aIdct8LoadH8(acc: unknown): unknown {
  return xaSbaS(
    "mz 14 4433 0;movk 14 54832 1;movk 14 10703 2;movk 14 54173 3;sx 14 31 0;mz 14 9633 0;movk 14 59100 1;movk 14 2260 2;movk 14 2261 3;sx 14 31 8;mz 14 54174 0;movk 14 6437 1;movk 14 63277 2;sx 14 31 16;sx 31 31 24;lq 8 31 0;lq 9 31 16",
    acc
  );
}

/** Encode indexed widening multiply/acc `Vd.4s, Vn.4h/8h, Vm.h[idx]` (vm in 0..15; base = smull/smlal/smlsl lo/hi). */
// local
function xaR5aMe(base: unknown, vd: unknown, vn: unknown, vm: unknown, idx: unknown, acc: unknown): unknown {
  return cons(
    [
      sym("raw-u32"),
      (base | (al_wrap((((idx >> 1n) & 1n) << 21n)) | (al_wrap(((idx & 1n) << 20n)) | (al_wrap((vm << 16n)) | (al_wrap(((idx >> 2n) << 11n)) | (al_wrap((vn << 5n)) | vd))))))
    ],
    acc
  );
}

/** Emit 8 butterfly + narrow (`rshrn #11` in Pass 1 or `shrn #16` in Pass 2) ops from (v22..v25, v26..v29) -> v10..v17. */
// local
function xaR5aIdct8BfNar(nop: unknown, acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaSbaS("a 30 22 29", __th_1);
  const __th_3 = cons(xaR4aR2(nop, 10n, 30n), __th_2);
  const __th_4 = xaSbaS("s 30 22 29", __th_3);
  const __th_5 = cons(xaR4aR2(nop, 17n, 30n), __th_4);
  const __th_6 = xaSbaS("a 30 24 28", __th_5);
  const __th_7 = cons(xaR4aR2(nop, 11n, 30n), __th_6);
  const __th_8 = xaSbaS("s 30 24 28", __th_7);
  const __th_9 = cons(xaR4aR2(nop, 16n, 30n), __th_8);
  const __th_10 = xaSbaS("a 30 25 27", __th_9);
  const __th_11 = cons(xaR4aR2(nop, 12n, 30n), __th_10);
  const __th_12 = xaSbaS("s 30 25 27", __th_11);
  const __th_13 = cons(xaR4aR2(nop, 15n, 30n), __th_12);
  const __th_14 = xaSbaS("a 30 23 26", __th_13);
  const __th_15 = cons(xaR4aR2(nop, 13n, 30n), __th_14);
  const __th_16 = xaSbaS("s 30 23 26", __th_15);
  return cons(xaR4aR2(nop, 14n, 30n), __th_16);
}

/** Emit one 4-col half (hi? = nil -> lo4, t -> hi4) of full 8x8 `smull/smlal` IDCT from v0..v7 -> v10..v17. */
// local
function xaR5aIdct8FullHalf(hiP: unknown, p2P: unknown, acc: unknown): unknown {
  const mu = (al_truthy(hiP) ? 1329635328n : 255893504n);
  const ma = (al_truthy(hiP) ? 1329602560n : 255860736n);
  const ms = (al_truthy(hiP) ? 1329618944n : 255877120n);
  const sa = (al_truthy(hiP) ? 1314914304n : 241172480n);
  const ss = (al_truthy(hiP) ? 1314922496n : 241180672n);
  const nop = (
    al_truthy(p2P)
      ? (al_truthy(hiP) ? 1326482432n : 252740608n)
      : (al_truthy(hiP) ? 1326812160n : 253070336n)
  );
  const a0 = (() => {
    const __th_1 = acc;
    const __th_2 = cons(xaR4aR3(sa, 18n, 0n, 4n), __th_1);
    const __th_3 = xaSbaS("r2 1328370688 18 18", __th_2);
    const __th_4 = cons(xaR4aR3(ss, 19n, 0n, 4n), __th_3);
    const __th_5 = xaSbaS("r2 1328370688 19 19", __th_4);
    const __th_6 = xaR5aMe(mu, 20n, 2n, 8n, 0n, __th_5);
    const __th_7 = xaR5aMe(ma, 20n, 6n, 8n, 1n, __th_6);
    const __th_8 = xaR5aMe(mu, 21n, 6n, 8n, 0n, __th_7);
    const __th_9 = xaR5aMe(ma, 21n, 2n, 8n, 2n, __th_8);
    return xaSbaS("a 22 18 21;s 23 18 21;a 24 19 20;s 25 19 20", __th_9);
  })();
  const a1 = (al_truthy(p2P) ? xaSbaS("a 22 22 31;a 23 23 31;a 24 24 31;a 25 25 31", a0) : a0);
  const __th_1 = a1;
  const __th_2 = xaR5aMe(mu, 26n, 7n, 8n, 3n, __th_1);
  const __th_3 = xaR5aMe(ma, 26n, 5n, 8n, 4n, __th_2);
  const __th_4 = xaR5aMe(ma, 26n, 3n, 8n, 5n, __th_3);
  const __th_5 = xaR5aMe(ma, 26n, 1n, 8n, 6n, __th_4);
  const __th_6 = xaR5aMe(mu, 27n, 7n, 8n, 4n, __th_5);
  const __th_7 = xaR5aMe(ma, 27n, 5n, 8n, 7n, __th_6);
  const __th_8 = xaR5aMe(ma, 27n, 3n, 9n, 0n, __th_7);
  const __th_9 = xaR5aMe(ma, 27n, 1n, 9n, 1n, __th_8);
  const __th_10 = xaR5aMe(mu, 28n, 7n, 8n, 5n, __th_9);
  const __th_11 = xaR5aMe(ma, 28n, 5n, 9n, 0n, __th_10);
  const __th_12 = xaR5aMe(ma, 28n, 3n, 9n, 2n, __th_11);
  const __th_13 = xaR5aMe(ma, 28n, 1n, 8n, 4n, __th_12);
  const __th_14 = xaR5aMe(mu, 29n, 7n, 8n, 6n, __th_13);
  const __th_15 = xaR5aMe(ma, 29n, 5n, 9n, 1n, __th_14);
  const __th_16 = xaR5aMe(ma, 29n, 3n, 8n, 4n, __th_15);
  const __th_17 = xaR5aMe(ms, 29n, 1n, 8n, 3n, __th_16);
  return xaR5aIdct8BfNar(nop, __th_17);
}

/** Emit one 4-col half of 4x4-sparse (`r4..r7 == 0`) 8x8 `smull/smlal` IDCT from v0..v3 -> v10..v17. */
// local
function xaR5aIdct8Sp4Half(hiP: unknown, p2P: unknown, acc: unknown): unknown {
  const mu = (al_truthy(hiP) ? 1329635328n : 255893504n);
  const ma = (al_truthy(hiP) ? 1329602560n : 255860736n);
  const ms = (al_truthy(hiP) ? 1329618944n : 255877120n);
  const sx = (al_truthy(hiP) ? 1326490624n : 252748800n);
  const nop = (
    al_truthy(p2P)
      ? (al_truthy(hiP) ? 1326482432n : 252740608n)
      : (al_truthy(hiP) ? 1326812160n : 253070336n)
  );
  const a0 = (() => {
    const __th_1 = acc;
    const __th_2 = cons(xaR4aR2(sx, 18n, 0n), __th_1);
    const __th_3 = xaSbaS("r2 1328370688 18 18", __th_2);
    const __th_4 = xaR5aMe(mu, 20n, 2n, 8n, 0n, __th_3);
    const __th_5 = xaR5aMe(mu, 21n, 2n, 8n, 2n, __th_4);
    return xaSbaS("a 22 18 21;s 23 18 21;a 24 18 20;s 25 18 20", __th_5);
  })();
  const a1 = (al_truthy(p2P) ? xaSbaS("a 22 22 31;a 23 23 31;a 24 24 31;a 25 25 31", a0) : a0);
  const __th_1 = a1;
  const __th_2 = xaR5aMe(mu, 26n, 3n, 8n, 5n, __th_1);
  const __th_3 = xaR5aMe(ma, 26n, 1n, 8n, 6n, __th_2);
  const __th_4 = xaR5aMe(mu, 27n, 3n, 9n, 0n, __th_3);
  const __th_5 = xaR5aMe(ma, 27n, 1n, 9n, 1n, __th_4);
  const __th_6 = xaR5aMe(mu, 28n, 3n, 9n, 2n, __th_5);
  const __th_7 = xaR5aMe(ma, 28n, 1n, 8n, 4n, __th_6);
  const __th_8 = xaR5aMe(mu, 29n, 3n, 8n, 4n, __th_7);
  const __th_9 = xaR5aMe(ms, 29n, 1n, 8n, 3n, __th_8);
  return xaR5aIdct8BfNar(nop, __th_9);
}

/** Emit in-register 8x4 -> 4x8 i16 transpose (v10..v17 low 4h -> v0..v3 full 8h; 20 ops, zero stack!). */
// local
function xaR5aTrn8x4I16(acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaSbaS(
    "r3 239085568 18 10 11;r3 239101952 19 10 11;r3 239085568 20 12 13;r3 239101952 21 12 13",
    __th_1
  );
  const __th_3 = xaSbaS(
    "r3 239085568 22 14 15;r3 239101952 23 14 15;r3 239085568 24 16 17;r3 239101952 25 16 17",
    __th_2
  );
  const __th_4 = xaSbaS(
    "r3 243279872 26 18 20;r3 243279872 27 22 24;r3 243279872 28 19 21;r3 243279872 29 23 25",
    __th_3
  );
  const __th_5 = xaSbaS(
    "r3 243296256 4 18 20;r3 243296256 5 22 24;r3 243296256 6 19 21;r3 243296256 7 23 25",
    __th_4
  );
  return xaSbaS(
    "r3 1321216000 0 26 27;r3 1321216000 1 28 29;r3 1321216000 2 4 5;r3 1321216000 3 6 7",
    __th_5
  );
}

/** Emit 8 rows of `sqshrun.8b v[r], v[r], #2; str d[r], [x0]` + stride advance `x0 += x1`. */
// local
function xaR5aIdct8St8Rows(r: unknown, acc: unknown): unknown {
  if ((r >= 8n)) {
    return acc;
  } else {
    const a0 = (() => {
      const __th_1 = acc;
      const __th_2 = cons(xaR4aR2(789480448n, r, r), __th_1);
      return cons([sym("str-d"), r, 0n, 0n], __th_2);
    })();
    return xaR5aIdct8St8Rows((r + 1n), ((r < 7n) ? xaSbaS("ar 0 0 1", a0) : a0));
  }
}

/** Emit 8 loads of 16-bit halfwords from `[x2 + step*r]` into lane 0 of `v0..v7` (step = 16 for col0, 2 for row0). */
// local
function xaR5aLdh8X2(step: unknown, r: unknown, acc: unknown): unknown {
  if ((r >= 8n)) {
    return acc;
  } else {
    return xaR5aLdh8X2(step, (r + 1n), cons([sym("raw-u32"), (2101346368n | (al_wrap((((r * step) >> 1n) << 10n)) | r))], acc));
  }
}

/** Emit 8 rows of `dup v1.8b, v0.b[r]; str d1, [x0]` (+ `x0 += x1`) for col0-only blocks. */
// local
function xaR5aSt8Col0(r: unknown, acc: unknown): unknown {
  if ((r >= 8n)) {
    return acc;
  } else {
    const a0 = (() => {
      const __th_1 = acc;
      const __th_2 = cons([sym("raw-u32"), (234882049n | al_wrap(((al_wrap((r << 1n)) | 1n) << 16n)))], __th_1);
      return cons([sym("str-d"), 1n, 0n, 0n], __th_2);
    })();
    return xaR5aSt8Col0((r + 1n), ((r < 7n) ? xaSbaS("ar 0 0 1", a0) : a0));
  }
}

/** Emit 8 identical row stores `str d0, [x0]` (+ `x0 += x1`) for row0-only blocks. */
// local
function xaR5aSt8Row0(r: unknown, acc: unknown): unknown {
  if ((r >= 8n)) {
    return acc;
  } else {
    const a0 = cons([sym("str-d"), 0n, 0n, 0n], acc);
    return xaR5aSt8Row0((r + 1n), ((r < 7n) ? xaSbaS("ar 0 0 1", a0) : a0));
  }
}

/** Pack lane 0 of `v10..v17` into `v0.8h` in 7 NEON transpose instructions. */
// local
function xaR5aPackL0H8(acc: unknown): unknown {
  return xaSbaS(
    "r3 239085568 18 10 11;r3 239085568 19 12 13;r3 239085568 20 14 15;r3 239085568 21 16 17;r3 243279872 18 18 19;r3 243279872 20 20 21;r3 1321216000 0 18 20",
    acc
  );
}

/**
 * Emit zero-stack in-register NEON 8x8 IDCT family: `.Lqw` (full), `.Lqw_t4` (top-4 rows), `.Lqw4` (4x4),
 * `.Lqw_l4` (left-4 cols), `.Lqw_c0` (col 0 only), `.Lqw_r0` (row 0 only), sharing `.Lqw_p2`/`.Lqw4_p2`/`.Lqw_fin`!
 */
// local
function xaR5aIdct8InregOnto(acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaSbaS("l .Lqw", __th_1);
  const __th_3 = xaR5aLdq8(0n, 2n, 0n, 0n, __th_2);
  const __th_4 = xaR5aIdct8FullHalf(null, null, __th_3);
  const __th_5 = xaR5aIdct8FullHalf(true, null, __th_4);
  const __th_6 = xaSbaS("l .Lqw_p2", __th_5);
  const __th_7 = xaR5aTrn8x8I16(10n, 0n, __th_6);
  const __th_8 = xaSbaS("mz 14 514 1;q9 31 14", __th_7);
  const __th_9 = xaR5aIdct8FullHalf(null, true, __th_8);
  const __th_10 = xaR5aIdct8FullHalf(true, true, __th_9);
  const __th_11 = xaSbaS("l .Lqw_fin", __th_10);
  const __th_12 = xaR5aTrn8x8I16(10n, 0n, __th_11);
  const __th_13 = xaR5aIdct8St8Rows(0n, __th_12);
  const __th_14 = xaSbaS("ret;l .Lqw_t4;lq 0 2 0;lq 1 2 16;lq 2 2 32;lq 3 2 48", __th_13);
  const __th_15 = xaR5aIdct8Sp4Half(null, null, __th_14);
  const __th_16 = xaR5aIdct8Sp4Half(true, null, __th_15);
  const __th_17 = xaSbaS("b .Lqw_p2;l .Lqw4;ldr-d 0 2 0;ldr-d 1 2 16;ldr-d 2 2 32;ldr-d 3 2 48", __th_16);
  const __th_18 = xaR5aIdct8Sp4Half(null, null, __th_17);
  const __th_19 = xaSbaS("l .Lqw4_p2", __th_18);
  const __th_20 = xaR5aTrn8x4I16(__th_19);
  const __th_21 = xaSbaS("mz 14 514 1;q9 31 14", __th_20);
  const __th_22 = xaR5aIdct8Sp4Half(null, true, __th_21);
  const __th_23 = xaR5aIdct8Sp4Half(true, true, __th_22);
  const __th_24 = xaSbaS(
    "b .Lqw_fin;l .Lqw_l4;ldr-d 0 2 0;ldr-d 1 2 16;ldr-d 2 2 32;ldr-d 3 2 48;ldr-d 4 2 64;ldr-d 5 2 80;ldr-d 6 2 96;ldr-d 7 2 112",
    __th_23
  );
  const __th_25 = xaR5aIdct8FullHalf(null, null, __th_24);
  const __th_26 = xaSbaS("b .Lqw4_p2;l .Lqw_c0", __th_25);
  const __th_27 = xaR5aLdh8X2(16n, 0n, __th_26);
  const __th_28 = xaR5aIdct8FullHalf(null, null, __th_27);
  const __th_29 = xaR5aPackL0H8(__th_28);
  const __th_30 = xaSbaS(
    "qb 1 0;qc 2 0;r2 253463552 0 1;r2 1327205376 0 2;mz 14 128 0;q3 1 14;v-add h8 0 0 1;q2 0 0",
    __th_29
  );
  const __th_31 = xaR5aSt8Col0(0n, __th_30);
  const __th_32 = xaSbaS("ret;l .Lqw_r0", __th_31);
  const __th_33 = xaR5aLdh8X2(2n, 0n, __th_32);
  const __th_34 = xaSbaS("mz 14 32768 0;movk 14 128 1;q9 31 14", __th_33);
  const __th_35 = xaR5aIdct8FullHalf(null, true, __th_34);
  const __th_36 = xaR5aPackL0H8(__th_35);
  const __th_37 = xaSbaS("q2 0 0", __th_36);
  const __th_38 = xaR5aSt8Row0(0n, __th_37);
  return xaSbaS("ret", __th_38);
}

/** Stage 1 of 8x8 i16 transpose: 4 pairs of trn1/trn2 .8h. */
// local
function xaR5aTrn8S1(s: unknown, d: unknown, k: unknown, acc: unknown): unknown {
  if ((k >= 8n)) {
    return acc;
  } else {
    return xaR5aTrn8S1(s, d, (k + 2n), cons(
      xaR4aR3(1312843776n, (d + k + 1n), (s + k), (s + k + 1n)),
      cons(xaR4aR3(1312827392n, (d + k), (s + k), (s + k + 1n)), acc)
    ));
  }
}

/** Stage 2 of 8x8 i16 transpose: 2 quads of trn1/trn2 .4s. */
// local
function xaR5aTrn8S2(s: unknown, d: unknown, k: unknown, acc: unknown): unknown {
  if ((k >= 8n)) {
    return acc;
  } else {
    return xaR5aTrn8S2(s, d, (k + 4n), (() => {
      const __th_1 = acc;
      const __th_2 = cons(xaR4aR3(1317021696n, (d + k), (s + k), (s + k + 2n)), __th_1);
      const __th_3 = cons(xaR4aR3(1317021696n, (d + k + 1n), (s + k + 1n), (s + k + 3n)), __th_2);
      const __th_4 = cons(xaR4aR3(1317038080n, (d + k + 2n), (s + k), (s + k + 2n)), __th_3);
      return cons(xaR4aR3(1317038080n, (d + k + 3n), (s + k + 1n), (s + k + 3n)), __th_4);
    })());
  }
}

/** Stage 3 of 8x8 i16 transpose: 4 pairs of trn1/trn2 .2d. */
// local
function xaR5aTrn8S3(s: unknown, d: unknown, k: unknown, acc: unknown): unknown {
  if ((k >= 4n)) {
    return acc;
  } else {
    return xaR5aTrn8S3(s, d, (k + 1n), cons(
      xaR4aR3(1321232384n, (d + k + 4n), (s + k), (s + k + 4n)),
      cons(xaR4aR3(1321216000n, (d + k), (s + k), (s + k + 4n)), acc)
    ));
  }
}

/** Emit in-register 8x8 i16 NEON transpose from v[src..src+7] -> v[dst..dst+7] (24 ops, zero extra regs!). */
// local
function xaR5aTrn8x8I16(src: unknown, dst: unknown, acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaR5aTrn8S1(src, dst, 0n, __th_1);
  const __th_3 = xaR5aTrn8S2(dst, src, 0n, __th_2);
  return xaR5aTrn8S3(src, dst, 0n, __th_3);
}

/** Emit shared byte-by-byte slow JPEG bitbuffer refill subroutine `.Lqm` (x2=send_ptr, x22=src, x24=bb, x25=bc). */
// local
function xaR5aJdecSlowRefillOnto(acc: unknown): unknown {
  return xaSbaS(
    "l .Lqm;ci 25 52;bc hi .Lq06;cr 22 2;bc hs .Lq06;lb 0 22 0;ai 22 22 1;ci 0 255;bc ne .Lq38;cr 22 2;bc hs .Lq07;lb 6 22 0;nz 6 .Lq07;ai 22 22 1;l .Lq38;mz 1 56 0;sr 1 1 25;lv 0 0 1;or 24 24 0;ai 25 25 8;b .Lqm;l .Lq07;si 22 22 1;l .Lq06;ret",
    acc
  );
}

/** Emit one unaligned diagonal pair load + ext for 15-diagonal NEON inverse zigzag. */
// local
function xaR5aIzzPair(base: unknown, dst: unknown, lo: unknown, hi: unknown, imm: unknown, acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaR5aLdurQ(0n, 31n, (base + lo), __th_1);
  const __th_3 = xaR5aLdurQ(1n, 31n, (base + hi), __th_2);
  return cons([sym("v-ext"), dst, 0n, 1n, imm], __th_3);
}

/** Cyclic left-rotate transposed rows v[r] by 2*r bytes and store to [sp+out+16*r] (r=1..7). */
// local
function xaR5aIzzRotSt(out: unknown, r: unknown, acc: unknown): unknown {
  if ((r >= 8n)) {
    return acc;
  } else {
    return xaR5aIzzRotSt(out, (r + 1n), cons([sym("str-q"), r, 31n, (out + (r * 16n))], cons([sym("v-ext"), r, r, r, (r * 2n)], acc)));
  }
}

/** Emit 15-diagonal in-register NEON 8x8 i16 inverse zigzag from [sp+base..base+127] -> [sp+out..out+127] (preserves v8..v15,v29..v31!). */
// local
function xaR5aIzz16Load(base: unknown, out: unknown, acc: unknown): unknown {
  const a1 = (() => {
    const __th_1 = acc;
    const __th_2 = xaR5aIzzPair(base, 16n, 70n, 0n, 2n, __th_1);
    const __th_3 = xaR5aIzzPair(base, 17n, -10n, 86n, 12n, __th_2);
    const __th_4 = xaR5aIzzPair(base, 18n, 92n, 6n, 6n, __th_3);
    const __th_5 = xaR5aIzzPair(base, 19n, 4n, 108n, 8n, __th_4);
    const __th_6 = xaR5aIzzPair(base, 20n, 106n, 20n, 10n, __th_5);
    const __th_7 = xaR5aIzzPair(base, 21n, 26n, 122n, 4n, __th_6);
    const __th_8 = xaR5aIzzPair(base, 22n, 112n, 42n, 14n, __th_7);
    const __th_9 = xaR5aLdurQ(23n, 31n, (base + 56n), __th_8);
    const __th_10 = xaSbaS(
      "r2 1314916352 16 16;v-ext 16 16 16 8;r2 1314916352 18 18;v-ext 18 18 18 8;r2 1314916352 20 20;v-ext 20 20 20 8;r2 1314916352 22 22;v-ext 22 22 22 8",
      __th_9
    );
    const __th_11 = xaR5aTrn8x8I16(16n, 0n, __th_10);
    return cons([sym("str-q"), 0n, 31n, out], __th_11);
  })();
  return xaR5aIzzRotSt(out, 1n, a1);
}

/** Emit 8 consecutive ldr-q instructions loading v[v0..v0+7] from [rn + off + 16*k]. */
// local
function xaR5aLdq8(v0: unknown, rn: unknown, off: unknown, k: unknown, acc: unknown): unknown {
  if ((k >= 8n)) {
    return acc;
  } else {
    return xaR5aLdq8(v0, rn, off, (k + 1n), cons([sym("ldr-q"), (v0 + k), rn, (off + (k * 16n))], acc));
  }
}

/** Emit 8 consecutive str-q storing v[v0..v0+7] to [rn + off + 16*k]. */
// local
function xaR5aStq8(v0: unknown, rn: unknown, off: unknown, k: unknown, acc: unknown): unknown {
  if ((k >= 8n)) {
    return acc;
  } else {
    return xaR5aStq8(v0, rn, off, (k + 1n), cons([sym("str-q"), (v0 + k), rn, (off + (k * 16n))], acc));
  }
}

/** Emit save or restore of callee-saved x19..x27 + x30 at [sp+off .. off+72] (`op` = 'str-x or 'ldr-x). */
// local
function xaR5aLdstX19(op: unknown, off: unknown, k: unknown, acc: unknown): unknown {
  if ((k >= 9n)) {
    return cons([op, 30n, 31n, (off + 72n)], acc);
  } else {
    return xaR5aLdstX19(op, off, (k + 1n), cons([op, (19n + k), 31n, (off + (k * 8n))], acc));
  }
}

/** Emit NEON 4x4 IDCT clamp-and-store ([sp+0,32,64,96] -> [x0], stride x1, 4x str-s). */
// local
function xaR5aIdctSt4(acc: unknown): unknown {
  const b0 = xaR5aTrn4x4((() => {
    const __th_1 = acc;
    return xaSbaS("lq 0 31 0;lq 1 31 32;lq 2 31 64;lq 3 31 96", __th_1);
  })(), 0n, 1n, 2n, 3n, 4n, 5n, 6n, 7n);
  const r4 = ((a, vr) => {
    const __th_1 = a;
    const __th_2 = cons([sym("v-add"), sym("s4"), vr, vr, 27n], __th_1);
    const __th_3 = cons(xaR4aR2(241256448n, 20n, vr), __th_2);
    return xaSbaS("q2 20 20;ru 3170893844;ar 0 0 1", __th_3);
  });
  return r4(r4(r4(r4(b0, 0n), 1n), 2n), 3n);
}

/** Emit NEON 8x8 u8 block load - 128 + transpose into [sp+256..511] (replaces 64-iter scalar load loop in flt 15!). */
// local
function xaR5aJencLd8x8Neon(acc: unknown): unknown {
  const half = ((a, dst0, dst4) => {
    const a0 = (() => {
      const __th_1 = a;
      return xaSbaS(
        "ldr-d 0 6 0;ar 6 6 8;ldr-d 1 6 0;ar 6 6 8;ldr-d 2 6 0;ar 6 6 8;ldr-d 3 6 0;ar 6 6 8;q1 0 0;q1 1 1;q1 2 2;q1 3 3;v-sub h8 0 0 26;v-sub h8 1 1 26;v-sub h8 2 2 26;v-sub h8 3 3 26;qc 16 0;qc 17 1;qc 18 2;qc 19 3;qb 0 0;qb 1 1;qb 2 2;qb 3 3",
        __th_1
      );
    })();
    const a1 = xaR5aTrn4x4(a0, 0n, 1n, 2n, 3n, 4n, 5n, 6n, 7n);
    const a2 = xaR5aTrn4x4(a1, 16n, 17n, 18n, 19n, 4n, 5n, 6n, 7n);
    const __th_1 = a2;
    const __th_2 = cons([sym("str-q"), 0n, 31n, dst0], __th_1);
    const __th_3 = cons([sym("str-q"), 1n, 31n, (dst0 + 32n)], __th_2);
    const __th_4 = cons([sym("str-q"), 2n, 31n, (dst0 + 64n)], __th_3);
    const __th_5 = cons([sym("str-q"), 3n, 31n, (dst0 + 96n)], __th_4);
    const __th_6 = cons([sym("str-q"), 16n, 31n, dst4], __th_5);
    const __th_7 = cons([sym("str-q"), 17n, 31n, (dst4 + 32n)], __th_6);
    const __th_8 = cons([sym("str-q"), 18n, 31n, (dst4 + 64n)], __th_7);
    return cons([sym("str-q"), 19n, 31n, (dst4 + 96n)], __th_8);
  });
  return half(half((() => {
    const __th_1 = acc;
    return xaSbaS("mz 10 128 0;q3 26 10", __th_1);
  })(), 256n, 384n), 272n, 400n);
}

/** Emit AArch64 NEON `flt 16` Baseline JPEG MCU-row decoder (modes 0..3=4:2:0, 4=4:4:4, 5=4:2:2, 6=Gray, 7..9=4:4:4 scaled). */
// local
function xaR5aJdecRowOnto(acc: unknown): unknown {
  const a0 = xaR5aJdecBlkAddr((() => {
    const __th_1 = acc;
    const __th_2 = xaSbaS(
      "l .Lq1f;si 31 31 832;sx 27 31 672;sx 19 31 680;sx 20 31 688;sx 21 31 696;sx 22 31 704;sx 23 31 712;sx 24 31 720;sx 25 31 728;sx 26 31 736;sx 30 31 760",
      __th_1
    );
    const __th_3 = xaR5aLdstD8(sym("str-d"), 768n, 0n, __th_2);
    const __th_4 = xaSbaS(
      "mr 19 1;mr 20 2;mr 21 3;ub 0 15 0 3;sx 0 31 744;ub 0 15 4 27;sx 0 31 512;ub 0 15 28 51;sx 0 31 520;ar 8 19 4;sx 8 31 528;lx 22 8 0;ar 22 20 22;lx 24 8 8;lx 25 8 16;nz 25 .Lq39;mz 24 0 0;b .Lq3a;l .Lq39;neg-r 1 25;lv 24 24 1;l .Lq3a;lx 0 8 24;sx 0 31 592;lx 0 8 32;sx 0 31 600;lx 0 8 40;sx 0 31 608;lx 0 8 56;ar 0 20 0;sx 0 31 536;si 23 0 8;mz 26 0 0",
      __th_3
    );
    const __th_5 = xaR5aHoistSwarFf64(__th_4);
    const __th_6 = xaR5aIdct8LoadH8(__th_5);
    return xaSbaS(
      "ai 8 31 256;v-movi0 0;ru 2902458624;ru 2902524160;ru 2902589696;ru 2902655232;l .Lq3b;lx 1 31 520;cr 26 1;bc hs .Lq3c;sx 22 31 544;sx 24 31 552;sx 25 31 560;lx 0 31 592;sx 0 31 568;lx 0 31 600;sx 0 31 576;lx 0 31 608;sx 0 31 584;mz 0 0 0;sx 0 31 616",
      __th_6
    );
  })());
  const a1 = xaR5aJdecHuff(a0);
  const a2 = xaSbaS(
    "nz 17 .Lq3d;ai 6 16 63;cz 6 .Lq6t;ldr-h 0 8 0;sb 0 0 0 15;sb 6 27 0 15;cr 0 6;bc ne .Lq3d;l .Lq6t;ai 0 27 4;sb 0 0 3 63;ai 0 0 128;ci 0 0;bc ge .Lq3e;mz 0 0 0;l .Lq3e;ci 0 255;bc le .Lq3f;mz 0 255 0;l .Lq3f;q8 0 0;lx 6 31 632;lx 1 31 640;mr 7 14;ci 7 1;bc ne .Lq3g;str-b 0 6 0;b .Lqd;l .Lq3g;ci 7 8;bc eq .Lq08;orr-r-lsl 0 0 0 8;ci 7 2;bc ne .Lq3h;str-h 0 6 0;ar 6 6 1;str-h 0 6 0;b .Lqd;l .Lq3h;orr-r-lsl 0 0 0 16;sw 0 6 0;ar 6 6 1;sw 0 6 0;ar 6 6 1;sw 0 6 0;ar 6 6 1;sw 0 6 0;b .Lqd;l .Lq08;str-d 0 6 0;ar 6 6 1;si 7 7 1;nz 7 .Lq08;b .Lqd;l .Lq3d;ai 11 27 1024;ci 11 2047;bc hi .Lq1;ci 14 8;bc ne .Lq3i;lx 0 31 632;lx 1 31 640;mr 2 8;tst-bm 17 63 2;bc eq .Lq6u;tst-bm 17 60 2;bc eq .Lq6v;tbnz 17 3 .Lq6w;tbnz 17 6 .Lq6x;bl .Lqw4;v-movi0 0;ru 2902458624;ru 2902524160;b .Lqd;l .Lq6u;bl .Lqw_c0;b .Lq6z0;l .Lq6v;bl .Lqw_r0;v-movi0 0;sq 0 8 0;b .Lqd;l .Lq6x;bl .Lqw_l4;b .Lq6z1;l .Lq6w;tbnz 17 6 .Lq6h;bl .Lqw_t4;v-movi0 0;ru 2902458624;ru 2902524160;b .Lqd;l .Lq6h;bl .Lqw;l .Lq6z1;v-movi0 0;ru 2902458624;ru 2902524160;ru 2902589696;ru 2902655232;b .Lqd;l .Lq6z0;v-movi0 0;ru 2902458624;ru 2902524160;tbz 17 6 .Lqd;ru 2902589696;ru 2902655232;b .Lqd;l .Lq3i;sx 14 31 752;mz 6 7 0;l .Lq3j;al 11 8 6 4;lq 0 11 0;qb 1 0;qc 2 0;al 11 8 6 5;sq 1 11 0;sq 2 11 16;cz 6 .Lq3k;si 6 6 1;b .Lq3j;l .Lq3k;ci 14 2;bc eq .Lq3l",
    a1
  );
  const a3 = xaR5aIdct2PassOnto(
    xaSbaS("b .Lq3m;l .Lq3l", xaR5aIdct4PassOnto(a2, ".Lq5P", 32n, 2048n, 12n)),
    ".Lq5Q",
    32n,
    4096n,
    13n
  );
  const a4 = xaSbaS(
    "ci 14 2;bc eq .Lq3n",
    xaR5aTrnQuad(xaR5aTrnQuad(xaSbaS("l .Lq3m;lx 14 31 752", a3), 0n, 256n), 16n, 384n)
  );
  const a5 = xaR5aIdct2PassOnto(
    xaSbaS("b .Lq3o;l .Lq3n", xaR5aIdct4PassOnto(a4, ".Lq5R", 16n, 262144n, 19n)),
    ".Lq5S",
    16n,
    524288n,
    20n
  );
  const __th_1 = (() => {
    const __th_1 = a5;
    const __th_2 = xaSbaS("l .Lq3o", __th_1);
    const __th_3 = xaR5aDupS4(27n, 128n, __th_2);
    return xaSbaS("lx 0 31 632;lx 1 31 640;lx 14 31 752;ci 14 2;bc eq .Lq3p", __th_3);
  })();
  const __th_2 = xaR5aIdctSt4(__th_1);
  const __th_3 = xaSbaS(
    "b .Lq6j;l .Lq3p;lq 0 31 0;lq 1 31 32;p4 2 0 1;p5 3 0 1;a 2 2 27;a 3 3 27;r2 241256448 20 2;r2 1314998272 20 3;q2 20 20;str-d 20 31 0;ldr-h 10 31 0;str-h 10 0 0;ar 0 0 1;ldr-h 10 31 4;str-h 10 0 0;l .Lq6j;v-movi0 0;ru 2902458624;ru 2902524160;ru 2902589696;ru 2902655232;l .Lqd;lx 9 31 744;mz 0 6 0;ci 9 4;bc lo .Lqx;mz 0 3 0;ci 9 5;bc ne .Lq3q;mz 0 4 0;b .Lqx;l .Lq3q;ci 9 6;bc ne .Lqx;mz 0 1 0;l .Lqx;lx 7 31 616;ai 7 7 1;sx 7 31 616;cr 7 0;bc lo .Lq2W;ai 26 26 1;b .Lq3b;l .Lq1;lx 22 31 544;lx 24 31 552;lx 25 31 560;lx 0 31 568;sx 0 31 592;lx 0 31 576;sx 0 31 600;lx 0 31 584;sx 0 31 608;mz 7 1 0;b .Lq3r;l .Lq3c;mz 7 0 0;l .Lq3r;nz 25 .Lq3s;mz 24 0 0;b .Lq3t;l .Lq3s;neg-r 1 25;lsrv 24 24 1;l .Lq3t;lx 8 31 528;sr 22 22 20;sx 22 8 0;sx 24 8 8;sx 25 8 16;lx 0 31 592;sx 0 8 24;lx 0 31 600;sx 0 8 32;lx 0 31 608;sx 0 8 40;sx 26 8 48;sx 7 8 56;lx 27 31 672;lx 19 31 680;lx 20 31 688;lx 21 31 696;lx 22 31 704;lx 23 31 712;lx 24 31 720;lx 25 31 728;lx 26 31 736;lx 30 31 760",
    __th_2
  );
  const __th_4 = xaR5aLdstD8(sym("ldr-d"), 768n, 0n, __th_3);
  return xaSbaS("ai 31 31 832;mz 0 1 0;b .Lqj", __th_4);
}

/** Emit inline NEON 16x16 RGB24 -> 384B L1 stack [sp+640..1023] (Y[256]|Cb[64]|Cr[64]) for flt 15 mode=11. */
// local
function xaR5aJencRgb16(acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaR5aHoistRgbYcc(__th_1);
  const __th_3 = xaSbaS(
    "al 6 26 26 1;al 6 20 6 4;lx 8 31 1032;ai 9 31 640;ai 10 31 896;ai 11 31 960;mz 12 8 0;l .Lq3u;ru 1279279296",
    __th_2
  );
  const __th_4 = xaR5aYccRow8(null, 16n, __th_3);
  const __th_5 = xaR5aYccRow8(true, 16n, __th_4);
  const __th_6 = xaSbaS("sq 6 9 0;sq 7 31 0;ar 6 6 8;ru 1279279296", __th_5);
  const __th_7 = xaR5aYccRow8(null, 48n, __th_6);
  const __th_8 = xaR5aYccRow8(true, 48n, __th_7);
  return xaSbaS(
    "sq 6 9 16;ar 6 6 8;ai 9 9 32;mz 14 1 0;movk 14 2 1;q9 19 14;lq 0 31 0;lq 1 31 16;lq 3 31 48;r2 1847601152 0 0;r2 1847601152 2 7;r3 1314948096 0 0 2;r3 1314948096 0 0 19;r2 252609536 0 0;str-d 0 10 0;r2 1847601152 1 1;r2 1847601152 3 3;r3 1314948096 1 1 3;r3 1314948096 1 1 19;r2 252609536 1 1;str-d 1 11 0;ai 10 10 8;ai 11 11 8;si 12 12 1;nz 12 .Lq3u;b .Lqy",
    __th_8
  );
}

/** Emit inline NEON 8x8 RGB24 -> 192B L1 stack [sp+640..831] (Y[64]|Cb[64]|Cr[64]) for flt 15 mode=13 (exact 24B/row ld3!). */
// local
function xaR5aJencRgb8(acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaSbaS("l .Lq3w", __th_1);
  const __th_3 = xaR5aHoistRgbYcc(__th_2);
  const __th_4 = xaSbaS(
    "al 6 26 26 1;al 6 20 6 3;lx 8 31 1032;ai 9 31 640;ai 10 31 704;ai 11 31 768;mz 12 8 0;l .Lq3x;ru 205537472;q1 3 0;q1 4 1;q1 5 2",
    __th_3
  );
  const __th_5 = xaR5aYcc4Half(null, __th_4);
  const __th_6 = xaR5aYcc4Half(true, __th_5);
  return xaSbaS(
    "q2 6 28;str-d 6 9 0;q2 7 29;str-d 7 10 0;q2 3 30;str-d 3 11 0;ar 6 6 8;ai 9 9 8;ai 10 10 8;ai 11 11 8;si 12 12 1;nz 12 .Lq3x;b .Lqy",
    __th_6
  );
}

/** Emit 4-wide NEON quantization + early-exit zigzag scatter for 64 FDCT s32 coeffs at [sp+0..255] -> [sp+512..639] + x27. */
// local
function xaR5aJencQuantNeon(acc: unknown): unknown {
  const __th_1 = acc;
  return xaSbaS(
    "lx 0 31 1064;mr 10 21;cz 0 .Lq3y;ai 10 10 384;l .Lq3y;ai 8 21 1600;ai 9 31 512;ai 7 31 0;mz 15 1 0;mz 27 0 0;mz 6 0 0;l .Lq3z;lq 0 7 0;al 11 10 6 1;ldr-d 2 11 0;ldr-d 3 11 128;ldr-d 4 11 256;r2 789619712 2 2;r2 789619712 3 3;r2 789619712 4 4;v-sshr s4 5 0 31;e 1 0 5;s 1 1 5;a 1 1 2;u 1 1 1;m 1 1 3;u 1 1 16;m 1 1 4;u 1 1 16;e 1 1 5;s 1 1 5;r2 241248256 1 1;fmov-xd 0 1;cz 0 .Lq3A;mr 11 6;l .Lq3B;ub 1 0 0 15;cz 1 .Lq3C;ldr-rb 12 8 11 0;str-rh 1 9 12 1;lv 14 15 12;or 27 27 14;l .Lq3C;ub 0 0 16 63;ai 11 11 1;nz 0 .Lq3B;l .Lq3A;ai 7 7 16;ai 6 6 4;ci 6 64;bc lo .Lq3z",
    __th_1
  );
}

/** Emit AArch64 Pass-1 Opt-Huffman u32 tokens + histogram increments (modes 4/5/15) with branchless sign-magnitude. */
// local
function xaR5aJencTok(acc: unknown): unknown {
  const __th_1 = acc;
  return xaSbaS(
    "l .Lq3D;ai 12 19 64;mz 0 0 0;ub 11 27 0 0;cz 11 .Lq3E;ldr-h 0 31 512;sb 0 0 0 15;l .Lq3E;lx 7 31 1064;ai 11 31 1072;al 11 11 7 3;lx 2 11 0;sx 0 11 0;sr 0 0 2;ai 6 0 2047;ci 6 4094;bc hi .Lqn;mz 1 0 0;mz 2 0 0;cz 0 .Lq3F;sb 6 0 63 63;eor-r 2 0 6;sr 2 2 6;clz 3 2;mz 11 64 0;sr 1 11 3;ar 2 0 6;lv 2 2 3;lsrv 2 2 3;l .Lq3F;mz 11 0 0;cz 7 .Lq3G;mz 11 256 0;l .Lq3G;ar 11 11 1;ldr-rw 0 12 11 1;ai 0 0 1;str-rw 0 12 11 1;orr-r-lsl 2 2 1 12;orr-r-lsl 2 2 11 16;sw 2 22 0;ai 22 22 4;mz 10 512 0;cz 7 .Lq3H;mz 10 768 0;l .Lq3H;ub 27 27 1 63;mz 13 0 0;cz 27 .Lq3I;l .Lq3J;rbit 8 27;clz 8 8;si 11 27 1;and-r 27 27 11;sr 9 8 13;ai 13 8 1;ai 11 31 514;al 11 11 8 1;ldr-h 14 11 0;sb 14 14 0 15;ai 6 14 1023;ci 6 2046;bc hi .Lqn;l .Lq3K;ci 9 16;bc lo .Lq3L;si 9 9 16;ai 11 10 240;ldr-rw 0 12 11 1;ai 0 0 1;str-rw 0 12 11 1;orr-r-lsl 2 31 11 16;sw 2 22 0;ai 22 22 4;b .Lq3K;l .Lq3L;sb 6 14 63 63;eor-r 2 14 6;sr 2 2 6;clz 3 2;mz 11 64 0;sr 1 11 3;ar 2 14 6;lv 2 2 3;lsrv 2 2 3;orr-r-lsl 11 1 9 4;ar 11 11 10;ldr-rw 0 12 11 1;ai 0 0 1;str-rw 0 12 11 1;orr-r-lsl 2 2 1 12;orr-r-lsl 2 2 11 16;sw 2 22 0;ai 22 22 4;nz 27 .Lq3J;l .Lq3I;ci 13 63;bc ge .Lqq;ldr-rw 0 12 10 1;ai 0 0 1;str-rw 0 12 10 1;orr-r-lsl 2 31 10 16;sw 2 22 0;ai 22 22 4",
    __th_1
  );
}

/** Emit AArch64 NEON `flt 15 mode=0/1/4/5/11/12/13/14/15` fused JPEG fast & opt encoder with hoisted FDCT constants! */
// local
function xaR5aJencRowOnto(acc: unknown): unknown {
  const a0 = (() => {
    const __th_1 = acc;
    const __th_2 = xaSbaS(
      "l .Lqa;si 31 31 1280;sx 19 31 1120;sx 20 31 1128;sx 21 31 1136;sx 22 31 1144;sx 23 31 1152;sx 24 31 1160;sx 25 31 1168;sx 26 31 1176;sx 27 31 1184",
      __th_1
    );
    const __th_3 = xaR5aLdstD8(sym("str-d"), 1200n, 0n, __th_2);
    const __th_4 = xaR5aIdct8LoadK(__th_3);
    return xaSbaS(
      "mr 19 1;mr 20 2;mr 21 3;sx 5 31 1024;ub 0 15 4 27;sx 0 31 1032;sx 4 31 1040;lw 22 19 0;ar 22 19 22;lw 23 19 4;ar 23 19 23;mz 0 0 0;ci 5 4;bc eq .Lq09;ci 5 5;bc eq .Lq09;ci 5 15;bc ne .Lq3M;l .Lq09;mz 0 1 0;si 23 23 1600;b .Lq3N;l .Lq3M;si 23 23 3072;l .Lq3N;sx 0 31 1048;ldur-x 24 19 12;lw 25 19 20;lw 0 19 28;si 0 0 2048;sx 0 31 1072;lw 0 19 32;si 0 0 2048;sx 0 31 1080;lw 0 19 36;si 0 0 2048;sx 0 31 1088;mz 26 0 0;l .Lq1A;lx 0 31 1040;cr 26 0;bc hs .LqY;cr 22 23;bc hi .LqY;lx 0 31 1024;ci 0 13;bc eq .Lq3w;ci 0 11;bc eq .Lq3O;ci 0 15;bc ne .Lqy;l .Lq3O",
      __th_4
    );
  })();
  const a1 = (() => {
    const __th_1 = xaR5aJencRgb8(xaR5aJencRgb16(a0));
    const __th_2 = xaSbaS("l .Lqy", __th_1);
    const __th_3 = xaR5aDupS4(29n, -11362n, __th_2);
    const __th_4 = xaR5aDupS4(30n, 6437n, __th_3);
    const __th_5 = xaR5aDupS4(31n, -2259n, __th_4);
    const __th_6 = xaSbaS(
      "mz 0 0 0;sx 0 31 1056;l .Lq1z;lx 5 31 1024;lx 7 31 1056;cz 5 .Lq3P;ci 5 4;bc ne .Lq3Q;l .Lq3P;al 6 20 26 3;lx 8 31 1032;mz 0 0 0;sx 0 31 1064;b .Lqe;l .Lq3Q;ci 5 12;bc eq .Lq3R;ci 5 13;bc eq .Lq3S;ci 5 11;bc eq .Lq0a;ci 5 15;bc eq .Lq0a;lx 8 31 1032;ci 7 4;bc hs .Lq3T;ci 5 14;bc ne .Lq6e;ci 7 2;bc hs .Lqdm;l .Lq6e;al 6 20 26 4;ub 0 7 0 0;al 6 6 0 3;ci 7 2;bc lo .Lq3U;al 6 6 8 3;l .Lq3U;mz 0 0 0;sx 0 31 1064;b .Lqe;l .Lq3T;al 6 20 26 3;al 6 6 8 4;ci 7 4;bc eq .Lq3V;al 6 6 8 2;l .Lq3V;ub 8 8 1 63;si 0 7 3;sx 0 31 1064;b .Lqe;l .Lq3R;lx 8 31 1032;al 6 20 26 3;cz 7 .Lq0b;al 6 6 8 3;ci 7 1;bc eq .Lq0b;al 6 6 8 3;l .Lq0b;sx 7 31 1064;b .Lqe;l .Lq3S;ai 6 31 640;al 6 6 7 6;mz 8 8 0;sx 7 31 1064;b .Lqe;l .Lq0a;ci 7 4;bc hs .Lq3W;ai 6 31 640;ub 0 7 0 0;al 6 6 0 3;ci 7 2;bc lo .Lq3X;ai 6 6 128;l .Lq3X;mz 8 16 0;mz 0 0 0;sx 0 31 1064;b .Lqe;l .Lq3W;ai 6 31 896;ci 7 4;bc eq .Lq3Y;ai 6 6 64;l .Lq3Y;mz 8 8 0;si 0 7 3;sx 0 31 1064;l .Lqe",
      __th_5
    );
    return xaR5aJencLd8x8Neon(__th_6);
  })();
  const a2 = xaR5aFdctHoistedOnto(a1, ".Lq5T", 256n, 0n, null);
  const a3 = xaR5aTrnQuad(xaR5aTrnQuad(xaR5aTrnQuad(xaR5aTrnQuad(a2, 0n, 256n), 16n, 384n), 128n, 272n), 144n, 400n);
  const a4 = xaR5aFdctHoistedOnto(a3, ".Lq5U", 256n, 0n, true);
  const __th_1 = (() => {
    const __th_1 = xaR5aJencQuantNeon(a4);
    return xaSbaS("lx 0 31 1048;nz 0 .Lq3D", __th_1);
  })();
  const __th_2 = xaR5aJencHuff(__th_1);
  const __th_3 = xaSbaS("b .Lqq;l .Lqdm;ai 6 21 1792;lw 0 6 0;lw 1 6 4;mr 15 0", __th_2);
  const __th_4 = xaR5aJencPut64(".Lq6c", __th_3);
  const __th_5 = xaSbaS("add-i12 6 21 3;ai 6 6 2048;lw 0 6 0;lw 1 6 4;mr 15 0", __th_4);
  const __th_6 = xaR5aJencPut64(".Lq6d", __th_5);
  const __th_7 = xaSbaS("b .Lqq", __th_6);
  const __th_8 = xaR5aJencTok(__th_7);
  return xaR5aJencRowEpilogue(__th_8);
}

/** Emit AArch64 NEON 16-pixel NV12/NV21 chroma load (`ld2 {v4.8b,v5.8b}, [x3], #16`) + 2x replicate -> v4..v7 (u16), Y -> v0..v1. */
// local
function xaR5aNv12Ld(pfx: unknown, acc: unknown): unknown {
  const lsw = (pfx + "_sw");
  const ldn = (pfx + "_dn");
  const __th_1 = acc;
  const __th_2 = xaSbaS("ru 215973988", __th_1);
  const __th_3 = cons([sym("tbnz"), 7n, 1n, lsw], __th_2);
  const __th_4 = xaSbaS("ru 1308899460;ru 1308965030", __th_3);
  const __th_5 = cons([sym("b"), ldn], __th_4);
  const __th_6 = cons([sym("lbl"), lsw], __th_5);
  const __th_7 = xaSbaS("ru 1308899462;ru 1308965028", __th_6);
  const __th_8 = cons([sym("lbl"), ldn], __th_7);
  return xaSbaS("q5 5 4;q1 4 4;q5 7 6;q1 6 6;q7 0 2;q5 1 0;q1 0 0", __th_8);
}

/**
 * Emit AArch64 NEON `flt 10 bpp=13` 16-pixel semi-planar NV12/NV21 -> RGBA32 (`ld2` + `st4.16b`, 64B/iter).
 * Entry: x1=dp, x2=yp, x3=uvp, x4=w, x15=subm (0=NV12 studio, 1=NV12 full, 2=NV21 studio, 3=NV21 full).
 */
// local
function xaR5aNv12Onto(acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaSbaS(
    "l .Lq2I;ub 6 4 4 63;ub 6 6 60 59;cz 6 .Lq2;ub 7 15 0 3;mr 12 6;ru 1325918195;tbnz 7 0 .Lq0c",
    __th_1
  );
  const __th_3 = xaR5aDupS4Full(20n, 19077n, __th_2);
  const __th_4 = xaR5aDupS4Full(21n, 26149n, __th_3);
  const __th_5 = xaR5aDupS4Full(22n, 6419n, __th_4);
  const __th_6 = xaR5aDupS4Full(23n, 13320n, __th_5);
  const __th_7 = xaR5aDupS4Full(24n, 33050n, __th_6);
  const __th_8 = xaR5aDupS4Full(25n, -14234n, __th_7);
  const __th_9 = xaR5aDupS4Full(26n, 8708n, __th_8);
  const __th_10 = xaSbaS("l .Lq3Z", __th_9);
  const __th_11 = xaR5aNv12Ld(".Lq5V", __th_10);
  const __th_12 = xaR5aDupS4Full(18n, -17685n, __th_11);
  const __th_13 = xaR5aVp8Yuv8(0n, 4n, 6n, __th_12);
  const __th_14 = xaSbaS("v-mov 0 28;v-mov 4 29;v-mov 6 30", __th_13);
  const __th_15 = xaR5aVp8Yuv8(1n, 5n, 7n, __th_14);
  const __th_16 = xaSbaS(
    "q2 16 0;q2 17 4;q2 18 6;q6 16 28;q6 17 29;q6 18 30;ru 1285488688;si 12 12 16;nz 12 .Lq3Z;mr 0 6;b .Lq9;l .Lq0c",
    __th_15
  );
  const __th_17 = xaR5aHoistJpegYcc(__th_16);
  const __th_18 = xaSbaS("mz 14 128 0;q3 26 14;l .Lq40", __th_17);
  const __th_19 = xaR5aNv12Ld(".Lq0c", __th_18);
  const __th_20 = xaSbaS("v-sub h8 4 4 26;v-sub h8 5 5 26;v-sub h8 6 6 26;v-sub h8 7 7 26", __th_19);
  const __th_21 = xaR5aJpegYcc8(0n, 4n, 6n, __th_20);
  const __th_22 = xaSbaS("q2 16 28;q2 17 29;q2 18 30", __th_21);
  const __th_23 = xaR5aJpegYcc8(1n, 5n, 7n, __th_22);
  return xaSbaS("q6 16 28;q6 17 29;q6 18 30;ru 1285488688;si 12 12 16;nz 12 .Lq40;mr 0 6;b .Lq9", __th_23);
}

/** Top-level AArch64 NEON color leaf (`rt_r5_color_hw`: flt 9/10/11 row & strip color kernels). */
// local
function xaR5aColorIr(lbl: unknown): unknown {
  return reverse(
    (() => {
      const __th_1 = [[sym("lbl"), lbl]];
      const __th_2 = xaSbaS("ub 15 0 12 63;ub 5 0 4 7;ub 0 0 0 3", __th_1);
      const __th_3 = xaR5aColorRowOnto(__th_2);
      const __th_4 = xaR5aColorRgb420Onto(__th_3);
      const __th_5 = xaR5aColorOnto(__th_4);
      const __th_6 = xaR5aNv12Onto(__th_5);
      return xaSbaS("l .Lq2;mz 0 0 0;l .Lq9;sx 31 28 224;ret", __th_6);
    })()
  );
}

/** Emit AArch64 NEON `flt 19 mode=2` (bpp=8 on rt_r5_jdec_hw) 8x8 Progressive Strip IDCT with NEON dequant + 15-diag zigzag + shared hoisted-s4 IDCT! */
// local
function xaR5aJprogIdctOnto(acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaSbaS("l .Lq41;si 31 31 704", __th_1);
  const __th_3 = xaR5aLdstX19(sym("str-x"), 512n, 0n, __th_2);
  const __th_4 = xaR5aLdstD8(sym("str-d"), 592n, 0n, __th_3);
  const __th_5 = xaSbaS(
    "mr 19 1;mr 20 2;mr 21 3;mr 22 15;mr 23 4;ub 24 15 61 60;v-movi0 0;sq 0 31 112;sq 0 31 256",
    __th_4
  );
  const __th_6 = xaR5aIdct8LoadH8(__th_5);
  const __th_7 = xaSbaS(
    "mz 25 0 0;l .Lq42;cr 25 23;bc hs .Lq43;mz 26 0 0;l .Lq44;cr 26 22;bc hs .Lq45;mul 6 25 22;ar 6 6 26;al 6 20 6 7;ub 0 25 61 60;mul 27 0 24;al 27 27 26 3;ar 27 27 19",
    __th_6
  );
  const __th_8 = xaR5aLdq8(16n, 6n, 0n, 0n, __th_7);
  const __th_9 = xaSbaS(
    "p6 0 17 18;p6 1 19 20;p6 2 21 22;p6 0 0 1;p6 2 2 23;p6 0 0 2;qe 0 0;r2 1310211072 1 0;or 0 0 1;qe 1 16;ub 1 1 16 63;or 0 0 1;r2 1310211072 1 16;or 0 0 1;nz 0 .Lq46;ldr-h 0 6 0;sb 0 0 0 15;ldr-h 1 21 0;sb 1 1 0 15;mul 0 0 1;ai 0 0 4;sb 0 0 3 63;ai 0 0 128;ci 0 0;bc ge .Lq47;mz 0 0 0;l .Lq47;ci 0 255;bc le .Lq48;mz 0 255 0;l .Lq48;q8 0 0;mr 1 27;mz 2 8 0;l .Lq49;str-d 0 1 0;ar 1 1 24;si 2 2 1;nz 2 .Lq49;b .Lq4a;l .Lq46;lq 0 21 0;lq 1 21 16;lq 2 21 32;lq 3 21 48;p1 16 16 0;p1 17 17 1;p1 18 18 2;p1 19 19 3;sq 16 31 128;sq 17 31 144;sq 18 31 160;sq 19 31 176;lq 0 21 64;lq 1 21 80;lq 2 21 96;lq 3 21 112;p1 20 20 0;p1 21 21 1;p1 22 22 2;p1 23 23 3;sq 20 31 192;sq 21 31 208;sq 22 31 224;sq 23 31 240",
    __th_8
  );
  const __th_10 = xaR5aIzz16Load(128n, 256n, __th_9);
  const __th_11 = xaSbaS(
    "mr 0 27;mr 1 24;ai 2 31 256;bl .Lqw;l .Lq4a;ai 26 26 1;b .Lq44;l .Lq45;ai 25 25 1;b .Lq42;l .Lq43",
    __th_10
  );
  const __th_12 = xaR5aLdstX19(sym("ldr-x"), 512n, 0n, __th_11);
  const __th_13 = xaR5aLdstD8(sym("ldr-d"), 592n, 0n, __th_12);
  return xaSbaS("ai 31 31 704;mz 0 1 0;b .Lqj", __th_13);
}

/** Emit 8-chunk wrap-free NEON s16*s16 -> s32 range check (`-1024 <= c*q <= 1023`, v8..v23=q_s32[0..15], v24=1024, v25=-2048, v26=fail_or). */
// local
function xaR5aJpsChk8(k: unknown, acc: unknown): unknown {
  if ((k >= 8n)) {
    return acc;
  } else {
    const ql = (8n + (k * 2n));
    const qh = (9n + (k * 2n));
    return xaR5aJpsChk8((k + 1n), (() => {
      const __th_1 = acc;
      const __th_2 = cons(xaR4aR2(252748800n, 27n, k), __th_1);
      const __th_3 = cons([sym("v-mul"), sym("s4"), 27n, 27n, ql], __th_2);
      const __th_4 = xaSbaS("a 27 27 24;n 27 27 25;o 26 26 27", __th_3);
      const __th_5 = cons(xaR4aR2(1326490624n, 27n, k), __th_4);
      const __th_6 = cons([sym("v-mul"), sym("s4"), 27n, 27n, qh], __th_5);
      return xaSbaS("a 27 27 24;n 27 27 25;o 26 26 27", __th_6);
    })());
  }
}

/** Hoist all 64 s16 quant entries from [x3] widened into s32 vectors v8..v23 (16 vectors, zero per-block q widen!). */
// local
function xaR5aJpsLdq(k: unknown, acc: unknown): unknown {
  if ((k >= 8n)) {
    return acc;
  } else {
    return xaR5aJpsLdq((k + 1n), cons(
      xaR4aR2(1326490624n, (9n + (k * 2n)), 0n),
      cons(xaR4aR2(252748800n, (8n + (k * 2n)), 0n), cons([sym("ldr-q"), 0n, 3n, (k * 16n)], acc))
    ));
  }
}

/** Emit AArch64 NEON `flt 19 mode=5` (bpp=10 on rt_r5_jdec_hw) wrap-free progressive dequant range checker! */
// local
function xaR5aJprogSafeOnto(acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaSbaS("l .Lq4b;si 31 31 64", __th_1);
  const __th_3 = xaR5aLdstD8(sym("str-d"), 0n, 0n, __th_2);
  const __th_4 = xaR5aJpsLdq(0n, __th_3);
  const __th_5 = xaR5aDupS4(24n, 1024n, __th_4);
  const __th_6 = xaR5aDupS4(25n, -2048n, __th_5);
  const __th_7 = xaSbaS("v-movi0 26;l .Lq4c;cz 4 .Lq4d", __th_6);
  const __th_8 = xaR5aLdq8(0n, 2n, 0n, 0n, __th_7);
  const __th_9 = xaSbaS(
    "o 27 1 2;o 28 3 4;o 29 5 6;o 27 27 28;o 29 29 7;o 27 27 29;qe 0 27;r2 1310211072 6 27;or 0 0 6;qe 6 0;ub 6 6 16 63;or 0 0 6;r2 1310211072 6 0;or 0 0 6;cz 0 .Lq4e",
    __th_8
  );
  const __th_10 = xaR5aJpsChk8(0n, __th_9);
  const __th_11 = xaSbaS(
    "l .Lq4e;ai 2 2 128;si 4 4 1;b .Lq4c;l .Lq4d;qe 0 26;r2 1310211072 6 26;or 0 0 6;mz 7 1 0;cz 0 .Lq4f;mz 7 2 0;l .Lq4f;str-b 7 1 0",
    __th_10
  );
  const __th_12 = xaR5aLdstD8(sym("ldr-d"), 0n, 0n, __th_11);
  return xaSbaS("ai 31 31 64;mz 0 1 0;b .Lqj", __th_12);
}

/** Emit inline Progressive AC Huffman decode from x20=pp (10-bit fast + 1..16-bit slow) -> x0=sym, else jump `rb`. */
// local
function xaR5aJpAchuff(pfx: unknown, rb: unknown, acc: unknown): unknown {
  const lsl = (pfx + "_sl");
  const llp = (pfx + "_lp");
  const lnx = (pfx + "_nx");
  const lgot = (pfx + "_gt");
  const __th_1 = xaR5aJdecRefillEx((pfx + "_r"), -1n, acc);
  const __th_2 = xaSbaS("ci 25 10", __th_1);
  const __th_3 = cons([sym("bcond"), "lo", lsl], __th_2);
  const __th_4 = xaSbaS("ub 0 24 54 63;ldr-rw 0 20 0 1", __th_3);
  const __th_5 = cons([sym("cbz"), 0n, lsl], __th_4);
  const __th_6 = xaSbaS("ub 1 0 0 4;cr 1 25", __th_5);
  const __th_7 = cons([sym("bcond"), "hi", rb], __th_6);
  const __th_8 = xaSbaS("lv 24 24 1;sr 25 25 1;ub 0 0 6 31", __th_7);
  const __th_9 = cons([sym("b"), lgot], __th_8);
  const __th_10 = cons([sym("lbl"), lsl], __th_9);
  const __th_11 = xaSbaS("add-i12 11 20 1;mz 6 1 0", __th_10);
  const __th_12 = cons([sym("lbl"), llp], __th_11);
  const __th_13 = xaSbaS("ci 6 16", __th_12);
  const __th_14 = cons([sym("bcond"), "hi", rb], __th_13);
  const __th_15 = xaSbaS("cr 6 25", __th_14);
  const __th_16 = cons([sym("bcond"), "hi", rb], __th_15);
  const __th_17 = xaSbaS("si 2 6 1;al 2 11 2 2;lw 9 2 0;sb 9 9 0 31;mz 1 64 0;sr 1 1 6;lsrv 0 24 1;cr 0 9", __th_16);
  const __th_18 = cons([sym("bcond"), "ge", lnx], __th_17);
  const __th_19 = xaSbaS("lv 24 24 6;sr 25 25 6;lw 9 2 64;sb 9 9 0 31;ar 0 0 9;ci 0 0", __th_18);
  const __th_20 = cons([sym("bcond"), "lt", rb], __th_19);
  const __th_21 = xaSbaS("ci 0 255", __th_20);
  const __th_22 = cons([sym("bcond"), "hi", rb], __th_21);
  const __th_23 = xaSbaS("ar 0 11 0;lb 0 0 128", __th_22);
  const __th_24 = cons([sym("b"), lgot], __th_23);
  const __th_25 = cons([sym("lbl"), lnx], __th_24);
  const __th_26 = xaSbaS("ai 6 6 1", __th_25);
  const __th_27 = cons([sym("b"), llp], __th_26);
  return cons([sym("lbl"), lgot], __th_27);
}

/** Emit fast 1-bit refill for Progressive AC Refine (98.5% skipped via single `cbnz x25`). */
// local
function xaR5aJpRefill1(pfx: unknown, acc: unknown): unknown {
  const lok = (pfx + "_1ok");
  const __th_1 = acc;
  const __th_2 = cons([sym("cbnz"), 25n, lok], __th_1);
  const __th_3 = xaR5aJdecRefillEx((pfx + "_1r"), -1n, __th_2);
  return cons([sym("lbl"), lok], __th_3);
}

/** Emit Progressive AC First (mode=0) block body: x19=bptr, x26=eb, x27=se, x16=k, [sp+248]=ss, [sp+256]=al. */
// local
function xaR5aJprogAcFirstOnto(acc: unknown): unknown {
  const __th_1 = xaSbaS(
    "l .Lq4g;cz 26 .Lq4h;si 26 26 1;b .Lqf;l .Lq4h;lx 16 31 248;l .Lq0d;cr 16 27;bc gt .Lqf",
    acc
  );
  const __th_2 = xaR5aJpAchuff(".Lq5W", ".Lq7", __th_1);
  const __th_3 = xaSbaS(
    "ub 9 0 0 3;ub 0 0 4 7;nz 9 .Lq4i;ci 0 15;bc ne .Lq4j;ai 16 16 16;ai 6 27 1;cr 16 6;bc gt .Lq7;b .Lq0d;l .Lq4j;cz 0 .Lqf;mr 9 0;cr 9 25;bc ls .Lq4k",
    __th_2
  );
  const __th_4 = xaR5aJdecRefillEx(".Lq5X", -1n, __th_3);
  return xaSbaS(
    "cr 9 25;bc hi .Lq7;l .Lq4k;mz 1 64 0;sr 1 1 9;lsrv 6 24 1;lv 24 24 9;sr 25 25 9;mz 26 1 0;lv 26 26 9;ar 26 26 6;si 26 26 1;b .Lqf;l .Lq4i;ci 9 10;bc hi .Lq7;ar 16 16 0;cr 16 27;bc gt .Lq7;cr 9 25;bc hi .Lq7;mz 1 64 0;sr 1 1 9;lsrv 0 24 1;ci 24 0;bc lt .Lq4l;r3 2854223872 2 31 24;lsrv 2 2 1;sr 0 31 2;l .Lq4l;lv 24 24 9;sr 25 25 9;lx 1 31 256;lv 0 0 1;al 11 19 16 1;str-h 0 11 0;ai 16 16 1;b .Lq0d",
    __th_4
  );
}

/** Emit Progressive AC Refine (mode=1) block body: NEON all-zero AC skip on eb>0 + lazy 128B snapshot at [sp+0..127] for exact rollback! */
// local
function xaR5aJprogAcRefOnto(acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaSbaS("l .Lq4m;lx 16 31 248;nz 26 .Lq4n", __th_1);
  const __th_3 = xaR5aLdq8(0n, 19n, 0n, 0n, __th_2);
  const __th_4 = xaR5aStq8(0n, 31n, 0n, 0n, __th_3);
  const __th_5 = xaSbaS("mz 6 1 0;sx 6 31 352;l .Lq4o;cr 16 27;bc gt .Lqf", __th_4);
  const __th_6 = xaR5aJpAchuff(".Lq5Y", ".Lqb", __th_5);
  const __th_7 = xaSbaS(
    "ub 9 0 0 3;ub 0 0 4 7;ci 9 1;bc hi .Lqb;cz 9 .Lq4p;cz 25 .Lqb;mr 11 14;ci 24 0;bc lt .Lq4q;mr 11 15;l .Lq4q;sx 11 31 344;ar 24 24 24;si 25 25 1;mr 9 0;mz 10 1 0;b .Lqo;l .Lq4p;ci 0 15;bc ne .Lq4r;mz 9 15 0;mz 10 0 0;b .Lqo;l .Lq4r;nz 0 .Lq4s;mz 26 1 0;b .Lqz;l .Lq4s;mr 9 0;cr 9 25;bc ls .Lq4t",
    __th_6
  );
  const __th_8 = xaR5aJdecRefillEx(".Lq5Z", -1n, __th_7);
  const __th_9 = xaSbaS(
    "cr 9 25;bc hi .Lqb;l .Lq4t;mz 1 64 0;sr 1 1 9;lsrv 6 24 1;lv 24 24 9;sr 25 25 9;mz 26 1 0;lv 26 26 9;ar 26 26 6;b .Lqz;l .Lqo;cr 16 27;bc gt .Lqb;al 11 19 16 1;ldr-h 0 11 0;cz 0 .Lq4u",
    __th_8
  );
  const __th_10 = xaR5aJpRefill1(".Lq60", __th_9);
  const __th_11 = xaSbaS(
    "cz 25 .Lqb;ub 6 24 63 63;ar 24 24 24;si 25 25 1;cz 6 .Lq4v;al 11 19 16 1;ldr-h 0 11 0;sb 0 0 0 15;mr 2 14;ci 0 0;bc ge .Lq4w;mr 2 15;l .Lq4w;ar 0 0 2;str-h 0 11 0;l .Lq4v;ai 16 16 1;b .Lqo;l .Lq4u;cz 9 .Lq4x;si 9 9 1;ai 16 16 1;b .Lqo;l .Lq4x;cz 10 .Lq4y;lx 0 31 344;str-h 0 11 0;l .Lq4y;ai 16 16 1;b .Lq4o;l .Lq4n",
    __th_10
  );
  const __th_12 = xaR5aLdq8(0n, 19n, 0n, 0n, __th_11);
  const __th_13 = xaSbaS(
    "o 16 1 2;o 17 3 4;o 18 5 6;o 16 16 17;o 18 18 7;o 16 16 18;qe 0 16;r2 1310211072 6 16;or 0 0 6;qe 6 0;ub 6 6 16 63;or 0 0 6;r2 1310211072 6 0;or 0 0 6;cz 0 .Lq0e",
    __th_12
  );
  const __th_14 = xaR5aStq8(0n, 31n, 0n, 0n, __th_13);
  const __th_15 = xaSbaS(
    "mz 6 1 0;sx 6 31 352;l .Lqz;cr 16 27;bc gt .Lq0e;al 11 19 16 1;ldr-h 0 11 0;cz 0 .Lq0f",
    __th_14
  );
  const __th_16 = xaR5aJpRefill1(".Lq61", __th_15);
  const __th_17 = xaSbaS(
    "cz 25 .Lqb;ub 6 24 63 63;ar 24 24 24;si 25 25 1;cz 6 .Lq0f;al 11 19 16 1;ldr-h 0 11 0;sb 0 0 0 15;mr 2 14;ci 0 0;bc ge .Lq4z;mr 2 15;l .Lq4z;ar 0 0 2;str-h 0 11 0;l .Lq0f;ai 16 16 1;b .Lqz;l .Lq0e;si 26 26 1;b .Lqf;l .Lqb;lx 6 31 352;cz 6 .Lq7",
    __th_16
  );
  const __th_18 = xaR5aLdq8(0n, 31n, 0n, 0n, __th_17);
  const __th_19 = xaR5aStq8(0n, 19n, 0n, 0n, __th_18);
  return xaSbaS("b .Lq7", __th_19);
}

/** Emit AArch64 `flt 19 mode=0/1` (bpp=6/7 on rt_r5_jdec_hw) Progressive AC First / AC Refine leaf! */
// local
function xaR5aJprogAcOnto(acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaSbaS("l .Lq0g;si 31 31 384", __th_1);
  const __th_3 = xaR5aLdstX19(sym("str-x"), 128n, 0n, __th_2);
  const __th_4 = xaSbaS(
    "sx 1 31 208;sx 2 31 216;mr 20 3;si 0 5 6;sx 0 31 232;ar 21 2 15;si 23 21 4;ar 8 1 4;sx 8 31 224;lx 22 8 0;ar 22 2 22;lx 24 8 8;lx 25 8 16;nz 25 .Lq4A;mz 24 0 0;b .Lq4B;l .Lq4A;mz 1 64 0;sr 1 1 25;lv 24 24 1;l .Lq4B;lx 0 8 24;sx 0 31 280;lx 1 8 32;sx 1 31 240;lx 26 8 40;lx 6 8 48;ub 7 6 0 5;sx 7 31 248;ub 27 6 8 13;ub 1 6 16 19;sx 1 31 256;mz 14 1 0;lv 14 14 1;sr 15 31 14;ub 7 6 24 39;sx 7 31 264;ub 7 6 40 55;sx 7 31 272;udiv 1 0 7;sx 1 31 296;mul 2 1 7;sr 2 0 2;sx 2 31 288",
    __th_3
  );
  const __th_5 = xaR5aHoistSwarFf(__th_4);
  const __th_6 = xaSbaS(
    "l .Lq4C;lx 0 31 280;lx 1 31 240;cr 0 1;bc hs .Lq4D;sx 22 31 304;sx 24 31 312;sx 25 31 320;sx 26 31 328;sx 31 31 352;lx 0 31 296;lx 1 31 264;mul 19 0 1;lx 0 31 288;ar 19 19 0;lx 0 31 208;al 19 0 19 7;lx 0 31 232;cz 0 .Lq4g;b .Lq4m",
    __th_5
  );
  const __th_7 = xaR5aJprogAcFirstOnto(__th_6);
  const __th_8 = xaR5aJprogAcRefOnto(__th_7);
  const __th_9 = xaSbaS(
    "l .Lqf;lx 0 31 280;ai 0 0 1;sx 0 31 280;lx 0 31 288;ai 0 0 1;lx 1 31 272;cr 0 1;bc lo .Lq4E;mz 0 0 0;lx 1 31 296;ai 1 1 1;sx 1 31 296;l .Lq4E;sx 0 31 288;b .Lq4C;l .Lq7;lx 22 31 304;lx 24 31 312;lx 25 31 320;lx 26 31 328;mz 7 2 0;b .Lq4F;l .Lq4D;mz 7 1 0;l .Lq4F;nz 25 .Lq4G;mz 24 0 0;b .Lq4H;l .Lq4G;mz 1 64 0;sr 1 1 25;lsrv 24 24 1;l .Lq4H;lx 8 31 224;lx 2 31 216;sr 22 22 2;sx 22 8 0;sx 24 8 8;sx 25 8 16;lx 0 31 280;sx 0 8 24;sx 26 8 40;sx 7 8 56",
    __th_8
  );
  const __th_10 = xaR5aLdstX19(sym("ldr-x"), 128n, 0n, __th_9);
  return xaSbaS("ai 31 31 384;mz 0 1 0;b .Lqj", __th_10);
}

/** Emit Progressive DC Refine (ah>0) MCU body for `.Lq0h` (6 raw bits -> 4 Y + Cb + Cr s16 slots). */
// local
function xaR5aJprogDcRefOnto(acc: unknown): unknown {
  const __th_1 = xaR5aJdecRefillEx(".Lq62", -1n, xaSbaS("l .Lq4I", acc));
  return xaSbaS(
    "ci 25 6;bc lo .Lq8;ub 8 24 58 63;mz 1 6 0;lv 24 24 1;si 25 25 6;lx 1 31 96;mz 9 1 0;lv 9 9 1;lx 11 31 120;ar 6 26 26;mul 6 6 11;ar 6 6 27;ar 6 6 27;al 6 19 6 1;ar 11 11 11;mz 0 0 0;tbz 8 5 .Lq4J;mr 0 9;l .Lq4J;str-h 0 6 0;mz 0 0 0;tbz 8 4 .Lq4K;mr 0 9;l .Lq4K;str-h 0 6 2;ar 6 6 11;mz 0 0 0;tbz 8 3 .Lq4L;mr 0 9;l .Lq4L;str-h 0 6 0;mz 0 0 0;tbz 8 2 .Lq4M;mr 0 9;l .Lq4M;str-h 0 6 2;lx 11 31 128;mul 6 26 11;ar 6 6 27;ar 6 6 6;lx 7 31 136;ar 7 7 6;ar 7 7 19;mz 0 0 0;tbz 8 1 .Lq4N;mr 0 9;l .Lq4N;str-h 0 7 0;lx 7 31 144;ar 7 7 6;ar 7 7 19;mz 0 0 0;tbz 8 0 .Lq4O;mr 0 9;l .Lq4O;str-h 0 7 0;b .Lq0i",
    __th_1
  );
}

/** Emit AArch64 `flt 19 mode=3` (bpp=9 on rt_r5_jdec_hw) Progressive 4:2:0 Interleaved DC First/Refine leaf! */
// local
function xaR5aJprogDcOnto(acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaSbaS("l .Lq0h;si 31 31 224", __th_1);
  const __th_3 = xaR5aLdstX19(sym("str-x"), 0n, 0n, __th_2);
  const __th_4 = xaSbaS(
    "mr 19 1;mr 20 2;mr 14 3;ar 8 1 4;sx 8 31 80;lx 22 8 0;ar 22 2 22;lx 0 8 8;sx 0 31 88;lx 0 8 16;sx 0 31 96;lx 6 8 24;ub 0 6 0 15;sx 0 31 104;ub 0 6 16 31;sx 0 31 112;ub 0 6 32 47;sx 0 31 120;ub 0 6 48 63;sx 0 31 128;lx 0 8 32;sx 0 31 136;lx 0 8 40;sx 0 31 144;lx 0 8 48;sx 0 31 152;lx 21 8 56;ar 21 2 21;si 23 21 4;mz 24 0 0;mz 25 0 0;sx 24 31 160;sx 24 31 168;sx 24 31 176",
    __th_3
  );
  const __th_5 = xaR5aHoistSwarFf(__th_4);
  const __th_6 = xaSbaS(
    "mz 26 0 0;l .Lq4P;lx 0 31 112;cr 26 0;bc hs .Lq4Q;mz 27 0 0;l .Lq4R;lx 0 31 104;cr 27 0;bc hs .Lq4S;lx 0 31 88;nz 0 .Lq4I;mz 16 0 0;l .Lq4T;ci 16 6;bc hs .Lq0i;mz 17 0 0;ci 16 4;bc lo .Lq4U;si 17 16 3;l .Lq4U;lx 7 31 152;ub 1 17 61 60;lsrv 7 7 1;ub 7 7 0 0",
    __th_5
  );
  const __th_7 = xaR5aJdecRefillEx(".Lq63", -1n, __th_6);
  const __th_8 = xaSbaS(
    "ci 25 10;bc lo .Lq0j;ub 0 24 54 63;al 11 14 7 12;ldr-rw 0 11 0 1;cz 0 .Lq0j;ub 1 0 0 4;cr 1 25;bc hi .Lq8;lv 24 24 1;sr 25 25 1;ub 6 0 5 5;cz 6 .Lq4V;ub 0 0 10 31;si 0 0 2048;b .Lq0k;l .Lq0j;add-i12 11 14 2;al 11 11 7 9;mz 6 1 0;l .Lq4W;ci 6 16;bc hi .Lq8;cr 6 25;bc hi .Lq8;si 2 6 1;al 2 11 2 2;lw 9 2 0;sb 9 9 0 31;mz 1 64 0;sr 1 1 6;lsrv 0 24 1;cr 0 9;bc ge .Lq4X;lv 24 24 6;sr 25 25 6;lw 9 2 64;sb 9 9 0 31;ar 0 0 9;ci 0 0;bc lt .Lq8;ci 0 255;bc hi .Lq8;ar 0 11 0;lb 0 0 128;b .Lq4Y;l .Lq4X;ai 6 6 1;b .Lq4W;l .Lq4V;ub 0 0 6 31;l .Lq4Y;ci 0 11;bc hi .Lq8;cz 0 .Lq0k;mr 9 0",
    __th_7
  );
  const __th_9 = xaR5aJdecRefillEx(".Lq64", -1n, __th_8);
  const __th_10 = xaSbaS(
    "cr 9 25;bc hi .Lq8;mz 1 64 0;sr 1 1 9;lsrv 0 24 1;ci 24 0;bc lt .Lq4Z;r3 2854223872 2 31 24;lsrv 2 2 1;sr 0 31 2;l .Lq4Z;lv 24 24 9;sr 25 25 9;l .Lq0k;ai 11 31 160;al 11 11 17 3;lx 2 11 0;ar 0 0 2;sx 0 11 0;lx 1 31 96;lv 0 0 1;ci 16 4;bc hs .Lq50;ar 6 26 26;ub 1 16 1 1;ar 6 6 1;lx 11 31 120;mul 6 6 11;ar 2 27 27;ub 1 16 0 0;ar 6 6 2;ar 6 6 1;al 6 19 6 1;str-h 0 6 0;b .Lq51;l .Lq50;lx 11 31 128;mul 6 26 11;ar 6 6 27;ar 6 6 6;lx 11 31 136;ci 16 4;bc eq .Lq52;lx 11 31 144;l .Lq52;ar 6 6 11;ar 6 6 19;str-h 0 6 0;l .Lq51;ai 16 16 1;b .Lq4T",
    __th_9
  );
  const __th_11 = xaR5aJprogDcRefOnto(__th_10);
  const __th_12 = xaSbaS(
    "l .Lq0i;ai 27 27 1;b .Lq4R;l .Lq4S;ai 26 26 1;b .Lq4P;l .Lq8;mz 7 2 0;b .Lq53;l .Lq4Q;mz 7 1 0;l .Lq53;lx 8 31 80;sr 22 22 20;ub 0 25 3 63;sr 22 22 0;sx 22 8 0;sx 7 8 56",
    __th_11
  );
  const __th_13 = xaR5aLdstX19(sym("ldr-x"), 0n, 0n, __th_12);
  return xaSbaS("ai 31 31 224;mz 0 1 0;b .Lqj", __th_13);
}

/** Top-level AArch64 NEON fused JPEG decoder leaf (`rt_r5_jdec_hw`: flt 16 modes 0..9 & flt 19 bpp=6/7/8/9/10). */
// local
function xaR5aJdecIr(lbl: unknown): unknown {
  return reverse(
    (() => {
      const __th_1 = [[sym("lbl"), lbl]];
      const __th_2 = xaSbaS(
        "ub 15 0 12 63;ub 5 0 4 7;ub 0 0 0 3;ci 5 6;bc eq .Lq0g;ci 5 7;bc eq .Lq0g;ci 5 8;bc eq .Lq41;ci 5 9;bc eq .Lq0h;ci 5 10;bc eq .Lq4b;ci 5 2;bc ne .Lq54",
        __th_1
      );
      const __th_3 = xaR5aJdecRowOnto(__th_2);
      const __th_4 = xaR5aJprogIdctOnto(__th_3);
      const __th_5 = xaR5aJprogAcOnto(__th_4);
      const __th_6 = xaR5aJprogDcOnto(__th_5);
      const __th_7 = xaR5aJprogSafeOnto(__th_6);
      const __th_8 = xaSbaS("l .Lq54;mz 0 0 0;l .Lqj;sx 31 28 224;ret", __th_7);
      const __th_9 = xaR5aIdct8InregOnto(__th_8);
      return xaR5aJdecSlowRefillOnto(__th_9);
    })()
  );
}

/** Emit AArch64 pure-GPR SWAR `flt 14` JPEG token bitstream emitter (x1=dp, x2=toks, x3=htab, x4=cnt). */
// local
function xaR5aJencEmitOnto(acc: unknown): unknown {
  const __th_1 = acc;
  return xaSbaS(
    "l .Lq55;nz 5 .LqA;lw 5 1 0;ar 5 1 5;lw 8 1 4;si 8 8 16;ar 8 1 8;ldur-x 12 1 12;lw 13 1 20;mz 9 0 0;mz 14 257 0;movk 14 257 1;mz 15 32896 0;movk 15 32896 1;l .Lq56;cr 9 4;bc hs .Lqg;cr 5 8;bc hi .Lqg;ldr-rw 7 2 9 1;ub 6 7 26 31;nz 6 .Lqg;ub 11 7 16 25;ldr-rw 0 3 11 1;ub 6 0 16 31;ub 0 0 0 15;ub 11 7 12 15;ar 10 6 11;ci 10 32;bc hi .Lqg;lv 0 0 11;ub 7 7 0 11;or 0 0 7;lv 12 12 10;or 12 12 0;ar 13 13 10;ci 13 32;bc lo .Lq0l;si 13 13 32;lsrv 0 12 13;ub 0 0 0 31;mvn-r 6 0;sr 6 6 14;and-r 6 6 0;and-r 6 6 15;nz 6 .Lq57;rev32 0 0;sw 0 5 0;ai 5 5 4;b .Lq0l;l .Lq57;rev32 0 0;mz 6 4 0;l .Lq58;ub 7 0 0 7;str-b 7 5 0;ai 5 5 1;ci 7 255;bc ne .Lq59;str-b 31 5 0;ai 5 5 1;l .Lq59;ub 0 0 8 63;si 6 6 1;nz 6 .Lq58;l .Lq0l;ai 9 9 1;b .Lq56;l .Lqg;ci 13 8;bc lo .Lq5a;si 13 13 8;lsrv 6 12 13;ub 6 6 0 7;str-b 6 5 0;ai 5 5 1;ci 6 255;bc ne .Lqg;str-b 31 5 0;ai 5 5 1;b .Lqg;l .Lq5a;mz 6 1 0;lv 6 6 13;si 6 6 1;and-r 12 12 6;sr 5 5 1;sw 5 1 0;stur-x 12 1 12;sw 13 1 20;sw 9 1 56;mz 0 1 0;b .Lq00",
    __th_1
  );
}

/** Top-level AArch64 NEON fused JPEG encoder leaf (`rt_r5_jenc_hw`: flt 14 SWAR emit & flt 15 modes 0/1/4/5/11/12/13/15). */
// local
function xaR5aJencIr(lbl: unknown): unknown {
  return reverse(
    (() => {
      const __th_1 = [[sym("lbl"), lbl]];
      const __th_2 = xaSbaS(
        "ub 15 0 12 63;ub 5 0 4 7;ub 0 0 0 3;ci 0 14;bc eq .Lq55;ci 0 15;bc ne .LqA;ci 5 0;bc eq .Lqa;ci 5 1;bc eq .Lqa;ci 5 4;bc eq .Lqa;ci 5 5;bc eq .Lqa;ci 5 11;bc eq .Lqa;ci 5 12;bc eq .Lqa;ci 5 13;bc eq .Lqa;ci 5 14;bc eq .Lqa;ci 5 15;bc ne .LqA",
        __th_1
      );
      const __th_3 = xaR5aJencRowOnto(__th_2);
      const __th_4 = xaR5aJencEmitOnto(__th_3);
      return xaSbaS("l .LqA;mz 0 0 0;l .Lq00;sx 31 28 224;ret", __th_4);
    })()
  );
}

/**
 * --- Hand-assembled AArch64 ARMv8.0 NEON SIMD Batch Leaf (`rt_simd_batch_hw`) ---
 * Materialize 32-bit unsigned constant `v` into AArch64 GPR `r`.
 */
// local
function xaSbaLi32(r: unknown, v: unknown, acc: unknown): unknown {
  const lo = (v & 65535n);
  const hi = ((v >> 16n) & 65535n);
  if ((hi === 0n)) {
    return cons([sym("movz"), r, lo, 0n], acc);
  } else {
    return cons([sym("movk"), r, hi, 1n], cons([sym("movz"), r, lo, 0n], acc));
  }
}

/** Broadcast 32-bit constant `v` into NEON `s4` vector register `vd` via `x14`. */
// local
function xaSbaDup(vd: unknown, v: unknown, acc: unknown): unknown {
  return cons([sym("v-dup-gpr"), sym("s4"), vd, 14n], xaSbaLi32(14n, v, acc));
}

/** Broadcast space-separated `vd val` pairs from string `s[i..n)`. */
// local
function xaSbaDupsLp(s: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    const s1 = stringFind(s, " ", i);
    const s2 = stringFind(s, " ", al_wrap((s1 + 1n)));
    const e = ((s2 < 0n) ? n : s2);
    return xaSbaDupsLp(s, al_wrap((e + 1n)), n, xaSbaDup(xaSbaDu(s, i, s1, 0n), xaSbaDu(s, al_wrap((s1 + 1n)), e, 0n), acc));
  }
}

/** Broadcast space-separated `vd val` pairs from string `s` onto `acc`. */
// local
function xaSbaDups(s: unknown, acc: unknown): unknown {
  if (al_equal(s, "")) {
    return acc;
  } else {
    return xaSbaDupsLp(s, 0n, al_len(s), acc);
  }
}

/** Emit NEON `shl.4s vd, vn, #s`. */
// local
function xaSbaShl(vd: unknown, vn: unknown, s: unknown, acc: unknown): unknown {
  return cons(xaR4aR2((1327518720n | al_wrap((s << 16n))), vd, vn), acc);
}

/** Emit NEON `sshr.4s vd, vn, #s`. */
// local
function xaSbaSshr(vd: unknown, vn: unknown, s: unknown, acc: unknown): unknown {
  return cons(xaR4aR2((1327498240n | al_wrap((al_wrap((32n - s)) << 16n))), vd, vn), acc);
}

/** Emit NEON unsigned 32x32->64 high-multiply `(vn * vm) >> sh` into `vd` using scratch `t0, t1`. */
// local
function xaSbaMulhi(vd: unknown, vn: unknown, vm: unknown, sh: unknown, t0: unknown, t1: unknown, acc: unknown): unknown {
  const a0 = cons(xaR4aR3(1856028672n, t1, vn, vm), cons(xaR4aR3(782286848n, t0, vn, vm), acc));
  if ((sh === 32n)) {
    return cons(xaR4aR3(1317033984n, vd, t0, t1), a0);
  } else {
    const shw = (1866466304n | al_wrap((al_wrap((64n - sh)) << 16n)));
    return cons(xaR4aR3(1317017600n, vd, t0, t1), cons(xaR4aR2(shw, t1, t1), cons(xaR4aR2(shw, t0, t0), a0)));
  }
}

/** Emit branchless lane-wise `vx == 0 ? 1 : 0` into `vd` (`vz = 0`, `v1 = 1`). */
// local
function xaSbaIsz(vd: unknown, vx: unknown, vz: unknown, v1: unknown, vt: unknown, acc: unknown): unknown {
  return cons(
    [sym("v-eor"), sym("b16"), vd, vd, v1],
    cons(
      [sym("v-ushr"), sym("s4"), vd, vd, 31n],
      cons([sym("v-orr"), sym("b16"), vd, vx, vt], cons([sym("v-sub"), sym("s4"), vt, vz, vx], acc))
    )
  );
}

/** Emit 4-key scalar `fmix64` spilling lo32 / (hi32 | 1) to `[sp + 0..31]`. */
// local
function xaSbaFmix4(k: unknown, acc: unknown): unknown {
  if ((k >= 4n)) {
    return acc;
  } else {
    return xaSbaFmix4((k + 1n), cons(
      [sym("str-w"), 6n, 31n, (16n + (k * 4n))],
      xaSbaS(
        "ubfm 6 6 32 63;movz 7 1 0;or 6 6 7",
        cons(
          [sym("str-w"), 6n, 31n, (k * 4n)],
          xaSbaS(
            "eor-r 6 6 14;ubfm 7 6 33 63;eor-r 6 6 7;mul 6 6 12;ubfm 7 6 33 63;eor-r 6 6 7;mul 6 6 13;ubfm 7 6 33 63;eor-r 6 6 7",
            cons([sym("ldr-x"), 6n, 2n, (k * 8n)], acc)
          )
        )
      )
    ));
  }
}

/** Emit 4-lane NEON Murmur3 finalizer + Lemire fast-range column index into `vd`. */
// local
function xaSbaCol4(vd: unknown, vn: unknown, acc: unknown): unknown {
  return xaSbaMulhi(vd, vd, 22n, 32n, 4n, 5n, (() => {
    const __th_1 = acc;
    const __th_2 = cons([sym("v-ushr"), sym("s4"), 4n, vn, 16n], __th_1);
    const __th_3 = cons([sym("v-eor"), sym("b16"), vd, vn, 4n], __th_2);
    const __th_4 = cons([sym("v-mul"), sym("s4"), vd, vd, 20n], __th_3);
    const __th_5 = cons([sym("v-ushr"), sym("s4"), 4n, vd, 13n], __th_4);
    const __th_6 = cons([sym("v-eor"), sym("b16"), vd, vd, 4n], __th_5);
    const __th_7 = cons([sym("v-mul"), sym("s4"), vd, vd, 21n], __th_6);
    const __th_8 = cons([sym("v-ushr"), sym("s4"), 4n, vd, 16n], __th_7);
    return cons([sym("v-eor"), sym("b16"), vd, vd, 4n], __th_8);
  })());
}

/** Emit one CMS3 row saturating-add (`add-p`) or running-min lookup for lane offset `o`. */
// local
function xaSbaCmsRow(r: unknown, o: unknown, base: unknown, addP: unknown, acc: unknown): unknown {
  return xaSbaS(
    (al_truthy(addP) ? "ldr-w 7 6 0;sbfm 7 7 0 31;add-r 7 7 15;cmp-r 7 16;csel 7 16 7 \"gt\";str-w 7 6 0" : ((r === 0n) ? "ldr-w 7 6 0;sbfm 7 7 0 31" : "ldr-w 8 6 0;sbfm 8 8 0 31;cmp-r 8 7;csel 7 8 7 \"lt\"")),
    cons(
      [sym("add-r"), 6n, base, 6n],
      cons([sym("ubfm"), 6n, 6n, 62n, 61n], cons([sym("ldr-w"), 6n, 31n, ((r * 16n) + o)], acc))
    )
  );
}

/** Apply 4-key CMS3 row updates or unbiased min-sum accumulation across all 3 rows. */
// local
function xaSbaCmsApply4(j: unknown, addP: unknown, acc: unknown): unknown {
  if ((j >= 4n)) {
    return acc;
  } else {
    const o = (j * 4n);
    const a1 = (() => {
      const __th_1 = acc;
      const __th_2 = xaSbaCmsRow(0n, o, 1n, addP, __th_1);
      const __th_3 = xaSbaCmsRow(1n, o, 10n, addP, __th_2);
      return xaSbaCmsRow(2n, o, 11n, addP, __th_3);
    })();
    return xaSbaCmsApply4((j + 1n), addP, (al_truthy(addP) ? a1 : xaSbaS("add-r 7 7 16;add-r 15 15 7", a1)));
  }
}

/** Emit 4-key NEON CMS3 add (`add-p = t`) or query-sum (`add-p = nil`) loop body. */
// local
function xaSbaCmsLoop(lblL: unknown, addP: unknown, acc: unknown): unknown {
  const __th_1 = cons([sym("lbl"), lblL], acc);
  const __th_2 = xaSbaFmix4(0n, __th_1);
  const __th_3 = xaSbaS("add-i 2 2 32;lq 0 31 0;lq 1 31 16;v-add s4 2 0 1;v-add s4 3 2 1", __th_2);
  const __th_4 = xaSbaCol4(0n, 0n, __th_3);
  const __th_5 = xaSbaCol4(2n, 2n, __th_4);
  const __th_6 = xaSbaCol4(3n, 3n, __th_5);
  const __th_7 = xaSbaS("sq 0 31 0;sq 2 31 16;sq 3 31 32", __th_6);
  const __th_8 = xaSbaCmsApply4(0n, addP, __th_7);
  const __th_9 = cons([sym("sub-i"), 17n, 17n, 4n], __th_8);
  const __th_10 = cons([sym("cbnz"), 17n, lblL], __th_9);
  return xaSbaS(
    (al_truthy(addP) ? "add-i 31 31 64;mov-rr 0 4;b .Lqh" : "add-i 31 31 64;mov-rr 0 15;b .Lqh"),
    __th_10
  );
}

/** Emit one unary or binary 4-lane NEON vector loop arm (`op` in `2..6`). */
// local
function xaSbaOpLoop(le: unknown, ll: unknown, twoP: unknown, pre: unknown, body: unknown, acc: unknown): unknown {
  const __th_1 = cons([sym("lbl"), le], acc);
  const __th_2 = xaSbaS(
    (
      al_truthy(twoP)
        ? "mov-rr 6 2;mov-rr 7 3;mov-rr 8 1;mov-rr 9 4"
        : "mov-rr 6 2;mov-rr 7 1;mov-rr 8 4"
    ),
    __th_1
  );
  const __th_3 = xaSbaDups(pre, __th_2);
  const __th_4 = cons([sym("lbl"), ll], __th_3);
  const __th_5 = xaSbaS((al_truthy(twoP) ? "ldr-q 0 6 0;ldr-q 1 7 0" : "ldr-q 0 6 0"), __th_4);
  const __th_6 = xaSbaS(body, __th_5);
  const __th_7 = xaSbaS(
    (
      al_truthy(twoP)
        ? "str-q 0 8 0;add-i 6 6 16;add-i 7 7 16;add-i 8 8 16;sub-i 9 9 4"
        : "str-q 0 7 0;add-i 6 6 16;add-i 7 7 16;sub-i 8 8 4"
    ),
    __th_6
  );
  const __th_8 = cons([sym("cbnz"), (al_truthy(twoP) ? 9n : 8n), ll], __th_7);
  return xaSbaS("mov-rr 0 4;b .Lqh", __th_8);
}

/** Emit AArch64 NEON `rt_simd_batch_hw(x0=opm, x1=p0, x2=p1, x3=p2, x4=p3, x5=p4) -> x0`. */
// local
function xaA64SimdBatchIr(lbl: unknown): unknown {
  return reverse(
    (() => {
      const __th_1 = [[sym("lbl"), lbl]];
      const __th_2 = xaSbaS(
        "ubfm 0 0 0 7;cmp-i 0 0;bcond \"eq\" .Lq5b;cmp-i 0 1;bcond \"eq\" .Lq5c;cmp-i 0 2;bcond \"eq\" .Lq5d;cmp-i 0 3;bcond \"eq\" .Lq5e;cmp-i 0 4;bcond \"eq\" .Lq5f;cmp-i 0 5;bcond \"eq\" .Lq5g;cmp-i 0 6;bcond \"eq\" .Lq5h;cmp-i 0 7;bcond \"eq\" .Lq5i;cmp-i 0 8;bcond \"eq\" .Lq5j;movz 0 0 0;b .Lqh;lbl .Lq5b;mov-rr 6 2;mov-rr 7 4",
        __th_1
      );
      const __th_3 = xaSbaDups("16 1887938 17 0", __th_2);
      const __th_4 = xaSbaS(
        "lbl .Lq5k;lq 0 6 0;a 0 0 16;r3 1856005120 17 17 0;add-i 6 6 16;sub-i 7 7 4;nz 7 .Lq5k;r2 1857071104 0 17;r2 505806848 8 0",
        __th_3
      );
      const __th_5 = xaSbaLi32(9n, 74217275n, __th_4);
      const __th_6 = xaSbaS("cmp-r 8 9;bcond \"hi\" .LqB;mov-rr 6 2;mov-rr 7 1;mov-rr 8 4", __th_5);
      const __th_7 = xaSbaDups("16 1888244 17 30103606 18 146097 19 2939745 20 1461 21 2141 22 197913 23 31345 24 3 25 100 26 3200 27 12 28 1", __th_6);
      const __th_8 = xaSbaS("lbl .Lq5l;lq 0 6 0;a 0 0 16", __th_7);
      const __th_9 = xaSbaShl(0n, 0n, 2n, __th_8);
      const __th_10 = xaSbaS("a 0 0 24", __th_9);
      const __th_11 = xaSbaMulhi(1n, 0n, 17n, 42n, 2n, 3n, __th_10);
      const __th_12 = xaSbaS("m 2 1 18;s 0 0 2;u 0 0 2", __th_11);
      const __th_13 = xaSbaShl(0n, 0n, 2n, __th_12);
      const __th_14 = xaSbaS("a 0 0 24", __th_13);
      const __th_15 = xaSbaMulhi(2n, 0n, 19n, 32n, 3n, 4n, __th_14);
      const __th_16 = xaSbaS("m 3 2 20;s 0 0 3;u 0 0 2;m 0 0 21;a 0 0 22;u 3 0 16", __th_15);
      const __th_17 = xaSbaShl(0n, 0n, 16n, __th_16);
      const __th_18 = xaSbaS(
        "u 0 0 16;m 0 0 23;u 0 0 26;a 0 0 28;a 4 3 24;u 4 4 4;m 5 1 25;a 5 5 2;a 5 5 4;s 5 5 26;m 1 4 27;s 3 3 1",
        __th_17
      );
      const __th_19 = xaSbaShl(5n, 5n, 9n, __th_18);
      const __th_20 = xaSbaShl(3n, 3n, 5n, __th_19);
      const __th_21 = xaSbaS(
        "o 5 5 3;o 0 5 0;sq 0 7 0;add-i 6 6 16;add-i 7 7 16;sub-i 8 8 4;nz 8 .Lq5l;mov-rr 0 4;b .Lqh;lbl .Lq5c;mov-rr 6 2;mov-rr 7 4",
        __th_20
      );
      const __th_22 = xaSbaDups("16 0 17 0 18 3199 19 83887 20 100 21 3 22 1 23 0 24 2 25 14", __th_21);
      const __th_23 = xaSbaS("lbl .Lq5m;lq 0 6 0", __th_22);
      const __th_24 = xaSbaSshr(1n, 0n, 9n, __th_23);
      const __th_25 = xaSbaShl(2n, 0n, 23n, __th_24);
      const __th_26 = xaSbaS("u 2 2 28", __th_25);
      const __th_27 = xaSbaShl(0n, 0n, 27n, __th_26);
      const __th_28 = xaSbaS("u 0 0 27;a 3 1 18;r3 1856005120 16 16 3;s 4 2 22", __th_27);
      const __th_29 = xaSbaShl(4n, 4n, 2n, __th_28);
      const __th_30 = xaSbaS(
        "r3 1856005120 17 17 4;s 4 0 22;r3 1856005120 17 17 4;a 3 3 22;u 4 3 2;m 5 4 19;u 5 5 21;n 1 3 21",
        __th_29
      );
      const __th_31 = xaSbaIsz(1n, 1n, 23n, 22n, 4n, __th_30);
      const __th_32 = xaSbaS("m 4 5 20;s 3 3 4;s 4 23 3;o 3 3 4;u 3 3 31;n 5 5 21", __th_31);
      const __th_33 = xaSbaIsz(5n, 5n, 23n, 22n, 4n, __th_32);
      const __th_34 = xaSbaS("o 3 3 5;n 1 1 3;s 3 2 24", __th_33);
      const __th_35 = xaSbaIsz(3n, 3n, 23n, 22n, 4n, __th_34);
      const __th_36 = xaSbaS("u 4 2 3;a 4 2 4;n 4 4 22;a 0 0 25;s 0 0 4", __th_35);
      const __th_37 = xaSbaShl(5n, 3n, 1n, __th_36);
      const __th_38 = xaSbaS(
        "n 3 3 1;s 5 5 3;a 0 0 5;r3 1856005120 17 17 0;add-i 6 6 16;sub-i 7 7 4;nz 7 .Lq5m;r2 1857071104 0 16;r2 505806848 8 0",
        __th_37
      );
      const __th_39 = xaSbaLi32(9n, 203199n, __th_38);
      const __th_40 = xaSbaS(
        "cmp-r 8 9;bcond \"hi\" .LqB;r2 1857071104 0 17;r2 505806848 8 0;cmp-i 8 44;bcond \"hi\" .LqB;mov-rr 6 2;mov-rr 7 1;mov-rr 8 4",
        __th_39
      );
      const __th_41 = xaSbaDups("16 3200 20 153 22 13108 23 365 25 1888245 26 12", __th_40);
      const __th_42 = xaSbaS("lbl .Lq5n;lq 0 6 0", __th_41);
      const __th_43 = xaSbaSshr(1n, 0n, 9n, __th_42);
      const __th_44 = xaSbaShl(2n, 0n, 23n, __th_43);
      const __th_45 = xaSbaS("u 2 2 28", __th_44);
      const __th_46 = xaSbaShl(0n, 0n, 27n, __th_45);
      const __th_47 = xaSbaS(
        "u 0 0 27;s 3 2 21;u 3 3 31;s 1 1 3;a 1 1 16;u 4 1 2;m 5 4 19;u 5 5 21;s 4 4 5;u 5 5 2;a 4 4 5;s 2 2 21;m 5 3 26;a 2 2 5;m 2 2 20;a 2 2 24;m 2 2 22;u 2 2 16;m 1 1 23;a 1 1 4;a 2 2 0;a 0 1 2;s 0 0 25;sq 0 7 0;add-i 6 6 16;add-i 7 7 16;sub-i 8 8 4;nz 8 .Lq5n;mov-rr 0 4;b .Lqh",
        __th_46
      );
      const __th_48 = xaSbaOpLoop(".Lq5d", ".Lq65", true, "16 2147483648", "e 0 0 16;e 1 1 16;r3 1855982592 0 0 1;e 0 0 16", __th_47);
      const __th_49 = xaSbaOpLoop(".Lq5e", ".Lq66", true, "", "v-smin s4 0 0 1", __th_48);
      const __th_50 = xaSbaOpLoop(".Lq5f", ".Lq67", null, "", "r2 1329005568 0 0", __th_49);
      const __th_51 = xaSbaOpLoop(".Lq5g", ".Lq68", null, "", "r2 1329026048 0 0;u 0 0 28", __th_50);
      const __th_52 = xaSbaOpLoop(".Lq5h", ".Lq69", null, "", "r2 1329288192 0 0;u 0 0 27", __th_51);
      const __th_53 = xaSbaS(
        "lbl .Lq5i;b .Lq5o;lbl .Lq5j;lbl .Lq5o;sub-i 31 31 64;ubfm 10 3 62 61;add-r 10 1 10;ubfm 11 3 61 60;add-r 11 1 11;movz 12 36045 0;movk 12 60757 1;movk 12 45015 2;movk 12 65361 3;movz 13 60499 0;movk 13 6789 1;movk 13 47614 2;movk 13 50382 3;mov-rr 17 4",
        __th_52
      );
      const __th_54 = xaSbaDups("20 2246822507 21 3266489909", __th_53);
      const __th_55 = xaSbaS("v-dup-gpr s4 22 3;cmp-i 0 8;bcond \"eq\" .Lq5p;ldr-x 14 5 0;ldr-x 15 5 8", __th_54);
      const __th_56 = xaSbaLi32(16n, 2147483647n, __th_55);
      const __th_57 = xaSbaCmsLoop(".Lq6a", true, __th_56);
      const __th_58 = xaSbaS("lbl .Lq5p;mov-rr 14 5;movz 15 0 0", __th_57);
      const __th_59 = xaSbaLi32(16n, 2147483648n, __th_58);
      const __th_60 = xaSbaCmsLoop(".Lq6b", null, __th_59);
      return xaSbaS("lbl .LqB;movn 0 0 0;lbl .Lqh;str-x 31 28 224;ret", __th_60);
    })()
  );
}

/** Dispatch R5 hand-assembled AArch64 NEON `a64-media-hw` routines by name (returns nil if not an R5 leaf). */
export function xaA64R5MediaLeafIr(fname: unknown, lbl: unknown): unknown {
  if (al_equal(fname, "rt_r5_png_unfilter_hw")) {
    return xaR5aPngUnfilterIr(lbl);
  } else if (al_equal(fname, "rt_r5_media_ext_hw")) {
    return xaR5aMediaExtIr(lbl);
  } else if (al_equal(fname, "rt_r5_inflate_hw")) {
    return xaR5aInflateIr(lbl);
  } else if (al_equal(fname, "rt_r5_color_hw")) {
    return xaR5aColorIr(lbl);
  } else if (al_equal(fname, "rt_r5_jdec_hw")) {
    return xaR5aJdecIr(lbl);
  } else if (al_equal(fname, "rt_r5_jenc_hw")) {
    return xaR5aJencIr(lbl);
  } else if (al_equal(fname, "rt_r5_vp8l_xform_hw")) {
    return xaR5aVp8lXformIr(lbl);
  } else if (al_equal(fname, "rt_r5_idct8x8_hw")) {
    return xaR5aIdct8x8Ir(lbl);
  } else if (al_equal(fname, "rt_r5_fdct8x8_hw")) {
    return xaR5aFdct8x8Ir(lbl);
  } else if (al_equal(fname, "rt_r5_vp8_lpf_hw")) {
    return xaR5aVp8LpfIr(lbl);
  } else if (al_equal(fname, "rt_simd_batch_hw")) {
    return xaA64SimdBatchIr(lbl);
  } else {
    return null;
  }
}

/**
 * AArch64 VP8L pixel-stream decoder (`xa-r5a-vp8l-port-body`, inlined into `rt_w1r5_vp8l_dec_ext`).
 * Reloads >= 57 valid LSB-first bits of the VP8L stream at bit position q into bw.
 */
// local
function xaR5aVp8lReload(): unknown {
  return [
    sym("set!"),
    sym("bw"),
    [
      sym("shr"),
      [sym("load"), sym("i64"), [sym("i64->ptr"), sym("rp")], [sym("shr"), sym("q"), 3n]],
      [sym("and"), sym("q"), 7n]
    ]
  ];
}

/** Looks up the 10-bit primary entry at table offset off into e, resolving a len==15 secondary link; e=0 on miss. */
// local
function xaR5aVp8lLook(off: unknown, isB: unknown): unknown {
  return [sym("progn"), [sym("set!"), sym("e"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("vt")], [sym("+"), off, [sym("shl"), [sym("and"), sym("bw"), 1023n], 2n]]]]], [sym("if"), [sym("=="), [sym("and"), (al_truthy(isB) ? [sym("shr"), sym("e"), 8n] : sym("e")), 15n], 15n], [sym("let*"), [[sym("sb"), sym("i64"), (al_truthy(isB) ? [sym("and"), sym("e"), 7n] : [sym("and"), [sym("shr"), sym("e"), 4n], 7n])], [sym("ix"), sym("i64"), [sym("+"), [sym("and"), [sym("shr"), sym("e"), (al_truthy(isB) ? 12n : 8n)], 65535n], [sym("and"), [sym("shr"), sym("bw"), 10n], [sym("-"), [sym("shl"), 1n, sym("sb")], 1n]]]]], [sym("if"), [sym("or"), [sym("<"), sym("sb"), 1n], [sym(">"), sym("sb"), 5n], [sym("u>="), sym("ix"), sym("sec_len")]], [sym("set!"), sym("e"), 0n], [sym("set!"), sym("e"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("secp")], [sym("shl"), sym("ix"), 2n]]]]]]]];
}

/** Consumes the low `ln` bits of bw (advancing q by ln). */
// local
function xaR5aVp8lEat(ln: unknown): unknown {
  return [sym("let"), [[sym("k"), sym("i64"), ln]], [sym("set!"), sym("q"), [sym("+"), sym("q"), sym("k")]], [sym("set!"), sym("bw"), [sym("shr"), sym("bw"), sym("k")]]];
}

/** Reads RFC 9649 prefix symbol `code` (0..39) extra bits into v (unsigned < 4 guard; reloads bw at q first when rl). */
// local
function xaR5aVp8lPrefix(code: unknown, v: unknown, rl: unknown): unknown {
  return [sym("if"), [sym("u<"), code, 4n], [sym("set!"), v, [sym("+"), code, 1n]], [sym("let"), [[sym("eb"), sym("i64"), [sym("shr"), [sym("-"), code, 2n], 1n]]], (al_truthy(rl) ? xaR5aVp8lReload() : [sym("progn")]), [sym("set!"), v, [sym("+"), [sym("+"), [sym("shl"), [sym("+"), 2n, [sym("and"), code, 1n]], sym("eb")], [sym("and"), sym("bw"), [sym("-"), [sym("shl"), 1n, sym("eb")], 1n]]], 1n]], xaR5aVp8lEat(sym("eb"))]];
}

/** Stores literal ARGB px at pixel i, updates the color cache, and commits p=q, i+=1. */
// local
function xaR5aVp8lEmit(): unknown {
  return [
    sym("progn"),
    [
      sym("store"),
      sym("i32"),
      [sym("i64->ptr"), sym("dp")],
      [sym("shl"), sym("i"), 2n],
      [sym("trunc"), sym("i32"), sym("px")]
    ],
    [
      sym("if"),
      [sym(">"), sym("cb"), 0n],
      [
        sym("store"),
        sym("i32"),
        [sym("i64->ptr"), sym("ccp")],
        [
          sym("shl"),
          [sym("shr"), [sym("and"), [sym("*"), sym("px"), 506832829n], 4294967295n], sym("ccsh")],
          2n
        ],
        [sym("trunc"), sym("i32"), sym("px")]
      ]
    ],
    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]],
    [sym("set!"), sym("p"), sym("q")]
  ];
}

/** Copies ml pixels from distance dist (with color-cache inserts), or sets status -10 on invalid back-reference. */
// local
function xaR5aVp8lLz77(): unknown {
  return [
    sym("if"),
    [
      sym("or"),
      [sym("u>"), sym("dist"), sym("i")],
      [sym("u>"), sym("ml"), [sym("-"), sym("n"), sym("i")]]
    ],
    [sym("set!"), sym("st"), -10n],
    [
      sym("let"),
      [[sym("k"), sym("i64"), 0n]],
      [
        sym("while"),
        [sym("<"), sym("k"), sym("ml")],
        [
          sym("set!"),
          sym("px"),
          [
            sym("zext"),
            sym("i64"),
            [
              sym("load"),
              sym("i32"),
              [sym("i64->ptr"), sym("dp")],
              [sym("shl"), [sym("-"), [sym("+"), sym("i"), sym("k")], sym("dist")], 2n]
            ]
          ]
        ],
        [
          sym("store"),
          sym("i32"),
          [sym("i64->ptr"), sym("dp")],
          [sym("shl"), [sym("+"), sym("i"), sym("k")], 2n],
          [sym("trunc"), sym("i32"), sym("px")]
        ],
        [
          sym("if"),
          [sym(">"), sym("cb"), 0n],
          [
            sym("store"),
            sym("i32"),
            [sym("i64->ptr"), sym("ccp")],
            [
              sym("shl"),
              [sym("shr"), [sym("and"), [sym("*"), sym("px"), 506832829n], 4294967295n], sym("ccsh")],
              2n
            ],
            [sym("trunc"), sym("i32"), sym("px")]
          ]
        ],
        [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
      ],
      [sym("set!"), sym("i"), [sym("+"), sym("i"), sym("ml")]],
      [sym("set!"), sym("p"), sym("q")]
    ]
  ];
}

/** Handles G symbol sym >= 256 (bw past G code): color-cache hit (sym >= 280) or LZ77 back-reference. */
// local
function xaR5aVp8lCopy(): unknown {
  return [sym("if"), [sym("u>="), sym("sym"), 280n], [sym("if"), [sym("u>="), [sym("-"), sym("sym"), 280n], sym("cc_sz")], [sym("set!"), sym("st"), 2n], [sym("progn"), [sym("set!"), sym("px"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("ccp")], [sym("shl"), [sym("-"), sym("sym"), 280n], 2n]]]], xaR5aVp8lEmit()]], [sym("let"), [[sym("lc"), sym("i64"), [sym("-"), sym("sym"), 256n]], [sym("ml"), sym("i64"), 0n], [sym("dc"), sym("i64"), 0n], [sym("dv"), sym("i64"), 0n], [sym("dist"), sym("i64"), 0n]], xaR5aVp8lPrefix(sym("lc"), sym("ml"), null), xaR5aVp8lLook(16384n, null), [sym("if"), [sym("=="), sym("e"), 0n], [sym("set!"), sym("st"), 2n], [sym("progn"), [sym("set!"), sym("dc"), [sym("and"), [sym("shr"), sym("e"), 4n], 63n]], xaR5aVp8lEat([sym("and"), sym("e"), 15n]), [sym("if"), [sym("u>="), sym("dc"), 40n], [sym("set!"), sym("st"), 2n], [sym("progn"), xaR5aVp8lPrefix(sym("dc"), sym("dv"), true), [sym("if"), [sym(">"), sym("dv"), 120n], [sym("set!"), sym("dist"), [sym("-"), sym("dv"), 120n]], [sym("let"), [[sym("b"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("pp")], [sym("-"), sym("dv"), 1n]]]]], [sym("set!"), sym("dist"), [sym("+"), [sym("*"), [sym("shr"), sym("b"), 4n], sym("w")], [sym("-"), 8n, [sym("and"), sym("b"), 15n]]]], [sym("if"), [sym("<"), sym("dist"), 1n], [sym("set!"), sym("dist"), 1n]]]], xaR5aVp8lLz77()]]]]]];
}

/** Decodes R (+4096), B (+8192) and A (+12288, after one reload) following literal green g and emits the pixel. */
// local
function xaR5aVp8lRba(): unknown {
  return [sym("progn"), xaR5aVp8lLook(4096n, null), [sym("if"), [sym("=="), sym("e"), 0n], [sym("set!"), sym("st"), 2n], [sym("let"), [[sym("r"), sym("i64"), [sym("and"), [sym("shr"), sym("e"), 16n], 255n]]], xaR5aVp8lEat([sym("and"), sym("e"), 15n]), xaR5aVp8lLook(8192n, true), [sym("if"), [sym("=="), sym("e"), 0n], [sym("set!"), sym("st"), 2n], [sym("let"), [[sym("b"), sym("i64"), [sym("and"), sym("e"), 255n]]], [sym("set!"), sym("q"), [sym("+"), sym("q"), [sym("and"), [sym("shr"), sym("e"), 8n], 15n]]], xaR5aVp8lReload(), xaR5aVp8lLook(12288n, null), [sym("if"), [sym("=="), sym("e"), 0n], [sym("set!"), sym("st"), 2n], [sym("progn"), [sym("set!"), sym("q"), [sym("+"), sym("q"), [sym("and"), sym("e"), 15n]]], [sym("set!"), sym("px"), [sym("or"), [sym("and"), sym("e"), 4278190080n], [sym("or"), [sym("shl"), sym("r"), 16n], [sym("or"), [sym("shl"), sym("g"), 8n], sym("b")]]]], xaR5aVp8lEmit()]]]]]]];
}

/** Mode 1 (G-only + const RBA) and mode 2 (four 10-bit channel tables) pixel body. */
// local
function xaR5aVp8lM12(): unknown {
  return [sym("progn"), xaR5aVp8lLook(0n, null), [sym("if"), [sym("=="), sym("e"), 0n], [sym("set!"), sym("st"), 2n], [sym("progn"), [sym("set!"), sym("sym"), [sym("and"), [sym("shr"), sym("e"), 4n], 4095n]], xaR5aVp8lEat([sym("and"), sym("e"), 15n]), [sym("if"), [sym("u>="), sym("sym"), 256n], xaR5aVp8lCopy(), [sym("let"), [[sym("g"), sym("i64"), sym("sym")]], [sym("if"), [sym("=="), sym("mode"), 1n], [sym("progn"), [sym("set!"), sym("px"), [sym("or"), sym("cpx"), [sym("shl"), sym("g"), 8n]]], xaR5aVp8lEmit()], xaR5aVp8lRba()]]]]]];
}

/** Mode 0 (fused G+R at +0, R at +4096, B + const alpha at +8192) pixel body (guards sym >= 256 & primary-only R fusion). */
// local
function xaR5aVp8lM0(): unknown {
  return [sym("progn"), [sym("set!"), sym("e"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("vt")], [sym("shl"), [sym("and"), sym("bw"), 1023n], 2n]]]], [sym("let"), [[sym("g"), sym("i64"), -1n], [sym("r"), sym("i64"), -1n], [sym("sec"), sym("i64"), 0n]], [sym("if"), [sym("and"), [sym("u<"), sym("e"), 16777216n], [sym("=="), [sym("and"), sym("e"), 15n], 15n]], [sym("let*"), [[sym("sb"), sym("i64"), [sym("and"), [sym("shr"), sym("e"), 4n], 7n]], [sym("ix"), sym("i64"), [sym("+"), [sym("and"), [sym("shr"), sym("e"), 8n], 65535n], [sym("and"), [sym("shr"), sym("bw"), 10n], [sym("-"), [sym("shl"), 1n, sym("sb")], 1n]]]]], [sym("set!"), sym("sec"), 1n], [sym("if"), [sym("or"), [sym("<"), sym("sb"), 1n], [sym(">"), sym("sb"), 5n], [sym("u>="), sym("ix"), sym("sec_len")]], [sym("set!"), sym("e"), 0n], [sym("set!"), sym("e"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("secp")], [sym("shl"), sym("ix"), 2n]]]]]]], [sym("if"), [sym("=="), sym("e"), 0n], [sym("set!"), sym("st"), 2n], [sym("if"), [sym("!="), [sym("and"), sym("e"), 2147483648n], 0n], [sym("progn"), [sym("set!"), sym("sym"), [sym("and"), [sym("shr"), sym("e"), 4n], 4095n]], [sym("if"), [sym("u<"), sym("sym"), 256n], [sym("set!"), sym("st"), 2n], [sym("progn"), xaR5aVp8lEat([sym("and"), sym("e"), 15n]), xaR5aVp8lCopy()]]], [sym("progn"), [sym("set!"), sym("g"), [sym("and"), [sym("shr"), sym("e"), 8n], 255n]], [sym("if"), [sym("and"), [sym("=="), sym("sec"), 0n], [sym("u>="), sym("e"), 16777216n]], [sym("set!"), sym("r"), [sym("and"), [sym("shr"), sym("e"), 16n], 255n]]], xaR5aVp8lEat([sym("and"), sym("e"), 15n]), [sym("if"), [sym("<"), sym("r"), 0n], [sym("progn"), xaR5aVp8lLook(4096n, null), [sym("if"), [sym("=="), sym("e"), 0n], [sym("set!"), sym("st"), 2n], [sym("progn"), [sym("set!"), sym("r"), [sym("and"), [sym("shr"), sym("e"), 16n], 255n]], xaR5aVp8lEat([sym("and"), sym("e"), 15n])]]]], [sym("if"), [sym(">="), sym("r"), 0n], [sym("progn"), xaR5aVp8lLook(8192n, true), [sym("if"), [sym("=="), sym("e"), 0n], [sym("set!"), sym("st"), 2n], [sym("progn"), [sym("set!"), sym("q"), [sym("+"), sym("q"), [sym("and"), [sym("shr"), sym("e"), 8n], 15n]]], [sym("set!"), sym("px"), [sym("or"), [sym("and"), sym("e"), 4278190335n], [sym("or"), [sym("shl"), sym("r"), 16n], [sym("shl"), sym("g"), 8n]]]], xaR5aVp8lEmit()]]]]]]]]];
}

/** Selects the prefix group and run end for pixel i, or sets st=1 at image end / st=2 on bad gid. */
// local
function xaR5aVp8lTile(): unknown {
  return [
    sym("if"),
    [sym("u>="), sym("i"), sym("n")],
    [sym("set!"), sym("st"), 1n],
    [
      sym("let*"),
      [
        [sym("y"), sym("i64"), [sym("udiv"), sym("i"), sym("w")]],
        [sym("x"), sym("i64"), [sym("-"), sym("i"), [sym("*"), sym("y"), sym("w")]]],
        [sym("gid"), sym("i64"), 0n]
      ],
      [
        sym("if"),
        [sym("=="), sym("sh"), 0n],
        [sym("set!"), sym("tend"), sym("n")],
        [
          sym("let"),
          [[sym("xe"), sym("i64"), [sym("shl"), [sym("+"), [sym("shr"), sym("x"), sym("sh")], 1n], sym("sh")]]],
          [
            sym("set!"),
            sym("gid"),
            [
              sym("zext"),
              sym("i64"),
              [
                sym("load"),
                sym("i32"),
                [sym("i64->ptr"), sym("pp")],
                [
                  sym("+"),
                  sym("moff"),
                  [
                    sym("shl"),
                    [
                      sym("+"),
                      [sym("*"), [sym("shr"), sym("y"), sym("sh")], sym("stride")],
                      [sym("shr"), sym("x"), sym("sh")]
                    ],
                    2n
                  ]
                ]
              ]
            ]
          ],
          [
            sym("set!"),
            sym("tend"),
            [
              sym("+"),
              [sym("-"), sym("i"), sym("x")],
              [sym("if"), [sym("u<"), sym("xe"), sym("w")], sym("xe"), sym("w")]
            ]
          ]
        ]
      ],
      [
        sym("if"),
        [sym("u>="), sym("gid"), sym("cnt")],
        [sym("set!"), sym("st"), 2n],
        [
          sym("progn"),
          [
            sym("set!"),
            sym("mode"),
            [
              sym("zext"),
              sym("i64"),
              [
                sym("load"),
                sym("i32"),
                [sym("i64->ptr"), sym("pp")],
                [sym("+"), 128n, [sym("shl"), sym("gid"), 3n]]
              ]
            ]
          ],
          [
            sym("set!"),
            sym("cpx"),
            [
              sym("zext"),
              sym("i64"),
              [
                sym("load"),
                sym("i32"),
                [sym("i64->ptr"), sym("pp")],
                [sym("+"), 132n, [sym("shl"), sym("gid"), 3n]]
              ]
            ]
          ],
          [
            sym("set!"),
            sym("vt"),
            [sym("+"), sym("pp"), [sym("+"), sym("vtabs_off"), [sym("*"), sym("gid"), 20480n]]]
          ]
        ]
      ]
    ]
  ];
}

/** Inlined AArch64 VP8L pixel-stream decoder body for `rt_w1r5_vp8l_dec_ext` (zero dead x86-64 template stub). */
export function xaR5aVp8lPortBody(): unknown {
  return [sym("let*"), [[sym("stp"), sym("i64"), [sym("+"), sym("dp"), sym("st_off")]], [sym("p"), sym("i64"), sym("p0")], [sym("i"), sym("i64"), sym("i0")], [sym("n"), sym("i64"), sym("n0")], [sym("cb"), sym("i64"), sym("cb0")], [sym("w"), sym("i64"), sym("w0")], [sym("sh"), sym("i64"), sym("sh0")], [sym("stride"), sym("i64"), sym("str0")], [sym("sec_len"), sym("i64"), [sym("shr"), [sym("-"), sym("plen"), [sym("+"), sym("vtabs_off"), [sym("*"), sym("cnt"), 20480n]]], 2n]], [sym("secp"), sym("i64"), [sym("+"), sym("pp"), [sym("+"), sym("vtabs_off"), [sym("*"), sym("cnt"), 20480n]]]], [sym("ccp"), sym("i64"), [sym("+"), sym("dp"), [sym("shl"), sym("n"), 2n]]], [sym("ccsh"), sym("i64"), [sym("-"), 32n, sym("cb")]], [sym("safe"), sym("i64"), [sym("shl"), [sym("-"), sym("send"), 16n], 3n]], [sym("st"), sym("i64"), 0n], [sym("tend"), sym("i64"), 0n], [sym("mode"), sym("i64"), 0n], [sym("cpx"), sym("i64"), 0n], [sym("vt"), sym("i64"), 0n], [sym("q"), sym("i64"), 0n], [sym("bw"), sym("i64"), 0n], [sym("e"), sym("i64"), 0n], [sym("sym"), sym("i64"), 0n], [sym("px"), sym("i64"), 0n]], [sym("while"), [sym("=="), sym("st"), 0n], [sym("if"), [sym("u>="), sym("i"), sym("tend")], xaR5aVp8lTile(), [sym("if"), [sym("u>"), sym("p"), sym("safe")], [sym("set!"), sym("st"), 1n], [sym("progn"), [sym("set!"), sym("q"), sym("p")], xaR5aVp8lReload(), [sym("if"), [sym("=="), sym("mode"), 0n], xaR5aVp8lM0(), xaR5aVp8lM12()]]]]], [sym("let"), [[sym("y"), sym("i64"), [sym("udiv"), sym("i"), sym("w")]]], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("stp")], 0n, sym("p")], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("stp")], 8n, sym("i")], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("stp")], 16n, [sym("-"), sym("i"), [sym("*"), sym("y"), sym("w")]]], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("stp")], 24n, sym("y")], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("stp")], 72n, sym("st")]]];
}

