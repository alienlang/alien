// [Alien pure view (ts) | 232 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x: any): string => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x: any): any => (x ? true : null); // Alien predicates return true or null (nil)
const al_or = (a: any, b: any) => (al_truthy(a) ? a : b()); // Alien `or`: first non-nil operand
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
function al_len(v: any): any { // len: strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}
function al_sub(s: any, i: any, j: any): any { // sub: byte-string slice. APPROXIMATE: a cut inside a multi-byte character decodes to U+FFFD (JS strings cannot hold raw bytes)
  if (typeof s !== "string") return s.slice(al_idx(i), al_idx(j));
  return new TextDecoder().decode(al_bytes(s).slice(al_idx(i), al_idx(j)));
}
function al_mod(a: any, b: any): any { // integer floored modulo: result has the sign of b
  if (typeof a !== "bigint" || typeof b !== "bigint") throw new TypeError("mod expects integer operands");
  if (b === 0n) throw new Error("division by zero");
  const m = a % b;
  return (m !== 0n && (m < 0n) !== (b < 0n)) ? m + b : m;
}
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** Local index of an SSA value in the current function (error when unknown). */
export function xaBeWasmLoc(name: unknown, fx: unknown): unknown {
  const i = ((fx.get("loc") ?? null).get(name) ?? null);
  if ((i === null)) {
    throw new Error(("xa-be-wasm: unknown SSA value " + al_str(name) + " in " + al_str((fx.get("name") ?? null))));
  } else {
    return i;
  }
}

/** Tagged word of SSA value name when it is a rematerialized constant (xa-be-wasm-kconst-map), else nil. */
export function xaBeWasmKconstOf(name: unknown, fx: unknown): unknown {
  const km = (fx.get("kconst") ?? null);
  if ((km === null)) {
    return null;
  } else {
    return (km.get(name) ?? null);
  }
}

/** Wasm valtype of an SSA value's local. */
export function xaBeWasmLvt(name: unknown, fx: unknown): unknown {
  const v = ((fx.get("lvt") ?? null).get(name) ?? null);
  if ((v === null)) {
    return 126n;
  } else {
    return v;
  }
}

/** Convert the value on the wasm stack from valtype `from` to valtype `to` (bit-preserving moves). */
export function xaBeWasmConv(from: unknown, to: unknown, acc: unknown): unknown {
  if ((from === to)) {
    return acc;
  } else if (((from === 127n) && (to === 126n))) {
    return cons(173n, acc);
  } else if (((from === 126n) && (to === 127n))) {
    return cons(167n, acc);
  } else if (((from === 126n) && (to === 124n))) {
    return cons(191n, acc);
  } else if (((from === 124n) && (to === 126n))) {
    return cons(189n, acc);
  } else if (((from === 126n) && (to === 125n))) {
    return cons(190n, cons(167n, acc));
  } else if (((from === 125n) && (to === 126n))) {
    return cons(172n, cons(188n, acc));
  } else if (((from === 127n) && (to === 125n))) {
    return cons(190n, acc);
  } else if (((from === 125n) && (to === 127n))) {
    return cons(188n, acc);
  } else if (((from === 124n) && (to === 125n))) {
    return cons(182n, acc);
  } else if (((from === 125n) && (to === 124n))) {
    return cons(187n, acc);
  } else if (((from === 127n) && (to === 124n))) {
    return cons(191n, cons(173n, acc));
  } else if (((from === 124n) && (to === 127n))) {
    return cons(167n, cons(189n, acc));
  } else {
    throw new Error(("xa-be-wasm: unsupported value conversion " + al_str(from) + " -> " + al_str(to)));
  }
}

/** Load an 8-byte cell at a data label (`i32.const addr; i64.load`). */
export function xaBeWasmLoadCell(lbl: unknown, acc: unknown): unknown {
  return xaObjWasmMem(41n, 3n, 0n, xaBeWasmAddr32(lbl, 0n, acc));
}

/** Decode an imm-f payload string into its IEEE-754 64-bit pattern. */
export function xaBeWasmFbits(a1: unknown): unknown {
  const sp = xaBeA64FloatSpecialBits(a1);
  if ((!(sp === null))) {
    return sp;
  } else if (al_truthy(xaAirHexImmP(a1))) {
    return xaBeA64ParseHexI64(a1);
  } else {
    return xaBeA64F64ToBits(f64(a1));
  }
}

/** Allocate a fresh data label with prefix through the cmod id counter, returning (lbl . mc). */
export function xaBeWasmNewLbl(pfx: unknown, mc: unknown): unknown {
  const lp = xaCmodNextId((mc.get("cmod") ?? null));
  const cm = tail(lp);
  return cons(xaObjSym(pfx, head(lp), cm), mapPut(mc, "cmod", cm));
}

/** Append one data IR record to the cmod data section held in mc. */
export function xaBeWasmEmitData(rec: unknown, mc: unknown): unknown {
  return mapPut(mc, "cmod", xaCmodEmitData(rec, (mc.get("cmod") ?? null)));
}

/** Push a boxed f64 constant (static 16-byte box object, tag 5) as an i64 val, deduplicated by raw bits. */
export function xaBeWasmStaticF64Box(bits: unknown, mc: unknown, acc: unknown): unknown {
  const fmap = (mc.get("f64-lbls") ?? null);
  const hit = ((fmap === null) ? null : (fmap.get(bits) ?? null));
  if ((!(hit === null))) {
    return cons(xaBeWasmAddr64(hit, 5n, acc), mc);
  } else {
    const lp = xaBeWasmNewLbl("xbw_df64_", mc);
    const lbl = head(lp);
    const mc1 = (() => {
      const __th_1 = tail(lp);
      const __th_2 = xaBeWasmEmitData([50n], __th_1);
      const __th_3 = xaBeWasmEmitData([0n, lbl], __th_2);
      const __th_4 = xaBeWasmEmitData([46n, 4312n], __th_3);
      return xaBeWasmEmitData([46n, bits], __th_4);
    })();
    const mc2 = ((fmap === null) ? mc1 : mapPut(mc1, "f64-lbls", mapPut(fmap, bits, lbl)));
    return cons(xaBeWasmAddr64(lbl, 5n, acc), mc2);
  }
}

/** Push a static string object pointer (tag 2), using the empty-string singleton for "". */
export function xaBeWasmStrConst(s: unknown, mc: unknown, acc: unknown): unknown {
  if ((al_len(s) === 0n)) {
    return cons(xaBeWasmLoadCell("rt_val_empty_str", acc), mc);
  } else {
    const pr = xaCmodInternStr(s, (mc.get("cmod") ?? null));
    const cm = tail(pr);
    const lbl = xaObjSym("xstr_", head(pr), cm);
    return cons(xaBeWasmAddr64(lbl, 2n, acc), mapPut(mc, "cmod", cm));
  }
}

/** Push an interned symbol value (loaded from its startup-initialized xsym_ slot, or rt_val_t for t). */
export function xaBeWasmSymConst(s: unknown, mc: unknown, acc: unknown): unknown {
  const low = stringDowncase(s);
  if (al_equal(low, "t")) {
    return cons(xaBeWasmLoadCell("rt_val_t", acc), mc);
  } else {
    const pr = xaCmodInternSym(low, (mc.get("cmod") ?? null));
    const cm = tail(pr);
    const lbl = xaObjSym("xsym_", head(pr), cm);
    return cons(xaBeWasmLoadCell(lbl, acc), mapPut(mc, "cmod", cm));
  }
}

/** Push an integer as a tagged val: inline fixnum or a startup-parsed BigInt slot. */
export function xaBeWasmIntVal(n: unknown, mc: unknown, acc: unknown): unknown {
  if (al_truthy(xaBeA64FixnumFits(n))) {
    return cons(xaObjWasmI64Const((n * 8n), acc), mc);
  } else {
    const pr = xaCmodInternBig(numberToString(n), (mc.get("cmod") ?? null));
    const cm = tail(pr);
    const lbl = xaObjSym("xbig_", head(pr), cm);
    return cons(xaBeWasmLoadCell(lbl, acc), mapPut(mc, "cmod", cm));
  }
}

/** Push a static typed-vector object (u8/i32/i64) built from payload as a tagged val. */
export function xaBeWasmTvecConst(kind: unknown, payload: unknown, mc: unknown, acc: unknown): unknown {
  const lp = xaBeWasmNewLbl("xbw_dtv_", mc);
  const lbl = head(lp);
  const xs = ((payload === null) ? null : xaBeA64VecToList(payload));
  const n = xaListLen(xs);
  const knum = (al_equal(kind, "u8-vec") ? 248n : (al_equal(kind, "i32-vec") ? 184n : 136n));
  const eb = (al_equal(kind, "u8-vec") ? 1n : (al_equal(kind, "i32-vec") ? 4n : 8n));
  const aligned = xaBeA64AlignUp((16n + (n * eb)), 8n);
  const hdr = (knum + (aligned * 256n));
  const mc1 = (() => {
    const __th_1 = tail(lp);
    const __th_2 = xaBeWasmEmitData([50n], __th_1);
    const __th_3 = xaBeWasmEmitData([0n, lbl], __th_2);
    const __th_4 = xaBeWasmEmitData([46n, hdr], __th_3);
    return xaBeWasmEmitData([46n, n], __th_4);
  })();
  const cm = (mc1.get("cmod") ?? null);
  const cm2 = (al_equal(kind, "u8-vec") ? xaBeA64EmitByteListData(xs, cm) : (al_equal(kind, "i32-vec") ? xaBeA64EmitI32ListData(xs, cm) : xaBeA64EmitI64ListData(xs, cm)));
  return cons(xaBeWasmAddr64(lbl, 5n, acc), mapPut(mc1, "cmod", cm2));
}

/** Push the value of a (data LABEL) operand according to its data-map kind (port of the AArch64 kit's rules). */
export function xaBeWasmDataConst(lbl: unknown, boxed: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const dm = (fx.get("dm") ?? null);
  const entry = ((dm === null) ? null : (dm.get(lbl) ?? null));
  if ((entry === null)) {
    throw new Error(("unsupported on wasm32: unresolved AIR data label " + al_str(lbl)));
  } else {
    const kind = nth(0n, entry);
    const payload = nth(1n, entry);
    if (al_equal(kind, "string")) {
      return xaBeWasmStrConst(payload, mc, acc);
    } else if (al_equal(kind, "bytes")) {
      if (stringp(payload)) {
        return xaBeWasmStrConst(payload, mc, acc);
      } else {
        return xaBeWasmStrConst(xaBeWasmBytesToStr(xaBeA64VecToList(payload), null), mc, acc);
      }
    } else if (al_equal(kind, "raw")) {
      if (numberp(payload)) {
        return cons(xaObjWasmI64Const(payload, acc), mc);
      } else if ((stringp(payload) || pairp(payload) || vecp(payload))) {
        const rmap = (mc.get("raw-lbls") ?? null);
        const rkey = ((rmap === null) ? null : ((al_truthy((fx.get("rt-p") ?? null)) ? "r:" : "u:") + al_str(lbl)));
        const hit = ((rkey === null) ? null : (rmap.get(rkey) ?? null));
        if ((!(hit === null))) {
          if (al_equal(head(hit), payload)) {
            return cons(xaBeWasmAddr64(tail(hit), 0n, acc), mc);
          } else {
            throw new Error(("xa-be-wasm: conflicting raw data payload for label " + rkey));
          }
        } else {
          const lp = xaBeWasmNewLbl("xbw_dr_", mc);
          const l2 = head(lp);
          const mc1 = tail(lp);
          const mc2 = (
            stringp(payload)
              ? mapPut(mc1, "cmod", xaBeA64EmitRawStrData(l2, payload, (mc1.get("cmod") ?? null)))
              : (() => {
                const m1 = (() => {
                  const __th_1 = mc1;
                  const __th_2 = xaBeWasmEmitData([50n], __th_1);
                  return xaBeWasmEmitData([0n, l2], __th_2);
                })();
                const cm = xaBeA64EmitByteListData(xaBeA64VecToList(payload), (m1.get("cmod") ?? null));
                return mapPut(m1, "cmod", cm);
              })()
          );
          const mc3 = ((rkey === null) ? mc2 : mapPut(mc2, "raw-lbls", mapPut(rmap, rkey, cons(payload, l2))));
          return cons(xaBeWasmAddr64(l2, 0n, acc), mc3);
        }
      } else {
        return cons(xaObjWasmI64Const(0n, acc), mc);
      }
    } else if (al_equal(kind, "symbol")) {
      return xaBeWasmSymConst(al_str(payload), mc, acc);
    } else if (al_equal(kind, "bigint")) {
      const dec = (stringp(payload) ? payload : numberToString(payload));
      const pr = xaCmodInternBig(dec, (mc.get("cmod") ?? null));
      const cm = tail(pr);
      return cons(xaBeWasmLoadCell(xaObjSym("xbig_", head(pr), cm), acc), mapPut(mc, "cmod", cm));
    } else if (al_equal(kind, "f64")) {
      const bits = xaBeWasmFbits((f64p(payload) ? f64ToStr(payload) : al_str(payload)));
      if (al_truthy(boxed)) {
        return xaBeWasmStaticF64Box(bits, mc, acc);
      } else {
        return cons(xaObjWasmI64Const(bits, acc), mc);
      }
    } else if ((al_equal(kind, "u8-vec") || al_equal(kind, "i32-vec") || al_equal(kind, "i64-vec"))) {
      return xaBeWasmTvecConst(kind, payload, mc, acc);
    } else if ((al_equal(kind, "pair") || al_equal(kind, "vec") || al_equal(kind, "map"))) {
      const pr = xaBeA64DataQuote(kind, lbl, payload, (mc.get("cmod") ?? null));
      const cm = tail(pr);
      return cons(xaBeWasmLoadCell(xaObjSym("xq_", head(pr), cm), acc), mapPut(mc, "cmod", cm));
    } else {
      return cons(xaObjWasmI64Const(7n, acc), mc);
    }
  }
}

/** Convert a list of byte integers into a byte string. */
export function xaBeWasmBytesToStr(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return bytesConcat(reverse(acc));
  } else {
    return xaBeWasmBytesToStr(tail(xs), cons(bytesByte(head(xs)), acc));
  }
}

/**
 * Push operand `op` converted to valtype `want` (126/127/124/125/123); `boxed` selects val immediates
 * (fixnum ints, boxed floats) as for h.const. Returns (acc . mc).
 */
export function xaBeWasmOp(op: unknown, want: unknown, boxed: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const tag = xaAirVOpTag(op);
  const a1 = xaAirVOpArg1(op);
  if (al_eq(tag, sym("var"))) {
    const tr = xaBeWasmTreeOf(a1, fx);
    if ((!(tr === null))) {
      return xaBeWasmEmitTree(tr, want, fx, mc, acc);
    } else {
      const kw = xaBeWasmKconstOf(a1, fx);
      if ((!(kw === null))) {
        return cons(xaBeWasmConv(126n, want, xaObjWasmI64Const(kw, acc)), mc);
      } else {
        const srm = (fx.get("slot-res") ?? null);
        const sk = ((srm === null) ? null : (srm.get(a1) ?? null));
        if ((!(sk === null))) {
          return cons(
            xaBeWasmConv(126n, want, xaObjWasmMem(41n, 3n, al_wrap((8n * sk)), xaObjWasmLocalGet((fx.get("tsb") ?? null), acc))),
            mc
          );
        } else {
          return cons(xaBeWasmConv(xaBeWasmLvt(a1, fx), want, xaObjWasmLocalGet(xaBeWasmLoc(a1, fx), acc)), mc);
        }
      }
    }
  } else if (al_eq(tag, sym("imm-i"))) {
    if (al_truthy(boxed)) {
      const r = xaBeWasmIntVal(a1, mc, acc);
      return cons(xaBeWasmConv(126n, want, head(r)), tail(r));
    } else if ((want === 127n)) {
      return cons(xaObjWasmI32Const(a1, acc), mc);
    } else if ((want === 124n)) {
      return cons(xaObjWasmF64ConstBits(xaBeA64F64ToBits(f64(a1)), acc), mc);
    } else if ((want === 125n)) {
      return cons(cons(182n, xaObjWasmF64ConstBits(xaBeA64F64ToBits(f64(a1)), acc)), mc);
    } else {
      return cons(xaObjWasmI64Const(a1, acc), mc);
    }
  } else if (al_eq(tag, sym("imm-f"))) {
    const bits = xaBeWasmFbits(a1);
    if (al_truthy(boxed)) {
      const r = xaBeWasmStaticF64Box(bits, mc, acc);
      return cons(xaBeWasmConv(126n, want, head(r)), tail(r));
    } else if ((want === 124n)) {
      return cons(xaObjWasmF64ConstBits(bits, acc), mc);
    } else if ((want === 125n)) {
      return cons(cons(182n, xaObjWasmF64ConstBits(bits, acc)), mc);
    } else if ((want === 127n)) {
      return cons(xaObjWasmI32Const(al_mod(bits, 4294967296n), acc), mc);
    } else {
      return cons(xaObjWasmI64Const(bits, acc), mc);
    }
  } else if (al_eq(tag, sym("imm-nil"))) {
    return cons(xaBeWasmConv(126n, want, xaObjWasmI64Const(7n, acc)), mc);
  } else if (al_eq(tag, sym("imm-t"))) {
    return cons(xaBeWasmConv(126n, want, xaBeWasmLoadCell("rt_val_t", acc)), mc);
  } else if (al_eq(tag, sym("imm-sym"))) {
    const r = xaBeWasmSymConst(al_str(a1), mc, acc);
    return cons(xaBeWasmConv(126n, want, head(r)), tail(r));
  } else if (al_eq(tag, sym("imm-str"))) {
    const r = xaBeWasmStrConst(a1, mc, acc);
    return cons(xaBeWasmConv(126n, want, head(r)), tail(r));
  } else if (al_eq(tag, sym("imm-data"))) {
    const r = xaBeWasmDataConst(a1, boxed, fx, mc, acc);
    return cons(xaBeWasmConv(126n, want, head(r)), tail(r));
  } else {
    throw new Error(("xa-be-wasm: unsupported operand " + al_str(op)));
  }
}

/** Push a list of operands converted to the given valtype list (raw immediates). */
export function xaBeWasmOps(ops: unknown, wants: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  if ((ops === null)) {
    return cons(acc, mc);
  } else if ((wants === null)) {
    throw new Error(("xa-be-wasm: too many call arguments in " + al_str((fx.get("name") ?? null))));
  } else {
    const r = xaBeWasmOp(head(ops), head(wants), null, fx, mc, acc);
    return xaBeWasmOps(tail(ops), tail(wants), fx, tail(r), head(r));
  }
}

/** Store the i64/f64/... value on the stack (valtype `from`) into SSA destination `name` (or its shadow slot when slot-resident). */
export function xaBeWasmSet(name: unknown, from: unknown, fx: unknown, acc: unknown): unknown {
  const srm = (fx.get("slot-res") ?? null);
  const sk = ((srm === null) ? null : (srm.get(name) ?? null));
  if ((!(sk === null))) {
    const ta = (fx.get("ta") ?? null);
    const __th_1 = xaBeWasmConv(from, 126n, acc);
    const __th_2 = xaObjWasmLocalSet(ta, __th_1);
    const __th_3 = xaObjWasmLocalGet((fx.get("tsb") ?? null), __th_2);
    const __th_4 = xaObjWasmLocalGet(ta, __th_3);
    return xaObjWasmMem(55n, 3n, al_wrap((8n * sk)), __th_4);
  } else {
    return xaObjWasmLocalSet(xaBeWasmLoc(name, fx), xaBeWasmConv(from, xaBeWasmLvt(name, fx), acc));
  }
}

/** Sign-extend the i64 on the stack to the canonical form of a narrow integer type (no-op for 64-bit types). */
export function xaBeWasmWrap(ty: unknown, acc: unknown): unknown {
  if (al_equal(ty, "i8")) {
    return cons(194n, acc);
  } else if (al_equal(ty, "i16")) {
    return cons(195n, acc);
  } else if (al_equal(ty, "i32")) {
    return cons(196n, acc);
  } else {
    return acc;
  }
}

/** Byte mask for zero-extending a narrow source type (nil for 64-bit types). */
export function xaBeWasmZmask(ty: unknown): unknown {
  if (al_equal(ty, "i8")) {
    return 255n;
  } else if (al_equal(ty, "i16")) {
    return 65535n;
  } else if (al_equal(ty, "i32")) {
    return 4294967295n;
  } else {
    return null;
  }
}

/** Byte span of one load or store of AIR memory type ty (i8/b1 1, i16 2, i32/f32 4, vec 16, else 8). */
export function xaBeWasmMemWidth(ty: unknown): unknown {
  if ((al_equal(ty, "i8") || al_equal(ty, "b1"))) {
    return 1n;
  } else if (al_equal(ty, "i16")) {
    return 2n;
  } else if ((al_equal(ty, "i32") || al_equal(ty, "f32"))) {
    return 4n;
  } else if (al_equal(ty, "vec")) {
    return 16n;
  } else {
    return 8n;
  }
}

/** Name of the outlined bounds-check helper for access width nb, or nil. */
export function xaBeWasmChkStub(nb: unknown): unknown {
  if ((nb === 1n)) {
    return "__wasm_chk1";
  } else if ((nb === 2n)) {
    return "__wasm_chk2";
  } else if ((nb === 4n)) {
    return "__wasm_chk4";
  } else if ((nb === 8n)) {
    return "__wasm_chk8";
  } else if ((nb === 16n)) {
    return "__wasm_chk16";
  } else {
    return null;
  }
}

/**
 * Turn the i64 address on the stack into a bounds-checked i32 address for an access of nb bytes. Calls the low-index
 * outlined `__wasm_chkN` helper when present, falling back to inline checking for custom widths or unit fixtures.
 */
export function xaBeWasmChkAddr(nb: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const snm = xaBeWasmChkStub(nb);
  const info = ((snm === null) ? null : xaBeWasmFnInfo(snm, mc));
  if ((!(info === null))) {
    return xaObjWasmCall(nth(0n, info), acc);
  } else {
    const ta = (fx.get("ta") ?? null);
    const lim = xaBeWasmGLim(nb);
    const __th_1 = acc;
    const __th_2 = xaObjWasmLocalTee(ta, __th_1);
    const __th_3 = xaObjWasmI64Const(4096n, __th_2);
    const __th_4 = xaObjWasmOp(125n, __th_3);
    const __th_5 = xaBeWasmChkLimit(nb, lim, __th_4);
    const __th_6 = xaBeWasmOobBr(__th_5);
    const __th_7 = xaObjWasmLocalGet(ta, __th_6);
    return xaObjWasmOp(167n, __th_7);
  }
}

/**
 * Biased form of xa-be-wasm-chk-addr: the i64 on the stack is already addr - 4096, and the checked i32 it leaves
 * is that biased value, so the access adds 4096 back through its memarg offset (xa-be-wasm-moff).
 */
export function xaBeWasmChkAddrB(nb: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const ta = (fx.get("ta") ?? null);
  const __th_1 = acc;
  const __th_2 = xaObjWasmLocalTee(ta, __th_1);
  const __th_3 = xaBeWasmChkLimit(nb, xaBeWasmGLim(nb), __th_2);
  const __th_4 = xaBeWasmOobBr(__th_3);
  const __th_5 = xaObjWasmLocalGet(ta, __th_4);
  return xaObjWasmOp(167n, __th_5);
}

/**
 * Does a load or store with offset operand off use the biased address form? Only a nonzero immediate offset folds
 * the -4096 bias into its own constant for free; the access then carries memarg offset 4096.
 */
export function xaBeWasmBiasP(off: unknown): unknown {
  return (al_eq(xaAirVOpTag(off), sym("imm-i")) && al_bool((!(xaAirVOpArg1(off) === 0n))));
}

/** Memarg offset of a load or store addressed by xa-be-wasm-addr-b / xa-be-wasm-addrx-b with offset operand off. */
export function xaBeWasmMoff(off: unknown): unknown {
  if (al_truthy(xaBeWasmBiasP(off))) {
    return 4096n;
  } else {
    return 0n;
  }
}

/** Compare addr - 4096 (on the stack) against the nb-byte access limit, from global lim when present. */
export function xaBeWasmChkLimit(nb: unknown, lim: unknown, acc: unknown): unknown {
  if ((lim === null)) {
    return xaBeWasmChkSpan(nb, xaObjWasmGlobalGet(xaBeWasmGMemlim(), acc));
  } else {
    return xaObjWasmOp(86n, xaObjWasmGlobalGet(lim, acc));
  }
}

/**
 * Branch to the function's shared memory-fault trap block (rt_wasm_oob_trap) when the i32 on the stack is nonzero:
 * a `(tbr)` placeholder that xa-obj-wasm-pp-body turns into `br_if` once the body's nesting depth is known.
 */
export function xaBeWasmOobBr(acc: unknown): unknown {
  return cons([sym("tbr")], acc);
}

/**
 * Finish the bounds compare of xa-be-wasm-chk-addr ($memlim4k is on the stack above addr - 4096): a one-byte access
 * traps on (addr - 4096) >=u $memlim4k, a wider one on (addr - 4096) >u ($memlim4k - nb).
 */
export function xaBeWasmChkSpan(nb: unknown, acc: unknown): unknown {
  if ((nb <= 1n)) {
    return xaObjWasmOp(90n, acc);
  } else {
    const __th_1 = acc;
    const __th_2 = xaObjWasmI64Const(nb, __th_1);
    const __th_3 = xaObjWasmOp(125n, __th_2);
    return xaObjWasmOp(86n, __th_3);
  }
}

/**
 * Raise the memory-fault error unless [ta, ta + n) stays inside linear memory, given that xa-be-wasm-chk-addr has just
 * accepted ta and the i64 local n holds a count already known to be <= $memlim4k (so the sum cannot wrap).
 */
export function xaBeWasmChkRange(n: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaObjWasmLocalGet((fx.get("ta") ?? null), __th_1);
  const __th_3 = xaObjWasmI64Const(4096n, __th_2);
  const __th_4 = xaObjWasmOp(125n, __th_3);
  const __th_5 = xaObjWasmLocalGet(n, __th_4);
  const __th_6 = xaObjWasmOp(124n, __th_5);
  const __th_7 = xaObjWasmGlobalGet(xaBeWasmGMemlim(), __th_6);
  const __th_8 = xaObjWasmOp(86n, __th_7);
  return xaBeWasmOobBr(__th_8);
}

/** Push the i32 address base + off (both operands, off typically immediate), checked for an nb-byte access. */
export function xaBeWasmAddr(base: unknown, off: unknown, nb: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const r0 = xaBeWasmOp(base, 126n, null, fx, mc, acc);
  const r1 = (
    (al_eq(xaAirVOpTag(off), sym("imm-i")) && (xaAirVOpArg1(off) === 0n))
      ? r0
      : (() => {
        const r = xaBeWasmOp(off, 126n, null, fx, tail(r0), head(r0));
        return cons(cons(124n, head(r)), tail(r));
      })()
  );
  return cons(xaBeWasmChkAddr(nb, fx, tail(r1), head(r1)), tail(r1));
}

/** Fold 1..4096 into a SIMD memarg: a passing biased check proves base did not wrap and fits wasm32. */
export function xaBeWasmVmemAddr(base: unknown, off: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const k = (al_eq(xaAirVOpTag(off), sym("imm-i")) ? xaAirVOpArg1(off) : 0n);
  const info = xaBeWasmFnInfo("__wasm_chk16_off", mc);
  if (((!(info === null)) && (1n <= k) && (k <= 4096n))) {
    const r = xaBeWasmOp(base, 126n, null, fx, mc, acc);
    return [xaObjWasmCall(nth(0n, info), xaObjWasmI64Const((4096n - k), head(r))), tail(r), k];
  } else {
    const r = xaBeWasmAddr(base, off, 16n, fx, mc, acc);
    return [head(r), tail(r), 0n];
  }
}

/**
 * Load/store addressing: like xa-be-wasm-addr, but a nonzero immediate offset k is pushed as k - 4096 and checked
 * biased (xa-be-wasm-chk-addr-b), saving the separate bias subtraction; pair with memarg offset xa-be-wasm-moff.
 */
export function xaBeWasmAddrB(base: unknown, off: unknown, nb: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  if (al_truthy(xaBeWasmBiasP(off))) {
    const r0 = xaBeWasmOp(base, 126n, null, fx, mc, acc);
    return cons(
      xaBeWasmChkAddrB(nb, fx, tail(r0), cons(124n, xaObjWasmI64Const((xaAirVOpArg1(off) - 4096n), head(r0)))),
      tail(r0)
    );
  } else {
    return xaBeWasmAddr(base, off, nb, fx, mc, acc);
  }
}

/** Indexed form of xa-be-wasm-addr-b: base + idx*scale + off (a zero immediate offset adds nothing). */
export function xaBeWasmAddrxB(base: unknown, idx: unknown, scale: unknown, off: unknown, nb: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const r0 = xaBeWasmOp(base, 126n, null, fx, mc, acc);
  const r1 = xaBeWasmOp(idx, 126n, null, fx, tail(r0), head(r0));
  const r2 = xaBeWasmOp(scale, 126n, null, fx, tail(r1), head(r1));
  const a2 = cons(124n, cons(126n, head(r2)));
  if (al_truthy(xaBeWasmBiasP(off))) {
    return cons(
      xaBeWasmChkAddrB(nb, fx, tail(r2), cons(124n, xaObjWasmI64Const((xaAirVOpArg1(off) - 4096n), a2))),
      tail(r2)
    );
  } else if (al_eq(xaAirVOpTag(off), sym("imm-i"))) {
    return cons(xaBeWasmChkAddr(nb, fx, tail(r2), a2), tail(r2));
  } else {
    const r3 = xaBeWasmOp(off, 126n, null, fx, tail(r2), a2);
    return cons(xaBeWasmChkAddr(nb, fx, tail(r3), cons(124n, head(r3))), tail(r3));
  }
}

