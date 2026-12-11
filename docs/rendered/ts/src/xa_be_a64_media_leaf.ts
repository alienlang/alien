// [Alien pure view (ts) | 12 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
function al_equal(a: any, b: any): any { // equal: structural (NaN != NaN even in shared containers); returns true or null
  if (a === null || typeof a !== "object") return a === b ? true : null;
  if (b === null || typeof b !== "object") return null;
  if (Array.isArray(a) !== Array.isArray(b)) return null;
  if (a instanceof Map && b instanceof Map) return (a.size === b.size && [...a].every(([k, v]) => b.has(k) && al_equal(k, k) === true && al_equal(v, b.get(k)) === true)) ? true : null;
  if (a.constructor !== b.constructor) return null;
  const ka = Object.keys(a), kb = Object.keys(b);
  return (ka.length === kb.length && ka.every((k) => Object.prototype.hasOwnProperty.call(b, k) && al_equal(a[k], b[k]) === true)) ? true : null;
}
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** Encode a 3-register ARMv8 instruction word `(base | rm<<16 | rn<<5 | rd)` as `(raw-u32 w)`. */
// local
function xaR4aR3(base: unknown, rd: unknown, rn: unknown, rm: unknown): unknown {
  return [sym("raw-u32"), (base | (al_wrap((rm << 16n)) | (al_wrap((rn << 5n)) | rd)))];
}

/** Encode a 2-register ARMv8 instruction word `(base | rn<<5 | rd)` as `(raw-u32 w)`. */
// local
function xaR4aR2(base: unknown, rd: unknown, rn: unknown): unknown {
  return [sym("raw-u32"), (base | (al_wrap((rn << 5n)) | rd))];
}

/** Emit one NEON 16B/iter byte-op loop onto reversed accumulator `acc` (x1=dst, x2=a, x3=b, x4=cnt16). */
// local
function xaR4aByteOpArm(acc: unknown, lhead: unknown, ins: unknown, ldone: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = cons([sym("lbl"), lhead], __th_1);
  const __th_3 = cons(xaR4aR2(1019282432n, 0n, 2n), __th_2);
  const __th_4 = cons(xaR4aR2(1019282432n, 1n, 3n), __th_3);
  const __th_5 = cons(ins, __th_4);
  const __th_6 = cons(xaR4aR2(1015088128n, 0n, 1n), __th_5);
  const __th_7 = cons([sym("sub-i"), 4n, 4n, 16n], __th_6);
  const __th_8 = cons([sym("cbnz"), 4n, lhead], __th_7);
  return cons([sym("b"), ldone], __th_8);
}

/** Emit `rt_r4_byte_op_hw(x0=op, x1=dst, x2=a, x3=b, x4=cnt16, x5=mode) -> x0=0`. */
// local
function xaR4aByteOpIr(lbl: unknown): unknown {
  const a0 = (() => {
    const __th_1 = [[sym("lbl"), lbl]];
    const __th_2 = cons([sym("cmp-i"), 0n, 0n], __th_1);
    const __th_3 = cons([sym("bcond"), "eq", ".Lr4b_0"], __th_2);
    const __th_4 = cons([sym("cmp-i"), 0n, 1n], __th_3);
    const __th_5 = cons([sym("bcond"), "eq", ".Lr4b_1"], __th_4);
    const __th_6 = cons([sym("cmp-i"), 0n, 2n], __th_5);
    const __th_7 = cons([sym("bcond"), "eq", ".Lr4b_2"], __th_6);
    const __th_8 = cons([sym("cmp-i"), 0n, 3n], __th_7);
    const __th_9 = cons([sym("bcond"), "eq", ".Lr4b_3"], __th_8);
    const __th_10 = cons([sym("cmp-i"), 0n, 4n], __th_9);
    const __th_11 = cons([sym("bcond"), "eq", ".Lr4b_4"], __th_10);
    return cons([sym("b"), ".Lr4b_5"], __th_11);
  })();
  const a1 = xaR4aByteOpArm(a0, ".Lr4b_0", [sym("v-add"), sym("b16"), 0n, 0n, 1n], ".Lr4b_done");
  const a2 = xaR4aByteOpArm(a1, ".Lr4b_1", [sym("v-sub"), sym("b16"), 0n, 0n, 1n], ".Lr4b_done");
  const a3 = xaR4aByteOpArm(a2, ".Lr4b_2", xaR4aR3(1847591936n, 0n, 0n, 1n), ".Lr4b_done");
  const a4 = xaR4aByteOpArm(a3, ".Lr4b_3", xaR4aR3(1847620608n, 0n, 0n, 1n), ".Lr4b_done");
  const a5 = xaR4aByteOpArm(a4, ".Lr4b_4", xaR4aR3(1847618560n, 0n, 0n, 1n), ".Lr4b_done");
  const a6 = xaR4aByteOpArm(a5, ".Lr4b_5", xaR4aR3(1847616512n, 0n, 0n, 1n), ".Lr4b_done");
  return reverse(
    (() => {
      const __th_1 = a6;
      const __th_2 = cons([sym("lbl"), ".Lr4b_done"], __th_1);
      const __th_3 = cons([sym("movz"), 0n, 0n, 0n], __th_2);
      const __th_4 = cons([sym("str-x"), 31n, 28n, 224n], __th_3);
      return cons([sym("ret")], __th_4);
    })()
  );
}

/**
 * Emit `rt_r4_swizzle4_hw(x0=dst, x1=src, x2=perm, x3=cnt_px4, x4=mode) -> x0=0`.
 * Builds 16B TBL index mask (`[sp..sp+15]`) and OR-0xff mask (`[sp+16..sp+31]`), then runs NEON 4 px/iter.
 */
