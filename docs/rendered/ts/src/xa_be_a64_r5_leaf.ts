// [Alien pure view (ts) | 100 fns, 0 structs | 0 effectful]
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
function al_at(v: any, i: any): any { // at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
  if (v === null) return null;
  const b = typeof v === "string" ? al_bytes(v) : v; // strings are byte strings (UTF-8)
  const k = i < 0 ? b.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= b.length) throw new Error("Index out of bounds");
  return (b instanceof Uint8Array || b instanceof Int32Array) ? BigInt(b[k]) : b[k]; // integer-typed arrays hold Numbers: widen to BigInt
}
function al_len(v: any): any { // len: nil -> 0n, strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  if (v === null) return 0n;
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}
function al_sub(s: any, i: any, j: any): any { // sub: byte-string slice. APPROXIMATE: a cut inside a multi-byte character decodes to U+FFFD (JS strings cannot hold raw bytes)
  if (typeof s !== "string") return s.slice(al_idx(i), al_idx(j));
  return new TextDecoder().decode(al_bytes(s).slice(al_idx(i), al_idx(j)));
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
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** Parse unsigned decimal integer in `s[i..e)`. */
export function xaSbaDu(s: unknown, i: unknown, e: unknown, acc: unknown): unknown {
  if ((i >= e)) {
    return acc;
  } else {
    return xaSbaDu(s, al_wrap((i + 1n)), e, al_wrap((al_wrap((acc * 10n)) + al_wrap((al_at(s, i) - 48n)))));
  }
}

/** Parse one AArch64 IR token (signed/unsigned int, `.label`, `:str`, quoted string, or symbol) from `s[i..nx)`. */
// local
function xaSbaTok(s: unknown, i: unknown, nx: unknown): unknown {
  const b0 = al_at(s, i);
  if (((b0 >= 48n) && (b0 <= 57n))) {
    return xaSbaDu(s, i, nx, 0n);
  } else if (((b0 === 45n) &&
    (al_wrap((i + 1n)) < nx) &&
    (al_at(s, al_wrap((i + 1n))) >= 48n) &&
    (al_at(s, al_wrap((i + 1n))) <= 57n))) {
    return al_wrap((0n - xaSbaDu(s, al_wrap((i + 1n)), nx, 0n)));
  } else if ((b0 === 46n)) {
    return al_sub(s, i, nx);
  } else if ((b0 === 58n)) {
    return al_sub(s, al_wrap((i + 1n)), nx);
  } else if ((b0 === 34n)) {
    return al_sub(s, al_wrap((i + 1n)), al_wrap((nx - 1n)));
  } else {
    return stringToSymbol(al_sub(s, i, nx));
  }
}

/** Split one space-delimited AArch64 instruction in `s[i..e)` into an IR list. */
// local
function xaSbaIns(s: unknown, i: unknown, e: unknown, acc: unknown): unknown {
  if ((i >= e)) {
    return reverse(acc);
  } else {
    const sp = stringFind(s, " ", i);
    const nx = (((sp < 0n) || (sp > e)) ? e : sp);
    return xaSbaIns(s, al_wrap((nx + 1n)), e, cons(xaSbaTok(s, i, nx), acc));
  }
}

/** Decode semicolon-delimited AArch64 IR and compact NEON shorthands (`a/s/m/u/o/e/n/r2/r3`) onto `acc`. */
// local
function xaSbaSlp(s: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    const sc = stringFind(s, ";", i);
    const e = ((sc < 0n) ? n : sc);
    const ins = xaSbaIns(s, i, e, null);
    const op = head(ins);
    const r = tail(ins);
    return xaSbaSlp(s, al_wrap((e + 1n)), n, cons(
      (() => {
        switch (op) {
          case sym("r2"):
          {
            return xaR4aR2(head(r), head(tail(r)), nth(2n, r));
          }
          case sym("r3"):
          {
            return xaR4aR3(head(r), head(tail(r)), nth(2n, r), nth(3n, r));
          }
          case sym("a"):
          {
            return cons(sym("v-add"), cons(sym("s4"), r));
          }
          case sym("s"):
          {
            return cons(sym("v-sub"), cons(sym("s4"), r));
          }
          case sym("m"):
          {
            return cons(sym("v-mul"), cons(sym("s4"), r));
          }
          case sym("u"):
          {
            return cons(sym("v-ushr"), cons(sym("s4"), r));
          }
          case sym("o"):
          {
            return cons(sym("v-orr"), cons(sym("b16"), r));
          }
          case sym("e"):
          {
            return cons(sym("v-eor"), cons(sym("b16"), r));
          }
          case sym("n"):
          {
            return cons(sym("v-and"), cons(sym("b16"), r));
          }
          case sym("l"):
          {
            return cons(sym("lbl"), r);
          }
          case sym("bc"):
          {
            return [sym("bcond"), al_str(head(r)), head(tail(r))];
          }
          case sym("sx"):
          {
            return cons(sym("str-x"), r);
          }
          case sym("lx"):
          {
            return cons(sym("ldr-x"), r);
          }
          case sym("sw"):
          {
            return cons(sym("str-w"), r);
          }
          case sym("lw"):
          {
            return cons(sym("ldr-w"), r);
          }
          case sym("lb"):
          {
            return cons(sym("ldr-b"), r);
          }
          case sym("ai"):
          {
            return cons(sym("add-i"), r);
          }
          case sym("si"):
          {
            return cons(sym("sub-i"), r);
          }
          case sym("ar"):
          {
            return cons(sym("add-r"), r);
          }
          case sym("sr"):
          {
            return cons(sym("sub-r"), r);
          }
          case sym("al"):
          {
            return cons(sym("add-r-lsl"), r);
          }
          case sym("ci"):
          {
            return cons(sym("cmp-i"), r);
          }
          case sym("cr"):
          {
            return cons(sym("cmp-r"), r);
          }
          case sym("mz"):
          {
            return cons(sym("movz"), r);
          }
          case sym("mr"):
          {
            return cons(sym("mov-rr"), r);
          }
          case sym("ub"):
          {
            return cons(sym("ubfm"), r);
          }
          case sym("sb"):
          {
            return cons(sym("sbfm"), r);
          }
          case sym("ru"):
          {
            return cons(sym("raw-u32"), r);
          }
          default:
          {
            return ins;
          }
        }
      })(),
      acc
    ));
  }
}

/** Emit semicolon-delimited AArch64 instruction string `s` onto `acc`. */
export function xaSbaS(s: unknown, acc: unknown): unknown {
  if (al_equal(s, "")) {
    return acc;
  } else {
    return xaSbaSlp(s, 0n, al_len(s), acc);
  }
}

/** Emit exact 2-byte (bpp==2), 3-byte (bpp==3), or 4-byte (bpp==4) store of w12 to [x1], advance by x5 (bpp). */
// local
function xaR5aPngStPx(l23: unknown, lnext: unknown, lloop: unknown, acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaSbaS("ci 5 4", __th_1);
  const __th_3 = cons([sym("bcond"), "ne", l23], __th_2);
  const __th_4 = xaSbaS("sw 12 1 0", __th_3);
  const __th_5 = cons([sym("b"), lnext], __th_4);
  const __th_6 = cons([sym("lbl"), l23], __th_5);
  const __th_7 = xaSbaS("str-h 12 1 0;ci 5 2", __th_6);
  const __th_8 = cons([sym("bcond"), "eq", lnext], __th_7);
  const __th_9 = xaSbaS("ub 13 12 16 23;str-b 13 1 2", __th_8);
  const __th_10 = cons([sym("lbl"), lnext], __th_9);
  const __th_11 = xaSbaS("ar 1 1 5;ar 2 2 5;ar 3 3 5;ar 6 6 5;ai 7 6 4;cr 7 4", __th_10);
  return cons([sym("bcond"), "ls", lloop], __th_11);
}

/** Emit PNG bpp=1 tight register loops for Sub/FirstPaeth (1/6), Avg (3), FirstRowAvg (5, never loads pp), Paeth (4). */
// local
function xaR5aPngBpp1Onto(acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaSbaS("l .Lr5p_b1;cbz 4 .Lr5p_zero;ci 0 1;bc eq .Lr5p_b1sub;ci 0 6;bc eq .Lr5p_b1sub;ci 0 3;bc eq .Lr5p_b1avg;ci 0 5;bc eq .Lr5p_b1favg;ci 0 4;bc ne .Lr5p_zero;mz 6 0 0;mz 7 0 0;mr 8 4;l .Lr5p_b1plp;lb 9 3 0;sr 10 9 7;sr 11 6 7;ar 12 10 11;ci 10 0;bc ge .Lr5p_b1pa;sr 10 31 10;l .Lr5p_b1pa;ci 11 0;bc ge .Lr5p_b1pb;sr 11 31 11;l .Lr5p_b1pb;ci 12 0;bc ge .Lr5p_b1pc;sr 12 31 12;l .Lr5p_b1pc;mr 13 6;cr 11 10;bc ge .Lr5p_b1nb;mr 10 11;mr 13 9;l .Lr5p_b1nb;cr 12 10;bc ge .Lr5p_b1nc;mr 13 7;l .Lr5p_b1nc;lb 14 2 0;ar 13 13 14;ub 6 13 0 7;str-b 6 1 0;mr 7 9;ai 1 1 1;ai 2 2 1;ai 3 3 1;si 8 8 1;cbnz 8 .Lr5p_b1plp;mr 0 4;b .Lr5p_ret;l .Lr5p_b1sub;mz 6 0 0;mr 7 4;l .Lr5p_b1slp;lb 8 2 0;ar 6 6 8;ub 6 6 0 7;str-b 6 1 0;ai 1 1 1;ai 2 2 1;si 7 7 1;cbnz 7 .Lr5p_b1slp;mr 0 4;b .Lr5p_ret;l .Lr5p_b1avg;mz 6 0 0;mr 7 4;l .Lr5p_b1alp;lb 8 2 0;lb 9 3 0;ar 6 6 9;ub 6 6 1 63;ar 6 6 8;ub 6 6 0 7;str-b 6 1 0;ai 1 1 1", __th_1);
  return xaSbaS("ai 2 2 1;ai 3 3 1;si 7 7 1;cbnz 7 .Lr5p_b1alp;mr 0 4;b .Lr5p_ret;l .Lr5p_b1favg;mz 6 0 0;mr 7 4;l .Lr5p_b1flp;lb 8 2 0;ub 6 6 1 63;ar 6 6 8;ub 6 6 0 7;str-b 6 1 0;ai 1 1 1;ai 2 2 1;si 7 7 1;cbnz 7 .Lr5p_b1flp;mr 0 4;b .Lr5p_ret", __th_2);
}

/**
 * Emit AArch64 `flt 7` (pal8 RGB24 single/multi-row, nrows=x15), `flt 8` (pal8 RGBA32), `flt 12` (i32->u8 + bpp=3 2-lit pack).
 * Entry: x1=dp, x2=rp, x3=pp, x4=rb, x5=bpp, x15=nrows (for flt 7). Uses only caller-saved x0..x17 + v0..v1!
 */
// local
function xaR5aPngExtOnto(acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaSbaS("l .Lr5a_pal8_rgb;mz 10 0 0;l .Lr5a_p8_row;cbz 15 .Lr5a_p8_go;lb 6 2 0;cbnz 6 .Lr5a_p8_oob;ai 2 2 1;l .Lr5a_p8_go;mr 9 4;l .Lr5a_p8_q;ci 9 5;bc lo .Lr5a_p8_t;lb 11 2 0;ldr-rw 12 3 11 1;orr-r 10 10 12;sw 12 1 0;lb 11 2 1;ldr-rw 12 3 11 1;orr-r 10 10 12;ai 6 1 3;sw 12 6 0;lb 11 2 2;ldr-rw 12 3 11 1;orr-r 10 10 12;ai 6 1 6;sw 12 6 0;lb 11 2 3;ldr-rw 12 3 11 1;orr-r 10 10 12;ai 6 1 9;sw 12 6 0;ai 2 2 4;ai 1 1 12;si 9 9 4;b .Lr5a_p8_q;l .Lr5a_p8_t;cbz 9 .Lr5a_p8_rdn;lb 11 2 0;ldr-rw 12 3 11 1;orr-r 10 10 12;str-h 12 1 0;ub 13 12 16 23;str-b 13 1 2;ai 2 2 1;ai 1 1 3;si 9 9 1;b .Lr5a_p8_t;l .Lr5a_p8_rdn;ci 15 1;bc le .Lr5a_p8_end;si 15 15 1;b .Lr5a_p8_row;l .Lr5a_p8_end;sb 10 10 0 31;ci 10 0;bc lt .Lr5a_p8_oob;mr 0 4;b .Lr5a_ext_r;l .Lr5a_p8_oob;mz 0 1 0;sr 0 31 0;b .Lr5a_ext_r;l .Lr5a_pal8_rgba;mr 9 4;l .Lr5a_p8a_q;ci 9 4;bc lo .Lr5a_p8a_t;lb 11 2 0;ldr-rw 12 3 11 1;sw 12 1 0;lb 11 2 1", __th_1);
  const __th_3 = xaSbaS("ldr-rw 12 3 11 1;sw 12 1 4;lb 11 2 2;ldr-rw 12 3 11 1;sw 12 1 8;lb 11 2 3;ldr-rw 12 3 11 1;sw 12 1 12;ai 2 2 4;ai 1 1 16;si 9 9 4;b .Lr5a_p8a_q;l .Lr5a_p8a_t;cbz 9 .Lr5a_p8a_end;lb 11 2 0;ldr-rw 12 3 11 1;sw 12 1 0;ai 2 2 1;ai 1 1 4;si 9 9 1;b .Lr5a_p8a_t;l .Lr5a_p8a_end;mr 0 4;b .Lr5a_ext_r;l .Lr5a_i32u8;ci 5 0;bc eq .Lr5a_i32c;ci 5 3;bc ne .Lr5a_i32sw;l .Lr5a_i32c;mr 7 1;mr 9 4;l .Lr5a_i32q;ci 9 4;bc lo .Lr5a_i32s;r2 1019282432 0 2;r2 1015088128 0 1;si 9 9 4;b .Lr5a_i32q;l .Lr5a_i32s;cbz 9 .Lr5a_i32p2;lw 11 2 0;sw 11 1 0;ai 2 2 4;ai 1 1 4;si 9 9 1;b .Lr5a_i32s;l .Lr5a_i32p2;ci 5 3;bc ne .Lr5a_i32dn;mz 9 2047 0;mz 14 256 1;mz 15 512 1;l .Lr5a_p2lp;ldr-rw 11 7 9 1;sr 12 11 14;cr 12 14;bc hs .Lr5a_p2nx;ub 12 11 0 3;ci 12 10;bc hi .Lr5a_p2nx;lsrv 13 9 12;ldr-rw 13 7 13 1;sr 16 13 14;cr 16 14;bc hs .Lr5a_p2nx;ub 16 13 0 3;ar 12 12 16;ci 12 11;bc hi .Lr5a_p2nx;ub 11 11 8 15", __th_2);
  return xaSbaS("orr-r-lsl 12 12 11 8;ub 13 13 8 15;orr-r-lsl 12 12 13 16;orr-r 12 12 15;str-rw 12 7 9 1;l .Lr5a_p2nx;si 9 9 1;ci 9 0;bc ge .Lr5a_p2lp;l .Lr5a_i32dn;mr 0 4;b .Lr5a_ext_r;l .Lr5a_i32sw;mr 9 4;l .Lr5a_swlp;cbz 9 .Lr5a_i32dn;lw 11 2 0;ub 12 11 0 7;ub 13 11 8 15;ub 14 11 16 23;ub 15 11 24 31;ci 5 2;bc ne .Lr5a_swnog;ar 12 12 13;ub 12 12 0 7;ar 14 14 13;ub 14 14 0 7;l .Lr5a_swnog;orr-r-lsl 14 14 13 8;orr-r-lsl 14 14 12 16;orr-r-lsl 14 14 15 24;sw 14 1 0;ai 2 2 4;ai 1 1 4;si 9 9 1;b .Lr5a_swlp", __th_3);
}

/**
 * Emit one unrolled branchless 1-lit/2-lit 11-bit lookup step for AArch64 flt 13 (x9=bb, x10=bc, x3=lt, x7=out).
 * Uses x11=entry, x12/x13 scratch, x17=0x01000000, x16=0x02000000 (hoisted once per call!).
 */
// local
function xaR5aInfLitStep(mlbl: unknown, acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaSbaS("ub 11 9 0 10;ldr-rw 11 3 11 1;sr 12 11 17;cr 12 16", __th_1);
  const __th_3 = cons([sym("bcond"), "hs", mlbl], __th_2);
  return xaSbaS("ub 12 11 0 3;lsrv 9 9 12;sr 10 10 12;ub 12 11 8 23;str-h 12 7 0;ub 12 11 24 31;ar 7 7 12", __th_3);
}

/**
 * Emit AArch64 `flt 13` (R5 DEFLATE fast inflate): zero stack frame (uses x0..x17 + v0), branchless 64b refill,
 * 3x unrolled 1/2-lit 11-bit lt, 2-level sec, 10-bit dt, 16B NEON match copy + dup.16b/8h/4s dist=1/2/3/4 RLE!
 * Entry: x1=dp, x2=rp(s_base), x3=pp(lt 16384B), x4=ocap. State at [x1+x4]: bp, olen, lb, ol.
 */
// local
function xaR5aInflateOnto(acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaSbaS("l .Lr5a_inf;ar 4 1 4;lx 11 4 0;lx 7 4 8;lx 6 4 16;lx 8 4 24;ar 7 1 7;ar 8 1 8;ub 6 6 3 63;ar 6 2 6;ub 5 11 3 63;ar 5 2 5;mz 9 0 0;mz 10 0 0;ub 12 11 0 2;cbz 12 .Lr5a_inf_go;lb 9 5 0;lsrv 9 9 12;mz 10 8 0;sr 10 10 12;ai 5 5 1;l .Lr5a_inf_go;mz 17 256 1;mz 16 512 1;l .Lr5a_inf_lp;cr 5 6;bc hi .Lr5a_inf_dn;cr 7 8;bc hi .Lr5a_inf_dn;lx 12 5 0;lslv 12 12 10;orr-r 9 9 12;mz 12 63 0;sr 12 12 10;ub 12 12 3 63;ar 5 5 12;mz 12 56 0;orr-r 10 10 12", __th_1);
  const __th_3 = xaR5aInfLitStep(".Lr5a_inf_m0", __th_2);
  const __th_4 = xaR5aInfLitStep(".Lr5a_inf_m", __th_3);
  const __th_5 = xaR5aInfLitStep(".Lr5a_inf_m", __th_4);
  const __th_6 = xaSbaS("b .Lr5a_inf_lp;l .Lr5a_inf_m;mz 12 2048 1;cr 11 12;bc lo .Lr5a_inf_dn;ci 10 44;bc hs .Lr5a_inf_mr;cr 5 6;bc hi .Lr5a_inf_dn;lx 12 5 0;lslv 12 12 10;orr-r 9 9 12;mz 12 63 0;sr 12 12 10;ub 12 12 3 63;ar 5 5 12;mz 12 56 0;orr-r 10 10 12;b .Lr5a_inf_mr;l .Lr5a_inf_m0;mz 12 2048 1;cr 11 12;bc lo .Lr5a_inf_dn;l .Lr5a_inf_mr;mz 12 8192 1;cr 11 12;bc lo .Lr5a_inf_mgo;ub 12 11 0 3;ci 12 1;bc lo .Lr5a_inf_dn;ci 12 4;bc hi .Lr5a_inf_dn;ub 13 11 4 15;mz 14 1 0;lslv 14 14 12;si 14 14 1;ub 15 9 11 63;and-r 15 15 14;ar 13 13 15;ci 13 3072;bc hs .Lr5a_inf_dn;ldr-rw 11 3 13 1;mz 12 2048 1;cr 11 12;bc hs .Lr5a_inf_mgo;sr 12 11 17;cr 12 17;bc hs .Lr5a_inf_dn;ub 12 11 0 3;ci 12 12;bc lo .Lr5a_inf_dn;ub 13 11 8 15;str-b 13 7 0;ai 7 7 1;lsrv 9 9 12;sr 10 10 12;b .Lr5a_inf_lp;l .Lr5a_inf_mgo;mz 12 4096 1;cr 11 12;bc hs .Lr5a_inf_dn;ub 12 11 0 3;cbz 12 .Lr5a_inf_dn;ub 13 11 22 24;lsrv 14 9 12;ar 15 12 13", __th_5);
  const __th_7 = xaSbaS("mz 0 1 0;lslv 0 0 13;si 0 0 1;and-r 14 14 0;ub 11 11 13 21;ar 11 11 14;si 12 11 1;ci 12 257;bc hi .Lr5a_inf_dn;lsrv 14 9 15;ub 12 14 0 9;add-i12 13 3 3;ldr-rw 12 13 12 1;si 13 12 1;mz 0 4096 1;si 0 0 1;cr 13 0;bc hs .Lr5a_inf_dn;ub 13 12 0 3;cbz 13 .Lr5a_inf_dn;lsrv 14 14 13;ub 0 12 24 27;ar 15 15 13;ar 15 15 0;cr 15 10;bc hi .Lr5a_inf_dn;mz 13 1 0;lslv 13 13 0;si 13 13 1;and-r 14 14 13;ub 12 12 9 23;ar 12 12 14;cbz 12 .Lr5a_inf_dn;sr 13 7 1;cr 12 13;bc hi .Lr5a_inf_dn;lsrv 9 9 15;sr 10 10 15;mr 14 7;ar 7 7 11;sr 13 14 12;ci 12 16;bc lo .Lr5a_inf_csm;r2 1019282432 0 13;r2 1015088128 0 14;ci 11 16;bc le .Lr5a_inf_lp;l .Lr5a_inf_c16;si 11 11 16;r2 1019282432 0 13;r2 1015088128 0 14;ci 11 16;bc gt .Lr5a_inf_c16;b .Lr5a_inf_lp;l .Lr5a_inf_csm;ci 12 1;bc ne .Lr5a_inf_d2;lb 15 13 0;r2 1308691456 0 15;b .Lr5a_inf_rle;l .Lr5a_inf_d2;ci 12 2;bc ne .Lr5a_inf_d4;ldr-h 15 13 0;r2 1308756992 0 15", __th_6);
  return xaSbaS("b .Lr5a_inf_rle;l .Lr5a_inf_d4;ci 12 4;bc ne .Lr5a_inf_d3;lw 15 13 0;r2 1308888064 0 15;l .Lr5a_inf_rle;r2 1015088128 0 14;ci 11 16;bc le .Lr5a_inf_lp;l .Lr5a_inf_rlp;si 11 11 16;r2 1015088128 0 14;ci 11 16;bc gt .Lr5a_inf_rlp;b .Lr5a_inf_lp;l .Lr5a_inf_d3;ci 12 3;bc ne .Lr5a_inf_d8;lw 15 13 0;ub 15 15 0 23;orr-r-lsl 15 15 15 24;l .Lr5a_inf_r3;sx 15 14 0;ai 14 14 6;si 11 11 6;ci 11 0;bc gt .Lr5a_inf_r3;b .Lr5a_inf_lp;l .Lr5a_inf_d8;ci 12 8;bc lo .Lr5a_inf_d1;l .Lr5a_inf_c8;lx 15 13 0;sx 15 14 0;ai 13 13 8;ai 14 14 8;si 11 11 8;ci 11 0;bc gt .Lr5a_inf_c8;b .Lr5a_inf_lp;l .Lr5a_inf_d1;lb 15 13 0;str-b 15 14 0;ai 13 13 1;ai 14 14 1;si 11 11 1;ci 11 0;bc gt .Lr5a_inf_d1;b .Lr5a_inf_lp;l .Lr5a_inf_dn;sr 5 5 2;ub 5 5 61 60;sr 5 5 10;sx 5 4 0;sr 7 7 1;sx 7 4 8;mz 0 1 0;b .Lr5a_inf_r", __th_7);
}

/** Broadcast 32-bit signed constant `c` into NEON `vd.4s` using x14 (`movz`/`movk` + `dup.4s`). */
// local
function xaR5aDupS4Full(vd: unknown, c: unknown, acc: unknown): unknown {
  const u = (c & 4294967295n);
  const lo = (u & 65535n);
  const hi = (u >> 16n);
  const a0 = (
    (hi === 0n)
      ? cons([sym("movz"), 14n, lo, 0n], acc)
      : cons([sym("movk"), 14n, hi, 1n], cons([sym("movz"), 14n, lo, 0n], acc))
  );
  return cons(xaR4aR2(1308888064n, vd, 14n), a0);
}

/**
 * Fancy 4:2:0 chroma upsample (8+2 bytes at [r0] & [r1] -> 16 u16 pixels in v_lo.8h & v_hi.8h; optional -128 if sub128).
 * Clobbers v0, v1, v28, v29, v30, v31; uses hoisted v27 = 8 (8h), v26 = 128 (8h). Preserves v2!
 */
// local
function xaR5aFancyCh(r0: unknown, r1: unknown, vLo: unknown, vHi: unknown, sub128: unknown, acc: unknown): unknown {
  const a0 = (() => {
    const __th_1 = acc;
    const __th_2 = cons([sym("ldr-d"), 0n, r0, 0n], __th_1);
    const __th_3 = cons([sym("ldr-d"), 1n, r1, 0n], __th_2);
    const __th_4 = xaSbaS("r2 789095424 0 0;r2 789095424 1 1;v-add h8 28 0 0;v-add h8 28 28 0;v-add h8 28 28 1", __th_3);
    const __th_5 = cons([sym("add-i"), 14n, r0, 2n], __th_4);
    const __th_6 = cons([sym("add-i"), 15n, r1, 2n], __th_5);
    return xaSbaS("ldr-d 0 14 0;ldr-d 1 15 0;r2 789095424 0 0;r2 789095424 1 1;v-add h8 30 0 0;v-add h8 30 30 0;v-add h8 30 30 1;v-ext 29 28 30 2;ru 1847486429;v-add h8 31 29 29;v-add h8 31 31 29;v-add h8 31 31 27;v-add h8 28 31 28;r2 1864107008 28 28;v-add h8 30 31 30", __th_6);
  })();
  const a1 = (
    al_truthy(sub128)
      ? (() => {
        const __th_1 = a0;
        return xaSbaS("r2 1308756992 31 13;v-add h8 30 30 31;r2 1864107008 30 30", __th_1);
      })()
      : cons(xaR4aR2(1864107008n, 30n, 30n), a0)
  );
  const a2 = (() => {
    const __th_1 = a1;
    const __th_2 = cons(xaR4aR3(1312831488n, vLo, 28n, 30n), __th_1);
    return cons(xaR4aR3(1312847872n, vHi, 28n, 30n), __th_2);
  })();
  if (al_truthy(sub128)) {
    const __th_1 = a2;
    const __th_2 = cons([sym("v-sub"), sym("h8"), vLo, vLo, 26n], __th_1);
    return cons([sym("v-sub"), sym("h8"), vHi, vHi, 26n], __th_2);
  } else {
    return a2;
  }
}

