// [Alien pure view (ts) | 84 fns, 0 structs | 1 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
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

/** Valtype byte for i32 values. */
export function xaObjWasmI32(): unknown {
  return 127n;
}

/** Valtype byte for i64 values. */
export function xaObjWasmI64(): unknown {
  return 126n;
}

/** Valtype byte for f32 values. */
export function xaObjWasmF32(): unknown {
  return 125n;
}

/** Valtype byte for f64 values. */
export function xaObjWasmF64(): unknown {
  return 124n;
}

/** Block type byte for an empty (void) structured block. */
export function xaObjWasmBtVoid(): unknown {
  return 64n;
}

/** Prepend one byte (masked to 0..255) onto a reversed accumulator. */
export function xaObjWasmB(x: unknown, acc: unknown): unknown {
  return cons((x & 255n), acc);
}

/** Prepend a list of literal bytes (in forward order) onto a reversed accumulator. */
export function xaObjWasmBs(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return acc;
  } else {
    return xaObjWasmBs(tail(xs), cons(head(xs), acc));
  }
}

/** Prepend an unsigned LEB128 integer (any non-negative magnitude, BigInt-safe) onto a reversed accumulator. */
export function xaObjWasmUleb(v: unknown, acc: unknown): unknown {
  if ((v < 0n)) {
    throw new Error("xa-obj-wasm: negative unsigned LEB128 immediate");
  } else {
    return xaObjWasmUlebLoop(v, acc);
  }
}

/** Emit the remaining groups after checking the unsigned LEB128 input. */
export function xaObjWasmUlebLoop(v: unknown, acc: unknown): unknown {
  const byte = al_mod(v, 128n);
  const rest = al_div((v - byte), 128n);
  if ((rest === 0n)) {
    return cons(byte, acc);
  } else {
    return xaObjWasmUlebLoop(rest, cons((byte + 128n), acc));
  }
}

/** Prepend a signed LEB128 integer (BigInt-safe, floored arithmetic) onto a reversed accumulator. */
export function xaObjWasmSleb(v: unknown, acc: unknown): unknown {
  const byte = al_mod(v, 128n);
  const rest = al_div((v - byte), 128n);
  const sign = (byte & 64n);
  if ((((rest === 0n) && (sign === 0n)) || ((rest === -1n) && (sign === 64n)))) {
    return cons(byte, acc);
  } else {
    return xaObjWasmSleb(rest, cons((byte + 128n), acc));
  }
}

/** Normalize a raw 64-bit bit pattern for the signed LEB128 representation. */
export function xaObjWasmNormI64(v: unknown): unknown {
  if (((v >= -9223372036854775808n) && (v < 9223372036854775808n))) {
    return v;
  } else {
    const m = al_mod(v, 18446744073709551616n);
    if ((m >= 9223372036854775808n)) {
      return (m - 18446744073709551616n);
    } else {
      return m;
    }
  }
}

/** Normalize an integer into the signed 32-bit range. */
export function xaObjWasmNormI32(v: unknown): unknown {
  const m = al_mod(v, 4294967296n);
  if ((m >= 2147483648n)) {
    return (m - 4294967296n);
  } else {
    return m;
  }
}

/** Prepend a little-endian fixed-width unsigned integer of `n` bytes onto a reversed accumulator. */
export function xaObjWasmLe(v: unknown, n: unknown, acc: unknown): unknown {
  if ((n <= 0n)) {
    return acc;
  } else {
    const byte = al_mod(v, 256n);
    return xaObjWasmLe(al_div((v - byte), 256n), al_wrap((n - 1n)), cons(byte, acc));
  }
}

/** Prepend the raw bytes of a string (length-prefixed as a wasm `name`) onto a reversed accumulator. */
export function xaObjWasmName(s: unknown, acc: unknown): unknown {
  return xaObjWasmStrBytes(s, 0n, al_len(s), xaObjWasmUleb(al_len(s), acc));
}