// local
function xaR4aSwizzle4Ir(lbl: unknown): unknown {
  return reverse(
    (() => {
      const __th_1 = [[sym("lbl"), lbl]];
      const __th_2 = cons([sym("sub-i"), 31n, 31n, 32n], __th_1);
      const __th_3 = cons([sym("add-i"), 17n, 31n, 0n], __th_2);
      const __th_4 = cons([sym("movz"), 5n, 0n, 0n], __th_3);
      const __th_5 = cons([sym("lbl"), ".Lr4sw_m"], __th_4);
      const __th_6 = cons([sym("ubfm"), 6n, 5n, 0n, 1n], __th_5);
      const __th_7 = cons([sym("add-r"), 7n, 6n, 6n], __th_6);
      const __th_8 = cons([sym("add-r"), 7n, 7n, 6n], __th_7);
      const __th_9 = cons([sym("lsrv"), 8n, 2n, 7n], __th_8);
      const __th_10 = cons([sym("ubfm"), 8n, 8n, 0n, 2n], __th_9);
      const __th_11 = cons([sym("ubfm"), 9n, 5n, 2n, 63n], __th_10);
      const __th_12 = cons([sym("ubfm"), 9n, 9n, 62n, 61n], __th_11);
      const __th_13 = cons([sym("cmp-i"), 8n, 4n], __th_12);
      const __th_14 = cons([sym("bcond"), "ge", ".Lr4sw_c"], __th_13);
      const __th_15 = cons([sym("add-r"), 8n, 8n, 9n], __th_14);
      const __th_16 = cons([sym("add-r"), 10n, 17n, 5n], __th_15);
      const __th_17 = cons([sym("str-b"), 8n, 10n, 0n], __th_16);
      const __th_18 = cons([sym("str-b"), 31n, 10n, 16n], __th_17);
      const __th_19 = cons([sym("b"), ".Lr4sw_n"], __th_18);
      const __th_20 = cons([sym("lbl"), ".Lr4sw_c"], __th_19);
      const __th_21 = cons([sym("movz"), 11n, 255n, 0n], __th_20);
      const __th_22 = cons([sym("add-r"), 10n, 17n, 5n], __th_21);
      const __th_23 = cons([sym("str-b"), 11n, 10n, 0n], __th_22);
      const __th_24 = cons([sym("cmp-i"), 8n, 5n], __th_23);
      const __th_25 = cons([sym("bcond"), "eq", ".Lr4sw_ff"], __th_24);
      const __th_26 = cons([sym("str-b"), 31n, 10n, 16n], __th_25);
      const __th_27 = cons([sym("b"), ".Lr4sw_n"], __th_26);
      const __th_28 = cons([sym("lbl"), ".Lr4sw_ff"], __th_27);
      const __th_29 = cons([sym("str-b"), 11n, 10n, 16n], __th_28);
      const __th_30 = cons([sym("lbl"), ".Lr4sw_n"], __th_29);
      const __th_31 = cons([sym("add-i"), 5n, 5n, 1n], __th_30);
      const __th_32 = cons([sym("cmp-i"), 5n, 16n], __th_31);
      const __th_33 = cons([sym("bcond"), "lo", ".Lr4sw_m"], __th_32);
      const __th_34 = cons([sym("ldr-q"), 1n, 31n, 0n], __th_33);
      const __th_35 = cons([sym("ldr-q"), 2n, 31n, 16n], __th_34);
      const __th_36 = cons([sym("lbl"), ".Lr4sw_lp"], __th_35);
      const __th_37 = cons(xaR4aR2(1019282432n, 0n, 1n), __th_36);
      const __th_38 = cons(xaR4aR3(1308622848n, 0n, 0n, 1n), __th_37);
      const __th_39 = cons([sym("v-orr"), sym("b16"), 0n, 0n, 2n], __th_38);
      const __th_40 = cons(xaR4aR2(1015088128n, 0n, 0n), __th_39);
      const __th_41 = cons([sym("sub-i"), 3n, 3n, 4n], __th_40);
      const __th_42 = cons([sym("cbnz"), 3n, ".Lr4sw_lp"], __th_41);
      const __th_43 = cons([sym("add-i"), 31n, 31n, 32n], __th_42);
      const __th_44 = cons([sym("movz"), 0n, 0n, 0n], __th_43);
      const __th_45 = cons([sym("str-x"), 31n, 28n, 224n], __th_44);
      return cons([sym("ret")], __th_45);
    })()
  );
}

/**
 * Emit `rt_r4_deinterleave_hw(x0=dst, x1=dstr, x2=src, x3=ch, x4=cnt16, x5=mode) -> x0=0`.
 * Native ARMv8 NEON `ld2`/`ld3`/`ld4` 16 pixels/iter.
 */
