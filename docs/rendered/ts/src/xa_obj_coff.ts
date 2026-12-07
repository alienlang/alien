// [Alien pure view (ts) | 35 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x: any): string => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x: any): any => (x ? true : null); // Alien predicates return true or null (nil)
const al_eq = (a: any, b: any): any => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)
function al_equal(a: any, b: any): any { // equal: structural; returns true or null
  if (a === b) return true;
  if (Array.isArray(a) !== Array.isArray(b)) return null;
  if (a instanceof Map && b instanceof Map) return (a.size === b.size && [...a].every(([k, v]) => b.has(k) && al_equal(v, b.get(k)) === true)) ? true : null;
  if (a && b && typeof a === "object" && typeof b === "object") {
    if (a.constructor !== b.constructor) return null;
    const ka = Object.keys(a), kb = Object.keys(b);
    return (ka.length === kb.length && ka.every((k) => Object.prototype.hasOwnProperty.call(b, k) && al_equal(a[k], b[k]) === true)) ? true : null;
  }
  return null;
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
function al_len(v: any): any { // len: strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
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

/** Return byte length of a raw section payload (list of byte ints or binary string). */
export function xaObjCoffPayloadLen(payload: unknown): unknown {
  if (stringp(payload)) {
    return al_len(payload);
  } else {
    return xaListLen(payload);
  }
}

/** Record a little-endian 32-bit inline relocation patch into byte patch-map m at offset off. */
export function xaObjCoffPatchU32(m: unknown, off: unknown, val: unknown): unknown {
  const u = ((val < 0n) ? (val + 4294967296n) : val);
  const m0 = mapPut(m, off, (u & 255n));
  const m1 = mapPut(m0, al_wrap((off + 1n)), ((u >> 8n) & 255n));
  const m2 = mapPut(m1, al_wrap((off + 2n)), ((u >> 16n) & 255n));
  return mapPut(m2, al_wrap((off + 3n)), ((u >> 24n) & 255n));
}

/** Record a little-endian 64-bit inline relocation patch into byte patch-map m at offset off. */
export function xaObjCoffPatchU64(m: unknown, off: unknown, val: unknown): unknown {
  const u = ((val < 0n) ? (val + 18446744073709551616n) : val);
  const lo = al_mod(u, 4294967296n);
  const hi = al_mod(al_div((u - lo), 4294967296n), 4294967296n);
  const m1 = xaObjCoffPatchU32(m, off, lo);
  return xaObjCoffPatchU32(m1, al_wrap((off + 4n)), hi);
}

/** Stream list-of-ints payload onto reversed byte accumulator, applying inline patches from patch-m. */
export function xaObjCoffPushListPatched(xs: unknown, i: unknown, patchM: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return acc;
  } else {
    const b = (patchM.has(i) ? (patchM.get(i) ?? null) : (head(xs) & 255n));
    return xaObjCoffPushListPatched(tail(xs), al_wrap((i + 1n)), patchM, cons(b, acc));
  }
}

/** Stream binary string payload onto reversed byte accumulator, applying inline patches from patch-m. */
export function xaObjCoffPushStrPatched(s: unknown, i: unknown, n: unknown, patchM: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    const b = (patchM.has(i) ? (patchM.get(i) ?? null) : al_at(s, i));
    return xaObjCoffPushStrPatched(s, al_wrap((i + 1n)), n, patchM, cons(b, acc));
  }
}

/** Stream section payload (list or string) onto reversed byte accumulator with inline reloc patches applied. */
export function xaObjCoffPushPayloadPatched(payload: unknown, patchM: unknown, acc: unknown): unknown {
  if (stringp(payload)) {
    return xaObjCoffPushStrPatched(payload, 0n, al_len(payload), patchM, acc);
  } else {
    return xaObjCoffPushListPatched(payload, 0n, patchM, acc);
  }
}

/** Push an 8-byte NUL-padded ASCII section or short symbol name onto reversed byte accumulator. */
export function xaObjCoffPushName8(s: unknown, acc: unknown): unknown {
  const n = al_len(s);
  const k = ((n > 8n) ? 8n : n);
  const a1 = xaObjElfPushStrLoop(s, 0n, k, acc);
  return xaObjElfPushZeros(al_wrap((8n - k)), a1);
}

/** Intern symbol name into COFF string table if len > 8, returning (inline-p off str-rev str-off). */
export function xaObjCoffInternStr(name: unknown, strRev: unknown, strOff: unknown): unknown {
  if ((al_len(name) <= 8n)) {
    return [true, 0n, strRev, strOff];
  } else {
    const n = al_len(name);
    const s1 = cons(0n, xaObjElfPushStrLoop(name, 0n, n, strRev));
    return [null, strOff, s1, al_wrap((strOff + al_wrap((n + 1n))))];
  }
}