/**
 * Convert 8 pixels (vy.8h, vcb.8h signed, vcr.8h signed) -> R/G/B in v28/v29/v30 (8h) using exact 32b JPEG BT.601!
 * Hoisted constants: v20=91881, v21=-22554, v22=-46802, v23=116130, v24=32768.
 */
// local
function xaR5aJpegYcc8(vy: unknown, vcb: unknown, vcr: unknown, acc: unknown): unknown {
  const half = ((a, isHi) => {
    const wop = (al_truthy(isHi) ? 1326490624n : 252748800n);
    const uop = (al_truthy(isHi) ? 1863361536n : 789619712n);
    const nop = (al_truthy(isHi) ? 1314998272n : 241256448n);
    const __th_1 = a;
    const __th_2 = cons(xaR4aR2(uop, 2n, vy), __th_1);
    const __th_3 = cons(xaR4aR2(wop, 3n, vcb), __th_2);
    const __th_4 = cons(xaR4aR2(wop, 31n, vcr), __th_3);
    const __th_5 = xaSbaS("v-mov 25 24;r3 1319146496 25 31 20;r2 1328546816 25 25;a 25 25 2", __th_4);
    const __th_6 = cons(xaR4aR2(nop, 28n, 25n), __th_5);
    const __th_7 = xaSbaS("v-mov 25 24;r3 1319146496 25 3 21;r3 1319146496 25 31 22;r2 1328546816 25 25;a 25 25 2", __th_6);
    const __th_8 = cons(xaR4aR2(nop, 29n, 25n), __th_7);
    const __th_9 = xaSbaS("v-mov 25 24;r3 1319146496 25 3 23;r2 1328546816 25 25;a 25 25 2", __th_8);
    return cons(xaR4aR2(nop, 30n, 25n), __th_9);
  });
  return half(half(acc, null), true);
}

/**
 * Convert 8 pixels (vy.8h, vu.8h, vv.8h unsigned) -> R/G/B in v28/v29/v30 (8h) using exact 32b VP8 ITU-R BT.601!
 * Hoisted constants: v20=19077, v21=26149, v22=6419, v23=13320, v24=33050, v25=-14234, v26=8708, v19=255(16b).
 */
// local
function xaR5aVp8Yuv8(vy: unknown, vu: unknown, vv: unknown, acc: unknown): unknown {
  const half = ((a, isHi) => {
    const uop = (al_truthy(isHi) ? 1863361536n : 789619712n);
    const nop = (al_truthy(isHi) ? 1314998272n : 241256448n);
    const __th_1 = a;
    const __th_2 = cons(xaR4aR2(uop, 2n, vy), __th_1);
    const __th_3 = xaSbaS("r3 1319148544 2 2 20;r2 1329071104 2 2", __th_2);
    const __th_4 = cons(xaR4aR2(uop, 3n, vu), __th_3);
    const __th_5 = cons(xaR4aR2(uop, 31n, vv), __th_4);
    const __th_6 = xaSbaS("r3 1319148544 16 31 21;r2 1329071104 16 16;a 16 16 2;a 16 16 25;r2 1329202176 16 16", __th_5);
    const __th_7 = cons(xaR4aR2(nop, 28n, 16n), __th_6);
    const __th_8 = xaSbaS("r3 1319148544 16 3 22;r2 1329071104 16 16;r3 1319148544 17 31 23;r2 1329071104 17 17;s 16 2 16;s 16 16 17;a 16 16 26;r2 1329202176 16 16", __th_7);
    const __th_9 = cons(xaR4aR2(nop, 29n, 16n), __th_8);
    const __th_10 = xaSbaS("r3 1319148544 16 3 24;r2 1329071104 16 16;a 16 16 2;a 16 16 18;r2 1329202176 16 16", __th_9);
    return cons(xaR4aR2(nop, 30n, 16n), __th_10);
  });
  return half(half(acc, null), true);
}

/**
 * Convert 8 pixels (vy/vu/vv in 8h) -> R/G/B u8 directly into v16/v17/v18 (lo8 if !is-hi, hi8 if is-hi) via 8-wide 16-bit sqdmulh.8h!
 * Bit-exact across all 256^3 (Y,U,V) triples. Hoisted 8h: v20=19077, v21=26149, v22=6419, v23=13320, v24=282, v25=-14234, v26=8708, v2=-17685.
 */
// local
function xaR5aVp8Yuv8H8(vy: unknown, vu: unknown, vv: unknown, isHi: unknown, acc: unknown): unknown {
  const qop = (al_truthy(isHi) ? 1847666688n : 773924864n);
  const __th_1 = acc;
  const __th_2 = cons(xaR4aR2(1326928896n, 28n, vy), __th_1);
  const __th_3 = cons(xaR4aR2(1326928896n, 29n, vu), __th_2);
  const __th_4 = cons(xaR4aR2(1326928896n, 30n, vv), __th_3);
  const __th_5 = xaSbaS("r3 1314960384 28 28 20;r3 1314960384 31 30 21;v-add h8 3 28 25;v-add h8 31 3 31;r2 1327105024 31 31", __th_4);
  const __th_6 = cons(xaR4aR2(qop, 16n, 31n), __th_5);
  const __th_7 = xaSbaS("r3 1314960384 31 29 22;r3 1314960384 3 30 23;v-sub h8 31 28 31;v-sub h8 31 31 3;v-add h8 31 31 26;r2 1327105024 31 31", __th_6);
  const __th_8 = cons(xaR4aR2(qop, 17n, 31n), __th_7);
  const __th_9 = xaSbaS("r3 1314960384 31 29 24;v-add h8 3 28 2;v-add h8 31 3 31;r3 1314917376 31 31 29;r2 1327105024 31 31", __th_8);
  return cons(xaR4aR2(qop, 18n, 31n), __th_9);
}

/**
 * Emit AArch64 NEON `flt 10` color kernels: bpp=11/12 (JPEG 4:2:0 RGB24 st3.16b) & bpp=14/15 (VP8 fancy RGBA32 st4.16b)!
 * bpp=12/14 accept a 32B pointer descriptor pp={u0p, u1p, v0p, v1p} for direct zero-copy planar I420 conversion!
 * Entry: x1=dp, x2=yp, x3=c0p/pp, x4=rb, x5=bpp, x15=fbm>>12. Uses only x0..x17, v0..v7, v16..v31!
 */
// local
function xaR5aColorOnto(acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaSbaS("l .Lr5a_color;ci 4 20;bc lo .Lr5a_col_z;si 6 4 4;ub 6 6 4 63;ub 6 6 60 59;cbz 6 .Lr5a_col_z;ub 7 15 0 3;ub 8 15 4 27;ci 5 11;bc eq .Lr5a_c420;ci 5 12;bc eq .Lr5a_c4pl;ci 5 15;bc eq .Lr5a_vp8f;ci 5 14;bc eq .Lr5a_vfpl;b .Lr5a_col_z;l .Lr5a_c4pl;lx 9 3 8;lx 10 3 16;lx 11 3 24;lx 3 3 0;b .Lr5a_c4pgo;l .Lr5a_c420;mr 9 3;ci 7 1;bc ne .Lr5a_c4m2;ar 9 3 8;b .Lr5a_c4go;l .Lr5a_c4m2;ci 7 2;bc ne .Lr5a_c4go;sr 9 3 8;l .Lr5a_c4go;al 10 3 8 3;al 11 9 8 3;l .Lr5a_c4pgo;ai 1 1 6;ai 2 2 2;mr 12 6", __th_1);
  const __th_3 = xaR5aDupS4Full(20n, 91881n, __th_2);
  const __th_4 = xaR5aDupS4Full(21n, -22554n, __th_3);
  const __th_5 = xaR5aDupS4Full(22n, -46802n, __th_4);
  const __th_6 = xaR5aDupS4Full(23n, 116130n, __th_5);
  const __th_7 = xaR5aDupS4Full(24n, 32768n, __th_6);
  const __th_8 = xaSbaS("mz 14 128 0;r2 1308756992 26 14;mz 14 8 0;movn 13 0 0;ci 7 3;bc ne .Lr5a_c4bi;mz 14 7 0;mz 13 1 0;l .Lr5a_c4bi;r2 1308756992 27 14;l .Lr5a_c4lp", __th_7);
  const __th_9 = xaR5aFancyCh(3n, 9n, 4n, 5n, true, __th_8);
  const __th_10 = xaR5aFancyCh(10n, 11n, 6n, 7n, true, __th_9);
  const __th_11 = xaSbaS("r2 1019282432 0 2;r2 1862837248 1 0;r2 789095424 0 0", __th_10);
  const __th_12 = xaR5aJpegYcc8(0n, 4n, 6n, __th_11);
  const __th_13 = xaSbaS("r2 773924864 16 28;r2 773924864 17 29;r2 773924864 18 30", __th_12);
  const __th_14 = xaR5aJpegYcc8(1n, 5n, 7n, __th_13);
  const __th_15 = xaSbaS("r2 1847666688 16 28;r2 1847666688 17 29;r2 1847666688 18 30;ru 1285505072;ai 3 3 8;ai 9 9 8;ai 10 10 8;ai 11 11 8;si 12 12 16;cbnz 12 .Lr5a_c4lp;mr 0 6;b .Lr5a_col_r;l .Lr5a_vfpl;lx 9 3 8;lx 10 3 16;lx 11 3 24;lx 3 3 0;b .Lr5a_vfpgo;l .Lr5a_vp8f;mr 9 3;ci 7 1;bc ne .Lr5a_vfm2;ar 9 3 8;b .Lr5a_vfgo;l .Lr5a_vfm2;ci 7 2;bc ne .Lr5a_vfgo;sr 9 3 8;l .Lr5a_vfgo;al 14 8 8 2;ar 14 14 14;ar 10 3 14;ar 11 9 14;l .Lr5a_vfpgo;ai 1 1 8;ai 2 2 2;mr 12 6;mz 14 19077 0;v-dup-gpr h8 20 14;mz 14 26149 0;v-dup-gpr h8 21 14;mz 14 6419 0;v-dup-gpr h8 22 14;mz 14 13320 0;v-dup-gpr h8 23 14;mz 14 282 0;v-dup-gpr h8 24 14;mz 14 51302 0;v-dup-gpr h8 25 14;mz 14 8708 0;v-dup-gpr h8 26 14;mz 14 47851 0;v-dup-gpr h8 2 14;mz 14 8 0;v-dup-gpr h8 27 14;ru 1325918195;l .Lr5a_vflp;ci 7 3;bc eq .Lr5a_vfnr", __th_14);
  const __th_16 = xaR5aFancyCh(3n, 9n, 4n, 5n, null, __th_15);
  const __th_17 = xaR5aFancyCh(10n, 11n, 6n, 7n, null, __th_16);
  const __th_18 = xaSbaS("b .Lr5a_vfcv;l .Lr5a_vfnr;ai 14 3 1;ldr-d 4 14 0;ai 15 10 1;ldr-d 6 15 0;ru 1308899460;ru 1309030598;r2 1862837248 5 4;r2 789095424 4 4;r2 1862837248 7 6;r2 789095424 6 6;l .Lr5a_vfcv;r2 1019282432 0 2;r2 1862837248 1 0;r2 789095424 0 0", __th_17);
  const __th_19 = xaR5aVp8Yuv8H8(0n, 4n, 6n, null, __th_18);
  const __th_20 = xaR5aVp8Yuv8H8(1n, 5n, 7n, true, __th_19);
  return xaSbaS("ru 1285488688;ai 3 3 8;ai 9 9 8;ai 10 10 8;ai 11 11 8;si 12 12 16;cbnz 12 .Lr5a_vflp;mr 0 6;b .Lr5a_col_r", __th_20);
}

/**
 * Emit inline AArch64 MSB-aligned SWAR big-endian 32-bit JPEG refill into (x24=bb_msb, x25=bc) from x22=src (x23=safe_end).
 * Uses x0, x1, x2, x6 scratch; reads send_ptr from [sp+536].
 */
// local
function xaR5aJdecRefill(pfx: unknown, acc: unknown): unknown {
  const lok = (pfx + "_ok");
  const lsl = (pfx + "_sl");
  const llp = (pfx + "_lp");
  const lff = (pfx + "_ff");
  const ldb = (pfx + "_db");
  const ldn = (pfx + "_dn");
  const __th_1 = acc;
  const __th_2 = xaSbaS("ci 25 29", __th_1);
  const __th_3 = cons([sym("bcond"), "hs", lok], __th_2);
  const __th_4 = xaSbaS("cr 22 23", __th_3);
  const __th_5 = cons([sym("bcond"), "hi", lsl], __th_4);
  const __th_6 = xaSbaS("lw 0 22 0;ru 1522534400;mz 6 65535 0;movk 6 65535 1;eor-r 6 0 6;mz 1 257 0;movk 1 257 1;sr 6 6 1;and-r 6 6 0;mz 1 32896 0;movk 1 32896 1;and-r 6 6 1", __th_5);
  const __th_7 = cons([sym("cbnz"), 6n, lsl], __th_6);
  const __th_8 = xaSbaS("mz 1 32 0;sr 1 1 25;lslv 0 0 1;orr-r 24 24 0;ai 25 25 32;ai 22 22 4", __th_7);
  const __th_9 = cons([sym("b"), lok], __th_8);
  const __th_10 = cons([sym("lbl"), lsl], __th_9);
  const __th_11 = xaSbaS("lx 2 31 536", __th_10);
  const __th_12 = cons([sym("lbl"), llp], __th_11);
  const __th_13 = xaSbaS("ci 25 52", __th_12);
  const __th_14 = cons([sym("bcond"), "hi", ldn], __th_13);
  const __th_15 = xaSbaS("cr 22 2", __th_14);
  const __th_16 = cons([sym("bcond"), "hs", ldn], __th_15);
  const __th_17 = xaSbaS("lb 0 22 0;ai 22 22 1;ci 0 255", __th_16);
  const __th_18 = cons([sym("bcond"), "ne", lff], __th_17);
  const __th_19 = xaSbaS("cr 22 2", __th_18);
  const __th_20 = cons([sym("bcond"), "hs", ldb], __th_19);
  const __th_21 = xaSbaS("lb 6 22 0", __th_20);
  const __th_22 = cons([sym("cbnz"), 6n, ldb], __th_21);
  const __th_23 = xaSbaS("ai 22 22 1", __th_22);
  const __th_24 = cons([sym("lbl"), lff], __th_23);
  const __th_25 = xaSbaS("mz 1 56 0;sr 1 1 25;lslv 0 0 1;orr-r 24 24 0;ai 25 25 8", __th_24);
  const __th_26 = cons([sym("b"), llp], __th_25);
  const __th_27 = cons([sym("lbl"), ldb], __th_26);
  const __th_28 = xaSbaS("si 22 22 1", __th_27);
  const __th_29 = cons([sym("lbl"), ldn], __th_28);
  return cons([sym("lbl"), lok], __th_29);
}

/** Emit inline 1..16-bit canonical JPEG Huffman slow decode from MSB-aligned x24 (tbl-off=0 for DC, 512 for AC). */
// local
function xaR5aJdecSlow(tblOff: unknown, pfx: unknown, lgot: unknown, acc: unknown): unknown {
  const llp = (pfx + "_lp");
  const lnx = (pfx + "_nx");
  const __th_1 = xaR5aJdecRefill((pfx + "_r"), acc);
  const __th_2 = xaSbaS("lx 11 31 664", __th_1);
  const __th_3 = cons([sym("add-i"), 11n, 11n, tblOff], __th_2);
  const __th_4 = xaSbaS("mz 6 1 0", __th_3);
  const __th_5 = cons([sym("lbl"), llp], __th_4);
  const __th_6 = xaSbaS("ci 6 16;bc hi .Lr5a_jd_rb;cr 6 25;bc hi .Lr5a_jd_rb;si 2 6 1;al 2 11 2 2;lw 9 2 0;sb 9 9 0 31;mz 1 64 0;sr 1 1 6;lsrv 0 24 1;cr 0 9", __th_5);
  const __th_7 = cons([sym("bcond"), "ge", lnx], __th_6);
  const __th_8 = xaSbaS("lslv 24 24 6;sr 25 25 6;lw 9 2 64;sb 9 9 0 31;ar 0 0 9;ci 0 0;bc lt .Lr5a_jd_rb;ci 0 255;bc hi .Lr5a_jd_rb;ar 0 11 0;lb 0 0 128", __th_7);
  const __th_9 = cons([sym("b"), lgot], __th_8);
  const __th_10 = cons([sym("lbl"), lnx], __th_9);
  const __th_11 = xaSbaS("ai 6 6 1", __th_10);
  return cons([sym("b"), llp], __th_11);
}

/** Emit AArch64 Baseline JPEG DC + AC Huffman decode into s32[64] at [sp+256..511] (sets x17=has_ac, [sp+672]=dc0). */
// local
function xaR5aJdecHuff(acc: unknown): unknown {
  const z0 = (() => {
    const __th_1 = acc;
    return xaSbaS("mz 17 0 0;lx 6 31 752;ci 6 1;bc eq .Lr5a_jd_zsk;v-movi0 0;ai 6 31 256;ru 2894135488;ru 2894135488;ru 2894135488;ru 2894135488;ru 2894135488;ru 2894135488;ru 2894135488;ru 2894135488;l .Lr5a_jd_zsk", __th_1);
  })();
  const a1 = xaR5aJdecRefill(".Lr5a_jdr", z0);
  const a2 = (() => {
    const __th_1 = a1;
    return xaSbaS("ci 25 10;bc lo .Lr5a_jdc_sl;ub 0 24 54 63;lx 11 31 656;ldr-rw 0 11 0 1;cbz 0 .Lr5a_jdc_sl;ub 1 0 0 4;cr 1 25;bc hi .Lr5a_jd_rb;lslv 24 24 1;sr 25 25 1;ub 6 0 5 5;cbz 6 .Lr5a_jdc_unf;ub 0 0 10 31;si 0 0 2048;b .Lr5a_jdc_hv;l .Lr5a_jdc_sl", __th_1);
  })();
  const a2s = xaR5aJdecSlow(0n, ".Lr5a_jdcs", ".Lr5a_jdc_sym", a2);
  const a2u = (() => {
    const __th_1 = a2s;
    return xaSbaS("l .Lr5a_jdc_unf;ub 0 0 6 31;l .Lr5a_jdc_sym;ci 0 11;bc hi .Lr5a_jd_rb;cbz 0 .Lr5a_jdc_hv;mr 9 0", __th_1);
  })();
  const a3 = xaR5aJdecRefill(".Lr5a_jd2", a2u);
  const a4 = (() => {
    const __th_1 = a3;
    return xaSbaS("cr 9 25;bc hi .Lr5a_jd_rb;mz 1 64 0;sr 1 1 9;lsrv 0 24 1;ci 24 0;bc lt .Lr5a_jdc_p;r3 2854223872 2 31 24;lsrv 2 2 1;sr 0 31 2;l .Lr5a_jdc_p;lslv 24 24 9;sr 25 25 9;l .Lr5a_jdc_hv;lx 7 31 624;ai 11 31 592;al 11 11 7 3;lx 2 11 0;ar 0 0 2;sx 0 11 0;lx 15 31 648;ldr-h 2 15 2;sb 2 2 0 15;mul 0 0 2;sx 0 31 672;sw 0 31 256;mz 16 1 0;lx 10 31 656;add-i12 10 10 1;l .Lr5a_jda_lp;ci 16 64;bc hs .Lr5a_jda_end", __th_1);
  })();
  const a5 = xaR5aJdecRefill(".Lr5a_ja1", a4);
  const a6 = (() => {
    const __th_1 = a5;
    return xaSbaS("ci 25 10;bc lo .Lr5a_jda_sl;ub 0 24 54 63;ldr-rw 0 10 0 1;cbz 0 .Lr5a_jda_sl;ub 1 0 0 4;cr 1 25;bc hi .Lr5a_jd_rb;lslv 24 24 1;sr 25 25 1;ub 6 0 5 5;cbz 6 .Lr5a_jda_unf;ub 6 0 6 9;ar 16 16 6;ci 16 64;bc hs .Lr5a_jd_rb;ub 0 0 10 31;si 0 0 2048;b .Lr5a_jda_st;l .Lr5a_jda_sl", __th_1);
  })();
  const a6s = xaR5aJdecSlow(512n, ".Lr5a_jacs", ".Lr5a_jda_sym", a6);
  const __th_1 = (() => {
    const __th_1 = a6s;
    return xaSbaS("l .Lr5a_jda_unf;ub 0 0 6 31;l .Lr5a_jda_sym;cbz 0 .Lr5a_jda_end;ci 0 240;bc ne .Lr5a_jda_rs;ai 16 16 16;ci 16 64;bc hi .Lr5a_jd_rb;bc eq .Lr5a_jda_end;b .Lr5a_jda_lp;l .Lr5a_jda_rs;ub 9 0 0 3;cbz 9 .Lr5a_jd_rb;ci 9 11;bc hi .Lr5a_jd_rb;ub 6 0 4 7;ar 16 16 6;ci 16 64;bc hs .Lr5a_jd_rb", __th_1);
  })();
  const __th_2 = xaR5aJdecRefill(".Lr5a_ja2", __th_1);
  const __th_3 = cons([sym("cmp-r"), 9n, 25n], __th_2);
  const __th_4 = cons([sym("bcond"), "hi", ".Lr5a_jd_rb"], __th_3);
  const __th_5 = cons([sym("movz"), 1n, 64n, 0n], __th_4);
  const __th_6 = cons([sym("sub-r"), 1n, 1n, 9n], __th_5);
  const __th_7 = cons([sym("lsrv"), 0n, 24n, 1n], __th_6);
  const __th_8 = cons([sym("cmp-i"), 24n, 0n], __th_7);
  const __th_9 = cons([sym("bcond"), "lt", ".Lr5a_jda_p"], __th_8);
  const __th_10 = cons(xaR4aR3(2854223872n, 2n, 31n, 24n), __th_9);
  const __th_11 = cons([sym("lsrv"), 2n, 2n, 1n], __th_10);
  const __th_12 = cons([sym("sub-r"), 0n, 31n, 2n], __th_11);
  const __th_13 = cons([sym("lbl"), ".Lr5a_jda_p"], __th_12);
  const __th_14 = cons([sym("lslv"), 24n, 24n, 9n], __th_13);
  const __th_15 = cons([sym("sub-r"), 25n, 25n, 9n], __th_14);
  const __th_16 = cons([sym("lbl"), ".Lr5a_jda_st"], __th_15);
  const __th_17 = cons([sym("ldr-x"), 6n, 31n, 752n], __th_16);
  const __th_18 = cons([sym("cmp-i"), 6n, 1n], __th_17);
  const __th_19 = cons([sym("bcond"), "eq", ".Lr5a_jda_sk1"], __th_18);
  const __th_20 = cons([sym("ldr-rw"), 2n, 15n, 16n, 1n], __th_19);
  const __th_21 = cons([sym("ubfm"), 6n, 2n, 0n, 15n], __th_20);
  const __th_22 = cons([sym("sbfm"), 2n, 2n, 16n, 31n], __th_21);
  const __th_23 = cons([sym("mul"), 0n, 0n, 2n], __th_22);
  const __th_24 = cons([sym("add-i"), 11n, 0n, 1024n], __th_23);
  const __th_25 = cons([sym("cmp-i"), 11n, 2047n], __th_24);
  const __th_26 = cons([sym("bcond"), "hi", ".Lr5a_jd_rb"], __th_25);
  const __th_27 = cons([sym("add-i"), 11n, 31n, 256n], __th_26);
  const __th_28 = cons([sym("add-r-lsl"), 11n, 11n, 6n, 1n], __th_27);
  const __th_29 = cons([sym("str-w"), 0n, 11n, 0n], __th_28);
  const __th_30 = cons([sym("movz"), 17n, 1n, 0n], __th_29);
  const __th_31 = cons([sym("lbl"), ".Lr5a_jda_sk1"], __th_30);
  const __th_32 = cons([sym("add-i"), 16n, 16n, 1n], __th_31);
  const __th_33 = cons([sym("b"), ".Lr5a_jda_lp"], __th_32);
  return cons([sym("lbl"), ".Lr5a_jda_end"], __th_33);
}

