// [Alien pure view (ts) | 52 fns, 0 structs | 0 effectful]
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
  const __th_5 = xaSbaS(
    "v-mov 19 24;r3 1319146496 19 16 20;r3 1319146496 19 17 21;r3 1319146496 19 18 22;r2 1328546816 19 19",
    __th_4
  );
  const __th_6 = cons(xaR4aR2(nop, 28n, 19n), __th_5);
  const __th_7 = xaSbaS(
    "v-mov 19 25;r3 1319146496 19 16 26;r3 1319146496 19 17 27;r3 1319146496 19 18 24;r2 1328546816 19 19",
    __th_6
  );
  const __th_8 = cons(xaR4aR2(nop, 29n, 19n), __th_7);
  const __th_9 = xaSbaS(
    "v-mov 19 25;r3 1319146496 19 16 24;r3 1319146496 19 17 23;r3 1319146496 19 18 31;r2 1328546816 19 19",
    __th_8
  );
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
  const __th_4 = xaSbaS("r2 773924864 3 30", __th_3);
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
    "ci 0 9;bc eq .Lr5a_c9;ci 0 11;bc eq .Lr5a_c11;ci 0 10;bc ne .Lr5a_col_z;ci 5 13;bc eq .Lr5a_nv12;ci 5 3;bc eq .Lr5a_c10r;ci 5 4;bc ne .Lr5a_color;l .Lr5a_c10r;ai 8 4 1;ub 8 8 1 63;ci 8 10;bc lo .Lr5a_col_z;ci 4 20;bc lo .Lr5a_col_z;si 6 8 2;ub 6 6 3 63;ub 6 6 60 59;si 7 4 4;ub 7 7 4 63;ub 7 7 60 59;cr 7 6;bc hs .Lr5a_c10m;mr 6 7;l .Lr5a_c10m;cbz 6 .Lr5a_col_z;ar 9 3 8;ar 10 9 8;ar 11 10 8;ai 2 2 2;mr 12 6;ci 5 3;bc eq .Lr5a_c10a3;ai 1 1 8;b .Lr5a_c10h;l .Lr5a_c10a3;ai 1 1 6;l .Lr5a_c10h",
    __th_1
  );
  const __th_3 = xaR5aDupS4Full(20n, 91881n, __th_2);
  const __th_4 = xaR5aDupS4Full(21n, -22554n, __th_3);
  const __th_5 = xaR5aDupS4Full(22n, -46802n, __th_4);
  const __th_6 = xaR5aDupS4Full(23n, 116130n, __th_5);
  const __th_7 = xaR5aDupS4Full(24n, 32768n, __th_6);
  const __th_8 = xaSbaS(
    "mz 14 128 0;r2 1308756992 26 14;mz 14 8 0;r2 1308756992 27 14;movn 13 0 0;mz 14 255 0;r2 1308691456 19 14;l .Lr5a_c10lp",
    __th_7
  );
  const __th_9 = xaR5aFancyCh(3n, 9n, 4n, 5n, true, __th_8);
  const __th_10 = xaR5aFancyCh(10n, 11n, 6n, 7n, true, __th_9);
  const __th_11 = xaSbaS("r2 1019282432 0 2;r2 1862837248 1 0;r2 789095424 0 0", __th_10);
  const __th_12 = xaR5aJpegYcc8(0n, 4n, 6n, __th_11);
  const __th_13 = xaSbaS("r2 773924864 16 28;r2 773924864 17 29;r2 773924864 18 30", __th_12);
  const __th_14 = xaR5aJpegYcc8(1n, 5n, 7n, __th_13);
  const __th_15 = xaSbaS(
    "r2 1847666688 16 28;r2 1847666688 17 29;r2 1847666688 18 30;ci 5 4;bc eq .Lr5a_c10s4;ru 1285505072;b .Lr5a_c10nx;l .Lr5a_c10s4;ru 1285488688;l .Lr5a_c10nx;ai 3 3 8;ai 9 9 8;ai 10 10 8;ai 11 11 8;si 12 12 16;cbnz 12 .Lr5a_c10lp;mr 0 6;b .Lr5a_col_r;l .Lr5a_c9;ci 5 3;bc eq .Lr5a_c9ok;ci 5 4;bc ne .Lr5a_col_z;l .Lr5a_c9ok;ub 6 4 4 63;ub 6 6 60 59;cbz 6 .Lr5a_col_z;ar 9 3 4;mr 12 6",
    __th_14
  );
  const __th_16 = xaR5aDupS4Full(20n, 91881n, __th_15);
  const __th_17 = xaR5aDupS4Full(21n, -22554n, __th_16);
  const __th_18 = xaR5aDupS4Full(22n, -46802n, __th_17);
  const __th_19 = xaR5aDupS4Full(23n, 116130n, __th_18);
  const __th_20 = xaR5aDupS4Full(24n, 32768n, __th_19);
  const __th_21 = xaSbaS(
    "mz 14 128 0;r2 1308756992 26 14;mz 14 255 0;r2 1308691456 19 14;l .Lr5a_c9lp;r2 1019282432 0 2;r2 1862837248 1 0;r2 789095424 0 0;r2 1019282432 4 3;r2 1862837248 5 4;r2 789095424 4 4;v-sub h8 4 4 26;v-sub h8 5 5 26;r2 1019282432 6 9;r2 1862837248 7 6;r2 789095424 6 6;v-sub h8 6 6 26;v-sub h8 7 7 26",
    __th_20
  );
  const __th_22 = xaR5aJpegYcc8(0n, 4n, 6n, __th_21);
  const __th_23 = xaSbaS("r2 773924864 16 28;r2 773924864 17 29;r2 773924864 18 30", __th_22);
  const __th_24 = xaR5aJpegYcc8(1n, 5n, 7n, __th_23);
  return xaSbaS(
    "r2 1847666688 16 28;r2 1847666688 17 29;r2 1847666688 18 30;ci 5 4;bc eq .Lr5a_c9s4;ru 1285505072;b .Lr5a_c9nx;l .Lr5a_c9s4;ru 1285488688;l .Lr5a_c9nx;si 12 12 16;cbnz 12 .Lr5a_c9lp;mr 0 6;b .Lr5a_col_r",
    __th_24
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
    "l .Lr5a_c11;ci 5 11;bc ne .Lr5a_col_z;ub 17 4 4 63;ub 17 17 60 59;cbz 17 .Lr5a_col_z;si 31 31 64;ub 7 15 0 3;ub 8 15 4 27;ar 9 1 8;mul 10 7 8;sr 10 1 10;mul 11 7 8;sr 10 10 11;al 10 10 8 4;ub 11 8 1 63;mul 11 7 11;ar 10 10 11;al 11 10 8 2",
    __th_1
  );
  const __th_3 = xaR5aHoistRgbYcc(__th_2);
  const __th_4 = xaSbaS("mr 12 17;l .Lr5a_c11lp;mr 6 2;ru 1279279296", __th_3);
  const __th_5 = xaR5aYccRow8(null, 16n, __th_4);
  const __th_6 = xaR5aYccRow8(true, 16n, __th_5);
  const __th_7 = xaSbaS("str-q 6 1 0;str-q 7 31 0;mr 6 3;ru 1279279296", __th_6);
  const __th_8 = xaR5aYccRow8(null, 48n, __th_7);
  const __th_9 = xaR5aYccRow8(true, 48n, __th_8);
  return xaSbaS(
    "str-q 6 9 0;str-q 7 31 32;mz 13 0 0;l .Lr5a_c11c;ai 14 31 0;al 14 14 13 1;lb 0 14 0;lb 15 14 1;ar 0 0 15;lb 15 14 32;ar 0 0 15;lb 15 14 33;ar 0 0 15;ub 15 13 0 0;ai 15 15 1;ar 0 0 15;ub 0 0 2 63;str-rb 0 10 13 0;lb 0 14 16;lb 15 14 17;ar 0 0 15;lb 15 14 48;ar 0 0 15;lb 15 14 49;ar 0 0 15;ub 15 13 0 0;ai 15 15 1;ar 0 0 15;ub 0 0 2 63;str-rb 0 11 13 0;ai 13 13 1;ci 13 8;bc lo .Lr5a_c11c;ai 1 1 16;ai 9 9 16;ai 2 2 48;ai 3 3 48;ai 10 10 8;ai 11 11 8;si 12 12 16;cbnz 12 .Lr5a_c11lp;ai 31 31 64;mr 0 17;b .Lr5a_col_r",
    __th_9
  );
}