// local
function xaR4aDeinterleaveIr(lbl: unknown): unknown {
  return reverse(
    (() => {
      const __th_1 = [[sym("lbl"), lbl]];
      const __th_2 = cons([sym("add-r"), 6n, 0n, 1n], __th_1);
      const __th_3 = cons([sym("add-r"), 7n, 6n, 1n], __th_2);
      const __th_4 = cons([sym("add-r"), 8n, 7n, 1n], __th_3);
      const __th_5 = cons([sym("cmp-i"), 3n, 2n], __th_4);
      const __th_6 = cons([sym("bcond"), "eq", ".Lr4d_2"], __th_5);
      const __th_7 = cons([sym("cmp-i"), 3n, 3n], __th_6);
      const __th_8 = cons([sym("bcond"), "eq", ".Lr4d_3"], __th_7);
      const __th_9 = cons([sym("lbl"), ".Lr4d_4"], __th_8);
      const __th_10 = cons(xaR4aR2(1289682944n, 0n, 2n), __th_9);
      const __th_11 = cons(xaR4aR2(1015088128n, 0n, 0n), __th_10);
      const __th_12 = cons(xaR4aR2(1015088128n, 1n, 6n), __th_11);
      const __th_13 = cons(xaR4aR2(1015088128n, 2n, 7n), __th_12);
      const __th_14 = cons(xaR4aR2(1015088128n, 3n, 8n), __th_13);
      const __th_15 = cons([sym("sub-i"), 4n, 4n, 16n], __th_14);
      const __th_16 = cons([sym("cbnz"), 4n, ".Lr4d_4"], __th_15);
      const __th_17 = cons([sym("b"), ".Lr4d_ok"], __th_16);
      const __th_18 = cons([sym("lbl"), ".Lr4d_2"], __th_17);
      const __th_19 = cons(xaR4aR2(1289715712n, 0n, 2n), __th_18);
      const __th_20 = cons(xaR4aR2(1015088128n, 0n, 0n), __th_19);
      const __th_21 = cons(xaR4aR2(1015088128n, 1n, 6n), __th_20);
      const __th_22 = cons([sym("sub-i"), 4n, 4n, 16n], __th_21);
      const __th_23 = cons([sym("cbnz"), 4n, ".Lr4d_2"], __th_22);
      const __th_24 = cons([sym("b"), ".Lr4d_ok"], __th_23);
      const __th_25 = cons([sym("lbl"), ".Lr4d_3"], __th_24);
      const __th_26 = cons(xaR4aR2(1289699328n, 0n, 2n), __th_25);
      const __th_27 = cons(xaR4aR2(1015088128n, 0n, 0n), __th_26);
      const __th_28 = cons(xaR4aR2(1015088128n, 1n, 6n), __th_27);
      const __th_29 = cons(xaR4aR2(1015088128n, 2n, 7n), __th_28);
      const __th_30 = cons([sym("sub-i"), 4n, 4n, 16n], __th_29);
      const __th_31 = cons([sym("cbnz"), 4n, ".Lr4d_3"], __th_30);
      const __th_32 = cons([sym("lbl"), ".Lr4d_ok"], __th_31);
      const __th_33 = cons([sym("movz"), 0n, 0n, 0n], __th_32);
      const __th_34 = cons([sym("str-x"), 31n, 28n, 224n], __th_33);
      return cons([sym("ret")], __th_34);
    })()
  );
}

/**
 * Emit `rt_r4_interleave_hw(x0=dst, x1=src, x2=sstr, x3=ch, x4=cnt16, x5=mode) -> x0=0`.
 * Native ARMv8 NEON `st2`/`st3`/`st4` 16 pixels/iter.
 */
// local
function xaR4aInterleaveIr(lbl: unknown): unknown {
  return reverse(
    (() => {
      const __th_1 = [[sym("lbl"), lbl]];
      const __th_2 = cons([sym("add-r"), 6n, 1n, 2n], __th_1);
      const __th_3 = cons([sym("add-r"), 7n, 6n, 2n], __th_2);
      const __th_4 = cons([sym("add-r"), 8n, 7n, 2n], __th_3);
      const __th_5 = cons([sym("cmp-i"), 3n, 2n], __th_4);
      const __th_6 = cons([sym("bcond"), "eq", ".Lr4i_2"], __th_5);
      const __th_7 = cons([sym("cmp-i"), 3n, 3n], __th_6);
      const __th_8 = cons([sym("bcond"), "eq", ".Lr4i_3"], __th_7);
      const __th_9 = cons([sym("lbl"), ".Lr4i_4"], __th_8);
      const __th_10 = cons(xaR4aR2(1019282432n, 0n, 1n), __th_9);
      const __th_11 = cons(xaR4aR2(1019282432n, 1n, 6n), __th_10);
      const __th_12 = cons(xaR4aR2(1019282432n, 2n, 7n), __th_11);
      const __th_13 = cons(xaR4aR2(1019282432n, 3n, 8n), __th_12);
      const __th_14 = cons(xaR4aR2(1285488640n, 0n, 0n), __th_13);
      const __th_15 = cons([sym("sub-i"), 4n, 4n, 16n], __th_14);
      const __th_16 = cons([sym("cbnz"), 4n, ".Lr4i_4"], __th_15);
      const __th_17 = cons([sym("b"), ".Lr4i_ok"], __th_16);
      const __th_18 = cons([sym("lbl"), ".Lr4i_2"], __th_17);
      const __th_19 = cons(xaR4aR2(1019282432n, 0n, 1n), __th_18);
      const __th_20 = cons(xaR4aR2(1019282432n, 1n, 6n), __th_19);
      const __th_21 = cons(xaR4aR2(1285521408n, 0n, 0n), __th_20);
      const __th_22 = cons([sym("sub-i"), 4n, 4n, 16n], __th_21);
      const __th_23 = cons([sym("cbnz"), 4n, ".Lr4i_2"], __th_22);
      const __th_24 = cons([sym("b"), ".Lr4i_ok"], __th_23);
      const __th_25 = cons([sym("lbl"), ".Lr4i_3"], __th_24);
      const __th_26 = cons(xaR4aR2(1019282432n, 0n, 1n), __th_25);
      const __th_27 = cons(xaR4aR2(1019282432n, 1n, 6n), __th_26);
      const __th_28 = cons(xaR4aR2(1019282432n, 2n, 7n), __th_27);
      const __th_29 = cons(xaR4aR2(1285505024n, 0n, 0n), __th_28);
      const __th_30 = cons([sym("sub-i"), 4n, 4n, 16n], __th_29);
      const __th_31 = cons([sym("cbnz"), 4n, ".Lr4i_3"], __th_30);
      const __th_32 = cons([sym("lbl"), ".Lr4i_ok"], __th_31);
      const __th_33 = cons([sym("movz"), 0n, 0n, 0n], __th_32);
      const __th_34 = cons([sym("str-x"), 31n, 28n, 224n], __th_33);
      return cons([sym("ret")], __th_34);
    })()
  );
}