/** Prepend the bytes of `s[i..n)` onto a reversed accumulator. */
export function xaObjWasmStrBytes(s: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    return xaObjWasmStrBytes(s, al_wrap((i + 1n)), n, cons(al_at(s, i), acc));
  }
}

/** Prepend a forward byte list onto a reversed accumulator (alias of xa-obj-wasm-bs for clarity at call sites). */
export function xaObjWasmFwd(xs: unknown, acc: unknown): unknown {
  return xaObjWasmBs(xs, acc);
}

/** Return the length of a list without Stage-0 recursion. */
export function xaObjWasmLen(xs: unknown): unknown {
  return xaObjWasmLenLoop(xs, 0n);
}

/** Tail-recursive list length counter. */
export function xaObjWasmLenLoop(xs: unknown, n: unknown): unknown {
  if ((xs === null)) {
    return n;
  } else {
    return xaObjWasmLenLoop(tail(xs), al_wrap((n + 1n)));
  }
}

/** Reverse a list (forward bytes from a reversed accumulator). */
export function xaObjWasmRev(xs: unknown): unknown {
  return reverse(xs);
}

/** Emit a one-byte opcode. */
export function xaObjWasmOp(code: unknown, acc: unknown): unknown {
  return cons(code, acc);
}

/** Emit an opcode followed by one unsigned LEB immediate (local/global/func/label indices). */
export function xaObjWasmOpU(code: unknown, x: unknown, acc: unknown): unknown {
  return xaObjWasmUleb(x, cons(code, acc));
}

/** Emit an opcode followed by two unsigned LEB immediates (call_indirect, memarg). */
export function xaObjWasmOpUu(code: unknown, x: unknown, y: unknown, acc: unknown): unknown {
  return xaObjWasmUleb(y, xaObjWasmUleb(x, cons(code, acc)));
}

/** Emit `i32.const v`. */
export function xaObjWasmI32Const(v: unknown, acc: unknown): unknown {
  return xaObjWasmSleb(xaObjWasmNormI32(v), cons(65n, acc));
}

/** Emit `i64.const v`. */
export function xaObjWasmI64Const(v: unknown, acc: unknown): unknown {
  return xaObjWasmSleb(xaObjWasmNormI64(v), cons(66n, acc));
}

/** Emit `f64.const` from a raw 64-bit IEEE bit pattern (any integer; normalized to u64 little-endian). */
export function xaObjWasmF64ConstBits(bits: unknown, acc: unknown): unknown {
  return xaObjWasmLe(al_mod(bits, 18446744073709551616n), 8n, cons(68n, acc));
}

/** Emit `f32.const` from a raw 32-bit IEEE bit pattern. */
export function xaObjWasmF32ConstBits(bits: unknown, acc: unknown): unknown {
  return xaObjWasmLe(al_mod(bits, 4294967296n), 4n, cons(67n, acc));
}

/** Emit `local.get i`. */
export function xaObjWasmLocalGet(i: unknown, acc: unknown): unknown {
  return xaObjWasmUleb(i, cons(32n, acc));
}

/** Emit `local.set i`. */
export function xaObjWasmLocalSet(i: unknown, acc: unknown): unknown {
  return xaObjWasmUleb(i, cons(33n, acc));
}

/** Emit `local.tee i`. */
export function xaObjWasmLocalTee(i: unknown, acc: unknown): unknown {
  return xaObjWasmUleb(i, cons(34n, acc));
}

/** Emit `global.get i`. */
export function xaObjWasmGlobalGet(i: unknown, acc: unknown): unknown {
  return xaObjWasmUleb(i, cons(35n, acc));
}

/** Emit `global.set i`. */
export function xaObjWasmGlobalSet(i: unknown, acc: unknown): unknown {
  return xaObjWasmUleb(i, cons(36n, acc));
}

/** Emit `call f`. */
export function xaObjWasmCall(f: unknown, acc: unknown): unknown {
  return xaObjWasmUleb(f, cons(16n, acc));
}