/** Helper: emit AArch64 block address & table setup for flt=16 modes 0..3 (4:2:0), 4 (4:4:4), 5 (4:2:2), 6 (Gray), 7..9 (4:4:4 1/2..1/8). */
// local
function xaR5aJdecBlkAddr(acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaSbaS(
    "l .Lr5a_jdb_lp;lx 1 31 512;lx 7 31 616;lx 9 31 744;ci 9 4;bc hs .Lr5a_jdb_ext;ci 7 4;bc hs .Lr5a_jdb_c;mz 10 4 0;sr 10 10 9;lslv 0 26 10;ar 6 19 0;si 10 10 1;mz 2 1 0;lslv 2 2 10;sx 2 31 752;ub 2 7 0 0;lslv 2 2 10;ar 6 6 2;ci 7 2;bc lo .Lr5a_jdb_y0;lslv 2 1 10;ar 6 6 2;l .Lr5a_jdb_y0;sx 6 31 632;sx 1 31 640;mz 2 0 0;sx 2 31 624;add-i12 2 21 4;sx 2 31 648;sx 21 31 656;add-i12 2 21 4;ai 2 2 512;sx 2 31 664;b .Lr5a_jdb_go;l .Lr5a_jdb_ext;ci 9 5;bc eq .Lr5a_jdb_m5;mz 10 3 0;ci 9 7;bc lo .Lr5a_jdb_m4;mz 10 9 0;sr 10 10 9;l .Lr5a_jdb_m4;mz 2 1 0;lslv 2 2 10;sx 2 31 752;lslv 0 26 10;ar 6 19 0;cbz 7 .Lr5a_jdb_y0;lslv 2 1 10;ar 6 6 2;ci 7 1;bc eq .Lr5a_jdb_m41;ar 6 6 1;l .Lr5a_jdb_m41;ar 1 1 1;ai 7 7 3;b .Lr5a_jdb_c2;l .Lr5a_jdb_m5;mz 2 8 0;sx 2 31 752;ci 7 2;bc hs .Lr5a_jdb_m5c;al 6 19 26 4;al 6 6 7 3;b .Lr5a_jdb_y0;l .Lr5a_jdb_m5c;al 6 19 26 3;al 6 6 1 3;ci 7 2;bc eq .Lr5a_jdb_m51;al 6 6 1 2",
    __th_1
  );
  return xaSbaS(
    "l .Lr5a_jdb_m51;ub 1 1 1 63;ai 7 7 2;b .Lr5a_jdb_c2;l .Lr5a_jdb_c;cbnz 9 .Lr5a_jdb_cs;al 6 19 26 3;al 6 6 1 4;ci 7 4;bc eq .Lr5a_jdb_cb;al 6 6 1 2;l .Lr5a_jdb_cb;ub 1 1 1 63;mz 2 8 0;sx 2 31 752;b .Lr5a_jdb_c2;l .Lr5a_jdb_cs;mz 10 4 0;sr 10 10 9;lslv 0 26 10;ar 6 19 0;lslv 2 1 10;ar 6 6 2;ci 7 4;bc eq .Lr5a_jdb_cs1;ar 6 6 1;l .Lr5a_jdb_cs1;mz 2 1 0;lslv 2 2 10;sx 2 31 752;ar 1 1 1;l .Lr5a_jdb_c2;sx 6 31 632;sx 1 31 640;si 7 7 3;sx 7 31 624;add-i12 2 21 4;ai 2 2 256;sx 2 31 648;add-i12 2 21 2;sx 2 31 656;add-i12 2 21 4;ai 2 2 1536;sx 2 31 664;l .Lr5a_jdb_go",
    __th_2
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

/** Emit NEON 4-row clamp-and-store for 8x8 IDCT (rows from [sp+off] cols 0..3 & [sp+off+128] cols 4..7 -> [x0], stride x1). */
// local
function xaR5aIdctSt8Half(acc: unknown, off: unknown): unknown {
  const a0 = xaR5aTrn4x4((() => {
    const __th_1 = acc;
    const __th_2 = cons([sym("ldr-q"), 0n, 31n, off], __th_1);
    const __th_3 = cons([sym("ldr-q"), 1n, 31n, (off + 32n)], __th_2);
    const __th_4 = cons([sym("ldr-q"), 2n, 31n, (off + 64n)], __th_3);
    return cons([sym("ldr-q"), 3n, 31n, (off + 96n)], __th_4);
  })(), 0n, 1n, 2n, 3n, 4n, 5n, 6n, 7n);
  const a1 = xaR5aTrn4x4((() => {
    const __th_1 = a0;
    const __th_2 = cons([sym("ldr-q"), 16n, 31n, (off + 128n)], __th_1);
    const __th_3 = cons([sym("ldr-q"), 17n, 31n, (off + 160n)], __th_2);
    const __th_4 = cons([sym("ldr-q"), 18n, 31n, (off + 192n)], __th_3);
    return cons([sym("ldr-q"), 19n, 31n, (off + 224n)], __th_4);
  })(), 16n, 17n, 18n, 19n, 4n, 5n, 6n, 7n);
  const row = ((a, lo, hi) => {
    const __th_1 = a;
    const __th_2 = cons([sym("v-add"), sym("s4"), lo, lo, 27n], __th_1);
    const __th_3 = cons([sym("v-add"), sym("s4"), hi, hi, 27n], __th_2);
    const __th_4 = cons(xaR4aR2(241256448n, 20n, lo), __th_3);
    const __th_5 = cons(xaR4aR2(1314998272n, 20n, hi), __th_4);
    return xaSbaS("r2 773924864 20 20;str-d 20 0 0;ar 0 0 1", __th_5);
  });
  return row(row(row(row(a1, 0n, 16n), 1n, 17n), 2n, 18n), 3n, 19n);
}

/** Emit NEON 4x4 IDCT clamp-and-store ([sp+0,32,64,96] -> [x0], stride x1, 4x str-s). */
// local
function xaR5aIdctSt4(acc: unknown): unknown {
  const b0 = xaR5aTrn4x4((() => {
    const __th_1 = acc;
    return xaSbaS("ldr-q 0 31 0;ldr-q 1 31 32;ldr-q 2 31 64;ldr-q 3 31 96", __th_1);
  })(), 0n, 1n, 2n, 3n, 4n, 5n, 6n, 7n);
  const r4 = ((a, vr) => {
    const __th_1 = a;
    const __th_2 = cons([sym("v-add"), sym("s4"), vr, vr, 27n], __th_1);
    const __th_3 = cons(xaR4aR2(241256448n, 20n, vr), __th_2);
    return xaSbaS("r2 773924864 20 20;ru 3170893844;ar 0 0 1", __th_3);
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
        "ldr-d 0 6 0;ar 6 6 8;ldr-d 1 6 0;ar 6 6 8;ldr-d 2 6 0;ar 6 6 8;ldr-d 3 6 0;ar 6 6 8;r2 789095424 0 0;r2 789095424 1 1;r2 789095424 2 2;r2 789095424 3 3;v-sub h8 0 0 26;v-sub h8 1 1 26;v-sub h8 2 2 26;v-sub h8 3 3 26;r2 1326490624 16 0;r2 1326490624 17 1;r2 1326490624 18 2;r2 1326490624 19 3;r2 252748800 0 0;r2 252748800 1 1;r2 252748800 2 2;r2 252748800 3 3",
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
    return xaSbaS("mz 10 128 0;r2 1308756992 26 10", __th_1);
  })(), 256n, 384n), 272n, 400n);
}