/** Emit NEON lane-loader for `rt_r4_macc_u8_hw`: loads 16 u8s from `[x9]` with stride `x10` into `v16`. */
// local
function xaR4aMaccLoad(acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = cons([sym("cmp-i"), 10n, 1n], __th_1);
  const __th_3 = cons([sym("bcond"), "eq", ".Lr4m_s1"], __th_2);
  const __th_4 = cons([sym("add-i"), 11n, 10n, 4n], __th_3);
  const __th_5 = cons([sym("cbz"), 11n, ".Lr4m_sm4"], __th_4);
  const __th_6 = cons([sym("add-i"), 11n, 10n, 2n], __th_5);
  const __th_7 = cons([sym("cbz"), 11n, ".Lr4m_sm2"], __th_6);
  const __th_8 = cons([sym("cmp-i"), 10n, 0n], __th_7);
  const __th_9 = cons([sym("bcond"), "eq", ".Lr4m_s0"], __th_8);
  const __th_10 = cons([sym("cmp-i"), 10n, 2n], __th_9);
  const __th_11 = cons([sym("bcond"), "eq", ".Lr4m_s2"], __th_10);
  const __th_12 = cons([sym("cmp-i"), 10n, 3n], __th_11);
  const __th_13 = cons([sym("bcond"), "eq", ".Lr4m_s3"], __th_12);
  const __th_14 = cons(xaR4aR2(1289682944n, 16n, 9n), __th_13);
  const __th_15 = cons([sym("b"), ".Lr4m_ld"], __th_14);
  const __th_16 = cons([sym("lbl"), ".Lr4m_s1"], __th_15);
  const __th_17 = cons(xaR4aR2(1019282432n, 16n, 9n), __th_16);
  const __th_18 = cons([sym("b"), ".Lr4m_ld"], __th_17);
  const __th_19 = cons([sym("lbl"), ".Lr4m_sm4"], __th_18);
  const __th_20 = cons(xaR4aR2(1019282432n, 16n, 9n), __th_19);
  const __th_21 = cons(xaR4aR3(1308622848n, 16n, 16n, 7n), __th_20);
  const __th_22 = cons([sym("b"), ".Lr4m_ld"], __th_21);
  const __th_23 = cons([sym("lbl"), ".Lr4m_sm2"], __th_22);
  const __th_24 = cons(xaR4aR2(4232086528n, 16n, 9n), __th_23);
  const __th_25 = cons(xaR4aR3(1308637184n, 16n, 16n, 16n), __th_24);
  const __th_26 = cons([sym("b"), ".Lr4m_ld"], __th_25);
  const __th_27 = cons([sym("lbl"), ".Lr4m_s0"], __th_26);
  const __th_28 = cons([sym("ldr-b"), 11n, 9n, 0n], __th_27);
  const __th_29 = cons(xaR4aR2(1308691456n, 16n, 11n), __th_28);
  const __th_30 = cons([sym("b"), ".Lr4m_ld"], __th_29);
  const __th_31 = cons([sym("lbl"), ".Lr4m_s2"], __th_30);
  const __th_32 = cons(xaR4aR2(1289715712n, 16n, 9n), __th_31);
  const __th_33 = cons([sym("b"), ".Lr4m_ld"], __th_32);
  const __th_34 = cons([sym("lbl"), ".Lr4m_s3"], __th_33);
  const __th_35 = cons(xaR4aR2(1289699328n, 16n, 9n), __th_34);
  return cons([sym("lbl"), ".Lr4m_ld"], __th_35);
}

/**
 * Emit `rt_r4_macc_u8_hw(x0=dst, x1=ptrs, x2=spec, x3=cnt16, x4=mode) -> x0=0`.
 * Unified 32-bit NEON `mla.4s` handling all |c_k| <= 65535 and all st_k in {0,1,2,3,4,-2,-4} at 16 B/iter.
 */