/** Push the i32 address base + idx*scale + off, checked for an nb-byte access (skips `* 1` and `+ 0`). */
export function xaBeWasmAddrx(base: unknown, idx: unknown, scale: unknown, off: unknown, nb: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const r0 = xaBeWasmOp(base, 126n, null, fx, mc, acc);
  const r1 = xaBeWasmOp(idx, 126n, null, fx, tail(r0), head(r0));
  const sk = (al_eq(xaAirVOpTag(scale), sym("imm-i")) ? xaAirVOpArg1(scale) : 0n);
  const r2 = ((sk === 1n) ? r1 : ((sk === 2n) ? cons(cons(134n, xaObjWasmI64Const(1n, head(r1))), tail(r1)) : ((sk === 4n) ? cons(cons(134n, xaObjWasmI64Const(2n, head(r1))), tail(r1)) : ((sk === 8n) ? cons(cons(134n, xaObjWasmI64Const(3n, head(r1))), tail(r1)) : (() => {
    const rs = xaBeWasmOp(scale, 126n, null, fx, tail(r1), head(r1));
    return cons(cons(126n, head(rs)), tail(rs));
  })()))));
  const a2 = cons(124n, head(r2));
  const r3 = (
    (al_eq(xaAirVOpTag(off), sym("imm-i")) && (xaAirVOpArg1(off) === 0n))
      ? cons(a2, tail(r2))
      : (() => {
        const ro = xaBeWasmOp(off, 126n, null, fx, tail(r2), a2);
        return cons(cons(124n, head(ro)), tail(ro));
      })()
  );
  return cons(xaBeWasmChkAddr(nb, fx, tail(r3), head(r3)), tail(r3));
}

/** Emit a typed load from the i32 address on the stack, leaving the value in its natural valtype. */
export function xaBeWasmLoadTy(ty: unknown, acc: unknown): unknown {
  return xaBeWasmLoadTyO(ty, 0n, acc);
}

/** xa-be-wasm-load-ty with static memarg offset mo. */
export function xaBeWasmLoadTyO(ty: unknown, mo: unknown, acc: unknown): unknown {
  if (al_equal(ty, "f64")) {
    return xaObjWasmMem(43n, 3n, mo, acc);
  } else if (al_equal(ty, "f32")) {
    return xaObjWasmMem(42n, 2n, mo, acc);
  } else if (al_equal(ty, "i32")) {
    return xaObjWasmMem(52n, 2n, mo, acc);
  } else if (al_equal(ty, "i16")) {
    return xaObjWasmMem(50n, 1n, mo, acc);
  } else if (al_equal(ty, "i8")) {
    return xaObjWasmMem(48n, 0n, mo, acc);
  } else if (al_equal(ty, "b1")) {
    const __th_1 = acc;
    const __th_2 = xaObjWasmMem(45n, 0n, mo, __th_1);
    const __th_3 = xaObjWasmI32Const(0n, __th_2);
    return xaObjWasmOp(71n, __th_3);
  } else if (al_equal(ty, "vec")) {
    return xaObjWasmUleb(mo, xaObjWasmUleb(4n, xaObjWasmUleb(0n, cons(253n, acc))));
  } else {
    return xaObjWasmMem(41n, 3n, mo, acc);
  }
}

/** Emit a typed store of (i32 address, value) on the stack. */
export function xaBeWasmStoreTy(ty: unknown, acc: unknown): unknown {
  return xaBeWasmStoreTyO(ty, 0n, acc);
}

/** xa-be-wasm-store-ty with static memarg offset mo. */
export function xaBeWasmStoreTyO(ty: unknown, mo: unknown, acc: unknown): unknown {
  if (al_equal(ty, "f64")) {
    return xaObjWasmMem(57n, 3n, mo, acc);
  } else if (al_equal(ty, "f32")) {
    return xaObjWasmMem(56n, 2n, mo, acc);
  } else if (al_equal(ty, "i32")) {
    return xaObjWasmMem(62n, 2n, mo, acc);
  } else if (al_equal(ty, "i16")) {
    return xaObjWasmMem(61n, 1n, mo, acc);
  } else if (al_equal(ty, "i8")) {
    return xaObjWasmMem(60n, 0n, mo, acc);
  } else if (al_equal(ty, "b1")) {
    return xaObjWasmMem(58n, 0n, mo, acc);
  } else if (al_equal(ty, "vec")) {
    return xaObjWasmUleb(mo, xaObjWasmUleb(4n, xaObjWasmUleb(11n, cons(253n, acc))));
  } else {
    return xaObjWasmMem(55n, 3n, mo, acc);
  }
}

/** Valtype produced by xa-be-wasm-load-ty for an AIR memory type. */
export function xaBeWasmMemVt(ty: unknown): unknown {
  if (al_equal(ty, "f64")) {
    return 124n;
  } else if (al_equal(ty, "f32")) {
    return 125n;
  } else if (al_equal(ty, "b1")) {
    return 127n;
  } else if (al_equal(ty, "vec")) {
    return 123n;
  } else {
    return 126n;
  }
}

/** Extract the AIR type name of an (imm-type T) first operand, or nil. */
export function xaBeWasmImmType(args: unknown): unknown {
  if ((pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")))) {
    return xaBeWasmTyname(xaAirVOpArg1(head(args)));
  } else {
    return null;
  }
}

/** Look up a callable function's record (idx param-air-types ret-air-types var-results-p) by AIR name. */
export function xaBeWasmFnInfo(name: unknown, mc: unknown): unknown {
  return ((mc.get("fns") ?? null).get(name) ?? null);
}

/** Allocate (or reuse) the table slot of the closure thunk for function `name`, returning (slot . mc). */
export function xaBeWasmThunkSlot(name: unknown, mc: unknown): unknown {
  const hit = ((mc.get("thunks") ?? null).get(name) ?? null);
  if ((!(hit === null))) {
    return cons(hit, mc);
  } else if ((xaBeWasmFnInfo(name, mc) === null)) {
    throw new Error(("xa-be-wasm: address of unknown function " + al_str(name)));
  } else {
    const k = al_wrap(((mc.get("nthunk") ?? null) + 1n));
    return cons(
      k,
      (() => {
        const __th_1 = mc;
        const __th_2 = xaBeWasmMput("nthunk", k, __th_1);
        const __th_3 = xaBeWasmMput("thunks", mapPut((mc.get("thunks") ?? null), name, k), __th_2);
        return xaBeWasmMput("thunk-ord", cons(name, (mc.get("thunk-ord") ?? null)), __th_3);
      })()
    );
  }
}

/** Resolve a code label (xfn_N / runtime routine label) to its AIR function name, or nil for data labels. */
export function xaBeWasmCodeLblName(lbl: unknown, mc: unknown): unknown {
  const nm = ((mc.get("lbl2name") ?? null).get(lbl) ?? null);
  if ((!(nm === null))) {
    return nm;
  } else if ((!(xaBeWasmFnInfo(lbl, mc) === null))) {
    return lbl;
  } else {
    return null;
  }
}

/** Spill the given val names to their shadow slots (skipping slot-resident vals, already written on definition). */
export function xaBeWasmSpill(names: unknown, fx: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return acc;
  } else {
    const nm = head(names);
    const srm = (fx.get("slot-res") ?? null);
    if (((!(srm === null)) && (!((srm.get(nm) ?? null) === null)))) {
      return xaBeWasmSpill(tail(names), fx, acc);
    } else {
      const k = ((fx.get("slots") ?? null).get(nm) ?? null);
      return xaBeWasmSpill(tail(names), fx, (() => {
        const __th_1 = acc;
        const __th_2 = xaObjWasmLocalGet((fx.get("tsb") ?? null), __th_1);
        const __th_3 = xaObjWasmLocalGet(xaBeWasmLoc(nm, fx), __th_2);
        return xaObjWasmMem(55n, 3n, al_wrap((8n * k)), __th_3);
      })());
    }
  }
}

/** Reload the given val names from their shadow slots (skipping slot-resident vals, always read directly from their slot). */
export function xaBeWasmReload(names: unknown, fx: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return acc;
  } else {
    const nm = head(names);
    const srm = (fx.get("slot-res") ?? null);
    if (((!(srm === null)) && (!((srm.get(nm) ?? null) === null)))) {
      return xaBeWasmReload(tail(names), fx, acc);
    } else {
      const k = ((fx.get("slots") ?? null).get(nm) ?? null);
      return xaBeWasmReload(tail(names), fx, (() => {
        const __th_1 = acc;
        const __th_2 = xaObjWasmLocalGet((fx.get("tsb") ?? null), __th_1);
        const __th_3 = xaObjWasmMem(41n, 3n, al_wrap((8n * k)), __th_2);
        return xaObjWasmLocalSet(xaBeWasmLoc(nm, fx), __th_3);
      })());
    }
  }
}

/** True when at least one name in `names` is NOT slot-resident (needs local spill/reload around a safepoint). */
export function xaBeWasmAnyLocalValP(names: unknown, fx: unknown): unknown {
  const srm = (fx.get("slot-res") ?? null);
  return xaBeWasmAnyLocalValLoop(names, srm);
}

/** Tail-recursive check of xa-be-wasm-any-local-val-p. */
export function xaBeWasmAnyLocalValLoop(names: unknown, srm: unknown): unknown {
  if ((names === null)) {
    return null;
  } else if (((srm === null) || ((srm.get(head(names)) ?? null) === null))) {
    return true;
  } else {
    return xaBeWasmAnyLocalValLoop(tail(names), srm);
  }
}

/** Val names live across the safepoint at (bi, ii). */
export function xaBeWasmAcross(bi: unknown, ii: unknown, fx: unknown): unknown {
  return ((fx.get("across") ?? null).get(al_wrap((al_wrap((bi * 100000n)) + ii))) ?? null);
}

/**
 * The names of xs to spill at safepoint (bi, ii): those whose slot does not already hold their current local value
 * on every path there (xa-be-wasm-ssync-skip), in order.
 */
export function xaBeWasmUnsynced(bi: unknown, ii: unknown, xs: unknown, fx: unknown): unknown {
  const sk = ((fx.get("ssync") ?? null).get(al_wrap((al_wrap((bi * 100000n)) + ii))) ?? null);
  if ((sk === null)) {
    return xs;
  } else {
    return xaBeWasmSsyncDrop(xs, sk, null);
  }
}

/** Names of xs that set map sk does not hold, in order. */
export function xaBeWasmSsyncDrop(xs: unknown, sk: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else if (((sk.get(head(xs)) ?? null) === null)) {
    return xaBeWasmSsyncDrop(tail(xs), sk, cons(head(xs), acc));
  } else {
    return xaBeWasmSsyncDrop(tail(xs), sk, acc);
  }
}

/** Store each operand (as an i64 word) into consecutive stage slots starting at frame slot K. */
export function xaBeWasmStage(args: unknown, j: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  if ((args === null)) {
    return cons(acc, mc);
  } else {
    const a0 = xaObjWasmLocalGet((fx.get("tsb") ?? null), acc);
    const r = xaBeWasmOp(head(args), 126n, null, fx, mc, a0);
    const a1 = xaObjWasmMem(55n, 3n, al_wrap((8n * al_wrap(((fx.get("K") ?? null) + j)))), head(r));
    return xaBeWasmStage(tail(args), al_wrap((j + 1n)), fx, tail(r), a1);
  }
}

/** Push the i32 argv pointer of the stage area. */
export function xaBeWasmArgv32(fx: unknown, acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaObjWasmLocalGet((fx.get("tsb") ?? null), __th_1);
  const __th_3 = xaObjWasmI32Const(al_wrap((8n * (fx.get("K") ?? null))), __th_2);
  return xaObjWasmOp(106n, __th_3);
}

/** Clear expired stage roots after their consumer returns, without disturbing the primary result. */
export function xaBeWasmClearStage(n: unknown, fx: unknown, acc: unknown): unknown {
  if ((n <= 0n)) {
    return acc;
  } else {
    const __th_1 = acc;
    const __th_2 = xaBeWasmArgv32(fx, __th_1);
    const __th_3 = xaObjWasmI32Const(0n, __th_2);
    const __th_4 = xaObjWasmI32Const(al_wrap((n * 8n)), __th_3);
    return xaObjWasmMemoryFill(__th_4);
  }
}

/** Store received results: primary (valtype pvt, or none) into dst 0, extras from $mv globals. */
export function xaBeWasmRecv(dsts: unknown, pvt: unknown, fixedN: unknown, fx: unknown, acc: unknown): unknown {
  if ((dsts === null)) {
    if ((pvt === null)) {
      return acc;
    } else {
      return xaObjWasmDrop(acc);
    }
  } else {
    const a0 = (
      (pvt === null)
        ? xaBeWasmSet(xaAirVDstName(head(dsts)), 126n, fx, xaObjWasmI64Const(7n, acc))
        : xaBeWasmSet(xaAirVDstName(head(dsts)), pvt, fx, acc)
    );
    return xaBeWasmRecvExtra(tail(dsts), 1n, fixedN, fx, a0);
  }
}

/** Receive extra results k.. from $mv_k (guarded by $mvn unless the callee has a fixed result count > k). */
export function xaBeWasmRecvExtra(dsts: unknown, k: unknown, fixedN: unknown, fx: unknown, acc: unknown): unknown {
  if (((dsts === null) || (k > 7n))) {
    return acc;
  } else {
    const nm = xaAirVDstName(head(dsts));
    const a1 = (
      ((!(fixedN === null)) && (fixedN > k))
        ? xaObjWasmGlobalGet(xaBeWasmGMv(k), acc)
        : (() => {
          const __th_1 = acc;
          const __th_2 = xaObjWasmGlobalGet(xaBeWasmGMvn(), __th_1);
          const __th_3 = xaObjWasmI32Const(k, __th_2);
          const __th_4 = xaObjWasmOp(74n, __th_3);
          const __th_5 = xaObjWasmIf(126n, __th_4);
          const __th_6 = xaObjWasmGlobalGet(xaBeWasmGMv(k), __th_5);
          const __th_7 = xaObjWasmElse(__th_6);
          const __th_8 = xaObjWasmI64Const(7n, __th_7);
          return xaObjWasmEnd(__th_8);
        })()
    );
    return xaBeWasmRecvExtra(tail(dsts), al_wrap((k + 1n)), fixedN, fx, xaBeWasmSet(nm, 126n, fx, a1));
  }
}

/** Require explicit, fixed-arity returns; tail forwarding still uses the legacy result ABI. */
export function xaBeWasmNativeRetsP(blks: unknown, i: unknown, n: unknown): unknown {
  if ((i >= xaAirVNblks(blks))) {
    return true;
  } else {
    const tm = xaAirBlkTerm(xaAirVBlkAt(blks, i));
    const op = al_str(xaAirTermOp(tm));
    return (
      al_truthy((al_equal(op, "ret") ? al_bool((n === xaListLen(xaAirTermArgs(tm)))) : (
        al_equal(op, "br") ||
        (
          al_equal(op, "jump") ||
          (al_equal(op, "switch") || (al_equal(op, "trap") || al_equal(op, "unreachable")))
        )
      )))
        ? xaBeWasmNativeRetsP(blks, al_wrap((i + 1n)), n)
        : null
    );
  }
}

/** Plan stack pops in reverse order; also collect destinations that need nil padding. */
export function xaBeWasmNativePops(vts: unknown, ds: unknown, acc: unknown): unknown {
  if ((vts === null)) {
    return cons(acc, ds);
  } else {
    return xaBeWasmNativePops(tail(vts), ((ds === null) ? null : tail(ds)), cons([head(vts), ((ds === null) ? null : xaAirVDstName(head(ds)))], acc));
  }
}

/** Consume native results before any safepoint, rooting tagged results exactly as for single-result calls. */
export function xaBeWasmNativeRecv(pops: unknown, fx: unknown, acc: unknown): unknown {
  if ((pops === null)) {
    return acc;
  } else {
    const p = head(pops);
    return xaBeWasmNativeRecv(tail(pops), fx, ((nth(1n, p) === null) ? xaObjWasmDrop(acc) : xaBeWasmSet(nth(1n, p), head(p), fx, acc)));
  }
}

/** Pad missing fixed results without reading or mutating the legacy multiple-value state. */
export function xaBeWasmNativePad(ds: unknown, k: unknown, fx: unknown, acc: unknown): unknown {
  if (((ds === null) || (k > 7n))) {
    return acc;
  } else {
    return xaBeWasmNativePad(tail(ds), al_wrap((k + 1n)), fx, xaBeWasmSet(xaAirVDstName(head(ds)), 126n, fx, xaObjWasmI64Const(7n, acc)));
  }
}

/** Stash typed extra results into the legacy globals, leaving the primary result on the stack. */
export function xaBeWasmNativeToMv(vts: unknown, k: unknown, acc: unknown): unknown {
  if ((k <= 0n)) {
    return acc;
  } else {
    return xaBeWasmNativeToMv(tail(vts), al_wrap((k - 1n)), xaObjWasmGlobalSet(xaBeWasmGMv(k), xaBeWasmConv(head(vts), 126n, acc)));
  }
}

/** Bridge native results at legacy tail calls, closure thunks, and generated entry points. */
export function xaBeWasmCallLegacy(info: unknown, acc: unknown): unknown {
  if ((!(al_truthy(nth(4n, info))))) {
    return acc;
  } else {
    const vts = xaBeWasmInfoRvts(info);
    const n = xaListLen(vts);
    const __th_1 = acc;
    const __th_2 = xaBeWasmNativeToMv(reverse(vts), al_wrap((n - 1n)), __th_1);
    const __th_3 = xaObjWasmI32Const(n, __th_2);
    return xaObjWasmGlobalSet(xaBeWasmGMvn(), __th_3);
  }
}

/** Actual Wasm result vector of a callable, including all fixed native results when enabled. */
export function xaBeWasmInfoRvts(info: unknown): unknown {
  if (al_truthy(nth(4n, info))) {
    return xaBeWasmTysToVts(nth(2n, info), null);
  } else {
    return xaBeWasmResVts(nth(2n, info));
  }
}

/** Wasm param valtypes of a callable record. */
export function xaBeWasmInfoPvts(info: unknown): unknown {
  return xaBeWasmTysToVts(nth(1n, info), null);
}

/** Map a list of AIR types to valtypes. */
export function xaBeWasmTysToVts(tys: unknown, acc: unknown): unknown {
  if ((tys === null)) {
    return reverse(acc);
  } else {
    return xaBeWasmTysToVts(tail(tys), cons(xaBeWasmVt(head(tys)), acc));
  }
}

/** Wasm primary result valtype of a callable record (nil when void). */
export function xaBeWasmInfoRvt(info: unknown): unknown {
  const rs = nth(2n, info);
  if ((rs === null)) {
    return null;
  } else {
    return xaBeWasmVt(head(rs));
  }
}

/** Fixed result count of a callable record (nil when var-results). */
export function xaBeWasmInfoNres(info: unknown): unknown {
  if (al_truthy(nth(3n, info))) {
    return null;
  } else {
    return xaListLen(nth(2n, info));
  }
}

/** Is runtime routine `nm` called with the variadic (argc, argv) ABI? */
export function xaBeWasmVariadicP(nm: unknown, mc: unknown): unknown {
  const info = xaBeWasmFnInfo(nm, mc);
  return (
    (!(info === null))
      ? (al_truthy(xaBeA64RtVariadicP(nm)) ? al_bool((xaListLen(nth(1n, info)) === 2n)) : null)
      : null
  );
}

/**
 * Emit a non-tail call to callable `nm` with operands `cargs` (variadic runtime ABI staged in frame slots).
 * Leaves the primary result on the stack; returns (acc mc pvt info).
 */
export function xaBeWasmEmitCallCore(nm: unknown, cargs: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const info = xaBeWasmFnInfo(nm, mc);
  if ((info === null)) {
    throw new Error(("unsupported on wasm32: call to unknown function " + al_str(nm)));
  } else if (al_truthy(xaBeWasmVariadicP(nm, mc))) {
    const r = xaBeWasmStage(cargs, 0n, fx, mc, acc);
    const a1 = (() => {
      const __th_1 = head(r);
      const __th_2 = xaObjWasmI64Const(xaListLen(cargs), __th_1);
      const __th_3 = xaBeWasmArgv32(fx, __th_2);
      const __th_4 = xaObjWasmOp(173n, __th_3);
      return xaObjWasmCall(nth(0n, info), __th_4);
    })();
    return [xaBeWasmClearStage(xaListLen(cargs), fx, a1), tail(r), xaBeWasmInfoRvt(info), info];
  } else {
    const pv = xaBeWasmInfoPvts(info);
    const _ = (
      (!(xaListLen(pv) === xaListLen(cargs)))
        ? (() => { throw new Error(("xa-be-wasm: arity mismatch calling " + (al_str(nm) + (" from " + al_str((fx.get("name") ?? null)))))); })()
        : true
    );
    const r = xaBeWasmOps(cargs, pv, fx, mc, acc);
    return [xaObjWasmCall(nth(0n, info), head(r)), tail(r), xaBeWasmInfoRvt(info), info];
  }
}

/** Lower call / call.u / call.rt: inline hot writable/nursery probes when eligible, else spill, call, receive, reload. */
export function xaBeWasmEmitCall(ins: unknown, bi: unknown, ii: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const inl = xaBeWasmEmitCallInline(ins, bi, fx, mc, acc);
  if ((!(inl === null))) {
    return inl;
  } else {
    const args = xaAirInstArgs(ins);
    const nm = xaAirVCalleeName(args);
    const sp = xaBeWasmSafepointP(ins, (mc.get("nogc") ?? null));
    const xs = (al_truthy(sp) ? xaBeWasmAcross(bi, ii, fx) : null);
    const a0 = xaBeWasmSpill(xaBeWasmUnsynced(bi, ii, xs, fx), fx, acc);
    const cr = xaBeWasmEmitCallCore(nm, tail(args), fx, mc, a0);
    const info = nth(3n, cr);
    const ds = xaAirInstDsts(ins);
    const a1 = (
      al_truthy(nth(4n, info))
        ? (() => {
          const p = xaBeWasmNativePops(xaBeWasmInfoRvts(info), ds, null);
          return xaBeWasmNativePad(tail(p), xaBeWasmInfoNres(info), fx, xaBeWasmNativeRecv(head(p), fx, nth(0n, cr)));
        })()
        : xaBeWasmRecv(ds, nth(2n, cr), xaBeWasmInfoNres(info), fx, nth(0n, cr))
    );
    return cons(xaBeWasmReload(xs, fx, a1), nth(1n, cr));
  }
}

/** Push the closure-call operands (env, argv, argc, table index) for closure operand `clo` with staged args. */
export function xaBeWasmCloCallee(clo: unknown, argc: unknown, tailP: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const r = xaBeWasmOp(clo, 126n, null, fx, mc, acc);
  const ta = (fx.get("ta") ?? null);
  const a1 = xaBeWasmAsm(
    head(r),
    ltee(ta),
    i64(7n),
    op(131n),
    i64(4n),
    op(82n),
    if_(64n),
    call(nth(0n, xaBeWasmFnInfo("rt_err_notfn", mc))),
    unreach(),
    end(),
    lget(ta),
    xaBeWasmCloArgv(tailP, fx),
    i32(argc),
    xaBeWasmLoadCloIndex(ta, fx, mc)
  );
  return cons(a1, tail(r));
}

/** Tail calls use a dedicated handoff buffer; ordinary calls retain their counted shadow frame. */
export function xaBeWasmCloArgv(tailP: unknown, fx: unknown, acc: unknown): unknown {
  if (al_truthy(tailP)) {
    return xaBeWasmAddr32("rt_wasm_tail_argv", 0n, acc);
  } else {
    return xaBeWasmArgv32(fx, acc);
  }
}

/** Lower call.clo / h.mv.call through the uniform closure signature. */
export function xaBeWasmEmitCallClo(ins: unknown, bi: unknown, ii: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const cargs = tail(args);
  const xs = xaBeWasmAcross(bi, ii, fx);
  const a0 = xaBeWasmSpill(xaBeWasmUnsynced(bi, ii, xs, fx), fx, acc);
  const r1 = xaBeWasmStage(cargs, 0n, fx, mc, a0);
  const r2 = xaBeWasmCloCallee(head(args), xaListLen(cargs), null, fx, tail(r1), head(r1));
  const a3 = xaObjWasmCallIndirect(xaBeWasmCloType(), head(r2));
  const a4 = xaBeWasmRecv(xaAirInstDsts(ins), 126n, null, fx, xaBeWasmClearStage(xaListLen(cargs), fx, a3));
  return cons(xaBeWasmReload(xs, fx, a4), tail(r2));
}

/** Lower l.alloc: outlined bump fast path via `__wasm_alloc_hdr` (empty live-set) or `__wasm_try_alloc`, storing hdr. */
export function xaBeWasmEmitAlloc(ins: unknown, bi: unknown, ii: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const opN = nth(0n, args);
  const opH = nth(1n, args);
  const xs = xaBeWasmAcross(bi, ii, fx);
  const ta = (fx.get("ta") ?? null);
  const tb = (fx.get("tb") ?? null);
  const immP = xaBeWasmAllocImmP(opN);
  const tryInfo = xaBeWasmFnInfo("__wasm_try_alloc", mc);
  const hdrInfo = xaBeWasmFnInfo("__wasm_alloc_hdr", mc);
  const slowIdx = nth(0n, xaBeWasmFnInfo("rt_alloc_slow", mc));
  if ((al_truthy(immP) &&
    al_eq(xaAirVOpTag(opH), sym("imm-i")) &&
    (!(al_truthy(xaBeWasmAnyLocalValP(xs, fx)))) &&
    (!(hdrInfo === null)))) {
    const sz = xaBeWasmAlign(xaAirVOpArg1(opN), 8n);
    const r1 = xaBeWasmOp(opH, 126n, null, fx, mc, xaObjWasmI64Const(sz, acc));
    return cons(
      xaBeWasmSet(xaAirVDstName(head(xaAirInstDsts(ins))), 126n, fx, xaObjWasmCall(nth(0n, hdrInfo), head(r1))),
      tail(r1)
    );
  } else {
    const r0 = (
      al_truthy(immP)
        ? (() => {
          const sz = xaBeWasmAlign(xaAirVOpArg1(opN), 8n);
          if ((!(tryInfo === null))) {
            return cons(
              xaBeWasmAsm(
                acc,
                i64(sz),
                call(nth(0n, tryInfo)),
                ltee(tb),
                op(80n),
                if_(64n),
                xaBeWasmSpill(xaBeWasmUnsynced(bi, ii, xs, fx), fx),
                i64(sz),
                call(slowIdx),
                lset(tb),
                xaBeWasmReload(xs, fx),
                end(),
                lget(tb)
              ),
              mc
            );
          } else {
            return cons(
              xaBeWasmAsm(
                acc,
                gget(xaBeWasmGHp()),
                i64(sz),
                op(124n),
                ltee(ta),
                gget(xaBeWasmGHl()),
                op(88n),
                gget(xaBeWasmGGcStress()),
                op(69n),
                op(113n),
                if_(126n),
                gget(xaBeWasmGHp()),
                lget(ta),
                gset(xaBeWasmGHp()),
                else_(),
                xaBeWasmSpill(xaBeWasmUnsynced(bi, ii, xs, fx), fx),
                i64(sz),
                call(slowIdx),
                xaBeWasmReload(xs, fx),
                end()
              ),
              mc
            );
          }
        })()
        : (() => {
          const a1 = xaBeWasmSpill(xaBeWasmUnsynced(bi, ii, xs, fx), fx, acc);
          const r = xaBeWasmOp(opN, 126n, null, fx, mc, a1);
          return cons(
            xaBeWasmReload(xs, fx, xaObjWasmCall(nth(0n, xaBeWasmFnInfo("rt_alloc", mc)), head(r))),
            tail(r)
          );
        })()
    );
    const a2 = xaBeWasmAsm(head(r0), ltee(tb), op(167n));
    const r3 = xaBeWasmOp(opH, 126n, null, fx, tail(r0), a2);
    const a4 = xaBeWasmAsm(head(r3), mem(55n, 3n, 0n), lget(tb));
    return cons(xaBeWasmSet(xaAirVDstName(head(xaAirInstDsts(ins))), 126n, fx, a4), tail(r3));
  }
}

/** Lower l.alloc.fill N HDR v: allocate through rt_alloc, store the header, then fill and barrier via rt_wasm_alloc_fill. */
export function xaBeWasmEmitAllocFill(ins: unknown, bi: unknown, ii: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const opN = nth(0n, args);
  const opH = nth(1n, args);
  const opV = nth(2n, args);
  const xs = xaBeWasmAcross(bi, ii, fx);
  const tb = (fx.get("tb") ?? null);
  const vfill = (
    al_eq(xaAirVOpTag(opV), sym("var"))
      ? xaBeWasmValP(xaAirVOpArg1(opV), (fx.get("lvtbl") ?? null))
      : null
  );
  const wbs = (
    (al_eq(xaAirVOpTag(opH), sym("imm-i")) && (al_mod(xaAirVOpArg1(opH), 256n) === 104n))
      ? 16n
      : 8n
  );
  const a1 = xaBeWasmSpill(xaBeWasmUnsynced(bi, ii, xs, fx), fx, acc);
  const r1 = xaBeWasmOp(opN, 126n, null, fx, mc, a1);
  const a2 = (() => {
    const __th_1 = head(r1);
    const __th_2 = xaObjWasmCall(nth(0n, xaBeWasmFnInfo("rt_alloc", mc)), __th_1);
    const __th_3 = xaBeWasmReload(xs, fx, __th_2);
    const __th_4 = xaObjWasmLocalTee(tb, __th_3);
    return xaObjWasmOp(167n, __th_4);
  })();
  const r2 = xaBeWasmOp(opH, 126n, null, fx, tail(r1), a2);
  const a3 = xaObjWasmLocalGet(tb, xaObjWasmMem(55n, 3n, 0n, head(r2)));
  const r3 = xaBeWasmOp(opN, 126n, null, fx, tail(r2), a3);
  const r4 = xaBeWasmOp(opV, 126n, vfill, fx, tail(r3), head(r3));
  const a5 = (() => {
    const __th_1 = head(r4);
    const __th_2 = xaObjWasmI64Const(wbs, __th_1);
    const __th_3 = xaObjWasmI64Const((al_truthy(vfill) ? 1n : 0n), __th_2);
    const __th_4 = xaObjWasmCall(nth(0n, xaBeWasmFnInfo("rt_wasm_alloc_fill", tail(r4))), __th_3);
    return xaObjWasmLocalGet(tb, __th_4);
  })();
  return cons(xaBeWasmSet(xaAirVDstName(head(xaAirInstDsts(ins))), 126n, fx, a5), tail(r4));
}