/** Emit AArch64 NEON `flt 16` Baseline JPEG MCU-row decoder (modes 0..3=4:2:0, 4=4:4:4, 5=4:2:2, 6=Gray, 7..9=4:4:4 scaled). */
// local
function xaR5aJdecRowOnto(acc: unknown): unknown {
  const a0 = xaR5aJdecBlkAddr((() => {
    const __th_1 = acc;
    return xaSbaS(
      "l .Lr5a_jdec_row;si 31 31 768;sx 19 31 680;sx 20 31 688;sx 21 31 696;sx 22 31 704;sx 23 31 712;sx 24 31 720;sx 25 31 728;sx 26 31 736;mr 19 1;mr 20 2;mr 21 3;ub 0 15 0 3;sx 0 31 744;ub 0 15 4 27;sx 0 31 512;ub 0 15 28 51;sx 0 31 520;ar 8 19 4;sx 8 31 528;lx 22 8 0;ar 22 20 22;lx 24 8 8;lx 25 8 16;cbnz 25 .Lr5a_jdi_sh;mz 24 0 0;b .Lr5a_jdi_dn;l .Lr5a_jdi_sh;mz 1 64 0;sr 1 1 25;lslv 24 24 1;l .Lr5a_jdi_dn;lx 0 8 24;sx 0 31 592;lx 0 8 32;sx 0 31 600;lx 0 8 40;sx 0 31 608;lx 0 8 56;ar 0 20 0;sx 0 31 536;si 23 0 4;mz 26 0 0;l .Lr5a_jdm_lp;lx 1 31 520;cr 26 1;bc hs .Lr5a_jd_ok;sx 22 31 544;sx 24 31 552;sx 25 31 560;lx 0 31 592;sx 0 31 568;lx 0 31 600;sx 0 31 576;lx 0 31 608;sx 0 31 584;mz 0 0 0;sx 0 31 616",
      __th_1
    );
  })());
  const a1 = xaR5aJdecHuff(a0);
  const a2 = (() => {
    const __th_1 = a1;
    return xaSbaS(
      "cbnz 17 .Lr5a_jdi_fl;lx 0 31 672;ai 0 0 4;sb 0 0 3 63;ai 0 0 128;ci 0 0;bc ge .Lr5a_jdc_lo;mz 0 0 0;l .Lr5a_jdc_lo;ci 0 255;bc le .Lr5a_jdc_hi;mz 0 255 0;l .Lr5a_jdc_hi;r2 1308691456 0 0;lx 6 31 632;lx 1 31 640;lx 7 31 752;ci 7 1;bc ne .Lr5a_jdc_s2;str-b 0 6 0;b .Lr5a_jdb_nx;l .Lr5a_jdc_s2;ci 7 8;bc eq .Lr5a_jdc_st;orr-r-lsl 0 0 0 8;ci 7 2;bc ne .Lr5a_jdc_s4;str-h 0 6 0;ar 6 6 1;str-h 0 6 0;b .Lr5a_jdb_nx;l .Lr5a_jdc_s4;orr-r-lsl 0 0 0 16;sw 0 6 0;ar 6 6 1;sw 0 6 0;ar 6 6 1;sw 0 6 0;ar 6 6 1;sw 0 6 0;b .Lr5a_jdb_nx;l .Lr5a_jdc_st;str-d 0 6 0;ar 6 6 1;si 7 7 1;cbnz 7 .Lr5a_jdc_st;b .Lr5a_jdb_nx;l .Lr5a_jdi_fl;lx 0 31 672;ai 11 0 1024;ci 11 2047;bc hi .Lr5a_jd_rb;lx 7 31 752;ci 7 4;bc eq .Lr5a_jdi_4;ci 7 2;bc eq .Lr5a_jdi_2",
      __th_1
    );
  })();
  const a3 = xaR5aIdct2PassOnto(
    (() => {
      const __th_1 = xaR5aIdct4PassOnto(
        (() => {
          const __th_1 = xaR5aIdctPassOnto(a2, ".Lr5a_jip1", 256n, 0n, 1024n, 11n);
          const __th_2 = cons([sym("b"), ".Lr5a_jitr0"], __th_1);
          return cons([sym("lbl"), ".Lr5a_jdi_4"], __th_2);
        })(),
        ".Lr5a_j4p1",
        32n,
        2048n,
        12n
      );
      return xaSbaS("b .Lr5a_jitr0;l .Lr5a_jdi_2", __th_1);
    })(),
    ".Lr5a_j2p1",
    32n,
    4096n,
    13n
  );
  const a4 = xaR5aTrnQuad(xaR5aTrnQuad((() => {
    const __th_1 = xaR5aTrnQuad(xaR5aTrnQuad((() => {
      const __th_1 = a3;
      const __th_2 = cons([sym("lbl"), ".Lr5a_jitr0"], __th_1);
      return cons([sym("ldr-x"), 14n, 31n, 752n], __th_2);
    })(), 0n, 256n), 16n, 384n);
    const __th_2 = cons([sym("cmp-i"), 14n, 4n], __th_1);
    const __th_3 = cons([sym("bcond"), "eq", ".Lr5a_jdi_4b"], __th_2);
    const __th_4 = cons([sym("cmp-i"), 14n, 2n], __th_3);
    return cons([sym("bcond"), "eq", ".Lr5a_jdi_2b"], __th_4);
  })(), 128n, 272n), 144n, 400n);
  const a5 = xaR5aIdct2PassOnto(
    (() => {
      const __th_1 = xaR5aIdct4PassOnto(
        (() => {
          const __th_1 = xaR5aIdctPassOnto(a4, ".Lr5a_jip2", 256n, 0n, 131072n, 18n);
          const __th_2 = cons([sym("b"), ".Lr5a_jist0"], __th_1);
          return cons([sym("lbl"), ".Lr5a_jdi_4b"], __th_2);
        })(),
        ".Lr5a_j4p2",
        16n,
        262144n,
        19n
      );
      return xaSbaS("b .Lr5a_jist0;l .Lr5a_jdi_2b", __th_1);
    })(),
    ".Lr5a_j2p2",
    16n,
    524288n,
    20n
  );
  const __th_1 = (() => {
    const __th_1 = xaR5aIdctSt8Half(xaR5aIdctSt8Half((() => {
      const __th_1 = a5;
      const __th_2 = cons([sym("lbl"), ".Lr5a_jist0"], __th_1);
      const __th_3 = xaR5aDupS4(27n, 128n, __th_2);
      const __th_4 = cons([sym("ldr-x"), 0n, 31n, 632n], __th_3);
      const __th_5 = cons([sym("ldr-x"), 1n, 31n, 640n], __th_4);
      const __th_6 = cons([sym("ldr-x"), 14n, 31n, 752n], __th_5);
      const __th_7 = cons([sym("cmp-i"), 14n, 4n], __th_6);
      const __th_8 = cons([sym("bcond"), "eq", ".Lr5a_jist4"], __th_7);
      const __th_9 = cons([sym("cmp-i"), 14n, 2n], __th_8);
      return cons([sym("bcond"), "eq", ".Lr5a_jist2"], __th_9);
    })(), 0n), 16n);
    return xaSbaS("b .Lr5a_jdb_nx;l .Lr5a_jist4", __th_1);
  })();
  const __th_2 = xaR5aIdctSt4(__th_1);
  const __th_3 = cons([sym("b"), ".Lr5a_jdb_nx"], __th_2);
  const __th_4 = cons([sym("lbl"), ".Lr5a_jist2"], __th_3);
  const __th_5 = cons([sym("ldr-q"), 0n, 31n, 0n], __th_4);
  const __th_6 = cons([sym("ldr-q"), 1n, 31n, 32n], __th_5);
  const __th_7 = cons(xaR4aR3(1317021696n, 2n, 0n, 1n), __th_6);
  const __th_8 = cons(xaR4aR3(1317038080n, 3n, 0n, 1n), __th_7);
  const __th_9 = cons([sym("v-add"), sym("s4"), 2n, 2n, 27n], __th_8);
  const __th_10 = cons([sym("v-add"), sym("s4"), 3n, 3n, 27n], __th_9);
  const __th_11 = cons(xaR4aR2(241256448n, 20n, 2n), __th_10);
  const __th_12 = cons(xaR4aR2(1314998272n, 20n, 3n), __th_11);
  const __th_13 = cons(xaR4aR2(773924864n, 20n, 20n), __th_12);
  const __th_14 = cons([sym("str-d"), 20n, 31n, 0n], __th_13);
  const __th_15 = cons([sym("ldr-h"), 10n, 31n, 0n], __th_14);
  const __th_16 = cons([sym("str-h"), 10n, 0n, 0n], __th_15);
  const __th_17 = cons([sym("add-r"), 0n, 0n, 1n], __th_16);
  const __th_18 = cons([sym("ldr-h"), 10n, 31n, 4n], __th_17);
  const __th_19 = cons([sym("str-h"), 10n, 0n, 0n], __th_18);
  const __th_20 = cons([sym("lbl"), ".Lr5a_jdb_nx"], __th_19);
  const __th_21 = cons([sym("ldr-x"), 9n, 31n, 744n], __th_20);
  const __th_22 = cons([sym("movz"), 0n, 6n, 0n], __th_21);
  const __th_23 = cons([sym("cmp-i"), 9n, 4n], __th_22);
  const __th_24 = cons([sym("bcond"), "lo", ".Lr5a_jdb_n2"], __th_23);
  const __th_25 = cons([sym("movz"), 0n, 3n, 0n], __th_24);
  const __th_26 = cons([sym("cmp-i"), 9n, 5n], __th_25);
  const __th_27 = cons([sym("bcond"), "ne", ".Lr5a_jdb_n1"], __th_26);
  const __th_28 = cons([sym("movz"), 0n, 4n, 0n], __th_27);
  const __th_29 = cons([sym("b"), ".Lr5a_jdb_n2"], __th_28);
  const __th_30 = cons([sym("lbl"), ".Lr5a_jdb_n1"], __th_29);
  const __th_31 = cons([sym("cmp-i"), 9n, 6n], __th_30);
  const __th_32 = cons([sym("bcond"), "ne", ".Lr5a_jdb_n2"], __th_31);
  const __th_33 = cons([sym("movz"), 0n, 1n, 0n], __th_32);
  const __th_34 = cons([sym("lbl"), ".Lr5a_jdb_n2"], __th_33);
  const __th_35 = cons([sym("ldr-x"), 7n, 31n, 616n], __th_34);
  const __th_36 = cons([sym("add-i"), 7n, 7n, 1n], __th_35);
  const __th_37 = cons([sym("str-x"), 7n, 31n, 616n], __th_36);
  const __th_38 = cons([sym("cmp-r"), 7n, 0n], __th_37);
  const __th_39 = cons([sym("bcond"), "lo", ".Lr5a_jdb_lp"], __th_38);
  const __th_40 = cons([sym("add-i"), 26n, 26n, 1n], __th_39);
  const __th_41 = cons([sym("b"), ".Lr5a_jdm_lp"], __th_40);
  const __th_42 = cons([sym("lbl"), ".Lr5a_jd_rb"], __th_41);
  const __th_43 = cons([sym("ldr-x"), 22n, 31n, 544n], __th_42);
  const __th_44 = cons([sym("ldr-x"), 24n, 31n, 552n], __th_43);
  const __th_45 = cons([sym("ldr-x"), 25n, 31n, 560n], __th_44);
  const __th_46 = cons([sym("ldr-x"), 0n, 31n, 568n], __th_45);
  const __th_47 = cons([sym("str-x"), 0n, 31n, 592n], __th_46);
  const __th_48 = cons([sym("ldr-x"), 0n, 31n, 576n], __th_47);
  const __th_49 = cons([sym("str-x"), 0n, 31n, 600n], __th_48);
  const __th_50 = cons([sym("ldr-x"), 0n, 31n, 584n], __th_49);
  const __th_51 = cons([sym("str-x"), 0n, 31n, 608n], __th_50);
  const __th_52 = cons([sym("movz"), 7n, 1n, 0n], __th_51);
  const __th_53 = cons([sym("b"), ".Lr5a_jd_fn"], __th_52);
  const __th_54 = cons([sym("lbl"), ".Lr5a_jd_ok"], __th_53);
  const __th_55 = cons([sym("movz"), 7n, 0n, 0n], __th_54);
  const __th_56 = cons([sym("lbl"), ".Lr5a_jd_fn"], __th_55);
  const __th_57 = cons([sym("cbnz"), 25n, ".Lr5a_jdo_sh"], __th_56);
  const __th_58 = cons([sym("movz"), 24n, 0n, 0n], __th_57);
  const __th_59 = cons([sym("b"), ".Lr5a_jdo_dn"], __th_58);
  const __th_60 = cons([sym("lbl"), ".Lr5a_jdo_sh"], __th_59);
  const __th_61 = cons([sym("movz"), 1n, 64n, 0n], __th_60);
  const __th_62 = cons([sym("sub-r"), 1n, 1n, 25n], __th_61);
  const __th_63 = cons([sym("lsrv"), 24n, 24n, 1n], __th_62);
  const __th_64 = cons([sym("lbl"), ".Lr5a_jdo_dn"], __th_63);
  const __th_65 = cons([sym("ldr-x"), 8n, 31n, 528n], __th_64);
  const __th_66 = cons([sym("sub-r"), 22n, 22n, 20n], __th_65);
  const __th_67 = cons([sym("str-x"), 22n, 8n, 0n], __th_66);
  const __th_68 = cons([sym("str-x"), 24n, 8n, 8n], __th_67);
  const __th_69 = cons([sym("str-x"), 25n, 8n, 16n], __th_68);
  const __th_70 = cons([sym("ldr-x"), 0n, 31n, 592n], __th_69);
  const __th_71 = cons([sym("str-x"), 0n, 8n, 24n], __th_70);
  const __th_72 = cons([sym("ldr-x"), 0n, 31n, 600n], __th_71);
  const __th_73 = cons([sym("str-x"), 0n, 8n, 32n], __th_72);
  const __th_74 = cons([sym("ldr-x"), 0n, 31n, 608n], __th_73);
  const __th_75 = cons([sym("str-x"), 0n, 8n, 40n], __th_74);
  const __th_76 = cons([sym("str-x"), 26n, 8n, 48n], __th_75);
  const __th_77 = cons([sym("str-x"), 7n, 8n, 56n], __th_76);
  const __th_78 = cons([sym("ldr-x"), 19n, 31n, 680n], __th_77);
  const __th_79 = cons([sym("ldr-x"), 20n, 31n, 688n], __th_78);
  const __th_80 = cons([sym("ldr-x"), 21n, 31n, 696n], __th_79);
  const __th_81 = cons([sym("ldr-x"), 22n, 31n, 704n], __th_80);
  const __th_82 = cons([sym("ldr-x"), 23n, 31n, 712n], __th_81);
  const __th_83 = cons([sym("ldr-x"), 24n, 31n, 720n], __th_82);
  const __th_84 = cons([sym("ldr-x"), 25n, 31n, 728n], __th_83);
  const __th_85 = cons([sym("ldr-x"), 26n, 31n, 736n], __th_84);
  const __th_86 = cons([sym("add-i"), 31n, 31n, 768n], __th_85);
  const __th_87 = cons([sym("movz"), 0n, 1n, 0n], __th_86);
  return cons([sym("b"), ".Lr5a_jd_r"], __th_87);
}