/** Push one 18-byte COFF symbol table entry onto reversed byte accumulator. */
export function xaObjCoffPushSym(name: unknown, val: unknown, secNum: unknown, symType: unknown, sclass: unknown, naux: unknown, strRev: unknown, strOff: unknown, acc: unknown): unknown {
  const ir = xaObjCoffInternStr(name, strRev, strOff);
  const inlineP = nth(0n, ir);
  const soff = nth(1n, ir);
  const nstrRev = nth(2n, ir);
  const nstrOff = nth(3n, ir);
  const a1 = (
    al_truthy(inlineP)
      ? xaObjCoffPushName8(name, acc)
      : xaObjElfPushU32(soff, xaObjElfPushU32(0n, acc))
  );
  const a2 = xaObjElfPushU32(val, a1);
  const a3 = xaObjElfPushU16((secNum & 65535n), a2);
  const a4 = xaObjElfPushU16(symType, a3);
  const a5 = cons((naux & 255n), cons((sclass & 255n), a4));
  return [a5, nstrRev, nstrOff];
}

/** Push one 18-byte COFF Auxiliary Section Definition record (IMAGE_AUX_SYMBOL_SECTION). */
export function xaObjCoffPushAuxSec(secLen: unknown, nrelocs: unknown, secNum: unknown, acc: unknown): unknown {
  const nr16 = ((nrelocs >= 65535n) ? 65535n : nrelocs);
  const __th_1 = acc;
  const __th_2 = xaObjElfPushU32(secLen, __th_1);
  const __th_3 = xaObjElfPushU16(nr16, __th_2);
  const __th_4 = xaObjElfPushU16(0n, __th_3);
  const __th_5 = xaObjElfPushU32(0n, __th_4);
  const __th_6 = xaObjElfPushU16(secNum, __th_5);
  return xaObjElfPushZeros(4n, __th_6);
}

/** Push one 10-byte COFF relocation entry (VirtualAddress:u32, SymbolTableIndex:u32, Type:u16). */
export function xaObjCoffPushReloc(vaddr: unknown, symIdx: unknown, rtype: unknown, acc: unknown): unknown {
  return xaObjElfPushU16(rtype, xaObjElfPushU32(symIdx, xaObjElfPushU32(vaddr, acc)));
}

/** Push a 20-byte COFF File Header (IMAGE_FILE_MACHINE_AMD64 = 0x8664, TimeDateStamp = 0). */
export function xaObjCoffPushFhdr(nsec: unknown, symOff: unknown, nsyms: unknown, acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaObjElfPushU16(34404n, __th_1);
  const __th_3 = xaObjElfPushU16(nsec, __th_2);
  const __th_4 = xaObjElfPushU32(0n, __th_3);
  const __th_5 = xaObjElfPushU32(symOff, __th_4);
  const __th_6 = xaObjElfPushU32(nsyms, __th_5);
  const __th_7 = xaObjElfPushU16(0n, __th_6);
  return xaObjElfPushU16(0n, __th_7);
}

/** Push a 40-byte COFF Section Header, setting IMAGE_SCN_LNK_NRELOC_OVFL when nrelocs >= 65535. */
export function xaObjCoffPushShdr(name: unknown, rawSz: unknown, rawPtr: unknown, relPtr: unknown, nrelocs: unknown, chars: unknown, acc: unknown): unknown {
  const ovflP = al_bool((nrelocs >= 65535n));
  const nr16 = (al_truthy(ovflP) ? 65535n : nrelocs);
  const ch = (al_truthy(ovflP) ? (chars + 16777216n) : chars);
  const __th_1 = acc;
  const __th_2 = xaObjCoffPushName8(name, __th_1);
  const __th_3 = xaObjElfPushU32(0n, __th_2);
  const __th_4 = xaObjElfPushU32(0n, __th_3);
  const __th_5 = xaObjElfPushU32(rawSz, __th_4);
  const __th_6 = xaObjElfPushU32(rawPtr, __th_5);
  const __th_7 = xaObjElfPushU32(relPtr, __th_6);
  const __th_8 = xaObjElfPushU32(0n, __th_7);
  const __th_9 = xaObjElfPushU16(nr16, __th_8);
  const __th_10 = xaObjElfPushU16(0n, __th_9);
  return xaObjElfPushU32(ch, __th_10);
}