/** Lower h.clo.new: static closure for capture-free functions, else rt_alloc_clo + capture stores with barriers. */
export function xaBeWasmEmitCloNew(ins: unknown, bi: unknown, ii: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const fname = xaAirVCalleeName(args);
  const envs = tail(args);
  const dname = xaAirVDstName(head(xaAirInstDsts(ins)));
  if ((envs === null)) {
    const clbl = xaBeA64CloLbl(fname, (fx.get("flm") ?? null));
    if ((clbl === null)) {
      throw new Error(("unsupported on wasm32: unknown builtin closure " + al_str(fname)));
    } else {
      return cons(xaBeWasmSet(dname, 126n, fx, xaBeWasmAddr64(clbl, 4n, acc)), mc);
    }
  } else {
    const nenv = xaListLen(envs);
    const h = ((fx.get("flm") ?? null).get(fname) ?? null);
    const arity = ((h === null) ? 0n : nth(2n, h));
    const tnm = (
      ((!(xaBeWasmFnInfo(fname, mc) === null)) || (h === null))
        ? fname
        : xaBeWasmCodeLblName(nth(0n, h), mc)
    );
    const tfnm = ((tnm === null) ? fname : tnm);
    const xs = xaBeWasmAcross(bi, ii, fx);
    const tb = (fx.get("tb") ?? null);
    const a1 = (() => {
      const __th_1 = acc;
      const __th_2 = xaBeWasmSpill(xaBeWasmUnsynced(bi, ii, xs, fx), fx, __th_1);
      const __th_3 = cons([sym("tslot"), tfnm], __th_2);
      const __th_4 = xaObjWasmI64Const(arity, __th_3);
      const __th_5 = xaObjWasmI64Const(nenv, __th_4);
      const __th_6 = xaObjWasmI64Const(7n, __th_5);
      const __th_7 = xaObjWasmCall(nth(0n, xaBeWasmFnInfo("rt_alloc_clo", mc)), __th_6);
      const __th_8 = xaBeWasmReload(xs, fx, __th_7);
      return xaObjWasmLocalSet(tb, __th_8);
    })();
    const r = xaBeWasmCloFill(envs, 0n, fx, mc, a1);
    return cons(xaBeWasmSet(dname, 126n, fx, xaObjWasmLocalGet(tb, head(r))), tail(r));
  }
}

/** Store closure captures at tagged offset 36+8i through `rt_rem_slot` (which stores and records 2-gen/arena barriers). */
export function xaBeWasmCloFill(envs: unknown, i: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  if ((envs === null)) {
    return cons(acc, mc);
  } else {
    const tb = (fx.get("tb") ?? null);
    const off = al_wrap((36n + al_wrap((8n * i))));
    const a0 = (() => {
      const __th_1 = acc;
      const __th_2 = xaObjWasmLocalGet(tb, __th_1);
      const __th_3 = xaObjWasmI64Const(off, __th_2);
      return xaObjWasmOp(124n, __th_3);
    })();
    const r = xaBeWasmOp(head(envs), 126n, null, fx, mc, a0);
    const a2 = xaObjWasmCall(nth(0n, xaBeWasmFnInfo("rt_rem_slot", mc)), head(r));
    return xaBeWasmCloFill(tail(envs), al_wrap((i + 1n)), fx, tail(r), a2);
  }
}

/** Push both operands of a binary op converted to valtype vt. */
export function xaBeWasmOp2(args: unknown, vt: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const r0 = xaBeWasmOp(nth(0n, args), vt, null, fx, mc, acc);
  return xaBeWasmOp(nth(1n, args), vt, null, fx, tail(r0), head(r0));
}

/** Lower a two-operand integer ALU op (delegates to `xa-be-wasm-push-alu` for `& 0xffffffff` and `+/- 0` peepholes). */
export function xaBeWasmAlu(ins: unknown, op64: unknown, op32: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const dn = xaAirVDstName(head(xaAirInstDsts(ins)));
  const r = xaBeWasmPushAlu(ins, op64, op32, fx, mc, acc);
  return cons(xaBeWasmSet(dn, nth(2n, r), fx, nth(0n, r)), nth(1n, r));
}

/** Operand valtype used for an integer compare (i32 when an operand is a b1 value). */
export function xaBeWasmCmpVt(args: unknown, fx: unknown): unknown {
  const a = nth(0n, args);
  const b = nth(1n, args);
  if (((al_eq(xaAirVOpTag(a), sym("var")) && (xaBeWasmLvt(xaAirVOpArg1(a), fx) === 127n)) ||
    (al_eq(xaAirVOpTag(b), sym("var")) && (xaBeWasmLvt(xaAirVOpArg1(b), fx) === 127n)))) {
    return 127n;
  } else {
    return 126n;
  }
}

/** Lower an integer compare producing b1 (uses `xa-be-wasm-push-cmp` for 1-byte `i64.eqz`/`i32.eqz`). */
export function xaBeWasmCmp(ins: unknown, op64: unknown, op32: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const r = xaBeWasmPushCmp(al_str(xaAirInstOp(ins)), xaAirInstArgs(ins), null, fx, mc, acc);
  const dn = xaAirVDstName(head(xaAirInstDsts(ins)));
  return cons(xaBeWasmSet(dn, 127n, fx, head(r)), tail(r));
}

/** Lower l.shl/l.shr/l.sar with the AArch64 kit's narrow-type semantics (pre-extend for right shifts, re-wrap). */
export function xaBeWasmShift(ins: unknown, kind: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const d = head(xaAirInstDsts(ins));
  const dt = xaBeWasmTyname(xaAirVDstType(d));
  const r0 = xaBeWasmOp(nth(0n, args), 126n, null, fx, mc, acc);
  const zm = xaBeWasmZmask(dt);
  const a1 = ((al_equal(kind, "shr") && (!(zm === null))) ? cons(131n, xaObjWasmI64Const(zm, head(r0))) : head(r0));
  const r1 = xaBeWasmOp(nth(1n, args), 126n, null, fx, tail(r0), a1);
  const opc = (al_equal(kind, "shl") ? 134n : (al_equal(kind, "shr") ? 136n : 135n));
  return cons(xaBeWasmSet(xaAirVDstName(d), 126n, fx, xaBeWasmWrap(dt, cons(opc, head(r1)))), tail(r1));
}

/** Detect signed overflow by shifting the wrapped product back, avoiding division for positive powers of two. */
export function xaBeWasmMulPow2Ovf(ins: unknown, k: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const r = xaBeWasmOp(head(xaAirInstArgs(ins)), 126n, null, fx, mc, acc);
  const ds = xaAirInstDsts(ins);
  const x = (fx.get("ta") ?? null);
  const p = (fx.get("tc") ?? null);
  const a = xaBeWasmAsm(head(r), ltee(x), i64(k), op(134n), ltee(p), i64(k), op(135n), lget(x), op(82n));
  const a1 = ((tail(ds) === null) ? xaObjWasmDrop(a) : xaBeWasmSet(xaAirVDstName(nth(1n, ds)), 127n, fx, a));
  return cons(xaBeWasmSet(xaAirVDstName(head(ds)), 126n, fx, xaObjWasmLocalGet(p, a1)), tail(r));
}

/** Avoid the generic multiply/divide overflow check for hot fixnum boxing and other constant shifts. */
export function xaBeWasmMulOvf(ins: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const b = nth(1n, xaAirInstArgs(ins));
  const k = (al_eq(xaAirVOpTag(b), sym("imm-i")) ? xaAirOptU64Pow2Exp(xaAirVOpArg1(b)) : -1n);
  if (((k > 0n) && (k < 63n))) {
    return xaBeWasmMulPow2Ovf(ins, k, fx, mc, acc);
  } else {
    return xaBeWasmOvf(ins, "mul", fx, mc, acc);
  }
}

/** Lower overflow-checked and carry ops producing (result, flag). */
export function xaBeWasmOvf(ins: unknown, kind: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const dsts = xaAirInstDsts(ins);
  const rn = xaAirVDstName(nth(0n, dsts));
  const fn0 = ((xaListLen(dsts) >= 2n) ? xaAirVDstName(nth(1n, dsts)) : null);
  const ta = (fx.get("ta") ?? null);
  const tb = (fx.get("tb") ?? null);
  const tc = (fx.get("tc") ?? null);
  const r0 = xaBeWasmOp(nth(0n, args), 126n, null, fx, mc, acc);
  const a0 = xaObjWasmLocalSet(ta, head(r0));
  const r1 = xaBeWasmOp(nth(1n, args), 126n, null, fx, tail(r0), a0);
  const a1 = xaObjWasmLocalSet(tb, head(r1));
  const a2 = xaBeWasmStrCase(
    kind,
    "add"(
      xaBeWasmAsm(
        a1,
        lget(ta),
        lget(tb),
        op(124n),
        ltee(tc),
        lget(ta),
        op(133n),
        lget(tc),
        lget(tb),
        op(133n),
        op(131n),
        i64(0n),
        op(83n)
      )
    ),
    "sub"(
      xaBeWasmAsm(
        a1,
        lget(ta),
        lget(tb),
        op(125n),
        lset(tc),
        lget(ta),
        lget(tb),
        op(133n),
        lget(ta),
        lget(tc),
        op(133n),
        op(131n),
        i64(0n),
        op(83n)
      )
    ),
    "addc"(xaBeWasmAsm(a1, lget(ta), lget(tb), op(124n), ltee(tc), lget(ta), op(84n))),
    "subc"(xaBeWasmAsm(a1, lget(ta), lget(tb), op(125n), lset(tc), lget(ta), lget(tb), op(84n))),
    else_(
      xaBeWasmAsm(
        a1,
        lget(ta),
        lget(tb),
        op(126n),
        lset(tc),
        lget(ta),
        op(80n),
        if_(127n),
        i32(0n),
        else_(),
        lget(ta),
        i64(-1n),
        op(81n),
        if_(127n),
        lget(tb),
        i64(-9223372036854775808n),
        op(81n),
        else_(),
        lget(tc),
        lget(ta),
        op(127n),
        lget(tb),
        op(82n),
        end(),
        end()
      )
    )
  );
  const a3 = ((fn0 === null) ? xaObjWasmDrop(a2) : xaBeWasmSet(fn0, 127n, fx, a2));
  const a4 = xaBeWasmSet(rn, 126n, fx, xaObjWasmLocalGet(tc, a3));
  return cons(a4, tail(r1));
}

/** Lower l.sdiv/l.udiv/l.srem/l.urem via compact constant-divisor fast path or outlined stubs. */
export function xaBeWasmDivrem(ins: unknown, kind: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  return xaBeWasmDivremDiet(ins, kind, fx, mc, acc);
}

/** Inline fallback for l.sdiv/l.udiv/l.srem/l.urem when outlined stubs are absent (unit fixtures). */
export function xaBeWasmDivremFallback(ins: unknown, kind: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const d = head(xaAirInstDsts(ins));
  const dt = xaBeWasmTyname(xaAirVDstType(d));
  const zm = xaBeWasmZmask(dt);
  const unsigned = (al_equal(kind, "udiv") || al_equal(kind, "urem"));
  const ta = (fx.get("ta") ?? null);
  const tb = (fx.get("tb") ?? null);
  const r0 = xaBeWasmOp(nth(0n, args), 126n, null, fx, mc, acc);
  const a0 = xaObjWasmLocalSet(ta, xaBeWasmDivremNorm(unsigned, dt, zm, head(r0)));
  const r1 = xaBeWasmOp(nth(1n, args), 126n, null, fx, tail(r0), a0);
  const a1 = xaObjWasmLocalSet(tb, xaBeWasmDivremNorm(unsigned, dt, zm, head(r1)));
  const a2 = xaBeWasmAsm(
    a1,
    lget(tb),
    op(80n),
    if_(64n),
    call(nth(0n, xaBeWasmFnInfo("rt_div_zero", mc))),
    unreach(),
    end()
  );
  const a3 = xaBeWasmStrCase(
    kind,
    "udiv"(xaBeWasmAsm(a2, lget(ta), lget(tb), op(128n))),
    "urem"(xaBeWasmAsm(a2, lget(ta), lget(tb), op(130n))),
    else_(
      xaBeWasmAsm(
        a2,
        lget(tb),
        i64(-1n),
        op(81n),
        if_(126n),
        i64(0n),
        lget(ta),
        op(125n),
        xaBeWasmSdivM1Fix(kind),
        else_(),
        lget(ta),
        lget(tb),
        op((al_equal(kind, "sdiv") ? 127n : 129n)),
        end()
      )
    )
  );
  return cons(xaBeWasmSet(xaAirVDstName(d), 126n, fx, xaBeWasmWrap(dt, a3)), tail(r1));
}

/** For srem by -1 the result is 0: replace the negation result with 0 (sdiv keeps 0 - a, wrapping MIN). */
export function xaBeWasmSdivM1Fix(kind: unknown, acc: unknown): unknown {
  if (al_equal(kind, "srem")) {
    return xaObjWasmI64Const(0n, xaObjWasmDrop(acc));
  } else {
    return acc;
  }
}

/** Lower a float binary op on f64 or f32 by destination type. */
export function xaBeWasmFbin(ins: unknown, o64: unknown, o32: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const d = head(xaAirInstDsts(ins));
  const f32p = al_equal(xaBeWasmTyname(xaAirVDstType(d)), "f32");
  const vt = (al_truthy(f32p) ? 125n : 124n);
  const r = xaBeWasmOp2(xaAirInstArgs(ins), vt, fx, mc, acc);
  return cons(xaBeWasmSet(xaAirVDstName(d), vt, fx, cons((al_truthy(f32p) ? o32 : o64), head(r))), tail(r));
}

/**
 * Lower l.fmin / l.fmax (exact `(a < b) ? a : b` / `(a > b) ? a : b`) as `select a b (f64.lt|f64.gt a b)`: the
 * ordered compare is false on NaN, so NaN and equal (signed-zero) operands pick `b` as on x86-64 and AArch64 (never
 * the NaN-propagating, zero-ordering `f64.min` / `f64.max`).
 */
export function xaBeWasmFminmax(ins: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const d = head(xaAirInstDsts(ins));
  const tf = (fx.get("tf") ?? null);
  const tf2 = (fx.get("tf2") ?? null);
  const r0 = xaBeWasmOp(nth(0n, args), 124n, null, fx, mc, acc);
  const a0 = xaObjWasmLocalSet(tf, head(r0));
  const r1 = xaBeWasmOp(nth(1n, args), 124n, null, fx, tail(r0), a0);
  const a1 = xaObjWasmLocalSet(tf2, head(r1));
  const ab = xaObjWasmLocalGet(tf2, xaObjWasmLocalGet(tf, a1));
  const cmp = cons(
    (al_equal(al_str(xaAirInstOp(ins)), "l.fmin") ? 99n : 100n),
    xaObjWasmLocalGet(tf2, xaObjWasmLocalGet(tf, ab))
  );
  return cons(xaBeWasmSet(xaAirVDstName(d), 124n, fx, xaObjWasmSelect(cmp)), tail(r1));
}

/** Lower l.fcmp (pred a b) producing b1 (delegates to stack-direct `xa-be-wasm-fcmp-diet`). */
export function xaBeWasmFcmp(ins: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  return xaBeWasmFcmpDiet(ins, fx, mc, acc);
}

/** AIR type name of an operand (vars from the value table, immediates by tag). */
export function xaBeWasmOpty(op: unknown, fx: unknown): unknown {
  if (al_eq(xaAirVOpTag(op), sym("var"))) {
    return xaBeWasmVty(xaAirVOpArg1(op), (fx.get("valtbl") ?? null));
  } else {
    return xaBeWasmTyname(xaAirVOpType(op, null));
  }
}

/** Lower a plain move-like op (val.bits, ptr<->i64, refine, fix.word with tag0) into the destination. */
export function xaBeWasmMove(ins: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const d = head(xaAirInstDsts(ins));
  const dn = xaAirVDstName(d);
  const vt = xaBeWasmLvt(dn, fx);
  const r = xaBeWasmOp(head(xaAirInstArgs(ins)), vt, null, fx, mc, acc);
  return cons(xaBeWasmSet(dn, vt, fx, head(r)), tail(r));
}

/** Name of the specialized 1-arg 64-bit load helper for constant offset `k`, or nil. */
export function xaBeWasmLd64OffStub(k: unknown): unknown {
  if ((k === 0n)) {
    return "__wasm_ld64";
  } else if ((k === -5n)) {
    return "__wasm_ld64_m5";
  } else if ((k === 3n)) {
    return "__wasm_ld64_3";
  } else if ((k === 6n)) {
    return "__wasm_ld64_6";
  } else if ((k === 7n)) {
    return "__wasm_ld64_7";
  } else if ((k === 8n)) {
    return "__wasm_ld64_8";
  } else if ((k === 11n)) {
    return "__wasm_ld64_11";
  } else if ((k === 14n)) {
    return "__wasm_ld64_14";
  } else if ((k === 15n)) {
    return "__wasm_ld64_15";
  } else if ((k === 16n)) {
    return "__wasm_ld64_16";
  } else if ((k === 19n)) {
    return "__wasm_ld64_19";
  } else if ((k === 24n)) {
    return "__wasm_ld64_24";
  } else if ((k === 27n)) {
    return "__wasm_ld64_27";
  } else {
    return null;
  }
}

/** Name of the specialized 2-arg 64-bit store helper for constant offset `k`, or nil. */
export function xaBeWasmSt64OffStub(k: unknown): unknown {
  if ((k === 0n)) {
    return "__wasm_st64";
  } else if ((k === 8n)) {
    return "__wasm_st64_8";
  } else if ((k === 16n)) {
    return "__wasm_st64_16";
  } else if ((k === 24n)) {
    return "__wasm_st64_24";
  } else if ((k === 32n)) {
    return "__wasm_st64_32";
  } else {
    return null;
  }
}

/** Lower l.load family: (type T) base off. Outlines 64-bit and i8 loads to low-index helpers. */
export function xaBeWasmEmitLoad(ins: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const ty = xaBeWasmImmType(args);
  const rest = ((ty === null) ? args : tail(args));
  const d = head(xaAirInstDsts(ins));
  const mty = ((ty === null) ? xaBeWasmTyname(xaAirVDstType(d)) : ty);
  const off = (pairp(tail(rest)) ? nth(1n, rest) : [sym("imm-i"), 0n]);
  const ldInfo = xaBeWasmFnInfo("__wasm_ld64_o", mc);
  const ld8Info = xaBeWasmFnInfo("__wasm_ld8_o", mc);
  const chkP = al_bool((!(xaBeWasmFnInfo("__wasm_chk8", mc) === null)));
  if (((!(ldInfo === null)) && (xaBeWasmMemVt(mty) === 126n) && (xaBeWasmMemWidth(mty) === 8n))) {
    const spec = (al_eq(xaAirVOpTag(off), sym("imm-i")) ? xaBeWasmLd64OffStub(xaAirVOpArg1(off)) : null);
    const r0 = xaBeWasmOp(nth(0n, rest), 126n, null, fx, mc, acc);
    if ((!(spec === null))) {
      return cons(
        xaBeWasmSet(xaAirVDstName(d), 126n, fx, xaObjWasmCall(xaBeWasmFidx(spec, tail(r0)), head(r0))),
        tail(r0)
      );
    } else {
      const r1 = xaBeWasmOp(off, 126n, null, fx, tail(r0), head(r0));
      return cons(xaBeWasmSet(xaAirVDstName(d), 126n, fx, xaObjWasmCall(nth(0n, ldInfo), head(r1))), tail(r1));
    }
  } else if (((!(ld8Info === null)) && al_equal(mty, "i8"))) {
    const r0 = xaBeWasmOp(nth(0n, rest), 126n, null, fx, mc, acc);
    if ((al_eq(xaAirVOpTag(off), sym("imm-i")) && (xaAirVOpArg1(off) === 0n))) {
      return cons(
        xaBeWasmSet(xaAirVDstName(d), 126n, fx, xaObjWasmCall(xaBeWasmFidx("__wasm_ld8", tail(r0)), head(r0))),
        tail(r0)
      );
    } else {
      const r1 = xaBeWasmOp(off, 126n, null, fx, tail(r0), head(r0));
      return cons(xaBeWasmSet(xaAirVDstName(d), 126n, fx, xaObjWasmCall(nth(0n, ld8Info), head(r1))), tail(r1));
    }
  } else if (((!(xaBeWasmFnInfo("__wasm_ld32_o", mc) === null)) && al_equal(mty, "i32"))) {
    const r0 = xaBeWasmOp(nth(0n, rest), 126n, null, fx, mc, acc);
    if ((al_eq(xaAirVOpTag(off), sym("imm-i")) && (xaAirVOpArg1(off) === 0n))) {
      return cons(
        xaBeWasmSet(xaAirVDstName(d), 126n, fx, xaObjWasmCall(xaBeWasmFidx("__wasm_ld32", tail(r0)), head(r0))),
        tail(r0)
      );
    } else {
      const r1 = xaBeWasmOp(off, 126n, null, fx, tail(r0), head(r0));
      return cons(
        xaBeWasmSet(xaAirVDstName(d), 126n, fx, xaObjWasmCall(xaBeWasmFidx("__wasm_ld32_o", tail(r1)), head(r1))),
        tail(r1)
      );
    }
  } else if (al_truthy(chkP)) {
    const r = xaBeWasmAddr(nth(0n, rest), off, xaBeWasmMemWidth(mty), fx, mc, acc);
    return cons(xaBeWasmSet(xaAirVDstName(d), xaBeWasmMemVt(mty), fx, xaBeWasmLoadTy(mty, head(r))), tail(r));
  } else {
    const r = xaBeWasmAddrB(nth(0n, rest), off, xaBeWasmMemWidth(mty), fx, mc, acc);
    return cons(
      xaBeWasmSet(xaAirVDstName(d), xaBeWasmMemVt(mty), fx, xaBeWasmLoadTyO(mty, xaBeWasmMoff(off), head(r))),
      tail(r)
    );
  }
}

/** Lower l.store family: (type T) base off val. Outlines 64-bit and i8 stores to low-index helpers. */
export function xaBeWasmEmitStore(ins: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const ty = xaBeWasmImmType(args);
  const rest = ((ty === null) ? args : tail(args));
  const off = nth(1n, rest);
  const vop = nth(2n, rest);
  const mty = ((ty === null) ? xaBeWasmOpty(vop, fx) : ty);
  const stInfo = xaBeWasmFnInfo("__wasm_st64_o", mc);
  const st8Info = xaBeWasmFnInfo("__wasm_st8_o", mc);
  const chkP = al_bool((!(xaBeWasmFnInfo("__wasm_chk8", mc) === null)));
  if (((!(stInfo === null)) && (xaBeWasmMemVt(mty) === 126n) && (xaBeWasmMemWidth(mty) === 8n))) {
    const spec = (al_eq(xaAirVOpTag(off), sym("imm-i")) ? xaBeWasmSt64OffStub(xaAirVOpArg1(off)) : null);
    const r0 = xaBeWasmOp(nth(0n, rest), 126n, null, fx, mc, acc);
    if ((!(spec === null))) {
      const r1 = xaBeWasmOp(vop, 126n, null, fx, tail(r0), head(r0));
      return cons(xaObjWasmCall(xaBeWasmFidx(spec, tail(r1)), head(r1)), tail(r1));
    } else {
      const r1 = xaBeWasmOp(off, 126n, null, fx, tail(r0), head(r0));
      const r2 = xaBeWasmOp(vop, 126n, null, fx, tail(r1), head(r1));
      return cons(xaObjWasmCall(nth(0n, stInfo), head(r2)), tail(r2));
    }
  } else if (((!(st8Info === null)) && al_equal(mty, "i8"))) {
    const r0 = xaBeWasmOp(nth(0n, rest), 126n, null, fx, mc, acc);
    if ((al_eq(xaAirVOpTag(off), sym("imm-i")) && (xaAirVOpArg1(off) === 0n))) {
      const r1 = xaBeWasmOp(vop, 126n, null, fx, tail(r0), head(r0));
      return cons(xaObjWasmCall(xaBeWasmFidx("__wasm_st8", tail(r1)), head(r1)), tail(r1));
    } else {
      const r1 = xaBeWasmOp(off, 126n, null, fx, tail(r0), head(r0));
      const r2 = xaBeWasmOp(vop, 126n, null, fx, tail(r1), head(r1));
      return cons(xaObjWasmCall(nth(0n, st8Info), head(r2)), tail(r2));
    }
  } else if (((!(xaBeWasmFnInfo("__wasm_st32_o", mc) === null)) && al_equal(mty, "i32"))) {
    const r0 = xaBeWasmOp(nth(0n, rest), 126n, null, fx, mc, acc);
    if ((al_eq(xaAirVOpTag(off), sym("imm-i")) && (xaAirVOpArg1(off) === 0n))) {
      const r1 = xaBeWasmOp(vop, 126n, null, fx, tail(r0), head(r0));
      return cons(xaObjWasmCall(xaBeWasmFidx("__wasm_st32", tail(r1)), head(r1)), tail(r1));
    } else {
      const r1 = xaBeWasmOp(off, 126n, null, fx, tail(r0), head(r0));
      const r2 = xaBeWasmOp(vop, 126n, null, fx, tail(r1), head(r1));
      return cons(xaObjWasmCall(xaBeWasmFidx("__wasm_st32_o", tail(r2)), head(r2)), tail(r2));
    }
  } else if (al_truthy(chkP)) {
    const r0 = xaBeWasmAddr(nth(0n, rest), off, xaBeWasmMemWidth(mty), fx, mc, acc);
    const r1 = xaBeWasmOp(vop, xaBeWasmMemVt(mty), null, fx, tail(r0), head(r0));
    return cons(xaBeWasmStoreTy(mty, head(r1)), tail(r1));
  } else {
    const r0 = xaBeWasmAddrB(nth(0n, rest), off, xaBeWasmMemWidth(mty), fx, mc, acc);
    const r1 = xaBeWasmOp(vop, xaBeWasmMemVt(mty), null, fx, tail(r0), head(r0));
    return cons(xaBeWasmStoreTyO(mty, xaBeWasmMoff(off), head(r1)), tail(r1));
  }
}

/** Lower l.loadx: (type T) base idx scale off (delegates to outlined `x8`/`x4` stubs when available). */
export function xaBeWasmEmitLoadx(ins: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  return xaBeWasmEmitLoadxDiet(ins, fx, mc, acc);
}

/** Lower l.storex: (type T) base idx scale off val (delegates to outlined `x8`/`x4` stubs when available). */
export function xaBeWasmEmitStorex(ins: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  return xaBeWasmEmitStorexDiet(ins, fx, mc, acc);
}

/** Lower l.store.wb obj off v: single `rt_rem_slot` call (performs the store and records 2-gen/arena barriers). */
export function xaBeWasmEmitStoreWb(ins: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const obj = nth(0n, args);
  const off = nth(1n, args);
  const v = nth(2n, args);
  const r0 = xaBeWasmOp(obj, 126n, null, fx, mc, acc);
  const r1 = (
    (al_eq(xaAirVOpTag(off), sym("imm-i")) && (xaAirVOpArg1(off) === 0n))
      ? r0
      : (() => {
        const ro = xaBeWasmOp(off, 126n, null, fx, tail(r0), head(r0));
        return cons(cons(124n, head(ro)), tail(ro));
      })()
  );
  const r2 = xaBeWasmOp(v, 126n, null, fx, tail(r1), head(r1));
  return cons(xaObjWasmCall(nth(0n, xaBeWasmFnInfo("rt_rem_slot", tail(r2))), head(r2)), tail(r2));
}

/** Push the i32 address of a TC slot (+ optional index*8, bounds-checked when dynamic). */
export function xaBeWasmTcAddr(sname: unknown, idx: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const sinfo = xaAirTcSlotInfo(sname);
  const _ = (
    (sinfo === null)
      ? (() => { throw new Error(("unsupported on wasm32: unknown TC slot " + al_str(sname))); })()
      : true
  );
  const off = (xaBeWasmTcBase() + nth(0n, sinfo));
  if ((idx === null)) {
    return cons(xaObjWasmI32Const(off, acc), mc);
  } else if (al_eq(xaAirVOpTag(idx), sym("imm-i"))) {
    return cons(xaObjWasmI32Const((off + (8n * xaAirVOpArg1(idx))), acc), mc);
  } else {
    const r = xaBeWasmOp(idx, 126n, null, fx, mc, xaObjWasmI64Const(off, acc));
    return cons(
      xaBeWasmChkAddr(8n, fx, tail(r), cons(124n, cons(134n, xaObjWasmI64Const(3n, head(r))))),
      tail(r)
    );
  }
}

/** Lower l.tc.load: [(type T)] slot [idx] (folds fixed `base` = 4096 and Wasm32 `sandbox` = 0). */
export function xaBeWasmEmitTcLoad(ins: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const ty = xaBeWasmImmType(args);
  const rem = ((ty === null) ? args : tail(args));
  const d = head(xaAirInstDsts(ins));
  const sn = xaAirVTcSlotName(head(rem));
  const hasIdx = pairp(tail(rem));
  const mty = (al_truthy(xaAirVFloatTypeP(xaAirVDstType(d))) ? "f64" : "i64");
  if (((!al_truthy(hasIdx)) && al_equal(sn, "base"))) {
    return cons(xaBeWasmSet(xaAirVDstName(d), 126n, fx, xaObjWasmI64Const(xaBeWasmTcBase(), acc)), mc);
  } else if (((!al_truthy(hasIdx)) && al_equal(sn, "sandbox"))) {
    return cons(xaBeWasmSet(xaAirVDstName(d), 126n, fx, xaObjWasmI64Const(0n, acc)), mc);
  } else {
    const r = xaBeWasmTcAddr(sn, (al_truthy(hasIdx) ? nth(1n, rem) : null), fx, mc, acc);
    return cons(xaBeWasmSet(xaAirVDstName(d), xaBeWasmMemVt(mty), fx, xaBeWasmLoadTy(mty, head(r))), tail(r));
  }
}

/** Lower l.tc.store: [(type T)] slot [idx] value. */
export function xaBeWasmEmitTcStore(ins: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const ty = xaBeWasmImmType(args);
  const rem = ((ty === null) ? args : tail(args));
  const n = xaListLen(rem);
  const mty0 = ((ty === null) ? "i64" : ty);
  const mty = (al_equal(mty0, "f64") ? "f64" : "i64");
  const r0 = xaBeWasmTcAddr(xaAirVTcSlotName(head(rem)), ((n === 3n) ? nth(1n, rem) : null), fx, mc, acc);
  const r1 = xaBeWasmOp(nth(al_wrap((n - 1n)), rem), xaBeWasmMemVt(mty), null, fx, tail(r0), head(r0));
  return cons(xaBeWasmStoreTy(mty, head(r1)), tail(r1));
}