// local
function xaR4aMaccU8Ir(lbl: unknown): unknown {
  const a0 = xaBeA64EmitImm64Onto(
    6n,
    1012760212052510728n,
    xaBeA64EmitImm64Onto(
      5n,
      434038829347897344n,
      cons([sym("sub-i"), 31n, 31n, 48n], [[sym("lbl"), lbl]])
    )
  );
  const a1 = (() => {
    const __th_1 = a0;
    const __th_2 = cons([sym("add-i"), 17n, 31n, 0n], __th_1);
    const __th_3 = cons([sym("str-x"), 5n, 31n, 32n], __th_2);
    const __th_4 = cons([sym("str-x"), 6n, 31n, 40n], __th_3);
    const __th_5 = cons([sym("ldr-q"), 7n, 31n, 32n], __th_4);
    const __th_6 = cons([sym("ldr-x"), 5n, 1n, 0n], __th_5);
    const __th_7 = cons([sym("str-x"), 5n, 31n, 0n], __th_6);
    const __th_8 = cons([sym("ldr-x"), 5n, 1n, 8n], __th_7);
    const __th_9 = cons([sym("str-x"), 5n, 31n, 8n], __th_8);
    const __th_10 = cons([sym("ldr-x"), 5n, 1n, 16n], __th_9);
    const __th_11 = cons([sym("str-x"), 5n, 31n, 16n], __th_10);
    const __th_12 = cons([sym("ldr-x"), 5n, 1n, 24n], __th_11);
    const __th_13 = cons([sym("str-x"), 5n, 31n, 24n], __th_12);
    const __th_14 = cons([sym("ldr-x"), 5n, 2n, 80n], __th_13);
    const __th_15 = cons(xaR4aR2(1308888064n, 5n, 5n), __th_14);
    const __th_16 = cons([sym("ldr-x"), 6n, 2n, 88n], __th_15);
    const __th_17 = cons([sym("sub-r"), 6n, 31n, 6n], __th_16);
    const __th_18 = cons(xaR4aR2(1308888064n, 6n, 6n), __th_17);
    const __th_19 = cons([sym("ldr-x"), 12n, 2n, 0n], __th_18);
    const __th_20 = cons([sym("lbl"), ".Lr4m_out"], __th_19);
    const __th_21 = cons([sym("v-mov"), 0n, 5n], __th_20);
    const __th_22 = cons([sym("v-mov"), 1n, 5n], __th_21);
    const __th_23 = cons([sym("v-mov"), 2n, 5n], __th_22);
    const __th_24 = cons([sym("v-mov"), 3n, 5n], __th_23);
    const __th_25 = cons([sym("movz"), 8n, 0n, 0n], __th_24);
    const __th_26 = cons([sym("lbl"), ".Lr4m_in"], __th_25);
    const __th_27 = cons([sym("ubfm"), 13n, 8n, 61n, 60n], __th_26);
    const __th_28 = cons([sym("add-r"), 14n, 17n, 13n], __th_27);
    const __th_29 = cons([sym("ldr-x"), 9n, 14n, 0n], __th_28);
    const __th_30 = cons([sym("add-r"), 15n, 2n, 13n], __th_29);
    return cons([sym("ldr-x"), 10n, 15n, 48n], __th_30);
  })();
  const a2 = xaR4aMaccLoad(a1);
  return reverse(
    (() => {
      const __th_1 = a2;
      const __th_2 = cons([sym("str-x"), 9n, 14n, 0n], __th_1);
      const __th_3 = cons([sym("ldr-x"), 11n, 15n, 16n], __th_2);
      const __th_4 = cons(xaR4aR2(1308888064n, 4n, 11n), __th_3);
      const __th_5 = cons(xaR4aR2(789095424n, 21n, 16n), __th_4);
      const __th_6 = cons(xaR4aR2(1862837248n, 22n, 16n), __th_5);
      const __th_7 = cons(xaR4aR2(789619712n, 17n, 21n), __th_6);
      const __th_8 = cons([sym("v-mla"), sym("s4"), 0n, 17n, 4n], __th_7);
      const __th_9 = cons(xaR4aR2(1863361536n, 18n, 21n), __th_8);
      const __th_10 = cons([sym("v-mla"), sym("s4"), 1n, 18n, 4n], __th_9);
      const __th_11 = cons(xaR4aR2(789619712n, 19n, 22n), __th_10);
      const __th_12 = cons([sym("v-mla"), sym("s4"), 2n, 19n, 4n], __th_11);
      const __th_13 = cons(xaR4aR2(1863361536n, 20n, 22n), __th_12);
      const __th_14 = cons([sym("v-mla"), sym("s4"), 3n, 20n, 4n], __th_13);
      const __th_15 = cons([sym("add-i"), 8n, 8n, 1n], __th_14);
      const __th_16 = cons([sym("cmp-r"), 8n, 12n], __th_15);
      const __th_17 = cons([sym("bcond"), "lo", ".Lr4m_in"], __th_16);
      const __th_18 = cons(xaR4aR3(1319126016n, 0n, 0n, 6n), __th_17);
      const __th_19 = cons(xaR4aR3(1319126016n, 1n, 1n, 6n), __th_18);
      const __th_20 = cons(xaR4aR3(1319126016n, 2n, 2n, 6n), __th_19);
      const __th_21 = cons(xaR4aR3(1319126016n, 3n, 3n, 6n), __th_20);
      const __th_22 = cons(xaR4aR2(241256448n, 0n, 0n), __th_21);
      const __th_23 = cons(xaR4aR2(1314998272n, 0n, 1n), __th_22);
      const __th_24 = cons(xaR4aR2(241256448n, 2n, 2n), __th_23);
      const __th_25 = cons(xaR4aR2(1314998272n, 2n, 3n), __th_24);
      const __th_26 = cons(xaR4aR2(773924864n, 0n, 0n), __th_25);
      const __th_27 = cons(xaR4aR2(1847666688n, 0n, 2n), __th_26);
      const __th_28 = cons(xaR4aR2(1015088128n, 0n, 0n), __th_27);
      const __th_29 = cons([sym("sub-i"), 3n, 3n, 16n], __th_28);
      const __th_30 = cons([sym("cbnz"), 3n, ".Lr4m_out"], __th_29);
      const __th_31 = cons([sym("add-i"), 31n, 31n, 48n], __th_30);
      const __th_32 = cons([sym("movz"), 0n, 0n, 0n], __th_31);
      const __th_33 = cons([sym("str-x"), 31n, 28n, 224n], __th_32);
      return cons([sym("ret")], __th_33);
    })()
  );
}

