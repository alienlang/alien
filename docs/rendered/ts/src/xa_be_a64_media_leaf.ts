// [Alien pure view (ts) | 77 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x: any): string => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x: any): any => (x ? true : null); // Alien predicates return true or null (nil)
const al_or = (a: any, b: any) => (al_truthy(a) ? a : b()); // Alien `or`: first non-nil operand
const al_eq = (a: any, b: any): any => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)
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
function al_idx(i: any): number { // integer index (BigInt) -> JS Number for array/string access; a float index is an error as in Alien
  if (typeof i !== "bigint") throw new TypeError("index must be an integer");
  return Number(i);
}
function al_len(v: any): any { // len: nil -> 0n, strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  if (v === null) return 0n;
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}
function al_vec_ref(v: any, i: any): any { // negative i counts from the end; out of range is an error
  const k = i < 0 ? v.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= v.length) throw new Error("Index out of bounds");
  return (v instanceof Uint8Array || v instanceof Int32Array) ? BigInt(v[k]) : v[k]; // integer-typed arrays hold Numbers: widen to BigInt
}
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
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** Encode a 3-register ARMv8 instruction word `(base | rm<<16 | rn<<5 | rd)` as `(raw-u32 w)`. */
export function xaR4aR3(base: unknown, rd: unknown, rn: unknown, rm: unknown): unknown {
  return [sym("raw-u32"), (base | (al_wrap((rm << 16n)) | (al_wrap((rn << 5n)) | rd)))];
}