/** Lower l.memcpy dst src n / l.memset dst byte n: calls outlined `__wasm_memcpy`/`__wasm_memset` when present. */
export function xaBeWasmEmitMemBulk(ins: unknown, copyP: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const sinfo = xaBeWasmFnInfo((al_truthy(copyP) ? "__wasm_memcpy" : "__wasm_memset"), mc);
  if ((!(sinfo === null))) {
    const r0 = xaBeWasmOp(nth(0n, args), 126n, null, fx, mc, acc);
    const r1 = xaBeWasmOp(nth(1n, args), (al_truthy(copyP) ? 126n : 127n), null, fx, tail(r0), head(r0));
    const r2 = xaBeWasmOp(nth(2n, args), 126n, null, fx, tail(r1), head(r1));
    return cons(xaObjWasmCall(nth(0n, sinfo), head(r2)), tail(r2));
  } else {
    const tc = (fx.get("tc") ?? null);
    const r0 = xaBeWasmOp(nth(2n, args), 126n, null, fx, mc, acc);
    const a0 = xaBeWasmAsm(
      head(r0),
      ltee(tc),
      i64(0n),
      op(85n),
      if_(64n),
      lget(tc),
      gget(xaBeWasmGMemlim()),
      op(86n),
      xaBeWasmOobBr()
    );
    const r1 = xaBeWasmOp(nth(0n, args), 126n, null, fx, tail(r0), a0);
    const a1 = xaBeWasmChkRange(tc, fx, tail(r1), xaBeWasmChkAddr(1n, fx, tail(r1), xaObjWasmLocalTee((fx.get("ta") ?? null), head(r1))));
    const r2 = (
      al_truthy(copyP)
        ? (() => {
          const r = xaBeWasmOp(nth(1n, args), 126n, null, fx, tail(r1), a1);
          return cons(
            xaBeWasmChkRange(tc, fx, tail(r), xaBeWasmChkAddr(1n, fx, tail(r), xaObjWasmLocalTee((fx.get("ta") ?? null), head(r)))),
            tail(r)
          );
        })()
        : xaBeWasmOp(nth(1n, args), 127n, null, fx, tail(r1), a1)
    );
    const a3 = xaBeWasmAsm(head(r2), lget(tc), op(167n));
    const a4 = (al_truthy(copyP) ? xaObjWasmMemoryCopy(a3) : xaObjWasmMemoryFill(a3));
    return cons(xaObjWasmEnd(a4), tail(r2));
  }
}

/** Lower l.cas / l.xadd / l.xchg as plain read-modify-write (wasm32 modules are single-threaded). */
export function xaBeWasmEmitAtomic(ins: unknown, kind: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const ty = xaBeWasmImmType(args);
  const rem = ((ty === null) ? args : tail(args));
  const dsts = xaAirInstDsts(ins);
  const mty = ((ty === null) ? xaBeWasmTyname(xaAirVDstType(head(dsts))) : ty);
  const mvt = xaBeWasmMemVt(mty);
  const ta = (fx.get("ta") ?? null);
  const ti = (fx.get("ti") ?? null);
  const tb = (fx.get("tb") ?? null);
  const r0 = xaBeWasmAddr(nth(0n, rem), nth(1n, rem), xaBeWasmMemWidth(mty), fx, mc, acc);
  const a0 = xaObjWasmLocalSet(ti, head(r0));
  const oldA = xaBeWasmLoadTy(mty, xaObjWasmLocalGet(ti, a0));
  const a1 = xaObjWasmLocalSet(tb, xaBeWasmConv(mvt, 126n, oldA));
  if (al_equal(kind, "cas")) {
    const r1 = xaBeWasmOp(nth(2n, rem), 126n, null, fx, tail(r0), xaObjWasmLocalGet(tb, a1));
    const a2 = (() => {
      const __th_1 = xaBeWasmWrap(mty, head(r1));
      const __th_2 = xaObjWasmOp(81n, __th_1);
      const __th_3 = xaObjWasmLocalTee((fx.get("ti2") ?? null), __th_2);
      const __th_4 = xaObjWasmIf(64n, __th_3);
      return xaObjWasmLocalGet(ti, __th_4);
    })();
    const r2 = xaBeWasmOp(nth(3n, rem), mvt, null, fx, tail(r1), a2);
    const a3 = (() => {
      const __th_1 = head(r2);
      const __th_2 = xaBeWasmStoreTy(mty, __th_1);
      return xaObjWasmEnd(__th_2);
    })();
    const a4 = (pairp(dsts) ? xaBeWasmSet(xaAirVDstName(head(dsts)), 126n, fx, xaObjWasmLocalGet(tb, a3)) : a3);
    const a5 = (
      (xaListLen(dsts) >= 2n)
        ? xaBeWasmSet(xaAirVDstName(nth(1n, dsts)), 127n, fx, xaObjWasmLocalGet((fx.get("ti2") ?? null), a4))
        : a4
    );
    return cons(a5, tail(r2));
  } else {
    const a2 = xaObjWasmLocalGet(ti, a1);
    const r1 = xaBeWasmOp(nth(2n, rem), 126n, null, fx, tail(r0), (al_equal(kind, "xadd") ? xaObjWasmLocalGet(tb, a2) : a2));
    const a3 = (al_equal(kind, "xadd") ? cons(124n, head(r1)) : head(r1));
    const a4 = xaBeWasmStoreTy(mty, xaBeWasmConv(126n, mvt, a3));
    const a5 = (pairp(dsts) ? xaBeWasmSet(xaAirVDstName(head(dsts)), 126n, fx, xaObjWasmLocalGet(tb, a4)) : a4);
    return cons(a5, tail(r1));
  }
}

/** Syscall names emulated by `rt_wasm_sys_<name>` routines. */
export function xaBeWasmSysRoutineP(nm: unknown): unknown {
  return (
    al_equal(nm, "mmap") ||
    (
      al_equal(nm, "munmap") ||
      (
        al_equal(nm, "write") ||
        (
          al_equal(nm, "read") ||
          (al_equal(nm, "exit_group") || (al_equal(nm, "exit") || al_equal(nm, "clock_gettime")))
        )
      )
    )
  );
}

/** Model the few portable runtime probes with defined single-instance behavior. */
export function xaBeWasmSysConst(nm: unknown): unknown {
  return xaBeWasmStrCase(
    nm,
    ("futex"(
      "sched_yield",
      "nanosleep",
      "madvise",
      "mprotect",
      "rt_sigaction",
      "rt_sigprocmask",
      "sigaltstack",
      "close",
      "fsync",
      "membarrier",
      "set_robust_list",
      "munlock",
      "mlock",
      "getuid",
      "geteuid",
      "getgid",
      "getegid"
    ))(0n),
    ("getpid"("gettid", "getppid"))(1n),
    else_(null)
  );
}

/** Format a user-facing diagnostic for an unsupported syscall on wasm32. */
export function xaBeWasmUnsupSysMsg(nm: unknown, wasi: unknown): unknown {
  if ((al_equal(nm, "openat") ||
    al_equal(nm, "open") ||
    al_equal(nm, "statx") ||
    al_equal(nm, "newfstatat") ||
    al_equal(nm, "fstat") ||
    al_equal(nm, "stat") ||
    al_equal(nm, "lstat") ||
    al_equal(nm, "unlinkat") ||
    al_equal(nm, "unlink") ||
    al_equal(nm, "mkdirat") ||
    al_equal(nm, "mkdir") ||
    al_equal(nm, "renameat") ||
    al_equal(nm, "rename") ||
    al_equal(nm, "getdents64") ||
    al_equal(nm, "readlinkat") ||
    al_equal(nm, "getcwd") ||
    al_equal(nm, "ftruncate") ||
    al_equal(nm, "fallocate") ||
    al_equal(nm, "lseek"))) {
    return ("unsupported on " + (al_truthy(wasi) ? "wasm32-wasi" : "wasm32") + ": filesystem access (" + (al_equal(nm, "openat") ? "open" : (al_equal(nm, "statx") ? "stat" : nm)) + ")");
  } else {
    return ("unsupported on wasm32: syscall " + nm);
  }
}

/** Lower a supported syscall to emulation or a documented probe result. */
export function xaBeWasmEmitSys(ins: unknown, bi: unknown, ii: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const nm = stringDowncase(al_str(xaAirVOpArg1(head(args))));
  const dsts = xaAirInstDsts(ins);
  const rnm = ("rt_wasm_sys_" + nm);
  if ((al_truthy(xaBeWasmSysRoutineP(nm)) && (!(xaBeWasmFnInfo(rnm, mc) === null)))) {
    const info = xaBeWasmFnInfo(rnm, mc);
    const np = xaListLen(nth(1n, info));
    const cargs = xaBeWasmTakePad(tail(args), np, null);
    const r = xaBeWasmOps(cargs, xaBeWasmInfoPvts(info), fx, mc, acc);
    const a1 = xaObjWasmCall(nth(0n, info), head(r));
    return cons(
      (pairp(dsts) ? xaBeWasmSet(xaAirVDstName(head(dsts)), 126n, fx, a1) : xaObjWasmDrop(a1)),
      tail(r)
    );
  } else {
    const v = xaBeWasmSysConst(nm);
    if ((v === null)) {
      throw new Error(xaBeWasmUnsupSysMsg(nm, (mc.get("wasi") ?? null)));
    } else {
      return cons(
        (
          pairp(dsts)
            ? xaBeWasmSet(xaAirVDstName(head(dsts)), 126n, fx, xaObjWasmI64Const(v, acc))
            : acc
        ),
        mc
      );
    }
  }
}

/** Take exactly n operands, padding with (imm-i 0). */
export function xaBeWasmTakePad(xs: unknown, n: unknown, acc: unknown): unknown {
  if ((n <= 0n)) {
    return reverse(acc);
  } else if ((xs === null)) {
    return xaBeWasmTakePad(null, al_wrap((n - 1n)), cons([sym("imm-i"), 0n], acc));
  } else {
    return xaBeWasmTakePad(tail(xs), al_wrap((n - 1n)), cons(head(xs), acc));
  }
}

/** Store nil into every shadow slot not holding a value live across safepoint (bi, ii) (arena-exit scrub). */
export function xaBeWasmScrub(live: unknown, fx: unknown, acc: unknown): unknown {
  return xaBeWasmScrubLoop(0n, (fx.get("N") ?? null), xaBeWasmSetAddList(xaBeWasmSlotIds(live, fx, null), new Map()), fx, acc);
}

/** Map live names to their slot indices. */
export function xaBeWasmSlotIds(names: unknown, fx: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return acc;
  } else {
    return xaBeWasmSlotIds(tail(names), fx, cons(((fx.get("slots") ?? null).get(head(names)) ?? null), acc));
  }
}

/** Scrub loop over slot indices. */
export function xaBeWasmScrubLoop(k: unknown, n: unknown, keep: unknown, fx: unknown, acc: unknown): unknown {
  if ((k >= n)) {
    return acc;
  } else {
    return xaBeWasmScrubLoop(al_wrap((k + 1n)), n, keep, fx, (
      (!((keep.get(k) ?? null) === null))
        ? acc
        : (() => {
          const __th_1 = acc;
          const __th_2 = xaObjWasmLocalGet((fx.get("tsb") ?? null), __th_1);
          const __th_3 = xaObjWasmI64Const(7n, __th_2);
          return xaObjWasmMem(55n, 3n, al_wrap((8n * k)), __th_3);
        })()
    ));
  }
}

/** Lower h.arena.exit: scrub dead slots, then rt_arena_exit (one value) or rt_arena_exit_mv (staged values). */
export function xaBeWasmEmitArenaExit(ins: unknown, bi: unknown, ii: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const dsts = xaAirInstDsts(ins);
  const xs = xaBeWasmAcross(bi, ii, fx);
  const a0 = xaBeWasmSpill(xaBeWasmUnsynced(bi, ii, xs, fx), fx, acc);
  if ((xaListLen(dsts) <= 1n)) {
    const r = (
      pairp(args)
        ? xaBeWasmOp(head(args), 126n, null, fx, mc, a0)
        : cons(xaObjWasmI64Const(7n, a0), mc)
    );
    const a1 = (() => {
      const __th_1 = head(r);
      const __th_2 = xaObjWasmLocalSet((fx.get("ta") ?? null), __th_1);
      const __th_3 = xaBeWasmScrub(xs, fx, __th_2);
      const __th_4 = xaObjWasmLocalGet((fx.get("ta") ?? null), __th_3);
      return xaObjWasmCall(nth(0n, xaBeWasmFnInfo("rt_arena_exit", mc)), __th_4);
    })();
    const a2 = (pairp(dsts) ? xaBeWasmSet(xaAirVDstName(head(dsts)), 126n, fx, a1) : xaObjWasmDrop(a1));
    return cons(xaBeWasmReload(xs, fx, a2), tail(r));
  } else {
    const r = xaBeWasmStage(args, 0n, fx, mc, a0);
    const keep = xaBeWasmScrubKeepStage(xs, xaListLen(args), fx);
    const a1 = (() => {
      const __th_1 = head(r);
      const __th_2 = xaBeWasmScrubLoop(0n, (fx.get("N") ?? null), keep, fx, __th_1);
      return xaObjWasmCall(nth(0n, xaBeWasmFnInfo("rt_arena_exit_mv", mc)), __th_2);
    })();
    const a2 = xaBeWasmClearStage(xaListLen(args), fx, xaBeWasmUnstage(dsts, 0n, fx, a1));
    return cons(xaBeWasmReload(xs, fx, a2), tail(r));
  }
}

/** Keep-set for multi-value arena exit: live slots plus the staged result slots. */
export function xaBeWasmScrubKeepStage(live: unknown, n: unknown, fx: unknown): unknown {
  return xaBeWasmKeepRange((fx.get("K") ?? null), n, xaBeWasmSetAddList(xaBeWasmSlotIds(live, fx, null), new Map()));
}

/** Add slot indices base..base+n-1 to a keep set. */
export function xaBeWasmKeepRange(base: unknown, n: unknown, m: unknown): unknown {
  if ((n <= 0n)) {
    return m;
  } else {
    return xaBeWasmKeepRange(al_wrap((base + 1n)), al_wrap((n - 1n)), mapPut(m, base, true));
  }
}

/** Move staged stage-slot values back into destinations. */
export function xaBeWasmUnstage(dsts: unknown, j: unknown, fx: unknown, acc: unknown): unknown {
  if ((dsts === null)) {
    return acc;
  } else {
    return xaBeWasmUnstage(tail(dsts), al_wrap((j + 1n)), fx, xaBeWasmSet(xaAirVDstName(head(dsts)), 126n, fx, (() => {
      const __th_1 = acc;
      const __th_2 = xaObjWasmLocalGet((fx.get("tsb") ?? null), __th_1);
      return xaObjWasmMem(41n, 3n, al_wrap((8n * al_wrap(((fx.get("K") ?? null) + j)))), __th_2);
    })()));
  }
}

/** Lower conversion/bit ops with a single operand. */
export function xaBeWasmEmitUnary(ins: unknown, op: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const ty = xaBeWasmImmType(args);
  const src = ((ty === null) ? head(args) : nth(1n, args));
  const d = head(xaAirInstDsts(ins));
  const dn = xaAirVDstName(d);
  const dt = xaBeWasmTyname(xaAirVDstType(d));
  const sty = xaBeWasmOpty(src, fx);
  return xaBeWasmStrCase(
    op,
    "l.zext"(
      (
        al_equal(sty, "b1")
          ? (() => {
            const r = xaBeWasmOp(src, 127n, null, fx, mc, acc);
            return cons(xaBeWasmSet(dn, 126n, fx, cons(173n, head(r))), tail(r));
          })()
          : (() => {
            const r = xaBeWasmOp(src, 126n, null, fx, mc, acc);
            const zm = xaBeWasmZmask(sty);
            return cons(
              xaBeWasmSet(dn, 126n, fx, ((zm === null) ? head(r) : ((zm === 4294967295n) ? cons(173n, cons(167n, head(r))) : cons(131n, xaObjWasmI64Const(zm, head(r)))))),
              tail(r)
            );
          })()
      )
    ),
    "l.sext"(
      (
        al_equal(sty, "b1")
          ? (() => {
            const r = xaBeWasmOp(src, 127n, null, fx, mc, xaObjWasmI64Const(0n, acc));
            return cons(xaBeWasmSet(dn, 126n, fx, cons(125n, cons(173n, head(r)))), tail(r));
          })()
          : (() => {
            const r = xaBeWasmOp(src, 126n, null, fx, mc, acc);
            return cons(xaBeWasmSet(dn, 126n, fx, xaBeWasmWrap(dt, xaBeWasmWrap(sty, head(r)))), tail(r));
          })()
      )
    ),
    "l.trunc"(
      (
        al_equal(dt, "b1")
          ? (() => {
            const r = xaBeWasmOp(src, 126n, null, fx, mc, acc);
            return cons(xaBeWasmSet(dn, 127n, fx, cons(113n, xaObjWasmI32Const(1n, cons(167n, head(r))))), tail(r));
          })()
          : (() => {
            const r = xaBeWasmOp(src, 126n, null, fx, mc, acc);
            return cons(xaBeWasmSet(dn, 126n, fx, xaBeWasmWrap(dt, head(r))), tail(r));
          })()
      )
    ),
    "l.bitcast"(
      (() => {
        const svt = xaBeWasmVt(sty);
        const dvt = xaBeWasmVt(dt);
        if ((al_eq(xaAirVOpTag(src), sym("imm-i")) && (dvt === 124n))) {
          return cons(xaBeWasmSet(dn, 124n, fx, xaObjWasmF64ConstBits(xaAirVOpArg1(src), acc)), mc);
        } else if ((al_eq(xaAirVOpTag(src), sym("imm-i")) && (dvt === 125n))) {
          return cons(xaBeWasmSet(dn, 125n, fx, xaObjWasmF32ConstBits(xaAirVOpArg1(src), acc)), mc);
        } else {
          const r = xaBeWasmOp(src, svt, null, fx, mc, acc);
          const a1 = (((svt === 125n) && (dvt === 126n)) ? cons(172n, cons(188n, head(r))) : (((svt === 126n) && (dvt === 125n)) ? cons(190n, cons(167n, head(r))) : xaBeWasmConv(svt, dvt, head(r))));
          const a2 = (((dvt === 126n) && al_equal(dt, "i32") && (!(svt === 125n))) ? cons(196n, a1) : a1);
          return cons(xaBeWasmSet(dn, dvt, fx, a2), tail(r));
        }
      })()
    ),
    "l.not"(
      (
        al_equal(dt, "b1")
          ? (() => {
            const r = xaBeWasmOp(src, 127n, null, fx, mc, acc);
            return cons(xaBeWasmSet(dn, 127n, fx, cons(69n, head(r))), tail(r));
          })()
          : (() => {
            const r = xaBeWasmOp(src, 126n, null, fx, mc, acc);
            return cons(
              xaBeWasmSet(dn, 126n, fx, xaBeWasmWrap(dt, cons(133n, xaObjWasmI64Const(-1n, head(r))))),
              tail(r)
            );
          })()
      )
    ),
    "l.neg"(
      (() => {
        const r = xaBeWasmOp(src, 126n, null, fx, mc, xaObjWasmI64Const(0n, acc));
        return cons(xaBeWasmSet(dn, 126n, fx, xaBeWasmWrap(dt, cons(125n, head(r)))), tail(r));
      })()
    ),
    "l.clz"(
      (() => {
        const r = xaBeWasmOp(src, 126n, null, fx, mc, acc);
        return cons(xaBeWasmSet(dn, 126n, fx, cons(121n, head(r))), tail(r));
      })()
    ),
    "l.ctz"(
      (() => {
        const r = xaBeWasmOp(src, 126n, null, fx, mc, acc);
        return cons(xaBeWasmSet(dn, 126n, fx, cons(122n, head(r))), tail(r));
      })()
    ),
    "l.popcnt"(
      (() => {
        const r = xaBeWasmOp(src, 126n, null, fx, mc, acc);
        const zm = xaBeWasmZmask(dt);
        const a1 = ((zm === null) ? head(r) : cons(131n, xaObjWasmI64Const(zm, head(r))));
        return cons(xaBeWasmSet(dn, 126n, fx, cons(123n, a1)), tail(r));
      })()
    ),
    "l.bswap"(
      (() => {
        const r = xaBeWasmOp(src, 126n, null, fx, mc, acc);
        const a1 = xaObjWasmCall(nth(0n, xaBeWasmFnInfo("rt_wasm_bswap64", mc)), head(r));
        const a2 = xaBeWasmStrCase(
          dt,
          "i8"(cons(194n, head(r))),
          "i16"(cons(195n, cons(135n, xaObjWasmI64Const(48n, a1)))),
          "i32"(cons(196n, cons(135n, xaObjWasmI64Const(32n, a1)))),
          else_(a1)
        );
        return cons(xaBeWasmSet(dn, 126n, fx, a2), tail(r));
      })()
    ),
    "l.fsqrt"(
      (() => {
        const f32p = al_equal(dt, "f32");
        const r = xaBeWasmOp(src, (al_truthy(f32p) ? 125n : 124n), null, fx, mc, acc);
        return cons(
          xaBeWasmSet(dn, (al_truthy(f32p) ? 125n : 124n), fx, cons((al_truthy(f32p) ? 145n : 159n), head(r))),
          tail(r)
        );
      })()
    ),
    "l.cvt.i64.f64"(
      (() => {
        const sinfo = xaBeWasmFnInfo("__wasm_f64_to_i64", mc);
        const r = xaBeWasmOp(src, 124n, null, fx, mc, acc);
        if ((!(sinfo === null))) {
          return cons(xaBeWasmSet(dn, 126n, fx, xaObjWasmCall(nth(0n, sinfo), head(r))), tail(r));
        } else {
          const tf = (fx.get("tf") ?? null);
          const a1 = xaBeWasmAsm(
            head(r),
            ltee(tf),
            lget(tf),
            op(97n),
            lget(tf),
            f64b(-4332462841530417152n),
            op(102n),
            op(113n),
            lget(tf),
            f64b(4890909195324358656n),
            op(99n),
            op(113n),
            if_(126n),
            lget(tf),
            op(176n),
            else_(),
            i64(-9223372036854775808n),
            end()
          );
          return cons(xaBeWasmSet(dn, 126n, fx, a1), tail(r));
        }
      })()
    ),
    "l.cvt.f64.i64"(
      (() => {
        const f32p = al_equal(dt, "f32");
        const r = xaBeWasmOp(src, 126n, null, fx, mc, acc);
        return cons(
          xaBeWasmSet(dn, (al_truthy(f32p) ? 125n : 124n), fx, cons((al_truthy(f32p) ? 180n : 185n), head(r))),
          tail(r)
        );
      })()
    ),
    "l.cvt.f32.f64"(
      (() => {
        const r = xaBeWasmOp(src, 124n, null, fx, mc, acc);
        return cons(xaBeWasmSet(dn, 125n, fx, cons(182n, head(r))), tail(r));
      })()
    ),
    "l.cvt.f64.f32"(
      (() => {
        const r = xaBeWasmOp(src, 125n, null, fx, mc, acc);
        return cons(xaBeWasmSet(dn, 124n, fx, cons(187n, head(r))), tail(r));
      })()
    ),
    else_((() => { throw new Error(("unsupported on wasm32: " + op)); })())
  );
}

/** Lower l.rotr32 x k (32-bit rotate; sign-extended for i32 destinations, zero-extended otherwise). */
export function xaBeWasmEmitRotr32(ins: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const d = head(xaAirInstDsts(ins));
  const r0 = xaBeWasmOp(nth(0n, args), 127n, null, fx, mc, acc);
  const r1 = xaBeWasmOp(nth(1n, args), 127n, null, fx, tail(r0), head(r0));
  const a2 = cons((al_equal(xaBeWasmTyname(xaAirVDstType(d)), "i32") ? 172n : 173n), cons(120n, head(r1)));
  return cons(xaBeWasmSet(xaAirVDstName(d), 126n, fx, a2), tail(r1));
}

/** Lower l.select c a b with numeric wasm `select`. */
export function xaBeWasmEmitSelect(ins: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const d = head(xaAirInstDsts(ins));
  const dn = xaAirVDstName(d);
  const vt = xaBeWasmLvt(dn, fx);
  const r0 = xaBeWasmOp(nth(1n, args), vt, null, fx, mc, acc);
  const r1 = xaBeWasmOp(nth(2n, args), vt, null, fx, tail(r0), head(r0));
  const r2 = xaBeWasmOp(nth(0n, args), 127n, null, fx, tail(r1), head(r1));
  return cons(xaBeWasmSet(dn, vt, fx, xaObjWasmSelect(head(r2))), tail(r2));
}

/** Lower l.sym.addr: function symbols become closure-thunk table slots, data symbols their linear address. */
export function xaBeWasmEmitSymAddr(ins: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const lbl = al_str(xaAirVOpArg1(head(xaAirInstArgs(ins))));
  const dn = xaAirVDstName(head(xaAirInstDsts(ins)));
  const fnm = xaBeWasmCodeLblName(lbl, mc);
  if ((fnm === null)) {
    return cons(xaBeWasmSet(dn, 126n, fx, xaBeWasmAddr64(lbl, 0n, acc)), mc);
  } else {
    return cons(xaBeWasmSet(dn, 126n, fx, cons([sym("tslot"), fnm], acc)), mc);
  }
}

/** Lower a call to the named intrinsic with no operands, storing an i64 result into the first destination. */
export function xaBeWasmEmitNullaryCall(ins: unknown, nm: unknown, pre: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const a1 = xaObjWasmCall(nth(0n, xaBeWasmFnInfo(nm, mc)), xaBeWasmAccAppend(pre, acc));
  const dsts = xaAirInstDsts(ins);
  return cons((pairp(dsts) ? xaBeWasmSet(xaAirVDstName(head(dsts)), 126n, fx, a1) : xaObjWasmDrop(a1)), mc);
}