/** Emit `return_call f` (tail-call proposal). */
export function xaObjWasmReturnCall(f: unknown, acc: unknown): unknown {
  return xaObjWasmUleb(f, cons(18n, acc));
}

/** Emit `call_indirect type table0`. */
export function xaObjWasmCallIndirect(ty: unknown, acc: unknown): unknown {
  return cons(0n, xaObjWasmUleb(ty, cons(17n, acc)));
}

/** Emit `return_call_indirect type table0` (tail-call proposal). */
export function xaObjWasmReturnCallIndirect(ty: unknown, acc: unknown): unknown {
  return cons(0n, xaObjWasmUleb(ty, cons(19n, acc)));
}

/** Emit `br depth`. */
export function xaObjWasmBr(d: unknown, acc: unknown): unknown {
  return xaObjWasmUleb(d, cons(12n, acc));
}

/** Emit `br_if depth`. */
export function xaObjWasmBrIf(d: unknown, acc: unknown): unknown {
  return xaObjWasmUleb(d, cons(13n, acc));
}

/** Emit `br_table` with a forward list of label depths and a default depth. */
export function xaObjWasmBrTable(depths: unknown, dflt: unknown, acc: unknown): unknown {
  return xaObjWasmUleb(dflt, xaObjWasmBrTableLoop(depths, xaObjWasmUleb(xaObjWasmLen(depths), cons(14n, acc))));
}

/** Emit each br_table target depth. */
export function xaObjWasmBrTableLoop(ds: unknown, acc: unknown): unknown {
  if ((ds === null)) {
    return acc;
  } else {
    return xaObjWasmBrTableLoop(tail(ds), xaObjWasmUleb(head(ds), acc));
  }
}

/** Emit `block` with a block type byte (64 = void, or a valtype byte). */
export function xaObjWasmBlock(bt: unknown, acc: unknown): unknown {
  return cons(bt, cons(2n, acc));
}

/** Emit `loop` with a block type byte. */
export function xaObjWasmLoop(bt: unknown, acc: unknown): unknown {
  return cons(bt, cons(3n, acc));
}

/** Emit `if` with a block type byte. */
export function xaObjWasmIf(bt: unknown, acc: unknown): unknown {
  return cons(bt, cons(4n, acc));
}

/** Emit `else`. */
export function xaObjWasmElse(acc: unknown): unknown {
  return cons(5n, acc);
}

/** Emit `end`. */
export function xaObjWasmEnd(acc: unknown): unknown {
  return cons(11n, acc);
}

/** Emit `return`. */
export function xaObjWasmReturn(acc: unknown): unknown {
  return cons(15n, acc);
}

/** Emit `unreachable`. */
export function xaObjWasmUnreachable(acc: unknown): unknown {
  return cons(0n, acc);
}

/** Emit `drop`. */
export function xaObjWasmDrop(acc: unknown): unknown {
  return cons(26n, acc);
}

/** Emit `select` (numeric operands). */
export function xaObjWasmSelect(acc: unknown): unknown {
  return cons(27n, acc);
}

/** Emit a load/store opcode with memarg (align log2, offset). */
export function xaObjWasmMem(code: unknown, align: unknown, off: unknown, acc: unknown): unknown {
  return xaObjWasmUleb(off, xaObjWasmUleb(align, cons(code, acc)));
}

/** Emit `memory.size 0`. */
export function xaObjWasmMemorySize(acc: unknown): unknown {
  return cons(0n, cons(63n, acc));
}

/** Emit `memory.grow 0`. */
export function xaObjWasmMemoryGrow(acc: unknown): unknown {
  return cons(0n, cons(64n, acc));
}

/** Emit a 0xFC-prefixed opcode (saturating truncation and bulk memory) with sub-opcode `sub`. */
export function xaObjWasmFc(sub: unknown, acc: unknown): unknown {
  return xaObjWasmUleb(sub, cons(252n, acc));
}

/** Emit `memory.copy 0 0`. */
export function xaObjWasmMemoryCopy(acc: unknown): unknown {
  return cons(0n, cons(0n, xaObjWasmFc(10n, acc)));
}