/** Emit one NEON exact s4 4x4 scaled IDCT pass (IJG jidctred) from [sp+256] to [sp+0] (ncol_b=32 for Pass 1, 16 for Pass 2). */
// local
function xaR5aIdct4PassOnto(acc: unknown, pfx: unknown, ncolB: unknown, bias: unknown, shift: unknown): unknown {
  const sshrBase = (1327498240n | al_wrap((al_wrap((32n - shift)) << 16n)));
  const lhead = (pfx + "_h");
  const a0 = (() => {
    const __th_1 = acc;
    const __th_2 = xaSbaS("mz 6 0 0", __th_1);
    const __th_3 = cons([sym("lbl"), lhead], __th_2);
    const __th_4 = xaSbaS("ai 7 31 256;ar 7 7 6;ldr-q 0 7 0;ldr-q 1 7 32;ldr-q 2 7 64;ldr-q 3 7 96;ldr-q 5 7 160;ldr-q 6 7 192;ldr-q 7 7 224", __th_3);
    const __th_5 = xaR5aDupS4(28n, 16384n, __th_4);
    const __th_6 = xaSbaS("m 16 0 28", __th_5);
    const __th_7 = xaR5aDupS4(28n, 15137n, __th_6);
    const __th_8 = xaSbaS("m 18 2 28", __th_7);
    const __th_9 = xaR5aDupS4(28n, -6270n, __th_8);
    return xaSbaS("v-mla s4 18 6 28;a 20 16 18;s 22 16 18", __th_9);
  })();
  const a1 = xaR5aS4Dot4(a0, 24n, 7n, -1730n, 5n, 11893n, 3n, -17799n, 1n, 8697n);
  const a2 = xaR5aS4Dot4(a1, 25n, 7n, -4176n, 5n, -4926n, 3n, 7373n, 1n, 20995n);
  const a3 = (() => {
    const b0 = (
      (bias <= 65535n)
        ? cons([sym("movz"), 14n, bias, 0n], a2)
        : cons([sym("movz"), 14n, (bias >> 16n), 1n], a2)
    );
    const __th_1 = b0;
    return xaSbaS("r2 1308888064 28 14;a 20 20 28;a 22 22 28", __th_1);
  })();
  const __th_1 = a3;
  const __th_2 = xaSbaS("ai 7 31 0;ar 7 7 6;a 0 20 25", __th_1);
  const __th_3 = cons(xaR4aR2(sshrBase, 0n, 0n), __th_2);
  const __th_4 = xaSbaS("str-q 0 7 0;a 0 22 24", __th_3);
  const __th_5 = cons(xaR4aR2(sshrBase, 0n, 0n), __th_4);
  const __th_6 = xaSbaS("str-q 0 7 32;s 0 22 24", __th_5);
  const __th_7 = cons(xaR4aR2(sshrBase, 0n, 0n), __th_6);
  const __th_8 = xaSbaS("str-q 0 7 64;s 0 20 25", __th_7);
  const __th_9 = cons(xaR4aR2(sshrBase, 0n, 0n), __th_8);
  const __th_10 = xaSbaS("str-q 0 7 96;ai 6 6 16", __th_9);
  const __th_11 = cons([sym("cmp-i"), 6n, ncolB], __th_10);
  return cons([sym("bcond"), "lo", lhead], __th_11);
}

/** Emit one NEON exact s4 2x2 scaled IDCT pass (IJG jidctred) from [sp+256] to [sp+0] (ncol_b=32 for Pass 1, 16 for Pass 2). */
// local
function xaR5aIdct2PassOnto(acc: unknown, pfx: unknown, ncolB: unknown, bias: unknown, shift: unknown): unknown {
  const sshrBase = (1327498240n | al_wrap((al_wrap((32n - shift)) << 16n)));
  const lhead = (pfx + "_h");
  const a0 = (() => {
    const __th_1 = acc;
    const __th_2 = xaSbaS("mz 6 0 0", __th_1);
    const __th_3 = cons([sym("lbl"), lhead], __th_2);
    const __th_4 = xaSbaS("ai 7 31 256;ar 7 7 6;ldr-q 0 7 0;ldr-q 1 7 32;ldr-q 3 7 96;ldr-q 5 7 160;ldr-q 7 7 224", __th_3);
    const __th_5 = xaR5aDupS4(28n, 32768n, __th_4);
    return xaSbaS("m 20 0 28", __th_5);
  })();
  const a1 = xaR5aS4Dot4(a0, 24n, 7n, -5906n, 5n, 6967n, 3n, -10426n, 1n, 29692n);
  const a2 = (() => {
    const b0 = (
      (bias <= 65535n)
        ? cons([sym("movz"), 14n, bias, 0n], a1)
        : cons([sym("movz"), 14n, (bias >> 16n), 1n], a1)
    );
    const __th_1 = b0;
    return xaSbaS("r2 1308888064 28 14;a 20 20 28", __th_1);
  })();
  const __th_1 = a2;
  const __th_2 = xaSbaS("ai 7 31 0;ar 7 7 6;a 0 20 24", __th_1);
  const __th_3 = cons(xaR4aR2(sshrBase, 0n, 0n), __th_2);
  const __th_4 = xaSbaS("str-q 0 7 0;s 0 20 24", __th_3);
  const __th_5 = cons(xaR4aR2(sshrBase, 0n, 0n), __th_4);
  const __th_6 = xaSbaS("str-q 0 7 32;ai 6 6 16", __th_5);
  const __th_7 = cons([sym("cmp-i"), 6n, ncolB], __th_6);
  return cons([sym("bcond"), "lo", lhead], __th_7);
}

/**
 * Emit AArch64 64-bit JPEG Huffman bit-packer `put64` (x0=bits, x1=nbits 1..27 -> x24=bb, x25=bc, x22=out_ptr).
 * Uses SWAR 8-byte zero-0xFF fast path (`rev x0, x24` + 1x `str-x`), falling back to byte-stuffing on any 0xFF!
 */
// local
function xaR5aJencPut64(pfx: unknown, acc: unknown): unknown {
  const lfl = (pfx + "_fl");
  const lnf = (pfx + "_nf");
  const lsl = (pfx + "_sl");
  const llp = (pfx + "_lp");
  const lff = (pfx + "_ff");
  const __th_1 = acc;
  const __th_2 = xaSbaS("ar 2 25 1;ci 2 64", __th_1);
  const __th_3 = cons([sym("bcond"), "hs", lfl], __th_2);
  const __th_4 = xaSbaS("lslv 24 24 1;orr-r 24 24 0;mr 25 2", __th_3);
  const __th_5 = cons([sym("b"), lnf], __th_4);
  const __th_6 = cons([sym("lbl"), lfl], __th_5);
  const __th_7 = xaSbaS("si 2 2 64;mz 6 64 0;sr 6 6 25;lslv 24 24 6;lsrv 6 0 2;orr-r 24 24 6;ru 3670019840;mz 6 65535 0;movk 6 65535 1;movk 6 65535 2;movk 6 65535 3;eor-r 6 0 6;mz 7 257 0;movk 7 257 1;movk 7 257 2;movk 7 257 3;sr 6 6 7;and-r 6 6 0;mz 7 32896 0;movk 7 32896 1;movk 7 32896 2;movk 7 32896 3;and-r 6 6 7", __th_6);
  const __th_8 = cons([sym("cbnz"), 6n, lsl], __th_7);
  const __th_9 = xaSbaS("sx 0 22 0;ai 22 22 8", __th_8);
  const __th_10 = cons([sym("b"), lff], __th_9);
  const __th_11 = cons([sym("lbl"), lsl], __th_10);
  const __th_12 = xaSbaS("mz 6 8 0", __th_11);
  const __th_13 = cons([sym("lbl"), llp], __th_12);
  const __th_14 = xaSbaS("ub 7 0 0 7;str-b 7 22 0;ai 22 22 1;ci 7 255", __th_13);
  const __th_15 = cons([sym("bcond"), "ne", (pfx + "_n0")], __th_14);
  const __th_16 = xaSbaS("str-b 31 22 0;ai 22 22 1", __th_15);
  const __th_17 = cons([sym("lbl"), (pfx + "_n0")], __th_16);
  const __th_18 = xaSbaS("ub 0 0 8 63;si 6 6 1", __th_17);
  const __th_19 = cons([sym("cbnz"), 6n, llp], __th_18);
  const __th_20 = cons([sym("lbl"), lff], __th_19);
  const __th_21 = xaSbaS("mr 25 2", __th_20);
  const __th_22 = cons([sym("cbz"), 2n, (pfx + "_zr")], __th_21);
  const __th_23 = xaSbaS("mz 6 64 0;sr 6 6 2;lslv 24 15 6;lsrv 24 24 6", __th_22);
  const __th_24 = cons([sym("b"), lnf], __th_23);
  const __th_25 = cons([sym("lbl"), (pfx + "_zr")], __th_24);
  const __th_26 = xaSbaS("mz 24 0 0", __th_25);
  return cons([sym("lbl"), lnf], __th_26);
}

/**
 * Emit AArch64 NEON 16x16 RGB24 -> Y420 into [sp+640..1023] (Y 256B + Cb 64B + Cr 64B) using ld3.16b!
 * Emit direct DC+AC Huffman encoding from zigzag s16[64] at [sp+512..639] + 64-bit nz_mask in x27.
 */
// local
function xaR5aJencHuff(acc: unknown): unknown {
  const a0 = (() => {
    const __th_1 = acc;
    return xaSbaS("mz 0 0 0;ub 11 27 0 0;cbz 11 .Lr5a_je_dcz;ldr-h 0 31 512;sb 0 0 0 15;l .Lr5a_je_dcz;lx 7 31 1064;ai 11 31 1072;al 11 11 7 3;lx 2 11 0;sx 0 11 0;sr 0 0 2;ai 6 0 1023;ci 6 2046;bc hi .Lr5a_je_dbig;add-i12 11 21 1;ai 11 11 2052;ldr-rw 2 11 6 1;ub 1 2 16 31;ub 2 2 0 15;b .Lr5a_je_dem;l .Lr5a_je_dbig;ai 6 0 2047;ci 6 4094;bc hi .Lr5a_je_err;mz 1 11 0;sb 6 0 63 63;ar 2 0 6;ub 2 2 0 10;l .Lr5a_je_dem;mz 11 0 0;cbz 7 .Lr5a_je_db0;mz 11 16 0;l .Lr5a_je_db0;ar 11 11 1;ai 6 21 1792;al 6 6 11 3;lw 0 6 0;lw 1 6 4;orr-r 0 0 2;mr 15 0", __th_1);
  })();
  const a1 = xaR5aJencPut64(".Lr5a_jedc", a0);
  const a2 = (() => {
    const __th_1 = a1;
    return xaSbaS("lx 7 31 1064;add-i12 10 21 3;ai 10 10 2048;cbz 7 .Lr5a_je_ab0;ai 10 10 2048;l .Lr5a_je_ab0;add-i12 12 21 2;ai 12 12 2048;ub 27 27 1 63;mz 13 0 0;cbz 27 .Lr5a_je_aend;l .Lr5a_je_alp;ru 3670016872;ru 3670020360;si 11 27 1;and-r 27 27 11;sr 9 8 13;ai 13 8 1;ai 11 31 514;al 11 11 8 1;ldr-h 14 11 0;sb 14 14 0 15;l .Lr5a_je_zrl;ci 9 16;bc lo .Lr5a_je_asym;si 9 9 16;lw 0 10 1920;lw 1 10 1924;mr 15 0", __th_1);
  })();
  const a3 = xaR5aJencPut64(".Lr5a_jezr", a2);
  const a4 = (() => {
    const __th_1 = a3;
    return xaSbaS("b .Lr5a_je_zrl;l .Lr5a_je_asym;ai 6 14 1023;ci 6 2046;bc hi .Lr5a_je_err;al 11 12 14 2;lw 2 11 0;ub 1 2 16 31;ub 2 2 0 15;orr-r-lsl 11 1 9 4;al 11 10 11 3;lw 0 11 0;lw 1 11 4;orr-r 0 0 2;mr 15 0", __th_1);
  })();
  const a5 = xaR5aJencPut64(".Lr5a_jeac", a4);
  const a6 = (() => {
    const __th_1 = a5;
    return xaSbaS("cbnz 27 .Lr5a_je_alp;l .Lr5a_je_aend;ci 13 63;bc ge .Lr5a_je_bdn;lw 0 10 0;lw 1 10 4;mr 15 0", __th_1);
  })();
  return xaR5aJencPut64(".Lr5a_jeeb", a6);
}

/** Emit the AArch64 JPEG encoder epilogue: MCU loop advance, fast-mode bit-buffer drain, state storeback, and restore. */
// local
function xaR5aJencRowEpilogue(acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaSbaS("l .Lr5a_je_bdn;lx 5 31 1024;cbz 5 .Lr5a_jem_nx;ci 5 4;bc eq .Lr5a_jem_nx;mz 0 3 0;ci 5 12;bc eq .Lr5a_jeb_c;ci 5 13;bc eq .Lr5a_jeb_c;mz 0 6 0;l .Lr5a_jeb_c;lx 7 31 1056;ai 7 7 1;sx 7 31 1056;cr 7 0;bc lo .Lr5a_jeb_lp;l .Lr5a_jem_nx;ai 26 26 1;b .Lr5a_jem_lp;l .Lr5a_je_err;mz 0 2 0;sw 0 19 24;l .Lr5a_je_dn;lx 0 31 1048;cbnz 0 .Lr5a_je_st2;l .Lr5a_je_dr;ci 25 8;bc lo .Lr5a_je_st;si 25 25 8;lsrv 0 24 25;ub 0 0 0 7;str-b 0 22 0;ai 22 22 1;ci 0 255;bc ne .Lr5a_je_dr;str-b 31 22 0;ai 22 22 1;b .Lr5a_je_dr;l .Lr5a_je_st;mz 0 1 0;lslv 0 0 25;si 0 0 1;and-r 24 24 0;l .Lr5a_je_st2;sr 22 22 19;sw 22 19 0;stur-x 24 19 12;sw 25 19 20;lx 0 31 1072;ai 0 0 2048;sw 0 19 28;lx 0 31 1080;ai 0 0 2048;sw 0 19 32;lx 0 31 1088;ai 0 0 2048;sw 0 19 36;sw 26 19 56;lx 19 31 1120;lx 20 31 1128;lx 21 31 1136;lx 22 31 1144;lx 23 31 1152;lx 24 31 1160;lx 25 31 1168;lx 26 31 1176;lx 27 31 1184;ai 31 31 1216;mz 0 1 0", __th_1);
  return xaSbaS("b .Lr5a_je_r", __th_2);
}

/** NEON Up (16B/iter), bpp=1 tight loops, bpp in {2,3,4} Sub/Avg/FirstAvg/Paeth, plus flt 7/8/10/12/13/15 ARM64 kernels! */
// local
function xaR5aPngUnfilterIr(lbl: unknown): unknown {
  return reverse(
    (() => {
      const __th_1 = [[sym("lbl"), lbl]];
      const __th_2 = xaSbaS("ub 15 0 12 63;ub 5 0 4 7;ub 0 0 0 3;ci 0 2;bc eq .Lr5p_up;ci 5 1;bc eq .Lr5p_b1;ci 4 4;bc lo .Lr5p_zero;ci 5 2;bc eq .Lr5p_ok;ci 5 3;bc eq .Lr5p_ok;ci 5 4;bc ne .Lr5p_zero;l .Lr5p_ok;ci 0 4;bc eq .Lr5p_paeth;ci 0 1;bc eq .Lr5p_sub;ci 0 6;bc eq .Lr5p_sub;ci 0 3;bc eq .Lr5p_avg;ci 0 5;bc eq .Lr5p_favg;b .Lr5p_zero;l .Lr5p_up;ci 4 16;bc lo .Lr5p_zero;ub 6 4 4 63;ub 6 6 60 59;mr 0 6;l .Lr5p_uplp;r2 1019282432 0 2;r2 1019282432 1 3;v-add b16 0 0 1;r2 1015088128 0 1;si 6 6 16;cbnz 6 .Lr5p_uplp;b .Lr5p_ret;l .Lr5p_sub;v-movi0 0;mz 6 0 0;l .Lr5p_sublp;r2 3175088128 1 2;v-add b16 0 0 1;v-umov-s 12 0 0", __th_1);
      const __th_3 = xaR5aPngStPx(".Lr5p_sub4", ".Lr5p_subn", ".Lr5p_sublp", __th_2);
      const __th_4 = xaSbaS("mr 0 6;b .Lr5p_ret;l .Lr5p_avg;v-movi0 0;mz 6 0 0;l .Lr5p_avglp;r2 3175088128 1 2;r2 3175088128 2 3;r3 1847591936 0 0 2;v-add b16 0 0 1;v-umov-s 12 0 0", __th_3);
      const __th_5 = xaR5aPngStPx(".Lr5p_avg4", ".Lr5p_avgn", ".Lr5p_avglp", __th_4);
      const __th_6 = xaSbaS("mr 0 6;b .Lr5p_ret;l .Lr5p_favg;v-movi0 0;v-movi0 2;mz 6 0 0;l .Lr5p_favglp;r2 3175088128 1 2;r3 1847591936 0 0 2;v-add b16 0 0 1;v-umov-s 12 0 0", __th_5);
      const __th_7 = xaR5aPngStPx(".Lr5p_favg4", ".Lr5p_favgn", ".Lr5p_favglp", __th_6);
      const __th_8 = xaSbaS("mr 0 6;b .Lr5p_ret;l .Lr5p_paeth;v-movi0 0;v-movi0 1;mz 6 0 0;l .Lr5p_plp;r2 3175088128 2 2;r2 3175088128 3 3;r2 789095424 16 2;r2 789095424 17 3;v-sub h8 4 17 1;v-sub h8 5 0 1;v-add h8 6 4 5;r2 1314961408 4 4;r2 1314961408 5 5;r2 1314961408 6 6;v-smin h8 7 4 5;v-smin h8 7 7 6;v-cmeq h8 18 4 7;v-cmeq h8 19 5 7;v-bsl b16 19 17 1;v-bsl b16 18 0 19;v-add h8 18 16 18;r2 237053952 20 18;r2 789095424 0 20;v-mov 1 17;v-umov-s 12 20 0", __th_7);
      const __th_9 = xaR5aPngStPx(".Lr5p_p4", ".Lr5p_pn", ".Lr5p_plp", __th_8);
      const __th_10 = xaSbaS("mr 0 6;b .Lr5p_ret", __th_9);
      const __th_11 = xaR5aPngBpp1Onto(__th_10);
      return xaSbaS("l .Lr5p_zero;mz 0 0 0;l .Lr5p_ret;sx 31 28 224;ret", __th_11);
    })()
  );
}

/** Split per-codec AArch64 NEON R5 leaves so single-codec mobile `.so`/`.dylib` builds only link their own NEON kernels. */
// local
function xaR5aMediaExtIr(lbl: unknown): unknown {
  return reverse(
    (() => {
      const __th_1 = [[sym("lbl"), lbl]];
      const __th_2 = xaSbaS("ub 15 0 12 63;ub 5 0 4 7;ub 0 0 0 3;ci 0 12;bc eq .Lr5a_i32u8;ci 0 7;bc eq .Lr5a_pal8_rgb;ci 0 8;bc eq .Lr5a_pal8_rgba;b .Lr5a_ext_z", __th_1);
      const __th_3 = xaR5aPngExtOnto(__th_2);
      return xaSbaS("l .Lr5a_ext_z;mz 0 0 0;l .Lr5a_ext_r;sx 31 28 224;ret", __th_3);
    })()
  );
}

// local
function xaR5aInflateIr(lbl: unknown): unknown {
  return reverse(
    (() => {
      const __th_1 = [[sym("lbl"), lbl]];
      const __th_2 = xaSbaS("ub 15 0 12 63;ub 5 0 4 7;ub 0 0 0 3", __th_1);
      const __th_3 = xaR5aInflateOnto(__th_2);
      return xaSbaS("l .Lr5a_inf_r;sx 31 28 224;ret", __th_3);
    })()
  );
}

/** Emit NEON VP8L remaining serial modes 5, 6, 10 (uhadd) and 12, 13 (uxtl + sqxtun exact clamp). */
// local
function xaR5aVp8lExtOnto(acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaSbaS("l .Lr5v_m5;mr 0 3;si 8 1 4;r2 3175088128 0 8;l .Lr5v_m5lp;ai 8 2 8;r2 3175088128 1 8;ai 8 2 4;r2 3175088128 2 8;r2 3175088128 3 1;r3 1847591936 0 0 1;r3 1847591936 0 0 2;v-add b16 0 0 3;r2 3170893824 0 1;ai 1 1 4;ai 2 2 4;si 3 3 1;cbnz 3 .Lr5v_m5lp;b .Lr5v_ret;l .Lr5v_m6;mr 0 3;si 8 1 4;r2 3175088128 0 8;l .Lr5v_m6lp;r2 3175088128 1 2;r2 3175088128 3 1;r3 1847591936 0 0 1;v-add b16 0 0 3;r2 3170893824 0 1;ai 1 1 4;ai 2 2 4;si 3 3 1;cbnz 3 .Lr5v_m6lp;b .Lr5v_ret;l .Lr5v_m10;mr 0 3;si 8 1 4;r2 3175088128 0 8;l .Lr5v_m10lp;r2 3175088128 1 2;ai 8 2 4;r2 3175088128 2 8;ai 8 2 8;r2 3175088128 4 8;r2 3175088128 3 1;r3 1847591936 0 0 1;r3 1847591936 2 2 4;r3 1847591936 0 0 2;v-add b16 0 0 3;r2 3170893824 0 1;ai 1 1 4;ai 2 2 4;si 3 3 1;cbnz 3 .Lr5v_m10lp;b .Lr5v_ret;l .Lr5v_m12;mr 0 3;si 8 1 4;r2 3175088128 0 8;l .Lr5v_m12lp;r2 3175088128 1 2;ai 8 2 4;r2 3175088128 2 8;r2 3175088128 3 1", __th_1);
  return xaSbaS("r2 789095424 0 0;r2 789095424 1 1;r2 789095424 2 2;v-add h8 0 0 2;v-sub h8 0 0 1;r2 773924864 0 0;v-add b16 0 0 3;r2 3170893824 0 1;ai 1 1 4;ai 2 2 4;si 3 3 1;cbnz 3 .Lr5v_m12lp;b .Lr5v_ret;l .Lr5v_m13;mr 0 3;si 8 1 4;r2 3175088128 0 8;l .Lr5v_m13lp;r2 3175088128 1 2;ai 8 2 4;r2 3175088128 2 8;r2 3175088128 3 1;r3 1847591936 0 0 2;r2 789095424 0 0;r2 789095424 1 1;v-sub h8 4 0 1;v-ushr h8 5 4 15;v-add h8 4 4 5;v-sshr h8 4 4 1;v-add h8 0 0 4;r2 773924864 0 0;v-add b16 0 0 3;r2 3170893824 0 1;ai 1 1 4;ai 2 2 4;si 3 3 1;cbnz 3 .Lr5v_m13lp;b .Lr5v_ret", __th_2);
}

/**
 * Emit `rt_r5_vp8l_xform_hw(x0=opm, x1=dp, x2=pp, x3=px) -> x0=done`.
 * NEON op 0 (SubtractGreen), parallel ops 2/3/4/8/9 (4px/iter), and ALL serial ops 1,5,6,7,10,11,12,13.
 */
// local
function xaR5aVp8lXformIr(lbl: unknown): unknown {
  const a0 = (() => {
    const __th_1 = [[sym("lbl"), lbl]];
    return xaSbaS("si 31 31 16", __th_1);
  })();
  return reverse(
    (() => {
      const __th_1 = a0;
      const __th_2 = xaSbaS("ub 0 0 0 7;ci 0 0;bc eq .Lr5v_g;ci 0 14;bc eq .Lr5v_cc;ci 0 11;bc eq .Lr5v_m11;ci 0 1;bc eq .Lr5v_m1;ci 0 7;bc eq .Lr5v_m7;ci 0 5;bc eq .Lr5v_m5;ci 0 6;bc eq .Lr5v_m6;ci 0 10;bc eq .Lr5v_m10;ci 0 12;bc eq .Lr5v_m12;ci 0 13;bc eq .Lr5v_m13;ci 0 2;bc eq .Lr5v_m2;ci 0 3;bc eq .Lr5v_m3;ci 0 4;bc eq .Lr5v_vec;ci 0 8;bc eq .Lr5v_avg;ci 0 9;bc eq .Lr5v_m9;b .Lr5v_zero;l .Lr5v_m2;ai 2 2 4;b .Lr5v_vec;l .Lr5v_m3;ai 2 2 8;b .Lr5v_vec;l .Lr5v_m9;ai 2 2 4;b .Lr5v_avg;l .Lr5v_g;ci 3 4;bc lo .Lr5v_zero;mz 5 65281 0;movk 5 65281 1;movk 5 65285 2;movk 5 65285 3;mz 6 65289 0;movk 6 65289 1;movk 6 65293 2;movk 6 65293 3;sx 5 31 0;sx 6 31 8;ldr-q 2 31 0;ub 7 3 2 63;ub 7 7 62 61;mr 0 7;l .Lr5v_glp;ldr-q 0 1 0;r3 1308622848 1 0 2;v-add b16 0 0 1;r2 1015088128 0 1;si 7 7 4;cbnz 7 .Lr5v_glp;b .Lr5v_ret;l .Lr5v_cc;ci 3 4;bc lo .Lr5v_zero;lb 5 2 0;sb 5 5 0 7;ub 5 5 0 15;r2 1308888064 3 5;lb 5 2 1;sb 5 5 0 7", __th_1);
      const __th_3 = xaSbaS("ub 5 5 0 15;r2 1308888064 4 5;lb 5 2 2;sb 5 5 0 7;ub 5 5 0 15;r2 1308888064 5 5;mz 5 255 1;r2 1308888064 6 5;mz 5 255 0;r2 1308888064 7 5;ub 7 3 2 63;ub 7 7 62 61;mr 0 7;l .Lr5v_cclp;ldr-q 0 1 0;r2 1326973952 1 0;r3 1314954240 2 1 3;r2 1327170560 2 2;r2 1328567296 2 2;r3 1310727168 2 2 6;v-add b16 0 0 2;r3 1314954240 1 1 4;r2 1327170560 1 1;r2 1326994432 2 0;r2 1326973952 2 2;r2 1865417728 2 2;r3 1314954240 2 2 5;r2 1327170560 2 2;r3 1314948096 1 1 2;r3 1310727168 1 1 7;v-add b16 0 0 1;r2 1015088128 0 1;si 7 7 4;cbnz 7 .Lr5v_cclp;b .Lr5v_ret;l .Lr5v_vec;ci 3 4;bc lo .Lr5v_zero;ub 7 3 2 63;ub 7 7 62 61;mr 0 7;l .Lr5v_veclp;ldr-q 0 1 0;r2 1019282432 1 2;v-add b16 0 0 1;r2 1015088128 0 1;si 7 7 4;cbnz 7 .Lr5v_veclp;b .Lr5v_ret;l .Lr5v_avg;ci 3 4;bc lo .Lr5v_zero;ub 7 3 2 63;ub 7 7 62 61;mr 0 7;l .Lr5v_avglp;ldr-q 0 1 0;ldr-q 1 2 0;ldur-q 2 2 4;r3 1847591936 1 1 2;v-add b16 0 0 1", __th_2);
      const __th_4 = xaSbaS("r2 1015088128 0 1;ai 2 2 16;si 7 7 4;cbnz 7 .Lr5v_avglp;b .Lr5v_ret;l .Lr5v_m11;mr 0 3;si 8 1 4;r2 3175088128 0 8;l .Lr5v_m11lp;r2 3175088128 1 2;ai 8 2 4;r2 3175088128 2 8;r2 3175088128 3 1;r3 1847620608 4 2 1;r2 774912000 4 4;v-umov-s 9 4 0;r3 1847620608 5 0 1;r2 774912000 5 5;v-umov-s 10 5 0;cr 9 10;bc lo .Lr5v_m11l;v-mov 0 2;l .Lr5v_m11l;v-add b16 0 0 3;r2 3170893824 0 1;ai 1 1 4;ai 2 2 4;si 3 3 1;cbnz 3 .Lr5v_m11lp;b .Lr5v_ret;l .Lr5v_m1;mr 0 3;si 8 1 4;r2 3175088128 0 8;l .Lr5v_m1lp;r2 3175088128 1 1;v-add b16 0 0 1;r2 3170893824 0 1;ai 1 1 4;si 3 3 1;cbnz 3 .Lr5v_m1lp;b .Lr5v_ret;l .Lr5v_m7;mr 0 3;si 8 1 4;r2 3175088128 0 8;l .Lr5v_m7lp;ai 8 2 4;r2 3175088128 1 8;r2 3175088128 2 1;r3 1847591936 0 0 1;v-add b16 0 0 2;r2 3170893824 0 1;ai 1 1 4;ai 2 2 4;si 3 3 1;cbnz 3 .Lr5v_m7lp;b .Lr5v_ret", __th_3);
      const __th_5 = xaR5aVp8lExtOnto(__th_4);
      return xaSbaS("l .Lr5v_zero;mz 0 0 0;l .Lr5v_ret;ai 31 31 16;sx 31 28 224;ret", __th_5);
    })()
  );
}