/** Main per-instruction AIR-L -> wasm lowering dispatcher (every opcode lowered or rejected explicitly). */
export function xaBeWasmLowerInst(ins: unknown, bi: unknown, ii: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const op = al_str(xaAirInstOp(ins));
  const args = xaAirInstArgs(ins);
  const dsts = xaAirInstDsts(ins);
  const d0 = (pairp(dsts) ? xaAirVDstName(head(dsts)) : null);
  return xaBeWasmStrCase(
    op,
    "h.const"(
      (
        (!(xaBeWasmKconstOf(d0, fx) === null))
          ? cons(acc, mc)
          : (() => {
            const r = xaBeWasmOp(head(args), xaBeWasmLvt(d0, fx), true, fx, mc, acc);
            return cons(xaBeWasmSet(d0, xaBeWasmLvt(d0, fx), fx, head(r)), tail(r));
          })()
      )
    ),
    "l.add"("l.ptr.add")(xaBeWasmAlu(ins, 124n, 106n, fx, mc, acc)),
    "l.sub"(xaBeWasmAlu(ins, 125n, 107n, fx, mc, acc)),
    "l.mul"(xaBeWasmAlu(ins, 126n, 108n, fx, mc, acc)),
    "l.and"(xaBeWasmAlu(ins, 131n, 113n, fx, mc, acc)),
    "l.or"(xaBeWasmAlu(ins, 132n, 114n, fx, mc, acc)),
    "l.xor"(xaBeWasmAlu(ins, 133n, 115n, fx, mc, acc)),
    "l.eq"(xaBeWasmCmp(ins, 81n, 70n, fx, mc, acc)),
    "l.ne"(xaBeWasmCmp(ins, 82n, 71n, fx, mc, acc)),
    "l.lt"(xaBeWasmCmp(ins, 83n, 72n, fx, mc, acc)),
    "l.le"(xaBeWasmCmp(ins, 87n, 76n, fx, mc, acc)),
    "l.gt"(xaBeWasmCmp(ins, 85n, 74n, fx, mc, acc)),
    "l.ge"(xaBeWasmCmp(ins, 89n, 78n, fx, mc, acc)),
    "l.ult"(xaBeWasmCmp(ins, 84n, 73n, fx, mc, acc)),
    "l.ule"(xaBeWasmCmp(ins, 88n, 77n, fx, mc, acc)),
    "l.ugt"(xaBeWasmCmp(ins, 86n, 75n, fx, mc, acc)),
    "l.uge"(xaBeWasmCmp(ins, 90n, 79n, fx, mc, acc)),
    "l.shl"(xaBeWasmShift(ins, "shl", fx, mc, acc)),
    "l.shr"(xaBeWasmShift(ins, "shr", fx, mc, acc)),
    "l.sar"(xaBeWasmShift(ins, "sar", fx, mc, acc)),
    "l.add.ovf"(xaBeWasmOvf(ins, "add", fx, mc, acc)),
    "l.sub.ovf"(xaBeWasmOvf(ins, "sub", fx, mc, acc)),
    "l.mul.ovf"(xaBeWasmMulOvf(ins, fx, mc, acc)),
    "l.add.c"(xaBeWasmOvf(ins, "addc", fx, mc, acc)),
    "l.sub.c"(xaBeWasmOvf(ins, "subc", fx, mc, acc)),
    "l.sdiv"(xaBeWasmDivrem(ins, "sdiv", fx, mc, acc)),
    "l.udiv"(xaBeWasmDivrem(ins, "udiv", fx, mc, acc)),
    "l.srem"(xaBeWasmDivrem(ins, "srem", fx, mc, acc)),
    "l.urem"(xaBeWasmDivrem(ins, "urem", fx, mc, acc)),
    "l.mulh"("l.umulh")(
      (() => {
        const r = xaBeWasmOp2(args, 126n, fx, mc, acc);
        return cons(
          xaBeWasmSet(d0, 126n, fx, xaObjWasmCall(
            nth(0n, xaBeWasmFnInfo((al_equal(op, "l.mulh") ? "rt_wasm_mulh" : "rt_wasm_umulh"), mc)),
            head(r)
          )),
          tail(r)
        );
      })()
    ),
    "l.select"(xaBeWasmEmitSelect(ins, fx, mc, acc)),
    ("l.val.bits"("l.ptr.to.i64", "l.i64.to.ptr", "l.val.from.i64", "h.refine"))(xaBeWasmMove(ins, fx, mc, acc)),
    "l.fix.word"(
      (
        (!(xaAirVGetAttr(xaAirInstAttrs(ins), "tag0") === null))
          ? xaBeWasmMove(ins, fx, mc, acc)
          : (() => {
            const r = xaBeWasmOp(head(args), 126n, null, fx, mc, acc);
            return cons(xaBeWasmSet(d0, 126n, fx, cons(131n, xaObjWasmI64Const(-8n, head(r)))), tail(r));
          })()
      )
    ),
    "l.tag"(
      (() => {
        const r = xaBeWasmOp(head(args), 126n, null, fx, mc, acc);
        return cons(
          xaBeWasmSet(d0, 126n, fx, cons(124n, xaObjWasmI64Const(xaAirVOpArg1(nth(1n, args)), head(r)))),
          tail(r)
        );
      })()
    ),
    "l.addr"(
      (() => {
        const r = xaBeWasmOp(head(args), 126n, null, fx, mc, acc);
        return cons(xaBeWasmSet(d0, 126n, fx, cons(131n, xaObjWasmI64Const(-8n, head(r)))), tail(r));
      })()
    ),
    ("l.load"("l.load.imm", "l.load.acq", "l.load.sc"))(xaBeWasmEmitLoadOpt(ins, bi, ii, fx, mc, acc)),
    ("l.store"("l.store.rel", "l.store.sc"))(xaBeWasmEmitStoreOpt(ins, bi, ii, fx, mc, acc)),
    "l.loadx"(xaBeWasmEmitLoadxOpt(ins, bi, ii, fx, mc, acc)),
    "l.storex"(xaBeWasmEmitStorexOpt(ins, bi, ii, fx, mc, acc)),
    "l.store.wb"(xaBeWasmEmitStoreWb(ins, fx, mc, acc)),
    "l.alloc"(xaBeWasmEmitAlloc(ins, bi, ii, fx, mc, acc)),
    "l.alloc.fill"(xaBeWasmEmitAllocFill(ins, bi, ii, fx, mc, acc)),
    "l.alloca"(
      (() => {
        const off = ((fx.get("alloca") ?? null).get(d0) ?? null);
        return cons(
          xaBeWasmSet(d0, 126n, fx, (
            (off === 0n)
              ? xaBeWasmAsm(acc, lget((fx.get("tlow") ?? null)), op(173n))
              : xaBeWasmAsm(acc, lget((fx.get("tlow") ?? null)), op(173n), i64(off), op(124n))
          )),
          mc
        );
      })()
    ),
    "l.hp.get"(cons(xaBeWasmSet(d0, 126n, fx, xaObjWasmGlobalGet(xaBeWasmGHp(), acc)), mc)),
    "l.hl.get"(cons(xaBeWasmSet(d0, 126n, fx, xaObjWasmGlobalGet(xaBeWasmGHl(), acc)), mc)),
    "l.fp.get"(cons(xaBeWasmSet(d0, 126n, fx, xaObjWasmGlobalGet(xaBeWasmGFp(), acc)), mc)),
    "l.clo.self"(cons(xaBeWasmSet(d0, 126n, fx, xaObjWasmGlobalGet(xaBeWasmGClo(), acc)), mc)),
    "l.hp.set"(
      (() => {
        const r = xaBeWasmOp(head(args), 126n, null, fx, mc, acc);
        return cons(xaObjWasmGlobalSet(xaBeWasmGHp(), head(r)), tail(r));
      })()
    ),
    "l.hl.set"(
      (() => {
        const r = xaBeWasmOp(head(args), 126n, null, fx, mc, acc);
        return cons(xaObjWasmGlobalSet(xaBeWasmGHl(), head(r)), tail(r));
      })()
    ),
    "l.sym.addr"(xaBeWasmEmitSymAddr(ins, fx, mc, acc)),
    "l.tc.load"(xaBeWasmEmitTcLoad(ins, fx, mc, acc)),
    "l.tc.store"(xaBeWasmEmitTcStore(ins, fx, mc, acc)),
    "l.memcpy"(xaBeWasmEmitMemBulk(ins, true, fx, mc, acc)),
    "l.memset"(xaBeWasmEmitMemBulk(ins, null, fx, mc, acc)),
    "l.cas"(xaBeWasmEmitAtomic(ins, "cas", fx, mc, acc)),
    "l.xadd"(xaBeWasmEmitAtomic(ins, "xadd", fx, mc, acc)),
    "l.xchg"(xaBeWasmEmitAtomic(ins, "xchg", fx, mc, acc)),
    "l.fadd"(xaBeWasmFbin(ins, 160n, 146n, fx, mc, acc)),
    "l.fsub"(xaBeWasmFbin(ins, 161n, 147n, fx, mc, acc)),
    "l.fmul"(xaBeWasmFbin(ins, 162n, 148n, fx, mc, acc)),
    "l.fdiv"(xaBeWasmFbin(ins, 163n, 149n, fx, mc, acc)),
    "l.fma"(xaBeWasmEmitFma(ins, null, fx, mc, acc)),
    "l.fmsub"(xaBeWasmEmitFma(ins, true, fx, mc, acc)),
    "l.f16.widen"(xaBeWasmEmitF16(ins, true, fx, mc, acc)),
    "l.f16.narrow"(xaBeWasmEmitF16(ins, null, fx, mc, acc)),
    "l.fcmp"(xaBeWasmFcmp(ins, fx, mc, acc)),
    "l.fmin"("l.fmax")(xaBeWasmFminmax(ins, fx, mc, acc)),
    ("l.zext"(
      "l.sext",
      "l.trunc",
      "l.bitcast",
      "l.not",
      "l.neg",
      "l.clz",
      "l.ctz",
      "l.popcnt",
      "l.bswap",
      "l.fsqrt",
      "l.cvt.i64.f64",
      "l.cvt.f64.i64",
      "l.cvt.f32.f64",
      "l.cvt.f64.f32"
    ))(xaBeWasmEmitUnary(ins, op, fx, mc, acc)),
    "l.rotr32"(xaBeWasmEmitRotr32(ins, fx, mc, acc)),
    "l.cycles"(xaBeWasmEmitNullaryCall(ins, "rt_wasm_clock_ns", xaObjWasmI64Const(1n, null), fx, mc, acc)),
    "l.cpu.has"(cons(xaBeWasmSet(d0, 126n, fx, xaObjWasmI64Const(0n, acc)), mc)),
    "l.fence"(
      (
        al_truthy(xaAirVIoFenceOrd(args, xaAirInstAttrs(ins)))
          ? (() => { throw new Error("unsupported on wasm32: native hardware I/O fence"); })()
          : cons(acc, mc)
      )
    ),
    ("l.spin-hint"("l.icache.flush", "v.zeroupper"))(cons(acc, mc)),
    "l.sys"(xaBeWasmEmitSys(ins, bi, ii, fx, mc, acc)),
    ("call"("call.u", "call.rt"))(xaBeWasmEmitCall(ins, bi, ii, fx, mc, acc)),
    "call.clo"("h.mv.call")(xaBeWasmEmitCallClo(ins, bi, ii, fx, mc, acc)),
    "call.ext"("call.ext.raw")(xaBeWasmEmitCallExt(ins, bi, ii, fx, mc, acc)),
    "h.clo.new"(xaBeWasmEmitCloNew(ins, bi, ii, fx, mc, acc)),
    "h.arena.enter"(
      (() => {
        const xs = xaBeWasmAcross(bi, ii, fx);
        return cons(
          xaBeWasmAsm(
            acc,
            xaBeWasmSpill(xaBeWasmUnsynced(bi, ii, xs, fx), fx),
            call(nth(0n, xaBeWasmFnInfo("rt_arena_enter", mc))),
            xaBeWasmReload(xs, fx)
          ),
          mc
        );
      })()
    ),
    "h.arena.exit"(xaBeWasmEmitArenaExit(ins, bi, ii, fx, mc, acc)),
    ("v.add"("v.sub", "v.mul", "v.div", "v.min", "v.max", "v.and", "v.or", "v.xor", "v.cmpeq", "v.cmpgt"))(xaBeWasmEmitVbin(ins, op, fx, mc, acc)),
    "v.sqrt"(xaBeWasmEmitVsqrt(ins, fx, mc, acc)),
    "v.fma"(xaBeWasmEmitVfma(ins, fx, mc, acc)),
    "v.f16.widen"(xaBeWasmEmitVf16(ins, true, fx, mc, acc)),
    "v.f16.narrow"(xaBeWasmEmitVf16(ins, null, fx, mc, acc)),
    "v.sdot"(xaBeWasmEmitVsdot(ins, fx, mc, acc)),
    "v.broadcast"(xaBeWasmEmitVbcast(ins, fx, mc, acc)),
    "v.extract"(xaBeWasmEmitVextract(ins, fx, mc, acc)),
    "v.movemask"(xaBeWasmEmitVmovemask(ins, fx, mc, acc)),
    "v.widen"(xaBeWasmEmitVwiden(ins, fx, mc, acc)),
    "v.reduce"(xaBeWasmEmitVreduce(ins, fx, mc, acc)),
    "v.load"(
      (() => {
        const _vi = xaBeWasmVinfo(xaAirVDstType(head(dsts)));
        const r = xaBeWasmVmemAddr(nth(1n, args), nth(2n, args), fx, mc, acc);
        return cons(xaBeWasmSet(d0, 123n, fx, xaBeWasmLoadTyO("vec", nth(2n, r), head(r))), nth(1n, r));
      })()
    ),
    "v.store"(
      (() => {
        const _vi = xaBeWasmVinfo(xaBeWasmVopTy(nth(3n, args), fx));
        const r0 = xaBeWasmVmemAddr(nth(1n, args), nth(2n, args), fx, mc, acc);
        const r1 = xaBeWasmOp(nth(3n, args), 123n, null, fx, nth(1n, r0), head(r0));
        return cons(xaBeWasmStoreTyO("vec", nth(2n, r0), head(r1)), tail(r1));
      })()
    ),
    else_((() => { throw new Error(("unsupported on wasm32: AIR-L op " + op)); })())
  );
}

/** Wasm valtype of an FFI scalar type at the host boundary (i64/u64/int -> i64, f64, f32, else i32). */
export function xaBeWasmFfiVt(ty: unknown): unknown {
  const s = al_str(ty);
  if ((al_equal(s, "i64") || al_equal(s, "u64") || al_equal(s, "int"))) {
    return 126n;
  } else if (al_equal(s, "f64")) {
    return 124n;
  } else if (al_equal(s, "f32")) {
    return 125n;
  } else {
    return 127n;
  }
}

/**
 * Lower call.ext / call.ext.raw to a declared extern-c host import (fail closed for any other symbol). The import runs
 * inside a host import record, so an export the host re-enters can roll back to this call site and the caller resumes
 * on its own shadow frame and arena state even if the host caught a trap of a nested export.
 */
export function xaBeWasmEmitCallExt(ins: unknown, bi: unknown, ii: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const sym_2 = al_str(xaAirVOpArg1(head(args)));
  const imp = ((mc.get("imports") ?? null).get(sym_2) ?? null);
  if ((imp === null)) {
    throw new Error(("unsupported on wasm32: call.ext " + sym_2 + " (only declared extern-c host imports are callable)"));
  } else {
    const cargs = tail(tail(args));
    const pvts = nth(1n, imp);
    const xs = xaBeWasmAcross(bi, ii, fx);
    const a0 = xaBeWasmSpill(xaBeWasmUnsynced(bi, ii, xs, fx), fx, acc);
    const r = xaBeWasmExtArgs(cargs, pvts, fx, mc, a0);
    const a1 = (() => {
      const __th_1 = head(r);
      const __th_2 = xaBeWasmHostEnter(fx, mc, __th_1);
      const __th_3 = xaObjWasmCall(nth(0n, imp), __th_2);
      return xaObjWasmCall(xaBeWasmFidx("rt_wasm_host_return", mc), __th_3);
    })();
    const rvt = nth(2n, imp);
    const dsts = xaAirInstDsts(ins);
    const a2 = ((dsts === null) ? ((rvt === null) ? a1 : xaObjWasmDrop(a1)) : ((rvt === null) ? xaBeWasmSet(xaAirVDstName(head(dsts)), 126n, fx, xaObjWasmI64Const(0n, a1)) : ((rvt === 127n) ? xaBeWasmSet(xaAirVDstName(head(dsts)), 126n, fx, cons((al_truthy(nth(3n, imp)) ? 172n : 173n), a1)) : xaBeWasmSet(xaAirVDstName(head(dsts)), rvt, fx, a1))));
    return cons(xaBeWasmReload(xs, fx, a2), tail(r));
  }
}

/** Push extern-call arguments converted to their host valtypes (i64 raw words wrap to i32 where needed). */
export function xaBeWasmExtArgs(ops: unknown, vts: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  if (((ops === null) || (vts === null))) {
    return cons(acc, mc);
  } else {
    const r = xaBeWasmOp(head(ops), ((head(vts) === 127n) ? 126n : head(vts)), null, fx, mc, acc);
    return xaBeWasmExtArgs(tail(ops), tail(vts), fx, tail(r), ((head(vts) === 127n) ? cons(167n, head(r)) : head(r)));
  }
}

/**
 * Push a host import record ({previous record, $fp, arena depth, FFI cleanup head, c-str scratch top, $act}) below
 * $ssp, publish it as $imp_rec and clear the in-wasm flag for the host call; the call arguments stay on the operand
 * stack. A record that would reach the 64 KiB red zone raises the recoverable Stack overflow error instead.
 * rt_wasm_host_return pops the record once the import returns.
 */
export function xaBeWasmHostEnter(fx: unknown, mc: unknown, acc: unknown): unknown {
  const ta = (fx.get("ta") ?? null);
  return xaBeWasmAsm(
    acc,
    gget(xaBeWasmGSsp()),
    i64(xaBeWasmHostRecSize()),
    op(125n),
    ltee(ta),
    i64(xaBeWasmShadowSoft()),
    op(83n),
    trapIf("rt_sb_stack_err", mc),
    lget(ta),
    gset(xaBeWasmGSsp()),
    lget(ta),
    op(167n),
    gget(xaBeWasmGImpRec()),
    mem(55n, 3n, 0n),
    lget(ta),
    op(167n),
    gget(xaBeWasmGFp()),
    mem(55n, 3n, 8n),
    lget(ta),
    op(167n),
    i32(xaBeWasmTcArenaDepth()),
    mem(41n, 3n, 0n),
    mem(55n, 3n, 16n),
    lget(ta),
    op(167n),
    i32(xaBeWasmTcFfiTop()),
    mem(41n, 3n, 0n),
    mem(55n, 3n, 24n),
    lget(ta),
    op(167n),
    i32(xaBeWasmTcCstrTop()),
    mem(41n, 3n, 0n),
    mem(55n, 3n, 32n),
    lget(ta),
    op(167n),
    gget(xaBeWasmGAct()),
    op(173n),
    mem(55n, 3n, 40n),
    lget(ta),
    gset(xaBeWasmGImpRec()),
    i32(0n),
    gset(xaBeWasmGAct())
  );
}

/**
 * True when outlined shadow-frame prologue/epilogue helpers may be emitted strictly as a matched pair.
 * Disabled for functions with catch/try handlers (`has-hnd`) so `$fp`/`tprev` always use local-based restoration.
 */
export function xaBeWasmOutlinedFrameP(fx: unknown, mc: unknown): unknown {
  const ng = (fx.get("noguard") ?? null);
  return (
    al_bool((!(al_truthy((fx.get("has-hnd") ?? null))))) &&
    (
      al_bool((!(xaBeWasmFnInfo("__wasm_epi", mc) === null))) &&
      (
        al_bool((!(xaBeWasmFnInfo("__wasm_epi1", mc) === null))) &&
        (
          al_bool((!(xaBeWasmFnInfo((al_truthy(ng) ? "__wasm_pro_ng" : "__wasm_pro"), mc) === null))) &&
          al_bool((!(xaBeWasmFnInfo((al_truthy(ng) ? "__wasm_pro0_ng" : "__wasm_pro0"), mc) === null)))
        )
      )
    )
  );
}

/** Emit the frame epilogue (restore $fp and $ssp from [$fp] and $fp + 8 via `__wasm_epi`, paired with `__wasm_pro*`). */
export function xaBeWasmEpi(fx: unknown, mc: unknown, acc: unknown): unknown {
  if ((!(al_truthy((fx.get("framed") ?? null))))) {
    return acc;
  } else if (al_truthy(xaBeWasmOutlinedFrameP(fx, mc))) {
    return xaObjWasmCall(nth(0n, xaBeWasmFnInfo("__wasm_epi", mc)), acc);
  } else {
    return xaBeWasmAsm(
      acc,
      lget((fx.get("tprev") ?? null)),
      gset(xaBeWasmGFp()),
      lget((fx.get("tsb") ?? null)),
      op(173n),
      i64(al_wrap((8n * al_wrap(((fx.get("N") ?? null) + 2n))))),
      op(124n),
      gset(xaBeWasmGSsp())
    );
  }
}

/** Emit the frame prologue via outlined `__wasm_pro0` (strictly N=0, R=0, tot=16) or `__wasm_pro`, paired with epilogue. */
export function xaBeWasmPro(fx: unknown, mc: unknown, acc: unknown): unknown {
  if ((!(al_truthy((fx.get("framed") ?? null))))) {
    return acc;
  } else {
    const n = (fx.get("N") ?? null);
    const rb = (fx.get("R") ?? null);
    const tot = al_wrap((al_wrap((8n * al_wrap((n + 2n)))) + rb));
    const ng = (fx.get("noguard") ?? null);
    const outP = xaBeWasmOutlinedFrameP(fx, mc);
    if ((al_truthy(outP) && (n === 0n) && (rb === 0n))) {
      const _chk = (
        (tot === 16n)
          ? true
          : (() => { throw new Error("xa-be-wasm: __wasm_pro0 requires tot == 16"); })()
      );
      return xaObjWasmCall(nth(0n, xaBeWasmFnInfo((al_truthy(ng) ? "__wasm_pro0_ng" : "__wasm_pro0"), mc)), acc);
    } else if ((al_truthy(outP) &&
      (n === 0n) &&
      (al_len((fx.get("alloca") ?? null)) === 0n) &&
      (!(xaBeWasmFnInfo((al_truthy(ng) ? "__wasm_pro_nat_ng" : "__wasm_pro_nat"), mc) === null)))) {
      return xaBeWasmAsm(
        acc,
        i32(tot),
        call(nth(0n, xaBeWasmFnInfo((al_truthy(ng) ? "__wasm_pro_nat_ng" : "__wasm_pro_nat"), mc)))
      );
    } else if (al_truthy(outP)) {
      const pinfo = xaBeWasmFnInfo((al_truthy(ng) ? "__wasm_pro_ng" : "__wasm_pro"), mc);
      const a0 = xaBeWasmAsm(acc, i32(tot), i32(rb), i32(n), call(nth(0n, pinfo)));
      if (((rb > 0n) && (al_len((fx.get("alloca") ?? null)) > 0n))) {
        return xaBeWasmAsm(a0, ltee((fx.get("tsb") ?? null)), i32(rb), op(107n), lset((fx.get("tlow") ?? null)));
      } else {
        return xaObjWasmLocalSet((fx.get("tsb") ?? null), a0);
      }
    } else {
      const ta = (fx.get("ta") ?? null);
      const lim = (al_truthy(ng) ? xaBeWasmShadowLo() : xaBeWasmShadowSoft());
      const err = xaBeWasmFidx((al_truthy(ng) ? "rt_wasm_stack_trap" : "rt_sb_stack_err"), mc);
      const a0 = xaBeWasmAsm(
        acc,
        gget(xaBeWasmGSsp()),
        i64(tot),
        op(125n),
        ltee(ta),
        i64(lim),
        op(83n),
        if_(64n),
        call(err),
        unreach(),
        end(),
        lget(ta),
        op(167n),
        lset((fx.get("tlow") ?? null)),
        lget(ta),
        i64(rb),
        op(124n),
        op(167n),
        lset((fx.get("tsb") ?? null)),
        gget(xaBeWasmGFp()),
        lset((fx.get("tprev") ?? null)),
        lget((fx.get("tsb") ?? null)),
        lget((fx.get("tprev") ?? null)),
        mem(55n, 3n, al_wrap((8n * al_wrap((n + 1n))))),
        lget((fx.get("tsb") ?? null)),
        i64(n),
        mem(55n, 3n, al_wrap((8n * n)))
      );
      const a1 = (
        (n > 0n)
          ? xaBeWasmAsm(a0, lget((fx.get("tsb") ?? null)), i32(0n), i32(al_wrap((8n * n))), mfill())
          : a0
      );
      const __th_1 = a1;
      const __th_2 = xaObjWasmLocalGet((fx.get("tsb") ?? null), __th_1);
      const __th_3 = xaObjWasmOp(173n, __th_2);
      const __th_4 = xaObjWasmI64Const(al_wrap((8n * al_wrap((n + 1n)))), __th_3);
      const __th_5 = xaObjWasmOp(124n, __th_4);
      const __th_6 = xaObjWasmGlobalSet(xaBeWasmGFp(), __th_5);
      const __th_7 = xaObjWasmLocalGet(ta, __th_6);
      return xaObjWasmGlobalSet(xaBeWasmGSsp(), __th_7);
    }
  }
}

/** Index of an edge target in the emitted block order. */
export function xaBeWasmEdgeIdx(bref: unknown, fx: unknown): unknown {
  return ((fx.get("bidx") ?? null).get(xaAirVOpArg1(bref)) ?? null);
}

/** Number of structured labels already closed upon entering b. */
export function xaBeWasmLabelLevel(fx: unknown, b: unknown): unknown {
  return ((fx.get("label-levels") ?? null).get(b) ?? null);
}

/** Translate a forward edge into its Wasm label depth, using `lstack` under structured CFG or failing closed. */
export function xaBeWasmFwdDepth(bi: unknown, j: unknown, d: unknown, fx: unknown): unknown {
  const ls = (fx.get("lstack") ?? null);
  if ((!(ls === null))) {
    return xaBeWasmScfgDepth(sym("blk"), j, d, ls);
  } else {
    const level = xaBeWasmLabelLevel(fx, j);
    if ((level <= xaBeWasmLabelLevel(fx, al_wrap((j - 1n))))) {
      throw new Error("xa-be-wasm: missing forward branch label");
    } else {
      return al_wrap((al_wrap((al_wrap((level - xaBeWasmLabelLevel(fx, bi))) - 1n)) + d));
    }
  }
}

/** Emit just the parallel copy of an edge. The stack holds all arguments before any destination is written. */
export function xaBeWasmEdgeCopy(bref: unknown, j: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const params = ((fx.get("bparams") ?? null).get(j) ?? null);
  const r = xaBeWasmEdgePush(xaAirVOpArg2(bref), params, fx, mc, acc);
  return cons(xaBeWasmEdgePop(reverse(params), fx, head(r)), tail(r));
}

/** Assign block-parameter locals and branch, omitting the jump on a top-level fallthrough. */
export function xaBeWasmEdge(bref: unknown, bi: unknown, d: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const j = xaBeWasmEdgeIdx(bref, fx);
  const r = xaBeWasmEdgeCopy(bref, j, fx, mc, acc);
  const a1 = head(r);
  return cons(
    (((j === al_wrap((bi + 1n))) && (d === 0n)) ? a1 : ((j > bi) ? xaObjWasmBr(xaBeWasmFwdDepth(bi, j, d, fx), a1) : xaBeWasmBackEdge(bi, j, d, fx, a1))),
    tail(r)
  );
}

/** Jump back to the enclosing Wasm loop directly under structured CFG, or via `$tpc` dispatch for irreducible CFGs. */
export function xaBeWasmBackEdge(bi: unknown, j: unknown, d: unknown, fx: unknown, acc: unknown): unknown {
  const ls = (fx.get("lstack") ?? null);
  if ((!(ls === null))) {
    return xaObjWasmBr(xaBeWasmScfgDepth(sym("loop"), j, d, ls), acc);
  } else {
    const route = (fx.get("dispatch") ?? null);
    const a1 = (
      (route === null)
        ? acc
        : xaObjWasmLocalSet((fx.get("tpc") ?? null), xaObjWasmI32Const((route.get(j) ?? null), acc))
    );
    const depth = al_wrap(((fx.get("nlabels") ?? null) - xaBeWasmLabelLevel(fx, bi)));
    return xaObjWasmBr(al_wrap((depth + d)), a1);
  }
}

/** Push edge arguments converted to the target parameters' valtypes. */
export function xaBeWasmEdgePush(eargs: unknown, params: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  if (((eargs === null) && (params === null))) {
    return cons(acc, mc);
  } else if (((eargs === null) || (params === null))) {
    throw new Error(("xa-be-wasm: block argument count mismatch in " + al_str((fx.get("name") ?? null))));
  } else {
    const r = xaBeWasmOp(head(eargs), xaBeWasmLvt(head(params), fx), null, fx, mc, acc);
    return xaBeWasmEdgePush(tail(eargs), tail(params), fx, tail(r), head(r));
  }
}

/** Pop edge values into the target parameter locals or shadow slots (reverse order). */
export function xaBeWasmEdgePop(rparams: unknown, fx: unknown, acc: unknown): unknown {
  if ((rparams === null)) {
    return acc;
  } else {
    const nm = head(rparams);
    const srm = (fx.get("slot-res") ?? null);
    const sk = ((srm === null) ? null : (srm.get(nm) ?? null));
    if ((!(sk === null))) {
      const ta = (fx.get("ta") ?? null);
      return xaBeWasmEdgePop(tail(rparams), fx, (() => {
        const __th_1 = acc;
        const __th_2 = xaObjWasmLocalSet(ta, __th_1);
        const __th_3 = xaObjWasmLocalGet((fx.get("tsb") ?? null), __th_2);
        const __th_4 = xaObjWasmLocalGet(ta, __th_3);
        return xaObjWasmMem(55n, 3n, al_wrap((8n * sk)), __th_4);
      })());
    } else {
      return xaBeWasmEdgePop(tail(rparams), fx, xaObjWasmLocalSet(xaBeWasmLoc(nm, fx), acc));
    }
  }
}

/** A no-argument forward non-fallthrough edge (or structured back-edge) can branch on i32 directly via `br_if`. */
export function xaBeWasmBrifP(bref: unknown, bi: unknown, fx: unknown): unknown {
  const j = xaBeWasmEdgeIdx(bref, fx);
  return (
    al_bool((xaAirVOpArg2(bref) === null)) &&
    (
      al_bool((j > al_wrap((bi + 1n)))) ||
      (al_bool((!((fx.get("lstack") ?? null) === null))) && al_bool((j <= bi)))
    )
  );
}

/** Emit `br_if` to the compact label of a no-argument forward edge or structured loop header. */
export function xaBeWasmBrif(bref: unknown, bi: unknown, d: unknown, fx: unknown, acc: unknown): unknown {
  const j = xaBeWasmEdgeIdx(bref, fx);
  if ((j <= bi)) {
    return xaObjWasmBrIf(xaBeWasmScfgDepth(sym("loop"), j, d, (fx.get("lstack") ?? null)), acc);
  } else {
    return xaObjWasmBrIf(xaBeWasmFwdDepth(bi, j, d, fx), acc);
  }
}

/** An edge to the next emitted block can fall through after assigning its arguments. */
export function xaBeWasmFallP(bref: unknown, bi: unknown, fx: unknown): unknown {
  return al_bool((xaBeWasmEdgeIdx(bref, fx) === al_wrap((bi + 1n))));
}

/** Emit a conditional arm, treating the immediate successor as fallthrough out of the `if`. */
export function xaBeWasmBrArm(bref: unknown, bi: unknown, d: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  if (al_truthy(xaBeWasmFallP(bref, bi, fx))) {
    return xaBeWasmEdgeCopy(bref, al_wrap((bi + 1n)), fx, mc, acc);
  } else {
    return xaBeWasmEdge(bref, bi, d, fx, mc, acc);
  }
}

/** Emit a top-level conditional terminator, folding negated treed comparisons directly into inverted opcodes. */
export function xaBeWasmEmitBr(args: unknown, bi: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const c0 = nth(0n, args);
  const bt = nth(1n, args);
  const bf = nth(2n, args);
  const tf = xaBeWasmFallP(bt, bi, fx);
  const ff = xaBeWasmFallP(bf, bi, fx);
  if (al_truthy(xaBeWasmBrifP(bt, bi, fx))) {
    const r0 = xaBeWasmPushBrCond(c0, null, fx, mc, acc);
    return xaBeWasmEdge(bf, bi, 0n, fx, tail(r0), xaBeWasmBrif(bt, bi, 0n, fx, head(r0)));
  } else if (al_truthy(xaBeWasmBrifP(bf, bi, fx))) {
    const r0 = xaBeWasmPushBrCond(c0, true, fx, mc, acc);
    return xaBeWasmEdge(bt, bi, 0n, fx, tail(r0), xaBeWasmBrif(bf, bi, 0n, fx, head(r0)));
  } else if ((al_truthy(ff) && (xaAirVOpArg2(bf) === null))) {
    const r0 = xaBeWasmPushBrCond(c0, null, fx, mc, acc);
    const r1 = xaBeWasmBrArm(bt, bi, 1n, fx, tail(r0), xaObjWasmIf(64n, head(r0)));
    return cons(xaObjWasmEnd(head(r1)), tail(r1));
  } else if ((al_truthy(tf) && (xaAirVOpArg2(bt) === null))) {
    const r0 = xaBeWasmPushBrCond(c0, true, fx, mc, acc);
    const r1 = xaBeWasmBrArm(bf, bi, 1n, fx, tail(r0), xaObjWasmIf(64n, head(r0)));
    return cons(xaObjWasmEnd(head(r1)), tail(r1));
  } else {
    const r0 = xaBeWasmPushBrCond(c0, null, fx, mc, acc);
    const r1 = xaBeWasmBrArm(bt, bi, 1n, fx, tail(r0), xaObjWasmIf(64n, head(r0)));
    const r2 = xaBeWasmBrArm(bf, bi, 1n, fx, tail(r1), xaObjWasmElse(head(r1)));
    const a1 = xaObjWasmEnd(head(r2));
    return cons(((al_truthy(tf) || al_truthy(ff)) ? a1 : xaObjWasmUnreachable(a1)), tail(r2));
  }
}