/** Emit `memory.fill 0`. */
export function xaObjWasmMemoryFill(acc: unknown): unknown {
  return cons(0n, xaObjWasmFc(11n, acc));
}

/** Emit legacy-EH `try` with a block type. */
export function xaObjWasmTry(bt: unknown, acc: unknown): unknown {
  return cons(bt, cons(6n, acc));
}

/** Emit legacy-EH `catch tag`. */
export function xaObjWasmCatch(tag: unknown, acc: unknown): unknown {
  return xaObjWasmUleb(tag, cons(7n, acc));
}

/** Emit legacy-EH `catch_all`. */
export function xaObjWasmCatchAll(acc: unknown): unknown {
  return cons(25n, acc);
}

/** Emit legacy-EH `throw tag`. */
export function xaObjWasmThrow(tag: unknown, acc: unknown): unknown {
  return xaObjWasmUleb(tag, cons(8n, acc));
}

/** Emit legacy-EH `rethrow depth`. */
export function xaObjWasmRethrow(d: unknown, acc: unknown): unknown {
  return xaObjWasmUleb(d, cons(9n, acc));
}

/** Fetch an alist entry value from a module spec, or nil. */
export function xaObjWasmSpecGet(spec: unknown, k: unknown): unknown {
  if ((spec === null)) {
    return null;
  } else if (al_eq(head(head(spec)), k)) {
    return tail(head(spec));
  } else {
    return xaObjWasmSpecGet(tail(spec), k);
  }
}

/** Prepend a vector of valtypes (length-prefixed) onto a reversed accumulator. */
export function xaObjWasmValtypes(vs: unknown, acc: unknown): unknown {
  return xaObjWasmBs(vs, xaObjWasmUleb(xaObjWasmLen(vs), acc));
}

/** Encode the type section entries. */
export function xaObjWasmEncTypes(ts: unknown, acc: unknown): unknown {
  if ((ts === null)) {
    return acc;
  } else {
    const t0 = head(ts);
    return xaObjWasmEncTypes(tail(ts), xaObjWasmValtypes(nth(1n, t0), xaObjWasmValtypes(nth(0n, t0), cons(96n, acc))));
  }
}

/** Encode function import entries. */
export function xaObjWasmEncImports(is: unknown, acc: unknown): unknown {
  if ((is === null)) {
    return acc;
  } else {
    const i0 = head(is);
    return xaObjWasmEncImports(tail(is), xaObjWasmUleb(nth(2n, i0), cons(0n, xaObjWasmName(nth(1n, i0), xaObjWasmName(nth(0n, i0), acc)))));
  }
}

/** Encode the function section (type index per defined function). */
export function xaObjWasmEncFuncsec(fs: unknown, acc: unknown): unknown {
  if ((fs === null)) {
    return acc;
  } else {
    return xaObjWasmEncFuncsec(tail(fs), xaObjWasmUleb(nth(0n, head(fs)), acc));
  }
}

/** Encode resizable limits (min, optional max). */
export function xaObjWasmLimits(mn: unknown, mx: unknown, acc: unknown): unknown {
  if ((mx === null)) {
    return xaObjWasmUleb(mn, cons(0n, acc));
  } else {
    return xaObjWasmUleb(mx, xaObjWasmUleb(mn, cons(1n, acc)));
  }
}

/** Encode global entries. */
export function xaObjWasmEncGlobals(gs: unknown, acc: unknown): unknown {
  if ((gs === null)) {
    return acc;
  } else {
    const g = head(gs);
    return xaObjWasmEncGlobals(tail(gs), cons(11n, xaObjWasmBs(nth(2n, g), cons((al_truthy(nth(1n, g)) ? 1n : 0n), cons(nth(0n, g), acc)))));
  }
}