/**
 * Emit `rt_r5_idct8x8_hw(x0=dp, x1=stride4, x2=cp, x3=mode) -> x0=1` (or `x0=0` if any |c| > 1023).
 * Uses 4-col NEON v-mul/v-mla in s4 (zero 16-bit pre-adds!) with exact Loeffler dot-product matrix.
 */
// local
function xaR5aIdct8x8Ir(lbl: unknown): unknown {
  const a0 = (() => {
    const __th_1 = [[sym("lbl"), lbl]];
    return xaSbaS("si 31 31 512;ai 4 31 256;mr 5 2;mz 6 64 0;mz 8 0 0;l .Lr5i_ld;lx 7 5 0;ai 9 7 1024;orr-r 8 8 9;sw 7 4 0;ai 5 5 8;ai 4 4 4;si 6 6 1;cbnz 6 .Lr5i_ld;ub 8 8 11 63;cbnz 8 .Lr5i_fail", __th_1);
  })();
  const a1 = xaR5aIdctPassOnto(a0, ".Lr5i_p1", 256n, 0n, 1024n, 11n);
  const a2 = (() => {
    const __th_1 = a1;
    return xaSbaS("mz 6 0 0;l .Lr5i_tr;ub 7 6 3 5;ub 8 6 0 2;ub 9 6 62 61;ai 10 31 0;ar 10 10 9;lw 11 10 0;ub 12 8 61 60;ar 12 12 7;ub 12 12 62 61;ai 10 31 256;ar 10 10 12;sw 11 10 0;ai 6 6 1;ci 6 64;bc lo .Lr5i_tr", __th_1);
  })();
  const a3 = xaR5aIdctPassOnto(a2, ".Lr5i_p2", 256n, 0n, 131072n, 18n);
  return reverse(
    (() => {
      const __th_1 = a3;
      return xaSbaS("ub 1 1 62 61;mz 6 0 0;l .Lr5i_st;mz 7 0 0;l .Lr5i_stc;ub 8 7 61 60;ar 8 8 6;ub 8 8 62 61;ai 9 31 0;ar 9 9 8;lw 10 9 0;sb 10 10 0 31;ai 10 10 128;ci 10 0;bc ge .Lr5i_hi;mz 10 0 0;l .Lr5i_hi;ci 10 255;bc le .Lr5i_ok;mz 10 255 0;l .Lr5i_ok;ar 11 0 7;str-b 10 11 0;ai 7 7 1;ci 7 8;bc lo .Lr5i_stc;ar 0 0 1;ai 6 6 1;ci 6 8;bc lo .Lr5i_st;mz 0 1 0;b .Lr5i_ret;l .Lr5i_fail;mz 0 0 0;l .Lr5i_ret;ai 31 31 512;sx 31 28 224;ret", __th_1);
    })()
  );
}

/** Helper: load signed 16-bit immediate c into GPR x14 and broadcast to NEON v28.4s. */
// local
function xaR5aDupS4(vreg: unknown, c: unknown, acc: unknown): unknown {
  const a0 = (
    (c >= 0n)
      ? cons([sym("movz"), 14n, c, 0n], acc)
      : cons([sym("movn"), 14n, ((0n - c) - 1n), 0n], acc)
  );
  return cons(xaR4aR2(1308888064n, vreg, 14n), a0);
}

/** Helper: compute 4-term s4 dot product dst = c0*r0 + c1*r1 + c2*r2 + c3*r3 (uses v28, x14). */
// local
function xaR5aS4Dot4(acc: unknown, dst: unknown, r0: unknown, c0: unknown, r1: unknown, c1: unknown, r2: unknown, c2: unknown, r3: unknown, c3: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaR5aDupS4(28n, c0, __th_1);
  const __th_3 = cons([sym("v-mul"), sym("s4"), dst, r0, 28n], __th_2);
  const __th_4 = xaR5aDupS4(28n, c1, __th_3);
  const __th_5 = cons([sym("v-mla"), sym("s4"), dst, r1, 28n], __th_4);
  const __th_6 = xaR5aDupS4(28n, c2, __th_5);
  const __th_7 = cons([sym("v-mla"), sym("s4"), dst, r2, 28n], __th_6);
  const __th_8 = xaR5aDupS4(28n, c3, __th_7);
  return cons([sym("v-mla"), sym("s4"), dst, r3, 28n], __th_8);
}

/**
 * Emit one NEON 8-col (2 x 4-col) exact s4 IDCT pass from [sp+in-off] to [sp+out-off] with (bias, shift).
 * Uses ARMv8 sshr.4s (0x4F200400 | (32-shift)<<16) for exact arithmetic right shift!
 */
// local
function xaR5aIdctPassOnto(acc: unknown, pfx: unknown, inOff: unknown, outOff: unknown, bias: unknown, shift: unknown): unknown {
  const sshrBase = (1327498240n | al_wrap((al_wrap((32n - shift)) << 16n)));
  const lhead = (pfx + "_h");
  const a0 = (() => {
    const __th_1 = acc;
    const __th_2 = xaSbaS("mz 6 0 0", __th_1);
    const __th_3 = cons([sym("lbl"), lhead], __th_2);
    const __th_4 = cons([sym("add-i"), 7n, 31n, inOff], __th_3);
    const __th_5 = xaSbaS("ar 7 7 6;ldr-q 0 7 0;ldr-q 1 7 32;ldr-q 2 7 64;ldr-q 3 7 96;ldr-q 4 7 128;ldr-q 5 7 160;ldr-q 6 7 192;ldr-q 7 7 224;a 16 0 4;s 17 0 4", __th_4);
    const __th_6 = xaR5aDupS4(28n, 8192n, __th_5);
    const __th_7 = xaSbaS("m 16 16 28;m 17 17 28", __th_6);
    const __th_8 = xaR5aDupS4(28n, 4433n, __th_7);
    const __th_9 = xaSbaS("m 18 2 28;m 19 6 28", __th_8);
    const __th_10 = xaR5aDupS4(28n, -10704n, __th_9);
    const __th_11 = xaSbaS("v-mla s4 18 6 28", __th_10);
    const __th_12 = xaR5aDupS4(28n, 10703n, __th_11);
    return xaSbaS("v-mla s4 19 2 28;a 20 16 19;s 21 16 19;a 22 17 18;s 23 17 18", __th_12);
  })();
  const a1 = xaR5aS4Dot4(a0, 24n, 7n, -11363n, 5n, 9633n, 3n, -6436n, 1n, 2260n);
  const a2 = xaR5aS4Dot4(a1, 25n, 7n, 9633n, 5n, 2261n, 3n, -11362n, 1n, 6437n);
  const a3 = xaR5aS4Dot4(a2, 26n, 7n, -6436n, 5n, -11362n, 3n, -2259n, 1n, 9633n);
  const a4 = xaR5aS4Dot4(a3, 27n, 7n, 2260n, 5n, 6437n, 3n, 9633n, 1n, 11363n);
  const a5 = (() => {
    const b0 = (
      (bias <= 65535n)
        ? cons([sym("movz"), 14n, bias, 0n], a4)
        : cons([sym("movz"), 14n, (bias >> 16n), 1n], a4)
    );
    const __th_1 = b0;
    return xaSbaS("r2 1308888064 28 14;a 20 20 28;a 21 21 28;a 22 22 28;a 23 23 28", __th_1);
  })();
  const __th_1 = a5;
  const __th_2 = cons([sym("add-i"), 7n, 31n, outOff], __th_1);
  const __th_3 = xaSbaS("ar 7 7 6;a 0 20 27", __th_2);
  const __th_4 = cons(xaR4aR2(sshrBase, 0n, 0n), __th_3);
  const __th_5 = xaSbaS("str-q 0 7 0;s 0 20 27", __th_4);
  const __th_6 = cons(xaR4aR2(sshrBase, 0n, 0n), __th_5);
  const __th_7 = xaSbaS("str-q 0 7 224;a 0 22 26", __th_6);
  const __th_8 = cons(xaR4aR2(sshrBase, 0n, 0n), __th_7);
  const __th_9 = xaSbaS("str-q 0 7 32;s 0 22 26", __th_8);
  const __th_10 = cons(xaR4aR2(sshrBase, 0n, 0n), __th_9);
  const __th_11 = xaSbaS("str-q 0 7 192;a 0 23 25", __th_10);
  const __th_12 = cons(xaR4aR2(sshrBase, 0n, 0n), __th_11);
  const __th_13 = xaSbaS("str-q 0 7 64;s 0 23 25", __th_12);
  const __th_14 = cons(xaR4aR2(sshrBase, 0n, 0n), __th_13);
  const __th_15 = xaSbaS("str-q 0 7 160;a 0 21 24", __th_14);
  const __th_16 = cons(xaR4aR2(sshrBase, 0n, 0n), __th_15);
  const __th_17 = xaSbaS("str-q 0 7 96;s 0 21 24", __th_16);
  const __th_18 = cons(xaR4aR2(sshrBase, 0n, 0n), __th_17);
  const __th_19 = xaSbaS("str-q 0 7 128;ai 6 6 16;ci 6 32", __th_18);
  return cons([sym("bcond"), "lo", lhead], __th_19);
}

/** Emit one NEON 8-col (2 x 4-col) exact s4 FDCT pass from [sp+in-off] to [sp+out-off] (Pass 1 when p2=nil, Pass 2 when p2=t). */
// local
function xaR5aFdctPassOnto(acc: unknown, pfx: unknown, inOff: unknown, outOff: unknown, p2: unknown): unknown {
  const bias = (al_truthy(p2) ? 16384n : 1024n);
  const sh = (al_truthy(p2) ? 15n : 11n);
  const sshrAc = (1327498240n | al_wrap((al_wrap((32n - sh)) << 16n)));
  const sshr2 = (1327498240n | al_wrap((30n << 16n)));
  const shl2 = (1327518720n | al_wrap((2n << 16n)));
  const lhead = (pfx + "_h");
  const a0 = (() => {
    const __th_1 = acc;
    const __th_2 = xaSbaS("mz 6 0 0", __th_1);
    const __th_3 = cons([sym("lbl"), lhead], __th_2);
    const __th_4 = cons([sym("add-i"), 7n, 31n, inOff], __th_3);
    const __th_5 = xaSbaS("ar 7 7 6;ldr-q 0 7 0;ldr-q 1 7 32;ldr-q 2 7 64;ldr-q 3 7 96;ldr-q 4 7 128;ldr-q 5 7 160;ldr-q 6 7 192;ldr-q 7 7 224;a 16 0 7;s 20 0 7;a 17 1 6;s 21 1 6;a 18 2 5;s 22 2 5;a 19 3 4;s 23 3 4;a 0 16 19;s 1 16 19;a 2 17 18;s 3 17 18", __th_4);
    const __th_6 = cons([sym("add-i"), 7n, 31n, outOff], __th_5);
    return xaSbaS("ar 7 7 6;a 4 0 2;s 5 0 2", __th_6);
  })();
  const a1 = (
    al_truthy(p2)
      ? (() => {
        const __th_1 = a0;
        const __th_2 = xaR5aDupS4(28n, 2n, __th_1);
        const __th_3 = xaSbaS("a 4 4 28;a 5 5 28", __th_2);
        const __th_4 = cons(xaR4aR2(sshr2, 4n, 4n), __th_3);
        return cons(xaR4aR2(sshr2, 5n, 5n), __th_4);
      })()
      : (() => {
        const __th_1 = a0;
        const __th_2 = cons(xaR4aR2(shl2, 4n, 4n), __th_1);
        return cons(xaR4aR2(shl2, 5n, 5n), __th_2);
      })()
  );
  const a2 = (() => {
    const __th_1 = a1;
    const __th_2 = xaSbaS("str-q 4 7 0;str-q 5 7 128", __th_1);
    const __th_3 = xaR5aDupS4(28n, 4433n, __th_2);
    const __th_4 = xaSbaS("m 4 3 28;m 5 1 28", __th_3);
    const __th_5 = xaR5aDupS4(28n, 10703n, __th_4);
    const __th_6 = xaSbaS("v-mla s4 4 1 28", __th_5);
    const __th_7 = xaR5aDupS4(28n, -10704n, __th_6);
    const __th_8 = xaSbaS("v-mla s4 5 3 28", __th_7);
    const __th_9 = xaR5aDupS4(28n, bias, __th_8);
    const __th_10 = xaSbaS("a 4 4 28;a 5 5 28", __th_9);
    const __th_11 = cons(xaR4aR2(sshrAc, 4n, 4n), __th_10);
    const __th_12 = cons(xaR4aR2(sshrAc, 5n, 5n), __th_11);
    return xaSbaS("str-q 4 7 64;str-q 5 7 192", __th_12);
  })();
  const a3 = xaR5aS4Dot4(a2, 24n, 23n, -11363n, 22n, 9633n, 21n, -6436n, 20n, 2260n);
  const a4 = xaR5aS4Dot4(a3, 25n, 23n, 9633n, 22n, 2261n, 21n, -11362n, 20n, 6437n);
  const a5 = xaR5aS4Dot4(a4, 26n, 23n, -6436n, 22n, -11362n, 21n, -2259n, 20n, 9633n);
  const a6 = xaR5aS4Dot4(a5, 27n, 23n, 2260n, 22n, 6437n, 21n, 9633n, 20n, 11363n);
  const __th_1 = a6;
  const __th_2 = xaR5aDupS4(28n, bias, __th_1);
  const __th_3 = xaSbaS("a 24 24 28", __th_2);
  const __th_4 = cons(xaR4aR2(sshrAc, 24n, 24n), __th_3);
  const __th_5 = xaSbaS("str-q 24 7 224;a 25 25 28", __th_4);
  const __th_6 = cons(xaR4aR2(sshrAc, 25n, 25n), __th_5);
  const __th_7 = xaSbaS("str-q 25 7 160;a 26 26 28", __th_6);
  const __th_8 = cons(xaR4aR2(sshrAc, 26n, 26n), __th_7);
  const __th_9 = xaSbaS("str-q 26 7 96;a 27 27 28", __th_8);
  const __th_10 = cons(xaR4aR2(sshrAc, 27n, 27n), __th_9);
  const __th_11 = xaSbaS("str-q 27 7 32;ai 6 6 16;ci 6 32", __th_10);
  return cons([sym("bcond"), "lo", lhead], __th_11);
}

/** Emit `rt_r5_fdct8x8_hw(x0=wsp, x1=coff, x2=sp, x3=stride, x4=qp, x5=rtab) -> x0=1` (zero divides, zero x16). */
// local
function xaR5aFdct8x8Ir(lbl: unknown): unknown {
  const a0 = (() => {
    const __th_1 = [[sym("lbl"), lbl]];
    return xaSbaS("si 31 31 512;mz 6 0 0;l .Lr5f_ldr;mz 7 0 0;l .Lr5f_ldc;ar 8 2 7;lb 9 8 0;si 9 9 128;ub 10 7 61 60;ar 10 10 6;ub 10 10 62 61;ai 11 31 256;ar 11 11 10;sw 9 11 0;ai 7 7 1;ci 7 8;bc lo .Lr5f_ldc;ar 2 2 3;ai 6 6 1;ci 6 8;bc lo .Lr5f_ldr", __th_1);
  })();
  const a1 = xaR5aFdctPassOnto(a0, ".Lr5f_p1", 256n, 0n, null);
  const a2 = (() => {
    const __th_1 = a1;
    return xaSbaS("mz 6 0 0;l .Lr5f_tr;ub 7 6 3 5;ub 8 6 0 2;ub 9 6 62 61;ai 10 31 0;ar 10 10 9;lw 11 10 0;ub 12 8 61 60;ar 12 12 7;ub 12 12 62 61;ai 10 31 256;ar 10 10 12;sw 11 10 0;ai 6 6 1;ci 6 64;bc lo .Lr5f_tr", __th_1);
  })();
  const a3 = xaR5aFdctPassOnto(a2, ".Lr5f_p2", 256n, 0n, true);
  return reverse(
    (() => {
      const __th_1 = a3;
      return xaSbaS("ub 1 1 61 60;ar 1 0 1;mz 6 0 0;mz 15 0 0;l .Lr5f_q;ub 7 6 62 61;ai 8 31 0;ar 8 8 7;lw 9 8 0;sb 9 9 0 31;ub 7 6 61 60;ar 8 4 7;lx 10 8 0;mz 11 0 0;ci 9 0;bc ge .Lr5f_pos;sr 9 31 9;mz 11 1 0;l .Lr5f_pos;ub 12 10 62 61;ar 9 9 12;ub 9 9 3 63;ar 12 5 12;lw 12 12 0;mul 9 9 12;ub 9 9 24 63;cbz 11 .Lr5f_sgn;sr 9 31 9;l .Lr5f_sgn;ub 12 6 3 5;ub 13 6 0 2;ar 14 12 13;ci 14 7;bc gt .Lr5f_hi;ai 7 14 1;mul 7 14 7;ub 7 7 1 63;ub 10 14 0 0;cbnz 10 .Lr5f_lo1;ar 7 7 13;b .Lr5f_zok;l .Lr5f_lo1;ar 7 7 12;b .Lr5f_zok;l .Lr5f_hi;mz 7 14 0;sr 7 7 14;ai 8 7 1;ai 10 7 2;mul 8 8 10;ub 8 8 1 63;mz 7 64 0;sr 7 7 8;si 10 14 7;ub 8 14 0 0;cbnz 8 .Lr5f_hi1;sr 13 13 10;ar 7 7 13;b .Lr5f_zok;l .Lr5f_hi1;sr 12 12 10;ar 7 7 12;l .Lr5f_zok;ub 8 7 61 60;ar 8 1 8;sx 9 8 0;cbz 9 .Lr5f_nq;cr 7 15;bc le .Lr5f_nq;mr 15 7;l .Lr5f_nq;ai 6 6 1;ci 6 64;bc lo .Lr5f_q;sx 15 0 0;ai 31 31 512;mz 0 1 0;sx 31 28 224;ret", __th_1);
    })()
  );
}

/** Helper: apply signed saturating delta d (v20) to u8 vector reg r (via XOR 0x80 with v29): add when add-p, else sub. */
// local
function xaR5aLpfApply(r: unknown, d: unknown, addP: unknown, acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = cons([sym("v-eor"), sym("b16"), r, r, 29n], __th_1);
  const __th_3 = cons(xaR4aR3((al_truthy(addP) ? 1310723072n : 1310731264n), r, r, d), __th_2);
  return cons([sym("v-eor"), sym("b16"), r, r, 29n], __th_3);
}

/** Helper: compute MB filter delta v20 = sqxtn/2(sshr.8h(a_nh_lo/hi (v18/v19) * fac + 63 (v21), 7)). */
// local
function xaR5aLpfMbDelta(fac: unknown, acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = cons([sym("movz"), 14n, fac, 0n], __th_1);
  return xaSbaS("r2 1308756992 28 14;r3 1314954240 20 18 28;r3 1314954240 28 19 28;v-add h8 20 20 21;v-add h8 28 28 21;r2 1327039488 20 20;r2 1327039488 28 28;r2 237062144 20 20;r2 1310803968 20 28", __th_2);
}

/** Helper: transpose 8x8 u8 in v0..v7 in-place (uses v16..v23; leaves rows 0..7 in v0..v7 low 64 bits). */
// local
function xaR5aLpfTr8x8(acc: unknown): unknown {
  const __th_1 = acc;
  return xaSbaS("r3 1308633088 16 0 1;r3 1308649472 17 0 1;r3 1308633088 18 2 3;r3 1308649472 19 2 3;r3 1308633088 20 4 5;r3 1308649472 21 4 5;r3 1308633088 22 6 7;r3 1308649472 23 6 7;r3 1312827392 0 16 18;r3 1312843776 2 16 18;r3 1312827392 1 17 19;r3 1312843776 3 17 19;r3 1312827392 4 20 22;r3 1312843776 6 20 22;r3 1312827392 5 21 23;r3 1312843776 7 21 23;r3 1317021696 16 0 4;r3 1317038080 20 0 4;r3 1317021696 17 1 5;r3 1317038080 21 1 5;r3 1317021696 18 2 6;r3 1317038080 22 2 6;r3 1317021696 19 3 7;r3 1317038080 23 3 7;v-mov 0 16;v-mov 1 17;v-mov 2 18;v-mov 3 19;v-mov 4 20;v-mov 5 21;v-mov 6 22;v-mov 7 23", __th_1);
}

/** Helper: zero upper 8 bytes of v25 (fmask) unconditionally when eight-only, else when x4 != 16. */
// local
function xaR5aLpfMask8(eightOnly: unknown, l8: unknown, acc: unknown): unknown {
  if (al_truthy(eightOnly)) {
    return cons(xaR4aR3(1321216000n, 25n, 25n, 30n), acc);
  } else {
    const __th_1 = acc;
    const __th_2 = xaSbaS("ci 4 16", __th_1);
    const __th_3 = cons([sym("bcond"), "eq", l8], __th_2);
    const __th_4 = xaSbaS("r3 1321216000 25 25 30", __th_3);
    return cons([sym("lbl"), l8], __th_4);
  }
}

/**
 * Core NEON RFC 6386 VP8 normal filter on 16 (or 8) parallel lanes in v0..v7 (p3..q3).
 * Inputs: x5=lim, x6=thresh2, x8=hev, x10=is_mb, x4=cnt. Sets x12=nonhev_any; jumps to lskip if fmask==0.
 */
// local
function xaR5aLpfCore(pfx: unknown, lskip: unknown, eightOnly: unknown, acc: unknown): unknown {
  const l8 = (pfx + "_8");
  const lin = (pfx + "_in");
  const ldone = (pfx + "_dn");
  const __th_1 = acc;
  const __th_2 = xaSbaS("v-movi0 30;mz 14 128 0;r2 1308691456 29 14;r3 1847620608 16 2 3;r3 1847620608 17 4 5;r3 1847616512 18 16 17;r2 1308691456 28 8;r3 1847602176 24 18 28;v-cmeq b16 24 24 30;v-cmeq b16 28 30 30;e 24 24 28;r3 1847620608 16 1 2;r3 1847616512 18 18 16;r3 1847620608 16 5 6;r3 1847616512 18 18 16;r3 1847620608 16 0 1;r3 1847616512 18 18 16;r3 1847620608 16 6 7;r3 1847616512 18 18 16;r2 1308691456 28 5;r3 1847602176 25 18 28;v-cmeq b16 25 25 30;r3 1847620608 16 3 4;r3 1847620608 17 2 5;ai 14 6 1;r2 1308756992 28 14;r2 789095424 18 16;r2 789095424 19 17;r2 1326601216 18 18;v-add h8 18 18 19;r3 1314927616 20 28 18;r2 1862837248 18 16;r2 1862837248 19 17;r2 1326601216 18 18;v-add h8 18 18 19;r3 1314927616 21 28 18;r2 237062144 26 20;r2 1310803968 26 21;n 25 25 26", __th_1);
  const __th_3 = xaR5aLpfMask8(eightOnly, l8, __th_2);
  const __th_4 = xaSbaS("r2 1848682496 28 25;v-umov-s 14 28 0", __th_3);
  const __th_5 = cons([sym("cbz"), 14n, lskip], __th_4);
  const __th_6 = xaSbaS("r3 1314921472 26 25 24;r2 1848682496 28 26;v-umov-s 12 28 0;e 18 2 29;e 19 5 29;r3 1310731264 20 18 19;r2 252224512 18 20;r2 1325966336 19 20;mz 14 3 0;r2 1308756992 28 14;r2 789095424 16 4;r2 789095424 20 3;v-sub h8 16 16 20;r3 1314954240 16 16 28;r2 1862837248 17 4;r2 1862837248 20 3;v-sub h8 17 17 20;r3 1314954240 17 17 28;v-add h8 18 18 16;v-add h8 19 19 17;r2 237062144 27 18;r2 1310803968 27 19;n 27 27 25;mz 14 4 0;r2 1308691456 28 14;r3 1310723072 22 27 28;r2 1326253056 22 22;mz 14 3 0;r2 1308691456 28 14;r3 1310723072 23 27 28;r2 1326253056 23 23", __th_5);
  const __th_7 = cons([sym("cbz"), 10n, lin], __th_6);
  const __th_8 = xaSbaS("r3 1314921472 26 27 24;r2 252224512 18 26;r2 1325966336 19 26;mz 14 63 0;r2 1308756992 21 14", __th_7);
  const __th_9 = xaR5aLpfMbDelta(27n, __th_8);
  const __th_10 = xaSbaS("v-mov 28 24;v-bsl b16 28 23 20", __th_9);
  const __th_11 = xaR5aLpfApply(3n, 28n, true, __th_10);
  const __th_12 = xaSbaS("v-mov 28 24;v-bsl b16 28 22 20", __th_11);
  const __th_13 = xaR5aLpfApply(4n, 28n, null, __th_12);
  const __th_14 = cons([sym("cbz"), 12n, ldone], __th_13);
  const __th_15 = xaR5aLpfMbDelta(18n, __th_14);
  const __th_16 = xaR5aLpfApply(2n, 20n, true, __th_15);
  const __th_17 = xaR5aLpfApply(5n, 20n, null, __th_16);
  const __th_18 = xaR5aLpfMbDelta(9n, __th_17);
  const __th_19 = xaR5aLpfApply(1n, 20n, true, __th_18);
  const __th_20 = xaR5aLpfApply(6n, 20n, null, __th_19);
  const __th_21 = cons([sym("b"), ldone], __th_20);
  const __th_22 = cons([sym("lbl"), lin], __th_21);
  const __th_23 = xaSbaS("r2 237062144 27 16;r2 1310803968 27 17;n 27 27 26;mz 14 4 0;r2 1308691456 28 14;r3 1310723072 20 27 28;r2 1326253056 20 20;mz 14 3 0;r2 1308691456 28 14;r3 1310723072 21 27 28;r2 1326253056 21 21;v-mov 28 24;v-bsl b16 28 23 21", __th_22);
  const __th_24 = xaR5aLpfApply(3n, 28n, true, __th_23);
  const __th_25 = xaSbaS("v-mov 28 24;v-bsl b16 28 22 20", __th_24);
  const __th_26 = xaR5aLpfApply(4n, 28n, null, __th_25);
  const __th_27 = cons([sym("cbz"), 12n, ldone], __th_26);
  const __th_28 = xaSbaS("mz 14 1 0;r2 1308756992 28 14;r2 252224512 18 20;r2 1325966336 19 20;v-add h8 18 18 28;v-add h8 19 19 28;r2 1327432704 18 18;r2 1327432704 19 19;r2 237062144 20 18;r2 1310803968 20 19", __th_27);
  const __th_29 = xaR5aLpfApply(2n, 20n, true, __th_28);
  const __th_30 = xaR5aLpfApply(5n, 20n, null, __th_29);
  return cons([sym("lbl"), ldone], __th_30);
}