/** Return true if ops-asc has any push-nonvol or alloc after a set-fpreg (making FrameRegister unsafe). */
export function xaObjCoffHasPostFpRspP(ops: unknown, seenFp: unknown): unknown {
  if ((ops === null)) {
    return null;
  } else {
    const kind = nth(0n, head(ops));
    if (al_eq(kind, sym("set-fpreg"))) {
      return xaObjCoffHasPostFpRspP(tail(ops), true);
    } else if ((al_truthy(seenFp) && (al_eq(kind, sym("push-nonvol")) || al_eq(kind, sym("alloc"))))) {
      return true;
    } else {
      return xaObjCoffHasPostFpRspP(tail(ops), seenFp);
    }
  }
}

/** Extract (frame-reg . frame-off) from ops-asc if set-fpreg is unambiguous, else (0 . 0). */
export function xaObjCoffPickFpregLoop(ops: unknown): unknown {
  if ((ops === null)) {
    return cons(0n, 0n);
  } else {
    const op = head(ops);
    if (al_eq(nth(0n, op), sym("set-fpreg"))) {
      return cons(nth(2n, op), nth(3n, op));
    } else {
      return xaObjCoffPickFpregLoop(tail(ops));
    }
  }
}

/** Determine (frame-reg . frame-off) for a function's UNWIND_INFO header. */
export function xaObjCoffPickFpreg(opsAsc: unknown): unknown {
  if (al_truthy(xaObjCoffHasPostFpRspP(opsAsc, null))) {
    return cons(0n, 0n);
  } else {
    return xaObjCoffPickFpregLoop(opsAsc);
  }
}

/** Encode one prologue op into reversed 16-bit UNWIND_CODE slot list (in execution-order slots, to be reversed). */
export function xaObjCoffEncodeUop(op: unknown, useFpP: unknown, slotsRev: unknown): unknown {
  const kind = nth(0n, op);
  const off = (nth(1n, op) & 255n);
  if (al_eq(kind, sym("push-nonvol"))) {
    const reg = (nth(2n, op) & 15n);
    return cons((off | al_wrap(((0n | al_wrap((reg << 4n))) << 8n))), slotsRev);
  } else if (al_eq(kind, sym("set-fpreg"))) {
    if (al_truthy(useFpP)) {
      return cons((off | al_wrap((3n << 8n))), slotsRev);
    } else {
      return slotsRev;
    }
  } else if (al_eq(kind, sym("alloc"))) {
    const sz = nth(2n, op);
    if (((sz >= 8n) && (sz <= 128n) && ((sz & 7n) === 0n))) {
      const info = al_wrap(((sz >> 3n) - 1n));
      return cons((off | al_wrap(((2n | al_wrap((info << 4n))) << 8n))), slotsRev);
    } else if (((sz > 128n) && (sz <= 524280n) && ((sz & 7n) === 0n))) {
      const s0 = (off | al_wrap((1n << 8n)));
      const s1 = (sz >> 3n);
      return cons(s1, cons(s0, slotsRev));
    } else {
      const s0 = (off | al_wrap(((1n | al_wrap((1n << 4n))) << 8n)));
      const s1 = (sz & 65535n);
      const s2 = ((sz >> 16n) & 65535n);
      return cons(s2, cons(s1, cons(s0, slotsRev)));
    }
  } else if (al_eq(kind, sym("save-xmm128"))) {
    const xmm = (nth(2n, op) & 15n);
    const disp = nth(3n, op);
    const scaled = (disp >> 4n);
    if ((scaled <= 65535n)) {
      const s0 = (off | al_wrap(((8n | al_wrap((xmm << 4n))) << 8n)));
      return cons(scaled, cons(s0, slotsRev));
    } else {
      const s0 = (off | al_wrap(((9n | al_wrap((xmm << 4n))) << 8n)));
      const s1 = (disp & 65535n);
      const s2 = ((disp >> 16n) & 65535n);
      return cons(s2, cons(s1, cons(s0, slotsRev)));
    }
  } else {
    return slotsRev;
  }
}

/** Encode descending-offset prologue ops into forward list of 16-bit UNWIND_CODE slots. */
export function xaObjCoffEncodeUopsLoop(opsDesc: unknown, useFpP: unknown, slotsRev: unknown): unknown {
  if ((opsDesc === null)) {
    return reverse(slotsRev);
  } else {
    return xaObjCoffEncodeUopsLoop(tail(opsDesc), useFpP, xaObjCoffEncodeUop(head(opsDesc), useFpP, slotsRev));
  }
}

/** Push a list of 16-bit UNWIND_CODE slots onto reversed byte accumulator. */
export function xaObjCoffPushU16List(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return acc;
  } else {
    return xaObjCoffPushU16List(tail(xs), xaObjElfPushU16(head(xs), acc));
  }
}