/** Lower `ret vals`: primary result, extra results into $mv globals, $mvn, frame pop, return. */
export function xaBeWasmEmitRet(vals: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const res = (fx.get("res") ?? null);
  const r0 = ((res === null) ? cons(acc, mc) : ((vals === null) ? cons(xaBeWasmConv(126n, head(res), xaObjWasmI64Const(7n, acc)), mc) : xaBeWasmOp(head(vals), head(res), null, fx, mc, acc)));
  const r1 = xaBeWasmRetExtra(((vals === null) ? null : tail(vals)), 1n, fx, tail(r0), head(r0));
  const cnt = ((vals === null) ? 1n : xaListLen(vals));
  const skipMvn = (
    al_bool((cnt === 1n)) &&
    (al_bool((res === null)) || (al_bool((head(res) === 124n)) || al_bool((head(res) === 125n))))
  );
  const e1 = (
    (al_truthy((fx.get("framed") ?? null)) &&
      (cnt === 1n) &&
      (!al_truthy(skipMvn)) &&
      al_truthy(xaBeWasmOutlinedFrameP(fx, tail(r1))))
      ? xaBeWasmFnInfo("__wasm_epi1", tail(r1))
      : null
  );
  if ((!(e1 === null))) {
    return cons(xaObjWasmReturn(xaObjWasmCall(nth(0n, e1), head(r1))), tail(r1));
  } else if (al_truthy(skipMvn)) {
    return cons(xaObjWasmReturn(xaBeWasmEpi(fx, tail(r1), head(r1))), tail(r1));
  } else {
    return cons(
      (() => {
        const __th_1 = head(r1);
        const __th_2 = xaObjWasmI32Const(cnt, __th_1);
        const __th_3 = xaObjWasmGlobalSet(xaBeWasmGMvn(), __th_2);
        const __th_4 = xaBeWasmEpi(fx, tail(r1), __th_3);
        return xaObjWasmReturn(__th_4);
      })(),
      tail(r1)
    );
  }
}

/** Store extra results into $mv_k (as raw 64-bit words). */
export function xaBeWasmRetExtra(vals: unknown, k: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  if (((vals === null) || (k > 7n))) {
    return cons(acc, mc);
  } else {
    const vt = xaBeWasmVt(xaBeWasmOpty(head(vals), fx));
    const r = xaBeWasmOp(head(vals), ((vt === 124n) ? 124n : 126n), null, fx, mc, acc);
    const a1 = xaObjWasmGlobalSet(xaBeWasmGMv(k), ((vt === 124n) ? cons(189n, head(r)) : head(r)));
    return xaBeWasmRetExtra(tail(vals), al_wrap((k + 1n)), fx, tail(r), a1);
  }
}

/** After a non-tail call left a primary result of valtype pvt, convert it to this function's result and return. */
export function xaBeWasmRetAfterCall(pvt: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const res = (fx.get("res") ?? null);
  const a1 = ((res === null) ? ((pvt === null) ? acc : xaObjWasmDrop(acc)) : ((pvt === null) ? xaBeWasmConv(126n, head(res), xaObjWasmI64Const(7n, acc)) : xaBeWasmConv(pvt, head(res), acc)));
  const __th_1 = a1;
  const __th_2 = xaBeWasmEpi(fx, mc, __th_1);
  return xaObjWasmReturn(__th_2);
}

/** Retguard code for a tailcall attribute list (0 = MV truncation only, nil = none). */
export function xaBeWasmRetguard(attrs: unknown): unknown {
  return xaBeA64RetguardCode(attrs);
}

/** Tail call f: `return_call`, or `call` + `return` under --wasm-no-tail-call (hosts without the tail-call proposal). */
export function xaBeWasmRcall(f: unknown, mc: unknown, acc: unknown): unknown {
  if (al_truthy(xaBeWasmO(mc, "no-tail-call"))) {
    return xaObjWasmReturn(xaObjWasmCall(f, acc));
  } else {
    return xaObjWasmReturnCall(f, acc);
  }
}

/** Tail call through the closure table at type ty: `return_call_indirect`, or `call_indirect` + `return`. */
export function xaBeWasmRicall(ty: unknown, mc: unknown, acc: unknown): unknown {
  if (al_truthy(xaBeWasmO(mc, "no-tail-call"))) {
    return xaObjWasmReturn(xaObjWasmCallIndirect(ty, acc));
  } else {
    return xaObjWasmReturnCallIndirect(ty, acc);
  }
}

/**
 * Lower tailcall / tailcall.u: wasm `return_call` (call + return under --wasm-no-tail-call) when result types
 * match, else call + return.
 */
export function xaBeWasmEmitTailcall(tm: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirTermArgs(tm);
  const nm = xaAirVCalleeName(args);
  const info = xaBeWasmFnInfo(nm, mc);
  const _ = (
    (info === null)
      ? (() => { throw new Error(("unsupported on wasm32: tail call to unknown function " + al_str(nm))); })()
      : true
  );
  const res = (fx.get("res") ?? null);
  const same = al_equal(res, xaBeWasmInfoRvts(info));
  const tg = xaBeWasmRetguard(xaAirTermAttrs(tm));
  if ((al_truthy(same) && (tg === null) && (!(al_truthy(xaBeWasmVariadicP(nm, mc)))))) {
    const r = xaBeWasmOps(tail(args), xaBeWasmInfoPvts(info), fx, mc, acc);
    return cons(xaBeWasmRcall(nth(0n, info), tail(r), xaBeWasmEpi(fx, tail(r), head(r))), tail(r));
  } else {
    const cr = xaBeWasmEmitCallCore(nm, tail(args), fx, mc, acc);
    return cons(
      xaBeWasmGuardRet(tg, nth(2n, cr), fx, nth(1n, cr), xaBeWasmCallLegacy(info, nth(0n, cr))),
      nth(1n, cr)
    );
  }
}

/** Apply an optional return guard to the call result on the stack, then return it. */
export function xaBeWasmGuardRet(tg: unknown, pvt: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  if (((tg === null) || (pvt === null))) {
    return xaBeWasmRetAfterCall(pvt, fx, mc, acc);
  } else {
    const a1 = (
      (tg === 0n)
        ? acc
        : (() => {
          const __th_1 = acc;
          const __th_2 = xaBeWasmConv(pvt, 126n, __th_1);
          const __th_3 = xaObjWasmI64Const(tg, __th_2);
          return xaObjWasmCall(nth(0n, xaBeWasmFnInfo("rt_wasm_retguard", mc)), __th_3);
        })()
    );
    const __th_1 = a1;
    const __th_2 = xaObjWasmI32Const(1n, __th_1);
    const __th_3 = xaObjWasmGlobalSet(xaBeWasmGMvn(), __th_2);
    return xaBeWasmRetAfterCall(((tg === 0n) ? pvt : 126n), fx, mc, __th_3);
  }
}

/** Stage a tail-call handoff. The thunk consumes this buffer before the next safepoint. */
export function xaBeWasmStageTail(args: unknown, j: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  if ((args === null)) {
    return cons(acc, mc);
  } else {
    const a0 = xaBeWasmAddr32("rt_wasm_tail_argv", (8n * j), acc);
    const r = xaBeWasmOp(head(args), 126n, null, fx, mc, a0);
    return xaBeWasmStageTail(tail(args), al_wrap((j + 1n)), fx, tail(r), xaObjWasmMem(55n, 3n, 0n, head(r)));
  }
}

/** Lower tailcall.clo: true `return_call_indirect` through the uniform closure ABI, or guarded call + return. */
export function xaBeWasmEmitTailcallClo(tm: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirTermArgs(tm);
  const cargs = tail(args);
  const tg = xaBeWasmRetguard(xaAirTermAttrs(tm));
  const argc = xaListLen(cargs);
  const tailP = (
    al_bool((tg === null)) &&
    (al_bool((argc <= 1024n)) && al_equal((fx.get("res") ?? null), [126n]))
  );
  const r1 = (
    al_truthy(tailP)
      ? xaBeWasmStageTail(cargs, 0n, fx, mc, acc)
      : xaBeWasmStage(cargs, 0n, fx, mc, acc)
  );
  const r2 = xaBeWasmCloCallee(head(args), argc, tailP, fx, tail(r1), head(r1));
  if (al_truthy(tailP)) {
    return cons(xaBeWasmRicall(xaBeWasmCloType(), tail(r2), xaBeWasmEpi(fx, tail(r2), head(r2))), tail(r2));
  } else {
    return cons(
      xaBeWasmGuardRet(tg, 126n, fx, tail(r2), xaObjWasmCallIndirect(xaBeWasmCloType(), head(r2))),
      tail(r2)
    );
  }
}

/** Map a trap kind to its runtime error routine. */
export function xaBeWasmTrapFn(kind: unknown): unknown {
  if (al_equal(kind, "user_str")) {
    return "rt_wasm_error_str";
  } else {
    return xaBeA64TrapLabel(kind);
  }
}

/** Lower a block's terminator at the outer level of its structured body. */
export function xaBeWasmLowerTerm(tm: unknown, bi: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const op = al_str(xaAirTermOp(tm));
  const args = xaAirTermArgs(tm);
  if (al_equal(op, "jump")) {
    return xaBeWasmEdge(head(args), bi, 0n, fx, mc, acc);
  } else if (al_equal(op, "br")) {
    return xaBeWasmEmitBr(args, bi, fx, mc, acc);
  } else if (al_equal(op, "switch")) {
    return xaBeWasmEmitSwitch(args, bi, 0n, fx, mc, acc);
  } else if (al_equal(op, "ret")) {
    const res = (fx.get("res") ?? null);
    if ((!pairp(tail(res)))) {
      return xaBeWasmEmitRet(args, fx, mc, acc);
    } else {
      const r = xaBeWasmOps(args, res, fx, mc, acc);
      return cons(xaObjWasmReturn(xaBeWasmEpi(fx, tail(r), head(r))), tail(r));
    }
  } else if ((al_equal(op, "tailcall") || al_equal(op, "tailcall.u"))) {
    return xaBeWasmEmitTailcall(tm, fx, mc, acc);
  } else if (al_equal(op, "tailcall.rt")) {
    return xaBeWasmEmitTailcall(tm, fx, mc, acc);
  } else if (al_equal(op, "tailcall.clo")) {
    return xaBeWasmEmitTailcallClo(tm, fx, mc, acc);
  } else if (al_equal(op, "trap")) {
    const kind = al_str(xaAirVOpArg1(head(args)));
    if (al_equal(kind, "user")) {
      const targs = tail(args);
      const r = xaBeWasmStage(targs, 0n, fx, mc, acc);
      return cons(
        (() => {
          const __th_1 = head(r);
          const __th_2 = xaObjWasmI64Const(xaListLen(targs), __th_1);
          const __th_3 = xaBeWasmArgv32(fx, __th_2);
          const __th_4 = xaObjWasmOp(173n, __th_3);
          const __th_5 = xaObjWasmCall(nth(0n, xaBeWasmFnInfo("rt_b_error", tail(r))), __th_4);
          return xaObjWasmUnreachable(__th_5);
        })(),
        tail(r)
      );
    } else {
      const fnm = xaBeWasmTrapFn(kind);
      const info = xaBeWasmFnInfo(fnm, mc);
      const _ = (
        (info === null)
          ? (() => { throw new Error(("unsupported on wasm32: trap stub " + fnm)); })()
          : true
      );
      const np = xaListLen(nth(1n, info));
      const r = xaBeWasmOps(xaBeWasmTakePad(tail(args), np, null), xaBeWasmInfoPvts(info), fx, mc, acc);
      const a1 = xaObjWasmCall(nth(0n, info), head(r));
      const a2 = ((xaBeWasmInfoRvt(info) === null) ? a1 : xaObjWasmDrop(a1));
      return cons(xaObjWasmUnreachable(a2), tail(r));
    }
  } else if (al_equal(op, "unreachable")) {
    return cons(xaObjWasmUnreachable(xaObjWasmCall(nth(0n, xaBeWasmFnInfo("rt_err_type", mc)), acc)), mc);
  } else {
    throw new Error(("unsupported on wasm32: AIR terminator " + op));
  }
}

/** Lower `switch scrut arm... default` as a compare chain (fixnum keys boxed for val scrutinees). */
export function xaBeWasmEmitSwitch(args: unknown, bi: unknown, d: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const scrut = head(args);
  const revRest = reverse(tail(args));
  const dflt = head(revRest);
  const arms = reverse(tail(revRest));
  const valp = al_equal(xaBeWasmOpty(scrut, fx), "val");
  return xaBeWasmSwitchArms(scrut, valp, arms, dflt, bi, d, fx, mc, acc);
}

/** Emit each switch arm test, then the default edge. */
export function xaBeWasmSwitchArms(scrut: unknown, valp: unknown, arms: unknown, dflt: unknown, bi: unknown, d: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  if ((arms === null)) {
    return xaBeWasmEdge(dflt, bi, d, fx, mc, acc);
  } else {
    const arm = head(arms);
    const key = xaAirVOpArg1(arm);
    const bref = xaAirVOpArg2(arm);
    const r0 = xaBeWasmOp(scrut, 126n, null, fx, mc, acc);
    const r1 = (stringp(key) ? xaBeWasmSymConst(key, tail(r0), head(r0)) : (al_truthy(valp) ? xaBeWasmIntVal(key, tail(r0), head(r0)) : cons(xaObjWasmI64Const(key, head(r0)), tail(r0))));
    const r2 = xaBeWasmEdge(bref, bi, al_wrap((d + 1n)), fx, tail(r1), xaObjWasmIf(64n, cons(81n, head(r1))));
    return xaBeWasmSwitchArms(scrut, valp, tail(arms), dflt, bi, d, fx, tail(r2), xaObjWasmEnd(head(r2)));
  }
}

/** Ops the lowering dispatcher implements (used by the fail-closed pre-scan). */
export function xaBeWasmOpSupportedP(op: unknown): unknown {
  return (
    al_equal(op, "h.const")
      ? true
      : (
        al_equal(op, "h.refine")
          ? true
          : (
            al_equal(op, "h.clo.new")
              ? true
              : (
                al_equal(op, "h.arena.enter")
                  ? true
                  : (
                    al_equal(op, "h.arena.exit")
                      ? true
                      : (
                        al_equal(op, "h.mv.call")
                          ? true
                          : (
                            al_equal(op, "call")
                              ? true
                              : (
                                al_equal(op, "call.u")
                                  ? true
                                  : (
                                    al_equal(op, "call.rt")
                                      ? true
                                      : (
                                        al_equal(op, "call.clo")
                                          ? true
                                          : (
                                            al_equal(op, "call.ext")
                                              ? true
                                              : (
                                                al_equal(op, "call.ext.raw")
                                                  ? true
                                                  : (
                                                    al_equal(op, "v.load")
                                                      ? true
                                                      : (
                                                        al_equal(op, "v.store")
                                                          ? true
                                                          : (
                                                            al_equal(op, "v.zeroupper")
                                                              ? true
                                                              : al_or(
                                                                xaBeWasmSimdOpP(op),
                                                                () => (
                                                                  al_bool((al_len(op) >= 2n)) &&
                                                                  (
                                                                    al_equal(al_sub(op, 0n, 2n), "l.") &&
                                                                    (
                                                                      al_bool((!(xaAirOpInfo(op) === null))) &&
                                                                      (
                                                                        al_bool((!(al_equal(op, "l.alloca.dyn")))) &&
                                                                        (
                                                                          al_bool((!(al_equal(op, "l.load.vol")))) &&
                                                                          (al_bool((!(al_equal(op, "l.store.vol")))) && al_bool((!(al_equal(op, "l.isa")))))
                                                                        )
                                                                      )
                                                                    )
                                                                  )
                                                                )
                                                              )
                                                          )
                                                      )
                                                  )
                                              )
                                          )
                                      )
                                  )
                              )
                          )
                      )
                  )
              )
          )
      )
  );
}

/** Return an "unsupported on wasm32" message for the first unsupported construct of a function, or nil. */
export function xaBeWasmFnUnsup(fn: unknown, mc: unknown): unknown {
  const blks = xaAirFnBlocks(fn);
  return xaBeWasmUnsupBlks(blks, 0n, xaAirVNblks(blks), mc);
}

/** Scan blocks for unsupported constructs. */
export function xaBeWasmUnsupBlks(blks: unknown, i: unknown, n: unknown, mc: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else {
    const b = xaAirVBlkAt(blks, i);
    const insts = xaAirBlkInsts(b);
    const m1 = xaBeWasmUnsupInsts(insts, 0n, xaAirVNinsts(insts), mc);
    if ((!(m1 === null))) {
      return m1;
    } else {
      const m2 = xaBeWasmUnsupTerm(xaAirBlkTerm(b), mc);
      if ((!(m2 === null))) {
        return m2;
      } else {
        return xaBeWasmUnsupBlks(blks, al_wrap((i + 1n)), n, mc);
      }
    }
  }
}

/** Format a user-facing reason for calling a native-only runtime routine on wasm32. */
export function xaBeWasmUnsupRtMsg(nm: unknown, kind: unknown): unknown {
  if (al_equal(nm, "rt_b_xa_try")) {
    return "xa-try";
  } else {
    return (kind + " to native-only routine " + al_str(nm));
  }
}

/** Scan instructions for unsupported constructs. */
export function xaBeWasmUnsupInsts(insts: unknown, i: unknown, n: unknown, mc: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else {
    const ins = xaAirVInstAt(insts, i);
    const op = al_str(xaAirInstOp(ins));
    const args = xaAirInstArgs(ins);
    const m = ((!al_truthy(xaBeWasmOpSupportedP(op))) ? ("AIR-L op " + op) : ((al_truthy(xaBeWasmVopP(op)) &&
      (!(al_equal(op, "v.zeroupper"))) &&
      al_truthy(xaBeWasmO(mc, "no-simd"))) ? ("SIMD op " + op + " under --wasm-no-simd") : ((al_truthy(xaBeWasmVopP(op)) && al_truthy(xaBeWasmVWideP(op, args, xaAirInstDsts(ins)))) ? (op + " of a vector that is not 128 bits wide") : ((al_equal(op, "l.fence") && al_truthy(xaAirVIoFenceOrd(args, xaAirInstAttrs(ins)))) ? "native hardware I/O fence" : (al_equal(op, "call.ext.raw") ? ("native-only call.ext.raw " + al_str(xaAirVOpArg1(head(args)))) : (al_equal(op, "call.ext") ? (() => {
      const s = al_str(xaAirVOpArg1(head(args)));
      const imp = ((mc.get("imports") ?? null).get(s) ?? null);
      if (((imp === null) ||
        (!(xaAirVOpArg1(nth(1n, args)) === 0n)) ||
        (!(xaListLen(tail(tail(args))) === xaListLen(nth(1n, imp)))))) {
        return ("undeclared or mismatched host import " + s);
      } else {
        return null;
      }
    })() : ((al_equal(op, "call") || al_equal(op, "call.u") || al_equal(op, "call.rt")) ? (() => {
      const nm = xaAirVCalleeName(args);
      if ((xaBeWasmFnInfo(nm, mc) === null)) {
        return xaBeWasmUnsupRtMsg(nm, "call");
      } else {
        return null;
      }
    })() : (al_equal(op, "l.sym.addr") ? (() => {
      const s = al_str(xaAirVOpArg1(head(args)));
      if (((xaBeWasmCodeLblName(s, mc) === null) && (!(al_truthy(xaBeWasmDataLblKnownP(s, mc)))))) {
        return ("address of native-only symbol " + s);
      } else {
        return null;
      }
    })() : ((al_equal(op, "h.clo.new") && (tail(args) === null)) ? (
      (xaBeA64CloLbl(xaAirVCalleeName(args), (mc.get("flm-any") ?? null)) === null)
        ? ("closure of " + xaAirVCalleeName(args))
        : null
    ) : null)))))))));
    if ((!(m === null))) {
      return m;
    } else {
      return xaBeWasmUnsupInsts(insts, al_wrap((i + 1n)), n, mc);
    }
  }
}

/** Scan a terminator for unsupported constructs. */
export function xaBeWasmUnsupTerm(tm: unknown, mc: unknown): unknown {
  if ((tm === null)) {
    return null;
  } else {
    const op = al_str(xaAirTermOp(tm));
    const args = xaAirTermArgs(tm);
    if ((al_equal(op, "jump") ||
      al_equal(op, "br") ||
      al_equal(op, "switch") ||
      al_equal(op, "ret") ||
      al_equal(op, "unreachable") ||
      al_equal(op, "tailcall.clo"))) {
      return null;
    } else if ((al_equal(op, "tailcall") || al_equal(op, "tailcall.u") || al_equal(op, "tailcall.rt"))) {
      const nm = xaAirVCalleeName(args);
      if ((xaBeWasmFnInfo(nm, mc) === null)) {
        return xaBeWasmUnsupRtMsg(nm, "tail call");
      } else {
        return null;
      }
    } else if (al_equal(op, "trap")) {
      const kind = al_str(xaAirVOpArg1(head(args)));
      if ((al_equal(kind, "user") || (!(xaBeWasmFnInfo(xaBeWasmTrapFn(kind), mc) === null)))) {
        return null;
      } else {
        return ("trap stub " + xaBeWasmTrapFn(kind));
      }
    } else {
      return ("AIR terminator " + op);
    }
  }
}

/** Is `s` a data label the image will define (runtime/user data, cmod-interned labels, or wasm pseudo labels)? */
export function xaBeWasmDataLblKnownP(s: unknown, mc: unknown): unknown {
  return al_bool((!(((mc.get("data-lbls") ?? null).get(s) ?? null) === null)));
}

/** Assign wasm locals: params first, then block params and instruction destinations, returning (loc lvt next ltypes-rev). */
export function xaBeWasmAssignLocals(blks: unknown, i: unknown, n: unknown, loc: unknown, lvt: unknown, next: unknown, lts: unknown): unknown {
  if ((i >= n)) {
    return [loc, lvt, next, lts];
  } else {
    const b = xaAirVBlkAt(blks, i);
    const r1 = (
      (i === 0n)
        ? [loc, lvt, next, lts]
        : xaBeWasmAssignParams(xaAirBlkParams(b), loc, lvt, next, lts)
    );
    const insts = xaAirBlkInsts(b);
    const r2 = xaBeWasmAssignDsts(insts, 0n, xaAirVNinsts(insts), nth(0n, r1), nth(1n, r1), nth(2n, r1), nth(3n, r1));
    return xaBeWasmAssignLocals(blks, al_wrap((i + 1n)), n, nth(0n, r2), nth(1n, r2), nth(2n, r2), nth(3n, r2));
  }
}

/** Assign locals to block parameters. */
export function xaBeWasmAssignParams(ps: unknown, loc: unknown, lvt: unknown, next: unknown, lts: unknown): unknown {
  if ((ps === null)) {
    return [loc, lvt, next, lts];
  } else {
    const nm = xaAirVParamName(head(ps));
    const vt = xaBeWasmVt(xaAirVParamType(head(ps)));
    if ((!((loc.get(nm) ?? null) === null))) {
      return xaBeWasmAssignParams(tail(ps), loc, lvt, next, lts);
    } else {
      return xaBeWasmAssignParams(tail(ps), mapPut(loc, nm, next), mapPut(lvt, nm, vt), al_wrap((next + 1n)), cons(vt, lts));
    }
  }
}

/** Assign locals to instruction destinations of a block. */
export function xaBeWasmAssignDsts(insts: unknown, i: unknown, n: unknown, loc: unknown, lvt: unknown, next: unknown, lts: unknown): unknown {
  if ((i >= n)) {
    return [loc, lvt, next, lts];
  } else {
    const r = xaBeWasmAssignDlist(xaAirInstDsts(xaAirVInstAt(insts, i)), loc, lvt, next, lts);
    return xaBeWasmAssignDsts(insts, al_wrap((i + 1n)), n, nth(0n, r), nth(1n, r), nth(2n, r), nth(3n, r));
  }
}

/** Assign locals to one destination list. */
export function xaBeWasmAssignDlist(ds: unknown, loc: unknown, lvt: unknown, next: unknown, lts: unknown): unknown {
  if ((ds === null)) {
    return [loc, lvt, next, lts];
  } else {
    const nm = xaAirVDstName(head(ds));
    const vt = xaBeWasmVt(xaAirVDstType(head(ds)));
    if ((!((loc.get(nm) ?? null) === null))) {
      return xaBeWasmAssignDlist(tail(ds), loc, lvt, next, lts);
    } else {
      return xaBeWasmAssignDlist(tail(ds), mapPut(loc, nm, next), mapPut(lvt, nm, vt), al_wrap((next + 1n)), cons(vt, lts));
    }
  }
}

/** Seed param locals (function params, aliased by the entry block's parameter names). */
export function xaBeWasmSeedParams(fps: unknown, eps: unknown, i: unknown, loc: unknown, lvt: unknown): unknown {
  if ((fps === null)) {
    return cons(loc, lvt);
  } else {
    const vt = xaBeWasmVt(xaAirVParamType(head(fps)));
    const l1 = mapPut(loc, xaAirVParamName(head(fps)), i);
    const v1 = mapPut(lvt, xaAirVParamName(head(fps)), vt);
    const l2 = (pairp(eps) ? mapPut(l1, xaAirVParamName(head(eps)), i) : l1);
    const v2 = (pairp(eps) ? mapPut(v1, xaAirVParamName(head(eps)), vt) : v1);
    return xaBeWasmSeedParams(tail(fps), (pairp(eps) ? tail(eps) : null), al_wrap((i + 1n)), l2, v2);
  }
}

/** Peak stage-slot need of one instruction. */
export function xaBeWasmInstStage(ins: unknown, mc: unknown): unknown {
  const op = al_str(xaAirInstOp(ins));
  const args = xaAirInstArgs(ins);
  if ((al_equal(op, "call.clo") || al_equal(op, "h.mv.call"))) {
    return al_wrap((xaListLen(args) - 1n));
  } else if ((al_equal(op, "call.rt") || al_equal(op, "call") || al_equal(op, "call.u"))) {
    if (al_truthy(xaBeWasmVariadicP(xaAirVCalleeName(args), mc))) {
      return al_wrap((xaListLen(args) - 1n));
    } else {
      return 0n;
    }
  } else if (al_equal(op, "h.arena.exit")) {
    if ((xaListLen(xaAirInstDsts(ins)) > 1n)) {
      return xaListLen(args);
    } else {
      return 0n;
    }
  } else {
    return 0n;
  }
}

/** Peak stage-slot need of a terminator. */
export function xaBeWasmTermStage(tm: unknown, mc: unknown): unknown {
  if ((tm === null)) {
    return 0n;
  } else {
    const op = al_str(xaAirTermOp(tm));
    const args = xaAirTermArgs(tm);
    if (al_equal(op, "tailcall.clo")) {
      return al_wrap((xaListLen(args) - 1n));
    } else if ((al_equal(op, "tailcall.rt") || al_equal(op, "tailcall") || al_equal(op, "tailcall.u"))) {
      if (al_truthy(xaBeWasmVariadicP(xaAirVCalleeName(args), mc))) {
        return al_wrap((xaListLen(args) - 1n));
      } else {
        return 0n;
      }
    } else if ((al_equal(op, "trap") && al_equal(al_str(xaAirVOpArg1(head(args))), "user"))) {
      return al_wrap((xaListLen(args) - 1n));
    } else {
      return 0n;
    }
  }
}

/**
 * Scan a function for stage need, alloca offsets (16-byte aligned), fp.get use and non-tail calls:
 * (S R alloca-map fp-p calls-p).
 */
export function xaBeWasmScanFn(blks: unknown, i: unknown, n: unknown, mc: unknown, s: unknown, r: unknown, am: unknown, fpp: unknown, cp: unknown): unknown {
  if ((i >= n)) {
    return [s, r, am, fpp, cp];
  } else {
    const b = xaAirVBlkAt(blks, i);
    const insts = xaAirBlkInsts(b);
    const res = xaBeWasmScanInsts(insts, 0n, xaAirVNinsts(insts), mc, s, r, am, fpp, cp);
    const s2 = (() => {
      const ts = xaBeWasmTermStage(xaAirBlkTerm(b), mc);
      if ((ts > nth(0n, res))) {
        return ts;
      } else {
        return nth(0n, res);
      }
    })();
    return xaBeWasmScanFn(blks, al_wrap((i + 1n)), n, mc, s2, nth(1n, res), nth(2n, res), nth(3n, res), nth(4n, res));
  }
}

/**
 * True for the AIR ops lowered to a wasm call that keeps the caller's engine frame live while the callee runs
 * (direct, runtime, closure and host import calls; tail calls are terminators and reuse the frame).
 */
export function xaBeWasmCallOpP(op: unknown): unknown {
  return (
    al_equal(op, "call") ||
    (
      al_equal(op, "call.u") ||
      (
        al_equal(op, "call.rt") ||
        (
          al_equal(op, "call.clo") ||
          (al_equal(op, "h.mv.call") || (al_equal(op, "call.ext") || al_equal(op, "call.ext.raw")))
        )
      )
    )
  );
}

/**
 * Shadow-stack bytes a function that makes calls reserves for its own engine frame: 10 bytes per wasm param or local
 * plus 128, 16-aligned. V8's baseline frames measure about 8.3 bytes per local, so the 960 KiB above the red zone
 * holds less recursion than V8's default 984 KiB stack, and deep Alien recursion raises the recoverable Stack overflow
 * error before the engine could raise an uncatchable RangeError that skips every export-c cleanup.
 */
export function xaBeWasmNativeReserve(nvars: unknown): unknown {
  return xaBeWasmAlign(al_wrap((al_wrap((10n * nvars)) + 128n)), 16n);
}

/** Scan instructions of one block (see xa-be-wasm-scan-fn). */
export function xaBeWasmScanInsts(insts: unknown, i: unknown, n: unknown, mc: unknown, s: unknown, r: unknown, am: unknown, fpp: unknown, cp: unknown): unknown {
  if ((i >= n)) {
    return [s, r, am, fpp, cp];
  } else {
    const ins = xaAirVInstAt(insts, i);
    const op = al_str(xaAirInstOp(ins));
    const st = xaBeWasmInstStage(ins, mc);
    const s1 = ((st > s) ? st : s);
    const allocaP = al_equal(op, "l.alloca");
    const asz = (
      al_truthy(allocaP)
        ? (() => {
          const a0 = head(xaAirInstArgs(ins));
          return xaBeWasmAlign((al_eq(xaAirVOpTag(a0), sym("imm-i")) ? xaAirVOpArg1(a0) : 8n), 16n);
        })()
        : 0n
    );
    const am1 = (al_truthy(allocaP) ? mapPut(am, xaAirVDstName(head(xaAirInstDsts(ins))), r) : am);
    return xaBeWasmScanInsts(insts, al_wrap((i + 1n)), n, mc, s1, al_wrap((r + asz)), am1, (al_truthy(fpp) ? fpp : al_equal(op, "l.fp.get")), (al_truthy(cp) ? cp : xaBeWasmCallOpP(op)));
  }
}

/** Map block index -> parameter names (entry block uses its own parameter names, aliased to function params). */
export function xaBeWasmBparams(blks: unknown, i: unknown, n: unknown, m: unknown): unknown {
  if ((i >= n)) {
    return m;
  } else {
    return xaBeWasmBparams(blks, al_wrap((i + 1n)), n, mapPut(m, i, xaBeWasmParamNames(xaAirBlkParams(xaAirVBlkAt(blks, i)), null)));
  }
}