/** Store 8 transposed V-chunk rows from v0..v7 into [x7 + r*x2]: kind 0=all-HEV (2B), 1=Inner (4B), 2=MB (6B). */
// local
function xaR5aLpfVstLoop(r: unknown, kind: unknown, acc: unknown): unknown {
  if ((r >= 8n)) {
    return acc;
  } else {
    const a0 = cons(xaR4aR2(1309162496n, 14n, r), acc);
    return xaR5aLpfVstLoop((r + 1n), kind, ((kind === 0n) ? (() => {
      const __th_1 = a0;
      return xaSbaS("ub 14 14 24 63;si 13 7 1;str-h 14 13 0;ar 7 7 2", __th_1);
    })() : ((kind === 1n) ? (() => {
      const __th_1 = a0;
      return xaSbaS("ub 14 14 16 63;si 13 7 2;sw 14 13 0;ar 7 7 2", __th_1);
    })() : (() => {
      const __th_1 = a0;
      return xaSbaS("ub 14 14 8 63;si 13 7 3;sw 14 13 0;ub 14 14 32 63;ai 13 7 1;str-h 14 13 0;ar 7 7 2", __th_1);
    })())));
  }
}

/** Emit `rt_r5_vp8_lpf_hw(x0=mcm, x1=dp, x2=stride, x3=blh) -> x0=cnt` (VP8-only leaf: single-MB LPF + LPF-plane + P0!). */
// local
function xaR5aVp8LpfIr(lbl: unknown): unknown {
  return reverse(
    (() => {
      const __th_1 = [[sym("lbl"), lbl]];
      const __th_2 = xaSbaS("ub 15 0 16 19;cbnz 15 .Lr5l_ext;l .Lr5l_sub;ub 4 0 4 11;ub 5 3 8 15;ub 6 3 16 23;ub 6 6 63 62;ai 6 6 1;ub 8 3 0 7;ub 0 0 0 3;mz 10 0 0;ci 0 2;bc hs .Lr5l_m0;mz 10 1 0;l .Lr5l_m0;ub 9 0 0 0;cbnz 9 .Lr5l_v;sr 7 1 2;sr 7 7 2;sr 7 7 2;sr 7 7 2;ci 4 16;bc ne .Lr5l_h8ld;ldr-q 0 7 0;ar 7 7 2;ldr-q 1 7 0;ar 7 7 2;ldr-q 2 7 0;ar 7 7 2;ldr-q 3 7 0;ar 7 7 2;ldr-q 4 7 0;ar 7 7 2;ldr-q 5 7 0;ar 7 7 2;ldr-q 6 7 0;ar 7 7 2;ldr-q 7 7 0;b .Lr5l_hcore;l .Lr5l_h8ld;r2 4248829952 0 7;ar 7 7 2;r2 4248829952 1 7;ar 7 7 2;r2 4248829952 2 7;ar 7 7 2;r2 4248829952 3 7;ar 7 7 2;r2 4248829952 4 7;ar 7 7 2;r2 4248829952 5 7;ar 7 7 2;r2 4248829952 6 7;ar 7 7 2;r2 4248829952 7 7;l .Lr5l_hcore", __th_1);
      const __th_3 = xaR5aLpfCore(".Lr5l_h", ".Lr5l_ret", null, __th_2);
      const __th_4 = xaSbaS("sr 7 1 2;sr 7 7 2;sr 7 7 2;ci 4 16;bc ne .Lr5l_h8st;cbz 12 .Lr5l_h16hev;cbz 10 .Lr5l_h16in;str-q 1 7 0;l .Lr5l_h16in;ar 7 7 2;str-q 2 7 0;ar 7 7 2;str-q 3 7 0;ar 7 7 2;str-q 4 7 0;ar 7 7 2;str-q 5 7 0;cbz 10 .Lr5l_ret;ar 7 7 2;str-q 6 7 0;b .Lr5l_ret;l .Lr5l_h16hev;ar 7 7 2;ar 7 7 2;str-q 3 7 0;ar 7 7 2;str-q 4 7 0;b .Lr5l_ret;l .Lr5l_h8st;cbz 12 .Lr5l_h8hev;cbz 10 .Lr5l_h8in;r2 4244635648 1 7;l .Lr5l_h8in;ar 7 7 2;r2 4244635648 2 7;ar 7 7 2;r2 4244635648 3 7;ar 7 7 2;r2 4244635648 4 7;ar 7 7 2;r2 4244635648 5 7;cbz 10 .Lr5l_ret;ar 7 7 2;r2 4244635648 6 7;b .Lr5l_ret;l .Lr5l_h8hev;ar 7 7 2;ar 7 7 2;r2 4244635648 3 7;ar 7 7 2;r2 4244635648 4 7;b .Lr5l_ret;l .Lr5l_v;ub 11 4 3 63;l .Lr5l_vlp;si 7 1 4;r2 4248829952 0 7;ar 7 7 2;r2 4248829952 1 7;ar 7 7 2;r2 4248829952 2 7;ar 7 7 2;r2 4248829952 3 7;ar 7 7 2;r2 4248829952 4 7;ar 7 7 2;r2 4248829952 5 7;ar 7 7 2;r2 4248829952 6 7;ar 7 7 2", __th_3);
      const __th_5 = xaSbaS("r2 4248829952 7 7", __th_4);
      const __th_6 = xaR5aLpfTr8x8(__th_5);
      const __th_7 = xaR5aLpfCore(".Lr5l_v", ".Lr5l_vnxt", true, __th_6);
      const __th_8 = xaR5aLpfTr8x8(__th_7);
      const __th_9 = xaSbaS("mr 7 1;cbz 12 .Lr5l_vhev;cbz 10 .Lr5l_vin", __th_8);
      const __th_10 = xaR5aLpfVstLoop(0n, 2n, __th_9);
      const __th_11 = xaSbaS("b .Lr5l_vnxt;l .Lr5l_vin", __th_10);
      const __th_12 = xaR5aLpfVstLoop(0n, 1n, __th_11);
      const __th_13 = xaSbaS("b .Lr5l_vnxt;l .Lr5l_vhev", __th_12);
      const __th_14 = xaR5aLpfVstLoop(0n, 0n, __th_13);
      const __th_15 = xaSbaS("l .Lr5l_vnxt;si 11 11 1;cbz 11 .Lr5l_ret;ub 14 2 61 60;ar 1 1 14;b .Lr5l_vlp;l .Lr5l_ret;mr 0 4;sx 31 28 224;ret;l .Lr5l_ext;ci 15 1;bc eq .Lr5a_vp8_res;ci 15 9;bc eq .Lr5a_vp8_p0;ci 15 11;bc eq .Lr5a_vp8_lpfp;mz 0 0 0;b .Lr5l_exit", __th_14);
      const __th_16 = xaR5aVp8ResOnto(__th_15);
      const __th_17 = xaR5aVp8P0RowOnto(__th_16);
      const __th_18 = xaR5aVp8LpfPlaneOnto(__th_17);
      return xaSbaS("l .Lr5l_exit;sx 31 28 224;ret", __th_18);
    })()
  );
}

/** Load access width in bytes for simple GPR loads usable as gap-1 `x16 -> x17` middle ops, or 0. */
// local
function xaBeA64G1LoadSz(op: unknown): unknown {
  switch (op) {
    case sym("ldr-x"):
    case sym("ldur-x"):
    {
      return 8n;
    }
    case sym("ldr-w"):
    case sym("ldur-w"):
    case sym("ldrsw-x"):
    case sym("ldursw-x"):
    {
      return 4n;
    }
    case sym("ldr-h"):
    case sym("ldur-h"):
    case sym("ldrsh-x"):
    case sym("ldursh-x"):
    {
      return 2n;
    }
    case sym("ldr-b"):
    case sym("ldur-b"):
    case sym("ldrsb-x"):
    case sym("ldursb-x"):
    {
      return 1n;
    }
    default:
    {
      return 0n;
    }
  }
}

/** True when `ins` is a safe middle op writing `x16` that can be retargeted to `x17` and hoisted across `(str/stur 16 B o0)`. */
// local
function xaBeA64G1X16MidOkP(ins: unknown, b: unknown, o0: unknown): unknown {
  const op = head(ins);
  if ((!(al_equal(nth(1n, ins), 16n)))) {
    return null;
  } else {
    const ud = xaBeA64PeepLiveUd(ins, 0n, 0n, null);
    const use = (ud & 536870911n);
    if ((!((use & 131072n) === 0n))) {
      return null;
    } else {
      const lsz = xaBeA64G1LoadSz(op);
      if ((lsz > 0n)) {
        const lb = nth(2n, ins);
        const lo = nth(3n, ins);
        return (
          (al_bool((lb === 29n)) && al_bool((b === 28n))) ||
          (
            (al_bool((lb === 28n)) && al_bool((b === 29n))) ||
            (
              al_bool((lb === b)) &&
              (al_bool((al_wrap((lo + lsz)) <= o0)) || al_bool((al_wrap((o0 + 8n)) <= lo)))
            )
          )
        );
      } else if (al_truthy((() => {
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
          case sym("madd"):
          case sym("msub"):
          case sym("lslv"):
          case sym("lsrv"):
          case sym("asrv"):
          case sym("ror-i32"):
          case sym("ror-i64"):
          case sym("adr-lbl"):
          case sym("adr-lbl-add"):
          case sym("adr-ldr-x"):
          {
            return true;
          }
          default:
          {
            return null;
          }
        }
      })())) {
        return true;
      } else {
        return null;
      }
    }
  }
}

/** Pair `(str/stur r0 B o0); mid; (str/stur r2 B o2)` via either gap-1 `x16 -> x17` rename or pure-op hoist, or nil. */
export function xaBeA64PairGap1Store(xs: unknown, x17Ok: unknown): unknown {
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
      (!(al_truthy(nth(1n, m0)))) &&
      (!(al_truthy(nth(1n, m2)))) &&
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
      const okAlign = (al_truthy((al_truthy(fwd) ? fwd : rev)) ? al_bool(((lo & 7n) === 0n)) : null);
      const q = (al_truthy(okAlign) ? al_div(lo, 8n) : 999n);
      const okBase = (
        al_truthy(okAlign)
          ? (
            al_bool((q >= -64n)) &&
            (
              al_bool((q <= 63n)) &&
              (
                al_bool((!(b === 16n))) &&
                (
                  al_bool((!(b === 17n))) &&
                  (
                    (al_bool((!(b === 28n))) || al_bool((lo >= 232n))) &&
                    al_bool((!((b === 29n) && (lo >= -16n) && (lo <= 8n))))
                  )
                )
              )
            )
          )
          : null
      );
      if ((!al_truthy(okBase))) {
        return null;
      } else if (((r0 === 16n) &&
        (r2 === 16n) &&
        al_truthy(xaBeA64G1X16MidOkP(i1, b, o0)) &&
        ((al_truthy(x17Ok) && al_truthy(xaBeA64PeepGprDeadInP(tail_2, 17n, 24n))) ||
          (pairp(tail_2) && al_truthy(xaBeA64PeepGprDeadInP(tail_2, 17n, 24n)))) &&
        al_truthy(xaBeA64PeepGprDeadInP(tail_2, 16n, 24n)))) {
        const i1n = cons(head(i1), cons(17n, tail(tail(i1))));
        const rlo = (al_truthy(fwd) ? 16n : 17n);
        const rhi = (al_truthy(fwd) ? 17n : 16n);
        return cons(tail_2, [i1n, [sym("stp-off"), rlo, rhi, b, q]]);
      } else if (((!(r0 === r2)) &&
        (r2 < 29n) &&
        (!(r2 === b)) &&
        al_equal(nth(1n, i1), r2) &&
        (al_truthy(xaBeA64PeepPureRegMidP(i1)) ||
          al_truthy((() => {
            const lsz = xaBeA64G1LoadSz(head(i1));
            return (
              (lsz > 0n)
                ? (() => {
                  const lb = nth(2n, i1);
                  const lo1 = nth(3n, i1);
                  return (
                    (al_bool((lb === 29n)) && al_bool((b === 28n))) ||
                    (
                      (al_bool((lb === 28n)) && al_bool((b === 29n))) ||
                      (
                        al_bool((lb === b)) &&
                        (al_bool((al_wrap((lo1 + lsz)) <= o0)) || al_bool((al_wrap((o0 + 8n)) <= lo1)))
                      )
                    )
                  );
                })()
                : null
            );
          })())))) {
        const rlo = (al_truthy(fwd) ? r0 : r2);
        const rhi = (al_truthy(fwd) ? r2 : r0);
        return cons(tail_2, [i1, [sym("stp-off"), rlo, rhi, b, q]]);
      } else if (((b === 29n) &&
        al_eq(head(i1), sym("ldp-off")) &&
        (nth(3n, i1) === 29n) &&
        al_truthy((() => {
          const ra = nth(1n, i1);
          const rb = nth(2n, i1);
          const lo1 = al_wrap((nth(4n, i1) * 8n));
          return (
            al_bool((!(ra === 29n))) &&
            (
              al_bool((!(rb === 29n))) &&
              (
                al_bool((!(ra === r2))) &&
                (
                  al_bool((!(rb === r2))) &&
                  (al_bool((al_wrap((lo1 + 16n)) <= lo)) || al_bool((al_wrap((lo + 16n)) <= lo1)))
                )
              )
            )
          );
        })()))) {
        const rlo = (al_truthy(fwd) ? r0 : r2);
        const rhi = (al_truthy(fwd) ? r2 : r0);
        return cons(tail_2, [[sym("stp-off"), rlo, rhi, 29n, q], i1]);
      } else {
        return null;
      }
    }
  }
}

/** Adjacent + safe-slot gap-1 `ldp`/`stp` pairing pass run after `post-peep` to fuse newly exposed `xzr`, spill-reload, and CSE-cleared pairs. */
// local
function xaBeA64PpRePairLoop(xs: unknown, fpOnly: unknown, safeMin: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else if ((tail(xs) === null)) {
    return reverse(cons(head(xs), acc));
  } else {
    const i0 = head(xs);
    const i1 = head(tail(xs));
    const m0 = (al_truthy(fpOnly) ? xaBeA64PeepMemInfo(i0) : null);
    const p = (
      (al_truthy(fpOnly) && ((m0 === null) || (!(nth(3n, m0) === 29n))))
        ? null
        : xaBeA64PeepTryPairLdst(i0, i1)
    );
    if ((!(p === null))) {
      return xaBeA64PpRePairLoop(tail(tail(xs)), fpOnly, safeMin, cons(p, acc));
    } else {
      const g1 = (
        (tail(tail(xs)) === null)
          ? null
          : al_or(
            (al_truthy(fpOnly) ? null : xaBeA64PpGap1Safe(xs, safeMin)),
            () => xaBeA64PpGap1Load(xs, fpOnly, safeMin)
          )
      );
      if ((!(g1 === null))) {
        return xaBeA64PpRePairLoop(head(g1), fpOnly, safeMin, xaRevPrepend(tail(g1), acc));
      } else {
        return xaBeA64PpRePairLoop(tail(xs), fpOnly, safeMin, cons(i0, acc));
      }
    }
  }
}

/**
 * Safe gap-1 store pairing after `post-peep`: either middle op loads a private `[x29, safe-min..-16]` slot while
 * storing to heap `b != 29`, OR stores target private `[x29, safe-min..-16]` slots while middle op loads heap `lb < 29`.
 */