/** Emit inline NEON 16x16 RGB24 -> 384B L1 stack [sp+640..1023] (Y[256]|Cb[64]|Cr[64]) for flt 15 mode=11. */
// local
function xaR5aJencRgb16(acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaR5aHoistRgbYcc(__th_1);
  const __th_3 = xaSbaS(
    "al 6 26 26 1;al 6 20 6 4;lx 8 31 1032;ai 9 31 640;ai 10 31 896;ai 11 31 960;mz 12 8 0;l .Lr5a_r16lp;ru 1279279296",
    __th_2
  );
  const __th_4 = xaR5aYccRow8(null, 16n, __th_3);
  const __th_5 = xaR5aYccRow8(true, 16n, __th_4);
  const __th_6 = xaSbaS("str-q 6 9 0;str-q 7 31 0;ar 6 6 8;ru 1279279296", __th_5);
  const __th_7 = xaR5aYccRow8(null, 48n, __th_6);
  const __th_8 = xaR5aYccRow8(true, 48n, __th_7);
  return xaSbaS(
    "str-q 6 9 16;str-q 7 31 32;ar 6 6 8;ai 9 9 32;mz 13 0 0;l .Lr5a_r16c;ai 14 31 0;al 14 14 13 1;lb 0 14 0;lb 1 14 1;ar 0 0 1;lb 1 14 32;ar 0 0 1;lb 1 14 33;ar 0 0 1;ub 1 13 0 0;ai 1 1 1;ar 0 0 1;ub 0 0 2 63;str-rb 0 10 13 0;lb 0 14 16;lb 1 14 17;ar 0 0 1;lb 1 14 48;ar 0 0 1;lb 1 14 49;ar 0 0 1;ub 1 13 0 0;ai 1 1 1;ar 0 0 1;ub 0 0 2 63;str-rb 0 11 13 0;ai 13 13 1;ci 13 8;bc lo .Lr5a_r16c;ai 10 10 8;ai 11 11 8;si 12 12 1;cbnz 12 .Lr5a_r16lp;b .Lr5a_je_nrgb",
    __th_8
  );
}