/** Mark forward targets that need a label and backward targets that need a dispatcher case, excluding entry. */
export function xaBeWasmLabelTargets(succs: unknown, i: unknown, minJ: unknown, marks: unknown, back: unknown): unknown {
  if ((succs === null)) {
    return cons(marks, back);
  } else {
    const j = head(succs);
    if ((j <= i)) {
      return xaBeWasmLabelTargets(tail(succs), i, minJ, ((j === 0n) ? marks : mapPut(marks, j, true)), mapPut(back, j, true));
    } else if ((j >= minJ)) {
      return xaBeWasmLabelTargets(tail(succs), i, minJ, mapPut(marks, j, true), back);
    } else {
      return xaBeWasmLabelTargets(tail(succs), i, minJ, marks, back);
    }
  }
}

/** Ignore normal fallthroughs and native 2-block loop bodies. An immediate successor of a switch can still be the target of a nested arm. */
export function xaBeWasmLabelMarks(blks: unknown, infos: unknown, nlb: unknown, i: unknown, n: unknown, layout: unknown): unknown {
  if ((i >= n)) {
    return layout;
  } else if ((!((nlb.get(i) ?? null) === null))) {
    return xaBeWasmLabelMarks(blks, infos, nlb, al_wrap((i + 1n)), n, layout);
  } else {
    const tm = xaAirBlkTerm(xaAirVBlkAt(blks, i));
    const minJ = (
      ((!(tm === null)) && al_equal(al_str(xaAirTermOp(tm)), "switch"))
        ? al_wrap((i + 1n))
        : al_wrap((i + 2n))
    );
    return xaBeWasmLabelMarks(blks, infos, nlb, al_wrap((i + 1n)), n, xaBeWasmLabelTargets(nth(0n, (infos.get(i) ?? null)), i, minJ, head(layout), tail(layout)));
  }
}

/** Map each block to the prefix count of used labels through its entry. */
export function xaBeWasmLabelLevels(marks: unknown, i: unknown, n: unknown, level: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    const level1 = (((marks.get(i) ?? null) === null) ? level : al_wrap((level + 1n)));
    return xaBeWasmLabelLevels(marks, al_wrap((i + 1n)), n, level1, mapPut(acc, i, level1));
  }
}

/** Assign compact PCs to actual backward targets. The extra innermost block gives entry label depth 0. */
export function xaBeWasmDispatchPlan(back: unknown, levels: unknown, i: unknown, n: unknown, pc: unknown, routes: unknown, depths: unknown): unknown {
  if ((i >= n)) {
    return cons(routes, reverse(depths));
  } else if (((i === 0n) || (!((back.get(i) ?? null) === null)))) {
    return xaBeWasmDispatchPlan(back, levels, al_wrap((i + 1n)), n, al_wrap((pc + 1n)), mapPut(routes, i, pc), cons((levels.get(i) ?? null), depths));
  } else {
    return xaBeWasmDispatchPlan(back, levels, al_wrap((i + 1n)), n, pc, routes, depths);
  }
}

/** True when any instruction in block `insts` is a catch/try handler op requiring local-based frame epilogues. */
export function xaBeWasmInstsHasHndP(insts: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else {
    const op = al_str(xaAirInstOp(xaAirVInstAt(insts, i)));
    if ((al_equal(op, "h.catch.enter") ||
      al_equal(op, "h.catch.exit") ||
      al_equal(op, "l.catch.enter") ||
      al_equal(op, "h.try") ||
      al_equal(op, "l.try"))) {
      return true;
    } else {
      return xaBeWasmInstsHasHndP(insts, al_wrap((i + 1n)), n);
    }
  }
}

/** True when any block in `blks` is a catch handler or contains a catch/try handler instruction. */
export function xaBeWasmFnHasHndP(blks: unknown, bi: unknown, nb: unknown): unknown {
  if ((bi >= nb)) {
    return null;
  } else {
    const blk = xaAirVBlkAt(blks, bi);
    const insts = xaAirBlkInsts(blk);
    if ((al_truthy(xaAirVHasAttrP(xaAirBlkAttrs(blk), "handler")) ||
      al_truthy(xaBeWasmInstsHasHndP(insts, 0n, xaAirVNinsts(insts))))) {
      return true;
    } else {
      return xaBeWasmFnHasHndP(blks, al_wrap((bi + 1n)), nb);
    }
  }
}

/** Build the function context map (locals, liveness, slots, frame layout, structured CFG, bounds plan) for an AIR fn. */
export function xaBeWasmMkFx(fn: unknown, dm: unknown, flm: unknown, rtP: unknown, mc: unknown): unknown {
  const blks0 = xaAirFnBlocks(fn);
  const nb0 = xaAirVNblks(blks0);
  const hasHnd = xaBeWasmFnHasHndP(blks0, 0n, nb0);
  const scfg = xaBeWasmScfgPlan(blks0, nb0, hasHnd);
  const blks = ((scfg === null) ? blks0 : nth(0n, scfg));
  const nb = xaAirVNblks(blks);
  const valtbl = xaAirFnValtbl(fn);
  const fps = xaAirFnParams(fn);
  const np = xaListLen(fps);
  const eps = ((nb > 0n) ? xaAirBlkParams(xaAirVBlkAt(blks, 0n)) : null);
  const sp = xaBeWasmSeedParams(fps, eps, 0n, new Map(), new Map());
  const al = xaBeWasmAssignLocals(blks, 0n, nb, head(sp), tail(sp), np, null);
  const next = nth(2n, al);
  const uses = xaBeWasmKconstUses(blks, 0n, nb, new Map());
  const kcs = xaBeWasmKconstMap(blks, nb, nth(1n, al), dm);
  const kc = head(kcs);
  const lvtbl = ((al_len(tail(kcs)) === 0n) ? valtbl : xaBeWasmKconstValtbl(mapKeys(tail(kcs)), valtbl));
  const cfg = xaBeWasmCfgInfo(blks, lvtbl);
  const infos = nth(2n, cfg);
  const nloops = ((scfg === null) ? xaBeWasmNloops(blks, infos, nth(1n, cfg), nb) : cons(new Map(), new Map()));
  const layout = (
    (scfg === null)
      ? xaBeWasmLabelMarks(blks, infos, tail(nloops), 0n, nb, cons(new Map(), new Map()))
      : cons(nth(2n, scfg), new Map())
  );
  const levels = ((scfg === null) ? xaBeWasmLabelLevels(head(layout), 0n, nb, 0n, new Map()) : new Map());
  const back = tail(layout);
  const entryOnly = (
    al_bool((!(scfg === null))) ||
    al_eq(al_len(back), (((back.get(0n) ?? null) === null) ? 0n : 1n))
  );
  const dispatch = (al_truthy(entryOnly) ? null : xaBeWasmDispatchPlan(back, levels, 0n, nb, 0n, new Map(), null));
  const livein = xaBeWasmLiveFix(infos, new Map(), nb);
  const across = xaBeWasmAcrossAll(blks, infos, livein, 0n, nb, lvtbl, (mc.get("nogc") ?? null), new Map());
  const sl = xaBeWasmAssignSlots(mapKeys(across), across, new Map(), 0n);
  const srm = xaBeWasmSlotResMap(head(sl), across, uses, blks);
  const vpair = xaBeWasmVpairPlan(blks, nb, nth(1n, al), valtbl, uses, srm, head(sl));
  const mchk = xaBeWasmMchkPlan(blks, infos, nb, scfg, (mc.get("nogc") ?? null), valtbl);
  const ilb = ((scfg === null) ? null : nth(4n, scfg));
  const useTlim8 = (
    al_bool((!(al_truthy(xaBeWasmO(mc, "compact"))))) &&
    (al_bool((!al_truthy(rtP))) && (al_bool((!(ilb === null))) && al_bool((al_len(ilb) > 0n))))
  );
  const bparams = xaBeWasmBparams(blks, 0n, nb, new Map());
  const k = tail(sl);
  const scan = xaBeWasmScanFn(blks, 0n, nb, mc, 0n, 0n, new Map(), null, null);
  const s = nth(0n, scan);
  const r = nth(1n, scan);
  const hasV128 = al_or(xaBeWasmHasV128LocalP(nth(3n, al)), () => xaBeWasmFnHasSdotP(blks, 0n, nb));
  const temps = (
    al_truthy(hasV128)
      ? [126n, 126n, 126n, 124n, 124n, 125n, 125n, 127n, 127n, 127n, 127n, 127n, 126n, 126n, 123n, 123n]
      : [126n, 126n, 126n, 124n, 124n, 125n, 125n, 127n, 127n, 127n, 127n, 127n, 126n, 126n]
  );
  const nat = (
    al_truthy(nth(4n, scan))
      ? xaBeWasmNativeReserve(al_wrap((np + al_wrap((xaListLen(temps) + xaListLen(nth(3n, al)))))))
      : 0n
  );
  const framed = (
    (al_wrap((k + s)) > 0n)
      ? true
      : ((r > 0n) ? true : al_or(nth(3n, scan), () => al_bool((nat > 0n))))
  );
  const rets = xaAirFnRets(fn);
  const __th_1 = new Map();
  const __th_2 = xaBeWasmMput("name", xaAirFnName(fn), __th_1);
  const __th_3 = xaBeWasmMput("valtbl", valtbl, __th_2);
  const __th_4 = xaBeWasmMput("kconst", kc, __th_3);
  const __th_5 = xaBeWasmMput("tree", xaBeWasmBuildTrees(blks, nb, kc, srm, head(sl)), __th_4);
  const __th_6 = xaBeWasmMput("vpair-pos", head(vpair), __th_5);
  const __th_7 = xaBeWasmMput("dead-add16", tail(vpair), __th_6);
  const __th_8 = xaBeWasmMput("nloop-hdr", head(nloops), __th_7);
  const __th_9 = xaBeWasmMput("nloop-body", tail(nloops), __th_8);
  const __th_10 = xaBeWasmMput("scfg", scfg, __th_9);
  const __th_11 = xaBeWasmMput("in-loop-blks", ilb, __th_10);
  const __th_12 = xaBeWasmMput("use-tlim8", useTlim8, __th_11);
  const __th_13 = xaBeWasmMput("mchk-skip", head(mchk), __th_12);
  const __th_14 = xaBeWasmMput("mchk-span", tail(mchk), __th_13);
  const __th_15 = xaBeWasmMput("lvtbl", lvtbl, __th_14);
  const __th_16 = xaBeWasmMput("loc", nth(0n, al), __th_15);
  const __th_17 = xaBeWasmMput("lvt", nth(1n, al), __th_16);
  const __th_18 = xaBeWasmMput("ltypes", xaBeWasmRevcat(temps, nth(3n, al)), __th_17);
  const __th_19 = xaBeWasmMput("ta", next, __th_18);
  const __th_20 = xaBeWasmMput("tb", al_wrap((next + 1n)), __th_19);
  const __th_21 = xaBeWasmMput("tc", al_wrap((next + 2n)), __th_20);
  const __th_22 = xaBeWasmMput("tf", al_wrap((next + 3n)), __th_21);
  const __th_23 = xaBeWasmMput("tf2", al_wrap((next + 4n)), __th_22);
  const __th_24 = xaBeWasmMput("tg", al_wrap((next + 5n)), __th_23);
  const __th_25 = xaBeWasmMput("tg2", al_wrap((next + 6n)), __th_24);
  const __th_26 = xaBeWasmMput("ti", al_wrap((next + 7n)), __th_25);
  const __th_27 = xaBeWasmMput("ti2", al_wrap((next + 8n)), __th_26);
  const __th_28 = xaBeWasmMput("tpc", al_wrap((next + 9n)), __th_27);
  const __th_29 = xaBeWasmMput("tsb", al_wrap((next + 10n)), __th_28);
  const __th_30 = xaBeWasmMput("tlow", al_wrap((next + 11n)), __th_29);
  const __th_31 = xaBeWasmMput("tprev", al_wrap((next + 12n)), __th_30);
  const __th_32 = xaBeWasmMput("tlim8", al_wrap((next + 13n)), __th_31);
  const __th_33 = xaBeWasmMput("tv0", (al_truthy(hasV128) ? al_wrap((next + 14n)) : null), __th_32);
  const __th_34 = xaBeWasmMput("tv1", (al_truthy(hasV128) ? al_wrap((next + 15n)) : null), __th_33);
  const __th_35 = xaBeWasmMput("slots", head(sl), __th_34);
  const __th_36 = xaBeWasmMput("slot-res", srm, __th_35);
  const __th_37 = xaBeWasmMput("K", k, __th_36);
  const __th_38 = xaBeWasmMput("S", s, __th_37);
  const __th_39 = xaBeWasmMput("N", al_wrap((k + s)), __th_38);
  const __th_40 = xaBeWasmMput("R", al_wrap((xaBeWasmAlign(r, 16n) + nat)), __th_39);
  const __th_41 = xaBeWasmMput("alloca", nth(2n, scan), __th_40);
  const __th_42 = xaBeWasmMput("framed", framed, __th_41);
  const __th_43 = xaBeWasmMput("has-hnd", hasHnd, __th_42);
  const __th_44 = xaBeWasmMput("noguard", xaAirVHasAttrP(xaAirFnAttrs(fn), "noguard"), __th_43);
  const __th_45 = xaBeWasmMput("across", across, __th_44);
  const __th_46 = xaBeWasmMput("ssync", xaBeWasmSsyncSkip(blks, infos, nb, across, bparams), __th_45);
  const __th_47 = xaBeWasmMput("bidx", nth(1n, cfg), __th_46);
  const __th_48 = xaBeWasmMput("bparams", bparams, __th_47);
  const __th_49 = xaBeWasmMput("nb", nb, __th_48);
  const __th_50 = xaBeWasmMput("back", al_bool((al_len(back) > 0n)), __th_49);
  const __th_51 = xaBeWasmMput("dispatch", head(dispatch), __th_50);
  const __th_52 = xaBeWasmMput("dispatch-depths", tail(dispatch), __th_51);
  const __th_53 = xaBeWasmMput("label-levels", levels, __th_52);
  const __th_54 = xaBeWasmMput("nlabels", al_len(head(layout)), __th_53);
  const __th_55 = xaBeWasmMput(
    "res",
    (() => {
      const info = (((mc.get("fns") ?? null) === null) ? null : xaBeWasmFnInfo(xaAirFnName(fn), mc));
      if ((info === null)) {
        return xaBeWasmResVts(rets);
      } else {
        return xaBeWasmInfoRvts(info);
      }
    })(),
    __th_54
  );
  const __th_56 = xaBeWasmMput("rets", rets, __th_55);
  const __th_57 = xaBeWasmMput("dm", dm, __th_56);
  const __th_58 = xaBeWasmMput("flm", flm, __th_57);
  return xaBeWasmMput("rt-p", rtP, __th_58);
}

/** Emit one block's instructions and terminator, wrapping native 2-block loops in a direct Wasm `loop ... br 0 ... end`. */
export function xaBeWasmEmitBlk(b: unknown, bi: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const hdr = ((fx.get("nloop-hdr") ?? null).get(bi) ?? null);
  const bodyH = ((fx.get("nloop-body") ?? null).get(bi) ?? null);
  const a0 = ((hdr === null) ? acc : xaObjWasmLoop(64n, acc));
  const insts = xaAirBlkInsts(b);
  const r = xaBeWasmEmitInsts(insts, 0n, xaAirVNinsts(insts), bi, fx, mc, a0);
  const tm = xaAirBlkTerm(b);
  const r1 = ((tm === null) ? cons(xaObjWasmUnreachable(head(r)), tail(r)) : ((!(hdr === null)) ? xaBeWasmEmitNloopBr(tm, bi, fx, tail(r), head(r)) : ((!(bodyH === null)) ? xaBeWasmEmitNloopBack(tm, bodyH, fx, tail(r), head(r)) : xaBeWasmLowerTerm(tm, bi, fx, tail(r), head(r)))));
  if ((bodyH === null)) {
    return r1;
  } else {
    return cons(xaObjWasmEnd(head(r1)), tail(r1));
  }
}

/** Emit a block's instructions in order (skipping treed or fused-add16 defs, and fusing paired 2x128-bit vector accesses). */
export function xaBeWasmEmitInsts(insts: unknown, i: unknown, n: unknown, bi: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return cons(acc, mc);
  } else {
    const ins = xaAirVInstAt(insts, i);
    const ds = xaAirInstDsts(ins);
    const dn = ((pairp(ds) && (tail(ds) === null)) ? xaAirVDstName(head(ds)) : null);
    if (((!(dn === null)) &&
      ((!(xaBeWasmTreeOf(dn, fx) === null)) ||
        (!(((fx.get("dead-add16") ?? null).get(dn) ?? null) === null))))) {
      return xaBeWasmEmitInsts(insts, al_wrap((i + 1n)), n, bi, fx, mc, acc);
    } else if ((!(((fx.get("vpair-pos") ?? null).get(al_wrap((al_wrap((bi * 4294967296n)) + i))) ?? null) === null))) {
      const r = xaBeWasmEmitVpair(ins, xaAirVInstAt(insts, al_wrap((i + 1n))), fx, mc, acc);
      return xaBeWasmEmitInsts(insts, al_wrap((i + 2n)), n, bi, fx, tail(r), head(r));
    } else {
      const src = xaAirInstSrc(ins);
      const acc0 = (((!(src === null)) && (!(xaBeWasmO(mc, "dbg") === null))) ? cons([sym("dbg"), src], acc) : acc);
      const r = xaBeWasmLowerInst(ins, bi, i, fx, mc, acc0);
      const a1 = (
        (al_truthy((fx.get("use-tlim8") ?? null)) &&
          al_truthy(xaBeWasmMayGrowP(ins, (tail(r).get("nogc") ?? null))))
          ? xaObjWasmLocalSet((fx.get("tlim8") ?? null), xaObjWasmGlobalGet(xaBeWasmGLim(8n), head(r)))
          : head(r)
      );
      return xaBeWasmEmitInsts(insts, al_wrap((i + 1n)), n, bi, fx, tail(r), a1);
    }
  }
}

/** Emit all blocks in order, closing a Wasm label only when the next block has one. */
export function xaBeWasmEmitBlks(blks: unknown, i: unknown, n: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return cons(acc, mc);
  } else {
    const r = xaBeWasmEmitBlk(xaAirVBlkAt(blks, i), i, fx, mc, acc);
    const close = (
      al_bool((i < al_wrap((n - 1n)))) &&
      al_bool((xaBeWasmLabelLevel(fx, i) < xaBeWasmLabelLevel(fx, al_wrap((i + 1n)))))
    );
    const a1 = (al_truthy(close) ? xaObjWasmEnd(head(r)) : head(r));
    return xaBeWasmEmitBlks(blks, al_wrap((i + 1n)), n, fx, tail(r), a1);
  }
}

/** Open k nested void blocks. */
export function xaBeWasmOpenBlocks(k: unknown, acc: unknown): unknown {
  if ((k <= 0n)) {
    return acc;
  } else {
    return xaBeWasmOpenBlocks(al_wrap((k - 1n)), xaObjWasmBlock(64n, acc));
  }
}

/** Force a collection at the slow allocator boundary when the host enables the test mode. */
export function xaBeWasmAllocPro(nm: unknown, mc: unknown, acc: unknown): unknown {
  if (al_equal(nm, "rt_alloc")) {
    const __th_1 = acc;
    const __th_2 = xaObjWasmGlobalGet(xaBeWasmGGcStress(), __th_1);
    const __th_3 = xaObjWasmIf(64n, __th_2);
    const __th_4 = xaObjWasmLocalGet(0n, __th_3);
    const __th_5 = xaBeWasmRcall(xaBeWasmFidx("rt_alloc_slow", mc), mc, __th_4);
    return xaObjWasmEnd(__th_5);
  } else if (al_equal(nm, "rt_b_cons")) {
    const __th_1 = acc;
    const __th_2 = xaObjWasmGlobalGet(xaBeWasmGGcStress(), __th_1);
    const __th_3 = xaObjWasmIf(64n, __th_2);
    const __th_4 = xaObjWasmLocalGet(0n, __th_3);
    const __th_5 = xaObjWasmLocalGet(1n, __th_4);
    const __th_6 = xaBeWasmRcall(xaBeWasmFidx("rt_cons_slow", mc), mc, __th_5);
    return xaObjWasmEnd(__th_6);
  } else if (al_equal(nm, "rt_alloc_slow")) {
    const __th_1 = acc;
    const __th_2 = xaObjWasmGlobalGet(xaBeWasmGGcStress(), __th_1);
    const __th_3 = xaObjWasmIf(64n, __th_2);
    const __th_4 = xaObjWasmCall(xaBeWasmFidx("rt_gc_entry", mc), __th_3);
    const __th_5 = xaObjWasmGlobalGet(xaBeWasmGGcStressCount(), __th_4);
    const __th_6 = xaObjWasmI64Const(1n, __th_5);
    const __th_7 = xaObjWasmOp(124n, __th_6);
    const __th_8 = xaObjWasmGlobalSet(xaBeWasmGGcStressCount(), __th_7);
    return xaObjWasmEnd(__th_8);
  } else {
    return acc;
  }
}

/** Enter the loop's first block or the block selected by a previously taken backward edge. */
export function xaBeWasmEmitDispatch(fx: unknown, acc: unknown): unknown {
  const depths = (fx.get("dispatch-depths") ?? null);
  if ((depths === null)) {
    return acc;
  } else {
    const __th_1 = acc;
    const __th_2 = xaObjWasmBlock(64n, __th_1);
    const __th_3 = xaObjWasmLocalGet((fx.get("tpc") ?? null), __th_2);
    const __th_4 = xaObjWasmBrTable(depths, 0n, __th_3);
    return xaObjWasmEnd(__th_4);
  }
}

/** Spill entry parameters that are slot-resident into their shadow slots once after the frame prologue. */
export function xaBeWasmInitSlotParamsLoop(fps: unknown, eps: unknown, i: unknown, srm: unknown, tsb: unknown, acc: unknown): unknown {
  if ((fps === null)) {
    return acc;
  } else {
    const fnm = xaAirVParamName(head(fps));
    const enm = (pairp(eps) ? xaAirVParamName(head(eps)) : null);
    const k1 = (srm.get(fnm) ?? null);
    const k2 = (((!(enm === null)) && (!(al_equal(enm, fnm)))) ? (srm.get(enm) ?? null) : null);
    const a1 = (
      (k1 === null)
        ? acc
        : (() => {
          const __th_1 = acc;
          const __th_2 = xaObjWasmLocalGet(tsb, __th_1);
          const __th_3 = xaObjWasmLocalGet(i, __th_2);
          return xaObjWasmMem(55n, 3n, al_wrap((8n * k1)), __th_3);
        })()
    );
    const a2 = (
      (k2 === null)
        ? a1
        : (() => {
          const __th_1 = a1;
          const __th_2 = xaObjWasmLocalGet(tsb, __th_1);
          const __th_3 = xaObjWasmLocalGet(i, __th_2);
          return xaObjWasmMem(55n, 3n, al_wrap((8n * k2)), __th_3);
        })()
    );
    return xaBeWasmInitSlotParamsLoop(tail(fps), (pairp(eps) ? tail(eps) : null), al_wrap((i + 1n)), srm, tsb, a2);
  }
}

/** Spill any slot-resident entry parameters into their shadow slots before entering the CFG loop. */
export function xaBeWasmInitSlotParams(fn: unknown, fx: unknown, acc: unknown): unknown {
  const srm = (fx.get("slot-res") ?? null);
  if (((srm === null) || (al_len(srm) === 0n))) {
    return acc;
  } else {
    const blks = xaAirFnBlocks(fn);
    const eps = ((xaAirVNblks(blks) > 0n) ? xaAirBlkParams(xaAirVBlkAt(blks, 0n)) : null);
    return xaBeWasmInitSlotParamsLoop(xaAirFnParams(fn), eps, 0n, srm, (fx.get("tsb") ?? null), acc);
  }
}

/** Emit the whole function body (prologue + structured reducible CFG or fallback dispatcher), returning (body-rev . mc). */
export function xaBeWasmEmitBody(fn: unknown, fx: unknown, mc: unknown): unknown {
  if ((!((fx.get("scfg") ?? null) === null))) {
    return xaBeWasmScfgEmitBody(fn, fx, mc);
  } else {
    const blks = xaAirFnBlocks(fn);
    const a0 = xaBeWasmInitSlotParams(fn, fx, xaBeWasmPro(fx, mc, xaBeWasmAllocPro(xaAirFnName(fn), mc, null)));
    const back = (fx.get("back") ?? null);
    const a1 = xaBeWasmOpenBlocks((fx.get("nlabels") ?? null), (al_truthy(back) ? xaObjWasmLoop(64n, a0) : a0));
    const r = xaBeWasmEmitBlks(blks, 0n, (fx.get("nb") ?? null), fx, mc, xaBeWasmEmitDispatch(fx, a1));
    const a2 = (al_truthy(back) ? xaObjWasmEnd(head(r)) : head(r));
    return cons(xaObjWasmUnreachable(a2), tail(r));
  }
}

/**
 * Compile one AIR function to (list name type-params type-results locals body-rev), threading mc. Dual-width AVX2
 * selects legalize to 2x128-bit SIMD128 loops (failing closed to xa-air-opt-lv-avx2-strip-fn on unsupported shapes);
 * under --wasm-no-simd they strip to 128-bit, scalarize 128-bit copies, and reject any remaining v128 value.
 */
export function xaBeWasmCompileFn(fn00: unknown, dm: unknown, flm: unknown, rtP: unknown, mc: unknown): unknown {
  const ns = xaBeWasmO(mc, "no-simd");
  const leaf = (al_truthy(rtP) ? xaBeWasmMediaLeafRec(xaAirFnName(fn00), ns) : null);
  if ((!(leaf === null))) {
    return cons(leaf, mc);
  } else {
    const fn0 = (al_truthy(ns) ? xaAirOptLvAvx2StripFn(fn00) : xaBeWasmW256Fn(fn00, mc));
    const fn1 = (al_truthy(ns) ? xaBeWasmNosimdFn(fn0) : fn0);
    const fn = xaBeWasmPruneFn(fn1);
    const nm = xaAirFnName(fn);
    const pv = xaBeWasmParamVts(xaAirFnParams(fn), null);
    const msg = xaBeWasmFnUnsup(fn, mc);
    if ((!(msg === null))) {
      throw new Error(("unsupported on wasm32: " + msg + " in " + al_str(nm)));
    } else {
      const fx = xaBeWasmMkFx(fn, dm, flm, rtP, mc);
      const _ = (
        (al_truthy(ns) &&
          (al_truthy(xaAirVInListP(123n, pv)) ||
            al_truthy(xaAirVInListP(123n, (fx.get("res") ?? null))) ||
            al_truthy(xaAirVInListP(123n, (fx.get("ltypes") ?? null)))))
          ? (() => { throw new Error(("unsupported on wasm32 with --wasm-no-simd: v128 value in " + al_str(nm))); })()
          : true
      );
      const r = xaBeWasmEmitBody(fn, fx, mc);
      const mc1 = xaObjWasmRecDbgVmap(tail(r), rtP, nm, fn, fx, pv);
      return cons([nm, pv, (fx.get("res") ?? null), reverse((fx.get("ltypes") ?? null)), head(r)], mc1);
    }
  }
}

/** Add one reference to each of names in the count map m. */
export function xaBeWasmNsBump(names: unknown, m: unknown): unknown {
  if ((names === null)) {
    return m;
  } else {
    const c = (m.get(head(names)) ?? null);
    return xaBeWasmNsBump(tail(names), mapPut(m, head(names), ((c === null) ? 1n : al_wrap((c + 1n)))));
  }
}

/**
 * --wasm-no-simd use counts of a block's instructions, threading (all references, v.store value references, names
 * defined by 128-bit v.load).
 */
export function xaBeWasmNsCountInsts(insts: unknown, i: unknown, n: unknown, c: unknown): unknown {
  if ((i >= n)) {
    return c;
  } else {
    const ins = xaAirVInstAt(insts, i);
    const op = al_str(xaAirInstOp(ins));
    const args = xaAirInstArgs(ins);
    const d = head(xaAirInstDsts(ins));
    const v = (al_equal(op, "v.store") ? nth(3n, args) : null);
    return xaBeWasmNsCountInsts(insts, al_wrap((i + 1n)), n, [
      xaBeWasmNsBump(xaBeWasmOpsVars(args, null), nth(0n, c)),
      (al_eq(xaAirVOpTag(v), sym("var")) ? xaBeWasmNsBump([nth(1n, v)], nth(1n, c)) : nth(1n, c)),
      (
        (al_equal(op, "v.load") && al_truthy(xaBeWasmV128TyP(xaAirVDstType(d))))
          ? mapPut(nth(2n, c), xaAirVDstName(d), true)
          : nth(2n, c)
      )
    ]);
  }
}

/** Use counts of all blocks, terminator operands included. */
export function xaBeWasmNsCount(blks: unknown, i: unknown, n: unknown, c: unknown): unknown {
  if ((i >= n)) {
    return c;
  } else {
    const b = xaAirVBlkAt(blks, i);
    const insts = xaAirBlkInsts(b);
    const c1 = xaBeWasmNsCountInsts(insts, 0n, xaAirVNinsts(insts), c);
    const tm = xaAirBlkTerm(b);
    return xaBeWasmNsCount(blks, al_wrap((i + 1n)), n, (
      (tm === null)
        ? c1
        : cons(xaBeWasmNsBump(xaBeWasmOpsVars(xaAirTermArgs(tm), null), head(c1)), tail(c1))
    ));
  }
}

/** Whether 128-bit value nm is scalarized: a v.load result whose every reference is a v.store value. */
export function xaBeWasmNsP(nm: unknown, c: unknown): unknown {
  return (
    (!(nm === null))
      ? (
        al_truthy(((nth(2n, c)).get(nm) ?? null))
          ? al_equal(((nth(0n, c)).get(nm) ?? null), ((nth(1n, c)).get(nm) ?? null))
          : null
      )
      : null
  );
}

/**
 * Rewrite a scalarized v.load (v.store) into two i64 l.load (l.store) at off and off + 8, adding the offset in a
 * fresh i64 when it is not an immediate. Returns (insts-rev . valtbl).
 */