/** True when every prologue op of `ops` sits at an offset inside the prolog `[0, pro-sz]` (an UNWIND_CODE offset byte). */
export function xaObjCoffUopOffsOkP(ops: unknown, proSz: unknown): unknown {
  if ((ops === null)) {
    return true;
  } else if (al_truthy((() => {
    const o = nth(1n, head(ops));
    return (numberp(o) && (al_bool((o >= 0n)) && al_bool((o <= proSz))));
  })())) {
    return xaObjCoffUopOffsOkP(tail(ops), proSz);
  } else {
    return null;
  }
}

/**
 * Fail closed unless the Win64 unwind entries describe ascending, disjoint, non-empty `.text` ranges whose prolog
 * (size, op offsets and UNWIND_CODE count) fits the one-byte UNWIND_INFO fields; returns t. A corrupt entry would
 * otherwise make the OS unwinder misread every frame of that function.
 */
export function xaObjCoffCheckUnwind(entries: unknown, prevEnd: unknown, textSz: unknown): unknown {
  if ((entries === null)) {
    return true;
  } else {
    const e = head(entries);
    const st = nth(1n, e);
    const en = nth(2n, e);
    const pro = nth(3n, e);
    const ops = nth(4n, e);
    const nm = al_str(nth(0n, e));
    if ((!(numberp(st) && numberp(en) && (st >= prevEnd) && (st < en) && (en <= textSz)))) {
      throw new Error(("xa-obj-coff-emit: Win64 unwind range out of order or out of .text bounds: " + nm));
    } else if ((!(numberp(pro) &&
      (pro >= 0n) &&
      (pro <= 255n) &&
      (pro <= al_wrap((en - st))) &&
      al_truthy(xaObjCoffUopOffsOkP(ops, pro))))) {
      throw new Error(("xa-obj-coff-emit: Win64 unwind prolog exceeds UNWIND_INFO limits: " + nm));
    } else if ((xaListLen(xaObjCoffEncodeUopsLoop(reverse(ops), true, null)) > 255n)) {
      throw new Error(("xa-obj-coff-emit: Win64 unwind code count exceeds 255: " + nm));
    } else {
      return xaObjCoffCheckUnwind(tail(entries), en, textSz);
    }
  }
}

/**
 * Build .xdata bytes, .pdata bytes, and .pdata relocations from Win64 unwind entries.
 * Section symbol indices: .text = 0, .xdata = 8.
 */
export function xaObjCoffBuildUnwindLoop(entries: unknown, xrev: unknown, xoff: unknown, prev: unknown, poff: unknown, prelRev: unknown): unknown {
  if ((entries === null)) {
    return [reverse(xrev), xoff, reverse(prev), poff, reverse(prelRev)];
  } else {
    const ent = head(entries);
    const fnStart = nth(1n, ent);
    const fnEnd = nth(2n, ent);
    const proSz = nth(3n, ent);
    const opsAsc = nth(4n, ent);
    const fpPr = xaObjCoffPickFpreg(opsAsc);
    const freg = head(fpPr);
    const foff = tail(fpPr);
    const useFpP = al_bool((!(freg === 0n)));
    const slots = xaObjCoffEncodeUopsLoop(reverse(opsAsc), useFpP, null);
    const ncodes = xaListLen(slots);
    const oddP = al_bool(((ncodes & 1n) === 1n));
    const uinfoSz = al_wrap((4n + al_wrap(((al_truthy(oddP) ? al_wrap((ncodes + 1n)) : ncodes) * 2n))));
    const x1 = (() => {
      const __th_1 = xrev;
      const __th_2 = cons(1n, __th_1);
      const __th_3 = cons((proSz & 255n), __th_2);
      const __th_4 = cons((ncodes & 255n), __th_3);
      const __th_5 = cons(((freg & 15n) | al_wrap(((foff & 15n) << 4n))), __th_4);
      return xaObjCoffPushU16List(slots, __th_5);
    })();
    const x2 = (al_truthy(oddP) ? xaObjElfPushU16(0n, x1) : x1);
    const p1 = (() => {
      const __th_1 = prev;
      const __th_2 = xaObjElfPushU32(fnStart, __th_1);
      const __th_3 = xaObjElfPushU32(fnEnd, __th_2);
      return xaObjElfPushU32(xoff, __th_3);
    })();
    const __th_1 = prelRev;
    const __th_2 = cons([poff, 0n, 3n], __th_1);
    const __th_3 = cons([al_wrap((poff + 4n)), 0n, 3n], __th_2);
    const __th_4 = cons([al_wrap((poff + 8n)), 8n, 3n], __th_3);
    return xaObjCoffBuildUnwindLoop(tail(entries), x2, al_wrap((xoff + uinfoSz)), p1, al_wrap((poff + 12n)), __th_4);
  }
}