/** Emit inline NEON 8x8 RGB24 -> 192B L1 stack [sp+640..831] (Y[64]|Cb[64]|Cr[64]) for flt 15 mode=13 (exact 24B/row ld3!). */
// local
function xaR5aJencRgb8(acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaSbaS("l .Lr5a_je_rgb8", __th_1);
  const __th_3 = xaR5aHoistRgbYcc(__th_2);
  const __th_4 = xaSbaS(
    "al 6 26 26 1;al 6 20 6 3;lx 8 31 1032;ai 9 31 640;ai 10 31 704;ai 11 31 768;mz 12 8 0;l .Lr5a_r8lp;ru 205537472;r2 789095424 3 0;r2 789095424 4 1;r2 789095424 5 2",
    __th_3
  );
  const __th_5 = xaR5aYcc4Half(null, __th_4);
  const __th_6 = xaR5aYcc4Half(true, __th_5);
  return xaSbaS(
    "r2 773924864 6 28;str-d 6 9 0;r2 773924864 7 29;str-d 7 10 0;r2 773924864 3 30;str-d 3 11 0;ar 6 6 8;ai 9 9 8;ai 10 10 8;ai 11 11 8;si 12 12 1;cbnz 12 .Lr5a_r8lp;b .Lr5a_je_nrgb",
    __th_6
  );
}

/** Emit 4-wide NEON quantization + early-exit zigzag scatter for 64 FDCT s32 coeffs at [sp+0..255] -> [sp+512..639] + x27. */
// local
function xaR5aJencQuantNeon(acc: unknown): unknown {
  const __th_1 = acc;
  return xaSbaS(
    "lx 0 31 1064;mr 10 21;cbz 0 .Lr5a_jeq_y;ai 10 10 384;l .Lr5a_jeq_y;ai 8 21 1600;ai 9 31 512;ai 7 31 0;mz 15 1 0;mz 27 0 0;mz 6 0 0;l .Lr5a_jeq_lp;ldr-q 0 7 0;al 11 10 6 1;ldr-d 2 11 0;ldr-d 3 11 128;ldr-d 4 11 256;r2 789619712 2 2;r2 789619712 3 3;r2 789619712 4 4;v-sshr s4 5 0 31;e 1 0 5;s 1 1 5;a 1 1 2;u 1 1 1;m 1 1 3;u 1 1 16;m 1 1 4;u 1 1 16;e 1 1 5;s 1 1 5;r2 241248256 1 1;fmov-xd 0 1;cbz 0 .Lr5a_jeq_nx;mr 11 6;l .Lr5a_jeq_sc;ub 1 0 0 15;cbz 1 .Lr5a_jeq_sn;ldr-rb 12 8 11 0;str-rh 1 9 12 1;lslv 14 15 12;orr-r 27 27 14;l .Lr5a_jeq_sn;ub 0 0 16 63;ai 11 11 1;cbnz 0 .Lr5a_jeq_sc;l .Lr5a_jeq_nx;ai 7 7 16;ai 6 6 4;ci 6 64;bc lo .Lr5a_jeq_lp",
    __th_1
  );
}

/** Emit AArch64 Pass-1 Opt-Huffman u32 tokens + histogram increments (modes 4/5/15) with branchless sign-magnitude. */
// local
function xaR5aJencTok(acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaSbaS(
    "l .Lr5a_je_tok;ai 12 19 64;mz 0 0 0;ub 11 27 0 0;cbz 11 .Lr5a_jt_dcz;ldr-h 0 31 512;sb 0 0 0 15;l .Lr5a_jt_dcz;lx 7 31 1064;ai 11 31 1072;al 11 11 7 3;lx 2 11 0;sx 0 11 0;sr 0 0 2;ai 6 0 2047;ci 6 4094;bc hi .Lr5a_je_err;mz 1 0 0;mz 2 0 0;cbz 0 .Lr5a_jt_dem;sb 6 0 63 63;eor-r 2 0 6;sr 2 2 6;clz 3 2;mz 11 64 0;sr 1 11 3;ar 2 0 6;lslv 2 2 3;lsrv 2 2 3;l .Lr5a_jt_dem;mz 11 0 0;cbz 7 .Lr5a_jt_db0;mz 11 256 0;l .Lr5a_jt_db0;ar 11 11 1;ldr-rw 0 12 11 1;ai 0 0 1;str-rw 0 12 11 1;orr-r-lsl 2 2 1 12;orr-r-lsl 2 2 11 16;sw 2 22 0;ai 22 22 4;mz 10 512 0;cbz 7 .Lr5a_jt_ab0;mz 10 768 0;l .Lr5a_jt_ab0;ub 27 27 1 63;mz 13 0 0;cbz 27 .Lr5a_jt_aend;l .Lr5a_jt_alp;rbit 8 27;clz 8 8;si 11 27 1;and-r 27 27 11;sr 9 8 13;ai 13 8 1;ai 11 31 514;al 11 11 8 1;ldr-h 14 11 0;sb 14 14 0 15;ai 6 14 1023;ci 6 2046;bc hi .Lr5a_je_err;l .Lr5a_jt_zrl;ci 9 16;bc lo .Lr5a_jt_asym;si 9 9 16;ai 11 10 240;ldr-rw 0 12 11 1",
    __th_1
  );
  return xaSbaS(
    "ai 0 0 1;str-rw 0 12 11 1;orr-r-lsl 2 31 11 16;sw 2 22 0;ai 22 22 4;b .Lr5a_jt_zrl;l .Lr5a_jt_asym;sb 6 14 63 63;eor-r 2 14 6;sr 2 2 6;clz 3 2;mz 11 64 0;sr 1 11 3;ar 2 14 6;lslv 2 2 3;lsrv 2 2 3;orr-r-lsl 11 1 9 4;ar 11 11 10;ldr-rw 0 12 11 1;ai 0 0 1;str-rw 0 12 11 1;orr-r-lsl 2 2 1 12;orr-r-lsl 2 2 11 16;sw 2 22 0;ai 22 22 4;cbnz 27 .Lr5a_jt_alp;l .Lr5a_jt_aend;ci 13 63;bc ge .Lr5a_je_bdn;ldr-rw 0 12 10 1;ai 0 0 1;str-rw 0 12 10 1;orr-r-lsl 2 31 10 16;sw 2 22 0;ai 22 22 4",
    __th_2
  );
}