/** Reject duplicate names across all export kinds before producing an invalid module. */
export function xaObjWasmCheckExports(es: unknown, seen: unknown): unknown {
  if ((es === null)) {
    return true;
  } else {
    const name = nth(0n, head(es));
    if (seen.has(name)) {
      throw new Error(("unsupported on wasm32: duplicate export name " + name));
    } else {
      return xaObjWasmCheckExports(tail(es), mapPut(seen, name, true));
    }
  }
}

/** Encode export entries. */
export function xaObjWasmEncExports(es: unknown, acc: unknown): unknown {
  if ((es === null)) {
    return acc;
  } else {
    const e = head(es);
    return xaObjWasmEncExports(tail(es), xaObjWasmUleb(nth(2n, e), cons(nth(1n, e), xaObjWasmName(nth(0n, e), acc))));
  }
}

/** Encode a list of unsigned indices (length-prefixed). */
export function xaObjWasmIdxVec(xs: unknown, acc: unknown): unknown {
  return xaObjWasmIdxLoop(xs, xaObjWasmUleb(xaObjWasmLen(xs), acc));
}

/** Encode each index of an index vector. */
export function xaObjWasmIdxLoop(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return acc;
  } else {
    return xaObjWasmIdxLoop(tail(xs), xaObjWasmUleb(head(xs), acc));
  }
}

/** Encode active element segments for table 0 (flags 0, i32.const offset). */
export function xaObjWasmEncElems(es: unknown, acc: unknown): unknown {
  if ((es === null)) {
    return acc;
  } else {
    const e = head(es);
    return xaObjWasmEncElems(tail(es), xaObjWasmIdxVec(nth(1n, e), cons(11n, xaObjWasmI32Const(nth(0n, e), cons(0n, acc)))));
  }
}

/** Encode active data segments for memory 0 (flags 0, i32.const offset). */
export function xaObjWasmEncDatas(ds: unknown, acc: unknown): unknown {
  if ((ds === null)) {
    return acc;
  } else {
    const d = head(ds);
    const bs = nth(1n, d);
    return xaObjWasmEncDatas(tail(ds), xaObjWasmBs(bs, xaObjWasmUleb(xaObjWasmLen(bs), cons(11n, xaObjWasmI32Const(nth(0n, d), cons(0n, acc))))));
  }
}

/** Compress a list of local valtypes into (count type) runs (reversed run list). */
export function xaObjWasmLocalRuns(ls: unknown, cur: unknown, cnt: unknown, acc: unknown): unknown {
  if ((ls === null)) {
    if ((cnt > 0n)) {
      return cons([cnt, cur], acc);
    } else {
      return acc;
    }
  } else if (((cnt > 0n) && al_equal(head(ls), cur))) {
    return xaObjWasmLocalRuns(tail(ls), cur, al_wrap((cnt + 1n)), acc);
  } else {
    return xaObjWasmLocalRuns(tail(ls), head(ls), 1n, ((cnt > 0n) ? cons([cnt, cur], acc) : acc));
  }
}

/** Encode local declaration runs (already in forward order). */
export function xaObjWasmEncLocalRuns(rs: unknown, acc: unknown): unknown {
  if ((rs === null)) {
    return acc;
  } else {
    return xaObjWasmEncLocalRuns(tail(rs), cons(nth(1n, head(rs)), xaObjWasmUleb(nth(0n, head(rs)), acc)));
  }
}

/** Encode one function body (locals + instructions + end) as a size-prefixed entry. */
export function xaObjWasmEncBody(f: unknown, acc: unknown): unknown {
  const runs = reverse(xaObjWasmLocalRuns(nth(1n, f), 0n, 0n, null));
  const hdr = xaObjWasmEncLocalRuns(runs, xaObjWasmUleb(xaObjWasmLen(runs), null));
  const body = nth(2n, f);
  const sz = al_wrap((al_wrap((xaObjWasmLen(hdr) + xaObjWasmLen(body))) + 1n));
  return cons(11n, xaObjWasmBs(body, xaObjWasmBs(reverse(hdr), xaObjWasmUleb(sz, acc))));
}