/** Map logical section symbol (text/data/bss) to COFF section number (1=.text, 3=.data, 4=.bss). */
export function xaObjCoffSecNum(sec: unknown): unknown {
  if ((al_eq(sec, sym("text")) || al_equal(sec, "text"))) {
    return 1n;
  } else if ((al_eq(sec, sym("data")) || al_equal(sec, "data"))) {
    return 3n;
  } else if ((al_eq(sec, sym("bss")) || al_equal(sec, "bss"))) {
    return 4n;
  } else {
    return 1n;
  }
}

/** Map logical section symbol (text/data/bss) to its COFF section symbol table index (0, 4, 6). */
export function xaObjCoffSecSymIdx(sec: unknown): unknown {
  if ((al_eq(sec, sym("text")) || al_equal(sec, "text"))) {
    return 0n;
  } else if ((al_eq(sec, sym("data")) || al_equal(sec, "data"))) {
    return 4n;
  } else if ((al_eq(sec, sym("bss")) || al_equal(sec, "bss"))) {
    return 6n;
  } else {
    throw new Error(("xa-obj-coff-emit: unknown section kind: " + al_str(sec)));
  }
}

/** Build a map of symbol-name -> t from global symbol definition records. */
export function xaObjCoffGlobalSet(gdefs: unknown, m: unknown): unknown {
  if ((gdefs === null)) {
    return m;
  } else {
    return xaObjCoffGlobalSet(tail(gdefs), mapPut(m, xaObjSymName(head(gdefs)), true));
  }
}

/** Index local symbol definitions (name -> (sec-sym-idx . offset)) for resolving internal relocations. */
export function xaObjCoffIndexLocals(locals: unknown, m: unknown): unknown {
  if ((locals === null)) {
    return m;
  } else {
    const s = head(locals);
    const nm = xaObjSymName(s);
    const sidx = xaObjCoffSecSymIdx(xaObjSymSec(s));
    const off = xaObjSymOff(s);
    return xaObjCoffIndexLocals(tail(locals), mapPut(m, nm, cons(sidx, off)));
  }
}

/** Filter local non-dot symbols that are not already in gset. */
export function xaObjCoffFilterLocals(locals: unknown, gset: unknown, acc: unknown): unknown {
  if ((locals === null)) {
    return reverse(acc);
  } else {
    const s = head(locals);
    const nm = xaObjSymName(s);
    if ((al_truthy(xaObjDotLblP(nm)) || gset.has(nm))) {
      return xaObjCoffFilterLocals(tail(locals), gset, acc);
    } else {
      return xaObjCoffFilterLocals(tail(locals), gset, cons(s, acc));
    }
  }
}

/** Emit symbol table entries for a list of defined symbols (locals or globals). */
export function xaObjCoffEmitDefSyms(syms: unknown, sclass: unknown, idx: unknown, strRev: unknown, strOff: unknown, acc: unknown): unknown {
  if ((syms === null)) {
    return [idx, strRev, strOff, acc];
  } else {
    const s = head(syms);
    const nm = xaObjSymName(s);
    const secn = xaObjCoffSecNum(xaObjSymSec(s));
    const off = xaObjSymOff(s);
    const kind = xaObjSymKind(s);
    const sty = ((al_eq(kind, sym("func")) || al_equal(kind, "func")) ? 32n : 0n);
    const r = xaObjCoffPushSym(nm, off, secn, sty, sclass, 0n, strRev, strOff, acc);
    return xaObjCoffEmitDefSyms(tail(syms), sclass, al_wrap((idx + 1n)), nth(1n, r), nth(2n, r), nth(0n, r));
  }
}

/** Emit symbol table entries for external undefined symbols and populate ext-idx-m (name -> sym-idx). */
export function xaObjCoffEmitExtSyms(exts: unknown, idx: unknown, extM: unknown, strRev: unknown, strOff: unknown, acc: unknown): unknown {
  if ((exts === null)) {
    return [idx, extM, strRev, strOff, acc];
  } else {
    const nm = head(exts);
    if (extM.has(nm)) {
      return xaObjCoffEmitExtSyms(tail(exts), idx, extM, strRev, strOff, acc);
    } else {
      const r = xaObjCoffPushSym(nm, 0n, 0n, 0n, 2n, 0n, strRev, strOff, acc);
      return xaObjCoffEmitExtSyms(tail(exts), al_wrap((idx + 1n)), mapPut(extM, nm, idx), nth(1n, r), nth(2n, r), nth(0n, r));
    }
  }
}