/**
 * Emit `rt_r4_resample_h_hw(x0=dst16, x1=src, x2=tidx, x3=tw, x4=toff, x5=params) -> x0=0`.
 * NEON ch==4 horizontal resampler with exact 64-bit `smlal`/`smlal2` accumulators + deterministic clamp_i32.
 */
// local
function xaR4aResampleHIr(lbl: unknown): unknown {
  return reverse(
    (() => {
      const __th_1 = [[sym("lbl"), lbl]];
      const __th_2 = cons([sym("sub-i"), 31n, 31n, 32n], __th_1);
      const __th_3 = cons([sym("add-i"), 17n, 31n, 0n], __th_2);
      const __th_4 = cons([sym("ldr-x"), 6n, 5n, 0n], __th_3);
      const __th_5 = cons([sym("ldr-x"), 7n, 5n, 16n], __th_4);
      const __th_6 = cons([sym("ldr-x"), 8n, 5n, 24n], __th_5);
      const __th_7 = cons([sym("ldr-x"), 9n, 5n, 32n], __th_6);
      const __th_8 = cons([sym("movz"), 10n, 0n, 0n], __th_7);
      const __th_9 = cons([sym("lbl"), ".Lr4rh_d"], __th_8);
      const __th_10 = cons([sym("cmp-r"), 10n, 6n], __th_9);
      const __th_11 = cons([sym("bcond"), "hs", ".Lr4rh_ok"], __th_10);
      const __th_12 = cons([sym("ubfm"), 11n, 10n, 61n, 60n], __th_11);
      const __th_13 = cons([sym("add-r"), 11n, 4n, 11n], __th_12);
      const __th_14 = cons([sym("ldr-x"), 12n, 11n, 0n], __th_13);
      const __th_15 = cons([sym("ldr-x"), 13n, 11n, 8n], __th_14);
      const __th_16 = cons([sym("v-movi0"), 0n], __th_15);
      const __th_17 = cons([sym("v-movi0"), 1n], __th_16);
      const __th_18 = cons([sym("lbl"), ".Lr4rh_t"], __th_17);
      const __th_19 = cons([sym("cmp-r"), 12n, 13n], __th_18);
      const __th_20 = cons([sym("bcond"), "hs", ".Lr4rh_fin"], __th_19);
      const __th_21 = cons([sym("ubfm"), 14n, 12n, 61n, 60n], __th_20);
      const __th_22 = cons([sym("add-r"), 15n, 2n, 14n], __th_21);
      const __th_23 = cons([sym("ldr-x"), 15n, 15n, 0n], __th_22);
      const __th_24 = cons([sym("ubfm"), 15n, 15n, 62n, 61n], __th_23);
      const __th_25 = cons([sym("add-r"), 15n, 1n, 15n], __th_24);
      const __th_26 = cons(xaR4aR2(3175088128n, 2n, 15n), __th_25);
      const __th_27 = cons(xaR4aR2(789095424n, 2n, 2n), __th_26);
      const __th_28 = cons(xaR4aR2(789619712n, 2n, 2n), __th_27);
      const __th_29 = cons([sym("add-r"), 15n, 3n, 14n], __th_28);
      const __th_30 = cons([sym("ldr-x"), 15n, 15n, 0n], __th_29);
      const __th_31 = cons(xaR4aR2(1308888064n, 3n, 15n), __th_30);
      const __th_32 = cons(xaR4aR3(245399552n, 0n, 2n, 3n), __th_31);
      const __th_33 = cons(xaR4aR3(1319141376n, 1n, 2n, 3n), __th_32);
      const __th_34 = cons([sym("add-i"), 12n, 12n, 1n], __th_33);
      const __th_35 = cons([sym("b"), ".Lr4rh_t"], __th_34);
      const __th_36 = cons([sym("lbl"), ".Lr4rh_fin"], __th_35);
      const __th_37 = cons([sym("str-q"), 0n, 31n, 0n], __th_36);
      const __th_38 = cons([sym("str-q"), 1n, 31n, 16n], __th_37);
      const __th_39 = cons([sym("movz"), 12n, 0n, 0n], __th_38);
      const __th_40 = cons([sym("lbl"), ".Lr4rh_c"], __th_39);
      const __th_41 = cons([sym("ubfm"), 14n, 12n, 61n, 60n], __th_40);
      const __th_42 = cons([sym("add-r"), 14n, 17n, 14n], __th_41);
      const __th_43 = cons([sym("ldr-x"), 15n, 14n, 0n], __th_42);
      const __th_44 = cons([sym("cbnz"), 7n, ".Lr4rh_div"], __th_43);
      const __th_45 = cons([sym("add-r"), 15n, 15n, 8n], __th_44);
      const __th_46 = cons([sym("asrv"), 15n, 15n, 9n], __th_45);
      const __th_47 = cons([sym("b"), ".Lr4rh_cl"], __th_46);
      const __th_48 = cons([sym("lbl"), ".Lr4rh_div"], __th_47);
      const __th_49 = cons([sym("ubfm"), 15n, 15n, 56n, 55n], __th_48);
      const __th_50 = cons([sym("add-r"), 15n, 15n, 8n], __th_49);
      const __th_51 = cons([sym("udiv"), 15n, 15n, 9n], __th_50);
      const __th_52 = cons([sym("lbl"), ".Lr4rh_cl"], __th_51);
      const __th_53 = cons([sym("movn"), 16n, 0n, 0n], __th_52);
      const __th_54 = cons([sym("ubfm"), 16n, 16n, 33n, 32n], __th_53);
      const __th_55 = cons([sym("cmp-r"), 15n, 16n], __th_54);
      const __th_56 = cons([sym("bcond"), "ge", ".Lr4rh_hi"], __th_55);
      const __th_57 = cons([sym("mov-rr"), 15n, 16n], __th_56);
      const __th_58 = cons([sym("lbl"), ".Lr4rh_hi"], __th_57);
      const __th_59 = cons([sym("movz"), 16n, 32767n, 1n], __th_58);
      const __th_60 = cons([sym("movk"), 16n, 65535n, 0n], __th_59);
      const __th_61 = cons([sym("cmp-r"), 15n, 16n], __th_60);
      const __th_62 = cons([sym("bcond"), "le", ".Lr4rh_st"], __th_61);
      const __th_63 = cons([sym("mov-rr"), 15n, 16n], __th_62);
      const __th_64 = cons([sym("lbl"), ".Lr4rh_st"], __th_63);
      const __th_65 = cons([sym("ubfm"), 14n, 10n, 62n, 61n], __th_64);
      const __th_66 = cons([sym("add-r"), 14n, 14n, 12n], __th_65);
      const __th_67 = cons([sym("ubfm"), 14n, 14n, 62n, 61n], __th_66);
      const __th_68 = cons([sym("add-r"), 14n, 0n, 14n], __th_67);
      const __th_69 = cons([sym("str-w"), 15n, 14n, 0n], __th_68);
      const __th_70 = cons([sym("add-i"), 12n, 12n, 1n], __th_69);
      const __th_71 = cons([sym("cmp-i"), 12n, 4n], __th_70);
      const __th_72 = cons([sym("bcond"), "lo", ".Lr4rh_c"], __th_71);
      const __th_73 = cons([sym("add-i"), 10n, 10n, 1n], __th_72);
      const __th_74 = cons([sym("b"), ".Lr4rh_d"], __th_73);
      const __th_75 = cons([sym("lbl"), ".Lr4rh_ok"], __th_74);
      const __th_76 = cons([sym("add-i"), 31n, 31n, 32n], __th_75);
      const __th_77 = cons([sym("movz"), 0n, 0n, 0n], __th_76);
      const __th_78 = cons([sym("str-x"), 31n, 28n, 224n], __th_77);
      return cons([sym("ret")], __th_78);
    })()
  );
}