/** Emit AArch64 NEON `flt 15 mode=0/1/4/5/11/12/13/15` fused JPEG fast & opt encoder (Gray8, Y420, RGB24->Y420, Y444). */
// local
function xaR5aJencRowOnto(acc: unknown): unknown {
  const a0 = (() => {
    const __th_1 = acc;
    return xaSbaS(
      "l .Lr5a_jenc_row;si 31 31 1216;sx 19 31 1120;sx 20 31 1128;sx 21 31 1136;sx 22 31 1144;sx 23 31 1152;sx 24 31 1160;sx 25 31 1168;sx 26 31 1176;sx 27 31 1184;mr 19 1;mr 20 2;mr 21 3;sx 5 31 1024;ub 0 15 4 27;sx 0 31 1032;sx 4 31 1040;lw 22 19 0;ar 22 19 22;lw 23 19 4;ar 23 19 23;mz 0 0 0;ci 5 4;bc eq .Lr5a_je_io;ci 5 5;bc eq .Lr5a_je_io;ci 5 15;bc ne .Lr5a_je_nf;l .Lr5a_je_io;mz 0 1 0;si 23 23 1600;b .Lr5a_je_rs;l .Lr5a_je_nf;si 23 23 3072;l .Lr5a_je_rs;sx 0 31 1048;ldur-x 24 19 12;lw 25 19 20;lw 0 19 28;si 0 0 2048;sx 0 31 1072;lw 0 19 32;si 0 0 2048;sx 0 31 1080;lw 0 19 36;si 0 0 2048;sx 0 31 1088;mz 26 0 0;l .Lr5a_jem_lp;lx 0 31 1040;cr 26 0;bc hs .Lr5a_je_dn;cr 22 23;bc hi .Lr5a_je_dn;lx 0 31 1024;ci 0 13;bc eq .Lr5a_je_rgb8;ci 0 11;bc eq .Lr5a_je_r16g;ci 0 15;bc ne .Lr5a_je_nrgb;l .Lr5a_je_r16g",
      __th_1
    );
  })();
  const a1 = (() => {
    const __th_1 = xaR5aJencRgb8(xaR5aJencRgb16(a0));
    const __th_2 = xaSbaS(
      "l .Lr5a_je_nrgb;mz 0 0 0;sx 0 31 1056;l .Lr5a_jeb_lp;lx 5 31 1024;lx 7 31 1056;cbz 5 .Lr5a_jeb_g;ci 5 4;bc ne .Lr5a_jeb_y4;l .Lr5a_jeb_g;al 6 20 26 3;lx 8 31 1032;mz 0 0 0;sx 0 31 1064;b .Lr5a_jeb_ld;l .Lr5a_jeb_y4;ci 5 12;bc eq .Lr5a_jeb_s2;ci 5 13;bc eq .Lr5a_jeb_r8;ci 5 11;bc eq .Lr5a_jeb_r16;ci 5 15;bc eq .Lr5a_jeb_r16;lx 8 31 1032;ci 7 4;bc hs .Lr5a_jeb_s1c;al 6 20 26 4;ub 0 7 0 0;al 6 6 0 3;ci 7 2;bc lo .Lr5a_jeb_s1y;al 6 6 8 3;l .Lr5a_jeb_s1y;mz 0 0 0;sx 0 31 1064;b .Lr5a_jeb_ld;l .Lr5a_jeb_s1c;al 6 20 26 3;al 6 6 8 4;ci 7 4;bc eq .Lr5a_jeb_s1cb;al 6 6 8 2;l .Lr5a_jeb_s1cb;ub 8 8 1 63;si 0 7 3;sx 0 31 1064;b .Lr5a_jeb_ld;l .Lr5a_jeb_s2;lx 8 31 1032;al 6 20 26 3;cbz 7 .Lr5a_jeb_s2g;al 6 6 8 3;ci 7 1;bc eq .Lr5a_jeb_s2g;al 6 6 8 3;l .Lr5a_jeb_s2g;sx 7 31 1064;b .Lr5a_jeb_ld;l .Lr5a_jeb_r8;ai 6 31 640;al 6 6 7 6;mz 8 8 0;sx 7 31 1064;b .Lr5a_jeb_ld;l .Lr5a_jeb_r16;ci 7 4",
      __th_1
    );
    const __th_3 = xaSbaS(
      "bc hs .Lr5a_jeb_r16c;ai 6 31 640;ub 0 7 0 0;al 6 6 0 3;ci 7 2;bc lo .Lr5a_jeb_r16y;ai 6 6 128;l .Lr5a_jeb_r16y;mz 8 16 0;mz 0 0 0;sx 0 31 1064;b .Lr5a_jeb_ld;l .Lr5a_jeb_r16c;ai 6 31 896;ci 7 4;bc eq .Lr5a_jeb_r16cb;ai 6 6 64;l .Lr5a_jeb_r16cb;mz 8 8 0;si 0 7 3;sx 0 31 1064;l .Lr5a_jeb_ld",
      __th_2
    );
    return xaR5aJencLd8x8Neon(__th_3);
  })();
  const a2 = xaR5aFdctPassOnto(a1, ".Lr5a_jfp1", 256n, 0n, null);
  const a3 = xaR5aTrnQuad(xaR5aTrnQuad(xaR5aTrnQuad(xaR5aTrnQuad(a2, 0n, 256n), 16n, 384n), 128n, 272n), 144n, 400n);
  const a4 = xaR5aFdctPassOnto(a3, ".Lr5a_jfp2", 256n, 0n, true);
  const __th_1 = (() => {
    const __th_1 = xaR5aJencQuantNeon(a4);
    return xaSbaS("lx 0 31 1048;cbnz 0 .Lr5a_je_tok", __th_1);
  })();
  const __th_2 = xaR5aJencHuff(__th_1);
  const __th_3 = cons([sym("b"), ".Lr5a_je_bdn"], __th_2);
  const __th_4 = xaR5aJencTok(__th_3);
  return xaR5aJencRowEpilogue(__th_4);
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
  return xaSbaS(
    "r2 1862837248 5 4;r2 789095424 4 4;r2 1862837248 7 6;r2 789095424 6 6;r2 1019282432 0 2;r2 1862837248 1 0;r2 789095424 0 0",
    __th_8
  );
}

/**
 * Emit AArch64 NEON `flt 10 bpp=13` 16-pixel semi-planar NV12/NV21 -> RGBA32 (`ld2` + `st4.16b`, 64B/iter).
 * Entry: x1=dp, x2=yp, x3=uvp, x4=w, x15=subm (0=NV12 studio, 1=NV12 full, 2=NV21 studio, 3=NV21 full).
 */
// local
function xaR5aNv12Onto(acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaSbaS(
    "l .Lr5a_nv12;ub 6 4 4 63;ub 6 6 60 59;cbz 6 .Lr5a_col_z;ub 7 15 0 3;mr 12 6;ru 1325918195;tbnz 7 0 .Lr5a_nvf",
    __th_1
  );
  const __th_3 = xaR5aDupS4Full(20n, 19077n, __th_2);
  const __th_4 = xaR5aDupS4Full(21n, 26149n, __th_3);
  const __th_5 = xaR5aDupS4Full(22n, 6419n, __th_4);
  const __th_6 = xaR5aDupS4Full(23n, 13320n, __th_5);
  const __th_7 = xaR5aDupS4Full(24n, 33050n, __th_6);
  const __th_8 = xaR5aDupS4Full(25n, -14234n, __th_7);
  const __th_9 = xaR5aDupS4Full(26n, 8708n, __th_8);
  const __th_10 = xaSbaS("l .Lr5a_nvs_lp", __th_9);
  const __th_11 = xaR5aNv12Ld(".Lr5a_nvs", __th_10);
  const __th_12 = xaR5aDupS4Full(18n, -17685n, __th_11);
  const __th_13 = xaR5aVp8Yuv8(0n, 4n, 6n, __th_12);
  const __th_14 = xaSbaS("v-mov 0 28;v-mov 4 29;v-mov 6 30", __th_13);
  const __th_15 = xaR5aVp8Yuv8(1n, 5n, 7n, __th_14);
  const __th_16 = xaSbaS(
    "r2 773924864 16 0;r2 773924864 17 4;r2 773924864 18 6;r2 1847666688 16 28;r2 1847666688 17 29;r2 1847666688 18 30;ru 1285488688;si 12 12 16;cbnz 12 .Lr5a_nvs_lp;mr 0 6;b .Lr5a_col_r;l .Lr5a_nvf",
    __th_15
  );
  const __th_17 = xaR5aDupS4Full(20n, 91881n, __th_16);
  const __th_18 = xaR5aDupS4Full(21n, -22554n, __th_17);
  const __th_19 = xaR5aDupS4Full(22n, -46802n, __th_18);
  const __th_20 = xaR5aDupS4Full(23n, 116130n, __th_19);
  const __th_21 = xaR5aDupS4Full(24n, 32768n, __th_20);
  const __th_22 = xaSbaS("mz 14 128 0;r2 1308756992 26 14;l .Lr5a_nvf_lp", __th_21);
  const __th_23 = xaR5aNv12Ld(".Lr5a_nvf", __th_22);
  const __th_24 = xaSbaS("v-sub h8 4 4 26;v-sub h8 5 5 26;v-sub h8 6 6 26;v-sub h8 7 7 26", __th_23);
  const __th_25 = xaR5aJpegYcc8(0n, 4n, 6n, __th_24);
  const __th_26 = xaSbaS("r2 773924864 16 28;r2 773924864 17 29;r2 773924864 18 30", __th_25);
  const __th_27 = xaR5aJpegYcc8(1n, 5n, 7n, __th_26);
  return xaSbaS(
    "r2 1847666688 16 28;r2 1847666688 17 29;r2 1847666688 18 30;ru 1285488688;si 12 12 16;cbnz 12 .Lr5a_nvf_lp;mr 0 6;b .Lr5a_col_r",
    __th_27
  );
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
      return xaSbaS("l .Lr5a_col_z;mz 0 0 0;l .Lr5a_col_r;sx 31 28 224;ret", __th_6);
    })()
  );
}