/** Resolve .text relocations into (relocs . patch-map) for inline COFF REL32* patching. */
export function xaObjCoffProcTrelocs(trelocs: unknown, textSz: unknown, localM: unknown, extM: unknown, patchM: unknown, acc: unknown): unknown {
  if ((trelocs === null)) {
    return cons(reverse(acc), patchM);
  } else {
    const r = head(trelocs);
    const off = xaObjTrOff(r);
    const skind = xaObjTrSkind(r);
    const sname = xaObjTrSname(r);
    const addend = xaObjTrAddend(r);
    const nextoff = xaObjTrNextoff(r);
    const delta = ((nextoff > off) ? al_wrap((nextoff - off)) : 4n);
    const trailing = al_wrap((delta - 4n));
    if (((off < 0n) || ((off + 4n) > textSz))) {
      throw new Error(("xa-obj-coff-emit: .text reloc offset out of bounds: " + al_str(off)));
    } else if (((trailing < 0n) || (trailing > 5n))) {
      throw new Error(("xa-obj-coff-emit: unsupported COFF REL32 trailing byte count: " + al_str(trailing)));
    } else {
      const rtype = al_wrap((4n + trailing));
      if ((al_eq(skind, sym("ext")) || al_equal(skind, "ext"))) {
        const sidx = (extM.get(sname) ?? null);
        if ((sidx === null)) {
          throw new Error(("xa-obj-coff-emit: undefined external symbol: " + sname));
        } else {
          const pm1 = ((!(addend === 0n)) ? xaObjCoffPatchU32(patchM, off, addend) : patchM);
          return xaObjCoffProcTrelocs(tail(trelocs), textSz, localM, extM, pm1, cons([off, sidx, rtype], acc));
        }
      } else {
        const hit = (localM.get(sname) ?? null);
        if ((hit === null)) {
          throw new Error(("xa-obj-coff-emit: undefined local symbol: " + sname));
        } else {
          const sidx = head(hit);
          const inl = (tail(hit) + addend);
          const pm1 = xaObjCoffPatchU32(patchM, off, inl);
          return xaObjCoffProcTrelocs(tail(trelocs), textSz, localM, extM, pm1, cons([off, sidx, rtype], acc));
        }
      }
    }
  }
}

/** Resolve .data 64-bit relocations into (relocs . patch-map) for inline COFF ADDR64 patching. */
export function xaObjCoffProcDrelocs(drelocs: unknown, dataSz: unknown, localM: unknown, extM: unknown, patchM: unknown, acc: unknown): unknown {
  if ((drelocs === null)) {
    return cons(reverse(acc), patchM);
  } else {
    const r = head(drelocs);
    const off = xaObjDrOff(r);
    const skind = xaObjDrSkind(r);
    const sname = xaObjDrSname(r);
    const addend = xaObjDrAddend(r);
    if (((off < 0n) || ((off + 8n) > dataSz))) {
      throw new Error(("xa-obj-coff-emit: .data reloc offset out of bounds: " + al_str(off)));
    } else if ((al_eq(skind, sym("ext")) || al_equal(skind, "ext"))) {
      const sidx = (extM.get(sname) ?? null);
      if ((sidx === null)) {
        throw new Error(("xa-obj-coff-emit: undefined external .data symbol: " + sname));
      } else {
        const pm1 = xaObjCoffPatchU64(patchM, off, addend);
        return xaObjCoffProcDrelocs(tail(drelocs), dataSz, localM, extM, pm1, cons([off, sidx, 1n], acc));
      }
    } else {
      const hit = (localM.get(sname) ?? null);
      if ((hit === null)) {
        throw new Error(("xa-obj-coff-emit: undefined local .data symbol: " + sname));
      } else {
        const sidx = head(hit);
        const inl = (tail(hit) + addend);
        const pm1 = xaObjCoffPatchU64(patchM, off, inl);
        return xaObjCoffProcDrelocs(tail(drelocs), dataSz, localM, extM, pm1, cons([off, sidx, 1n], acc));
      }
    }
  }
}

/** Emit a COFF relocation table (prepending NRELOC_OVFL sentinel when count >= 65535). */
export function xaObjCoffPushRelocsLoop(rels: unknown, acc: unknown): unknown {
  if ((rels === null)) {
    return acc;
  } else {
    const r = head(rels);
    return xaObjCoffPushRelocsLoop(tail(rels), xaObjCoffPushReloc(nth(0n, r), nth(1n, r), nth(2n, r), acc));
  }
}