/** Encode all function bodies of the code section. */
export function xaObjWasmEncCode(fs: unknown, acc: unknown): unknown {
  if ((fs === null)) {
    return acc;
  } else {
    return xaObjWasmEncCode(tail(fs), xaObjWasmEncBody(head(fs), acc));
  }
}

/** Encode the function-name subsection entries (index, name). */
export function xaObjWasmEncFnames(ns: unknown, i: unknown, acc: unknown): unknown {
  if ((ns === null)) {
    return acc;
  } else {
    return xaObjWasmEncFnames(tail(ns), al_wrap((i + 1n)), xaObjWasmName(head(ns), xaObjWasmUleb(i, acc)));
  }
}

/** Append a section `(id size content)` given its REVERSED content accumulator; skipped when `emit-p` is nil. */
export function xaObjWasmSection(id: unknown, contentRev: unknown, emitP: unknown, acc: unknown): unknown {
  if ((!al_truthy(emitP))) {
    return acc;
  } else {
    return xaObjWasmBs(reverse(contentRev), xaObjWasmUleb(xaObjWasmLen(contentRev), cons(id, acc)));
  }
}

/** Encode a module spec alist into the forward byte list of a binary .wasm module. */
export function xaObjWasmEmit(spec: unknown): unknown {
  const types = xaObjWasmSpecGet(spec, sym("types"));
  const imports = xaObjWasmSpecGet(spec, sym("imports"));
  const funcs = xaObjWasmSpecGet(spec, sym("funcs"));
  const table = xaObjWasmSpecGet(spec, sym("table"));
  const memory = xaObjWasmSpecGet(spec, sym("memory"));
  const tags = xaObjWasmSpecGet(spec, sym("tags"));
  const globals = xaObjWasmSpecGet(spec, sym("globals"));
  const exports = xaObjWasmSpecGet(spec, sym("exports"));
  const _ = xaObjWasmCheckExports(exports, new Map());
  const start = xaObjWasmSpecGet(spec, sym("start"));
  const elems = xaObjWasmSpecGet(spec, sym("elems"));
  const datas = xaObjWasmSpecGet(spec, sym("datas"));
  const names = xaObjWasmSpecGet(spec, sym("names"));
  const customs = xaObjWasmSpecGet(spec, sym("customs"));
  const a0 = xaObjWasmBs([0n, 97n, 115n, 109n, 1n, 0n, 0n, 0n], null);
  const a1 = xaObjWasmSection(1n, xaObjWasmEncTypes(types, xaObjWasmUleb(xaObjWasmLen(types), null)), al_bool((!(types === null))), a0);
  const a2 = xaObjWasmSection(2n, xaObjWasmEncImports(imports, xaObjWasmUleb(xaObjWasmLen(imports), null)), al_bool((!(imports === null))), a1);
  const a3 = xaObjWasmSection(3n, xaObjWasmEncFuncsec(funcs, xaObjWasmUleb(xaObjWasmLen(funcs), null)), al_bool((!(funcs === null))), a2);
  const a4 = xaObjWasmSection(4n, ((table === null) ? null : xaObjWasmLimits(nth(0n, table), nth(1n, table), [112n, 1n])), al_bool((!(table === null))), a3);
  const a5 = xaObjWasmSection(5n, ((memory === null) ? null : xaObjWasmLimits(nth(0n, memory), nth(1n, memory), [1n])), al_bool((!(memory === null))), a4);
  const a5t = xaObjWasmSection(13n, xaObjWasmEncTags(tags, xaObjWasmUleb(xaObjWasmLen(tags), null)), al_bool((!(tags === null))), a5);
  const a6 = xaObjWasmSection(6n, xaObjWasmEncGlobals(globals, xaObjWasmUleb(xaObjWasmLen(globals), null)), al_bool((!(globals === null))), a5t);
  const a7 = xaObjWasmSection(7n, xaObjWasmEncExports(exports, xaObjWasmUleb(xaObjWasmLen(exports), null)), al_bool((!(exports === null))), a6);
  const a8 = xaObjWasmSection(8n, ((start === null) ? null : xaObjWasmUleb(start, null)), al_bool((!(start === null))), a7);
  const a9 = xaObjWasmSection(9n, xaObjWasmEncElems(elems, xaObjWasmUleb(xaObjWasmLen(elems), null)), al_bool((!(elems === null))), a8);
  const a10 = xaObjWasmSection(10n, xaObjWasmEncCode(funcs, xaObjWasmUleb(xaObjWasmLen(funcs), null)), al_bool((!(funcs === null))), a9);
  const a11 = xaObjWasmSection(11n, xaObjWasmEncDatas(datas, xaObjWasmUleb(xaObjWasmLen(datas), null)), al_bool((!(datas === null))), a10);
  const __th_1 = (
    (names === null)
      ? a11
      : (() => {
        const sub = xaObjWasmEncFnames(names, 0n, xaObjWasmUleb(xaObjWasmLen(names), null));
        const sub1 = xaObjWasmBs(reverse(sub), xaObjWasmUleb(xaObjWasmLen(sub), [1n]));
        const content = xaObjWasmName("name", null);
        return xaObjWasmSection(0n, xaObjWasmBs(reverse(sub1), content), true, a11);
      })()
  );
  const __th_2 = xaObjWasmEncCustoms(customs, __th_1);
  return reverse(__th_2);
}