/** Encode a 2-register ARMv8 instruction word `(base | rn<<5 | rd)` as `(raw-u32 w)`. */
export function xaR4aR2(base: unknown, rd: unknown, rn: unknown): unknown {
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

/** Accumulate one 16-byte channel `src-v` multiplied by broadcasted `i32` coeff `c-v` into `v0..v3` using scratch `v21..v22,v26..v29`. */
// local
function xaR4aMaccAccCh(acc: unknown, srcV: unknown, cV: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = cons(xaR4aR2(789095424n, 21n, srcV), __th_1);
  const __th_3 = cons(xaR4aR2(1862837248n, 22n, srcV), __th_2);
  const __th_4 = cons(xaR4aR2(789619712n, 26n, 21n), __th_3);
  const __th_5 = cons([sym("v-mla"), sym("s4"), 0n, 26n, cV], __th_4);
  const __th_6 = cons(xaR4aR2(1863361536n, 27n, 21n), __th_5);
  const __th_7 = cons([sym("v-mla"), sym("s4"), 1n, 27n, cV], __th_6);
  const __th_8 = cons(xaR4aR2(789619712n, 28n, 22n), __th_7);
  const __th_9 = cons([sym("v-mla"), sym("s4"), 2n, 28n, cV], __th_8);
  const __th_10 = cons(xaR4aR2(1863361536n, 29n, 22n), __th_9);
  return cons([sym("v-mla"), sym("s4"), 3n, 29n, cV], __th_10);
}

/** Emit single-pass packed RGB24 (`ld3`) & RGBA (`ld4`) 3-lane NEON fast path for `rt_r4_macc_u8_hw` (all |c_k| <= 65535). */
// local
function xaR4aMaccRgbFast(acc: unknown): unknown {
  const a0 = (() => {
    const __th_1 = acc;
    const __th_2 = cons([sym("cmp-i"), 12n, 3n], __th_1);
    const __th_3 = cons([sym("bcond"), "ne", ".Lr4m_gen"], __th_2);
    const __th_4 = cons([sym("ldr-x"), 10n, 2n, 48n], __th_3);
    const __th_5 = cons([sym("ldr-x"), 11n, 2n, 56n], __th_4);
    const __th_6 = cons([sym("cmp-r"), 10n, 11n], __th_5);
    const __th_7 = cons([sym("bcond"), "ne", ".Lr4m_gen"], __th_6);
    const __th_8 = cons([sym("ldr-x"), 11n, 2n, 64n], __th_7);
    const __th_9 = cons([sym("cmp-r"), 10n, 11n], __th_8);
    const __th_10 = cons([sym("bcond"), "ne", ".Lr4m_gen"], __th_9);
    const __th_11 = cons([sym("cmp-i"), 10n, 3n], __th_10);
    const __th_12 = cons([sym("bcond"), "eq", ".Lr4m_rchk"], __th_11);
    const __th_13 = cons([sym("cmp-i"), 10n, 4n], __th_12);
    const __th_14 = cons([sym("bcond"), "ne", ".Lr4m_gen"], __th_13);
    const __th_15 = cons([sym("lbl"), ".Lr4m_rchk"], __th_14);
    const __th_16 = cons([sym("ldr-x"), 9n, 1n, 0n], __th_15);
    const __th_17 = cons([sym("ldr-x"), 13n, 1n, 8n], __th_16);
    const __th_18 = cons([sym("ldr-x"), 14n, 1n, 16n], __th_17);
    const __th_19 = cons([sym("add-i"), 11n, 9n, 1n], __th_18);
    const __th_20 = cons([sym("cmp-r"), 13n, 11n], __th_19);
    const __th_21 = cons([sym("bcond"), "ne", ".Lr4m_bgr"], __th_20);
    const __th_22 = cons([sym("add-i"), 11n, 9n, 2n], __th_21);
    const __th_23 = cons([sym("cmp-r"), 14n, 11n], __th_22);
    const __th_24 = cons([sym("bcond"), "ne", ".Lr4m_gen"], __th_23);
    const __th_25 = cons([sym("ldr-x"), 11n, 2n, 16n], __th_24);
    const __th_26 = cons([sym("ldr-x"), 13n, 2n, 24n], __th_25);
    const __th_27 = cons([sym("ldr-x"), 14n, 2n, 32n], __th_26);
    const __th_28 = cons([sym("b"), ".Lr4m_rgo"], __th_27);
    const __th_29 = cons([sym("lbl"), ".Lr4m_bgr"], __th_28);
    const __th_30 = cons([sym("add-i"), 11n, 14n, 1n], __th_29);
    const __th_31 = cons([sym("cmp-r"), 13n, 11n], __th_30);
    const __th_32 = cons([sym("bcond"), "ne", ".Lr4m_gen"], __th_31);
    const __th_33 = cons([sym("add-i"), 11n, 14n, 2n], __th_32);
    const __th_34 = cons([sym("cmp-r"), 9n, 11n], __th_33);
    const __th_35 = cons([sym("bcond"), "ne", ".Lr4m_gen"], __th_34);
    const __th_36 = cons([sym("mov-rr"), 9n, 14n], __th_35);
    const __th_37 = cons([sym("ldr-x"), 11n, 2n, 32n], __th_36);
    const __th_38 = cons([sym("ldr-x"), 13n, 2n, 24n], __th_37);
    const __th_39 = cons([sym("ldr-x"), 14n, 2n, 16n], __th_38);
    const __th_40 = cons([sym("lbl"), ".Lr4m_rgo"], __th_39);
    const __th_41 = cons(xaR4aR2(1308888064n, 23n, 11n), __th_40);
    const __th_42 = cons(xaR4aR2(1308888064n, 24n, 13n), __th_41);
    const __th_43 = cons(xaR4aR2(1308888064n, 25n, 14n), __th_42);
    const __th_44 = cons([sym("lbl"), ".Lr4m_rlp"], __th_43);
    const __th_45 = cons([sym("v-mov"), 0n, 5n], __th_44);
    const __th_46 = cons([sym("v-mov"), 1n, 5n], __th_45);
    const __th_47 = cons([sym("v-mov"), 2n, 5n], __th_46);
    const __th_48 = cons([sym("v-mov"), 3n, 5n], __th_47);
    const __th_49 = cons([sym("cmp-i"), 10n, 4n], __th_48);
    const __th_50 = cons([sym("bcond"), "eq", ".Lr4m_rld4"], __th_49);
    const __th_51 = cons(xaR4aR2(1289699328n, 16n, 9n), __th_50);
    const __th_52 = cons([sym("b"), ".Lr4m_racc"], __th_51);
    const __th_53 = cons([sym("lbl"), ".Lr4m_rld4"], __th_52);
    const __th_54 = cons(xaR4aR2(1289682944n, 16n, 9n), __th_53);
    return cons([sym("lbl"), ".Lr4m_racc"], __th_54);
  })();
  const a1 = xaR4aMaccAccCh(xaR4aMaccAccCh(xaR4aMaccAccCh(a0, 16n, 23n), 17n, 24n), 18n, 25n);
  const __th_1 = a1;
  const __th_2 = cons(xaR4aR3(1319126016n, 0n, 0n, 6n), __th_1);
  const __th_3 = cons(xaR4aR3(1319126016n, 1n, 1n, 6n), __th_2);
  const __th_4 = cons(xaR4aR3(1319126016n, 2n, 2n, 6n), __th_3);
  const __th_5 = cons(xaR4aR3(1319126016n, 3n, 3n, 6n), __th_4);
  const __th_6 = cons(xaR4aR2(241256448n, 0n, 0n), __th_5);
  const __th_7 = cons(xaR4aR2(1314998272n, 0n, 1n), __th_6);
  const __th_8 = cons(xaR4aR2(241256448n, 2n, 2n), __th_7);
  const __th_9 = cons(xaR4aR2(1314998272n, 2n, 3n), __th_8);
  const __th_10 = cons(xaR4aR2(773924864n, 0n, 0n), __th_9);
  const __th_11 = cons(xaR4aR2(1847666688n, 0n, 2n), __th_10);
  const __th_12 = cons(xaR4aR2(1015088128n, 0n, 0n), __th_11);
  const __th_13 = cons([sym("sub-i"), 3n, 3n, 16n], __th_12);
  const __th_14 = cons([sym("cbnz"), 3n, ".Lr4m_rlp"], __th_13);
  const __th_15 = cons([sym("b"), ".Lr4m_done"], __th_14);
  return cons([sym("lbl"), ".Lr4m_gen"], __th_15);
}

/**
 * Emit `rt_r4_macc_u8_hw(x0=dst, x1=ptrs, x2=spec, x3=cnt16, x4=mode) -> x0=0`.
 * Unified 32-bit NEON `mla.4s` handling all |c_k| <= 65535 and all st_k in {0,1,2,3,4,-2,-4} at 16 B/iter,
 * with a single-pass `ld3`/`ld4` fast path for packed 3-channel RGB24/BGR24/RGBA/BGRA.
 */
// local
function xaR4aMaccU8Ir(lbl: unknown): unknown {
  const a0 = (() => {
    const __th_1 = [[sym("lbl"), lbl]];
    const __th_2 = cons([sym("sub-i"), 31n, 31n, 48n], __th_1);
    const __th_3 = cons([sym("ldr-x"), 5n, 2n, 80n], __th_2);
    const __th_4 = cons(xaR4aR2(1308888064n, 5n, 5n), __th_3);
    const __th_5 = cons([sym("ldr-x"), 6n, 2n, 88n], __th_4);
    const __th_6 = cons([sym("sub-r"), 6n, 31n, 6n], __th_5);
    const __th_7 = cons(xaR4aR2(1308888064n, 6n, 6n), __th_6);
    return cons([sym("ldr-x"), 12n, 2n, 0n], __th_7);
  })();
  const a0b = xaBeA64EmitImm64Onto(
    6n,
    1012760212052510728n,
    xaBeA64EmitImm64Onto(5n, 434038829347897344n, xaR4aMaccRgbFast(a0))
  );
  const a1 = (() => {
    const __th_1 = a0b;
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
    const __th_14 = cons([sym("lbl"), ".Lr4m_out"], __th_13);
    const __th_15 = cons([sym("v-mov"), 0n, 5n], __th_14);
    const __th_16 = cons([sym("v-mov"), 1n, 5n], __th_15);
    const __th_17 = cons([sym("v-mov"), 2n, 5n], __th_16);
    const __th_18 = cons([sym("v-mov"), 3n, 5n], __th_17);
    const __th_19 = cons([sym("movz"), 8n, 0n, 0n], __th_18);
    const __th_20 = cons([sym("lbl"), ".Lr4m_in"], __th_19);
    const __th_21 = cons([sym("ubfm"), 13n, 8n, 61n, 60n], __th_20);
    const __th_22 = cons([sym("add-r"), 14n, 17n, 13n], __th_21);
    const __th_23 = cons([sym("ldr-x"), 9n, 14n, 0n], __th_22);
    const __th_24 = cons([sym("add-r"), 15n, 2n, 13n], __th_23);
    return cons([sym("ldr-x"), 10n, 15n, 48n], __th_24);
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
      const __th_31 = cons([sym("lbl"), ".Lr4m_done"], __th_30);
      const __th_32 = cons([sym("add-i"), 31n, 31n, 48n], __th_31);
      const __th_33 = cons([sym("movz"), 0n, 0n, 0n], __th_32);
      const __th_34 = cons([sym("str-x"), 31n, 28n, 224n], __th_33);
      return cons([sym("ret")], __th_34);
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

/** Swap an ARMv8 relational condition code for operand-reversed `cmp b, a` (`nil` for non-relational `mi`/`pl`/`vs`/`vc`). */
export function xaBeA64SwapRelCc(cc: unknown): unknown {
  if ((al_equal(cc, "eq") || al_equal(cc, "e"))) {
    return "eq";
  } else if (al_equal(cc, "ne")) {
    return "ne";
  } else if ((al_equal(cc, "lt") || al_equal(cc, "l"))) {
    return "gt";
  } else if ((al_equal(cc, "gt") || al_equal(cc, "g"))) {
    return "lt";
  } else if (al_equal(cc, "le")) {
    return "ge";
  } else if (al_equal(cc, "ge")) {
    return "le";
  } else if ((al_equal(cc, "lo") || al_equal(cc, "cc") || al_equal(cc, "b"))) {
    return "hi";
  } else if ((al_equal(cc, "hi") || al_equal(cc, "a"))) {
    return "lo";
  } else if ((al_equal(cc, "ls") || al_equal(cc, "be"))) {
    return "hs";
  } else if ((al_equal(cc, "hs") || al_equal(cc, "cs") || al_equal(cc, "ae"))) {
    return "ls";
  } else {
    return null;
  }
}

/** Fold `(ubfm/sbfm d rn ...) + (cmp-r d other) + <single rel-CC consumer>` -> `(cmp-r-{lsl|lsr|asr} other rn k) + <swapped consumer>`. */
export function xaBeA64PpFoldShiftCmpL(ins: unknown, i1: unknown, tail_2: unknown, lblM: unknown, linM: unknown, flagM: unknown, callUseM: unknown, singleRetP: unknown, rawMvP: unknown): unknown {
  if (((tail_2 === null) || (flagM === null) || (!(al_eq(head(i1), sym("cmp-r")))))) {
    return null;
  } else {
    const d = nth(1n, ins);
    const rn = nth(2n, ins);
    const sk = xaBeA64PeepShiftKind(ins);
    if (((sk === null) ||
      (!(d < 31n)) ||
      (!(rn < 31n)) ||
      (!(al_equal(nth(1n, i1), d))) ||
      al_equal(nth(2n, i1), d) ||
      (!(nth(2n, i1) < 31n)))) {
      return null;
    } else {
      const other = nth(2n, i1);
      const i2 = head(tail_2);
      const tail2 = tail(tail_2);
      const op2 = head(i2);
      const cop = (() => {
        switch (head(sk)) {
          case sym("lsl"):
          {
            return sym("cmp-r-lsl");
          }
          case sym("lsr"):
          {
            return sym("cmp-r-lsr");
          }
          default:
          {
            return sym("cmp-r-asr");
          }
        }
      })();
      const ncmp = [cop, other, rn, tail(sk)];
      if (al_eq(op2, sym("bcond"))) {
        const scc = xaBeA64SwapRelCc(nth(1n, i2));
        const tgt = nth(2n, i2);
        if (((!(scc === null)) &&
          al_truthy(xaBeA64PeepFlagsDeadBothP(tail2, tgt, flagM)) &&
          al_truthy(xaBeA64PpDeadAtLblP(d, tgt, lblM, linM)) &&
          al_truthy(xaBeA64PpDeadAfterP(d, tail2, lblM, linM, callUseM, singleRetP, singleRetP, rawMvP, 32n)))) {
          return cons([ncmp, [sym("bcond"), scc, tgt]], tail2);
        } else {
          return null;
        }
      } else if (al_eq(op2, sym("cset"))) {
        const scc = xaBeA64SwapRelCc(nth(2n, i2));
        if (((!(scc === null)) &&
          al_truthy(xaBeA64PeepFlagsDeadNextP(tail2, flagM, 16n)) &&
          (al_equal(nth(1n, i2), d) ||
            al_truthy(xaBeA64PpDeadAfterP(d, tail2, lblM, linM, callUseM, singleRetP, singleRetP, rawMvP, 32n))))) {
          return cons([ncmp, [sym("cset"), nth(1n, i2), scc]], tail2);
        } else {
          return null;
        }
      } else if ((al_eq(op2, sym("csel")) ||
        al_eq(op2, sym("csinc")) ||
        al_eq(op2, sym("csinv")) ||
        al_eq(op2, sym("csneg")) ||
        al_eq(op2, sym("fcsel-d")))) {
        const scc = xaBeA64SwapRelCc(nth(4n, i2));
        const isFp = al_eq(op2, sym("fcsel-d"));
        const readsD = (al_bool((!al_truthy(isFp))) && (al_equal(nth(2n, i2), d) || al_equal(nth(3n, i2), d)));
        if (((!(scc === null)) &&
          (!al_truthy(readsD)) &&
          al_truthy(xaBeA64PeepFlagsDeadNextP(tail2, flagM, 16n)) &&
          (((!al_truthy(isFp)) && al_equal(nth(1n, i2), d)) ||
            al_truthy(xaBeA64PpDeadAfterP(d, tail2, lblM, linM, callUseM, singleRetP, singleRetP, rawMvP, 32n))))) {
          return cons([ncmp, [op2, nth(1n, i2), nth(2n, i2), nth(3n, i2), scc]], tail2);
        } else {
          return null;
        }
      } else {
        return null;
      }
    }
  }
}

/** True when `mid` is a pure non-flag, non-store, non-branch op safe to hoist across `(shift/mul d r1 [r2])`. */
// local
function xaBeA64PpG1SinkMidP(mid: unknown, d: unknown, r1: unknown, r2: unknown): unknown {
  const op = head(mid);
  return (
    al_truthy((() => {
      switch (op) {
        case sym("movz"):
        case sym("movn"):
        case sym("mov-rr"):
        case sym("add-i"):
        case sym("sub-i"):
        case sym("add-i12"):
        case sym("sub-i12"):
        case sym("add-r"):
        case sym("sub-r"):
        case sym("and-r"):
        case sym("bic-r"):
        case sym("orr-r"):
        case sym("eor-r"):
        case sym("orn-r"):
        case sym("and-bm"):
        case sym("and-bm0"):
        case sym("orr-bm"):
        case sym("orr-bm0"):
        case sym("eor-bm"):
        case sym("eor-bm0"):
        case sym("ubfm"):
        case sym("sbfm"):
        case sym("neg-r"):
        case sym("mvn-r"):
        case sym("mul"):
        case sym("lslv"):
        case sym("lsrv"):
        case sym("asrv"):
        case sym("ror-i32"):
        case sym("ror-i64"):
        case sym("ldr-x"):
        case sym("ldur-x"):
        case sym("ldr-w"):
        case sym("ldur-w"):
        case sym("ldrsw-x"):
        case sym("ldursw-x"):
        case sym("ldr-h"):
        case sym("ldur-h"):
        case sym("ldrsh-x"):
        case sym("ldursh-x"):
        case sym("ldr-b"):
        case sym("ldur-b"):
        case sym("ldrsb-x"):
        case sym("ldursb-x"):
        case sym("ldr-d"):
        case sym("ldur-d"):
        case sym("ldr-s"):
        case sym("ldur-s"):
        case sym("ldr-q"):
        case sym("ldur-q"):
        case sym("ldr-rx"):
        case sym("ldr-rw"):
        case sym("ldrsw-rx"):
        case sym("ldr-rh"):
        case sym("ldrsh-rx"):
        case sym("ldr-rb"):
        case sym("ldrsb-rx"):
        {
          return true;
        }
        default:
        {
          return null;
        }
      }
    })())
      ? (() => {
        const ud = xaBeA64PeepLiveUd(mid, 0n, 0n, null);
        if ((ud === 536870911n)) {
          return null;
        } else {
          const u = (ud & 536870911n);
          const df = (ud >> 29n);
          return (
            al_bool(((u & al_wrap((1n << (d & 63n)))) === 0n)) &&
            (
              al_bool(((df & al_wrap((1n << (d & 63n)))) === 0n)) &&
              (
                al_bool(((df & al_wrap((1n << (r1 & 63n)))) === 0n)) &&
                (al_bool((r2 < 0n)) || al_bool(((df & al_wrap((1n << (r2 & 63n)))) === 0n)))
              )
            )
          );
        }
      })()
      : null
  );
}

/** Fold `(mul d ma mb)` + `(add-r/sub-r ...)` into 1-insn `(madd/msub ...)` when `d` is overwritten or dead. */
export function xaBeA64PpFoldMulOne(ins: unknown, i1: unknown, tail_2: unknown, lblM: unknown, linM: unknown, callUseM: unknown, singleRetP: unknown, rawMvP: unknown): unknown {
  if ((!(al_eq(head(ins), sym("mul")) &&
    (al_eq(head(i1), sym("add-r")) || al_eq(head(i1), sym("sub-r"))) &&
    (nth(1n, ins) < 31n) &&
    (nth(2n, ins) < 31n) &&
    (nth(3n, ins) < 31n) &&
    (nth(1n, i1) < 31n) &&
    (nth(2n, i1) < 31n) &&
    (nth(3n, i1) < 31n) &&
    (al_equal(nth(1n, i1), nth(1n, ins)) ||
      al_truthy(xaBeA64PpDeadAfterP(nth(1n, ins), tail_2, lblM, linM, callUseM, singleRetP, singleRetP, rawMvP, 32n)))))) {
    return null;
  } else {
    const d = nth(1n, ins);
    const ma = nth(2n, ins);
    const mb = nth(3n, ins);
    const dst = nth(1n, i1);
    const x = nth(2n, i1);
    const y = nth(3n, i1);
    if ((al_eq(head(i1), sym("add-r")) && (x === d) && (!(y === d)))) {
      return cons([sym("madd"), dst, ma, mb, y], tail_2);
    } else if ((al_eq(head(i1), sym("add-r")) && (y === d) && (!(x === d)))) {
      return cons([sym("madd"), dst, ma, mb, x], tail_2);
    } else if ((al_eq(head(i1), sym("sub-r")) && (y === d) && (!(x === d)))) {
      return cons([sym("msub"), dst, ma, mb, x], tail_2);
    } else {
      return null;
    }
  }
}

/** Fold `(mov-rr r s)` into register-offset load OR store `(ldr/str-r* rt rn rm sb)` when `r` is overwritten or dead. */
export function xaBeA64PpFoldMovMemrx(r: unknown, s: unknown, i1: unknown, tail_2: unknown, lblM: unknown, linM: unknown, callUseM: unknown, singleRetP: unknown, rawMvP: unknown): unknown {
  const op1 = head(i1);
  if (al_truthy((() => {
    switch (op1) {
      case sym("ldr-rx"):
      case sym("ldr-rw"):
      case sym("ldrsw-rx"):
      case sym("ldr-rh"):
      case sym("ldrsh-rx"):
      case sym("ldr-rb"):
      case sym("ldrsb-rx"):
      {
        return true;
      }
      default:
      {
        return null;
      }
    }
  })())) {
    const rt = nth(1n, i1);
    const rn = nth(2n, i1);
    const rm = nth(3n, i1);
    const sb = nth(4n, i1);
    if ((((rn === r) || (rm === r)) &&
      ((rt === r) ||
        al_truthy(xaBeA64PpDeadAfterP(r, tail_2, lblM, linM, callUseM, singleRetP, singleRetP, rawMvP, 32n))))) {
      return cons([op1, rt, ((rn === r) ? s : rn), ((rm === r) ? s : rm), sb], tail_2);
    } else {
      return null;
    }
  } else if (al_truthy((() => {
    switch (op1) {
      case sym("str-rx"):
      case sym("str-rw"):
      case sym("str-rh"):
      case sym("str-rb"):
      {
        return true;
      }
      default:
      {
        return null;
      }
    }
  })())) {
    const rt = nth(1n, i1);
    const rn = nth(2n, i1);
    const rm = nth(3n, i1);
    const sb = nth(4n, i1);
    if ((((rt === r) || (rn === r) || (rm === r)) &&
      al_truthy(xaBeA64PpDeadAfterP(r, tail_2, lblM, linM, callUseM, singleRetP, singleRetP, rawMvP, 32n)))) {
      return cons([op1, ((rt === r) ? s : rt), ((rn === r) ? s : rn), ((rm === r) ? s : rm), sb], tail_2);
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/**
 * Single-instruction Wave-2 extensions for `xa-be-a64-pp-ext-rule`: single-bit `and-bm + cbz/cbnz -> tbz/tbnz`,
 * all-width `movz 0 + str* -> str* xzr/wzr`, and `movz 0 + cmp-r/eor-bm`.
 */
export function xaBeA64PpExtRuleW2(ins: unknown, i1: unknown, tail_2: unknown, lblM: unknown, linM: unknown, callUseM: unknown, singleRetP: unknown, rawMvP: unknown): unknown {
  const op = head(ins);
  const op1 = head(i1);
  if ((al_eq(op, sym("and-bm")) &&
    al_equal(nth(4n, ins), 0n) &&
    (nth(1n, ins) < 31n) &&
    (nth(2n, ins) < 31n) &&
    (al_eq(op1, sym("cbz")) || al_eq(op1, sym("cbnz"))) &&
    al_equal(nth(1n, i1), nth(1n, ins)) &&
    al_truthy(xaBeA64PpDeadAtLblP(nth(1n, ins), nth(2n, i1), lblM, linM)) &&
    al_truthy(xaBeA64PpDeadAfterP(nth(1n, ins), tail_2, lblM, linM, callUseM, singleRetP, singleRetP, rawMvP, 32n)))) {
    const bit = (al_wrap((64n - nth(3n, ins))) & 63n);
    return cons([(al_eq(op1, sym("cbnz")) ? sym("tbnz") : sym("tbz")), nth(2n, ins), bit, nth(2n, i1)], tail_2);
  } else if ((al_eq(op, sym("movz")) &&
    al_equal(nth(2n, ins), 0n) &&
    al_equal(nth(3n, ins), 0n) &&
    (nth(1n, ins) < 29n) &&
    al_truthy((() => {
      switch (op1) {
        case sym("str-x"):
        case sym("stur-x"):
        case sym("str-w"):
        case sym("stur-w"):
        case sym("str-h"):
        case sym("stur-h"):
        case sym("str-b"):
        case sym("stur-b"):
        {
          return true;
        }
        default:
        {
          return null;
        }
      }
    })()) &&
    al_equal(nth(1n, i1), nth(1n, ins)) &&
    (!(al_equal(nth(2n, i1), nth(1n, ins)))) &&
    al_truthy(xaBeA64PpDeadAfterP(nth(1n, ins), tail_2, lblM, linM, callUseM, singleRetP, singleRetP, rawMvP, 32n)))) {
    return cons([op1, 31n, nth(2n, i1), nth(3n, i1)], tail_2);
  } else if ((al_eq(op, sym("movz")) &&
    al_equal(nth(2n, ins), 0n) &&
    al_equal(nth(3n, ins), 0n) &&
    (nth(1n, ins) < 29n) &&
    al_truthy((() => {
      switch (op1) {
        case sym("str-rx"):
        case sym("str-rw"):
        case sym("str-rh"):
        case sym("str-rb"):
        {
          return true;
        }
        default:
        {
          return null;
        }
      }
    })()) &&
    al_equal(nth(1n, i1), nth(1n, ins)) &&
    (!(al_equal(nth(2n, i1), nth(1n, ins)))) &&
    (!(al_equal(nth(3n, i1), nth(1n, ins)))) &&
    al_truthy(xaBeA64PpDeadAfterP(nth(1n, ins), tail_2, lblM, linM, callUseM, singleRetP, singleRetP, rawMvP, 32n)))) {
    return cons([op1, 31n, nth(2n, i1), nth(3n, i1), nth(4n, i1)], tail_2);
  } else if ((al_eq(op, sym("movz")) &&
    al_equal(nth(2n, ins), 0n) &&
    al_equal(nth(3n, ins), 0n) &&
    (nth(1n, ins) < 29n) &&
    al_eq(op1, sym("cmp-r")) &&
    al_equal(nth(2n, i1), nth(1n, ins)) &&
    (!(al_equal(nth(1n, i1), nth(1n, ins)))) &&
    (nth(1n, i1) < 31n) &&
    al_truthy(xaBeA64PpDeadAfterP(nth(1n, ins), tail_2, lblM, linM, callUseM, singleRetP, singleRetP, rawMvP, 32n)))) {
    return cons([sym("cmp-i"), nth(1n, i1), 0n], tail_2);
  } else if ((al_eq(op, sym("movz")) &&
    al_equal(nth(2n, ins), 0n) &&
    al_equal(nth(3n, ins), 0n) &&
    (nth(1n, ins) < 29n) &&
    (al_eq(op1, sym("eor-bm")) || al_eq(op1, sym("eor-bm0"))) &&
    al_equal(nth(2n, i1), nth(1n, ins)) &&
    (nth(1n, i1) < 29n) &&
    (al_equal(nth(1n, i1), nth(1n, ins)) ||
      al_truthy(xaBeA64PpDeadAfterP(nth(1n, ins), tail_2, lblM, linM, callUseM, singleRetP, singleRetP, rawMvP, 32n))))) {
    return cons(
      [
        (al_eq(op1, sym("eor-bm")) ? sym("orr-bm") : sym("orr-bm0")),
        nth(1n, i1),
        31n,
        nth(3n, i1),
        nth(4n, i1)
      ],
      tail_2
    );
  } else {
    return null;
  }
}

/** Fold `(cset c cc); <0..2 flag-preserving ops not touching c>; (add-r dst a b)` (where a or b == c) -> `<ops>; (csinc dst other other (inv cc))`. */
// local
function xaBeA64PpFoldCsetAdd(c: unknown, cc: unknown, xs: unknown, mids: unknown, rem: unknown, lblM: unknown, linM: unknown, callUseM: unknown, singleRetP: unknown, rawMvP: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else {
    const i0 = head(xs);
    const tail_2 = tail(xs);
    if ((al_eq(head(i0), sym("add-r")) &&
      (nth(1n, i0) < 31n) &&
      (nth(2n, i0) < 31n) &&
      (nth(3n, i0) < 31n) &&
      ((nth(2n, i0) === c) || (nth(3n, i0) === c)))) {
      const dst = nth(1n, i0);
      const a = nth(2n, i0);
      const b = nth(3n, i0);
      const other = (((b === c) && (!(a === c))) ? a : (((a === c) && (!(b === c))) ? b : -1n));
      if (((other >= 0n) &&
        ((dst === c) ||
          al_truthy(xaBeA64PpDeadAfterP(c, tail_2, lblM, linM, callUseM, singleRetP, singleRetP, rawMvP, 32n))))) {
        return cons(xaAppendFast(reverse(mids), [[sym("csinc"), dst, other, other, xaBeA64InvertCc(cc)]]), tail_2);
      } else {
        return null;
      }
    } else if (((rem > 0n) && al_truthy(xaBeA64PpG1SinkMidP(i0, c, c, -1n)))) {
      return xaBeA64PpFoldCsetAdd(c, cc, tail_2, cons(i0, mids), al_wrap((rem - 1n)), lblM, linM, callUseM, singleRetP, rawMvP);
    } else {
      return null;
    }
  }
}

/**
 * Multi-instruction Wave-2 post-peephole fusions: left-operand shifted `cmp`, gap-1 `shift/mul/mov-rr`, and `cset..add -> csinc`.
 * Returns `(out-xs . tail)` (strictly shorter than consumed input) or nil.
 */
export function xaBeA64PpExtMulti(ins: unknown, r1: unknown, lblM: unknown, linM: unknown, flagM: unknown, callUseM: unknown, singleRetP: unknown, rawMvP: unknown): unknown {
  if ((r1 === null)) {
    return null;
  } else {
    const op = head(ins);
    const i1 = head(r1);
    const tail_2 = tail(r1);
    if ((al_eq(op, sym("cset")) && (nth(1n, ins) < 29n) && (xaBeA64CcCode(nth(2n, ins)) < 14n))) {
      return xaBeA64PpFoldCsetAdd(nth(1n, ins), nth(2n, ins), r1, null, 2n, lblM, linM, callUseM, singleRetP, rawMvP);
    } else if ((al_eq(op, sym("ubfm")) || al_eq(op, sym("sbfm")))) {
      const cl = xaBeA64PpFoldShiftCmpL(ins, i1, tail_2, lblM, linM, flagM, callUseM, singleRetP, rawMvP);
      if ((!(cl === null))) {
        return cl;
      } else if ((pairp(tail_2) &&
        (nth(1n, ins) < 29n) &&
        (nth(2n, ins) < 29n) &&
        (!(xaBeA64PeepShiftKind(ins) === null)) &&
        al_truthy(xaBeA64PpG1SinkMidP(i1, nth(1n, ins), nth(2n, ins), -1n)))) {
        const f1 = xaBeA64PpFoldShiftPub(ins, head(tail_2), tail(tail_2), lblM, linM, callUseM, singleRetP, rawMvP);
        if ((!(f1 === null))) {
          return cons([i1, head(f1)], tail(f1));
        } else {
          const f2 = xaBeA64PpFoldShiftCmpL(ins, head(tail_2), tail(tail_2), lblM, linM, flagM, callUseM, singleRetP, rawMvP);
          if ((!(f2 === null))) {
            return cons(cons(i1, head(f2)), tail(f2));
          } else {
            return null;
          }
        }
      } else {
        return null;
      }
    } else if ((al_eq(op, sym("mul")) &&
      pairp(tail_2) &&
      (nth(1n, ins) < 29n) &&
      (nth(2n, ins) < 29n) &&
      (nth(3n, ins) < 29n) &&
      al_truthy(xaBeA64PpG1SinkMidP(i1, nth(1n, ins), nth(2n, ins), nth(3n, ins))))) {
      const fm = xaBeA64PpFoldMulOne(ins, head(tail_2), tail(tail_2), lblM, linM, callUseM, singleRetP, rawMvP);
      if ((!(fm === null))) {
        return cons([i1, head(fm)], tail(fm));
      } else {
        return null;
      }
    } else if ((al_eq(op, sym("mov-rr")) &&
      pairp(tail_2) &&
      (nth(1n, ins) < 29n) &&
      (nth(2n, ins) < 29n) &&
      (!(nth(1n, ins) === nth(2n, ins))) &&
      al_truthy(xaBeA64PpG1SinkMidP(i1, nth(1n, ins), nth(2n, ins), -1n)))) {
      const fm = xaBeA64PpFoldMovMemrx(nth(1n, ins), nth(2n, ins), head(tail_2), tail(tail_2), lblM, linM, callUseM, singleRetP, rawMvP);
      if ((!(fm === null))) {
        return cons([i1, head(fm)], tail(fm));
      } else {
        return null;
      }
    } else {
      return null;
    }
  }
}

/** Fast intra-block reverse/duplicate copy cleanup (`mov A, B; mov B, A` -> `mov A, B`, `mov A, A` -> drop). */
// local
function xaBeA64PpCleanRevMovLoop(xs: unknown, prevD: unknown, prevS: unknown, acc: unknown, chg: unknown): unknown {
  if ((xs === null)) {
    if (al_truthy(chg)) {
      return reverse(acc);
    } else {
      return null;
    }
  } else {
    const ins = head(xs);
    if ((al_eq(head(ins), sym("mov-rr")) && (nth(1n, ins) < 31n) && (nth(2n, ins) < 31n))) {
      const d = nth(1n, ins);
      const s = nth(2n, ins);
      if ((d === s)) {
        return xaBeA64PpCleanRevMovLoop(tail(xs), prevD, prevS, acc, true);
      } else if (((prevD >= 0n) && (((d === prevS) && (s === prevD)) || ((d === prevD) && (s === prevS))))) {
        return xaBeA64PpCleanRevMovLoop(tail(xs), prevD, prevS, acc, true);
      } else {
        return xaBeA64PpCleanRevMovLoop(tail(xs), d, s, cons(ins, acc), chg);
      }
    } else {
      return xaBeA64PpCleanRevMovLoop(tail(xs), -1n, -1n, cons(ins, acc), chg);
    }
  }
}

/** Clean trivial redundant/reverse `mov-rr` pairs exposed by frame-reload forwarding (returns `xs` eq-identical if unchanged). */
export function xaBeA64PpCleanRevMov(xs: unknown): unknown {
  const r = xaBeA64PpCleanRevMovLoop(xs, -1n, -1n, null, null);
  if ((r === null)) {
    return xs;
  } else {
    return r;
  }
}

/** Gap-1 `ldp` load pairing: `(ldr/ldur r0 b o0); mid; (ldr/ldur r2 b o2)` -> `(ldp-off rlo rhi b q); mid`, or nil. */
export function xaBeA64PpGap1Load(xs: unknown, fpOnly: unknown, safeMin: unknown): unknown {
  if ((!(pairp(xs) && pairp(tail(xs)) && pairp(tail(tail(xs)))))) {
    return null;
  } else {
    const i0 = nth(0n, xs);
    const i1 = nth(1n, xs);
    const i2 = nth(2n, xs);
    const tail_2 = tail(tail(tail(xs)));
    const m0 = xaBeA64PeepMemInfo(i0);
    const m2 = xaBeA64PeepMemInfo(i2);
    if ((!((!(m0 === null)) &&
      (!(m2 === null)) &&
      al_eq(nth(0n, m0), sym("x")) &&
      al_eq(nth(0n, m2), sym("x")) &&
      al_truthy(nth(1n, m0)) &&
      al_truthy(nth(1n, m2)) &&
      (nth(3n, m0) === nth(3n, m2))))) {
      return null;
    } else {
      const r0 = nth(2n, m0);
      const r2 = nth(2n, m2);
      const b = nth(3n, m0);
      const o0 = nth(4n, m0);
      const o2 = nth(4n, m2);
      const fwd = al_bool((o2 === al_wrap((o0 + 8n))));
      const rev = (al_bool((!al_truthy(fwd))) && al_bool((o0 === al_wrap((o2 + 8n)))));
      const lo = (al_truthy(fwd) ? o0 : o2);
      const okAl = (al_truthy((al_truthy(fwd) ? fwd : rev)) ? al_bool(((lo & 7n) === 0n)) : null);
      const q = (al_truthy(okAl) ? al_div(lo, 8n) : 999n);
      const midOk = (
        al_truthy(okAl)
          ? (
            (q >= -64n)
              ? (
                (q <= 63n)
                  ? (
                    ((!al_truthy(fpOnly)) || (b === 29n))
                      ? (
                        (!(r0 === r2))
                          ? (
                            (r0 < 29n)
                              ? (
                                (r2 < 29n)
                                  ? (
                                    (b < 30n)
                                      ? (
                                        (!(b === 16n))
                                          ? (
                                            (!(b === 17n))
                                              ? (
                                                (!(r0 === b))
                                                  ? (
                                                    (!(r2 === b))
                                                      ? al_or(
                                                        xaBeA64PeepPureRegMidP(i1),
                                                        () => (
                                                          (b === 29n)
                                                            ? (
                                                              (lo >= safeMin)
                                                                ? (
                                                                  (lo < -16n)
                                                                    ? (
                                                                      al_truthy((() => {
                                                                        switch (head(i1)) {
                                                                          case sym("str-x"):
                                                                          case sym("stur-x"):
                                                                          case sym("str-w"):
                                                                          case sym("stur-w"):
                                                                          case sym("str-h"):
                                                                          case sym("stur-h"):
                                                                          case sym("str-b"):
                                                                          case sym("stur-b"):
                                                                          {
                                                                            return true;
                                                                          }
                                                                          default:
                                                                          {
                                                                            return null;
                                                                          }
                                                                        }
                                                                      })())
                                                                        ? (
                                                                          al_bool((nth(2n, i1) < 29n)) &&
                                                                          (al_bool((!(nth(2n, i1) === 16n))) && al_bool((!(nth(2n, i1) === 17n))))
                                                                        )
                                                                        : null
                                                                    )
                                                                    : null
                                                                )
                                                                : null
                                                            )
                                                            : null
                                                        )
                                                      )
                                                      : null
                                                  )
                                                  : null
                                              )
                                              : null
                                          )
                                          : null
                                      )
                                      : null
                                  )
                                  : null
                              )
                              : null
                          )
                          : null
                      )
                      : null
                  )
                  : null
              )
              : null
          )
          : null
      );
      if ((!al_truthy(midOk))) {
        return null;
      } else {
        const ud = xaBeA64PeepLiveUd(i1, 0n, 0n, null);
        if ((ud === 536870911n)) {
          return null;
        } else {
          const u = (ud & 536870911n);
          const df0 = (ud >> 29n);
          const df = (
            (al_eq(head(i1), sym("movk")) && (nth(1n, i1) < 29n))
              ? (df0 | al_wrap((1n << (nth(1n, i1) & 63n))))
              : df0
          );
          if ((((u & al_wrap((1n << (r2 & 63n)))) === 0n) &&
            ((df & al_wrap((1n << (r2 & 63n)))) === 0n) &&
            ((df & al_wrap((1n << (b & 63n)))) === 0n))) {
            const rlo = (al_truthy(fwd) ? r0 : r2);
            const rhi = (al_truthy(fwd) ? r2 : r0);
            return cons(tail_2, [[sym("ldp-off"), rlo, rhi, b, q], i1]);
          } else {
            return null;
          }
        }
      }
    }
  }
}

/** Scan up to `rem` straight-line prologue ops for an overwriting `(stur-x/str-x rNew 29 o1|o2)` after `(stp-off rA rB 29 q)`. */
// local
function xaBeA64DfpScan(xs: unknown, o1: unknown, o2: unknown, wmask: unknown, seen: unknown, rem: unknown, prev: unknown): unknown {
  if (((xs === null) || (rem <= 0n))) {
    return null;
  } else {
    const ins = head(xs);
    const op = head(ins);
    if (((al_eq(op, sym("stur-x")) || al_eq(op, sym("str-x"))) && al_equal(nth(2n, ins), 29n))) {
      const rv = nth(1n, ins);
      const off = nth(3n, ins);
      if ((!((off & 7n) === 0n))) {
        return null;
      } else if ((((off === o1) || (off === o2)) &&
        ((seen.get(off) ?? null) === null) &&
        (rv < 29n) &&
        (!(rv === 16n)) &&
        (!(rv === 17n)) &&
        ((wmask & al_wrap((1n << (rv & 63n)))) === 0n))) {
        return [off, rv, xaRevPrepend(prev, tail(xs))];
      } else {
        return xaBeA64DfpScan(tail(xs), o1, o2, wmask, mapPut(seen, off, true), al_wrap((rem - 1n)), cons(ins, prev));
      }
    } else if ((al_eq(op, sym("stp-off")) && al_equal(nth(3n, ins), 29n))) {
      const s1 = al_wrap((nth(4n, ins) * 8n));
      return xaBeA64DfpScan(tail(xs), o1, o2, wmask, mapPut(mapPut(seen, s1, true), al_wrap((s1 + 8n)), true), al_wrap((rem - 1n)), cons(ins, prev));
    } else if ((al_eq(op, sym("mov-rr")) && (nth(1n, ins) < 29n) && (nth(2n, ins) < 31n))) {
      return xaBeA64DfpScan(tail(xs), o1, o2, (wmask | al_wrap((1n << (nth(1n, ins) & 63n)))), seen, al_wrap((rem - 1n)), cons(ins, prev));
    } else {
      return null;
    }
  }
}

/**
 * Fold dead prologue `nil`-slot stores strictly within the initial frame setup (after `stp-pre 29 30 31 -2; mov-rr 29 31`,
 * stopping permanently at the first call/branch/label so post-call `[A-CSP]` GC-slot nil scrubs are NEVER altered).
 */
// local
function xaBeA64DfpLoop(xs: unknown, safeMin: unknown, mode: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else if ((mode === 2n)) {
    return xaRevPrepend(acc, xs);
  } else {
    const ins = head(xs);
    const op = head(ins);
    if ((mode === 0n)) {
      if ((al_eq(op, sym("stp-pre")) &&
        al_equal(nth(1n, ins), 29n) &&
        al_equal(nth(2n, ins), 30n) &&
        al_equal(nth(3n, ins), 31n) &&
        pairp(tail(xs)) &&
        al_equal(head(tail(xs)), [sym("mov-rr"), 29n, 31n]))) {
        return xaBeA64DfpLoop(tail(tail(xs)), safeMin, 1n, cons(head(tail(xs)), cons(ins, acc)));
      } else {
        return xaBeA64DfpLoop(tail(xs), safeMin, 0n, cons(ins, acc));
      }
    } else if (al_truthy((() => {
      switch (op) {
        case sym("bl"):
        case sym("blr"):
        case sym("svc"):
        case sym("lbl"):
        case sym("b"):
        case sym("b-far"):
        case sym("bcond"):
        case sym("bcond-far"):
        case sym("cbz"):
        case sym("cbnz"):
        case sym("tbz"):
        case sym("tbnz"):
        case sym("br"):
        case sym("ret"):
        case sym("brk"):
        {
          return true;
        }
        default:
        {
          return null;
        }
      }
    })())) {
      return xaRevPrepend(acc, xs);
    } else if ((al_eq(op, sym("stp-off")) && al_equal(nth(3n, ins), 29n))) {
      const ra = nth(1n, ins);
      const rb = nth(2n, ins);
      const q = nth(4n, ins);
      const o1 = al_wrap((q * 8n));
      const o2 = al_wrap((o1 + 8n));
      const c1 = (al_bool((ra === 16n)) && (al_bool((o1 >= safeMin)) && al_bool((o1 < -16n))));
      const c2 = (al_bool((rb === 16n)) && (al_bool((o2 >= safeMin)) && al_bool((o2 < -16n))));
      if ((!(al_truthy(c1) || al_truthy(c2)))) {
        return xaBeA64DfpLoop(tail(xs), safeMin, 1n, cons(ins, acc));
      } else {
        const m = xaBeA64DfpScan(tail(xs), (al_truthy(c1) ? o1 : 999999n), (al_truthy(c2) ? o2 : 999999n), 0n, new Map(), 10n, null);
        if ((m === null)) {
          return xaBeA64DfpLoop(tail(xs), safeMin, 1n, cons(ins, acc));
        } else {
          const mo = nth(0n, m);
          const rv = nth(1n, m);
          const nins = [sym("stp-off"), ((mo === o1) ? rv : ra), ((mo === o2) ? rv : rb), 29n, q];
          return xaBeA64DfpLoop(cons(nins, nth(2n, m)), safeMin, 1n, acc);
        }
      }
    } else {
      return xaBeA64DfpLoop(tail(xs), safeMin, 1n, cons(ins, acc));
    }
  }
}

/** Run entry-prologue-only dead private frame-slot `nil`-store folding when `safe-min < -16` (preserves all post-call `[A-CSP]` scrubs). */
export function xaBeA64PpFoldDeadFpSt(xs: unknown, safeMin: unknown): unknown {
  if ((safeMin >= -16n)) {
    return xs;
  } else {
    return xaBeA64DfpLoop(xs, safeMin, 0n, null);
  }
}

/** Build `lbl -> list-of-jump-indices` map across IR vector `v[0..n)`. */
export function xaBeA64CdJsrc(v: unknown, i: unknown, n: unknown, m: unknown): unknown {
  if ((i >= n)) {
    return m;
  } else {
    const tgt = xaBeA64LhJmpTgt(al_vec_ref(v, i));
    return xaBeA64CdJsrc(v, al_wrap((i + 1n)), n, ((tgt === null) ? m : mapPut(m, tgt, cons(i, (m.has(tgt) ? (m.get(tgt) ?? null) : null)))));
  }
}

/** True when instruction `ins` is a pure non-call, non-store op allowed inside a cold negative-index adjustment block. */
// local
function xaBeA64CdOpOkP(ins: unknown): unknown {
  switch (head(ins)) {
    case sym("add-r"):
    case sym("sub-r"):
    case sym("add-i"):
    case sym("sub-i"):
    case sym("cmp-r"):
    case sym("cmp-i"):
    case sym("cmn-i"):
    case sym("mov-rr"):
    case sym("ubfm"):
    case sym("sbfm"):
    case sym("and-bm"):
    case sym("and-bm0"):
    case sym("orr-bm"):
    case sym("orr-bm0"):
    case sym("movz"):
    case sym("movn"):
    {
      return true;
    }
    default:
    {
      return null;
    }
  }
}

/** True when instruction `ins` is an unconditional terminator preventing fallthrough into the following label. */
// local
function xaBeA64CdUncondP(ins: unknown): unknown {
  switch (head(ins)) {
    case sym("b"):
    case sym("b-far"):
    case sym("ret"):
    case sym("br"):
    case sym("brk"):
    {
      return true;
    }
    default:
    {
      return null;
    }
  }
}

/** Walk backward from `k` (up to `rem` steps) to find the opening `(lbl clbl)` of a pure cold side-block, accumulating `(use . def)`. */
// local
function xaBeA64CdScanBack(v: unknown, k: unknown, rem: unknown, uM: unknown, dM: unknown): unknown {
  if (((k < 0n) || (rem <= 0n))) {
    return null;
  } else if (al_eq(head(al_vec_ref(v, k)), sym("lbl"))) {
    if (((k > 0n) && al_truthy(xaBeA64CdUncondP(al_vec_ref(v, al_wrap((k - 1n))))))) {
      return [head(tail(al_vec_ref(v, k))), uM, dM];
    } else {
      return null;
    }
  } else if (al_truthy(xaBeA64CdOpOkP(al_vec_ref(v, k)))) {
    const ud = xaBeA64PeepLiveUd(al_vec_ref(v, k), 0n, 0n, null);
    if ((ud === 536870911n)) {
      return null;
    } else {
      return xaBeA64CdScanBack(v, al_wrap((k - 1n)), al_wrap((rem - 1n)), (uM | (ud & 536870911n)), (dM | (ud >> 29n)));
    }
  } else {
    return null;
  }
}

/**
 * Verify external jump `j` targeting `ret-pos` in `[in-s..in-e]` is a single-entry pure cold diamond entered strictly
 * from `[in-s..src-hi]`. Returns `(list use-m def-m ft-tgt)` or nil.
 */
export function xaBeA64ColdDiamInfo(v: unknown, j: unknown, n: unknown, inS: unknown, srcHi: unknown, jcnt: unknown, jsrc: unknown): unknown {
  const jins = al_vec_ref(v, j);
  const jud = xaBeA64PeepLiveUd(jins, 0n, 0n, null);
  const sb = (
    (jud === 536870911n)
      ? null
      : xaBeA64CdScanBack(v, al_wrap((j - 1n)), 8n, (jud & 536870911n), (jud >> 29n))
  );
  if ((sb === null)) {
    return null;
  } else {
    const clbl = nth(0n, sb);
    const srcs = (jsrc.has(clbl) ? (jsrc.get(clbl) ?? null) : null);
    if ((!(jcnt.has(clbl) &&
      ((jcnt.get(clbl) ?? null) === 1n) &&
      pairp(srcs) &&
      (tail(srcs) === null) &&
      (head(srcs) >= inS) &&
      (head(srcs) <= srcHi)))) {
      return null;
    } else {
      const jop = head(jins);
      if (al_eq(jop, sym("b"))) {
        return [nth(1n, sb), nth(2n, sb), null];
      } else if (((al_wrap((j + 1n)) < n) && al_eq(head(al_vec_ref(v, al_wrap((j + 1n)))), sym("b")))) {
        return [nth(1n, sb), nth(2n, sb), head(tail(al_vec_ref(v, al_wrap((j + 1n)))))];
      } else if (((al_wrap((j + 2n)) < n) &&
        al_eq(head(al_vec_ref(v, al_wrap((j + 1n)))), sym("bl")) &&
        al_truthy(xaBeA64CompactExitTrapP(head(tail(al_vec_ref(v, al_wrap((j + 1n))))))) &&
        al_eq(head(al_vec_ref(v, al_wrap((j + 2n)))), sym("brk")))) {
        return [nth(1n, sb), nth(2n, sb), null];
      } else {
        return null;
      }
    }
  }
}

/**
 * Verify every jump in `js` targeting a label inside `[in-s..in-e]` is either internal or a valid pure cold diamond.
 * Returns `(list extra-use extra-def extra-ex-m)` or nil.
 */
export function xaBeA64CdCheckJumps(v: unknown, js: unknown, n: unknown, inS: unknown, inE: unknown, srcHi: unknown, jcnt: unknown, jsrc: unknown, lblM: unknown, linM: unknown, eu: unknown, ed: unknown, ex: unknown): unknown {
  if ((js === null)) {
    return [eu, ed, ex];
  } else {
    const j = head(js);
    if (((j >= inS) && (j <= inE))) {
      return xaBeA64CdCheckJumps(v, tail(js), n, inS, inE, srcHi, jcnt, jsrc, lblM, linM, eu, ed, ex);
    } else {
      const ci = xaBeA64ColdDiamInfo(v, j, n, inS, srcHi, jcnt, jsrc);
      if ((ci === null)) {
        return null;
      } else {
        const et = nth(2n, ci);
        return xaBeA64CdCheckJumps(v, tail(js), n, inS, inE, srcHi, jcnt, jsrc, lblM, linM, (eu | nth(0n, ci)), (ed | nth(1n, ci)), ((et === null) ? ex : (ex | xaBeA64LhLiveAt(et, lblM, linM))));
      }
    }
  }
}

/** Verify every label in `llist` inside `[h..be]` receives jumps ONLY from `[h..be]` or valid pure cold diamonds. */
export function xaBeA64LhCheckEntries(v: unknown, llist: unknown, n: unknown, h: unknown, be: unknown, jcnt: unknown, jsrc: unknown, lblM: unknown, linM: unknown, eu: unknown, ed: unknown, ex: unknown): unknown {
  if ((llist === null)) {
    return [eu, ed, ex];
  } else {
    const l = head(llist);
    const js = (jsrc.has(l) ? (jsrc.get(l) ?? null) : null);
    const r = xaBeA64CdCheckJumps(v, js, n, h, be, be, jcnt, jsrc, lblM, linM, eu, ed, ex);
    if ((r === null)) {
      return null;
    } else {
      return xaBeA64LhCheckEntries(v, tail(llist), n, h, be, jcnt, jsrc, lblM, linM, nth(0n, r), nth(1n, r), nth(2n, r));
    }
  }
}

/** True when instruction `ins` terminates a call-free segment (allows `lbl` when verified as a cold diamond). */
// local
function xaBeA64SbBarrierP(ins: unknown): unknown {
  switch (head(ins)) {
    case sym("bl"):
    case sym("blr"):
    case sym("svc"):
    case sym("b"):
    case sym("b-far"):
    case sym("br"):
    case sym("ret"):
    case sym("brk"):
    case sym("stp-pre"):
    case sym("ldp-post"):
    case sym("adr-lbl"):
    case sym("adr-lbl-add"):
    case sym("adr-ldr-x"):
    case sym("adr-str-x"):
    {
      return true;
    }
    default:
    {
      return null;
    }
  }
}

/**
 * Compute OR of all `use|def` GPR masks and non-diamond conditional-branch target live-in masks across `v[i..end]`,
 * including cold-diamond `use|def|exit` masks for any verified cold-diamond `(lbl ...)` inside `[i..end]`.
 */
// local
function xaBeA64SbBusy(v: unknown, i: unknown, end: unknown, n: unknown, segS: unknown, jcnt: unknown, jsrc: unknown, lblM: unknown, linM: unknown, mask: unknown): unknown {
  if ((i > end)) {
    return mask;
  } else {
    const ins = al_vec_ref(v, i);
    if (al_eq(head(ins), sym("lbl"))) {
      const l = head(tail(ins));
      const js = (jsrc.has(l) ? (jsrc.get(l) ?? null) : null);
      const ci = xaBeA64CdCheckJumps(v, js, n, segS, end, al_wrap((i - 1n)), jcnt, jsrc, lblM, linM, 0n, 0n, 0n);
      if ((ci === null)) {
        return 536870911n;
      } else {
        return xaBeA64SbBusy(v, al_wrap((i + 1n)), end, n, segS, jcnt, jsrc, lblM, linM, (mask | (nth(0n, ci) | (nth(1n, ci) | nth(2n, ci)))));
      }
    } else {
      const ud = xaBeA64PeepLiveUd(ins, 0n, 0n, null);
      if ((ud === 536870911n)) {
        return 536870911n;
      } else {
        const u = (ud & 536870911n);
        const d0 = (ud >> 29n);
        const d = (
          (al_eq(head(ins), sym("movk")) && (nth(1n, ins) < 29n))
            ? (d0 | al_wrap((1n << (nth(1n, ins) & 63n))))
            : d0
        );
        const tgt = xaBeA64LhJmpTgt(ins);
        const tm = ((tgt === null) ? 0n : xaBeA64LhLiveAt(tgt, lblM, linM));
        return xaBeA64SbBusy(v, al_wrap((i + 1n)), end, n, segS, jcnt, jsrc, lblM, linM, (mask | (u | (d | tm))));
      }
    }
  }
}

/** True when `base` is never written anywhere in `v[i..end]` or in any cold diamond re-entering `v[i..end]`. */
// local
function xaBeA64SbBaseInvP(v: unknown, i: unknown, end: unknown, n: unknown, segS: unknown, jcnt: unknown, jsrc: unknown, lblM: unknown, linM: unknown, base: unknown): unknown {
  if ((i > end)) {
    return true;
  } else {
    const ins = al_vec_ref(v, i);
    if (al_eq(head(ins), sym("lbl"))) {
      const l = head(tail(ins));
      const js = (jsrc.has(l) ? (jsrc.get(l) ?? null) : null);
      const ci = xaBeA64CdCheckJumps(v, js, n, segS, end, al_wrap((i - 1n)), jcnt, jsrc, lblM, linM, 0n, 0n, 0n);
      if (((ci === null) || (!((nth(1n, ci) & al_wrap((1n << (base & 63n)))) === 0n)))) {
        return null;
      } else {
        return xaBeA64SbBaseInvP(v, al_wrap((i + 1n)), end, n, segS, jcnt, jsrc, lblM, linM, base);
      }
    } else {
      const ud = xaBeA64PeepLiveUd(ins, 0n, 0n, null);
      if ((ud === 536870911n)) {
        return null;
      } else {
        const d0 = (ud >> 29n);
        const d = (
          (al_eq(head(ins), sym("movk")) && (nth(1n, ins) < 29n))
            ? (d0 | al_wrap((1n << (nth(1n, ins) & 63n))))
            : d0
        );
        if ((!((d & al_wrap((1n << (base & 63n)))) === 0n))) {
          return null;
        } else {
          return xaBeA64SbBaseInvP(v, al_wrap((i + 1n)), end, n, segS, jcnt, jsrc, lblM, linM, base);
        }
      }
    }
  }
}

/** Flush active runs matching `def-m` (`def-m < 0` flushes all) into `done` when they have `>= 2` positions. */
// local
function xaBeA64SbFlush(ks: unknown, defM: unknown, active: unknown, done: unknown): unknown {
  if ((ks === null)) {
    return cons(active, done);
  } else {
    const k = head(ks);
    const ent = (active.get(k) ?? null);
    const base = head(ent);
    const ps = tail(ent);
    const hit = (al_bool((defM < 0n)) || al_bool((!((defM & al_wrap((1n << (base & 63n)))) === 0n))));
    if ((!al_truthy(hit))) {
      return xaBeA64SbFlush(tail(ks), defM, active, done);
    } else {
      const done1 = ((pairp(ps) && pairp(tail(ps))) ? cons(cons(base, reverse(ps)), done) : done);
      return xaBeA64SbFlush(tail(ks), defM, mapDel(active, k), done1);
    }
  }
}

/** Scan segment `v[i..end]` collecting candidate `(op base disp)` runs `(base . asc-pos-list)`, breaking on base writes. */
// local
function xaBeA64SbCollect(v: unknown, i: unknown, end: unknown, n: unknown, lblM: unknown, linM: unknown, callUseM: unknown, singleRetP: unknown, rawMvP: unknown, active: unknown, done: unknown): unknown {
  if ((i > end)) {
    return tail(xaBeA64SbFlush(mapKeys(active), -1n, active, done));
  } else {
    const ins = al_vec_ref(v, i);
    const op = head(ins);
    const ud = xaBeA64PeepLiveUd(ins, 0n, 0n, null);
    const d0 = ((ud === 536870911n) ? 536870911n : (ud >> 29n));
    const d = (
      ((!(ud === 536870911n)) && al_eq(op, sym("movk")) && (nth(1n, ins) < 29n))
        ? (d0 | al_wrap((1n << (nth(1n, ins) & 63n))))
        : d0
    );
    const hit = (
      (al_eq(op, sym("add-i")) || al_eq(op, sym("sub-i")))
        ? (
          al_equal(nth(1n, ins), 16n)
            ? (
              (nth(2n, ins) < 29n)
                ? (
                  (!(nth(2n, ins) === 16n))
                    ? (
                      (!(nth(2n, ins) === 17n))
                        ? (
                          (i < end)
                            ? (() => {
                              const nx = al_vec_ref(v, al_wrap((i + 1n)));
                              return (
                                al_truthy(xaBeA64LhRegoffOpP(head(nx)))
                                  ? (
                                    al_equal(nth(2n, nx), 16n)
                                      ? (
                                        (!(al_equal(nth(3n, nx), 16n)))
                                          ? (
                                            ((!al_truthy(xaBeA64LhRegoffStP(head(nx)))) || (!(al_equal(nth(1n, nx), 16n))))
                                              ? al_or(
                                                (
                                                  al_truthy((() => {
                                                    switch (head(nx)) {
                                                      case sym("ldr-rx"):
                                                      case sym("ldr-rw"):
                                                      case sym("ldrsw-rx"):
                                                      case sym("ldr-rh"):
                                                      case sym("ldrsh-rx"):
                                                      case sym("ldr-rb"):
                                                      case sym("ldrsb-rx"):
                                                      {
                                                        return true;
                                                      }
                                                      default:
                                                      {
                                                        return null;
                                                      }
                                                    }
                                                  })())
                                                    ? al_equal(nth(1n, nx), 16n)
                                                    : null
                                                ),
                                                () => (() => {
                                                  const p2 = al_wrap((i + 2n));
                                                  const e2 = ((al_wrap((p2 + 130n)) < n) ? al_wrap((p2 + 130n)) : n);
                                                  return xaBeA64PpDeadAfterP(
                                                    16n,
                                                    xaAirOptLvVecToList(v, p2, e2, null),
                                                    lblM,
                                                    linM,
                                                    callUseM,
                                                    singleRetP,
                                                    singleRetP,
                                                    rawMvP,
                                                    128n
                                                  );
                                                })()
                                              )
                                              : null
                                          )
                                          : null
                                      )
                                      : null
                                  )
                                  : null
                              );
                            })()
                            : null
                        )
                        : null
                    )
                    : null
                )
                : null
            )
            : null
        )
        : null
    );
    if (al_truthy(hit)) {
      const base = nth(2n, ins);
      const disp = nth(3n, ins);
      const k = ((al_eq(op, sym("add-i")) ? "+" : "-") + (al_str(base) + (":" + al_str(disp))));
      const prev = (active.get(k) ?? null);
      const ps1 = cons(i, ((prev === null) ? null : tail(prev)));
      const nx = al_vec_ref(v, al_wrap((i + 1n)));
      const nxUd = xaBeA64PeepLiveUd(nx, 0n, 0n, null);
      const nxD = ((nxUd === 536870911n) ? 536870911n : (nxUd >> 29n));
      const a1 = mapPut(active, k, cons(base, ps1));
      const fl = xaBeA64SbFlush(mapKeys(a1), nxD, a1, done);
      return xaBeA64SbCollect(v, al_wrap((i + 2n)), end, n, lblM, linM, callUseM, singleRetP, rawMvP, head(fl), tail(fl));
    } else {
      const fl = ((d === 0n) ? cons(active, done) : xaBeA64SbFlush(mapKeys(active), d, active, done));
      return xaBeA64SbCollect(v, al_wrap((i + 1n)), end, n, lblM, linM, callUseM, singleRetP, rawMvP, head(fl), tail(fl));
    }
  }
}

/** Find first caller-saved GPR `r in [0..15]` not in `busy-m` and proven dead after non-empty `tail`. */
// local
function xaBeA64SbFindFree(r: unknown, busyM: unknown, tail_2: unknown, lblM: unknown, linM: unknown, callUseM: unknown, singleRetP: unknown, rawMvP: unknown): unknown {
  if (((r >= 16n) || (tail_2 === null))) {
    return -1n;
  } else if ((((busyM & al_wrap((1n << (r & 63n)))) === 0n) &&
    al_truthy(xaBeA64PpDeadAfterP(r, tail_2, lblM, linM, callUseM, singleRetP, singleRetP, rawMvP, 32n)))) {
    return r;
  } else {
    return xaBeA64SbFindFree(al_wrap((r + 1n)), busyM, tail_2, lblM, linM, callUseM, singleRetP, rawMvP);
  }
}

/** Assign free caller-saved GPRs `x0..x15` to collected segment runs, returning `(list first-m drop-m seg-used)`. */
// local
function xaBeA64SbAssign(runs: unknown, v: unknown, n: unknown, segS: unknown, jcnt: unknown, jsrc: unknown, lblM: unknown, linM: unknown, callUseM: unknown, singleRetP: unknown, rawMvP: unknown, segUsed: unknown, firstM: unknown, dropM: unknown): unknown {
  if ((runs === null)) {
    return [firstM, dropM, segUsed];
  } else {
    const run = head(runs);
    const base = head(run);
    const ps = tail(run);
    const p0 = head(ps);
    const pl = xaWordZivLast(ps);
    if ((!(al_truthy(xaBeA64SbBaseInvP(v, p0, pl, n, p0, jcnt, jsrc, lblM, linM, base))))) {
      return xaBeA64SbAssign(tail(runs), v, n, segS, jcnt, jsrc, lblM, linM, callUseM, singleRetP, rawMvP, segUsed, firstM, dropM);
    } else {
      const busy = (segUsed | xaBeA64SbBusy(v, p0, al_wrap((pl + 1n)), n, p0, jcnt, jsrc, lblM, linM, 0n));
      const p2 = al_wrap((pl + 2n));
      const e2 = ((al_wrap((p2 + 36n)) < n) ? al_wrap((p2 + 36n)) : n);
      const tail_2 = ((p2 < n) ? xaAirOptLvVecToList(v, p2, e2, null) : null);
      const xt = xaBeA64SbFindFree(0n, busy, tail_2, lblM, linM, callUseM, singleRetP, rawMvP);
      if ((xt < 0n)) {
        return xaBeA64SbAssign(tail(runs), v, n, segS, jcnt, jsrc, lblM, linM, callUseM, singleRetP, rawMvP, segUsed, firstM, dropM);
      } else {
        return xaBeA64SbAssign(tail(runs), v, n, segS, jcnt, jsrc, lblM, linM, callUseM, singleRetP, rawMvP, (segUsed | al_wrap((1n << (xt & 63n)))), mapPut(firstM, p0, xt), xaAirSroaCloAliasPs(tail(ps), xt, dropM));
      }
    }
  }
}

/** Find end index of the maximal barrier-free segment starting at `seg-s`, crossing only unreferenced or cold-diamond labels. */
// local
function xaBeA64SbSegEnd(v: unknown, i: unknown, segS: unknown, n: unknown, jcnt: unknown, jsrc: unknown, lblM: unknown, linM: unknown): unknown {
  if ((i >= n)) {
    return al_wrap((i - 1n));
  } else if (al_truthy(xaBeA64SbBarrierP(al_vec_ref(v, i)))) {
    return al_wrap((i - 1n));
  } else if (((i > segS) && al_eq(head(al_vec_ref(v, i)), sym("lbl")))) {
    const l = head(tail(al_vec_ref(v, i)));
    const js = (jsrc.has(l) ? (jsrc.get(l) ?? null) : null);
    if (((js === null) ||
      (!(xaBeA64CdCheckJumps(v, js, n, segS, al_wrap((i - 1n)), al_wrap((i - 1n)), jcnt, jsrc, lblM, linM, 0n, 0n, 0n) === null)))) {
      return xaBeA64SbSegEnd(v, al_wrap((i + 1n)), segS, n, jcnt, jsrc, lblM, linM);
    } else {
      return al_wrap((i - 1n));
    }
  } else {
    return xaBeA64SbSegEnd(v, al_wrap((i + 1n)), segS, n, jcnt, jsrc, lblM, linM);
  }
}

/** Walk all call-free segments of `v[0..n)` (crossing verified cold negative-index diamonds) collecting `(first-m . drop-m)`. */
// local
function xaBeA64SbWalk(v: unknown, i: unknown, n: unknown, jcnt: unknown, jsrc: unknown, lblM: unknown, linM: unknown, callUseM: unknown, singleRetP: unknown, rawMvP: unknown, firstM: unknown, dropM: unknown): unknown {
  if ((i >= n)) {
    return cons(firstM, dropM);
  } else if (al_truthy(xaBeA64SbBarrierP(al_vec_ref(v, i)))) {
    return xaBeA64SbWalk(v, al_wrap((i + 1n)), n, jcnt, jsrc, lblM, linM, callUseM, singleRetP, rawMvP, firstM, dropM);
  } else {
    const e = xaBeA64SbSegEnd(v, i, i, n, jcnt, jsrc, lblM, linM);
    if ((al_wrap((e - i)) < 3n)) {
      return xaBeA64SbWalk(v, al_wrap((e + 1n)), n, jcnt, jsrc, lblM, linM, callUseM, singleRetP, rawMvP, firstM, dropM);
    } else {
      const runs = xaBeA64SbCollect(v, i, e, n, lblM, linM, callUseM, singleRetP, rawMvP, new Map(), null);
      if ((runs === null)) {
        return xaBeA64SbWalk(v, al_wrap((e + 1n)), n, jcnt, jsrc, lblM, linM, callUseM, singleRetP, rawMvP, firstM, dropM);
      } else {
        const as = xaBeA64SbAssign(runs, v, n, i, jcnt, jsrc, lblM, linM, callUseM, singleRetP, rawMvP, 0n, firstM, dropM);
        return xaBeA64SbWalk(v, al_wrap((e + 1n)), n, jcnt, jsrc, lblM, linM, callUseM, singleRetP, rawMvP, nth(0n, as), nth(1n, as));
      }
    }
  }
}

/** Emit rewritten IR from `v[0..n)` using `(first-m, drop-m)`. */
// local
function xaBeA64SbEmit(v: unknown, i: unknown, n: unknown, firstM: unknown, dropM: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return reverse(acc);
  } else {
    const ins = al_vec_ref(v, i);
    if ((firstM.has(i) && (al_wrap((i + 1n)) < n))) {
      const xt = (firstM.get(i) ?? null);
      const nx = al_vec_ref(v, al_wrap((i + 1n)));
      return xaBeA64SbEmit(v, al_wrap((i + 2n)), n, firstM, dropM, cons(
        [head(nx), nth(1n, nx), xt, nth(3n, nx), nth(4n, nx)],
        cons([head(ins), xt, nth(2n, ins), nth(3n, ins)], acc)
      ));
    } else if ((dropM.has(i) && (al_wrap((i + 1n)) < n))) {
      const xt = (dropM.get(i) ?? null);
      const nx = al_vec_ref(v, al_wrap((i + 1n)));
      return xaBeA64SbEmit(v, al_wrap((i + 2n)), n, firstM, dropM, cons([head(nx), nth(1n, nx), xt, nth(3n, nx), nth(4n, nx)], acc));
    } else {
      return xaBeA64SbEmit(v, al_wrap((i + 1n)), n, firstM, dropM, cons(ins, acc));
    }
  }
}

/** Intra-segment call-free base-offset hoisting across verified cold negative-index diamonds (100% veneer-safe & GC-safe). */
export function xaBeA64PpHoistSegBase(ir: unknown, lblM: unknown, linM: unknown, callUseM: unknown, singleRetP: unknown, rawMvP: unknown): unknown {
  const v = xaAirListToVec(ir);
  const n = al_len(v);
  if ((n < 6n)) {
    return ir;
  } else {
    const ix = xaBeA64LhIndexPub(v, 0n, n, new Map(), new Map());
    const jsrc = xaBeA64CdJsrc(v, 0n, n, new Map());
    const rw = xaBeA64SbWalk(v, 0n, n, tail(ix), jsrc, lblM, linM, callUseM, singleRetP, rawMvP, new Map(), new Map());
    if ((al_len(head(rw)) === 0n)) {
      return ir;
    } else {
      return xaBeA64SbEmit(v, 0n, n, head(rw), tail(rw), null);
    }
  }
}

/** Emit AArch64 VP8 32-bit big-endian bool refill (`rev w0, w0`) into MSB-aligned (x24=val, x26=bits, x23=src_p, x22=s_lim). */
// local
function xaR5aVp8Refill(minb: unknown, leof: unknown, lbl: unknown, acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = cons([sym("cmp-i"), 26n, minb], __th_1);
  const __th_3 = cons([sym("bcond"), "ge", lbl], __th_2);
  const __th_4 = cons([sym("cmp-r"), 23n, 22n], __th_3);
  const __th_5 = cons([sym("bcond"), "hi", leof], __th_4);
  const __th_6 = cons([sym("ldr-w"), 0n, 23n, 0n], __th_5);
  const __th_7 = cons([sym("raw-u32"), 1522534400n], __th_6);
  const __th_8 = cons([sym("movz"), 1n, 24n, 0n], __th_7);
  const __th_9 = cons([sym("sub-r"), 1n, 1n, 26n], __th_8);
  const __th_10 = cons([sym("lslv"), 0n, 0n, 1n], __th_9);
  const __th_11 = cons([sym("orr-r"), 24n, 24n, 0n], __th_10);
  const __th_12 = cons([sym("add-i"), 26n, 26n, 32n], __th_11);
  const __th_13 = cons([sym("add-i"), 23n, 23n, 4n], __th_12);
  return cons([sym("lbl"), lbl], __th_13);
}

/** Emit cold 2-insn refill check calling shared `.Lr5a_vd_rf32` stub (saves 40B/site on rare >1/CAT/sign paths). */
// local
function xaR5aVp8RefillC(minb: unknown, lbl: unknown, acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = cons([sym("cmp-i"), 26n, minb], __th_1);
  const __th_3 = cons([sym("bcond"), "ge", lbl], __th_2);
  const __th_4 = cons([sym("bl"), ".Lr5a_vd_rf32"], __th_3);
  return cons([sym("lbl"), lbl], __th_4);
}

/**
 * Emit single-branch ARMv8 VP8 bool bit decode using fused `subs x2, x24, x1, lsl #56` + 1-cycle `clz`.
 * Input: x0=prob (0..255); jumps to lzero on bit=0, falls through on bit=1. Clobbers x0, x1, x2.
 */
// local
function xaR5aVp8BitJ0(lzero: unknown, lone: unknown, acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = cons([sym("mul"), 0n, 0n, 25n], __th_1);
  const __th_3 = cons([sym("ubfm"), 0n, 0n, 8n, 63n], __th_2);
  const __th_4 = cons([sym("add-i"), 1n, 0n, 1n], __th_3);
  const __th_5 = cons([sym("raw-u32"), 3942769410n], __th_4);
  const __th_6 = cons([sym("bcond"), "hs", lone], __th_5);
  const __th_7 = cons([sym("raw-u32"), 1522536482n], __th_6);
  const __th_8 = cons([sym("sub-i"), 2n, 2n, 24n], __th_7);
  const __th_9 = cons([sym("lslv"), 25n, 1n, 2n], __th_8);
  const __th_10 = cons([sym("sub-i"), 25n, 25n, 1n], __th_9);
  const __th_11 = cons([sym("lslv"), 24n, 24n, 2n], __th_10);
  const __th_12 = cons([sym("sub-r"), 26n, 26n, 2n], __th_11);
  const __th_13 = cons([sym("b"), lzero], __th_12);
  const __th_14 = cons([sym("lbl"), lone], __th_13);
  const __th_15 = cons([sym("mov-rr"), 24n, 2n], __th_14);
  const __th_16 = cons([sym("sub-r"), 25n, 25n, 0n], __th_15);
  const __th_17 = cons([sym("raw-u32"), 1522537249n], __th_16);
  const __th_18 = cons([sym("sub-i"), 1n, 1n, 24n], __th_17);
  const __th_19 = cons([sym("lslv"), 25n, 25n, 1n], __th_18);
  const __th_20 = cons([sym("sub-i"), 25n, 25n, 1n], __th_19);
  const __th_21 = cons([sym("lslv"), 24n, 24n, 1n], __th_20);
  return cons([sym("sub-r"), 26n, 26n, 1n], __th_21);
}

/** Emit mirror single-branch ARMv8 VP8 bool bit decode: jumps to lone on bit=1, falls through on bit=0. Clobbers x0, x1, x2. */
// local
function xaR5aVp8BitJ1(lone: unknown, lzero: unknown, acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = cons([sym("mul"), 0n, 0n, 25n], __th_1);
  const __th_3 = cons([sym("ubfm"), 0n, 0n, 8n, 63n], __th_2);
  const __th_4 = cons([sym("add-i"), 1n, 0n, 1n], __th_3);
  const __th_5 = cons([sym("raw-u32"), 3942769410n], __th_4);
  const __th_6 = cons([sym("bcond"), "lo", lzero], __th_5);
  const __th_7 = cons([sym("mov-rr"), 24n, 2n], __th_6);
  const __th_8 = cons([sym("sub-r"), 25n, 25n, 0n], __th_7);
  const __th_9 = cons([sym("raw-u32"), 1522537249n], __th_8);
  const __th_10 = cons([sym("sub-i"), 1n, 1n, 24n], __th_9);
  const __th_11 = cons([sym("lslv"), 25n, 25n, 1n], __th_10);
  const __th_12 = cons([sym("sub-i"), 25n, 25n, 1n], __th_11);
  const __th_13 = cons([sym("lslv"), 24n, 24n, 1n], __th_12);
  const __th_14 = cons([sym("sub-r"), 26n, 26n, 1n], __th_13);
  const __th_15 = cons([sym("b"), lone], __th_14);
  const __th_16 = cons([sym("lbl"), lzero], __th_15);
  const __th_17 = cons([sym("raw-u32"), 1522536482n], __th_16);
  const __th_18 = cons([sym("sub-i"), 2n, 2n, 24n], __th_17);
  const __th_19 = cons([sym("lslv"), 25n, 1n, 2n], __th_18);
  const __th_20 = cons([sym("sub-i"), 25n, 25n, 1n], __th_19);
  const __th_21 = cons([sym("lslv"), 24n, 24n, 2n], __th_20);
  return cons([sym("sub-r"), 26n, 26n, 2n], __th_21);
}

/** Helper: save or restore consecutive GP registers r0..r1 at [sp + off] (+8 each). */
// local
function xaR5aLpf16SpRegs(op: unknown, r0: unknown, r1: unknown, off: unknown, acc: unknown): unknown {
  if ((r0 > r1)) {
    return acc;
  } else {
    return xaR5aLpf16SpRegs(op, (r0 + 1n), r1, (off + 8n), cons([op, r0, 31n, off], acc));
  }
}

/**
 * Emit AArch64 whole-row VP8 Partition 0 intra-mode bool decoder `.Lr5a_vp8_p0` (`rt_r5_vp8_lpf_hw` bits16..19 == 9).
 * Entry: x0=0x90000|(send<<20), x1=v8tab, x2=s_base, x3=p0_off. Writes meta[mb_w*20] into v8tab[1456..], atomic top commit!
 */
export function xaR5aVp8P0RowOnto(acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = cons([sym("lbl"), ".Lr5a_vp8_p0"], __th_1);
  const __th_3 = cons([sym("sub-i"), 31n, 31n, 144n], __th_2);
  const __th_4 = xaR5aLpf16SpRegs(sym("str-x"), 19n, 27n, 64n, __th_3);
  const __th_5 = cons([sym("mov-rr"), 19n, 1n], __th_4);
  const __th_6 = cons([sym("add-r"), 20n, 1n, 3n], __th_5);
  const __th_7 = cons([sym("str-x"), 2n, 31n, 0n], __th_6);
  const __th_8 = cons([sym("ubfm"), 0n, 0n, 20n, 63n], __th_7);
  const __th_9 = cons([sym("add-r"), 22n, 2n, 0n], __th_8);
  const __th_10 = cons([sym("sub-i"), 22n, 22n, 4n], __th_9);
  const __th_11 = cons([sym("ldr-x"), 23n, 20n, 0n], __th_10);
  const __th_12 = cons([sym("add-r"), 23n, 23n, 2n], __th_11);
  const __th_13 = cons([sym("ldr-x"), 24n, 20n, 8n], __th_12);
  const __th_14 = cons([sym("ldr-x"), 25n, 20n, 16n], __th_13);
  const __th_15 = cons([sym("sub-i"), 25n, 25n, 1n], __th_14);
  const __th_16 = cons([sym("ldr-x"), 26n, 20n, 24n], __th_15);
  const __th_17 = cons([sym("movn"), 1n, 6n, 0n], __th_16);
  const __th_18 = cons([sym("cmp-r"), 26n, 1n], __th_17);
  const __th_19 = cons([sym("bcond"), "ge", ".Lr5ap_shi"], __th_18);
  const __th_20 = cons([sym("movz"), 24n, 0n, 0n], __th_19);
  const __th_21 = cons([sym("b"), ".Lr5ap_shd"], __th_20);
  const __th_22 = cons([sym("lbl"), ".Lr5ap_shi"], __th_21);
  const __th_23 = cons([sym("movz"), 1n, 56n, 0n], __th_22);
  const __th_24 = cons([sym("sub-r"), 1n, 1n, 26n], __th_23);
  const __th_25 = cons([sym("lslv"), 24n, 24n, 1n], __th_24);
  const __th_26 = cons([sym("lbl"), ".Lr5ap_shd"], __th_25);
  const __th_27 = cons([sym("str-x"), 23n, 31n, 24n], __th_26);
  const __th_28 = cons([sym("str-x"), 24n, 31n, 32n], __th_27);
  const __th_29 = cons([sym("str-x"), 25n, 31n, 40n], __th_28);
  const __th_30 = cons([sym("str-x"), 26n, 31n, 48n], __th_29);
  const __th_31 = cons([sym("ldr-x"), 27n, 20n, 32n], __th_30);
  const __th_32 = cons([sym("ldr-x"), 0n, 20n, 40n], __th_31);
  const __th_33 = cons([sym("str-x"), 0n, 31n, 8n], __th_32);
  const __th_34 = cons([sym("str-w"), 31n, 31n, 60n], __th_33);
  const __th_35 = cons([sym("str-x"), 31n, 31n, 16n], __th_34);
  const __th_36 = cons([sym("add-i"), 21n, 19n, 1456n], __th_35);
  const __th_37 = cons([sym("lbl"), ".Lr5ap_mlp"], __th_36);
  const __th_38 = cons([sym("ldr-x"), 0n, 31n, 16n], __th_37);
  const __th_39 = cons([sym("ldr-x"), 1n, 31n, 8n], __th_38);
  const __th_40 = cons([sym("cmp-r"), 0n, 1n], __th_39);
  const __th_41 = cons([sym("bcond"), "hs", ".Lr5ap_ok"], __th_40);
  const __th_42 = cons([sym("add-i"), 6n, 20n, 984n], __th_41);
  const __th_43 = cons([sym("ldr-rw"), 7n, 6n, 0n, 1n], __th_42);
  const __th_44 = cons([sym("str-w"), 7n, 31n, 56n], __th_43);
  const __th_45 = xaR5aVp8Refill(21n, ".Lr5ap_eof", ".Lr5ap_rfa", __th_44);
  const __th_46 = cons([sym("movz"), 2n, 0n, 0n], __th_45);
  const __th_47 = cons([sym("ubfm"), 0n, 27n, 0n, 0n], __th_46);
  const __th_48 = cons([sym("cbz"), 0n, ".Lr5ap_segd"], __th_47);
  const __th_49 = cons([sym("ubfm"), 0n, 27n, 16n, 23n], __th_48);
  const __th_50 = xaR5aVp8BoolVal(".Lr5ap_psg", __th_49);
  const __th_51 = cons([sym("ubfm"), 0n, 27n, 24n, 31n], __th_50);
  const __th_52 = cons([sym("ubfm"), 1n, 27n, 32n, 39n], __th_51);
  const __th_53 = cons([sym("cmp-i"), 2n, 0n], __th_52);
  const __th_54 = cons([sym("csel"), 0n, 1n, 0n, "ne"], __th_53);
  const __th_55 = cons([sym("mov-rr"), 8n, 2n], __th_54);
  const __th_56 = xaR5aVp8BoolVal(".Lr5ap_psa", __th_55);
  const __th_57 = cons([sym("add-r-lsl"), 2n, 2n, 8n, 1n], __th_56);
  const __th_58 = cons([sym("lbl"), ".Lr5ap_segd"], __th_57);
  const __th_59 = cons([sym("str-b"), 2n, 21n, 0n], __th_58);
  const __th_60 = cons([sym("movz"), 2n, 0n, 0n], __th_59);
  const __th_61 = cons([sym("ubfm"), 0n, 27n, 1n, 1n], __th_60);
  const __th_62 = cons([sym("cbz"), 0n, ".Lr5ap_skd"], __th_61);
  const __th_63 = cons([sym("ubfm"), 0n, 27n, 8n, 15n], __th_62);
  const __th_64 = xaR5aVp8BoolVal(".Lr5ap_psk", __th_63);
  const __th_65 = cons([sym("lbl"), ".Lr5ap_skd"], __th_64);
  const __th_66 = cons([sym("str-b"), 2n, 21n, 1n], __th_65);
  const __th_67 = xaR5aVp8Refill(21n, ".Lr5ap_eof", ".Lr5ap_rfy", __th_66);
  const __th_68 = cons([sym("movz"), 0n, 145n, 0n], __th_67);
  const __th_69 = xaR5aVp8BitJ0(".Lr5ap_i4", ".Lr5ap_pym", __th_68);
  const __th_70 = cons([sym("str-b"), 31n, 21n, 2n], __th_69);
  const __th_71 = cons([sym("movz"), 0n, 156n, 0n], __th_70);
  const __th_72 = xaR5aVp8BoolVal(".Lr5ap_pya", __th_71);
  const __th_73 = cons([sym("movz"), 0n, 163n, 0n], __th_72);
  const __th_74 = cons([sym("movz"), 1n, 128n, 0n], __th_73);
  const __th_75 = cons([sym("cmp-i"), 2n, 0n], __th_74);
  const __th_76 = cons([sym("csel"), 0n, 1n, 0n, "ne"], __th_75);
  const __th_77 = cons([sym("mov-rr"), 8n, 2n], __th_76);
  const __th_78 = xaR5aVp8BoolVal(".Lr5ap_pyb", __th_77);
  const __th_79 = cons([sym("cbnz"), 8n, ".Lr5ap_ymb"], __th_78);
  const __th_80 = cons([sym("add-r"), 2n, 2n, 2n], __th_79);
  const __th_81 = cons([sym("b"), ".Lr5ap_ymst"], __th_80);
  const __th_82 = cons([sym("lbl"), ".Lr5ap_ymb"], __th_81);
  const __th_83 = cons([sym("movz"), 0n, 3n, 0n], __th_82);
  const __th_84 = cons([sym("sub-r-lsl"), 2n, 0n, 2n, 1n], __th_83);
  const __th_85 = cons([sym("lbl"), ".Lr5ap_ymst"], __th_84);
  const __th_86 = cons([sym("str-b"), 2n, 21n, 4n], __th_85);
  const __th_87 = cons([sym("orr-r-lsl"), 2n, 2n, 2n, 8n], __th_86);
  const __th_88 = cons([sym("orr-r-lsl"), 2n, 2n, 2n, 16n], __th_87);
  const __th_89 = cons([sym("str-w"), 2n, 31n, 60n], __th_88);
  const __th_90 = cons([sym("b"), ".Lr5ap_uv"], __th_89);
  const __th_91 = cons([sym("lbl"), ".Lr5ap_i4"], __th_90);
  const __th_92 = cons([sym("movz"), 0n, 1n, 0n], __th_91);
  const __th_93 = cons([sym("str-b"), 0n, 21n, 2n], __th_92);
  const __th_94 = cons([sym("movz"), 8n, 0n, 0n], __th_93);
  const __th_95 = cons([sym("lbl"), ".Lr5ap_blp"], __th_94);
  const __th_96 = cons([sym("cmp-i"), 8n, 16n], __th_95);
  const __th_97 = cons([sym("bcond"), "hs", ".Lr5ap_uv"], __th_96);
  const __th_98 = cons([sym("ubfm"), 0n, 8n, 0n, 1n], __th_97);
  const __th_99 = cons([sym("add-i"), 6n, 31n, 56n], __th_98);
  const __th_100 = cons([sym("ldr-rb"), 7n, 6n, 0n, 0n], __th_99);
  const __th_101 = cons([sym("cbnz"), 0n, ".Lr5ap_lmok"], __th_100);
  const __th_102 = cons([sym("ubfm"), 1n, 8n, 2n, 3n], __th_101);
  const __th_103 = cons([sym("add-i"), 6n, 31n, 60n], __th_102);
  const __th_104 = cons([sym("ldr-rb"), 9n, 6n, 1n, 0n], __th_103);
  const __th_105 = cons([sym("lbl"), ".Lr5ap_lmok"], __th_104);
  const __th_106 = cons([sym("add-r-lsl"), 0n, 7n, 7n, 2n], __th_105);
  const __th_107 = cons([sym("add-r"), 0n, 0n, 0n], __th_106);
  const __th_108 = cons([sym("add-r"), 0n, 0n, 9n], __th_107);
  const __th_109 = cons([sym("add-r-lsl"), 7n, 0n, 0n, 3n], __th_108);
  const __th_110 = cons([sym("add-r"), 7n, 7n, 20n], __th_109);
  const __th_111 = cons([sym("add-i"), 7n, 7n, 64n], __th_110);
  const __th_112 = xaR5aVp8Refill(8n, ".Lr5ap_eof", ".Lr5ap_rf0", __th_111);
  const __th_113 = cons([sym("ldr-b"), 0n, 7n, 0n], __th_112);
  const __th_114 = xaR5aVp8BitJ0(".Lr5ap_bmdc", ".Lr5ap_pb0", __th_113);
  const __th_115 = cons([sym("movz"), 10n, 1n, 0n], __th_114);
  const __th_116 = cons([sym("lbl"), ".Lr5ap_tlp"], __th_115);
  const __th_117 = xaR5aVp8Refill(8n, ".Lr5ap_eof", ".Lr5ap_rfb", __th_116);
  const __th_118 = cons([sym("ldr-rb"), 0n, 7n, 10n, 0n], __th_117);
  const __th_119 = xaR5aVp8BitJ0(".Lr5ap_bmz", ".Lr5ap_bmo", __th_118);
  const __th_120 = cons([sym("add-i"), 6n, 20n, 965n], __th_119);
  const __th_121 = cons([sym("add-r-lsl"), 6n, 6n, 10n, 1n], __th_120);
  const __th_122 = cons([sym("ldr-b"), 10n, 6n, 0n], __th_121);
  const __th_123 = cons([sym("b"), ".Lr5ap_bmg"], __th_122);
  const __th_124 = cons([sym("lbl"), ".Lr5ap_bmz"], __th_123);
  const __th_125 = cons([sym("add-i"), 6n, 20n, 964n], __th_124);
  const __th_126 = cons([sym("add-r-lsl"), 6n, 6n, 10n, 1n], __th_125);
  const __th_127 = cons([sym("ldr-b"), 10n, 6n, 0n], __th_126);
  const __th_128 = cons([sym("lbl"), ".Lr5ap_bmg"], __th_127);
  const __th_129 = cons([sym("sbfm"), 10n, 10n, 0n, 7n], __th_128);
  const __th_130 = cons([sym("cmp-i"), 10n, 0n], __th_129);
  const __th_131 = cons([sym("bcond"), "gt", ".Lr5ap_tlp"], __th_130);
  const __th_132 = cons([sym("sub-r"), 9n, 31n, 10n], __th_131);
  const __th_133 = cons([sym("b"), ".Lr5ap_bmst"], __th_132);
  const __th_134 = cons([sym("lbl"), ".Lr5ap_bmdc"], __th_133);
  const __th_135 = cons([sym("movz"), 9n, 0n, 0n], __th_134);
  const __th_136 = cons([sym("lbl"), ".Lr5ap_bmst"], __th_135);
  const __th_137 = cons([sym("add-i"), 6n, 21n, 4n], __th_136);
  const __th_138 = cons([sym("str-rb"), 9n, 6n, 8n, 0n], __th_137);
  const __th_139 = cons([sym("ubfm"), 0n, 8n, 0n, 1n], __th_138);
  const __th_140 = cons([sym("add-i"), 6n, 31n, 56n], __th_139);
  const __th_141 = cons([sym("str-rb"), 9n, 6n, 0n, 0n], __th_140);
  const __th_142 = cons([sym("cmp-i"), 0n, 3n], __th_141);
  const __th_143 = cons([sym("bcond"), "ne", ".Lr5ap_bnx"], __th_142);
  const __th_144 = cons([sym("ubfm"), 1n, 8n, 2n, 3n], __th_143);
  const __th_145 = cons([sym("add-i"), 6n, 31n, 60n], __th_144);
  const __th_146 = cons([sym("str-rb"), 9n, 6n, 1n, 0n], __th_145);
  const __th_147 = cons([sym("lbl"), ".Lr5ap_bnx"], __th_146);
  const __th_148 = cons([sym("add-i"), 8n, 8n, 1n], __th_147);
  const __th_149 = cons([sym("b"), ".Lr5ap_blp"], __th_148);
  const __th_150 = cons([sym("lbl"), ".Lr5ap_uv"], __th_149);
  const __th_151 = xaR5aVp8Refill(21n, ".Lr5ap_eof", ".Lr5ap_rfc", __th_150);
  const __th_152 = cons([sym("movz"), 0n, 142n, 0n], __th_151);
  const __th_153 = xaR5aVp8BoolVal(".Lr5ap_pua", __th_152);
  const __th_154 = cons([sym("cbz"), 2n, ".Lr5ap_uvst"], __th_153);
  const __th_155 = cons([sym("movz"), 0n, 114n, 0n], __th_154);
  const __th_156 = xaR5aVp8BoolVal(".Lr5ap_pub", __th_155);
  const __th_157 = cons([sym("cbnz"), 2n, ".Lr5ap_uvh"], __th_156);
  const __th_158 = cons([sym("movz"), 2n, 2n, 0n], __th_157);
  const __th_159 = cons([sym("b"), ".Lr5ap_uvst"], __th_158);
  const __th_160 = cons([sym("lbl"), ".Lr5ap_uvh"], __th_159);
  const __th_161 = cons([sym("movz"), 0n, 183n, 0n], __th_160);
  const __th_162 = xaR5aVp8BoolVal(".Lr5ap_puc", __th_161);
  const __th_163 = cons([sym("movz"), 0n, 3n, 0n], __th_162);
  const __th_164 = cons([sym("sub-r-lsl"), 2n, 0n, 2n, 1n], __th_163);
  const __th_165 = cons([sym("lbl"), ".Lr5ap_uvst"], __th_164);
  const __th_166 = cons([sym("str-b"), 2n, 21n, 3n], __th_165);
  const __th_167 = cons([sym("add-i"), 21n, 21n, 20n], __th_166);
  const __th_168 = cons([sym("ldr-x"), 0n, 31n, 16n], __th_167);
  const __th_169 = cons([sym("add-i"), 0n, 0n, 1n], __th_168);
  const __th_170 = cons([sym("str-x"), 0n, 31n, 16n], __th_169);
  const __th_171 = cons([sym("b"), ".Lr5ap_mlp"], __th_170);
  const __th_172 = cons([sym("lbl"), ".Lr5ap_eof"], __th_171);
  const __th_173 = cons([sym("ldr-x"), 23n, 31n, 24n], __th_172);
  const __th_174 = cons([sym("ldr-x"), 24n, 31n, 32n], __th_173);
  const __th_175 = cons([sym("ldr-x"), 25n, 31n, 40n], __th_174);
  const __th_176 = cons([sym("ldr-x"), 26n, 31n, 48n], __th_175);
  const __th_177 = cons([sym("movz"), 7n, 2n, 0n], __th_176);
  const __th_178 = cons([sym("b"), ".Lr5ap_fin"], __th_177);
  const __th_179 = cons([sym("lbl"), ".Lr5ap_ok"], __th_178);
  const __th_180 = cons([sym("movz"), 0n, 0n, 0n], __th_179);
  const __th_181 = cons([sym("ldr-x"), 1n, 31n, 8n], __th_180);
  const __th_182 = cons([sym("add-i"), 6n, 19n, 1456n], __th_181);
  const __th_183 = cons([sym("add-i"), 8n, 20n, 984n], __th_182);
  const __th_184 = cons([sym("lbl"), ".Lr5ap_cmtlp"], __th_183);
  const __th_185 = cons([sym("cmp-r"), 0n, 1n], __th_184);
  const __th_186 = cons([sym("bcond"), "hs", ".Lr5ap_cmtdn"], __th_185);
  const __th_187 = cons([sym("ldr-b"), 2n, 6n, 2n], __th_186);
  const __th_188 = cons([sym("cbnz"), 2n, ".Lr5ap_cmti"], __th_187);
  const __th_189 = cons([sym("ldr-b"), 2n, 6n, 4n], __th_188);
  const __th_190 = cons([sym("orr-r-lsl"), 2n, 2n, 2n, 8n], __th_189);
  const __th_191 = cons([sym("orr-r-lsl"), 2n, 2n, 2n, 16n], __th_190);
  const __th_192 = cons([sym("b"), ".Lr5ap_cmtst"], __th_191);
  const __th_193 = cons([sym("lbl"), ".Lr5ap_cmti"], __th_192);
  const __th_194 = cons([sym("ldr-w"), 2n, 6n, 16n], __th_193);
  const __th_195 = cons([sym("lbl"), ".Lr5ap_cmtst"], __th_194);
  const __th_196 = cons([sym("str-w"), 2n, 8n, 0n], __th_195);
  const __th_197 = cons([sym("add-i"), 6n, 6n, 20n], __th_196);
  const __th_198 = cons([sym("add-i"), 8n, 8n, 4n], __th_197);
  const __th_199 = cons([sym("add-i"), 0n, 0n, 1n], __th_198);
  const __th_200 = cons([sym("b"), ".Lr5ap_cmtlp"], __th_199);
  const __th_201 = cons([sym("lbl"), ".Lr5ap_cmtdn"], __th_200);
  const __th_202 = cons([sym("movz"), 7n, 1n, 0n], __th_201);
  const __th_203 = cons([sym("lbl"), ".Lr5ap_fin"], __th_202);
  const __th_204 = cons([sym("movn"), 1n, 6n, 0n], __th_203);
  const __th_205 = cons([sym("cmp-r"), 26n, 1n], __th_204);
  const __th_206 = cons([sym("bcond"), "ge", ".Lr5ap_sho"], __th_205);
  const __th_207 = cons([sym("movz"), 24n, 0n, 0n], __th_206);
  const __th_208 = cons([sym("b"), ".Lr5ap_shod"], __th_207);
  const __th_209 = cons([sym("lbl"), ".Lr5ap_sho"], __th_208);
  const __th_210 = cons([sym("movz"), 1n, 56n, 0n], __th_209);
  const __th_211 = cons([sym("sub-r"), 1n, 1n, 26n], __th_210);
  const __th_212 = cons([sym("lsrv"), 24n, 24n, 1n], __th_211);
  const __th_213 = cons([sym("lbl"), ".Lr5ap_shod"], __th_212);
  const __th_214 = cons([sym("ldr-x"), 2n, 31n, 0n], __th_213);
  const __th_215 = cons([sym("sub-r"), 23n, 23n, 2n], __th_214);
  const __th_216 = cons([sym("add-i"), 25n, 25n, 1n], __th_215);
  const __th_217 = cons([sym("str-x"), 23n, 20n, 0n], __th_216);
  const __th_218 = cons([sym("str-x"), 24n, 20n, 8n], __th_217);
  const __th_219 = cons([sym("str-x"), 25n, 20n, 16n], __th_218);
  const __th_220 = cons([sym("str-x"), 26n, 20n, 24n], __th_219);
  const __th_221 = cons([sym("str-x"), 7n, 20n, 56n], __th_220);
  const __th_222 = xaR5aLpf16SpRegs(sym("ldr-x"), 19n, 27n, 64n, __th_221);
  const __th_223 = cons([sym("add-i"), 31n, 31n, 144n], __th_222);
  const __th_224 = cons([sym("movz"), 0n, 1n, 0n], __th_223);
  return cons([sym("b"), ".Lr5l_exit"], __th_224);
}

/** Helper: apply signed saturating delta d (v20) to u8 vector reg r (via XOR 0x80 with hoisted v29): add when add-p, else sub. */
// local
function xaR5aLpf16Apply(r: unknown, d: unknown, addP: unknown, acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = cons([sym("v-eor"), sym("b16"), r, r, 29n], __th_1);
  const __th_3 = cons(xaR4aR3((al_truthy(addP) ? 1310723072n : 1310731264n), r, r, d), __th_2);
  return cons([sym("v-eor"), sym("b16"), r, r, 29n], __th_3);
}

/** Helper: compute MB filter delta v20 = sqxtn/2(sshr.8h(a_nh_lo/hi (v18/v19) * fac + 63 (v21), 7)). */
// local
function xaR5aLpf16MbDelta(fac: unknown, acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = cons([sym("movz"), 14n, fac, 0n], __th_1);
  const __th_3 = cons(xaR4aR2(1308756992n, 28n, 14n), __th_2);
  const __th_4 = cons(xaR4aR3(1314954240n, 20n, 18n, 28n), __th_3);
  const __th_5 = cons(xaR4aR3(1314954240n, 28n, 19n, 28n), __th_4);
  const __th_6 = cons([sym("v-add"), sym("h8"), 20n, 20n, 21n], __th_5);
  const __th_7 = cons([sym("v-add"), sym("h8"), 28n, 28n, 21n], __th_6);
  const __th_8 = cons(xaR4aR2(1327039488n, 20n, 20n), __th_7);
  const __th_9 = cons(xaR4aR2(1327039488n, 28n, 28n), __th_8);
  const __th_10 = cons(xaR4aR2(237062144n, 20n, 20n), __th_9);
  return cons(xaR4aR2(1310803968n, 20n, 28n), __th_10);
}

/** Helper: emit all 3 dual-8x8 transpose stages of `.Lr5alp_tr16` (st=0: 8b, st=1: 16b, st=2: 32b+vmov) with zero quoted data. */
// local
function xaR5aTr16Emit(st: unknown, k: unknown, acc: unknown): unknown {
  if ((st >= 3n)) {
    return acc;
  } else if ((k >= 4n)) {
    return xaR5aTr16Emit((st + 1n), 0n, acc);
  } else if ((st === 0n)) {
    const s = (k * 2n);
    return xaR5aTr16Emit(0n, (k + 1n), cons(
      xaR4aR3(1308649472n, (17n + s), s, (s + 1n)),
      cons(xaR4aR3(1308633088n, (16n + s), s, (s + 1n)), acc)
    ));
  } else if ((st === 1n)) {
    const d0 = ((al_div(k, 2n) * 4n) + al_mod(k, 2n));
    const s0 = (16n + d0);
    return xaR5aTr16Emit(1n, (k + 1n), cons(
      xaR4aR3(1312843776n, (d0 + 2n), s0, (s0 + 2n)),
      cons(xaR4aR3(1312827392n, d0, s0, (s0 + 2n)), acc)
    ));
  } else {
    return xaR5aTr16Emit(2n, (k + 1n), cons(
      [sym("v-mov"), k, (k + 16n)],
      cons(
        xaR4aR3(1317038080n, (k + 4n), k, (k + 4n)),
        cons(xaR4aR3(1317021696n, (k + 16n), k, (k + 4n)), acc)
      )
    ));
  }
}

/** Helper: emit vertical LPF write-back loop body (shift sh, store op1 + optional str-h, for [x7] & [x11]) + step. */
// local
function xaR5aLpf16VLoop(lbl: unknown, sh: unknown, op1: unknown, h4P: unknown, retP: unknown, acc: unknown): unknown {
  const a1 = (() => {
    const __th_1 = cons([sym("lbl"), lbl], acc);
    const __th_2 = cons([sym("ldr-x"), 0n, 9n, 0n], __th_1);
    const __th_3 = cons([sym("ubfm"), 0n, 0n, sh, 63n], __th_2);
    return cons([op1, 0n, 7n, 0n], __th_3);
  })();
  const a2 = (
    al_truthy(h4P)
      ? cons([sym("str-h"), 0n, 7n, 4n], cons([sym("ubfm"), 0n, 0n, 32n, 63n], a1))
      : a1
  );
  const a3 = (() => {
    const __th_1 = a2;
    const __th_2 = cons([sym("ldr-x"), 0n, 9n, 64n], __th_1);
    const __th_3 = cons([sym("ubfm"), 0n, 0n, sh, 63n], __th_2);
    return cons([op1, 0n, 11n, 0n], __th_3);
  })();
  const a4 = (
    al_truthy(h4P)
      ? cons([sym("str-h"), 0n, 11n, 4n], cons([sym("ubfm"), 0n, 0n, 32n, 63n], a3))
      : a3
  );
  const a5 = (() => {
    const __th_1 = a4;
    const __th_2 = cons([sym("add-i"), 9n, 9n, 8n], __th_1);
    const __th_3 = cons([sym("add-r"), 7n, 7n, 20n], __th_2);
    const __th_4 = cons([sym("add-r"), 11n, 11n, 20n], __th_3);
    const __th_5 = cons([sym("sub-i"), 4n, 4n, 1n], __th_4);
    return cons([sym("cbnz"), 4n, lbl], __th_5);
  })();
  if (al_truthy(retP)) {
    return cons([sym("b"), ".Lr5alp_vret"], a5);
  } else {
    return a5;
  }
}

/**
 * Emit shared full-16-wide NEON LPF core `.Lr5alp_core` + dual-8x8 16B transpose `.Lr5alp_tr16`.
 * Core inputs: v0..v7 (16 lanes p3..q3), v29=dup(128), x5=lim, x6=thresh2, x8=hev, x10=is_mb.
 * Core outputs: x14=fmask_any (0 => unmodified), x12=nonhev_any (0 => all-HEV p0/q0 only), v1..v6 updated in-place.
 */
// local
function xaR5aLpf16CoreAndTr(acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = cons([sym("lbl"), ".Lr5alp_core"], __th_1);
  const __th_3 = cons(xaR4aR3(1847620608n, 16n, 2n, 3n), __th_2);
  const __th_4 = cons(xaR4aR3(1847620608n, 17n, 4n, 5n), __th_3);
  const __th_5 = cons(xaR4aR3(1847616512n, 18n, 16n, 17n), __th_4);
  const __th_6 = cons(xaR4aR2(1308691456n, 28n, 8n), __th_5);
  const __th_7 = cons(xaR4aR3(1847604224n, 24n, 18n, 28n), __th_6);
  const __th_8 = cons(xaR4aR3(1847620608n, 16n, 1n, 2n), __th_7);
  const __th_9 = cons(xaR4aR3(1847616512n, 18n, 18n, 16n), __th_8);
  const __th_10 = cons(xaR4aR3(1847620608n, 16n, 5n, 6n), __th_9);
  const __th_11 = cons(xaR4aR3(1847616512n, 18n, 18n, 16n), __th_10);
  const __th_12 = cons(xaR4aR3(1847620608n, 16n, 0n, 1n), __th_11);
  const __th_13 = cons(xaR4aR3(1847616512n, 18n, 18n, 16n), __th_12);
  const __th_14 = cons(xaR4aR3(1847620608n, 16n, 6n, 7n), __th_13);
  const __th_15 = cons(xaR4aR3(1847616512n, 18n, 18n, 16n), __th_14);
  const __th_16 = cons(xaR4aR2(1308691456n, 28n, 5n), __th_15);
  const __th_17 = cons(xaR4aR3(1847606272n, 25n, 28n, 18n), __th_16);
  const __th_18 = cons(xaR4aR3(1847620608n, 16n, 3n, 4n), __th_17);
  const __th_19 = cons(xaR4aR3(1847620608n, 17n, 2n, 5n), __th_18);
  const __th_20 = cons([sym("add-i"), 14n, 6n, 1n], __th_19);
  const __th_21 = cons(xaR4aR2(1308756992n, 28n, 14n), __th_20);
  const __th_22 = cons(xaR4aR2(789095424n, 18n, 16n), __th_21);
  const __th_23 = cons(xaR4aR2(789095424n, 19n, 17n), __th_22);
  const __th_24 = cons(xaR4aR2(1326601216n, 18n, 18n), __th_23);
  const __th_25 = cons([sym("v-add"), sym("h8"), 18n, 18n, 19n], __th_24);
  const __th_26 = cons(xaR4aR3(1314927616n, 20n, 28n, 18n), __th_25);
  const __th_27 = cons(xaR4aR2(1862837248n, 18n, 16n), __th_26);
  const __th_28 = cons(xaR4aR2(1862837248n, 19n, 17n), __th_27);
  const __th_29 = cons(xaR4aR2(1326601216n, 18n, 18n), __th_28);
  const __th_30 = cons([sym("v-add"), sym("h8"), 18n, 18n, 19n], __th_29);
  const __th_31 = cons(xaR4aR3(1314927616n, 21n, 28n, 18n), __th_30);
  const __th_32 = cons(xaR4aR2(237062144n, 26n, 20n), __th_31);
  const __th_33 = cons(xaR4aR2(1310803968n, 26n, 21n), __th_32);
  const __th_34 = cons([sym("v-and"), sym("b16"), 25n, 25n, 26n], __th_33);
  const __th_35 = cons(xaR4aR2(1848682496n, 28n, 25n), __th_34);
  const __th_36 = cons([sym("v-umov-s"), 14n, 28n, 0n], __th_35);
  const __th_37 = cons([sym("cbz"), 14n, ".Lr5alp_cret"], __th_36);
  const __th_38 = cons(xaR4aR3(1314921472n, 26n, 25n, 24n), __th_37);
  const __th_39 = cons(xaR4aR2(1848682496n, 28n, 26n), __th_38);
  const __th_40 = cons([sym("v-umov-s"), 12n, 28n, 0n], __th_39);
  const __th_41 = cons([sym("v-eor"), sym("b16"), 18n, 2n, 29n], __th_40);
  const __th_42 = cons([sym("v-eor"), sym("b16"), 19n, 5n, 29n], __th_41);
  const __th_43 = cons(xaR4aR3(1310731264n, 20n, 18n, 19n), __th_42);
  const __th_44 = cons(xaR4aR2(252224512n, 18n, 20n), __th_43);
  const __th_45 = cons(xaR4aR2(1325966336n, 19n, 20n), __th_44);
  const __th_46 = cons([sym("movz"), 14n, 3n, 0n], __th_45);
  const __th_47 = cons(xaR4aR2(1308756992n, 28n, 14n), __th_46);
  const __th_48 = cons(xaR4aR2(789095424n, 16n, 4n), __th_47);
  const __th_49 = cons(xaR4aR2(789095424n, 20n, 3n), __th_48);
  const __th_50 = cons([sym("v-sub"), sym("h8"), 16n, 16n, 20n], __th_49);
  const __th_51 = cons(xaR4aR3(1314954240n, 16n, 16n, 28n), __th_50);
  const __th_52 = cons(xaR4aR2(1862837248n, 17n, 4n), __th_51);
  const __th_53 = cons(xaR4aR2(1862837248n, 20n, 3n), __th_52);
  const __th_54 = cons([sym("v-sub"), sym("h8"), 17n, 17n, 20n], __th_53);
  const __th_55 = cons(xaR4aR3(1314954240n, 17n, 17n, 28n), __th_54);
  const __th_56 = cons([sym("v-add"), sym("h8"), 18n, 18n, 16n], __th_55);
  const __th_57 = cons([sym("v-add"), sym("h8"), 19n, 19n, 17n], __th_56);
  const __th_58 = cons(xaR4aR2(237062144n, 27n, 18n), __th_57);
  const __th_59 = cons(xaR4aR2(1310803968n, 27n, 19n), __th_58);
  const __th_60 = cons([sym("v-and"), sym("b16"), 27n, 27n, 25n], __th_59);
  const __th_61 = cons([sym("movz"), 14n, 4n, 0n], __th_60);
  const __th_62 = cons(xaR4aR2(1308691456n, 28n, 14n), __th_61);
  const __th_63 = cons(xaR4aR3(1310723072n, 22n, 27n, 28n), __th_62);
  const __th_64 = cons(xaR4aR2(1326253056n, 22n, 22n), __th_63);
  const __th_65 = cons([sym("movz"), 14n, 3n, 0n], __th_64);
  const __th_66 = cons(xaR4aR2(1308691456n, 28n, 14n), __th_65);
  const __th_67 = cons(xaR4aR3(1310723072n, 23n, 27n, 28n), __th_66);
  const __th_68 = cons(xaR4aR2(1326253056n, 23n, 23n), __th_67);
  const __th_69 = cons([sym("cbz"), 10n, ".Lr5alp_cin"], __th_68);
  const __th_70 = cons(xaR4aR3(1314921472n, 26n, 27n, 24n), __th_69);
  const __th_71 = cons(xaR4aR2(252224512n, 18n, 26n), __th_70);
  const __th_72 = cons(xaR4aR2(1325966336n, 19n, 26n), __th_71);
  const __th_73 = cons([sym("movz"), 14n, 63n, 0n], __th_72);
  const __th_74 = cons(xaR4aR2(1308756992n, 21n, 14n), __th_73);
  const __th_75 = xaR5aLpf16MbDelta(27n, __th_74);
  const __th_76 = cons([sym("v-mov"), 28n, 24n], __th_75);
  const __th_77 = cons([sym("v-bsl"), sym("b16"), 28n, 23n, 20n], __th_76);
  const __th_78 = xaR5aLpf16Apply(3n, 28n, true, __th_77);
  const __th_79 = cons([sym("v-mov"), 28n, 24n], __th_78);
  const __th_80 = cons([sym("v-bsl"), sym("b16"), 28n, 22n, 20n], __th_79);
  const __th_81 = xaR5aLpf16Apply(4n, 28n, null, __th_80);
  const __th_82 = cons([sym("cbz"), 12n, ".Lr5alp_cnz"], __th_81);
  const __th_83 = xaR5aLpf16MbDelta(18n, __th_82);
  const __th_84 = xaR5aLpf16Apply(2n, 20n, true, __th_83);
  const __th_85 = xaR5aLpf16Apply(5n, 20n, null, __th_84);
  const __th_86 = xaR5aLpf16MbDelta(9n, __th_85);
  const __th_87 = xaR5aLpf16Apply(1n, 20n, true, __th_86);
  const __th_88 = xaR5aLpf16Apply(6n, 20n, null, __th_87);
  const __th_89 = cons([sym("lbl"), ".Lr5alp_cnz"], __th_88);
  const __th_90 = cons([sym("movz"), 14n, 1n, 0n], __th_89);
  const __th_91 = cons([sym("lbl"), ".Lr5alp_cret"], __th_90);
  const __th_92 = cons([sym("ret")], __th_91);
  const __th_93 = cons([sym("lbl"), ".Lr5alp_cin"], __th_92);
  const __th_94 = cons(xaR4aR2(237062144n, 27n, 16n), __th_93);
  const __th_95 = cons(xaR4aR2(1310803968n, 27n, 17n), __th_94);
  const __th_96 = cons([sym("v-and"), sym("b16"), 27n, 27n, 26n], __th_95);
  const __th_97 = cons([sym("movz"), 14n, 4n, 0n], __th_96);
  const __th_98 = cons(xaR4aR2(1308691456n, 28n, 14n), __th_97);
  const __th_99 = cons(xaR4aR3(1310723072n, 20n, 27n, 28n), __th_98);
  const __th_100 = cons(xaR4aR2(1326253056n, 20n, 20n), __th_99);
  const __th_101 = cons([sym("movz"), 14n, 3n, 0n], __th_100);
  const __th_102 = cons(xaR4aR2(1308691456n, 28n, 14n), __th_101);
  const __th_103 = cons(xaR4aR3(1310723072n, 21n, 27n, 28n), __th_102);
  const __th_104 = cons(xaR4aR2(1326253056n, 21n, 21n), __th_103);
  const __th_105 = cons([sym("v-mov"), 28n, 24n], __th_104);
  const __th_106 = cons([sym("v-bsl"), sym("b16"), 28n, 23n, 21n], __th_105);
  const __th_107 = xaR5aLpf16Apply(3n, 28n, true, __th_106);
  const __th_108 = cons([sym("v-mov"), 28n, 24n], __th_107);
  const __th_109 = cons([sym("v-bsl"), sym("b16"), 28n, 22n, 20n], __th_108);
  const __th_110 = xaR5aLpf16Apply(4n, 28n, null, __th_109);
  const __th_111 = cons([sym("cbz"), 12n, ".Lr5alp_cnz"], __th_110);
  const __th_112 = cons([sym("movz"), 14n, 1n, 0n], __th_111);
  const __th_113 = cons(xaR4aR2(1308756992n, 28n, 14n), __th_112);
  const __th_114 = cons(xaR4aR2(252224512n, 18n, 20n), __th_113);
  const __th_115 = cons(xaR4aR2(1325966336n, 19n, 20n), __th_114);
  const __th_116 = cons([sym("v-add"), sym("h8"), 18n, 18n, 28n], __th_115);
  const __th_117 = cons([sym("v-add"), sym("h8"), 19n, 19n, 28n], __th_116);
  const __th_118 = cons(xaR4aR2(1327432704n, 18n, 18n), __th_117);
  const __th_119 = cons(xaR4aR2(1327432704n, 19n, 19n), __th_118);
  const __th_120 = cons(xaR4aR2(237062144n, 20n, 18n), __th_119);
  const __th_121 = cons(xaR4aR2(1310803968n, 20n, 19n), __th_120);
  const __th_122 = xaR5aLpf16Apply(2n, 20n, true, __th_121);
  const __th_123 = xaR5aLpf16Apply(5n, 20n, null, __th_122);
  const __th_124 = cons([sym("b"), ".Lr5alp_cnz"], __th_123);
  const __th_125 = cons([sym("lbl"), ".Lr5alp_tr16"], __th_124);
  const __th_126 = xaR5aTr16Emit(0n, 0n, __th_125);
  return cons([sym("ret")], __th_126);
}

/** Helper: load (ld-p=t) or store (ld-p=nil) `n` paired 8B rows v[r0..r0+n-1] at [x7]/[x11], advancing by x20. */
// local
function xaR5aLpf16Pair(ldP: unknown, r0: unknown, n: unknown, acc: unknown): unknown {
  if ((n <= 0n)) {
    return acc;
  } else {
    return xaR5aLpf16Pair(ldP, (r0 + 1n), (n - 1n), (() => {
      const __th_1 = acc;
      const __th_2 = cons([(al_truthy(ldP) ? sym("ldr-d") : sym("str-d")), r0, 7n, 0n], __th_1);
      const __th_3 = cons(xaR4aR2((al_truthy(ldP) ? 1296073728n : 1291879424n), r0, 11n), __th_2);
      const __th_4 = cons([sym("add-r"), 7n, 7n, 20n], __th_3);
      return cons([sym("add-r"), 11n, 11n, 20n], __th_4);
    })());
  }
}

/** Helper: spill v0..v7 low 64b to [sp+0..63] and high 64b to [sp+64..127] (aligned 8B stores -> 0-cycle STLF!). */
// local
function xaR5aLpf16SpillV8(r: unknown, acc: unknown): unknown {
  if ((r >= 8n)) {
    return acc;
  } else {
    return xaR5aLpf16SpillV8((r + 1n), (() => {
      const __th_1 = acc;
      const __th_2 = cons([sym("str-d"), r, 31n, (r * 8n)], __th_1);
      const __th_3 = cons(xaR4aR2(1291879424n, r, 9n), __th_2);
      return cons([sym("add-i"), 9n, 9n, 8n], __th_3);
    })());
  }
}

/**
 * Emit shared 16-wide Vertical LPF helper `.Lr5alp_v16` (handles BOTH 16-row Y AND paired 8-row U+V!).
 * Inputs: x1=p_lo, x20=st, x27=v_off (8*st for Y, 24*st for U+V), x5=lim, x6=thresh2, x8=hev, x10=is_mb.
 */
// local
function xaR5aLpf16VSub(acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = cons([sym("lbl"), ".Lr5alp_v16"], __th_1);
  const __th_3 = cons([sym("mov-rr"), 15n, 30n], __th_2);
  const __th_4 = cons([sym("sub-i"), 7n, 1n, 4n], __th_3);
  const __th_5 = cons([sym("add-r"), 11n, 7n, 27n], __th_4);
  const __th_6 = xaR5aLpf16Pair(true, 0n, 8n, __th_5);
  const __th_7 = cons([sym("bl"), ".Lr5alp_tr16"], __th_6);
  const __th_8 = cons([sym("bl"), ".Lr5alp_core"], __th_7);
  const __th_9 = cons([sym("cbz"), 14n, ".Lr5alp_vret"], __th_8);
  const __th_10 = cons([sym("bl"), ".Lr5alp_tr16"], __th_9);
  const __th_11 = cons([sym("add-i"), 9n, 31n, 64n], __th_10);
  const __th_12 = xaR5aLpf16SpillV8(0n, __th_11);
  const __th_13 = cons([sym("mov-rr"), 7n, 1n], __th_12);
  const __th_14 = cons([sym("add-r"), 11n, 1n, 27n], __th_13);
  const __th_15 = cons([sym("mov-rr"), 9n, 31n], __th_14);
  const __th_16 = cons([sym("movz"), 4n, 8n, 0n], __th_15);
  const __th_17 = cons([sym("cbz"), 12n, ".Lr5alp_vhev"], __th_16);
  const __th_18 = cons([sym("cbz"), 10n, ".Lr5alp_vin"], __th_17);
  const __th_19 = cons([sym("sub-i"), 7n, 7n, 3n], __th_18);
  const __th_20 = cons([sym("sub-i"), 11n, 11n, 3n], __th_19);
  const __th_21 = xaR5aLpf16VLoop(".Lr5alp_vmblp", 8n, sym("str-w"), true, true, __th_20);
  const __th_22 = cons([sym("lbl"), ".Lr5alp_vin"], __th_21);
  const __th_23 = cons([sym("sub-i"), 7n, 7n, 2n], __th_22);
  const __th_24 = cons([sym("sub-i"), 11n, 11n, 2n], __th_23);
  const __th_25 = xaR5aLpf16VLoop(".Lr5alp_vinlp", 16n, sym("str-w"), null, true, __th_24);
  const __th_26 = cons([sym("lbl"), ".Lr5alp_vhev"], __th_25);
  const __th_27 = cons([sym("sub-i"), 7n, 7n, 1n], __th_26);
  const __th_28 = cons([sym("sub-i"), 11n, 11n, 1n], __th_27);
  const __th_29 = xaR5aLpf16VLoop(".Lr5alp_vhlp", 24n, sym("str-h"), null, null, __th_28);
  const __th_30 = cons([sym("lbl"), ".Lr5alp_vret"], __th_29);
  const __th_31 = cons([sym("mov-rr"), 30n, 15n], __th_30);
  return cons([sym("ret")], __th_31);
}

/** Helper: load/store `n` 16B Q rows at [x7] (op='ldr-q/'str-q), or shift v4..v7 -> v0..v3 when op='v-mov. */
// local
function xaR5aLpf16QRows(op: unknown, r0: unknown, n: unknown, acc: unknown): unknown {
  if ((n <= 0n)) {
    return acc;
  } else {
    return xaR5aLpf16QRows(op, (r0 + 1n), (n - 1n), (al_eq(op, sym("v-mov")) ? cons([sym("v-mov"), r0, (r0 + 4n)], acc) : ((n === 1n) ? cons([op, r0, 7n, 0n], acc) : cons([sym("add-r"), 7n, 7n, 20n], cons([op, r0, 7n, 0n], acc)))));
  }
}

/** Emit zero-reload 4-edge Horizontal Y LPF + 2-edge Paired U+V Horizontal LPF inside `.Lr5a_vp8_lpfp`. */
// local
function xaR5aLpf16HEdges(acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = cons([sym("lbl"), ".Lr5alp_hy"], __th_1);
  const __th_3 = cons([sym("ldr-x"), 1n, 31n, 152n], __th_2);
  const __th_4 = cons([sym("ldr-x"), 6n, 31n, 128n], __th_3);
  const __th_5 = cons([sym("orr-r"), 6n, 6n, 25n], __th_4);
  const __th_6 = cons([sym("cbz"), 6n, ".Lr5alp_hy_nomb"], __th_5);
  const __th_7 = cons([sym("sub-r-lsl"), 7n, 1n, 20n, 2n], __th_6);
  const __th_8 = xaR5aLpf16QRows(sym("ldr-q"), 0n, 8n, __th_7);
  const __th_9 = cons([sym("ubfm"), 6n, 16n, 16n, 31n], __th_8);
  const __th_10 = cons([sym("movz"), 10n, 1n, 0n], __th_9);
  const __th_11 = cons([sym("bl"), ".Lr5alp_core"], __th_10);
  const __th_12 = cons([sym("cbz"), 14n, ".Lr5alp_hy_mbsk"], __th_11);
  const __th_13 = cons([sym("sub-r-lsl"), 7n, 1n, 20n, 2n], __th_12);
  const __th_14 = cons([sym("add-r"), 7n, 7n, 20n], __th_13);
  const __th_15 = cons([sym("cbz"), 12n, ".Lr5alp_hy_mbh"], __th_14);
  const __th_16 = xaR5aLpf16QRows(sym("str-q"), 1n, 6n, __th_15);
  const __th_17 = cons([sym("b"), ".Lr5alp_hy_mbsk"], __th_16);
  const __th_18 = cons([sym("lbl"), ".Lr5alp_hy_mbh"], __th_17);
  const __th_19 = cons([sym("add-r"), 7n, 7n, 20n], __th_18);
  const __th_20 = cons([sym("add-r"), 7n, 7n, 20n], __th_19);
  const __th_21 = xaR5aLpf16QRows(sym("str-q"), 3n, 2n, __th_20);
  const __th_22 = cons([sym("lbl"), ".Lr5alp_hy_mbsk"], __th_21);
  const __th_23 = cons([sym("cbnz"), 17n, ".Lr5alp_xnx"], __th_22);
  const __th_24 = xaR5aLpf16QRows(sym("v-mov"), 0n, 4n, __th_23);
  const __th_25 = cons([sym("b"), ".Lr5alp_hy_in"], __th_24);
  const __th_26 = cons([sym("lbl"), ".Lr5alp_hy_nomb"], __th_25);
  const __th_27 = cons([sym("cbnz"), 17n, ".Lr5alp_xnx"], __th_26);
  const __th_28 = cons([sym("mov-rr"), 7n, 1n], __th_27);
  const __th_29 = xaR5aLpf16QRows(sym("ldr-q"), 0n, 4n, __th_28);
  const __th_30 = cons([sym("lbl"), ".Lr5alp_hy_in"], __th_29);
  const __th_31 = cons([sym("add-r-lsl"), 11n, 1n, 20n, 2n], __th_30);
  const __th_32 = cons([sym("movz"), 9n, 3n, 0n], __th_31);
  const __th_33 = cons([sym("ubfm"), 6n, 16n, 0n, 15n], __th_32);
  const __th_34 = cons([sym("movz"), 10n, 0n, 0n], __th_33);
  const __th_35 = cons([sym("lbl"), ".Lr5alp_hy_ilp"], __th_34);
  const __th_36 = cons([sym("mov-rr"), 7n, 11n], __th_35);
  const __th_37 = xaR5aLpf16QRows(sym("ldr-q"), 4n, 4n, __th_36);
  const __th_38 = cons([sym("bl"), ".Lr5alp_core"], __th_37);
  const __th_39 = cons([sym("cbz"), 14n, ".Lr5alp_hy_istd"], __th_38);
  const __th_40 = cons([sym("sub-r-lsl"), 7n, 11n, 20n, 1n], __th_39);
  const __th_41 = cons([sym("cbz"), 12n, ".Lr5alp_hy_ih"], __th_40);
  const __th_42 = xaR5aLpf16QRows(sym("str-q"), 2n, 4n, __th_41);
  const __th_43 = cons([sym("b"), ".Lr5alp_hy_istd"], __th_42);
  const __th_44 = cons([sym("lbl"), ".Lr5alp_hy_ih"], __th_43);
  const __th_45 = cons([sym("add-r"), 7n, 7n, 20n], __th_44);
  const __th_46 = xaR5aLpf16QRows(sym("str-q"), 3n, 2n, __th_45);
  const __th_47 = cons([sym("lbl"), ".Lr5alp_hy_istd"], __th_46);
  const __th_48 = cons([sym("sub-i"), 9n, 9n, 1n], __th_47);
  const __th_49 = cons([sym("cbz"), 9n, ".Lr5alp_xnx"], __th_48);
  const __th_50 = xaR5aLpf16QRows(sym("v-mov"), 0n, 4n, __th_49);
  const __th_51 = cons([sym("add-r-lsl"), 11n, 11n, 20n, 2n], __th_50);
  const __th_52 = cons([sym("b"), ".Lr5alp_hy_ilp"], __th_51);
  const __th_53 = cons([sym("lbl"), ".Lr5alp_huv"], __th_52);
  const __th_54 = cons([sym("ldr-x"), 1n, 31n, 152n], __th_53);
  const __th_55 = cons([sym("ldr-x"), 6n, 31n, 128n], __th_54);
  const __th_56 = cons([sym("orr-r"), 6n, 6n, 25n], __th_55);
  const __th_57 = cons([sym("cbz"), 6n, ".Lr5alp_huv_nomb"], __th_56);
  const __th_58 = cons([sym("sub-r-lsl"), 7n, 1n, 20n, 2n], __th_57);
  const __th_59 = cons([sym("add-r"), 11n, 7n, 27n], __th_58);
  const __th_60 = xaR5aLpf16Pair(true, 0n, 8n, __th_59);
  const __th_61 = cons([sym("ubfm"), 6n, 16n, 16n, 31n], __th_60);
  const __th_62 = cons([sym("movz"), 10n, 1n, 0n], __th_61);
  const __th_63 = cons([sym("bl"), ".Lr5alp_core"], __th_62);
  const __th_64 = cons([sym("cbz"), 14n, ".Lr5alp_huv_mbsk"], __th_63);
  const __th_65 = cons([sym("sub-r-lsl"), 7n, 1n, 20n, 2n], __th_64);
  const __th_66 = cons([sym("add-r"), 7n, 7n, 20n], __th_65);
  const __th_67 = cons([sym("add-r"), 11n, 7n, 27n], __th_66);
  const __th_68 = cons([sym("cbz"), 12n, ".Lr5alp_huv_mbh"], __th_67);
  const __th_69 = xaR5aLpf16Pair(null, 1n, 6n, __th_68);
  const __th_70 = cons([sym("b"), ".Lr5alp_huv_mbsk"], __th_69);
  const __th_71 = cons([sym("lbl"), ".Lr5alp_huv_mbh"], __th_70);
  const __th_72 = cons([sym("add-r-lsl"), 7n, 7n, 20n, 1n], __th_71);
  const __th_73 = cons([sym("add-r-lsl"), 11n, 11n, 20n, 1n], __th_72);
  const __th_74 = xaR5aLpf16Pair(null, 3n, 2n, __th_73);
  const __th_75 = cons([sym("lbl"), ".Lr5alp_huv_mbsk"], __th_74);
  const __th_76 = cons([sym("cbnz"), 17n, ".Lr5alp_xnx"], __th_75);
  const __th_77 = xaR5aLpf16QRows(sym("v-mov"), 0n, 4n, __th_76);
  const __th_78 = cons([sym("b"), ".Lr5alp_huv_in"], __th_77);
  const __th_79 = cons([sym("lbl"), ".Lr5alp_huv_nomb"], __th_78);
  const __th_80 = cons([sym("cbnz"), 17n, ".Lr5alp_xnx"], __th_79);
  const __th_81 = cons([sym("mov-rr"), 7n, 1n], __th_80);
  const __th_82 = cons([sym("add-r"), 11n, 7n, 27n], __th_81);
  const __th_83 = xaR5aLpf16Pair(true, 0n, 4n, __th_82);
  const __th_84 = cons([sym("lbl"), ".Lr5alp_huv_in"], __th_83);
  const __th_85 = cons([sym("add-r-lsl"), 7n, 1n, 20n, 2n], __th_84);
  const __th_86 = cons([sym("add-r"), 11n, 7n, 27n], __th_85);
  const __th_87 = xaR5aLpf16Pair(true, 4n, 4n, __th_86);
  const __th_88 = cons([sym("ubfm"), 6n, 16n, 0n, 15n], __th_87);
  const __th_89 = cons([sym("movz"), 10n, 0n, 0n], __th_88);
  const __th_90 = cons([sym("bl"), ".Lr5alp_core"], __th_89);
  const __th_91 = cons([sym("cbz"), 14n, ".Lr5alp_xnx"], __th_90);
  const __th_92 = cons([sym("add-r-lsl"), 7n, 1n, 20n, 1n], __th_91);
  const __th_93 = cons([sym("add-r"), 11n, 7n, 27n], __th_92);
  const __th_94 = cons([sym("cbz"), 12n, ".Lr5alp_huv_ih"], __th_93);
  const __th_95 = xaR5aLpf16Pair(null, 2n, 4n, __th_94);
  const __th_96 = cons([sym("b"), ".Lr5alp_xnx"], __th_95);
  const __th_97 = cons([sym("lbl"), ".Lr5alp_huv_ih"], __th_96);
  const __th_98 = cons([sym("add-r"), 7n, 7n, 20n], __th_97);
  const __th_99 = cons([sym("add-r"), 11n, 11n, 20n], __th_98);
  const __th_100 = xaR5aLpf16Pair(null, 3n, 2n, __th_99);
  return cons([sym("b"), ".Lr5alp_xnx"], __th_100);
}

/**
 * Emit AArch64 whole-plane / sliding-window VP8 NEON LPF `.Lr5a_vp8_lpfp` (`rt_r5_vp8_lpf_hw` bits16..19 == 11).
 * Full 16-wide NEON for Y (16B V + zero-reload 4-edge H) AND paired U+V (8B U + 8B V in 16B!), plus unpaired 8x8 fallback.
 * Entry: x0=0xB0000|(is_y<<20)|(mbw<<21)|(rows<<32)|(ft<<43)|(paired<<44), x1=base_p, x2=stride, x3=mp_b.
 */
export function xaR5aVp8LpfPlaneOnto(acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = cons([sym("lbl"), ".Lr5a_vp8_lpfp"], __th_1);
  const __th_3 = cons([sym("sub-i"), 31n, 31n, 240n], __th_2);
  const __th_4 = xaR5aLpf16SpRegs(sym("str-x"), 19n, 27n, 160n, __th_3);
  const __th_5 = cons([sym("str-x"), 30n, 31n, 232n], __th_4);
  const __th_6 = cons([sym("mov-rr"), 19n, 1n], __th_5);
  const __th_7 = cons([sym("mov-rr"), 20n, 2n], __th_6);
  const __th_8 = cons([sym("mov-rr"), 21n, 3n], __th_7);
  const __th_9 = cons([sym("ubfm"), 22n, 0n, 20n, 20n], __th_8);
  const __th_10 = cons([sym("ubfm"), 23n, 0n, 21n, 31n], __th_9);
  const __th_11 = cons([sym("ubfm"), 24n, 0n, 32n, 42n], __th_10);
  const __th_12 = cons([sym("ubfm"), 25n, 0n, 43n, 43n], __th_11);
  const __th_13 = cons([sym("ubfm"), 26n, 0n, 44n, 44n], __th_12);
  const __th_14 = cons([sym("movz"), 14n, 128n, 0n], __th_13);
  const __th_15 = cons(xaR4aR2(1308691456n, 29n, 14n), __th_14);
  const __th_16 = cons([sym("movz"), 27n, 0n, 0n], __th_15);
  const __th_17 = cons([sym("cbnz"), 22n, ".Lr5alp_vy"], __th_16);
  const __th_18 = cons([sym("cbz"), 26n, ".Lr5alp_ygo"], __th_17);
  const __th_19 = cons([sym("ubfm"), 27n, 20n, 61n, 60n], __th_18);
  const __th_20 = cons([sym("add-r-lsl"), 27n, 27n, 27n, 1n], __th_19);
  const __th_21 = cons([sym("b"), ".Lr5alp_ygo"], __th_20);
  const __th_22 = cons([sym("lbl"), ".Lr5alp_vy"], __th_21);
  const __th_23 = cons([sym("ubfm"), 27n, 20n, 61n, 60n], __th_22);
  const __th_24 = cons([sym("lbl"), ".Lr5alp_ygo"], __th_23);
  const __th_25 = cons([sym("str-x"), 31n, 31n, 128n], __th_24);
  const __th_26 = cons([sym("lbl"), ".Lr5alp_ylp"], __th_25);
  const __th_27 = cons([sym("ldr-x"), 6n, 31n, 128n], __th_26);
  const __th_28 = cons([sym("cmp-r"), 6n, 24n], __th_27);
  const __th_29 = cons([sym("bcond"), "hs", ".Lr5alp_dn"], __th_28);
  const __th_30 = cons([sym("ubfm"), 7n, 20n, 61n, 60n], __th_29);
  const __th_31 = cons([sym("cbz"), 22n, ".Lr5alp_rs8"], __th_30);
  const __th_32 = cons([sym("add-r"), 7n, 7n, 7n], __th_31);
  const __th_33 = cons([sym("lbl"), ".Lr5alp_rs8"], __th_32);
  const __th_34 = cons([sym("mul"), 7n, 7n, 6n], __th_33);
  const __th_35 = cons([sym("add-r"), 7n, 19n, 7n], __th_34);
  const __th_36 = cons([sym("str-x"), 7n, 31n, 144n], __th_35);
  const __th_37 = cons([sym("str-x"), 31n, 31n, 136n], __th_36);
  const __th_38 = cons([sym("lbl"), ".Lr5alp_xlp"], __th_37);
  const __th_39 = cons([sym("ldr-x"), 6n, 31n, 136n], __th_38);
  const __th_40 = cons([sym("cmp-r"), 6n, 23n], __th_39);
  const __th_41 = cons([sym("bcond"), "hs", ".Lr5alp_ynx"], __th_40);
  const __th_42 = cons([sym("ldr-x"), 7n, 31n, 128n], __th_41);
  const __th_43 = cons([sym("mul"), 7n, 7n, 23n], __th_42);
  const __th_44 = cons([sym("add-r"), 7n, 7n, 6n], __th_43);
  const __th_45 = cons([sym("ubfm"), 7n, 7n, 62n, 61n], __th_44);
  const __th_46 = cons([sym("add-r"), 7n, 21n, 7n], __th_45);
  const __th_47 = cons([sym("ldr-b"), 9n, 7n, 0n], __th_46);
  const __th_48 = cons([sym("cbz"), 9n, ".Lr5alp_xnx"], __th_47);
  const __th_49 = cons([sym("ldr-b"), 5n, 7n, 1n], __th_48);
  const __th_50 = cons([sym("ldr-b"), 8n, 7n, 2n], __th_49);
  const __th_51 = cons([sym("ldr-b"), 17n, 7n, 3n], __th_50);
  const __th_52 = cons([sym("add-r-lsl"), 16n, 5n, 9n, 1n], __th_51);
  const __th_53 = cons([sym("add-i"), 7n, 16n, 4n], __th_52);
  const __th_54 = cons([sym("ubfm"), 16n, 16n, 0n, 7n], __th_53);
  const __th_55 = cons([sym("ubfm"), 7n, 7n, 0n, 7n], __th_54);
  const __th_56 = cons([sym("add-r"), 16n, 16n, 16n], __th_55);
  const __th_57 = cons([sym("add-i"), 16n, 16n, 1n], __th_56);
  const __th_58 = cons([sym("add-r"), 7n, 7n, 7n], __th_57);
  const __th_59 = cons([sym("add-i"), 7n, 7n, 1n], __th_58);
  const __th_60 = cons([sym("orr-r-lsl"), 16n, 16n, 7n, 16n], __th_59);
  const __th_61 = cons([sym("ldr-x"), 1n, 31n, 144n], __th_60);
  const __th_62 = cons([sym("ubfm"), 7n, 6n, 61n, 60n], __th_61);
  const __th_63 = cons([sym("cbz"), 22n, ".Lr5alp_ps8"], __th_62);
  const __th_64 = cons([sym("add-r"), 7n, 7n, 7n], __th_63);
  const __th_65 = cons([sym("lbl"), ".Lr5alp_ps8"], __th_64);
  const __th_66 = cons([sym("add-r"), 1n, 1n, 7n], __th_65);
  const __th_67 = cons([sym("str-x"), 1n, 31n, 152n], __th_66);
  const __th_68 = cons([sym("cbz"), 6n, ".Lr5alp_vi"], __th_67);
  const __th_69 = cons([sym("ubfm"), 6n, 16n, 16n, 31n], __th_68);
  const __th_70 = cons([sym("movz"), 10n, 1n, 0n], __th_69);
  const __th_71 = cons([sym("bl"), ".Lr5alp_v16"], __th_70);
  const __th_72 = cons([sym("lbl"), ".Lr5alp_vi"], __th_71);
  const __th_73 = cons([sym("cbnz"), 17n, ".Lr5alp_hgo"], __th_72);
  const __th_74 = cons([sym("ldr-x"), 1n, 31n, 152n], __th_73);
  const __th_75 = cons([sym("add-i"), 1n, 1n, 4n], __th_74);
  const __th_76 = cons([sym("ubfm"), 6n, 16n, 0n, 15n], __th_75);
  const __th_77 = cons([sym("movz"), 10n, 0n, 0n], __th_76);
  const __th_78 = cons([sym("bl"), ".Lr5alp_v16"], __th_77);
  const __th_79 = cons([sym("cbz"), 22n, ".Lr5alp_huv"], __th_78);
  const __th_80 = cons([sym("ldr-x"), 1n, 31n, 152n], __th_79);
  const __th_81 = cons([sym("add-i"), 1n, 1n, 8n], __th_80);
  const __th_82 = cons([sym("bl"), ".Lr5alp_v16"], __th_81);
  const __th_83 = cons([sym("ldr-x"), 1n, 31n, 152n], __th_82);
  const __th_84 = cons([sym("add-i"), 1n, 1n, 12n], __th_83);
  const __th_85 = cons([sym("bl"), ".Lr5alp_v16"], __th_84);
  const __th_86 = cons([sym("b"), ".Lr5alp_hy"], __th_85);
  const __th_87 = cons([sym("lbl"), ".Lr5alp_hgo"], __th_86);
  const __th_88 = cons([sym("cbnz"), 22n, ".Lr5alp_hy"], __th_87);
  const __th_89 = cons([sym("b"), ".Lr5alp_huv"], __th_88);
  const __th_90 = xaR5aLpf16HEdges(__th_89);
  const __th_91 = cons([sym("lbl"), ".Lr5alp_xnx"], __th_90);
  const __th_92 = cons([sym("ldr-x"), 6n, 31n, 136n], __th_91);
  const __th_93 = cons([sym("add-i"), 6n, 6n, 1n], __th_92);
  const __th_94 = cons([sym("str-x"), 6n, 31n, 136n], __th_93);
  const __th_95 = cons([sym("b"), ".Lr5alp_xlp"], __th_94);
  const __th_96 = cons([sym("lbl"), ".Lr5alp_ynx"], __th_95);
  const __th_97 = cons([sym("ldr-x"), 6n, 31n, 128n], __th_96);
  const __th_98 = cons([sym("add-i"), 6n, 6n, 1n], __th_97);
  const __th_99 = cons([sym("str-x"), 6n, 31n, 128n], __th_98);
  const __th_100 = cons([sym("b"), ".Lr5alp_ylp"], __th_99);
  const __th_101 = cons([sym("lbl"), ".Lr5alp_dn"], __th_100);
  const __th_102 = xaR5aLpf16SpRegs(sym("ldr-x"), 19n, 27n, 160n, __th_101);
  const __th_103 = cons([sym("ldr-x"), 30n, 31n, 232n], __th_102);
  const __th_104 = cons([sym("add-i"), 31n, 31n, 240n], __th_103);
  const __th_105 = cons([sym("movz"), 0n, 1n, 0n], __th_104);
  const __th_106 = cons([sym("b"), ".Lr5l_exit"], __th_105);
  const __th_107 = xaR5aLpf16CoreAndTr(__th_106);
  return xaR5aLpf16VSub(__th_107);
}

/** Emit 100% branchless ARMv8 VP8 bool bit decode returning 0/1 in x2 using `subs` + `csel` + `clz`. Clobbers x0, x1, x2, x6. */
// local
function xaR5aVp8BoolVal(pfx: unknown, acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = cons([sym("mul"), 0n, 0n, 25n], __th_1);
  const __th_3 = cons([sym("ubfm"), 0n, 0n, 8n, 63n], __th_2);
  const __th_4 = cons([sym("add-i"), 1n, 0n, 1n], __th_3);
  const __th_5 = cons([sym("sub-r"), 6n, 25n, 0n], __th_4);
  const __th_6 = cons([sym("raw-u32"), 3942769410n], __th_5);
  const __th_7 = cons([sym("csel"), 24n, 2n, 24n, "hs"], __th_6);
  const __th_8 = cons([sym("csel"), 25n, 6n, 1n, "hs"], __th_7);
  const __th_9 = cons([sym("cset"), 2n, "hs"], __th_8);
  const __th_10 = cons([sym("raw-u32"), 1522537249n], __th_9);
  const __th_11 = cons([sym("sub-i"), 1n, 1n, 24n], __th_10);
  const __th_12 = cons([sym("lslv"), 25n, 25n, 1n], __th_11);
  const __th_13 = cons([sym("sub-i"), 25n, 25n, 1n], __th_12);
  const __th_14 = cons([sym("lslv"), 24n, 24n, 1n], __th_13);
  return cons([sym("sub-r"), 26n, 26n, 1n], __th_14);
}

/**
 * Emit exact RFC 6386 single-block VP8 token decoder `.Lr5a_vf_dec` (straight-line fallthrough on EOB=1 -> ZERO=1 -> ONE=0 -> sign -> cblp!).
 * Inputs: x3=cptr, x4=dq_dc, x5=dq_ac, x8=first_k(0/1), x9=ctx*11, x10=probs_base, x15=bands33, x16=zz,
 * x20=v8tab, x22=s_lim, x23=src_p, x24=val, x25=rng_m1, x26=bits. Returns eob in x8 via `.Lr5a_vf_bret` (or `.Lr5a_vf_eof`).
 */
// local
function xaR5aVp8DecBlk(acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = cons([sym("lbl"), ".Lr5a_vf_dec"], __th_1);
  const __th_3 = xaR5aVp8Refill(22n, ".Lr5a_vf_eof", ".Lr5a_vd_rff", __th_2);
  const __th_4 = cons([sym("ldr-rb"), 7n, 15n, 8n, 0n], __th_3);
  const __th_5 = cons([sym("add-r"), 7n, 7n, 9n], __th_4);
  const __th_6 = cons([sym("add-r"), 7n, 7n, 10n], __th_5);
  const __th_7 = cons([sym("ldr-b"), 0n, 7n, 0n], __th_6);
  const __th_8 = xaR5aVp8BitJ0(".Lr5a_vf_emp", ".Lr5a_vd_pzf", __th_7);
  const __th_9 = cons([sym("stp-off"), 31n, 31n, 3n, 0n], __th_8);
  const __th_10 = cons([sym("stp-off"), 31n, 31n, 3n, 2n], __th_9);
  const __th_11 = cons([sym("lbl"), ".Lr5a_vd_cbpa"], __th_10);
  const __th_12 = cons([sym("ldr-b"), 0n, 7n, 1n], __th_11);
  const __th_13 = xaR5aVp8BitJ0(".Lr5a_vd_cbz", ".Lr5a_vd_pzb", __th_12);
  const __th_14 = cons([sym("ldr-b"), 0n, 7n, 2n], __th_13);
  const __th_15 = xaR5aVp8BitJ1(".Lr5a_vd_cbgea", ".Lr5a_vd_pzc", __th_14);
  const __th_16 = cons([sym("movz"), 9n, 11n, 0n], __th_15);
  const __th_17 = cons([sym("cmp-i"), 8n, 0n], __th_16);
  const __th_18 = cons([sym("csel"), 11n, 4n, 5n, "eq"], __th_17);
  const __th_19 = cons([sym("lbl"), ".Lr5a_vd_rfo"], __th_18);
  const __th_20 = cons([sym("add-i"), 6n, 25n, 2n], __th_19);
  const __th_21 = cons([sym("ubfm"), 6n, 6n, 1n, 63n], __th_20);
  const __th_22 = cons([sym("sub-i"), 0n, 25n, 1n], __th_21);
  const __th_23 = cons([sym("raw-u32"), 3943097089n], __th_22);
  const __th_24 = cons([sym("csel"), 24n, 1n, 24n, "hs"], __th_23);
  const __th_25 = cons([sym("csel"), 25n, 0n, 25n, "hs"], __th_24);
  const __th_26 = cons([sym("orr-bm"), 25n, 25n, 0n, 0n], __th_25);
  const __th_27 = cons([sym("csneg"), 11n, 11n, 11n, "lo"], __th_26);
  const __th_28 = cons([sym("add-r"), 24n, 24n, 24n], __th_27);
  const __th_29 = cons([sym("sub-i"), 26n, 26n, 1n], __th_28);
  const __th_30 = cons([sym("ldr-rb"), 6n, 16n, 8n, 0n], __th_29);
  const __th_31 = cons([sym("add-r-lsl"), 2n, 3n, 6n, 1n], __th_30);
  const __th_32 = cons([sym("str-h"), 11n, 2n, 0n], __th_31);
  const __th_33 = cons([sym("add-i"), 8n, 8n, 1n], __th_32);
  const __th_34 = cons([sym("lbl"), ".Lr5a_vd_cblp"], __th_33);
  const __th_35 = cons([sym("cmp-i"), 8n, 16n], __th_34);
  const __th_36 = cons([sym("bcond"), "hs", ".Lr5a_vf_bret"], __th_35);
  const __th_37 = xaR5aVp8Refill(22n, ".Lr5a_vf_eof", ".Lr5a_vd_rfa", __th_36);
  const __th_38 = cons([sym("ldr-rb"), 7n, 15n, 8n, 0n], __th_37);
  const __th_39 = cons([sym("add-r"), 7n, 7n, 9n], __th_38);
  const __th_40 = cons([sym("add-r"), 7n, 7n, 10n], __th_39);
  const __th_41 = cons([sym("ldr-b"), 0n, 7n, 0n], __th_40);
  const __th_42 = xaR5aVp8BitJ0(".Lr5a_vf_bret", ".Lr5a_vd_pza", __th_41);
  const __th_43 = cons([sym("b"), ".Lr5a_vd_cbpa"], __th_42);
  const __th_44 = cons([sym("lbl"), ".Lr5a_vd_cbz"], __th_43);
  const __th_45 = cons([sym("add-i"), 8n, 8n, 1n], __th_44);
  const __th_46 = cons([sym("cmp-i"), 8n, 16n], __th_45);
  const __th_47 = cons([sym("bcond"), "hs", ".Lr5a_vf_bret"], __th_46);
  const __th_48 = xaR5aVp8Refill(15n, ".Lr5a_vf_eof", ".Lr5a_vd_rfe", __th_47);
  const __th_49 = cons([sym("ldr-rb"), 7n, 15n, 8n, 0n], __th_48);
  const __th_50 = cons([sym("add-r"), 7n, 7n, 10n], __th_49);
  const __th_51 = cons([sym("b"), ".Lr5a_vd_cbpa"], __th_50);
  const __th_52 = cons([sym("lbl"), ".Lr5a_vd_rf32"], __th_51);
  const __th_53 = cons([sym("cmp-r"), 23n, 22n], __th_52);
  const __th_54 = cons([sym("bcond"), "hi", ".Lr5a_vf_eof"], __th_53);
  const __th_55 = cons([sym("ldr-w"), 0n, 23n, 0n], __th_54);
  const __th_56 = cons([sym("raw-u32"), 1522534400n], __th_55);
  const __th_57 = cons([sym("movz"), 1n, 24n, 0n], __th_56);
  const __th_58 = cons([sym("sub-r"), 1n, 1n, 26n], __th_57);
  const __th_59 = cons([sym("lslv"), 0n, 0n, 1n], __th_58);
  const __th_60 = cons([sym("orr-r"), 24n, 24n, 0n], __th_59);
  const __th_61 = cons([sym("add-i"), 26n, 26n, 32n], __th_60);
  const __th_62 = cons([sym("add-i"), 23n, 23n, 4n], __th_61);
  const __th_63 = cons([sym("ret")], __th_62);
  const __th_64 = cons([sym("lbl"), ".Lr5a_vd_cbgea"], __th_63);
  const __th_65 = cons([sym("movz"), 9n, 22n, 0n], __th_64);
  const __th_66 = xaR5aVp8RefillC(22n, ".Lr5a_vd_rfg", __th_65);
  const __th_67 = cons([sym("ldr-b"), 0n, 7n, 3n], __th_66);
  const __th_68 = xaR5aVp8BitJ0(".Lr5a_vd_cbtfa", ".Lr5a_vd_pda", __th_67);
  const __th_69 = cons([sym("b"), ".Lr5a_vd_cbgeb"], __th_68);
  const __th_70 = cons([sym("lbl"), ".Lr5a_vd_cbtfa"], __th_69);
  const __th_71 = cons([sym("ldr-b"), 0n, 7n, 4n], __th_70);
  const __th_72 = xaR5aVp8BitJ0(".Lr5a_vd_cbtw", ".Lr5a_vd_pdb", __th_71);
  const __th_73 = cons([sym("ldr-b"), 0n, 7n, 5n], __th_72);
  const __th_74 = cons([sym("b"), ".Lr5a_vd_cbtf"], __th_73);
  const __th_75 = cons([sym("lbl"), ".Lr5a_vd_cbtw"], __th_74);
  const __th_76 = cons([sym("movz"), 11n, 2n, 0n], __th_75);
  const __th_77 = cons([sym("b"), ".Lr5a_vd_sign"], __th_76);
  const __th_78 = cons([sym("lbl"), ".Lr5a_vd_cbtf"], __th_77);
  const __th_79 = xaR5aVp8BoolVal(".Lr5a_vd_pdc", __th_78);
  const __th_80 = cons([sym("add-i"), 11n, 2n, 3n], __th_79);
  const __th_81 = cons([sym("b"), ".Lr5a_vd_sign"], __th_80);
  const __th_82 = cons([sym("lbl"), ".Lr5a_vd_cbgeb"], __th_81);
  const __th_83 = xaR5aVp8RefillC(22n, ".Lr5a_vd_rfb", __th_82);
  const __th_84 = cons([sym("ldr-b"), 0n, 7n, 6n], __th_83);
  const __th_85 = xaR5aVp8BitJ0(".Lr5a_vd_cbfx", ".Lr5a_vd_pdd", __th_84);
  const __th_86 = cons([sym("b"), ".Lr5a_vd_cbcat"], __th_85);
  const __th_87 = cons([sym("lbl"), ".Lr5a_vd_cbfx"], __th_86);
  const __th_88 = cons([sym("ldr-b"), 0n, 7n, 7n], __th_87);
  const __th_89 = xaR5aVp8BitJ0(".Lr5a_vd_cbfs", ".Lr5a_vd_pde", __th_88);
  const __th_90 = cons([sym("b"), ".Lr5a_vd_cbst"], __th_89);
  const __th_91 = cons([sym("lbl"), ".Lr5a_vd_cbfs"], __th_90);
  const __th_92 = cons([sym("movz"), 0n, 159n, 0n], __th_91);
  const __th_93 = xaR5aVp8BoolVal(".Lr5a_vd_pdf", __th_92);
  const __th_94 = cons([sym("add-i"), 11n, 2n, 5n], __th_93);
  const __th_95 = cons([sym("b"), ".Lr5a_vd_sign"], __th_94);
  const __th_96 = cons([sym("lbl"), ".Lr5a_vd_cbst"], __th_95);
  const __th_97 = xaR5aVp8RefillC(22n, ".Lr5a_vd_rfh", __th_96);
  const __th_98 = cons([sym("movz"), 0n, 165n, 0n], __th_97);
  const __th_99 = xaR5aVp8BoolVal(".Lr5a_vd_c2a", __th_98);
  const __th_100 = cons([sym("add-r"), 11n, 2n, 2n], __th_99);
  const __th_101 = cons([sym("add-i"), 11n, 11n, 7n], __th_100);
  const __th_102 = cons([sym("movz"), 0n, 145n, 0n], __th_101);
  const __th_103 = xaR5aVp8BoolVal(".Lr5a_vd_c2b", __th_102);
  const __th_104 = cons([sym("add-r"), 11n, 11n, 2n], __th_103);
  const __th_105 = cons([sym("b"), ".Lr5a_vd_sign"], __th_104);
  const __th_106 = cons([sym("lbl"), ".Lr5a_vd_cbcat"], __th_105);
  const __th_107 = cons([sym("ldr-b"), 0n, 7n, 8n], __th_106);
  const __th_108 = xaR5aVp8BoolVal(".Lr5a_vd_cca", __th_107);
  const __th_109 = cons([sym("mov-rr"), 12n, 2n], __th_108);
  const __th_110 = cons([sym("add-r"), 7n, 7n, 2n], __th_109);
  const __th_111 = cons([sym("ldr-b"), 0n, 7n, 9n], __th_110);
  const __th_112 = xaR5aVp8BoolVal(".Lr5a_vd_ccb", __th_111);
  const __th_113 = cons([sym("add-r-lsl"), 12n, 2n, 12n, 1n], __th_112);
  const __th_114 = cons([sym("cbnz"), 12n, ".Lr5a_vd_ctb"], __th_113);
  const __th_115 = cons([sym("movz"), 7n, 1376n, 0n], __th_114);
  const __th_116 = cons([sym("movz"), 13n, 3n, 0n], __th_115);
  const __th_117 = cons([sym("movz"), 14n, 11n, 0n], __th_116);
  const __th_118 = cons([sym("b"), ".Lr5a_vd_ctgo"], __th_117);
  const __th_119 = cons([sym("lbl"), ".Lr5a_vd_ctb"], __th_118);
  const __th_120 = cons([sym("cmp-i"), 12n, 1n], __th_119);
  const __th_121 = cons([sym("bcond"), "ne", ".Lr5a_vd_ctc"], __th_120);
  const __th_122 = cons([sym("movz"), 7n, 1380n, 0n], __th_121);
  const __th_123 = cons([sym("movz"), 13n, 4n, 0n], __th_122);
  const __th_124 = cons([sym("movz"), 14n, 19n, 0n], __th_123);
  const __th_125 = cons([sym("b"), ".Lr5a_vd_ctgo"], __th_124);
  const __th_126 = cons([sym("lbl"), ".Lr5a_vd_ctc"], __th_125);
  const __th_127 = cons([sym("cmp-i"), 12n, 2n], __th_126);
  const __th_128 = cons([sym("bcond"), "ne", ".Lr5a_vd_ctd"], __th_127);
  const __th_129 = cons([sym("movz"), 7n, 1384n, 0n], __th_128);
  const __th_130 = cons([sym("movz"), 13n, 5n, 0n], __th_129);
  const __th_131 = cons([sym("movz"), 14n, 35n, 0n], __th_130);
  const __th_132 = cons([sym("b"), ".Lr5a_vd_ctgo"], __th_131);
  const __th_133 = cons([sym("lbl"), ".Lr5a_vd_ctd"], __th_132);
  const __th_134 = cons([sym("movz"), 7n, 1392n, 0n], __th_133);
  const __th_135 = cons([sym("movz"), 13n, 11n, 0n], __th_134);
  const __th_136 = cons([sym("movz"), 14n, 67n, 0n], __th_135);
  const __th_137 = cons([sym("lbl"), ".Lr5a_vd_ctgo"], __th_136);
  const __th_138 = cons([sym("add-r"), 7n, 7n, 20n], __th_137);
  const __th_139 = cons([sym("movz"), 11n, 0n, 0n], __th_138);
  const __th_140 = cons([sym("lbl"), ".Lr5a_vd_ctlp"], __th_139);
  const __th_141 = cons([sym("cbz"), 13n, ".Lr5a_vd_ctdn"], __th_140);
  const __th_142 = cons([sym("sub-i"), 13n, 13n, 1n], __th_141);
  const __th_143 = xaR5aVp8RefillC(22n, ".Lr5a_vd_rfc", __th_142);
  const __th_144 = cons([sym("ldr-b"), 0n, 7n, 0n], __th_143);
  const __th_145 = cons([sym("add-i"), 7n, 7n, 1n], __th_144);
  const __th_146 = xaR5aVp8BoolVal(".Lr5a_vd_ctb1", __th_145);
  const __th_147 = cons([sym("add-r-lsl"), 11n, 2n, 11n, 1n], __th_146);
  const __th_148 = cons([sym("b"), ".Lr5a_vd_ctlp"], __th_147);
  const __th_149 = cons([sym("lbl"), ".Lr5a_vd_ctdn"], __th_148);
  const __th_150 = cons([sym("add-r"), 11n, 11n, 14n], __th_149);
  const __th_151 = cons([sym("lbl"), ".Lr5a_vd_sign"], __th_150);
  const __th_152 = xaR5aVp8RefillC(1n, ".Lr5a_vd_rfd", __th_151);
  const __th_153 = cons([sym("cmp-i"), 8n, 0n], __th_152);
  const __th_154 = cons([sym("csel"), 0n, 4n, 5n, "eq"], __th_153);
  const __th_155 = cons([sym("mul"), 11n, 11n, 0n], __th_154);
  return cons([sym("b"), ".Lr5a_vd_rfo"], __th_155);
}

/** Emit in-register 4x4 s32 NEON transpose on v0..v3 using caller-saved v4..v7 scratch. */
// local
function xaR5aVp8Trn4(acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = cons(xaR4aR3(1317021696n, 4n, 0n, 1n), __th_1);
  const __th_3 = cons(xaR4aR3(1317038080n, 5n, 0n, 1n), __th_2);
  const __th_4 = cons(xaR4aR3(1317021696n, 6n, 2n, 3n), __th_3);
  const __th_5 = cons(xaR4aR3(1317038080n, 7n, 2n, 3n), __th_4);
  const __th_6 = cons(xaR4aR3(1321216000n, 0n, 4n, 6n), __th_5);
  const __th_7 = cons(xaR4aR3(1321216000n, 1n, 5n, 7n), __th_6);
  const __th_8 = cons(xaR4aR3(1321232384n, 2n, 4n, 6n), __th_7);
  return cons(xaR4aR3(1321232384n, 3n, 5n, 7n), __th_8);
}

/** Emit overflow-free 64-bit widening multiply-shift-right-16: `vd.4s = (vn.4s * vc.4s) >> 16` via smull/smull2 + shrn/shrn2. */
// local
function xaR5aVp8Smul16(vd: unknown, vn: unknown, vc: unknown, acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = cons(xaR4aR3(245415936n, 16n, vn, vc), __th_1);
  const __th_3 = cons(xaR4aR3(1319157760n, 17n, vn, vc), __th_2);
  const __th_4 = cons(xaR4aR2(254837760n, vd, 16n), __th_3);
  return cons(xaR4aR2(1328579584n, vd, 17n), __th_4);
}

/**
 * Emit exact RFC 6386 4x4 VP8 IDCT add `.Lr5a_vi_sub(x0=cptr, x1=dst, x2=stride, x3=eob)`.
 * Frameless NEON DC-only fast path (eob <= 1) + ZERO-STACK 4-wide NEON full IDCT (exact for all i16 [-32768..32767]!).
 */
// local
function xaR5aVp8IdctOne(acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = cons([sym("lbl"), ".Lr5a_vi_sub"], __th_1);
  const __th_3 = cons([sym("ldr-h"), 4n, 0n, 0n], __th_2);
  const __th_4 = cons([sym("sbfm"), 4n, 4n, 0n, 15n], __th_3);
  const __th_5 = cons([sym("cmp-i"), 3n, 1n], __th_4);
  const __th_6 = cons([sym("bcond"), "gt", ".Lr5a_vi_full"], __th_5);
  const __th_7 = cons([sym("add-i"), 4n, 4n, 4n], __th_6);
  const __th_8 = cons([sym("sbfm"), 4n, 4n, 3n, 63n], __th_7);
  const __th_9 = cons([sym("cbz"), 4n, ".Lr5a_vi_zret"], __th_8);
  const __th_10 = cons([sym("mov-rr"), 5n, 1n], __th_9);
  const __th_11 = cons([sym("ldr-w"), 6n, 5n, 0n], __th_10);
  const __th_12 = cons([sym("add-r"), 5n, 5n, 2n], __th_11);
  const __th_13 = cons([sym("ldr-w"), 7n, 5n, 0n], __th_12);
  const __th_14 = cons([sym("orr-r-lsl"), 6n, 6n, 7n, 32n], __th_13);
  const __th_15 = cons([sym("add-r"), 5n, 5n, 2n], __th_14);
  const __th_16 = cons([sym("ldr-w"), 7n, 5n, 0n], __th_15);
  const __th_17 = cons([sym("add-r"), 5n, 5n, 2n], __th_16);
  const __th_18 = cons([sym("ldr-w"), 8n, 5n, 0n], __th_17);
  const __th_19 = cons([sym("orr-r-lsl"), 7n, 7n, 8n, 32n], __th_18);
  const __th_20 = cons([sym("raw-u32"), 1308757121n], __th_19);
  const __th_21 = cons([sym("raw-u32"), 2657550528n], __th_20);
  const __th_22 = cons([sym("raw-u32"), 2657550562n], __th_21);
  const __th_23 = cons([sym("raw-u32"), 789095424n], __th_22);
  const __th_24 = cons([sym("raw-u32"), 789095490n], __th_23);
  const __th_25 = cons([sym("raw-u32"), 1314982912n], __th_24);
  const __th_26 = cons([sym("raw-u32"), 1314982978n], __th_25);
  const __th_27 = cons([sym("raw-u32"), 773924864n], __th_26);
  const __th_28 = cons([sym("raw-u32"), 1847666752n], __th_27);
  const __th_29 = cons([sym("raw-u32"), 1309162502n], __th_28);
  const __th_30 = cons([sym("raw-u32"), 1310211079n], __th_29);
  const __th_31 = cons([sym("str-w"), 6n, 1n, 0n], __th_30);
  const __th_32 = cons([sym("ubfm"), 6n, 6n, 32n, 63n], __th_31);
  const __th_33 = cons([sym("add-r"), 1n, 1n, 2n], __th_32);
  const __th_34 = cons([sym("str-w"), 6n, 1n, 0n], __th_33);
  const __th_35 = cons([sym("add-r"), 1n, 1n, 2n], __th_34);
  const __th_36 = cons([sym("str-w"), 7n, 1n, 0n], __th_35);
  const __th_37 = cons([sym("ubfm"), 7n, 7n, 32n, 63n], __th_36);
  const __th_38 = cons([sym("add-r"), 1n, 1n, 2n], __th_37);
  const __th_39 = cons([sym("str-w"), 7n, 1n, 0n], __th_38);
  const __th_40 = cons([sym("lbl"), ".Lr5a_vi_zret"], __th_39);
  const __th_41 = cons([sym("ret")], __th_40);
  const __th_42 = cons([sym("lbl"), ".Lr5a_vi_full"], __th_41);
  const __th_43 = cons([sym("ldr-q"), 0n, 0n, 0n], __th_42);
  const __th_44 = cons([sym("ldr-q"), 2n, 0n, 16n], __th_43);
  const __th_45 = cons(xaR4aR2(1326490624n, 1n, 0n), __th_44);
  const __th_46 = cons(xaR4aR2(252748800n, 0n, 0n), __th_45);
  const __th_47 = cons(xaR4aR2(1326490624n, 3n, 2n), __th_46);
  const __th_48 = cons(xaR4aR2(252748800n, 2n, 2n), __th_47);
  const __th_49 = cons([sym("v-add"), sym("s4"), 4n, 0n, 2n], __th_48);
  const __th_50 = cons([sym("v-sub"), sym("s4"), 5n, 0n, 2n], __th_49);
  const __th_51 = cons([sym("v-mul"), sym("s4"), 6n, 1n, 25n], __th_50);
  const __th_52 = cons([sym("v-sshr"), sym("s4"), 6n, 6n, 16n], __th_51);
  const __th_53 = cons([sym("v-mul"), sym("s4"), 7n, 3n, 24n], __th_52);
  const __th_54 = cons([sym("v-sshr"), sym("s4"), 7n, 7n, 16n], __th_53);
  const __th_55 = cons([sym("v-add"), sym("s4"), 7n, 7n, 3n], __th_54);
  const __th_56 = cons([sym("v-sub"), sym("s4"), 6n, 6n, 7n], __th_55);
  const __th_57 = cons([sym("v-mul"), sym("s4"), 7n, 1n, 24n], __th_56);
  const __th_58 = cons([sym("v-sshr"), sym("s4"), 7n, 7n, 16n], __th_57);
  const __th_59 = cons([sym("v-add"), sym("s4"), 7n, 7n, 1n], __th_58);
  const __th_60 = cons([sym("v-mul"), sym("s4"), 16n, 3n, 25n], __th_59);
  const __th_61 = cons([sym("v-sshr"), sym("s4"), 16n, 16n, 16n], __th_60);
  const __th_62 = cons([sym("v-add"), sym("s4"), 7n, 7n, 16n], __th_61);
  const __th_63 = cons([sym("v-add"), sym("s4"), 0n, 4n, 7n], __th_62);
  const __th_64 = cons([sym("v-add"), sym("s4"), 1n, 5n, 6n], __th_63);
  const __th_65 = cons([sym("v-sub"), sym("s4"), 2n, 5n, 6n], __th_64);
  const __th_66 = cons([sym("v-sub"), sym("s4"), 3n, 4n, 7n], __th_65);
  const __th_67 = xaR5aVp8Trn4(__th_66);
  const __th_68 = cons([sym("v-add"), sym("s4"), 0n, 0n, 26n], __th_67);
  const __th_69 = cons([sym("v-add"), sym("s4"), 4n, 0n, 2n], __th_68);
  const __th_70 = cons([sym("v-sub"), sym("s4"), 5n, 0n, 2n], __th_69);
  const __th_71 = xaR5aVp8Smul16(6n, 1n, 25n, __th_70);
  const __th_72 = xaR5aVp8Smul16(7n, 3n, 24n, __th_71);
  const __th_73 = cons([sym("v-add"), sym("s4"), 7n, 7n, 3n], __th_72);
  const __th_74 = cons([sym("v-sub"), sym("s4"), 6n, 6n, 7n], __th_73);
  const __th_75 = xaR5aVp8Smul16(7n, 1n, 24n, __th_74);
  const __th_76 = cons([sym("v-add"), sym("s4"), 7n, 7n, 1n], __th_75);
  const __th_77 = xaR5aVp8Smul16(18n, 3n, 25n, __th_76);
  const __th_78 = cons([sym("v-add"), sym("s4"), 7n, 7n, 18n], __th_77);
  const __th_79 = cons([sym("v-add"), sym("s4"), 0n, 4n, 7n], __th_78);
  const __th_80 = cons([sym("v-sshr"), sym("s4"), 0n, 0n, 3n], __th_79);
  const __th_81 = cons([sym("v-add"), sym("s4"), 1n, 5n, 6n], __th_80);
  const __th_82 = cons([sym("v-sshr"), sym("s4"), 1n, 1n, 3n], __th_81);
  const __th_83 = cons([sym("v-sub"), sym("s4"), 2n, 5n, 6n], __th_82);
  const __th_84 = cons([sym("v-sshr"), sym("s4"), 2n, 2n, 3n], __th_83);
  const __th_85 = cons([sym("v-sub"), sym("s4"), 3n, 4n, 7n], __th_84);
  const __th_86 = cons([sym("v-sshr"), sym("s4"), 3n, 3n, 3n], __th_85);
  const __th_87 = xaR5aVp8Trn4(__th_86);
  const __th_88 = cons(xaR4aR2(241256448n, 0n, 0n), __th_87);
  const __th_89 = cons(xaR4aR2(1314998272n, 0n, 1n), __th_88);
  const __th_90 = cons(xaR4aR2(241256448n, 2n, 2n), __th_89);
  const __th_91 = cons(xaR4aR2(1314998272n, 2n, 3n), __th_90);
  const __th_92 = cons([sym("mov-rr"), 5n, 1n], __th_91);
  const __th_93 = cons([sym("ldr-w"), 6n, 5n, 0n], __th_92);
  const __th_94 = cons([sym("add-r"), 5n, 5n, 2n], __th_93);
  const __th_95 = cons([sym("ldr-w"), 7n, 5n, 0n], __th_94);
  const __th_96 = cons([sym("orr-r-lsl"), 6n, 6n, 7n, 32n], __th_95);
  const __th_97 = cons([sym("add-r"), 5n, 5n, 2n], __th_96);
  const __th_98 = cons([sym("ldr-w"), 7n, 5n, 0n], __th_97);
  const __th_99 = cons([sym("add-r"), 5n, 5n, 2n], __th_98);
  const __th_100 = cons([sym("ldr-w"), 8n, 5n, 0n], __th_99);
  const __th_101 = cons([sym("orr-r-lsl"), 7n, 7n, 8n, 32n], __th_100);
  const __th_102 = cons(xaR4aR2(2657550336n, 4n, 6n), __th_101);
  const __th_103 = cons(xaR4aR2(1310202880n, 4n, 7n), __th_102);
  const __th_104 = cons(xaR4aR2(1862837248n, 5n, 4n), __th_103);
  const __th_105 = cons(xaR4aR2(789095424n, 4n, 4n), __th_104);
  const __th_106 = cons(xaR4aR3(1314917376n, 4n, 4n, 0n), __th_105);
  const __th_107 = cons(xaR4aR3(1314917376n, 5n, 5n, 2n), __th_106);
  const __th_108 = cons(xaR4aR2(773924864n, 4n, 4n), __th_107);
  const __th_109 = cons(xaR4aR2(1847666688n, 4n, 5n), __th_108);
  const __th_110 = cons([sym("v-umov-d"), 6n, 4n, 0n], __th_109);
  const __th_111 = cons([sym("v-umov-d"), 7n, 4n, 1n], __th_110);
  const __th_112 = cons([sym("str-w"), 6n, 1n, 0n], __th_111);
  const __th_113 = cons([sym("ubfm"), 6n, 6n, 32n, 63n], __th_112);
  const __th_114 = cons([sym("add-r"), 1n, 1n, 2n], __th_113);
  const __th_115 = cons([sym("str-w"), 6n, 1n, 0n], __th_114);
  const __th_116 = cons([sym("add-r"), 1n, 1n, 2n], __th_115);
  const __th_117 = cons([sym("str-w"), 7n, 1n, 0n], __th_116);
  const __th_118 = cons([sym("ubfm"), 7n, 7n, 32n, 63n], __th_117);
  const __th_119 = cons([sym("add-r"), 1n, 1n, 2n], __th_118);
  const __th_120 = cons([sym("str-w"), 7n, 1n, 0n], __th_119);
  return cons([sym("ret")], __th_120);
}

/**
 * Emit exact RFC 6386 16x16 & 8x8 VP8 intra predictor `.Lr5a_psq(x0=mode, x1=dst, x2=stride, x3=sz, x4=has_top, x5=has_left)`.
 * Vectorized ARMv8.0 NEON DC top sum (`uaddlv`), 16B/8B fill/V/H stores, and branchless NEON `TM_PRED`!
 */
// local
function xaR5aVp8PredSq(acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = cons([sym("lbl"), ".Lr5a_psq"], __th_1);
  const __th_3 = cons([sym("cbnz"), 0n, ".Lr5a_ps_nv"], __th_2);
  const __th_4 = cons([sym("orr-r"), 6n, 4n, 5n], __th_3);
  const __th_5 = cons([sym("cbnz"), 6n, ".Lr5a_ps_dcs"], __th_4);
  const __th_6 = cons([sym("movz"), 0n, 128n, 0n], __th_5);
  const __th_7 = cons([sym("b"), ".Lr5a_ps_fill"], __th_6);
  const __th_8 = cons([sym("lbl"), ".Lr5a_ps_dcs"], __th_7);
  const __th_9 = cons([sym("movz"), 0n, 0n, 0n], __th_8);
  const __th_10 = cons([sym("cbz"), 4n, ".Lr5a_ps_dcl"], __th_9);
  const __th_11 = cons([sym("sub-r"), 6n, 1n, 2n], __th_10);
  const __th_12 = cons([sym("cmp-i"), 3n, 16n], __th_11);
  const __th_13 = cons([sym("bcond"), "ne", ".Lr5a_ps_dct8"], __th_12);
  const __th_14 = cons([sym("ldr-q"), 0n, 6n, 0n], __th_13);
  const __th_15 = cons(xaR4aR2(1848653824n, 0n, 0n), __th_14);
  const __th_16 = cons([sym("v-umov-h"), 0n, 0n, 0n], __th_15);
  const __th_17 = cons([sym("b"), ".Lr5a_ps_dcl"], __th_16);
  const __th_18 = cons([sym("lbl"), ".Lr5a_ps_dct8"], __th_17);
  const __th_19 = cons([sym("ldr-d"), 0n, 6n, 0n], __th_18);
  const __th_20 = cons(xaR4aR2(774912000n, 0n, 0n), __th_19);
  const __th_21 = cons([sym("v-umov-h"), 0n, 0n, 0n], __th_20);
  const __th_22 = cons([sym("lbl"), ".Lr5a_ps_dcl"], __th_21);
  const __th_23 = cons([sym("cbz"), 5n, ".Lr5a_ps_dcd"], __th_22);
  const __th_24 = cons([sym("sub-i"), 6n, 1n, 1n], __th_23);
  const __th_25 = cons([sym("mov-rr"), 7n, 3n], __th_24);
  const __th_26 = cons([sym("lbl"), ".Lr5a_ps_dclp"], __th_25);
  const __th_27 = cons([sym("ldr-b"), 8n, 6n, 0n], __th_26);
  const __th_28 = cons([sym("add-r"), 0n, 0n, 8n], __th_27);
  const __th_29 = cons([sym("add-r"), 6n, 6n, 2n], __th_28);
  const __th_30 = cons([sym("sub-i"), 7n, 7n, 1n], __th_29);
  const __th_31 = cons([sym("cbnz"), 7n, ".Lr5a_ps_dclp"], __th_30);
  const __th_32 = cons([sym("lbl"), ".Lr5a_ps_dcd"], __th_31);
  const __th_33 = cons([sym("and-r"), 6n, 4n, 5n], __th_32);
  const __th_34 = cons([sym("cbz"), 6n, ".Lr5a_ps_dco"], __th_33);
  const __th_35 = cons([sym("add-r"), 0n, 0n, 3n], __th_34);
  const __th_36 = cons([sym("movz"), 6n, 4n, 0n], __th_35);
  const __th_37 = cons([sym("cmp-i"), 3n, 16n], __th_36);
  const __th_38 = cons([sym("bcond"), "ne", ".Lr5a_ps_sh"], __th_37);
  const __th_39 = cons([sym("movz"), 6n, 5n, 0n], __th_38);
  const __th_40 = cons([sym("b"), ".Lr5a_ps_sh"], __th_39);
  const __th_41 = cons([sym("lbl"), ".Lr5a_ps_dco"], __th_40);
  const __th_42 = cons([sym("ubfm"), 7n, 3n, 1n, 63n], __th_41);
  const __th_43 = cons([sym("add-r"), 0n, 0n, 7n], __th_42);
  const __th_44 = cons([sym("movz"), 6n, 3n, 0n], __th_43);
  const __th_45 = cons([sym("cmp-i"), 3n, 16n], __th_44);
  const __th_46 = cons([sym("bcond"), "ne", ".Lr5a_ps_sh"], __th_45);
  const __th_47 = cons([sym("movz"), 6n, 4n, 0n], __th_46);
  const __th_48 = cons([sym("lbl"), ".Lr5a_ps_sh"], __th_47);
  const __th_49 = cons([sym("lsrv"), 0n, 0n, 6n], __th_48);
  const __th_50 = cons([sym("lbl"), ".Lr5a_ps_fill"], __th_49);
  const __th_51 = cons([sym("v-dup-gpr"), sym("b16"), 0n, 0n], __th_50);
  const __th_52 = cons([sym("mov-rr"), 6n, 1n], __th_51);
  const __th_53 = cons([sym("mov-rr"), 7n, 3n], __th_52);
  const __th_54 = cons([sym("cmp-i"), 3n, 16n], __th_53);
  const __th_55 = cons([sym("bcond"), "ne", ".Lr5a_ps_f8"], __th_54);
  const __th_56 = cons([sym("lbl"), ".Lr5a_ps_f16"], __th_55);
  const __th_57 = cons([sym("str-q"), 0n, 6n, 0n], __th_56);
  const __th_58 = cons([sym("add-r"), 6n, 6n, 2n], __th_57);
  const __th_59 = cons([sym("sub-i"), 7n, 7n, 1n], __th_58);
  const __th_60 = cons([sym("cbnz"), 7n, ".Lr5a_ps_f16"], __th_59);
  const __th_61 = cons([sym("ret")], __th_60);
  const __th_62 = cons([sym("lbl"), ".Lr5a_ps_f8"], __th_61);
  const __th_63 = cons([sym("str-d"), 0n, 6n, 0n], __th_62);
  const __th_64 = cons([sym("add-r"), 6n, 6n, 2n], __th_63);
  const __th_65 = cons([sym("sub-i"), 7n, 7n, 1n], __th_64);
  const __th_66 = cons([sym("cbnz"), 7n, ".Lr5a_ps_f8"], __th_65);
  const __th_67 = cons([sym("ret")], __th_66);
  const __th_68 = cons([sym("lbl"), ".Lr5a_ps_nv"], __th_67);
  const __th_69 = cons([sym("cmp-i"), 0n, 2n], __th_68);
  const __th_70 = cons([sym("bcond"), "ne", ".Lr5a_ps_nh"], __th_69);
  const __th_71 = cons([sym("cbnz"), 4n, ".Lr5a_ps_vt"], __th_70);
  const __th_72 = cons([sym("movz"), 0n, 127n, 0n], __th_71);
  const __th_73 = cons([sym("b"), ".Lr5a_ps_fill"], __th_72);
  const __th_74 = cons([sym("lbl"), ".Lr5a_ps_vt"], __th_73);
  const __th_75 = cons([sym("sub-r"), 8n, 1n, 2n], __th_74);
  const __th_76 = cons([sym("mov-rr"), 6n, 1n], __th_75);
  const __th_77 = cons([sym("mov-rr"), 7n, 3n], __th_76);
  const __th_78 = cons([sym("cmp-i"), 3n, 16n], __th_77);
  const __th_79 = cons([sym("bcond"), "ne", ".Lr5a_ps_v8"], __th_78);
  const __th_80 = cons([sym("ldr-q"), 0n, 8n, 0n], __th_79);
  const __th_81 = cons([sym("lbl"), ".Lr5a_ps_v16"], __th_80);
  const __th_82 = cons([sym("str-q"), 0n, 6n, 0n], __th_81);
  const __th_83 = cons([sym("add-r"), 6n, 6n, 2n], __th_82);
  const __th_84 = cons([sym("sub-i"), 7n, 7n, 1n], __th_83);
  const __th_85 = cons([sym("cbnz"), 7n, ".Lr5a_ps_v16"], __th_84);
  const __th_86 = cons([sym("ret")], __th_85);
  const __th_87 = cons([sym("lbl"), ".Lr5a_ps_v8"], __th_86);
  const __th_88 = cons([sym("ldr-d"), 0n, 8n, 0n], __th_87);
  const __th_89 = cons([sym("lbl"), ".Lr5a_ps_v8l"], __th_88);
  const __th_90 = cons([sym("str-d"), 0n, 6n, 0n], __th_89);
  const __th_91 = cons([sym("add-r"), 6n, 6n, 2n], __th_90);
  const __th_92 = cons([sym("sub-i"), 7n, 7n, 1n], __th_91);
  const __th_93 = cons([sym("cbnz"), 7n, ".Lr5a_ps_v8l"], __th_92);
  const __th_94 = cons([sym("ret")], __th_93);
  const __th_95 = cons([sym("lbl"), ".Lr5a_ps_nh"], __th_94);
  const __th_96 = cons([sym("cmp-i"), 0n, 3n], __th_95);
  const __th_97 = cons([sym("bcond"), "ne", ".Lr5a_ps_tm"], __th_96);
  const __th_98 = cons([sym("cbnz"), 5n, ".Lr5a_ps_hl"], __th_97);
  const __th_99 = cons([sym("movz"), 0n, 129n, 0n], __th_98);
  const __th_100 = cons([sym("b"), ".Lr5a_ps_fill"], __th_99);
  const __th_101 = cons([sym("lbl"), ".Lr5a_ps_hl"], __th_100);
  const __th_102 = cons([sym("mov-rr"), 6n, 1n], __th_101);
  const __th_103 = cons([sym("mov-rr"), 7n, 3n], __th_102);
  const __th_104 = cons([sym("cmp-i"), 3n, 16n], __th_103);
  const __th_105 = cons([sym("bcond"), "ne", ".Lr5a_ps_h8"], __th_104);
  const __th_106 = cons([sym("lbl"), ".Lr5a_ps_h16"], __th_105);
  const __th_107 = cons([sym("sub-i"), 8n, 6n, 1n], __th_106);
  const __th_108 = cons([sym("ldr-b"), 0n, 8n, 0n], __th_107);
  const __th_109 = cons([sym("v-dup-gpr"), sym("b16"), 0n, 0n], __th_108);
  const __th_110 = cons([sym("str-q"), 0n, 6n, 0n], __th_109);
  const __th_111 = cons([sym("add-r"), 6n, 6n, 2n], __th_110);
  const __th_112 = cons([sym("sub-i"), 7n, 7n, 1n], __th_111);
  const __th_113 = cons([sym("cbnz"), 7n, ".Lr5a_ps_h16"], __th_112);
  const __th_114 = cons([sym("ret")], __th_113);
  const __th_115 = cons([sym("lbl"), ".Lr5a_ps_h8"], __th_114);
  const __th_116 = cons([sym("sub-i"), 8n, 6n, 1n], __th_115);
  const __th_117 = cons([sym("ldr-b"), 0n, 8n, 0n], __th_116);
  const __th_118 = cons([sym("v-dup-gpr"), sym("b16"), 0n, 0n], __th_117);
  const __th_119 = cons([sym("str-d"), 0n, 6n, 0n], __th_118);
  const __th_120 = cons([sym("add-r"), 6n, 6n, 2n], __th_119);
  const __th_121 = cons([sym("sub-i"), 7n, 7n, 1n], __th_120);
  const __th_122 = cons([sym("cbnz"), 7n, ".Lr5a_ps_h8"], __th_121);
  const __th_123 = cons([sym("ret")], __th_122);
  const __th_124 = cons([sym("lbl"), ".Lr5a_ps_tm"], __th_123);
  const __th_125 = cons([sym("movz"), 9n, 127n, 0n], __th_124);
  const __th_126 = cons([sym("cbz"), 4n, ".Lr5a_ps_tmnt"], __th_125);
  const __th_127 = cons([sym("sub-r"), 10n, 1n, 2n], __th_126);
  const __th_128 = cons([sym("movz"), 9n, 129n, 0n], __th_127);
  const __th_129 = cons([sym("cbz"), 5n, ".Lr5a_ps_tmtld"], __th_128);
  const __th_130 = cons([sym("sub-i"), 8n, 10n, 1n], __th_129);
  const __th_131 = cons([sym("ldr-b"), 9n, 8n, 0n], __th_130);
  const __th_132 = cons([sym("lbl"), ".Lr5a_ps_tmtld"], __th_131);
  const __th_133 = cons([sym("cmp-i"), 3n, 16n], __th_132);
  const __th_134 = cons([sym("bcond"), "ne", ".Lr5a_ps_tmt8"], __th_133);
  const __th_135 = cons([sym("ldr-q"), 0n, 10n, 0n], __th_134);
  const __th_136 = cons(xaR4aR2(1862837248n, 1n, 0n), __th_135);
  const __th_137 = cons(xaR4aR2(789095424n, 0n, 0n), __th_136);
  const __th_138 = cons([sym("b"), ".Lr5a_ps_tmgo"], __th_137);
  const __th_139 = cons([sym("lbl"), ".Lr5a_ps_tmt8"], __th_138);
  const __th_140 = cons([sym("ldr-d"), 0n, 10n, 0n], __th_139);
  const __th_141 = cons(xaR4aR2(789095424n, 0n, 0n), __th_140);
  const __th_142 = cons([sym("b"), ".Lr5a_ps_tmgo"], __th_141);
  const __th_143 = cons([sym("lbl"), ".Lr5a_ps_tmnt"], __th_142);
  const __th_144 = cons([sym("v-dup-gpr"), sym("h8"), 0n, 9n], __th_143);
  const __th_145 = cons([sym("v-mov"), 1n, 0n], __th_144);
  const __th_146 = cons([sym("lbl"), ".Lr5a_ps_tmgo"], __th_145);
  const __th_147 = cons([sym("v-dup-gpr"), sym("h8"), 2n, 9n], __th_146);
  const __th_148 = cons([sym("v-sub"), sym("h8"), 0n, 0n, 2n], __th_147);
  const __th_149 = cons([sym("mov-rr"), 6n, 1n], __th_148);
  const __th_150 = cons([sym("mov-rr"), 7n, 3n], __th_149);
  const __th_151 = cons([sym("cmp-i"), 3n, 16n], __th_150);
  const __th_152 = cons([sym("bcond"), "ne", ".Lr5a_ps_tm8"], __th_151);
  const __th_153 = cons([sym("v-sub"), sym("h8"), 1n, 1n, 2n], __th_152);
  const __th_154 = cons([sym("cbz"), 5n, ".Lr5a_ps_tm16nl"], __th_153);
  const __th_155 = cons([sym("lbl"), ".Lr5a_ps_tm16"], __th_154);
  const __th_156 = cons([sym("sub-i"), 8n, 6n, 1n], __th_155);
  const __th_157 = cons([sym("ldr-b"), 11n, 8n, 0n], __th_156);
  const __th_158 = cons([sym("v-dup-gpr"), sym("h8"), 3n, 11n], __th_157);
  const __th_159 = cons([sym("v-add"), sym("h8"), 4n, 0n, 3n], __th_158);
  const __th_160 = cons([sym("v-add"), sym("h8"), 5n, 1n, 3n], __th_159);
  const __th_161 = cons(xaR4aR2(773924864n, 4n, 4n), __th_160);
  const __th_162 = cons(xaR4aR2(1847666688n, 4n, 5n), __th_161);
  const __th_163 = cons([sym("str-q"), 4n, 6n, 0n], __th_162);
  const __th_164 = cons([sym("add-r"), 6n, 6n, 2n], __th_163);
  const __th_165 = cons([sym("sub-i"), 7n, 7n, 1n], __th_164);
  const __th_166 = cons([sym("cbnz"), 7n, ".Lr5a_ps_tm16"], __th_165);
  const __th_167 = cons([sym("ret")], __th_166);
  const __th_168 = cons([sym("lbl"), ".Lr5a_ps_tm16nl"], __th_167);
  const __th_169 = cons([sym("movz"), 11n, 129n, 0n], __th_168);
  const __th_170 = cons([sym("v-dup-gpr"), sym("h8"), 3n, 11n], __th_169);
  const __th_171 = cons([sym("v-add"), sym("h8"), 4n, 0n, 3n], __th_170);
  const __th_172 = cons([sym("v-add"), sym("h8"), 5n, 1n, 3n], __th_171);
  const __th_173 = cons(xaR4aR2(773924864n, 4n, 4n), __th_172);
  const __th_174 = cons(xaR4aR2(1847666688n, 4n, 5n), __th_173);
  const __th_175 = cons([sym("lbl"), ".Lr5a_ps_tm16f"], __th_174);
  const __th_176 = cons([sym("str-q"), 4n, 6n, 0n], __th_175);
  const __th_177 = cons([sym("add-r"), 6n, 6n, 2n], __th_176);
  const __th_178 = cons([sym("sub-i"), 7n, 7n, 1n], __th_177);
  const __th_179 = cons([sym("cbnz"), 7n, ".Lr5a_ps_tm16f"], __th_178);
  const __th_180 = cons([sym("ret")], __th_179);
  const __th_181 = cons([sym("lbl"), ".Lr5a_ps_tm8"], __th_180);
  const __th_182 = cons([sym("cbz"), 5n, ".Lr5a_ps_tm8nl"], __th_181);
  const __th_183 = cons([sym("lbl"), ".Lr5a_ps_tm8l"], __th_182);
  const __th_184 = cons([sym("sub-i"), 8n, 6n, 1n], __th_183);
  const __th_185 = cons([sym("ldr-b"), 11n, 8n, 0n], __th_184);
  const __th_186 = cons([sym("v-dup-gpr"), sym("h8"), 3n, 11n], __th_185);
  const __th_187 = cons([sym("v-add"), sym("h8"), 4n, 0n, 3n], __th_186);
  const __th_188 = cons(xaR4aR2(773924864n, 4n, 4n), __th_187);
  const __th_189 = cons([sym("str-d"), 4n, 6n, 0n], __th_188);
  const __th_190 = cons([sym("add-r"), 6n, 6n, 2n], __th_189);
  const __th_191 = cons([sym("sub-i"), 7n, 7n, 1n], __th_190);
  const __th_192 = cons([sym("cbnz"), 7n, ".Lr5a_ps_tm8l"], __th_191);
  const __th_193 = cons([sym("ret")], __th_192);
  const __th_194 = cons([sym("lbl"), ".Lr5a_ps_tm8nl"], __th_193);
  const __th_195 = cons([sym("movz"), 11n, 129n, 0n], __th_194);
  const __th_196 = cons([sym("v-dup-gpr"), sym("h8"), 3n, 11n], __th_195);
  const __th_197 = cons([sym("v-add"), sym("h8"), 4n, 0n, 3n], __th_196);
  const __th_198 = cons(xaR4aR2(773924864n, 4n, 4n), __th_197);
  const __th_199 = cons([sym("lbl"), ".Lr5a_ps_tm8f"], __th_198);
  const __th_200 = cons([sym("str-d"), 4n, 6n, 0n], __th_199);
  const __th_201 = cons([sym("add-r"), 6n, 6n, 2n], __th_200);
  const __th_202 = cons([sym("sub-i"), 7n, 7n, 1n], __th_201);
  const __th_203 = cons([sym("cbnz"), 7n, ".Lr5a_ps_tm8f"], __th_202);
  return cons([sym("ret")], __th_203);
}

/** Helper: store 4x4 u32 rows to [x1] stride x2 (splat=t: 4x w4; splat=nil: lo/hi w6 then lo/hi w7). */
// local
function xaR5aSt4x4(splatP: unknown, acc: unknown): unknown {
  if (al_truthy(splatP)) {
    const __th_1 = acc;
    const __th_2 = cons([sym("str-w"), 4n, 1n, 0n], __th_1);
    const __th_3 = cons([sym("add-r"), 1n, 1n, 2n], __th_2);
    const __th_4 = cons([sym("str-w"), 4n, 1n, 0n], __th_3);
    const __th_5 = cons([sym("add-r"), 1n, 1n, 2n], __th_4);
    const __th_6 = cons([sym("str-w"), 4n, 1n, 0n], __th_5);
    const __th_7 = cons([sym("add-r"), 1n, 1n, 2n], __th_6);
    return cons([sym("str-w"), 4n, 1n, 0n], __th_7);
  } else {
    const __th_1 = acc;
    const __th_2 = cons([sym("str-w"), 6n, 1n, 0n], __th_1);
    const __th_3 = cons([sym("ubfm"), 6n, 6n, 32n, 63n], __th_2);
    const __th_4 = cons([sym("add-r"), 1n, 1n, 2n], __th_3);
    const __th_5 = cons([sym("str-w"), 6n, 1n, 0n], __th_4);
    const __th_6 = cons([sym("add-r"), 1n, 1n, 2n], __th_5);
    const __th_7 = cons([sym("str-w"), 7n, 1n, 0n], __th_6);
    const __th_8 = cons([sym("ubfm"), 7n, 7n, 32n, 63n], __th_7);
    const __th_9 = cons([sym("add-r"), 1n, 1n, 2n], __th_8);
    return cons([sym("str-w"), 7n, 1n, 0n], __th_9);
  }
}

/** Emit branchless NEON 4x4 TrueMotion core (`w4=[L0..L3]`, `w5=[T0..T3]`, `x6=A` -> store 4x4 to `[x1]`, stride `x2`). */
// local
function xaR5aVp8Tm4(acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = cons([sym("fmov-sx"), 0n, 5n], __th_1);
  const __th_3 = cons(xaR4aR2(789095424n, 0n, 0n), __th_2);
  const __th_4 = cons([sym("v-dup-gpr"), sym("h8"), 2n, 6n], __th_3);
  const __th_5 = cons([sym("v-sub"), sym("h8"), 0n, 0n, 2n], __th_4);
  const __th_6 = cons(xaR4aR2(1309148160n, 0n, 0n), __th_5);
  const __th_7 = cons([sym("fmov-sx"), 1n, 4n], __th_6);
  const __th_8 = cons(xaR4aR2(789095424n, 1n, 1n), __th_7);
  const __th_9 = cons(xaR4aR3(1312831488n, 1n, 1n, 1n), __th_8);
  const __th_10 = cons(xaR4aR3(1312831488n, 2n, 1n, 1n), __th_9);
  const __th_11 = cons(xaR4aR3(1312847872n, 3n, 1n, 1n), __th_10);
  const __th_12 = cons([sym("v-add"), sym("h8"), 2n, 2n, 0n], __th_11);
  const __th_13 = cons([sym("v-add"), sym("h8"), 3n, 3n, 0n], __th_12);
  const __th_14 = cons(xaR4aR2(773924864n, 2n, 2n), __th_13);
  const __th_15 = cons(xaR4aR2(1847666688n, 2n, 3n), __th_14);
  const __th_16 = cons([sym("v-umov-d"), 6n, 2n, 0n], __th_15);
  const __th_17 = cons([sym("v-umov-d"), 7n, 2n, 1n], __th_16);
  return xaR5aSt4x4(null, __th_17);
}

/** Emit exact RFC 6386 4x4 VP8 intra predictor `.Lr5a_p4(x0=mode, x1=dst, x2=stride, x3=flags)` part A: frameless B_DC/B_TM + border! */
// local
function xaR5aVp8Pred4x4A(acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = cons([sym("lbl"), ".Lr5a_p4"], __th_1);
  const __th_3 = cons([sym("cmp-i"), 0n, 1n], __th_2);
  const __th_4 = cons([sym("bcond"), "hi", ".Lr5a_p4_slow"], __th_3);
  const __th_5 = cons([sym("ubfm"), 4n, 3n, 0n, 1n], __th_4);
  const __th_6 = cons([sym("cmp-i"), 4n, 3n], __th_5);
  const __th_7 = cons([sym("bcond"), "ne", ".Lr5a_p4_slow"], __th_6);
  const __th_8 = cons([sym("sub-r"), 5n, 1n, 2n], __th_7);
  const __th_9 = cons([sym("sub-i"), 7n, 1n, 1n], __th_8);
  const __th_10 = cons([sym("ldr-b"), 4n, 7n, 0n], __th_9);
  const __th_11 = cons([sym("add-r"), 7n, 7n, 2n], __th_10);
  const __th_12 = cons([sym("ldr-b"), 8n, 7n, 0n], __th_11);
  const __th_13 = cons([sym("orr-r-lsl"), 4n, 4n, 8n, 8n], __th_12);
  const __th_14 = cons([sym("add-r"), 7n, 7n, 2n], __th_13);
  const __th_15 = cons([sym("ldr-b"), 8n, 7n, 0n], __th_14);
  const __th_16 = cons([sym("orr-r-lsl"), 4n, 4n, 8n, 16n], __th_15);
  const __th_17 = cons([sym("add-r"), 7n, 7n, 2n], __th_16);
  const __th_18 = cons([sym("ldr-b"), 8n, 7n, 0n], __th_17);
  const __th_19 = cons([sym("orr-r-lsl"), 4n, 4n, 8n, 24n], __th_18);
  const __th_20 = cons([sym("cbnz"), 0n, ".Lr5a_p4_ftm"], __th_19);
  const __th_21 = cons([sym("ldr-w"), 5n, 5n, 0n], __th_20);
  const __th_22 = cons([sym("orr-r-lsl"), 4n, 4n, 5n, 32n], __th_21);
  const __th_23 = cons(xaR4aR2(2657550336n, 0n, 4n), __th_22);
  const __th_24 = cons(xaR4aR2(774912000n, 0n, 0n), __th_23);
  const __th_25 = cons([sym("v-umov-h"), 4n, 0n, 0n], __th_24);
  const __th_26 = cons([sym("add-i"), 4n, 4n, 4n], __th_25);
  const __th_27 = cons([sym("ubfm"), 4n, 4n, 3n, 63n], __th_26);
  const __th_28 = cons([sym("orr-r-lsl"), 4n, 4n, 4n, 8n], __th_27);
  const __th_29 = cons([sym("orr-r-lsl"), 4n, 4n, 4n, 16n], __th_28);
  const __th_30 = xaR5aSt4x4(true, __th_29);
  const __th_31 = cons([sym("ret")], __th_30);
  const __th_32 = cons([sym("lbl"), ".Lr5a_p4_ftm"], __th_31);
  const __th_33 = cons([sym("sub-i"), 6n, 5n, 1n], __th_32);
  const __th_34 = cons([sym("ldr-b"), 6n, 6n, 0n], __th_33);
  const __th_35 = cons([sym("ldr-w"), 5n, 5n, 0n], __th_34);
  const __th_36 = xaR5aVp8Tm4(__th_35);
  const __th_37 = cons([sym("ret")], __th_36);
  const __th_38 = cons([sym("lbl"), ".Lr5a_p4_slow"], __th_37);
  const __th_39 = cons([sym("sub-i"), 31n, 31n, 32n], __th_38);
  const __th_40 = cons([sym("ubfm"), 4n, 3n, 1n, 1n], __th_39);
  const __th_41 = cons([sym("cbnz"), 4n, ".Lr5a_p4_hl"], __th_40);
  const __th_42 = cons([sym("movz"), 4n, 33153n, 0n], __th_41);
  const __th_43 = cons([sym("orr-r-lsl"), 4n, 4n, 4n, 16n], __th_42);
  const __th_44 = cons([sym("str-w"), 4n, 31n, 0n], __th_43);
  const __th_45 = cons([sym("b"), ".Lr5a_p4_td"], __th_44);
  const __th_46 = cons([sym("lbl"), ".Lr5a_p4_hl"], __th_45);
  const __th_47 = cons([sym("sub-i"), 5n, 1n, 1n], __th_46);
  const __th_48 = cons([sym("ldr-b"), 6n, 5n, 0n], __th_47);
  const __th_49 = cons([sym("str-b"), 6n, 31n, 3n], __th_48);
  const __th_50 = cons([sym("add-r"), 5n, 5n, 2n], __th_49);
  const __th_51 = cons([sym("ldr-b"), 6n, 5n, 0n], __th_50);
  const __th_52 = cons([sym("str-b"), 6n, 31n, 2n], __th_51);
  const __th_53 = cons([sym("add-r"), 5n, 5n, 2n], __th_52);
  const __th_54 = cons([sym("ldr-b"), 6n, 5n, 0n], __th_53);
  const __th_55 = cons([sym("str-b"), 6n, 31n, 1n], __th_54);
  const __th_56 = cons([sym("add-r"), 5n, 5n, 2n], __th_55);
  const __th_57 = cons([sym("ldr-b"), 6n, 5n, 0n], __th_56);
  const __th_58 = cons([sym("str-b"), 6n, 31n, 0n], __th_57);
  const __th_59 = cons([sym("lbl"), ".Lr5a_p4_td"], __th_58);
  const __th_60 = cons([sym("ubfm"), 4n, 3n, 0n, 0n], __th_59);
  const __th_61 = cons([sym("cbnz"), 4n, ".Lr5a_p4_ht"], __th_60);
  const __th_62 = cons([sym("movz"), 4n, 127n, 0n], __th_61);
  const __th_63 = cons([sym("str-b"), 4n, 31n, 4n], __th_62);
  const __th_64 = cons([sym("orr-r-lsl"), 4n, 4n, 4n, 8n], __th_63);
  const __th_65 = cons([sym("orr-r-lsl"), 4n, 4n, 4n, 16n], __th_64);
  const __th_66 = cons([sym("stur-w"), 4n, 31n, 5n], __th_65);
  const __th_67 = cons([sym("stur-w"), 4n, 31n, 9n], __th_66);
  const __th_68 = cons([sym("b"), ".Lr5a_p4_go"], __th_67);
  const __th_69 = cons([sym("lbl"), ".Lr5a_p4_ht"], __th_68);
  const __th_70 = cons([sym("sub-r"), 5n, 1n, 2n], __th_69);
  const __th_71 = cons([sym("ldr-w"), 6n, 5n, 0n], __th_70);
  const __th_72 = cons([sym("stur-w"), 6n, 31n, 5n], __th_71);
  const __th_73 = cons([sym("movz"), 6n, 129n, 0n], __th_72);
  const __th_74 = cons([sym("ubfm"), 4n, 3n, 1n, 1n], __th_73);
  const __th_75 = cons([sym("cbz"), 4n, ".Lr5a_p4_ast"], __th_74);
  const __th_76 = cons([sym("sub-i"), 7n, 5n, 1n], __th_75);
  const __th_77 = cons([sym("ldr-b"), 6n, 7n, 0n], __th_76);
  const __th_78 = cons([sym("lbl"), ".Lr5a_p4_ast"], __th_77);
  const __th_79 = cons([sym("str-b"), 6n, 31n, 4n], __th_78);
  const __th_80 = cons([sym("ubfm"), 4n, 3n, 2n, 2n], __th_79);
  const __th_81 = cons([sym("cbnz"), 4n, ".Lr5a_p4_tr0"], __th_80);
  const __th_82 = cons([sym("ubfm"), 4n, 3n, 3n, 3n], __th_81);
  const __th_83 = cons([sym("cbnz"), 4n, ".Lr5a_p4_tr1"], __th_82);
  const __th_84 = cons([sym("movz"), 6n, 127n, 0n], __th_83);
  const __th_85 = cons([sym("orr-r-lsl"), 6n, 6n, 6n, 8n], __th_84);
  const __th_86 = cons([sym("orr-r-lsl"), 6n, 6n, 6n, 16n], __th_85);
  const __th_87 = cons([sym("stur-w"), 6n, 31n, 9n], __th_86);
  const __th_88 = cons([sym("b"), ".Lr5a_p4_go"], __th_87);
  const __th_89 = cons([sym("lbl"), ".Lr5a_p4_tr1"], __th_88);
  const __th_90 = cons([sym("ubfm"), 6n, 3n, 5n, 6n], __th_89);
  const __th_91 = cons([sym("ubfm"), 6n, 6n, 62n, 61n], __th_90);
  const __th_92 = cons([sym("mul"), 6n, 6n, 2n], __th_91);
  const __th_93 = cons([sym("sub-r"), 5n, 5n, 6n], __th_92);
  const __th_94 = cons([sym("ubfm"), 4n, 3n, 4n, 4n], __th_93);
  const __th_95 = cons([sym("cbnz"), 4n, ".Lr5a_p4_tr0"], __th_94);
  const __th_96 = cons([sym("ldr-b"), 6n, 5n, 3n], __th_95);
  const __th_97 = cons([sym("orr-r-lsl"), 6n, 6n, 6n, 8n], __th_96);
  const __th_98 = cons([sym("orr-r-lsl"), 6n, 6n, 6n, 16n], __th_97);
  const __th_99 = cons([sym("stur-w"), 6n, 31n, 9n], __th_98);
  const __th_100 = cons([sym("b"), ".Lr5a_p4_go"], __th_99);
  const __th_101 = cons([sym("lbl"), ".Lr5a_p4_tr0"], __th_100);
  const __th_102 = cons([sym("ldr-w"), 6n, 5n, 4n], __th_101);
  const __th_103 = cons([sym("stur-w"), 6n, 31n, 9n], __th_102);
  const __th_104 = cons([sym("lbl"), ".Lr5a_p4_go"], __th_103);
  const __th_105 = cons([sym("cbnz"), 0n, ".Lr5a_p4_m1"], __th_104);
  const __th_106 = cons([sym("ldr-w"), 4n, 31n, 0n], __th_105);
  const __th_107 = cons([sym("ldur-w"), 5n, 31n, 5n], __th_106);
  const __th_108 = cons([sym("orr-r-lsl"), 4n, 4n, 5n, 32n], __th_107);
  const __th_109 = cons(xaR4aR2(2657550336n, 0n, 4n), __th_108);
  const __th_110 = cons(xaR4aR2(774912000n, 0n, 0n), __th_109);
  const __th_111 = cons([sym("v-umov-h"), 4n, 0n, 0n], __th_110);
  const __th_112 = cons([sym("add-i"), 4n, 4n, 4n], __th_111);
  const __th_113 = cons([sym("ubfm"), 4n, 4n, 3n, 63n], __th_112);
  const __th_114 = cons([sym("orr-r-lsl"), 4n, 4n, 4n, 8n], __th_113);
  const __th_115 = cons([sym("orr-r-lsl"), 4n, 4n, 4n, 16n], __th_114);
  const __th_116 = xaR5aSt4x4(true, __th_115);
  const __th_117 = cons([sym("b"), ".Lr5a_p4_dn"], __th_116);
  const __th_118 = cons([sym("lbl"), ".Lr5a_p4_m1"], __th_117);
  const __th_119 = cons([sym("cmp-i"), 0n, 1n], __th_118);
  const __th_120 = cons([sym("bcond"), "ne", ".Lr5a_p4_m2"], __th_119);
  const __th_121 = cons([sym("ldr-w"), 4n, 31n, 0n], __th_120);
  const __th_122 = cons(xaR4aR2(1522534400n, 4n, 4n), __th_121);
  const __th_123 = cons([sym("ldur-w"), 5n, 31n, 5n], __th_122);
  const __th_124 = cons([sym("ldr-b"), 6n, 31n, 4n], __th_123);
  const __th_125 = xaR5aVp8Tm4(__th_124);
  return cons([sym("b"), ".Lr5a_p4_dn"], __th_125);
}

/**
 * Emit exact RFC 6386 4x4 VP8 intra predictor `.Lr5a_p4` part B: 100% BRANCHLESS ARMv8.0 NEON urhadd + tbl for ALL 8 modes 2..9!
 * Uses only caller-saved v0..v5; replaces 130 lines of scalar GPR loops with 11 NEON ops + 128B inline tbl mask table!
 */
// local
function xaR5aVp8Pred4x4B(acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = cons([sym("lbl"), ".Lr5a_p4_m2"], __th_1);
  const __th_3 = cons([sym("ldr-x"), 6n, 31n, 0n], __th_2);
  const __th_4 = cons([sym("ldr-x"), 7n, 31n, 8n], __th_3);
  const __th_5 = cons([sym("ldr-b"), 8n, 31n, 12n], __th_4);
  const __th_6 = cons([sym("ubfm"), 10n, 6n, 0n, 7n], __th_5);
  const __th_7 = cons([sym("orr-r-lsl"), 10n, 10n, 6n, 8n], __th_6);
  const __th_8 = cons([sym("ubfm"), 11n, 6n, 56n, 63n], __th_7);
  const __th_9 = cons([sym("orr-r-lsl"), 11n, 11n, 7n, 8n], __th_8);
  const __th_10 = cons([sym("ubfm"), 11n, 11n, 0n, 47n], __th_9);
  const __th_11 = cons([sym("orr-r-lsl"), 11n, 11n, 8n, 48n], __th_10);
  const __th_12 = cons([sym("raw-u32"), 2657550656n], __th_11);
  const __th_13 = cons([sym("raw-u32"), 1310203232n], __th_12);
  const __th_14 = cons([sym("raw-u32"), 1845495809n], __th_13);
  const __th_15 = cons([sym("raw-u32"), 1845497858n], __th_14);
  const __th_16 = cons([sym("raw-u32"), 1847661572n], __th_15);
  const __th_17 = cons([sym("raw-u32"), 1847729155n], __th_16);
  const __th_18 = cons([sym("raw-u32"), 1325458469n], __th_17);
  const __th_19 = cons([sym("raw-u32"), 1311054947n], __th_18);
  const __th_20 = cons([sym("raw-u32"), 1847727106n], __th_19);
  const __th_21 = cons([sym("raw-u32"), 1847821378n], __th_20);
  const __th_22 = cons([sym("raw-u32"), 1847661637n], __th_21);
  const __th_23 = cons([sym("movz"), 4n, 9n, 0n], __th_22);
  const __th_24 = cons([sym("cmp-i"), 0n, 9n], __th_23);
  const __th_25 = cons([sym("csel"), 0n, 4n, 0n, "hi"], __th_24);
  const __th_26 = cons([sym("raw-u32"), 268436038n], __th_25);
  const __th_27 = cons([sym("sub-i"), 4n, 0n, 2n], __th_26);
  const __th_28 = cons([sym("add-r-lsl"), 6n, 6n, 4n, 4n], __th_27);
  const __th_29 = cons([sym("ldr-q"), 3n, 6n, 0n], __th_28);
  const __th_30 = cons([sym("raw-u32"), 1308827776n], __th_29);
  const __th_31 = cons([sym("raw-u32"), 1309162502n], __th_30);
  const __th_32 = cons([sym("raw-u32"), 1310211079n], __th_31);
  const __th_33 = xaR5aSt4x4(null, __th_32);
  const __th_34 = cons([sym("lbl"), ".Lr5a_p4_dn"], __th_33);
  const __th_35 = cons([sym("add-i"), 31n, 31n, 32n], __th_34);
  const __th_36 = cons([sym("ret")], __th_35);
  const __th_37 = cons([sym("raw-u32"), 404166165n], __th_36);
  const __th_38 = cons([sym("raw-u32"), 404166165n], __th_37);
  const __th_39 = cons([sym("raw-u32"), 404166165n], __th_38);
  const __th_40 = cons([sym("raw-u32"), 404166165n], __th_39);
  const __th_41 = cons([sym("raw-u32"), 320017171n], __th_40);
  const __th_42 = cons([sym("raw-u32"), 303174162n], __th_41);
  const __th_43 = cons([sym("raw-u32"), 286331153n], __th_42);
  const __th_44 = cons([sym("raw-u32"), 269488144n], __th_43);
  const __th_45 = cons([sym("raw-u32"), 387323156n], __th_44);
  const __th_46 = cons([sym("raw-u32"), 370480147n], __th_45);
  const __th_47 = cons([sym("raw-u32"), 353637138n], __th_46);
  const __th_48 = cons([sym("raw-u32"), 336794129n], __th_47);
  const __th_49 = cons([sym("raw-u32"), 134678021n], __th_48);
  const __th_50 = cons([sym("raw-u32"), 387323156n], __th_49);
  const __th_51 = cons([sym("raw-u32"), 117835027n], __th_50);
  const __th_52 = cons([sym("raw-u32"), 370480146n], __th_51);
  const __th_53 = cons([sym("raw-u32"), 421009174n], __th_52);
  const __th_54 = cons([sym("raw-u32"), 437852183n], __th_53);
  const __th_55 = cons([sym("raw-u32"), 454695192n], __th_54);
  const __th_56 = cons([sym("raw-u32"), 471538201n], __th_55);
  const __th_57 = cons([sym("raw-u32"), 151521030n], __th_56);
  const __th_58 = cons([sym("raw-u32"), 421009174n], __th_57);
  const __th_59 = cons([sym("raw-u32"), 436799495n], __th_58);
  const __th_60 = cons([sym("raw-u32"), 454629399n], __th_59);
  const __th_61 = cons([sym("raw-u32"), 370480132n], __th_60);
  const __th_62 = cons([sym("raw-u32"), 335811331n], __th_61);
  const __th_63 = cons([sym("raw-u32"), 318968322n], __th_62);
  const __th_64 = cons([sym("raw-u32"), 302125313n], __th_63);
  const __th_65 = cons([sym("raw-u32"), 285348355n], __th_64);
  const __th_66 = cons([sym("raw-u32"), 268505346n], __th_65);
  const __th_67 = cons([sym("raw-u32"), 4097n], __th_66);
  return cons([sym("raw-u32"), 0n], __th_67);
}

/** Emit zero-stack, zero-loop exact 32-bit NEON 4x4 WHT on [sp+160..191] -> y2_dc [sp+160..191] + nz check! */
// local
function xaR5aVp8Wht(acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = cons([sym("ldr-q"), 0n, 31n, 160n], __th_1);
  const __th_3 = cons([sym("ldr-q"), 2n, 31n, 176n], __th_2);
  const __th_4 = cons(xaR4aR2(1326490624n, 1n, 0n), __th_3);
  const __th_5 = cons(xaR4aR2(252748800n, 0n, 0n), __th_4);
  const __th_6 = cons(xaR4aR2(1326490624n, 3n, 2n), __th_5);
  const __th_7 = cons(xaR4aR2(252748800n, 2n, 2n), __th_6);
  const __th_8 = cons([sym("v-add"), sym("s4"), 4n, 0n, 3n], __th_7);
  const __th_9 = cons([sym("v-sub"), sym("s4"), 5n, 0n, 3n], __th_8);
  const __th_10 = cons([sym("v-add"), sym("s4"), 6n, 1n, 2n], __th_9);
  const __th_11 = cons([sym("v-sub"), sym("s4"), 7n, 1n, 2n], __th_10);
  const __th_12 = cons([sym("v-add"), sym("s4"), 0n, 4n, 6n], __th_11);
  const __th_13 = cons([sym("v-add"), sym("s4"), 1n, 5n, 7n], __th_12);
  const __th_14 = cons([sym("v-sub"), sym("s4"), 2n, 4n, 6n], __th_13);
  const __th_15 = cons([sym("v-sub"), sym("s4"), 3n, 5n, 7n], __th_14);
  const __th_16 = xaR5aVp8Trn4(__th_15);
  const __th_17 = cons([sym("movz"), 6n, 3n, 0n], __th_16);
  const __th_18 = cons([sym("v-dup-gpr"), sym("s4"), 4n, 6n], __th_17);
  const __th_19 = cons([sym("v-add"), sym("s4"), 0n, 0n, 4n], __th_18);
  const __th_20 = cons([sym("v-add"), sym("s4"), 4n, 0n, 3n], __th_19);
  const __th_21 = cons([sym("v-sub"), sym("s4"), 5n, 0n, 3n], __th_20);
  const __th_22 = cons([sym("v-add"), sym("s4"), 6n, 1n, 2n], __th_21);
  const __th_23 = cons([sym("v-sub"), sym("s4"), 7n, 1n, 2n], __th_22);
  const __th_24 = cons([sym("v-add"), sym("s4"), 0n, 4n, 6n], __th_23);
  const __th_25 = cons([sym("v-sshr"), sym("s4"), 0n, 0n, 3n], __th_24);
  const __th_26 = cons([sym("v-add"), sym("s4"), 1n, 5n, 7n], __th_25);
  const __th_27 = cons([sym("v-sshr"), sym("s4"), 1n, 1n, 3n], __th_26);
  const __th_28 = cons([sym("v-sub"), sym("s4"), 2n, 4n, 6n], __th_27);
  const __th_29 = cons([sym("v-sshr"), sym("s4"), 2n, 2n, 3n], __th_28);
  const __th_30 = cons([sym("v-sub"), sym("s4"), 3n, 5n, 7n], __th_29);
  const __th_31 = cons([sym("v-sshr"), sym("s4"), 3n, 3n, 3n], __th_30);
  const __th_32 = xaR5aVp8Trn4(__th_31);
  const __th_33 = cons(xaR4aR2(241248256n, 0n, 0n), __th_32);
  const __th_34 = cons(xaR4aR2(1314990080n, 0n, 1n), __th_33);
  const __th_35 = cons(xaR4aR2(241248256n, 2n, 2n), __th_34);
  const __th_36 = cons(xaR4aR2(1314990080n, 2n, 3n), __th_35);
  const __th_37 = cons([sym("str-q"), 0n, 31n, 160n], __th_36);
  const __th_38 = cons([sym("str-q"), 2n, 31n, 176n], __th_37);
  const __th_39 = cons([sym("v-orr"), sym("b16"), 0n, 0n, 2n], __th_38);
  const __th_40 = cons([sym("v-umov-d"), 0n, 0n, 0n], __th_39);
  const __th_41 = cons([sym("v-umov-d"), 1n, 0n, 1n], __th_40);
  const __th_42 = cons([sym("orr-r"), 0n, 0n, 1n], __th_41);
  const __th_43 = cons([sym("cbz"), 0n, ".Lr5a_vf_ystart"], __th_42);
  const __th_44 = cons([sym("movz"), 2n, 2n, 0n], __th_43);
  return cons([sym("orr-r"), 17n, 17n, 2n], __th_44);
}

/**
 * Emit per-MB recon phase `.Lr5a_vf_recon` for Lr5a_vp8_res (Y I16x16 or I4x4 + U + V pred & 4x4 IDCT!).
 * Register-promoted across .Lr5a_psq/.Lr5a_p4/.Lr5a_vi_sub (all preserve x12..x17 & v24..v26!): x12=y_st, x13=y_ptr, x14=has_nz, x16=eobs, x17=coeffs!
 */
// local
function xaR5aVp8Recon(acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = cons([sym("lbl"), ".Lr5a_vf_recon"], __th_1);
  const __th_3 = cons([sym("ldr-x"), 12n, 31n, 48n], __th_2);
  const __th_4 = cons([sym("ldr-x"), 13n, 31n, 64n], __th_3);
  const __th_5 = cons([sym("ldr-x"), 14n, 31n, 104n], __th_4);
  const __th_6 = cons([sym("add-i"), 16n, 31n, 192n], __th_5);
  const __th_7 = cons([sym("add-i"), 17n, 31n, 256n], __th_6);
  const __th_8 = cons([sym("movz"), 4n, 20091n, 0n], __th_7);
  const __th_9 = cons([sym("v-dup-gpr"), sym("s4"), 24n, 4n], __th_8);
  const __th_10 = cons([sym("movz"), 5n, 35468n, 0n], __th_9);
  const __th_11 = cons([sym("v-dup-gpr"), sym("s4"), 25n, 5n], __th_10);
  const __th_12 = cons([sym("movz"), 6n, 4n, 0n], __th_11);
  const __th_13 = cons([sym("v-dup-gpr"), sym("s4"), 26n, 6n], __th_12);
  const __th_14 = cons([sym("ldr-x"), 0n, 31n, 96n], __th_13);
  const __th_15 = cons([sym("cbnz"), 0n, ".Lr5a_vf_rif"], __th_14);
  const __th_16 = cons([sym("ldr-b"), 0n, 21n, 4n], __th_15);
  const __th_17 = cons([sym("mov-rr"), 1n, 13n], __th_16);
  const __th_18 = cons([sym("mov-rr"), 2n, 12n], __th_17);
  const __th_19 = cons([sym("movz"), 3n, 16n, 0n], __th_18);
  const __th_20 = cons([sym("ldr-x"), 4n, 31n, 32n], __th_19);
  const __th_21 = cons([sym("ldr-x"), 5n, 31n, 56n], __th_20);
  const __th_22 = cons([sym("cmp-i"), 5n, 0n], __th_21);
  const __th_23 = cons([sym("cset"), 5n, "ne"], __th_22);
  const __th_24 = cons([sym("bl"), ".Lr5a_psq"], __th_23);
  const __th_25 = cons([sym("ubfm"), 0n, 14n, 1n, 1n], __th_24);
  const __th_26 = cons([sym("cbz"), 0n, ".Lr5a_vf_ruv"], __th_25);
  const __th_27 = cons([sym("add-i"), 15n, 31n, 160n], __th_26);
  const __th_28 = cons([sym("movz"), 27n, 0n, 0n], __th_27);
  const __th_29 = cons([sym("lbl"), ".Lr5a_vf_ryl"], __th_28);
  const __th_30 = cons([sym("ldr-rb"), 3n, 16n, 27n, 0n], __th_29);
  const __th_31 = cons([sym("add-r-lsl"), 0n, 17n, 27n, 5n], __th_30);
  const __th_32 = cons([sym("ubfm"), 6n, 14n, 0n, 0n], __th_31);
  const __th_33 = cons([sym("cbz"), 6n, ".Lr5a_vf_ryny"], __th_32);
  const __th_34 = cons([sym("add-r-lsl"), 7n, 15n, 27n, 1n], __th_33);
  const __th_35 = cons([sym("ldr-h"), 8n, 7n, 0n], __th_34);
  const __th_36 = cons([sym("str-h"), 8n, 0n, 0n], __th_35);
  const __th_37 = cons([sym("cmp-i"), 3n, 1n], __th_36);
  const __th_38 = cons([sym("bcond"), "gt", ".Lr5a_vf_rygo"], __th_37);
  const __th_39 = cons([sym("cbz"), 8n, ".Lr5a_vf_ryn"], __th_38);
  const __th_40 = cons([sym("b"), ".Lr5a_vf_rygo"], __th_39);
  const __th_41 = cons([sym("lbl"), ".Lr5a_vf_ryny"], __th_40);
  const __th_42 = cons([sym("cmp-i"), 3n, 1n], __th_41);
  const __th_43 = cons([sym("bcond"), "le", ".Lr5a_vf_ryn"], __th_42);
  const __th_44 = cons([sym("str-h"), 31n, 0n, 0n], __th_43);
  const __th_45 = cons([sym("lbl"), ".Lr5a_vf_rygo"], __th_44);
  const __th_46 = cons([sym("mov-rr"), 2n, 12n], __th_45);
  const __th_47 = cons([sym("ubfm"), 6n, 27n, 2n, 3n], __th_46);
  const __th_48 = cons([sym("ubfm"), 7n, 27n, 0n, 1n], __th_47);
  const __th_49 = cons([sym("mul"), 6n, 6n, 12n], __th_48);
  const __th_50 = cons([sym("add-r-lsl"), 1n, 13n, 6n, 2n], __th_49);
  const __th_51 = cons([sym("add-r-lsl"), 1n, 1n, 7n, 2n], __th_50);
  const __th_52 = cons([sym("bl"), ".Lr5a_vi_sub"], __th_51);
  const __th_53 = cons([sym("lbl"), ".Lr5a_vf_ryn"], __th_52);
  const __th_54 = cons([sym("add-i"), 27n, 27n, 1n], __th_53);
  const __th_55 = cons([sym("cmp-i"), 27n, 16n], __th_54);
  const __th_56 = cons([sym("bcond"), "lo", ".Lr5a_vf_ryl"], __th_55);
  const __th_57 = cons([sym("b"), ".Lr5a_vf_ruv"], __th_56);
  const __th_58 = cons([sym("lbl"), ".Lr5a_vf_rif"], __th_57);
  const __th_59 = cons([sym("ldr-x"), 15n, 31n, 32n], __th_58);
  const __th_60 = cons([sym("ubfm"), 8n, 15n, 61n, 60n], __th_59);
  const __th_61 = cons([sym("orr-r"), 15n, 15n, 8n], __th_60);
  const __th_62 = cons([sym("ldr-x"), 8n, 31n, 56n], __th_61);
  const __th_63 = cons([sym("cbz"), 8n, ".Lr5a_vf_rfl"], __th_62);
  const __th_64 = cons([sym("movz"), 9n, 2n, 0n], __th_63);
  const __th_65 = cons([sym("orr-r"), 15n, 15n, 9n], __th_64);
  const __th_66 = cons([sym("lbl"), ".Lr5a_vf_rfl"], __th_65);
  const __th_67 = cons([sym("add-i"), 8n, 8n, 1n], __th_66);
  const __th_68 = cons([sym("ldr-x"), 9n, 31n, 40n], __th_67);
  const __th_69 = cons([sym("cmp-r"), 8n, 9n], __th_68);
  const __th_70 = cons([sym("bcond"), "hs", ".Lr5a_vf_rfr"], __th_69);
  const __th_71 = cons([sym("movz"), 9n, 16n, 0n], __th_70);
  const __th_72 = cons([sym("orr-r"), 15n, 15n, 9n], __th_71);
  const __th_73 = cons([sym("lbl"), ".Lr5a_vf_rfr"], __th_72);
  const __th_74 = cons([sym("movz"), 27n, 0n, 0n], __th_73);
  const __th_75 = cons([sym("lbl"), ".Lr5a_vf_ril"], __th_74);
  const __th_76 = cons([sym("ubfm"), 6n, 27n, 2n, 3n], __th_75);
  const __th_77 = cons([sym("ubfm"), 7n, 27n, 0n, 1n], __th_76);
  const __th_78 = cons([sym("orr-r-lsl"), 3n, 15n, 6n, 5n], __th_77);
  const __th_79 = cons([sym("cbz"), 6n, ".Lr5a_vf_rsy"], __th_78);
  const __th_80 = cons([sym("movz"), 9n, 1n, 0n], __th_79);
  const __th_81 = cons([sym("orr-r"), 3n, 3n, 9n], __th_80);
  const __th_82 = cons([sym("lbl"), ".Lr5a_vf_rsy"], __th_81);
  const __th_83 = cons([sym("cbz"), 7n, ".Lr5a_vf_rsx"], __th_82);
  const __th_84 = cons([sym("movz"), 9n, 2n, 0n], __th_83);
  const __th_85 = cons([sym("orr-r"), 3n, 3n, 9n], __th_84);
  const __th_86 = cons([sym("lbl"), ".Lr5a_vf_rsx"], __th_85);
  const __th_87 = cons([sym("cmp-i"), 7n, 3n], __th_86);
  const __th_88 = cons([sym("bcond"), "hs", ".Lr5a_vf_rst"], __th_87);
  const __th_89 = cons([sym("movz"), 9n, 4n, 0n], __th_88);
  const __th_90 = cons([sym("orr-r"), 3n, 3n, 9n], __th_89);
  const __th_91 = cons([sym("lbl"), ".Lr5a_vf_rst"], __th_90);
  const __th_92 = cons([sym("add-i"), 8n, 21n, 4n], __th_91);
  const __th_93 = cons([sym("ldr-rb"), 0n, 8n, 27n, 0n], __th_92);
  const __th_94 = cons([sym("mov-rr"), 2n, 12n], __th_93);
  const __th_95 = cons([sym("mul"), 8n, 6n, 12n], __th_94);
  const __th_96 = cons([sym("add-r-lsl"), 1n, 13n, 8n, 2n], __th_95);
  const __th_97 = cons([sym("add-r-lsl"), 1n, 1n, 7n, 2n], __th_96);
  const __th_98 = cons([sym("str-x"), 1n, 31n, 120n], __th_97);
  const __th_99 = cons([sym("bl"), ".Lr5a_p4"], __th_98);
  const __th_100 = cons([sym("ubfm"), 8n, 14n, 1n, 1n], __th_99);
  const __th_101 = cons([sym("cbz"), 8n, ".Lr5a_vf_rin"], __th_100);
  const __th_102 = cons([sym("ldr-rb"), 3n, 16n, 27n, 0n], __th_101);
  const __th_103 = cons([sym("cbz"), 3n, ".Lr5a_vf_rin"], __th_102);
  const __th_104 = cons([sym("add-r-lsl"), 0n, 17n, 27n, 5n], __th_103);
  const __th_105 = cons([sym("mov-rr"), 2n, 12n], __th_104);
  const __th_106 = cons([sym("ldr-x"), 1n, 31n, 120n], __th_105);
  const __th_107 = cons([sym("bl"), ".Lr5a_vi_sub"], __th_106);
  const __th_108 = cons([sym("lbl"), ".Lr5a_vf_rin"], __th_107);
  const __th_109 = cons([sym("add-i"), 27n, 27n, 1n], __th_108);
  const __th_110 = cons([sym("cmp-i"), 27n, 16n], __th_109);
  const __th_111 = cons([sym("bcond"), "lo", ".Lr5a_vf_ril"], __th_110);
  const __th_112 = cons([sym("lbl"), ".Lr5a_vf_ruv"], __th_111);
  const __th_113 = cons([sym("ubfm"), 12n, 12n, 1n, 63n], __th_112);
  const __th_114 = cons([sym("ldr-x"), 13n, 31n, 72n], __th_113);
  const __th_115 = cons([sym("ldr-x"), 15n, 31n, 80n], __th_114);
  const __th_116 = cons([sym("ldr-b"), 0n, 21n, 3n], __th_115);
  const __th_117 = cons([sym("mov-rr"), 1n, 13n], __th_116);
  const __th_118 = cons([sym("mov-rr"), 2n, 12n], __th_117);
  const __th_119 = cons([sym("movz"), 3n, 8n, 0n], __th_118);
  const __th_120 = cons([sym("ldr-x"), 4n, 31n, 32n], __th_119);
  const __th_121 = cons([sym("ldr-x"), 5n, 31n, 56n], __th_120);
  const __th_122 = cons([sym("cmp-i"), 5n, 0n], __th_121);
  const __th_123 = cons([sym("cset"), 5n, "ne"], __th_122);
  const __th_124 = cons([sym("bl"), ".Lr5a_psq"], __th_123);
  const __th_125 = cons([sym("ldr-b"), 0n, 21n, 3n], __th_124);
  const __th_126 = cons([sym("mov-rr"), 1n, 15n], __th_125);
  const __th_127 = cons([sym("mov-rr"), 2n, 12n], __th_126);
  const __th_128 = cons([sym("movz"), 3n, 8n, 0n], __th_127);
  const __th_129 = cons([sym("ldr-x"), 4n, 31n, 32n], __th_128);
  const __th_130 = cons([sym("ldr-x"), 5n, 31n, 56n], __th_129);
  const __th_131 = cons([sym("cmp-i"), 5n, 0n], __th_130);
  const __th_132 = cons([sym("cset"), 5n, "ne"], __th_131);
  const __th_133 = cons([sym("bl"), ".Lr5a_psq"], __th_132);
  const __th_134 = cons([sym("ubfm"), 0n, 14n, 1n, 1n], __th_133);
  const __th_135 = cons([sym("cbz"), 0n, ".Lr5a_vf_mbdn"], __th_134);
  const __th_136 = cons([sym("movz"), 27n, 16n, 0n], __th_135);
  const __th_137 = cons([sym("lbl"), ".Lr5a_vf_ruvl"], __th_136);
  const __th_138 = cons([sym("ldr-rb"), 3n, 16n, 27n, 0n], __th_137);
  const __th_139 = cons([sym("cbz"), 3n, ".Lr5a_vf_ruvn"], __th_138);
  const __th_140 = cons([sym("add-r-lsl"), 0n, 17n, 27n, 5n], __th_139);
  const __th_141 = cons([sym("mov-rr"), 2n, 12n], __th_140);
  const __th_142 = cons([sym("cmp-i"), 27n, 20n], __th_141);
  const __th_143 = cons([sym("csel"), 1n, 13n, 15n, "lo"], __th_142);
  const __th_144 = cons([sym("ubfm"), 6n, 27n, 1n, 1n], __th_143);
  const __th_145 = cons([sym("ubfm"), 7n, 27n, 0n, 0n], __th_144);
  const __th_146 = cons([sym("mul"), 6n, 6n, 12n], __th_145);
  const __th_147 = cons([sym("add-r-lsl"), 1n, 1n, 6n, 2n], __th_146);
  const __th_148 = cons([sym("add-r-lsl"), 1n, 1n, 7n, 2n], __th_147);
  const __th_149 = cons([sym("bl"), ".Lr5a_vi_sub"], __th_148);
  const __th_150 = cons([sym("lbl"), ".Lr5a_vf_ruvn"], __th_149);
  const __th_151 = cons([sym("add-i"), 27n, 27n, 1n], __th_150);
  const __th_152 = cons([sym("cmp-i"), 27n, 24n], __th_151);
  const __th_153 = cons([sym("bcond"), "lo", ".Lr5a_vf_ruvl"], __th_152);
  return cons([sym("b"), ".Lr5a_vf_mbdn"], __th_153);
}

/** Emit register-promoted Y2 + 24-block Y/U/V decode body for `.Lr5a_vp8_res` (x27=bidx, x3=cptr, x17=has_nz|(first_k<<2)). */
// local
function xaR5aVp8MbBody(acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = cons([sym("lbl"), ".Lr5a_vf_emp"], __th_1);
  const __th_3 = cons([sym("cmp-i"), 27n, 24n], __th_2);
  const __th_4 = cons([sym("bcond"), "eq", ".Lr5a_vf_y2e"], __th_3);
  const __th_5 = cons([sym("add-i"), 6n, 31n, 192n], __th_4);
  const __th_6 = cons([sym("str-rb"), 8n, 6n, 27n, 0n], __th_5);
  const __th_7 = cons([sym("add-i"), 7n, 31n, 216n], __th_6);
  const __th_8 = cons([sym("str-rb"), 31n, 7n, 12n, 0n], __th_7);
  const __th_9 = cons([sym("add-i"), 7n, 31n, 232n], __th_8);
  const __th_10 = cons([sym("str-rb"), 31n, 7n, 13n, 0n], __th_9);
  const __th_11 = cons([sym("add-i"), 27n, 27n, 1n], __th_10);
  const __th_12 = cons([sym("add-i"), 3n, 3n, 32n], __th_11);
  const __th_13 = cons([sym("b"), ".Lr5a_vf_blp"], __th_12);
  const __th_14 = cons([sym("lbl"), ".Lr5a_vf_y2e"], __th_13);
  const __th_15 = cons([sym("str-b"), 31n, 31n, 224n], __th_14);
  const __th_16 = cons([sym("str-b"), 31n, 31n, 240n], __th_15);
  const __th_17 = cons([sym("b"), ".Lr5a_vf_ystart"], __th_16);
  const __th_18 = cons([sym("lbl"), ".Lr5a_vf_bret"], __th_17);
  const __th_19 = cons([sym("cmp-i"), 27n, 24n], __th_18);
  const __th_20 = cons([sym("bcond"), "ne", ".Lr5a_vf_fyuv"], __th_19);
  const __th_21 = cons([sym("movz"), 6n, 11n, 0n], __th_20);
  const __th_22 = cons([sym("str-b"), 6n, 31n, 224n], __th_21);
  const __th_23 = cons([sym("str-b"), 6n, 31n, 240n], __th_22);
  const __th_24 = cons([sym("movz"), 17n, 1n, 0n], __th_23);
  const __th_25 = xaR5aVp8Wht(__th_24);
  const __th_26 = cons([sym("lbl"), ".Lr5a_vf_ystart"], __th_25);
  const __th_27 = cons([sym("ldr-x"), 6n, 31n, 88n], __th_26);
  const __th_28 = cons([sym("ldr-x"), 7n, 31n, 96n], __th_27);
  const __th_29 = cons([sym("mov-rr"), 10n, 20n], __th_28);
  const __th_30 = cons([sym("cbnz"), 7n, ".Lr5a_vf_ysi4"], __th_29);
  const __th_31 = cons([sym("add-i"), 17n, 17n, 4n], __th_30);
  const __th_32 = cons([sym("b"), ".Lr5a_vf_ysa"], __th_31);
  const __th_33 = cons([sym("lbl"), ".Lr5a_vf_ysi4"], __th_32);
  const __th_34 = cons([sym("add-i"), 10n, 20n, 792n], __th_33);
  const __th_35 = cons([sym("lbl"), ".Lr5a_vf_ysa"], __th_34);
  const __th_36 = cons([sym("ldr-h"), 4n, 6n, 0n], __th_35);
  const __th_37 = cons([sym("ldr-h"), 5n, 6n, 2n], __th_36);
  const __th_38 = cons([sym("movz"), 27n, 0n, 0n], __th_37);
  const __th_39 = cons([sym("add-i"), 3n, 31n, 256n], __th_38);
  const __th_40 = cons([sym("lbl"), ".Lr5a_vf_blp"], __th_39);
  const __th_41 = cons([sym("cmp-i"), 27n, 24n], __th_40);
  const __th_42 = cons([sym("bcond"), "hs", ".Lr5a_vf_rdone"], __th_41);
  const __th_43 = cons([sym("cmp-i"), 27n, 16n], __th_42);
  const __th_44 = cons([sym("bcond"), "ne", ".Lr5a_vf_bctx"], __th_43);
  const __th_45 = cons([sym("ldr-x"), 6n, 31n, 88n], __th_44);
  const __th_46 = cons([sym("ubfm"), 17n, 17n, 0n, 1n], __th_45);
  const __th_47 = cons([sym("add-i"), 10n, 20n, 528n], __th_46);
  const __th_48 = cons([sym("ldr-h"), 4n, 6n, 8n], __th_47);
  const __th_49 = cons([sym("ldr-h"), 5n, 6n, 10n], __th_48);
  const __th_50 = cons([sym("lbl"), ".Lr5a_vf_bctx"], __th_49);
  const __th_51 = cons([sym("add-i"), 6n, 15n, 16n], __th_50);
  const __th_52 = cons([sym("ldr-rb"), 6n, 6n, 27n, 0n], __th_51);
  const __th_53 = cons([sym("ubfm"), 12n, 6n, 0n, 3n], __th_52);
  const __th_54 = cons([sym("add-i"), 7n, 31n, 216n], __th_53);
  const __th_55 = cons([sym("ldr-rb"), 9n, 7n, 12n, 0n], __th_54);
  const __th_56 = cons([sym("ubfm"), 13n, 6n, 4n, 7n], __th_55);
  const __th_57 = cons([sym("add-i"), 7n, 31n, 232n], __th_56);
  const __th_58 = cons([sym("ldr-rb"), 7n, 7n, 13n, 0n], __th_57);
  const __th_59 = cons([sym("add-r"), 9n, 9n, 7n], __th_58);
  const __th_60 = cons([sym("ubfm"), 8n, 17n, 2n, 2n], __th_59);
  const __th_61 = cons([sym("b"), ".Lr5a_vf_dec"], __th_60);
  const __th_62 = cons([sym("lbl"), ".Lr5a_vf_rdone"], __th_61);
  const __th_63 = cons([sym("ubfm"), 17n, 17n, 0n, 1n], __th_62);
  const __th_64 = cons([sym("str-x"), 17n, 31n, 104n], __th_63);
  const __th_65 = cons([sym("b"), ".Lr5a_vf_recon"], __th_64);
  const __th_66 = cons([sym("lbl"), ".Lr5a_vf_fyuv"], __th_65);
  const __th_67 = cons([sym("add-i"), 6n, 31n, 192n], __th_66);
  const __th_68 = cons([sym("str-rb"), 8n, 6n, 27n, 0n], __th_67);
  const __th_69 = cons([sym("ubfm"), 7n, 17n, 2n, 2n], __th_68);
  const __th_70 = cons([sym("movz"), 11n, 0n, 0n], __th_69);
  const __th_71 = cons([sym("cmp-r"), 8n, 7n], __th_70);
  const __th_72 = cons([sym("bcond"), "le", ".Lr5a_vf_fn0"], __th_71);
  const __th_73 = cons([sym("movz"), 11n, 11n, 0n], __th_72);
  const __th_74 = cons([sym("cmp-i"), 8n, 1n], __th_73);
  const __th_75 = cons([sym("bcond"), "gt", ".Lr5a_vf_fshz"], __th_74);
  const __th_76 = cons([sym("ldr-h"), 6n, 3n, 0n], __th_75);
  const __th_77 = cons([sym("cbz"), 6n, ".Lr5a_vf_fn0"], __th_76);
  const __th_78 = cons([sym("lbl"), ".Lr5a_vf_fshz"], __th_77);
  const __th_79 = cons([sym("movz"), 6n, 2n, 0n], __th_78);
  const __th_80 = cons([sym("orr-r"), 17n, 17n, 6n], __th_79);
  const __th_81 = cons([sym("lbl"), ".Lr5a_vf_fn0"], __th_80);
  const __th_82 = cons([sym("add-i"), 6n, 15n, 16n], __th_81);
  const __th_83 = cons([sym("ldr-rb"), 6n, 6n, 27n, 0n], __th_82);
  const __th_84 = cons([sym("ubfm"), 1n, 6n, 0n, 3n], __th_83);
  const __th_85 = cons([sym("add-i"), 7n, 31n, 216n], __th_84);
  const __th_86 = cons([sym("str-rb"), 11n, 7n, 1n, 0n], __th_85);
  const __th_87 = cons([sym("ubfm"), 1n, 6n, 4n, 7n], __th_86);
  const __th_88 = cons([sym("add-i"), 7n, 31n, 232n], __th_87);
  const __th_89 = cons([sym("str-rb"), 11n, 7n, 1n, 0n], __th_88);
  const __th_90 = cons([sym("add-i"), 27n, 27n, 1n], __th_89);
  const __th_91 = cons([sym("add-i"), 3n, 3n, 32n], __th_90);
  return cons([sym("b"), ".Lr5a_vf_blp"], __th_91);
}

/**
 * Emit AArch64 fused whole-row VP8 decoder `.Lr5a_vp8_res` (`rt_r5_vp8_lpf_hw` bits16..19 == 1, flt=20 mode=0).
 * Enables Alien's 3-slot L1/L2-hot streaming VP8 pipeline natively on Android ARM64 & Apple Silicon!
 */
export function xaR5aVp8ResOnto(acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = cons([sym("lbl"), ".Lr5a_vp8_res"], __th_1);
  const __th_3 = cons([sym("sub-i"), 31n, 31n, 1216n], __th_2);
  const __th_4 = xaR5aLpf16SpRegs(sym("str-x"), 19n, 27n, 1136n, __th_3);
  const __th_5 = cons([sym("str-x"), 30n, 31n, 1208n], __th_4);
  const __th_6 = cons([sym("mov-rr"), 19n, 1n], __th_5);
  const __th_7 = cons([sym("mov-rr"), 20n, 3n], __th_6);
  const __th_8 = cons([sym("str-x"), 2n, 31n, 0n], __th_7);
  const __th_9 = cons([sym("str-x"), 1n, 31n, 8n], __th_8);
  const __th_10 = cons([sym("ubfm"), 6n, 0n, 20n, 20n], __th_9);
  const __th_11 = cons([sym("str-x"), 6n, 31n, 32n], __th_10);
  const __th_12 = cons([sym("ubfm"), 7n, 0n, 21n, 31n], __th_11);
  const __th_13 = cons([sym("str-x"), 7n, 31n, 40n], __th_12);
  const __th_14 = cons([sym("ubfm"), 0n, 0n, 32n, 63n], __th_13);
  const __th_15 = cons([sym("add-r"), 22n, 2n, 0n], __th_14);
  const __th_16 = cons([sym("sub-i"), 22n, 22n, 4n], __th_15);
  const __th_17 = cons([sym("ubfm"), 8n, 7n, 60n, 59n], __th_16);
  const __th_18 = cons([sym("str-x"), 8n, 31n, 48n], __th_17);
  const __th_19 = cons([sym("add-r-lsl"), 9n, 8n, 8n, 3n], __th_18);
  const __th_20 = cons([sym("ubfm"), 9n, 9n, 61n, 60n], __th_19);
  const __th_21 = cons([sym("add-r"), 9n, 19n, 9n], __th_20);
  const __th_22 = cons([sym("str-x"), 9n, 31n, 16n], __th_21);
  const __th_23 = cons([sym("ubfm"), 10n, 7n, 63n, 62n], __th_22);
  const __th_24 = cons([sym("add-i"), 10n, 10n, 103n], __th_23);
  const __th_25 = cons([sym("ubfm"), 10n, 10n, 3n, 63n], __th_24);
  const __th_26 = cons([sym("ubfm"), 10n, 10n, 61n, 60n], __th_25);
  const __th_27 = cons([sym("add-r"), 10n, 9n, 10n], __th_26);
  const __th_28 = cons([sym("str-x"), 10n, 31n, 24n], __th_27);
  const __th_29 = cons([sym("ldr-x"), 23n, 9n, 0n], __th_28);
  const __th_30 = cons([sym("add-r"), 23n, 23n, 2n], __th_29);
  const __th_31 = cons([sym("ldr-x"), 24n, 9n, 8n], __th_30);
  const __th_32 = cons([sym("ldr-x"), 25n, 9n, 16n], __th_31);
  const __th_33 = cons([sym("sub-i"), 25n, 25n, 1n], __th_32);
  const __th_34 = cons([sym("ldr-x"), 26n, 9n, 24n], __th_33);
  const __th_35 = cons([sym("movn"), 1n, 6n, 0n], __th_34);
  const __th_36 = cons([sym("cmp-r"), 26n, 1n], __th_35);
  const __th_37 = cons([sym("bcond"), "ge", ".Lr5a_vf_shi"], __th_36);
  const __th_38 = cons([sym("movz"), 24n, 0n, 0n], __th_37);
  const __th_39 = cons([sym("b"), ".Lr5a_vf_shd"], __th_38);
  const __th_40 = cons([sym("lbl"), ".Lr5a_vf_shi"], __th_39);
  const __th_41 = cons([sym("movz"), 1n, 56n, 0n], __th_40);
  const __th_42 = cons([sym("sub-r"), 1n, 1n, 26n], __th_41);
  const __th_43 = cons([sym("lslv"), 24n, 24n, 1n], __th_42);
  const __th_44 = cons([sym("lbl"), ".Lr5a_vf_shd"], __th_43);
  const __th_45 = cons([sym("str-x"), 31n, 31n, 56n], __th_44);
  const __th_46 = cons([sym("str-x"), 31n, 31n, 232n], __th_45);
  const __th_47 = cons([sym("str-x"), 31n, 31n, 240n], __th_46);
  const __th_48 = cons([sym("lbl"), ".Lr5a_vf_mlp"], __th_47);
  const __th_49 = cons([sym("ldr-x"), 0n, 31n, 56n], __th_48);
  const __th_50 = cons([sym("ldr-x"), 1n, 31n, 40n], __th_49);
  const __th_51 = cons([sym("cmp-r"), 0n, 1n], __th_50);
  const __th_52 = cons([sym("bcond"), "hs", ".Lr5a_vf_ok"], __th_51);
  const __th_53 = cons([sym("str-x"), 23n, 31n, 1088n], __th_52);
  const __th_54 = cons([sym("str-x"), 24n, 31n, 1096n], __th_53);
  const __th_55 = cons([sym("str-x"), 25n, 31n, 1104n], __th_54);
  const __th_56 = cons([sym("str-x"), 26n, 31n, 1112n], __th_55);
  const __th_57 = cons([sym("ldr-x"), 6n, 31n, 232n], __th_56);
  const __th_58 = cons([sym("str-x"), 6n, 31n, 1120n], __th_57);
  const __th_59 = cons([sym("ldr-b"), 6n, 31n, 240n], __th_58);
  const __th_60 = cons([sym("str-x"), 6n, 31n, 1128n], __th_59);
  const __th_61 = cons([sym("add-r-lsl"), 21n, 0n, 0n, 2n], __th_60);
  const __th_62 = cons([sym("add-r-lsl"), 21n, 20n, 21n, 2n], __th_61);
  const __th_63 = cons([sym("add-i"), 21n, 21n, 1456n], __th_62);
  const __th_64 = cons([sym("ldr-x"), 7n, 31n, 48n], __th_63);
  const __th_65 = cons([sym("ubfm"), 8n, 7n, 59n, 58n], __th_64);
  const __th_66 = cons([sym("add-r-lsl"), 8n, 8n, 0n, 4n], __th_65);
  const __th_67 = cons([sym("add-r"), 8n, 8n, 19n], __th_66);
  const __th_68 = cons([sym("str-x"), 8n, 31n, 64n], __th_67);
  const __th_69 = cons([sym("ubfm"), 8n, 7n, 58n, 57n], __th_68);
  const __th_70 = cons([sym("ubfm"), 9n, 7n, 61n, 60n], __th_69);
  const __th_71 = cons([sym("sub-r"), 8n, 8n, 9n], __th_70);
  const __th_72 = cons([sym("add-r-lsl"), 8n, 8n, 0n, 3n], __th_71);
  const __th_73 = cons([sym("add-r"), 8n, 8n, 19n], __th_72);
  const __th_74 = cons([sym("str-x"), 8n, 31n, 72n], __th_73);
  const __th_75 = cons([sym("ubfm"), 8n, 7n, 58n, 57n], __th_74);
  const __th_76 = cons([sym("ubfm"), 9n, 7n, 62n, 61n], __th_75);
  const __th_77 = cons([sym("add-r"), 8n, 8n, 9n], __th_76);
  const __th_78 = cons([sym("add-r-lsl"), 8n, 8n, 0n, 3n], __th_77);
  const __th_79 = cons([sym("add-r"), 8n, 8n, 19n], __th_78);
  const __th_80 = cons([sym("str-x"), 8n, 31n, 80n], __th_79);
  const __th_81 = cons([sym("ldr-x"), 11n, 31n, 16n], __th_80);
  const __th_82 = cons([sym("add-i"), 11n, 11n, 96n], __th_81);
  const __th_83 = cons([sym("add-r-lsl"), 11n, 11n, 0n, 1n], __th_82);
  const __th_84 = cons([sym("ldr-h"), 7n, 11n, 0n], __th_83);
  const __th_85 = cons([sym("cbnz"), 7n, ".Lr5a_vf_ntu"], __th_84);
  const __th_86 = cons([sym("str-x"), 31n, 31n, 216n], __th_85);
  const __th_87 = cons([sym("str-b"), 31n, 31n, 224n], __th_86);
  const __th_88 = cons([sym("b"), ".Lr5a_vf_ntdn"], __th_87);
  const __th_89 = cons([sym("lbl"), ".Lr5a_vf_ntu"], __th_88);
  const __th_90 = cons([sym("v-dup-gpr"), sym("b8"), 0n, 7n], __th_89);
  const __th_91 = cons([sym("movz"), 8n, 513n, 0n], __th_90);
  const __th_92 = cons([sym("movk"), 8n, 2052n, 1n], __th_91);
  const __th_93 = cons([sym("movk"), 8n, 8208n, 2n], __th_92);
  const __th_94 = cons([sym("movk"), 8n, 32832n, 3n], __th_93);
  const __th_95 = cons(xaR4aR2(2657550336n, 1n, 8n), __th_94);
  const __th_96 = cons([sym("v-and"), sym("b8"), 0n, 0n, 1n], __th_95);
  const __th_97 = cons([sym("v-cmeq"), sym("b8"), 0n, 0n, 1n], __th_96);
  const __th_98 = cons([sym("movz"), 6n, 11n, 0n], __th_97);
  const __th_99 = cons([sym("v-dup-gpr"), sym("b8"), 2n, 6n], __th_98);
  const __th_100 = cons([sym("v-and"), sym("b8"), 0n, 0n, 2n], __th_99);
  const __th_101 = cons([sym("str-d"), 0n, 31n, 216n], __th_100);
  const __th_102 = cons([sym("ubfm"), 8n, 7n, 8n, 8n], __th_101);
  const __th_103 = cons([sym("mul"), 8n, 8n, 6n], __th_102);
  const __th_104 = cons([sym("str-b"), 8n, 31n, 224n], __th_103);
  const __th_105 = cons([sym("lbl"), ".Lr5a_vf_ntdn"], __th_104);
  const __th_106 = cons([sym("ldr-b"), 0n, 21n, 2n], __th_105);
  const __th_107 = cons([sym("str-x"), 0n, 31n, 96n], __th_106);
  const __th_108 = cons([sym("str-x"), 31n, 31n, 104n], __th_107);
  const __th_109 = cons([sym("ldr-b"), 1n, 21n, 1n], __th_108);
  const __th_110 = cons([sym("cbz"), 1n, ".Lr5a_vf_nosk"], __th_109);
  const __th_111 = cons([sym("str-x"), 31n, 31n, 216n], __th_110);
  const __th_112 = cons([sym("str-x"), 31n, 31n, 232n], __th_111);
  const __th_113 = cons([sym("cbnz"), 0n, ".Lr5a_vf_recon"], __th_112);
  const __th_114 = cons([sym("str-b"), 31n, 31n, 224n], __th_113);
  const __th_115 = cons([sym("str-b"), 31n, 31n, 240n], __th_114);
  const __th_116 = cons([sym("b"), ".Lr5a_vf_recon"], __th_115);
  const __th_117 = cons([sym("lbl"), ".Lr5a_vf_nosk"], __th_116);
  const __th_118 = cons([sym("add-i"), 15n, 20n, 1328n], __th_117);
  const __th_119 = cons([sym("add-i"), 16n, 20n, 1312n], __th_118);
  const __th_120 = cons([sym("movz"), 17n, 0n, 0n], __th_119);
  const __th_121 = cons([sym("ldr-b"), 0n, 21n, 0n], __th_120);
  const __th_122 = cons([sym("ubfm"), 0n, 0n, 0n, 1n], __th_121);
  const __th_123 = cons([sym("add-r-lsl"), 1n, 0n, 0n, 1n], __th_122);
  const __th_124 = cons([sym("ubfm"), 1n, 1n, 62n, 61n], __th_123);
  const __th_125 = cons([sym("add-r"), 1n, 20n, 1n], __th_124);
  const __th_126 = cons([sym("add-i"), 1n, 1n, 1408n], __th_125);
  const __th_127 = cons([sym("str-x"), 1n, 31n, 88n], __th_126);
  const __th_128 = cons([sym("ldr-x"), 0n, 31n, 96n], __th_127);
  const __th_129 = cons([sym("cbnz"), 0n, ".Lr5a_vf_ystart"], __th_128);
  const __th_130 = cons([sym("movz"), 27n, 24n, 0n], __th_129);
  const __th_131 = cons([sym("movz"), 8n, 0n, 0n], __th_130);
  const __th_132 = cons([sym("add-i"), 10n, 20n, 264n], __th_131);
  const __th_133 = cons([sym("add-i"), 3n, 31n, 160n], __th_132);
  const __th_134 = cons([sym("ldr-h"), 4n, 1n, 4n], __th_133);
  const __th_135 = cons([sym("ldr-h"), 5n, 1n, 6n], __th_134);
  const __th_136 = cons([sym("ldr-b"), 9n, 31n, 224n], __th_135);
  const __th_137 = cons([sym("ldr-b"), 2n, 31n, 240n], __th_136);
  const __th_138 = cons([sym("add-r"), 9n, 9n, 2n], __th_137);
  const __th_139 = cons([sym("b"), ".Lr5a_vf_dec"], __th_138);
  const __th_140 = xaR5aVp8MbBody(__th_139);
  const __th_141 = cons([sym("lbl"), ".Lr5a_vf_mbdn"], __th_140);
  const __th_142 = cons([sym("ldr-d"), 0n, 31n, 216n], __th_141);
  const __th_143 = cons([sym("v-movi0"), 2n], __th_142);
  const __th_144 = cons([sym("v-cmeq"), sym("b8"), 0n, 0n, 2n], __th_143);
  const __th_145 = cons([sym("movz"), 8n, 513n, 0n], __th_144);
  const __th_146 = cons([sym("movk"), 8n, 2052n, 1n], __th_145);
  const __th_147 = cons([sym("movk"), 8n, 8208n, 2n], __th_146);
  const __th_148 = cons([sym("movk"), 8n, 32832n, 3n], __th_147);
  const __th_149 = cons(xaR4aR2(2657550336n, 1n, 8n), __th_148);
  const __th_150 = cons([sym("v-and"), sym("b8"), 0n, 0n, 1n], __th_149);
  const __th_151 = cons([sym("v-eor"), sym("b8"), 0n, 0n, 1n], __th_150);
  const __th_152 = cons([sym("addv-8b"), 0n, 0n], __th_151);
  const __th_153 = cons([sym("v-umov-b"), 7n, 0n, 0n], __th_152);
  const __th_154 = cons([sym("ldr-b"), 8n, 31n, 224n], __th_153);
  const __th_155 = cons([sym("cmp-i"), 8n, 0n], __th_154);
  const __th_156 = cons([sym("cset"), 8n, "ne"], __th_155);
  const __th_157 = cons([sym("orr-r-lsl"), 7n, 7n, 8n, 8n], __th_156);
  const __th_158 = cons([sym("ldr-x"), 0n, 31n, 56n], __th_157);
  const __th_159 = cons([sym("ldr-x"), 11n, 31n, 16n], __th_158);
  const __th_160 = cons([sym("add-i"), 11n, 11n, 96n], __th_159);
  const __th_161 = cons([sym("add-r-lsl"), 11n, 11n, 0n, 1n], __th_160);
  const __th_162 = cons([sym("str-h"), 7n, 11n, 0n], __th_161);
  const __th_163 = cons([sym("ldr-b"), 2n, 21n, 0n], __th_162);
  const __th_164 = cons([sym("ubfm"), 2n, 2n, 0n, 1n], __th_163);
  const __th_165 = cons([sym("ldr-x"), 6n, 31n, 96n], __th_164);
  const __th_166 = cons([sym("add-r-lsl"), 2n, 6n, 2n, 1n], __th_165);
  const __th_167 = cons([sym("ldr-x"), 11n, 31n, 16n], __th_166);
  const __th_168 = cons([sym("add-i"), 11n, 11n, 64n], __th_167);
  const __th_169 = cons([sym("ldr-rw"), 2n, 11n, 2n, 1n], __th_168);
  const __th_170 = cons([sym("cbnz"), 6n, ".Lr5a_vf_lfst"], __th_169);
  const __th_171 = cons([sym("ldr-b"), 7n, 21n, 1n], __th_170);
  const __th_172 = cons([sym("cbnz"), 7n, ".Lr5a_vf_lfsk"], __th_171);
  const __th_173 = cons([sym("ldr-x"), 7n, 31n, 104n], __th_172);
  const __th_174 = cons([sym("ubfm"), 7n, 7n, 1n, 1n], __th_173);
  const __th_175 = cons([sym("cbnz"), 7n, ".Lr5a_vf_lfst"], __th_174);
  const __th_176 = cons([sym("lbl"), ".Lr5a_vf_lfsk"], __th_175);
  const __th_177 = cons([sym("movz"), 7n, 256n, 1n], __th_176);
  const __th_178 = cons([sym("orr-r"), 2n, 2n, 7n], __th_177);
  const __th_179 = cons([sym("lbl"), ".Lr5a_vf_lfst"], __th_178);
  const __th_180 = cons([sym("ldr-x"), 11n, 31n, 24n], __th_179);
  const __th_181 = cons([sym("str-rw"), 2n, 11n, 0n, 1n], __th_180);
  const __th_182 = cons([sym("add-i"), 0n, 0n, 1n], __th_181);
  const __th_183 = cons([sym("str-x"), 0n, 31n, 56n], __th_182);
  const __th_184 = cons([sym("b"), ".Lr5a_vf_mlp"], __th_183);
  const __th_185 = cons([sym("lbl"), ".Lr5a_vf_eof"], __th_184);
  const __th_186 = cons([sym("ldr-x"), 23n, 31n, 1088n], __th_185);
  const __th_187 = cons([sym("ldr-x"), 24n, 31n, 1096n], __th_186);
  const __th_188 = cons([sym("ldr-x"), 25n, 31n, 1104n], __th_187);
  const __th_189 = cons([sym("ldr-x"), 26n, 31n, 1112n], __th_188);
  const __th_190 = cons([sym("ldr-x"), 6n, 31n, 1120n], __th_189);
  const __th_191 = cons([sym("str-x"), 6n, 31n, 232n], __th_190);
  const __th_192 = cons([sym("ldr-x"), 6n, 31n, 1128n], __th_191);
  const __th_193 = cons([sym("str-b"), 6n, 31n, 240n], __th_192);
  const __th_194 = cons([sym("movz"), 7n, 2n, 0n], __th_193);
  const __th_195 = cons([sym("b"), ".Lr5a_vf_fin"], __th_194);
  const __th_196 = cons([sym("lbl"), ".Lr5a_vf_ok"], __th_195);
  const __th_197 = cons([sym("movz"), 7n, 1n, 0n], __th_196);
  const __th_198 = cons([sym("lbl"), ".Lr5a_vf_fin"], __th_197);
  const __th_199 = cons([sym("cmp-i"), 26n, 52n], __th_198);
  const __th_200 = cons([sym("bcond"), "le", ".Lr5a_vf_fok"], __th_199);
  const __th_201 = cons([sym("ldr-x"), 2n, 31n, 0n], __th_200);
  const __th_202 = cons([sym("cmp-r"), 23n, 2n], __th_201);
  const __th_203 = cons([sym("bcond"), "ls", ".Lr5a_vf_fok"], __th_202);
  const __th_204 = cons([sym("sub-i"), 26n, 26n, 8n], __th_203);
  const __th_205 = cons([sym("sub-i"), 23n, 23n, 1n], __th_204);
  const __th_206 = cons([sym("lbl"), ".Lr5a_vf_fok"], __th_205);
  const __th_207 = cons([sym("movn"), 1n, 6n, 0n], __th_206);
  const __th_208 = cons([sym("cmp-r"), 26n, 1n], __th_207);
  const __th_209 = cons([sym("bcond"), "ge", ".Lr5a_vf_sho"], __th_208);
  const __th_210 = cons([sym("movz"), 24n, 0n, 0n], __th_209);
  const __th_211 = cons([sym("b"), ".Lr5a_vf_shod"], __th_210);
  const __th_212 = cons([sym("lbl"), ".Lr5a_vf_sho"], __th_211);
  const __th_213 = cons([sym("movz"), 1n, 56n, 0n], __th_212);
  const __th_214 = cons([sym("sub-r"), 1n, 1n, 26n], __th_213);
  const __th_215 = cons([sym("lsrv"), 24n, 24n, 1n], __th_214);
  const __th_216 = cons([sym("lbl"), ".Lr5a_vf_shod"], __th_215);
  const __th_217 = cons([sym("movz"), 6n, 0n, 0n], __th_216);
  const __th_218 = cons([sym("movz"), 1n, 0n, 0n], __th_217);
  const __th_219 = cons([sym("add-i"), 8n, 31n, 232n], __th_218);
  const __th_220 = cons([sym("lbl"), ".Lr5a_vf_pkl"], __th_219);
  const __th_221 = cons([sym("ldr-rb"), 9n, 8n, 1n, 0n], __th_220);
  const __th_222 = cons([sym("cbz"), 9n, ".Lr5a_vf_pkl0"], __th_221);
  const __th_223 = cons([sym("movz"), 10n, 1n, 0n], __th_222);
  const __th_224 = cons([sym("lslv"), 10n, 10n, 1n], __th_223);
  const __th_225 = cons([sym("orr-r"), 6n, 6n, 10n], __th_224);
  const __th_226 = cons([sym("lbl"), ".Lr5a_vf_pkl0"], __th_225);
  const __th_227 = cons([sym("add-i"), 1n, 1n, 1n], __th_226);
  const __th_228 = cons([sym("cmp-i"), 1n, 9n], __th_227);
  const __th_229 = cons([sym("bcond"), "lo", ".Lr5a_vf_pkl"], __th_228);
  const __th_230 = cons([sym("ldr-x"), 11n, 31n, 16n], __th_229);
  const __th_231 = cons([sym("ldr-x"), 2n, 31n, 0n], __th_230);
  const __th_232 = cons([sym("sub-r"), 23n, 23n, 2n], __th_231);
  const __th_233 = cons([sym("add-i"), 25n, 25n, 1n], __th_232);
  const __th_234 = cons([sym("str-x"), 23n, 11n, 0n], __th_233);
  const __th_235 = cons([sym("str-x"), 24n, 11n, 8n], __th_234);
  const __th_236 = cons([sym("str-x"), 25n, 11n, 16n], __th_235);
  const __th_237 = cons([sym("str-x"), 26n, 11n, 24n], __th_236);
  const __th_238 = cons([sym("ldr-x"), 0n, 31n, 56n], __th_237);
  const __th_239 = cons([sym("str-x"), 0n, 11n, 40n], __th_238);
  const __th_240 = cons([sym("str-x"), 6n, 11n, 48n], __th_239);
  const __th_241 = cons([sym("str-x"), 7n, 11n, 56n], __th_240);
  const __th_242 = xaR5aLpf16SpRegs(sym("ldr-x"), 19n, 27n, 1136n, __th_241);
  const __th_243 = cons([sym("ldr-x"), 30n, 31n, 1208n], __th_242);
  const __th_244 = cons([sym("add-i"), 31n, 31n, 1216n], __th_243);
  const __th_245 = cons([sym("movz"), 0n, 1n, 0n], __th_244);
  const __th_246 = cons([sym("b"), ".Lr5l_exit"], __th_245);
  const __th_247 = xaR5aVp8DecBlk(__th_246);
  const __th_248 = xaR5aVp8Recon(__th_247);
  const __th_249 = xaR5aVp8IdctOne(__th_248);
  const __th_250 = xaR5aVp8PredSq(__th_249);
  const __th_251 = xaR5aVp8Pred4x4A(__th_250);
  return xaR5aVp8Pred4x4B(__th_251);
}