// local
function xaBeA64PpGap1Safe(xs: unknown, safeMin: unknown): unknown {
  const i0 = nth(0n, xs);
  const i1 = nth(1n, xs);
  const i2 = nth(2n, xs);
  const tail_2 = tail(tail(tail(xs)));
  const m0 = xaBeA64PeepMemInfo(i0);
  const m2 = xaBeA64PeepMemInfo(i2);
  const lsz = xaBeA64G1LoadSz(head(i1));
  if ((!((!(m0 === null)) &&
    (!(m2 === null)) &&
    (lsz > 0n) &&
    al_eq(nth(0n, m0), sym("x")) &&
    al_eq(nth(0n, m2), sym("x")) &&
    (!(al_truthy(nth(1n, m0)))) &&
    (!(al_truthy(nth(1n, m2)))) &&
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
    const okAlign = (al_truthy((al_truthy(fwd) ? fwd : rev)) ? al_bool(((lo & 7n) === 0n)) : null);
    const q = (al_truthy(okAlign) ? al_div(lo, 8n) : 999n);
    const lb = nth(2n, i1);
    const lo1 = nth(3n, i1);
    const disjA = (
      al_bool((b < 29n)) &&
      (
        al_bool((lb === 29n)) &&
        (
          al_bool((lo1 >= safeMin)) &&
          (al_bool((lo1 < -8n)) && (al_bool((!(b === 28n))) || al_bool((lo >= 232n))))
        )
      )
    );
    const disjB = (
      al_bool((b === 29n)) &&
      (
        al_bool((lo >= safeMin)) &&
        (
          al_bool((lo < -16n)) &&
          (al_bool((lb < 29n)) && (al_bool((!(lb === 16n))) && al_bool((!(lb === 17n)))))
        )
      )
    );
    const okBase = (
      al_truthy(okAlign)
        ? (
          (q >= -64n)
            ? (
              (q <= 63n)
                ? ((!(b === 16n)) ? ((!(b === 17n)) ? (al_truthy(disjA) ? disjA : disjB) : null) : null)
                : null
            )
            : null
        )
        : null
    );
    if ((!al_truthy(okBase))) {
      return null;
    } else if (((r0 === 16n) &&
      (r2 === 16n) &&
      al_equal(nth(1n, i1), 16n) &&
      (!(lb === 17n)) &&
      pairp(tail_2) &&
      al_truthy(xaBeA64PeepGprDeadInP(tail_2, 17n, 24n)) &&
      al_truthy(xaBeA64PeepGprDeadInP(tail_2, 16n, 24n)))) {
      const i1n = cons(head(i1), cons(17n, tail(tail(i1))));
      const rlo = (al_truthy(fwd) ? 16n : 17n);
      const rhi = (al_truthy(fwd) ? 17n : 16n);
      return cons(tail_2, [i1n, [sym("stp-off"), rlo, rhi, b, q]]);
    } else if (((!(r0 === r2)) && (r2 < 29n) && (!(r2 === b)) && al_equal(nth(1n, i1), r2))) {
      const rlo = (al_truthy(fwd) ? r0 : r2);
      const rhi = (al_truthy(fwd) ? r2 : r0);
      return cons(tail_2, [i1, [sym("stp-off"), rlo, rhi, b, q]]);
    } else {
      return null;
    }
  }
}

/** Run lightweight adjacent + safe-slot gap-1 `ldp`/`stp` pairing after `post-peep` rules. */
export function xaBeA64PpRePair(xs: unknown, fpOnly: unknown, safeMin: unknown): unknown {
  return xaBeA64PpRePairLoop(xs, fpOnly, safeMin, null);
}

/** True when opcode `op` is a pure single-GPR-def whose operand 1 can be retargeted to an immediately following `mov-rr`. */
// local
function xaBeA64PpRetgtOkOpP(op: unknown): unknown {
  switch (op) {
    case sym("movz"):
    case sym("movn"):
    case sym("add-i"):
    case sym("add-i12"):
    case sym("sub-i"):
    case sym("sub-i12"):
    case sym("add-r"):
    case sym("sub-r"):
    case sym("add-r-lsl"):
    case sym("add-r-lsr"):
    case sym("add-r-asr"):
    case sym("sub-r-lsl"):
    case sym("sub-r-lsr"):
    case sym("sub-r-asr"):
    case sym("and-r"):
    case sym("bic-r"):
    case sym("orr-r"):
    case sym("eor-r"):
    case sym("orn-r"):
    case sym("and-r-lsl"):
    case sym("and-r-lsr"):
    case sym("and-r-asr"):
    case sym("orr-r-lsl"):
    case sym("orr-r-lsr"):
    case sym("orr-r-asr"):
    case sym("eor-r-lsl"):
    case sym("eor-r-lsr"):
    case sym("eor-r-asr"):
    case sym("mul"):
    case sym("smulh"):
    case sym("umulh"):
    case sym("sdiv"):
    case sym("udiv"):
    case sym("udiv32"):
    case sym("madd"):
    case sym("msub"):
    case sym("and-bm"):
    case sym("and-bm0"):
    case sym("orr-bm"):
    case sym("orr-bm0"):
    case sym("eor-bm"):
    case sym("eor-bm0"):
    case sym("lslv"):
    case sym("lsrv"):
    case sym("asrv"):
    case sym("rorv"):
    case sym("rorv32"):
    case sym("ror-i32"):
    case sym("ror-i64"):
    case sym("ubfm"):
    case sym("sbfm"):
    case sym("rbit"):
    case sym("clz"):
    case sym("rev"):
    case sym("rev32"):
    case sym("neg-r"):
    case sym("mvn-r"):
    case sym("cset"):
    case sym("csel"):
    case sym("csinc"):
    case sym("csinv"):
    case sym("csneg"):
    case sym("adr-lbl"):
    case sym("adr-lbl-add"):
    case sym("fmov-xd"):
    case sym("fmov-xs"):
    case sym("fcvtzs-xd"):
    case sym("v-umov-b"):
    case sym("v-umov-h"):
    case sym("v-umov-s"):
    case sym("v-umov-d"):
    case sym("v-smov-b"):
    case sym("v-smov-h"):
    case sym("v-smov-s"):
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
}

/** Fold `(orr-bm/orr-bm0 r 31 immr imms)` + `(and-r/orr-r/eor-r/tst-r ...)` using `r` into 1-insn `*-bm`/`*-bm0`. */
// local
function xaBeA64PpFoldBm(ins: unknown, i1: unknown, tail_2: unknown, lblM: unknown, linM: unknown, callUseM: unknown, singleRetP: unknown, rawMvP: unknown): unknown {
  const op = head(ins);
  const r = nth(1n, ins);
  const immr = nth(3n, ins);
  const imms = nth(4n, ins);
  const bm0 = al_eq(op, sym("orr-bm0"));
  const op1 = head(i1);
  if (((al_eq(op1, sym("and-r")) || al_eq(op1, sym("orr-r")) || al_eq(op1, sym("eor-r"))) &&
    (nth(1n, i1) < 31n) &&
    (nth(2n, i1) < 31n) &&
    (nth(3n, i1) < 31n))) {
    const d = nth(1n, i1);
    const a = nth(2n, i1);
    const b = nth(3n, i1);
    const other = (((b === r) && (!(a === r))) ? a : (((a === r) && (!(b === r))) ? b : -1n));
    if (((other >= 0n) &&
      ((d === r) ||
        al_truthy(xaBeA64PpDeadAfterP(r, tail_2, lblM, linM, callUseM, singleRetP, singleRetP, rawMvP, 32n))))) {
      const nop = (() => {
        switch (op1) {
          case sym("and-r"):
          {
            if (al_truthy(bm0)) {
              return sym("and-bm0");
            } else {
              return sym("and-bm");
            }
          }
          case sym("orr-r"):
          {
            if (al_truthy(bm0)) {
              return sym("orr-bm0");
            } else {
              return sym("orr-bm");
            }
          }
          default:
          {
            if (al_truthy(bm0)) {
              return sym("eor-bm0");
            } else {
              return sym("eor-bm");
            }
          }
        }
      })();
      return cons([nop, d, other, immr, imms], tail_2);
    } else {
      return null;
    }
  } else if ((al_eq(op1, sym("tst-r")) && (nth(1n, i1) < 31n) && (nth(2n, i1) < 31n))) {
    const a = nth(1n, i1);
    const b = nth(2n, i1);
    const other = (((b === r) && (!(a === r))) ? a : (((a === r) && (!(b === r))) ? b : -1n));
    if (((other >= 0n) &&
      al_truthy(xaBeA64PpDeadAfterP(r, tail_2, lblM, linM, callUseM, singleRetP, singleRetP, rawMvP, 32n)))) {
      return cons([(al_truthy(bm0) ? sym("tst-bm0") : sym("tst-bm")), other, immr, imms], tail_2);
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Fold CFG-dead `ubfm`/`sbfm` shift + ALU/cmp/tst/`and-bm`/`sbfm` or 3-insn `lsr+lsl+orr` -> `ror-i64`. */
// local
function xaBeA64PpFoldShift(ins: unknown, i1: unknown, tail_2: unknown, lblM: unknown, linM: unknown, callUseM: unknown, singleRetP: unknown, rawMvP: unknown): unknown {
  const d = nth(1n, ins);
  const rn = nth(2n, ins);
  const op1 = head(i1);
  const sk = xaBeA64PeepShiftKind(ins);
  if (((sk === null) || (!(rn < 31n)) || (!(d < 31n)))) {
    return null;
  } else if ((al_eq(head(ins), sym("ubfm")) &&
    al_eq(op1, sym("ubfm")) &&
    pairp(tail_2) &&
    al_eq(head(head(tail_2)), sym("orr-r")) &&
    (nth(2n, i1) === rn) &&
    (!(d === rn)) &&
    (!(nth(1n, i1) === rn)) &&
    (!(d === nth(1n, i1))))) {
    const t2 = nth(1n, i1);
    const i2 = head(tail_2);
    const tail2 = tail(tail_2);
    const dst = nth(1n, i2);
    const a = nth(2n, i2);
    const b = nth(3n, i2);
    const s = (((nth(4n, ins) === 63n) &&
      (nth(3n, ins) > 0n) &&
      (nth(3n, i1) === nth(3n, ins)) &&
      (nth(4n, i1) === al_wrap((nth(3n, ins) - 1n)))) ? nth(3n, ins) : (((nth(4n, i1) === 63n) &&
      (nth(3n, i1) > 0n) &&
      (nth(3n, ins) === nth(3n, i1)) &&
      (nth(4n, ins) === al_wrap((nth(3n, i1) - 1n)))) ? nth(3n, i1) : 0n));
    if (((s > 0n) &&
      (dst < 31n) &&
      (((a === d) && (b === t2)) || ((a === t2) && (b === d))) &&
      ((dst === d) ||
        al_truthy(xaBeA64PpDeadAfterP(d, tail2, lblM, linM, callUseM, singleRetP, singleRetP, rawMvP, 32n))) &&
      ((dst === t2) ||
        al_truthy(xaBeA64PpDeadAfterP(t2, tail2, lblM, linM, callUseM, singleRetP, singleRetP, rawMvP, 32n))))) {
      return cons([sym("ror-i64"), dst, rn, s], tail2);
    } else {
      return null;
    }
  } else if (((al_eq(head(sk), sym("lsr")) || al_eq(head(sk), sym("asr"))) &&
    al_eq(op1, sym("and-bm")) &&
    al_equal(nth(2n, i1), d) &&
    al_equal(nth(3n, i1), 0n) &&
    (al_wrap((tail(sk) + nth(4n, i1))) <= 63n) &&
    (nth(1n, i1) < 31n) &&
    (al_equal(nth(1n, i1), d) ||
      al_truthy(xaBeA64PpDeadAfterP(d, tail_2, lblM, linM, callUseM, singleRetP, singleRetP, rawMvP, 32n))))) {
    return cons([sym("ubfm"), nth(1n, i1), rn, tail(sk), al_wrap((tail(sk) + nth(4n, i1)))], tail_2);
  } else if ((al_eq(head(sk), sym("asr")) &&
    al_eq(op1, sym("sbfm")) &&
    al_equal(nth(2n, i1), d) &&
    al_equal(nth(3n, i1), 0n) &&
    (al_wrap((tail(sk) + nth(4n, i1))) <= 63n) &&
    (nth(1n, i1) < 31n) &&
    (al_equal(nth(1n, i1), d) ||
      al_truthy(xaBeA64PpDeadAfterP(d, tail_2, lblM, linM, callUseM, singleRetP, singleRetP, rawMvP, 32n))))) {
    return cons([sym("sbfm"), nth(1n, i1), rn, tail(sk), al_wrap((tail(sk) + nth(4n, i1)))], tail_2);
  } else if ((al_eq(op1, sym("cmp-r")) &&
    al_equal(nth(2n, i1), d) &&
    (!(al_equal(nth(1n, i1), d))) &&
    (nth(1n, i1) < 31n) &&
    al_truthy(xaBeA64PpDeadAfterP(d, tail_2, lblM, linM, callUseM, singleRetP, singleRetP, rawMvP, 32n)))) {
    return cons(
      [
        (() => {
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
        })(),
        nth(1n, i1),
        rn,
        tail(sk)
      ],
      tail_2
    );
  } else if ((al_eq(op1, sym("tst-r")) &&
    al_truthy(xaBeA64PpDeadAfterP(d, tail_2, lblM, linM, callUseM, singleRetP, singleRetP, rawMvP, 32n)))) {
    const a = nth(1n, i1);
    const b = nth(2n, i1);
    const top = (() => {
      switch (head(sk)) {
        case sym("lsl"):
        {
          return sym("tst-r-lsl");
        }
        case sym("lsr"):
        {
          return sym("tst-r-lsr");
        }
        default:
        {
          return sym("tst-r-asr");
        }
      }
    })();
    if ((al_equal(b, d) && (!(al_equal(a, d))) && (a < 31n))) {
      return cons([top, a, rn, tail(sk)], tail_2);
    } else if ((al_equal(a, d) && (!(al_equal(b, d))) && (b < 31n))) {
      return cons([top, b, rn, tail(sk)], tail_2);
    } else {
      return null;
    }
  } else {
    const mop = xaBeA64PeepShOp(op1, head(sk));
    if (((mop === null) ||
      (!(nth(1n, i1) < 31n)) ||
      (!(al_equal(nth(1n, i1), d) ||
        al_truthy(xaBeA64PpDeadAfterP(d, tail_2, lblM, linM, callUseM, singleRetP, singleRetP, rawMvP, 32n)))))) {
      return null;
    } else {
      const dst = nth(1n, i1);
      const a = nth(2n, i1);
      const b = nth(3n, i1);
      if ((al_equal(b, d) && (!(al_equal(a, d))) && (a < 31n))) {
        return cons([mop, dst, a, rn, tail(sk)], tail_2);
      } else if (((!(al_eq(op1, sym("sub-r")))) && al_equal(a, d) && (!(al_equal(b, d))) && (b < 31n))) {
        return cons([mop, dst, b, rn, tail(sk)], tail_2);
      } else {
        return null;
      }
    }
  }
}

/** True when `ins` is a pure non-flag-touching op safe to cross for `cset r cc; <1..3 ops>; cmp-i r 0; csel`. */
// local
function xaBeA64PpNoflagMidP(ins: unknown, r: unknown): unknown {
  const op = head(ins);
  return (
    al_truthy((() => {
      switch (op) {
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
        case sym("movz"):
        case sym("movn"):
        case sym("movk"):
        case sym("mov-rr"):
        case sym("orr-bm"):
        case sym("orr-bm0"):
        case sym("and-bm"):
        case sym("and-bm0"):
        case sym("eor-bm"):
        case sym("eor-bm0"):
        case sym("add-i"):
        case sym("sub-i"):
        case sym("add-i12"):
        case sym("sub-i12"):
        case sym("add-r"):
        case sym("sub-r"):
        case sym("ubfm"):
        case sym("sbfm"):
        case sym("neg-r"):
        case sym("mvn-r"):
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
        const ud = xaBeA64PeepLiveUd(ins, 0n, 0n, null);
        const rb = al_wrap((1n << (r & 63n)));
        return (
          al_bool(((ud & rb) === 0n)) &&
          (
            al_bool((((ud >> 29n) & rb) === 0n)) &&
            al_bool((!(al_eq(op, sym("movk")) && al_equal(nth(1n, ins), r))))
          )
        );
      })()
      : null
  );
}

/** Scan across 1..3 flag-preserving ops after `(cset r cc)` for `(cmp-i r 0); (csel dst a b ne/eq)`, returning `(out-xs . tail)` or nil. */
// local
function xaBeA64PpFoldCsetGap(r: unknown, cc: unknown, xs: unknown, mids: unknown, rem: bigint, lblM: unknown, linM: unknown, flagM: unknown, callUseM: unknown, singleRetP: unknown, rawMvP: unknown): unknown {
  if (((xs === null) || (tail(xs) === null))) {
    return null;
  } else {
    const i0 = head(xs);
    const i1 = head(tail(xs));
    const tail_2 = tail(tail(xs));
    if ((pairp(mids) &&
      al_eq(head(i0), sym("cmp-i")) &&
      al_equal(nth(1n, i0), r) &&
      al_equal(nth(2n, i0), 0n) &&
      al_eq(head(i1), sym("csel")) &&
      (!(al_equal(nth(2n, i1), r))) &&
      (!(al_equal(nth(3n, i1), r))) &&
      (al_equal(nth(4n, i1), "ne") || al_equal(nth(4n, i1), "eq") || al_equal(nth(4n, i1), "e")) &&
      (al_equal(nth(1n, i1), r) ||
        al_truthy(xaBeA64PpDeadAfterP(r, tail_2, lblM, linM, callUseM, singleRetP, singleRetP, rawMvP, 32n))) &&
      (!(flagM === null)) &&
      al_truthy(xaBeA64PeepFlagsDeadNextP(tail_2, flagM, 16n)))) {
      const eff = (al_equal(nth(4n, i1), "ne") ? cc : xaBeA64InvertCc(cc));
      return cons(
        xaAppendFast(reverse(mids), [[sym("csel"), nth(1n, i1), nth(2n, i1), nth(3n, i1), eff]]),
        tail_2
      );
    } else if (((rem > 0n) && al_truthy(xaBeA64PpNoflagMidP(i0, r)))) {
      return xaBeA64PpFoldCsetGap(r, cc, tail(xs), cons(i0, mids), al_wrap((rem - 1n)), lblM, linM, flagM, callUseM, singleRetP, rawMvP);
    } else {
      return null;
    }
  }
}

/** Public entry to `xa-be-a64-pp-fold-shift` for gap-1 shift fusion in `xa_be_a64_media_leaf.aln`. */
export function xaBeA64PpFoldShiftPub(ins: unknown, i1: unknown, tail_2: unknown, lblM: unknown, linM: unknown, callUseM: unknown, singleRetP: unknown, rawMvP: unknown): unknown {
  return xaBeA64PpFoldShift(ins, i1, tail_2, lblM, linM, callUseM, singleRetP, rawMvP);
}

/** Fold `(mov-rr r s)` into immediately following register-offset load/store `(ldr/str-r* rt rn rm sbit)`. */
// local
function xaBeA64PpFoldMovLdrx(r: unknown, s: unknown, i1: unknown, tail_2: unknown, lblM: unknown, linM: unknown, callUseM: unknown, singleRetP: unknown, rawMvP: unknown): unknown {
  return xaBeA64PpFoldMovMemrx(r, s, i1, tail_2, lblM, linM, callUseM, singleRetP, rawMvP);
}

/** CFG-liveness post-peephole extension: bitmask fold, shift-ALU/ubfx/sbfx/ror, mul->madd/msub, tst->tbz/tbnz, mov retarget/ldrx. */
export function xaBeA64PpExtRule(ins: unknown, r1: unknown, lblM: unknown, linM: unknown, flagM: unknown, callUseM: unknown, singleRetP: unknown, rawMvP: unknown): unknown {
  if ((r1 === null)) {
    return null;
  } else {
    const op = head(ins);
    const i1 = head(r1);
    const tail_2 = tail(r1);
    if (((al_eq(op, sym("orr-bm")) || al_eq(op, sym("orr-bm0"))) &&
      al_equal(nth(2n, ins), 31n) &&
      (nth(1n, ins) < 31n) &&
      (!(xaBeA64PpFoldBm(ins, i1, tail_2, lblM, linM, callUseM, singleRetP, rawMvP) === null)))) {
      return xaBeA64PpFoldBm(ins, i1, tail_2, lblM, linM, callUseM, singleRetP, rawMvP);
    } else if (((al_eq(op, sym("ubfm")) || al_eq(op, sym("sbfm"))) &&
      (!(xaBeA64PpFoldShift(ins, i1, tail_2, lblM, linM, callUseM, singleRetP, rawMvP) === null)))) {
      return xaBeA64PpFoldShift(ins, i1, tail_2, lblM, linM, callUseM, singleRetP, rawMvP);
    } else if ((al_eq(op, sym("mul")) &&
      (al_eq(head(i1), sym("add-r")) || al_eq(head(i1), sym("sub-r"))) &&
      (nth(1n, ins) < 31n) &&
      (nth(2n, ins) < 31n) &&
      (nth(3n, ins) < 31n) &&
      (nth(1n, i1) < 31n) &&
      (nth(2n, i1) < 31n) &&
      (nth(3n, i1) < 31n) &&
      (al_equal(nth(1n, i1), nth(1n, ins)) ||
        al_truthy(xaBeA64PpDeadAfterP(nth(1n, ins), tail_2, lblM, linM, callUseM, singleRetP, singleRetP, rawMvP, 32n))))) {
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
    } else if ((al_eq(op, sym("tst-bm")) &&
      al_equal(nth(3n, ins), 0n) &&
      (nth(1n, ins) < 31n) &&
      al_eq(head(i1), sym("bcond")) &&
      (al_equal(nth(1n, i1), "eq") || al_equal(nth(1n, i1), "e") || al_equal(nth(1n, i1), "ne")) &&
      (!(flagM === null)) &&
      al_truthy(xaBeA64PeepFlagsDeadBothP(tail_2, nth(2n, i1), flagM)))) {
      const bit = (al_wrap((64n - nth(2n, ins))) & 63n);
      return cons(
        [(al_equal(nth(1n, i1), "ne") ? sym("tbnz") : sym("tbz")), nth(1n, ins), bit, nth(2n, i1)],
        tail_2
      );
    } else if ((al_eq(head(i1), sym("mov-rr")) &&
      al_truthy(xaBeA64PpRetgtOkOpP(op)) &&
      (nth(1n, ins) < 29n) &&
      (nth(1n, i1) < 29n) &&
      (nth(2n, i1) === nth(1n, ins)) &&
      (!(nth(1n, i1) === nth(1n, ins))) &&
      al_truthy(xaBeA64PpDeadAfterP(nth(1n, ins), tail_2, lblM, linM, callUseM, singleRetP, singleRetP, rawMvP, 32n)))) {
      return cons(cons(op, cons(nth(1n, i1), tail(tail(ins)))), tail_2);
    } else if ((al_eq(op, sym("mov-rr")) &&
      (nth(1n, ins) < 29n) &&
      (nth(2n, ins) < 29n) &&
      (!(nth(1n, ins) === nth(2n, ins))) &&
      (!(xaBeA64PpFoldMovLdrx(nth(1n, ins), nth(2n, ins), i1, tail_2, lblM, linM, callUseM, singleRetP, rawMvP) === null)))) {
      return xaBeA64PpFoldMovLdrx(nth(1n, ins), nth(2n, ins), i1, tail_2, lblM, linM, callUseM, singleRetP, rawMvP);
    } else {
      return xaBeA64PpExtRuleW2(ins, i1, tail_2, lblM, linM, callUseM, singleRetP, rawMvP);
    }
  }
}

/** Try non-adjacent `cset r cc; <1..3 non-flag ops>; cmp-i r 0; csel` fold, returning `(out-xs . tail)` or nil. */
export function xaBeA64PpTryCsetGap(ins: unknown, r1: unknown, lblM: unknown, linM: unknown, flagM: unknown, callUseM: unknown, singleRetP: unknown, rawMvP: unknown): unknown {
  if ((al_eq(head(ins), sym("cset")) && (nth(1n, ins) < 29n) && (xaBeA64CcCode(nth(2n, ins)) < 14n))) {
    return xaBeA64PpFoldCsetGap(nth(1n, ins), nth(2n, ins), r1, null, 3n, lblM, linM, flagM, callUseM, singleRetP, rawMvP);
  } else {
    return null;
  }
}

/** Remove every entry `(k -> expr)` in `vm` where `k` or `expr`'s source reg is overwritten by bitmask `dm`. */
// local
function xaBeA64VcseKill(ks: unknown, dm: unknown, vm: unknown): unknown {
  if ((ks === null)) {
    return vm;
  } else {
    const k = head(ks);
    const e = (vm.get(k) ?? null);
    const hit = (
      (!((dm & al_wrap((1n << (k & 63n)))) === 0n))
        ? true
        : (
          pairp(e)
            ? (() => {
              const t0 = head(e);
              return (
                (
                  al_eq(t0, sym("add-i")) ||
                  (al_eq(t0, sym("sub-i")) || (al_eq(t0, sym("sbfm")) || al_eq(t0, sym("ubfm"))))
                ) &&
                al_bool((!((dm & al_wrap((1n << (nth(1n, e) & 63n)))) === 0n)))
              );
            })()
            : null
        )
    );
    return xaBeA64VcseKill(tail(ks), dm, (al_truthy(hit) ? mapDel(vm, k) : vm));
  }
}

/** Extract trackable pure value-number expression `(tag ...)` for GPR def `ins`, or nil. */
// local
function xaBeA64VcseExpr(ins: unknown): unknown {
  const op = head(ins);
  switch (op) {
    case sym("add-i"):
    case sym("sub-i"):
    {
      if (((nth(1n, ins) < 29n) && (nth(2n, ins) < 29n) && (!(nth(1n, ins) === nth(2n, ins))))) {
        return [op, nth(2n, ins), nth(3n, ins)];
      } else {
        return null;
      }
    }
    case sym("movz"):
    case sym("movn"):
    {
      if ((nth(1n, ins) < 29n)) {
        return [op, nth(2n, ins), nth(3n, ins)];
      } else {
        return null;
      }
    }
    case sym("orr-bm"):
    case sym("orr-bm0"):
    {
      if (((nth(1n, ins) < 29n) && al_equal(nth(2n, ins), 31n))) {
        return [op, nth(3n, ins), nth(4n, ins)];
      } else {
        return null;
      }
    }
    case sym("sbfm"):
    case sym("ubfm"):
    {
      if (((nth(1n, ins) < 29n) && (nth(2n, ins) < 29n) && (!(nth(1n, ins) === nth(2n, ins))))) {
        return [op, nth(2n, ins), nth(3n, ins), nth(4n, ins)];
      } else {
        return null;
      }
    }
    default:
    {
      return null;
    }
  }
}

/** Fold `and-r`/`orr-r`/`eor-r`/`tst-r` when one operand is tracked in `vm` as an `orr-bm`/`orr-bm0` bitmask constant. */
// local
function xaBeA64VcseBmFold(ins: unknown, vm: unknown): unknown {
  const op = head(ins);
  if (((al_eq(op, sym("and-r")) || al_eq(op, sym("orr-r")) || al_eq(op, sym("eor-r"))) &&
    (nth(1n, ins) < 31n) &&
    (nth(2n, ins) < 31n) &&
    (nth(3n, ins) < 31n))) {
    const d = nth(1n, ins);
    const a = nth(2n, ins);
    const b = nth(3n, ins);
    const eb = (vm.has(b) ? (vm.get(b) ?? null) : null);
    const ea = (
      (((eb === null) || (!(al_eq(head(eb), sym("orr-bm")) || al_eq(head(eb), sym("orr-bm0"))))) &&
        vm.has(a))
        ? (vm.get(a) ?? null)
        : null
    );
    const useB = (
      pairp(eb) &&
      ((al_eq(head(eb), sym("orr-bm")) || al_eq(head(eb), sym("orr-bm0"))) && al_bool((!(a === b))))
    );
    const useA = (
      al_bool((!al_truthy(useB))) &&
      (
        pairp(ea) &&
        ((al_eq(head(ea), sym("orr-bm")) || al_eq(head(ea), sym("orr-bm0"))) && al_bool((!(a === b))))
      )
    );
    if (al_truthy(useB)) {
      const bm0 = al_eq(head(eb), sym("orr-bm0"));
      return [
        (() => {
          switch (op) {
            case sym("and-r"):
            {
              if (al_truthy(bm0)) {
                return sym("and-bm0");
              } else {
                return sym("and-bm");
              }
            }
            case sym("orr-r"):
            {
              if (al_truthy(bm0)) {
                return sym("orr-bm0");
              } else {
                return sym("orr-bm");
              }
            }
            default:
            {
              if (al_truthy(bm0)) {
                return sym("eor-bm0");
              } else {
                return sym("eor-bm");
              }
            }
          }
        })(),
        d,
        a,
        nth(1n, eb),
        nth(2n, eb)
      ];
    } else if (al_truthy(useA)) {
      const bm0 = al_eq(head(ea), sym("orr-bm0"));
      return [
        (() => {
          switch (op) {
            case sym("and-r"):
            {
              if (al_truthy(bm0)) {
                return sym("and-bm0");
              } else {
                return sym("and-bm");
              }
            }
            case sym("orr-r"):
            {
              if (al_truthy(bm0)) {
                return sym("orr-bm0");
              } else {
                return sym("orr-bm");
              }
            }
            default:
            {
              if (al_truthy(bm0)) {
                return sym("eor-bm0");
              } else {
                return sym("eor-bm");
              }
            }
          }
        })(),
        d,
        b,
        nth(1n, ea),
        nth(2n, ea)
      ];
    } else {
      return null;
    }
  } else if ((al_eq(op, sym("tst-r")) && (nth(1n, ins) < 31n) && (nth(2n, ins) < 31n))) {
    const a = nth(1n, ins);
    const b = nth(2n, ins);
    const eb = (vm.has(b) ? (vm.get(b) ?? null) : null);
    const ea = (
      (((eb === null) || (!(al_eq(head(eb), sym("orr-bm")) || al_eq(head(eb), sym("orr-bm0"))))) &&
        vm.has(a))
        ? (vm.get(a) ?? null)
        : null
    );
    if ((pairp(eb) &&
      (al_eq(head(eb), sym("orr-bm")) || al_eq(head(eb), sym("orr-bm0"))) &&
      (!(a === b)))) {
      return [(al_eq(head(eb), sym("orr-bm0")) ? sym("tst-bm0") : sym("tst-bm")), a, nth(1n, eb), nth(2n, eb)];
    } else if ((pairp(ea) &&
      (al_eq(head(ea), sym("orr-bm")) || al_eq(head(ea), sym("orr-bm0"))) &&
      (!(a === b)))) {
      return [(al_eq(head(ea), sym("orr-bm0")) ? sym("tst-bm0") : sym("tst-bm")), b, nth(1n, ea), nth(2n, ea)];
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Intersect two available-expression maps (`'top` is the lattice identity element). */
// local
function xaBeA64AcseMeetKeys(ks: unknown, m1: unknown, m2: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return acc;
  } else {
    const k = head(ks);
    const v = (m1.get(k) ?? null);
    return xaBeA64AcseMeetKeys(tail(ks), m1, m2, ((m2.has(k) && al_equal((m2.get(k) ?? null), v)) ? mapPut(acc, k, v) : acc));
  }
}

/** Lattice meet `m1 ^ m2` for forward available-expression dataflow. */
// local
function xaBeA64AcseMeet(m1: unknown, m2: unknown): unknown {
  if (al_eq(m1, sym("top"))) {
    return m2;
  } else if (al_eq(m2, sym("top"))) {
    return m1;
  } else if (((al_len(m1) === 0n) || (al_len(m2) === 0n))) {
    return new Map();
  } else {
    return xaBeA64AcseMeetKeys(mapKeys(m1), m1, m2, new Map());
  }
}

/** True when two available-expression maps have identical key/value bindings. */
// local
function xaBeA64AcseEqKeys(ks: unknown, m1: unknown, m2: unknown): unknown {
  if ((ks === null)) {
    return true;
  } else if ((m2.has(head(ks)) && al_equal((m1.get(head(ks)) ?? null), (m2.get(head(ks)) ?? null)))) {
    return xaBeA64AcseEqKeys(tail(ks), m1, m2);
  } else {
    return null;
  }
}

/** Compare two available-expression states (`'top` or map) for fixpoint convergence. */
// local
function xaBeA64AcseStateEqP(a: unknown, b: unknown): unknown {
  if (al_eq(a, b)) {
    return true;
  } else if ((al_eq(a, sym("top")) || al_eq(b, sym("top")))) {
    return null;
  } else if ((!(al_len(a) === al_len(b)))) {
    return null;
  } else {
    return xaBeA64AcseEqKeys(mapKeys(a), a, b);
  }
}

/** Split AArch64 IR list `xs` into basic blocks `(vec-of (list insns-list succ-lbls ft-p))` + `lbl -> bid` map, or nil if `br`. */
// local
function xaBeA64AcseSplit(xs: unknown, bid: bigint, curRev: unknown, lblM: unknown, blksRev: unknown): unknown {
  if ((xs === null)) {
    const all = (pairp(curRev) ? cons([reverse(curRev), null, null], blksRev) : blksRev);
    return cons(xaAirListToVec(reverse(all)), lblM);
  } else {
    const ins = head(xs);
    const op = head(ins);
    const r1 = tail(xs);
    if (al_eq(op, sym("br"))) {
      return null;
    } else if (al_eq(op, sym("lbl"))) {
      if ((curRev === null)) {
        return xaBeA64AcseSplit(r1, bid, [ins], mapPut(lblM, head(tail(ins)), bid), blksRev);
      } else {
        const nb = al_wrap((bid + 1n));
        return xaBeA64AcseSplit(r1, nb, [ins], mapPut(lblM, head(tail(ins)), nb), cons([reverse(curRev), null, true], blksRev));
      }
    } else if ((al_eq(op, sym("b")) || al_eq(op, sym("b-far")))) {
      return xaBeA64AcseSplit(r1, al_wrap((bid + 1n)), null, lblM, cons([reverse(cons(ins, curRev)), [head(tail(ins))], null], blksRev));
    } else if ((al_eq(op, sym("ret")) || al_eq(op, sym("brk")))) {
      return xaBeA64AcseSplit(r1, al_wrap((bid + 1n)), null, lblM, cons([reverse(cons(ins, curRev)), null, null], blksRev));
    } else if (al_truthy((() => {
      const tgt = xaBeA64LhJmpTgt(ins);
      return al_bool((!(tgt === null)));
    })())) {
      return xaBeA64AcseSplit(r1, al_wrap((bid + 1n)), null, lblM, cons([reverse(cons(ins, curRev)), [xaBeA64LhJmpTgt(ins)], true], blksRev));
    } else {
      return xaBeA64AcseSplit(r1, bid, cons(ins, curRev), lblM, blksRev);
    }
  }
}

/** Transfer one basic block's instruction list `insns` through available-expression map `vm`, returning `out-vm`. */
// local
function xaBeA64AcseXfer(insns: unknown, vm: unknown): unknown {
  if ((insns === null)) {
    return vm;
  } else {
    const ins = head(insns);
    const op = head(ins);
    const r1 = tail(insns);
    if ((al_eq(op, sym("bl")) || al_eq(op, sym("blr")) || al_eq(op, sym("svc")))) {
      return xaBeA64AcseXfer(r1, new Map());
    } else if (al_truthy((() => {
      const e = xaBeA64VcseExpr(ins);
      return al_bool((!(e === null)));
    })())) {
      const e = xaBeA64VcseExpr(ins);
      const d = nth(1n, ins);
      if ((vm.has(d) && al_equal((vm.get(d) ?? null), e))) {
        return xaBeA64AcseXfer(r1, vm);
      } else {
        return xaBeA64AcseXfer(r1, mapPut(xaBeA64VcseKill(mapKeys(vm), al_wrap((1n << (d & 63n))), vm), d, e));
      }
    } else {
      const ud = xaBeA64PeepLiveUd(ins, 0n, 0n, null);
      const dm0 = (ud >> 29n);
      const dm = (
        (al_eq(op, sym("movk")) && (nth(1n, ins) < 29n))
          ? (dm0 | al_wrap((1n << (nth(1n, ins) & 63n))))
          : dm0
      );
      const vm1 = ((ud === 536870911n) ? new Map() : ((dm === 0n) ? vm : xaBeA64VcseKill(mapKeys(vm), dm, vm)));
      return xaBeA64AcseXfer(r1, vm1);
    }
  }
}

/** Propagate `out-vm` across a basic-block boundary into `tbid`, stripping `x16`/`x17` (AArch64 veneer/A-CSP discipline). */
// local
function xaBeA64AcsePropEdge(tbid: bigint, nb: bigint, outVm: unknown, inM: unknown, chg: unknown): unknown {
  if (((tbid < 0n) || (tbid >= nb))) {
    return cons(chg, inM);
  } else {
    const safeVm = ((al_len(outVm) === 0n) ? outVm : xaBeA64VcseKill(mapKeys(outVm), 196608n, outVm));
    const old = (inM.has(tbid) ? (inM.get(tbid) ?? null) : sym("top"));
    const nw = xaBeA64AcseMeet(old, safeVm);
    if (al_truthy(xaBeA64AcseStateEqP(old, nw))) {
      return cons(chg, inM);
    } else {
      return cons(true, mapPut(inM, tbid, nw));
    }
  }
}

/** One forward sweep of Kildall available-expression dataflow over `bvec[0..nb)`. */
// local
function xaBeA64AcseSweep(bvec: unknown, i: bigint, nb: bigint, lblM: unknown, inM: unknown, chg: unknown): unknown {
  if ((i >= nb)) {
    return cons(chg, inM);
  } else {
    const st = (inM.has(i) ? (inM.get(i) ?? null) : sym("top"));
    if (al_eq(st, sym("top"))) {
      return xaBeA64AcseSweep(bvec, al_wrap((i + 1n)), nb, lblM, inM, chg);
    } else {
      const blk = al_vec_ref(bvec, i);
      const outVm = xaBeA64AcseXfer(nth(0n, blk), st);
      const succs = nth(1n, blk);
      const ftP = nth(2n, blk);
      const r1 = (
        (pairp(succs) && lblM.has(head(succs)))
          ? xaBeA64AcsePropEdge((lblM.get(head(succs)) ?? null), nb, outVm, inM, chg)
          : cons(chg, inM)
      );
      const r2 = (al_truthy(ftP) ? xaBeA64AcsePropEdge(al_wrap((i + 1n)), nb, outVm, tail(r1), head(r1)) : r1);
      return xaBeA64AcseSweep(bvec, al_wrap((i + 1n)), nb, lblM, tail(r2), head(r2));
    }
  }
}

/** Iterate available-expression dataflow to exact fixpoint (`<= rem` sweeps), returning `in-m` or nil if unconverged. */
// local
function xaBeA64AcseSolve(bvec: unknown, nb: bigint, lblM: unknown, inM: unknown, rem: bigint): unknown {
  if ((rem <= 0n)) {
    return null;
  } else {
    const r = xaBeA64AcseSweep(bvec, 0n, nb, lblM, inM, null);
    if ((!al_truthy(head(r)))) {
      return tail(r);
    } else {
      return xaBeA64AcseSolve(bvec, nb, lblM, tail(r), al_wrap((rem - 1n)));
    }
  }
}

/** Rewrite one basic block using converged entry available-expression map `vm`, appending reversed output onto `acc`. */
// local
function xaBeA64AcseRwBlk(insns: unknown, vm: unknown, acc: unknown): unknown {
  if ((insns === null)) {
    return acc;
  } else {
    const ins = head(insns);
    const op = head(ins);
    const r1 = tail(insns);
    if ((al_eq(op, sym("bl")) || al_eq(op, sym("blr")) || al_eq(op, sym("svc")))) {
      return xaBeA64AcseRwBlk(r1, new Map(), cons(ins, acc));
    } else if (al_truthy((() => {
      const e = xaBeA64VcseExpr(ins);
      return al_bool((!(e === null)));
    })())) {
      const e = xaBeA64VcseExpr(ins);
      const d = nth(1n, ins);
      if ((vm.has(d) && al_equal((vm.get(d) ?? null), e))) {
        return xaBeA64AcseRwBlk(r1, vm, acc);
      } else {
        return xaBeA64AcseRwBlk(r1, mapPut(xaBeA64VcseKill(mapKeys(vm), al_wrap((1n << (d & 63n))), vm), d, e), cons(ins, acc));
      }
    } else if (al_truthy((() => {
      const bf = xaBeA64VcseBmFold(ins, vm);
      return al_bool((!(bf === null)));
    })())) {
      const bf = xaBeA64VcseBmFold(ins, vm);
      const dm = (xaBeA64PeepLiveUd(bf, 0n, 0n, null) >> 29n);
      const vm1 = ((dm === 0n) ? vm : xaBeA64VcseKill(mapKeys(vm), dm, vm));
      return xaBeA64AcseRwBlk(r1, vm1, cons(bf, acc));
    } else {
      const ud = xaBeA64PeepLiveUd(ins, 0n, 0n, null);
      const dm0 = (ud >> 29n);
      const dm = (
        (al_eq(op, sym("movk")) && (nth(1n, ins) < 29n))
          ? (dm0 | al_wrap((1n << (nth(1n, ins) & 63n))))
          : dm0
      );
      const vm1 = ((ud === 536870911n) ? new Map() : ((dm === 0n) ? vm : xaBeA64VcseKill(mapKeys(vm), dm, vm)));
      return xaBeA64AcseRwBlk(r1, vm1, cons(ins, acc));
    }
  }
}

/** Emit rewritten IR across all blocks `bvec[0..nb)` using converged `in-m`. */
// local
function xaBeA64AcseRwAll(bvec: unknown, i: bigint, nb: bigint, inM: unknown, acc: unknown): unknown {
  if ((i >= nb)) {
    return reverse(acc);
  } else {
    const blk = al_vec_ref(bvec, i);
    const st = (inM.has(i) ? (inM.get(i) ?? null) : sym("top"));
    const vm = (al_eq(st, sym("top")) ? new Map() : st);
    return xaBeA64AcseRwAll(bvec, al_wrap((i + 1n)), nb, inM, xaBeA64AcseRwBlk(nth(0n, blk), vm, acc));
  }
}

/** Seed `in-m` with empty `(map)` for every local label whose address is taken via `adr-lbl`/`adr-lbl-add` (e.g. catch handlers). */
// local
function xaBeA64AcseSeedAdr(xs: unknown, lblM: unknown, inM: unknown): unknown {
  if ((xs === null)) {
    return inM;
  } else {
    const ins = head(xs);
    const op = head(ins);
    const in1 = (
      ((al_eq(op, sym("adr-lbl")) || al_eq(op, sym("adr-lbl-add"))) && lblM.has(nth(2n, ins)))
        ? mapPut(inM, (lblM.get(nth(2n, ins)) ?? null), new Map())
        : inM
    );
    return xaBeA64AcseSeedAdr(tail(xs), lblM, in1);
  }
}

/**
 * CFG-wide Kildall available-expression CSE (`add-i`/`sub-i`/`movz`/`orr-bm`/`sbfm`/`ubfm`) + bitmask immediate folding.
 * Eliminates redundant `add x16, base, #disp` across negative-index cold diamonds and loops, failing closed if unconverged.
 */
export function xaBeA64PpValCse(xs: unknown): unknown {
  const sp = xaBeA64AcseSplit(xs, 0n, null, new Map(), null);
  if ((sp === null)) {
    return xs;
  } else {
    const bvec = head(sp);
    const lblM = tail(sp);
    const nb = al_len(bvec);
    if (((nb === 0n) || (nb > 800n))) {
      return xs;
    } else {
      const in0 = xaBeA64AcseSeedAdr(xs, lblM, mapPut(new Map(), 0n, new Map()));
      const inM = xaBeA64AcseSolve(bvec, nb, lblM, in0, 8n);
      if ((inM === null)) {
        return xs;
      } else {
        return xaBeA64AcseRwAll(bvec, 0n, nb, inM, null);
      }
    }
  }
}

/** Collect referenced branch/address-target labels into a map, or return `nil` if indirect `br` exists. */
// local
function xaBeA64PpRefLbls(xs: unknown, m: unknown): unknown {
  if ((xs === null)) {
    return m;
  } else {
    const ins = head(xs);
    const op = head(ins);
    if (al_eq(op, sym("br"))) {
      return null;
    } else {
      const tgt = (() => {
        switch (op) {
          case sym("b"):
          case sym("b-far"):
          {
            return head(tail(ins));
          }
          case sym("adr-lbl"):
          case sym("adr-lbl-add"):
          case sym("adr-ldr-x"):
          {
            return nth(2n, ins);
          }
          case sym("adr-str-x"):
          {
            return nth(3n, ins);
          }
          default:
          {
            return xaBeA64LhJmpTgt(ins);
          }
        }
      })();
      return xaBeA64PpRefLbls(tail(xs), ((tgt === null) ? m : mapPut(m, tgt, true)));
    }
  }
}

/** Remove all `[x29, off] -> reg` entries whose mapped reg is in bitmask `def-m`. */
// local
function xaBeA64FpKillMask(ks: unknown, defM: unknown, m: unknown): unknown {
  if ((ks === null)) {
    return m;
  } else if (al_truthy((() => {
    const r = (m.get(head(ks)) ?? null);
    return (numberp(r) && al_bool((!((defM & al_wrap((1n << (r & 63n)))) === 0n))));
  })())) {
    return xaBeA64FpKillMask(tail(ks), defM, mapDel(m, head(ks)));
  } else {
    return xaBeA64FpKillMask(tail(ks), defM, m);
  }
}

/** Intra-block `[x29, off]` spill/root slot reload forwarding across conditional branches and unreferenced labels (`safe-min <= off < -8`). */
// local
function xaBeA64PpFwdFpLoop(xs: unknown, refl: unknown, safeMin: unknown, fm: unknown, acc: unknown, chg: unknown): unknown {
  if ((xs === null)) {
    if (al_truthy(chg)) {
      return reverse(acc);
    } else {
      return null;
    }
  } else {
    const ins = head(xs);
    const op = head(ins);
    const r1 = tail(xs);
    if ((al_eq(op, sym("lbl")) && (!(refl === null)) && (!refl.has(head(tail(ins)))))) {
      return xaBeA64PpFwdFpLoop(r1, refl, safeMin, fm, cons(ins, acc), chg);
    } else if ((al_eq(op, sym("lbl")) ||
      al_eq(op, sym("bl")) ||
      al_eq(op, sym("blr")) ||
      al_eq(op, sym("svc")) ||
      al_eq(op, sym("b")) ||
      al_eq(op, sym("b-far")) ||
      al_eq(op, sym("ret")) ||
      al_eq(op, sym("br")) ||
      al_eq(op, sym("brk")))) {
      return xaBeA64PpFwdFpLoop(r1, refl, safeMin, new Map(), cons(ins, acc), chg);
    } else if (((al_eq(op, sym("ldur-x")) || al_eq(op, sym("ldr-x"))) &&
      (nth(2n, ins) === 29n) &&
      (nth(3n, ins) >= safeMin) &&
      (nth(3n, ins) < -8n) &&
      (nth(1n, ins) < 29n))) {
      const rd = nth(1n, ins);
      const off = nth(3n, ins);
      const hit = (fm.has(off) ? (fm.get(off) ?? null) : -1n);
      if ((hit === rd)) {
        return xaBeA64PpFwdFpLoop(r1, refl, safeMin, fm, acc, true);
      } else if ((hit >= 0n)) {
        const fm1 = xaBeA64FpKillMask(mapKeys(fm), al_wrap((1n << (rd & 63n))), fm);
        return xaBeA64PpFwdFpLoop(r1, refl, safeMin, mapPut(fm1, off, hit), cons([sym("mov-rr"), rd, hit], acc), true);
      } else {
        const fm1 = xaBeA64FpKillMask(mapKeys(fm), al_wrap((1n << (rd & 63n))), fm);
        return xaBeA64PpFwdFpLoop(r1, refl, safeMin, (((rd === 16n) || (rd === 17n)) ? fm1 : mapPut(fm1, off, rd)), cons(ins, acc), chg);
      }
    } else if (((al_eq(op, sym("stur-x")) || al_eq(op, sym("str-x"))) && (nth(2n, ins) === 29n))) {
      const rv = nth(1n, ins);
      const off = nth(3n, ins);
      const fm1 = ((!((off & 7n) === 0n)) ? new Map() : mapDel(fm, off));
      const fm2 = (
        (((off & 7n) === 0n) &&
          (off >= safeMin) &&
          (off < -8n) &&
          (rv < 29n) &&
          (!(rv === 16n)) &&
          (!(rv === 17n)))
          ? mapPut(fm1, off, rv)
          : fm1
      );
      return xaBeA64PpFwdFpLoop(r1, refl, safeMin, fm2, cons(ins, acc), chg);
    } else if ((al_eq(op, sym("stp-off")) && (nth(3n, ins) === 29n))) {
      const rt1 = nth(1n, ins);
      const rt2 = nth(2n, ins);
      const o1 = al_wrap((nth(4n, ins) * 8n));
      const o2 = al_wrap((o1 + 8n));
      const fm1 = mapDel(mapDel(fm, o1), o2);
      const fm2 = (
        ((o1 >= safeMin) && (o1 < -8n) && (rt1 < 29n) && (!(rt1 === 16n)) && (!(rt1 === 17n)))
          ? mapPut(fm1, o1, rt1)
          : fm1
      );
      const fm3 = (
        ((o2 >= safeMin) && (o2 < -8n) && (rt2 < 29n) && (!(rt2 === 16n)) && (!(rt2 === 17n)))
          ? mapPut(fm2, o2, rt2)
          : fm2
      );
      return xaBeA64PpFwdFpLoop(r1, refl, safeMin, fm3, cons(ins, acc), chg);
    } else if ((al_eq(op, sym("ldp-off")) && (nth(3n, ins) === 29n))) {
      const rt1 = nth(1n, ins);
      const rt2 = nth(2n, ins);
      const o1 = al_wrap((nth(4n, ins) * 8n));
      const o2 = al_wrap((o1 + 8n));
      const dm = (((rt1 < 29n) ? al_wrap((1n << (rt1 & 63n))) : 0n) | ((rt2 < 29n) ? al_wrap((1n << (rt2 & 63n))) : 0n));
      const fm1 = (((rt1 === 29n) || (rt2 === 29n)) ? new Map() : xaBeA64FpKillMask(mapKeys(fm), dm, fm));
      const fm2 = (
        ((o1 >= safeMin) && (o1 < -8n) && (rt1 < 29n) && (!(rt1 === 16n)) && (!(rt1 === 17n)))
          ? mapPut(fm1, o1, rt1)
          : fm1
      );
      const fm3 = (
        ((o2 >= safeMin) && (o2 < -8n) && (rt2 < 29n) && (!(rt2 === 16n)) && (!(rt2 === 17n)))
          ? mapPut(fm2, o2, rt2)
          : fm2
      );
      return xaBeA64PpFwdFpLoop(r1, refl, safeMin, fm3, cons(ins, acc), chg);
    } else if (((al_truthy((() => {
          switch (op) {
            case sym("stur-x"):
            case sym("str-x"):
            case sym("stur-w"):
            case sym("str-w"):
            case sym("stur-h"):
            case sym("str-h"):
            case sym("stur-b"):
            case sym("str-b"):
            case sym("stur-d"):
            case sym("str-d"):
            case sym("stur-s"):
            case sym("str-s"):
            case sym("stur-q"):
            case sym("str-q"):
            case sym("str-rx"):
            case sym("str-rw"):
            case sym("str-rh"):
            case sym("str-rb"):
            case sym("str-rd"):
            case sym("str-rs"):
            case sym("str-rq"):
            case sym("stlr-x"):
            case sym("stlr-w"):
            case sym("stlr-h"):
            case sym("stlr-b"):
            {
              return true;
            }
            default:
            {
              return null;
            }
          }
        })()) &&
        ((nth(2n, ins) === 29n) || (nth(2n, ins) === 31n))) ||
      (al_truthy((() => {
          switch (op) {
            case sym("stp-off"):
            case sym("stp-d-off"):
            case sym("stp-q-off"):
            case sym("stp-pre"):
            case sym("ldp-post"):
            {
              return true;
            }
            default:
            {
              return null;
            }
          }
        })()) &&
        ((nth(3n, ins) === 29n) || (nth(3n, ins) === 31n))) ||
      al_truthy((() => {
        switch (op) {
          case sym("stlxr-x"):
          case sym("stlxr-w"):
          case sym("stlxr-h"):
          case sym("stlxr-b"):
          case sym("casal-x"):
          case sym("casal-w"):
          case sym("casal-h"):
          case sym("casal-b"):
          case sym("ldaddal-x"):
          case sym("ldaddal-w"):
          case sym("ldaddal-h"):
          case sym("ldaddal-b"):
          case sym("swpal-x"):
          case sym("swpal-w"):
          case sym("swpal-h"):
          case sym("swpal-b"):
          case sym("ldsetal-x"):
          case sym("ldsetal-w"):
          case sym("ldclral-x"):
          case sym("ldclral-w"):
          case sym("adr-str-x"):
          {
            return true;
          }
          default:
          {
            return null;
          }
        }
      })()))) {
      return xaBeA64PpFwdFpLoop(r1, refl, safeMin, new Map(), cons(ins, acc), chg);
    } else {
      const ud = xaBeA64PeepLiveUd(ins, 0n, 0n, null);
      const dm0 = (ud >> 29n);
      const dm = (
        (al_eq(op, sym("movk")) && (nth(1n, ins) < 29n))
          ? (dm0 | al_wrap((1n << (nth(1n, ins) & 63n))))
          : dm0
      );
      const fm1 = ((ud === 536870911n) ? new Map() : (((al_eq(op, sym("movk")) || al_truthy(xaBeA64PeepSingleGprDefP(op))) &&
        al_equal(nth(1n, ins), 29n)) ? new Map() : ((dm === 0n) ? fm : xaBeA64FpKillMask(mapKeys(fm), dm, fm))));
      return xaBeA64PpFwdFpLoop(r1, refl, safeMin, fm1, cons(ins, acc), chg);
    }
  }
}

/** Run intra-block `[x29, off]` frame reload forwarding when `safe-min < -8` (returns `xs` eq-identical if unchanged). */
export function xaBeA64PpFwdFpReloads(xs: unknown, safeMin: unknown): unknown {
  if ((safeMin >= -8n)) {
    return xs;
  } else {
    const r = xaBeA64PpFwdFpLoop(xs, xaBeA64PpRefLbls(xs, new Map()), safeMin, new Map(), null, null);
    if ((r === null)) {
      return xs;
    } else {
      return r;
    }
  }
}

/** True when `op` is an AArch64 register-offset load or store `(op rt rn rm sbit)`. */
export function xaBeA64LhRegoffOpP(op: unknown): unknown {
  switch (op) {
    case sym("ldr-rx"):
    case sym("ldr-rw"):
    case sym("ldrsw-rx"):
    case sym("ldr-rh"):
    case sym("ldrsh-rx"):
    case sym("ldr-rb"):
    case sym("ldrsb-rx"):
    case sym("ldr-rd"):
    case sym("ldr-rs"):
    case sym("ldr-rq"):
    case sym("str-rx"):
    case sym("str-rw"):
    case sym("str-rh"):
    case sym("str-rb"):
    case sym("str-rd"):
    case sym("str-rs"):
    case sym("str-rq"):
    {
      return true;
    }
    default:
    {
      return null;
    }
  }
}

/** True when `op` is a register-offset store (reads `rt` as well as `rn` and `rm`). */
export function xaBeA64LhRegoffStP(op: unknown): unknown {
  switch (op) {
    case sym("str-rx"):
    case sym("str-rw"):
    case sym("str-rh"):
    case sym("str-rb"):
    case sym("str-rd"):
    case sym("str-rs"):
    case sym("str-rq"):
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
 * Local jump target of any direct branch (`b`/`b-far` and every conditional or `-far` form), or nil.
 * Unlike `xa-be-a64-peep-br-tgt`, unconditional jumps count, so a cold path re-entering a loop is seen.
 */
export function xaBeA64LhJmpTgt(ins: unknown): unknown {
  switch (head(ins)) {
    case sym("b"):
    case sym("b-far"):
    {
      return head(tail(ins));
    }
    case sym("bcond"):
    case sym("bcond-far"):
    case sym("cbz"):
    case sym("cbnz"):
    case sym("cbz-far"):
    case sym("cbnz-far"):
    {
      return nth(2n, ins);
    }
    case sym("tbz"):
    case sym("tbnz"):
    case sym("tbz-far"):
    case sym("tbnz-far"):
    {
      return nth(3n, ins);
    }
    default:
    {
      return null;
    }
  }
}

/** Index labels (`lbl -> idx`) and jump target counts (`lbl -> count`) across IR vector `v`. */
// local
function xaBeA64LhIndex(v: unknown, i: bigint, n: bigint, lpos: unknown, jcnt: unknown): unknown {
  if ((i >= n)) {
    return cons(lpos, jcnt);
  } else {
    const ins = al_vec_ref(v, i);
    const op = head(ins);
    if (al_eq(op, sym("lbl"))) {
      return xaBeA64LhIndex(v, al_wrap((i + 1n)), n, mapPut(lpos, head(tail(ins)), i), jcnt);
    } else {
      const tgt = xaBeA64LhJmpTgt(ins);
      if ((!(tgt === null))) {
        return xaBeA64LhIndex(v, al_wrap((i + 1n)), n, lpos, mapPut(jcnt, tgt, al_wrap(((jcnt.has(tgt) ? (jcnt.get(tgt) ?? null) : 0n) + 1n))));
      } else {
        return xaBeA64LhIndex(v, al_wrap((i + 1n)), n, lpos, jcnt);
      }
    }
  }
}

/** Find the last backedge index `j > h` targeting `lbl`, or -1. */
// local
function xaBeA64LhLastBe(v: unknown, i: bigint, n: bigint, lbl: unknown, best: bigint): unknown {
  if ((i >= n)) {
    return best;
  } else {
    const tgt = xaBeA64LhJmpTgt(al_vec_ref(v, i));
    return xaBeA64LhLastBe(v, al_wrap((i + 1n)), n, lbl, (al_equal(tgt, lbl) ? i : best));
  }
}

/** Return live-in GPR bitmask at label `lbl` using `lbl-m` and `lin-m` (dense `i64-vec` or map), failing closed to all-live. */
export function xaBeA64LhLiveAt(lbl: unknown, lblM: unknown, linM: unknown): unknown {
  if ((!lblM.has(lbl))) {
    return 536870911n;
  } else {
    const bid = (lblM.get(lbl) ?? null);
    if ((!mapp(linM))) {
      if (((bid >= 0n) && (bid < al_len(linM)))) {
        return al_vec_ref(linM, bid);
      } else {
        return 536870911n;
      }
    } else if (linM.has(bid)) {
      return (linM.get(bid) ?? null);
    } else {
      return 536870911n;
    }
  }
}

/** Public entry to `xa-be-a64-lh-index` for cold-diamond segment base hoisting. */
export function xaBeA64LhIndexPub(v: unknown, i: unknown, n: unknown, lpos: unknown, jcnt: unknown): unknown {
  return xaBeA64LhIndex(v, i, n, lpos, jcnt);
}

/** Scan natural loop slice `v[h..be]`: verify call-free, single-entry (or pure cold diamonds), collect `(def-m touch-m exit-live cands)`. */
// local
function xaBeA64LhScanLoop(v: unknown, i: bigint, h: bigint, be: bigint, n: bigint, lpos: unknown, jcnt: unknown, jsrc: unknown, lblM: unknown, linM: unknown, callUseM: unknown, singleRetP: unknown, rawMvP: unknown, defM: bigint, tchM: bigint, exM: bigint, inJcnt: unknown, llist: unknown, cands: unknown): unknown {
  if ((i > be)) {
    if ((!pairp(cands))) {
      return null;
    } else if (al_truthy(xaBeA64LhSingleEntryP(llist, jcnt, inJcnt))) {
      return [defM, tchM, exM, cands];
    } else {
      const cd = xaBeA64LhCheckEntries(v, llist, n, h, be, jcnt, jsrc, lblM, linM, 0n, 0n, 0n);
      if ((cd === null)) {
        return null;
      } else {
        return [(defM | nth(1n, cd)), (tchM | (nth(0n, cd) | nth(1n, cd))), (exM | nth(2n, cd)), cands];
      }
    }
  } else {
    const ins = al_vec_ref(v, i);
    const op = head(ins);
    if (al_truthy((() => {
      switch (op) {
        case sym("bl"):
        case sym("blr"):
        case sym("svc"):
        case sym("brk"):
        case sym("br"):
        case sym("ret"):
        case sym("adr-lbl"):
        case sym("adr-lbl-add"):
        case sym("adr-ldr-x"):
        case sym("adr-str-x"):
        case sym("b-far"):
        {
          return true;
        }
        default:
        {
          return null;
        }
      }
    })())) {
      return null;
    } else {
      const ud = xaBeA64PeepLiveUd(ins, 0n, 0n, null);
      const u = (ud & 536870911n);
      const d0 = (ud >> 29n);
      const d = (
        (al_eq(op, sym("movk")) && (nth(1n, ins) < 29n))
          ? (d0 | al_wrap((1n << (nth(1n, ins) & 63n))))
          : d0
      );
      if ((ud === 536870911n)) {
        return null;
      } else {
        const dm1 = (defM | d);
        const tm1 = (tchM | (u | d));
        const ll1 = (al_eq(op, sym("lbl")) ? cons(head(tail(ins)), llist) : llist);
        const tgt = xaBeA64LhJmpTgt(ins);
        const tpos = (((!(tgt === null)) && lpos.has(tgt)) ? (lpos.get(tgt) ?? null) : -1n);
        const inTgt = (al_bool((tpos >= h)) && al_bool((tpos <= be)));
        const ij1 = (
          al_truthy(inTgt)
            ? mapPut(inJcnt, tgt, al_wrap(((inJcnt.has(tgt) ? (inJcnt.get(tgt) ?? null) : 0n) + 1n)))
            : inJcnt
        );
        const ex1 = (((!(tgt === null)) && (!al_truthy(inTgt))) ? (exM | xaBeA64LhLiveAt(tgt, lblM, linM)) : exM);
        const c1 = (
          ((al_eq(op, sym("add-i")) || al_eq(op, sym("sub-i"))) &&
            al_equal(nth(1n, ins), 16n) &&
            (nth(2n, ins) < 29n) &&
            (!(nth(2n, ins) === 16n)) &&
            (!(nth(2n, ins) === 17n)) &&
            (i < be) &&
            al_truthy((() => {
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
                                  const t16 = xaAirOptLvVecToList(v, p2, e2, null);
                                  return xaBeA64PpDeadAfterP(16n, t16, lblM, linM, callUseM, singleRetP, singleRetP, rawMvP, 128n);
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
            })()))
            ? cons([i, op, nth(2n, ins), nth(3n, ins)], cands)
            : cands
        );
        return xaBeA64LhScanLoop(v, al_wrap((i + 1n)), h, be, n, lpos, jcnt, jsrc, lblM, linM, callUseM, singleRetP, rawMvP, dm1, tm1, ex1, ij1, ll1, c1);
      }
    }
  }
}

/** True when every label inside `[h..be]` receives 100% of its incoming jumps from inside `[h..be]` (single-entry loop). */
// local
function xaBeA64LhSingleEntryP(llist: unknown, jcnt: unknown, inJcnt: unknown): unknown {
  if ((llist === null)) {
    return true;
  } else if (al_truthy((() => {
    const l = head(llist);
    return al_bool(((jcnt.has(l) ? (jcnt.get(l) ?? null) : 0n) === (inJcnt.has(l) ? (inJcnt.get(l) ?? null) : 0n)));
  })())) {
    return xaBeA64LhSingleEntryP(tail(llist), jcnt, inJcnt);
  } else {
    return null;
  }
}

/** Build `(key -> reg)` and preheader insns for loop-invariant `(op base disp)` pairs using dead caller-saved GPRs. */
// local
function xaBeA64LhAssign(cands: unknown, defM: unknown, hLin: unknown, busyM: unknown, tail_2: unknown, lblM: unknown, linM: unknown, callUseM: unknown, singleRetP: unknown, rawMvP: unknown, r: bigint, lim: bigint, km: unknown, pins: unknown): unknown {
  if (((cands === null) || (lim <= 0n) || (r >= 16n))) {
    return cons(km, reverse(pins));
  } else {
    const c = head(cands);
    const op = nth(1n, c);
    const base = nth(2n, c);
    const disp = nth(3n, c);
    const k = ((al_eq(op, sym("add-i")) ? "+" : "-") + (al_str(base) + (":" + al_str(disp))));
    if (((!((defM & al_wrap((1n << (base & 63n)))) === 0n)) ||
      ((hLin & al_wrap((1n << (base & 63n)))) === 0n) ||
      km.has(k))) {
      return xaBeA64LhAssign(tail(cands), defM, hLin, busyM, tail_2, lblM, linM, callUseM, singleRetP, rawMvP, r, lim, km, pins);
    } else {
      const fr = xaBeA64LhFindFree(r, busyM, tail_2, lblM, linM, callUseM, singleRetP, rawMvP);
      if ((fr < 0n)) {
        return cons(km, reverse(pins));
      } else {
        return xaBeA64LhAssign(tail(cands), defM, hLin, (busyM | al_wrap((1n << (fr & 63n)))), tail_2, lblM, linM, callUseM, singleRetP, rawMvP, al_wrap((fr + 1n)), al_wrap((lim - 1n)), mapPut(km, k, fr), cons([op, fr, base, disp], pins));
      }
    }
  }
}

/** Find next free caller-saved GPR `r in [r0..15]` not in `busy-m` and proven dead at loop fallthrough `tail`. */
// local
function xaBeA64LhFindFree(r: bigint, busyM: bigint, tail_2: unknown, lblM: unknown, linM: unknown, callUseM: unknown, singleRetP: unknown, rawMvP: unknown): unknown {
  if ((r >= 16n)) {
    return -1n;
  } else if ((((busyM & al_wrap((1n << (r & 63n)))) === 0n) &&
    ((tail_2 === null) ||
      al_truthy(xaBeA64PpDeadAfterP(r, tail_2, lblM, linM, callUseM, singleRetP, singleRetP, rawMvP, 32n))))) {
    return r;
  } else {
    return xaBeA64LhFindFree(al_wrap((r + 1n)), busyM, tail_2, lblM, linM, callUseM, singleRetP, rawMvP);
  }
}

/** Rewrite loop slice `v[i..be]` replacing hoisted `(add-i/sub-i 16 base disp); (ldr/str-r* rt 16 rm sbit)` in `pos-m` with `xT`. */
// local
function xaBeA64LhRwSlice(v: unknown, i: bigint, be: bigint, km: unknown, posM: unknown, acc: unknown): unknown {
  if ((i > be)) {
    return acc;
  } else {
    const ins = al_vec_ref(v, i);
    const op = head(ins);
    if ((posM.has(i) && (i < be))) {
      const k = ((al_eq(op, sym("add-i")) ? "+" : "-") + (al_str(nth(2n, ins)) + (":" + al_str(nth(3n, ins)))));
      const nx = al_vec_ref(v, al_wrap((i + 1n)));
      if (km.has(k)) {
        return xaBeA64LhRwSlice(v, al_wrap((i + 2n)), be, km, posM, cons([head(nx), nth(1n, nx), (km.get(k) ?? null), nth(3n, nx), nth(4n, nx)], acc));
      } else {
        return xaBeA64LhRwSlice(v, al_wrap((i + 1n)), be, km, posM, cons(ins, acc));
      }
    } else {
      return xaBeA64LhRwSlice(v, al_wrap((i + 1n)), be, km, posM, cons(ins, acc));
    }
  }
}

/** Walk AArch64 IR vector `v`, hoisting loop-invariant `add/sub x16, base, #disp` out of call-free single-entry loops. */
// local
function xaBeA64LhWalk(v: unknown, i: bigint, n: bigint, lpos: unknown, jcnt: unknown, jsrc: unknown, lblM: unknown, linM: unknown, callUseM: unknown, singleRetP: unknown, rawMvP: unknown, acc: unknown, chg: unknown): unknown {
  if ((i >= n)) {
    if (al_truthy(chg)) {
      return reverse(acc);
    } else {
      return null;
    }
  } else {
    const ins = al_vec_ref(v, i);
    const op = head(ins);
    if ((al_eq(op, sym("lbl")) &&
      (i > 0n) &&
      jcnt.has(head(tail(ins))) &&
      (!(al_truthy((() => {
        switch (head(al_vec_ref(v, al_wrap((i - 1n))))) {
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
      })()))))) {
      const lbl = head(tail(ins));
      const be = xaBeA64LhLastBe(v, al_wrap((i + 1n)), n, lbl, -1n);
      const sc = (
        (be > i)
          ? xaBeA64LhScanLoop(v, i, i, be, n, lpos, jcnt, jsrc, lblM, linM, callUseM, singleRetP, rawMvP, 0n, 0n, 0n, new Map(), null, null)
          : null
      );
      if ((sc === null)) {
        return xaBeA64LhWalk(v, al_wrap((i + 1n)), n, lpos, jcnt, jsrc, lblM, linM, callUseM, singleRetP, rawMvP, cons(ins, acc), chg);
      } else {
        const defM = nth(0n, sc);
        const tchM = nth(1n, sc);
        const exM = nth(2n, sc);
        const cands = nth(3n, sc);
        const hLin = xaBeA64LhLiveAt(lbl, lblM, linM);
        const busyM = (hLin | (tchM | exM));
        const ftP = al_bool((!(al_eq(head(al_vec_ref(v, be)), sym("b")))));
        const tail_2 = (
          (al_truthy(ftP) && (al_wrap((be + 1n)) < n))
            ? xaAirOptLvVecToList(
              v,
              al_wrap((be + 1n)),
              ((al_wrap((be + 36n)) < n) ? al_wrap((be + 36n)) : n),
              null
            )
            : null
        );
        const as = xaBeA64LhAssign(reverse(cands), defM, hLin, busyM, tail_2, lblM, linM, callUseM, singleRetP, rawMvP, 0n, 4n, new Map(), null);
        const km = head(as);
        const pins = tail(as);
        if ((pins === null)) {
          return xaBeA64LhWalk(v, al_wrap((i + 1n)), n, lpos, jcnt, jsrc, lblM, linM, callUseM, singleRetP, rawMvP, cons(ins, acc), chg);
        } else {
          const acc1 = xaRevPrepend(pins, acc);
          const acc2 = xaBeA64LhRwSlice(v, i, be, km, xaAirSroaDefsDsts(cands, new Map()), acc1);
          return xaBeA64LhWalk(v, al_wrap((be + 1n)), n, lpos, jcnt, jsrc, lblM, linM, callUseM, singleRetP, rawMvP, acc2, true);
        }
      }
    } else {
      return xaBeA64LhWalk(v, al_wrap((i + 1n)), n, lpos, jcnt, jsrc, lblM, linM, callUseM, singleRetP, rawMvP, cons(ins, acc), chg);
    }
  }
}

/** Hoist loop-invariant `(add-i/sub-i 16 base disp)` out of call-free single-entry AArch64 loops into dead caller-saved GPRs. */
export function xaBeA64PpHoistBaseOff(ir: unknown, lblM: unknown, linM: unknown, callUseM: unknown, singleRetP: unknown, rawMvP: unknown): unknown {
  const v = xaAirListToVec(ir);
  const n = al_len(v);
  if ((n < 6n)) {
    return ir;
  } else {
    const ix = xaBeA64LhIndex(v, 0n, n, new Map(), new Map());
    const jsrc = xaBeA64CdJsrc(v, 0n, n, new Map());
    const rw = xaBeA64LhWalk(v, 0n, n, head(ix), tail(ix), jsrc, lblM, linM, callUseM, singleRetP, rawMvP, null, null);
    if ((rw === null)) {
      return ir;
    } else {
      return rw;
    }
  }
}

/**
 * Scan call-free function `v[0..n)` for `(add-i/sub-i 16 base disp); (ldr/str-r* ... 16 ...)` on incoming arg `base < 8`.
 * Returns `(list tch-m first-def-m last-use-m cnt-m pos-m cands)` or nil if any non-trap call/indirect-branch exists.
 */
// local
function xaBeA64AbScan(v: unknown, i: bigint, n: bigint, lblM: unknown, linM: unknown, callUseM: unknown, singleRetP: unknown, rawMvP: unknown, tchM: bigint, fdef: unknown, luse: unknown, cntM: unknown, posM: unknown, cands: unknown): unknown {
  if ((i >= n)) {
    if (pairp(cands)) {
      return [tchM, fdef, luse, cntM, posM, cands];
    } else {
      return null;
    }
  } else {
    const ins = al_vec_ref(v, i);
    const op = head(ins);
    if ((al_eq(op, sym("blr")) ||
      al_eq(op, sym("svc")) ||
      al_eq(op, sym("br")) ||
      (al_eq(op, sym("bl")) && (!al_truthy(xaBeA64CompactExitTrapP(head(tail(ins)))))))) {
      return null;
    } else {
      const ud = xaBeA64PeepLiveUd(ins, 0n, 0n, null);
      const u = (ud & 536870911n);
      const d0 = (ud >> 29n);
      const d = (
        (al_eq(op, sym("movk")) && (nth(1n, ins) < 29n))
          ? (d0 | al_wrap((1n << (nth(1n, ins) & 63n))))
          : d0
      );
      if ((ud === 536870911n)) {
        return null;
      } else {
        const tm1 = (tchM | (u | d));
        const fd1 = xaBeA64AbRecFdef(0n, d, i, fdef);
        const hit = (
          (al_eq(op, sym("add-i")) || al_eq(op, sym("sub-i")))
            ? (
              al_equal(nth(1n, ins), 16n)
                ? (
                  (nth(2n, ins) >= 0n)
                    ? (
                      (nth(2n, ins) < 8n)
                        ? (
                          (al_wrap((i + 1n)) < n)
                            ? (
                              al_truthy((() => {
                                const nx = al_vec_ref(v, al_wrap((i + 1n)));
                                return (
                                  al_truthy(xaBeA64LhRegoffOpP(head(nx)))
                                    ? (
                                      al_equal(nth(2n, nx), 16n) &&
                                      (
                                        al_bool((!(al_equal(nth(3n, nx), 16n)))) &&
                                        (
                                          al_bool((!al_truthy(xaBeA64LhRegoffStP(head(nx))))) ||
                                          al_bool((!(al_equal(nth(1n, nx), 16n))))
                                        )
                                      )
                                    )
                                    : null
                                );
                              })())
                                ? (() => {
                                  const p2 = al_wrap((i + 2n));
                                  const e2 = ((al_wrap((p2 + 130n)) < n) ? al_wrap((p2 + 130n)) : n);
                                  const t16 = xaAirOptLvVecToList(v, p2, e2, null);
                                  return xaBeA64PpDeadAfterP(16n, t16, lblM, linM, callUseM, singleRetP, singleRetP, rawMvP, 128n);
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
        const k = (
          al_truthy(hit)
            ? ((al_eq(op, sym("add-i")) ? "+" : "-") + (al_str(nth(2n, ins)) + (":" + al_str(nth(3n, ins)))))
            : null
        );
        const lu1 = (al_truthy(hit) ? mapPut(luse, nth(2n, ins), i) : luse);
        const cm1 = (
          al_truthy(hit)
            ? mapPut(cntM, k, al_wrap(((cntM.has(k) ? (cntM.get(k) ?? null) : 0n) + 1n)))
            : cntM
        );
        const pm1 = (al_truthy(hit) ? mapPut(posM, i, k) : posM);
        const c1 = (
          (al_truthy(hit) && ((cm1.get(k) ?? null) === 2n))
            ? cons([k, op, nth(2n, ins), nth(3n, ins)], cands)
            : cands
        );
        return xaBeA64AbScan(v, al_wrap((i + 1n)), n, lblM, linM, callUseM, singleRetP, rawMvP, tm1, fd1, lu1, cm1, pm1, c1);
      }
    }
  }
}

/** Record first write index `i` for every arg register `0..7` present in def-mask `d`. */
// local
function xaBeA64AbRecFdef(r: bigint, d: bigint, i: bigint, fdef: unknown): unknown {
  if ((r >= 8n)) {
    return fdef;
  } else if (((!((d & al_wrap((1n << (r & 63n)))) === 0n)) && (!fdef.has(r)))) {
    return xaBeA64AbRecFdef(al_wrap((r + 1n)), d, i, mapPut(fdef, r, i));
  } else {
    return xaBeA64AbRecFdef(al_wrap((r + 1n)), d, i, fdef);
  }
}

/** True when no branch at index `>= cut` in `v[cut..n)` targets any label at index `< cut`. */
// local
function xaBeA64AbNoBackedgeP(v: unknown, i: bigint, n: bigint, cut: bigint, lpos: unknown): unknown {
  if ((i >= n)) {
    return true;
  } else {
    const tgt = xaBeA64LhJmpTgt(al_vec_ref(v, i));
    if (((!(tgt === null)) && lpos.has(tgt) && ((lpos.get(tgt) ?? null) < cut))) {
      return null;
    } else {
      return xaBeA64AbNoBackedgeP(v, al_wrap((i + 1n)), n, cut, lpos);
    }
  }
}

/** Insertion index right after entry label (and optional 3-insn stack-check prologue), only for frameless entries. */
// local
function xaBeA64AbInsPos(v: unknown, n: bigint): unknown {
  const p = (((n >= 5n) &&
    al_eq(head(al_vec_ref(v, 0n)), sym("lbl")) &&
    al_eq(head(al_vec_ref(v, 1n)), sym("ldr-x")) &&
    al_equal(nth(1n, al_vec_ref(v, 1n)), 16n) &&
    al_equal(nth(2n, al_vec_ref(v, 1n)), 28n) &&
    al_eq(head(al_vec_ref(v, 2n)), sym("cmp-sp")) &&
    al_eq(head(al_vec_ref(v, 3n)), sym("bcond"))) ? 4n : (((n >= 2n) && al_eq(head(al_vec_ref(v, 0n)), sym("lbl"))) ? 1n : -1n));
  if (((p >= 0n) &&
    (!(al_eq(head(al_vec_ref(v, p)), sym("stp-pre")))) &&
    (!(al_eq(head(al_vec_ref(v, p)), sym("sub-i")))))) {
    return p;
  } else {
    return -1n;
  }
}

/** Assign free AAPCS64 temporary GPRs `x9..x15` to repeated unmodified arg-base pairs `(op base disp)`. */
// local
function xaBeA64AbAssign(cands: unknown, tchM: bigint, fdef: unknown, luse: unknown, v: unknown, n: bigint, lpos: unknown, r: bigint, km: unknown, pins: unknown): unknown {
  if (((cands === null) || (r >= 16n))) {
    return cons(km, reverse(pins));
  } else if ((!((tchM & al_wrap((1n << (r & 63n)))) === 0n))) {
    return xaBeA64AbAssign(cands, tchM, fdef, luse, v, n, lpos, al_wrap((r + 1n)), km, pins);
  } else {
    const c = head(cands);
    const k = nth(0n, c);
    const op = nth(1n, c);
    const base = nth(2n, c);
    const disp = nth(3n, c);
    const fd = (fdef.has(base) ? (fdef.get(base) ?? null) : n);
    const lu = (luse.has(base) ? (luse.get(base) ?? null) : -1n);
    const ok = ((fd > lu) ? ((fd >= n) ? true : xaBeA64AbNoBackedgeP(v, fd, n, fd, lpos)) : null);
    if ((!al_truthy(ok))) {
      return xaBeA64AbAssign(tail(cands), tchM, fdef, luse, v, n, lpos, r, km, pins);
    } else {
      return xaBeA64AbAssign(tail(cands), (tchM | al_wrap((1n << (r & 63n)))), fdef, luse, v, n, lpos, al_wrap((r + 1n)), mapPut(km, k, r), cons([op, r, base, disp], pins));
    }
  }
}

/** Emit rewritten call-free function `v[0..n)` inserting hoisted `pins` at `ins-pos` and replacing `pos-m` uses. */
// local
function xaBeA64AbEmit(v: unknown, i: bigint, n: bigint, insPos: bigint, pins: unknown, km: unknown, posM: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return reverse(acc);
  } else {
    const a0 = ((i === insPos) ? xaRevPrepend(pins, acc) : acc);
    if ((posM.has(i) && km.has((posM.get(i) ?? null)) && (al_wrap((i + 1n)) < n))) {
      const nx = al_vec_ref(v, al_wrap((i + 1n)));
      const rt = (km.get((posM.get(i) ?? null)) ?? null);
      return xaBeA64AbEmit(v, al_wrap((i + 2n)), n, insPos, pins, km, posM, cons([head(nx), nth(1n, nx), rt, nth(3n, nx), nth(4n, nx)], a0));
    } else {
      return xaBeA64AbEmit(v, al_wrap((i + 1n)), n, insPos, pins, km, posM, cons(al_vec_ref(v, i), a0));
    }
  }
}

/** Hoist repeated `add/sub x16, arg, #disp` in frameless call-free functions into unused caller-saved `x9..x15` (100% veneer-safe). */
export function xaBeA64PpHoistArgBase(ir: unknown, lblM: unknown, linM: unknown, callUseM: unknown, singleRetP: unknown, rawMvP: unknown): unknown {
  const v = xaAirListToVec(ir);
  const n = al_len(v);
  const ipos = xaBeA64AbInsPos(v, n);
  if (((n < 8n) || (ipos < 0n))) {
    return ir;
  } else {
    const sc = xaBeA64AbScan(v, 0n, n, lblM, linM, callUseM, singleRetP, rawMvP, 0n, new Map(), new Map(), new Map(), new Map(), null);
    if ((sc === null)) {
      return ir;
    } else {
      const ix = xaBeA64LhIndex(v, 0n, n, new Map(), new Map());
      const as = xaBeA64AbAssign(reverse(nth(5n, sc)), nth(0n, sc), nth(1n, sc), nth(2n, sc), v, n, head(ix), 9n, new Map(), null);
      const km = head(as);
      const pins = tail(as);
      if ((pins === null)) {
        return ir;
      } else {
        return xaBeA64AbEmit(v, 0n, n, ipos, pins, km, nth(4n, sc), null);
      }
    }
  }
}

/** Fold paired `movz`/`movn` constants (`a`, `b` differing by `-a`, `~a`, or `a+1`) + `csel` into `csneg`/`csinv`/`csinc`, or nil. */
// local
function xaBeA64PeepFoldCselImmOp(ins: unknown, o0: unknown, csel: unknown): unknown {
  const op0 = head(ins);
  const op1 = head(o0);
  const a = nth(1n, ins);
  const v = nth(2n, ins);
  const sh0 = nth(3n, ins);
  const b = nth(1n, o0);
  const v2 = nth(2n, o0);
  const sh1 = nth(3n, o0);
  const dst = nth(1n, csel);
  const r1 = nth(2n, csel);
  const r2 = nth(3n, csel);
  const cc = nth(4n, csel);
  if ((!((a >= 0n) &&
    (a <= 25n) &&
    (b >= 0n) &&
    (b <= 25n) &&
    (!(a === b)) &&
    al_equal(sh0, 0n) &&
    al_equal(sh1, 0n) &&
    (xaBeA64CcCode(cc) < 14n)))) {
    return null;
  } else {
    const cop = ((al_eq(op0, sym("movz")) && al_eq(op1, sym("movn")) && (v > 0n) && (v2 === al_wrap((v - 1n)))) ? sym("csneg") : ((al_eq(op0, sym("movz")) && al_eq(op1, sym("movn")) && (v2 === v)) ? sym("csinv") : ((al_eq(op0, sym("movz")) && al_eq(op1, sym("movz")) && (v2 === al_wrap((v + 1n)))) ? sym("csinc") : ((al_eq(op0, sym("movn")) && al_eq(op1, sym("movz")) && (v2 === al_wrap((v + 1n)))) ? sym("csneg") : ((al_eq(op0, sym("movn")) && al_eq(op1, sym("movz")) && (v2 === v)) ? sym("csinv") : ((al_eq(op0, sym("movn")) && al_eq(op1, sym("movn")) && (v > 0n) && (v2 === al_wrap((v - 1n)))) ? sym("csinc") : null))))));
    if ((cop === null)) {
      return null;
    } else if ((al_equal(r1, a) && al_equal(r2, b))) {
      return [cop, dst, a, a, cc];
    } else if ((al_equal(r1, b) && al_equal(r2, a))) {
      return [cop, dst, a, a, xaBeA64InvertCc(cc)];
    } else {
      return null;
    }
  }
}

/** Fold 3/4-insn `neg-r`/`mvn-r`/`add-i 1` + pure `cmp` + `csel` and paired `movz`/`movn` + `[pure cmp]` + `csel` into `csneg`/`csinv`/`csinc`. */
export function xaBeA64PeepFoldCselFuse3(ins: unknown, out: unknown, lout: unknown): unknown {
  const op = head(ins);
  const o0 = head(out);
  const o1 = head(tail(out));
  const tailOut = tail(tail(out));
  const tailLout = tail(tail(lout));
  const laft = head(tail(lout));
  if ((al_eq(op, sym("neg-r")) || al_eq(op, sym("mvn-r")) || al_eq(op, sym("add-i")))) {
    const d = nth(1n, ins);
    if (((d >= 0n) &&
      (d <= 25n) &&
      al_truthy(xaBeA64PeepPureCmpP(head(o0))) &&
      al_eq(head(o1), sym("csel")) &&
      ((xaBeA64PeepLiveUd(o0, 0n, 0n, null) & xaBeA64PeepGbit(d)) === 0n) &&
      (al_equal(nth(1n, o1), d) || ((laft & xaBeA64PeepGbit(d)) === 0n)))) {
      const fused = xaBeA64PeepFoldCselOp(ins, o1);
      if ((fused === null)) {
        return null;
      } else {
        return [sym("cselcmp"), o0, fused, tailOut, tailLout, laft];
      }
    } else {
      return null;
    }
  } else if (((al_eq(op, sym("movz")) || al_eq(op, sym("movn"))) &&
    (al_eq(head(o0), sym("movz")) || al_eq(head(o0), sym("movn"))))) {
    const b = nth(1n, o0);
    if (((b >= 0n) &&
      (b <= 25n) &&
      al_eq(head(o1), sym("csel")) &&
      (al_equal(nth(1n, o1), b) || ((laft & xaBeA64PeepGbit(b)) === 0n)))) {
      const fused = xaBeA64PeepFoldCselImmOp(ins, o0, o1);
      if ((fused === null)) {
        return null;
      } else {
        return [sym("cselimm"), ins, fused, tailOut, tailLout, laft];
      }
    } else if (((b >= 0n) &&
      (b <= 25n) &&
      al_truthy(xaBeA64PeepPureCmpP(head(o1))) &&
      pairp(tailOut) &&
      al_eq(head(head(tailOut)), sym("csel")) &&
      ((xaBeA64PeepLiveUd(o1, 0n, 0n, null) & xaBeA64PeepGbit(b)) === 0n) &&
      al_truthy((() => {
        const o2 = head(tailOut);
        const lAft2 = head(tailLout);
        return (al_equal(nth(1n, o2), b) || al_bool(((lAft2 & xaBeA64PeepGbit(b)) === 0n)));
      })()))) {
      const o2 = head(tailOut);
      const fused = xaBeA64PeepFoldCselImmOp(ins, o0, o2);
      if ((fused === null)) {
        return null;
      } else {
        const lAft2 = head(tailLout);
        const ud2 = xaBeA64PeepLiveUd(fused, 0n, 0n, null);
        const lBef2 = ((lAft2 & (536870911n ^ (ud2 >> 29n))) | (ud2 & 536870911n));
        return [sym("cselimm4"), ins, o1, cons(fused, tail(tailOut)), tailLout, lBef2];
      }
    } else {
      return null;
    }
  } else {
    return null;
  }
}