/** Append custom sections (name, raw string payload). */
export function xaObjWasmEncCustoms(cs: unknown, acc: unknown): unknown {
  if ((cs === null)) {
    return acc;
  } else {
    const c = head(cs);
    return xaObjWasmEncCustoms(tail(cs), xaObjWasmSection(0n, xaObjWasmStrBytes(nth(1n, c), 0n, al_len(nth(1n, c)), xaObjWasmName(nth(0n, c), null)), true, acc));
  }
}

/** Encode exception tag entries (attribute 0 = exception, function type index). */
export function xaObjWasmEncTags(ts: unknown, acc: unknown): unknown {
  if ((ts === null)) {
    return acc;
  } else {
    return xaObjWasmEncTags(tail(ts), xaObjWasmUleb(head(ts), cons(0n, acc)));
  }
}

/** Build a small module exercising every section and the tail-call, br_table, memory and EH encoders. */
export function xaObjWasmSelftestSpec(): unknown {
  const i64_2 = xaObjWasmI64();
  const i32 = xaObjWasmI32();
  const b0 = (() => {
    const __th_1 = null;
    const __th_2 = xaObjWasmI64Const(0n, __th_1);
    const __th_3 = xaObjWasmLocalSet(1n, __th_2);
    const __th_4 = xaObjWasmBlock(64n, __th_3);
    const __th_5 = xaObjWasmLoop(64n, __th_4);
    const __th_6 = xaObjWasmLocalGet(0n, __th_5);
    const __th_7 = xaObjWasmOp(80n, __th_6);
    const __th_8 = xaObjWasmBrIf(1n, __th_7);
    const __th_9 = xaObjWasmBlock(64n, __th_8);
    const __th_10 = xaObjWasmI32Const(0n, __th_9);
    const __th_11 = xaObjWasmBrTable([0n, 0n], 0n, __th_10);
    const __th_12 = xaObjWasmEnd(__th_11);
    const __th_13 = xaObjWasmLocalGet(1n, __th_12);
    const __th_14 = xaObjWasmLocalGet(0n, __th_13);
    const __th_15 = xaObjWasmOp(124n, __th_14);
    const __th_16 = xaObjWasmLocalSet(1n, __th_15);
    const __th_17 = xaObjWasmLocalGet(0n, __th_16);
    const __th_18 = xaObjWasmI64Const(1n, __th_17);
    const __th_19 = xaObjWasmOp(125n, __th_18);
    const __th_20 = xaObjWasmLocalSet(0n, __th_19);
    const __th_21 = xaObjWasmBr(0n, __th_20);
    const __th_22 = xaObjWasmEnd(__th_21);
    const __th_23 = xaObjWasmEnd(__th_22);
    const __th_24 = xaObjWasmLocalGet(1n, __th_23);
    return xaObjWasmReturnCall(2n, __th_24);
  })();
  const b1 = (() => {
    const __th_1 = null;
    const __th_2 = xaObjWasmI32Const(4096n, __th_1);
    const __th_3 = xaObjWasmLocalGet(0n, __th_2);
    const __th_4 = xaObjWasmMem(55n, 3n, 0n, __th_3);
    const __th_5 = xaObjWasmI32Const(4096n, __th_4);
    const __th_6 = xaObjWasmMem(41n, 3n, 0n, __th_5);
    const __th_7 = xaObjWasmMemorySize(__th_6);
    return xaObjWasmDrop(__th_7);
  })();
  const b2 = (() => {
    const __th_1 = null;
    const __th_2 = xaObjWasmTry(64n, __th_1);
    const __th_3 = xaObjWasmThrow(0n, __th_2);
    const __th_4 = xaObjWasmCatch(0n, __th_3);
    const __th_5 = xaObjWasmEnd(__th_4);
    const __th_6 = xaObjWasmI64Const(-7046029254386353131n, __th_5);
    const __th_7 = xaObjWasmDrop(__th_6);
    const __th_8 = xaObjWasmI64Const(5n, __th_7);
    const __th_9 = xaObjWasmI32Const(0n, __th_8);
    return xaObjWasmReturnCallIndirect(0n, __th_9);
  })();
  const b3 = (() => {
    const __th_1 = null;
    const __th_2 = xaObjWasmCall(0n, __th_1);
    const __th_3 = xaObjWasmI64Const(9223372036854775808n, __th_2);
    const __th_4 = xaObjWasmOp(133n, __th_3);
    const __th_5 = xaObjWasmGlobalSet(0n, __th_4);
    const __th_6 = xaObjWasmI32Const(1n, __th_5);
    const __th_7 = xaObjWasmMemoryGrow(__th_6);
    return xaObjWasmDrop(__th_7);
  })();
  return [
    cons(sym("types"), [[[i64_2], [i64_2]], [null, [i64_2]], [null, null]]),
    cons(sym("imports"), [["fixture", "init", 1n]]),
    cons(
      sym("funcs"),
      [
        [0n, [i64_2], reverse(b0)],
        [0n, null, reverse(b1)],
        [1n, null, reverse(b2)],
        [2n, null, reverse(b3)]
      ]
    ),
    cons(sym("table"), [1n, 1n]),
    cons(sym("memory"), [1n, 16n]),
    cons(sym("tags"), [2n]),
    cons(sym("globals"), [[i64_2, true, reverse(xaObjWasmI64Const(0n, null))]]),
    cons(sym("exports"), [["sum", 0n, 1n], ["eh", 0n, 3n], ["memory", 2n, 0n], ["g0", 3n, 0n]]),
    cons(sym("start"), 4n),
    cons(sym("elems"), [[0n, [2n]]]),
    cons(sym("datas"), [[8192n, [104n, 105n]]]),
    cons(sym("names"), ["fixture_init", "sum", "mem_rt", "eh", "fixture_start"]),
    cons(sym("customs"), [["alien.fixture", "encoder"]])
  ];
}

/** Encode the self-test module (validated live by tests/multi_target/wasm32_e2e_test.aln under node/bun). */
export function xaObjWasmSelftestBytes(): unknown {
  return xaObjWasmEmit(xaObjWasmSelftestSpec());
}

/** CLI entry (`alien-compiler --call xa-obj-wasm-selftest-cli -- <out.wasm>`) writing the encoder self-test module. */
/** @caps (!io !fs) */
export function xaObjWasmSelftestCli(): unknown {
  const av = xaObjCliAfterDd(sysArgv());
  const out = (pairp(av) ? head(av) : "selftest.wasm");
  xaObjWriteFile(out, xaObjWasmSelftestBytes());
  return 0n;
}