/** Emit AArch64 NEON `flt 19 mode=2` (bpp=8 on rt_r5_jdec_hw) 8x8 Progressive Strip IDCT reusing Wave M1A NEON IDCT! */
// local
function xaR5aJprogIdctOnto(acc: unknown): unknown {
  const a0 = (() => {
    const __th_1 = acc;
    const __th_2 = xaSbaS(
      "l .Lr5a_jprog_idct;si 31 31 640;sx 19 31 512;sx 20 31 520;sx 21 31 528;sx 22 31 536;sx 23 31 544;sx 24 31 552;sx 25 31 560;sx 26 31 568;sx 27 31 576;mr 19 1;mr 20 2;mr 21 3;mr 22 15;mr 23 4;ub 24 15 61 60;mz 25 0 0;l .Lr5a_jpi_by;cr 25 23;bc hs .Lr5a_jpi_dn;mz 26 0 0;l .Lr5a_jpi_bx;cr 26 22;bc hs .Lr5a_jpi_byn;mul 6 25 22;ar 6 6 26;al 6 20 6 7;ub 0 25 61 60;mul 27 0 24;al 27 27 26 3;ar 27 27 19;lx 0 6 0;ub 0 0 16 63;mz 7 8 0;l .Lr5a_jpi_dck;ar 1 6 7;lx 1 1 0;orr-r 0 0 1;ai 7 7 8;ci 7 128;bc lo .Lr5a_jpi_dck;cbnz 0 .Lr5a_jpi_fl;ldr-h 0 6 0;sb 0 0 0 15;ldr-h 1 21 0;sb 1 1 0 15;mul 0 0 1;ai 0 0 4;sb 0 0 3 63;ai 0 0 128;ci 0 0;bc ge .Lr5a_jpi_dc1;mz 0 0 0;l .Lr5a_jpi_dc1;ci 0 255;bc le .Lr5a_jpi_dc2;mz 0 255 0;l .Lr5a_jpi_dc2;r2 1308691456 0 0;mr 1 27;mz 2 8 0;l .Lr5a_jpi_dcl;str-d 0 1 0;ar 1 1 24;si 2 2 1;cbnz 2 .Lr5a_jpi_dcl;b .Lr5a_jpi_bxn;l .Lr5a_jpi_fl;mz 7 0 0;ai 8 21 128",
      __th_1
    );
    return xaSbaS(
      "l .Lr5a_jpi_sc;al 9 6 7 1;ldr-h 0 9 0;sb 0 0 0 15;al 10 21 7 1;ldr-h 1 10 0;sb 1 1 0 15;mul 0 0 1;ar 11 8 7;lb 2 11 0;ai 12 31 0;al 12 12 2 2;sw 0 12 0;ai 7 7 1;ci 7 64;bc lo .Lr5a_jpi_sc",
      __th_2
    );
  })();
  const a1 = xaR5aIdctPassOnto(a0, ".Lr5a_jpip1", 0n, 0n, 1024n, 11n);
  const a2 = xaR5aTrnQuad(xaR5aTrnQuad(xaR5aTrnQuad(xaR5aTrnQuad(a1, 0n, 256n), 16n, 384n), 128n, 272n), 144n, 400n);
  const a3 = xaR5aIdctPassOnto(a2, ".Lr5a_jpip2", 256n, 0n, 131072n, 18n);
  const __th_1 = xaR5aIdctSt8Half(xaR5aIdctSt8Half((() => {
    const __th_1 = a3;
    const __th_2 = xaR5aDupS4(27n, 128n, __th_1);
    const __th_3 = cons([sym("mov-rr"), 0n, 27n], __th_2);
    return cons([sym("mov-rr"), 1n, 24n], __th_3);
  })(), 0n), 16n);
  return xaSbaS(
    "l .Lr5a_jpi_bxn;ai 26 26 1;b .Lr5a_jpi_bx;l .Lr5a_jpi_byn;ai 25 25 1;b .Lr5a_jpi_by;l .Lr5a_jpi_dn;lx 19 31 512;lx 20 31 520;lx 21 31 528;lx 22 31 536;lx 23 31 544;lx 24 31 552;lx 25 31 560;lx 26 31 568;lx 27 31 576;ai 31 31 640;mz 0 1 0;b .Lr5a_jd_r",
    __th_1
  );
}

/** Top-level AArch64 NEON fused JPEG decoder leaf (`rt_r5_jdec_hw`: flt 16 modes 0..9 & flt 19 bpp=8 8x8 prog IDCT). */
// local
function xaR5aJdecIr(lbl: unknown): unknown {
  return reverse(
    (() => {
      const __th_1 = [[sym("lbl"), lbl]];
      const __th_2 = xaSbaS(
        "ub 15 0 12 63;ub 5 0 4 7;ub 0 0 0 3;ci 5 8;bc eq .Lr5a_jprog_idct;ci 5 2;bc ne .Lr5a_jd_z",
        __th_1
      );
      const __th_3 = xaR5aJdecRowOnto(__th_2);
      const __th_4 = xaR5aJprogIdctOnto(__th_3);
      return xaSbaS("l .Lr5a_jd_z;mz 0 0 0;l .Lr5a_jd_r;sx 31 28 224;ret", __th_4);
    })()
  );
}

/** Emit AArch64 pure-GPR SWAR `flt 14` JPEG token bitstream emitter (x1=dp, x2=toks, x3=htab, x4=cnt). */
// local
function xaR5aJencEmitOnto(acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaSbaS(
    "l .Lr5a_jtok_emit;cbnz 5 .Lr5a_je_z;lw 5 1 0;ar 5 1 5;lw 8 1 4;si 8 8 16;ar 8 1 8;ldur-x 12 1 12;lw 13 1 20;mz 9 0 0;mz 14 257 0;movk 14 257 1;mz 15 32896 0;movk 15 32896 1;l .Lr5a_je14_lp;cr 9 4;bc hs .Lr5a_je14_dr;cr 5 8;bc hi .Lr5a_je14_dr;ldr-rw 7 2 9 1;ub 6 7 26 31;cbnz 6 .Lr5a_je14_dr;ub 11 7 16 25;ldr-rw 0 3 11 1;ub 6 0 16 31;ub 0 0 0 15;ub 11 7 12 15;ar 10 6 11;ci 10 32;bc hi .Lr5a_je14_dr;lslv 0 0 11;ub 7 7 0 11;orr-r 0 0 7;lslv 12 12 10;orr-r 12 12 0;ar 13 13 10;ci 13 32;bc lo .Lr5a_je14_nx;si 13 13 32;lsrv 0 12 13;ub 0 0 0 31;mvn-r 6 0;sr 6 6 14;and-r 6 6 0;and-r 6 6 15;cbnz 6 .Lr5a_je14_ff;rev32 0 0;sw 0 5 0;ai 5 5 4;b .Lr5a_je14_nx;l .Lr5a_je14_ff;rev32 0 0;mz 6 4 0;l .Lr5a_je14_fl;ub 7 0 0 7;str-b 7 5 0;ai 5 5 1;ci 7 255;bc ne .Lr5a_je14_fn;str-b 31 5 0;ai 5 5 1;l .Lr5a_je14_fn;ub 0 0 8 63;si 6 6 1;cbnz 6 .Lr5a_je14_fl;l .Lr5a_je14_nx;ai 9 9 1;b .Lr5a_je14_lp",
    __th_1
  );
  return xaSbaS(
    "l .Lr5a_je14_dr;ci 13 8;bc lo .Lr5a_je14_ms;si 13 13 8;lsrv 6 12 13;ub 6 6 0 7;str-b 6 5 0;ai 5 5 1;ci 6 255;bc ne .Lr5a_je14_dr;str-b 31 5 0;ai 5 5 1;b .Lr5a_je14_dr;l .Lr5a_je14_ms;mz 6 1 0;lslv 6 6 13;si 6 6 1;and-r 12 12 6;sr 5 5 1;sw 5 1 0;stur-x 12 1 12;sw 13 1 20;sw 9 1 56;mz 0 1 0;b .Lr5a_je_r",
    __th_2
  );
}