/**
 * Emit `rt_r4_resample_v16_hw(x0=dst, x1=hbuf, x2=hstr, x3=tidx, x4=tw, x5=desc) -> x0=0`.
 * NEON vertical resampler with exact 64-bit `smlal`/`smlal2` accumulators for all i32 hbuf values.
 */
// local
function xaR4aResampleV16Ir(lbl: unknown): unknown {
  return reverse(
    (() => {
      const __th_1 = [[sym("lbl"), lbl]];
      const __th_2 = cons([sym("sub-i"), 31n, 31n, 32n], __th_1);
      const __th_3 = cons([sym("add-i"), 17n, 31n, 0n], __th_2);
      const __th_4 = cons([sym("ldr-x"), 6n, 5n, 8n], __th_3);
      const __th_5 = cons([sym("ldr-x"), 7n, 5n, 32n], __th_4);
      const __th_6 = cons([sym("ldr-x"), 8n, 5n, 40n], __th_5);
      const __th_7 = cons([sym("ldr-x"), 9n, 5n, 48n], __th_6);
      const __th_8 = cons([sym("ldr-x"), 10n, 5n, 56n], __th_7);
      const __th_9 = cons([sym("movz"), 11n, 0n, 0n], __th_8);
      const __th_10 = cons([sym("lbl"), ".Lr4rv_k"], __th_9);
      const __th_11 = cons([sym("cmp-r"), 11n, 6n], __th_10);
      const __th_12 = cons([sym("bcond"), "hs", ".Lr4rv_ok"], __th_11);
      const __th_13 = cons([sym("ldr-x"), 12n, 5n, 16n], __th_12);
      const __th_14 = cons([sym("ldr-x"), 13n, 5n, 24n], __th_13);
      const __th_15 = cons([sym("v-movi0"), 0n], __th_14);
      const __th_16 = cons([sym("v-movi0"), 1n], __th_15);
      const __th_17 = cons([sym("lbl"), ".Lr4rv_t"], __th_16);
      const __th_18 = cons([sym("cmp-r"), 12n, 13n], __th_17);
      const __th_19 = cons([sym("bcond"), "hs", ".Lr4rv_fin"], __th_18);
      const __th_20 = cons([sym("ubfm"), 14n, 12n, 61n, 60n], __th_19);
      const __th_21 = cons([sym("add-r"), 15n, 3n, 14n], __th_20);
      const __th_22 = cons([sym("ldr-x"), 15n, 15n, 0n], __th_21);
      const __th_23 = cons([sym("sub-r"), 15n, 15n, 7n], __th_22);
      const __th_24 = cons([sym("mul"), 15n, 15n, 2n], __th_23);
      const __th_25 = cons([sym("add-r"), 15n, 15n, 11n], __th_24);
      const __th_26 = cons([sym("ubfm"), 15n, 15n, 62n, 61n], __th_25);
      const __th_27 = cons([sym("add-r"), 15n, 1n, 15n], __th_26);
      const __th_28 = cons([sym("ldr-q"), 2n, 15n, 0n], __th_27);
      const __th_29 = cons([sym("add-r"), 15n, 4n, 14n], __th_28);
      const __th_30 = cons([sym("ldr-x"), 15n, 15n, 0n], __th_29);
      const __th_31 = cons(xaR4aR2(1308888064n, 3n, 15n), __th_30);
      const __th_32 = cons(xaR4aR3(245399552n, 0n, 2n, 3n), __th_31);
      const __th_33 = cons(xaR4aR3(1319141376n, 1n, 2n, 3n), __th_32);
      const __th_34 = cons([sym("add-i"), 12n, 12n, 1n], __th_33);
      const __th_35 = cons([sym("b"), ".Lr4rv_t"], __th_34);
      const __th_36 = cons([sym("lbl"), ".Lr4rv_fin"], __th_35);
      const __th_37 = cons([sym("str-q"), 0n, 31n, 0n], __th_36);
      const __th_38 = cons([sym("str-q"), 1n, 31n, 16n], __th_37);
      const __th_39 = cons([sym("movz"), 12n, 0n, 0n], __th_38);
      const __th_40 = cons([sym("lbl"), ".Lr4rv_c"], __th_39);
      const __th_41 = cons([sym("ubfm"), 14n, 12n, 61n, 60n], __th_40);
      const __th_42 = cons([sym("add-r"), 14n, 17n, 14n], __th_41);
      const __th_43 = cons([sym("ldr-x"), 15n, 14n, 0n], __th_42);
      const __th_44 = cons([sym("add-r"), 15n, 15n, 9n], __th_43);
      const __th_45 = cons([sym("cbnz"), 8n, ".Lr4rv_div"], __th_44);
      const __th_46 = cons([sym("asrv"), 15n, 15n, 10n], __th_45);
      const __th_47 = cons([sym("b"), ".Lr4rv_cl"], __th_46);
      const __th_48 = cons([sym("lbl"), ".Lr4rv_div"], __th_47);
      const __th_49 = cons([sym("cmp-i"), 15n, 0n], __th_48);
      const __th_50 = cons([sym("bcond"), "gt", ".Lr4rv_dp"], __th_49);
      const __th_51 = cons([sym("movz"), 15n, 0n, 0n], __th_50);
      const __th_52 = cons([sym("b"), ".Lr4rv_cl"], __th_51);
      const __th_53 = cons([sym("lbl"), ".Lr4rv_dp"], __th_52);
      const __th_54 = cons([sym("udiv"), 15n, 15n, 10n], __th_53);
      const __th_55 = cons([sym("lbl"), ".Lr4rv_cl"], __th_54);
      const __th_56 = cons([sym("cmp-i"), 15n, 0n], __th_55);
      const __th_57 = cons([sym("bcond"), "ge", ".Lr4rv_hi"], __th_56);
      const __th_58 = cons([sym("movz"), 15n, 0n, 0n], __th_57);
      const __th_59 = cons([sym("lbl"), ".Lr4rv_hi"], __th_58);
      const __th_60 = cons([sym("cmp-i"), 15n, 255n], __th_59);
      const __th_61 = cons([sym("bcond"), "le", ".Lr4rv_st"], __th_60);
      const __th_62 = cons([sym("movz"), 15n, 255n, 0n], __th_61);
      const __th_63 = cons([sym("lbl"), ".Lr4rv_st"], __th_62);
      const __th_64 = cons([sym("add-r"), 14n, 11n, 12n], __th_63);
      const __th_65 = cons([sym("add-r"), 14n, 0n, 14n], __th_64);
      const __th_66 = cons([sym("str-b"), 15n, 14n, 0n], __th_65);
      const __th_67 = cons([sym("add-i"), 12n, 12n, 1n], __th_66);
      const __th_68 = cons([sym("cmp-i"), 12n, 4n], __th_67);
      const __th_69 = cons([sym("bcond"), "lo", ".Lr4rv_c"], __th_68);
      const __th_70 = cons([sym("add-i"), 11n, 11n, 4n], __th_69);
      const __th_71 = cons([sym("b"), ".Lr4rv_k"], __th_70);
      const __th_72 = cons([sym("lbl"), ".Lr4rv_ok"], __th_71);
      const __th_73 = cons([sym("add-i"), 31n, 31n, 32n], __th_72);
      const __th_74 = cons([sym("movz"), 0n, 0n, 0n], __th_73);
      const __th_75 = cons([sym("str-x"), 31n, 28n, 224n], __th_74);
      return cons([sym("ret")], __th_75);
    })()
  );
}

/** Dispatch R4 hand-assembled AArch64 NEON `a64-media-hw` routines by name (returns nil if not an R4 leaf). */
export function xaA64R4MediaLeafIr(fname: unknown, lbl: unknown): unknown {
  if (al_equal(fname, "rt_r4_byte_op_hw")) {
    return xaR4aByteOpIr(lbl);
  } else if (al_equal(fname, "rt_r4_swizzle4_hw")) {
    return xaR4aSwizzle4Ir(lbl);
  } else if (al_equal(fname, "rt_r4_deinterleave_hw")) {
    return xaR4aDeinterleaveIr(lbl);
  } else if (al_equal(fname, "rt_r4_interleave_hw")) {
    return xaR4aInterleaveIr(lbl);
  } else if (al_equal(fname, "rt_r4_macc_u8_hw")) {
    return xaR4aMaccU8Ir(lbl);
  } else if (al_equal(fname, "rt_r4_resample_h_hw")) {
    return xaR4aResampleHIr(lbl);
  } else if (al_equal(fname, "rt_r4_resample_v16_hw")) {
    return xaR4aResampleV16Ir(lbl);
  } else {
    return xaA64R5MediaLeafIr(fname, lbl);
  }
}