export function xaBeWasmNsSplit(ins: unknown, nm: unknown, bi: unknown, i: unknown, vt: unknown, acc: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const ld = al_equal(al_str(xaAirInstOp(ins)), "v.load");
  const off = nth(2n, args);
  const imm = al_eq(xaAirVOpTag(off), sym("imm-i"));
  const tmp = (al_str(nm) + ("%o" + (al_str(bi) + ("_" + al_str(i)))));
  const off8 = (al_truthy(imm) ? [sym("imm-i"), (nth(1n, off) + 8n)] : [sym("var"), tmp]);
  const pre = (
    al_truthy(imm)
      ? acc
      : cons(xaAirMkInst([[tmp, "i64"]], "l.add", [off, [sym("imm-i"), 8n]], null, null, null), acc)
  );
  const lo = (al_str(nm) + "%lo");
  const hi = (al_str(nm) + "%hi");
  const ty = [sym("imm-type"), "i64"];
  const base = nth(1n, args);
  const vt0 = (al_truthy(imm) ? vt : xaBeWasmMput(tmp, [tmp, "i64", null], vt));
  const vt1 = (() => {
    const __th_1 = vt0;
    const __th_2 = xaBeWasmMput(lo, [lo, "i64", null], __th_1);
    return xaBeWasmMput(hi, [hi, "i64", null], __th_2);
  })();
  return cons(
    (
      al_truthy(ld)
        ? cons(
          xaAirMkInst([[hi, "i64"]], "l.load", [ty, base, off8], null, null, null),
          cons(xaAirMkInst([[lo, "i64"]], "l.load", [ty, base, off], null, null, null), pre)
        )
        : cons(
          xaAirMkInst(null, "l.store", [ty, base, off8, [sym("var"), hi]], null, null, null),
          cons(xaAirMkInst(null, "l.store", [ty, base, off, [sym("var"), lo]], null, null, null), pre)
        )
    ),
    vt1
  );
}

/** Scalarize one block's instructions. Returns (insts-rev . valtbl). */
export function xaBeWasmNsInsts(insts: unknown, i: unknown, n: unknown, bi: unknown, c: unknown, vt: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return cons(acc, vt);
  } else {
    const ins = xaAirVInstAt(insts, i);
    const op = al_str(xaAirInstOp(ins));
    const v = nth(3n, xaAirInstArgs(ins));
    const nm = (al_equal(op, "v.load") ? xaAirVDstName(head(xaAirInstDsts(ins))) : ((al_equal(op, "v.store") && al_eq(xaAirVOpTag(v), sym("var"))) ? nth(1n, v) : null));
    const r = (
      al_truthy(xaBeWasmNsP(nm, c))
        ? xaBeWasmNsSplit(ins, nm, bi, i, vt, acc)
        : cons(cons(ins, acc), vt)
    );
    return xaBeWasmNsInsts(insts, al_wrap((i + 1n)), n, bi, c, tail(r), head(r));
  }
}

/** Scalarize every block. Returns (blocks-rev . valtbl). */
export function xaBeWasmNsBlks(blks: unknown, i: unknown, n: unknown, c: unknown, vt: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return cons(acc, vt);
  } else {
    const b = xaAirVBlkAt(blks, i);
    const insts = xaAirBlkInsts(b);
    const r = xaBeWasmNsInsts(insts, 0n, xaAirVNinsts(insts), i, c, vt, null);
    const b1 = xaAirMkBlk(
      xaAirBlkId(b),
      xaAirBlkName(b),
      xaAirBlkParams(b),
      xaAirListToVec(reverse(head(r))),
      xaAirBlkTerm(b),
      xaAirBlkAttrs(b)
    );
    return xaBeWasmNsBlks(blks, al_wrap((i + 1n)), n, c, tail(r), cons(b1, acc));
  }
}

/**
 * --wasm-no-simd: lower the 128-bit copies of the runtime (a v.load feeding only v.stores, as in the GC's object
 * moves) to scalar i64 loads and stores; any other vector code is left for the fail-closed pre-scan.
 */
export function xaBeWasmNosimdFn(fn: unknown): unknown {
  const blks = xaAirFnBlocks(fn);
  const nb = xaAirVNblks(blks);
  const c = xaBeWasmNsCount(blks, 0n, nb, [new Map(), new Map(), new Map()]);
  if ((al_len(nth(2n, c)) === 0n)) {
    return fn;
  } else {
    const r = xaBeWasmNsBlks(blks, 0n, nb, c, (() => {
      const vt = xaAirFnValtbl(fn);
      if ((vt === null)) {
        return new Map();
      } else {
        return vt;
      }
    })(), null);
    return xaAirMkFn(
      xaAirFnName(fn),
      xaAirFnParams(fn),
      xaAirFnRets(fn),
      xaAirFnEffects(fn),
      xaAirFnCaps(fn),
      xaAirListToVec(reverse(head(r))),
      tail(r),
      xaAirFnValord(fn),
      xaAirFnBlkidx(fn),
      xaAirFnAttrs(fn)
    );
  }
}

/** Compile a list of AIR functions, accumulating compiled records (reversed). */
export function xaBeWasmCompileFns(fns: unknown, dm: unknown, flm: unknown, rtP: unknown, mc: unknown, acc: unknown): unknown {
  if ((fns === null)) {
    return cons(acc, mc);
  } else {
    const r = xaBeWasmCompileFn(head(fns), dm, flm, rtP, mc);
    return xaBeWasmCompileFns(tail(fns), dm, flm, rtP, tail(r), cons(head(r), acc));
  }
}

/**
 * (ety lanes lane-bytes bytes) of a 16-byte AIR vector type, failing closed on any other type or width: wasm32
 * SIMD128 has only 128-bit vectors (256-bit AIR vectors are x86-64 AVX only).
 */
export function xaBeWasmVinfo(vty: unknown): unknown {
  if ((pairp(vty) && al_eq(head(vty), sym("vec")) && (nth(3n, xaBeA64VecInfo(vty)) === 16n))) {
    return xaBeA64VecInfo(vty);
  } else {
    throw new Error(("unsupported on wasm32: " + (formatSexp(vty) + " is not a 128-bit vector type")));
  }
}

/** Declared AIR type of operand op (a vector variable's (vec T N) type). */
export function xaBeWasmVopTy(op: unknown, fx: unknown): unknown {
  return xaAirVOpType(op, (fx.get("valtbl") ?? null));
}

/** Whether a lane element type is f32 or f64. */
export function xaBeWasmVflP(ety: unknown): unknown {
  return (al_equal(ety, "f32") || al_equal(ety, "f64"));
}

/**
 * SIMD128 sub-opcode of a lane-wise binary AIR op on element type ety, or nil where the op needs an expansion
 * (float and i64 min/max, i8 multiply). Integer compares and min/max are signed.
 */
export function xaBeWasmVbinCode(op: unknown, ety: unknown): unknown {
  const k = (al_equal(ety, "i8") ? 0n : (al_equal(ety, "i16") ? 1n : (al_equal(ety, "i32") ? 2n : (al_equal(ety, "i64") ? 3n : (al_equal(ety, "f32") ? 4n : 5n)))));
  return xaBeWasmStrCase(
    op,
    "v.add"(nth(k, [110n, 142n, 174n, 206n, 228n, 240n])),
    "v.sub"(nth(k, [113n, 145n, 177n, 209n, 229n, 241n])),
    "v.mul"(nth(k, [null, 149n, 181n, 213n, 230n, 242n])),
    "v.div"(nth(k, [null, null, null, null, 231n, 243n])),
    "v.cmpeq"(nth(k, [35n, 45n, 55n, 214n, 65n, 71n])),
    "v.cmpgt"(nth(k, [39n, 49n, 59n, 217n, 68n, 74n])),
    "v.min"(nth(k, [118n, 150n, 182n, null, null, null])),
    "v.max"(nth(k, [120n, 152n, 184n, null, null, null])),
    "v.and"(78n),
    "v.or"(80n),
    "v.xor"(81n),
    else_(null)
  );
}

/** Push vector operands x then y and apply SIMD128 sub-opcode code. Returns (acc . mc). */
export function xaBeWasmVpush2(x: unknown, y: unknown, code: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const r0 = xaBeWasmOp(x, 123n, null, fx, mc, acc);
  const r1 = xaBeWasmOp(y, 123n, null, fx, tail(r0), head(r0));
  return cons(xaObjWasmSimd(code, head(r1)), tail(r1));
}

/**
 * pmin/pmax sub-opcode for f32/f64 lanes, applied to (b, a): pmin(b, a) = (a < b) ? a : b and pmax(b, a) =
 * (a > b) ? a : b, exactly AIR float v.min/v.max (b on NaN or equal lanes, like minps/maxps with a as destination).
 */
export function xaBeWasmVfmmCode(minP: unknown, ety: unknown): unknown {
  if (al_equal(ety, "f32")) {
    if (al_truthy(minP)) {
      return 234n;
    } else {
      return 235n;
    }
  } else if (al_truthy(minP)) {
    return 246n;
  } else {
    return 247n;
  }
}

/** i64x2 signed min/max: v128.bitselect(a, b, i64x2.gt_s(b, a)) for min, bitselect(a, b, gt_s(a, b)) for max. */
export function xaBeWasmEmitVI64mm(minP: unknown, a: unknown, b: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const r0 = xaBeWasmOp(a, 123n, null, fx, mc, acc);
  const r1 = xaBeWasmOp(b, 123n, null, fx, tail(r0), head(r0));
  const r2 = (
    al_truthy(minP)
      ? xaBeWasmVpush2(b, a, 217n, fx, tail(r1), head(r1))
      : xaBeWasmVpush2(a, b, 217n, fx, tail(r1), head(r1))
  );
  return cons(xaObjWasmSimd(82n, head(r2)), tail(r2));
}

/** i8x16 wrapping multiply: the even (low) bytes of the i16x8.extmul_low/high_i8x16_s products, by one shuffle. */
export function xaBeWasmEmitVI8mul(a: unknown, b: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const r0 = xaBeWasmVpush2(a, b, 156n, fx, mc, acc);
  const r1 = xaBeWasmVpush2(a, b, 157n, fx, tail(r0), head(r0));
  return cons(
    xaObjWasmSimdBytes(
      13n,
      [0n, 2n, 4n, 6n, 8n, 10n, 12n, 14n, 16n, 18n, 20n, 22n, 24n, 26n, 28n, 30n],
      head(r1)
    ),
    tail(r1)
  );
}

/**
 * Push a lane-wise binary v.* op (add sub mul div min max and or xor cmpeq cmpgt) onto the Wasm stack, keeping
 * the exact AIR operand order of every float op so NaN payload selection matches the scalar -O1 code.
 */
export function xaBeWasmPushVbin(ins: unknown, op: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const a = nth(0n, args);
  const b = nth(1n, args);
  const ety = nth(0n, xaBeWasmVinfo(xaBeWasmVopTy(a, fx)));
  const code = xaBeWasmVbinCode(op, ety);
  const mm = (al_equal(op, "v.min") || al_equal(op, "v.max"));
  if ((!(code === null))) {
    return xaBeWasmVpush2(a, b, code, fx, mc, acc);
  } else if ((al_truthy(mm) && al_truthy(xaBeWasmVflP(ety)))) {
    return xaBeWasmVpush2(b, a, xaBeWasmVfmmCode(al_equal(op, "v.min"), ety), fx, mc, acc);
  } else if ((al_truthy(mm) && al_equal(ety, "i64"))) {
    return xaBeWasmEmitVI64mm(al_equal(op, "v.min"), a, b, fx, mc, acc);
  } else if ((al_equal(op, "v.mul") && al_equal(ety, "i8"))) {
    return xaBeWasmEmitVI8mul(a, b, fx, mc, acc);
  } else {
    throw new Error(("unsupported on wasm32: " + (op + (" on " + ety))));
  }
}

/** Lower a lane-wise binary v.* op into its v128 destination. */
export function xaBeWasmEmitVbin(ins: unknown, op: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const d0 = xaAirVDstName(head(xaAirInstDsts(ins)));
  const r = xaBeWasmPushVbin(ins, op, fx, mc, acc);
  return cons(xaBeWasmSet(d0, 123n, fx, head(r)), tail(r));
}

/** Push `v.sqrt` of `(vec f32 4)` (`f32x4.sqrt`, 227) or `(vec f64 2)` (`f64x2.sqrt`, 239) onto the Wasm stack. */
export function xaBeWasmPushVsqrt(ins: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const src = head(xaAirInstArgs(ins));
  const ety = nth(0n, xaBeWasmVinfo(xaBeWasmVopTy(src, fx)));
  const code = (al_equal(ety, "f32") ? 227n : (al_equal(ety, "f64") ? 239n : (() => { throw new Error(("unsupported on wasm32: v.sqrt on " + ety)); })()));
  const r = xaBeWasmOp(src, 123n, null, fx, mc, acc);
  return cons(xaObjWasmSimd(code, head(r)), tail(r));
}

/** Lower `v.sqrt` into its v128 destination, lane-wise IEEE-754 exactly like `l.fsqrt`. */
export function xaBeWasmEmitVsqrt(ins: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const d0 = xaAirVDstName(head(xaAirInstDsts(ins)));
  const r = xaBeWasmPushVsqrt(ins, fx, mc, acc);
  return cons(xaBeWasmSet(d0, 123n, fx, head(r)), tail(r));
}

/** Push lane k of float vector op as an f64 (f32 lanes promoted exactly). Returns (acc . mc). */
export function xaBeWasmVlaneF64(op: unknown, ety: unknown, k: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const r = xaBeWasmOp(op, 123n, null, fx, mc, acc);
  return cons(
    (
      al_equal(ety, "f32")
        ? cons(187n, xaObjWasmSimdLane(31n, k, head(r)))
        : xaObjWasmSimdLane(33n, k, head(r))
    ),
    tail(r)
  );
}

/** Push lane k of integer vector op as an i64, sign-extended from the lane width. Returns (acc . mc). */
export function xaBeWasmVlaneI64(op: unknown, ety: unknown, k: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const r = xaBeWasmOp(op, 123n, null, fx, mc, acc);
  return cons(
    xaBeWasmStrCase(
      ety,
      "i8"(cons(172n, xaObjWasmSimdLane(21n, k, head(r)))),
      "i16"(cons(172n, xaObjWasmSimdLane(24n, k, head(r)))),
      "i32"(cons(172n, xaObjWasmSimdLane(27n, k, head(r)))),
      else_(xaObjWasmSimdLane(29n, k, head(r)))
    ),
    tail(r)
  );
}

/** Prepend n lanes of the eb-byte little-endian two's-complement image of integer v (v128.const immediate bytes). */
export function xaBeWasmVconstRep(v: unknown, eb: unknown, n: unknown, acc: unknown): unknown {
  if ((n <= 0n)) {
    return acc;
  } else {
    return xaBeWasmVconstRep(v, eb, al_wrap((n - 1n)), xaObjWasmLe(v, eb, acc));
  }
}

/**
 * Lower v.broadcast: an integer immediate on integer lanes becomes v128.const (the low lane bits of the value), any
 * other source a splat (i64 sources wrapped to i32 for i8/i16/i32 lanes, which keeps the low lane bits exactly).
 */
export function xaBeWasmEmitVbcast(ins: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const hasTy = al_eq(xaAirVOpTag(head(args)), sym("imm-type"));
  const src = (al_truthy(hasTy) ? nth(1n, args) : head(args));
  const d = head(xaAirInstDsts(ins));
  const vi = xaBeWasmVinfo((al_truthy(hasTy) ? xaAirVOpArg1(head(args)) : xaAirVDstType(d)));
  const ety = nth(0n, vi);
  const fl = xaBeWasmVflP(ety);
  const r = (
    (al_eq(xaAirVOpTag(src), sym("imm-i")) && (!al_truthy(fl)))
      ? cons(xaBeWasmVconstRep(xaAirVOpArg1(src), nth(2n, vi), nth(1n, vi), xaObjWasmSimd(12n, acc)), mc)
      : (() => {
        const r0 = xaBeWasmOp(src, (al_equal(ety, "f64") ? 124n : (al_equal(ety, "f32") ? 125n : 126n)), null, fx, mc, acc);
        const a0 = ((al_truthy(fl) || al_equal(ety, "i64")) ? head(r0) : cons(167n, head(r0)));
        return cons(
          xaObjWasmSimd(
            xaBeWasmStrCase(ety, "i8"(15n), "i16"(16n), "i32"(17n), "i64"(18n), "f32"(19n), else_(20n)),
            a0
          ),
          tail(r0)
        );
      })()
  );
  return cons(xaBeWasmSet(xaAirVDstName(d), 123n, fx, head(r)), tail(r));
}

/**
 * Lower v.extract of scalar lane k: integer lanes sign-extended into the i64 local (the canonical narrow form, as
 * AArch64 SMOV), float lanes into their f32/f64 local. Vector-part extraction needs a 256-bit source and fails closed.
 */
export function xaBeWasmEmitVextract(ins: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const rem = (al_eq(xaAirVOpTag(head(args)), sym("imm-type")) ? tail(args) : args);
  const src = nth(0n, rem);
  const k = xaAirVOpArg1(nth(1n, rem));
  const d = head(xaAirInstDsts(ins));
  const vi = xaBeWasmVinfo(xaBeWasmVopTy(src, fx));
  const ety = nth(0n, vi);
  const chk = (
    (pairp(xaAirVDstType(d)) || (!numberp(k)) || (k < 0n) || (k >= nth(1n, vi)))
      ? (() => { throw new Error(("unsupported on wasm32: v.extract lane " + formatSexp(nth(1n, rem)))); })()
      : true
  );
  const r = (
    al_truthy(xaBeWasmVflP(ety))
      ? xaBeWasmOp(src, 123n, null, fx, mc, acc)
      : xaBeWasmVlaneI64(src, ety, k, fx, mc, acc)
  );
  const pr = (al_equal(ety, "f32") ? cons(125n, xaObjWasmSimdLane(31n, k, head(r))) : (al_equal(ety, "f64") ? cons(124n, xaObjWasmSimdLane(33n, k, head(r))) : cons(126n, head(r))));
  return cons(xaBeWasmSet(xaAirVDstName(d), head(pr), fx, tail(pr)), tail(r));
}

/**
 * Lower v.movemask: the lane sign bits in lane order (bit i from lane i, like pmovmskb / movmskps) through
 * i8x16/i16x8/i32x4/i64x2.bitmask, zero-extended to the i64 destination.
 */
export function xaBeWasmEmitVmovemask(ins: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const src = (al_eq(xaAirVOpTag(head(args)), sym("imm-type")) ? nth(1n, args) : head(args));
  const ety = nth(0n, xaBeWasmVinfo(xaBeWasmVopTy(src, fx)));
  const code = (al_equal(ety, "i8") ? 100n : (al_equal(ety, "i16") ? 132n : ((al_equal(ety, "i32") || al_equal(ety, "f32")) ? 164n : 196n)));
  const r = xaBeWasmOp(src, 123n, null, fx, mc, acc);
  return cons(
    xaBeWasmSet(xaAirVDstName(head(xaAirInstDsts(ins))), 126n, fx, cons(173n, xaObjWasmSimd(code, head(r)))),
    tail(r)
  );
}

/**
 * Lower v.widen of the low lanes to double width (the verified forms): i64x2.extend_low_i32x4_s for i32 -> i64 and
 * f64x2.promote_low_f32x4 for f32 -> f64.
 */
export function xaBeWasmEmitVwiden(ins: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const hasTy = al_eq(xaAirVOpTag(head(args)), sym("imm-type"));
  const src = (al_truthy(hasTy) ? nth(1n, args) : head(args));
  const d = head(xaAirInstDsts(ins));
  const dety = nth(0n, xaBeWasmVinfo((al_truthy(hasTy) ? xaAirVOpArg1(head(args)) : xaAirVDstType(d))));
  const sety = nth(0n, xaBeWasmVinfo(xaBeWasmVopTy(src, fx)));
  const code = ((al_equal(dety, "i64") && al_equal(sety, "i32")) ? 199n : ((al_equal(dety, "f64") && al_equal(sety, "f32")) ? 95n : (() => { throw new Error(("unsupported on wasm32: v.widen " + (sety + (" -> " + dety)))); })()));
  const r = xaBeWasmOp(src, 123n, null, fx, mc, acc);
  return cons(xaBeWasmSet(xaAirVDstName(d), 123n, fx, xaObjWasmSimd(code, head(r))), tail(r));
}

/**
 * Fold integer lanes k..n-1 of src into the i64 accumulator local tb with reduction rop (min/max select the lane
 * on lane < acc / lane > acc, as the AArch64 csel fold).
 */
export function xaBeWasmVredI(rop: unknown, src: unknown, ety: unknown, k: unknown, n: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  if ((k >= n)) {
    return cons(acc, mc);
  } else {
    const tb = (fx.get("tb") ?? null);
    const tc = (fx.get("tc") ?? null);
    const r = xaBeWasmVlaneI64(src, ety, k, fx, mc, acc);
    const a1 = (
      (al_equal(rop, "min") || al_equal(rop, "max"))
        ? xaBeWasmAsm(
          head(r),
          lset(tc),
          lget(tc),
          lget(tb),
          lget(tc),
          lget(tb),
          op((al_equal(rop, "min") ? 83n : 85n)),
          select(),
          lset(tb)
        )
        : xaBeWasmAsm(
          head(r),
          lget(tb),
          op(
            xaBeWasmStrCase(
              rop,
              "mul"(126n),
              "and"(131n),
              "or"(132n),
              "xor"(133n),
              "add"(124n),
              else_((() => { throw new Error(("unsupported on wasm32: v.reduce " + rop)); })())
            )
          ),
          lset(tb)
        )
    );
    return xaBeWasmVredI(rop, src, ety, al_wrap((k + 1n)), n, fx, tail(r), a1);
  }
}

/**
 * Fold float lanes k..n-1 of src into the f64 accumulator local tf: add/mul in lane order, min/max keeping a NaN
 * accumulator, else taking a NaN lane, else the ordered min/max (the AArch64 kit's fold, bit for bit).
 */
export function xaBeWasmVredF(rop: unknown, src: unknown, ety: unknown, k: unknown, n: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  if ((k >= n)) {
    return cons(acc, mc);
  } else {
    const tf = (fx.get("tf") ?? null);
    const tf2 = (fx.get("tf2") ?? null);
    const r = xaBeWasmVlaneF64(src, ety, k, fx, mc, acc);
    const a1 = (
      (al_equal(rop, "min") || al_equal(rop, "max"))
        ? xaBeWasmAsm(
          head(r),
          lset(tf2),
          lget(tf),
          lget(tf2),
          lget(tf),
          lget(tf),
          op(98n),
          lget(tf),
          lget(tf2),
          op((al_equal(rop, "min") ? 101n : 102n)),
          op(114n),
          select(),
          lset(tf)
        )
        : xaBeWasmAsm(
          head(r),
          lset(tf2),
          lget(tf),
          lget(tf2),
          op(
            xaBeWasmStrCase(
              rop,
              "mul"(162n),
              "add"(160n),
              else_((() => { throw new Error(("unsupported on wasm32: v.reduce " + rop)); })())
            )
          ),
          lset(tf)
        )
    );
    return xaBeWasmVredF(rop, src, ety, al_wrap((k + 1n)), n, fx, tail(r), a1);
  }
}

/** Keep the reduction accumulator on the stack in lane order, including f32's wide intermediate. */
export function xaBeWasmVredStack(code: unknown, src: unknown, ety: unknown, k: unknown, n: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  if ((k >= n)) {
    return cons(acc, mc);
  } else {
    const r = (
      al_truthy(xaBeWasmVflP(ety))
        ? xaBeWasmVlaneF64(src, ety, k, fx, mc, acc)
        : xaBeWasmVlaneI64(src, ety, k, fx, mc, acc)
    );
    return xaBeWasmVredStack(code, src, ety, al_wrap((k + 1n)), n, fx, tail(r), ((k === 0n) ? head(r) : cons(code, head(r))));
  }
}

/** Select a stack-fold instruction only where the scalar lane order and operand types stay unchanged. */
export function xaBeWasmVredStackOp(rop: unknown, ety: unknown): unknown {
  if (al_truthy(xaBeWasmVflP(ety))) {
    return xaBeWasmStrCase(rop, "add"(160n), "mul"(162n), else_(null));
  } else {
    return xaBeWasmStrCase(rop, "add"(124n), "mul"(126n), "and"(131n), "or"(132n), "xor"(133n), else_(null));
  }
}

/**
 * Lower v.reduce (add mul and or xor min max, default add) of all lanes in lane order: integer lanes in i64 then
 * wrapped to the lane width, float lanes in f64 with one final rounding for f32.
 */
export function xaBeWasmEmitVreduce(ins: unknown, fx: unknown, mc: unknown, acc: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const hasRop = al_eq(xaAirVOpTag(head(args)), sym("imm-sym"));
  const rop = (al_truthy(hasRop) ? stringDowncase(al_str(xaAirVOpArg1(head(args)))) : "add");
  const rem = (al_truthy(hasRop) ? tail(args) : args);
  const src = (al_eq(xaAirVOpTag(head(rem)), sym("imm-type")) ? nth(1n, rem) : head(rem));
  const vi = xaBeWasmVinfo(xaBeWasmVopTy(src, fx));
  const ety = nth(0n, vi);
  const d0 = xaAirVDstName(head(xaAirInstDsts(ins)));
  const code = xaBeWasmVredStackOp(rop, ety);
  if ((!(code === null))) {
    const r = xaBeWasmVredStack(code, src, ety, 0n, nth(1n, vi), fx, mc, acc);
    const a = head(r);
    return cons(
      (al_equal(ety, "f32") ? xaBeWasmSet(d0, 125n, fx, cons(182n, a)) : (al_equal(ety, "f64") ? xaBeWasmSet(d0, 124n, fx, a) : xaBeWasmSet(d0, 126n, fx, xaBeWasmWrap(ety, a)))),
      tail(r)
    );
  } else if (al_truthy(xaBeWasmVflP(ety))) {
    const tf = (fx.get("tf") ?? null);
    const r0 = xaBeWasmVlaneF64(src, ety, 0n, fx, mc, acc);
    const r1 = xaBeWasmVredF(rop, src, ety, 1n, nth(1n, vi), fx, tail(r0), xaObjWasmLocalSet(tf, head(r0)));
    const a2 = xaObjWasmLocalGet(tf, head(r1));
    return cons(
      (
        al_equal(ety, "f32")
          ? xaBeWasmSet(d0, 125n, fx, cons(182n, a2))
          : xaBeWasmSet(d0, 124n, fx, a2)
      ),
      tail(r1)
    );
  } else {
    const tb = (fx.get("tb") ?? null);
    const r0 = xaBeWasmVlaneI64(src, ety, 0n, fx, mc, acc);
    const r1 = xaBeWasmVredI(rop, src, ety, 1n, nth(1n, vi), fx, tail(r0), xaObjWasmLocalSet(tb, head(r0)));
    return cons(xaBeWasmSet(d0, 126n, fx, xaBeWasmWrap(ety, xaObjWasmLocalGet(tb, head(r1)))), tail(r1));
  }
}

/** SIMD128-lowered v.* ops beyond v.load / v.store / v.zeroupper (used by the fail-closed pre-scan). */
export function xaBeWasmSimdOpP(op: unknown): unknown {
  return (
    al_equal(op, "v.add") ||
    (
      al_equal(op, "v.sub") ||
      (
        al_equal(op, "v.mul") ||
        (
          al_equal(op, "v.min") ||
          (
            al_equal(op, "v.max") ||
            (
              al_equal(op, "v.and") ||
              (
                al_equal(op, "v.or") ||
                (
                  al_equal(op, "v.xor") ||
                  (
                    al_equal(op, "v.cmpeq") ||
                    (
                      al_equal(op, "v.cmpgt") ||
                      (
                        al_equal(op, "v.fma") ||
                        (
                          al_equal(op, "v.sdot") ||
                          (
                            al_equal(op, "v.broadcast") ||
                            (
                              al_equal(op, "v.extract") ||
                              (
                                al_equal(op, "v.movemask") ||
                                (
                                  al_equal(op, "v.widen") ||
                                  (
                                    al_equal(op, "v.reduce") ||
                                    (
                                      al_equal(op, "v.div") ||
                                      (al_equal(op, "v.sqrt") || (al_equal(op, "v.f16.widen") || al_equal(op, "v.f16.narrow")))
                                    )
                                  )
                                )
                              )
                            )
                          )
                        )
                      )
                    )
                  )
                )
              )
            )
          )
        )
      )
    )
  );
}

/** Whether op is a v.* vector op (the fail-closed pre-scan width-checks every one of them). */
export function xaBeWasmVopP(op: unknown): unknown {
  return (stringp(op) && (al_bool((al_len(op) > 2n)) && al_equal(al_sub(op, 0n, 2n), "v.")));
}

/** Whether vector type ty is a 16-byte (vec T N), the only width SIMD128 holds in one v128. */
export function xaBeWasmV128TyP(ty: unknown): unknown {
  return (pairp(ty) && (al_eq(head(ty), sym("vec")) && al_bool((nth(3n, xaBeA64VecInfo(ty)) === 16n))));
}

/** Whether any vector type among the dsts types is not 16 bytes wide. */
export function xaBeWasmVWideDstsP(dsts: unknown): unknown {
  if ((dsts === null)) {
    return null;
  } else if (al_truthy(xaBeWasmVWideTyP(xaAirVDstType(head(dsts))))) {
    return true;
  } else {
    return xaBeWasmVWideDstsP(tail(dsts));
  }
}

/** Whether ty is a (vec T N) type that is not 16 bytes wide (scalar types are never wide). */
export function xaBeWasmVWideTyP(ty: unknown): unknown {
  return (pairp(ty) && (al_eq(head(ty), sym("vec")) && al_bool((!al_truthy(xaBeWasmV128TyP(ty))))));
}

/**
 * Whether v.* op names a vector type SIMD128 cannot hold: a v.load / v.store whose leading imm-type is not a 16-byte
 * vector, any other v.* op whose leading imm-type or result is a vector of another width (every vector operand is
 * some v.* op's result, so checking all of them covers every operand too).
 */
export function xaBeWasmVWideP(op: unknown, args: unknown, dsts: unknown): unknown {
  const a0 = (pairp(args) ? head(args) : null);
  const ty = (al_eq(xaAirVOpTag(a0), sym("imm-type")) ? xaAirVOpArg1(a0) : null);
  if ((al_equal(op, "v.load") || al_equal(op, "v.store"))) {
    return al_bool((!al_truthy(xaBeWasmV128TyP(ty))));
  } else if (al_truthy(xaBeWasmVWideTyP(ty))) {
    return true;
  } else {
    return xaBeWasmVWideDstsP(dsts);
  }
}