/** Top-level AArch64 NEON fused JPEG encoder leaf (`rt_r5_jenc_hw`: flt 14 SWAR emit & flt 15 modes 0/1/4/5/11/12/13/15). */
// local
function xaR5aJencIr(lbl: unknown): unknown {
  return reverse(
    (() => {
      const __th_1 = [[sym("lbl"), lbl]];
      const __th_2 = xaSbaS(
        "ub 15 0 12 63;ub 5 0 4 7;ub 0 0 0 3;ci 0 14;bc eq .Lr5a_jtok_emit;ci 0 15;bc ne .Lr5a_je_z;ci 5 0;bc eq .Lr5a_jenc_row;ci 5 1;bc eq .Lr5a_jenc_row;ci 5 4;bc eq .Lr5a_jenc_row;ci 5 5;bc eq .Lr5a_jenc_row;ci 5 11;bc eq .Lr5a_jenc_row;ci 5 12;bc eq .Lr5a_jenc_row;ci 5 13;bc eq .Lr5a_jenc_row;ci 5 15;bc ne .Lr5a_je_z",
        __th_1
      );
      const __th_3 = xaR5aJencRowOnto(__th_2);
      const __th_4 = xaR5aJencEmitOnto(__th_3);
      return xaSbaS("l .Lr5a_je_z;mz 0 0 0;l .Lr5a_je_r;sx 31 28 224;ret", __th_4);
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
        "ubfm 6 6 32 63;movz 7 1 0;orr-r 6 6 7",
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
  const __th_3 = xaSbaS("add-i 2 2 32;ldr-q 0 31 0;ldr-q 1 31 16;v-add s4 2 0 1;v-add s4 3 2 1", __th_2);
  const __th_4 = xaSbaCol4(0n, 0n, __th_3);
  const __th_5 = xaSbaCol4(2n, 2n, __th_4);
  const __th_6 = xaSbaCol4(3n, 3n, __th_5);
  const __th_7 = xaSbaS("str-q 0 31 0;str-q 2 31 16;str-q 3 31 32", __th_6);
  const __th_8 = xaSbaCmsApply4(0n, addP, __th_7);
  const __th_9 = cons([sym("sub-i"), 17n, 17n, 4n], __th_8);
  const __th_10 = cons([sym("cbnz"), 17n, lblL], __th_9);
  return xaSbaS(
    (
      al_truthy(addP)
        ? "add-i 31 31 64;mov-rr 0 4;b .Lsba_ret"
        : "add-i 31 31 64;mov-rr 0 15;b .Lsba_ret"
    ),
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
  return xaSbaS("mov-rr 0 4;b .Lsba_ret", __th_8);
}

/** Emit AArch64 NEON `rt_simd_batch_hw(x0=opm, x1=p0, x2=p1, x3=p2, x4=p3, x5=p4) -> x0`. */
// local
function xaA64SimdBatchIr(lbl: unknown): unknown {
  return reverse(
    (() => {
      const __th_1 = [[sym("lbl"), lbl]];
      const __th_2 = xaSbaS(
        "ubfm 0 0 0 7;cmp-i 0 0;bcond \"eq\" .Lsba_0;cmp-i 0 1;bcond \"eq\" .Lsba_1;cmp-i 0 2;bcond \"eq\" .Lsba_2;cmp-i 0 3;bcond \"eq\" .Lsba_3;cmp-i 0 4;bcond \"eq\" .Lsba_4;cmp-i 0 5;bcond \"eq\" .Lsba_5;cmp-i 0 6;bcond \"eq\" .Lsba_6;cmp-i 0 7;bcond \"eq\" .Lsba_7;cmp-i 0 8;bcond \"eq\" .Lsba_8;movz 0 0 0;b .Lsba_ret;lbl .Lsba_0;mov-rr 6 2;mov-rr 7 4",
        __th_1
      );
      const __th_3 = xaSbaDups("16 1887938 17 0", __th_2);
      const __th_4 = xaSbaS(
        "lbl .Lsba_0c;ldr-q 0 6 0;a 0 0 16;r3 1856005120 17 17 0;add-i 6 6 16;sub-i 7 7 4;cbnz 7 .Lsba_0c;r2 1857071104 0 17;r2 505806848 8 0",
        __th_3
      );
      const __th_5 = xaSbaLi32(9n, 74217275n, __th_4);
      const __th_6 = xaSbaS("cmp-r 8 9;bcond \"hi\" .Lsba_err;mov-rr 6 2;mov-rr 7 1;mov-rr 8 4", __th_5);
      const __th_7 = xaSbaDups("16 1888244 17 30103606 18 146097 19 2939745 20 1461 21 2141 22 197913 23 31345 24 3 25 100 26 3200 27 12 28 1", __th_6);
      const __th_8 = xaSbaS("lbl .Lsba_0l;ldr-q 0 6 0;a 0 0 16", __th_7);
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
        "o 5 5 3;o 0 5 0;str-q 0 7 0;add-i 6 6 16;add-i 7 7 16;sub-i 8 8 4;cbnz 8 .Lsba_0l;mov-rr 0 4;b .Lsba_ret;lbl .Lsba_1;mov-rr 6 2;mov-rr 7 4",
        __th_20
      );
      const __th_22 = xaSbaDups("16 0 17 0 18 3199 19 83887 20 100 21 3 22 1 23 0 24 2 25 14", __th_21);
      const __th_23 = xaSbaS("lbl .Lsba_1c;ldr-q 0 6 0", __th_22);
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
        "n 3 3 1;s 5 5 3;a 0 0 5;r3 1856005120 17 17 0;add-i 6 6 16;sub-i 7 7 4;cbnz 7 .Lsba_1c;r2 1857071104 0 16;r2 505806848 8 0",
        __th_37
      );
      const __th_39 = xaSbaLi32(9n, 203199n, __th_38);
      const __th_40 = xaSbaS(
        "cmp-r 8 9;bcond \"hi\" .Lsba_err;r2 1857071104 0 17;r2 505806848 8 0;cmp-i 8 44;bcond \"hi\" .Lsba_err;mov-rr 6 2;mov-rr 7 1;mov-rr 8 4",
        __th_39
      );
      const __th_41 = xaSbaDups("16 3200 20 153 22 13108 23 365 25 1888245 26 12", __th_40);
      const __th_42 = xaSbaS("lbl .Lsba_1l;ldr-q 0 6 0", __th_41);
      const __th_43 = xaSbaSshr(1n, 0n, 9n, __th_42);
      const __th_44 = xaSbaShl(2n, 0n, 23n, __th_43);
      const __th_45 = xaSbaS("u 2 2 28", __th_44);
      const __th_46 = xaSbaShl(0n, 0n, 27n, __th_45);
      const __th_47 = xaSbaS(
        "u 0 0 27;s 3 2 21;u 3 3 31;s 1 1 3;a 1 1 16;u 4 1 2;m 5 4 19;u 5 5 21;s 4 4 5;u 5 5 2;a 4 4 5;s 2 2 21;m 5 3 26;a 2 2 5;m 2 2 20;a 2 2 24;m 2 2 22;u 2 2 16;m 1 1 23;a 1 1 4;a 2 2 0;a 0 1 2;s 0 0 25;str-q 0 7 0;add-i 6 6 16;add-i 7 7 16;sub-i 8 8 4;cbnz 8 .Lsba_1l;mov-rr 0 4;b .Lsba_ret",
        __th_46
      );
      const __th_48 = xaSbaOpLoop(".Lsba_2", ".Lsba_2l", true, "16 2147483648", "e 0 0 16;e 1 1 16;r3 1855982592 0 0 1;e 0 0 16", __th_47);
      const __th_49 = xaSbaOpLoop(".Lsba_3", ".Lsba_3l", true, "", "v-smin s4 0 0 1", __th_48);
      const __th_50 = xaSbaOpLoop(".Lsba_4", ".Lsba_4l", null, "", "r2 1329005568 0 0", __th_49);
      const __th_51 = xaSbaOpLoop(".Lsba_5", ".Lsba_5l", null, "", "r2 1329026048 0 0;u 0 0 28", __th_50);
      const __th_52 = xaSbaOpLoop(".Lsba_6", ".Lsba_6l", null, "", "r2 1329288192 0 0;u 0 0 27", __th_51);
      const __th_53 = xaSbaS(
        "lbl .Lsba_7;b .Lsba_cms;lbl .Lsba_8;lbl .Lsba_cms;sub-i 31 31 64;ubfm 10 3 62 61;add-r 10 1 10;ubfm 11 3 61 60;add-r 11 1 11;movz 12 36045 0;movk 12 60757 1;movk 12 45015 2;movk 12 65361 3;movz 13 60499 0;movk 13 6789 1;movk 13 47614 2;movk 13 50382 3;mov-rr 17 4",
        __th_52
      );
      const __th_54 = xaSbaDups("20 2246822507 21 3266489909", __th_53);
      const __th_55 = xaSbaS("v-dup-gpr s4 22 3;cmp-i 0 8;bcond \"eq\" .Lsba_8p;ldr-x 14 5 0;ldr-x 15 5 8", __th_54);
      const __th_56 = xaSbaLi32(16n, 2147483647n, __th_55);
      const __th_57 = xaSbaCmsLoop(".Lsba_7l", true, __th_56);
      const __th_58 = xaSbaS("lbl .Lsba_8p;mov-rr 14 5;movz 15 0 0", __th_57);
      const __th_59 = xaSbaLi32(16n, 2147483648n, __th_58);
      const __th_60 = xaSbaCmsLoop(".Lsba_8l", null, __th_59);
      return xaSbaS("lbl .Lsba_err;movn 0 0 0;lbl .Lsba_ret;str-x 31 28 224;ret", __th_60);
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