/** Emit a full COFF section relocation table with NRELOC_OVFL support. */
export function xaObjCoffPushRelocTbl(rels: unknown, nrels: unknown, acc: unknown): unknown {
  const a1 = ((nrels >= 65535n) ? xaObjCoffPushReloc(al_wrap((nrels + 1n)), 0n, 0n, acc) : acc);
  return xaObjCoffPushRelocsLoop(rels, a1);
}

/** Return total byte size of a COFF relocation table (including optional NRELOC_OVFL sentinel). */
export function xaObjCoffRelocTblSz(nrels: unknown): unknown {
  if ((nrels === 0n)) {
    return 0n;
  } else {
    return al_wrap((((nrels >= 65535n) ? al_wrap((nrels + 1n)) : nrels) * 10n));
  }
}

/** Emit a complete PE/COFF AMD64 .obj byte list from an x86-64 ObjBundle (with optional 16th unwind field). */
export function xaObjCoffEmit(bundle0: unknown): unknown {
  const bundle = xaObjPruneBssBundle(bundle0);
  const textPayload = xaObjBText(bundle);
  const textSz = xaObjCoffPayloadLen(textPayload);
  const dataPayload = xaObjBData(bundle);
  const dataSz = xaObjCoffPayloadLen(dataPayload);
  const bssSz = xaObjBBss(bundle);
  const trelocsIn = xaObjBTrelocs(bundle);
  const drelocsIn = xaObjBDrelocs(bundle);
  const localsIn = xaObjBLocals(bundle);
  const globalsIn = xaObjBGlobals(bundle);
  const extsIn = xaObjBExts(bundle);
  const unwIn = ((xaListLen(bundle) > 15n) ? nth(15n, bundle) : null);
  const _ = xaObjCoffCheckUnwind(unwIn, 0n, textSz);
  const unwRes = xaObjCoffBuildUnwindLoop(unwIn, null, 0n, null, 0n, null);
  const xdataBytes = nth(0n, unwRes);
  const xdataSz = nth(1n, unwRes);
  const pdataBytes = nth(2n, unwRes);
  const pdataSz = nth(3n, unwRes);
  const prelocs = nth(4n, unwRes);
  const npRels = xaListLen(prelocs);
  const gset = xaObjCoffGlobalSet(globalsIn, new Map());
  const localM = xaObjCoffIndexLocals(localsIn, new Map());
  const flocals = xaObjCoffFilterLocals(localsIn, gset, null);
  const ntRels = xaListLen(trelocsIn);
  const ndRels = xaListLen(drelocsIn);
  const sr0 = xaObjCoffPushSym(".text", 0n, 1n, 0n, 3n, 1n, null, 4n, null);
  const sa0 = xaObjCoffPushAuxSec(textSz, ntRels, 1n, nth(0n, sr0));
  const sr1 = xaObjCoffPushSym(".rdata", 0n, 2n, 0n, 3n, 1n, nth(1n, sr0), nth(2n, sr0), sa0);
  const sa1 = xaObjCoffPushAuxSec(0n, 0n, 2n, nth(0n, sr1));
  const sr2 = xaObjCoffPushSym(".data", 0n, 3n, 0n, 3n, 1n, nth(1n, sr1), nth(2n, sr1), sa1);
  const sa2 = xaObjCoffPushAuxSec(dataSz, ndRels, 3n, nth(0n, sr2));
  const sr3 = xaObjCoffPushSym(".bss", 0n, 4n, 0n, 3n, 1n, nth(1n, sr2), nth(2n, sr2), sa2);
  const sa3 = xaObjCoffPushAuxSec(bssSz, 0n, 4n, nth(0n, sr3));
  const sr4 = xaObjCoffPushSym(".xdata", 0n, 5n, 0n, 3n, 1n, nth(1n, sr3), nth(2n, sr3), sa3);
  const sa4 = xaObjCoffPushAuxSec(xdataSz, 0n, 5n, nth(0n, sr4));
  const sr5 = xaObjCoffPushSym(".pdata", 0n, 6n, 0n, 3n, 1n, nth(1n, sr4), nth(2n, sr4), sa4);
  const sa5 = xaObjCoffPushAuxSec(pdataSz, npRels, 6n, nth(0n, sr5));
  const srf = xaObjCoffPushSym("@feat.00", 0n, -1n, 0n, 3n, 0n, nth(1n, sr5), nth(2n, sr5), sa5);
  const sl = xaObjCoffEmitDefSyms(flocals, 3n, 13n, nth(1n, srf), nth(2n, srf), nth(0n, srf));
  const sg = xaObjCoffEmitDefSyms(globalsIn, 2n, nth(0n, sl), nth(1n, sl), nth(2n, sl), nth(3n, sl));
  const se = xaObjCoffEmitExtSyms(extsIn, nth(0n, sg), new Map(), nth(1n, sg), nth(2n, sg), nth(3n, sg));
  const nsyms = nth(0n, se);
  const extM = nth(1n, se);
  const strRev = nth(2n, se);
  const strSz = nth(3n, se);
  const symBytes = reverse(nth(4n, se));
  const trPair = xaObjCoffProcTrelocs(trelocsIn, textSz, localM, extM, new Map(), null);
  const trelocs = head(trPair);
  const tpatchM = tail(trPair);
  const drPair = xaObjCoffProcDrelocs(drelocsIn, dataSz, localM, extM, new Map(), null);
  const drelocs = head(drPair);
  const dpatchM = tail(drPair);
  const hdrEnd = 260n;
  const textPtr = ((textSz > 0n) ? hdrEnd : 0n);
  const afterText = al_wrap((hdrEnd + textSz));
  const trelPtr = ((ntRels > 0n) ? afterText : 0n);
  const trelSz = xaObjCoffRelocTblSz(ntRels);
  const afterTrel = al_wrap((afterText + trelSz));
  const dataOff = xaObjElfAlign(afterTrel, 4n);
  const padData = al_wrap((dataOff - afterTrel));
  const dataPtr = ((dataSz > 0n) ? dataOff : 0n);
  const afterData = al_wrap((dataOff + dataSz));
  const drelPtr = ((ndRels > 0n) ? afterData : 0n);
  const drelSz = xaObjCoffRelocTblSz(ndRels);
  const afterDrel = al_wrap((afterData + drelSz));
  const xdataOff = xaObjElfAlign(afterDrel, 4n);
  const padXdata = al_wrap((xdataOff - afterDrel));
  const xdataPtr = ((xdataSz > 0n) ? xdataOff : 0n);
  const afterXdata = al_wrap((xdataOff + xdataSz));
  const pdataOff = xaObjElfAlign(afterXdata, 4n);
  const padPdata = al_wrap((pdataOff - afterXdata));
  const pdataPtr = ((pdataSz > 0n) ? pdataOff : 0n);
  const afterPdata = al_wrap((pdataOff + pdataSz));
  const prelPtr = ((npRels > 0n) ? afterPdata : 0n);
  const prelSz = xaObjCoffRelocTblSz(npRels);
  const symPtr = al_wrap((afterPdata + prelSz));
  const outRev = (() => {
    const __th_1 = null;
    const __th_2 = xaObjCoffPushFhdr(6n, symPtr, nsyms, __th_1);
    const __th_3 = xaObjCoffPushShdr(".text", textSz, textPtr, trelPtr, ntRels, 1615855648n, __th_2);
    const __th_4 = xaObjCoffPushShdr(".rdata", 0n, 0n, 0n, 0n, 1077936192n, __th_3);
    const __th_5 = xaObjCoffPushShdr(".data", dataSz, dataPtr, drelPtr, ndRels, 3226468416n, __th_4);
    const __th_6 = xaObjCoffPushShdr(".bss", bssSz, 0n, 0n, 0n, 3226468480n, __th_5);
    const __th_7 = xaObjCoffPushShdr(".xdata", xdataSz, xdataPtr, 0n, 0n, 1076887616n, __th_6);
    const __th_8 = xaObjCoffPushShdr(".pdata", pdataSz, pdataPtr, prelPtr, npRels, 1076887616n, __th_7);
    const __th_9 = xaObjCoffPushPayloadPatched(textPayload, tpatchM, __th_8);
    const __th_10 = xaObjCoffPushRelocTbl(trelocs, ntRels, __th_9);
    const __th_11 = xaObjElfPushZeros(padData, __th_10);
    const __th_12 = xaObjCoffPushPayloadPatched(dataPayload, dpatchM, __th_11);
    const __th_13 = xaObjCoffPushRelocTbl(drelocs, ndRels, __th_12);
    const __th_14 = xaObjElfPushZeros(padXdata, __th_13);
    const __th_15 = xaObjElfPushBytesList(xdataBytes, __th_14);
    const __th_16 = xaObjElfPushZeros(padPdata, __th_15);
    const __th_17 = xaObjElfPushBytesList(pdataBytes, __th_16);
    const __th_18 = xaObjCoffPushRelocTbl(prelocs, npRels, __th_17);
    const __th_19 = xaObjElfPushBytesList(symBytes, __th_18);
    const __th_20 = xaObjElfPushU32(strSz, __th_19);
    return xaObjElfPushBytesList(reverse(strRev), __th_20);
  })();
  return reverse(outRev);
}

